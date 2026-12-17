--!strict
-- tools/m2_qa/stage_shot_2.luau
-- Menata adegan Screenshot #2 (m2_2_expanded_wing_kasir.png) di Client context saat Play mode:
-- Menampilkan interior ruko ekspansi penuh (ExpansionWing_1 & ExpansionWing_2),
-- 2 Kasir R15 otomatis (KasirNPC_P1_C2 & KasirNPC_P1_C3) sedang melayani pelanggan di Counter_2 & Counter_3,
-- tumpukan uang CashStackVisual di nampan kasir, serta pelanggan R15 duduk di kursi tunggu.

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
qaRemote:InvokeServer("setClockTime", 10.2, 5) -- Jumat Pagi Cerah

local fullUpgrades: { { any } } = {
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
for _, pair in ipairs(fullUpgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end

-- Isi nampan kasir dengan tumpukan uang besar (>=40rb -> cash_stack_big) & kecil (cash_stack_small)
qaRemote:InvokeServer("addTrayCash", 2, 55000)
qaRemote:InvokeServer("addTrayCash", 3, 24000)

-- Bersihkan antrean lama lalu spawn pelanggan aktif di Counter_1..3 + 3 pelanggan duduk di ruang tunggu
qaRemote:InvokeServer("clearCustomers", 90)
qaRemote:InvokeServer("spawnTestCustomer", { archetypeId = "ibu_token", counterIndex = 1, immediate = true, pauseAutoSpawnSec = 90 })
qaRemote:InvokeServer("spawnTestCustomer", { archetypeId = "bapak_tagihan", counterIndex = 2, immediate = true, pauseAutoSpawnSec = 90 })
qaRemote:InvokeServer("spawnTestCustomer", { archetypeId = "vip_juragan", counterIndex = 3, immediate = true, pauseAutoSpawnSec = 90 })
qaRemote:InvokeServer("spawnTestCustomer", { archetypeId = "nenek_santai", counterIndex = 0, immediate = true, pauseAutoSpawnSec = 90 })
qaRemote:InvokeServer("spawnTestCustomer", { archetypeId = "mahasiswa_skripsi", counterIndex = 0, immediate = true, pauseAutoSpawnSec = 90 })

reqSync:FireServer()
task.wait(0.65)
clientBridge:Invoke("closeAllModals")

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local pg = plot and plot:FindFirstChild("PlotGround") :: BasePart?
local c1 = plot and plot.Counters:FindFirstChild("Counter_1")
if c1 and player.Character then
	local emp1 = c1:FindFirstChild("EmployeeSpot") :: BasePart?
	if emp1 then
		player.Character:PivotTo(CFrame.new(emp1.Position + Vector3.new(-3.0, 3.0, 0)))
	end
end

local cam = Workspace.CurrentCamera
if pg and cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 66
	local originCf = pg.CFrame
	-- Sudut interior dari bukaan depan ExpansionWing_1 menatap lurus ke Counter_2 + KasirNPC_P1_C2 & tembus archway ke Counter_3 + KasirNPC_P1_C3
	local camPos = originCf:PointToWorldSpace(Vector3.new(13.6, 6.9, -12.4))
	local lookPos = originCf:PointToWorldSpace(Vector3.new(19.0, 4.3, 5.2))
	cam.CFrame = CFrame.lookAt(camPos, lookPos)
end
task.wait(0.25)

return "STAGED SHOT 2 (m2_2_expanded_wing_kasir.png): ExpansionWing_1 & 2 + R15 Kasir C2/C3 + CashStacks + active customers ready"
