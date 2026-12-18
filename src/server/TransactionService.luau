--!strict
-- TransactionService.luau
-- Menangani seluruh RemoteEvent Milestone 1 & Milestone 2 dengan validasi 100% server-authoritative & rate limiting:
-- IDPEL, multi-tagihan, Proses Ngebut (SPEED_BOOST), QRIS, kembalian pecahan nyata, Minta Uang Pas (ASK_EXACT),
-- Permen Darurat (PERMEN_DARURAT), Tunda & Tukar (POSTPONE), Tolak Penipu Kasbon (REJECT_FRAUD),
-- gangguan fisik (PC/Printer/Router/MCB), tukar uang 4 ExchangePoints, ambil nampan kasir, dan upgrade 12-item.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)
local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local PlotService = require(script.Parent.PlotService)
local EconomyService = require(script.Parent.EconomyService)
local CustomerService = require(script.Parent.CustomerService)
local DisruptionService = require(script.Parent.DisruptionService)
local EmployeeService = require(script.Parent.EmployeeService)
local WorldCycleService = require(script.Parent.WorldCycleService)
local DataService = require(script.Parent.DataService)
local QuestService = require(script.Parent.QuestService)
local AnalyticsService = require(script.Parent.AnalyticsService)
local EventService = require(script.Parent.EventService)
local MonetizationService = require(script.Parent.MonetizationService)

local TransactionService = {}

type ActiveProcessState = {
	token: number,
	customerId: string,
	endAt: number,
	pausedRemainingSec: number?,
}

local remotesFolder: Folder? = nil
local rateLimits: { [Player]: { [string]: number } } = {}
local speedBoostCooldownUntil: { [Player]: number } = {}
local activePcTasks: { [string]: ActiveProcessState } = {}
local activePrintTasks: { [string]: ActiveProcessState } = {}
local activeQrisTokens: { [string]: number } = {}
local taskSeq = 0
local rng = Random.new()

local SORTED_DENOMS_DESC: { number } = { 100000, 50000, 20000, 10000, 5000, 2000, 1000 }

local function isFiniteNumber(v: any): boolean
	return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function isFiniteWholeNumber(v: any): boolean
	return isFiniteNumber(v) and math.floor(v :: number) == (v :: number)
end

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function getCounterKey(plotIndex: number, counterIndex: number): string
	return tostring(plotIndex) .. "_" .. tostring(counterIndex)
end

local function clearPlotActiveTasks(plotIndex: number)
	for cIdx = 1, 3 do
		local key = getCounterKey(plotIndex, cIdx)
		activePcTasks[key] = nil
		activePrintTasks[key] = nil
		activeQrisTokens[key] = nil
	end
end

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
	speedBoostCooldownUntil[player] = nil
	QuestService.cleanupPlayer(player)
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		clearPlotActiveTasks(plotIndex)
	end
end

local function fireFX(player: any?, kind: string, plotIndex: number, counterIndex: number, payload: { [string]: any }?)
	if not remotesFolder then
		return
	end
	if player ~= nil and not isRealPlayer(player) then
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
		fxRemote:FireClient(player :: Player, packet)
	else
		fxRemote:FireAllClients(packet)
	end
end

function TransactionService.buildSyncMeta(player: Player, plotIndex: number?): { [string]: any }
	local resolvedPlot = if plotIndex ~= nil then plotIndex else PlotService.getPlayerPlotIndex(player)
	local worldMeta = WorldCycleService.getSyncMetadata()
	local empMeta = if resolvedPlot
		then EmployeeService.getSyncMetadata(resolvedPlot)
		else { employeeTrayCash = 0, pendingTrayCash = { ["1"] = 0, ["2"] = 0, ["3"] = 0 }, activeEmployees = 0 }
	local disruptions = if resolvedPlot then DisruptionService.getActiveDisruptions(resolvedPlot) else {}
	local restMode = if resolvedPlot then PlotService.isRestMode(resolvedPlot) else false
	local questMeta = QuestService.getClientPayload(player)

	local data = EconomyService.getPlayerData(player)
	local rebCount = if data then math.max(0, math.floor(data.rebirthCount or 0)) else 0
	local rebMult = EconomyService.getRebirthMultiplier(rebCount)
	local rebTitle = EconomyService.getRebirthTitle(rebCount)
	local nextRebCost = EconomyService.nextRebirthCost(rebCount)

	return {
		dayTimeLabel = worldMeta.dayTimeLabel,
		clockTime = worldMeta.clockTime,
		surgeInfo = worldMeta.surgeInfo,
		disruptions = disruptions,
		employeeTrayCash = empMeta.employeeTrayCash,
		pendingTrayCash = empMeta.pendingTrayCash,
		activeEmployees = empMeta.activeEmployees,
		restMode = restMode,
		speedBoostCooldownUntil = speedBoostCooldownUntil[player] or 0,
		-- Kontrak Milestone 3 + v1.1 Retention untuk `m3-ui`
		rebirthCount = rebCount,
		rebirthMultiplier = rebMult,
		rebirthTitle = rebTitle,
		nextRebirthCost = nextRebCost,
		dailyStreak = questMeta.dailyStreak,
		canClaimDaily = questMeta.canClaimDaily,
		dailyCooldownRemainingSec = questMeta.dailyCooldownRemainingSec,
		questDayKey = questMeta.questDayKey,
		dailyQuests = questMeta.dailyQuests,
		storyQuestsClaimed = questMeta.storyQuestsClaimed,
		redeemedCodes = questMeta.redeemedCodes,
		customerpedia = questMeta.customerpedia,
		goldenReceipts = questMeta.goldenReceipts,
		goldenReceiptCount = questMeta.goldenReceiptCount,
		goldenReceiptBonusMult = questMeta.goldenReceiptBonusMult,
		totalCustomersServed = questMeta.totalCustomersServed,
		-- Kontrak Milestone 4 (Monetization & Seasonal Event)
		ownedPasses = MonetizationService.getOwnedPasses(player),
		boostRemainingSec = MonetizationService.getBoostRemainingSec(player),
		activeEvent = EventService.getActiveEvent(),
	}
end

function TransactionService.syncPlayerState(player: any, plotIndex: number?)
	if not isRealPlayer(player) or not player.Parent then
		return
	end
	local resolvedPlot = if plotIndex ~= nil then plotIndex else PlotService.getPlayerPlotIndex(player)
	local meta = TransactionService.buildSyncMeta(player, resolvedPlot)
	local econAny = EconomyService :: any
	econAny.syncState(player, resolvedPlot, meta)
end

local function validateOwnerAndCounter(player: Player, counterIndex: any, requireBehindDesk: boolean?): (number?, number?, string?)
	if not isFiniteWholeNumber(counterIndex) then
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
	if counterIndex < 1 or counterIndex > 3 or not PlotService.isCounterUnlocked(data.upgrades, counterIndex) then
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

local function schedulePCFinish(player: Player, plotIndex: number, counterIndex: number, customerId: string, durationSec: number)
	local key = getCounterKey(plotIndex, counterIndex)
	taskSeq += 1
	local token = taskSeq
	local dur = math.max(0.15, durationSec)

	activePcTasks[key] = {
		token = token,
		customerId = customerId,
		endAt = os.clock() + dur,
		pausedRemainingSec = nil,
	}

	task.delay(dur, function()
		local state = activePcTasks[key]
		if not state or state.token ~= token then
			return
		end
		activePcTasks[key] = nil

		local current = CustomerService.getCounterCustomer(plotIndex, counterIndex)
		if not current or current.id ~= customerId or current.state ~= "PROCESSING_PC" then
			return
		end

		CustomerService.setCustomerState(plotIndex, customerId, "CASH_HANDLING")
		fireFX(player, "pc_ready_cash", plotIndex, counterIndex, {
			customerId = customerId,
		})
	end)
end

local function schedulePrintFinish(player: Player, plotIndex: number, counterIndex: number, customerId: string, durationSec: number)
	local key = getCounterKey(plotIndex, counterIndex)
	taskSeq += 1
	local token = taskSeq
	local dur = math.max(0.2, durationSec)

	activePrintTasks[key] = {
		token = token,
		customerId = customerId,
		endAt = os.clock() + dur,
		pausedRemainingSec = nil,
	}

	task.delay(dur, function()
		local state = activePrintTasks[key]
		if not state or state.token ~= token then
			return
		end
		activePrintTasks[key] = nil

		local current = CustomerService.getCounterCustomer(plotIndex, counterIndex)
		if not current or current.id ~= customerId or current.state ~= "PRINTING_RECEIPT" then
			return
		end
		PlotService.setPrinterVisualState(plotIndex, counterIndex, "ok")
		CustomerService.setCustomerState(plotIndex, customerId, "READY_HANDOVER")
		fireFX(nil, "dotmatrix_done", plotIndex, counterIndex, {
			customerId = customerId,
		})
	end)
end

local function handleSyncState(player: Player)
	if not checkRateLimit(player, "SyncState", 0.4) then
		return
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		EmployeeService.syncPlotEmployees(plotIndex, player)
	end
	TransactionService.syncPlayerState(player, plotIndex)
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

	if PlotService.isRestMode(plotIndex) then
		EconomyService.sendToast(player, "warn", "Loketmu sedang TUTUP! Tap 'BUKA LOKET' dulu untuk melayani.")
		TransactionService.syncPlayerState(player, plotIndex)
		return
	end

	if cIdx >= 2 then
		local cFolder = PlotService.getCounterFolder(plotIndex, cIdx)
		if cFolder and cFolder:GetAttribute("HasEmployee") == true then
			EconomyService.sendToast(player, "info", string.format("Loket %d sedang dilayani karyawan kasirmu!", cIdx))
			return
		end
	end

	CustomerService.notifyOwnerActiveInLoket(plotIndex, false)

	if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
		EconomyService.sendToast(player, "warn", "Listrik loket sedang jeglek! Naikkan saklar MCB di dinding dulu!")
		TransactionService.syncPlayerState(player, plotIndex)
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

function TransactionService.getEffectiveProcessDurations(player: Player): (number, number)
	local data = EconomyService.getPlayerData(player)
	local pcLevel = if data then (tonumber((data.upgrades :: any).pc_level) or 1) else 1
	local pcCfg = (UpgradesConfig :: any).pc_level
	local pcTier = pcCfg and pcCfg.tiers and (pcCfg.tiers[pcLevel] or pcCfg.tiers[1])
	local basePc = (pcTier and pcTier.processSec) or 3.2
	local pcSec = if data and (data.tutorialsCompleted or 0) == 0 then math.min(1.6, basePc) else basePc

	local prLevel = if data then (tonumber((data.upgrades :: any).printer_level) or 1) else 1
	local prCfg = (UpgradesConfig :: any).printer_level
	local prTier = prCfg and prCfg.tiers and (prCfg.tiers[prLevel] or prCfg.tiers[1])
	local basePr = (prTier and prTier.printSec) or 2.8
	local printSec = if data and (data.tutorialsCompleted or 0) == 0 then math.min(2.0, basePr) else basePr

	if MonetizationService.hasPass(player, "fast_process_2x") then
		pcSec *= 0.5
		printSec *= 0.5
	end
	return pcSec, printSec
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

	CustomerService.notifyOwnerActiveInLoket(plotIndex, false)

	local blockReason = DisruptionService.getBlockingReason(plotIndex, cIdx, "pc")
	if blockReason then
		EconomyService.sendToast(player, "error", blockReason)
		TransactionService.syncPlayerState(player, plotIndex)
		return
	end

	if typeof(digitsInput) ~= "string" or #digitsInput > 32 then
		EconomyService.sendToast(player, "error", "Format IDPEL tidak valid.")
		return
	end
	if not isFiniteWholeNumber(billCount) or billCount < 1 or billCount > 10 then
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

	local cleanDigits = string.gsub(digitsInput, "%D", "")
	local targetIdpel = customer.order.idpel
	local lastFour = string.sub(targetIdpel, math.max(1, #targetIdpel - 3), #targetIdpel)

	if cleanDigits ~= lastFour and cleanDigits ~= targetIdpel then
		EconomyService.sendToast(player, "error", "IDPEL salah! Pastikan 4 digit terakhir sesuai catatan pelanggan.")
		return
	end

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
	local pcLevel = if data then (tonumber((data.upgrades :: any).pc_level) or 1) else 1
	local pcCfg = (UpgradesConfig :: any).pc_level
	local pcTier = pcCfg and pcCfg.tiers and (pcCfg.tiers[pcLevel] or pcCfg.tiers[1])
	local baseSec = (pcTier and pcTier.processSec) or 3.2
	local processSec = if data and (data.tutorialsCompleted or 0) == 0 then math.min(1.6, baseSec) else baseSec
	if MonetizationService.hasPass(player, "fast_process_2x") then
		processSec *= 0.5
	end

	if DisruptionService.isDisruptionActive(plotIndex, "ROUTER_DOWN") then
		processSec *= 2.0
		EconomyService.sendToast(player, "warn", "Router sedang gangguan — proses PC jadi 2x lebih lambat!")
	end

	-- Cek peluang gangguan PC_STALLED (dijamin false selama transaksi onboarding awal!)
	if DisruptionService.rollPCDisruption(player, plotIndex, cIdx) then
		local key = getCounterKey(plotIndex, cIdx)
		activePcTasks[key] = {
			token = 0,
			customerId = customer.id,
			endAt = 0,
			pausedRemainingSec = processSec,
		}
		CustomerService.setCustomerState(plotIndex, customer.id, "PC_STALLED")
		fireFX(player, "pc_stalled", plotIndex, cIdx, {
			customerId = customer.id,
		})
		return
	end

	CustomerService.setCustomerState(plotIndex, customer.id, "PROCESSING_PC")
	fireFX(player, "pc_processing", plotIndex, cIdx, {
		customerId = customer.id,
		duration = processSec,
	})
	schedulePCFinish(player, plotIndex, cIdx, customer.id, processSec)
end

local function handleSelectPayment(player: Player, counterIndex: any, method: any)
	if not checkRateLimit(player, "SelectPayment", 0.25) then
		return
	end
	local plotIndex, cIdx, err = validateOwnerAndCounter(player, counterIndex)
	if not plotIndex or not cIdx then
		if err then
			EconomyService.sendToast(player, "error", err)
		end
		return
	end
	if typeof(method) ~= "string" or #method > 16 then
		EconomyService.sendToast(player, "error", "Metode pembayaran tidak valid.")
		return
	end

	local customer, rt = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer or not rt then
		EconomyService.sendToast(player, "warn", "Tidak ada pelanggan aktif di loket.")
		return
	end
	if customer.state ~= "CASH_HANDLING" and customer.state ~= "AWAITING_PAYMENT" and customer.state ~= "QRIS_CONFIRM" then
		EconomyService.sendToast(player, "warn", "Belum masuk tahap pembayaran.")
		return
	end

	local upper = string.upper(method)
	if upper == "QRIS" then
		local data = EconomyService.getPlayerData(player)
		local qrisUnlocked = data ~= nil and (tonumber((data.upgrades :: any).qris_unlock) or 0) >= 1
		if not qrisUnlocked then
			EconomyService.sendToast(player, "error", "Buka upgrade Standee QRIS dulu di Toko!")
			return
		end
		if rt.isFraud then
			EconomyService.sendToast(player, "warn", "Pelanggan ini ngeles nggak mau scan QRIS resmi! Curiga penipu kasbon!")
			return
		end
		local qrisBlock = DisruptionService.getBlockingReason(plotIndex, cIdx, "qris")
		if qrisBlock then
			EconomyService.sendToast(player, "error", qrisBlock)
			TransactionService.syncPlayerState(player, plotIndex)
			return
		end

		local key = getCounterKey(plotIndex, cIdx)
		taskSeq += 1
		local qToken = taskSeq
		activeQrisTokens[key] = qToken

		CustomerService.updateCustomerPayment(plotIndex, cIdx, "qris", customer.order.totalBill, 0, {})
		CustomerService.setCustomerState(plotIndex, customer.id, "QRIS_CONFIRM")
		fireFX(player, "qris_ready", plotIndex, cIdx, {
			customerId = customer.id,
			duration = 0.85,
		})
		fireFX(nil, "qris_scan_start", plotIndex, cIdx, {
			customerId = customer.id,
			duration = 0.85,
		})

		local capturedId = customer.id
		task.delay(0.85, function()
			if activeQrisTokens[key] ~= qToken then
				return
			end
			activeQrisTokens[key] = nil
			local current = CustomerService.getCounterCustomer(plotIndex, cIdx)
			if not current or current.id ~= capturedId or current.state ~= "QRIS_CONFIRM" then
				return
			end
			CustomerService.setCustomerState(plotIndex, capturedId, "READY_TO_PRINT")
			fireFX(player, "qris_paid", plotIndex, cIdx, {
				customerId = capturedId,
				method = "qris",
			})
			fireFX(player, "payment_accepted", plotIndex, cIdx, {
				customerId = capturedId,
				method = "qris",
			})
			EconomyService.sendToast(player, "success", "Pembayaran QRIS diterima! 0 uang kembalian, langsung cetak struk!")
		end)
	elseif upper == "CASH" or upper == "TUNAI" then
		local key = getCounterKey(plotIndex, cIdx)
		activeQrisTokens[key] = nil
		if customer.order.paymentMethod == "qris" then
			CustomerService.updateCustomerPayment(
				plotIndex,
				cIdx,
				"cash",
				rt.origCashPaid,
				rt.origCashChange,
				rt.origTenderedNotes
			)
		end
		CustomerService.setCustomerState(plotIndex, customer.id, "CASH_HANDLING")
	else
		EconomyService.sendToast(player, "error", "Metode pembayaran tidak dikenali.")
	end
end

local function applyCashPaymentSafe(
	player: Player,
	paidAmount: number,
	tenderedNotes: { [string]: number },
	selectedNotes: any,
	expectedChange: number
): (boolean, string?)
	if typeof(selectedNotes) ~= "table" then
		return false, "Format pecahan kembalian tidak valid."
	end

	-- Cek jumlah total pecahan kembalian yang dikirim client persis == expectedChange (dengan batas keyCount anti-spam)
	local selectedTotal = 0
	local cleanChange: { [string]: number } = {}
	local entryCount = 0
	for k, v in pairs(selectedNotes) do
		entryCount += 1
		if entryCount > 16 then
			return false, "Terlalu banyak entri pecahan kembalian."
		end
		if typeof(k) ~= "string" or #k > 8 or not isFiniteWholeNumber(v) or v < 0 or v > 500 then
			return false, "Format jumlah lembar pecahan tidak valid."
		end
		local denomVal = tonumber(k)
		if not denomVal or (denomVal ~= 1000 and denomVal ~= 2000 and denomVal ~= 5000 and denomVal ~= 10000 and denomVal ~= 20000 and denomVal ~= 50000 and denomVal ~= 100000) then
			return false, "Pecahan Rupiah tidak dikenali."
		end
		if v > 0 then
			cleanChange[k] = v
			selectedTotal += denomVal * v
		end
	end

	if selectedTotal ~= expectedChange then
		if expectedChange == 0 then
			return false, "Uang pelanggan sudah pas! Tidak perlu memberi kembalian."
		end
		return false, string.format(
			"Kembalian belum pas! Seharusnya %s, yang dipilih %s.",
			FormatUtil.formatRupiah(expectedChange),
			FormatUtil.formatRupiah(selectedTotal)
		)
	end

	local econAny = EconomyService :: any
	if typeof(econAny.applyCustomerCashPayment) == "function" then
		return econAny.applyCustomerCashPayment(player, tenderedNotes, cleanChange)
	end
	return EconomyService.validateAndApplyCashChange(player, paidAmount, cleanChange, expectedChange)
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

	local customer, rt = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer or not rt then
		EconomyService.sendToast(player, "warn", "Tidak ada pelanggan aktif di loket.")
		return
	end
	-- Mendukung konfirmasi instan tombol "KONFIRMASI SCAN QRIS" dari PaymentModal saat state == QRIS_CONFIRM
	if customer.state == "QRIS_CONFIRM" then
		local key = getCounterKey(plotIndex, cIdx)
		activeQrisTokens[key] = nil
		CustomerService.setCustomerState(plotIndex, customer.id, "READY_TO_PRINT")
		fireFX(player, "qris_paid", plotIndex, cIdx, {
			customerId = customer.id,
			method = "qris",
		})
		fireFX(player, "payment_accepted", plotIndex, cIdx, {
			customerId = customer.id,
			method = "qris",
		})
		EconomyService.sendToast(player, "success", "Pembayaran QRIS dikonfirmasi! Langsung cetak struk!")
		return
	end

	if customer.state ~= "CASH_HANDLING" and customer.state ~= "AWAITING_PAYMENT" then
		EconomyService.sendToast(player, "warn", "Belum masuk tahap pembayaran tunai.")
		return
	end

	local ok, validationErr = applyCashPaymentSafe(
		player,
		customer.order.paidAmount,
		rt.tenderedNotes,
		selectedNotes,
		customer.order.expectedChange
	)
	if not ok then
		EconomyService.sendToast(player, "error", validationErr or "Kembalian tidak valid.")
		return
	end

	TransactionService.syncPlayerState(player, plotIndex)
	CustomerService.setCustomerState(plotIndex, customer.id, "READY_TO_PRINT")
	fireFX(player, "payment_accepted", plotIndex, cIdx, {
		customerId = customer.id,
		method = "cash",
	})
end

-- Menghitung pecahan maksimum yang tersedia di laci <= expectedChange (untuk Permen Darurat)
local function computeGreedyPartialChange(drawerStock: { [string]: number }, targetChange: number): ({ [string]: number }, number)
	local picked: { [string]: number } = {}
	local remaining = math.max(0, math.floor(targetChange))
	for _, denom in ipairs(SORTED_DENOMS_DESC) do
		if remaining <= 0 then
			break
		end
		local key = tostring(denom)
		local avail = math.max(0, math.floor(tonumber(drawerStock[key]) or 0))
		if avail > 0 and denom <= remaining then
			local useCnt = math.min(avail, math.floor(remaining / denom))
			if useCnt > 0 then
				picked[key] = useCnt
				remaining -= useCnt * denom
			end
		end
	end
	return picked, remaining
end

local function handleAskExactCash(player: Player, counterIndex: any, rawAction: any)
	if not checkRateLimit(player, "AskExactCash", 0.35) then
		return
	end
	local plotIndex, cIdx, err = validateOwnerAndCounter(player, counterIndex)
	if not plotIndex or not cIdx then
		if err then
			EconomyService.sendToast(player, "error", err)
		end
		return
	end

	if rawAction ~= nil and (typeof(rawAction) ~= "string" or #rawAction > 32) then
		EconomyService.sendToast(player, "error", "Aksi pembayaran tidak valid.")
		return
	end
	local action = if typeof(rawAction) == "string" and rawAction ~= "" then string.upper(rawAction) else "ASK_EXACT"
	local customer, rt = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer or not rt then
		EconomyService.sendToast(player, "warn", "Tidak ada pelanggan aktif di loket.")
		return
	end

	-- 1. SPEED_BOOST ("Proses Ngebut!" +25% cepat sekali per pelanggan saat PROCESSING_PC)
	if action == "SPEED_BOOST" then
		if customer.state ~= "PROCESSING_PC" then
			EconomyService.sendToast(player, "info", "Proses Ngebut hanya aktif saat PC sedang memproses!")
			return
		end
		if rt.speedBoostUsed or customer.timingBonusApplied then
			EconomyService.sendToast(player, "info", "Proses Ngebut sudah dipakai untuk pelanggan ini!")
			return
		end
		local now = os.clock()
		local cdUntil = speedBoostCooldownUntil[player] or 0
		if now < cdUntil then
			EconomyService.sendToast(player, "warn", string.format("Tunggu %d dtk lagi untuk Proses Ngebut!", math.ceil(cdUntil - now)))
			return
		end

		local key = getCounterKey(plotIndex, cIdx)
		local taskState = activePcTasks[key]
		if not taskState or taskState.customerId ~= customer.id then
			return
		end

		local boostMult = (CustomersConfig :: any).SpeedBoostProcessMult or 0.75
		local boostCd = (CustomersConfig :: any).SpeedBoostCooldownSec or 8.0
		local rem = math.max(0.15, taskState.endAt - now)
		local newRem = math.max(0.15, rem * boostMult)

		rt.speedBoostUsed = true
		customer.timingBonusApplied = true
		speedBoostCooldownUntil[player] = now + boostCd

		schedulePCFinish(player, plotIndex, cIdx, customer.id, newRem)
		CustomerService.broadcastCustomer(plotIndex, customer.id)
		TransactionService.syncPlayerState(player, plotIndex)
		fireFX(player, "speed_boost_hit", plotIndex, cIdx, {
			customerId = customer.id,
			newRemaining = newRem,
		})
		EconomyService.sendToast(player, "success", "Proses Ngebut! +25% lebih cepat & bonus tip!")
		return
	end

	-- 2. REJECT_FRAUD (Menolak penipu_kasbon -> +Reputasi!)
	if action == "REJECT_FRAUD" then
		if not rt.isFraud then
			EconomyService.sendToast(player, "warn", "Ups! Pelanggan ini jujur kok, bukan penipu kasbon!")
			return
		end

		CustomerService.notifyOwnerActiveInLoket(plotIndex, true)

		local archCfg = (CustomersConfig.Archetypes :: any)[customer.archetypeId]
		local repBonus = (archCfg and tonumber(archCfg.fraudRejectRepBonus)) or 3
		local econAny = EconomyService :: any
		if typeof(econAny.grantTransactionPayout) == "function" then
			econAny.grantTransactionPayout(player, 0, 0, repBonus, 0)
		else
			local data = EconomyService.getPlayerData(player)
			if data then
				data.reputation += repBonus
			end
		end

		local key = getCounterKey(plotIndex, cIdx)
		activePcTasks[key] = nil
		activePrintTasks[key] = nil

		CustomerService.rejectCounterCustomer(plotIndex, cIdx, customer.id, true)
		QuestService.recordFraudRejected(player, customer.archetypeId)
		TransactionService.syncPlayerState(player, plotIndex)
		fireFX(player, "fraud_rejected", plotIndex, cIdx, {
			customerId = customer.id,
			reputationGain = repBonus,
		})
		EconomyService.sendToast(
			player,
			"success",
			string.format("Jeli banget! Modus penipu kasbon berhasil ditolak (+%d Reputasi)!", repBonus)
		)
		return
	end

	-- Aksi berikut hanya berlaku di tahap pembayaran tunai
	if customer.state ~= "CASH_HANDLING" and customer.state ~= "AWAITING_PAYMENT" then
		EconomyService.sendToast(player, "warn", "Aksi ini hanya berlaku saat pembayaran tunai.")
		return
	end

	-- 3. ASK_EXACT (Minta uang pas ke pelanggan sesuai peluang archetype)
	if action == "ASK_EXACT" then
		if customer.order.expectedChange <= 0 then
			EconomyService.sendToast(player, "info", "Uang pelanggan sudah pas!")
			return
		end
		if rt.askedExactCash then
			EconomyService.sendToast(player, "info", "Kamu sudah menanyakan uang pas ke pelanggan ini.")
			return
		end
		rt.askedExactCash = true

		local patienceRatio = if customer.patienceMax > 0 then (customer.patience / customer.patienceMax) else 1
		local chance = math.clamp(rt.exactCashChance * (0.75 + 0.35 * patienceRatio), 0.15, 0.92)
		if rt.isFraud then
			chance = 0
		end

		if rng:NextNumber() < chance then
			rt.askedExactAccepted = true
			CustomerService.updateCustomerPayment(plotIndex, cIdx, "cash", customer.order.totalBill, 0, nil)
			fireFX(player, "exact_cash_accepted", plotIndex, cIdx, {
				customerId = customer.id,
			})
			EconomyService.sendToast(
				player,
				"success",
				string.format("%s setuju kasih uang pas! Tinggal klik konfirmasi & cetak struk!", customer.displayName)
			)
		else
			CustomerService.broadcastCustomer(plotIndex, customer.id)
			EconomyService.sendToast(
				player,
				"warn",
				string.format("%s nggak punya uang pas! Coba Permen Darurat (<=Rp2.000) atau Tunda & Tukar!", customer.displayName)
			)
		end
		return
	end

	-- 4. PERMEN_DARURAT (Tutup kekurangan kembalian <= Rp2.000 dengan permen!)
	if action == "PERMEN_DARURAT" then
		local expected = customer.order.expectedChange
		if expected <= 0 then
			EconomyService.sendToast(player, "info", "Uang pelanggan sudah pas, tidak perlu permen!")
			return
		end
		local data = EconomyService.getPlayerData(player)
		if not data then
			return
		end

		local permenCfg = (DenominationsConfig :: any).PermenFallback
		local maxShortfall = (permenCfg and permenCfg.MaxShortfallRupiah) or 2000
		local rupiahPerCandy = (permenCfg and permenCfg.RupiahCoveredPerCandy) or 500

		local partialCashNotes, shortfall = computeGreedyPartialChange(data.drawerStock, expected)
		-- Jika laci sebenarnya bisa penuh tetapi total kembalian <= Rp2.000, izinkan juga ganti seluruh kembalian <= Rp2.000 dengan permen!
		if shortfall == 0 and expected <= maxShortfall then
			partialCashNotes = {}
			shortfall = expected
		end

		local econAny = EconomyService :: any
		local fallbackAllowed = shortfall > 0 and shortfall <= maxShortfall
		if typeof(econAny.hasEnoughForPermenFallback) == "function" then
			local econCheck = econAny.hasEnoughForPermenFallback(data.drawerStock, expected)
			if econCheck == true and shortfall == 0 and expected <= maxShortfall then
				shortfall = expected
				fallbackAllowed = true
			elseif econCheck == false and expected > maxShortfall then
				fallbackAllowed = false
			end
		end

		if not fallbackAllowed then
			EconomyService.sendToast(
				player,
				"error",
				string.format(
					"Kekurangan kembalian (%s) terlalu besar untuk Permen Darurat (maks Rp2.000)! Klik 'Tunda & Tukar'!",
					FormatUtil.formatRupiah(if shortfall > 0 then shortfall else expected)
				)
			)
			return
		end

		local permenCount = math.max(1, math.ceil(shortfall / rupiahPerCandy))
		local cashChangeAmount = expected - shortfall

		local payOk, payErr = applyCashPaymentSafe(
			player,
			customer.order.paidAmount,
			rt.tenderedNotes,
			partialCashNotes,
			cashChangeAmount
		)
		if not payOk then
			EconomyService.sendToast(player, "error", payErr or "Gagal memproses kembalian Permen Darurat.")
			return
		end

		rt.permenUsed = permenCount
		local orderAny: any = customer.order
		orderAny.permenFallbackUsed = true
		orderAny.permenCount = permenCount

		TransactionService.syncPlayerState(player, plotIndex)
		CustomerService.setCustomerState(plotIndex, customer.id, "READY_TO_PRINT")
		fireFX(player, "payment_accepted", plotIndex, cIdx, {
			customerId = customer.id,
			method = "permen_darurat",
			permenCount = permenCount,
			shortfall = shortfall,
		})
		EconomyService.sendToast(
			player,
			"success",
			string.format(
				"Sisa %s diganti %d butir Permen Darurat! %s maklum & senyum aja!",
				FormatUtil.formatRupiah(shortfall),
				permenCount,
				customer.displayName
			)
		)
		return
	end

	-- 5. POSTPONE (Tunda & Tukar — bekukan & perpanjang kesabaran sementara pemilik lari ke 4 ExchangePoints!)
	if action == "POSTPONE" then
		local freezeSec = (CustomersConfig :: any).PostponeFreezeSec or 45.0
		local ok, untilTime = CustomerService.postponeCounterCustomer(plotIndex, cIdx, freezeSec, 25)
		if not ok then
			EconomyService.sendToast(player, "info", "Pelanggan ini sudah sedang menunggumu tukar uang!")
			return
		end
		fireFX(player, "customer_postponed", plotIndex, cIdx, {
			customerId = customer.id,
			freezeSec = freezeSec,
			postponedUntil = untilTime,
		})
		EconomyService.sendToast(
			player,
			"info",
			string.format(
				"%s bersedia menunggu %d detik! Buruan tukar uang di Tukang Parkir / Minimarket / SPBU / Bank!",
				customer.displayName,
				math.floor(freezeSec)
			)
		)
		return
	end

	EconomyService.sendToast(player, "error", "Aksi pembayaran tidak dikenali.")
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

	local blockReason = DisruptionService.getBlockingReason(plotIndex, cIdx, "printer")
	if blockReason then
		EconomyService.sendToast(player, "error", blockReason)
		TransactionService.syncPlayerState(player, plotIndex)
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
	local printerLevel = if data then (tonumber((data.upgrades :: any).printer_level) or 1) else 1
	local prCfg = (UpgradesConfig :: any).printer_level
	local printerTier = prCfg and prCfg.tiers and (prCfg.tiers[printerLevel] or prCfg.tiers[1])
	local basePrint = (printerTier and printerTier.printSec) or 2.8
	local printSec = if data and (data.tutorialsCompleted or 0) == 0 then math.min(2.0, basePrint) else basePrint
	if MonetizationService.hasPass(player, "fast_process_2x") then
		printSec *= 0.5
	end

	-- Cek peluang gangguan PRINTER_JAMMED + cameo kucing_tidur (dijamin false selama onboarding awal!)
	if DisruptionService.rollPrinterDisruption(player, plotIndex, cIdx) then
		local key = getCounterKey(plotIndex, cIdx)
		activePrintTasks[key] = {
			token = 0,
			customerId = customer.id,
			endAt = 0,
			pausedRemainingSec = printSec,
		}
		CustomerService.setCustomerState(plotIndex, customer.id, "PRINTER_JAMMED")
		return
	end

	PlotService.setPrinterVisualState(plotIndex, cIdx, "printing")
	CustomerService.setCustomerState(plotIndex, customer.id, "PRINTING_RECEIPT")
	fireFX(nil, "dotmatrix_start", plotIndex, cIdx, {
		customerId = customer.id,
		duration = printSec,
		loketName = if data then data.loketName else "",
	})
	schedulePrintFinish(player, plotIndex, cIdx, customer.id, printSec)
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

	CustomerService.notifyOwnerActiveInLoket(plotIndex, true)

	-- Penalti jika penipu_kasbon terlanjur dilayani sampai serah terima!
	if rt.isFraud then
		local archCfg = (CustomersConfig.Archetypes :: any)[customer.archetypeId]
		local penaltyCash = (archCfg and tonumber(archCfg.fraudPenaltyCash)) or math.max(3000, customer.order.baseCommission)
		local data = EconomyService.getPlayerData(player)
		if data then
			local actualLoss = math.min(data.cash, penaltyCash)
			data.cash -= actualLoss
			data.reputation = math.max(0, data.reputation - 2)
			data.tutorialsCompleted += 1
		end
		CustomerService.completeCounterCustomer(plotIndex, cIdx, customer.id)
		TransactionService.syncPlayerState(player, plotIndex)
		fireFX(nil, "fraud_scammed", plotIndex, cIdx, {
			customerId = customer.id,
			penaltyCash = penaltyCash,
		})
		EconomyService.sendToast(
			player,
			"error",
			string.format(
				"Aduh ketipu modus kasbon! Rugi %s & -2 Reputasi. Lain kali klik 'Tolak Penipu'!",
				FormatUtil.formatRupiah(penaltyCash)
			)
		)
		return
	end

	local data = EconomyService.getPlayerData(player)
	local patienceRatio = if customer.patienceMax > 0 then (customer.patience / customer.patienceMax) else 1
	local surgeMult = WorldCycleService.getServiceCommissionMultiplier(customer.order.serviceId)
	local speedTipMult = if customer.timingBonusApplied then ((CustomersConfig :: any).SpeedBoostTipBonusMult or 1.25) else 1.0
	local exactTipMult = if rt.askedExactAccepted then 0.5 else 1.0
	local effectiveTipMult = rt.archetypeTipMult * speedTipMult * exactTipMult

	local rewardCommission: number
	local rewardTip: number
	local manualBonus: number
	local totalCashEarned: number
	local repGain: number

	local econAny = EconomyService :: any
	if typeof(econAny.grantTransactionPayout) == "function" and data then
		-- Hitung komisi & tip server-authoritative lalu commit via grantTransactionPayout
		local plotExpand = tonumber((data.upgrades :: any).plot_expand) or 0
		local acLv = tonumber((data.upgrades :: any).ac_level) or 0
		local expandCfg = (UpgradesConfig :: any).plot_expand
		local acCfg = (UpgradesConfig :: any).ac_level
		local expandTier = expandCfg and expandCfg.tiers and (expandCfg.tiers[plotExpand] or expandCfg.tiers[0])
		local acTier = acCfg and acCfg.tiers and (acCfg.tiers[acLv] or acCfg.tiers[0])

		local branchMult = (expandTier and expandTier.commissionMult) or 1.0
		local rebirthMult = EconomyService.getRebirthMultiplier(data.rebirthCount or 0)
		local goldenMult = QuestService.getGoldenReceiptBonusMult(player)
		local boostMult, _ = EconomyService.getActiveBoostMultiplier(player)
		local passKomisiMult = EconomyService.getPassCommissionMultiplier(player)
		local eventCommMult = EventService.getCommissionMult()
		local eventTipMult = EventService.getTipMult()
		local baseCommission = customer.order.baseCommission

		rewardCommission = math.floor(
			baseCommission * branchMult * rebirthMult * goldenMult * boostMult * passKomisiMult * eventCommMult * surgeMult
		)
		local clampedRatio = math.clamp(patienceRatio, 0, 1)
		local satisfactionFactor = 0.1 + (clampedRatio * 0.25) + (if customer.billCountMatched then 0.05 else 0)
		local vipAdjustedTipMult = if customer.order.isVIP
			then math.max(rt.archetypeTipMult, CustomersConfig.VIPTipMult or 2.5) * speedTipMult * exactTipMult
			else effectiveTipMult
		rewardTip = math.floor(
			baseCommission
				* satisfactionFactor
				* vipAdjustedTipMult
				* ((acTier and acTier.tipMult) or 1.0)
				* eventTipMult
				* rebirthMult
		)
		manualBonus = if rt.usedManualIdpel then 500 else 0

		repGain = 2 + (if clampedRatio >= 0.5 then 1 else 0) + (if customer.billCountMatched and customer.order.billCount >= 2 then 1 else 0)
		if customer.order.isVIP then
			repGain += 2
		end

		local payoutRes = econAny.grantTransactionPayout(player, rewardCommission + manualBonus, rewardTip, repGain, rt.permenUsed)
		if typeof(payoutRes) == "table" and typeof(payoutRes.totalCashEarned) == "number" then
			totalCashEarned = payoutRes.totalCashEarned
		else
			local permenCost = rt.permenUsed * (((DenominationsConfig :: any).PermenFallback and (DenominationsConfig :: any).PermenFallback.CostPerCandyRupiah) or 250)
			totalCashEarned = math.max(0, rewardCommission + rewardTip + manualBonus - permenCost)
		end
	else
		local reward = EconomyService.awardTransactionReward(
			player,
			customer.order,
			patienceRatio,
			effectiveTipMult,
			rt.usedManualIdpel,
			customer.billCountMatched
		)
		rewardCommission = reward.commission
		rewardTip = reward.tip
		manualBonus = reward.manualBonus
		totalCashEarned = reward.totalCashEarned
		repGain = reward.reputationGain

		-- Tambahkan bonus surge harian & potong biaya modal permen jika ada
		if data then
			if surgeMult > 1.01 then
				local extraSurge = math.floor(rewardCommission * (surgeMult - 1.0))
				if extraSurge > 0 then
					data.cash += extraSurge
					data.lifetimeCommission += extraSurge
					rewardCommission += extraSurge
					totalCashEarned += extraSurge
				end
			end
			if rt.permenUsed > 0 then
				local permenCost = rt.permenUsed * 250
				local deduct = math.min(data.cash, permenCost)
				data.cash -= deduct
				totalCashEarned = math.max(0, totalCashEarned - deduct)
			end
		end
	end

	local svc = TransactionsConfig.Services[customer.order.serviceId]
	local svcName = if svc then svc.displayName else customer.order.serviceId

	QuestService.recordTransaction(player, {
		archetypeId = customer.archetypeId,
		serviceId = customer.order.serviceId,
		billCount = customer.order.billCount,
		paymentMethod = customer.order.paymentMethod,
		isVIP = customer.order.isVIP,
		usedManualIdpel = rt.usedManualIdpel,
		exactIdpelMatch = customer.idpelVerified,
		isEmployee = false,
		plotIndex = plotIndex,
		counterIndex = cIdx,
	})
	EconomyService.awardBadgeSafe(player, "first_receipt")
	if customer.order.isVIP then
		EconomyService.awardBadgeSafe(player, "serve_vip")
	end

	if data and (data.tutorialsCompleted or 0) <= 1 then
		AnalyticsService.logOnboardingStep(player, 2, "FirstCustomerServed", {
			serviceId = customer.order.serviceId,
		})
	end
	if totalCashEarned > 0 then
		AnalyticsService.logEconomy(
			player,
			"Source",
			"Rupiah",
			totalCashEarned,
			if data then data.cash else totalCashEarned,
			"TransactionPayout",
			customer.order.serviceId,
			{
				method = customer.order.paymentMethod,
				isVIP = customer.order.isVIP == true,
			}
		)
	end
	AnalyticsService.logCustom(player, "transaction_completed", totalCashEarned, {
		serviceId = customer.order.serviceId,
		paymentMethod = customer.order.paymentMethod,
		isVIP = customer.order.isVIP == true,
		isEmployee = false,
	})

	CustomerService.completeCounterCustomer(plotIndex, cIdx, customer.id)
	TransactionService.syncPlayerState(player, plotIndex)

	fireFX(nil, "handover", plotIndex, cIdx, {
		customerId = customer.id,
		commission = rewardCommission,
		tip = rewardTip,
		manualBonus = manualBonus,
		totalCashEarned = totalCashEarned,
		reputationGain = repGain,
		serviceName = svcName,
		surgeApplied = surgeMult > 1.01,
		permenUsed = rt.permenUsed,
	})

	local bonusParts: { string } = { "Tip " .. FormatUtil.formatRupiah(rewardTip) }
	if manualBonus > 0 then
		table.insert(bonusParts, "IDPEL " .. FormatUtil.formatRupiah(manualBonus))
	end
	if surgeMult > 1.01 then
		table.insert(bonusParts, "Bonus Ramai!")
	end

	EconomyService.sendToast(
		player,
		"success",
		string.format(
			"+%s (%s) | +%d Reputasi",
			FormatUtil.formatRupiah(totalCashEarned),
			table.concat(bonusParts, " + "),
			repGain
		)
	)
end

local function handleFixMachine(player: Player, arg1: any, arg2: any)
	if not checkRateLimit(player, "FixMachine", 0.15) then
		return
	end
	if arg1 ~= nil then
		local t1 = typeof(arg1)
		if (t1 ~= "string" and t1 ~= "number") or (t1 == "string" and #arg1 > 48) or (t1 == "number" and not isFiniteWholeNumber(arg1)) then
			EconomyService.sendToast(player, "warn", "Argumen perbaikan mesin tidak valid.")
			return
		end
	end
	if arg2 ~= nil then
		local t2 = typeof(arg2)
		if (t2 ~= "string" and t2 ~= "number") or (t2 == "string" and #arg2 > 48) or (t2 == "number" and not isFiniteWholeNumber(arg2)) then
			EconomyService.sendToast(player, "warn", "Target perbaikan mesin tidak valid.")
			return
		end
	end
	local ok, msg = DisruptionService.handleFixMachine(player, arg1, arg2)
	if not ok and msg then
		EconomyService.sendToast(player, "warn", msg)
	end
end

local function handleExchangeCash(player: Player, pointId: any, arg2: any, arg3: any, arg4: any)
	if not checkRateLimit(player, "ExchangeCash", 0.45) then
		return
	end
	if typeof(pointId) == "string" then
		if #pointId == 0 or #pointId > 48 then
			EconomyService.sendToast(player, "error", "Titik tukar uang tidak valid.")
			return
		end
	elseif typeof(pointId) == "table" then
		if typeof(pointId.pointId) ~= "string" or #pointId.pointId > 48 then
			EconomyService.sendToast(player, "error", "Titik tukar uang tidak valid.")
			return
		end
	else
		EconomyService.sendToast(player, "error", "Titik tukar uang tidak valid.")
		return
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	local econAny = EconomyService :: any
	if typeof(econAny.handleExchangeCash) ~= "function" then
		EconomyService.sendToast(player, "warn", "Sistem tukar uang sedang dimuat, coba sebentar lagi!")
		return
	end

	local ok, msg = econAny.handleExchangeCash(player, pointId, arg2, arg3, arg4)
	if not ok then
		EconomyService.sendToast(player, "error", msg or "Gagal menukar uang pecahan.")
		return
	end

	QuestService.recordExchange(player)
	EconomyService.awardBadgeSafe(player, "first_exchange")
	TransactionService.syncPlayerState(player, plotIndex)
	local resolvedPointId = if typeof(pointId) == "table" then tostring(pointId.pointId) else tostring(pointId)
	fireFX(player, "cash_exchanged", plotIndex or 1, 1, {
		pointId = resolvedPointId,
	})
	EconomyService.sendToast(player, "success", msg or "Uang kembalian berhasil ditukar!")
end

local function handleCollectTray(player: Player, counterIndex: any)
	if not checkRateLimit(player, "CollectTray", 0.25) then
		return
	end
	if counterIndex ~= nil and (not isFiniteWholeNumber(counterIndex) or counterIndex < 0 or counterIndex > 3) then
		EconomyService.sendToast(player, "error", "Nomor nampan loket tidak valid.")
		return
	end
	local ok, _, err = EmployeeService.collectTray(player, counterIndex, false)
	if not ok and err then
		EconomyService.sendToast(player, "info", err)
	end
end

local function handleBuyUpgrade(player: Player, upgradeId: any)
	if not checkRateLimit(player, "BuyUpgrade", 0.3) then
		return
	end
	if typeof(upgradeId) ~= "string" or upgradeId == "" or #upgradeId > 64 then
		EconomyService.sendToast(player, "error", "ID upgrade tidak valid.")
		return
	end

	-- Konvensi Draft Monetisasi Milestone 4 ("draft:<itemKey>") -> teruskan ke EconomyService -> MonetizationService
	if string.sub(upgradeId, 1, 6) == "draft:" then
		EconomyService.buyUpgrade(player, upgradeId)
		return
	end

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		EconomyService.sendToast(player, "error", "Kamu belum memiliki loket.")
		return
	end

	local econAny = EconomyService :: any
	local ok: boolean
	local msg: string?
	local newLv: number?
	if typeof(econAny.purchaseUpgrade) == "function" then
		ok, msg, newLv = econAny.purchaseUpgrade(player, upgradeId)
	else
		ok, msg, newLv = EconomyService.buyUpgrade(player, upgradeId)
	end

	if not ok then
		EconomyService.sendToast(player, "error", msg or "Gagal membeli upgrade.")
		return
	end

	QuestService.recordUpgradeBought(player, upgradeId, newLv or 1)
	if upgradeId == "qris_unlock" and (newLv or 1) >= 1 then
		EconomyService.awardBadgeSafe(player, "go_qris")
	elseif upgradeId == "plot_expand" and (newLv or 0) >= 2 then
		EconomyService.awardBadgeSafe(player, "cabang_ruko")
	end

	local data = EconomyService.getPlayerData(player)
	if data then
		PlotService.applyUpgrades(plotIndex, data.upgrades)
		EmployeeService.syncPlotEmployees(plotIndex, player)
		CustomerService.onUpgradesChanged(plotIndex)
		TransactionService.syncPlayerState(player, plotIndex)
	end

	fireFX(player, "upgrade_bought", plotIndex, 1, {
		upgradeId = upgradeId,
		newLevel = newLv,
	})
	EconomyService.sendToast(player, "success", msg or "Upgrade berhasil!")
end

local function handleRebirth(player: Player)
	if not checkRateLimit(player, "Rebirth", 1.0) then
		return
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	local ok, msg, newRebirthCount = EconomyService.handleRebirth(player)
	if not ok then
		EconomyService.sendToast(player, "warn", msg or "Syarat Rebirth belum terpenuhi.")
		TransactionService.syncPlayerState(player, plotIndex)
		return
	end

	local rebCount = newRebirthCount or 1
	fireFX(player, "rebirth_completed", plotIndex or 1, 1, {
		rebirthCount = rebCount,
		title = EconomyService.getRebirthTitle(rebCount),
		multiplier = EconomyService.getRebirthMultiplier(rebCount),
	})
	EconomyService.sendToast(player, "success", msg or "Rebirth berhasil!")
end

local function handleClaimDailyReward(player: Player)
	if not checkRateLimit(player, "ClaimDailyReward", 1.0) then
		return
	end
	local ok, msg = QuestService.claimDailyReward(player)
	TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
	if ok then
		EconomyService.sendToast(player, "success", msg or "Hadiah harian berhasil diklaim!")
	else
		EconomyService.sendToast(player, "warn", msg or "Hadiah harian belum siap diklaim.")
	end
end

local function handleClaimQuest(player: Player, rawQuestId: any)
	if not checkRateLimit(player, "ClaimQuest", 0.5) then
		return
	end
	if typeof(rawQuestId) ~= "string" or rawQuestId == "" or #rawQuestId > 64 then
		EconomyService.sendToast(player, "error", "ID misi tidak valid.")
		return
	end
	local ok, msg = QuestService.claimQuest(player, rawQuestId)
	TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
	if ok then
		EconomyService.sendToast(player, "success", msg or "Hadiah misi berhasil diklaim!")
	else
		EconomyService.sendToast(player, "warn", msg or "Misi belum siap diklaim.")
	end
end

local function handleRedeemCode(player: Player, rawCode: any)
	if not checkRateLimit(player, "RedeemCode", 1.0) then
		return
	end
	if typeof(rawCode) ~= "string" or #rawCode > 64 then
		EconomyService.sendToast(player, "error", "Format kode promo tidak valid.")
		return
	end
	local ok, msg = QuestService.redeemCode(player, rawCode)
	TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
	if ok then
		EconomyService.sendToast(player, "success", msg or "Kode promo berhasil ditukar!")
	else
		EconomyService.sendToast(player, "warn", msg or "Kode promo tidak valid.")
	end
end

local function handleUpdateSettings(player: Player, key: any, value: any)
	if not checkRateLimit(player, "UpdateSettings", 0.4) then
		return
	end
	if typeof(key) ~= "string" or #key > 32 or typeof(value) ~= "boolean" then
		return
	end
	if EconomyService.updateSetting(player, key, value) then
		TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
	end
end

local function handleToggleLoketOpen(player: Player, wantClosed: any)
	if not checkRateLimit(player, "ToggleLoketOpen", 0.45) then
		return
	end
	if wantClosed ~= nil and typeof(wantClosed) ~= "boolean" then
		return
	end
	local ok, nextClosed = PlotService.setLoketClosed(player, wantClosed)
	if not ok and nextClosed == nil then
		EconomyService.sendToast(player, "warn", "Kamu belum memiliki loket.")
	end
end

local RunService = game:GetService("RunService")

local registeredRemoteHandlers: { [string]: (Player, ...any) -> () } = {}

local function connectRemote(name: string, handler: (Player, ...any) -> ())
	registeredRemoteHandlers[name] = handler
	if not remotesFolder then
		return
	end
	local remote = remotesFolder:FindFirstChild(name)
	if remote and remote:IsA("RemoteEvent") then
		remote.OnServerEvent:Connect(handler)
	end
end

function TransactionService.dispatchRemoteForTest(
	name: string,
	player: Player,
	resetRateLimit: boolean?,
	...: any
): (boolean, string?)
	if not RunService:IsStudio() then
		return false, "studio only"
	end
	local handler = registeredRemoteHandlers[name]
	if not handler then
		return false, "handler not registered: " .. tostring(name)
	end
	if resetRateLimit == true then
		rateLimits[player] = nil
	end
	local packed = table.pack(...)
	local ok, err = pcall(function()
		handler(player, table.unpack(packed, 1, packed.n))
	end)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

function TransactionService.init(remotes: Folder)
	remotesFolder = remotes

	-- Pastikan service M2, M3 & M4 selalu aktif secara idempoten (aman dipanggil dari init.server.luau juga!)
	AnalyticsService.init()
	DataService.init()
	WorldCycleService.init(remotes)
	EventService.init(remotes)
	MonetizationService.init(remotes)
	DisruptionService.init(remotes)
	EmployeeService.init(remotes)
	QuestService.init(remotes)

	QuestService.setVipSpawner(function(plotIndex: number): (boolean, string?)
		return CustomerService.spawnVIPCustomer(plotIndex)
	end)

	-- Daftarkan callback reset Rebirth agar PlotService, EmployeeService, DisruptionService, & CustomerService ikut bersih!
	EconomyService.onRebirthReset(function(player: Player, plotIndex: number?, _newRebirthCount: number)
		local resolvedPlot = if plotIndex ~= nil then plotIndex else PlotService.getPlayerPlotIndex(player)
		local data = EconomyService.getPlayerData(player)
		if resolvedPlot then
			clearPlotActiveTasks(resolvedPlot)
			DisruptionService.clearAllDisruptions(resolvedPlot)
			CustomerService.clearPlotCustomers(resolvedPlot, 1.2)
			for cIdx = 1, 3 do
				PlotService.setCashTrayVisual(resolvedPlot, cIdx, 0)
				PlotService.setPrinterVisualState(resolvedPlot, cIdx, "ok")
			end
			if data then
				PlotService.applyUpgrades(resolvedPlot, data.upgrades)
				PlotService.setPlotCustomLoketName(resolvedPlot, data.loketName)
			end
			EmployeeService.syncPlotEmployees(resolvedPlot, player)
			CustomerService.onUpgradesChanged(resolvedPlot)
		end
		TransactionService.syncPlayerState(player, resolvedPlot)
		task.spawn(function()
			pcall(DataService.savePlayer, player, false)
		end)
	end)

	-- Daftarkan provider metadata dinamis ke EconomyService agar setiap StateSync selalu membawa data M2 + M3 segar!
	local econAny = EconomyService :: any
	if typeof(econAny.registerMetaProvider) == "function" then
		econAny.registerMetaProvider(TransactionService.buildSyncMeta)
	end

	connectRemote(RemotesContract.ClientToServer.RequestSyncState, handleSyncState)
	connectRemote(RemotesContract.ClientToServer.RequestStartTransaction, handleOpenCounter)
	connectRemote(RemotesContract.ClientToServer.RequestVerifyIdpel, handleVerifyIdpel)
	connectRemote(RemotesContract.ClientToServer.RequestSelectPayment, handleSelectPayment)
	connectRemote(RemotesContract.ClientToServer.RequestConfirmChange, handleConfirmChange)
	connectRemote(RemotesContract.ClientToServer.RequestAskExactCash, handleAskExactCash)
	connectRemote(RemotesContract.ClientToServer.RequestPrintReceipt, handlePrintReceipt)
	connectRemote(RemotesContract.ClientToServer.RequestHandoverReceipt, handleHandoverReceipt)
	connectRemote(RemotesContract.ClientToServer.RequestFixMachine, handleFixMachine)
	connectRemote(RemotesContract.ClientToServer.RequestExchangeCash, handleExchangeCash)
	connectRemote(RemotesContract.ClientToServer.RequestCollectTray, handleCollectTray)
	connectRemote(RemotesContract.ClientToServer.RequestBuyUpgrade, handleBuyUpgrade)
	connectRemote(RemotesContract.ClientToServer.RequestRebirth, handleRebirth)
	connectRemote(RemotesContract.ClientToServer.RequestClaimDailyReward, handleClaimDailyReward)
	connectRemote(RemotesContract.ClientToServer.RequestClaimQuest, handleClaimQuest)
	connectRemote(RemotesContract.ClientToServer.RequestRedeemCode, handleRedeemCode)
	connectRemote(RemotesContract.ClientToServer.RequestUpdateSettings, handleUpdateSettings)
	connectRemote(RemotesContract.ClientToServer.RequestToggleLoketOpen, handleToggleLoketOpen)

	-- ProximityPrompt di Counter_1..3 memicu alur yang sama (100% tervalidasi server)
	PlotService.onCounterPromptTriggered(function(player: Player, counterIndex: number)
		handleOpenCounter(player, counterIndex)
	end)

	-- Bersihkan task PC/Printer/QRIS jika pelanggan di meja kasir pergi karena kesal
	CustomerService.onCounterCustomerAborted(function(plotIndex: number, counterIndex: number, _customerId: string)
		local key = getCounterKey(plotIndex, counterIndex)
		activePcTasks[key] = nil
		activePrintTasks[key] = nil
		activeQrisTokens[key] = nil
	end)

	-- Saat status BUKA <-> TUTUP berubah, bersihkan antrean/task aktif, sinkronkan state & beri feedback jelas ke pemilik
	PlotService.onRestModeChanged(function(owner: Player, plotIndex: number, isRest: boolean)
		if isRest then
			clearPlotActiveTasks(plotIndex)
			DisruptionService.clearCounterDisruptions(plotIndex, nil)
			EconomyService.setPlayerMeta(owner, { restMode = true })
			fireFX(owner, "loket_closed", plotIndex, 1, {})
			EconomyService.sendToast(
				owner,
				"info",
				"Loket DITUTUP sementara. Antrean berhenti & pelanggan pulang tertib tanpa penalti."
			)
			TransactionService.syncPlayerState(owner, plotIndex)
		else
			EconomyService.setPlayerMeta(owner, { restMode = false })
			EconomyService.sendToast(owner, "success", "Loket BUKA kembali! Warga kampung mulai berdatangan.")
			TransactionService.syncPlayerState(owner, plotIndex)
		end
	end)

	-- Saat gangguan diperbaiki, catat progres misi & lanjutkan transaksi PC_STALLED / PRINTER_JAMMED otomatis!
	DisruptionService.onDisruptionFixed(function(player: Player, plotIndex: number, kind: DisruptionService.DisruptionKind, counterIndex: number)
		QuestService.recordDisruptionFixed(player)
		TransactionService.syncPlayerState(player, plotIndex)
		local key = getCounterKey(plotIndex, counterIndex)
		local customer = CustomerService.getCounterCustomer(plotIndex, counterIndex)
		if not customer then
			return
		end

		if kind == "PC_STALLED" and customer.state == "PC_STALLED" then
			local paused = activePcTasks[key]
			local rem = if paused and paused.pausedRemainingSec then math.min(1.2, paused.pausedRemainingSec) else 0.9
			CustomerService.setCustomerState(plotIndex, customer.id, "PROCESSING_PC")
			fireFX(player, "pc_processing", plotIndex, counterIndex, {
				customerId = customer.id,
				duration = rem,
			})
			schedulePCFinish(player, plotIndex, counterIndex, customer.id, rem)
		elseif kind == "PRINTER_JAMMED" and customer.state == "PRINTER_JAMMED" then
			local paused = activePrintTasks[key]
			local rem = if paused and paused.pausedRemainingSec then math.min(1.4, paused.pausedRemainingSec) else 1.1
			local data = EconomyService.getPlayerData(player)
			PlotService.setPrinterVisualState(plotIndex, counterIndex, "printing")
			CustomerService.setCustomerState(plotIndex, customer.id, "PRINTING_RECEIPT")
			fireFX(nil, "dotmatrix_start", plotIndex, counterIndex, {
				customerId = customer.id,
				duration = rem,
				loketName = if data then data.loketName else "",
			})
			schedulePrintFinish(player, plotIndex, counterIndex, customer.id, rem)
		end
	end)

	-- Push StateSync otomatis saat gangguan berubah, tray karyawan berubah, atau siklus hari kampung bergeser
	DisruptionService.onDisruptionChanged(function(player: Player, plotIndex: number)
		TransactionService.syncPlayerState(player, plotIndex)
	end)

	EmployeeService.onTrayChanged(function(player: Player, plotIndex: number)
		TransactionService.syncPlayerState(player, plotIndex)
	end)

	WorldCycleService.onCycleChanged(function()
		for _, player in ipairs(Players:GetPlayers()) do
			local pIdx = PlotService.getPlayerPlotIndex(player)
			if pIdx then
				TransactionService.syncPlayerState(player, pIdx)
			end
		end
	end)

	EventService.onEventChanged(function()
		for _, player in ipairs(Players:GetPlayers()) do
			local pIdx = PlotService.getPlayerPlotIndex(player)
			if pIdx then
				TransactionService.syncPlayerState(player, pIdx)
			end
		end
	end)
end

return TransactionService
