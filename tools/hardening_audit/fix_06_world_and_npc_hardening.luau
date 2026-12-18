--!strict
-- tools/hardening_audit/fix_06_world_and_npc_hardening.luau
-- Step 3 Idempotent Edit-Mode World, Plot Corridor & Asset Hardening Script.
-- Fixes:
--   (a) Ground TiangListrik_43 (-0.05 embed) + Brosur* delta Y + reconnect adjacent Kabel*
--   (b) WargaAmbient CanCollide/CanTouch/CanQuery=false, HRP Anchored=true, EvalSM=false,
--       bridge edge lanes (Warga_08/09/11), Bu Tini warung floor (55.8, y, 14.2), Warga_01 loop flush
--   (c) Widen Plot_1..6 front walk-in corridor (QueueNode_01..12 in X=[-24.5,-11.5], Z=[-24.2,-13.6]),
--       SeatNode_01..08 orientation, Seating CanCollide=false, AC.ac_3 Purifier floor align,
--       Static Assets Anchored=true, Customers/Employees Massless+WeldConstraint, 0 stray scripts
--   (d) Scale-based NpcNameplate (3.1, 0.62), MaxDistance=28, AlwaysOnTop=false

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local mapFolder = Workspace:FindFirstChild("Map")
assert(mapFolder, "[fix_06] Workspace.Map missing")
local env = mapFolder:FindFirstChild("Environment")
assert(env, "[fix_06] Workspace.Map.Environment missing")

local plotsFolder = Workspace:FindFirstChild("Plots")
local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
local bp = Workspace:FindFirstChild("Baseplate")
local baseplateTopY = if bp and bp:IsA("BasePart") then (bp.Position.Y + bp.Size.Y * 0.5) else -0.08

local summary = {
	pole43MovedDy = 0,
	pole43BrosurMoved = 0,
	pole43CablesRebuilt = 0,
	wargaPartsDisabled = 0,
	wargaHumanoidsLocked = 0,
	bridgeWaypointsFixed = 0,
	buTiniGrounded = false,
	warga01Grounded = false,
	plotsQueueFixed = 0,
	plotsSeatOriented = 0,
	minQueuePairDist = 0,
	minQueueVehicleDist = 0,
	seatingPartsNoCollide = 0,
	ac3PurifierPartsFixed = 0,
	staticAssetPartsAnchored = 0,
	npcAssetHandlesWelded = 0,
	npcAssetPartsUpdated = 0,
	nameplatesScaled = 0,
	strayScripts = 0,
}

local function round3(n: number): number
	if n ~= n then
		return 0
	end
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
	for _, d in ipairs(root:GetDescendants()) do
		visit(d)
	end
	if not found then
		return false, Vector3.zero, Vector3.zero
	end
	return true, Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
end

local function shiftInstance(inst: Instance, delta: Vector3)
	if delta.Magnitude < 1e-4 then
		return
	end
	if inst:IsA("BasePart") then
		inst.CFrame = inst.CFrame + delta
	else
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CFrame = d.CFrame + delta
			end
		end
		if inst:IsA("Model") and not inst.PrimaryPart then
			local ok, a, b = visibleBounds(inst)
			if ok then
				inst.WorldPivot = CFrame.new((a + b) * 0.5)
			end
		end
	end
end

local function raycastGroundY(x: number, z: number, startY: number, extraExclude: Instance?): number
	local exc: { Instance } = {}
	if extraExclude then
		table.insert(exc, extraExclude)
	end
	for _, nm in ipairs({
		"PepohonanKampung",
		"TiangDanKabel",
		"WargaAmbient",
		"PropertiHidup",
		"HorizonPerbukitan",
		"PerimeterBarriers",
		"PolishVisual_R15",
	}) do
		local f = env:FindFirstChild(nm)
		if f and f ~= extraExclude then
			table.insert(exc, f)
		end
	end
	local qNpcs = mapFolder:FindFirstChild("QuestNPCs")
	if qNpcs then
		table.insert(exc, qNpcs)
	end
	local exPts = mapFolder:FindFirstChild("ExchangePoints")
	if exPts then
		table.insert(exc, exPts)
	end

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = exc
	rp.IgnoreWater = true

	local curY = startY
	for _ = 1, 10 do
		local res = Workspace:Raycast(Vector3.new(x, curY, z), Vector3.new(0, -45, 0), rp)
		if not res then
			break
		end
		local hit = res.Instance
		if hit:IsA("BasePart") and hit.Transparency < 0.95 and res.Normal.Y > 0.65 then
			return res.Position.Y
		end
		table.insert(exc, hit)
		rp.FilterDescendantsInstances = exc
		curY = res.Position.Y - 0.05
	end
	return baseplateTopY
end

local function poleInsulatorAnchors(pole: Instance): (BasePart?, { Vector3 })
	local trunk: BasePart? = nil
	local bestH, maxY = -1, -math.huge
	local list: { { min: Vector3, max: Vector3 } } = {}
	for _, d in ipairs(pole:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local a, b = partWorldBounds(d)
			local sz = b - a
			if b.Y > maxY then
				maxY = b.Y
			end
			if sz.Y > bestH and math.max(sz.X, sz.Z) < 2.2 then
				bestH = sz.Y
				trunk = d
			end
			table.insert(list, { min = a, max = b })
		end
	end
	local ins: { Vector3 } = {}
	local cross: { min: Vector3, max: Vector3 }? = nil
	local bestArm = 2.8
	for _, it in ipairs(list) do
		local sz = it.max - it.min
		if it.max.Y > maxY - 2.6 and it.min.Y > maxY - 4.8 and math.max(sz.X, sz.Z) < 1.15 and sz.Y < 3.0 then
			local c = (it.min + it.max) * 0.5
			table.insert(ins, Vector3.new(c.X, it.max.Y - 0.12, c.Z))
		elseif it.min.Y > maxY - 5.5 and sz.Y < 1.6 and math.max(sz.X, sz.Z) > bestArm then
			bestArm = math.max(sz.X, sz.Z)
			cross = it
		end
	end
	if #ins >= 2 then
		local bA, bB, bD = ins[1], ins[2], -1
		for i = 1, #ins do
			for j = i + 1, #ins do
				local dd = (ins[i] - ins[j]).Magnitude
				if dd > bD then
					bD = dd
					bA = ins[i]
					bB = ins[j]
				end
			end
		end
		return trunk, { bA, bB }
	elseif cross then
		local c, sz = (cross.min + cross.max) * 0.5, cross.max - cross.min
		return trunk,
			if sz.X >= sz.Z
				then {
					Vector3.new(c.X - sz.X * 0.38, cross.max.Y + 0.15, c.Z),
					Vector3.new(c.X + sz.X * 0.38, cross.max.Y + 0.15, c.Z),
				}
				else {
					Vector3.new(c.X, cross.max.Y + 0.15, c.Z - sz.Z * 0.38),
					Vector3.new(c.X, cross.max.Y + 0.15, c.Z + sz.Z * 0.38),
				}
	elseif trunk then
		return trunk, {
			Vector3.new(trunk.Position.X + 1.35, maxY - 1.2, trunk.Position.Z),
			Vector3.new(trunk.Position.X - 1.35, maxY - 1.2, trunk.Position.Z),
		}
	end
	return nil, {}
end

-- =============================================================================
-- (a) GROUND TiangListrik_43 + Brosur* + RECONNECT ADJACENT Kabel*
-- =============================================================================
local tiangFolder = env:FindFirstChild("TiangDanKabel")
if tiangFolder then
	local p43 = tiangFolder:FindFirstChild("TiangListrik_43")
	if p43 then
		local ok43, bMin43, bMax43 = visibleBounds(p43)
		if ok43 then
			local c43 = (bMin43 + bMax43) * 0.5
			local gY = raycastGroundY(c43.X, c43.Z, bMin43.Y + 6.0, p43)
			local targetMinY = gY - 0.05
			local dy = targetMinY - bMin43.Y
			if math.abs(dy) > 0.005 then
				shiftInstance(p43, Vector3.new(0, dy, 0))
				summary.pole43MovedDy = round3(dy)
				for _, ch in ipairs(tiangFolder:GetChildren()) do
					if string.sub(ch.Name, 1, 6) == "Brosur" then
						local okB, bMinB, bMaxB = visibleBounds(ch)
						if okB then
							local cb = (bMinB + bMaxB) * 0.5
							local distToAnchor = Vector2.new(cb.X - 134.2, cb.Z - (-147.6)).Magnitude
							local distToPole = Vector2.new(cb.X - c43.X, cb.Z - c43.Z).Magnitude
							if ch.Name == "BrosurTiang_43" or distToAnchor < 18.0 or distToPole < 12.0 then
								shiftInstance(ch, Vector3.new(0, dy, 0))
								summary.pole43BrosurMoved += 1
							end
						end
					end
				end
			end

			-- Reconnect Kabel* segments between TiangListrik_43 and adjacent poles (within 95 studs, plus chain 42/44 up to 125 studs)
			local _, anc43 = poleInsulatorAnchors(p43)
			if #anc43 >= 2 then
				local neighbors: { { pole: Instance, anchors: { Vector3 }, center: Vector3 } } = {}
				for _, ch in ipairs(tiangFolder:GetChildren()) do
					if ch ~= p43 and string.sub(ch.Name, 1, 13) == "TiangListrik_" then
						local okN, nMin, nMax = visibleBounds(ch)
						if okN then
							local nc = (nMin + nMax) * 0.5
							local xzDist = Vector2.new(nc.X - c43.X, nc.Z - c43.Z).Magnitude
							local isChainAdj = (ch.Name == "TiangListrik_42" or ch.Name == "TiangListrik_44")
							if xzDist <= 95.0 or (isChainAdj and xzDist <= 125.0) then
								local _, nAnc = poleInsulatorAnchors(ch)
								if #nAnc >= 2 then
									table.insert(neighbors, { pole = ch, anchors = nAnc, center = nc })
								end
							end
						end
					end
				end

				local needCableRefresh = math.abs(dy) > 0.005
				if not needCableRefresh then
					local closestCableDist = math.huge
					for _, ch in ipairs(tiangFolder:GetChildren()) do
						if ch:IsA("BasePart") and string.sub(ch.Name, 1, 5) == "Kabel" then
							local a, b = partWorldBounds(ch)
							local mid = (a + b) * 0.5
							for _, insPt in ipairs(anc43) do
								local d = (mid - insPt).Magnitude - ch.Size.Z * 0.5
								if d < closestCableDist then
									closestCableDist = d
								end
							end
						end
					end
					if closestCableDist > 0.8 then
						needCableRefresh = true
					end
				end

				if needCableRefresh and #neighbors > 0 then
					local function pointNearSegmentXZ(pt: Vector3, a: Vector3, b: Vector3): boolean
						local ab = Vector2.new(b.X - a.X, b.Z - a.Z)
						local ap = Vector2.new(pt.X - a.X, pt.Z - a.Z)
						local lenSq = ab.X * ab.X + ab.Y * ab.Y
						if lenSq < 1e-4 then
							return false
						end
						local t = (ap.X * ab.X + ap.Y * ab.Y) / lenSq
						if t < -0.05 or t > 1.05 then
							return false
						end
						local proj = Vector2.new(a.X + ab.X * t, a.Z + ab.Y * t)
						return (Vector2.new(pt.X, pt.Z) - proj).Magnitude <= 4.5
					end

					for _, ch in ipairs(tiangFolder:GetChildren()) do
						if ch:IsA("BasePart") and string.sub(ch.Name, 1, 5) == "Kabel" then
							for _, nb in ipairs(neighbors) do
								if pointNearSegmentXZ(ch.Position, c43, nb.center) then
									ch:Destroy()
									break
								end
							end
						end
					end

					local function createSagWire(p1: Vector3, p2: Vector3, sag: number)
						for s = 0, 2 do
							local t0, t1 = s / 3, (s + 1) / 3
							local a = p1:Lerp(p2, t0) - Vector3.new(0, 4 * sag * t0 * (1 - t0), 0)
							local b = p1:Lerp(p2, t1) - Vector3.new(0, 4 * sag * t1 * (1 - t1), 0)
							local len = (b - a).Magnitude
							if len > 0.2 then
								local w = Instance.new("Part")
								w.Name = "KabelListrik"
								w.Size = Vector3.new(0.10, 0.10, len + 0.08)
								w.CFrame = CFrame.lookAt((a + b) * 0.5, b)
								w.Color = Color3.fromRGB(28, 30, 34)
								w.Material = Enum.Material.SmoothPlastic
								w.Anchored = true
								w.CanCollide = false
								w.CanQuery = false
								w.CanTouch = false
								w.TopSurface = Enum.SurfaceType.Smooth
								w.BottomSurface = Enum.SurfaceType.Smooth
								w.Parent = tiangFolder
								summary.pole43CablesRebuilt += 1
							end
						end
					end

					for _, nb in ipairs(neighbors) do
						local c1, c2 = nb.anchors[1], nb.anchors[2]
						if (anc43[1] - c2).Magnitude + (anc43[2] - c1).Magnitude < (anc43[1] - c1).Magnitude + (anc43[2] - c2).Magnitude then
							c1, c2 = c2, c1
						end
						createSagWire(anc43[1], c1, 1.55)
						createSagWire(anc43[2], c2, 1.85)
					end
				end
			end
		end
	end
end

-- =============================================================================
-- (b) WargaAmbient COLLISIONS, BRIDGE EDGE LANES, BU TINI & WARGA_01
-- =============================================================================
local wargaFolder = env:FindFirstChild("WargaAmbient")
if wargaFolder then
	for _, d in ipairs(wargaFolder:GetDescendants()) do
		if d:IsA("BasePart") then
			if d.CanCollide or d.CanTouch or d.CanQuery then
				summary.wargaPartsDisabled += 1
			end
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			if d.Name == "HumanoidRootPart" then
				d.Anchored = true
			end
		elseif d:IsA("Humanoid") then
			if d.EvaluateStateMachine then
				summary.wargaHumanoidsLocked += 1
			end
			d.EvaluateStateMachine = false
		end
	end

	local function adjustBridgeWaypoints(npcName: string, targetZ: number)
		local npc = wargaFolder:FindFirstChild(npcName)
		if not npc or not npc:IsA("Model") then
			return
		end
		local count = npc:GetAttribute("WaypointCount")
		if typeof(count) == "number" then
			for i = 1, math.floor(count) do
				local attrName = "Waypoint_" .. tostring(i)
				local wp = npc:GetAttribute(attrName)
				if typeof(wp) == "Vector3" and wp.X >= 225 and wp.X <= 278 then
					if math.abs(wp.Z - targetZ) > 0.01 then
						npc:SetAttribute(attrName, Vector3.new(wp.X, wp.Y, targetZ))
						summary.bridgeWaypointsFixed += 1
					end
				end
			end
		end
		local piv = npc:GetPivot()
		if piv.Position.X >= 225 and piv.Position.X <= 278 and math.abs(piv.Position.Z - targetZ) > 0.01 then
			npc:PivotTo(piv + Vector3.new(0, 0, targetZ - piv.Position.Z))
		end
	end

	adjustBridgeWaypoints("Warga_08_SeberangJembatanUtara_A", 56.4)
	adjustBridgeWaypoints("Warga_09_SeberangJembatanUtara_B", 47.6)
	adjustBridgeWaypoints("Warga_11_SeberangJembatanSelatan", -56.4)

	local function measureRigMinY(rig: Model): (boolean, number)
		local minY = math.huge
		local found = false
		for _, d in ipairs(rig:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Transparency < 0.95 then
				found = true
				local a = partWorldBounds(d)
				if a.Y < minY then
					minY = a.Y
				end
			end
		end
		return found, minY
	end

	local buTini = wargaFolder:FindFirstChild("Tokoh_45_BuTiniWarungKopi")
	if buTini and buTini:IsA("Model") then
		local okMin, rMinY = measureRigMinY(buTini)
		if okMin then
			local piv = buTini:GetPivot()
			local gY = raycastGroundY(55.8, 14.2, 12.0, buTini)
			local delta = Vector3.new(55.8 - piv.X, gY - rMinY, 14.2 - piv.Z)
			if delta.Magnitude > 0.01 then
				buTini:PivotTo(piv + delta)
			end
			if typeof(buTini:GetAttribute("FloorY")) == "number" then
				buTini:SetAttribute("FloorY", gY)
			end
			summary.buTiniGrounded = true
		end
	end

	local warga01 = wargaFolder:FindFirstChild("Warga_01_PejalanBundaranLoop")
	if warga01 and warga01:IsA("Model") then
		local okMin, rMinY = measureRigMinY(warga01)
		if okMin then
			local piv = warga01:GetPivot()
			local hipH = piv.Y - rMinY
			local wp1 = warga01:GetAttribute("Waypoint_1")
			local sampleX = if typeof(wp1) == "Vector3" then wp1.X else piv.X
			local sampleZ = if typeof(wp1) == "Vector3" then wp1.Z else piv.Z
			local gY = raycastGroundY(sampleX, sampleZ, 8.0, warga01)
			local targetY = gY + hipH
			if math.abs(piv.Y - targetY) > 0.005 then
				warga01:PivotTo(CFrame.new(piv.X, targetY, piv.Z) * piv.Rotation)
			end
			local count = warga01:GetAttribute("WaypointCount")
			if typeof(count) == "number" then
				for i = 1, math.floor(count) do
					local attrName = "Waypoint_" .. tostring(i)
					local wp = warga01:GetAttribute(attrName)
					if typeof(wp) == "Vector3" then
						local wpGround = raycastGroundY(wp.X, wp.Z, 8.0, warga01)
						warga01:SetAttribute(attrName, Vector3.new(wp.X, wpGround + hipH, wp.Z))
					end
				end
			end
			summary.warga01Grounded = true
		end
	end
end

-- =============================================================================
-- (c) WIDEN PLOT_1..6 FRONT WALK-IN CORRIDOR + REPLICATEDSTORAGE.ASSETS
-- =============================================================================
local QUEUE_LOCAL_OFFSETS: { Vector3 } = {
	Vector3.new(-15.6, 0.44, -13.6), -- QueueNode_01
	Vector3.new(-19.7, 0.44, -14.0), -- QueueNode_02
	Vector3.new(-11.5, 0.44, -14.0), -- QueueNode_03
	Vector3.new(-23.8, 0.44, -14.4), -- QueueNode_04
	Vector3.new(-15.6, 0.44, -18.6), -- QueueNode_05
	Vector3.new(-19.7, 0.44, -19.0), -- QueueNode_06
	Vector3.new(-11.5, 0.44, -19.0), -- QueueNode_07
	Vector3.new(-23.8, 0.44, -19.4), -- QueueNode_08
	Vector3.new(-15.6, 0.44, -23.6), -- QueueNode_09
	Vector3.new(-19.7, 0.44, -24.0), -- QueueNode_10
	Vector3.new(-11.5, 0.44, -24.0), -- QueueNode_11
	Vector3.new(-23.8, 0.44, -24.2), -- QueueNode_12
}

if plotsFolder then
	local minPair = math.huge
	local minVeh = math.huge

	for idx = 1, 6 do
		local plot = plotsFolder:FindFirstChild("Plot_" .. tostring(idx))
		local pg = plot and plot:FindFirstChild("PlotGround")
		if plot and plot:IsA("Model") and pg and pg:IsA("BasePart") then
			local originCf = pg.CFrame
			local counters = plot:FindFirstChild("Counters")
			local c1 = counters and counters:FindFirstChild("Counter_1")
			local c1Cust = c1 and c1:FindFirstChild("CustomerSpot")
			local lookTarget = if c1Cust and c1Cust:IsA("BasePart")
				then c1Cust.Position
				else originCf:PointToWorldSpace(Vector3.new(-16.5, 0.64, -4.5))

			local qFolder = plot:FindFirstChild("QueueNodes")
			if not qFolder then
				qFolder = Instance.new("Folder")
				qFolder.Name = "QueueNodes"
				qFolder.Parent = plot
			end

			local qParts: { BasePart } = {}
			for qIdx = 1, 12 do
				local qName = string.format("QueueNode_%02d", qIdx)
				local wpWorld = originCf:PointToWorldSpace(QUEUE_LOCAL_OFFSETS[qIdx])
				local flatTarget = Vector3.new(lookTarget.X, wpWorld.Y, lookTarget.Z)
				local qCf = if (flatTarget - wpWorld).Magnitude > 0.2
					then CFrame.lookAt(wpWorld, flatTarget)
					else (originCf * CFrame.new(QUEUE_LOCAL_OFFSETS[qIdx]))

				local existing = qFolder:FindFirstChild(qName)
				local qp: Part
				if existing and existing:IsA("Part") then
					qp = existing
				else
					if existing then
						existing:Destroy()
					end
					qp = Instance.new("Part")
					qp.Name = qName
					qp.Parent = qFolder
				end
				qp.Size = Vector3.new(2.0, 0.4, 2.0)
				qp.CFrame = qCf
				qp.Transparency = 1
				qp.Anchored = true
				qp.CanCollide = false
				qp.CanQuery = false
				qp.CanTouch = false
				qp.CastShadow = false
				table.insert(qParts, qp)
			end
			summary.plotsQueueFixed += 1

			local vehicles: { Vector3 } = {}
			local csp = plot:FindFirstChild("CreatorStoreProps")
			if csp then
				for _, vName in ipairs({ "MotorWargaParkir1", "SepedaTerasLoket" }) do
					local veh = csp:FindFirstChild(vName)
					if veh then
						local vOk, vMin, vMax = visibleBounds(veh)
						if vOk then
							table.insert(vehicles, (vMin + vMax) * 0.5)
						end
					end
				end
			end

			for a = 1, #qParts do
				for b = a + 1, #qParts do
					local d = Vector2.new(qParts[a].Position.X - qParts[b].Position.X, qParts[a].Position.Z - qParts[b].Position.Z).Magnitude
					if d < minPair then
						minPair = d
					end
				end
				for _, vc in ipairs(vehicles) do
					local vd = Vector2.new(qParts[a].Position.X - vc.X, qParts[a].Position.Z - vc.Z).Magnitude
					if vd < minVeh then
						minVeh = vd
					end
				end
			end

			-- Update SeatNode_01..08 orientation cleanly (row1 -> row2 front face, or CustomerSpot fallback)
			local seatNodes = plot:FindFirstChild("SeatNodes")
			if seatNodes then
				local s1 = seatNodes:FindFirstChild("SeatNode_01")
				local s4 = seatNodes:FindFirstChild("SeatNode_04")
				local s5 = seatNodes:FindFirstChild("SeatNode_05")
				local s8 = seatNodes:FindFirstChild("SeatNode_08")
				local seatDir = Vector3.zero
				if s1 and s1:IsA("BasePart") and s5 and s5:IsA("BasePart") then
					local r1 = if s4 and s4:IsA("BasePart") then (s1.Position + s4.Position) * 0.5 else s1.Position
					local r2 = if s8 and s8:IsA("BasePart") then (s5.Position + s8.Position) * 0.5 else s5.Position
					seatDir = Vector3.new(r2.X - r1.X, 0, r2.Z - r1.Z)
				end
				for sIdx = 1, 8 do
					local sn = seatNodes:FindFirstChild(string.format("SeatNode_%02d", sIdx))
					if sn and sn:IsA("BasePart") then
						local look = seatDir
						if look.Magnitude < 0.2 then
							look = Vector3.new(lookTarget.X - sn.Position.X, 0, lookTarget.Z - sn.Position.Z)
						end
						if look.Magnitude > 0.05 then
							sn.CFrame = CFrame.lookAt(sn.Position, sn.Position + look.Unit)
						end
						sn.Anchored = true
						sn.CanCollide = false
						sn.CanQuery = false
						sn.CanTouch = false
					end
				end
				summary.plotsSeatOriented += 1
			end
		end
	end

	summary.minQueuePairDist = if minPair < math.huge then round3(minPair) else 0
	summary.minQueueVehicleDist = if minVeh < math.huge then round3(minVeh) else 0
	assert(summary.minQueuePairDist >= 4.0, "QueueNode pairwise spacing < 4.0: " .. tostring(summary.minQueuePairDist))
	assert(summary.minQueueVehicleDist >= 4.6, "QueueNode vehicle clearance < 4.6: " .. tostring(summary.minQueueVehicleDist))
end

if assetsFolder then
	-- Seating CanCollide = false so upgraded benches never physically block players
	local seatingFolder = assetsFolder:FindFirstChild("Seating")
	if seatingFolder then
		for _, sName in ipairs({ "seating_1", "seating_2", "seating_3" }) do
			local mdl = seatingFolder:FindFirstChild(sName)
			if mdl then
				for _, d in ipairs(mdl:GetDescendants()) do
					if d:IsA("BasePart") then
						if d.CanCollide then
							summary.seatingPartsNoCollide += 1
						end
						d.CanCollide = false
						d.CanQuery = false
						d.CanTouch = false
						d.Anchored = true
					end
				end
			end
		end
	end

	-- AC.ac_3: align PurifierBody & PurifierRing/PurifierTop flush to floor (9.90 studs below SplitAC_A_Body)
	local acFolder = assetsFolder:FindFirstChild("AC")
	local ac3 = acFolder and acFolder:FindFirstChild("ac_3")
	if ac3 and ac3:IsA("Model") then
		local refPart = ac3.PrimaryPart or ac3:FindFirstChild("SplitAC_A_Body")
		local body = ac3:FindFirstChild("PurifierBody")
		if refPart and refPart:IsA("BasePart") and body and body:IsA("BasePart") then
			local bMin, bMax = partWorldBounds(body)
			local halfH = (bMax.Y - bMin.Y) * 0.5
			local targetCenterY = refPart.Position.Y - 9.90 + halfH
			local dy = targetCenterY - body.Position.Y
			if math.abs(dy) > 0.01 then
				for _, ch in ipairs(ac3:GetDescendants()) do
					if ch:IsA("BasePart") and string.sub(ch.Name, 1, 8) == "Purifier" then
						ch.CFrame = ch.CFrame + Vector3.new(0, dy, 0)
						summary.ac3PurifierPartsFixed += 1
					end
				end
			end
		end
	end

	-- Enforce Anchored = true on every BasePart in static asset folders
	for _, folderName in ipairs({ "Buildings", "Signs", "Computers", "Printers", "AC", "Seating", "Misc" }) do
		local sub = assetsFolder:FindFirstChild(folderName)
		if sub then
			for _, d in ipairs(sub:GetDescendants()) do
				if d:IsA("BasePart") then
					if not d.Anchored then
						d.Anchored = true
						summary.staticAssetPartsAnchored += 1
					end
				end
			end
		end
	end

	-- Customers & Employees: non-colliding massless limbs + WeldConstraint on unwelded accessory handles
	local R15_LIMBS: { [string]: boolean } = {
		HumanoidRootPart = true,
		Head = true,
		UpperTorso = true,
		LowerTorso = true,
		LeftUpperArm = true,
		LeftLowerArm = true,
		LeftHand = true,
		RightUpperArm = true,
		RightLowerArm = true,
		RightHand = true,
		LeftUpperLeg = true,
		LeftLowerLeg = true,
		LeftFoot = true,
		RightUpperLeg = true,
		RightLowerLeg = true,
		RightFoot = true,
	}

	local function hasRigJoint(part: BasePart): boolean
		for _, ch in ipairs(part:GetChildren()) do
			if (ch:IsA("Weld") or ch:IsA("Motor6D") or ch:IsA("WeldConstraint")) then
				local p0, p1 = ch.Part0, ch.Part1
				if p0 ~= nil and p1 ~= nil and p0 ~= p1 then
					return true
				end
			end
		end
		return false
	end

	for _, npcFolderName in ipairs({ "Customers", "Employees" }) do
		local npcFolder = assetsFolder:FindFirstChild(npcFolderName)
		if npcFolder then
			for _, rig in ipairs(npcFolder:GetChildren()) do
				if rig:IsA("Model") then
					local hrp = rig:FindFirstChild("HumanoidRootPart")
					local head = rig:FindFirstChild("Head")
					local ut = rig:FindFirstChild("UpperTorso")
					local hum = rig:FindFirstChildOfClass("Humanoid")
					if hum then
						hum.EvaluateStateMachine = false
						hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
						hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
					end

					local jointsInRig: { [BasePart]: boolean } = {}
					for _, desc in ipairs(rig:GetDescendants()) do
						if desc:IsA("Weld") or desc:IsA("Motor6D") or desc:IsA("WeldConstraint") then
							if desc.Part0 and desc.Part1 and desc.Part0 ~= desc.Part1 then
								jointsInRig[desc.Part0] = true
								jointsInRig[desc.Part1] = true
							end
						end
					end

					for _, d in ipairs(rig:GetDescendants()) do
						if d:IsA("BasePart") then
							d.CanCollide = false
							d.CanQuery = false
							d.CanTouch = false
							if d == hrp then
								d.Anchored = true
							else
								d.Anchored = false
								d.Massless = true
							end
							summary.npcAssetPartsUpdated += 1

							if not R15_LIMBS[d.Name] and not (jointsInRig[d] or hasRigJoint(d)) then
								local targetLimb: BasePart? = nil
								if head and head:IsA("BasePart") and ut and ut:IsA("BasePart") then
									local dHead = (d.Position - head.Position).Magnitude
									local dUt = (d.Position - ut.Position).Magnitude
									targetLimb = if dHead <= dUt then head else ut
								elseif head and head:IsA("BasePart") then
									targetLimb = head
								elseif ut and ut:IsA("BasePart") then
									targetLimb = ut
								elseif hrp and hrp:IsA("BasePart") then
									targetLimb = hrp
								end
								if targetLimb then
									local wc = Instance.new("WeldConstraint")
									wc.Name = "HardeningHandleWeld"
									wc.Part0 = targetLimb
									wc.Part1 = d
									wc.Parent = d
									summary.npcAssetHandlesWelded += 1
								end
							end
						end
					end
				end
			end
		end
	end
end

-- =============================================================================
-- (d) SCALE-BASED NpcNameplate (QuestNPCs & ExchangePoints)
-- =============================================================================
for _, folderName in ipairs({ "QuestNPCs", "ExchangePoints" }) do
	local folder = mapFolder:FindFirstChild(folderName)
	if folder then
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("BillboardGui") and d.Name == "NpcNameplate" then
				d.Size = UDim2.fromScale(3.1, 0.62)
				d.MaxDistance = 28
				d.AlwaysOnTop = false
				summary.nameplatesScaled += 1
			end
		end
	end
end

-- =============================================================================
-- VERIFY ZERO SCRIPTS IN WORLD / PLOTS / ASSETS / SERVERSTORAGE
-- =============================================================================
local strayList: { string } = {}
for _, root in ipairs({ mapFolder, plotsFolder, assetsFolder, ServerStorage }) do
	if root then
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				summary.strayScripts += 1
				table.insert(strayList, d:GetFullName())
			end
		end
	end
end
assert(summary.strayScripts == 0, "[fix_06] Found stray LuaSourceContainers: " .. table.concat(strayList, ", "))

local out = "FIX_06_HARDENING_OK=" .. HttpService:JSONEncode(summary)
print(out)
return out
