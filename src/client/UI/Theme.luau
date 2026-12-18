--!strict
-- Theme.luau
-- Palet warna, tipografi, dan utilitas UI responsif mobile-first sesuai docs/06_UI_UX_AND_AUDIO.md.

local Workspace = game:GetService("Workspace")

local Theme = {}

Theme.Colors = {
	Surface = Color3.fromRGB(247, 244, 236), -- Krem bersih hangat
	SurfaceWhite = Color3.fromRGB(255, 255, 255), -- Putih gading
	SurfaceSubtle = Color3.fromRGB(238, 233, 222), -- Krem lembut sekunder
	Border = Color3.fromRGB(217, 210, 197), -- Garis pembatas hangat
	BorderStrong = Color3.fromRGB(186, 178, 164),

	Primary = Color3.fromRGB(19, 138, 99), -- Hijau emerald loket Indonesia
	PrimaryDark = Color3.fromRGB(15, 110, 79),
	PrimarySoft = Color3.fromRGB(228, 245, 238),

	Gold = Color3.fromRGB(229, 160, 0), -- Aksen komisi & tip
	GoldSoft = Color3.fromRGB(255, 246, 220),
	GoldText = Color3.fromRGB(132, 86, 0),

	Danger = Color3.fromRGB(214, 69, 69),
	DangerSoft = Color3.fromRGB(253, 234, 234),
	Warn = Color3.fromRGB(224, 123, 40),
	WarnSoft = Color3.fromRGB(254, 242, 228),

	TextMain = Color3.fromRGB(30, 36, 43), -- Charcoal kontras tinggi
	TextMuted = Color3.fromRGB(92, 102, 114),
	TextInverse = Color3.fromRGB(255, 255, 255),

	PCBackdrop = Color3.fromRGB(236, 239, 241), -- Monitor kasir PPOB klasik
	PCHeader = Color3.fromRGB(22, 98, 86),
	ReceiptPaper = Color3.fromRGB(252, 252, 247),
	ReceiptStripe = Color3.fromRGB(232, 244, 236),
	OverlayBackdrop = Color3.fromRGB(18, 22, 26),
}

Theme.DenomColors = {
	["1000"] = Color3.fromRGB(186, 166, 110),
	["2000"] = Color3.fromRGB(130, 138, 148),
	["5000"] = Color3.fromRGB(184, 128, 68),
	["10000"] = Color3.fromRGB(142, 98, 152),
	["20000"] = Color3.fromRGB(72, 146, 106),
	["50000"] = Color3.fromRGB(58, 124, 178),
	["100000"] = Color3.fromRGB(196, 78, 84),
}

Theme.Fonts = {
	Heading = Enum.Font.GothamBold,
	SemiBold = Enum.Font.GothamSemibold,
	Body = Enum.Font.GothamMedium,
	Regular = Enum.Font.Gotham,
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
	btn.TextSize = opts.TextSize or 16
	btn.AutoButtonColor = true
	btn.BorderSizePixel = 0
	if opts.LayoutOrder then
		btn.LayoutOrder = opts.LayoutOrder
	end
	Theme.addCorner(btn, opts.Radius or 10)
	if opts.Parent then
		btn.Parent = opts.Parent
	end
	return btn
end

-- Skala dinamis berbasis ukuran ScreenGui & Camera.ViewportSize (basis 1280x720, clamp aman HP 568x320 s.d. 1080p)
-- Ukuran rootContainer dikompensasi (1/scale) agar posisi Scale (tengah/kanan) & batas layar selalu 100% pas.
function Theme.attachResponsiveScale(rootContainer: GuiObject): RBXScriptConnection?
	local existing = rootContainer:FindFirstChild("ResponsiveScale")
	local uiScale: UIScale
	if existing and existing:IsA("UIScale") then
		uiScale = existing
	else
		local created = Instance.new("UIScale")
		created.Name = "ResponsiveScale"
		created.Scale = 1
		created.Parent = rootContainer
		uiScale = created
	end

	local parentGui = rootContainer.Parent
	local function recalc()
		local cam = Workspace.CurrentCamera
		local camW = if cam and cam.ViewportSize.X > 10 then cam.ViewportSize.X else 1280
		local camH = if cam and cam.ViewportSize.Y > 10 then cam.ViewportSize.Y else 720
		local w = camW
		local h = camH
		if parentGui and parentGui:IsA("GuiBase2d") and parentGui.AbsoluteSize.X > 10 and parentGui.AbsoluteSize.Y > 10 then
			w = math.min(parentGui.AbsoluteSize.X, camW)
			h = math.min(parentGui.AbsoluteSize.Y, camH)
		end
		local scale = math.clamp(math.min(h / 720, w / 1280), 0.38, 1.15)
		uiScale.Scale = scale
		rootContainer.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end

	recalc()

	local conns: { RBXScriptConnection } = {}
	local camViewportConn: RBXScriptConnection? = nil

	local function bindCamera(cam: Camera?)
		if camViewportConn then
			camViewportConn:Disconnect()
			camViewportConn = nil
		end
		if cam then
			camViewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(recalc)
		end
	end

	bindCamera(Workspace.CurrentCamera)
	table.insert(conns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindCamera(Workspace.CurrentCamera)
		recalc()
	end))

	local primaryConn: RBXScriptConnection? = nil
	if parentGui and parentGui:IsA("GuiBase2d") then
		primaryConn = parentGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(recalc)
		table.insert(conns, primaryConn)
	end

	rootContainer.Destroying:Connect(function()
		if camViewportConn then
			camViewportConn:Disconnect()
			camViewportConn = nil
		end
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		table.clear(conns)
	end)

	return primaryConn
end

export type ModalScaleOpts = {
	baseWidth: number?,
	baseHeight: number?,
	isBottomDrawer: boolean?,
	posScaleY: number?,
	padX: number?,
	padY: number?,
}

-- Adaptasi UIScale otomatis pada setiap modal/drawer mengikuti Camera.ViewportSize & ScreenGui safe canvas.
-- Menjamin 100% modal muat di dalam viewport (568x320 iPhone SE, Galaxy A06, 750x381 s.d. 1080p) tanpa klip.
function Theme.attachModalScale(modalFrame: GuiObject, opts: ModalScaleOpts?): UIScale
	local existing = modalFrame:FindFirstChild("ModalResponsiveScale")
	local uiScale: UIScale
	if existing and existing:IsA("UIScale") then
		uiScale = existing
	else
		local created = Instance.new("UIScale")
		created.Name = "ModalResponsiveScale"
		created.Scale = 1
		created.Parent = modalFrame
		uiScale = created
	end

	local baseW = if opts and opts.baseWidth then opts.baseWidth else modalFrame.Size.X.Offset
	local baseH = if opts and opts.baseHeight then opts.baseHeight else modalFrame.Size.Y.Offset
	local isBottomDrawer = opts ~= nil and opts.isBottomDrawer == true
	local posScaleY = if opts and opts.posScaleY then opts.posScaleY else modalFrame.Position.Y.Scale
	local padX = if opts and opts.padX then opts.padX else 8
	local padY = if opts and opts.padY then opts.padY else 8

	local parentRoot = modalFrame.Parent
	local screenGui = modalFrame:FindFirstAncestorOfClass("ScreenGui")
	local rootScaleObj: UIScale? = if parentRoot then parentRoot:FindFirstChildOfClass("UIScale") else nil

	local function recalc()
		local cam = Workspace.CurrentCamera
		local vpW = if cam and cam.ViewportSize.X > 10 then cam.ViewportSize.X else 1280
		local vpH = if cam and cam.ViewportSize.Y > 10 then cam.ViewportSize.Y else 720

		local availW = vpW
		local availH = vpH
		if screenGui and screenGui.AbsoluteSize.X > 10 and screenGui.AbsoluteSize.Y > 10 then
			availW = math.min(screenGui.AbsoluteSize.X, vpW)
			availH = math.min(screenGui.AbsoluteSize.Y, vpH)
		end

		if not rootScaleObj and parentRoot then
			rootScaleObj = parentRoot:FindFirstChildOfClass("UIScale")
		end
		local rootScale = if rootScaleObj and rootScaleObj.Scale > 0.05 then rootScaleObj.Scale else 1.0

		local rawW = math.max(1, baseW * rootScale)
		local rawH = math.max(1, baseH * rootScale)

		local maxScaleW = math.max(0.25, (availW - padX * 2) / rawW)
		local maxScaleH = 1.0
		local targetMax = if isBottomDrawer
			then math.clamp(1.0 / math.max(0.38, rootScale), 1.0, 1.22)
			else math.clamp(1.0 / math.max(0.38, rootScale), 1.0, 1.38)

		if isBottomDrawer then
			local bottomMarginPx = 10 * rootScale + padY
			local maxDrawerH = math.min(availH - bottomMarginPx, vpH * 0.375)
			maxScaleH = math.max(0.25, maxDrawerH / rawH)
		else
			local topRoom = math.max(20, posScaleY * availH - padY)
			local bottomRoom = math.max(20, (1 - posScaleY) * availH - padY)
			local maxCenterH = math.min(topRoom, bottomRoom) * 2
			maxScaleH = math.max(0.25, maxCenterH / rawH)
		end

		uiScale.Scale = math.clamp(math.min(targetMax, maxScaleW, maxScaleH), 0.35, targetMax)
	end

	recalc()

	local conns: { RBXScriptConnection } = {}
	local camViewportConn: RBXScriptConnection? = nil

	local function bindCamera(cam: Camera?)
		if camViewportConn then
			camViewportConn:Disconnect()
			camViewportConn = nil
		end
		if cam then
			camViewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(recalc)
		end
	end

	bindCamera(Workspace.CurrentCamera)
	table.insert(conns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindCamera(Workspace.CurrentCamera)
		recalc()
	end))

	if screenGui then
		table.insert(conns, screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(recalc))
	end
	if rootScaleObj then
		table.insert(conns, rootScaleObj:GetPropertyChangedSignal("Scale"):Connect(recalc))
	end

	modalFrame.Destroying:Connect(function()
		if camViewportConn then
			camViewportConn:Disconnect()
			camViewportConn = nil
		end
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		table.clear(conns)
	end)

	return uiScale
end

return Theme
