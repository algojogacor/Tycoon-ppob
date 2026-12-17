--!strict
-- PaymentModal.luau
-- Bottom-docked cashier drawer Tahap 2 (<=36.5% tinggi layar, tanpa modal fullscreen!)
-- Menampilkan ringkasan bayar tunai + 1 baris horizontal 7 pecahan Rupiah ramah jempol.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local ClientState = require(script.Parent.Parent.ClientState)
local AudioController = require(script.Parent.Parent.AudioController)
local Theme = require(script.Parent.Theme)

local PaymentModal = {}

local drawer: Frame? = nil
local billValueLabel: TextLabel? = nil
local paidValueLabel: TextLabel? = nil
local expectedChangeLabel: TextLabel? = nil
local selectedChangeLabel: TextLabel? = nil
local confirmBtn: TextButton? = nil

type DenomWidgets = {
	card: TextButton,
	stockLabel: TextLabel,
	pickedBadge: TextLabel,
	minusBtn: TextButton,
}
local denomWidgets: { [string]: DenomWidgets } = {}

local activeCounterIndex = 1
local activeCustomerId: string? = nil
local currentExpectedChange = 0
local selectedNotes: { [string]: number } = {}
local onCloseCallback: (() -> ())? = nil

function PaymentModal.onClosed(cb: () -> ())
	onCloseCallback = cb
end

local function computeSelectedTotal(): number
	local total = 0
	for _, val in ipairs(DenominationsConfig.Values) do
		local key = tostring(val)
		total += (selectedNotes[key] or 0) * val
	end
	return total
end

local function refreshSelectionUI()
	local state = ClientState.getState()
	local stock = state.drawerStock or {}
	local selectedTotal = computeSelectedTotal()

	if selectedChangeLabel then
		selectedChangeLabel.Text = FormatUtil.formatRupiah(selectedTotal)
		if selectedTotal == currentExpectedChange then
			selectedChangeLabel.TextColor3 = Theme.Colors.PrimaryDark
		elseif selectedTotal > currentExpectedChange then
			selectedChangeLabel.TextColor3 = Theme.Colors.Danger
		else
			selectedChangeLabel.TextColor3 = Theme.Colors.TextMain
		end
	end

	for _, val in ipairs(DenominationsConfig.Values) do
		local key = tostring(val)
		local widgets = denomWidgets[key]
		if widgets then
			local avail = stock[key] or 0
			local picked = selectedNotes[key] or 0
			local remaining = math.max(0, avail - picked)
			widgets.stockLabel.Text = "Stok " .. tostring(remaining)
			widgets.pickedBadge.Visible = picked > 0
			widgets.pickedBadge.Text = "×" .. tostring(picked)
			widgets.minusBtn.Visible = picked > 0
			widgets.card.BackgroundTransparency = if remaining <= 0 and picked == 0 then 0.55 else 0
		end
	end

	if confirmBtn then
		if currentExpectedChange == 0 then
			confirmBtn.Text = "UANG PAS! TERIMA & LANJUT CETAK STRUK"
		else
			confirmBtn.Text = "KONFIRMASI KEMBALIAN (" .. FormatUtil.formatRupiah(selectedTotal) .. ")"
		end
		local isExact = selectedTotal == currentExpectedChange
		confirmBtn.BackgroundColor3 = if isExact then Theme.Colors.Primary else Theme.Colors.Warn
	end
end

function PaymentModal.open(counterIndex: number, customer: ClientState.ClientCustomer)
	if not drawer then
		return
	end
	activeCounterIndex = counterIndex
	if activeCustomerId ~= customer.id then
		activeCustomerId = customer.id
		table.clear(selectedNotes)
	end

	currentExpectedChange = customer.order.expectedChange
	if billValueLabel then
		billValueLabel.Text = FormatUtil.formatRupiah(customer.order.totalBill)
	end
	if paidValueLabel then
		paidValueLabel.Text = FormatUtil.formatRupiah(customer.order.paidAmount)
	end
	if expectedChangeLabel then
		expectedChangeLabel.Text = FormatUtil.formatRupiah(currentExpectedChange)
	end

	AudioController.play("sfx_cash_drawer")
	refreshSelectionUI()
	drawer.Visible = true
end

function PaymentModal.close()
	if drawer then
		drawer.Visible = false
	end
end

function PaymentModal.isVisible(): boolean
	return drawer ~= nil and drawer.Visible
end

local function makeChip(parent: Instance, order: number, caption: string, bg: Color3, valColor: Color3): TextLabel
	local chip = Instance.new("Frame")
	chip.Size = UDim2.new(0.205, 0, 1, 0)
	chip.BackgroundColor3 = bg
	chip.LayoutOrder = order
	chip.Parent = parent
	Theme.addCorner(chip, 8)
	Theme.addStroke(chip, Theme.Colors.Border, 1.2)
	Theme.addPadding(chip, 4, 4, 8, 8)

	local cap = Instance.new("TextLabel")
	cap.Size = UDim2.new(1, 0, 0, 13)
	cap.BackgroundTransparency = 1
	cap.Text = caption
	cap.TextColor3 = Theme.Colors.TextMuted
	cap.Font = Theme.Fonts.Heading
	cap.TextSize = 10
	cap.TextXAlignment = Enum.TextXAlignment.Left
	cap.Parent = chip

	local val = Instance.new("TextLabel")
	val.Size = UDim2.new(1, 0, 0, 22)
	val.Position = UDim2.new(0, 0, 0, 14)
	val.BackgroundTransparency = 1
	val.Text = "Rp0"
	val.TextColor3 = valColor
	val.Font = Theme.Fonts.Heading
	val.TextSize = 17
	val.TextXAlignment = Enum.TextXAlignment.Left
	val.Parent = chip

	return val
end

function PaymentModal.init(parentGui: ScreenGui)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	-- Bottom-docked drawer: 940x262 (36.4% tinggi di 720p)
	local card = Instance.new("Frame")
	card.Name = "PaymentDrawer"
	card.Size = UDim2.fromOffset(940, 262)
	card.Position = UDim2.new(0.5, 0, 1, -10)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.BackgroundColor3 = Theme.Colors.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.Visible = false
	card.ZIndex = 16
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.BorderStrong, 2)
	drawer = card

	local header = Instance.new("Frame")
	header.Name = "DrawerHeader"
	header.Size = UDim2.new(1, 0, 0, 38)
	header.BackgroundColor3 = Theme.Colors.Primary
	header.BorderSizePixel = 0
	header.Parent = card
	Theme.addCorner(header, 14)

	local hFlat = Instance.new("Frame")
	hFlat.Size = UDim2.new(1, 0, 0, 12)
	hFlat.Position = UDim2.new(0, 0, 1, -12)
	hFlat.BackgroundColor3 = Theme.Colors.Primary
	hFlat.BorderSizePixel = 0
	hFlat.Parent = header

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(1, -68, 1, 0)
	hTitle.Position = UDim2.new(0, 14, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.Text = "TAHAP 2: BAYAR TUNAI — TAP PECAHAN UANG UNTUK KEMBALIAN"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 14
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local closeBtn = Theme.createButton({
		Name = "ClosePaymentBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 30),
		Position = UDim2.new(1, -5, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.PrimaryDark,
		TextSize = 15,
		Radius = 8,
		Parent = header,
	})
	closeBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		PaymentModal.close()
		if onCloseCallback then
			onCloseCallback()
		end
	end)

	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, -20, 1, -48)
	content.Position = UDim2.new(0, 10, 0, 43)
	content.BackgroundTransparency = 1
	content.Parent = card

	-- Baris atas: 4 ringkasan nominal + tombol Reset
	local topStrip = Instance.new("Frame")
	topStrip.Size = UDim2.new(1, 0, 0, 44)
	topStrip.BackgroundTransparency = 1
	topStrip.Parent = content

	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.Padding = UDim.new(0.01, 0)
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.Parent = topStrip

	billValueLabel = makeChip(topStrip, 1, "TAGIHAN", Theme.Colors.SurfaceWhite, Theme.Colors.TextMain)
	paidValueLabel = makeChip(topStrip, 2, "DIBAYAR", Theme.Colors.SurfaceWhite, Theme.Colors.TextMain)
	expectedChangeLabel = makeChip(topStrip, 3, "KEMBALIAN WAJIB", Theme.Colors.GoldSoft, Theme.Colors.GoldText)
	selectedChangeLabel = makeChip(topStrip, 4, "DIPILIH KAMU", Theme.Colors.PrimarySoft, Theme.Colors.PrimaryDark)

	local resetBtn = Theme.createButton({
		Name = "ResetChangeBtn",
		Text = "Reset",
		Size = UDim2.new(0.14, 0, 1, 0),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.Danger,
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Radius = 8,
		LayoutOrder = 5,
		Parent = topStrip,
	})
	Theme.addStroke(resetBtn, Theme.Colors.BorderStrong, 1.2)
	resetBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		table.clear(selectedNotes)
		refreshSelectionUI()
	end)

	-- Baris tengah: 7 Kartu Pecahan Rupiah sejajar horizontal (masing-masing ~124x102px, ramah jempol!)
	local trayRow = Instance.new("Frame")
	trayRow.Name = "DenomTrayGrid"
	trayRow.Size = UDim2.new(1, 0, 0, 106)
	trayRow.Position = UDim2.new(0, 0, 0, 52)
	trayRow.BackgroundTransparency = 1
	trayRow.Parent = content

	local rowLayout = Instance.new("UIGridLayout")
	rowLayout.CellSize = UDim2.new(0.134, 0, 1, 0)
	rowLayout.CellPadding = UDim2.new(0.01, 0, 0, 0)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = trayRow

	for idx, denomVal in ipairs(DenominationsConfig.Values) do
		local key = tostring(denomVal)
		local noteColor = Theme.DenomColors[key] or Theme.Colors.Primary
		local shortLabel = DenominationsConfig.Labels[key] or key

		local noteBtn = Instance.new("TextButton")
		noteBtn.Name = "Denom_" .. key
		noteBtn.Size = UDim2.fromOffset(122, 104)
		noteBtn.BackgroundColor3 = noteColor
		noteBtn.Text = ""
		noteBtn.AutoButtonColor = true
		noteBtn.LayoutOrder = idx
		noteBtn.Parent = trayRow
		Theme.addCorner(noteBtn, 10)
		Theme.addStroke(noteBtn, Color3.fromRGB(255, 255, 255), 1.5)

		local bigTag = Instance.new("TextLabel")
		bigTag.Size = UDim2.new(0.65, 0, 0, 26)
		bigTag.Position = UDim2.new(0, 8, 0, 8)
		bigTag.BackgroundTransparency = 1
		bigTag.Text = shortLabel
		bigTag.TextColor3 = Theme.Colors.TextInverse
		bigTag.Font = Theme.Fonts.Heading
		bigTag.TextSize = 20
		bigTag.TextXAlignment = Enum.TextXAlignment.Left
		bigTag.Parent = noteBtn

		local valLbl = Instance.new("TextLabel")
		valLbl.Size = UDim2.new(1, -14, 0, 20)
		valLbl.Position = UDim2.new(0, 8, 0, 38)
		valLbl.BackgroundTransparency = 1
		valLbl.Text = FormatUtil.formatRupiah(denomVal)
		valLbl.TextColor3 = Theme.Colors.TextInverse
		valLbl.Font = Theme.Fonts.SemiBold
		valLbl.TextSize = 13
		valLbl.TextXAlignment = Enum.TextXAlignment.Left
		valLbl.Parent = noteBtn

		local stockLbl = Instance.new("TextLabel")
		stockLbl.Size = UDim2.new(0.6, 0, 0, 18)
		stockLbl.Position = UDim2.new(0, 8, 1, -24)
		stockLbl.BackgroundTransparency = 1
		stockLbl.Text = "Stok 0"
		stockLbl.TextColor3 = Color3.fromRGB(246, 250, 252)
		stockLbl.Font = Theme.Fonts.SemiBold
		stockLbl.TextSize = 12
		stockLbl.TextXAlignment = Enum.TextXAlignment.Left
		stockLbl.Parent = noteBtn

		local pickedBadge = Instance.new("TextLabel")
		pickedBadge.Size = UDim2.fromOffset(38, 22)
		pickedBadge.Position = UDim2.new(1, -6, 0, 6)
		pickedBadge.AnchorPoint = Vector2.new(1, 0)
		pickedBadge.BackgroundColor3 = Theme.Colors.Gold
		pickedBadge.Text = "×1"
		pickedBadge.TextColor3 = Theme.Colors.TextMain
		pickedBadge.Font = Theme.Fonts.Heading
		pickedBadge.TextSize = 13
		pickedBadge.Visible = false
		pickedBadge.Parent = noteBtn
		Theme.addCorner(pickedBadge, 6)

		local minusOne = Theme.createButton({
			Name = "Minus_" .. key,
			Text = "−1",
			Size = UDim2.fromOffset(38, 26),
			Position = UDim2.new(1, -6, 1, -6),
			AnchorPoint = Vector2.new(1, 1),
			BgColor = Theme.Colors.TextMain,
			TextColor = Theme.Colors.TextInverse,
			TextSize = 12,
			Radius = 6,
			Parent = noteBtn,
		})
		minusOne.Visible = false
		minusOne.ZIndex = 3
		minusOne.MouseButton1Click:Connect(function()
			AudioController.play("sfx_ui_click")
			local cur = selectedNotes[key] or 0
			if cur > 1 then
				selectedNotes[key] = cur - 1
			else
				selectedNotes[key] = nil
			end
			refreshSelectionUI()
		end)

		noteBtn.MouseButton1Click:Connect(function()
			local st = ClientState.getState()
			local avail = (st.drawerStock and st.drawerStock[key]) or 0
			local cur = selectedNotes[key] or 0
			if cur < avail then
				AudioController.play("sfx_numpad_beep")
				selectedNotes[key] = cur + 1
				refreshSelectionUI()
			end
		end)

		denomWidgets[key] = {
			card = noteBtn,
			stockLabel = stockLbl,
			pickedBadge = pickedBadge,
			minusBtn = minusOne,
		}
	end

	-- Baris bawah: tombol Konfirmasi Kembalian besar (48px)
	local okBtn = Theme.createButton({
		Name = "ConfirmChangeBtn",
		Text = "KONFIRMASI KEMBALIAN",
		Size = UDim2.new(1, 0, 0, 48),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		TextSize = 16,
		Radius = 10,
		Parent = content,
	})
	okBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		local payload: { [string]: number } = {}
		for k, v in pairs(selectedNotes) do
			if v > 0 then
				payload[k] = v
			end
		end
		ClientState.fireServer(RemotesContract.ClientToServer.RequestConfirmChange, activeCounterIndex, payload)
	end)
	confirmBtn = okBtn

	ClientState.onStateChanged(function()
		if drawer and drawer.Visible then
			refreshSelectionUI()
		end
	end)
end

return PaymentModal
