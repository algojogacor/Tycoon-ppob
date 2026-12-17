--!strict
-- tools/m3_qa/stage_m3_shot_2.luau
-- Menata adegan Screenshot #2 (m3_2_customerpedia_struk_emas.png) di Client context saat Play mode:
-- Menampilkan QuestModal Tab "warga" (Buku Warga & Struk Emas / Customerpedia) dengan banner
-- "★ KOLEKSI STRUK EMAS: 5 / 9 WARGA" (+5% KOMISI PERMANEN) dan beberapa kartu warga menyala emas (★ STRUK EMAS)
-- berdampingan dengan warga TERDATA.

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
qaRemote:InvokeServer("clearDisruptions")
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 10.1, 3) -- Rabu Pagi Cerah

-- Nyalakan 5 Struk Emas (termasuk kartu baris teratas ibu_token, bocil_topup, karyawan_qris agar langsung terlihat berkilau emas!)
qaRemote:InvokeServer("setCustomerpediaState", {
	ibu_token = { unlocked = true, servedCount = 24, manualIdpelCount = 9, goldenUnlocked = true },
	bapak_tagihan = { unlocked = true, servedCount = 16, manualIdpelCount = 3, goldenUnlocked = false },
	bocil_topup = { unlocked = true, servedCount = 21, manualIdpelCount = 7, goldenUnlocked = true },
	karyawan_qris = { unlocked = true, servedCount = 15, manualIdpelCount = 6, goldenUnlocked = true },
	nenek_santai = { unlocked = true, servedCount = 10, manualIdpelCount = 5, goldenUnlocked = true },
	mahasiswa_skripsi = { unlocked = true, servedCount = 8, manualIdpelCount = 2, goldenUnlocked = false },
	pedagang_pasar = { unlocked = true, servedCount = 7, manualIdpelCount = 1, goldenUnlocked = false },
	penipu_kasbon = { unlocked = false, servedCount = 0, manualIdpelCount = 0, goldenUnlocked = false },
	vip_juragan = { unlocked = true, servedCount = 4, manualIdpelCount = 4, goldenUnlocked = true },
})

reqSync:FireServer()
task.wait(0.35)

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local pg = plot and plot:FindFirstChild("PlotGround") :: BasePart?
local cam = Workspace.CurrentCamera
local camPosVec = Vector3.new(0, 10, -30)
local lookPosVec = Vector3.new(0, 8, 0)
if pg and cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 60
	local originCf = pg.CFrame
	camPosVec = originCf:PointToWorldSpace(Vector3.new(-4.5, 8.6, -30.5))
	lookPosVec = originCf:PointToWorldSpace(Vector3.new(1.5, 7.2, -3.5))
	cam.CFrame = CFrame.lookAt(camPosVec, lookPosVec)
end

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

clientBridge:Invoke("openQuest", "warga")
task.wait(0.28)

return HttpService:JSONEncode({
	shot = "m3_2_customerpedia_struk_emas.png",
	status = "READY",
	questTab = "warga",
	goldenReceiptsLit = 5,
	camPos = { math.round(camPosVec.X * 100) / 100, math.round(camPosVec.Y * 100) / 100, math.round(camPosVec.Z * 100) / 100 },
	lookPos = { math.round(lookPosVec.X * 100) / 100, math.round(lookPosVec.Y * 100) / 100, math.round(lookPosVec.Z * 100) / 100 },
})
