--!strict
-- tools/prepublish_audit/00_harvest_p3_landmarks.luau
-- Chunk 3/4 (<55 KB JSON): LandmarksKampung (all 25+ including ALL WarungTendaPenyetan children) + ExchangePoints (4)

local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")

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

local function faceWorldNormal(cf: CFrame, face: Enum.NormalId): Vector3
	if face == Enum.NormalId.Front then return cf.LookVector
	elseif face == Enum.NormalId.Back then return -cf.LookVector
	elseif face == Enum.NormalId.Right then return cf.RightVector
	elseif face == Enum.NormalId.Left then return -cf.RightVector
	elseif face == Enum.NormalId.Top then return cf.UpVector
	else return -cf.UpVector end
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

local mapFolder = Workspace.Map
local envFolder = mapFolder.Environment

local function sampleGroundTopY(x: number, z: number, startY: number, excludeInst: Instance?): (number, string)
	local excludes: { Instance } = {}
	if excludeInst then table.insert(excludes, excludeInst) end
	for _, nm in ipairs({ "PepohonanKampung", "TiangDanKabel", "WargaAmbient", "PropertiHidup", "HorizonPerbukitan", "PerimeterBarriers" }) do
		local f = envFolder:FindFirstChild(nm)
		if f and f ~= excludeInst then table.insert(excludes, f) end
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

local function collectSurfaceTexts(root: Instance): { any }
	local out = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("SurfaceGui") then
			local texts = {}
			for _, sub in ipairs(d:GetDescendants()) do
				if sub:IsA("TextLabel") and sub.Text ~= "" then table.insert(texts, sub.Text) end
			end
			if #texts > 0 then
				local p = d.Parent
				local normal = if p and p:IsA("BasePart") then faceWorldNormal(p.CFrame, d.Face) else Vector3.zero
				table.insert(out, { part = p and p.Name or "nil", face = d.Face.Name, worldNormal = vec3Arr(normal), texts = texts })
			end
		end
	end
	return out
end

-- NPC positions for inside check
local npcPositions: { { name: string, center: Vector3 } } = {}
local wargaFolder = envFolder:FindFirstChild("WargaAmbient")
if wargaFolder then
	for _, npc in ipairs(wargaFolder:GetChildren()) do
		local b = computeVisibleBounds(npc)
		table.insert(npcPositions, { name = npc.Name, center = b.center })
	end
end
local questFolder = mapFolder:FindFirstChild("QuestNPCs")
if questFolder then
	for _, npc in ipairs(questFolder:GetChildren()) do
		local b = computeVisibleBounds(npc)
		table.insert(npcPositions, { name = "Quest:" .. npc.Name, center = b.center })
	end
end

local landmarkRecords = {}
local landmarksFolder = envFolder:FindFirstChild("LandmarksKampung")
if landmarksFolder then
	for idx, lm in ipairs(landmarksFolder:GetChildren()) do
		local b = computeVisibleBounds(lm)
		local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, lm)
		local pivotCf = if lm:IsA("Model") then lm:GetPivot() elseif lm:IsA("BasePart") then lm.CFrame else CFrame.new(b.center)
		local seatCount, interiorParts = 0, 0
		local lightList, sunkParts, tiltedParts = {}, {}, {}
		local isPenyetan = (lm.Name == "WarungTendaPenyetan")
		local allChildrenDetail = if isPenyetan then {} else nil

		for _, d in ipairs(lm:GetDescendants()) do
			if d:IsA("Seat") then
				seatCount += 1
			elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
				table.insert(lightList, { class = d.ClassName, parent = d.Parent and d.Parent.Name or "nil", brightness = round3(d.Brightness), range = round3(d.Range) })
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
						table.insert(sunkParts, { name = d.Name, minY = round3(pMin.Y), maxY = round3(pMax.Y), center = vec3Arr(pCenter) })
					end
					if tilt > 2.5 and not string.find(nl, "atap") and not string.find(nl, "kanopi") and not string.find(nl, "roof") and not string.find(nl, "ramp") and not string.find(nl, "tangga") and not string.find(nl, "tend") then
						if #tiltedParts < 8 then table.insert(tiltedParts, { name = d.Name, tiltDeg = tilt }) end
					end
					local inX = pCenter.X > b.min.X + 1.5 and pCenter.X < b.max.X - 1.5
					local inZ = pCenter.Z > b.min.Z + 1.5 and pCenter.Z < b.max.Z - 1.5
					local isPropSize = pSz.X < b.size.X * 0.65 and pSz.Z < b.size.Z * 0.65 and pCenter.Y < b.min.Y + b.size.Y * 0.72
					if inX and inZ and isPropSize then interiorParts += 1 end
				end

				if isPenyetan and allChildrenDetail then
					local pMin, pMax = partWorldBounds(d)
					local guis = {}
					for _, sg in ipairs(d:GetChildren()) do
						if sg:IsA("SurfaceGui") then
							local texts = {}
							for _, sub in ipairs(sg:GetDescendants()) do
								if sub:IsA("TextLabel") and sub.Text ~= "" then table.insert(texts, sub.Text) end
							end
							table.insert(guis, { face = sg.Face.Name, worldNormal = vec3Arr(faceWorldNormal(d.CFrame, sg.Face)), texts = texts })
						end
					end
					table.insert(allChildrenDetail, {
						name = d.Name, parent = d.Parent and d.Parent.Name or "nil", class = d.ClassName,
						size = vec3Arr(d.Size), worldSpan = vec3Arr(pMax - pMin), min = vec3Arr(pMin), max = vec3Arr(pMax),
						center = vec3Arr(d.Position), yawDeg = partYawDeg(d.CFrame), tiltDeg = partTiltDeg(d),
						transparency = round3(d.Transparency), canCollide = d.CanCollide, material = d.Material.Name,
						colorRGB = { math.floor(d.Color.R * 255 + 0.5), math.floor(d.Color.G * 255 + 0.5), math.floor(d.Color.B * 255 + 0.5) },
						surfaceGuis = if #guis > 0 then guis else nil,
					})
				end
			end
		end

		local npcsInside = {}
		local expMin = b.min - Vector3.new(3, 1, 3)
		local expMax = b.max + Vector3.new(3, 2, 3)
		for _, npc in ipairs(npcPositions) do
			local c = npc.center
			if c.X >= expMin.X and c.X <= expMax.X and c.Z >= expMin.Z and c.Z <= expMax.Z then
				table.insert(npcsInside, npc.name)
			end
		end

		local subModels = {}
		for _, sub in ipairs(lm:GetChildren()) do
			if sub:IsA("Model") then
				local sb = computeVisibleBounds(sub)
				table.insert(subModels, { name = sub.Name, partCount = sb.partCount, min = vec3Arr(sb.min), max = vec3Arr(sb.max), size = vec3Arr(sb.size), center = vec3Arr(sb.center) })
			end
		end

		table.insert(landmarkRecords, {
			name = lm.Name, className = lm.ClassName, partCount = b.partCount,
			min = vec3Arr(b.min), max = vec3Arr(b.max), size = vec3Arr(b.size), center = vec3Arr(b.center),
			groundTopY = gY, groundHit = gHit, bottomGap = round3(b.min.Y - gY),
			yawDeg = partYawDeg(pivotCf), maxTiltDeg = b.maxTiltDeg,
			interiorPartCount = interiorParts, seatCount = seatCount, lightCount = #lightList, lights = lightList,
			posedNpcCount = #npcsInside, posedNpcs = npcsInside,
			sunkParts = sunkParts, tiltedParts = tiltedParts,
			subModels = if #subModels > 0 then subModels else nil,
			surfaceTexts = collectSurfaceTexts(lm),
			childrenDetail = allChildrenDetail,
			scriptCount = b.scriptCount,
		})
		if idx % 10 == 0 then task.wait() end
	end
end

local exchangeRecords = {}
local exFolder = mapFolder:FindFirstChild("ExchangePoints")
if exFolder then
	for _, ex in ipairs(exFolder:GetChildren()) do
		local b = computeVisibleBounds(ex)
		local pos = if ex:IsA("BasePart") then ex.Position else b.center
		local gY, gHit = sampleGroundTopY(pos.X, pos.Z, pos.Y + 1.5, ex)
		local prompt = ex:FindFirstChildWhichIsA("ProximityPrompt", true)
		table.insert(exchangeRecords, {
			name = ex.Name, pos = vec3Arr(pos), groundTopY = gY, groundHit = gHit,
			heightAboveGround = round3(pos.Y - gY), hasPrompt = prompt ~= nil,
			promptAction = if prompt then prompt.ActionText else nil,
		})
	end
end

return HttpService:JSONEncode({
	chunk = "p3_landmarks",
	LandmarksKampung = landmarkRecords,
	ExchangePoints = exchangeRecords,
})
