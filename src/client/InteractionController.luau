--!strict
-- InteractionController.luau
-- Mengatur alur buka/tutup & transisi otomatis antar modal transaksi (PC -> Pembayaran -> Struk),
-- cek zona berdiri di belakang meja kasir (sinkron dengan validasi server), dan auto-close bila menjauh.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local ClientState = require(script.Parent.ClientState)
local HUDController = require(script.Parent.UI.HUDController)
local CounterPCModal = require(script.Parent.UI.CounterPCModal)
local PaymentModal = require(script.Parent.UI.PaymentModal)
local ReceiptModal = require(script.Parent.UI.ReceiptModal)
local LoketNameModal = require(script.Parent.UI.LoketNameModal)

local InteractionController = {}

local activeCounterIndex: number? = nil
local activeCustomerId: string? = nil
local wayfindingBillboard: BillboardGui? = nil
local wayfindingText: TextLabel? = nil
local wayfindingPlotIndex: number? = nil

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
		bb.Size = UDim2.fromOffset(268, 44)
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

	local lp = Players.LocalPlayer
	local hrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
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

	-- Sembunyikan otomatis begitu pemain dekat kavling 68x56 (< 34 studs) atau ada modal/drawer terbuka
	if plotDistStuds < 34 or activeCounterIndex ~= nil or HUDController.isAnyModalOpen() then
		if wayfindingBillboard then
			wayfindingBillboard.Enabled = false
		end
	else
		if wayfindingBillboard then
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

-- Cek sisi client apakah pemain berdiri di zona belakang meja kasir loketnya sendiri
-- (Server tetap memvalidasi 100% secara otoritatif di PlotService.isPlayerBehindOwnCounter!)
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

	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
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

local function closeAllTransactionModals()
	CounterPCModal.close()
	PaymentModal.close()
	ReceiptModal.close()
	activeCounterIndex = nil
	activeCustomerId = nil
	HUDController.setTransactionModalOpen(false)
end

local function routeModalForCustomer(counterIndex: number, cust: ClientState.ClientCustomer, durationHint: number?)
	activeCounterIndex = counterIndex
	activeCustomerId = cust.id

	if LoketNameModal.isVisible() then
		LoketNameModal.close()
	end

	local st = cust.state
	if st == "WAITING_INPUT" or st == "PROCESSING_PC" then
		PaymentModal.close()
		ReceiptModal.close()
		CounterPCModal.open(counterIndex, cust)
		if st == "PROCESSING_PC" and durationHint then
			CounterPCModal.showProcessing(durationHint)
		end
		HUDController.setTransactionModalOpen(true)
	elseif st == "CASH_HANDLING" then
		CounterPCModal.close()
		ReceiptModal.close()
		PaymentModal.open(counterIndex, cust)
		HUDController.setTransactionModalOpen(true)
	elseif st == "READY_TO_PRINT" or st == "PRINTING_RECEIPT" or st == "READY_HANDOVER" then
		CounterPCModal.close()
		PaymentModal.close()
		ReceiptModal.open(counterIndex, cust, durationHint)
		HUDController.setTransactionModalOpen(true)
	else
		closeAllTransactionModals()
	end
end

function InteractionController.init()
	local function onManualClose()
		activeCounterIndex = nil
		activeCustomerId = nil
		HUDController.setTransactionModalOpen(false)
	end

	CounterPCModal.onClosed(onManualClose)
	PaymentModal.onClosed(onManualClose)
	ReceiptModal.onClosed(onManualClose)

	-- Tombol pintasan "LAYANI LOKET 1" di HUD (tetap kirim ke server agar server memberi feedback toast bila di luar zona)
	HUDController.onServeButtonClicked(function()
		ClientState.fireServer(RemotesContract.ClientToServer.RequestStartTransaction, 1)
	end)

	-- Pantau posisi pemain terhadap zona belakang meja kasir & wayfinding beacon tiap 0.2 detik
	task.spawn(function()
		while true do
			local inZone = isLocalPlayerInCashierZone(1, 0)
			HUDController.setAtCashierZone(inZone)
			if activeCounterIndex and not isLocalPlayerInCashierZone(activeCounterIndex, 1.0) then
				closeAllTransactionModals()
			end
			updateOwnPlotWayfindingBeacon()
			task.wait(0.2)
		end
	end)

	-- Event dari server saat prompt ditekan atau tahap transaksi berpindah
	ClientState.onFX(function(packet)
		local myPlot = ClientState.getMyPlotIndex()
		if not myPlot or packet.plotIndex ~= myPlot then
			return
		end

		local kind = packet.kind
		local cIdx = tonumber(packet.counterIndex) or 1
		local payload = packet.payload or {}

		if kind == "open_counter_ui" then
			local cust = ClientState.getMyCounterCustomer(cIdx)
			if cust then
				routeModalForCustomer(cIdx, cust, nil)
			end
		elseif kind == "pc_processing" then
			if activeCounterIndex == cIdx then
				CounterPCModal.showProcessing(tonumber(payload.duration) or 1.8)
			end
		elseif kind == "pc_ready_cash" or kind == "payment_accepted" or kind == "dotmatrix_start" or kind == "dotmatrix_done" then
			if activeCounterIndex == cIdx or (kind == "pc_ready_cash" and isLocalPlayerInCashierZone(cIdx, 1.0)) then
				local cust = ClientState.getMyCounterCustomer(cIdx)
				if cust then
					routeModalForCustomer(cIdx, cust, tonumber(payload.duration))
				end
			end
		elseif kind == "handover" then
			if activeCounterIndex == cIdx then
				closeAllTransactionModals()
			end
		end
	end)

	ClientState.onCustomerChanged(function(evtKind, cust, removedInfo)
		if not activeCustomerId then
			return
		end

		if evtKind == "removed" then
			local remId = if removedInfo then removedInfo.id elseif cust then cust.id else nil
			if remId == activeCustomerId then
				closeAllTransactionModals()
			end
			return
		end

		if cust and cust.id == activeCustomerId and activeCounterIndex then
			if cust.state == "LEAVING_HAPPY" or cust.state == "LEAVING_ANGRY" or cust.state == "COMPLETED" then
				closeAllTransactionModals()
			else
				routeModalForCustomer(activeCounterIndex, cust, nil)
			end
		end
	end)
end

return InteractionController
