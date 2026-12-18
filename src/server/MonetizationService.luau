--!strict
-- MonetizationService.luau
-- Layanan monetisasi server-authoritative (Milestone 4):
-- 1. Draft ID==0 Guard: DILARANG memanggil PromptGamePassPurchase / PromptProductPurchase jika id == 0;
--    mengirim NotificationToast Bahasa Indonesia santai + mencatat klik draft ke AnalyticsService.
-- 2. Idempotent ProcessReceipt berbasis ring buffer `data.processedReceipts` (kapasitas maks 80 PurchaseId)
--    dengan flush DataService.savePlayer sebelum PurchaseGranted dan retry aman NotProcessedYet.
-- 3. Manajemen kepemilikan 5 GamePass (`x2_komisi`, `auto_collect`, `vip_loket`, `extra_employee`, `fast_process_2x`)
--    beserta Studio-only QA Test API (`setDraftPassForTest`, `simulateProcessReceiptForTest`, dll.).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local AnalyticsService = require(script.Parent.AnalyticsService)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

local MonetizationService = {}

local MAX_PROCESSED_RECEIPTS = 80
local BOOST_DURATION_SEC = 1800

-- Nilai grant Developer Product sesuai spesifikasi kontrak Milestone 4
local CASH_PACK_REWARDS: { [string]: number } = {
	cash_pack_small = 50000,
	cash_pack_med = 200000,
	cash_pack_large = 650000,
}

local GAMEPASS_KEYS: { string } = {
	"x2_komisi",
	"auto_collect",
	"vip_loket",
	"extra_employee",
	"fast_process_2x",
}

local initialized = false
local remotesFolder: Folder? = nil
local ownedPassesByPlayer: { [any]: { [string]: boolean } } = {}
local receiptsInFlight: { [string]: boolean } = {}
local stateChangedListeners: { (any) -> () } = {}

local cachedEconomyService: any = nil
local cachedCustomerService: any = nil
local cachedEmployeeService: any = nil
local cachedTransactionService: any = nil

local function isFiniteNumber(v: any): boolean
	return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function getEconomyService(): any
	if not cachedEconomyService then
		local mod = script.Parent:FindFirstChild("EconomyService")
		if mod and mod:IsA("ModuleScript") then
			cachedEconomyService = require(mod)
		end
	end
	return cachedEconomyService
end

local function getCustomerService(): any
	if not cachedCustomerService then
		local mod = script.Parent:FindFirstChild("CustomerService")
		if mod and mod:IsA("ModuleScript") then
			cachedCustomerService = require(mod)
		end
	end
	return cachedCustomerService
end

local function getEmployeeService(): any
	if not cachedEmployeeService then
		local mod = script.Parent:FindFirstChild("EmployeeService")
		if mod and mod:IsA("ModuleScript") then
			cachedEmployeeService = require(mod)
		end
	end
	return cachedEmployeeService
end

local function getTransactionService(): any
	if not cachedTransactionService then
		local mod = script.Parent:FindFirstChild("TransactionService")
		if mod and mod:IsA("ModuleScript") then
			cachedTransactionService = require(mod)
		end
	end
	return cachedTransactionService
end

local function resolveRemotesFolder(): Folder?
	if remotesFolder and remotesFolder.Parent then
		return remotesFolder
	end
	local found = ReplicatedStorage:FindFirstChild(RemotesContract.FolderName)
	if found and found:IsA("Folder") then
		remotesFolder = found
		return found
	end
	return nil
end

local function sendToastSafe(player: any, level: "info" | "warn" | "error" | "success", text: string)
	if not isRealPlayer(player) then
		return
	end
	local folder = resolveRemotesFolder()
	if folder then
		local toastRemote = folder:FindFirstChild(RemotesContract.ServerToClient.NotificationToast)
		if toastRemote and toastRemote:IsA("RemoteEvent") then
			toastRemote:FireClient(player :: Player, {
				level = level,
				text = text,
			})
			return
		end
	end
	local econ = getEconomyService()
	if econ and typeof(econ.sendToast) == "function" then
		econ.sendToast(player, level, text)
	end
end

local function resolvePlayerData(player: any): Types.PlayerData?
	local econ = getEconomyService()
	if econ and typeof(econ.getPlayerData) == "function" then
		local d = econ.getPlayerData(player)
		if d then
			return d
		end
	end
	if isRealPlayer(player) then
		return DataService.getLoadedData(player :: Player)
	end
	return nil
end

local function notifyPlayerStateChanged(player: any)
	for _, cb in ipairs(stateChangedListeners) do
		pcall(cb, player)
	end
	if not isRealPlayer(player) then
		return
	end
	local rbxPlayer = player :: Player
	if not rbxPlayer.Parent then
		return
	end
	local econ = getEconomyService()
	if econ and typeof(econ.refreshLeaderstats) == "function" then
		econ.refreshLeaderstats(rbxPlayer)
	end
	local plotIndex = PlotService.getPlayerPlotIndex(rbxPlayer)
	local tx = getTransactionService()
	if tx and typeof(tx.syncPlayerState) == "function" then
		tx.syncPlayerState(rbxPlayer, plotIndex)
	elseif econ and typeof(econ.syncState) == "function" then
		econ.syncState(rbxPlayer, plotIndex)
	end
end

local function applyLivePassSideEffects(player: any, passKey: string, owned: boolean)
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if passKey == "vip_loket" and plotIndex then
		local plot = PlotService.getPlotModel(plotIndex)
		if plot then
			plot:SetAttribute("IsVIPLoket", owned == true)
		end
	elseif (passKey == "extra_employee" or passKey == "auto_collect") and plotIndex then
		local emp = getEmployeeService()
		if emp then
			if passKey == "auto_collect" and owned == true and typeof(emp.flushAllTraysDirectToCash) == "function" then
				emp.flushAllTraysDirectToCash(player, plotIndex)
			end
			if typeof(emp.syncPlotEmployees) == "function" then
				emp.syncPlotEmployees(plotIndex, player)
			end
		end
	end
end

function MonetizationService.onStateChanged(cb: (any) -> ())
	if typeof(cb) == "function" then
		table.insert(stateChangedListeners, cb)
	end
end

function MonetizationService.hasPass(player: any, passKey: string): boolean
	if player == nil or typeof(passKey) ~= "string" then
		return false
	end
	local bucket = ownedPassesByPlayer[player]
	if not bucket then
		return false
	end
	return bucket[passKey] == true
end

function MonetizationService.getOwnedPasses(player: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if player == nil then
		return out
	end
	local bucket = ownedPassesByPlayer[player]
	for _, passKey in ipairs(GAMEPASS_KEYS) do
		if bucket and bucket[passKey] == true then
			out[passKey] = true
		end
	end
	return out
end

function MonetizationService.getBoostRemainingSec(player: any): number
	if player == nil then
		return 0
	end
	local data = resolvePlayerData(player)
	if not data then
		return 0
	end
	local exp = if isFiniteNumber(data.boostExpiresAt) then math.floor(data.boostExpiresAt) else 0
	local now = os.time()
	if exp > now then
		return exp - now
	end
	return 0
end

function MonetizationService.initPlayer(player: any)
	if player == nil then
		return
	end
	local bucket = ownedPassesByPlayer[player]
	if not bucket then
		bucket = {}
		ownedPassesByPlayer[player] = bucket
	end

	-- Hanya periksa ke MarketplaceService apabila pemain nyata DAN ID pass > 0 (bukan draft id == 0!)
	if isRealPlayer(player) then
		local rbxPlayer = player :: Player
		local passesTable: { [string]: any } = MonetizationConfig.GamePasses :: any
		for passKey, passDef in pairs(passesTable) do
			if typeof(passDef) == "table" and isFiniteNumber(passDef.id) and passDef.id > 0 then
				local passId = math.floor(passDef.id)
				task.spawn(function()
					if not rbxPlayer.Parent then
						return
					end
					local ok, owns = pcall(
						MarketplaceService.UserOwnsGamePassAsync,
						MarketplaceService,
						rbxPlayer.UserId,
						passId
					)
					if not ok then
						if not RunService:IsStudio() then
							warn("[MONETIZE] UserOwnsGamePassAsync gagal")
						end
					elseif owns == true and rbxPlayer.Parent and ownedPassesByPlayer[rbxPlayer] then
						ownedPassesByPlayer[rbxPlayer][passKey] = true
						applyLivePassSideEffects(rbxPlayer, passKey, true)
						notifyPlayerStateChanged(rbxPlayer)
					end
				end)
			end
		end
	end
end

function MonetizationService.cleanupPlayer(player: any)
	if player ~= nil then
		ownedPassesByPlayer[player] = nil
	end
end

-- Menangani klik item dari tab Sultan (Draft) / konvensi "draft:<itemKey>".
-- Jaminan Keras: jika id == 0, TIDAK PERNAH memanggil PromptGamePassPurchase atau PromptProductPurchase!
function MonetizationService.handleDraftAction(player: Player, rawItemKey: any): (boolean, string?)
	if not isRealPlayer(player) then
		return false, "Pemain tidak valid."
	end
	if typeof(rawItemKey) ~= "string" or rawItemKey == "" or #rawItemKey > 64 then
		sendToastSafe(player, "warn", "Item toko tidak valid.")
		return false, "Item toko tidak valid."
	end

	local trimmed = string.match(rawItemKey, "^%s*(.-)%s*$") or ""
	if string.sub(trimmed, 1, 6) == "draft:" then
		trimmed = string.sub(trimmed, 7)
	end
	if trimmed == "" then
		sendToastSafe(player, "warn", "Item toko tidak valid.")
		return false, "Item toko tidak valid."
	end

	local passesMap: { [string]: any } = MonetizationConfig.GamePasses :: any
	local productsMap: { [string]: any } = MonetizationConfig.DeveloperProducts :: any

	local itemKind: "gamepass" | "devproduct" | nil = nil
	local itemDef: any = nil
	if typeof(passesMap[trimmed]) == "table" then
		itemKind = "gamepass"
		itemDef = passesMap[trimmed]
	elseif typeof(productsMap[trimmed]) == "table" then
		itemKind = "devproduct"
		itemDef = productsMap[trimmed]
	end

	if not itemKind or not itemDef then
		sendToastSafe(player, "warn", "Item toko Sultan tidak dikenali.")
		return false, "Item toko Sultan tidak dikenali."
	end

	local assetId = if isFiniteNumber(itemDef.id) then math.floor(itemDef.id) else 0
	local displayName = if typeof(itemDef.displayName) == "string" and itemDef.displayName ~= ""
		then itemDef.displayName
		else trimmed
	local draftRobux = if isFiniteNumber(itemDef.draftPriceRobux) then math.floor(itemDef.draftPriceRobux) else 0

	-- GUARD KERAS ID == 0: Dilarang memanggil PromptGamePassPurchase / PromptProductPurchase dengan ID 0!
	if assetId <= 0 then
		local toastText = string.format(
			"Mode Draft: Item '%s' belum dijual selama tahap uji coba (ID = 0).",
			displayName
		)
		sendToastSafe(player, "info", toastText)
		AnalyticsService.logCustom(player, "monetization_draft_clicked", draftRobux, {
			itemKey = trimmed,
			itemKind = itemKind,
			isDraft = true,
		})
		return true, toastText
	end

	-- Jalur produksi masa depan ketika Arya telah mengisi ID produk resmi (> 0) di Creator Dashboard
	AnalyticsService.logCustom(player, "monetization_prompt_triggered", draftRobux, {
		itemKey = trimmed,
		itemKind = itemKind,
		isDraft = false,
	})

	if itemKind == "gamepass" then
		if MonetizationService.hasPass(player, trimmed) then
			local ownedMsg = string.format("Game Pass '%s' sudah aktif di akunmu!", displayName)
			sendToastSafe(player, "info", ownedMsg)
			return true, ownedMsg
		end
		local ok = pcall(function()
			MarketplaceService:PromptGamePassPurchase(player, assetId)
		end)
		if not ok then
			warn("[MONETIZE] PromptGamePassPurchase gagal")
			return false, "Gagal membuka jendela pembelian Game Pass."
		end
		return true, nil
	else
		local ok = pcall(function()
			MarketplaceService:PromptProductPurchase(player, assetId)
		end)
		if not ok then
			warn("[MONETIZE] PromptProductPurchase gagal")
			return false, "Gagal membuka jendela pembelian produk."
		end
		return true, nil
	end
end

local function resolveProductKeyFromReceipt(receiptInfo: { [string]: any }): string?
	local productsMap: { [string]: any } = MonetizationConfig.DeveloperProducts :: any

	for _, candidateField in ipairs({ "productKey", "ProductKey", "itemKey", "key" }) do
		local rawKey = receiptInfo[candidateField]
		if typeof(rawKey) == "string" and typeof(productsMap[rawKey]) == "table" then
			return rawKey
		end
	end

	local rawProdId = receiptInfo.ProductId
	if typeof(rawProdId) == "string" and typeof(productsMap[rawProdId]) == "table" then
		return rawProdId
	end

	if isFiniteNumber(rawProdId) and (rawProdId :: number) > 0 then
		local targetId = math.floor(rawProdId :: number)
		for key, def in pairs(productsMap) do
			if typeof(def) == "table" and isFiniteNumber(def.id) and math.floor(def.id) == targetId then
				return key
			end
		end
	end

	return nil
end

local function ensureReceiptBuffer(data: any): { string }
	if typeof(data.processedReceipts) ~= "table" then
		if typeof(data.processedReceiptIds) == "table" then
			data.processedReceipts = table.clone(data.processedReceiptIds)
		else
			data.processedReceipts = {}
		end
	end
	return data.processedReceipts
end

local function syncLegacyReceiptAlias(data: any, receipts: { string })
	data.processedReceiptIds = table.clone(receipts)
end

local function processReceiptInternal(receiptInfo: any): Enum.ProductPurchaseDecision
	if typeof(receiptInfo) ~= "table" then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local rawPurchaseId = receiptInfo.PurchaseId
	local purchaseId = if typeof(rawPurchaseId) == "string"
		then string.match(rawPurchaseId, "^%s*(.-)%s*$") or ""
		elseif isFiniteNumber(rawPurchaseId) then tostring(math.floor(rawPurchaseId))
		else ""
	if purchaseId == "" then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local targetPlayer: Player? = nil
	if isRealPlayer(receiptInfo.player) then
		targetPlayer = receiptInfo.player :: Player
	elseif isFiniteNumber(receiptInfo.PlayerId) then
		targetPlayer = Players:GetPlayerByUserId(math.floor(receiptInfo.PlayerId))
	end
	if not targetPlayer or not targetPlayer.Parent then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local data = resolvePlayerData(targetPlayer)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local dataAny: any = data
	local receipts = ensureReceiptBuffer(dataAny)

	-- 0. Kunci in-flight per PurchaseId mencegah race condition jika ProcessReceipt duplikat masuk saat savePlayer sedang yield
	if receiptsInFlight[purchaseId] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- 1. Cek idempoten: jika PurchaseId sudah pernah diproses, langsung PurchaseGranted TANPA grant ulang!
	if table.find(receipts, purchaseId) ~= nil then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	-- 2. Resolusi kunci Developer Product
	local productKey = resolveProductKeyFromReceipt(receiptInfo)
	if not productKey then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	receiptsInFlight[purchaseId] = true

	-- Snapshot sebelum mutasi untuk rollback aman bila DataService.savePlayer gagal nyata
	local prevCash = data.cash
	local prevLifetime = data.lifetimeCommission
	local prevBoostExpiresAt = data.boostExpiresAt
	local prevReceiptsSnapshot = table.clone(receipts)

	local cashGranted = 0
	local toastMessage: string? = nil

	if CASH_PACK_REWARDS[productKey] ~= nil then
		cashGranted = CASH_PACK_REWARDS[productKey]
		data.cash = math.max(0, math.floor(data.cash)) + cashGranted
		data.lifetimeCommission = math.max(0, math.floor(data.lifetimeCommission)) + cashGranted
		toastMessage = string.format("Pembelian berhasil! +%s masuk ke saldo komisi!", FormatUtil.formatRupiah(cashGranted))
	elseif productKey == "boost_komisi_30m" then
		local now = os.time()
		local baseExp = if isFiniteNumber(data.boostExpiresAt) then math.floor(data.boostExpiresAt) else 0
		data.boostExpiresAt = math.max(now, baseExp) + BOOST_DURATION_SEC
		toastMessage = "Boost Komisi 2x aktif selama +30 menit!"
	elseif productKey == "spawn_vip_customer" then
		local plotIndex = PlotService.getPlayerPlotIndex(targetPlayer)
		if not plotIndex then
			-- Pemain belum punya plot -> kembalikan NotProcessedYet tanpa mencatat PurchaseId agar aman retry
			receiptsInFlight[purchaseId] = nil
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local custSvc = getCustomerService()
		if not custSvc or typeof(custSvc.spawnVIPCustomer) ~= "function" then
			receiptsInFlight[purchaseId] = nil
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local spawnedOk = custSvc.spawnVIPCustomer(plotIndex)
		if not spawnedOk then
			-- Antrean penuh atau loket belum siap -> kembalikan NotProcessedYet tanpa mencatat PurchaseId
			receiptsInFlight[purchaseId] = nil
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		toastMessage = "Pelanggan VIP khusus telah dipanggil ke loketmu!"
	else
		receiptsInFlight[purchaseId] = nil
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- 3. Catat PurchaseId ke ring buffer (pangkas terlama jika > 80)
	table.insert(receipts, purchaseId)
	while #receipts > MAX_PROCESSED_RECEIPTS do
		table.remove(receipts, 1)
	end
	syncLegacyReceiptAlias(dataAny, receipts)

	-- 4. Flush ke DataService sebelum mengembalikan PurchaseGranted
	local saveCallOk, savedOk = pcall(DataService.savePlayer, targetPlayer, false)
	if not saveCallOk or not savedOk then
		-- Rollback mutasi memori bila save gagal nyata agar retry berikutnya tetap idempoten & tidak double-grant
		data.cash = prevCash
		data.lifetimeCommission = prevLifetime
		data.boostExpiresAt = prevBoostExpiresAt
		dataAny.processedReceipts = prevReceiptsSnapshot
		syncLegacyReceiptAlias(dataAny, prevReceiptsSnapshot)
		receiptsInFlight[purchaseId] = nil
		warn("[MONETIZE] ProcessReceipt gagal menyimpan grant ke DataStore")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	receiptsInFlight[purchaseId] = nil

	-- 5. Log Analytics, segarkan leaderstats & StateSync
	if cashGranted > 0 then
		AnalyticsService.logEconomy(
			targetPlayer,
			"Source",
			"Rupiah",
			cashGranted,
			data.cash,
			"DevProductGrant",
			productKey,
			{ productKey = productKey }
		)
	end
	AnalyticsService.logCustom(targetPlayer, "monetization_receipt_granted", math.max(1, cashGranted), {
		productKey = productKey,
	})

	if toastMessage then
		sendToastSafe(targetPlayer, "success", toastMessage)
	end
	notifyPlayerStateChanged(targetPlayer)

	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.setDraftPassForTest(player: any, passKey: string, owned: boolean): boolean
	if not RunService:IsStudio() then
		return false
	end
	if player == nil or typeof(passKey) ~= "string" then
		return false
	end
	local passesMap: { [string]: any } = MonetizationConfig.GamePasses :: any
	if typeof(passesMap[passKey]) ~= "table" then
		return false
	end

	local bucket = ownedPassesByPlayer[player]
	if not bucket then
		bucket = {}
		ownedPassesByPlayer[player] = bucket
	end
	local nextVal = (owned == true)
	if nextVal then
		bucket[passKey] = true
	else
		bucket[passKey] = nil
	end

	applyLivePassSideEffects(player, passKey, nextVal)
	notifyPlayerStateChanged(player)
	return true
end

function MonetizationService.simulateProcessReceiptForTest(receiptInfo: any): Enum.ProductPurchaseDecision
	if not RunService:IsStudio() then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return processReceiptInternal(receiptInfo)
end

function MonetizationService.init(remotes: Folder?)
	if remotes then
		remotesFolder = remotes
	end
	if initialized then
		return
	end
	initialized = true

	AnalyticsService.init()

	-- Satu-satunya handler ProcessReceipt di seluruh server (dibungkus pcall agar bebas crash)
	MarketplaceService.ProcessReceipt = function(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
		local okProc, decision = pcall(processReceiptInternal, receiptInfo)
		if not okProc then
			warn("[MONETIZE] ProcessReceipt runtime gagal")
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return decision
	end

	-- Terapkan benefit Game Pass seketika saat pembelian selesai di dalam sesi tanpa perlu rejoin
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, gamePassId: number, wasPurchased: boolean)
		if not wasPurchased or not player or not player.Parent or gamePassId <= 0 then
			return
		end
		local passesMap: { [string]: any } = MonetizationConfig.GamePasses :: any
		for passKey, passDef in pairs(passesMap) do
			if typeof(passDef) == "table" and isFiniteNumber(passDef.id) and math.floor(passDef.id) == gamePassId then
				local bucket = ownedPassesByPlayer[player]
				if not bucket then
					bucket = {}
					ownedPassesByPlayer[player] = bucket
				end
				bucket[passKey] = true
				applyLivePassSideEffects(player, passKey, true)
				AnalyticsService.logCustom(player, "monetization_pass_purchased", 1, {
					passKey = passKey,
				})
				local disp = if typeof(passDef.displayName) == "string" then passDef.displayName else passKey
				sendToastSafe(player, "success", string.format("Game Pass '%s' resmi aktif! Terima kasih dukungannya!", disp))
				notifyPlayerStateChanged(player)
				break
			end
		end
	end)

	for _, pl in ipairs(Players:GetPlayers()) do
		MonetizationService.initPlayer(pl)
	end
end

return MonetizationService
