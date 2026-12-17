--!strict
-- init.server.luau
-- Bootstrap terurut sisi Server untuk Tycoon Loket PPOB (Milestone 2).
-- Menginisialisasi 7 service berurutan (zero-cycle DAG), mengelola satu pintu lifecycle PlayerAdded/PlayerRemoving,
-- dan menyediakan Studio-Only QA Test Bridge (_StudioTestBridge) untuk verifikasi deterministik M2.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local DevFallbackBuilder = require(script.DevFallbackBuilder)
local PlotService = require(script.PlotService)
local WorldCycleService = require(script.WorldCycleService)
local EconomyService = require(script.EconomyService)
local DisruptionService = require(script.DisruptionService)
local CustomerService = require(script.CustomerService)
local EmployeeService = require(script.EmployeeService)
local TransactionService = require(script.TransactionService)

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

-- 3. Inisialisasi ke-7 service Milestone 2 secara berurutan (zero-cycle DAG)
PlotService.init()
WorldCycleService.init(remotesFolder)
EconomyService.init(remotesFolder)
DisruptionService.init(remotesFolder)
CustomerService.init(remotesFolder)
EmployeeService.init(remotesFolder)
TransactionService.init(remotesFolder)

-- Hubungkan RemoteEvent penamaan loket pemain (validasi + filter TextService 100% di server)
local setLoketNameRemote = remotesFolder:FindFirstChild(RemotesContract.ClientToServer.RequestSetLoketName)
if setLoketNameRemote and setLoketNameRemote:IsA("RemoteEvent") then
	setLoketNameRemote.OnServerEvent:Connect(function(player: Player, rawName: any)
		local ok, msg = EconomyService.setLoketName(player, rawName)
		if not ok and msg then
			EconomyService.sendToast(player, "warn", msg)
		end
	end)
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
	local plotIndex = PlotService.assignPlot(player, data.upgrades)
	if plotIndex then
		PlotService.setPlotCustomLoketName(plotIndex, data.loketName)
		registerPlotServices(plotIndex, player)
	end

	-- Sinkronisasi state awal lengkap (termasuk metadata M2) & snapshot antrean aktif
	task.defer(function()
		if not player.Parent or not initializedPlayers[player] then
			return
		end
		TransactionService.syncPlayerState(player, plotIndex)
		CustomerService.sendSnapshotToPlayer(player)
		EconomyService.sendToast(
			player,
			"info",
			"Selamat datang! Dekati Loket 1 lalu tekan [E] atau tap 'Layani Pelanggan'."
		)
	end)
end

local function onPlayerRemoving(player: Player)
	if not initializedPlayers[player] then
		return
	end
	initializedPlayers[player] = nil

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		unregisterPlotServices(plotIndex)
	end
	TransactionService.cleanupPlayer(player)
	PlotService.releasePlot(player)
	EconomyService.cleanupPlayer(player)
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
		if action == "setClockTime" then
			local targetClock = if typeof(rawPlayer) == "number" then rawPlayer else tonumber(arg1)
			local targetDay = if typeof(rawPlayer) == "number" then tonumber(arg1) else tonumber(arg2)
			if not targetClock then
				return false, "clockTime harus berupa angka"
			end
			WorldCycleService.setClockTimeForTest(targetClock, targetDay)
			for _, pl in ipairs(Players:GetPlayers()) do
				local pIdx = PlotService.getPlayerPlotIndex(pl)
				if pIdx then
					TransactionService.syncPlayerState(pl, pIdx)
				end
			end
			return true, WorldCycleService.getSyncMetadata()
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
				TransactionService.cleanupPlayer(player)
				PlotService.releasePlot(player)
			end
			local assigned = PlotService.assignPlot(player, data.upgrades, targetPlot)
			if not assigned then
				return false, "gagal klaim Plot_" .. tostring(targetPlot)
			end
			PlotService.setPlotCustomLoketName(assigned, data.loketName)
			registerPlotServices(assigned, player)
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
							isFraud = rec.order.isFraud == true,
						}
					end
				end
			end
			return {
				plotIndex = plotIndex,
				loketName = data.loketName,
				gangName = if plotIndex then PlotService.getPlotGangName(plotIndex) else nil,
				cash = data.cash,
				lifetimeCommission = data.lifetimeCommission,
				reputation = data.reputation,
				rebirthCount = data.rebirthCount,
				tutorialsCompleted = data.tutorialsCompleted,
				permenUsedCount = data.permenUsedCount or 0,
				drawerStock = table.clone(data.drawerStock),
				upgrades = table.clone(data.upgrades :: any),
				pendingTrayCash = meta.pendingTrayCash,
				employeeTrayCash = meta.employeeTrayCash,
				activeEmployees = meta.activeEmployees,
				restMode = meta.restMode,
				disruptions = meta.disruptions,
				dayTimeLabel = meta.dayTimeLabel,
				clockTime = meta.clockTime,
				surgeInfo = meta.surgeInfo,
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
			if typeof(arg1) == "boolean" then
				PlotService.setRestMode(plotIndex, arg1)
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
		end

		return false, "unknown action: " .. tostring(action)
	end
	bridge.Parent = ServerScriptService

	-- Forwarder Studio-Only untuk m2_client_verify.luau & stage_shot_1..5.luau (TIDAK PERNAH ada di produksi!)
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
		return bridge:Invoke(action, caller, arg1, arg2, arg3, arg4)
	end
	qaRemote.Parent = ReplicatedStorage
end
