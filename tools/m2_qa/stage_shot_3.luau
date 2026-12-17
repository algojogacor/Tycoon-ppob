--!strict
-- tools/m2_qa/stage_shot_3.luau
-- Menata adegan Screenshot #3 (m2_3_disruption_kucing_mcb.png) di Client context saat Play mode:
-- Menampilkan cameo 3D kucing_tidur lelap di atas ActivePrinter (PRINTER_JAMMED) +
-- kotak MCB dinding menyala merah & interior redup (MCB_JEGLEK) + Disruption Alert Banner merah di HUD.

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
qaRemote:InvokeServer("clearCustomers", 90)
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 15.8, 3) -- Sore hangat kontras dengan lampu interior redup & LED merah MCB/Printer
qaRemote:InvokeServer("setUpgrade", "printer_level", 3)
qaRemote:InvokeServer("setUpgrade", "pc_level", 4)

-- Picu kedua gangguan ikonik sekaligus: PRINTER_JAMMED (kucing_tidur 3D) + MCB_JEGLEK (saklar MCB merah + banner peringatan)
qaRemote:InvokeServer("triggerDisruption", "PRINTER_JAMMED", 1)
qaRemote:InvokeServer("triggerDisruption", "MCB_JEGLEK", 1)
reqSync:FireServer()
task.wait(0.45)
clientBridge:Invoke("closeAllModals")

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local c1 = plot and plot.Counters:FindFirstChild("Counter_1")
local printerAnchor = c1 and c1:FindFirstChild("PrinterAnchor") :: BasePart?
local empSpot = c1 and c1:FindFirstChild("EmployeeSpot") :: BasePart?
local custSpot = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?
local mcbAnchor = plot and plot:FindFirstChild("MCBAnchor") :: BasePart?

if empSpot and custSpot and printerAnchor and mcbAnchor then
	local toBack = Vector3.new(empSpot.Position.X - custSpot.Position.X, 0, empSpot.Position.Z - custSpot.Position.Z)
	if toBack.Magnitude < 0.1 then
		toBack = Vector3.new(0, 0, 1)
	else
		toBack = toBack.Unit
	end
	local rightVec = toBack:Cross(Vector3.yAxis).Unit

	-- Geser avatar pemain agar tidak menghalangi kotak MCB di dinding belakang kasir
	if player.Character then
		player.Character:PivotTo(CFrame.new(empSpot.Position - rightVec * 6.5 + Vector3.new(0, 3.0, 0)))
	end

	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = 56
		local pPos = printerAnchor.Position
		local mPos = mcbAnchor.Position
		local camPos = pPos - toBack * 5.2 + rightVec * 2.8 + Vector3.new(0, 2.0, 0)
		local focusPos = (pPos * 0.62 + mPos * 0.38) + Vector3.new(0, 0.35, 0)
		cam.CFrame = CFrame.lookAt(camPos, focusPos)
	end
end

local hasCat = printerAnchor ~= nil and printerAnchor:FindFirstChild("KucingTidurDisruption") ~= nil
task.wait(0.2)

return string.format(
	"STAGED SHOT 3 (m2_3_disruption_kucing_mcb.png): KucingTidurDisruption=%s | MCBTripped=%s | HUD Alert Banner active",
	tostring(hasCat),
	tostring(plot and plot:GetAttribute("MCBTripped"))
)
