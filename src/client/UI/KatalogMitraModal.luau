--!strict
-- KatalogMitraModal.luau
-- Antarmuka Katalog Kemitraan & Apresiasi Pengembang 100% diegetik kampung Indonesia.
-- Responsif PC & HP (teks harga Robux besar & kontras tinggi, tombol sentuh >= 44px, 0 bahasa developer).
-- Menampilkan harga regional live dari MarketplaceService:GetProductInfoAsync + panel konfirmasi sebelum beli.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local MonetizationController = require(script.Parent.Parent.MonetizationController)
local AudioController = require(script.Parent.Parent.AudioController)
local Theme = require(script.Parent.Theme)

local KatalogMitraModal = {}

type TabId = "mitra" | "bekal" | "tampilan" | "donasi" | "milikku"

local C = Theme.Colors
local F = Theme.Fonts

local TABS: { { id: TabId, label: string } } = {
	{ id = "mitra", label = "Paket & Mitra" },
	{ id = "bekal", label = "Bekal & Promo" },
	{ id = "tampilan", label = "Tampilan Ruko" },
	{ id = "donasi", label = "Apresiasi" },
	{ id = "milikku", label = "Milikku" },
}

local rootGui: ScreenGui? = nil
local backdropBtn: TextButton? = nil
local modalFrame: Frame? = nil
local noticeBannerLbl: TextLabel? = nil
local scrollFrame: ScrollingFrame? = nil
local confirmOverlay: Frame? = nil
local confirmTitleLbl: TextLabel? = nil
local confirmDescLbl: TextLabel? = nil
local confirmTimeLbl: TextLabel? = nil
local confirmPriceLbl: TextLabel? = nil
local confirmBuyBtn: TextButton? = nil
local tabBtns: { [TabId]: TextButton } = {}

local activeTab: TabId = "mitra"
local activeSurface = "katalog_meja"
local pendingConfirmKey: string? = nil
local isOpen = false
local onOpenedCb: (() -> ())? = nil
local onClosedCb: (() -> ())? = nil

function KatalogMitraModal.onOpened(cb: () -> ())
	onOpenedCb = cb
end

function KatalogMitraModal.onClosed(cb: () -> ())
	onClosedCb = cb
end

function KatalogMitraModal.isVisible(): boolean
	return isOpen and modalFrame ~= nil and modalFrame.Visible
end

function KatalogMitraModal.getActiveTab(): TabId
	return activeTab
end

local function makeLabel(parent: Instance, name: string, font: Enum.Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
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

local function closeConfirm()
	pendingConfirmKey = nil
	if confirmOverlay then
		confirmOverlay.Visible = false
	end
end

local function formatPricePill(itemKey: string, def: any): (string, boolean)
	local info = MonetizationController.getLivePrice(itemKey)
	local idNum = tonumber(def.id) or 0
	if idNum <= 0 then
		return string.format("R$ %d", math.floor(tonumber(def.fallbackPriceRobux) or 0)), false
	end
	if not info.loaded then
		return "Memuat...", false
	end
	if not info.isForSale then
		return "Tidak Dijual", false
	end
	local p = info.price or def.fallbackPriceRobux or 0
	return string.format("R$ %d", math.floor(p)), true
end

local function openConfirm(itemKey: string)
	local itemKind, def = MonetizationConfig.getItem(itemKey)
	if not itemKind or not def or not confirmOverlay then
		return
	end
	if itemKind == "gamepass" and MonetizationController.ownsPassPermanently(itemKey) then
		return
	end
	local priceTxt, forSale = formatPricePill(itemKey, def)
	if not forSale then
		return
	end

	MonetizationController.logOfferClick(itemKey)
	pendingConfirmKey = itemKey
	if confirmTitleLbl then
		confirmTitleLbl.Text = def.displayName
	end
	if confirmDescLbl then
		confirmDescLbl.Text = def.effectSummary or def.description
	end
	if confirmTimeLbl then
		if def.durationLabel then
			confirmTimeLbl.Text = "Durasi: " .. def.durationLabel .. " (waktu asli dunia nyata, tetap berjalan walau pindah server)."
			confirmTimeLbl.Visible = true
		elseif def.isDonation then
			confirmTimeLbl.Text = MonetizationConfig.DonationDisclaimer
			confirmTimeLbl.Visible = true
		else
			confirmTimeLbl.Text = if itemKind == "gamepass" then "Kepemilikan permanen di akunmu." else "Langsung masuk ke akunmu setelah konfirmasi."
			confirmTimeLbl.Visible = true
		end
	end
	if confirmPriceLbl then
		confirmPriceLbl.Text = "Harga: " .. priceTxt
	end
	if confirmBuyBtn then
		confirmBuyBtn.Text = "Konfirmasi Beli (" .. priceTxt .. ")"
	end
	confirmOverlay.Visible = true
end

local function clearScroll()
	if not scrollFrame then
		return
	end
	for _, ch in ipairs(scrollFrame:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

local function makeOfferCard(parent: ScrollingFrame, order: number, itemKey: string, isPass: boolean, compact: boolean)
	local _, def = MonetizationConfig.getItem(itemKey)
	if not def then
		return
	end
	local isOwned = isPass and MonetizationController.ownsPassPermanently(itemKey)
	local isTrial = isPass and (not isOwned) and MonetizationController.hasPass(itemKey)
	local priceTxt, canBuy = formatPricePill(itemKey, def)

	local card = Instance.new("Frame")
	card.Name = "Offer_" .. itemKey
	card.LayoutOrder = order
	card.Size = UDim2.new(1, -6, 0, if compact then 138 else 148)
	card.BackgroundColor3 = if isOwned
		then C.PrimarySoft
		elseif def.isDonation then Color3.fromRGB(252, 246, 226)
		elseif def.category == "pemula" then C.GoldSoft
		else C.SurfaceWhite
	card.BorderSizePixel = 0
	card.Parent = parent
	Theme.addCorner(card, 12)
	Theme.addStroke(card, if isOwned then C.Primary elseif def.category == "pemula" or def.isDonation then C.Gold else C.Border, 2)
	Theme.addPadding(card, 10, 10, 12, 12)

	local tag = makeLabel(card, "Tag", F.Heading, 12, if def.isDonation then C.GoldText else C.PrimaryDark)
	tag.Size = UDim2.new(0.65, 0, 0, 18)
	tag.Text = tostring(def.shortTag or (if isPass then "PERMANEN" else "BEKAL"))

	local title = makeLabel(card, "Title", F.Heading, if compact then 15 else 17, C.TextMain)
	title.Position = UDim2.fromOffset(0, 18)
	title.Size = UDim2.new(1, -110, 0, 24)
	title.Text = def.displayName

	local priceBadge = Instance.new("TextLabel")
	priceBadge.Name = "PriceBadge"
	priceBadge.AnchorPoint = Vector2.new(1, 0)
	priceBadge.Position = UDim2.new(1, 0, 0, 0)
	priceBadge.Size = UDim2.fromOffset(if compact then 98 else 108, 30)
	priceBadge.BackgroundColor3 = if isOwned then C.Primary else C.Gold
	priceBadge.TextColor3 = if isOwned then C.TextInverse else C.TextMain
	priceBadge.Font = Enum.Font.GothamBlack
	priceBadge.TextSize = if compact then 15 else 16
	priceBadge.AutoLocalize = false
	priceBadge.Text = if isOwned then "DIMILIKI" else priceTxt
	priceBadge.Parent = card
	Theme.addCorner(priceBadge, 8)

	local desc = makeLabel(card, "Desc", F.Body, if compact then 13 else 14, C.TextMuted)
	desc.Position = UDim2.fromOffset(0, 44)
	desc.Size = UDim2.new(1, 0, 0, if compact then 40 else 44)
	desc.TextWrapped = true
	desc.TextYAlignment = Enum.TextYAlignment.Top
	desc.Text = def.effectSummary or def.description

	local btnText: string
	local btnBg: Color3
	local btnInk: Color3
	local btnEnabled = true
	if isOwned then
		btnText = "TERPASANG ✓"
		btnBg = C.Primary
		btnInk = C.TextInverse
		btnEnabled = false
	elseif isTrial then
		btnText = "Beli Permanen  •  " .. priceTxt
		btnBg = C.Gold
		btnInk = C.TextMain
	elseif not canBuy then
		btnText = if priceTxt == "Memuat..." then "Memuat harga..." else "Belum Tersedia"
		btnBg = C.SurfaceSubtle
		btnInk = C.TextMuted
		btnEnabled = false
	else
		btnText = if def.isDonation then ("Dukung Sekarang  •  " .. priceTxt) else ("Lihat & Beli  •  " .. priceTxt)
		btnBg = if def.isDonation then C.PrimaryDark else C.Gold
		btnInk = if def.isDonation then C.TextInverse else C.TextMain
	end

	local btn = Theme.createButton({
		Name = "Btn_" .. itemKey,
		Text = btnText,
		Parent = card,
		BgColor = btnBg,
		TextColor = btnInk,
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		TextSize = if compact then 14 else 15,
		Radius = 9,
	})
	btn.Active = btnEnabled
	btn.Visible = true
	if btnEnabled then
		btn.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			openConfirm(itemKey)
		end)
	end
end

local function makeSwatchRow(
	parent: ScrollingFrame,
	order: number,
	titleText: string,
	slot: "rollingColor" | "uniform" | "signTheme",
	options: { { key: string, label: string, color: Color3, unlocked: boolean } },
	equippedKey: string
)
	local wrap = Instance.new("Frame")
	wrap.Name = "Swatch_" .. slot
	wrap.LayoutOrder = order
	wrap.Size = UDim2.new(1, -6, 0, 102)
	wrap.BackgroundColor3 = C.SurfaceWhite
	wrap.BorderSizePixel = 0
	wrap.Parent = parent
	Theme.addCorner(wrap, 11)
	Theme.addStroke(wrap, C.Border, 1.5)
	Theme.addPadding(wrap, 8, 8, 12, 12)

	local t = makeLabel(wrap, "Title", F.Heading, 14, C.TextMain)
	t.Size = UDim2.new(1, 0, 0, 22)
	t.Text = titleText

	local row = Instance.new("ScrollingFrame")
	row.Position = UDim2.fromOffset(0, 28)
	row.Size = UDim2.new(1, 0, 0, 56)
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ScrollBarThickness = 3
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.AutomaticCanvasSize = Enum.AutomaticSize.X
	row.CanvasSize = UDim2.new(0, 0, 0, 0)
	row.Parent = wrap
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.Padding = UDim.new(0, 8)
	lay.Parent = row

	for i, opt in ipairs(options) do
		local isEq = opt.key == equippedKey
		local b = Theme.createButton({
			Name = "Opt_" .. opt.key,
			Text = (if isEq then "✓ " else "") .. opt.label,
			Parent = row,
			BgColor = if not opt.unlocked then C.SurfaceSubtle elseif isEq then C.Primary else opt.color,
			TextColor = if not opt.unlocked then C.TextMuted elseif isEq then C.TextInverse else C.TextMain,
			Size = UDim2.fromOffset(124, 44),
			TextSize = 13,
			Radius = 8,
		})
		b.LayoutOrder = i
		Theme.addStroke(b, if isEq then C.Gold else C.PrimaryDark, if isEq then 2.4 else 1.2)
		b.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			if opt.unlocked then
				MonetizationController.equipCosmetic(slot, opt.key)
			end
		end)
	end
end

local function renderContent()
	if not scrollFrame or not noticeBannerLbl then
		return
	end
	clearScroll()
	local st = MonetizationController.getState()
	local vp = if rootGui then rootGui.AbsoluteSize else Vector2.new(1280, 720)
	local compact = vp.Y < 520 or vp.X < 920

	for _, tSpec in ipairs(TABS) do
		local btn = tabBtns[tSpec.id]
		if btn then
			local act = tSpec.id == activeTab
			btn.BackgroundColor3 = if act then C.Primary else C.SurfaceWhite
			btn.TextColor3 = if act then C.TextInverse else C.TextMain
		end
	end

	local ord = 0
	if activeTab == "mitra" then
		noticeBannerLbl.Text = "Kemudahan & kenyamanan loket — semua fitur cerita dan layanan utama tetap gratis dimainkan."
		for _, k in ipairs(MonetizationConfig.Batch1PassOrder) do
			ord += 1
			makeOfferCard(scrollFrame, ord, k, true, compact)
		end
	elseif activeTab == "bekal" then
		noticeBannerLbl.Text = MonetizationConfig.RealTimeNote
		for _, k in ipairs(MonetizationConfig.Batch1ConsumableOrder) do
			ord += 1
			makeOfferCard(scrollFrame, ord, k, false, compact)
		end
	elseif activeTab == "tampilan" then
		noticeBannerLbl.Text = "Kosmetik murni untuk mempercantik ruko & seragam kasirmu — tanpa bonus gameplay."
		for _, k in ipairs(MonetizationConfig.Batch1CosmeticOrder) do
			ord += 1
			makeOfferCard(scrollFrame, ord, k, true, compact)
		end
		local rollOpts = {}
		for _, opt in ipairs(MonetizationConfig.RollingDoorColors) do
			table.insert(rollOpts, {
				key = opt.key,
				label = opt.label,
				color = opt.slatLight,
				unlocked = opt.requiresPass == nil or MonetizationController.hasPass(opt.requiresPass),
			})
		end
		ord += 1
		makeSwatchRow(scrollFrame, ord, "Cat Rolling Door", "rollingColor", rollOpts, st.equippedRollingColor)

		local uniOpts = {}
		for _, opt in ipairs(MonetizationConfig.UniformStyles) do
			table.insert(uniOpts, {
				key = opt.key,
				label = opt.label,
				color = Color3.fromRGB(240, 236, 224),
				unlocked = MonetizationConfig.isUniformUnlockedByPasses(opt.key, st.ownedPasses),
			})
		end
		ord += 1
		makeSwatchRow(scrollFrame, ord, "Seragam Kasir", "uniform", uniOpts, st.equippedUniform)

		local signOpts = {}
		for _, opt in ipairs(MonetizationConfig.SignThemes) do
			table.insert(signOpts, {
				key = opt.key,
				label = opt.label,
				color = Color3.fromRGB(240, 236, 224),
				unlocked = MonetizationConfig.isSignThemeUnlockedByPasses(opt.key, st.ownedPasses),
			})
		end
		ord += 1
		makeSwatchRow(scrollFrame, ord, "Tema Papan Nama", "signTheme", signOpts, st.equippedSignTheme)
	elseif activeTab == "donasi" then
		noticeBannerLbl.Text = MonetizationConfig.DonationDisclaimer
		for _, k in ipairs(MonetizationConfig.Batch1DonationOrder) do
			ord += 1
			makeOfferCard(scrollFrame, ord, k, false, compact)
		end
		-- Ringkasan Top Donatur
		ord += 1
		local board = Instance.new("Frame")
		board.LayoutOrder = ord
		board.Size = UDim2.new(1, -6, 0, 150)
		board.BackgroundColor3 = C.SurfaceWhite
		board.BorderSizePixel = 0
		board.Parent = scrollFrame
		Theme.addCorner(board, 12)
		Theme.addStroke(board, C.Gold, 2)
		Theme.addPadding(board, 10, 10, 12, 12)
		local bTitle = makeLabel(board, "Title", F.Heading, 15, C.PrimaryDark)
		bTitle.Size = UDim2.new(1, 0, 0, 22)
		bTitle.Text = "Papan Donatur Kampung Harapan"
		if #st.donorBoard == 0 then
			local emp = makeLabel(board, "Empty", F.Body, 14, C.TextMuted)
			emp.Position = UDim2.fromOffset(0, 30)
			emp.Size = UDim2.new(1, 0, 0, 48)
			emp.Text = "Belum ada donatur tercatat. Terima kasih bila berkenan mendukung!"
		else
			for i = 1, math.min(5, #st.donorBoard) do
				local e = st.donorBoard[i]
				local rowL = makeLabel(board, "D_" .. i, F.SemiBold, 14, C.TextMain)
				rowL.Position = UDim2.fromOffset(0, 24 + (i - 1) * 20)
				rowL.Size = UDim2.new(1, 0, 0, 20)
				rowL.Text = string.format("%d. %s (%s) — R$ %d", i, e.displayName, e.title, e.totalRobux)
			end
		end
	else
		noticeBannerLbl.Text = "Ringkasan kepemilikan, sisa kupon, dan pengatur waktu asli yang tersimpan di akunmu."
		local boostRem = MonetizationController.getBoostRemainingSec()
		local coffeeRem = MonetizationController.getCoffeeRemainingSec()

		local sum = Instance.new("Frame")
		sum.LayoutOrder = 1
		sum.Size = UDim2.new(1, -6, 0, 168)
		sum.BackgroundColor3 = C.SurfaceWhite
		sum.BorderSizePixel = 0
		sum.Parent = scrollFrame
		Theme.addCorner(sum, 12)
		Theme.addStroke(sum, C.Primary, 2)
		Theme.addPadding(sum, 10, 10, 14, 14)

		local lines = {
			"Promo +50% Komisi: " .. (if boostRem > 0 then MonetizationConfig.formatRealDuration(boostRem) .. " (waktu asli)" else "Tidak aktif"),
			"Kopi Lembur: " .. (if coffeeRem > 0 then MonetizationConfig.formatRealDuration(coffeeRem) .. " (waktu asli)" else "Tidak aktif"),
			string.format("Stok Kopi Lembur: %d  •  Kupon Bank: %d  •  Undangan VIP: %d", st.kopiInventory, st.bankSkipCoupons, st.vipInviteTokens),
			string.format("Gelar Donatur: %s  (Total R$ %d)", if st.donorTitle ~= "" then st.donorTitle else "Belum ada", st.totalDonatedRobux),
		}
		for idx, txt in ipairs(lines) do
			local ll = makeLabel(sum, "L_" .. idx, F.SemiBold, 14, C.TextMain)
			ll.Position = UDim2.fromOffset(0, (idx - 1) * 24)
			ll.Size = UDim2.new(1, 0, 0, 22)
			ll.Text = txt
		end

		local useKopiBtn = Theme.createButton({
			Name = "UseKopiBtn",
			Text = string.format("Minum Kopi (%d)", st.kopiInventory),
			Parent = sum,
			BgColor = if st.kopiInventory > 0 then C.Gold else C.SurfaceSubtle,
			TextColor = if st.kopiInventory > 0 then C.TextMain else C.TextMuted,
			Size = UDim2.fromOffset(180, 44),
			Position = UDim2.new(0, 0, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			TextSize = 14,
		})
		if st.kopiInventory > 0 then
			useKopiBtn.Activated:Connect(function()
				MonetizationController.useInventory("kopi")
			end)
		end

		local useVipBtn = Theme.createButton({
			Name = "UseVipInviteBtn",
			Text = string.format("Undang VIP (%d)", st.vipInviteTokens),
			Parent = sum,
			BgColor = if st.vipInviteTokens > 0 then C.Primary else C.SurfaceSubtle,
			TextColor = if st.vipInviteTokens > 0 then C.TextInverse else C.TextMuted,
			Size = UDim2.fromOffset(180, 44),
			Position = UDim2.fromOffset(192, 0) + UDim2.new(0, 0, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			TextSize = 14,
		})
		if st.vipInviteTokens > 0 then
			useVipBtn.Activated:Connect(function()
				MonetizationController.useInventory("vip_invite")
			end)
		end

		-- Daftar GamePass Permanen
		local ownedCard = Instance.new("Frame")
		ownedCard.LayoutOrder = 2
		ownedCard.Size = UDim2.new(1, -6, 0, 230)
		ownedCard.BackgroundColor3 = C.SurfaceWhite
		ownedCard.BorderSizePixel = 0
		ownedCard.Parent = scrollFrame
		Theme.addCorner(ownedCard, 12)
		Theme.addStroke(ownedCard, C.Border, 1.5)
		Theme.addPadding(ownedCard, 10, 10, 14, 14)

		local oh = makeLabel(ownedCard, "Hdr", F.Heading, 15, C.PrimaryDark)
		oh.Size = UDim2.new(1, 0, 0, 24)
		oh.Text = "Status Paket Permanen"
		local idxP = 0
		for _, pk in ipairs(MonetizationConfig.Batch1PassOrder) do
			idxP += 1
			local def = MonetizationConfig.GamePasses[pk]
			local okOw = MonetizationController.ownsPassPermanently(pk)
			local pl = makeLabel(ownedCard, "P_" .. pk, F.Body, 14, if okOw then C.PrimaryDark else C.TextMuted)
			pl.Position = UDim2.fromOffset(0, 24 + (idxP - 1) * 21)
			pl.Size = UDim2.new(1, 0, 0, 20)
			pl.Text = (if okOw then "✓ " else "• ") .. def.displayName .. (if okOw then " (Aktif)" else " (Belum)")
		end
		for _, ck in ipairs(MonetizationConfig.Batch1CosmeticOrder) do
			idxP += 1
			local def = MonetizationConfig.GamePasses[ck]
			local okOw = MonetizationController.ownsPassPermanently(ck)
			local pl = makeLabel(ownedCard, "C_" .. ck, F.Body, 14, if okOw then C.PrimaryDark else C.TextMuted)
			pl.Position = UDim2.fromOffset(0, 24 + (idxP - 1) * 21)
			pl.Size = UDim2.new(1, 0, 0, 20)
			pl.Text = (if okOw then "✓ " else "• ") .. def.displayName .. (if okOw then " (Aktif)" else " (Belum)")
		end
	end
end

function KatalogMitraModal.open(tab: string?, surface: string?)
	if not modalFrame or not backdropBtn then
		return
	end
	if tab == "mitra" or tab == "bekal" or tab == "tampilan" or tab == "donasi" or tab == "milikku" then
		activeTab = tab
	end
	activeSurface = if typeof(surface) == "string" and surface ~= "" then surface else "katalog_meja"
	isOpen = true
	closeConfirm()
	backdropBtn.Visible = true
	backdropBtn.Modal = true
	modalFrame.Visible = true
	MonetizationController.prefetchAllPrices()
	MonetizationController.beginCatalogSession(activeSurface, activeTab)
	renderContent()
	if onOpenedCb then
		onOpenedCb()
	end
end

function KatalogMitraModal.close()
	if not isOpen then
		return
	end
	isOpen = false
	closeConfirm()
	if backdropBtn then
		backdropBtn.Modal = false
		backdropBtn.Visible = false
	end
	if modalFrame then
		modalFrame.Visible = false
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = nil
	end
	if onClosedCb then
		onClosedCb()
	end
end

function KatalogMitraModal.init(mainGui: ScreenGui)
	if modalFrame then
		return
	end
	rootGui = mainGui
	local root = mainGui:FindFirstChild("HUDRoot") or mainGui

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "KatalogMitraBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = C.OverlayBackdrop
	backdrop.BackgroundTransparency = 0.45
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Visible = false
	backdrop.ZIndex = 34
	backdrop.Parent = root
	backdropBtn = backdrop
	backdrop.Activated:Connect(function()
		if confirmOverlay and confirmOverlay.Visible then
			closeConfirm()
		else
			KatalogMitraModal.close()
		end
	end)

	local frame = Instance.new("Frame")
	frame.Name = "KatalogMitraModal"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(0.92, 0, 0.88, 0)
	frame.BackgroundColor3 = C.Surface
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Visible = false
	frame.ZIndex = 35
	frame.Parent = root
	local szLim = Instance.new("UISizeConstraint")
	szLim.MaxSize = Vector2.new(900, 560)
	szLim.MinSize = Vector2.new(320, 280)
	szLim.Parent = frame
	Theme.addCorner(frame, 14)
	Theme.addStroke(frame, C.PrimaryDark, 2.5)
	modalFrame = frame

	local hdr = Instance.new("Frame")
	hdr.Size = UDim2.new(1, 0, 0, 54)
	hdr.BackgroundColor3 = C.PrimaryDark
	hdr.BorderSizePixel = 0
	hdr.Parent = frame
	Theme.addCorner(hdr, 14)

	local hTitle = makeLabel(hdr, "HeaderTitle", F.Heading, 19, C.Gold)
	hTitle.Position = UDim2.fromOffset(16, 6)
	hTitle.Size = UDim2.new(1, -110, 0, 24)
	hTitle.Text = "Katalog Mitra Loket & Apresiasi"

	local hSub = makeLabel(hdr, "HeaderSub", F.SemiBold, 12, C.PrimarySoft)
	hSub.Position = UDim2.fromOffset(16, 28)
	hSub.Size = UDim2.new(1, -110, 0, 20)
	hSub.Text = "Harga menyesuaikan wilayah akun Roblox kamu secara otomatis."

	local closeBtn = Theme.createButton({
		Name = "CloseKatalogBtn",
		Text = "Tutup",
		Parent = hdr,
		BgColor = C.SurfaceWhite,
		TextColor = C.PrimaryDark,
		Size = UDim2.fromOffset(78, 40),
		Position = UDim2.new(1, -8, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		TextSize = 14,
	})
	closeBtn.Activated:Connect(KatalogMitraModal.close)

	local tabRow = Instance.new("ScrollingFrame")
	tabRow.Position = UDim2.fromOffset(12, 62)
	tabRow.Size = UDim2.new(1, -24, 0, 44)
	tabRow.BackgroundTransparency = 1
	tabRow.BorderSizePixel = 0
	tabRow.ScrollBarThickness = 2
	tabRow.ScrollingDirection = Enum.ScrollingDirection.X
	tabRow.AutomaticCanvasSize = Enum.AutomaticSize.X
	tabRow.CanvasSize = UDim2.new(0, 0, 0, 0)
	tabRow.Parent = frame
	local tLay = Instance.new("UIListLayout")
	tLay.FillDirection = Enum.FillDirection.Horizontal
	tLay.Padding = UDim.new(0, 8)
	tLay.Parent = tabRow

	for idx, spec in ipairs(TABS) do
		local tb = Theme.createButton({
			Name = "Tab_" .. spec.id,
			Text = spec.label,
			Parent = tabRow,
			BgColor = C.SurfaceWhite,
			TextColor = C.TextMain,
			Size = UDim2.fromOffset(126, 40),
			TextSize = 13,
			Radius = 9,
		})
		tb.LayoutOrder = idx
		Theme.addStroke(tb, C.PrimaryDark, 1.5)
		tabBtns[spec.id] = tb
		tb.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			activeTab = spec.id
			closeConfirm()
			renderContent()
		end)
	end

	local notice = makeLabel(frame, "NoticeBanner", F.SemiBold, 13, C.PrimaryDark)
	notice.Position = UDim2.fromOffset(14, 110)
	notice.Size = UDim2.new(1, -28, 0, 32)
	notice.BackgroundTransparency = 0
	notice.BackgroundColor3 = C.GoldSoft
	notice.TextWrapped = true
	notice.TextXAlignment = Enum.TextXAlignment.Center
	Theme.addCorner(notice, 8)
	noticeBannerLbl = notice

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "OfferScroll"
	scroll.Position = UDim2.fromOffset(12, 148)
	scroll.Size = UDim2.new(1, -24, 1, -160)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.Parent = frame
	local sLay = Instance.new("UIListLayout")
	sLay.Padding = UDim.new(0, 10)
	sLay.SortOrder = Enum.SortOrder.LayoutOrder
	sLay.Parent = scroll
	scrollFrame = scroll

	-- Panel konfirmasi pra-beli (pemain selalu melihat apa yang dibeli, durasi asli, & harga sebelum checkout Roblox)
	local ov = Instance.new("Frame")
	ov.Name = "ConfirmOverlay"
	ov.Size = UDim2.fromScale(1, 1)
	ov.BackgroundColor3 = C.OverlayBackdrop
	ov.BackgroundTransparency = 0.28
	ov.Visible = false
	ov.Active = true
	ov.ZIndex = 40
	ov.Parent = frame
	Theme.addCorner(ov, 14)
	confirmOverlay = ov

	local cCard = Instance.new("Frame")
	cCard.AnchorPoint = Vector2.new(0.5, 0.5)
	cCard.Position = UDim2.fromScale(0.5, 0.5)
	cCard.Size = UDim2.new(0.88, 0, 0, 250)
	cCard.BackgroundColor3 = C.SurfaceWhite
	cCard.BorderSizePixel = 0
	cCard.ZIndex = 41
	cCard.Parent = ov
	local cLim = Instance.new("UISizeConstraint")
	cLim.MaxSize = Vector2.new(460, 260)
	cLim.Parent = cCard
	Theme.addCorner(cCard, 14)
	Theme.addStroke(cCard, C.PrimaryDark, 2.5)
	Theme.addPadding(cCard, 16, 16, 18, 18)

	local ct = makeLabel(cCard, "CTitle", F.Heading, 18, C.PrimaryDark)
	ct.Size = UDim2.new(1, 0, 0, 28)
	ct.ZIndex = 42
	confirmTitleLbl = ct

	local cd = makeLabel(cCard, "CDesc", F.Body, 14, C.TextMain)
	cd.Position = UDim2.fromOffset(0, 34)
	cd.Size = UDim2.new(1, 0, 0, 62)
	cd.TextWrapped = true
	cd.TextYAlignment = Enum.TextYAlignment.Top
	cd.ZIndex = 42
	confirmDescLbl = cd

	local ctm = makeLabel(cCard, "CTime", F.SemiBold, 13, C.GoldText)
	ctm.Position = UDim2.fromOffset(0, 102)
	ctm.Size = UDim2.new(1, 0, 0, 38)
	ctm.TextWrapped = true
	ctm.ZIndex = 42
	confirmTimeLbl = ctm

	local cp = makeLabel(cCard, "CPrice", Enum.Font.GothamBlack, 18, C.PrimaryDark)
	cp.Position = UDim2.fromOffset(0, 144)
	cp.Size = UDim2.new(1, 0, 0, 28)
	cp.ZIndex = 42
	confirmPriceLbl = cp

	local cancelBtn = Theme.createButton({
		Name = "CancelConfirmBtn",
		Text = "Batal",
		Parent = cCard,
		BgColor = C.SurfaceSubtle,
		TextColor = C.TextMain,
		Size = UDim2.new(0.38, -6, 0, 44),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		TextSize = 15,
	})
	cancelBtn.ZIndex = 42
	cancelBtn.Activated:Connect(closeConfirm)

	local buyNowBtn = Theme.createButton({
		Name = "ConfirmBuyBtn",
		Text = "Konfirmasi Beli",
		Parent = cCard,
		BgColor = C.Gold,
		TextColor = C.TextMain,
		Size = UDim2.new(0.62, -6, 0, 44),
		Position = UDim2.new(1, 0, 1, 0),
		AnchorPoint = Vector2.new(1, 1),
		TextSize = 15,
	})
	buyNowBtn.ZIndex = 42
	confirmBuyBtn = buyNowBtn
	buyNowBtn.Activated:Connect(function()
		local key = pendingConfirmKey
		closeConfirm()
		if key then
			MonetizationController.requestPurchase(key)
		end
	end)

	MonetizationController.setOpenCatalogHandler(function(tab, surface)
		KatalogMitraModal.open(tab, surface)
	end)
	MonetizationController.onStateChanged(function()
		if isOpen then
			renderContent()
		end
	end)
	MonetizationController.onPricesUpdated(function()
		if isOpen then
			renderContent()
		end
	end)
	mainGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if isOpen then
			renderContent()
		end
	end)
	UserInputService.InputBegan:Connect(function(inp, processed)
		if processed or UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
			return
		end
		if isOpen and (inp.KeyCode == Enum.KeyCode.Escape or inp.KeyCode == Enum.KeyCode.ButtonB) then
			if confirmOverlay and confirmOverlay.Visible then
				closeConfirm()
			else
				KatalogMitraModal.close()
			end
		end
	end)
end

return KatalogMitraModal
