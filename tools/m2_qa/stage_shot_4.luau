--!strict
-- tools/m2_qa/stage_shot_4.luau
-- Menata adegan Screenshot #4 (m2_4_exchange_modal.png) di Client context saat Play mode:
-- Teleport pemain ke depan Tukang Parkir Alun-Alun (Bang Joni R15) & membuka ExchangeModal
-- lengkap dengan strip stok 7 pecahan laci kasir + pilihan paket receh Rp1.000/Rp2.000/Rp5.000.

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
qaRemote:InvokeServer("setClockTime", 9.8, 2) -- Selasa Pagi Cerah
qaRemote:InvokeServer("setDrawerStock", {
	["1000"] = 2,
	["2000"] = 3,
	["5000"] = 6,
	["10000"] = 8,
	["20000"] = 5,
	["50000"] = 3,
	["100000"] = 1,
})

local exPoint = Workspace.Map.ExchangePoints:FindFirstChild("tukang_parkir")
local promptPart = exPoint and (exPoint:FindFirstChild("PromptPart") or exPoint:FindFirstChild("NPCAnchor")) :: BasePart?
local npcAnchor = exPoint and exPoint:FindFirstChild("NPCAnchor") :: BasePart?
assert(promptPart, "Workspace.Map.ExchangePoints.tukang_parkir tidak ditemukan!")

local char = player.Character or player.CharacterAdded:Wait()
local npcPos = if npcAnchor then npcAnchor.Position else promptPart.Position
local standPos = promptPart.Position + Vector3.new(-3.2, 3.0, 3.8)
char:PivotTo(CFrame.lookAt(standPos, Vector3.new(npcPos.X, standPos.Y, npcPos.Z)))
task.wait(0.4)

local cam = Workspace.CurrentCamera
if cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 62
	local camPos = npcPos + Vector3.new(-6.5, 4.2, 10.5)
	local lookPos = npcPos + Vector3.new(0, 2.2, 0)
	cam.CFrame = CFrame.lookAt(camPos, lookPos)
end

reqSync:FireServer()
task.wait(0.2)
clientBridge:Invoke("openExchange", "tukang_parkir")
task.wait(0.25)

return "STAGED SHOT 4 (m2_4_exchange_modal.png): Player at Tukang Parkir Alun-Alun + ExchangeModal open"
