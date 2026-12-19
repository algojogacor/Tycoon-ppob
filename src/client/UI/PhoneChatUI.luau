--!strict
-- PhoneChatUI.luau
-- Antarmuka HP Operasional Loket & aplikasi chat fiktif `WargaChat` (Item 9).
-- 100% orisinal Kampung Harapan (0 merek/logo asli); memakai palet hijau kampung + krem kertas Theme.luau,
-- pure Frame (tanpa CanvasGroup/RichText), ramah HP Galaxy A16 (685x338): tombol >= 44x44, teks isi >= 14px.
-- Menyediakan:
--   1. Tombol HUD kanan `WargaChatBtn` (Y=110..154 compact tepat di bawah StoryTrackerBtn & di atas Jump Touch).
--   2. Pita catatan kecil read-only `PhoneOrderStickyNote` saat order SELECTED & pemain di meja PC (0 tombol auto-copy!).
--   3. Smartphone modal split-pane `WargaChatModal` (Daftar Chat kiri + Ruang Chat kanan + Foto Struk).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local PhoneOrderConfig = require(ReplicatedStorage.Shared.Config.PhoneOrderConfig)

local AudioController = require(script.Parent.Parent.AudioController)
local HUDController = require(script.Parent.HUDController)
local Theme = require(script.Parent.Theme)

local PhoneChatUI = {}

export type ClientPhoneOrder = {
	orderId: string,
	senderId: string,
	senderName: string,
	senderRole: string,
	senderInitials: string,
	avatarColor: { number },
	productId: string,
	productLabel: string,
	category: string,
	idpel: string,
	nominalPokok: number,
	transferBank: string?,
	transferBankCode: string?,
	transferCity: string?,
	transferNote: string?,
	requestText: string,
	replyText: string?,
	receiptRef: string?,
	baseAdmin: number?,
	loketAdmin: number?,
	totalCustomerPay: number?,
	status: string,
	remainingSec: number?,
}

export type PhoneClientState = {
	hasPhoneWA: boolean,
	eventClaimable: boolean,
	activeEventName: string,
	selectedOrderId: string,
	activeOrders: { ClientPhoneOrder },
	history: { ClientPhoneOrder },
	unreadCount: number,
}

export type PhoneUICallbacks = {
	onClaimEventPhone: (() -> ())?,
	onSelectOrder: ((string) -> ())?,
	onDismissOrder: ((string) -> ())?,
	onPrintReceipt: ((string) -> ())?,
	onSendReceiptPhoto: ((string) -> ())?,
}

local player = Players.LocalPlayer
local C = Theme.Colors
local F = Theme.Fonts

local PHONE_DARK = Color3.fromRGB(22, 36, 33)
local CHAT_HEADER = Color3.fromRGB(10, 106, 78)
local CHAT_BG = Color3.fromRGB(243, 239, 226)
local BUBBLE_IN = Color3.fromRGB(255, 253, 246)
local BUBBLE_OUT = Color3.fromRGB(220, 245, 229)

local mainGuiRef: ScreenGui? = nil
local hudRootRef: Frame? = nil
local callbacks: PhoneUICallbacks = {}

local latestState: PhoneClientState = {
	hasPhoneWA = false,
	eventClaimable = false,
	activeEventName = "",
	selectedOrderId = "",
	activeOrders = {},
	history = {},
	unreadCount = 0,
}

-- HUD trigger button
local hudBtn: TextButton? = nil
local hudAccent: Frame? = nil
local hudTitleLbl: TextLabel? = nil
local hudSubLbl: TextLabel? = nil
local hudBadgeFrame: Frame? = nil
local hudBadgeLbl: TextLabel? = nil

-- Sticky reference note at top-right while processing SELECTED phone order in CashierView (READ-ONLY, 0 copy button)
local stickyNote: Frame? = nil
local stickyTitleLbl: TextLabel? = nil
local stickyDetailLbl: TextLabel? = nil

-- Smartphone modal
local phoneBackdrop: TextButton? = nil
local phoneShell: Frame? = nil
local inboxScroll: ScrollingFrame? = nil
local threadHeaderName: TextLabel? = nil
local threadHeaderRole: TextLabel? = nil
local threadHeaderStatus: TextLabel? = nil
local threadHeaderAvatar: Frame? = nil
local threadHeaderInitials: TextLabel? = nil
local threadScroll: ScrollingFrame? = nil
local threadFooter: Frame? = nil
local flashOverlay: Frame? = nil

local phoneOpen = false
local registeredConversation = false
local viewingOrderId = ""

local function cleanChatText(raw: string): string
	local s = string.gsub(raw, "—", "-")
	s = string.gsub(s, "–", "-")
	return s
end

local function makeLabel(parent: Instance, name: string, font: Enum.Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Font = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.AutoLocalize = false
	l.RichText = false
	l.Text = ""
	l.Parent = parent
	return l
end

local function arrayToColor3(arr: { number }?): Color3
	if typeof(arr) == "table" and #arr >= 3 then
		return Color3.fromRGB(tonumber(arr[1]) or 42, tonumber(arr[2]) or 146, tonumber(arr[3]) or 106)
	end
	return C.Primary
end

local function findOrderInState(orderId: string): ClientPhoneOrder?
	for _, ord in ipairs(latestState.activeOrders) do
		if ord.orderId == orderId then
			return ord
		end
	end
	for _, ord in ipairs(latestState.history) do
		if ord.orderId == orderId then
			return ord
		end
	end
	return nil
end

local function statusPillMeta(status: string): (string, Color3, Color3)
	if status == "PENDING" then
		return "BARU", C.Gold, C.TextMain
	elseif status == "SELECTED" then
		return "DIPROSES", C.Primary, C.TextInverse
	elseif status == "PAID" then
		return "CETAK STRUK", Color3.fromRGB(28, 134, 178), C.TextInverse
	elseif status == "PRINTED" then
		return "SIAP FOTO!", C.Gold, C.TextMain
	elseif status == "COMPLETED" then
		return "LUNAS", C.PrimaryDark, C.TextInverse
	elseif status == "DISMISSED" then
		return "DITOLAK", C.SurfaceSubtle, C.TextMuted
	else
		return "LEWAT", C.SurfaceSubtle, C.TextMuted
	end
end

-- ============================================================================
-- 1. TOMBOL HUD KANAN (`WargaChatBtn`) & CATATAN KECIL MEJA KASIR
-- ============================================================================
local function layoutHudButton()
	if not hudBtn or not mainGuiRef or not hudTitleLbl or not hudSubLbl then
		return
	end
	local s = mainGuiRef.AbsoluteSize
	if s.X < 250 or s.Y < 140 then
		return
	end
	local compact = s.X < 970 or s.Y < 510
	local inCashier = player:GetAttribute("KasirTahap") ~= nil
	local pad = if inCashier then 6 elseif compact then 4 else 16
	local colW = if inCashier
		then (if not compact then 192 elseif s.X < 625 then 118 else 132)
		elseif not compact then 218
		elseif s.X < 625 then 116
		else 142
	local btnH = if inCashier then (if compact then 42 else 46) elseif compact then 44 else 48

	-- Cek apakah StoryTrackerBtn sedang tampil; bila tidak tampil, naik mengisi slot atas agar rapi
	local storyTracker = if hudRootRef then hudRootRef:FindFirstChild("StoryTrackerBtn") else nil
	local trackerUp = storyTracker ~= nil and storyTracker:IsA("GuiObject") and storyTracker.Visible

	local topY: number
	if inCashier then
		-- Ikuti batas bawah tumpukan tombol kanan Kasir (Keluar / Buku Catatan / Lihat Berkas) agar 0 tumpang tindih
		local stackBottomAttr = player:GetAttribute("KasirRightStackBottom")
		topY = if typeof(stackBottomAttr) == "number"
			then (math.floor(stackBottomAttr) + (if compact then 6 else 8))
			else (if compact then 134 else 164)
	elseif compact and s.X < 500 then
		-- Pada potret sempit (360x640), ObjectivePill penuh di Y=110..156;
		-- taruh WargaChatBtn di kanan baris Y=160..204 di atas SeasonalEventText (Y=208+).
		topY = 160
	elseif compact then
		topY = if trackerUp then 110 else 54
	else
		topY = if trackerUp then 172 else 100
	end

	hudBtn.Position = UDim2.new(1, -pad, 0, topY)
	hudBtn.Size = UDim2.fromOffset(colW, btnH)
	hudTitleLbl.Position = UDim2.fromOffset(if inCashier and compact then 10 else 12, if compact then 3 else 5)
	hudTitleLbl.Size = UDim2.new(1, if inCashier and compact then -42 else -44, 0, if compact then 18 else 20)
	hudTitleLbl.TextSize = if inCashier and compact then 13 elseif compact then 14 else 15

	hudSubLbl.Position = UDim2.fromOffset(if inCashier and compact then 10 else 12, if compact then 21 else 25)
	hudSubLbl.Size = UDim2.new(1, -16, 0, if compact then 18 else 19)
	hudSubLbl.TextSize = if compact then 12 else 13

	if stickyNote then
		local noteY = topY + btnH + 6
		stickyNote.Position = UDim2.new(1, -pad, 0, noteY)
		if inCashier then
			stickyNote.Size = UDim2.fromOffset(
				if compact then math.clamp(math.floor(s.X * 0.22), 124, 152) else 220,
				if compact then 54 else 68
			)
		else
			stickyNote.Size = UDim2.fromOffset(if compact then math.min(200, s.X - 24) else 248, if compact then 62 else 70)
		end
	end
end

local function buildHudControls(hudRoot: Frame)
	if hudBtn then
		return
	end
	local btn = Theme.createButton({
		Name = "WargaChatBtn",
		Text = "",
		Size = UDim2.fromOffset(218, 48),
		Position = UDim2.new(1, -16, 0, 172),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = CHAT_HEADER,
		TextColor = C.TextInverse,
		Radius = 10,
		Parent = hudRoot,
	})
	btn.ZIndex = 7
	btn.Visible = false
	Theme.addStroke(btn, C.TextMain, 1.8)
	hudBtn = btn

	local acc = Instance.new("Frame")
	acc.Name = "Accent"
	acc.Size = UDim2.new(0, 5, 1, -8)
	acc.Position = UDim2.fromOffset(4, 4)
	acc.BackgroundColor3 = C.Gold
	acc.BorderSizePixel = 0
	acc.Parent = btn
	Theme.addCorner(acc, 3)
	hudAccent = acc

	local title = makeLabel(btn, "Title", F.Heading, 15, C.TextInverse)
	title.Text = PhoneOrderConfig.APP_NAME
	hudTitleLbl = title

	local sub = makeLabel(btn, "Sub", F.SemiBold, 13, Color3.fromRGB(224, 248, 236))
	sub.Text = "Siap terima pesan"
	hudSubLbl = sub

	local badge = Instance.new("Frame")
	badge.Name = "UnreadBadge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, -6, 0, 5)
	badge.Size = UDim2.fromOffset(24, 20)
	badge.BackgroundColor3 = C.Gold
	badge.BorderSizePixel = 0
	badge.Visible = false
	badge.Parent = btn
	Theme.addCorner(badge, 10)
	hudBadgeFrame = badge

	local bLbl = makeLabel(badge, "Count", F.Heading, 12, C.TextMain)
	bLbl.Size = UDim2.fromScale(1, 1)
	bLbl.TextXAlignment = Enum.TextXAlignment.Center
	hudBadgeLbl = bLbl

	btn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		if not latestState.hasPhoneWA and latestState.eventClaimable then
			if callbacks.onClaimEventPhone then
				callbacks.onClaimEventPhone()
			end
		else
			PhoneChatUI.togglePhone()
		end
	end)

	-- Catatan baca-saja saat kasir memproses order WargaChat di meja PC/Printer (0 tombol salin!)
	local note = Instance.new("Frame")
	note.Name = "PhoneOrderStickyNote"
	note.AnchorPoint = Vector2.new(1, 0)
	note.BackgroundColor3 = C.ReceiptPaper
	note.BorderSizePixel = 0
	note.Visible = false
	note.ZIndex = 7
	note.Parent = hudRoot
	Theme.addCorner(note, 9)
	Theme.addStroke(note, CHAT_HEADER, 1.8)
	Theme.addPadding(note, 5, 5, 9, 9)
	stickyNote = note

	local nt = makeLabel(note, "NoteTitle", F.Heading, 13, CHAT_HEADER)
	nt.Size = UDim2.new(1, 0, 0, 17)
	stickyTitleLbl = nt

	local nd = makeLabel(note, "NoteDetail", F.SemiBold, 14, C.TextMain)
	nd.Position = UDim2.fromOffset(0, 18)
	nd.Size = UDim2.new(1, 0, 1, -18)
	nd.TextWrapped = true
	stickyDetailLbl = nd

	layoutHudButton()
end

function PhoneChatUI.refreshHudVisibility()
	if not hudBtn then
		return
	end
	layoutHudButton()
	local openingStep = tonumber(player:GetAttribute("OpeningStep")) or 0
	local inCinematic = player:GetAttribute("StoryCinematicActive") == true
	local inCashier = player:GetAttribute("KasirTahap") ~= nil
	local modalBlocking = HUDController.isAnyModalOpen() and not inCashier

	local shouldShow = (latestState.hasPhoneWA or latestState.eventClaimable)
		and openingStep == 0
		and not inCinematic
		and not phoneOpen
		and not modalBlocking

	hudBtn.Visible = shouldShow

	if stickyNote then
		local activeSel: ClientPhoneOrder? = nil
		if latestState.hasPhoneWA and latestState.selectedOrderId ~= "" then
			local found = findOrderInState(latestState.selectedOrderId)
			if found and (found.status == "SELECTED" or found.status == "PAID" or found.status == "PRINTED") then
				activeSel = found
			end
		end
		if shouldShow and inCashier and activeSel and stickyTitleLbl and stickyDetailLbl then
			stickyNote.Visible = true
			local statusTag = if activeSel.status == "PRINTED"
				then "SIAP FOTO STRUK"
				elseif activeSel.status == "PAID" then "CETAK STRUK"
				else "BELUM DIBAYAR"
			stickyTitleLbl.Text = string.format("WargaChat • %s (%s)", activeSel.senderName, statusTag)
			stickyDetailLbl.Text = string.format("%s • %s", activeSel.productLabel, activeSel.idpel)
		else
			stickyNote.Visible = false
		end
	end
end

local function updateHudButtonLabels()
	if not hudBtn or not hudTitleLbl or not hudSubLbl or not hudBadgeFrame or not hudBadgeLbl or not hudAccent then
		return
	end
	if not latestState.hasPhoneWA and latestState.eventClaimable then
		hudBtn.BackgroundColor3 = C.Gold
		hudAccent.BackgroundColor3 = CHAT_HEADER
		hudTitleLbl.TextColor3 = C.TextMain
		hudSubLbl.TextColor3 = C.PrimaryDark
		hudTitleLbl.Text = "HP Titipan Pak RT"
		hudSubLbl.Text = "Ambil di meja"
		hudBadgeFrame.Visible = true
		hudBadgeFrame.BackgroundColor3 = C.Danger
		hudBadgeLbl.TextColor3 = C.TextInverse
		hudBadgeLbl.Text = "!"
	else
		hudBtn.BackgroundColor3 = CHAT_HEADER
		hudAccent.BackgroundColor3 = C.Gold
		hudTitleLbl.TextColor3 = C.TextInverse
		hudSubLbl.TextColor3 = Color3.fromRGB(224, 248, 236)
		hudTitleLbl.Text = PhoneOrderConfig.APP_NAME

		local hasReadyPhoto = false
		local hasPaid = false
		for _, ord in ipairs(latestState.activeOrders) do
			if ord.status == "PRINTED" then
				hasReadyPhoto = true
			elseif ord.status == "PAID" then
				hasPaid = true
			end
		end

		if hasReadyPhoto then
			hudSubLbl.Text = "Siap foto struk!"
		elseif hasPaid then
			hudSubLbl.Text = "Cetak struk printer"
		elseif latestState.unreadCount > 0 then
			hudSubLbl.Text = string.format("%d pesanan masuk", latestState.unreadCount)
		else
			hudSubLbl.Text = "Belum ada pesan"
		end

		hudBadgeFrame.Visible = latestState.unreadCount > 0
		hudBadgeFrame.BackgroundColor3 = if hasReadyPhoto then C.Gold else C.Danger
		hudBadgeLbl.TextColor3 = if hasReadyPhoto then C.TextMain else C.TextInverse
		hudBadgeLbl.Text = tostring(latestState.unreadCount)
	end
	PhoneChatUI.refreshHudVisibility()
end

-- ============================================================================
-- 2. SMARTPHONE MODAL `WargaChat` (Split-Pane ramah HP Galaxy A16)
-- ============================================================================
local function clearChildrenKeepLayout(parent: Instance)
	for _, ch in ipairs(parent:GetChildren()) do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then
			ch:Destroy()
		end
	end
end

local function triggerShutterFlash()
	if not flashOverlay or GuiService.ReducedMotionEnabled then
		return
	end
	flashOverlay.Visible = true
	flashOverlay.BackgroundTransparency = 0.15
	local tw = TweenService:Create(flashOverlay, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	})
	tw.Completed:Connect(function()
		if flashOverlay then
			flashOverlay.Visible = false
		end
	end)
	tw:Play()
end

local renderPhoneContents: (() -> ())? = nil

local function renderThread(ord: ClientPhoneOrder?)
	if not threadScroll or not threadFooter or not threadHeaderName or not threadHeaderRole
		or not threadHeaderStatus or not threadHeaderAvatar or not threadHeaderInitials then
		return
	end
	clearChildrenKeepLayout(threadScroll)
	clearChildrenKeepLayout(threadFooter)

	if not ord then
		threadHeaderName.Text = PhoneOrderConfig.APP_NAME
		threadHeaderRole.Text = "HP Operasional Loket RW 02"
		threadHeaderStatus.Text = ""
		threadHeaderAvatar.BackgroundColor3 = CHAT_HEADER
		threadHeaderInitials.Text = "WC"

		local empty = makeLabel(threadScroll, "EmptyState", F.SemiBold, 15, C.TextMuted)
		empty.Size = UDim2.new(1, -8, 0, 96)
		empty.TextWrapped = true
		empty.TextTruncate = Enum.TextTruncate.None
		empty.Text = "Belum ada pesan masuk dari warga. Selama loket buka, tetangga yang sibuk di rumah bakal titip bayar tagihan lewat sini."
		return
	end

	threadHeaderName.Text = ord.senderName
	threadHeaderRole.Text = ord.senderRole
	local pillTxt, pillBg, pillInk = statusPillMeta(ord.status)
	threadHeaderStatus.Text = pillTxt
	threadHeaderStatus.BackgroundTransparency = 0
	threadHeaderStatus.BackgroundColor3 = pillBg
	threadHeaderStatus.TextColor3 = pillInk
	threadHeaderAvatar.BackgroundColor3 = arrayToColor3(ord.avatarColor)
	threadHeaderInitials.Text = ord.senderInitials

	local orderIdx = 0
	local function nextOrd(): number
		orderIdx += 1
		return orderIdx
	end

	-- Gelembung 1: Pesan permintaan warga + kotak detail baca-saja (0 tombol salin!)
	local inWrap = Instance.new("Frame")
	inWrap.Name = "IncomingBubble"
	inWrap.Size = UDim2.new(0.94, 0, 0, 0)
	inWrap.AutomaticSize = Enum.AutomaticSize.Y
	inWrap.BackgroundColor3 = BUBBLE_IN
	inWrap.BorderSizePixel = 0
	inWrap.LayoutOrder = nextOrd()
	inWrap.Parent = threadScroll
	Theme.addCorner(inWrap, 10)
	Theme.addStroke(inWrap, C.Border, 1.2)
	Theme.addPadding(inWrap, 8, 8, 10, 10)

	local inList = Instance.new("UIListLayout")
	inList.FillDirection = Enum.FillDirection.Vertical
	inList.Padding = UDim.new(0, 6)
	inList.SortOrder = Enum.SortOrder.LayoutOrder
	inList.Parent = inWrap

	local msgLbl = makeLabel(inWrap, "MsgText", F.SemiBold, 14, C.TextMain)
	msgLbl.Size = UDim2.new(1, 0, 0, 0)
	msgLbl.AutomaticSize = Enum.AutomaticSize.Y
	msgLbl.TextWrapped = true
	msgLbl.TextTruncate = Enum.TextTruncate.None
	msgLbl.LayoutOrder = 1
	msgLbl.Text = cleanChatText(ord.requestText)

	-- Kotak rincian pesanan baca-saja (memudahkan pembacaan angka IDPEL tanpa auto-copy)
	local detailBox = Instance.new("Frame")
	detailBox.Name = "OrderDetailBox"
	detailBox.Size = UDim2.new(1, 0, 0, 0)
	detailBox.AutomaticSize = Enum.AutomaticSize.Y
	detailBox.BackgroundColor3 = C.PrimarySoft
	detailBox.BorderSizePixel = 0
	detailBox.LayoutOrder = 2
	detailBox.Parent = inWrap
	Theme.addCorner(detailBox, 8)
	Theme.addStroke(detailBox, CHAT_HEADER, 1.2)
	Theme.addPadding(detailBox, 6, 6, 9, 9)

	local detailText = string.format(
		"Produk: %s\nNo.Pel / Rek: %s\nNominal: %s",
		ord.productLabel,
		ord.idpel,
		FormatUtil.formatRupiah(ord.nominalPokok)
	)
	if ord.transferBank and ord.transferBank ~= "" then
		detailText = detailText .. string.format(
			"\nBank: %s • %s\nBerita: %s",
			ord.transferBank,
			ord.transferCity or "Kota Harapan",
			ord.transferNote or "-"
		)
	end

	local detLbl = makeLabel(detailBox, "DetailBody", F.Heading, 14, C.PrimaryDark)
	detLbl.Size = UDim2.new(1, 0, 0, 0)
	detLbl.AutomaticSize = Enum.AutomaticSize.Y
	detLbl.TextWrapped = true
	detLbl.TextTruncate = Enum.TextTruncate.None
	detLbl.Text = detailText

	-- Gelembung 2: Balasan kasir bila sedang diproses / sudah dibayar
	if ord.status == "SELECTED" or ord.status == "PAID" or ord.status == "PRINTED" or ord.status == "COMPLETED" then
		local outWrap = Instance.new("Frame")
		outWrap.Name = "OutgoingProcessBubble"
		outWrap.Size = UDim2.new(0.88, 0, 0, 0)
		outWrap.AutomaticSize = Enum.AutomaticSize.Y
		outWrap.BackgroundColor3 = BUBBLE_OUT
		outWrap.BorderSizePixel = 0
		outWrap.LayoutOrder = nextOrd()
		outWrap.Parent = threadScroll
		Theme.addCorner(outWrap, 10)
		Theme.addStroke(outWrap, CHAT_HEADER, 1.2)
		Theme.addPadding(outWrap, 7, 7, 10, 10)

		local outTxt = makeLabel(outWrap, "OutText", F.SemiBold, 14, C.PrimaryDark)
		outTxt.Size = UDim2.new(1, 0, 0, 0)
		outTxt.AutomaticSize = Enum.AutomaticSize.Y
		outTxt.TextWrapped = true
		outTxt.TextTruncate = Enum.TextTruncate.None
		outTxt.Text = if ord.status == "SELECTED"
			then "Siap, sebentar ya! Lagi saya proses tagihannya di komputer loket."
			elseif ord.status == "PAID" then "Tagihannya sudah terbayar! Sebentar saya cetakkan struknya dulu."
			elseif ord.status == "PRINTED" then "Struk sudah tercetak, ini langsung saya fotokan ya."
			else "Ini foto struk pembayarannya ya, sudah lunas."
	end

	-- Gelembung 3: Kartu Foto Struk (setelah COMPLETED)
	if ord.status == "COMPLETED" then
		local photoCard = Instance.new("Frame")
		photoCard.Name = "ReceiptPhotoBubble"
		photoCard.Size = UDim2.new(0.86, 0, 0, 0)
		photoCard.AutomaticSize = Enum.AutomaticSize.Y
		photoCard.BackgroundColor3 = C.ReceiptPaper
		photoCard.BorderSizePixel = 0
		photoCard.LayoutOrder = nextOrd()
		photoCard.Parent = threadScroll
		Theme.addCorner(photoCard, 10)
		Theme.addStroke(photoCard, C.PrimaryDark, 1.6)
		Theme.addPadding(photoCard, 8, 8, 10, 10)

		local photoLbl = makeLabel(photoCard, "ReceiptSummary", F.Heading, 13, C.TextMain)
		photoLbl.Size = UDim2.new(1, 0, 0, 0)
		photoLbl.AutomaticSize = Enum.AutomaticSize.Y
		photoLbl.TextWrapped = true
		photoLbl.TextTruncate = Enum.TextTruncate.None
		photoLbl.Text = string.format(
			"FOTO STRUK NUSABAYAR • LUNAS\n%s (%s)\nTotal: %s • Ref: %s",
			ord.productLabel,
			FormatUtil.maskIdpel(ord.idpel),
			FormatUtil.formatRupiah(ord.totalCustomerPay or ord.nominalPokok),
			ord.receiptRef or "NB-OK"
		)
	end

	-- Gelembung 4: Balasan akhir warga (COMPLETED / DISMISSED / EXPIRED)
	if ord.replyText and ord.replyText ~= "" then
		local repWrap = Instance.new("Frame")
		repWrap.Name = "WargaReplyBubble"
		repWrap.Size = UDim2.new(0.92, 0, 0, 0)
		repWrap.AutomaticSize = Enum.AutomaticSize.Y
		repWrap.BackgroundColor3 = BUBBLE_IN
		repWrap.BorderSizePixel = 0
		repWrap.LayoutOrder = nextOrd()
		repWrap.Parent = threadScroll
		Theme.addCorner(repWrap, 10)
		Theme.addStroke(repWrap, C.Primary, 1.3)
		Theme.addPadding(repWrap, 7, 7, 10, 10)

		local repLbl = makeLabel(repWrap, "ReplyText", F.SemiBold, 14, C.TextMain)
		repLbl.Size = UDim2.new(1, 0, 0, 0)
		repLbl.AutomaticSize = Enum.AutomaticSize.Y
		repLbl.TextWrapped = true
		repLbl.TextTruncate = Enum.TextTruncate.None
		repLbl.Text = cleanChatText(ord.replyText)
	end

	-- Bar aksi bawah (tombol >= 44x44)
	if ord.status == "PENDING" then
		local pickBtn = Theme.createButton({
			Name = "SelectOrderBtn",
			Text = "Proses Pesanan",
			Size = UDim2.new(0.62, -6, 0, 44),
			Position = UDim2.fromOffset(0, 0),
			BgColor = C.Gold,
			TextColor = C.TextMain,
			TextSize = 15,
			Radius = 9,
			Parent = threadFooter,
		})
		Theme.addStroke(pickBtn, C.TextMain, 1.4)
		pickBtn.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			if callbacks.onSelectOrder then
				callbacks.onSelectOrder(ord.orderId)
			end
		end)

		local passBtn = Theme.createButton({
			Name = "DismissOrderBtn",
			Text = "Tolak Sopan",
			Size = UDim2.new(0.38, -2, 0, 44),
			Position = UDim2.new(0.62, 2, 0, 0),
			BgColor = C.SurfaceWhite,
			TextColor = C.TextMain,
			TextSize = 14,
			Radius = 9,
			Parent = threadFooter,
		})
		Theme.addStroke(passBtn, C.BorderStrong, 1.3)
		passBtn.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			if callbacks.onDismissOrder then
				callbacks.onDismissOrder(ord.orderId)
			end
		end)
	elseif ord.status == "SELECTED" then
		local hint = makeLabel(threadFooter, "ManualHint", F.Heading, 13, C.PrimaryDark)
		hint.Size = UDim2.new(0.66, -6, 0, 44)
		hint.TextWrapped = true
		hint.Text = "Bayarkan nomor tagihan warga ini lewat komputer loket."

		local passBtn = Theme.createButton({
			Name = "DismissOrderBtn",
			Text = "Tolak Sopan",
			Size = UDim2.new(0.34, 0, 0, 44),
			Position = UDim2.new(0.66, 0, 0, 0),
			BgColor = C.SurfaceWhite,
			TextColor = C.TextMain,
			TextSize = 14,
			Radius = 9,
			Parent = threadFooter,
		})
		Theme.addStroke(passBtn, C.BorderStrong, 1.3)
		passBtn.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			if callbacks.onDismissOrder then
				callbacks.onDismissOrder(ord.orderId)
			end
		end)
	elseif ord.status == "PAID" then
		local printBtn = Theme.createButton({
			Name = "PrintPhoneReceiptBtn",
			Text = "Cetak Struk di Printer",
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.fromOffset(0, 0),
			BgColor = Color3.fromRGB(24, 128, 168),
			TextColor = C.TextInverse,
			TextSize = 15,
			Radius = 9,
			Parent = threadFooter,
		})
		Theme.addStroke(printBtn, C.PrimaryDark, 1.5)
		printBtn.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			if callbacks.onPrintReceipt then
				callbacks.onPrintReceipt(ord.orderId)
			end
		end)
	elseif ord.status == "PRINTED" then
		local photoBtn = Theme.createButton({
			Name = "SendReceiptPhotoBtn",
			Text = "Foto & Kirim Struk",
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.fromOffset(0, 0),
			BgColor = C.Gold,
			TextColor = C.TextMain,
			TextSize = 16,
			Radius = 9,
			Parent = threadFooter,
		})
		Theme.addStroke(photoBtn, C.TextMain, 1.6)
		photoBtn.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			triggerShutterFlash()
			if callbacks.onSendReceiptPhoto then
				callbacks.onSendReceiptPhoto(ord.orderId)
			end
		end)
	else
		local doneLbl = makeLabel(threadFooter, "DoneInfo", F.Heading, 14, C.PrimaryDark)
		doneLbl.Size = UDim2.new(1, 0, 0, 44)
		doneLbl.Text = if ord.status == "COMPLETED"
			then "Selesai. Uang pengganti dari warga sudah masuk ke kas loket."
			else "Percakapan ditutup."
	end
end

local function buildPhoneModal(hudRoot: Frame)
	if phoneShell then
		return
	end
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "WargaChatBackdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(8, 18, 16)
	backdrop.BackgroundTransparency = 0.42
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 23
	backdrop.Parent = hudRoot
	backdrop.Activated:Connect(function()
		PhoneChatUI.closePhone()
	end)
	phoneBackdrop = backdrop

	local shell = Instance.new("Frame")
	shell.Name = "WargaChatModal"
	shell.AnchorPoint = Vector2.new(0.5, 0.5)
	shell.BackgroundColor3 = PHONE_DARK
	shell.BorderSizePixel = 0
	shell.Active = true
	shell.Visible = false
	shell.ZIndex = 24
	shell.Parent = hudRoot
	Theme.attachModalScale(shell, { baseWidth = 668, baseHeight = 368 })
	Theme.addCorner(shell, 18)
	Theme.addStroke(shell, Color3.fromRGB(58, 92, 84), 2.4)
	Theme.addPadding(shell, 8, 8, 10, 10)
	phoneShell = shell

	local screen = Instance.new("Frame")
	screen.Name = "PhoneScreen"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundColor3 = CHAT_BG
	screen.BorderSizePixel = 0
	screen.ClipsDescendants = true
	screen.Parent = shell
	Theme.addCorner(screen, 12)

	-- Kolom Kiri: Daftar Pesan Masuk
	local leftPane = Instance.new("Frame")
	leftPane.Name = "InboxPane"
	leftPane.Size = UDim2.new(0, 214, 1, 0)
	leftPane.BackgroundColor3 = C.SurfaceWhite
	leftPane.BorderSizePixel = 0
	leftPane.Parent = screen

	local leftHeader = Instance.new("Frame")
	leftHeader.Name = "AppHeader"
	leftHeader.Size = UDim2.new(1, 0, 0, 48)
	leftHeader.BackgroundColor3 = CHAT_HEADER
	leftHeader.BorderSizePixel = 0
	leftHeader.Parent = leftPane

	local appTitle = makeLabel(leftHeader, "AppName", F.Heading, 16, C.TextInverse)
	appTitle.Position = UDim2.fromOffset(12, 4)
	appTitle.Size = UDim2.new(1, -20, 0, 22)
	appTitle.Text = PhoneOrderConfig.APP_NAME

	local appSub = makeLabel(leftHeader, "AppSub", F.SemiBold, 12, Color3.fromRGB(218, 246, 232))
	appSub.Position = UDim2.fromOffset(12, 25)
	appSub.Size = UDim2.new(1, -20, 0, 18)
	appSub.Text = "Pesanan Warga RW 02"

	local iScroll = Instance.new("ScrollingFrame")
	iScroll.Name = "InboxList"
	iScroll.Position = UDim2.fromOffset(0, 48)
	iScroll.Size = UDim2.new(1, 0, 1, -48)
	iScroll.BackgroundTransparency = 1
	iScroll.BorderSizePixel = 0
	iScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	iScroll.CanvasSize = UDim2.fromOffset(0, 0)
	iScroll.ScrollBarThickness = 5
	iScroll.ScrollBarImageColor3 = C.BorderStrong
	iScroll.Parent = leftPane
	Theme.addPadding(iScroll, 6, 8, 6, 6)

	local iLayout = Instance.new("UIListLayout")
	iLayout.FillDirection = Enum.FillDirection.Vertical
	iLayout.Padding = UDim.new(0, 6)
	iLayout.SortOrder = Enum.SortOrder.LayoutOrder
	iLayout.Parent = iScroll
	inboxScroll = iScroll

	-- Garis pemisah tipis
	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.Position = UDim2.fromOffset(214, 0)
	divider.Size = UDim2.new(0, 2, 1, 0)
	divider.BackgroundColor3 = C.Border
	divider.BorderSizePixel = 0
	divider.Parent = screen

	-- Kolom Kanan: Ruang Percakapan
	local rightPane = Instance.new("Frame")
	rightPane.Name = "ThreadPane"
	rightPane.Position = UDim2.fromOffset(216, 0)
	rightPane.Size = UDim2.new(1, -216, 1, 0)
	rightPane.BackgroundColor3 = CHAT_BG
	rightPane.BorderSizePixel = 0
	rightPane.Parent = screen

	local topBar = Instance.new("Frame")
	topBar.Name = "ThreadHeader"
	topBar.Size = UDim2.new(1, 0, 0, 50)
	topBar.BackgroundColor3 = CHAT_HEADER
	topBar.BorderSizePixel = 0
	topBar.Parent = rightPane

	local av = Instance.new("Frame")
	av.Name = "Avatar"
	av.Position = UDim2.fromOffset(10, 7)
	av.Size = UDim2.fromOffset(36, 36)
	av.BackgroundColor3 = C.Gold
	av.BorderSizePixel = 0
	av.Parent = topBar
	Theme.addCorner(av, 18)
	threadHeaderAvatar = av

	local avInit = makeLabel(av, "Initials", F.Heading, 14, C.TextInverse)
	avInit.Size = UDim2.fromScale(1, 1)
	avInit.TextXAlignment = Enum.TextXAlignment.Center
	threadHeaderInitials = avInit

	local tName = makeLabel(topBar, "SenderName", F.Heading, 15, C.TextInverse)
	tName.Position = UDim2.fromOffset(54, 6)
	tName.Size = UDim2.new(1, -196, 0, 20)
	threadHeaderName = tName

	local tRole = makeLabel(topBar, "SenderRole", F.SemiBold, 12, Color3.fromRGB(220, 246, 232))
	tRole.Position = UDim2.fromOffset(54, 26)
	tRole.Size = UDim2.new(1, -196, 0, 17)
	threadHeaderRole = tRole

	local tStatus = makeLabel(topBar, "StatusPill", F.Heading, 12, C.TextMain)
	tStatus.AnchorPoint = Vector2.new(1, 0.5)
	tStatus.Position = UDim2.new(1, -54, 0.5, 0)
	tStatus.Size = UDim2.fromOffset(88, 24)
	tStatus.TextXAlignment = Enum.TextXAlignment.Center
	Theme.addCorner(tStatus, 8)
	threadHeaderStatus = tStatus

	local closeBtn = Theme.createButton({
		Name = "ClosePhoneBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -4, 0, 3),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = C.PrimaryDark,
		TextColor = C.TextInverse,
		TextSize = 16,
		Radius = 10,
		Parent = topBar,
	})
	closeBtn.Activated:Connect(function()
		PhoneChatUI.closePhone()
	end)

	local tScroll = Instance.new("ScrollingFrame")
	tScroll.Name = "Messages"
	tScroll.Position = UDim2.fromOffset(0, 50)
	tScroll.Size = UDim2.new(1, 0, 1, -106)
	tScroll.BackgroundTransparency = 1
	tScroll.BorderSizePixel = 0
	tScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tScroll.CanvasSize = UDim2.fromOffset(0, 0)
	tScroll.ScrollBarThickness = 5
	tScroll.ScrollBarImageColor3 = C.BorderStrong
	tScroll.Parent = rightPane
	Theme.addPadding(tScroll, 8, 10, 10, 10)

	local tLayout = Instance.new("UIListLayout")
	tLayout.FillDirection = Enum.FillDirection.Vertical
	tLayout.Padding = UDim.new(0, 8)
	tLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tLayout.Parent = tScroll
	threadScroll = tScroll

	local footer = Instance.new("Frame")
	footer.Name = "ThreadFooter"
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 8, 1, -6)
	footer.Size = UDim2.new(1, -16, 0, 44)
	footer.BackgroundTransparency = 1
	footer.Parent = rightPane
	threadFooter = footer

	local flash = Instance.new("Frame")
	flash.Name = "ShutterFlash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Visible = false
	flash.ZIndex = 30
	flash.Parent = screen
	flashOverlay = flash
end

renderPhoneContents = function()
	if not inboxScroll then
		return
	end
	clearChildrenKeepLayout(inboxScroll)

	local combined: { ClientPhoneOrder } = {}
	for _, ord in ipairs(latestState.activeOrders) do
		table.insert(combined, ord)
	end
	for _, ord in ipairs(latestState.history) do
		table.insert(combined, ord)
	end

	-- Tentukan order aktif yang sedang dilihat
	local currentOrd = if viewingOrderId ~= "" then findOrderInState(viewingOrderId) else nil
	if not currentOrd then
		if latestState.selectedOrderId ~= "" then
			currentOrd = findOrderInState(latestState.selectedOrderId)
		end
		if not currentOrd then
			currentOrd = combined[1]
		end
		viewingOrderId = if currentOrd then currentOrd.orderId else ""
	end

	if #combined == 0 then
		local emptyLbl = makeLabel(inboxScroll, "EmptyInbox", F.SemiBold, 13, C.TextMuted)
		emptyLbl.Size = UDim2.new(1, 0, 0, 60)
		emptyLbl.TextWrapped = true
		emptyLbl.Text = "Kotak masuk kosong. Pesanan baru datang saat loket buka."
	else
		for idx, ord in ipairs(combined) do
			local isViewing = ord.orderId == viewingOrderId
			local row = Instance.new("TextButton")
			row.Name = "ChatRow_" .. ord.orderId
			row.Text = ""
			row.AutoButtonColor = false
			row.Size = UDim2.new(1, 0, 0, 62)
			row.BackgroundColor3 = if isViewing then C.PrimarySoft else C.SurfaceWhite
			row.BorderSizePixel = 0
			row.LayoutOrder = idx
			row.Parent = inboxScroll
			Theme.addCorner(row, 9)
			Theme.addStroke(row, if isViewing then CHAT_HEADER else C.Border, if isViewing then 1.8 else 1.0)

			local av = Instance.new("Frame")
			av.Position = UDim2.fromOffset(7, 13)
			av.Size = UDim2.fromOffset(34, 34)
			av.BackgroundColor3 = arrayToColor3(ord.avatarColor)
			av.BorderSizePixel = 0
			av.Parent = row
			Theme.addCorner(av, 17)

			local ini = makeLabel(av, "Ini", F.Heading, 13, C.TextInverse)
			ini.Size = UDim2.fromScale(1, 1)
			ini.TextXAlignment = Enum.TextXAlignment.Center
			ini.Text = ord.senderInitials

			local nm = makeLabel(row, "Name", F.Heading, 14, C.TextMain)
			nm.Position = UDim2.fromOffset(47, 6)
			nm.Size = UDim2.new(1, -52, 0, 18)
			nm.Text = ord.senderName

			local pr = makeLabel(row, "Prod", F.SemiBold, 12, C.TextMuted)
			pr.Position = UDim2.fromOffset(47, 24)
			pr.Size = UDim2.new(1, -52, 0, 16)
			pr.Text = ord.productLabel

			local stTxt, stBg, stInk = statusPillMeta(ord.status)
			local stLbl = makeLabel(row, "Status", F.Heading, 12, stInk)
			stLbl.Position = UDim2.fromOffset(47, 41)
			stLbl.Size = UDim2.fromOffset(92, 17)
			stLbl.BackgroundTransparency = 0
			stLbl.BackgroundColor3 = stBg
			stLbl.TextXAlignment = Enum.TextXAlignment.Center
			stLbl.Text = stTxt
			Theme.addCorner(stLbl, 5)

			row.Activated:Connect(function()
				AudioController.play("sfx_ui_click")
				viewingOrderId = ord.orderId
				if renderPhoneContents then
					renderPhoneContents()
				end
			end)
		end
	end

	renderThread(currentOrd)
end

function PhoneChatUI.openPhone(focusOrderId: string?)
	if not hudRootRef or not latestState.hasPhoneWA then
		return
	end
	buildPhoneModal(hudRootRef)
	if typeof(focusOrderId) == "string" and focusOrderId ~= "" then
		viewingOrderId = focusOrderId
	end
	phoneOpen = true
	if renderPhoneContents then
		renderPhoneContents()
	end
	if player:GetAttribute("KasirTahap") == nil then
		registeredConversation = true
		HUDController.setConversation(function()
			PhoneChatUI.closePhone()
		end)
	end
	if phoneBackdrop then
		phoneBackdrop.Modal = true
		phoneBackdrop.Visible = true
	end
	if phoneShell then
		Theme.present(phoneShell)
	end
	PhoneChatUI.refreshHudVisibility()
end

function PhoneChatUI.closePhone()
	if not phoneOpen then
		return
	end
	phoneOpen = false
	if phoneBackdrop then
		phoneBackdrop.Modal = false
		phoneBackdrop.Visible = false
	end
	if phoneShell then
		Theme.dismiss(phoneShell)
	end
	if registeredConversation then
		registeredConversation = false
		HUDController.setConversation(nil)
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = nil
	end
	PhoneChatUI.refreshHudVisibility()
end

function PhoneChatUI.togglePhone()
	if phoneOpen then
		PhoneChatUI.closePhone()
	else
		PhoneChatUI.openPhone()
	end
end

function PhoneChatUI.isPhoneOpen(): boolean
	return phoneOpen
end

function PhoneChatUI.updateState(st: PhoneClientState)
	latestState = st
	updateHudButtonLabels()
	if phoneOpen and renderPhoneContents then
		renderPhoneContents()
	end
end

function PhoneChatUI.setCallbacks(cbs: PhoneUICallbacks)
	callbacks = cbs
end

function PhoneChatUI.init(mainGui: ScreenGui)
	mainGuiRef = mainGui
	local root = mainGui:WaitForChild("HUDRoot") :: Frame
	hudRootRef = root
	buildHudControls(root)

	mainGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutHudButton)
	player:GetAttributeChangedSignal("KasirRightStackBottom"):Connect(layoutHudButton)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
			return
		end
		if phoneOpen and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
			PhoneChatUI.closePhone()
		end
	end)
end

return PhoneChatUI
