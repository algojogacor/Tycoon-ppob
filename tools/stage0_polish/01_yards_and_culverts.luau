-- tools/stage0_polish/01_yards_and_culverts.luau
-- Stage 0 Visual Polish (Fix fase2_3_gang_warga.png critique across all 6 gangs):
-- 1. Concrete gang-edge drainage ditches (SelokanGang) + curbing along all 6 main residential gangs.
-- 2. Inspects EVERY residential house in Workspace.Map.Environment.RumahWarga and eliminates bare flat green lawns:
--    - Clamped, overlap-safe yard perimeter fences (3 varied Indonesian styles: Brick+Cream, Bamboo, Timber)
--    - Concrete house driveway culvert slabs (JembatanSelokan) bridging gang ditch to yard gate
--    - Warm yard paving + garden beds + stepping-stone paths to front door
--    - Lush zero-script tropical front-yard gardens (banana, papaya, bougainvillea/hibiscus planters)
--    - Living front-yard props (porch seating/tables, parked bicycles/scooters, gallon+LPG racks, clotheslines, warm dusk yard lamps, bins)
-- 3. Cozy pocket gardens / hedgerows filling bare mid-block gang verges (e.g., south of Gg. Kenanga & Gg. Masjid).
-- 4. Original comedic Indonesian kampung street flyers (0 real brands, 0 Akhir Pekan references).
-- 5. Organic sealed future-update storefront: "SEGERA BUKA: AGEN PAKET & KOPERASI WARGA" near Gg. Masjid.
--
-- Idempotent: destroys and rebuilds Workspace.Map.Environment.PolishingGangWarga cleanly.
-- Guardrails: 0 scripts, 0 parts at y=0.00, Anchored=true, CanCollide=false & CanQuery=false on small props.

local Workspace = game:GetService("Workspace")

local mapFolder = Workspace:FindFirstChild("Map")
assert(mapFolder, "[01_yards_and_culverts] Workspace.Map tidak ditemukan!")
local env = mapFolder:FindFirstChild("Environment")
assert(env, "[01_yards_and_culverts] Workspace.Map.Environment tidak ditemukan!")

local rumahFolder = env:FindFirstChild("RumahWarga")
local landmarksFolder = env:FindFirstChild("LandmarksKampung")
local tiangFolder = env:FindFirstChild("TiangDanKabel")
local plotsFolder = Workspace:FindFirstChild("Plots")

-- Cleanup previous run for strict idempotency
local oldPolish = env:FindFirstChild("PolishingGangWarga")
if oldPolish then
	oldPolish:Destroy()
	task.wait()
end

local polishRoot = Instance.new("Folder")
polishRoot.Name = "PolishingGangWarga"
polishRoot.Parent = env

-- Track counts
local totalCreatedParts = 0

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	canCollide: boolean?,
	canQuery: boolean?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	local col = if canCollide == nil then true else canCollide
	p.CanCollide = col
	p.CanQuery = if canQuery == nil then col else canQuery
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	totalCreatedParts += 1
	return p
end

local function makeDeco(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?
): Part
	return makePart(parent, name, size, cf, color, material, transparency, false, false, shape)
end

local function makeCyl(
	parent: Instance,
	name: string,
	radius: number,
	height: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?,
	transparency: number?
): Part
	return makePart(
		parent,
		name,
		Vector3.new(height, radius * 2, radius * 2),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		transparency or 0,
		canCollide,
		canCollide,
		Enum.PartType.Cylinder
	)
end

local function addSurfaceSign(
	part: BasePart,
	face: Enum.NormalId,
	title: string,
	subtitle: string?,
	bgColor: Color3,
	fgColor: Color3,
	subColor: Color3?,
	strokeColor: Color3?
)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SignGui"
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0.25
	sg.Parent = part

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = bgColor
	frame.BorderSizePixel = 0
	frame.Parent = sg

	if strokeColor then
		local st = Instance.new("UIStroke")
		st.Color = strokeColor
		st.Thickness = 4
		st.Parent = frame
	end

	local tl = Instance.new("TextLabel")
	tl.Name = "Title"
	tl.Size = if subtitle then UDim2.new(0.92, 0, 0.56, 0) else UDim2.new(0.92, 0, 0.86, 0)
	tl.Position = UDim2.new(0.04, 0, 0.07, 0)
	tl.BackgroundTransparency = 1
	tl.Font = Enum.Font.GothamBlack
	tl.TextScaled = true
	tl.TextWrapped = true
	tl.TextColor3 = fgColor
	tl.Text = title
	tl.AutoLocalize = false
	tl.Parent = frame

	if subtitle then
		local sl = Instance.new("TextLabel")
		sl.Name = "Subtitle"
		sl.Size = UDim2.new(0.92, 0, 0.30, 0)
		sl.Position = UDim2.new(0.04, 0, 0.65, 0)
		sl.BackgroundTransparency = 1
		sl.Font = Enum.Font.GothamBold
		sl.TextScaled = true
		sl.TextWrapped = true
		sl.TextColor3 = subColor or Color3.fromRGB(255, 240, 184)
		sl.Text = subtitle
		sl.AutoLocalize = false
		sl.Parent = frame
	end
end

-- World AABB measurement for visible parts
type Box2D = { name: string, x1: number, x2: number, z1: number, z2: number }

local function getWorldAABB(inst: Instance): (number, number, number, number)
	local minX, maxX, minZ, maxZ = 1e9, -1e9, 1e9, -1e9
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.96 and d.Name ~= "JembatanMasukKavling" then
			local cf, sz = d.CFrame, d.Size
			for _, sx in ipairs({ -0.5, 0.5 }) do
				for _, szm in ipairs({ -0.5, 0.5 }) do
					local w = cf:PointToWorldSpace(Vector3.new(sz.X * sx, 0, sz.Z * szm))
					if w.X < minX then minX = w.X end
					if w.X > maxX then maxX = w.X end
					if w.Z < minZ then minZ = w.Z end
					if w.Z > maxZ then maxZ = w.Z end
				end
			end
		end
	end
	return minX, maxX, minZ, maxZ
end

local function boxesOverlap(a: Box2D, b: Box2D, pad: number): boolean
	return (a.x1 - pad < b.x2) and (a.x2 + pad > b.x1) and (a.z1 - pad < b.z2) and (a.z2 + pad > b.z1)
end

-- Collect obstacle boxes (Plots, Landmarks, Roads/Gangs) so NO yard or prop ever overlaps a road, plot, or landmark
local obstacleBoxes: { Box2D } = {}

-- Major road corridors (never intrude onto roads/sidewalks!)
local ROAD_CORRIDORS: { Box2D } = {
	{ name = "JalanRaya_NS", x1 = -18.5, x2 = 18.5, z1 = -380, z2 = 380 },
	{ name = "JalanRaya_Utara", x1 = -380, x2 = 380, z1 = 36, z2 = 68 },
	{ name = "JalanRaya_Selatan", x1 = -380, x2 = 380, z1 = -68, z2 = -36 },
	{ name = "AlunAlun", x1 = -50, x2 = 50, z1 = -50, z2 = 50 },
	{ name = "Gang_Masjid", x1 = -340, x2 = -13, z1 = 148.5, z2 = 161.5 },
	{ name = "Gang_Kenanga", x1 = 13, x2 = 240, z1 = 148.5, z2 = 161.5 },
	{ name = "Gang_Mawar", x1 = 13, x2 = 240, z1 = -161.5, z2 = -148.5 },
	{ name = "Gang_Cempaka", x1 = -340, x2 = -13, z1 = -161.5, z2 = -148.5 },
	{ name = "Gang_Sawah", x1 = 165.5, x2 = 178.5, z1 = -330, z2 = 330 },
	{ name = "Gang_Melati", x1 = -178.5, x2 = -165.5, z1 = -330, z2 = 330 },
	{ name = "Gang_UtaraLuar", x1 = -320, x2 = 236, z1 = 258.5, z2 = 271.5 },
	{ name = "Gang_SelatanLuar", x1 = -320, x2 = 236, z1 = -271.5, z2 = -258.5 },
	{ name = "Gang_BaratLuar", x1 = -291.5, x2 = -278.5, z1 = -275, z2 = 275 },
	{ name = "Gang_JembatanS", x1 = 176, x2 = 272, z1 = -196, z2 = -184 },
	{ name = "Sungai", x1 = 232, x2 = 274, z1 = -440, z2 = 440 },
}

if plotsFolder then
	for _, p in ipairs(plotsFolder:GetChildren()) do
		if p:IsA("Model") then
			local x1, x2, z1, z2 = getWorldAABB(p)
			if x1 < x2 then
				table.insert(obstacleBoxes, { name = p.Name, x1 = x1 - 1.2, x2 = x2 + 1.2, z1 = z1 - 1.2, z2 = z2 + 1.2 })
			end
		end
	end
end
if landmarksFolder then
	for _, m in ipairs(landmarksFolder:GetChildren()) do
		if m:IsA("Model") or m:IsA("BasePart") then
			local x1, x2, z1, z2 = getWorldAABB(m)
			if x1 < x2 then
				table.insert(obstacleBoxes, { name = m.Name, x1 = x1 - 1.0, x2 = x2 + 1.0, z1 = z1 - 1.0, z2 = z2 + 1.0 })
			end
		end
	end
end

-- =========================================================================
-- PALETTE & LIGHTWEIGHT TROPICAL GARDEN / PROP BUILDERS (0-SCRIPT!)
-- =========================================================================
local COL_CONCRETE = Color3.fromRGB(142, 144, 142)
local COL_DITCH_WATER = Color3.fromRGB(64, 108, 98)
local COL_KERB = Color3.fromRGB(178, 172, 160)
local COL_CULVERT = Color3.fromRGB(168, 164, 154)
local COL_BRICK = Color3.fromRGB(182, 98, 68)
local COL_CREAM = Color3.fromRGB(244, 236, 218)
local COL_BAMBOO = Color3.fromRGB(164, 138, 76)
local COL_WOOD = Color3.fromRGB(122, 78, 44)
local COL_SOIL = Color3.fromRGB(98, 72, 48)
local COL_STEP_STONE = Color3.fromRGB(196, 184, 162)

local FLOWER_COLORS = {
	Color3.fromRGB(224, 66, 118), -- Bougainvillea magenta
	Color3.fromRGB(238, 126, 48), -- Marigold / hibiscus orange
	Color3.fromRGB(246, 216, 76), -- Alamanda yellow
	Color3.fromRGB(244, 238, 224), -- Melati white
	Color3.fromRGB(214, 58, 66),  -- Kembang sepatu red
}

local CLOTH_COLORS = {
	Color3.fromRGB(226, 78, 72),
	Color3.fromRGB(58, 142, 206),
	Color3.fromRGB(244, 204, 68),
	Color3.fromRGB(72, 168, 108),
	Color3.fromRGB(246, 242, 234),
	Color3.fromRGB(172, 94, 168),
}

local function buildBananaPlant(parent: Instance, pos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = "PohonPisangHalaman"
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeCyl(m, "BatangPisang", 0.34, 4.6, cf * CFrame.new(0, 2.3, 0), Color3.fromRGB(112, 142, 68), Enum.Material.SmoothPlastic, false)
	for i = 0, 4 do
		local a = math.rad(i * 72 + 12)
		local leafCf = cf * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-26), 0, 0) * CFrame.new(0, 0, -2.0)
		makeDeco(m, "DaunPisang_" .. (i + 1), Vector3.new(1.15, 0.08, 3.8), leafCf, Color3.fromRGB(74, 156, 54), Enum.Material.Grass, 0)
	end
	m.Parent = parent
end

local function buildPapayaPlant(parent: Instance, pos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = "PohonPepayaHalaman"
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeCyl(m, "BatangPepaya", 0.28, 6.2, cf * CFrame.new(0, 3.1, 0), Color3.fromRGB(132, 124, 92), Enum.Material.Wood, false)
	-- Papaya fruits clustered under crown
	for i = 0, 2 do
		local a = math.rad(i * 120)
		local fPos = cf * CFrame.new(math.cos(a) * 0.42, 5.5, math.sin(a) * 0.42)
		makeDeco(m, "BuahPepaya_" .. (i + 1), Vector3.new(0.45, 0.62, 0.45), fPos, Color3.fromRGB(224, 152, 42), Enum.Material.SmoothPlastic, 0, Enum.PartType.Ball)
	end
	for i = 0, 4 do
		local a = math.rad(i * 72)
		local crownCf = cf * CFrame.new(0, 6.3, 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-18), 0, 0) * CFrame.new(0, 0, -1.65)
		makeDeco(m, "DaunPepaya_" .. (i + 1), Vector3.new(1.5, 0.14, 2.4), crownCf, Color3.fromRGB(64, 142, 52), Enum.Material.Grass, 0)
	end
	m.Parent = parent
end

local function buildPlanterBed(parent: Instance, cf: CFrame, length: number, flowerCol: Color3)
	local m = Instance.new("Model")
	m.Name = "PlanterTamanDepan"
	makePart(m, "KotakBata", Vector3.new(length, 0.72, 1.9), cf * CFrame.new(0, 0.42, 0), COL_BRICK, Enum.Material.Brick, 0, false, false)
	makeDeco(m, "TanahTaman", Vector3.new(length - 0.35, 0.18, 1.55), cf * CFrame.new(0, 0.78, 0), COL_SOIL, Enum.Material.Ground, 0)
	local bushCount = math.max(2, math.floor(length / 2.6))
	for i = 1, bushCount do
		local t = if bushCount == 1 then 0 else ((i - 1) / (bushCount - 1) - 0.5) * (length - 1.8)
		local b = makeDeco(m, "Semak_" .. i, Vector3.new(2.1, 1.35, 1.7), cf * CFrame.new(t, 1.35, 0), Color3.fromRGB(62, 138, 54), Enum.Material.Grass, 0)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = b
		if i % 2 == 1 then
			makeDeco(m, "Bunga_" .. i, Vector3.new(0.65, 0.48, 0.65), cf * CFrame.new(t + 0.2, 1.92, -0.25), flowerCol, Enum.Material.SmoothPlastic, 0, Enum.PartType.Ball)
		end
	end
	m.Parent = parent
end

local function buildPorchSeating(parent: Instance, cf: CFrame, stoolCol: Color3)
	local m = Instance.new("Model")
	m.Name = "MejaKursiTeras"
	-- Teak coffee table + 2 stools + ceramic mug
	makeDeco(m, "DaunMeja", Vector3.new(2.4, 0.16, 1.6), cf * CFrame.new(0, 1.65, 0), COL_WOOD, Enum.Material.WoodPlanks, 0)
	makeDeco(m, "KakiMejaA", Vector3.new(0.18, 1.55, 1.3), cf * CFrame.new(-0.95, 0.82, 0), COL_WOOD, Enum.Material.Wood, 0)
	makeDeco(m, "KakiMejaB", Vector3.new(0.18, 1.55, 1.3), cf * CFrame.new(0.95, 0.82, 0), COL_WOOD, Enum.Material.Wood, 0)
	makeDeco(m, "CangkirTeh", Vector3.new(0.28, 0.34, 0.28), cf * CFrame.new(0.35, 1.90, 0.1), Color3.fromRGB(246, 244, 236), Enum.Material.SmoothPlastic, 0)
	for _, sx in ipairs({ -1.85, 1.85 }) do
		makeDeco(m, "KursiTeras", Vector3.new(1.15, 1.25, 1.15), cf * CFrame.new(sx, 0.68, 0), stoolCol, Enum.Material.SmoothPlastic, 0)
	end
	m.Parent = parent
end

local function buildGallonRack(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "RakGalonDanGas"
	makeDeco(m, "RakKayu", Vector3.new(3.2, 0.22, 1.3), cf * CFrame.new(0, 0.45, 0), COL_WOOD, Enum.Material.WoodPlanks, 0)
	-- 2 Blue 19L Water Gallons
	for _, gx in ipairs({ -0.95, 0.05 }) do
		makeCyl(m, "GalonAir", 0.46, 1.35, cf * CFrame.new(gx, 1.25, 0), Color3.fromRGB(64, 158, 224), Enum.Material.Glass, false, 0.25)
		makeCyl(m, "TutupGalon", 0.18, 0.28, cf * CFrame.new(gx, 2.02, 0), Color3.fromRGB(242, 246, 250), Enum.Material.SmoothPlastic, false)
	end
	-- 1 Green 3kg Melon LPG Cylinder
	makeCyl(m, "TabungGasMelon", 0.42, 1.05, cf * CFrame.new(1.05, 1.08, 0), Color3.fromRGB(118, 186, 86), Enum.Material.Metal, false)
	m.Parent = parent
end

local function buildClothesline(parent: Instance, cf: CFrame, seed: number)
	local m = Instance.new("Model")
	m.Name = "JemuranHalaman"
	makeCyl(m, "TiangJemuranL", 0.10, 4.6, cf * CFrame.new(-2.8, 2.35, 0), Color3.fromRGB(154, 158, 162), Enum.Material.Metal, false)
	makeCyl(m, "TiangJemuranR", 0.10, 4.6, cf * CFrame.new(2.8, 2.35, 0), Color3.fromRGB(154, 158, 162), Enum.Material.Metal, false)
	makeDeco(m, "TaliJemuran", Vector3.new(5.6, 0.06, 0.06), cf * CFrame.new(0, 4.35, 0), Color3.fromRGB(62, 64, 68), Enum.Material.SmoothPlastic, 0)
	for i = 0, 3 do
		local c = CLOTH_COLORS[((seed + i) % #CLOTH_COLORS) + 1]
		makeDeco(m, "Baju_" .. (i + 1), Vector3.new(1.05, 1.45, 0.12), cf * CFrame.new(-1.85 + i * 1.24, 3.55, 0) * CFrame.Angles(math.rad(4), 0, 0), c, Enum.Material.Fabric, 0)
	end
	m.Parent = parent
end

local function buildCompactScooter(parent: Instance, cf: CFrame, bodyCol: Color3)
	local m = Instance.new("Model")
	m.Name = "SkuterHalaman"
	-- Wheels
	makeCyl(m, "RodaDepan", 0.52, 0.28, cf * CFrame.new(0, 0.56, -1.35) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(36, 38, 42), Enum.Material.SmoothPlastic, false)
	makeCyl(m, "RodaBelakang", 0.52, 0.28, cf * CFrame.new(0, 0.56, 1.25) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(36, 38, 42), Enum.Material.SmoothPlastic, false)
	-- Body, seat & handlebars
	makeDeco(m, "BodiSkuter", Vector3.new(1.05, 0.95, 2.5), cf * CFrame.new(0, 1.25, 0.25), bodyCol, Enum.Material.SmoothPlastic, 0)
	makeDeco(m, "TamengDepan", Vector3.new(1.0, 1.65, 0.45), cf * CFrame.new(0, 1.75, -1.10) * CFrame.Angles(math.rad(-14), 0, 0), bodyCol, Enum.Material.SmoothPlastic, 0)
	makeDeco(m, "JokSkuter", Vector3.new(0.95, 0.32, 1.65), cf * CFrame.new(0, 1.85, 0.45), Color3.fromRGB(42, 44, 48), Enum.Material.Fabric, 0)
	makeDeco(m, "StangSkuter", Vector3.new(1.55, 0.18, 0.22), cf * CFrame.new(0, 2.62, -0.95), Color3.fromRGB(54, 58, 64), Enum.Material.Metal, 0)
	m.Parent = parent
end

local function buildCompactBicycle(parent: Instance, cf: CFrame, frameCol: Color3)
	local m = Instance.new("Model")
	m.Name = "SepedaHalaman"
	makeCyl(m, "Roda1", 0.62, 0.18, cf * CFrame.new(0, 0.66, -1.2) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(42, 44, 48), Enum.Material.SmoothPlastic, false)
	makeCyl(m, "Roda2", 0.62, 0.18, cf * CFrame.new(0, 0.66, 1.2) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(42, 44, 48), Enum.Material.SmoothPlastic, false)
	makeDeco(m, "RangkaSepeda", Vector3.new(0.18, 0.85, 2.1), cf * CFrame.new(0, 1.35, 0), frameCol, Enum.Material.Metal, 0)
	makeDeco(m, "KeranjangDepan", Vector3.new(0.75, 0.58, 0.65), cf * CFrame.new(0, 1.95, -1.18), Color3.fromRGB(168, 128, 76), Enum.Material.Wood, 0)
	makeDeco(m, "StangSepeda", Vector3.new(1.35, 0.12, 0.14), cf * CFrame.new(0, 2.38, -0.95), Color3.fromRGB(196, 200, 204), Enum.Material.Metal, 0)
	m.Parent = parent
end

local function buildYardLamp(parent: Instance, pos: Vector3, withPointLight: boolean)
	local m = Instance.new("Model")
	m.Name = "LampuHalaman"
	makeDeco(m, "TutupLampu", Vector3.new(0.76, 0.16, 0.76), CFrame.new(pos + Vector3.new(0, 0.72, 0)), Color3.fromRGB(44, 48, 52), Enum.Material.Metal, 0)
	local bulb = makeDeco(m, "KacaLampu", Vector3.new(0.54, 0.56, 0.54), CFrame.new(pos + Vector3.new(0, 0.34, 0)), Color3.fromRGB(242, 198, 122), Enum.Material.Neon, 0.12)
	if withPointLight then
		local pl = Instance.new("PointLight")
		pl.Name = "WarmYardGlow"
		pl.Color = Color3.fromRGB(255, 206, 134)
		pl.Brightness = 0.28
		pl.Range = 11
		pl.Shadows = false
		pl.Parent = bulb
	end
	m.Parent = parent
end

-- =========================================================================
-- STEP 1: CONCRETE GANG-EDGE DRAINAGE DITCHES (SELOKAN GANG) ALONG ALL 6 GANGS
-- =========================================================================
local ditchTemp = Instance.new("Folder")
ditchTemp.Name = "SelokanGangWarga"

local function buildDitchRunX(name: string, x1: number, x2: number, zEdge: number, signZ: number)
	local len = x2 - x1
	if len < 3 then return end
	local cx = (x1 + x2) * 0.5
	local ditchZ = zEdge + signZ * 0.85
	-- Concrete outer lip + sunken channel + dark teal water (all topY >= 0.10, zero coplanar z-fighting with 0.22 cobble!)
	makePart(ditchTemp, name .. "_Bibir", Vector3.new(len, 0.26, 0.44), CFrame.new(cx, 0.12, zEdge + signZ * 0.24), COL_KERB, Enum.Material.Concrete, 0, true)
	makePart(ditchTemp, name .. "_Saluran", Vector3.new(len, 0.18, 1.35), CFrame.new(cx, 0.01, ditchZ), COL_CONCRETE, Enum.Material.Concrete, 0, true)
	makeDeco(ditchTemp, name .. "_Air", Vector3.new(len - 0.2, 0.05, 0.86), CFrame.new(cx, 0.105, ditchZ), COL_DITCH_WATER, Enum.Material.SmoothPlastic, 0.15)
end

local function buildDitchRunZ(name: string, z1: number, z2: number, xEdge: number, signX: number)
	local len = z2 - z1
	if len < 3 then return end
	local cz = (z1 + z2) * 0.5
	local ditchX = xEdge + signX * 0.85
	makePart(ditchTemp, name .. "_Bibir", Vector3.new(0.44, 0.26, len), CFrame.new(xEdge + signX * 0.24, 0.12, cz), COL_KERB, Enum.Material.Concrete, 0, true)
	makePart(ditchTemp, name .. "_Saluran", Vector3.new(1.35, 0.18, len), CFrame.new(ditchX, 0.01, cz), COL_CONCRETE, Enum.Material.Concrete, 0, true)
	makeDeco(ditchTemp, name .. "_Air", Vector3.new(0.86, 0.05, len - 0.2), CFrame.new(ditchX, 0.105, cz), COL_DITCH_WATER, Enum.Material.SmoothPlastic, 0.15)
end

-- Gg. Masjid (Z=150..160, X=-335..-14) -> break cleanly at Gg. Melati (-178..-166) & Gg. BaratLuar (-291..-279) & Plot_1 entry (-86..-38)
for i, seg in ipairs({ { -332, -291 }, { -279, -178 }, { -166, -18 } }) do
	buildDitchRunX("SelokanMasjid_S_" .. i, seg[1], seg[2], 150, -1)
end
for i, seg in ipairs({ { -332, -291 }, { -279, -178 }, { -166, -86 }, { -38, -18 } }) do
	buildDitchRunX("SelokanMasjid_N_" .. i, seg[1], seg[2], 160, 1)
end

-- Gg. Kenanga (Z=150..160, X=14..236) -> break cleanly at Gg. Sawah (166..178) & Plot_2 entry (38..86)
for i, seg in ipairs({ { 18, 166 }, { 178, 232 } }) do
	buildDitchRunX("SelokanKenanga_S_" .. i, seg[1], seg[2], 150, -1)
end
for i, seg in ipairs({ { 18, 38 }, { 86, 166 }, { 178, 232 } }) do
	buildDitchRunX("SelokanKenanga_N_" .. i, seg[1], seg[2], 160, 1)
end

-- Gg. Mawar (Z=-160..-150, X=14..236) -> break cleanly at Gg. Sawah (166..178) & Plot_4 entry (38..86)
for i, seg in ipairs({ { 18, 166 }, { 178, 232 } }) do
	buildDitchRunX("SelokanMawar_N_" .. i, seg[1], seg[2], -150, 1)
end
for i, seg in ipairs({ { 18, 38 }, { 86, 166 }, { 178, 232 } }) do
	buildDitchRunX("SelokanMawar_S_" .. i, seg[1], seg[2], -160, -1)
end

-- Gg. Cempaka (Z=-160..-150, X=-335..-14) -> break cleanly at Gg. Melati (-178..-166), Gg. BaratLuar (-291..-279), Plot_5 entry (-86..-38)
for i, seg in ipairs({ { -332, -291 }, { -279, -178 }, { -166, -18 } }) do
	buildDitchRunX("SelokanCempaka_N_" .. i, seg[1], seg[2], -150, 1)
end
for i, seg in ipairs({ { -332, -291 }, { -279, -178 }, { -166, -86 }, { -38, -18 } }) do
	buildDitchRunX("SelokanCempaka_S_" .. i, seg[1], seg[2], -160, -1)
end

-- Gg. Sawah (X=167..177) -> break cleanly at E-W boulevards (±40..±64), gangs (±148..±162), outer gangs (±258..±272), Plot_3 (-24..+24)
for i, seg in ipairs({ { 68, 148 }, { 162, 258 }, { 272, 322 }, { -148, -68 }, { -258, -162 }, { -322, -272 } }) do
	buildDitchRunZ("SelokanSawah_W_" .. i, seg[1], seg[2], 167, -1)
	buildDitchRunZ("SelokanSawah_E_" .. i, seg[1], seg[2], 177, 1)
end
buildDitchRunZ("SelokanSawah_E_Mid", -36, 36, 177, 1)

-- Gg. Melati (X=-177..-167) -> break cleanly at Plot_6 (-24..+24) & intersections
for i, seg in ipairs({ { 68, 148 }, { 162, 258 }, { 272, 322 }, { -148, -68 }, { -258, -162 }, { -322, -272 } }) do
	buildDitchRunZ("SelokanMelati_W_" .. i, seg[1], seg[2], -177, -1)
	buildDitchRunZ("SelokanMelati_E_" .. i, seg[1], seg[2], -167, 1)
end
buildDitchRunZ("SelokanMelati_W_Mid", -36, 36, -177, -1)

ditchTemp.Parent = polishRoot
task.wait()

-- =========================================================================
-- STEP 2: INSPECT ALL RESIDENTIAL HOUSES & BUILD COMPLETE KAMPUNG YARDS
-- =========================================================================
type HouseInfo = {
	model: Model,
	name: string,
	x1: number,
	x2: number,
	z1: number,
	z2: number,
	cx: number,
	cz: number,
}

local houseInfos: { HouseInfo } = {}
if rumahFolder then
	for _, child in ipairs(rumahFolder:GetChildren()) do
		if child:IsA("Model") then
			local x1, x2, z1, z2 = getWorldAABB(child)
			if x1 < x2 and z1 < z2 then
				table.insert(houseInfos, {
					model = child,
					name = child.Name,
					x1 = x1,
					x2 = x2,
					z1 = z1,
					z2 = z2,
					cx = (x1 + x2) * 0.5,
					cz = (z1 + z2) * 0.5,
				})
			end
		end
	end
end
table.sort(houseInfos, function(a, b) return a.name < b.name end)

-- Find nearest gang/road face for each house so gate & JembatanSelokan ALWAYS connect to the true street!
type RoadRef = { axis: string, coord: number, halfW: number, minSpan: number, maxSpan: number }
local GANG_REFS: { RoadRef } = {
	{ axis = "Z", coord = 155,  halfW = 5.0, minSpan = -335, maxSpan = -14 },  -- Gg. Masjid
	{ axis = "Z", coord = 155,  halfW = 5.0, minSpan = 14,   maxSpan = 236 },  -- Gg. Kenanga
	{ axis = "Z", coord = -155, halfW = 5.0, minSpan = 14,   maxSpan = 236 },  -- Gg. Mawar
	{ axis = "Z", coord = -155, halfW = 5.0, minSpan = -335, maxSpan = -14 },  -- Gg. Cempaka
	{ axis = "Z", coord = 265,  halfW = 5.0, minSpan = -315, maxSpan = 232 },  -- Gang_UtaraLuar
	{ axis = "Z", coord = -265, halfW = 5.0, minSpan = -315, maxSpan = 232 },  -- Gang_SelatanLuar
	{ axis = "X", coord = 172,  halfW = 5.0, minSpan = -325, maxSpan = 325 },  -- Gg. Sawah
	{ axis = "X", coord = -172, halfW = 5.0, minSpan = -325, maxSpan = 325 },  -- Gg. Melati
	{ axis = "X", coord = -285, halfW = 5.0, minSpan = -270, maxSpan = 270 },  -- Gang_BaratLuar
	{ axis = "Z", coord = 52,   halfW = 14.0, minSpan = -370, maxSpan = 370 }, -- JalanRaya_Utara
	{ axis = "Z", coord = -52,  halfW = 14.0, minSpan = -370, maxSpan = 370 }, -- JalanRaya_Selatan
	{ axis = "X", coord = 0,    halfW = 16.0, minSpan = -370, maxSpan = 370 }, -- JalanRaya_NS
}

local function findNearestStreetEdge(h: HouseInfo): (string, number, number)
	local bestDir = "-Z"
	local bestEdge = h.z1 - 6
	local bestDist = 1e9

	for _, r in ipairs(GANG_REFS) do
		if r.axis == "Z" and h.cx >= r.minSpan - 6 and h.cx <= r.maxSpan + 6 then
			if h.cz > r.coord then
				local edge = r.coord + r.halfW
				local d = h.z1 - edge
				if d >= -1.0 and d < bestDist then
					bestDist = d
					bestDir = "-Z"
					bestEdge = edge
				end
			else
				local edge = r.coord - r.halfW
				local d = edge - h.z2
				if d >= -1.0 and d < bestDist then
					bestDist = d
					bestDir = "+Z"
					bestEdge = edge
				end
			end
		elseif r.axis == "X" and h.cz >= r.minSpan - 6 and h.cz <= r.maxSpan + 6 then
			if h.cx > r.coord then
				local edge = r.coord + r.halfW
				local d = h.x1 - edge
				if d >= -1.0 and d < bestDist then
					bestDist = d
					bestDir = "-X"
					bestEdge = edge
				end
			else
				local edge = r.coord - r.halfW
				local d = edge - h.x2
				if d >= -1.0 and d < bestDist then
					bestDist = d
					bestDir = "+X"
					bestEdge = edge
				end
			end
		end
	end
	return bestDir, bestEdge, bestDist
end

local yardsFolder = Instance.new("Folder")
yardsFolder.Name = "HalamanRumahWarga"
yardsFolder.Parent = polishRoot

local function clampYardAgainstObstacles(hIdx: number, x1: number, x2: number, z1: number, z2: number): (number, number, number, number)
	local h = houseInfos[hIdx]
	local function clampAgainst(ox1: number, ox2: number, oz1: number, oz2: number)
		-- Only clamp if the expanded yard would overlap the obstacle while the house core doesn't
		if x1 < ox2 and x2 > ox1 and z1 < oz2 and z2 > oz1 then
			local overlapZ = math.min(z2, oz2) - math.max(z1, oz1)
			local overlapX = math.min(x2, ox2) - math.max(x1, ox1)
			if overlapX < overlapZ then
				if h.cx < (ox1 + ox2) * 0.5 then
					x2 = math.min(x2, ox1 - 0.8)
				else
					x1 = math.max(x1, ox2 + 0.8)
				end
			else
				if h.cz < (oz1 + oz2) * 0.5 then
					z2 = math.min(z2, oz1 - 0.8)
				else
					z1 = math.max(z1, oz2 + 0.8)
				end
			end
		end
	end

	for _, ob in ipairs(obstacleBoxes) do
		clampAgainst(ob.x1, ob.x2, ob.z1, ob.z2)
	end
	for _, rc in ipairs(ROAD_CORRIDORS) do
		clampAgainst(rc.x1, rc.x2, rc.z1, rc.z2)
	end
	for j, other in ipairs(houseInfos) do
		if j ~= hIdx then
			clampAgainst(other.x1 - 1.4, other.x2 + 1.4, other.z1 - 1.4, other.z2 + 1.4)
		end
	end
	-- Never shrink smaller than house bounds + tiny buffer
	x1 = math.min(x1, h.x1 - 0.6)
	x2 = math.max(x2, h.x2 + 0.6)
	z1 = math.min(z1, h.z1 - 0.6)
	z2 = math.max(z2, h.z2 + 0.6)
	return x1, x2, z1, z2
end

local yardsProcessed = 0
local culvertCount = 0
local scooterColors = {
	Color3.fromRGB(204, 52, 46),
	Color3.fromRGB(36, 118, 178),
	Color3.fromRGB(232, 176, 38),
	Color3.fromRGB(42, 146, 86),
	Color3.fromRGB(242, 238, 228),
}

local batchTemp = Instance.new("Folder")
batchTemp.Name = "YardBatchTemp"

for idx, h in ipairs(houseInfos) do
	local frontDir, streetEdge, streetDist = findNearestStreetEdge(h)
	local ditchMargin = 1.65

	-- Generous yard bounds extending forward to the gang ditch edge so ZERO bare grass remains in front!
	local sidePad = 4.6
	local backPad = 3.2
	local x1, x2, z1, z2 = h.x1 - sidePad, h.x2 + sidePad, h.z1 - sidePad, h.z2 + sidePad

	if frontDir == "-Z" then
		z1 = math.max(streetEdge + ditchMargin, h.z1 - math.min(26, streetDist))
		z2 = h.z2 + backPad
	elseif frontDir == "+Z" then
		z2 = math.min(streetEdge - ditchMargin, h.z2 + math.min(26, streetDist))
		z1 = h.z1 - backPad
	elseif frontDir == "-X" then
		x1 = math.max(streetEdge + ditchMargin, h.x1 - math.min(26, streetDist))
		x2 = h.x2 + backPad
	elseif frontDir == "+X" then
		x2 = math.min(streetEdge - ditchMargin, h.x2 + math.min(26, streetDist))
		x1 = h.x1 - backPad
	end

	x1, x2, z1, z2 = clampYardAgainstObstacles(idx, x1, x2, z1, z2)

	local ym = Instance.new("Model")
	ym.Name = "Halaman_" .. h.name

	local yw = x2 - x1
	local yd = z2 - z1
	local ycx = (x1 + x2) * 0.5
	local ycz = (z1 + z2) * 0.5

	-- Choose 1 of 3 varied warm Indonesian kampung yard fence styles
	local style = idx % 3 -- 0: Brick+Cream, 1: Bamboo Woven, 2: Warm Timber+Hedge
	local fenceCol = if style == 0 then COL_BRICK elseif style == 1 then COL_BAMBOO else COL_WOOD
	local fenceMat = if style == 0 then Enum.Material.Brick elseif style == 1 then Enum.Material.WoodPlanks else Enum.Material.Wood
	local capCol = if style == 0 then COL_CREAM elseif style == 1 then Color3.fromRGB(132, 102, 54) else Color3.fromRGB(154, 108, 66)
	local fenceH = if style == 0 then 2.35 elseif style == 1 then 2.55 else 2.25

	-- 1) Textured Yard Ground Base (replaces bare flat green Baseplate! topY = 0.14, NEVER y=0.00!)
	local yardMat = if idx % 2 == 0 then Enum.Material.Pebble else Enum.Material.Cobblestone
	local yardCol = if idx % 3 == 0
		then Color3.fromRGB(178, 168, 148)
		elseif idx % 3 == 1 then Color3.fromRGB(168, 160, 142)
		else Color3.fromRGB(186, 174, 152)
	makePart(ym, "PelataranHalaman", Vector3.new(yw, 0.24, yd), CFrame.new(ycx, 0.02, ycz), yardCol, yardMat, 0, true)

	-- Compute local front coordinate system (origin = front gate center at fence line, -Z_local points toward street, +Z_local points toward house)
	local gatePos: Vector3
	local gateYaw = 0
	local frontSpan = yw
	local frontDepth = 6.0

	if frontDir == "-Z" then
		gatePos = Vector3.new(h.cx, 0.14, z1)
		gateYaw = 0
		frontSpan = yw
		frontDepth = math.max(3.5, h.z1 - z1)
	elseif frontDir == "+Z" then
		gatePos = Vector3.new(h.cx, 0.14, z2)
		gateYaw = 180
		frontSpan = yw
		frontDepth = math.max(3.5, z2 - h.z2)
	elseif frontDir == "-X" then
		gatePos = Vector3.new(x1, 0.14, h.cz)
		gateYaw = 90
		frontSpan = yd
		frontDepth = math.max(3.5, h.x1 - x1)
	else -- "+X"
		gatePos = Vector3.new(x2, 0.14, h.cz)
		gateYaw = -90
		frontSpan = yd
		frontDepth = math.max(3.5, x2 - h.x2)
	end

	-- Clamp gate center inside yard span with margin
	local gateW = math.clamp(frontSpan * 0.28, 5.8, 7.6)
	local gateCf = CFrame.new(gatePos) * CFrame.Angles(0, math.rad(gateYaw), 0)

	-- 2) Perimeter Fence (Back + Left + Right + Split Front Wings with Gate Pillars + Warm Dusk Yard Lamp!)
	local function addFenceWall(wName: string, pA: Vector3, pB: Vector3)
		local seg = pB - pA
		local len = seg.Magnitude
		if len < 1.2 then return end
		local mid = (pA + pB) * 0.5
		local cf = CFrame.lookAt(mid, pB)
		makePart(ym, wName, Vector3.new(0.55, fenceH, len), cf * CFrame.new(0, fenceH * 0.5 + 0.12, 0), fenceCol, fenceMat, 0, true)
		makeDeco(ym, wName .. "_Topi", Vector3.new(0.76, 0.20, len + 0.1), cf * CFrame.new(0, fenceH + 0.22, 0), capCol, Enum.Material.Concrete, 0)
	end

	local cNW = Vector3.new(x1, 0, z2)
	local cNE = Vector3.new(x2, 0, z2)
	local cSW = Vector3.new(x1, 0, z1)
	local cSE = Vector3.new(x2, 0, z1)

	if frontDir == "-Z" then
		addFenceWall("PagarBelakang", cNW, cNE)
		addFenceWall("PagarKiri", cSW, cNW)
		addFenceWall("PagarKanan", cSE, cNE)
		local gL = math.clamp(gatePos.X - gateW * 0.5, x1 + 1.5, x2 - 2.5)
		local gR = math.clamp(gatePos.X + gateW * 0.5, gL + 4.5, x2 - 1.5)
		addFenceWall("PagarDepanL", cSW, Vector3.new(gL, 0, z1))
		addFenceWall("PagarDepanR", Vector3.new(gR, 0, z1), cSE)
		gatePos = Vector3.new((gL + gR) * 0.5, 0.14, z1)
	elseif frontDir == "+Z" then
		addFenceWall("PagarBelakang", cSW, cSE)
		addFenceWall("PagarKiri", cSW, cNW)
		addFenceWall("PagarKanan", cSE, cNE)
		local gL = math.clamp(gatePos.X - gateW * 0.5, x1 + 1.5, x2 - 2.5)
		local gR = math.clamp(gatePos.X + gateW * 0.5, gL + 4.5, x2 - 1.5)
		addFenceWall("PagarDepanL", cNW, Vector3.new(gL, 0, z2))
		addFenceWall("PagarDepanR", Vector3.new(gR, 0, z2), cNE)
		gatePos = Vector3.new((gL + gR) * 0.5, 0.14, z2)
	elseif frontDir == "-X" then
		addFenceWall("PagarBelakang", cSE, cNE)
		addFenceWall("PagarKiri", cSW, cSE)
		addFenceWall("PagarKanan", cNW, cNE)
		local gL = math.clamp(gatePos.Z - gateW * 0.5, z1 + 1.5, z2 - 2.5)
		local gR = math.clamp(gatePos.Z + gateW * 0.5, gL + 4.5, z2 - 1.5)
		addFenceWall("PagarDepanL", cSW, Vector3.new(x1, 0, gL))
		addFenceWall("PagarDepanR", Vector3.new(x1, 0, gR), cNW)
		gatePos = Vector3.new(x1, 0.14, (gL + gR) * 0.5)
	else -- "+X"
		addFenceWall("PagarBelakang", cSW, cNW)
		addFenceWall("PagarKiri", cSW, cSE)
		addFenceWall("PagarKanan", cNW, cNE)
		local gL = math.clamp(gatePos.Z - gateW * 0.5, z1 + 1.5, z2 - 2.5)
		local gR = math.clamp(gatePos.Z + gateW * 0.5, gL + 4.5, z2 - 1.5)
		addFenceWall("PagarDepanL", cSE, Vector3.new(x2, 0, gL))
		addFenceWall("PagarDepanR", Vector3.new(x2, 0, gR), cNE)
		gatePos = Vector3.new(x2, 0.14, (gL + gR) * 0.5)
	end

	gateCf = CFrame.new(gatePos) * CFrame.Angles(0, math.rad(gateYaw), 0)

	-- Gate Pillars + Warm Dusk Yard Lamp on right gate pillar (enable PointLight on alternating houses so lighting stays lush & mobile-fast!)
	for pIdx, px in ipairs({ -gateW * 0.5, gateW * 0.5 }) do
		local pCf = gateCf * CFrame.new(px, 1.85, 0)
		makePart(ym, "PilarGerbang_" .. pIdx, Vector3.new(1.15, 3.4, 1.15), pCf, capCol, Enum.Material.Concrete, 0, true)
		makeDeco(ym, "TopiPilar_" .. pIdx, Vector3.new(1.42, 0.24, 1.42), gateCf * CFrame.new(px, 3.62, 0), fenceCol, Enum.Material.Brick, 0)
		if pIdx == 2 then
			buildYardLamp(ym, (gateCf * CFrame.new(px, 3.74, 0)).Position, idx % 2 == 0)
		end
	end

	-- 3) Concrete House Driveway Culvert Slab (JembatanSelokan) bridging from gate across ditch to gang edge!
	local culvertSpan = math.clamp(math.abs(
		if frontDir == "-Z" then (z1 - streetEdge)
		elseif frontDir == "+Z" then (streetEdge - z2)
		elseif frontDir == "-X" then (x1 - streetEdge)
		else (streetEdge - x2)
	) + 0.6, 2.2, 16.0)
	local culvertCf = gateCf * CFrame.new(0, 0.01, -culvertSpan * 0.5)
	makePart(ym, "JembatanSelokan", Vector3.new(gateW + 1.2, 0.26, culvertSpan + 0.4), culvertCf, COL_CULVERT, Enum.Material.Concrete, 0, true)
	makeDeco(ym, "TepiSelokan_L", Vector3.new(0.30, 0.30, culvertSpan), culvertCf * CFrame.new(-(gateW * 0.5 + 0.55), 0.14, 0), COL_KERB, Enum.Material.Concrete, 0)
	makeDeco(ym, "TepiSelokan_R", Vector3.new(0.30, 0.30, culvertSpan), culvertCf * CFrame.new(gateW * 0.5 + 0.55, 0.14, 0), COL_KERB, Enum.Material.Concrete, 0)
	culvertCount += 1

	-- 4) Stepping-Stone Path (BatuPijakan) from front gate to house front porch
	local stepCount = math.clamp(math.floor(frontDepth / 2.2), 2, 6)
	for s = 1, stepCount do
		local dist = 1.3 + (s - 1) * ((frontDepth - 1.6) / math.max(1, stepCount - 1))
		local zig = if s % 2 == 0 then 0.35 else -0.35
		makeDeco(ym, "BatuPijakan_" .. s, Vector3.new(1.85, 0.10, 1.25), gateCf * CFrame.new(zig, 0.05, dist), COL_STEP_STONE, Enum.Material.Sandstone, 0)
	end

	-- 5) Lush Tropical Front Yard Gardens (Planter Beds + Banana / Papaya Trees)
	local flowerCol = FLOWER_COLORS[(idx % #FLOWER_COLORS) + 1]
	local leftRoom = (frontSpan * 0.5) - (gateW * 0.5) - 1.5
	if leftRoom >= 3.2 then
		local pLen = math.clamp(leftRoom - 0.8, 3.0, 9.5)
		buildPlanterBed(ym, gateCf * CFrame.new(-(gateW * 0.5 + pLen * 0.5 + 0.9), 0, 1.5), pLen, flowerCol)
		buildPlanterBed(ym, gateCf * CFrame.new(gateW * 0.5 + pLen * 0.5 + 0.9, 0, 1.5), pLen, FLOWER_COLORS[((idx + 2) % #FLOWER_COLORS) + 1])

		-- Place banana or papaya tree in alternating front yard corners!
		local treeSide = if idx % 2 == 0 then -1 else 1
		local treePos = (gateCf * CFrame.new(treeSide * (gateW * 0.5 + math.min(leftRoom, 5.2)), 0.02, math.min(frontDepth * 0.58, 5.2))).Position
		if idx % 2 == 0 then
			buildBananaPlant(ym, treePos, (idx * 47) % 360)
		else
			buildPapayaPlant(ym, treePos, (idx * 63) % 360)
		end
	end

	-- 6) Living Front-Yard Props (varied across houses: porch seating, bicycle/scooter, gallon rack, clothesline, trash bin)
	if frontDepth >= 4.2 then
		local propSideA = if idx % 2 == 0 then 1 else -1
		local propSideB = -propSideA
		local offsetX = math.min(gateW * 0.5 + 3.2, frontSpan * 0.36)
		local porchZ = math.max(2.6, frontDepth - 2.4)

		-- Porch seating & coffee table on almost every yard with room
		if idx % 3 ~= 2 then
			local stoolCol = if idx % 2 == 0 then Color3.fromRGB(204, 52, 48) else Color3.fromRGB(42, 118, 178)
			buildPorchSeating(ym, gateCf * CFrame.new(propSideA * offsetX, 0, porchZ), stoolCol)
		else
			buildGallonRack(ym, gateCf * CFrame.new(propSideA * offsetX, 0, porchZ))
		end

		-- Parked bicycle or scooter or clothesline on opposite yard corner
		local vChoice = idx % 4
		local cornerCf = gateCf * CFrame.new(propSideB * offsetX, 0, math.max(2.8, frontDepth * 0.52)) * CFrame.Angles(0, math.rad(propSideB * 22), 0)
		if vChoice == 0 then
			buildCompactScooter(ym, cornerCf, scooterColors[(idx % #scooterColors) + 1])
		elseif vChoice == 1 then
			buildCompactBicycle(ym, cornerCf, scooterColors[((idx + 2) % #scooterColors) + 1])
		elseif vChoice == 2 then
			buildClothesline(ym, gateCf * CFrame.new(propSideB * offsetX, 0, math.max(3.2, frontDepth * 0.62)), idx)
		else
			buildGallonRack(ym, cornerCf)
		end
	end

	-- Classic kampung rubber/painted trash bin right outside gate beside culvert
	makeCyl(ym, "TongSampahRumah", 0.52, 1.35, gateCf * CFrame.new(-(gateW * 0.5 + 1.35), 0.72, -1.1), Color3.fromRGB(44, 46, 50), Enum.Material.SmoothPlastic, false)

	-- Special polish for RumahCS_Kenanga_1 & RumahCS_Masjid_1 (frame any blank gang-facing wall with timber pergola + climbing vine + planter!)
	if h.name == "RumahCS_Kenanga_1" or h.name == "RumahCS_Masjid_1" then
		local wallZ = math.max(3.0, frontDepth - 0.6)
		makeDeco(ym, "TrellisKayu_L", Vector3.new(0.26, 7.6, 0.26), gateCf * CFrame.new(-6.4, 3.85, wallZ), COL_WOOD, Enum.Material.Wood, 0)
		makeDeco(ym, "TrellisKayu_R", Vector3.new(0.26, 7.6, 0.26), gateCf * CFrame.new(6.4, 3.85, wallZ), COL_WOOD, Enum.Material.Wood, 0)
		makeDeco(ym, "TrellisAtap", Vector3.new(13.4, 0.26, 3.2), gateCf * CFrame.new(0, 7.75, wallZ - 1.2) * CFrame.Angles(math.rad(-8), 0, 0), COL_WOOD, Enum.Material.WoodPlanks, 0)
		makeDeco(ym, "RambatanBunga", Vector3.new(12.2, 0.45, 2.2), gateCf * CFrame.new(0, 8.05, wallZ - 1.2), Color3.fromRGB(62, 146, 56), Enum.Material.Grass, 0)
		makeDeco(ym, "BungaBougenvil", Vector3.new(3.6, 0.55, 1.4), gateCf * CFrame.new(-3.2, 8.22, wallZ - 1.4), Color3.fromRGB(224, 62, 118), Enum.Material.SmoothPlastic, 0)
		makeDeco(ym, "BungaBougenvil2", Vector3.new(3.2, 0.55, 1.4), gateCf * CFrame.new(3.4, 8.22, wallZ - 1.4), Color3.fromRGB(238, 128, 44), Enum.Material.SmoothPlastic, 0)
	end

	ym.Parent = batchTemp
	yardsProcessed += 1

	-- Parent & yield every 6 houses to keep Studio 100% responsive
	if yardsProcessed % 6 == 0 then
		for _, c in ipairs(batchTemp:GetChildren()) do
			c.Parent = yardsFolder
		end
		task.wait()
	end
end

for _, c in ipairs(batchTemp:GetChildren()) do
	c.Parent = yardsFolder
end
batchTemp:Destroy()
task.wait()

-- =========================================================================
-- STEP 3: FILL BARE GANG-SIDE GREEN STRIPS WITH COZY KAMPUNG POCKET GARDENS
--         (Specifically fixes bare grass pockets along Gg. Kenanga, Gg. Masjid,
--          Gg. Mawar & Gg. Cempaka seen in fase2_3_gang_warga.png!)
-- =========================================================================
local pocketsTemp = Instance.new("Folder")
pocketsTemp.Name = "TamanSudutGang"

local POCKET_GARDENS = {
	-- South edge of Gg. Kenanga (right across from RumahCS_Kenanga_1 & Plot_2!)
	{ name = "TamanGang_KenangaSelatan1", cx = 114, cz = 141.5, w = 24, d = 11.0, yaw = 180, hasAngkringan = true },
	{ name = "TamanGang_KenangaSelatan2", cx = 148, cz = 141.5, w = 22, d = 11.0, yaw = 180, hasAngkringan = false },
	-- Between Plot_2 (X<=96) and RumahCS_Kenanga_1 (X>=118) on North edge of Gg. Kenanga
	{ name = "KebunSela_KenangaUtara", cx = 105.5, cz = 171.5, w = 13.0, d = 18.0, yaw = 0, hasAngkringan = false },
	-- South edge of Gg. Masjid (west of sealed storefront)
	{ name = "TamanGang_MasjidSelatan1", cx = -86, cz = 136.5, w = 28, d = 14.0, yaw = 180, hasAngkringan = false },
	{ name = "TamanGang_MasjidSelatan2", cx = -134, cz = 136.5, w = 26, d = 14.0, yaw = 180, hasAngkringan = true },
	-- Between Plot_1 (X>=-96) and RumahCS_Masjid_1 (X<=-118)
	{ name = "KebunSela_MasjidUtara", cx = -105.5, cz = 171.5, w = 13.0, d = 18.0, yaw = 0, hasAngkringan = false },
	-- North edge of Gg. Mawar (east of SPBU / south of WarungTenda)
	{ name = "TamanGang_MawarUtara", cx = 74, cz = -139.5, w = 26, d = 12.0, yaw = 0, hasAngkringan = false },
	-- North edge of Gg. Cempaka (beside TamanWargaSelatan)
	{ name = "TamanGang_CempakaUtara", cx = -142, cz = -139.5, w = 22, d = 12.0, yaw = 0, hasAngkringan = false },
}

for pIdx, pg in ipairs(POCKET_GARDENS) do
	-- Check AABB clear of Plots, Landmarks, and Roads before placing
	local pBox: Box2D = { name = pg.name, x1 = pg.cx - pg.w * 0.5, x2 = pg.cx + pg.w * 0.5, z1 = pg.cz - pg.d * 0.5, z2 = pg.cz + pg.d * 0.5 }
	local blocked = false
	for _, ob in ipairs(obstacleBoxes) do
		if boxesOverlap(pBox, ob, 0.2) then
			blocked = true
			break
		end
	end
	if not blocked then
		local m = Instance.new("Model")
		m.Name = pg.name
		local cf = CFrame.new(pg.cx, 0.14, pg.cz) * CFrame.Angles(0, math.rad(pg.yaw), 0)
		-- Low cobblestone pocket plaza + bamboo/brick perimeter + banana/papaya + seating
		makePart(m, "AlasTamanSela", Vector3.new(pg.w, 0.22, pg.d), cf * CFrame.new(0, 0.01, 0), Color3.fromRGB(184, 174, 154), Enum.Material.Cobblestone, 0, true)
		makePart(m, "PagarBambuSela", Vector3.new(pg.w - 0.8, 1.55, 0.28), cf * CFrame.new(0, 0.88, pg.d * 0.5 - 0.4), COL_BAMBOO, Enum.Material.WoodPlanks, 0, true)
		buildPlanterBed(m, cf * CFrame.new(-pg.w * 0.25, 0, pg.d * 0.5 - 1.8), math.min(7.5, pg.w * 0.42), FLOWER_COLORS[(pIdx % #FLOWER_COLORS) + 1])
		buildBananaPlant(m, (cf * CFrame.new(pg.w * 0.30, 0.05, pg.d * 0.22)).Position, pIdx * 55)
		buildPapayaPlant(m, (cf * CFrame.new(-pg.w * 0.32, 0.05, -pg.d * 0.12)).Position, pIdx * 72)
		if pg.hasAngkringan then
			-- Cozy wooden kampung bench + small shaded stall bench for neighbors
			buildPorchSeating(m, cf * CFrame.new(0.5, 0, -pg.d * 0.15), Color3.fromRGB(46, 138, 86))
			buildYardLamp(m, (cf * CFrame.new(pg.w * 0.42, 1.55, -pg.d * 0.38)).Position, true)
		else
			buildCompactBicycle(m, cf * CFrame.new(pg.w * 0.18, 0, -pg.d * 0.20) * CFrame.Angles(0, math.rad(35), 0), Color3.fromRGB(52, 132, 168))
		end
		m.Parent = pocketsTemp
	end
end
pocketsTemp.Parent = polishRoot
task.wait()

-- =========================================================================
-- STEP 4: ORIGINAL COMEDIC KAMPUNG STREET FLYERS ACROSS GANG POLES & WALLS
-- =========================================================================
local flyersTemp = Instance.new("Folder")
flyersTemp.Name = "BrosurKampungLucu"

local COMEDIC_FLYERS = {
	{ title = "SEDOT LIMBAH & SUMUR BOR", sub = "PAK SLAMET • LANCAR JAYA 24 JAM!", bg = Color3.fromRGB(252, 236, 98), fg = Color3.fromRGB(172, 28, 24) },
	{ title = "LES CALISTUNG BU RINI", sub = "PAUD & SD • DIJAMIN CEPAT BACA!", bg = Color3.fromRGB(242, 249, 255), fg = Color3.fromRGB(24, 82, 152) },
	{ title = "SERVIS KOMPOR & KIPAS", sub = "PANGGILAN • GARANSI ADEM & NYALA!", bg = Color3.fromRGB(255, 222, 184), fg = Color3.fromRGB(68, 36, 18) },
	{ title = "TERIMA KATERING NASI KOTAK", sub = "BU YATI GG. KENANGA • SAMBAL MANTAP", bg = Color3.fromRGB(224, 248, 232), fg = Color3.fromRGB(22, 98, 54) },
	{ title = "DICARI KUCING BELANG OREN", sub = "GEMUK • SUKA TIDUR DEPAN LOKET", bg = Color3.fromRGB(255, 246, 224), fg = Color3.fromRGB(178, 68, 24) },
	{ title = "VERMAK JEANS & JAHIT KEBAYA", sub = "PAK KOSIM • RAPI SEHARI JADI!", bg = Color3.fromRGB(252, 228, 238), fg = Color3.fromRGB(148, 28, 76) },
}

-- Place freestanding kampung bulletin boards ("Papan Info & Brosur Gang") at 6 gang corners!
local FLYER_POST_SPOTS = {
	{ pos = Vector3.new(-24, 0.22, 147.8), yaw = 180 }, -- Gg. Masjid
	{ pos = Vector3.new(98, 0.22, 147.8),  yaw = 180 }, -- Gg. Kenanga (visible in fase2_3!)
	{ pos = Vector3.new(164.5, 0.22, 142), yaw = -90 }, -- Gg. Sawah
	{ pos = Vector3.new(98, 0.22, -147.8), yaw = 0 },   -- Gg. Mawar
	{ pos = Vector3.new(-98, 0.22, -147.8), yaw = 0 },  -- Gg. Cempaka
	{ pos = Vector3.new(-164.5, 0.22, 142), yaw = 90 }, -- Gg. Melati
}

for i, sp in ipairs(FLYER_POST_SPOTS) do
	local m = Instance.new("Model")
	m.Name = "PapanBrosurGang_" .. i
	local cf = CFrame.new(sp.pos) * CFrame.Angles(0, math.rad(sp.yaw), 0)
	makePart(m, "TiangL", Vector3.new(0.28, 6.2, 0.28), cf * CFrame.new(-2.1, 3.1, 0), COL_WOOD, Enum.Material.Wood, 0, true)
	makePart(m, "TiangR", Vector3.new(0.28, 6.2, 0.28), cf * CFrame.new(2.1, 3.1, 0), COL_WOOD, Enum.Material.Wood, 0, true)
	makePart(m, "AtapPapan", Vector3.new(5.2, 0.22, 1.4), cf * CFrame.new(0, 6.35, 0) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(168, 72, 46), Enum.Material.Slate, 0, false, false)
	makePart(m, "PapanKayu", Vector3.new(4.6, 3.0, 0.22), cf * CFrame.new(0, 4.4, 0), Color3.fromRGB(98, 68, 42), Enum.Material.WoodPlanks, 0, true)

	-- 3 skewed original flyers pinned onto each wooden board!
	for fSlot = 0, 2 do
		local fl = COMEDIC_FLYERS[((i + fSlot - 1) % #COMEDIC_FLYERS) + 1]
		local skew = math.rad((fSlot - 1) * 5.5)
		local fx = -1.42 + fSlot * 1.42
		local fy = 4.45 + ((fSlot == 1) and -0.12 or 0.14)
		local fp = makeDeco(m, "Brosur_" .. (fSlot + 1), Vector3.new(1.25, 1.65, 0.06), cf * CFrame.new(fx, fy, -0.15) * CFrame.Angles(0, 0, skew), fl.bg, Enum.Material.SmoothPlastic, 0)
		addSurfaceSign(fp, Enum.NormalId.Front, fl.title, fl.sub, fl.bg, fl.fg, fl.fg, nil)
	end
	m.Parent = flyersTemp
end
flyersTemp.Parent = polishRoot

-- =========================================================================
-- STEP 5: ORGANIC SEALED FUTURE-UPDATE STOREFRONT NEAR MAIN GANG (GG. MASJID)
--         "SEGERA BUKA: AGEN PAKET & KOPERASI WARGA"
-- =========================================================================
local store = Instance.new("Model")
store.Name = "RukoSegeraBuka_AgenPaket"
-- Placed at (-36, 0.22, +134) facing North (+Z) directly onto Gg. Masjid across from Plot_1!
local sCf = CFrame.new(-36, 0.22, 134) * CFrame.Angles(0, math.rad(180), 0)

-- Paved yard + concrete culvert bridging into Gg. Masjid (Z=150)
makePart(store, "PelataranRuko", Vector3.new(23.0, 0.26, 22.0), sCf * CFrame.new(0, -0.05, -1.0), Color3.fromRGB(184, 176, 160), Enum.Material.Concrete, 0, true)
makePart(store, "JembatanSelokanRuko", Vector3.new(12.0, 0.26, 4.6), sCf * CFrame.new(0, -0.07, -13.6), COL_CULVERT, Enum.Material.Concrete, 0, true)
-- Main shophouse structure (warm cream + teal + terracotta pitched roof, NOT a grey box!)
makePart(store, "LantaiRuko", Vector3.new(20.0, 0.55, 15.0), sCf * CFrame.new(0, 0.42, 1.5), Color3.fromRGB(224, 216, 200), Enum.Material.Marble, 0, true)
makePart(store, "BadanRuko", Vector3.new(19.2, 11.2, 13.8), sCf * CFrame.new(0, 6.25, 2.0), COL_CREAM, Enum.Material.Concrete, 0, true)
makePart(store, "LisBawahTeal", Vector3.new(19.5, 2.8, 14.1), sCf * CFrame.new(0, 2.05, 2.0), Color3.fromRGB(32, 116, 112), Enum.Material.Concrete, 0, true)
-- Front portico columns + sloped corrugated awning
for _, px in ipairs({ -9.2, 9.2 }) do
	makePart(store, "PilarRuko", Vector3.new(1.1, 10.6, 1.1), sCf * CFrame.new(px, 5.9, -5.4), COL_CREAM, Enum.Material.Concrete, 0, true)
	makePart(store, "BasisPilar", Vector3.new(1.3, 2.6, 1.3), sCf * CFrame.new(px, 1.9, -5.4), Color3.fromRGB(32, 116, 112), Enum.Material.Concrete, 0, true)
end
makePart(store, "KanopiRuko", Vector3.new(21.2, 0.38, 5.2), sCf * CFrame.new(0, 10.4, -6.2) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(204, 128, 36), Enum.Material.Metal, 0, true)
-- Stepped Indonesian terracotta roof
makePart(store, "AtapRuko1", Vector3.new(22.4, 0.95, 17.6), sCf * CFrame.new(0, 12.2, 1.8), Color3.fromRGB(174, 72, 46), Enum.Material.Slate, 0, true)
makePart(store, "AtapRuko2", Vector3.new(16.0, 2.2, 12.0), sCf * CFrame.new(0, 13.6, 2.0), Color3.fromRGB(158, 64, 40), Enum.Material.Slate, 0, true)

-- Sealed Corrugated Rolling-Door Shutter with horizontal slat ribs + padlock
makePart(store, "RollingDoorBase", Vector3.new(13.6, 8.2, 0.35), sCf * CFrame.new(0, 4.8, -5.0), Color3.fromRGB(122, 138, 148), Enum.Material.Metal, 0, true)
for r = 0, 6 do
	makeDeco(store, "SlatRolling_" .. r, Vector3.new(13.5, 0.14, 0.42), sCf * CFrame.new(0, 1.5 + r * 1.1, -5.06), Color3.fromRGB(92, 106, 116), Enum.Material.Metal, 0)
end
-- Padlock & wooden sawhorse barrier in front of sealed shutter
makeDeco(store, "GembokKuningan", Vector3.new(0.45, 0.55, 0.24), sCf * CFrame.new(0, 1.15, -5.32), Color3.fromRGB(218, 174, 48), Enum.Material.Metal, 0)
makePart(store, "BarikadeKayu", Vector3.new(7.4, 0.62, 0.24), sCf * CFrame.new(0, 2.2, -7.8), Color3.fromRGB(238, 194, 38), Enum.Material.WoodPlanks, 0, true)
makeDeco(store, "KakiBarikadeL", Vector3.new(0.28, 2.4, 1.2), sCf * CFrame.new(-3.0, 1.25, -7.8), COL_WOOD, Enum.Material.Wood, 0)
makeDeco(store, "KakiBarikadeR", Vector3.new(0.28, 2.4, 1.2), sCf * CFrame.new(3.0, 1.25, -7.8), COL_WOOD, Enum.Material.Wood, 0)
-- Stacked delivery cardboard crates & potted plant hinting at upcoming Agen Paket!
makeDeco(store, "KardusPaket1", Vector3.new(2.0, 1.4, 1.8), sCf * CFrame.new(-6.2, 1.35, -6.2), Color3.fromRGB(178, 138, 88), Enum.Material.Cardboard, 0)
makeDeco(store, "KardusPaket2", Vector3.new(1.5, 1.1, 1.4), sCf * CFrame.new(-6.0, 2.60, -6.1) * CFrame.Angles(0, math.rad(16), 0), Color3.fromRGB(186, 146, 94), Enum.Material.Cardboard, 0)
buildPlanterBed(store, sCf * CFrame.new(6.8, 0, -6.8), 3.6, Color3.fromRGB(238, 126, 48))

-- Prominent Fascia Sign + Hanging Banner: "SEGERA BUKA: AGEN PAKET & KOPERASI WARGA"
local topFascia = makeDeco(store, "PapanAtasSegeraBuka", Vector3.new(18.6, 2.8, 0.35), sCf * CFrame.new(0, 12.2, -6.8), Color3.fromRGB(28, 92, 86), Enum.Material.SmoothPlastic, 0)
addSurfaceSign(
	topFascia,
	Enum.NormalId.Front,
	"SEGERA BUKA: AGEN PAKET & KOPERASI WARGA",
	"KIRIM PAKET KAMPUNG • SIMPAN PINJAM • UPDATE BERIKUTNYA!",
	Color3.fromRGB(28, 92, 86),
	Color3.fromRGB(255, 248, 212),
	Color3.fromRGB(255, 224, 132),
	Color3.fromRGB(242, 198, 72)
)
local shutterBanner = makeDeco(store, "SpandukRollingDoor", Vector3.new(11.6, 3.2, 0.14), sCf * CFrame.new(0, 5.4, -5.32), Color3.fromRGB(214, 132, 34), Enum.Material.Fabric, 0)
addSurfaceSign(
	shutterBanner,
	Enum.NormalId.Front,
	"SEGERA BUKA!",
	"AGEN PAKET & KOPERASI WARGA RW 02 — NANTIKAN DI UPDATE!",
	Color3.fromRGB(198, 98, 28),
	Color3.fromRGB(255, 252, 236),
	Color3.fromRGB(255, 238, 168),
	Color3.fromRGB(255, 244, 206)
)
store.Parent = polishRoot

-- Final quick guardrail check on PolishingGangWarga
local strayScripts, yZero = 0, 0
for _, d in ipairs(polishRoot:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		strayScripts += 1
		d:Destroy()
	elseif d:IsA("BasePart") and math.abs(d.CFrame.UpVector.Y) > 0.95 then
		local topY = d.Position.Y + d.Size.Y * 0.5
		if math.abs(topY) < 0.015 then
			yZero += 1
		end
	end
end

return string.format(
	"01_YARDS_AND_CULVERTS DONE: Polished %d residential houses (%d culverts, fences, stepping stones, gardens, props, lamps), 6 gang ditch runs, pocket gardens, 6 comedic flyer boards, and RukoSegeraBuka_AgenPaket. Created %d BaseParts (strayScripts=%d, yZero=%d).",
	yardsProcessed,
	culvertCount,
	totalCreatedParts,
	strayScripts,
	yZero
)
