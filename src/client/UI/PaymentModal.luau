--!strict
-- PaymentModal.luau
-- Bottom-docked cashier drawer Tahap 2 (940x256 = 35.6% di 720p, 37.5% di iPhone SE -> <= 38% batas keras!).
-- Milestone 2:
--   - Pemilihan metode QRIS (RequestSelectPayment(counter, "QRIS")) bila qris_unlock >= 1
--   - Permen Darurat saat sisa kembalian <= Rp2.000 (RequestAskExactCash(counter, "PERMEN_DARURAT"))
--   - Tanya Uang Pas (ASK_EXACT) & Tunda & Tukar (POSTPONE) untuk anti-softlock kembalian
--   - Ringkasan stok laci pecahan nyata + tombol Saran Otomatis saat laci Lv.2+

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local AudioController = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Theme)

local PaymentModal = {}

local PERMEN_MAX_SHORTFALL = 2000

local drawer: Frame? = nil
local headerTitleLabel: TextLabel? = nil
local cashTabBtn: TextButton? = nil
local qrisTabBtn: TextButton? = nil
local cashViewFrame: Frame? = nil
local qrisViewFrame: Frame? = nil
local qrisScanLine: Frame? = nil
local qrisTotalLabel: TextLabel? = nil
local qrisLoketLabel: TextLabel? = nil
local qrisConfirmBtn: TextButton? = nil

local billValueLabel: TextLabel? = nil
local paidValueLabel: TextLabel? = nil
local expectedChangeLabel: TextLabel? = nil
local selectedChangeLabel: TextLabel? = nil
local suggestBtn: TextButton? = nil
local askExactBtn: TextButton? = nil
local postponeBtnRef: TextButton? = nil
local permenBtn: TextButton? = nil
local confirmBtn: TextButton? = nil

type DenomWidgets = {
	card: TextButton,
	stroke: UIStroke,
	stockLabel: TextLabel,
	pickedBadge: TextLabel,
	minusBtn: TextButton,
}
local denomWidgets: { [string]: DenomWidgets } = {}

local activeCounterIndex = 1
local activeCustomerId: string? = nil
local activeCustomer: ClientState.ClientCustomer? = nil
local currentExpectedChange = 0
local isQrisViewActive = false
local selectedNotes: { [string]: number } = {}
local scanLineTween: Tween? = nil
local onCloseCallback: (() -> ())? = nil
local onInfoToastCallback: ((string) -> ())? = nil

function PaymentModal.onClosed(cb: () -> ())
	onCloseCallback = cb
end

function PaymentModal.onInfoToast(cb: (string) -> ())
	onInfoToastCallback = cb
end

local function computeSelectedTotal(): number
	local total = 0
	for _, val in ipairs(DenominationsConfig.Values) do
		local key = tostring(val)
		total += (selectedNotes[key] or 0) * val
	end
	return total
end

local function computeGreedyDrawerShortfall(stock: { [string]: number }, target: number): number
	if target <= 0 then
		return 0
	end
	local rem = target
	local sorted = { 100000, 50000, 20000, 10000, 5000, 2000, 1000 }
	for _, val in ipairs(sorted) do
		if rem <= 0 then
			break
		end
		local avail = stock[tostring(val)] or 0
		if avail > 0 and val <= rem then
			local take = math.min(avail, math.floor(rem / val))
			rem -= take * val
		end
	end
	return rem
end

local function suggestExactNotes(stock: { [string]: number }, target: number): { [string]: number }?
	if target <= 0 then
		return {}
	end
	local sorted = table.clone(DenominationsConfig.Values)
	table.sort(sorted, function(a, b)
		return a > b
	end)
	local rem = target
	local plan: { [string]: number } = {}
	for _, val in ipairs(sorted) do
		if rem <= 0 then
			break
		end
		local key = tostring(val)
		local avail = stock[key] or 0
		if avail > 0 and val <= rem then
			local take = math.min(avail, math.floor(rem / val))
			if take > 0 then
				plan[key] = take
				rem -= take * val
			end
		end
	end
	if rem == 0 then
		return plan
	end
	return nil
end

local function startQrisScanAnimation()
	if not qrisScanLine then
		return
	end
	if scanLineTween then
		scanLineTween:Cancel()
		scanLineTween = nil
	end
	qrisScanLine.Position = UDim2.new(0.08, 0, 0.14, 0)
	local tw = TweenService:Create(
		qrisScanLine,
		TweenInfo.new(1.15, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Position = UDim2.new(0.08, 0, 0.82, 0) }
	)
	scanLineTween = tw
	tw:Play()
end

local function stopQrisScanAnimation()
	if scanLineTween then
		scanLineTween:Cancel()
		scanLineTween = nil
	end
end

local function refreshPaymentView()
	local state = ClientState.getState()
	local stock = state.drawerStock or {}
	local qrisUnlocked = ClientState.getUpgradeLevel("qris_unlock") >= 1
	local drawerLv = math.max(ClientState.getUpgradeLevel("drawer_level"), ClientState.getUpgradeLevel("cash_drawer_cap"))

	if cashTabBtn and qrisTabBtn then
		cashTabBtn.BackgroundColor3 = if not isQrisViewActive then Theme.Colors.SurfaceWhite else Theme.Colors.PrimaryDark
		cashTabBtn.TextColor3 = if not isQrisViewActive then Theme.Colors.PrimaryDark else Theme.Colors.TextInverse

		if not qrisUnlocked then
			qrisTabBtn.Text = "🔒 QRIS"
			qrisTabBtn.BackgroundColor3 = Theme.Colors.PrimaryDark
			qrisTabBtn.TextColor3 = Color3.fromRGB(190, 218, 206)
		else
			local prefers = activeCustomer ~= nil and activeCustomer.prefersQris == true
			qrisTabBtn.Text = if prefers and not isQrisViewActive then "⚡ QRIS ★" else "⚡ QRIS"
			qrisTabBtn.BackgroundColor3 = if isQrisViewActive or prefers then Theme.Colors.Gold else Theme.Colors.PrimaryDark
			qrisTabBtn.TextColor3 = if isQrisViewActive or prefers then Theme.Colors.TextMain else Theme.Colors.TextInverse
		end
	end

	if headerTitleLabel then
		headerTitleLabel.Text = if isQrisViewActive
			then "TAHAP 2: PEMBAYARAN QRIS — NON-TUNAI BEBAS KEMBALIAN!"
			else "TAHAP 2: PEMBAYARAN TUNAI — SUSUN PECAHAN KEMBALIAN"
	end

	if cashViewFrame then
		cashViewFrame.Visible = not isQrisViewActive
	end
	if qrisViewFrame then
		qrisViewFrame.Visible = isQrisViewActive
	end

	if isQrisViewActive then
		if qrisTotalLabel and activeCustomer then
			qrisTotalLabel.Text = "Total Tagihan: " .. FormatUtil.formatRupiah(activeCustomer.order.totalBill)
		end
		if qrisLoketLabel then
			local lName = state.loketName
			qrisLoketLabel.Text = if typeof(lName) == "string" and lName ~= ""
				then string.upper(lName)
				else "LOKET PPOB"
		end
		if qrisConfirmBtn then
			local inConfirm = activeCustomer ~= nil and activeCustomer.state == "QRIS_CONFIRM"
			qrisConfirmBtn.Active = not inConfirm
			qrisConfirmBtn.BackgroundColor3 = if inConfirm then Theme.Colors.Gold else Theme.Colors.Primary
			qrisConfirmBtn.TextColor3 = if inConfirm then Theme.Colors.TextMain else Theme.Colors.TextInverse
			qrisConfirmBtn.Text = if inConfirm
				then "⚡ MEMINDAI QRIS PELANGGAN..."
				else "⚡ TERIMA BAYAR QRIS (0 KEMBALIAN)"
		end
		if drawer and drawer.Visible then
			startQrisScanAnimation()
		end
		return
	end

	stopQrisScanAnimation()

	local selectedTotal = computeSelectedTotal()
	local remainingNeed = currentExpectedChange - selectedTotal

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

	if suggestBtn then
		local unlockedSuggest = drawerLv >= 2
		suggestBtn.Visible = unlockedSuggest and currentExpectedChange > 0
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
			widgets.stroke.Color = if remaining == 0 and val <= 10000
				then Theme.Colors.Danger
				elseif picked > 0 then Theme.Colors.Gold
				else Color3.fromRGB(255, 255, 255)
			widgets.stroke.Thickness = if picked > 0 then 2.4 else 1.4
		end
	end

	if askExactBtn then
		local alreadyAsked = activeCustomer ~= nil and activeCustomer.askedExactCash == true
		local needChange = currentExpectedChange > 0
		askExactBtn.Active = needChange and not alreadyAsked
		askExactBtn.BackgroundColor3 = if needChange and not alreadyAsked then Theme.Colors.SurfaceWhite else Theme.Colors.SurfaceSubtle
		askExactBtn.TextColor3 = if needChange and not alreadyAsked then Theme.Colors.TextMain else Theme.Colors.TextMuted
		askExactBtn.Text = if alreadyAsked then "Sudah\nDitanya" else "Tanya\nUang Pas"
	end

	if postponeBtnRef then
		local alreadyPostponed = activeCustomer ~= nil and activeCustomer.postponedOnce == true
		local needChange = currentExpectedChange > 0
		postponeBtnRef.Active = needChange and not alreadyPostponed
		postponeBtnRef.BackgroundColor3 = if needChange and not alreadyPostponed then Theme.Colors.WarnSoft else Theme.Colors.SurfaceSubtle
		postponeBtnRef.TextColor3 = if needChange and not alreadyPostponed then Theme.Colors.GoldText else Theme.Colors.TextMuted
		postponeBtnRef.Text = if alreadyPostponed then "Sedang\nMenunggu" else "Tunda &\nTukar Uang"
	end

	-- Tombol Permen Darurat aktif saat sisa kembalian <= Rp2.000 (baik dari pilihan manual maupun kekurangan laci nyata)
	if permenBtn then
		local shortfall = remainingNeed
		local drawerShortfall = computeGreedyDrawerShortfall(stock, currentExpectedChange)
		local canByManual = (shortfall > 0 and shortfall <= PERMEN_MAX_SHORTFALL)
			or (currentExpectedChange > 0 and currentExpectedChange <= PERMEN_MAX_SHORTFALL and selectedTotal == 0)
		local canByDrawer = (drawerShortfall > 0 and drawerShortfall <= PERMEN_MAX_SHORTFALL)
		local canPermen = canByManual or canByDrawer
		local showAmt = if shortfall > 0 and shortfall <= PERMEN_MAX_SHORTFALL
			then shortfall
			elseif canByDrawer then drawerShortfall
			else math.min(PERMEN_MAX_SHORTFALL, math.max(0, currentExpectedChange))
		if canPermen then
			permenBtn.Active = true
			permenBtn.BackgroundColor3 = Theme.Colors.Gold
			permenBtn.TextColor3 = Theme.Colors.TextMain
			permenBtn.Text = string.format("🍬 Permen Darurat\n(Tutup %s)", FormatUtil.formatShortRupiah(showAmt))
		else
			permenBtn.Active = false
			permenBtn.BackgroundColor3 = Theme.Colors.SurfaceSubtle
			permenBtn.TextColor3 = Theme.Colors.TextMuted
			permenBtn.Text = "🍬 Permen Darurat\n(Sisa ≤ Rp2rb)"
		end
	end

	if confirmBtn then
		if currentExpectedChange == 0 then
			confirmBtn.Text = "UANG PAS! TERIMA & CETAK STRUK"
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
	activeCustomer = customer
	if activeCustomerId ~= customer.id then
		activeCustomerId = customer.id
		table.clear(selectedNotes)
	end

	local methodLower = string.lower(tostring(customer.order.paymentMethod or "cash"))
	isQrisViewActive = (customer.state == "QRIS_CONFIRM") or (methodLower == "qris")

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

	if isQrisViewActive then
		AudioController.play("sfx_qris_beep")
	else
		AudioController.play("sfx_cash_drawer")
	end

	drawer.Visible = true
	refreshPaymentView()
end

function PaymentModal.close()
	stopQrisScanAnimation()
	if drawer then
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(drawer) then
			GuiService.SelectedObject = nil
		end
		drawer.Visible = false
	end
end

function PaymentModal.isVisible(): boolean
	return drawer ~= nil and drawer.Visible
end

function PaymentModal.setQrisView(enabled: boolean)
	isQrisViewActive = enabled
	if drawer and drawer.Visible then
		refreshPaymentView()
	end
end

local function makeChip(parent: Instance, order: number, caption: string, bg: Color3, valColor: Color3): TextLabel
	local chip = Instance.new("Frame")
	chip.Size = UDim2.new(0.194, 0, 1, 0)
	chip.BackgroundColor3 = bg
	chip.LayoutOrder = order
	chip.Parent = parent
	Theme.addCorner(chip, 8)
	Theme.addStroke(chip, Theme.Colors.Border, 1.2)
	Theme.addPadding(chip, 3, 3, 8, 8)

	local cap = Instance.new("TextLabel")
	cap.Size = UDim2.new(1, 0, 0, 12)
	cap.BackgroundTransparency = 1
	cap.Text = caption
	cap.TextColor3 = Theme.Colors.TextMuted
	cap.Font = Theme.Fonts.Heading
	cap.TextSize = 11
	cap.TextXAlignment = Enum.TextXAlignment.Left
	cap.Parent = chip

	local val = Instance.new("TextLabel")
	val.Size = UDim2.new(1, 0, 0, 22)
	val.Position = UDim2.new(0, 0, 0, 13)
	val.BackgroundTransparency = 1
	val.Text = "Rp0"
	val.TextColor3 = valColor
	val.Font = Theme.Fonts.Heading
	val.TextSize = 16
	val.TextTruncate = Enum.TextTruncate.AtEnd
	val.TextXAlignment = Enum.TextXAlignment.Left
	val.Parent = chip

	return val
end

local function buildGenericQRStandee(parent: Instance)
	-- Standee QR geometris generik 100% murni Frame (nol merek asli, nol aset eksternal)
	local standee = Instance.new("Frame")
	standee.Name = "QRStandeeCard"
	standee.Size = UDim2.new(0.38, -6, 1, 0)
	standee.BackgroundColor3 = Theme.Colors.SurfaceWhite
	standee.BorderSizePixel = 0
	standee.Parent = parent
	Theme.addCorner(standee, 11)
	Theme.addStroke(standee, Theme.Colors.Primary, 1.8)
	Theme.addPadding(standee, 8, 8, 12, 12)

	local topTag = Instance.new("TextLabel")
	topTag.Size = UDim2.new(1, 0, 0, 18)
	topTag.BackgroundColor3 = Theme.Colors.Primary
	topTag.Text = "QRIS LOKET PPOB"
	topTag.TextColor3 = Theme.Colors.TextInverse
	topTag.Font = Theme.Fonts.Heading
	topTag.TextSize = 11
	topTag.Parent = standee
	Theme.addCorner(topTag, 5)

	local qrBox = Instance.new("Frame")
	qrBox.Name = "QRCodeArea"
	qrBox.Size = UDim2.fromOffset(120, 120)
	qrBox.Position = UDim2.new(0.5, 0, 0, 24)
	qrBox.AnchorPoint = Vector2.new(0.5, 0)
	qrBox.BackgroundColor3 = Color3.fromRGB(250, 250, 248)
	qrBox.BorderSizePixel = 0
	qrBox.ClipsDescendants = true
	qrBox.Parent = standee
	Theme.addCorner(qrBox, 8)
	Theme.addStroke(qrBox, Theme.Colors.BorderStrong, 1.5)

	-- 3 Finder Squares klasik di sudut QR + grid blok data generik
	local finders = {
		{ x = 10, y = 10 },
		{ x = 78, y = 10 },
		{ x = 10, y = 78 },
	}
	for fIdx, pos in ipairs(finders) do
		local outer = Instance.new("Frame")
		outer.Name = "Finder_" .. tostring(fIdx)
		outer.Size = UDim2.fromOffset(32, 32)
		outer.Position = UDim2.fromOffset(pos.x, pos.y)
		outer.BackgroundColor3 = Theme.Colors.TextMain
		outer.BorderSizePixel = 0
		outer.Parent = qrBox

		local innerWhite = Instance.new("Frame")
		innerWhite.Size = UDim2.fromOffset(22, 22)
		innerWhite.Position = UDim2.fromOffset(5, 5)
		innerWhite.BackgroundColor3 = Theme.Colors.SurfaceWhite
		innerWhite.BorderSizePixel = 0
		innerWhite.Parent = outer

		local core = Instance.new("Frame")
		core.Size = UDim2.fromOffset(12, 12)
		core.Position = UDim2.fromOffset(5, 5)
		core.BackgroundColor3 = Theme.Colors.Primary
		core.BorderSizePixel = 0
		core.Parent = innerWhite
	end

	local dots = {
		{ 48, 14 }, { 62, 14 }, { 48, 28 }, { 48, 46 }, { 62, 46 }, { 78, 48 },
		{ 94, 48 }, { 48, 62 }, { 68, 64 }, { 84, 66 }, { 50, 80 }, { 66, 82 },
		{ 82, 82 }, { 96, 82 }, { 62, 96 }, { 82, 96 }, { 14, 50 }, { 28, 60 },
	}
	for dIdx, dPos in ipairs(dots) do
		local sq = Instance.new("Frame")
		sq.Name = "QDot_" .. tostring(dIdx)
		sq.Size = UDim2.fromOffset(10, 10)
		sq.Position = UDim2.fromOffset(dPos[1], dPos[2])
		sq.BackgroundColor3 = Theme.Colors.TextMain
		sq.BorderSizePixel = 0
		sq.Parent = qrBox
	end

	-- Garis laser hijau animasi scan
	local scanBar = Instance.new("Frame")
	scanBar.Name = "ScanLaser"
	scanBar.Size = UDim2.new(0.84, 0, 0, 4)
	scanBar.Position = UDim2.new(0.08, 0, 0.2, 0)
	scanBar.BackgroundColor3 = Theme.Colors.Primary
	scanBar.BorderSizePixel = 0
	scanBar.ZIndex = 4
	scanBar.Parent = qrBox
	Theme.addCorner(scanBar, 2)
	qrisScanLine = scanBar

	local locName = Instance.new("TextLabel")
	locName.Name = "QRLoketName"
	locName.Size = UDim2.new(1, 0, 0, 24)
	locName.Position = UDim2.new(0, 0, 1, 0)
	locName.AnchorPoint = Vector2.new(0, 1)
	locName.BackgroundTransparency = 1
	locName.AutoLocalize = false
	locName.RichText = false
	locName.Text = "LOKET PPOB"
	locName.TextColor3 = Theme.Colors.TextMain
	locName.Font = Theme.Fonts.Heading
	locName.TextSize = 14
	locName.TextTruncate = Enum.TextTruncate.AtEnd
	locName.Parent = standee
	qrisLoketLabel = locName
end

function PaymentModal.init(parentGui: ScreenGui)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	-- Bottom-docked drawer: 940x256 (35.6% di 720p, 37.5% di iPhone SE -> tetap <= 38%!)
	local card = Instance.new("Frame")
	card.Name = "PaymentDrawer"
	card.Size = UDim2.fromOffset(940, 256)
	card.Position = UDim2.new(0.5, 0, 1, -10)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.BackgroundColor3 = Theme.Colors.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.SelectionGroup = true
	card.Visible = false
	card.ZIndex = 16
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.BorderStrong, 2)
	Theme.attachModalScale(card, { baseWidth = 940, baseHeight = 256, isBottomDrawer = true })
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
	hTitle.Size = UDim2.new(1, -264, 1, 0)
	hTitle.Position = UDim2.new(0, 14, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.Text = "TAHAP 2: PEMBAYARAN TUNAI — SUSUN PECAHAN KEMBALIAN"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 14
	hTitle.TextTruncate = Enum.TextTruncate.AtEnd
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header
	headerTitleLabel = hTitle

	-- Mode Switcher TUNAI / QRIS di header kanan
	local cTab = Theme.createButton({
		Name = "PayModeCashBtn",
		Text = "TUNAI",
		Size = UDim2.fromOffset(80, 34),
		Position = UDim2.new(1, -158, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.PrimaryDark,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 7,
		Parent = header,
	})
	cTab.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		isQrisViewActive = false
		ClientState.requestSelectPayment(activeCounterIndex, "CASH")
		refreshPaymentView()
	end)
	cashTabBtn = cTab

	local qTab = Theme.createButton({
		Name = "PayModeQrisBtn",
		Text = "⚡ QRIS",
		Size = UDim2.fromOffset(94, 34),
		Position = UDim2.new(1, -58, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.PrimaryDark,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 7,
		Parent = header,
	})
	qTab.MouseButton1Click:Connect(function()
		if ClientState.getUpgradeLevel("qris_unlock") < 1 then
			AudioController.play("sfx_ui_click")
			if onInfoToastCallback then
				onInfoToastCallback("Buka upgrade 'Pembayaran QRIS' di Toko & Upgrade untuk transaksi non-tunai!")
			end
			return
		end
		AudioController.play("sfx_qris_beep")
		isQrisViewActive = true
		ClientState.requestSelectPayment(activeCounterIndex, "QRIS")
		refreshPaymentView()
	end)
	qrisTabBtn = qTab

	local closeBtn = Theme.createButton({
		Name = "ClosePaymentBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 36),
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

	-- =========================================================================
	-- VIEW 1: MODE TUNAI (Ringkasan + 7 Pecahan + Uang Pas / Tunda / Permen / Konfirmasi)
	-- =========================================================================
	local cashView = Instance.new("Frame")
	cashView.Name = "CashPaymentView"
	cashView.Size = UDim2.fromScale(1, 1)
	cashView.BackgroundTransparency = 1
	cashView.Parent = content
	cashViewFrame = cashView

	local topStrip = Instance.new("Frame")
	topStrip.Size = UDim2.new(1, 0, 0, 42)
	topStrip.BackgroundTransparency = 1
	topStrip.Parent = cashView

	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.Padding = UDim.new(0.006, 0)
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.Parent = topStrip

	billValueLabel = makeChip(topStrip, 1, "TAGIHAN", Theme.Colors.SurfaceWhite, Theme.Colors.TextMain)
	paidValueLabel = makeChip(topStrip, 2, "DIBAYAR", Theme.Colors.SurfaceWhite, Theme.Colors.TextMain)
	expectedChangeLabel = makeChip(topStrip, 3, "KEMBALIAN WAJIB", Theme.Colors.GoldSoft, Theme.Colors.GoldText)
	selectedChangeLabel = makeChip(topStrip, 4, "DIPILIH KAMU", Theme.Colors.PrimarySoft, Theme.Colors.PrimaryDark)

	local sugBtn = Theme.createButton({
		Name = "AutoSuggestChangeBtn",
		Text = "Saran",
		Size = UDim2.new(0.094, 0, 1, 0),
		BgColor = Theme.Colors.PrimarySoft,
		TextColor = Theme.Colors.PrimaryDark,
		Font = Theme.Fonts.Heading,
		TextSize = 13,
		Radius = 8,
		LayoutOrder = 5,
		Parent = topStrip,
	})
	sugBtn.Visible = false
	Theme.addStroke(sugBtn, Theme.Colors.Primary, 1.2)
	sugBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		local plan = suggestExactNotes(ClientState.getState().drawerStock or {}, currentExpectedChange)
		if plan then
			table.clear(selectedNotes)
			for k, v in pairs(plan) do
				selectedNotes[k] = v
			end
			refreshPaymentView()
		elseif onInfoToastCallback then
			onInfoToastCallback("Stok pecahan laci tidak cukup — coba Permen Darurat, Minta Uang Pas, atau Tukar Uang!")
		end
	end)
	suggestBtn = sugBtn

	local resetBtn = Theme.createButton({
		Name = "ResetChangeBtn",
		Text = "Reset",
		Size = UDim2.new(0.094, 0, 1, 0),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.Danger,
		Font = Theme.Fonts.Heading,
		TextSize = 13,
		Radius = 8,
		LayoutOrder = 6,
		Parent = topStrip,
	})
	Theme.addStroke(resetBtn, Theme.Colors.BorderStrong, 1.2)
	resetBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		table.clear(selectedNotes)
		refreshPaymentView()
	end)

	-- Baris tengah: 7 Kartu Pecahan Rupiah nyata dari drawerStock
	local trayRow = Instance.new("Frame")
	trayRow.Name = "DenomTrayGrid"
	trayRow.Size = UDim2.new(1, 0, 0, 98)
	trayRow.Position = UDim2.new(0, 0, 0, 48)
	trayRow.BackgroundTransparency = 1
	trayRow.Parent = cashView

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
		noteBtn.Size = UDim2.fromOffset(122, 100)
		noteBtn.BackgroundColor3 = noteColor
		noteBtn.Text = ""
		noteBtn.AutoButtonColor = true
		noteBtn.LayoutOrder = idx
		noteBtn.Parent = trayRow
		Theme.addCorner(noteBtn, 10)
		local noteStroke = Theme.addStroke(noteBtn, Color3.fromRGB(255, 255, 255), 1.4)

		local bigTag = Instance.new("TextLabel")
		bigTag.Size = UDim2.new(0.65, 0, 0, 24)
		bigTag.Position = UDim2.new(0, 8, 0, 7)
		bigTag.BackgroundTransparency = 1
		bigTag.Text = shortLabel
		bigTag.TextColor3 = Theme.Colors.TextInverse
		bigTag.Font = Theme.Fonts.Heading
		bigTag.TextSize = 20
		bigTag.TextXAlignment = Enum.TextXAlignment.Left
		bigTag.Parent = noteBtn

		local valLbl = Instance.new("TextLabel")
		valLbl.Size = UDim2.new(1, -14, 0, 18)
		valLbl.Position = UDim2.new(0, 8, 0, 35)
		valLbl.BackgroundTransparency = 1
		valLbl.Text = FormatUtil.formatRupiah(denomVal)
		valLbl.TextColor3 = Theme.Colors.TextInverse
		valLbl.Font = Theme.Fonts.SemiBold
		valLbl.TextSize = 12
		valLbl.TextXAlignment = Enum.TextXAlignment.Left
		valLbl.Parent = noteBtn

		local stockLbl = Instance.new("TextLabel")
		stockLbl.Size = UDim2.new(0.62, 0, 0, 18)
		stockLbl.Position = UDim2.new(0, 8, 1, -22)
		stockLbl.BackgroundTransparency = 1
		stockLbl.Text = "Stok 0"
		stockLbl.TextColor3 = Color3.fromRGB(246, 250, 252)
		stockLbl.Font = Theme.Fonts.SemiBold
		stockLbl.TextSize = 12
		stockLbl.TextXAlignment = Enum.TextXAlignment.Left
		stockLbl.Parent = noteBtn

		local pickedBadge = Instance.new("TextLabel")
		pickedBadge.Size = UDim2.fromOffset(36, 22)
		pickedBadge.Position = UDim2.new(1, -6, 0, 6)
		pickedBadge.AnchorPoint = Vector2.new(1, 0)
		pickedBadge.BackgroundColor3 = Theme.Colors.Gold
		pickedBadge.Text = "×1"
		pickedBadge.TextColor3 = Theme.Colors.TextMain
		pickedBadge.Font = Theme.Fonts.Heading
		pickedBadge.TextSize = 12
		pickedBadge.Visible = false
		pickedBadge.Parent = noteBtn
		Theme.addCorner(pickedBadge, 6)

		local minusOne = Theme.createButton({
			Name = "Minus_" .. key,
			Text = "−1",
			Size = UDim2.fromOffset(36, 30),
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
			refreshPaymentView()
		end)

		noteBtn.MouseButton1Click:Connect(function()
			local st = ClientState.getState()
			local avail = (st.drawerStock and st.drawerStock[key]) or 0
			local cur = selectedNotes[key] or 0
			if cur < avail then
				AudioController.play("sfx_numpad_beep")
				selectedNotes[key] = cur + 1
				refreshPaymentView()
			end
		end)

		denomWidgets[key] = {
			card = noteBtn,
			stroke = noteStroke,
			stockLabel = stockLbl,
			pickedBadge = pickedBadge,
			minusBtn = minusOne,
		}
	end

	-- Baris bawah (48px): Minta Uang Pas | Tunda & Tukar | Permen Darurat | Konfirmasi Kembalian
	local actionRow = Instance.new("Frame")
	actionRow.Name = "PaymentActionRow"
	actionRow.Size = UDim2.new(1, 0, 0, 48)
	actionRow.Position = UDim2.new(0, 0, 1, 0)
	actionRow.AnchorPoint = Vector2.new(0, 1)
	actionRow.BackgroundTransparency = 1
	actionRow.Parent = cashView

	local actionLayout = Instance.new("UIListLayout")
	actionLayout.FillDirection = Enum.FillDirection.Horizontal
	actionLayout.Padding = UDim.new(0.008, 0)
	actionLayout.SortOrder = Enum.SortOrder.LayoutOrder
	actionLayout.Parent = actionRow

	local exactBtn = Theme.createButton({
		Name = "AskExactCashBtn",
		Text = "Tanya\nUang Pas",
		Size = UDim2.new(0.145, 0, 1, 0),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 9,
		LayoutOrder = 1,
		Parent = actionRow,
	})
	Theme.addStroke(exactBtn, Theme.Colors.BorderStrong, 1.3)
	exactBtn.MouseButton1Click:Connect(function()
		if not exactBtn.Active then
			return
		end
		AudioController.play("sfx_ui_click")
		ClientState.requestAskExactCash(activeCounterIndex, "ASK_EXACT")
	end)
	askExactBtn = exactBtn

	local postponeBtn = Theme.createButton({
		Name = "PostponeExchangeBtn",
		Text = "Tunda &\nTukar Uang",
		Size = UDim2.new(0.145, 0, 1, 0),
		BgColor = Theme.Colors.WarnSoft,
		TextColor = Theme.Colors.GoldText,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 9,
		LayoutOrder = 2,
		Parent = actionRow,
	})
	Theme.addStroke(postponeBtn, Theme.Colors.Warn, 1.3)
	postponeBtn.MouseButton1Click:Connect(function()
		if not postponeBtn.Active then
			return
		end
		AudioController.play("sfx_ui_click")
		ClientState.requestAskExactCash(activeCounterIndex, "POSTPONE")
	end)
	postponeBtnRef = postponeBtn

	local candyBtn = Theme.createButton({
		Name = "PermenDaruratBtn",
		Text = "🍬 Permen Darurat\n(Sisa ≤ Rp2rb)",
		Size = UDim2.new(0.185, 0, 1, 0),
		BgColor = Theme.Colors.SurfaceSubtle,
		TextColor = Theme.Colors.TextMuted,
		Font = Theme.Fonts.Heading,
		TextSize = 11,
		Radius = 9,
		LayoutOrder = 3,
		Parent = actionRow,
	})
	Theme.addStroke(candyBtn, Theme.Colors.Gold, 1.3)
	candyBtn.MouseButton1Click:Connect(function()
		if not candyBtn.Active then
			return
		end
		AudioController.play("sfx_ui_click")
		ClientState.requestAskExactCash(activeCounterIndex, "PERMEN_DARURAT")
	end)
	permenBtn = candyBtn

	local okBtn = Theme.createButton({
		Name = "ConfirmChangeBtn",
		Text = "KONFIRMASI KEMBALIAN",
		Size = UDim2.new(0.501, 0, 1, 0),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 15,
		Radius = 10,
		LayoutOrder = 4,
		Parent = actionRow,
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

	-- =========================================================================
	-- VIEW 2: MODE QRIS (Standee QR Generik + Konfirmasi Instan Bebas Kembalian)
	-- =========================================================================
	local qView = Instance.new("Frame")
	qView.Name = "QrisPaymentView"
	qView.Size = UDim2.fromScale(1, 1)
	qView.BackgroundTransparency = 1
	qView.Visible = false
	qView.Parent = content
	qrisViewFrame = qView

	buildGenericQRStandee(qView)

	local qRight = Instance.new("Frame")
	qRight.Size = UDim2.new(0.62, -6, 1, 0)
	qRight.Position = UDim2.new(0.38, 6, 0, 0)
	qRight.BackgroundColor3 = Theme.Colors.SurfaceWhite
	qRight.BorderSizePixel = 0
	qRight.Parent = qView
	Theme.addCorner(qRight, 11)
	Theme.addStroke(qRight, Theme.Colors.Primary, 1.5)
	Theme.addPadding(qRight, 10, 10, 16, 16)

	local qBadge = Instance.new("TextLabel")
	qBadge.Size = UDim2.new(1, 0, 0, 20)
	qBadge.BackgroundTransparency = 1
	qBadge.Text = "PEMBAYARAN NON-TUNAI QRIS AKTIF"
	qBadge.TextColor3 = Theme.Colors.Primary
	qBadge.Font = Theme.Fonts.Heading
	qBadge.TextSize = 13
	qBadge.TextXAlignment = Enum.TextXAlignment.Left
	qBadge.Parent = qRight

	local qTotal = Instance.new("TextLabel")
	qTotal.Name = "QrisTotalText"
	qTotal.Size = UDim2.new(1, 0, 0, 32)
	qTotal.Position = UDim2.new(0, 0, 0, 22)
	qTotal.BackgroundTransparency = 1
	qTotal.Text = "Total Tagihan: Rp0"
	qTotal.TextColor3 = Theme.Colors.TextMain
	qTotal.Font = Theme.Fonts.Heading
	qTotal.TextSize = 24
	qTotal.TextXAlignment = Enum.TextXAlignment.Left
	qTotal.Parent = qRight
	qrisTotalLabel = qTotal

	local qDesc = Instance.new("TextLabel")
	qDesc.Size = UDim2.new(1, 0, 0, 36)
	qDesc.Position = UDim2.new(0, 0, 0, 58)
	qDesc.BackgroundTransparency = 1
	qDesc.Text = "✓ Pembayaran QRIS langsung pas tanpa mengurangi stok pecahan kembalian di laci kas!"
	qDesc.TextColor3 = Theme.Colors.TextMuted
	qDesc.Font = Theme.Fonts.SemiBold
	qDesc.TextSize = 13
	qDesc.TextWrapped = true
	qDesc.TextXAlignment = Enum.TextXAlignment.Left
	qDesc.Parent = qRight

	local qActionRow = Instance.new("Frame")
	qActionRow.Size = UDim2.new(1, 0, 0, 54)
	qActionRow.Position = UDim2.new(0, 0, 1, 0)
	qActionRow.AnchorPoint = Vector2.new(0, 1)
	qActionRow.BackgroundTransparency = 1
	qActionRow.Parent = qRight

	local backCashBtn = Theme.createButton({
		Name = "SwitchBackCashBtn",
		Text = "Pakai\nTunai",
		Size = UDim2.new(0.24, 0, 1, 0),
		BgColor = Theme.Colors.SurfaceSubtle,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.SemiBold,
		TextSize = 13,
		Radius = 10,
		Parent = qActionRow,
	})
	Theme.addStroke(backCashBtn, Theme.Colors.BorderStrong, 1.2)
	backCashBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		isQrisViewActive = false
		ClientState.requestSelectPayment(activeCounterIndex, "CASH")
		refreshPaymentView()
	end)

	local qOkBtn = Theme.createButton({
		Name = "ConfirmQrisBtn",
		Text = "✓ KONFIRMASI SCAN QRIS & LANJUT CETAK",
		Size = UDim2.new(0.74, 0, 1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 15,
		Radius = 10,
		Parent = qActionRow,
	})
	qOkBtn.MouseButton1Click:Connect(function()
		if not qOkBtn.Active then
			return
		end
		AudioController.play("sfx_qris_beep")
		ClientState.requestSelectPayment(activeCounterIndex, "QRIS")
	end)
	qrisConfirmBtn = qOkBtn

	ClientState.onStateChanged(function()
		if drawer and drawer.Visible then
			refreshPaymentView()
		end
	end)
end

return PaymentModal
