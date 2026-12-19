--!strict
-- StoryUI.luau
-- Antarmuka cerita utama model GTA untuk Tycoon Loket PPOB (ramah HP Galaxy A16 685x338 & A06 705x338):
-- 1. Letterbox & subtitle adegan pembuka/penutup + tombol Lewati sejak detik ke-0.
-- 2. Kartu dialog warga model kertas struk hangat (integrasi HUDController.setConversation).
-- 3. Banner non-blocking "MISI DIMULAI" / "MISI SELESAI!" / "BAB 1 TAMAT!".
-- 4. Pill pelacak misi kanan-atas tepat di bawah Jam/Atur (Y >= 70px compact, 0 tabrakan HUD).
-- 5. Modal Catatan Cerita (Bab 1, Bab 2-3, Kenangan & Gelar, Jeda Misi, Putar Ulang Prolog).
-- Standar keterbacaan: teks isi >= 14px efektif, sekunder >= 12px efektif, tombol >= 44x44px, pure Frame (no CanvasGroup/RichText).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local AudioController = require(script.Parent.Parent.AudioController)
local HUDController = require(script.Parent.HUDController)
local Theme = require(script.Parent.Theme)

local StoryUI = {}

local C = Theme.Colors
local F = Theme.Fonts
local player = Players.LocalPlayer

export type StoryClientState = {
	introSeen: boolean,
	prologueDone: boolean,
	chapter: number,
	activeMissionId: string,
	activeStepIndex: number,
	stepProgress: number,
	completedMissions: { [string]: boolean },
	unlockedTitles: { [string]: boolean },
	unlockedCosmetics: { [string]: boolean },
	trackedMissionId: string,
	availableMissionIds: { string },
	bab1Complete: boolean,
	bab2Complete: boolean?,
	bab3Complete: boolean?,
	season1Complete: boolean?,
}

type Callbacks = {
	onSkipCinematic: (() -> ())?,
	onDialogueFinished: (() -> ())?,
	onOpenQuestModal: (() -> ())?,
	onTrackMission: ((string) -> ())?,
	onAbandonMission: (() -> ())?,
	onRecoverStuck: (() -> ())?,
	onReplayProlog: (() -> ())?,
}

local callbacks: Callbacks = {}
local mainGuiRef: ScreenGui? = nil
local hudRootRef: Frame? = nil

-- 1. Cinematic overlay (ScreenInsets = None, IgnoreGuiInset = true agar bar penuh ujung layar)
local cineGui: ScreenGui? = nil
local cineTopBar: Frame? = nil
local cineBottomBar: Frame? = nil
local cineTitleLbl: TextLabel? = nil
local cineSpeakerLbl: TextLabel? = nil
local cineCaptionLbl: TextLabel? = nil
local cineSkipBtn: TextButton? = nil
local cinematicVisible = false
local savedPapanVisible: boolean? = nil

-- 2. Dialogue card (bottom drawer inside HUDRoot)
local dialogCard: Frame? = nil
local dialogBadgeBg: Frame? = nil
local dialogBadgeTxt: TextLabel? = nil
local dialogSpeakerLbl: TextLabel? = nil
local dialogRoleLbl: TextLabel? = nil
local dialogBodyLbl: TextLabel? = nil
local dialogBodyScroll: ScrollingFrame? = nil
local dialogPageLbl: TextLabel? = nil
local dialogNextBtn: TextButton? = nil
local dialogAltBtn: TextButton? = nil
local dialogLines: { StoryConfig.DialogueLine } = {}
local dialogIndex = 0
local dialogOpen = false
local dialogAllowQuestModal = false
local dialogOnComplete: (() -> ())? = nil
local renderDialogLineFn: (() -> ())? = nil

-- 3. GTA Mission Banner (non-blocking stamp)
local bannerFrame: Frame? = nil
local bannerEyebrow: TextLabel? = nil
local bannerTitle: TextLabel? = nil
local bannerSub: TextLabel? = nil
local bannerSeq = 0

-- 4. Top-Right Story Tracker Pill (free slot right below Clock/Atur, Y >= 70px on compact)
local trackerBtn: TextButton? = nil
local trackerTag: TextLabel? = nil
local trackerDist: TextLabel? = nil
local trackerGoal: TextLabel? = nil
local trackerAccentBar: Frame? = nil
local trackerHiddenByMode = false

-- 5. Story Journal Modal (Catatan Cerita)
local journalBackdrop: TextButton? = nil
local journalCard: Frame? = nil
local journalHeaderLbl: TextLabel? = nil
local journalTitleBadge: TextLabel? = nil
local journalTabRow: ScrollingFrame? = nil
local journalTabLayout: UIListLayout? = nil
local journalContent: Frame? = nil
local journalFooter: Frame? = nil
local journalReplayBtn: TextButton? = nil
local journalRecoverBtn: TextButton? = nil
local journalAbandonBtn: TextButton? = nil
local journalTabBtns: { [string]: TextButton } = {}
local journalActiveTab: string = "bab1"
local journalOpen = false
local latestState: StoryClientState? = nil
local layoutJournalModalFn: (() -> ())? = nil

local function makeLabel(parent: Instance, name: string, font: Enum.Font, size: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Font = font
	t.TextSize = size
	t.TextColor3 = color
	t.Text = ""
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.AutoLocalize = false
	t.RichText = false
	t.Parent = parent
	return t
end

local function isCompactViewport(): boolean
	if not mainGuiRef then
		return false
	end
	local s = mainGuiRef.AbsoluteSize
	return s.X < 970 or s.Y < 510
end

local function buildCinematicLayer()
	if cineGui then
		return
	end
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local sg = Instance.new("ScreenGui")
	sg.Name = "PPOB_StoryCinematic"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.ScreenInsets = Enum.ScreenInsets.None
	sg.DisplayOrder = 34
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Enabled = false
	sg.Parent = pg
	cineGui = sg

	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, 0, 0, 56)
	topBar.Position = UDim2.fromOffset(0, 0)
	topBar.BackgroundColor3 = C.OverlayBackdrop
	topBar.BorderSizePixel = 0
	topBar.Parent = sg
	cineTopBar = topBar

	local titleLbl = makeLabel(topBar, "CineTitle", F.Heading, 15, C.Gold)
	titleLbl.TextXAlignment = Enum.TextXAlignment.Center
	titleLbl.Size = UDim2.new(1, -240, 0, 26)
	titleLbl.Position = UDim2.new(0, 120, 1, -34)
	cineTitleLbl = titleLbl

	local skipBtn = Theme.createButton({
		Name = "SkipCinematicBtn",
		Text = "Lewati",
		Size = UDim2.fromOffset(102, 44),
		Position = UDim2.new(1, -16, 0, 8),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = C.Gold,
		TextColor = C.TextMain,
		TextSize = 15,
		Radius = 10,
		Parent = sg,
	})
	skipBtn.ZIndex = 5
	Theme.addStroke(skipBtn, C.TextMain, 1.8)
	skipBtn.Activated:Connect(function()
		if cinematicVisible and callbacks.onSkipCinematic then
			callbacks.onSkipCinematic()
		end
	end)
	cineSkipBtn = skipBtn

	local bottomBar = Instance.new("Frame")
	bottomBar.Name = "BottomBar"
	bottomBar.AnchorPoint = Vector2.new(0, 1)
	bottomBar.Position = UDim2.fromScale(0, 1)
	bottomBar.Size = UDim2.new(1, 0, 0, 96)
	bottomBar.BackgroundColor3 = C.OverlayBackdrop
	bottomBar.BorderSizePixel = 0
	bottomBar.Parent = sg
	cineBottomBar = bottomBar

	local accent = Instance.new("Frame")
	accent.Name = "AccentLine"
	accent.Size = UDim2.new(1, 0, 0, 3)
	accent.BackgroundColor3 = C.Gold
	accent.BorderSizePixel = 0
	accent.Parent = bottomBar

	local spk = makeLabel(bottomBar, "CineSpeaker", F.Heading, 13, C.Gold)
	spk.TextXAlignment = Enum.TextXAlignment.Center
	spk.Size = UDim2.new(1, -36, 0, 20)
	spk.Position = UDim2.fromOffset(18, 9)
	cineSpeakerLbl = spk

	local cap = makeLabel(bottomBar, "CineCaption", F.SemiBold, 17, C.TextInverse)
	cap.TextXAlignment = Enum.TextXAlignment.Center
	cap.TextYAlignment = Enum.TextYAlignment.Top
	cap.TextWrapped = true
	cap.TextTruncate = Enum.TextTruncate.None
	cap.Size = UDim2.new(1, -48, 1, -34)
	cap.Position = UDim2.fromOffset(24, 30)
	cineCaptionLbl = cap
end

local function layoutCinematicLayer()
	if not cineGui or not cineTopBar or not cineBottomBar or not cineCaptionLbl or not cineSpeakerLbl or not cineSkipBtn then
		return
	end
	local compact = isCompactViewport()
	local topInset = GuiService:GetGuiInset().Y
	cineTopBar.Size = UDim2.new(1, 0, 0, if compact then math.max(46, topInset) else 62)
	cineBottomBar.Size = UDim2.new(1, 0, 0, if compact then 86 else 104)
	cineSkipBtn.Position = UDim2.new(1, if compact then -12 else -18, 0, if compact then 8 else 10)
	cineSpeakerLbl.TextSize = if compact then 13 else 14
	cineCaptionLbl.TextSize = if compact then 15 else 18
	if cineTitleLbl then
		cineTitleLbl.TextSize = if compact then 13 else 15
	end
end

function StoryUI.showCinematic(title: string, speaker: string, caption: string)
	buildCinematicLayer()
	layoutCinematicLayer()
	cinematicVisible = true
	if cineTitleLbl then
		cineTitleLbl.Text = title
	end
	if cineSpeakerLbl then
		cineSpeakerLbl.Text = speaker
	end
	if cineCaptionLbl then
		cineCaptionLbl.Text = caption
	end
	if cineGui then
		cineGui.Enabled = true
	end
	if cineSkipBtn then
		cineSkipBtn.Modal = true
	end
	if hudRootRef then
		local papan = hudRootRef:FindFirstChild("PapanLoket")
		if papan and papan:IsA("GuiObject") then
			if savedPapanVisible == nil then
				savedPapanVisible = papan.Visible
			end
			papan.Visible = false
		end
	end
	if trackerBtn then
		trackerBtn.Visible = false
	end
end

function StoryUI.updateCinematicCaption(speaker: string, caption: string)
	if not cinematicVisible then
		return
	end
	if cineSpeakerLbl then
		cineSpeakerLbl.Text = speaker
	end
	if cineCaptionLbl then
		cineCaptionLbl.Text = caption
	end
end

function StoryUI.hideCinematic()
	cinematicVisible = false
	if cineSkipBtn then
		cineSkipBtn.Modal = false
	end
	if cineGui then
		cineGui.Enabled = false
	end
	if hudRootRef and savedPapanVisible ~= nil then
		local papan = hudRootRef:FindFirstChild("PapanLoket")
		if papan and papan:IsA("GuiObject") then
			papan.Visible = savedPapanVisible
		end
		savedPapanVisible = nil
	end
	StoryUI.refreshTrackerVisibility()
end

function StoryUI.isCinematicVisible(): boolean
	return cinematicVisible
end

-- ============================================================================
-- 2. KARTU DIALOG WARGA (Model GTA, ramah HP >= 15px, tidak mengunci pemain)
-- ============================================================================
local function buildDialogueCard(hudRoot: Frame)
	if dialogCard then
		return
	end
	local card = Instance.new("Frame")
	card.Name = "StoryDialogueCard"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.BackgroundColor3 = C.ReceiptPaper
	card.BorderSizePixel = 0
	card.Active = true
	card.Visible = false
	card.ZIndex = 20
	card.Parent = hudRoot
	Theme.attachModalScale(card, { baseWidth = 700, baseHeight = 148, isBottomDrawer = true })
	Theme.addStroke(card, C.PrimaryDark, 2.2)
	Theme.addCorner(card, 13)
	dialogCard = card

	local badgeBg = Instance.new("Frame")
	badgeBg.Name = "NpcMedallion"
	badgeBg.Size = UDim2.fromOffset(36, 36)
	badgeBg.Position = UDim2.fromOffset(12, 10)
	badgeBg.BackgroundColor3 = C.Gold
	badgeBg.BorderSizePixel = 0
	badgeBg.Parent = card
	Theme.addCorner(badgeBg, 18)
	Theme.addStroke(badgeBg, C.TextMain, 1.5)
	dialogBadgeBg = badgeBg

	local badgeTxt = makeLabel(badgeBg, "Tag", F.Heading, 14, C.TextMain)
	badgeTxt.Size = UDim2.fromScale(1, 1)
	badgeTxt.TextXAlignment = Enum.TextXAlignment.Center
	dialogBadgeTxt = badgeTxt

	local spk = makeLabel(card, "SpeakerName", F.Heading, 18, C.PrimaryDark)
	spk.Position = UDim2.fromOffset(56, 8)
	spk.Size = UDim2.new(1, -122, 0, 22)
	dialogSpeakerLbl = spk

	local role = makeLabel(card, "SpeakerRole", F.SemiBold, 13, C.GoldText)
	role.Position = UDim2.fromOffset(56, 29)
	role.Size = UDim2.new(1, -122, 0, 17)
	dialogRoleLbl = role

	local pageLbl = makeLabel(card, "PageBadge", F.Heading, 13, C.TextMuted)
	pageLbl.TextXAlignment = Enum.TextXAlignment.Right
	pageLbl.AnchorPoint = Vector2.new(1, 0)
	pageLbl.Position = UDim2.new(1, -12, 0, 10)
	pageLbl.Size = UDim2.fromOffset(48, 18)
	dialogPageLbl = pageLbl

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Isi"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(14, 50)
	scroll.Size = UDim2.new(1, -184, 1, -56)
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = C.Primary
	scroll.Parent = card
	dialogBodyScroll = scroll

	local body = makeLabel(scroll, "DialogueBody", F.SemiBold, 16, C.TextMain)
	body.TextWrapped = true
	body.TextTruncate = Enum.TextTruncate.None
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Size = UDim2.new(1, -8, 0, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.Parent = scroll
	dialogBodyLbl = body

	local nextBtn = Theme.createButton({
		Name = "StoryNextBtn",
		Text = "Lanjut",
		Size = UDim2.fromOffset(152, 44),
		Position = UDim2.new(1, -12, 1, -56),
		AnchorPoint = Vector2.new(1, 1),
		BgColor = C.Gold,
		TextColor = C.TextMain,
		TextSize = 16,
		Radius = 10,
		Parent = card,
	})
	Theme.addStroke(nextBtn, C.TextMain, 1.5)
	dialogNextBtn = nextBtn

	local altBtn = Theme.createButton({
		Name = "StoryAltBtn",
		Text = "Lewati",
		Size = UDim2.fromOffset(152, 44),
		Position = UDim2.new(1, -12, 1, -8),
		AnchorPoint = Vector2.new(1, 1),
		BgColor = C.PrimarySoft,
		TextColor = C.PrimaryDark,
		TextSize = 15,
		Radius = 10,
		Parent = card,
	})
	Theme.addStroke(altBtn, C.PrimaryDark, 1.4)
	dialogAltBtn = altBtn

	local function layoutDialogueCard()
		local cardW = if card.Size.X.Offset > 0 then card.Size.X.Offset else 700
		local narrow = cardW < 460
		local btnW = if narrow then 116 else 152
		nextBtn.Size = UDim2.fromOffset(btnW, 44)
		altBtn.Size = UDim2.fromOffset(btnW, 44)
		scroll.Size = UDim2.new(1, -(btnW + 32), 1, -56)
		spk.TextSize = if narrow then 16 else 18
		spk.Size = UDim2.new(1, -122, 0, 22)
		role.Size = UDim2.new(1, -122, 0, 17)
		pageLbl.Position = UDim2.new(1, -12, 0, 10)
		pageLbl.Size = UDim2.fromOffset(48, 18)
	end

	local function renderCurrentLine()
		layoutDialogueCard()
		local line = dialogLines[dialogIndex]
		if not line then
			StoryUI.closeDialogue(true)
			return
		end
		if dialogSpeakerLbl then
			dialogSpeakerLbl.Text = line.speaker
		end
		if dialogRoleLbl then
			dialogRoleLbl.Text = line.role
		end
		if dialogBodyLbl then
			dialogBodyLbl.Text = line.text
			dialogBodyLbl.TextSize = if isCompactViewport() then 15 else 17
		end
		if dialogBodyScroll then
			dialogBodyScroll.CanvasPosition = Vector2.zero
		end
		local total = #dialogLines
		if dialogPageLbl then
			dialogPageLbl.Text = if total > 1 then string.format("%d/%d", dialogIndex, total) else ""
		end
		local isLast = dialogIndex >= total
		if dialogNextBtn then
			dialogNextBtn.Text = if isLast then "Sip, paham!" else "Lanjut"
		end
		if dialogAltBtn then
			if isLast and dialogAllowQuestModal then
				dialogAltBtn.Visible = true
				dialogAltBtn.Text = "Misi Harian"
			elseif not isLast then
				dialogAltBtn.Visible = true
				dialogAltBtn.Text = "Lewati"
			else
				dialogAltBtn.Visible = false
			end
		end
		if dialogNextBtn then
			local hasAlt = dialogAltBtn ~= nil and dialogAltBtn.Visible
			dialogNextBtn.Position = UDim2.new(1, -12, 1, if hasAlt then -56 else -10)
			dialogNextBtn.Modal = dialogOpen
		end
		if dialogAltBtn then
			dialogAltBtn.Modal = dialogOpen and dialogAltBtn.Visible
		end
	end

	nextBtn.Activated:Connect(function()
		if not dialogOpen then
			return
		end
		if dialogIndex < #dialogLines then
			dialogIndex += 1
			renderCurrentLine()
		else
			StoryUI.closeDialogue(true)
		end
	end)

	altBtn.Activated:Connect(function()
		if not dialogOpen then
			return
		end
		local isLast = dialogIndex >= #dialogLines
		if isLast and dialogAllowQuestModal then
			StoryUI.closeDialogue(true)
			if callbacks.onOpenQuestModal then
				callbacks.onOpenQuestModal()
			end
		else
			StoryUI.closeDialogue(true)
		end
	end)

	card:GetPropertyChangedSignal("Size"):Connect(layoutDialogueCard)
	layoutDialogueCard()
	card:SetAttribute("RenderHookReady", true)
	renderDialogLineFn = renderCurrentLine
end

function StoryUI.openDialogue(
	lines: { StoryConfig.DialogueLine },
	npcId: string?,
	allowQuestModal: boolean?,
	onComplete: (() -> ())?
)
	if not hudRootRef or #lines == 0 then
		if onComplete then
			onComplete()
		end
		return
	end
	if journalOpen then
		StoryUI.closeJournal()
	end
	buildDialogueCard(hudRootRef)
	dialogLines = lines
	dialogIndex = 1
	dialogOpen = true
	dialogAllowQuestModal = allowQuestModal == true
	dialogOnComplete = onComplete

	local npcSpec = if npcId then StoryConfig.getNpc(npcId) else nil
	if dialogBadgeBg and dialogBadgeTxt then
		dialogBadgeBg.BackgroundColor3 = if npcSpec then npcSpec.blipColor else C.Gold
		dialogBadgeTxt.Text = if npcSpec then npcSpec.shortTag else "!"
	end

	HUDController.setConversation(function()
		StoryUI.closeDialogue(false)
	end)
	if renderDialogLineFn then
		renderDialogLineFn()
	end
	if dialogCard then
		Theme.present(dialogCard)
	end
	AudioController.play("sfx_ui_click")
	StoryUI.refreshTrackerVisibility()
end

function StoryUI.closeDialogue(invokeDone: boolean?)
	if not dialogOpen then
		return
	end
	local done = dialogOnComplete
	dialogOpen = false
	dialogLines = {}
	dialogIndex = 0
	dialogOnComplete = nil
	if dialogCard then
		Theme.dismiss(dialogCard)
	end
	if dialogNextBtn then
		dialogNextBtn.Modal = false
	end
	if dialogAltBtn then
		dialogAltBtn.Modal = false
	end
	HUDController.setConversation(nil)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = nil
	end
	StoryUI.refreshTrackerVisibility()
	if invokeDone ~= false and done then
		done()
	end
	if callbacks.onDialogueFinished then
		callbacks.onDialogueFinished()
	end
end

function StoryUI.isDialogueOpen(): boolean
	return dialogOpen
end

-- ============================================================================
-- 3. BANNER GTA NON-BLOCKING (MISI DIMULAI / MISI SELESAI / BAB 1 TAMAT)
-- ============================================================================
local function buildBanner(hudRoot: Frame)
	if bannerFrame then
		return
	end
	local frame = Instance.new("Frame")
	frame.Name = "StoryMissionBanner"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0.22, 0)
	frame.Size = UDim2.fromOffset(440, 78)
	frame.BackgroundColor3 = C.PrimaryDark
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Visible = false
	frame.ZIndex = 22
	frame.Parent = hudRoot
	Theme.addCorner(frame, 12)
	Theme.addStroke(frame, C.Gold, 2.5)
	Theme.shadow(frame, 4, 8, 0.45)
	bannerFrame = frame

	local eye = makeLabel(frame, "BannerEyebrow", F.Heading, 13, C.Gold)
	eye.TextXAlignment = Enum.TextXAlignment.Center
	eye.Size = UDim2.new(1, -24, 0, 18)
	eye.Position = UDim2.fromOffset(12, 7)
	bannerEyebrow = eye

	local title = makeLabel(frame, "BannerTitle", F.Heading, 20, C.TextInverse)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Size = UDim2.new(1, -24, 0, 26)
	title.Position = UDim2.fromOffset(12, 24)
	bannerTitle = title

	local sub = makeLabel(frame, "BannerSub", F.SemiBold, 14, C.PrimarySoft)
	sub.TextXAlignment = Enum.TextXAlignment.Center
	sub.Size = UDim2.new(1, -24, 0, 20)
	sub.Position = UDim2.fromOffset(12, 51)
	bannerSub = sub
end

function StoryUI.showBanner(eyebrow: string, title: string, subtitle: string, durationSec: number?, isGold: boolean?)
	if not hudRootRef then
		return
	end
	buildBanner(hudRootRef)
	if not bannerFrame or not bannerEyebrow or not bannerTitle or not bannerSub then
		return
	end
	local compact = isCompactViewport()
	bannerFrame.Size = UDim2.fromOffset(if compact then 346 else 448, if compact then 74 else 82)
	bannerFrame.BackgroundColor3 = if isGold then Color3.fromHex("6B4408") else C.PrimaryDark
	bannerEyebrow.Text = string.upper(eyebrow)
	bannerEyebrow.TextSize = if compact then 12 else 13
	bannerTitle.Text = title
	bannerTitle.TextSize = if compact then 17 else 21
	bannerSub.Text = subtitle
	bannerSub.TextSize = if compact then 14 else 15

	bannerSeq += 1
	local mySeq = bannerSeq
	local targetPos = UDim2.new(0.5, 0, 0, if compact then 76 else 108)
	bannerFrame.Visible = true
	if GuiService.ReducedMotionEnabled then
		bannerFrame.Position = targetPos
	else
		bannerFrame.Position = targetPos + UDim2.fromOffset(0, -18)
		TweenService:Create(bannerFrame, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = targetPos,
		}):Play()
	end

	task.delay(durationSec or 3.4, function()
		if mySeq == bannerSeq and bannerFrame then
			bannerFrame.Visible = false
		end
	end)
end

-- ============================================================================
-- 4. PILL PELACAK MISI KANAN-ATAS (Tepat di bawah Jam & Atur, Y >= 70px compact)
-- ============================================================================
local function layoutTrackerPill()
	if not trackerBtn or not mainGuiRef or not trackerTag or not trackerDist or not trackerGoal then
		return
	end
	local s = mainGuiRef.AbsoluteSize
	if s.X < 250 or s.Y < 140 then
		return
	end
	local compact = s.X < 970 or s.Y < 510
	local pad = if compact then 4 else 16
	-- Selaras HUDController ramping (@visual #80: Jam+Atur selesai di Y=50, Jump Touch >= 158,
	-- sehingga StoryTrackerBtn di Y=54..106 menyisakan ruang bersih Y=110..154 untuk WargaChatBtn!)
	local rightColW = if not compact then 218 elseif s.X < 625 then 116 else 142
	local topY = if compact then 54 else 100
	local pillH = if compact then 52 else 64

	trackerBtn.Position = UDim2.new(1, -pad, 0, topY)
	trackerBtn.Size = UDim2.fromOffset(rightColW, pillH)

	local distW = if compact then 38 else 44
	local distPad = if compact then 6 else 8

	trackerTag.Position = UDim2.fromOffset(10, 4)
	trackerTag.Size = UDim2.new(1, -(14 + distPad + distW), 0, 16)
	trackerTag.TextSize = if compact then 12 else 13

	trackerDist.Position = UDim2.new(1, -distPad, 0, 4)
	trackerDist.Size = UDim2.fromOffset(distW, 16)
	trackerDist.TextSize = if compact then 12 else 13

	trackerGoal.Position = UDim2.fromOffset(10, 20)
	trackerGoal.Size = UDim2.new(1, -16, 1, -23)
	trackerGoal.TextSize = if compact then 14 else 15
end

local function buildTrackerPill(hudRoot: Frame)
	if trackerBtn then
		return
	end
	local btn = Theme.createButton({
		Name = "StoryTrackerBtn",
		Text = "",
		Size = UDim2.fromOffset(218, 62),
		Position = UDim2.new(1, -16, 0, 100),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = C.ReceiptPaper,
		TextColor = C.TextMain,
		Radius = 10,
		Parent = hudRoot,
	})
	btn.ZIndex = 6
	btn.Visible = false
	Theme.addStroke(btn, C.PrimaryDark, 1.8)
	trackerBtn = btn

	local accent = Instance.new("Frame")
	accent.Name = "AccentBar"
	accent.Size = UDim2.new(0, 5, 1, -8)
	accent.Position = UDim2.fromOffset(3, 4)
	accent.BackgroundColor3 = C.Gold
	accent.BorderSizePixel = 0
	accent.Parent = btn
	Theme.addCorner(accent, 3)
	trackerAccentBar = accent

	local tag = makeLabel(btn, "StoryTag", F.Heading, 13, C.Primary)
	trackerTag = tag

	local dist = makeLabel(btn, "StoryDist", F.Heading, 13, C.GoldText)
	dist.AnchorPoint = Vector2.new(1, 0)
	dist.TextXAlignment = Enum.TextXAlignment.Right
	trackerDist = dist

	local goal = makeLabel(btn, "StoryGoal", F.Heading, 15, C.TextMain)
	goal.TextWrapped = true
	goal.TextYAlignment = Enum.TextYAlignment.Top
	trackerGoal = goal

	btn.Activated:Connect(function()
		StoryUI.toggleJournal()
	end)
	layoutTrackerPill()
end

function StoryUI.setTrackerInfo(tagText: string, goalText: string, distText: string, accentColor: Color3?, visibleByState: boolean)
	if not trackerBtn or not trackerTag or not trackerGoal or not trackerDist then
		return
	end
	trackerTag.Text = tagText
	trackerGoal.Text = goalText
	trackerDist.Text = distText
	if trackerAccentBar and accentColor then
		trackerAccentBar.BackgroundColor3 = accentColor
	end
	trackerHiddenByMode = not visibleByState
	StoryUI.refreshTrackerVisibility()
end

function StoryUI.refreshTrackerVisibility()
	if not trackerBtn then
		return
	end
	local openingStep = tonumber(player:GetAttribute("OpeningStep")) or 0
	local inCashier = player:GetAttribute("KasirTahap") ~= nil
	local show = not trackerHiddenByMode
		and not cinematicVisible
		and not dialogOpen
		and not journalOpen
		and not inCashier
		and openingStep == 0
		and not HUDController.isAnyModalOpen()
	trackerBtn.Visible = show
end

-- ============================================================================
-- 5. MODAL CATATAN CERITA (Story Journal: Bab 1, Bab 2-3, Kenangan)
-- ============================================================================
local function clearJournalContent()
	if not journalContent then
		return
	end
	for _, ch in ipairs(journalContent:GetChildren()) do
		ch:Destroy()
	end
end

local function createJournalScroll(parent: Instance): ScrollingFrame
	local sc = Instance.new("ScrollingFrame")
	sc.Name = "Isi"
	sc.Size = UDim2.fromScale(1, 1)
	sc.BackgroundTransparency = 1
	sc.BorderSizePixel = 0
	sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sc.CanvasSize = UDim2.fromOffset(0, 0)
	sc.ScrollingDirection = Enum.ScrollingDirection.Y
	sc.ScrollBarThickness = 6
	sc.ScrollBarImageColor3 = C.BorderStrong
	sc.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	sc.Parent = parent
	Theme.addPadding(sc, 4, 10, 4, 8)

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Left
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = sc
	return sc
end

local function renderJournalTab()
	if not journalContent then
		return
	end
	clearJournalContent()

	local st = latestState
	local completed = if st then st.completedMissions else {}
	local activeId = if st then st.activeMissionId else ""
	local trackedId = if st then st.trackedMissionId else ""
	local activeStepIdx = if st then st.activeStepIndex else 0
	local stepProg = if st then st.stepProgress else 0
	local prologueDone = if st then st.prologueDone else false
	local unlockedTitles = if st then st.unlockedTitles else {}
	local unlockedCosmetics = if st then st.unlockedCosmetics else {}

	-- Update tab visual & gelar header
	for id, btn in pairs(journalTabBtns) do
		local selected = (id == journalActiveTab)
		btn.BackgroundColor3 = if selected then C.Primary else C.SurfaceWhite
		btn.TextColor3 = if selected then C.TextInverse else C.PrimaryDark
	end
	if journalAbandonBtn then
		journalAbandonBtn.Visible = activeId ~= ""
	end
	if layoutJournalModalFn then
		layoutJournalModalFn()
	end
	if journalTitleBadge then
		journalTitleBadge.Text = StoryConfig.getBestUnlockedTitleLabel(unlockedTitles)
	end

	local sc = createJournalScroll(journalContent)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	local selectedChapter: StoryConfig.ChapterDef? = nil
	for _, ch in ipairs(StoryConfig.Chapters) do
		if ch.tabId == journalActiveTab then
			selectedChapter = ch
			break
		end
	end

	if selectedChapter ~= nil then
		local ch = selectedChapter
		local compactJournal = (journalCard ~= nil and journalCard:GetAttribute("Compact") == true) or isCompactViewport()
		local isChDone = StoryConfig.isChapterComplete(ch.chapter, completed)
		local isSeasonDone = st ~= nil and st.season1Complete == true
		local isLastChapter = ch.chapter == #StoryConfig.Chapters

		local introCard = Instance.new("Frame")
		introCard.Name = "ChapterSummary_" .. tostring(ch.chapter)
		introCard.Size = UDim2.new(1, 0, 0, if compactJournal then 30 else 54)
		introCard.BackgroundColor3 = if (isSeasonDone and isLastChapter) then C.GoldSoft else C.PrimarySoft
		introCard.BorderSizePixel = 0
		introCard.LayoutOrder = nextOrder()
		introCard.Parent = sc
		Theme.addCorner(introCard, 9)
		Theme.addStroke(introCard, if (isSeasonDone and isLastChapter) then C.GoldText else C.Primary, 1.3)
		Theme.addPadding(introCard, if compactJournal then 4 else 6, if compactJournal then 4 else 6, 10, 10)

		local statusSuffix = if (isSeasonDone and isLastChapter)
			then (" • " .. StoryConfig.SEASON_CLIFFHANGER_LABEL)
			elseif isChDone then " • SELESAI"
			else ""

		if compactJournal then
			local oneLine = makeLabel(introCard, "Title", F.Heading, 13, C.PrimaryDark)
			oneLine.Size = UDim2.new(1, 0, 1, 0)
			if isSeasonDone and isLastChapter then
				oneLine.Text = StoryConfig.SEASON_CLIFFHANGER_LABEL .. " • Kunci RK-02 di loketmu"
			else
				oneLine.Text = ch.title .. (if statusSuffix ~= "" then statusSuffix else " • Bebas jualan atau misi")
			end
		else
			local h = makeLabel(introCard, "Title", F.Heading, 15, C.PrimaryDark)
			h.Size = UDim2.new(1, 0, 0, 19)
			h.Text = ch.title .. statusSuffix

			local d = makeLabel(introCard, "Desc", F.SemiBold, 14, C.TextMain)
			d.Position = UDim2.fromOffset(0, 20)
			d.Size = UDim2.new(1, 0, 1, -20)
			d.TextWrapped = true
			d.TextTruncate = Enum.TextTruncate.AtEnd
			if isSeasonDone and isLastChapter then
				d.Text = "Nama baik Paman Hendra telah bersih, namun Kunci RK-02 & tantangan Pak Surya menanti di Bab 4!"
			elseif not prologueDone then
				d.Text = "Selesaikan pembuka (Bu Sari, spanduk, Pak Darto, transaksi 1) untuk membuka cerita kampung."
			else
				d.Text = ch.synopsis
			end
		end

		local chapterMissions = StoryConfig.getChapterMissions(ch.chapter)
		for _, m in ipairs(chapterMissions) do
			local isDone = completed[m.id] == true
			local isActive = activeId == m.id
			local isAvail = false
			if st then
				for _, av in ipairs(st.availableMissionIds) do
					if av == m.id then
						isAvail = true
						break
					end
				end
			end
			local npc = StoryConfig.getNpc(m.giverNpcId)
			local giverName = if npc then (npc.displayName .. " (" .. npc.landmark .. ")") else m.giverNpcId

			local card = Instance.new("Frame")
			card.Name = "MissionCard_" .. m.id
			card.Size = UDim2.new(1, 0, 0, if compactJournal then 82 else 96)
			card.BackgroundColor3 = if isDone
				then C.PrimarySoft
				elseif isActive then C.GoldSoft
				else C.SurfaceWhite
			card.BorderSizePixel = 0
			card.LayoutOrder = nextOrder()
			card.Parent = sc
			Theme.addCorner(card, 11)
			Theme.addStroke(card, if isActive then C.Primary else C.Border, if isActive then 2 else 1.4)
			Theme.addPadding(card, if compactJournal then 5 else 7, if compactJournal then 5 else 7, 10, 10)

			local leftW = if (isAvail or isActive) then -124 else 0
			local titleLbl = makeLabel(card, "Title", F.Heading, 15, C.PrimaryDark)
			titleLbl.Size = UDim2.new(1, leftW, 0, 19)
			titleLbl.Text = string.format("[%s] Misi %s: %s", m.blipTag, m.code, m.title)

			local subText = m.subtitle .. " • " .. giverName
			if isActive then
				local stepDef = m.steps[activeStepIdx]
				if stepDef then
					local progSuffix = if stepDef.targetCount and stepDef.targetCount > 1
						then string.format(" (%d/%d)", stepProg, stepDef.targetCount)
						else ""
					subText = "Tujuan sekarang: " .. stepDef.objectiveText .. progSuffix
				end
			elseif isDone then
				if m.isSeasonCliffhanger then
					subText = StoryConfig.SEASON_CLIFFHANGER_LABEL .. " • " .. (m.reward.cosmeticLabel or m.reward.loreTitle)
				else
					subText = "Selesai • " .. (m.reward.cosmeticLabel or m.reward.titleLabel or m.reward.loreTitle)
				end
			elseif not isAvail then
				subText = "Terkunci: selesaikan misi sebelumnya dulu."
			end

			local descLbl = makeLabel(card, "Desc", F.SemiBold, 14, C.TextMain)
			descLbl.Position = UDim2.fromOffset(0, 20)
			descLbl.Size = UDim2.new(1, leftW, 0, if compactJournal then 34 else 40)
			descLbl.TextWrapped = true
			descLbl.TextTruncate = Enum.TextTruncate.AtEnd
			descLbl.Text = subText

			local statusLbl = makeLabel(card, "Status", F.Heading, 13, if isDone then C.Primary elseif isActive then C.GoldText else C.TextMuted)
			statusLbl.Position = UDim2.new(0, 0, 1, -18)
			statusLbl.Size = UDim2.new(1, leftW, 0, 18)
			statusLbl.Text = if (isDone and m.isSeasonCliffhanger)
				then string.upper(StoryConfig.SEASON_CLIFFHANGER_LABEL)
				elseif isDone then "SELESAI"
				elseif isActive then "SEDANG JALAN"
				elseif isAvail then "SIAP DIAMBIL • DATANGI " .. string.upper(if npc then npc.displayName else "")
				else "BELUM TERBUKA"

			if isAvail or isActive then
				local isPinned = (trackedId == m.id) or isActive
				local pinBtn = Theme.createButton({
					Name = "TrackBtn_" .. m.id,
					Text = if isActive then "Aktif" elseif isPinned then "Ditandai" else "Tandai",
					Size = UDim2.fromOffset(112, 44),
					Position = UDim2.new(1, 0, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					BgColor = if isActive then C.Primary elseif isPinned then C.Gold else C.SurfaceSubtle,
					TextColor = if isActive then C.TextInverse else C.TextMain,
					TextSize = 14,
					Radius = 9,
					Parent = card,
				})
				pinBtn.Activated:Connect(function()
					if isAvail and callbacks.onTrackMission then
						callbacks.onTrackMission(m.id)
					end
					StoryUI.closeJournal()
				end)
			end
		end
	else
		-- Tab Kenangan (Lore + Kosmetik Loket + Gelar Narasi + Status Akhir Musim 1)
		if st and st.season1Complete == true then
			local cliffCard = Instance.new("Frame")
			cliffCard.Name = "Season1CliffhangerBanner"
			cliffCard.Size = UDim2.new(1, 0, 0, 58)
			cliffCard.BackgroundColor3 = C.GoldSoft
			cliffCard.BorderSizePixel = 0
			cliffCard.LayoutOrder = nextOrder()
			cliffCard.Parent = sc
			Theme.addCorner(cliffCard, 10)
			Theme.addStroke(cliffCard, C.GoldText, 1.5)
			Theme.addPadding(cliffCard, 6, 6, 12, 12)

			local ct = makeLabel(cliffCard, "Title", F.Heading, 15, C.PrimaryDark)
			ct.Size = UDim2.new(1, 0, 0, 20)
			ct.Text = StoryConfig.SEASON_CLIFFHANGER_LABEL

			local cs = makeLabel(cliffCard, "Sub", F.SemiBold, 14, C.TextMain)
			cs.Position = UDim2.fromOffset(0, 21)
			cs.Size = UDim2.new(1, 0, 1, -21)
			cs.TextTruncate = Enum.TextTruncate.AtEnd
			cs.Text = "Kunci Kuningan RK-02 & amplop tantangan Pak Surya kini tersimpan di meja loketmu."
		end

		local anyLore = false
		for _, m in ipairs(StoryConfig.Missions) do
			if completed[m.id] == true then
				anyLore = true
				local card = Instance.new("Frame")
				card.Name = "Lore_" .. m.reward.loreId
				card.Size = UDim2.new(1, 0, 0, 116)
				card.BackgroundColor3 = C.SurfaceWhite
				card.BorderSizePixel = 0
				card.LayoutOrder = nextOrder()
				card.Parent = sc
				Theme.addCorner(card, 11)
				Theme.addStroke(card, C.Primary, 1.4)
				Theme.addPadding(card, 8, 8, 12, 12)

				local lt = makeLabel(card, "Title", F.Heading, 15, C.PrimaryDark)
				lt.Size = UDim2.new(1, 0, 0, 21)
				lt.Text = m.reward.loreTitle

				local lb = makeLabel(card, "Body", F.SemiBold, 14, C.TextMain)
				lb.Position = UDim2.fromOffset(0, 23)
				lb.Size = UDim2.new(1, 0, 0, 64)
				lb.TextWrapped = true
				lb.TextTruncate = Enum.TextTruncate.None
				lb.Text = m.reward.loreBody

				local tagBits: { string } = {}
				if m.reward.cosmeticId and unlockedCosmetics[m.reward.cosmeticId] then
					table.insert(tagBits, "Kosmetik Loket: " .. (m.reward.cosmeticLabel or m.reward.cosmeticId))
				end
				if m.reward.titleId and unlockedTitles[m.reward.titleId] then
					table.insert(tagBits, "Gelar: " .. (m.reward.titleLabel or m.reward.titleId))
				end
				local foot = makeLabel(card, "Foot", F.Heading, 13, C.GoldText)
				foot.Position = UDim2.new(0, 0, 1, -18)
				foot.Size = UDim2.new(1, 0, 0, 18)
				foot.Text = if #tagBits > 0 then table.concat(tagBits, "  •  ") else "Catatan Kampung Terbuka"
			end
		end
		if not anyLore then
			local empty = Instance.new("Frame")
			empty.Name = "EmptyLore"
			empty.Size = UDim2.new(1, 0, 0, 82)
			empty.BackgroundColor3 = C.SurfaceWhite
			empty.BorderSizePixel = 0
			empty.LayoutOrder = nextOrder()
			empty.Parent = sc
			Theme.addCorner(empty, 11)
			Theme.addStroke(empty, C.Border, 1.3)
			Theme.addPadding(empty, 12, 12, 14, 14)

			local lbl = makeLabel(empty, "Msg", F.SemiBold, 15, C.TextMuted)
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.TextWrapped = true
			lbl.Text = "Belum ada kenang-kenangan terbuka. Datangi Bu Tini [BT] di Warung Kopi untuk mulai Bab 1!"
		end
	end
end

local function buildJournalModal(hudRoot: Frame)
	if journalCard then
		return
	end
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "StoryJournalBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = C.OverlayBackdrop
	backdrop.BackgroundTransparency = 0.48
	backdrop.BorderSizePixel = 0
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Active = true
	backdrop.Visible = false
	backdrop.ZIndex = 23
	backdrop.Parent = hudRoot
	backdrop.Activated:Connect(function()
		StoryUI.closeJournal()
	end)
	journalBackdrop = backdrop

	local card = Instance.new("Frame")
	card.Name = "StoryJournalModal"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = C.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.Visible = false
	card.ZIndex = 24
	card.Parent = hudRoot
	Theme.attachModalScale(card, { baseWidth = 760, baseHeight = 404 })
	Theme.addStroke(card, C.PrimaryDark, 2.2)
	Theme.addCorner(card, 14)
	journalCard = card

	local header = makeLabel(card, "HeaderTitle", F.Heading, 18, C.PrimaryDark)
	header.Position = UDim2.fromOffset(10, 6)
	header.Size = UDim2.new(1, -66, 0, 22)
	header.Text = "CATATAN CERITA KAMPUNG"
	journalHeaderLbl = header

	local titleBadge = makeLabel(card, "TitleBadge", F.Heading, 13, C.GoldText)
	titleBadge.Position = UDim2.fromOffset(10, 27)
	titleBadge.Size = UDim2.new(1, -66, 0, 17)
	journalTitleBadge = titleBadge

	local closeBtn = Theme.createButton({
		Name = "CloseStoryJournalBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -10, 0, 6),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = C.PrimaryDark,
		TextColor = C.TextInverse,
		Radius = 10,
		Parent = card,
	})
	closeBtn.Activated:Connect(function()
		StoryUI.closeJournal()
	end)

	local tabRow = Instance.new("ScrollingFrame")
	tabRow.Name = "TabRow"
	tabRow.BackgroundTransparency = 1
	tabRow.BorderSizePixel = 0
	tabRow.Position = UDim2.fromOffset(12, 50)
	tabRow.Size = UDim2.new(1, -24, 0, 44)
	tabRow.ScrollingDirection = Enum.ScrollingDirection.X
	tabRow.AutomaticCanvasSize = Enum.AutomaticSize.X
	tabRow.CanvasSize = UDim2.fromOffset(0, 0)
	tabRow.ScrollBarThickness = 2
	tabRow.ScrollBarImageColor3 = C.Primary
	tabRow.Parent = card
	journalTabRow = tabRow

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabRow
	journalTabLayout = tabLayout

	local tabDefs: { { id: string, label: string, width: number } } = {}
	for _, ch in ipairs(StoryConfig.Chapters) do
		table.insert(tabDefs, {
			id = ch.tabId,
			label = ch.tabLabel,
			width = 104,
		})
	end
	table.insert(tabDefs, { id = "kenangan", label = "Kenangan", width = 122 })
	for i, td in ipairs(tabDefs) do
		local tb = Theme.createButton({
			Name = "StoryTab_" .. td.id,
			Text = td.label,
			Size = UDim2.fromOffset(td.width, 44),
			BgColor = C.SurfaceWhite,
			TextColor = C.PrimaryDark,
			TextSize = 15,
			Radius = 9,
			LayoutOrder = i,
			Parent = tabRow,
		})
		Theme.addStroke(tb, C.PrimaryDark, 1.4)
		tb.Activated:Connect(function()
			journalActiveTab = td.id
			renderJournalTab()
		end)
		journalTabBtns[td.id] = tb
	end

	local content = Instance.new("Frame")
	content.Name = "JournalContent"
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromOffset(12, 98)
	content.Size = UDim2.new(1, -24, 1, -152)
	content.Parent = card
	journalContent = content

	local footer = Instance.new("Frame")
	footer.Name = "JournalFooter"
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 12, 1, -6)
	footer.Size = UDim2.new(1, -24, 0, 44)
	footer.Parent = card
	journalFooter = footer

	local replayBtn = Theme.createButton({
		Name = "ReplayPrologBtn",
		Text = "Putar Ulang Prolog",
		Size = UDim2.fromOffset(162, 44),
		Position = UDim2.fromOffset(0, 0),
		BgColor = C.SurfaceWhite,
		TextColor = C.PrimaryDark,
		TextSize = 14,
		Radius = 9,
		Parent = footer,
	})
	Theme.addStroke(replayBtn, C.PrimaryDark, 1.4)
	replayBtn.Activated:Connect(function()
		StoryUI.closeJournal()
		if callbacks.onReplayProlog then
			callbacks.onReplayProlog()
		end
	end)
	journalReplayBtn = replayBtn

	local recoverBtn = Theme.createButton({
		Name = "RecoverStuckMissionBtn",
		Text = "Misi Nyangkut?",
		Size = UDim2.fromOffset(146, 44),
		Position = UDim2.fromOffset(170, 0),
		BgColor = C.GoldSoft,
		TextColor = C.TextMain,
		TextSize = 14,
		Radius = 9,
		Parent = footer,
	})
	Theme.addStroke(recoverBtn, C.GoldPressed, 1.5)
	recoverBtn.Activated:Connect(function()
		StoryUI.closeJournal()
		if callbacks.onRecoverStuck then
			callbacks.onRecoverStuck()
		end
	end)
	journalRecoverBtn = recoverBtn

	local abandonBtn = Theme.createButton({
		Name = "AbandonMissionBtn",
		Text = "Jeda Misi Aktif",
		Size = UDim2.fromOffset(156, 44),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = C.DangerSoft,
		TextColor = C.Danger,
		TextSize = 14,
		Radius = 9,
		Parent = footer,
	})
	Theme.addStroke(abandonBtn, C.Danger, 1.5)
	abandonBtn.Visible = false
	abandonBtn.Activated:Connect(function()
		StoryUI.closeJournal()
		if callbacks.onAbandonMission then
			callbacks.onAbandonMission()
		end
	end)
	journalAbandonBtn = abandonBtn

	local function layoutJournalModal()
		local cardW = if card.Size.X.Offset > 0 then card.Size.X.Offset else 760
		local narrow = cardW < 480
		if journalHeaderLbl then
			journalHeaderLbl.TextSize = if narrow then 16 else 18
		end
		if journalTabLayout then
			journalTabLayout.Padding = UDim.new(0, if narrow then 4 else 8)
		end
		for id, tb in pairs(journalTabBtns) do
			local w = if narrow then (if id == "kenangan" then 86 else 72) else (if id == "kenangan" then 122 else 104)
			tb.Size = UDim2.fromOffset(w, 44)
			tb.TextSize = if narrow then 14 else 15
		end
		local hasAbandon = abandonBtn.Visible
		if narrow then
			replayBtn.Position = UDim2.fromOffset(0, 0)
			replayBtn.Size = UDim2.new(0.5, -4, 0, 44)
			recoverBtn.Position = UDim2.new(0.5, 4, 0, 0)
			recoverBtn.Size = UDim2.new(0.5, -4, 0, 44)
			abandonBtn.AnchorPoint = Vector2.new(0, 0)
			abandonBtn.Position = UDim2.fromOffset(0, 50)
			abandonBtn.Size = UDim2.new(1, 0, 0, 44)
			local footerH = if hasAbandon then 94 else 44
			footer.Size = UDim2.new(1, -24, 0, footerH)
			content.Position = UDim2.fromOffset(12, 98)
			content.Size = UDim2.new(1, -24, 1, -(98 + footerH + 10))
		else
			replayBtn.Position = UDim2.fromOffset(0, 0)
			replayBtn.Size = UDim2.fromOffset(162, 44)
			recoverBtn.Position = UDim2.fromOffset(170, 0)
			recoverBtn.Size = UDim2.fromOffset(146, 44)
			abandonBtn.AnchorPoint = Vector2.new(1, 0)
			abandonBtn.Position = UDim2.new(1, 0, 0, 0)
			abandonBtn.Size = UDim2.fromOffset(156, 44)
			footer.Size = UDim2.new(1, -24, 0, 44)
			content.Position = UDim2.fromOffset(12, 98)
			content.Size = UDim2.new(1, -24, 1, -152)
		end
	end
	layoutJournalModalFn = layoutJournalModal
	card:GetPropertyChangedSignal("Size"):Connect(layoutJournalModal)
	layoutJournalModal()
end

function StoryUI.openJournal(tab: string?)
	if not hudRootRef or cinematicVisible then
		return
	end
	if dialogOpen then
		StoryUI.closeDialogue(false)
	end
	buildJournalModal(hudRootRef)
	if typeof(tab) == "string" and tab ~= "" then
		journalActiveTab = if tab == "lanjutan" then "bab2" else tab
	elseif latestState ~= nil then
		local chIdx = math.clamp(latestState.chapter or 1, 1, #StoryConfig.Chapters)
		local chDef = StoryConfig.getChapter(chIdx)
		if chDef then
			journalActiveTab = chDef.tabId
		end
	end
	journalOpen = true
	renderJournalTab()
	HUDController.setConversation(function()
		StoryUI.closeJournal()
	end)
	if journalBackdrop then
		journalBackdrop.Modal = true
		journalBackdrop.Visible = true
	end
	if journalCard then
		Theme.present(journalCard)
	end
	StoryUI.refreshTrackerVisibility()
end

function StoryUI.closeJournal()
	if not journalOpen then
		return
	end
	journalOpen = false
	if journalBackdrop then
		journalBackdrop.Modal = false
		journalBackdrop.Visible = false
	end
	if journalCard then
		Theme.dismiss(journalCard)
	end
	HUDController.setConversation(nil)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = nil
	end
	StoryUI.refreshTrackerVisibility()
end

function StoryUI.toggleJournal()
	if journalOpen then
		StoryUI.closeJournal()
	else
		StoryUI.openJournal()
	end
end

function StoryUI.isJournalOpen(): boolean
	return journalOpen
end

function StoryUI.isAnyOpen(): boolean
	return journalOpen or dialogOpen or cinematicVisible
end

function StoryUI.updateState(st: StoryClientState)
	latestState = st
	if journalOpen then
		renderJournalTab()
	end
end

function StoryUI.setCallbacks(cbs: Callbacks)
	callbacks = cbs
end

function StoryUI.init(mainGui: ScreenGui)
	if mainGuiRef then
		return
	end
	mainGuiRef = mainGui
	local root = mainGui:WaitForChild("HUDRoot", 10)
	if not root or not root:IsA("Frame") then
		return
	end
	hudRootRef = root

	buildCinematicLayer()
	buildDialogueCard(root)
	buildBanner(root)
	buildTrackerPill(root)
	buildJournalModal(root)

	mainGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layoutCinematicLayer()
		layoutTrackerPill()
	end)

	player:GetAttributeChangedSignal("OpeningStep"):Connect(StoryUI.refreshTrackerVisibility)
	player:GetAttributeChangedSignal("KasirTahap"):Connect(StoryUI.refreshTrackerVisibility)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
			return
		end
		local kc = input.KeyCode
		if cinematicVisible then
			if kc == Enum.KeyCode.Space or kc == Enum.KeyCode.Return or kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.Escape then
				if callbacks.onSkipCinematic then
					callbacks.onSkipCinematic()
				end
			end
			return
		end
		if dialogOpen then
			if kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.Escape then
				StoryUI.closeDialogue(true)
			elseif not gameProcessed and (kc == Enum.KeyCode.Space or kc == Enum.KeyCode.Return or kc == Enum.KeyCode.ButtonA) then
				if dialogIndex < #dialogLines then
					dialogIndex += 1
					if renderDialogLineFn then
						renderDialogLineFn()
					end
				else
					StoryUI.closeDialogue(true)
				end
			end
			return
		end
		if journalOpen and (kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.Escape) then
			StoryUI.closeJournal()
		end
	end)
end

return StoryUI
