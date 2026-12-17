-- tools/stage0_polish/05d_sync_init_server.luau
local sss = game:GetService("ServerScriptService")
local srv = sss:WaitForChild("Server")
assert(srv:IsA("Script"), "ServerScriptService.Server is not a Script!")
srv.Source = [===[
--!strict
-- init.server.luau
-- Bootstrap terurut sisi Server untuk Tycoon Loket PPOB (Milestone 1).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local DevFallbackBuilder = require(script.DevFallbackBuilder)
local PlotService = require(script.PlotService)
local EconomyService = require(script.EconomyService)
local CustomerService = require(script.CustomerService)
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

-- 2. Fallback greybox terisolasi (nonaktif di produksi; hanya aktif di Studio jika model asli belum ada)
DevFallbackBuilder.ensureDevWorldIfNeeded()

-- 3. Inisialisasi layanan secara berurutan
PlotService.init()
EconomyService.init(remotesFolder)
CustomerService.init(remotesFolder)
TransactionService.init(remotesFolder)

-- Hubungkan RemoteEvent penamaan loket pemain (validasi + filter 100% di server)
local setLoketNameRemote = remotesFolder:FindFirstChild(RemotesContract.ClientToServer.RequestSetLoketName)
if setLoketNameRemote and setLoketNameRemote:IsA("RemoteEvent") then
	setLoketNameRemote.OnServerEvent:Connect(function(player: Player, rawName: any)
		local ok, msg = EconomyService.setLoketName(player, rawName)
		if not ok and msg then
			EconomyService.sendToast(player, "warn", msg)
		end
	end)
end

-- 4. Siklus hidup pemain (handle pemain yang sudah masuk di Studio maupun PlayerAdded)
local initializedPlayers: { [Player]: boolean } = {}

local function onPlayerAdded(player: Player)
	if initializedPlayers[player] then
		return
	end
	initializedPlayers[player] = true

	local data = EconomyService.initPlayer(player)
	local plotIndex = PlotService.assignPlot(player, data.upgrades)
	if plotIndex then
		PlotService.setPlotCustomLoketName(plotIndex, data.loketName)
		CustomerService.registerPlot(plotIndex, player)
	end

	-- Sinkronisasi state awal & snapshot antrean aktif
	task.defer(function()
		if not player.Parent then
			return
		end
		EconomyService.syncState(player, plotIndex)
		CustomerService.sendSnapshotToPlayer(player)
		EconomyService.sendToast(
			player,
			"info",
			"Selamat datang! Dekati Loket 1 lalu tekan [E] atau tap 'Layani Pelanggan'."
		)
	end)
end

local function onPlayerRemoving(player: Player)
	initializedPlayers[player] = nil
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		CustomerService.unregisterPlot(plotIndex)
	end
	PlotService.releasePlot(player)
	TransactionService.cleanupPlayer(player)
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
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "_StudioTestBridge"
	bridge.OnInvoke = function(action: string, player: Player, arg1: any): (any, any)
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
				CustomerService.unregisterPlot(oldPlot)
				PlotService.releasePlot(player)
			end
			local assigned = PlotService.assignPlot(player, data.upgrades, targetPlot)
			if not assigned then
				return false, "gagal klaim Plot_" .. tostring(targetPlot)
			end
			PlotService.setPlotCustomLoketName(assigned, data.loketName)
			CustomerService.registerPlot(assigned, player)
			EconomyService.syncState(player, assigned)
			CustomerService.sendSnapshotToPlayer(player)
			return true, "loketName=" .. tostring(data.loketName)
		end
		return false, "unknown action"
	end
	bridge.Parent = ServerScriptService
end

]===]
return "SYNCED init.server.luau bytes=" .. tostring(#srv.Source)
