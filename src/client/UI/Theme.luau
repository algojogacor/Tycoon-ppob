--!strict
-- Theme.luau
-- Palet warna, tipografi, dan utilitas UI responsif mobile-first sesuai docs/06_UI_UX_AND_AUDIO.md.

local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Ink = require(script.Parent.LoketIcons)
local Audio = require(script.Parent.Parent.AudioController)

local Theme = {}

local hex = Color3.fromHex
Theme.Colors = {
	Surface = hex("FFF4D9"),
	SurfaceWhite = hex("FFFDF3"),
	SurfaceSubtle = hex("EBE2CC"),
	Border = hex("D8C8AB"),
	BorderStrong = hex("AE9C7F"),
	Primary = hex("087954"),
	PrimaryDark = hex("064D3D"),
	PrimarySoft = hex("DDF5DF"),
	Gold = hex("FFCF38"),
	GoldSoft = hex("FFECAD"),
	GoldPressed = hex("D49E15"),
	GoldText = hex("744305"),
	Danger = hex("BA3828"),
	DangerSoft = hex("FFE5D8"),
	Warn = hex("AB4D1A"),
	WarnSoft = hex("FFE9C5"),
	TextMain = hex("133C33"),
	TextMuted = hex("555D50"),
	TextInverse = hex("FFFDF1"),
	PCBackdrop = hex("E5E7D9"),
	PCHeader = hex("08674C"),
	ReceiptPaper = hex("FFFDF1"),
	ReceiptStripe = hex("DBEFDA"),
	OverlayBackdrop = hex("102F2A"),
}

Theme.DenomColors = {
	["1000"] = hex("816532"),
	["2000"] = hex("596571"),
	["5000"] = hex("945428"),
	["10000"] = hex("795089"),
	["20000"] = hex("287553"),
	["50000"] = hex("265F9C"),
	["100000"] = hex("AD383A"),
}

Theme.Fonts = {
	Heading = Enum.Font.BuilderSansExtraBold,
	SemiBold = Enum.Font.BuilderSansBold,
	Body = Enum.Font.BuilderSansMedium,
	Regular = Enum.Font.BuilderSans,
	Mono = Enum.Font.RobotoMono,
}

function Theme.addCorner(parent: Instance, radiusPx: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radiusPx)
	c.Parent = parent
	return c
end

function Theme.addStroke(parent: Instance, color: Color3?, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.Colors.Border
	s.Thickness = thickness or 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function Theme.addPadding(parent: Instance, top: number, bottom: number, left: number, right: number): UIPadding
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, top)
	p.PaddingBottom = UDim.new(0, bottom)
	p.PaddingLeft = UDim.new(0, left)
	p.PaddingRight = UDim.new(0, right)
	p.Parent = parent
	return p
end

function Theme.shadow(parent: GuiObject, depth: number, blur: number, opacity: number): UIShadow
	local shadow = Instance.new("UIShadow")
	shadow.Offset = UDim2.fromOffset(0, depth)
	shadow.BlurRadius = UDim.new(0, blur)
	shadow.Color = Theme.Colors.OverlayBackdrop
	shadow.Transparency = 1 - opacity
	shadow.Parent = parent
	return shadow
end

-- Tuts kalkulator. Bayangan turun saat tombol aktif, lalu memantul lagi.
function Theme.tactile(btn: TextButton, silent: boolean?)
	btn.AutoButtonColor = false
	local shadow = Theme.shadow(btn, 3, 0, 0.58)
	local motion = Instance.new("UIScale")
	motion.Name = "Press"
	motion.Parent = btn
	local function refresh()
		local pressed = btn.GuiState == Enum.GuiState.Press and btn.Active
		local lit = btn.GuiState == Enum.GuiState.Hover or GuiService.SelectedObject == btn
		local curve = if pressed then Enum.EasingStyle.Quad else Enum.EasingStyle.Back
		local anim = TweenInfo.new(if pressed then 0.055 else 0.14, curve, Enum.EasingDirection.Out)
		local factor = if pressed then 0.956 elseif lit then 1.013 else 1
		TweenService:Create(shadow, anim, { Offset = UDim2.fromOffset(0, if pressed then 0 elseif lit then 4 else 3) })
			:Play()
		if not GuiService.ReducedMotionEnabled then
			TweenService:Create(motion, anim, { Scale = factor }):Play()
		else
			motion.Scale = 1
		end
	end
	btn:GetPropertyChangedSignal("GuiState"):Connect(refresh)
	btn.SelectionGained:Connect(refresh)
	btn.SelectionLost:Connect(refresh)
	if not silent then
		btn.Activated:Connect(function()
			Audio.play("sfx_ui_click")
		end)
	end
end

function Theme.createButton(opts: {
	Name: string,
	Text: string,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	BgColor: Color3?,
	TextColor: Color3?,
	Font: Enum.Font?,
	TextSize: number?,
	Radius: number?,
	LayoutOrder: number?,
	Parent: Instance?,
}): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = opts.Name
	btn.Text = opts.Text
	btn.Size = opts.Size
	if opts.Position then
		btn.Position = opts.Position
	end
	if opts.AnchorPoint then
		btn.AnchorPoint = opts.AnchorPoint
	end
	btn.BackgroundColor3 = opts.BgColor or Theme.Colors.Primary
	btn.TextColor3 = opts.TextColor or Theme.Colors.TextInverse
	btn.Font = opts.Font or Theme.Fonts.Heading
	btn.TextSize = math.max(14, opts.TextSize or 16)
	btn.AutoLocalize = false
	btn.BorderSizePixel = 0
	if opts.LayoutOrder then
		btn.LayoutOrder = opts.LayoutOrder
	end
	Theme.addCorner(btn, opts.Radius or 8)
	if opts.Text == "X" then
		btn.Text = ""
		Ink.draw(btn, "tutup", 22, UDim2.fromScale(0.5, 0.5))
	end
	local keypad = string.sub(opts.Name, 1, 4) == "Key_"
		or opts.Name == "SpeedBoostBtn"
		or opts.Name == "FixStalledPCBtn"
		or opts.Name == "ConfirmQrisBtn"
	Theme.tactile(btn, keypad)
	if opts.Parent then
		btn.Parent = opts.Parent
	end
	return btn
end

-- Setiap panel memegang satu tween. Pergantian fase membatalkan animasi lama.
local moving: { [GuiObject]: Tween } = {}
local hiding: GuiObject? = nil
local layouts: { [GuiObject]: () -> () } = {}

function Theme.showing(card: GuiObject): boolean
	return card.Visible and card ~= hiding
end

local function stop(card: GuiObject)
	local old = moving[card]
	if old then
		moving[card] = nil
		old:Cancel()
	end
end

local function isVisibleUnderCard(desc: GuiObject, card: GuiObject): boolean
	local cur: Instance? = desc
	while cur and cur ~= card do
		if cur:IsA("GuiObject") and not cur.Visible then
			return false
		end
		cur = cur.Parent
	end
	return true
end

local function setCardModal(card: GuiObject, enabled: boolean)
	local hasVisibleButton = false
	for _, desc in ipairs(card:GetDescendants()) do
		if desc:IsA("GuiButton") and desc.Name ~= "ModalUnlocker" then
			desc.Modal = enabled
			if enabled and isVisibleUnderCard(desc, card) then
				hasVisibleButton = true
			end
		end
	end

	local unlocker = card:FindFirstChild("ModalUnlocker")
	if enabled and not hasVisibleButton then
		if unlocker and not unlocker:IsA("ImageButton") then
			unlocker:Destroy()
			unlocker = nil
		end
		if not unlocker then
			local btn = Instance.new("ImageButton")
			btn.Name = "ModalUnlocker"
			btn.Size = UDim2.fromOffset(0, 0)
			btn.Position = UDim2.fromOffset(0, 0)
			btn.BackgroundTransparency = 1
			btn.ImageTransparency = 1
			btn.Image = ""
			btn.BorderSizePixel = 0
			btn.AutoButtonColor = false
			btn.Active = false
			btn.Selectable = false
			btn.ZIndex = 0
			btn.Modal = true
			btn.Visible = true
			btn.Parent = card
		elseif unlocker:IsA("ImageButton") then
			unlocker.Visible = true
			unlocker.Modal = true
		end
	elseif unlocker and unlocker:IsA("GuiButton") then
		unlocker.Modal = false
		unlocker.Visible = false
	end
end

local dismissTokens: { [GuiObject]: number } = {}

local function slide(card: GuiObject, target: UDim2, closing: boolean, myToken: number?)
	stop(card)
	local tween = TweenService:Create(
		card,
		TweenInfo.new(if closing then 0.12 else 0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Position = target }
	)
	moving[card] = tween
	tween.Completed:Once(function(result)
		if result == Enum.PlaybackState.Completed and moving[card] == tween then
			moving[card] = nil
			if closing and (myToken == nil or dismissTokens[card] == myToken) then
				setCardModal(card, false)
				card.Visible = false
				if hiding == card then
					hiding = nil
				end
			end
		end
	end)
	tween:Play()
end

local function finishHiding()
	if hiding then
		local prev = hiding
		hiding = nil
		dismissTokens[prev] = (dismissTokens[prev] or 0) + 1
		stop(prev)
		setCardModal(prev, false)
		prev.Visible = false
	end
end

function Theme.present(card: GuiObject)
	dismissTokens[card] = (dismissTokens[card] or 0) + 1
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	local resize = layouts[card]
	if resize then
		resize()
	end
	if Theme.showing(card) then
		setCardModal(card, true)
		return
	end
	finishHiding()
	local drawer = card.AnchorPoint.Y == 1
	local target = if drawer then UDim2.new(0.5, 0, 1, -7) else UDim2.fromScale(0.5, 0.5)
	card.Interactable = true
	card.Visible = true
	setCardModal(card, true)
	local scroll = card:FindFirstChild("Isi")
	if scroll and scroll:IsA("ScrollingFrame") then
		scroll.CanvasPosition = Vector2.zero
	end
	if GuiService.ReducedMotionEnabled then
		card.Position = target
	else
		card.Position = target + UDim2.fromOffset(0, if drawer then 52 else 28)
		slide(card, target, false, dismissTokens[card])
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		task.defer(function()
			if Theme.showing(card) then
				GuiService:Select(card)
			end
		end)
	end
end

function Theme.dismiss(card: GuiObject)
	setCardModal(card, false)
	local nextToken = (dismissTokens[card] or 0) + 1
	dismissTokens[card] = nextToken
	if not Theme.showing(card) then
		return
	end
	if hiding == card then
		hiding = nil
	end
	card.Interactable = false
	if GuiService.ReducedMotionEnabled then
		stop(card)
		card.Visible = false
	else
		hiding = card
		slide(card, UDim2.new(0.5, 0, 1, card.AbsoluteSize.Y + 15), true, nextToken)
	end
end

export type ModalScaleOpts = {
	baseWidth: number,
	baseHeight: number,
	isBottomDrawer: boolean?,
	posScaleY: number?,
}

-- Gunakan ukuran kanvas aman. Drawer pendek ditata ulang pada ukuran piksel
-- asli agar dua baris tombol 44 px tetap muat pada ponsel lanskap.
function Theme.attachModalScale(card: GuiObject, opts: ModalScaleOpts): UIScale
	local scale = Instance.new("UIScale")
	scale.Name = "ModalResponsiveScale"
	scale.Parent = card
	local screen = card:FindFirstAncestorOfClass("ScreenGui") :: ScreenGui
	Theme.shadow(card, 5, 12, 0.5)
	card.SelectionGroup = true
	card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop

	local function adapt()
		local safe = screen.AbsoluteSize
		if safe.X < 240 or safe.Y < 136 then
			return
		end
		local camera = Workspace.CurrentCamera
		local w, h = safe.X - 18, safe.Y - 18
		if opts.isBottomDrawer then
			-- Saat baru masuk, ViewportSize kamera bisa 1×1 walaupun GUI sudah
			-- mendapat area aman. Tunggu ukuran akhir tanpa mengecilkan tombol.
			local fullHeight = math.max(safe.Y, if camera then camera.ViewportSize.Y else 0)
			h = math.min(h, math.max(115, math.floor(fullHeight * 0.375)))
		end
		local compact = w < opts.baseWidth or h < opts.baseHeight
		if compact then
			card.Size = UDim2.fromOffset(math.min(w, opts.baseWidth), math.min(h, opts.baseHeight))
			scale.Scale = 1
		else
			card.Size = UDim2.fromOffset(opts.baseWidth, opts.baseHeight)
			scale.Scale = math.min(w / opts.baseWidth, h / opts.baseHeight, 1.12)
		end
		card:SetAttribute("Compact", compact)
	end

	local viewportConn: RBXScriptConnection? = nil
	local function bindCamera()
		if viewportConn then
			viewportConn:Disconnect()
			viewportConn = nil
		end
		local camera = Workspace.CurrentCamera
		if camera and opts.isBottomDrawer then
			viewportConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(adapt)
		end
		adapt()
	end
	layouts[card] = adapt
	local conn = screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(adapt)
	local cameraConn = if opts.isBottomDrawer
		then Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
		else nil
	bindCamera()
	card.Destroying:Connect(function()
		layouts[card] = nil
		conn:Disconnect()
		if cameraConn then
			cameraConn:Disconnect()
		end
		if viewportConn then
			viewportConn:Disconnect()
		end
		stop(card)
		if hiding == card then
			hiding = nil
		end
	end)
	return scale
end

-- Pada tinggi 115 px, sisakan judul 17 px, dua baris 44 px, serta
-- celah antartombol 6 px. Sisa ruang dibagi rata pada ponsel besar.
function Theme.drawerRows(height: number): (number, number, number)
	local top = math.clamp(height - 98, 17, 38)
	local body = height - top - 4
	return top, body, math.floor((body - 6) / 2)
end

-- Kartu katalog pindah ke baris berikutnya sebelum judul dan harga terpotong.
function Theme.catalog(scroll: ScrollingFrame, minWidth: number, height: number, maxColumns: number)
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Left
	grid.VerticalAlignment = Enum.VerticalAlignment.Top
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	local function fit()
		local columns = math.clamp(math.floor((scroll.AbsoluteSize.X - 4) / (minWidth + 10)), 1, maxColumns)
		grid.CellSize = UDim2.new(1 / columns, -math.ceil(10 * (columns - 1) / columns) - 1, 0, height)
		grid.FillDirectionMaxCells = columns
	end
	fit()
	grid.Parent = scroll
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

-- Simpan posisi desktop satu kali saat masuk mode ringkas. Referensi dan
-- callback tombol tetap sama, termasuk ketika pemain memutar perangkat.
type Adjust = (Instance, { [string]: any }) -> ()
function Theme.compactLayout(card: Frame, layout: (number, number, Adjust) -> ())
	local saved: { [Instance]: { [string]: any } } = {}
	local function adjust(item: Instance, props: { [string]: any })
		local original = saved[item]
		if not original then
			original = {}
			saved[item] = original
		end
		local obj: any = item
		for k, v in props do
			if original[k] == nil then
				original[k] = obj[k]
			end
			obj[k] = v
		end
	end
	local function recalc()
		if card:GetAttribute("Compact") then
			layout(card.Size.X.Offset, card.Size.Y.Offset, adjust)
		else
			for item, properties in saved do
				local obj: any = item
				for k, v in properties do
					obj[k] = v
				end
			end
			table.clear(saved)
		end
	end
	card:GetPropertyChangedSignal("Size"):Connect(recalc)
	card:GetAttributeChangedSignal("Compact"):Connect(recalc)
	recalc()
end

-- Pertahankan ukuran teks dan area sentuh. Isi dapat digulir di layar
-- pendek sementara tombol tutup selalu melekat di baris judul.
function Theme.scrollBody(body: Frame, height: number)
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Isi"
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.Position = body.Position - UDim2.fromOffset(4, 3)
	scroller.Size = body.Size + UDim2.fromOffset(8, 5)
	scroller.CanvasSize = UDim2.fromOffset(0, height + 9)
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.ScrollBarThickness = 4
	scroller.ScrollBarImageColor3 = Theme.Colors.Primary
	scroller.Parent = body.Parent
	body.Position = UDim2.fromOffset(4, 3)
	body.Size = UDim2.new(1, -12, 0, height)
	body.Parent = scroller
end

return Theme
