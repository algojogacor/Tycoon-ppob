--!strict
-- tools/m4_qa/stage_m4_shot_3.luau
-- Menata adegan Screenshot #3 (m4_3_six_plots_active_kampung.png) di Client context saat Play mode (Desktop):
-- Panorama aerial/kampung tinggi pagi cerah sementara KE-6 PLOT (Plot_1..Plot_6) aktif sekaligus lengkap
-- dengan papan nama ruko masing-masing gang, antrean NPC R15, kasir pegawai R15, & warga ambient Bundaran!
-- CATATAN PENTING: Plot sintetis SENGAJA dibiarkan aktif untuk screen_capture; coordinator memanggil teardown sesudah capture.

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
qaRemote:InvokeServer("resetM4StateForQA", {
	loketName = "Loket Mandiri Jaya",
	cash = 520000,
	reputation = 86,
	rebirthCount = 1,
})
qaRemote:InvokeServer("clearDisruptions")
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 9.6, 5) -- Jumat Pagi Cerah
qaRemote:InvokeServer("setActiveEvent", "jumat_berkah", 180)
qaRemote:InvokeServer("setBoostRemaining", 1500)

-- Upgrade penuh Plot_1 agar serasi meriah dengan Plot_2..Plot_6
local p1Upgrades: { { any } } = {
	{ "plot_expand", 2 },
	{ "counter_unlock", 3 },
	{ "hire_kasir", 2 },
	{ "sign_level", 4 },
	{ "pc_level", 5 },
	{ "printer_level", 5 },
	{ "ac_level", 3 },
	{ "seating_level", 3 },
	{ "drawer_level", 3 },
	{ "qris_unlock", 1 },
}
for _, pair in ipairs(p1Upgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end

qaRemote:InvokeServer("clearCustomers", 90)
for _, spec in ipairs({
	{ archetypeId = "vip_juragan", counterIndex = 1 },
	{ archetypeId = "ibu_token", counterIndex = 2 },
	{ archetypeId = "pedagang_pasar", counterIndex = 3 },
	{ archetypeId = "mahasiswa_skripsi", counterIndex = nil },
	{ archetypeId = "nenek_santai", counterIndex = nil },
}) do
	qaRemote:InvokeServer("spawnTestCustomer", {
		archetypeId = spec.archetypeId,
		counterIndex = spec.counterIndex,
		immediate = true,
		replaceCounter = true,
		pauseAutoSpawnSec = 90,
	})
end

-- Aktifkan Plot_2..Plot_6 secara simultan (JANGAN teardown di skrip ini!)
local okAct, actInfo = qaRemote:InvokeServer("activateSyntheticPlots", {
	initialCustomers = 4,
	extraEmployee = true,
	autoCollect = true,
	fastEquip = false,
	withDisruptions = false,
	pauseAutoSpawnSec = 60,
})
assert(okAct == true, "Gagal mengaktifkan Plot_2..Plot_6 untuk Shot 3!")

-- Kumpulkan koordinat ke-6 Plot & stream area sekitarnya agar semua ruko & plang gang tajam di StreamingEnabled
local plotsFolder = Workspace:WaitForChild("Plots", 5)
local plotPositions: { Vector3 } = {}
local sumPos = Vector3.zero
for idx = 1, 6 do
	local pModel = plotsFolder and plotsFolder:FindFirstChild("Plot_" .. tostring(idx)) :: Model?
	if pModel then
		local pg = pModel:FindFirstChild("PlotGround") :: BasePart?
		local pos = if pg then pg.Position elseif pModel.PrimaryPart then pModel.PrimaryPart.Position else pModel:GetPivot().Position
		table.insert(plotPositions, pos)
		sumPos += pos
		pcall(function()
			player:RequestStreamAroundAsync(pos, 1.5)
		end)
	end
end

local mapFolder = Workspace:FindFirstChild("Map")
local bundaranSpawn = mapFolder and mapFolder:FindFirstChild("BundaranSpawn")
local centerPos = if #plotPositions > 0 then (sumPos / #plotPositions) else Vector3.new(0, 1, 0)
if bundaranSpawn and bundaranSpawn:IsA("BasePart") then
	centerPos = centerPos * 0.55 + bundaranSpawn.Position * 0.45
	pcall(function()
		player:RequestStreamAroundAsync(bundaranSpawn.Position, 1.5)
	end)
end

local maxRadius = 80.0
for _, p in ipairs(plotPositions) do
	local planar = Vector3.new(p.X - centerPos.X, 0, p.Z - centerPos.Z).Magnitude
	if planar > maxRadius then
		maxRadius = planar
	end
end

-- Arah pandang aerial 3/4 dari kuadran Plot_1/Plot_2 menatap melintasi Bundaran ke seluruh 6 loket & plang gang
local p1Pos = plotPositions[1] or (centerPos + Vector3.new(0, 0, 120))
local radialDir = Vector3.new(p1Pos.X - centerPos.X, 0, p1Pos.Z - centerPos.Z)
local uDir = if radialDir.Magnitude > 1 then radialDir.Unit else Vector3.new(0, 0, 1)
local rDir = Vector3.new(-uDir.Z, 0, uDir.X)

local baseDist = math.clamp(maxRadius * 1.24, 138, 265)
local baseElev = math.clamp(maxRadius * 0.68, 82, 152)
local lookPosVec = centerPos + uDir * (maxRadius * 0.06) + Vector3.new(0, 5.5, 0)
local camPosVec = centerPos + uDir * (baseDist * 0.84) + rDir * (baseDist * 0.52) + Vector3.new(0, baseElev, 0)

local cam = Workspace.CurrentCamera
local visiblePlotsInFrustum = 0
if cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 64
	-- Verifikasi tertutup dengan WorldToViewportPoint agar ke-6 plot pasti masuk frame
	for _ = 1, 4 do
		cam.CFrame = CFrame.lookAt(camPosVec, lookPosVec)
		visiblePlotsInFrustum = 0
		local vp = cam.ViewportSize
		for _, pos in ipairs(plotPositions) do
			local screenPt, onScreen = cam:WorldToViewportPoint(pos + Vector3.new(0, 6, 0))
			if onScreen and screenPt.X >= vp.X * 0.04 and screenPt.X <= vp.X * 0.96 and screenPt.Y >= vp.Y * 0.06 and screenPt.Y <= vp.Y * 0.95 then
				visiblePlotsInFrustum += 1
			end
		end
		if visiblePlotsInFrustum >= #plotPositions then
			break
		end
		local offset = camPosVec - lookPosVec
		camPosVec = lookPosVec + offset * 1.14
	end
	cam.CFrame = CFrame.lookAt(camPosVec, lookPosVec)
end

reqSync:FireServer()
task.wait(0.55)
clientBridge:Invoke("closeAllModals")

-- Bersihkan toast sementara & banner offline agar panorama aerial 6 plot bersih
local hudRoot = player.PlayerGui:FindFirstChild("PPOB_MainHUD")
	and player.PlayerGui.PPOB_MainHUD:FindFirstChild("HUDRoot")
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
end
task.wait(0.15)

local npcPool = Workspace:FindFirstChild("ClientCustomerPool")
local activePoolRigs = if npcPool then (tonumber(npcPool:GetAttribute("ActiveRigCount")) or #npcPool:GetChildren()) else 0

local function round2(n: number): number
	return math.round(n * 100) / 100
end

return HttpService:JSONEncode({
	shot = "m4_3_six_plots_active_kampung.png",
	status = "READY",
	syntheticActivated = if typeof(actInfo) == "table" then actInfo.activatedCount else 5,
	plotsInFrustum = visiblePlotsInFrustum,
	activePoolRigs = activePoolRigs,
	crowdThrottleActive = (npcPool ~= nil and npcPool:GetAttribute("CrowdThrottleActive") == true),
	note = "6 plots active for capture; coordinator call teardownSyntheticPlots after capture",
	fov = 64,
	camPos = { round2(camPosVec.X), round2(camPosVec.Y), round2(camPosVec.Z) },
	lookPos = { round2(lookPosVec.X), round2(lookPosVec.Y), round2(lookPosVec.Z) },
})
