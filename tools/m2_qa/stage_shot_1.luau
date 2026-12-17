--!strict
-- tools/m2_qa/stage_shot_1.luau
-- Menata adegan Screenshot #1 (m2_1_shop_4tab.png) di Client context saat Play mode:
-- Menampilkan ShopModal 4-Tab (Peralatan, Kenyamanan & Lahan, Karyawan, Toko VIP [Draft])
-- dengan progresi autentik + HUD Jam Kampung & Info Warga Hari Ini + latar fasad Loket Mandiri Jaya.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
assert(player, "Wajib dijalankan di Client context!")
local qaRemote = ReplicatedStorage:WaitForChild("_StudioQARemote", 5) :: RemoteFunction
local clientBridge = player:WaitForChild("PlayerGui"):WaitForChild("_StudioClientBridge", 5) :: BindableFunction
local reqSync = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestSyncState") :: RemoteEvent

qaRemote:InvokeServer("clearDisruptions")
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 9.6, 1) -- Senin Pagi Cerah (Token Listrik Ramai)

-- Set level progresi menengah agar kartu menampilkan kombinasi hijau "UPGRADE", progres bar, & Rupiah jelas
local midUpgrades: { { any } } = {
	{ "hire_kasir", 1 },
	{ "plot_expand", 1 },
	{ "counter_unlock", 2 },
	{ "sign_level", 2 },
	{ "pc_level", 3 },
	{ "printer_level", 2 },
	{ "ac_level", 1 },
	{ "seating_level", 2 },
	{ "drawer_level", 2 },
	{ "qris_unlock", 1 },
	{ "router_backup", 0 },
	{ "stabilizer_listrik", 0 },
}
for _, pair in ipairs(midUpgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end
qaRemote:InvokeServer("setCash", 185000)
qaRemote:InvokeServer("setRep", 48)
clientBridge:Invoke("submitLoketName", "Loket Mandiri Jaya")
reqSync:FireServer()
task.wait(0.35)

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local pg = plot and plot:FindFirstChild("PlotGround") :: BasePart?
local cam = Workspace.CurrentCamera
if pg and cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 62
	local originCf = pg.CFrame
	local camPos = originCf:PointToWorldSpace(Vector3.new(2.0, 7.6, -31.5))
	local lookPos = originCf:PointToWorldSpace(Vector3.new(2.0, 6.2, -5.0))
	cam.CFrame = CFrame.lookAt(camPos, lookPos)
end

clientBridge:Invoke("openShop", "peralatan")
task.wait(0.25)

return "STAGED SHOT 1 (m2_1_shop_4tab.png): ShopModal 4-tab open (Tab Peralatan active) + morning kampung HUD ready"
