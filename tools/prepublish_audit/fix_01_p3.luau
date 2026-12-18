--!strict
-- tools/prepublish_audit/fix_01_p3.luau (Chunk 3/4 of fix_01_houses_and_yards.luau, stateless Edit-mode safe)
-- Stages slice [52949..79412] into ServerStorage._AuditStage_01.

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

local mod = getOrCreateStage(false)
local written = writeSlice(mod, 52949, [======[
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
]======])
return string.format("FIX_01_P3_STAGED: %d/99452 bytes -> run fix_01_p4.luau next", written)
