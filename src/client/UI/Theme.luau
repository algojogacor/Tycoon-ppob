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

-- Skala dinamis berbasis ukuran ScreenGui (basis desain 1280x720, clamp aman HP s.d. PC)
-- Ukuran rootContainer dikompensasi (1/scale) agar posisi Scale (tengah/kanan) & backdrop selalu 100% pas layar.
function Theme.attachResponsiveScale(rootContainer: GuiObject): RBXScriptConnection?
	local uiScale = Instance.new("UIScale")
	uiScale.Name = "ResponsiveScale"
	uiScale.Scale = 1
	uiScale.Parent = rootContainer

	local parentGui = rootContainer.Parent
	local function recalc()
		local cam = Workspace.CurrentCamera
		local w = 1280
		local h = 720
		if parentGui and parentGui:IsA("GuiBase2d") and parentGui.AbsoluteSize.X > 10 and parentGui.AbsoluteSize.Y > 10 then
			w = parentGui.AbsoluteSize.X
			h = parentGui.AbsoluteSize.Y
		elseif cam and cam.ViewportSize.X > 10 and cam.ViewportSize.Y > 10 then
			w = cam.ViewportSize.X
			h = cam.ViewportSize.Y
		end
		local scale = math.clamp(math.min(h / 720, w / 1280), 0.55, 1.15)
		uiScale.Scale = scale
		rootContainer.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end

	recalc()
	if parentGui and parentGui:IsA("GuiBase2d") then
		return parentGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(recalc)
	end
	local cam = Workspace.CurrentCamera
	if cam then
		return cam:GetPropertyChangedSignal("ViewportSize"):Connect(recalc)
	end
	return nil
end

return Theme
