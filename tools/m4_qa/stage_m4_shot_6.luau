--!strict
-- tools/m4_qa/stage_m4_shot_6.luau
-- Menata adegan Screenshot #6 (m4_6_low_end_phone_compact_ui.png) di Client context saat Play mode
-- (Device Simulator: Compact_568x320 / Galaxy A06 Landscape):
-- Menampilkan ShopModal (modal terbesar 920x468 dengan 4 tab termasuk "Sultan (Draft)") ter-UIScale otomatis
-- sehingga 100% UTUH DI DALAM VIEWPORT tanpa terpotong di tepi kiri/kanan/atas/bawah!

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
	cash = 285000,
	reputation = 64,
	rebirthCount = 1,
})
qaRemote:InvokeServer("clearDisruptions")
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 9.6, 1) -- Senin Pagi Cerah

local compactUpgrades: { { any } } = {
	{ "plot_expand", 1 },
	{ "counter_unlock", 2 },
	{ "hire_kasir", 1 },
	{ "sign_level", 2 },
	{ "pc_level", 3 },
	{ "printer_level", 2 },
	{ "ac_level", 1 },
	{ "seating_level", 2 },
	{ "drawer_level", 2 },
	{ "qris_unlock", 1 },
}
for _, pair in ipairs(compactUpgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end

qaRemote:InvokeServer("setDraftPass", "x2_komisi", true)
qaRemote:InvokeServer("setActiveEvent", "awal_bulan", 180)
qaRemote:InvokeServer("setBoostRemaining", 1560)

reqSync:FireServer()
task.wait(0.35)

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local pg = plot and plot:FindFirstChild("PlotGround") :: BasePart?
local cam = Workspace.CurrentCamera
local camPosVec = Vector3.new(0, 10, -32)
local lookPosVec = Vector3.new(0, 7, 0)
if pg and cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 60
	local originCf = pg.CFrame
	camPosVec = originCf:PointToWorldSpace(Vector3.new(2.0, 8.6, -32.0))
	lookPosVec = originCf:PointToWorldSpace(Vector3.new(2.0, 7.2, -4.5))
	cam.CFrame = CFrame.lookAt(camPosVec, lookPosVec)
end

local mainHud = player.PlayerGui:FindFirstChild("PPOB_MainHUD") :: ScreenGui?
local hudRoot = mainHud and mainHud:FindFirstChild("HUDRoot") :: Frame?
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

local okOpen, activeTab = clientBridge:Invoke("openShop", "peralatan")
assert(okOpen == true, "Gagal membuka ShopModal di Compact viewport!")
task.wait(0.26) -- tunggu tween posisi (0.5, 0.54) selesai

local vp = if cam and cam.ViewportSize.X > 10 then cam.ViewportSize else (if mainHud then mainHud.AbsoluteSize else Vector2.new(568, 320))
local shopFrame = hudRoot and hudRoot:FindFirstChild("ShopModal") :: Frame?
local rootScaleObj = hudRoot and hudRoot:FindFirstChild("ResponsiveScale") :: UIScale?
local modalScaleObj = shopFrame and shopFrame:FindFirstChild("ModalResponsiveScale") :: UIScale?

local inViewport = false
local modalRect = { x = 0, y = 0, w = 0, h = 0 }
if shopFrame and shopFrame.Visible then
	local p = shopFrame.AbsolutePosition
	local s = shopFrame.AbsoluteSize
	modalRect = {
		x = math.round(p.X * 10) / 10,
		y = math.round(p.Y * 10) / 10,
		w = math.round(s.X * 10) / 10,
		h = math.round(s.Y * 10) / 10,
	}
	inViewport = (p.X >= -1.0 and p.Y >= -1.0 and (p.X + s.X) <= (vp.X + 1.0) and (p.Y + s.Y) <= (vp.Y + 1.0))
end

local function round2(n: number): number
	return math.round(n * 100) / 100
end

return HttpService:JSONEncode({
	shot = "m4_6_low_end_phone_compact_ui.png",
	status = "READY",
	modal = "ShopModal",
	shopTab = activeTab,
	viewport = { math.floor(vp.X), math.floor(vp.Y) },
	rootUIScale = if rootScaleObj then round2(rootScaleObj.Scale) else 1,
	modalUIScale = if modalScaleObj then round2(modalScaleObj.Scale) else 1,
	modalRect = modalRect,
	inViewport100Pct = inViewport,
	fov = 60,
	camPos = { round2(camPosVec.X), round2(camPosVec.Y), round2(camPosVec.Z) },
	lookPos = { round2(lookPosVec.X), round2(lookPosVec.Y), round2(lookPosVec.Z) },
})
