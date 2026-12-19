--!strict
-- DepositBankModal.luau
-- Modal Setor Saldo Deposit PPOB di Bank Kampung Harapan (Item 7):
--   1. Jalur Mesin ATM ("atm"): mesin setor tunai yang sewaktu-waktu bisa mengalami gangguan kaset/jaringan
--      (uang tunai tetap di tangan, kasir bisa pindah menyetor lewat Meja Teller).
--   2. Jalur Meja Teller ("teller"): dilayani langsung petugas bank tanpa potongan jasa dengan antrean nasabah ruangan.
-- Mematuhi standar keterbacaan HP (teks isi >= 14 px, label sekunder >= 12 px, tombol sentuh >= 44x44 px).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local PPOBConfig = require(ReplicatedStorage.Shared.Config.PPOBConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local AudioController = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local MonetizationController = require(script.Parent.Parent.MonetizationController)
local HUDController = require(script.Parent.HUDController)
local Theme = require(script.Parent.Theme)

local DepositBankModal = {}

local C = Theme.Colors
local F = Theme.Fonts

export type DepositChannel = "atm" | "teller"

local initialized = false
local cardFrame: Frame? = nil
local isOpen = false
local activeChannel: DepositChannel = "teller"
local selectedAmount = 50000

local depositRemote: RemoteEvent? = nil
local queueEndAt = 0
local queueTotalSec = 0
local queueAheadCount = 0
local atmCooldownEndAt = 0
local activeStatusKind: "IDLE" | "QUEUING" | "PROCESSING" | "SUCCESS" | "ATM_ERROR" | "REJECTED" = "IDLE"
local statusMessage = ""
local lastErrorCode = "E-91"
local lastPromptOpenAt = 0
local localSync: {
	depositBalance: number?,
	kasSetor: number?,
	cash: number?,
	maxDepositable: number?,
	atmErrorRemainingSec: number?,
} = {}

-- Referensi elemen UI
local headerTitleLbl: TextLabel? = nil
local headerSubLbl: TextLabel? = nil
local tabAtmBtn: TextButton? = nil
local tabTellerBtn: TextButton? = nil
local cashValLbl: TextLabel? = nil
local depositValLbl: TextLabel? = nil
local amountValLbl: TextLabel? = nil
local statusBox: Frame? = nil
local statusTitleLbl: TextLabel? = nil
local statusDescLbl: TextLabel? = nil
local progressTrack: Frame? = nil
local progressFill: Frame? = nil
local primaryActionBtn: TextButton? = nil
local couponActionBtn: TextButton? = nil
local presetButtons: { { amount: number, btn: TextButton } } = {}

local onOpenedCb: (() -> ())? = nil
local onClosedCb: (() -> ())? = nil
local onBeforeOpenCb: (() -> ())? = nil
local onSwitchExchangeCb: (() -> ())? = nil

function DepositBankModal.onBeforeOpen(cb: () -> ())
	onBeforeOpenCb = cb
end

function DepositBankModal.onOpened(cb: () -> ())
	onOpenedCb = cb
end

function DepositBankModal.onClosed(cb: () -> ())
	onClosedCb = cb
end

function DepositBankModal.onSwitchExchange(cb: () -> ())
	onSwitchExchangeCb = cb
end

function DepositBankModal.isVisible(): boolean
	return isOpen and cardFrame ~= nil and cardFrame.Visible
end

function DepositBankModal.getActiveChannel(): DepositChannel
	return activeChannel
end

local function getCurrentDepositBalance(): number
	if typeof(localSync.depositBalance) == "number" then
		return math.max(0, math.floor(localSync.depositBalance))
	end
	local st = ClientState.getState() :: any
	if typeof(st.depositBalance) == "number" then
		return math.max(0, math.floor(st.depositBalance))
	end
	local attr = Players.LocalPlayer:GetAttribute("DepositBalance")
	if typeof(attr) == "number" then
		return math.max(0, math.floor(attr))
	end
	return 250000
end

local function getAvailableDepositableCash(): number
	if typeof(localSync.maxDepositable) == "number" and localSync.maxDepositable >= 0 then
		return math.floor(localSync.maxDepositable)
	end
	local st = ClientState.getState() :: any
	local cash = math.max(0, math.floor(tonumber(localSync.cash) or tonumber(st.cash) or 0))
	local kasSetor = math.max(0, math.floor(tonumber(localSync.kasSetor) or tonumber(st.kasSetor) or 0))
	return cash + kasSetor
end

local function getAtmRemainingSec(): number
	local localRem = math.max(0, math.ceil(atmCooldownEndAt - os.clock()))
	local syncRem = math.max(0, math.floor(tonumber(localSync.atmErrorRemainingSec) or 0))
	return math.max(localRem, syncRem)
end

local function getAdminFeeForChannel(channel: DepositChannel): number
	local cfg = PPOBConfig.Deposit
	if channel == "atm" then
		if MonetizationController.hasPass("tarif_premium") then
			return 0
		end
		return math.max(0, math.floor(tonumber(cfg.AtmAdminFee) or 6000))
	end
	return math.max(0, math.floor(tonumber(cfg.TellerAdminFee) or 0))
end

local function formatShortFee(fee: number): string
	if fee % 1000 == 0 then
		return string.format("Rp%drb", math.floor(fee / 1000))
	end
	return FormatUtil.formatRupiah(fee)
end

local function cleanBankMessage(raw: string): string
	if raw == "" then
		return ""
	end
	local s = string.gsub(raw, "—", "-")
	s = string.gsub(s, "–", "-")
	s = string.gsub(s, "%s%s+", " ")
	return (string.match(s, "^%s*(.-)%s*$") or s)
end

local function clampSelectedAmount()
	local avail = getAvailableDepositableCash()
	local cap = if avail >= 10000 then math.floor(avail / 1000) * 1000 else 10000
	selectedAmount = math.clamp(math.floor(selectedAmount / 1000) * 1000, 10000, math.max(10000, cap))
end

local function refreshUI()
	if not cardFrame then
		return
	end
	clampSelectedAmount()

	local availCash = getAvailableDepositableCash()
	local curDeposit = getCurrentDepositBalance()
	local atmErrRem = getAtmRemainingSec()
	local now = os.clock()
	local busyRem = math.max(0, queueEndAt - now)
	local isBusy = (activeStatusKind == "QUEUING" or activeStatusKind == "PROCESSING") and busyRem > 0.05

	if headerTitleLbl and headerSubLbl then
		local atmFee = getAdminFeeForChannel("atm")
		if activeChannel == "atm" then
			headerTitleLbl.Text = "ATM BANK KAMPUNG HARAPAN - SETOR TUNAI"
			if atmFee <= 0 then
				headerSubLbl.Text = "Buka terus. Admin ATM: GRATIS (Sertifikat Mitra Resmi)."
			else
				headerSubLbl.Text = string.format(
					"Buka terus. Admin bank %s per setor (dipotong dari nominal setor).",
					FormatUtil.formatRupiah(atmFee)
				)
			end
		else
			headerTitleLbl.Text = "MEJA TELLER BANK KAMPUNG HARAPAN"
			headerSubLbl.Text = "Gratis admin bank (Rp0). Mengikuti antrean nasabah di ruangan."
		end
	end

	if tabAtmBtn and tabTellerBtn then
		local atmFee = getAdminFeeForChannel("atm")
		local narrow = cardFrame.Size.X.Offset < 480
		if atmFee <= 0 then
			tabAtmBtn.Text = if narrow then "Mesin ATM\n(Gratis)" else "Mesin ATM (Gratis)"
		else
			local feeShort = formatShortFee(atmFee)
			tabAtmBtn.Text = if narrow then string.format("Mesin ATM\n(%s)", feeShort) else string.format("Mesin ATM (Admin %s)", feeShort)
		end
		tabAtmBtn.BackgroundColor3 = if activeChannel == "atm" then C.Primary else C.SurfaceSubtle
		tabAtmBtn.TextColor3 = if activeChannel == "atm" then C.TextInverse else C.TextMain
		tabTellerBtn.BackgroundColor3 = if activeChannel == "teller" then C.Primary else C.SurfaceSubtle
		tabTellerBtn.TextColor3 = if activeChannel == "teller" then C.TextInverse else C.TextMain
	end

	if cashValLbl then
		cashValLbl.Text = FormatUtil.formatRupiah(availCash)
	end
	if depositValLbl then
		depositValLbl.Text = FormatUtil.formatRupiah(curDeposit)
	end
	if amountValLbl then
		amountValLbl.Text = FormatUtil.formatRupiah(selectedAmount)
	end

	for _, rec in ipairs(presetButtons) do
		local active = (rec.amount == selectedAmount)
		rec.btn.BackgroundColor3 = if active then C.Gold else C.SurfaceWhite
		rec.btn.TextColor3 = C.TextMain
	end

	local cleanMsg = cleanBankMessage(statusMessage)
	if statusBox and statusTitleLbl and statusDescLbl and progressTrack and progressFill then
		if activeChannel == "atm" and (activeStatusKind == "ATM_ERROR" or atmErrRem > 0) then
			statusBox.BackgroundColor3 = C.DangerSoft
			statusTitleLbl.TextColor3 = C.Danger
			statusTitleLbl.Text = string.format("MESIN ATM SEDANG GANGGUAN (%s)", lastErrorCode)
			statusDescLbl.TextColor3 = C.TextMain
			statusDescLbl.Text = "Sambungan mesin terputus atau kotak uang penuh. Uang tunaimu belum masuk mesin, silakan setor lewat Meja Teller di dalam."
			progressTrack.Visible = false
		elseif isBusy then
			statusBox.BackgroundColor3 = C.GoldSoft
			statusTitleLbl.TextColor3 = C.GoldText
			if activeChannel == "teller" and queueAheadCount > 0 then
				local secPerAhead = math.max(1, (PPOBConfig.Deposit and PPOBConfig.Deposit.TellerSecPerAhead) or 3.5)
				local remAhead = math.clamp(math.ceil(busyRem / secPerAhead), 1, queueAheadCount)
				local remSec = math.max(1, math.ceil(busyRem))
				statusTitleLbl.Text = string.format("Antrean Teller: %d nasabah lagi (~%d dtk)", remAhead, remSec)
				statusDescLbl.Text = "Setor di Meja Teller gratis admin Rp0 & bebas gangguan ATM. Tunggu sebentar sampai dipanggil."
			else
				statusTitleLbl.Text = "Sedang Menghitung Uang Setoran..."
				statusDescLbl.Text = if cleanMsg ~= ""
					then cleanMsg
					else "Petugas sedang mencocokkan uang tunai dan menambah saldo deposit loketmu."
			end
			statusDescLbl.TextColor3 = C.TextMain
			progressTrack.Visible = true
			local frac = if queueTotalSec > 0.1 then math.clamp(1 - (busyRem / queueTotalSec), 0.05, 1) else 0.5
			progressFill.Size = UDim2.new(frac, 0, 1, 0)
		elseif activeStatusKind == "SUCCESS" then
			statusBox.BackgroundColor3 = C.PrimarySoft
			statusTitleLbl.TextColor3 = C.PrimaryDark
			statusTitleLbl.Text = "SETORAN TUNAI DITERIMA"
			statusDescLbl.TextColor3 = C.TextMain
			statusDescLbl.Text = if cleanMsg ~= ""
				then cleanMsg
				else ("Saldo deposit loketmu sekarang " .. FormatUtil.formatRupiah(curDeposit) .. ".")
			progressTrack.Visible = false
		elseif activeStatusKind == "REJECTED" then
			statusBox.BackgroundColor3 = C.DangerSoft
			statusTitleLbl.TextColor3 = C.Danger
			statusTitleLbl.Text = "Setoran Belum Bisa Diproses"
			statusDescLbl.TextColor3 = C.TextMain
			statusDescLbl.Text = if cleanMsg ~= ""
				then cleanMsg
				else "Dekati Mesin ATM atau Meja Teller Bank Kampung Harapan terlebih dahulu."
			progressTrack.Visible = false
		else
			local fee = getAdminFeeForChannel(activeChannel)
			local netAdd = math.max(0, selectedAmount - fee)
			local afterBal = curDeposit + netAdd
			statusBox.BackgroundColor3 = C.SurfaceWhite
			statusTitleLbl.TextColor3 = C.PrimaryDark
			statusTitleLbl.Text = if activeChannel == "atm"
				then "MESIN ATM SIAP MENERIMA SETORAN"
				else "PETUGAS TELLER SIAP MELAYANI"
			statusDescLbl.TextColor3 = C.TextMain
			if availCash < 10000 then
				statusDescLbl.Text = "Uang tunai di tangan belum cukup untuk setor (minimal Rp10.000)."
			elseif activeChannel == "atm" then
				if fee <= 0 then
					statusDescLbl.Text = string.format(
						"Cepat (~2 dtk), rawan gangguan E-91. Setor %s, admin bank Rp0 (Sertifikat Mitra Resmi), deposit bertambah %s (saldo %s -> %s).",
						FormatUtil.formatRupiah(selectedAmount),
						FormatUtil.formatRupiah(netAdd),
						FormatUtil.formatRupiah(curDeposit),
						FormatUtil.formatRupiah(afterBal)
					)
				else
					statusDescLbl.Text = string.format(
						"Cepat (~2 dtk), rawan gangguan E-91. Setor %s, admin bank %s, deposit bertambah %s (saldo %s -> %s).",
						FormatUtil.formatRupiah(selectedAmount),
						FormatUtil.formatRupiah(fee),
						FormatUtil.formatRupiah(netAdd),
						FormatUtil.formatRupiah(curDeposit),
						FormatUtil.formatRupiah(afterBal)
					)
				end
			else
				statusDescLbl.Text = string.format(
					"Gratis admin Rp0 & bebas gangguan ATM, perlu antre 2-4 nasabah (~7-14 dtk; bisa potong pakai Kupon). Setor %s, deposit bertambah penuh %s (saldo %s -> %s).",
					FormatUtil.formatRupiah(selectedAmount),
					FormatUtil.formatRupiah(netAdd),
					FormatUtil.formatRupiah(curDeposit),
					FormatUtil.formatRupiah(afterBal)
				)
			end
			progressTrack.Visible = false
		end
	end

	if couponActionBtn then
		local coupons = MonetizationController.getBankSkipCoupons()
		local showCoupon = coupons > 0 and (not isBusy) and availCash >= 10000
		couponActionBtn.Visible = showCoupon
		couponActionBtn.Active = showCoupon
		if showCoupon then
			if activeChannel == "atm" and (activeStatusKind == "ATM_ERROR" or atmErrRem > 0) then
				couponActionBtn.Text = string.format("Lewati Gangguan ATM pakai Kupon (Sisa %d)", coupons)
			else
				couponActionBtn.Text = string.format("Pakai Kupon Cepat (Sisa %d) - Tanpa Antre", coupons)
			end
		end
	end

	if primaryActionBtn then
		if activeChannel == "atm" and (activeStatusKind == "ATM_ERROR" or atmErrRem > 0) then
			primaryActionBtn.Active = true
			primaryActionBtn.BackgroundColor3 = C.Gold
			primaryActionBtn.TextColor3 = C.TextMain
			primaryActionBtn.Text = "Pindah ke Meja Teller"
		elseif isBusy then
			primaryActionBtn.Active = false
			primaryActionBtn.BackgroundColor3 = C.SurfaceSubtle
			primaryActionBtn.TextColor3 = C.TextMuted
			primaryActionBtn.Text = "Mohon Menunggu Giliran..."
		elseif availCash < 10000 then
			primaryActionBtn.Active = false
			primaryActionBtn.BackgroundColor3 = C.SurfaceSubtle
			primaryActionBtn.TextColor3 = C.TextMuted
			primaryActionBtn.Text = "Setoran Minimal Rp10.000"
		else
			primaryActionBtn.Active = true
			primaryActionBtn.BackgroundColor3 = C.Primary
			primaryActionBtn.TextColor3 = C.TextInverse
			primaryActionBtn.Text = string.format(
				"SETOR %s LEWAT %s",
				FormatUtil.formatRupiah(selectedAmount),
				if activeChannel == "atm" then "ATM" else "TELLER"
			)
		end
	end
end

local function submitDepositRequest(useCoupon: boolean?)
	if not useCoupon and activeChannel == "atm" and (activeStatusKind == "ATM_ERROR" or getAtmRemainingSec() > 0) then
		AudioController.play("sfx_ui_click")
		activeChannel = "teller"
		activeStatusKind = "IDLE"
		statusMessage = ""
		refreshUI()
		return
	end

	local avail = getAvailableDepositableCash()
	if avail < 10000 then
		AudioController.play("sfx_pc_lag")
		return
	end
	clampSelectedAmount()
	AudioController.play("sfx_ui_click")

	local payload = {
		channel = activeChannel,
		amount = selectedAmount,
		source = "auto",
		useCoupon = if useCoupon == true then true else nil,
	}
	if depositRemote then
		depositRemote:FireServer(payload)
	else
		ClientState.fireServer(RemotesContract.ClientToServer.RequestDepositAction, payload)
	end
end

function DepositBankModal.open(channel: DepositChannel?)
	if not cardFrame then
		return
	end
	if onBeforeOpenCb then
		onBeforeOpenCb()
	end
	HUDController.closeConflictingModals("deposit")
	if channel == "atm" or channel == "teller" then
		activeChannel = channel
	end
	if activeStatusKind ~= "QUEUING" and activeStatusKind ~= "PROCESSING" then
		activeStatusKind = if activeChannel == "atm" and getAtmRemainingSec() > 0 then "ATM_ERROR" else "IDLE"
		statusMessage = ""
	end
	isOpen = true
	HUDController.setDepositModalOpen(true)
	refreshUI()
	Theme.present(cardFrame)
	if onOpenedCb then
		onOpenedCb()
	end
end

function DepositBankModal.close()
	if not cardFrame then
		return
	end
	local wasOpen = isOpen
	isOpen = false
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(cardFrame) then
		GuiService.SelectedObject = nil
	end
	Theme.dismiss(cardFrame)
	if wasOpen then
		HUDController.setDepositModalOpen(false)
		if onClosedCb then
			onClosedCb()
		end
	end
end

function DepositBankModal.init(parentGui: ScreenGui)
	if initialized then
		return
	end
	initialized = true

	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	local card = Instance.new("Frame")
	card.Name = "DepositBankModal"
	card.Size = UDim2.fromOffset(760, 448)
	card.Position = UDim2.fromScale(0.5, 0.53)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = C.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.SelectionGroup = true
	card.Visible = false
	card.ZIndex = 23
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, C.PrimaryDark, 2)
	Theme.attachModalScale(card, { baseWidth = 760, baseHeight = 448, posScaleY = 0.53 })
	cardFrame = card

	local header = Instance.new("Frame")
	header.Name = "DepositHeader"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = C.PCHeader
	header.BorderSizePixel = 0
	header.Parent = card
	Theme.addCorner(header, 14)

	local headerFlat = Instance.new("Frame")
	headerFlat.Size = UDim2.new(1, 0, 0, 14)
	headerFlat.Position = UDim2.new(0, 0, 1, -14)
	headerFlat.BackgroundColor3 = C.PCHeader
	headerFlat.BorderSizePixel = 0
	headerFlat.Parent = header

	local stripe = Instance.new("Frame")
	stripe.Size = UDim2.new(1, 0, 0, 3)
	stripe.Position = UDim2.new(0, 0, 1, -3)
	stripe.BackgroundColor3 = C.Gold
	stripe.BorderSizePixel = 0
	stripe.Parent = header

	local hTitle = Instance.new("TextLabel")
	hTitle.Name = "HeaderTitle"
	hTitle.Size = UDim2.new(1, -72, 0, 24)
	hTitle.Position = UDim2.fromOffset(16, 6)
	hTitle.BackgroundTransparency = 1
	hTitle.AutoLocalize = false
	hTitle.Font = F.Heading
	hTitle.TextSize = 16
	hTitle.TextColor3 = C.TextInverse
	hTitle.TextTruncate = Enum.TextTruncate.AtEnd
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Text = "BANK KAMPUNG HARAPAN - SETOR SALDO LOKET"
	hTitle.Parent = header
	headerTitleLbl = hTitle

	local hSub = Instance.new("TextLabel")
	hSub.Name = "HeaderSubtitle"
	hSub.Size = UDim2.new(1, -72, 0, 19)
	hSub.Position = UDim2.fromOffset(16, 30)
	hSub.BackgroundTransparency = 1
	hSub.AutoLocalize = false
	hSub.Font = F.Body
	hSub.TextSize = 13
	hSub.TextColor3 = Color3.fromRGB(224, 246, 236)
	hSub.TextTruncate = Enum.TextTruncate.AtEnd
	hSub.TextXAlignment = Enum.TextXAlignment.Left
	hSub.Text = "Tambah saldo deposit loket supaya pembayaran tagihan warga tetap jalan."
	hSub.Parent = header
	headerSubLbl = hSub

	local closeBtn = Theme.createButton({
		Name = "CloseDepositModalBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -8, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = C.Danger,
		TextColor = C.TextInverse,
		TextSize = 16,
		Radius = 10,
		Parent = header,
	})
	closeBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		DepositBankModal.close()
	end)

	local body = Instance.new("Frame")
	body.Name = "DepositBody"
	body.Size = UDim2.new(1, -28, 1, -68)
	body.Position = UDim2.new(0, 14, 0, 62)
	body.BackgroundTransparency = 1
	body.Parent = card
	Theme.scrollBody(body, 380)

	local bodyScroller = card:FindFirstChild("Isi")
	if bodyScroller and bodyScroller:IsA("ScrollingFrame") then
		bodyScroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
		bodyScroller.CanvasSize = UDim2.fromOffset(0, 0)
		Theme.addPadding(bodyScroller, 0, 6, 0, 0)
	end
	body.Size = UDim2.new(1, -12, 0, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.FillDirection = Enum.FillDirection.Vertical
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Padding = UDim.new(0, 8)
	bodyLayout.Parent = body

	-- Baris Tab Jalur: Mesin ATM | Meja Teller | Tukar Pecahan (semua tinggi 44 px)
	local tabRow = Instance.new("Frame")
	tabRow.Name = "ChannelTabRow"
	tabRow.Size = UDim2.new(1, 0, 0, 44)
	tabRow.BackgroundTransparency = 1
	tabRow.LayoutOrder = 1
	tabRow.Parent = body

	local atmBtn = Theme.createButton({
		Name = "TabDepositATM",
		Text = "Mesin ATM (Admin Rp6rb)",
		Size = UDim2.new(0.35, -4, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BgColor = C.SurfaceSubtle,
		TextColor = C.TextMain,
		TextSize = 14,
		Radius = 9,
		Parent = tabRow,
	})
	atmBtn.TextWrapped = true
	Theme.addPadding(atmBtn, 2, 2, 4, 4)
	Theme.addStroke(atmBtn, C.BorderStrong, 1.2)
	tabAtmBtn = atmBtn

	local tellerBtn = Theme.createButton({
		Name = "TabDepositTeller",
		Text = "Meja Teller (Gratis)",
		Size = UDim2.new(0.37, -4, 1, 0),
		Position = UDim2.new(0.35, 2, 0, 0),
		BgColor = C.Primary,
		TextColor = C.TextInverse,
		TextSize = 14,
		Radius = 9,
		Parent = tabRow,
	})
	tellerBtn.TextWrapped = true
	Theme.addPadding(tellerBtn, 2, 2, 4, 4)
	Theme.addStroke(tellerBtn, C.BorderStrong, 1.2)
	tabTellerBtn = tellerBtn

	local switchExBtn = Theme.createButton({
		Name = "SwitchToExchangeBtn",
		Text = "Tukar Pecahan",
		Size = UDim2.new(0.28, -4, 1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = C.GoldSoft,
		TextColor = C.TextMain,
		TextSize = 14,
		Radius = 9,
		Parent = tabRow,
	})
	switchExBtn.TextWrapped = true
	Theme.addPadding(switchExBtn, 2, 2, 4, 4)
	Theme.addStroke(switchExBtn, C.GoldPressed, 1.2)

	atmBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		activeChannel = "atm"
		if activeStatusKind ~= "QUEUING" and activeStatusKind ~= "PROCESSING" then
			activeStatusKind = if getAtmRemainingSec() > 0 then "ATM_ERROR" else "IDLE"
		end
		refreshUI()
	end)
	tellerBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		activeChannel = "teller"
		if activeStatusKind == "ATM_ERROR" then
			activeStatusKind = "IDLE"
		end
		refreshUI()
	end)
	switchExBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		DepositBankModal.close()
		if onSwitchExchangeCb then
			onSwitchExchangeCb()
		end
	end)

	-- Ringkasan Kas vs Saldo Deposit
	local balRow = Instance.new("Frame")
	balRow.Name = "BalanceCompareRow"
	balRow.Size = UDim2.new(1, 0, 0, 62)
	balRow.BackgroundTransparency = 1
	balRow.LayoutOrder = 2
	balRow.Parent = body

	local function buildBalBox(name: string, xScale: number, anchorX: number, caption: string, accent: Color3): TextLabel
		local box = Instance.new("Frame")
		box.Name = name
		box.Size = UDim2.new(0.49, 0, 1, 0)
		box.Position = UDim2.new(xScale, 0, 0, 0)
		box.AnchorPoint = Vector2.new(anchorX, 0)
		box.BackgroundColor3 = C.SurfaceWhite
		box.BorderSizePixel = 0
		box.Parent = balRow
		Theme.addCorner(box, 10)
		Theme.addStroke(box, accent, 1.5)

		local cap = Instance.new("TextLabel")
		cap.Name = "BalanceCaption"
		cap.Size = UDim2.new(1, -16, 0, 18)
		cap.Position = UDim2.fromOffset(8, 6)
		cap.BackgroundTransparency = 1
		cap.AutoLocalize = false
		cap.Font = F.Heading
		cap.TextSize = 12
		cap.TextColor3 = C.TextMuted
		cap.TextTruncate = Enum.TextTruncate.AtEnd
		cap.TextXAlignment = Enum.TextXAlignment.Left
		cap.Text = caption
		cap.Parent = box

		local val = Instance.new("TextLabel")
		val.Name = "BalanceValue"
		val.Size = UDim2.new(1, -16, 0, 28)
		val.Position = UDim2.fromOffset(8, 26)
		val.BackgroundTransparency = 1
		val.AutoLocalize = false
		val.Font = F.Heading
		val.TextSize = 18
		val.TextColor3 = accent
		val.TextTruncate = Enum.TextTruncate.AtEnd
		val.TextXAlignment = Enum.TextXAlignment.Left
		val.Text = "Rp0"
		val.Parent = box
		return val
	end

	cashValLbl = buildBalBox("KasTersediaCard", 0, 0, "UANG TUNAI SIAP SETOR", C.TextMain)
	depositValLbl = buildBalBox("SaldoDepositCard", 1, 1, "SALDO DEPOSIT NUSABAYAR", C.PrimaryDark)

	-- Pemilih Nominal Setor (semua tombol >= 44x44 px)
	local amtSection = Instance.new("Frame")
	amtSection.Name = "NominalSection"
	amtSection.Size = UDim2.new(1, 0, 0, 0)
	amtSection.AutomaticSize = Enum.AutomaticSize.Y
	amtSection.BackgroundColor3 = C.SurfaceWhite
	amtSection.BorderSizePixel = 0
	amtSection.LayoutOrder = 3
	amtSection.Parent = body
	Theme.addCorner(amtSection, 10)
	Theme.addStroke(amtSection, C.Border, 1.2)
	Theme.addPadding(amtSection, 6, 6, 8, 8)

	local amtLayout = Instance.new("UIListLayout")
	amtLayout.FillDirection = Enum.FillDirection.Vertical
	amtLayout.SortOrder = Enum.SortOrder.LayoutOrder
	amtLayout.Padding = UDim.new(0, 6)
	amtLayout.Parent = amtSection

	local stepperRow = Instance.new("Frame")
	stepperRow.Name = "StepperRow"
	stepperRow.Size = UDim2.new(1, 0, 0, 44)
	stepperRow.BackgroundTransparency = 1
	stepperRow.LayoutOrder = 1
	stepperRow.Parent = amtSection

	local minusBtn = Theme.createButton({
		Name = "DepositMinusBtn",
		Text = "−Rp10rb",
		Size = UDim2.fromOffset(88, 44),
		Position = UDim2.fromOffset(0, 0),
		BgColor = C.SurfaceSubtle,
		TextColor = C.TextMain,
		TextSize = 14,
		Radius = 8,
		Parent = stepperRow,
	})
	local amtDisplay = Instance.new("TextLabel")
	amtDisplay.Name = "SelectedDepositAmount"
	amtDisplay.Size = UDim2.new(1, -188, 0, 44)
	amtDisplay.Position = UDim2.fromOffset(94, 0)
	amtDisplay.BackgroundTransparency = 1
	amtDisplay.AutoLocalize = false
	amtDisplay.Font = F.Heading
	amtDisplay.TextSize = 18
	amtDisplay.TextColor3 = C.PrimaryDark
	amtDisplay.TextTruncate = Enum.TextTruncate.AtEnd
	amtDisplay.Text = "Rp50.000"
	amtDisplay.Parent = stepperRow
	amountValLbl = amtDisplay

	local plusBtn = Theme.createButton({
		Name = "DepositPlusBtn",
		Text = "+Rp10rb",
		Size = UDim2.fromOffset(88, 44),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = C.PrimarySoft,
		TextColor = C.PrimaryDark,
		TextSize = 14,
		Radius = 8,
		Parent = stepperRow,
	})

	minusBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		selectedAmount = math.max(10000, selectedAmount - 10000)
		refreshUI()
	end)
	plusBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		selectedAmount += 10000
		refreshUI()
	end)

	local presetRow = Instance.new("Frame")
	presetRow.Name = "PresetDepositRow"
	presetRow.Size = UDim2.new(1, 0, 0, 0)
	presetRow.AutomaticSize = Enum.AutomaticSize.Y
	presetRow.BackgroundTransparency = 1
	presetRow.LayoutOrder = 2
	presetRow.Parent = amtSection
	local presetGrid = Instance.new("UIGridLayout")
	presetGrid.FillDirection = Enum.FillDirection.Horizontal
	presetGrid.HorizontalAlignment = Enum.HorizontalAlignment.Left
	presetGrid.VerticalAlignment = Enum.VerticalAlignment.Top
	presetGrid.CellPadding = UDim2.fromOffset(6, 6)
	presetGrid.CellSize = UDim2.new(0.2, -5, 0, 44)
	presetGrid.FillDirectionMaxCells = 5
	presetGrid.SortOrder = Enum.SortOrder.LayoutOrder
	presetGrid.Parent = presetRow

	local presets = {
		{ label = "Rp25rb", val = 25000 },
		{ label = "Rp50rb", val = 50000 },
		{ label = "Rp100rb", val = 100000 },
		{ label = "Rp250rb", val = 250000 },
		{ label = "Separuh Kas", val = -1 },
	}
	for idx, pr in ipairs(presets) do
		local pBtn = Theme.createButton({
			Name = "PresetDep_" .. tostring(idx),
			Text = pr.label,
			Size = UDim2.new(0.2, -5, 0, 44),
			BgColor = C.SurfaceWhite,
			TextColor = C.TextMain,
			TextSize = 14,
			Radius = 8,
			Parent = presetRow,
		})
		pBtn.LayoutOrder = idx
		pBtn.TextWrapped = true
		Theme.addPadding(pBtn, 2, 2, 4, 4)
		Theme.addStroke(pBtn, C.BorderStrong, 1.1)
		if pr.val > 0 then
			table.insert(presetButtons, { amount = pr.val, btn = pBtn })
		end
		pBtn.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			if pr.val < 0 then
				local half = math.floor((getAvailableDepositableCash() * 0.5) / 1000) * 1000
				selectedAmount = math.max(10000, half)
			else
				selectedAmount = pr.val
			end
			refreshUI()
		end)
	end

	-- Panel Status ATM E-91 / Antrean Teller (auto-sized agar breakdown multi-baris tidak pernah terpotong)
	local stCard = Instance.new("Frame")
	stCard.Name = "DepositStatusCard"
	stCard.Size = UDim2.new(1, 0, 0, 0)
	stCard.AutomaticSize = Enum.AutomaticSize.Y
	stCard.BackgroundColor3 = C.SurfaceWhite
	stCard.BorderSizePixel = 0
	stCard.LayoutOrder = 4
	stCard.Parent = body
	Theme.addCorner(stCard, 10)
	Theme.addStroke(stCard, C.BorderStrong, 1.3)
	Theme.addPadding(stCard, 8, 8, 10, 10)
	statusBox = stCard

	local stLayout = Instance.new("UIListLayout")
	stLayout.FillDirection = Enum.FillDirection.Vertical
	stLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stLayout.Padding = UDim.new(0, 4)
	stLayout.Parent = stCard

	local stTitle = Instance.new("TextLabel")
	stTitle.Name = "StatusTitle"
	stTitle.Size = UDim2.new(1, 0, 0, 0)
	stTitle.AutomaticSize = Enum.AutomaticSize.Y
	stTitle.BackgroundTransparency = 1
	stTitle.AutoLocalize = false
	stTitle.Font = F.Heading
	stTitle.TextSize = 14
	stTitle.TextColor3 = C.PrimaryDark
	stTitle.TextWrapped = true
	stTitle.TextXAlignment = Enum.TextXAlignment.Left
	stTitle.Text = "Siap Setor Tunai"
	stTitle.LayoutOrder = 1
	stTitle.Parent = stCard
	statusTitleLbl = stTitle

	local stDesc = Instance.new("TextLabel")
	stDesc.Name = "StatusDesc"
	stDesc.Size = UDim2.new(1, 0, 0, 0)
	stDesc.AutomaticSize = Enum.AutomaticSize.Y
	stDesc.BackgroundTransparency = 1
	stDesc.AutoLocalize = false
	stDesc.Font = F.SemiBold
	stDesc.TextSize = 14
	stDesc.TextColor3 = C.TextMuted
	stDesc.TextWrapped = true
	stDesc.TextXAlignment = Enum.TextXAlignment.Left
	stDesc.TextYAlignment = Enum.TextYAlignment.Top
	stDesc.Text = ""
	stDesc.LayoutOrder = 2
	stDesc.Parent = stCard
	statusDescLbl = stDesc

	local pTrack = Instance.new("Frame")
	pTrack.Name = "QueueTrack"
	pTrack.Size = UDim2.new(1, 0, 0, 8)
	pTrack.BackgroundColor3 = C.SurfaceSubtle
	pTrack.BorderSizePixel = 0
	pTrack.Visible = false
	pTrack.LayoutOrder = 3
	pTrack.Parent = stCard
	Theme.addCorner(pTrack, 4)
	progressTrack = pTrack

	local pFill = Instance.new("Frame")
	pFill.Name = "QueueFill"
	pFill.Size = UDim2.new(0.2, 0, 1, 0)
	pFill.BackgroundColor3 = C.Primary
	pFill.BorderSizePixel = 0
	pFill.Parent = pTrack
	Theme.addCorner(pFill, 4)
	progressFill = pFill

	-- Tombol opsional Kupon Jalur Cepat Bank (hanya muncul bila pemain punya kupon)
	local couponBtn = Theme.createButton({
		Name = "UseBankCouponBtn",
		Text = "Pakai Kupon Cepat",
		Size = UDim2.new(1, 0, 0, 44),
		BgColor = C.Gold,
		TextColor = C.TextMain,
		Font = F.Heading,
		TextSize = 14,
		Radius = 10,
		LayoutOrder = 5,
		Parent = body,
	})
	couponBtn.Visible = false
	couponBtn.TextWrapped = true
	Theme.addPadding(couponBtn, 2, 2, 8, 8)
	Theme.addStroke(couponBtn, C.GoldPressed, 1.3)
	couponBtn.Activated:Connect(function()
		submitDepositRequest(true)
	end)
	couponActionBtn = couponBtn

	-- Baris Aksi Bawah (tinggi 46 px >= 44 px)
	local actionRow = Instance.new("Frame")
	actionRow.Name = "DepositActionRow"
	actionRow.Size = UDim2.new(1, 0, 0, 46)
	actionRow.BackgroundTransparency = 1
	actionRow.LayoutOrder = 6
	actionRow.Parent = body

	local cancelBtn = Theme.createButton({
		Name = "CancelDepositBtn",
		Text = "Tutup",
		Size = UDim2.new(0.25, -4, 1, 0),
		BgColor = C.SurfaceSubtle,
		TextColor = C.TextMain,
		TextSize = 15,
		Radius = 10,
		Parent = actionRow,
	})
	Theme.addStroke(cancelBtn, C.BorderStrong, 1.2)
	cancelBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		DepositBankModal.close()
	end)

	local submitBtn = Theme.createButton({
		Name = "ConfirmDepositBtn",
		Text = "SETOR TUNAI SEKARANG",
		Size = UDim2.new(0.75, -4, 1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = C.Primary,
		TextColor = C.TextInverse,
		TextSize = 15,
		Radius = 10,
		Parent = actionRow,
	})
	submitBtn.TextWrapped = true
	Theme.addPadding(submitBtn, 2, 2, 6, 6)
	submitBtn.Activated:Connect(function()
		submitDepositRequest(false)
	end)
	primaryActionBtn = submitBtn

	local function applyDepositResponsiveLayout()
		local narrow = card.Size.X.Offset < 480
		local atmFee = getAdminFeeForChannel("atm")
		local feeShort = formatShortFee(atmFee)
		if narrow then
			atmBtn.Text = if atmFee <= 0 then "Mesin ATM\n(Gratis)" else string.format("Mesin ATM\n(%s)", feeShort)
			tellerBtn.Text = "Meja Teller\n(Gratis)"
			switchExBtn.Text = "Tukar\nPecahan"
			atmBtn.TextSize = 13
			tellerBtn.TextSize = 13
			switchExBtn.TextSize = 13
			minusBtn.Size = UDim2.fromOffset(78, 44)
			plusBtn.Size = UDim2.fromOffset(78, 44)
			amtDisplay.Position = UDim2.fromOffset(82, 0)
			amtDisplay.Size = UDim2.new(1, -164, 0, 44)
			amtDisplay.TextSize = 16
			presetGrid.FillDirectionMaxCells = 3
			presetGrid.CellSize = UDim2.new(1 / 3, -4, 0, 44)
			submitBtn.TextSize = 14
			if cashValLbl then
				cashValLbl.TextSize = 16
			end
			if depositValLbl then
				depositValLbl.TextSize = 16
			end
		else
			atmBtn.Text = if atmFee <= 0 then "Mesin ATM (Gratis)" else string.format("Mesin ATM (Admin %s)", feeShort)
			tellerBtn.Text = "Meja Teller (Gratis)"
			switchExBtn.Text = "Tukar Pecahan"
			atmBtn.TextSize = 14
			tellerBtn.TextSize = 14
			switchExBtn.TextSize = 14
			minusBtn.Size = UDim2.fromOffset(88, 44)
			plusBtn.Size = UDim2.fromOffset(88, 44)
			amtDisplay.Position = UDim2.fromOffset(94, 0)
			amtDisplay.Size = UDim2.new(1, -188, 0, 44)
			amtDisplay.TextSize = 18
			presetGrid.FillDirectionMaxCells = 5
			presetGrid.CellSize = UDim2.new(0.2, -5, 0, 44)
			submitBtn.TextSize = 15
			if cashValLbl then
				cashValLbl.TextSize = 18
			end
			if depositValLbl then
				depositValLbl.TextSize = 18
			end
		end
		for _, rec in ipairs(presetButtons) do
			rec.btn.TextSize = if narrow then 13 else 14
		end
		local sepBtn = presetRow:FindFirstChild("PresetDep_5")
		if sepBtn and sepBtn:IsA("TextButton") then
			sepBtn.TextSize = if narrow then 13 else 14
		end
	end
	applyDepositResponsiveLayout()
	card:GetPropertyChangedSignal("Size"):Connect(applyDepositResponsiveLayout)

	-- Sambungkan Remote DepositEvent & PPOBStateSync
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 15)
		if not folder then
			return
		end
		local req = folder:FindFirstChild(RemotesContract.ClientToServer.RequestDepositAction)
		if req and req:IsA("RemoteEvent") then
			depositRemote = req
		end
		local syncRemote = folder:FindFirstChild(RemotesContract.ServerToClient.PPOBStateSync)
		if syncRemote and syncRemote:IsA("RemoteEvent") then
			syncRemote.OnClientEvent:Connect(function(payload: any)
				if typeof(payload) ~= "table" then
					return
				end
				if typeof(payload.depositBalance) == "number" then
					localSync.depositBalance = payload.depositBalance
				end
				if typeof(payload.kasSetor) == "number" then
					localSync.kasSetor = payload.kasSetor
				end
				if typeof(payload.cash) == "number" then
					localSync.cash = payload.cash
				end
				if typeof(payload.maxDepositable) == "number" then
					localSync.maxDepositable = payload.maxDepositable
				end
				if typeof(payload.atmErrorRemainingSec) == "number" then
					localSync.atmErrorRemainingSec = payload.atmErrorRemainingSec
					if payload.atmErrorRemainingSec > 0 then
						atmCooldownEndAt = math.max(atmCooldownEndAt, os.clock() + payload.atmErrorRemainingSec)
					end
				end
				if DepositBankModal.isVisible() then
					refreshUI()
				end
			end)
		end
		local evRemote = folder:FindFirstChild(RemotesContract.ServerToClient.DepositEvent)
		if evRemote and evRemote:IsA("RemoteEvent") then
			evRemote.OnClientEvent:Connect(function(ev: any)
				if typeof(ev) ~= "table" then
					return
				end
				local stStr = tostring(ev.status or "IDLE")
				if ev.channel == "atm" or ev.channel == "teller" then
					activeChannel = ev.channel
				end
				statusMessage = tostring(ev.message or "")
				if typeof(ev.errorCode) == "string" and ev.errorCode ~= "" then
					lastErrorCode = ev.errorCode
				end

				if stStr == "QUEUING" or stStr == "PROCESSING" then
					activeStatusKind = stStr :: any
					local dur = math.max(0.5, tonumber(ev.durationSec) or 2.0)
					queueTotalSec = dur
					queueEndAt = os.clock() + dur
					queueAheadCount = math.max(0, math.floor(tonumber(ev.queueAhead) or 0))
				elseif stStr == "ATM_ERROR" then
					activeStatusKind = "ATM_ERROR"
					queueEndAt = 0
					local cd = math.max(5, tonumber(ev.atmCooldownRemainingSec) or 45)
					atmCooldownEndAt = os.clock() + cd
					AudioController.play("sfx_pc_lag")
				elseif stStr == "SUCCESS" then
					activeStatusKind = "SUCCESS"
					queueEndAt = 0
					if typeof(ev.newDepositBalance) == "number" then
						localSync.depositBalance = ev.newDepositBalance
					end
					if typeof(ev.newKasSetor) == "number" then
						localSync.kasSetor = ev.newKasSetor
					end
					if typeof(ev.newCash) == "number" then
						localSync.cash = ev.newCash
						localSync.maxDepositable = (localSync.kasSetor or 0) + ev.newCash
					end
					AudioController.play("sfx_coin_reward")
				elseif stStr == "REJECTED" then
					activeStatusKind = "REJECTED"
					queueEndAt = 0
					AudioController.play("sfx_pc_lag")
				end

				if DepositBankModal.isVisible() then
					refreshUI()
				end
			end)
		end
	end)

	-- Listener cadangan idempoten untuk ATMDepositPrompt di ATM_BankKampung
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, triggerPlayer: Player)
		if triggerPlayer ~= Players.LocalPlayer then
			return
		end
		if prompt.Name == "ATMDepositPrompt" or string.find(prompt.Name, "ATMDeposit") ~= nil then
			local now = os.clock()
			if now - lastPromptOpenAt > 0.25 then
				lastPromptOpenAt = now
				DepositBankModal.open("atm")
			end
		elseif prompt.Name == "TellerDepositPrompt" then
			local now = os.clock()
			if now - lastPromptOpenAt > 0.25 then
				lastPromptOpenAt = now
				DepositBankModal.open("teller")
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input)
		if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonB and DepositBankModal.isVisible() then
			DepositBankModal.close()
		end
	end)

	ClientState.onStateChanged(function(st)
		local stAny = st :: any
		if typeof(stAny.depositBalance) == "number" then
			localSync.depositBalance = stAny.depositBalance
		end
		if typeof(stAny.kasSetor) == "number" then
			localSync.kasSetor = stAny.kasSetor
		end
		if typeof(stAny.cash) == "number" then
			localSync.cash = stAny.cash
		end
		if typeof(stAny.maxDepositable) == "number" then
			localSync.maxDepositable = stAny.maxDepositable
		elseif typeof(stAny.cash) == "number" then
			local ks = if typeof(stAny.kasSetor) == "number" then stAny.kasSetor else (localSync.kasSetor or 0)
			localSync.maxDepositable = stAny.cash + ks
		end
		if DepositBankModal.isVisible() then
			refreshUI()
		end
	end)

	MonetizationController.onStateChanged(function()
		if DepositBankModal.isVisible() then
			refreshUI()
		end
	end)

	-- Loop ringan 0.25 dtk untuk hitung mundur antrean Teller & cooldown ATM E-91 saat modal terbuka
	task.spawn(function()
		while card.Parent do
			task.wait(0.25)
			if DepositBankModal.isVisible() then
				if (queueEndAt > 0 and os.clock() <= queueEndAt + 0.3) or getAtmRemainingSec() > 0 then
					refreshUI()
				end
			end
		end
	end)
end

return DepositBankModal
