--!strict
-- Percakapan di tepi layar, dengan satu permintaan undangan per kunjungan.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Theme = require(script.Parent.Theme)
local HUD = require(script.Parent.HUDController)
local Ink = require(script.Parent.LoketIcons)

local SapaWarga = {}
local C = Theme.Colors
local active: (() -> ())? = nil
local invite: (() -> ())? = nil
local generation = 0

local function cleanDialogCopy(raw: string): string
	local s = string.gsub(raw, "—", "-")
	s = string.gsub(s, "–", "-")
	return s
end

local function build(close: () -> ())
	local card = Instance.new("Frame")
	card.Name = "SapaWarga"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.BackgroundColor3 = C.ReceiptPaper
	card.BorderSizePixel = 0
	card.Active = true
	card.Visible = false
	card.ZIndex = 18
	card.Parent = Players.LocalPlayer.PlayerGui.PPOB_MainHUD.HUDRoot
	Theme.attachModalScale(card, { baseWidth = 680, baseHeight = 122, isBottomDrawer = true })
	Theme.addStroke(card, C.TextMain, 2)
	Theme.addCorner(card, 13)
	Ink.draw(card, "sapa", 25, UDim2.fromOffset(29, 23))

	local speaker = Instance.new("TextLabel")
	speaker.Name = "Nama"
	speaker.TextXAlignment = Enum.TextXAlignment.Left
	speaker.TextTruncate = Enum.TextTruncate.AtEnd
	speaker.BackgroundTransparency = 1
	speaker.Font = Theme.Fonts.Heading
	speaker.TextColor3 = C.PrimaryDark
	speaker.TextSize = 21
	speaker.AutoLocalize = false
	speaker.RichText = false
	speaker.Position = UDim2.fromOffset(48, 8)
	speaker.Size = UDim2.new(1, -234, 0, 27)
	speaker.Parent = card

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Isi"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(18, 38)
	scroll.Size = UDim2.new(1, -198, 1, -46)
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = C.Primary
	scroll.Parent = card
	local words = Instance.new("TextLabel")
	words.Name = "Ucapan"
	words.TextXAlignment = Enum.TextXAlignment.Left
	words.TextYAlignment = Enum.TextYAlignment.Top
	words.TextWrapped = true
	words.BackgroundTransparency = 1
	words.Font = Theme.Fonts.SemiBold
	words.TextColor3 = C.TextMain
	words.TextSize = 19
	words.AutoLocalize = false
	words.RichText = false
	words.Size = UDim2.new(1, -8, 0, 0)
	words.AutomaticSize = Enum.AutomaticSize.Y
	words.Parent = scroll

	local function action(id: string, caption: string, bg: Color3)
		local btn = Theme.createButton({
			Name = id,
			Text = caption,
			BgColor = bg,
			TextColor = C.TextMain,
			TextSize = 17,
			AnchorPoint = Vector2.new(1, 0.5),
			Size = UDim2.fromOffset(156, 44),
			Parent = card,
		})
		Theme.addStroke(btn, C.TextMain, 1.5)
		return btn
	end
	local accept = action("AjakBtn", "Ajak ke loket", C.Gold)
	accept.Position = UDim2.new(1, -13, 0.5, -26)
	accept.Modal = false
	local leave = action("PamitBtn", "Pamit", C.PrimarySoft)
	leave.Modal = false
	leave.Activated:Connect(close)
	accept.Activated:Connect(function()
		local send = invite
		if send then
			invite = nil
			accept.Interactable = false
			accept.Text = "Mari..."
			send()
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonB and active then
			close()
		end
	end)
	return { card = card, speaker = speaker, words = words, scroll = scroll, accept = accept, leave = leave }
end
local panel: typeof(build(function() end))? = nil

function SapaWarga.isVisible(): boolean
	return active ~= nil
end

function SapaWarga.close()
	local done = active
	if not done then
		return
	end
	generation += 1
	active, invite = nil, nil
	if panel then
		panel.accept.Modal = false
		panel.leave.Modal = false
		Theme.dismiss(panel.card)
	end
	HUD.setConversation(nil)
	done()
end

function SapaWarga.open(name: string, line: string, offer: boolean, onInvite: () -> (), onClose: () -> ())
	SapaWarga.close()
	local view = panel or build(SapaWarga.close)
	panel = view
	active = onClose
	invite = if offer then onInvite else nil
	view.speaker.Text = cleanDialogCopy(name)
	view.words.Text = cleanDialogCopy(line)
	view.accept.Visible = offer
	view.accept.Interactable = offer
	view.accept.Modal = true
	view.accept.Text = "Ajak ke loket"
	view.leave.Modal = true
	view.leave.Position = UDim2.new(1, -13, 0.5, if offer then 26 else 0)
	HUD.setConversation(SapaWarga.close)
	Theme.present(view.card)
end

function SapaWarga.reply(line: string)
	local view = panel
	if not active or not view then
		return
	end
	invite = nil
	view.words.Text = cleanDialogCopy(line)
	view.scroll.CanvasPosition = Vector2.zero
	view.accept.Visible = false
	view.leave.Position = UDim2.new(1, -13, 0.5, 0)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = view.leave
	end
	generation += 1
	local current = generation
	task.delay(3.5, function()
		if current == generation then
			SapaWarga.close()
		end
	end)
end

return SapaWarga
