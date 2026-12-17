--!strict
-- ReceiptModal.luau
-- Bottom-docked cashier drawer Tahap 3 (<=36.5% tinggi layar) untuk Printer Dot Matrix 9-Pin.
-- Saat mencetak, pemain tetap bisa melihat animasi kertas 3D keluar dari printer di atas meja loket!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)

local ClientState = require(script.Parent.Parent.ClientState)
local AudioController = require(script.Parent.Parent.AudioController)
local Theme = require(script.Parent.Theme)

local ReceiptModal = {}

local drawer: Frame? = nil
local receiptBodyLabel: TextLabel? = nil
local statusLabel: TextLabel? = nil
local printBarBg: Frame? = nil
local printBarFill: Frame? = nil
local primaryBtn: TextButton? = nil

local activeCounterIndex = 1
local activeState = "READY_TO_PRINT"
local onCloseCallback: (() -> ())? = nil

function ReceiptModal.onClosed(cb: () -> ())
	onCloseCallback = cb
end

local function buildReceiptText(customer: ClientState.ClientCustomer): string
	local svc = TransactionsConfig.Services[customer.order.serviceId]
	local svcName = if svc then string.upper(svc.displayName) else "LAYANAN PPOB"
	local unitWord = FormatUtil.getBillUnitLabel(customer.order.serviceId)
	local maskedIdpel = FormatUtil.maskIdpel(customer.order.idpel)
	local statusLine = if customer.state == "READY_HANDOVER" then "TERCETAK - SIAP SERAH" else "SIAP CETAK DOT-9"

	return table.concat({
		"========================================",
		"   LOKET BERKAH BERSAMA — STRUK PPOB    ",
		"========================================",
		string.format("PELANGGAN: %-14s LAYANAN: %s", customer.displayName, svcName),
		string.format("IDPEL    : %-14s JUMLAH : %d %s", maskedIdpel, customer.order.billCount, unitWord),
		"----------------------------------------",
		string.format("TOTAL    : %-12s   TUNAI  : %s", FormatUtil.formatRupiah(customer.order.totalBill), FormatUtil.formatRupiah(customer.order.paidAmount)),
		string.format("KEMBALI  : %-12s   STATUS : %s", FormatUtil.formatRupiah(customer.order.expectedChange), statusLine),
		"----------------------------------------",
		"      *** TERIMA KASIH BANYAK ***       ",
	}, "\n")
end

local function refreshActionVisuals(stateStr: string, printDuration: number?)
	activeState = stateStr
	if not primaryBtn or not statusLabel or not printBarBg or not printBarFill then
		return
	end

	if stateStr == "READY_TO_PRINT" then
		statusLabel.Text = "Printer Dot Matrix 9-Pin siap — tekan CETAK STRUK!"
		statusLabel.TextColor3 = Theme.Colors.TextMuted
		printBarBg.Visible = false
		primaryBtn.Active = true
		primaryBtn.Text = "CETAK STRUK\n(DOT MATRIX 9-PIN)"
		primaryBtn.BackgroundColor3 = Theme.Colors.Primary
	elseif stateStr == "PRINTING_RECEIPT" then
		statusLabel.Text = "Mencetak struk... (bzz-dzzt!) Lihat kertas keluar di printer!"
		statusLabel.TextColor3 = Theme.Colors.GoldText
		printBarBg.Visible = true
		printBarFill.Size = UDim2.fromScale(0.05, 1)
		primaryBtn.Active = false
		primaryBtn.Text = "SEDANG MENCETAK STRUK..."
		primaryBtn.BackgroundColor3 = Theme.Colors.BorderStrong

		local tw = TweenService:Create(
			printBarFill,
			TweenInfo.new(math.max(0.3, printDuration or 2.0), Enum.EasingStyle.Linear),
			{ Size = UDim2.fromScale(1, 1) }
		)
		tw:Play()
	elseif stateStr == "READY_HANDOVER" then
		statusLabel.Text = "Struk selesai dicetak! Serahkan ke pelanggan untuk terima komisi."
		statusLabel.TextColor3 = Theme.Colors.PrimaryDark
		printBarBg.Visible = false
		primaryBtn.Active = true
		primaryBtn.Text = "SERAHKAN STRUK &\nTERIMA KOMISI"
		primaryBtn.BackgroundColor3 = Theme.Colors.Gold
	end
end

function ReceiptModal.open(counterIndex: number, customer: ClientState.ClientCustomer, printDuration: number?)
	if not drawer then
		return
	end
	activeCounterIndex = counterIndex
	if receiptBodyLabel then
		receiptBodyLabel.Text = buildReceiptText(customer)
	end
	refreshActionVisuals(customer.state, printDuration)
	drawer.Visible = true
end

function ReceiptModal.close()
	if drawer then
		drawer.Visible = false
	end
end

function ReceiptModal.isVisible(): boolean
	return drawer ~= nil and drawer.Visible
end

function ReceiptModal.init(parentGui: ScreenGui)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	local card = Instance.new("Frame")
	card.Name = "ReceiptDrawer"
	card.Size = UDim2.fromOffset(940, 262)
	card.Position = UDim2.new(0.5, 0, 1, -10)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.BackgroundColor3 = Theme.Colors.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.Visible = false
	card.ZIndex = 17
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.BorderStrong, 2)
	drawer = card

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
	hTitle.Text = "TAHAP 3: PRINTER DOT MATRIX 9-PIN — CETAK & SERAHKAN STRUK"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 14
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local closeBtn = Theme.createButton({
		Name = "CloseReceiptBtn",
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
		ReceiptModal.close()
		if onCloseCallback then
			onCloseCallback()
		end
	end)

	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, -20, 1, -48)
	content.Position = UDim2.new(0, 10, 0, 43)
	content.BackgroundTransparency = 1
	content.Parent = card

	-- Kiri (60%): Kertas continuous-form dot matrix 9-pin dengan lubang traktor samping
	local paper = Instance.new("Frame")
	paper.Name = "ContinuousPaper"
	paper.Size = UDim2.new(0.6, -6, 1, 0)
	paper.BackgroundColor3 = Theme.Colors.ReceiptPaper
	paper.BorderSizePixel = 0
	paper.Parent = content
	Theme.addCorner(paper, 8)
	Theme.addStroke(paper, Theme.Colors.BorderStrong, 1.5)

	for row = 0, 4 do
		if row % 2 == 1 then
			local stripe = Instance.new("Frame")
			stripe.Size = UDim2.new(1, -40, 0, 32)
			stripe.Position = UDim2.new(0, 20, 0, 14 + row * 38)
			stripe.BackgroundColor3 = Theme.Colors.ReceiptStripe
			stripe.BackgroundTransparency = 0.45
			stripe.BorderSizePixel = 0
			stripe.Parent = paper
		end
		for _, xPos in { 7, -15 } do
			local hole = Instance.new("Frame")
			hole.Size = UDim2.fromOffset(8, 8)
			hole.Position = if xPos > 0
				then UDim2.new(0, xPos, 0, 18 + row * 40)
				else UDim2.new(1, xPos, 0, 18 + row * 40)
			hole.BackgroundColor3 = Theme.Colors.SurfaceSubtle
			hole.BorderSizePixel = 0
			hole.Parent = paper
			Theme.addCorner(hole, 4)
			Theme.addStroke(hole, Theme.Colors.BorderStrong, 1)
		end
	end

	local rBody = Instance.new("TextLabel")
	rBody.Name = "ReceiptText"
	rBody.Size = UDim2.new(1, -50, 1, -16)
	rBody.Position = UDim2.new(0, 25, 0, 8)
	rBody.BackgroundTransparency = 1
	rBody.Text = ""
	rBody.TextColor3 = Theme.Colors.TextMain
	rBody.Font = Theme.Fonts.Mono
	rBody.TextSize = 14
	rBody.TextXAlignment = Enum.TextXAlignment.Left
	rBody.TextYAlignment = Enum.TextYAlignment.Center
	rBody.ZIndex = 2
	rBody.Parent = paper
	receiptBodyLabel = rBody

	-- Kanan (40%): Status cetak + progress bar + tombol utama besar
	local rightCol = Instance.new("Frame")
	rightCol.Size = UDim2.new(0.4, -4, 1, 0)
	rightCol.Position = UDim2.new(0.6, 4, 0, 0)
	rightCol.BackgroundColor3 = Theme.Colors.SurfaceWhite
	rightCol.Parent = content
	Theme.addCorner(rightCol, 10)
	Theme.addStroke(rightCol, Theme.Colors.Border, 1.5)
	Theme.addPadding(rightCol, 12, 12, 14, 14)

	local statLbl = Instance.new("TextLabel")
	statLbl.Size = UDim2.new(1, 0, 0, 48)
	statLbl.BackgroundTransparency = 1
	statLbl.Text = "Siap cetak struk..."
	statLbl.TextColor3 = Theme.Colors.TextMuted
	statLbl.Font = Theme.Fonts.SemiBold
	statLbl.TextSize = 14
	statLbl.TextWrapped = true
	statLbl.TextXAlignment = Enum.TextXAlignment.Left
	statLbl.TextYAlignment = Enum.TextYAlignment.Top
	statLbl.Parent = rightCol
	statusLabel = statLbl

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, 0, 0, 14)
	barBg.Position = UDim2.new(0, 0, 0, 58)
	barBg.BackgroundColor3 = Theme.Colors.SurfaceSubtle
	barBg.Visible = false
	barBg.Parent = rightCol
	Theme.addCorner(barBg, 7)
	printBarBg = barBg

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(0.1, 1)
	barFill.BackgroundColor3 = Theme.Colors.Gold
	barFill.BorderSizePixel = 0
	barFill.Parent = barBg
	Theme.addCorner(barFill, 7)
	printBarFill = barFill

	local btn = Theme.createButton({
		Name = "ReceiptPrimaryBtn",
		Text = "CETAK STRUK\n(DOT MATRIX 9-PIN)",
		Size = UDim2.new(1, 0, 0, 96),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		TextSize = 17,
		Radius = 11,
		Parent = rightCol,
	})
	btn.MouseButton1Click:Connect(function()
		if not btn.Active then
			return
		end
		AudioController.play("sfx_ui_click")
		if activeState == "READY_TO_PRINT" then
			ClientState.fireServer(RemotesContract.ClientToServer.RequestPrintReceipt, activeCounterIndex)
		elseif activeState == "READY_HANDOVER" then
			ClientState.fireServer(RemotesContract.ClientToServer.RequestHandoverReceipt, activeCounterIndex)
		end
	end)
	primaryBtn = btn
end

return ReceiptModal
