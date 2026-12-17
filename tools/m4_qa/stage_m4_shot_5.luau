--!strict
-- tools/m4_qa/stage_m4_shot_5.luau
-- Menata adegan Screenshot #5 (m4_5_iphone_17_pro_landscape.png) di Client context saat Play mode
-- (Device Simulator: iPhone 17 Pro LandscapeLeft):
-- Menampilkan HUD M4 lengkap + SeasonalEventPill ("Awal Bulan") & BoostCountdownPill ("2x Komisi Boost")
-- menyatu rapi di TopInfoStrip dengan overlapsCount == 0 terhadap StatsCard, ObjectivePill, TopRightAudio, & LeftDock!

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
	cash = 2380000,
	reputation = 80,
	rebirthCount = 1,
})
qaRemote:InvokeServer("clearDisruptions")
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 9.4, 1) -- Senin Pagi Cerah
qaRemote:InvokeServer("setDailyStreakState", 2, 0)

local mobileUpgrades: { { any } } = {
	{ "plot_expand", 1 },
	{ "counter_unlock", 2 },
	{ "hire_kasir", 1 },
	{ "sign_level", 3 },
	{ "pc_level", 4 },
	{ "printer_level", 4 },
	{ "ac_level", 2 },
	{ "seating_level", 2 },
	{ "drawer_level", 3 },
	{ "qris_unlock", 1 },
}
for _, pair in ipairs(mobileUpgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end

qaRemote:InvokeServer("addTrayCash", 2, 54000)
qaRemote:InvokeServer("setActiveEvent", "awal_bulan", 180)
qaRemote:InvokeServer("setBoostRemaining", 1680)

qaRemote:InvokeServer("clearCustomers", 120)
local okCust, cust1 = qaRemote:InvokeServer("spawnTestCustomer", {
	archetypeId = "ibu_token",
	serviceId = "token_listrik",
	counterIndex = 1,
	immediate = true,
	replaceCounter = true,
	pauseAutoSpawnSec = 120,
})
qaRemote:InvokeServer("spawnTestCustomer", {
	archetypeId = "bapak_tagihan",
	serviceId = "tagihan_pln",
	counterIndex = 2,
	immediate = true,
	replaceCounter = true,
	pauseAutoSpawnSec = 120,
})

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local c1 = plot and plot:FindFirstChild("Counters") and plot.Counters:FindFirstChild("Counter_1")
local empSpot = c1 and c1:FindFirstChild("EmployeeSpot") :: BasePart?
local custSpot = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?
assert(empSpot and custSpot, "Counter_1 EmployeeSpot / CustomerSpot tidak ditemukan!")

if okCust and typeof(cust1) == "table" then
	local npcPool = Workspace:WaitForChild("ClientCustomerPool", 5)
	local rigName = "NPC_" .. tostring(cust1.id)
	local t0 = os.clock()
	while os.clock() - t0 < 4.0 do
		local rig = if npcPool then npcPool:FindFirstChild(rigName) :: Model? else nil
		if rig then
			local p = rig:GetPivot().Position
			if Vector2.new(p.X - custSpot.Position.X, p.Z - custSpot.Position.Z).Magnitude <= 0.6 then
				break
			end
		end
		task.wait(0.08)
	end
end

local toFront = Vector3.new(custSpot.Position.X - empSpot.Position.X, 0, custSpot.Position.Z - empSpot.Position.Z)
if toFront.Magnitude < 0.05 then
	toFront = Vector3.new(0, 0, -1)
else
	toFront = toFront.Unit
end
local rightVec = Vector3.yAxis:Cross(toFront).Unit

qaRemote:InvokeServer("clearDisruptions")
if player.Character then
	local standPos = empSpot.Position + Vector3.new(0, 3.0, 0)
	player.Character:PivotTo(CFrame.lookAt(standPos, custSpot.Position + Vector3.new(0, 3.0, 0)))
end

local pg = plot:FindFirstChild("PlotGround") :: BasePart?
local camPosVec = if pg then pg.CFrame:PointToWorldSpace(Vector3.new(9.5, 7.2, -17.5)) else (empSpot.Position + rightVec * 1.4 - toFront * 1.05 + Vector3.new(0, 5.75, 0))
local lookPosVec = if pg then pg.CFrame:PointToWorldSpace(Vector3.new(-4.5, 4.0, -2.0)) else (custSpot.Position + rightVec * 1.5 + Vector3.new(0, 3.25, 0))
local cam = Workspace.CurrentCamera
if cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 64
	cam.CFrame = CFrame.lookAt(camPosVec, lookPosVec)
end

reqSync:FireServer()
task.wait(0.4)
clientBridge:Invoke("closeAllModals")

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
			local sepX = (a.pos.X + a.size.X <= b.pos.X + 1.0) or (b.pos.X + b.size.X <= a.pos.X + 1.0)
			local sepY = (a.pos.Y + a.size.Y <= b.pos.Y + 1.0) or (b.pos.Y + b.size.Y <= a.pos.Y + 1.0)
			if not (sepX or sepY) then
				table.insert(overlaps, a.name .. "<->" .. b.name)
			end
		end
	end
end

local vp = if cam then cam.ViewportSize else Vector2.new(750, 381)
local function round2(n: number): number
	return math.round(n * 100) / 100
end

return HttpService:JSONEncode({
	shot = "m4_5_iphone_17_pro_landscape.png",
	status = "READY",
	viewport = { math.floor(vp.X), math.floor(vp.Y) },
	seasonalEventVisible = evVisible,
	boostPillVisible = boostVisible,
	overlapsCount = #overlaps,
	overlaps = overlaps,
	fov = 64,
	camPos = { round2(camPosVec.X), round2(camPosVec.Y), round2(camPosVec.Z) },
	lookPos = { round2(lookPosVec.X), round2(lookPosVec.Y), round2(lookPosVec.Z) },
})
