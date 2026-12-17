--!strict
-- TransactionService.luau
-- Menangani seluruh RemoteEvent Milestone 1 dengan validasi 100% server-authoritative & rate limiting:
-- IDPEL, multi-tagihan, pembayaran tunai + kembalian, cetak struk dot matrix, serah terima, dan upgrade M1.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local PlotService = require(script.Parent.PlotService)
local EconomyService = require(script.Parent.EconomyService)
local CustomerService = require(script.Parent.CustomerService)

local TransactionService = {}

local remotesFolder: Folder? = nil
local rateLimits: { [Player]: { [string]: number } } = {}

local function checkRateLimit(player: Player, action: string, cooldownSec: number): boolean
	local bucket = rateLimits[player]
	if not bucket then
		bucket = {}
		rateLimits[player] = bucket
	end
	local now = os.clock()
	local last = bucket[action] or 0
	if now - last < cooldownSec then
		return false
	end
	bucket[action] = now
	return true
end

function TransactionService.cleanupPlayer(player: Player)
	rateLimits[player] = nil
end

local function fireFX(player: Player?, kind: string, plotIndex: number, counterIndex: number, payload: { [string]: any }?)
	if not remotesFolder then
		return
	end
	local fxRemote = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.FXTrigger)
	if not fxRemote or not fxRemote:IsA("RemoteEvent") then
		return
	end
	local packet = {
		kind = kind,
		plotIndex = plotIndex,
		counterIndex = counterIndex,
		payload = payload or {},
	}
	if player then
		fxRemote:FireClient(player, packet)
	else
		fxRemote:FireAllClients(packet)
	end
end

local function validateOwnerAndCounter(player: Player, counterIndex: any, requireBehindDesk: boolean?): (number?, number?, string?)
	if typeof(counterIndex) ~= "number" or counterIndex ~= counterIndex or math.floor(counterIndex) ~= counterIndex then
		return nil, nil, "Nomor loket tidak valid."
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		return nil, nil, "Kamu belum memiliki loket."
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return nil, nil, "Data pemain tidak ditemukan."
	end
	if counterIndex < 1 or counterIndex > data.upgrades.counter_unlock then
		return nil, nil, "Loket tersebut belum terbuka."
	end
	if requireBehindDesk ~= false then
		local inZone, posErr = PlotService.isPlayerBehindOwnCounter(player, counterIndex)
		if not inZone then
			return nil, nil, posErr or "Berdiri di belakang meja kasir loketmu dulu untuk melayani!"
		end
	end
	return plotIndex, counterIndex, nil
end

local function handleSyncState(player: Player)
	if not checkRateLimit(player, "SyncState", 0.5) then
		return
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	EconomyService.syncState(player, plotIndex)
	CustomerService.sendSnapshotToPlayer(player)
end

local function handleOpenCounter(player: Player, counterIndex: any)
	if not checkRateLimit(player, "StartTx", 0.2) then
		return
	end
	local plotIndex, cIdx, err = validateOwnerAndCounter(player, counterIndex)
	if not plotIndex or not cIdx then
		if err then
			EconomyService.sendToast(player, "error", err)
		end
		return
	end

	local customer = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer then
		EconomyService.sendToast(player, "info", "Belum ada pelanggan di Loket " .. tostring(cIdx) .. ". Tunggu sebentar ya!")
		return
	end

	if customer.state == "APPROACHING_COUNTER" then
		EconomyService.sendToast(player, "info", customer.displayName .. " sedang berjalan ke loket...")
		return
	end

	fireFX(player, "open_counter_ui", plotIndex, cIdx, {
		customerId = customer.id,
		state = customer.state,
	})
end

local function handleVerifyIdpel(player: Player, counterIndex: any, digitsInput: any, billCount: any, usedQuickCopy: any)
	if not checkRateLimit(player, "VerifyIdpel", 0.25) then
		return
	end
	local plotIndex, cIdx, err = validateOwnerAndCounter(player, counterIndex)
	if not plotIndex or not cIdx then
		if err then
			EconomyService.sendToast(player, "error", err)
		end
		return
	end

	if typeof(digitsInput) ~= "string" then
		EconomyService.sendToast(player, "error", "Format IDPEL tidak valid.")
		return
	end
	if typeof(billCount) ~= "number" or billCount ~= billCount or math.floor(billCount) ~= billCount or billCount < 1 or billCount > 10 then
		EconomyService.sendToast(player, "error", "Jumlah tagihan tidak valid.")
		return
	end

	local customer, rt = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer or not rt then
		EconomyService.sendToast(player, "warn", "Tidak ada pelanggan aktif di loket.")
		return
	end
	if customer.state ~= "WAITING_INPUT" then
		EconomyService.sendToast(player, "warn", "Transaksi sedang pada tahap lain.")
		return
	end

	-- Sanitasi dan validasi 4 digit terakhir (atau IDPEL lengkap) 100% di server
	local cleanDigits = string.gsub(digitsInput, "%D", "")
	local targetIdpel = customer.order.idpel
	local lastFour = string.sub(targetIdpel, math.max(1, #targetIdpel - 3), #targetIdpel)

	if cleanDigits ~= lastFour and cleanDigits ~= targetIdpel then
		EconomyService.sendToast(
			player,
			"error",
			"IDPEL salah! Pastikan 4 digit terakhir sesuai catatan pelanggan."
		)
		return
	end

	-- Validasi jumlah multi-tagihan 100% di server
	if billCount ~= customer.order.billCount then
		local unitWord = FormatUtil.getBillUnitLabel(customer.order.serviceId)
		EconomyService.sendToast(
			player,
			"warn",
			string.format(
				"Tagihannya %d %s lho, bukan %d! Sesuaikan dulu jumlah tagihannya.",
				customer.order.billCount,
				unitWord,
				billCount
			)
		)
		return
	end

	customer.idpelVerified = true
	customer.billCountMatched = true
	rt.usedManualIdpel = (usedQuickCopy ~= true)

	local data = EconomyService.getPlayerData(player)
	local pcLevel = if data then data.upgrades.pc_level else 1
	local pcTier = UpgradesConfig.pc_level.tiers[pcLevel] or UpgradesConfig.pc_level.tiers[1]
	-- M1 proses cepat ramah HP: gunakan processSec config (diperkecil proporsional untuk tutorial #1 agar <60 dtk)
	local processSec = if data and data.tutorialsCompleted == 0 then math.min(1.6, pcTier.processSec) else pcTier.processSec

	CustomerService.setCustomerState(plotIndex, customer.id, "PROCESSING_PC")
	fireFX(player, "pc_processing", plotIndex, cIdx, {
		customerId = customer.id,
		duration = processSec,
	})

	local capturedId = customer.id
	task.delay(processSec, function()
		local current = CustomerService.getCounterCustomer(plotIndex, cIdx)
		if not current or current.id ~= capturedId or current.state ~= "PROCESSING_PC" then
			return
		end
		CustomerService.setCustomerState(plotIndex, capturedId, "CASH_HANDLING")
		fireFX(player, "pc_ready_cash", plotIndex, cIdx, {
			customerId = capturedId,
		})
	end)
end

local function handleConfirmChange(player: Player, counterIndex: any, selectedNotes: any)
	if not checkRateLimit(player, "ConfirmChange", 0.25) then
		return
	end
	local plotIndex, cIdx, err = validateOwnerAndCounter(player, counterIndex)
	if not plotIndex or not cIdx then
		if err then
			EconomyService.sendToast(player, "error", err)
		end
		return
	end

	local customer = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer then
		EconomyService.sendToast(player, "warn", "Tidak ada pelanggan aktif di loket.")
		return
	end
	if customer.state ~= "CASH_HANDLING" then
		EconomyService.sendToast(player, "warn", "Belum masuk tahap pembayaran tunai.")
		return
	end

	local ok, validationErr = EconomyService.validateAndApplyCashChange(
		player,
		customer.order.paidAmount,
		selectedNotes,
		customer.order.expectedChange
	)
	if not ok then
		EconomyService.sendToast(player, "error", validationErr or "Kembalian tidak valid.")
		return
	end

	EconomyService.syncState(player, plotIndex)
	CustomerService.setCustomerState(plotIndex, customer.id, "READY_TO_PRINT")
	fireFX(player, "payment_accepted", plotIndex, cIdx, {
		customerId = customer.id,
	})
end

local function handlePrintReceipt(player: Player, counterIndex: any)
	if not checkRateLimit(player, "PrintReceipt", 0.25) then
		return
	end
	local plotIndex, cIdx, err = validateOwnerAndCounter(player, counterIndex)
	if not plotIndex or not cIdx then
		if err then
			EconomyService.sendToast(player, "error", err)
		end
		return
	end

	local customer = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer then
		EconomyService.sendToast(player, "warn", "Tidak ada pelanggan aktif di loket.")
		return
	end
	if customer.state ~= "READY_TO_PRINT" then
		EconomyService.sendToast(player, "warn", "Struk belum siap dicetak.")
		return
	end

	local data = EconomyService.getPlayerData(player)
	local printerLevel = if data then data.upgrades.printer_level else 1
	local printerTier = UpgradesConfig.printer_level.tiers[printerLevel] or UpgradesConfig.printer_level.tiers[1]
	local printSec = if data and data.tutorialsCompleted == 0 then math.min(2.0, printerTier.printSec) else printerTier.printSec

	CustomerService.setCustomerState(plotIndex, customer.id, "PRINTING_RECEIPT")
	-- Broadcast ke semua pemain agar animasi 3D kertas keluar dari printer dot matrix terlihat di dunia!
	fireFX(nil, "dotmatrix_start", plotIndex, cIdx, {
		customerId = customer.id,
		duration = printSec,
	})

	local capturedId = customer.id
	task.delay(printSec, function()
		local current = CustomerService.getCounterCustomer(plotIndex, cIdx)
		if not current or current.id ~= capturedId or current.state ~= "PRINTING_RECEIPT" then
			return
		end
		CustomerService.setCustomerState(plotIndex, capturedId, "READY_HANDOVER")
		fireFX(nil, "dotmatrix_done", plotIndex, cIdx, {
			customerId = capturedId,
		})
	end)
end

local function handleHandoverReceipt(player: Player, counterIndex: any)
	if not checkRateLimit(player, "Handover", 0.25) then
		return
	end
	local plotIndex, cIdx, err = validateOwnerAndCounter(player, counterIndex)
	if not plotIndex or not cIdx then
		if err then
			EconomyService.sendToast(player, "error", err)
		end
		return
	end

	local customer, rt = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer or not rt then
		EconomyService.sendToast(player, "warn", "Tidak ada pelanggan aktif di loket.")
		return
	end
	if customer.state ~= "READY_HANDOVER" then
		EconomyService.sendToast(player, "warn", "Cetak struk dulu sebelum diserahkan!")
		return
	end

	local patienceRatio = if customer.patienceMax > 0 then (customer.patience / customer.patienceMax) else 1
	local reward = EconomyService.awardTransactionReward(
		player,
		customer.order,
		patienceRatio,
		rt.archetypeTipMult,
		rt.usedManualIdpel,
		customer.billCountMatched
	)

	local svc = TransactionsConfig.Services[customer.order.serviceId]
	local svcName = if svc then svc.displayName else customer.order.serviceId

	CustomerService.completeCounterCustomer(plotIndex, cIdx, customer.id)
	EconomyService.syncState(player, plotIndex)

	fireFX(nil, "handover", plotIndex, cIdx, {
		customerId = customer.id,
		commission = reward.commission,
		tip = reward.tip,
		manualBonus = reward.manualBonus,
		totalCashEarned = reward.totalCashEarned,
		reputationGain = reward.reputationGain,
		serviceName = svcName,
	})

	local bonusText = if reward.manualBonus > 0
		then string.format(" (incl. Tip %s + Bonus IDPEL %s)", FormatUtil.formatRupiah(reward.tip), FormatUtil.formatRupiah(reward.manualBonus))
		else string.format(" (incl. Tip %s)", FormatUtil.formatRupiah(reward.tip))

	EconomyService.sendToast(
		player,
		"success",
		string.format("+%s%s | +%d Reputasi", FormatUtil.formatRupiah(reward.totalCashEarned), bonusText, reward.reputationGain)
	)
end

local function handleBuyUpgrade(player: Player, upgradeId: any)
	if not checkRateLimit(player, "BuyUpgrade", 0.3) then
		return
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		EconomyService.sendToast(player, "error", "Kamu belum memiliki loket.")
		return
	end

	local ok, msg = EconomyService.buyUpgrade(player, upgradeId)
	if not ok then
		EconomyService.sendToast(player, "error", msg or "Gagal membeli upgrade.")
		return
	end

	local data = EconomyService.getPlayerData(player)
	if data then
		PlotService.applyUpgrades(plotIndex, data.upgrades)
		EconomyService.syncState(player, plotIndex)
	end

	fireFX(player, "upgrade_bought", plotIndex, 1, {
		upgradeId = upgradeId,
	})
	EconomyService.sendToast(player, "success", msg or "Upgrade berhasil!")
end

local function handleUpdateSettings(player: Player, key: any, value: any)
	if not checkRateLimit(player, "UpdateSettings", 0.3) then
		return
	end
	if EconomyService.updateSetting(player, key, value) then
		EconomyService.syncState(player, PlotService.getPlayerPlotIndex(player))
	end
end

local function connectRemote(name: string, handler: (Player, ...any) -> ())
	if not remotesFolder then
		return
	end
	local remote = remotesFolder:FindFirstChild(name)
	if remote and remote:IsA("RemoteEvent") then
		remote.OnServerEvent:Connect(handler)
	end
end

function TransactionService.init(remotes: Folder)
	remotesFolder = remotes

	connectRemote(RemotesContract.ClientToServer.RequestSyncState, handleSyncState)
	connectRemote(RemotesContract.ClientToServer.RequestStartTransaction, handleOpenCounter)
	connectRemote(RemotesContract.ClientToServer.RequestVerifyIdpel, handleVerifyIdpel)
	connectRemote(RemotesContract.ClientToServer.RequestConfirmChange, handleConfirmChange)
	connectRemote(RemotesContract.ClientToServer.RequestPrintReceipt, handlePrintReceipt)
	connectRemote(RemotesContract.ClientToServer.RequestHandoverReceipt, handleHandoverReceipt)
	connectRemote(RemotesContract.ClientToServer.RequestBuyUpgrade, handleBuyUpgrade)
	connectRemote(RemotesContract.ClientToServer.RequestUpdateSettings, handleUpdateSettings)

	-- ProximityPrompt di Counter_1 memicu alur yang sama (100% tervalidasi server)
	PlotService.onCounterPromptTriggered(function(player: Player, counterIndex: number)
		handleOpenCounter(player, counterIndex)
	end)
end

return TransactionService
