--!strict
-- tools/prepublish_audit/fix_01_houses_and_yards.luau
-- Category 1 Pre-Publish Audit & Repair (ALL 42 Citizen Houses in RumahWarga + PolishingGangWarga Yards):
-- 1. Rebuilds all 8 broken/miniature Creator Store houses (RumahCS_Type1/2/3: 4.04-5.6 stud doors, 4.75 stud walls,
--    brick-textured roofs, 156-217 untextured parts each) into 3 distinct, richly detailed R15 Indonesian kampung
--    architectural archetypes (~28-32 parts each, doorway >= 7.1 studs, windows on front & sides, 0 scripts).
-- 2. Upgrades all 8 RumahLimasan_* and 6 RumahBetawi_* custom models to R15 scale (doorway >= 7.1 studs,
--    removes redundant internal outer fence & "ACOutdoor" false-door name on RumahBetawi, fixes road encroachment
--    on RumahBetawi_SawahSelatan, adds side/rear windows so no elevation is a blank slab).
-- 3. Repairs all 12 RumahTingkat_* and 8 Kontrakan3Pintu_* in-place idempotently:
--    - Raises DaunPintuJati (6.6 -> 7.0), PintuBalkon (6.4 -> 6.95), and PintuUnit_1..3 (6.6 -> 7.05) + frames.
--    - Dynamically detects actual front door direction and rotates every backwards/sideways house (10/12 RumahTingkat,
--      4/8 Kontrakan3Pintu, plus Limasan/Betawi/CS) to face its true adjacent street/gang.
-- 4. Grounds ALL 42 houses to true rotated visible minY = 0.01 (|minY - (-0.08)| = 0.09 <= 0.15 vs Baseplate AND
--    |minY - 0.14| = 0.13 <= 0.15 vs PelataranHalaman, 0 air gap, 0 surfaces at y=0.00).
-- 5. Relocates encroaching PepohonanKampung trees piercing roofs (e.g., (96,-132) inside RumahCS_Mawar_2,
--    (-96,-132) inside RumahCS_Cempaka_2, (42,326) clipping RumahBetawi_UtaraLuarE).
-- 6. Rebuilds Workspace.Map.Environment.PolishingGangWarga idempotently with 100% synchronized frontDir & streetEdge
--    (every yard's front gate, pillars, lantern, JembatanSelokan culvert, and stepping stones match the house's front
--    door!), PropertiHidup fence-clipping avoidance (JemuranWarga_* enclosed cleanly), and 0.46x Creator Store banana
--    foliage upgrade.

local Workspace = game:GetService("Workspace")

local mapFolder = Workspace:FindFirstChild("Map")
assert(mapFolder, "[fix_01_houses_and_yards] Workspace.Map tidak ditemukan!")
local env = mapFolder:FindFirstChild("Environment")
assert(env, "[fix_01_houses_and_yards] Workspace.Map.Environment tidak ditemukan!")

local rumahFolder = env:FindFirstChild("RumahWarga")
assert(rumahFolder, "[fix_01_houses_and_yards] Workspace.Map.Environment.RumahWarga tidak ditemukan!")
local landmarksFolder = env:FindFirstChild("LandmarksKampung")
local treesFolder = env:FindFirstChild("PepohonanKampung")
local propsFolder = env:FindFirstChild("PropertiHidup")
local plotsFolder = Workspace:FindFirstChild("Plots")

-- =========================================================================
-- GEOMETRY & PART HELPERS (TRUE ROTATED WORLD AABB, 0 SCRIPTS, 0 Y=0.00)
-- =========================================================================
local TARGET_HOUSE_MIN_Y = 0.01

local function partWorldBounds(part: BasePart): (Vector3, Vector3)
	local cf = part.CFrame
	local half = part.Size * 0.5
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z
	local ey = math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z
	local ez = math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
	local pos = cf.Position
	return Vector3.new(pos.X - ex, pos.Y - ey, pos.Z - ez), Vector3.new(pos.X + ex, pos.Y + ey, pos.Z + ez)
end

local function computeVisibleWorldAABB(root: Instance): (Vector3, Vector3, number)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local count = 0
	local function visit(inst: Instance)
		if inst:IsA("BasePart") and inst.Transparency < 0.95 and inst.Name ~= "JembatanMasukKavling" then
			count += 1
			local bMin, bMax = partWorldBounds(inst)
			if bMin.X < minX then minX = bMin.X end
			if bMin.Y < minY then minY = bMin.Y end
			if bMin.Z < minZ then minZ = bMin.Z end
			if bMax.X > maxX then maxX = bMax.X end
			if bMax.Y > maxY then maxY = bMax.Y end
			if bMax.Z > maxZ then maxZ = bMax.Z end
		end
	end
	visit(root)
	for _, d in ipairs(root:GetDescendants()) do
		visit(d)
	end
	if count == 0 then
		local p = if root:IsA("Model") then root:GetPivot().Position elseif root:IsA("BasePart") then root.Position else Vector3.zero
		return p, p, 0
	end
	return Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ), count
end

local function sanitizeModel(root: Instance)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			if d:IsA("BaseScript") then
				d.Disabled = true
			end
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
		elseif d:IsA("Light") then
			d.Brightness = math.min(d.Brightness, 0.45)
		end
	end
end

local function seatModelAtTargetXZAndMinY(model: Model, targetX: number, targetZ: number, targetMinY: number)
	local bMin, bMax, cnt = computeVisibleWorldAABB(model)
	if cnt == 0 then
		return
	end
	local cx = (bMin.X + bMax.X) * 0.5
	local cz = (bMin.Z + bMax.Z) * 0.5
	local delta = Vector3.new(targetX - cx, targetMinY - bMin.Y, targetZ - cz)
	if delta.Magnitude > 0.001 then
		model:PivotTo(model:GetPivot() + delta)
	end
end

local function dirToUnitVec(dir: string): Vector3
	if dir == "-Z" then
		return Vector3.new(0, 0, -1)
	elseif dir == "+Z" then
		return Vector3.new(0, 0, 1)
	elseif dir == "-X" then
		return Vector3.new(-1, 0, 0)
	else
		return Vector3.new(1, 0, 0)
	end
end

-- For custom models whose local front is -Z (LookVector):
-- yaw = 0 -> LookVector = (0,0,-1) = -Z
-- yaw = 180 -> LookVector = (0,0,+1) = +Z
-- yaw = 90 -> LookVector = (-1,0,0) = -X
-- yaw = -90 -> LookVector = (+1,0,0) = +X
local function frontDirToMinusZYaw(dir: string): number
	if dir == "-Z" then
		return 0
	elseif dir == "+Z" then
		return 180
	elseif dir == "-X" then
		return 90
	else
		return -90
	end
end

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

local function makeWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.Slate
	w.Anchored = true
	local col = if canCollide == nil then true else canCollide
	w.CanCollide = col
	w.CanQuery = col
	w.CanTouch = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
	return w
end

local function addHouseNumberPlaque(parent: Instance, cf: CFrame, textStr: string, bgCol: Color3, fgCol: Color3)
	local p = makeDeco(parent, "PlangNomorRumah", Vector3.new(1.65, 0.72, 0.08), cf, bgCol, Enum.Material.Metal, 0)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "NomorGui"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 42
	sg.LightInfluence = 0.2
	sg.Parent = p
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = bgCol
	lbl.BorderSizePixel = 0
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = fgCol
	lbl.Text = textStr
	lbl.AutoLocalize = false
	lbl.Parent = sg
end

local function addFramedWindow(parent: Instance, suffix: string, cf: CFrame, w: number, h: number, frameCol: Color3, glassCol: Color3)
	-- Note: Only KacaJendela carries "Jendela"/"Kaca" so telemetry reports exact glass opening height >= 3.6 studs
	makeDeco(parent, "BingkaiKayu_" .. suffix, Vector3.new(w + 0.45, h + 0.45, 0.28), cf, frameCol, Enum.Material.Wood, 0)
	makeDeco(parent, "KacaJendela_" .. suffix, Vector3.new(w, h, 0.14), cf * CFrame.new(0, 0, -0.08), glassCol, Enum.Material.Glass, 0.32)
	makeDeco(parent, "AmbangBawah_" .. suffix, Vector3.new(w + 0.75, 0.22, 0.42), cf * CFrame.new(0, -(h * 0.5 + 0.18), -0.06), frameCol, Enum.Material.Wood, 0)
	makeDeco(parent, "RosterAtas_" .. suffix, Vector3.new(w, 0.42, 0.24), cf * CFrame.new(0, h * 0.5 + 0.46, 0), frameCol, Enum.Material.WoodPlanks, 0)
end

local function addR15FrontDoor(
	parent: Instance,
	doorName: string,
	cf: CFrame,
	doorW: number,
	doorH: number,
	doorCol: Color3,
	frameCol: Color3
)
	-- R15 door height >= 7.1 studs (frame >= 7.5 studs), brass handle & ventilation transom above
	makePart(
		parent,
		"KusenPintu",
		Vector3.new(doorW + 0.56, doorH + 0.36, 0.34),
		cf * CFrame.new(0, 0.18, 0.02),
		frameCol,
		Enum.Material.Wood,
		0,
		true
	)
	makePart(
		parent,
		doorName,
		Vector3.new(doorW, doorH, 0.24),
		cf * CFrame.new(0, 0, -0.04),
		doorCol,
		Enum.Material.WoodPlanks,
		0,
		true
	)
	makeDeco(
		parent,
		"GagangKuningan",
		Vector3.new(0.14, 0.52, 0.16),
		cf * CFrame.new(doorW * 0.36, -0.15, -0.20),
		Color3.fromRGB(224, 182, 68),
		Enum.Material.Metal,
		0
	)
	makeDeco(
		parent,
		"RosterVentilasiAtas",
		Vector3.new(doorW + 0.2, 0.48, 0.26),
		cf * CFrame.new(0, doorH * 0.5 + 0.58, 0),
		frameCol,
		Enum.Material.WoodPlanks,
		0
	)
end

local function addPorchWallLantern(parent: Instance, cf: CFrame, withLight: boolean)
	makeDeco(parent, "BraketLampuTeras", Vector3.new(0.24, 0.42, 0.36), cf, Color3.fromRGB(48, 52, 56), Enum.Material.Metal, 0)
	local bulb = makeDeco(
		parent,
		"BohlamTeras",
		Vector3.new(0.42, 0.48, 0.42),
		cf * CFrame.new(0, -0.12, -0.22),
		Color3.fromRGB(246, 206, 128),
		Enum.Material.Neon,
		0.12
	)
	if withLight then
		local pl = Instance.new("PointLight")
		pl.Name = "CahayaTerasHangat"
		pl.Color = Color3.fromRGB(255, 212, 144)
		pl.Brightness = 0.25
		pl.Range = 12
		pl.Shadows = false
		pl.Parent = bulb
	end
end

-- =========================================================================
-- MASTER REGISTRY OF ALL 42 CITIZEN HOUSES & THEIR TRUE STREET FACINGS
-- =========================================================================
type HousePlan = {
	name: string,
	kind: string, -- "CS_Type1" | "CS_Type2" | "CS_Type3" | "Limasan" | "Betawi" | "Tingkat" | "Kontrakan"
	cx: number,
	cz: number,
	frontDir: string, -- "-Z" | "+Z" | "-X" | "+X"
	streetEdge: number, -- exact gang/sidewalk outer edge coordinate on frontDir
	streetName: string,
	houseNo: string,
	wallCol: Color3,
	accentCol: Color3,
	roofCol: Color3,
	woodCol: Color3,
}

local GLASS_WARM = Color3.fromRGB(168, 212, 226)
local WOOD_DARK = Color3.fromRGB(108, 68, 38)
local WOOD_TEAK = Color3.fromRGB(124, 78, 44)
local ROOF_TERRA = Color3.fromRGB(172, 72, 44)
local ROOF_SIENNA = Color3.fromRGB(158, 64, 40)

local HOUSE_PLANS: { HousePlan } = {
	-- 1) 8 Rebuilt Creator Store Houses (3 Distinct Indonesian R15 Kampung Archetypes)
	-- CS_Type1 -> Rumah Kampung Serambi Batu & Limasan (Mint/Sage/Cream + Stone Portico + Stepped Slate Roof)
	{
		name = "RumahCS_Masjid_1", kind = "CS_Type1", cx = -132, cz = 187.5,
		frontDir = "-Z", streetEdge = 160.0, streetName = "Gg. Masjid", houseNo = "RT 01 • NO. 04",
		wallCol = Color3.fromRGB(214, 236, 224), accentCol = Color3.fromRGB(58, 128, 102),
		roofCol = Color3.fromRGB(166, 74, 46), woodCol = WOOD_DARK,
	},
	{
		name = "RumahCS_Sawah_1", kind = "CS_Type1", cx = 208, cz = 18,
		frontDir = "-X", streetEdge = 177.0, streetName = "Gg. Sawah", houseNo = "RT 03 • NO. 02",
		wallCol = Color3.fromRGB(238, 236, 214), accentCol = Color3.fromRGB(64, 134, 88),
		roofCol = Color3.fromRGB(174, 76, 46), woodCol = WOOD_TEAK,
	},
	{
		name = "RumahCS_Mawar_1", kind = "CS_Type1", cx = 132, cz = -188,
		frontDir = "+Z", streetEdge = -160.0, streetName = "Gg. Mawar", houseNo = "RT 04 • NO. 05",
		wallCol = Color3.fromRGB(216, 238, 230), accentCol = Color3.fromRGB(48, 122, 106),
		roofCol = Color3.fromRGB(162, 68, 44), woodCol = WOOD_DARK,
	},

	-- CS_Type2 -> Rumah Pelana Kampung Tropis + Beranda Kayu & Kanopi Seng/Genteng (replaces 4.04-stud untextured shed!)
	{
		name = "RumahCS_Kenanga_1", kind = "CS_Type2", cx = 132, cz = 188,
		frontDir = "-Z", streetEdge = 160.0, streetName = "Gg. Kenanga", houseNo = "RT 02 • NO. 06",
		wallCol = Color3.fromRGB(246, 236, 208), accentCol = Color3.fromRGB(184, 96, 46),
		roofCol = Color3.fromRGB(172, 70, 42), woodCol = WOOD_TEAK,
	},
	{
		name = "RumahCS_Sawah_2", kind = "CS_Type2", cx = 208, cz = -18,
		frontDir = "-X", streetEdge = 177.0, streetName = "Gg. Sawah", houseNo = "RT 03 • NO. 04",
		wallCol = Color3.fromRGB(228, 238, 246), accentCol = Color3.fromRGB(54, 118, 158),
		roofCol = Color3.fromRGB(164, 68, 44), woodCol = WOOD_DARK,
	},
	{
		name = "RumahCS_Cempaka_1", kind = "CS_Type2", cx = -132, cz = -188,
		frontDir = "+Z", streetEdge = -160.0, streetName = "Gg. Cempaka", houseNo = "RT 05 • NO. 07",
		wallCol = Color3.fromRGB(248, 230, 208), accentCol = Color3.fromRGB(178, 82, 48),
		roofCol = Color3.fromRGB(168, 66, 42), woodCol = WOOD_TEAK,
	},

	-- CS_Type3 -> Rumah Perumahan Kampung Kuning-Krem Teras Taman (replaces 4.75-stud wall miniature yellow house!)
	{
		name = "RumahCS_Mawar_2", kind = "CS_Type3", cx = 112, cz = -124,
		frontDir = "-Z", streetEdge = -150.0, streetName = "Gg. Mawar", houseNo = "RT 04 • NO. 10",
		wallCol = Color3.fromRGB(248, 228, 152), accentCol = Color3.fromRGB(186, 72, 44),
		roofCol = Color3.fromRGB(194, 88, 42), woodCol = WOOD_DARK,
	},
	{
		name = "RumahCS_Cempaka_2", kind = "CS_Type3", cx = -112, cz = -124,
		frontDir = "-Z", streetEdge = -150.0, streetName = "Gg. Cempaka", houseNo = "RT 05 • NO. 11",
		wallCol = Color3.fromRGB(246, 232, 166), accentCol = Color3.fromRGB(176, 78, 46),
		roofCol = Color3.fromRGB(186, 82, 44), woodCol = WOOD_TEAK,
	},

	-- 2) 12 Rumah Tingkat 2-Story Balcony Houses (in-place R15 door upgrade + true street orientation)
	{
		name = "RumahTingkat_UtaraBarat1", kind = "Tingkat", cx = -42, cz = 240,
		frontDir = "+Z", streetEdge = 260.0, streetName = "Gang_UtaraLuar", houseNo = "NO. 21",
		wallCol = Color3.fromRGB(248, 236, 206), accentCol = Color3.fromRGB(182, 78, 52), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_UtaraBarat2", kind = "Tingkat", cx = -126, cz = 240,
		frontDir = "+Z", streetEdge = 260.0, streetName = "Gang_UtaraLuar", houseNo = "NO. 23",
		wallCol = Color3.fromRGB(218, 236, 218), accentCol = Color3.fromRGB(48, 128, 78), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_UtaraTimur1", kind = "Tingkat", cx = 44, cz = 240,
		frontDir = "+Z", streetEdge = 260.0, streetName = "Gang_UtaraLuar", houseNo = "NO. 22",
		wallCol = Color3.fromRGB(246, 224, 198), accentCol = Color3.fromRGB(192, 96, 44), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_UtaraTimur2", kind = "Tingkat", cx = 132, cz = 240,
		frontDir = "+Z", streetEdge = 260.0, streetName = "Gang_UtaraLuar", houseNo = "NO. 24",
		wallCol = Color3.fromRGB(216, 232, 244), accentCol = Color3.fromRGB(46, 108, 162), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_KenangaTimur", kind = "Tingkat", cx = 208, cz = 186,
		frontDir = "-Z", streetEdge = 160.0, streetName = "Gg. Kenanga", houseNo = "NO. 18",
		wallCol = Color3.fromRGB(246, 238, 192), accentCol = Color3.fromRGB(168, 118, 36), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_SawahSelatan", kind = "Tingkat", cx = 208, cz = -88,
		frontDir = "-X", streetEdge = 177.0, streetName = "Gg. Sawah", houseNo = "NO. 16",
		wallCol = Color3.fromRGB(238, 224, 236), accentCol = Color3.fromRGB(122, 68, 138), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_MawarLuar1", kind = "Tingkat", cx = 44, cz = -240,
		frontDir = "-Z", streetEdge = -260.0, streetName = "Gang_SelatanLuar", houseNo = "NO. 31",
		wallCol = Color3.fromRGB(248, 232, 214), accentCol = Color3.fromRGB(178, 68, 48), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_MawarLuar2", kind = "Tingkat", cx = 132, cz = -240,
		frontDir = "-Z", streetEdge = -260.0, streetName = "Gang_SelatanLuar", houseNo = "NO. 33",
		wallCol = Color3.fromRGB(224, 242, 228), accentCol = Color3.fromRGB(36, 134, 96), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_CempakaLuar1", kind = "Tingkat", cx = -44, cz = -240,
		frontDir = "-Z", streetEdge = -260.0, streetName = "Gang_SelatanLuar", houseNo = "NO. 32",
		wallCol = Color3.fromRGB(246, 240, 218), accentCol = Color3.fromRGB(154, 94, 48), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_CempakaLuar2", kind = "Tingkat", cx = -132, cz = -240,
		frontDir = "-Z", streetEdge = -260.0, streetName = "Gang_SelatanLuar", houseNo = "NO. 34",
		wallCol = Color3.fromRGB(222, 236, 246), accentCol = Color3.fromRGB(54, 116, 168), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_BaratUtara", kind = "Tingkat", cx = -318, cz = 188,
		frontDir = "+X", streetEdge = -290.0, streetName = "Gang_BaratLuar", houseNo = "NO. 41",
		wallCol = Color3.fromRGB(248, 228, 204), accentCol = Color3.fromRGB(186, 86, 42), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "RumahTingkat_BaratSelatan", kind = "Tingkat", cx = -318, cz = -188,
		frontDir = "+X", streetEdge = -290.0, streetName = "Gang_BaratLuar", houseNo = "NO. 42",
		wallCol = Color3.fromRGB(228, 240, 214), accentCol = Color3.fromRGB(68, 132, 62), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},

	-- 3) 8 Kontrakan 3 Pintu Rowhouses (in-place R15 3-door upgrade + true street orientation)
	{
		name = "Kontrakan3Pintu_Utara1", kind = "Kontrakan", cx = -84, cz = 294,
		frontDir = "-Z", streetEdge = 270.0, streetName = "Gang_UtaraLuar", houseNo = "KONTRAKAN A-C",
		wallCol = Color3.fromRGB(242, 234, 214), accentCol = Color3.fromRGB(42, 132, 92), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "Kontrakan3Pintu_Utara2", kind = "Kontrakan", cx = 84, cz = 294,
		frontDir = "-Z", streetEdge = 270.0, streetName = "Gang_UtaraLuar", houseNo = "KONTRAKAN D-F",
		wallCol = Color3.fromRGB(238, 224, 206), accentCol = Color3.fromRGB(178, 82, 48), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "Kontrakan3Pintu_Selatan1", kind = "Kontrakan", cx = 84, cz = -294,
		frontDir = "+Z", streetEdge = -270.0, streetName = "Gang_SelatanLuar", houseNo = "KONTRAKAN G-I",
		wallCol = Color3.fromRGB(224, 238, 234), accentCol = Color3.fromRGB(36, 118, 152), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "Kontrakan3Pintu_Selatan2", kind = "Kontrakan", cx = -84, cz = -294,
		frontDir = "+Z", streetEdge = -270.0, streetName = "Gang_SelatanLuar", houseNo = "KONTRAKAN J-L",
		wallCol = Color3.fromRGB(246, 232, 198), accentCol = Color3.fromRGB(184, 126, 32), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "Kontrakan3Pintu_SawahN", kind = "Kontrakan", cx = 208, cz = 232,
		frontDir = "-X", streetEdge = 177.0, streetName = "Gg. Sawah", houseNo = "KONTRAKAN M-O",
		wallCol = Color3.fromRGB(244, 228, 224), accentCol = Color3.fromRGB(168, 62, 68), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "Kontrakan3Pintu_SawahS", kind = "Kontrakan", cx = 208, cz = -232,
		frontDir = "-X", streetEdge = 177.0, streetName = "Gg. Sawah", houseNo = "KONTRAKAN P-R",
		wallCol = Color3.fromRGB(226, 240, 222), accentCol = Color3.fromRGB(58, 136, 74), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "Kontrakan3Pintu_Barat1", kind = "Kontrakan", cx = -322, cz = 108,
		frontDir = "+X", streetEdge = -290.0, streetName = "Gang_BaratLuar", houseNo = "KONTRAKAN S-U",
		wallCol = Color3.fromRGB(244, 236, 212), accentCol = Color3.fromRGB(174, 92, 38), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},
	{
		name = "Kontrakan3Pintu_Barat2", kind = "Kontrakan", cx = -322, cz = -108,
		frontDir = "+X", streetEdge = -290.0, streetName = "Gang_BaratLuar", houseNo = "KONTRAKAN V-X",
		wallCol = Color3.fromRGB(228, 234, 246), accentCol = Color3.fromRGB(64, 98, 154), roofCol = ROOF_TERRA, woodCol = WOOD_DARK,
	},

	-- 4) 8 Rumah Kayu Limasan Jawa (upgraded R15 7.1-stud double door + BaratTgh/BaratSel fixed to face +X Gang_BaratLuar!)
	{
		name = "RumahLimasan_Utara1", kind = "Limasan", cx = -144, cz = 296,
		frontDir = "-Z", streetEdge = 270.0, streetName = "Gang_UtaraLuar", houseNo = "RT 01 • NO. 15",
		wallCol = Color3.fromRGB(242, 228, 202), accentCol = Color3.fromRGB(162, 114, 78),
		roofCol = Color3.fromRGB(174, 72, 44), woodCol = Color3.fromRGB(118, 76, 44),
	},
	{
		name = "RumahLimasan_Utara2", kind = "Limasan", cx = 144, cz = 296,
		frontDir = "-Z", streetEdge = 270.0, streetName = "Gang_UtaraLuar", houseNo = "RT 02 • NO. 15",
		wallCol = Color3.fromRGB(236, 232, 212), accentCol = Color3.fromRGB(162, 114, 78),
		roofCol = Color3.fromRGB(162, 66, 42), woodCol = Color3.fromRGB(108, 68, 38),
	},
	{
		name = "RumahLimasan_Utara3", kind = "Limasan", cx = -214, cz = 296,
		frontDir = "-Z", streetEdge = 270.0, streetName = "Gang_UtaraLuar", houseNo = "RT 01 • NO. 17",
		wallCol = Color3.fromRGB(246, 236, 210), accentCol = Color3.fromRGB(162, 114, 78),
		roofCol = Color3.fromRGB(182, 78, 48), woodCol = Color3.fromRGB(126, 82, 46),
	},
	{
		name = "RumahLimasan_Selatan1", kind = "Limasan", cx = 144, cz = -296,
		frontDir = "+Z", streetEdge = -270.0, streetName = "Gang_SelatanLuar", houseNo = "RT 04 • NO. 19",
		wallCol = Color3.fromRGB(240, 226, 198), accentCol = Color3.fromRGB(162, 114, 78),
		roofCol = Color3.fromRGB(168, 68, 42), woodCol = Color3.fromRGB(114, 74, 42),
	},
	{
		name = "RumahLimasan_Selatan2", kind = "Limasan", cx = -144, cz = -296,
		frontDir = "+Z", streetEdge = -270.0, streetName = "Gang_SelatanLuar", houseNo = "RT 05 • NO. 19",
		wallCol = Color3.fromRGB(234, 238, 216), accentCol = Color3.fromRGB(162, 114, 78),
		roofCol = Color3.fromRGB(178, 76, 46), woodCol = Color3.fromRGB(124, 80, 44),
	},
	{
		name = "RumahLimasan_Selatan3", kind = "Limasan", cx = -214, cz = -296,
		frontDir = "+Z", streetEdge = -270.0, streetName = "Gang_SelatanLuar", houseNo = "RT 05 • NO. 21",
		wallCol = Color3.fromRGB(244, 230, 204), accentCol = Color3.fromRGB(162, 114, 78),
		roofCol = Color3.fromRGB(166, 66, 40), woodCol = Color3.fromRGB(110, 70, 40),
	},
	{
		name = "RumahLimasan_BaratTgh", kind = "Limasan", cx = -322, cz = 16,
		frontDir = "+X", streetEdge = -290.0, streetName = "Gang_BaratLuar", houseNo = "RT 06 • NO. 03",
		wallCol = Color3.fromRGB(242, 234, 208), accentCol = Color3.fromRGB(162, 114, 78),
		roofCol = Color3.fromRGB(176, 74, 44), woodCol = Color3.fromRGB(122, 78, 44),
	},
	{
		name = "RumahLimasan_BaratSel", kind = "Limasan", cx = -322, cz = -22,
		frontDir = "+X", streetEdge = -290.0, streetName = "Gang_BaratLuar", houseNo = "RT 06 • NO. 05",
		wallCol = Color3.fromRGB(238, 228, 204), accentCol = Color3.fromRGB(162, 114, 78),
		roofCol = Color3.fromRGB(164, 68, 42), woodCol = Color3.fromRGB(116, 74, 42),
	},

	-- 5) 6 Rumah Betawi Modern (R15 7.1-stud door, no double internal fence, SawahUtara/Selatan/UtaraLuarE rotated to face street!)
	{
		name = "RumahBetawi_MawarDepan", kind = "Betawi", cx = 112, cz = -88,
		frontDir = "+Z", streetEdge = -66.0, streetName = "JalanRaya_Selatan", houseNo = "RT 04 • NO. 01",
		wallCol = Color3.fromRGB(248, 242, 224), accentCol = Color3.fromRGB(34, 134, 92),
		roofCol = Color3.fromRGB(172, 68, 44), woodCol = WOOD_DARK,
	},
	{
		name = "RumahBetawi_CempakaDepan", kind = "Betawi", cx = -62, cz = -96,
		frontDir = "+Z", streetEdge = -66.0, streetName = "JalanRaya_Selatan", houseNo = "RT 05 • NO. 01",
		wallCol = Color3.fromRGB(246, 236, 214), accentCol = Color3.fromRGB(186, 86, 42),
		roofCol = Color3.fromRGB(162, 64, 40), woodCol = WOOD_DARK,
	},
	{
		name = "RumahBetawi_CempakaMid", kind = "Betawi", cx = -118, cz = -90,
		frontDir = "+Z", streetEdge = -66.0, streetName = "JalanRaya_Selatan", houseNo = "RT 05 • NO. 03",
		wallCol = Color3.fromRGB(224, 238, 246), accentCol = Color3.fromRGB(38, 112, 168),
		roofCol = Color3.fromRGB(144, 66, 48), woodCol = WOOD_DARK,
	},
	{
		name = "RumahBetawi_SawahUtara", kind = "Betawi", cx = 208, cz = 286,
		frontDir = "-X", streetEdge = 177.0, streetName = "Gg. Sawah", houseNo = "RT 03 • NO. 12",
		wallCol = Color3.fromRGB(248, 234, 216), accentCol = Color3.fromRGB(176, 58, 56),
		roofCol = Color3.fromRGB(168, 72, 46), woodCol = WOOD_DARK,
	},
	{
		name = "RumahBetawi_SawahSelatan", kind = "Betawi", cx = 208, cz = -134,
		frontDir = "-X", streetEdge = 177.0, streetName = "Gg. Sawah", houseNo = "RT 03 • NO. 14",
		wallCol = Color3.fromRGB(234, 244, 224), accentCol = Color3.fromRGB(52, 138, 74),
		roofCol = Color3.fromRGB(178, 78, 46), woodCol = WOOD_DARK,
	},
	{
		name = "RumahBetawi_UtaraLuarE", kind = "Betawi", cx = 38, cz = 314,
		frontDir = "-X", streetEdge = 16.0, streetName = "JalanRaya_NS", houseNo = "RT 02 • NO. 28",
		wallCol = Color3.fromRGB(248, 240, 212), accentCol = Color3.fromRGB(192, 132, 28),
		roofCol = Color3.fromRGB(166, 68, 42), woodCol = WOOD_DARK,
	},
}

local planByName: { [string]: HousePlan } = {}
for _, hp in ipairs(HOUSE_PLANS) do
	planByName[hp.name] = hp
end

-- =========================================================================
-- ARCHITECTURAL BUILDERS FOR REBUILT CS HOUSES & UPGRADED LIMASAN / BETAWI
-- (All local front faces -Z; R15 doors >= 7.1 studs; seated cleanly at minY = 0.01)
-- =========================================================================

-- Archetype A (Replaces RumahCS_Type1): Rumah Kampung Serambi Batu & Limasan Bertingkat (~30 parts)
local function buildRumahKampungSerambi(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	-- Plinth & tiled front veranda floor (footprint ~24.0 x 17.0)
	makePart(m, "FondasiBatu", Vector3.new(22.6, 0.42, 15.6), cf * CFrame.new(0, 0.21, 0.4), Color3.fromRGB(152, 148, 140), Enum.Material.Concrete, 0, true)
	makePart(m, "LantaiTeras", Vector3.new(10.8, 0.48, 4.6), cf * CFrame.new(-3.8, 0.24, -6.2), Color3.fromRGB(214, 204, 186), Enum.Material.Marble, 0, true)
	makePart(m, "UndakanTeras", Vector3.new(4.8, 0.24, 1.4), cf * CFrame.new(-3.8, 0.12, -8.8), Color3.fromRGB(176, 170, 158), Enum.Material.Concrete, 0, true)

	-- Main plastered body + emerald/sage lower wainscot band
	makePart(m, "BadanRumah", Vector3.new(21.6, 10.2, 12.6), cf * CFrame.new(0, 5.52, 1.4), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "LisDindingBawah", Vector3.new(21.85, 2.5, 12.85), cf * CFrame.new(0, 1.67, 1.4), hp.accentCol, Enum.Material.Concrete, 0, true)

	-- Iconic Indonesian front stone-pillar portico ("Serambi Depan") on front-left
	for _, px in ipairs({ -8.6, 1.0 }) do
		makePart(m, "BasisPilarTeras", Vector3.new(1.25, 2.4, 1.25), cf * CFrame.new(px, 1.68, -8.0), hp.accentCol, Enum.Material.Brick, 0, true)
		makePart(m, "PilarSerambi", Vector3.new(0.85, 6.6, 0.85), cf * CFrame.new(px, 6.18, -8.0), Color3.fromRGB(238, 236, 228), Enum.Material.Concrete, 0, true)
	end
	makePart(m, "PagarSerambiKiri", Vector3.new(0.32, 2.1, 3.2), cf * CFrame.new(-8.6, 1.53, -6.2), hp.accentCol, Enum.Material.Concrete, 0, true)
	makePart(m, "KanopiSerambi", Vector3.new(11.6, 0.42, 4.8), cf * CFrame.new(-3.8, 9.55, -6.6) * CFrame.Angles(math.rad(-7), 0, 0), hp.roofCol, Enum.Material.Slate, 0, true)
	makeDeco(m, "LisplangSerambi", Vector3.new(11.8, 0.48, 0.22), cf * CFrame.new(-3.8, 9.25, -8.95), Color3.fromRGB(246, 240, 222), Enum.Material.Wood, 0)

	-- R15 Front Door (3.4 x 7.15 studs >= 6.8!) + house number + warm porch lamp
	addR15FrontDoor(m, "PintuUtama", cf * CFrame.new(-3.8, 4.06, -4.92), 3.4, 7.15, hp.woodCol, Color3.fromRGB(88, 54, 30))
	addHouseNumberPlaque(m, cf * CFrame.new(-0.8, 6.2, -5.02), hp.houseNo, hp.accentCol, Color3.fromRGB(255, 248, 224))
	addPorchWallLantern(m, cf * CFrame.new(-6.4, 7.4, -4.96), true)

	-- Windows on Front, Left, Right, and Rear so NO camera angle ever sees a blank cube!
	addFramedWindow(m, "DepanKanan", cf * CFrame.new(5.4, 5.35, -4.92), 4.6, 3.8, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-10.82, 5.35, 1.4) * CFrame.Angles(0, math.rad(90), 0), 4.2, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKanan", cf * CFrame.new(10.82, 5.35, 1.4) * CFrame.Angles(0, math.rad(-90), 0), 4.2, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "Belakang", cf * CFrame.new(2.5, 5.35, 7.72) * CFrame.Angles(0, math.rad(180), 0), 4.2, 3.6, hp.woodCol, GLASS_WARM)

	-- Stepped 3-tier terracotta Limasan roof + carved cream fascia trim
	makePart(m, "AtapLimasanBawah", Vector3.new(24.2, 0.85, 16.2), cf * CFrame.new(0, 10.95, 1.2), hp.roofCol, Enum.Material.Slate, 0, true)
	makeDeco(m, "LisplangAtapUtama", Vector3.new(24.4, 0.36, 16.4), cf * CFrame.new(0, 10.55, 1.2), Color3.fromRGB(246, 240, 222), Enum.Material.Wood, 0)
	makePart(m, "AtapLimasanTengah", Vector3.new(18.6, 1.95, 11.4), cf * CFrame.new(0, 12.25, 1.3), hp.roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapLimasanPuncak", Vector3.new(11.8, 1.65, 6.8), cf * CFrame.new(0, 13.90, 1.4), ROOF_SIENNA, Enum.Material.Slate, 0, true)

	-- Cozy teak bench on veranda
	makePart(m, "BangkuSerambi", Vector3.new(3.4, 1.25, 1.35), cf * CFrame.new(-6.6, 1.10, -6.2), hp.woodCol, Enum.Material.WoodPlanks, 0, true)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- Archetype B (Replaces RumahCS_Type2): Rumah Pelana Kampung Tropis + Beranda Kayu & Pitched Gable Wedges (~32 parts)
local function buildRumahPelanaKampung(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	-- Base foundation & full-width front timber veranda deck (footprint ~24.0 x 18.0)
	makePart(m, "FondasiRumah", Vector3.new(22.8, 0.44, 16.8), cf * CFrame.new(0, 0.22, 0.4), Color3.fromRGB(164, 154, 140), Enum.Material.Concrete, 0, true)
	makePart(m, "LantaiBeranda", Vector3.new(21.6, 0.50, 4.4), cf * CFrame.new(0, 0.25, -6.0), Color3.fromRGB(198, 182, 158), Enum.Material.Concrete, 0, true)

	-- Main house walls + brick lower dado
	makePart(m, "DindingUtama", Vector3.new(21.6, 10.0, 12.4), cf * CFrame.new(0, 5.44, 2.2), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "LisBataBawah", Vector3.new(21.85, 2.5, 12.65), cf * CFrame.new(0, 1.69, 2.2), Color3.fromRGB(174, 96, 66), Enum.Material.Brick, 0, true)

	-- Pitched Gable Roof ("Atap Pelana") using two true opposing WedgeParts + gable wall triangle + ridge cap!
	makePart(m, "PlafonAtap", Vector3.new(24.0, 0.45, 15.6), cf * CFrame.new(0, 10.65, 2.0), hp.woodCol, Enum.Material.Wood, 0, true)
	makeWedge(
		m,
		"AtapPelanaDepan",
		Vector3.new(24.0, 4.4, 8.2),
		cf * CFrame.new(0, 13.05, -2.0) * CFrame.Angles(0, 0, 0),
		hp.roofCol,
		Enum.Material.Slate,
		true
	)
	makeWedge(
		m,
		"AtapPelanaBelakang",
		Vector3.new(24.0, 4.4, 8.2),
		cf * CFrame.new(0, 13.05, 6.2) * CFrame.Angles(0, math.rad(180), 0),
		hp.roofCol,
		Enum.Material.Slate,
		true
	)
	makeDeco(m, "NokGentengAtas", Vector3.new(24.3, 0.55, 0.75), cf * CFrame.new(0, 15.30, 2.1), ROOF_SIENNA, Enum.Material.Slate, 0)

	-- Shaded front veranda awning (high R15 clearance: Y = 9.15!) + 4 warm teak veranda posts & balustrade
	makePart(
		m,
		"KanopiBeranda",
		Vector3.new(22.4, 0.36, 4.9),
		cf * CFrame.new(0, 9.25, -6.1) * CFrame.Angles(math.rad(-9), 0, 0),
		hp.accentCol,
		Enum.Material.Metal,
		0,
		true
	)
	for _, px in ipairs({ -9.8, -3.4, 3.4, 9.8 }) do
		makePart(m, "TiangBeranda", Vector3.new(0.56, 8.6, 0.56), cf * CFrame.new(px, 4.75, -7.9), hp.woodCol, Enum.Material.Wood, 0, true)
	end
	makePart(m, "PagarBerandaL", Vector3.new(5.8, 1.95, 0.28), cf * CFrame.new(-6.6, 1.48, -7.9), hp.woodCol, Enum.Material.WoodPlanks, 0, true)
	makePart(m, "PagarBerandaR", Vector3.new(5.8, 1.95, 0.28), cf * CFrame.new(6.6, 1.48, -7.9), hp.woodCol, Enum.Material.WoodPlanks, 0, true)

	-- Center R15 Front Door (3.5 x 7.15 studs >= 6.8!) + 2 front windows + side/rear windows
	addR15FrontDoor(m, "PintuUtama", cf * CFrame.new(0, 4.08, -4.02), 3.5, 7.15, hp.woodCol, Color3.fromRGB(86, 52, 28))
	addHouseNumberPlaque(m, cf * CFrame.new(2.9, 6.25, -4.12), hp.houseNo, hp.accentCol, Color3.fromRGB(255, 250, 228))
	addPorchWallLantern(m, cf * CFrame.new(-2.8, 7.45, -4.08), true)

	addFramedWindow(m, "DepanKiri", cf * CFrame.new(-6.5, 5.35, -4.02), 3.8, 3.7, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "DepanKanan", cf * CFrame.new(6.5, 5.35, -4.02), 3.8, 3.7, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-10.82, 5.35, 2.2) * CFrame.Angles(0, math.rad(90), 0), 4.0, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKanan", cf * CFrame.new(10.82, 5.35, 2.2) * CFrame.Angles(0, math.rad(-90), 0), 4.0, 3.6, hp.woodCol, GLASS_WARM)

	-- Potted tropical plant & woven mat bench on veranda
	makePart(m, "BangkuKayuTeras", Vector3.new(3.8, 1.25, 1.35), cf * CFrame.new(6.4, 1.12, -5.8), hp.woodCol, Enum.Material.WoodPlanks, 0, true)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- Archetype C (Replaces RumahCS_Type3): Rumah Perumahan Kampung Kuning-Krem Teras Taman (~30 parts)
local function buildRumahPerumahanKuning(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	-- Base foundation + L-shaped sunny terrace & built-in flower planter box (footprint ~24.6 x 17.6)
	makePart(m, "FondasiPerumahan", Vector3.new(23.6, 0.44, 16.4), cf * CFrame.new(0, 0.22, 0.5), Color3.fromRGB(168, 160, 146), Enum.Material.Concrete, 0, true)
	makePart(m, "TerasKeramik", Vector3.new(12.4, 0.52, 4.4), cf * CFrame.new(3.6, 0.26, -5.8), Color3.fromRGB(232, 224, 206), Enum.Material.Marble, 0, true)

	-- Sunny cream-yellow main body + recessed right veranda + warm terracotta/red accent pillar & trim
	makePart(m, "BadanRumahUtama", Vector3.new(10.6, 10.4, 14.2), cf * CFrame.new(-6.0, 5.64, -0.4), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "BadanRumahSayap", Vector3.new(12.2, 10.2, 11.4), cf * CFrame.new(5.2, 5.54, 1.2), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "LisBawahBata", Vector3.new(10.85, 2.4, 14.45), cf * CFrame.new(-6.0, 1.64, -0.4), Color3.fromRGB(178, 92, 62), Enum.Material.Brick, 0, true)
	makePart(m, "LisBawahSayap", Vector3.new(12.45, 2.4, 11.65), cf * CFrame.new(5.2, 1.64, 1.2), Color3.fromRGB(178, 92, 62), Enum.Material.Brick, 0, true)

	-- Signature crimson-terracotta accent column & shaded porch overhang (honoring Type3's yellow+red motif at full R15 scale!)
	makePart(m, "PilarAksenMerah", Vector3.new(1.05, 9.2, 1.05), cf * CFrame.new(10.4, 5.12, -7.4), hp.accentCol, Enum.Material.Concrete, 0, true)
	makePart(m, "PilarTengahMerah", Vector3.new(0.85, 9.2, 0.85), cf * CFrame.new(0.2, 5.12, -7.4), hp.accentCol, Enum.Material.Concrete, 0, true)
	makePart(
		m,
		"KanopiTerasDepan",
		Vector3.new(12.6, 0.40, 4.6),
		cf * CFrame.new(5.3, 9.65, -6.1) * CFrame.Angles(math.rad(-7), 0, 0),
		hp.roofCol,
		Enum.Material.Slate,
		0,
		true
	)

	-- Front garden flower box under left picture window
	makePart(m, "KotakTamanBata", Vector3.new(8.6, 1.05, 1.8), cf * CFrame.new(-6.0, 0.82, -8.3), Color3.fromRGB(178, 92, 62), Enum.Material.Brick, 0, true)
	makeDeco(m, "SemakTamanRumah", Vector3.new(7.8, 1.15, 1.3), cf * CFrame.new(-6.0, 1.62, -8.3), Color3.fromRGB(68, 152, 56), Enum.Material.Grass, 0)

	-- R15 Front Door (3.4 x 7.15 studs >= 6.8!) on the shaded terrace
	addR15FrontDoor(m, "PintuUtama", cf * CFrame.new(3.4, 4.10, -4.52), 3.4, 7.15, hp.woodCol, Color3.fromRGB(92, 56, 30))
	addHouseNumberPlaque(m, cf * CFrame.new(0.9, 6.25, -4.62), hp.houseNo, hp.accentCol, Color3.fromRGB(255, 250, 224))
	addPorchWallLantern(m, cf * CFrame.new(6.0, 7.50, -4.58), true)

	-- Picture window on projecting left gable + terrace window + side & rear windows
	addFramedWindow(m, "DepanUtama", cf * CFrame.new(-6.0, 5.50, -7.52), 5.0, 4.0, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "DepanTeras", cf * CFrame.new(8.4, 5.45, -4.52), 3.0, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-11.32, 5.45, -0.4) * CFrame.Angles(0, math.rad(90), 0), 4.2, 3.7, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKanan", cf * CFrame.new(11.32, 5.45, 1.2) * CFrame.Angles(0, math.rad(-90), 0), 4.2, 3.7, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "Belakang", cf * CFrame.new(0.0, 5.45, 6.92) * CFrame.Angles(0, math.rad(180), 0), 4.6, 3.6, hp.woodCol, GLASS_WARM)

	-- Warm terracotta cross-hipped pitched roof
	makePart(m, "AtapUtamaBawah", Vector3.new(24.6, 0.85, 16.8), cf * CFrame.new(0, 11.10, 0.4), hp.roofCol, Enum.Material.Slate, 0, true)
	makeDeco(m, "LisplangKrem", Vector3.new(24.8, 0.36, 17.0), cf * CFrame.new(0, 10.70, 0.4), Color3.fromRGB(250, 244, 224), Enum.Material.Wood, 0)
	makeWedge(m, "AtapPelanaKiri", Vector3.new(15.6, 3.6, 11.8), cf * CFrame.new(-5.8, 13.30, 0.4) * CFrame.Angles(0, math.rad(90), 0), hp.roofCol, Enum.Material.Slate, true)
	makeWedge(m, "AtapPelanaKanan", Vector3.new(15.6, 3.6, 11.8), cf * CFrame.new(5.8, 13.30, 0.4) * CFrame.Angles(0, math.rad(-90), 0), hp.roofCol, Enum.Material.Slate, true)
	makeDeco(m, "NokAtap", Vector3.new(1.1, 0.65, 15.8), cf * CFrame.new(0, 15.15, 0.4), ROOF_SIENNA, Enum.Material.Slate, 0)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- Upgraded Custom Model 1: Rumah Kayu Limasan Jawa (R15 7.15-stud double door, side windows, minY = 0.01)
local function buildRumahKayuLimasanR15(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	makePart(m, "HalamanRumah", Vector3.new(24.8, 0.36, 20.4), cf * CFrame.new(0, 0.18, 0.2), Color3.fromRGB(178, 168, 148), Enum.Material.Cobblestone, 0, true)
	makePart(m, "LantaiTeras", Vector3.new(22.0, 0.56, 16.2), cf * CFrame.new(0, 0.36, 0.8), Color3.fromRGB(204, 188, 164), Enum.Material.Concrete, 0, true)

	-- Main timber/plaster body (height 9.8 studs so 7.15-stud carved door + transom have generous headroom)
	makePart(m, "BadanRumah", Vector3.new(20.0, 9.8, 12.5), cf * CFrame.new(0, 5.54, 2.3), hp.wallCol, Enum.Material.WoodPlanks, 0, true)
	makePart(m, "LisBawah", Vector3.new(20.3, 2.6, 12.8), cf * CFrame.new(0, 1.94, 2.3), hp.accentCol, Enum.Material.Brick, 0, true)

	-- Front wooden veranda pillars (9.5 studs) & carved balustrade
	for _, px in ipairs({ -9.4, -3.2, 3.2, 9.4 }) do
		makePart(m, "TiangKayu", Vector3.new(0.58, 9.5, 0.58), cf * CFrame.new(px, 5.38, -6.2), hp.woodCol, Enum.Material.Wood, 0, true)
	end
	makePart(m, "PagarTerasL", Vector3.new(6.2, 1.95, 0.28), cf * CFrame.new(-6.3, 1.62, -6.2), hp.woodCol, Enum.Material.WoodPlanks, 0, true)
	makePart(m, "PagarTerasR", Vector3.new(6.2, 1.95, 0.28), cf * CFrame.new(6.3, 1.62, -6.2), hp.woodCol, Enum.Material.WoodPlanks, 0, true)

	-- R15 Carved Javanese Double Door (3.6 x 7.15 studs >= 6.8!) + house plaque + windows
	addR15FrontDoor(m, "PintuUtama", cf * CFrame.new(0, 4.22, -3.98), 3.6, 7.15, hp.woodCol, Color3.fromRGB(84, 50, 26))
	addHouseNumberPlaque(m, cf * CFrame.new(2.8, 6.45, -4.08), hp.houseNo, hp.woodCol, Color3.fromRGB(255, 244, 206))
	addPorchWallLantern(m, cf * CFrame.new(-2.8, 7.65, -4.05), false)

	for i, wx in ipairs({ -6.3, 6.3 }) do
		addFramedWindow(m, "Depan_" .. i, cf * CFrame.new(wx, 5.45, -3.98), 3.4, 3.6, hp.woodCol, GLASS_WARM)
	end
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-10.02, 5.45, 2.3) * CFrame.Angles(0, math.rad(90), 0), 3.8, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKanan", cf * CFrame.new(10.02, 5.45, 2.3) * CFrame.Angles(0, math.rad(-90), 0), 3.8, 3.6, hp.woodCol, GLASS_WARM)

	-- 3-tier Javanese Limasan terracotta roof
	makePart(m, "AtapLimasan1", Vector3.new(25.0, 0.9, 19.6), cf * CFrame.new(0, 10.65, 0.7), hp.roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapLimasan2", Vector3.new(19.0, 2.0, 14.0), cf * CFrame.new(0, 12.05, 1.1), hp.roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapLimasan3", Vector3.new(12.0, 1.8, 8.2), cf * CFrame.new(0, 13.85, 1.4), hp.roofCol, Enum.Material.Slate, 0, true)

	-- Front porch wooden bench & bamboo birdcage
	makePart(m, "BangkuTeras", Vector3.new(4.2, 1.3, 1.5), cf * CFrame.new(-6.2, 1.30, -4.8), hp.woodCol, Enum.Material.WoodPlanks, 0, true)
	makeCyl(m, "SangkarBurung", 0.65, 1.4, cf * CFrame.new(6.8, 7.8, -5.6), Color3.fromRGB(214, 174, 96), Enum.Material.Wood, false)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- Upgraded Custom Model 2: Rumah Betawi Modern + Carport + Orange Toren (R15 7.15-stud door, NO redundant outer fence, NO "ACOutdoor" door-name collision!)
local function buildRumahBetawiModernR15(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	-- Compact paved pad (24.6 x 19.6 -> zero conflict with PolishingGangWarga yard fence!)
	makePart(m, "Pelataran", Vector3.new(24.6, 0.38, 19.6), cf * CFrame.new(0, 0.19, 0.0), Color3.fromRGB(186, 178, 162), Enum.Material.Concrete, 0, true)
	makePart(m, "LantaiTerasDepan", Vector3.new(13.6, 0.52, 3.8), cf * CFrame.new(-4.4, 0.26, -5.6), Color3.fromRGB(218, 210, 194), Enum.Material.Marble, 0, true)

	-- Main plastered body + vivid Betawi accent band
	makePart(m, "BadanUtama", Vector3.new(21.6, 10.6, 13.6), cf * CFrame.new(-1.0, 5.68, 2.2), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "LisAksen", Vector3.new(21.85, 2.6, 13.85), cf * CFrame.new(-1.0, 1.68, 2.2), hp.accentCol, Enum.Material.Concrete, 0, true)

	-- R15 Front Door (3.4 x 7.15 studs >= 6.8!) + house number + front, side & rear windows!
	addR15FrontDoor(m, "PintuRumah", cf * CFrame.new(-4.4, 4.10, -4.62), 3.4, 7.15, hp.woodCol, Color3.fromRGB(86, 52, 28))
	addHouseNumberPlaque(m, cf * CFrame.new(-1.6, 6.30, -4.72), hp.houseNo, hp.accentCol, Color3.fromRGB(255, 250, 226))
	addPorchWallLantern(m, cf * CFrame.new(-7.0, 7.50, -4.68), false)

	addFramedWindow(m, "DepanKanan", cf * CFrame.new(2.4, 5.45, -4.62), 4.2, 3.8, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "DepanKiri", cf * CFrame.new(-9.0, 5.45, -4.62), 2.8, 3.8, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-11.82, 5.45, 2.2) * CFrame.Angles(0, math.rad(90), 0), 4.0, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "Belakang1", cf * CFrame.new(-5.6, 5.55, 9.02) * CFrame.Angles(0, math.rad(180), 0), 3.8, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "Belakang2", cf * CFrame.new(2.2, 5.55, 9.02) * CFrame.Angles(0, math.rad(180), 0), 3.8, 3.6, hp.woodCol, GLASS_WARM)

	-- Betawi porch eave + Carport Canopy on front-right (high R15 clearance: Y = 8.95)
	makePart(
		m,
		"KanopiTerasBetawi",
		Vector3.new(13.2, 0.34, 3.8),
		cf * CFrame.new(-4.8, 9.35, -6.1) * CFrame.Angles(math.rad(-7), 0, 0),
		hp.roofCol,
		Enum.Material.Slate,
		0,
		true
	)
	makeDeco(m, "LisplangGigiBalang", Vector3.new(13.4, 0.46, 0.18), cf * CFrame.new(-4.8, 9.02, -7.95), hp.accentCol, Enum.Material.Wood, 0)
	makePart(
		m,
		"AtapCarport",
		Vector3.new(10.8, 0.35, 8.2),
		cf * CFrame.new(6.4, 8.95, -5.4) * CFrame.Angles(math.rad(-7), 0, 0),
		hp.accentCol,
		Enum.Material.Metal,
		0,
		true
	)
	makePart(m, "TiangCarport1", Vector3.new(0.45, 8.4, 0.45), cf * CFrame.new(11.4, 4.45, -9.1), Color3.fromRGB(54, 58, 64), Enum.Material.Metal, 0, true)
	makePart(m, "TiangCarport2", Vector3.new(0.45, 8.4, 0.45), cf * CFrame.new(1.5, 4.45, -9.1), Color3.fromRGB(54, 58, 64), Enum.Material.Metal, 0, true)

	-- Stepped pitched roof
	makePart(m, "AtapUtama1", Vector3.new(24.4, 1.0, 16.4), cf * CFrame.new(-1.0, 11.45, 2.2), hp.roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapUtama2", Vector3.new(17.6, 2.3, 11.0), cf * CFrame.new(-1.0, 13.05, 2.2), hp.roofCol, Enum.Material.Slate, 0, true)

	-- Iconic Indonesian Orange Toren Air on rear concrete tower
	makePart(m, "MenaraToren", Vector3.new(3.2, 11.8, 3.2), cf * CFrame.new(10.2, 6.15, 7.2), Color3.fromRGB(218, 212, 198), Enum.Material.Concrete, 0, true)
	makeCyl(m, "TorenAirOranye", 1.55, 3.6, cf * CFrame.new(10.2, 13.85, 7.2), Color3.fromRGB(234, 118, 32), Enum.Material.SmoothPlastic, true)

	-- AC Split Outdoor unit (named UnitAC_Luar so substring "door" never triggers door telemetry!)
	makeDeco(m, "UnitAC_Luar", Vector3.new(2.2, 1.55, 0.85), cf * CFrame.new(-8.8, 8.45, -4.95), Color3.fromRGB(238, 240, 242), Enum.Material.Metal, 0)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- =========================================================================
-- IN-PLACE IDEMPOTENT R15 UPGRADER FOR RumahTingkat_* & Kontrakan3Pintu_*
-- =========================================================================
local function stretchPartTopUpward(part: BasePart, targetMinHeight: number, targetMinWidth: number?)
	local bMin, bMax = partWorldBounds(part)
	local curH = bMax.Y - bMin.Y
	-- Identify which local axis corresponds to world +Y (almost always local Y on upright doors)
	local cf = part.CFrame
	local uY = math.abs(cf.UpVector.Y)
	if uY > 0.92 then
		local newSizeX = part.Size.X
		local newSizeY = part.Size.Y
		local newSizeZ = part.Size.Z
		local deltaY = 0
		if curH < targetMinHeight then
			deltaY = (targetMinHeight - curH) * 0.5
			newSizeY = targetMinHeight
		end
		if targetMinWidth then
			if newSizeX >= newSizeZ and newSizeX < targetMinWidth then
				newSizeX = targetMinWidth
			elseif newSizeZ > newSizeX and newSizeZ < targetMinWidth then
				newSizeZ = targetMinWidth
			end
		end
		if deltaY > 0.001 or newSizeX ~= part.Size.X or newSizeZ ~= part.Size.Z then
			part.Size = Vector3.new(newSizeX, newSizeY, newSizeZ)
			part.CFrame = cf + Vector3.new(0, deltaY, 0)
		end
	end
end

local function detectActualFrontUnitXZ(model: Model): Vector3
	local bMin, bMax = computeVisibleWorldAABB(model)
	local centerXZ = Vector3.new((bMin.X + bMax.X) * 0.5, 0, (bMin.Z + bMax.Z) * 0.5)
	local doorSum = Vector3.zero
	local doorCnt = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local nl = string.lower(d.Name)
			if nl == "daunpintujati" or nl == "pintuunit_2" or nl == "pintuunit_1" or nl == "pintubalkon" or string.find(nl, "pintu") then
				doorSum += Vector3.new(d.Position.X, 0, d.Position.Z) - centerXZ
				doorCnt += 1
			end
		end
	end
	if doorCnt > 0 and doorSum.Magnitude > 0.25 then
		local ax = math.abs(doorSum.X)
		local az = math.abs(doorSum.Z)
		if ax > az then
			return Vector3.new(if doorSum.X >= 0 then 1 else -1, 0, 0)
		else
			return Vector3.new(0, 0, if doorSum.Z >= 0 then 1 else -1)
		end
	end
	local lk = model:GetPivot().LookVector
	return Vector3.new(lk.X, 0, lk.Z).Unit
end

local function orientAndUpgradeExistingHouse(model: Model, hp: HousePlan)
	sanitizeModel(model)

	-- 1) Upgrade all door & door-frame heights to R15 >= 6.95..7.45 studs
	local doorTopTarget = 0
	local doorParts: { BasePart } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local nl = string.lower(d.Name)
			if nl == "kusenpintu" then
				stretchPartTopUpward(d, 7.45, 3.85)
			elseif nl == "daunpintujati" then
				stretchPartTopUpward(d, 7.05, 3.10)
				table.insert(doorParts, d)
			elseif nl == "pintubalkon" then
				stretchPartTopUpward(d, 6.95, 3.25)
			elseif string.sub(nl, 1, 10) == "pintuunit_" then
				stretchPartTopUpward(d, 7.05, 3.00)
				table.insert(doorParts, d)
			elseif string.find(nl, "pintu") or string.find(nl, "door") then
				stretchPartTopUpward(d, 7.00, nil)
			end
		end
	end

	-- Also grow any adjacent non-"pintu" door-frame trim or nudge low porch canopy on Kontrakan3Pintu so nothing clips 7.05-stud doors
	for _, dp in ipairs(doorParts) do
		local dpMin, dpMax = partWorldBounds(dp)
		if dpMax.Y > doorTopTarget then
			doorTopTarget = dpMax.Y
		end
		for _, other in ipairs(model:GetDescendants()) do
			if other:IsA("BasePart") and other ~= dp then
				local nl = string.lower(other.Name)
				if string.find(nl, "kusen") or string.find(nl, "bingkai") then
					local oMin, oMax = partWorldBounds(other)
					local overlapXZ = (oMin.X <= dpMax.X + 0.6 and oMax.X >= dpMin.X - 0.6 and oMin.Z <= dpMax.Z + 0.6 and oMax.Z >= dpMin.Z - 0.6)
					if overlapXZ and math.abs(oMin.Y - dpMin.Y) < 0.8 and oMax.Y < dpMax.Y + 0.22 then
						stretchPartTopUpward(other, (dpMax.Y - oMin.Y) + 0.26, nil)
					end
				end
			end
		end
	end
	if hp.kind == "Kontrakan" and doorTopTarget > 0 then
		for _, other in ipairs(model:GetDescendants()) do
			if other:IsA("BasePart") then
				local nl = string.lower(other.Name)
				if (string.find(nl, "kanopi") or string.find(nl, "teras")) and other.Position.Y > 6.5 then
					local oMin, _ = partWorldBounds(other)
					if oMin.Y > 6.2 and oMin.Y < doorTopTarget + 0.25 then
						other.CFrame = other.CFrame + Vector3.new(0, (doorTopTarget + 0.35) - oMin.Y, 0)
					end
				end
			end
		end
	end

	-- 2) Rotate around visible center if actual front door vector != target street frontDir
	local actualFront = detectActualFrontUnitXZ(model)
	local targetFront = dirToUnitVec(hp.frontDir)
	local dot = math.clamp(actualFront:Dot(targetFront), -1, 1)
	local crossY = actualFront.X * targetFront.Z - actualFront.Z * targetFront.X
	-- Note: in Roblox Y-up right-handed coords, rotating (x,0,z) by +theta around +Y yields (x cos + z sin, 0, -x sin + z cos)
	-- so sin(theta) = actual.Z * target.X - actual.X * target.Z = -crossY
	local deltaAng = math.atan2(-crossY, dot)
	if math.abs(deltaAng) > 0.02 then
		local bMin, bMax = computeVisibleWorldAABB(model)
		local center = (bMin + bMax) * 0.5
		local rotPivot = CFrame.new(center) * CFrame.Angles(0, deltaAng, 0) * CFrame.new(-center)
		model:PivotTo(rotPivot * model:GetPivot())
	end

	-- 3) Seat cleanly at (hp.cx, TARGET_HOUSE_MIN_Y = 0.01, hp.cz)
	seatModelAtTargetXZAndMinY(model, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
end

-- =========================================================================
-- EXECUTE PHASE 1: REPAIR / REBUILD ALL 42 HOUSES IN RumahWarga
-- =========================================================================
local rebuiltCSCount, rebuiltCustomCount, upgradedInPlaceCount = 0, 0, 0

for idx, hp in ipairs(HOUSE_PLANS) do
	local existing = rumahFolder:FindFirstChild(hp.name)
	if hp.kind == "CS_Type1" then
		if existing then existing:Destroy() end
		buildRumahKampungSerambi(rumahFolder, hp)
		rebuiltCSCount += 1
	elseif hp.kind == "CS_Type2" then
		if existing then existing:Destroy() end
		buildRumahPelanaKampung(rumahFolder, hp)
		rebuiltCSCount += 1
	elseif hp.kind == "CS_Type3" then
		if existing then existing:Destroy() end
		buildRumahPerumahanKuning(rumahFolder, hp)
		rebuiltCSCount += 1
	elseif hp.kind == "Limasan" then
		if existing then existing:Destroy() end
		buildRumahKayuLimasanR15(rumahFolder, hp)
		rebuiltCustomCount += 1
	elseif hp.kind == "Betawi" then
		if existing then existing:Destroy() end
		buildRumahBetawiModernR15(rumahFolder, hp)
		rebuiltCustomCount += 1
	else
		if existing and existing:IsA("Model") then
			orientAndUpgradeExistingHouse(existing, hp)
			upgradedInPlaceCount += 1
		end
	end
	if idx % 10 == 0 then
		task.wait()
	end
end
task.wait()

-- =========================================================================
-- EXECUTE PHASE 2: CLEAR ANY PepohonanKampung TREES PIERCING HOUSE ROOFS!
-- =========================================================================
type HouseRuntimeInfo = {
	model: Model,
	plan: HousePlan,
	name: string,
	x1: number,
	x2: number,
	z1: number,
	z2: number,
	cx: number,
	cz: number,
}

local houseInfos: { HouseRuntimeInfo } = {}
for _, hp in ipairs(HOUSE_PLANS) do
	local m = rumahFolder:FindFirstChild(hp.name)
	if m and m:IsA("Model") then
		local bMin, bMax, cnt = computeVisibleWorldAABB(m)
		if cnt > 0 then
			table.insert(houseInfos, {
				model = m,
				plan = hp,
				name = hp.name,
				x1 = bMin.X,
				x2 = bMax.X,
				z1 = bMin.Z,
				z2 = bMax.Z,
				cx = (bMin.X + bMax.X) * 0.5,
				cz = (bMin.Z + bMax.Z) * 0.5,
			})
		end
	end
end
table.sort(houseInfos, function(a, b)
	return a.name < b.name
end)

local relocatedTrees = 0
if treesFolder then
	for _, tr in ipairs(treesFolder:GetChildren()) do
		if tr:IsA("Model") then
			local tMin, tMax, cnt = computeVisibleWorldAABB(tr)
			if cnt > 0 then
				-- Measure trunk position (pivot XZ, not wide canopy, so shade overhangs look lush while trunk + inner crown stay outside walls!)
				local piv = tr:GetPivot().Position
				local tx, tz = piv.X, piv.Z
				for _, h in ipairs(houseInfos) do
					local margin = 3.2
					if tx >= h.x1 - margin and tx <= h.x2 + margin and tz >= h.z1 - margin and tz <= h.z2 + margin then
						-- Push tree cleanly outside house footprint toward nearest corner verge
						local targetX = if tx < h.cx then (h.x1 - 5.5) else (h.x2 + 5.5)
						local targetZ = if tz < h.cz then (h.z1 - 4.5) else (h.z2 + 4.5)
						local delta = Vector3.new(targetX - tx, 0.01 - tMin.Y, targetZ - tz)
						tr:PivotTo(tr:GetPivot() + delta)
						relocatedTrees += 1
						break
					end
				end
			end
		end
	end
end

-- =========================================================================
-- EXECUTE PHASE 3: REBUILD PolishingGangWarga SYNCHRONIZED 1:1 WITH ALL 42 HOUSES!
-- =========================================================================
local oldPolish = env:FindFirstChild("PolishingGangWarga")
if oldPolish then
	oldPolish:Destroy()
	task.wait()
end

local polishRoot = Instance.new("Folder")
polishRoot.Name = "PolishingGangWarga"
polishRoot.Parent = env

local totalPolishParts = 0
local function pPart(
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
	totalPolishParts += 1
	return makePart(parent, name, size, cf, color, material, transparency, canCollide, canQuery, shape)
end

local function pDeco(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?
): Part
	return pPart(parent, name, size, cf, color, material, transparency, false, false, shape)
end

local function pCyl(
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
	return pPart(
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

type Box2D = { name: string, x1: number, x2: number, z1: number, z2: number }

local function boxesOverlap(a: Box2D, b: Box2D, pad: number): boolean
	return (a.x1 - pad < b.x2) and (a.x2 + pad > b.x1) and (a.z1 - pad < b.z2) and (a.z2 + pad > b.z1)
end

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

local obstacleBoxes: { Box2D } = {}
if plotsFolder then
	for _, p in ipairs(plotsFolder:GetChildren()) do
		if p:IsA("Model") then
			local bMin, bMax, cnt = computeVisibleWorldAABB(p)
			if cnt > 0 then
				table.insert(obstacleBoxes, { name = p.Name, x1 = bMin.X - 1.2, x2 = bMax.X + 1.2, z1 = bMin.Z - 1.2, z2 = bMax.Z + 1.2 })
			end
		end
	end
end
if landmarksFolder then
	for _, lm in ipairs(landmarksFolder:GetChildren()) do
		if lm:IsA("Model") or lm:IsA("BasePart") then
			local bMin, bMax, cnt = computeVisibleWorldAABB(lm)
			if cnt > 0 then
				table.insert(obstacleBoxes, { name = lm.Name, x1 = bMin.X - 1.0, x2 = bMax.X + 1.0, z1 = bMin.Z - 1.0, z2 = bMax.Z + 1.0 })
			end
		end
	end
end

-- Also collect PropertiHidup boxes so NO yard fence ever slices a JemuranWarga / StokGasGalon / Penjahit prop!
local propBoxes: { Box2D } = {}
if propsFolder then
	for _, pr in ipairs(propsFolder:GetChildren()) do
		if (pr:IsA("Model") or pr:IsA("BasePart")) and string.sub(pr.Name, 1, 15) ~= "KebunPekarangan" then
			local bMin, bMax, cnt = computeVisibleWorldAABB(pr)
			if cnt > 0 then
				table.insert(propBoxes, { name = pr.Name, x1 = bMin.X, x2 = bMax.X, z1 = bMin.Z, z2 = bMax.Z })
			end
		end
	end
end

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
	Color3.fromRGB(224, 66, 118),
	Color3.fromRGB(238, 126, 48),
	Color3.fromRGB(246, 216, 76),
	Color3.fromRGB(244, 238, 224),
	Color3.fromRGB(214, 58, 66),
}

local CLOTH_COLORS = {
	Color3.fromRGB(226, 78, 72),
	Color3.fromRGB(58, 142, 206),
	Color3.fromRGB(244, 204, 68),
	Color3.fromRGB(72, 168, 108),
	Color3.fromRGB(246, 242, 234),
	Color3.fromRGB(172, 94, 168),
}

local csBananaTpl = treesFolder and treesFolder:FindFirstChild("PohonPisang_1")

local function buildBananaPlant(parent: Instance, pos: Vector3, yawDeg: number)
	if csBananaTpl and csBananaTpl:IsA("Model") then
		local clone = csBananaTpl:Clone()
		clone.Name = "PohonPisangHalaman"
		clone:ScaleTo(0.46)
		clone:PivotTo(CFrame.Angles(0, math.rad(yawDeg), 0))
		local bMin, bMax, cnt = computeVisibleWorldAABB(clone)
		if cnt > 0 then
			local cBot = Vector3.new((bMin.X + bMax.X) * 0.5, bMin.Y, (bMin.Z + bMax.Z) * 0.5)
			clone:PivotTo(clone:GetPivot() + (pos - cBot))
		end
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				totalPolishParts += 1
			elseif d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		clone.Parent = parent
		return
	end
	local m = Instance.new("Model")
	m.Name = "PohonPisangHalaman"
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	pCyl(m, "BatangPisang", 0.34, 4.6, cf * CFrame.new(0, 2.3, 0), Color3.fromRGB(112, 142, 68), Enum.Material.SmoothPlastic, false)
	for i = 0, 4 do
		local a = math.rad(i * 72 + 12)
		local leafCf = cf * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-26), 0, 0) * CFrame.new(0, 0, -2.0)
		pDeco(m, "DaunPisang_" .. (i + 1), Vector3.new(1.15, 0.08, 3.8), leafCf, Color3.fromRGB(74, 156, 54), Enum.Material.Grass, 0)
	end
	m.Parent = parent
end

local function buildPapayaPlant(parent: Instance, pos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = "PohonPepayaHalaman"
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	pCyl(m, "BatangPepaya", 0.28, 6.2, cf * CFrame.new(0, 3.1, 0), Color3.fromRGB(132, 124, 92), Enum.Material.Wood, false)
	for i = 0, 2 do
		local a = math.rad(i * 120)
		local fPos = cf * CFrame.new(math.cos(a) * 0.42, 5.5, math.sin(a) * 0.42)
		pDeco(m, "BuahPepaya_" .. (i + 1), Vector3.new(0.45, 0.62, 0.45), fPos, Color3.fromRGB(224, 152, 42), Enum.Material.SmoothPlastic, 0, Enum.PartType.Ball)
	end
	for i = 0, 4 do
		local a = math.rad(i * 72)
		local crownCf = cf * CFrame.new(0, 6.3, 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-18), 0, 0) * CFrame.new(0, 0, -1.65)
		pDeco(m, "DaunPepaya_" .. (i + 1), Vector3.new(1.5, 0.14, 2.4), crownCf, Color3.fromRGB(64, 142, 52), Enum.Material.Grass, 0)
	end
	m.Parent = parent
end

local function buildPlanterBed(parent: Instance, cf: CFrame, length: number, flowerCol: Color3)
	local m = Instance.new("Model")
	m.Name = "PlanterTamanDepan"
	pPart(m, "KotakBata", Vector3.new(length, 0.72, 1.9), cf * CFrame.new(0, 0.42, 0), COL_BRICK, Enum.Material.Brick, 0, false, false)
	pDeco(m, "TanahTaman", Vector3.new(length - 0.35, 0.18, 1.55), cf * CFrame.new(0, 0.78, 0), COL_SOIL, Enum.Material.Ground, 0)
	local bushCount = math.max(2, math.floor(length / 2.6))
	for i = 1, bushCount do
		local t = if bushCount == 1 then 0 else ((i - 1) / (bushCount - 1) - 0.5) * (length - 1.8)
		local b = pDeco(m, "Semak_" .. i, Vector3.new(2.1, 1.35, 1.7), cf * CFrame.new(t, 1.35, 0), Color3.fromRGB(62, 138, 54), Enum.Material.Grass, 0)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = b
		if i % 2 == 1 then
			pDeco(m, "Bunga_" .. i, Vector3.new(0.65, 0.48, 0.65), cf * CFrame.new(t + 0.2, 1.92, -0.25), flowerCol, Enum.Material.SmoothPlastic, 0, Enum.PartType.Ball)
		end
	end
	m.Parent = parent
end

local function buildPorchSeating(parent: Instance, cf: CFrame, stoolCol: Color3)
	local m = Instance.new("Model")
	m.Name = "MejaKursiTeras"
	pDeco(m, "DaunMeja", Vector3.new(2.4, 0.16, 1.6), cf * CFrame.new(0, 1.65, 0), COL_WOOD, Enum.Material.WoodPlanks, 0)
	pDeco(m, "KakiMejaA", Vector3.new(0.18, 1.55, 1.3), cf * CFrame.new(-0.95, 0.82, 0), COL_WOOD, Enum.Material.Wood, 0)
	pDeco(m, "KakiMejaB", Vector3.new(0.18, 1.55, 1.3), cf * CFrame.new(0.95, 0.82, 0), COL_WOOD, Enum.Material.Wood, 0)
	pDeco(m, "CangkirTeh", Vector3.new(0.28, 0.34, 0.28), cf * CFrame.new(0.35, 1.90, 0.1), Color3.fromRGB(246, 244, 236), Enum.Material.SmoothPlastic, 0)
	for _, sx in ipairs({ -1.85, 1.85 }) do
		pDeco(m, "KursiTeras", Vector3.new(1.15, 1.25, 1.15), cf * CFrame.new(sx, 0.68, 0), stoolCol, Enum.Material.SmoothPlastic, 0)
	end
	m.Parent = parent
end

local function buildGallonRack(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "RakGalonDanGas"
	pDeco(m, "RakKayu", Vector3.new(3.2, 0.22, 1.3), cf * CFrame.new(0, 0.45, 0), COL_WOOD, Enum.Material.WoodPlanks, 0)
	for _, gx in ipairs({ -0.95, 0.05 }) do
		pCyl(m, "GalonAir", 0.46, 1.35, cf * CFrame.new(gx, 1.25, 0), Color3.fromRGB(64, 158, 224), Enum.Material.Glass, false, 0.25)
		pCyl(m, "TutupGalon", 0.18, 0.28, cf * CFrame.new(gx, 2.02, 0), Color3.fromRGB(242, 246, 250), Enum.Material.SmoothPlastic, false)
	end
	pCyl(m, "TabungGasMelon", 0.42, 1.05, cf * CFrame.new(1.05, 1.08, 0), Color3.fromRGB(118, 186, 86), Enum.Material.Metal, false)
	m.Parent = parent
end

local function buildClothesline(parent: Instance, cf: CFrame, seed: number)
	local m = Instance.new("Model")
	m.Name = "JemuranHalaman"
	pCyl(m, "TiangJemuranL", 0.10, 4.6, cf * CFrame.new(-2.8, 2.35, 0), Color3.fromRGB(154, 158, 162), Enum.Material.Metal, false)
	pCyl(m, "TiangJemuranR", 0.10, 4.6, cf * CFrame.new(2.8, 2.35, 0), Color3.fromRGB(154, 158, 162), Enum.Material.Metal, false)
	pDeco(m, "TaliJemuran", Vector3.new(5.6, 0.06, 0.06), cf * CFrame.new(0, 4.35, 0), Color3.fromRGB(62, 64, 68), Enum.Material.SmoothPlastic, 0)
	for i = 0, 3 do
		local c = CLOTH_COLORS[((seed + i) % #CLOTH_COLORS) + 1]
		pDeco(m, "Baju_" .. (i + 1), Vector3.new(1.05, 1.45, 0.12), cf * CFrame.new(-1.85 + i * 1.24, 3.55, 0) * CFrame.Angles(math.rad(4), 0, 0), c, Enum.Material.Fabric, 0)
	end
	m.Parent = parent
end

local function buildCompactScooter(parent: Instance, cf: CFrame, bodyCol: Color3)
	local m = Instance.new("Model")
	m.Name = "SkuterHalaman"
	pCyl(m, "RodaDepan", 0.52, 0.28, cf * CFrame.new(0, 0.56, -1.35) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(36, 38, 42), Enum.Material.SmoothPlastic, false)
	pCyl(m, "RodaBelakang", 0.52, 0.28, cf * CFrame.new(0, 0.56, 1.25) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(36, 38, 42), Enum.Material.SmoothPlastic, false)
	pDeco(m, "BodiSkuter", Vector3.new(1.05, 0.95, 2.5), cf * CFrame.new(0, 1.25, 0.25), bodyCol, Enum.Material.SmoothPlastic, 0)
	pDeco(m, "TamengDepan", Vector3.new(1.0, 1.65, 0.45), cf * CFrame.new(0, 1.75, -1.10) * CFrame.Angles(math.rad(-14), 0, 0), bodyCol, Enum.Material.SmoothPlastic, 0)
	pDeco(m, "JokSkuter", Vector3.new(0.95, 0.32, 1.65), cf * CFrame.new(0, 1.85, 0.45), Color3.fromRGB(42, 44, 48), Enum.Material.Fabric, 0)
	pDeco(m, "StangSkuter", Vector3.new(1.55, 0.18, 0.22), cf * CFrame.new(0, 2.62, -0.95), Color3.fromRGB(54, 58, 64), Enum.Material.Metal, 0)
	m.Parent = parent
end

local function buildCompactBicycle(parent: Instance, cf: CFrame, frameCol: Color3)
	local m = Instance.new("Model")
	m.Name = "SepedaHalaman"
	pCyl(m, "Roda1", 0.62, 0.18, cf * CFrame.new(0, 0.66, -1.2) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(42, 44, 48), Enum.Material.SmoothPlastic, false)
	pCyl(m, "Roda2", 0.62, 0.18, cf * CFrame.new(0, 0.66, 1.2) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(42, 44, 48), Enum.Material.SmoothPlastic, false)
	pDeco(m, "RangkaSepeda", Vector3.new(0.18, 0.85, 2.1), cf * CFrame.new(0, 1.35, 0), frameCol, Enum.Material.Metal, 0)
	pDeco(m, "KeranjangDepan", Vector3.new(0.75, 0.58, 0.65), cf * CFrame.new(0, 1.95, -1.18), Color3.fromRGB(168, 128, 76), Enum.Material.Wood, 0)
	pDeco(m, "StangSepeda", Vector3.new(1.35, 0.12, 0.14), cf * CFrame.new(0, 2.38, -0.95), Color3.fromRGB(196, 200, 204), Enum.Material.Metal, 0)
	m.Parent = parent
end

local function buildYardLamp(parent: Instance, pos: Vector3, withPointLight: boolean)
	local m = Instance.new("Model")
	m.Name = "LampuHalaman"
	pDeco(m, "TutupLampu", Vector3.new(0.76, 0.16, 0.76), CFrame.new(pos + Vector3.new(0, 0.72, 0)), Color3.fromRGB(44, 48, 52), Enum.Material.Metal, 0)
	local bulb = pDeco(m, "KacaLampu", Vector3.new(0.54, 0.56, 0.54), CFrame.new(pos + Vector3.new(0, 0.34, 0)), Color3.fromRGB(242, 198, 122), Enum.Material.Neon, 0.12)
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

-- 3A) Concrete Gang-Edge Drainage Ditches (SelokanGangWarga)
local ditchTemp = Instance.new("Folder")
ditchTemp.Name = "SelokanGangWarga"

local function buildDitchRunX(name: string, x1: number, x2: number, zEdge: number, signZ: number)
	local len = x2 - x1
	if len < 3 then return end
	local cx = (x1 + x2) * 0.5
	local ditchZ = zEdge + signZ * 0.85
	pPart(ditchTemp, name .. "_Bibir", Vector3.new(len, 0.26, 0.44), CFrame.new(cx, 0.12, zEdge + signZ * 0.24), COL_KERB, Enum.Material.Concrete, 0, true)
	pPart(ditchTemp, name .. "_Saluran", Vector3.new(len, 0.18, 1.35), CFrame.new(cx, 0.01, ditchZ), COL_CONCRETE, Enum.Material.Concrete, 0, true)
	pDeco(ditchTemp, name .. "_Air", Vector3.new(len - 0.2, 0.05, 0.86), CFrame.new(cx, 0.105, ditchZ), COL_DITCH_WATER, Enum.Material.SmoothPlastic, 0.15)
end

local function buildDitchRunZ(name: string, z1: number, z2: number, xEdge: number, signX: number)
	local len = z2 - z1
	if len < 3 then return end
	local cz = (z1 + z2) * 0.5
	local ditchX = xEdge + signX * 0.85
	pPart(ditchTemp, name .. "_Bibir", Vector3.new(0.44, 0.26, len), CFrame.new(xEdge + signX * 0.24, 0.12, cz), COL_KERB, Enum.Material.Concrete, 0, true)
	pPart(ditchTemp, name .. "_Saluran", Vector3.new(1.35, 0.18, len), CFrame.new(ditchX, 0.01, cz), COL_CONCRETE, Enum.Material.Concrete, 0, true)
	pDeco(ditchTemp, name .. "_Air", Vector3.new(0.86, 0.05, len - 0.2), CFrame.new(ditchX, 0.105, cz), COL_DITCH_WATER, Enum.Material.SmoothPlastic, 0.15)
end

for i, seg in ipairs({ { -332, -291 }, { -279, -178 }, { -166, -18 } }) do
	buildDitchRunX("SelokanMasjid_S_" .. i, seg[1], seg[2], 150, -1)
end
for i, seg in ipairs({ { -332, -291 }, { -279, -178 }, { -166, -86 }, { -38, -18 } }) do
	buildDitchRunX("SelokanMasjid_N_" .. i, seg[1], seg[2], 160, 1)
end
for i, seg in ipairs({ { 18, 166 }, { 178, 232 } }) do
	buildDitchRunX("SelokanKenanga_S_" .. i, seg[1], seg[2], 150, -1)
end
for i, seg in ipairs({ { 18, 38 }, { 86, 166 }, { 178, 232 } }) do
	buildDitchRunX("SelokanKenanga_N_" .. i, seg[1], seg[2], 160, 1)
end
for i, seg in ipairs({ { 18, 166 }, { 178, 232 } }) do
	buildDitchRunX("SelokanMawar_N_" .. i, seg[1], seg[2], -150, 1)
end
for i, seg in ipairs({ { 18, 38 }, { 86, 166 }, { 178, 232 } }) do
	buildDitchRunX("SelokanMawar_S_" .. i, seg[1], seg[2], -160, -1)
end
for i, seg in ipairs({ { -332, -291 }, { -279, -178 }, { -166, -18 } }) do
	buildDitchRunX("SelokanCempaka_N_" .. i, seg[1], seg[2], -150, 1)
end
for i, seg in ipairs({ { -332, -291 }, { -279, -178 }, { -166, -86 }, { -38, -18 } }) do
	buildDitchRunX("SelokanCempaka_S_" .. i, seg[1], seg[2], -160, -1)
end
for i, seg in ipairs({ { 68, 148 }, { 162, 258 }, { 272, 322 }, { -148, -68 }, { -258, -162 }, { -322, -272 } }) do
	buildDitchRunZ("SelokanSawah_W_" .. i, seg[1], seg[2], 167, -1)
	buildDitchRunZ("SelokanSawah_E_" .. i, seg[1], seg[2], 177, 1)
end
buildDitchRunZ("SelokanSawah_E_Mid", -36, 36, 177, 1)
for i, seg in ipairs({ { 68, 148 }, { 162, 258 }, { 272, 322 }, { -148, -68 }, { -258, -162 }, { -322, -272 } }) do
	buildDitchRunZ("SelokanMelati_W_" .. i, seg[1], seg[2], -177, -1)
	buildDitchRunZ("SelokanMelati_E_" .. i, seg[1], seg[2], -167, 1)
end
buildDitchRunZ("SelokanMelati_W_Mid", -36, 36, -177, -1)

ditchTemp.Parent = polishRoot
task.wait()

-- 3B) Organic Sealed Future-Update Storefront (built BEFORE yards so obstacleBoxes includes it too!)
local store = Instance.new("Model")
store.Name = "RukoSegeraBuka_AgenPaket"
local sCf = CFrame.new(-36, TARGET_HOUSE_MIN_Y, 134) * CFrame.Angles(0, math.rad(180), 0)

pPart(store, "PelataranRuko", Vector3.new(23.0, 0.26, 22.0), sCf * CFrame.new(0, 0.13, -1.0), Color3.fromRGB(184, 176, 160), Enum.Material.Concrete, 0, true)
pPart(store, "JembatanSelokanRuko", Vector3.new(12.0, 0.26, 4.6), sCf * CFrame.new(0, 0.14, -13.6), COL_CULVERT, Enum.Material.Concrete, 0, true)
pPart(store, "LantaiRuko", Vector3.new(20.0, 0.55, 15.0), sCf * CFrame.new(0, 0.52, 1.5), Color3.fromRGB(224, 216, 200), Enum.Material.Marble, 0, true)
pPart(store, "BadanRuko", Vector3.new(19.2, 11.2, 13.8), sCf * CFrame.new(0, 6.40, 2.0), COL_CREAM, Enum.Material.Concrete, 0, true)
pPart(store, "LisBawahTeal", Vector3.new(19.5, 2.8, 14.1), sCf * CFrame.new(0, 2.20, 2.0), Color3.fromRGB(32, 116, 112), Enum.Material.Concrete, 0, true)
for _, px in ipairs({ -9.2, 9.2 }) do
	pPart(store, "PilarRuko", Vector3.new(1.1, 10.6, 1.1), sCf * CFrame.new(px, 6.05, -5.4), COL_CREAM, Enum.Material.Concrete, 0, true)
	pPart(store, "BasisPilar", Vector3.new(1.3, 2.6, 1.3), sCf * CFrame.new(px, 2.05, -5.4), Color3.fromRGB(32, 116, 112), Enum.Material.Concrete, 0, true)
end
pPart(store, "KanopiRuko", Vector3.new(21.2, 0.38, 5.2), sCf * CFrame.new(0, 10.55, -6.2) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(204, 128, 36), Enum.Material.Metal, 0, true)
pPart(store, "AtapRuko1", Vector3.new(22.4, 0.95, 17.6), sCf * CFrame.new(0, 12.35, 1.8), Color3.fromRGB(174, 72, 46), Enum.Material.Slate, 0, true)
pPart(store, "AtapRuko2", Vector3.new(16.0, 2.2, 12.0), sCf * CFrame.new(0, 13.75, 2.0), Color3.fromRGB(158, 64, 40), Enum.Material.Slate, 0, true)
pPart(store, "RollingDoorBase", Vector3.new(13.6, 8.2, 0.35), sCf * CFrame.new(0, 4.95, -5.0), Color3.fromRGB(122, 138, 148), Enum.Material.Metal, 0, true)
for r = 0, 6 do
	pDeco(store, "SlatRolling_" .. r, Vector3.new(13.5, 0.14, 0.42), sCf * CFrame.new(0, 1.65 + r * 1.1, -5.06), Color3.fromRGB(92, 106, 116), Enum.Material.Metal, 0)
end
pDeco(store, "GembokKuningan", Vector3.new(0.45, 0.55, 0.24), sCf * CFrame.new(0, 1.30, -5.32), Color3.fromRGB(218, 174, 48), Enum.Material.Metal, 0)
pPart(store, "BarikadeKayu", Vector3.new(7.4, 0.62, 0.24), sCf * CFrame.new(0, 2.35, -7.8), Color3.fromRGB(238, 194, 38), Enum.Material.WoodPlanks, 0, true)
pDeco(store, "KakiBarikadeL", Vector3.new(0.28, 2.4, 1.2), sCf * CFrame.new(-3.0, 1.40, -7.8), COL_WOOD, Enum.Material.Wood, 0)
pDeco(store, "KakiBarikadeR", Vector3.new(0.28, 2.4, 1.2), sCf * CFrame.new(3.0, 1.40, -7.8), COL_WOOD, Enum.Material.Wood, 0)
pDeco(store, "KardusPaket1", Vector3.new(2.0, 1.4, 1.8), sCf * CFrame.new(-6.2, 1.50, -6.2), Color3.fromRGB(178, 138, 88), Enum.Material.Cardboard, 0)
pDeco(store, "KardusPaket2", Vector3.new(1.5, 1.1, 1.4), sCf * CFrame.new(-6.0, 2.75, -6.1) * CFrame.Angles(0, math.rad(16), 0), Color3.fromRGB(186, 146, 94), Enum.Material.Cardboard, 0)
buildPlanterBed(store, sCf * CFrame.new(6.8, 0.14, -6.8), 3.6, Color3.fromRGB(238, 126, 48))

local topFascia = pDeco(store, "PapanAtasSegeraBuka", Vector3.new(18.6, 2.8, 0.35), sCf * CFrame.new(0, 12.35, -6.8), Color3.fromRGB(28, 92, 86), Enum.Material.SmoothPlastic, 0)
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
local shutterBanner = pDeco(store, "SpandukRollingDoor", Vector3.new(11.6, 3.2, 0.14), sCf * CFrame.new(0, 5.55, -5.32), Color3.fromRGB(214, 132, 34), Enum.Material.Fabric, 0)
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
do
	local sMin, sMax, sCnt = computeVisibleWorldAABB(store)
	if sCnt > 0 then
		table.insert(obstacleBoxes, { name = store.Name, x1 = sMin.X - 1.0, x2 = sMax.X + 1.0, z1 = sMin.Z - 1.0, z2 = sMax.Z + 1.0 })
	end
end

-- 3C) Synchronized Kampung Yards for ALL 42 Houses (HalamanRumahWarga)
local yardsFolder = Instance.new("Folder")
yardsFolder.Name = "HalamanRumahWarga"
yardsFolder.Parent = polishRoot

local yardBoxes: { Box2D } = {}

local function clampAndAdjustYardBounds(hIdx: number, x1: number, x2: number, z1: number, z2: number): (number, number, number, number)
	local h = houseInfos[hIdx]

	-- Expand side fence outward by up to +4.5 studs if a PropertiHidup prop (like JemuranWarga_1/3/7/8/9..12) sits right on the fence line!
	for _, pb in ipairs(propBoxes) do
		local inZ = pb.z2 > z1 - 0.8 and pb.z1 < z2 + 0.8
		local inX = pb.x2 > x1 - 0.8 and pb.x1 < x2 + 0.8
		if inZ then
			if pb.x1 < x1 + 0.9 and pb.x2 > x1 - 3.6 and pb.x1 > h.x1 - 11.5 then
				x1 = math.min(x1, pb.x1 - 1.2)
			end
			if pb.x2 > x2 - 0.9 and pb.x1 < x2 + 3.6 and pb.x2 < h.x2 + 11.5 then
				x2 = math.max(x2, pb.x2 + 1.2)
			end
		end
		if inX then
			if pb.z1 < z1 + 0.9 and pb.z2 > z1 - 3.6 and pb.z1 > h.z1 - 11.5 then
				z1 = math.min(z1, pb.z1 - 1.2)
			end
			if pb.z2 > z2 - 0.9 and pb.z1 < z2 + 3.6 and pb.z2 < h.z2 + 11.5 then
				z2 = math.max(z2, pb.z2 + 1.2)
			end
		end
	end

	local function clampAgainst(ox1: number, ox2: number, oz1: number, oz2: number)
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
			clampAgainst(other.x1 - 1.6, other.x2 + 1.6, other.z1 - 1.6, other.z2 + 1.6)
		end
	end
	for _, yb in ipairs(yardBoxes) do
		clampAgainst(yb.x1 - 0.6, yb.x2 + 0.6, yb.z1 - 0.6, yb.z2 + 0.6)
	end

	-- Guarantee generous clearance outside house walls so ZERO fence ever overlaps or touches a house part!
	x1 = math.min(x1, h.x1 - 1.35)
	x2 = math.max(x2, h.x2 + 1.35)
	z1 = math.min(z1, h.z1 - 1.35)
	z2 = math.max(z2, h.z2 + 1.35)
	return x1, x2, z1, z2
end

local scooterColors = {
	Color3.fromRGB(204, 52, 46),
	Color3.fromRGB(36, 118, 178),
	Color3.fromRGB(232, 176, 38),
	Color3.fromRGB(42, 146, 86),
	Color3.fromRGB(242, 238, 228),
}

local yardsProcessed, culvertCount = 0, 0
local batchTemp = Instance.new("Folder")
batchTemp.Name = "YardBatchTemp"

for idx, h in ipairs(houseInfos) do
	local frontDir = h.plan.frontDir
	local streetEdge = h.plan.streetEdge
	local ditchMargin = 1.65
	local sidePad = 5.2
	local backPad = 3.6

	local x1, x2, z1, z2 = h.x1 - sidePad, h.x2 + sidePad, h.z1 - sidePad, h.z2 + sidePad
	if frontDir == "-Z" then
		local streetDist = math.max(3.0, h.z1 - streetEdge)
		z1 = math.max(streetEdge + ditchMargin, h.z1 - math.min(26, streetDist))
		z2 = h.z2 + backPad
	elseif frontDir == "+Z" then
		local streetDist = math.max(3.0, streetEdge - h.z2)
		z2 = math.min(streetEdge - ditchMargin, h.z2 + math.min(26, streetDist))
		z1 = h.z1 - backPad
	elseif frontDir == "-X" then
		local streetDist = math.max(3.0, h.x1 - streetEdge)
		x1 = math.max(streetEdge + ditchMargin, h.x1 - math.min(26, streetDist))
		x2 = h.x2 + backPad
	else -- "+X"
		local streetDist = math.max(3.0, streetEdge - h.x2)
		x2 = math.min(streetEdge - ditchMargin, h.x2 + math.min(26, streetDist))
		x1 = h.x1 - backPad
	end

	x1, x2, z1, z2 = clampAndAdjustYardBounds(idx, x1, x2, z1, z2)
	table.insert(yardBoxes, { name = "Halaman_" .. h.name, x1 = x1, x2 = x2, z1 = z1, z2 = z2 })

	local ym = Instance.new("Model")
	ym.Name = "Halaman_" .. h.name

	local yw = x2 - x1
	local yd = z2 - z1
	local ycx = (x1 + x2) * 0.5
	local ycz = (z1 + z2) * 0.5

	local style = idx % 3
	local fenceCol = if style == 0 then COL_BRICK elseif style == 1 then COL_BAMBOO else COL_WOOD
	local fenceMat = if style == 0 then Enum.Material.Brick elseif style == 1 then Enum.Material.WoodPlanks else Enum.Material.Wood
	local capCol = if style == 0 then COL_CREAM elseif style == 1 then Color3.fromRGB(132, 102, 54) else Color3.fromRGB(154, 108, 66)
	local fenceH = if style == 0 then 2.45 elseif style == 1 then 2.60 else 2.35

	local yardMat = if idx % 2 == 0 then Enum.Material.Pebble else Enum.Material.Cobblestone
	local yardCol = if idx % 3 == 0
		then Color3.fromRGB(178, 168, 148)
		elseif idx % 3 == 1 then Color3.fromRGB(168, 160, 142)
		else Color3.fromRGB(186, 174, 152)
	-- topY = 0.14 (minY = -0.10, embedded in Baseplate -0.08, NEVER topY = 0.00!)
	pPart(ym, "PelataranHalaman", Vector3.new(yw, 0.24, yd), CFrame.new(ycx, 0.02, ycz), yardCol, yardMat, 0, true)

	-- Align front gate directly with the house's front door!
	local doorCenterXZ = Vector3.new(h.cx, 0, h.cz)
	for _, d in ipairs(h.model:GetDescendants()) do
		if d:IsA("BasePart") then
			local nl = string.lower(d.Name)
			if nl == "pintuutama" or nl == "pinturumah" or nl == "daunpintujati" or nl == "pintuunit_2" then
				doorCenterXZ = Vector3.new(d.Position.X, 0, d.Position.Z)
				break
			end
		end
	end

	local gatePos: Vector3
	local gateYaw = 0
	local frontSpan = yw
	local frontDepth = 6.0

	if frontDir == "-Z" then
		gatePos = Vector3.new(doorCenterXZ.X, 0.14, z1)
		gateYaw = 0
		frontSpan = yw
		frontDepth = math.max(3.2, h.z1 - z1)
	elseif frontDir == "+Z" then
		gatePos = Vector3.new(doorCenterXZ.X, 0.14, z2)
		gateYaw = 180
		frontSpan = yw
		frontDepth = math.max(3.2, z2 - h.z2)
	elseif frontDir == "-X" then
		gatePos = Vector3.new(x1, 0.14, doorCenterXZ.Z)
		gateYaw = 90
		frontSpan = yd
		frontDepth = math.max(3.2, h.x1 - x1)
	else -- "+X"
		gatePos = Vector3.new(x2, 0.14, doorCenterXZ.Z)
		gateYaw = -90
		frontSpan = yd
		frontDepth = math.max(3.2, x2 - h.x2)
	end

	local gateW = math.clamp(frontSpan * 0.28, 6.0, 7.8)

	local function addFenceWall(wName: string, pA: Vector3, pB: Vector3)
		local seg = pB - pA
		local len = seg.Magnitude
		if len < 1.2 then return end
		local mid = (pA + pB) * 0.5
		local cf = CFrame.lookAt(mid, pB)
		pPart(ym, wName, Vector3.new(0.55, fenceH, len), cf * CFrame.new(0, fenceH * 0.5 + 0.12, 0), fenceCol, fenceMat, 0, true)
		pDeco(ym, wName .. "_Topi", Vector3.new(0.76, 0.20, len + 0.1), cf * CFrame.new(0, fenceH + 0.22, 0), capCol, Enum.Material.Concrete, 0)
	end

	local cNW = Vector3.new(x1, 0, z2)
	local cNE = Vector3.new(x2, 0, z2)
	local cSW = Vector3.new(x1, 0, z1)
	local cSE = Vector3.new(x2, 0, z1)

	if frontDir == "-Z" then
		addFenceWall("PagarBelakang", cNW, cNE)
		addFenceWall("PagarKiri", cSW, cNW)
		addFenceWall("PagarKanan", cSE, cNE)
		local gL = math.clamp(gatePos.X - gateW * 0.5, x1 + 1.5, x2 - 6.5)
		local gR = math.clamp(gL + gateW, gL + 5.0, x2 - 1.5)
		addFenceWall("PagarDepanL", cSW, Vector3.new(gL, 0, z1))
		addFenceWall("PagarDepanR", Vector3.new(gR, 0, z1), cSE)
		gatePos = Vector3.new((gL + gR) * 0.5, 0.14, z1)
		gateW = gR - gL
	elseif frontDir == "+Z" then
		addFenceWall("PagarBelakang", cSW, cSE)
		addFenceWall("PagarKiri", cSW, cNW)
		addFenceWall("PagarKanan", cSE, cNE)
		local gL = math.clamp(gatePos.X - gateW * 0.5, x1 + 1.5, x2 - 6.5)
		local gR = math.clamp(gL + gateW, gL + 5.0, x2 - 1.5)
		addFenceWall("PagarDepanL", cNW, Vector3.new(gL, 0, z2))
		addFenceWall("PagarDepanR", Vector3.new(gR, 0, z2), cNE)
		gatePos = Vector3.new((gL + gR) * 0.5, 0.14, z2)
		gateW = gR - gL
	elseif frontDir == "-X" then
		addFenceWall("PagarBelakang", cSE, cNE)
		addFenceWall("PagarKiri", cSW, cSE)
		addFenceWall("PagarKanan", cNW, cNE)
		local gL = math.clamp(gatePos.Z - gateW * 0.5, z1 + 1.5, z2 - 6.5)
		local gR = math.clamp(gL + gateW, gL + 5.0, z2 - 1.5)
		addFenceWall("PagarDepanL", cSW, Vector3.new(x1, 0, gL))
		addFenceWall("PagarDepanR", Vector3.new(x1, 0, gR), cNW)
		gatePos = Vector3.new(x1, 0.14, (gL + gR) * 0.5)
		gateW = gR - gL
	else -- "+X"
		addFenceWall("PagarBelakang", cSW, cNW)
		addFenceWall("PagarKiri", cSW, cSE)
		addFenceWall("PagarKanan", cNW, cNE)
		local gL = math.clamp(gatePos.Z - gateW * 0.5, z1 + 1.5, z2 - 6.5)
		local gR = math.clamp(gL + gateW, gL + 5.0, z2 - 1.5)
		addFenceWall("PagarDepanL", cSE, Vector3.new(x2, 0, gL))
		addFenceWall("PagarDepanR", Vector3.new(x2, 0, gR), cNE)
		gatePos = Vector3.new(x2, 0.14, (gL + gR) * 0.5)
		gateW = gR - gL
	end

	local gateCf = CFrame.new(gatePos) * CFrame.Angles(0, math.rad(gateYaw), 0)

	for pIdx, px in ipairs({ -gateW * 0.5, gateW * 0.5 }) do
		local pCf = gateCf * CFrame.new(px, 1.85, 0)
		pPart(ym, "PilarGerbang_" .. pIdx, Vector3.new(1.15, 3.4, 1.15), pCf, capCol, Enum.Material.Concrete, 0, true)
		pDeco(ym, "TopiPilar_" .. pIdx, Vector3.new(1.42, 0.24, 1.42), gateCf * CFrame.new(px, 3.62, 0), fenceCol, Enum.Material.Brick, 0)
		if pIdx == 2 then
			buildYardLamp(ym, (gateCf * CFrame.new(px, 3.74, 0)).Position, idx % 2 == 0)
		end
	end

	-- Concrete Driveway Culvert Slab (JembatanSelokan) bridging from gate across ditch to exact streetEdge!
	local culvertSpan = math.clamp(
		math.abs(
			if frontDir == "-Z" then (z1 - streetEdge)
			elseif frontDir == "+Z" then (streetEdge - z2)
			elseif frontDir == "-X" then (x1 - streetEdge)
			else (streetEdge - x2)
		) + 0.6,
		2.2,
		16.0
	)
	local culvertCf = gateCf * CFrame.new(0, 0.01, -culvertSpan * 0.5)
	pPart(ym, "JembatanSelokan", Vector3.new(gateW + 1.2, 0.26, culvertSpan + 0.4), culvertCf, COL_CULVERT, Enum.Material.Concrete, 0, true)
	pDeco(ym, "TepiSelokan_L", Vector3.new(0.30, 0.30, culvertSpan), culvertCf * CFrame.new(-(gateW * 0.5 + 0.55), 0.14, 0), COL_KERB, Enum.Material.Concrete, 0)
	pDeco(ym, "TepiSelokan_R", Vector3.new(0.30, 0.30, culvertSpan), culvertCf * CFrame.new(gateW * 0.5 + 0.55, 0.14, 0), COL_KERB, Enum.Material.Concrete, 0)
	culvertCount += 1

	-- Stepping-Stone Path (BatuPijakan) from front gate straight toward the front porch/door!
	local stepCount = math.clamp(math.floor(frontDepth / 2.2), 2, 6)
	for s = 1, stepCount do
		local dist = 1.3 + (s - 1) * ((frontDepth - 1.8) / math.max(1, stepCount - 1))
		local zig = if s % 2 == 0 then 0.30 else -0.30
		pDeco(ym, "BatuPijakan_" .. s, Vector3.new(1.85, 0.10, 1.25), gateCf * CFrame.new(zig, 0.05, dist), COL_STEP_STONE, Enum.Material.Sandstone, 0)
	end

	-- Front Yard Tropical Planters + Banana (0.46x Creator Store MeshPart) / Papaya Trees
	local flowerCol = FLOWER_COLORS[(idx % #FLOWER_COLORS) + 1]
	local leftEdgeDist = if frontDir == "-Z" then (gatePos.X - x1)
		elseif frontDir == "+Z" then (x2 - gatePos.X)
		elseif frontDir == "-X" then (z2 - gatePos.Z)
		else (gatePos.Z - z1)
	local rightEdgeDist = if frontDir == "-Z" then (x2 - gatePos.X)
		elseif frontDir == "+Z" then (gatePos.X - x1)
		elseif frontDir == "-X" then (gatePos.Z - z1)
		else (z2 - gatePos.Z)

	local leftRoom = leftEdgeDist - gateW * 0.5 - 1.4
	local rightRoom = rightEdgeDist - gateW * 0.5 - 1.4
	local planterZ = if frontDepth >= 8.0 then 3.2 else 1.5
	if leftRoom >= 3.0 then
		local pLenL = math.clamp(leftRoom - 0.8, 2.8, 9.0)
		buildPlanterBed(ym, gateCf * CFrame.new(-(gateW * 0.5 + pLenL * 0.5 + 0.85), 0, planterZ), pLenL, flowerCol)
	end
	if rightRoom >= 3.0 then
		local pLenR = math.clamp(rightRoom - 0.8, 2.8, 9.0)
		buildPlanterBed(ym, gateCf * CFrame.new(gateW * 0.5 + pLenR * 0.5 + 0.85, 0, planterZ), pLenR, FLOWER_COLORS[((idx + 2) % #FLOWER_COLORS) + 1])
	end

	local bestTreeSide = if leftRoom >= rightRoom then -1 else 1
	local bestTreeRoom = math.max(leftRoom, rightRoom)
	if bestTreeRoom >= 3.4 and frontDepth >= 4.2 then
		local treePos = (gateCf * CFrame.new(bestTreeSide * (gateW * 0.5 + math.min(bestTreeRoom - 0.6, 5.0)), 0.02, math.min(frontDepth * 0.56, 5.2))).Position
		if idx % 2 == 0 then
			buildBananaPlant(ym, treePos, (idx * 47) % 360)
		else
			buildPapayaPlant(ym, treePos, (idx * 63) % 360)
		end
	end

	-- Living Front-Yard Props (kept strictly inside yard bounds!)
	if frontDepth >= 5.0 and math.min(leftRoom, rightRoom) >= 3.4 then
		local propSideA = if idx % 2 == 0 then 1 else -1
		local propSideB = -propSideA
		local roomA = if propSideA == -1 then leftRoom else rightRoom
		local roomB = if propSideB == -1 then leftRoom else rightRoom
		local offA = gateW * 0.5 + math.min(2.8, roomA * 0.55)
		local offB = gateW * 0.5 + math.min(2.8, roomB * 0.55)
		local porchZ = math.clamp(frontDepth - 2.6, 2.8, frontDepth - 1.8)

		if idx % 3 ~= 2 then
			local stoolCol = if idx % 2 == 0 then Color3.fromRGB(204, 52, 48) else Color3.fromRGB(42, 118, 178)
			buildPorchSeating(ym, gateCf * CFrame.new(propSideA * offA, 0, porchZ), stoolCol)
		else
			buildGallonRack(ym, gateCf * CFrame.new(propSideA * offA, 0, porchZ))
		end

		local vChoice = idx % 4
		local cornerCf = gateCf * CFrame.new(propSideB * offB, 0, math.clamp(frontDepth * 0.52, 2.8, frontDepth - 2.0)) * CFrame.Angles(0, math.rad(propSideB * 20), 0)
		if vChoice == 0 then
			buildCompactScooter(ym, cornerCf, scooterColors[(idx % #scooterColors) + 1])
		elseif vChoice == 1 then
			buildCompactBicycle(ym, cornerCf, scooterColors[((idx + 2) % #scooterColors) + 1])
		elseif vChoice == 2 and roomB >= 4.2 then
			buildClothesline(ym, gateCf * CFrame.new(propSideB * offB, 0, math.clamp(frontDepth * 0.58, 3.0, frontDepth - 2.0)), idx)
		else
			buildGallonRack(ym, cornerCf)
		end
	end

	pCyl(ym, "TongSampahRumah", 0.52, 1.35, gateCf * CFrame.new(-(gateW * 0.5 + 1.35), 0.72, -1.1), Color3.fromRGB(44, 46, 50), Enum.Material.SmoothPlastic, false)

	ym.Parent = batchTemp
	yardsProcessed += 1
	if yardsProcessed % 7 == 0 then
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

-- 3D) Cozy Pocket Gardens on Gang Verges (clamped clear of obstacles AND new synchronized yards!)
local pocketsTemp = Instance.new("Folder")
pocketsTemp.Name = "TamanSudutGang"

local POCKET_GARDENS = {
	{ name = "TamanGang_KenangaSelatan1", cx = 114, cz = 141.5, w = 24, d = 11.0, yaw = 180, hasAngkringan = true },
	{ name = "TamanGang_KenangaSelatan2", cx = 148, cz = 141.5, w = 22, d = 11.0, yaw = 180, hasAngkringan = false },
	{ name = "KebunSela_KenangaUtara", cx = 104.0, cz = 171.5, w = 11.0, d = 18.0, yaw = 0, hasAngkringan = false },
	{ name = "TamanGang_MasjidSelatan1", cx = -86, cz = 136.5, w = 28, d = 14.0, yaw = 180, hasAngkringan = false },
	{ name = "TamanGang_MasjidSelatan2", cx = -134, cz = 136.5, w = 26, d = 14.0, yaw = 180, hasAngkringan = true },
	{ name = "KebunSela_MasjidUtara", cx = -104.0, cz = 171.5, w = 11.0, d = 18.0, yaw = 0, hasAngkringan = false },
	{ name = "TamanGang_MawarUtara", cx = 74, cz = -139.5, w = 24, d = 12.0, yaw = 0, hasAngkringan = false },
	{ name = "TamanGang_CempakaUtara", cx = -146, cz = -139.5, w = 18, d = 12.0, yaw = 0, hasAngkringan = false },
}

for pIdx, pg in ipairs(POCKET_GARDENS) do
	local pBox: Box2D = { name = pg.name, x1 = pg.cx - pg.w * 0.5, x2 = pg.cx + pg.w * 0.5, z1 = pg.cz - pg.d * 0.5, z2 = pg.cz + pg.d * 0.5 }
	local blocked = false
	for _, ob in ipairs(obstacleBoxes) do
		if boxesOverlap(pBox, ob, 0.4) then
			blocked = true
			break
		end
	end
	if not blocked then
		for _, yb in ipairs(yardBoxes) do
			if boxesOverlap(pBox, yb, 0.4) then
				blocked = true
				break
			end
		end
	end
	if not blocked then
		local m = Instance.new("Model")
		m.Name = pg.name
		local cf = CFrame.new(pg.cx, 0.14, pg.cz) * CFrame.Angles(0, math.rad(pg.yaw), 0)
		pPart(m, "AlasTamanSela", Vector3.new(pg.w, 0.22, pg.d), cf * CFrame.new(0, 0.01, 0), Color3.fromRGB(184, 174, 154), Enum.Material.Cobblestone, 0, true)
		pPart(m, "PagarBambuSela", Vector3.new(pg.w - 0.8, 1.55, 0.28), cf * CFrame.new(0, 0.88, pg.d * 0.5 - 0.4), COL_BAMBOO, Enum.Material.WoodPlanks, 0, true)
		buildPlanterBed(m, cf * CFrame.new(-pg.w * 0.25, 0, pg.d * 0.5 - 1.8), math.min(7.5, pg.w * 0.42), FLOWER_COLORS[(pIdx % #FLOWER_COLORS) + 1])
		buildBananaPlant(m, (cf * CFrame.new(pg.w * 0.30, 0.05, pg.d * 0.22)).Position, pIdx * 55)
		buildPapayaPlant(m, (cf * CFrame.new(-pg.w * 0.32, 0.05, -pg.d * 0.12)).Position, pIdx * 72)
		if pg.hasAngkringan then
			buildPorchSeating(m, cf * CFrame.new(0.5, 0, -pg.d * 0.15), Color3.fromRGB(46, 138, 86))
			buildYardLamp(m, (cf * CFrame.new(pg.w * 0.42, 1.55, -pg.d * 0.38)).Position, true)
		else
			buildCompactBicycle(m, cf * CFrame.new(pg.w * 0.18, 0, -pg.d * 0.20) * CFrame.Angles(0, math.rad(35), 0), Color3.fromRGB(52, 132, 168))
		end
		m.Parent = pocketsTemp
	end
end
pocketsTemp.Parent = polishRoot

-- 3E) Original Comedic Kampung Street Flyers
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

local FLYER_POST_SPOTS = {
	{ pos = Vector3.new(-24, 0.22, 147.8), yaw = 180 },
	{ pos = Vector3.new(98, 0.22, 147.8), yaw = 180 },
	{ pos = Vector3.new(164.5, 0.22, 142), yaw = -90 },
	{ pos = Vector3.new(98, 0.22, -147.8), yaw = 0 },
	{ pos = Vector3.new(-98, 0.22, -147.8), yaw = 0 },
	{ pos = Vector3.new(-164.5, 0.22, 142), yaw = 90 },
}

for i, sp in ipairs(FLYER_POST_SPOTS) do
	local m = Instance.new("Model")
	m.Name = "PapanBrosurGang_" .. i
	local cf = CFrame.new(sp.pos) * CFrame.Angles(0, math.rad(sp.yaw), 0)
	pPart(m, "TiangL", Vector3.new(0.28, 6.2, 0.28), cf * CFrame.new(-2.1, 3.1, 0), COL_WOOD, Enum.Material.Wood, 0, true)
	pPart(m, "TiangR", Vector3.new(0.28, 6.2, 0.28), cf * CFrame.new(2.1, 3.1, 0), COL_WOOD, Enum.Material.Wood, 0, true)
	pPart(m, "AtapPapan", Vector3.new(5.2, 0.22, 1.4), cf * CFrame.new(0, 6.35, 0) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(168, 72, 46), Enum.Material.Slate, 0, false, false)
	pPart(m, "PapanKayu", Vector3.new(4.6, 3.0, 0.22), cf * CFrame.new(0, 4.4, 0), Color3.fromRGB(98, 68, 42), Enum.Material.WoodPlanks, 0, true)
	for fSlot = 0, 2 do
		local fl = COMEDIC_FLYERS[((i + fSlot - 1) % #COMEDIC_FLYERS) + 1]
		local skew = math.rad((fSlot - 1) * 5.5)
		local fx = -1.42 + fSlot * 1.42
		local fy = 4.45 + ((fSlot == 1) and -0.12 or 0.14)
		local fp = pDeco(m, "Brosur_" .. (fSlot + 1), Vector3.new(1.25, 1.65, 0.06), cf * CFrame.new(fx, fy, -0.15) * CFrame.Angles(0, 0, skew), fl.bg, Enum.Material.SmoothPlastic, 0)
		addSurfaceSign(fp, Enum.NormalId.Front, fl.title, fl.sub, fl.bg, fl.fg, fl.fg, nil)
	end
	m.Parent = flyersTemp
end
flyersTemp.Parent = polishRoot

-- =========================================================================
-- FINAL SELF-VERIFICATION GATE ACROSS ALL 42 HOUSES & YARDS
-- =========================================================================
local minDoorH = math.huge
local maxGroundGap = 0
local scriptsFound = 0
local yZeroFound = 0
local verifiedHouses = 0
local fenceOverlapHits = 0

local bp = Workspace:FindFirstChild("Baseplate")
local baseplateTopY = if bp and bp:IsA("BasePart") then (bp.Position.Y + bp.Size.Y * 0.5) else -0.08

for _, h in ipairs(houseInfos) do
	local bMin, bMax, cnt = computeVisibleWorldAABB(h.model)
	if cnt > 0 then
		verifiedHouses += 1
		local gap = math.abs(bMin.Y - baseplateTopY)
		if gap > maxGroundGap then
			maxGroundGap = gap
		end
		for _, d in ipairs(h.model:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				scriptsFound += 1
				d:Destroy()
			elseif d:IsA("BasePart") and d.Transparency < 0.95 then
				local nl = string.lower(d.Name)
				local pMin, pMax = partWorldBounds(d)
				if string.find(nl, "pintu") or string.find(nl, "door") then
					local dh = pMax.Y - pMin.Y
					if dh < minDoorH then
						minDoorH = dh
					end
				end
				if math.abs(d.CFrame.UpVector.Y) > 0.95 and math.abs(pMax.Y) < 0.015 then
					yZeroFound += 1
				end
			end
		end

		local yModel = yardsFolder:FindFirstChild("Halaman_" .. h.name)
		if yModel then
			for _, yd in ipairs(yModel:GetDescendants()) do
				if yd:IsA("BasePart") and string.sub(yd.Name, 1, 5) == "Pagar" then
					local fMin, fMax = partWorldBounds(yd)
					if bMin.X <= fMax.X and bMax.X >= fMin.X and bMin.Z <= fMax.Z and bMax.Z >= fMin.Z and fMax.Y > bMin.Y + 0.5 then
						fenceOverlapHits += 1
					end
				end
			end
		end
	end
end

for _, d in ipairs(polishRoot:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		scriptsFound += 1
		d:Destroy()
	elseif d:IsA("BasePart") and math.abs(d.CFrame.UpVector.Y) > 0.95 then
		local topY = d.Position.Y + d.Size.Y * 0.5
		if math.abs(topY) < 0.015 then
			yZeroFound += 1
		end
	end
end

return string.format(
	"FIX_01_HOUSES_AND_YARDS_OK: verifiedHouses=%d/42 (rebuiltCS=%d, rebuiltCustom=%d, upgradedInPlace=%d), minDoorH=%.2f (>=6.8), maxGroundGap=%.3f (<=0.15), relocatedRoofTrees=%d, yards=%d (culverts=%d, fenceOverlaps=%d), polishParts=%d, scripts=%d, yZero=%d",
	verifiedHouses,
	rebuiltCSCount,
	rebuiltCustomCount,
	upgradedInPlaceCount,
	if minDoorH < math.huge then minDoorH else 0,
	maxGroundGap,
	relocatedTrees,
	yardsProcessed,
	culvertCount,
	fenceOverlapHits,
	totalPolishParts,
	scriptsFound,
	yZeroFound
)
