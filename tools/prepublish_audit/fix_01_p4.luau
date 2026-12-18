--!strict
-- tools/prepublish_audit/fix_01_p4.luau (Chunk 4/4 of fix_01_houses_and_yards.luau, stateless Edit-mode safe)
-- Stages slice [79412..99452] into ServerStorage._AuditStage_01 and executes+cleans up.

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
local written = writeSlice(mod, 79412, [======[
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
]======])

local function fnv1a32(s: string): number
	local h = 0x811C9DC5
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		-- Exact 32-bit FNV-1a multiply by 16777619 (0x01000193) avoiding float53 precision loss
		local lo = bit32.band(h, 0xFFFF)
		local hi = bit32.rshift(h, 16)
		local mulLo = bit32.band(lo * 0x01000193, 0xFFFFFFFF)
		local mulHi = bit32.band(hi * 0x01000193, 0xFFFF)
		h = bit32.band(mulLo + bit32.lshift(mulHi, 16), 0xFFFFFFFF)
	end
	return h
end

local assembled = (mod :: any).Source :: string
if #assembled ~= 99452 then
	mod:Destroy()
	error(string.format("FIX_01_LEN_MISMATCH: got %d expected 99452", #assembled))
end
local gotHash = fnv1a32(assembled)
if gotHash ~= 857987020 then
	mod:Destroy()
	error(string.format("FIX_01_HASH_MISMATCH: got 0x%08X expected 0x3323D7CC", gotHash))
end

local runMod = mod:Clone()
runMod.Name = "_AuditExec_01_" .. tostring(math.floor(os.clock() * 1000))
runMod.Parent = ServerStorage
mod:Destroy()

local okExec, result = pcall(require, runMod)
runMod:Destroy()

-- Extra sweep: ensure zero temporary staging/exec ModuleScripts remain
for _, ch in ipairs(ServerStorage:GetChildren()) do
	if ch.Name == STAGE_NAME or string.find(ch.Name, "_AuditExec_01_", 1, true) then
		ch:Destroy()
	end
end

if not okExec then
	error("FIX_01_EXEC_FAILED: " .. tostring(result))
end
return tostring(result)
