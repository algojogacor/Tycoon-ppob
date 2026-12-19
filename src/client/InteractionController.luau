--!strict
-- InteractionController.luau
-- Mengatur alur buka/tutup & transisi otomatis antar modal transaksi M1+M2 (PC -> Pembayaran -> Struk),
-- interaksi ShopModal, ExchangeModal (ProximityPrompt + auto-approach 4 ExchangePoints),
-- perbaikan cepat mesin (tombol / [E] / [F] -> RequestFixMachine), pengambilan laci komisi pegawai,
-- cek zona berdiri di belakang meja kasir, dan wayfinding beacon.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local AudioController = require(script.Parent.AudioController)
local ClientState = require(script.Parent.ClientState)
local View = require(script.Parent.CashierView)
local BukuManualUI = require(script.Parent.UI.BukuManualUI)
local BugReportUI = require(script.Parent.UI.BugReportUI)
local CounterPCModal = require(script.Parent.UI.CounterPCModal)
local DepositBankModal = require(script.Parent.UI.DepositBankModal)
local ExchangeModal = require(script.Parent.UI.ExchangeModal)
local HUDController = require(script.Parent.UI.HUDController)
local LoketNameModal = require(script.Parent.UI.LoketNameModal)
local PaymentModal = require(script.Parent.UI.PaymentModal)
local ReceiptModal = require(script.Parent.UI.ReceiptModal)
local ShopModal = require(script.Parent.UI.ShopModal)
local StoryUI = require(script.Parent.UI.StoryUI)

local InteractionController = {}

local EXCHANGE_AUTO_OPEN_DIST = 6.5
local EXCHANGE_REARM_DIST = 13.5
local EXCHANGE_MAX_STAY_DIST = 22.0

local activeCounterIndex: number? = nil
local activeCustomerId: string? = nil
local wayfindingBillboard: BillboardGui? = nil
local wayfindingText: TextLabel? = nil
local wayfindingPlotIndex: number? = nil
local dismissedExchangeVisit: { [string]: boolean } = {}
local questPromptCallback: ((ProximityPrompt) -> ())? = nil

local function computeWayfindingBeaconSize(): UDim2
	local cam = Workspace.CurrentCamera
	local vpW = if cam and cam.ViewportSize.X > 10 then cam.ViewportSize.X else 1280
	local vpH = if cam and cam.ViewportSize.Y > 10 then cam.ViewportSize.Y else 720
	local w = math.clamp(math.floor(vpW * 0.28), 168, 256)
	local h = math.clamp(math.floor(vpH * 0.08), 28, 42)
	return UDim2.fromOffset(w, h)
end

local function isPromptInMyPlot(prompt: ProximityPrompt): boolean
	local myPlotIdx = ClientState.getMyPlotIndex()
	if not myPlotIdx then
		return false
	end
	local plots = Workspace:FindFirstChild("Plots")
	local myPlot = plots and plots:FindFirstChild("Plot_" .. tostring(myPlotIdx))
	if not myPlot then
		return false
	end
	return prompt:IsDescendantOf(myPlot)
end

local function getLocalHRP(): BasePart?
	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function updateOwnPlotWayfindingBeacon()
	local myPlotIdx = ClientState.getMyPlotIndex()
	if not myPlotIdx then
		if wayfindingBillboard then
			wayfindingBillboard.Enabled = false
		end
		return
	end

	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot_" .. tostring(myPlotIdx))
	if not plot or not plot:IsA("Model") then
		return
	end

	local signSlot = plot:FindFirstChild("SignSlot")
	local targetPart = (if signSlot and signSlot:IsA("BasePart") then signSlot else plot.PrimaryPart)
	if not targetPart then
		return
	end

	if not wayfindingBillboard or wayfindingPlotIndex ~= myPlotIdx then
		if wayfindingBillboard then
			wayfindingBillboard:Destroy()
		end
		wayfindingPlotIndex = myPlotIdx

		local bb = Instance.new("BillboardGui")
		bb.Name = "OwnLoketWayfindingBeacon"
		bb.Size = computeWayfindingBeaconSize()
		bb.StudsOffset = Vector3.new(0, 6.8, 0)
		bb.AlwaysOnTop = true
		bb.LightInfluence = 0
		bb.MaxDistance = 420
		bb.Adornee = targetPart
		bb.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

		local pill = Instance.new("Frame")
		pill.Size = UDim2.fromScale(1, 1)
		local accent = plot:GetAttribute("AccentColor")
		pill.BackgroundColor3 = if typeof(accent) == "Color3" then accent else Color3.fromRGB(22, 132, 76)
		pill.BorderSizePixel = 0
		pill.Parent = bb
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0.35, 0)
		cr.Parent = pill
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(255, 250, 232)
		st.Thickness = 2
		st.Parent = pill

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.92, 0, 0.84, 0)
		lbl.Position = UDim2.new(0.04, 0, 0.08, 0)
		lbl.BackgroundTransparency = 1
		lbl.AutoLocalize = false
		lbl.RichText = false
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextScaled = true
		lbl.Text = "▼ LOKET KAMU"
		lbl.Parent = pill

		wayfindingBillboard = bb
		wayfindingText = lbl
	end

	local hrp = getLocalHRP()
	if not hrp then
		if wayfindingBillboard then
			wayfindingBillboard.Enabled = false
		end
		return
	end

	local distStuds = (hrp.Position - targetPart.Position).Magnitude
	local plotDistStuds = distStuds
	if plot.PrimaryPart then
		plotDistStuds = math.min(plotDistStuds, (hrp.Position - plot.PrimaryPart.Position).Magnitude)
	end

	if plotDistStuds < 34 or activeCounterIndex ~= nil or HUDController.isAnyModalOpen()
		or (Players.LocalPlayer:GetAttribute("OpeningStep") or 0) > 0 then
		if wayfindingBillboard then
			wayfindingBillboard.Enabled = false
		end
	else
		if wayfindingBillboard then
			wayfindingBillboard.Size = computeWayfindingBeaconSize()
			wayfindingBillboard.Enabled = true
		end
		if wayfindingText then
			local state = ClientState.getState()
			local rawLoketName = state.loketName
			local loketStr = if typeof(rawLoketName) == "string" and rawLoketName ~= ""
				then string.upper(rawLoketName)
				else "LOKET KAMU"
			local rawGang = if typeof(state.gangName) == "string" and state.gangName ~= ""
				then state.gangName
				else plot:GetAttribute("GangName")
			local gangStr = if typeof(rawGang) == "string" and rawGang ~= ""
				then string.upper(rawGang)
				else ("LOKET #" .. tostring(myPlotIdx))
			local meters = math.max(5, math.floor(distStuds * 0.3 + 0.5))
			wayfindingText.Text = string.format("▼ %s • %s (%dm)", loketStr, gangStr, meters)
		end
	end
end

local function isLocalPlayerInCashierZone(counterIndex: number, extraSlack: number?): boolean
	local slack = extraSlack or 0
	local myPlotIdx = ClientState.getMyPlotIndex()
	if not myPlotIdx then
		return false
	end
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot_" .. tostring(myPlotIdx))
	local counters = plot and plot:FindFirstChild("Counters")
	local cFolder = counters and counters:FindFirstChild("Counter_" .. tostring(counterIndex))
	local empSpot = cFolder and cFolder:FindFirstChild("EmployeeSpot")
	local custSpot = cFolder and cFolder:FindFirstChild("CustomerSpot")
	if not empSpot or not empSpot:IsA("BasePart") then
		return false
	end

	local hrp = getLocalHRP()
	if not hrp then
		return false
	end

	local empPos = empSpot.Position
	local hrpPos = hrp.Position
	if math.abs(hrpPos.Y - empPos.Y) > 6.5 then
		return false
	end

	local dx = hrpPos.X - empPos.X
	local dz = hrpPos.Z - empPos.Z
	if math.sqrt(dx * dx + dz * dz) > (8.8 + slack) then
		return false
	end

	if custSpot and custSpot:IsA("BasePart") then
		local custPos = custSpot.Position
		local planar = Vector3.new(empPos.X - custPos.X, 0, empPos.Z - custPos.Z)
		if planar.Magnitude > 0.1 then
			local deskMid = (empPos + custPos) * 0.5
			local rel = Vector3.new(hrpPos.X - deskMid.X, 0, hrpPos.Z - deskMid.Z)
			if rel:Dot(planar.Unit) < (1.6 - slack * 0.5) then
				return false
			end
		end
	end

	return true
end

local function getExchangePointPosition(pointModel: Instance): Vector3?
	local promptPart = pointModel:FindFirstChild("PromptPart")
	if promptPart and promptPart:IsA("BasePart") then
		return promptPart.Position
	end
	local npcAnchor = pointModel:FindFirstChild("NPCAnchor")
	if npcAnchor and npcAnchor:IsA("BasePart") then
		return npcAnchor.Position
	end
	if pointModel:IsA("Model") then
		return pointModel:GetPivot().Position
	end
	return nil
end

local function closeAuxiliaryModals()
	if ShopModal.isVisible() then
		ShopModal.close()
	end
	if ExchangeModal.isVisible() then
		ExchangeModal.close()
	end
	if DepositBankModal.isVisible() then
		DepositBankModal.close()
	end
end

local function closeAllTransactionModals()
	CounterPCModal.close()
	PaymentModal.close()
	ReceiptModal.close()
	View.leave()
	activeCounterIndex = nil
	activeCustomerId = nil
	HUDController.setTransactionModalOpen(false)
end

-- Selesai melayani tidak berarti berdiri. Pelanggan berikut tetap
-- memerlukan ketukan baru sebelum kamera mendekati perangkat.
local function backToSeat()
	if not activeCounterIndex or not activeCustomerId then return end
	activeCustomerId = nil
	CounterPCModal.close()
	PaymentModal.close()
	ReceiptModal.close()
	View.phase("duduk")
end

local function requestService()
	ClientState.fireServer(RemotesContract.ClientToServer.RequestStartTransaction, activeCounterIndex or 1)
end

function InteractionController.closeTransactionDrawers()
	closeAllTransactionModals()
end

function InteractionController.onQuestPromptTriggered(cb: (ProximityPrompt) -> ())
	questPromptCallback = cb
end

local function openExchangePointModal(pointId: string)
	if HUDController.isTransactionModalOpen() then
		closeAllTransactionModals()
	end
	if ShopModal.isVisible() then
		ShopModal.close()
	end
	if DepositBankModal.isVisible() then
		DepositBankModal.close()
	end
	if LoketNameModal.isVisible() then
		LoketNameModal.close()
	end
	if BukuManualUI.isOpen() then
		BukuManualUI.close()
	end
	if BugReportUI.isOpen() then
		BugReportUI.close()
	end
	AudioController.play("sfx_ui_click")
	ExchangeModal.open(pointId)
end

local function updateExchangePointsProximity()
	local map = Workspace:FindFirstChild("Map")
	local exFolder = map and map:FindFirstChild("ExchangePoints")
	if not exFolder then
		return
	end
	local hrp = getLocalHRP()
	if not hrp then
		return
	end

	local hrpPos = hrp.Position
	local openPointId = ExchangeModal.getActivePointId()

	for _, pointModel in ipairs(exFolder:GetChildren()) do
		local rawAttr = pointModel:GetAttribute("ExchangePointId")
		local pointId = if typeof(rawAttr) == "string" and rawAttr ~= "" then rawAttr else pointModel.Name
		local pos = getExchangePointPosition(pointModel)
		if not pos then
			continue
		end
		local dist = (hrpPos - pos).Magnitude

		-- Tutup otomatis bila menjauh dari batas validasi server (22 studs)
		if ExchangeModal.isVisible() and openPointId == pointId and dist > EXCHANGE_MAX_STAY_DIST then
			ExchangeModal.close()
		end

		if dist > EXCHANGE_REARM_DIST then
			dismissedExchangeVisit[pointId] = nil
		elseif dist <= EXCHANGE_AUTO_OPEN_DIST and not dismissedExchangeVisit[pointId] and not HUDController.isAnyModalOpen() and not BugReportUI.isOpen() and not StoryUI.isAnyOpen() then
			dismissedExchangeVisit[pointId] = true
			openExchangePointModal(pointId)
		end
	end
end

local function routeModalForCustomer(counterIndex: number, cust: ClientState.ClientCustomer, durationHint: number?)
	if activeCounterIndex ~= counterIndex or activeCustomerId ~= cust.id then return end

	if LoketNameModal.isVisible() then
		LoketNameModal.close()
	end
	closeAuxiliaryModals()

	local st = cust.state
	if st == "WAITING_INPUT" or st == "PROCESSING_PC" or st == "PC_STALLED" then
		PaymentModal.close()
		ReceiptModal.close()
		CounterPCModal.open(counterIndex, cust)
		if not (st == "WAITING_INPUT" and View.getCurrentPhase() == "berkas") then
			View.phase("pc")
		end
		if st == "PROCESSING_PC" and durationHint then
			CounterPCModal.showProcessing(durationHint)
		end
		HUDController.setTransactionModalOpen(true)
	elseif st == "AWAITING_PAYMENT" or st == "CASH_HANDLING" or st == "QRIS_CONFIRM" then
		CounterPCModal.close()
		ReceiptModal.close()
		PaymentModal.open(counterIndex, cust)
		View.phase("laci")
		HUDController.setTransactionModalOpen(true)
	elseif st == "READY_TO_PRINT" or st == "PRINTING_RECEIPT" or st == "PRINTER_JAMMED" or st == "READY_HANDOVER" then
		CounterPCModal.close()
		PaymentModal.close()
		ReceiptModal.open(counterIndex, cust, durationHint)
		View.phase("struk")
		HUDController.setTransactionModalOpen(true)
	else
		backToSeat()
	end
end

local function triggerQuickFixActiveDisruption(): boolean
	local list = ClientState.getActiveDisruptions()
	local top = list[1]
	if not top then
		return false
	end
	AudioController.play("sfx_ui_click")
	ClientState.requestFixMachine(top.kind, top.counterIndex)
	return true
end

function InteractionController.init()
	local function onManualClose()
		closeAllTransactionModals()
	end

	CounterPCModal.onClosed(onManualClose)
	PaymentModal.onClosed(onManualClose)
	ReceiptModal.onClosed(onManualClose)
	PaymentModal.onInfoToast(function(msg: string)
		HUDController.showToast("info", msg)
	end)
	ReceiptModal.onInfoToast(function(lvl: string, msg: string)
		HUDController.showToast(lvl :: any, msg)
	end)

	-- Sinkronisasi lifecycle ShopModal & ExchangeModal dengan HUDController
	ShopModal.onOpened(function()
		if ExchangeModal.isVisible() then
			ExchangeModal.close()
		end
		if LoketNameModal.isVisible() then
			LoketNameModal.close()
		end
		HUDController.setShopModalOpen(true)
	end)
	ShopModal.onClosed(function()
		HUDController.setShopModalOpen(false)
	end)
	ShopModal.onRenameClicked(function()
		LoketNameModal.open()
	end)
	ShopModal.onDraftNotice(function(noticeText: string)
		HUDController.showToast("info", noticeText)
	end)

	ExchangeModal.onOpened(function()
		HUDController.setExchangeModalOpen(true)
	end)
	ExchangeModal.onClosed(function()
		local closedId = ExchangeModal.getActivePointId()
		if closedId then
			dismissedExchangeVisit[closedId] = true
		end
		HUDController.setExchangeModalOpen(false)
	end)

	HUDController.onCloseAuxiliaryModals(closeAuxiliaryModals)

	-- Tombol-tombol HUD M1 + M2
	HUDController.onServeButtonClicked(requestService)
	HUDController.onToggleLoketOpenClicked(function()
		local toggleRemote = ((RemotesContract.ClientToServer :: any).RequestToggleLoketOpen :: string?) or "RequestToggleLoketOpen"
		ClientState.fireServer(toggleRemote)
	end)
	HUDController.onShopButtonClicked(function()
		ShopModal.toggle()
	end)
	HUDController.onCollectTrayClicked(function()
		ClientState.requestCollectTray()
	end)
	HUDController.onFixDisruptionClicked(function(kind: string, counterIndex: number)
		ClientState.requestFixMachine(kind, counterIndex)
	end)

	local beaconViewportConn: RBXScriptConnection? = nil
	local function bindBeaconViewport(cam: Camera?)
		if beaconViewportConn then
			beaconViewportConn:Disconnect()
			beaconViewportConn = nil
		end
		if cam then
			beaconViewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				if wayfindingBillboard then
					wayfindingBillboard.Size = computeWayfindingBeaconSize()
				end
			end)
		end
	end
	bindBeaconViewport(Workspace.CurrentCamera)
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindBeaconViewport(Workspace.CurrentCamera)
		if wayfindingBillboard then
			wayfindingBillboard.Size = computeWayfindingBeaconSize()
		end
	end)

	-- Tangani ProximityPrompt di sisi client untuk 4 ExchangePoints, QuestPrompt, CollectPrompt, dan gangguan fisik
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, triggerPlayer: Player)
		if triggerPlayer ~= Players.LocalPlayer then
			return
		end

		if prompt.Name == "ExchangePrompt" then
			local parentModel = prompt.Parent and prompt.Parent.Parent
			if parentModel then
				local attrId = parentModel:GetAttribute("ExchangePointId")
				local pointId = if typeof(attrId) == "string" and attrId ~= "" then attrId else parentModel.Name
				dismissedExchangeVisit[pointId] = true
				openExchangePointModal(pointId)
			end
		elseif prompt.Name == "QuestPrompt" then
			if LoketNameModal.isVisible() then
				LoketNameModal.close()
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
			if BukuManualUI.isOpen() then
				BukuManualUI.close()
			end
			if BugReportUI.isOpen() then
				BugReportUI.close()
			end
			closeAllTransactionModals()
			AudioController.play("sfx_ui_click")
			if questPromptCallback then
				questPromptCallback(prompt)
			end
		elseif
			prompt.Name == "CollectPrompt"
			or prompt.Name == "MCBPrompt"
			or prompt.Name == "RouterPrompt"
			or prompt.Name == "RestModePrompt"
			or prompt.Name == "CounterPrompt"
		then
			if not isPromptInMyPlot(prompt) then
				return
			end
			if prompt.Name == "CollectPrompt" then
				AudioController.play("sfx_coin_reward")
				-- EmployeeService sudah mengikat CollectPrompt.Triggered di server; kirim fallback hanya bila belum terikat
				if prompt:GetAttribute("EmployeeBound") ~= true then
					local counterFolder = prompt.Parent and prompt.Parent.Parent
					local cIdx = if counterFolder then tonumber(counterFolder:GetAttribute("CounterIndex")) else nil
					ClientState.requestCollectTray(cIdx)
				end
			elseif prompt.Name == "MCBPrompt" then
				AudioController.play("sfx_ui_click")
				if prompt:GetAttribute("DisruptionBound") ~= true then
					ClientState.requestFixMachine("MCB_JEGLEK", 1)
				end
			elseif prompt.Name == "RouterPrompt" then
				AudioController.play("sfx_ui_click")
				if prompt:GetAttribute("DisruptionBound") ~= true then
					ClientState.requestFixMachine("ROUTER_DOWN", 1)
				end
			elseif prompt.Name == "RestModePrompt" or prompt.Name == "CounterPrompt" then
				AudioController.play("sfx_ui_click")
			end
		end
	end)

	-- Shortcut keyboard ramah PC (roblox-input: tombol B untuk Toko, F/E untuk perbaikan gangguan aktif, Esc/Gamepad B tutup modal)
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
			return
		end

		local kc = input.KeyCode
		if kc == Enum.KeyCode.ButtonB or (activeCounterIndex and kc == Enum.KeyCode.Q) then
			if kc == Enum.KeyCode.ButtonB and (BugReportUI.isOpen() or StoryUI.isAnyOpen()) then
				return
			end
			if BukuManualUI.isOpen() then
				BukuManualUI.close()
			elseif ShopModal.isVisible() then
				ShopModal.close()
			elseif DepositBankModal.isVisible() then
				DepositBankModal.close()
			elseif ExchangeModal.isVisible() then
				ExchangeModal.close()
			elseif LoketNameModal.isVisible() then
				LoketNameModal.close()
			elseif activeCounterIndex ~= nil then
				closeAllTransactionModals()
			end
			return
		end

		if gameProcessed or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end

		if kc == Enum.KeyCode.B then
			if ShopModal.isVisible() then
				AudioController.play("sfx_ui_click")
				ShopModal.close()
			elseif not HUDController.isAnyModalOpen() and not BugReportUI.isOpen() and not StoryUI.isAnyOpen() then
				AudioController.play("sfx_ui_click")
				ShopModal.open()
			end
		elseif kc == Enum.KeyCode.F then
			if not CounterPCModal.isVisible() then
				triggerQuickFixActiveDisruption()
			end
		elseif kc == Enum.KeyCode.E then
			-- Bila ada gangguan aktif saat berdiri di zona loket & tidak ada modal transaksi terbuka, [E] juga bisa bantu cepat
			if not HUDController.isAnyModalOpen() and isLocalPlayerInCashierZone(1, 4.0) then
				local active = ClientState.getActiveDisruptions()
				local top = active[1]
				if top and (top.kind == "PC_STALLED" or top.kind == "PRINTER_JAMMED" or top.kind == "ROUTER_DOWN" or top.kind == "MCB_JEGLEK") then
					local cust = ClientState.getMyCounterCustomer(1)
					if not cust or cust.state == "PC_STALLED" or cust.state == "PRINTER_JAMMED" then
						triggerQuickFixActiveDisruption()
					end
				end
			end
		end
	end)

	-- Pantau posisi pemain terhadap zona kasir, wayfinding beacon, & kedekatan 4 ExchangePoints tiap 0.2 detik
	task.spawn(function()
		while true do
			local inZone = isLocalPlayerInCashierZone(1, 0)
			View.preview()
			HUDController.setAtCashierZone(inZone)
			if activeCounterIndex and not isLocalPlayerInCashierZone(activeCounterIndex, 1.0) then
				closeAllTransactionModals()
			elseif activeCounterIndex then
				View.refresh(activeCounterIndex)
			end
			updateOwnPlotWayfindingBeacon()
			updateExchangePointsProximity()
			task.wait(0.2)
		end
	end)

	-- Event dari server saat prompt ditekan atau tahap transaksi / gangguan berpindah
	ClientState.onFX(function(packet)
		local myPlot = ClientState.getMyPlotIndex()
		local kind = packet.kind
		local payload = packet.payload or {}

		if kind == "open_exchange_ui" and typeof(payload.pointId) == "string" then
			openExchangePointModal(payload.pointId)
			return
		end

		if not myPlot or packet.plotIndex ~= myPlot then
			return
		end

		local cIdx = tonumber(packet.counterIndex) or 1

		if kind == "open_counter_ui" then
			local cust = ClientState.getMyCounterCustomer(cIdx)
			if cust and cust.id == payload.customerId and isLocalPlayerInCashierZone(cIdx,1)
				and (not activeCounterIndex or activeCounterIndex == cIdx)
				and View.enter(cIdx, closeAllTransactionModals, requestService) then
				activeCounterIndex, activeCustomerId = cIdx, cust.id
				routeModalForCustomer(cIdx, cust, nil)
			elseif payload.customerId == nil and isLocalPlayerInCashierZone(cIdx, 1)
				and (not activeCounterIndex or activeCounterIndex == cIdx)
				and View.enter(cIdx, closeAllTransactionModals, requestService) then
				activeCounterIndex, activeCustomerId = cIdx, nil
				if LoketNameModal.isVisible() then
					LoketNameModal.close()
				end
				closeAuxiliaryModals()
				PaymentModal.close()
				ReceiptModal.close()
				CounterPCModal.openStandalone(cIdx)
				View.phase("pc")
				HUDController.setTransactionModalOpen(true)
			end
		elseif kind == "pc_processing" or kind == "speed_boost_hit" then
			if activeCounterIndex == cIdx then
				local dur = tonumber(payload.newRemaining) or tonumber(payload.duration) or 1.6
				CounterPCModal.showProcessing(dur)
			end
		elseif
			kind == "pc_ready_cash"
			or kind == "payment_accepted"
			or kind == "qris_scan_start"
			or kind == "qris_ready"
			or kind == "payment_method_changed"
			or kind == "exact_cash_accepted"
			or kind == "change_shortfall_demand"
			or kind == "dotmatrix_start"
			or kind == "dotmatrix_done"
			or kind == "pc_stalled"
			or kind == "printer_jammed"
			or kind == "paper_jam"
			or kind == "disruption_started"
			or kind == "disruption_progress"
			or kind == "disruption_fixed"
		then
			if activeCounterIndex == cIdx then
				local cust = ClientState.getMyCounterCustomer(cIdx)
				if
					not activeCustomerId
					and cust
					and payload.phoneOrderId == nil
					and payload.source ~= "phone"
					and (
						(typeof(payload.customerId) == "string" and cust.id == payload.customerId)
						or (
							payload.customerId == nil
							and (
								kind == "pc_ready_cash"
								or kind == "payment_accepted"
								or kind == "qris_scan_start"
								or kind == "qris_ready"
								or kind == "change_shortfall_demand"
							)
						)
					)
				then
					activeCustomerId = cust.id
				end
				if activeCustomerId and cust then
					routeModalForCustomer(cIdx, cust, tonumber(payload.duration))
				end
			end
		elseif kind == "loket_closed" then
			closeAllTransactionModals()
			AudioController.stop("sfx_dotmatrix_print")
		elseif kind == "handover" or kind == "fraud_rejected" or kind == "fraud_scammed" or kind == "customer_postponed" then
			if activeCounterIndex == cIdx then
				backToSeat()
			end
		end
	end)

	ClientState.onCustomerChanged(function(evtKind, cust, removedInfo)
		if not activeCustomerId then
			if
				evtKind ~= "removed"
				and activeCounterIndex ~= nil
				and cust
				and cust.nodeType == "counter"
				and cust.counterIndex == activeCounterIndex
				and cust.state == "WAITING_INPUT"
				and (CounterPCModal.isVisible() or View.getCurrentPhase() == "pc" or View.getCurrentPhase() == "berkas")
			then
				activeCustomerId = cust.id
				CounterPCModal.open(activeCounterIndex, cust)
				View.refresh(activeCounterIndex)
			end
			return
		end

		if evtKind == "removed" then
			local remId = if removedInfo then removedInfo.id elseif cust then cust.id else nil
			if remId == activeCustomerId then
				backToSeat()
			end
			return
		end

		if cust and cust.id == activeCustomerId and activeCounterIndex then
			if
				cust.state == "LEAVING_HAPPY"
				or cust.state == "LEAVING_ANGRY"
				or cust.state == "COMPLETED"
				or cust.state == "FRAUD_REJECTED"
				or cust.state == "POSTPONED"
			then
				backToSeat()
			else
				routeModalForCustomer(activeCounterIndex, cust, nil)
			end
		end
	end)
end

return InteractionController
