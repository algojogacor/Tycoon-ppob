--!strict
-- tools/m3_qa/stage_m3_shot_3.luau
-- Menata adegan Screenshot #3 (m3_3_rebirth_qol_modal.png) di Client context saat Play mode:
-- Menampilkan RebirthModal dengan progresi Rebirth Lv.0 (Juragan Pemula, ×1.00) -> Lv.1 (Juragan Kampung, ×1.75 Permanen!),
-- saldo siap Rebirth (Rp1.280.000 / Rp1.000.000 = 100%), serta 2 kolom kontras YANG DI-RESET vs ✓ YANG DISIMPAN (QoL AMAN!).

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
qaRemote:InvokeServer("setClockTime", 15.4, 5) -- Jumat Sore Hangat Keemasan
qaRemote:InvokeServer("setRebirthCount", 0)
qaRemote:InvokeServer("setCash", 1280000)
qaRemote:InvokeServer("setRep", 74)

local richUpgrades: { { any } } = {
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
	{ "router_backup", 1 },
	{ "stabilizer_listrik", 1 },
}
for _, pair in ipairs(richUpgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end

reqSync:FireServer()
task.wait(0.35)

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local pg = plot and plot:FindFirstChild("PlotGround") :: BasePart?
local cam = Workspace.CurrentCamera
local camPosVec = Vector3.new(0, 10, -32)
local lookPosVec = Vector3.new(0, 8, 0)
if pg and cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 62
	local originCf = pg.CFrame
	camPosVec = originCf:PointToWorldSpace(Vector3.new(7.5, 9.2, -33.0))
	lookPosVec = originCf:PointToWorldSpace(Vector3.new(6.0, 7.4, -3.0))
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

clientBridge:Invoke("openRebirth")
task.wait(0.28)

return HttpService:JSONEncode({
	shot = "m3_3_rebirth_qol_modal.png",
	status = "READY",
	rebirthTransition = "Lv.0 Juragan Pemula -> Lv.1 Juragan Kampung (1.75x)",
	camPos = { math.round(camPosVec.X * 100) / 100, math.round(camPosVec.Y * 100) / 100, math.round(camPosVec.Z * 100) / 100 },
	lookPos = { math.round(lookPosVec.X * 100) / 100, math.round(lookPosVec.Y * 100) / 100, math.round(lookPosVec.Z * 100) / 100 },
})
