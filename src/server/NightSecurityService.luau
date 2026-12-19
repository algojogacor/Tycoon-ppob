--!strict
-- NightSecurityService.luau
-- Pemilik server Item 10 (Rolling Door fisik 6 plot, Kasur Istirahat 6 plot, risiko kemalingan malam,
-- status Ngantuk/Tired melewati subuh 05:30, tidur solo vs multiplayer 6-plot aman)
-- serta prop 3D non-greybox ATM_BankKampung di teras samping Bank Kampung Harapan (Item 7).
-- 100% server-authoritative: validasi jarak, kepemilikan plot, rate-limit, & dispatchForTest untuk fuzzing.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local NightConfig = require(ReplicatedStorage.Shared.Config.NightConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local PlotService = require(script.Parent.PlotService)
local WorldCycleService = require(script.Parent.WorldCycleService)

local cachedMonetizationService: any = nil
local function getMonetizationService(): any
	if not cachedMonetizationService then
		local mod = script.Parent:FindFirstChild("MonetizationService")
		if mod and mod:IsA("ModuleScript") then
			local ok, svc = pcall(require, mod)
			if ok and typeof(svc) == "table" then
				cachedMonetizationService = svc
			end
		end
	end
	return cachedMonetizationService
end

local function isCoffeeBuffActive(player: Player): boolean
	local mon = getMonetizationService()
	if mon and typeof(mon.getCoffeeBuffRemainingSec) == "function" then
		local ok, rem = pcall(mon.getCoffeeBuffRemainingSec, player)
		if ok and typeof(rem) == "number" and rem > 0 then
			return true
		end
	end
	return (tonumber(player:GetAttribute("CoffeeBuffExpiresAt")) or 0) > os.time()
end

local function hasRollingAutoPass(player: Player): boolean
	local mon = getMonetizationService()
	if mon and typeof(mon.hasPass) == "function" then
		local ok, res = pcall(mon.hasPass, player, "rolling_auto")
		if ok and res == true then
			return true
		end
	end
	return player:GetAttribute("HasRollingAuto") == true
end

local NightSecurityService = {}

type StaticBayPart = {
	part: BasePart,
	origTrans: number,
	origCollide: boolean,
}

type DoorBayRig = {
	bayKey: string,
	folder: Folder,
	boxPart: Part,
	barrier: Part,
	staticParts: { StaticBayPart },
	slats: { Part },
	bottomParts: { Part },
	padlockParts: { Part },
	yawDeg: number,
	floorTopY: number,
	openTopY: number,
	ceilingY: number,
	openWidth: number,
	installed: boolean,
}

type RollingDoorRig = {
	plotIndex: number,
	model: Model,
	barrier: Part,
	bays: { [string]: DoorBayRig },
	bayOrder: { DoorBayRig },
	controlBox: Part,
	statusLed: Part,
	prompt: ProximityPrompt,
	originCf: CFrame,
	openTopY: number,
	floorTopY: number,
	doorZ: number,
	openCenterX: number,
	expansionTier: number,
	closed: boolean,
}

type KasurRig = {
	plotIndex: number,
	model: Model,
	anchor: Part,
	prompt: ProximityPrompt,
}

type ATMRig = {
	model: Model,
	basePart: Part,
	screenPart: Part,
	ledPart: Part,
	slotLedPart: Part?,
	promptAnchor: Part,
	prompt: ProximityPrompt,
	pillLabel: TextLabel?,
	bodyLabel: TextLabel?,
	footerLabel: TextLabel?,
	screenBg: Frame?,
	pillFrame: Frame?,
	errorToken: number,
}

type PlayerNightRuntime = {
	joinedAt: number,
	lastRestedCycleDay: number,
	tiredLevel: number,
	sleepingInFlight: boolean,
	lastDoorToggleAt: number,
	lastSleepAt: number,
	lastSyncReqAt: number,
	lastBurglaryLoss: number,
	totalNightsSlept: number,
	charConn: RBXScriptConnection?,
}

local initialized = false
local remotesFolder: Folder? = nil
local rng = Random.new()

local plotDoors: { [number]: RollingDoorRig } = {}
local plotBeds: { [number]: KasurRig } = {}
local plotDoorClosed: { [number]: boolean } = {}
local playerRuntime: { [Player]: PlayerNightRuntime } = {}
local atmRig: ATMRig? = nil

-- Override deterministik khusus Studio QA (nil di produksi; tidak pernah aktif di server live)
local forceBurglaryOverrideForTest: boolean? = nil

-- Lazy-resolve TransactionService agar tidak menciptakan siklus require di boot DAG
local cachedTxService: any = nil
local function getTransactionService(): any
	if cachedTxService ~= nil then
		return cachedTxService
	end
	local mod = script.Parent:FindFirstChild("TransactionService")
	if mod and mod:IsA("ModuleScript") then
		local ok, svc = pcall(require, mod)
		if ok and typeof(svc) == "table" then
			cachedTxService = svc
			return svc
		end
	end
	return nil
end

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	transparency: number?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = canCollide
	p.CanQuery = canCollide or (p.Transparency < 0.98)
	p.CanTouch = false
	p.CastShadow = p.Transparency < 0.95
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function computeLocalBounds(originCf: CFrame, inst: Instance): (Vector3?, Vector3?)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local found = false

	local function visit(obj: Instance)
		if obj:IsA("BasePart") and obj.Transparency < 0.95 then
			found = true
			local cf, half = obj.CFrame, obj.Size * 0.5
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local wp = cf:PointToWorldSpace(Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
						local lp = originCf:PointToObjectSpace(wp)
						if lp.X < minX then minX = lp.X end
						if lp.Y < minY then minY = lp.Y end
						if lp.Z < minZ then minZ = lp.Z end
						if lp.X > maxX then maxX = lp.X end
						if lp.Y > maxY then maxY = lp.Y end
						if lp.Z > maxZ then maxZ = lp.Z end
					end
				end
			end
		end
	end

	visit(inst)
	for _, d in ipairs(inst:GetDescendants()) do
		visit(d)
	end

	if not found then
		return nil, nil
	end
	return Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
end

local function measurePlotRukoFloor(plot: Model, originCf: CFrame): (Vector3, Vector3, number)
	local floor = plot:FindFirstChild("LantaiKeramikUtama", true)
	if floor and floor:IsA("BasePart") then
		local fMin, fMax = computeLocalBounds(originCf, floor)
		if fMin and fMax then
			return fMin, fMax, fMax.Y
		end
	end
	-- Fallback aman jika struktur dev/mock belum punya LantaiKeramikUtama
	local fMin = Vector3.new(-25.5, 0.20, -13.5)
	local fMax = Vector3.new(7.5, 0.42, 15.0)
	return fMin, fMax, fMax.Y
end

local function getLocalHRP(player: Player): (BasePart?, Humanoid?)
	local char = player.Character
	if not char then
		return nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return nil, nil
	end
	return hrp, hum
end

local function applyPlayerWalkSpeed(player: Player, tiredLevel: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		local targetSpeed = if isCoffeeBuffActive(player)
			then 19.2
			elseif tiredLevel > 0 then NightConfig.Tired.TiredWalkSpeed
			else NightConfig.Tired.NormalWalkSpeed
		hum.WalkSpeed = targetSpeed
	end
end

function NightSecurityService.refreshPlayerCoffeeState(player: Player)
	if not isRealPlayer(player) or not player.Parent then
		return
	end
	local rt = playerRuntime[player]
	if isCoffeeBuffActive(player) then
		if rt and rt.tiredLevel > 0 then
			rt.tiredLevel = 0
			player:SetAttribute("TiredLevel", 0)
			local plotIndex = PlotService.getPlayerPlotIndex(player)
			syncNightStateToEconomy(player, rt, plotIndex)
			local txSvc = getTransactionService()
			if txSvc and typeof(txSvc.onPlayerTiredChanged) == "function" then
				pcall(txSvc.onPlayerTiredChanged, player, 0)
			end
			fireNightStateSync(player, nil)
		end
		applyPlayerWalkSpeed(player, 0)
	else
		applyPlayerWalkSpeed(player, if rt then rt.tiredLevel else 0)
	end
end

function NightSecurityService.applyRollingDoorColor(plotIndex: number, colorKey: string)
	local rig = plotDoors[plotIndex]
	if not rig or not rig.model.Parent then
		return
	end
	local opt = MonetizationConfig.getRollingColor(colorKey)
	for _, bay in ipairs(rig.bayOrder) do
		if bay.boxPart and bay.boxPart.Parent then
			bay.boxPart.Color = opt.boxCream
		end
		for idx, slat in ipairs(bay.slats) do
			if slat.Parent then
				slat.Color = if idx % 2 == 0 then opt.slatLight else opt.slatShade
			end
		end
		for _, bp in ipairs(bay.bottomParts) do
			if bp.Parent and bp.Name ~= "Gembok" then
				bp.Color = opt.trim
			end
		end
	end
	rig.model:SetAttribute("RollingColorKey", opt.key)
end

local function syncNightStateToEconomy(player: Player, rt: PlayerNightRuntime, plotIndex: number?)
	local closed = if plotIndex then (plotDoorClosed[plotIndex] == true) else false
	local nightPayload = {
		lastSleptDay = rt.lastRestedCycleDay,
		tiredLevel = rt.tiredLevel,
		rollingDoorClosed = closed,
		lastBurglaryLoss = rt.lastBurglaryLoss,
		totalNightsSlept = rt.totalNightsSlept,
	}

	local econAny: any = EconomyService
	if typeof(econAny.setNightState) == "function" then
		pcall(econAny.setNightState, player, nightPayload)
	else
		local data: any = EconomyService.getPlayerData(player)
		if typeof(data) == "table" then
			data.nightState = nightPayload
		end
	end
end

local function fireNightStateSync(player: Player, sleepEvent: { [string]: any }?)
	if not isRealPlayer(player) or not player.Parent or not remotesFolder then
		return
	end
	local remote = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.NightStateSync)
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end
	local rt = playerRuntime[player]
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	local closed = if plotIndex then (plotDoorClosed[plotIndex] == true) else false
	local tired = if rt then rt.tiredLevel else 0
	local clockTime = WorldCycleService.getClockTime()
	local dayIndex = WorldCycleService.getDayIndex()
	local cycleDay = WorldCycleService.getCycleDayCount()

	remote:FireClient(player, {
		plotIndex = plotIndex,
		rollingDoorClosed = closed,
		tiredLevel = tired,
		canSleepNow = NightConfig.canSleepNow(clockTime, tired),
		dayIndex = dayIndex,
		cycleDay = cycleDay,
		clockTime = math.floor(clockTime * 100) / 100,
		lastBurglaryLoss = if rt then rt.lastBurglaryLoss else 0,
		totalNightsSlept = if rt then rt.totalNightsSlept else 0,
		sleepEvent = sleepEvent,
		serverTime = os.clock(),
	})
end

-- =============================================================================
-- 1. PROP 3D: ROLLING DOOR LOKET 3-SISI + EKSPANSI (PLOT_1 .. PLOT_6, NON-GREYBOX)
-- =============================================================================

type LocalBox = {
	minX: number,
	maxX: number,
	minY: number,
	maxY: number,
	minZ: number,
	maxZ: number,
}

local function computeSinglePartLocalBox(originCf: CFrame, part: BasePart): LocalBox
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local cf = part.CFrame
	local half = part.Size * 0.5
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local wp = cf:PointToWorldSpace(Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
				local lp = originCf:PointToObjectSpace(wp)
				if lp.X < minX then minX = lp.X end
				if lp.Y < minY then minY = lp.Y end
				if lp.Z < minZ then minZ = lp.Z end
				if lp.X > maxX then maxX = lp.X end
				if lp.Y > maxY then maxY = lp.Y end
				if lp.Z > maxZ then maxZ = lp.Z end
			end
		end
	end
	return {
		minX = minX,
		maxX = maxX,
		minY = minY,
		maxY = maxY,
		minZ = minZ,
		maxZ = maxZ,
	}
end

local function isStructuralArchPart(inst: Instance, includeHiddenExpansion: boolean): boolean
	if inst.ClassName ~= "Part" then
		return false
	end
	local p = inst :: Part
	local vis = p.Transparency < 0.95
	local col = p.CanCollide
	if includeHiddenExpansion then
		local ot = p:GetAttribute("OrigTransparency")
		local oc = p:GetAttribute("OrigCanCollide")
		if typeof(ot) == "number" and ot < 0.95 then
			vis = true
		end
		if oc == true then
			col = true
		end
	end
	if not vis or not col then
		return false
	end
	local mat = p.Material
	if mat == Enum.Material.Grass or mat == Enum.Material.Fabric or mat == Enum.Material.Neon then
		return false
	end
	return true
end

local function detectPlotExpansionTier(plot: Model): number
	local expZones = plot:FindFirstChild("ExpansionZones")
	if not expZones then
		return 0
	end
	local wing2 = expZones:FindFirstChild("ExpansionWing_2")
	local w2Floor = wing2 and wing2:FindFirstChild("Wing2_Floor")
	if w2Floor and w2Floor:IsA("BasePart") and w2Floor.Transparency < 0.85 then
		return 2
	end
	local wing1 = expZones:FindFirstChild("ExpansionWing_1")
	local w1Floor = wing1 and wing1:FindFirstChild("Wing1_Floor")
	if w1Floor and w1Floor:IsA("BasePart") and w1Floor.Transparency < 0.85 then
		return 1
	end
	return 0
end

local function isBayInstalledForTier(bayKey: string, tier: number): boolean
	if bayKey == "DepanUtama" or bayKey == "SampingKiri" then
		return true
	elseif bayKey == "SampingKanan" then
		-- Saat ExpansionWing_1 terbuka (tier >= 1), bukaan kanan menjadi lorong interior ke Meja #2
		return tier == 0
	elseif bayKey == "EkspansiDepan" then
		return tier >= 1
	elseif bayKey == "EkspansiBelakang" then
		-- Saat tier == 1, archway belakang Wing 1 menghadap lahan luar sehingga wajib ditutup rolling door malam;
		-- saat tier >= 2, ExpansionWing_2 sudah menutup keliling belakang sehingga archway menjadi interior.
		return tier == 1
	end
	return true
end

local function applySingleBayStaticState(originCf: CFrame, bay: DoorBayRig, installed: boolean, closed: boolean)
	bay.installed = installed
	bay.folder:SetAttribute("BayInstalled", installed)

	if not installed then
		for _, sp in ipairs(bay.staticParts) do
			sp.part.Transparency = 1
			sp.part.CanCollide = false
			sp.part.CanQuery = false
		end
		bay.barrier.CanCollide = false
		bay.barrier.CanQuery = false
		for _, slat in ipairs(bay.slats) do
			slat.Transparency = 1
			local sg = slat:FindFirstChildOfClass("SurfaceGui")
			if sg then
				sg.Enabled = false
			end
		end
		for _, bp in ipairs(bay.bottomParts) do
			bp.Transparency = 1
		end
		for _, pad in ipairs(bay.padlockParts) do
			pad.Transparency = 1
		end
		return
	end

	for _, sp in ipairs(bay.staticParts) do
		sp.part.Transparency = sp.origTrans
		sp.part.CanCollide = sp.origCollide
		sp.part.CanQuery = sp.origCollide or sp.origTrans < 0.99
	end

	bay.barrier.CanCollide = closed
	bay.barrier.CanQuery = closed

	local rotCf = CFrame.Angles(0, math.rad(bay.yawDeg), 0)

	for _, slat in ipairs(bay.slats) do
		local lx = tonumber(slat:GetAttribute("LocalX")) or 0
		local lz = tonumber(slat:GetAttribute("LocalZ")) or 0
		local targetY = if closed
			then (tonumber(slat:GetAttribute("ClosedY")) or (bay.floorTopY + 1))
			else (tonumber(slat:GetAttribute("OpenY")) or bay.openTopY)
		slat.CFrame = originCf * CFrame.new(lx, targetY, lz) * rotCf
		slat.Transparency = if closed then 0 else 1
		local sg = slat:FindFirstChildOfClass("SurfaceGui")
		if sg then
			sg.Enabled = closed
		end
	end

	for _, bp in ipairs(bay.bottomParts) do
		local lx = tonumber(bp:GetAttribute("LocalX")) or 0
		local lz = tonumber(bp:GetAttribute("LocalZ")) or 0
		local targetY = if closed
			then (tonumber(bp:GetAttribute("ClosedY")) or (bay.floorTopY + 0.3))
			else (tonumber(bp:GetAttribute("OpenY")) or (bay.openTopY - 0.3))
		bp.CFrame = originCf * CFrame.new(lx, targetY, lz) * rotCf
		bp.Transparency = 0
	end

	for _, pad in ipairs(bay.padlockParts) do
		local lx = tonumber(pad:GetAttribute("LocalX")) or 0
		local lz = tonumber(pad:GetAttribute("LocalZ")) or 0
		local targetY = if closed
			then (tonumber(pad:GetAttribute("ClosedY")) or (bay.floorTopY + 0.3))
			else (tonumber(pad:GetAttribute("OpenY")) or (bay.openTopY - 0.3))
		pad.CFrame = originCf * CFrame.new(lx, targetY, lz) * rotCf
		pad.Transparency = if closed then 0 else 1
	end
end

local function applyRollingDoorStaticState(rig: RollingDoorRig, closed: boolean)
	rig.closed = closed
	plotDoorClosed[rig.plotIndex] = closed

	local plot = PlotService.getPlotModel(rig.plotIndex)
	local tier = if plot then detectPlotExpansionTier(plot) else rig.expansionTier
	rig.expansionTier = tier

	if plot then
		plot:SetAttribute("RollingDoorClosed", closed)
	end
	rig.model:SetAttribute("RollingDoorClosed", closed)
	rig.model:SetAttribute("ExpansionTier", tier)

	-- Perbarui prompt & lampu LED kotak kontrol
	rig.prompt.ActionText = if closed then NightConfig.Copy.OpenDoorPrompt else NightConfig.Copy.CloseDoorPrompt
	rig.prompt.ObjectText = if closed then "Rolling Door (TERTUTUP)" else "Rolling Door (TERBUKA)"
	rig.statusLed.Color = if closed then Color3.fromRGB(232, 72, 58) else Color3.fromRGB(46, 208, 114)

	for _, bay in ipairs(rig.bayOrder) do
		local inst = isBayInstalledForTier(bay.bayKey, tier)
		applySingleBayStaticState(rig.originCf, bay, inst, closed)
	end
end

type DoorBaySpec = {
	bayKey: string,
	folderName: string,
	yawDeg: number,
	upperStartPlot: Vector3,
	upperEndPlot: Vector3,
	lowerStartPlot: Vector3,
	lowerEndPlot: Vector3,
	brickTopY: number,
	floorTopY: number,
	openTopY: number,
	ceilingY: number,
	columnDepth: number,
	showStencil: boolean,
	stencilCompact: boolean,
}

local function buildSingleDoorBay(
	parentModel: Model,
	originCf: CFrame,
	spec: DoorBaySpec,
	accentColor: Color3,
	accentDark: Color3,
	creamWallColor: Color3
): DoorBayRig
	local pal = NightConfig.Palette
	local folder = Instance.new("Folder")
	folder.Name = spec.folderName
	folder:SetAttribute("BayKey", spec.bayKey)
	folder:SetAttribute("LocalYawDeg", spec.yawDeg)
	folder:SetAttribute("OpenTopY", spec.openTopY)
	folder:SetAttribute("FloorTopY", spec.floorTopY)
	folder:SetAttribute("CeilingY", spec.ceilingY)
	folder:SetAttribute("BayInstalled", true)
	folder.Parent = parentModel

	local centerPlot = (spec.upperStartPlot + spec.upperEndPlot) * 0.5
	local bayLocalCf = CFrame.new(centerPlot.X, 0, centerPlot.Z) * CFrame.Angles(0, math.rad(spec.yawDeg), 0)
	local bayWorldCf = originCf * bayLocalCf

	local u1 = bayLocalCf:PointToObjectSpace(spec.upperStartPlot).X
	local u2 = bayLocalCf:PointToObjectSpace(spec.upperEndPlot).X
	local upperMinU = math.min(u1, u2)
	local upperMaxU = math.max(u1, u2)

	local l1 = bayLocalCf:PointToObjectSpace(spec.lowerStartPlot).X
	local l2 = bayLocalCf:PointToObjectSpace(spec.lowerEndPlot).X
	local lowerMinU = math.max(upperMinU, math.min(l1, l2))
	local lowerMaxU = math.min(upperMaxU, math.max(l1, l2))

	local upperWidth = math.max(2.2, upperMaxU - upperMinU)
	local upperCenterU = (upperMinU + upperMaxU) * 0.5
	local lowerWidth = math.max(2.0, lowerMaxU - lowerMinU)
	local lowerCenterU = (lowerMinU + lowerMaxU) * 0.5
	local openHeight = math.max(7.2, spec.openTopY - spec.floorTopY)

	local staticParts: { StaticBayPart } = {}
	local function addStatic(
		name: string,
		size: Vector3,
		bx: number,
		by: number,
		bz: number,
		col: Color3,
		mat: Enum.Material,
		canCollide: boolean,
		trans: number?
	): Part
		local tr = trans or 0
		local p = makePart(
			folder,
			name,
			size,
			bayWorldCf * CFrame.new(bx, by, bz),
			col,
			mat,
			canCollide,
			tr
		)
		table.insert(staticParts, {
			part = p,
			origTrans = tr,
			origCollide = canCollide,
		})
		return p
	end

	-- 1. Boks gulungan atas (recessed rapi di antara kedua pilar, 0 z-fight & 0 tabrakan di pilar sudut!)
	local boxDepth = math.clamp(spec.columnDepth - 0.10, 0.76, 1.16)
	local boxH = 1.22
	local boxCenterY = spec.openTopY + boxH * 0.5 - 0.02
	local boxTopY = boxCenterY + boxH * 0.5
	local boxSpanW = math.max(2.0, upperWidth - 0.03)

	local boxPart = addStatic(
		"BoksGulungan",
		Vector3.new(boxSpanW, boxH, boxDepth),
		upperCenterU,
		boxCenterY,
		0,
		pal.DoorBoxCream,
		Enum.Material.Metal,
		true
	)
	addStatic(
		"LisBoksAtas",
		Vector3.new(math.max(1.8, boxSpanW - 0.02), 0.22, 0.08),
		upperCenterU,
		boxCenterY - 0.34,
		-(boxDepth * 0.5 + 0.03),
		accentDark,
		Enum.Material.SmoothPlastic,
		false
	)
	addStatic(
		"MulutBoksGulungan",
		Vector3.new(math.max(1.8, boxSpanW - 0.08), 0.12, math.min(0.48, boxDepth - 0.16)),
		upperCenterU,
		spec.openTopY - 0.03,
		0,
		pal.DoorRailMetal,
		Enum.Material.Metal,
		false
	)
	for sideIdx, sideU in ipairs({ upperMinU + 0.10, upperMaxU - 0.10 }) do
		addStatic(
			"TutupBoks_" .. tostring(sideIdx),
			Vector3.new(0.16, boxH + 0.04, boxDepth + 0.04),
			sideU,
			boxCenterY,
			0,
			pal.DoorRailMetal,
			Enum.Material.Metal,
			false
		)
	end

	-- 1B. Transom arsitektural di atas BoksGulungan sampai plafon (0 celah bocor langit, inset 0.015 anti z-fight!)
	local transomBottomY = boxTopY - 0.01
	local transomTopY = spec.ceilingY + 0.02
	local transomH = transomTopY - transomBottomY
	if transomH > 0.08 then
		local transomDepth = math.clamp(spec.columnDepth - 0.20, 0.52, 0.82)
		local transomW = math.max(2.0, upperWidth - 0.03)
		local transomMidY = (transomBottomY + transomTopY) * 0.5

		addStatic(
			"DindingTransomAtas",
			Vector3.new(transomW, transomH, transomDepth),
			upperCenterU,
			transomMidY,
			0,
			creamWallColor,
			Enum.Material.Concrete,
			true
		)
		local trimH = math.min(0.24, transomH * 0.35)
		addStatic(
			"LisTransomBawah",
			Vector3.new(math.max(1.8, transomW - 0.01), trimH, transomDepth + 0.06),
			upperCenterU,
			transomBottomY + trimH * 0.5 + 0.01,
			0,
			accentColor,
			Enum.Material.SmoothPlastic,
			false
		)
		-- Kisi ventilasi besi bovenlicht khas ruko Indonesia bila tinggi transom memadai
		if transomH >= 1.35 and transomW >= 3.2 then
			local ventW = math.clamp(transomW * 0.58, 2.2, 14.0)
			local ventH = math.clamp(transomH - 0.72, 0.55, 1.55)
			local ventY = transomBottomY + trimH + (transomH - trimH) * 0.5
			addStatic(
				"VentTransomBingkai",
				Vector3.new(ventW, ventH, transomDepth + 0.05),
				upperCenterU,
				ventY,
				0,
				pal.DoorRailMetal,
				Enum.Material.Metal,
				false
			)
			addStatic(
				"VentTransomDalam",
				Vector3.new(math.max(1.6, ventW - 0.24), math.max(0.28, ventH - 0.22), transomDepth + 0.07),
				upperCenterU,
				ventY,
				0,
				pal.DoorVentSlit,
				Enum.Material.Metal,
				false
			)
			addStatic(
				"VentTransomKisi",
				Vector3.new(math.max(1.6, ventW - 0.28), 0.08, transomDepth + 0.10),
				upperCenterU,
				ventY,
				0,
				pal.DoorBoxCream,
				Enum.Material.Metal,
				false
			)
		end
	end

	-- 2. Rel besi U-channel 2-tingkat (mengikuti fondasi bata di bawah & tiang beton di atas -> 0 celah & 0 z-fight!)
	local railGrooveInnerL = lowerMinU + 0.26
	local railGrooveInnerR = lowerMaxU - 0.26
	local splitY = math.clamp(spec.brickTopY, spec.floorTopY, spec.openTopY)
	local hasLowerStep = (splitY > spec.floorTopY + 0.25)
		and ((lowerMinU - upperMinU > 0.02) or (upperMaxU - lowerMaxU > 0.02))

	if hasLowerStep then
		local lowH = splitY - spec.floorTopY
		local upH = math.max(0.5, spec.openTopY - splitY)
		local lowWL = math.max(0.22, railGrooveInnerL - lowerMinU)
		local lowWR = math.max(0.22, lowerMaxU - railGrooveInnerR)
		local upWL = math.max(0.24, railGrooveInnerL - upperMinU)
		local upWR = math.max(0.24, upperMaxU - railGrooveInnerR)

		addStatic("RelBesiBawah_1", Vector3.new(lowWL, lowH, 0.42), (lowerMinU + railGrooveInnerL) * 0.5, spec.floorTopY + lowH * 0.5, 0, pal.DoorRailMetal, Enum.Material.Metal, true)
		addStatic("RelBesiBawah_2", Vector3.new(lowWR, lowH, 0.42), (railGrooveInnerR + lowerMaxU) * 0.5, spec.floorTopY + lowH * 0.5, 0, pal.DoorRailMetal, Enum.Material.Metal, true)
		addStatic("RelBesiAtas_1", Vector3.new(upWL, upH, 0.42), (upperMinU + railGrooveInnerL) * 0.5, splitY + upH * 0.5, 0, pal.DoorRailMetal, Enum.Material.Metal, true)
		addStatic("RelBesiAtas_2", Vector3.new(upWR, upH, 0.42), (railGrooveInnerR + upperMaxU) * 0.5, splitY + upH * 0.5, 0, pal.DoorRailMetal, Enum.Material.Metal, true)
	else
		addStatic("RelBesi_1", Vector3.new(0.26, openHeight, 0.42), lowerMinU + 0.13, spec.floorTopY + openHeight * 0.5, 0, pal.DoorRailMetal, Enum.Material.Metal, true)
		addStatic("RelBesi_2", Vector3.new(0.26, openHeight, 0.42), lowerMaxU - 0.13, spec.floorTopY + openHeight * 0.5, 0, pal.DoorRailMetal, Enum.Material.Metal, true)
	end

	for railIdx, anchorU in ipairs({ railGrooveInnerL - 0.08, railGrooveInnerR + 0.08 }) do
		for bIdx, bFrac in ipairs({ 0.46, 0.82 }) do
			addStatic(
				string.format("AngkurRel_%d_%d", railIdx, bIdx),
				Vector3.new(0.14, 0.48, 0.58),
				anchorU,
				spec.floorTopY + openHeight * bFrac,
				0,
				pal.DoorRailMetal,
				Enum.Material.Metal,
				false
			)
		end
	end

	-- 3. Penghalang kolisi server-authoritative untuk bukaan ini
	local barrier = makePart(
		folder,
		"RollingDoorBarrier",
		Vector3.new(upperWidth, openHeight, 0.44),
		bayWorldCf * CFrame.new(upperCenterU, spec.floorTopY + openHeight * 0.5, 0),
		pal.DoorRailMetal,
		Enum.Material.SmoothPlastic,
		false,
		1
	)
	barrier.CastShadow = false
	barrier:SetAttribute("BayKey", spec.bayKey)

	-- 4. Tirai 9 bilah besi bergelombang + bilah ventilasi + plakat stensil
	local curtainFolder = Instance.new("Folder")
	curtainFolder.Name = "TiraiRollingDoor"
	curtainFolder.Parent = folder

	local bottomBarH = 0.54
	local curtainSpanH = math.max(4.0, openHeight - bottomBarH)
	local slatCount = 9
	local slatH = curtainSpanH / slatCount
	-- Lebar bilah masuk ke alur U-channel (lowerMinU+0.10 .. lowerMaxU-0.10) -> 0 bocor cahaya & 0 tabrak bata!
	local slatWidth = math.max(1.8, lowerWidth - 0.20)
	local slats: { Part } = {}

	for sIdx = 1, slatCount do
		local closedY = spec.openTopY - (sIdx - 0.5) * slatH
		local openY = spec.openTopY + 0.12
		local isVent = (sIdx == 4)
		local isCorrugatedOut = (sIdx % 2 == 1)
		local bz = if isCorrugatedOut then -0.025 else 0.025
		local slatCol = if isVent
			then accentDark
			elseif isCorrugatedOut then pal.DoorSlatLight
			else pal.DoorSlatShade

		local closedWorldCf = bayWorldCf * CFrame.new(lowerCenterU, closedY, bz)
		local relPlot = originCf:ToObjectSpace(closedWorldCf)

		local slat = makePart(
			curtainFolder,
			string.format("Bilah_%02d", sIdx),
			Vector3.new(slatWidth, slatH - 0.03, if isVent then 0.16 else 0.18),
			bayWorldCf * CFrame.new(lowerCenterU, openY, bz),
			slatCol,
			Enum.Material.Metal,
			false,
			1
		)
		slat:SetAttribute("SlatIndex", sIdx)
		slat:SetAttribute("LocalX", relPlot.Position.X)
		slat:SetAttribute("LocalZ", relPlot.Position.Z)
		slat:SetAttribute("LocalYawDeg", spec.yawDeg)
		slat:SetAttribute("ClosedY", closedY)
		slat:SetAttribute("OpenY", openY)
		slat:SetAttribute("OpenTopY", spec.openTopY)

		if sIdx == 5 and spec.showStencil then
			local sg = Instance.new("SurfaceGui")
			sg.Name = "PlakatTutupGui"
			sg.Face = Enum.NormalId.Front
			sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			-- Rasio kanvas 1:1 terhadap dimensi fisik bilah (stud) agar huruf tidak tertarik pipih horizontal
			local canvasW = math.clamp(math.round(slatWidth * 64), 360, 2400)
			local canvasH = math.clamp(math.round((slatH - 0.03) * 64), 64, 140)
			sg.CanvasSize = Vector2.new(canvasW, canvasH)
			sg.LightInfluence = 0.25
			sg.Enabled = false
			sg.Parent = slat

			local bg = Instance.new("Frame")
			bg.Size = if spec.stencilCompact then UDim2.new(0.88, 0, 0.80, 0) else UDim2.new(0.46, 0, 0.80, 0)
			bg.Position = if spec.stencilCompact then UDim2.new(0.06, 0, 0.10, 0) else UDim2.new(0.27, 0, 0.10, 0)
			bg.BackgroundColor3 = accentDark
			bg.BorderSizePixel = 0
			bg.Parent = sg
			local st = Instance.new("UIStroke")
			st.Color = pal.DoorHazardYellow
			st.Thickness = 3
			st.Parent = bg
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.94, 0, 0.80, 0)
			lbl.Position = UDim2.new(0.03, 0, 0.10, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextColor3 = Color3.fromRGB(255, 250, 232)
			lbl.TextScaled = true
			lbl.TextWrapped = false
			lbl.AutoLocalize = false
			lbl.Text = if spec.stencilCompact
				then "LOKET TUTUP"
				else "ROLLING DOOR TERKUNCI • LOKET TUTUP"
			lbl.Parent = bg
		end

		table.insert(slats, slat)
	end

	-- 5. Lis bawah kuning-hitam + gagang tarik krom + rumah gembok kuningan
	local bottomFolder = Instance.new("Folder")
	bottomFolder.Name = "LisBawahRollingDoor"
	bottomFolder.Parent = folder

	local bottomClosedY = spec.floorTopY + bottomBarH * 0.5
	local bottomOpenY = spec.openTopY - bottomBarH * 0.52
	local bottomParts: { Part } = {}
	local padlockParts: { Part } = {}

	local function addBottomPart(
		name: string,
		size: Vector3,
		bu: number,
		dy: number,
		bz: number,
		col: Color3,
		mat: Enum.Material,
		isPadlock: boolean?
	): Part
		local closedWorldCf = bayWorldCf * CFrame.new(bu, bottomClosedY + dy, bz)
		local relPlot = originCf:ToObjectSpace(closedWorldCf)
		local p = makePart(
			bottomFolder,
			name,
			size,
			bayWorldCf * CFrame.new(bu, bottomOpenY + dy, bz),
			col,
			mat,
			false,
			if isPadlock then 1 else 0
		)
		p:SetAttribute("LocalX", relPlot.Position.X)
		p:SetAttribute("LocalZ", relPlot.Position.Z)
		p:SetAttribute("LocalYawDeg", spec.yawDeg)
		p:SetAttribute("ClosedY", bottomClosedY + dy)
		p:SetAttribute("OpenY", bottomOpenY + dy)
		if isPadlock then
			table.insert(padlockParts, p)
		else
			table.insert(bottomParts, p)
		end
		return p
	end

	addBottomPart("BalokLisBawah", Vector3.new(slatWidth + 0.04, bottomBarH, 0.28), lowerCenterU, 0, 0, pal.DoorHazardBlack, Enum.Material.Metal, false)

	local rawPairs = math.clamp(math.floor(slatWidth / 3.2), 2, 6)
	local stripeCount = rawPairs * 2
	local segW = (slatWidth - 0.16) / stripeCount
	for i = 1, stripeCount do
		local su = lowerCenterU - (slatWidth - 0.16) * 0.5 + (i - 0.5) * segW
		local sCol = if i % 2 == 1 then pal.DoorHazardYellow else pal.DoorHazardBlack
		addBottomPart("StripDepan_" .. tostring(i), Vector3.new(segW - 0.02, bottomBarH - 0.12, 0.04), su, 0, -0.16, sCol, Enum.Material.SmoothPlastic, false)
		addBottomPart("StripBelakang_" .. tostring(i), Vector3.new(segW - 0.02, bottomBarH - 0.12, 0.04), su, 0, 0.16, sCol, Enum.Material.SmoothPlastic, false)
	end

	local handleSpread = math.clamp(slatWidth * 0.28, 1.15, 6.2)
	local handleW = if slatWidth < 8.0 then 0.78 else 1.15
	for hIdx, hu in ipairs({ lowerCenterU - handleSpread, lowerCenterU + handleSpread }) do
		addBottomPart("GagangDepan_" .. tostring(hIdx), Vector3.new(handleW, 0.14, 0.24), hu, 0.04, -0.28, pal.DoorHandleChrome, Enum.Material.Metal, false)
		addBottomPart("GagangBelakang_" .. tostring(hIdx), Vector3.new(handleW, 0.14, 0.24), hu, 0.04, 0.28, pal.DoorHandleChrome, Enum.Material.Metal, false)
	end

	addBottomPart("RumahKunciTengah", Vector3.new(0.72, 0.36, 0.34), lowerCenterU, -0.02, -0.12, pal.DoorRailMetal, Enum.Material.Metal, false)
	addBottomPart("GembokKuningan", Vector3.new(0.44, 0.52, 0.24), lowerCenterU, -0.14, -0.31, pal.DoorPadlockBrass, Enum.Material.Metal, true)
	addBottomPart("ShackleGembok", Vector3.new(0.30, 0.26, 0.12), lowerCenterU, 0.15, -0.31, pal.DoorHandleChrome, Enum.Material.Metal, true)

	return {
		bayKey = spec.bayKey,
		folder = folder,
		boxPart = boxPart,
		barrier = barrier,
		staticParts = staticParts,
		slats = slats,
		bottomParts = bottomParts,
		padlockParts = padlockParts,
		yawDeg = spec.yawDeg,
		floorTopY = spec.floorTopY,
		openTopY = spec.openTopY,
		ceilingY = spec.ceilingY,
		openWidth = upperWidth,
		installed = true,
	}
end

local PROTECTED_PROP_NAMES: { [string]: boolean } = {
	StatusSign = true,
	Stage0_StatusSignVisual = true,
	PapanDepanKasir = true,
	PosterLayananResmi = true,
	KalenderWarga2026 = true,
	Stage0_RouterWallBox = true,
	Stage0_MCBBoxVisual = true,
	KipasAnginBerdiri = true,
	MotorWargaParkir1 = true,
	SepedaTerasLoket = true,
}

local function nudgeDoorwayPlantsClearOfSideBays(
	plot: Model,
	originCf: CFrame,
	floorTopY: number,
	leftDoorX: number,
	leftMinZ: number,
	leftMaxZ: number,
	rightDoorX: number,
	rightMinZ: number,
	rightMaxZ: number
)
	local csp = plot:FindFirstChild("CreatorStoreProps")
	local rukoArch = plot:FindFirstChild("RukoArchitecture")
	local containers: { Instance } = {}
	if csp then
		table.insert(containers, csp)
	end
	if rukoArch then
		table.insert(containers, rukoArch)
	end

	for _, container in ipairs(containers) do
		for _, ch in ipairs(container:GetChildren()) do
			if not PROTECTED_PROP_NAMES[ch.Name] and string.sub(ch.Name, 1, 11) ~= "KursiTunggu" then
				local isSmallDecor = false
				if ch:IsA("Model") then
					isSmallDecor = true
				elseif ch:IsA("MeshPart") and not ch.CanCollide then
					isSmallDecor = true
				end
				if isSmallDecor then
					local bMin, bMax = computeLocalBounds(originCf, ch)
					if bMin and bMax then
						local sx = bMax.X - bMin.X
						local sy = bMax.Y - bMin.Y
						local sz = bMax.Z - bMin.Z
						if sx <= 4.6 and sy <= 5.8 and sz <= 4.6 and bMin.Y <= (floorTopY + 1.8) then
							local shiftLocalX = 0
							if bMax.Z > (leftMinZ - 0.15) and bMin.Z < (leftMaxZ + 0.15) then
								if bMin.X < (leftDoorX + 0.42) and bMax.X > (leftDoorX - 0.42) then
									local cx = (bMin.X + bMax.X) * 0.5
									if cx >= leftDoorX then
										shiftLocalX = (leftDoorX + 0.52) - bMin.X
									else
										shiftLocalX = (leftDoorX - 0.52) - bMax.X
									end
								end
							end
							if shiftLocalX == 0 and bMax.Z > (rightMinZ - 0.15) and bMin.Z < (rightMaxZ + 0.15) then
								if bMin.X < (rightDoorX + 0.42) and bMax.X > (rightDoorX - 0.42) then
									local cx = (bMin.X + bMax.X) * 0.5
									if cx <= rightDoorX then
										shiftLocalX = (rightDoorX - 0.52) - bMax.X
									else
										shiftLocalX = (rightDoorX + 0.52) - bMin.X
									end
								end
							end

							if math.abs(shiftLocalX) > 0.01 then
								local deltaWorld = originCf.RightVector * shiftLocalX
								if ch:IsA("Model") then
									ch:PivotTo(ch:GetPivot() + deltaWorld)
								elseif ch:IsA("BasePart") then
									ch.CFrame = ch.CFrame + deltaWorld
								end
							end
						end
					end
				end
			end
		end
	end
end

local function measureCeilingAbovePoint(container: Instance?, originCf: CFrame, px: number, pz: number, floorTopY: number, includeHiddenExp: boolean, fallbackY: number): number
	if not container then
		return fallbackY
	end
	local bestY = math.huge
	for _, desc in ipairs(container:GetDescendants()) do
		if desc:IsA("BasePart") then
			local vis = desc.Transparency < 0.95
			if includeHiddenExp then
				local ot = desc:GetAttribute("OrigTransparency")
				if typeof(ot) == "number" and ot < 0.95 then
					vis = true
				end
			end
			if vis and desc.Material ~= Enum.Material.Fabric and desc.Material ~= Enum.Material.Neon then
				local b = computeSinglePartLocalBox(originCf, desc)
				local wX = b.maxX - b.minX
				local wZ = b.maxZ - b.minZ
				if (wX >= 2.0 or wZ >= 2.0)
					and px >= (b.minX - 0.45) and px <= (b.maxX + 0.45)
					and pz >= (b.minZ - 0.45) and pz <= (b.maxZ + 0.45)
					and b.minY >= (floorTopY + 8.0)
					and b.minY <= (floorTopY + 16.5)
				then
					if b.minY < bestY then
						bestY = b.minY
					end
				end
			end
		end
	end
	return if bestY < math.huge then bestY else fallbackY
end

local function buildRollingDoorForPlot(plot: Model, plotIndex: number): RollingDoorRig?
	local pg = plot:FindFirstChild("PlotGround")
	if not pg or not pg:IsA("BasePart") then
		return nil
	end
	local originCf = pg.CFrame

	local existing = plot:FindFirstChild("RollingDoorLoket")
	if existing then
		existing:Destroy()
	end

	local fMin, fMax, floorTopY = measurePlotRukoFloor(plot, originCf)
	local rukoArch = plot:FindFirstChild("RukoArchitecture")
	local INSET = 0.015

	-- -------------------------------------------------------------------------
	-- A. UKUR DINAMIS BUKAAN DEPAN, SAMPING KIRI (-X), & SAMPING KANAN (+X)
	-- -------------------------------------------------------------------------
	local flShaft: LocalBox? = nil
	local frShaft: LocalBox? = nil
	local flBrick: LocalBox? = nil
	local frBrick: LocalBox? = nil
	local maxColumnTopY = floorTopY + 13.6

	local frontProbeZ = fMin.Z + 0.55
	if rukoArch then
		for _, desc in ipairs(rukoArch:GetDescendants()) do
			if isStructuralArchPart(desc, false) then
				local b = computeSinglePartLocalBox(originCf, desc :: BasePart)
				local h = b.maxY - b.minY
				local wX = b.maxX - b.minX
				local wZ = b.maxZ - b.minZ
				local cx = (b.minX + b.maxX) * 0.5
				local nearFront = b.minZ <= (frontProbeZ + 1.9) and b.maxZ >= (frontProbeZ - 2.2)

				if nearFront and h >= 5.5 and wX <= 3.0 and wZ <= 3.0 then
					if b.maxY > maxColumnTopY then
						maxColumnTopY = b.maxY
					end
					if cx < (fMin.X + 3.8) then
						if not flShaft or b.maxX > flShaft.maxX then
							flShaft = b
						end
					elseif cx > (fMax.X - 3.8) then
						if not frShaft or b.minX < frShaft.minX then
							frShaft = b
						end
					end
				elseif nearFront and h >= 1.0 and h < 5.5 and b.minY <= (floorTopY + 1.0) and wX <= 3.6 and wZ <= 3.6 then
					if cx < (fMin.X + 3.8) then
						if not flBrick or b.maxX > flBrick.maxX then
							flBrick = b
						end
					elseif cx > (fMax.X - 3.8) then
						if not frBrick or b.minX < frBrick.minX then
							frBrick = b
						end
					end
				end
			end
		end
	end

	local doorZ = fMin.Z + 0.34
	local frontColDepth = 1.15
	if flShaft and frShaft then
		doorZ = ((flShaft.minZ + flShaft.maxZ) * 0.5 + (frShaft.minZ + frShaft.maxZ) * 0.5) * 0.5
		frontColDepth = math.min(flShaft.maxZ - flShaft.minZ, frShaft.maxZ - frShaft.minZ)
	end

	local frontUpperMinX = if flShaft then (flShaft.maxX + INSET) else (fMin.X + 0.92)
	local frontUpperMaxX = if frShaft then (frShaft.minX - INSET) else (fMax.X - 0.92)
	if frontUpperMaxX - frontUpperMinX < 10.0 then
		frontUpperMinX = fMin.X + 0.92
		frontUpperMaxX = fMax.X - 0.92
	end
	local frontLowerMinX = if flBrick then math.max(frontUpperMinX, flBrick.maxX + INSET) else frontUpperMinX
	local frontLowerMaxX = if frBrick then math.min(frontUpperMaxX, frBrick.minX - INSET) else frontUpperMaxX
	local frontBrickTopY = math.max(
		if flBrick then flBrick.maxY else floorTopY,
		if frBrick then frBrick.maxY else floorTopY
	)
	local frontCenterX = (frontUpperMinX + frontUpperMaxX) * 0.5
	local frontCeilingY = measureCeilingAbovePoint(rukoArch, originCf, frontCenterX, doorZ + 0.6, floorTopY, false, maxColumnTopY)
	local starterOpenTopY = math.min(floorTopY + 9.35, frontCeilingY - 1.24)

	-- Cari pilaster tengah / awal dinding samping kiri (-X) dan kanan (+X)
	local mlShaft: LocalBox? = nil
	local mrShaft: LocalBox? = nil
	local mlBrick: LocalBox? = nil
	local mrBrick: LocalBox? = nil

	if rukoArch and flShaft and frShaft then
		for _, desc in ipairs(rukoArch:GetDescendants()) do
			if isStructuralArchPart(desc, false) then
				local b = computeSinglePartLocalBox(originCf, desc :: BasePart)
				local wX = b.maxX - b.minX
				local cx = (b.minX + b.maxX) * 0.5
				if cx < (fMin.X + 3.8) and wX <= 3.4 and b.minZ > (flShaft.maxZ + 1.8) and b.minZ < (fMax.Z - 3.0) then
					if b.maxY >= (floorTopY + 5.0) and b.minY <= (floorTopY + 5.2) then
						if not mlShaft or b.minZ < mlShaft.minZ then
							mlShaft = b
						end
					end
				elseif cx > (fMax.X - 3.8) and wX <= 3.4 and b.minZ > (frShaft.maxZ + 1.8) and b.minZ < (fMax.Z - 3.0) then
					if b.maxY >= (floorTopY + 5.0) and b.minY <= (floorTopY + 5.2) then
						if not mrShaft or b.minZ < mrShaft.minZ then
							mrShaft = b
						end
					end
				end
			end
		end

		if not mlShaft or not mrShaft then
			for _, desc in ipairs(rukoArch:GetDescendants()) do
				if isStructuralArchPart(desc, false) then
					local b = computeSinglePartLocalBox(originCf, desc :: BasePart)
					local wX = b.maxX - b.minX
					local cx = (b.minX + b.maxX) * 0.5
					if not mlShaft and cx < (fMin.X + 3.8) and wX <= 3.4 and b.minZ > (flShaft.maxZ + 1.8) and b.minZ < (fMax.Z - 3.0) then
						if b.maxY >= (floorTopY + 2.6) and b.minY <= (floorTopY + 2.0) then
							if not mlShaft or b.minZ < mlShaft.minZ then
								mlShaft = b
							end
						end
					elseif not mrShaft and cx > (fMax.X - 3.8) and wX <= 3.4 and b.minZ > (frShaft.maxZ + 1.8) and b.minZ < (fMax.Z - 3.0) then
						if b.maxY >= (floorTopY + 2.6) and b.minY <= (floorTopY + 2.0) then
							if not mrShaft or b.minZ < mrShaft.minZ then
								mrShaft = b
							end
						end
					end
				end
			end
		end

		for _, desc in ipairs(rukoArch:GetDescendants()) do
			if isStructuralArchPart(desc, false) then
				local b = computeSinglePartLocalBox(originCf, desc :: BasePart)
				local h = b.maxY - b.minY
				local wX = b.maxX - b.minX
				local wZ = b.maxZ - b.minZ
				local cx = (b.minX + b.maxX) * 0.5
				if h >= 1.0 and h < 5.2 and b.minY <= (floorTopY + 1.0) and wX <= 3.6 and wZ <= 3.6 then
					if mlShaft and cx < (fMin.X + 3.8) and b.minZ > (flShaft.maxZ + 1.5) and b.minZ <= (mlShaft.minZ + 1.0) then
						if not mlBrick or b.minZ < mlBrick.minZ then
							mlBrick = b
						end
					elseif mrShaft and cx > (fMax.X - 3.8) and b.minZ > (frShaft.maxZ + 1.5) and b.minZ <= (mrShaft.minZ + 1.0) then
						if not mrBrick or b.minZ < mrBrick.minZ then
							mrBrick = b
						end
					end
				end
			end
		end
	end

	local pal = NightConfig.Palette
	local accentColor: Color3 = (plot:GetAttribute("AccentColor") :: any) or Color3.fromRGB(22, 132, 76)
	if typeof(accentColor) ~= "Color3" then
		accentColor = Color3.fromRGB(22, 132, 76)
	end
	local accentDark: Color3 = (plot:GetAttribute("AccentDarkColor") :: any) or pal.DoorVentBand
	if typeof(accentDark) ~= "Color3" then
		accentDark = pal.DoorVentBand
	end
	local creamWallColor = Color3.fromRGB(248, 241, 224)

	local model = Instance.new("Model")
	model.Name = "RollingDoorLoket"
	model:SetAttribute("PlotIndex", plotIndex)
	model:SetAttribute("RollingDoorClosed", false)
	model:SetAttribute("OpenTopY", starterOpenTopY)
	model:SetAttribute("FloorTopY", floorTopY)

	local bays: { [string]: DoorBayRig } = {}
	local bayOrder: { DoorBayRig } = {}
	local function registerBay(spec: DoorBaySpec): DoorBayRig
		local b = buildSingleDoorBay(model, originCf, spec, accentColor, accentDark, creamWallColor)
		bays[spec.bayKey] = b
		table.insert(bayOrder, b)
		return b
	end

	-- 1. BAY DEPAN UTAMA (-Z, yaw = 0°)
	local frontBay = registerBay({
		bayKey = "DepanUtama",
		folderName = "BayDepanUtama",
		yawDeg = 0,
		upperStartPlot = Vector3.new(frontUpperMinX, 0, doorZ),
		upperEndPlot = Vector3.new(frontUpperMaxX, 0, doorZ),
		lowerStartPlot = Vector3.new(frontLowerMinX, 0, doorZ),
		lowerEndPlot = Vector3.new(frontLowerMaxX, 0, doorZ),
		brickTopY = frontBrickTopY,
		floorTopY = floorTopY,
		openTopY = starterOpenTopY,
		ceilingY = frontCeilingY,
		columnDepth = frontColDepth,
		showStencil = true,
		stencilCompact = false,
	})
	model.PrimaryPart = frontBay.boxPart

	-- 2. BAY SAMPING KIRI (-X, yaw = +90°) & BAY SAMPING KANAN (+X, yaw = -90°)
	local leftDoorX = if flShaft then (flShaft.minX + flShaft.maxX) * 0.5 else (fMin.X + 0.55)
	local rightDoorX = if frShaft then (frShaft.minX + frShaft.maxX) * 0.5 else (fMax.X - 0.55)
	local leftUpperMinZ, leftUpperMaxZ = 0, 0
	local rightUpperMinZ, rightUpperMaxZ = 0, 0

	if flShaft and mlShaft and (mlShaft.minZ - flShaft.maxZ) >= 2.2 then
		leftDoorX = ((flShaft.minX + flShaft.maxX) * 0.5 + (mlShaft.minX + mlShaft.maxX) * 0.5) * 0.5
		local leftColDepth = math.min(flShaft.maxX - flShaft.minX, mlShaft.maxX - mlShaft.minX)
		leftUpperMinZ = flShaft.maxZ + INSET
		leftUpperMaxZ = mlShaft.minZ - INSET
		local leftLowerMinZ = if flBrick then math.max(leftUpperMinZ, flBrick.maxZ + INSET) else leftUpperMinZ
		local leftLowerMaxZ = if mlBrick then math.min(leftUpperMaxZ, mlBrick.minZ - INSET) else leftUpperMaxZ
		local leftBrickTopY = math.max(
			if flBrick then flBrick.maxY else floorTopY,
			if mlBrick then mlBrick.maxY else floorTopY
		)
		local leftMidZ = (leftUpperMinZ + leftUpperMaxZ) * 0.5
		local leftCeilingY = measureCeilingAbovePoint(rukoArch, originCf, leftDoorX + 0.55, leftMidZ, floorTopY, false, frontCeilingY)

		registerBay({
			bayKey = "SampingKiri",
			folderName = "BaySampingKiri",
			yawDeg = 90,
			upperStartPlot = Vector3.new(leftDoorX, 0, leftUpperMinZ),
			upperEndPlot = Vector3.new(leftDoorX, 0, leftUpperMaxZ),
			lowerStartPlot = Vector3.new(leftDoorX, 0, leftLowerMinZ),
			lowerEndPlot = Vector3.new(leftDoorX, 0, leftLowerMaxZ),
			brickTopY = leftBrickTopY,
			floorTopY = floorTopY,
			openTopY = math.min(starterOpenTopY, leftCeilingY - 1.24),
			ceilingY = leftCeilingY,
			columnDepth = leftColDepth,
			showStencil = true,
			stencilCompact = true,
		})
	end

	if frShaft and mrShaft and (mrShaft.minZ - frShaft.maxZ) >= 2.2 then
		rightDoorX = ((frShaft.minX + frShaft.maxX) * 0.5 + (mrShaft.minX + mrShaft.maxX) * 0.5) * 0.5
		local rightColDepth = math.min(frShaft.maxX - frShaft.minX, mrShaft.maxX - mrShaft.minX)
		rightUpperMinZ = frShaft.maxZ + INSET
		rightUpperMaxZ = mrShaft.minZ - INSET
		local rightLowerMinZ = if frBrick then math.max(rightUpperMinZ, frBrick.maxZ + INSET) else rightUpperMinZ
		local rightLowerMaxZ = if mrBrick then math.min(rightUpperMaxZ, mrBrick.minZ - INSET) else rightUpperMaxZ
		local rightBrickTopY = math.max(
			if frBrick then frBrick.maxY else floorTopY,
			if mrBrick then mrBrick.maxY else floorTopY
		)
		local rightMidZ = (rightUpperMinZ + rightUpperMaxZ) * 0.5
		local rightCeilingY = measureCeilingAbovePoint(rukoArch, originCf, rightDoorX - 0.55, rightMidZ, floorTopY, false, frontCeilingY)

		registerBay({
			bayKey = "SampingKanan",
			folderName = "BaySampingKanan",
			yawDeg = -90,
			upperStartPlot = Vector3.new(rightDoorX, 0, rightUpperMinZ),
			upperEndPlot = Vector3.new(rightDoorX, 0, rightUpperMaxZ),
			lowerStartPlot = Vector3.new(rightDoorX, 0, rightLowerMinZ),
			lowerEndPlot = Vector3.new(rightDoorX, 0, rightLowerMaxZ),
			brickTopY = rightBrickTopY,
			floorTopY = floorTopY,
			openTopY = math.min(starterOpenTopY, rightCeilingY - 1.24),
			ceilingY = rightCeilingY,
			columnDepth = rightColDepth,
			showStencil = true,
			stencilCompact = true,
		})
	end

	-- Geser sedikit tanaman pot dekoratif jika daunnya menembus garis rolling door samping
	if leftUpperMaxZ > leftUpperMinZ or rightUpperMaxZ > rightUpperMinZ then
		nudgeDoorwayPlantsClearOfSideBays(
			plot,
			originCf,
			floorTopY,
			leftDoorX,
			leftUpperMinZ,
			leftUpperMaxZ,
			rightDoorX,
			rightUpperMinZ,
			rightUpperMaxZ
		)
	end

	-- -------------------------------------------------------------------------
	-- B. BUKAAN EKSPANSI (`ExpansionWing_1` Depan Z=-13.4 & Belakang Z=+6.4)
	-- -------------------------------------------------------------------------
	local expZones = plot:FindFirstChild("ExpansionZones")
	local wing1 = expZones and expZones:FindFirstChild("ExpansionWing_1")
	local wing2 = expZones and expZones:FindFirstChild("ExpansionWing_2")

	if wing1 then
		local w1Floor = wing1:FindFirstChild("Wing1_Floor")
		local w1FrontHeader = wing1:FindFirstChild("Wing1_FrontHeader")
		local w1FrontLow = wing1:FindFirstChild("Wing1_FrontLowWall")
		local w1BackL = wing1:FindFirstChild("Wing1_BackWallL")
		local w1BackR = wing1:FindFirstChild("Wing1_BackWallR")
		local w1BackTrim = wing1:FindFirstChild("Wing1_ArchwayTrim") or wing1:FindFirstChild("Wing1_BackHeader")

		local expFloorY = floorTopY
		if w1Floor and w1Floor:IsA("BasePart") then
			expFloorY = computeSinglePartLocalBox(originCf, w1Floor).maxY
		end

		if w1FrontLow and w1FrontLow:IsA("BasePart") then
			local lowBox = computeSinglePartLocalBox(originCf, w1FrontLow)
			local hdrBox = if w1FrontHeader and w1FrontHeader:IsA("BasePart")
				then computeSinglePartLocalBox(originCf, w1FrontHeader)
				else nil
			local expFrontZ = if hdrBox then (hdrBox.minZ + hdrBox.maxZ) * 0.5 else (lowBox.minZ + lowBox.maxZ) * 0.5
			local expFrontMinX = (if frShaft then frShaft.maxX else fMax.X) + INSET
			local expFrontLowMinX = if frBrick then math.max(expFrontMinX, frBrick.maxX + INSET) else expFrontMinX
			local expFrontMaxX = lowBox.minX - INSET
			local expFrontCeilY = if hdrBox then hdrBox.minY else (expFloorY + 10.18)

			if expFrontMaxX - expFrontMinX >= 3.5 then
				registerBay({
					bayKey = "EkspansiDepan",
					folderName = "BayEkspansiDepan",
					yawDeg = 0,
					upperStartPlot = Vector3.new(expFrontMinX, 0, expFrontZ),
					upperEndPlot = Vector3.new(expFrontMaxX, 0, expFrontZ),
					lowerStartPlot = Vector3.new(expFrontLowMinX, 0, expFrontZ),
					lowerEndPlot = Vector3.new(expFrontMaxX, 0, expFrontZ),
					brickTopY = if frBrick then frBrick.maxY else expFloorY,
					floorTopY = expFloorY,
					openTopY = math.min(starterOpenTopY, expFrontCeilY - 1.20),
					ceilingY = expFrontCeilY,
					columnDepth = 0.86,
					showStencil = true,
					stencilCompact = false,
				})
			end
		end

		if w1BackL and w1BackL:IsA("BasePart") and w1BackR and w1BackR:IsA("BasePart") then
			local blBox = computeSinglePartLocalBox(originCf, w1BackL)
			local brBox = computeSinglePartLocalBox(originCf, w1BackR)
			local btBox = if w1BackTrim and w1BackTrim:IsA("BasePart")
				then computeSinglePartLocalBox(originCf, w1BackTrim)
				else nil
			local expBackZ = (blBox.minZ + blBox.maxZ) * 0.5
			local expBackMinX = blBox.maxX + INSET
			local expBackMaxX = brBox.minX - INSET
			local expBackCeilY = if btBox then btBox.minY else (expFloorY + 10.02)

			if expBackMaxX - expBackMinX >= 3.5 then
				registerBay({
					bayKey = "EkspansiBelakang",
					folderName = "BayEkspansiBelakang",
					yawDeg = 180,
					upperStartPlot = Vector3.new(expBackMinX, 0, expBackZ),
					upperEndPlot = Vector3.new(expBackMaxX, 0, expBackZ),
					lowerStartPlot = Vector3.new(expBackMinX, 0, expBackZ),
					lowerEndPlot = Vector3.new(expBackMaxX, 0, expBackZ),
					brickTopY = expFloorY,
					floorTopY = expFloorY,
					openTopY = math.min(starterOpenTopY, expBackCeilY - 1.20),
					ceilingY = expBackCeilY,
					columnDepth = 0.86,
					showStencil = true,
					stencilCompact = true,
				})
			end
		end
	end

	-- -------------------------------------------------------------------------
	-- C. KOTAK KUNCI SAKLAR UTAMA & PROXIMITY PROMPT (DI SISI DEPAN PILAR +X)
	-- -------------------------------------------------------------------------
	local ctrlX = frontUpperMaxX - 0.34
	local ctrlY = floorTopY + 3.65
	local ctrlZ = doorZ - 0.34
	local controlBox = makePart(
		model,
		"KotakKunciRollingDoor",
		Vector3.new(0.56, 1.12, 0.36),
		originCf * CFrame.new(ctrlX, ctrlY, ctrlZ),
		pal.DoorRailMetal,
		Enum.Material.Metal,
		false
	)
	local statusLed = makePart(
		model,
		"StatusLED",
		Vector3.new(0.22, 0.22, 0.12),
		originCf * CFrame.new(ctrlX, ctrlY + 0.30, ctrlZ - 0.18),
		Color3.fromRGB(46, 208, 114),
		Enum.Material.Neon,
		false
	)
	makePart(
		model,
		"TuasTarikKunci",
		Vector3.new(0.16, 0.48, 0.18),
		originCf * CFrame.new(ctrlX, ctrlY - 0.18, ctrlZ - 0.22),
		pal.DoorHandleChrome,
		Enum.Material.Metal,
		false
	)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RollingDoorPrompt"
	prompt.ActionText = NightConfig.Copy.CloseDoorPrompt
	prompt.ObjectText = NightConfig.Copy.RollingDoorObject
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.ClickablePrompt = true -- wajib true sebagai default agar tampil & bisa disentuh di HP touch-only (klien menyesuaikan per perangkat)
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false -- diaktifkan saat plot diklaim
	prompt.Parent = controlBox

	model.Parent = plot

	local initialTier = detectPlotExpansionTier(plot)
	local rig: RollingDoorRig = {
		plotIndex = plotIndex,
		model = model,
		barrier = frontBay.barrier,
		bays = bays,
		bayOrder = bayOrder,
		controlBox = controlBox,
		statusLed = statusLed,
		prompt = prompt,
		originCf = originCf,
		openTopY = starterOpenTopY,
		floorTopY = floorTopY,
		doorZ = doorZ,
		openCenterX = frontCenterX,
		expansionTier = initialTier,
		closed = false,
	}

	prompt.Triggered:Connect(function(triggerPlayer: Player)
		NightSecurityService.handleToggleRollingDoor(triggerPlayer)
	end)

	-- Pantau perubahan upgrade Perluasan Bangunan (Wing1_Floor / Wing2_Floor) secara live!
	local function onExpansionChanged()
		if plotDoors[plotIndex] == rig and rig.model.Parent then
			applyRollingDoorStaticState(rig, rig.closed)
		end
	end
	if wing1 then
		local w1f = wing1:FindFirstChild("Wing1_Floor")
		if w1f and w1f:IsA("BasePart") then
			w1f:GetPropertyChangedSignal("Transparency"):Connect(onExpansionChanged)
		end
	end
	if wing2 then
		local w2f = wing2:FindFirstChild("Wing2_Floor")
		if w2f and w2f:IsA("BasePart") then
			w2f:GetPropertyChangedSignal("Transparency"):Connect(onExpansionChanged)
		end
	end

	applyRollingDoorStaticState(rig, false)
	plotDoors[plotIndex] = rig
	return rig
end

-- =============================================================================
-- 2. PROP 3D: KASUR ISTIRAHAT LOKET (PLOT_1 .. PLOT_6, BEBAS TABRAKAN)
-- =============================================================================

type ObstacleRect = {
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
}

local function collectPlotInteriorObstacles(plot: Model, originCf: CFrame, floorTopY: number): ({ ObstacleRect }, number)
	local rects: { ObstacleRect } = {}
	local maxSeatZ = -math.huge

	local function pushBounds(inst: Instance, pad: number)
		local bMin, bMax = computeLocalBounds(originCf, inst)
		if bMin and bMax then
			-- Abaikan objek yang melayang tinggi di atas dinding/plafon (> floorTopY + 6.0)
			if bMin.Y > floorTopY + 5.8 then
				return
			end
			table.insert(rects, {
				minX = bMin.X - pad,
				maxX = bMax.X + pad,
				minZ = bMin.Z - pad,
				maxZ = bMax.Z + pad,
			})
		end
	end

	-- 1. Counter_1 (meja kasir + zona berdiri kasir)
	local counters = plot:FindFirstChild("Counters")
	local c1 = counters and counters:FindFirstChild("Counter_1")
	if c1 then
		for _, ch in ipairs(c1:GetChildren()) do
			if ch:IsA("BasePart") and (ch.Name == "InteractPart" or ch.Name == "EmployeeSpot" or ch.Name == "CustomerSpot") then
				local p = originCf:PointToObjectSpace(ch.Position)
				local half = ch.Size * 0.5
				table.insert(rects, {
					minX = p.X - half.X - 0.8,
					maxX = p.X + half.X + 0.8,
					minZ = p.Z - half.Z - 0.8,
					maxZ = p.Z + half.Z + 0.8,
				})
			end
		end
	end

	-- 2. SeatNodes (termasuk margin sofa upgrade Lv.3!)
	local seatNodes = plot:FindFirstChild("SeatNodes")
	if seatNodes then
		for _, sn in ipairs(seatNodes:GetChildren()) do
			if sn:IsA("BasePart") then
				local p = originCf:PointToObjectSpace(sn.Position)
				if p.Z > maxSeatZ then
					maxSeatZ = p.Z
				end
				table.insert(rects, {
					minX = p.X - 2.0,
					maxX = p.X + 2.0,
					minZ = p.Z - 2.2,
					maxZ = p.Z + 2.4,
				})
			end
		end
	end

	-- 3. MCB & Router anchor
	for _, aName in ipairs({ "MCBAnchor", "RouterAnchor" }) do
		local a = plot:FindFirstChild(aName)
		if a and a:IsA("BasePart") then
			local p = originCf:PointToObjectSpace(a.Position)
			table.insert(rects, {
				minX = p.X - 1.6,
				maxX = p.X + 1.6,
				minZ = p.Z - 1.8,
				maxZ = p.Z + 1.8,
			})
		end
	end

	-- 4. Seluruh prop lantai di CreatorStoreProps (fotokopi, dispenser, rak, kipas, kursi kasir, pot)
	local csp = plot:FindFirstChild("CreatorStoreProps")
	if csp then
		for _, ch in ipairs(csp:GetChildren()) do
			if
				ch.Name ~= "KalenderWarga2026"
				and ch.Name ~= "PosterLayananResmi"
				and ch.Name ~= "StatusSign"
				and ch.Name ~= "Stage0_StatusSignVisual"
				and ch.Name ~= "KarpetZonaKasir"
				and ch.Name ~= "MotorWargaParkir1"
				and ch.Name ~= "SepedaTerasLoket"
			then
				pushBounds(ch, 0.50)
			end
		end
	end

	return rects, maxSeatZ
end

local function rectOverlapCount(minX: number, maxX: number, minZ: number, maxZ: number, rects: { ObstacleRect }): number
	local hits = 0
	for _, r in ipairs(rects) do
		if minX < r.maxX and maxX > r.minX and minZ < r.maxZ and maxZ > r.minZ then
			hits += 1
		end
	end
	return hits
end

local function buildKasurForPlot(plot: Model, plotIndex: number): KasurRig?
	local pg = plot:FindFirstChild("PlotGround")
	if not pg or not pg:IsA("BasePart") then
		return nil
	end
	local originCf = pg.CFrame

	local existing = plot:FindFirstChild("KasurLoket")
	if existing then
		existing:Destroy()
	end

	local fMin, fMax, floorTopY = measurePlotRukoFloor(plot, originCf)
	local obstacles, maxSeatZ = collectPlotInteriorObstacles(plot, originCf, floorTopY)

	-- Dimensi kasur + dipan + tikar: lebar X = 3.8, panjang Z = 6.0 (atau diputar 90 deg di dinding belakang)
	type PlacementCandidate = {
		cx: number,
		cz: number,
		yawDeg: number,
		halfX: number,
		halfZ: number,
	}

	local candidates: { PlacementCandidate } = {}

	-- Prioritas 1: Pojok dalam sisi +X (di bawah jendela belakang, di belakang kursi tunggu & bebas fotokopi!)
	local wallPlusX = fMax.X - 2.35
	local startZ = math.max(fMin.Z + 8.5, if maxSeatZ > -900 then (maxSeatZ + 3.8) else (fMax.Z - 7.0))
	for zTry = fMax.Z - 4.4, math.min(startZ, fMax.Z - 4.4), -0.8 do
		table.insert(candidates, {
			cx = wallPlusX,
			cz = zTry,
			yawDeg = 90, -- kepala ke dinding belakang (+Z), sisi terbuka menghadap -X ke ruang loket
			halfX = 2.0,
			halfZ = 3.1,
		})
	end
	-- Posisi cadangan sedikit lebih dekat ke tengah sisi +X
	for _, zOff in ipairs({ fMax.Z - 5.2, fMax.Z - 6.6, fMax.Z - 3.8 }) do
		table.insert(candidates, {
			cx = wallPlusX,
			cz = zOff,
			yawDeg = 90,
			halfX = 2.0,
			halfZ = 3.1,
		})
	end

	-- Prioritas 2: Sepanjang dinding belakang (+Z) di belakang area kasir bila pojok +X padat
	for _, xOff in ipairs({ fMax.X - 5.2, (fMin.X + fMax.X) * 0.5 + 3.2, fMin.X + 4.2 }) do
		table.insert(candidates, {
			cx = xOff,
			cz = fMax.Z - 2.35,
			yawDeg = 0, -- sejajar dinding belakang, menghadap -Z ke depan
			halfX = 3.1,
			halfZ = 2.0,
		})
	end

	local chosen = candidates[1]
	local bestHits = math.huge
	for _, cand in ipairs(candidates) do
		-- Wajib 100% di dalam batas ubin LantaiKeramikUtama
		if
			(cand.cx - cand.halfX) >= (fMin.X + 0.35)
			and (cand.cx + cand.halfX) <= (fMax.X - 0.35)
			and (cand.cz - cand.halfZ) >= (fMin.Z + 2.5)
			and (cand.cz + cand.halfZ) <= (fMax.Z - 0.35)
		then
			local hits = rectOverlapCount(cand.cx - cand.halfX, cand.cx + cand.halfX, cand.cz - cand.halfZ, cand.cz + cand.halfZ, obstacles)
			if hits < bestHits then
				bestHits = hits
				chosen = cand
				if hits == 0 then
					break
				end
			end
		end
	end

	-- Konvensi lokal KasurLoket: panjang kasur pada sumbu X lokal (-2.9..+2.9, kepala di +X), lebar pada Z lokal (-1.7..+1.7)
	-- Saat yawDeg = 90: +X lokal -> +Z plot (dinding belakang!), -Z lokal -> -X plot (menghadap ke dalam ruang loket!)
	local bedCf = originCf * CFrame.new(chosen.cx, floorTopY, chosen.cz) * CFrame.Angles(0, math.rad(chosen.yawDeg), 0)
	local pal = NightConfig.Palette

	local model = Instance.new("Model")
	model.Name = "KasurLoket"
	model:SetAttribute("PlotIndex", plotIndex)

	-- 1. Tikar anyaman pandan hangat di bawah dipan (topY = floorTopY + 0.04, anti z-fight)
	local matPart = makePart(
		model,
		"TikarAnyaman",
		Vector3.new(6.1, 0.04, 4.1),
		bedCf * CFrame.new(0, 0.02, -0.18),
		pal.BedMat,
		Enum.Material.Fabric,
		false
	)
	model.PrimaryPart = matPart

	-- 2. Rangka dipan kayu jati rendah + 4 kaki + sandaran kepala berbilah
	local frameY = 0.56
	for _, lx in ipairs({ -2.65, 2.65 }) do
		for _, lz in ipairs({ -1.45, 1.45 }) do
			makePart(model, "KakiDipan", Vector3.new(0.28, 0.54, 0.28), bedCf * CFrame.new(lx, 0.29, lz), pal.BedWoodDark, Enum.Material.Wood, true)
		end
	end
	makePart(model, "PapanAlasDipan", Vector3.new(5.65, 0.22, 3.25), bedCf * CFrame.new(0, frameY, 0), pal.BedWood, Enum.Material.WoodPlanks, true)
	-- Sandaran kepala (di sisi -X lokal: saat yaw=+90 menghadap +Z dinding belakang; sisi -Z lokal menghadap ruang terbuka!)
	makePart(model, "TiangKepalaL", Vector3.new(0.24, 2.15, 0.24), bedCf * CFrame.new(-2.74, 1.12, -1.52), pal.BedWoodDark, Enum.Material.Wood, true)
	makePart(model, "TiangKepalaR", Vector3.new(0.24, 2.15, 0.24), bedCf * CFrame.new(-2.74, 1.12, 1.52), pal.BedWoodDark, Enum.Material.Wood, true)
	makePart(model, "PalangKepalaAtas", Vector3.new(0.22, 0.34, 3.28), bedCf * CFrame.new(-2.74, 2.08, 0), pal.BedWood, Enum.Material.WoodPlanks, true)
	for sIdx, sz in ipairs({ -0.82, 0, 0.82 }) do
		makePart(model, "BilahKepala_" .. tostring(sIdx), Vector3.new(0.14, 1.18, 0.38), bedCf * CFrame.new(-2.74, 1.34, sz), pal.BedWood, Enum.Material.WoodPlanks, false)
	end

	-- 3. Kasur busa lipat kampung (3 segmen lipatan empuk + lis kain hijau lembut)
	local mattY = 0.96
	for segIdx, sx in ipairs({ -1.78, 0, 1.78 }) do
		makePart(
			model,
			"KasurBusa_" .. tostring(segIdx),
			Vector3.new(1.74, 0.56, 3.04),
			bedCf * CFrame.new(sx, mattY, 0),
			if segIdx == 2 then pal.BedMattressStripe else pal.BedMattress,
			Enum.Material.Fabric,
			true
		)
	end
	-- Selimut lipat hijau loket + lis marun di bagian kaki kasur (+X lokal)
	makePart(model, "SelimutLipat", Vector3.new(2.55, 0.14, 3.12), bedCf * CFrame.new(1.38, mattY + 0.31, 0), pal.BedBlanket, Enum.Material.Fabric, false)
	makePart(model, "LisSelimut", Vector3.new(0.32, 0.16, 3.14), bedCf * CFrame.new(0.24, mattY + 0.31, 0), pal.BedBlanketTrim, Enum.Material.Fabric, false)

	-- 4. Bantal kepala empuk & guling silinder khas Indonesia (di sisi kepala -X lokal)
	makePart(
		model,
		"BantalTidur",
		Vector3.new(1.08, 0.36, 1.72),
		bedCf * CFrame.new(-2.04, mattY + 0.44, 0.38) * CFrame.Angles(0, 0, math.rad(-14)),
		pal.BedPillow,
		Enum.Material.Fabric,
		false
	)
	makePart(
		model,
		"GulingTidur",
		Vector3.new(2.15, 0.54, 0.54),
		bedCf * CFrame.new(-1.12, mattY + 0.48, -0.78) * CFrame.Angles(0, math.rad(-10), 0),
		pal.BedBolster,
		Enum.Material.Fabric,
		false,
		0,
		Enum.PartType.Cylinder
	)

	-- 5. Detail bercerita: sepasang sandal jepit rapi di tepi tikar + papan kecil "ISTIRAHAT"
	for sideIdx, sx in ipairs({ -0.34, 0.18 }) do
		local sCf = bedCf * CFrame.new(sx, 0.08, -1.86) * CFrame.Angles(0, math.rad(if sideIdx == 1 then -8 else 12), 0)
		makePart(model, "SandalTidur_" .. tostring(sideIdx), Vector3.new(0.34, 0.07, 0.78), sCf, Color3.fromRGB(46, 152, 136), Enum.Material.SmoothPlastic, false)
		makePart(model, "TaliSandal_" .. tostring(sideIdx), Vector3.new(0.28, 0.06, 0.16), sCf * CFrame.new(0, 0.05, -0.12), pal.BedBlanket, Enum.Material.Fabric, false)
	end

	-- 6. Jangkar prompt Tidur Sampai Pagi
	local anchor = makePart(
		model,
		"KasurPromptAnchor",
		Vector3.new(1.2, 1.2, 1.2),
		bedCf * CFrame.new(0, 2.0, -0.4),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		false,
		1
	)
	anchor.CastShadow = false

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "KasurPrompt"
	prompt.ActionText = NightConfig.Copy.SleepPromptAction
	prompt.ObjectText = NightConfig.Copy.SleepPromptObject
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.ClickablePrompt = true -- wajib true sebagai default agar tampil & bisa disentuh di HP touch-only (klien menyesuaikan per perangkat)
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false -- diaktifkan saat plot diklaim
	prompt.Parent = anchor

	model.Parent = plot

	local rig: KasurRig = {
		plotIndex = plotIndex,
		model = model,
		anchor = anchor,
		prompt = prompt,
	}

	-- Pemicu KasurPrompt membuka dialog konfirmasi netral anti-salah-pencet (tidak pernah menyebut rolling door!)
	prompt.Triggered:Connect(function(triggerPlayer: Player)
		if PlotService.getPlayerPlotIndex(triggerPlayer) ~= plotIndex then
			return
		end
		local rt = playerRuntime[triggerPlayer]
		if not rt or rt.sleepingInFlight then
			return
		end
		local clockTime = WorldCycleService.getClockTime()
		if not NightConfig.canSleepNow(clockTime, rt.tiredLevel) then
			EconomyService.sendToast(triggerPlayer, "info", NightConfig.Copy.TooEarlyToSleep)
			return
		end
		fireNightStateSync(triggerPlayer, {
			status = "PROMPT_SLEEP_UI",
		})
	end)

	plotBeds[plotIndex] = rig
	return rig
end

-- =============================================================================
-- 3. PROP 3D: ATM_BankKampung DI TERAS SAMPING BANK KAMPUNG HARAPAN (ITEM 7)
-- =============================================================================

local function updateATMScreenVisual(rig: ATMRig, isError: boolean, errorCode: string, remSec: number?)
	local pal = NightConfig.Palette
	if isError then
		rig.ledPart.Color = pal.ATMScreenErrorPill
		if rig.slotLedPart then
			rig.slotLedPart.Color = pal.ATMScreenErrorPill
		end
		if rig.screenBg then
			rig.screenBg.BackgroundColor3 = pal.ATMScreenErrorBg
		end
		if rig.pillFrame then
			rig.pillFrame.BackgroundColor3 = pal.ATMScreenErrorPill
		end
		if rig.pillLabel then
			rig.pillLabel.Text = "⚠ GANGGUAN " .. errorCode
		end
		if rig.bodyLabel then
			rig.bodyLabel.Text = "LAYANAN SETOR TUNAI GANGGUAN\nKoneksi Jaringan Sedang Terputus\nSilakan Setor di Loket Teller Bank"
		end
		if rig.footerLabel then
			rig.footerLabel.Text = "UANG AMAN • KE TELLER"
		end
	else
		rig.ledPart.Color = pal.ATMScreenReadyPill
		if rig.slotLedPart then
			rig.slotLedPart.Color = pal.ATMScreenReadyPill
		end
		if rig.screenBg then
			rig.screenBg.BackgroundColor3 = pal.ATMScreenReadyBg
		end
		if rig.pillFrame then
			rig.pillFrame.BackgroundColor3 = pal.ATMScreenReadyPill
		end
		if rig.pillLabel then
			rig.pillLabel.Text = "● SIAP SETOR"
		end
		if rig.bodyLabel then
			rig.bodyLabel.Text = "SETOR TUNAI DEPOSIT PPOB\nMasukkan uang tunai untuk mengisi\nSaldo Deposit NusaBayar Anda"
		end
		if rig.footerLabel then
			rig.footerLabel.Text = "BANK KAMPUNG HARAPAN"
		end
	end
end

local function buildATMBankKampung(): ATMRig?
	local map = Workspace:FindFirstChild("Map")
	if not map then
		return nil
	end
	local env = map:FindFirstChild("Environment")
	local landmarks = env and env:FindFirstChild("LandmarksKampung")
	local bankModel = landmarks and landmarks:FindFirstChild("BankKampung_SentraTukarUang")
	local parentTarget: Instance = bankModel or map

	-- Hapus ATM lama (termasuk BilikATM/LayarATM kotak polos lama agar tidak dobel!)
	for _, oldName in ipairs({ "ATM_BankKampung", "BilikATM", "LayarATM" }) do
		local old = parentTarget:FindFirstChild(oldName)
		if old then
			old:Destroy()
		end
	end

	-- Tentukan tinggi permukaan TerasBankUtama secara tepat
	local cfg = NightConfig.ATMPlacement
	local basePos = cfg.WorldPosition
	local lookDir = cfg.FacingLookVector

	local teras = bankModel and bankModel:FindFirstChild("TerasBankUtama")
	if teras and teras:IsA("BasePart") then
		local topY = teras.Position.Y + teras.Size.Y * 0.5
		basePos = Vector3.new(basePos.X, topY, basePos.Z)
	else
		local exFolder = map:FindFirstChild("ExchangePoints")
		local posBank = exFolder and exFolder:FindFirstChild("pos_bank_lokal")
		if posBank and posBank:IsA("Model") then
			local p = posBank:GetPivot().Position
			basePos = Vector3.new(p.X + cfg.FallbackOffsetFromBankPoint.X, 0.65, p.Z + cfg.FallbackOffsetFromBankPoint.Z)
		end
	end

	-- CFrame: LookVector = (0, 0, -1) menghadap ke jalan/plaza di depan Bank Kampung!
	local originCf = CFrame.lookAt(basePos, basePos + lookDir)
	local pal = NightConfig.Palette

	local model = Instance.new("Model")
	model.Name = "ATM_BankKampung"
	model:SetAttribute("ATMStatus", "READY")
	model:SetAttribute("ATMErrorCode", "E-91")
	model:SetAttribute("ATMErrorUntil", 0)

	-- 1. Alas marmer-beton berundak + bilik pelindung hijau-emas Bank Kampung Harapan
	local basePart = makePart(model, "ATMBoothBase", Vector3.new(4.2, 0.24, 3.2), originCf * CFrame.new(0, 0.12, 0), pal.ATMBoothCream, Enum.Material.Marble, true)
	model.PrimaryPart = basePart

	-- Dinding belakang bilik (di +Z lokal, karena depan adalah -Z lokal)
	makePart(model, "DindingBelakangATM", Vector3.new(4.0, 6.8, 0.36), originCf * CFrame.new(0, 3.64, 1.38), pal.ATMBoothGreen, Enum.Material.Concrete, true)
	makePart(model, "LisBelakangEmas", Vector3.new(4.06, 0.28, 0.42), originCf * CFrame.new(0, 6.92, 1.38), pal.ATMBoothGold, Enum.Material.Metal, false)

	-- Dinding samping kiri-kanan + jendela kaca privasi + pilar lis emas depan
	for sIdx, sx in ipairs({ -1.92, 1.92 }) do
		makePart(model, "DindingSampingBawah_" .. tostring(sIdx), Vector3.new(0.24, 2.3, 2.8), originCf * CFrame.new(sx, 1.39, 0.08), pal.ATMBoothGreen, Enum.Material.Concrete, true)
		makePart(model, "KacaPrivasiATM_" .. tostring(sIdx), Vector3.new(0.14, 3.4, 2.3), originCf * CFrame.new(sx, 4.24, 0.14), pal.ATMGlassTint, Enum.Material.Glass, true, 0.42)
		makePart(model, "BingkaiAtasSamping_" .. tostring(sIdx), Vector3.new(0.26, 1.1, 2.8), originCf * CFrame.new(sx, 6.49, 0.08), pal.ATMBoothDark, Enum.Material.Metal, false)
		makePart(model, "TiangEmasDepan_" .. tostring(sIdx), Vector3.new(0.28, 6.9, 0.28), originCf * CFrame.new(sx, 3.69, -1.32), pal.ATMBoothGold, Enum.Material.Metal, true)
	end

	-- Kanopi atas bilik + papan nama bercahaya "ATM BANK KAMPUNG HARAPAN — SETOR DEPOSIT"
	makePart(model, "KanopiATM", Vector3.new(4.45, 0.42, 3.55), originCf * CFrame.new(0, 7.22, -0.05), pal.ATMBoothDark, Enum.Material.Metal, true)
	makePart(model, "LisKanopiEmas", Vector3.new(4.52, 0.16, 3.62), originCf * CFrame.new(0, 7.46, -0.05), pal.ATMBoothGold, Enum.Material.Metal, false)

	local signBoard = makePart(model, "PapanATM", Vector3.new(4.26, 1.32, 0.24), originCf * CFrame.new(0, 7.64, -1.68), pal.ATMBoothGreen, Enum.Material.SmoothPlastic, false)
	local signGui = Instance.new("SurfaceGui")
	signGui.Name = "ATMSignGui"
	signGui.Face = Enum.NormalId.Front
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	signGui.CanvasSize = Vector2.new(820, 240)
	signGui.LightInfluence = 0.18
	signGui.Parent = signBoard

	local signBg = Instance.new("Frame")
	signBg.Size = UDim2.fromScale(1, 1)
	signBg.BackgroundColor3 = pal.ATMBoothGreen
	signBg.BorderSizePixel = 0
	signBg.Parent = signGui
	local signStroke = Instance.new("UIStroke")
	signStroke.Color = pal.ATMBoothGold
	signStroke.Thickness = 6
	signStroke.Parent = signBg
	local signTitle = Instance.new("TextLabel")
	signTitle.Size = UDim2.new(0.94, 0, 0.54, 0)
	signTitle.Position = UDim2.new(0.03, 0, 0.08, 0)
	signTitle.BackgroundTransparency = 1
	signTitle.Font = Enum.Font.GothamBlack
	signTitle.TextColor3 = Color3.fromRGB(255, 252, 236)
	signTitle.TextScaled = true
	signTitle.AutoLocalize = false
	signTitle.Text = cfg.BrandTitle
	signTitle.Parent = signBg
	local signSub = Instance.new("TextLabel")
	signSub.Size = UDim2.new(0.94, 0, 0.30, 0)
	signSub.Position = UDim2.new(0.03, 0, 0.64, 0)
	signSub.BackgroundTransparency = 1
	signSub.Font = Enum.Font.GothamBold
	signSub.TextColor3 = pal.ATMBoothGold
	signSub.TextScaled = true
	signSub.AutoLocalize = false
	signSub.Text = cfg.BrandSubtitle
	signSub.Parent = signBg

	-- 2. Kabinet Mesin ATM (bodi bawah, kepala ber-tudung anti silau, LED status, layar status interaktif)
	makePart(model, "KabinetBawahATM", Vector3.new(2.45, 2.85, 1.75), originCf * CFrame.new(0, 1.66, 0.34), pal.ATMBodyMetal, Enum.Material.Metal, true)
	makePart(model, "KabinetAtasATM", Vector3.new(2.45, 3.05, 1.55), originCf * CFrame.new(0, 4.58, 0.44), pal.ATMBodyMetal, Enum.Material.Metal, true)
	makePart(model, "PanelDepanATM", Vector3.new(2.26, 2.75, 0.14), originCf * CFrame.new(0, 4.52, -0.34), pal.ATMFrontPanel, Enum.Material.SmoothPlastic, false)
	makePart(model, "TudungAntiSilau", Vector3.new(2.36, 0.16, 0.58), originCf * CFrame.new(0, 5.96, -0.56), pal.ATMBoothDark, Enum.Material.Metal, false)

	local ledPart = makePart(model, "LEDStatusATM", Vector3.new(1.86, 0.14, 0.12), originCf * CFrame.new(0, 5.76, -0.44), pal.ATMScreenReadyPill, Enum.Material.Neon, false)

	local screenPart = makePart(model, "LayarStatusATM", Vector3.new(1.76, 1.24, 0.08), originCf * CFrame.new(-0.14, 4.92, -0.43), pal.ATMScreenReadyBg, Enum.Material.SmoothPlastic, false)
	local scrGui = Instance.new("SurfaceGui")
	scrGui.Name = "ATMScreenGui"
	scrGui.Face = Enum.NormalId.Front
	scrGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	scrGui.CanvasSize = Vector2.new(560, 400)
	scrGui.LightInfluence = 0.14
	scrGui.Parent = screenPart

	local scrBg = Instance.new("Frame")
	scrBg.Name = "ScreenBg"
	scrBg.Size = UDim2.fromScale(1, 1)
	scrBg.BackgroundColor3 = pal.ATMScreenReadyBg
	scrBg.BorderSizePixel = 0
	scrBg.Parent = scrGui

	local pillFrame = Instance.new("Frame")
	pillFrame.Name = "StatusPill"
	pillFrame.Size = UDim2.new(0.88, 0, 0.22, 0)
	pillFrame.Position = UDim2.new(0.06, 0, 0.07, 0)
	pillFrame.BackgroundColor3 = pal.ATMScreenReadyPill
	pillFrame.BorderSizePixel = 0
	pillFrame.Parent = scrBg
	local pillCorner = Instance.new("UICorner")
	pillCorner.CornerRadius = UDim.new(0, 12)
	pillCorner.Parent = pillFrame

	local pillLbl = Instance.new("TextLabel")
	pillLbl.Name = "PillText"
	pillLbl.Size = UDim2.new(0.94, 0, 0.86, 0)
	pillLbl.Position = UDim2.new(0.03, 0, 0.07, 0)
	pillLbl.BackgroundTransparency = 1
	pillLbl.Font = Enum.Font.GothamBlack
	pillLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	pillLbl.TextScaled = true
	pillLbl.AutoLocalize = false
	pillLbl.Text = "● SIAP SETOR"
	pillLbl.Parent = pillFrame

	local bodyLbl = Instance.new("TextLabel")
	bodyLbl.Name = "BodyText"
	bodyLbl.Size = UDim2.new(0.90, 0, 0.44, 0)
	bodyLbl.Position = UDim2.new(0.05, 0, 0.34, 0)
	bodyLbl.BackgroundTransparency = 1
	bodyLbl.Font = Enum.Font.GothamBold
	bodyLbl.TextColor3 = Color3.fromRGB(246, 252, 248)
	bodyLbl.TextScaled = true
	bodyLbl.TextWrapped = true
	bodyLbl.AutoLocalize = false
	bodyLbl.Text = "SETOR TUNAI DEPOSIT PPOB\nMasukkan uang tunai untuk mengisi\nSaldo Deposit NusaBayar Anda"
	bodyLbl.Parent = scrBg

	local footerLbl = Instance.new("TextLabel")
	footerLbl.Name = "FooterText"
	footerLbl.Size = UDim2.new(0.92, 0, 0.14, 0)
	footerLbl.Position = UDim2.new(0.04, 0, 0.82, 0)
	footerLbl.BackgroundTransparency = 1
	footerLbl.Font = Enum.Font.GothamBold
	footerLbl.TextColor3 = Color3.fromRGB(255, 232, 152)
	footerLbl.TextScaled = true
	footerLbl.TextWrapped = false
	footerLbl.AutoLocalize = false
	footerLbl.Text = "BANK KAMPUNG HARAPAN"
	footerLbl.Parent = scrBg

	-- 3. Keypad angka, tombol warna (Batal/Koreksi/Setor), slot kartu, slot struk, & slot setor uang
	makePart(model, "MejaKeypadATM", Vector3.new(2.26, 0.24, 0.72), originCf * CFrame.new(0, 3.16, -0.64) * CFrame.Angles(math.rad(14), 0, 0), pal.ATMBodyMetal, Enum.Material.Metal, true)
	makePart(model, "PanelKeypad", Vector3.new(0.96, 0.08, 0.52), originCf * CFrame.new(-0.34, 3.29, -0.66) * CFrame.Angles(math.rad(14), 0, 0), Color3.fromRGB(196, 202, 208), Enum.Material.Metal, false)
	for kIdx, kSpec in ipairs({
		{ z = -0.52, col = Color3.fromRGB(208, 52, 46) },
		{ z = -0.66, col = Color3.fromRGB(236, 184, 34) },
		{ z = -0.80, col = Color3.fromRGB(36, 174, 88) },
	}) do
		makePart(model, "TombolFungsi_" .. tostring(kIdx), Vector3.new(0.32, 0.08, 0.11), originCf * CFrame.new(0.46, 3.29, kSpec.z) * CFrame.Angles(math.rad(14), 0, 0), kSpec.col, Enum.Material.SmoothPlastic, false)
	end

	-- Slot kartu & slot struk di sisi kanan layar
	makePart(model, "SlotKartuBezel", Vector3.new(0.32, 0.28, 0.12), originCf * CFrame.new(0.92, 4.98, -0.44), pal.ATMBoothGreen, Enum.Material.SmoothPlastic, false)
	makePart(model, "CelahKartu", Vector3.new(0.24, 0.05, 0.14), originCf * CFrame.new(0.92, 4.98, -0.46), Color3.fromRGB(22, 24, 28), Enum.Material.SmoothPlastic, false)
	makePart(model, "SlotStrukBezel", Vector3.new(0.34, 0.18, 0.10), originCf * CFrame.new(0.92, 4.46, -0.44), Color3.fromRGB(68, 74, 82), Enum.Material.Metal, false)

	-- Slot setor uang tunai (cash deposit acceptor lebar) di bawah layar
	makePart(model, "BingkaiSlotUang", Vector3.new(1.56, 0.44, 0.18), originCf * CFrame.new(0, 3.82, -0.46), pal.ATMBoothDark, Enum.Material.Metal, false)
	makePart(model, "MulutSlotUang", Vector3.new(1.26, 0.14, 0.20), originCf * CFrame.new(0, 3.78, -0.48), Color3.fromRGB(20, 24, 26), Enum.Material.SmoothPlastic, false)
	local slotLedPart = makePart(model, "IndikatorSlotUang", Vector3.new(0.84, 0.08, 0.10), originCf * CFrame.new(0, 3.96, -0.52), pal.ATMScreenReadyPill, Enum.Material.Neon, false)

	-- Lampu hangat lembut dalam bilik (terbaca malam hari tanpa overburn!)
	local lamp = Instance.new("PointLight")
	lamp.Name = "ATMBoothLight"
	lamp.Color = Color3.fromRGB(255, 244, 214)
	lamp.Brightness = 0.28
	lamp.Range = 9
	lamp.Shadows = false
	lamp.Parent = signBoard

	-- Jangkar ProximityPrompt "Setor Deposit (ATM)"
	local promptAnchor = makePart(model, "ATMPromptAnchor", Vector3.new(1.2, 1.2, 1.2), originCf * CFrame.new(0, 3.8, -1.25), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, 1)
	promptAnchor.CastShadow = false

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ATMDepositPrompt"
	prompt.ActionText = cfg.PromptAction
	prompt.ObjectText = cfg.PromptObject
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 11
	prompt.ClickablePrompt = true -- wajib true sebagai default agar tampil & bisa disentuh di HP touch-only (klien menyesuaikan per perangkat)
	prompt.RequiresLineOfSight = false
	prompt.Enabled = true
	prompt.Parent = promptAnchor

	model.Parent = parentTarget

	local rig: ATMRig = {
		model = model,
		basePart = basePart,
		screenPart = screenPart,
		ledPart = ledPart,
		slotLedPart = slotLedPart,
		promptAnchor = promptAnchor,
		prompt = prompt,
		pillLabel = pillLbl,
		bodyLabel = bodyLbl,
		footerLabel = footerLbl,
		screenBg = scrBg,
		pillFrame = pillFrame,
		errorToken = 0,
	}

	-- Sinkron otomatis bila TransactionService (@ppob) mengubah atribut ATMStatus / ATMErrorCode langsung di model
	local function syncFromAttrs()
		local st = tostring(model:GetAttribute("ATMStatus") or "READY")
		local rawCode = model:GetAttribute("ATMErrorCode")
		local code = if typeof(rawCode) == "string" and rawCode ~= "" then rawCode else "E-91"
		local errUntil = tonumber(model:GetAttribute("ATMErrorUntil")) or 0
		local rem = math.max(0, errUntil - os.clock())
		updateATMScreenVisual(rig, st == "ERROR", code, if rem > 0 then rem else nil)
	end
	model:GetAttributeChangedSignal("ATMStatus"):Connect(syncFromAttrs)
	model:GetAttributeChangedSignal("ATMErrorCode"):Connect(syncFromAttrs)
	model:GetAttributeChangedSignal("ATMErrorUntil"):Connect(syncFromAttrs)

	updateATMScreenVisual(rig, false, "E-91", nil)
	atmRig = rig
	return rig
end

local function setupBankKampungInterior()
	local mapFolder = Workspace:FindFirstChild("Map")
	local envFolder = mapFolder and mapFolder:FindFirstChild("Environment")
	local hidupFolder = envFolder and envFolder:FindFirstChild("HidupkanBangunan")
	local interior = hidupFolder and hidupFolder:FindFirstChild("Interior_BankKampung")
	if not interior then
		return
	end

	local topTeller1 = interior:FindFirstChild("TopTeller_1", true)
	local mejaTeller1 = interior:FindFirstChild("MejaTeller_1", true)
	local teller1Target: BasePart? = if topTeller1 and topTeller1:IsA("BasePart")
		then topTeller1
		elseif mejaTeller1 and mejaTeller1:IsA("BasePart")
		then mejaTeller1
		else nil

	-- 1. Geser NPC statis NasabahBank_Antre bila masih menutupi tengah jalur Teller 1
	local npcAntre = interior:FindFirstChild("NasabahBank_Antre", true)
	local mejaSlip = interior:FindFirstChild("MejaSlipBank", true)
	if npcAntre and teller1Target then
		local npcPos = if npcAntre:IsA("Model")
			then npcAntre:GetPivot().Position
			elseif npcAntre:IsA("BasePart")
			then npcAntre.Position
			else nil
		if npcPos and (npcPos - teller1Target.Position).Magnitude < 6.5 then
			local slipPos = if mejaSlip and mejaSlip:IsA("BasePart")
				then mejaSlip.Position
				elseif mejaSlip and mejaSlip:IsA("Model")
				then mejaSlip:GetPivot().Position
				else Vector3.new(60.0, 3.8, 90.0)
			local targetPos = Vector3.new(slipPos.X - 2.4, npcPos.Y, slipPos.Z + 1.2)
			local lookTarget = Vector3.new(slipPos.X, npcPos.Y, slipPos.Z)
			local newCf = CFrame.lookAt(targetPos, lookTarget)
			if npcAntre:IsA("Model") then
				npcAntre:PivotTo(newCf)
			elseif npcAntre:IsA("BasePart") then
				npcAntre.CFrame = newCf
			end
		end
	end

	-- 2. Pasang TellerDepositPrompt pada Teller 1 (Gratis Admin Rp0, antre 2-4 nasabah)
	if teller1Target then
		local oldP = teller1Target:FindFirstChild("TellerDepositPrompt")
		if oldP then
			oldP:Destroy()
		end
		local tPrompt = Instance.new("ProximityPrompt")
		tPrompt.Name = "TellerDepositPrompt"
		tPrompt.ActionText = "Setor Tunai (Gratis Rp0)"
		tPrompt.ObjectText = "Teller 1 • Setor Deposit"
		tPrompt.KeyboardKeyCode = Enum.KeyCode.E
		tPrompt.HoldDuration = 0
		tPrompt.MaxActivationDistance = 11
		tPrompt.ClickablePrompt = true
		tPrompt.RequiresLineOfSight = false
		tPrompt.Enabled = true
		tPrompt.Parent = teller1Target
	end

	-- 3. Pasang ExchangePrompt pada Teller 2 untuk Tukar Pecahan (pos_bank_lokal)
	local topTeller2 = interior:FindFirstChild("TopTeller_2", true)
	local mejaTeller2 = interior:FindFirstChild("MejaTeller_2", true)
	local teller2Target: BasePart? = if topTeller2 and topTeller2:IsA("BasePart")
		then topTeller2
		elseif mejaTeller2 and mejaTeller2:IsA("BasePart")
		then mejaTeller2
		else nil
	if teller2Target then
		local oldM = interior:FindFirstChild("Teller2_TukarPecahan")
		if oldM then
			oldM:Destroy()
		end
		local model = Instance.new("Model")
		model.Name = "Teller2_TukarPecahan"
		model:SetAttribute("ExchangePointId", "pos_bank_lokal")
		model.Parent = interior

		local anchor = Instance.new("Part")
		anchor.Name = "Teller2PromptAnchor"
		anchor.Size = Vector3.new(1.5, 1.5, 1.5)
		anchor.CFrame = CFrame.new(teller2Target.Position + Vector3.new(0, 0.8, -1.6))
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.Transparency = 1
		anchor.CastShadow = false
		anchor.Parent = model

		local ePrompt = Instance.new("ProximityPrompt")
		ePrompt.Name = "ExchangePrompt"
		ePrompt.ActionText = "Tukar Pecahan (Gratis)"
		ePrompt.ObjectText = "Teller 2 • Tukar Uang Receh"
		ePrompt.KeyboardKeyCode = Enum.KeyCode.E
		ePrompt.HoldDuration = 0
		ePrompt.MaxActivationDistance = 11
		ePrompt.ClickablePrompt = true
		ePrompt.RequiresLineOfSight = false
		ePrompt.Enabled = true
		ePrompt.Parent = anchor
	end
end

-- =============================================================================
-- 4. API PUBLIK UNTUK @ppob, @warga, @studio & LOGIKA KEAMANAN MALAM
-- =============================================================================

function NightSecurityService.getATMModel(): Model?
	if atmRig and atmRig.model.Parent then
		return atmRig.model
	end
	local found = Workspace:FindFirstChild("ATM_BankKampung", true)
	if found and found:IsA("Model") then
		return found
	end
	return nil
end

function NightSecurityService.getATMPosition(): Vector3?
	if atmRig and atmRig.basePart.Parent then
		return atmRig.basePart.Position
	end
	local m = NightSecurityService.getATMModel()
	if m then
		return m:GetPivot().Position
	end
	return NightConfig.ATMPlacement.WorldPosition
end

function NightSecurityService.setATMErrorState(isError: boolean, durationSec: number?, errorCode: string?)
	local rig = atmRig
	if not rig or not rig.model.Parent then
		return
	end
	rig.errorToken += 1
	local myToken = rig.errorToken
	local code = if typeof(errorCode) == "string" and errorCode ~= "" then errorCode else "E-91"
	local dur = if typeof(durationSec) == "number" and durationSec == durationSec and durationSec > 0
		then durationSec
		else NightConfig.Security.ATMDefaultErrorSec

	if isError then
		rig.model:SetAttribute("ATMErrorCode", code)
		rig.model:SetAttribute("ATMErrorUntil", os.clock() + dur)
		rig.model:SetAttribute("ATMStatus", "ERROR")
		updateATMScreenVisual(rig, true, code, dur)

		task.delay(dur, function()
			if atmRig == rig and rig.errorToken == myToken and rig.model.Parent then
				rig.model:SetAttribute("ATMErrorUntil", 0)
				rig.model:SetAttribute("ATMStatus", "READY")
				updateATMScreenVisual(rig, false, code, nil)
			end
		end)
	else
		rig.model:SetAttribute("ATMErrorUntil", 0)
		rig.model:SetAttribute("ATMStatus", "READY")
		updateATMScreenVisual(rig, false, code, nil)
	end
end

function NightSecurityService.getTiredLevel(player: any): number
	if not isRealPlayer(player) then
		return 0
	end
	local rt = playerRuntime[player]
	if rt then
		return rt.tiredLevel
	end
	local attr = player:GetAttribute("TiredLevel")
	return if typeof(attr) == "number" and attr > 0 then math.floor(attr) else 0
end

function NightSecurityService.isRollingDoorClosed(plotIndex: number): boolean
	return plotDoorClosed[plotIndex] == true
end

local function setPlayerTiredLevelInternal(player: Player, nextLevel: number, showToast: boolean)
	local rt = playerRuntime[player]
	if not rt then
		return
	end
	local clamped = if nextLevel > 0 then 1 else 0
	local changed = rt.tiredLevel ~= clamped
	rt.tiredLevel = clamped

	player:SetAttribute("TiredLevel", clamped)
	applyPlayerWalkSpeed(player, clamped)

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	syncNightStateToEconomy(player, rt, plotIndex)

	local txSvc = getTransactionService()
	if txSvc and typeof(txSvc.onPlayerTiredChanged) == "function" then
		pcall(txSvc.onPlayerTiredChanged, player, clamped)
	end

	if changed and showToast and clamped > 0 then
		EconomyService.sendToast(player, "warn", NightConfig.Tired.ToastMessage)
	end

	fireNightStateSync(player, nil)
end

-- Potongan kerugian kemalingan malam secara aman (memanggil EconomyService.applyNightBurglaryLoss milik @ppob)
local function executeBurglaryLoss(player: Player, lossRate: number): (number, number, number)
	local econAny: any = EconomyService
	if typeof(econAny.applyNightBurglaryLoss) == "function" then
		local ok, res1, res2 = pcall(econAny.applyNightBurglaryLoss, player, lossRate)
		if ok then
			if typeof(res1) == "number" then
				local cLost = math.max(0, math.floor(res1))
				local dLost = if typeof(res2) == "number" then math.max(0, math.floor(res2)) else 0
				return cLost + dLost, cLost, dLost
			elseif typeof(res1) == "table" then
				local cLost = math.max(0, math.floor(tonumber(res1.cashLost) or 0))
				local dLost = math.max(0, math.floor(tonumber(res1.drawerLost) or 0))
				local total = math.max(cLost + dLost, math.floor(tonumber(res1.totalLost) or 0))
				return total, cLost, dLost
			end
		end
	end

	-- Fallback protektif hanya bila helper @ppob belum tersedia saat uji terisolasi
	local data = EconomyService.getPlayerData(player)
	if not data then
		return 0, 0, 0
	end
	local cashNow = math.max(0, math.floor(data.cash or 0))
	local cashLost = if cashNow > 0 then math.max(1, math.floor(cashNow * lossRate)) else 0
	cashLost = math.min(cashNow, cashLost)
	data.cash = math.max(0, cashNow - cashLost)
	EconomyService.refreshLeaderstats(player)
	return cashLost, cashLost, 0
end

local function resetPlotEquipmentForNewDay(player: Player, plotIndex: number)
	local txSvc = getTransactionService()
	if not txSvc then
		return
	end
	local dayIndex = WorldCycleService.getDayIndex()
	if typeof(txSvc.resetEquipmentPowerForNewDay) == "function" then
		pcall(txSvc.resetEquipmentPowerForNewDay, player, plotIndex, dayIndex)
	elseif typeof(txSvc.onPlayerSleptNewDay) == "function" then
		pcall(txSvc.onPlayerSleptNewDay, player, plotIndex, dayIndex)
	end
end

function NightSecurityService.handleToggleRollingDoor(player: Player, bypassDistanceForTest: boolean?): (boolean, string?)
	if not isRealPlayer(player) or not player.Parent then
		return false, "Pemain tidak valid."
	end
	local rt = playerRuntime[player]
	if not rt then
		return false, "Data malam pemain belum siap."
	end

	local now = os.clock()
	if not bypassDistanceForTest and (now - rt.lastDoorToggleAt) < NightConfig.Security.ToggleDoorCooldownSec then
		return false, "Tunggu sebentar sebelum menggerakkan rolling door lagi."
	end

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		return false, "Kamu belum memiliki loket."
	end
	local rig = plotDoors[plotIndex]
	if not rig then
		return false, "Rolling door loket belum terpasang."
	end

	if not bypassDistanceForTest then
		local hrp = getLocalHRP(player)
		if not hrp then
			return false, "Karakter belum aktif."
		end
		local minDist = (hrp.Position - rig.controlBox.Position).Magnitude
		for _, bay in ipairs(rig.bayOrder) do
			if bay.installed then
				local d = (hrp.Position - bay.barrier.Position).Magnitude
				if d < minDist then
					minDist = d
				end
			end
		end
		if minDist > NightConfig.Security.RollingDoorMaxDist then
			return false, "Dekati pintu depan/samping loketmu dulu untuk membuka/menutup rolling door!"
		end
	end

	rt.lastDoorToggleAt = now
	local nextClosed = not rig.closed
	applyRollingDoorStaticState(rig, nextClosed)

	-- Sinkronkan status loket di PlotService agar pelanggan berhenti masuk & papan berubah TUTUP/BUKA
	PlotService.setRestMode(plotIndex, nextClosed)
	syncNightStateToEconomy(player, rt, plotIndex)

	local txSvc = getTransactionService()
	if txSvc and typeof(txSvc.syncPlayerState) == "function" then
		pcall(txSvc.syncPlayerState, player, plotIndex)
	end

	-- Kirim FX ke seluruh klien agar animasi rolling door & suara logam diputar halus
	if remotesFolder then
		local fxRemote = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.FXTrigger)
		if fxRemote and fxRemote:IsA("RemoteEvent") then
			fxRemote:FireAllClients({
				kind = "rolling_door_toggle",
				plotIndex = plotIndex,
				counterIndex = 1,
				payload = {
					closed = nextClosed,
					duration = NightConfig.Security.RollingDoorAnimSec,
				},
			})
		end
	end

	fireNightStateSync(player, nil)
	EconomyService.sendToast(
		player,
		"info",
		if nextClosed
			then "Rolling door sudah ditutup dan digembok rapat."
			else "Rolling door dibuka. Loket siap menerima warga lagi."
	)
	return true, if nextClosed then "CLOSED" else "OPEN"
end

function NightSecurityService.handleSleepRequest(
	player: Player,
	forceOpenDoorSleep: boolean,
	bypassDistanceForTest: boolean?
): (boolean, { [string]: any }?)
	if not isRealPlayer(player) or not player.Parent then
		return false, { status = "REJECTED", message = "Pemain tidak valid." }
	end
	local rt = playerRuntime[player]
	if not rt then
		return false, { status = "REJECTED", message = "Data pemain belum siap." }
	end
	if rt.sleepingInFlight then
		return false, { status = "BUSY", message = "Sedang beristirahat..." }
	end

	local now = os.clock()
	if not bypassDistanceForTest and (now - rt.lastSleepAt) < NightConfig.Security.SleepCooldownSec then
		return false, { status = "COOLDOWN", message = "Baru saja bangun! Tunggu sebentar." }
	end

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		return false, { status = "REJECTED", message = "Kamu belum memiliki loket." }
	end
	local bedRig = plotBeds[plotIndex]
	if not bedRig then
		return false, { status = "REJECTED", message = "Kasur istirahat tidak ditemukan." }
	end

	if not bypassDistanceForTest then
		local hrp = getLocalHRP(player)
		if not hrp then
			return false, { status = "REJECTED", message = "Karakter belum aktif." }
		end
		local dist = (hrp.Position - bedRig.anchor.Position).Magnitude
		if dist > NightConfig.Security.KasurMaxDist then
			local errMsg = "Dekati kasur istirahat di dalam loketmu dulu untuk tidur!"
			EconomyService.sendToast(player, "warn", errMsg)
			return false, { status = "TOO_FAR", message = errMsg }
		end
	end

	local clockTime = WorldCycleService.getClockTime()
	if not NightConfig.canSleepNow(clockTime, rt.tiredLevel) then
		EconomyService.sendToast(player, "info", NightConfig.Copy.TooEarlyToSleep)
		return false, { status = "TOO_EARLY", message = NightConfig.Copy.TooEarlyToSleep }
	end

	local isDoorClosed = plotDoorClosed[plotIndex] == true
	-- Perk Motor Rolling Door Otomatis: menutup rapat otomatis sebelum tidur sehingga 0% risiko kemalingan!
	if not isDoorClosed and hasRollingAutoPass(player) then
		local doorRig = plotDoors[plotIndex]
		if doorRig then
			applyRollingDoorStaticState(doorRig, true)
			PlotService.setRestMode(plotIndex, true)
			isDoorClosed = true
			EconomyService.sendToast(player, "info", "Motor Rolling Door Otomatis menutup rapat loketmu sebelum istirahat.")
		end
	end
	local doorWasOpen = not isDoorClosed
	-- Catatan #167/#168: langsung tidur tanpa popup peringatan pintu terbuka; rolling door dibiarkan apa adanya sampai pagi!
	local _ = forceOpenDoorSleep

	-- Eksekusi siklus tidur server-authoritative
	rt.sleepingInFlight = true
	rt.lastSleepAt = now

	-- Evaluasi risiko kemalingan yang adil (0% bila pintu tertutup, 45% bila pintu masih terbuka)
	local burglarized = false
	local lossRate = 0
	local totalLost, cashLost, drawerLost = 0, 0, 0

	if doorWasOpen then
		local rollHit: boolean
		if RunService:IsStudio() and forceBurglaryOverrideForTest ~= nil then
			rollHit = forceBurglaryOverrideForTest == true
		else
			rollHit = rng:NextNumber() < NightConfig.Burglary.ChanceOpenDoor
		end
		if rollHit then
			burglarized = true
			lossRate = rng:NextNumber(NightConfig.Burglary.LossMinRate, NightConfig.Burglary.LossMaxRate)
			totalLost, cashLost, drawerLost = executeBurglaryLoss(player, lossRate)
		end
	end

	-- Multiplayer 6-plot safety:
	-- 1 pemain aktif -> majukan jam dunia ke 06:30 pagi; >1 pemain aktif -> tidur singkat 3.5 dtk tanpa mengganggu pemain lain!
	local activePlayers = #Players:GetPlayers()
	local isSolo = activePlayers <= 1
	local fadeDurationSec = if isSolo
		then NightConfig.Schedule.SoloSleepFadeSec
		else NightConfig.Schedule.MultiplayerSleepFadeSec

	local newCycleDay = WorldCycleService.getCycleDayCount()
	local newDayIndex = WorldCycleService.getDayIndex()
	local newClockTime = clockTime
	local clockAdvanced = false

	if isSolo then
		newCycleDay, newDayIndex = WorldCycleService.advanceToMorning(NightConfig.Schedule.MorningWakeHour)
		newClockTime = WorldCycleService.getClockTime()
		rt.lastRestedCycleDay = newCycleDay
		clockAdvanced = true
	else
		-- Di server multiplayer: tandai malam ini sudah ditiduri agar melewati 05:30 nanti tidak kena ngantuk
		if NightConfig.isInSleepHours(clockTime) then
			rt.lastRestedCycleDay = newCycleDay + 1
		else
			rt.lastRestedCycleDay = newCycleDay
		end
	end

	-- Pulihkan tenaga segar & matikan PC/printer untuk hari operasional baru
	rt.tiredLevel = 0
	rt.lastBurglaryLoss = totalLost
	rt.totalNightsSlept += 1
	player:SetAttribute("TiredLevel", 0)
	applyPlayerWalkSpeed(player, 0)

	syncNightStateToEconomy(player, rt, plotIndex)
	if isDoorClosed then
		-- Tandai penguasaan langkah learning-by-doing `night_door` (tutup rolling door & tidur malam 1x)
		local econAny: any = EconomyService
		if typeof(econAny.markLearningMastered) == "function" then
			pcall(econAny.markLearningMastered, player, "night_door")
		elseif typeof(econAny.markMastered) == "function" then
			pcall(econAny.markMastered, player, "night_door")
		else
			local pData: any = EconomyService.getPlayerData(player)
			if typeof(pData) == "table" and typeof(pData.learningState) == "table" and typeof(pData.learningState.mastered) == "table" then
				if pData.learningState.mastered.night_door ~= true then
					pData.learningState.mastered.night_door = true
					local okJson, enc = pcall(HttpService.JSONEncode, HttpService, pData.learningState.mastered)
					if okJson and typeof(enc) == "string" then
						player:SetAttribute("LearnMasteredJson", enc)
					end
				end
			end
		end
	end
	resetPlotEquipmentForNewDay(player, plotIndex)

	local txSvc = getTransactionService()
	if txSvc and typeof(txSvc.onPlayerTiredChanged) == "function" then
		pcall(txSvc.onPlayerTiredChanged, player, 0)
	end
	if txSvc and typeof(txSvc.syncPlayerState) == "function" then
		pcall(txSvc.syncPlayerState, player, plotIndex)
	end

	local sleepType: string
	local morningMessage: string
	local luckyLine: string? = nil
	if burglarized then
		sleepType = "burglary"
		if totalLost > 0 then
			morningMessage = string.format(
				"Gawat, ada orang masuk semalam waktu rolling door lupa dikunci. Uang berkurang %s.",
				FormatUtil.formatRupiah(totalLost)
			)
		else
			morningMessage = "Gawat, ada jejak orang masuk semalam karena rolling door lupa dikunci. Untung kas dan laci sedang kosong."
		end
	elseif isDoorClosed then
		sleepType = "safe"
		morningMessage = NightConfig.Copy.SafeMorningToast
	else
		sleepType = "open_door_lucky"
		local lines = NightConfig.Copy.OpenDoorLuckyLines
		local picked = if typeof(lines) == "table" and #lines > 0
			then lines[rng:NextInteger(1, #lines)]
			else NightConfig.Copy.LuckyOpenDoorToast
		luckyLine = picked
		morningMessage = picked
	end

	local sleepEvent = {
		status = "COMPLETED",
		type = sleepType,
		doorWasOpen = doorWasOpen,
		burglarized = burglarized,
		rollingDoorClosed = isDoorClosed,
		totalLost = totalLost,
		cashLost = cashLost,
		drawerLost = drawerLost,
		lossRate = math.floor(lossRate * 100 + 0.5) / 100,
		clockAdvanced = clockAdvanced,
		fadeDurationSec = fadeDurationSec,
		newDayIndex = newDayIndex,
		newClockTime = math.floor(newClockTime * 100) / 100,
		luckyLine = luckyLine,
		message = morningMessage,
	}

	fireNightStateSync(player, sleepEvent)

	-- Checkpoint save instan saat ganti hari (mendampingi auto-save 75 dtk & PlayerRemoving di DataService)
	task.spawn(function()
		if player.Parent then
			pcall(DataService.savePlayer, player, false)
		end
	end)

	-- Lepas kunci sleepingInFlight setelah jeda singkat (atau langsung saat QA bypass)
	local unlockDelay = if bypassDistanceForTest then 0.05 else math.max(1.0, fadeDurationSec * 0.65)
	task.delay(unlockDelay, function()
		if playerRuntime[player] == rt then
			rt.sleepingInFlight = false
		end
	end)

	return true, sleepEvent
end

local function handleNightActionRemote(player: Player, payload: any)
	if not isRealPlayer(player) or not player.Parent then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end
	local action = payload.action
	if typeof(action) ~= "string" or #action > 32 then
		return
	end

	if action == "toggle_rolling_door" then
		local ok, err = NightSecurityService.handleToggleRollingDoor(player, false)
		if not ok and typeof(err) == "string" and err ~= "" then
			EconomyService.sendToast(player, "warn", err)
		end
	elseif action == "sleep" then
		local forceOpen = payload.forceOpenDoorSleep == true
		NightSecurityService.handleSleepRequest(player, forceOpen, false)
	elseif action == "sync" then
		local rt = playerRuntime[player]
		if rt then
			local now = os.clock()
			if now - rt.lastSyncReqAt < 0.35 then
				return
			end
			rt.lastSyncReqAt = now
			fireNightStateSync(player, nil)
		end
	end
end

-- =============================================================================
-- 5. LIFECYCLE PEMAIN, PLOT, & SUBUH (05:30)
-- =============================================================================

local function handleDawnCrossed(newCycleDay: number, _newDayIndex: number, _clockTime: number, bypassJoinGrace: boolean?)
	local now = os.clock()
	for player, rt in pairs(playerRuntime) do
		if player.Parent and not rt.sleepingInFlight then
			local onlineLongEnough = bypassJoinGrace == true or ((now - rt.joinedAt) >= NightConfig.Schedule.JoinDawnGraceSec)
			if onlineLongEnough and rt.lastRestedCycleDay < newCycleDay then
				setPlayerTiredLevelInternal(player, 1, true)
			else
				fireNightStateSync(player, nil)
			end
		end
	end
end

function NightSecurityService.onPlotAssigned(player: Player, plotIndex: number)
	local doorRig = plotDoors[plotIndex]
	if doorRig then
		doorRig.prompt.Enabled = true
		applyRollingDoorStaticState(doorRig, false)
	end
	local bedRig = plotBeds[plotIndex]
	if bedRig then
		bedRig.prompt.Enabled = true
	end
	local rt = playerRuntime[player]
	if rt then
		syncNightStateToEconomy(player, rt, plotIndex)
		fireNightStateSync(player, nil)
	end
end

function NightSecurityService.onPlotReleased(plotIndex: number)
	local doorRig = plotDoors[plotIndex]
	if doorRig then
		doorRig.prompt.Enabled = false
		applyRollingDoorStaticState(doorRig, false)
	end
	local bedRig = plotBeds[plotIndex]
	if bedRig then
		bedRig.prompt.Enabled = false
	end
end

function NightSecurityService.initPlayer(player: Player)
	if not isRealPlayer(player) or not player.Parent then
		return
	end
	if playerRuntime[player] then
		return
	end

	-- Baca status tersimpan nightState (lossless untuk save lama yang belum punya field ini)
	local savedTired = 0
	local savedLoss = 0
	local savedSlept = 0
	local econAny: any = EconomyService
	local savedNight: any = nil
	if typeof(econAny.getNightState) == "function" then
		local ok, ns = pcall(econAny.getNightState, player)
		if ok and typeof(ns) == "table" then
			savedNight = ns
		end
	else
		local pData: any = EconomyService.getPlayerData(player)
		if typeof(pData) == "table" and typeof(pData.nightState) == "table" then
			savedNight = pData.nightState
		end
	end
	if typeof(savedNight) == "table" then
		if typeof(savedNight.tiredLevel) == "number" and savedNight.tiredLevel > 0 then
			savedTired = 1
		end
		if typeof(savedNight.lastBurglaryLoss) == "number" and savedNight.lastBurglaryLoss > 0 then
			savedLoss = math.floor(savedNight.lastBurglaryLoss)
		end
		if typeof(savedNight.totalNightsSlept) == "number" and savedNight.totalNightsSlept > 0 then
			savedSlept = math.floor(savedNight.totalNightsSlept)
		end
	end

	local rt: PlayerNightRuntime = {
		joinedAt = os.clock(),
		lastRestedCycleDay = WorldCycleService.getCycleDayCount(),
		tiredLevel = savedTired,
		sleepingInFlight = false,
		lastDoorToggleAt = 0,
		lastSleepAt = 0,
		lastSyncReqAt = 0,
		lastBurglaryLoss = savedLoss,
		totalNightsSlept = savedSlept,
		charConn = nil,
	}
	playerRuntime[player] = rt

	player:SetAttribute("TiredLevel", savedTired)
	rt.charConn = player.CharacterAdded:Connect(function()
		task.defer(function()
			local currentRt = playerRuntime[player]
			if currentRt and player.Parent then
				applyPlayerWalkSpeed(player, currentRt.tiredLevel)
			end
		end)
	end)
	if player.Character then
		applyPlayerWalkSpeed(player, savedTired)
	end

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		NightSecurityService.onPlotAssigned(player, plotIndex)
	else
		syncNightStateToEconomy(player, rt, nil)
		fireNightStateSync(player, nil)
	end
end

function NightSecurityService.cleanupPlayer(player: Player)
	local rt = playerRuntime[player]
	if rt then
		if rt.charConn then
			rt.charConn:Disconnect()
			rt.charConn = nil
		end
		playerRuntime[player] = nil
	end
end

-- =============================================================================
-- 6. STUDIO QA & FUZZING HELPERS
-- =============================================================================

function NightSecurityService.dispatchForTest(player: Player, resetRateLimitOrPayload: any, ...: any): (boolean, string?)
	local payload: any
	local resetRateLimit = false
	if typeof(resetRateLimitOrPayload) == "boolean" then
		resetRateLimit = resetRateLimitOrPayload
		payload = select(1, ...)
	else
		payload = resetRateLimitOrPayload
	end

	if resetRateLimit and isRealPlayer(player) then
		local rt = playerRuntime[player]
		if rt then
			rt.lastDoorToggleAt = 0
			rt.lastSleepAt = 0
			rt.lastSyncReqAt = 0
		end
	end

	local ok, err = pcall(handleNightActionRemote, player, payload)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

function NightSecurityService.setForceBurglaryForTest(outcome: boolean?)
	if not RunService:IsStudio() then
		return
	end
	forceBurglaryOverrideForTest = outcome
end

function NightSecurityService.setTiredLevelForTest(player: Player, level: number)
	if not RunService:IsStudio() or not isRealPlayer(player) then
		return
	end
	setPlayerTiredLevelInternal(player, level, level > 0)
end

function NightSecurityService.simulateDawnTiredForTest(): (number, number)
	if not RunService:IsStudio() then
		return WorldCycleService.getCycleDayCount(), WorldCycleService.getDayIndex()
	end
	local cDay, dIdx = WorldCycleService.simulateDawnCrossingForTest()
	-- Paksa evaluasi tanpa menunggu JoinDawnGraceSec 45 dtk pada sesi QA singkat
	handleDawnCrossed(cDay, dIdx, WorldCycleService.getClockTime(), true)
	return cDay, dIdx
end

function NightSecurityService.getNightStateForTest(player: Player): { [string]: any }
	local rt = playerRuntime[player]
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return {
		plotIndex = plotIndex,
		rollingDoorClosed = if plotIndex then (plotDoorClosed[plotIndex] == true) else false,
		tiredLevel = if rt then rt.tiredLevel else 0,
		tiredAttr = player:GetAttribute("TiredLevel"),
		walkSpeed = if hum then hum.WalkSpeed else nil,
		canSleepNow = NightConfig.canSleepNow(WorldCycleService.getClockTime(), if rt then rt.tiredLevel else 0),
		clockTime = WorldCycleService.getClockTime(),
		dayIndex = WorldCycleService.getDayIndex(),
		cycleDay = WorldCycleService.getCycleDayCount(),
		lastBurglaryLoss = if rt then rt.lastBurglaryLoss else 0,
		totalNightsSlept = if rt then rt.totalNightsSlept else 0,
		atmExists = atmRig ~= nil and atmRig.model.Parent ~= nil,
		atmStatus = if atmRig then atmRig.model:GetAttribute("ATMStatus") else nil,
		doorsBuilt = (function()
			local n = 0
			for _ in pairs(plotDoors) do n += 1 end
			return n
		end)(),
		bedsBuilt = (function()
			local n = 0
			for _ in pairs(plotBeds) do n += 1 end
			return n
		end)(),
	}
end

-- =============================================================================
-- 7. BOOTSTRAP INIT
-- =============================================================================

function NightSecurityService.init(remotes: Folder)
	if initialized then
		return
	end
	initialized = true
	remotesFolder = remotes

	-- 1. Bangun RollingDoorLoket & KasurLoket di seluruh 6 plot (Plot_1..Plot_6)
	for plotIndex = 1, 6 do
		local plot = PlotService.getPlotModel(plotIndex)
		if plot then
			buildRollingDoorForPlot(plot, plotIndex)
			buildKasurForPlot(plot, plotIndex)
		end
	end

	-- 2. Bangun prop 3D ATM_BankKampung di teras kanan Bank Kampung Harapan & siapkan Teller 1/2
	buildATMBankKampung()
	setupBankKampungInterior()

	-- 3. Hubungkan RemoteEvent RequestNightAction
	local nightRemote = remotes:FindFirstChild(RemotesContract.ClientToServer.RequestNightAction)
	if nightRemote and nightRemote:IsA("RemoteEvent") then
		nightRemote.OnServerEvent:Connect(handleNightActionRemote)
	end

	local function setDoorAuto(plotIndex: number, player: Player, shouldClose: boolean)
		local rig = plotDoors[plotIndex]
		if not rig or rig.closed == shouldClose then
			return
		end
		applyRollingDoorStaticState(rig, shouldClose)
		PlotService.setRestMode(plotIndex, shouldClose)
		local rt = playerRuntime[player]
		if rt then
			syncNightStateToEconomy(player, rt, plotIndex)
		end
		fireNightStateSync(player, nil)
		EconomyService.sendToast(
			player,
			"info",
			if shouldClose
				then "Motor Rolling Door Otomatis menutup loket malam ini (aman 100%)."
				else "Motor Rolling Door Otomatis membuka loket di pagi hari."
		)
	end

	-- 4. Hubungkan sinyal melewati subuh (05:30) dari WorldCycleService
	WorldCycleService.onDawnCrossed(function(newCycleDay: number, newDayIndex: number, clockTime: number)
		for player, rt in pairs(playerRuntime) do
			if player.Parent and isCoffeeBuffActive(player) then
				rt.lastRestedCycleDay = newCycleDay
			end
		end
		handleDawnCrossed(newCycleDay, newDayIndex, clockTime, false)
	end)

	-- 5. Sinkronkan status canSleepNow & jalankan Motor Rolling Door Otomatis saat malam/pagi
	WorldCycleService.onCycleChanged(function()
		local clockNow = WorldCycleService.getClockTime()
		for player in pairs(playerRuntime) do
			if player.Parent then
				if hasRollingAutoPass(player) then
					local pIdx = PlotService.getPlayerPlotIndex(player)
					if pIdx then
						if clockNow >= NightConfig.Schedule.SleepWindowStartHour or clockNow < NightConfig.Schedule.DawnTiredHour then
							setDoorAuto(pIdx, player, true)
						elseif clockNow >= NightConfig.Schedule.MorningWakeHour and clockNow < 18.5 then
							setDoorAuto(pIdx, player, false)
						end
					end
				end
				fireNightStateSync(player, nil)
			end
		end
	end)
end

return NightSecurityService
