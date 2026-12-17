-- build_mega_kampung_02_roads_alun2.luau
-- Fase 2 Mega-Kampung (760x760 aktif + 1160x1160 sabuk cakrawala)
-- Langkah 2: Baseplate (topY = -0.08, NOL permukaan di y=0.00!), Lighting pagi Indonesia,
-- Alun-Alun & Bundaran Beringin (diam 48/84/96), Tugu Jam Kampung, Kolam Koi & Air Mancur,
-- 2 Rambu Arah Kayu, Halte Angkot, 3 Jalan Raya Utama, 6 Gang Warga + PortalGang, & Gang Penghubung Luar.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")

local cache = ServerStorage:FindFirstChild("_MegaCache")
assert(cache, "ServerStorage._MegaCache tidak ditemukan! Jalankan build_mega_kampung_01_cache.luau dulu.")

-- 1. Streaming & Baseplate (topY = -0.08 -> NOL z-fighting & NOL grid y=0.00)
Workspace.StreamingEnabled = true
Workspace.StreamingMinRadius = 128
Workspace.StreamingTargetRadius = 260

local baseplate = Workspace:FindFirstChild("Baseplate")
if not baseplate or not baseplate:IsA("BasePart") then
	baseplate = Instance.new("Part")
	baseplate.Name = "Baseplate"
	baseplate.Parent = Workspace
end
baseplate.Anchored = true
baseplate.Locked = true
baseplate.CanCollide = true
baseplate.Size = Vector3.new(1320, 4, 1320)
baseplate.CFrame = CFrame.new(0, -2.08, 0) -- topY = -0.08
baseplate.Material = Enum.Material.Grass
baseplate.Color = Color3.fromRGB(98, 146, 72)
baseplate.TopSurface = Enum.SurfaceType.Smooth
baseplate.BottomSurface = Enum.SurfaceType.Smooth

local spawnLoc = Workspace:FindFirstChild("SpawnLocation")
if spawnLoc and spawnLoc:IsA("SpawnLocation") then
	spawnLoc.Anchored = true
	spawnLoc.CanCollide = false
	spawnLoc.Transparency = 1
	spawnLoc.Size = Vector3.new(6, 0.24, 6)
	spawnLoc.CFrame = CFrame.new(-14.5, 0.44, 14.5)
	for _, c in ipairs(spawnLoc:GetChildren()) do
		if c:IsA("Decal") then
			c.Transparency = 1
		end
	end
end

-- 2. Lighting hangat pagi kampung Indonesia (anti washout!)
Lighting.ClockTime = 9.4
Lighting.Brightness = 2.2
Lighting.ColorShift_Top = Color3.fromRGB(16, 13, 8)
Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
Lighting.OutdoorAmbient = Color3.fromRGB(146, 148, 138)
Lighting.Ambient = Color3.fromRGB(114, 110, 102)
Lighting.EnvironmentDiffuseScale = 0.45
Lighting.EnvironmentSpecularScale = 0.35
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.25

-- Pastikan tepat 1 Sky & 1 Atmosphere (Density = 0.125, Haze = 0.32)
local skies, atmos = {}, {}
for _, c in ipairs(Lighting:GetChildren()) do
	if c:IsA("Sky") then
		table.insert(skies, c)
	elseif c:IsA("Atmosphere") then
		table.insert(atmos, c)
	end
end
for i = 2, #skies do
	skies[i]:Destroy()
end
for i = 2, #atmos do
	atmos[i]:Destroy()
end
local sky = skies[1] or Instance.new("Sky")
sky.Name = "KampungSky"
sky.Parent = Lighting

local atmo = atmos[1] or Instance.new("Atmosphere")
atmo.Name = "KampungAtmosphere"
atmo.Density = 0.125
atmo.Haze = 0.32
atmo.Offset = 0.22
atmo.Color = Color3.fromRGB(224, 214, 194)
atmo.Decay = Color3.fromRGB(186, 174, 152)
atmo.Glare = 0.12
atmo.Parent = Lighting

-- 3. Reset Workspace.Map.Environment secara bersih
local mapFolder = Workspace:FindFirstChild("Map")
if not mapFolder then
	mapFolder = Instance.new("Folder")
	mapFolder.Name = "Map"
	mapFolder.Parent = Workspace
end

local bundaranSpawn = mapFolder:FindFirstChild("BundaranSpawn")
if not bundaranSpawn or not bundaranSpawn:IsA("BasePart") then
	bundaranSpawn = Instance.new("Part")
	bundaranSpawn.Name = "BundaranSpawn"
	bundaranSpawn.Parent = mapFolder
end
bundaranSpawn.Anchored = true
bundaranSpawn.CanCollide = false
bundaranSpawn.CanQuery = false
bundaranSpawn.Transparency = 1
bundaranSpawn.Size = Vector3.new(6, 0.4, 6)
bundaranSpawn.CFrame = CFrame.new(0, 0.45, 0)

local exchangePoint = mapFolder:FindFirstChild("ExchangePoint")
if not exchangePoint or not exchangePoint:IsA("BasePart") then
	exchangePoint = Instance.new("Part")
	exchangePoint.Name = "ExchangePoint"
	exchangePoint.Parent = mapFolder
end
exchangePoint.Anchored = true
exchangePoint.CanCollide = false
exchangePoint.Transparency = 1
exchangePoint.Size = Vector3.new(6, 1, 6)
exchangePoint.CFrame = CFrame.new(52, 0.65, 76)

local oldEnv = mapFolder:FindFirstChild("Environment")
if oldEnv then
	oldEnv:Destroy()
end
task.wait()

local env = Instance.new("Folder")
env.Name = "Environment"
env.Parent = mapFolder

local subNames = {
	"RoadsAndGangs",
	"LandmarksKampung",
	"SungaiSawahDanGapura",
	"RumahWarga",
	"TiangDanKabel",
	"PropertiHidup",
	"PepohonanKampung",
	"HorizonPerbukitan",
	"PerimeterBarriers",
	"WargaAmbient",
}
for _, n in ipairs(subNames) do
	local f = Instance.new("Folder")
	f.Name = n
	f.Parent = env
end

-- Helpers (semua dibangun detached dulu lalu diparent sekaligus)
local function makePart(parent, name, size, cf, color, material, shape, canCollide)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = if canCollide == nil then true else canCollide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeCyl(parent, name, radius, height, centerPos, color, material, canCollide)
	local cf = CFrame.new(centerPos) * CFrame.Angles(0, 0, math.rad(90))
	return makePart(parent, name, Vector3.new(height, radius * 2, radius * 2), cf, color, material, Enum.PartType.Cylinder, canCollide)
end

local function addSurfaceText(part, face, text, bgColor, textColor, subText)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SignGui"
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0.2
	sg.Parent = part

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = bgColor
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Title"
	lbl.Size = if subText then UDim2.new(0.94, 0, 0.56, 0) else UDim2.new(0.94, 0, 0.84, 0)
	lbl.Position = UDim2.new(0.03, 0, if subText then 0.08 else 0.08, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = textColor
	lbl.Text = text
	lbl.AutoLocalize = false
	lbl.Parent = bg

	if subText then
		local sub = Instance.new("TextLabel")
		sub.Name = "Subtitle"
		sub.Size = UDim2.new(0.92, 0, 0.30, 0)
		sub.Position = UDim2.new(0.04, 0, 0.64, 0)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(252, 238, 188)
		sub.Text = subText
		sub.AutoLocalize = false
		sub.Parent = bg
	end
end

local function placeCachedModel(templateName, parent, targetPos, yawDeg, scaleOpt, newName)
	local src = cache:FindFirstChild(templateName)
	if not src then
		return nil
	end
	local clone = src:Clone()
	clone.Name = newName or templateName
	if scaleOpt and scaleOpt ~= 1 then
		clone:ScaleTo(scaleOpt)
	end
	clone:PivotTo(CFrame.Angles(0, math.rad(yawDeg or 0), 0))
	local cf, sz = clone:GetBoundingBox()
	local bottomCenter = Vector3.new(cf.Position.X, cf.Position.Y - sz.Y * 0.5, cf.Position.Z)
	clone:PivotTo(clone:GetPivot() + (targetPos - bottomCenter))
	clone.Parent = parent
	return clone
end

local roadsTemp = Instance.new("Folder")
roadsTemp.Name = "RoadsTemp"

-- Colors & Materials
local COL_ASPHALT = Color3.fromRGB(58, 60, 66)
local COL_MARK = Color3.fromRGB(240, 236, 224)
local COL_SIDEWALK = Color3.fromRGB(192, 174, 152)
local COL_COBBLE = Color3.fromRGB(174, 158, 138)
local COL_PROMENADE = Color3.fromRGB(198, 176, 146)
local COL_SELOKAN = Color3.fromRGB(122, 126, 128)
local COL_SELOKAN_WATER = Color3.fromRGB(68, 112, 102)
local COL_BRICK = Color3.fromRGB(186, 102, 74)
local COL_CREAM = Color3.fromRGB(246, 238, 220)
local COL_WOOD = Color3.fromRGB(124, 82, 48)
local COL_GREEN = Color3.fromRGB(24, 126, 74)
local COL_TERRACOTTA = Color3.fromRGB(184, 78, 48)

-- =========================================================================
-- A. ALUN-ALUN & BUNDARAN BERINGIN (center 0, 0, 0)
-- =========================================================================
-- Outer pedestrian promenade ring (radius 48, topY = 0.24)
makeCyl(roadsTemp, "BundaranPromenadeBase", 48.0, 0.28, Vector3.new(0, 0.10, 0), COL_PROMENADE, Enum.Material.Cobblestone, true)
-- Circular asphalt roundabout (outer diam 84 -> radius 42, topY = 0.26 -> slight curb step)
-- Wait: asphalt should be LOWER than promenade (0.18) and central plaza (0.30)!
-- So build promenade as 16 ring segments at radius 45.2 (width 5.6, topY = 0.26), and asphalt disc diam 84 at topY = 0.18!
roadsTemp:FindFirstChild("BundaranPromenadeBase"):Destroy()

makeCyl(roadsTemp, "BundaranAsphaltRing", 42.5, 0.24, Vector3.new(0, 0.06, 0), COL_ASPHALT, Enum.Material.Asphalt, true)
-- White dashed lane ring around roundabout (radius 33)
for i = 0, 23 do
	local a = math.rad(i * 15)
	local p = Vector3.new(math.cos(a) * 33, 0.195, math.sin(a) * 33)
	makePart(roadsTemp, "RoundaboutDash", Vector3.new(0.55, 0.03, 3.8), CFrame.new(p) * CFrame.Angles(0, -a, 0), COL_MARK, Enum.Material.SmoothPlastic, nil, false)
end

-- Outer pedestrian promenade around roundabout (radius 42.5..48.5, 16 octagonal-ring paved segments, topY = 0.26)
for i = 0, 15 do
	local a = math.rad(i * 22.5 + 11.25)
	local r = 45.4
	local p = Vector3.new(math.cos(a) * r, 0.12, math.sin(a) * r)
	-- Leave openings where the N-S boulevard enters at X=0, Z=±45
	if not (math.abs(p.X) < 11 and math.abs(p.Z) > 36) then
		makePart(roadsTemp, "AlunPromenadeSeg", Vector3.new(6.2, 0.28, 18.8), CFrame.new(p) * CFrame.Angles(0, -a, 0), COL_PROMENADE, Enum.Material.Cobblestone, nil, true)
	end
end

-- Central BundaranCobblePlaza (diam 48 -> radius 24, topY = 0.30)
makeCyl(roadsTemp, "BundaranCobblePlaza", 24.0, 0.32, Vector3.new(0, 0.14, 0), COL_COBBLE, Enum.Material.Cobblestone, true)
-- Inner sandstone motif ring (diam 32, topY = 0.33)
makeCyl(roadsTemp, "BundaranInnerCircle", 15.8, 0.06, Vector3.new(0, 0.30, 0), Color3.fromRGB(216, 198, 166), Enum.Material.Sandstone, true)

-- Black-white kanstin curb segments around Bundaran perimeter (radius 24.0)
for i = 0, 23 do
	local a = math.rad(i * 15)
	local p = Vector3.new(math.cos(a) * 23.85, 0.32, math.sin(a) * 23.85)
	local col = if i % 2 == 0 then Color3.fromRGB(242, 240, 234) else Color3.fromRGB(48, 50, 54)
	makePart(roadsTemp, "KanstinBundaran", Vector3.new(0.65, 0.20, 6.2), CFrame.new(p) * CFrame.Angles(0, -a, 0), col, Enum.Material.Concrete, nil, true)
end

-- Central Planter + Giant Banyan Tree
local beringinModel = Instance.new("Model")
beringinModel.Name = "TamanBeringinTengah"
makeCyl(beringinModel, "PlanterBata", 6.0, 1.35, Vector3.new(0, 0.975, 0), COL_BRICK, Enum.Material.Brick, true)
makeCyl(beringinModel, "PlanterBibir", 6.3, 0.24, Vector3.new(0, 1.70, 0), COL_CREAM, Enum.Material.Concrete, true)
makeCyl(beringinModel, "PlanterTanah", 5.4, 0.20, Vector3.new(0, 1.62, 0), Color3.fromRGB(88, 66, 46), Enum.Material.Ground, true)
placeCachedModel("BeringinTemplate", beringinModel, Vector3.new(0, 1.55, 0), 25, 1.25, "PohonBeringinAgung")
for idx, off in ipairs({ Vector3.new(-3.4, 1.65, 2.8), Vector3.new(3.4, 1.65, -2.8), Vector3.new(3.2, 1.65, 3.0), Vector3.new(-3.2, 1.65, -3.0) }) do
	placeCachedModel("BungaKecilTemplate", beringinModel, off, idx * 70, 0.72, "BungaBeringin_" .. idx)
end
beringinModel.Parent = roadsTemp

-- TUGU JAM KAMPUNG (Village Clock Tower) at (0, 0.30, +11.8)
local tugu = Instance.new("Model")
tugu.Name = "TuguJamKampung"
local tz = 11.8
makePart(tugu, "Plinth1", Vector3.new(6.2, 0.55, 6.2), CFrame.new(0, 0.575, tz), Color3.fromRGB(142, 138, 130), Enum.Material.Cobblestone, nil, true)
makePart(tugu, "Plinth2", Vector3.new(5.0, 0.65, 5.0), CFrame.new(0, 1.175, tz), COL_BRICK, Enum.Material.Brick, nil, true)
makePart(tugu, "Pedestal", Vector3.new(3.8, 3.2, 3.8), CFrame.new(0, 3.10, tz), COL_CREAM, Enum.Material.Concrete, nil, true)
makePart(tugu, "PedestalBand", Vector3.new(4.1, 0.36, 4.1), CFrame.new(0, 4.78, tz), COL_TERRACOTTA, Enum.Material.Brick, nil, true)
makePart(tugu, "Shaft", Vector3.new(2.9, 9.2, 2.9), CFrame.new(0, 9.55, tz), COL_CREAM, Enum.Material.SmoothPlastic, nil, true)
-- Corner pilasters
for _, sx in ipairs({ -1.45, 1.45 }) do
	for _, sz in ipairs({ -1.45, 1.45 }) do
		makePart(tugu, "Pilaster", Vector3.new(0.45, 9.4, 0.45), CFrame.new(sx, 9.55, tz + sz), COL_GREEN, Enum.Material.Concrete, nil, true)
	end
end
-- Brass heritage plaque facing South & North
local plaqueS = makePart(tugu, "PlakatTuguS", Vector3.new(2.6, 1.3, 0.14), CFrame.new(0, 3.1, tz - 1.96), Color3.fromRGB(64, 48, 24), Enum.Material.Metal, nil, false)
addSurfaceText(plaqueS, Enum.NormalId.Front, "TUGU JAM KAMPUNG", Color3.fromRGB(36, 54, 42), Color3.fromRGB(255, 224, 132), "ALUN-ALUN HARAPAN RW 02")
local plaqueN = makePart(tugu, "PlakatTuguN", Vector3.new(2.6, 1.3, 0.14), CFrame.new(0, 3.1, tz + 1.96), Color3.fromRGB(64, 48, 24), Enum.Material.Metal, nil, false)
addSurfaceText(plaqueN, Enum.NormalId.Back, "TUGU JAM KAMPUNG", Color3.fromRGB(36, 54, 42), Color3.fromRGB(255, 224, 132), "ALUN-ALUN HARAPAN RW 02")

-- Clock housing cube at Y = 15.8
makePart(tugu, "ClockHouseCornice", Vector3.new(4.3, 0.42, 4.3), CFrame.new(0, 14.32, tz), COL_TERRACOTTA, Enum.Material.Concrete, nil, true)
local clockBox = makePart(tugu, "ClockBox", Vector3.new(3.7, 3.6, 3.7), CFrame.new(0, 16.30, tz), Color3.fromRGB(248, 242, 224), Enum.Material.SmoothPlastic, nil, true)
local clockFaces = {
	{ Enum.NormalId.Front, Vector3.new(0, 16.3, tz - 1.90), Vector3.new(2.8, 2.8, 0.12) },
	{ Enum.NormalId.Back, Vector3.new(0, 16.3, tz + 1.90), Vector3.new(2.8, 2.8, 0.12) },
	{ Enum.NormalId.Right, Vector3.new(1.90, 16.3, tz), Vector3.new(0.12, 2.8, 2.8) },
	{ Enum.NormalId.Left, Vector3.new(-1.90, 16.3, tz), Vector3.new(0.12, 2.8, 2.8) },
}
for idx, cfInfo in ipairs(clockFaces) do
	local dial = makePart(tugu, "ClockDial_" .. idx, cfInfo[3], CFrame.new(cfInfo[2]), Color3.fromRGB(255, 250, 236), Enum.Material.SmoothPlastic, nil, false)
	local sg = Instance.new("SurfaceGui")
	sg.Face = cfInfo[1]
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.1
	sg.Parent = dial
	local ring = Instance.new("Frame")
	ring.Size = UDim2.fromScale(0.92, 0.92)
	ring.Position = UDim2.fromScale(0.04, 0.04)
	ring.BackgroundColor3 = Color3.fromRGB(254, 249, 232)
	ring.Parent = sg
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(36, 48, 40)
	stroke.Thickness = 5
	stroke.Parent = ring
	local timeTxt = Instance.new("TextLabel")
	timeTxt.Size = UDim2.fromScale(0.84, 0.56)
	timeTxt.Position = UDim2.fromScale(0.08, 0.22)
	timeTxt.BackgroundTransparency = 1
	timeTxt.Font = Enum.Font.GothamBlack
	timeTxt.TextScaled = true
	timeTxt.TextColor3 = Color3.fromRGB(30, 44, 36)
	timeTxt.Text = "09:25"
	timeTxt.AutoLocalize = false
	timeTxt.Parent = ring
end
-- Javanese Limasan tiered roof cap
makePart(tugu, "RoofEave1", Vector3.new(5.4, 0.5, 5.4), CFrame.new(0, 18.35, tz), COL_TERRACOTTA, Enum.Material.Slate, nil, true)
makePart(tugu, "RoofTier2", Vector3.new(4.1, 0.9, 4.1), CFrame.new(0, 19.05, tz), Color3.fromRGB(168, 68, 42), Enum.Material.Slate, nil, true)
makePart(tugu, "RoofTier3", Vector3.new(2.5, 1.0, 2.5), CFrame.new(0, 20.0, tz), COL_TERRACOTTA, Enum.Material.Slate, nil, true)
makePart(tugu, "FinialBase", Vector3.new(0.9, 0.7, 0.9), CFrame.new(0, 20.85, tz), Color3.fromRGB(218, 174, 58), Enum.Material.Metal, nil, true)
makePart(tugu, "FinialSpire", Vector3.new(0.32, 2.0, 0.32), CFrame.new(0, 22.15, tz), Color3.fromRGB(228, 184, 68), Enum.Material.Metal, nil, false)
tugu.Parent = roadsTemp

-- KOLAM KOI & AIR MANCUR TAMAN at (0, 0.30, -11.8)
local kolam = Instance.new("Model")
kolam.Name = "KolamKoiAlunAlun"
local kz = -11.8
makeCyl(kolam, "BibirKolamBatu", 5.4, 1.05, Vector3.new(0, 0.82, kz), Color3.fromRGB(134, 130, 122), Enum.Material.Cobblestone, true)
makeCyl(kolam, "DasarKolam", 4.6, 0.25, Vector3.new(0, 0.55, kz), Color3.fromRGB(48, 86, 84), Enum.Material.Slate, true)
local water = makeCyl(kolam, "AirKolamKoi", 4.65, 0.32, Vector3.new(0, 0.94, kz), Color3.fromRGB(64, 156, 152), Enum.Material.Glass, false)
water.Transparency = 0.28
-- Koi fish & lily pads
local koiSpecs = {
	{ Vector3.new(-2.4, 1.04, kz - 1.2), 35, Color3.fromRGB(242, 112, 34) },
	{ Vector3.new(2.2, 1.04, kz + 1.5), -110, Color3.fromRGB(248, 240, 226) },
	{ Vector3.new(-1.8, 1.04, kz + 2.2), 140, Color3.fromRGB(234, 72, 36) },
	{ Vector3.new(2.6, 1.04, kz - 1.6), -40, Color3.fromRGB(246, 158, 38) },
}
for i, ks in ipairs(koiSpecs) do
	makePart(kolam, "IkanKoi_" .. i, Vector3.new(0.45, 0.16, 1.25), CFrame.new(ks[1]) * CFrame.Angles(0, math.rad(ks[2]), 0), ks[3], Enum.Material.SmoothPlastic, nil, false)
end
for i, lp in ipairs({ Vector3.new(-3.2, 1.12, kz + 0.5), Vector3.new(3.1, 1.12, kz + 0.2), Vector3.new(0.4, 1.12, kz - 3.2) }) do
	makeCyl(kolam, "DaunTeratai_" .. i, 0.85, 0.08, lp, Color3.fromRGB(58, 138, 66), Enum.Material.Grass, false)
end
-- Tiered stone fountain centerpiece (clean & guaranteed part-light)
makeCyl(kolam, "FountainBase", 1.5, 1.1, Vector3.new(0, 1.25, kz), COL_CREAM, Enum.Material.Concrete, true)
makeCyl(kolam, "FountainBowl1", 2.2, 0.38, Vector3.new(0, 2.0, kz), Color3.fromRGB(232, 224, 206), Enum.Material.Concrete, true)
makeCyl(kolam, "FountainWater1", 1.9, 0.12, Vector3.new(0, 2.18, kz), Color3.fromRGB(118, 206, 214), Enum.Material.Glass, false)
makeCyl(kolam, "FountainStem", 0.55, 1.6, Vector3.new(0, 2.85, kz), COL_CREAM, Enum.Material.Concrete, true)
makeCyl(kolam, "FountainBowl2", 1.25, 0.30, Vector3.new(0, 3.65, kz), Color3.fromRGB(232, 224, 206), Enum.Material.Concrete, true)
local spout = makeCyl(kolam, "FountainSpout", 0.24, 1.1, Vector3.new(0, 4.30, kz), Color3.fromRGB(168, 232, 240), Enum.Material.Glass, false)
spout.Transparency = 0.22
kolam.Parent = roadsTemp

-- Benches, Pots, Trash & Flagpole on Alun-Alun (keeping radius 18..22 open!)
local benchSpots = {
	{ Vector3.new(-13.8, 0.30, 5.2), 90 },
	{ Vector3.new(13.8, 0.30, 5.2), -90 },
	{ Vector3.new(-13.8, 0.30, -5.2), 90 },
	{ Vector3.new(13.8, 0.30, -5.2), -90 },
}
for i, bs in ipairs(benchSpots) do
	placeCachedModel("BangkuTamanTemplate", roadsTemp, bs[1], bs[2], 1.0, "BangkuAlunAlun_" .. i)
end
for i, ps in ipairs({ Vector3.new(-9.5, 0.30, 9.5), Vector3.new(9.5, 0.30, 9.5), Vector3.new(-9.5, 0.30, -9.5), Vector3.new(9.5, 0.30, -9.5) }) do
	placeCachedModel("PotTamanTemplate", roadsTemp, ps, i * 45, 0.9, "PotAlunAlun_" .. i)
end
placeCachedModel("TongSampahTemplate", roadsTemp, Vector3.new(16.2, 0.30, 9.2), 0, 1.0, "TongSampahAlun_1")
placeCachedModel("TongSampahTemplate", roadsTemp, Vector3.new(-16.2, 0.30, -9.2), 180, 1.0, "TongSampahAlun_2")

-- Tiang Bendera Merah Putih at (-10.5, 0.30, +11.8)
local flagM = Instance.new("Model")
flagM.Name = "TiangBenderaAlunAlun"
makePart(flagM, "AlasBendera", Vector3.new(2.2, 0.55, 2.2), CFrame.new(-10.5, 0.575, 11.8), COL_CREAM, Enum.Material.Concrete, nil, true)
makeCyl(flagM, "TiangBesi", 0.16, 17.0, Vector3.new(-10.5, 9.3, 11.8), Color3.fromRGB(232, 234, 236), Enum.Material.Metal, true)
makePart(flagM, "BenderaMerah", Vector3.new(3.6, 1.15, 0.10), CFrame.new(-8.65, 16.8, 11.8), Color3.fromRGB(214, 34, 34), Enum.Material.Fabric, nil, false)
makePart(flagM, "BenderaPutih", Vector3.new(3.6, 1.15, 0.10), CFrame.new(-8.65, 15.65, 11.8), Color3.fromRGB(248, 248, 246), Enum.Material.Fabric, nil, false)
flagM.Parent = roadsTemp

-- 2 LARGE MULTI-ARM WOODEN DIRECTIONAL SIGNPOSTS (Rambu Arah Kayu)
local function buildRambuArah(name, pos, arms)
	local m = Instance.new("Model")
	m.Name = name
	makePart(m, "AlasRambu", Vector3.new(1.8, 0.55, 1.8), CFrame.new(pos.X, pos.Y + 0.275, pos.Z), Color3.fromRGB(140, 134, 124), Enum.Material.Concrete, nil, true)
	makePart(m, "TiangKayu", Vector3.new(0.65, 11.2, 0.65), CFrame.new(pos.X, pos.Y + 5.85, pos.Z), COL_WOOD, Enum.Material.WoodPlanks, nil, true)
	makePart(m, "TopiTiang", Vector3.new(1.1, 0.35, 1.1), CFrame.new(pos.X, pos.Y + 11.55, pos.Z), COL_TERRACOTTA, Enum.Material.Wood, nil, false)
	for i, arm in ipairs(arms) do
		local y = pos.Y + 10.2 - (i - 1) * 1.45
		local yaw = math.rad(arm.yaw)
		local offset = CFrame.new(pos.X, y, pos.Z) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -2.1)
		local plank = makePart(m, "PapanArah_" .. i, Vector3.new(0.24, 1.05, 4.6), offset, arm.color or Color3.fromRGB(82, 54, 32), Enum.Material.WoodPlanks, nil, false)
		addSurfaceText(plank, Enum.NormalId.Right, arm.text, arm.bg or Color3.fromRGB(64, 44, 28), Color3.fromRGB(255, 248, 224))
		addSurfaceText(plank, Enum.NormalId.Left, arm.text, arm.bg or Color3.fromRGB(64, 44, 28), Color3.fromRGB(255, 248, 224))
	end
	m.Parent = roadsTemp
end

buildRambuArah("RambuArahKayu_UtaraBarat", Vector3.new(-16.5, 0.30, 14.5), {
	{ text = "GG. MASJID & MUSHOLLA AGUNG →", yaw = 145, bg = Color3.fromRGB(28, 108, 66) },
	{ text = "PASAR & BANK TUKAR UANG →", yaw = -140, bg = Color3.fromRGB(168, 92, 26) },
	{ text = "LAP. TENIS & TAMAN JOGGING →", yaw = 100, bg = Color3.fromRGB(36, 98, 152) },
	{ text = "GG. MELATI & BALAI DESA →", yaw = 55, bg = Color3.fromRGB(122, 58, 148) },
	{ text = "GG. KENANGA & LOKET #2 →", yaw = -165, bg = Color3.fromRGB(48, 86, 134) },
})

buildRambuArah("RambuArahKayu_SelatanTimur", Vector3.new(16.5, 0.30, -14.5), {
	{ text = "GG. SAWAH, SUNGAI & SAWAH →", yaw = -90, bg = Color3.fromRGB(162, 62, 42) },
	{ text = "GG. MAWAR & LOKET #4 →", yaw = -25, bg = Color3.fromRGB(172, 118, 24) },
	{ text = "GG. CEMPAKA & SD NEGERI →", yaw = 30, bg = Color3.fromRGB(176, 82, 32) },
	{ text = "WARUNG BU TINI & PASAR →", yaw = -155, bg = Color3.fromRGB(32, 116, 72) },
	{ text = "LAP. BULUTANGKIS WARGA →", yaw = -120, bg = Color3.fromRGB(38, 102, 156) },
})

-- HALTE ANGKOT ALUN-ALUN at (+32, 0.26, +34) facing Bundaran
local halte = Instance.new("Model")
halte.Name = "HalteAngkot_AlunAlun"
local hCf = CFrame.new(33.5, 0.26, 33.5) * CFrame.Angles(0, math.rad(-135), 0)
makePart(halte, "LantaiHalte", Vector3.new(14.0, 0.36, 6.2), hCf * CFrame.new(0, 0.18, 0), Color3.fromRGB(174, 170, 162), Enum.Material.Concrete, nil, true)
makePart(halte, "DindingBelakang", Vector3.new(13.2, 6.2, 0.45), hCf * CFrame.new(0, 3.45, 2.6), COL_CREAM, Enum.Material.Concrete, nil, true)
makePart(halte, "LisHijauHalte", Vector3.new(13.4, 1.4, 0.52), hCf * CFrame.new(0, 1.05, 2.58), COL_GREEN, Enum.Material.SmoothPlastic, nil, true)
for _, px in ipairs({ -6.2, 0, 6.2 }) do
	makePart(halte, "TiangHalte", Vector3.new(0.45, 7.2, 0.45), hCf * CFrame.new(px, 3.95, -2.5), Color3.fromRGB(54, 62, 68), Enum.Material.Metal, nil, true)
	makePart(halte, "TiangHalteB", Vector3.new(0.45, 7.4, 0.45), hCf * CFrame.new(px, 4.05, 2.5), Color3.fromRGB(54, 62, 68), Enum.Material.Metal, nil, true)
end
makePart(halte, "AtapHalte", Vector3.new(15.2, 0.42, 7.6), hCf * CFrame.new(0, 7.75, 0) * CFrame.Angles(math.rad(-7), 0, 0), COL_GREEN, Enum.Material.Metal, nil, true)
makePart(halte, "BangkuHalte", Vector3.new(10.8, 0.36, 1.5), hCf * CFrame.new(0, 1.65, 1.3), COL_WOOD, Enum.Material.WoodPlanks, nil, true)
local hSign = makePart(halte, "PapanHalte", Vector3.new(11.6, 1.45, 0.3), hCf * CFrame.new(0, 8.65, -2.75), COL_GREEN, Enum.Material.SmoothPlastic, nil, false)
addSurfaceText(hSign, Enum.NormalId.Front, "HALTE ANGKOT ALUN-ALUN", COL_GREEN, Color3.fromRGB(255, 250, 232), "JURUSAN PASAR RAKYAT • BALAI DESA • KOTA")
halte.Parent = roadsTemp

-- =========================================================================
-- B. 3 MAIN BOULEVARDS + SIDEWALKS + SELOKAN + ZEBRA CROSSINGS
-- =========================================================================
local function buildRoadSegment(name, x1, x2, z1, z2, widthAxis)
	local cx = (x1 + x2) * 0.5
	local cz = (z1 + z2) * 0.5
	local sx = math.abs(x2 - x1)
	local sz = math.abs(z2 - z1)
	if sx < 0.5 or sz < 0.5 then return end
	makePart(roadsTemp, name, Vector3.new(sx, 0.24, sz), CFrame.new(cx, 0.06, cz), COL_ASPHALT, Enum.Material.Asphalt, nil, true)
	-- Dashed center line
	if widthAxis == "NS" then
		for z = math.min(z1, z2) + 6, math.max(z1, z2) - 6, 14 do
			makePart(roadsTemp, "MarkaNS", Vector3.new(0.55, 0.03, 6.2), CFrame.new(cx, 0.195, z), COL_MARK, Enum.Material.SmoothPlastic, nil, false)
		end
	else
		for x = math.min(x1, x2) + 6, math.max(x1, x2) - 6, 14 do
			makePart(roadsTemp, "MarkaEW", Vector3.new(6.2, 0.03, 0.55), CFrame.new(x, 0.195, cz), COL_MARK, Enum.Material.SmoothPlastic, nil, false)
		end
	end
end

local function buildSidewalkWithSelokan(name, x1, x2, z1, z2, selokanDir)
	local cx = (x1 + x2) * 0.5
	local cz = (z1 + z2) * 0.5
	local sx = math.abs(x2 - x1)
	local sz = math.abs(z2 - z1)
	if sx < 0.5 or sz < 0.5 then return end
	makePart(roadsTemp, name, Vector3.new(sx, 0.34, sz), CFrame.new(cx, 0.11, cz), COL_SIDEWALK, Enum.Material.Brick, nil, true)
	-- Concrete selokan outside sidewalk
	if selokanDir == "X-" then
		makePart(roadsTemp, name .. "_Selokan", Vector3.new(1.5, 0.22, sz), CFrame.new(x1 - 0.85, 0.05, cz), COL_SELOKAN, Enum.Material.Concrete, nil, true)
		makePart(roadsTemp, name .. "_AirSelokan", Vector3.new(0.9, 0.14, sz), CFrame.new(x1 - 0.85, 0.11, cz), COL_SELOKAN_WATER, Enum.Material.SmoothPlastic, nil, false)
	elseif selokanDir == "X+" then
		makePart(roadsTemp, name .. "_Selokan", Vector3.new(1.5, 0.22, sz), CFrame.new(x2 + 0.85, 0.05, cz), COL_SELOKAN, Enum.Material.Concrete, nil, true)
		makePart(roadsTemp, name .. "_AirSelokan", Vector3.new(0.9, 0.14, sz), CFrame.new(x2 + 0.85, 0.11, cz), COL_SELOKAN_WATER, Enum.Material.SmoothPlastic, nil, false)
	elseif selokanDir == "Z-" then
		makePart(roadsTemp, name .. "_Selokan", Vector3.new(sx, 0.22, 1.5), CFrame.new(cx, 0.05, z1 - 0.85), COL_SELOKAN, Enum.Material.Concrete, nil, true)
		makePart(roadsTemp, name .. "_AirSelokan", Vector3.new(sx, 0.14, 0.9), CFrame.new(cx, 0.11, z1 - 0.85), COL_SELOKAN_WATER, Enum.Material.SmoothPlastic, nil, false)
	elseif selokanDir == "Z+" then
		makePart(roadsTemp, name .. "_Selokan", Vector3.new(sx, 0.22, 1.5), CFrame.new(cx, 0.05, z2 + 0.85), COL_SELOKAN, Enum.Material.Concrete, nil, true)
		makePart(roadsTemp, name .. "_AirSelokan", Vector3.new(sx, 0.14, 0.9), CFrame.new(cx, 0.11, z2 + 0.85), COL_SELOKAN_WATER, Enum.Material.SmoothPlastic, nil, false)
	end
end

-- 1) JalanRaya_UtaraSelatan: X = 0 (width 22 -> X=-11..+11), Z = -375..+375
buildRoadSegment("JalanRaya_Utara", -11, 11, 41, 375, "NS")
buildRoadSegment("JalanRaya_Selatan", -11, 11, -375, -41, "NS")
-- Sidewalks along JalanRaya_UtaraSelatan (X = -16..-11 and +11..+16, broken cleanly at E-W roads & gangs)
local nsBreaks = { { 63.5, 149 }, { 161, 259 }, { 271, 372 }, { -149, -63.5 }, { -259, -161 }, { -372, -271 } }
for idx, seg in ipairs(nsBreaks) do
	buildSidewalkWithSelokan("TrotoarNS_W_" .. idx, -16, -11, seg[1], seg[2], "X-")
	buildSidewalkWithSelokan("TrotoarNS_E_" .. idx, 11, 16, seg[1], seg[2], "X+")
end

-- 2) JalanRaya_Utara (Z = +52, width 18 -> Z = +43..+61, X = -375..+375, split at river X=240..264 & X=-11..+11)
buildRoadSegment("JalanRaya_Utara_Barat", -375, -11, 43, 61, "EW")
buildRoadSegment("JalanRaya_Utara_Timur1", 11, 240, 43, 61, "EW")
buildRoadSegment("JalanRaya_Utara_Timur2", 264, 375, 43, 61, "EW")
-- 3) JalanRaya_Selatan (Z = -52, width 18 -> Z = -61..-43, X = -375..+375, split at river X=240..264 & X=-11..+11)
buildRoadSegment("JalanRaya_Selatan_Barat", -375, -11, -61, -43, "EW")
buildRoadSegment("JalanRaya_Selatan_Timur1", 11, 240, -61, -43, "EW")
buildRoadSegment("JalanRaya_Selatan_Timur2", 264, 375, -61, -43, "EW")

-- Sidewalks along JalanRaya_Utara (Z = +38..+43 and +61..+66) & JalanRaya_Selatan (Z = -43..-38 and -66..-61)
local ewBreaks = { { -372, -291 }, { -279, -178 }, { -166, -45 }, { 45, 166 }, { 178, 238 }, { 266, 372 } }
for idx, seg in ipairs(ewBreaks) do
	buildSidewalkWithSelokan("TrotoarU_S_" .. idx, seg[1], seg[2], 38, 43, "Z-")
	buildSidewalkWithSelokan("TrotoarU_N_" .. idx, seg[1], seg[2], 61, 66, "Z+")
	buildSidewalkWithSelokan("TrotoarS_N_" .. idx, seg[1], seg[2], -43, -38, "Z+")
	buildSidewalkWithSelokan("TrotoarS_S_" .. idx, seg[1], seg[2], -66, -61, "Z-")
end
-- Inner sidewalks connecting X = 16..45 along Z = ±61..±66 (north/south edges outside roundabout)
buildSidewalkWithSelokan("TrotoarU_N_InW", -45, -16, 61, 66, "Z+")
buildSidewalkWithSelokan("TrotoarU_N_InE", 16, 45, 61, 66, "Z+")
buildSidewalkWithSelokan("TrotoarS_S_InW", -45, -16, -66, -61, "Z-")
buildSidewalkWithSelokan("TrotoarS_S_InE", 16, 45, -66, -61, "Z-")

-- Zebra Crossings at key intersections
local function makeZebra(cx, cz, dirNS, span)
	for i = -3, 3 do
		if dirNS then
			makePart(roadsTemp, "ZebraCross", Vector3.new(1.5, 0.03, 5.2), CFrame.new(cx + i * 2.6, 0.20, cz), COL_MARK, Enum.Material.SmoothPlastic, nil, false)
		else
			makePart(roadsTemp, "ZebraCross", Vector3.new(5.2, 0.03, 1.5), CFrame.new(cx, 0.20, cz + i * 2.3), COL_MARK, Enum.Material.SmoothPlastic, nil, false)
		end
	end
end
makeZebra(0, 68, true, 18)
makeZebra(0, -68, true, 18)
makeZebra(0, 155, true, 18)
makeZebra(0, -155, true, 18)
makeZebra(46, 52, false, 16)
makeZebra(-46, 52, false, 16)
makeZebra(46, -52, false, 16)
makeZebra(-46, -52, false, 16)

-- =========================================================================
-- C. 6 LONG RESIDENTIAL GANGS + OUTER CONNECTING ALLEYS + PORTAL GANGS
-- =========================================================================
local function makeGang(name, x1, x2, z1, z2)
	local cx = (x1 + x2) * 0.5
	local cz = (z1 + z2) * 0.5
	makePart(roadsTemp, name, Vector3.new(math.abs(x2 - x1), 0.28, math.abs(z2 - z1)), CFrame.new(cx, 0.08, cz), COL_COBBLE, Enum.Material.Cobblestone, nil, true)
end

-- 6 Main Gangs (width 10, topY = 0.22)
makeGang("Gang_Masjid", -335, -14, 150, 160)
makeGang("Gang_Kenanga", 14, 236, 150, 160)
makeGang("Gang_Mawar", 14, 236, -160, -150)
makeGang("Gang_Cempaka", -335, -14, -160, -150)

-- Gg. Sawah (X = +172, width 10 -> X = 167..177, split at Z = ±52 boulevards)
makeGang("Gang_Sawah_N", 167, 177, 62, 325)
makeGang("Gang_Sawah_Mid", 167, 177, -42, 42)
makeGang("Gang_Sawah_S", 167, 177, -325, -62)

-- Gg. Melati (X = -172, width 10 -> X = -177..-167, split at Z = ±52 boulevards)
makeGang("Gang_Melati_N", -177, -167, 62, 325)
makeGang("Gang_Melati_Mid", -177, -167, -42, 42)
makeGang("Gang_Melati_S", -177, -167, -325, -62)

-- Outer Connecting Alleys (Z = ±265, X = -285, & Southern Bridge approach Z = -190)
makeGang("Gang_UtaraLuar_W", -315, -14, 260, 270)
makeGang("Gang_UtaraLuar_E", 14, 232, 260, 270)
makeGang("Gang_SelatanLuar_W", -315, -14, -270, -260)
makeGang("Gang_SelatanLuar_E", 14, 232, -270, -260)
makeGang("Gang_BaratLuar_N", -290, -280, 62, 270)
makeGang("Gang_BaratLuar_Mid", -290, -280, -42, 42)
makeGang("Gang_BaratLuar_S", -290, -280, -270, -62)
-- Approach lane from Gg. Sawah to Southern Footbridge at Z = -190
makeGang("Gang_JembatanSelatan_W", 177, 240, -195, -185)
makeGang("Gang_JembatanSelatan_E", 264, 320, -195, -185)

-- PortalGang black-yellow pipe arches + Plang Nama Gang at all 6 gang entrances
local function buildPortalGang(gangName, pos, yawDeg, signAccent)
	local m = Instance.new("Model")
	m.Name = "PortalGang_" .. string.gsub(gangName, "[^%w]", "")
	local baseCf = CFrame.new(pos.X, 0.22, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local span = 11.4
	-- Left & right black-yellow striped steel posts
	for _, sx in ipairs({ -span * 0.5, span * 0.5 }) do
		makePart(m, "BasePost", Vector3.new(1.1, 0.7, 1.1), baseCf * CFrame.new(sx, 0.35, 0), Color3.fromRGB(160, 158, 152), Enum.Material.Concrete, nil, true)
		for seg = 0, 5 do
			local c = if seg % 2 == 0 then Color3.fromRGB(238, 194, 28) else Color3.fromRGB(36, 38, 42)
			makePart(m, "PostSeg", Vector3.new(0.42, 1.65, 0.42), baseCf * CFrame.new(sx, 1.5 + seg * 1.65, 0), c, Enum.Material.Metal, nil, true)
		end
	end
	-- Top pipe crossbar (high enough for any avatar + angkot: Y = 11.4)
	makePart(m, "TopPipe", Vector3.new(span + 0.8, 0.48, 0.48), baseCf * CFrame.new(0, 11.4, 0), Color3.fromRGB(238, 194, 28), Enum.Material.Metal, nil, true)
	-- Gang Name Signboard on top
	local sign = makePart(m, "PlangNamaGang", Vector3.new(7.4, 1.75, 0.30), baseCf * CFrame.new(0, 12.6, 0), signAccent, Enum.Material.SmoothPlastic, nil, false)
	addSurfaceText(sign, Enum.NormalId.Front, string.upper(gangName), signAccent, Color3.fromRGB(255, 252, 236), "PELAN-PELAN • BANYAK ANAK KECIL")
	addSurfaceText(sign, Enum.NormalId.Back, string.upper(gangName), signAccent, Color3.fromRGB(255, 252, 236), "TAMU HARAP LAPOR 1x24 JAM")
	m.Parent = roadsTemp
end

buildPortalGang("Gg. Masjid", Vector3.new(-18, 0, 155), 90, Color3.fromRGB(22, 132, 76))
buildPortalGang("Gg. Kenanga", Vector3.new(18, 0, 155), 90, Color3.fromRGB(32, 108, 178))
buildPortalGang("Gg. Sawah", Vector3.new(172, 0, 68), 0, Color3.fromRGB(184, 62, 46))
buildPortalGang("Gg. Mawar", Vector3.new(18, 0, -155), 90, Color3.fromRGB(198, 136, 22))
buildPortalGang("Gg. Cempaka", Vector3.new(-18, 0, -155), 90, Color3.fromRGB(196, 88, 28))
buildPortalGang("Gg. Melati", Vector3.new(-172, 0, 68), 0, Color3.fromRGB(122, 58, 158))

-- Parent all road/alun-alun geometry in one clean step
local roadsFolder = env:FindFirstChild("RoadsAndGangs")
for _, child in ipairs(roadsTemp:GetChildren()) do
	child.Parent = roadsFolder
end
roadsTemp:Destroy()

local count = 0
for _, d in ipairs(roadsFolder:GetDescendants()) do
	if d:IsA("BasePart") then count += 1 end
end
return string.format("STEP 2 DONE: Baseplate(topY=-0.08), Lighting(9.4), Alun-Alun + Tugu Jam + Kolam Koi + 2 Rambu + Halte + 3 Boulevards + 6 Gangs + 6 Portals built (%d BaseParts).", count)
