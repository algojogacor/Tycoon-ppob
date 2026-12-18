--!strict
-- tools/prepublish_audit/05_verify_world_invariants.luau
-- Read-only Edit-mode pre-publish world invariant verifier (output strictly < 40 KB).
-- Checks ALL Stage 2 world invariants across RumahWarga, Gapuras, PropertiHidup,
-- PohonPisang Pocong hygiene, HidupkanBangunan, Plots, PortalGangs, Streaming & Zero Scripts.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local function round3(n: number): number
	if n ~= n then return 0 end
	return math.floor(n * 1000 + 0.5) / 1000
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

local function visibleBounds(root: Instance): (boolean, Vector3, Vector3)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local found = false
	local function visit(inst: Instance)
		if inst:IsA("BasePart") and inst.Transparency < 0.95 then
			found = true
			local a, b = partWorldBounds(inst)
			if a.X < minX then minX = a.X end
			if a.Y < minY then minY = a.Y end
			if a.Z < minZ then minZ = a.Z end
			if b.X > maxX then maxX = b.X end
			if b.Y > maxY then maxY = b.Y end
			if b.Z > maxZ then maxZ = b.Z end
		end
	end
	visit(root)
	for _, d in ipairs(root:GetDescendants()) do visit(d) end
	if not found then return false, Vector3.zero, Vector3.zero end
	return true, Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
end

local function partTiltDeg(part: BasePart): number
	local upDot = math.clamp(part.CFrame.UpVector:Dot(Vector3.new(0, 1, 0)), -1, 1)
	return round3(math.deg(math.acos(upDot)))
end

local issues: { string } = {}
local function fail(msg: string)
	if #issues < 60 then
		table.insert(issues, msg)
	end
end

local mapFolder = Workspace:FindFirstChild("Map")
local env = mapFolder and mapFolder:FindFirstChild("Environment")
local plotsFolder = Workspace:FindFirstChild("Plots")
local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
local bp = Workspace:FindFirstChild("Baseplate")
local baseplateTopY = if bp and bp:IsA("BasePart") then (bp.Position.Y + bp.Size.Y * 0.5) else -0.08

-- =========================================================================
-- 1. ZERO SCRIPTS IN WORLD/ASSETS + STREAMING ENABLED + ZERO TEMP ARTIFACTS
-- =========================================================================
local scriptHits = 0
for _, root in ipairs({ mapFolder, plotsFolder, assetsFolder }) do
	if root then
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				scriptHits += 1
				fail("StrayScript: " .. d:GetFullName())
			end
		end
	end
end

local tempLeftovers = 0
for _, ch in ipairs(Workspace:GetChildren()) do
	if string.find(ch.Name, "_TEMP_AUDIT_") then
		tempLeftovers += 1
		fail("TempDummyLeftover: " .. ch.Name)
	end
end
for _, ch in ipairs(ServerStorage:GetChildren()) do
	if string.find(ch.Name, "_AuditStage_") or string.find(ch.Name, "_AuditExec_") then
		tempLeftovers += 1
		fail("TempStageScriptLeftover: " .. ch.Name)
	end
end

if not Workspace.StreamingEnabled then
	fail("Workspace.StreamingEnabled is false!")
end

-- =========================================================================
-- 2. 42/42 RumahWarga: doors >= 6.8 studs & grounded (<= 0.15 gap)
-- =========================================================================
local rumahFolder = env and env:FindFirstChild("RumahWarga")
local houseCount = 0
local housePassCount = 0
local minDoorH = math.huge
local maxHouseGap = 0

if rumahFolder then
	for _, house in ipairs(rumahFolder:GetChildren()) do
		houseCount += 1
		local ok, bMin, _ = visibleBounds(house)
		local houseOk = true
		if not ok then
			houseOk = false
			fail("HouseEmpty: " .. house.Name)
		else
			local gap = round3(math.abs(bMin.Y - baseplateTopY))
			if gap > maxHouseGap then maxHouseGap = gap end
			if gap > 0.15 then
				houseOk = false
				fail(string.format("HouseGroundGap: %s minY=%.3f vs baseplate=%.3f (gap=%.3f)", house.Name, bMin.Y, baseplateTopY, gap))
			end
			local doorCount = 0
			for _, d in ipairs(house:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 0.95 then
					local nl = string.lower(d.Name)
					if string.find(nl, "pintu") or string.find(nl, "door") then
						doorCount += 1
						local pMin, pMax = partWorldBounds(d)
						local dh = round3(pMax.Y - pMin.Y)
						if dh < minDoorH then minDoorH = dh end
						if dh < 6.8 then
							houseOk = false
							fail(string.format("HouseDoorShort: %s.%s h=%.2f < 6.8", house.Name, d.Name, dh))
						end
					end
				end
			end
			if doorCount == 0 then
				houseOk = false
				fail("HouseNoDoorPart: " .. house.Name)
			end
		end
		if houseOk then housePassCount += 1 end
	end
else
	fail("Missing Workspace.Map.Environment.RumahWarga")
end
if houseCount ~= 42 then
	fail(string.format("HouseCount=%d expected 42", houseCount))
end

-- =========================================================================
-- 3. 4/4 GAPURAS: straddling roads (>30 perp span, 0 deg letter tilt, inside +-384)
-- =========================================================================
local riverFolder = env and env:FindFirstChild("SungaiSawahDanGapura")
local gapuraExpect = {
	{ name = "GapuraUtara", perpAxis = "X" },
	{ name = "GapuraSelatan", perpAxis = "X" },
	{ name = "GapuraBarat", perpAxis = "Z" },
	{ name = "GapuraTimur", perpAxis = "Z" },
}
local gapuraPass = 0
local maxLetterTilt = 0

if riverFolder then
	for _, spec in ipairs(gapuraExpect) do
		local g = riverFolder:FindFirstChild(spec.name)
		if not g then
			fail("MissingGapura: " .. spec.name)
		else
			local ok, bMin, bMax = visibleBounds(g)
			local gOk = ok
			if not ok then
				fail("EmptyGapura: " .. spec.name)
			else
				local span = bMax - bMin
				local perpSpan = if spec.perpAxis == "X" then span.X else span.Z
				local alongSpan = if spec.perpAxis == "X" then span.Z else span.X
				if perpSpan <= 30.0 or perpSpan <= alongSpan then
					gOk = false
					fail(string.format("GapuraSpanBad: %s span=(%.2f,%.2f,%.2f) expected %s > 30", spec.name, span.X, span.Y, span.Z, spec.perpAxis))
				end
				if bMin.X < -384.2 or bMax.X > 384.2 or bMin.Z < -384.2 or bMax.Z > 384.2 then
					gOk = false
					fail(string.format("GapuraOutOfBounds: %s X=[%.1f..%.1f] Z=[%.1f..%.1f]", spec.name, bMin.X, bMax.X, bMin.Z, bMax.Z))
				end
				for _, d in ipairs(g:GetDescendants()) do
					if d:IsA("BasePart") and d.Transparency < 0.95 then
						local nl = string.lower(d.Name)
						if string.find(nl, "uni") then
							local t = partTiltDeg(d)
							if t > maxLetterTilt then maxLetterTilt = t end
							if t > 0.5 then
								gOk = false
								fail(string.format("GapuraLetterTilt: %s.%s tilt=%.2f deg", spec.name, d.Name, t))
							end
						end
					end
				end
			end
			if gOk then gapuraPass += 1 end
		end
	end
else
	fail("Missing SungaiSawahDanGapura")
end

-- =========================================================================
-- 4. PropertiHidup: 0 floating (>0.15) or buried (<-0.55)
-- =========================================================================
local function sampleGroundForProp(x: number, z: number, startY: number, prop: Instance): (number, string)
	local excludes: { Instance } = { prop }
	if env then
		for _, nm in ipairs({ "PepohonanKampung", "TiangDanKabel", "WargaAmbient", "PropertiHidup", "HorizonPerbukitan", "PerimeterBarriers" }) do
			local f = env:FindFirstChild(nm)
			if f then table.insert(excludes, f) end
		end
	end
	if mapFolder then
		local q = mapFolder:FindFirstChild("QuestNPCs")
		if q then table.insert(excludes, q) end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true
	local curY = startY
	for _ = 1, 8 do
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
	return round3(baseplateTopY), "Baseplate"
end

local propFolder = env and env:FindFirstChild("PropertiHidup")
local propTotal, propFloating, propBuried = 0, 0, 0
if propFolder then
	for idx, prop in ipairs(propFolder:GetChildren()) do
		propTotal += 1
		local ok, bMin, bMax = visibleBounds(prop)
		if ok then
			local c = (bMin + bMax) * 0.5
			local gY, gHit = sampleGroundForProp(c.X, c.Z, bMin.Y + 1.5, prop)
			local gap = round3(bMin.Y - gY)
			if gap > 0.15 then
				propFloating += 1
				fail(string.format("PropFloating: %s gap=+%.3f (minY=%.3f ground=%.3f hit=%s)", prop.Name, gap, bMin.Y, gY, gHit))
			elseif gap < -0.55 then
				propBuried += 1
				fail(string.format("PropBuried: %s gap=%.3f (minY=%.3f ground=%.3f hit=%s)", prop.Name, gap, bMin.Y, gY, gHit))
			end
		end
		if idx % 25 == 0 then task.wait() end
	end
else
	fail("Missing PropertiHidup")
end

-- Check RukoFotocopyDanLaundry / LandmarksKampung no deep underground outliers (< -0.55)
local landmarksFolder = env and env:FindFirstChild("LandmarksKampung")
local landmarkDeepBuried = 0
if landmarksFolder then
	for _, lm in ipairs(landmarksFolder:GetChildren()) do
		for _, d in ipairs(lm:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.95 then
				local pMin, _ = partWorldBounds(d)
				if pMin.Y < -0.60 then
					landmarkDeepBuried += 1
					fail(string.format("LandmarkDeepPart: %s.%s minY=%.2f", lm.Name, d.Name, pMin.Y))
				end
			end
		end
	end
end

-- =========================================================================
-- 5. ZERO POCONG / HORROR PARTS IN ANY PohonPisang* MODEL (Workspace + ServerStorage)
-- =========================================================================
local BAD_MESH_IDS = { "8534135835", "8534280239", "8534204101", "1931764473" }
local BAD_PART_NAMES: { [string]: boolean } = { face = true, body = true, rope = true, pocong = true, ghost = true, hantu = true }
local bananaModelsScanned = 0
local horrorHits = 0

local function scanBananaContainer(container: Instance)
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("Model") and string.find(string.lower(d.Name), "pisang") then
			bananaModelsScanned += 1
			for _, sub in ipairs(d:GetDescendants()) do
				local sn = string.lower(sub.Name)
				local hitReason: string? = nil
				if BAD_PART_NAMES[sn] then
					hitReason = "name=" .. sub.Name
				elseif sub:IsA("MeshPart") then
					for _, badId in ipairs(BAD_MESH_IDS) do
						if string.find(sub.MeshId, badId, 1, true) then
							hitReason = "meshId=" .. badId
							break
						end
					end
				elseif sub:IsA("SpecialMesh") then
					for _, badId in ipairs(BAD_MESH_IDS) do
						if string.find(sub.MeshId, badId, 1, true) or string.find(sub.TextureId, badId, 1, true) then
							hitReason = "specialMesh=" .. badId
							break
						end
					end
				elseif sub:IsA("Decal") or sub:IsA("Texture") then
					for _, badId in ipairs(BAD_MESH_IDS) do
						if string.find(sub.Texture, badId, 1, true) then
							hitReason = "tex=" .. badId
							break
						end
					end
				end
				if hitReason then
					horrorHits += 1
					fail(string.format("PocongHorrorHit: %s (%s)", sub:GetFullName(), hitReason))
				end
			end
		end
	end
end
scanBananaContainer(Workspace)
scanBananaContainer(ServerStorage)

-- =========================================================================
-- 6. HidupkanBangunan: 12 zones, 44 posed R15s (EvalSM=false, H>=3.05, limbDist<=5.5), lights <= 0.45
-- =========================================================================
local R15_LIMBS: { [string]: boolean } = {
	Head = true, UpperTorso = true, LowerTorso = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
	RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
	RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
}
local hidupFolder = env and env:FindFirstChild("HidupkanBangunan")
local hidupZones, hidupNpcs, hidupBadEvalSM, hidupUnanchored, hidupLights, hidupBrightLights = 0, 0, 0, 0, 0, 0
local badRigHeightCount = 0
local minRigHeight, maxLimbHrpDist = math.huge, 0
local maxHidupBrightness = 0
if hidupFolder then
	hidupZones = #hidupFolder:GetChildren()
	if hidupZones ~= 12 then
		fail(string.format("HidupkanBangunanZones=%d expected 12", hidupZones))
	end
	for _, d in ipairs(hidupFolder:GetDescendants()) do
		if d:IsA("Humanoid") then
			hidupNpcs += 1
			if d.EvaluateStateMachine then
				hidupBadEvalSM += 1
				fail("HidupNpcEvalSMTrue: " .. d:GetFullName())
			end
			local mdl = d.Parent
			if mdl and mdl:IsA("Model") then
				local hrp = mdl:FindFirstChild("HumanoidRootPart")
				local rMinY, rMaxY, maxDist = math.huge, -math.huge, 0
				for _, sub in ipairs(mdl:GetDescendants()) do
					if sub:IsA("BasePart") and R15_LIMBS[sub.Name] then
						local a, b = partWorldBounds(sub)
						if a.Y < rMinY then rMinY = a.Y end
						if b.Y > rMaxY then rMaxY = b.Y end
						if hrp and hrp:IsA("BasePart") then
							local hDist = math.sqrt((sub.Position.X - hrp.Position.X) ^ 2 + (sub.Position.Z - hrp.Position.Z) ^ 2)
							if hDist > maxDist then maxDist = hDist end
						end
					end
				end
				local rigH = if rMinY < math.huge then round3(rMaxY - rMinY) else 0
				if rigH < minRigHeight then minRigHeight = rigH end
				if maxDist > maxLimbHrpDist then maxLimbHrpDist = round3(maxDist) end
				if rigH < 3.05 or maxDist > 5.5 then
					badRigHeightCount += 1
					fail(string.format("HidupBadRigPose: %s H=%.2f maxLimbHrp=%.2f", mdl.Name, rigH, maxDist))
				end
			end
		elseif d:IsA("Light") then
			hidupLights += 1
			if d.Brightness > maxHidupBrightness then maxHidupBrightness = round3(d.Brightness) end
			if d.Brightness > 0.45 then
				hidupBrightLights += 1
				fail(string.format("HidupLightTooBright: %s brightness=%.2f", d:GetFullName(), d.Brightness))
			end
		elseif d:IsA("BasePart") and not d.Anchored then
			hidupUnanchored += 1
			fail("HidupUnanchored: " .. d:GetFullName())
		end
	end
	if hidupNpcs ~= 44 then
		fail(string.format("HidupkanBangunanR15=%d expected 44", hidupNpcs))
	end
else
	fail("Missing Workspace.Map.Environment.HidupkanBangunan")
end

-- =========================================================================
-- 6B. RIVER PROP COLLISION CHECK (PropertiHidup + Plots.*.CreatorStoreProps) & GAPURA ROAD BLOCKERS
-- =========================================================================
local propsInRiver = 0
local function checkRiverContainer(container: Instance?, labelPrefix: string)
	if not container then return end
	for _, ch in ipairs(container:GetChildren()) do
		local ok, bMin, bMax = visibleBounds(ch)
		if ok and bMax.X >= 239.5 and bMin.X <= 264.5 and bMin.Y < 12.0 then
			propsInRiver += 1
			fail(string.format("PropInRiver: %s.%s X=[%.1f..%.1f] minY=%.2f", labelPrefix, ch.Name, bMin.X, bMax.X, bMin.Y))
		end
	end
end
checkRiverContainer(propFolder, "PropertiHidup")
if plotsFolder then
	for i = 1, 6 do
		local plot = plotsFolder:FindFirstChild("Plot_" .. i)
		local csp = plot and plot:FindFirstChild("CreatorStoreProps")
		checkRiverContainer(csp, "Plot_" .. i .. ".CreatorStoreProps")
	end
end

local gapuraRoadBlockers = 0
local horizonFolder = env and env:FindFirstChild("HorizonPerbukitan")
if horizonFolder then
	for _, ch in ipairs(horizonFolder:GetChildren()) do
		if string.sub(ch.Name, 1, 15) == "RumahSiluetLuar" then
			local ok, bMin, bMax = visibleBounds(ch)
			if ok then
				local cx, cz = (bMin.X + bMax.X) * 0.5, (bMin.Z + bMax.Z) * 0.5
				local blocks = ((bMin.X < 28 and bMax.X > -28) and math.abs(cz) > 295)
					or ((bMin.Z < 80 and bMax.Z > 24) and math.abs(cx) > 295)
					or ((bMin.Z < 28 and bMax.Z > -28) and math.abs(cx) > 295)
				if blocks then
					gapuraRoadBlockers += 1
					fail(string.format("GapuraRoadBlocker: %s center=(%.1f,%.1f)", ch.Name, cx, cz))
				end
			end
		end
	end
end

-- =========================================================================
-- 7. 6/6 PLOTS + 10 PortalGang_* MODELS
-- =========================================================================
local plotsPass = 0
local minQueuePairDist = math.huge
local minQueueVehicleDist = math.huge

if plotsFolder then
	for i = 1, 6 do
		local plot = plotsFolder:FindFirstChild("Plot_" .. i)
		if not plot then
			fail("MissingPlot: Plot_" .. i)
		else
			local pOk = true
			local hasSignAnchor = plot:FindFirstChild("SignAnchor", true) ~= nil
			local hasSignSlot = plot:FindFirstChild("SignSlot", true) ~= nil
			local hasStatusSign = plot:FindFirstChild("StatusSign", true) ~= nil
			if not hasSignAnchor then pOk = false; fail("PlotMissingSignAnchor: " .. plot.Name) end
			if not hasSignSlot then pOk = false; fail("PlotMissingSignSlot: " .. plot.Name) end
			if not hasStatusSign then pOk = false; fail("PlotMissingStatusSign: " .. plot.Name) end

			local qNodes: { BasePart } = {}
			local vehicles: { { name: string, center: Vector3 } } = {}
			for _, d in ipairs(plot:GetDescendants()) do
				if d:IsA("BasePart") and string.sub(d.Name, 1, 10) == "QueueNode_" then
					table.insert(qNodes, d)
				elseif d:IsA("Model") and (string.find(d.Name, "MotorWargaParkir") or string.find(d.Name, "SepedaTerasLoket")) then
					local vOk, vMin, vMax = visibleBounds(d)
					if vOk then
						table.insert(vehicles, { name = d.Name, center = (vMin + vMax) * 0.5 })
					end
				end
			end

			if #qNodes ~= 12 then
				pOk = false
				fail(string.format("PlotQueueCount: %s has %d QueueNodes expected 12", plot.Name, #qNodes))
			end

			for a = 1, #qNodes do
				for b = a + 1, #qNodes do
					local pa, pb = qNodes[a].Position, qNodes[b].Position
					local dist = math.sqrt((pa.X - pb.X) ^ 2 + (pa.Z - pb.Z) ^ 2)
					if dist < minQueuePairDist then minQueuePairDist = dist end
					if dist < 4.0 then
						pOk = false
						fail(string.format("PlotQueueTooClose: %s %s-%s dist=%.2f < 4.0", plot.Name, qNodes[a].Name, qNodes[b].Name, dist))
					end
				end
				for _, veh in ipairs(vehicles) do
					local pq = qNodes[a].Position
					local vDist = math.sqrt((pq.X - veh.center.X) ^ 2 + (pq.Z - veh.center.Z) ^ 2)
					if vDist < minQueueVehicleDist then minQueueVehicleDist = vDist end
					if vDist < 5.0 then
						pOk = false
						fail(string.format("PlotQueueNearVehicle: %s %s-%s dist=%.2f < 5.0", plot.Name, qNodes[a].Name, veh.name, vDist))
					end
				end
			end

			if pOk then plotsPass += 1 end
		end
	end
else
	fail("Missing Workspace.Plots")
end

local roadsFolder = env and env:FindFirstChild("RoadsAndGangs")
local portalCount = 0
if roadsFolder then
	for _, ch in ipairs(roadsFolder:GetChildren()) do
		if string.sub(ch.Name, 1, 11) == "PortalGang_" then
			portalCount += 1
		end
	end
end
if portalCount ~= 10 then
	fail(string.format("PortalGangCount=%d expected 10", portalCount))
end

local verdict = if #issues == 0 then "ALL_WORLD_INVARIANTS_PASSED" else string.format("FAILED (%d issues)", #issues)

return HttpService:JSONEncode({
	verdict = verdict,
	issueCount = #issues,
	streamingEnabled = Workspace.StreamingEnabled,
	strayScripts = scriptHits,
	tempLeftovers = tempLeftovers,
	houses = {
		total = houseCount,
		passed = housePassCount,
		minDoorH = if minDoorH < math.huge then round3(minDoorH) else 0,
		maxGroundGap = round3(maxHouseGap),
	},
	gapuras = {
		passed = gapuraPass,
		total = 4,
		maxLetterTiltDeg = round3(maxLetterTilt),
	},
	propertiHidup = {
		total = propTotal,
		floating = propFloating,
		buried = propBuried,
		landmarkDeepBuried = landmarkDeepBuried,
	},
	bananaPocongCheck = {
		modelsScanned = bananaModelsScanned,
		horrorHits = horrorHits,
	},
	hidupkanBangunan = {
		zones = hidupZones,
		posedR15 = hidupNpcs,
		badEvalSM = hidupBadEvalSM,
		badRigHeightCount = badRigHeightCount,
		minRigHeight = if minRigHeight < math.huge then minRigHeight else 0,
		maxLimbHrpDist = maxLimbHrpDist,
		unanchored = hidupUnanchored,
		lights = hidupLights,
		maxBrightness = maxHidupBrightness,
		overBrightLights = hidupBrightLights,
	},
	round15Checks = {
		badRigHeightCount = badRigHeightCount,
		propsInRiver = propsInRiver,
		gapuraRoadBlockers = gapuraRoadBlockers,
	},
	plotsAndPortals = {
		plotsPassed = plotsPass,
		portalGangs = portalCount,
		minQueuePairDist = if minQueuePairDist < math.huge then round3(minQueuePairDist) else 0,
		minQueueVehicleDist = if minQueueVehicleDist < math.huge then round3(minQueueVehicleDist) else 0,
	},
	issues = issues,
})
