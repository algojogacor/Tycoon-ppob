--!strict
-- DevFallbackBuilder.luau
-- Modul fallback 3D terisolasi sesuai AGENT_INSTRUCTIONS.md, docs/03_MAP_AND_STUDIO_CONTRACT.md,
-- dan arah seni kampung Indonesia di .agents/skills/roblox-loket-art/SKILL.md.
-- Default NONAKTIF di produksi (ENABLE_DEV_FALLBACK = false).
-- Di Roblox Studio, aktif otomatis hanya bila Workspace.Plots / ReplicatedStorage.Assets belum tersedia.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DevFallbackBuilder = {}

-- ATURAN KERAS PIVOT V1.1 (ASSET-FIRST): DevFallbackBuilder kotak-kotak dinonaktifkan.
-- Seluruh peta, loket, properti Creator Store, dan rig NPC R15 hidup langsung di Studio DataModel.
local ENABLE_DEV_FALLBACK = false
local ENABLE_IN_STUDIO_WHEN_MISSING = false

local PLOT_COUNT = 6
local PLOT_SPACING = 36
local PLOT_START_X = -((PLOT_COUNT - 1) * PLOT_SPACING) * 0.5
local PLOT_ORIGIN_Z = 22

-- Palet kampung Indonesia hangat (hindari abu-abu polos & neon generik)
local PALETTE = {
	LoketGreen = Color3.fromRGB(22, 126, 90),
	LoketGreenDark = Color3.fromRGB(16, 92, 66),
	CreamWall = Color3.fromRGB(246, 239, 224),
	WarmPlaster = Color3.fromRGB(236, 226, 206),
	Terracotta = Color3.fromRGB(184, 86, 56),
	TerracottaDark = Color3.fromRGB(148, 66, 42),
	WoodWarm = Color3.fromRGB(146, 98, 58),
	WoodDark = Color3.fromRGB(98, 64, 38),
	BannerYellow = Color3.fromRGB(234, 174, 34),
	BannerRed = Color3.fromRGB(196, 60, 52),
	CeramicTile = Color3.fromRGB(238, 233, 222),
	TileGrouting = Color3.fromRGB(214, 206, 192),
	Asphalt = Color3.fromRGB(64, 68, 74),
	Sidewalk = Color3.fromRGB(204, 198, 186),
	GrassWarm = Color3.fromRGB(108, 146, 78),
	LeafMain = Color3.fromRGB(72, 134, 64),
	LeafLight = Color3.fromRGB(96, 156, 76),
	LeafDeep = Color3.fromRGB(54, 108, 52),
	GlassTint = Color3.fromRGB(178, 214, 224),
	MetalDark = Color3.fromRGB(68, 74, 82),
	PlasticRed = Color3.fromRGB(198, 58, 54),
	PlasticBlue = Color3.fromRGB(48, 114, 178),
}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3?,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Shape: Enum.PartType?,
	CastShadow: boolean?,
	Parent: Instance?,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color or PALETTE.CreamWall
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.CanCollide = if props.CanCollide == nil then true else props.CanCollide
	part.CastShadow = if props.CastShadow == nil then true else props.CastShadow
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		part.Shape = props.Shape
	end
	if props.Parent then
		part.Parent = props.Parent
	end
	return part
end

local function makeAnchor(name: string, cf: CFrame, size: Vector3, parent: Instance): Part
	return makePart({
		Name = name,
		Size = size,
		CFrame = cf,
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- SurfaceGui tegas dengan FixedSize agar teks selalu tajam dan anti-hilang di semua sudut & klon
local function addSurfaceSign(
	parent: BasePart,
	face: Enum.NormalId,
	bgColor: Color3,
	titleText: string,
	subText: string?,
	titleColor: Color3?,
	subColor: Color3?,
	canvasW: number?,
	canvasH: number?
)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SignGui_" .. face.Name
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(canvasW or 800, canvasH or 200)
	sg.LightInfluence = 0.2
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = bgColor
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.08, 0)
	pad.PaddingBottom = UDim.new(0.08, 0)
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = bg

	local title = Instance.new("TextLabel")
	title.Size = if subText then UDim2.fromScale(1, 0.56) else UDim2.fromScale(1, 1)
	title.BackgroundTransparency = 1
	title.Text = titleText
	title.TextColor3 = titleColor or Color3.fromRGB(255, 252, 244)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.Parent = bg

	if subText then
		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.fromScale(1, 0.36)
		sub.Position = UDim2.fromScale(0, 0.62)
		sub.BackgroundTransparency = 1
		sub.Text = subText
		sub.TextColor3 = subColor or Color3.fromRGB(255, 228, 128)
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.Parent = bg
	end
end

-- Pencahayaan siang hangat khas kampung Indonesia (roblox-loket-art & roblox-building)
local function configureIndonesianLighting()
	Lighting.ClockTime = 14.2
	Lighting.GeographicLatitude = -6.2 -- Nuansa tropis khatulistiwa
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(122, 115, 102)
	Lighting.OutdoorAmbient = Color3.fromRGB(154, 146, 134)
	Lighting.EnvironmentDiffuseScale = 0.78
	Lighting.EnvironmentSpecularScale = 0.55
	Lighting.GlobalShadows = true

	local oldAtmo = Lighting:FindFirstChild("PPOB_Atmosphere")
	if oldAtmo then
		oldAtmo:Destroy()
	end
	local atmo = Instance.new("Atmosphere")
	atmo.Name = "PPOB_Atmosphere"
	atmo.Density = 0.22
	atmo.Offset = 0.2
	atmo.Color = Color3.fromRGB(228, 220, 206)
	atmo.Decay = Color3.fromRGB(186, 174, 152)
	atmo.Glare = 0.12
	atmo.Haze = 0.75
	atmo.Parent = Lighting

	local oldCC = Lighting:FindFirstChild("PPOB_ColorWarmth")
	if oldCC then
		oldCC:Destroy()
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "PPOB_ColorWarmth"
	cc.Brightness = 0.03
	cc.Contrast = 0.06
	cc.Saturation = 0.12
	cc.TintColor = Color3.fromRGB(255, 250, 240)
	cc.Parent = Lighting

	if not Lighting:FindFirstChild("PPOB_SunRays") then
		local rays = Instance.new("SunRaysEffect")
		rays.Name = "PPOB_SunRays"
		rays.Intensity = 0.08
		rays.Spread = 0.65
		rays.Parent = Lighting
	end
end

-- Pohon tropis rindang dengan batang Cylinder sumbu-X yang benar + tajuk berlapis
local function buildTropicalTree(parent: Instance, pos: Vector3, scale: number)
	local tree = Instance.new("Model")
	tree.Name = "PohonRindang"

	local trunkH = 8.5 * scale
	local trunkD = 1.35 * scale
	-- Catatan Roblox: sumbu panjang Cylinder adalah X, sehingga tinggi = Size.X dan diputar 90 deg pada Z
	makePart({
		Name = "Trunk",
		Size = Vector3.new(trunkH, trunkD, trunkD),
		CFrame = CFrame.new(pos + Vector3.new(0, trunkH * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = tree,
	})

	-- Akar pangkal kecil
	makePart({
		Name = "RootBase",
		Size = Vector3.new(0.8 * scale, trunkD * 1.45, trunkD * 1.45),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.4 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = tree,
	})

	-- Dahan miring kiri & kanan
	makePart({
		Name = "BranchL",
		Size = Vector3.new(3.2 * scale, 0.55 * scale, 0.55 * scale),
		CFrame = CFrame.new(pos + Vector3.new(-1.1 * scale, trunkH * 0.78, 0.2 * scale))
			* CFrame.Angles(0, 0, math.rad(48)),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = tree,
	})
	makePart({
		Name = "BranchR",
		Size = Vector3.new(2.8 * scale, 0.5 * scale, 0.5 * scale),
		CFrame = CFrame.new(pos + Vector3.new(1.0 * scale, trunkH * 0.72, -0.3 * scale))
			* CFrame.Angles(0, 0, math.rad(-52)),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = tree,
	})

	-- Tajuk daun multi-klaster asimetris (terlihat rindang alami, bukan satu bola!)
	local canopyBaseY = pos.Y + trunkH * 0.92
	local clusters = {
		{ off = Vector3.new(0, 1.2, 0), sz = Vector3.new(7.4, 4.8, 7.2), col = PALETTE.LeafMain },
		{ off = Vector3.new(-2.4, 0.4, 1.2), sz = Vector3.new(5.2, 3.8, 5.0), col = PALETTE.LeafDeep },
		{ off = Vector3.new(2.5, 0.6, -1.0), sz = Vector3.new(5.0, 3.6, 5.2), col = PALETTE.LeafLight },
		{ off = Vector3.new(0.6, 2.8, -0.4), sz = Vector3.new(5.2, 3.4, 5.0), col = PALETTE.LeafLight },
		{ off = Vector3.new(-1.2, 1.8, -1.9), sz = Vector3.new(4.4, 3.2, 4.4), col = PALETTE.LeafMain },
	}
	for idx, c in ipairs(clusters) do
		makePart({
			Name = "Canopy_" .. tostring(idx),
			Size = c.sz * scale,
			CFrame = CFrame.new(pos.X + c.off.X * scale, canopyBaseY + c.off.Y * scale, pos.Z + c.off.Z * scale),
			Color = c.col,
			Material = Enum.Material.Grass,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			Parent = tree,
		})
	end

	tree.Parent = parent
end

-- Tiang listrik beton/besi khas Indonesia + lampu jalan + isolator
local function buildUtilityPole(parent: Instance, pos: Vector3): Vector3
	local pole = Instance.new("Model")
	pole.Name = "TiangListrik"

	makePart({
		Name = "BaseCollar",
		Size = Vector3.new(1.4, 1.4, 1.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.7, 0)),
		Color = Color3.fromRGB(178, 174, 166),
		Material = Enum.Material.Concrete,
		Parent = pole,
	})
	makePart({
		Name = "PoleShaft",
		Size = Vector3.new(17.5, 0.72, 0.72),
		CFrame = CFrame.new(pos + Vector3.new(0, 8.75, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 114, 120),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = pole,
	})
	makePart({
		Name = "CrossArm",
		Size = Vector3.new(4.4, 0.3, 0.3),
		CFrame = CFrame.new(pos + Vector3.new(0, 16.0, 0)),
		Color = PALETTE.MetalDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = pole,
	})
	-- Isolator keramik kecil di cross-arm
	for _, xOff in { -1.8, 0, 1.8 } do
		makePart({
			Name = "Isolator",
			Size = Vector3.new(0.28, 0.45, 0.28),
			CFrame = CFrame.new(pos + Vector3.new(xOff, 16.3, 0)),
			Color = Color3.fromRGB(142, 74, 52),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = pole,
		})
	end
	-- Lengan lampu jalan mengarah ke jalan (-Z)
	makePart({
		Name = "LampArm",
		Size = Vector3.new(0.2, 0.2, 3.2),
		CFrame = CFrame.new(pos + Vector3.new(0, 14.3, -1.6)) * CFrame.Angles(math.rad(-14), 0, 0),
		Color = PALETTE.MetalDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = pole,
	})
	makePart({
		Name = "LampHousing",
		Size = Vector3.new(0.95, 0.35, 1.5),
		CFrame = CFrame.new(pos + Vector3.new(0, 14.6, -3.0)),
		Color = Color3.fromRGB(246, 232, 186),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = pole,
	})

	pole.Parent = parent
	return pos + Vector3.new(0, 16.25, 0)
end

-- Bentangkan kabel udara tipis antar tiang listrik
local function buildOverheadWires(parent: Instance, poleTops: { Vector3 })
	for i = 1, #poleTops - 1 do
		local a = poleTops[i]
		local b = poleTops[i + 1]
		for _, yDrop in { 0, -0.55 } do
			local p1 = a + Vector3.new(0, yDrop, 0)
			local p2 = b + Vector3.new(0, yDrop, 0)
			local mid = (p1 + p2) * 0.5 + Vector3.new(0, -0.65, 0)
			-- 2 segmen kabel sedikit melengkung ke bawah (catenary)
			for _, seg in { { p1, mid }, { mid, p2 } } do
				local sA = seg[1]
				local sB = seg[2]
				local dist = (sB - sA).Magnitude
				makePart({
					Name = "KabelUdara",
					Size = Vector3.new(0.08, 0.08, dist),
					CFrame = CFrame.lookAt((sA + sB) * 0.5, sB),
					Color = Color3.fromRGB(36, 38, 42),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					CastShadow = false,
					Parent = parent,
				})
			end
		end
	end
end

-- Motor bebek/matic khas kampung parkir (properti bercerita!)
local function buildParkedMotorbike(parent: Instance, cf: CFrame, bodyColor: Color3)
	local moto = Instance.new("Model")
	moto.Name = "MotorParkir"

	-- Roda depan & belakang (Cylinder sumbu X = lebar ban)
	for _, zWheel in { -1.45, 1.45 } do
		makePart({
			Name = "Wheel",
			Size = Vector3.new(0.45, 1.5, 1.5),
			CFrame = cf * CFrame.new(0, 0.75, zWheel),
			Color = Color3.fromRGB(38, 40, 44),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = moto,
		})
		makePart({
			Name = "Rim",
			Size = Vector3.new(0.48, 0.85, 0.85),
			CFrame = cf * CFrame.new(0, 0.75, zWheel),
			Color = Color3.fromRGB(186, 190, 196),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = moto,
		})
	end

	-- Bodi bawah, jok hitam, sayap depan, stang, lampu depan
	makePart({
		Name = "BodyDeck",
		Size = Vector3.new(0.95, 0.75, 2.7),
		CFrame = cf * CFrame.new(0, 1.45, 0.15),
		Color = bodyColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = moto,
	})
	makePart({
		Name = "Seat",
		Size = Vector3.new(0.9, 0.35, 1.65),
		CFrame = cf * CFrame.new(0, 2.0, 0.65),
		Color = Color3.fromRGB(44, 46, 52),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = moto,
	})
	makePart({
		Name = "FrontShield",
		Size = Vector3.new(1.05, 1.7, 0.45),
		CFrame = cf * CFrame.new(0, 1.9, -1.05) * CFrame.Angles(math.rad(-14), 0, 0),
		Color = bodyColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = moto,
	})
	makePart({
		Name = "Handlebar",
		Size = Vector3.new(1.85, 0.2, 0.25),
		CFrame = cf * CFrame.new(0, 2.8, -1.15),
		Color = PALETTE.MetalDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = moto,
	})
	makePart({
		Name = "Headlight",
		Size = Vector3.new(0.55, 0.35, 0.22),
		CFrame = cf * CFrame.new(0, 2.75, -1.3),
		Color = Color3.fromRGB(252, 246, 214),
		Material = Enum.Material.Glass,
		CanCollide = false,
		Parent = moto,
	})

	moto.Parent = parent
end

-- Kursi plastik khas warung/loket Indonesia (4 kaki + dudukan)
local function buildPlasticStool(parent: Instance, cf: CFrame, color: Color3)
	local stool = Instance.new("Model")
	stool.Name = "KursiPlastik"

	makePart({
		Name = "Seat",
		Size = Vector3.new(1.35, 0.18, 1.35),
		CFrame = cf * CFrame.new(0, 1.45, 0),
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = stool,
	})
	for _, corner in {
		Vector3.new(-0.52, 0.72, -0.52),
		Vector3.new(0.52, 0.72, -0.52),
		Vector3.new(-0.52, 0.72, 0.52),
		Vector3.new(0.52, 0.72, 0.52),
	} do
		makePart({
			Name = "Leg",
			Size = Vector3.new(0.18, 1.44, 0.18),
			CFrame = cf * CFrame.new(corner),
			Color = color,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = stool,
		})
	end

	stool.Parent = parent
end

-- Pos Ronda Kampung Indonesia (gazebo kayu + atap genteng + kentongan + bangku!)
local function buildPosRonda(parent: Instance, pos: Vector3)
	local ronda = Instance.new("Model")
	ronda.Name = "PosRondaKampung"
	local origin = CFrame.new(pos)

	-- Panggung lantai kayu
	makePart({
		Name = "Deck",
		Size = Vector3.new(11, 1.1, 9),
		CFrame = origin * CFrame.new(0, 0.55, 0),
		Color = PALETTE.WoodWarm,
		Material = Enum.Material.WoodPlanks,
		Parent = ronda,
	})
	-- 4 tiang kayu + sandaran pagar
	for _, pOff in {
		Vector3.new(-4.8, 4.3, -3.8),
		Vector3.new(4.8, 4.3, -3.8),
		Vector3.new(-4.8, 4.3, 3.8),
		Vector3.new(4.8, 4.3, 3.8),
	} do
		makePart({
			Name = "Pillar",
			Size = Vector3.new(0.55, 6.8, 0.55),
			CFrame = origin * CFrame.new(pOff),
			Color = PALETTE.WoodDark,
			Material = Enum.Material.Wood,
			Parent = ronda,
		})
	end
	makePart({
		Name = "RailBack",
		Size = Vector3.new(9.6, 1.4, 0.3),
		CFrame = origin * CFrame.new(0, 2.2, -3.8),
		Color = PALETTE.WoodWarm,
		Material = Enum.Material.Wood,
		Parent = ronda,
	})
	-- Atap limas/pelana terakota berlapis
	makePart({
		Name = "RoofFront",
		Size = Vector3.new(13.2, 0.45, 6.4),
		CFrame = origin * CFrame.new(0, 8.6, 2.5) * CFrame.Angles(math.rad(22), 0, 0),
		Color = PALETTE.Terracotta,
		Material = Enum.Material.Metal,
		Parent = ronda,
	})
	makePart({
		Name = "RoofBack",
		Size = Vector3.new(13.2, 0.45, 6.4),
		CFrame = origin * CFrame.new(0, 8.6, -2.5) * CFrame.Angles(math.rad(-22), 0, 0),
		Color = PALETTE.Terracotta,
		Material = Enum.Material.Metal,
		Parent = ronda,
	})
	makePart({
		Name = "RidgeCap",
		Size = Vector3.new(13.5, 0.5, 0.8),
		CFrame = origin * CFrame.new(0, 9.85, 0),
		Color = PALETTE.TerracottaDark,
		Material = Enum.Material.Metal,
		Parent = ronda,
	})
	-- Papan nama Pos Ronda + Kentongan bambu!
	local signBoard = makePart({
		Name = "PosRondaSign",
		Size = Vector3.new(6.8, 1.5, 0.25),
		CFrame = origin * CFrame.new(0, 7.2, 4.15),
		Color = PALETTE.LoketGreenDark,
		Parent = ronda,
	})
	addSurfaceSign(signBoard, Enum.NormalId.Back, PALETTE.LoketGreenDark, "POS RONDA RT 04", "TAMU WAJIB LAPOR 1x24 JAM", nil, nil, 640, 150)

	makePart({
		Name = "Kentongan",
		Size = Vector3.new(2.2, 0.55, 0.55),
		CFrame = origin * CFrame.new(4.1, 5.2, 3.8) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(186, 154, 92),
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = ronda,
	})
	-- Balai-balai kayu tempat duduk + umbul-umbul meriah mengapit Pos Ronda
	makePart({
		Name = "BalaiKayu",
		Size = Vector3.new(8.2, 0.4, 2.8),
		CFrame = origin * CFrame.new(0, 2.1, -1.8),
		Color = PALETTE.WoodWarm,
		Material = Enum.Material.WoodPlanks,
		Parent = ronda,
	})
	for _, xFlag in { -7.2, 7.2 } do
		makePart({
			Name = "TiangUmbul",
			Size = Vector3.new(11.5, 0.25, 0.25),
			CFrame = origin * CFrame.new(xFlag, 5.75, 4.4) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(178, 150, 92),
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = ronda,
		})
		makePart({
			Name = "KainUmbulAtas",
			Size = Vector3.new(1.1, 3.4, 0.12),
			CFrame = origin * CFrame.new(xFlag + 0.65, 9.2, 4.4),
			Color = PALETTE.BannerRed,
			Material = Enum.Material.Fabric,
			CanCollide = false,
			Parent = ronda,
		})
		makePart({
			Name = "KainUmbulBawah",
			Size = Vector3.new(1.0, 3.2, 0.12),
			CFrame = origin * CFrame.new(xFlag + 0.6, 5.9, 4.4),
			Color = PALETTE.CreamWall,
			Material = Enum.Material.Fabric,
			CanCollide = false,
			Parent = ronda,
		})
	end

	ronda.Parent = parent
end

-- Gapura Kampung Indonesia penutup ujung jalan (hilangkan kesan tepi peta kosong!)
local function buildGapuraKampung(parent: Instance, xPos: number)
	local gapura = Instance.new("Model")
	gapura.Name = if xPos < 0 then "GapuraBarat" else "GapuraTimur"
	local origin = CFrame.new(xPos, 0.25, 0) * CFrame.Angles(0, math.rad(if xPos < 0 then -90 else 90), 0)

	for _, sideX in { -11.5, 11.5 } do
		makePart({
			Name = "PilarBawah",
			Size = Vector3.new(2.8, 4.5, 2.8),
			CFrame = origin * CFrame.new(sideX, 2.25, 0),
			Color = PALETTE.Terracotta,
			Material = Enum.Material.Brick,
			Parent = gapura,
		})
		makePart({
			Name = "PilarAtas",
			Size = Vector3.new(2.2, 9.5, 2.2),
			CFrame = origin * CFrame.new(sideX, 9.25, 0),
			Color = PALETTE.CreamWall,
			Material = Enum.Material.Concrete,
			Parent = gapura,
		})
		makePart({
			Name = "TopiPilar",
			Size = Vector3.new(3.0, 0.9, 3.0),
			CFrame = origin * CFrame.new(sideX, 14.4, 0),
			Color = PALETTE.LoketGreenDark,
			Material = Enum.Material.Metal,
			Parent = gapura,
		})
	end

	-- Balok melintang + papan ucapan Gapura + atap kecil
	makePart({
		Name = "GapuraBeam",
		Size = Vector3.new(25.8, 3.6, 1.2),
		CFrame = origin * CFrame.new(0, 13.8, 0),
		Color = PALETTE.BannerYellow,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = gapura,
	})
	makePart({
		Name = "GapuraRoof",
		Size = Vector3.new(26.6, 0.7, 2.8),
		CFrame = origin * CFrame.new(0, 15.9, 0),
		Color = PALETTE.Terracotta,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = gapura,
	})
	local signFront = makePart({
		Name = "GapuraFrontPlate",
		Size = Vector3.new(22.4, 2.95, 0.14),
		CFrame = origin * CFrame.new(0, 13.8, -0.68),
		Color = PALETTE.LoketGreen,
		CanCollide = false,
		Parent = gapura,
	})
	addSurfaceSign(signFront, Enum.NormalId.Front, PALETTE.LoketGreen, "SELAMAT DATANG", "KAMPUNG LOKET PPOB • RT 04 / RW 02", nil, nil, 1120, 220)
	local signBack = makePart({
		Name = "GapuraBackPlate",
		Size = Vector3.new(22.4, 2.95, 0.14),
		CFrame = origin * CFrame.new(0, 13.8, 0.68),
		Color = PALETTE.LoketGreen,
		CanCollide = false,
		Parent = gapura,
	})
	addSurfaceSign(signBack, Enum.NormalId.Back, PALETTE.LoketGreen, "TERIMA KASIH", "HATI-HATI DI JALAN • KAMPUNG LOKET", nil, nil, 1120, 220)

	gapura.Parent = parent
end

-- Rumah / Warung tetangga kampung dengan siluet atap genteng, jendela, pintu, teras
local function buildKampungHouse(
	parent: Instance,
	name: string,
	pos: Vector3,
	facingZ: number,
	wallColor: Color3,
	roofColor: Color3,
	shopTitle: string?,
	shopSub: string?
)
	local house = Instance.new("Model")
	house.Name = name
	local rot = if facingZ > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
	local origin = CFrame.new(pos) * rot

	makePart({
		Name = "Foundation",
		Size = Vector3.new(22, 0.7, 16),
		CFrame = origin * CFrame.new(0, 0.35, 0),
		Color = PALETTE.TileGrouting,
		Material = Enum.Material.Concrete,
		Parent = house,
	})
	makePart({
		Name = "MainWalls",
		Size = Vector3.new(19, 9.2, 12),
		CFrame = origin * CFrame.new(0, 5.3, 1.2),
		Color = wallColor,
		Material = Enum.Material.Concrete,
		Parent = house,
	})
	-- Lis tembok bawah batu/cat gelap
	makePart({
		Name = "Wainscot",
		Size = Vector3.new(19.2, 2.2, 12.2),
		CFrame = origin * CFrame.new(0, 1.8, 1.2),
		Color = PALETTE.WarmPlaster,
		Material = Enum.Material.Brick,
		Parent = house,
	})
	-- Pintu kayu + kusen
	makePart({
		Name = "DoorFrame",
		Size = Vector3.new(3.6, 6.8, 0.4),
		CFrame = origin * CFrame.new(-4.5, 4.1, -4.85),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Parent = house,
	})
	makePart({
		Name = "DoorLeaf",
		Size = Vector3.new(3.0, 6.3, 0.3),
		CFrame = origin * CFrame.new(-4.5, 3.95, -4.92),
		Color = PALETTE.WoodWarm,
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = house,
	})
	-- 2 jendela berkusen kayu + kaca
	for _, xWin in { 1.5, 6.0 } do
		makePart({
			Name = "WindowFrame",
			Size = Vector3.new(3.4, 3.6, 0.4),
			CFrame = origin * CFrame.new(xWin, 5.4, -4.85),
			Color = PALETTE.WoodDark,
			Material = Enum.Material.Wood,
			Parent = house,
		})
		makePart({
			Name = "WindowGlass",
			Size = Vector3.new(2.8, 3.0, 0.2),
			CFrame = origin * CFrame.new(xWin, 5.4, -4.98),
			Color = PALETTE.GlassTint,
			Material = Enum.Material.Glass,
			Transparency = 0.25,
			CanCollide = false,
			Parent = house,
		})
	end
	-- Atap pelana genteng (2 bidang miring + bubungan + lisplang)
	makePart({
		Name = "RoofFront",
		Size = Vector3.new(23.2, 0.55, 10.6),
		CFrame = origin * CFrame.new(0, 11.4, -3.4) * CFrame.Angles(math.rad(-22), 0, 0),
		Color = roofColor,
		Material = Enum.Material.Metal,
		Parent = house,
	})
	makePart({
		Name = "RoofBack",
		Size = Vector3.new(23.2, 0.55, 10.6),
		CFrame = origin * CFrame.new(0, 11.4, 5.8) * CFrame.Angles(math.rad(22), 0, 0),
		Color = roofColor,
		Material = Enum.Material.Metal,
		Parent = house,
	})
	makePart({
		Name = "RoofRidge",
		Size = Vector3.new(23.6, 0.65, 0.9),
		CFrame = origin * CFrame.new(0, 13.4, 1.2),
		Color = PALETTE.TerracottaDark,
		Material = Enum.Material.Metal,
		Parent = house,
	})
	-- Kanopi teras depan + tiang
	makePart({
		Name = "PorchAwning",
		Size = Vector3.new(19.6, 0.35, 3.8),
		CFrame = origin * CFrame.new(0, 8.2, -6.5) * CFrame.Angles(math.rad(-14), 0, 0),
		Color = roofColor,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = house,
	})
	for _, xPil in { -9.0, 9.0 } do
		makePart({
			Name = "PorchPillar",
			Size = Vector3.new(0.6, 7.6, 0.6),
			CFrame = origin * CFrame.new(xPil, 4.4, -7.8),
			Color = PALETTE.CreamWall,
			Material = Enum.Material.Concrete,
			Parent = house,
		})
	end

	if shopTitle then
		local fascia = makePart({
			Name = "WarungSign",
			Size = Vector3.new(12.5, 2.2, 0.35),
			CFrame = origin * CFrame.new(0, 9.4, -7.5),
			Color = roofColor,
			CanCollide = false,
			Parent = house,
		})
		addSurfaceSign(fascia, Enum.NormalId.Front, roofColor, shopTitle, shopSub, nil, nil, 800, 180)
	end

	house.Parent = parent
end

-- Bangunan fasilitas tukar uang di seberang jalan (siluet ruko/pos lengkap!)
local function buildExchangeStall(
	parent: Instance,
	id: string,
	title: string,
	subtitle: string,
	pos: Vector3,
	facingZ: number,
	wallColor: Color3,
	accentColor: Color3
)
	local model = Instance.new("Model")
	model.Name = id

	local rot = if facingZ > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
	local origin = CFrame.new(pos) * rot

	makePart({
		Name = "Floor",
		Size = Vector3.new(20, 0.6, 14),
		CFrame = origin * CFrame.new(0, 0.3, 0),
		Color = PALETTE.CeramicTile,
		Material = Enum.Material.Concrete,
		Parent = model,
	})
	makePart({
		Name = "Body",
		Size = Vector3.new(17, 9.0, 9.5),
		CFrame = origin * CFrame.new(0, 5.1, 1.5),
		Color = wallColor,
		Material = Enum.Material.Concrete,
		Parent = model,
	})
	-- Etalase kaca + pintu depan
	makePart({
		Name = "StoreWindow",
		Size = Vector3.new(8.5, 4.8, 0.3),
		CFrame = origin * CFrame.new(2.6, 4.4, -3.35),
		Color = PALETTE.GlassTint,
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Parent = model,
	})
	makePart({
		Name = "StoreDoor",
		Size = Vector3.new(3.4, 6.6, 0.35),
		CFrame = origin * CFrame.new(-4.8, 3.9, -3.35),
		Color = PALETTE.WoodWarm,
		Material = Enum.Material.Wood,
		Parent = model,
	})
	-- Atap miring + lisplang depan
	makePart({
		Name = "RoofMain",
		Size = Vector3.new(19.6, 0.55, 13.5),
		CFrame = origin * CFrame.new(0, 10.4, 0.6) * CFrame.Angles(math.rad(-10), 0, 0),
		Color = accentColor,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	makePart({
		Name = "Awning",
		Size = Vector3.new(18.6, 0.35, 4.0),
		CFrame = origin * CFrame.new(0, 8.2, -5.0) * CFrame.Angles(math.rad(-14), 0, 0),
		Color = accentColor,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = model,
	})
	-- Papan nama di atas kanopi (face Front = -Z lokal = +Z dunia menghadap jalan!)
	local fasciaFrame = makePart({
		Name = "FasciaFrame",
		Size = Vector3.new(16.4, 2.7, 0.45),
		CFrame = origin * CFrame.new(0, 11.4, -4.4),
		Color = PALETTE.CreamWall,
		Parent = model,
	})
	local fasciaFace = makePart({
		Name = "FasciaFace",
		Size = Vector3.new(15.8, 2.25, 0.14),
		CFrame = origin * CFrame.new(0, 11.4, -4.72),
		Color = accentColor,
		CanCollide = false,
		Parent = model,
	})
	addSurfaceSign(fasciaFace, Enum.NormalId.Front, accentColor, title, subtitle, nil, nil, 900, 180)
	-- Tiang kanopi
	for _, xP in { -8.6, 8.6 } do
		makePart({
			Name = "CanopyPillar",
			Size = Vector3.new(0.55, 7.6, 0.55),
			CFrame = origin * CFrame.new(xP, 4.4, -6.2),
			Color = PALETTE.CreamWall,
			Material = Enum.Material.Concrete,
			Parent = model,
		})
	end

	-- Motor parkir di depan minimarket/pos tukar
	buildParkedMotorbike(model, origin * CFrame.new(6.8, 0.6, -5.4) * CFrame.Angles(0, math.rad(25), 0), accentColor)

	makeAnchor("PromptPart", origin * CFrame.new(0, 3.2, -5.2), Vector3.new(5, 4, 3), model)
	makeAnchor("NPCAnchor", origin * CFrame.new(0, 3.0, -3.6), Vector3.new(2, 5, 2), model)

	model.Parent = parent
end

local function buildEnvironmentAndExchangePoints()
	if Workspace:FindFirstChild("Map") then
		return
	end

	-- Ubah Baseplate bawaan menjadi hamparan rumput tropis hangat
	local oldBaseplate = Workspace:FindFirstChild("Baseplate")
	if oldBaseplate and oldBaseplate:IsA("BasePart") then
		oldBaseplate.Color = PALETTE.GrassWarm
		oldBaseplate.Material = Enum.Material.Grass
		local tex = oldBaseplate:FindFirstChildOfClass("Texture")
		if tex then
			tex:Destroy()
		end
	end

	local oldSpawn = Workspace:FindFirstChild("SpawnLocation")
	if oldSpawn and oldSpawn:IsA("SpawnLocation") then
		oldSpawn.Transparency = 1
		oldSpawn.CanCollide = false
		oldSpawn.CFrame = CFrame.new(0, 0.5, 14)
		local dec = oldSpawn:FindFirstChildOfClass("Decal")
		if dec then
			dec:Destroy()
		end
	end

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "Map"

	local envFolder = Instance.new("Folder")
	envFolder.Name = "Environment"
	envFolder.Parent = mapFolder

	-- Jalan aspal kampung 2 lajur (Z = -9..9)
	local roadWidth = PLOT_COUNT * PLOT_SPACING + 160
	makePart({
		Name = "JalanAspal",
		Size = Vector3.new(roadWidth, 0.3, 18),
		CFrame = CFrame.new(0, 0.15, 0),
		Color = PALETTE.Asphalt,
		Material = Enum.Material.Asphalt,
		Parent = envFolder,
	})

	-- Marka jalan tengah putus-putus & garis tepi kuning halus
	for x = -math.floor(roadWidth * 0.46), math.floor(roadWidth * 0.46), 14 do
		makePart({
			Name = "MarkaJalan",
			Size = Vector3.new(6.5, 0.05, 0.45),
			CFrame = CFrame.new(x, 0.32, 0),
			Color = Color3.fromRGB(244, 240, 228),
			CanCollide = false,
			CastShadow = false,
			Parent = envFolder,
		})
	end

	-- Trotoar selatan & utara dengan kanstin belang hitam-putih khas Indonesia!
	for _, side in { { z = 12.75, curbZ = 9.2 }, { z = -12.75, curbZ = -9.2 } } do
		makePart({
			Name = "Trotoar",
			Size = Vector3.new(roadWidth, 0.45, 7.2),
			CFrame = CFrame.new(0, 0.225, side.z),
			Color = PALETTE.Sidewalk,
			Material = Enum.Material.Concrete,
			Parent = envFolder,
		})
		for x = -150, 150, 8 do
			local isBlack = (math.floor(x / 8) % 2) == 0
			makePart({
				Name = "Kanstin",
				Size = Vector3.new(7.9, 0.52, 0.55),
				CFrame = CFrame.new(x, 0.26, side.curbZ),
				Color = if isBlack then Color3.fromRGB(48, 50, 56) else Color3.fromRGB(242, 240, 232),
				CanCollide = false,
				Parent = envFolder,
			})
		end
	end

	-- Pohon rindang & tiang listrik + kabel udara sepanjang jalan
	local poleTops: { Vector3 } = {}
	for i = 0, PLOT_COUNT do
		local sepX = PLOT_START_X - PLOT_SPACING * 0.5 + i * PLOT_SPACING
		buildTropicalTree(envFolder, Vector3.new(sepX, 0.25, 15.2), if i % 2 == 0 then 1.05 else 0.88)
		if i % 2 == 0 then
			local topPos = buildUtilityPole(envFolder, Vector3.new(sepX + 2.5, 0.25, 9.7))
			table.insert(poleTops, topPos)
		end
	end
	buildOverheadWires(envFolder, poleTops)

	-- Barisan pohon & latar kampung di sisi utara (agar horizon tidak kosong melompong!)
	for x = -150, 150, 30 do
		buildTropicalTree(envFolder, Vector3.new(x, 0.25, -42), 1.25)
		buildTropicalTree(envFolder, Vector3.new(x + 14, 0.25, 58), 1.2)
	end

	-- Pos Ronda Kampung & Warung/Rumah Tetangga di sisi utara & ujung jalan!
	buildPosRonda(envFolder, Vector3.new(-90, 0.25, -23))
	buildKampungHouse(
		envFolder,
		"WarungSembakoTetangga",
		Vector3.new(-132, 0.25, -24),
		1,
		Color3.fromRGB(244, 236, 214),
		PALETTE.Terracotta,
		"WARUNG BU TINI",
		"Sembako • Kopi Panas • Gorengan"
	)
	buildKampungHouse(
		envFolder,
		"RumahKampungUtara1",
		Vector3.new(-16, 0.25, -40),
		1,
		Color3.fromRGB(224, 238, 224),
		PALETTE.Terracotta,
		nil,
		nil
	)
	buildKampungHouse(
		envFolder,
		"RumahKampungUtara2",
		Vector3.new(28, 0.25, -42),
		1,
		Color3.fromRGB(246, 234, 214),
		Color3.fromRGB(142, 92, 56),
		nil,
		nil
	)
	buildKampungHouse(
		envFolder,
		"WarungBaksoTetangga",
		Vector3.new(134, 0.25, -24),
		1,
		Color3.fromRGB(248, 240, 224),
		Color3.fromRGB(178, 62, 48),
		"WARUNG BAKSO MAS JOKO",
		"Bakso Urat • Mie Ayam • Es Teh"
	)
	buildKampungHouse(
		envFolder,
		"RumahKampungUjungKiri",
		Vector3.new(-136, 0.25, 30),
		-1,
		Color3.fromRGB(232, 238, 242),
		PALETTE.Terracotta,
		nil,
		nil
	)
	buildKampungHouse(
		envFolder,
		"RumahKampungUjungKanan",
		Vector3.new(136, 0.25, 30),
		-1,
		Color3.fromRGB(244, 232, 216),
		PALETTE.LoketGreenDark,
		nil,
		nil
	)

	-- Bukit hijau landai jauh di sekeliling kampung (termasuk ujung kiri & kanan jalan!)
	local hills = {
		{ pos = Vector3.new(-140, -6, -98), sz = Vector3.new(130, 32, 70), col = Color3.fromRGB(88, 134, 72) },
		{ pos = Vector3.new(-20, -8, -108), sz = Vector3.new(160, 38, 76), col = Color3.fromRGB(78, 124, 68) },
		{ pos = Vector3.new(115, -6, -96), sz = Vector3.new(140, 34, 72), col = Color3.fromRGB(92, 138, 76) },
		{ pos = Vector3.new(-90, -8, 118), sz = Vector3.new(150, 34, 72), col = Color3.fromRGB(86, 130, 72) },
		{ pos = Vector3.new(80, -8, 118), sz = Vector3.new(150, 36, 74), col = Color3.fromRGB(80, 124, 68) },
		{ pos = Vector3.new(-215, -6, 0), sz = Vector3.new(86, 36, 150), col = Color3.fromRGB(84, 130, 70) },
		{ pos = Vector3.new(215, -6, 0), sz = Vector3.new(86, 36, 150), col = Color3.fromRGB(86, 132, 72) },
	}
	for i, h in ipairs(hills) do
		makePart({
			Name = "Perbukitan_" .. tostring(i),
			Size = h.sz,
			CFrame = CFrame.new(h.pos),
			Color = h.col,
			Material = Enum.Material.Grass,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			CastShadow = false,
			Parent = envFolder,
		})
	end

	-- Gapura Kampung di ujung barat & timur jalan + pohon pengapit horizon
	buildGapuraKampung(envFolder, -150)
	buildGapuraKampung(envFolder, 150)
	for _, endX in { -164, 164 } do
		for _, zTree in { -22, -13, 14, 24 } do
			buildTropicalTree(envFolder, Vector3.new(endX, 0.25, zTree), 1.18)
		end
	end

	-- Pagar rendah kampung di belakang batas jalan utara agar rapi
	makePart({
		Name = "PagarBelakangUtara",
		Size = Vector3.new(roadWidth - 20, 2.2, 0.5),
		CFrame = CFrame.new(0, 1.3, -52),
		Color = PALETTE.WarmPlaster,
		Material = Enum.Material.Brick,
		Parent = envFolder,
	})

	-- 4 Titik Tukar Uang di seberang jalan (kontrak Workspace.Map.ExchangePoints)
	local exchangeFolder = Instance.new("Folder")
	exchangeFolder.Name = "ExchangePoints"
	exchangeFolder.Parent = mapFolder

	buildExchangeStall(
		exchangeFolder,
		"tukang_parkir",
		"POS TUKANG PARKIR",
		"Tukar Receh 1k • 2k • 5k",
		Vector3.new(-4, 0.25, -21.5),
		1,
		Color3.fromRGB(242, 232, 212),
		Color3.fromRGB(214, 124, 34)
	)
	buildExchangeStall(
		exchangeFolder,
		"minimarket_lokal",
		"MINIMARKET WARGA",
		"Tukar Pecahan 5k • 10k • 20k",
		Vector3.new(-48, 0.25, -23),
		1,
		Color3.fromRGB(248, 245, 238),
		Color3.fromRGB(28, 114, 170)
	)
	buildExchangeStall(
		exchangeFolder,
		"spbu_umum",
		"SPBU UMUM NUSANTARA",
		"Tukar Pecahan Besar 5k - 50k",
		Vector3.new(44, 0.25, -23),
		1,
		Color3.fromRGB(246, 242, 236),
		PALETTE.BannerRed
	)
	buildExchangeStall(
		exchangeFolder,
		"pos_bank_lokal",
		"POS PENUKARAN KOPERASI",
		"Kapasitas Besar Semua Pecahan",
		Vector3.new(88, 0.25, -23),
		1,
		Color3.fromRGB(240, 245, 241),
		PALETTE.LoketGreen
	)

	mapFolder.Parent = Workspace
end

local function buildPlotModel(plotIndex: number): Model
	local plotX = PLOT_START_X + (plotIndex - 1) * PLOT_SPACING
	local origin = CFrame.new(plotX, 0.25, PLOT_ORIGIN_Z)

	local plot = Instance.new("Model")
	plot.Name = "Plot_" .. tostring(plotIndex)
	plot:SetAttribute("PlotIndex", plotIndex)
	plot:SetAttribute("OwnerUserId", 0)

	-- Lantai paving halaman kavling (snapped 0.25 studs)
	local baseFloor = makePart({
		Name = "PlotGround",
		Size = Vector3.new(31, 0.3, 30),
		CFrame = origin * CFrame.new(0, 0.15, 8.5),
		Color = Color3.fromRGB(206, 198, 184),
		Material = Enum.Material.Cobblestone,
		Parent = plot,
	})
	plot.PrimaryPart = baseFloor

	-- Pagar batu bata rendah pembatas kavling + pilar sudut
	for _, xSide in { -15.25, 15.25 } do
		makePart({
			Name = "FenceWall",
			Size = Vector3.new(0.5, 1.75, 28),
			CFrame = origin * CFrame.new(xSide, 1.05, 8.5),
			Color = Color3.fromRGB(228, 220, 206),
			Material = Enum.Material.Brick,
			Parent = plot,
		})
		makePart({
			Name = "FenceCap",
			Size = Vector3.new(0.75, 0.25, 28.2),
			CFrame = origin * CFrame.new(xSide, 2.0, 8.5),
			Color = PALETTE.Terracotta,
			Material = Enum.Material.Concrete,
			CanCollide = false,
			Parent = plot,
		})
		makePart({
			Name = "FencePostFront",
			Size = Vector3.new(1.0, 2.5, 1.0),
			CFrame = origin * CFrame.new(xSide, 1.4, -5.25),
			Color = PALETTE.CreamWall,
			Material = Enum.Material.Concrete,
			Parent = plot,
		})
	end

	-- Anchor wajib plot (docs/03_MAP_AND_STUDIO_CONTRACT.md)
	-- Pemain spawn di belakang Counter_1 (Z = 10.2) dengan dinding belakang jauh di Z = 18.0 agar kamera 3rd-person lega!
	makeAnchor("OwnerSpawn", origin * CFrame.new(0, 3.2, 10.2), Vector3.new(3, 1, 3), plot)
	makeAnchor("SpawnPoint", origin * CFrame.new(-12.5, 0.3, -9.2), Vector3.new(2, 1, 2), plot)
	makeAnchor("ExitPoint", origin * CFrame.new(12.5, 0.3, -9.2), Vector3.new(2, 1, 2), plot)
	makeAnchor("RouterAnchor", origin * CFrame.new(-8.6, 6.2, 16.5), Vector3.new(1.6, 1.2, 1.0), plot)
	-- SignSlot di atas kanopi depan, sedikit di depan atap (Z = -4.2) agar 100% terbuka dan mencolok
	makeAnchor("SignSlot", origin * CFrame.new(0, 11.1, -4.1), Vector3.new(14.5, 3.0, 0.8), plot)

	-- QueueNodes (01..12) tertata zigzag lega supaya billboard NPC tidak saling tumpuk!
	local queueNodes = Instance.new("Folder")
	queueNodes.Name = "QueueNodes"
	queueNodes.Parent = plot

	local queueOffsets = {
		Vector3.new(-3.2, 0.36, -0.6),
		Vector3.new(-6.4, 0.36, -1.8),
		Vector3.new(3.2, 0.36, -0.6),
		Vector3.new(6.4, 0.36, -1.8),
		Vector3.new(-4.8, 0.36, -3.6),
		Vector3.new(4.8, 0.36, -3.6),
		Vector3.new(0, 0.36, -3.6),
		Vector3.new(-8.8, 0.36, -3.8),
		Vector3.new(8.8, 0.36, -3.8),
		Vector3.new(-4.5, 0.36, -5.8),
		Vector3.new(0, 0.36, -5.8),
		Vector3.new(4.5, 0.36, -5.8),
	}

	local counterFrontWorld = (origin * CFrame.new(0, 0.36, 5.2)).Position
	for i = 1, 12 do
		local pos = (origin * CFrame.new(queueOffsets[i])).Position
		local cf = CFrame.lookAt(pos, Vector3.new(counterFrontWorld.X, pos.Y, counterFrontWorld.Z))
		local node = makePart({
			Name = string.format("QueueNode_%02d", i),
			Size = Vector3.new(2.0, 0.06, 2.0),
			CFrame = cf,
			Color = PALETTE.LoketGreen,
			Transparency = if i <= 6 then 0.78 else 1,
			CanCollide = false,
			CastShadow = false,
			Parent = queueNodes,
		})
		node:SetAttribute("NodeIndex", i)
	end

	-- SeatNodes (01..08) & ACSlots
	local seatNodes = Instance.new("Folder")
	seatNodes.Name = "SeatNodes"
	seatNodes.Parent = plot
	for i = 1, 8 do
		local row = if i <= 4 then 0 else 1
		local col = (i - 1) % 4
		local pos = (origin * CFrame.new(-7.5 + col * 2.4, 1.5, -1.5 + row * 3.0)).Position
		makeAnchor(string.format("SeatNode_%02d", i), CFrame.new(pos), Vector3.new(1.8, 1.8, 1.8), seatNodes)
	end

	local acSlots = Instance.new("Folder")
	acSlots.Name = "ACSlots"
	acSlots.Parent = plot
	makeAnchor("ACSlot_1", origin * CFrame.new(8.2, 7.6, 16.8), Vector3.new(3.5, 1.4, 1.2), acSlots)
	makeAnchor("ACSlot_2", origin * CFrame.new(-8.2, 7.6, 16.8), Vector3.new(3.5, 1.4, 1.2), acSlots)

	local visualMounts = Instance.new("Folder")
	visualMounts.Name = "VisualMounts"
	visualMounts.Parent = plot
	for _, mountName in { "Building", "Seating", "AC", "Sign" } do
		local f = Instance.new("Folder")
		f.Name = mountName
		f.Parent = visualMounts
	end

	-- Counters (Counter_1 aktif di M1, Counter_2 & Counter_3 disiapkan sesuai kontrak)
	local countersFolder = Instance.new("Folder")
	countersFolder.Name = "Counters"
	countersFolder.Parent = plot

	local counterXs = { 0, -6.6, 6.6 }
	for cIdx = 1, 3 do
		local cFolder = Instance.new("Folder")
		cFolder.Name = "Counter_" .. tostring(cIdx)
		cFolder:SetAttribute("CounterIndex", cIdx)
		cFolder.Parent = countersFolder

		local cx = counterXs[cIdx]
		local cOrigin = origin * CFrame.new(cx, 0.3, 6.8)

		local custSpotCf = CFrame.lookAt(
			(origin * CFrame.new(cx, 0.36, 3.2)).Position,
			(origin * CFrame.new(cx, 0.36, 9.6)).Position
		)
		makeAnchor("CustomerSpot", custSpotCf, Vector3.new(2.4, 0.2, 2.4), cFolder)
		makeAnchor("EmployeeSpot", origin * CFrame.new(cx, 0.36, 9.8), Vector3.new(2.4, 0.2, 2.4), cFolder)
		makeAnchor("InteractPart", cOrigin * CFrame.new(0, 3.8, 0), Vector3.new(5.5, 3.2, 3.2), cFolder)
		makeAnchor("PCAnchor", cOrigin * CFrame.new(-1.75, 3.35, 0.05), Vector3.new(2.2, 2.0, 1.8), cFolder)
		makeAnchor("PrinterAnchor", cOrigin * CFrame.new(1.85, 3.35, 0.1), Vector3.new(2.2, 1.2, 1.8), cFolder)
		makeAnchor("QRISAnchor", cOrigin * CFrame.new(0.05, 3.35, -0.75), Vector3.new(0.9, 1.2, 0.5), cFolder)
		makeAnchor("CashTrayAnchor", cOrigin * CFrame.new(0.1, 3.35, 0.7), Vector3.new(1.6, 0.5, 1.0), cFolder)
		makeAnchor("CollectPad", origin * CFrame.new(cx + 2.5, 0.45, 9.6), Vector3.new(2.5, 0.2, 2.5), cFolder)
	end

	return plot
end

local function buildPlots()
	if Workspace:FindFirstChild("Plots") then
		return
	end
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	for i = 1, PLOT_COUNT do
		buildPlotModel(i).Parent = plotsFolder
	end
	plotsFolder.Parent = Workspace
end

-- === PREFAB REPLICATEDSTORAGE.ASSETS (SILUET KAMPUNG + >=12 PROPERTI BERCERITA!) ===

local function createBuildingTier0(): Model
	local model = Instance.new("Model")
	model.Name = "plot_expand_0"

	local pivot = makePart({
		Name = "RootPivot",
		Size = Vector3.new(1, 0.2, 1),
		CFrame = CFrame.new(0, 0.1, 0),
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = pivot

	-- 1. Lantai keramik teras loket (ruang dalam lega hingga Z = 18.2 supaya kamera spawn bebas dari dinding!)
	makePart({
		Name = "TerasFloor",
		Size = Vector3.new(22, 0.35, 22),
		CFrame = CFrame.new(0, 0.35, 7.6),
		Color = PALETTE.CeramicTile,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	-- Lis lantai tepi hijau gelap
	makePart({
		Name = "FloorTrimFront",
		Size = Vector3.new(22.2, 0.38, 0.45),
		CFrame = CFrame.new(0, 0.35, -3.35),
		Color = PALETTE.LoketGreenDark,
		Material = Enum.Material.Concrete,
		Parent = model,
	})

	-- 2. Dinding belakang (Z = 18.2, tinggi penuh hingga atap miring Y = 12.0 -> nol celah langit!)
	makePart({
		Name = "BackWallUpper",
		Size = Vector3.new(21.6, 8.0, 0.8),
		CFrame = CFrame.new(0, 8.0, 18.2),
		Color = PALETTE.CreamWall,
		Material = Enum.Material.Concrete,
		Parent = model,
	})
	makePart({
		Name = "BackWallLower",
		Size = Vector3.new(21.6, 3.6, 0.88),
		CFrame = CFrame.new(0, 2.3, 18.2),
		Color = PALETTE.LoketGreen,
		Material = Enum.Material.Concrete,
		Parent = model,
	})
	makePart({
		Name = "BackWallTrim",
		Size = Vector3.new(21.8, 0.25, 0.96),
		CFrame = CFrame.new(0, 4.15, 18.2),
		Color = PALETTE.WoodWarm,
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = model,
	})

	-- Dinding samping kiri & kanan + filler miring mengikuti kemiringan atap (-6 deg): nol celah langit & nol tembus atap!
	makePart({
		Name = "LeftWall",
		Size = Vector3.new(0.8, 10.0, 12.2),
		CFrame = CFrame.new(-10.4, 5.5, 12.4),
		Color = PALETTE.CreamWall,
		Material = Enum.Material.Concrete,
		Parent = model,
	})
	makePart({
		Name = "LeftWallRoofFiller",
		Size = Vector3.new(0.8, 1.32, 12.2),
		CFrame = CFrame.new(-10.4, 10.50, 12.4) * CFrame.Angles(math.rad(-6), 0, 0),
		Color = PALETTE.CreamWall,
		Material = Enum.Material.Concrete,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "LeftWallLower",
		Size = Vector3.new(0.88, 3.6, 12.2),
		CFrame = CFrame.new(-10.4, 2.3, 12.4),
		Color = PALETTE.LoketGreen,
		Material = Enum.Material.Concrete,
		Parent = model,
	})
	-- Jendela kaca samping kiri + kusen kayu
	makePart({
		Name = "SideWindowFrame",
		Size = Vector3.new(0.96, 3.4, 4.6),
		CFrame = CFrame.new(-10.4, 6.2, 10.6),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "SideWindowGlass",
		Size = Vector3.new(1.02, 2.9, 4.0),
		CFrame = CFrame.new(-10.4, 6.2, 10.6),
		Color = PALETTE.GlassTint,
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		CanCollide = false,
		Parent = model,
	})

	-- Sisi kanan: dinding rapat ke atap + filler miring + Pintu Kayu Loket!
	makePart({
		Name = "RightWallBack",
		Size = Vector3.new(0.8, 10.0, 7.2),
		CFrame = CFrame.new(10.4, 5.5, 14.9),
		Color = PALETTE.CreamWall,
		Material = Enum.Material.Concrete,
		Parent = model,
	})
	makePart({
		Name = "RightWallAboveDoor",
		Size = Vector3.new(0.8, 3.0, 4.2),
		CFrame = CFrame.new(10.4, 9.0, 9.3),
		Color = PALETTE.CreamWall,
		Material = Enum.Material.Concrete,
		Parent = model,
	})
	makePart({
		Name = "RightWallRoofFiller",
		Size = Vector3.new(0.8, 1.32, 11.4),
		CFrame = CFrame.new(10.4, 10.54, 12.8) * CFrame.Angles(math.rad(-6), 0, 0),
		Color = PALETTE.CreamWall,
		Material = Enum.Material.Concrete,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "RightWallLower",
		Size = Vector3.new(0.88, 3.6, 7.2),
		CFrame = CFrame.new(10.4, 2.3, 14.9),
		Color = PALETTE.LoketGreen,
		Material = Enum.Material.Concrete,
		Parent = model,
	})
	-- Pintu kayu di sisi kanan depan
	makePart({
		Name = "DoorFrame",
		Size = Vector3.new(0.88, 7.2, 4.0),
		CFrame = CFrame.new(10.4, 4.1, 9.3),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		Parent = model,
	})
	makePart({
		Name = "DoorWood",
		Size = Vector3.new(0.5, 6.7, 3.4),
		CFrame = CFrame.new(10.4, 3.85, 9.3),
		Color = PALETTE.WoodWarm,
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "DoorHandle",
		Size = Vector3.new(0.75, 0.25, 0.45),
		CFrame = CFrame.new(10.4, 3.7, 8.0),
		Color = PALETTE.BannerYellow,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = model,
	})

	-- Pilar teras depan dengan alas batu bata & trim kayu
	for _, xPillar in { -10.2, 10.2 } do
		makePart({
			Name = "FrontPillarBase",
			Size = Vector3.new(1.35, 2.4, 1.35),
			CFrame = CFrame.new(xPillar, 1.7, -2.5),
			Color = PALETTE.Terracotta,
			Material = Enum.Material.Brick,
			Parent = model,
		})
		makePart({
			Name = "FrontPillarShaft",
			Size = Vector3.new(0.95, 7.2, 0.95),
			CFrame = CFrame.new(xPillar, 6.4, -2.5),
			Color = PALETTE.CreamWall,
			Material = Enum.Material.Concrete,
			Parent = model,
		})
	end

	-- 3. Atap Pelana / Spandek Berlapis dengan Kaso Kayu + Kanopi Terpal Bergaris Depan!
	makePart({
		Name = "RoofMainSlope",
		Size = Vector3.new(23.8, 0.55, 23.6),
		CFrame = CFrame.new(0, 10.65, 7.6) * CFrame.Angles(math.rad(-6), 0, 0),
		Color = PALETTE.LoketGreenDark,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	-- Rusuk spandek untuk tekstur siluet atap nyata
	for xRib = -11, 11, 2.2 do
		makePart({
			Name = "RoofRib",
			Size = Vector3.new(0.28, 0.2, 23.8),
			CFrame = CFrame.new(xRib, 10.98, 7.6) * CFrame.Angles(math.rad(-6), 0, 0),
			Color = PALETTE.LoketGreen,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = model,
		})
	end
	-- Lisplang kayu & aksen kuning depan atap
	makePart({
		Name = "RoofFasciaWood",
		Size = Vector3.new(24.0, 0.85, 0.45),
		CFrame = CFrame.new(0, 9.55, -4.05),
		Color = PALETTE.WoodDark,
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = model,
	})
	-- Kanopi terpal bergaris hijau-krem menaungi pelanggan yang antre!
	for i = 0, 9 do
		local xSeg = -9.9 + i * 2.2
		local isGreen = (i % 2) == 0
		makePart({
			Name = "AwningStripe_" .. tostring(i),
			Size = Vector3.new(2.2, 0.22, 4.4),
			CFrame = CFrame.new(xSeg, 8.95, -5.7) * CFrame.Angles(math.rad(-18), 0, 0),
			Color = if isGreen then PALETTE.LoketGreen else PALETTE.CreamWall,
			Material = Enum.Material.Fabric,
			CanCollide = false,
			Parent = model,
		})
	end

	-- Lampu teras hangat lembut (Brightness 0.35 sesuai trap roblox-building agar tidak overexposed)
	local lampFixture = makePart({
		Name = "LampuTeras",
		Size = Vector3.new(1.1, 0.35, 1.1),
		CFrame = CFrame.new(0, 9.6, 5.8),
		Color = Color3.fromRGB(255, 240, 198),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = model,
	})
	local ptLight = Instance.new("PointLight")
	ptLight.Color = Color3.fromRGB(255, 238, 196)
	ptLight.Brightness = 0.45
	ptLight.Range = 22
	ptLight.Shadows = false
	ptLight.Parent = lampFixture

	-- 4. Meja Loket Utama (Kayu + panel depan + partisi kaca loket samping)
	makePart({
		Name = "CounterBody",
		Size = Vector3.new(8.2, 3.1, 2.5),
		CFrame = CFrame.new(0, 2.0, 6.8),
		Color = PALETTE.WoodWarm,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	local frontPanel = makePart({
		Name = "CounterFrontAccent",
		Size = Vector3.new(7.6, 2.35, 0.16),
		CFrame = CFrame.new(0, 1.98, 5.47),
		Color = PALETTE.LoketGreen,
		CanCollide = false,
		Parent = model,
	})
	addSurfaceSign(
		frontPanel,
		Enum.NormalId.Front,
		PALETTE.LoketGreen,
		"LOKET 1 — BAYAR DI SINI",
		"TOKEN LISTRIK • PULSA • TAGIHAN PLN",
		nil,
		nil,
		720,
		220
	)
	makePart({
		Name = "CounterTop",
		Size = Vector3.new(8.6, 0.25, 2.95),
		CFrame = CFrame.new(0, 3.65, 6.8),
		Color = Color3.fromRGB(248, 244, 234),
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	-- Partisi kaca etalase loket di sisi kiri & kanan meja (tengah terbuka untuk transaksi)
	for _, xGlass in { -3.55, 3.55 } do
		makePart({
			Name = "CounterGlassPost",
			Size = Vector3.new(0.18, 2.8, 0.18),
			CFrame = CFrame.new(xGlass, 5.15, 5.6),
			Color = PALETTE.MetalDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "CounterGlassPane",
			Size = Vector3.new(1.3, 2.5, 0.1),
			CFrame = CFrame.new(xGlass + (if xGlass < 0 then 0.65 else -0.65), 5.05, 5.6),
			Color = PALETTE.GlassTint,
			Material = Enum.Material.Glass,
			Transparency = 0.5,
			CanCollide = false,
			Parent = model,
		})
	end

	-- === 12+ PROPERTI KECIL BERCERITA PER LOKET (roblox-loket-art) ===
	-- Properti 1: Poster Layanan Resmi di dinding belakang
	local poster = makePart({
		Name = "PosterLayanan",
		Size = Vector3.new(7.2, 3.8, 0.14),
		CFrame = CFrame.new(0, 6.9, 17.7),
		Color = Color3.fromRGB(252, 249, 240),
		CanCollide = false,
		Parent = model,
	})
	addSurfaceSign(
		poster,
		Enum.NormalId.Front,
		Color3.fromRGB(250, 247, 238),
		"MELAYANI PEMBAYARAN RESMI",
		"PULSA • TOKEN LISTRIK • TAGIHAN PLN • PDAM • BPJS",
		PALETTE.LoketGreen,
		Color3.fromRGB(48, 54, 62),
		820,
		340
	)

	-- Properti 2: Kalender Dinding Indonesia (merah-putih)
	local kalender = makePart({
		Name = "KalenderDinding",
		Size = Vector3.new(2.2, 3.0, 0.12),
		CFrame = CFrame.new(-5.8, 6.8, 17.7),
		Color = Color3.fromRGB(250, 248, 244),
		CanCollide = false,
		Parent = model,
	})
	addSurfaceSign(
		kalender,
		Enum.NormalId.Front,
		Color3.fromRGB(252, 250, 246),
		"DESEMBER 2026",
		"SEN SEL RAB KAM JUM SAB MIN",
		PALETTE.BannerRed,
		Color3.fromRGB(48, 52, 58),
		320,
		420
	)

	-- Properti 3: Jam Dinding Bulat (Cylinder sumbu X -> putar Y 90 deg!)
	makePart({
		Name = "JamRim",
		Size = Vector3.new(0.24, 1.95, 1.95),
		CFrame = CFrame.new(5.8, 7.6, 17.72) * CFrame.Angles(0, math.rad(90), 0),
		Color = PALETTE.WoodDark,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "JamFace",
		Size = Vector3.new(0.26, 1.65, 1.65),
		CFrame = CFrame.new(5.8, 7.6, 17.68) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(252, 250, 244),
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "JamHandH",
		Size = Vector3.new(0.08, 0.55, 0.06),
		CFrame = CFrame.new(5.8, 7.82, 17.52),
		Color = Color3.fromRGB(32, 36, 40),
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "JamHandM",
		Size = Vector3.new(0.62, 0.08, 0.06),
		CFrame = CFrame.new(6.05, 7.6, 17.52),
		Color = PALETTE.BannerRed,
		CanCollide = false,
		Parent = model,
	})

	-- Properti 4: Galon Air + Dispenser + tumpukan gelas
	makePart({
		Name = "DispenserBase",
		Size = Vector3.new(1.6, 2.9, 1.6),
		CFrame = CFrame.new(8.2, 1.95, 16.4),
		Color = Color3.fromRGB(242, 245, 248),
		Parent = model,
	})
	makePart({
		Name = "GalonAir",
		Size = Vector3.new(1.75, 1.35, 1.35),
		CFrame = CFrame.new(8.2, 4.25, 16.4) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 194, 232),
		Material = Enum.Material.Glass,
		Transparency = 0.28,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})

	-- Properti 5: Rak Kayu Kertas Continuous Form & Map di dinding belakang
	makePart({
		Name = "RakKertas",
		Size = Vector3.new(4.2, 0.25, 1.4),
		CFrame = CFrame.new(-7.6, 4.8, 17.1),
		Color = PALETTE.WoodWarm,
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "DusKertasStruk",
		Size = Vector3.new(1.7, 1.1, 1.2),
		CFrame = CFrame.new(-8.4, 5.45, 17.1),
		Color = Color3.fromRGB(194, 158, 112),
		Material = Enum.Material.Cardboard,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "MapFolderBiru",
		Size = Vector3.new(1.4, 0.45, 1.1),
		CFrame = CFrame.new(-6.6, 5.12, 17.1),
		Color = PALETTE.PlasticBlue,
		CanCollide = false,
		Parent = model,
	})

	-- Properti 6: Kipas Angin Berdiri berdetail (jaring pelindung + 3 bilah biru + hub tengah!)
	local fanPivot = CFrame.new(-8.4, 4.35, 14.5) * CFrame.Angles(0, math.rad(135), 0)
	makePart({
		Name = "KipasBase",
		Size = Vector3.new(0.25, 1.5, 1.5),
		CFrame = CFrame.new(-8.4, 0.65, 14.5) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(232, 236, 240),
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "KipasTiang",
		Size = Vector3.new(3.4, 0.2, 0.2),
		CFrame = CFrame.new(-8.4, 2.35, 14.5) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.MetalDark,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "KipasMotorBack",
		Size = Vector3.new(0.6, 0.72, 0.72),
		CFrame = fanPivot * CFrame.new(0, 0, 0.32) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(236, 240, 244),
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "KipasCageOuter",
		Size = Vector3.new(0.22, 1.95, 1.95),
		CFrame = fanPivot * CFrame.Angles(0, math.rad(90), 0),
		Color = PALETTE.MetalDark,
		Material = Enum.Material.Metal,
		Transparency = 0.55,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})
	for bladeIdx = 0, 2 do
		local ang = math.rad(bladeIdx * 120)
		makePart({
			Name = "KipasBlade_" .. tostring(bladeIdx),
			Size = Vector3.new(0.32, 0.78, 0.08),
			CFrame = fanPivot * CFrame.Angles(0, 0, ang) * CFrame.new(0, 0.42, -0.05),
			Color = PALETTE.PlasticBlue,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = model,
		})
	end
	makePart({
		Name = "KipasHub",
		Size = Vector3.new(0.18, 0.42, 0.42),
		CFrame = fanPivot * CFrame.new(0, 0, -0.08) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(246, 248, 250),
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})

	-- Properti 7: Kotak Router Wi-Fi di dinding belakang kiri
	makePart({
		Name = "RouterBox",
		Size = Vector3.new(1.2, 0.3, 0.75),
		CFrame = CFrame.new(-8.6, 6.2, 17.5),
		Color = Color3.fromRGB(48, 52, 58),
		CanCollide = false,
		Parent = model,
	})
	for _, xAnt in { -9.0, -8.2 } do
		makePart({
			Name = "RouterAnt",
			Size = Vector3.new(0.08, 0.75, 0.08),
			CFrame = CFrame.new(xAnt, 6.65, 17.6),
			Color = Color3.fromRGB(36, 40, 46),
			CanCollide = false,
			Parent = model,
		})
	end

	-- Properti 8: Kursi plastik merah & biru (bangku tunggu kecil + kursi kasir)
	buildPlasticStool(model, CFrame.new(-6.8, 0.52, 1.6), PALETTE.PlasticRed)
	buildPlasticStool(model, CFrame.new(6.8, 0.52, 1.6), PALETTE.PlasticBlue)
	buildPlasticStool(model, CFrame.new(2.8, 0.52, 11.2), PALETTE.PlasticRed)

	-- Properti 9: Keset kaki merah di depan meja loket
	makePart({
		Name = "KesetLoket",
		Size = Vector3.new(4.4, 0.1, 2.2),
		CFrame = CFrame.new(0, 0.58, 3.2),
		Color = Color3.fromRGB(168, 66, 52),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = model,
	})

	-- Properti 10: Tempat pulpen, kalkulator, & standee tarif mini di tengah meja
	makePart({
		Name = "Kalkulator",
		Size = Vector3.new(0.6, 0.12, 0.8),
		CFrame = CFrame.new(0.15, 3.84, 7.1) * CFrame.Angles(0, math.rad(12), 0),
		Color = Color3.fromRGB(52, 58, 66),
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "GelasPulpen",
		Size = Vector3.new(0.45, 0.32, 0.32),
		CFrame = CFrame.new(-0.45, 3.98, 6.45) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.BannerYellow,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})
	local miniStandee = makePart({
		Name = "StandeeInfo",
		Size = Vector3.new(0.9, 1.15, 0.12),
		CFrame = CFrame.new(0.1, 4.35, 5.95) * CFrame.Angles(math.rad(-10), 0, 0),
		Color = PALETTE.CreamWall,
		CanCollide = false,
		Parent = model,
	})
	addSurfaceSign(miniStandee, Enum.NormalId.Front, PALETTE.LoketGreen, "SIAPKAN", "IDPEL ANDA", nil, nil, 240, 300)

	-- Properti 11: Pot tanaman terakota berdaun rimbun di kiri & kanan teras
	for _, xSide in { -8.8, 8.8 } do
		makePart({
			Name = "PotTanaman",
			Size = Vector3.new(1.5, 1.6, 1.6),
			CFrame = CFrame.new(xSide, 1.3, -1.6) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.Terracotta,
			Material = Enum.Material.Concrete,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
		})
		for _, leafOff in {
			{ v = Vector3.new(0, 2.5, 0), s = Vector3.new(1.9, 1.7, 1.9), c = PALETTE.LeafMain },
			{ v = Vector3.new(-0.6, 2.9, 0.4), s = Vector3.new(1.3, 1.2, 1.3), c = PALETTE.LeafLight },
			{ v = Vector3.new(0.6, 2.8, -0.3), s = Vector3.new(1.3, 1.3, 1.3), c = PALETTE.LeafDeep },
		} do
			makePart({
				Name = "DaunPot",
				Size = leafOff.s,
				CFrame = CFrame.new(Vector3.new(xSide, 0, -1.6) + leafOff.v),
				Color = leafOff.c,
				Material = Enum.Material.Grass,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = model,
			})
		end
	end

	-- Properti 12: Motor bebek parkir di sisi samping halaman kavling!
	buildParkedMotorbike(
		model,
		CFrame.new(12.2, 0.35, 3.2) * CFrame.Angles(0, math.rad(-18), 0),
		Color3.fromRGB(32, 92, 146)
	)

	return model
end

-- Papan Nama 3D Berbingkai (tiang penyangga + bingkai + pelat depan & belakang terpisah -> 0 z-fighting, 100% terbaca!)
local function createSignPrefab(
	name: string,
	width: number,
	height: number,
	bgColor: Color3,
	frameColor: Color3,
	title: string,
	subtitle: string,
	titleColor: Color3?,
	subColor: Color3?,
	glow: boolean?
): Model
	local model = Instance.new("Model")
	model.Name = name

	local backing = makePart({
		Name = "BoardFrame",
		Size = Vector3.new(width + 0.5, height + 0.45, 0.35),
		CFrame = CFrame.identity,
		Color = frameColor,
		Material = if glow then Enum.Material.Neon else Enum.Material.Wood,
		CanCollide = false,
		Parent = model,
	})
	model.PrimaryPart = backing

	-- Kaki penyangga papan nama ke atap
	for _, xLeg in { -width * 0.35, width * 0.35 } do
		makePart({
			Name = "SignPost",
			Size = Vector3.new(0.32, 1.6, 0.32),
			CFrame = CFrame.new(xLeg, -height * 0.5 - 0.6, 0),
			Color = PALETTE.MetalDark,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = model,
		})
	end

	-- Pelat depan (-Z) terpisah 0.24 stud agar SurfaceGui 100% bersih tanpa z-fighting
	local frontFace = makePart({
		Name = "FrontPlate",
		Size = Vector3.new(width, height, 0.12),
		CFrame = CFrame.new(0, 0, -0.24),
		Color = bgColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = model,
	})
	addSurfaceSign(frontFace, Enum.NormalId.Front, bgColor, title, subtitle, titleColor, subColor, 960, 220)

	-- Pelat belakang (+Z) terpisah agar terbaca dari dalam loket
	local backFace = makePart({
		Name = "BackPlate",
		Size = Vector3.new(width, height, 0.12),
		CFrame = CFrame.new(0, 0, 0.24),
		Color = bgColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = model,
	})
	addSurfaceSign(backFace, Enum.NormalId.Back, bgColor, title, subtitle, titleColor, subColor, 960, 220)

	return model
end

local function createComputerPrefab(name: string, level: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local pivot = makePart({
		Name = "BasePivot",
		Size = Vector3.new(2.0, 0.14, 1.6),
		CFrame = CFrame.new(0, 0.07, 0),
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = pivot

	if level == 1 then
		makePart({
			Name = "CRTBody",
			Size = Vector3.new(1.55, 1.35, 1.25),
			CFrame = CFrame.new(0, 0.92, -0.15),
			Color = Color3.fromRGB(228, 222, 206),
			CanCollide = false,
			Parent = model,
		})
		local screen = makePart({
			Name = "Screen",
			Size = Vector3.new(1.28, 0.98, 0.08),
			CFrame = CFrame.new(0, 0.96, 0.5),
			Color = Color3.fromRGB(24, 78, 96),
			CanCollide = false,
			Parent = model,
		})
		addSurfaceSign(
			screen,
			Enum.NormalId.Back,
			Color3.fromRGB(24, 78, 96),
			"KASIR PPOB v1",
			"SIAP INPUT IDPEL",
			Color3.fromRGB(210, 255, 226),
			Color3.fromRGB(255, 228, 146),
			400,
			300
		)
		makePart({
			Name = "Stand",
			Size = Vector3.new(0.95, 0.25, 0.85),
			CFrame = CFrame.new(0, 0.16, -0.1),
			Color = Color3.fromRGB(205, 198, 184),
			CanCollide = false,
			Parent = model,
		})
	else
		local width = if level >= 4 then 2.35 elseif level >= 3 then 1.95 else 1.65
		local bezelColor = if level >= 3 then Color3.fromRGB(34, 38, 46) else Color3.fromRGB(72, 78, 86)
		makePart({
			Name = "MonitorStand",
			Size = Vector3.new(0.75, 0.14, 0.65),
			CFrame = CFrame.new(0, 0.09, -0.15),
			Color = bezelColor,
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "MonitorNeck",
			Size = Vector3.new(0.24, 0.55, 0.2),
			CFrame = CFrame.new(0, 0.4, -0.2),
			Color = bezelColor,
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "LCDFrame",
			Size = Vector3.new(width, 1.15, 0.16),
			CFrame = CFrame.new(0, 1.05, -0.12),
			Color = bezelColor,
			CanCollide = false,
			Parent = model,
		})
		local screen = makePart({
			Name = "Screen",
			Size = Vector3.new(width - 0.18, 0.96, 0.06),
			CFrame = CFrame.new(0, 1.05, 0.0),
			Color = PALETTE.LoketGreen,
			CanCollide = false,
			Parent = model,
		})
		addSurfaceSign(
			screen,
			Enum.NormalId.Back,
			Color3.fromRGB(20, 110, 84),
			"PPOB PRO Lv." .. tostring(level),
			"CEPAT & STABIL",
			Color3.fromRGB(255, 255, 255),
			Color3.fromRGB(255, 224, 130),
			480,
			280
		)
	end

	-- Keyboard + mouse + mousepad
	makePart({
		Name = "Keyboard",
		Size = Vector3.new(1.4, 0.1, 0.5),
		CFrame = CFrame.new(-0.1, 0.08, 0.62),
		Color = if level == 1 then Color3.fromRGB(214, 208, 194) else Color3.fromRGB(48, 52, 58),
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "Mouse",
		Size = Vector3.new(0.26, 0.12, 0.38),
		CFrame = CFrame.new(0.86, 0.08, 0.62),
		Color = if level == 1 then Color3.fromRGB(214, 208, 194) else Color3.fromRGB(42, 46, 52),
		CanCollide = false,
		Parent = model,
	})

	return model
end

local function createPrinterPrefab(name: string, level: number): Model
	-- Printer Dot Matrix 9-Pin klasik tanpa merek perusahaan asli
	local model = Instance.new("Model")
	model.Name = name

	local pivot = makePart({
		Name = "BasePivot",
		Size = Vector3.new(1.85, 0.08, 1.35),
		CFrame = CFrame.new(0, 0.04, 0),
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = pivot

	local bodyColor = if level == 1 then Color3.fromRGB(224, 218, 202) else Color3.fromRGB(64, 70, 78)
	local body = makePart({
		Name = "PrinterBody",
		Size = Vector3.new(1.85, 0.72, 1.35),
		CFrame = CFrame.new(0, 0.4, 0),
		Color = bodyColor,
		CanCollide = false,
		Parent = model,
	})
	-- Knop putar kertas samping khas printer dot matrix
	makePart({
		Name = "PlatenKnob",
		Size = Vector3.new(0.22, 0.36, 0.36),
		CFrame = CFrame.new(1.04, 0.48, 0.0),
		Color = PALETTE.MetalDark,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "TranslucentCover",
		Size = Vector3.new(1.65, 0.28, 0.78),
		CFrame = CFrame.new(0, 0.84, 0.08),
		Color = Color3.fromRGB(115, 128, 142),
		Material = Enum.Material.Glass,
		Transparency = 0.42,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "PaperStack",
		Size = Vector3.new(1.38, 0.48, 0.75),
		CFrame = CFrame.new(0, 0.24, -1.08),
		Color = Color3.fromRGB(248, 248, 244),
		CanCollide = false,
		Parent = model,
	})

	local badge = makePart({
		Name = "GenericLabel",
		Size = Vector3.new(1.15, 0.24, 0.06),
		CFrame = CFrame.new(-0.22, 0.44, 0.71),
		Color = Color3.fromRGB(40, 46, 54),
		CanCollide = false,
		Parent = model,
	})
	addSurfaceSign(badge, Enum.NormalId.Back, Color3.fromRGB(40, 46, 54), "DOT-9 CLASSIC", nil, nil, nil, 320, 80)

	makePart({
		Name = "StatusLED",
		Size = Vector3.new(0.14, 0.14, 0.08),
		CFrame = CFrame.new(0.66, 0.52, 0.7),
		Color = Color3.fromRGB(46, 204, 113),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = model,
	})

	local paperExit = Instance.new("Attachment")
	paperExit.Name = "PaperExit"
	paperExit.Position = Vector3.new(0, 0.56, 0.12)
	paperExit.Parent = body

	return model
end

local function createReceiptPaperPrefab(): Model
	local model = Instance.new("Model")
	model.Name = "receipt_paper"

	local sheet = makePart({
		Name = "Sheet",
		Size = Vector3.new(1.18, 0.04, 1.35),
		CFrame = CFrame.identity,
		Color = Color3.fromRGB(252, 252, 248),
		CanCollide = false,
		Parent = model,
	})
	addSurfaceSign(
		sheet,
		Enum.NormalId.Top,
		Color3.fromRGB(248, 252, 246),
		"STRUK PPOB",
		"LUNAS - TERIMA KASIH",
		Color3.fromRGB(30, 36, 44),
		PALETTE.LoketGreen,
		320,
		360
	)
	model.PrimaryPart = sheet
	return model
end

-- Rig NPC pelanggan beragam khas warga Indonesia (hijab, peci, topi, dasi, kerudung!)
local function createCustomerRigPrefab(opts: {
	rigName: string,
	shirtColor: Color3,
	accentColor: Color3?,
	pantsColor: Color3,
	skinColor: Color3,
	headStyle: "hijab" | "peci" | "cap" | "hair" | "kerudung",
	headColor: Color3,
	faceText: string,
	scale: number,
}): Model
	local model = Instance.new("Model")
	model.Name = opts.rigName
	local s = opts.scale

	local root = makePart({
		Name = "RootPart",
		Size = Vector3.new(1.6 * s, 0.2, 1.2 * s),
		CFrame = CFrame.new(0, 0.1, 0),
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = root

	local legH = 2.0 * s
	local torsoH = 2.0 * s
	local headS = 1.2 * s

	makePart({
		Name = "LeftLeg",
		Size = Vector3.new(0.72 * s, legH, 0.78 * s),
		CFrame = CFrame.new(-0.42 * s, legH * 0.5, 0),
		Color = opts.pantsColor,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "RightLeg",
		Size = Vector3.new(0.72 * s, legH, 0.78 * s),
		CFrame = CFrame.new(0.42 * s, legH * 0.5, 0),
		Color = opts.pantsColor,
		CanCollide = false,
		Parent = model,
	})

	local torsoY = legH + torsoH * 0.5
	makePart({
		Name = "Torso",
		Size = Vector3.new(1.75 * s, torsoH, 0.92 * s),
		CFrame = CFrame.new(0, torsoY, 0),
		Color = opts.shirtColor,
		CanCollide = false,
		Parent = model,
	})
	if opts.accentColor then
		-- Aksen batik / dasi / kancing baju
		makePart({
			Name = "ShirtAccent",
			Size = Vector3.new(0.32 * s, torsoH * 0.78, 0.96 * s),
			CFrame = CFrame.new(0, torsoY, 0),
			Color = opts.accentColor,
			CanCollide = false,
			Parent = model,
		})
	end

	makePart({
		Name = "LeftArm",
		Size = Vector3.new(0.56 * s, 1.85 * s, 0.62 * s),
		CFrame = CFrame.new(-1.18 * s, torsoY - 0.06 * s, 0),
		Color = opts.shirtColor,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "RightArm",
		Size = Vector3.new(0.56 * s, 1.85 * s, 0.62 * s),
		CFrame = CFrame.new(1.18 * s, torsoY - 0.06 * s, 0),
		Color = opts.shirtColor,
		CanCollide = false,
		Parent = model,
	})

	local headY = legH + torsoH + headS * 0.52
	local head = makePart({
		Name = "Head",
		Size = Vector3.new(headS, headS, headS),
		CFrame = CFrame.new(0, headY, 0),
		Color = opts.skinColor,
		CanCollide = false,
		Parent = model,
	})

	local faceGui = Instance.new("SurfaceGui")
	faceGui.Name = "FaceGui"
	faceGui.Face = Enum.NormalId.Front
	faceGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	faceGui.CanvasSize = Vector2.new(128, 128)
	faceGui.Parent = head

	local faceLabel = Instance.new("TextLabel")
	faceLabel.Size = UDim2.fromScale(1, 1)
	faceLabel.BackgroundTransparency = 1
	faceLabel.Text = opts.faceText
	faceLabel.TextColor3 = Color3.fromRGB(36, 32, 30)
	faceLabel.Font = Enum.Font.GothamBold
	faceLabel.TextScaled = true
	faceLabel.Parent = faceGui

	-- Variasi penutup kepala autentik Indonesia
	if opts.headStyle == "hijab" or opts.headStyle == "kerudung" then
		makePart({
			Name = "HijabTop",
			Size = Vector3.new(headS * 1.15, headS * 0.42, headS * 1.15),
			CFrame = CFrame.new(0, headY + headS * 0.36, 0.04 * s),
			Color = opts.headColor,
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "HijabBack",
			Size = Vector3.new(headS * 1.15, headS * 1.05, headS * 0.35),
			CFrame = CFrame.new(0, headY - 0.02 * s, headS * 0.44),
			Color = opts.headColor,
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "HijabDrape",
			Size = Vector3.new(1.55 * s, 0.52 * s, 0.98 * s),
			CFrame = CFrame.new(0, legH + torsoH - 0.22 * s, 0),
			Color = opts.headColor,
			CanCollide = false,
			Parent = model,
		})
	elseif opts.headStyle == "peci" then
		makePart({
			Name = "Peci",
			Size = Vector3.new(headS * 0.96, headS * 0.56, headS * 1.12),
			CFrame = CFrame.new(0, headY + headS * 0.52, 0),
			Color = opts.headColor,
			Material = Enum.Material.Fabric,
			CanCollide = false,
			Parent = model,
		})
	elseif opts.headStyle == "cap" then
		makePart({
			Name = "CapCrown",
			Size = Vector3.new(headS * 1.08, headS * 0.42, headS * 1.08),
			CFrame = CFrame.new(0, headY + headS * 0.42, 0),
			Color = opts.headColor,
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "CapBrim",
			Size = Vector3.new(headS * 1.05, 0.14 * s, headS * 0.55),
			CFrame = CFrame.new(0, headY + headS * 0.26, -headS * 0.65),
			Color = opts.headColor,
			CanCollide = false,
			Parent = model,
		})
	else
		makePart({
			Name = "Hair",
			Size = Vector3.new(headS * 1.08, headS * 0.38, headS * 1.08),
			CFrame = CFrame.new(0, headY + headS * 0.42, 0.04 * s),
			Color = opts.headColor,
			CanCollide = false,
			Parent = model,
		})
	end

	return model
end

local function buildAssets()
	if ReplicatedStorage:FindFirstChild("Assets") then
		return
	end

	local assets = Instance.new("Folder")
	assets.Name = "Assets"

	local buildings = Instance.new("Folder")
	buildings.Name = "Buildings"
	buildings.Parent = assets
	createBuildingTier0().Parent = buildings

	local signs = Instance.new("Folder")
	signs.Name = "Signs"
	signs.Parent = assets
	createSignPrefab(
		"sign_vacant",
		10.5,
		2.2,
		Color3.fromRGB(236, 228, 212),
		PALETTE.WoodWarm,
		"KAVLING LOKET TERSEDIA",
		"Siap Buka Usaha PPOB",
		Color3.fromRGB(68, 56, 44),
		Color3.fromRGB(112, 92, 72),
		false
	).Parent = signs
	createSignPrefab(
		"sign_0",
		9.2,
		2.1,
		Color3.fromRGB(204, 168, 118),
		PALETTE.WoodDark,
		"LOKET PPOB WARGA",
		"Pulsa • Token Listrik",
		Color3.fromRGB(48, 34, 22),
		Color3.fromRGB(82, 58, 34),
		false
	).Parent = signs
	createSignPrefab(
		"sign_1",
		14.0,
		2.75,
		PALETTE.LoketGreen,
		PALETTE.BannerYellow,
		"LOKET BERKAH BERSAMA",
		"TOKEN LISTRIK • PULSA • TAGIHAN PLN • AMAN & CEPAT",
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(255, 232, 134),
		false
	).Parent = signs
	createSignPrefab(
		"sign_2",
		14.8,
		2.95,
		PALETTE.LoketGreenDark,
		PALETTE.BannerYellow,
		"LOKET BERKAH BERSAMA",
		"PUSAT PEMBAYARAN PPOB • RESMI & TERPERCAYA",
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(255, 234, 144),
		false
	).Parent = signs
	createSignPrefab(
		"sign_3",
		15.4,
		3.1,
		Color3.fromRGB(18, 118, 86),
		Color3.fromRGB(246, 204, 72),
		"★ LOKET BERKAH BERSAMA ★",
		"LAYANAN KILAT • TOKEN • PLN • PDAM • BPJS",
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(255, 238, 168),
		true
	).Parent = signs
	createSignPrefab(
		"sign_4",
		16.0,
		3.25,
		Color3.fromRGB(18, 44, 60),
		Color3.fromRGB(246, 204, 72),
		"★ JURAGAN LOKET PPOB ★",
		"DIGITAL PAYMENT CENTER • CEPAT • LENGKAP",
		Color3.fromRGB(255, 230, 128),
		Color3.fromRGB(168, 246, 214),
		true
	).Parent = signs

	local computers = Instance.new("Folder")
	computers.Name = "Computers"
	computers.Parent = assets
	for lv = 1, 5 do
		createComputerPrefab("pc_" .. tostring(lv), lv).Parent = computers
	end

	local printers = Instance.new("Folder")
	printers.Name = "Printers"
	printers.Parent = assets
	for lv = 1, 5 do
		createPrinterPrefab("printer_" .. tostring(lv), lv).Parent = printers
	end

	local misc = Instance.new("Folder")
	misc.Name = "Misc"
	misc.Parent = assets
	createReceiptPaperPrefab().Parent = misc

	local customerRigs = Instance.new("Folder")
	customerRigs.Name = "CustomerRigs"
	customerRigs.Parent = assets

	local skinWarm = Color3.fromRGB(224, 182, 146)
	local skinLight = Color3.fromRGB(238, 204, 172)
	local skinTan = Color3.fromRGB(202, 156, 120)

	createCustomerRigPrefab({
		rigName = "ibu_token",
		shirtColor = Color3.fromRGB(196, 86, 102),
		accentColor = Color3.fromRGB(232, 142, 156),
		pantsColor = Color3.fromRGB(54, 62, 78),
		skinColor = skinWarm,
		headStyle = "hijab",
		headColor = Color3.fromRGB(224, 128, 146),
		faceText = "• ‿ •",
		scale = 0.96,
	}).Parent = customerRigs

	createCustomerRigPrefab({
		rigName = "bapak_tagihan",
		shirtColor = Color3.fromRGB(142, 92, 56),
		accentColor = Color3.fromRGB(212, 166, 98),
		pantsColor = Color3.fromRGB(48, 52, 60),
		skinColor = skinTan,
		headStyle = "peci",
		headColor = Color3.fromRGB(34, 34, 38),
		faceText = "• ◡ •",
		scale = 1.04,
	}).Parent = customerRigs

	createCustomerRigPrefab({
		rigName = "bocil_topup",
		shirtColor = Color3.fromRGB(44, 152, 182),
		accentColor = Color3.fromRGB(244, 210, 68),
		pantsColor = Color3.fromRGB(64, 82, 114),
		skinColor = skinWarm,
		headStyle = "cap",
		headColor = Color3.fromRGB(230, 168, 38),
		faceText = "◠ ‿ ◠",
		scale = 0.82,
	}).Parent = customerRigs

	createCustomerRigPrefab({
		rigName = "karyawan_qris",
		shirtColor = Color3.fromRGB(238, 242, 246),
		accentColor = Color3.fromRGB(36, 98, 152),
		pantsColor = Color3.fromRGB(40, 48, 64),
		skinColor = skinLight,
		headStyle = "hair",
		headColor = Color3.fromRGB(42, 38, 36),
		faceText = "• ‿ •",
		scale = 1.0,
	}).Parent = customerRigs

	createCustomerRigPrefab({
		rigName = "nenek_santai",
		shirtColor = Color3.fromRGB(142, 114, 166),
		accentColor = Color3.fromRGB(216, 198, 228),
		pantsColor = Color3.fromRGB(84, 66, 54),
		skinColor = skinLight,
		headStyle = "kerudung",
		headColor = Color3.fromRGB(224, 218, 226),
		faceText = "◡ ‿ ◡",
		scale = 0.92,
	}).Parent = customerRigs

	assets.Parent = ReplicatedStorage
end

function DevFallbackBuilder.ensureDevWorldIfNeeded(): boolean
	local shouldRun = ENABLE_DEV_FALLBACK or (RunService:IsStudio() and ENABLE_IN_STUDIO_WHEN_MISSING)
	if not shouldRun then
		return false
	end

	local hadPlots = Workspace:FindFirstChild("Plots") ~= nil
	local hadAssets = ReplicatedStorage:FindFirstChild("Assets") ~= nil
	if hadPlots and hadAssets then
		return false
	end

	configureIndonesianLighting()
	buildEnvironmentAndExchangePoints()
	buildPlots()
	buildAssets()
	return true
end

return DevFallbackBuilder
