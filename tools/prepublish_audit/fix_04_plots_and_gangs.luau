--!strict
-- tools/prepublish_audit/fix_04_plots_and_gangs.luau
-- Category 4 Pre-Publish World Repair (Plots 1..6 & All 6 Gang Mouths):
-- 1. Seals all boulevard-to-gang bare grass trenches (3-stud gaps at Gg. Masjid/Kenanga/Mawar/Cempaka/UtaraLuar/SelatanLuar
--    and 1-stud gaps at Gg. Sawah/Melati/BaratLuar N/Mid/S) + builds beveled gang-mouth thresholds & sidewalk curb returns.
-- 2. Adds the 4 missing mid-gang entrance PortalGang arches for Plot_3 (Gg. Sawah Mid U/S) & Plot_6 (Gg. Melati Mid U/S),
--    and normalizes outward vs inward PlangNamaGang text contrast & orientation across all 10 PortalGang arches.
-- 3. Upgrades Plot_1..Plot_6 front entrance aprons (JembatanMasukKavling widened to 49.2 studs covering SpawnPoint/ExitPoint,
--    extended to 4.4 studs bridging Plot_3/Plot_6's 3.0-stud setback, plus AmbangRampKavling 2-step micro-ramp 0.22->0.31->0.40->0.42
--    and BahuDepanKavling flanking shoulders + mid-gang ditches so zero bare grass borders any plot).
-- 4. Fixes roof signage across ReplicatedStorage.Assets.Signs (sign_0..4, sign_level_0..1) and Plot_1..Plot_6:
--    - Adds explicit SignAnchor twin alongside SignSlot (elevated cleanly above front canopy with mounting struts).
--    - Eliminates hardcoded green SurfaceGui Background on sign_0..3 so each plot's unique AccentColor shows on all 6 plots,
--      adds double-sided Front/Back readability and high-contrast UIStroke outlines.
-- 5. Upgrades StatusSign (BUKA / ISTIRAHAT) on Plot_1..Plot_6:
--    - Wraps Stage0_StatusSignVisual inside StatusSign Model (satisfying both PlotService & world_telemetry harvester),
--      adds real wrought-iron vertical ceiling hangers into the canopy beam (zero floating bracket!), moves clear of PapanDepanKasir
--      to local (-25.4, 7.65, -14.8), enlarges plaque to 3.8x1.75, and sets RestModePrompt MaxActivationDistance = 12.
-- 6. De-conflicts QueueNode_01..12, parked vehicles, and starter terrace props on Plot_1..Plot_6:
--    - Relocates MotorWargaParkir1 out of QueueNode_07 & left potted plant into dedicated front-left courtyard parking bay (-28.8, -22.8).
--    - Relocates SepedaTerasLoket out of the waiting chairs/trash bin into dedicated front-right courtyard parking bay (+28.4, -22.8).
--    - Re-spaces QueueNode_01..12 into a 4-lane staggered zigzag grid (>= 4.0 studs pairwise, 0 prop/pillar overlaps, facing CustomerSpot).
--    - Tidies KursiTunggu1..4 & terrace trash bin cleanly between terrace pillars.
-- 7. Fixes ExpansionWing_1 & ExpansionWing_2 sightlines, enclosure, staff chairs, and lighting on Plot_1..Plot_6:
--    - Opens a 14.5-stud wide sightline archway between Wing 1 & Wing 2 so Counter_3 & VIP plaque read clearly from the front entrance.
--    - Adds missing Wing2_WallLeft closing the backyard gap behind Starter Ruko.
--    - Shifts Wing1_ChairSeat/Back +2.4 studs off Counter_2.EmployeeSpot (un-impaling KasirNPC_P*_C2), adds matching Counter_3 staff chair,
--      cashier mats, warm ceiling lights (Brightness = 0.32 <= 0.45), and VIP table props while keeping hidden Edit-mode Orig* attributes intact.
-- 8. De-clips Starter Ruko interior back-wall signs (KalenderWarga2026 & PosterLayananResmi) above/clear of the supply rack and
--    positions KipasAnginBerdiri cleanly on the interior floor without overlapping the photocopier.
--
-- 100% Idempotent, Edit-mode safe, 0 scripts in world/assets, 0 touches to M4-verified Counter_1..3 equipment anchors or SeatNodes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local mapFolder = Workspace:FindFirstChild("Map")
assert(mapFolder, "[fix_04_plots_and_gangs] Workspace.Map tidak ditemukan!")
local envFolder = mapFolder:FindFirstChild("Environment")
assert(envFolder, "[fix_04_plots_and_gangs] Workspace.Map.Environment tidak ditemukan!")
local roadsFolder = envFolder:FindFirstChild("RoadsAndGangs")
assert(roadsFolder, "[fix_04_plots_and_gangs] Workspace.Map.Environment.RoadsAndGangs tidak ditemukan!")
local plotsFolder = Workspace:FindFirstChild("Plots")
assert(plotsFolder, "[fix_04_plots_and_gangs] Workspace.Plots tidak ditemukan!")

local COL_COBBLE = Color3.fromRGB(174, 158, 138)
local COL_SIDEWALK = Color3.fromRGB(192, 174, 152)
local COL_CONCRETE = Color3.fromRGB(168, 164, 156)
local COL_RAMP = Color3.fromRGB(156, 152, 144)
local COL_KERB = Color3.fromRGB(178, 172, 160)
local COL_DITCH = Color3.fromRGB(142, 144, 142)
local COL_DITCH_WATER = Color3.fromRGB(64, 108, 98)
local COL_BRICK = Color3.fromRGB(186, 106, 76)
local COL_CREAM = Color3.fromRGB(248, 241, 224)
local COL_IRON = Color3.fromRGB(46, 50, 56)
local COL_GOLD_STROKE = Color3.fromRGB(250, 228, 156)
local COL_DARK_STROKE = Color3.fromRGB(18, 24, 22)

local stats = {
	gangsExtended = 0,
	thresholdsBuilt = 0,
	portalsAdded = 0,
	portalsNormalized = 0,
	signPrefabsFixed = 0,
	plotsFixed = 0,
}

local function getOrCreateFolder(parent: Instance, name: string): Folder
	local ex = parent:FindFirstChild(name)
	if ex and ex:IsA("Folder") then
		return ex
	end
	if ex then
		ex:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function resetFolder(parent: Instance, name: string): Folder
	local ex = parent:FindFirstChild(name)
	if ex then
		ex:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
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

local function upsertPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	canCollide: boolean,
	canQuery: boolean
): Part
	local ex = parent:FindFirstChild(name)
	local p: Part
	if ex and ex:IsA("Part") then
		p = ex
	else
		if ex then
			ex:Destroy()
		end
		p = Instance.new("Part")
		p.Name = name
		p.Parent = parent
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = canCollide
	p.CanQuery = canQuery
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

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

local function computeVisibleMinY(root: Instance): number?
	local minY = math.huge
	local function visit(inst: Instance)
		if inst:IsA("BasePart") and inst.Transparency < 0.95 then
			local bMin, _ = partWorldBounds(inst)
			if bMin.Y < minY then
				minY = bMin.Y
			end
		end
	end
	visit(root)
	for _, d in ipairs(root:GetDescendants()) do
		visit(d)
	end
	if minY == math.huge then
		return nil
	end
	return minY
end

local function computeLocalBounds(originCf: CFrame, root: Instance): (Vector3?, Vector3?)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local found = false
	local function visit(inst: Instance)
		if inst:IsA("BasePart") and inst.Transparency < 0.95 then
			found = true
			local cf, sz = inst.CFrame, inst.Size * 0.5
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, szm in ipairs({ -1, 1 }) do
						local wp = cf:PointToWorldSpace(Vector3.new(sz.X * sx, sz.Y * sy, sz.Z * szm))
						local lp = originCf:PointToObjectSpace(wp)
						if lp.X < minX then minX = lp.X end
						if lp.Y < minY then minY = lp.Y end
						if lp.Z < minZ then minZ = lp.Z end
						if lp.X > maxX then maxX = lp.X end
						if lp.Y > maxY then maxY = lp.Y end
						if lp.Z > maxZ then maxZ = lp.Z end
					end
				end
			end
		end
	end
	visit(root)
	for _, d in ipairs(root:GetDescendants()) do
		visit(d)
	end
	if not found then
		return nil, nil
	end
	return Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
end

local function faceWorldNormal(cf: CFrame, face: Enum.NormalId): Vector3
	if face == Enum.NormalId.Front then
		return cf.LookVector
	elseif face == Enum.NormalId.Back then
		return -cf.LookVector
	elseif face == Enum.NormalId.Right then
		return cf.RightVector
	elseif face == Enum.NormalId.Left then
		return -cf.RightVector
	elseif face == Enum.NormalId.Top then
		return cf.UpVector
	else
		return -cf.UpVector
	end
end

local function ensureTextStroke(lbl: TextLabel, thickness: number, transparency: number)
	local st = lbl:FindFirstChildOfClass("UIStroke")
	if not st then
		st = Instance.new("UIStroke")
		st.Parent = lbl
	end
	st.Color = COL_DARK_STROKE
	st.Thickness = thickness
	st.Transparency = transparency
end

local function buildSignSurfaceGui(
	part: BasePart,
	guiName: string,
	face: Enum.NormalId,
	title: string,
	subtitle: string?,
	bgColor: Color3,
	bgTransparency: number,
	titleColor: Color3,
	subColor: Color3?,
	tagSignRoles: boolean
): SurfaceGui
	local old = part:FindFirstChild(guiName)
	if old then
		old:Destroy()
	end
	local sg = Instance.new("SurfaceGui")
	sg.Name = guiName
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 38
	sg.LightInfluence = 0.16
	sg.Parent = part

	local bg = Instance.new("Frame")
	bg.Name = "Background"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = bgColor
	bg.BackgroundTransparency = bgTransparency
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local st = Instance.new("UIStroke")
	st.Color = COL_GOLD_STROKE
	st.Thickness = 5
	st.Parent = bg

	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.Size = if subtitle then UDim2.new(0.92, 0, 0.54, 0) else UDim2.new(0.92, 0, 0.84, 0)
	t.Position = UDim2.new(0.04, 0, 0.08, 0)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = titleColor
	t.Text = title
	t.AutoLocalize = false
	if tagSignRoles then
		t:SetAttribute("SignRole", "title")
	end
	ensureTextStroke(t, 2.2, 0.22)
	t.Parent = bg

	if subtitle then
		local s = Instance.new("TextLabel")
		s.Name = "Subtitle"
		s.Size = UDim2.new(0.92, 0, 0.30, 0)
		s.Position = UDim2.new(0.04, 0, 0.64, 0)
		s.BackgroundTransparency = 1
		s.Font = Enum.Font.GothamBold
		s.TextScaled = true
		s.TextColor3 = subColor or Color3.fromRGB(255, 238, 172)
		s.Text = subtitle
		s.AutoLocalize = false
		if tagSignRoles then
			s:SetAttribute("SignRole", "subtitle")
		end
		ensureTextStroke(s, 1.8, 0.28)
		s.Parent = bg
	end

	return sg
end

-- =============================================================================
-- STEP 1: EXTEND ALL GANG SEGMENTS TO MEET ASPHALT SEAMLESSLY & BUILD THRESHOLDS
-- =============================================================================
local GANG_SPAN_FIXES = {
	{ name = "Gang_Masjid",        x1 = -335.0, x2 = -11.02, z1 = 150.0,  z2 = 160.0 },
	{ name = "Gang_Kenanga",       x1 = 11.02,  x2 = 236.0,  z1 = 150.0,  z2 = 160.0 },
	{ name = "Gang_Mawar",         x1 = 11.02,  x2 = 236.0,  z1 = -160.0, z2 = -150.0 },
	{ name = "Gang_Cempaka",       x1 = -335.0, x2 = -11.02, z1 = -160.0, z2 = -150.0 },
	{ name = "Gang_UtaraLuar_W",   x1 = -315.0, x2 = -11.02, z1 = 260.0,  z2 = 270.0 },
	{ name = "Gang_UtaraLuar_E",   x1 = 11.02,  x2 = 232.0,  z1 = 260.0,  z2 = 270.0 },
	{ name = "Gang_SelatanLuar_W", x1 = -315.0, x2 = -11.02, z1 = -270.0, z2 = -260.0 },
	{ name = "Gang_SelatanLuar_E", x1 = 11.02,  x2 = 232.0,  z1 = -270.0, z2 = -260.0 },
	{ name = "Gang_Sawah_N",       x1 = 167.0,  x2 = 177.0,  z1 = 61.02,  z2 = 325.0 },
	{ name = "Gang_Sawah_Mid",     x1 = 167.0,  x2 = 177.0,  z1 = -42.98, z2 = 42.98 },
	{ name = "Gang_Sawah_S",       x1 = 167.0,  x2 = 177.0,  z1 = -325.0, z2 = -61.02 },
	{ name = "Gang_Melati_N",      x1 = -177.0, x2 = -167.0, z1 = 61.02,  z2 = 325.0 },
	{ name = "Gang_Melati_Mid",    x1 = -177.0, x2 = -167.0, z1 = -42.98, z2 = 42.98 },
	{ name = "Gang_Melati_S",      x1 = -177.0, x2 = -167.0, z1 = -325.0, z2 = -61.02 },
	{ name = "Gang_BaratLuar_N",   x1 = -290.0, x2 = -280.0, z1 = 61.02,  z2 = 270.0 },
	{ name = "Gang_BaratLuar_Mid", x1 = -290.0, x2 = -280.0, z1 = -42.98, z2 = 42.98 },
	{ name = "Gang_BaratLuar_S",   x1 = -290.0, x2 = -280.0, z1 = -270.0, z2 = -61.02 },
}

for _, spec in ipairs(GANG_SPAN_FIXES) do
	local g = roadsFolder:FindFirstChild(spec.name)
	if g and g:IsA("BasePart") then
		g.Size = Vector3.new(spec.x2 - spec.x1, 0.28, spec.z2 - spec.z1)
		g.CFrame = CFrame.new((spec.x1 + spec.x2) * 0.5, 0.08, (spec.z1 + spec.z2) * 0.5)
		g.Anchored = true
		g.CanCollide = true
		stats.gangsExtended += 1
	end
end

local thresholdsFolder = resetFolder(roadsFolder, "MulutGangThresholds")

-- E-W gang mouths meeting JalanRaya_Utara/Selatan (asphalt X = ±11, topY = 0.18; Trotoar X = ±11..±16, selokan X = ±16..±17.6, break Z = centerZ ± 6)
local EW_MOUTHS = {
	{ tag = "Masjid",      sideX = -1, cz = 155.0 },
	{ tag = "Kenanga",     sideX = 1,  cz = 155.0 },
	{ tag = "Mawar",       sideX = 1,  cz = -155.0 },
	{ tag = "Cempaka",     sideX = -1, cz = -155.0 },
	{ tag = "UtaraLuarW",  sideX = -1, cz = 265.0 },
	{ tag = "UtaraLuarE",  sideX = 1,  cz = 265.0 },
	{ tag = "SelatanLuarW",sideX = -1, cz = -265.0 },
	{ tag = "SelatanLuarE",sideX = 1,  cz = -265.0 },
}

for _, m in ipairs(EW_MOUTHS) do
	local sx = m.sideX
	-- Micro-step concrete threshold strip (topY = 0.20, bridging 0.18 asphalt -> 0.22 gang cobble without coplanar overlap!)
	makePart(thresholdsFolder, "Ambang_" .. m.tag, Vector3.new(0.95, 0.24, 11.92), CFrame.new(sx * 11.50, 0.08, m.cz), COL_RAMP, Enum.Material.Concrete, 0, true, true)
	-- Sidewalk return shoulders sealing the 1-stud slits at Z = cz ± 5.5 across X = ±12..±17.7 (topY = 0.26)
	for sIdx, szSign in ipairs({ -1, 1 }) do
		makePart(
			thresholdsFolder,
			string.format("BahuTrotoar_%s_%d", m.tag, sIdx),
			Vector3.new(5.72, 0.30, 0.94),
			CFrame.new(sx * 14.88, 0.11, m.cz + szSign * 5.49),
			COL_SIDEWALK,
			Enum.Material.Brick,
			0,
			true,
			true
		)
	end
	stats.thresholdsBuilt += 1
end

-- N-S gang mouths meeting JalanRaya_Utara/Selatan E-W boulevards (asphalt Z = 43..61 and -61..-43; Trotoar break X = cx ± 6)
local NS_MOUTHS = {
	{ tag = "Sawah_N",     cx = 172.0,  edgeZ = 61.0,  dirZ = 1 },
	{ tag = "Sawah_MidU",  cx = 172.0,  edgeZ = 43.0,  dirZ = -1 },
	{ tag = "Sawah_MidS",  cx = 172.0,  edgeZ = -43.0, dirZ = 1 },
	{ tag = "Sawah_S",     cx = 172.0,  edgeZ = -61.0, dirZ = -1 },
	{ tag = "Melati_N",    cx = -172.0, edgeZ = 61.0,  dirZ = 1 },
	{ tag = "Melati_MidU", cx = -172.0, edgeZ = 43.0,  dirZ = -1 },
	{ tag = "Melati_MidS", cx = -172.0, edgeZ = -43.0, dirZ = 1 },
	{ tag = "Melati_S",    cx = -172.0, edgeZ = -61.0, dirZ = -1 },
	{ tag = "Barat_N",     cx = -285.0, edgeZ = 61.0,  dirZ = 1 },
	{ tag = "Barat_MidU",  cx = -285.0, edgeZ = 43.0,  dirZ = -1 },
	{ tag = "Barat_MidS",  cx = -285.0, edgeZ = -43.0, dirZ = 1 },
	{ tag = "Barat_S",     cx = -285.0, edgeZ = -61.0, dirZ = -1 },
}

for _, m in ipairs(NS_MOUTHS) do
	local dz = m.dirZ
	makePart(thresholdsFolder, "Ambang_" .. m.tag, Vector3.new(11.92, 0.24, 0.95), CFrame.new(m.cx, 0.08, m.edgeZ + dz * 0.50), COL_RAMP, Enum.Material.Concrete, 0, true, true)
	for sIdx, sxSign in ipairs({ -1, 1 }) do
		makePart(
			thresholdsFolder,
			string.format("BahuTrotoar_%s_%d", m.tag, sIdx),
			Vector3.new(0.94, 0.30, 5.72),
			CFrame.new(m.cx + sxSign * 5.49, 0.11, m.edgeZ + dz * 3.88),
			COL_SIDEWALK,
			Enum.Material.Brick,
			0,
			true,
			true
		)
	end
	stats.thresholdsBuilt += 1
end

-- Add missing gang-edge drainage ditch runs on the plot-facing sides of Gang_Sawah_Mid (X=167) & Gang_Melati_Mid (X=-167)
local polishRoot = envFolder:FindFirstChild("PolishingGangWarga")
local selokanFolder = polishRoot and polishRoot:FindFirstChild("SelokanGangWarga")
if selokanFolder then
	local function upsertMidDitchZ(prefix: string, z1: number, z2: number, xEdge: number, signX: number)
		local len = z2 - z1
		local cz = (z1 + z2) * 0.5
		local ditchX = xEdge + signX * 0.85
		upsertPart(selokanFolder, prefix .. "_Bibir", Vector3.new(0.44, 0.26, len), CFrame.new(xEdge + signX * 0.24, 0.12, cz), COL_KERB, Enum.Material.Concrete, 0, true, true)
		upsertPart(selokanFolder, prefix .. "_Saluran", Vector3.new(1.35, 0.18, len), CFrame.new(ditchX, 0.01, cz), COL_DITCH, Enum.Material.Concrete, 0, true, true)
		upsertPart(selokanFolder, prefix .. "_Air", Vector3.new(0.86, 0.05, len - 0.2), CFrame.new(ditchX, 0.105, cz), COL_DITCH_WATER, Enum.Material.SmoothPlastic, 0.15, false, false)
	end
	upsertMidDitchZ("SelokanSawah_W_MidS", -35.8, -24.8, 167.0, -1)
	upsertMidDitchZ("SelokanSawah_W_MidN", 24.8, 35.8, 167.0, -1)
	upsertMidDitchZ("SelokanMelati_E_MidS", -35.8, -24.8, -167.0, 1)
	upsertMidDitchZ("SelokanMelati_E_MidN", 24.8, 35.8, -167.0, 1)
end

-- =============================================================================
-- STEP 2: ADD MISSING MID-GANG PORTALS FOR PLOT_3 & PLOT_6 + NORMALIZE PORTAL SIGNS
-- =============================================================================
local function buildPortalGangArch(modelName: string, gangLabel: string, pos: Vector3, yawDeg: number, accent: Color3)
	local old = roadsFolder:FindFirstChild(modelName)
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = modelName
	local baseCf = CFrame.new(pos.X, 0.22, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local span = 11.4
	for _, sx in ipairs({ -span * 0.5, span * 0.5 }) do
		makePart(m, "BasePost", Vector3.new(1.1, 0.7, 1.1), baseCf * CFrame.new(sx, 0.35, 0), Color3.fromRGB(160, 158, 152), Enum.Material.Concrete, 0, true, true)
		for seg = 0, 5 do
			local c = if seg % 2 == 0 then Color3.fromRGB(238, 194, 28) else Color3.fromRGB(36, 38, 42)
			makePart(m, "PostSeg", Vector3.new(0.42, 1.65, 0.42), baseCf * CFrame.new(sx, 1.5 + seg * 1.65, 0), c, Enum.Material.Metal, 0, true, true)
		end
	end
	makePart(m, "TopPipe", Vector3.new(span + 0.8, 0.48, 0.48), baseCf * CFrame.new(0, 11.4, 0), Color3.fromRGB(238, 194, 28), Enum.Material.Metal, 0, true, true)
	local sign = makePart(m, "PlangNamaGang", Vector3.new(7.8, 1.85, 0.32), baseCf * CFrame.new(0, 12.62, 0), accent, Enum.Material.SmoothPlastic, 0, false, false)
	buildSignSurfaceGui(sign, "SignGui_Front", Enum.NormalId.Front, gangLabel, "SENTRA LOKET PPOB • PELAN-PELAN", accent, 0, Color3.fromRGB(255, 252, 236), Color3.fromRGB(255, 238, 178), false)
	buildSignSurfaceGui(sign, "SignGui_Back", Enum.NormalId.Back, gangLabel, "HATI-HATI • BANYAK ANAK KECIL", accent, 0, Color3.fromRGB(255, 252, 236), Color3.fromRGB(255, 238, 178), false)
	m.Parent = roadsFolder
	stats.portalsAdded += 1
end

-- Both boulevard entrances to Gang_Sawah_Mid (Plot_3) & Gang_Melati_Mid (Plot_6), outward Front facing the boulevard!
buildPortalGangArch("PortalGang_GgSawah_MidU", "GG. SAWAH", Vector3.new(172.0, 0.22, 36.8), 180, Color3.fromRGB(184, 62, 46))
buildPortalGangArch("PortalGang_GgSawah_MidS", "GG. SAWAH", Vector3.new(172.0, 0.22, -36.8), 0, Color3.fromRGB(184, 62, 46))
buildPortalGangArch("PortalGang_GgMelati_MidU", "GG. MELATI", Vector3.new(-172.0, 0.22, 36.8), 180, Color3.fromRGB(122, 58, 158))
buildPortalGangArch("PortalGang_GgMelati_MidS", "GG. MELATI", Vector3.new(-172.0, 0.22, -36.8), 0, Color3.fromRGB(122, 58, 158))

-- Normalize outward boulevard-facing vs inward gang-facing subtitles + stroke readability on existing 6 PortalGang_* models
local EXISTING_PORTAL_OUTWARD: { [string]: Vector3 } = {
	PortalGang_GgMasjid  = Vector3.new(1, 0, 0),  -- faces East toward JalanRaya_Utara (X=0)
	PortalGang_GgKenanga = Vector3.new(-1, 0, 0), -- faces West toward JalanRaya_Utara (X=0)
	PortalGang_GgMawar   = Vector3.new(-1, 0, 0), -- faces West toward JalanRaya_Selatan (X=0)
	PortalGang_GgCempaka = Vector3.new(1, 0, 0),  -- faces East toward JalanRaya_Selatan (X=0)
	PortalGang_GgSawah   = Vector3.new(0, 0, -1), -- faces South toward JalanRaya_Utara_Timur1 (Z=52)
	PortalGang_GgMelati  = Vector3.new(0, 0, -1), -- faces South toward JalanRaya_Utara_Barat_Mid (Z=52)
}

for pName, outwardDir in pairs(EXISTING_PORTAL_OUTWARD) do
	local pm = roadsFolder:FindFirstChild(pName)
	local plang = pm and pm:FindFirstChild("PlangNamaGang")
	if plang and plang:IsA("BasePart") then
		for _, ch in ipairs(plang:GetChildren()) do
			if ch:IsA("SurfaceGui") then
				local n = faceWorldNormal(plang.CFrame, ch.Face)
				local isOutward = n:Dot(outwardDir) > 0.5
				local bg = ch:FindFirstChildOfClass("Frame")
				if bg then
					if not bg:FindFirstChildOfClass("UIStroke") then
						local st = Instance.new("UIStroke")
						st.Color = COL_GOLD_STROKE
						st.Thickness = 4
						st.Parent = bg
					end
					local titleLbl = bg:FindFirstChild("Title")
					local subLbl = bg:FindFirstChild("Subtitle")
					if titleLbl and titleLbl:IsA("TextLabel") then
						titleLbl.AutoLocalize = false
						ensureTextStroke(titleLbl, 2.0, 0.24)
					end
					if subLbl and subLbl:IsA("TextLabel") then
						subLbl.AutoLocalize = false
						subLbl.Text = if isOutward then "SENTRA LOKET PPOB • PELAN-PELAN" else "TAMU HARAP LAPOR 1x24 JAM"
						ensureTextStroke(subLbl, 1.6, 0.28)
					end
				end
			end
		end
		stats.portalsNormalized += 1
	end
end

-- =============================================================================
-- STEP 3: FIX REPLICATEDSTORAGE.ASSETS.SIGNS (TRANSPARENT OVERLAY SO PLOT ACCENT SHOWS!)
-- =============================================================================
local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
local signsAssets = assetsFolder and assetsFolder:FindFirstChild("Signs")
if signsAssets then
	for _, signModel in ipairs(signsAssets:GetChildren()) do
		if signModel:IsA("Model") then
			local isLedDark = (signModel.Name == "sign_4")
			local board = (signModel:FindFirstChild("SignBoard") or signModel:FindFirstChild("SignPlate") or signModel.PrimaryPart or signModel:FindFirstChildWhichIsA("BasePart")) :: BasePart?
			if board then
				-- Upgrade existing SurfaceGuis on SignBoard so Background doesn't mask PlotService's BasePart AccentColor tint!
				local hasFront, hasBack = false, false
				for _, sg in ipairs(board:GetChildren()) do
					if sg:IsA("SurfaceGui") then
						if sg.Face == Enum.NormalId.Front then hasFront = true end
						if sg.Face == Enum.NormalId.Back then hasBack = true end
						sg.LightInfluence = 0.16
						local bg = sg:FindFirstChild("Background") or sg:FindFirstChildOfClass("Frame")
						if bg and bg:IsA("Frame") then
							bg.BackgroundTransparency = if isLedDark then 0.04 else 1.0
							local st = bg:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
							st.Color = COL_GOLD_STROKE
							st.Thickness = 5
							st.Parent = bg
						end
						local lbls: { TextLabel } = {}
						for _, d in ipairs(sg:GetDescendants()) do
							if d:IsA("TextLabel") then
								d.AutoLocalize = false
								table.insert(lbls, d)
							end
						end
						table.sort(lbls, function(a, b) return a.Position.Y.Scale < b.Position.Y.Scale end)
						if lbls[1] then
							lbls[1]:SetAttribute("SignRole", "title")
							ensureTextStroke(lbls[1], 2.2, 0.22)
						end
						if lbls[2] then
							lbls[2]:SetAttribute("SignRole", "subtitle")
							ensureTextStroke(lbls[2], 1.8, 0.28)
						end
					end
				end
				if not hasFront then
					buildSignSurfaceGui(
						board, "SignGui_Front", Enum.NormalId.Front,
						"KAVLING LOKET KOSONG", "Siap Diklaim Pemain Baru",
						board.Color, if isLedDark then 0.04 else 1.0,
						Color3.fromRGB(255, 250, 232), Color3.fromRGB(255, 236, 168), true
					)
				end
				if not hasBack then
					buildSignSurfaceGui(
						board, "SignGui_Back", Enum.NormalId.Back,
						"KAVLING LOKET KOSONG", "Siap Diklaim Pemain Baru",
						board.Color, if isLedDark then 0.04 else 1.0,
						Color3.fromRGB(255, 250, 232), Color3.fromRGB(255, 236, 168), true
					)
				end
				stats.signPrefabsFixed += 1
			end
		end
	end
end

-- =============================================================================
-- STEP 4: REPAIR ALL 6 PLOTS (Plot_1..Plot_6) IN LOCAL SPACE
-- =============================================================================
local QUEUE_LOCAL_OFFSETS: { Vector3 } = {
	Vector3.new(-16.5, 0.44, -13.8), -- QueueNode_01 (front of Counter_1 terrace)
	Vector3.new(-20.8, 0.44, -15.0), -- QueueNode_02
	Vector3.new(-12.2, 0.44, -15.0), -- QueueNode_03
	Vector3.new(-7.8,  0.44, -15.4), -- QueueNode_04
	Vector3.new(-18.7, 0.44, -19.2), -- QueueNode_05
	Vector3.new(-14.3, 0.44, -19.2), -- QueueNode_06
	Vector3.new(-22.8, 0.44, -19.4), -- QueueNode_07 (6.6+ studs clear of parked scooter!)
	Vector3.new(-9.9,  0.44, -19.4), -- QueueNode_08
	Vector3.new(-16.5, 0.44, -23.4), -- QueueNode_09
	Vector3.new(-20.8, 0.44, -23.8), -- QueueNode_10
	Vector3.new(-12.2, 0.44, -23.8), -- QueueNode_11
	Vector3.new(-7.8,  0.44, -24.0), -- QueueNode_12
}

local function setHiddenExpansionAttrs(inst: Instance, origTrans: number, origCollide: boolean, origQuery: boolean)
	if inst:IsA("BasePart") then
		inst:SetAttribute("OrigTransparency", origTrans)
		inst:SetAttribute("OrigCanCollide", origCollide)
		inst:SetAttribute("OrigCanQuery", origQuery)
		inst.Transparency = 1
		inst.CanCollide = false
		inst.CanQuery = false
	elseif inst:IsA("SurfaceGui") or inst:IsA("BillboardGui") or inst:IsA("Light") then
		inst:SetAttribute("OrigEnabled", true)
		local anyInst: any = inst
		anyInst.Enabled = false
	end
end

local function samplePlotFloorY(plot: Model, worldX: number, worldZ: number, defaultY: number): number
	local rukoArch = plot:FindFirstChild("RukoArchitecture")
	local pg = plot:FindFirstChild("PlotGround")
	local filterList: { Instance } = {}
	if rukoArch then table.insert(filterList, rukoArch) end
	if pg then table.insert(filterList, pg) end
	if #filterList == 0 then
		return defaultY
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = filterList
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(worldX, defaultY + 3.5, worldZ), Vector3.new(0, -6.0, 0), params)
	if hit and hit.Normal.Y > 0.75 then
		return hit.Position.Y
	end
	return defaultY
end

local function placePropGroundedAtLocal(
	originCf: CFrame,
	groundTopY: number,
	model: Model,
	localPos: Vector3,
	overrideLocalYawDeg: number?
)
	local targetWorld = originCf:PointToWorldSpace(localPos)
	local localRot = if overrideLocalYawDeg ~= nil
		then CFrame.Angles(0, math.rad(overrideLocalYawDeg), 0)
		else (originCf.Rotation:Inverse() * model:GetPivot().Rotation)
	local targetRot = originCf.Rotation * localRot
	local curPivot = model:GetPivot()
	model:PivotTo(CFrame.new(targetWorld) * targetRot)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local minY = computeVisibleMinY(model)
	if minY then
		local lift = groundTopY - minY
		model:PivotTo(model:GetPivot() + Vector3.new(0, lift, 0))
	else
		model:PivotTo(curPivot)
	end
end

for idx = 1, 6 do
	local plot = plotsFolder:FindFirstChild("Plot_" .. tostring(idx))
	if not plot or not plot:IsA("Model") then
		continue
	end
	plot.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	plot:SetAttribute("OwnerUserId", 0)
	plot:SetAttribute("RestMode", false)

	local pg = plot:FindFirstChild("PlotGround")
	if not pg or not pg:IsA("BasePart") then
		continue
	end
	local originCf = pg.CFrame
	local plotTopY = pg.Position.Y + pg.Size.Y * 0.5 -- 0.42
	local gangName = tostring(plot:GetAttribute("GangName") or ("Gang #" .. tostring(idx)))
	local gangUpper = string.upper(gangName)
	local emptyTitle = "KAVLING LOKET KOSONG • " .. gangUpper
	local emptySub = "Siap Diklaim Pemain Baru"
	local accent: Color3 = (plot:GetAttribute("AccentColor") :: any) or Color3.fromRGB(22, 132, 76)
	local darkAccent: Color3 = (plot:GetAttribute("AccentDarkColor") :: any) or Color3.fromRGB(18, 96, 54)

	-- -------------------------------------------------------------------------
	-- 4A. FRONT APRON, SMOOTH 2-STEP RAMP, FLANKING VERGES & PARKING BAY LINES
	-- -------------------------------------------------------------------------
	local borderFolder = getOrCreateFolder(plot, "KavlingBorder68x56")
	-- Widen JembatanMasukKavling to 49.2 studs (covering SpawnPoint/ExitPoint at X=±24) & depth 4.4 (reaching gang on Plot_3/6!)
	upsertPart(
		borderFolder,
		"JembatanMasukKavling",
		Vector3.new(49.2, 0.28, 4.4),
		originCf * CFrame.new(0, 0.04, -29.9),
		COL_CONCRETE,
		Enum.Material.Concrete,
		0,
		true,
		true
	)
	-- Intermediate micro-step ramp (topY = 0.31 between 0.22 gang cobble & 0.40 apron -> 0.09 stud micro-steps!)
	upsertPart(
		borderFolder,
		"AmbangRampKavling",
		Vector3.new(49.2, 0.18, 1.45),
		originCf * CFrame.new(0, -0.05, -31.75),
		COL_RAMP,
		Enum.Material.Concrete,
		0,
		true,
		true
	)
	-- Flanking cobble shoulders outside SayapPagarDepan so zero bare grass borders Plot_1..6 (especially 3-stud setback on Plot_3/6!)
	local vergeDepth = if idx == 3 or idx == 6 then 3.1 else 2.1
	local vergeZ = -28.0 - vergeDepth * 0.5
	upsertPart(borderFolder, "BahuDepanKavling_L", Vector3.new(9.4, 0.22, vergeDepth), originCf * CFrame.new(-29.3, -0.08, vergeZ), COL_COBBLE, Enum.Material.Cobblestone, 0, true, true)
	upsertPart(borderFolder, "BahuDepanKavling_R", Vector3.new(9.4, 0.22, vergeDepth), originCf * CFrame.new(29.3, -0.08, vergeZ), COL_COBBLE, Enum.Material.Cobblestone, 0, true, true)

	-- Subtle yellow parking bay lines on front-left & front-right courtyard corners (CanCollide=false, topY=0.426)
	local bayYellow = Color3.fromRGB(238, 196, 48)
	upsertPart(borderFolder, "GarisParkirKiri_1", Vector3.new(5.8, 0.02, 0.18), originCf * CFrame.new(-28.8, 0.196, -19.8), bayYellow, Enum.Material.SmoothPlastic, 0, false, false)
	upsertPart(borderFolder, "GarisParkirKiri_2", Vector3.new(0.18, 0.02, 6.2), originCf * CFrame.new(-25.9, 0.196, -22.8), bayYellow, Enum.Material.SmoothPlastic, 0, false, false)
	upsertPart(borderFolder, "GarisParkirKanan_1", Vector3.new(5.8, 0.02, 0.18), originCf * CFrame.new(28.4, 0.196, -19.8), bayYellow, Enum.Material.SmoothPlastic, 0, false, false)
	upsertPart(borderFolder, "GarisParkirKanan_2", Vector3.new(0.18, 0.02, 6.2), originCf * CFrame.new(25.5, 0.196, -22.8), bayYellow, Enum.Material.SmoothPlastic, 0, false, false)

	-- Ensure SpawnPoint & ExitPoint sit squarely on the widened entrance apron
	local sp = plot:FindFirstChild("SpawnPoint")
	if sp and sp:IsA("BasePart") then
		sp.CFrame = originCf * CFrame.new(-22.8, 0.5, -27.2)
		sp.Anchored = true
		sp.Transparency = 1
		sp.CanCollide = false
		sp.CanQuery = false
	end
	local ep = plot:FindFirstChild("ExitPoint")
	if ep and ep:IsA("BasePart") then
		ep.CFrame = originCf * CFrame.new(22.8, 0.5, -27.2)
		ep.Anchored = true
		ep.Transparency = 1
		ep.CanCollide = false
		ep.CanQuery = false
	end

	-- -------------------------------------------------------------------------
	-- 4B. ROOF SIGNAGE (SignSlot + SignAnchor + Double-Sided Crisp ActiveSign)
	-- -------------------------------------------------------------------------
	local rukoArch = plot:FindFirstChild("RukoArchitecture")
	local rukoMin: Vector3? = nil
	local rukoMax: Vector3? = nil
	if rukoArch then
		rukoMin, rukoMax = computeLocalBounds(originCf, rukoArch)
	end
	local _ = rukoMin
	local visualMounts = getOrCreateFolder(plot, "VisualMounts")
	local signMount = getOrCreateFolder(visualMounts, "Sign")

	local signSlot = plot:FindFirstChild("SignSlot") :: BasePart?
	local signLocalPos = Vector3.new(-10.5, 14.85, -13.8)
	local signSize = Vector3.new(18.6, 3.6, 0.45)
	if signSlot and signSlot:IsA("BasePart") then
		local lp = originCf:PointToObjectSpace(signSlot.Position)
		signLocalPos = Vector3.new(lp.X, math.max(lp.Y, 14.6), lp.Z)
		signSize = signSlot.Size
	elseif signMount:FindFirstChildWhichIsA("Instance") then
		local sMin, sMax = computeLocalBounds(originCf, signMount)
		if sMin and sMax then
			local c = (sMin + sMax) * 0.5
			signLocalPos = Vector3.new(c.X, math.max(c.Y, 14.6), c.Z)
		end
	end

	local canonicalSignCf = originCf * CFrame.new(signLocalPos)
	local slotPart = upsertPart(plot, "SignSlot", signSize, canonicalSignCf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1, false, false)
	slotPart.CastShadow = false
	local anchorPart = upsertPart(plot, "SignAnchor", signSize, canonicalSignCf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1, false, false)
	anchorPart.CastShadow = false

	-- Add sturdy iron roof-sign support struts inside KavlingBorder68x56 so the elevated roof sign never floats!
	for sIdx, sxOff in ipairs({ -6.8, 6.8 }) do
		upsertPart(
			borderFolder,
			"TiangPenyanggaPlangAtap_" .. tostring(sIdx),
			Vector3.new(0.28, 2.2, 0.28),
			originCf * CFrame.new(signLocalPos.X + sxOff, signLocalPos.Y - 1.5, signLocalPos.Z + 0.18),
			COL_IRON,
			Enum.Material.Metal,
			0,
			false,
			false
		)
	end

	-- Mount crisp Edit-mode ActiveSign matching PlotService contract (accent-colored board, cream/gold frame, Front+Back text!)
	signMount:ClearAllChildren()
	local activeSign = Instance.new("Model")
	activeSign.Name = "ActiveSign"
	local sW, sH, sD = 18.4, 3.6, 0.46
	local signBoard = makePart(activeSign, "SignBoard", Vector3.new(sW, sH, sD), canonicalSignCf, accent, Enum.Material.SmoothPlastic, 0, false, false)
	activeSign.PrimaryPart = signBoard
	local frameCol = Color3.fromRGB(244, 238, 222)
	makePart(activeSign, "FrameTop", Vector3.new(sW + 0.50, 0.28, sD + 0.18), canonicalSignCf * CFrame.new(0, sH * 0.5 + 0.13, 0), frameCol, Enum.Material.Metal, 0, false, false)
	makePart(activeSign, "FrameBot", Vector3.new(sW + 0.50, 0.28, sD + 0.18), canonicalSignCf * CFrame.new(0, -sH * 0.5 - 0.13, 0), frameCol, Enum.Material.Metal, 0, false, false)
	makePart(activeSign, "FrameL", Vector3.new(0.30, sH + 0.54, sD + 0.18), canonicalSignCf * CFrame.new(-sW * 0.5 - 0.14, 0, 0), frameCol, Enum.Material.Metal, 0, false, false)
	makePart(activeSign, "FrameR", Vector3.new(0.30, sH + 0.54, sD + 0.18), canonicalSignCf * CFrame.new(sW * 0.5 + 0.14, 0, 0), frameCol, Enum.Material.Metal, 0, false, false)
	buildSignSurfaceGui(signBoard, "SignGui_Front", Enum.NormalId.Front, emptyTitle, emptySub, accent, 1.0, Color3.fromRGB(255, 252, 236), Color3.fromRGB(255, 238, 168), true)
	buildSignSurfaceGui(signBoard, "SignGui_Back", Enum.NormalId.Back, emptyTitle, emptySub, accent, 1.0, Color3.fromRGB(255, 252, 236), Color3.fromRGB(255, 238, 168), true)
	activeSign.Parent = signMount

	-- Also add crisp text stroke on PapanDepanKasir
	local csp = plot:FindFirstChild("CreatorStoreProps")
	local papanKasir = csp and csp:FindFirstChild("PapanDepanKasir")
	if papanKasir then
		for _, d in ipairs(papanKasir:GetDescendants()) do
			if d:IsA("TextLabel") then
				d.AutoLocalize = false
				ensureTextStroke(d, 2.0, 0.25)
			end
		end
	end

	-- -------------------------------------------------------------------------
	-- 4C. STATUS SIGN ("BUKA / ISTIRAHAT") W/ REAL CEILING HANGERS & REACHABLE PROMPT
	-- -------------------------------------------------------------------------
	-- Remove any old StatusSign or Stage0_StatusSignVisual anywhere in plot
	for _, d in ipairs(plot:GetDescendants()) do
		if d.Name == "Stage0_StatusSignVisual" or d.Name == "StatusSign" then
			d:Destroy()
		end
	end

	local statusLocal = Vector3.new(-25.4, 7.65, -14.8)
	local statusCf = originCf * CFrame.new(statusLocal)
	local statusAnchor = upsertPart(plot, "StatusSignAnchor", Vector3.new(3.8, 2.2, 1.2), statusCf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1, false, false)
	statusAnchor.CastShadow = false
	local restPrompt = statusAnchor:FindFirstChild("RestModePrompt") :: ProximityPrompt?
	if not restPrompt then
		restPrompt = Instance.new("ProximityPrompt")
		restPrompt.Name = "RestModePrompt"
		restPrompt.Parent = statusAnchor
	end
	restPrompt.ActionText = "Ubah Status Buka/Istirahat"
	restPrompt.ObjectText = "Papan Status Loket"
	restPrompt.KeyboardKeyCode = Enum.KeyCode.E
	restPrompt.MaxActivationDistance = 12
	restPrompt.HoldDuration = 0
	restPrompt.ClickablePrompt = false
	restPrompt.RequiresLineOfSight = false
	restPrompt.Enabled = false

	local statusWrapper = Instance.new("Model")
	statusWrapper.Name = "StatusSign"
	local statusVis = Instance.new("Model")
	statusVis.Name = "Stage0_StatusSignVisual"

	-- Wrought-iron ceiling hanger rods anchoring up into the front canopy structure (Y = 7.65 .. 11.35 -> zero floating!)
	makePart(statusVis, "CeilingMountPlate", Vector3.new(3.6, 0.14, 0.55), statusCf * CFrame.new(0, 3.65, 0), COL_IRON, Enum.Material.Metal, 0, false, false)
	makePart(statusVis, "HangerRodL", Vector3.new(0.12, 2.55, 0.12), statusCf * CFrame.new(-1.35, 2.38, 0), COL_IRON, Enum.Material.Metal, 0, false, false)
	makePart(statusVis, "HangerRodR", Vector3.new(0.12, 2.55, 0.12), statusCf * CFrame.new(1.35, 2.38, 0), COL_IRON, Enum.Material.Metal, 0, false, false)
	makePart(statusVis, "BracketBar", Vector3.new(4.2, 0.18, 0.22), statusCf * CFrame.new(0, 1.15, 0), COL_IRON, Enum.Material.Metal, 0, false, false)
	makePart(statusVis, "ChainL", Vector3.new(0.09, 0.55, 0.09), statusCf * CFrame.new(-1.35, 0.88, 0), Color3.fromRGB(76, 80, 88), Enum.Material.Metal, 0, false, false)
	makePart(statusVis, "ChainR", Vector3.new(0.09, 0.55, 0.09), statusCf * CFrame.new(1.35, 0.88, 0), Color3.fromRGB(76, 80, 88), Enum.Material.Metal, 0, false, false)
	makePart(statusVis, "PlaqueBorder", Vector3.new(4.0, 1.92, 0.20), statusCf, Color3.fromRGB(94, 58, 32), Enum.Material.Wood, 0, false, false)
	local plaque = makePart(statusVis, "StatusPlaque", Vector3.new(3.8, 1.75, 0.26), statusCf, Color3.fromRGB(118, 76, 42), Enum.Material.WoodPlanks, 0, false, false)
	plaque:SetAttribute("StatusMode", "BUKA")
	buildSignSurfaceGui(plaque, "SignGui_Front", Enum.NormalId.Front, "BUKA", "MELAYANI PPOB", Color3.fromRGB(22, 134, 76), 0, Color3.fromRGB(255, 252, 236), Color3.fromRGB(228, 255, 232), false)
	buildSignSurfaceGui(plaque, "SignGui_Back", Enum.NormalId.Back, "BUKA", "MELAYANI PPOB", Color3.fromRGB(22, 134, 76), 0, Color3.fromRGB(255, 252, 236), Color3.fromRGB(228, 255, 232), false)

	local statusLight = Instance.new("PointLight")
	statusLight.Name = "StatusSignGlow"
	statusLight.Color = Color3.fromRGB(255, 232, 184)
	statusLight.Brightness = 0.24
	statusLight.Range = 8
	statusLight.Shadows = false
	statusLight.Parent = plaque

	statusVis.PrimaryPart = plaque
	statusVis.Parent = statusWrapper
	statusWrapper.PrimaryPart = plaque
	statusWrapper.Parent = csp or plot

	-- -------------------------------------------------------------------------
	-- 4D. RELOCATE COLLIDING VEHICLES, DE-CONFLICT QUEUENODE_01..12 & TIDY TERRACE
	-- -------------------------------------------------------------------------
	if csp then
		local motor1 = csp:FindFirstChild("MotorWargaParkir1")
		if motor1 and motor1:IsA("Model") then
			placePropGroundedAtLocal(originCf, plotTopY, motor1, Vector3.new(-28.6, 1.5, -22.6), nil)
		end
		local bike = csp:FindFirstChild("SepedaTerasLoket")
		if bike and bike:IsA("Model") then
			placePropGroundedAtLocal(originCf, plotTopY, bike, Vector3.new(28.4, 1.5, -22.6), -26)
		end

		-- Tidy KursiTunggu1..4 cleanly along SeatNode_01..04 waiting zone so zero tangling with trash bin or pillars
		local seatNodesFolder = plot:FindFirstChild("SeatNodes")
		for sIdx = 1, 4 do
			local chair = csp:FindFirstChild("KursiTunggu" .. tostring(sIdx))
			local sNode = seatNodesFolder and seatNodesFolder:FindFirstChild(string.format("SeatNode_%02d", sIdx))
			if chair and chair:IsA("Model") and sNode and sNode:IsA("BasePart") then
				local sLocal = originCf:PointToObjectSpace(sNode.Position)
				local floorY = samplePlotFloorY(plot, sNode.Position.X, sNode.Position.Z, plotTopY + 0.15)
				placePropGroundedAtLocal(originCf, floorY, chair, Vector3.new(sLocal.X, 1.5, sLocal.Z), nil)
			elseif chair and chair:IsA("BasePart") and sNode and sNode:IsA("BasePart") then
				local floorY = samplePlotFloorY(plot, sNode.Position.X, sNode.Position.Z, plotTopY + 0.15)
				chair.Anchored = true
				chair.CanCollide = false
				chair.CanQuery = false
				chair.CFrame = CFrame.new(sNode.Position.X, floorY + chair.Size.Y * 0.5, sNode.Position.Z) * chair.CFrame.Rotation
			end
		end

		-- Move any terrace trash bin cleanly beside outer-right terrace column base, clear of chairs & Wing 1 entrance
		for _, ch in ipairs(csp:GetChildren()) do
			local nl = string.lower(ch.Name)
			if string.find(nl, "sampah") or string.find(nl, "trash") or string.find(nl, "bin") then
				if ch:IsA("Model") then
					placePropGroundedAtLocal(originCf, plotTopY, ch, Vector3.new(7.8, 1.2, -15.2), nil)
				elseif ch:IsA("BasePart") then
					ch.Anchored = true
					ch.CanCollide = false
					ch.CanQuery = false
					ch.CFrame = originCf * CFrame.new(7.8, 0.20 + ch.Size.Y * 0.5, -15.2)
				end
			end
		end
	end

	-- Re-layout QueueNode_01..12 into 4-lane staggered courtyard queue facing Counter_1.CustomerSpot
	local counters = plot:FindFirstChild("Counters")
	local c1 = counters and counters:FindFirstChild("Counter_1")
	local c1Cust = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?
	local lookTargetWorld = if c1Cust then c1Cust.Position else originCf:PointToWorldSpace(Vector3.new(-16.5, 0.64, -4.5))

	local qNodes = getOrCreateFolder(plot, "QueueNodes")
	for qIdx = 1, 12 do
		local qName = string.format("QueueNode_%02d", qIdx)
		local wpWorld = originCf:PointToWorldSpace(QUEUE_LOCAL_OFFSETS[qIdx])
		local flatTarget = Vector3.new(lookTargetWorld.X, wpWorld.Y, lookTargetWorld.Z)
		local qCf = if (flatTarget - wpWorld).Magnitude > 0.2 then CFrame.lookAt(wpWorld, flatTarget) else (originCf * CFrame.new(QUEUE_LOCAL_OFFSETS[qIdx]))
		local qp = upsertPart(qNodes, qName, Vector3.new(2.0, 0.4, 2.0), qCf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1, false, false)
		qp.CastShadow = false
	end

	-- -------------------------------------------------------------------------
	-- 4E. EXPANSIONWING_1 & EXPANSIONWING_2 SIGHTLINES, LEFT WALL, STAFF CHAIRS & LIGHTS
	-- -------------------------------------------------------------------------
	local expZones = plot:FindFirstChild("ExpansionZones")
	local wing1 = expZones and expZones:FindFirstChild("ExpansionWing_1")
	local wing2 = expZones and expZones:FindFirstChild("ExpansionWing_2")

	if wing1 then
		-- 1) Widen rear archway (Z = +6.4) from 7.2 -> 14.5 studs (X = 9.6..24.15) for unobstructed sightline & walkway into Wing 2!
		local bwL = upsertPart(wing1, "Wing1_BackWallL", Vector3.new(1.6, 14.0, 0.85), originCf * CFrame.new(8.8, 7.5, 6.4), COL_CREAM, Enum.Material.Concrete, 1, false, false)
		setHiddenExpansionAttrs(bwL, 0, true, true)
		local bwR = upsertPart(wing1, "Wing1_BackWallR", Vector3.new(6.8, 14.0, 0.85), originCf * CFrame.new(27.55, 7.5, 6.4), COL_CREAM, Enum.Material.Concrete, 1, false, false)
		setHiddenExpansionAttrs(bwR, 0, true, true)
		local bwH = upsertPart(wing1, "Wing1_BackHeader", Vector3.new(14.6, 3.6, 0.85), originCf * CFrame.new(16.88, 12.65, 6.4), COL_CREAM, Enum.Material.Concrete, 1, false, false)
		setHiddenExpansionAttrs(bwH, 0, true, true)
		local archTrim = upsertPart(wing1, "Wing1_ArchwayTrim", Vector3.new(14.6, 0.36, 0.96), originCf * CFrame.new(16.88, 10.72, 6.4), accent, Enum.Material.SmoothPlastic, 1, false, false)
		archTrim:SetAttribute("PlotTint", "accent")
		setHiddenExpansionAttrs(archTrim, 0, false, false)

		-- 2) Shift Wing1_ChairSeat & Wing1_ChairBack +2.4 studs off Counter_2.EmployeeSpot so KasirNPC_P*_C2 is never impaled!
		local c2 = counters and counters:FindFirstChild("Counter_2")
		local c2Emp = c2 and c2:FindFirstChild("EmployeeSpot") :: BasePart?
		local c2EmpLocal = if c2Emp then originCf:PointToObjectSpace(c2Emp.Position) else Vector3.new(20.5, 0.62, -0.5)
		local w1Seat = upsertPart(wing1, "Wing1_ChairSeat", Vector3.new(1.8, 0.28, 1.8), originCf * CFrame.new(c2EmpLocal.X + 2.4, 1.85, c2EmpLocal.Z + 0.2), Color3.fromRGB(48, 54, 62), Enum.Material.SmoothPlastic, 1, false, false)
		setHiddenExpansionAttrs(w1Seat, 0, false, false)
		local w1Back = upsertPart(wing1, "Wing1_ChairBack", Vector3.new(1.8, 2.0, 0.28), originCf * CFrame.new(c2EmpLocal.X + 2.4, 2.95, c2EmpLocal.Z + 1.0), Color3.fromRGB(48, 54, 62), Enum.Material.SmoothPlastic, 1, false, false)
		setHiddenExpansionAttrs(w1Back, 0, false, false)

		-- Cashier zone floor mat & warm ceiling light fixture in Wing 1
		local w1Mat = upsertPart(wing1, "Wing1_KarpetKasir", Vector3.new(5.2, 0.05, 3.2), originCf * CFrame.new(c2EmpLocal.X, 0.54, c2EmpLocal.Z), darkAccent, Enum.Material.Fabric, 1, false, false)
		w1Mat:SetAttribute("PlotTint", "dark")
		setHiddenExpansionAttrs(w1Mat, 0, false, false)

		local w1Lamp = upsertPart(wing1, "Wing1_CeilingLamp", Vector3.new(3.2, 0.22, 1.4), originCf * CFrame.new(19.5, 14.35, -3.5), Color3.fromRGB(255, 246, 224), Enum.Material.Neon, 1, false, false)
		setHiddenExpansionAttrs(w1Lamp, 0.15, false, false)
		local w1Light = w1Lamp:FindFirstChild("Wing1_Light") :: PointLight?
		if not w1Light then
			w1Light = Instance.new("PointLight")
			w1Light.Name = "Wing1_Light"
			w1Light.Parent = w1Lamp
		end
		w1Light.Color = Color3.fromRGB(255, 226, 176)
		w1Light.Brightness = 0.32
		w1Light.Range = 16
		w1Light.Shadows = false
		setHiddenExpansionAttrs(w1Light, 0, false, false)

		-- Ensure Wing1_Banner text has crisp stroke
		local w1Banner = wing1:FindFirstChild("Wing1_Banner")
		if w1Banner then
			for _, d in ipairs(w1Banner:GetDescendants()) do
				if d:IsA("TextLabel") then
					d.AutoLocalize = false
					ensureTextStroke(d, 1.8, 0.25)
				end
			end
		end
	end

	if wing2 then
		-- 1) Close missing left wall behind Starter Ruko rear corner (X = 8.15, Z = rukoBackZ .. 25.0)
		local rukoBackZ = if rukoMax then math.clamp(rukoMax.Z - 0.25, 6.4, 20.5) else 15.8
		local leftLen = math.max(4.0, 25.0 - rukoBackZ)
		local leftCz = (rukoBackZ + 25.0) * 0.5
		local w2Left = upsertPart(wing2, "Wing2_WallLeft", Vector3.new(0.85, 14.2, leftLen), originCf * CFrame.new(8.15, 7.6, leftCz), COL_CREAM, Enum.Material.Concrete, 1, false, false)
		setHiddenExpansionAttrs(w2Left, 0, true, true)
		local w2LeftLow = upsertPart(wing2, "Wing2_WallLeftLow", Vector3.new(0.95, 4.0, leftLen + 0.05), originCf * CFrame.new(8.15, 2.5, leftCz), accent, Enum.Material.Concrete, 1, false, false)
		w2LeftLow:SetAttribute("PlotTint", "accent")
		setHiddenExpansionAttrs(w2LeftLow, 0, true, true)

		-- 2) Add staff chair + cashier mat behind Counter_3 (offset +2.4 studs clear of EmployeeSpot!)
		local c3 = counters and counters:FindFirstChild("Counter_3")
		local c3Emp = c3 and c3:FindFirstChild("EmployeeSpot") :: BasePart?
		local c3EmpLocal = if c3Emp then originCf:PointToObjectSpace(c3Emp.Position) else Vector3.new(16.5, 0.62, 20.2)
		local w2Seat = upsertPart(wing2, "Wing2_ChairSeat", Vector3.new(1.8, 0.28, 1.8), originCf * CFrame.new(c3EmpLocal.X + 2.4, 1.85, c3EmpLocal.Z + 0.2), Color3.fromRGB(48, 54, 62), Enum.Material.SmoothPlastic, 1, false, false)
		setHiddenExpansionAttrs(w2Seat, 0, false, false)
		local w2Back = upsertPart(wing2, "Wing2_ChairBack", Vector3.new(1.8, 2.0, 0.28), originCf * CFrame.new(c3EmpLocal.X + 2.4, 2.95, c3EmpLocal.Z + 1.0), Color3.fromRGB(48, 54, 62), Enum.Material.SmoothPlastic, 1, false, false)
		setHiddenExpansionAttrs(w2Back, 0, false, false)

		local w2Mat = upsertPart(wing2, "Wing2_KarpetKasir", Vector3.new(5.0, 0.05, 3.0), originCf * CFrame.new(c3EmpLocal.X, 0.54, c3EmpLocal.Z), darkAccent, Enum.Material.Fabric, 1, false, false)
		w2Mat:SetAttribute("PlotTint", "dark")
		setHiddenExpansionAttrs(w2Mat, 0, false, false)

		-- 3) Warm ceiling light + cozy VIP table tea tray & corner planter in Wing 2
		local w2Lamp = upsertPart(wing2, "Wing2_CeilingLamp", Vector3.new(3.2, 0.22, 1.4), originCf * CFrame.new(19.5, 14.35, 15.8), Color3.fromRGB(255, 246, 224), Enum.Material.Neon, 1, false, false)
		setHiddenExpansionAttrs(w2Lamp, 0.15, false, false)
		local w2Light = w2Lamp:FindFirstChild("Wing2_Light") :: PointLight?
		if not w2Light then
			w2Light = Instance.new("PointLight")
			w2Light.Name = "Wing2_Light"
			w2Light.Parent = w2Lamp
		end
		w2Light.Color = Color3.fromRGB(255, 226, 176)
		w2Light.Brightness = 0.32
		w2Light.Range = 16
		w2Light.Shadows = false
		setHiddenExpansionAttrs(w2Light, 0, false, false)

		local vipTray = upsertPart(wing2, "Wing2_VipTeaTray", Vector3.new(1.3, 0.10, 1.8), originCf * CFrame.new(24.8, 1.85, 15.5), Color3.fromRGB(214, 174, 96), Enum.Material.Wood, 1, false, false)
		setHiddenExpansionAttrs(vipTray, 0, false, false)
		local vipPot = upsertPart(wing2, "Wing2_CornerPot", Vector3.new(1.4, 1.3, 1.4), originCf * CFrame.new(29.2, 1.18, 9.2), COL_BRICK, Enum.Material.Brick, 1, false, false)
		setHiddenExpansionAttrs(vipPot, 0, false, false)
		local vipBush = upsertPart(wing2, "Wing2_CornerPlant", Vector3.new(2.2, 2.6, 2.2), originCf * CFrame.new(29.2, 2.85, 9.2), Color3.fromRGB(62, 142, 58), Enum.Material.Grass, 1, false, false)
		if not vipBush:FindFirstChildOfClass("SpecialMesh") then
			Instance.new("SpecialMesh", vipBush).MeshType = Enum.MeshType.Sphere
		end
		setHiddenExpansionAttrs(vipBush, 0, false, false)

		local w2Plaque = wing2:FindFirstChild("Wing2_VipPlaque")
		if w2Plaque then
			for _, d in ipairs(w2Plaque:GetDescendants()) do
				if d:IsA("TextLabel") then
					d.AutoLocalize = false
					ensureTextStroke(d, 1.8, 0.25)
				end
			end
		end
	end

	-- -------------------------------------------------------------------------
	-- 4F. STARTER RUKO INTERIOR PROPS DE-CLIPPING & PROMPT HYGIENE
	-- -------------------------------------------------------------------------
	if csp then
		-- 1) Measure back-wall supply shelves (any non-sign model/part near back wall Z > 10, X in [-22, -13])
		local shelfMaxY = -math.huge
		for _, ch in ipairs(csp:GetChildren()) do
			if ch.Name ~= "KalenderWarga2026" and ch.Name ~= "PosterLayananResmi" and ch.Name ~= "Stage0_RouterWallBox" and ch.Name ~= "Stage0_MCBBoxVisual" and ch.Name ~= "KipasAnginBerdiri" then
				local bMin, bMax = computeLocalBounds(originCf, ch)
				if bMin and bMax and bMax.Z > 10.5 and bMax.X > -22.5 and bMin.X < -13.0 and bMax.Y < 9.5 then
					if bMax.Y > shelfMaxY then
						shelfMaxY = bMax.Y
					end
				end
			end
		end

		for _, signName in ipairs({ "KalenderWarga2026", "PosterLayananResmi" }) do
			local wallSign = csp:FindFirstChild(signName)
			if wallSign and shelfMaxY > 4.0 then
				local sMin, sMax = computeLocalBounds(originCf, wallSign)
				if sMin and sMax and sMin.Y < shelfMaxY + 0.18 then
					local liftY = (shelfMaxY + 0.24) - sMin.Y
					if wallSign:IsA("BasePart") then
						wallSign.CFrame = wallSign.CFrame + Vector3.new(0, liftY, 0)
					elseif wallSign:IsA("Model") then
						wallSign:PivotTo(wallSign:GetPivot() + Vector3.new(0, liftY, 0))
					end
				end
			end
		end

		-- 2) Place KipasAnginBerdiri cleanly on interior ceramic floor clear of photocopier & back shelves, blowing toward counter/seats (-53 deg)
		local fan = csp:FindFirstChild("KipasAnginBerdiri")
		if fan and fan:IsA("Model") then
			local fanTargetWorld = originCf:PointToWorldSpace(Vector3.new(-25.0, 1.0, 5.2))
			local interiorFloorY = samplePlotFloorY(plot, fanTargetWorld.X, fanTargetWorld.Z, plotTopY + 0.25)
			placePropGroundedAtLocal(originCf, interiorFloorY, fan, Vector3.new(-25.0, 1.2, 5.2), -53)
		end
	end

	-- 3) Prompt hygiene across plot (0 ClickablePrompt cursor traps, Edit baseline Enabled = false)
	for _, d in ipairs(plot:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			d.ClickablePrompt = false
			d.RequiresLineOfSight = false
			d.Enabled = false
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end

	stats.plotsFixed += 1
end

-- Final zero-script sanity sweep on touched containers
local strayScripts = 0
for _, container in ipairs({ roadsFolder, plotsFolder, signsAssets }) do
	if container then
		for _, d in ipairs(container:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				strayScripts += 1
				d:Destroy()
			end
		end
	end
end

return string.format(
	"FIX_04_PLOTS_AND_GANGS_OK: gangsExtended=%d thresholds=%d portalsAdded=%d portalsNormalized=%d signPrefabs=%d plotsFixed=%d strayScriptsRemoved=%d",
	stats.gangsExtended,
	stats.thresholdsBuilt,
	stats.portalsAdded,
	stats.portalsNormalized,
	stats.signPrefabsFixed,
	stats.plotsFixed,
	strayScripts
)
