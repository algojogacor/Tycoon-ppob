--!strict
-- LoketNameModal.luau
-- Kartu pemilihan nama loket PPOB pemain (hangat gaya kampung Indonesia, ramah jempol HP, <=340px).
-- Terbuka otomatis sekali setelah StateSync awal bila loket belum diberi nama,
-- dan dapat dibuka kapan saja lewat tombol "NAMA LOKET" di HUD / "UBAH NAMA LOKET" di Upgrade Drawer.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local ClientState = require(script.Parent.Parent.ClientState)
local AudioController = require(script.Parent.Parent.AudioController)
local HUDController = require(script.Parent.HUDController)
local Theme = require(script.Parent.Theme)

local LoketNameModal = {}

local MIN_NAME_LEN = 3
local MAX_NAME_LEN = 22
local SUBMIT_DEBOUNCE_SEC = 0.25
local SUBMIT_TIMEOUT_SEC = 5.0

local PRESET_NAMES: { string } = {
	"Loket Berkah",
	"Loket Amanah",
	"Loket Mandiri Jaya",
	"Kios Pulsa Rakyat",
	"Loket Sumber Rejeki",
	"PPOB Sahabat Warga",
}

local cardFrame: Frame? = nil
local headerTitleLabel: TextLabel? = nil
local subtitleLabel: TextLabel? = nil
local counterLabel: TextLabel? = nil
local inputBorderStroke: UIStroke? = nil
local nameInput: TextBox? = nil
local clearInputBtn: TextButton? = nil
local statusLabel: TextLabel? = nil
local submitBtn: TextButton? = nil

type PresetChipWidgets = {
	preset: string,
	button: TextButton,
	stroke: UIStroke,
}
local presetChips: { PresetChipWidgets } = {}

local isOpen = false
local isSubmitting = false
local hasAutoOpenedOnce = false
local windowToken = 0
local submitToken = 0
local lastKeyboardSubmitAt = 0
local activeTween: Tween? = nil
local submitPreviousName = ""
local pendingSubmittedName: string? = nil
local onCloseCallback: (() -> ())? = nil

local function cleanLoketName(raw: string): string
	local stripped = string.gsub(raw, "[%c]", "")
	local trimmed = string.match(stripped, "^%s*(.-)%s*$") or ""
	local collapsed = string.gsub(trimmed, "%s+", " ")
	return collapsed
end

local function getGangLabel(state: ClientState.SyncedState): string
	local stateGang = state.gangName
	if typeof(stateGang) == "string" and stateGang ~= "" then
		return stateGang
	end
	local plotIndex = state.plotIndex
	if plotIndex then
		local plots = Workspace:FindFirstChild("Plots")
		local plot = plots and plots:FindFirstChild("Plot_" .. tostring(plotIndex))
		local gangAttr = plot and plot:GetAttribute("GangName")
		if typeof(gangAttr) == "string" and gangAttr ~= "" then
			return gangAttr
		end
	end
	return "Kampung"
end

local function setStatus(text: string, color: Color3?)
	if not statusLabel then
		return
	end
	statusLabel.Text = text
	statusLabel.TextColor3 = color or Theme.Colors.TextMuted
end

local function refreshHeaderFromState(state: ClientState.SyncedState)
	local plotNum = state.plotIndex or 1
	local gangLabel = getGangLabel(state)
	local hasExisting = typeof(state.loketName) == "string" and state.loketName ~= ""

	if headerTitleLabel then
		headerTitleLabel.Text = if hasExisting then "UBAH NAMA LOKET PPOB KAMU" else "BERI NAMA LOKET PPOB KAMU"
	end
	if subtitleLabel then
		subtitleLabel.Text = string.format("Kavlingmu berada di mulut %s (Loket #%d)", gangLabel, plotNum)
	end
end

local function refreshFormVisuals(preserveStatus: boolean?)
	if not nameInput then
		return
	end
	local raw = nameInput.Text
	local cleaned = cleanLoketName(raw)
	local len = #cleaned
	local isValid = len >= MIN_NAME_LEN and len <= MAX_NAME_LEN
	local state = ClientState.getState()
	local hasExisting = typeof(state.loketName) == "string" and state.loketName ~= ""

	if clearInputBtn then
		clearInputBtn.Visible = #raw > 0 and not isSubmitting
	end

	if counterLabel then
		counterLabel.Text = string.format("%d/%d (%d–%d karakter)", len, MAX_NAME_LEN, MIN_NAME_LEN, MAX_NAME_LEN)
		if len == 0 then
			counterLabel.TextColor3 = Theme.Colors.TextMuted
		elseif isValid then
			counterLabel.TextColor3 = Theme.Colors.PrimaryDark
		else
			counterLabel.TextColor3 = Theme.Colors.Danger
		end
	end

	if inputBorderStroke then
		if len > 0 and not isValid then
			inputBorderStroke.Color = Theme.Colors.Danger
			inputBorderStroke.Thickness = 1.8
		elseif nameInput:IsFocused() or isValid then
			inputBorderStroke.Color = Theme.Colors.Primary
			inputBorderStroke.Thickness = 1.8
		else
			inputBorderStroke.Color = Theme.Colors.BorderStrong
			inputBorderStroke.Thickness = 1.5
		end
	end

	local lowered = string.lower(cleaned)
	for _, chip in ipairs(presetChips) do
		local selected = lowered ~= "" and lowered == string.lower(chip.preset)
		if selected then
			chip.button.BackgroundColor3 = Theme.Colors.PrimarySoft
			chip.button.TextColor3 = Theme.Colors.PrimaryDark
			chip.stroke.Color = Theme.Colors.Primary
			chip.stroke.Thickness = 1.8
		else
			chip.button.BackgroundColor3 = Theme.Colors.SurfaceWhite
			chip.button.TextColor3 = Theme.Colors.TextMain
			chip.stroke.Color = Theme.Colors.Border
			chip.stroke.Thickness = 1.2
		end
	end

	if submitBtn then
		if isSubmitting then
			submitBtn.Active = false
			submitBtn.BackgroundColor3 = Theme.Colors.BorderStrong
			submitBtn.TextColor3 = Theme.Colors.TextInverse
			submitBtn.Text = "MENYIMPAN NAMA LOKET..."
		elseif isValid then
			submitBtn.Active = true
			submitBtn.BackgroundColor3 = Theme.Colors.Primary
			submitBtn.TextColor3 = Theme.Colors.TextInverse
			submitBtn.Text = if hasExisting then "SIMPAN NAMA LOKET" else "SIMPAN & MULAI"
		else
			submitBtn.Active = false
			submitBtn.BackgroundColor3 = Theme.Colors.BorderStrong
			submitBtn.TextColor3 = Theme.Colors.TextInverse
			submitBtn.Text = if hasExisting then "SIMPAN NAMA LOKET" else "SIMPAN & MULAI"
		end
	end

	if not isSubmitting and not preserveStatus then
		if len == 0 then
			setStatus("Nama loketmu langsung tampil di papan 3D depan kavling.", Theme.Colors.TextMuted)
		elseif len < MIN_NAME_LEN then
			setStatus(string.format("Nama terlalu pendek — minimal %d karakter.", MIN_NAME_LEN), Theme.Colors.Danger)
		elseif len > MAX_NAME_LEN then
			setStatus(string.format("Nama terlalu panjang — maksimal %d karakter.", MAX_NAME_LEN), Theme.Colors.Danger)
		else
			setStatus("Siap tampil di papan 3D loket & spanduk kampung!", Theme.Colors.PrimaryDark)
		end
	end
end

function LoketNameModal.onClosed(cb: () -> ())
	onCloseCallback = cb
end

function LoketNameModal.isVisible(): boolean
	return isOpen and cardFrame ~= nil and cardFrame.Visible
end

function LoketNameModal.close()
	if not cardFrame then
		return
	end
	local wasOpen = isOpen
	windowToken += 1
	isOpen = false
	isSubmitting = false
	pendingSubmittedName = nil

	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	if nameInput and nameInput:IsFocused() then
		nameInput:ReleaseFocus()
	end

	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(cardFrame) then
		GuiService.SelectedObject = nil
	end

	cardFrame.Visible = false
	HUDController.setNameModalOpen(false)

	if wasOpen and onCloseCallback then
		onCloseCallback()
	end
end

function LoketNameModal.submitName(rawText: string)
	if isSubmitting then
		return
	end
	local cleaned = cleanLoketName(rawText)
	if #cleaned < MIN_NAME_LEN then
		setStatus(string.format("Ketik minimal %d karakter atau tap salah satu pilihan cepat!", MIN_NAME_LEN), Theme.Colors.Danger)
		return
	end
	if #cleaned > MAX_NAME_LEN then
		setStatus(string.format("Nama loket maksimal %d karakter ya!", MAX_NAME_LEN), Theme.Colors.Danger)
		return
	end

	local state = ClientState.getState()
	local rawExisting = state.loketName
	local currentName = if typeof(rawExisting) == "string" then rawExisting else ""
	if currentName ~= "" and cleaned == currentName then
		AudioController.play("sfx_ui_click")
		LoketNameModal.close()
		return
	end

	AudioController.play("sfx_ui_click")
	isSubmitting = true
	submitToken += 1
	local mySubmitToken = submitToken
	submitPreviousName = currentName
	pendingSubmittedName = cleaned

	setStatus("Memeriksa & memasang nama loket ke papan 3D...", Theme.Colors.GoldText)
	refreshFormVisuals(true)

	ClientState.fireServer(RemotesContract.ClientToServer.RequestSetLoketName, cleaned)

	task.delay(SUBMIT_TIMEOUT_SEC, function()
		if isSubmitting and submitToken == mySubmitToken then
			isSubmitting = false
			pendingSubmittedName = nil
			setStatus("Belum ada balasan server — silakan coba simpan lagi.", Theme.Colors.Warn)
			refreshFormVisuals(true)
		end
	end)
end

function LoketNameModal.open(prefillText: string?)
	if not cardFrame or not nameInput then
		return
	end
	windowToken += 1
	local myToken = windowToken
	isOpen = true
	isSubmitting = false
	pendingSubmittedName = nil

	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	local state = ClientState.getState()
	refreshHeaderFromState(state)

	local existingName = state.loketName
	if prefillText ~= nil then
		nameInput.Text = prefillText
	elseif typeof(existingName) == "string" and existingName ~= "" then
		nameInput.Text = existingName
	else
		nameInput.Text = ""
	end

	HUDController.setNameModalOpen(true)
	refreshFormVisuals()

	cardFrame.Position = UDim2.fromScale(0.5, 0.55)
	cardFrame.Visible = true
	local tw = TweenService:Create(
		cardFrame,
		TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.fromScale(0.5, 0.52) }
	)
	activeTween = tw
	tw.Completed:Connect(function()
		if windowToken == myToken and activeTween == tw then
			activeTween = nil
		end
	end)
	tw:Play()
end

local function handleStateUpdated(state: ClientState.SyncedState)
	if isOpen then
		refreshHeaderFromState(state)
	end

	local rawSynced = state.loketName
	local syncedName = if typeof(rawSynced) == "string" then rawSynced else ""

	if isSubmitting and syncedName ~= "" then
		local pending = pendingSubmittedName
		local changedFromPrev = submitPreviousName == "" or syncedName ~= submitPreviousName
		local matchesPending = pending ~= nil and string.lower(syncedName) == string.lower(pending)
		if changedFromPrev or matchesPending then
			isSubmitting = false
			pendingSubmittedName = nil
			if isOpen then
				LoketNameModal.close()
			end
			return
		end
	end

	if not hasAutoOpenedOnce and state.plotIndex ~= nil then
		if syncedName ~= "" then
			hasAutoOpenedOnce = true
		elseif not HUDController.isTransactionModalOpen() then
			hasAutoOpenedOnce = true
			LoketNameModal.open("")
		end
	end
end

function LoketNameModal.init(parentGui: ScreenGui)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	-- Kartu kompak ramah HP lanskap (600x332 <= 340px, plain Frame tanpa CanvasGroup / backdrop fullscreen)
	local card = Instance.new("Frame")
	card.Name = "LoketNameModal"
	card.Size = UDim2.fromOffset(600, 332)
	card.Position = UDim2.fromScale(0.5, 0.52)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Theme.Colors.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.SelectionGroup = true
	card.Visible = false
	card.ZIndex = 24
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.Primary, 2)
	Theme.attachModalScale(card, { baseWidth = 600, baseHeight = 332, posScaleY = 0.52 })
	cardFrame = card

	-- Header hijau loket hangat + aksen kuning spanduk kampung
	local header = Instance.new("Frame")
	header.Name = "ModalHeader"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = Theme.Colors.Primary
	header.BorderSizePixel = 0
	header.Parent = card
	Theme.addCorner(header, 14)

	local headerFlat = Instance.new("Frame")
	headerFlat.Size = UDim2.new(1, 0, 0, 14)
	headerFlat.Position = UDim2.new(0, 0, 1, -14)
	headerFlat.BackgroundColor3 = Theme.Colors.Primary
	headerFlat.BorderSizePixel = 0
	headerFlat.Parent = header

	local goldStripe = Instance.new("Frame")
	goldStripe.Name = "GoldAccentBar"
	goldStripe.Size = UDim2.new(1, 0, 0, 3)
	goldStripe.Position = UDim2.new(0, 0, 1, -3)
	goldStripe.BackgroundColor3 = Theme.Colors.Gold
	goldStripe.BorderSizePixel = 0
	goldStripe.Parent = header

	local hTitle = Instance.new("TextLabel")
	hTitle.Name = "HeaderTitle"
	hTitle.Size = UDim2.new(1, -70, 0, 22)
	hTitle.Position = UDim2.new(0, 16, 0, 7)
	hTitle.BackgroundTransparency = 1
	hTitle.Text = "BERI NAMA LOKET PPOB KAMU"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 16
	hTitle.TextTruncate = Enum.TextTruncate.AtEnd
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header
	headerTitleLabel = hTitle

	local hSub = Instance.new("TextLabel")
	hSub.Name = "GangSubtitle"
	hSub.Size = UDim2.new(1, -70, 0, 18)
	hSub.Position = UDim2.new(0, 16, 0, 30)
	hSub.BackgroundTransparency = 1
	hSub.AutoLocalize = false
	hSub.RichText = false
	hSub.Text = "Kavlingmu berada di mulut Kampung (Loket #1)"
	hSub.TextColor3 = Color3.fromRGB(224, 246, 236)
	hSub.Font = Theme.Fonts.Body
	hSub.TextSize = 12
	hSub.TextTruncate = Enum.TextTruncate.AtEnd
	hSub.TextXAlignment = Enum.TextXAlignment.Left
	hSub.Parent = header
	subtitleLabel = hSub

	local closeBtn = Theme.createButton({
		Name = "CloseLoketNameBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 36),
		Position = UDim2.new(1, -10, 0.5, -1),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.PrimaryDark,
		TextColor = Theme.Colors.TextInverse,
		TextSize = 15,
		Radius = 8,
		Parent = header,
	})
	closeBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		LoketNameModal.close()
	end)

	-- Body (258px)
	local body = Instance.new("Frame")
	body.Name = "ModalBody"
	body.Size = UDim2.new(1, -32, 1, -70)
	body.Position = UDim2.new(0, 16, 0, 62)
	body.BackgroundTransparency = 1
	body.Parent = card

	-- Baris 1: Label Input + Penghitung Karakter + TextBox
	local inputHeaderRow = Instance.new("Frame")
	inputHeaderRow.Size = UDim2.new(1, 0, 0, 16)
	inputHeaderRow.BackgroundTransparency = 1
	inputHeaderRow.Parent = body

	local inputCap = Instance.new("TextLabel")
	inputCap.Size = UDim2.new(0.55, 0, 1, 0)
	inputCap.BackgroundTransparency = 1
	inputCap.Text = "NAMA LOKET PILIHANMU"
	inputCap.TextColor3 = Theme.Colors.TextMuted
	inputCap.Font = Theme.Fonts.Heading
	inputCap.TextSize = 11
	inputCap.TextXAlignment = Enum.TextXAlignment.Left
	inputCap.Parent = inputHeaderRow

	local countLbl = Instance.new("TextLabel")
	countLbl.Name = "CharCounter"
	countLbl.Size = UDim2.new(0.45, 0, 1, 0)
	countLbl.Position = UDim2.new(0.55, 0, 0, 0)
	countLbl.BackgroundTransparency = 1
	countLbl.Text = "0/22 (3–22 karakter)"
	countLbl.TextColor3 = Theme.Colors.TextMuted
	countLbl.Font = Theme.Fonts.SemiBold
	countLbl.TextSize = 11
	countLbl.TextXAlignment = Enum.TextXAlignment.Right
	countLbl.Parent = inputHeaderRow
	counterLabel = countLbl

	local inputWrap = Instance.new("Frame")
	inputWrap.Name = "InputWrapper"
	inputWrap.Size = UDim2.new(1, 0, 0, 42)
	inputWrap.Position = UDim2.new(0, 0, 0, 20)
	inputWrap.BackgroundColor3 = Theme.Colors.SurfaceWhite
	inputWrap.BorderSizePixel = 0
	inputWrap.Parent = body
	Theme.addCorner(inputWrap, 10)
	inputBorderStroke = Theme.addStroke(inputWrap, Theme.Colors.BorderStrong, 1.5)

	local textBox = Instance.new("TextBox")
	textBox.Name = "LoketNameInput"
	textBox.Size = UDim2.new(1, -56, 1, 0)
	textBox.Position = UDim2.new(0, 12, 0, 0)
	textBox.BackgroundTransparency = 1
	textBox.Text = ""
	textBox.PlaceholderText = "Ketik nama loketmu (mis. Loket Arya Jaya)..."
	textBox.PlaceholderColor3 = Theme.Colors.TextMuted
	textBox.TextColor3 = Theme.Colors.TextMain
	textBox.Font = Theme.Fonts.SemiBold
	textBox.TextSize = 15
	textBox.TextXAlignment = Enum.TextXAlignment.Left
	textBox.ClearTextOnFocus = false
	textBox.AutoLocalize = false
	textBox.RichText = false
	textBox.ClipsDescendants = true
	textBox.Parent = inputWrap
	nameInput = textBox

	local clearBtn = Theme.createButton({
		Name = "ClearNameBtn",
		Text = "×",
		Size = UDim2.fromOffset(34, 34),
		Position = UDim2.new(1, -7, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.SurfaceSubtle,
		TextColor = Theme.Colors.TextMuted,
		Font = Theme.Fonts.Heading,
		TextSize = 16,
		Radius = 7,
		Parent = inputWrap,
	})
	clearBtn.Visible = false
	clearBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		textBox.Text = ""
		refreshFormVisuals()
	end)
	clearInputBtn = clearBtn

	-- Submit deduplikasi untuk FocusLost(enterPressed) & ReturnPressedFromOnScreenKeyboard (roblox-ui)
	local function handleKeyboardSubmit()
		local now = os.clock()
		if now - lastKeyboardSubmitAt < SUBMIT_DEBOUNCE_SEC then
			return
		end
		lastKeyboardSubmitAt = now
		LoketNameModal.submitName(textBox.Text)
	end

	textBox:GetPropertyChangedSignal("Text"):Connect(function()
		refreshFormVisuals(false)
	end)
	textBox.Focused:Connect(function()
		refreshFormVisuals(true)
	end)
	textBox.FocusLost:Connect(function(enterPressed: boolean)
		refreshFormVisuals(true)
		if enterPressed then
			handleKeyboardSubmit()
		end
	end)
	textBox.ReturnPressedFromOnScreenKeyboard:Connect(function()
		handleKeyboardSubmit()
	end)

	-- Baris 2: 6 Preset Chip Bahasa Indonesia (2x3 grid ramah jempol)
	local presetCap = Instance.new("TextLabel")
	presetCap.Size = UDim2.new(1, 0, 0, 16)
	presetCap.Position = UDim2.new(0, 0, 0, 70)
	presetCap.BackgroundTransparency = 1
	presetCap.Text = "ATAU PILIH CEPAT (1 TAP ISI, TAP LAGI UNTUK LANGSUNG BUKA):"
	presetCap.TextColor3 = Theme.Colors.GoldText
	presetCap.Font = Theme.Fonts.Heading
	presetCap.TextSize = 11
	presetCap.TextXAlignment = Enum.TextXAlignment.Left
	presetCap.Parent = body

	local chipGridHolder = Instance.new("Frame")
	chipGridHolder.Name = "PresetChipsGrid"
	chipGridHolder.Size = UDim2.new(1, 0, 0, 94)
	chipGridHolder.Position = UDim2.new(0, 0, 0, 90)
	chipGridHolder.BackgroundTransparency = 1
	chipGridHolder.Parent = body

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.322, 0, 0, 42)
	grid.CellPadding = UDim2.new(0.017, 0, 0, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = chipGridHolder

	table.clear(presetChips)
	for idx, presetName in ipairs(PRESET_NAMES) do
		local chipBtn = Theme.createButton({
			Name = "PresetChip_" .. tostring(idx),
			Text = presetName,
			Size = UDim2.fromOffset(170, 42),
			BgColor = Theme.Colors.SurfaceWhite,
			TextColor = Theme.Colors.TextMain,
			Font = Theme.Fonts.SemiBold,
			TextSize = 13,
			Radius = 9,
			LayoutOrder = idx,
			Parent = chipGridHolder,
		})
		chipBtn.AutoLocalize = false
		chipBtn.RichText = false
		chipBtn.TextTruncate = Enum.TextTruncate.AtEnd
		local chipStroke = Theme.addStroke(chipBtn, Theme.Colors.Border, 1.2)
		Theme.addPadding(chipBtn, 0, 0, 8, 8)

		chipBtn.MouseButton1Click:Connect(function()
			if isSubmitting then
				return
			end
			local alreadyPicked = string.lower(cleanLoketName(textBox.Text)) == string.lower(presetName)
			if alreadyPicked then
				LoketNameModal.submitName(presetName)
			else
				AudioController.play("sfx_ui_click")
				textBox.Text = presetName
				refreshFormVisuals()
			end
		end)

		table.insert(presetChips, {
			preset = presetName,
			button = chipBtn,
			stroke = chipStroke,
		})
	end

	-- Baris 3: Status & Tombol Aksi
	local stLbl = Instance.new("TextLabel")
	stLbl.Name = "StatusText"
	stLbl.Size = UDim2.new(1, 0, 0, 18)
	stLbl.Position = UDim2.new(0, 0, 0, 192)
	stLbl.BackgroundTransparency = 1
	stLbl.AutoLocalize = false
	stLbl.RichText = false
	stLbl.Text = "Nama loketmu langsung tampil di papan 3D depan kavling."
	stLbl.TextColor3 = Theme.Colors.TextMuted
	stLbl.Font = Theme.Fonts.SemiBold
	stLbl.TextSize = 12
	stLbl.TextTruncate = Enum.TextTruncate.AtEnd
	stLbl.TextXAlignment = Enum.TextXAlignment.Left
	stLbl.Parent = body
	statusLabel = stLbl

	local actionRow = Instance.new("Frame")
	actionRow.Name = "ActionButtonsRow"
	actionRow.Size = UDim2.new(1, 0, 0, 42)
	actionRow.Position = UDim2.new(0, 0, 1, 0)
	actionRow.AnchorPoint = Vector2.new(0, 1)
	actionRow.BackgroundTransparency = 1
	actionRow.Parent = body

	local laterBtn = Theme.createButton({
		Name = "CancelLoketNameBtn",
		Text = "Nanti Saja",
		Size = UDim2.new(0.32, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BgColor = Theme.Colors.SurfaceSubtle,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.SemiBold,
		TextSize = 14,
		Radius = 10,
		Parent = actionRow,
	})
	Theme.addStroke(laterBtn, Theme.Colors.BorderStrong, 1.2)
	laterBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		LoketNameModal.close()
	end)

	local confirmBtn = Theme.createButton({
		Name = "SubmitLoketNameBtn",
		Text = "SIMPAN & MULAI",
		Size = UDim2.new(0.655, 0, 1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = Theme.Colors.BorderStrong,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 15,
		Radius = 10,
		Parent = actionRow,
	})
	confirmBtn.Active = false
	confirmBtn.MouseButton1Click:Connect(function()
		LoketNameModal.submitName(textBox.Text)
	end)
	submitBtn = confirmBtn

	-- Hubungkan tombol rename di HUD & UpgradeDrawer serta sinkronisasi state/toast server
	HUDController.onRenameButtonClicked(function()
		LoketNameModal.open()
	end)

	ClientState.onStateChanged(handleStateUpdated)
	ClientState.onToast(function(toast)
		if isSubmitting and (toast.level == "error" or toast.level == "warn") then
			isSubmitting = false
			pendingSubmittedName = nil
			setStatus(toast.text, if toast.level == "error" then Theme.Colors.Danger else Theme.Colors.Warn)
			refreshFormVisuals(true)
		end
	end)

	-- Tangani kasus StateSync awal sudah tiba sebelum init selesai
	handleStateUpdated(ClientState.getState())
end

return LoketNameModal
