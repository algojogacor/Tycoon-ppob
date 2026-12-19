--!strict
-- init.client.luau
-- Bootstrap sisi Client untuk Tycoon Loket PPOB (Milestone 4: Seasonal Event HUD, Sultan Draft Shop, Multi-Device UI & 6-Plot Throttling).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ClientState = require(script.ClientState)
local AudioController = require(script.AudioController)
local CustomerVisualController = require(script.CustomerVisualController)
local CursorGuard = require(script.CursorGuard)
local VoiceDict = require(script.VoiceDictationController)
local PrinterFXController = require(script.PrinterFXController)
local InteractionController = require(script.InteractionController)
local CashierView = require(script.CashierView)
local StoryController = require(script.StoryController)
local PhoneOrderController = require(script.PhoneOrderController)
local NightSecurityController = require(script.NightSecurityController)
local PanduanDuniaController = require(script.PanduanDuniaController)

local MonetizationController = require(script.MonetizationController)
local HUDController = require(script.UI.HUDController)
local KatalogMitraModal = require(script.UI.KatalogMitraModal)
local BerkasMeja = require(script.UI.BerkasMeja)
local BukuManualUI = require(script.UI.BukuManualUI)
local CounterPCModal = require(script.UI.CounterPCModal)
local PaymentModal = require(script.UI.PaymentModal)
local ReceiptModal = require(script.UI.ReceiptModal)
local ShopModal = require(script.UI.ShopModal)
local ExchangeModal = require(script.UI.ExchangeModal)
local DepositBankModal = require(script.UI.DepositBankModal)
local LoketNameModal = require(script.UI.LoketNameModal)
local QuestModal = require(script.UI.QuestModal)
local RebirthModal = require(script.UI.RebirthModal)
local BugReportUI = require(script.UI.BugReportUI)
local PhoneChatUI = require(script.UI.PhoneChatUI)
local StoryUI = require(script.UI.StoryUI)
local SapaWarga = require(script.UI.SapaWarga)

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
	if cam and not StoryController.isCameraOwned() and not CashierView.isSeated() then
		local hum = character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
		if cam.CameraType == Enum.CameraType.Fixed or cam.CameraType == Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Custom
		end
		local pos = hrp.Position
		local target = player:GetAttribute("OpeningTarget")
		local look = if typeof(target) == "Vector3" then target-pos else hrp.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude < 0.05 then
			flatLook = Vector3.new(0, 0, 1)
		else
			flatLook = flatLook.Unit
		end
		local camPos = pos - flatLook * 8 + Vector3.new(0, 6.5, 0)
		local lookTarget = pos + flatLook * 14 + Vector3.new(0, 0.6, 0)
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
MonetizationController.init()
KatalogMitraModal.init(mainGui)
CounterPCModal.init(mainGui)
PaymentModal.init(mainGui)
ReceiptModal.init(mainGui)
ShopModal.init(mainGui)
ExchangeModal.init(mainGui)
DepositBankModal.init(mainGui)
LoketNameModal.init(mainGui)
QuestModal.init(mainGui)
RebirthModal.init(mainGui)
BukuManualUI.init(mainGui)
BugReportUI.init()

-- Mutual exclusion bersih untuk modal M3 (QuestModal & RebirthModal) terhadap seluruh modal & drawer transaksi
local function closeNonM3Modals()
	InteractionController.closeTransactionDrawers()
	if BukuManualUI.isOpen() then
		BukuManualUI.close()
	end
	if BugReportUI.isOpen() then
		BugReportUI.close()
	end
	if ShopModal.isVisible() then
		ShopModal.close()
	end
	if ExchangeModal.isVisible() then
		ExchangeModal.close()
	end
	if DepositBankModal.isVisible() then
		DepositBankModal.close()
	end
	if LoketNameModal.isVisible() then
		LoketNameModal.close()
	end
	if KatalogMitraModal.isVisible() then
		KatalogMitraModal.close()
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
		if BugReportUI.isOpen() then
			BugReportUI.close()
		elseif RebirthModal.isVisible() then
			RebirthModal.close()
		elseif QuestModal.isVisible() then
			QuestModal.close()
		end
	end
end)

-- 3. Aktifkan controller visual 3D (NPC R15 antrean + duduk + karyawan + 54 warga ambient + efek printer) & interaksi
CustomerVisualController.init()
require(script.OpeningController).init()
StoryController.init(mainGui)
StoryController.setOnIntroFinished(function()
	local st = ClientState.getState()
	local hasName = typeof(st.loketName) == "string" and string.match(st.loketName, "%S") ~= nil
	if not hasName and not LoketNameModal.isVisible() then
		LoketNameModal.open()
	end
end)
PhoneOrderController.init(mainGui)
NightSecurityController.init(mainGui)
PanduanDuniaController.init(mainGui)
require(script.LoketCalendar).init()
require(script.KampungController).init()
require(script.InteriorLoket).init()
PrinterFXController.init()
InteractionController.onQuestPromptTriggered(function(prompt: ProximityPrompt)
	if not StoryController.handleQuestPrompt(prompt) then
		QuestModal.open("misi")
	end
end)
InteractionController.init()
require(script.NeighbourController).init()
require(script.BangkuController).init()

-- Aktifkan pengaman kursor & kamera terpusat + tombol pemulihan misi nyangkut
BugReportUI.setRecoverStoryCallback(StoryController.recoverStuckStep)
CursorGuard.setToastCallback(function(msg: string)
	HUDController.showToast("info", msg)
end)
CursorGuard.setForceReleaseCameraCallback(StoryController.forceReleaseCamera)
CursorGuard.registerUiChecker("cashier", CashierView.isSeated)
CursorGuard.registerUiChecker("hud_modals", HUDController.isAnyModalOpen)
CursorGuard.registerUiChecker("deposit", DepositBankModal.isVisible)
CursorGuard.registerUiChecker("exchange", ExchangeModal.isVisible)
CursorGuard.registerUiChecker("bug_report", BugReportUI.isOpen)
CursorGuard.registerUiChecker("manual_book", BukuManualUI.isOpen)
CursorGuard.registerUiChecker("phone_chat", PhoneChatUI.isPhoneOpen)
CursorGuard.registerUiChecker("night_modals", NightSecurityController.isModalOpen)
CursorGuard.registerUiChecker("story_ui", StoryUI.isAnyOpen)
CursorGuard.registerUiChecker("sapa_warga", SapaWarga.isVisible)
CursorGuard.registerUiChecker("katalog_mitra", KatalogMitraModal.isVisible)
CursorGuard.registerCameraOwner("cashier", CashierView.isSeated)
CursorGuard.registerCameraOwner("story", StoryController.isCameraOwned)
CursorGuard.init()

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

-- 6. Studio-Only Client UI Bridge (untuk verifikasi otomatis Playtest & staging screenshot M2/M3/M4; tidak pernah aktif di live!)
if RunService:IsStudio() then
	local function buildPreviewCustomerForQA(cIdx: number): ClientState.ClientCustomer
		local live = ClientState.getMyCounterCustomer(cIdx)
		if live then
			return live
		end
		local fallback: any = {
			id = "qa_preview_c" .. tostring(cIdx),
			plotIndex = ClientState.getMyPlotIndex() or 1,
			counterIndex = cIdx,
			nodeType = "counter",
			nodeIndex = cIdx,
			archetypeId = "ibu_token",
			displayName = "Bu Sari",
			greeting = "Mas beli token listrik Rp20.000 buat di rumah ya!",
			state = "WAITING_INPUT",
			patience = 75,
			patienceMax = 80,
			drainRatePerSec = 0.8,
			isFraud = false,
			fraudSuspected = false,
			supportsQris = ClientState.getUpgradeLevel("qris_unlock") >= 1,
			prefersQris = false,
			askedExactCash = false,
			postponedOnce = false,
			speedBoostUsed = false,
			timingBonusApplied = false,
			order = {
				serviceId = "token_listrik",
				idpel = "54123456789",
				billCount = 1,
				unitAmount = 20000,
				totalBill = 20000,
				baseCommission = 2500,
				paymentMethod = "cash",
				paidAmount = 50000,
				expectedChange = 30000,
				isVIP = false,
				isFraud = false,
			},
		}
		return fallback :: ClientState.ClientCustomer
	end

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
				shopTab = ShopModal.getActiveTab(),
				exchangeVisible = ExchangeModal.isVisible(),
				exchangePointId = ExchangeModal.getActivePointId(),
				depositVisible = DepositBankModal.isVisible(),
				depositChannel = DepositBankModal.getActiveChannel(),
				pcVisible = CounterPCModal.isVisible(),
				paymentVisible = PaymentModal.isVisible(),
				receiptVisible = ReceiptModal.isVisible(),
				nameModalVisible = LoketNameModal.isVisible(),
				questVisible = QuestModal.isVisible(),
				questTab = QuestModal.getActiveTab(),
				rebirthVisible = RebirthModal.isVisible(),
				manualVisible = BukuManualUI.isOpen(),
				manualSection = BukuManualUI.getActiveSectionId(),
				panduanDunia = PanduanDuniaController.getDebugState(),
				anyModalOpen = HUDController.isAnyModalOpen(),
				activeEvent = ClientState.getActiveEvent(),
				boostRemainingSec = ClientState.getBoostRemainingSec(),
				ownedPasses = ClientState.getOwnedPasses(),
				perfStats = CustomerVisualController.getPerformanceStats(),
			}, nil
		elseif action == "openShop" then
			CounterPCModal.close()
			PaymentModal.close()
			ReceiptModal.close()
			HUDController.setTransactionModalOpen(false)
			ExchangeModal.close()
			DepositBankModal.close()
			LoketNameModal.close()
			QuestModal.close()
			RebirthModal.close()
			local tab = if typeof(arg1) == "string" then (arg1 :: any) else nil
			ShopModal.open(tab)
			HUDController.setShopModalOpen(ShopModal.isVisible())
			return ShopModal.isVisible(), ShopModal.getActiveTab()
		elseif action == "closeShop" then
			ShopModal.close()
			HUDController.setShopModalOpen(false)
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
		elseif action == "openCounterPC" then
			local cIdx = tonumber(arg1) or 1
			local requireLive = (arg2 == true)
			local cust = if requireLive then ClientState.getMyCounterCustomer(cIdx) else buildPreviewCustomerForQA(cIdx)
			if not cust then
				return false, "tidak ada pelanggan di Counter_" .. tostring(cIdx)
			end
			ShopModal.close()
			HUDController.setShopModalOpen(false)
			ExchangeModal.close()
			HUDController.setExchangeModalOpen(false)
			DepositBankModal.close()
			LoketNameModal.close()
			HUDController.setNameModalOpen(false)
			QuestModal.close()
			RebirthModal.close()
			PaymentModal.close()
			ReceiptModal.close()
			CounterPCModal.open(cIdx, cust)
			HUDController.setTransactionModalOpen(CounterPCModal.isVisible())
			return CounterPCModal.isVisible(), cust.id
		elseif action == "closeCounterPC" then
			InteractionController.closeTransactionDrawers()
			return true, nil
		elseif action == "openExchange" then
			local pointId = if typeof(arg1) == "string" and arg1 ~= "" then arg1 else "tukang_parkir"
			CounterPCModal.close()
			PaymentModal.close()
			ReceiptModal.close()
			HUDController.setTransactionModalOpen(false)
			ShopModal.close()
			HUDController.setShopModalOpen(false)
			DepositBankModal.close()
			LoketNameModal.close()
			HUDController.setNameModalOpen(false)
			QuestModal.close()
			RebirthModal.close()
			ExchangeModal.open(pointId)
			HUDController.setExchangeModalOpen(ExchangeModal.isVisible())
			return ExchangeModal.isVisible(), ExchangeModal.getActivePointId()
		elseif action == "closeExchange" then
			ExchangeModal.close()
			HUDController.setExchangeModalOpen(false)
			return true, nil
		elseif action == "openDeposit" then
			CounterPCModal.close()
			PaymentModal.close()
			ReceiptModal.close()
			HUDController.setTransactionModalOpen(false)
			ShopModal.close()
			HUDController.setShopModalOpen(false)
			ExchangeModal.close()
			HUDController.setExchangeModalOpen(false)
			LoketNameModal.close()
			HUDController.setNameModalOpen(false)
			QuestModal.close()
			RebirthModal.close()
			DepositBankModal.open(if arg1 == "atm" then "atm" else "teller")
			return DepositBankModal.isVisible(), DepositBankModal.getActiveChannel()
		elseif action == "closeDeposit" then
			DepositBankModal.close()
			return true, nil
		elseif action == "submitLoketName" then
			if typeof(arg1) == "string" and arg1 ~= "" then
				LoketNameModal.submitName(arg1)
				return true, nil
			end
			return false, "nama kosong"
		elseif action == "closeNameModal" then
			LoketNameModal.close()
			HUDController.setNameModalOpen(false)
			return true, nil
		elseif action == "openPayment" or action == "openPaymentForCounter" then
			local cIdx = tonumber(arg1) or 1
			local forceQris = arg2 == true
			local cust = if action == "openPayment"
				then buildPreviewCustomerForQA(cIdx)
				else ClientState.getMyCounterCustomer(cIdx)
			if not cust then
				return false, "tidak ada pelanggan di Counter_" .. tostring(cIdx)
			end
			ShopModal.close()
			HUDController.setShopModalOpen(false)
			ExchangeModal.close()
			HUDController.setExchangeModalOpen(false)
			DepositBankModal.close()
			LoketNameModal.close()
			HUDController.setNameModalOpen(false)
			QuestModal.close()
			RebirthModal.close()
			CounterPCModal.close()
			ReceiptModal.close()
			PaymentModal.open(cIdx, cust)
			if forceQris then
				PaymentModal.setQrisView(true)
			end
			HUDController.setTransactionModalOpen(PaymentModal.isVisible())
			return PaymentModal.isVisible(), cust.id
		elseif action == "openManual" then
			local secId = if typeof(arg1) == "string" and arg1 ~= "" then arg1 else nil
			BukuManualUI.open(secId)
			return BukuManualUI.isOpen(), BukuManualUI.getActiveSectionId()
		elseif action == "closeManual" then
			BukuManualUI.close()
			return true, nil
		elseif action == "cashierAction" then
			local sub = tostring(arg1 or "getState")
			if sub == "zoomBerkas" then
				CashierView.phase("berkas")
			elseif sub == "zoomPC" then
				if not CounterPCModal.isVisible() then
					CounterPCModal.openStandalone(tonumber(arg2) or 1)
				end
				CashierView.phase("pc")
			elseif sub == "zoomPrinter" then
				CashierView.phase("struk")
			elseif sub == "askClarify" then
				BerkasMeja.askCustomerClarify(tonumber(arg2) or 1)
			elseif sub == "openBook" then
				BerkasMeja.openManualBook(if typeof(arg2) == "string" then arg2 else nil)
			end
			local showSpoken, spkName, spkQuote, spkRem = BerkasMeja.getSpokenBannerState()
			local cust = ClientState.getMyCounterCustomer(1)
			return {
				seated = CashierView.isSeated(),
				phase = CashierView.getCurrentPhase(),
				mediaType = BerkasMeja.getCurrentMediaType(),
				hasPhysicalDocument = BerkasMeja.hasPhysicalDocument(),
				isSpokenOrder = BerkasMeja.isSpokenOrder(),
				spoken = { visible = showSpoken, speaker = spkName, quote = spkQuote, remainFrac = spkRem },
				manualOpen = BukuManualUI.isOpen(),
				manualSection = BukuManualUI.getActiveSectionId(),
				panduan = PanduanDuniaController.getDebugState(),
				clientCustTotalBill = if cust and cust.order then cust.order.totalBill else nil,
				clientCustPaidAmount = if cust and cust.order then cust.order.paidAmount else nil,
			}, nil
		elseif action == "cursorDiag" then
			return CursorGuard.getDiagnostics(), nil
		elseif action == "recoverCursor" then
			CursorGuard.forceRecover(true)
			return CursorGuard.getDiagnostics(), nil
		elseif action == "voiceDiag" then
			local sample = {}
			for _, pair in ipairs({
				{ "c1", "Pak Darto" },
				{ "c2", "Pak RT" },
				{ "c3", "Bu Sari" },
				{ "c4", "Bu Ratna Posyandu" },
				{ "c5", "Mas Rafi" },
				{ "c6", "Bang Joni" },
				{ "c7", "Mbak Rani" },
				{ "c8", "Mbak Sinta" },
			}) do
				table.insert(sample, {
					name = pair[2],
					archetype = VoiceDict.pickArchetype(pair[2]),
					voiceKey = VoiceDict.pickVoiceKey(pair[1], pair[2]),
				})
			end
			return {
				voiceCount = VoiceDict.getVoiceCount(),
				voiceAvailable = VoiceDict.isVoiceAvailable(),
				isSpeaking = VoiceDict.isSpeaking(),
				samples = sample,
			}, nil
		elseif action == "closeAllModals" then
			ShopModal.close()
			HUDController.setShopModalOpen(false)
			ExchangeModal.close()
			HUDController.setExchangeModalOpen(false)
			DepositBankModal.close()
			LoketNameModal.close()
			HUDController.setNameModalOpen(false)
			QuestModal.close()
			HUDController.setQuestModalOpen(false)
			RebirthModal.close()
			HUDController.setRebirthModalOpen(false)
			BukuManualUI.close()
			if BugReportUI.isOpen() then
				pcall(BugReportUI.close)
			end
			if SapaWarga.isVisible() then
				pcall(SapaWarga.close)
			end
			StoryController.closeAll()
			PhoneOrderController.closePhone()
			NightSecurityController.closeAll()
			InteractionController.closeTransactionDrawers()
			return true, nil
		end
		return false, "unknown client bridge action: " .. tostring(action)
	end
	clientBridge.Parent = playerGui
end
