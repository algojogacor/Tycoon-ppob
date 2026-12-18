--!strict
-- tools/prepublish_audit/00_harvest_p2_ornaments.luau
-- Chunk 2/4 (<65 KB JSON): SungaiSawahDanGapura + RoadsAndGangs + TiangDanKabel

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

local envFolder = Workspace.Map.Environment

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
			local p = d.Parent
			local normal = if p and p:IsA("BasePart") then faceWorldNormal(p.CFrame, d.Face) else Vector3.zero
			table.insert(out, {
				part = p and p.Name or "nil",
				face = d.Face.Name,
				enabled = d.Enabled,
				worldNormal = vec3Arr(normal),
				texts = texts,
			})
		end
	end
	return out
end

-- 1. RoadsAndGangs
local roadsFolder = envFolder:FindFirstChild("RoadsAndGangs")
local roadSegments, rambuRecords, portalRecords, alunFeatureRecords, alunPropRecords = {}, {}, {}, {}, {}
if roadsFolder then
	for _, child in ipairs(roadsFolder:GetChildren()) do
		local n = child.Name
		if (string.find(n, "JalanRaya") or string.find(n, "Gang_")) and child:IsA("BasePart") then
			local pMin, pMax = partWorldBounds(child)
			table.insert(roadSegments, { name = n, min = vec3Arr(pMin), max = vec3Arr(pMax), topY = round3(pMax.Y) })
		elseif string.find(n, "RambuArahKayu") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child)
			local planks = {}
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 0.95 then
					local guis = {}
					for _, sg in ipairs(d:GetChildren()) do
						if sg:IsA("SurfaceGui") then
							local texts = {}
							for _, sub in ipairs(sg:GetDescendants()) do
								if sub:IsA("TextLabel") and sub.Text ~= "" then table.insert(texts, sub.Text) end
							end
							table.insert(guis, {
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
				name = n, min = vec3Arr(b.min), max = vec3Arr(b.max), center = vec3Arr(b.center),
				groundTopY = gY, groundHit = gHit, bottomGap = round3(b.min.Y - gY), planks = planks,
			})
		elseif string.find(n, "PortalGang_") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child)
			local topPipeMinY = nil
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and (d.Name == "TopPipe" or string.find(string.lower(d.Name), "pipe")) then
					local pMin, _ = partWorldBounds(d)
					topPipeMinY = round3(pMin.Y)
				end
			end
			table.insert(portalRecords, {
				name = n, min = vec3Arr(b.min), max = vec3Arr(b.max), size = vec3Arr(b.size), center = vec3Arr(b.center),
				groundTopY = gY, groundHit = gHit, bottomGap = round3(b.min.Y - gY),
				topPipeMinY = topPipeMinY, clearance = if topPipeMinY then round3(topPipeMinY - gY) else nil,
				surfaceTexts = collectSurfaceTexts(child),
			})
		elseif n == "HalteAngkot_AlunAlun" or n == "TuguJamKampung" or n == "KolamKoiAlunAlun" or n == "TamanBeringinTengah" or n == "TiangBenderaAlunAlun" then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child)
			local sunkParts = {}
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 0.95 then
					local pMin, pMax = partWorldBounds(d)
					if pMin.Y < -0.5 then table.insert(sunkParts, { name = d.Name, minY = round3(pMin.Y), maxY = round3(pMax.Y) }) end
				end
			end
			table.insert(alunFeatureRecords, {
				name = n, partCount = b.partCount, min = vec3Arr(b.min), max = vec3Arr(b.max), size = vec3Arr(b.size), center = vec3Arr(b.center),
				groundTopY = gY, groundHit = gHit, bottomGap = round3(b.min.Y - gY), maxTiltDeg = b.maxTiltDeg,
				sunkParts = sunkParts, surfaceTexts = collectSurfaceTexts(child),
			})
		elseif string.find(n, "Bangku") or string.find(n, "Pot") or string.find(n, "TongSampah") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child)
			table.insert(alunPropRecords, {
				name = n, min = vec3Arr(b.min), max = vec3Arr(b.max), center = vec3Arr(b.center),
				groundTopY = gY, groundHit = gHit, bottomGap = round3(b.min.Y - gY),
			})
		end
	end
end

-- 2. SungaiSawahDanGapura
local riverFolder = envFolder:FindFirstChild("SungaiSawahDanGapura")
local gapuraRecords, bridgeRecords, saungRecords = {}, {}, {}
local pierRecord, sawahSummary = nil, nil
if riverFolder then
	for _, child in ipairs(riverFolder:GetChildren()) do
		local n = child.Name
		if string.find(n, "Gapura") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child)
			local pivotCf = if child:IsA("Model") then child:GetPivot() elseif child:IsA("BasePart") then child.CFrame else CFrame.new(b.center)
			local partsDetail = {}
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 0.95 then
					local pMin, pMax = partWorldBounds(d)
					local pSz = pMax - pMin
					local nl = string.lower(d.Name)
					local isLetterOrSign = string.find(nl, "uni") or string.find(nl, "text") or string.find(nl, "sign") or string.find(nl, "plang") or string.find(nl, "papan") or string.find(nl, "huruf") or string.find(nl, "banner") or d:FindFirstChildOfClass("SurfaceGui") ~= nil
					local tilt = partTiltDeg(d)
					if isLetterOrSign or tilt > 1.5 or pSz.Y > 4.0 or pSz.X > 8.0 or pSz.Z > 8.0 then
						table.insert(partsDetail, {
							name = d.Name,
							worldSpan = vec3Arr(pSz),
							center = vec3Arr((pMin + pMax) * 0.5),
							minY = round3(pMin.Y),
							maxY = round3(pMax.Y),
							yawDeg = partYawDeg(d.CFrame),
							tiltDeg = tilt,
							up = vec3Arr(d.CFrame.UpVector),
							look = vec3Arr(d.CFrame.LookVector),
						})
					end
				end
			end
			local nearbyRoads = {}
			for _, seg in ipairs(roadSegments) do
				local nearX = b.center.X >= seg.min[1] - 25 and b.center.X <= seg.max[1] + 25
				local nearZ = b.center.Z >= seg.min[3] - 25 and b.center.Z <= seg.max[3] + 25
				if nearX and nearZ then table.insert(nearbyRoads, seg) end
			end
			table.insert(gapuraRecords, {
				name = n, partCount = b.partCount, min = vec3Arr(b.min), max = vec3Arr(b.max), worldSpan = vec3Arr(b.size),
				center = vec3Arr(b.center), groundTopY = gY, groundHit = gHit, bottomGap = round3(b.min.Y - gY),
				pivotYawDeg = partYawDeg(pivotCf), maxTiltDeg = b.maxTiltDeg,
				surfaceTexts = collectSurfaceTexts(child),
				parts = partsDetail, nearbyRoads = nearbyRoads, scriptCount = b.scriptCount,
			})
		elseif string.find(n, "Jembatan") then
			local b = computeVisibleBounds(child)
			local rampInfo = {}
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("BasePart") and (string.find(d.Name, "BridgeWalkRamp") or string.find(d.Name, "DekJembatan") or string.find(d.Name, "Abutment")) then
					local pMin, pMax = partWorldBounds(d)
					table.insert(rampInfo, { name = d.Name, minY = round3(pMin.Y), maxY = round3(pMax.Y), canCollide = d.CanCollide })
				end
			end
			table.insert(bridgeRecords, { name = n, partCount = b.partCount, min = vec3Arr(b.min), max = vec3Arr(b.max), size = vec3Arr(b.size), center = vec3Arr(b.center), ramps = rampInfo })
		elseif n == "DermagaPemancingKayu" then
			local b = computeVisibleBounds(child)
			pierRecord = { name = n, partCount = b.partCount, min = vec3Arr(b.min), max = vec3Arr(b.max), size = vec3Arr(b.size), center = vec3Arr(b.center) }
		elseif n == "SawahTeraseringKampung" then
			local b = computeVisibleBounds(child)
			sawahSummary = { name = n, partCount = b.partCount, min = vec3Arr(b.min), max = vec3Arr(b.max), size = vec3Arr(b.size) }
			for _, sub in ipairs(child:GetChildren()) do
				if string.find(sub.Name, "SaungPetani") then
					local sb = computeVisibleBounds(sub)
					local gY, gHit = sampleGroundTopY(sb.center.X, sb.center.Z, sb.min.Y + 1.5, sub)
					table.insert(saungRecords, { name = sub.Name, partCount = sb.partCount, min = vec3Arr(sb.min), max = vec3Arr(sb.max), center = vec3Arr(sb.center), groundTopY = gY, groundHit = gHit, bottomGap = round3(sb.min.Y - gY) })
				end
			end
		end
	end
end

-- 3. TiangDanKabel
local tiangFolder = envFolder:FindFirstChild("TiangDanKabel")
local poleRecords, flyerRecords = {}, {}
local cableCount, cableMinY = 0, math.huge
if tiangFolder then
	for _, child in ipairs(tiangFolder:GetChildren()) do
		local n = child.Name
		if string.find(n, "TiangListrik") then
			local b = computeVisibleBounds(child)
			local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, child)
			table.insert(poleRecords, { name = n, center = vec3Arr(b.center), minY = round3(b.min.Y), maxY = round3(b.max.Y), groundTopY = gY, groundHit = gHit, bottomGap = round3(b.min.Y - gY), maxTiltDeg = b.maxTiltDeg })
		elseif string.find(n, "Kabel") then
			cableCount += 1
			if child:IsA("BasePart") then
				local pMin, _ = partWorldBounds(child)
				if pMin.Y < cableMinY then cableMinY = pMin.Y end
			end
		elseif string.find(n, "Brosur") and child:IsA("BasePart") then
			table.insert(flyerRecords, { name = n, center = vec3Arr(child.Position), tiltDeg = partTiltDeg(child) })
		end
	end
end

return HttpService:JSONEncode({
	chunk = "p2_ornaments",
	SungaiSawahDanGapura = {
		Gapuras = gapuraRecords,
		Bridges = bridgeRecords,
		Pier = pierRecord,
		Sawah = sawahSummary,
		Saungs = saungRecords,
	},
	RoadsAndGangs = {
		RambuArahKayu = rambuRecords,
		PortalGangs = portalRecords,
		AlunFeatures = alunFeatureRecords,
		AlunProps = alunPropRecords,
		RoadSegments = roadSegments,
	},
	TiangDanKabel = {
		poleCount = #poleRecords,
		poles = poleRecords,
		cableCount = cableCount,
		cableMinY = if cableMinY < math.huge then round3(cableMinY) else nil,
		flyerCount = #flyerRecords,
		flyers = flyerRecords,
	},
})
