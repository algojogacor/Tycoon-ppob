--!strict
-- init.client.luau
-- Bootstrap sisi Client untuk Tycoon Loket PPOB (Milestone 3 + v1.1 Retention: QuestModal, RebirthModal, HUD M3).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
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
local ShopModal = require(script.UI.ShopModal)
local ExchangeModal = require(script.UI.ExchangeModal)
local LoketNameModal = require(script.UI.LoketNameModal)
local QuestModal = require(script.UI.QuestModal)
local RebirthModal = require(script.UI.RebirthModal)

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

-- 1. Inisialisasi koneksi state & audio SoundGroup + SoundBank 3-take rotation
if not ClientState.init() then
	return
end
AudioController.init()

-- 2. Bangun UI utama, seluruh drawer transaksi (<=38%), ShopModal, ExchangeModal, LoketNameModal, QuestModal & RebirthModal
local mainGui = HUDController.init()
CounterPCModal.init(mainGui)
PaymentModal.init(mainGui)
ReceiptModal.init(mainGui)
ShopModal.init(mainGui)
ExchangeModal.init(mainGui)
LoketNameModal.init(mainGui)
QuestModal.init(mainGui)
RebirthModal.init(mainGui)

-- Mutual exclusion bersih untuk modal M3 (QuestModal & RebirthModal) terhadap seluruh modal & drawer transaksi
local function closeNonM3Modals()
	if CounterPCModal.isVisible() then
		CounterPCModal.close()
	end
	if PaymentModal.isVisible() then
		PaymentModal.close()
	end
	if ReceiptModal.isVisible() then
		ReceiptModal.close()
	end
	if HUDController.isTransactionModalOpen() then
		HUDController.setTransactionModalOpen(false)
	end
	if ShopModal.isVisible() then
		ShopModal.close()
	end
	if ExchangeModal.isVisible() then
		ExchangeModal.close()
	end
	if LoketNameModal.isVisible() then
		LoketNameModal.close()
	end
end

QuestModal.onOpened(function()
	closeNonM3Modals()
	if RebirthModal.isVisible() then
		RebirthModal.close()
	end
	HUDController.setQuestModalOpen(true)
end)
QuestModal.onClosed(function()
	HUDController.setQuestModalOpen(false)
end)

RebirthModal.onOpened(function()
	closeNonM3Modals()
	if QuestModal.isVisible() then
		QuestModal.close()
	end
	HUDController.setRebirthModalOpen(true)
end)
RebirthModal.onClosed(function()
	HUDController.setRebirthModalOpen(false)
end)

HUDController.onCloseM3Modals(function()
	if QuestModal.isVisible() then
		QuestModal.close()
	end
	if RebirthModal.isVisible() then
		RebirthModal.close()
	end
end)

HUDController.onQuestButtonClicked(function()
	QuestModal.toggle()
end)

HUDController.onRebirthButtonClicked(function()
	RebirthModal.toggle()
end)

-- Tutup QuestModal / RebirthModal lewat Gamepad ButtonB (selaras roblox-ui)
UserInputService.InputBegan:Connect(function(input: InputObject)
	if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
		return
	end
	if input.KeyCode == Enum.KeyCode.ButtonB then
		if RebirthModal.isVisible() then
			RebirthModal.close()
		elseif QuestModal.isVisible() then
			QuestModal.close()
		end
	end
end)

-- 3. Aktifkan controller visual 3D (NPC R15 antrean + duduk + karyawan + 54 warga ambient + efek printer) & interaksi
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

-- 6. Studio-Only Client UI Bridge (untuk verifikasi otomatis Playtest & staging screenshot M2/M3; tidak pernah aktif di live!)
if RunService:IsStudio() then
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local oldBridge = playerGui:FindFirstChild("_StudioClientBridge")
	if oldBridge then
		oldBridge:Destroy()
	end
	local clientBridge = Instance.new("BindableFunction")
	clientBridge.Name = "_StudioClientBridge"
	clientBridge.OnInvoke = function(action: string, arg1: any, arg2: any): (any, any)
		if action == "getUIState" then
			return {
				shopVisible = ShopModal.isVisible(),
				exchangeVisible = ExchangeModal.isVisible(),
				exchangePointId = ExchangeModal.getActivePointId(),
				pcVisible = CounterPCModal.isVisible(),
				paymentVisible = PaymentModal.isVisible(),
				receiptVisible = ReceiptModal.isVisible(),
				nameModalVisible = LoketNameModal.isVisible(),
				questVisible = QuestModal.isVisible(),
				questTab = QuestModal.getActiveTab(),
				rebirthVisible = RebirthModal.isVisible(),
				anyModalOpen = HUDController.isAnyModalOpen(),
			}, nil
		elseif action == "openShop" then
			CounterPCModal.close()
			PaymentModal.close()
			ReceiptModal.close()
			HUDController.setTransactionModalOpen(false)
			ExchangeModal.close()
			LoketNameModal.close()
			QuestModal.close()
			RebirthModal.close()
			local tab = if typeof(arg1) == "string" then (arg1 :: any) else nil
			ShopModal.open(tab)
			return ShopModal.isVisible(), nil
		elseif action == "closeShop" then
			ShopModal.close()
			return true, nil
		elseif action == "openQuest" then
			closeNonM3Modals()
			RebirthModal.close()
			local tabId = if typeof(arg1) == "string" then arg1 else nil
			QuestModal.open(tabId)
			return QuestModal.isVisible(), QuestModal.getActiveTab()
		elseif action == "closeQuest" then
			QuestModal.close()
			return true, nil
		elseif action == "openRebirth" then
			closeNonM3Modals()
			QuestModal.close()
			RebirthModal.open()
			return RebirthModal.isVisible(), nil
		elseif action == "closeRebirth" then
			RebirthModal.close()
			return true, nil
		elseif action == "openExchange" then
			if typeof(arg1) ~= "string" or arg1 == "" then
				return false, "pointId wajib string"
			end
			CounterPCModal.close()
			PaymentModal.close()
			ReceiptModal.close()
			HUDController.setTransactionModalOpen(false)
			ShopModal.close()
			LoketNameModal.close()
			QuestModal.close()
			RebirthModal.close()
			ExchangeModal.open(arg1)
			return ExchangeModal.isVisible(), ExchangeModal.getActivePointId()
		elseif action == "closeExchange" then
			ExchangeModal.close()
			return true, nil
		elseif action == "submitLoketName" then
			if typeof(arg1) == "string" and arg1 ~= "" then
				LoketNameModal.submitName(arg1)
				return true, nil
			end
			return false, "nama kosong"
		elseif action == "closeNameModal" then
			LoketNameModal.close()
			return true, nil
		elseif action == "openPaymentForCounter" then
			local cIdx = tonumber(arg1) or 1
			local forceQris = arg2 == true
			local cust = ClientState.getMyCounterCustomer(cIdx)
			if not cust then
				return false, "tidak ada pelanggan di Counter_" .. tostring(cIdx)
			end
			ShopModal.close()
			ExchangeModal.close()
			LoketNameModal.close()
			QuestModal.close()
			RebirthModal.close()
			CounterPCModal.close()
			ReceiptModal.close()
			PaymentModal.open(cIdx, cust)
			if forceQris then
				PaymentModal.setQrisView(true)
			end
			HUDController.setTransactionModalOpen(true)
			return PaymentModal.isVisible(), cust.id
		elseif action == "closeAllModals" then
			ShopModal.close()
			ExchangeModal.close()
			LoketNameModal.close()
			QuestModal.close()
			RebirthModal.close()
			CounterPCModal.close()
			PaymentModal.close()
			ReceiptModal.close()
			HUDController.setTransactionModalOpen(false)
			return true, nil
		end
		return false, "unknown client bridge action: " .. tostring(action)
	end
	clientBridge.Parent = playerGui
end
