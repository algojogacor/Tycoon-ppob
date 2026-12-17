--!strict
-- tools/m2_qa/stage_shot_5.luau
-- Menata adegan Screenshot #5 (m2_5_mobile_qris_drawer.png) di Client context saat Play mode:
-- Menampilkan bottom-docked PaymentDrawer (<= 38% tinggi layar!) dalam tampilan QRIS (standee QR + garis scan hijau)
-- tanpa tumpang tindih dengan HUD atas, sementara pelanggan R15 berdiri di depan Counter_1 & Standee QRIS 3D.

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
qaRemote:InvokeServer("setClockTime", 10.4, 4) -- Kamis Pagi Cerah (Dompet Digital Ramai!)
qaRemote:InvokeServer("setUpgrade", "qris_unlock", 1)
qaRemote:InvokeServer("setUpgrade", "pc_level", 5)
qaRemote:InvokeServer("setUpgrade", "printer_level", 5)

-- Spawn pelanggan karyawan_qris tepat di Counter_1 dan langsung majukan ke tahap CASH_HANDLING
qaRemote:InvokeServer("clearCustomers", 90)
local okSpawn, cust = qaRemote:InvokeServer("spawnTestCustomer", {
	archetypeId = "karyawan_qris",
	serviceId = "ewallet",
	paymentMethod = "qris",
	counterIndex = 1,
	immediate = true,
	pauseAutoSpawnSec = 90,
})
assert(okSpawn == true and typeof(cust) == "table", "Gagal spawn karyawan_qris di Counter_1!")
qaRemote:InvokeServer("setCustomerState", cust.id, "CASH_HANDLING")
reqSync:FireServer()
task.wait(0.45)

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local c1 = plot and plot.Counters:FindFirstChild("Counter_1")
local empSpot = c1 and c1:FindFirstChild("EmployeeSpot") :: BasePart?
local custSpot = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?
local qrisAnchor = c1 and c1:FindFirstChild("QRISAnchor") :: BasePart?

if empSpot and custSpot and player.Character then
	local toFront = Vector3.new(custSpot.Position.X - empSpot.Position.X, 0, custSpot.Position.Z - empSpot.Position.Z)
	if toFront.Magnitude < 0.1 then
		toFront = Vector3.new(0, 0, -1)
	else
		toFront = toFront.Unit
	end
	local rightVec = Vector3.yAxis:Cross(toFront).Unit

	-- Tempatkan pemain di sisi belakang meja agar kamera kasir first-person/over-desk melihat pelanggan + standee QRIS 3D bebas halangan!
	local standPos = empSpot.Position - rightVec * 2.8 + Vector3.new(0, 3.0, 0)
	player.Character:PivotTo(CFrame.lookAt(standPos, custSpot.Position + Vector3.new(0, 3.0, 0)))

	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = 64
		local camPos = empSpot.Position + rightVec * 0.8 + Vector3.new(0, 5.2, 0)
		local deskTarget = if qrisAnchor
			then (qrisAnchor.Position * 0.45 + custSpot.Position * 0.55 + Vector3.new(0, 2.6, 0))
			else (custSpot.Position + Vector3.new(0, 3.4, 0))
		cam.CFrame = CFrame.lookAt(camPos, deskTarget)
	end
end

local okOpen = clientBridge:Invoke("openPaymentForCounter", 1, true)
assert(okOpen == true, "Gagal membuka PaymentDrawer mode QRIS di Counter_1!")
task.wait(0.25)

local payDrawer = player.PlayerGui:FindFirstChild("PaymentDrawer", true) :: Frame?
local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
local hPct = if payDrawer and vp.Y > 0 then (payDrawer.AbsoluteSize.Y / vp.Y) * 100 else 0

return string.format(
	"STAGED SHOT 5 (m2_5_mobile_qris_drawer.png): Viewport=%dx%d | PaymentDrawerHeight=%.1f%% (limit <=38%%) | QRIS view active",
	math.floor(vp.X),
	math.floor(vp.Y),
	hPct
)
