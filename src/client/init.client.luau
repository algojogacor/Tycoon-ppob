--!strict
-- init.client.luau
-- Bootstrap sisi Client untuk Tycoon Loket PPOB (Pivot v1.1: Spawn Bundaran Tengah & Skala Lega).

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ClientState = require(script.ClientState)
local AudioController = require(script.AudioController)
local CustomerVisualController = require(script.CustomerVisualController)
local PrinterFXController = require(script.PrinterFXController)
local InteractionController = require(script.InteractionController)

local HUDController = require(script.UI.HUDController)
local CounterPCModal = require(script.UI.CounterPCModal)
local PaymentModal = require(script.UI.PaymentModal)
local ReceiptModal = require(script.UI.ReceiptModal)
local LoketNameModal = require(script.UI.LoketNameModal)

-- Framing kamera awal di Bundaran Tengah menghadap lurus ke Loket pemain di seberang Zebra Cross
local function frameSpawnCamera(character: Model)
	local player = Players.LocalPlayer
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if not hrp or not hrp:IsA("BasePart") then
		return
	end

	-- Tunggu sejenak sampai PlotService menempatkan karakter di BundaranSpawn
	task.wait(0.35)
	if not character.Parent then
		return
	end

	player.CameraMinZoomDistance = 4.5
	player.CameraMaxZoomDistance = 32
	local cam = Workspace.CurrentCamera
	if cam then
		local pos = hrp.Position
		local look = hrp.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude < 0.05 then
			flatLook = Vector3.new(0, 0, 1)
		else
			flatLook = flatLook.Unit
		end
		local camPos = pos - flatLook * 11.5 + Vector3.new(0, 3.8, 0)
		local lookTarget = pos + flatLook * 26.0 + Vector3.new(0, 2.2, 0)
		cam.CFrame = CFrame.lookAt(camPos, lookTarget)
	end
end

-- 1. Inisialisasi koneksi state & audio
if not ClientState.init() then
	return
end
AudioController.init()

-- 2. Bangun UI utama & seluruh drawer transaksi + kartu nama loket
local mainGui = HUDController.init()
CounterPCModal.init(mainGui)
PaymentModal.init(mainGui)
ReceiptModal.init(mainGui)
LoketNameModal.init(mainGui)

-- 3. Aktifkan controller visual 3D (NPC R15 pool + efek printer dot matrix) & routing interaksi
CustomerVisualController.init()
PrinterFXController.init()
InteractionController.init()

-- 4. Framing kamera nyaman saat spawn/respawn di Bundaran Tengah
local localPlayer = Players.LocalPlayer
localPlayer.CharacterAdded:Connect(function(char: Model)
	task.spawn(frameSpawnCamera, char)
end)
if localPlayer.Character then
	task.spawn(frameSpawnCamera, localPlayer.Character)
end

-- 5. Minta snapshot state awal + antrean aktif dari server
ClientState.requestInitialSync()
