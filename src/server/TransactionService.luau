--!strict
-- TransactionService.luau
-- Menangani seluruh RemoteEvent Milestone 1 & Milestone 2 dengan validasi 100% server-authoritative & rate limiting:
-- IDPEL, multi-tagihan, Proses Ngebut (SPEED_BOOST), QRIS, kembalian pecahan nyata, Minta Uang Pas (ASK_EXACT),
-- Permen Darurat (PERMEN_DARURAT), Tunda & Tukar (POSTPONE), Tolak Penipu Kasbon (REJECT_FRAUD),
-- gangguan fisik (PC/Printer/Router/MCB), tukar uang 4 ExchangePoints, ambil nampan kasir, dan upgrade 12-item.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local Types = require(ReplicatedStorage.Shared.Types)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)
local PPOBConfig = require(ReplicatedStorage.Shared.Config.PPOBConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)
local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local IdpelFormat = require(ReplicatedStorage.Shared.IdpelFormat)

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

type CounterPPOBRuntime = {
	pcState: Types.PCState,
	bootToken: number,
	bootEndAt: number?,
	bootDurationSec: number?,
	printerPowerOn: boolean,
	captchaCode: string?,
	captchaChallengeId: string?,
	captchaCreatedAt: number?,
	captchaIsTired: boolean,
	captchaMatrices: { { string } }?,
	activeInquiry: Types.PPOBInquiryData?,
	inquiryIsWrongTarget: boolean,
	inquiryError: { code: string, message: string }?,
	lastKolektifRecap: { [string]: any }?,
	payToken: number,
}

type CustomerPPOBTx = {
	customerId: string,
	ppobPaid: boolean,
	productId: string,
	nominalPokok: number,
	baseAdmin: number,
	loketAdmin: number,
	depositCost: number,
	adminTier: string,
	adminComplainRolled: boolean,
	adminComplained: boolean,
	tenderApplied: boolean,
	overpaidLoss: number,
	changeAnnoyed: boolean,
	shortfallDemanded: boolean,
	remainingChange: number?,
	adaptiveFailRecorded: boolean,
}

type PhoneOrderBridge = {
	getActiveOrder: ((Player, string?) -> any?)?,
	findOrderForInquiry: ((Player, string, string) -> any?)?,
	markOrderPaid: ((Player, string, { [string]: any }) -> boolean)?,
	markOrderPrinted: ((Player, string) -> boolean)?,
	getPrintableOrder: ((Player) -> any?)?,
}

local remotesFolder: Folder? = nil
local rateLimits: { [Player]: { [string]: number } } = {}
local speedBoostCooldownUntil: { [Player]: number } = {}
local activePcTasks: { [string]: ActiveProcessState } = {}
local activePrintTasks: { [string]: ActiveProcessState } = {}
local activeQrisTokens: { [string]: number } = {}
local counterPPOBStates: { [string]: CounterPPOBRuntime } = {}
local customerTxStates: { [string]: CustomerPPOBTx } = {}
local settledKolektifByPlayer: { [Player]: { [string]: number } } = {}
local activeDepositJobs: { [Player]: number } = {}
local pendingPhoneReceipts: { [Player]: { [string]: { [string]: any } } } = {}
local testForceOverrides: { [Player]: { [string]: any } } = {}
local atmErrorUntil = 0
local atmResetToken = 0
local inquirySeq = 0
local txRecapSeq = 0
local taskSeq = 0
local rng = Random.new()

local cachedNightService: any? = nil
local nightServiceChecked = false
local cachedPhoneService: any? = nil
local phoneServiceChecked = false
local customPhoneBridge: PhoneOrderBridge? = nil

local SORTED_DENOMS_DESC: { number } = { 100000, 50000, 20000, 10000, 5000, 2000, 1000 }

local function getNightSecurityService(): any?
	if nightServiceChecked then
		return cachedNightService
	end
	local mod = script.Parent:FindFirstChild("NightSecurityService")
	if mod and mod:IsA("ModuleScript") then
		nightServiceChecked = true
		local ok, svc = pcall(require, mod)
		if ok and typeof(svc) == "table" then
			cachedNightService = svc
		end
	end
	return cachedNightService
end

local function getPhoneOrderService(): any?
	if phoneServiceChecked then
		return cachedPhoneService
	end
	local mod = script.Parent:FindFirstChild("PhoneOrderService")
	if mod and mod:IsA("ModuleScript") then
		phoneServiceChecked = true
		local ok, svc = pcall(require, mod)
		if ok and typeof(svc) == "table" then
			cachedPhoneService = svc
		end
	end
	return cachedPhoneService
end

local function getPlayerTiredLevel(player: Player): number
	local nightSvc = getNightSecurityService()
	if nightSvc and typeof(nightSvc.getTiredLevel) == "function" then
		local ok, lv = pcall(nightSvc.getTiredLevel, player)
		if ok and typeof(lv) == "number" and lv == lv then
			return math.max(0, math.floor(lv))
		end
	end
	local attr = player:GetAttribute("TiredLevel")
	if typeof(attr) == "number" and attr == attr then
		return math.max(0, math.floor(attr))
	end
	local ns = EconomyService.getNightState(player)
	return if ns then math.max(0, math.floor(ns.tiredLevel or 0)) else 0
end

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

local function getCounterPPOBState(plotIndex: number, counterIndex: number): CounterPPOBRuntime
	local key = getCounterKey(plotIndex, counterIndex)
	local st = counterPPOBStates[key]
	if not st then
		st = {
			pcState = "OFF",
			bootToken = 0,
			bootEndAt = nil,
			bootDurationSec = nil,
			printerPowerOn = false,
			captchaCode = nil,
			captchaChallengeId = nil,
			captchaCreatedAt = nil,
			captchaIsTired = false,
			captchaMatrices = nil,
			activeInquiry = nil,
			inquiryIsWrongTarget = false,
			inquiryError = nil,
			lastKolektifRecap = nil,
			payToken = 0,
		}
		counterPPOBStates[key] = st
	end
	return st
end

local function getOrCreateCustomerTx(customerId: string): CustomerPPOBTx
	local tx = customerTxStates[customerId]
	if not tx then
		tx = {
			customerId = customerId,
			ppobPaid = false,
			productId = "pln_prepaid",
			nominalPokok = 0,
			baseAdmin = 0,
			loketAdmin = 0,
			depositCost = 0,
			adminTier = "wajar",
			adminComplainRolled = false,
			adminComplained = false,
			tenderApplied = false,
			overpaidLoss = 0,
			changeAnnoyed = false,
			shortfallDemanded = false,
			remainingChange = nil,
			adaptiveFailRecorded = false,
		}
		customerTxStates[customerId] = tx
	end
	return tx
end

local function clearPlotCustomerTxStates(plotIndex: number)
	local prefix = "p" .. tostring(plotIndex) .. "_"
	for cId in pairs(customerTxStates) do
		if string.sub(cId, 1, #prefix) == prefix then
			customerTxStates[cId] = nil
		end
	end
end

local function clearPlotPPOBHardware(plotIndex: number)
	for cIdx = 1, 3 do
		local st = getCounterPPOBState(plotIndex, cIdx)
		st.pcState = "OFF"
		st.bootToken += 1
		st.payToken += 1
		st.bootEndAt = nil
		st.bootDurationSec = nil
		st.printerPowerOn = false
		st.captchaCode = nil
		st.captchaChallengeId = nil
		st.captchaCreatedAt = nil
		st.captchaMatrices = nil
		st.activeInquiry = nil
		st.inquiryIsWrongTarget = false
		st.inquiryError = nil
	end
end

local function generateCaptchaForCounter(player: Player, st: CounterPPOBRuntime): Types.PPOBCaptchaChallenge
	local tired = getPlayerTiredLevel(player) > 0
	local cfg = PPOBConfig.Captcha
	local digitsCount = if tired then cfg.TiredDigits else cfg.NormalDigits
	local chars = table.create(digitsCount)
	for i = 1, digitsCount do
		chars[i] = tostring(rng:NextInteger(0, 9))
	end
	local code = table.concat(chars, "")
	inquirySeq += 1
	local challengeId = string.format("cap_%d_%d", player.UserId, inquirySeq)
	local matrices = PPOBConfig.buildCaptchaMatrices(code)

	st.captchaCode = code
	st.captchaChallengeId = challengeId
	st.captchaCreatedAt = os.clock()
	st.captchaIsTired = tired
	st.captchaMatrices = matrices

	return {
		challengeId = challengeId,
		digitsCount = digitsCount,
		isTired = tired,
		width = cfg.Width,
		height = cfg.Height,
		matrices = matrices,
		noiseDensity = if tired then cfg.TiredNoiseDensity else cfg.NormalNoiseDensity,
		jitterDeg = if tired then cfg.TiredJitterDeg else cfg.NormalJitterDeg,
	}
end

local function getCurrentWorldDayIndex(): number
	local meta = WorldCycleService.getSyncMetadata()
	if typeof(meta) == "table" and isFiniteNumber(meta.dayIndex) then
		return math.max(1, math.floor(meta.dayIndex))
	end
	return 1
end

local function getCurrentTimeLabel(): string
	local meta = WorldCycleService.getSyncMetadata()
	if typeof(meta) == "table" and typeof(meta.dayTimeLabel) == "string" then
		local hhmm = string.match(meta.dayTimeLabel, "%d%d:%d%d")
		if hhmm then
			return hhmm
		end
	end
	return "09:00"
end

local function buildPublicInquiryCopy(inq: Types.PPOBInquiryData?): { [string]: any }?
	if not inq then
		return nil
	end
	local copy: { [string]: any } = {
		inquiryId = inq.inquiryId,
		source = inq.source,
		counterIndex = inq.counterIndex,
		customerId = inq.customerId,
		phoneOrderId = inq.phoneOrderId,
		productId = inq.productId,
		productName = inq.productName,
		idpel = inq.idpel,
		customerName = inq.customerName,
		description = inq.description,
		billCount = inq.billCount,
		nominalPokok = inq.nominalPokok,
		baseAdmin = inq.baseAdmin,
		loketAdmin = inq.loketAdmin,
		totalTagihan = inq.totalTagihan,
		depositCost = inq.depositCost,
		status = inq.status,
		tokenCode = inq.tokenCode,
		adminTier = inq.adminTier,
		transferDetails = if inq.transferDetails then table.clone(inq.transferDetails) else nil,
		kolektifGroupId = inq.kolektifGroupId,
		kolektifGroupName = inq.kolektifGroupName,
		createdAt = inq.createdAt,
	}
	if typeof(inq.kolektifItems) == "table" then
		local itemsCopy: { { [string]: any } } = {}
		for i, row in ipairs(inq.kolektifItems) do
			itemsCopy[i] = table.clone(row)
		end
		copy.kolektifItems = itemsCopy
	end
	return copy
end

local function pushPPOBStateSync(player: any, plotIndex: number?, lastError: string?)
	if not isRealPlayer(player) or not (player :: Player).Parent or not remotesFolder then
		return
	end
	local syncRemote = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.PPOBStateSync)
	if not syncRemote or not syncRemote:IsA("RemoteEvent") then
		return
	end

	local pl = player :: Player
	local resolvedPlot = if plotIndex ~= nil then plotIndex else PlotService.getPlayerPlotIndex(pl)
	local data = EconomyService.getPlayerData(pl)
	local now = os.clock()
	local tiredLevel = getPlayerTiredLevel(pl)
	local dayIdx = getCurrentWorldDayIndex()
	local settledMap = settledKolektifByPlayer[pl] or {}

	local countersPayload: { [string]: any } = {}
	for cIdx = 1, 3 do
		local cKey = tostring(cIdx)
		if resolvedPlot then
			local st = getCounterPPOBState(resolvedPlot, cIdx)
			local capPayload: Types.PPOBCaptchaChallenge? = nil
			if st.pcState == "APP_LOGIN" and st.captchaChallengeId and st.captchaMatrices then
				local cfg = PPOBConfig.Captcha
				capPayload = {
					challengeId = st.captchaChallengeId,
					digitsCount = if st.captchaIsTired then cfg.TiredDigits else cfg.NormalDigits,
					isTired = st.captchaIsTired,
					width = cfg.Width,
					height = cfg.Height,
					matrices = st.captchaMatrices,
					noiseDensity = if st.captchaIsTired then cfg.TiredNoiseDensity else cfg.NormalNoiseDensity,
					jitterDeg = if st.captchaIsTired then cfg.TiredJitterDeg else cfg.NormalJitterDeg,
				}
			end
			local cust = CustomerService.getCounterCustomer(resolvedPlot, cIdx)
			local txMeta = if cust then customerTxStates[cust.id] else nil
			countersPayload[cKey] = {
				pcState = st.pcState,
				bootDurationSec = st.bootDurationSec,
				bootRemainingSec = if st.pcState == "BOOTING" and st.bootEndAt
					then math.max(0, st.bootEndAt - now)
					else 0,
				printerPowerOn = st.printerPowerOn,
				captcha = capPayload,
				activeInquiry = buildPublicInquiryCopy(st.activeInquiry),
				inquiryError = if st.inquiryError then table.clone(st.inquiryError) else nil,
				changeDemandRemaining = if txMeta and txMeta.shortfallDemanded then txMeta.remainingChange else nil,
			}
		else
			countersPayload[cKey] = {
				pcState = "OFF",
				bootRemainingSec = 0,
				printerPowerOn = false,
			}
		end
	end

	local kolektifList: { { [string]: any } } = {}
	for _, grp in ipairs(PPOBConfig.KolektifGroups) do
		table.insert(kolektifList, {
			id = grp.id,
			name = grp.name,
			collectorName = grp.collectorName,
			rtLabel = grp.rtLabel,
			itemCount = #grp.items,
			settledToday = (settledMap[grp.id] == dayIdx),
		})
	end

	local depositBal = EconomyService.getDepositBalance(pl)
	local kasSetor = EconomyService.getKasSetor(pl)
	local curCash = if data then math.max(0, math.floor(data.cash or 0)) else 0
	local c1 = countersPayload["1"]

	syncRemote:FireClient(pl, {
		depositBalance = depositBal,
		kasSetor = kasSetor,
		cash = curCash,
		maxDepositable = kasSetor + curCash,
		hasPhoneWA = EconomyService.hasPhoneWA(pl),
		tiredLevel = tiredLevel,
		atmErrorRemainingSec = math.max(0, math.ceil(atmErrorUntil - now)),
		adminFeeSettings = EconomyService.getAdminFeeSettings(pl),
		pcPowerState = if c1 then c1.pcState else "OFF",
		printerPowerOn = if c1 then c1.printerPowerOn else false,
		counters = countersPayload,
		dailyRecap = EconomyService.getDailyRecap(pl),
		kolektifGroups = kolektifList,
		lastError = lastError,
		serverTime = now,
	})
end

local function fireDepositEvent(player: Player, payload: Types.DepositEventPayload)
	if not player.Parent or not remotesFolder then
		return
	end
	local rem = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.DepositEvent)
	if rem and rem:IsA("RemoteEvent") then
		rem:FireClient(player, payload)
	end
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
	settledKolektifByPlayer[player] = nil
	activeDepositJobs[player] = nil
	pendingPhoneReceipts[player] = nil
	testForceOverrides[player] = nil
	QuestService.cleanupPlayer(player)
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		clearPlotActiveTasks(plotIndex)
		clearPlotPPOBHardware(plotIndex)
		clearPlotCustomerTxStates(plotIndex)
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
	pushPPOBStateSync(player, plotIndex, nil)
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

	local isRest = PlotService.isRestMode(plotIndex)

	if cIdx >= 2 then
		local cFolder = PlotService.getCounterFolder(plotIndex, cIdx)
		if cFolder and cFolder:GetAttribute("HasEmployee") == true then
			EconomyService.sendToast(player, "info", string.format("Loket %d sedang dilayani karyawan kasirmu!", cIdx))
			return
		end
	end

	if not isRest then
		CustomerService.notifyOwnerActiveInLoket(plotIndex, false)
	end

	if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
		EconomyService.sendToast(player, "warn", "Listrik loket sedang jeglek! Naikkan saklar MCB di dinding dulu!")
		TransactionService.syncPlayerState(player, plotIndex)
		return
	end

	local cState = getCounterPPOBState(plotIndex, cIdx)
	local customer = CustomerService.getCounterCustomer(plotIndex, cIdx)
	pushPPOBStateSync(player, plotIndex, nil)

	if isRest or not customer or customer.state == "APPROACHING_COUNTER" then
		-- Pemain bebas duduk kapan saja (kosong, pelanggan masih berjalan, atau saat loket TUTUP)
		if isRest then
			EconomyService.sendToast(player, "info", "Loket sedang TUTUP — kamu tetap bisa cek PC, laporan & tarif.")
		end
		fireFX(player, "open_counter_ui", plotIndex, cIdx, {
			customerId = nil,
			state = if customer then customer.state else "IDLE",
			pcState = cState.pcState,
			printerPowerOn = cState.printerPowerOn,
		})
		return
	end

	fireFX(player, "open_counter_ui", plotIndex, cIdx, {
		customerId = customer.id,
		state = customer.state,
		pcState = cState.pcState,
		printerPowerOn = cState.printerPowerOn,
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

	-- Fase 3 anti-bypass: wajib PC menyala & sudah login NusaBayar PPOB, 0 auto-copy!
	local cState = getCounterPPOBState(plotIndex, cIdx)
	if cState.pcState ~= "APP_MAIN" then
		EconomyService.sendToast(player, "warn", "Nyalakan komputer dan masuk ke portal NusaBayar dulu ya.")
		pushPPOBStateSync(player, plotIndex, "PC_NOT_LOGGED_IN")
		return
	end
	if usedQuickCopy == true then
		EconomyService.sendToast(player, "error", "Nomor pelanggan perlu diketik sendiri dari catatan warga.")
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
		EconomyService.sendToast(player, "error", "Nomor pelanggan belum sesuai.")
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
	local targetIdpel = string.gsub(customer.order.idpel, "%D", "")

	if cleanDigits ~= targetIdpel then
		EconomyService.sendToast(player, "error", "Nomor pelanggan belum cocok! Periksa lagi catatannya.")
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

	-- Potong Saldo Deposit secara server-authoritative agar jalur legacy tidak bisa melompati deposit!
	local prodId = PPOBConfig.resolveProductId(customer.order.serviceId) or "pln_prepaid"
	local prod = PPOBConfig.getProduct(prodId) or PPOBConfig.Products.pln_prepaid
	local loketAdmin, baseAdmin, tierEval = EconomyService.getProductAdminFee(player, prod.id)
	local nominalPokok = math.max(0, math.floor(customer.order.unitAmount * math.max(1, customer.order.billCount)))
	local depositCost = nominalPokok + baseAdmin

	local depOk, depErr = EconomyService.deductDeposit(player, depositCost, prod.id)
	if not depOk then
		EconomyService.sendToast(player, "error", depErr or "Saldo Deposit Tidak Cukup! Isi deposit di Bank Kampung / ATM.")
		pushPPOBStateSync(player, plotIndex, "INSUFFICIENT_DEPOSIT")
		return
	end

	local txMeta = getOrCreateCustomerTx(customer.id)
	txMeta.ppobPaid = true
	txMeta.productId = prod.id
	AnalyticsService.logOnboardingStep(player, 3, "InputIdpelPertama", {
		serviceId = prod.id,
	})
	txMeta.nominalPokok = nominalPokok
	txMeta.baseAdmin = baseAdmin
	txMeta.loketAdmin = loketAdmin
	txMeta.depositCost = depositCost
	txMeta.adminTier = tierEval.tier

	local custSvcAny: any = CustomerService
	if typeof(custSvcAny.updateOrderTotalWithAdmin) == "function" then
		custSvcAny.updateOrderTotalWithAdmin(plotIndex, cIdx, nominalPokok, loketAdmin)
	end

	txRecapSeq += 1
	EconomyService.recordDailyRecapEntry(player, {
		txId = string.format("NB-%05d", txRecapSeq),
		timeLabel = getCurrentTimeLabel(),
		productId = prod.id,
		productName = prod.displayName,
		idpel = targetIdpel,
		customerName = customer.displayName,
		nominalPokok = nominalPokok,
		baseAdmin = baseAdmin,
		loketAdmin = loketAdmin,
		totalTagihan = nominalPokok + loketAdmin,
		netProfit = math.max(0, loketAdmin - baseAdmin),
		status = "SUKSES",
		source = "counter",
	})

	customer.idpelVerified = true
	customer.billCountMatched = true
	rt.usedManualIdpel = true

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
		EconomyService.sendToast(player, "warn", "Jaringan internet tersendat, komputer memproses lebih lambat!")
	end

	TransactionService.syncPlayerState(player, plotIndex)
	pushPPOBStateSync(player, plotIndex, nil)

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
			EconomyService.sendToast(player, "error", "Pasang papan kode QRIS dulu lewat Toko Perlengkapan!")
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
			EconomyService.markLearningMastered(player, "cash_change")
			EconomyService.sendToast(player, "success", "Pembayaran QRIS masuk! Tinggal cetak struknya.")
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
		EconomyService.markLearningMastered(player, "cash_change")
		EconomyService.sendToast(player, "success", "Pembayaran QRIS dikonfirmasi! Langsung cetak struk!")
		return
	end

	if customer.state ~= "CASH_HANDLING" and customer.state ~= "AWAITING_PAYMENT" then
		EconomyService.sendToast(player, "warn", "Belum masuk tahap pembayaran tunai.")
		return
	end

	if typeof(selectedNotes) ~= "table" then
		EconomyService.sendToast(player, "error", "Format pecahan kembalian tidak valid.")
		return
	end

	-- Item 12: Kembalian manual fleksibel (menerima nominal pas, lebih, atau kurang selama stok laci cukup!)
	local txMeta = getOrCreateCustomerTx(customer.id)
	local expectedChange = math.max(0, math.floor(customer.order.expectedChange or 0))
	local shouldApplyTender = not txMeta.tenderApplied

	local okApply, applyErr, givenTotal = EconomyService.applyFlexibleCashChange(
		player,
		rt.tenderedNotes,
		selectedNotes,
		shouldApplyTender
	)
	if not okApply then
		EconomyService.sendToast(player, "error", applyErr or "Kembalian tidak valid.")
		return
	end

	-- Uang bayar pelanggan hanya boleh masuk laci TEPAT SATU KALI per pelanggan!
	if shouldApplyTender then
		txMeta.tenderApplied = true
	end

	-- Pengampunan kesalahan pertama salah kembalian oleh warga tetangga di tempat (Rp0 rugi & 0 penalti reputasi!)
	local overrides = if RunService:IsStudio() then testForceOverrides[player] else nil
	local forgivenessAllowed = not (overrides and overrides.disableForgiveness == true)
	if givenTotal ~= expectedChange and forgivenessAllowed and not EconomyService.isLearningForgivenUsed(player, "wrongChange") then
		EconomyService.consumeLearningForgiveness(player, "wrongChange")
		if givenTotal > expectedChange then
			local excess = givenTotal - expectedChange
			EconomyService.returnNotesToDrawer(player, excess)
			local forgiveLine = string.format(
				"Masih baru jaga loket ya? Ini kembaliannya kelebihan %s, saya balikin selisihnya ya.",
				FormatUtil.formatRupiah(excess)
			)
			CustomerService.emitCustomerReaction(plotIndex, customer.id, "overchange_honest", forgiveLine, {
				diff = excess,
				forgiven = true,
			})
			EconomyService.sendToast(
				player,
				"info",
				string.format("%s maklum kamu masih baru dan mengembalikan kelebihan uang %s.", customer.displayName, FormatUtil.formatRupiah(excess))
			)
			txMeta.shortfallDemanded = false
			txMeta.remainingChange = nil
			TransactionService.syncPlayerState(player, plotIndex)
			pushPPOBStateSync(player, plotIndex, nil)
			CustomerService.setCustomerState(plotIndex, customer.id, "READY_TO_PRINT")
			fireFX(player, "payment_accepted", plotIndex, cIdx, {
				customerId = customer.id,
				method = "cash",
				changeOutcome = "overchange_honest",
				givenChange = givenTotal,
				forgiven = true,
			})
			return
		else
			local shortfall = expectedChange - givenTotal
			if shortfall <= 5000 then
				local forgiveLine = string.format(
					"Baru belajar hitung kembalian ya? Kurang %s nggak apa-apa deh, lain kali dihitung pas ya.",
					FormatUtil.formatRupiah(shortfall)
				)
				CustomerService.emitCustomerReaction(plotIndex, customer.id, "underchange_chill", forgiveLine, {
					diff = -shortfall,
					forgiven = true,
				})
				EconomyService.sendToast(
					player,
					"info",
					string.format("%s memaklumi kembalian kurang %s karena kamu masih baru.", customer.displayName, FormatUtil.formatRupiah(shortfall))
				)
				txMeta.shortfallDemanded = false
				txMeta.remainingChange = nil
				TransactionService.syncPlayerState(player, plotIndex)
				pushPPOBStateSync(player, plotIndex, nil)
				CustomerService.setCustomerState(plotIndex, customer.id, "READY_TO_PRINT")
				fireFX(player, "payment_accepted", plotIndex, cIdx, {
					customerId = customer.id,
					method = "cash",
					changeOutcome = "underchange_chill",
					givenChange = givenTotal,
					forgiven = true,
				})
				return
			else
				txMeta.shortfallDemanded = true
				txMeta.remainingChange = shortfall
				customer.patience = math.min(customer.patienceMax, customer.patience + 8)
				local gentleMsg = string.format(
					"Pelan-pelan aja hitungnya ya, kembaliannya masih kurang %s lagi nih.",
					FormatUtil.formatRupiah(shortfall)
				)
				CustomerService.updateCustomerPayment(plotIndex, cIdx, "cash", customer.order.paidAmount, shortfall, rt.tenderedNotes)
				CustomerService.emitCustomerReaction(plotIndex, customer.id, "underchange_demand", gentleMsg, {
					diff = -shortfall,
					remainingChange = shortfall,
					forgiven = true,
				})
				fireFX(player, "change_shortfall_demand", plotIndex, cIdx, {
					customerId = customer.id,
					remainingChange = shortfall,
					diff = -shortfall,
					message = gentleMsg,
				})
				TransactionService.syncPlayerState(player, plotIndex)
				pushPPOBStateSync(player, plotIndex, "CHANGE_SHORTFALL_DEMAND")
				EconomyService.sendToast(player, "info", string.format("%s mengingatkan ramah: kembalian masih kurang %s lagi.", customer.displayName, FormatUtil.formatRupiah(shortfall)))
				return
			end
		end
	end

	-- Evaluasi reaksi adil atas kelebihan / kekurangan kembalian (memakai CustomerService.evaluateChangeReaction bila tersedia)
	local rtAny: any = rt
	if overrides then
		if typeof(overrides.overchangeTrait) == "string" then
			rtAny.overchangeTrait = overrides.overchangeTrait
		end
		if typeof(overrides.underchangeTrait) == "string" then
			rtAny.underchangeTrait = overrides.underchangeTrait
		end
	end

	local evalRes: any = nil
	local custSvcAny: any = CustomerService
	if typeof(custSvcAny.evaluateChangeReaction) == "function" then
		evalRes = custSvcAny.evaluateChangeReaction(plotIndex, cIdx, expectedChange, givenTotal, {
			autoEmitBubble = true,
			updateRemainingChangeOnDemand = false,
		})
	else
		-- Fallback evaluasi mandiri bila CustomerService belum mengekspor evaluateChangeReaction
		if givenTotal == expectedChange then
			evalRes = { outcome = "exact", repDelta = 0, holdDrawerOpen = false, remainingChange = 0, excess = 0, shortfall = 0, message = "" }
		elseif givenTotal > expectedChange then
			local excess = givenTotal - expectedChange
			local honest = rng:NextNumber() < PPOBConfig.ChangeFairness.OverchangeHonestChance
			evalRes = {
				outcome = if honest then "overchange_honest" else "overchange_keep",
				repDelta = 0,
				holdDrawerOpen = false,
				remainingChange = 0,
				excess = excess,
				shortfall = 0,
				message = if honest
					then string.format("Eh Mas/Mbak, kembaliannya kelebihan %s, ini saya balikin ya!", FormatUtil.formatRupiah(excess))
					else "Makasih ya!",
			}
		else
			local shortfall = expectedChange - givenTotal
			local cf = PPOBConfig.ChangeFairness
			local outcome: string
			if shortfall > cf.UnderchangeForceDemandAbove then
				outcome = "underchange_demand"
			elseif shortfall <= cf.UnderchangeSmallMax then
				local r = rng:NextNumber()
				if r < cf.UnderchangeSmallChillChance then
					outcome = "underchange_chill"
				elseif r < cf.UnderchangeSmallChillChance + cf.UnderchangeSmallAnnoyedChance then
					outcome = "underchange_annoyed"
				else
					outcome = "underchange_demand"
				end
			else
				if rng:NextNumber() < cf.UnderchangeMidAnnoyedChance then
					outcome = "underchange_annoyed"
				else
					outcome = "underchange_demand"
				end
			end
			local repLoss = if outcome == "underchange_annoyed"
				then (if shortfall >= 4000 then cf.AnnoyedRepLossHigh elseif shortfall >= 2500 then cf.AnnoyedRepLossMid else cf.AnnoyedRepLossSmall)
				else 0
			evalRes = {
				outcome = outcome,
				repDelta = -repLoss,
				holdDrawerOpen = (outcome == "underchange_demand"),
				remainingChange = if outcome == "underchange_demand" then shortfall else 0,
				excess = 0,
				shortfall = shortfall,
				message = if outcome == "underchange_demand"
					then string.format("Masih kurang %s lagi nih, pas-in dulu dong!", FormatUtil.formatRupiah(shortfall))
					elseif outcome == "underchange_annoyed"
					then string.format("Hitung kembalian kok kurang %s sih!", FormatUtil.formatRupiah(shortfall))
					else "Kurang dikit nggak apa-apa deh.",
			}
		end
	end

	local outcome = tostring(evalRes.outcome or "exact")

	if outcome == "overchange_honest" then
		local excess = math.max(0, math.floor(tonumber(evalRes.excess) or (givenTotal - expectedChange)))
		EconomyService.returnNotesToDrawer(player, excess)
		EconomyService.sendToast(
			player,
			"info",
			string.format("%s jujur mengembalikan kelebihan kembalian %s!", customer.displayName, FormatUtil.formatRupiah(excess))
		)
	elseif outcome == "overchange_keep" then
		local excess = math.max(0, math.floor(tonumber(evalRes.excess) or (givenTotal - expectedChange)))
		txMeta.overpaidLoss += excess
		EconomyService.recordWrongChangeLoss(player, excess)
		if not txMeta.adaptiveFailRecorded then
			txMeta.adaptiveFailRecorded = true
			EconomyService.recordAdaptiveOutcome(player, "failure")
		end
		EconomyService.sendToast(
			player,
			"warn",
			string.format("Waduh! Kembalian kelebihan %s dibawa pergi oleh %s!", FormatUtil.formatRupiah(excess), customer.displayName)
		)
	elseif outcome == "underchange_chill" then
		local shortfall = math.max(0, math.floor(tonumber(evalRes.shortfall) or (expectedChange - givenTotal)))
		EconomyService.sendToast(
			player,
			"info",
			string.format("%s santai aja meski kembalian kurang %s.", customer.displayName, FormatUtil.formatRupiah(shortfall))
		)
	elseif outcome == "underchange_annoyed" then
		local shortfall = math.max(0, math.floor(tonumber(evalRes.shortfall) or (expectedChange - givenTotal)))
		local repDelta = tonumber(evalRes.repDelta) or -2
		if repDelta < 0 then
			EconomyService.applyReputationDelta(player, repDelta)
		end
		txMeta.changeAnnoyed = true
		if not txMeta.adaptiveFailRecorded then
			txMeta.adaptiveFailRecorded = true
			EconomyService.recordAdaptiveOutcome(player, "failure")
		end
		EconomyService.sendToast(
			player,
			"warn",
			string.format("%s menggerutu karena kembaliannya kurang %s.", customer.displayName, FormatUtil.formatRupiah(shortfall))
		)
	elseif outcome == "underchange_demand" then
		local remShortfall = math.max(1000, math.floor(tonumber(evalRes.remainingChange) or (expectedChange - givenTotal)))
		txMeta.shortfallDemanded = true
		txMeta.remainingChange = remShortfall
		if not txMeta.adaptiveFailRecorded then
			txMeta.adaptiveFailRecorded = true
			EconomyService.recordAdaptiveOutcome(player, "failure")
		end

		-- Update expectedChange ke sisa kekurangan (laci tetap terbuka di CASH_HANDLING sampai dilunasi!)
		CustomerService.updateCustomerPayment(
			plotIndex,
			cIdx,
			"cash",
			customer.order.paidAmount,
			remShortfall,
			rt.tenderedNotes
		)
		fireFX(player, "change_shortfall_demand", plotIndex, cIdx, {
			customerId = customer.id,
			remainingChange = remShortfall,
			diff = -remShortfall,
			message = evalRes.message,
		})
		TransactionService.syncPlayerState(player, plotIndex)
		pushPPOBStateSync(player, plotIndex, "CHANGE_SHORTFALL_DEMAND")
		EconomyService.sendToast(
			player,
			"error",
			string.format(
				"%s menagih: Masih kurang %s lagi! Tambah pecahan dari laci.",
				customer.displayName,
				FormatUtil.formatRupiah(remShortfall)
			)
		)
		return
	end

	-- Jika lolos (pas, overchange selesai, chill, atau annoyed), lanjut ke cetak struk!
	txMeta.shortfallDemanded = false
	txMeta.remainingChange = nil
	if not txMeta.tenderApplied then
		-- Pastikan uang bayar pelanggan masuk laci bila belum sempat (mis. underchange 0 yang cuek/annoyed)
		EconomyService.applyFlexibleCashChange(player, rt.tenderedNotes, {}, true)
		txMeta.tenderApplied = true
	end

	if outcome == "exact" then
		EconomyService.markLearningMastered(player, "cash_change")
	end

	TransactionService.syncPlayerState(player, plotIndex)
	pushPPOBStateSync(player, plotIndex, nil)
	CustomerService.setCustomerState(plotIndex, customer.id, "READY_TO_PRINT")
	fireFX(player, "payment_accepted", plotIndex, cIdx, {
		customerId = customer.id,
		method = "cash",
		changeOutcome = outcome,
		givenChange = givenTotal,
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
			EconomyService.sendToast(player, "warn", "Tarik napas sebentar sebelum mempercepat proses lagi ya!")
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
		EconomyService.sendToast(player, "success", "Tangan kasir makin cekatan! Tagihan selesai lebih cepat.")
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
		customerTxStates[customer.id] = nil
		local cState = getCounterPPOBState(plotIndex, cIdx)
		if cState.activeInquiry and cState.activeInquiry.customerId == customer.id then
			cState.activeInquiry = nil
			cState.inquiryIsWrongTarget = false
			cState.inquiryError = nil
		end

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
			"Jeli banget! Modus minta kasbon berhasil kamu tolak."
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
				string.format("%s tidak bawa uang pas! Bisa tawarkan permen kembalian kecil atau minta tunggu sebentar.", customer.displayName)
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
					"Selisih kembalian %s terlalu banyak kalau diganti permen! Minta pelanggan tunggu sebentar lalu tukar uang receh dulu.",
					FormatUtil.formatRupiah(if shortfall > 0 then shortfall else expected)
				)
			)
			return
		end

		local permenCount = math.max(1, math.ceil(shortfall / rupiahPerCandy))
		local cashChangeAmount = expected - shortfall

		local txMeta = getOrCreateCustomerTx(customer.id)
		local tenderToApply = if txMeta.tenderApplied then {} else rt.tenderedNotes
		local payOk, payErr = applyCashPaymentSafe(
			player,
			customer.order.paidAmount,
			tenderToApply,
			partialCashNotes,
			cashChangeAmount
		)
		if not payOk then
			EconomyService.sendToast(player, "error", payErr or "Gagal memproses kembalian Permen Darurat.")
			return
		end

		txMeta.tenderApplied = true
		txMeta.shortfallDemanded = false
		txMeta.remainingChange = nil
		rt.permenUsed = permenCount
		local orderAny: any = customer.order
		orderAny.permenFallbackUsed = true
		orderAny.permenCount = permenCount

		TransactionService.syncPlayerState(player, plotIndex)
		pushPPOBStateSync(player, plotIndex, nil)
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
				"%s bersedia menunggu sebentar! Segera tukar uang pecahan di Tukang Parkir, Minimarket, SPBU, atau Bank.",
				customer.displayName
			)
		)
		return
	end

	EconomyService.sendToast(player, "error", "Aksi pembayaran tidak dikenali.")
end

local function startPrintPhoneOrder(player: Player, plotIndex: number, cIdx: number, phoneOrderId: string?): boolean
	local phoneSvc = getPhoneOrderService()
	local targetOrd: any = nil
	if phoneSvc and typeof(phoneSvc.getPrintableOrder) == "function" then
		targetOrd = phoneSvc.getPrintableOrder(player)
	end
	if not targetOrd and customPhoneBridge and customPhoneBridge.getPrintableOrder then
		targetOrd = customPhoneBridge.getPrintableOrder(player)
	end
	if not targetOrd or (phoneOrderId ~= nil and phoneOrderId ~= "" and targetOrd.orderId ~= phoneOrderId) then
		local pMap = pendingPhoneReceipts[player]
		if pMap and typeof(phoneOrderId) == "string" and pMap[phoneOrderId] then
			targetOrd = pMap[phoneOrderId]
		end
	end
	if not targetOrd then
		return false
	end

	local data = EconomyService.getPlayerData(player)
	local printerLevel = if data then (tonumber((data.upgrades :: any).printer_level) or 1) else 1
	local prCfg = (UpgradesConfig :: any).printer_level
	local printerTier = prCfg and prCfg.tiers and (prCfg.tiers[printerLevel] or prCfg.tiers[1])
	local basePrint = (printerTier and printerTier.printSec) or 2.4
	local printSec = math.min(1.6, basePrint)
	if MonetizationService.hasPass(player, "fast_process_2x") then
		printSec *= 0.5
	end

	local ordId = tostring(targetOrd.orderId)
	PlotService.setPrinterVisualState(plotIndex, cIdx, "printing")
	fireFX(nil, "dotmatrix_start", plotIndex, cIdx, {
		customerId = ordId,
		phoneOrderId = ordId,
		duration = printSec,
		loketName = if data then data.loketName else "",
	})
	fireFX(player, "phone_order_print", plotIndex, cIdx, {
		orderId = ordId,
		duration = printSec,
		receipt = {
			orderId = ordId,
			customerName = targetOrd.senderName or targetOrd.customerName or "Warga",
			productId = targetOrd.productId,
			productLabel = targetOrd.productLabel or targetOrd.productId,
			idpel = targetOrd.idpel,
			nominalPokok = targetOrd.nominalPokok or 0,
			loketAdmin = targetOrd.loketAdmin or 0,
			totalTagihan = targetOrd.totalCustomerPay or targetOrd.nominalPokok or 0,
			receiptRef = targetOrd.receiptRef or "",
			loketName = if data then data.loketName else "",
		},
	})

	task.delay(math.max(0.25, printSec), function()
		if not player.Parent then
			return
		end
		PlotService.setPrinterVisualState(plotIndex, cIdx, "ok")
		if phoneSvc and typeof(phoneSvc.markOrderPrinted) == "function" then
			pcall(phoneSvc.markOrderPrinted, player, ordId)
		elseif customPhoneBridge and customPhoneBridge.markOrderPrinted then
			pcall(customPhoneBridge.markOrderPrinted, player, ordId)
		end
		fireFX(nil, "dotmatrix_done", plotIndex, cIdx, {
			customerId = ordId,
			phoneOrderId = ordId,
		})
		pushPPOBStateSync(player, plotIndex, nil)
		EconomyService.sendToast(player, "success", "Struk WargaChat selesai dicetak! Klik 'Foto & Kirim Struk'!")
	end)
	return true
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

	-- Item 5: Printer wajib dinyalakan (Power Printer ON) sebelum cetak!
	local cState = getCounterPPOBState(plotIndex, cIdx)
	if not cState.printerPowerOn then
		EconomyService.sendToast(player, "warn", "Printernya masih mati! Tekan saklar daya di badan printer dulu.")
		pushPPOBStateSync(player, plotIndex, "PRINTER_OFF")
		return
	end
	EconomyService.markLearningMastered(player, "printer_power")

	local customer = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer or customer.state ~= "READY_TO_PRINT" then
		-- Jika tidak ada pelanggan meja siap cetak, cek apakah ada pesanan WargaChat status PAID yang siap cetak!
		if startPrintPhoneOrder(player, plotIndex, cIdx, nil) then
			return
		end
		if not customer then
			EconomyService.sendToast(player, "warn", "Tidak ada pelanggan aktif di loket.")
		else
			EconomyService.sendToast(player, "warn", "Struk belum siap dicetak.")
		end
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
		customerTxStates[customer.id] = nil
		local cState = getCounterPPOBState(plotIndex, cIdx)
		if cState.activeInquiry and cState.activeInquiry.customerId == customer.id then
			cState.activeInquiry = nil
			cState.inquiryIsWrongTarget = false
			cState.inquiryError = nil
		end
		CustomerService.completeCounterCustomer(plotIndex, cIdx, customer.id)
		TransactionService.syncPlayerState(player, plotIndex)
		pushPPOBStateSync(player, plotIndex, nil)
		fireFX(nil, "fraud_scammed", plotIndex, cIdx, {
			customerId = customer.id,
			penaltyCash = penaltyCash,
		})
		EconomyService.sendToast(
			player,
			"error",
			string.format(
				"Waduh, kena tipu orang minta kasbon! Kas berkurang %s, lain kali langsung tolak ya.",
				FormatUtil.formatRupiah(penaltyCash)
			)
		)
		return
	end

	local data = EconomyService.getPlayerData(player)
	local txMeta = customerTxStates[customer.id]
	local patienceRatio = if customer.patienceMax > 0 then (customer.patience / customer.patienceMax) else 1
	local surgeMult = WorldCycleService.getServiceCommissionMultiplier(customer.order.serviceId)
	local speedTipMult = if customer.timingBonusApplied then ((CustomersConfig :: any).SpeedBoostTipBonusMult or 1.25) else 1.0
	local exactTipMult = if rt.askedExactAccepted then 0.5 else 1.0
	local adminTipMult = 1.0
	if txMeta and txMeta.ppobPaid then
		if txMeta.adminComplained or txMeta.changeAnnoyed or txMeta.adminTier == "agak_mahal" or txMeta.adminTier == "kemahalan" then
			adminTipMult = 0.0
		elseif txMeta.adminTier == "murah" then
			adminTipMult = PPOBConfig.AdminReaction.MurahTipMult
		end
	end
	local effectiveTipMult = rt.archetypeTipMult * speedTipMult * exactTipMult * adminTipMult

	-- Kembalikan modal pokok+admin bank dari pelanggan ke kasSetor (dikurangi kerugian lebih kembalian bila ada!)
	if txMeta and txMeta.ppobPaid then
		local modalBack = txMeta.depositCost
		local overLoss = math.max(0, math.floor(txMeta.overpaidLoss or 0))
		if modalBack >= overLoss then
			EconomyService.addKasSetor(player, modalBack - overLoss)
		else
			EconomyService.deductFromLoketFunds(player, overLoss - modalBack)
		end
	end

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
		local baseCommission: number
		if txMeta and txMeta.ppobPaid then
			-- Untung bersih loket = loketAdmin - baseAdmin (pengali hanya pada margin komisi!)
			local rawMargin = math.max(0, txMeta.loketAdmin - txMeta.baseAdmin)
			if customer.order.isVIP then
				baseCommission = math.floor(rawMargin * (CustomersConfig.VIPCommissionMult or 3.0))
			else
				baseCommission = rawMargin
			end
		else
			baseCommission = customer.order.baseCommission
		end

		rewardCommission = math.floor(
			baseCommission * branchMult * rebirthMult * goldenMult * boostMult * passKomisiMult * eventCommMult * surgeMult
		)
		local clampedRatio = math.clamp(patienceRatio, 0, 1)
		local satisfactionFactor = 0.1 + (clampedRatio * 0.25) + (if customer.billCountMatched then 0.05 else 0)
		local vipAdjustedTipMult = if customer.order.isVIP
			then math.max(rt.archetypeTipMult, CustomersConfig.VIPTipMult or 2.5) * speedTipMult * exactTipMult * adminTipMult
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

	AnalyticsService.logOnboardingStep(player, 4, "CetakDanSerahkanStruk", {
		serviceId = customer.order.serviceId,
	})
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

	local hadMistake = txMeta ~= nil and txMeta.adaptiveFailRecorded == true
	if not hadMistake then
		local fastThresh = CustomersConfig.AdaptivePatience.FastSuccessPatienceRatio
		if patienceRatio >= fastThresh then
			EconomyService.recordAdaptiveOutcome(player, "fast_success")
		else
			EconomyService.recordAdaptiveOutcome(player, "normal_success")
		end
	end

	customerTxStates[customer.id] = nil
	local cState = getCounterPPOBState(plotIndex, cIdx)
	if cState.activeInquiry and cState.activeInquiry.customerId == customer.id then
		cState.activeInquiry = nil
		cState.inquiryIsWrongTarget = false
		cState.inquiryError = nil
	end

	CustomerService.completeCounterCustomer(plotIndex, cIdx, customer.id)
	TransactionService.syncPlayerState(player, plotIndex)
	pushPPOBStateSync(player, plotIndex, nil)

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

	local handoverToast = if rewardTip > 0
		then string.format(
			"Transaksi selesai! Masuk +%s (termasuk uang tip %s).",
			FormatUtil.formatRupiah(totalCashEarned),
			FormatUtil.formatRupiah(rewardTip)
		)
		else string.format("Transaksi selesai! Masuk +%s ke kas loket.", FormatUtil.formatRupiah(totalCashEarned))

	EconomyService.sendToast(player, "success", handoverToast)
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

-- =====================================================================
-- FASE 3: PORTAL NUSABAYAR PPOB (PC BOOT, CAPTCHA, INQUIRY, BAYAR, REKAP,
-- KOLEKTIF, CETAK ULANG, BIAYA ADMIN) & SETOR DEPOSIT BANK VS ATM ERROR
-- =====================================================================

local function cleanSafeText(raw: any, maxLen: number): string
	if typeof(raw) ~= "string" then
		return ""
	end
	if utf8.len(raw) == nil then
		return ""
	end
	local s = string.gsub(raw, "%c", "")
	s = string.match(s, "^%s*(.-)%s*$") or ""
	if #s > maxLen then
		s = string.sub(s, 1, maxLen)
		while #s > 0 and utf8.len(s) == nil do
			s = string.sub(s, 1, #s - 1)
		end
	end
	return s
end

local function pickDecoyCustomerName(excludeName: string?): string
	local pool = PPOBConfig.WrongIdpel.DecoyCustomerNames
	local exLow = string.lower(tostring(excludeName or ""))
	for _ = 1, 12 do
		local candidate = pool[rng:NextInteger(1, #pool)]
		if string.lower(candidate) ~= exLow then
			return candidate
		end
	end
	return "Bpk. Tatang Sutarman"
end

local function findMatchingPhoneOrder(player: Player, productId: string, cleanIdpel: string, requestedOrderId: string?): any?
	local phoneSvc = getPhoneOrderService()
	if phoneSvc and typeof(phoneSvc.findOrderForInquiry) == "function" then
		local ok, found = pcall(phoneSvc.findOrderForInquiry, player, productId, cleanIdpel)
		if ok and typeof(found) == "table" then
			if requestedOrderId == nil or requestedOrderId == "" or found.orderId == requestedOrderId then
				return found
			end
		end
	end
	if customPhoneBridge then
		if customPhoneBridge.findOrderForInquiry then
			local ok, found = pcall(customPhoneBridge.findOrderForInquiry, player, productId, cleanIdpel)
			if ok and typeof(found) == "table" then
				return found
			end
		elseif customPhoneBridge.getActiveOrder then
			local ok, found = pcall(customPhoneBridge.getActiveOrder, player, requestedOrderId)
			if ok and typeof(found) == "table" then
				local ordIdpel = string.gsub(tostring(found.idpel or ""), "%D", "")
				local ordProd = PPOBConfig.resolveProductId(found.productId or found.serviceId)
				local idMatch = (ordIdpel == cleanIdpel)
					or (productId == "bpjs" and IdpelFormat.isBpjsVaMatch(cleanIdpel, ordIdpel))
				if idMatch and ordProd == productId then
					return found
				end
			end
		end
	end
	return nil
end

local function hasAnyActivePhoneOrder(player: Player): boolean
	local phoneSvc = getPhoneOrderService()
	if phoneSvc then
		if typeof(phoneSvc.getSelectedOrder) == "function" then
			local ok, found = pcall(phoneSvc.getSelectedOrder, player)
			if ok and typeof(found) == "table" and (found.status == "PENDING" or found.status == "SELECTED" or found.status == nil) then
				return true
			end
		end
		if typeof(phoneSvc.getActiveOrder) == "function" then
			local ok, found = pcall(phoneSvc.getActiveOrder, player)
			if ok and found ~= nil then
				return true
			end
		end
	end
	if customPhoneBridge then
		if customPhoneBridge.getSelectedOrder then
			local ok, found = pcall(customPhoneBridge.getSelectedOrder, player)
			if ok and found ~= nil then
				return true
			end
		end
		if customPhoneBridge.getActiveOrder then
			local ok, found = pcall(customPhoneBridge.getActiveOrder, player, nil)
			if ok and found ~= nil then
				return true
			end
		end
	end
	return false
end

local function setATMModelAttributes(isError: boolean, errorCode: string?)
	local nightSvc = getNightSecurityService()
	if nightSvc and typeof(nightSvc.setATMErrorState) == "function" then
		pcall(
			nightSvc.setATMErrorState,
			isError,
			if isError then PPOBConfig.Deposit.AtmErrorCooldownSec else 0,
			errorCode or PPOBConfig.Deposit.AtmErrorCode
		)
	end
	local atmInst = Workspace:FindFirstChild("ATM_BankKampung", true)
	if atmInst then
		atmInst:SetAttribute("ATMStatus", if isError then "ERROR" else "READY")
		atmInst:SetAttribute("ATMErrorCode", if isError then (errorCode or PPOBConfig.Deposit.AtmErrorCode) else "")
	end
end

local function resolveBankOrATMDistance(player: Player, channel: string): (number, Vector3?)
	local character = player.Character
	if not character then
		return math.huge, nil
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return math.huge, nil
	end
	local hrpPos = hrp.Position
	if not isFiniteNumber(hrpPos.X) or not isFiniteNumber(hrpPos.Y) or not isFiniteNumber(hrpPos.Z) then
		return math.huge, nil
	end

	local bestDist = math.huge
	local bestPos: Vector3? = nil
	local function considerPos(pos: Vector3?)
		if pos then
			local d = (hrpPos - pos).Magnitude
			if d < bestDist then
				bestDist = d
				bestPos = pos
			end
		end
	end

	local mapFolder = Workspace:FindFirstChild("Map")
	local exFolder = mapFolder and mapFolder:FindFirstChild("ExchangePoints")
	local bankInst = exFolder and exFolder:FindFirstChild("pos_bank_lokal")

	if channel == "atm" then
		local nightSvc = getNightSecurityService()
		if nightSvc and typeof(nightSvc.getATMPosition) == "function" then
			local ok, pos = pcall(nightSvc.getATMPosition)
			if ok and typeof(pos) == "Vector3" then
				considerPos(pos)
			end
		end
		local atmInst = Workspace:FindFirstChild("ATM_BankKampung", true)
		if atmInst then
			if atmInst:IsA("Model") then
				considerPos(atmInst:GetPivot().Position)
			elseif atmInst:IsA("BasePart") then
				considerPos(atmInst.Position)
			end
		end
		if bestPos == nil then
			considerPos(PPOBConfig.Deposit.AtmFallbackPosition)
		end
		-- Izinkan juga bila pemain berdiri tepat di teras samping Bank Kampung yang sama
		if bankInst then
			if bankInst:IsA("Model") then
				considerPos(bankInst:GetPivot().Position)
			elseif bankInst:IsA("BasePart") then
				considerPos(bankInst.Position)
			end
		end
	else
		if bankInst then
			local promptPart = bankInst:FindFirstChild("PromptPart", true)
			if promptPart and promptPart:IsA("BasePart") then
				considerPos(promptPart.Position)
			end
			local npcAnchor = bankInst:FindFirstChild("NPCAnchor", true)
			if npcAnchor and npcAnchor:IsA("BasePart") then
				considerPos(npcAnchor.Position)
			end
			if bankInst:IsA("Model") then
				considerPos(bankInst:GetPivot().Position)
			elseif bankInst:IsA("BasePart") then
				considerPos(bankInst.Position)
			end
		end
		local envFolder = mapFolder and mapFolder:FindFirstChild("Environment")
		local hidupFolder = envFolder and envFolder:FindFirstChild("HidupkanBangunan")
		local interiorBank = hidupFolder and hidupFolder:FindFirstChild("Interior_BankKampung")
		if interiorBank then
			for _, nodeName in ipairs({ "MejaTeller_1", "TopTeller_1", "MejaTeller_2", "TopTeller_2" }) do
				local node = interiorBank:FindFirstChild(nodeName, true)
				if node and node:IsA("BasePart") then
					considerPos(node.Position)
				elseif node and node:IsA("Model") then
					considerPos(node:GetPivot().Position)
				end
			end
		end
		if bestPos == nil then
			considerPos(PPOBConfig.Deposit.TellerFallbackPosition)
		end
	end

	return bestDist, bestPos
end

local function handlePPOBAction(player: Player, arg1: any, arg2: any)
	if not checkRateLimit(player, "PPOBAction", 0.12) then
		return
	end
	local payload: { [string]: any }
	if typeof(arg1) == "table" then
		payload = arg1
	elseif typeof(arg1) == "string" then
		payload = if typeof(arg2) == "table"
			then table.clone(arg2)
			else {
				counterIndex = if typeof(arg2) == "number" then arg2 else nil,
			}
		payload.action = arg1
	else
		return
	end
	local rawAction = payload.action
	if typeof(rawAction) ~= "string" or rawAction == "" or #rawAction > 32 then
		return
	end
	local action = string.lower(rawAction)

	if action == "sync" then
		local pIdx = PlotService.getPlayerPlotIndex(player)
		pushPPOBStateSync(player, pIdx, nil)
		return
	end

	-- Atur Biaya Admin bisa dikirim tanpa counterIndex eksplisit; otomatis deteksi meja tempat pemain berdiri!
	if action == "set_admin_fee" and payload.counterIndex == nil then
		local pIdx = PlotService.getPlayerPlotIndex(player)
		if not pIdx then
			EconomyService.sendToast(player, "error", "Kamu belum memiliki loket.")
			return
		end
		local data = EconomyService.getPlayerData(player)
		if not data then
			return
		end
		local activeDesk: number? = nil
		for tryC = 1, 3 do
			if PlotService.isCounterUnlocked(data.upgrades, tryC) then
				local inZone = PlotService.isPlayerBehindOwnCounter(player, tryC)
				if inZone then
					local tryState = getCounterPPOBState(pIdx, tryC)
					if tryState.pcState == "DESKTOP" or tryState.pcState == "APP_MAIN" then
						activeDesk = tryC
						break
					end
				end
			end
		end
		if not activeDesk then
			EconomyService.sendToast(player, "warn", "Duduk di meja kasir dengan PC menyala untuk mengatur biaya admin!")
			pushPPOBStateSync(player, pIdx, "PC_OFF")
			return
		end
		local feeVal = payload.fee
		if feeVal == nil then
			feeVal = payload.loketAdmin
		end
		if feeVal == nil then
			feeVal = payload.adminFee
		end
		local okSet, msgSet = EconomyService.setProductAdminFee(player, payload.productId, feeVal)
		if not okSet then
			EconomyService.sendToast(player, "error", msgSet or "Gagal mengatur biaya admin.")
			return
		end
		TransactionService.syncPlayerState(player, pIdx)
		pushPPOBStateSync(player, pIdx, nil)
		EconomyService.sendToast(player, "success", msgSet or "Biaya admin diperbarui.")
		return
	end

	local rawCounter = if payload.counterIndex ~= nil then payload.counterIndex else 1
	local plotIndex, cIdx, err = validateOwnerAndCounter(player, rawCounter, true)
	if not plotIndex or not cIdx then
		if err then
			EconomyService.sendToast(player, "error", err)
		end
		return
	end

	local cState = getCounterPPOBState(plotIndex, cIdx)

	-- 1. Tombol Power PC (OFF -> BOOTING sesuai pc_level -> DESKTOP, atau matikan bila turnOff == true)
	if action == "power_pc" then
		if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
			EconomyService.sendToast(player, "warn", "Listrik loket sedang jeglek! Naikkan saklar MCB di dinding dulu!")
			pushPPOBStateSync(player, plotIndex, "MCB_JEGLEK")
			return
		end
		if payload.turnOff == true or (payload.toggle == true and cState.pcState ~= "OFF" and cState.pcState ~= "BOOTING") then
			cState.pcState = "OFF"
			cState.bootToken += 1
			cState.bootEndAt = nil
			cState.bootDurationSec = nil
			cState.captchaCode = nil
			cState.captchaMatrices = nil
			cState.activeInquiry = nil
			cState.inquiryIsWrongTarget = false
			cState.inquiryError = nil
			fireFX(player, "pc_power_off", plotIndex, cIdx, {})
			pushPPOBStateSync(player, plotIndex, nil)
			return
		end
		if cState.pcState ~= "OFF" then
			pushPPOBStateSync(player, plotIndex, nil)
			return
		end

		local data = EconomyService.getPlayerData(player)
		local pcLevel = if data then (tonumber((data.upgrades :: any).pc_level) or 1) else 1
		local bootSpec = PPOBConfig.getBootSpec(pcLevel)
		local bootSec = bootSpec.durationSec
		if RunService:IsStudio() and testForceOverrides[player] and isFiniteNumber(testForceOverrides[player].bootDurationSec) then
			bootSec = math.max(0.05, testForceOverrides[player].bootDurationSec)
		end

		cState.pcState = "BOOTING"
		cState.bootToken += 1
		local myToken = cState.bootToken
		cState.bootDurationSec = bootSec
		cState.bootEndAt = os.clock() + bootSec
		cState.inquiryError = nil
		EconomyService.markLearningMastered(player, "pc_power")

		fireFX(player, "pc_boot_start", plotIndex, cIdx, {
			duration = bootSec,
			pcLevel = pcLevel,
			specLabel = bootSpec.specLabel,
		})
		pushPPOBStateSync(player, plotIndex, nil)

		task.delay(bootSec, function()
			if not player.Parent or cState.bootToken ~= myToken or cState.pcState ~= "BOOTING" then
				return
			end
			if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
				cState.pcState = "OFF"
				cState.bootEndAt = nil
				pushPPOBStateSync(player, plotIndex, "MCB_JEGLEK")
				return
			end
			cState.pcState = "DESKTOP"
			cState.bootEndAt = nil
			fireFX(player, "pc_boot_done", plotIndex, cIdx, {
				pcLevel = pcLevel,
				specLabel = bootSpec.specLabel,
			})
			pushPPOBStateSync(player, plotIndex, nil)
		end)
		return
	end

	-- 2. Buka ikon NusaBayar PPOB di Desktop -> APP_LOGIN + terbitkan Captcha Pixel
	if action == "open_app" then
		if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
			EconomyService.sendToast(player, "warn", "Listrik MCB sedang jeglek!")
			pushPPOBStateSync(player, plotIndex, "MCB_JEGLEK")
			return
		end
		if cState.pcState == "OFF" or cState.pcState == "BOOTING" then
			EconomyService.sendToast(player, "warn", "Nyalakan komputer dulu sampai layar utamanya siap ya.")
			pushPPOBStateSync(player, plotIndex, "PC_OFF")
			return
		end
		if cState.pcState == "DESKTOP" then
			cState.pcState = "APP_LOGIN"
			generateCaptchaForCounter(player, cState)
		elseif cState.pcState == "APP_LOGIN" and cState.captchaCode == nil then
			generateCaptchaForCounter(player, cState)
		end
		pushPPOBStateSync(player, plotIndex, nil)
		return
	end

	-- 3. Refresh / minta Captcha angka pixel baru (4 digit segar, 5 digit saat ngantuk)
	if action == "request_captcha" then
		if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
			pushPPOBStateSync(player, plotIndex, "MCB_JEGLEK")
			return
		end
		if cState.pcState == "DESKTOP" then
			cState.pcState = "APP_LOGIN"
		end
		if cState.pcState ~= "APP_LOGIN" then
			pushPPOBStateSync(player, plotIndex, nil)
			return
		end
		generateCaptchaForCounter(player, cState)
		pushPPOBStateSync(player, plotIndex, nil)
		return
	end

	-- 4. Verifikasi Login NusaBayar PPOB dengan Captcha server-authoritative
	if action == "verify_login" then
		if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
			EconomyService.sendToast(player, "warn", "Listrik MCB sedang jeglek!")
			pushPPOBStateSync(player, plotIndex, "MCB_JEGLEK")
			return
		end
		if cState.pcState == "APP_MAIN" then
			pushPPOBStateSync(player, plotIndex, nil)
			return
		end
		if cState.pcState ~= "APP_LOGIN" or not cState.captchaCode then
			EconomyService.sendToast(player, "warn", "Buka halaman login NusaBayar dulu.")
			pushPPOBStateSync(player, plotIndex, "NOT_AT_LOGIN")
			return
		end
		local rawInput = payload.captchaInput
		if rawInput == nil then
			rawInput = payload.captcha
		end
		if rawInput == nil then
			rawInput = payload.code
		end
		if typeof(rawInput) ~= "string" or #rawInput > 16 then
			EconomyService.sendToast(player, "error", "Kode verifikasi salah.")
			pushPPOBStateSync(player, plotIndex, "CAPTCHA_WRONG")
			return
		end
		local now = os.clock()
		if cState.captchaCreatedAt and (now - cState.captchaCreatedAt) > PPOBConfig.Captcha.ExpirySec then
			generateCaptchaForCounter(player, cState)
			EconomyService.sendToast(player, "warn", "Kode keamanan sudah berganti, silakan ketik angka yang baru.")
			pushPPOBStateSync(player, plotIndex, "CAPTCHA_EXPIRED")
			return
		end
		local cleanEntered = string.gsub(rawInput, "%D", "")
		if cleanEntered ~= cState.captchaCode then
			EconomyService.sendToast(player, "error", "Angka keamanan belum tepat! Ketik ulang atau muat angka baru.")
			pushPPOBStateSync(player, plotIndex, "CAPTCHA_WRONG")
			return
		end

		cState.pcState = "APP_MAIN"
		cState.captchaCode = nil
		cState.captchaChallengeId = nil
		cState.captchaMatrices = nil
		EconomyService.markLearningMastered(player, "app_login")
		fireFX(player, "ppob_login_ok", plotIndex, cIdx, {})
		EconomyService.sendToast(player, "success", "Berhasil masuk portal NusaBayar! Siap melayani warga.")
		pushPPOBStateSync(player, plotIndex, nil)
		return
	end

	-- 5. Saklar Power Printer (ON/OFF) — Item 5
	if action == "toggle_printer" then
		if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
			EconomyService.sendToast(player, "warn", "Listrik MCB sedang jeglek! Naikkan saklar MCB dulu.")
			pushPPOBStateSync(player, plotIndex, "MCB_JEGLEK")
			return
		end
		local nextOn = if typeof(payload.state) == "boolean" then payload.state else (not cState.printerPowerOn)
		cState.printerPowerOn = nextOn
		PlotService.setPrinterVisualState(plotIndex, cIdx, if nextOn then "ok" else "off")
		fireFX(player, "printer_power_changed", plotIndex, cIdx, {
			printerPowerOn = nextOn,
		})
		pushPPOBStateSync(player, plotIndex, nil)
		return
	end

	-- 6. Atur Biaya Admin per Produk (wajib PC menyala di Desktop / APP_MAIN) — Item 8
	if action == "set_admin_fee" then
		if cState.pcState ~= "DESKTOP" and cState.pcState ~= "APP_MAIN" then
			EconomyService.sendToast(player, "warn", "Nyalakan PC loket dulu untuk mengatur biaya admin!")
			pushPPOBStateSync(player, plotIndex, "PC_OFF")
			return
		end
		local feeVal = payload.fee
		if feeVal == nil then
			feeVal = payload.loketAdmin
		end
		if feeVal == nil then
			feeVal = payload.adminFee
		end
		local okSet, msgSet = EconomyService.setProductAdminFee(player, payload.productId, feeVal)
		if not okSet then
			EconomyService.sendToast(player, "error", msgSet or "Gagal mengatur biaya admin.")
			return
		end
		TransactionService.syncPlayerState(player, plotIndex)
		pushPPOBStateSync(player, plotIndex, nil)
		EconomyService.sendToast(player, "success", msgSet or "Biaya admin diperbarui.")
		return
	end

	-- 7. Reset Inquiry (Rp0 kerugian bila pemain jeli melihat nama berbeda!)
	if action == "reset_inquiry" then
		if cState.activeInquiry and cState.activeInquiry.status == "PROCESSING" then
			EconomyService.sendToast(player, "warn", "Pembayaran sedang diproses, tunggu sebentar ya.")
			pushPPOBStateSync(player, plotIndex, "PAY_PROCESSING")
			return
		end
		cState.activeInquiry = nil
		cState.inquiryIsWrongTarget = false
		cState.inquiryError = nil
		pushPPOBStateSync(player, plotIndex, nil)
		return
	end

	-- 7b. Konfirmasi / Tanya Ulang Tulisan & Ucapan Pelanggan di Meja (tanpa penalti, tidak wajib PC login!)
	if action == "ask_customer_clarify" then
		if not checkRateLimit(player, "AskClarify", 0.40) then
			return
		end
		local customer = CustomerService.getCounterCustomer(plotIndex, cIdx)
		if not customer or customer.state ~= "WAITING_INPUT" then
			return
		end
		local okClarify, clarifyInfo = CustomerService.clarifyCounterCustomerIdpel(plotIndex, cIdx)
		if not okClarify or not clarifyInfo then
			return
		end
		EconomyService.markLearningMastered(player, "ambiguous_ask")
		fireFX(player, "customer_clarify_idpel", plotIndex, cIdx, {
			customerId = clarifyInfo.customerId,
			clarifyLine = clarifyInfo.clarifyLine,
			cleanIdpel = clarifyInfo.cleanIdpel,
			mediaType = clarifyInfo.mediaType,
		})
		TransactionService.syncPlayerState(player, plotIndex)
		return
	end

	-- Semua aksi portal di bawah ini wajib PC login (`APP_MAIN`) & bebas MCB/PC_STALLED!
	if cState.pcState ~= "APP_MAIN" then
		EconomyService.sendToast(player, "warn", "Nyalakan komputer dan masuk ke portal NusaBayar dulu ya.")
		pushPPOBStateSync(player, plotIndex, "PC_NOT_LOGGED_IN")
		return
	end
	local pcBlock = DisruptionService.getBlockingReason(plotIndex, cIdx, "pc")
	if pcBlock then
		EconomyService.sendToast(player, "error", pcBlock)
		TransactionService.syncPlayerState(player, plotIndex)
		pushPPOBStateSync(player, plotIndex, "PC_BLOCKED")
		return
	end

	-- 8. Inquiry Manual (0 auto-copy!) + Deteksi Salah Ketik IDPEL (~45% NotFound / ~55% WrongTarget) — Item 4 & 11
	if action == "inquiry" then
		if cState.activeInquiry and cState.activeInquiry.status == "PROCESSING" then
			EconomyService.sendToast(player, "warn", "Pembayaran sebelumnya sedang diproses, tunggu selesai dulu ya.")
			pushPPOBStateSync(player, plotIndex, "PAY_PROCESSING")
			return
		end
		if payload.usedQuickCopy == true then
			EconomyService.sendToast(player, "error", "Nomor pelanggan perlu diketik langsung sesuai berkas warga.")
			return
		end
		local prod = PPOBConfig.getProduct(payload.productId)
		if not prod then
			EconomyService.sendToast(player, "error", "Pilih jenis layanan pembayaran dulu dari daftar!")
			return
		end
		if typeof(payload.idpel) ~= "string" or #payload.idpel > 32 then
			EconomyService.sendToast(player, "error", "Format nomor pelanggan atau rekening tidak valid.")
			return
		end
		local cleanIdpel = string.gsub(payload.idpel, "%D", "")
		local customer, rt = CustomerService.getCounterCustomer(plotIndex, cIdx)
		local counterWaiting = customer ~= nil and rt ~= nil and customer.state == "WAITING_INPUT"

		local fmtOk, fmtCode, fmtCashierMsg, fmtCustLine = IdpelFormat.validateInput(prod.id, payload.idpel)
		if not fmtOk then
			cState.activeInquiry = nil
			cState.inquiryIsWrongTarget = false
			cState.inquiryError = {
				code = fmtCode or "FORMAT_INVALID",
				message = fmtCashierMsg or "Format nomor pelanggan belum sesuai. Periksa lagi catatan warga ya.",
			}
			EconomyService.sendToast(player, "warn", cState.inquiryError.message)
			if counterWaiting and customer and typeof(fmtCustLine) == "string" and fmtCustLine ~= "" then
				CustomerService.emitCustomerReaction(plotIndex, customer.id, "clarify_idpel", fmtCustLine)
			end
			pushPPOBStateSync(player, plotIndex, fmtCode or "FORMAT_INVALID")
			return
		end

		cState.inquiryError = nil

		-- Validasi form Transfer Bank bila produk adalah transfer_bank
		local transferDetails: Types.PPOBTransferDetails? = nil
		local transferAmountInput: number? = nil
		if prod.requiresTransferForm then
			local rawBank = payload.transferBankId or payload.bankId or "BKH"
			local bank = PPOBConfig.getBankById(rawBank)
			if not bank then
				EconomyService.sendToast(player, "error", "Pilih bank tujuan yang tersedia (BKH, BNU, BWS, atau BSM).")
				return
			end
			local city = cleanSafeText(payload.transferCity or payload.city or "Surabaya", 40)
			if city == "" then
				city = "Surabaya"
			end
			local berita = cleanSafeText(payload.transferBerita or payload.berita or "Transfer Loket", PPOBConfig.TransferBeritaMaxLen)
			local rawAmt = payload.transferAmount
			if rawAmt == nil then
				rawAmt = payload.amount
			end
			if rawAmt ~= nil then
				if not isFiniteWholeNumber(rawAmt) or (rawAmt :: number) < 10000 or (rawAmt :: number) > 50_000_000 then
					EconomyService.sendToast(player, "error", "Nominal transfer minimal Rp10.000 sampai Rp50.000.000.")
					return
				end
				transferAmountInput = rawAmt :: number
			end
			transferDetails = {
				bankId = bank.id,
				bankName = bank.name,
				city = city,
				berita = berita,
				recipientName = "",
			}
		end

		local reqSource = if typeof(payload.source) == "string" then string.lower(payload.source) else "auto"
		local reqPhoneOrderId = if typeof(payload.phoneOrderId) == "string" and #payload.phoneOrderId <= 64
			then payload.phoneOrderId
			else nil

		-- Cek kecocokan terhadap pelanggan meja aktif (kecuali eksplisit source == "phone")
		local matchedCounter = false
		if reqSource ~= "phone" and counterWaiting and customer then
			local targetIdpel = string.gsub(customer.order.idpel, "%D", "")
			local targetProdId = (rt and rt.ppobMeta and PPOBConfig.resolveProductId(rt.ppobMeta.productId))
				or PPOBConfig.resolveProductId(customer.order.serviceId)
				or "pln_prepaid"
			local idMatches = (cleanIdpel == targetIdpel)
				or (prod.id == "bpjs" and IdpelFormat.isBpjsVaMatch(cleanIdpel, targetIdpel))
			if idMatches and prod.id == targetProdId then
				matchedCounter = true
			end
		end

		-- Cek kecocokan terhadap pesanan WargaChat aktif
		local matchedPhone: any? = nil
		if not matchedCounter and reqSource ~= "counter" then
			matchedPhone = findMatchingPhoneOrder(player, prod.id, cleanIdpel, reqPhoneOrderId)
		end

		local loketAdmin, baseAdmin, tierEval = EconomyService.getProductAdminFee(player, prod.id)
		local overrides = if RunService:IsStudio() then testForceOverrides[player] else nil

		if matchedCounter and customer and rt then
			local nominalPokok = math.max(1000, math.floor(customer.order.unitAmount * math.max(1, customer.order.billCount)))
			if prod.requiresTransferForm and transferAmountInput ~= nil and transferAmountInput ~= nominalPokok then
				cState.activeInquiry = nil
				cState.inquiryIsWrongTarget = false
				cState.inquiryError = {
					code = "AMOUNT_MISMATCH",
					message = string.format(
						"Nominal transfer tidak sesuai catatan pelanggan (%s)!",
						FormatUtil.formatRupiah(nominalPokok)
					),
				}
				EconomyService.sendToast(player, "warn", cState.inquiryError.message)
				pushPPOBStateSync(player, plotIndex, "AMOUNT_MISMATCH")
				return
			end

			-- Item 8: Evaluasi reaksi biaya admin mahal (protes / kabur batal transaksi -1 Rep) sekali per pelanggan!
			local txMeta = getOrCreateCustomerTx(customer.id)
			if not txMeta.adminComplainRolled then
				txMeta.adminComplainRolled = true
				local custSvcAny: any = CustomerService
				if overrides and typeof(overrides.adminReaction) == "string" then
					if overrides.adminReaction == "walkout" and tierEval.tier == "kemahalan" then
						customerTxStates[customer.id] = nil
						if typeof(custSvcAny.walkoutCounterCustomer) == "function" then
							custSvcAny.walkoutCounterCustomer(plotIndex, cIdx, PPOBConfig.AdminReaction.WalkoutLines[1], true)
						else
							EconomyService.applyReputationDelta(player, -1)
							CustomerService.rejectCounterCustomer(plotIndex, cIdx, customer.id, false)
						end
						cState.activeInquiry = nil
						cState.inquiryIsWrongTarget = false
						cState.inquiryError = { code = "ADMIN_TOO_HIGH", message = "Pelanggan batal dan memilih pindah ke loket lain karena biaya admin terlalu mahal." }
						EconomyService.recordAdaptiveOutcome(player, "failure")
						TransactionService.syncPlayerState(player, plotIndex)
						pushPPOBStateSync(player, plotIndex, "ADMIN_TOO_HIGH")
						EconomyService.sendToast(player, "warn", cState.inquiryError.message)
						return
					elseif overrides.adminReaction == "protest" then
						txMeta.adminComplained = true
						if typeof(custSvcAny.emitCustomerReaction) == "function" then
							custSvcAny.emitCustomerReaction(plotIndex, customer.id, "admin_complain", PPOBConfig.AdminReaction.ComplainLines[1])
						end
					end
				elseif typeof(custSvcAny.evaluateAdminFeeReaction) == "function" then
					local adminRes = custSvcAny.evaluateAdminFeeReaction(plotIndex, cIdx, tierEval.tier, loketAdmin, baseAdmin, true)
					if adminRes and adminRes.walkedOut then
						customerTxStates[customer.id] = nil
						cState.activeInquiry = nil
						cState.inquiryIsWrongTarget = false
						cState.inquiryError = {
							code = "ADMIN_TOO_HIGH",
							message = adminRes.message or "Pelanggan batal dan memilih pindah ke loket lain karena biaya admin terlalu mahal.",
						}
						EconomyService.recordAdaptiveOutcome(player, "failure")
						TransactionService.syncPlayerState(player, plotIndex)
						pushPPOBStateSync(player, plotIndex, "ADMIN_TOO_HIGH")
						EconomyService.sendToast(player, "warn", "Pelanggan tidak jadi bayar karena merasa biaya admin terlalu tinggi.")
						return
					elseif adminRes and adminRes.outcome == "protest" then
						txMeta.adminComplained = true
						EconomyService.sendToast(player, "warn", customer.displayName .. " mengeluh biaya admin di sini agak mahal.")
					end
				end
			end

			if transferDetails then
				transferDetails.recipientName = customer.displayName
			end

			inquirySeq += 1
			local desc = if transferDetails
				then string.format(
					"%s | %s | Berita: %s | Pokok %s + Admin %s",
					transferDetails.bankName,
					transferDetails.city,
					transferDetails.berita,
					FormatUtil.formatRupiah(nominalPokok),
					FormatUtil.formatRupiah(loketAdmin)
				)
				else string.format(
					"%d %s | Pokok %s | Admin Loket %s (Pusat %s)",
					math.max(1, customer.order.billCount),
					prod.unitLabel,
					FormatUtil.formatRupiah(nominalPokok),
					FormatUtil.formatRupiah(loketAdmin),
					FormatUtil.formatRupiah(baseAdmin)
				)

			cState.activeInquiry = {
				inquiryId = string.format("inq_%d_%d", plotIndex, inquirySeq),
				source = "counter",
				counterIndex = cIdx,
				customerId = customer.id,
				phoneOrderId = nil,
				productId = prod.id,
				productName = prod.displayName,
				idpel = cleanIdpel,
				customerName = customer.displayName,
				description = desc,
				billCount = math.max(1, customer.order.billCount),
				nominalPokok = nominalPokok,
				baseAdmin = baseAdmin,
				loketAdmin = loketAdmin,
				totalTagihan = nominalPokok + loketAdmin,
				depositCost = nominalPokok + baseAdmin,
				status = "INQUIRY_READY",
				adminTier = tierEval.tier,
				transferDetails = transferDetails,
				createdAt = os.clock(),
			}
			cState.inquiryIsWrongTarget = false
			EconomyService.markLearningMastered(player, "read_media")
			AnalyticsService.logOnboardingStep(player, 3, "InputIdpelPertama", {
				serviceId = prod.id,
			})
			pushPPOBStateSync(player, plotIndex, nil)
			return
		end

		if matchedPhone then
			local nominalPokok = math.max(1000, math.floor(tonumber(matchedPhone.nominalPokok) or 20000))
			local senderName = tostring(matchedPhone.senderName or matchedPhone.customerName or "Warga Chat")
			if transferDetails then
				transferDetails.recipientName = senderName
				if typeof(matchedPhone.transferBank) == "string" and matchedPhone.transferBank ~= "" then
					transferDetails.bankName = matchedPhone.transferBank
				end
				if typeof(matchedPhone.transferCity) == "string" and matchedPhone.transferCity ~= "" then
					transferDetails.city = matchedPhone.transferCity
				end
				if typeof(matchedPhone.transferNote) == "string" and matchedPhone.transferNote ~= "" then
					transferDetails.berita = string.sub(matchedPhone.transferNote, 1, PPOBConfig.TransferBeritaMaxLen)
				end
			end

			inquirySeq += 1
			cState.activeInquiry = {
				inquiryId = string.format("inq_%d_%d", plotIndex, inquirySeq),
				source = "phone",
				counterIndex = cIdx,
				customerId = nil,
				phoneOrderId = tostring(matchedPhone.orderId),
				productId = prod.id,
				productName = prod.displayName,
				idpel = cleanIdpel,
				customerName = senderName,
				description = string.format(
					"Order WargaChat | Pokok %s | Admin Loket %s (Pusat %s)",
					FormatUtil.formatRupiah(nominalPokok),
					FormatUtil.formatRupiah(loketAdmin),
					FormatUtil.formatRupiah(baseAdmin)
				),
				billCount = 1,
				nominalPokok = nominalPokok,
				baseAdmin = baseAdmin,
				loketAdmin = loketAdmin,
				totalTagihan = nominalPokok + loketAdmin,
				depositCost = nominalPokok + baseAdmin,
				status = "INQUIRY_READY",
				adminTier = tierEval.tier,
				transferDetails = transferDetails,
				createdAt = os.clock(),
			}
			cState.inquiryIsWrongTarget = false
			EconomyService.markLearningMastered(player, "read_media")
			AnalyticsService.logOnboardingStep(player, 3, "InputIdpelPertama", {
				serviceId = prod.id,
			})
			pushPPOBStateSync(player, plotIndex, nil)
			return
		end

		-- Item 11: IDPEL salah ketik / salah pilih produk!
		local hasActiveOrder = counterWaiting or hasAnyActivePhoneOrder(player)
		if not hasActiveOrder then
			cState.activeInquiry = nil
			cState.inquiryIsWrongTarget = false
			cState.inquiryError = {
				code = "ERROR_NOT_FOUND",
				message = "Nomor pelanggan tidak ditemukan di pusat data.",
			}
			EconomyService.sendToast(player, "error", cState.inquiryError.message)
			pushPPOBStateSync(player, plotIndex, "ERROR_NOT_FOUND")
			return
		end

		if counterWaiting and customer and rt and rt.ppobMeta and typeof(rt.ppobMeta.ambiguousIndex) == "number" and rt.ppobMeta.clarified ~= true then
			local targetIdpel = string.gsub(customer.order.idpel, "%D", "")
			local targetProdId = (rt.ppobMeta and PPOBConfig.resolveProductId(rt.ppobMeta.productId))
				or PPOBConfig.resolveProductId(customer.order.serviceId)
				or "pln_prepaid"
			local ambIdx = math.floor(rt.ppobMeta.ambiguousIndex)
			local pairCh = tostring(rt.ppobMeta.ambiguousPair or "")
			if prod.id == targetProdId and ambIdx >= 1 and ambIdx <= #targetIdpel and #pairCh == 1 then
				local swappedIdpel = string.sub(targetIdpel, 1, ambIdx - 1) .. pairCh .. string.sub(targetIdpel, ambIdx + 1)
				if cleanIdpel == swappedIdpel then
					local realCh = string.sub(targetIdpel, ambIdx, ambIdx)
					cState.activeInquiry = nil
					cState.inquiryIsWrongTarget = false
					cState.inquiryError = {
						code = "ERROR_AMBIGUOUS_DIGIT",
						message = string.format(
							"Angka ke-%d di kertas coretan samar (mirip %s atau %s). Klik 'Lihat Berkas' lalu 'Tanya Pelanggan'!",
							ambIdx,
							realCh,
							pairCh
						),
					}
					EconomyService.sendToast(
						player,
						"warn",
						"Angka coretan di kertas agak samar! Klik 'Lihat Berkas' lalu 'Tanya Pelanggan' dulu ya."
					)
					pushPPOBStateSync(player, plotIndex, "ERROR_AMBIGUOUS_DIGIT")
					return
				end
			end
		end

		local wrongRoll = if overrides and isFiniteNumber(overrides.wrongIdpelRoll)
			then overrides.wrongIdpelRoll
			else rng:NextNumber()

		if wrongRoll < PPOBConfig.WrongIdpel.NotFoundChance then
			-- ~45%: Nomor tidak terdaftar (0 kerugian!)
			cState.activeInquiry = nil
			cState.inquiryIsWrongTarget = false
			cState.inquiryError = {
				code = "ERROR_NOT_FOUND",
				message = string.format("Nomor pelanggan %s tidak terdaftar pada layanan %s.", cleanIdpel, prod.shortLabel),
			}
			EconomyService.sendToast(player, "error", "Nomor pelanggan tidak terdaftar pada layanan tersebut. Periksa kembali angkanya.")
			pushPPOBStateSync(player, plotIndex, "ERROR_NOT_FOUND")
			return
		else
			-- ~55%: WRONG_TARGET — memunculkan tagihan warga lain (Nama Pelanggan jelas berbeda!)
			local activeName = if customer then customer.displayName else ""
			local decoyName = pickDecoyCustomerName(activeName)
			local decoys = prod.decoyAmounts
			local decoyNominal = decoys[rng:NextInteger(1, #decoys)] or 50000
			if transferDetails then
				transferDetails.recipientName = decoyName
			end

			inquirySeq += 1
			cState.activeInquiry = {
				inquiryId = string.format("inq_%d_%d", plotIndex, inquirySeq),
				source = if reqSource == "phone" or (not counterWaiting) then "phone" else "counter",
				counterIndex = cIdx,
				customerId = if counterWaiting and customer then customer.id else nil,
				phoneOrderId = reqPhoneOrderId,
				productId = prod.id,
				productName = prod.displayName,
				idpel = cleanIdpel,
				customerName = decoyName,
				description = string.format(
					"1 %s | Pokok %s | Admin Loket %s (Pusat %s)",
					prod.unitLabel,
					FormatUtil.formatRupiah(decoyNominal),
					FormatUtil.formatRupiah(loketAdmin),
					FormatUtil.formatRupiah(baseAdmin)
				),
				billCount = 1,
				nominalPokok = decoyNominal,
				baseAdmin = baseAdmin,
				loketAdmin = loketAdmin,
				totalTagihan = decoyNominal + loketAdmin,
				depositCost = decoyNominal + baseAdmin,
				status = "INQUIRY_READY",
				adminTier = tierEval.tier,
				transferDetails = transferDetails,
				createdAt = os.clock(),
			}
			-- Flag server-private: TIDAK dikirim ke UI sebelum BAYAR! Pemain teliti membaca Nama Pelanggan & klik RESET.
			cState.inquiryIsWrongTarget = true
			pushPPOBStateSync(player, plotIndex, nil)
			return
		end
	end

	-- 9. Inquiry Kolektif Warga/RT (tab KOLEKTIF seperti video 04:11–05:06, maks 1x/hari/grup)
	if action == "kolektif_inquiry" then
		if cState.activeInquiry and cState.activeInquiry.status == "PROCESSING" then
			EconomyService.sendToast(player, "warn", "Pembayaran sebelumnya sedang diproses, tunggu selesai dulu ya.")
			pushPPOBStateSync(player, plotIndex, "PAY_PROCESSING")
			return
		end
		local group = PPOBConfig.getKolektifGroup(payload.groupId)
		if not group then
			EconomyService.sendToast(player, "error", "Kelompok kolektif RT tidak ditemukan.")
			return
		end
		local dayIdx = getCurrentWorldDayIndex()
		local settledMap = settledKolektifByPlayer[player]
		if settledMap and settledMap[group.id] == dayIdx then
			EconomyService.sendToast(player, "info", group.name .. " sudah dilunasi hari ini! Tunggu besok pagi.")
			pushPPOBStateSync(player, plotIndex, "KOLEKTIF_ALREADY_SETTLED")
			return
		end

		local loketAdminPerItem, baseAdminPerItem, tierEval = EconomyService.getProductAdminFee(player, "kolektif")
		local rows: { Types.PPOBKolektifRow } = {}
		local sumPokok = 0
		local sumBaseAdmin = 0
		local sumLoketAdmin = 0
		for i, mem in ipairs(group.items) do
			local rowTotal = mem.nominalPokok + loketAdminPerItem
			table.insert(rows, {
				no = i,
				idpel = mem.idpel,
				customerName = mem.customerName,
				productId = mem.productId,
				period = mem.period,
				nominalPokok = mem.nominalPokok,
				baseAdmin = baseAdminPerItem,
				loketAdmin = loketAdminPerItem,
				total = rowTotal,
			})
			sumPokok += mem.nominalPokok
			sumBaseAdmin += baseAdminPerItem
			sumLoketAdmin += loketAdminPerItem
		end

		inquirySeq += 1
		local inqData: Types.PPOBInquiryData = {
			inquiryId = string.format("kol_%d_%d", plotIndex, inquirySeq),
			source = "kolektif",
			counterIndex = cIdx,
			customerId = nil,
			phoneOrderId = nil,
			productId = "kolektif",
			productName = group.name,
			idpel = group.rtLabel,
			customerName = group.collectorName,
			description = string.format(
				"%d Tagihan Kolektif | Pokok %s | Admin %s",
				#rows,
				FormatUtil.formatRupiah(sumPokok),
				FormatUtil.formatRupiah(sumLoketAdmin)
			),
			billCount = #rows,
			nominalPokok = sumPokok,
			baseAdmin = sumBaseAdmin,
			loketAdmin = sumLoketAdmin,
			totalTagihan = sumPokok + sumLoketAdmin,
			depositCost = sumPokok + sumBaseAdmin,
			status = "INQUIRY_READY",
			adminTier = tierEval.tier,
			kolektifItems = rows,
			kolektifGroupId = group.id,
			kolektifGroupName = group.name,
			createdAt = os.clock(),
		}
		cState.activeInquiry = inqData
		cState.inquiryIsWrongTarget = false
		cState.inquiryError = nil
		cState.lastKolektifRecap = {
			groupId = group.id,
			groupName = group.name,
			collectorName = group.collectorName,
			rtLabel = group.rtLabel,
			paid = false,
			items = rows,
			totalPokok = sumPokok,
			totalAdmin = sumLoketAdmin,
			grandTotal = sumPokok + sumLoketAdmin,
		}
		pushPPOBStateSync(player, plotIndex, nil)
		return
	end

	-- 10. Konfirmasi & BAYAR (potong depositBalance, proses progress bar -> SUKSES, atau rugi non-refundable bila WRONG_TARGET!)
	if action == "pay" then
		local inq = cState.activeInquiry
		if not inq or inq.status ~= "INQUIRY_READY" then
			EconomyService.sendToast(player, "warn", "Cek tagihan pelanggan dulu sebelum menekan tombol Bayar.")
			return
		end
		if payload.inquiryId ~= nil and payload.inquiryId ~= inq.inquiryId then
			EconomyService.sendToast(player, "warn", "Data tagihan berubah, silakan cek ulang.")
			return
		end
		if inq.source == "kolektif" and inq.kolektifGroupId then
			local dayIdx = getCurrentWorldDayIndex()
			local settledMap = settledKolektifByPlayer[player]
			if settledMap and settledMap[inq.kolektifGroupId] == dayIdx then
				cState.activeInquiry = nil
				cState.inquiryIsWrongTarget = false
				EconomyService.sendToast(
					player,
					"info",
					(inq.kolektifGroupName or "Kolektif RT") .. " sudah dilunasi hari ini! Tunggu besok pagi."
				)
				pushPPOBStateSync(player, plotIndex, "KOLEKTIF_ALREADY_SETTLED")
				return
			end
			for tryC = 1, 3 do
				if tryC ~= cIdx then
					local otherState = getCounterPPOBState(plotIndex, tryC)
					if
						otherState.activeInquiry
						and otherState.activeInquiry.status == "PROCESSING"
						and otherState.activeInquiry.source == "kolektif"
						and otherState.activeInquiry.kolektifGroupId == inq.kolektifGroupId
					then
						EconomyService.sendToast(player, "warn", "Pelunasan kolektif grup ini sedang diproses di meja lain.")
						pushPPOBStateSync(player, plotIndex, "KOLEKTIF_PROCESSING")
						return
					end
				end
			end
		end

		-- Pengampunan cerita untuk kesalahan PERTAMA menekan BAYAR pada WRONG_TARGET (Rp0 potong deposit!)
		local overridesPay = if RunService:IsStudio() then testForceOverrides[player] else nil
		local forgivePayAllowed = not (overridesPay and overridesPay.disableForgiveness == true)
		if cState.inquiryIsWrongTarget and forgivePayAllowed and not EconomyService.isLearningForgivenUsed(player, "wrongIdpel") then
			EconomyService.consumeLearningForgiveness(player, "wrongIdpel")
			local wrongName = inq.customerName
			cState.activeInquiry = nil
			cState.inquiryIsWrongTarget = false
			cState.inquiryError = {
				code = "FORGIVEN_WRONG_TARGET",
				message = string.format(
					"Untung sempat tertahan! Nama di layar tadi %s, bukan pelanggan di meja. Silakan ketik ulang nomor yang benar.",
					wrongName
				),
			}
			if inq.source == "counter" then
				local customer = CustomerService.getCounterCustomer(plotIndex, cIdx)
				if customer then
					CustomerService.emitCustomerReaction(
						plotIndex,
						customer.id,
						"wrong_idpel_reject",
						string.format(
							"Eh sebentar Nak, di layar kok namanya %s? Untung belum kepencet kirim, cek lagi nomor saya pelan-pelan ya.",
							wrongName
						),
						{ forgiven = true }
					)
				end
			end
			EconomyService.sendToast(
				player,
				"warn",
				string.format("Hampir salah bayar tagihan milik %s! Untung sempat tertahan, saldo depositmu masih utuh.", wrongName)
			)
			TransactionService.syncPlayerState(player, plotIndex)
			pushPPOBStateSync(player, plotIndex, "FORGIVEN_WRONG_TARGET")
			return
		end

		-- Verifikasi saldo deposit cukup
		local curDeposit = EconomyService.getDepositBalance(player)
		if curDeposit < inq.depositCost then
			EconomyService.sendToast(
				player,
				"error",
				string.format(
					"Saldo Deposit Tidak Cukup! Butuh %s, saldo %s. Isi deposit di Bank Kampung / ATM.",
					FormatUtil.formatRupiah(inq.depositCost),
					FormatUtil.formatRupiah(curDeposit)
				)
			)
			pushPPOBStateSync(player, plotIndex, "INSUFFICIENT_DEPOSIT")
			return
		end

		-- Potong deposit non-refundable!
		local depOk, depErr = EconomyService.deductDeposit(player, inq.depositCost, inq.productId)
		if not depOk then
			EconomyService.sendToast(player, "error", depErr or "Saldo Deposit Tidak Cukup!")
			pushPPOBStateSync(player, plotIndex, "INSUFFICIENT_DEPOSIT")
			return
		end

		-- CABANG A: Pemain buru-buru membayar tagihan orang lain (isWrongTarget == true) -> RUGI NON-REFUNDABLE!
		if cState.inquiryIsWrongTarget then
			inq.status = "WRONG_TARGET_PAID"
			txRecapSeq += 1
			EconomyService.recordAdaptiveOutcome(player, "failure")
			EconomyService.recordDailyRecapEntry(player, {
				txId = string.format("ERR-%05d", txRecapSeq),
				timeLabel = getCurrentTimeLabel(),
				productId = inq.productId,
				productName = inq.productName,
				idpel = inq.idpel,
				customerName = inq.customerName,
				nominalPokok = inq.nominalPokok,
				baseAdmin = inq.baseAdmin,
				loketAdmin = 0,
				totalTagihan = inq.depositCost,
				netProfit = 0,
				status = "SALAH_IDPEL",
				source = inq.source,
			})

			if inq.source == "counter" then
				local custSvcAny: any = CustomerService
				if typeof(custSvcAny.notifyWrongIdpelTarget) == "function" then
					custSvcAny.notifyWrongIdpelTarget(plotIndex, cIdx, inq.customerName)
				else
					local customer = CustomerService.getCounterCustomer(plotIndex, cIdx)
					if customer then
						customer.patience = math.max(6, customer.patience - PPOBConfig.WrongIdpel.WrongPaidPatiencePenalty)
						fireFX(nil, "customer_reaction", plotIndex, cIdx, {
							customerId = customer.id,
							reaction = "wrong_idpel_reject",
							wrongName = inq.customerName,
							message = string.format("Lho Mas/Mbak, kok struknya nama %s?! Nomor saya kan beda!", inq.customerName),
						})
					end
				end
			end

			EconomyService.sendToast(
				player,
				"error",
				string.format(
					"Salah nomor tujuan! Saldo deposit %s terpotong untuk tagihan atas nama %s. Pastikan nama di layar cocok sebelum membayar.",
					FormatUtil.formatRupiah(inq.depositCost),
					inq.customerName
				)
			)
			TransactionService.syncPlayerState(player, plotIndex)
			pushPPOBStateSync(player, plotIndex, "WRONG_TARGET_PAID")
			return
		end

		EconomyService.markLearningMastered(player, "inquiry_check")

		-- CABANG B: Pembayaran valid -> Progress Bar hijau -> Status SUKSES!
		inq.status = "PROCESSING"
		cState.payToken += 1
		local myPayToken = cState.payToken

		local data = EconomyService.getPlayerData(player)
		local pcLevel = if data then (tonumber((data.upgrades :: any).pc_level) or 1) else 1
		local paySec = PPOBConfig.getPayProgressSec(pcLevel)
		if MonetizationService.hasPass(player, "fast_process_2x") then
			paySec *= 0.5
		end
		if DisruptionService.isDisruptionActive(plotIndex, "ROUTER_DOWN") then
			paySec *= 2.0
		end
		if RunService:IsStudio() and testForceOverrides[player] and isFiniteNumber(testForceOverrides[player].payDurationSec) then
			paySec = math.max(0.05, testForceOverrides[player].payDurationSec)
		end

		if inq.source == "counter" and inq.customerId then
			local customer = CustomerService.getCounterCustomer(plotIndex, cIdx)
			if customer and customer.id == inq.customerId then
				CustomerService.setCustomerState(plotIndex, customer.id, "PROCESSING_PC")
				fireFX(player, "pc_processing", plotIndex, cIdx, {
					customerId = customer.id,
					duration = paySec,
				})
			end
		end
		fireFX(player, "ppob_pay_processing", plotIndex, cIdx, {
			inquiryId = inq.inquiryId,
			duration = paySec,
		})
		TransactionService.syncPlayerState(player, plotIndex)
		pushPPOBStateSync(player, plotIndex, nil)

		local capturedInq = inq
		task.delay(math.max(0.05, paySec), function()
			if not player.Parent or cState.payToken ~= myPayToken then
				return
			end
			capturedInq.status = "SUKSES"
			txRecapSeq += 1
			local txId = string.format("NB-%05d", txRecapSeq)
			local netProfit = math.max(0, capturedInq.loketAdmin - capturedInq.baseAdmin)
			local generatedToken20: string? = nil
			if capturedInq.productId == "pln_prepaid" then
				generatedToken20 = IdpelFormat.generatePlnToken20(txId .. "_" .. capturedInq.idpel .. "_" .. tostring(capturedInq.nominalPokok))
				capturedInq.tokenCode = generatedToken20
			end

			EconomyService.recordDailyRecapEntry(player, {
				txId = txId,
				timeLabel = getCurrentTimeLabel(),
				productId = capturedInq.productId,
				productName = capturedInq.productName,
				idpel = capturedInq.idpel,
				customerName = capturedInq.customerName,
				nominalPokok = capturedInq.nominalPokok,
				baseAdmin = capturedInq.baseAdmin,
				loketAdmin = capturedInq.loketAdmin,
				totalTagihan = capturedInq.totalTagihan,
				netProfit = netProfit,
				status = "SUKSES",
				source = capturedInq.source,
			})

			if capturedInq.source == "counter" then
				local customer, rt = CustomerService.getCounterCustomer(plotIndex, cIdx)
				if customer and rt and customer.id == capturedInq.customerId then
					if generatedToken20 then
						(customer.order :: any).tokenCode = generatedToken20
					end
					local txMeta = getOrCreateCustomerTx(customer.id)
					txMeta.ppobPaid = true
					txMeta.productId = capturedInq.productId
					txMeta.nominalPokok = capturedInq.nominalPokok
					txMeta.baseAdmin = capturedInq.baseAdmin
					txMeta.loketAdmin = capturedInq.loketAdmin
					txMeta.depositCost = capturedInq.depositCost
					txMeta.adminTier = capturedInq.adminTier

					local custSvcAny: any = CustomerService
					if typeof(custSvcAny.updateOrderTotalWithAdmin) == "function" then
						custSvcAny.updateOrderTotalWithAdmin(plotIndex, cIdx, capturedInq.nominalPokok, capturedInq.loketAdmin)
					end

					customer.idpelVerified = true
					customer.billCountMatched = true
					rt.usedManualIdpel = true
					CustomerService.setCustomerState(plotIndex, customer.id, "CASH_HANDLING")
					fireFX(player, "pc_ready_cash", plotIndex, cIdx, {
						customerId = customer.id,
					})
				end
			elseif capturedInq.source == "phone" and capturedInq.phoneOrderId then
				local payInfo = {
					nominalPokok = capturedInq.nominalPokok,
					baseAdmin = capturedInq.baseAdmin,
					loketAdmin = capturedInq.loketAdmin,
					totalCustomerPay = capturedInq.totalTagihan,
					receiptRef = txId,
					tokenCode = generatedToken20,
				}
				local phoneSvc = getPhoneOrderService()
				if phoneSvc and typeof(phoneSvc.markOrderPaid) == "function" then
					pcall(phoneSvc.markOrderPaid, player, capturedInq.phoneOrderId, payInfo)
				elseif customPhoneBridge and customPhoneBridge.markOrderPaid then
					pcall(customPhoneBridge.markOrderPaid, player, capturedInq.phoneOrderId, payInfo)
				end
				local pMap = pendingPhoneReceipts[player]
				if not pMap then
					pMap = {}
					pendingPhoneReceipts[player] = pMap
				end
				pMap[capturedInq.phoneOrderId] = {
					orderId = capturedInq.phoneOrderId,
					senderName = capturedInq.customerName,
					productId = capturedInq.productId,
					productLabel = capturedInq.productName,
					idpel = capturedInq.idpel,
					nominalPokok = capturedInq.nominalPokok,
					baseAdmin = capturedInq.baseAdmin,
					loketAdmin = capturedInq.loketAdmin,
					totalCustomerPay = capturedInq.totalTagihan,
					receiptRef = txId,
					tokenCode = generatedToken20,
				}
				EconomyService.sendToast(
					player,
					"success",
					"Pembayaran WargaChat SUKSES! Nyalakan printer, cetak struk, lalu kirim foto struk!"
				)
			elseif capturedInq.source == "kolektif" and capturedInq.kolektifGroupId then
				local dayIdx = getCurrentWorldDayIndex()
				local settledMap = settledKolektifByPlayer[player]
				if not settledMap then
					settledMap = {}
					settledKolektifByPlayer[player] = settledMap
				end
				settledMap[capturedInq.kolektifGroupId] = dayIdx
				if cState.lastKolektifRecap then
					cState.lastKolektifRecap.paid = true
					cState.lastKolektifRecap.txId = txId
				end
				EconomyService.creditPhoneOrderTransfer(player, capturedInq.totalTagihan, netProfit, "kolektif")
				EconomyService.sendToast(
					player,
					"success",
					string.format(
						"Pelunasan %s SUKSES! Untung admin +%s. Klik 'Cetak Rekap' untuk pengepul RT!",
						capturedInq.kolektifGroupName or "Kolektif RT",
						FormatUtil.formatRupiah(netProfit)
					)
				)
			end

			fireFX(player, "ppob_pay_success", plotIndex, cIdx, {
				inquiryId = capturedInq.inquiryId,
				txId = txId,
				source = capturedInq.source,
				phoneOrderId = capturedInq.phoneOrderId,
			})
			TransactionService.syncPlayerState(player, plotIndex)
			pushPPOBStateSync(player, plotIndex, nil)
		end)
		return
	end

	-- 11. Cetak Rekap Harian / Kolektif di Printer 3D fisik (wajib Printer ON!) — Item 6
	if action == "print_recap" then
		local prBlock = DisruptionService.getBlockingReason(plotIndex, cIdx, "printer")
		if prBlock then
			EconomyService.sendToast(player, "error", prBlock)
			return
		end
		if not cState.printerPowerOn then
			EconomyService.sendToast(player, "warn", "Printernya masih mati! Tekan saklar daya di printer sebelum mencetak rekap.")
			pushPPOBStateSync(player, plotIndex, "PRINTER_OFF")
			return
		end
		EconomyService.markLearningMastered(player, "printer_power")
		local mode = if payload.mode == "kolektif" then "kolektif" else "daily"
		local data = EconomyService.getPlayerData(player)
		local recap = EconomyService.getDailyRecap(player)
		PlotService.setPrinterVisualState(plotIndex, cIdx, "printing")
		fireFX(player, "print_recap_sheet", plotIndex, cIdx, {
			mode = mode,
			recap = recap,
			kolektifRecap = cState.lastKolektifRecap,
			loketName = if data then data.loketName else "",
		})
		task.delay(1.4, function()
			if not player.Parent or PlotService.getPlayerPlotIndex(player) ~= plotIndex then
				return
			end
			PlotService.setPrinterVisualState(plotIndex, cIdx, if cState.printerPowerOn then "ok" else "off")
		end)
		EconomyService.sendToast(player, "success", "Mencetak lembaran REKAP HARIAN LOKET di printer!")
		return
	end

	-- 12. Cetak Ulang Struk Transaksi Terakhir (wajib Printer ON, Rp0 potong deposit) — Item 6
	if action == "reprint_last" then
		local prBlock = DisruptionService.getBlockingReason(plotIndex, cIdx, "printer")
		if prBlock then
			EconomyService.sendToast(player, "error", prBlock)
			return
		end
		if not cState.printerPowerOn then
			EconomyService.sendToast(player, "warn", "Nyalakan printer dulu sebelum Cetak Ulang!")
			pushPPOBStateSync(player, plotIndex, "PRINTER_OFF")
			return
		end
		local recap = EconomyService.getDailyRecap(player)
		local targetTxId = if typeof(payload.txId) == "string" and #payload.txId <= 32 then payload.txId else nil
		local chosen: Types.DailyRecapEntry? = nil
		for i = #recap.entries, 1, -1 do
			local ent = recap.entries[i]
			if ent.status == "SUKSES" then
				if targetTxId == nil or ent.txId == targetTxId then
					chosen = ent
					break
				end
			end
		end
		if not chosen then
			EconomyService.sendToast(player, "info", "Belum ada transaksi SUKSES hari ini untuk dicetak ulang.")
			return
		end
		local data = EconomyService.getPlayerData(player)
		PlotService.setPrinterVisualState(plotIndex, cIdx, "printing")
		fireFX(player, "reprint_receipt", plotIndex, cIdx, {
			receipt = chosen,
			loketName = if data then data.loketName else "",
		})
		task.delay(1.2, function()
			if not player.Parent or PlotService.getPlayerPlotIndex(player) ~= plotIndex then
				return
			end
			PlotService.setPrinterVisualState(plotIndex, cIdx, if cState.printerPowerOn then "ok" else "off")
		end)
		EconomyService.sendToast(player, "success", "Mencetak ulang struk " .. chosen.customerName .. "!")
		return
	end

	-- 13. Cetak Struk Pesanan WargaChat (wajib Printer ON!)
	if action == "print_phone_receipt" then
		local prBlock = DisruptionService.getBlockingReason(plotIndex, cIdx, "printer")
		if prBlock then
			EconomyService.sendToast(player, "error", prBlock)
			return
		end
		if not cState.printerPowerOn then
			EconomyService.sendToast(player, "warn", "Printernya masih mati! Tekan saklar daya di printer sebelum mencetak struk WargaChat.")
			pushPPOBStateSync(player, plotIndex, "PRINTER_OFF")
			return
		end
		EconomyService.markLearningMastered(player, "printer_power")
		local reqId = if typeof(payload.phoneOrderId) == "string" and #payload.phoneOrderId <= 64
			then payload.phoneOrderId
			elseif typeof(payload.orderId) == "string" and #payload.orderId <= 64 then payload.orderId
			else nil
		if not startPrintPhoneOrder(player, plotIndex, cIdx, reqId) then
			EconomyService.sendToast(player, "warn", "Belum ada pesanan WargaChat lunas yang siap dicetak.")
		end
		return
	end
end

-- Setor Deposit Bank Kampung Harapan (Teller antre 100% sukses vs ATM cepat tapi ~35% ERROR E-91 45 dtk) — Item 7
local function handleDepositAction(player: Player, arg1: any, arg2: any)
	if not checkRateLimit(player, "DepositAction", 0.45) then
		return
	end

	local rawChannel: any
	local rawAmount: any
	local rawSource: any = nil
	local reqUseCoupon = false
	if typeof(arg1) == "table" then
		rawChannel = arg1.channel
		rawAmount = arg1.amount
		rawSource = arg1.source
		reqUseCoupon = arg1.useCoupon == true
	else
		rawChannel = arg1
		rawAmount = arg2
	end

	if typeof(rawChannel) ~= "string" then
		return
	end
	local channel = string.lower(rawChannel)
	if channel ~= "atm" and channel ~= "teller" then
		return
	end
	if not isFiniteWholeNumber(rawAmount) then
		fireDepositEvent(player, {
			status = "REJECTED",
			channel = channel,
			amount = 0,
			message = "Nominal setor tidak valid.",
		})
		return
	end
	local amount = rawAmount :: number
	local cfg = PPOBConfig.Deposit
	if amount < cfg.MinAmount or amount > cfg.MaxAmount or amount % cfg.StepAmount ~= 0 then
		fireDepositEvent(player, {
			status = "REJECTED",
			channel = channel,
			amount = amount,
			message = string.format(
				"Nominal setor harus kelipatan Rp1.000 (%s sampai %s).",
				FormatUtil.formatRupiah(cfg.MinAmount),
				FormatUtil.formatRupiah(cfg.MaxAmount)
			),
		})
		return
	end

	if activeDepositJobs[player] ~= nil then
		fireDepositEvent(player, {
			status = "REJECTED",
			channel = channel,
			amount = amount,
			message = "Setoran sebelumnya masih diproses, tunggu sebentar ya!",
		})
		return
	end

	local dist = resolveBankOrATMDistance(player, channel)
	if dist > cfg.MaxDistanceStuds then
		local msg = if channel == "atm"
			then "Terlalu jauh! Jalan mendekat ke ATM Bank Kampung Harapan dulu."
			else "Terlalu jauh! Jalan mendekat ke Teller Bank Kampung Harapan dulu."
		fireDepositEvent(player, {
			status = "REJECTED",
			channel = channel,
			amount = amount,
			message = msg,
		})
		EconomyService.sendToast(player, "error", msg)
		return
	end

	local sourceStr = if typeof(rawSource) == "string" and #rawSource <= 16 then string.lower(rawSource) else "auto"
	local maxAvail = EconomyService.getMaxDepositable(player)
	if sourceStr == "cash" then
		local d = EconomyService.getPlayerData(player)
		maxAvail = if d then math.max(0, math.floor(d.cash or 0)) else 0
	elseif sourceStr == "setor" then
		maxAvail = EconomyService.getKasSetor(player)
	end
	if amount > maxAvail then
		local msg = string.format("Uang kas/setoran tidak cukup! Tersedia %s.", FormatUtil.formatRupiah(maxAvail))
		fireDepositEvent(player, {
			status = "REJECTED",
			channel = channel,
			amount = amount,
			message = msg,
		})
		EconomyService.sendToast(player, "error", msg)
		return
	end

	local now = os.clock()
	local overrides = if RunService:IsStudio() then testForceOverrides[player] else nil
	local usingBankCoupon = false
	if reqUseCoupon and MonetizationService.consumeBankSkipCoupon(player) then
		usingBankCoupon = true
	elseif reqUseCoupon then
		EconomyService.sendToast(player, "warn", "Kupon Jalur Cepat Bank sedang kosong.")
	end

	if channel == "atm" then
		if now < atmErrorUntil and not usingBankCoupon then
			local rem = math.max(1, math.ceil(atmErrorUntil - now))
			local msg = string.format(
				"Mesin ATM sedang gangguan (%s). Uangmu aman, silakan setor lewat Teller di dalam bank.",
				cfg.AtmErrorCode
			)
			fireDepositEvent(player, {
				status = "ATM_ERROR",
				channel = "atm",
				amount = amount,
				errorCode = cfg.AtmErrorCode,
				atmCooldownRemainingSec = rem,
				message = msg,
			})
			pushPPOBStateSync(player, PlotService.getPlayerPlotIndex(player), "ATM_ERROR")
			EconomyService.sendToast(player, "warn", msg)
			return
		end

		taskSeq += 1
		local jobToken = taskSeq
		activeDepositJobs[player] = jobToken
		local dur = if usingBankCoupon
			then 0.45
			elseif overrides and isFiniteNumber(overrides.depositDurationSec)
			then math.max(0.05, overrides.depositDurationSec)
			else cfg.AtmProcessSec

		fireDepositEvent(player, {
			status = "PROCESSING",
			channel = "atm",
			amount = amount,
			durationSec = dur,
			message = "Memproses setoran di ATM Bank Kampung Harapan...",
		})

		task.delay(dur, function()
			if activeDepositJobs[player] ~= jobToken then
				return
			end
			activeDepositJobs[player] = nil
			if not player.Parent then
				return
			end
			local curDist = resolveBankOrATMDistance(player, "atm")
			if curDist > cfg.MaxQueueDistanceStuds then
				fireDepositEvent(player, {
					status = "REJECTED",
					channel = "atm",
					amount = amount,
					message = "Setor ATM dibatalkan karena kamu menjauh dari mesin ATM.",
				})
				return
			end

			local errRoll = if usingBankCoupon
				then 1.0
				elseif overrides and isFiniteNumber(overrides.atmErrorRoll)
				then overrides.atmErrorRoll
				else rng:NextNumber()

			if errRoll < cfg.AtmErrorChance then
				-- ~35% ATM ERROR E-91 selama 45 dtk! Uang 100% AMAN (tidak dipotong), paksa ke Teller!
				atmErrorUntil = os.clock() + cfg.AtmErrorCooldownSec
				atmResetToken += 1
				local myReset = atmResetToken
				setATMModelAttributes(true, cfg.AtmErrorCode)
				task.delay(cfg.AtmErrorCooldownSec, function()
					if atmResetToken == myReset then
						setATMModelAttributes(false, "")
					end
				end)

				local msg = string.format(
					"Mesin ATM gangguan (%s): jaringan sedang terputus. Uangmu aman, silakan pindah ke Teller di dalam bank.",
					cfg.AtmErrorCode
				)
				fireDepositEvent(player, {
					status = "ATM_ERROR",
					channel = "atm",
					amount = amount,
					errorCode = cfg.AtmErrorCode,
					atmCooldownRemainingSec = cfg.AtmErrorCooldownSec,
					message = msg,
				})
				pushPPOBStateSync(player, PlotService.getPlayerPlotIndex(player), "ATM_ERROR")
				EconomyService.sendToast(player, "warn", msg)
				return
			end

			local depOk, depErr, res = EconomyService.depositToNusaBayar(player, amount, sourceStr, "atm")
			if not depOk or not res then
				fireDepositEvent(player, {
					status = "REJECTED",
					channel = "atm",
					amount = amount,
					message = depErr or "Gagal setor ATM.",
				})
				return
			end

			EconomyService.markLearningMastered(player, "low_deposit")
			local okMsg = string.format(
				"Setor ATM berhasil: Setor %s, admin bank %s, deposit bertambah %s (saldo %s -> %s).",
				FormatUtil.formatRupiah(res.amount),
				FormatUtil.formatRupiah(res.adminFee),
				FormatUtil.formatRupiah(res.netDeposit),
				FormatUtil.formatRupiah(res.previousDepositBalance),
				FormatUtil.formatRupiah(res.newDepositBalance)
			)
			fireDepositEvent(player, {
				status = "SUCCESS",
				channel = "atm",
				amount = res.amount,
				adminFee = res.adminFee,
				netDeposit = res.netDeposit,
				previousDepositBalance = res.previousDepositBalance,
				message = okMsg,
				newDepositBalance = res.newDepositBalance,
				newKasSetor = res.newKasSetor,
				newCash = res.newCash,
			})
			local pIdx = PlotService.getPlayerPlotIndex(player)
			TransactionService.syncPlayerState(player, pIdx)
			pushPPOBStateSync(player, pIdx, nil)
			EconomyService.sendToast(player, "success", okMsg)
		end)
		return
	end

	-- Channel == "teller": 100% berhasil 1:1 tanpa admin, ~65% antre 1–3 nasabah (4–12 dtk nyata!)
	taskSeq += 1
	local jobToken = taskSeq
	activeDepositJobs[player] = jobToken

	local qRoll = if overrides and isFiniteNumber(overrides.tellerQueueRoll)
		then overrides.tellerQueueRoll
		else rng:NextNumber()
	local queueAhead = 0
	local dur = cfg.TellerNoQueueSec
	if usingBankCoupon then
		queueAhead = 0
		dur = 0.45
	elseif qRoll < cfg.TellerQueueChance then
		if overrides and isFiniteWholeNumber(overrides.tellerQueueAhead) then
			queueAhead = math.clamp(overrides.tellerQueueAhead, 1, 4)
		else
			queueAhead = rng:NextInteger(cfg.TellerQueueMinAhead, cfg.TellerQueueMaxAhead)
		end
		dur = queueAhead * cfg.TellerSecPerAhead
	end
	if not usingBankCoupon and overrides and isFiniteNumber(overrides.depositDurationSec) then
		dur = math.max(0.05, overrides.depositDurationSec)
	end

	local waitMsg = if queueAhead > 0
		then string.format("Menunggu antrean %d warga di depan meja Teller Bank Kampung...", queueAhead)
		else "Teller Bank Kampung sedang menghitung uang setoranmu..."

	fireDepositEvent(player, {
		status = "QUEUING",
		channel = "teller",
		amount = amount,
		queueAhead = queueAhead,
		durationSec = dur,
		message = waitMsg,
	})

	task.delay(dur, function()
		if activeDepositJobs[player] ~= jobToken then
			return
		end
		activeDepositJobs[player] = nil
		if not player.Parent then
			return
		end
		local curDist = resolveBankOrATMDistance(player, "teller")
		if curDist > cfg.MaxQueueDistanceStuds then
			local leftMsg = "Antrean Teller dibatalkan karena kamu meninggalkan Bank Kampung."
			fireDepositEvent(player, {
				status = "REJECTED",
				channel = "teller",
				amount = amount,
				message = leftMsg,
			})
			EconomyService.sendToast(player, "warn", leftMsg)
			return
		end

		local depOk, depErr, res = EconomyService.depositToNusaBayar(player, amount, sourceStr, "teller")
		if not depOk or not res then
			fireDepositEvent(player, {
				status = "REJECTED",
				channel = "teller",
				amount = amount,
				message = depErr or "Gagal setor di Teller.",
			})
			return
		end

		EconomyService.markLearningMastered(player, "low_deposit")
		local okMsg = string.format(
			"Setor Teller berhasil: Setor %s, admin bank %s (gratis), deposit bertambah %s (saldo %s -> %s).",
			FormatUtil.formatRupiah(res.amount),
			FormatUtil.formatRupiah(res.adminFee),
			FormatUtil.formatRupiah(res.netDeposit),
			FormatUtil.formatRupiah(res.previousDepositBalance),
			FormatUtil.formatRupiah(res.newDepositBalance)
		)
		fireDepositEvent(player, {
			status = "SUCCESS",
			channel = "teller",
			amount = res.amount,
			adminFee = res.adminFee,
			netDeposit = res.netDeposit,
			previousDepositBalance = res.previousDepositBalance,
			queueAhead = 0,
			message = okMsg,
			newDepositBalance = res.newDepositBalance,
			newKasSetor = res.newKasSetor,
			newCash = res.newCash,
		})
		local pIdx = PlotService.getPlayerPlotIndex(player)
		TransactionService.syncPlayerState(player, pIdx)
		pushPPOBStateSync(player, pIdx, nil)
		EconomyService.sendToast(player, "success", okMsg)
	end)
end

-- =====================================================================
-- API LINTAS WORKER (`malam`, `cerita`, `warga`) & QA HELPER STUDIO
-- =====================================================================

function TransactionService.pushPPOBStateSync(player: Player, plotIndex: number?, lastError: string?)
	pushPPOBStateSync(player, plotIndex, lastError)
end

function TransactionService.resetEquipmentPowerForNewDay(player: Player, plotIndex: number?, newDayIndex: number?)
	local resolvedPlot = if plotIndex ~= nil then plotIndex else PlotService.getPlayerPlotIndex(player)
	if resolvedPlot then
		local plotModel = PlotService.getPlotModel(resolvedPlot)
		local doorClosed = (plotModel ~= nil and plotModel:GetAttribute("RollingDoorClosed") == true)
			or EconomyService.getNightState(player).rollingDoorClosed == true
		if doorClosed then
			EconomyService.markLearningMastered(player, "night_door")
		end
		clearPlotActiveTasks(resolvedPlot)
		clearPlotPPOBHardware(resolvedPlot)
		for cIdx = 1, 3 do
			PlotService.setPrinterVisualState(resolvedPlot, cIdx, "off")
		end
	end
	settledKolektifByPlayer[player] = nil
	local dayTag = "Hari_" .. tostring(if isFiniteNumber(newDayIndex) then math.max(1, math.floor(newDayIndex :: number)) else getCurrentWorldDayIndex())
	EconomyService.resetDailyRecap(player, dayTag)
	TransactionService.syncPlayerState(player, resolvedPlot)
	pushPPOBStateSync(player, resolvedPlot, nil)
end

TransactionService.onPlayerSleptNewDay = TransactionService.resetEquipmentPowerForNewDay

function TransactionService.onPlayerTiredChanged(player: Player, _tiredLevel: number)
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		for cIdx = 1, 3 do
			local st = getCounterPPOBState(plotIndex, cIdx)
			if st.pcState == "APP_LOGIN" then
				generateCaptchaForCounter(player, st)
			end
		end
	end
	pushPPOBStateSync(player, plotIndex, nil)
end

function TransactionService.registerPhoneOrderBridge(bridge: PhoneOrderBridge)
	if typeof(bridge) == "table" then
		customPhoneBridge = bridge
	end
end

function TransactionService.settlePhoneOrderPayout(
	player: Player,
	orderInfo: { orderId: string?, productId: string?, nominalPokok: number?, baseAdmin: number?, loketAdmin: number?, totalCustomerPay: number? }
): (boolean, { cashAdded: number, kasSetorAdded: number, newCash: number, newKasSetor: number }?)
	if typeof(orderInfo) ~= "table" then
		return false, nil
	end
	local nominal = math.max(0, math.floor(tonumber(orderInfo.nominalPokok) or 0))
	local baseAdm = math.max(0, math.floor(tonumber(orderInfo.baseAdmin) or 0))
	local loketAdm = math.max(baseAdm, math.floor(tonumber(orderInfo.loketAdmin) or baseAdm))
	local totalPay = math.max(nominal, math.floor(tonumber(orderInfo.totalCustomerPay) or (nominal + loketAdm)))
	local netProfit = math.max(0, loketAdm - baseAdm)
	local ok, res = EconomyService.creditPhoneOrderTransfer(player, totalPay, netProfit, orderInfo.productId)
	if ok then
		local pIdx = PlotService.getPlayerPlotIndex(player)
		pushPPOBStateSync(player, pIdx, nil)
	end
	return ok, res
end

function TransactionService.getPlayerAdminFeeForService(player: Player, serviceId: string): (number, number, string)
	local loketAdm, baseAdm, evalInfo = EconomyService.getProductAdminFee(player, serviceId)
	return loketAdm, baseAdm, evalInfo.tier
end

function TransactionService.getDiagnosticSnapshot(player: Player): {
	pcState: string,
	pcBusy: boolean,
	printerPowerOn: boolean,
	printerBusy: boolean,
	activeInquiryProduct: string,
	hasActiveInquiry: boolean,
	activeDisruptions: { string },
}
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		return {
			pcState = "NO_PLOT",
			pcBusy = false,
			printerPowerOn = false,
			printerBusy = false,
			activeInquiryProduct = "-",
			hasActiveInquiry = false,
			activeDisruptions = {},
		}
	end
	local cState = getCounterPPOBState(plotIndex, 1)
	local key1 = getCounterKey(plotIndex, 1)
	local productId = "-"
	if cState.activeInquiry and typeof(cState.activeInquiry.productId) == "string" and cState.activeInquiry.productId ~= "" then
		productId = cState.activeInquiry.productId
	end
	local pcBusy = (activePcTasks[key1] ~= nil) or (cState.pcState == "BOOTING")
	local printerBusy = activePrintTasks[key1] ~= nil
	local disruptions: { string } = {}
	local activeMap = DisruptionService.getActiveDisruptions(plotIndex)
	for kind, info in pairs(activeMap) do
		if info and info.active then
			table.insert(disruptions, tostring(kind))
		end
	end
	table.sort(disruptions)
	return {
		pcState = tostring(cState.pcState or "OFF"),
		pcBusy = pcBusy,
		printerPowerOn = cState.printerPowerOn == true,
		printerBusy = printerBusy,
		activeInquiryProduct = productId,
		hasActiveInquiry = cState.activeInquiry ~= nil,
		activeDisruptions = disruptions,
	}
end

function TransactionService.getPPOBStateForTest(player: Player, counterIndex: number?): { [string]: any }?
	if not RunService:IsStudio() then
		return nil
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	local cIdx = if typeof(counterIndex) == "number" then math.clamp(math.floor(counterIndex), 1, 3) else 1
	local cState = if plotIndex then getCounterPPOBState(plotIndex, cIdx) else nil
	return {
		plotIndex = plotIndex,
		counterIndex = cIdx,
		depositBalance = EconomyService.getDepositBalance(player),
		kasSetor = EconomyService.getKasSetor(player),
		maxDepositable = EconomyService.getMaxDepositable(player),
		hasPhoneWA = EconomyService.hasPhoneWA(player),
		tiredLevel = getPlayerTiredLevel(player),
		atmErrorRemainingSec = math.max(0, math.ceil(atmErrorUntil - os.clock())),
		adminFeeSettings = EconomyService.getAdminFeeSettings(player),
		dailyRecap = EconomyService.getDailyRecap(player),
		pcState = if cState then cState.pcState else "OFF",
		printerPowerOn = if cState then cState.printerPowerOn else false,
		captchaCode = if cState then cState.captchaCode else nil,
		captchaIsTired = if cState then cState.captchaIsTired else false,
		activeInquiry = if cState then buildPublicInquiryCopy(cState.activeInquiry) else nil,
		inquiryIsWrongTarget = if cState then cState.inquiryIsWrongTarget else false,
		inquiryError = if cState and cState.inquiryError then table.clone(cState.inquiryError) else nil,
	}
end

function TransactionService.setForceOutcomeForTest(player: Player, overrides: { [string]: any }?)
	if not RunService:IsStudio() then
		return
	end
	if overrides == nil then
		testForceOverrides[player] = nil
	elseif typeof(overrides) == "table" then
		testForceOverrides[player] = table.clone(overrides)
	end
end

function TransactionService.setDepositBalanceForTest(player: Player, amount: number): (boolean, number)
	if not RunService:IsStudio() then
		return false, 0
	end
	local ok, bal = EconomyService.setDepositBalanceForTest(player, amount)
	if ok then
		pushPPOBStateSync(player, PlotService.getPlayerPlotIndex(player), nil)
	end
	return ok, bal
end

function TransactionService.resetAtmCooldownForTest()
	if not RunService:IsStudio() then
		return
	end
	atmErrorUntil = 0
	atmResetToken += 1
	setATMModelAttributes(false, "")
end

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

TransactionService.dispatchForTest = TransactionService.dispatchRemoteForTest

local function installStudioPPOBBridge()
	if not RunService:IsStudio() then
		return
	end
	local old = ServerScriptService:FindFirstChild("_StudioPPOBServerBridge")
	if old then
		old:Destroy()
	end
	local bf = Instance.new("BindableFunction")
	bf.Name = "_StudioPPOBServerBridge"
	bf.OnInvoke = function(action: string, arg1: any, arg2: any, arg3: any): (any, any)
		local player = Players:GetPlayers()[1]
		if not player then
			return false, "tidak ada pemain"
		end
		if action == "getState" then
			return true, TransactionService.getPPOBStateForTest(player, tonumber(arg1))
		elseif action == "setOverrides" then
			TransactionService.setForceOutcomeForTest(player, if typeof(arg1) == "table" then arg1 else nil)
			return true, nil
		elseif action == "setDeposit" then
			return TransactionService.setDepositBalanceForTest(player, tonumber(arg1) or 250000)
		elseif action == "resetAtm" then
			TransactionService.resetAtmCooldownForTest()
			return true, nil
		elseif action == "resetNewDay" then
			TransactionService.resetEquipmentPowerForNewDay(player, PlotService.getPlayerPlotIndex(player), tonumber(arg1))
			return true, TransactionService.getPPOBStateForTest(player, 1)
		elseif action == "resetLearning" then
			EconomyService.resetLearningStateForTest(player, arg1 == true)
			return true, EconomyService.getLearningState(player)
		elseif action == "dispatchPPOB" then
			return TransactionService.dispatchRemoteForTest(RemotesContract.ClientToServer.RequestPPOBAction, player, true, arg1, arg2)
		elseif action == "dispatchDeposit" then
			return TransactionService.dispatchRemoteForTest(RemotesContract.ClientToServer.RequestDepositAction, player, true, arg1, arg2)
		elseif action == "dispatchConfirmChange" then
			return TransactionService.dispatchRemoteForTest(RemotesContract.ClientToServer.RequestConfirmChange, player, true, arg1, arg2)
		elseif action == "dispatchPrint" then
			return TransactionService.dispatchRemoteForTest(RemotesContract.ClientToServer.RequestPrintReceipt, player, true, arg1)
		elseif action == "dispatchHandover" then
			return TransactionService.dispatchRemoteForTest(RemotesContract.ClientToServer.RequestHandoverReceipt, player, true, arg1)
		elseif action == "setKasSetor" then
			local amt = math.max(0, math.floor(tonumber(arg1) or 0))
			local cur = EconomyService.getKasSetor(player)
			if amt > cur then
				EconomyService.addKasSetor(player, amt - cur)
			elseif amt < cur then
				EconomyService.deductFromLoketFunds(player, cur - amt)
			end
			TransactionService.syncPlayerState(player)
			pushPPOBStateSync(player, PlotService.getPlayerPlotIndex(player), nil)
			return true, EconomyService.getKasSetor(player)
		end
		return false, "unknown action: " .. tostring(action)
	end
	bf.Parent = ServerScriptService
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
		settledKolektifByPlayer[player] = nil
		if resolvedPlot then
			clearPlotActiveTasks(resolvedPlot)
			clearPlotPPOBHardware(resolvedPlot)
			clearPlotCustomerTxStates(resolvedPlot)
			DisruptionService.clearAllDisruptions(resolvedPlot)
			CustomerService.clearPlotCustomers(resolvedPlot, 1.2)
			for cIdx = 1, 3 do
				PlotService.setCashTrayVisual(resolvedPlot, cIdx, 0)
				PlotService.setPrinterVisualState(resolvedPlot, cIdx, "off")
			end
			if data then
				PlotService.applyUpgrades(resolvedPlot, data.upgrades)
				PlotService.setPlotCustomLoketName(resolvedPlot, data.loketName)
			end
			EmployeeService.syncPlotEmployees(resolvedPlot, player)
			CustomerService.onUpgradesChanged(resolvedPlot)
		end
		TransactionService.syncPlayerState(player, resolvedPlot)
		pushPPOBStateSync(player, resolvedPlot, nil)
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
	connectRemote(RemotesContract.ClientToServer.RequestPPOBAction, handlePPOBAction)
	connectRemote(RemotesContract.ClientToServer.RequestDepositAction, handleDepositAction)

	-- ProximityPrompt di Counter_1..3 memicu alur yang sama (100% tervalidasi server)
	PlotService.onCounterPromptTriggered(function(player: Player, counterIndex: number)
		handleOpenCounter(player, counterIndex)
	end)

	-- Bersihkan task PC/Printer/QRIS & state inquiry jika pelanggan di meja kasir pergi karena kesal
	CustomerService.onCounterCustomerAborted(function(plotIndex: number, counterIndex: number, customerId: string)
		local key = getCounterKey(plotIndex, counterIndex)
		activePcTasks[key] = nil
		activePrintTasks[key] = nil
		activeQrisTokens[key] = nil
		customerTxStates[customerId] = nil
		local cState = getCounterPPOBState(plotIndex, counterIndex)
		if cState.activeInquiry and cState.activeInquiry.customerId == customerId then
			cState.activeInquiry = nil
			cState.inquiryIsWrongTarget = false
			cState.inquiryError = nil
			local owner = PlotService.getPlotOwner(plotIndex)
			if isRealPlayer(owner) then
				pushPPOBStateSync(owner, plotIndex, nil)
			end
		end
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
				"Loket ditutup sementara. Warga yang mengantre pamit pulang dengan tertib."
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

	-- Push StateSync otomatis saat gangguan berubah (+ matikan PC & Printer saat MCB_JEGLEK!), tray berubah, atau siklus bergeser
	DisruptionService.onDisruptionChanged(function(player: Player, plotIndex: number)
		if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
			clearPlotPPOBHardware(plotIndex)
			for cIdx = 1, 3 do
				PlotService.setPrinterVisualState(plotIndex, cIdx, "off")
			end
			pushPPOBStateSync(player, plotIndex, "MCB_JEGLEK")
		end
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

	-- Hubungkan callback payout WargaChat bila PhoneOrderService sudah tersedia
	task.defer(function()
		local phoneSvc = getPhoneOrderService()
		if phoneSvc and typeof(phoneSvc.setPayoutHandler) == "function" then
			phoneSvc.setPayoutHandler(function(player: Player, ord: any): (boolean, string?)
				local ok = TransactionService.settlePhoneOrderPayout(player, ord)
				return ok, if ok then nil else "Gagal memproses transfer WargaChat."
			end)
		end
	end)

	installStudioPPOBBridge()
end

return TransactionService
