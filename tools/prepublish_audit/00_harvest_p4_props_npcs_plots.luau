--!strict
-- tools/prepublish_audit/00_harvest_p4_props_npcs_plots.luau
-- Chunk 4/4 (<65 KB JSON): PropertiHidup (73) + QuestNPCs (6) + WargaAmbient (57) + Plots (Plot_1..Plot_6)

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
	local partCount, visibleCount, canCollideCount, canQueryCount, scriptCount, maxTilt = 0, 0, 0, 0, 0, 0
	local function visit(inst: Instance)
		if inst:IsA("LuaSourceContainer") then
			scriptCount += 1
		elseif inst:IsA("BasePart") then
			partCount += 1
			if inst.CanCollide then canCollideCount += 1 end
			if inst.CanQuery then canQueryCount += 1 end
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
		return { partCount = partCount, visibleCount = 0, min = p, max = p, size = Vector3.zero, center = p, canCollideCount = canCollideCount, canQueryCount = canQueryCount, scriptCount = scriptCount, maxTiltDeg = 0 }
	end
	local vMin, vMax = Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
	return { partCount = partCount, visibleCount = visibleCount, min = vMin, max = vMax, size = vMax - vMin, center = (vMin + vMax) * 0.5, canCollideCount = canCollideCount, canQueryCount = canQueryCount, scriptCount = scriptCount, maxTiltDeg = round3(maxTilt) }
end

local mapFolder = Workspace.Map
local envFolder = mapFolder.Environment
local plotsFolder = Workspace:FindFirstChild("Plots")

local function sampleGroundTopY(x: number, z: number, startY: number, excludeInst: Instance?): (number, string)
	local excludes: { Instance } = {}
	if excludeInst then table.insert(excludes, excludeInst) end
	for _, nm in ipairs({ "PepohonanKampung", "TiangDanKabel", "WargaAmbient", "PropertiHidup", "HorizonPerbukitan", "PerimeterBarriers" }) do
		local f = envFolder:FindFirstChild(nm)
		if f and f ~= excludeInst then table.insert(excludes, f) end
	end
	local q = mapFolder:FindFirstChild("QuestNPCs")
	if q and q ~= excludeInst then table.insert(excludes, q) end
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
				table.insert(out, { part = p and p.Name or "nil", face = d.Face.Name, enabled = d.Enabled, worldNormal = vec3Arr(normal), texts = texts })
			end
		end
	end
	return out
end

-- 1. PropertiHidup (73)
local propRecords = {}
local propFolder = envFolder:FindFirstChild("PropertiHidup")
if propFolder then
	for idx, prop in ipairs(propFolder:GetChildren()) do
		local b = computeVisibleBounds(prop)
		local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, prop)
		local gap = round3(b.min.Y - gY)
		table.insert(propRecords, {
			name = prop.Name, partCount = b.partCount,
			minY = round3(b.min.Y), maxY = round3(b.max.Y), size = vec3Arr(b.size), center = vec3Arr(b.center),
			groundTopY = gY, groundHit = gHit, bottomGap = gap,
			status = if gap > 0.12 then "FLOATING" elseif gap < -0.25 then "SUNK" else "GROUNDED",
			maxTiltDeg = b.maxTiltDeg, canCollideCount = b.canCollideCount, canQueryCount = b.canQueryCount, scriptCount = b.scriptCount,
		})
		if idx % 20 == 0 then task.wait() end
	end
end

-- 2. QuestNPCs (6) & WargaAmbient (57)
local function harvestNpcFolder(folder: Instance?): { any }
	local out = {}
	if not folder then return out end
	for _, npc in ipairs(folder:GetChildren()) do
		local b = computeVisibleBounds(npc)
		local hum = npc:FindFirstChildOfClass("Humanoid")
		local hrp = npc:FindFirstChild("HumanoidRootPart")
		local gY, gHit = sampleGroundTopY(b.center.X, b.center.Z, b.min.Y + 1.5, npc)
		table.insert(out, {
			name = npc.Name, pos = vec3Arr(b.center), minY = round3(b.min.Y), h = round3(b.size.Y),
			groundTopY = gY, groundHit = gHit, bottomGap = round3(b.min.Y - gY),
			evalSM = if hum then hum.EvaluateStateMachine else nil,
			anchored = if hrp and hrp:IsA("BasePart") then hrp.Anchored else nil,
			scriptCount = b.scriptCount,
		})
	end
	return out
end

local questRecords = harvestNpcFolder(mapFolder:FindFirstChild("QuestNPCs"))
local ambientRecords = harvestNpcFolder(envFolder:FindFirstChild("WargaAmbient"))
task.wait()

-- 3. Portal centers for nearestPortal distance
local portals: { { name: string, center: Vector3 } } = {}
local roadsFolder = envFolder:FindFirstChild("RoadsAndGangs")
if roadsFolder then
	for _, c in ipairs(roadsFolder:GetChildren()) do
		if string.find(c.Name, "PortalGang_") then
			local b = computeVisibleBounds(c)
			table.insert(portals, { name = c.Name, center = b.center })
		end
	end
end

-- 4. Plots (Plot_1..Plot_6)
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
			if ground and ground:IsA("BasePart") then
				local pMin, pMax = partWorldBounds(ground)
				plotCenter = ground.Position
				plotTopY = round3(pMax.Y)
				plotLook = ground.CFrame.LookVector
				groundInfo = {
					center = vec3Arr(ground.Position), size = vec3Arr(ground.Size),
					min = vec3Arr(pMin), max = vec3Arr(pMax), topY = plotTopY,
					yawDeg = partYawDeg(ground.CFrame), lookVector = vec3Arr(plotLook),
				}
			end

			local halfZ = if ground and ground:IsA("BasePart") then ground.Size.Z * 0.5 else 28
			local frontProbe = plotCenter + plotLook * (halfZ + 4.0)
			local frontRoadY, frontRoadHit = sampleGroundTopY(frontProbe.X, frontProbe.Z, 4.0, plot)
			local backProbe = plotCenter - plotLook * (halfZ + 4.0)
			local backRoadY, backRoadHit = sampleGroundTopY(backProbe.X, backProbe.Z, 4.0, plot)

			local nearestPortal, nearestPortalDist = nil, math.huge
			for _, pr in ipairs(portals) do
				local d = math.sqrt((pr.center.X - plotCenter.X) ^ 2 + (pr.center.Z - plotCenter.Z) ^ 2)
				if d < nearestPortalDist then nearestPortalDist = d; nearestPortal = pr.name end
			end

			local counters = {}
			local countersFolder = plot:FindFirstChild("Counters")
			if countersFolder then
				for _, c in ipairs(countersFolder:GetChildren()) do
					local cb = computeVisibleBounds(c)
					local prompt = c:FindFirstChildWhichIsA("ProximityPrompt", true)
					local cf = if c:IsA("Model") then c:GetPivot() elseif c:IsA("BasePart") then c.CFrame else CFrame.new(cb.center)
					table.insert(counters, {
						name = c.Name, center = vec3Arr(cb.center), minY = round3(cb.min.Y), maxY = round3(cb.max.Y),
						yawDeg = partYawDeg(cf), hasPrompt = prompt ~= nil,
					})
				end
			end

			local statusSign = plot:FindFirstChild("StatusSign", true)
			local statusSignInfo = nil
			if statusSign then
				local sb = computeVisibleBounds(statusSign)
				statusSignInfo = { center = vec3Arr(sb.center), size = vec3Arr(sb.size), surfaceTexts = collectSurfaceTexts(statusSign) }
			end

			local signAnchor = plot:FindFirstChild("SignAnchor", true)
			local signAnchorInfo = nil
			if signAnchor and signAnchor:IsA("BasePart") then
				signAnchorInfo = { center = vec3Arr(signAnchor.Position), size = vec3Arr(signAnchor.Size), yawDeg = partYawDeg(signAnchor.CFrame) }
			end

			local seatsCount, seatNodesCount = 0, 0
			local queueWaypoints, expansionBoards, parkedProps, visibleSigns = {}, {}, {}, {}
			for _, d in ipairs(plot:GetDescendants()) do
				local nl = string.lower(d.Name)
				if d:IsA("Seat") then
					seatsCount += 1
				elseif d:IsA("BasePart") and string.find(d.Name, "SeatNode") then
					seatNodesCount += 1
				elseif d:IsA("BasePart") and (string.find(nl, "waypoint") or string.find(nl, "queue") or string.find(nl, "customerspawn")) then
					table.insert(queueWaypoints, { name = d.Name, pos = vec3Arr(d.Position), abovePlot = round3(d.Position.Y - plotTopY) })
				elseif (d:IsA("Model") or d:IsA("BasePart")) and (string.find(nl, "motor") or string.find(nl, "skuter") or string.find(nl, "scooter") or string.find(nl, "sepeda")) then
					if d.Parent and not string.find(string.lower(d.Parent.Name), "motor") and not string.find(string.lower(d.Parent.Name), "scooter") then
						local pb = computeVisibleBounds(d)
						local pgY, pgHit = sampleGroundTopY(pb.center.X, pb.center.Z, pb.min.Y + 1.5, d)
						table.insert(parkedProps, { name = d.Name, minY = round3(pb.min.Y), groundTopY = pgY, groundHit = pgHit, bottomGap = round3(pb.min.Y - pgY), center = vec3Arr(pb.center) })
					end
				elseif d:IsA("Model") and (string.find(d.Name, "LahanEkspansi") or string.find(d.Name, "ExpansionWing")) then
					local eb = computeVisibleBounds(d)
					table.insert(expansionBoards, { name = d.Name, partCount = eb.partCount, visibleCount = eb.visibleCount, center = vec3Arr(eb.center), surfaceTexts = collectSurfaceTexts(d) })
				elseif d:IsA("SurfaceGui") and d.Parent and d.Parent:IsA("BasePart") and d.Parent.Transparency < 0.95 then
					local texts = {}
					for _, sub in ipairs(d:GetDescendants()) do
						if sub:IsA("TextLabel") and sub.Text ~= "" then table.insert(texts, sub.Text) end
					end
					if #texts > 0 then
						table.insert(visibleSigns, { part = d.Parent.Name, face = d.Face.Name, enabled = d.Enabled, worldNormal = vec3Arr(faceWorldNormal(d.Parent.CFrame, d.Face)), texts = texts })
					end
				end
			end

			table.insert(plotRecords, {
				name = plot.Name,
				gangName = plot:GetAttribute("GangName"),
				ownerUserId = plot:GetAttribute("OwnerUserId"),
				streamingMode = if plot:IsA("Model") then plot.ModelStreamingMode.Name else nil,
				plotGround = groundInfo,
				frontRoadTopY = frontRoadY, frontRoadHit = frontRoadHit, frontCurbHeight = round3(plotTopY - frontRoadY),
				backRoadTopY = backRoadY, backRoadHit = backRoadHit, backCurbHeight = round3(plotTopY - backRoadY),
				nearestPortal = nearestPortal, nearestPortalDist = if nearestPortalDist < math.huge then round3(nearestPortalDist) else nil,
				statusSign = statusSignInfo, signAnchor = signAnchorInfo,
				counters = counters, seatsCount = seatsCount, seatNodesCount = seatNodesCount,
				queueWaypoints = queueWaypoints, expansionBoards = expansionBoards,
				parkedProps = parkedProps, visibleSigns = visibleSigns,
			})
		end
	end
end

return HttpService:JSONEncode({
	chunk = "p4_props_npcs_plots",
	PropertiHidup = propRecords,
	QuestNPCs = questRecords,
	WargaAmbient = ambientRecords,
	Plots = plotRecords,
})
