--!strict
-- KampungWeather.luau
-- Jam, warna langit dan pencahayaan dasar dari WorldCycleService.
-- Pantulan jalan basah 4-lapis ramah HP (aspal/paving/halaman basah bertekstur tanpa ubah fisika,
-- pool genangan mengilap di dekat kamera, pita pantulan anisotropik Beam bertepi lembut dari lampu/jendela/plang,
-- rintik hujan jelas di still & gerak tanpa overdraw berlebih, serta kualitas adaptif 3-tier).

local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Weather = {}
local rgb = Color3.fromRGB
local v = Vector3.new
local grade = Instance.new("ColorCorrectionEffect")
local atmosphere: Atmosphere? = nil
local sky: Sky? = nil
local clearSky = true
local baseDensity, baseGlare = 0.125, 0.12
local baseSpecular = Lighting.EnvironmentSpecularScale
local baseDiffuse = Lighting.EnvironmentDiffuseScale
local wetAsphaltVariant = ""
local wetCobbleVariant = ""
local enabled = true
local rain = 0
local wet = 0
local appliedRoadWet = -1
local hour = 9.4
local currentTier = 2

type Pane = { color: Color3, alpha: number, lit: boolean, shift: number }
type Lamp = { fixture: Attachment, light: SpotLight, color: Color3, score: number }
type Road = {
	color: Color3,
	reflectance: number,
	material: Enum.Material,
	variant: string,
	isCylinder: boolean,
	isCourtyard: boolean,
	cf: CFrame,
	pos: Vector3,
	topY: number,
	hx: number,
	hz: number,
	innerR: number,
	outerR: number,
	spanRadius: number,
}
type PuddleSlot = {
	road: BasePart,
	cf: CFrame,
	pos: Vector3,
	sx: number,
	sz: number,
	score: number,
}
type GlowSource = {
	key: Instance,
	part: BasePart?,
	light: Light?,
	pos: Vector3,
	color: Color3,
	weight: number,
	alwaysLit: boolean,
}
type Ribbon = {
	a0: Attachment,
	a1: Attachment,
	beam: Beam,
}
type CandidateStreak = {
	p0: Vector3,
	p1: Vector3,
	color: Color3,
	alpha: number,
	width: number,
	score: number,
}
type Cell = {
	cloud: Part,
	drops: ParticleEmitter,
	lastPos: Vector3,
}

local windows: { [BasePart]: Pane } = {}
local lamps: { [BasePart]: Lamp } = {}
local nearest: { BasePart } = {}
local roads: { [BasePart]: Road } = {}
local puddleSlotsByRoad: { [BasePart]: { PuddleSlot } } = {}
local allPuddleSlots: { PuddleSlot } = {}
local nearbyPuddles: { PuddleSlot } = {}
local glowSources: { [Instance]: GlowSource } = {}
local puddlePool: { Part } = {}
local ribbonPool: { Ribbon } = {}
local streakCandidates: { CandidateStreak } = {}
local cells: { Cell } = {}
local fxFolder: Folder? = nil
local lastReflectCamPos = v(0, -9999, 0)
local lastReflectCamLook = v(0, 0, 1)
local lastReflectAt = 0
local lastReflectTier = -1
local lastReflectWet = -1

-- Raycast ringan O(log N): Exclude hanya karakter lokal + RespectCanCollide = true
-- (tanpa pernah menyalin 59.000 instance Map/Plots ke FilterDescendantsInstances!).
local shelterRayParams = RaycastParams.new()
shelterRayParams.FilterType = Enum.RaycastFilterType.Exclude
shelterRayParams.RespectCanCollide = true
shelterRayParams.IgnoreWater = true
local trackedCharForRay: Model? = nil

local function refreshRayFilter()
	local lp = Players.LocalPlayer
	local char = if lp then lp.Character else nil
	if char ~= trackedCharForRay then
		trackedCharForRay = char
		if char then
			shelterRayParams.FilterDescendantsInstances = { char }
		else
			shelterRayParams.FilterDescendantsInstances = {}
		end
	end
end

local RAIN_OFFSETS: { { Vector2 } } = {
	[1] = { Vector2.new(0, 10.5), Vector2.new(0, 21.5) },
	[2] = { Vector2.new(-5.2, 10.5), Vector2.new(5.2, 10.5), Vector2.new(0, 21.5) },
	[3] = { Vector2.new(-5.5, 10.5), Vector2.new(5.5, 10.5), Vector2.new(-6.5, 21.5), Vector2.new(6.5, 21.5) },
}

local TIER_CONFIG = {
	[1] = { lampRadius = 90, maxLamps = 2, puddleRadius = 56, maxPuddles = 4, beamRadius = 68, maxBeams = 5, interval = 0.12, rainCells = 2, rainRate = 42 },
	[2] = { lampRadius = 110, maxLamps = 3, puddleRadius = 78, maxPuddles = 8, beamRadius = 94, maxBeams = 10, interval = 0.065, rainCells = 3, rainRate = 48 },
	[3] = { lampRadius = 148, maxLamps = 5, puddleRadius = 112, maxPuddles = 14, beamRadius = 136, maxBeams = 16, interval = 0.033, rainCells = 4, rainRate = 68 },
}

local function ensureFxFolder(): Folder
	local existing = fxFolder
	if existing and existing.Parent == Workspace then
		return existing
	end
	local found = Workspace:FindFirstChild("EfekJalanBasah")
	if found and found:IsA("Folder") then
		fxFolder = found
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = "EfekJalanBasah"
	folder.Parent = Workspace
	fxFolder = folder
	return folder
end

local function ramp(value: number, low: number, high: number): number
	local t = math.clamp((value - low) / (high - low), 0, 1)
	return t * t * (3 - 2 * t)
end

local function shower(startHour: number, endHour: number, duration: number): number
	return ramp(hour, startHour, startHour + 0.19) * (1 - ramp(hour, endHour - 0.19, endHour + duration))
end

local function lightWindow(p: BasePart, pane: Pane)
	local lit = enabled and (hour >= 17.45 + pane.shift or hour < 5.65 + pane.shift)
	if pane.shift > 0.29 and (hour >= 23 or hour < 4.8) then
		lit = false
	end
	if lit == pane.lit then
		return
	end
	pane.lit = lit
	p.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
	p.Color = if lit then rgb(230, 157, 83):Lerp(rgb(248, 200, 135), pane.shift * 2) else pane.color
	p.Transparency = if lit then 0.12 else pane.alpha
end

-- PENTING: Jangan pernah menyentuh CustomPhysicalProperties pada slab jalan CanCollide = true
-- karena menginvalidasi manifold kontak fisika ratusan Humanoid!
local function wetRoad(p: BasePart, road: Road)
	if wet > 0.01 then
		local variantName = if road.material == Enum.Material.Asphalt
			then wetAsphaltVariant
			elseif road.material == Enum.Material.Cobblestone then wetCobbleVariant
			else ""
		if p.Material ~= road.material then
			p.Material = road.material
		end
		if variantName ~= "" and p.MaterialVariant ~= variantName then
			pcall(function()
				p.MaterialVariant = variantName
			end)
		end
		local wetTint = if road.material == Enum.Material.Asphalt
			then rgb(16, 21, 29)
			elseif road.material == Enum.Material.Cobblestone then rgb(25, 31, 40)
			else rgb(32, 38, 48)
		local darken = if road.isCourtyard
			then 0.44
			elseif road.material == Enum.Material.Asphalt then 0.60
			else 0.52
		local targetReflect = if road.isCourtyard then 0.12 else 0.155
		p.Color = road.color:Lerp(wetTint, darken * wet)
		p.Reflectance = road.reflectance + (targetReflect - road.reflectance) * wet
	else
		if p.Material ~= road.material then
			p.Material = road.material
		end
		if p.MaterialVariant ~= road.variant then
			pcall(function()
				p.MaterialVariant = road.variant
			end)
		end
		p.Color = road.color
		p.Reflectance = road.reflectance
	end
end

local function rebuildPuddleSlotList()
	table.clear(allPuddleSlots)
	for _, list in puddleSlotsByRoad do
		for _, slot in list do
			table.insert(allPuddleSlots, slot)
		end
	end
end

local function buildPuddleSlotsForRoad(p: BasePart, road: Road)
	local slots: { PuddleSlot } = {}
	if road.isCylinder then
		if road.outerR > road.innerR + 3 then
			for i = 0, 11 do
				local a = i * (math.pi * 2 / 12) + 0.21 * math.sin(i * 2.7)
				local r = road.innerR + 3.2 + ((i * 7) % 5) * ((road.outerR - road.innerR - 6.0) / 4)
				local wx = road.pos.X + math.cos(a) * r
				local wz = road.pos.Z + math.sin(a) * r
				local yaw = -a + (if i % 2 == 0 then 0.18 else -0.16)
				local sx = 4.2 + (i % 3) * 1.25
				local sz = 5.6 + ((i + 1) % 3) * 1.45
				local pos = v(wx, road.topY + 0.012, wz)
				table.insert(slots, {
					road = p,
					cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0),
					pos = pos,
					sx = sx,
					sz = sz,
					score = 0,
				})
			end
		end
	elseif road.isCourtyard then
		-- Hanya halaman parkir depan loket yang terbuka di bawah langit (tidak masuk ke bawah atap ruko).
		for i = 1, 3 do
			local lx = (i - 2) * 16.5 + (if i == 2 then -2.5 else 1.5)
			local lz = (if i % 2 == 0 then -1.4 else 1.6)
			local worldPos = road.cf:PointToWorldSpace(v(lx, 0, lz))
			worldPos = v(worldPos.X, road.topY + 0.012, worldPos.Z)
			local sx = 4.6 + (i % 2) * 1.4
			local sz = 3.6 + ((i + 1) % 2) * 1.1
			table.insert(slots, {
				road = p,
				cf = (road.cf - road.cf.Position + worldPos) * CFrame.Angles(0, i * 0.42, 0),
				pos = worldPos,
				sx = sx,
				sz = sz,
				score = 0,
			})
		end
	else
		local alongX = road.hx >= road.hz
		local longHalf = if alongX then road.hx else road.hz
		local shortHalf = if alongX then road.hz else road.hx
		if shortHalf >= 2.6 and longHalf >= 6.0 then
			local step = 14.5
			local count = math.clamp(math.floor((longHalf * 2 - 6) / step), 1, 24)
			for i = 1, count do
				local frac = (i - 0.5) / count - 0.5
				local longCoord = frac * (longHalf * 2 - 7)
				local n1 = math.noise(road.pos.X * 0.07 + i * 0.63, road.pos.Z * 0.07 - i * 0.41, 0.35)
				local sideSign = if i % 2 == 0 then 1 else -1
				local laneBand = math.clamp(shortHalf * (0.34 + 0.24 * math.abs(n1)), 1.0, math.max(1.1, shortHalf - 1.45))
				local shortCoord = sideSign * laneBand
				local lx = if alongX then longCoord else shortCoord
				local lz = if alongX then shortCoord else longCoord
				local worldPos = road.cf:PointToWorldSpace(v(lx, 0, lz))
				worldPos = v(worldPos.X, road.topY + 0.012, worldPos.Z)
				local yawJitter = n1 * 0.35 + (if alongX then math.pi * 0.5 else 0)
				local widthCap = math.max(2.0, (shortHalf - math.abs(shortCoord) - 0.25) * 2)
				local sx = math.min(widthCap, 2.9 + ((i * 5) % 4) * 0.72)
				local sz = 5.0 + ((i * 3) % 4) * 1.35
				table.insert(slots, {
					road = p,
					cf = (road.cf - road.cf.Position + worldPos) * CFrame.Angles(0, yawJitter, 0),
					pos = worldPos,
					sx = sx,
					sz = sz,
					score = 0,
				})
			end
		end
	end
	puddleSlotsByRoad[p] = slots
	rebuildPuddleSlotList()
end

local function lampAt(p: BasePart): Lamp
	local mount = Instance.new("Attachment")
	mount.Name = "SorotKeJalan"
	mount.CFrame = p.CFrame:ToObjectSpace(CFrame.lookAt(p.Position, p.Position - Vector3.yAxis, Vector3.zAxis))
	mount.Parent = p
	local light = Instance.new("SpotLight")
	light.Name = "SorotJalan"
	light.Face = Enum.NormalId.Front
	light.Angle = 78
	light.Range = math.clamp(p.Position.Y + 22, 28, 52)
	light.Brightness = 2.15
	light.Color = rgb(255, 197, 111)
	light.Shadows = false
	light.Enabled = false
	light.Parent = mount
	return { fixture = mount, light = light, color = p.Color, score = 0 }
end

local function hasNearbyGlow(pos: Vector3, minGap: number): boolean
	for _, src in glowSources do
		if (src.pos - pos).Magnitude < minGap then
			return true
		end
	end
	return false
end

function Weather.addLight(light: Light)
	if light.Name == "SorotJalan" or glowSources[light] then
		return
	end
	if not (light:FindFirstAncestor("Map") or light:FindFirstAncestor("Plots")) then
		return
	end
	local host = light.Parent
	local pos: Vector3? = nil
	local hostPart: BasePart? = nil
	if host and host:IsA("BasePart") and host.Anchored then
		pos = host.Position
		hostPart = host
	elseif host and host:IsA("Attachment") then
		local gp = host.Parent
		if gp and gp:IsA("BasePart") and gp.Anchored then
			pos = host.WorldPosition
			hostPart = gp
		end
	end
	if not pos or pos.Y < 1.2 or pos.Y > 26 then
		return
	end
	if hasNearbyGlow(pos, 4.0) then
		return
	end
	glowSources[light] = {
		key = light,
		part = hostPart,
		light = light,
		pos = pos,
		color = light.Color,
		weight = math.clamp(light.Brightness * 0.68, 0.54, 0.96),
		alwaysLit = false,
	}
end

function Weather.removeLight(light: Light)
	glowSources[light] = nil
end

function Weather.add(p: BasePart)
	if p.Name == "KilauGenangan" or p.Name == "PetakHujan" or p:FindFirstAncestor("EfekJalanBasah") then
		return
	end
	local isRoadAsphalt = p.Material == Enum.Material.Asphalt and (p:FindFirstAncestor("RoadsAndGangs") or p.Name == "JalanAspal")
	local isRoadCobble = p.Material == Enum.Material.Cobblestone and string.match(p.Name, "^Gang_") ~= nil and p:FindFirstAncestor("RoadsAndGangs") ~= nil
	local isPlotApron = (p.Name == "PlotGround" or p.Name == "JembatanMasukKavling") and p:FindFirstAncestor("Plots") ~= nil

	if isRoadAsphalt or isRoadCobble or isPlotApron then
		if not roads[p] then
			local isCyl = (p.Shape == Enum.PartType.Cylinder)
			local topY = if isCyl then (p.Position.Y + p.Size.X * 0.5) else (p.Position.Y + p.Size.Y * 0.5)
			local slabCf = p.CFrame
			local hx = if isCyl then (p.Size.Z * 0.5) else (p.Size.X * 0.5)
			local hz = if isCyl then (p.Size.Y * 0.5) else (p.Size.Z * 0.5)
			if p.Name == "PlotGround" then
				-- Batasi bidang pantulan hanya pada halaman parkir depan kavling yang tidak beratap (Z lokal -27..-13).
				slabCf = p.CFrame * CFrame.new(0, 0, -20.0)
				hx = math.min(hx, 31.5)
				hz = 6.8
			end
			local outerR = if isCyl then (math.min(p.Size.Y, p.Size.Z) * 0.5 - 0.8) else 0
			local road: Road = {
				color = p.Color,
				reflectance = p.Reflectance,
				material = p.Material,
				variant = p.MaterialVariant,
				isCylinder = isCyl,
				isCourtyard = isPlotApron,
				cf = slabCf,
				pos = slabCf.Position,
				topY = topY,
				hx = hx,
				hz = hz,
				innerR = if isCyl then 23.2 else 0,
				outerR = outerR,
				spanRadius = if isCyl then outerR else math.sqrt(hx * hx + hz * hz),
			}
			roads[p] = road
			buildPuddleSlotsForRoad(p, road)
			wetRoad(p, road)
			lastReflectWet = -1
		end
	elseif p.Material == Enum.Material.Glass then
		if string.find(p.Name, "Jendela") and p:FindFirstAncestor("RumahWarga") and not windows[p] then
			local shift = math.noise(p.Position.X, p.Position.Z, 0.45) * 0.25 + 0.24
			local pane = { color = p.Color, alpha = p.Transparency, lit = false, shift = math.clamp(shift, 0, 0.5) }
			windows[p] = pane
			lightWindow(p, pane)
		elseif p:FindFirstAncestor("StreetLight") and p:FindFirstAncestor("TiangDanKabel") and not lamps[p] then
			lamps[p] = lampAt(p)
		end
	elseif
		p.Anchored
		and not glowSources[p]
		and p.Position.Y >= 2.0
		and p.Position.Y <= 22.0
		and (p:FindFirstAncestor("Map") or p:FindFirstAncestor("Plots"))
	then
		local nm = p.Name
		if nm == "PlangNamaGang" or nm == "KacaLampu" or nm == "StreetLampBulb" or nm == "SignSlot" or nm == "StatusPlaque" then
			if not hasNearbyGlow(p.Position, 3.8) then
				local glowCol = if nm == "SignSlot"
					then rgb(250, 214, 112)
					elseif nm == "StatusPlaque" then rgb(76, 224, 148)
					else p.Color
				glowSources[p] = {
					key = p,
					part = p,
					light = nil,
					pos = p.Position,
					color = glowCol,
					weight = if nm == "SignSlot" then 0.92 elseif nm == "StatusPlaque" then 0.72 elseif nm == "PlangNamaGang" then 0.70 else 0.88,
					alwaysLit = (nm == "PlangNamaGang" or nm == "SignSlot" or nm == "StatusPlaque"),
				}
			end
		end
	end
end

function Weather.remove(p: BasePart)
	local lamp = lamps[p]
	if lamp then
		lamp.fixture:Destroy()
		p.Material, p.Color = Enum.Material.Glass, lamp.color
		lamps[p] = nil
	end
	local pane = windows[p]
	if pane then
		p.Material, p.Color, p.Transparency = Enum.Material.Glass, pane.color, pane.alpha
		windows[p] = nil
	end
	local road = roads[p]
	if road then
		p.Material = road.material
		pcall(function()
			p.MaterialVariant = road.variant
		end)
		p.Color, p.Reflectance = road.color, road.reflectance
		roads[p] = nil
		puddleSlotsByRoad[p] = nil
		rebuildPuddleSlotList()
		lastReflectWet = -1
	end
	glowSources[p] = nil
end

local function makePuddlePart(): Part
	local part = Instance.new("Part")
	part.Name = "KilauGenangan"
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Material = Enum.Material.SmoothPlastic
	part.Color = rgb(14, 21, 32)
	part.Reflectance = 0.54
	part.Transparency = 1
	part.Size = v(4, 0.024, 3)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = ensureFxFolder()
	return part
end

local function makeRibbon(): Ribbon
	local terrain = Workspace.Terrain
	local a0 = Instance.new("Attachment")
	a0.Name = "PantulAwal"
	a0.Parent = terrain
	local a1 = Instance.new("Attachment")
	a1.Name = "PantulUjung"
	a1.Parent = terrain

	-- smoke_main.dds memiliki inti putih penuh dengan tepi radial lembut (bukan 95% kosong seperti sparkles_main),
	-- sehingga menghasilkan pita pantulan cahaya memanjang yang mulus tanpa garis kotak tajam.
	local beam = Instance.new("Beam")
	beam.Name = "PitaPantulan"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = false
	beam.Segments = 1
	beam.CurveSize0 = 0
	beam.CurveSize1 = 0
	beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.LightInfluence = 0.04
	beam.LightEmission = 0.82
	beam.Brightness = 2.05
	beam.ZOffset = 0.04
	beam.Enabled = false
	beam.Parent = ensureFxFolder()
	return { a0 = a0, a1 = a1, beam = beam }
end

local function clearWetPools()
	for _, p in puddlePool do
		p:Destroy()
	end
	table.clear(puddlePool)
	for _, r in ribbonPool do
		r.beam:Destroy()
		r.a0:Destroy()
		r.a1:Destroy()
	end
	table.clear(ribbonPool)
	lastReflectWet = -1
end

local function clipSegmentToRoad(road: Road, w0: Vector3, w1: Vector3): (Vector3?, Vector3?, number)
	local midX = (w0.X + w1.X) * 0.5
	local midZ = (w0.Z + w1.Z) * 0.5
	local dxRoad = midX - road.pos.X
	local dzRoad = midZ - road.pos.Z
	local segHalf = 0.5 * math.sqrt((w1.X - w0.X) ^ 2 + (w1.Z - w0.Z) ^ 2)
	if math.sqrt(dxRoad * dxRoad + dzRoad * dzRoad) > road.spanRadius + segHalf + 1.5 then
		return nil, nil, 0
	end

	if road.isCylinder then
		local p0 = v(w0.X, road.topY + 0.034, w0.Z)
		local p1 = v(w1.X, road.topY + 0.034, w1.Z)
		local r0 = Vector2.new(p0.X - road.pos.X, p0.Z - road.pos.Z).Magnitude
		local r1 = Vector2.new(p1.X - road.pos.X, p1.Z - road.pos.Z).Magnitude
		local rMid = Vector2.new(midX - road.pos.X, midZ - road.pos.Z).Magnitude
		if r0 >= road.innerR and r0 <= road.outerR and r1 >= road.innerR and r1 <= road.outerR and rMid >= road.innerR then
			local len = (p1 - p0).Magnitude
			if len >= 1.8 then
				return p0, p1, len
			end
		end
		return nil, nil, 0
	end

	local hx = road.hx - 0.45
	local hz = road.hz - 0.45
	if hx <= 0.8 or hz <= 0.8 then
		return nil, nil, 0
	end
	local loc0 = road.cf:PointToObjectSpace(v(w0.X, road.topY, w0.Z))
	local loc1 = road.cf:PointToObjectSpace(v(w1.X, road.topY, w1.Z))
	local dx = loc1.X - loc0.X
	local dz = loc1.Z - loc0.Z
	local t0, t1 = 0, 1

	local function clipEdge(p: number, q: number): boolean
		if math.abs(p) < 1e-6 then
			return q >= 0
		end
		local r = q / p
		if p < 0 then
			if r > t1 then
				return false
			end
			if r > t0 then
				t0 = r
			end
		else
			if r < t0 then
				return false
			end
			if r < t1 then
				t1 = r
			end
		end
		return true
	end

	if
		not (
			clipEdge(-dx, loc0.X + hx)
			and clipEdge(dx, hx - loc0.X)
			and clipEdge(-dz, loc0.Z + hz)
			and clipEdge(dz, hz - loc0.Z)
		)
	then
		return nil, nil, 0
	end

	local yLocal = (road.cf:PointToObjectSpace(v(road.pos.X, road.topY + 0.034, road.pos.Z))).Y
	local c0 = road.cf:PointToWorldSpace(v(loc0.X + dx * t0, yLocal, loc0.Z + dz * t0))
	local c1 = road.cf:PointToWorldSpace(v(loc0.X + dx * t1, yLocal, loc0.Z + dz * t1))
	local len = (c1 - c0).Magnitude
	if len < 1.8 then
		return nil, nil, 0
	end
	return c0, c1, len
end

local function clipToBestRoad(w0: Vector3, w1: Vector3, maxSourceY: number, eyeY: number): (Vector3?, Vector3?, number)
	local best0: Vector3? = nil
	local best1: Vector3? = nil
	local bestLen = 0
	for _, road in roads do
		if road.topY < maxSourceY - 0.45 and road.topY < eyeY - 0.30 then
			local c0, c1, len = clipSegmentToRoad(road, w0, w1)
			if c0 and c1 and len > bestLen then
				best0, best1, bestLen = c0, c1, len
			end
		end
	end
	return best0, best1, bestLen
end

local function byPuddleScore(a: PuddleSlot, b: PuddleSlot): boolean
	return a.score < b.score
end

local function byStreakScore(a: CandidateStreak, b: CandidateStreak): boolean
	return a.score < b.score
end

local function updateWetReflections(camera: CFrame, tier: number, force: boolean)
	if not enabled or wet <= 0.04 or tier <= 0 then
		if #puddlePool > 0 or #ribbonPool > 0 then
			clearWetPools()
		end
		return
	end

	local cfg = TIER_CONFIG[tier] or TIER_CONFIG[2]
	local now = os.clock()
	local eye = camera.Position
	local look = camera.LookVector
	if
		not force
		and tier == lastReflectTier
		and math.abs(wet - lastReflectWet) < 0.03
		and (now - lastReflectAt) < cfg.interval
	then
		return
	end
	local moved = (eye - lastReflectCamPos).Magnitude > 0.32 or look:Dot(lastReflectCamLook) < 0.9985
	if not force and not moved and tier == lastReflectTier and math.abs(wet - lastReflectWet) < 0.03 and (now - lastReflectAt) < 0.45 then
		return
	end
	lastReflectAt = now
	lastReflectCamPos = eye
	lastReflectCamLook = look
	lastReflectTier = tier
	lastReflectWet = wet

	local dark = hour >= 17.45 or hour < 5.85
	local duskFactor = ramp(hour, 15.6, 17.5) * (1 - ramp(hour, 17.8, 19.0))
	local nightBoost = if dark then 1.0 else (0.35 + 0.48 * duskFactor)

	-- 1. Aktifkan bercak genangan air mengilap terdekat dari kamera.
	table.clear(nearbyPuddles)
	for _, slot in allPuddleSlots do
		local rel = slot.pos - eye
		local dist = rel.Magnitude
		if dist <= cfg.puddleRadius then
			local dot = if dist > 0.5 then look:Dot(rel / dist) else 1
			if dot > -0.35 then
				slot.score = dist + (if dot < 0.15 then 24 else 0)
				table.insert(nearbyPuddles, slot)
			end
		end
	end
	table.sort(nearbyPuddles, byPuddleScore)

	local activePuddles = math.min(cfg.maxPuddles, #nearbyPuddles)
	local scaleWet = 0.62 + 0.38 * wet
	local puddleColor = if dark then rgb(14, 22, 34) else rgb(26, 38, 52)
	local puddleReflect = math.clamp(0.56 * wet, 0.10, 0.58)
	local puddleAlpha = math.clamp(0.22 + (1 - wet) * 0.68, 0.22, 0.94)

	for i = 1, activePuddles do
		local part = puddlePool[i] or makePuddlePart()
		puddlePool[i] = part
		local slot = nearbyPuddles[i]
		part.Color = puddleColor
		part.Reflectance = puddleReflect
		part.Transparency = puddleAlpha
		part.Size = v(slot.sx * scaleWet, 0.024, slot.sz * scaleWet)
		part.CFrame = slot.cf
	end
	for i = #puddlePool, activePuddles + 1, -1 do
		puddlePool[i]:Destroy()
		table.remove(puddlePool, i)
	end

	-- 2. Hitung pita pantulan anisotropik (lampu jalan, jendela hangat, plang ruko & gapura) menuju kamera.
	table.clear(streakCandidates)
	local function considerLight(srcPos: Vector3, srcColor: Color3, weight: number, widthBase: number, priorityBias: number)
		local toEyeXZ = v(eye.X - srcPos.X, 0, eye.Z - srcPos.Z)
		local distXZ = toEyeXZ.Magnitude
		if distXZ < 3.4 or distXZ > cfg.beamRadius then
			return
		end
		local rel3D = srcPos - eye
		if look:Dot(rel3D.Unit) < -0.28 then
			return
		end
		local u = toEyeXZ / distXZ
		local hL = math.max(1.4, srcPos.Y - 0.22)
		local hE = math.max(1.2, eye.Y - 0.22)
		local tMirror = math.clamp(hL / (hL + hE), 0.10, 0.86)
		local halfLen = math.clamp(distXZ * 0.27 + hL * 0.58, 3.4, 16.0)
		local s0 = math.max(0.6, distXZ * tMirror - halfLen * 0.75)
		local s1 = math.min(distXZ - 1.4, distXZ * tMirror + halfLen * 1.12)
		if s1 - s0 < 1.8 then
			return
		end
		local raw0 = v(srcPos.X, 0, srcPos.Z) + u * s0
		local raw1 = v(srcPos.X, 0, srcPos.Z) + u * s1
		local c0, c1, clippedLen = clipToBestRoad(raw0, raw1, srcPos.Y, eye.Y)
		if not c0 or not c1 then
			return
		end
		local mid = (c0 + c1) * 0.5
		local viewVec = eye - mid
		local viewDist = math.max(1, viewVec.Magnitude)
		local cosTheta = math.abs(viewVec.Y / viewDist)
		local fresnel = math.clamp(1.14 - cosTheta * 1.05, 0.28, 1.0)
		local strength = math.clamp(wet * fresnel * weight * nightBoost, 0, 0.92)
		if strength < 0.065 then
			return
		end
		table.insert(streakCandidates, {
			p0 = c0,
			p1 = c1,
			color = srcColor,
			alpha = math.clamp(1 - strength * 0.82, 0.16, 0.90),
			width = widthBase * math.clamp(0.82 + clippedLen * 0.04, 0.9, 1.48),
			score = viewDist - priorityBias,
		})
	end

	if dark then
		for p, lamp in lamps do
			local boost = if lamp.light.Enabled then 1.0 else 0.80
			considerLight(p.Position, rgb(255, 206, 126), boost, 2.15, if lamp.light.Enabled then 18 else 7)
		end
		for p, pane in windows do
			if pane.lit then
				considerLight(p.Position, p.Color, 0.82, 1.75, 4)
			end
		end
	end

	for _, src in glowSources do
		local active = false
		local col = src.color
		if src.light then
			if src.light.Parent and src.light.Enabled then
				active = true
				col = src.light.Color
			end
		elseif src.part and src.part.Parent then
			if src.alwaysLit or (src.part.Material == Enum.Material.Neon and src.part.Transparency < 0.75) then
				active = true
				if src.part.Name ~= "SignSlot" and src.part.Name ~= "StatusPlaque" then
					col = src.part.Color
				end
			end
		end
		if active and (dark or (src.alwaysLit and src.part and src.part.Name == "SignSlot" and rain > 0.2)) then
			if dark or src.weight >= 0.9 then
				considerLight(src.pos, col, src.weight, 1.95, 10)
			end
		end
	end

	table.sort(streakCandidates, byStreakScore)
	local activeBeams = math.min(cfg.maxBeams, #streakCandidates)

	for i = 1, activeBeams do
		local rib = ribbonPool[i] or makeRibbon()
		ribbonPool[i] = rib
		local cand = streakCandidates[i]
		local delta = cand.p1 - cand.p0
		local forward = v(delta.X, 0, delta.Z)
		if forward.Magnitude < 0.01 then
			rib.beam.Enabled = false
			continue
		end
		forward = forward.Unit
		local right = forward:Cross(Vector3.yAxis)
		if right.Magnitude < 0.01 then
			right = Vector3.xAxis
		else
			right = right.Unit
		end

		rib.a0.CFrame = CFrame.fromMatrix(cand.p0, forward, right)
		rib.a1.CFrame = CFrame.fromMatrix(cand.p1, forward, right)
		local hotCore = cand.color:Lerp(rgb(255, 248, 232), 0.28)
		rib.beam.Color = ColorSequence.new(hotCore, cand.color)
		rib.beam.Width0 = cand.width * 0.80
		rib.beam.Width1 = cand.width * 1.42
		local tailAlpha = math.min(0.95, cand.alpha + 0.14)
		rib.beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, cand.alpha),
			NumberSequenceKeypoint.new(0.66, tailAlpha),
			NumberSequenceKeypoint.new(1, 1),
		})
		rib.beam.Enabled = true
	end
	for i = activeBeams + 1, #ribbonPool do
		ribbonPool[i].beam.Enabled = false
	end
	while #ribbonPool > cfg.maxBeams do
		local extra = table.remove(ribbonPool)
		if extra then
			extra.beam:Destroy()
			extra.a0:Destroy()
			extra.a1:Destroy()
		end
	end
end

function Weather.init()
	local skybox = Lighting:FindFirstChildOfClass("Sky")
	if skybox then
		sky = skybox
		clearSky = skybox.CelestialBodiesShown
	end
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmosphere = atmo
		baseDensity, baseGlare = atmo.Density, atmo.Glare
	end
	local av = MaterialService:FindFirstChild("AspalBasahKampung")
	if av and av:IsA("MaterialVariant") then
		wetAsphaltVariant = av.Name
	end
	local cv = MaterialService:FindFirstChild("PavingBasahKampung")
	if cv and cv:IsA("MaterialVariant") then
		wetCobbleVariant = cv.Name
	end
	grade.Name = "WarnaKampung"
	grade.Parent = Lighting
end

function Weather.time(clock: number, effects: boolean): number
	enabled = effects
	hour = clock
	rain = math.max(shower(12.5, 14, 0), shower(20, 22, 0))
	local water = if effects then math.max(shower(12.5, 14, 0.75), shower(20, 22, 1.1)) else 0
	local mist = ramp(clock, 5.1, 6.4) * (1 - ramp(clock, 8.3, 10.85))
	local dusk = ramp(clock, 15, 17.4) * (1 - ramp(clock, 17.7, 19))
	local raining = effects and rain > 0.02
	if Workspace:GetAttribute("KampungHujan") ~= raining then
		Workspace:SetAttribute("KampungHujan", raining)
	end
	local skybox = sky
	if skybox then
		skybox.CelestialBodiesShown = clearSky and (not effects or rain < 0.38)
	end
	local atmo = atmosphere
	if atmo then
		atmo.Density = baseDensity + (if effects then 0.25 * mist + 0.09 * dusk + 0.14 * rain else 0)
		atmo.Glare = if effects then (baseGlare + 0.42 * dusk + 0.13 * mist) * (1 - rain) else baseGlare
	end
	grade.Enabled = effects
	grade.TintColor = rgb(255, 255, 255):Lerp(rgb(255, 219, 179), dusk):Lerp(rgb(206, 224, 250), rain)
	grade.Contrast = 0.035 * dusk - 0.025 * mist + 0.032 * water
	grade.Saturation = 0.11 * dusk - 0.12 * rain
	local night = 1 - ramp(clock, 5, 6.55) + ramp(clock, 17.7, 19)
	grade.Brightness = 0.025 * dusk + 0.01 * mist + 0.025 * night - 0.035 * rain * (1 - night)

	wet = water
	local significantWetDelta = appliedRoadWet < 0
		or math.abs(water - appliedRoadWet) >= 0.03
		or (water == 0 and appliedRoadWet ~= 0)
		or (water == 1 and appliedRoadWet ~= 1)
	if significantWetDelta then
		appliedRoadWet = water
		Workspace:SetAttribute("KampungWetLevel", math.round(wet * 100) / 100)
		Lighting.EnvironmentSpecularScale = baseSpecular + (1.0 - baseSpecular) * wet
		Lighting.EnvironmentDiffuseScale = baseDiffuse + (0.30 - baseDiffuse) * wet
		for p, road in roads do
			wetRoad(p, road)
		end
		if wet <= 0.04 then
			clearWetPools()
		end
	end
	for p, pane in windows do
		lightWindow(p, pane)
	end
	if not effects then
		clearWetPools()
	end
	return rain
end

local function makeCloud(): Cell
	local cloud = Instance.new("Part")
	cloud.Name = "PetakHujan"
	cloud.Size = v(11, 0.08, 11)
	cloud.Transparency = 1
	cloud.Anchored = true
	cloud.CanCollide, cloud.CanTouch, cloud.CanQuery, cloud.CastShadow = false, false, false, false

	-- smoke_main.dds yang dipipihkan (Size = 0.14, Squash = 4.2, jarak >= 5 stud di depan lensa)
	-- menghasilkan garis rintik hujan keperakan tajam tanpa pernah membesar menutupi kamera.
	local drops = Instance.new("ParticleEmitter")
	drops.Name = "Rintik"
	drops.Texture = "rbxasset://textures/particles/smoke_main.dds"
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	drops.Size = NumberSequence.new(0.14)
	drops.Squash = NumberSequence.new(4.2)
	drops.Rotation = NumberRange.new(-6, -3)
	drops.Speed = NumberRange.new(40, 43)
	drops.Acceleration = v(7, -4, 0)
	drops.LightInfluence = 0
	drops.Brightness = 3.5
	drops.LightEmission = 0.34
	drops.Color = ColorSequence.new(rgb(212, 228, 250), rgb(244, 249, 255))
	drops.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.10, 0.15),
		NumberSequenceKeypoint.new(0.88, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	drops.Enabled = false
	drops.Parent = cloud
	cloud.Parent = ensureFxFolder()
	return { cloud = cloud, drops = drops, lastPos = v(0, -9999, 0) }
end

function Weather.sheltered(viewer: Vector3): boolean
	refreshRayFilter()
	return Workspace:Raycast(viewer, v(0, 48, 0), shelterRayParams) ~= nil
end

local function prioritizeLamp(a: BasePart, b: BasePart): boolean
	return lamps[a].score < lamps[b].score
end

local function aimLampToRoad(p: BasePart, lamp: Lamp)
	local best = 22
	local targetPos: Vector3? = nil
	for _, road in roads do
		if not road.isCylinder and not road.isCourtyard and math.min(road.hx, road.hz) >= 3 then
			local localPt = road.cf:PointToObjectSpace(p.Position)
			local dx, dz = math.min(road.hx, 4), math.min(road.hz, 4)
			local x = math.clamp(localPt.X, -road.hx + dx, road.hx - dx)
			local z = math.clamp(localPt.Z, -road.hz + dz, road.hz - dz)
			local delta = Vector2.new(x - localPt.X, z - localPt.Z).Magnitude
			if delta < best then
				best = delta
				targetPos = road.cf:PointToWorldSpace(v(x, 0, z))
			end
		end
	end
	if targetPos then
		lamp.fixture.CFrame = p.CFrame:ToObjectSpace(CFrame.lookAt(p.Position, v(targetPos.X, 0.18, targetPos.Z), Vector3.zAxis))
	end
end

local function streetLights(camera: CFrame, tier: number)
	local cfg = TIER_CONFIG[tier] or TIER_CONFIG[2]
	local eye = camera.Position
	local dark = enabled and (hour >= 17.55 or hour < 5.85)
	table.clear(nearest)
	for p, lamp in lamps do
		local relative = p.Position - eye
		if dark and relative.Magnitude < cfg.lampRadius then
			local penalty = if camera.LookVector:Dot(relative) < -12 then 25 else 0
			lamp.score = relative.Magnitude + penalty - (if lamp.light.Enabled then 7 else 0)
			table.insert(nearest, p)
		else
			lamp.light.Enabled = false
		end
		local material = if dark then Enum.Material.Neon else Enum.Material.Glass
		if p.Material ~= material then
			p.Material = material
			p.Color = if dark then rgb(255, 205, 120) else lamp.color
		end
	end
	table.sort(nearest, prioritizeLamp)
	for rank, p in nearest do
		local lamp = lamps[p]
		local shouldEnable = rank <= cfg.maxLamps
		if shouldEnable and not lamp.light.Enabled then
			aimLampToRoad(p, lamp)
		end
		lamp.light.Enabled = shouldEnable
	end
end

function Weather.refreshReflections(camera: CFrame, tier: number)
	if currentTier ~= tier then
		currentTier = tier
		Workspace:SetAttribute("KampungWetTier", tier)
	end
	updateWetReflections(camera, if enabled then tier else 0, false)
end

function Weather.step(camera: CFrame, lowOrTier: boolean | number)
	local tier = if typeof(lowOrTier) == "number"
		then math.clamp(math.floor(lowOrTier), 1, 3)
		elseif lowOrTier == true then 1
		else 3
	if currentTier ~= tier then
		currentTier = tier
		Workspace:SetAttribute("KampungWetTier", tier)
	end
	streetLights(camera, tier)
	updateWetReflections(camera, if enabled then tier else 0, true)

	local eye = camera.Position
	if not enabled or rain <= 0.02 then
		for _, cell in cells do
			cell.cloud:Destroy()
		end
		table.clear(cells)
		return
	end

	refreshRayFilter()
	local cfg = TIER_CONFIG[tier] or TIER_CONFIG[2]
	local offsets = RAIN_OFFSETS[tier] or RAIN_OFFSETS[2]
	local flatLook = v(camera.LookVector.X, 0, camera.LookVector.Z)
	local fwd = if flatLook.Magnitude > 0.05 then flatLook.Unit else v(0, 0, -1)
	local right = v(-fwd.Z, 0, fwd.X)
	local topY = math.clamp(eye.Y + 11.5, 18.5, 58.0)

	for idx = 1, #offsets do
		local cell = cells[idx] or makeCloud()
		cells[idx] = cell
		local off = offsets[idx]
		local pos = v(eye.X, topY, eye.Z) + right * off.X + fwd * off.Y
		if (pos - cell.lastPos).Magnitude > 1.1 then
			cell.lastPos = pos
			cell.cloud.CFrame = CFrame.lookAt(pos, pos + fwd)
		end
		local hit = Workspace:Raycast(pos + v(0, 20, 0), v(0, -topY - 24, 0), shelterRayParams)
		local floorY = if hit then hit.Position.Y else 0
		local height = topY - floorY
		cell.drops.Enabled = height >= 3.8
		cell.drops.Lifetime = NumberRange.new(math.clamp((height - 0.25) / 41, 0.08, 0.92))
		cell.drops.Rate = cfg.rainRate * rain
	end
	for idx = #cells, #offsets + 1, -1 do
		cells[idx].cloud:Destroy()
		table.remove(cells, idx)
	end
end

return Weather
