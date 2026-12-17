--!strict
-- tools/m4_qa/stage_m4_shot_2.luau
-- Menata adegan Screenshot #2 (m4_2_shop_draft_monetization.png) di Client context saat Play mode (Desktop):
-- ShopModal terbuka di Tab "Sultan (Draft)" menampilkan kartu item draft dengan badge "MODE DRAFT (ID=0)",
-- pita peringatan draft, harga rancangan R$, serta GamePass berstatus "✓ AKTIF" berdampingan dengan item belum aktif.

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
	cash = 415000,
	reputation = 78,
	rebirthCount = 1,
})
qaRemote:InvokeServer("clearDisruptions")
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 9.8, 3) -- Rabu Pagi Cerah

local midUpgrades: { { any } } = {
	{ "plot_expand", 1 },
	{ "counter_unlock", 2 },
	{ "hire_kasir", 1 },
	{ "sign_level", 3 },
	{ "pc_level", 4 },
	{ "printer_level", 3 },
	{ "ac_level", 2 },
	{ "seating_level", 2 },
	{ "drawer_level", 2 },
	{ "qris_unlock", 1 },
}
for _, pair in ipairs(midUpgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end

-- Aktifkan 2 GamePass (x2_komisi di baris 1 & extra_employee di baris 2) agar kontras kartu hijau "✓ AKTIF" vs emas "MODE DRAFT (ID=0)" terlihat jelas!
qaRemote:InvokeServer("setDraftPass", "x2_komisi", true)
qaRemote:InvokeServer("setDraftPass", "extra_employee", true)
qaRemote:InvokeServer("setActiveEvent", "awal_bulan", 180)
qaRemote:InvokeServer("setBoostRemaining", 1620)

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
	camPosVec = originCf:PointToWorldSpace(Vector3.new(2.2, 8.8, -32.0))
	lookPosVec = originCf:PointToWorldSpace(Vector3.new(2.2, 7.6, -4.5))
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

local okOpen, activeTab = clientBridge:Invoke("openShop", "sultan")
assert(okOpen == true and activeTab == "vip", "Gagal membuka ShopModal Tab Sultan (Draft)!")
task.wait(0.26) -- tunggu animasi open tween selesai

local shopFrame = hudRoot and hudRoot:FindFirstChild("ShopModal") :: Frame?
local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
local inBounds = false
if shopFrame and shopFrame.Visible then
	local p = shopFrame.AbsolutePosition
	local s = shopFrame.AbsoluteSize
	inBounds = (p.X >= -1 and p.Y >= -1 and (p.X + s.X) <= (vp.X + 1) and (p.Y + s.Y) <= (vp.Y + 1))
end

local function round2(n: number): number
	return math.round(n * 100) / 100
end

return HttpService:JSONEncode({
	shot = "m4_2_shop_draft_monetization.png",
	status = "READY",
	shopTab = activeTab,
	modalInBounds = inBounds,
	fov = 60,
	camPos = { round2(camPosVec.X), round2(camPosVec.Y), round2(camPosVec.Z) },
	lookPos = { round2(lookPosVec.X), round2(lookPosVec.Y), round2(lookPosVec.Z) },
})
