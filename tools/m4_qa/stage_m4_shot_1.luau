--!strict
-- tools/m4_qa/stage_m4_shot_1.luau
-- Menata adegan Screenshot #1 (m4_1_seasonal_event_hud.png) di Client context saat Play mode (Desktop):
-- Event Musiman "Awal Bulan" + "2x Komisi Boost" aktif secara live di TopInfoStrip HUD (0 overlap),
-- SurgeTickerPill hari Selasa tampil utuh tanpa elipsis, dan fasad ruko Loket Mandiri Jaya ramai pelanggan R15 di pagi cerah.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
assert(player, "Wajib dijalankan di Client context!")
local qaRemote = ReplicatedStorage:WaitForChild("_StudioQARemote", 5) :: RemoteFunction
local clientBridge = player:WaitForChild("PlayerGui"):WaitForChild("_StudioClientBridge", 5) :: BindableFunction
local reqSync = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestSyncState") :: RemoteEvent

clientBridge:Invoke("closeAllModals")
qaRemote:InvokeServer("teardownSyntheticPlots")
qaRemote:InvokeServer("resetM4StateForQA", {
	loketName = "Loket Mandiri Jaya",
	cash = 385000,
	reputation = 74,
	rebirthCount = 1,
})
qaRemote:InvokeServer("clearDisruptions")
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 9.4, 2) -- Selasa Pagi Cerah (membuktikan SurgeTickerPill hari panjang bebas elipsis!)

local livelyUpgrades: { { any } } = {
	{ "plot_expand", 2 },
	{ "counter_unlock", 3 },
	{ "hire_kasir", 2 },
	{ "sign_level", 3 },
	{ "pc_level", 4 },
	{ "printer_level", 4 },
	{ "ac_level", 2 },
	{ "seating_level", 3 },
	{ "drawer_level", 3 },
	{ "qris_unlock", 1 },
}
for _, pair in ipairs(livelyUpgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end

qaRemote:InvokeServer("setDailyStreakState", 2, 0)
qaRemote:InvokeServer("addTrayCash", 2, 64000)
qaRemote:InvokeServer("setActiveEvent", "awal_bulan", 180)
qaRemote:InvokeServer("setBoostRemaining", 1785) -- ~29:45

-- Spawn warga R15 beragam di meja & ruang tunggu agar ruko tampak hidup di pagi Awal Bulan
qaRemote:InvokeServer("clearCustomers", 120)
local showcaseArchetypes = {
	{ archetypeId = "ibu_token", counterIndex = 1 },
	{ archetypeId = "karyawan_qris", counterIndex = 2 },
	{ archetypeId = "pedagang_pasar", counterIndex = 3 },
	{ archetypeId = "mahasiswa_skripsi", counterIndex = nil },
	{ archetypeId = "bapak_tagihan", counterIndex = nil },
}
for _, spec in ipairs(showcaseArchetypes) do
	qaRemote:InvokeServer("spawnTestCustomer", {
		archetypeId = spec.archetypeId,
		counterIndex = spec.counterIndex,
		immediate = true,
		replaceCounter = true,
		pauseAutoSpawnSec = 120,
	})
end

reqSync:FireServer()
task.wait(0.45)
clientBridge:Invoke("closeAllModals")

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local pg = plot and plot:FindFirstChild("PlotGround") :: BasePart?
local c1 = plot and plot:FindFirstChild("Counters") and plot.Counters:FindFirstChild("Counter_1")
local empSpot = c1 and c1:FindFirstChild("EmployeeSpot") :: BasePart?
local custSpot = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?

if empSpot and custSpot and player.Character then
	local standPos = empSpot.Position + Vector3.new(0, 3.0, 0)
	player.Character:PivotTo(CFrame.lookAt(standPos, Vector3.new(custSpot.Position.X, standPos.Y, custSpot.Position.Z)))
end

local cam = Workspace.CurrentCamera
local camPosVec = Vector3.new(0, 10, -32)
local lookPosVec = Vector3.new(0, 6, 0)
if pg and cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 60
	local originCf = pg.CFrame
	camPosVec = originCf:PointToWorldSpace(Vector3.new(-7.5, 9.2, -33.0))
	lookPosVec = originCf:PointToWorldSpace(Vector3.new(1.2, 5.8, -2.5))
	cam.CFrame = CFrame.lookAt(camPosVec, lookPosVec)
end

-- Bersihkan toast sementara & banner offline agar fokus pada HUD Event Musiman + Boost + Ruko Ramai
local mainHud = player.PlayerGui:FindFirstChild("PPOB_MainHUD") :: ScreenGui?
local hudRoot = mainHud and mainHud:FindFirstChild("HUDRoot") :: Frame?
local overlaps: { string } = {}
local evVisible = false
local boostVisible = false

if hudRoot then
	local offBanner = hudRoot:FindFirstChild("OfflineEarningsBanner") :: Frame?
	if offBanner then
		offBanner.Visible = false
	end
	local toastStack = hudRoot:FindFirstChild("ToastStack")
	if toastStack then
		for _, ch in ipairs(toastStack:GetChildren()) do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
	end
	task.wait(0.12)

	local evPill = hudRoot:FindFirstChild("SeasonalEventPill", true) :: Frame?
	local bPill = hudRoot:FindFirstChild("BoostCountdownPill", true) :: Frame?
	evVisible = (evPill ~= nil and evPill.Visible)
	boostVisible = (bPill ~= nil and bPill.Visible)

	local boxes: { { name: string, pos: Vector2, size: Vector2 } } = {}
	for _, boxName in ipairs({ "StatsCard", "TopInfoStrip", "ObjectivePill", "TopRightAudio", "LeftDock" }) do
		local g = hudRoot:FindFirstChild(boxName) :: GuiObject?
		if g and g.Visible then
			table.insert(boxes, { name = boxName, pos = g.AbsolutePosition, size = g.AbsoluteSize })
		end
	end
	for i = 1, #boxes do
		for j = i + 1, #boxes do
			local a = boxes[i]
			local b = boxes[j]
			local sepX = (a.pos.X + a.size.X <= b.pos.X + 1) or (b.pos.X + b.size.X <= a.pos.X + 1)
			local sepY = (a.pos.Y + a.size.Y <= b.pos.Y + 1) or (b.pos.Y + b.size.Y <= a.pos.Y + 1)
			if not (sepX or sepY) then
				table.insert(overlaps, a.name .. "<->" .. b.name)
			end
		end
	end
end

local function round2(n: number): number
	return math.round(n * 100) / 100
end

return HttpService:JSONEncode({
	shot = "m4_1_seasonal_event_hud.png",
	status = "READY",
	activeEvent = "awal_bulan",
	seasonalEventVisible = evVisible,
	boostPillVisible = boostVisible,
	overlapsCount = #overlaps,
	overlaps = overlaps,
	fov = 60,
	camPos = { round2(camPosVec.X), round2(camPosVec.Y), round2(camPosVec.Z) },
	lookPos = { round2(lookPosVec.X), round2(lookPosVec.Y), round2(lookPosVec.Z) },
})
