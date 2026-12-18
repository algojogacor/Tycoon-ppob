--!strict
-- SeatService.luau
-- Membangkitkan & mengelola Seat server-side universal di seluruh kampung dan 6 plot loket:
-- kursi kasir (Counter_1..3), kursi tunggu loket (sinkron seating_level 0..3 & bebas bentrok NPC),
-- pos ronda, bangku taman bundaran/jalan/lapangan, bangku warung, halte angkot,
-- 2 bangku kayu serambi Musholla Al-Ikhlas baru, serta kursi/bangku teras rumah warga.
-- Semua Seat memakai CanTouch = false agar pemain yang berlari/lewat meja kasir tidak tersedot duduk;
-- duduk dipicu lewat Seat:Sit(humanoid) di server sehingga SeatWeld & pose R15 tereplikasi ke semua klien.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local SeatsConfig = require(ReplicatedStorage.Shared.Config.Seats)
local PlotService = require(script.Parent.PlotService)

local SeatService = {}

type ExclusionPoint = {
	pos: Vector3,
	radiusXZ: number,
}

local initialized = false
local seatsById: { [string]: Seat } = {}
local seatCounter = 0
local lastActionAt: { [Player]: number } = {}
local lastStandAt: { [Player]: number } = {}
local seatConns: { RBXScriptConnection } = {}
local plotSeatConns: { [Model]: { RBXScriptConnection } } = {}

local function flatUnit(v: Vector3, fallback: Vector3?): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude > 0.005 then
		return flat.Unit
	end
	return fallback or Vector3.new(0, 0, -1)
end

local function isFiniteVector3(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < 1e6
		and math.abs(v.Y) < 1e6
		and math.abs(v.Z) < 1e6
end

local function collectStaticExclusions(): { ExclusionPoint }
	local list: { ExclusionPoint } = {}
	local map = Workspace:FindFirstChild("Map")
	if not map then
		return list
	end

	for _, desc in ipairs(map:GetDescendants()) do
		if desc:IsA("Humanoid") then
			local model = desc.Parent
			if model and model:IsA("Model") then
				local hrp = model:FindFirstChild("HumanoidRootPart")
				local lt = model:FindFirstChild("LowerTorso")
				local ref = if lt and lt:IsA("BasePart")
					then lt
					elseif hrp and hrp:IsA("BasePart") then hrp
					else nil
				if ref then
					local fullName = model:GetFullName()
					local isInteriorOrSeated = string.find(fullName, "HidupkanBangunan", 1, true) ~= nil
					table.insert(list, {
						pos = ref.Position,
						radiusXZ = if isInteriorOrSeated
							then SeatsConfig.NpcExclusionRadiusXZ
							else SeatsConfig.StandingNpcExclusionRadiusXZ,
					})
				end
				local roleProps = model:FindFirstChild("RoleProps")
				if roleProps then
					for _, rp in ipairs(roleProps:GetDescendants()) do
						if rp:IsA("BasePart") then
							table.insert(list, {
								pos = rp.Position,
								radiusXZ = SeatsConfig.NpcPropExclusionRadiusXZ,
							})
						end
					end
				end
			end
		elseif desc:IsA("BasePart") and desc.Name == "TasBelanja" then
			table.insert(list, {
				pos = desc.Position,
				radiusXZ = SeatsConfig.NpcPropExclusionRadiusXZ,
			})
		end
	end

	return list
end

local NON_BLOCKING_NAME_TOKENS = {
	"Leaves",
	"Daun",
	"Bunga",
	"Rumput",
	"Grass",
	"Taplak",
	"Karpet",
	"Tikar",
	"Lantai",
	"Paving",
	"Trotoar",
	"Jalan",
	"Keramik",
	"Pelataran",
}

local function isBlockingObstaclePart(part: BasePart, seatTopY: number): boolean
	if part:IsA("Terrain") or part:IsA("Seat") or part:IsA("VehicleSeat") then
		return false
	end
	if part.Transparency >= 0.75 then
		return false
	end
	-- Abaikan pelat lantai tipis/lebar yang berada di bawah bidang dudukan
	if part.Size.Y <= 0.65 and (part.Position.Y + part.Size.Y * 0.5) <= (seatTopY - 0.55) then
		return false
	end
	local full = part.Name .. "." .. (if part.Parent then part.Parent.Name else "")
	for _, tok in ipairs(NON_BLOCKING_NAME_TOKENS) do
		if string.find(full, tok, 1, true) ~= nil then
			return false
		end
	end
	return true
end

-- Pemeriksaan ruang kaki depan & ruang badan atas memakai GetPartBoundsInBox:
-- menolak slot kursi yang depannya terhalang galon, tabung gas, tiang, tembok, atau kaki meja terlalu dekat.
local function hasClearLegroomAndSeatSpace(
	posXZ: Vector3,
	surfaceTopY: number,
	lookDir: Vector3,
	ignoreInstances: { Instance }
): boolean
	local look = flatUnit(lookDir)
	local origin = Vector3.new(posXZ.X, surfaceTopY, posXZ.Z)
	local baseCf = CFrame.lookAt(origin, origin + look)

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreInstances
	params.RespectCanCollide = false

	-- 1. Kotak ruang betis & sepatu depan (+0.36..+1.12 stud ke depan, di atas lantai & di bawah daun meja makan tinggi)
	local shinBoxCf = baseCf * CFrame.new(0, -0.44, -0.74)
	local shinHits = Workspace:GetPartBoundsInBox(shinBoxCf, Vector3.new(1.12, 1.06, 0.76), params)
	for _, p in ipairs(shinHits) do
		if isBlockingObstaclePart(p, surfaceTopY) then
			return false
		end
	end

	-- 2. Kotak ekstra depan (+1.05..+1.65 stud) khusus prop lantai rendah (GalonAir, TabungGas, TongSampah, Tembok)
	local frontPropCf = baseCf * CFrame.new(0, -0.36, -1.35)
	local frontPropHits = Workspace:GetPartBoundsInBox(frontPropCf, Vector3.new(1.10, 1.10, 0.60), params)
	for _, p in ipairs(frontPropHits) do
		local n = p.Name .. "." .. (if p.Parent then p.Parent.Name else "")
		local isTablePart = string.find(n, "Meja", 1, true) ~= nil or string.find(n, "Table", 1, true) ~= nil
		if not isTablePart and isBlockingObstaclePart(p, surfaceTopY) then
			return false
		end
	end

	-- 3. Kotak ruang pangkuan & dada (-0.02..+0.92 stud ke depan, setinggi dada/kepala)
	local torsoBoxCf = baseCf * CFrame.new(0, 1.18, -0.45)
	local torsoHits = Workspace:GetPartBoundsInBox(torsoBoxCf, Vector3.new(1.14, 1.72, 0.94), params)
	for _, p in ipairs(torsoHits) do
		if isBlockingObstaclePart(p, surfaceTopY) then
			return false
		end
	end

	-- 4. Kotak ujung lutut (+0.20..+1.18 stud ke depan, setinggi paha) agar lutut tidak menempel/menembus bibir daun meja
	local kneeBoxCf = baseCf * CFrame.new(0, 0.46, -0.69)
	local kneeHits = Workspace:GetPartBoundsInBox(kneeBoxCf, Vector3.new(1.10, 0.56, 0.98), params)
	for _, p in ipairs(kneeHits) do
		if isBlockingObstaclePart(p, surfaceTopY) then
			return false
		end
	end

	return true
end

-- Tarik fisik kursi set meja (KursiTeras) menjauhi mejanya bila ruang di belakang kursi kosong,
-- mencoba jarak terbesar dulu agar ruang kaki di depan meja benar-benar lega.
local function shiftChairAwayFromTable(chair: BasePart, awayDir: Vector3, ignoreInstances: { Instance })
	local dir = flatUnit(awayDir)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreInstances
	params.RespectCanCollide = false
	local chairTopY = chair.Position.Y + chair.Size.Y * 0.5
	local checkSize = Vector3.new(
		math.max(0.2, chair.Size.X - 0.10),
		math.max(0.2, chair.Size.Y - 0.20),
		math.max(0.2, chair.Size.Z - 0.10)
	)
	for _, dist in ipairs(SeatsConfig.TerraceChairShiftOptions) do
		local candidateCf = chair.CFrame + dir * dist
		local blocked = false
		for _, p in ipairs(Workspace:GetPartBoundsInBox(candidateCf * CFrame.new(0, 0.10, 0), checkSize, params)) do
			if isBlockingObstaclePart(p, chairTopY) then
				blocked = true
				break
			end
		end
		if not blocked then
			chair.CFrame = candidateCf
			return
		end
	end
end

local function isExcludedByNpcOrProp(pos: Vector3, exclusions: { ExclusionPoint }): boolean
	for _, ex in ipairs(exclusions) do
		if math.abs(pos.Y - ex.pos.Y) <= SeatsConfig.NpcExclusionHeightY then
			local dx = pos.X - ex.pos.X
			local dz = pos.Z - ex.pos.Z
			if (dx * dx + dz * dz) < (ex.radiusXZ * ex.radiusXZ) then
				return true
			end
		end
	end
	return false
end

local function isTooCloseToExistingSeat(pos: Vector3, placed: { Vector3 }): boolean
	local minSq = SeatsConfig.MinSeatSpacingXZ * SeatsConfig.MinSeatSpacingXZ
	for _, other in ipairs(placed) do
		if math.abs(pos.Y - other.Y) <= 2.2 then
			local dx = pos.X - other.X
			local dz = pos.Z - other.Z
			if (dx * dx + dz * dz) < minSq then
				return true
			end
		end
	end
	return false
end

local function collectNearbyTables(): { Vector3 }
	local tables: { Vector3 } = {}
	local map = Workspace:FindFirstChild("Map")
	if not map then
		return tables
	end
	for _, desc in ipairs(map:GetDescendants()) do
		if desc:IsA("BasePart") then
			local n = desc.Name
			local pName = if desc.Parent then desc.Parent.Name else ""
			if
				n == "Top"
				or string.find(n, "Meja", 1, true) ~= nil
				or string.find(pName, "Meja", 1, true) ~= nil
				or pName == "Table"
			then
				table.insert(tables, desc.Position)
			end
		end
	end
	return tables
end

local function resolveLookTowardNearestTable(pos: Vector3, tables: { Vector3 }, fallbackLook: Vector3): Vector3
	local bestDist = 5.2
	local bestDir: Vector3? = nil
	for _, tPos in ipairs(tables) do
		if math.abs(tPos.Y - pos.Y) <= 2.8 then
			local delta = Vector3.new(tPos.X - pos.X, 0, tPos.Z - pos.Z)
			local d = delta.Magnitude
			if d > 0.35 and d < bestDist then
				bestDist = d
				bestDir = delta.Unit
			end
		end
	end
	return bestDir or flatUnit(fallbackLook)
end

local function disableLegacyMapSeats()
	local map = Workspace:FindFirstChild("Map")
	if not map then
		return
	end
	for _, desc in ipairs(map:GetDescendants()) do
		if (desc:IsA("Seat") or desc:IsA("VehicleSeat")) and not CollectionService:HasTag(desc, SeatsConfig.TagName) then
			desc.Disabled = true
			desc.CanTouch = false
		end
	end
end

local function registerSeatInstance(
	parent: Instance,
	name: string,
	surfaceTopY: number,
	posXZ: Vector3,
	lookDir: Vector3,
	kind: SeatsConfig.SeatKind,
	label: string,
	extraAttrs: { [string]: any }?
): Seat
	seatCounter += 1
	local seatId = string.format("seat_%s_%03d", kind, seatCounter)
	local size = if kind == "cashier" then SeatsConfig.CashierSeatSize else SeatsConfig.SeatPartSize
	local centerY = if kind == "cashier" then surfaceTopY else (surfaceTopY - size.Y * 0.5)
	local dir = flatUnit(lookDir)
	local centerPos = Vector3.new(posXZ.X, centerY, posXZ.Z)

	local seat = Instance.new("Seat")
	seat.Name = name
	seat.Size = size
	seat.CFrame = CFrame.lookAt(centerPos, centerPos + dir)
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.CastShadow = false
	seat.Transparency = 1
	seat.Disabled = false

	seat:SetAttribute("SeatId", seatId)
	seat:SetAttribute("SeatKind", kind)
	seat:SetAttribute("SeatLabel", label)
	seat:SetAttribute("SurfaceTopY", surfaceTopY)
	if extraAttrs then
		for k, v in pairs(extraAttrs) do
			seat:SetAttribute(k, v)
		end
	end

	CollectionService:AddTag(seat, SeatsConfig.TagName)
	if kind == "cashier" then
		CollectionService:AddTag(seat, SeatsConfig.CashierTagName)
	end

	seat.Parent = parent
	seatsById[seatId] = seat

	seat.Destroying:Once(function()
		seatsById[seatId] = nil
	end)

	return seat
end

-- Bangun 2 Bangku Kayu Serambi Musholla Al-Ikhlas yang hangat & bercerita (roblox-loket-art):
-- kayu jati berpelitur, 3 bilah papan dudukan, sandaran 2 bilah + lis zamrud Musholla & mahkota kuningan,
-- sandaran lengan kayu, serta rak kolong bawah berisi sandal wudhu jamaah.
local function buildMushollaSerambiBenches(seatContainer: Instance): { Seat }
	local created: { Seat } = {}
	local map = Workspace:FindFirstChild("Map")
	local env = map and map:FindFirstChild("Environment")
	local landmarks = env and env:FindFirstChild("LandmarksKampung")
	local musholla = landmarks and landmarks:FindFirstChild("KompleksMushollaAgung")
	if not musholla then
		return created
	end

	local teak = Color3.fromRGB(142, 92, 50)
	local teakDark = Color3.fromRGB(98, 60, 32)
	local emerald = Color3.fromRGB(22, 126, 76)
	local brass = Color3.fromRGB(228, 188, 78)
	local sandalTeal = Color3.fromRGB(46, 152, 136)
	local sandalCream = Color3.fromRGB(238, 228, 198)

	local function addPart(
		parent: Instance,
		partName: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material,
		canCollide: boolean
	): Part
		local p = Instance.new("Part")
		p.Name = partName
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = canCollide
		p.CanQuery = canCollide
		p.CanTouch = false
		p.CastShadow = true
		p.Parent = parent
		return p
	end

	for idx, spec in ipairs(SeatsConfig.MushollaBenches) do
		local existing = musholla:FindFirstChild(spec.name)
		if existing then
			existing:Destroy()
		end

		local look = flatUnit(spec.lookDir)
		local baseCf = CFrame.lookAt(spec.position, spec.position + look)
		local model = Instance.new("Model")
		model.Name = spec.name

		-- 4 kaki kayu jati + sepatu alas tipis agar tidak z-fighting dengan PelataranMusholla
		for _, sx in ipairs({ -2.55, 2.55 }) do
			for _, sz in ipairs({ -0.62, 0.62 }) do
				local legH = if sz > 0 then 3.05 else 1.44
				local legY = legH * 0.5 + 0.04
				addPart(model, "KakiJati", Vector3.new(0.26, legH, 0.26), baseCf * CFrame.new(sx, legY, sz), teakDark, Enum.Material.Wood, true)
				addPart(model, "SepatuKaki", Vector3.new(0.32, 0.08, 0.32), baseCf * CFrame.new(sx, 0.04, sz), brass, Enum.Material.Metal, false)
			end
			-- Palang pengaku samping + sandaran tangan (armrest)
			addPart(model, "PalangSamping", Vector3.new(0.20, 0.18, 1.32), baseCf * CFrame.new(sx, 0.56, 0), teakDark, Enum.Material.Wood, false)
			addPart(model, "TiangTanganDepan", Vector3.new(0.22, 0.68, 0.22), baseCf * CFrame.new(sx, 1.84, -0.58), teakDark, Enum.Material.Wood, false)
			addPart(model, "SandaranTangan", Vector3.new(0.32, 0.14, 1.56), baseCf * CFrame.new(sx, 2.22, -0.02), teak, Enum.Material.Wood, true)
			-- Mahkota kuningan di puncak tiang sandaran belakang
			addPart(model, "MahkotaTiang", Vector3.new(0.32, 0.14, 0.32), baseCf * CFrame.new(sx, 3.14, 0.62), brass, Enum.Material.Metal, false)
		end

		-- Palang penyangga dudukan & 3 bilah papan kayu jati hangat (permukaan atas = baseY + 1.54)
		addPart(model, "RangkaDudukan", Vector3.new(5.36, 0.18, 1.32), baseCf * CFrame.new(0, 1.36, -0.02), teakDark, Enum.Material.Wood, true)
		for bi, bz in ipairs({ -0.50, -0.04, 0.42 }) do
			addPart(
				model,
				"BilahDudukan_" .. tostring(bi),
				Vector3.new(5.65, 0.16, 0.40),
				baseCf * CFrame.new(0, 1.46, bz),
				teak,
				Enum.Material.WoodPlanks,
				true
			)
		end

		-- Sandaran punggung 2 bilah kayu + lis tengah hijau zamrud khas Musholla Al-Ikhlas
		addPart(model, "SandaranBawah", Vector3.new(5.45, 0.34, 0.14), baseCf * CFrame.new(0, 2.12, 0.58), teak, Enum.Material.WoodPlanks, true)
		addPart(model, "LisZamrudMusholla", Vector3.new(5.48, 0.16, 0.16), baseCf * CFrame.new(0, 2.46, 0.58), emerald, Enum.Material.SmoothPlastic, false)
		addPart(model, "SandaranAtas", Vector3.new(5.52, 0.42, 0.15), baseCf * CFrame.new(0, 2.84, 0.58), teak, Enum.Material.WoodPlanks, true)

		-- Rak kayu kolong bawah + 2 pasang sandal jepit wudhu (detail bercerita)
		for ri, rz in ipairs({ -0.28, 0.22 }) do
			addPart(model, "RakSandal_" .. tostring(ri), Vector3.new(4.92, 0.08, 0.24), baseCf * CFrame.new(0, 0.56, rz), teak, Enum.Material.WoodPlanks, false)
		end
		for sPair, sCfg in ipairs({
			{ x = -1.35, col = sandalTeal, yaw = 0.14 },
			{ x = 1.15, col = sandalCream, yaw = -0.18 },
		}) do
			for side = -1, 1, 2 do
				local sCf = baseCf * CFrame.new(sCfg.x + side * 0.21, 0.63, -0.05) * CFrame.Angles(0, sCfg.yaw * side, 0)
				addPart(model, "SandalWudhu_" .. tostring(sPair), Vector3.new(0.32, 0.06, 0.74), sCf, sCfg.col, Enum.Material.SmoothPlastic, false)
				addPart(model, "TaliSandal_" .. tostring(sPair), Vector3.new(0.28, 0.05, 0.16), sCf * CFrame.new(0, 0.05, -0.10), emerald, Enum.Material.Fabric, false)
			end
		end

		model.Parent = musholla

		-- 2 titik duduk per bangku serambi Musholla
		local surfaceTopY = spec.position.Y + 1.54
		for slotIdx, lx in ipairs({ -1.42, 1.42 }) do
			local worldPos = (baseCf * CFrame.new(lx, 0, -0.06)).Position
			local seat = registerSeatInstance(
				seatContainer,
				string.format("MushollaSeat_%d_%d", idx, slotIdx),
				surfaceTopY,
				worldPos,
				look,
				"musholla",
				spec.label,
				nil
			)
			table.insert(created, seat)
		end
	end

	return created
end

-- Hitung CFrame kanonis kursi kasir (100% selaras dengan rumus base di CashierView.luau L94-96 & L238)
local function computeCanonicalCashierSeatCFrame(counterFolder: Instance): (CFrame?, BasePart?)
	local emp = counterFolder:FindFirstChild("EmployeeSpot")
	local cust = counterFolder:FindFirstChild("CustomerSpot")
	local top = counterFolder:FindFirstChild("PrinterAnchor")
	local center = counterFolder:FindFirstChild("InteractPart")
	if
		not emp
		or not emp:IsA("BasePart")
		or not cust
		or not cust:IsA("BasePart")
		or not top
		or not top:IsA("BasePart")
		or not center
		or not center:IsA("BasePart")
	then
		return nil, nil
	end

	local front = flatUnit(cust.Position - emp.Position)
	local origin = Vector3.new(center.Position.X, top.Position.Y + 0.012, center.Position.Z)
	local base = CFrame.lookAt(origin, origin + front) * CFrame.new(0, 0, 1.985)
	return base * CFrame.new(0, -1.47, 3.45), emp
end

-- Perbaikan Flaw A: Selaraskan visual CreatorStoreProps.KursiKasir tepat ke bawah Counter_1.CashierSeat
-- dengan CanCollide = false & CanQuery = false agar tidak menghalangi langkah saat berdiri tapi tampak nyata bagi klien lain.
local function alignPlotCashierChairVisual(plot: Model, cashierSeatCf: CFrame, empSpot: BasePart)
	local csp = plot:FindFirstChild("CreatorStoreProps")
	local kursiModel = csp and csp:FindFirstChild("KursiKasir")
	if not kursiModel or not kursiModel:IsA("Model") then
		return
	end

	local chairMesh = kursiModel:FindFirstChildWhichIsA("BasePart", true)
	if not chairMesh then
		return
	end

	for _, d in ipairs(kursiModel:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end

	local floorY = empSpot.Position.Y - empSpot.Size.Y * 0.5
	local targetCenterY = floorY + chairMesh.Size.Y * 0.5
	local look = flatUnit(cashierSeatCf.LookVector)
	-- Geser sedikit ke belakang (+0.14 stud sepanjang -look) agar sandaran kursi tidak menyentuh punggung avatar
	local alignedPos = Vector3.new(cashierSeatCf.Position.X, targetCenterY, cashierSeatCf.Position.Z) - look * 0.14
	local targetCf = CFrame.lookAt(alignedPos, alignedPos + look)
	chairMesh.CFrame = targetCf
end

local function bindWaitingSeatOccupancy(seat: Seat, seatNode: BasePart)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occ = seat.Occupant
		if occ and occ.Parent then
			local pl = Players:GetPlayerFromCharacter(occ.Parent)
			if pl then
				seatNode:SetAttribute("PlayerOccupantId", pl.UserId)
				return
			end
		end
		seatNode:SetAttribute("PlayerOccupantId", nil)
	end)
end

local function syncPlotWaitingSeats(plot: Model, plotIndex: number)
	local genFolder = plot:FindFirstChild("GeneratedSeats")
	if not genFolder then
		local f = Instance.new("Folder")
		f.Name = "GeneratedSeats"
		f.Parent = plot
		genFolder = f
	end
	local container = genFolder :: Folder

	-- Bersihkan hanya kursi tunggu lama di plot ini (tanpa mengganggu kursi sayap/kasir)
	for _, ch in ipairs(container:GetChildren()) do
		if ch:GetAttribute("SeatKind") == "waiting" then
			local sIdx = ch:GetAttribute("WaitingSlot")
			if typeof(sIdx) == "number" then
				local seatNodes = plot:FindFirstChild("SeatNodes")
				local node = seatNodes and seatNodes:FindFirstChild(string.format("SeatNode_%02d", sIdx))
				if node then
					node:SetAttribute("PlayerOccupantId", nil)
				end
			end
			ch:Destroy()
		end
	end

	local seatNodesFolder = plot:FindFirstChild("SeatNodes")
	if not seatNodesFolder then
		return
	end

	local nodes: { BasePart } = {}
	for i = 1, 8 do
		local n = seatNodesFolder:FindFirstChild(string.format("SeatNode_%02d", i))
		if n and n:IsA("BasePart") then
			nodes[i] = n
		end
	end

	local function findNearestNodeIndex(pos: Vector3, maxSlot: number): (number?, BasePart?)
		local bestIdx: number? = nil
		local bestNode: BasePart? = nil
		local bestDist = math.huge
		for i = 1, maxSlot do
			local n = nodes[i]
			if n then
				local dx = n.Position.X - pos.X
				local dz = n.Position.Z - pos.Z
				local d = dx * dx + dz * dz
				if d < bestDist then
					bestDist = d
					bestIdx = i
					bestNode = n
				end
			end
		end
		return bestIdx, bestNode
	end

	local visualMounts = plot:FindFirstChild("VisualMounts")
	local seatingMount = visualMounts and visualMounts:FindFirstChild("Seating")
	local activeSeating = seatingMount and seatingMount:FindFirstChild("ActiveSeating")

	local usedSlots: { [number]: boolean } = {}

	if activeSeating and activeSeating:IsA("Model") then
		local seatParts: { BasePart } = {}
		for _, ch in ipairs(activeSeating:GetChildren()) do
			if ch:IsA("BasePart") then
				if
					string.find(ch.Name, "SeatTop_", 1, true) == 1
					or ch.Name == "SeatShell"
					or string.find(ch.Name, "Cushion_", 1, true) == 1
				then
					table.insert(seatParts, ch)
				end
			end
		end

		for _, sp in ipairs(seatParts) do
			local slotIdx, node = findNearestNodeIndex(sp.Position, 8)
			if slotIdx and node and not usedSlots[slotIdx] then
				usedSlots[slotIdx] = true
				local topY = sp.Position.Y + sp.Size.Y * 0.5
				local look = flatUnit(sp.CFrame.LookVector, node.CFrame.LookVector)
				local cushionNudge = if string.find(sp.Name, "Cushion_", 1, true) == 1 then 0.42 else 0.08
				local seat = registerSeatInstance(
					container,
					string.format("WaitingSeat_%02d", slotIdx),
					topY,
					sp.Position + look * cushionNudge,
					look,
					"waiting",
					"Kursi Tunggu Loket",
					{
						PlotIndex = plotIndex,
						WaitingSlot = slotIdx,
						SeatNodeName = node.Name,
					}
				)
				bindWaitingSeatOccupancy(seat, node)
			end
		end
	else
		-- seating_level == 0: gunakan KursiTunggu1..4 statis di CreatorStoreProps
		local csp = plot:FindFirstChild("CreatorStoreProps")
		for i = 1, 4 do
			local chairModel = csp and csp:FindFirstChild("KursiTunggu" .. tostring(i))
			local mesh = chairModel and chairModel:FindFirstChildWhichIsA("BasePart", true)
			local node = nodes[i]
			if mesh and node then
				local bottomY = mesh.Position.Y - mesh.Size.Y * 0.5
				local topY = bottomY + SeatsConfig.PlasticChairMeshSeatFromBottom
				local look = flatUnit(node.CFrame.LookVector, mesh.CFrame.LookVector)
				local seat = registerSeatInstance(
					container,
					string.format("WaitingSeat_%02d", i),
					topY,
					Vector3.new(mesh.Position.X, topY, mesh.Position.Z),
					look,
					"waiting",
					"Kursi Tunggu Loket",
					{
						PlotIndex = plotIndex,
						WaitingSlot = i,
						SeatNodeName = node.Name,
					}
				)
				bindWaitingSeatOccupancy(seat, node)
			end
		end
	end
end

local function setupPlotSeats(plot: Model, plotIndex: number)
	if plotSeatConns[plot] then
		for _, c in ipairs(plotSeatConns[plot]) do
			c:Disconnect()
		end
	end
	local conns: { RBXScriptConnection } = {}
	plotSeatConns[plot] = conns

	local genFolder = plot:FindFirstChild("GeneratedSeats")
	if genFolder then
		genFolder:Destroy()
	end
	local newGen = Instance.new("Folder")
	newGen.Name = "GeneratedSeats"
	newGen.Parent = plot

	-- 1. Kursi Kasir (Counter_1..3)
	for cIdx = 1, 3 do
		local cFolder = PlotService.getCounterFolder(plotIndex, cIdx)
		if cFolder then
			local oldSeat = cFolder:FindFirstChild("CashierSeat")
			if oldSeat then
				oldSeat:Destroy()
			end
			local cashierCf, empSpot = computeCanonicalCashierSeatCFrame(cFolder)
			if cashierCf and empSpot then
				if cIdx == 1 then
					alignPlotCashierChairVisual(plot, cashierCf, empSpot)
				end
				registerSeatInstance(
					cFolder,
					"CashierSeat",
					cashierCf.Position.Y,
					cashierCf.Position,
					cashierCf.LookVector,
					"cashier",
					"Kursi Kasir Loket " .. tostring(cIdx),
					{
						PlotIndex = plotIndex,
						CounterIndex = cIdx,
					}
				)
			end
		end
	end

	-- 2. Kursi Sayap Ekspansi & Sofa VIP Ruang Tunggu Wing 2
	local expZones = plot:FindFirstChild("ExpansionZones")
	local wing1 = expZones and expZones:FindFirstChild("ExpansionWing_1")
	local wing2 = expZones and expZones:FindFirstChild("ExpansionWing_2")

	local w1Chair = wing1 and wing1:FindFirstChild("Wing1_ChairSeat")
	if w1Chair and w1Chair:IsA("BasePart") then
		registerSeatInstance(
			newGen,
			"Wing1_SideChairSeat",
			w1Chair.Position.Y + w1Chair.Size.Y * 0.5,
			w1Chair.Position,
			w1Chair.CFrame.LookVector,
			"interior",
			"Kursi Sayap Loket",
			{
				PlotIndex = plotIndex,
				ExpansionWing = 1,
				LinkedCounterIndex = 2,
			}
		)
	end

	local w2Chair = wing2 and wing2:FindFirstChild("Wing2_ChairSeat")
	if w2Chair and w2Chair:IsA("BasePart") then
		registerSeatInstance(
			newGen,
			"Wing2_SideChairSeat",
			w2Chair.Position.Y + w2Chair.Size.Y * 0.5,
			w2Chair.Position,
			w2Chair.CFrame.LookVector,
			"interior",
			"Kursi Sayap Loket",
			{
				PlotIndex = plotIndex,
				ExpansionWing = 2,
				LinkedCounterIndex = 3,
			}
		)
	end

	local vipSofa = wing2 and wing2:FindFirstChild("Wing2_VipSofaSeat")
	local vipBack = wing2 and wing2:FindFirstChild("Wing2_VipSofaBack")
	if vipSofa and vipSofa:IsA("BasePart") then
		local sofaLook = flatUnit(-vipSofa.CFrame.RightVector)
		if vipBack and vipBack:IsA("BasePart") then
			sofaLook = flatUnit(vipSofa.Position - vipBack.Position, sofaLook)
		end
		local longAxis = flatUnit(vipSofa.CFrame.LookVector)
		local topY = vipSofa.Position.Y + vipSofa.Size.Y * 0.5
		for i, offset in ipairs({ -2.4, 0.0, 2.4 }) do
			local p = vipSofa.Position + longAxis * offset + sofaLook * 0.48
			registerSeatInstance(
				newGen,
				"Wing2_VipSofa_" .. tostring(i),
				topY,
				p,
				sofaLook,
				"interior",
				"Sofa Ruang VIP",
				{
					PlotIndex = plotIndex,
					ExpansionWing = 2,
				}
			)
		end
	end

	-- 3. Kursi Tunggu Loket + pantau perubahan upgrade seating_level
	syncPlotWaitingSeats(plot, plotIndex)
	local visualMounts = plot:FindFirstChild("VisualMounts")
	local seatingMount = visualMounts and visualMounts:FindFirstChild("Seating")
	if seatingMount then
		local queued = false
		local function resync()
			if queued then
				return
			end
			queued = true
			task.defer(function()
				queued = false
				if plot.Parent then
					syncPlotWaitingSeats(plot, plotIndex)
				end
			end)
		end
		table.insert(conns, seatingMount.ChildAdded:Connect(resync))
		table.insert(conns, seatingMount.ChildRemoved:Connect(resync))
	end
end

local function buildWorldMapSeats()
	local oldFolder = Workspace:FindFirstChild(SeatsConfig.GeneratedFolderName)
	if oldFolder then
		oldFolder:Destroy()
	end

	local seatFolder = Instance.new("Folder")
	seatFolder.Name = SeatsConfig.GeneratedFolderName
	seatFolder.Parent = Workspace

	disableLegacyMapSeats()

	local exclusions = collectStaticExclusions()
	local tables = collectNearbyTables()
	local placed: { Vector3 } = {}

	local plotsFolder = Workspace:FindFirstChild("Plots")

	local function buildIgnoreList(sourceInst: Instance?): { Instance }
		local ign: { Instance } = { seatFolder }
		if plotsFolder then
			table.insert(ign, plotsFolder)
		end
		if sourceInst then
			table.insert(ign, sourceInst)
		end
		return ign
	end

	local function tryPlace(
		name: string,
		surfaceTopY: number,
		posXZ: Vector3,
		lookDir: Vector3,
		kind: SeatsConfig.SeatKind,
		label: string,
		sourceInst: Instance?,
		allowFlipBackless: boolean?
	): Seat?
		local candidate = Vector3.new(posXZ.X, surfaceTopY, posXZ.Z)
		if isExcludedByNpcOrProp(candidate, exclusions) then
			return nil
		end
		if isTooCloseToExistingSeat(candidate, placed) then
			return nil
		end

		local look = flatUnit(lookDir)
		local ignoreList = buildIgnoreList(sourceInst)
		local finalPos = candidate
		local finalLook = look

		if not hasClearLegroomAndSeatSpace(finalPos, surfaceTopY, finalLook, ignoreList) then
			if allowFlipBackless == true and hasClearLegroomAndSeatSpace(finalPos, surfaceTopY, -look, ignoreList) then
				finalLook = -look
			else
				local resolved = false
				for _, back in ipairs({ 0.24, 0.42 }) do
					local pulledBack = candidate - look * back
					if
						not isExcludedByNpcOrProp(pulledBack, exclusions)
						and not isTooCloseToExistingSeat(pulledBack, placed)
						and hasClearLegroomAndSeatSpace(pulledBack, surfaceTopY, look, ignoreList)
					then
						finalPos = pulledBack
						resolved = true
						break
					end
				end
				if not resolved then
					return nil
				end
			end
		end

		table.insert(placed, finalPos)
		return registerSeatInstance(seatFolder, name, surfaceTopY, finalPos, finalLook, kind, label, nil)
	end

	local function tryPlaceMultiAlongAxis(
		baseName: string,
		surfaceTopY: number,
		centerPos: Vector3,
		alongAxis: Vector3,
		spanLength: number,
		lookDir: Vector3,
		kind: SeatsConfig.SeatKind,
		label: string,
		forwardNudge: number?,
		sourceInst: Instance?,
		allowFlipBackless: boolean?
	)
		local axis = flatUnit(alongAxis, Vector3.new(1, 0, 0))
		local look = flatUnit(lookDir)
		local nudge = forwardNudge or 0
		local slotCount = math.clamp(math.floor((spanLength + 0.35) / 2.5), 1, 4)
		if slotCount == 1 then
			tryPlace(baseName, surfaceTopY, centerPos + look * nudge, look, kind, label, sourceInst, allowFlipBackless)
			return
		end
		local usableSpan = math.max(1.8, spanLength - 2.1)
		for i = 1, slotCount do
			local alpha = (i - 1) / (slotCount - 1) - 0.5
			local slotPos = centerPos + axis * (alpha * usableSpan) + look * nudge
			tryPlace(string.format("%s_%d", baseName, i), surfaceTopY, slotPos, look, kind, label, sourceInst, allowFlipBackless)
		end
	end

	-- 1. Dua Bangku Kayu Serambi Musholla Al-Ikhlas baru
	local mushollaSeats = buildMushollaSerambiBenches(seatFolder)
	for _, ms in ipairs(mushollaSeats) do
		table.insert(placed, ms.Position)
	end

	local map = Workspace:FindFirstChild("Map")
	local env = map and map:FindFirstChild("Environment")
	if not env then
		return
	end

	local roads = env:FindFirstChild("RoadsAndGangs")
	local landmarks = env:FindFirstChild("LandmarksKampung")
	local props = env:FindFirstChild("PropertiHidup")
	local river = env:FindFirstChild("SungaiSawahDanGapura")
	local houses = env:FindFirstChild("RumahWarga")
	local gangPolish = env:FindFirstChild("PolishingGangWarga")
	local interiors = env:FindFirstChild("HidupkanBangunan")

	-- 2. Halte Angkot Alun-Alun (BangkuHalte panjang 10.8 stud; jarak eksklusi >= 2.55 stud dari PenumpangHalte_Duduk & TasBelanja)
	local halte = roads and roads:FindFirstChild("HalteAngkot_AlunAlun")
	local bangkuHalte = halte and halte:FindFirstChild("BangkuHalte")
	if bangkuHalte and bangkuHalte:IsA("BasePart") then
		local topY = bangkuHalte.Position.Y + bangkuHalte.Size.Y * 0.5
		tryPlaceMultiAlongAxis(
			"HalteAngkot",
			topY,
			bangkuHalte.Position,
			bangkuHalte.CFrame.RightVector,
			bangkuHalte.Size.X,
			bangkuHalte.CFrame.LookVector,
			"halte",
			"Bangku Halte Angkot",
			0.18,
			bangkuHalte,
			false
		)
	end

	-- 3. Bangku Taman Creator Store Meshes/BENH (Alun-Alun x4, BangkuJalan x8, BangkuJogging x2)
	-- Sumbu panjang = LookVector (Z=6.475), sandaran di -RightVector, arah hadap depan = +RightVector,
	-- digeser maju +0.54 stud ke tengah bilah dudukan + kalibrasi tinggi dengan raycast vertikal nyata ke bilah dudukan.
	local function measureParkBenchSurfaceY(mesh: BasePart, sampleXZ: Vector3): number
		local bottomY = mesh.Position.Y - mesh.Size.Y * 0.5
		local fallbackY = bottomY + SeatsConfig.ParkBenchMeshSeatFromBottom
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Include
		rayParams.FilterDescendantsInstances = { mesh }
		rayParams.RespectCanCollide = false

		-- Mulai raycast tepat di bawah puncak sandaran (bottomY + 2.30) agar mengenai bilah dudukan datar
		local origin = Vector3.new(sampleXZ.X, bottomY + 2.30, sampleXZ.Z)
		local hit = Workspace:Raycast(origin, Vector3.new(0, -1.35, 0), rayParams)
		if hit and hit.Position.Y >= (bottomY + 1.44) and hit.Position.Y <= (bottomY + 1.92) then
			return hit.Position.Y
		end
		return fallbackY
	end

	local function mountParkBenchMeshModel(benchModel: Instance?, prefix: string, label: string)
		if not benchModel then
			return
		end
		local mesh = benchModel:FindFirstChildWhichIsA("BasePart", true)
		if not mesh then
			return
		end
		local look = flatUnit(mesh.CFrame.RightVector)
		local axis = flatUnit(mesh.CFrame.LookVector, Vector3.new(0, 0, 1))
		for idx, off in ipairs({ -1.55, 1.55 }) do
			local p = mesh.Position + axis * off + look * SeatsConfig.ParkBenchFrontOffset
			local topY = measureParkBenchSurfaceY(mesh, p)
			tryPlace(string.format("%s_%d", prefix, idx), topY, p, look, "park", label, benchModel, false)
		end
	end

	if roads then
		for i = 1, 4 do
			mountParkBenchMeshModel(roads:FindFirstChild("BangkuAlunAlun_" .. tostring(i)), "AlunAlun_" .. tostring(i), "Bangku Taman Bundaran")
		end
	end
	if props then
		for i = 1, 8 do
			mountParkBenchMeshModel(props:FindFirstChild("BangkuJalan_" .. tostring(i)), "BangkuJalan_" .. tostring(i), "Bangku Trotoar Kampung")
		end
	end

	-- 4. Pos Ronda Utama RT 04 & Poskamling Gg. Melati:
	-- Duduk di bibir tepi luar panggung dipan yang terbuka (tanpa pagar) menghadap ke luar sehingga betis & sepatu menjuntai bebas!
	if landmarks then
		local posRonda = landmarks:FindFirstChild("PosRondaUtama_RT04")
		if posRonda then
			-- Lantai dipan (-30, 2.28, 79.367) sz=[14.52, 0.44, 10.34] -> topY = 2.50, bibir depan utara terbuka di Z = 74.197
			local frontLipZ = 74.197 + SeatsConfig.DeckEdgeLipInset
			local rondaSpots = {
				{ pos = Vector3.new(-35.0, 2.50, frontLipZ), look = Vector3.new(0, 0, -1) },
				{ pos = Vector3.new(-32.5, 2.50, frontLipZ), look = Vector3.new(0, 0, -1) },
			}
			for i, sp in ipairs(rondaSpots) do
				tryPlace("PosRondaRT04_" .. tostring(i), 2.50, sp.pos, sp.look, "ronda", "Bibir Dipan Pos Ronda RT 04", posRonda, false)
			end
		end

		local poskamling = landmarks:FindFirstChild("Poskamling_GgMelati")
		if poskamling then
			-- Lantai dipan (-153.674, 1.955, 88) sz=[12.87(Z), 0.39, 9.165(X)] -> topY = 2.15, bibir depan barat terbuka di X = -158.257
			local frontLipX = -158.257 + SeatsConfig.DeckEdgeLipInset
			local melatiSpots = {
				{ pos = Vector3.new(frontLipX, 2.15, 83.8), look = Vector3.new(-1, 0, 0) },
				{ pos = Vector3.new(frontLipX, 2.15, 91.8), look = Vector3.new(-1, 0, 0) },
			}
			for i, sp in ipairs(melatiSpots) do
				tryPlace("PoskamlingMelati_" .. tostring(i), 2.15, sp.pos, sp.look, "ronda", "Bibir Dipan Poskamling Melati", poskamling, false)
			end
		end

		-- Taman Jogging + Gazebo Pondok (bibir luar utara Z=23 & selatan Z=11 agar kaki menjuntai bebas di luar panggung)
		local tamanJog = landmarks:FindFirstChild("TamanJoggingOlahraga")
		if tamanJog then
			for i = 1, 2 do
				mountParkBenchMeshModel(tamanJog:FindFirstChild("BangkuJogging_" .. tostring(i)), "BangkuJogging_" .. tostring(i), "Bangku Taman Olahraga")
			end
			local gazebo = tamanJog:FindFirstChild("GazeboTamanJogging")
			if gazebo then
				-- Panggung pondok (-228, 2.92, 17) sz=[11, 1, 12] -> topY = 3.42, bibir utara Z=23.0, bibir selatan Z=11.0
				local northLipZ = 23.0 - SeatsConfig.DeckEdgeLipInset
				local southLipZ = 11.0 + SeatsConfig.DeckEdgeLipInset
				tryPlace("GazeboJogging_1", 3.42, Vector3.new(-228.0, 3.42, northLipZ), Vector3.new(0, 0, 1), "park", "Saung Taman Olahraga", gazebo, false)
				tryPlace("GazeboJogging_2", 3.42, Vector3.new(-228.0, 3.42, southLipZ), Vector3.new(0, 0, -1), "park", "Saung Taman Olahraga", gazebo, false)
			end
		end

		-- Lapangan Tenis RW (blok tebal X=1.8 -> forwardNudge +0.36) & Lapangan Bulutangkis
		local tenis = landmarks:FindFirstChild("LapanganTenisRW")
		local bangkuTenis = tenis and tenis:FindFirstChild("BangkuPemainTenis")
		if bangkuTenis and bangkuTenis:IsA("BasePart") then
			tryPlaceMultiAlongAxis(
				"BangkuTenis",
				bangkuTenis.Position.Y + bangkuTenis.Size.Y * 0.5,
				bangkuTenis.Position,
				Vector3.new(0, 0, 1),
				bangkuTenis.Size.Z,
				Vector3.new(1, 0, 0),
				"park",
				"Bangku Lapangan Tenis",
				0.36,
				bangkuTenis,
				false
			)
		end

		local bangkuBadminton = landmarks:FindFirstChild("BangkuPenontonBadminton")
		local dudukanBadminton = bangkuBadminton and bangkuBadminton:FindFirstChild("Dudukan")
		if dudukanBadminton and dudukanBadminton:IsA("BasePart") then
			tryPlaceMultiAlongAxis(
				"BangkuBadminton",
				dudukanBadminton.Position.Y + dudukanBadminton.Size.Y * 0.5,
				dudukanBadminton.Position,
				Vector3.new(0, 0, 1),
				dudukanBadminton.Size.X,
				Vector3.new(1, 0, 0), -- Menghadap timur ke lapangan bulutangkis (X=208)
				"park",
				"Bangku Penonton Bulutangkis",
				0.12,
				bangkuBadminton,
				true
			)
		end

		-- Taman Warga Selatan (blok tebal 1.6 -> forwardNudge +0.26 agar betis di luar sisi depan blok)
		local tamanSel = landmarks:FindFirstChild("TamanWargaSelatan")
		if tamanSel then
			for i = 1, 2 do
				local b = tamanSel:FindFirstChild("BangkuTamanSel" .. tostring(i))
				if b and b:IsA("BasePart") then
					local lookToCenter = flatUnit(Vector3.new(-62 - b.Position.X, 0, 0), Vector3.new(1, 0, 0))
					tryPlaceMultiAlongAxis(
						"BangkuTamanSel_" .. tostring(i),
						b.Position.Y + b.Size.Y * 0.5,
						b.Position,
						Vector3.new(0, 0, 1),
						b.Size.X,
						lookToCenter,
						"park",
						"Bangku Taman Selatan",
						0.26,
						b,
						false
					)
				end
			end
		end

		-- 5. Warung Kopi Bu Tini (bangku kayu tanpa sandaran: hadap barat -X ke pelataran kopi bebas GalonAirBiru & tembok timur),
		-- Warteg Bahari, Kursi Rotan Pangkas (+0.56 maju keluar rok depan rotan), Balai Desa Joglo (hadap tengah pendopo)
		local bangkuBuTini = landmarks:FindFirstChild("BangkuWarungBuTini")
		local dudukanBuTini = bangkuBuTini and bangkuBuTini:FindFirstChild("Dudukan")
		if dudukanBuTini and dudukanBuTini:IsA("BasePart") then
			tryPlaceMultiAlongAxis(
				"BangkuWarungBuTini",
				dudukanBuTini.Position.Y + dudukanBuTini.Size.Y * 0.5,
				dudukanBuTini.Position,
				Vector3.new(0, 0, 1),
				dudukanBuTini.Size.X,
				Vector3.new(-1, 0, 0), -- Menghadap barat ke area ngopi terbuka (bebas galon air & pilar timur)
				"warung",
				"Bangku Warung Bu Tini",
				0.12,
				bangkuBuTini,
				true
			)
		end

		local warungBuTini = landmarks:FindFirstChild("WarungKopiBuTini")
		if warungBuTini then
			local idx = 0
			for _, d in ipairs(warungBuTini:GetDescendants()) do
				if d:IsA("Seat") then
					idx += 1
					tryPlace(
						"KursiWarungBuTini_" .. tostring(idx),
						d.Position.Y + d.Size.Y * 0.5,
						d.Position,
						d.CFrame.LookVector,
						"warung",
						"Kursi Warung Bu Tini",
						d.Parent,
						false
					)
				end
			end
		end

		local warteg = landmarks:FindFirstChild("WartegBahariKampung")
		if warteg then
			local idx = 0
			for _, d in ipairs(warteg:GetDescendants()) do
				if d:IsA("Seat") then
					idx += 1
					local look = flatUnit(d.CFrame.LookVector)
					-- Mundurkan -0.22 stud di atas papan bangku warteg agar lutut bebas dari ambang meja saji warteg
					tryPlace(
						"BangkuWarteg_" .. tostring(idx),
						d.Position.Y + d.Size.Y * 0.5,
						d.Position - look * 0.22,
						look,
						"warung",
						"Bangku Warteg Bahari",
						d.Parent,
						false
					)
				end
			end
		end

		local pangkas = landmarks:FindFirstChild("RukoPangkasDanKelontong")
		local kursiRotan = pangkas and pangkas:FindFirstChild("KursiRotan")
		local bantalRotan = kursiRotan and kursiRotan:FindFirstChild("Bantal")
		if bantalRotan and bantalRotan:IsA("BasePart") then
			local look = flatUnit(bantalRotan.CFrame.LookVector)
			tryPlace(
				"KursiRotanTeras",
				bantalRotan.Position.Y + bantalRotan.Size.Y * 0.5,
				bantalRotan.Position + look * 0.56,
				look,
				"terrace",
				"Kursi Rotan Teras",
				kursiRotan,
				false
			)
		end

		local balaiKompleks = landmarks:FindFirstChild("KompleksBalaiDesa_Posyandu")
		if balaiKompleks then
			local pendopoCenterZ = -192.591
			local idx = 0
			for _, d in ipairs(balaiKompleks:GetDescendants()) do
				if d:IsA("Seat") and d.Parent and d.Parent.Name == "BangkuKayuPanjang" then
					idx += 1
					-- Bangku tanpa sandaran di selatan (Z=-185.1) & utara (Z=-200.1) menghadap ke meja tengah pendopo (Z=-192.6)
					local inwardLook = if d.Position.Z > pendopoCenterZ
						then Vector3.new(0, 0, -1)
						else Vector3.new(0, 0, 1)
					tryPlaceMultiAlongAxis(
						"BangkuBalaiDesa_" .. tostring(idx),
						d.Position.Y + d.Size.Y * 0.5,
						d.Position,
						d.CFrame.RightVector,
						d.Size.X,
						inwardLook,
						"interior",
						"Bangku Pendopo Balai Desa",
						0.10,
						d.Parent,
						true
					)
				end
			end
		end
	end

	-- 6. Dermaga Pemancing Kayu (geser +0.22 ke timur agar betis bebas sisi depan bangku & >2.25 stud dari Pak Darto)
	local dermaga = river and river:FindFirstChild("DermagaPemancingKayu")
	local bangkuPancing = dermaga and dermaga:FindFirstChild("BangkuPemancing")
	if bangkuPancing and bangkuPancing:IsA("BasePart") then
		tryPlace(
			"BangkuDermaga",
			bangkuPancing.Position.Y + bangkuPancing.Size.Y * 0.5,
			bangkuPancing.Position + Vector3.new(0.22, 0, 0),
			Vector3.new(1, 0, 0), -- Menghadap sungai timur
			"park",
			"Bangku Dermaga Sungai",
			bangkuPancing,
			false
		)
	end

	-- 7. Titik Tukar Uang (BangkuLipat Tukang Parkir & BangkuTerasMini Minimarket)
	local exPoints = map and map:FindFirstChild("ExchangePoints")
	if exPoints then
		local parkir = exPoints:FindFirstChild("tukang_parkir")
		local bangkuLipat = parkir and parkir:FindFirstChild("BangkuLipat")
		if bangkuLipat and bangkuLipat:IsA("BasePart") then
			tryPlace(
				"BangkuTukangParkir",
				bangkuLipat.Position.Y + bangkuLipat.Size.Y * 0.5,
				bangkuLipat.Position,
				bangkuLipat.CFrame.LookVector,
				"warung",
				"Bangku Pos Parkir",
				bangkuLipat,
				true
			)
		end

		local mini = exPoints:FindFirstChild("minimarket_lokal")
		local bangkuMini = mini and mini:FindFirstChild("BangkuTerasMini")
		if bangkuMini and bangkuMini:IsA("BasePart") then
			tryPlaceMultiAlongAxis(
				"BangkuMinimarket",
				bangkuMini.Position.Y + bangkuMini.Size.Y * 0.5,
				bangkuMini.Position,
				bangkuMini.CFrame.RightVector,
				bangkuMini.Size.X,
				Vector3.new(0, 0, -1),
				"terrace",
				"Bangku Teras Minimarket",
				0.12,
				bangkuMini,
				true
			)
		end
	end

	-- 8. Interior HidupkanBangunan (KursiPlastik warung penyetan/Bu Tini/warteg/pasar/balai/posyandu,
	-- SofaBank, KursiSiswa/BangkuKoridorSD, BangkuTerasPosy, BangkuRuko, TikarSaung)
	if interiors then
		local plastikIdx = 0
		for _, zone in ipairs(interiors:GetChildren()) do
			local isWarungZone = (
				zone.Name == "Interior_WarungPenyetan"
				or zone.Name == "Interior_WarungBuTini"
				or zone.Name == "Interior_WartegDanPangkas"
				or zone.Name == "Interior_PasarRakyat"
			)
			local kind: SeatsConfig.SeatKind = if isWarungZone then "warung" else "interior"
			local label = if zone.Name == "Interior_WarungPenyetan"
				then "Kursi Warung Penyetan"
				elseif zone.Name == "Interior_WarungBuTini" then "Kursi Warung Bu Tini"
				elseif zone.Name == "Interior_WartegDanPangkas" then "Kursi Warteg"
				elseif zone.Name == "Interior_PasarRakyat" then "Kursi Lapak Pasar"
				elseif zone.Name == "Interior_BalaiDesa" then "Kursi Balai Warga"
				elseif zone.Name == "Interior_PosyanduMelati" then "Kursi Posyandu"
				else "Kursi Warga"

			for _, ch in ipairs(zone:GetChildren()) do
				if ch:IsA("Model") and ch.Name == "KursiPlastik" then
					local dudukan = ch:FindFirstChild("Dudukan")
					if dudukan and dudukan:IsA("BasePart") then
						plastikIdx += 1
						local topY = dudukan.Position.Y + dudukan.Size.Y * 0.5
						local look = resolveLookTowardNearestTable(dudukan.Position, tables, dudukan.CFrame.LookVector)
						tryPlace("KursiPlastik_" .. tostring(plastikIdx), topY, dudukan.Position, look, kind, label, ch, true)
					end
				elseif ch:IsA("BasePart") and ch.Name == "SofaBank" then
					local sofaBack = zone:FindFirstChild("SofaBack")
					local look = if sofaBack and sofaBack:IsA("BasePart")
						then flatUnit(ch.Position - sofaBack.Position)
						else Vector3.new(0, 0, -1)
					local topY = ch.Position.Y + ch.Size.Y * 0.5
					-- Nasabah duduk di tengah (41.2): geser lateral +-2.58 stud (>= 2.55) & maju +0.58 agar betis di depan bantal sofa
					for i, lx in ipairs({ -2.58, 2.58 }) do
						tryPlace(
							"SofaBank_" .. tostring(i),
							topY,
							ch.Position + Vector3.new(lx, 0, 0) + look * 0.58,
							look,
							"interior",
							"Sofa Tunggu Bank",
							ch,
							false
						)
					end
				elseif ch:IsA("BasePart") and ch.Name == "KursiSiswa" then
					plastikIdx += 1
					tryPlace(
						"KursiSiswa_" .. tostring(plastikIdx),
						ch.Position.Y + ch.Size.Y * 0.5,
						ch.Position,
						Vector3.new(1, 0, 0), -- Menghadap papan tulis timur
						"interior",
						"Bangku Kelas SD",
						ch,
						false
					)
				elseif ch:IsA("Model") and (ch.Name == "BangkuKoridorSD" or ch.Name == "BangkuRuko" or string.find(ch.Name, "BangkuTerasPosy", 1, true) == 1) then
					local seatPart = ch:FindFirstChild("Dudukan") or ch:FindFirstChildWhichIsA("BasePart")
					if seatPart and seatPart:IsA("BasePart") then
						plastikIdx += 1
						local span = math.max(seatPart.Size.X, seatPart.Size.Z)
						local axis = if seatPart.Size.X >= seatPart.Size.Z then seatPart.CFrame.RightVector else seatPart.CFrame.LookVector
						local look = if seatPart.Size.X >= seatPart.Size.Z then seatPart.CFrame.LookVector else seatPart.CFrame.RightVector
						tryPlaceMultiAlongAxis(
							ch.Name .. "_" .. tostring(plastikIdx),
							seatPart.Position.Y + seatPart.Size.Y * 0.5,
							seatPart.Position,
							axis,
							span,
							look,
							"interior",
							"Bangku Tunggu",
							0.12,
							ch,
							true
						)
					end
				elseif ch:IsA("BasePart") and string.find(ch.Name, "TikarSaung_", 1, true) == 1 then
					-- Bibir depan tikar saung (-Z) menghadap keluar ke hamparan sawah agar betis tidak menembus papan lantai saung
					local topY = ch.Position.Y + ch.Size.Y * 0.5
					local frontLipOffsetZ = -(ch.Size.Z * 0.5 - SeatsConfig.DeckEdgeLipInset)
					tryPlace(
						ch.Name .. "_A",
						topY,
						ch.Position + Vector3.new(-1.5, 0, frontLipOffsetZ),
						Vector3.new(0, 0, -1),
						"park",
						"Bibir Saung Sawah",
						ch,
						false
					)
				end
			end
		end
	end

	-- 9. Kursi & Bangku Teras 42 Rumah Warga + Taman Sudut Gang
	if houses then
		local houseIdx = 0
		for _, house in ipairs(houses:GetChildren()) do
			for _, ch in ipairs(house:GetChildren()) do
				if ch:IsA("BasePart") and (ch.Name == "BangkuSerambi" or ch.Name == "BangkuKayuTeras" or ch.Name == "BangkuTeras") then
					houseIdx += 1
					local span = math.max(ch.Size.X, ch.Size.Z)
					local depth = math.min(ch.Size.X, ch.Size.Z)
					local axis = if ch.Size.X >= ch.Size.Z then ch.CFrame.RightVector else ch.CFrame.LookVector
					-- Menghadap ke luar teras menjauhi pusat massa rumah + forwardNudge agar betis bebas sisi depan bangku blok
					local housePos = if house:IsA("Model") then house:GetPivot().Position else ch.Position
					local awayFromHouse = flatUnit(ch.Position - housePos, ch.CFrame.LookVector)
					local candA = if ch.Size.X >= ch.Size.Z then flatUnit(ch.CFrame.LookVector) else flatUnit(ch.CFrame.RightVector)
					local look = if candA:Dot(awayFromHouse) >= 0 then candA else -candA
					local nudge = math.clamp(depth * 0.5 - 0.55, 0.08, 0.36)
					tryPlaceMultiAlongAxis(
						"BangkuTerasRumah_" .. tostring(houseIdx),
						ch.Position.Y + ch.Size.Y * 0.5,
						ch.Position,
						axis,
						span,
						look,
						"terrace",
						"Bangku Teras Rumah",
						nudge,
						ch,
						false
					)
				end
			end
		end
	end

	if gangPolish then
		local terasIdx = 0
		for _, containerName in ipairs({ "HalamanRumahWarga", "TamanSudutGang" }) do
			local folder = gangPolish:FindFirstChild(containerName)
			if folder then
				for _, yard in ipairs(folder:GetChildren()) do
					local setModel = yard:FindFirstChild("MejaKursiTeras")
					if setModel then
						local isGarden = (containerName == "TamanSudutGang")
						local kursiParts: { BasePart } = {}
						local sumPos = Vector3.zero
						local partCount = 0
						for _, p in ipairs(setModel:GetChildren()) do
							if p:IsA("BasePart") then
								if p.Name == "KursiTeras" then
									table.insert(kursiParts, p)
								else
									sumPos += p.Position
									partCount += 1
								end
							end
						end
						local tableCenter = if partCount > 0 then (sumPos / partCount) else setModel:GetPivot().Position
						for _, kp in ipairs(kursiParts) do
							terasIdx += 1
							local look = flatUnit(tableCenter - kp.Position, kp.CFrame.LookVector)
							-- Tarik fisik KursiTeras menjauhi meja (seperti kursi ditarik sebelum duduk) agar ruang kaki di depan meja lega
							shiftChairAwayFromTable(kp, -look, { setModel, seatFolder })
							local pulledSeatPos = kp.Position - look * SeatsConfig.TerraceChairPullback
							tryPlace(
								"KursiTeras_" .. tostring(terasIdx),
								kp.Position.Y + kp.Size.Y * 0.5,
								pulledSeatPos,
								look,
								if isGarden then "park" else "terrace",
								if isGarden then "Kursi Taman Gang" else "Kursi Teras Warga",
								kp,
								false
							)
						end
					end
				end
			end
		end
	end
end

local function isExpansionWingOpen(plot: Model, wingNum: number): boolean
	local expZones = plot:FindFirstChild("ExpansionZones")
	local wingName = if wingNum == 1 then "ExpansionWing_1" else "ExpansionWing_2"
	local floorName = if wingNum == 1 then "Wing1_Floor" else "Wing2_Floor"
	local wing = expZones and expZones:FindFirstChild(wingName)
	local floor = wing and wing:FindFirstChild(floorName)
	if floor and floor:IsA("BasePart") then
		return floor.Transparency < 0.85
	end
	return false
end

local function unseatHumanoidCleanly(hum: Humanoid)
	local currentSeat = hum.SeatPart
	if currentSeat then
		local weld = currentSeat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	if hum.Sit then
		hum.Sit = false
	end
end

local function sitHumanoidOnSeat(hum: Humanoid, hrp: BasePart, seat: Seat, isCashier: boolean): boolean
	if seat.Occupant == hum then
		return true
	end
	if seat.Occupant ~= nil or seat.Disabled then
		return false
	end

	unseatHumanoidCleanly(hum)

	local scaleFactor = math.clamp(hrp.Size.Y / 2.0, 0.65, 1.45)
	local desiredOffsetY = if isCashier
		then (SeatsConfig.CashierHipAboveSeatCenter * scaleFactor)
		else (seat.Size.Y * 0.5 + SeatsConfig.DefaultHipAboveSurface * scaleFactor)

	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = seat.CFrame * CFrame.new(0, desiredOffsetY, 0)

	seat:Sit(hum)

	-- Kalibrasi SeatWeld agar posisi vertikal & arah hadap HRP 100% akurat di server & semua klien lain
	local weld = seat:FindFirstChild("SeatWeld")
	if weld and weld:IsA("Weld") then
		local rot = CFrame.Angles(-math.pi * 0.5, 0, 0)
		weld.C0 = CFrame.new(0, desiredOffsetY, 0) * rot
		weld.C1 = rot
	end

	return seat.Occupant == hum
end

local function cIndexHasNpcEmployee(counterFolder: Instance, counterIndex: number): boolean
	if counterIndex >= 2 and counterFolder:GetAttribute("HasEmployee") == true then
		return true
	end
	return false
end

local function handleSeatActionRemote(player: Player, rawAction: any, rawTarget: any)
	if typeof(rawAction) ~= "string" or #rawAction > 24 then
		return
	end

	local now = os.clock()
	if rawAction == "stand" then
		local prevStand = lastStandAt[player] or 0
		if now - prevStand < 0.05 then
			return
		end
		lastStandAt[player] = now

		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			unseatHumanoidCleanly(hum)
		end
		return
	end

	local prev = lastActionAt[player] or 0
	if now - prev < SeatsConfig.RateLimitSec then
		return
	end
	lastActionAt[player] = now

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") or not isFiniteVector3(hrp.Position) then
		return
	end

	if rawAction == "sit_cashier" then
		if typeof(rawTarget) ~= "number" or rawTarget ~= rawTarget then
			return
		end
		local counterIndex = math.floor(rawTarget)
		if counterIndex ~= rawTarget or counterIndex < 1 or counterIndex > 3 then
			return
		end

		local plotIndex = PlotService.getPlayerPlotIndex(player)
		if not plotIndex then
			return
		end
		local behindOk = PlotService.isPlayerBehindOwnCounter(player, counterIndex)
		if not behindOk then
			return
		end

		local cFolder = PlotService.getCounterFolder(plotIndex, counterIndex)
		if not cFolder then
			return
		end
		if cIndexHasNpcEmployee(cFolder, counterIndex) then
			return
		end
		if counterIndex >= 2 and cFolder:GetAttribute("CounterUnlocked") == false then
			return
		end

		local cashierSeat = cFolder:FindFirstChild("CashierSeat")
		if cashierSeat and cashierSeat:IsA("Seat") then
			sitHumanoidOnSeat(hum, hrp, cashierSeat, true)
		end
		return
	end

	if rawAction == "sit" then
		local seat: Seat? = nil
		if typeof(rawTarget) == "Instance" and rawTarget:IsA("Seat") then
			seat = rawTarget
		elseif typeof(rawTarget) == "string" and #rawTarget <= 64 then
			seat = seatsById[rawTarget]
		end

		if not seat or not seat:IsDescendantOf(Workspace) or not CollectionService:HasTag(seat, SeatsConfig.TagName) then
			return
		end
		if seat.Occupant ~= nil and seat.Occupant ~= hum then
			return
		end

		-- Cek jarak & beda tinggi server-authoritative
		local delta = hrp.Position - seat.Position
		local distXZ = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
		if distXZ > SeatsConfig.ServerMaxSitDist or math.abs(delta.Y) > 6.5 then
			return
		end

		local kind = tostring(seat:GetAttribute("SeatKind") or "")
		local seatPlotIdx = seat:GetAttribute("PlotIndex")
		if typeof(seatPlotIdx) == "number" then
			local plot = PlotService.getPlotModel(seatPlotIdx)
			if not plot then
				return
			end

			local expWing = seat:GetAttribute("ExpansionWing")
			if typeof(expWing) == "number" and not isExpansionWingOpen(plot, expWing) then
				return
			end

			local linkedCounter = seat:GetAttribute("LinkedCounterIndex")
			if typeof(linkedCounter) == "number" then
				local lc = PlotService.getCounterFolder(seatPlotIdx, linkedCounter)
				if lc and lc:GetAttribute("HasEmployee") == true then
					return
				end
			end

			if kind == "cashier" then
				local cIdx = tonumber(seat:GetAttribute("CounterIndex")) or 1
				local owner = PlotService.getPlotOwner(seatPlotIdx)
				-- Bila plot dimiliki pemain, hanya pemiliknya yang boleh duduk di kursi kasir & harus dari belakang meja
				if owner ~= nil and owner ~= player then
					return
				end
				if owner == player then
					local okBehind = PlotService.isPlayerBehindOwnCounter(player, cIdx)
					if not okBehind then
						return
					end
				end
				local cFolder = PlotService.getCounterFolder(seatPlotIdx, cIdx)
				if cFolder and (cIndexHasNpcEmployee(cFolder, cIdx) or (cIdx >= 2 and cFolder:GetAttribute("CounterUnlocked") == false)) then
					return
				end
			elseif kind == "waiting" then
				local nodeName = seat:GetAttribute("SeatNodeName")
				if typeof(nodeName) == "string" and nodeName ~= "" then
					local seatNodes = plot:FindFirstChild("SeatNodes")
					local node = seatNodes and seatNodes:FindFirstChild(nodeName)
					if node and node:GetAttribute("NpcOccupantId") ~= nil then
						return
					end
				end
			end
		end

		sitHumanoidOnSeat(hum, hrp, seat, kind == "cashier")
	end
end

function SeatService.cleanupPlayer(player: Player)
	lastActionAt[player] = nil
	lastStandAt[player] = nil
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		unseatHumanoidCleanly(hum)
	end
end

function SeatService.getTotalSeatCount(): number
	local count = 0
	for _ in pairs(seatsById) do
		count += 1
	end
	return count
end

function SeatService.dispatchForTest(player: Player, resetRateLimit: boolean?, ...: any): (boolean, string?)
	if not RunService:IsStudio() then
		return false, "studio only"
	end
	if resetRateLimit == true then
		lastActionAt[player] = nil
		lastStandAt[player] = nil
	end
	local packed = table.pack(...)
	local ok, err = pcall(function()
		handleSeatActionRemote(player, packed[1], packed[2])
	end)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

function SeatService.init(remotesFolder: Folder?)
	if initialized then
		return
	end
	initialized = true

	buildWorldMapSeats()

	for pIdx = 1, 6 do
		local plot = PlotService.getPlotModel(pIdx)
		if plot then
			setupPlotSeats(plot, pIdx)
		end
	end

	local folder = remotesFolder or (ReplicatedStorage:FindFirstChild(RemotesContract.FolderName) :: Folder?)
	if folder then
		local remoteName = ((RemotesContract.ClientToServer :: any).RequestSeatAction :: string?) or "RequestSeatAction"
		local remote = folder:FindFirstChild(remoteName)
		if not remote then
			local created = Instance.new("RemoteEvent")
			created.Name = remoteName
			created.Parent = folder
			remote = created
		end
		if remote and remote:IsA("RemoteEvent") then
			table.insert(seatConns, remote.OnServerEvent:Connect(handleSeatActionRemote))
		end
	end

	table.insert(seatConns, Players.PlayerRemoving:Connect(SeatService.cleanupPlayer))
end

return SeatService
