--!strict
-- tools/prepublish_audit/00_harvest_p1_houses.luau
-- Chunk 1/4 (<65 KB JSON): meta + RumahWarga (42) + PolishingGangWarga (42)

local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local function round3(n: number): number
	if n ~= n then return 0 end
	return math.floor(n * 1000 + 0.5) / 1000
end

local function vec3Arr(v: Vector3): { number }
	return { round3(v.X), round3(v.Y), round3(v.Z) }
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

local function partTiltDeg(part: BasePart): number
	if part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then
		local best = math.max(math.abs(part.CFrame.RightVector.Y), math.abs(part.CFrame.UpVector.Y), math.abs(part.CFrame.LookVector.Y))
		return round3(math.deg(math.acos(math.clamp(best, 0, 1))))
	end
	return round3(math.deg(math.acos(math.clamp(part.CFrame.UpVector:Dot(Vector3.new(0, 1, 0)), -1, 1))))
end

local function partYawDeg(cf: CFrame): number
	local look = cf.LookVector
	return round3(math.deg(math.atan2(-look.X, -look.Z)))
end

local function computeVisibleBounds(root: Instance)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local partCount, visibleCount, scriptCount, maxTilt = 0, 0, 0, 0
	local function visit(inst: Instance)
		if inst:IsA("LuaSourceContainer") then
			scriptCount += 1
		elseif inst:IsA("BasePart") then
			partCount += 1
			if inst.Transparency < 0.95 then
				visibleCount += 1
				local bMin, bMax = partWorldBounds(inst)
				if bMin.X < minX then minX = bMin.X end
				if bMin.Y < minY then minY = bMin.Y end
				if bMin.Z < minZ then minZ = bMin.Z end
				if bMax.X > maxX then maxX = bMax.X end
				if bMax.Y > maxY then maxY = bMax.Y end
				if bMax.Z > maxZ then maxZ = bMax.Z end
				local t = partTiltDeg(inst)
				if t > maxTilt then maxTilt = t end
			end
		end
	end
	visit(root)
	for _, d in ipairs(root:GetDescendants()) do visit(d) end
	if visibleCount == 0 then
		local p = if root:IsA("Model") then root:GetPivot().Position elseif root:IsA("BasePart") then root.Position else Vector3.zero
		return { partCount = partCount, visibleCount = 0, min = p, max = p, size = Vector3.zero, center = p, scriptCount = scriptCount, maxTiltDeg = 0 }
	end
	local vMin, vMax = Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
	return { partCount = partCount, visibleCount = visibleCount, min = vMin, max = vMax, size = vMax - vMin, center = (vMin + vMax) * 0.5, scriptCount = scriptCount, maxTiltDeg = round3(maxTilt) }
end

local mapFolder = Workspace:FindFirstChild("Map")
local envFolder = mapFolder and mapFolder:FindFirstChild("Environment")
local plotsFolder = Workspace:FindFirstChild("Plots")

local function sampleGroundTopY(x: number, z: number, startY: number, excludeInst: Instance?): (number, string)
	local excludes: { Instance } = {}
	if excludeInst then table.insert(excludes, excludeInst) end
	if envFolder then
		for _, nm in ipairs({ "PepohonanKampung", "TiangDanKabel", "WargaAmbient", "PropertiHidup", "HorizonPerbukitan", "PerimeterBarriers", "RumahWarga", "PolishingGangWarga" }) do
			local f = envFolder:FindFirstChild(nm)
			if f and f ~= excludeInst then table.insert(excludes, f) end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true
	local curY = startY
	for _ = 1, 6 do
		local res = Workspace:Raycast(Vector3.new(x, curY, z), Vector3.new(0, -40, 0), params)
		if not res then break end
		local hit = res.Instance
		if hit:IsA("BasePart") and hit.Transparency < 0.95 and res.Normal.Y > 0.65 then
			return round3(res.Position.Y), hit.Name
		end
		table.insert(excludes, hit)
		params.FilterDescendantsInstances = excludes
		curY = res.Position.Y - 0.05
	end
	local bp = Workspace:FindFirstChild("Baseplate")
	if bp and bp:IsA("BasePart") then
		return round3(bp.Position.Y + bp.Size.Y * 0.5), "Baseplate"
	end
	return -0.08, "none"
end

local function aabbOverlapXZ(aMin: Vector3, aMax: Vector3, bMin: Vector3, bMax: Vector3): boolean
	return aMin.X <= bMax.X and aMax.X >= bMin.X and aMin.Z <= bMax.Z and aMax.Z >= bMin.Z
end

local function aabbDistanceXZ(aMin: Vector3, aMax: Vector3, bMin: Vector3, bMax: Vector3): number
	local dx = math.max(0, math.max(aMin.X - bMax.X, bMin.X - aMax.X))
	local dz = math.max(0, math.max(aMin.Z - bMax.Z, bMin.Z - aMax.Z))
	return round3(math.sqrt(dx * dx + dz * dz))
end

local strayWorldScripts = {}
for _, root in ipairs({ mapFolder, plotsFolder }) do
	if root then
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then table.insert(strayWorldScripts, d:GetFullName()) end
		end
	end
end

local tempTestScripts = {}
for _, container in ipairs({ ServerScriptService, StarterPlayer, Workspace }) do
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			local nl = string.lower(d.Name)
			if string.find(nl, "temp") or string.find(nl, "tmp") or string.find(nl, "_qa") or string.find(nl, "verify") or string.find(nl, "audit") or string.find(nl, "test_run") then
				table.insert(tempTestScripts, d:GetFullName())
			end
		end
	end
end

local yardRecords = {}
local yardBoundsMap = {}
local polishFolder = envFolder and envFolder:FindFirstChild("PolishingGangWarga")
if polishFolder then
	for _, yard in ipairs(polishFolder:GetChildren()) do
		local b = computeVisibleBounds(yard)
		local fenceMaxY = -math.huge
		local fenceCount, culvertCount, bridgeCount = 0, 0, 0
		local fenceParts = {}
		for _, d in ipairs(yard:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.95 then
				local nl = string.lower(d.Name)
				local pMin, pMax = partWorldBounds(d)
				if string.find(nl, "pagar") or string.find(nl, "fence") or string.find(nl, "tiang") or string.find(nl, "gerbang") then
					fenceCount += 1
					if pMax.Y > fenceMaxY then fenceMaxY = pMax.Y end
					table.insert(fenceParts, { min = pMin, max = pMax, name = d.Name })
				elseif string.find(nl, "selokan") or string.find(nl, "got") or string.find(nl, "culvert") or string.find(nl, "parit") then
					culvertCount += 1
				elseif string.find(nl, "jembatan") or string.find(nl, "titian") or string.find(nl, "bridge") then
					bridgeCount += 1
				end
			end
		end
		table.insert(yardRecords, {
			name = yard.Name,
			partCount = b.partCount,
			min = vec3Arr(b.min),
			max = vec3Arr(b.max),
			size = vec3Arr(b.size),
			center = vec3Arr(b.center),
			fenceCount = fenceCount,
			fenceMaxY = if fenceMaxY > -math.huge then round3(fenceMaxY) else nil,
			culvertCount = culvertCount,
			bridgeCount = bridgeCount,
			scriptCount = b.scriptCount,
		})
		yardBoundsMap[yard.Name] = { bounds = b, fenceParts = fenceParts }
	end
end

local rumahRecords = {}
local rumahFolder = envFolder and envFolder:FindFirstChild("RumahWarga")
if rumahFolder then
	for idx, house in ipairs(rumahFolder:GetChildren()) do
		local b = computeVisibleBounds(house)
		local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, house)
		local pivotCf = if house:IsA("Model") then house:GetPivot() elseif house:IsA("BasePart") then house.CFrame else CFrame.new(b.center)
		local doors, windows = {}, {}
		local wallMaxH = 0
		local floorTopY = gY
		for _, d in ipairs(house:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.95 then
				local nl = string.lower(d.Name)
				local pMin, pMax = partWorldBounds(d)
				local pSz = pMax - pMin
				if string.find(nl, "pintu") or string.find(nl, "door") then
					table.insert(doors, { name = d.Name, h = round3(pSz.Y), w = round3(math.max(pSz.X, pSz.Z)), minY = round3(pMin.Y), maxY = round3(pMax.Y) })
				elseif string.find(nl, "jendela") or string.find(nl, "window") or string.find(nl, "kaca") then
					table.insert(windows, { name = d.Name, h = round3(pSz.Y), minY = round3(pMin.Y), maxY = round3(pMax.Y) })
				elseif string.find(nl, "dinding") or string.find(nl, "wall") or string.find(nl, "badan") or string.find(nl, "body") then
					if pSz.Y > wallMaxH then wallMaxH = round3(pSz.Y) end
				elseif string.find(nl, "lantai") or string.find(nl, "teras") or string.find(nl, "halaman") or string.find(nl, "pelataran") or string.find(nl, "floor") then
					if pMax.Y > floorTopY and pMax.Y < b.min.Y + 2.5 then floorTopY = round3(pMax.Y) end
				end
			end
		end

		local nearestYardName, nearestYardDist, minFenceClearance = nil, math.huge, math.huge
		local overlappingFences = {}
		for yName, yInfo in pairs(yardBoundsMap) do
			local dist = (yInfo.bounds.center - b.center).Magnitude
			if dist < nearestYardDist then
				nearestYardDist = dist
				nearestYardName = yName
			end
			if dist < 45 then
				for _, fp in ipairs(yInfo.fenceParts) do
					local dXZ = aabbDistanceXZ(b.min, b.max, fp.min, fp.max)
					if dXZ < minFenceClearance then minFenceClearance = dXZ end
					if aabbOverlapXZ(b.min, b.max, fp.min, fp.max) and fp.max.Y > b.min.Y + 0.5 then
						if #overlappingFences < 6 then
							table.insert(overlappingFences, yName .. "." .. fp.name)
						end
					end
				end
			end
		end

		table.insert(rumahRecords, {
			name = house.Name,
			partCount = b.partCount,
			min = vec3Arr(b.min),
			max = vec3Arr(b.max),
			size = vec3Arr(b.size),
			center = vec3Arr(b.center),
			groundTopY = gY,
			groundHit = gHit,
			floorTopY = floorTopY,
			bottomGap = round3(b.min.Y - gY),
			yawDeg = partYawDeg(pivotCf),
			lookVector = vec3Arr(pivotCf.LookVector),
			maxTiltDeg = b.maxTiltDeg,
			wallMaxH = wallMaxH,
			doors = doors,
			windowCount = #windows,
			windowMinY = if #windows > 0 then windows[1].minY else nil,
			windowH = if #windows > 0 then windows[1].h else nil,
			nearestYard = nearestYardName,
			nearestYardDist = if nearestYardDist < math.huge then round3(nearestYardDist) else nil,
			minFenceClearance = if minFenceClearance < math.huge then round3(minFenceClearance) else nil,
			overlappingFences = overlappingFences,
			scriptCount = b.scriptCount,
		})
		if idx % 15 == 0 then task.wait() end
	end
end

return HttpService:JSONEncode({
	chunk = "p1_houses",
	meta = {
		generatedAtUnix = os.time(),
		streamingEnabled = Workspace.StreamingEnabled,
		streamingMinRadius = Workspace.StreamingMinRadius,
		streamingTargetRadius = Workspace.StreamingTargetRadius,
		strayWorldScriptCount = #strayWorldScripts,
		strayWorldScripts = strayWorldScripts,
		tempTestScripts = tempTestScripts,
		tempDummyPresent = Workspace:FindFirstChild("_TEMP_AUDIT_R15_DUMMIES") ~= nil,
	},
	RumahWarga = rumahRecords,
	PolishingGangWarga = yardRecords,
})
