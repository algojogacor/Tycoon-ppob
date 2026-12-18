--!strict
-- tools/prepublish_audit/fix_01_p1.luau (Chunk 1/4 of fix_01_houses_and_yards.luau, stateless Edit-mode safe)
-- Stages slice [0..26457] into ServerStorage._AuditStage_01.

local ServerStorage = game:GetService("ServerStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")

local STAGE_NAME = "_AuditStage_01"

local function getOrCreateStage(reset: boolean): ModuleScript
	local existing = ServerStorage:FindFirstChild(STAGE_NAME)
	if reset and existing then
		existing:Destroy()
		existing = nil
	end
	if existing and existing:IsA("ModuleScript") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local mod = Instance.new("ModuleScript")
	mod.Name = STAGE_NAME
	mod.Parent = ServerStorage
	return mod
end

local function writeSlice(mod: ModuleScript, offset: number, slice: string): number
	local finalLen = 0
	local ok, err = pcall(function()
		ScriptEditorService:UpdateSourceAsync(mod, function(old: string)
			if offset == 0 then
				finalLen = #slice
				return slice
			end
			assert(#old == offset, string.format("Out-of-order chunk on %s: expected offset %d, got %d", STAGE_NAME, offset, #old))
			local nextSrc = old .. slice
			finalLen = #nextSrc
			return nextSrc
		end)
	end)
	if not ok then
		local anyMod: any = mod
		local curSrc = anyMod.Source :: string
		if offset == 0 then
			anyMod.Source = slice
			finalLen = #slice
		else
			assert(#curSrc == offset, string.format("Out-of-order fallback on %s: expected %d, got %d (%s)", STAGE_NAME, offset, #curSrc, tostring(err)))
			local nextSrc = curSrc .. slice
			anyMod.Source = nextSrc
			finalLen = #nextSrc
		end
	end
	return finalLen
end

local mod = getOrCreateStage(true)
local written = writeSlice(mod, 0, [======[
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
]======])
return string.format("FIX_01_P1_STAGED: %d/99452 bytes -> run fix_01_p2.luau next", written)
