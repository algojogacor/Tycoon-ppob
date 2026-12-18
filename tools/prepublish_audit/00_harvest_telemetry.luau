--!strict
-- tools/prepublish_audit/00_harvest_telemetry.luau
-- Runs in Roblox Studio Edit mode via execute_luau.
-- Computes TRUE rotated-part world AABBs on visible BaseParts (Transparency < 0.95)
-- and returns a JSON string ready to save as tools/prepublish_audit/world_telemetry.json.

local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local function round3(n: number): number
	return math.floor(n * 1000 + 0.5) / 1000
end

local function vec3Arr(v: Vector3): { number }
	return { round3(v.X), round3(v.Y), round3(v.Z) }
end

local function partWorldBounds(part: BasePart): (Vector3, Vector3)
	local cf = part.CFrame
	local half = part.Size * 0.5
	local r = cf.RightVector
	local u = cf.UpVector
	local l = cf.LookVector
	local ex = math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z
	local ey = math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z
	local ez = math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
	local pos = cf.Position
	return Vector3.new(pos.X - ex, pos.Y - ey, pos.Z - ez), Vector3.new(pos.X + ex, pos.Y + ey, pos.Z + ez)
end

local function partTiltDeg(part: BasePart): number
	local upDot = math.clamp(part.CFrame.UpVector:Dot(Vector3.new(0, 1, 0)), -1, 1)
	local deg = math.deg(math.acos(upDot))
	if part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then
		-- Cylinders in Roblox have their axis along local X, often rotated 90 deg around Z to stand upright.
		-- Check min angle of X, Y, or Z axes to world Y.
		local dx = math.abs(part.CFrame.RightVector.Y)
		local dy = math.abs(part.CFrame.UpVector.Y)
		local dz = math.abs(part.CFrame.LookVector.Y)
		local best = math.max(dx, dy, dz)
		return round3(math.deg(math.acos(math.clamp(best, 0, 1))))
	end
	return round3(deg)
end

local function partYawDeg(cf: CFrame): number
	local look = cf.LookVector
	return round3(math.deg(math.atan2(-look.X, -look.Z)))
end

local function computeVisibleBounds(root: Instance): {
	hasParts: boolean,
	partCount: number,
	visibleCount: number,
	min: Vector3,
	max: Vector3,
	size: Vector3,
	center: Vector3,
	canCollideCount: number,
	canQueryCount: number,
	scriptCount: number,
	maxTiltDeg: number,
}
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local partCount = 0
	local visibleCount = 0
	local canCollideCount = 0
	local canQueryCount = 0
	local scriptCount = 0
	local maxTilt = 0

	local function visit(inst: Instance)
		if inst:IsA("LuaSourceContainer") then
			scriptCount += 1
		elseif inst:IsA("BasePart") then
			partCount += 1
			if inst.CanCollide then
				canCollideCount += 1
			end
			if inst.CanQuery then
				canQueryCount += 1
			end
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
				if t > maxTilt then
					maxTilt = t
				end
			end
		end
	end

	visit(root)
	for _, d in ipairs(root:GetDescendants()) do
		visit(d)
	end

	if visibleCount == 0 then
		local fallbackPos = Vector3.zero
		if root:IsA("Model") then
			fallbackPos = root:GetPivot().Position
		elseif root:IsA("BasePart") then
			fallbackPos = root.Position
		end
		return {
			hasParts = false,
			partCount = partCount,
			visibleCount = 0,
			min = fallbackPos,
			max = fallbackPos,
			size = Vector3.zero,
			center = fallbackPos,
			canCollideCount = canCollideCount,
			canQueryCount = canQueryCount,
			scriptCount = scriptCount,
			maxTiltDeg = 0,
		}
	end

	local vMin = Vector3.new(minX, minY, minZ)
	local vMax = Vector3.new(maxX, maxY, maxZ)
	return {
		hasParts = true,
		partCount = partCount,
		visibleCount = visibleCount,
		min = vMin,
		max = vMax,
		size = vMax - vMin,
		center = (vMin + vMax) * 0.5,
		canCollideCount = canCollideCount,
		canQueryCount = canQueryCount,
		scriptCount = scriptCount,
		maxTiltDeg = round3(maxTilt),
	}
end

local mapFolder = Workspace:FindFirstChild("Map")
local envFolder = mapFolder and mapFolder:FindFirstChild("Environment")
local plotsFolder = Workspace:FindFirstChild("Plots")

local function collectNonGroundExcludes(extraExclude: Instance?): { Instance }
	local list: { Instance } = {}
	if extraExclude then
		table.insert(list, extraExclude)
	end
	if envFolder then
		for _, nm in ipairs({ "PepohonanKampung", "TiangDanKabel", "WargaAmbient", "PropertiHidup", "HorizonPerbukitan", "PerimeterBarriers" }) do
			local f = envFolder:FindFirstChild(nm)
			if f and f ~= extraExclude then
				table.insert(list, f)
			end
		end
	end
	if mapFolder then
		local q = mapFolder:FindFirstChild("QuestNPCs")
		if q and q ~= extraExclude then
			table.insert(list, q)
		end
		local ex = mapFolder:FindFirstChild("ExchangePoints")
		if ex and ex ~= extraExclude then
			table.insert(list, ex)
		end
	end
	local tempDummies = Workspace:FindFirstChild("_TEMP_AUDIT_R15_DUMMIES")
	if tempDummies then
		table.insert(list, tempDummies)
	end
	return list
end

local function sampleGroundTopY(x: number, z: number, startY: number, excludeInst: Instance?, alsoExcludeHouses: boolean?): (number, string)
	local excludes = collectNonGroundExcludes(excludeInst)
	if alsoExcludeHouses and envFolder then
		local rw = envFolder:FindFirstChild("RumahWarga")
		if rw and rw ~= excludeInst then
			table.insert(excludes, rw)
		end
		local pg = envFolder:FindFirstChild("PolishingGangWarga")
		if pg and pg ~= excludeInst then
			table.insert(excludes, pg)
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true

	local curY = startY
	for _ = 1, 8 do
		local res = Workspace:Raycast(Vector3.new(x, curY, z), Vector3.new(0, -40, 0), params)
		if not res then
			break
		end
		local hit = res.Instance
		if hit:IsA("BasePart") and hit.Transparency < 0.95 and res.Normal.Y > 0.65 then
			return round3(res.Position.Y), hit:GetFullName()
		end
		table.insert(excludes, hit)
		params.FilterDescendantsInstances = excludes
		curY = res.Position.Y - 0.05
	end

	local bp = Workspace:FindFirstChild("Baseplate")
	if bp and bp:IsA("BasePart") then
		return round3(bp.Position.Y + bp.Size.Y * 0.5), "Workspace.Baseplate(fallback)"
	end
	return -0.08, "none"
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

local function collectSurfaceTexts(root: Instance): { any }
	local out = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("SurfaceGui") then
			local texts = {}
			for _, sub in ipairs(d:GetDescendants()) do
				if sub:IsA("TextLabel") and sub.Text ~= "" then
					table.insert(texts, sub.Text)
				end
			end
			local p = d.Parent
			local normal = Vector3.zero
			if p and p:IsA("BasePart") then
				normal = faceWorldNormal(p.CFrame, d.Face)
			end
			table.insert(out, {
				part = p and p.Name or "nil",
				guiName = d.Name,
				face = d.Face.Name,
				enabled = d.Enabled,
				worldNormal = vec3Arr(normal),
				texts = texts,
			})
		end
	end
	return out
end

local function aabbOverlapXZ(aMin: Vector3, aMax: Vector3, bMin: Vector3, bMax: Vector3): boolean
	return aMin.X <= bMax.X and aMax.X >= bMin.X and aMin.Z <= bMax.Z and aMax.Z >= bMin.Z
end

local function aabbDistanceXZ(aMin: Vector3, aMax: Vector3, bMin: Vector3, bMax: Vector3): number
	local dx = math.max(0, math.max(aMin.X - bMax.X, bMin.X - aMax.X))
	local dz = math.max(0, math.max(aMin.Z - bMax.Z, bMin.Z - aMax.Z))
	return round3(math.sqrt(dx * dx + dz * dz))
end

-- =========================================================================
-- 0. BASELINE AUDIT
-- =========================================================================
local strayWorldScripts = {}
for _, root in ipairs({ mapFolder, plotsFolder }) do
	if root then
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				table.insert(strayWorldScripts, d:GetFullName())
			end
		end
	end
end

local tempTestScripts = {}
local function scanTempScripts(container: Instance?)
	if not container then return end
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			local nl = string.lower(d.Name)
			if string.find(nl, "temp") or string.find(nl, "tmp") or string.find(nl, "_qa") or string.find(nl, "verify") or string.find(nl, "audit") or string.find(nl, "test_run") then
				table.insert(tempTestScripts, d:GetFullName())
			end
		end
	end
end
scanTempScripts(ServerScriptService)
scanTempScripts(StarterPlayer)
scanTempScripts(Workspace)

local report: { [string]: any } = {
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
}

-- Pre-collect NPC positions for interior occupancy checks
local allAmbientNpcs = {}
local wargaFolder = envFolder and envFolder:FindFirstChild("WargaAmbient")
if wargaFolder then
	for _, npc in ipairs(wargaFolder:GetChildren()) do
		local b = computeVisibleBounds(npc)
		local hum = npc:FindFirstChildOfClass("Humanoid")
		local hrp = npc:FindFirstChild("HumanoidRootPart")
		local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, npc, false)
		table.insert(allAmbientNpcs, {
			name = npc.Name,
			className = npc.ClassName,
			pos = vec3Arr(b.center),
			minY = round3(b.min.Y),
			maxY = round3(b.max.Y),
			height = round3(b.size.Y),
			groundTopY = gY,
			groundHit = gHit,
			bottomGap = round3(b.min.Y - gY),
			evaluateStateMachine = if hum then hum.EvaluateStateMachine else nil,
			hrpAnchored = if hrp and hrp:IsA("BasePart") then hrp.Anchored else nil,
			lookVector = if hrp and hrp:IsA("BasePart") then vec3Arr(hrp.CFrame.LookVector) else nil,
			scriptCount = b.scriptCount,
			_center = b.center,
		})
	end
end

local allQuestNpcs = {}
local questFolder = mapFolder and mapFolder:FindFirstChild("QuestNPCs")
if questFolder then
	for _, npc in ipairs(questFolder:GetChildren()) do
		local b = computeVisibleBounds(npc)
		local hum = npc:FindFirstChildOfClass("Humanoid")
		local hrp = npc:FindFirstChild("HumanoidRootPart")
		local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, npc, false)
		table.insert(allQuestNpcs, {
			name = npc.Name,
			className = npc.ClassName,
			pos = vec3Arr(b.center),
			minY = round3(b.min.Y),
			maxY = round3(b.max.Y),
			height = round3(b.size.Y),
			groundTopY = gY,
			groundHit = gHit,
			bottomGap = round3(b.min.Y - gY),
			evaluateStateMachine = if hum then hum.EvaluateStateMachine else nil,
			hrpAnchored = if hrp and hrp:IsA("BasePart") then hrp.Anchored else nil,
			lookVector = if hrp and hrp:IsA("BasePart") then vec3Arr(hrp.CFrame.LookVector) else nil,
			scriptCount = b.scriptCount,
			_center = b.center,
		})
	end
end

task.wait()

-- =========================================================================
-- 1. PolishingGangWarga (pre-harvest for clearance checks against RumahWarga)
-- =========================================================================
local yardRecords = {}
local yardBoundsMap = {}
local polishFolder = envFolder and envFolder:FindFirstChild("PolishingGangWarga")
if polishFolder then
	for _, yard in ipairs(polishFolder:GetChildren()) do
		local b = computeVisibleBounds(yard)
		local fenceMaxY = -math.huge
		local fenceCount = 0
		local culvertCount = 0
		local bridgeCount = 0
		local fenceParts = {}
		for _, d in ipairs(yard:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.95 then
				local nl = string.lower(d.Name)
				local pMin, pMax = partWorldBounds(d)
				if string.find(nl, "pagar") or string.find(nl, "fence") or string.find(nl, "tiang") or string.find(nl, "gerbang") then
					fenceCount += 1
					if pMax.Y > fenceMaxY then
						fenceMaxY = pMax.Y
					end
					table.insert(fenceParts, { min = pMin, max = pMax, name = d.Name })
				elseif string.find(nl, "selokan") or string.find(nl, "got") or string.find(nl, "culvert") or string.find(nl, "parit") then
					culvertCount += 1
				elseif string.find(nl, "jembatan") or string.find(nl, "titian") or string.find(nl, "bridge") then
					bridgeCount += 1
				end
			end
		end
		local rec = {
			name = yard.Name,
			partCount = b.partCount,
			visibleCount = b.visibleCount,
			min = vec3Arr(b.min),
			max = vec3Arr(b.max),
			size = vec3Arr(b.size),
			center = vec3Arr(b.center),
			fenceCount = fenceCount,
			fenceMaxY = if fenceMaxY > -math.huge then round3(fenceMaxY) else nil,
			culvertCount = culvertCount,
			bridgeCount = bridgeCount,
			scriptCount = b.scriptCount,
		}
		table.insert(yardRecords, rec)
		yardBoundsMap[yard.Name] = { bounds = b, fenceParts = fenceParts }
	end
end
report.PolishingGangWarga = yardRecords

-- =========================================================================
-- 2. RumahWarga (ALL 42 houses)
-- =========================================================================
local rumahRecords = {}
local rumahFolder = envFolder and envFolder:FindFirstChild("RumahWarga")
if rumahFolder then
	for idx, house in ipairs(rumahFolder:GetChildren()) do
		local b = computeVisibleBounds(house)
		local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, house, true)
		local pivotCf = if house:IsA("Model") then house:GetPivot() elseif house:IsA("BasePart") then house.CFrame else CFrame.new(b.center)
		local doors = {}
		local windows = {}
		local walls = {}
		local floorTopY = gY

		for _, d in ipairs(house:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.95 then
				local nl = string.lower(d.Name)
				local pMin, pMax = partWorldBounds(d)
				local pSz = pMax - pMin
				if string.find(nl, "pintu") or string.find(nl, "door") then
					table.insert(doors, {
						name = d.Name,
						height = round3(pSz.Y),
						widthXZ = round3(math.max(pSz.X, pSz.Z)),
						minY = round3(pMin.Y),
						maxY = round3(pMax.Y),
						center = vec3Arr((pMin + pMax) * 0.5),
					})
				elseif string.find(nl, "jendela") or string.find(nl, "window") or string.find(nl, "kaca") then
					table.insert(windows, {
						name = d.Name,
						height = round3(pSz.Y),
						minY = round3(pMin.Y),
						maxY = round3(pMax.Y),
					})
				elseif string.find(nl, "dinding") or string.find(nl, "wall") or string.find(nl, "badan") or string.find(nl, "body") then
					table.insert(walls, {
						name = d.Name,
						height = round3(pSz.Y),
						minY = round3(pMin.Y),
						maxY = round3(pMax.Y),
					})
				elseif string.find(nl, "lantai") or string.find(nl, "teras") or string.find(nl, "halaman") or string.find(nl, "pelataran") or string.find(nl, "floor") then
					if pMax.Y > floorTopY and pMax.Y < b.min.Y + 2.5 then
						floorTopY = round3(pMax.Y)
					end
				end
			end
		end

		-- Nearest PolishingGangWarga yard & fence clearance
		local nearestYardName = nil
		local nearestYardDist = math.huge
		local minFenceClearance = math.huge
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
					if dXZ < minFenceClearance then
						minFenceClearance = dXZ
					end
					if aabbOverlapXZ(b.min, b.max, fp.min, fp.max) and fp.max.Y > b.min.Y + 0.5 then
						table.insert(overlappingFences, yName .. "." .. fp.name)
					end
				end
			end
		end

		table.insert(rumahRecords, {
			name = house.Name,
			partCount = b.partCount,
			visibleCount = b.visibleCount,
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
			doorCount = #doors,
			doors = doors,
			windowCount = #windows,
			windows = windows,
			wallSamples = walls,
			nearestYard = nearestYardName,
			nearestYardDist = if nearestYardDist < math.huge then round3(nearestYardDist) else nil,
			minFenceClearance = if minFenceClearance < math.huge then round3(minFenceClearance) else nil,
			overlappingFences = overlappingFences,
			scriptCount = b.scriptCount,
		})
		if idx % 15 == 0 then
			task.wait()
		end
	end
end
report.RumahWarga = rumahRecords

-- =========================================================================
-- 3. RoadsAndGangs (Rambu, Halte, Tugu, Kolam, PortalGang, Benches, Pots, Road bounds)
-- =========================================================================
local roadsFolder = envFolder and envFolder:FindFirstChild("RoadsAndGangs")
local roadSegments = {}
local rambuRecords = {}
local portalRecords = {}
local alunFeatureRecords = {}
local alunPropRecords = {}

if roadsFolder then
	for _, child in ipairs(roadsFolder:GetChildren()) do
		local n = child.Name
		if string.find(n, "JalanRaya") or string.find(n, "Gang_") or string.find(n, "Trotoar") then
			if child:IsA("BasePart") then
				local pMin, pMax = partWorldBounds(child)
				table.insert(roadSegments, {
					name = n,
					min = vec3Arr(pMin),
					max = vec3Arr(pMax),
					size = vec3Arr(pMax - pMin),
					center = vec3Arr(child.Position),
					topY = round3(pMax.Y),
				})
			end
		elseif string.find(n, "RambuArahKayu") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child, false)
			local planks = {}
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 0.95 then
					local pMin, pMax = partWorldBounds(d)
					local guis = {}
					for _, sg in ipairs(d:GetChildren()) do
						if sg:IsA("SurfaceGui") then
							local texts = {}
							for _, sub in ipairs(sg:GetDescendants()) do
								if sub:IsA("TextLabel") and sub.Text ~= "" then
									table.insert(texts, sub.Text)
								end
							end
							table.insert(guis, {
								name = sg.Name,
								face = sg.Face.Name,
								faceWorldNormal = vec3Arr(faceWorldNormal(d.CFrame, sg.Face)),
								texts = texts,
							})
						end
					end
					if #guis > 0 or string.find(string.lower(d.Name), "papan") then
						table.insert(planks, {
							name = d.Name,
							center = vec3Arr(d.Position),
							size = vec3Arr(d.Size),
							min = vec3Arr(pMin),
							max = vec3Arr(pMax),
							yawDeg = partYawDeg(d.CFrame),
							tiltDeg = partTiltDeg(d),
							frontNormal = vec3Arr(d.CFrame.LookVector),
							backNormal = vec3Arr(-d.CFrame.LookVector),
							rightNormal = vec3Arr(d.CFrame.RightVector),
							leftNormal = vec3Arr(-d.CFrame.RightVector),
							surfaceGuis = guis,
						})
					end
				end
			end
			table.insert(rambuRecords, {
				name = n,
				min = vec3Arr(b.min),
				max = vec3Arr(b.max),
				size = vec3Arr(b.size),
				center = vec3Arr(b.center),
				groundTopY = gY,
				groundHit = gHit,
				bottomGap = round3(b.min.Y - gY),
				planks = planks,
			})
		elseif string.find(n, "PortalGang_") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child, false)
			local topPipeMinY = nil
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and (d.Name == "TopPipe" or string.find(string.lower(d.Name), "pipe") or string.find(string.lower(d.Name), "palang")) then
					local pMin, _ = partWorldBounds(d)
					topPipeMinY = round3(pMin.Y)
				end
			end
			table.insert(portalRecords, {
				name = n,
				min = vec3Arr(b.min),
				max = vec3Arr(b.max),
				size = vec3Arr(b.size),
				center = vec3Arr(b.center),
				groundTopY = gY,
				groundHit = gHit,
				bottomGap = round3(b.min.Y - gY),
				topPipeMinY = topPipeMinY,
				clearanceAboveGround = if topPipeMinY then round3(topPipeMinY - gY) else nil,
				surfaceTexts = collectSurfaceTexts(child),
			})
		elseif n == "HalteAngkot_AlunAlun" or n == "TuguJamKampung" or n == "KolamKoiAlunAlun" or n == "TamanBeringinTengah" or n == "TiangBenderaAlunAlun" then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child, false)
			local sunkParts = {}
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 0.95 then
					local pMin, pMax = partWorldBounds(d)
					if pMin.Y < -0.5 then
						table.insert(sunkParts, { name = d.Name, minY = round3(pMin.Y), maxY = round3(pMax.Y) })
					end
				end
			end
			table.insert(alunFeatureRecords, {
				name = n,
				partCount = b.partCount,
				min = vec3Arr(b.min),
				max = vec3Arr(b.max),
				size = vec3Arr(b.size),
				center = vec3Arr(b.center),
				groundTopY = gY,
				groundHit = gHit,
				bottomGap = round3(b.min.Y - gY),
				maxTiltDeg = b.maxTiltDeg,
				sunkParts = sunkParts,
				surfaceTexts = collectSurfaceTexts(child),
			})
		elseif string.find(n, "Bangku") or string.find(n, "Pot") or string.find(n, "TongSampah") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child, false)
			table.insert(alunPropRecords, {
				name = n,
				min = vec3Arr(b.min),
				max = vec3Arr(b.max),
				size = vec3Arr(b.size),
				center = vec3Arr(b.center),
				groundTopY = gY,
				groundHit = gHit,
				bottomGap = round3(b.min.Y - gY),
				maxTiltDeg = b.maxTiltDeg,
			})
		end
	end
end

report.RoadsAndGangs = {
	RambuArahKayu = rambuRecords,
	PortalGangs = portalRecords,
	AlunFeatures = alunFeatureRecords,
	AlunProps = alunPropRecords,
	RoadSegments = roadSegments,
}

task.wait()

-- =========================================================================
-- 4. SungaiSawahDanGapura (4 Gapuras + all letter/sign parts, 3 Bridges, Pier, Sawah, 3 Saungs)
-- =========================================================================
local riverFolder = envFolder and envFolder:FindFirstChild("SungaiSawahDanGapura")
local gapuraRecords = {}
local bridgeRecords = {}
local pierRecord = nil
local saungRecords = {}
local sawahSummary = nil

if riverFolder then
	for _, child in ipairs(riverFolder:GetChildren()) do
		local n = child.Name
		if string.find(n, "Gapura") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child, false)
			local pivotCf = if child:IsA("Model") then child:GetPivot() elseif child:IsA("BasePart") then child.CFrame else CFrame.new(b.center)
			local partsDetail = {}
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 0.95 then
					local pMin, pMax = partWorldBounds(d)
					local pSz = pMax - pMin
					local nl = string.lower(d.Name)
					local isLetterOrSign = string.find(nl, "uni") or string.find(nl, "text") or string.find(nl, "sign") or string.find(nl, "plang") or string.find(nl, "papan") or string.find(nl, "huruf") or string.find(nl, "banner") or d:FindFirstChildOfClass("SurfaceGui") ~= nil
					local tilt = partTiltDeg(d)
					-- Include ALL uni/letter/sign/arch/pillar parts or any tilted/large structural part
					if isLetterOrSign or tilt > 1.5 or pSz.Y > 3.0 or pSz.X > 6.0 or pSz.Z > 6.0 then
						local guis = {}
						for _, sg in ipairs(d:GetChildren()) do
							if sg:IsA("SurfaceGui") then
								local texts = {}
								for _, sub in ipairs(sg:GetDescendants()) do
									if sub:IsA("TextLabel") and sub.Text ~= "" then
										table.insert(texts, sub.Text)
									end
								end
								table.insert(guis, {
									face = sg.Face.Name,
									worldNormal = vec3Arr(faceWorldNormal(d.CFrame, sg.Face)),
									texts = texts,
								})
							end
						end
						table.insert(partsDetail, {
							name = d.Name,
							className = d.ClassName,
							min = vec3Arr(pMin),
							max = vec3Arr(pMax),
							worldSpan = vec3Arr(pSz),
							center = vec3Arr((pMin + pMax) * 0.5),
							yawDeg = partYawDeg(d.CFrame),
							tiltDeg = tilt,
							upVector = vec3Arr(d.CFrame.UpVector),
							lookVector = vec3Arr(d.CFrame.LookVector),
							surfaceGuis = if #guis > 0 then guis else nil,
						})
					end
				end
			end

			-- Find nearest road segments beside this Gapura
			local nearbyRoads = {}
			for _, seg in ipairs(roadSegments) do
				local sx = seg.center[1]
				local sz = seg.center[3]
				local dist = math.sqrt((sx - b.center.X) ^ 2 + (sz - b.center.Z) ^ 2)
				-- Also check if gapura center is within/near road bounding box
				local nearX = b.center.X >= seg.min[1] - 25 and b.center.X <= seg.max[1] + 25
				local nearZ = b.center.Z >= seg.min[3] - 25 and b.center.Z <= seg.max[3] + 25
				if (nearX and nearZ) or dist < 55 then
					table.insert(nearbyRoads, {
						name = seg.name,
						min = seg.min,
						max = seg.max,
						size = seg.size,
						topY = seg.topY,
					})
				end
			end

			table.insert(gapuraRecords, {
				name = n,
				partCount = b.partCount,
				visibleCount = b.visibleCount,
				min = vec3Arr(b.min),
				max = vec3Arr(b.max),
				worldSpan = vec3Arr(b.size),
				center = vec3Arr(b.center),
				groundTopY = gY,
				groundHit = gHit,
				bottomGap = round3(b.min.Y - gY),
				pivotYawDeg = partYawDeg(pivotCf),
				maxTiltDeg = b.maxTiltDeg,
				parts = partsDetail,
				nearbyRoads = nearbyRoads,
				scriptCount = b.scriptCount,
			})
		elseif string.find(n, "Jembatan") then
			local b = computeVisibleBounds(child)
			local rampInfo = {}
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and (string.find(d.Name, "BridgeWalkRamp") or string.find(d.Name, "DekJembatan") or string.find(d.Name, "Abutment")) then
					local pMin, pMax = partWorldBounds(d)
					table.insert(rampInfo, {
						name = d.Name,
						min = vec3Arr(pMin),
						max = vec3Arr(pMax),
						canCollide = d.CanCollide,
						transparency = round3(d.Transparency),
					})
				end
			end
			table.insert(bridgeRecords, {
				name = n,
				partCount = b.partCount,
				min = vec3Arr(b.min),
				max = vec3Arr(b.max),
				size = vec3Arr(b.size),
				center = vec3Arr(b.center),
				maxTiltDeg = b.maxTiltDeg,
				ramps = rampInfo,
				scriptCount = b.scriptCount,
			})
		elseif n == "DermagaPemancingKayu" then
			local b = computeVisibleBounds(child)
			pierRecord = {
				name = n,
				partCount = b.partCount,
				min = vec3Arr(b.min),
				max = vec3Arr(b.max),
				size = vec3Arr(b.size),
				center = vec3Arr(b.center),
				scriptCount = b.scriptCount,
			}
		elseif n == "SawahTeraseringKampung" then
			local b = computeVisibleBounds(child)
			sawahSummary = {
				name = n,
				partCount = b.partCount,
				min = vec3Arr(b.min),
				max = vec3Arr(b.max),
				size = vec3Arr(b.size),
				center = vec3Arr(b.center),
			}
			for _, sub in ipairs(child:GetChildren()) do
				if string.find(sub.Name, "SaungPetani") then
					local sb = computeVisibleBounds(sub)
					local gY, gHit = sampleGroundTopY(sb.center.X, sb.center.Z, sb.min.Y + 1.5, sub, false)
					table.insert(saungRecords, {
						name = sub.Name,
						partCount = sb.partCount,
						min = vec3Arr(sb.min),
						max = vec3Arr(sb.max),
						size = vec3Arr(sb.size),
						center = vec3Arr(sb.center),
						groundTopY = gY,
						groundHit = gHit,
						bottomGap = round3(sb.min.Y - gY),
						maxTiltDeg = sb.maxTiltDeg,
					})
				end
			end
		end
	end
end

report.SungaiSawahDanGapura = {
	Gapuras = gapuraRecords,
	Bridges = bridgeRecords,
	Pier = pierRecord,
	Sawah = sawahSummary,
	Saungs = saungRecords,
}

task.wait()

-- =========================================================================
-- 5. LandmarksKampung (ALL landmarks + detailed WarungTendaPenyetan children)
-- =========================================================================
local landmarkRecords = {}
local landmarksFolder = envFolder and envFolder:FindFirstChild("LandmarksKampung")
if landmarksFolder then
	for idx, lm in ipairs(landmarksFolder:GetChildren()) do
		local b = computeVisibleBounds(lm)
		local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, lm, false)
		local pivotCf = if lm:IsA("Model") then lm:GetPivot() elseif lm:IsA("BasePart") then lm.CFrame else CFrame.new(b.center)

		local seatCount = 0
		local lightList = {}
		local interiorParts = 0
		local sunkParts = {}
		local tiltedParts = {}
		local allChildrenDetail = nil
		local isPenyetan = (lm.Name == "WarungTendaPenyetan")
		if isPenyetan then
			allChildrenDetail = {}
		end

		for _, d in ipairs(lm:GetDescendants()) do
			if d:IsA("Seat") then
				seatCount += 1
			elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
				table.insert(lightList, {
					className = d.ClassName,
					parent = d.Parent and d.Parent.Name or "nil",
					brightness = round3(d.Brightness),
					range = round3(d.Range),
					enabled = d.Enabled,
				})
			elseif d:IsA("BasePart") then
				local nl = string.lower(d.Name)
				if string.find(nl, "bangku") or string.find(nl, "kursi") or string.find(nl, "chair") or string.find(nl, "stool") or string.find(nl, "sofa") then
					seatCount += 1
				end
				if d.Transparency < 0.95 then
					local pMin, pMax = partWorldBounds(d)
					local pSz = pMax - pMin
					local pCenter = (pMin + pMax) * 0.5
					local tilt = partTiltDeg(d)
					if pMin.Y < -0.5 then
						table.insert(sunkParts, {
							name = d.Name,
							minY = round3(pMin.Y),
							maxY = round3(pMax.Y),
							size = vec3Arr(pSz),
							center = vec3Arr(pCenter),
						})
					end
					if tilt > 2.5 and not string.find(nl, "atap") and not string.find(nl, "kanopi") and not string.find(nl, "roof") and not string.find(nl, "ramp") and not string.find(nl, "tangga") and not string.find(nl, "tend") then
						if #tiltedParts < 12 then
							table.insert(tiltedParts, { name = d.Name, tiltDeg = tilt, center = vec3Arr(pCenter) })
						end
					end
					-- Rough interior heuristic: smaller parts well inside XZ bounds and below 75% height
					local inX = pCenter.X > b.min.X + 1.5 and pCenter.X < b.max.X - 1.5
					local inZ = pCenter.Z > b.min.Z + 1.5 and pCenter.Z < b.max.Z - 1.5
					local isPropSize = pSz.X < b.size.X * 0.65 and pSz.Z < b.size.Z * 0.65 and pCenter.Y < b.min.Y + b.size.Y * 0.72
					if inX and inZ and isPropSize then
						interiorParts += 1
					end
				end

				if isPenyetan and allChildrenDetail then
					local pMin, pMax = partWorldBounds(d)
					local guis = {}
					for _, sg in ipairs(d:GetChildren()) do
						if sg:IsA("SurfaceGui") then
							local texts = {}
							for _, sub in ipairs(sg:GetDescendants()) do
								if sub:IsA("TextLabel") and sub.Text ~= "" then
									table.insert(texts, sub.Text)
								end
							end
							table.insert(guis, {
								face = sg.Face.Name,
								worldNormal = vec3Arr(faceWorldNormal(d.CFrame, sg.Face)),
								texts = texts,
							})
						end
					end
					table.insert(allChildrenDetail, {
						name = d.Name,
						parent = d.Parent and d.Parent.Name or "nil",
						className = d.ClassName,
						size = vec3Arr(d.Size),
						worldSpan = vec3Arr(pMax - pMin),
						min = vec3Arr(pMin),
						max = vec3Arr(pMax),
						center = vec3Arr(d.Position),
						yawDeg = partYawDeg(d.CFrame),
						tiltDeg = partTiltDeg(d),
						transparency = round3(d.Transparency),
						canCollide = d.CanCollide,
						material = d.Material.Name,
						colorRGB = { math.floor(d.Color.R * 255 + 0.5), math.floor(d.Color.G * 255 + 0.5), math.floor(d.Color.B * 255 + 0.5) },
						surfaceGuis = if #guis > 0 then guis else nil,
					})
				end
			end
		end

		-- Count posed NPCs inside or right beside landmark (expanded 3 studs)
		local npcsInside = {}
		local expMin = b.min - Vector3.new(3, 1, 3)
		local expMax = b.max + Vector3.new(3, 2, 3)
		for _, npc in ipairs(allAmbientNpcs) do
			local c = npc._center
			if c.X >= expMin.X and c.X <= expMax.X and c.Z >= expMin.Z and c.Z <= expMax.Z then
				table.insert(npcsInside, npc.name)
			end
		end
		for _, npc in ipairs(allQuestNpcs) do
			local c = npc._center
			if c.X >= expMin.X and c.X <= expMax.X and c.Z >= expMin.Z and c.Z <= expMax.Z then
				table.insert(npcsInside, "Quest:" .. npc.name)
			end
		end

		-- Also list immediate Model children for composite complexes (e.g. Pasar, KompleksBalaiDesa, SDNegeri)
		local subModels = {}
		for _, sub in ipairs(lm:GetChildren()) do
			if sub:IsA("Model") then
				local sb = computeVisibleBounds(sub)
				table.insert(subModels, {
					name = sub.Name,
					partCount = sb.partCount,
					min = vec3Arr(sb.min),
					max = vec3Arr(sb.max),
					size = vec3Arr(sb.size),
					center = vec3Arr(sb.center),
				})
			end
		end

		table.insert(landmarkRecords, {
			name = lm.Name,
			className = lm.ClassName,
			partCount = b.partCount,
			visibleCount = b.visibleCount,
			min = vec3Arr(b.min),
			max = vec3Arr(b.max),
			size = vec3Arr(b.size),
			center = vec3Arr(b.center),
			groundTopY = gY,
			groundHit = gHit,
			bottomGap = round3(b.min.Y - gY),
			yawDeg = partYawDeg(pivotCf),
			lookVector = vec3Arr(pivotCf.LookVector),
			maxTiltDeg = b.maxTiltDeg,
			interiorPartCount = interiorParts,
			seatCount = seatCount,
			lightCount = #lightList,
			lights = lightList,
			posedNpcCount = #npcsInside,
			posedNpcs = npcsInside,
			sunkParts = sunkParts,
			tiltedParts = tiltedParts,
			subModels = if #subModels > 0 then subModels else nil,
			surfaceTexts = collectSurfaceTexts(lm),
			childrenDetail = allChildrenDetail,
			scriptCount = b.scriptCount,
		})
		if idx % 10 == 0 then
			task.wait()
		end
	end
end
report.LandmarksKampung = landmarkRecords

-- =========================================================================
-- 6. PropertiHidup (ALL props: true minY vs groundTopY beneath each prop)
-- =========================================================================
local propRecords = {}
local propFolder = envFolder and envFolder:FindFirstChild("PropertiHidup")
if propFolder then
	for idx, prop in ipairs(propFolder:GetChildren()) do
		local b = computeVisibleBounds(prop)
		local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, prop, false)
		local gap = round3(b.min.Y - gY)
		local pivotCf = if prop:IsA("Model") then prop:GetPivot() elseif prop:IsA("BasePart") then prop.CFrame else CFrame.new(b.center)
		table.insert(propRecords, {
			name = prop.Name,
			className = prop.ClassName,
			partCount = b.partCount,
			min = vec3Arr(b.min),
			max = vec3Arr(b.max),
			size = vec3Arr(b.size),
			center = vec3Arr(b.center),
			groundTopY = gY,
			groundHit = gHit,
			bottomGap = gap,
			status = if gap > 0.12 then "FLOATING" elseif gap < -0.25 then "SUNK" else "GROUNDED",
			yawDeg = partYawDeg(pivotCf),
			maxTiltDeg = b.maxTiltDeg,
			canCollideCount = b.canCollideCount,
			canQueryCount = b.canQueryCount,
			scriptCount = b.scriptCount,
		})
		if idx % 20 == 0 then
			task.wait()
		end
	end
end
report.PropertiHidup = propRecords

-- =========================================================================
-- 7. TiangDanKabel (40 poles, cables, flyers)
-- =========================================================================
local tiangFolder = envFolder and envFolder:FindFirstChild("TiangDanKabel")
local poleRecords = {}
local cableCount = 0
local cableMinY = math.huge
local flyerRecords = {}
if tiangFolder then
	for _, child in ipairs(tiangFolder:GetChildren()) do
		local n = child.Name
		if string.find(n, "TiangListrik") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child, false)
			table.insert(poleRecords, {
				name = n,
				minY = round3(b.min.Y),
				maxY = round3(b.max.Y),
				center = vec3Arr(b.center),
				groundTopY = gY,
				groundHit = gHit,
				bottomGap = round3(b.min.Y - gY),
				maxTiltDeg = b.maxTiltDeg,
			})
		elseif string.find(n, "Kabel") then
			cableCount += 1
			if child:IsA("BasePart") then
				local pMin, _ = partWorldBounds(child)
				if pMin.Y < cableMinY then
					cableMinY = pMin.Y
				end
			end
		elseif string.find(n, "Brosur") then
			if child:IsA("BasePart") then
				local pMin, pMax = partWorldBounds(child)
				table.insert(flyerRecords, {
					name = n,
					center = vec3Arr(child.Position),
					minY = round3(pMin.Y),
					maxY = round3(pMax.Y),
					tiltDeg = partTiltDeg(child),
				})
			end
		end
	end
end
report.TiangDanKabel = {
	poleCount = #poleRecords,
	poles = poleRecords,
	cableCount = cableCount,
	cableMinY = if cableMinY < math.huge then round3(cableMinY) else nil,
	flyerCount = #flyerRecords,
	flyers = flyerRecords,
}

-- =========================================================================
-- 8. ExchangePoints, QuestNPCs, WargaAmbient
-- =========================================================================
local exchangeRecords = {}
local exFolder = mapFolder and mapFolder:FindFirstChild("ExchangePoints")
if exFolder then
	for _, ex in ipairs(exFolder:GetChildren()) do
		local b = computeVisibleBounds(ex)
		local pos = if ex:IsA("BasePart") then ex.Position else b.center
		local gY, gHit = sampleGroundTopY(pos.X, pos.Z, pos.Y + 1.5, ex, false)
		local prompt = ex:FindFirstChildWhichIsA("ProximityPrompt", true)
		table.insert(exchangeRecords, {
			name = ex.Name,
			className = ex.ClassName,
			pos = vec3Arr(pos),
			groundTopY = gY,
			groundHit = gHit,
			heightAboveGround = round3(pos.Y - gY),
			hasPrompt = prompt ~= nil,
			promptAction = if prompt then prompt.ActionText else nil,
			promptObject = if prompt then prompt.ObjectText else nil,
		})
	end
end
report.ExchangePoints = exchangeRecords

-- Strip internal _center before encoding
for _, npc in ipairs(allQuestNpcs) do
	npc._center = nil
end
for _, npc in ipairs(allAmbientNpcs) do
	npc._center = nil
end
report.QuestNPCs = allQuestNpcs
report.WargaAmbient = allAmbientNpcs

task.wait()

-- =========================================================================
-- 9. Plots (Plot_1..Plot_6)
-- =========================================================================
local plotRecords = {}
if plotsFolder then
	for i = 1, 6 do
		local plot = plotsFolder:FindFirstChild("Plot_" .. i)
		if plot then
			local ground = plot:FindFirstChild("PlotGround")
			local groundInfo = nil
			local plotCenter = Vector3.zero
			local plotTopY = 0.22
			local plotLook = Vector3.new(0, 0, -1)
			local plotYaw = 0
			if ground and ground:IsA("BasePart") then
				local pMin, pMax = partWorldBounds(ground)
				plotCenter = ground.Position
				plotTopY = round3(pMax.Y)
				plotLook = ground.CFrame.LookVector
				plotYaw = partYawDeg(ground.CFrame)
				groundInfo = {
					center = vec3Arr(ground.Position),
					size = vec3Arr(ground.Size),
					min = vec3Arr(pMin),
					max = vec3Arr(pMax),
					topY = plotTopY,
					yawDeg = plotYaw,
					lookVector = vec3Arr(plotLook),
				}
			end

			-- Sample gang road height just outside the front edge of PlotGround (+30..+36 studs along front look)
			local frontProbePos = plotCenter + plotLook * (if ground and ground:IsA("BasePart") then (ground.Size.Z * 0.5 + 4.0) else 32)
			local frontRoadY, frontRoadHit = sampleGroundTopY(frontProbePos.X, frontProbePos.Z, 4.0, plot, false)
			local backProbePos = plotCenter - plotLook * (if ground and ground:IsA("BasePart") then (ground.Size.Z * 0.5 + 4.0) else 32)
			local backRoadY, backRoadHit = sampleGroundTopY(backProbePos.X, backProbePos.Z, 4.0, plot, false)

			-- Nearest PortalGang
			local nearestPortal = nil
			local nearestPortalDist = math.huge
			for _, pr in ipairs(portalRecords) do
				local d = math.sqrt((pr.center[1] - plotCenter.X) ^ 2 + (pr.center[3] - plotCenter.Z) ^ 2)
				if d < nearestPortalDist then
					nearestPortalDist = d
					nearestPortal = pr.name
				end
			end

			-- Signs, counters, seats, expansion boards, parked vehicles/props
			local counters = {}
			local countersFolder = plot:FindFirstChild("Counters")
			if countersFolder then
				for _, c in ipairs(countersFolder:GetChildren()) do
					local cb = computeVisibleBounds(c)
					local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
					local cf = if c:IsA("Model") then c:GetPivot() elseif c:IsA("BasePart") then c.CFrame else CFrame.new(cb.center)
					table.insert(counters, {
						name = c.Name,
						center = vec3Arr(cb.center),
						minY = round3(cb.min.Y),
						maxY = round3(cb.max.Y),
						yawDeg = partYawDeg(cf),
						lookVector = vec3Arr(cf.LookVector),
						hasPrompt = prompt ~= nil,
						promptEnabled = if prompt then prompt.Enabled else nil,
					})
				end
			end

			local statusSignInfo = nil
			local statusSign = plot:FindFirstChild("StatusSign", true)
			if statusSign then
				local sb = computeVisibleBounds(statusSign)
				statusSignInfo = {
					fullName = statusSign:GetFullName(),
					center = vec3Arr(sb.center),
					min = vec3Arr(sb.min),
					max = vec3Arr(sb.max),
					size = vec3Arr(sb.size),
					surfaceTexts = collectSurfaceTexts(statusSign),
				}
			end

			local signAnchorInfo = nil
			local signAnchor = plot:FindFirstChild("SignAnchor", true)
			if signAnchor and signAnchor:IsA("BasePart") then
				signAnchorInfo = {
					fullName = signAnchor:GetFullName(),
					center = vec3Arr(signAnchor.Position),
					size = vec3Arr(signAnchor.Size),
					yawDeg = partYawDeg(signAnchor.CFrame),
					lookVector = vec3Arr(signAnchor.CFrame.LookVector),
				}
			end

			local seatsCount = 0
			local seatNodesCount = 0
			local queueWaypoints = {}
			local expansionBoards = {}
			local parkedProps = {}
			local allPlotSigns = {}

			for _, d in ipairs(plot:GetDescendants()) do
				local nl = string.lower(d.Name)
				if d:IsA("Seat") then
					seatsCount += 1
				elseif d:IsA("BasePart") and string.find(d.Name, "SeatNode") then
					seatNodesCount += 1
				elseif d:IsA("BasePart") and (string.find(nl, "waypoint") or string.find(nl, "queue") or string.find(nl, "spawnpoint") or string.find(nl, "customerspawn")) then
					table.insert(queueWaypoints, {
						name = d.Name,
						parent = d.Parent and d.Parent.Name or "nil",
						pos = vec3Arr(d.Position),
						heightAbovePlot = round3(d.Position.Y - plotTopY),
					})
				elseif (d:IsA("Model") or d:IsA("BasePart")) and (string.find(nl, "motor") or string.find(nl, "skuter") or string.find(nl, "scooter") or string.find(nl, "sepeda")) then
					if d.Parent and not string.find(string.lower(d.Parent.Name), "motor") and not string.find(string.lower(d.Parent.Name), "scooter") then
						local pb = computeVisibleBounds(d)
						local pgY, pgHit = sampleGroundTopY(pb.center.X, pb.center.Z, pb.min.Y + 1.5, d, false)
						table.insert(parkedProps, {
							name = d.Name,
							parent = d.Parent.Name,
							minY = round3(pb.min.Y),
							groundTopY = pgY,
							groundHit = pgHit,
							bottomGap = round3(pb.min.Y - pgY),
							center = vec3Arr(pb.center),
						})
					end
				elseif d:IsA("Model") and (string.find(d.Name, "LahanEkspansi") or string.find(d.Name, "ExpansionWing")) then
					local eb = computeVisibleBounds(d)
					table.insert(expansionBoards, {
						name = d.Name,
						partCount = eb.partCount,
						visibleCount = eb.visibleCount,
						center = vec3Arr(eb.center),
						surfaceTexts = collectSurfaceTexts(d),
					})
				elseif d:IsA("SurfaceGui") and d.Parent and d.Parent:IsA("BasePart") and d.Parent.Transparency < 0.95 then
					local texts = {}
					for _, sub in ipairs(d:GetDescendants()) do
						if sub:IsA("TextLabel") and sub.Text ~= "" then
							table.insert(texts, sub.Text)
						end
					end
					if #texts > 0 then
						table.insert(allPlotSigns, {
							part = d.Parent.Name,
							parent = d.Parent.Parent and d.Parent.Parent.Name or "nil",
							face = d.Face.Name,
							enabled = d.Enabled,
							worldNormal = vec3Arr(faceWorldNormal(d.Parent.CFrame, d.Face)),
							pos = vec3Arr(d.Parent.Position),
							texts = texts,
						})
					end
				end
			end

			table.insert(plotRecords, {
				name = plot.Name,
				gangName = plot:GetAttribute("GangName"),
				ownerUserId = plot:GetAttribute("OwnerUserId"),
				streamingMode = if plot:IsA("Model") then plot.ModelStreamingMode.Name else nil,
				plotGround = groundInfo,
				frontProbePos = vec3Arr(frontProbePos),
				frontRoadTopY = frontRoadY,
				frontRoadHit = frontRoadHit,
				frontCurbHeight = round3(plotTopY - frontRoadY),
				backProbePos = vec3Arr(backProbePos),
				backRoadTopY = backRoadY,
				backRoadHit = backRoadHit,
				backCurbHeight = round3(plotTopY - backRoadY),
				nearestPortal = nearestPortal,
				nearestPortalDist = if nearestPortalDist < math.huge then round3(nearestPortalDist) else nil,
				statusSign = statusSignInfo,
				signAnchor = signAnchorInfo,
				counters = counters,
				seatsCount = seatsCount,
				seatNodesCount = seatNodesCount,
				queueWaypoints = queueWaypoints,
				expansionBoards = expansionBoards,
				parkedProps = parkedProps,
				visibleSigns = allPlotSigns,
			})
		end
	end
end
report.Plots = plotRecords

return HttpService:JSONEncode(report)
