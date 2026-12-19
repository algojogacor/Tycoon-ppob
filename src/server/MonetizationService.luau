--!strict
-- MonetizationService.luau
-- Layanan monetisasi server-authoritative Batch 1 Soft Launch:
-- 1. Anti-P2W: 0 cash pack, 0 x2_komisi permanen, Boost komisi strictly +50% (1.5x).
-- 2. Free-trial safe GamePass ownership via GetPassOwnershipAsync (.Owned vs .Active).
--    Hadiah permanen 1x (starter_juragan) HANYA diberikan saat Owned == true & belum pernah diklaim.
-- 3. Idempotent ProcessReceipt berbasis ring buffer PurchaseId (maks 80) + in-flight lock + rollback atomik.
-- 4. Durasi berbasis waktu asli dunia nyata (os.time()), tersimpan di DataStore & sinkron lintas server.
-- 5. Donasi sukarela 6 tingkat (0 efek gameplay) + Papan Donatur Global (OrderedDataStore) + cache aman kuota.
-- 6. Funnel Analitik (OfferViewed -> OfferClicked -> PromptOpened -> Purchased / Cancelled).
-- 7. Slot Langganan (sub_paguyuban) siap pakai tetapi NONAKTIF sampai ID diaktifkan.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local QuestsConfig = require(ReplicatedStorage.Shared.Config.QuestsConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local AnalyticsService = require(script.Parent.AnalyticsService)
local DataService = require(script.Parent.DataService)
local DataTemplate = require(script.Parent.DataTemplate)
local EventService = require(script.Parent.EventService)
local PlotService = require(script.Parent.PlotService)

local MonetizationService = {}

local MAX_PROCESSED_RECEIPTS = 80
local MAX_PURCHASE_HISTORY = 40
local IS_STUDIO = RunService:IsStudio()
local DONOR_STORE_NAME = if IS_STUDIO
	then MonetizationConfig.DonorBoardStoreStudio
	else MonetizationConfig.DonorBoardStoreLive
local DONOR_BOARD_REFRESH_SEC = 45
local ACTION_COOLDOWN_SEC = 0.25

local ALL_PASS_KEYS: { string } = {}
for _, k in ipairs(MonetizationConfig.Batch1PassOrder) do
	table.insert(ALL_PASS_KEYS, k)
end
for _, k in ipairs(MonetizationConfig.Batch1CosmeticOrder) do
	table.insert(ALL_PASS_KEYS, k)
end

type DonorBoardEntry = {
	userId: number,
	displayName: string,
	totalRobux: number,
	title: string,
}

local initialized = false
local remotesFolder: Folder? = nil
local activePassesByPlayer: { [any]: { [string]: boolean } } = {} -- Owned ATAU Free Trial (live only, tidak disimpan)
local ownedPassesByPlayer: { [any]: { [string]: boolean } } = {} -- Hanya Owned permanen
local trialOnlyPassesByPlayer: { [any]: { [string]: boolean } } = {}
local subscriptionActiveByPlayer: { [Player]: boolean } = {}
local pendingPromptCtxByPlayer: { [Player]: { itemKey: string, category: string, surface: string, sessionId: string } } = {}
local lastActionAtByPlayer: { [Player]: number } = {}
local receiptsInFlight: { [string]: boolean } = {}
local stateChangedListeners: { (any) -> () } = {}

local donorBoardCache: { DonorBoardEntry } = {}
local donorBoardCacheUpdatedAt = 0
local donorNameCache: { [number]: string } = {}
local donorStore: OrderedDataStore? = nil
local donorStoreChecked = false
local donorBoardListeners: { ({ DonorBoardEntry }) -> () } = {}

local cachedEconomyService: any = nil
local cachedCustomerService: any = nil
local cachedEmployeeService: any = nil
local cachedTransactionService: any = nil
local cachedNightService: any = nil

local function isFiniteNumber(v: any): boolean
	return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function getService(name: string, cached: any): any
	if cached then
		return cached
	end
	local mod = script.Parent:FindFirstChild(name)
	if mod and mod:IsA("ModuleScript") then
		local ok, svc = pcall(require, mod)
		if ok and typeof(svc) == "table" then
			return svc
		end
	end
	return nil
end

local function getEconomyService(): any
	cachedEconomyService = getService("EconomyService", cachedEconomyService)
	return cachedEconomyService
end

local function getCustomerService(): any
	cachedCustomerService = getService("CustomerService", cachedCustomerService)
	return cachedCustomerService
end

local function getEmployeeService(): any
	cachedEmployeeService = getService("EmployeeService", cachedEmployeeService)
	return cachedEmployeeService
end

local function getTransactionService(): any
	cachedTransactionService = getService("TransactionService", cachedTransactionService)
	return cachedTransactionService
end

local function getNightService(): any
	cachedNightService = getService("NightSecurityService", cachedNightService)
	return cachedNightService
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

local function broadcastToastAll(level: "info" | "warn" | "error" | "success", text: string)
	local folder = resolveRemotesFolder()
	local toastRemote = folder and folder:FindFirstChild(RemotesContract.ServerToClient.NotificationToast)
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Parent then
			if toastRemote and toastRemote:IsA("RemoteEvent") then
				toastRemote:FireClient(pl, { level = level, text = text })
			else
				sendToastSafe(pl, level, text)
			end
		end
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

local function ensureMonetizationBucket(data: any): Types.MonetizationSaveData
	if typeof(data.monetization) ~= "table" then
		data.monetization = DataTemplate.createDefaultMonetization()
	end
	local m = data.monetization
	if typeof(m.ownedPassesBackup) ~= "table" then
		m.ownedPassesBackup = {}
	end
	if typeof(m.starterBundleClaimed) ~= "boolean" then
		m.starterBundleClaimed = false
	end
	if not isFiniteNumber(m.coffeeBuffExpiresAt) then
		m.coffeeBuffExpiresAt = 0
	end
	if not isFiniteNumber(m.boostMultiplier) or m.boostMultiplier < 1.0 then
		m.boostMultiplier = 1.5
	end
	if not isFiniteNumber(m.kopiInventory) then
		m.kopiInventory = 0
	end
	if not isFiniteNumber(m.bankSkipCoupons) then
		m.bankSkipCoupons = 0
	end
	if not isFiniteNumber(m.vipInviteTokens) then
		m.vipInviteTokens = 0
	end
	if typeof(m.equippedRollingColor) ~= "string" then
		m.equippedRollingColor = "klasik"
	end
	if typeof(m.equippedUniform) ~= "string" then
		m.equippedUniform = "none"
	end
	if typeof(m.equippedSignTheme) ~= "string" then
		m.equippedSignTheme = "klasik"
	end
	if not isFiniteNumber(m.totalDonatedRobux) then
		m.totalDonatedRobux = 0
	end
	if not isFiniteNumber(m.donationCount) then
		m.donationCount = 0
	end
	if typeof(m.subscriptionDailyClaimDayKey) ~= "string" then
		m.subscriptionDailyClaimDayKey = ""
	end
	if typeof(m.purchaseHistory) ~= "table" then
		m.purchaseHistory = {}
	end
	return m :: Types.MonetizationSaveData
end

local function getDonorStore(): OrderedDataStore?
	if donorStoreChecked then
		return donorStore
	end
	donorStoreChecked = true
	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetOrderedDataStore(DONOR_STORE_NAME)
	end)
	if ok and storeOrErr then
		donorStore = storeOrErr
	end
	return donorStore
end

local function resolveDonorDisplayName(userId: number): string
	local online = Players:GetPlayerByUserId(userId)
	if online then
		donorNameCache[userId] = online.DisplayName
		return online.DisplayName
	end
	if donorNameCache[userId] then
		return donorNameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and typeof(name) == "string" and name ~= "" then
		donorNameCache[userId] = name
		return name
	end
	return "Warga #" .. tostring(userId)
end

local function notifyDonorBoardListeners()
	local snap = table.clone(donorBoardCache)
	for _, cb in ipairs(donorBoardListeners) do
		pcall(cb, snap)
	end
end

local function mergeLocalDonorsIntoCache()
	local byUser: { [number]: DonorBoardEntry } = {}
	for _, e in ipairs(donorBoardCache) do
		byUser[e.userId] = e
	end
	for _, pl in ipairs(Players:GetPlayers()) do
		local d = resolvePlayerData(pl)
		if d then
			local m = ensureMonetizationBucket(d)
			if m.totalDonatedRobux > 0 then
				local tier = MonetizationConfig.getDonorTier(m.totalDonatedRobux)
				byUser[pl.UserId] = {
					userId = pl.UserId,
					displayName = pl.DisplayName,
					totalRobux = math.floor(m.totalDonatedRobux),
					title = if tier then tier.title else "Sahabat Loket",
				}
			end
		end
	end
	local list: { DonorBoardEntry } = {}
	for _, e in pairs(byUser) do
		table.insert(list, e)
	end
	table.sort(list, function(a, b)
		if a.totalRobux ~= b.totalRobux then
			return a.totalRobux > b.totalRobux
		end
		return a.displayName < b.displayName
	end)
	while #list > 10 do
		table.remove(list)
	end
	donorBoardCache = list
end

function MonetizationService.refreshDonorBoard(force: boolean?): { DonorBoardEntry }
	local now = os.clock()
	if not force and (now - donorBoardCacheUpdatedAt) < DONOR_BOARD_REFRESH_SEC and #donorBoardCache > 0 then
		return table.clone(donorBoardCache)
	end
	donorBoardCacheUpdatedAt = now

	local store = getDonorStore()
	if store and not IS_STUDIO then
		local ok, pages = pcall(function()
			return store:GetSortedAsync(false, 10)
		end)
		if ok and pages then
			local okPage, entries = pcall(function()
				return pages:GetCurrentPage()
			end)
			if okPage and typeof(entries) == "table" then
				local out: { DonorBoardEntry } = {}
				for _, entry in ipairs(entries) do
					local uid = tonumber(entry.key)
					local total = math.floor(tonumber(entry.value) or 0)
					if uid and total > 0 then
						local tier = MonetizationConfig.getDonorTier(total)
						table.insert(out, {
							userId = uid,
							displayName = resolveDonorDisplayName(uid),
							totalRobux = total,
							title = if tier then tier.title else "Sahabat Loket",
						})
					end
				end
				donorBoardCache = out
			end
		end
	end

	mergeLocalDonorsIntoCache()
	notifyDonorBoardListeners()
	return table.clone(donorBoardCache)
end

local function recordDonorScore(player: Player, totalRobux: number)
	local cleanTotal = math.max(0, math.floor(totalRobux))
	if cleanTotal <= 0 then
		return
	end
	donorNameCache[player.UserId] = player.DisplayName
	mergeLocalDonorsIntoCache()
	notifyDonorBoardListeners()

	local store = getDonorStore()
	if store and not IS_STUDIO then
		task.spawn(function()
			local ok = pcall(function()
				store:SetAsync(tostring(player.UserId), cleanTotal)
			end)
			if not ok then
				warn("[MONETIZE] Gagal menyimpan skor Papan Donatur ke OrderedDataStore")
			end
		end)
	end
end

function MonetizationService.onDonorBoardUpdated(cb: ({ DonorBoardEntry }) -> ())
	if typeof(cb) == "function" then
		table.insert(donorBoardListeners, cb)
	end
end

function MonetizationService.getDonorBoard(): { DonorBoardEntry }
	if #donorBoardCache == 0 then
		return MonetizationService.refreshDonorBoard(false)
	end
	return table.clone(donorBoardCache)
end

local function applyPlayerCosmeticsAndDecor(player: any)
	local data = resolvePlayerData(player)
	if not data then
		return
	end
	local m = ensureMonetizationBucket(data)
	local owned = ownedPassesByPlayer[player] or {}
	local active = activePassesByPlayer[player] or {}

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		local plot = PlotService.getPlotModel(plotIndex)
		if plot then
			plot:SetAttribute("IsVIPLoket", active.vip_loket == true)
			plot:SetAttribute("HasTarifPremium", active.tarif_premium == true)
			plot:SetAttribute("HasSeriKilat", active.fast_process_2x == true)
			plot:SetAttribute("HasRollingAuto", active.rolling_auto == true)
		end

		local plotAny: any = PlotService
		if typeof(plotAny.applyMonetizationPlotDecor) == "function" then
			pcall(plotAny.applyMonetizationPlotDecor, plotIndex, {
				vipLoket = active.vip_loket == true,
				tarifPremium = active.tarif_premium == true,
				seriKilat = active.fast_process_2x == true,
			})
		end

		local signKey = m.equippedSignTheme
		if not MonetizationConfig.isSignThemeUnlockedByPasses(signKey, active) then
			signKey = "klasik"
		end
		if typeof(plotAny.applySignTheme) == "function" then
			pcall(plotAny.applySignTheme, plotIndex, signKey)
		end

		local rollKey = m.equippedRollingColor
		if rollKey ~= "klasik" and active.cos_rolling_colors ~= true then
			rollKey = "klasik"
		end
		local night = getNightService()
		if night and typeof(night.applyRollingDoorColor) == "function" then
			pcall(night.applyRollingDoorColor, plotIndex, rollKey)
		end
	end

	local uniformKey = m.equippedUniform
	if not MonetizationConfig.isUniformUnlockedByPasses(uniformKey, active) then
		uniformKey = "none"
	end
	local plotAny2: any = PlotService
	if isRealPlayer(player) and typeof(plotAny2.applyPlayerUniform) == "function" then
		pcall(plotAny2.applyPlayerUniform, player, uniformKey)
	end

	if isRealPlayer(player) then
		local rbxPlayer = player :: Player
		local tier = MonetizationConfig.getDonorTier(m.totalDonatedRobux)
		rbxPlayer:SetAttribute("DonorTitle", if tier then tier.title else "")
		rbxPlayer:SetAttribute("TotalDonatedRobux", math.floor(m.totalDonatedRobux))
		rbxPlayer:SetAttribute("HasVIPLoket", active.vip_loket == true)
		rbxPlayer:SetAttribute("HasRollingAuto", active.rolling_auto == true)
		rbxPlayer:SetAttribute("HasTarifPremium", active.tarif_premium == true)
		rbxPlayer:SetAttribute("BankSkipCoupons", math.floor(m.bankSkipCoupons))
		rbxPlayer:SetAttribute("KopiInventory", math.floor(m.kopiInventory))
		rbxPlayer:SetAttribute("VipInviteTokens", math.floor(m.vipInviteTokens))
		rbxPlayer:SetAttribute("CoffeeBuffExpiresAt", math.floor(m.coffeeBuffExpiresAt))
		rbxPlayer:SetAttribute("BoostExpiresAt", math.floor(data.boostExpiresAt or 0))
		rbxPlayer:SetAttribute("StarterBundleOwned", owned.starter_juragan == true)
	end
end

local function applyLivePassSideEffects(player: any, passKey: string, isActive: boolean)
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if (passKey == "auto_collect") and plotIndex then
		local emp = getEmployeeService()
		if emp then
			if isActive and typeof(emp.flushAllTraysDirectToCash) == "function" then
				emp.flushAllTraysDirectToCash(player, plotIndex)
			end
			if typeof(emp.syncPlotEmployees) == "function" then
				emp.syncPlotEmployees(plotIndex, player)
			end
		end
	end
	applyPlayerCosmeticsAndDecor(player)
end

-- Grant 1x permanen khusus Bundle Pemula HANYA bila Owned == true (BUKAN free trial!)
local function grantStarterBundleIfEligible(player: Player)
	if ownedPassesByPlayer[player] == nil or ownedPassesByPlayer[player].starter_juragan ~= true then
		return
	end
	local data = resolvePlayerData(player)
	if not data then
		return
	end
	local m = ensureMonetizationBucket(data)
	if m.starterBundleClaimed then
		return
	end
	local def = MonetizationConfig.GamePasses.starter_juragan
	local grants = def and def.starterGrants
	if not grants then
		return
	end

	local prevDeposit = data.depositBalance
	local prevKopi = m.kopiInventory
	local prevCoupons = m.bankSkipCoupons
	local prevUniform = m.equippedUniform
	local prevSign = m.equippedSignTheme

	m.starterBundleClaimed = true
	m.kopiInventory += grants.kopiCount
	m.bankSkipCoupons += grants.bankCoupons
	if m.equippedUniform == "none" then
		m.equippedUniform = grants.uniformKey
	end
	if m.equippedSignTheme == "klasik" then
		m.equippedSignTheme = grants.signThemeKey
	end
	local econ = getEconomyService()
	if econ and typeof(econ.addDepositBalance) == "function" then
		econ.addDepositBalance(player, grants.depositRupiah, "StarterBundle")
	else
		data.depositBalance = math.max(0, math.floor(tonumber(data.depositBalance) or 0)) + grants.depositRupiah
	end

	local okCall, okSave = pcall(DataService.savePlayer, player, false)
	if not okCall or not okSave then
		-- Rollback bila save gagal agar bisa dicoba lagi tanpa duplikasi
		m.starterBundleClaimed = false
		m.kopiInventory = prevKopi
		m.bankSkipCoupons = prevCoupons
		m.equippedUniform = prevUniform
		m.equippedSignTheme = prevSign
		data.depositBalance = prevDeposit
		return
	end

	applyPlayerCosmeticsAndDecor(player)
	sendToastSafe(
		player,
		"success",
		"Paket Modal Awal Juragan aktif! Rompi, Bingkai Emas, 2 Kopi Lembur, 1 Kupon Bank, & Deposit Rp50.000 siap dipakai!"
	)
end

local function buildSyncPayload(player: Player): { [string]: any }
	local data = resolvePlayerData(player)
	local m = if data then ensureMonetizationBucket(data) else DataTemplate.createDefaultMonetization()
	local now = os.time()
	local boostExp = if data and isFiniteNumber(data.boostExpiresAt) then math.floor(data.boostExpiresAt) else 0
	local coffeeExp = if isFiniteNumber(m.coffeeBuffExpiresAt) then math.floor(m.coffeeBuffExpiresAt) else 0
	local tier = MonetizationConfig.getDonorTier(m.totalDonatedRobux)
	local todayKey = QuestsConfig.getUtcDayKey(now)
	local subDef = MonetizationConfig.Subscription
	local subActive = subDef.enabled and subscriptionActiveByPlayer[player] == true

	return {
		ownedPasses = MonetizationService.getOwnedPasses(player), -- aktif (Owned atau Trial)
		permanentPasses = MonetizationService.getPermanentOwnedPasses(player),
		trialPasses = if trialOnlyPassesByPlayer[player] then table.clone(trialOnlyPassesByPlayer[player]) else {},
		starterBundleClaimed = m.starterBundleClaimed == true,
		boostExpiresAt = boostExp,
		boostRemainingSec = math.max(0, boostExp - now),
		boostMultiplier = if boostExp > now then 1.5 else 1.0,
		coffeeBuffExpiresAt = coffeeExp,
		coffeeBuffRemainingSec = math.max(0, coffeeExp - now),
		kopiInventory = math.floor(m.kopiInventory or 0),
		bankSkipCoupons = math.floor(m.bankSkipCoupons or 0),
		vipInviteTokens = math.floor(m.vipInviteTokens or 0),
		equippedRollingColor = m.equippedRollingColor,
		equippedUniform = m.equippedUniform,
		equippedSignTheme = m.equippedSignTheme,
		totalDonatedRobux = math.floor(m.totalDonatedRobux or 0),
		donationCount = math.floor(m.donationCount or 0),
		donorTitle = if tier then tier.title else "",
		donorBoard = MonetizationService.getDonorBoard(),
		subscription = {
			enabled = subDef.enabled,
			active = subActive,
			canClaimDaily = subActive and m.subscriptionDailyClaimDayKey ~= todayKey,
		},
		serverTime = now,
	}
end

local function pushMonetizationSync(player: any)
	if not isRealPlayer(player) or not (player :: Player).Parent then
		return
	end
	local folder = resolveRemotesFolder()
	local remoteName = (RemotesContract.ServerToClient :: any).MonetizationSync or "MonetizationSync"
	local syncRemote = folder and folder:FindFirstChild(remoteName)
	if syncRemote and syncRemote:IsA("RemoteEvent") then
		syncRemote:FireClient(player :: Player, buildSyncPayload(player :: Player))
	end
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
	applyPlayerCosmeticsAndDecor(rbxPlayer)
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
	pushMonetizationSync(rbxPlayer)
end

-- Free-trial-safe GamePass ownership query: pisahkan Owned permanen vs Active (termasuk free trial)
local function queryPassOwnership(player: Player, passId: number): (boolean, boolean, boolean)
	local mpAny: any = MarketplaceService
	if typeof(mpAny.GetPassOwnershipAsync) == "function" then
		local ok, info = pcall(function()
			return mpAny:GetPassOwnershipAsync(player, passId)
		end)
		if ok and typeof(info) == "table" then
			local owned = info.Owned == true
			local active = info.Active == true or owned
			return true, owned, active
		end
	end
	local okLegacy, ownsLegacy = pcall(
		MarketplaceService.UserOwnsGamePassAsync,
		MarketplaceService,
		player.UserId,
		passId
	)
	if okLegacy then
		local isOwned = ownsLegacy == true
		return true, isOwned, isOwned
	end
	return false, false, false
end

local function checkSubscriptionStatus(player: Player)
	local subDef = MonetizationConfig.Subscription
	if not subDef.enabled or subDef.id == "" then
		subscriptionActiveByPlayer[player] = false
		return
	end
	local ok, status = pcall(function()
		return MarketplaceService:GetUserSubscriptionStatusAsync(player, subDef.id)
	end)
	if ok and typeof(status) == "table" then
		subscriptionActiveByPlayer[player] = status.IsSubscribed == true
		pushMonetizationSync(player)
	end
end

function MonetizationService.onStateChanged(cb: (any) -> ())
	if typeof(cb) == "function" then
		table.insert(stateChangedListeners, cb)
	end
end

-- Mengembalikan true bila pass AKTIF (permanen atau free trial berjalan) — untuk benefit live unsaved!
function MonetizationService.hasPass(player: any, passKey: string): boolean
	if player == nil or typeof(passKey) ~= "string" then
		return false
	end
	local bucket = activePassesByPlayer[player]
	if bucket and bucket[passKey] == true then
		return true
	end
	return false
end

-- Mengembalikan true HANYA bila pass dibeli permanen (BUKAN free trial!) — untuk grant permanen!
function MonetizationService.ownsPassPermanently(player: any, passKey: string): boolean
	if player == nil or typeof(passKey) ~= "string" then
		return false
	end
	local bucket = ownedPassesByPlayer[player]
	return bucket ~= nil and bucket[passKey] == true
end

function MonetizationService.getOwnedPasses(player: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if player == nil then
		return out
	end
	local bucket = activePassesByPlayer[player]
	for _, passKey in ipairs(ALL_PASS_KEYS) do
		if bucket and bucket[passKey] == true then
			out[passKey] = true
		end
	end
	return out
end

function MonetizationService.getPermanentOwnedPasses(player: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if player == nil then
		return out
	end
	local bucket = ownedPassesByPlayer[player]
	for _, passKey in ipairs(ALL_PASS_KEYS) do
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
	return math.max(0, exp - os.time())
end

function MonetizationService.getCoffeeBuffRemainingSec(player: any): number
	if player == nil then
		return 0
	end
	local data = resolvePlayerData(player)
	if not data then
		return 0
	end
	local m = ensureMonetizationBucket(data)
	return math.max(0, math.floor(m.coffeeBuffExpiresAt) - os.time())
end

function MonetizationService.getBankSkipCoupons(player: any): number
	local data = resolvePlayerData(player)
	if not data then
		return 0
	end
	local m = ensureMonetizationBucket(data)
	return math.max(0, math.floor(m.bankSkipCoupons))
end

function MonetizationService.consumeBankSkipCoupon(player: Player): boolean
	local data = resolvePlayerData(player)
	if not data then
		return false
	end
	local m = ensureMonetizationBucket(data)
	if m.bankSkipCoupons <= 0 then
		return false
	end
	m.bankSkipCoupons -= 1
	pushMonetizationSync(player)
	return true
end

function MonetizationService.getEquippedCosmetics(player: any): { rollingColor: string, uniform: string, signTheme: string }
	local data = resolvePlayerData(player)
	if not data then
		return { rollingColor = "klasik", uniform = "none", signTheme = "klasik" }
	end
	local m = ensureMonetizationBucket(data)
	local active = activePassesByPlayer[player] or {}
	return {
		rollingColor = if active.cos_rolling_colors == true then m.equippedRollingColor else "klasik",
		uniform = if MonetizationConfig.isUniformUnlockedByPasses(m.equippedUniform, active) then m.equippedUniform else "none",
		signTheme = if MonetizationConfig.isSignThemeUnlockedByPasses(m.equippedSignTheme, active) then m.equippedSignTheme else "klasik",
	}
end

function MonetizationService.initPlayer(player: any)
	if player == nil then
		return
	end
	activePassesByPlayer[player] = activePassesByPlayer[player] or {}
	ownedPassesByPlayer[player] = ownedPassesByPlayer[player] or {}
	trialOnlyPassesByPlayer[player] = trialOnlyPassesByPlayer[player] or {}

	local data = resolvePlayerData(player)
	local m = if data then ensureMonetizationBucket(data) else nil

	if isRealPlayer(player) then
		local rbxPlayer = player :: Player
		-- Sinkronkan cadangan kepemilikan DataStore hanya sebagai seed sementara sebelum verifikasi API live
		if m and m.totalDonatedRobux > 0 then
			donorNameCache[rbxPlayer.UserId] = rbxPlayer.DisplayName
		end

		for passKey, passDef in pairs(MonetizationConfig.GamePasses) do
			if isFiniteNumber(passDef.id) and passDef.id > 0 then
				local passId = math.floor(passDef.id)
				task.spawn(function()
					if not rbxPlayer.Parent then
						return
					end
					local ok, isOwned, isActive = queryPassOwnership(rbxPlayer, passId)
					if not ok then
						-- Jangan pernah menurunkan status jika API gagal; gunakan status saat ini / backup
						return
					end
					if not rbxPlayer.Parent or not activePassesByPlayer[rbxPlayer] then
						return
					end
					if isOwned then
						ownedPassesByPlayer[rbxPlayer][passKey] = true
						trialOnlyPassesByPlayer[rbxPlayer][passKey] = nil
						if m then
							m.ownedPassesBackup[passKey] = true
						end
					elseif isActive then
						trialOnlyPassesByPlayer[rbxPlayer][passKey] = true
					end
					if isActive then
						activePassesByPlayer[rbxPlayer][passKey] = true
						applyLivePassSideEffects(rbxPlayer, passKey, true)
						if isOwned and passKey == "starter_juragan" then
							grantStarterBundleIfEligible(rbxPlayer)
						end
						notifyPlayerStateChanged(rbxPlayer)
					end
				end)
			end
		end

		task.spawn(function()
			checkSubscriptionStatus(rbxPlayer)
			if rbxPlayer.Parent then
				pushMonetizationSync(rbxPlayer)
				local night = getNightService()
				if night and typeof(night.refreshPlayerCoffeeState) == "function" then
					pcall(night.refreshPlayerCoffeeState, rbxPlayer)
				end
			end
		end)
	end
end

function MonetizationService.cleanupPlayer(player: any)
	if player ~= nil then
		activePassesByPlayer[player] = nil
		ownedPassesByPlayer[player] = nil
		trialOnlyPassesByPlayer[player] = nil
		if isRealPlayer(player) then
			local rbxPlayer = player :: Player
			subscriptionActiveByPlayer[rbxPlayer] = nil
			pendingPromptCtxByPlayer[rbxPlayer] = nil
			lastActionAtByPlayer[rbxPlayer] = nil
		end
	end
end

local function isItemCurrentlyForSale(itemKind: "gamepass" | "devproduct", assetId: number): (boolean, number?)
	local infoType = if itemKind == "gamepass" then Enum.InfoType.GamePass else Enum.InfoType.Product
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(assetId, infoType)
	end)
	if ok and typeof(info) == "table" then
		local forSale = info.IsForSale == true
		local price = if isFiniteNumber(info.PriceInRobux) then math.floor(info.PriceInRobux) else nil
		return forSale, price
	end
	-- Bila GetProductInfo gagal karena rate-limit/timeout sementara, jangan matikan katalog Studio tapi catat
	return IS_STUDIO, nil
end

function MonetizationService.requestPurchase(
	player: Player,
	rawItemKey: any,
	surface: string?,
	funnelSessionId: string?
): (boolean, string?)
	if not isRealPlayer(player) or not player.Parent then
		return false, "Pemain tidak valid."
	end
	if typeof(rawItemKey) ~= "string" or rawItemKey == "" or #rawItemKey > 64 then
		sendToastSafe(player, "warn", "Pilihan paket tidak valid.")
		return false, "Pilihan paket tidak valid."
	end
	local trimmed = string.match(rawItemKey, "^%s*(.-)%s*$") or ""
	if string.sub(trimmed, 1, 6) == "draft:" then
		trimmed = string.sub(trimmed, 7)
	end
	local itemKind, itemDef = MonetizationConfig.getItem(trimmed)
	if not itemKind or not itemDef then
		sendToastSafe(player, "warn", "Item belum tersedia di katalog loket.")
		return false, "Item tidak ditemukan."
	end

	local cleanSurface = if typeof(surface) == "string" and #surface <= 32 then surface else "katalog_meja"
	local sessionId = if typeof(funnelSessionId) == "string" and funnelSessionId ~= ""
		then string.sub(funnelSessionId, 1, 64)
		else HttpService:GenerateGUID(false)
	local assetId = if isFiniteNumber(itemDef.id) then math.floor(itemDef.id) else 0
	local displayName = tostring(itemDef.displayName or trimmed)

	if itemKind == "gamepass" and MonetizationService.ownsPassPermanently(player, trimmed) then
		local msg = string.format("'%s' sudah aktif permanen di akunmu!", displayName)
		sendToastSafe(player, "info", msg)
		return false, msg
	end

	if assetId <= 0 then
		local msg = string.format("'%s' belum dijual saat ini.", displayName)
		sendToastSafe(player, "info", msg)
		return false, msg
	end

	local forSale, livePrice = isItemCurrentlyForSale(itemKind, assetId)
	if not forSale then
		local msg = string.format("'%s' sedang tidak dijual.", displayName)
		sendToastSafe(player, "warn", msg)
		return false, msg
	end

	AnalyticsService.logFunnelStep(player, "MonetizationFunnel", sessionId, 3, "PromptOpened", {
		itemKey = trimmed,
		category = tostring(itemDef.category or itemKind),
		surface = cleanSurface,
	})
	AnalyticsService.logCustom(player, "monetization_prompt_opened", livePrice or itemDef.fallbackPriceRobux or 0, {
		itemKey = trimmed,
		category = tostring(itemDef.category or itemKind),
		surface = cleanSurface,
	})

	pendingPromptCtxByPlayer[player] = {
		itemKey = trimmed,
		category = tostring(itemDef.category or itemKind),
		surface = cleanSurface,
		sessionId = sessionId,
	}

	if itemKind == "gamepass" then
		local ok = pcall(function()
			MarketplaceService:PromptGamePassPurchase(player, assetId)
		end)
		if not ok then
			warn("[MONETIZE] PromptGamePassPurchase gagal")
			return false, "Gagal membuka jendela pembelian."
		end
	else
		local ok = pcall(function()
			MarketplaceService:PromptProductPurchase(player, assetId)
		end)
		if not ok then
			warn("[MONETIZE] PromptProductPurchase gagal")
			return false, "Gagal membuka jendela pembelian."
		end
	end
	return true, nil
end

-- Kompatibilitas lama bila masih dipanggil ShopModal/bridge
function MonetizationService.handleDraftAction(player: Player, rawItemKey: any): (boolean, string?)
	return MonetizationService.requestPurchase(player, rawItemKey, "toko_peralatan", nil)
end

local function resolveProductKeyFromReceipt(receiptInfo: { [string]: any }): string?
	local productsMap = MonetizationConfig.DeveloperProducts
	for _, candidateField in ipairs({ "productKey", "ProductKey", "itemKey", "key" }) do
		local rawKey = receiptInfo[candidateField]
		if typeof(rawKey) == "string" and productsMap[rawKey] ~= nil then
			return rawKey
		end
	end
	local rawProdId = receiptInfo.ProductId
	if typeof(rawProdId) == "string" and productsMap[rawProdId] ~= nil then
		return rawProdId
	end
	if isFiniteNumber(rawProdId) and (rawProdId :: number) > 0 then
		local targetId = math.floor(rawProdId :: number)
		for key, def in pairs(productsMap) do
			if isFiniteNumber(def.id) and math.floor(def.id) == targetId then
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
	if receiptsInFlight[purchaseId] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if table.find(receipts, purchaseId) ~= nil then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local productKey = resolveProductKeyFromReceipt(receiptInfo)
	if not productKey then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local def = MonetizationConfig.DeveloperProducts[productKey]
	if not def then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	receiptsInFlight[purchaseId] = true
	local mon = ensureMonetizationBucket(dataAny)

	-- Snapshot lengkap untuk rollback atomik bila save gagal
	local prevDeposit = data.depositBalance
	local prevBoostExp = data.boostExpiresAt
	local prevBoostMult = mon.boostMultiplier
	local prevCoffeeExp = mon.coffeeBuffExpiresAt
	local prevCoupons = mon.bankSkipCoupons
	local prevVipTokens = mon.vipInviteTokens
	local prevDonated = mon.totalDonatedRobux
	local prevDonCount = mon.donationCount
	local prevHistory = table.clone(mon.purchaseHistory)
	local prevReceipts = table.clone(receipts)

	local now = os.time()
	local toastMessage: string? = nil
	local broadcastMsg: string? = nil
	local currencySpent = if isFiniteNumber(receiptInfo.CurrencySpent) and receiptInfo.CurrencySpent > 0
		then math.floor(receiptInfo.CurrencySpent)
		else def.fallbackPriceRobux
	local econ = getEconomyService()

	if productKey == "kopi_lembur" then
		local dur = def.durationRealSec or 900
		local baseExp = math.max(now, math.floor(mon.coffeeBuffExpiresAt))
		mon.coffeeBuffExpiresAt = baseExp + dur
		toastMessage = "Kopi Tubruk Lembur aktif! Bugar & gesit +15 menit waktu asli."
	elseif productKey == "kupon_bank_3x" then
		local qty = def.couponCount or 3
		mon.bankSkipCoupons += qty
		toastMessage = string.format("+%d Kupon Jalur Cepat Bank tersimpan di akunmu!", qty)
	elseif productKey == "deposit_darurat" then
		local amt = def.depositReward or 150000
		if econ and typeof(econ.addDepositBalance) == "function" then
			econ.addDepositBalance(targetPlayer, amt, "DevProduct_DepositDarurat")
		else
			data.depositBalance = math.max(0, math.floor(tonumber(data.depositBalance) or 0)) + amt
		end
		toastMessage = string.format("Deposit Darurat masuk! Saldo Deposit +%s.", FormatUtil.formatRupiah(amt))
	elseif productKey == "boost_komisi_30m" or productKey == "boost_komisi_60m" then
		local dur = def.durationRealSec or 1800
		local baseExp = math.max(now, math.floor(data.boostExpiresAt or 0))
		data.boostExpiresAt = baseExp + dur
		mon.boostMultiplier = 1.5
		toastMessage = string.format(
			"Spanduk Promo +50%% aktif +%s! (tetap jalan walau pindah server)",
			def.durationLabel or (tostring(math.floor(dur / 60)) .. " Menit Asli")
		)
	elseif productKey == "traktir_kampung_event" then
		local dur = def.durationRealSec or 600
		EventService.startServerBlessingEvent(targetPlayer.DisplayName, dur)
		broadcastMsg = string.format(
			"%s menggelar Selamatan Berkah! Suasana Jumat Berkah aktif %d menit waktu asli se-server!",
			targetPlayer.DisplayName,
			math.floor(dur / 60)
		)
		toastMessage = "Selamatan Berkah Kampung aktif untuk semua pemain di server selama 10 menit asli!"
	elseif productKey == "spawn_vip_customer" then
		local plotIndex = PlotService.getPlayerPlotIndex(targetPlayer)
		local spawned = false
		if plotIndex then
			local custSvc = getCustomerService()
			if custSvc and typeof(custSvc.spawnVIPCustomer) == "function" then
				spawned = custSvc.spawnVIPCustomer(plotIndex) == true
			end
		end
		if spawned then
			toastMessage = "Undangan berhasil! Tamu VIP Juragan sedang menuju loketmu."
		else
			mon.vipInviteTokens += 1
			toastMessage = "Loket sedang penuh/tutup. +1 Kupon Undangan VIP disimpan di tasmu!"
		end
	elseif def.isDonation == true then
		-- 0 efek gameplay! Murni apresiasi, Papan Donatur, gelar kosmetik, & ucapan terima kasih NPC.
		mon.totalDonatedRobux += math.max(1, currencySpent)
		mon.donationCount += 1
		local lines = MonetizationConfig.ThankYouLines
		local pick = lines[((mon.donationCount - 1) % #lines) + 1]
		local tier = MonetizationConfig.getDonorTier(mon.totalDonatedRobux)
		toastMessage = string.format(
			"Terima kasih dukungannya! %s (Gelar: %s)",
			pick,
			if tier then tier.title else "Sahabat Loket"
		)
	else
		receiptsInFlight[purchaseId] = nil
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	table.insert(receipts, purchaseId)
	while #receipts > MAX_PROCESSED_RECEIPTS do
		table.remove(receipts, 1)
	end
	syncLegacyReceiptAlias(dataAny, receipts)
	table.insert(mon.purchaseHistory, productKey .. ":" .. tostring(now))
	while #mon.purchaseHistory > MAX_PURCHASE_HISTORY do
		table.remove(mon.purchaseHistory, 1)
	end

	local saveCallOk, savedOk = pcall(DataService.savePlayer, targetPlayer, false)
	if not saveCallOk or not savedOk then
		data.depositBalance = prevDeposit
		data.boostExpiresAt = prevBoostExp
		mon.boostMultiplier = prevBoostMult
		mon.coffeeBuffExpiresAt = prevCoffeeExp
		mon.bankSkipCoupons = prevCoupons
		mon.vipInviteTokens = prevVipTokens
		mon.totalDonatedRobux = prevDonated
		mon.donationCount = prevDonCount
		mon.purchaseHistory = prevHistory
		dataAny.processedReceipts = prevReceipts
		syncLegacyReceiptAlias(dataAny, prevReceipts)
		receiptsInFlight[purchaseId] = nil
		warn("[MONETIZE] ProcessReceipt gagal menyimpan ke DataStore -> NotProcessedYet")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	receiptsInFlight[purchaseId] = nil

	if productKey == "kopi_lembur" then
		local night = getNightService()
		if night and typeof(night.refreshPlayerCoffeeState) == "function" then
			pcall(night.refreshPlayerCoffeeState, targetPlayer)
		end
	elseif def.isDonation == true then
		recordDonorScore(targetPlayer, mon.totalDonatedRobux)
	end

	local ctx = pendingPromptCtxByPlayer[targetPlayer]
	local sessionId = if ctx and ctx.itemKey == productKey then ctx.sessionId else HttpService:GenerateGUID(false)
	local surface = if ctx and ctx.itemKey == productKey then ctx.surface else "katalog_meja"
	pendingPromptCtxByPlayer[targetPlayer] = nil

	AnalyticsService.logFunnelStep(targetPlayer, "MonetizationFunnel", sessionId, 4, "Purchased", {
		itemKey = productKey,
		category = tostring(def.category),
		surface = surface,
	})
	AnalyticsService.logCustom(targetPlayer, "monetization_purchased", currencySpent, {
		itemKey = productKey,
		category = tostring(def.category),
		surface = surface,
	})

	if broadcastMsg then
		broadcastToastAll("success", broadcastMsg)
	elseif toastMessage then
		sendToastSafe(targetPlayer, "success", toastMessage)
	end
	notifyPlayerStateChanged(targetPlayer)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function handleEquipCosmetic(player: Player, slot: any, value: any): (boolean, string?)
	if typeof(slot) ~= "string" or typeof(value) ~= "string" then
		return false, "Pilihan tampilan tidak valid."
	end
	local data = resolvePlayerData(player)
	if not data then
		return false, "Data belum siap."
	end
	local m = ensureMonetizationBucket(data)
	local active = activePassesByPlayer[player] or {}

	if slot == "rollingColor" then
		if value ~= "klasik" and active.cos_rolling_colors ~= true then
			return false, "Buka Katalog Cat Rolling Door dulu untuk warna ini."
		end
		m.equippedRollingColor = MonetizationConfig.getRollingColor(value).key
	elseif slot == "uniform" then
		if not MonetizationConfig.isUniformUnlockedByPasses(value, active) then
			return false, "Buka seragam ini lewat Paket Modal Awal atau Lemari Seragam Kasir."
		end
		m.equippedUniform = MonetizationConfig.getUniformStyle(value).key
	elseif slot == "signTheme" then
		if not MonetizationConfig.isSignThemeUnlockedByPasses(value, active) then
			return false, "Buka tema papan nama ini dulu."
		end
		m.equippedSignTheme = MonetizationConfig.getSignTheme(value).key
	else
		return false, "Slot tampilan tidak dikenali."
	end

	applyPlayerCosmeticsAndDecor(player)
	pushMonetizationSync(player)
	sendToastSafe(player, "success", "Tampilan loket berhasil diperbarui!")
	return true, nil
end

local function handleUseInventoryItem(player: Player, itemType: any): (boolean, string?)
	local data = resolvePlayerData(player)
	if not data then
		return false, "Data belum siap."
	end
	local m = ensureMonetizationBucket(data)
	local now = os.time()

	if itemType == "kopi" then
		if m.kopiInventory <= 0 then
			return false, "Stok Kopi Tubruk Lembur kosong."
		end
		m.kopiInventory -= 1
		m.coffeeBuffExpiresAt = math.max(now, math.floor(m.coffeeBuffExpiresAt)) + 900
		local night = getNightService()
		if night and typeof(night.refreshPlayerCoffeeState) == "function" then
			pcall(night.refreshPlayerCoffeeState, player)
		end
		sendToastSafe(player, "success", "Kopi Tubruk Lembur diminum! Bugar & gesit +15 menit asli.")
		notifyPlayerStateChanged(player)
		return true, nil
	elseif itemType == "vip_invite" then
		if m.vipInviteTokens <= 0 then
			return false, "Belum ada kupon undangan Tamu VIP."
		end
		local plotIndex = PlotService.getPlayerPlotIndex(player)
		local custSvc = getCustomerService()
		if not plotIndex or not custSvc or typeof(custSvc.spawnVIPCustomer) ~= "function" then
			return false, "Loket belum siap menerima tamu."
		end
		if custSvc.spawnVIPCustomer(plotIndex) ~= true then
			return false, "Antrean sedang penuh atau loket tutup. Coba lagi sebentar lagi."
		end
		m.vipInviteTokens -= 1
		sendToastSafe(player, "success", "Kupon dipakai! Tamu VIP Juragan sedang menuju loketmu.")
		notifyPlayerStateChanged(player)
		return true, nil
	end
	return false, "Item tidak dikenali."
end

local function handleSubscriptionDailyClaim(player: Player)
	local subDef = MonetizationConfig.Subscription
	if not subDef.enabled or subscriptionActiveByPlayer[player] ~= true then
		sendToastSafe(player, "info", "Keanggotaan Paguyuban belum aktif.")
		return
	end
	local data = resolvePlayerData(player)
	if not data then
		return
	end
	local m = ensureMonetizationBucket(data)
	local todayKey = QuestsConfig.getUtcDayKey(os.time())
	if m.subscriptionDailyClaimDayKey == todayKey then
		sendToastSafe(player, "info", "Jatah harian Paguyuban hari ini sudah diambil.")
		return
	end
	m.subscriptionDailyClaimDayKey = todayKey
	m.kopiInventory += subDef.dailyKopi
	m.bankSkipCoupons += subDef.dailyKupon
	data.cash = math.max(0, math.floor(data.cash or 0)) + subDef.dailyCash
	pcall(DataService.savePlayer, player, false)
	sendToastSafe(player, "success", "Jatah harian Paguyuban berhasil diklaim!")
	notifyPlayerStateChanged(player)
end

local function handleMonetizationRemote(player: Player, payload: any)
	if not isRealPlayer(player) or not player.Parent or typeof(payload) ~= "table" then
		return
	end
	local nowClock = os.clock()
	local lastAt = lastActionAtByPlayer[player] or -100
	local action = payload.action
	if typeof(action) ~= "string" then
		return
	end
	if action ~= "log_offer_view" and (nowClock - lastAt) < ACTION_COOLDOWN_SEC then
		return
	end
	lastActionAtByPlayer[player] = nowClock

	local surface = if typeof(payload.surface) == "string" and #payload.surface <= 32 then payload.surface else "katalog_meja"
	local sessionId = if typeof(payload.funnelSessionId) == "string" and payload.funnelSessionId ~= ""
		then string.sub(payload.funnelSessionId, 1, 64)
		else HttpService:GenerateGUID(false)

	if action == "request_sync" then
		pushMonetizationSync(player)
	elseif action == "log_offer_view" then
		local cat = if typeof(payload.category) == "string" and #payload.category <= 24 then payload.category else "all"
		AnalyticsService.logFunnelStep(player, "MonetizationFunnel", sessionId, 1, "OfferViewed", {
			category = cat,
			surface = surface,
		})
		AnalyticsService.logCustom(player, "monetization_offer_viewed", 1, {
			category = cat,
			surface = surface,
		})
	elseif action == "log_offer_click" then
		local itemKey = if typeof(payload.itemKey) == "string" then payload.itemKey else ""
		local _, def = MonetizationConfig.getItem(itemKey)
		if def then
			AnalyticsService.logFunnelStep(player, "MonetizationFunnel", sessionId, 2, "OfferClicked", {
				itemKey = itemKey,
				category = tostring(def.category),
				surface = surface,
			})
			AnalyticsService.logCustom(player, "monetization_offer_clicked", def.fallbackPriceRobux or 0, {
				itemKey = itemKey,
				category = tostring(def.category),
				surface = surface,
			})
		end
	elseif action == "request_purchase" then
		MonetizationService.requestPurchase(player, payload.itemKey, surface, sessionId)
	elseif action == "equip_cosmetic" then
		local ok, err = handleEquipCosmetic(player, payload.slot, payload.value)
		if not ok and err then
			sendToastSafe(player, "warn", err)
		end
	elseif action == "use_inventory_item" then
		local ok, err = handleUseInventoryItem(player, payload.itemType)
		if not ok and err then
			sendToastSafe(player, "warn", err)
		end
	elseif action == "claim_subscription_daily" then
		handleSubscriptionDailyClaim(player)
	end
end

function MonetizationService.setDraftPassForTest(player: any, passKey: string, owned: boolean, isTrialOnly: boolean?): boolean
	if not IS_STUDIO then
		return false
	end
	if player == nil or typeof(passKey) ~= "string" then
		return false
	end
	if not MonetizationConfig.GamePasses[passKey] then
		return false
	end
	activePassesByPlayer[player] = activePassesByPlayer[player] or {}
	ownedPassesByPlayer[player] = ownedPassesByPlayer[player] or {}
	trialOnlyPassesByPlayer[player] = trialOnlyPassesByPlayer[player] or {}

	if owned then
		activePassesByPlayer[player][passKey] = true
		if isTrialOnly then
			ownedPassesByPlayer[player][passKey] = nil
			trialOnlyPassesByPlayer[player][passKey] = true
		else
			ownedPassesByPlayer[player][passKey] = true
			trialOnlyPassesByPlayer[player][passKey] = nil
			local d = resolvePlayerData(player)
			if d then
				ensureMonetizationBucket(d).ownedPassesBackup[passKey] = true
			end
			if isRealPlayer(player) and passKey == "starter_juragan" then
				grantStarterBundleIfEligible(player :: Player)
			end
		end
	else
		activePassesByPlayer[player][passKey] = nil
		ownedPassesByPlayer[player][passKey] = nil
		trialOnlyPassesByPlayer[player][passKey] = nil
		local d = resolvePlayerData(player)
		if d then
			ensureMonetizationBucket(d).ownedPassesBackup[passKey] = nil
		end
	end
	applyLivePassSideEffects(player, passKey, owned)
	notifyPlayerStateChanged(player)
	return true
end

function MonetizationService.simulateProcessReceiptForTest(receiptInfo: any): Enum.ProductPurchaseDecision
	if not IS_STUDIO then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return processReceiptInternal(receiptInfo)
end

local function installStudioBridge()
	if not IS_STUDIO then
		return
	end
	local old = ServerScriptService:FindFirstChild("_StudioMonetizationBridge")
	if old then
		old:Destroy()
	end
	local bf = Instance.new("BindableFunction")
	bf.Name = "_StudioMonetizationBridge"
	bf.OnInvoke = function(action: string, arg1: any, arg2: any, arg3: any): (any, any)
		local pl = Players:GetPlayers()[1]
		if not pl then
			return false, "no player"
		end
		if action == "getState" then
			return true, buildSyncPayload(pl)
		elseif action == "setPass" then
			return MonetizationService.setDraftPassForTest(pl, tostring(arg1), arg2 == true, arg3 == true), buildSyncPayload(pl)
		elseif action == "simulateReceipt" then
			local prodKey = tostring(arg1)
			local pid = if typeof(arg2) == "string" and arg2 ~= "" then arg2 else ("TEST_" .. HttpService:GenerateGUID(false))
			local def = MonetizationConfig.DeveloperProducts[prodKey]
			local dec = processReceiptInternal({
				PurchaseId = pid,
				PlayerId = pl.UserId,
				player = pl,
				productKey = prodKey,
				CurrencySpent = if def then def.fallbackPriceRobux else 0,
			})
			return dec == Enum.ProductPurchaseDecision.PurchaseGranted, buildSyncPayload(pl)
		elseif action == "equipCosmetic" then
			local ok, err = handleEquipCosmetic(pl, arg1, arg2)
			return ok, err or buildSyncPayload(pl)
		elseif action == "useInventory" then
			local ok, err = handleUseInventoryItem(pl, arg1)
			return ok, err or buildSyncPayload(pl)
		elseif action == "getDonorBoard" then
			return true, MonetizationService.getDonorBoard()
		elseif action == "testRequestPurchase" then
			local ok, err = MonetizationService.requestPurchase(pl, arg1, if typeof(arg2) == "string" then arg2 else "studio_test", nil)
			return ok, err
		end
		return false, "unknown action"
	end
	bf.Parent = ServerScriptService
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

	if remotesFolder then
		local reqName = (RemotesContract.ClientToServer :: any).RequestMonetizationAction or "RequestMonetizationAction"
		local reqRemote = remotesFolder:FindFirstChild(reqName)
		if reqRemote and reqRemote:IsA("RemoteEvent") then
			reqRemote.OnServerEvent:Connect(handleMonetizationRemote)
		end
	end

	MarketplaceService.ProcessReceipt = function(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
		local okProc, decision = pcall(processReceiptInternal, receiptInfo)
		if not okProc then
			warn("[MONETIZE] ProcessReceipt runtime gagal")
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return decision
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, gamePassId: number, wasPurchased: boolean)
		if not player or not player.Parent or gamePassId <= 0 then
			return
		end
		local matchedKey: string? = nil
		local matchedDef: any = nil
		for passKey, passDef in pairs(MonetizationConfig.GamePasses) do
			if isFiniteNumber(passDef.id) and math.floor(passDef.id) == gamePassId then
				matchedKey = passKey
				matchedDef = passDef
				break
			end
		end
		if not matchedKey or not matchedDef then
			return
		end
		local ctx = pendingPromptCtxByPlayer[player]
		local sessionId = if ctx and ctx.itemKey == matchedKey then ctx.sessionId else HttpService:GenerateGUID(false)
		local surface = if ctx and ctx.itemKey == matchedKey then ctx.surface else "katalog_meja"
		pendingPromptCtxByPlayer[player] = nil

		if not wasPurchased then
			AnalyticsService.logCustom(player, "monetization_prompt_cancelled", 1, {
				itemKey = matchedKey,
				category = tostring(matchedDef.category),
				surface = surface,
			})
			return
		end

		-- Cek GetPassOwnershipAsync supaya Free Trial TIDAK dianggap milik permanen!
		local okQ, isOwned, isActive = queryPassOwnership(player, gamePassId)
		local ownedFinal = if okQ then isOwned else false
		local activeFinal = if okQ then isActive else true

		activePassesByPlayer[player] = activePassesByPlayer[player] or {}
		ownedPassesByPlayer[player] = ownedPassesByPlayer[player] or {}
		trialOnlyPassesByPlayer[player] = trialOnlyPassesByPlayer[player] or {}

		if activeFinal then
			activePassesByPlayer[player][matchedKey] = true
		end
		if ownedFinal then
			ownedPassesByPlayer[player][matchedKey] = true
			trialOnlyPassesByPlayer[player][matchedKey] = nil
			local data = resolvePlayerData(player)
			if data then
				ensureMonetizationBucket(data).ownedPassesBackup[matchedKey] = true
				pcall(DataService.savePlayer, player, false)
			end
			if matchedKey == "starter_juragan" then
				grantStarterBundleIfEligible(player)
			end
		elseif activeFinal then
			trialOnlyPassesByPlayer[player][matchedKey] = true
		end

		applyLivePassSideEffects(player, matchedKey, activeFinal)
		AnalyticsService.logFunnelStep(player, "MonetizationFunnel", sessionId, 4, "Purchased", {
			itemKey = matchedKey,
			category = tostring(matchedDef.category),
			surface = surface,
		})
		AnalyticsService.logCustom(player, "monetization_purchased", matchedDef.fallbackPriceRobux or 0, {
			itemKey = matchedKey,
			category = tostring(matchedDef.category),
			surface = surface,
		})
		sendToastSafe(
			player,
			"success",
			string.format("'%s' aktif! Terima kasih sudah mendukung loket kampung!", matchedDef.displayName)
		)
		notifyPlayerStateChanged(player)
	end)

	-- HANYA untuk mencatat pembatalan checkout Developer Product (JANGAN pernah grant di sini!)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, isPurchased: boolean)
		if isPurchased then
			return
		end
		local pl = Players:GetPlayerByUserId(userId)
		if not pl then
			return
		end
		local ctx = pendingPromptCtxByPlayer[pl]
		local itemKey = if ctx then ctx.itemKey else ("prod_" .. tostring(productId))
		local category = if ctx then ctx.category else "devproduct"
		local surface = if ctx then ctx.surface else "katalog_meja"
		pendingPromptCtxByPlayer[pl] = nil
		AnalyticsService.logCustom(pl, "monetization_prompt_cancelled", 1, {
			itemKey = itemKey,
			category = category,
			surface = surface,
		})
	end)

	Players.UserSubscriptionStatusChanged:Connect(function(player: Player, subscriptionId: string)
		local subDef = MonetizationConfig.Subscription
		if subDef.enabled and subDef.id ~= "" and subscriptionId == subDef.id then
			task.spawn(checkSubscriptionStatus, player)
		end
	end)

	-- Loop ringan 15 dtk: sinkronkan habisnya buff Kopi Lembur / Promo agar WalkSpeed & HUD langsung pulih
	task.spawn(function()
		while true do
			task.wait(15)
			local night = getNightService()
			for _, pl in ipairs(Players:GetPlayers()) do
				if pl.Parent then
					if night and typeof(night.refreshPlayerCoffeeState) == "function" then
						pcall(night.refreshPlayerCoffeeState, pl)
					end
					if (tonumber(pl:GetAttribute("BoostExpiresAt")) or 0) > 0
						and MonetizationService.getBoostRemainingSec(pl) <= 0
					then
						pl:SetAttribute("BoostExpiresAt", 0)
						notifyPlayerStateChanged(pl)
					end
				end
			end
		end
	end)

	for _, pl in ipairs(Players:GetPlayers()) do
		MonetizationService.initPlayer(pl)
	end
	installStudioBridge()
end

return MonetizationService
