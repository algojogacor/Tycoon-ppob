--!strict
-- tools/m3_qa/stage_m3_shot_1.luau
-- Menata adegan Screenshot #1 (m3_1_quest_daily.png) di Client context saat Play mode:
-- Menampilkan QuestModal terbuka rapi pada Tab "Misi Harian & Warga" (lengkap dengan kartu siap KLAIM!,
-- progres bar aktif, kartu ✓ DIKLAIM, titik indikator Hadiah 7 Hari, serta pill ★ Struk Emas 4/9 (+4%))
-- dengan latar pagi cerah Loket Mandiri Jaya di Kampung.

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
qaRemote:InvokeServer("resetM3StateForQA", {
	loketName = "Loket Mandiri Jaya",
	cash = 265000,
	reputation = 52,
	rebirthCount = 1,
})
qaRemote:InvokeServer("setClockTime", 9.5, 1) -- Senin Pagi Cerah

local midUpgrades: { { any } } = {
	{ "plot_expand", 1 },
	{ "counter_unlock", 2 },
	{ "hire_kasir", 1 },
	{ "sign_level", 3 },
	{ "pc_level", 3 },
	{ "printer_level", 3 },
	{ "ac_level", 2 },
	{ "seating_level", 2 },
	{ "drawer_level", 2 },
	{ "qris_unlock", 1 },
}
for _, pair in ipairs(midUpgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end

-- Set 4 Struk Emas agar header QuestModal menampilkan "★ Struk Emas: 4/9 (+4%)"
qaRemote:InvokeServer("setCustomerpediaState", {
	ibu_token = { unlocked = true, servedCount = 18, goldenUnlocked = true },
	bapak_tagihan = { unlocked = true, servedCount = 12, goldenUnlocked = false },
	bocil_topup = { unlocked = true, servedCount = 15, goldenUnlocked = true },
	karyawan_qris = { unlocked = true, servedCount = 11, goldenUnlocked = true },
	vip_juragan = { unlocked = true, servedCount = 3, goldenUnlocked = true },
})

-- Tata 3 Misi Harian dengan variasi visual jelas: #1 Siap KLAIM!, #2 Progres berjalan, #3 ✓ DIKLAIM
qaRemote:InvokeServer("setDailyQuestProgress", 1, 999, false)
qaRemote:InvokeServer("setDailyQuestProgress", 2, 1, false)
qaRemote:InvokeServer("setDailyQuestProgress", 3, 999, true)
-- Klaim 1 Misi Warga agar variasi Misi Warga di bagian bawah juga autentik
qaRemote:InvokeServer("claimQuest", "story_struk_pertama")

reqSync:FireServer()
task.wait(0.35)

-- Framing kamera fasad ruko pagi hangat (pitch sedikit dinaikkan sesuai evaluasi visual M2)
local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local pg = plot and plot:FindFirstChild("PlotGround") :: BasePart?
local cam = Workspace.CurrentCamera
local camPosVec = Vector3.new(0, 10, -30)
local lookPosVec = Vector3.new(0, 8, 0)
if pg and cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 60
	local originCf = pg.CFrame
	camPosVec = originCf:PointToWorldSpace(Vector3.new(2.2, 8.8, -32.0))
	lookPosVec = originCf:PointToWorldSpace(Vector3.new(2.2, 7.6, -4.5))
	cam.CFrame = CFrame.lookAt(camPosVec, lookPosVec)
end

-- Bersihkan banner/toast sementara agar modal tampil tajam tanpa gangguan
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

clientBridge:Invoke("openQuest", "misi")
task.wait(0.28)

return HttpService:JSONEncode({
	shot = "m3_1_quest_daily.png",
	status = "READY",
	questTab = "misi",
	camPos = { math.round(camPosVec.X * 100) / 100, math.round(camPosVec.Y * 100) / 100, math.round(camPosVec.Z * 100) / 100 },
	lookPos = { math.round(lookPosVec.X * 100) / 100, math.round(lookPosVec.Y * 100) / 100, math.round(lookPosVec.Z * 100) / 100 },
})
