--!strict
-- CounterPCModal.luau
-- Bottom-docked cashier drawer Tahap 1 (<=36.5% tinggi layar, tanpa backdrop fullscreen!)
-- Membiarkan 63%+ tampilan 3D loket & pelanggan tetap terlihat hidup saat input IDPEL & multi-tagihan.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)

local ClientState = require(script.Parent.Parent.ClientState)
local AudioController = require(script.Parent.Parent.AudioController)
local Theme = require(script.Parent.Theme)

local CounterPCModal = {}

local drawer: Frame? = nil
local custNameLabel: TextLabel? = nil
local greetingLabel: TextLabel? = nil
local serviceBadgeLabel: TextLabel? = nil
local idpelHeadLabel: TextLabel? = nil
local idpelTailLabel: TextLabel? = nil
local billSummaryLabel: TextLabel? = nil
local inputDisplayLabel: TextLabel? = nil
local stepperValueLabel: TextLabel? = nil
local submitBtn: TextButton? = nil
local loadingPanel: Frame? = nil
local loadingFill: Frame? = nil

local activeCounterIndex = 1
local activeCustomerId: string? = nil
local typedDigits = ""
local selectedBillCount = 1
local usedQuickCopy = false
local onCloseCallback: (() -> ())? = nil
local keyboardConn: RBXScriptConnection? = nil

-- Peta lengkap angka keyboard fisik baris atas + numpad laptop/PC (REVISI-V1.1-UPDATE.md Bug #1)
local KEYCODE_TO_DIGIT: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Zero] = "0",
	[Enum.KeyCode.One] = "1",
	[Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3",
	[Enum.KeyCode.Four] = "4",
	[Enum.KeyCode.Five] = "5",
	[Enum.KeyCode.Six] = "6",
	[Enum.KeyCode.Seven] = "7",
	[Enum.KeyCode.Eight] = "8",
	[Enum.KeyCode.Nine] = "9",
	[Enum.KeyCode.KeypadZero] = "0",
	[Enum.KeyCode.KeypadOne] = "1",
	[Enum.KeyCode.KeypadTwo] = "2",
	[Enum.KeyCode.KeypadThree] = "3",
	[Enum.KeyCode.KeypadFour] = "4",
	[Enum.KeyCode.KeypadFive] = "5",
	[Enum.KeyCode.KeypadSix] = "6",
	[Enum.KeyCode.KeypadSeven] = "7",
	[Enum.KeyCode.KeypadEight] = "8",
	[Enum.KeyCode.KeypadNine] = "9",
}

function CounterPCModal.onClosed(cb: () -> ())
	onCloseCallback = cb
end

local function refreshInputDisplay()
	if inputDisplayLabel then
		if #typedDigits == 0 then
			inputDisplayLabel.Text = "_ _ _ _"
			inputDisplayLabel.TextColor3 = Theme.Colors.TextMuted
		else
			local padded = typedDigits .. string.rep("_", math.max(0, 4 - #typedDigits))
			local spaced = table.concat({
				string.sub(padded, 1, 1),
				string.sub(padded, 2, 2),
				string.sub(padded, 3, 3),
				string.sub(padded, 4, 4),
			}, " ")
			inputDisplayLabel.Text = spaced
			inputDisplayLabel.TextColor3 = Theme.Colors.TextMain
		end
	end
	if stepperValueLabel then
		stepperValueLabel.Text = tostring(selectedBillCount)
	end
end

function CounterPCModal.open(counterIndex: number, customer: ClientState.ClientCustomer)
	if not drawer then
		return
	end
	activeCounterIndex = counterIndex

	local isNewCustomer = activeCustomerId ~= customer.id
	activeCustomerId = customer.id
	if isNewCustomer then
		typedDigits = ""
		selectedBillCount = 1
		usedQuickCopy = false
	end

	local svc = TransactionsConfig.Services[customer.order.serviceId]
	local unitWord = FormatUtil.getBillUnitLabel(customer.order.serviceId)

	if custNameLabel then
		custNameLabel.Text = customer.displayName
	end
	if greetingLabel then
		greetingLabel.Text = '"' .. customer.greeting .. '"'
	end
	if serviceBadgeLabel then
		serviceBadgeLabel.Text = if svc then string.upper(svc.shortLabel) else "PPOB"
	end

	local rawIdpel = customer.order.idpel
	local headPart = string.sub(rawIdpel, 1, math.max(0, #rawIdpel - 4))
	local tailPart = string.sub(rawIdpel, math.max(1, #rawIdpel - 3), #rawIdpel)
	if idpelHeadLabel then
		idpelHeadLabel.Text = FormatUtil.formatIdpelGrouped(headPart)
	end
	if idpelTailLabel then
		idpelTailLabel.Text = tailPart
	end

	if billSummaryLabel then
		billSummaryLabel.Text = string.format(
			"%d %s × %s = %s  (Komisi +%s)",
			customer.order.billCount,
			unitWord,
			FormatUtil.formatRupiah(customer.order.unitAmount),
			FormatUtil.formatRupiah(customer.order.totalBill),
			FormatUtil.formatRupiah(customer.order.baseCommission)
		)
	end

	if customer.state == "PROCESSING_PC" then
		CounterPCModal.showProcessing(1.5)
	else
		if loadingPanel then
			loadingPanel.Visible = false
		end
		if submitBtn then
			submitBtn.Visible = true
		end
	end

	refreshInputDisplay()
	drawer.Visible = true
end

function CounterPCModal.showProcessing(durationSec: number)
	if not loadingPanel or not loadingFill or not submitBtn then
		return
	end
	submitBtn.Visible = false
	loadingPanel.Visible = true
	loadingFill.Size = UDim2.fromScale(0.05, 1)
	local tw = TweenService:Create(
		loadingFill,
		TweenInfo.new(math.max(0.25, durationSec), Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(1, 1) }
	)
	tw:Play()
end

function CounterPCModal.close()
	if drawer then
		drawer.Visible = false
	end
end

function CounterPCModal.isVisible(): boolean
	return drawer ~= nil and drawer.Visible
end

function CounterPCModal.init(parentGui: ScreenGui)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	-- Bottom-docked drawer: 940x262 (36.4% tinggi di 720p -> sesuai batas maks 38% roblox-loket-art!)
	local card = Instance.new("Frame")
	card.Name = "CounterPCDrawer"
	card.Size = UDim2.fromOffset(940, 262)
	card.Position = UDim2.new(0.5, 0, 1, -10)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.BackgroundColor3 = Theme.Colors.PCBackdrop
	card.BorderSizePixel = 0
	card.Active = true
	card.Visible = false
	card.ZIndex = 15
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.BorderStrong, 2)
	drawer = card

	-- Header ramping (38px)
	local header = Instance.new("Frame")
	header.Name = "DrawerHeader"
	header.Size = UDim2.new(1, 0, 0, 38)
	header.BackgroundColor3 = Theme.Colors.PCHeader
	header.BorderSizePixel = 0
	header.Parent = card
	Theme.addCorner(header, 14)

	local hFlat = Instance.new("Frame")
	hFlat.Size = UDim2.new(1, 0, 0, 12)
	hFlat.Position = UDim2.new(0, 0, 1, -12)
	hFlat.BackgroundColor3 = Theme.Colors.PCHeader
	hFlat.BorderSizePixel = 0
	hFlat.Parent = header

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(1, -68, 1, 0)
	hTitle.Position = UDim2.new(0, 14, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.Text = "KASIR PPOB — TAHAP 1: INPUT 4 DIGIT IDPEL & JUMLAH TAGIHAN"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 14
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local closeBtn = Theme.createButton({
		Name = "ClosePCBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 30),
		Position = UDim2.new(1, -5, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.PrimaryDark,
		TextSize = 15,
		Radius = 8,
		Parent = header,
	})
	closeBtn.Selectable = false
	closeBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		CounterPCModal.close()
		if onCloseCallback then
			onCloseCallback()
		end
	end)

	-- Body 3 Zona Horizontal (Kiri: Nota Pelanggan | Tengah: Numpad HP | Kanan: Multi-Bill & Proses)
	local body = Instance.new("Frame")
	body.Size = UDim2.new(1, -20, 1, -48)
	body.Position = UDim2.new(0, 10, 0, 43)
	body.BackgroundTransparency = 1
	body.Parent = card

	-- === ZONA KIRI (35%): NOTA PELANGGAN ===
	local leftCol = Instance.new("Frame")
	leftCol.Name = "CustomerNoteCol"
	leftCol.Size = UDim2.new(0.35, -5, 1, 0)
	leftCol.BackgroundColor3 = Theme.Colors.Surface
	leftCol.Parent = body
	Theme.addCorner(leftCol, 10)
	Theme.addStroke(leftCol, Theme.Colors.Border, 1.5)
	Theme.addPadding(leftCol, 8, 8, 10, 10)

	local nameRow = Instance.new("Frame")
	nameRow.Size = UDim2.new(1, 0, 0, 24)
	nameRow.BackgroundTransparency = 1
	nameRow.Parent = leftCol

	local cName = Instance.new("TextLabel")
	cName.Size = UDim2.new(0.62, 0, 1, 0)
	cName.BackgroundTransparency = 1
	cName.Text = "Bu Sari"
	cName.TextColor3 = Theme.Colors.TextMain
	cName.Font = Theme.Fonts.Heading
	cName.TextSize = 17
	cName.TextXAlignment = Enum.TextXAlignment.Left
	cName.Parent = nameRow
	custNameLabel = cName

	local svcBadge = Instance.new("TextLabel")
	svcBadge.Size = UDim2.new(0.36, 0, 1, 0)
	svcBadge.Position = UDim2.new(0.64, 0, 0, 0)
	svcBadge.BackgroundColor3 = Theme.Colors.Primary
	svcBadge.Text = "TOKEN"
	svcBadge.TextColor3 = Theme.Colors.TextInverse
	svcBadge.Font = Theme.Fonts.Heading
	svcBadge.TextSize = 12
	svcBadge.Parent = nameRow
	Theme.addCorner(svcBadge, 6)
	serviceBadgeLabel = svcBadge

	local greet = Instance.new("TextLabel")
	greet.Size = UDim2.new(1, 0, 0, 34)
	greet.Position = UDim2.new(0, 0, 0, 26)
	greet.BackgroundTransparency = 1
	greet.Text = '"Bang cepetan dong..."'
	greet.TextColor3 = Theme.Colors.TextMuted
	greet.Font = Theme.Fonts.Body
	greet.TextSize = 12
	greet.TextWrapped = true
	greet.TextXAlignment = Enum.TextXAlignment.Left
	greet.TextYAlignment = Enum.TextYAlignment.Top
	greet.Parent = leftCol
	greetingLabel = greet

	-- Sorotan IDPEL (4 digit terakhir hijau)
	local idpelBox = Instance.new("Frame")
	idpelBox.Size = UDim2.new(1, 0, 0, 68)
	idpelBox.Position = UDim2.new(0, 0, 0, 64)
	idpelBox.BackgroundColor3 = Theme.Colors.GoldSoft
	idpelBox.Parent = leftCol
	Theme.addCorner(idpelBox, 8)
	Theme.addStroke(idpelBox, Theme.Colors.Gold, 1.5)
	Theme.addPadding(idpelBox, 5, 5, 8, 8)

	local idpelCap = Instance.new("TextLabel")
	idpelCap.Size = UDim2.new(1, 0, 0, 14)
	idpelCap.BackgroundTransparency = 1
	idpelCap.Text = "IDPEL (Keyboard/Numpad/Layar = +Rp500!):"
	idpelCap.TextColor3 = Theme.Colors.GoldText
	idpelCap.Font = Theme.Fonts.Heading
	idpelCap.TextSize = 11
	idpelCap.TextXAlignment = Enum.TextXAlignment.Left
	idpelCap.Parent = idpelBox

	local idpelHead = Instance.new("TextLabel")
	idpelHead.Size = UDim2.new(0.54, 0, 0, 34)
	idpelHead.Position = UDim2.new(0, 0, 0, 20)
	idpelHead.BackgroundTransparency = 1
	idpelHead.Text = "3214 882"
	idpelHead.TextColor3 = Theme.Colors.TextMuted
	idpelHead.Font = Theme.Fonts.Mono
	idpelHead.TextSize = 18
	idpelHead.TextXAlignment = Enum.TextXAlignment.Right
	idpelHead.Parent = idpelBox
	idpelHeadLabel = idpelHead

	local idpelTail = Instance.new("TextLabel")
	idpelTail.Name = "IdpelTail4"
	idpelTail.Size = UDim2.new(0.42, 0, 0, 34)
	idpelTail.Position = UDim2.new(0.58, 0, 0, 20)
	idpelTail.BackgroundColor3 = Theme.Colors.Primary
	idpelTail.Text = "9042"
	idpelTail.TextColor3 = Theme.Colors.TextInverse
	idpelTail.Font = Theme.Fonts.Mono
	idpelTail.TextSize = 21
	idpelTail.Parent = idpelBox
	Theme.addCorner(idpelTail, 6)
	idpelTailLabel = idpelTail

	local bSum = Instance.new("TextLabel")
	bSum.Size = UDim2.new(1, 0, 0, 48)
	bSum.Position = UDim2.new(0, 0, 1, 0)
	bSum.AnchorPoint = Vector2.new(0, 1)
	bSum.BackgroundColor3 = Theme.Colors.SurfaceWhite
	bSum.Text = "1 Item × Rp20.000 = Rp20.000"
	bSum.TextColor3 = Theme.Colors.PrimaryDark
	bSum.Font = Theme.Fonts.Heading
	bSum.TextSize = 13
	bSum.TextWrapped = true
	bSum.Parent = leftCol
	Theme.addCorner(bSum, 8)
	Theme.addStroke(bSum, Theme.Colors.Border, 1)
	billSummaryLabel = bSum

	-- === ZONA TENGAH (41%): INPUT + NUMPAD LANSKAP 6x2 BESAR ===
	local midCol = Instance.new("Frame")
	midCol.Name = "NumpadCol"
	midCol.Size = UDim2.new(0.41, -6, 1, 0)
	midCol.Position = UDim2.new(0.35, 3, 0, 0)
	midCol.BackgroundColor3 = Theme.Colors.SurfaceWhite
	midCol.Parent = body
	Theme.addCorner(midCol, 10)
	Theme.addStroke(midCol, Theme.Colors.Border, 1.5)
	Theme.addPadding(midCol, 8, 8, 10, 10)

	local inpRow = Instance.new("Frame")
	inpRow.Size = UDim2.new(1, 0, 0, 42)
	inpRow.BackgroundTransparency = 1
	inpRow.Parent = midCol

	local inpBox = Instance.new("Frame")
	inpBox.Size = UDim2.new(0.68, -4, 1, 0)
	inpBox.BackgroundColor3 = Theme.Colors.PCBackdrop
	inpBox.Parent = inpRow
	Theme.addCorner(inpBox, 8)
	Theme.addStroke(inpBox, Theme.Colors.Primary, 1.5)

	local inpLbl = Instance.new("TextLabel")
	inpLbl.Size = UDim2.fromScale(1, 1)
	inpLbl.BackgroundTransparency = 1
	inpLbl.Text = "_ _ _ _"
	inpLbl.TextColor3 = Theme.Colors.TextMuted
	inpLbl.Font = Theme.Fonts.Mono
	inpLbl.TextSize = 24
	inpLbl.Parent = inpBox
	inputDisplayLabel = inpLbl

	local copyBtn = Theme.createButton({
		Name = "QuickCopyBtn",
		Text = "Salin",
		Size = UDim2.new(0.32, 0, 1, 0),
		Position = UDim2.new(0.68, 4, 0, 0),
		BgColor = Theme.Colors.SurfaceSubtle,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Radius = 8,
		Parent = inpRow,
	})
	Theme.addStroke(copyBtn, Theme.Colors.Border, 1)
	copyBtn.MouseButton1Click:Connect(function()
		local cust = ClientState.getMyCounterCustomer(activeCounterIndex)
		if not cust then
			return
		end
		AudioController.play("sfx_numpad_beep")
		local idp = cust.order.idpel
		typedDigits = string.sub(idp, math.max(1, #idp - 3), #idp)
		usedQuickCopy = true
		refreshInputDisplay()
	end)

	-- Grid 6x2 ramah jempol HP (setiap tombol ~54x68px!)
	local numpad = Instance.new("Frame")
	numpad.Name = "NumpadGrid"
	numpad.Size = UDim2.new(1, 0, 1, -50)
	numpad.Position = UDim2.new(0, 0, 0, 50)
	numpad.BackgroundTransparency = 1
	numpad.Parent = midCol

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.155, 0, 0.47, 0)
	grid.CellPadding = UDim2.new(0.014, 0, 0.06, 0)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = numpad

	local keys = { "1", "2", "3", "4", "5", "Del", "6", "7", "8", "9", "0", "Clr" }
	for i, keyText in ipairs(keys) do
		local isUtil = keyText == "Del" or keyText == "Clr"
		local kBtn = Theme.createButton({
			Name = "Key_" .. keyText,
			Text = keyText,
			Size = UDim2.fromOffset(54, 66),
			BgColor = if isUtil then Theme.Colors.SurfaceSubtle else Theme.Colors.Surface,
			TextColor = if keyText == "Clr" then Theme.Colors.Danger else Theme.Colors.TextMain,
			Font = Theme.Fonts.Heading,
			TextSize = if isUtil then 14 else 20,
			Radius = 8,
			LayoutOrder = i,
			Parent = numpad,
		})
		Theme.addStroke(kBtn, Theme.Colors.Border, 1.2)
		kBtn.MouseButton1Click:Connect(function()
			AudioController.play("sfx_numpad_beep")
			if keyText == "Clr" then
				typedDigits = ""
				usedQuickCopy = false
			elseif keyText == "Del" then
				if #typedDigits > 0 then
					typedDigits = string.sub(typedDigits, 1, #typedDigits - 1)
				end
				usedQuickCopy = false
			else
				if #typedDigits < 4 then
					typedDigits ..= keyText
					usedQuickCopy = false
				end
			end
			refreshInputDisplay()
		end)
	end

	-- === ZONA KANAN (24%): MULTI-TAGIHAN STEPPER + TOMBOL PROSES ===
	local rightCol = Instance.new("Frame")
	rightCol.Name = "ActionCol"
	rightCol.Size = UDim2.new(0.24, -4, 1, 0)
	rightCol.Position = UDim2.new(0.76, 4, 0, 0)
	rightCol.BackgroundColor3 = Theme.Colors.SurfaceWhite
	rightCol.Parent = body
	Theme.addCorner(rightCol, 10)
	Theme.addStroke(rightCol, Theme.Colors.Border, 1.5)
	Theme.addPadding(rightCol, 8, 8, 10, 10)

	local stCap = Instance.new("TextLabel")
	stCap.Size = UDim2.new(1, 0, 0, 18)
	stCap.BackgroundTransparency = 1
	stCap.Text = "JUMLAH TAGIHAN"
	stCap.TextColor3 = Theme.Colors.TextMuted
	stCap.Font = Theme.Fonts.Heading
	stCap.TextSize = 12
	stCap.Parent = rightCol

	local stepRow = Instance.new("Frame")
	stepRow.Size = UDim2.new(1, 0, 0, 52)
	stepRow.Position = UDim2.new(0, 0, 0, 24)
	stepRow.BackgroundColor3 = Theme.Colors.Surface
	stepRow.Parent = rightCol
	Theme.addCorner(stepRow, 9)
	Theme.addStroke(stepRow, Theme.Colors.Border, 1.2)

	local minusBtn = Theme.createButton({
		Name = "BillMinusBtn",
		Text = "−",
		Size = UDim2.fromOffset(50, 44),
		Position = UDim2.new(0, 4, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.TextMain,
		TextSize = 24,
		Radius = 8,
		Parent = stepRow,
	})
	Theme.addStroke(minusBtn, Theme.Colors.BorderStrong, 1.2)
	minusBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		selectedBillCount = math.max(1, selectedBillCount - 1)
		refreshInputDisplay()
	end)

	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.new(1, -116, 1, 0)
	valLbl.Position = UDim2.new(0, 58, 0, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Text = "1"
	valLbl.TextColor3 = Theme.Colors.PrimaryDark
	valLbl.Font = Theme.Fonts.Heading
	valLbl.TextSize = 24
	valLbl.Parent = stepRow
	stepperValueLabel = valLbl

	local plusBtn = Theme.createButton({
		Name = "BillPlusBtn",
		Text = "+",
		Size = UDim2.fromOffset(50, 44),
		Position = UDim2.new(1, -4, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.TextMain,
		TextSize = 24,
		Radius = 8,
		Parent = stepRow,
	})
	Theme.addStroke(plusBtn, Theme.Colors.BorderStrong, 1.2)
	plusBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		selectedBillCount = math.min(5, selectedBillCount + 1)
		refreshInputDisplay()
	end)

	local actionBtn = Theme.createButton({
		Name = "SubmitIdpelBtn",
		Text = "CEK & PROSES\nTAGIHAN",
		Size = UDim2.new(1, 0, 0, 102),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		TextSize = 17,
		Radius = 11,
		Parent = rightCol,
	})
	local function submitVerification()
		if loadingPanel and loadingPanel.Visible then
			return
		end
		AudioController.play("sfx_ui_click")
		ClientState.fireServer(
			RemotesContract.ClientToServer.RequestVerifyIdpel,
			activeCounterIndex,
			typedDigits,
			selectedBillCount,
			usedQuickCopy
		)
	end

	actionBtn.MouseButton1Click:Connect(submitVerification)
	submitBtn = actionBtn

	-- Input keyboard fisik + Numpad laptop/PC saat drawer kasir terbuka (REVISI-V1.1-UPDATE.md Bug #1)
	if keyboardConn then
		keyboardConn:Disconnect()
	end
	keyboardConn = UserInputService.InputBegan:Connect(function(input: InputObject, _gameProcessed: boolean)
		if not CounterPCModal.isVisible() then
			return
		end
		if loadingPanel and loadingPanel.Visible then
			return
		end
		if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end

		local kc = input.KeyCode
		local digit = KEYCODE_TO_DIGIT[kc]
		if digit then
			if #typedDigits < 4 then
				AudioController.play("sfx_numpad_beep")
				typedDigits ..= digit
				usedQuickCopy = false
				refreshInputDisplay()
			end
			return
		end

		if kc == Enum.KeyCode.Backspace or kc == Enum.KeyCode.Delete or kc == Enum.KeyCode.KeypadPeriod then
			AudioController.play("sfx_numpad_beep")
			if #typedDigits > 0 then
				typedDigits = string.sub(typedDigits, 1, #typedDigits - 1)
			end
			usedQuickCopy = false
			refreshInputDisplay()
		elseif kc == Enum.KeyCode.C then
			AudioController.play("sfx_numpad_beep")
			typedDigits = ""
			usedQuickCopy = false
			refreshInputDisplay()
		elseif kc == Enum.KeyCode.Return or kc == Enum.KeyCode.KeypadEnter then
			GuiService.SelectedObject = nil
			submitVerification()
		elseif kc == Enum.KeyCode.KeypadPlus or kc == Enum.KeyCode.Equals or kc == Enum.KeyCode.Up then
			AudioController.play("sfx_ui_click")
			selectedBillCount = math.min(5, selectedBillCount + 1)
			refreshInputDisplay()
		elseif kc == Enum.KeyCode.KeypadMinus or kc == Enum.KeyCode.Minus or kc == Enum.KeyCode.Down then
			AudioController.play("sfx_ui_click")
			selectedBillCount = math.max(1, selectedBillCount - 1)
			refreshInputDisplay()
		end
	end)

	local loadPanel = Instance.new("Frame")
	loadPanel.Name = "ProcessingPanel"
	loadPanel.Size = UDim2.new(1, 0, 0, 102)
	loadPanel.Position = UDim2.new(0, 0, 1, 0)
	loadPanel.AnchorPoint = Vector2.new(0, 1)
	loadPanel.BackgroundColor3 = Theme.Colors.PrimarySoft
	loadPanel.Visible = false
	loadPanel.Parent = rightCol
	Theme.addCorner(loadPanel, 11)
	Theme.addStroke(loadPanel, Theme.Colors.Primary, 1.5)
	loadingPanel = loadPanel

	local loadTxt = Instance.new("TextLabel")
	loadTxt.Size = UDim2.new(1, -16, 0, 44)
	loadTxt.Position = UDim2.new(0, 8, 0, 14)
	loadTxt.BackgroundTransparency = 1
	loadTxt.Text = "Mengecek IDPEL\nke server PPOB..."
	loadTxt.TextColor3 = Theme.Colors.PrimaryDark
	loadTxt.Font = Theme.Fonts.Heading
	loadTxt.TextSize = 14
	loadTxt.Parent = loadPanel

	local loadBarBg = Instance.new("Frame")
	loadBarBg.Size = UDim2.new(1, -20, 0, 14)
	loadBarBg.Position = UDim2.new(0, 10, 1, -26)
	loadBarBg.BackgroundColor3 = Theme.Colors.SurfaceWhite
	loadBarBg.Parent = loadPanel
	Theme.addCorner(loadBarBg, 7)

	local loadFill = Instance.new("Frame")
	loadFill.Size = UDim2.fromScale(0.1, 1)
	loadFill.BackgroundColor3 = Theme.Colors.Primary
	loadFill.BorderSizePixel = 0
	loadFill.Parent = loadBarBg
	Theme.addCorner(loadFill, 7)
	loadingFill = loadFill
end

return CounterPCModal
