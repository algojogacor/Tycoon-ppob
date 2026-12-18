--!strict
-- Jalur kaki memakai koordinat PlotGround. Posisi portal sengaja tersedia juga
-- ketika model gerbang di ujung gang belum masuk radius streaming klien.
-- Untuk warga yang diajak dari halte/pasar/alun-alun/dermaga/sawah, server
-- menghitung jalur PathfindingService utuh menuju mulut gang plot (dengan
-- fallback graf trotoar & jembatan kampung bila titik awal di sela lapak sempit)
-- lalu menyambungkannya mulus ke jalur halaman-hingga-meja yang sudah teruji.

local PathfindingService = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")

local Customers = require(script.Parent.Config.CustomersConfig)
local Route = {}

local portals: { [string]: Vector3 } = {
	Plot_1 = Vector3.new(-18, 0.22, 155), -- Masjid
	Plot_2 = Vector3.new(18, 0.22, 155), -- Kenanga
	Plot_3 = Vector3.new(172, 0.22, -36.8), -- Sawah
	Plot_4 = Vector3.new(18, 0.22, -155), -- Mawar
	Plot_5 = Vector3.new(-18, 0.22, -155), -- Cempaka
	Plot_6 = Vector3.new(-172, 0.22, 36.8), -- Melati
}

local RIVER_X = 252.0
local BRIDGES: { { z: number, westX: number, eastX: number, peakY: number } } = {
	{ z = 52.0, westX = 235.0, eastX = 269.0, peakY = 2.78 },
	{ z = -52.0, westX = 235.0, eastX = 269.0, peakY = 2.78 },
	{ z = -190.0, westX = 235.0, eastX = 269.0, peakY = 2.58 },
}

-- Graf pejalan kaki trotoar/jalan kampung (fallback deterministik bila navmesh terhalang perabot lapak).
type GraphNode = { id: string, p: Vector3 }
local KAMPUNG_NODES: { GraphNode } = {
	-- Lingkar luar Alun-Alun & Bundaran
	{ id = "alun_nw", p = Vector3.new(-13.5, 0.28, 40.5) },
	{ id = "alun_ne", p = Vector3.new(13.5, 0.28, 40.5) },
	{ id = "alun_en", p = Vector3.new(40.5, 0.28, 18.0) },
	{ id = "alun_halte", p = Vector3.new(28.5, 0.28, 30.5) },
	{ id = "alun_es", p = Vector3.new(40.5, 0.28, -18.0) },
	{ id = "alun_se", p = Vector3.new(13.5, 0.28, -40.5) },
	{ id = "alun_sw", p = Vector3.new(-13.5, 0.28, -40.5) },
	{ id = "alun_ws", p = Vector3.new(-40.5, 0.28, -18.0) },
	{ id = "alun_wn", p = Vector3.new(-40.5, 0.28, 18.0) },
	-- Koridor Utara-Selatan (X = ±13.5)
	{ id = "ns_nw_64", p = Vector3.new(-13.5, 0.28, 63.5) },
	{ id = "ns_ne_64", p = Vector3.new(13.5, 0.28, 63.5) },
	{ id = "ns_nw_155", p = Vector3.new(-14.0, 0.24, 155.0) },
	{ id = "ns_ne_155", p = Vector3.new(14.0, 0.24, 155.0) },
	{ id = "ns_sw_64", p = Vector3.new(-13.5, 0.28, -63.5) },
	{ id = "ns_se_64", p = Vector3.new(13.5, 0.28, -63.5) },
	{ id = "ns_sw_155", p = Vector3.new(-14.0, 0.24, -155.0) },
	{ id = "ns_se_155", p = Vector3.new(14.0, 0.24, -155.0) },
	-- Koridor Timur (Bank, Pasar, Gg. Sawah, Dermaga, 3 Jembatan)
	{ id = "ew_u_bank", p = Vector3.new(54.0, 0.28, 63.5) },
	{ id = "ew_u_pasar", p = Vector3.new(115.0, 0.28, 63.5) },
	{ id = "pasar_plaza", p = Vector3.new(115.0, 0.24, 96.0) },
	{ id = "ew_u_sawah", p = Vector3.new(172.0, 0.26, 63.5) },
	{ id = "sawah_mid", p = Vector3.new(172.0, 0.24, 0.0) },
	{ id = "sawah_p3", p = Vector3.new(172.0, 0.22, -36.8) },
	{ id = "ew_s_warung", p = Vector3.new(54.0, 0.28, -39.5) },
	{ id = "ew_s_sawah", p = Vector3.new(172.0, 0.26, -63.5) },
	{ id = "sawah_south", p = Vector3.new(172.0, 0.24, -190.0) },
	{ id = "dermaga_w", p = Vector3.new(230.0, 0.30, 12.0) },
	{ id = "br_n_w", p = Vector3.new(235.0, 0.32, 52.0) },
	{ id = "br_n_top", p = Vector3.new(252.0, 2.78, 52.0) },
	{ id = "br_n_e", p = Vector3.new(269.0, 0.35, 52.0) },
	{ id = "br_s_w", p = Vector3.new(235.0, 0.32, -52.0) },
	{ id = "br_s_top", p = Vector3.new(252.0, 2.78, -52.0) },
	{ id = "br_s_e", p = Vector3.new(269.0, 0.35, -52.0) },
	{ id = "br_k_w", p = Vector3.new(235.0, 0.30, -190.0) },
	{ id = "br_k_top", p = Vector3.new(252.0, 2.58, -190.0) },
	{ id = "br_k_e", p = Vector3.new(269.0, 0.35, -190.0) },
	-- Koridor Barat (Gg. Melati, Musholla, Lapangan Tenis, Balai Desa)
	{ id = "ew_u_west1", p = Vector3.new(-95.0, 0.28, 63.5) },
	{ id = "ew_u_melati", p = Vector3.new(-172.0, 0.26, 63.5) },
	{ id = "melati_p6", p = Vector3.new(-172.0, 0.22, 36.8) },
	{ id = "melati_mid", p = Vector3.new(-172.0, 0.24, 0.0) },
	{ id = "ew_s_melati", p = Vector3.new(-172.0, 0.26, -40.5) },
	{ id = "ew_u_tenis", p = Vector3.new(-228.0, 0.28, 63.5) },
}

local KAMPUNG_EDGES: { { string } } = {
	{ "alun_nw", "alun_ne" },
	{ "alun_ne", "alun_halte" },
	{ "alun_halte", "alun_en" },
	{ "alun_en", "alun_es" },
	{ "alun_es", "alun_se" },
	{ "alun_se", "alun_sw" },
	{ "alun_sw", "alun_ws" },
	{ "alun_ws", "alun_wn" },
	{ "alun_wn", "alun_nw" },
	{ "alun_nw", "ns_nw_64" },
	{ "alun_ne", "ns_ne_64" },
	{ "ns_nw_64", "ns_ne_64" },
	{ "ns_nw_64", "ns_nw_155" },
	{ "ns_ne_64", "ns_ne_155" },
	{ "ns_nw_155", "ns_ne_155" },
	{ "alun_sw", "ns_sw_64" },
	{ "alun_se", "ns_se_64" },
	{ "ns_sw_64", "ns_se_64" },
	{ "ns_sw_64", "ns_sw_155" },
	{ "ns_se_64", "ns_se_155" },
	{ "ns_sw_155", "ns_se_155" },
	{ "ns_ne_64", "ew_u_bank" },
	{ "alun_halte", "ew_u_bank" },
	{ "ew_u_bank", "ew_u_pasar" },
	{ "ew_u_pasar", "pasar_plaza" },
	{ "ew_u_pasar", "ew_u_sawah" },
	{ "ew_u_sawah", "sawah_mid" },
	{ "sawah_mid", "sawah_p3" },
	{ "sawah_p3", "ew_s_sawah" },
	{ "alun_es", "ew_s_warung" },
	{ "ns_se_64", "ew_s_warung" },
	{ "ew_s_warung", "ew_s_sawah" },
	{ "ew_s_sawah", "sawah_south" },
	{ "ew_u_sawah", "br_n_w" },
	{ "br_n_w", "dermaga_w" },
	{ "dermaga_w", "br_s_w" },
	{ "ew_s_sawah", "br_s_w" },
	{ "sawah_south", "br_k_w" },
	{ "br_n_w", "br_n_top" },
	{ "br_n_top", "br_n_e" },
	{ "br_s_w", "br_s_top" },
	{ "br_s_top", "br_s_e" },
	{ "br_k_w", "br_k_top" },
	{ "br_k_top", "br_k_e" },
	{ "br_n_e", "br_s_e" },
	{ "br_s_e", "br_k_e" },
	{ "ns_nw_64", "ew_u_west1" },
	{ "ew_u_west1", "ew_u_melati" },
	{ "ew_u_melati", "ew_u_tenis" },
	{ "ew_u_melati", "melati_p6" },
	{ "melati_p6", "melati_mid" },
	{ "melati_mid", "ew_s_melati" },
	{ "ew_s_melati", "ns_sw_64" },
	{ "alun_ws", "ew_s_melati" },
}

local nodeIndexById: { [string]: number } = {}
local adjacency: { [number]: { { to: number, cost: number } } } = {}
for idx, n in ipairs(KAMPUNG_NODES) do
	nodeIndexById[n.id] = idx
	adjacency[idx] = {}
end
for _, edge in ipairs(KAMPUNG_EDGES) do
	local a = nodeIndexById[edge[1]]
	local b = nodeIndexById[edge[2]]
	if a and b then
		local d = (KAMPUNG_NODES[a].p - KAMPUNG_NODES[b].p).Magnitude
		table.insert(adjacency[a], { to = b, cost = d })
		table.insert(adjacency[b], { to = a, cost = d })
	end
end

local function basis(plot: Model): CFrame
	local ground = plot:FindFirstChild("PlotGround")
	return if ground and ground:IsA("BasePart") then ground.CFrame else plot:GetPivot()
end

function Route.gate(plot: Model): Vector3
	local cf = basis(plot)
	local portal = portals[plot.Name]
	-- A compact fallback map may have the same Plot_N name.
	if portal and (cf.Position - portal).Magnitude < 75 then
		return portal
	end
	return cf:PointToWorldSpace(Vector3.new(36, 0, -35))
end

local function roundBends(path: { Vector3 }): { Vector3 }
	if #path <= 2 then
		return path
	end
	local result = { path[1] }
	for i = 2, #path - 1 do
		local at = path[i]
		local incoming, outgoing = path[i - 1] - at, path[i + 1] - at
		if incoming.Magnitude < 0.05 or outgoing.Magnitude < 0.05 then
			continue
		end
		local radius = math.min(3, incoming.Magnitude * 0.39, outgoing.Magnitude * 0.39)
		if radius > 0.3 and incoming.Unit:Dot(outgoing.Unit) > -0.985 then
			local a, b = at + incoming.Unit * radius, at + outgoing.Unit * radius
			for j = 0, 4 do
				local t = j * 0.25
				table.insert(result, a:Lerp(at, t):Lerp(at:Lerp(b, t), t))
			end
		else
			table.insert(result, at)
		end
	end
	table.insert(result, path[#path])
	return result
end

local function compactWaypoints(raw: { Vector3 }, hip: number): { Vector3 }
	local out: { Vector3 } = {}
	for _, pt in ipairs(raw) do
		local lifted = Vector3.new(pt.X, pt.Y + hip, pt.Z)
		if #out == 0 then
			table.insert(out, lifted)
		else
			local prev = out[#out]
			local dx = lifted.X - prev.X
			local dz = lifted.Z - prev.Z
			if math.sqrt(dx * dx + dz * dz) >= 0.45 then
				table.insert(out, lifted)
			end
		end
	end
	if #out == 1 and #raw >= 2 then
		local last = raw[#raw]
		table.insert(out, Vector3.new(last.X, last.Y + hip, last.Z))
	end
	return out
end

-- First point and last point included. Separate lanes stop returning customers
-- walking straight through newcomers. The outer leg turns along the sidewalk.
function Route.journey(plot: Model, spot: Vector3, id: string, outbound: boolean, hip: number): { Vector3 }
	local cf = basis(plot)
	local gate = cf:PointToObjectSpace(Route.gate(plot))
	local target = cf:PointToObjectSpace(spot)
	local side = math.sign(gate.X)
	local lane = if outbound then -1.55 else 1.55
	local serial = tonumber(string.match(id, "%d+$")) or 0
	local offset = ((serial % 5) - 2) * 0.19
	local laneZ = gate.Z + lane + offset
	local wing = target.X >= 7
	local entrance = if wing
		then (if outbound then 12 else 15)
		elseif target.Z > -12.5 then (if outbound then -18.3 else -14)
		else math.clamp(target.X, -22, 18)
	local points: { Vector3 } = {}
	local function add(x: number, z: number, y: number)
		table.insert(points, cf:PointToWorldSpace(Vector3.new(x, y + hip, z)))
	end
	local cornerX = gate.X + side * 6.1
	add(cornerX, laneZ + math.sign(lane) * 8.2, 0)
	add(cornerX, laneZ, 0)
	add(gate.X, laneZ, 0)
	add(entrance + offset, laneZ, 0)
	add(entrance + offset, -27.3, 0.2)
	if wing then
		add(entrance, -13.8, 0.3)
		if target.Z > 5 then
			-- The gap to the left of the second desk is narrow.
			add(if outbound then 11.1 else 13.45, -9, 0.5)
			add(if outbound then 11.1 else 13.45, 5.7, 0.5)
		else
			add(entrance, -9.6, 0.5)
		end
	elseif target.Z > -12.5 then
		add(entrance, -12.7, 0.2)
	end
	table.insert(points, spot)
	if outbound then
		for i = 1, math.floor(#points / 2) do
			local j = #points + 1 - i
			points[i], points[j] = points[j], points[i]
		end
	end
	return roundBends(points)
end

function Route.pathDuration(path: { Vector3 }): number
	if #path < 2 then
		return 1.2
	end
	local length = 0
	for i = 2, #path do
		local d = path[i] - path[i - 1]
		length += math.sqrt(d.X * d.X + d.Z * d.Z)
	end
	return length / Customers.WalkSpeedStudsPerSec + 0.35
end

-- Timers and visual travel are derived from the exact same planar polyline.
function Route.arrival(plot: Model?, target: BasePart?, customerId: string): number
	if not (plot and target) then
		return 2
	end
	local path = Route.journey(plot, target.Position, customerId, false, 0)
	return Route.pathDuration(path)
end

local groundRayParams = RaycastParams.new()
groundRayParams.RespectCanCollide = true
groundRayParams.IgnoreWater = true

local function sampleGroundY(x: number, z: number, hintY: number): number
	local map = Workspace:FindFirstChild("Map")
	local plots = Workspace:FindFirstChild("Plots")
	if map and plots then
		groundRayParams.FilterType = Enum.RaycastFilterType.Include
		groundRayParams.FilterDescendantsInstances = { map, plots }
	end
	local hit = Workspace:Raycast(Vector3.new(x, hintY + 3.2, z), Vector3.new(0, -6.5, 0), groundRayParams)
	if hit and hit.Instance and hit.Instance.Transparency < 0.98 and hit.Normal.Y > 0.68 then
		return hit.Position.Y
	end
	return math.clamp(hintY, 0.18, 3.2)
end

local function nearestGraphNode(pos: Vector3, sameRiverSide: boolean): number
	local posEast = pos.X > RIVER_X
	local bestIdx = 1
	local bestDist = math.huge
	for idx, n in ipairs(KAMPUNG_NODES) do
		local nodeEast = n.p.X > (RIVER_X + 2)
		if sameRiverSide and (posEast ~= nodeEast) and math.abs(n.p.X - RIVER_X) > 4 then
			continue
		end
		local d = (Vector3.new(n.p.X, 0, n.p.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
		if d < bestDist then
			bestDist = d
			bestIdx = idx
		end
	end
	return bestIdx
end

local function graphShortestPath(fromPos: Vector3, toPos: Vector3): { Vector3 }
	local startIdx = nearestGraphNode(fromPos, true)
	local goalIdx = nearestGraphNode(toPos, true)
	local count = #KAMPUNG_NODES
	local dist: { [number]: number } = {}
	local prev: { [number]: number? } = {}
	local visited: { [number]: boolean } = {}
	for i = 1, count do
		dist[i] = math.huge
	end
	dist[startIdx] = 0

	for _ = 1, count do
		local u: number? = nil
		local best = math.huge
		for i = 1, count do
			if not visited[i] and dist[i] < best then
				best = dist[i]
				u = i
			end
		end
		if not u or u == goalIdx then
			break
		end
		visited[u] = true
		for _, edge in ipairs(adjacency[u]) do
			local alt = dist[u] + edge.cost
			if alt < dist[edge.to] then
				dist[edge.to] = alt
				prev[edge.to] = u
			end
		end
	end

	local chain: { number } = {}
	local cur: number? = goalIdx
	while cur ~= nil do
		table.insert(chain, 1, cur)
		if cur == startIdx then
			break
		end
		cur = prev[cur]
	end

	local pts: { Vector3 } = { fromPos }
	for _, idx in ipairs(chain) do
		table.insert(pts, KAMPUNG_NODES[idx].p)
	end
	table.insert(pts, toPos)
	return pts
end

local function computeNavLeg(fromPos: Vector3, toPos: Vector3): { Vector3 }?
	local flatGap = Vector2.new(toPos.X - fromPos.X, toPos.Z - fromPos.Z).Magnitude
	if flatGap < 2.2 then
		return { fromPos, toPos }
	end

	local pathObj = PathfindingService:CreatePath({
		AgentRadius = 1.35,
		AgentHeight = 5.0,
		AgentCanJump = false,
		WaypointSpacing = 5.5,
		Costs = {
			Brick = 1.0,
			Cobblestone = 1.0,
			WoodPlanks = 1.0,
			Concrete = 1.1,
			Asphalt = 1.35,
			Grass = 14.0,
			Slate = 60.0,
			Rock = 60.0,
		},
	})

	-- Coba titik asal langsung, lalu 4 geseran kecil bila NPC berdiri terlalu rapat dengan meja/bangku lapak.
	local toGoalDir = Vector3.new(toPos.X - fromPos.X, 0, toPos.Z - fromPos.Z)
	local unitDir = if toGoalDir.Magnitude > 0.05 then toGoalDir.Unit else Vector3.zAxis
	local sideDir = Vector3.new(-unitDir.Z, 0, unitDir.X)
	local candidates = {
		fromPos,
		fromPos + unitDir * 2.6,
		fromPos + sideDir * 2.8,
		fromPos - sideDir * 2.8,
		fromPos - unitDir * 2.4,
	}

	for idx, startCandidate in ipairs(candidates) do
		local snappedStart = if idx == 1
			then startCandidate
			else Vector3.new(
				startCandidate.X,
				sampleGroundY(startCandidate.X, startCandidate.Z, fromPos.Y),
				startCandidate.Z
			)
		local ok = pcall(function()
			pathObj:ComputeAsync(snappedStart, toPos)
		end)
		if ok and pathObj.Status == Enum.PathStatus.Success then
			local wps = pathObj:GetWaypoints()
			if #wps >= 2 then
				local out: { Vector3 } = { fromPos }
				for _, wp in ipairs(wps) do
					-- Tolak jalur yang turun ke dasar sungai (X ~ 252, Y < 0.15)
					if math.abs(wp.Position.X - RIVER_X) < 10.5 and wp.Position.Y < 0.45 then
						out = {}
						break
					end
					table.insert(out, wp.Position)
				end
				if #out >= 2 then
					table.insert(out, toPos)
					return out
				end
			end
		end
	end
	return nil
end

-- Menghitung jalur berjalan kontinu dari titik percakapan warga di kampung menuju
-- meja kasir / antrean plot tanpa teleport ke ujung gang.
function Route.fromConversation(
	plot: Model,
	originWorld: Vector3,
	spotWorld: Vector3,
	id: string,
	hip: number
): { Vector3 }
	local t0 = os.clock()
	local interior = Route.journey(plot, spotWorld, id, false, 0)
	local gatePos = Route.gate(plot)
	local groundOriginY = sampleGroundY(originWorld.X, originWorld.Z, math.clamp(originWorld.Y - 2.6, 0.22, 3.0))
	local startGround = Vector3.new(originWorld.X, groundOriginY, originWorld.Z)

	-- Jika warga disapa tepat di sekitar mulut gang / teras plot sendiri, langsung sambung ke jalur gang->halaman.
	local distToGate = Vector2.new(startGround.X - gatePos.X, startGround.Z - gatePos.Z).Magnitude
	if distToGate <= 11.0 then
		local direct: { Vector3 } = { startGround }
		for i = 3, #interior do
			table.insert(direct, interior[i])
		end
		return compactWaypoints(roundBends(direct), hip)
	end

	local entryGoal = interior[1] or gatePos
	local exterior: { Vector3 } = { startGround }
	local cursor = startGround

	-- Jika mulai dari atas Dermaga Pemancing Kayu (+238, +12), turun dulu lewat tangga dermaga.
	if cursor.X >= 232.0 and cursor.X <= 245.0 and math.abs(cursor.Z - 12.0) <= 7.5 then
		local pierExit = Vector3.new(229.8, 0.28, 12.0)
		table.insert(exterior, pierExit)
		cursor = pierExit
	end

	-- Jika menyeberangi Sungai Kampung (X = 252), arahkan lewat salah satu dari 3 jembatan terdekat.
	local crossesRiver = (cursor.X > RIVER_X and entryGoal.X < RIVER_X)
		or (cursor.X < RIVER_X and entryGoal.X > RIVER_X)

	if crossesRiver then
		local bestBridge = BRIDGES[1]
		local bestCost = math.huge
		for _, br in ipairs(BRIDGES) do
			local bMid = Vector3.new(RIVER_X, br.peakY, br.z)
			local c = (cursor - bMid).Magnitude + (bMid - entryGoal).Magnitude
			if c < bestCost then
				bestCost = c
				bestBridge = br
			end
		end
		local fromEast = cursor.X > RIVER_X
		local bridgeIn = Vector3.new(if fromEast then bestBridge.eastX else bestBridge.westX, 0.34, bestBridge.z)
		local bridgeTop = Vector3.new(RIVER_X, bestBridge.peakY, bestBridge.z)
		local bridgeOut = Vector3.new(if fromEast then bestBridge.westX else bestBridge.eastX, 0.34, bestBridge.z)

		local leg1 = computeNavLeg(cursor, bridgeIn) or graphShortestPath(cursor, bridgeIn)
		for i = 2, #leg1 do
			table.insert(exterior, leg1[i])
		end
		table.insert(exterior, bridgeTop)
		table.insert(exterior, bridgeOut)

		local leg2: { Vector3 }
		if (os.clock() - t0) < 0.045 then
			leg2 = computeNavLeg(bridgeOut, entryGoal) or graphShortestPath(bridgeOut, entryGoal)
		else
			leg2 = graphShortestPath(bridgeOut, entryGoal)
		end
		for i = 2, #leg2 do
			table.insert(exterior, leg2[i])
		end
	else
		local navLeg = computeNavLeg(cursor, entryGoal)
		local chosen = navLeg or graphShortestPath(cursor, entryGoal)
		for i = 2, #chosen do
			table.insert(exterior, chosen[i])
		end
	end

	local smoothedExterior = roundBends(compactWaypoints(exterior, 0))
	for i = 2, #interior do
		table.insert(smoothedExterior, interior[i])
	end
	return compactWaypoints(smoothedExterior, hip)
end

return Route
