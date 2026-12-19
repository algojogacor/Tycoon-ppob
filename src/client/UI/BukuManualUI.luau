--!strict
-- BukuManualUI.luau
-- Hamparan Buku Catatan & Panduan Fisik Kios Paman Hendra (2 halaman krem terbuka dengan jahitan tengah):
-- - Font tulisan tangan asli:
--   * Enum.Font.PermanentMarker untuk lakban sampul "BUKU CATATAN LOKET - HENDRA" & kata penting dilingkari spidol/pulpen.
--   * Enum.Font.PatrickHand (18-21px) untuk tulisan buku catatan rapi di atas kertas bergaris.
--   * Enum.Font.IndieFlower (17-18px) untuk coretan pinggir & koreksi tangan Paman Hendra.
-- - Elemen write-by-code (digambar lewat primitif Frame berotasi):
--   1. Garis bawah pulpen ganda miring (-1.4 deg / +0.8 deg) di bawah judul halaman.
--   2. Lingkaran pulpen oval ganda tidak simetris (-2.6 deg / +3.1 deg) pada kata kunci penting.
--   3. Kata salah tulis yang dicoret dua goresan pulpen miring lalu dikoreksi di sebelahnya.
--   4. Panah margin rakitan 4 segmen garis tangan menuju kotak catatan Paman Hendra.
--   5. Jejak tipis lingkaran cangkir kopi Bu Tini di sudut halaman kertas krem.
-- DisplayOrder = 58 (>= 55 sesuai kontrak @tangan #147) sehingga tampil mulus di atas CashierView maupun saat berdiri.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local ManualBookConfig = require(ReplicatedStorage.Shared.Config.ManualBookConfig)
local AudioController = require(script.Parent.Parent.AudioController)
local HUDController = require(script.Parent.HUDController)
local Theme = require(script.Parent.Theme)

local BukuManualUI = {}

local C = Theme.Colors
local F = Theme.Fonts
local player = Players.LocalPlayer

local FONT_MARKER = Enum.Font.PermanentMarker
local FONT_NEAT_HAND = Enum.Font.PatrickHand
local FONT_SCRIBBLE = Enum.Font.IndieFlower

local PAPER_CREAM = Color3.fromRGB(252, 246, 228)
local PAPER_INSERT = Color3.fromRGB(238, 247, 253)
local COVER_CLOTH = Color3.fromRGB(32, 62, 48)
local COVER_TRIM = Color3.fromRGB(214, 172, 68)
local MASKING_TAPE = Color3.fromRGB(241, 227, 184)
local MASKING_TAPE_EDGE = Color3.fromRGB(198, 178, 128)
local MARKER_BLACK = Color3.fromRGB(26, 28, 26)
local SPINE_DARK = Color3.fromRGB(22, 44, 34)
local STITCH_CREAM = Color3.fromRGB(238, 226, 194)
local MARGIN_RED_LINE = Color3.fromRGB(218, 134, 128)
local RULE_LINE_COLOR = Color3.fromRGB(218, 214, 192)
local INK_BLUE = Color3.fromRGB(22, 64, 154)
local INK_BLUE_BG = Color3.fromRGB(239, 244, 252)
local INK_RED = Color3.fromRGB(168, 30, 24)
local INK_RED_BG = Color3.fromRGB(253, 240, 236)
local INK_DARK_PEN = Color3.fromRGB(32, 42, 48)
local COFFEE_STAIN = Color3.fromRGB(142, 94, 48)
local CLIP_SILVER = Color3.fromRGB(172, 184, 196)

local bookGui: ScreenGui? = nil
local backdropBtn: TextButton? = nil
local coverFrame: Frame? = nil
local chapterSubLbl: TextLabel? = nil
local leftPageFrame: Frame? = nil
local rightPageFrame: Frame? = nil
local leftScroll: ScrollingFrame? = nil
local rightScroll: ScrollingFrame? = nil
local leftCoffeeNode: Frame? = nil
local rightCoffeeNode: Frame? = nil
local insertClipBadge: Frame? = nil
local insertClipLbl: TextLabel? = nil
local tabButtons: { [string]: TextButton } = {}

local isOpenFlag = false
local ownedConversationLock = false
local activeSectionId = ManualBookConfig.Sections[1].id
local inputConn: RBXScriptConnection? = nil

local function rot(deg: number): number
	return if GuiService.ReducedMotionEnabled then 0 else deg
end

local function makeLabel(parent: Instance, name: string, font: Enum.Font, size: number, color: Color3): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.BackgroundTransparency = 1
	lbl.Font = font
	lbl.TextSize = size
	lbl.TextColor3 = color
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.AutoLocalize = false
	lbl.RichText = false
	lbl.Text = ""
	lbl.Parent = parent
	return lbl
end

local function isCompactBook(): boolean
	if coverFrame and coverFrame:GetAttribute("Compact") == true then
		return true
	end
	if bookGui then
		local sz = bookGui.AbsoluteSize
		return sz.X < 940 or sz.Y < 500
	end
	return false
end

-- ============================================================================
-- ELEMEN WRITE-BY-CODE (Primitif UI Berotasi Gaya Goresan Tangan)
-- ============================================================================

-- 1. Garis bawah pulpen ganda agak miring (-1.4 deg & +0.8 deg)
local function drawDoublePenUnderline(parent: Instance, inkColor: Color3, yOffset: number): Frame
	local wrap = Instance.new("Frame")
	wrap.Name = "DoublePenUnderline"
	wrap.BackgroundTransparency = 1
	wrap.Position = UDim2.fromOffset(0, yOffset)
	wrap.Size = UDim2.new(1, -8, 0, 8)
	wrap.Parent = parent

	local line1 = Instance.new("Frame")
	line1.Name = "PenStroke1"
	line1.Position = UDim2.fromOffset(0, 1)
	line1.Size = UDim2.new(0.94, 0, 0, 2)
	line1.BackgroundColor3 = inkColor
	line1.BackgroundTransparency = 0.12
	line1.BorderSizePixel = 0
	line1.Rotation = rot(-1.4)
	line1.Parent = wrap
	Theme.addCorner(line1, 1)

	local line2 = Instance.new("Frame")
	line2.Name = "PenStroke2"
	line2.Position = UDim2.fromOffset(6, 5)
	line2.Size = UDim2.new(0.82, 0, 0, 2)
	line2.BackgroundColor3 = inkColor
	line2.BackgroundTransparency = 0.28
	line2.BorderSizePixel = 0
	line2.Rotation = rot(0.8)
	line2.Parent = wrap
	Theme.addCorner(line2, 1)

	return wrap
end

-- 2. Lingkaran pulpen oval ganda tidak simetris pada kata penting
local function drawAsymmetricPenOval(parent: Instance, text: string, inkColor: Color3, layoutOrder: number): Frame
	local badge = Instance.new("Frame")
	badge.Name = "AsymmetricPenOval"
	badge.BackgroundTransparency = 1
	badge.Size = UDim2.fromOffset(138, 30)
	badge.LayoutOrder = layoutOrder
	badge.Parent = parent

	local loopA = Instance.new("Frame")
	loopA.Name = "OvalLoopA"
	loopA.Size = UDim2.new(1, -4, 1, -4)
	loopA.Position = UDim2.fromOffset(2, 2)
	loopA.BackgroundTransparency = 1
	loopA.Rotation = rot(-2.6)
	loopA.Parent = badge
	local cA = Instance.new("UICorner")
	cA.CornerRadius = UDim.new(1, 0)
	cA.Parent = loopA
	local sA = Instance.new("UIStroke")
	sA.Color = inkColor
	sA.Thickness = 1.8
	sA.Transparency = 0.08
	sA.Parent = loopA

	local loopB = Instance.new("Frame")
	loopB.Name = "OvalLoopB"
	loopB.Size = UDim2.new(1, -6, 1, -6)
	loopB.Position = UDim2.fromOffset(4, 2)
	loopB.BackgroundTransparency = 1
	loopB.Rotation = rot(3.1)
	loopB.Parent = badge
	local cB = Instance.new("UICorner")
	cB.CornerRadius = UDim.new(1, 0)
	cB.Parent = loopB
	local sB = Instance.new("UIStroke")
	sB.Color = inkColor
	sB.Thickness = 1.3
	sB.Transparency = 0.32
	sB.Parent = loopB

	local txt = makeLabel(badge, "CircledWord", FONT_MARKER, 14, inkColor)
	txt.Size = UDim2.fromScale(1, 1)
	txt.TextXAlignment = Enum.TextXAlignment.Center
	txt.TextYAlignment = Enum.TextYAlignment.Center
	txt.Rotation = rot(-1.2)
	txt.Text = text

	return badge
end

-- 3. Kata salah tulis yang dicoret 2 garis pulpen miring lalu dikoreksi di sebelahnya
local function drawStrikeCorrectionRow(
	parent: Instance,
	corr: ManualBookConfig.StrikeCorrection,
	layoutOrder: number
): Frame
	local inkColor = if corr.ink == "red" then INK_RED else INK_BLUE

	local row = Instance.new("Frame")
	row.Name = "CrossedOutCorrection"
	row.Size = UDim2.new(1, 0, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundTransparency = 1
	row.LayoutOrder = layoutOrder
	row.Parent = parent

	local flow = Instance.new("UIListLayout")
	flow.FillDirection = Enum.FillDirection.Horizontal
	flow.Wraps = true
	flow.VerticalAlignment = Enum.VerticalAlignment.Center
	flow.SortOrder = Enum.SortOrder.LayoutOrder
	flow.Padding = UDim.new(0, 6)
	flow.Parent = row

	local pref = makeLabel(row, "Prefix", FONT_SCRIBBLE, 16, INK_DARK_PEN)
	pref.Size = UDim2.fromOffset(0, 24)
	pref.AutomaticSize = Enum.AutomaticSize.X
	pref.TextTruncate = Enum.TextTruncate.None
	pref.TextYAlignment = Enum.TextYAlignment.Center
	pref.LayoutOrder = 1
	pref.Text = corr.prefix

	local wrongWrap = Instance.new("Frame")
	wrongWrap.Name = "CrossedOutWord"
	wrongWrap.Size = UDim2.fromOffset(0, 24)
	wrongWrap.AutomaticSize = Enum.AutomaticSize.X
	wrongWrap.BackgroundTransparency = 1
	wrongWrap.LayoutOrder = 2
	wrongWrap.Parent = row

	local wrongLbl = makeLabel(wrongWrap, "WrongText", FONT_SCRIBBLE, 16, Color3.fromRGB(112, 106, 96))
	wrongLbl.Size = UDim2.fromOffset(0, 24)
	wrongLbl.AutomaticSize = Enum.AutomaticSize.X
	wrongLbl.TextTruncate = Enum.TextTruncate.None
	wrongLbl.TextYAlignment = Enum.TextYAlignment.Center
	wrongLbl.Text = " " .. corr.wrongText .. " "

	-- Dua goresan pulpen mencoret kata yang salah tulis
	local strike1 = Instance.new("Frame")
	strike1.Name = "PenScratch1"
	strike1.AnchorPoint = Vector2.new(0.5, 0.5)
	strike1.Position = UDim2.fromScale(0.5, 0.50)
	strike1.Size = UDim2.new(1, 4, 0, 2)
	strike1.BackgroundColor3 = inkColor
	strike1.BorderSizePixel = 0
	strike1.Rotation = rot(-3.4)
	strike1.ZIndex = 3
	strike1.Parent = wrongWrap

	local strike2 = Instance.new("Frame")
	strike2.Name = "PenScratch2"
	strike2.AnchorPoint = Vector2.new(0.5, 0.5)
	strike2.Position = UDim2.fromScale(0.5, 0.58)
	strike2.Size = UDim2.new(0.94, 2, 0, 2)
	strike2.BackgroundColor3 = inkColor
	strike2.BackgroundTransparency = 0.22
	strike2.BorderSizePixel = 0
	strike2.Rotation = rot(2.2)
	strike2.ZIndex = 3
	strike2.Parent = wrongWrap

	local rightWrap = Instance.new("Frame")
	rightWrap.Name = "CorrectedWordWrap"
	rightWrap.Size = UDim2.fromOffset(0, 26)
	rightWrap.AutomaticSize = Enum.AutomaticSize.X
	rightWrap.BackgroundTransparency = 1
	rightWrap.LayoutOrder = 3
	rightWrap.Parent = row

	local rightLbl = makeLabel(rightWrap, "RightText", FONT_SCRIBBLE, 17, inkColor)
	rightLbl.Size = UDim2.fromOffset(0, 24)
	rightLbl.AutomaticSize = Enum.AutomaticSize.X
	rightLbl.TextTruncate = Enum.TextTruncate.None
	rightLbl.TextYAlignment = Enum.TextYAlignment.Center
	rightLbl.Text = corr.rightText

	local corrLine = Instance.new("Frame")
	corrLine.Name = "CorrectionUnderline"
	corrLine.Position = UDim2.new(0, 0, 1, -3)
	corrLine.Size = UDim2.new(1, 0, 0, 2)
	corrLine.BackgroundColor3 = inkColor
	corrLine.BackgroundTransparency = 0.25
	corrLine.BorderSizePixel = 0
	corrLine.Rotation = rot(-1.1)
	corrLine.Parent = rightWrap

	return row
end

-- 4. Panah margin buatan 4 segmen garis tangan menunjuk ke catatan pinggir Paman Hendra
local function drawHandMarginArrow(parent: Instance, inkColor: Color3, layoutOrder: number): Frame
	local box = Instance.new("Frame")
	box.Name = "HandDrawnArrow"
	box.Size = UDim2.new(1, 0, 0, 22)
	box.BackgroundTransparency = 1
	box.LayoutOrder = layoutOrder
	box.Parent = parent

	local seg1 = Instance.new("Frame")
	seg1.Name = "Shaft1"
	seg1.Position = UDim2.fromOffset(16, 2)
	seg1.Size = UDim2.fromOffset(2, 11)
	seg1.BackgroundColor3 = inkColor
	seg1.BorderSizePixel = 0
	seg1.Rotation = rot(-10)
	seg1.Parent = box

	local seg2 = Instance.new("Frame")
	seg2.Name = "Shaft2"
	seg2.Position = UDim2.fromOffset(20, 11)
	seg2.Size = UDim2.fromOffset(14, 2)
	seg2.BackgroundColor3 = inkColor
	seg2.BorderSizePixel = 0
	seg2.Rotation = rot(14)
	seg2.Parent = box

	local headA = Instance.new("Frame")
	headA.Name = "ArrowNibA"
	headA.Position = UDim2.fromOffset(27, 10)
	headA.Size = UDim2.fromOffset(8, 2)
	headA.BackgroundColor3 = inkColor
	headA.BorderSizePixel = 0
	headA.Rotation = rot(36)
	headA.Parent = box

	local headB = Instance.new("Frame")
	headB.Name = "ArrowNibB"
	headB.Position = UDim2.fromOffset(27, 15)
	headB.Size = UDim2.fromOffset(8, 2)
	headB.BackgroundColor3 = inkColor
	headB.BorderSizePixel = 0
	headB.Rotation = rot(-28)
	headB.Parent = box

	return box
end

-- 5. Jejak tipis lingkaran gelas kopi Bu Tini di sudut halaman krem
local function createCoffeeMugStain(pageLeaf: Frame): Frame
	local stain = Instance.new("Frame")
	stain.Name = "CoffeeMugStain"
	stain.Size = UDim2.fromOffset(68, 66)
	stain.BackgroundTransparency = 1
	stain.Visible = false
	stain.ZIndex = 1
	stain.Parent = pageLeaf

	local ringOuter = Instance.new("Frame")
	ringOuter.Name = "RingOuter"
	ringOuter.Size = UDim2.fromOffset(64, 60)
	ringOuter.Position = UDim2.fromOffset(2, 3)
	ringOuter.BackgroundTransparency = 1
	ringOuter.Rotation = rot(-14)
	ringOuter.Parent = stain
	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(1, 0)
	c1.Parent = ringOuter
	local s1 = Instance.new("UIStroke")
	s1.Color = COFFEE_STAIN
	s1.Thickness = 2.4
	s1.Transparency = 0.80
	s1.Parent = ringOuter

	local ringInner = Instance.new("Frame")
	ringInner.Name = "RingInner"
	ringInner.Size = UDim2.fromOffset(58, 55)
	ringInner.Position = UDim2.fromOffset(6, 5)
	ringInner.BackgroundTransparency = 1
	ringInner.Rotation = rot(19)
	ringInner.Parent = stain
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(1, 0)
	c2.Parent = ringInner
	local s2 = Instance.new("UIStroke")
	s2.Color = COFFEE_STAIN
	s2.Thickness = 1.4
	s2.Transparency = 0.86
	s2.Parent = ringInner

	local drop1 = Instance.new("Frame")
	drop1.Name = "CoffeeDrop1"
	drop1.Size = UDim2.fromOffset(6, 5)
	drop1.Position = UDim2.fromOffset(62, 46)
	drop1.BackgroundColor3 = COFFEE_STAIN
	drop1.BackgroundTransparency = 0.78
	drop1.BorderSizePixel = 0
	drop1.Parent = stain
	Theme.addCorner(drop1, 3)

	local drop2 = Instance.new("Frame")
	drop2.Name = "CoffeeDrop2"
	drop2.Size = UDim2.fromOffset(4, 4)
	drop2.Position = UDim2.fromOffset(56, 57)
	drop2.BackgroundColor3 = COFFEE_STAIN
	drop2.BackgroundTransparency = 0.82
	drop2.BorderSizePixel = 0
	drop2.Parent = stain
	Theme.addCorner(drop2, 2)

	return stain
end

local function positionCoffeeStain(stain: Frame?, mode: string?, isInsert: boolean?)
	if not stain then
		return
	end
	if isInsert == true or mode == nil or mode == "" then
		stain.Visible = false
		return
	end
	stain.Visible = true
	if mode == "bottom_left" then
		stain.AnchorPoint = Vector2.new(0, 1)
		stain.Position = UDim2.new(0, 14, 1, -8)
	elseif mode == "bottom_right" then
		stain.AnchorPoint = Vector2.new(1, 1)
		stain.Position = UDim2.new(1, -10, 1, -8)
	else
		stain.AnchorPoint = Vector2.new(1, 0)
		stain.Position = UDim2.new(1, -10, 0, 8)
	end
end

-- ============================================================================
-- PERAKITAN ISI HALAMAN BUKU TULIS
-- ============================================================================
local function clearChildrenKeepLayout(container: ScrollingFrame)
	for _, ch in ipairs(container:GetChildren()) do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then
			ch:Destroy()
		end
	end
end

local function populatePage(
	scroll: ScrollingFrame,
	pageTitle: string,
	pageSubtitle: string,
	entries: { ManualBookConfig.BookEntry },
	marginNote: ManualBookConfig.MarginNote?,
	noteTiltDeg: number
)
	clearChildrenKeepLayout(scroll)
	scroll.CanvasPosition = Vector2.zero
	local compact = isCompactBook()
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	local headBlock = Instance.new("Frame")
	headBlock.Name = "PageHeader"
	headBlock.Size = UDim2.new(1, 0, 0, if compact then 48 else 54)
	headBlock.BackgroundTransparency = 1
	headBlock.LayoutOrder = nextOrder()
	headBlock.Parent = scroll

	local titleLbl = makeLabel(headBlock, "Title", FONT_NEAT_HAND, if compact then 19 else 21, C.PrimaryDark)
	titleLbl.Size = UDim2.new(1, 0, 0, 23)
	titleLbl.Text = pageTitle

	local subLbl = makeLabel(headBlock, "Subtitle", FONT_SCRIBBLE, 15, C.GoldText)
	subLbl.Position = UDim2.fromOffset(0, 22)
	subLbl.Size = UDim2.new(1, 0, 0, 19)
	subLbl.Text = pageSubtitle

	drawDoublePenUnderline(headBlock, INK_BLUE, if compact then 40 else 44)

	for idx, entry in ipairs(entries) do
		local entryBox = Instance.new("Frame")
		entryBox.Name = "Entry_" .. tostring(idx)
		entryBox.Size = UDim2.new(1, 0, 0, 0)
		entryBox.AutomaticSize = Enum.AutomaticSize.Y
		entryBox.BackgroundTransparency = 1
		entryBox.LayoutOrder = nextOrder()
		entryBox.Parent = scroll

		local eLayout = Instance.new("UIListLayout")
		eLayout.FillDirection = Enum.FillDirection.Vertical
		eLayout.SortOrder = Enum.SortOrder.LayoutOrder
		eLayout.Padding = UDim.new(0, 4)
		eLayout.Parent = entryBox

		local hLbl = makeLabel(entryBox, "Heading", FONT_NEAT_HAND, if compact then 18 else 19, C.PrimaryDark)
		hLbl.Size = UDim2.new(1, 0, 0, 0)
		hLbl.AutomaticSize = Enum.AutomaticSize.Y
		hLbl.TextWrapped = true
		hLbl.TextTruncate = Enum.TextTruncate.None
		hLbl.LayoutOrder = 1
		hLbl.Text = entry.heading

		local bLbl = makeLabel(entryBox, "Body", FONT_NEAT_HAND, if compact then 17 else 18, INK_DARK_PEN)
		bLbl.Size = UDim2.new(1, 0, 0, 0)
		bLbl.AutomaticSize = Enum.AutomaticSize.Y
		bLbl.TextWrapped = true
		bLbl.TextTruncate = Enum.TextTruncate.None
		bLbl.LayoutOrder = 2
		bLbl.Text = entry.body

		if entry.correction then
			drawStrikeCorrectionRow(entryBox, entry.correction, 3)
		end

		if entry.circledKeyword and entry.circledKeyword ~= "" then
			drawAsymmetricPenOval(entryBox, entry.circledKeyword, INK_RED, 4)
		end

		local sep = Instance.new("Frame")
		sep.Name = "RuledLine"
		sep.Size = UDim2.new(1, 0, 0, 1)
		sep.BackgroundColor3 = RULE_LINE_COLOR
		sep.BorderSizePixel = 0
		sep.LayoutOrder = 5
		sep.Parent = entryBox
	end

	if marginNote then
		local isRed = marginNote.ink == "red"
		local inkColor = if isRed then INK_RED else INK_BLUE
		local noteBg = if isRed then INK_RED_BG else INK_BLUE_BG

		-- Panah margin rakitan segmen garis tangan menunjuk ke catatan Paman
		drawHandMarginArrow(scroll, inkColor, nextOrder())

		local noteWrap = Instance.new("Frame")
		noteWrap.Name = "PamanMarginNote"
		noteWrap.Size = UDim2.new(1, -6, 0, 0)
		noteWrap.AutomaticSize = Enum.AutomaticSize.Y
		noteWrap.BackgroundColor3 = noteBg
		noteWrap.BorderSizePixel = 0
		noteWrap.Rotation = rot(noteTiltDeg)
		noteWrap.LayoutOrder = nextOrder()
		noteWrap.Parent = scroll
		Theme.addCorner(noteWrap, 8)
		Theme.addStroke(noteWrap, inkColor, 1.6)
		Theme.addPadding(noteWrap, 7, 8, 10, 10)

		local nLayout = Instance.new("UIListLayout")
		nLayout.FillDirection = Enum.FillDirection.Vertical
		nLayout.SortOrder = Enum.SortOrder.LayoutOrder
		nLayout.Padding = UDim.new(0, 4)
		nLayout.Parent = noteWrap

		local headRow = Instance.new("Frame")
		headRow.Name = "NoteHeaderRow"
		headRow.Size = UDim2.new(1, 0, 0, 0)
		headRow.AutomaticSize = Enum.AutomaticSize.Y
		headRow.BackgroundTransparency = 1
		headRow.LayoutOrder = 1
		headRow.Parent = noteWrap

		local hFlow = Instance.new("UIListLayout")
		hFlow.FillDirection = Enum.FillDirection.Horizontal
		hFlow.Wraps = true
		hFlow.VerticalAlignment = Enum.VerticalAlignment.Center
		hFlow.SortOrder = Enum.SortOrder.LayoutOrder
		hFlow.Padding = UDim.new(0, 8)
		hFlow.Parent = headRow

		local authorLbl = makeLabel(
			headRow,
			"Author",
			if isRed then FONT_MARKER else FONT_SCRIBBLE,
			if isRed then 14 else 16,
			inkColor
		)
		authorLbl.Size = UDim2.fromOffset(0, 24)
		authorLbl.AutomaticSize = Enum.AutomaticSize.X
		authorLbl.TextTruncate = Enum.TextTruncate.None
		authorLbl.TextYAlignment = Enum.TextYAlignment.Center
		authorLbl.LayoutOrder = 1
		authorLbl.Text = marginNote.author .. ":"

		if marginNote.circledStamp and marginNote.circledStamp ~= "" then
			drawAsymmetricPenOval(headRow, marginNote.circledStamp, inkColor, 2)
		end

		local noteBody = makeLabel(noteWrap, "HandwritingText", FONT_SCRIBBLE, if compact then 17 else 18, inkColor)
		noteBody.Size = UDim2.new(1, 0, 0, 0)
		noteBody.AutomaticSize = Enum.AutomaticSize.Y
		noteBody.TextWrapped = true
		noteBody.TextTruncate = Enum.TextTruncate.None
		noteBody.LayoutOrder = 2
		noteBody.Text = marginNote.text
	end
end

local function renderActiveSection()
	local sec = ManualBookConfig.getSection(activeSectionId)
	activeSectionId = sec.id

	for id, btn in pairs(tabButtons) do
		local selected = (id == activeSectionId)
		local secDef = ManualBookConfig.SectionById[id]
		local isIns = secDef ~= nil and secDef.isInsert == true
		if selected then
			btn.BackgroundColor3 = if isIns then Color3.fromRGB(214, 236, 250) else PAPER_CREAM
			btn.TextColor3 = if isIns then INK_BLUE else C.PrimaryDark
		else
			btn.BackgroundColor3 = if isIns then Color3.fromRGB(48, 86, 104) else Color3.fromRGB(46, 82, 64)
			btn.TextColor3 = C.TextInverse
		end
	end

	if chapterSubLbl then
		chapterSubLbl.Text = sec.chapterTitle
	end

	local pageColor = if sec.isInsert then PAPER_INSERT else PAPER_CREAM
	if leftPageFrame then
		leftPageFrame.BackgroundColor3 = pageColor
	end
	if rightPageFrame then
		rightPageFrame.BackgroundColor3 = pageColor
	end
	positionCoffeeStain(leftCoffeeNode, sec.spread.leftCoffeeStain, sec.isInsert)
	positionCoffeeStain(rightCoffeeNode, sec.spread.rightCoffeeStain, sec.isInsert)

	if insertClipBadge and insertClipLbl then
		insertClipBadge.Visible = sec.isInsert == true
		insertClipLbl.Text = sec.insertLabel or "KERTAS SISIPAN"
	end

	if leftScroll then
		populatePage(
			leftScroll,
			sec.spread.leftTitle,
			sec.spread.leftSubtitle,
			sec.spread.leftEntries,
			sec.spread.leftMarginNote,
			-1.1
		)
	end
	if rightScroll then
		populatePage(
			rightScroll,
			sec.spread.rightTitle,
			sec.spread.rightSubtitle,
			sec.spread.rightEntries,
			sec.spread.rightMarginNote,
			1.1
		)
	end
end

local function createPageLeaf(parent: Instance, name: string, isRight: boolean): (Frame, ScrollingFrame, Frame)
	local leaf = Instance.new("Frame")
	leaf.Name = name
	leaf.BackgroundColor3 = PAPER_CREAM
	leaf.BorderSizePixel = 0
	leaf.ClipsDescendants = true
	leaf.Size = UDim2.new(0.5, -15, 1, -14)
	if isRight then
		leaf.AnchorPoint = Vector2.new(1, 0)
		leaf.Position = UDim2.new(1, -10, 0, 7)
	else
		leaf.Position = UDim2.fromOffset(10, 7)
	end
	leaf.Parent = parent
	Theme.addCorner(leaf, 8)
	Theme.addStroke(leaf, Color3.fromRGB(194, 182, 152), 1.3)

	-- Garis margin vertikal merah khas buku tulis bergaris Indonesia
	local marginLine = Instance.new("Frame")
	marginLine.Name = "MarginLine"
	marginLine.Size = UDim2.new(0, 2, 1, -12)
	marginLine.Position = UDim2.fromOffset(10, 6)
	marginLine.BackgroundColor3 = MARGIN_RED_LINE
	marginLine.BackgroundTransparency = 0.35
	marginLine.BorderSizePixel = 0
	marginLine.ZIndex = 1
	marginLine.Parent = leaf

	local coffee = createCoffeeMugStain(leaf)

	local sc = Instance.new("ScrollingFrame")
	sc.Name = "PageScroll"
	sc.BackgroundTransparency = 1
	sc.BorderSizePixel = 0
	sc.Position = UDim2.fromOffset(16, 6)
	sc.Size = UDim2.new(1, -20, 1, -12)
	sc.ScrollingDirection = Enum.ScrollingDirection.Y
	sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sc.CanvasSize = UDim2.fromOffset(0, 0)
	sc.ScrollBarThickness = 5
	sc.ScrollBarImageColor3 = C.BorderStrong
	sc.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	sc.ZIndex = 2
	sc.Parent = leaf
	Theme.addPadding(sc, 2, 10, 2, 6)

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = sc

	return leaf, sc, coffee
end

local function ensureBuilt()
	if bookGui and coverFrame then
		return
	end
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local sg = Instance.new("ScreenGui")
	sg.Name = "PPOB_BukuManualGui"
	sg.ResetOnSpawn = false
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	-- Di atas CashierView (DisplayOrder 42) sesuai kontrak @tangan (#147: >= 55) agar buku fisik di meja terbuka di atas HUD kursi
	sg.DisplayOrder = 58
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Enabled = false
	sg.Parent = pg
	bookGui = sg

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "BukuManualBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = C.OverlayBackdrop
	backdrop.BackgroundTransparency = 0.42
	backdrop.BorderSizePixel = 0
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Active = true
	backdrop.Modal = false
	backdrop.ZIndex = 1
	backdrop.Parent = sg
	backdropBtn = backdrop
	backdrop.Activated:Connect(function()
		BukuManualUI.close()
	end)

	local cover = Instance.new("Frame")
	cover.Name = "BukuManualCover"
	cover.AnchorPoint = Vector2.new(0.5, 0.5)
	cover.Position = UDim2.fromScale(0.5, 0.5)
	cover.BackgroundColor3 = COVER_CLOTH
	cover.BorderSizePixel = 0
	cover.Active = true
	cover.ZIndex = 2
	cover.Parent = sg
	Theme.attachModalScale(cover, { baseWidth = 860, baseHeight = 472 })
	Theme.addCorner(cover, 14)
	Theme.addStroke(cover, COVER_TRIM, 2.2)
	coverFrame = cover

	-- Label lakban kertas tempel bertuliskan spidol PermanentMarker: "BUKU CATATAN LOKET - HENDRA"
	local tapeStrip = Instance.new("Frame")
	tapeStrip.Name = "MaskingTapeLabel"
	tapeStrip.Position = UDim2.fromOffset(12, 5)
	tapeStrip.Size = UDim2.fromOffset(286, 26)
	tapeStrip.BackgroundColor3 = MASKING_TAPE
	tapeStrip.BorderSizePixel = 0
	tapeStrip.Rotation = rot(-0.8)
	tapeStrip.Parent = cover
	Theme.addCorner(tapeStrip, 4)
	Theme.addStroke(tapeStrip, MASKING_TAPE_EDGE, 1.3)

	local tapeTxt = makeLabel(tapeStrip, "MarkerTitle", FONT_MARKER, 15, MARKER_BLACK)
	tapeTxt.Size = UDim2.new(1, -12, 1, 0)
	tapeTxt.Position = UDim2.fromOffset(6, 0)
	tapeTxt.TextYAlignment = Enum.TextYAlignment.Center
	tapeTxt.Text = ManualBookConfig.BOOK_TAPE_LABEL

	local chSub = makeLabel(cover, "ChapterSub", FONT_NEAT_HAND, 16, PAPER_CREAM)
	chSub.Position = UDim2.fromOffset(308, 9)
	chSub.Size = UDim2.new(1, -408, 0, 22)
	chapterSubLbl = chSub

	local closeBtn = Theme.createButton({
		Name = "CloseBukuManualBtn",
		Text = "Tutup",
		Size = UDim2.fromOffset(82, 44),
		Position = UDim2.new(1, -10, 0, 4),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = COVER_TRIM,
		TextColor = C.TextMain,
		TextSize = 15,
		Radius = 10,
		Parent = cover,
	})
	Theme.addStroke(closeBtn, C.TextMain, 1.5)
	closeBtn.Activated:Connect(function()
		BukuManualUI.close()
	end)

	-- Deret pita pembatas bab (semua tombol >= 44px tinggi, muat penuh di Galaxy A16 667px)
	local tabRow = Instance.new("Frame")
	tabRow.Name = "BookmarkTabsRow"
	tabRow.BackgroundTransparency = 1
	tabRow.Position = UDim2.fromOffset(10, 48)
	tabRow.Size = UDim2.new(1, -20, 0, 44)
	tabRow.Parent = cover

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabRow

	local tabCount = math.max(1, #ManualBookConfig.Sections)
	local frac = 1 / tabCount
	for i, sec in ipairs(ManualBookConfig.Sections) do
		local tb = Theme.createButton({
			Name = "ManualTab_" .. sec.id,
			Text = sec.tabLabel,
			Size = UDim2.new(frac, -6, 0, 44),
			BgColor = Color3.fromRGB(46, 82, 64),
			TextColor = C.TextInverse,
			TextSize = 14,
			Radius = 8,
			LayoutOrder = i,
			Parent = tabRow,
		})
		tb.Font = FONT_NEAT_HAND
		tb.TextSize = 17
		Theme.addStroke(tb, COVER_TRIM, 1.2)
		tb.Activated:Connect(function()
			activeSectionId = sec.id
			AudioController.play("sfx_ui_click")
			renderActiveSection()
		end)
		tabButtons[sec.id] = tb
	end

	-- Area hamparan 2 halaman terbuka
	local spreadArea = Instance.new("Frame")
	spreadArea.Name = "OpenSpreadArea"
	spreadArea.BackgroundColor3 = SPINE_DARK
	spreadArea.BorderSizePixel = 0
	spreadArea.Position = UDim2.fromOffset(8, 96)
	spreadArea.Size = UDim2.new(1, -16, 1, -104)
	spreadArea.Parent = cover
	Theme.addCorner(spreadArea, 10)

	local lLeaf, lSc, lCoffee = createPageLeaf(spreadArea, "LeftPage", false)
	local rLeaf, rSc, rCoffee = createPageLeaf(spreadArea, "RightPage", true)
	leftPageFrame = lLeaf
	leftScroll = lSc
	leftCoffeeNode = lCoffee
	rightPageFrame = rLeaf
	rightScroll = rSc
	rightCoffeeNode = rCoffee

	-- Jahitan benang di punggung tengah buku
	local spine = Instance.new("Frame")
	spine.Name = "CenterSpine"
	spine.AnchorPoint = Vector2.new(0.5, 0)
	spine.Position = UDim2.new(0.5, 0, 0, 6)
	spine.Size = UDim2.new(0, 10, 1, -12)
	spine.BackgroundColor3 = SPINE_DARK
	spine.BorderSizePixel = 0
	spine.ZIndex = 4
	spine.Parent = spreadArea

	for sIdx = 1, 5 do
		local stitch = Instance.new("Frame")
		stitch.Name = "Stitch_" .. tostring(sIdx)
		stitch.AnchorPoint = Vector2.new(0.5, 0.5)
		stitch.Position = UDim2.new(0.5, 0, sIdx / 6, 0)
		stitch.Size = UDim2.fromOffset(3, 14)
		stitch.BackgroundColor3 = STITCH_CREAM
		stitch.BorderSizePixel = 0
		stitch.Parent = spine
		Theme.addCorner(stitch, 2)
	end

	-- Klip kertas logam untuk bab sisipan (`isInsert = true`)
	local clipBadge = Instance.new("Frame")
	clipBadge.Name = "PaperclipInsertBadge"
	clipBadge.AnchorPoint = Vector2.new(1, 0)
	clipBadge.Position = UDim2.new(1, -18, 0, 2)
	clipBadge.Size = UDim2.fromOffset(162, 22)
	clipBadge.BackgroundColor3 = CLIP_SILVER
	clipBadge.BorderSizePixel = 0
	clipBadge.Visible = false
	clipBadge.ZIndex = 5
	clipBadge.Parent = spreadArea
	Theme.addCorner(clipBadge, 6)
	Theme.addStroke(clipBadge, INK_BLUE, 1.2)
	insertClipBadge = clipBadge

	local clipTxt = makeLabel(clipBadge, "ClipLabel", F.Heading, 12, C.TextMain)
	clipTxt.Size = UDim2.fromScale(1, 1)
	clipTxt.TextXAlignment = Enum.TextXAlignment.Center
	clipTxt.TextYAlignment = Enum.TextYAlignment.Center
	insertClipLbl = clipTxt

	if not inputConn then
		inputConn = UserInputService.InputBegan:Connect(function(input: InputObject)
			if not isOpenFlag then
				return
			end
			if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
				BukuManualUI.close()
			end
		end)
	end
end

function BukuManualUI.init(_mainGui: ScreenGui?)
	ensureBuilt()
end

function BukuManualUI.open(initialSectionId: string?)
	ensureBuilt()
	if typeof(initialSectionId) == "string" and ManualBookConfig.SectionById[initialSectionId] then
		activeSectionId = initialSectionId
	end
	renderActiveSection()

	local inCashier = player:GetAttribute("KasirTahap") ~= nil
	if not isOpenFlag and not inCashier then
		ownedConversationLock = true
		HUDController.setConversation(function()
			ownedConversationLock = false
			BukuManualUI.close()
		end)
	end

	isOpenFlag = true
	if backdropBtn then
		backdropBtn.Modal = true
	end
	if bookGui then
		bookGui.Enabled = true
	end
	if coverFrame then
		local existingBtn = coverFrame:FindFirstChild("OpenKatalogMitraFromBookBtn")
		if not existingBtn then
			local b = Theme.createButton({
				Name = "OpenKatalogMitraFromBookBtn",
				Text = "Catatan Mitra & Milikku",
				Parent = coverFrame,
				BgColor = C.Gold,
				TextColor = C.TextMain,
				Size = UDim2.fromOffset(186, 36),
				Position = UDim2.new(1, -112, 0, 10),
				AnchorPoint = Vector2.new(1, 0),
				TextSize = 13,
				Radius = 8,
			})
			b.ZIndex = 20
			Theme.addStroke(b, C.PrimaryDark, 1.8)
			b.Activated:Connect(function()
				BukuManualUI.close()
				local mod = script.Parent:FindFirstChild("KatalogMitraModal")
				if mod and mod:IsA("ModuleScript") then
					local okMod, kat = pcall(require, mod)
					if okMod and typeof(kat) == "table" and typeof(kat.open) == "function" then
						kat.open("milikku", "buku_manual")
					end
				end
			end)
		end
		coverFrame.Visible = true
	end
	AudioController.play("sfx_ui_click")
end

function BukuManualUI.close()
	if not isOpenFlag then
		return
	end
	isOpenFlag = false
	if backdropBtn then
		backdropBtn.Modal = false
	end
	if bookGui then
		bookGui.Enabled = false
	end
	if ownedConversationLock then
		ownedConversationLock = false
		HUDController.setConversation(nil)
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = nil
	end
end

function BukuManualUI.toggle(initialSectionId: string?)
	if isOpenFlag then
		BukuManualUI.close()
	else
		BukuManualUI.open(initialSectionId)
	end
end

function BukuManualUI.isOpen(): boolean
	return isOpenFlag
end

function BukuManualUI.getActiveSectionId(): string
	return activeSectionId
end

return BukuManualUI
