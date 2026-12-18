--!strict
-- ReceiptModal.luau
-- Bottom-docked cashier drawer Tahap 3 (940x256 = 35.6% di 720p, 37.5% di iPhone SE -> <= 38% batas keras!).
-- Milestone 2:
--   - Mencetak nama custom `loketName` milik pemain pada struk continuous-form (AutoLocalize=false!)
--   - Menampilkan metode bayar aktual (QRIS vs TUNAI)
--   - Menangani gangguan PRINTER_JAMMED (tombol cepat Tarik Kertas & Bereskan -> RequestFixMachine)

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)

local AudioController = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Theme)

local ReceiptModal = {}

local RECEIPT_LINE_WIDTH = 40

local drawer: Frame? = nil
local receiptBodyLabel: TextLabel? = nil
local statusLabel: TextLabel? = nil
local printBarBg: Frame? = nil
local printBarFill: Frame? = nil
local primaryBtn: TextButton? = nil

local activeCounterIndex = 1
local activeState = "READY_TO_PRINT"
local printTween: Tween? = nil
local onCloseCallback: (() -> ())? = nil

function ReceiptModal.onClosed(cb: () -> ())
	onCloseCallback = cb
end

local function centerReceiptLine(raw: string): string
	local text = raw
	if #text > RECEIPT_LINE_WIDTH then
		text = string.sub(text, 1, RECEIPT_LINE_WIDTH)
	end
	local padTotal = math.max(0, RECEIPT_LINE_WIDTH - #text)
	local padLeft = math.floor(padTotal / 2)
	local padRight = padTotal - padLeft
	return string.rep(" ", padLeft) .. text .. string.rep(" ", padRight)
end

local function resolveCustomLoketHeader(): string
	local state = ClientState.getState()
	local rawName = state.loketName
	if typeof(rawName) == "string" and rawName ~= "" then
		return centerReceiptLine(string.upper(rawName) .. " - STRUK PPOB")
	end
	return centerReceiptLine("LOKET PPOB KAMPUNG - STRUK RESMI")
end

local function buildReceiptText(customer: ClientState.ClientCustomer): string
	local canonicalSvcId = CustomersConfig.resolveServiceId(customer.order.serviceId)
	local svc = TransactionsConfig.Services[canonicalSvcId] or TransactionsConfig.Services[customer.order.serviceId]
	local svcName = if svc then string.upper(svc.shortLabel) else "PPOB"
	local unitWord = FormatUtil.getBillUnitLabel(canonicalSvcId)
	local maskedIdpel = FormatUtil.maskIdpel(customer.order.idpel)
	local isQris = string.lower(tostring(customer.order.paymentMethod or "cash")) == "qris"
	local payTag = if isQris then "QRIS " else "TUNAI"
	local paidText = if isQris then "NON-TUNAI" else FormatUtil.formatRupiah(customer.order.paidAmount)
	local changeText = if isQris then "Rp0" else FormatUtil.formatRupiah(customer.order.expectedChange)

	local statusLine = if customer.state == "READY_HANDOVER"
		then "TERCETAK - SIAP SERAH"
		elseif customer.state == "PRINTER_JAMMED" then "KERTAS NYANGKUT!"
		else "SIAP CETAK DOT-9"

	return table.concat({
		"========================================",
		resolveCustomLoketHeader(),
		"========================================",
		string.format("PELANGGAN: %-13s LAYANAN: %s", string.sub(customer.displayName, 1, 13), svcName),
		string.format("IDPEL    : %-13s JUMLAH : %d %s", maskedIdpel, customer.order.billCount, unitWord),
		"----------------------------------------",
		string.format("TOTAL    : %-12s  %s  : %s", FormatUtil.formatRupiah(customer.order.totalBill), payTag, paidText),
		string.format("KEMBALI  : %-12s  STATUS : %s", changeText, statusLine),
		"----------------------------------------",
		centerReceiptLine("*** TERIMA KASIH BANYAK ***"),
	}, "\n")
end

local function refreshActionVisuals(stateStr: string, printDuration: number?)
	local jammed = (stateStr == "PRINTER_JAMMED") or ClientState.hasActiveDisruption("PRINTER_JAMMED", activeCounterIndex)
	activeState = if jammed then "PRINTER_JAMMED" else stateStr

	if not primaryBtn or not statusLabel or not printBarBg or not printBarFill then
		return
	end

	if printTween then
		printTween:Cancel()
		printTween = nil
	end

	if jammed then
		local tapTag = ""
		for _, item in ipairs(ClientState.getActiveDisruptions()) do
			if item.kind == "PRINTER_JAMMED" and item.counterIndex == activeCounterIndex then
				if item.tapsRequired and item.tapsRequired > 1 then
					tapTag = string.format(" (%d/%d)", item.tapsDone or 0, item.tapsRequired)
				end
				break
			end
		end
		statusLabel.Text = "⚠ KERTAS MACET! Printer tersangkut atau ada kucing tidur di atas printer!"
		statusLabel.TextColor3 = Theme.Colors.Danger
		printBarBg.Visible = false
		primaryBtn.Active = true
		primaryBtn.Text = "🔧 TARIK KERTAS &\nBERESKAN PRINTER!" .. tapTag
		primaryBtn.BackgroundColor3 = Theme.Colors.Danger
		primaryBtn.TextColor3 = Theme.Colors.TextInverse
	elseif stateStr == "READY_TO_PRINT" then
		statusLabel.Text = "Printer Dot Matrix 9-Pin siap — tekan CETAK STRUK!"
		statusLabel.TextColor3 = Theme.Colors.TextMuted
		printBarBg.Visible = false
		primaryBtn.Active = true
		primaryBtn.Text = "CETAK STRUK\n(DOT MATRIX 9-PIN)"
		primaryBtn.BackgroundColor3 = Theme.Colors.Primary
		primaryBtn.TextColor3 = Theme.Colors.TextInverse
	elseif stateStr == "PRINTING_RECEIPT" then
		statusLabel.Text = "Mencetak struk... (bzz-dzzt!) Lihat kertas keluar dari printer!"
		statusLabel.TextColor3 = Theme.Colors.GoldText
		printBarBg.Visible = true
		printBarFill.Size = UDim2.fromScale(0.05, 1)
		primaryBtn.Active = false
		primaryBtn.Text = "SEDANG MENCETAK STRUK..."
		primaryBtn.BackgroundColor3 = Theme.Colors.BorderStrong
		primaryBtn.TextColor3 = Theme.Colors.TextInverse

		local tw = TweenService:Create(
			printBarFill,
			TweenInfo.new(math.max(0.3, printDuration or 2.0), Enum.EasingStyle.Linear),
			{ Size = UDim2.fromScale(1, 1) }
		)
		printTween = tw
		tw:Play()
	elseif stateStr == "READY_HANDOVER" then
		statusLabel.Text = "Struk selesai dicetak! Serahkan ke pelanggan untuk terima komisi."
		statusLabel.TextColor3 = Theme.Colors.PrimaryDark
		printBarBg.Visible = false
		primaryBtn.Active = true
		primaryBtn.Text = "SERAHKAN STRUK &\nTERIMA KOMISI"
		primaryBtn.BackgroundColor3 = Theme.Colors.Gold
		primaryBtn.TextColor3 = Theme.Colors.TextMain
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
	AudioController.stop("sfx_dotmatrix_print")
	if printTween then
		printTween:Cancel()
		printTween = nil
	end
	if drawer then
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(drawer) then
			GuiService.SelectedObject = nil
		end
		drawer.Visible = false
	end
end

function ReceiptModal.isVisible(): boolean
	return drawer ~= nil and drawer.Visible
end

function ReceiptModal.init(parentGui: ScreenGui)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	-- 940x256 = 35.6% di 720p, 37.5% di iPhone SE (tetap <= 38%!)
	local card = Instance.new("Frame")
	card.Name = "ReceiptDrawer"
	card.Size = UDim2.fromOffset(940, 256)
	card.Position = UDim2.new(0.5, 0, 1, -10)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.BackgroundColor3 = Theme.Colors.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.SelectionGroup = true
	card.Visible = false
	card.ZIndex = 17
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.BorderStrong, 2)
	Theme.attachModalScale(card, { baseWidth = 940, baseHeight = 256, isBottomDrawer = true })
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
	rBody.AutoLocalize = false
	rBody.RichText = false
	rBody.Text = ""
	rBody.TextColor3 = Theme.Colors.TextMain
	rBody.Font = Theme.Fonts.Mono
	rBody.TextSize = 13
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
	statLbl.AutoLocalize = false
	statLbl.Text = "Siap cetak struk..."
	statLbl.TextColor3 = Theme.Colors.TextMuted
	statLbl.Font = Theme.Fonts.SemiBold
	statLbl.TextSize = 13
	statLbl.TextWrapped = true
	statLbl.TextXAlignment = Enum.TextXAlignment.Left
	statLbl.TextYAlignment = Enum.TextYAlignment.Top
	statLbl.Parent = rightCol
	statusLabel = statLbl

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, 0, 0, 14)
	barBg.Position = UDim2.new(0, 0, 0, 56)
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
		Size = UDim2.new(1, 0, 0, 92),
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
		if activeState == "PRINTER_JAMMED" then
			AudioController.play("sfx_printer_jam")
			ClientState.requestFixMachine("PRINTER_JAMMED", activeCounterIndex)
		elseif activeState == "READY_TO_PRINT" then
			AudioController.play("sfx_ui_click")
			ClientState.fireServer(RemotesContract.ClientToServer.RequestPrintReceipt, activeCounterIndex)
		elseif activeState == "READY_HANDOVER" then
			AudioController.play("sfx_ui_click")
			ClientState.fireServer(RemotesContract.ClientToServer.RequestHandoverReceipt, activeCounterIndex)
		end
	end)
	primaryBtn = btn

	ClientState.onStateChanged(function()
		if ReceiptModal.isVisible() then
			local cust = ClientState.getMyCounterCustomer(activeCounterIndex)
			if cust then
				if receiptBodyLabel then
					receiptBodyLabel.Text = buildReceiptText(cust)
				end
				refreshActionVisuals(cust.state, nil)
			end
		end
	end)
end

return ReceiptModal
