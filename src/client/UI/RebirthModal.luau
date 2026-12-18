--!strict
-- RebirthModal.luau
-- Modal Naik Level Usaha (Rebirth Simpan QoL) untuk Milestone 3 + v1.1 (748x412 <= 760x420, ZIndex = 23).
-- Menampilkan perbandingan Lv saat ini -> Lv berikutnya, bar progres saldo menuju nextRebirthCost,
-- 2 kolom berdampingan YANG DI-RESET vs YANG DISIMPAN (QoL AMAN!), serta tombol konfirmasi REBIRTH SEKARANG.
-- Pure Frame ringan (NO CanvasGroup, NO RichText), ramah sentuh HP lanskap hingga desktop.

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local FormatUtil = require(game:GetService("ReplicatedStorage").Shared.FormatUtil)

local AudioController = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Theme)

local RebirthModal = {}

local cardFrame: Frame? = nil
local currentLevelLabel: TextLabel? = nil
local currentMultLabel: TextLabel? = nil
local deltaBadgeLabel: TextLabel? = nil
local nextLevelLabel: TextLabel? = nil
local nextMultLabel: TextLabel? = nil
local progressValueLabel: TextLabel? = nil
local progressFillBar: Frame? = nil
local resetDrawerLineLabel: TextLabel? = nil
local confirmBtn: TextButton? = nil

local isOpen = false
local windowToken = 0
local activeTween: Tween? = nil
local lastSubmitAt = 0
local openRebirthCount = 0

local onOpenedCallback: (() -> ())? = nil
local onClosedCallback: (() -> ())? = nil

function RebirthModal.onOpened(cb: () -> ())
	onOpenedCallback = cb
end

function RebirthModal.onClosed(cb: () -> ())
	onClosedCallback = cb
end

function RebirthModal.isVisible(): boolean
	return isOpen and cardFrame ~= nil and cardFrame.Visible
end

local function refreshView()
	local state = ClientState.getState()
	local curLv = ClientState.getRebirthCount()
	local nextLv = curLv + 1

	local curTitle = ClientState.getRebirthTitle()
	local nextTitle = ClientState.getRebirthTitleForLevel(nextLv)
	local curMult = ClientState.getRebirthMultiplier()
	local nextMult = ClientState.getRebirthMultiplierForLevel(nextLv)
	local deltaMult = math.max(0.75, nextMult - curMult)

	local cost = ClientState.getNextRebirthCost()
	local cash = math.max(0, state.cash or 0)
	local ratio = if cost > 0 then math.clamp(cash / cost, 0, 1) else 1
	local pct = math.floor(ratio * 100)
	local canRebirth = cash >= cost

	if currentLevelLabel then
		currentLevelLabel.Text = string.format("Lv.%d • %s", curLv, curTitle)
	end
	if currentMultLabel then
		local goldPct = ClientState.getGoldenReceiptBonusPercent()
		if goldPct > 0 then
			currentMultLabel.Text = string.format("Komisi ×%.2f (+%d%% Struk Emas)", curMult, goldPct)
		else
			currentMultLabel.Text = string.format("Komisi ×%.2f", curMult)
		end
	end
	if deltaBadgeLabel then
		deltaBadgeLabel.Text = string.format("+%.2fx\nKOMISI!", deltaMult)
	end
	if nextLevelLabel then
		nextLevelLabel.Text = string.format("Lv.%d • %s", nextLv, nextTitle)
	end
	if nextMultLabel then
		if nextLv % 5 == 0 then
			nextMultLabel.Text = string.format("Komisi ×%.2f (Bonus Kelipatan 5!)", nextMult)
		elseif nextLv >= 2 then
			nextMultLabel.Text = string.format("Komisi ×%.2f (+50%% Modal Receh!)", nextMult)
		else
			nextMultLabel.Text = string.format("Komisi ×%.2f Permanen!", nextMult)
		end
	end

	if progressValueLabel then
		progressValueLabel.Text = string.format(
			"%s / %s (%d%%)",
			FormatUtil.formatRupiah(cash),
			FormatUtil.formatRupiah(cost),
			pct
		)
		progressValueLabel.TextColor3 = if canRebirth then Theme.Colors.PrimaryDark else Theme.Colors.TextMain
	end
	if progressFillBar then
		progressFillBar.Size = UDim2.fromScale(ratio, 1)
		progressFillBar.BackgroundColor3 = if canRebirth then Theme.Colors.Primary else Theme.Colors.Gold
	end

	if resetDrawerLineLabel then
		if nextLv >= 2 then
			resetDrawerLineLabel.Text = "• Stok Laci di-isi ulang modal awal (+50% BONUS Rebirth Lv.2+!)"
		else
			resetDrawerLineLabel.Text = "• Stok Laci dikembalikan ke modal awal (+50% jika Rebirth >= 2)"
		end
	end

	if confirmBtn then
		if canRebirth then
			confirmBtn.Active = true
			confirmBtn.BackgroundColor3 = Theme.Colors.Primary
			confirmBtn.TextColor3 = Theme.Colors.TextInverse
			confirmBtn.Text = "★ REBIRTH SEKARANG (" .. FormatUtil.formatRupiah(cost) .. ")"
		else
			local shortfall = math.max(0, cost - cash)
			confirmBtn.Active = false
			confirmBtn.BackgroundColor3 = Theme.Colors.BorderStrong
			confirmBtn.TextColor3 = Theme.Colors.TextInverse
			confirmBtn.Text = "REBIRTH SEKARANG (Kurang " .. FormatUtil.formatShortRupiah(shortfall) .. ")"
		end
	end
end

function RebirthModal.open()
	if not cardFrame then
		return
	end
	windowToken += 1
	local myToken = windowToken
	isOpen = true
	openRebirthCount = ClientState.getRebirthCount()

	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	refreshView()

	cardFrame.Position = UDim2.fromScale(0.5, 0.57)
	cardFrame.Visible = true
	if onOpenedCallback then
		onOpenedCallback()
	end

	local tw = TweenService:Create(
		cardFrame,
		TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.fromScale(0.5, 0.54) }
	)
	activeTween = tw
	tw.Completed:Connect(function()
		if windowToken == myToken and activeTween == tw then
			activeTween = nil
		end
	end)
	tw:Play()
end

function RebirthModal.close()
	if not cardFrame then
		return
	end
	local wasOpen = isOpen
	windowToken += 1
	isOpen = false

	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(cardFrame) then
		GuiService.SelectedObject = nil
	end

	cardFrame.Visible = false
	if wasOpen and onClosedCallback then
		onClosedCallback()
	end
end

function RebirthModal.toggle()
	if RebirthModal.isVisible() then
		RebirthModal.close()
	else
		RebirthModal.open()
	end
end

local function createBulletLine(parent: Instance, text: string, textColor: Color3, layoutOrder: number): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 26)
	lbl.BackgroundTransparency = 1
	lbl.AutoLocalize = false
	lbl.RichText = false
	lbl.Text = text
	lbl.TextColor3 = textColor
	lbl.Font = Theme.Fonts.Body
	lbl.TextSize = 12
	lbl.TextWrapped = true
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	lbl.LayoutOrder = layoutOrder
	lbl.Parent = parent
	return lbl
end

function RebirthModal.init(parentGui: ScreenGui)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	-- Modal 748x412 (<= 760x420, ZIndex = 23, pure Frame)
	local card = Instance.new("Frame")
	card.Name = "RebirthModal"
	card.Size = UDim2.fromOffset(748, 412)
	card.Position = UDim2.fromScale(0.5, 0.54)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Theme.Colors.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.SelectionGroup = true
	card.Visible = false
	card.ZIndex = 23
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.Gold, 2.2)
	Theme.attachModalScale(card, { baseWidth = 748, baseHeight = 412, posScaleY = 0.54 })
	cardFrame = card

	-- Header Hijau Zamrud Gelap + Aksen Emas
	local header = Instance.new("Frame")
	header.Name = "RebirthHeader"
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = Theme.Colors.PrimaryDark
	header.BorderSizePixel = 0
	header.Parent = card
	Theme.addCorner(header, 14)

	local headerFlat = Instance.new("Frame")
	headerFlat.Size = UDim2.new(1, 0, 0, 14)
	headerFlat.Position = UDim2.new(0, 0, 1, -14)
	headerFlat.BackgroundColor3 = Theme.Colors.PrimaryDark
	headerFlat.BorderSizePixel = 0
	headerFlat.Parent = header

	local goldLine = Instance.new("Frame")
	goldLine.Size = UDim2.new(1, 0, 0, 3)
	goldLine.Position = UDim2.new(0, 0, 1, -3)
	goldLine.BackgroundColor3 = Theme.Colors.Gold
	goldLine.BorderSizePixel = 0
	goldLine.Parent = header

	local hTitle = Instance.new("TextLabel")
	hTitle.Name = "HeaderTitle"
	hTitle.Size = UDim2.new(1, -72, 1, 0)
	hTitle.Position = UDim2.new(0, 16, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.AutoLocalize = false
	hTitle.RichText = false
	hTitle.Text = "★ NAIK LEVEL USAHA (REBIRTH)"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 16
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local closeBtn = Theme.createButton({
		Name = "CloseRebirthBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 36),
		Position = UDim2.new(1, -10, 0.5, -1),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		TextSize = 16,
		Radius = 8,
		Parent = header,
	})
	closeBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		RebirthModal.close()
	end)

	-- Body (Y = 56..400, height = 344)
	local body = Instance.new("Frame")
	body.Name = "RebirthBody"
	body.Size = UDim2.new(1, -28, 1, -68)
	body.Position = UDim2.new(0, 14, 0, 56)
	body.BackgroundTransparency = 1
	body.Parent = card

	-- 1. Strip Perbandingan Saat Ini -> Berikutnya (82px)
	local compareRow = Instance.new("Frame")
	compareRow.Name = "LevelCompareRow"
	compareRow.Size = UDim2.new(1, 0, 0, 82)
	compareRow.BackgroundTransparency = 1
	compareRow.Parent = body

	local curBox = Instance.new("Frame")
	curBox.Name = "CurrentTierCard"
	curBox.Size = UDim2.new(0.415, 0, 1, 0)
	curBox.BackgroundColor3 = Theme.Colors.SurfaceWhite
	curBox.BorderSizePixel = 0
	curBox.Parent = compareRow
	Theme.addCorner(curBox, 11)
	Theme.addStroke(curBox, Theme.Colors.Border, 1.5)
	Theme.addPadding(curBox, 8, 8, 12, 12)

	local curTag = Instance.new("TextLabel")
	curTag.Size = UDim2.new(1, 0, 0, 15)
	curTag.BackgroundTransparency = 1
	curTag.AutoLocalize = false
	curTag.RichText = false
	curTag.Text = "SAAT INI"
	curTag.TextColor3 = Theme.Colors.TextMuted
	curTag.Font = Theme.Fonts.Heading
	curTag.TextSize = 11
	curTag.TextXAlignment = Enum.TextXAlignment.Left
	curTag.Parent = curBox

	local curLvLbl = Instance.new("TextLabel")
	curLvLbl.Name = "CurrentLevelTitle"
	curLvLbl.Size = UDim2.new(1, 0, 0, 24)
	curLvLbl.Position = UDim2.new(0, 0, 0, 18)
	curLvLbl.BackgroundTransparency = 1
	curLvLbl.AutoLocalize = false
	curLvLbl.RichText = false
	curLvLbl.Text = "Lv.0 • Juragan Pemula"
	curLvLbl.TextColor3 = Theme.Colors.TextMain
	curLvLbl.Font = Theme.Fonts.Heading
	curLvLbl.TextSize = 15
	curLvLbl.TextTruncate = Enum.TextTruncate.AtEnd
	curLvLbl.TextXAlignment = Enum.TextXAlignment.Left
	curLvLbl.Parent = curBox
	currentLevelLabel = curLvLbl

	local curMultLbl = Instance.new("TextLabel")
	curMultLbl.Name = "CurrentMultText"
	curMultLbl.Size = UDim2.new(1, 0, 0, 18)
	curMultLbl.Position = UDim2.new(0, 0, 0, 44)
	curMultLbl.BackgroundTransparency = 1
	curMultLbl.AutoLocalize = false
	curMultLbl.RichText = false
	curMultLbl.Text = "Komisi ×1.00"
	curMultLbl.TextColor3 = Theme.Colors.PrimaryDark
	curMultLbl.Font = Theme.Fonts.SemiBold
	curMultLbl.TextSize = 12
	curMultLbl.TextTruncate = Enum.TextTruncate.AtEnd
	curMultLbl.TextXAlignment = Enum.TextXAlignment.Left
	curMultLbl.Parent = curBox
	currentMultLabel = curMultLbl

	-- Panah tengah + bonus multiplier
	local midBox = Instance.new("Frame")
	midBox.Name = "DeltaArrowBox"
	midBox.Size = UDim2.new(0.15, 0, 1, 0)
	midBox.Position = UDim2.new(0.425, 0, 0, 0)
	midBox.BackgroundColor3 = Theme.Colors.PrimarySoft
	midBox.BorderSizePixel = 0
	midBox.Parent = compareRow
	Theme.addCorner(midBox, 11)
	Theme.addStroke(midBox, Theme.Colors.Primary, 1.5)

	local arrowLbl = Instance.new("TextLabel")
	arrowLbl.Size = UDim2.new(1, 0, 0, 28)
	arrowLbl.Position = UDim2.new(0, 0, 0, 6)
	arrowLbl.BackgroundTransparency = 1
	arrowLbl.AutoLocalize = false
	arrowLbl.RichText = false
	arrowLbl.Text = "→"
	arrowLbl.TextColor3 = Theme.Colors.PrimaryDark
	arrowLbl.Font = Theme.Fonts.Heading
	arrowLbl.TextSize = 24
	arrowLbl.Parent = midBox

	local dLbl = Instance.new("TextLabel")
	dLbl.Name = "DeltaMultLabel"
	dLbl.Size = UDim2.new(1, -8, 0, 36)
	dLbl.Position = UDim2.new(0, 4, 0, 36)
	dLbl.BackgroundTransparency = 1
	dLbl.AutoLocalize = false
	dLbl.RichText = false
	dLbl.Text = "+0.75x\nKOMISI!"
	dLbl.TextColor3 = Theme.Colors.PrimaryDark
	dLbl.Font = Theme.Fonts.Heading
	dLbl.TextSize = 12
	dLbl.TextWrapped = true
	dLbl.Parent = midBox
	deltaBadgeLabel = dLbl

	-- Box Berikutnya (Emas hangat)
	local nextBox = Instance.new("Frame")
	nextBox.Name = "NextTierCard"
	nextBox.Size = UDim2.new(0.415, 0, 1, 0)
	nextBox.Position = UDim2.new(1, 0, 0, 0)
	nextBox.AnchorPoint = Vector2.new(1, 0)
	nextBox.BackgroundColor3 = Theme.Colors.GoldSoft
	nextBox.BorderSizePixel = 0
	nextBox.Parent = compareRow
	Theme.addCorner(nextBox, 11)
	Theme.addStroke(nextBox, Theme.Colors.Gold, 2)
	Theme.addPadding(nextBox, 8, 8, 12, 12)

	local nextTag = Instance.new("TextLabel")
	nextTag.Size = UDim2.new(1, 0, 0, 15)
	nextTag.BackgroundTransparency = 1
	nextTag.AutoLocalize = false
	nextTag.RichText = false
	nextTag.Text = "★ BERIKUTNYA"
	nextTag.TextColor3 = Theme.Colors.GoldText
	nextTag.Font = Theme.Fonts.Heading
	nextTag.TextSize = 11
	nextTag.TextXAlignment = Enum.TextXAlignment.Left
	nextTag.Parent = nextBox

	local nextLvLbl = Instance.new("TextLabel")
	nextLvLbl.Name = "NextLevelTitle"
	nextLvLbl.Size = UDim2.new(1, 0, 0, 24)
	nextLvLbl.Position = UDim2.new(0, 0, 0, 18)
	nextLvLbl.BackgroundTransparency = 1
	nextLvLbl.AutoLocalize = false
	nextLvLbl.RichText = false
	nextLvLbl.Text = "Lv.1 • Juragan Kampung"
	nextLvLbl.TextColor3 = Theme.Colors.TextMain
	nextLvLbl.Font = Theme.Fonts.Heading
	nextLvLbl.TextSize = 15
	nextLvLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nextLvLbl.TextXAlignment = Enum.TextXAlignment.Left
	nextLvLbl.Parent = nextBox
	nextLevelLabel = nextLvLbl

	local nextMultLbl = Instance.new("TextLabel")
	nextMultLbl.Name = "NextMultText"
	nextMultLbl.Size = UDim2.new(1, 0, 0, 18)
	nextMultLbl.Position = UDim2.new(0, 0, 0, 44)
	nextMultLbl.BackgroundTransparency = 1
	nextMultLbl.AutoLocalize = false
	nextMultLbl.RichText = false
	nextMultLbl.Text = "Komisi ×1.75 Permanen!"
	nextMultLbl.TextColor3 = Theme.Colors.GoldText
	nextMultLbl.Font = Theme.Fonts.Heading
	nextMultLbl.TextSize = 12
	nextMultLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nextMultLbl.TextXAlignment = Enum.TextXAlignment.Left
	nextMultLbl.Parent = nextBox
	nextMultLabel = nextMultLbl

	-- 2. Bar Progres Saldo Menuju nextRebirthCost (44px)
	local progBox = Instance.new("Frame")
	progBox.Name = "RebirthProgressBox"
	progBox.Size = UDim2.new(1, 0, 0, 44)
	progBox.Position = UDim2.new(0, 0, 0, 90)
	progBox.BackgroundColor3 = Theme.Colors.SurfaceWhite
	progBox.BorderSizePixel = 0
	progBox.Parent = body
	Theme.addCorner(progBox, 10)
	Theme.addStroke(progBox, Theme.Colors.Border, 1.3)
	Theme.addPadding(progBox, 6, 6, 12, 12)

	local progTitle = Instance.new("TextLabel")
	progTitle.Size = UDim2.new(0.42, 0, 0, 16)
	progTitle.BackgroundTransparency = 1
	progTitle.AutoLocalize = false
	progTitle.RichText = false
	progTitle.Text = "PROGRES SALDO REBIRTH:"
	progTitle.TextColor3 = Theme.Colors.TextMuted
	progTitle.Font = Theme.Fonts.Heading
	progTitle.TextSize = 12
	progTitle.TextXAlignment = Enum.TextXAlignment.Left
	progTitle.Parent = progBox

	local progVal = Instance.new("TextLabel")
	progVal.Name = "ProgressValueText"
	progVal.Size = UDim2.new(0.58, 0, 0, 16)
	progVal.Position = UDim2.new(0.42, 0, 0, 0)
	progVal.BackgroundTransparency = 1
	progVal.AutoLocalize = false
	progVal.RichText = false
	progVal.Text = "Rp0 / Rp1.000.000 (0%)"
	progVal.TextColor3 = Theme.Colors.TextMain
	progVal.Font = Theme.Fonts.Heading
	progVal.TextSize = 12
	progVal.TextXAlignment = Enum.TextXAlignment.Right
	progVal.Parent = progBox
	progressValueLabel = progVal

	local barTrack = Instance.new("Frame")
	barTrack.Name = "ProgressTrack"
	barTrack.Size = UDim2.new(1, 0, 0, 11)
	barTrack.Position = UDim2.new(0, 0, 1, -11)
	barTrack.BackgroundColor3 = Theme.Colors.SurfaceSubtle
	barTrack.BorderSizePixel = 0
	barTrack.Parent = progBox
	Theme.addCorner(barTrack, 5)

	local barFill = Instance.new("Frame")
	barFill.Name = "ProgressFill"
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Theme.Colors.Gold
	barFill.BorderSizePixel = 0
	barFill.Parent = barTrack
	Theme.addCorner(barFill, 5)
	progressFillBar = barFill

	-- 3. Dua Kolom Berdampingan: YANG DI-RESET vs YANG DISIMPAN (QoL AMAN!) (154px)
	local columnsRow = Instance.new("Frame")
	columnsRow.Name = "ResetVsKeptRow"
	columnsRow.Size = UDim2.new(1, 0, 0, 154)
	columnsRow.Position = UDim2.new(0, 0, 0, 138)
	columnsRow.BackgroundTransparency = 1
	columnsRow.Parent = body

	-- Kolom Kiri (Merah/Oranye lembut): YANG DI-RESET
	local leftCol = Instance.new("Frame")
	leftCol.Name = "ResetColumn"
	leftCol.Size = UDim2.new(0.488, 0, 1, 0)
	leftCol.BackgroundColor3 = Theme.Colors.WarnSoft
	leftCol.BorderSizePixel = 0
	leftCol.Parent = columnsRow
	Theme.addCorner(leftCol, 11)
	Theme.addStroke(leftCol, Theme.Colors.Warn, 1.6)
	Theme.addPadding(leftCol, 8, 8, 11, 11)

	local resetBadge = Instance.new("TextLabel")
	resetBadge.Size = UDim2.new(1, 0, 0, 22)
	resetBadge.BackgroundColor3 = Theme.Colors.DangerSoft
	resetBadge.AutoLocalize = false
	resetBadge.RichText = false
	resetBadge.Text = "YANG DI-RESET"
	resetBadge.TextColor3 = Theme.Colors.Danger
	resetBadge.Font = Theme.Fonts.Heading
	resetBadge.TextSize = 12
	resetBadge.Parent = leftCol
	Theme.addCorner(resetBadge, 6)

	local resetList = Instance.new("Frame")
	resetList.Size = UDim2.new(1, 0, 1, -28)
	resetList.Position = UDim2.new(0, 0, 0, 28)
	resetList.BackgroundTransparency = 1
	resetList.Parent = leftCol

	local resetLayout = Instance.new("UIListLayout")
	resetLayout.FillDirection = Enum.FillDirection.Vertical
	resetLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	resetLayout.Padding = UDim.new(0, 2)
	resetLayout.SortOrder = Enum.SortOrder.LayoutOrder
	resetLayout.Parent = resetList

	createBulletLine(resetList, "• Saldo Komisi kembali ke Rp0", Theme.Colors.TextMain, 1)
	createBulletLine(resetList, "• Upgrade Dasar & Cabang (PC, Printer, AC, Lahan)", Theme.Colors.TextMain, 2)
	createBulletLine(resetList, "• Pegawai Kasir sementara & Nampan Komisi", Theme.Colors.TextMain, 3)
	resetDrawerLineLabel = createBulletLine(
		resetList,
		"• Stok Laci dikembalikan ke modal awal (+50% jika Rebirth >= 2)",
		Theme.Colors.GoldText,
		4
	)

	-- Kolom Kanan (Hijau Emerald): YANG DISIMPAN (QoL AMAN!)
	local rightCol = Instance.new("Frame")
	rightCol.Name = "KeptColumn"
	rightCol.Size = UDim2.new(0.488, 0, 1, 0)
	rightCol.Position = UDim2.new(1, 0, 0, 0)
	rightCol.AnchorPoint = Vector2.new(1, 0)
	rightCol.BackgroundColor3 = Theme.Colors.PrimarySoft
	rightCol.BorderSizePixel = 0
	rightCol.Parent = columnsRow
	Theme.addCorner(rightCol, 11)
	Theme.addStroke(rightCol, Theme.Colors.Primary, 1.6)
	Theme.addPadding(rightCol, 8, 8, 11, 11)

	local keptBadge = Instance.new("TextLabel")
	keptBadge.Size = UDim2.new(1, 0, 0, 22)
	keptBadge.BackgroundColor3 = Theme.Colors.Primary
	keptBadge.AutoLocalize = false
	keptBadge.RichText = false
	keptBadge.Text = "✓ YANG DISIMPAN (QoL AMAN!)"
	keptBadge.TextColor3 = Theme.Colors.TextInverse
	keptBadge.Font = Theme.Fonts.Heading
	keptBadge.TextSize = 12
	keptBadge.Parent = rightCol
	Theme.addCorner(keptBadge, 6)

	local keptList = Instance.new("Frame")
	keptList.Size = UDim2.new(1, 0, 1, -28)
	keptList.Position = UDim2.new(0, 0, 0, 28)
	keptList.BackgroundTransparency = 1
	keptList.Parent = rightCol

	local keptLayout = Instance.new("UIListLayout")
	keptLayout.FillDirection = Enum.FillDirection.Vertical
	keptLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	keptLayout.Padding = UDim.new(0, 2)
	keptLayout.SortOrder = Enum.SortOrder.LayoutOrder
	keptLayout.Parent = keptList

	createBulletLine(keptList, "• Upgrade QRIS & Kapasitas Laci Kas tetap aktif!", Theme.Colors.PrimaryDark, 1)
	createBulletLine(keptList, "• Nama Loket, Reputasi & Statistik Layanan", Theme.Colors.PrimaryDark, 2)
	createBulletLine(keptList, "• Koleksi Buku Warga & Bonus Struk Emas", Theme.Colors.PrimaryDark, 3)
	createBulletLine(keptList, "• Streak 7 Hari, Misi, Kode Promo & Pengaturan", Theme.Colors.PrimaryDark, 4)

	-- 4. Baris Tombol Konfirmasi Bawah (44px ramah jempol)
	local actionRow = Instance.new("Frame")
	actionRow.Name = "RebirthActionRow"
	actionRow.Size = UDim2.new(1, 0, 0, 44)
	actionRow.Position = UDim2.new(0, 0, 1, 0)
	actionRow.AnchorPoint = Vector2.new(0, 1)
	actionRow.BackgroundTransparency = 1
	actionRow.Parent = body

	local cancelBtn = Theme.createButton({
		Name = "CancelRebirthBtn",
		Text = "Nanti Dulu",
		Size = UDim2.fromOffset(152, 44),
		Position = UDim2.new(0, 0, 0, 0),
		BgColor = Theme.Colors.SurfaceSubtle,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.SemiBold,
		TextSize = 14,
		Radius = 10,
		Parent = actionRow,
	})
	Theme.addStroke(cancelBtn, Theme.Colors.BorderStrong, 1.3)
	cancelBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		RebirthModal.close()
	end)

	local doRebirthBtn = Theme.createButton({
		Name = "ConfirmRebirthBtn",
		Text = "★ REBIRTH SEKARANG",
		Size = UDim2.new(1, -164, 0, 44),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = Theme.Colors.BorderStrong,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 15,
		Radius = 10,
		Parent = actionRow,
	})
	doRebirthBtn.AutoLocalize = false
	doRebirthBtn.RichText = false
	doRebirthBtn.Active = false
	Theme.addStroke(doRebirthBtn, Theme.Colors.Gold, 1.6)
	doRebirthBtn.MouseButton1Click:Connect(function()
		if not ClientState.canAffordRebirth() then
			return
		end
		local now = os.clock()
		if now - lastSubmitAt < 1.2 then
			return
		end
		lastSubmitAt = now
		AudioController.play("sfx_ui_click")
		ClientState.requestRebirth()
	end)
	confirmBtn = doRebirthBtn

	ClientState.onStateChanged(function(st)
		if isOpen then
			if (st.rebirthCount or 0) > openRebirthCount then
				RebirthModal.close()
			else
				refreshView()
			end
		end
	end)
end

return RebirthModal
