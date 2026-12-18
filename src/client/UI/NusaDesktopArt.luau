--!strict
-- NusaDesktopArt.luau
-- Mesin grafis vektor multi-layer (Frame + UICorner + UIStroke + UIGradient + rotasi presisi)
-- untuk NusaOS 11 & NusaBayar PPOB pada monitor 3D PPOB_Monitor (1110x548).
-- 0 emoji, 0 gambar buram, 0 ID aset eksternal - tajam di Desktop maupun HP.

local NusaDesktopArt = {}

local hex = Color3.fromHex

local function addCorner(parent: GuiObject, radiusScale: number, radiusOffset: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radiusScale, radiusOffset or 0)
	c.Parent = parent
	return c
end

local function addStroke(parent: GuiObject, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function addGrad(parent: GuiObject, topColor: Color3, botColor: Color3, rot: number?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(topColor, botColor)
	g.Rotation = rot or 90
	g.Parent = parent
	return g
end

-- Helper menggambar kotak vektor berbasis unit kanvas (grid 64 atau 24)
local function vBox(
	parent: GuiObject,
	unit: number,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	rScale: number?,
	rot: number?,
	trans: number?,
	z: number?
): Frame
	local f = Instance.new("Frame")
	f.Name = "V"
	f.Position = UDim2.fromScale(x / unit, y / unit)
	f.Size = UDim2.fromScale(w / unit, h / unit)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = trans or 0
	f.BorderSizePixel = 0
	f.Rotation = rot or 0
	f.ZIndex = z or (parent.ZIndex + 1)
	if rScale and rScale > 0 then
		addCorner(f, rScale, 0)
	end
	f.Parent = parent
	return f
end

local function vRing(
	parent: GuiObject,
	unit: number,
	x: number,
	y: number,
	w: number,
	h: number,
	strokeColor: Color3,
	thickness: number,
	rScale: number?,
	rot: number?,
	z: number?
): Frame
	local f = Instance.new("Frame")
	f.Name = "VRing"
	f.Position = UDim2.fromScale(x / unit, y / unit)
	f.Size = UDim2.fromScale(w / unit, h / unit)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Rotation = rot or 0
	f.ZIndex = z or (parent.ZIndex + 1)
	if rScale and rScale > 0 then
		addCorner(f, rScale, 0)
	end
	addStroke(f, strokeColor, thickness, 0)
	f.Parent = parent
	return f
end

-- =============================================================================
-- 1. WALLPAPER DESKTOP ILUSTRATIF NUSANTARA (NusaOS 11)
--    Gradien langit hangat-sejuk, matahari halus, awan lembut, 3 lapis bukit,
--    dan siluet pohon beringin serta atap rumah kampung Nusantara.
-- =============================================================================

function NusaDesktopArt.drawWallpaper(parent: GuiObject, baseZIndex: number?): Frame
	local z0 = baseZIndex or 1
	local wp = Instance.new("Frame")
	wp.Name = "NusaOSWallpaper"
	wp.Position = UDim2.fromScale(0, 0)
	wp.Size = UDim2.fromScale(1, 1)
	wp.BackgroundColor3 = hex("165E73")
	wp.BorderSizePixel = 0
	wp.ClipsDescendants = true
	wp.ZIndex = z0
	wp.Parent = parent

	-- Lapisan langit Nusantara 3-titik (biru teluk sejuk -> toska cerah -> ufuk emas hangat)
	local skyGrad = Instance.new("UIGradient")
	skyGrad.Rotation = 90
	skyGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, hex("0F3F57")),
		ColorSequenceKeypoint.new(0.46, hex("1F7487")),
		ColorSequenceKeypoint.new(0.76, hex("6EB5A8")),
		ColorSequenceKeypoint.new(1.0, hex("E8C988")),
	})
	skyGrad.Parent = wp

	-- Halo & cakram matahari pagi Nusantara di kanan-tengah atas
	local haloOuter = Instance.new("Frame")
	haloOuter.Name = "SunHaloOuter"
	haloOuter.AnchorPoint = Vector2.new(0.5, 0.5)
	haloOuter.Position = UDim2.fromScale(0.57, 0.29)
	haloOuter.Size = UDim2.fromOffset(250, 250)
	haloOuter.BackgroundColor3 = hex("FFF0C4")
	haloOuter.BackgroundTransparency = 0.87
	haloOuter.BorderSizePixel = 0
	haloOuter.ZIndex = z0 + 1
	addCorner(haloOuter, 0.5, 0)
	haloOuter.Parent = wp

	local haloMid = Instance.new("Frame")
	haloMid.Name = "SunHaloMid"
	haloMid.AnchorPoint = Vector2.new(0.5, 0.5)
	haloMid.Position = UDim2.fromScale(0.57, 0.29)
	haloMid.Size = UDim2.fromOffset(148, 148)
	haloMid.BackgroundColor3 = hex("FFE7A8")
	haloMid.BackgroundTransparency = 0.78
	haloMid.BorderSizePixel = 0
	haloMid.ZIndex = z0 + 1
	addCorner(haloMid, 0.5, 0)
	haloMid.Parent = wp

	local sunDisc = Instance.new("Frame")
	sunDisc.Name = "SunDisc"
	sunDisc.AnchorPoint = Vector2.new(0.5, 0.5)
	sunDisc.Position = UDim2.fromScale(0.57, 0.29)
	sunDisc.Size = UDim2.fromOffset(74, 74)
	sunDisc.BackgroundColor3 = hex("FFF7DC")
	sunDisc.BackgroundTransparency = 0.22
	sunDisc.BorderSizePixel = 0
	sunDisc.ZIndex = z0 + 2
	addCorner(sunDisc, 0.5, 0)
	sunDisc.Parent = wp

	-- Gugusan awan lembut berlapis (3 kelompok)
	local function drawCloud(cx: number, cy: number, scale: number, trans: number)
		local c = Instance.new("Frame")
		c.Name = "Cloud"
		c.Position = UDim2.fromScale(cx, cy)
		c.Size = UDim2.fromOffset(math.floor(156 * scale), math.floor(46 * scale))
		c.BackgroundTransparency = 1
		c.ZIndex = z0 + 2
		c.Parent = wp

		local puffs = {
			{ 0.08, 0.44, 0.84, 0.52 },
			{ 0.16, 0.16, 0.36, 0.68 },
			{ 0.40, 0.04, 0.38, 0.80 },
			{ 0.64, 0.26, 0.28, 0.58 },
		}
		for _, p in ipairs(puffs) do
			local pf = Instance.new("Frame")
			pf.Position = UDim2.fromScale(p[1], p[2])
			pf.Size = UDim2.fromScale(p[3], p[4])
			pf.BackgroundColor3 = hex("F8FAFC")
			pf.BackgroundTransparency = trans
			pf.BorderSizePixel = 0
			pf.ZIndex = z0 + 2
			addCorner(pf, 0.5, 0)
			pf.Parent = c
		end
	end
	drawCloud(0.32, 0.11, 1.05, 0.72)
	drawCloud(0.62, 0.17, 0.85, 0.76)
	drawCloud(0.45, 0.27, 0.68, 0.80)

	-- Lapisan perbukitan jauh (siluet gunung berkabut lembut)
	local function addRidge(x: number, y: number, w: number, h: number, col: Color3, rot: number, rScale: number, z: number)
		local r = Instance.new("Frame")
		r.Name = "Ridge"
		r.Position = UDim2.fromScale(x, y)
		r.Size = UDim2.fromScale(w, h)
		r.BackgroundColor3 = col
		r.BorderSizePixel = 0
		r.Rotation = rot
		r.ZIndex = z
		addCorner(r, rScale, 0)
		r.Parent = wp
		return r
	end

	-- Bukit jauh (#2A6B78)
	addRidge(-0.08, 0.55, 0.56, 0.62, hex("2C6E7A"), -6, 0.42, z0 + 3)
	addRidge(0.30, 0.50, 0.52, 0.66, hex("286673"), 5, 0.45, z0 + 3)
	addRidge(0.66, 0.54, 0.48, 0.64, hex("235D6A"), -4, 0.44, z0 + 3)

	-- Bukit tengah (#1B545E)
	addRidge(-0.12, 0.65, 0.58, 0.58, hex("1C535D"), 4, 0.40, z0 + 4)
	addRidge(0.26, 0.67, 0.54, 0.54, hex("184B55"), -3, 0.42, z0 + 4)
	addRidge(0.58, 0.63, 0.56, 0.58, hex("15454F"), 5, 0.40, z0 + 4)

	-- Garis kabut lembah tipis di antara bukit tengah dan kampung depan
	local valleyMist = Instance.new("Frame")
	valleyMist.Name = "ValleyMist"
	valleyMist.Position = UDim2.fromScale(0, 0.69)
	valleyMist.Size = UDim2.fromScale(1, 0.14)
	valleyMist.BackgroundColor3 = hex("F3E1B2")
	valleyMist.BackgroundTransparency = 0.85
	valleyMist.BorderSizePixel = 0
	valleyMist.ZIndex = z0 + 4
	valleyMist.Parent = wp

	-- Bukit depan / tanah kampung (#10383E)
	addRidge(-0.10, 0.77, 0.72, 0.46, hex("10383E"), -2, 0.34, z0 + 5)
	addRidge(0.42, 0.76, 0.72, 0.46, hex("0D3137"), 2, 0.34, z0 + 5)

	-- Dasar horizontal gelap di bagian paling bawah agar rapi bertemu Taskbar
	local floorBand = Instance.new("Frame")
	floorBand.Name = "HorizonBase"
	floorBand.Position = UDim2.fromScale(0, 0.86)
	floorBand.Size = UDim2.fromScale(1, 0.16)
	floorBand.BackgroundColor3 = hex("0B282E")
	floorBand.BorderSizePixel = 0
	floorBand.ZIndex = z0 + 6
	floorBand.Parent = wp

	-- Siluet pohon beringin rindang di kanan-tengah cakrawala
	local treeHolder = Instance.new("Frame")
	treeHolder.Name = "BeringinSilhouette"
	treeHolder.Position = UDim2.fromScale(0.50, 0.59)
	treeHolder.Size = UDim2.fromOffset(132, 134)
	treeHolder.BackgroundTransparency = 1
	treeHolder.ZIndex = z0 + 6
	treeHolder.Parent = wp

	local treeCol = hex("0B282E")
	local trunk = Instance.new("Frame")
	trunk.Position = UDim2.fromOffset(56, 62)
	trunk.Size = UDim2.fromOffset(18, 72)
	trunk.BackgroundColor3 = treeCol
	trunk.BorderSizePixel = 0
	trunk.ZIndex = z0 + 6
	addCorner(trunk, 0.2, 0)
	trunk.Parent = treeHolder

	-- Akar gantung halus khas beringin
	for _, rx in ipairs({ 36, 46, 84, 94 }) do
		local rootStr = Instance.new("Frame")
		rootStr.Position = UDim2.fromOffset(rx, 58)
		rootStr.Size = UDim2.fromOffset(3, 52)
		rootStr.BackgroundColor3 = treeCol
		rootStr.BackgroundTransparency = 0.25
		rootStr.BorderSizePixel = 0
		rootStr.ZIndex = z0 + 6
		rootStr.Parent = treeHolder
	end

	-- Tajuk daun beringin berlapis
	local canopies = {
		{ 14, 24, 58, 52 },
		{ 38, 6, 62, 56 },
		{ 68, 22, 54, 50 },
		{ 26, 36, 80, 42 },
	}
	for _, cn in ipairs(canopies) do
		local leaf = Instance.new("Frame")
		leaf.Position = UDim2.fromOffset(cn[1], cn[2])
		leaf.Size = UDim2.fromOffset(cn[3], cn[4])
		leaf.BackgroundColor3 = treeCol
		leaf.BorderSizePixel = 0
		leaf.ZIndex = z0 + 6
		addCorner(leaf, 0.5, 0)
		leaf.Parent = treeHolder
	end

	-- Siluet atap kampung (joglo / limasan) & jendela lampu kuning hangat di kaki bukit
	local village = Instance.new("Frame")
	village.Name = "KampungSilhouette"
	village.Position = UDim2.fromScale(0.36, 0.72)
	village.Size = UDim2.fromOffset(210, 84)
	village.BackgroundTransparency = 1
	village.ZIndex = z0 + 6
	village.Parent = wp

	-- Rumah 1 (kiri)
	local r1Roof = Instance.new("Frame")
	r1Roof.Position = UDim2.fromOffset(10, 26)
	r1Roof.Size = UDim2.fromOffset(70, 22)
	r1Roof.BackgroundColor3 = treeCol
	r1Roof.BorderSizePixel = 0
	r1Roof.ZIndex = z0 + 6
	addCorner(r1Roof, 0.25, 0)
	r1Roof.Parent = village
	local r1Top = Instance.new("Frame")
	r1Top.Position = UDim2.fromOffset(24, 15)
	r1Top.Size = UDim2.fromOffset(42, 16)
	r1Top.BackgroundColor3 = treeCol
	r1Top.BorderSizePixel = 0
	r1Top.ZIndex = z0 + 6
	addCorner(r1Top, 0.28, 0)
	r1Top.Parent = village
	local r1Body = Instance.new("Frame")
	r1Body.Position = UDim2.fromOffset(16, 44)
	r1Body.Size = UDim2.fromOffset(58, 38)
	r1Body.BackgroundColor3 = treeCol
	r1Body.BorderSizePixel = 0
	r1Body.ZIndex = z0 + 6
	r1Body.Parent = village

	-- Rumah 2 (tengah-kanan)
	local r2Roof = Instance.new("Frame")
	r2Roof.Position = UDim2.fromOffset(102, 32)
	r2Roof.Size = UDim2.fromOffset(64, 18)
	r2Roof.BackgroundColor3 = treeCol
	r2Roof.BorderSizePixel = 0
	r2Roof.ZIndex = z0 + 6
	addCorner(r2Roof, 0.28, 0)
	r2Roof.Parent = village
	local r2Body = Instance.new("Frame")
	r2Body.Position = UDim2.fromOffset(108, 46)
	r2Body.Size = UDim2.fromOffset(52, 36)
	r2Body.BackgroundColor3 = treeCol
	r2Body.BorderSizePixel = 0
	r2Body.ZIndex = z0 + 6
	r2Body.Parent = village

	-- Jendela lampu hangat menyala
	for _, winPos in ipairs({ { 26, 54 }, { 46, 54 }, { 120, 56 }, { 138, 56 } }) do
		local w = Instance.new("Frame")
		w.Position = UDim2.fromOffset(winPos[1], winPos[2])
		w.Size = UDim2.fromOffset(10, 10)
		w.BackgroundColor3 = hex("F8D36A")
		w.BackgroundTransparency = 0.22
		w.BorderSizePixel = 0
		w.ZIndex = z0 + 7
		addCorner(w, 0.2, 0)
		w.Parent = village
	end

	-- Watermark halus "NusaOS 11" di bagian tengah-bawah tenang
	local wm = Instance.new("TextLabel")
	wm.Name = "DesktopWatermarkCaption"
	wm.Position = UDim2.new(0.5, -120, 1, -34)
	wm.Size = UDim2.fromOffset(240, 26)
	wm.BackgroundTransparency = 1
	wm.AutoLocalize = false
	wm.Font = Enum.Font.BuilderSansBold
	wm.TextSize = 23
	wm.TextColor3 = hex("D5EFE9")
	wm.TextTransparency = 0.58
	wm.Text = "NusaOS 11"
	wm.ZIndex = z0 + 7
	wm.Parent = wp

	return wp
end

-- =============================================================================
-- 2. IKON APLIKASI SQUIRCLE GLOSSY CUSTOM (64x64 unit, 10-16 layer per ikon!)
--    appId: "nusabayar" | "rekap" | "admin" | "printer" | "kolektif" | "panduan"
-- =============================================================================

local APP_PALETTES: { [string]: { top: Color3, bot: Color3, rim: Color3 } } = {
	nusabayar = { top = hex("1B7CD4"), bot = hex("0B4482"), rim = hex("7DD3FC") },
	rekap = { top = hex("159164"), bot = hex("0B553C"), rim = hex("6EE7B7") },
	admin = { top = hex("E09119"), bot = hex("9E5608"), rim = hex("FDE68A") },
	printer = { top = hex("3E617D"), bot = hex("1F364A"), rim = hex("BAE6FD") },
	kolektif = { top = hex("D45D41"), bot = hex("8E2E1D"), rim = hex("FDBA74") },
	panduan = { top = hex("247C8F"), bot = hex("124654"), rim = hex("99F6E4") },
}

function NusaDesktopArt.drawAppIcon(
	parent: GuiObject,
	appId: string,
	size: number,
	pos: UDim2,
	anchor: Vector2?,
	baseZ: number?
): Frame
	local z0 = baseZ or (parent.ZIndex + 1)
	local pal = APP_PALETTES[appId] or APP_PALETTES.nusabayar

	local wrap = Instance.new("Frame")
	wrap.Name = "AppIcon_" .. appId
	wrap.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
	wrap.Position = pos
	wrap.Size = UDim2.fromOffset(size, size)
	wrap.BackgroundTransparency = 1
	wrap.ZIndex = z0
	wrap.Parent = parent

	-- Bayangan lembut di bawah squircle
	local sh = Instance.new("Frame")
	sh.Name = "Shadow"
	sh.Position = UDim2.fromScale(0.04, 0.08)
	sh.Size = UDim2.fromScale(0.92, 0.92)
	sh.BackgroundColor3 = hex("04151A")
	sh.BackgroundTransparency = 0.52
	sh.BorderSizePixel = 0
	sh.ZIndex = z0
	addCorner(sh, 0.24, 0)
	sh.Parent = wrap

	-- Badan squircle glossy
	local body = Instance.new("Frame")
	body.Name = "Squircle"
	body.Position = UDim2.fromScale(0.02, 0.02)
	body.Size = UDim2.fromScale(0.96, 0.94)
	body.BackgroundColor3 = Color3.new(1, 1, 1)
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.ZIndex = z0 + 1
	addCorner(body, 0.24, 0)
	addGrad(body, pal.top, pal.bot, 90)
	addStroke(body, pal.rim, 1.5, 0.45)
	body.Parent = wrap

	-- Kilau kaca halus bagian atas
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.Position = UDim2.fromScale(0.06, 0.03)
	gloss.Size = UDim2.fromScale(0.88, 0.36)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.84
	gloss.BorderSizePixel = 0
	gloss.ZIndex = z0 + 2
	addCorner(gloss, 0.32, 0)
	gloss.Parent = body

	local white = hex("FFFFFF")
	local cream = hex("FFFDF4")
	local gold = hex("FCD34D")
	local amber = hex("F59E0B")
	local dark = hex("0F2430")
	local mint = hex("4ADE80")
	local zGlyph = z0 + 3

	if appId == "nusabayar" then
		-- Globe web + garis lintang/bujur + petir pembayaran emas + lencana centang hijau
		vRing(body, 64, 11, 11, 38, 38, white, 2.6, 0.5, 0, zGlyph)
		vRing(body, 64, 21, 11, 18, 38, hex("BAE6FD"), 1.8, 0.5, 0, zGlyph)
		vBox(body, 64, 12, 29, 36, 2.5, hex("BAE6FD"), 0.5, 0, 0, zGlyph)
		vBox(body, 64, 15, 20, 30, 2.0, hex("BAE6FD"), 0.5, 0, 0.25, zGlyph)
		vBox(body, 64, 15, 38, 30, 2.0, hex("BAE6FD"), 0.5, 0, 0.25, zGlyph)
		-- Lingkaran alas petir kanan-bawah
		vBox(body, 64, 34, 33, 24, 24, hex("0B325E"), 0.5, 0, 0, zGlyph + 1)
		vBox(body, 64, 36, 35, 20, 20, gold, 0.5, 0, 0, zGlyph + 2)
		-- Petir 3 segmen presisi di dalam lencana emas
		vBox(body, 64, 43, 37.5, 6.5, 8.5, dark, 0.15, 24, 0, zGlyph + 3)
		vBox(body, 64, 41.5, 43.5, 9.5, 3.2, dark, 0.15, -6, 0, zGlyph + 3)
		vBox(body, 64, 43.5, 44.5, 6.5, 8.5, dark, 0.15, 24, 0, zGlyph + 3)
		-- Titik sinyal aktif kiri atas
		vBox(body, 64, 10, 10, 7, 7, mint, 0.5, 0, 0, zGlyph + 2)
	elseif appId == "rekap" then
		-- Buku kas pembukuan + jilid samping + grafik batang naik 3 warna
		vBox(body, 64, 12, 10, 40, 44, cream, 0.14, 0, 0, zGlyph)
		vBox(body, 64, 12, 10, 8, 44, hex("0A3E2D"), 0.14, 0, 0, zGlyph + 1)
		vBox(body, 64, 18, 10, 2, 44, hex("34D399"), 0, 0, 0, zGlyph + 1)
		-- Garis judul atas buku
		vBox(body, 64, 24, 15, 22, 3.2, hex("0E6245"), 0.4, 0, 0, zGlyph + 2)
		vBox(body, 64, 24, 21, 14, 2.4, hex("94A3B8"), 0.4, 0, 0, zGlyph + 2)
		-- Grafik batang naik di dalam buku kas
		vBox(body, 64, 24, 45, 24, 2.4, dark, 0.4, 0, 0, zGlyph + 2)
		vBox(body, 64, 25, 36, 6, 9, hex("38BDF8"), 0.2, 0, 0, zGlyph + 2)
		vBox(body, 64, 33, 30, 6, 15, gold, 0.2, 0, 0, zGlyph + 2)
		vBox(body, 64, 41, 25, 6, 20, hex("10B981"), 0.2, 0, 0, zGlyph + 2)
		-- Panah tren naik di atas batang
		vBox(body, 64, 25, 29, 20, 2.2, hex("0F766E"), 0.4, -26, 0, zGlyph + 3)
		vBox(body, 64, 41, 20, 6, 2.2, hex("0F766E"), 0.4, 8, 0, zGlyph + 3)
		vBox(body, 64, 44, 21, 2.2, 6, hex("0F766E"), 0.4, 8, 0, zGlyph + 3)
	elseif appId == "admin" then
		-- Perisai harga & 2 slider pengatur biaya admin
		vBox(body, 64, 13, 10, 38, 34, cream, 0.22, 0, 0, zGlyph)
		vBox(body, 64, 19, 34, 26, 18, cream, 0.32, 45, 0, zGlyph)
		vBox(body, 64, 17, 14, 30, 26, hex("FFF7ED"), 0.2, 0, 0, zGlyph + 1)
		-- Slider 1 (atas, geser kanan)
		vBox(body, 64, 20, 21, 24, 3.2, hex("CBD5E1"), 0.5, 0, 0, zGlyph + 2)
		vBox(body, 64, 20, 21, 15, 3.2, hex("0F766E"), 0.5, 0, 0, zGlyph + 3)
		vBox(body, 64, 32, 18, 9, 9, hex("0E6245"), 0.5, 0, 0, zGlyph + 4)
		vBox(body, 64, 34.5, 20.5, 4, 4, gold, 0.5, 0, 0, zGlyph + 5)
		-- Slider 2 (bawah, geser kiri)
		vBox(body, 64, 20, 34, 24, 3.2, hex("CBD5E1"), 0.5, 0, 0, zGlyph + 2)
		vBox(body, 64, 20, 34, 8, 3.2, amber, 0.5, 0, 0, zGlyph + 3)
		vBox(body, 64, 24, 31, 9, 9, hex("B45309"), 0.5, 0, 0, zGlyph + 4)
		vBox(body, 64, 26.5, 33.5, 4, 4, cream, 0.5, 0, 0, zGlyph + 5)
		-- Titik puncak perisai
		vBox(body, 64, 29, 44, 6, 6, amber, 0.5, 0, 0, zGlyph + 3)
	elseif appId == "printer" then
		-- Printer dot-matrix dengan kertas berlubang atas, bodi gelap, slot struk, & LED
		vBox(body, 64, 18, 8, 28, 20, cream, 0.1, 0, 0, zGlyph)
		-- Lubang perforasi kiri-kanan kertas dot-matrix
		for _, py in ipairs({ 11, 16, 21 }) do
			vBox(body, 64, 20, py, 2.2, 2.2, hex("94A3B8"), 0.5, 0, 0, zGlyph + 1)
			vBox(body, 64, 41.8, py, 2.2, 2.2, hex("94A3B8"), 0.5, 0, 0, zGlyph + 1)
		end
		vBox(body, 64, 25, 13, 14, 2.2, hex("64748B"), 0.4, 0, 0, zGlyph + 1)
		vBox(body, 64, 25, 18, 10, 2.2, hex("94A3B8"), 0.4, 0, 0, zGlyph + 1)
		-- Bodi utama printer
		vBox(body, 64, 9, 24, 46, 22, hex("182734"), 0.18, 0, 0, zGlyph + 2)
		vBox(body, 64, 12, 27, 40, 6, hex("334E63"), 0.25, 0, 0, zGlyph + 3)
		-- LED hijau & kuning
		vBox(body, 64, 45, 28.5, 4.2, 4.2, mint, 0.5, 0, 0, zGlyph + 4)
		vBox(body, 64, 39, 28.5, 4.2, 4.2, gold, 0.5, 0, 0, zGlyph + 4)
		-- Struk kertas keluar dari slot depan
		vBox(body, 64, 17, 38, 30, 17, white, 0.1, 0, 0, zGlyph + 3)
		vBox(body, 64, 22, 42, 20, 2.4, hex("0E5FA4"), 0.4, 0, 0, zGlyph + 4)
		vBox(body, 64, 22, 47, 14, 2.2, hex("94A3B8"), 0.4, 0, 0, zGlyph + 4)
		vBox(body, 64, 22, 51, 18, 2.2, hex("15803D"), 0.4, 0, 0, zGlyph + 4)
	elseif appId == "kolektif" then
		-- Map berkas kolektif RT + kertas putih mengintip + 3 ikon warga
		vBox(body, 64, 10, 14, 20, 10, hex("FDE68A"), 0.25, 0, 0, zGlyph)
		vBox(body, 64, 10, 19, 44, 34, hex("FBBF24"), 0.14, 0, 0, zGlyph + 1)
		vBox(body, 64, 15, 16, 34, 12, cream, 0.12, 0, 0, zGlyph + 1)
		vBox(body, 64, 10, 24, 44, 29, hex("FEF3C7"), 0.14, 0, 0, zGlyph + 2)
		-- Garis aksen atas map
		vBox(body, 64, 10, 24, 44, 4, hex("F59E0B"), 0.15, 0, 0, zGlyph + 3)
		-- 3 siluet warga RT (tengah lebih besar, kiri & kanan pendamping)
		vBox(body, 64, 28, 31, 8, 8, hex("9A3412"), 0.5, 0, 0, zGlyph + 4)
		vBox(body, 64, 24, 40, 16, 8, hex("9A3412"), 0.45, 0, 0, zGlyph + 4)
		vBox(body, 64, 17, 34, 6.5, 6.5, hex("C2410C"), 0.5, 0, 0, zGlyph + 3)
		vBox(body, 64, 14.5, 41.5, 11.5, 6.5, hex("C2410C"), 0.45, 0, 0, zGlyph + 3)
		vBox(body, 64, 40.5, 34, 6.5, 6.5, hex("C2410C"), 0.5, 0, 0, zGlyph + 3)
		vBox(body, 64, 38, 41.5, 11.5, 6.5, hex("C2410C"), 0.45, 0, 0, zGlyph + 3)
	elseif appId == "panduan" then
		-- Buku panduan loket terbuka 2 halaman + pita pembatas emas-merah
		vBox(body, 64, 9, 15, 46, 36, hex("0E323D"), 0.14, 0, 0, zGlyph)
		-- Halaman kiri & kanan
		vBox(body, 64, 12, 13, 19, 34, cream, 0.12, 0, 0, zGlyph + 1)
		vBox(body, 64, 33, 13, 19, 34, white, 0.12, 0, 0, zGlyph + 1)
		vBox(body, 64, 30.5, 13, 3, 34, hex("94A3B8"), 0, 0, 0.35, zGlyph + 2)
		-- Baris teks pada halaman kiri
		vBox(body, 64, 15, 19, 13, 2.6, hex("0F766E"), 0.4, 0, 0, zGlyph + 2)
		vBox(body, 64, 15, 25, 12, 2.2, hex("64748B"), 0.4, 0, 0, zGlyph + 2)
		vBox(body, 64, 15, 30, 10, 2.2, hex("64748B"), 0.4, 0, 0, zGlyph + 2)
		vBox(body, 64, 15, 35, 13, 2.2, hex("64748B"), 0.4, 0, 0, zGlyph + 2)
		-- Baris teks + pita bookmark pada halaman kanan
		vBox(body, 64, 36, 25, 12, 2.2, hex("64748B"), 0.4, 0, 0, zGlyph + 2)
		vBox(body, 64, 36, 30, 10, 2.2, hex("64748B"), 0.4, 0, 0, zGlyph + 2)
		vBox(body, 64, 36, 35, 12, 2.2, hex("64748B"), 0.4, 0, 0, zGlyph + 2)
		-- Pita pembatas warna merah-emas di kanan atas
		vBox(body, 64, 41, 11, 6, 13, hex("DC2626"), 0.15, 0, 0, zGlyph + 3)
		vBox(body, 64, 42.5, 19, 3, 5, gold, 0.2, 45, 0, zGlyph + 3)
	end

	return wrap
end

-- =============================================================================
-- 3. IKON SISTEM, TASKBAR, & BROWSER (24x24 unit, nol emoji!)
-- =============================================================================

function NusaDesktopArt.drawSystemIcon(
	parent: GuiObject,
	kind: string,
	size: number,
	pos: UDim2,
	color: Color3?,
	stateOpts: { [string]: any }?
): Frame
	local ink = color or hex("F8FAFC")
	local opts = stateOpts or {}
	local z0 = parent.ZIndex + 1

	local icon = Instance.new("Frame")
	icon.Name = "SysIcon_" .. kind
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = pos
	icon.Size = UDim2.fromOffset(size, size)
	icon.BackgroundTransparency = 1
	icon.ZIndex = z0
	icon.Parent = parent

	if kind == "start" then
		-- Logo Start 4-panel Nusantara (zamrud, emas, biru langit, terakota)
		vBox(icon, 24, 2, 2, 9.2, 9.2, hex("22C58B"), 0.22, 0, 0, z0 + 1)
		vBox(icon, 24, 12.8, 2, 9.2, 9.2, hex("FBBF24"), 0.22, 0, 0, z0 + 1)
		vBox(icon, 24, 2, 12.8, 9.2, 9.2, hex("38BDF8"), 0.22, 0, 0, z0 + 1)
		vBox(icon, 24, 12.8, 12.8, 9.2, 9.2, hex("F97352"), 0.22, 0, 0, z0 + 1)
		-- Kilau mikro di tiap panel
		vBox(icon, 24, 3.5, 3.2, 6, 2.2, hex("FFFFFF"), 0.4, 0, 0.65, z0 + 2)
		vBox(icon, 24, 14.3, 3.2, 6, 2.2, hex("FFFFFF"), 0.4, 0, 0.65, z0 + 2)
	elseif kind == "wifi" then
		local isDown = opts.down == true
		local sigCol = if isDown then hex("94A3B8") else ink
		-- 3 batang/lengkung sinyal Wi-Fi terstruktur + titik pusat
		vBox(icon, 24, 2, 5, 20, 3.0, sigCol, 0.5, 0, if isDown then 0.45 else 0, z0 + 1)
		vBox(icon, 24, 5, 10, 14, 3.0, sigCol, 0.5, 0, if isDown then 0.45 else 0, z0 + 1)
		vBox(icon, 24, 8, 15, 8, 2.8, sigCol, 0.5, 0, if isDown then 0.45 else 0, z0 + 1)
		vBox(icon, 24, 10.2, 19.2, 3.6, 3.6, if isDown then hex("EF4444") else hex("34D399"), 0.5, 0, 0, z0 + 2)
		if isDown then
			-- Silang merah tegas saat ROUTER_DOWN
			vBox(icon, 24, 2, 10.6, 20, 3.0, hex("EF4444"), 0.4, 45, 0, z0 + 3)
			vBox(icon, 24, 2, 10.6, 20, 3.0, hex("EF4444"), 0.4, -45, 0, z0 + 3)
		end
	elseif kind == "battery" then
		local isWarn = opts.warn == true
		local barCol = if isWarn then hex("F59E0B") else hex("34D399")
		vRing(icon, 24, 1.5, 6, 18.5, 12, ink, 1.8, 0.2, 0, z0 + 1)
		vBox(icon, 24, 20.5, 9.2, 2.4, 5.6, ink, 0.3, 0, 0, z0 + 1)
		vBox(icon, 24, 3.8, 8.2, 4, 7.6, barCol, 0.2, 0, 0, z0 + 2)
		vBox(icon, 24, 8.8, 8.2, 4, 7.6, barCol, 0.2, 0, 0, z0 + 2)
		if not isWarn then
			vBox(icon, 24, 13.8, 8.2, 4, 7.6, barCol, 0.2, 0, 0, z0 + 2)
		end
	elseif kind == "speaker" then
		local muted = opts.muted == true
		vBox(icon, 24, 3, 9, 4.5, 6, ink, 0.15, 0, 0, z0 + 1)
		vBox(icon, 24, 6.5, 6, 5.5, 12, ink, 0.18, 0, 0, z0 + 1)
		if muted then
			vBox(icon, 24, 14, 10.5, 8, 2.4, hex("EF4444"), 0.4, 45, 0, z0 + 2)
			vBox(icon, 24, 14, 10.5, 8, 2.4, hex("EF4444"), 0.4, -45, 0, z0 + 2)
		else
			vBox(icon, 24, 14.5, 8.5, 2.4, 7, ink, 0.5, 0, 0.15, z0 + 1)
			vBox(icon, 24, 18.5, 6, 2.4, 12, ink, 0.5, 0, 0.3, z0 + 1)
		end
	elseif kind == "printer_mini" then
		local on = opts.on == true
		vBox(icon, 24, 6, 2, 12, 6, hex("F8FAFC"), 0.15, 0, 0, z0 + 1)
		vBox(icon, 24, 2, 7.5, 20, 9.5, ink, 0.22, 0, 0, z0 + 2)
		vBox(icon, 24, 6, 14.5, 12, 7.5, hex("FFFDF4"), 0.15, 0, 0, z0 + 3)
		vBox(icon, 24, 8, 17, 8, 1.5, hex("64748B"), 0.4, 0, 0, z0 + 4)
		vBox(icon, 24, 17, 9.5, 3, 3, if on then hex("22C55E") else hex("EF4444"), 0.5, 0, 0, z0 + 4)
	elseif kind == "lock" then
		vRing(icon, 24, 6.5, 2.5, 11, 11, ink, 2.2, 0.5, 0, z0 + 1)
		vBox(icon, 24, 4, 10, 16, 12, ink, 0.22, 0, 0, z0 + 2)
		vBox(icon, 24, 10.5, 14, 3, 4.5, hex("0C1A26"), 0.4, 0, 0, z0 + 3)
	elseif kind == "refresh" then
		vRing(icon, 24, 3.5, 3.5, 17, 17, ink, 2.6, 0.5, 0, z0 + 1)
		-- Celah putus & ujung panah putar
		vBox(icon, 24, 14.5, 2, 7.5, 7, opts.bg or hex("E0F2FE"), 0.1, 0, 0, z0 + 2)
		vBox(icon, 24, 13.5, 2.8, 7, 2.8, ink, 0.3, 18, 0, z0 + 3)
		vBox(icon, 24, 17.5, 3.2, 2.8, 7, ink, 0.3, 18, 0, z0 + 3)
	elseif kind == "search" then
		vRing(icon, 24, 3, 3, 13, 13, ink, 2.4, 0.5, 0, z0 + 1)
		vBox(icon, 24, 13.5, 15.5, 8.5, 2.8, ink, 0.45, 45, 0, z0 + 2)
	elseif kind == "power" then
		vRing(icon, 24, 3.5, 4.5, 17, 17, ink, 2.6, 0.5, 0, z0 + 1)
		vBox(icon, 24, 9, 1.5, 6, 8, opts.bg or hex("0A1116"), 0, 0, 0, z0 + 2)
		vBox(icon, 24, 10.6, 2, 2.8, 10, ink, 0.45, 0, 0, z0 + 3)
	elseif kind == "win_min" then
		vBox(icon, 24, 5, 13.5, 14, 2.5, ink, 0.4, 0, 0, z0 + 1)
	elseif kind == "win_max" then
		vRing(icon, 24, 5, 5, 14, 14, ink, 2.0, 0.15, 0, z0 + 1)
	elseif kind == "win_close" then
		vBox(icon, 24, 4, 10.8, 16, 2.5, ink, 0.45, 45, 0, z0 + 1)
		vBox(icon, 24, 4, 10.8, 16, 2.5, ink, 0.45, -45, 0, z0 + 1)
	elseif kind == "alert" then
		vBox(icon, 24, 4, 4, 16, 16, ink, 0.22, 45, 0, z0 + 1)
		vBox(icon, 24, 10.7, 6.8, 2.6, 6.8, hex("FFFFFF"), 0.4, 0, 0, z0 + 2)
		vBox(icon, 24, 10.7, 15.2, 2.6, 2.6, hex("FFFFFF"), 0.5, 0, 0, z0 + 2)
	elseif kind == "check" then
		vBox(icon, 24, 4.2, 12.2, 7.2, 2.8, ink, 0.45, 44, 0, z0 + 1)
		vBox(icon, 24, 8.2, 10.5, 12.5, 2.8, ink, 0.45, -46, 0, z0 + 1)
	elseif kind == "cross" then
		vBox(icon, 24, 4, 10.6, 16, 2.8, ink, 0.45, 45, 0, z0 + 1)
		vBox(icon, 24, 4, 10.6, 16, 2.8, ink, 0.45, -45, 0, z0 + 1)
	elseif kind == "chat" then
		vBox(icon, 24, 2, 3, 20, 15, ink, 0.28, 0, 0, z0 + 1)
		vBox(icon, 24, 5, 14, 6, 6, ink, 0.15, 45, 0, z0 + 1)
		vBox(icon, 24, 6, 7.5, 12, 2.2, hex("0F766E"), 0.4, 0, 0, z0 + 2)
		vBox(icon, 24, 6, 11.5, 8.5, 2.2, hex("0F766E"), 0.4, 0, 0, z0 + 2)
	elseif kind == "note" then
		vBox(icon, 24, 4, 2, 16, 20, ink, 0.18, 0, 0, z0 + 1)
		vBox(icon, 24, 7, 6.5, 10, 2.2, hex("0B5642"), 0.4, 0, 0, z0 + 2)
		vBox(icon, 24, 7, 11, 10, 2.2, hex("0B5642"), 0.4, 0, 0, z0 + 2)
		vBox(icon, 24, 7, 15.5, 7, 2.2, hex("0B5642"), 0.4, 0, 0, z0 + 2)
	elseif kind == "chevron_down" then
		vBox(icon, 24, 4.5, 10.5, 9.5, 2.8, ink, 0.45, 42, 0, z0 + 1)
		vBox(icon, 24, 10, 10.5, 9.5, 2.8, ink, 0.45, -42, 0, z0 + 1)
	elseif kind == "backspace" then
		vBox(icon, 24, 7.5, 5, 14, 14, ink, 0.22, 0, 0, z0 + 1)
		vBox(icon, 24, 4.2, 7.8, 8.5, 8.5, ink, 0.18, 45, 0, z0 + 1)
		local bg = opts.bg or hex("FEF3C7")
		vBox(icon, 24, 11.2, 10.8, 7.2, 2.2, bg, 0.45, 45, 0, z0 + 2)
		vBox(icon, 24, 11.2, 10.8, 7.2, 2.2, bg, 0.45, -45, 0, z0 + 2)
	elseif kind == "swap" then
		vBox(icon, 24, 4, 7.5, 15, 2.5, ink, 0.45, 0, 0, z0 + 1)
		vBox(icon, 24, 14.5, 4.5, 6, 2.4, ink, 0.4, 42, 0, z0 + 1)
		vBox(icon, 24, 14.5, 10.5, 6, 2.4, ink, 0.4, -42, 0, z0 + 1)
		vBox(icon, 24, 5, 15, 15, 2.5, ink, 0.45, 0, 0, z0 + 1)
		vBox(icon, 24, 3.5, 12, 6, 2.4, ink, 0.4, -42, 0, z0 + 1)
		vBox(icon, 24, 3.5, 18, 6, 2.4, ink, 0.4, 42, 0, z0 + 1)
	elseif kind == "globe_mini" then
		vRing(icon, 24, 3, 3, 18, 18, ink, 2.0, 0.5, 0, z0 + 1)
		vRing(icon, 24, 7.5, 3, 9, 18, ink, 1.5, 0.5, 0, z0 + 1)
		vBox(icon, 24, 3.5, 11, 17, 2.0, ink, 0.4, 0, 0, z0 + 1)
	elseif kind == "smartphone" then
		vBox(icon, 24, 5, 2, 14, 20, ink, 0.22, 0, 0, z0 + 1)
		vBox(icon, 24, 6.8, 4.6, 10.4, 13.8, opts.screen or hex("0F766E"), 0.14, 0, 0, z0 + 2)
		vBox(icon, 24, 9.5, 3.0, 5, 1.1, hex("0F172A"), 0.5, 0, 0.35, z0 + 2)
		vBox(icon, 24, 10.4, 19.4, 3.2, 1.4, hex("0F172A"), 0.5, 0, 0.35, z0 + 2)
		vBox(icon, 24, 8.4, 7.2, 7.2, 2.0, hex("CCFBF1"), 0.4, 0, 0, z0 + 3)
		vBox(icon, 24, 8.4, 10.6, 5.2, 2.0, hex("FACC15"), 0.4, 0, 0, z0 + 3)
	end

	return icon
end

-- =============================================================================
-- 4. IKON KATEGORI PRODUK PPOB (untuk Dropdown Produk, Tabel, & Tarif Admin)
-- =============================================================================

local function resolveCategoryKey(productId: string): string
	local id = string.lower(productId)
	if id == "pln_prepaid" or id == "pln_postpaid" or string.find(id, "pln", 1, true) or string.find(id, "listrik", 1, true) then
		return "listrik"
	elseif id == "pdam_kota" or id == "pdam_kab" or string.find(id, "pdam", 1, true) or string.find(id, "air", 1, true) then
		return "air"
	elseif id == "bpjs" or string.find(id, "bpjs", 1, true) then
		return "bpjs"
	elseif id == "wifi" or string.find(id, "wifi", 1, true) or string.find(id, "internet", 1, true) then
		return "wifi"
	elseif id == "pulsa" or string.find(id, "pulsa", 1, true) then
		return "pulsa"
	elseif id == "transfer_bank" or string.find(id, "transfer", 1, true) then
		return "transfer"
	elseif id == "kolektif" or string.find(id, "kolektif", 1, true) then
		return "kolektif"
	elseif id == "cicilan" or string.find(id, "cicil", 1, true) then
		return "finance"
	elseif id == "pbb" or string.find(id, "pbb", 1, true) then
		return "pbb"
	elseif id == "topup_ewallet" or string.find(id, "wallet", 1, true) or string.find(id, "dompet", 1, true) then
		return "ewallet"
	end
	return "listrik"
end

function NusaDesktopArt.drawProductIcon(
	parent: GuiObject,
	productId: string,
	size: number,
	pos: UDim2,
	baseZ: number?
): Frame
	local cat = resolveCategoryKey(productId)
	local z0 = baseZ or (parent.ZIndex + 1)

	local bgColors: { [string]: { bg: Color3, stroke: Color3 } } = {
		listrik = { bg = hex("FEF3C7"), stroke = hex("D97706") },
		air = { bg = hex("E0F2FE"), stroke = hex("0284C7") },
		bpjs = { bg = hex("DCFCE7"), stroke = hex("15803D") },
		wifi = { bg = hex("E0E7FF"), stroke = hex("4338CA") },
		pulsa = { bg = hex("CCFBF1"), stroke = hex("0F766E") },
		transfer = { bg = hex("DBEAFE"), stroke = hex("1D4ED8") },
		kolektif = { bg = hex("FFEDD5"), stroke = hex("C2410C") },
		finance = { bg = hex("FEF9C3"), stroke = hex("A16207") },
		pbb = { bg = hex("ECFCCB"), stroke = hex("4D7C0F") },
		ewallet = { bg = hex("CFFAFE"), stroke = hex("0E7490") },
	}
	local pal = bgColors[cat] or bgColors.listrik

	local badge = Instance.new("Frame")
	badge.Name = "ProdIcon_" .. cat
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = pos
	badge.Size = UDim2.fromOffset(size, size)
	badge.BackgroundColor3 = pal.bg
	badge.BorderSizePixel = 0
	badge.ZIndex = z0
	addCorner(badge, 0.28, 0)
	addStroke(badge, pal.stroke, 1.4, 0.25)
	badge.Parent = parent

	if cat == "listrik" then
		-- Petir emas-oranye tajam 3 segmen
		vBox(badge, 24, 9.2, 3.2, 5.5, 8.2, hex("D97706"), 0.15, 22, 0, z0 + 1)
		vBox(badge, 24, 7.0, 10.2, 10.2, 3.2, hex("F59E0B"), 0.15, -6, 0, z0 + 1)
		vBox(badge, 24, 9.4, 11.4, 5.5, 8.8, hex("B45309"), 0.15, 22, 0, z0 + 1)
	elseif cat == "air" then
		-- Tetes air toska-biru dengan kilau sabit putih
		vBox(badge, 24, 8.2, 5.4, 7.6, 7.6, hex("0284C7"), 0.18, 45, 0, z0 + 1)
		vBox(badge, 24, 6.2, 9.2, 11.6, 11.6, hex("0284C7"), 0.5, 0, 0, z0 + 1)
		vBox(badge, 24, 8.8, 12.2, 3.2, 5.0, hex("E0F2FE"), 0.5, -18, 0.15, z0 + 2)
	elseif cat == "bpjs" then
		-- Perisai kesehatan hijau + palang medis putih
		vBox(badge, 24, 5.5, 4, 13, 11.5, hex("15803D"), 0.24, 0, 0, z0 + 1)
		vBox(badge, 24, 7.6, 10.8, 8.8, 8.8, hex("15803D"), 0.25, 45, 0, z0 + 1)
		vBox(badge, 24, 10.5, 6.6, 3.0, 9.2, hex("FFFFFF"), 0.25, 0, 0, z0 + 2)
		vBox(badge, 24, 7.4, 9.7, 9.2, 3.0, hex("FFFFFF"), 0.25, 0, 0, z0 + 2)
	elseif cat == "wifi" then
		-- 3 gelombang sinyal + titik pemancar
		vBox(badge, 24, 3.5, 6.2, 17, 2.6, hex("4338CA"), 0.5, 0, 0, z0 + 1)
		vBox(badge, 24, 6.2, 10.6, 11.6, 2.6, hex("4F46E5"), 0.5, 0, 0, z0 + 1)
		vBox(badge, 24, 8.8, 14.8, 6.4, 2.4, hex("6366F1"), 0.5, 0, 0, z0 + 1)
		vBox(badge, 24, 10.2, 18.2, 3.6, 3.6, hex("0EA5E9"), 0.5, 0, 0, z0 + 2)
	elseif cat == "pulsa" then
		-- Ponsel pintar + 3 batang sinyal naik
		vBox(badge, 24, 4.5, 4, 9.5, 16, hex("0F766E"), 0.22, 0, 0, z0 + 1)
		vBox(badge, 24, 6.2, 6.2, 6.1, 10.5, hex("F0FDFA"), 0.14, 0, 0, z0 + 2)
		vBox(badge, 24, 15.5, 14.5, 2.2, 5.5, hex("0D9488"), 0.3, 0, 0, z0 + 1)
		vBox(badge, 24, 18.3, 10.8, 2.2, 9.2, hex("0F766E"), 0.3, 0, 0, z0 + 1)
		vBox(badge, 24, 15.5, 6.5, 4.8, 2.4, hex("F59E0B"), 0.4, 0, 0, z0 + 2)
	elseif cat == "transfer" then
		-- Panah transfer dua arah di atas kartu bank
		vBox(badge, 24, 4, 6.8, 14, 2.8, hex("1D4ED8"), 0.4, 0, 0, z0 + 1)
		vBox(badge, 24, 13.8, 4.2, 5.8, 2.4, hex("1D4ED8"), 0.4, 42, 0, z0 + 1)
		vBox(badge, 24, 13.8, 9.4, 5.8, 2.4, hex("1D4ED8"), 0.4, -42, 0, z0 + 1)
		vBox(badge, 24, 6, 14.4, 14, 2.8, hex("0284C7"), 0.4, 0, 0, z0 + 1)
		vBox(badge, 24, 4.4, 11.8, 5.8, 2.4, hex("0284C7"), 0.4, -42, 0, z0 + 1)
		vBox(badge, 24, 4.4, 17.0, 5.8, 2.4, hex("0284C7"), 0.4, 42, 0, z0 + 1)
	elseif cat == "kolektif" then
		-- Map RT + 2 profil warga
		vBox(badge, 24, 4, 5.5, 8, 4, hex("EA580C"), 0.25, 0, 0, z0 + 1)
		vBox(badge, 24, 4, 8, 16, 11.5, hex("C2410C"), 0.18, 0, 0, z0 + 1)
		vBox(badge, 24, 8.2, 10.6, 3.6, 3.6, hex("FFF7ED"), 0.5, 0, 0, z0 + 2)
		vBox(badge, 24, 12.6, 10.6, 3.6, 3.6, hex("FDE68A"), 0.5, 0, 0, z0 + 2)
		vBox(badge, 24, 7.2, 15.0, 9.6, 3.2, hex("FFF7ED"), 0.4, 0, 0, z0 + 2)
	elseif cat == "finance" then
		-- Kartu angsuran + koin emas
		vBox(badge, 24, 4, 6, 16, 12, hex("A16207"), 0.2, 0, 0, z0 + 1)
		vBox(badge, 24, 4, 9, 16, 2.8, hex("FEF08A"), 0, 0, 0, z0 + 2)
		vBox(badge, 24, 6.5, 13.5, 6, 2.2, hex("FFFFFF"), 0.4, 0, 0, z0 + 2)
		vBox(badge, 24, 14.5, 12.8, 3.6, 3.6, hex("FACC15"), 0.5, 0, 0, z0 + 2)
	elseif cat == "pbb" then
		-- Rumah limasan kampung + garis bidang tanah
		vBox(badge, 24, 5, 7.5, 14, 4.5, hex("4D7C0F"), 0.25, 0, 0, z0 + 1)
		vBox(badge, 24, 8, 4.6, 8, 4.2, hex("4D7C0F"), 0.25, 0, 0, z0 + 1)
		vBox(badge, 24, 6.8, 11.5, 10.4, 7.2, hex("65A30D"), 0.14, 0, 0, z0 + 1)
		vBox(badge, 24, 10.5, 14, 3, 4.7, hex("ECFCCB"), 0.2, 0, 0, z0 + 2)
		vBox(badge, 24, 3.5, 19, 17, 2.2, hex("3F6212"), 0.4, 0, 0, z0 + 2)
	else -- ewallet
		-- Dompet digital lipat + koin emas
		vBox(badge, 24, 4, 7.5, 16, 12, hex("0E7490"), 0.22, 0, 0, z0 + 1)
		vBox(badge, 24, 13.5, 11.2, 7, 4.6, hex("155E75"), 0.3, 0, 0, z0 + 2)
		vBox(badge, 24, 15.2, 12.4, 2.4, 2.4, hex("FDE047"), 0.5, 0, 0, z0 + 3)
		vBox(badge, 24, 8.5, 4.2, 6, 6, hex("FACC15"), 0.5, 0, 0, z0)
	end

	return badge
end

-- =============================================================================
-- 5. LOGO BOOTING & LOCKSCREEN NUSAOS 11
-- =============================================================================

function NusaDesktopArt.drawBootLogo(parent: GuiObject, size: number, pos: UDim2, baseZ: number?): Frame
	local z0 = baseZ or (parent.ZIndex + 1)
	local holder = Instance.new("Frame")
	holder.Name = "NusaOSBootLogo"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = pos
	holder.Size = UDim2.fromOffset(size, size)
	holder.BackgroundTransparency = 1
	holder.ZIndex = z0
	holder.Parent = parent

	-- Cincin orbital luar + dalam
	vRing(holder, 64, 3, 3, 58, 58, hex("2D6B82"), 2.2, 0.5, 0, z0 + 1)
	vBox(holder, 64, 8, 8, 48, 48, hex("102636"), 0.5, 0, 0, z0 + 1)
	-- 4 panel jendela Nusantara di tengah
	vBox(holder, 64, 17, 17, 13.5, 13.5, hex("22C58B"), 0.24, 0, 0, z0 + 2)
	vBox(holder, 64, 33.5, 17, 13.5, 13.5, hex("FBBF24"), 0.24, 0, 0, z0 + 2)
	vBox(holder, 64, 17, 33.5, 13.5, 13.5, hex("38BDF8"), 0.24, 0, 0, z0 + 2)
	vBox(holder, 64, 33.5, 33.5, 13.5, 13.5, hex("F97352"), 0.24, 0, 0, z0 + 2)
	-- Kilau atas halus pada dua panel atas
	vBox(holder, 64, 19, 19, 9.5, 3.2, hex("FFFFFF"), 0.45, 0, 0.65, z0 + 3)
	vBox(holder, 64, 35.5, 19, 9.5, 3.2, hex("FFFFFF"), 0.45, 0, 0.65, z0 + 3)

	return holder
end

return NusaDesktopArt
