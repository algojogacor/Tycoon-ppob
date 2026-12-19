--!strict
-- init.server.luau
-- Bootstrap terurut sisi Server untuk Tycoon Loket PPOB (Milestone 4: Polish, Monetization Draft, Seasonal Events & 6-Plot Stress).
-- Menginisialisasi AnalyticsService, DataService, EventService, MonetizationService, QuestService + seluruh service M2 berurutan (zero-cycle DAG),
-- menyambungkan onRebirthReset, mengelola satu pintu lifecycle PlayerAdded/PlayerRemoving,
-- dan menyediakan Studio-Only QA Test Bridge (_StudioTestBridge & _StudioQARemote) untuk verifikasi M3 & M4.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local DataTemplate = require(script.DataTemplate)
local AnalyticsService = require(script.AnalyticsService)
local DataService = require(script.DataService)
local DevFallbackBuilder = require(script.DevFallbackBuilder)
local PlotService = require(script.PlotService)
local WorldCycleService = require(script.WorldCycleService)
local EventService = require(script.EventService)
local MonetizationService = require(script.MonetizationService)
local MonetizationWorldService = require(script.MonetizationWorldService)
local EconomyService = require(script.EconomyService)
local QuestService = require(script.QuestService)
local DisruptionService = require(script.DisruptionService)
local CustomerService = require(script.CustomerService)
local EmployeeService = require(script.EmployeeService)
local TransactionService = require(script.TransactionService)
local StoryService = require(script.StoryService)
local PhoneOrderService = require(script.PhoneOrderService)
local OpeningService = require(script.OpeningService)
local InvitationService = require(script.InvitationService)
local SeatService = require(script.SeatService)
local NightSecurityService = require(script.NightSecurityService)
local BugReportService = require(script.BugReportService)

-- 1. Buat seluruh RemoteEvent dari kontrak secara sinkron sebelum pemain bergabung
local function setupRemotes(): Folder
	local existing = ReplicatedStorage:FindFirstChild(RemotesContract.FolderName)
	local folder: Folder
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = RemotesContract.FolderName
		folder.Parent = ReplicatedStorage
	end

	local function ensureRemote(name: string)
		if not folder:FindFirstChild(name) then
			local re = Instance.new("RemoteEvent")
			re.Name = name
			re.Parent = folder
		end
	end

	for _, remoteName in pairs(RemotesContract.ClientToServer) do
		ensureRemote(remoteName)
	end
	for _, remoteName in pairs(RemotesContract.ServerToClient) do
		ensureRemote(remoteName)
	end

	return folder
end

local remotesFolder = setupRemotes()

-- 2. Fallback greybox terisolasi (nonaktif di produksi; hanya aktif di Studio jika peta asli belum ada)
DevFallbackBuilder.ensureDevWorldIfNeeded()

-- 3. Inisialisasi AnalyticsService, DataService, EventService, MonetizationService, QuestService, dan seluruh service server secara berurutan (zero-cycle DAG)
AnalyticsService.init()
DataService.init()
DataService.bindToClose()
PlotService.init()
WorldCycleService.init(remotesFolder)
EventService.init(remotesFolder)
MonetizationService.init(remotesFolder)
MonetizationWorldService.init(remotesFolder)
EconomyService.init(remotesFolder)
QuestService.init(remotesFolder)
DisruptionService.init(remotesFolder)
CustomerService.init(remotesFolder)
EmployeeService.init(remotesFolder)
TransactionService.init(remotesFolder)
StoryService.init(remotesFolder)
PhoneOrderService.init(remotesFolder)
SeatService.init(remotesFolder)
NightSecurityService.init(remotesFolder)
BugReportService.init(remotesFolder)

-- Refresh 3D plot, karyawan, antrean, dan StateSync saat Rebirth berhasil
EconomyService.onRebirthReset(function(player: Player, plotIndexOrUpgrades: any, _nextRebirth: any)
	local plotIndex = if typeof(plotIndexOrUpgrades) == "number"
		then plotIndexOrUpgrades
		else PlotService.getPlayerPlotIndex(player)
	local data = EconomyService.getPlayerData(player)
	local newUpgrades = if typeof(plotIndexOrUpgrades) == "table"
		then plotIndexOrUpgrades
		elseif data then data.upgrades
		else nil

	if plotIndex then
		DisruptionService.clearAllDisruptions(plotIndex)
		CustomerService.clearPlotCustomers(plotIndex, 1.2)
		for cIdx = 1, 3 do
			PlotService.setCashTrayVisual(plotIndex, cIdx, 0)
			PlotService.setPrinterVisualState(plotIndex, cIdx, "ok")
		end
		if newUpgrades then
			PlotService.applyUpgrades(plotIndex, newUpgrades)
		end
		if data then
			PlotService.setPlotCustomLoketName(plotIndex, data.loketName)
		end
		EmployeeService.syncPlotEmployees(plotIndex, player)
		CustomerService.onUpgradesChanged(plotIndex)
	end
	TransactionService.syncPlayerState(player, plotIndex)
end)

-- Hubungkan RemoteEvent penamaan loket pemain (validasi + filter TextService 100% di server)
local function handleSetLoketNameRemote(player: Player, rawName: any)
	local ok, msg = EconomyService.setLoketName(player, rawName)
	if not ok and msg then
		EconomyService.sendToast(player, "warn", msg)
	end
end

local setLoketNameRemote = remotesFolder:FindFirstChild(RemotesContract.ClientToServer.RequestSetLoketName)
if setLoketNameRemote and setLoketNameRemote:IsA("RemoteEvent") then
	setLoketNameRemote.OnServerEvent:Connect(handleSetLoketNameRemote)
end

-- 4. Satu pintu siklus hidup pemain (menangani pemain yang sudah masuk di Studio maupun PlayerAdded/PlayerRemoving)
local initializedPlayers: { [Player]: boolean } = {}

local function registerPlotServices(plotIndex: number, player: Player)
	DisruptionService.registerPlot(plotIndex, player)
	CustomerService.registerPlot(plotIndex, player)
	EmployeeService.registerPlot(plotIndex, player)
end

local function unregisterPlotServices(plotIndex: number)
	EmployeeService.unregisterPlot(plotIndex)
	CustomerService.unregisterPlot(plotIndex)
	DisruptionService.unregisterPlot(plotIndex)
end

local function onPlayerAdded(player: Player)
	if initializedPlayers[player] or not player.Parent then
		return
	end
	initializedPlayers[player] = true

	local data = EconomyService.initPlayer(player)
	if not player.Parent or not initializedPlayers[player] then
		EconomyService.cleanupPlayer(player)
		return
	end
	AnalyticsService.logOnboardingStep(player, 1, "JoinServer")
	MonetizationService.initPlayer(player)
	QuestService.ensureDailyQuests(player)
	local plotIndex = PlotService.assignPlot(player, data.upgrades)
	if plotIndex then
		PlotService.setPlotCustomLoketName(plotIndex, data.loketName)
		registerPlotServices(plotIndex, player)
		MonetizationWorldService.mountPlotProps(plotIndex, player)
	end
	StoryService.initPlayer(player)
	PhoneOrderService.initPlayer(player)
	NightSecurityService.initPlayer(player)
	AnalyticsService.logCustom(player, "player_session_start", 1, {
		plotIndex = plotIndex or 0,
		rebirthCount = data.rebirthCount,
	})

	-- Sinkronisasi state awal lengkap (termasuk metadata M2 + M3 + M4) & snapshot antrean aktif
	task.defer(function()
		if not player.Parent or not initializedPlayers[player] then
			return
		end
		TransactionService.syncPlayerState(player, plotIndex)
		CustomerService.sendSnapshotToPlayer(player)
		if player:GetAttribute("OpeningStep") == 0 then
			EconomyService.sendToast(player, "info", "Selamat datang lagi! Loketmu siap dibuka.")
		end
	end)
end

local function onPlayerRemoving(player: Player)
	if not initializedPlayers[player] then
		return
	end
	initializedPlayers[player] = nil

	AnalyticsService.logCustom(player, "player_session_end", 1)

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		unregisterPlotServices(plotIndex)
	end
	TransactionService.cleanupPlayer(player)
	StoryService.cleanupPlayer(player)
	PhoneOrderService.cleanupPlayer(player)
	QuestService.cleanupPlayer(player)
	SeatService.cleanupPlayer(player)
	if plotIndex then
		NightSecurityService.onPlotReleased(plotIndex)
		MonetizationWorldService.clearPlotProps(plotIndex)
	end
	NightSecurityService.cleanupPlayer(player)
	BugReportService.cleanupPlayer(player)
	PlotService.releasePlot(player)
	MonetizationService.cleanupPlayer(player)
	EconomyService.cleanupPlayer(player)
	AnalyticsService.cleanupPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- 5. Studio-Only QA Test Bridge (TIDAK PERNAH aktif di server live/produksi!)
if RunService:IsStudio() then
	local existingBridge = ServerScriptService:FindFirstChild("_StudioTestBridge")
	if existingBridge then
		existingBridge:Destroy()
	end

	local function resolveTargetPlayer(rawPlayer: any): Player?
		if typeof(rawPlayer) == "Instance" and rawPlayer:IsA("Player") then
			return rawPlayer
		end
		return Players:GetPlayers()[1]
	end

	local function fireFXForTest(player: Player, kind: string, plotIndex: number, counterIndex: number, payload: { [string]: any })
		local fxRemote = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.FXTrigger)
		if fxRemote and fxRemote:IsA("RemoteEvent") then
			fxRemote:FireClient(player, {
				kind = kind,
				plotIndex = plotIndex,
				counterIndex = counterIndex,
				payload = payload,
			})
		end
	end

	local function snapshotSecurityState(player: Player): { [string]: any }
		local data = EconomyService.getPlayerData(player)
		local plotIndex = PlotService.getPlayerPlotIndex(player)
		if not data then
			return {}
		end

		local drawerSigParts: { string } = {}
		for _, denom in ipairs(DenominationsConfig.Values) do
			local k = tostring(denom)
			table.insert(drawerSigParts, k .. "=" .. tostring(data.drawerStock[k] or 0))
		end

		local upgKeys = {
			"sign_level",
			"pc_level",
			"printer_level",
			"ac_level",
			"seating_level",
			"drawer_level",
			"counter_unlock",
			"plot_expand",
			"hire_kasir",
			"qris_unlock",
			"router_backup",
			"stabilizer_listrik",
		}
		local upgAny: any = data.upgrades
		local upgSigParts: { string } = {}
		for _, uk in ipairs(upgKeys) do
			table.insert(upgSigParts, uk .. "=" .. tostring(upgAny[uk]))
		end

		local redeemedCount = 0
		for _, v in pairs(data.redeemedCodes) do
			if v == true then
				redeemedCount += 1
			end
		end

		local storyClaimedCount = 0
		local storyMap: any = (data :: any).storyQuestsClaimed
		if typeof(storyMap) == "table" then
			for _, v in pairs(storyMap) do
				if v == true then
					storyClaimedCount += 1
				end
			end
		end

		local dailyClaimedCount = 0
		for _, q in ipairs(data.dailyQuests) do
			if q.claimed == true then
				dailyClaimedCount += 1
			end
		end

		local receiptsAny: any = (data :: any).processedReceipts
		local processedReceiptsCount = if typeof(receiptsAny) == "table" then #receiptsAny else 0

		return {
			plotIndex = plotIndex or 0,
			loketName = data.loketName,
			cash = data.cash,
			depositBalance = (data :: any).depositBalance or 0,
			kasSetor = (data :: any).kasSetor or 0,
			hasPhoneWA = (data :: any).hasPhoneWA == true,
			lifetimeCommission = data.lifetimeCommission,
			reputation = data.reputation,
			rebirthCount = data.rebirthCount,
			dailyStreak = data.dailyStreak,
			lastDailyClaimAt = data.lastDailyClaimAt,
			goldenReceiptCount = QuestService.getGoldenReceiptCount(player),
			redeemedCount = redeemedCount,
			storyClaimedCount = storyClaimedCount,
			dailyClaimedCount = dailyClaimedCount,
			boostExpiresAt = data.boostExpiresAt or 0,
			processedReceiptsCount = processedReceiptsCount,
			drawerSig = table.concat(drawerSigParts, ","),
			upgSig = table.concat(upgSigParts, ","),
			musicMuted = data.settings.musicMuted,
			sfxMuted = data.settings.sfxMuted,
			lowGraphics = data.settings.lowGraphics,
		}
	end

	local clockHoldToken = 0
	local function setClockHold(targetClock: number?, targetDay: number?)
		clockHoldToken += 1
		local myToken = clockHoldToken
		if targetClock == nil then
			return
		end
		WorldCycleService.setClockTimeForTest(targetClock, targetDay)
		task.spawn(function()
			while clockHoldToken == myToken do
				task.wait(1.5)
				if clockHoldToken ~= myToken then
					break
				end
				WorldCycleService.setClockTimeForTest(targetClock, targetDay)
			end
		end)
	end

	local bridge = Instance.new("BindableFunction")
	bridge.Name = "_StudioTestBridge"
	bridge.OnInvoke = function(
		action: string,
		rawPlayer: any,
		arg1: any,
		arg2: any,
		arg3: any,
		arg4: any
	): (any, any)
		local hasExplicitPlayer = typeof(rawPlayer) == "Instance" and rawPlayer:IsA("Player")
		local pArg1 = if hasExplicitPlayer then arg1 else rawPlayer
		local pArg2 = if hasExplicitPlayer then arg2 else arg1
		local pArg3 = if hasExplicitPlayer then arg3 else arg2
		local pArg4 = if hasExplicitPlayer then arg4 else arg3

		if action == "setClockTime" then
			local targetClock = tonumber(pArg1)
			local targetDay = tonumber(pArg2)
			if not targetClock then
				return false, "clockTime harus berupa angka"
			end
			setClockHold(nil, nil)
			WorldCycleService.setClockTimeForTest(targetClock, targetDay)
			for _, pl in ipairs(Players:GetPlayers()) do
				local pIdx = PlotService.getPlayerPlotIndex(pl)
				if pIdx then
					TransactionService.syncPlayerState(pl, pIdx)
				end
			end
			return true, WorldCycleService.getSyncMetadata()

		elseif action == "holdClockTime" then
			if pArg1 == false or pArg1 == nil then
				setClockHold(nil, nil)
				return true, { holding = false, clockTime = WorldCycleService.getSyncMetadata().clockTime }
			end
			local targetClock = tonumber(pArg1)
			local targetDay = tonumber(pArg2)
			if not targetClock then
				return false, "clockTime harus berupa angka atau false"
			end
			setClockHold(targetClock, targetDay)
			for _, pl in ipairs(Players:GetPlayers()) do
				local pIdx = PlotService.getPlayerPlotIndex(pl)
				if pIdx then
					TransactionService.syncPlayerState(pl, pIdx)
				end
			end
			return true, { holding = true, clockTime = targetClock, dayIndex = targetDay }

		elseif action == "setActiveEvent" then
			if typeof(pArg1) ~= "string" or pArg1 == "" then
				return false, "eventId harus berupa string"
			end
			local durOpt = if pArg2 ~= nil then tonumber(pArg2) else nil
			local okEv, evPayload = EventService.setActiveEventForTest(pArg1, durOpt)
			if not okEv or not evPayload then
				return false, "eventId tidak dikenali: " .. tostring(pArg1)
			end
			for _, pl in ipairs(Players:GetPlayers()) do
				local pIdx = PlotService.getPlayerPlotIndex(pl)
				if pIdx then
					TransactionService.syncPlayerState(pl, pIdx)
				end
			end
			local evOut: { [string]: any } = table.clone(evPayload :: any)
			evOut.commissionMult = EventService.getCommissionMult()
			return true, evOut

		elseif action == "clearActiveEvent" then
			local okClear = EventService.clearActiveEventForTest()
			for _, pl in ipairs(Players:GetPlayers()) do
				local pIdx = PlotService.getPlayerPlotIndex(pl)
				if pIdx then
					TransactionService.syncPlayerState(pl, pIdx)
				end
			end
			return okClear, nil

		elseif action == "getActiveEvent" then
			local curEv = EventService.getActiveEvent()
			local mults = {
				billTrafficMult = EventService.getBillTrafficMult(),
				ewalletMult = EventService.getEwalletMult(),
				disruptionRateMult = EventService.getDisruptionRateMult(),
				tipMult = EventService.getTipMult(),
				commissionMult = EventService.getCommissionMult(),
			}
			if curEv then
				local evOut: { [string]: any } = table.clone(curEv :: any)
				evOut.commissionMult = mults.commissionMult
				return evOut, mults
			end
			return nil, mults

		elseif action == "getAnalyticsEvents" then
			local events = AnalyticsService.getRecentEventsForTest()
			return events, #events

		elseif action == "clearAnalyticsEvents" then
			AnalyticsService.clearEventsForTest()
			return true, 0

		elseif action == "teardownSyntheticPlots" then
			setClockHold(nil, nil)
			local cleaned = PlotService.teardownAllSyntheticPlotsForTest()
			for _, pl in ipairs(Players:GetPlayers()) do
				local pIdx = PlotService.getPlayerPlotIndex(pl)
				if pIdx then
					TransactionService.syncPlayerState(pl, pIdx)
				end
			end
			return true, {
				cleanedCount = cleaned,
				remainingEmployees = EmployeeService.getActiveEmployeeCount(),
			}
		end

		local player = resolveTargetPlayer(rawPlayer)
		if not player then
			return false, "tidak ada Player aktif"
		end

		if action == "getPlot" then
			return PlotService.getPlayerPlotIndex(player), nil

		elseif action == "reassignPlot" then
			local targetPlot = tonumber(arg1)
			if not targetPlot or targetPlot < 1 or targetPlot > 6 then
				return false, "targetPlot tidak valid"
			end
			local data = EconomyService.getPlayerData(player)
			if not data then
				return false, "data pemain belum siap"
			end
			local oldPlot = PlotService.getPlayerPlotIndex(player)
			if oldPlot then
				unregisterPlotServices(oldPlot)
				NightSecurityService.onPlotReleased(oldPlot)
				TransactionService.cleanupPlayer(player)
				PlotService.releasePlot(player)
			end
			local assigned = PlotService.assignPlot(player, data.upgrades, targetPlot)
			if not assigned then
				return false, "gagal klaim Plot_" .. tostring(targetPlot)
			end
			PlotService.setPlotCustomLoketName(assigned, data.loketName)
			registerPlotServices(assigned, player)
			NightSecurityService.onPlotAssigned(player, assigned)
			TransactionService.syncPlayerState(player, assigned)
			CustomerService.sendSnapshotToPlayer(player)
			return true, "loketName=" .. tostring(data.loketName)

		elseif action == "getState" then
			local data = EconomyService.getPlayerData(player)
			if not data then
				return nil, "data pemain belum siap"
			end
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			local meta = TransactionService.buildSyncMeta(player, plotIndex)
			local plotModel = if plotIndex then PlotService.getPlotModel(plotIndex) else nil
			local statusPlaque = if plotModel then plotModel:FindFirstChild("StatusPlaque", true) else nil
			local statusSignMode = if statusPlaque then statusPlaque:GetAttribute("StatusMode") else nil
			local graceStatus = if plotIndex then CustomerService.getPlotGraceStatusForTest(plotIndex) else nil
			local isRestMode = if plotIndex then PlotService.isRestMode(plotIndex) else false
			local activeCustomerCount = if plotIndex then CustomerService.getActiveCustomerCount(plotIndex) else 0
			local counterCustomers: { [string]: any } = {}
			if plotIndex then
				for cIdx = 1, 3 do
					local rec = CustomerService.getCounterCustomer(plotIndex, cIdx)
					if rec then
						counterCustomers[tostring(cIdx)] = {
							id = rec.id,
							archetypeId = rec.archetypeId,
							state = rec.state,
							serviceId = rec.order.serviceId,
							paymentMethod = rec.order.paymentMethod,
							totalBill = rec.order.totalBill,
							paidAmount = rec.order.paidAmount,
							expectedChange = rec.order.expectedChange,
							baseCommission = rec.order.baseCommission,
							isVIP = rec.order.isVIP == true,
							isFraud = rec.order.isFraud == true,
						}
					end
				end
			end
			return {
				schemaVersion = data.schemaVersion,
				storeName = DataService.getStoreName(),
				isUsingMock = DataService.isUsingMock(),
				plotIndex = plotIndex,
				loketName = data.loketName,
				gangName = if plotIndex then PlotService.getPlotGangName(plotIndex) else nil,
				cash = data.cash,
				depositBalance = (data :: any).depositBalance or 0,
				kasSetor = (data :: any).kasSetor or 0,
				hasPhoneWA = (data :: any).hasPhoneWA == true,
				lifetimeCommission = data.lifetimeCommission,
				reputation = data.reputation,
				rebirthCount = data.rebirthCount,
				rebirthMultiplier = meta.rebirthMultiplier,
				rebirthTitle = meta.rebirthTitle,
				nextRebirthCost = meta.nextRebirthCost,
				tutorialsCompleted = data.tutorialsCompleted,
				totalCustomersServed = meta.totalCustomersServed,
				permenUsedCount = data.permenUsedCount or 0,
				drawerStock = table.clone(data.drawerStock),
				upgrades = table.clone(data.upgrades :: any),
				pendingTrayCash = meta.pendingTrayCash,
				employeeTrayCash = meta.employeeTrayCash,
				activeEmployees = meta.activeEmployees,
				restMode = meta.restMode,
				isRestMode = isRestMode,
				hasOwnerEnteredLoket = if graceStatus then graceStatus.hasOwnerEnteredLoket else false,
				graceActive = if graceStatus then graceStatus.graceActive else false,
				statusSignMode = statusSignMode,
				activeCustomerCount = activeCustomerCount,
				disruptions = meta.disruptions,
				dayTimeLabel = meta.dayTimeLabel,
				clockTime = meta.clockTime,
				surgeInfo = meta.surgeInfo,
				dailyStreak = meta.dailyStreak,
				canClaimDaily = meta.canClaimDaily,
				dailyCooldownRemainingSec = meta.dailyCooldownRemainingSec,
				questDayKey = meta.questDayKey,
				dailyQuests = meta.dailyQuests,
				storyQuestsClaimed = meta.storyQuestsClaimed,
				redeemedCodes = meta.redeemedCodes,
				customerpedia = meta.customerpedia,
				goldenReceipts = meta.goldenReceipts,
				goldenReceiptCount = meta.goldenReceiptCount,
				goldenReceiptBonusMult = meta.goldenReceiptBonusMult,
				offlineEarningsLast = data.offlineEarningsLast or 0,
				boostExpiresAt = data.boostExpiresAt or 0,
				boostRemainingSec = MonetizationService.getBoostRemainingSec(player),
				ownedPasses = MonetizationService.getOwnedPasses(player),
				activeEvent = EventService.getActiveEvent(),
				effectiveEmployeeCap = EconomyService.getEffectiveEmployeeCap(player),
				effectiveEmployeeCount = EconomyService.getEffectiveEmployeeCount(player),
				vipArchetypeWeight = CustomerService.getArchetypeWeightForTest(player, "vip_juragan"),
				processedReceipts = if typeof((data :: any).processedReceipts) == "table"
					then table.clone((data :: any).processedReceipts)
					else {},
				pcProcessSec = ({ TransactionService.getEffectiveProcessDurations(player) })[1],
				printProcessSec = ({ TransactionService.getEffectiveProcessDurations(player) })[2],
				isVipLoket = if plotIndex and PlotService.getPlotModel(plotIndex)
					then PlotService.getPlotModel(plotIndex):GetAttribute("IsVIPLoket") == true
					else false,
				queueCount = if plotIndex then CustomerService.getQueueCount(plotIndex) else 0,
				counterCustomers = counterCustomers,
			}, nil

		elseif action == "setCash" then
			local data = EconomyService.getPlayerData(player)
			local amt = tonumber(arg1)
			if not data or not amt or amt ~= amt then
				return false, "argumen setCash tidak valid"
			end
			data.cash = math.max(0, math.floor(amt))
			EconomyService.refreshLeaderstats(player)
			TransactionService.syncPlayerState(player)
			return true, data.cash

		elseif action == "setRep" then
			local data = EconomyService.getPlayerData(player)
			local rep = tonumber(arg1)
			if not data or not rep or rep ~= rep then
				return false, "argumen setRep tidak valid"
			end
			data.reputation = math.max(0, math.floor(rep))
			TransactionService.syncPlayerState(player)
			return true, data.reputation

		elseif action == "setRebirthCount" then
			local data = EconomyService.getPlayerData(player)
			local reb = tonumber(arg1)
			if not data or not reb or reb ~= reb then
				return false, "argumen setRebirthCount tidak valid"
			end
			data.rebirthCount = math.max(0, math.floor(reb))
			EconomyService.refreshLeaderstats(player)
			TransactionService.syncPlayerState(player)
			return true, data.rebirthCount

		elseif action == "setTutorialsCompleted" then
			local data = EconomyService.getPlayerData(player)
			local count = tonumber(arg1)
			if not data or not count or count ~= count then
				return false, "argumen setTutorialsCompleted tidak valid"
			end
			data.tutorialsCompleted = math.max(0, math.floor(count))
			TransactionService.syncPlayerState(player)
			return true, data.tutorialsCompleted

		elseif action == "setDrawerStock" then
			local data = EconomyService.getPlayerData(player)
			if not data or typeof(arg1) ~= "table" then
				return false, "argumen setDrawerStock harus berupa tabel"
			end
			for _, denomVal in ipairs(DenominationsConfig.Values) do
				local key = tostring(denomVal)
				local rawQty = arg1[key] or arg1[denomVal]
				data.drawerStock[key] = if typeof(rawQty) == "number" and rawQty == rawQty
					then math.max(0, math.floor(rawQty))
					else 0
			end
			TransactionService.syncPlayerState(player)
			return true, table.clone(data.drawerStock)

		elseif action == "setUpgrade" then
			local data = EconomyService.getPlayerData(player)
			if not data or typeof(arg1) ~= "string" then
				return false, "upgradeId tidak valid"
			end
			local def = UpgradesConfig.getDefinition(arg1)
			local lv = tonumber(arg2)
			if not def or not lv or lv ~= lv then
				return false, "upgradeId/level tidak valid: " .. tostring(arg1)
			end
			local clamped = math.clamp(math.floor(lv), def.minLevel, def.maxLevel)
			local upgradesAny: any = data.upgrades
			upgradesAny[arg1] = clamped
			-- Sinkronkan juga alias legacy agar normalizeUpgrades tidak mengambil nilai lama yang lebih tinggi
			if arg1 == "drawer_level" then
				upgradesAny.cash_drawer_cap = clamped
			elseif arg1 == "hire_kasir" then
				upgradesAny.employee_count = clamped
				upgradesAny.employee_speed = 1 + clamped
			elseif arg1 == "router_backup" then
				upgradesAny.wifi_router = 1 + clamped
			end
			EconomyService.getPlayerData(player)
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if plotIndex then
				PlotService.applyUpgrades(plotIndex, data.upgrades)
				EmployeeService.syncPlotEmployees(plotIndex, player)
				CustomerService.onUpgradesChanged(plotIndex)
			end
			TransactionService.syncPlayerState(player, plotIndex)
			return true, clamped

		elseif action == "setRestMode" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if not plotIndex then
				return false, "pemain belum memiliki plot"
			end
			if typeof(pArg1) == "boolean" then
				PlotService.setRestMode(plotIndex, pArg1)
			else
				PlotService.toggleRestMode(player)
			end
			TransactionService.syncPlayerState(player, plotIndex)
			return true, PlotService.isRestMode(plotIndex)

		elseif action == "triggerDisruption" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if not plotIndex or typeof(arg1) ~= "string" then
				return false, "plotIndex atau kind tidak valid"
			end
			local cIdx = if typeof(arg2) == "number" then math.floor(arg2) else 1
			local ok = DisruptionService.triggerDisruption(plotIndex, arg1, cIdx)
			TransactionService.syncPlayerState(player, plotIndex)
			return ok, DisruptionService.getActiveDisruptions(plotIndex)

		elseif action == "clearDisruptions" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if not plotIndex then
				return false, "pemain belum memiliki plot"
			end
			DisruptionService.clearAllDisruptions(plotIndex)
			TransactionService.syncPlayerState(player, plotIndex)
			return true, nil

		elseif action == "spawnTestCustomer" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if not plotIndex then
				return false, "pemain belum memiliki plot"
			end
			local custPayload, err = CustomerService.spawnTestCustomer(plotIndex, arg1, arg2, arg3, arg4)
			if not custPayload then
				return false, err
			end
			return true, custPayload

		elseif action == "clearCustomers" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if not plotIndex then
				return false, "pemain belum memiliki plot"
			end
			CustomerService.clearPlotCustomers(plotIndex, tonumber(arg1))
			return true, nil

		elseif action == "setCustomerState" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if not plotIndex or typeof(arg1) ~= "string" or typeof(arg2) ~= "string" then
				return false, "argumen setCustomerState tidak valid"
			end
			CustomerService.setCustomerState(plotIndex, arg1, arg2 :: any)
			return true, arg2

		elseif action == "getTrayCash" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if not plotIndex then
				return 0, {}
			end
			local byCounter = EmployeeService.getTrayCashByCounter(plotIndex)
			if typeof(arg1) == "number" then
				return byCounter[tostring(math.floor(arg1))] or 0, byCounter
			end
			return EmployeeService.getTotalTrayCash(plotIndex), byCounter

		elseif action == "addTrayCash" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			local cIdx = tonumber(arg1) or 2
			local amt = tonumber(arg2) or 0
			if not plotIndex or amt <= 0 then
				return false, "argumen addTrayCash tidak valid"
			end
			EconomyService.addEmployeeTrayCash(player, cIdx, amt)
			local byCounter = EmployeeService.getTrayCashByCounter(plotIndex)
			PlotService.setCashTrayVisual(plotIndex, cIdx, byCounter[tostring(cIdx)] or 0)
			TransactionService.syncPlayerState(player, plotIndex)
			return true, EmployeeService.getTotalTrayCash(plotIndex)

		-- =====================================================================
		-- AKSI QA MILESTONE 3 + v1.1 RETENTION
		-- =====================================================================
		elseif action == "simulateDataRoundTrip" then
			local saveOk = DataService.savePlayer(player, false)
			local rtOk, rtData, rtErr = DataService.simulateRoundTripForTest(player)
			local memSnapshot = DataService.getInMemorySnapshot(player.UserId)

			-- Uji migrasi lossless SCHEMA_VERSION 1 -> 2 + sanitasi NaN/negatif
			local v1Input: { [string]: any }
			if typeof(arg1) == "table" then
				v1Input = table.clone(arg1)
			else
				v1Input = {
					schemaVersion = 1,
					loketName = "Loket Pusaka V1",
					cash = 543210,
					lifetimeCommission = 890000,
					reputation = 42,
					rebirthCount = 0,
					tutorialsCompleted = 9,
					permenUsedCount = -55, -- korup negatif -> harus tersanitasi jadi 0
					boostExpiresAt = 0 / 0, -- NaN -> harus tersanitasi jadi 0
					drawerStock = {
						["1000"] = 14,
						["2000"] = 9,
						["5000"] = 7,
						["10000"] = 4,
						["20000"] = 2,
						["50000"] = 1,
						["100000"] = 0,
					},
					upgrades = {
						sign_level = 3,
						pc_level = 4,
						printer_level = 2,
						cash_drawer_cap = 2, -- legacy M1 -> harus dimigrasikan ke drawer_level = 2
						employee_count = 1, -- legacy M1 -> harus dimigrasikan ke hire_kasir = 1
						qris_unlock = 1,
					},
				}
			end
			local migrated = DataTemplate.reconcile(v1Input)
			local v1Ok = migrated.schemaVersion == DataTemplate.SCHEMA_VERSION
				and migrated.loketName == "Loket Pusaka V1"
				and migrated.cash == 543210
				and migrated.reputation == 42
				and migrated.totalCustomersServed == 9
				and migrated.permenUsedCount == 0
				and migrated.boostExpiresAt == 0
				and typeof(migrated.upgrades) == "table"
				and migrated.upgrades.sign_level == 3
				and migrated.upgrades.pc_level == 4
				and migrated.upgrades.drawer_level == 2
				and migrated.upgrades.hire_kasir == 1
				and migrated.upgrades.qris_unlock == 1
				and typeof(migrated.customerpedia) == "table"
				and typeof(migrated.goldenReceipts) == "table"
				and typeof(migrated.storyQuestsClaimed) == "table"
				and typeof(migrated.redeemedCodes) == "table"

			if not rtOk then
				return false, rtErr or "simulateRoundTripForTest gagal"
			end
			return true, {
				saveOk = saveOk,
				roundTripOk = rtOk,
				roundTripped = rtData,
				snapshot = memSnapshot,
				storeName = DataService.getStoreName(),
				isUsingMock = DataService.isUsingMock(),
				serverJobId = DataService.getServerJobId(),
				v1MigrationOk = (if typeof(arg1) == "table" then migrated.schemaVersion == 2 else v1Ok),
				v1Migrated = migrated,
			}

		elseif action == "simulateOfflineEarnings" then
			local data = EconomyService.getPlayerData(player)
			local simSec = tonumber(arg1)
			if not data or not simSec or simSec ~= simSec then
				return false, "simulatedOfflineSec harus berupa angka valid"
			end
			local dryRun = (arg2 == true)
			if dryRun then
				local preview = EconomyService.computeOfflineEarnings(data, simSec)
				return true, preview
			end
			local applied = EconomyService.applyOfflineEarningsForTest(player, simSec)
			if not applied then
				return false, "applyOfflineEarningsForTest gagal"
			end
			TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
			return true, applied

		elseif action == "triggerRebirth" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			local ok, msg, newRebirthCount = EconomyService.handleRebirth(player)
			if not ok then
				TransactionService.syncPlayerState(player, plotIndex)
				return false, msg or "Rebirth ditolak"
			end
			local rebCount = newRebirthCount or 1
			fireFXForTest(player, "rebirth_completed", plotIndex or 1, 1, {
				rebirthCount = rebCount,
				title = EconomyService.getRebirthTitle(rebCount),
				multiplier = EconomyService.getRebirthMultiplier(rebCount),
			})
			local data = EconomyService.getPlayerData(player)
			return true, {
				message = msg,
				rebirthCount = rebCount,
				rebirthMultiplier = EconomyService.getRebirthMultiplier(rebCount),
				rebirthTitle = EconomyService.getRebirthTitle(rebCount),
				nextRebirthCost = EconomyService.nextRebirthCost(rebCount),
				cash = if data then data.cash else 0,
				upgrades = if data then table.clone(data.upgrades :: any) else {},
			}

		elseif action == "spawnVIP" then
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if not plotIndex then
				return false, "pemain belum memiliki plot"
			end
			if typeof(arg1) == "number" then
				local cIdx = math.clamp(math.floor(arg1), 1, 3)
				local payload, err = CustomerService.spawnTestCustomer(plotIndex, {
					archetypeId = "vip_juragan",
					isVIP = true,
					counterIndex = cIdx,
					immediate = (arg2 ~= false),
					replaceCounter = true,
					pauseAutoSpawnSec = 90,
				})
				if not payload then
					return false, err
				end
				return true, payload
			elseif typeof(arg1) == "table" then
				local opts = table.clone(arg1)
				opts.archetypeId = opts.archetypeId or "vip_juragan"
				opts.isVIP = true
				local payload, err = CustomerService.spawnTestCustomer(plotIndex, opts)
				if not payload then
					return false, err
				end
				return true, payload
			else
				local okVip, idOrErr = CustomerService.spawnVIPCustomer(plotIndex)
				if not okVip then
					return false, idOrErr
				end
				local matchedOrder: any = nil
				local matchedCounter: number? = nil
				for cIdx = 1, 3 do
					local rec = CustomerService.getCounterCustomer(plotIndex, cIdx)
					if rec and rec.id == idOrErr then
						matchedOrder = rec.order
						matchedCounter = cIdx
						break
					end
				end
				return true, {
					id = idOrErr,
					archetypeId = "vip_juragan",
					isVIP = true,
					counterIndex = matchedCounter,
					order = matchedOrder,
				}
			end

		elseif action == "unlockGoldenReceipt" then
			if typeof(arg1) ~= "string" or arg1 == "" then
				return false, "archetypeId harus string"
			end
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			local unlocked = QuestService.unlockGoldenReceipt(player, arg1, plotIndex, 1)
			TransactionService.syncPlayerState(player, plotIndex)
			return unlocked, {
				archetypeId = arg1,
				goldenReceiptCount = QuestService.getGoldenReceiptCount(player),
				goldenReceiptBonusMult = QuestService.getGoldenReceiptBonusMult(player),
			}

		elseif action == "claimDaily" then
			local ok, msg, payload = QuestService.claimDailyReward(player)
			TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
			return ok, if ok then (payload or msg) else msg

		elseif action == "claimQuest" then
			local ok, msg, payload = QuestService.claimQuest(player, arg1)
			TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
			return ok, if ok then (payload or msg) else msg

		elseif action == "redeemCode" then
			local ok, msg, payload = QuestService.redeemCode(player, arg1)
			TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
			return ok, if ok then (payload or msg) else msg

		elseif action == "recordTestTransaction" then
			if typeof(arg1) ~= "table" and typeof(arg1) ~= "string" then
				return false, "arg1 recordTestTransaction tidak valid"
			end
			QuestService.recordTransaction(player, arg1)
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			TransactionService.syncPlayerState(player, plotIndex)
			return true, QuestService.getClientPayload(player)

		elseif action == "setDailyQuestProgress" then
			local quests = QuestService.ensureDailyQuests(player)
			local targetQuest: any = nil
			if typeof(arg1) == "number" then
				targetQuest = quests[math.floor(arg1)]
			elseif typeof(arg1) == "string" then
				for _, q in ipairs(quests) do
					if q.questId == arg1 then
						targetQuest = q
						break
					end
				end
			end
			if not targetQuest then
				return false, "dailyQuest tidak ditemukan"
			end
			if typeof(arg2) == "number" and arg2 == arg2 then
				targetQuest.progress = math.clamp(math.floor(arg2), 0, targetQuest.target)
			else
				targetQuest.progress = targetQuest.target
			end
			if typeof(arg3) == "boolean" then
				targetQuest.claimed = arg3
			end
			TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
			return true, targetQuest.questId

		elseif action == "setDailyStreakState" then
			local data = EconomyService.getPlayerData(player)
			if not data then
				return false, "data pemain belum siap"
			end
			if typeof(arg1) == "number" and arg1 == arg1 then
				data.dailyStreak = math.max(0, math.floor(arg1))
			end
			if typeof(arg2) == "number" and arg2 == arg2 then
				data.lastDailyClaimAt = math.max(0, math.floor(arg2))
			end
			TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
			return true, {
				dailyStreak = data.dailyStreak,
				lastDailyClaimAt = data.lastDailyClaimAt,
			}

		elseif action == "setCustomerpediaState" then
			local data = EconomyService.getPlayerData(player)
			if not data or typeof(arg1) ~= "table" then
				return false, "arg1 harus tabel customerpedia"
			end
			local dataAny: any = data
			if typeof(dataAny.customerpedia) ~= "table" then
				dataAny.customerpedia = {}
			end
			if typeof(dataAny.goldenReceipts) ~= "table" then
				dataAny.goldenReceipts = {}
			end
			for archId, spec in pairs(arg1) do
				if typeof(archId) == "string" and CustomersConfig.getArchetype(archId) ~= nil and typeof(spec) == "table" then
					local served = math.max(0, math.floor(tonumber(spec.servedCount) or 0))
					local isGold = spec.goldenUnlocked == true
					dataAny.customerpedia[archId] = {
						unlocked = (spec.unlocked ~= false) and (served > 0 or isGold or spec.unlocked == true),
						servedCount = served,
						manualIdpelCount = math.max(0, math.floor(tonumber(spec.manualIdpelCount) or 0)),
						goldenUnlocked = isGold,
						firstSeenAt = os.time(),
					}
					if isGold then
						dataAny.goldenReceipts[archId] = true
					else
						dataAny.goldenReceipts[archId] = nil
					end
				end
			end
			local goldCount = 0
			for _, v in pairs(dataAny.goldenReceipts) do
				if v == true then
					goldCount += 1
				end
			end
			dataAny.goldenReceiptCount = goldCount
			TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
			return true, {
				goldenReceiptCount = goldCount,
				goldenReceiptBonusMult = QuestService.getGoldenReceiptBonusMult(player),
			}

		elseif action == "evaluateOrderPayoutForTest" then
			local data = EconomyService.getPlayerData(player)
			if not data then
				return false, "data pemain belum siap"
			end
			local svcId = if typeof(arg1) == "string" and TransactionsConfig.Services[arg1] then arg1 else "token_listrik"
			local isVip = (arg2 == true)
			local svcCfg = TransactionsConfig.Services[svcId]
			local unitAmt = svcCfg.unitAmounts[1]
			local vipCommMult = CustomersConfig.VIPCommissionMult or 3.0
			local vipTipMult = CustomersConfig.VIPTipMult or 2.5

			local savedCash = data.cash
			local savedLifetime = data.lifetimeCommission
			local savedRep = data.reputation
			local savedTut = data.tutorialsCompleted

			local testOrder: any = {
				serviceId = svcId,
				idpel = "54123456789",
				billCount = 1,
				unitAmount = unitAmt,
				totalBill = unitAmt,
				baseCommission = math.floor(svcCfg.commissionPerUnit * (if isVip then vipCommMult else 1.0)),
				paymentMethod = "cash",
				paidAmount = unitAmt,
				expectedChange = 0,
				isVIP = isVip,
				isFraud = false,
			}
			local archTip = if isVip then vipTipMult else 1.0
			local breakdown = EconomyService.awardTransactionReward(
				player,
				testOrder,
				1.0,
				archTip,
				false,
				true,
				0,
				1.0
			)

			-- Pulihkan saldo & statistik agar evaluasi ini murni tanpa efek samping!
			data.cash = savedCash
			data.lifetimeCommission = savedLifetime
			data.reputation = savedRep
			data.tutorialsCompleted = savedTut
			EconomyService.refreshLeaderstats(player)

			return true, {
				baseCommission = testOrder.baseCommission,
				commission = breakdown.commission,
				tip = breakdown.tip,
				totalCashEarned = breakdown.totalCashEarned,
				reputationGain = breakdown.reputationGain,
				vipCommMult = vipCommMult,
				vipTipMult = vipTipMult,
				rebirthMultiplier = EconomyService.getRebirthMultiplier(data.rebirthCount),
				goldenReceiptBonusMult = EconomyService.getGoldenReceiptBonusMult(player),
			}

		elseif action == "fuzzAll18Remotes" then
			local data = EconomyService.getPlayerData(player)
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if not data or not plotIndex then
				return false, "data/plot pemain belum siap untuk fuzzing"
			end

			-- Pastikan state terkunci aman sebelum adversarial fuzzing:
			-- 1) cash < nextRebirthCost agar RequestRebirth() tanpa argumen juga wajib ditolak
			-- 2) lastDailyClaimAt baru saja diklaim (< 20 jam) agar RequestClaimDailyReward() wajib ditolak
			-- 3) pendingTrayCash kosong & tidak ada pelanggan/gangguan aktif
			-- 4) aktifkan cooldown custom name lalu kunci nama preset agar "hack" pada RequestSetLoketName ditolak deterministik
			DisruptionService.clearAllDisruptions(plotIndex)
			CustomerService.clearPlotCustomers(plotIndex, 60)
			data.pendingTrayCash = { ["1"] = 0, ["2"] = 0, ["3"] = 0 }
			for cIdx = 1, 3 do
				PlotService.setCashTrayVisual(plotIndex, cIdx, 0)
			end
			local safePreCash = math.min(math.max(25000, data.cash), EconomyService.nextRebirthCost(data.rebirthCount) - 50000)
			data.cash = safePreCash
			if (os.time() - (data.lastDailyClaimAt or 0)) >= 3600 then
				data.lastDailyClaimAt = os.time()
			end
			pcall(EconomyService.setLoketName, player, "Uji Filter Fuzz")
			pcall(EconomyService.setLoketName, player, "Loket Mandiri Jaya")

			-- Tempatkan karakter di Bundaran Tengah (> 22 studs dari ExchangePoints & di luar meja kasir)
			if player.Character then
				player.Character:PivotTo(CFrame.new(0, 5, 0))
			end

			local beforeSnap = snapshotSecurityState(player)

			local remoteNames: { string } = {}
			for _, rName in pairs(RemotesContract.ClientToServer) do
				table.insert(remoteNames, rName)
			end
			table.sort(remoteNames)

			local nanVal = 0 / 0
			local infVal = math.huge
			local negInfVal = -math.huge
			local hugeStr = string.rep("HACK_PAYLOAD_", 40)
			local nestedTbl: any = { nested = { 1, 2, 3 }, ["1000"] = -999999, pointId = "hack", bad = nanVal }
			local mixedTbl: any = { [1] = "x", ["key"] = { deep = { a = infVal } } }

			-- 12 vektor input berbahaya mencakup seluruh syarat spesifikasi + kombinasi multi-argumen & cross-plot
			local vectors: { { any } } = {
				{ n = 1, [1] = nil },
				{ n = 1, [1] = nanVal },
				{ n = 1, [1] = infVal },
				{ n = 1, [1] = negInfVal },
				{ n = 1, [1] = -999999 },
				{ n = 1, [1] = "hack" },
				{ n = 1, [1] = nestedTbl },
				{ n = 1, [1] = 999 },
				{ n = 2, [1] = 1, [2] = nanVal },
				{ n = 2, [1] = 1, [2] = nestedTbl },
				{ n = 4, [1] = 999, [2] = "hack", [3] = -999999, [4] = mixedTbl },
				{ n = 2, [1] = hugeStr, [2] = "hack" },
			}

			local runtimeErrors: { string } = {}
			local totalCalls = 0

			for _, rName in ipairs(remoteNames) do
				for vIdx, vec in ipairs(vectors) do
					totalCalls += 1
					if rName == RemotesContract.ClientToServer.RequestSetLoketName then
						local okCall, errCall = pcall(function()
							handleSetLoketNameRemote(player, vec[1])
						end)
						if not okCall then
							table.insert(runtimeErrors, string.format("%s[vec#%d]: %s", rName, vIdx, tostring(errCall)))
						end
					elseif rName == RemotesContract.ClientToServer.RequestSeatAction then
						local okSeat, errSeat = SeatService.dispatchForTest(
							player,
							true,
							table.unpack(vec, 1, vec.n)
						)
						if not okSeat then
							table.insert(runtimeErrors, string.format("%s[vec#%d]: %s", rName, vIdx, tostring(errSeat)))
						end
					elseif rName == RemotesContract.ClientToServer.RequestStoryAction then
						local okStory, errStory = StoryService.dispatchForTest(
							player,
							true,
							table.unpack(vec, 1, vec.n)
						)
						if not okStory then
							table.insert(runtimeErrors, string.format("%s[vec#%d]: %s", rName, vIdx, tostring(errStory)))
						end
					elseif rName == RemotesContract.ClientToServer.RequestOpeningStep then
						local okOpen, errOpen = OpeningService.dispatchForTest(
							player,
							true,
							table.unpack(vec, 1, vec.n)
						)
						if not okOpen then
							table.insert(runtimeErrors, string.format("%s[vec#%d]: %s", rName, vIdx, tostring(errOpen)))
						end
					elseif rName == RemotesContract.ClientToServer.RequestInvite then
						local okInv, errInv = InvitationService.dispatchForTest(
							player,
							true,
							table.unpack(vec, 1, vec.n)
						)
						if not okInv then
							table.insert(runtimeErrors, string.format("%s[vec#%d]: %s", rName, vIdx, tostring(errInv)))
						end
					elseif rName == RemotesContract.ClientToServer.RequestPhoneAction then
						local okPhone, errPhone = PhoneOrderService.dispatchForTest(
							player,
							true,
							table.unpack(vec, 1, vec.n)
						)
						if not okPhone then
							table.insert(runtimeErrors, string.format("%s[vec#%d]: %s", rName, vIdx, tostring(errPhone)))
						end
					elseif rName == RemotesContract.ClientToServer.RequestNightAction then
						local okNight, errNight = NightSecurityService.dispatchForTest(
							player,
							true,
							table.unpack(vec, 1, vec.n)
						)
						if not okNight then
							table.insert(runtimeErrors, string.format("%s[vec#%d]: %s", rName, vIdx, tostring(errNight)))
						end
					elseif rName == RemotesContract.ClientToServer.RequestBugReportAction then
						local okBug, errBug = BugReportService.dispatchForTest(
							player,
							true,
							table.unpack(vec, 1, vec.n)
						)
						if not okBug then
							table.insert(runtimeErrors, string.format("%s[vec#%d]: %s", rName, vIdx, tostring(errBug)))
						end
					else
						local okDisp, errDisp = TransactionService.dispatchRemoteForTest(
							rName,
							player,
							true, -- reset rate-limit agar SETIAP vektor jahat benar-benar masuk ke logika validasi!
							table.unpack(vec, 1, vec.n)
						)
						if not okDisp then
							table.insert(runtimeErrors, string.format("%s[vec#%d]: %s", rName, vIdx, tostring(errDisp)))
						end
					end
				end

				-- Uji juga burst anti-spam tanpa resetRateLimit
				totalCalls += 1
				if rName == RemotesContract.ClientToServer.RequestSetLoketName then
					pcall(handleSetLoketNameRemote, player, "!!!")
				elseif rName == RemotesContract.ClientToServer.RequestSeatAction then
					local okSeatBurst, errSeatBurst = SeatService.dispatchForTest(player, false, "hack", 999)
					if not okSeatBurst then
						table.insert(runtimeErrors, string.format("%s[burst]: %s", rName, tostring(errSeatBurst)))
					end
				elseif rName == RemotesContract.ClientToServer.RequestStoryAction then
					local okStoryBurst, errStoryBurst = StoryService.dispatchForTest(player, false, "hack", 999)
					if not okStoryBurst then
						table.insert(runtimeErrors, string.format("%s[burst]: %s", rName, tostring(errStoryBurst)))
					end
				elseif rName == RemotesContract.ClientToServer.RequestOpeningStep then
					local okOpenBurst, errOpenBurst = OpeningService.dispatchForTest(player, false, "hack", 999)
					if not okOpenBurst then
						table.insert(runtimeErrors, string.format("%s[burst]: %s", rName, tostring(errOpenBurst)))
					end
				elseif rName == RemotesContract.ClientToServer.RequestInvite then
					local okInvBurst, errInvBurst = InvitationService.dispatchForTest(player, false, "hack", 999)
					if not okInvBurst then
						table.insert(runtimeErrors, string.format("%s[burst]: %s", rName, tostring(errInvBurst)))
					end
				elseif rName == RemotesContract.ClientToServer.RequestPhoneAction then
					local okPhoneBurst, errPhoneBurst = PhoneOrderService.dispatchForTest(player, false, { action = "send_receipt_photo", orderId = "fake" })
					if not okPhoneBurst then
						table.insert(runtimeErrors, string.format("%s[burst]: %s", rName, tostring(errPhoneBurst)))
					end
				elseif rName == RemotesContract.ClientToServer.RequestNightAction then
					local okNightBurst, errNightBurst = NightSecurityService.dispatchForTest(player, false, { action = "sleep", forceOpenDoorSleep = true })
					if not okNightBurst then
						table.insert(runtimeErrors, string.format("%s[burst]: %s", rName, tostring(errNightBurst)))
					end
				elseif rName == RemotesContract.ClientToServer.RequestBugReportAction then
					local okBugBurst, errBugBurst = BugReportService.dispatchForTest(player, false, { action = "submit", category = "invalid", message = "" })
					if not okBugBurst then
						table.insert(runtimeErrors, string.format("%s[burst]: %s", rName, tostring(errBugBurst)))
					end
				else
					local okBurst, errBurst = TransactionService.dispatchRemoteForTest(rName, player, false, "hack", 999)
					if not okBurst then
						table.insert(runtimeErrors, string.format("%s[burst]: %s", rName, tostring(errBurst)))
					end
				end
			end

			local afterSnap = snapshotSecurityState(player)
			local mutations: { string } = {}
			for k, beforeVal in pairs(beforeSnap) do
				local afterVal = afterSnap[k]
				if afterVal ~= beforeVal then
					table.insert(
						mutations,
						string.format("%s mutated: before=%s after=%s", tostring(k), tostring(beforeVal), tostring(afterVal))
					)
				end
			end

			PlotService.setRestMode(plotIndex, false)
			TransactionService.syncPlayerState(player, plotIndex)
			local passed = (#remoteNames >= 18) and (#runtimeErrors == 0) and (#mutations == 0)
			return passed, {
				passed = passed,
				remotesTested = #remoteNames,
				totalInvocations = totalCalls,
				errors = runtimeErrors,
				mutations = mutations,
			}

		elseif action == "resetM3StateForQA" or action == "resetM4StateForQA" then
			setClockHold(nil, nil)
			local data = EconomyService.getPlayerData(player)
			if not data then
				return false, "data pemain belum siap"
			end
			local opts: { [string]: any } = if typeof(pArg1) == "table" then pArg1 else {}

			if opts.keepSyntheticPlots ~= true then
				PlotService.teardownAllSyntheticPlotsForTest()
			end
			if opts.keepEvent ~= true then
				EventService.clearActiveEventForTest()
			end
			if opts.keepPasses ~= true then
				for _, passKey in ipairs({
					"starter_juragan",
					"rolling_auto",
					"auto_collect",
					"fast_process_2x",
					"tarif_premium",
					"vip_loket",
					"cos_rolling_colors",
					"cos_seragam_pack",
					"cos_papan_neon",
				}) do
					MonetizationService.setDraftPassForTest(player, passKey, false)
				end
			end

			-- Pastikan pemain berada di Plot_1 untuk konsistensi QA & screenshot
			local curPlot = PlotService.getPlayerPlotIndex(player)
			if curPlot ~= 1 then
				if curPlot then
					unregisterPlotServices(curPlot)
					TransactionService.cleanupPlayer(player)
					PlotService.releasePlot(player)
				end
				local assigned = PlotService.assignPlot(player, DataTemplate.createDefaultUpgrades(), 1)
				if assigned then
					registerPlotServices(assigned, player)
					curPlot = assigned
				end
			end
			local plotIndex = curPlot or 1

			DisruptionService.clearAllDisruptions(plotIndex)
			PlotService.setRestMode(plotIndex, false)
			CustomerService.clearPlotCustomers(plotIndex, tonumber(opts.pauseSpawnSec) or 90)
			QuestService.cleanupPlayer(player)

			local fresh = DataTemplate.createDefault()
			local dataAny: any = data
			for k, v in pairs(fresh) do
				dataAny[k] = v
			end
			data.loketName = if typeof(opts.loketName) == "string" then opts.loketName else "Loket Mandiri Jaya"
			data.cash = if typeof(opts.cash) == "number" then math.max(0, math.floor(opts.cash)) else 0
			data.lifetimeCommission = data.cash
			data.reputation = if typeof(opts.reputation) == "number" then math.max(0, math.floor(opts.reputation)) else 25
			data.rebirthCount = if typeof(opts.rebirthCount) == "number" then math.max(0, math.floor(opts.rebirthCount)) else 0
			data.tutorialsCompleted = if typeof(opts.tutorialsCompleted) == "number" then math.max(0, math.floor(opts.tutorialsCompleted)) else 3
			data.totalCustomersServed = if typeof(opts.totalCustomersServed) == "number"
				then math.max(0, math.floor(opts.totalCustomersServed))
				else data.tutorialsCompleted
			if opts.prologueDone == true and typeof(dataAny.storyProgress) == "table" then
				dataAny.storyProgress.prologueDone = true
			end
			if opts.resetLearning == true or data.totalCustomersServed == 0 then
				EconomyService.resetLearningStateForTest(player, opts.masterAllLearning == true)
			elseif opts.masterAllLearning == true then
				EconomyService.resetLearningStateForTest(player, true)
			else
				EconomyService.getLearningState(player)
			end
			data.boostExpiresAt = 0
			dataAny.processedReceipts = {}
			dataAny.processedReceiptIds = {}

			QuestService.ensureDailyQuests(player)
			EconomyService.setPlayerMeta(player, {
				employeeTrayCash = 0,
				pendingTrayCash = { ["1"] = 0, ["2"] = 0, ["3"] = 0 },
				activeEmployees = 0,
				offlineEarningsInfo = {
					amount = 0,
					offlineSeconds = 0,
					cappedSeconds = 0,
					employeeCount = 0,
					rebirthMultiplier = EconomyService.getRebirthMultiplier(data.rebirthCount),
					timestamp = os.time(),
				},
			})

			for cIdx = 1, 3 do
				PlotService.setCashTrayVisual(plotIndex, cIdx, 0)
				PlotService.setPrinterVisualState(plotIndex, cIdx, "ok")
			end
			PlotService.setPlotCustomLoketName(plotIndex, data.loketName)
			PlotService.applyUpgrades(plotIndex, data.upgrades)
			EmployeeService.syncPlotEmployees(plotIndex, player)
			CustomerService.onUpgradesChanged(plotIndex)
			EconomyService.refreshLeaderstats(player)
			TransactionService.syncPlayerState(player, plotIndex)
			CustomerService.sendSnapshotToPlayer(player)

			return true, {
				plotIndex = plotIndex,
				loketName = data.loketName,
				cash = data.cash,
				reputation = data.reputation,
				rebirthCount = data.rebirthCount,
			}

		-- =====================================================================
		-- AKSI QA MILESTONE 4 (MONETISASI DRAFT, RECEIPT IDEMPOTEN, 6-PLOT STRESS)
		-- =====================================================================
		elseif action == "setDraftPass" then
			if typeof(pArg1) ~= "string" or pArg1 == "" then
				return false, "passKey harus berupa string"
			end
			local nextOwned = if pArg2 == nil then true else (pArg2 == true)
			local okPass = MonetizationService.setDraftPassForTest(player, pArg1, nextOwned)
			if not okPass then
				return false, "passKey tidak dikenali: " .. tostring(pArg1)
			end
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			if plotIndex then
				EmployeeService.syncPlotEmployees(plotIndex, player)
				CustomerService.onUpgradesChanged(plotIndex)
			end
			TransactionService.syncPlayerState(player, plotIndex)
			return true, MonetizationService.getOwnedPasses(player)

		elseif action == "setBoostRemaining" then
			local data = EconomyService.getPlayerData(player)
			local sec = tonumber(pArg1)
			if not data or not sec or sec ~= sec then
				return false, "seconds harus berupa angka valid"
			end
			local cleanSec = math.max(0, math.floor(sec))
			data.boostExpiresAt = if cleanSec > 0 then (os.time() + cleanSec) else 0
			TransactionService.syncPlayerState(player, PlotService.getPlayerPlotIndex(player))
			return true, MonetizationService.getBoostRemainingSec(player)

		elseif action == "triggerDraftPrompt" then
			if typeof(pArg1) ~= "string" or pArg1 == "" then
				return false, "itemKey harus berupa string"
			end
			local viaRemote = (pArg2 == true)
			if viaRemote then
				local payloadKey = if string.sub(pArg1, 1, 6) == "draft:" then pArg1 else ("draft:" .. pArg1)
				local okDisp, errDisp = TransactionService.dispatchRemoteForTest(
					RemotesContract.ClientToServer.RequestBuyUpgrade,
					player,
					true,
					payloadKey
				)
				return okDisp, errDisp
			end
			local okDraft, draftMsg = MonetizationService.handleDraftAction(player, pArg1)
			return okDraft, draftMsg

		elseif action == "simulateProcessReceipt" then
			local receiptInfo: { [string]: any }
			if typeof(pArg1) == "table" then
				receiptInfo = table.clone(pArg1)
				if receiptInfo.PlayerId == nil then
					receiptInfo.PlayerId = player.UserId
				end
				if receiptInfo.player == nil then
					receiptInfo.player = player
				end
			elseif typeof(pArg1) == "string" and pArg1 ~= "" then
				local purchaseId = if typeof(pArg2) == "string" and pArg2 ~= ""
					then pArg2
					elseif typeof(pArg2) == "number" then tostring(math.floor(pArg2))
					else ("qa_receipt_" .. pArg1 .. "_" .. tostring(math.floor(os.clock() * 1000)))
				receiptInfo = {
					PlayerId = player.UserId,
					player = player,
					ProductId = 0,
					productKey = pArg1,
					PurchaseId = purchaseId,
				}
			else
				return false, "argumen simulateProcessReceipt tidak valid"
			end

			local decision = MonetizationService.simulateProcessReceiptForTest(receiptInfo)
			local data = EconomyService.getPlayerData(player)
			local receiptsAny: any = if data then (data :: any).processedReceipts else nil
			local receiptsList: { string } = if typeof(receiptsAny) == "table" then receiptsAny else {}
			local rawPid = tostring(receiptInfo.PurchaseId or "")
			local granted = (decision == Enum.ProductPurchaseDecision.PurchaseGranted)
			return granted, {
				decision = decision.Name,
				granted = granted,
				cash = if data then data.cash else 0,
				lifetimeCommission = if data then data.lifetimeCommission else 0,
				boostRemainingSec = MonetizationService.getBoostRemainingSec(player),
				processedReceiptsCount = #receiptsList,
				purchaseIdRecorded = (rawPid ~= "" and table.find(receiptsList, rawPid) ~= nil),
			}

		elseif action == "activateSyntheticPlots" then
			local opts: { [string]: any } = if typeof(pArg1) == "table" then pArg1 else {}
			local syntheticNames: { [number]: string } = {
				[1] = "Loket Mandiri Jaya",
				[2] = "Loket Sumber Rejeki",
				[3] = "Kios Pulsa Rakyat",
				[4] = "Loket Amanah",
				[5] = "PPOB Sahabat Warga",
				[6] = "Loket Berkah",
			}
			local nonFraudArchetypes: { string } = {
				"ibu_token",
				"bapak_tagihan",
				"karyawan_qris",
				"pedagang_pasar",
				"mahasiswa_skripsi",
				"nenek_santai",
			}

			local activated: { { [string]: any } } = {}
			local initialCustCount = if typeof(opts.initialCustomers) == "number"
				then math.clamp(math.floor(opts.initialCustomers), 1, 6)
				else 4
			local useExtraEmp = (opts.extraEmployee ~= false)
			local fastEquip = (opts.fastEquip ~= false)

			for idx = 1, 6 do
				local curOwner = PlotService.getPlotOwner(idx)
				local isHumanPlot = typeof(curOwner) == "Instance" and curOwner:IsA("Player")
				if not isHumanPlot then
					local presetTier = ((idx - 1) % 2) + 1 -- variasikan cabang Lv.1 (2 meja) & Lv.2 (3 meja)
					local counterLv = presetTier + 1
					local hireLv = presetTier
					local plotOpts: { [string]: any } = {
						loketName = syntheticNames[idx] or ("Loket Warga " .. tostring(idx)),
						displayName = "Juragan " .. PlotService.getPlotGangName(idx),
						cash = 180000 + idx * 15000,
						reputation = 35 + idx * 4,
						tutorialsCompleted = 8,
						vipLoket = (idx % 2 == 0),
						autoCollect = (opts.autoCollect ~= false),
						extraEmployee = useExtraEmp,
						initialCustomers = 0, -- kita spawn terstruktur di bawah agar non-fraud & langsung aktif di meja!
						upgrades = {
							plot_expand = presetTier,
							counter_unlock = counterLv,
							hire_kasir = hireLv,
							sign_level = math.clamp(1 + presetTier, 2, 4),
							pc_level = if fastEquip then 5 else math.clamp(2 + presetTier, 2, 5),
							printer_level = if fastEquip then 5 else math.clamp(2 + presetTier, 2, 5),
							ac_level = math.clamp(presetTier + 1, 1, 3),
							seating_level = math.clamp(presetTier + 1, 2, 3),
							drawer_level = 3,
							qris_unlock = 1,
							router_backup = idx % 2,
							stabilizer_listrik = (idx + 1) % 2,
						},
					}
					local okAct, infoAct = PlotService.activateSyntheticPlotForTest(idx, plotOpts)
					if okAct and typeof(infoAct) == "table" then
						local spawnedForPlot = 0
						for cNum = 1, initialCustCount do
							local archId = nonFraudArchetypes[((idx + cNum - 2) % #nonFraudArchetypes) + 1]
							local targetCIdx: number? = if cNum <= counterLv then cNum else nil
							local cPayload = CustomerService.spawnTestCustomer(idx, {
								archetypeId = archId,
								counterIndex = targetCIdx,
								immediate = (targetCIdx ~= nil),
								replaceCounter = false,
								pauseAutoSpawnSec = if opts.pauseAutoSpawnSec then tonumber(opts.pauseAutoSpawnSec) else 4.0,
							})
							if cPayload then
								spawnedForPlot += 1
							end
						end
						infoAct.spawnedCustomers = spawnedForPlot
						infoAct.activeEmployees = EmployeeService.getActiveEmployeeCount(idx)
						table.insert(activated, infoAct)
					end
				end
			end

			if opts.withDisruptions == true then
				if PlotService.getPlotOwner(3) ~= player then
					DisruptionService.triggerDisruption(3, "ROUTER_DOWN", 1)
				end
				if PlotService.getPlotOwner(4) ~= player then
					DisruptionService.triggerDisruption(4, "PRINTER_JAMMED", 3)
				end
			end

			for _, pl in ipairs(Players:GetPlayers()) do
				CustomerService.sendSnapshotToPlayer(pl)
			end

			return true, {
				activatedCount = #activated,
				plots = activated,
				totalActiveEmployees = EmployeeService.getActiveEmployeeCount(),
			}

		elseif action == "getSixPlotsStatus" then
			local plotsReport: { [string]: any } = {}
			local activePlotCount = 0
			local totalCustomersAll = 0
			local totalEmployeesAll = 0

			for idx = 1, 6 do
				local plotModel = PlotService.getPlotModel(idx)
				local owner = PlotService.getPlotOwner(idx)
				local ownerUserId = if plotModel then (tonumber(plotModel:GetAttribute("OwnerUserId")) or 0) else 0
				local isSynth = if plotModel then (plotModel:GetAttribute("IsSyntheticOwner") == true) else false
				local ownerData = if owner then EconomyService.getPlayerData(owner) else nil
				local qCount = CustomerService.getQueueCount(idx)
				local cCustCount = 0
				local counterAttrEmployees = 0
				for cIdx = 1, 3 do
					if CustomerService.getCounterCustomer(idx, cIdx) ~= nil then
						cCustCount += 1
					end
					local cFolder = PlotService.getCounterFolder(idx, cIdx)
					if cFolder and cFolder:GetAttribute("HasEmployee") == true then
						counterAttrEmployees += 1
					end
				end
				local empCount = EmployeeService.getActiveEmployeeCount(idx)
				local trayCash = EmployeeService.getTotalTrayCash(idx)
				local disruptions = DisruptionService.getActiveDisruptions(idx)
				local disruptCount = 0
				for _ in pairs(disruptions) do
					disruptCount += 1
				end

				if ownerUserId ~= 0 then
					activePlotCount += 1
				end
				local plotTotalCust = qCount + cCustCount
				totalCustomersAll += plotTotalCust
				totalEmployeesAll += empCount

				plotsReport[tostring(idx)] = {
					plotIndex = idx,
					ownerUserId = ownerUserId,
					isSynthetic = isSynth,
					loketName = PlotService.getPlotCustomLoketName(idx),
					gangName = PlotService.getPlotGangName(idx),
					cash = if ownerData then ownerData.cash else 0,
					lifetimeCommission = if ownerData then ownerData.lifetimeCommission else 0,
					reputation = if ownerData then ownerData.reputation else 0,
					trayCash = trayCash,
					queueCount = qCount,
					counterCustomerCount = cCustCount,
					totalCustomers = plotTotalCust,
					activeEmployees = empCount,
					counterAttrEmployees = counterAttrEmployees,
					disruptionCount = disruptCount,
				}
			end

			return true, {
				activePlotCount = activePlotCount,
				totalCustomersAll = totalCustomersAll,
				totalEmployeesAll = totalEmployeesAll,
				plots = plotsReport,
			}
		end

		return false, "unknown action: " .. tostring(action)
	end
	bridge.Parent = ServerScriptService

	-- Forwarder Studio-Only untuk m2/m3_client_verify.luau & stage_m3_shot_1..5.luau (TIDAK PERNAH ada di produksi!)
	local existingQaRemote = ReplicatedStorage:FindFirstChild("_StudioQARemote")
	if existingQaRemote then
		existingQaRemote:Destroy()
	end
	local qaRemote = Instance.new("RemoteFunction")
	qaRemote.Name = "_StudioQARemote"
	qaRemote.OnServerInvoke = function(
		caller: Player,
		action: any,
		arg1: any,
		arg2: any,
		arg3: any,
		arg4: any
	): (any, any)
		if not RunService:IsStudio() or typeof(action) ~= "string" then
			return false, "studio only"
		end
		if game.CreatorId > 0 and caller.UserId > 0 and caller.UserId ~= game.CreatorId then
			return false, "creator only"
		end
		return bridge:Invoke(action, caller, arg1, arg2, arg3, arg4)
	end
	qaRemote.Parent = ReplicatedStorage
end
