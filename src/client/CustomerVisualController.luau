--!strict
-- CustomerVisualController.luau
-- Merender NPC R15 antrean PPOB 100% di Client menggunakan Object Pool, animasi R15 Idle/Walk ringan,
-- label kebutuhan kecil 1 baris dengan MaxDistance ketat, serta menghidupkan 54 warga ambient kampung
-- (pejalan kaki patrol/loop multi-waypoint, pelari jogging pagi, reli aktif lapangan tenis & bulutangkis
-- lengkap dengan bola memantul & shuttlecock melambung, serta pasangan warga mengobrol bergantian).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)

local ClientState = require(script.Parent.ClientState)
local Theme = require(script.Parent.UI.Theme)
local Stride = require(script.Parent.NpcStride)
local Wardrobe = require(script.Parent.WargaOutfit)
local Route = require(ReplicatedStorage.Shared.CustomerRoute)

local CustomerVisualController = {}

local R15_IDLE_ANIM_ID = "rbxassetid://507766388"
local R15_WALK_ANIM_ID = "rbxassetid://507777826"
local R15_RUN_ANIM_ID = "rbxassetid://507767714"
local R15_SIT_ANIM_ID = "rbxassetid://2506281703"
local R15_SWING_ANIM_ID = "rbxassetid://522635514"

local CAMERA_CULL_RADIUS = 100.0
local CROWD_AMBIENT_CULL_RADIUS = 78.0
local DISTANT_LOD_INTERVAL = 0.16
local CHAT_TURN_INTERVAL = 4.5
local CROWD_THROTTLE_MIN_RIGS = 12
local FAR_CUSTOMER_THROTTLE_DIST = 115.0
local FAR_CUSTOMER_STEP_INTERVAL = 0.10 -- ~10 Hz saat > 12 rig aktif & jarak > 115 stud

type RigAnimBundle = {
	stride: Stride.Driver?,
	idleTrack: AnimationTrack?,
	walkTrack: AnimationTrack?,
	runTrack: AnimationTrack?,
	sitTrack: AnimationTrack?,
	swingTrack: AnimationTrack?,
	hipOffset: number,
}

type AmbientWalker = {
	rig: Model,
	anim: RigAnimBundle,
	mode: string, -- "patrol" | "loop" | "jog"
	waypoints: { Vector3 },
	prevIdx: number,
	currentIdx: number,
	forward: boolean,
	pos: Vector3,
	currentLook: Vector3,
	speed: number,
	velocity: number,
	pauseUntil: number,
	playingMove: boolean,
	animPaused: boolean,
	bridgeX: number?,
	bridgeHalfSpan: number?,
	bridgeLift: number?,
	nextDistantStepAt: number,
	lastStepAt: number,
}

type RallyPlayer = {
	rig: Model,
	anim: RigAnimBundle,
	side: string, -- "south" | "north"
	baseX: number,
	baseY: number,
	baseZ: number,
	currentX: number,
	playingWalk: boolean,
	lastSwungShot: number,
}

type AmbientRallyCourt = {
	sport: string, -- "tennis" | "badminton"
	groupId: string,
	centerX: number,
	netZ: number,
	southZ: number,
	northZ: number,
	courtY: number,
	shotDuration: number,
	lateralRange: number,
	southPlayer: RallyPlayer?,
	northPlayer: RallyPlayer?,
	serverBall: BasePart?,
	fallbackBall: BasePart?,
	ballName: string,
	timeOffset: number,
	nextDistantStepAt: number,
}

type AmbientChatSpeaker = {
	rig: Model,
	anim: RigAnimBundle,
	baseCFrame: CFrame,
	speakerIndex: number,
	lines: { string },
	lineCursor: number,
	billboard: BillboardGui,
	textLabel: TextLabel,
}

type AmbientChatGroup = {
	pairId: string,
	centerPos: Vector3,
	speakers: { AmbientChatSpeaker },
	activeSlot: number,
	nextSwitchAt: number,
	animPaused: boolean,
}

type ActiveReactionState = {
	billboard: BillboardGui,
	card: Frame,
	tail: Frame,
	tagLabel: TextLabel,
	msgLabel: TextLabel,
	scaleObj: UIScale,
	startedAt: number,
	expireAt: number,
	holdOpen: boolean,
	reaction: string,
}

type ActiveVisual = {
	id: string,
	plotIndex: number,
	archetypeId: string,
	rig: Model,
	anim: RigAnimBundle,
	currentCFrame: CFrame,
	targetCFrame: CFrame,
	waypoints: { CFrame },
	waypointIdx: number,
	isMoving: boolean,
	playingWalk: boolean,
	playingSit: boolean,
	data: ClientState.ClientCustomer,
	billboard: BillboardGui,
	pillCard: Frame,
	badgeLabel: TextLabel,
	nameLabel: TextLabel,
	patienceFill: Frame,
	reactionUi: ActiveReactionState?,
	lastState: string,
	lastStepAt: number,
	nextThrottledStepAt: number,
	lastPatienceUiAt: number,
	velocity: number,
	departing: boolean,
	removed: boolean,
	road: CFrame,
	travelled: number,
	edgeParts: {BasePart}?,
	skipEntryFade: boolean?,
}

local RALLY_SHOT_PATTERN: { number } = { -0.88, 0.78, -0.56, 0.94, -0.96, 0.48, 0.85, -0.70 }

type EmployeeVisual = {
	rig: Model,
	anim: RigAnimBundle,
	plotIndex: number,
	counterIndex: number,
	spot: CFrame,
	counter: Instance,
	offset: number,
	lastUpdate: number,
	serving: boolean,
	serviceAt: number,
}

local activeVisuals: { [string]: ActiveVisual } = {}
local employeeVisuals: { [string]: EmployeeVisual } = {}
local activeVisualCount = 0
local employeeVisualCount = 0
local visualSpawnSeq = 0
local lastReportedTotalRigs = -1
local lastReportedCrowdThrottle = false
local lastReportedFarThrottled = -1
local rigPools: { [string]: { Model } } = {}
local rigAnims: { [Model]: RigAnimBundle } = {}
local animatorTrackCache: { [Animator]: { [string]: AnimationTrack } } = setmetatable({}, { __mode = "k" }) :: any
local worldContainer: Folder? = nil
local renderConn: RBXScriptConnection? = nil
local ambientConns: { RBXScriptConnection } = {}
local plotSyncConns: { RBXScriptConnection } = {}
local hookedEmployeePlots: { [Model]: boolean } = {}
local employeeSyncQueued = false
local customerListenerRegistered = false
local stateListenerRegistered = false
local fxListenerRegistered = false
local lastKnownRebirthCount = -1
local rebirthCleanupUntil = 0
local nextChatSwayAt = 0

local idleAnimObj: Animation? = nil
local walkAnimObj: Animation? = nil
local runAnimObj: Animation? = nil
local sitAnimObj: Animation? = nil
local swingAnimObj: Animation? = nil

local registeredAmbientRigs: { [Model]: boolean } = {}
local neighbors: { [Model]: { driver: Stride.Driver, at: CFrame, outside: boolean } } = {}
local greetings: { [Model]: number } = {}
local greetingConnsByRig: { [Model]: RBXScriptConnection } = {}
local hidden: { [Model]: {
	count: number, parts: {[BasePart]: number}, labels: {[BillboardGui]: boolean}, conn: RBXScriptConnection
} } = {}
local originalByGuest: { [Model]: Model } = {}
local ambientWalkers: { AmbientWalker } = {}
local ambientRallyCourts: { [string]: AmbientRallyCourt } = {}
local ambientChatGroups: { [string]: AmbientChatGroup } = {}
local ambientChatGroupList: { AmbientChatGroup } = {}
local ambientCreatedBillboards: { BillboardGui } = {}

local function ensureAnimObjects(): (Animation, Animation, Animation, Animation, Animation)
	if not idleAnimObj then
		local a = Instance.new("Animation")
		a.Name = "NPC_R15_Idle"
		a.AnimationId = R15_IDLE_ANIM_ID
		idleAnimObj = a
	end
	if not walkAnimObj then
		local w = Instance.new("Animation")
		w.Name = "NPC_R15_Walk"
		w.AnimationId = R15_WALK_ANIM_ID
		walkAnimObj = w
	end
	if not runAnimObj then
		local r = Instance.new("Animation")
		r.Name = "NPC_R15_Run"
		r.AnimationId = R15_RUN_ANIM_ID
		runAnimObj = r
	end
	if not sitAnimObj then
		local s = Instance.new("Animation")
		s.Name = "NPC_R15_Sit"
		s.AnimationId = R15_SIT_ANIM_ID
		sitAnimObj = s
	end
	if not swingAnimObj then
		local sw = Instance.new("Animation")
		sw.Name = "NPC_R15_Swing"
		sw.AnimationId = R15_SWING_ANIM_ID
		swingAnimObj = sw
	end
	return idleAnimObj :: Animation,
		walkAnimObj :: Animation,
		runAnimObj :: Animation,
		sitAnimObj :: Animation,
		swingAnimObj :: Animation
end

local function measureHipOffset(rig: Model): number
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return 3.0
	end
	local minY = math.huge
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "LeftFoot" or d.Name == "RightFoot") then
			local bottomY = d.Position.Y - d.Size.Y * 0.5
			if bottomY < minY then
				minY = bottomY
			end
		end
	end
	if minY == math.huge then
		return 3.0
	end
	return math.clamp(hrp.Position.Y - minY, 2.2, 4.2)
end

local function loadTrackSafe(
	animator: Animator,
	anim: Animation,
	priority: Enum.AnimationPriority,
	looped: boolean
): AnimationTrack?
	local cache = animatorTrackCache[animator]
	if not cache then
		cache = {}
		animatorTrackCache[animator] = cache
	end

	local cachedTrack = cache[anim.AnimationId]
	if cachedTrack then
		cachedTrack.Priority = priority
		cachedTrack.Looped = looped
		return cachedTrack
	end

	-- Reuse existing track on this Animator if already loaded (prevents 64-track cap overflow)
	for _, existingTrack in ipairs(animator:GetPlayingAnimationTracks()) do
		if existingTrack.Animation and existingTrack.Animation.AnimationId == anim.AnimationId then
			existingTrack.Priority = priority
			existingTrack.Looped = looped
			cache[anim.AnimationId] = existingTrack
			animator:SetAttribute("TracksCached", true)
			return existingTrack
		end
	end
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok and track then
		track.Priority = priority
		track.Looped = looped
		cache[anim.AnimationId] = track
		animator:SetAttribute("TracksCached", true)
		return track
	end
	return nil
end

local function prepareRigAnimator(rig: Model, needExtendedTracks: boolean?): RigAnimBundle
	local existing = rigAnims[rig]
	if existing then
		if needExtendedTracks and (not existing.runTrack or not existing.swingTrack) then
			local hum = rig:FindFirstChildOfClass("Humanoid")
			local animator = hum and hum:FindFirstChildOfClass("Animator")
			if animator then
				local _, _, runAnim, _, swingAnim = ensureAnimObjects()
				if not existing.runTrack then
					existing.runTrack = loadTrackSafe(animator, runAnim, Enum.AnimationPriority.Movement, true)
				end
				if not existing.swingTrack then
					existing.swingTrack = loadTrackSafe(animator, swingAnim, Enum.AnimationPriority.Action, false)
				end
			end
		end
		return existing
	end

	local hipOffset = rig:GetAttribute("MeasuredHipOffset")
	if typeof(hipOffset) ~= "number" then
		hipOffset = measureHipOffset(rig)
		rig:SetAttribute("MeasuredHipOffset", hipOffset)
	end

	local bundle: RigAnimBundle = {
		stride = Stride.bind(rig, hipOffset :: number),
		idleTrack = nil,
		walkTrack = nil,
		runTrack = nil,
		sitTrack = nil,
		swingTrack = nil,
		hipOffset = hipOffset :: number,
	}

	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		local animator = hum:FindFirstChildOfClass("Animator")
		if not animator then
			local newAnimator = Instance.new("Animator")
			newAnimator.Parent = hum
			animator = newAnimator
		end
		local animInstance = animator :: Animator
		local idleAnim, walkAnim, runAnim, sitAnim, swingAnim = ensureAnimObjects()
		bundle.idleTrack = loadTrackSafe(animInstance, idleAnim, Enum.AnimationPriority.Idle, true)
		if not bundle.stride or needExtendedTracks then
			bundle.walkTrack = loadTrackSafe(animInstance, walkAnim, Enum.AnimationPriority.Movement, true)
		end
		bundle.sitTrack = loadTrackSafe(animInstance, sitAnim, Enum.AnimationPriority.Idle, true)
		if needExtendedTracks then
			bundle.runTrack = loadTrackSafe(animInstance, runAnim, Enum.AnimationPriority.Movement, true)
			bundle.swingTrack = loadTrackSafe(animInstance, swingAnim, Enum.AnimationPriority.Action, false)
		end
	end

	rigAnims[rig] = bundle
	return bundle
end

local function isCustomerSeated(data: ClientState.ClientCustomer): boolean
	if data.state == "LEAVING_HAPPY" or data.state == "LEAVING_ANGRY" or data.state == "APPROACHING_COUNTER" then
		return false
	end
	if data.state == "QUEUING_SEATED" or data.nodeType == "seat" then
		return true
	end
	if typeof(data.seatNodeName) == "string" and data.seatNodeName ~= "" and data.nodeType ~= "counter" then
		return true
	end
	return false
end

local function setRigMotionState(vis: ActiveVisual, moving: boolean)
	local stride = vis.anim.stride
	if stride then
		local sit = not moving and isCustomerSeated(vis.data)
		local track = vis.anim.sitTrack
		if sit ~= vis.playingSit and track then
			if sit then
				Stride.reset(stride)
				track:Play(0.22)
			else
				track:Stop(0.16)
			end
			vis.playingSit = sit
		end
		vis.playingWalk = moving
		return
	end
	if moving then
		if not vis.playingWalk then
			vis.playingWalk = true
			vis.playingSit = false
			if vis.anim.idleTrack and vis.anim.idleTrack.IsPlaying then
				vis.anim.idleTrack:Stop(0.18)
			end
			if vis.anim.sitTrack and vis.anim.sitTrack.IsPlaying then
				vis.anim.sitTrack:Stop(0.16)
			end
			if vis.anim.walkTrack and not vis.anim.walkTrack.IsPlaying then
				vis.anim.walkTrack:Play(0.18, 1, CustomersConfig.WalkSpeedStudsPerSec/6.6)
			end
		end
	else
		local wantSit = isCustomerSeated(vis.data)
		if vis.playingWalk then
			vis.playingWalk = false
			if vis.anim.walkTrack and vis.anim.walkTrack.IsPlaying then
				vis.anim.walkTrack:Stop(0.2)
			end
		end
		if wantSit and vis.anim.sitTrack then
			if not vis.playingSit or not vis.anim.sitTrack.IsPlaying then
				vis.playingSit = true
				if vis.anim.idleTrack and vis.anim.idleTrack.IsPlaying then
					vis.anim.idleTrack:Stop(0.18)
				end
				vis.anim.sitTrack:Play(0.2, 1, 0.92)
			end
		else
			if vis.playingSit then
				vis.playingSit = false
				if vis.anim.sitTrack and vis.anim.sitTrack.IsPlaying then
					vis.anim.sitTrack:Stop(0.18)
				end
			end
			if vis.anim.idleTrack and not vis.anim.idleTrack.IsPlaying then
				vis.anim.idleTrack:Play(0.2)
			end
		end
	end
end

local function getPlot(plotIndex: number): Model?
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	local p = plots:FindFirstChild("Plot_" .. tostring(plotIndex))
	if p and p:IsA("Model") then
		return p
	end
	return nil
end

local function getFloorAlignedCFrame(anchor: BasePart, hipOffset: number): CFrame
	local pos = anchor.Position
	local floorY = pos.Y - anchor.Size.Y * 0.5
	local look = anchor.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, 1)
	else
		flatLook = flatLook.Unit
	end
	local rootPos = Vector3.new(pos.X, floorY + hipOffset, pos.Z)
	return CFrame.lookAt(rootPos, rootPos + flatLook)
end

local function resolveTargetCFrame(data: ClientState.ClientCustomer, hipOffset: number): CFrame?
	local plot = getPlot(data.plotIndex)
	if not plot then
		return nil
	end

	if data.state == "LEAVING_HAPPY" or data.state == "LEAVING_ANGRY" then
		local exitPart = plot:FindFirstChild("ExitPoint")
		if exitPart and exitPart:IsA("BasePart") then
			return getFloorAlignedCFrame(exitPart, hipOffset)
		end
	end

	if data.nodeType == "counter" and data.counterIndex then
		local counterName = "Counter_" .. tostring(data.counterIndex)
		local counters = plot:FindFirstChild("Counters")
		local cFolder = counters and counters:FindFirstChild(counterName)
		if not cFolder then
			local expZones = plot:FindFirstChild("ExpansionZones")
			cFolder = expZones and expZones:FindFirstChild(counterName, true)
		end
		local spot = cFolder and cFolder:FindFirstChild("CustomerSpot")
		if spot and spot:IsA("BasePart") then
			local aligned = getFloorAlignedCFrame(spot, hipOffset)
			local targetLookAnchor = cFolder and (cFolder:FindFirstChild("EmployeeSpot") or cFolder:FindFirstChild("InteractPart"))
			if targetLookAnchor and targetLookAnchor:IsA("BasePart") then
				local toCashier = Vector3.new(
					targetLookAnchor.Position.X - spot.Position.X,
					0,
					targetLookAnchor.Position.Z - spot.Position.Z
				)
				if toCashier.Magnitude > 0.1 then
					return CFrame.lookAt(aligned.Position, aligned.Position + toCashier.Unit)
				end
			end
			return aligned
		end
	end

	-- Dukungan kursi tunggu R15 di SeatNode_01..08 (Milestone 2)
	if (typeof(data.seatNodeName) == "string" and data.seatNodeName ~= "") or data.nodeType == "seat" then
		local seatNodes = plot:FindFirstChild("SeatNodes")
		if seatNodes then
			local seatName = if typeof(data.seatNodeName) == "string" and data.seatNodeName ~= ""
				then data.seatNodeName
				else string.format("SeatNode_%02d", math.max(1, data.nodeIndex))
			local seat = seatNodes:FindFirstChild(seatName)
			if seat and seat:IsA("BasePart") then
				-- Turunkan sedikit hipOffset saat duduk santai di kursi/bangku/sofa tunggu
				return getFloorAlignedCFrame(seat, math.max(1.85, hipOffset - 0.55))
			end
		end
	end

	if data.nodeType == "queue" and data.nodeIndex > 0 then
		local qNodes = plot:FindFirstChild("QueueNodes")
		local node = qNodes and qNodes:FindFirstChild(string.format("QueueNode_%02d", data.nodeIndex))
		if node and node:IsA("BasePart") then
			return getFloorAlignedCFrame(node, hipOffset)
		end
	end

	local spawnPart = plot:FindFirstChild("SpawnPoint")
	if spawnPart and spawnPart:IsA("BasePart") then
		return getFloorAlignedCFrame(spawnPart, hipOffset)
	end
	return nil
end

local function classifyPlotZone(localPos: Vector3): string
	if localPos.Z <= -12.5 then
		return "courtyard"
	elseif localPos.X < 2.0 then
		return "ruko"
	elseif localPos.Z <= 5.0 then
		return "wing1"
	else
		return "wing2"
	end
end

local function buildPathWaypoints(
	plot: Model,
	fromWorldPos: Vector3,
	targetCf: CFrame,
	data: ClientState.ClientCustomer,
	hipOffset: number
): { CFrame }
	local refPart = (plot:FindFirstChild("PlotGround") or plot.PrimaryPart) :: BasePart?
	if not refPart then
		return { targetCf }
	end

	local refCf = refPart.CFrame
	local fromLocal = refCf:PointToObjectSpace(fromWorldPos)
	local toLocal = refCf:PointToObjectSpace(targetCf.Position)
	local finalTargetCf = targetCf

	if data.state == "LEAVING_HAPPY" or data.state == "LEAVING_ANGRY" then
		local sumBytes = 0
		for i = 1, #data.id do
			sumBytes += string.byte(data.id, i)
		end
		local spread = ((sumBytes % 5) - 2) * 0.85
		toLocal = Vector3.new(toLocal.X + spread, toLocal.Y, toLocal.Z)
		finalTargetCf = CFrame.new(refCf:PointToWorldSpace(toLocal)) * targetCf.Rotation
	end

	local floorY = refPart.Size.Y * 0.5 + hipOffset
	local rukoDoor = Vector3.new(-13.5, floorY, -14.2)
	local wing1Apron = Vector3.new(14.5, floorY, -16.8)
	local wing1Aisle = Vector3.new(13.2, floorY, -4.5)
	local wing2Arch = Vector3.new(14.2, floorY, 5.5)

	local fromZone = classifyPlotZone(fromLocal)
	local toZone = classifyPlotZone(toLocal)
	local rawIntermediates: { Vector3 } = {}

	local function pushIfForward(pt: Vector3, skipCondition: boolean)
		if skipCondition then
			return
		end
		local prev = if #rawIntermediates > 0 then rawIntermediates[#rawIntermediates] else fromLocal
		local xzPrev = Vector2.new(pt.X - prev.X, pt.Z - prev.Z).Magnitude
		local xzTarget = Vector2.new(toLocal.X - pt.X, toLocal.Z - pt.Z).Magnitude
		if xzPrev >= 1.0 and xzTarget >= 1.0 then
			table.insert(rawIntermediates, pt)
		end
	end

	if fromZone ~= toZone then
		if fromZone == "courtyard" and toZone == "ruko" then
			local alreadyAtDoor = fromLocal.Z > -14.2 and math.abs(fromLocal.X - (-13.5)) < 3.0
			pushIfForward(rukoDoor, alreadyAtDoor)
		elseif fromZone == "ruko" and toZone == "courtyard" then
			pushIfForward(rukoDoor, fromLocal.Z <= -14.0)
		elseif fromZone == "courtyard" and toZone == "wing1" then
			local pastApron = fromLocal.Z > -16.8 and fromLocal.X >= 9.5 and fromLocal.X <= 19.5
			pushIfForward(wing1Apron, pastApron)
		elseif fromZone == "wing1" and toZone == "courtyard" then
			pushIfForward(wing1Apron, fromLocal.Z <= -16.8)
		elseif fromZone == "ruko" and toZone == "wing1" then
			pushIfForward(rukoDoor, fromLocal.Z <= -14.0)
			pushIfForward(wing1Apron, false)
		elseif fromZone == "wing1" and toZone == "ruko" then
			pushIfForward(wing1Apron, fromLocal.Z <= -16.8)
			pushIfForward(rukoDoor, false)
		elseif fromZone == "courtyard" and toZone == "wing2" then
			local pastApron = fromLocal.Z > -16.8 and fromLocal.X >= 9.5 and fromLocal.X <= 19.5
			local pastAisle = fromLocal.Z > -4.5 and fromLocal.X >= 9.5 and fromLocal.X <= 15.0
			pushIfForward(wing1Apron, pastApron)
			pushIfForward(wing1Aisle, pastAisle)
			pushIfForward(wing2Arch, fromLocal.Z > 5.5)
		elseif fromZone == "ruko" and toZone == "wing2" then
			pushIfForward(rukoDoor, fromLocal.Z <= -14.0)
			pushIfForward(wing1Apron, false)
			pushIfForward(wing1Aisle, false)
			pushIfForward(wing2Arch, false)
		elseif fromZone == "wing1" and toZone == "wing2" then
			local pastAisle = fromLocal.Z > -4.5 and fromLocal.X <= 15.0
			pushIfForward(wing1Aisle, pastAisle)
			pushIfForward(wing2Arch, fromLocal.Z > 5.5)
		elseif fromZone == "wing2" and toZone == "wing1" then
			pushIfForward(wing2Arch, fromLocal.Z <= 5.5)
			local needAisle = toLocal.Z < -4.5 or toLocal.X > 15.0
			pushIfForward(wing1Aisle, not needAisle)
		elseif fromZone == "wing2" and toZone == "courtyard" then
			pushIfForward(wing2Arch, fromLocal.Z <= 5.5)
			pushIfForward(wing1Aisle, false)
			pushIfForward(wing1Apron, false)
		elseif fromZone == "wing2" and toZone == "ruko" then
			pushIfForward(wing2Arch, fromLocal.Z <= 5.5)
			pushIfForward(wing1Aisle, false)
			pushIfForward(wing1Apron, false)
			pushIfForward(rukoDoor, false)
		end
	end

	local waypoints: { CFrame } = {}
	for i, localPt in ipairs(rawIntermediates) do
		local wpWorld = refCf:PointToWorldSpace(localPt)
		local nextWorld = if i < #rawIntermediates
			then refCf:PointToWorldSpace(rawIntermediates[i + 1])
			else finalTargetCf.Position
		local flatDir = Vector3.new(nextWorld.X - wpWorld.X, 0, nextWorld.Z - wpWorld.Z)
		local wpCf = if flatDir.Magnitude > 0.05
			then CFrame.lookAt(wpWorld, wpWorld + flatDir.Unit)
			else (CFrame.new(wpWorld) * finalTargetCf.Rotation)
		table.insert(waypoints, wpCf)
	end
	table.insert(waypoints, finalTargetCf)
	return waypoints
end

local function approachFrames(plot: Model, spot: CFrame, id: string, outbound: boolean, hip: number): { CFrame }
	local path = Route.journey(plot, spot.Position, id, outbound, hip)
	local result: { CFrame } = {}
	for i, pos in path do
		local nextPos = path[i + 1] or (pos + pos - path[i - 1])
		local flat = Vector3.new(nextPos.X - pos.X, 0, nextPos.Z - pos.Z)
		local facing = if flat.Magnitude > 0.01 then CFrame.lookAt(pos, pos + flat) else CFrame.new(pos)
		result[i] = if i == #path and not outbound then spot else facing
	end
	return result
end

-- One turn per tick, including the 180-degree turn after receiving a receipt.
local function turn(current: CFrame, at: Vector3, direction: Vector3, dt: number): CFrame
	if direction.Magnitude < 0.001 then
		return CFrame.new(at) * current.Rotation
	end
	local from = current.LookVector
	local angle = math.atan2(from:Cross(direction).Y, from:Dot(direction))
	local yaw = math.clamp(angle * (1 - math.exp(-dt*13)), -dt*9, dt*9)
	return CFrame.new(at) * CFrame.Angles(0, yaw, 0) * current.Rotation
end

-- Keep the unspent distance across waypoint boundaries, particularly on
-- low-FPS clients and when resuming an in-progress route after a late join.
local function advance(vis: ActiveVisual, distance: number, dt: number)
	local cf = vis.currentCFrame
	local here = cf.Position
	local heading = cf.LookVector
	while vis.isMoving and distance > 0 do
		local point = vis.waypoints[vis.waypointIdx]
		local delta = point.Position - here
		local step = Vector3.new(delta.X, 0, delta.Z)
		local gap = step.Magnitude
		if gap > 0.001 then
			heading = step.Unit
		end
		vis.travelled += math.min(distance, gap)
		if gap <= distance or gap < 0.001 then
			here = point.Position
			distance -= gap
			vis.waypointIdx += 1
			if vis.waypointIdx > #vis.waypoints then
				vis.isMoving = false
				heading = vis.targetCFrame.LookVector
				setRigMotionState(vis, false)
			end
		else
			here = here:Lerp(point.Position, distance / gap)
			distance = 0
		end
	end
	vis.currentCFrame = turn(cf, here, heading, dt)
end

local function fadeAtGate(vis: ActiveVisual, alpha: number)
	if not vis.edgeParts then
		local parts = {}
		for _, p in vis.rig:GetDescendants() do
			if p:IsA("BasePart") then table.insert(parts, p) end
		end
		vis.edgeParts = parts
	end
	for _, part in vis.edgeParts :: {BasePart} do
		part.LocalTransparencyModifier = math.clamp(alpha, 0, 1)
	end
end

local function isOutsidePlotCourtyard(roadCf: CFrame, worldPos: Vector3): boolean
	local localPos = roadCf:PointToObjectSpace(worldPos)
	return math.abs(localPos.X) > 28.0 or localPos.Z < -28.0 or localPos.Z > 28.0
end

local function framesFromWorldPoints(
	points: { Vector3 },
	targetSpot: CFrame,
	hip: number,
	initialPivot: CFrame?
): { CFrame }
	local result: { CFrame } = {}
	local count = #points
	if count == 0 then
		return { targetSpot }
	end
	local lifted: { Vector3 } = {}
	for i, p in ipairs(points) do
		lifted[i] = Vector3.new(p.X, p.Y + hip, p.Z)
	end
	if initialPivot then
		local gapXZ = Vector2.new(
			initialPivot.Position.X - lifted[1].X,
			initialPivot.Position.Z - lifted[1].Z
		).Magnitude
		if gapXZ < 6.0 then
			lifted[1] = Vector3.new(initialPivot.Position.X, lifted[1].Y, initialPivot.Position.Z)
		end
	end
	for i, pos in ipairs(lifted) do
		if i == 1 and initialPivot then
			result[i] = CFrame.new(pos) * initialPivot.Rotation
		elseif i == count then
			result[i] = targetSpot
		else
			local nextPos = lifted[i + 1] or targetSpot.Position
			local flat = Vector3.new(nextPos.X - pos.X, 0, nextPos.Z - pos.Z)
			result[i] = if flat.Magnitude > 0.01 then CFrame.lookAt(pos, pos + flat.Unit) else CFrame.new(pos)
		end
	end
	return result
end

local function beginDeparture(vis: ActiveVisual, plot: Model)
	if vis.departing then return end
	local path = approachFrames(plot, vis.currentCFrame, vis.id, true, vis.anim.hipOffset)
	if vis.isMoving and isOutsidePlotCourtyard(vis.road, vis.currentCFrame.Position) then
		-- If the shop closes while someone is still on the sidewalk, they
		-- turn back there instead of making a detour across the courtyard.
		local reverse: {CFrame} = { vis.currentCFrame }
		for i = vis.waypointIdx - 1, 1, -1 do
			table.insert(reverse, vis.waypoints[i])
		end
		if #reverse > 1 then
			path = reverse
		end
	end
	vis.waypoints = path
	vis.waypointIdx = 2
	vis.targetCFrame = path[#path]
	vis.isMoving = true
	vis.departing = true
	vis.lastStepAt = os.clock()
	vis.velocity = 0
	vis.travelled = 0
	setRigMotionState(vis, true)
end

local function acquireRig(archetypeId: string, poolId: string): Model?
	local pool = rigPools[poolId]
	if pool and #pool > 0 then
		return table.remove(pool)
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	-- Pivot v1.1: prioritas folder rig R15 di ReplicatedStorage.Assets.Customers
	local rigsFolder = assets and (assets:FindFirstChild("Customers") or assets:FindFirstChild("CustomerRigs"))
	if not rigsFolder then
		return nil
	end

	local arch = CustomersConfig.Archetypes[archetypeId]
	local rigName = if arch then arch.rigName else archetypeId
	local prefab = rigsFolder:FindFirstChild(rigName) or rigsFolder:GetChildren()[1]
	if prefab and prefab:IsA("Model") then
		if typeof(prefab:GetAttribute("MeasuredHipOffset")) ~= "number" then
			prefab:SetAttribute("MeasuredHipOffset", measureHipOffset(prefab))
		end
		return prefab:Clone()
	end
	return nil
end

-- Reference counting handles residents simultaneously invited by two plots.
-- Preserve local visibility even for a newly opened umbrella or a new label.
local function hideResident(source: Model, guest: Model)
	originalByGuest[guest] = source
	local state = hidden[source]
	if state then state.count += 1 return end
	local parts: {[BasePart]: number} = {}
	local labels: {[BillboardGui]: boolean} = {}
	local function conceal(item: Instance)
		if item:IsA("BasePart") then
			parts[item] = item.LocalTransparencyModifier
			item.LocalTransparencyModifier = 1
		elseif item:IsA("BillboardGui") then
			labels[item] = item.Enabled
			item.Enabled = false
		end
	end
	source:SetAttribute("SedangMampir", true)
	for _, item in source:GetDescendants() do conceal(item) end
	hidden[source] = {count = 1, parts = parts, labels = labels, conn = source.DescendantAdded:Connect(conceal)}
end

local function restoreResident(guest: Model)
	local source = originalByGuest[guest]
	if not source then return end
	originalByGuest[guest] = nil
	local state = hidden[source]
	if not state then return end
	state.count -= 1
	if state.count > 0 then return end
	hidden[source] = nil
	state.conn:Disconnect()
	for part, alpha in state.parts do
		if part.Parent then part.LocalTransparencyModifier = alpha end
	end
	for bb, enabled in state.labels do
		if bb.Parent then bb.Enabled = enabled end
	end
	if source.Parent then source:SetAttribute("SedangMampir", nil) end
end

-- The server names the invited resident, never an asset id. Only clone a
-- known local R15 under Map, the opener, or the cashier pool. Customers
-- must not inherit proximity prompts, quest badges or the original role.
local function invitedRig(id: string?): (Model?, CFrame?)
	if not id or id == "" then return nil, nil end
	local path = string.split(id, ".")
	local original: Instance? = nil
	if id == "Tetangga_warga_ronda" then
		original = Workspace:FindFirstChild(id)
	elseif path[1] == "Workspace" and (path[2] == "Map" or path[2] == "ClientCustomerPool" or path[2] == "Plots") then
		original = Workspace
		for i = 2, #path do
			original = original and original:FindFirstChild(path[i])
		end
	end
	if not (original and original:IsA("Model") and original.Archivable
		and original:FindFirstChild("HumanoidRootPart") and original:FindFirstChildOfClass("Humanoid")) then
		return nil, nil
	end
	local sourcePivot = original:GetPivot()
	local rig = original:Clone()
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	rig.PrimaryPart = root
	for _, tag in rig:GetTags() do rig:RemoveTag(tag) end
	for key in rig:GetAttributes() do rig:SetAttribute(key, nil) end
	rig:SetAttribute("Undangan", true)
	local hip = Wardrobe.prepareVisitor(rig)
	if not hip then
		rig:Destroy()
		return nil, nil
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.EvaluateStateMachine = false
		rig:SetAttribute("MeasuredHipOffset", hip)
	end
	for _, node in rig:GetDescendants() do
		if node:IsA("ProximityPrompt") or node:IsA("BillboardGui") or node:IsA("LuaSourceContainer")
			or node:IsA("ClickDetector") or node:IsA("Sound") or node.Name == "PayungGang"
			or node.Name == "PromptPart" or node:IsA("Highlight") then
			node:Destroy()
		elseif node:IsA("BasePart") then
			node.LocalTransparencyModifier = 0
			node.CanCollide, node.CanTouch, node.CanQuery = false, false, false
			node.Anchored = node == root
		end
	end
	hideResident(original, rig)
	return rig, sourcePivot
end

local function clearVIPDecorations(rig: Model)
	local existingHL = rig:FindFirstChild("VIPJuraganHighlight")
	if existingHL then
		existingHL:Destroy()
	end
	local existingAccent = rig:FindFirstChild("VIPGoldAccent")
	if existingAccent then
		existingAccent:Destroy()
	end
end

local function hideVIPDecorations(rig: Model)
	local existingHL = rig:FindFirstChild("VIPJuraganHighlight")
	if existingHL and existingHL:IsA("Highlight") then
		existingHL.Enabled = false
	end
	local existingAccent = rig:FindFirstChild("VIPGoldAccent")
	if existingAccent and existingAccent:IsA("BasePart") then
		existingAccent.Transparency = 1
	end
end

local function applyVIPDecorations(rig: Model, pillCard: Frame, isVIP: boolean)
	local stroke = pillCard:FindFirstChildOfClass("UIStroke")
	if not isVIP then
		hideVIPDecorations(rig)
		pillCard.BackgroundColor3 = Theme.Colors.ReceiptPaper
		if stroke then
			stroke.Color = Theme.Colors.PrimaryDark
			stroke.Thickness = 1
		end
		return
	end

	-- Kartu overhead VIP bernuansa emas hangat 1 baris ringkas (tidak menutup layar)
	pillCard.BackgroundColor3 = Color3.fromRGB(255, 248, 224)
	if stroke then
		stroke.Color = Color3.fromRGB(229, 160, 0)
		stroke.Thickness = 1.6
	end

	-- Highlight Warm Gold lembut (Occluded agar tidak tembus dinding)
	local existingHL = rig:FindFirstChild("VIPJuraganHighlight")
	if existingHL and existingHL:IsA("Highlight") then
		existingHL.Enabled = true
	else
		local hl = Instance.new("Highlight")
		hl.Name = "VIPJuraganHighlight"
		hl.FillColor = Color3.fromRGB(255, 208, 72)
		hl.FillTransparency = 0.85
		hl.OutlineColor = Color3.fromRGB(242, 174, 16)
		hl.OutlineTransparency = 0.16
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = rig
	end

	-- Pin / bros emas ringan terpasang rapi di dada R15 UpperTorso
	local existingAccent = rig:FindFirstChild("VIPGoldAccent")
	if existingAccent and existingAccent:IsA("BasePart") then
		existingAccent.Transparency = 0
	else
		local torso = rig:FindFirstChild("UpperTorso") or rig:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			local pin = Instance.new("Part")
			pin.Name = "VIPGoldAccent"
			pin.Shape = Enum.PartType.Cylinder
			pin.Size = Vector3.new(0.08, 0.34, 0.34)
			pin.Color = Color3.fromRGB(246, 192, 42)
			pin.Material = Enum.Material.SmoothPlastic
			pin.CanCollide = false
			pin.CanQuery = false
			pin.CanTouch = false
			pin.CastShadow = false
			pin.Massless = true
			pin.Anchored = torso.Anchored
			-- Posisi bros kecil di dada kiri atas menghadap depan
			pin.CFrame = torso.CFrame * CFrame.new(-0.34, 0.24, -(torso.Size.Z * 0.5 + 0.04)) * CFrame.Angles(0, math.rad(90), 0)
			pin.Parent = rig

			local weld = Instance.new("WeldConstraint")
			weld.Part0 = torso
			weld.Part1 = pin
			weld.Parent = pin
		end
	end
end

local function releaseRig(archetypeId: string, rig: Model)
	greetings[rig] = nil
	rig:SetAttribute("SedangDisapa", nil)
	rig:SetAttribute("SedangMenerima", nil)
	rig:SetAttribute("PoseLeherManual", nil)
	local anim = rigAnims[rig]
	if anim then
		Stride.reset(anim.stride)
		if anim.walkTrack and anim.walkTrack.IsPlaying then
			anim.walkTrack:Stop(0)
		end
		if anim.idleTrack and anim.idleTrack.IsPlaying then
			anim.idleTrack:Stop(0)
		end
		if anim.sitTrack and anim.sitTrack.IsPlaying then
			anim.sitTrack:Stop(0)
		end
	end
	hideVIPDecorations(rig)
	-- A one-off costume must never become a random customer in the pool.
	if rig:GetAttribute("Undangan") then
		restoreResident(rig)
		local animator = rig:FindFirstChildWhichIsA("Animator", true)
		if animator then animatorTrackCache[animator] = nil end
		rigAnims[rig] = nil
		rig:Destroy()
		return
	end
	local existingBb = rig:FindFirstChild("CustomerOverhead", true)
	if existingBb and existingBb:IsA("BillboardGui") then
		existingBb.Enabled = false
	end
	local existingReact = rig:FindFirstChild("CustomerReactionBubble", true)
	if existingReact and existingReact:IsA("BillboardGui") then
		existingReact.Enabled = false
	end
	rig.Parent = nil
	local pool = rigPools[archetypeId]
	if not pool then
		pool = {}
		rigPools[archetypeId] = pool
	end
	if #pool < 5 then
		table.insert(pool, rig)
	else
		rigAnims[rig] = nil
		rig:Destroy()
	end
end

local REACTION_STYLE: { [string]: {
	tag: string,
	bg: Color3,
	border: Color3,
	tagBg: Color3,
	text: Color3,
	defaultMsg: string,
	defaultHoldSec: number,
} } = {
	admin_complain = {
		tag = "PROTES ADMIN",
		bg = Color3.fromRGB(255, 246, 214),
		border = Color3.fromRGB(196, 124, 18),
		tagBg = Color3.fromRGB(196, 124, 18),
		text = Color3.fromRGB(54, 34, 14),
		defaultMsg = "Waduh, biaya adminnya lumayan mahal ya di sini...",
		defaultHoldSec = 4.5,
	},
	admin_walkout = {
		tag = "BATAL!",
		bg = Color3.fromRGB(255, 235, 232),
		border = Color3.fromRGB(194, 52, 44),
		tagBg = Color3.fromRGB(194, 52, 44),
		text = Color3.fromRGB(78, 18, 16),
		defaultMsg = "Busyet adminnya kemahalan! Saya bayar di loket lain aja!",
		defaultHoldSec = 4.6,
	},
	wrong_idpel_reject = {
		tag = "SALAH NAMA!",
		bg = Color3.fromRGB(255, 235, 232),
		border = Color3.fromRGB(194, 52, 44),
		tagBg = Color3.fromRGB(194, 52, 44),
		text = Color3.fromRGB(78, 18, 16),
		defaultMsg = "Lho Mas/Mbak, kok struknya nama orang lain?! Nomor saya kan beda!",
		defaultHoldSec = 5.2,
	},
	overchange_honest = {
		tag = "WARGA JUJUR",
		bg = Color3.fromRGB(232, 250, 238),
		border = Color3.fromRGB(24, 138, 86),
		tagBg = Color3.fromRGB(24, 138, 86),
		text = Color3.fromRGB(18, 62, 38),
		defaultMsg = "Eh Mas/Mbak, kembaliannya kelebihan! Ini saya balikin selisihnya ya.",
		defaultHoldSec = 4.4,
	},
	overchange_keep = {
		tag = "KEMBALIAN",
		bg = Color3.fromRGB(252, 249, 242),
		border = Color3.fromRGB(124, 110, 90),
		tagBg = Color3.fromRGB(112, 96, 76),
		text = Color3.fromRGB(42, 36, 30),
		defaultMsg = "Makasih banyak ya! Saya pamit dulu~",
		defaultHoldSec = 3.6,
	},
	underchange_chill = {
		tag = "SANTAI",
		bg = Color3.fromRGB(252, 249, 242),
		border = Color3.fromRGB(124, 110, 90),
		tagBg = Color3.fromRGB(98, 118, 92),
		text = Color3.fromRGB(42, 36, 30),
		defaultMsg = "Kurang dikit nggak apa-apa deh, santai aja.",
		defaultHoldSec = 3.8,
	},
	underchange_annoyed = {
		tag = "KECEWA",
		bg = Color3.fromRGB(255, 246, 214),
		border = Color3.fromRGB(196, 124, 18),
		tagBg = Color3.fromRGB(186, 98, 22),
		text = Color3.fromRGB(54, 34, 14),
		defaultMsg = "Hitung kembalian kok kurang sih! Lain kali yang teliti ya.",
		defaultHoldSec = 4.5,
	},
	underchange_demand = {
		tag = "TAGIH KURANG!",
		bg = Color3.fromRGB(255, 235, 232),
		border = Color3.fromRGB(194, 52, 44),
		tagBg = Color3.fromRGB(194, 52, 44),
		text = Color3.fromRGB(78, 18, 16),
		defaultMsg = "Masih kurang nih kembaliannya, pas-in dulu dong!",
		defaultHoldSec = 18.0,
	},
	cashier_tired = {
		tag = "CELETUK WARGA",
		bg = Color3.fromRGB(246, 244, 255),
		border = Color3.fromRGB(98, 92, 148),
		tagBg = Color3.fromRGB(88, 82, 138),
		text = Color3.fromRGB(36, 32, 58),
		defaultMsg = "Kasirnya ngantuk berat tuh, matanya udah lima watt...",
		defaultHoldSec = 4.2,
	},
	clarify_idpel = {
		tag = "KONFIRMASI",
		bg = Color3.fromRGB(236, 246, 255),
		border = Color3.fromRGB(48, 118, 192),
		tagBg = Color3.fromRGB(48, 118, 192),
		text = Color3.fromRGB(22, 42, 68),
		defaultMsg = "Nomor saya yang benar sesuai catatan ya, Nak.",
		defaultHoldSec = 4.4,
	},
}

local function ensureReactionUi(vis: ActiveVisual): ActiveReactionState
	if vis.reactionUi and vis.reactionUi.billboard.Parent == vis.rig then
		return vis.reactionUi
	end
	local old = vis.rig:FindFirstChild("CustomerReactionBubble")
	if old then
		old:Destroy()
	end
	local head = vis.rig:FindFirstChild("Head") or vis.rig.PrimaryPart
	local bb = Instance.new("BillboardGui")
	bb.Name = "CustomerReactionBubble"
	bb.Size = UDim2.fromOffset(234, 56)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 2.22, 0)
	bb.Enabled = false
	bb.AlwaysOnTop = false
	bb.MaxDistance = 28
	bb.LightInfluence = 0
	bb.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bb.Adornee = head :: BasePart?
	bb.Parent = vis.rig

	local root = Instance.new("Frame")
	root.Name = "BubbleRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = bb

	local scaleObj = Instance.new("UIScale")
	scaleObj.Scale = 1
	scaleObj.Parent = root

	local tail = Instance.new("Frame")
	tail.Name = "Tail"
	tail.Size = UDim2.fromOffset(10, 10)
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = UDim2.new(0.5, 0, 1, -4)
	tail.Rotation = 45
	tail.BackgroundColor3 = Color3.fromRGB(252, 249, 242)
	tail.BorderSizePixel = 0
	tail.ZIndex = 1
	tail.Parent = root

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.new(1, 0, 1, -6)
	card.BackgroundColor3 = Color3.fromRGB(252, 249, 242)
	card.BorderSizePixel = 0
	card.ZIndex = 2
	card.Parent = root

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(124, 110, 90)
	stroke.Thickness = 1.6
	stroke.Parent = card

	local tag = Instance.new("TextLabel")
	tag.Name = "TagLabel"
	tag.Size = UDim2.new(0, 96, 0, 15)
	tag.Position = UDim2.fromOffset(7, 4)
	tag.BackgroundColor3 = Color3.fromRGB(194, 52, 44)
	tag.TextColor3 = Color3.fromRGB(255, 255, 255)
	tag.Font = Theme.Fonts.Heading
	tag.AutoLocalize = false
	tag.TextScaled = true
	tag.Text = "REAKSI"
	tag.ZIndex = 3
	tag.Parent = card
	local tagCorner = Instance.new("UICorner")
	tagCorner.CornerRadius = UDim.new(0, 4)
	tagCorner.Parent = tag
	local tagPad = Instance.new("UIPadding")
	tagPad.PaddingLeft = UDim.new(0, 4)
	tagPad.PaddingRight = UDim.new(0, 4)
	tagPad.Parent = tag

	local msg = Instance.new("TextLabel")
	msg.Name = "MessageLabel"
	msg.Size = UDim2.new(1, -14, 1, -23)
	msg.Position = UDim2.fromOffset(7, 20)
	msg.BackgroundTransparency = 1
	msg.TextColor3 = Color3.fromRGB(42, 36, 30)
	msg.Font = Theme.Fonts.SemiBold
	msg.TextXAlignment = Enum.TextXAlignment.Left
	msg.TextYAlignment = Enum.TextYAlignment.Center
	msg.AutoLocalize = false
	msg.TextWrapped = true
	msg.TextScaled = true
	msg.Text = ""
	msg.ZIndex = 3
	msg.Parent = card
	local msgConstraint = Instance.new("UITextSizeConstraint")
	msgConstraint.MinTextSize = 11
	msgConstraint.MaxTextSize = 15
	msgConstraint.Parent = msg

	local state: ActiveReactionState = {
		billboard = bb,
		card = card,
		tail = tail,
		tagLabel = tag,
		msgLabel = msg,
		scaleObj = scaleObj,
		startedAt = 0,
		expireAt = 0,
		holdOpen = false,
		reaction = "",
	}
	vis.reactionUi = state
	return state
end

local function hideCustomerReactionOnVis(vis: ActiveVisual)
	local r = vis.reactionUi
	if not r then
		return
	end
	r.holdOpen = false
	r.expireAt = 0
	r.billboard.Enabled = false
end

local function applyCustomerReactionToVis(
	vis: ActiveVisual,
	reaction: string,
	message: string?,
	holdSec: number?,
	holdOpen: boolean?
)
	local style = REACTION_STYLE[reaction] or REACTION_STYLE.underchange_chill
	local ui = ensureReactionUi(vis)
	local now = os.clock()
	local text = if typeof(message) == "string" and message ~= "" then message else style.defaultMsg
	local dur = if typeof(holdSec) == "number" and holdSec > 0 then holdSec else style.defaultHoldSec
	local keepOpen = if typeof(holdOpen) == "boolean" then holdOpen else (reaction == "underchange_demand")

	ui.card.BackgroundColor3 = style.bg
	ui.tail.BackgroundColor3 = style.border
	local stroke = ui.card:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = style.border
	end
	ui.tagLabel.BackgroundColor3 = style.tagBg
	ui.tagLabel.Text = style.tag
	ui.msgLabel.TextColor3 = style.text
	ui.msgLabel.Text = text

	local inFpCashier = Players.LocalPlayer:GetAttribute("KasirTahap") ~= nil
		and vis.plotIndex == ClientState.getMyPlotIndex()
	-- Sembunyikan balon reaksi 3D NPC saat pemain berada di kamera kasir agar tidak menimpa tombol TARIF ADMIN / monitor.
	ui.billboard.StudsOffsetWorldSpace = Vector3.new(0, 2.22, 0)
	ui.billboard.AlwaysOnTop = false
	ui.startedAt = now
	ui.expireAt = now + dur
	ui.holdOpen = keepOpen
	ui.reaction = reaction
	ui.scaleObj.Scale = if GuiService.ReducedMotionEnabled then 1 else 0.88
	ui.billboard.Enabled = not inFpCashier
	greetings[vis.rig] = now + 0.9
end

local function stepCustomerReaction(vis: ActiveVisual, now: number)
	local r = vis.reactionUi
	if not r or (not r.holdOpen and r.expireAt <= 0) then
		return
	end
	if r.holdOpen then
		local st = vis.data.state
		if st == "READY_TO_PRINT" or st == "PRINTING_RECEIPT" or st == "READY_HANDOVER" or st == "COMPLETED" or st == "LEAVING_HAPPY" then
			hideCustomerReactionOnVis(vis)
			return
		end
	elseif now >= r.expireAt then
		hideCustomerReactionOnVis(vis)
		return
	end

	local inFpCashier = Players.LocalPlayer:GetAttribute("KasirTahap") ~= nil
		and vis.plotIndex == ClientState.getMyPlotIndex()
	r.billboard.Enabled = not inFpCashier
	if inFpCashier then
		return
	end
	r.billboard.StudsOffsetWorldSpace = Vector3.new(0, 2.22, 0)
	r.billboard.AlwaysOnTop = false

	if r.scaleObj.Scale < 0.999 then
		local t = math.clamp((now - r.startedAt) / 0.14, 0, 1)
		r.scaleObj.Scale = 0.88 + 0.12 * t
	end
end

-- Satu potongan struk. Ukuran dan prioritas diatur bersama lewat layoutLabels.
local function attachOverheadBillboard(rig: Model): (BillboardGui, Frame, TextLabel, TextLabel, Frame)
	local head = rig:FindFirstChild("Head") or rig.PrimaryPart
	local existingBb = rig:FindFirstChild("CustomerOverhead")
	if existingBb and existingBb:IsA("BillboardGui") then
		local existingCard = existingBb:FindFirstChild("PillCard")
		local existingBadge = existingCard and (existingCard:FindFirstChild("ServiceBadge") or existingCard:FindFirstChild("NeedBadge"))
		local existingName = existingCard and (existingCard:FindFirstChild("NameLabel") or existingCard:FindFirstChild("CustomerName"))
		local existingBarBg = existingCard and (existingCard:FindFirstChild("PatienceBg") or existingCard:FindFirstChild("PatienceBar"))
		local existingFill = existingBarBg and existingBarBg:FindFirstChild("Fill")
		if
			existingCard and existingCard:IsA("Frame")
			and existingBadge and existingBadge:IsA("TextLabel")
			and existingName and existingName:IsA("TextLabel")
			and existingFill and existingFill:IsA("Frame")
		then
			existingBb.Adornee = head :: BasePart?
			existingBb.Enabled = false
			return existingBb, existingCard, existingBadge, existingName, existingFill
		end
		existingBb:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "CustomerOverhead"
	bb.Size = UDim2.fromOffset(152, 32)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 1.45, 0)
	bb.Enabled = false
	bb.AlwaysOnTop = false
	bb.MaxDistance = 28
	bb.LightInfluence = 0
	bb.Adornee = head :: BasePart?
	bb.Parent = rig

	local card = Instance.new("Frame")
	card.Name = "PillCard"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(252, 249, 242)
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.15, 0)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(210, 202, 188)
	stroke.Thickness = 1.2
	stroke.Parent = card

	local badge = Instance.new("TextLabel")
	badge.Name = "ServiceBadge"
	badge.Size = UDim2.new(0.36, 0, 0.76, 0)
	badge.Position = UDim2.new(0.02, 0, 0.055, 0)
	badge.BackgroundColor3 = Color3.fromRGB(19, 138, 99)
	badge.TextColor3 = Color3.fromRGB(255, 255, 255)
	badge.Font = Theme.Fonts.Heading
	badge.AutoLocalize = false
	badge.TextScaled = true
	badge.Text = "TOKEN"
	badge.Parent = card
	local bCorner = Instance.new("UICorner")
	bCorner.CornerRadius = UDim.new(0.12, 0)
	bCorner.Parent = badge
	local bPad = Instance.new("UIPadding")
	bPad.PaddingLeft = UDim.new(0, 3)
	bPad.PaddingRight = UDim.new(0, 3)
	bPad.Parent = badge

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLabel"
	nameLbl.Size = UDim2.new(0.55, 0, 0.72, 0)
	nameLbl.Position = UDim2.new(0.42, 0, 0.06, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.TextColor3 = Theme.Colors.TextMain
	nameLbl.Font = Theme.Fonts.SemiBold
	nameLbl.TextScaled = true
	nameLbl.AutoLocalize = false
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Text = "Warga"
	nameLbl.Parent = card

	local barBg = Instance.new("Frame")
	barBg.Name = "PatienceBg"
	barBg.Size = UDim2.new(0.92, 0, 0.11, 0)
	barBg.Position = UDim2.new(0.04, 0, 0.84, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(224, 218, 206)
	barBg.BorderSizePixel = 0
	barBg.Parent = card

	local barFill = Instance.new("Frame")
	barFill.Name = "Fill"
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(34, 178, 114)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBg

	return bb, card, badge, nameLbl, barFill
end

local function updateBillboardContent(vis: ActiveVisual)
	local data = vis.data
	local canonicalSvcId = CustomersConfig.resolveServiceId(data.order.serviceId)
	local svc = TransactionsConfig.Services[canonicalSvcId] or TransactionsConfig.Services[data.order.serviceId]
	local shortTag = if svc then svc.shortLabel else "PPOB"
	if data.order.billCount > 1 then
		shortTag = shortTag .. "×" .. tostring(data.order.billCount)
	end

	local isVIP = data.order.isVIP == true or data.archetypeId == "vip_juragan"
	applyVIPDecorations(vis.rig, vis.pillCard, isVIP)
	vis.badgeLabel.TextColor3 = Theme.Colors.TextInverse

	if data.state == "LEAVING_HAPPY" then
		vis.badgeLabel.BackgroundColor3 = Color3.fromRGB(19, 138, 99)
		vis.badgeLabel.Text = "LUNAS"
		vis.nameLabel.Text = "Makasih!"
	elseif data.state == "FRAUD_REJECTED" then
		vis.badgeLabel.BackgroundColor3 = Color3.fromRGB(214, 69, 69)
		vis.badgeLabel.Text = "DITOLAK"
		vis.nameLabel.Text = "Ketahuan!"
	elseif data.state == "LEAVING_ANGRY" then
		vis.badgeLabel.BackgroundColor3 = Color3.fromRGB(214, 69, 69)
		vis.badgeLabel.Text = "KESAL"
		vis.nameLabel.Text = "Kelamaan!"
	elseif data.state == "POSTPONED" or data.isPostponed == true or data.postponed == true or data.postponedUntil ~= nil then
		vis.badgeLabel.BackgroundColor3 = Theme.Colors.Warn
		vis.badgeLabel.Text = "TUNDA"
		vis.nameLabel.Text = data.displayName
	elseif isVIP then
		vis.badgeLabel.BackgroundColor3 = Theme.Colors.Gold
		vis.badgeLabel.TextColor3 = Theme.Colors.GoldText
		vis.badgeLabel.Text = "VIP"
		vis.nameLabel.Text = data.displayName
	else
		vis.badgeLabel.BackgroundColor3 = Theme.Colors.PrimaryDark
		vis.badgeLabel.Text = shortTag
		vis.nameLabel.Text = data.displayName
	end
	vis.lastState = data.state
end

local function upsertVisual(data: ClientState.ClientCustomer)
	local vis = activeVisuals[data.id]
	local plot = getPlot(data.plotIndex)
	if not plot or not worldContainer then return end
	local leaving = data.state == "LEAVING_HAPPY" or data.state == "LEAVING_ANGRY"
	if leaving then
		if vis then
			vis.data = data
			beginDeparture(vis, plot)
			updateBillboardContent(vis)
		end
		return
	end

	if vis and vis.removed then
		-- A new owner of the same plot can receive a reused sequence ID.
		if vis.edgeParts then fadeAtGate(vis, 0) end
		releaseRig(vis.archetypeId, vis.rig)
		activeVisuals[data.id] = nil
		activeVisualCount -= 1
		vis = nil
	end
	if not vis then
		local dataAny: any = data
		local isBuSari = data.archetypeId == "ibu_token" and data.displayName == "Bu Sari"
		local poolKey = if isBuSari then "BuSari" else data.archetypeId
		local invModel, sourcePivot = invitedRig(data.invitedFrom)
		local rig = invModel or acquireRig(data.archetypeId, poolKey)
		if not rig then return end
		local hip = tonumber(rig:GetAttribute("MeasuredHipOffset")) or measureHipOffset(rig)
		local targetCf = resolveTargetCFrame(data, hip)
		if not targetCf then
			releaseRig(poolKey, rig)
			return
		end

		local customPoints: { Vector3 }? = nil
		if typeof(dataAny.approachPoints) == "table" and #dataAny.approachPoints >= 2 then
			local validPts: { Vector3 } = {}
			for _, pt in ipairs(dataAny.approachPoints) do
				if typeof(pt) == "Vector3" then
					table.insert(validPts, pt)
				end
			end
			if #validPts >= 2 then
				customPoints = validPts
			end
		end

		local waypoints = if customPoints
			then framesFromWorldPoints(customPoints, targetCf, hip, sourcePivot)
			else approachFrames(plot, targetCf, data.id, false, hip)
		local spawnCf = waypoints[1]
		local openingPos = Players.LocalPlayer:GetAttribute("OpeningVisitor")
		local handoff = isBuSari and data.plotIndex == ClientState.getMyPlotIndex()
			and data.id:match("_c1$") ~= nil and typeof(openingPos) == "Vector3"
			and (openingPos - spawnCf.Position).Magnitude < 2
		local skipEntryFade = handoff or (customPoints ~= nil) or (invModel ~= nil)

		rig.Name = "NPC_" .. data.id
		local specialId = if typeof(dataAny.specialId) == "string" and dataAny.specialId ~= "" then dataAny.specialId else nil
		local appearanceSeed = if typeof(dataAny.appearanceSeed) == "number" then dataAny.appearanceSeed else nil
		local faceOnly = (specialId == nil)
			and (isBuSari or data.archetypeId == "vip_juragan" or data.archetypeId == "penipu_kasbon")
		Wardrobe.dress(rig, data.displayName, {
			seed = appearanceSeed,
			archetypeId = data.archetypeId,
			specialId = specialId,
			faceOnly = faceOnly,
		})
		rig:PivotTo(spawnCf)
		rig.Parent = worldContainer
		local bundle = prepareRigAnimator(rig, false)
		local bb, card, badge, nameLbl, fill = attachOverheadBillboard(rig)
		local now = os.clock()
		local ground = plot:FindFirstChild("PlotGround")
		visualSpawnSeq += 1
		vis = {
			id = data.id, plotIndex = data.plotIndex, archetypeId = poolKey,
			rig = rig, anim = bundle, currentCFrame = spawnCf, targetCFrame = targetCf,
			waypoints = waypoints, waypointIdx = math.min(2, #waypoints), isMoving = #waypoints >= 2,
			playingWalk = false, playingSit = false, data = data,
			billboard = bb, pillCard = card, badgeLabel = badge, nameLabel = nameLbl,
			patienceFill = fill, reactionUi = nil, lastState = "", lastStepAt = now,
			nextThrottledStepAt = now + ((visualSpawnSeq % 5) * 0.02),
			lastPatienceUiAt = 0, departing = false, removed = false,
			velocity = 0, travelled = 0, edgeParts = nil,
			skipEntryFade = skipEntryFade,
			road = if ground and ground:IsA("BasePart") then ground.CFrame else plot:GetPivot(),
		}
		activeVisuals[data.id] = vis
		activeVisualCount += 1
		setRigMotionState(vis, vis.isMoving)
		local age = if data.spawnedAt then workspace:GetServerTimeNow() - data.spawnedAt
			else (data.serverTime or 0) - (data.createdAt or 0)
		if data.nodeType == "counter" and data.state ~= "APPROACHING_COUNTER" then
			age = math.huge
		end
		if age > 0.2 then
			advance(vis, (age - 0.1) * CustomersConfig.WalkSpeedStudsPerSec, 1)
			rig:PivotTo(vis.currentCFrame)
			vis.velocity = CustomersConfig.WalkSpeedStudsPerSec
		end
		-- Warga yang diajak langsung dari lokasi percakapan dan Bu Sari di titik pembuka
		-- tidak boleh berkedip/menghilang di awal perjalanan.
		if vis.travelled < 4 and not skipEntryFade then
			fadeAtGate(vis, 1 - vis.travelled / 4)
		end
	else
		local changed = vis.data.nodeType ~= data.nodeType or vis.data.nodeIndex ~= data.nodeIndex
			or vis.data.seatNodeName ~= data.seatNodeName
		vis.data = data
		if changed then
			local target = resolveTargetCFrame(data, vis.anim.hipOffset)
			if target then
				local path = buildPathWaypoints(plot, vis.currentCFrame.Position, target, data, vis.anim.hipOffset)
				if vis.isMoving and isOutsidePlotCourtyard(vis.road, vis.currentCFrame.Position) then
					-- Jangan memotong pagar/bangunan bila slot antrean berubah selagi warga masih berjalan di jalan kampung.
					local prefix = {}
					for i = vis.waypointIdx, #vis.waypoints do
						local frame = vis.waypoints[i]
						table.insert(prefix, frame)
						if not isOutsidePlotCourtyard(vis.road, frame.Position) then
							break
						end
					end
					for _, frame in path do table.insert(prefix, frame) end
					path = prefix
				end
				vis.waypoints = path
				vis.waypointIdx = 1
				vis.targetCFrame = target
				vis.isMoving = true
				vis.lastStepAt = os.clock()
				vis.nextThrottledStepAt = 0
				setRigMotionState(vis, true)
			end
		end
	end
	updateBillboardContent(vis)
end

local function removeVisual(id: string)
	local vis = activeVisuals[id]
	if not vis then
		return
	end
	activeVisuals[id] = nil
	activeVisualCount = math.max(0, activeVisualCount - 1)
	if vis.edgeParts then fadeAtGate(vis, 0) end
	releaseRig(vis.archetypeId, vis.rig)
end

local function updatePatienceVisual(vis: ActiveVisual, now: number)
	local data = vis.data
	if data.state == "LEAVING_HAPPY" or data.state == "LEAVING_ANGRY" then
		vis.patienceFill.Size = UDim2.fromScale(if data.state == "LEAVING_HAPPY" then 1 else 0, 1)
		return
	end

	local drainFactor = 0
	if data.state == "POSTPONED" or data.isPostponed == true or data.postponed == true or data.postponedUntil ~= nil or data.state == "FRAUD_REJECTED" then
		drainFactor = 0
	elseif data.state == "QUEUING_STANDING" or data.state == "WAITING_INPUT" then
		drainFactor = 1.0
	elseif data.state == "QUEUING_SEATED" then
		drainFactor = 0.65
	elseif data.state == "CASH_HANDLING" or data.state == "AWAITING_PAYMENT" then
		drainFactor = 0.35
	end

	local elapsed = math.max(0, now - data.receivedAt)
	local tiredMult = if vis.plotIndex == ClientState.getMyPlotIndex()
			and (tonumber(Players.LocalPlayer:GetAttribute("TiredLevel")) or 0) > 0
		then 1.20
		else 1.0
	local estPatience = math.max(0, data.patience - (data.drainRatePerSec * drainFactor * tiredMult * elapsed))
	local ratio = if data.patienceMax > 0 then math.clamp(estPatience / data.patienceMax, 0, 1) else 1

	vis.patienceFill.Size = UDim2.fromScale(ratio, 1)
	if ratio > 0.55 then
		vis.patienceFill.BackgroundColor3 = Color3.fromRGB(34, 178, 114)
	elseif ratio > 0.28 then
		vis.patienceFill.BackgroundColor3 = Color3.fromRGB(229, 160, 0)
	else
		vis.patienceFill.BackgroundColor3 = Color3.fromRGB(214, 69, 69)
	end
end

-- =============================================================================
-- SISTEM WARGA AMBIENT HIDUP 760x760 (PATROL, LOOP, JOGGING, TENNIS/BADMINTON RALLY, CHAT)
-- =============================================================================

local function extractWaypoints(npc: Model, startPos: Vector3): { Vector3 }
	local pts: { Vector3 } = {}
	local countAttr = npc:GetAttribute("WaypointCount")
	if typeof(countAttr) == "number" and countAttr >= 2 then
		for i = 1, math.floor(countAttr) do
			local wp = npc:GetAttribute("Waypoint_" .. tostring(i))
			if typeof(wp) == "Vector3" then
				table.insert(pts, wp)
			end
		end
	end

	if #pts >= 2 then
		return pts
	end

	-- Fallback atribut PatrolTo / PatrolMid
	table.clear(pts)
	local wpB = npc:GetAttribute("PatrolTo")
	local wpMid = npc:GetAttribute("PatrolMid")
	if typeof(wpB) == "Vector3" then
		table.insert(pts, Vector3.new(startPos.X, startPos.Y, startPos.Z))
		if typeof(wpMid) == "Vector3" then
			table.insert(pts, Vector3.new(wpMid.X, startPos.Y, wpMid.Z))
		end
		table.insert(pts, Vector3.new(wpB.X, startPos.Y, wpB.Z))
	end
	return pts
end

local function createMicroChatBubble(rig: Model): (BillboardGui, TextLabel)
	local existing = rig:FindFirstChild("AmbientChatBubble")
	if existing and existing:IsA("BillboardGui") then
		existing:Destroy()
	end

	local head = rig:FindFirstChild("Head") or rig.PrimaryPart
	local bb = Instance.new("BillboardGui")
	bb.Name = "AmbientChatBubble"
	bb.Size = UDim2.fromOffset(156, 30)
	bb.StudsOffset = Vector3.new(0, 1.44, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 18
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Adornee = head :: BasePart?
	bb.Parent = rig

	local card = Instance.new("Frame")
	card.Name = "BubbleCard"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(252, 249, 242)
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.36, 0)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(204, 194, 176)
	stroke.Thickness = 1.0
	stroke.Parent = card

	local lbl = Instance.new("TextLabel")
	lbl.Name = "LineText"
	lbl.Size = UDim2.fromScale(0.90, 0.78)
	lbl.Position = UDim2.fromScale(0.05, 0.11)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.fromRGB(32, 38, 44)
	lbl.Font = Theme.Fonts.SemiBold
	lbl.TextScaled = true
	lbl.AutoLocalize = false
	lbl.Text = ""
	lbl.Parent = card

	table.insert(ambientCreatedBillboards, bb)
	return bb, lbl
end

local function parsePipeLines(raw: string): { string }
	local out: { string } = {}
	for _, piece in ipairs(string.split(raw, "|")) do
		local trimmed = string.match(piece, "^%s*(.-)%s*$")
		if trimmed and #trimmed > 0 then
			table.insert(out, trimmed)
		end
	end
	if #out == 0 then
		table.insert(out, "Pagi yang cerah di kampung kita!")
	end
	return out
end

local function ensureRallyCourt(sport: string, groupId: string): AmbientRallyCourt
	local existing = ambientRallyCourts[groupId]
	if existing then
		return existing
	end

	local isTennis = sport == "tennis"
	local court: AmbientRallyCourt = {
		sport = sport,
		groupId = groupId,
		centerX = if isTennis then -228.0 else 208.0,
		netZ = if isTennis then 82.0 else 110.0,
		southZ = if isTennis then 60.0 else 97.0,
		northZ = if isTennis then 104.0 else 123.0,
		courtY = 0.34,
		shotDuration = if isTennis then 1.24 else 1.42,
		lateralRange = if isTennis then 4.5 else 3.6,
		southPlayer = nil,
		northPlayer = nil,
		serverBall = nil,
		fallbackBall = nil,
		ballName = if isTennis then "TennisBall" else "Shuttlecock",
		timeOffset = if isTennis then 0.0 else 0.65,
		nextDistantStepAt = 0,
	}
	ambientRallyCourts[groupId] = court
	return court
end

local function ensureFallbackBall(court: AmbientRallyCourt): BasePart?
	if court.fallbackBall and court.fallbackBall.Parent then
		return court.fallbackBall
	end
	if not worldContainer then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = "ClientFallback_" .. court.ballName
	if court.sport == "tennis" then
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(0.55, 0.55, 0.55)
		p.Color = Color3.fromRGB(220, 248, 54)
	else
		p.Size = Vector3.new(0.42, 0.42, 0.62)
		p.Color = Color3.fromRGB(250, 250, 252)
	end
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = worldContainer
	court.fallbackBall = p
	return p
end

local function bindAmbientPropPart(part: BasePart)
	if part.Name == "TennisBall" then
		local court = ensureRallyCourt("tennis", "LapanganTenisRW")
		court.serverBall = part
		local cy = part:GetAttribute("CourtGroundY")
		if typeof(cy) == "number" then
			court.courtY = cy
		end
	elseif part.Name == "Shuttlecock" then
		local court = ensureRallyCourt("badminton", "LapanganBulutangkisWarga")
		court.serverBall = part
		local cy = part:GetAttribute("CourtGroundY")
		if typeof(cy) == "number" then
			court.courtY = cy
		end
	end
end

local function unwatchGreeting(rig: Model)
	local existing = greetingConnsByRig[rig]
	if existing then
		existing:Disconnect()
		greetingConnsByRig[rig] = nil
	end
	greetings[rig] = nil
end

local function watchGreeting(rig: Model)
	unwatchGreeting(rig)
	local function changed()
		if rig:GetAttribute("SedangDisapa") == true then
			greetings[rig] = os.clock()
		else
			greetings[rig] = nil
		end
	end
	changed()
	greetingConnsByRig[rig] = rig:GetAttributeChangedSignal("SedangDisapa"):Connect(changed)
end

-- A quick nod, then an occasional smaller acknowledgement while the
-- conversation remains open. Applied after locomotion, also works sitting.
local function stepGreetings(now: number)
	local char = Players.LocalPlayer.Character
	local here = char and char:FindFirstChild("HumanoidRootPart")
	if not here or not here:IsA("BasePart") then return end
	for rig, t0 in greetings do
		if not rig.Parent then greetings[rig] = nil continue end
		local anim = rigAnims[rig]
		local neighbor = neighbors[rig]
		local driver = if neighbor then neighbor.driver else (anim and anim.stride)
		if not driver then continue end
		local elapsed = now-t0
		local t = math.min(1, (elapsed%1.75)/0.6)
		local nod = math.sin(math.pi*t)^2 * (if elapsed < 1 then -0.28 else -0.14)
		local goal = driver.root.CFrame:PointToObjectSpace(here.Position)
		local angle = math.clamp(math.atan2(-goal.X, -goal.Z), -1, 1)
		local w = 1-math.exp(-elapsed*8)
		driver.joints.Neck.Transform = CFrame.Angles(nod+0.04*w, angle*0.73*w, -0.035*w)
		driver.joints.Waist.Transform = CFrame.Angles(nod*0.35, angle*0.27*w, 0)
	end
end

local function registerAmbientCitizen(npc: Model, seedIdx: number)
	if registeredAmbientRigs[npc] then
		return
	end
	registeredAmbientRigs[npc] = true
	Wardrobe.dress(npc, npc.Name)
	watchGreeting(npc)

	local mode = tostring(npc:GetAttribute("AmbientMode") or "idle")
	local needsExtended = (mode == "jog" or mode == "tennis_rally" or mode == "badminton_rally")
	local bundle = prepareRigAnimator(npc, needsExtended)
	local speedVariation = 0.88 + ((seedIdx * 7) % 5) * 0.05
	local now = os.clock()

	if mode == "sit" then
		if bundle.sitTrack then
			bundle.sitTrack:Play(0.2, 1, speedVariation * 0.82)
		elseif bundle.idleTrack then
			bundle.idleTrack:Play(0.2, 1, speedVariation)
		end
	elseif mode == "patrol" or mode == "loop" or mode == "jog" then
		local pivotCf = npc:GetPivot()
		local startPos = pivotCf.Position
		local pts = extractWaypoints(npc, startPos)
		if #pts >= 2 then
			local defaultSpd = if mode == "jog" then (11.4 + (seedIdx % 4) * 0.4) else (6.2 + (seedIdx % 4) * 0.45)
			local moveSpd = tonumber(npc:GetAttribute("WalkSpeed")) or defaultSpd
			local bX = npc:GetAttribute("BridgeX")
			local bSpan = npc:GetAttribute("BridgeHalfSpan")
			local bLift = npc:GetAttribute("BridgeLift")

			if bundle.stride then
				bundle.stride.last = pts[1]
			elseif mode == "jog" then
				local runRate = math.clamp(moveSpd / 12.0, 0.88, 1.15)
				if bundle.runTrack then
					bundle.runTrack:Play(0.2, 1, runRate)
				elseif bundle.walkTrack then
					bundle.walkTrack:Play(0.2, 1, 1.45)
				end
			else
				local walkRate = math.clamp(moveSpd / 6.6, 0.85, 1.22)
				if bundle.walkTrack then
					bundle.walkTrack:Play(0.2, 1, walkRate)
				end
			end

			local initDelta = Vector3.new(pts[2].X - pts[1].X, 0, pts[2].Z - pts[1].Z)
			local initLook = if initDelta.Magnitude > 0.01 then initDelta.Unit else Vector3.new(0, 0, 1)

			table.insert(ambientWalkers, {
				rig = npc,
				anim = bundle,
				mode = mode,
				waypoints = pts,
				prevIdx = 1,
				currentIdx = 2,
				forward = true,
				pos = pts[1],
				currentLook = initLook,
				speed = moveSpd,
				velocity = 0,
				pauseUntil = 0,
				playingMove = true,
				animPaused = false,
				bridgeX = if typeof(bX) == "number" then bX else nil,
				bridgeHalfSpan = if typeof(bSpan) == "number" then bSpan else nil,
				bridgeLift = if typeof(bLift) == "number" then bLift else nil,
				nextDistantStepAt = now + (seedIdx % 8) * 0.03,
				lastStepAt = now,
			})
		elseif bundle.idleTrack then
			bundle.idleTrack:Play(0.25, 1, speedVariation)
		end
	elseif mode == "tennis_rally" or mode == "badminton_rally" then
		local sport = if mode == "tennis_rally" then "tennis" else "badminton"
		local defaultGroup = if sport == "tennis" then "LapanganTenisRW" else "LapanganBulutangkisWarga"
		local groupId = tostring(npc:GetAttribute("RallyGroup") or defaultGroup)
		local court = ensureRallyCourt(sport, groupId)

		local pos = npc:GetPivot().Position
		local rawSide = tostring(npc:GetAttribute("RallySide") or "")
		local isSouth = if rawSide == "south"
			then true
			elseif rawSide == "north" then false
			else (pos.Z < court.netZ)

		local floorAttr = npc:GetAttribute("FloorY")
		if typeof(floorAttr) == "number" then
			court.courtY = floorAttr
		else
			court.courtY = math.max(0.16, pos.Y - bundle.hipOffset)
		end

		if bundle.idleTrack then
			bundle.idleTrack:Play(0.2, 1, 1.05)
		end

		local rPlayer: RallyPlayer = {
			rig = npc,
			anim = bundle,
			side = if isSouth then "south" else "north",
			baseX = pos.X,
			baseY = pos.Y,
			baseZ = pos.Z,
			currentX = pos.X,
			playingWalk = false,
			lastSwungShot = -1,
		}
		court.centerX = pos.X
		if isSouth then
			court.southZ = pos.Z
			court.southPlayer = rPlayer
		else
			court.northZ = pos.Z
			court.northPlayer = rPlayer
		end
	elseif mode == "chat" then
		if bundle.idleTrack then
			bundle.idleTrack:Play(0.25, 1, speedVariation)
		end

		local pairId = tostring(npc:GetAttribute("ChatPairId") or ("solo_" .. npc.Name))
		local speakerIdx = tonumber(npc:GetAttribute("ChatSpeakerIndex")) or 1
		local rawLines = tostring(npc:GetAttribute("ChatLines") or "Pagi semua, sehat selalu ya!")
		local lines = parsePipeLines(rawLines)
		local bb, lbl = createMicroChatBubble(npc)
		local baseCf = npc:GetPivot()

		local group = ambientChatGroups[pairId]
		if not group then
			local stagger = (#ambientChatGroupList * 1.15) % CHAT_TURN_INTERVAL
			group = {
				pairId = pairId,
				centerPos = baseCf.Position,
				speakers = {},
				activeSlot = 1,
				nextSwitchAt = now + CHAT_TURN_INTERVAL - stagger,
				animPaused = false,
			}
			ambientChatGroups[pairId] = group
			table.insert(ambientChatGroupList, group)
		end

		local speaker: AmbientChatSpeaker = {
			rig = npc,
			anim = bundle,
			baseCFrame = baseCf,
			speakerIndex = speakerIdx,
			lines = lines,
			lineCursor = 1,
			billboard = bb,
			textLabel = lbl,
		}
		table.insert(group.speakers, speaker)
		table.sort(group.speakers, function(a, b)
			return a.speakerIndex < b.speakerIndex
		end)

		-- Tampilkan baris pertama pembicara aktif agar langsung hidup sejak detik ke-0
		for slotIdx, sp in ipairs(group.speakers) do
			if slotIdx == group.activeSlot then
				sp.textLabel.Text = sp.lines[sp.lineCursor]
				sp.billboard.Enabled = true
			else
				sp.billboard.Enabled = false
			end
		end
	else
		if bundle.idleTrack then
			bundle.idleTrack:Play(0.25, 1, speedVariation)
		end
	end
end

local function clearAmbientState()
	for rig, conn in pairs(greetingConnsByRig) do
		conn:Disconnect()
		greetingConnsByRig[rig] = nil
	end
	table.clear(greetings)
	for _, neighbor in neighbors do Stride.reset(neighbor.driver) end
	table.clear(neighbors)
	for _, conn in ipairs(ambientConns) do
		conn:Disconnect()
	end
	table.clear(ambientConns)

	for _, bb in ipairs(ambientCreatedBillboards) do
		if bb.Parent then
			bb:Destroy()
		end
	end
	table.clear(ambientCreatedBillboards)

	for _, court in pairs(ambientRallyCourts) do
		if court.fallbackBall then
			court.fallbackBall:Destroy()
			court.fallbackBall = nil
		end
	end

	for rig in pairs(registeredAmbientRigs) do
		local anim = rigAnims[rig]
		if anim then
			Stride.reset(anim.stride)
			if anim.idleTrack and anim.idleTrack.IsPlaying then
				anim.idleTrack:Stop(0)
			end
			if anim.walkTrack and anim.walkTrack.IsPlaying then
				anim.walkTrack:Stop(0)
			end
			if anim.runTrack and anim.runTrack.IsPlaying then
				anim.runTrack:Stop(0)
			end
			if anim.sitTrack and anim.sitTrack.IsPlaying then
				anim.sitTrack:Stop(0)
			end
			if anim.swingTrack and anim.swingTrack.IsPlaying then
				anim.swingTrack:Stop(0)
			end
			rigAnims[rig] = nil
		end
	end

	table.clear(registeredAmbientRigs)
	table.clear(ambientWalkers)
	table.clear(ambientRallyCourts)
	table.clear(ambientChatGroups)
	table.clear(ambientChatGroupList)
	nextChatSwayAt = 0
end

local function attachWargaAmbientFolder(wargaFolder: Instance)
	local seedCounter = #ambientWalkers + 1
	for _, child in ipairs(wargaFolder:GetChildren()) do
		if child:IsA("Model") then
			seedCounter += 1
			registerAmbientCitizen(child, seedCounter)
		elseif child:IsA("BasePart") then
			bindAmbientPropPart(child)
		end
	end

	local addedConn = wargaFolder.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Model") then
			seedCounter += 1
			registerAmbientCitizen(child, seedCounter)
		elseif child:IsA("BasePart") then
			bindAmbientPropPart(child)
		end
	end)
	table.insert(ambientConns, addedConn)

	local removedConn = wargaFolder.ChildRemoved:Connect(function(child: Instance)
		if child:IsA("Model") then
			unwatchGreeting(child)
			registeredAmbientRigs[child] = nil
			local anim = rigAnims[child]
			if anim then
				Stride.reset(anim.stride)
				rigAnims[child] = nil
			end
		end
	end)
	table.insert(ambientConns, removedConn)
end

local function startAmbientKampungCitizens()
	clearAmbientState()
	local function bindNeighbor(npc: Instance)
		if not npc:IsA("Model") or neighbors[npc] or not npc:IsDescendantOf(Workspace) then return end
		Wardrobe.dress(npc, npc.Name)
		local driver = Stride.bind(npc, measureHipOffset(npc))
		if not driver then return end
		-- Keep the authored floor, especially at raised kiosks. Only the two
		-- opening residents stand outside on a road that needs floor sampling.
		neighbors[npc] = { driver = driver, at = driver.root.CFrame, outside = npc:HasTag("WargaPembuka") }
		watchGreeting(npc)
	end
	for _, npc in CollectionService:GetTagged("WargaPembuka") do bindNeighbor(npc) end
	table.insert(ambientConns, CollectionService:GetInstanceAddedSignal("WargaPembuka"):Connect(bindNeighbor))
	table.insert(ambientConns, CollectionService:GetInstanceRemovedSignal("WargaPembuka"):Connect(function(npc)
		if npc:IsA("Model") then
			unwatchGreeting(npc)
			if neighbors[npc] then
				Stride.reset(neighbors[npc].driver)
				neighbors[npc] = nil
			end
		end
	end))
	local map = Workspace:FindFirstChild("Map")
	if map then
		for _, name in { "QuestNPCs", "ExchangePoints" } do
			local roles = map:FindFirstChild(name)
			if not roles then continue end
			for _, child in roles:GetChildren() do
				if name == "QuestNPCs" then
					bindNeighbor(child)
				else
					for _, attendant in child:GetChildren() do
						if attendant.Name:match("^Attendant_") then bindNeighbor(attendant) end
					end
				end
			end
		end
	end
	local env = map and map:FindFirstChild("Environment")
	if not env then
		return
	end

	local seed = 0
	for _, legacyName in ipairs({ "NPC_BuTiniWarung", "NPC_PakRTRonda" }) do
		local npc = env:FindFirstChild(legacyName)
		if npc and npc:IsA("Model") then
			seed += 1
			registerAmbientCitizen(npc, seed)
		end
	end

	local wargaFolder = env:FindFirstChild("WargaAmbient")
	if wargaFolder then
		attachWargaAmbientFolder(wargaFolder)
	end

	local function dressInteriorResidents(interiorRoot: Instance)
		local interiorSeed = 700
		local function checkInteriorObj(inst: Instance)
			if inst:IsA("Model") and inst:FindFirstChildOfClass("Humanoid") and inst:FindFirstChild("Head") then
				interiorSeed += 1
				Wardrobe.dress(inst, inst.Name, {
					seed = interiorSeed * 193 + #inst.Name * 17,
					faceOnly = true,
				})
			end
		end
		for _, desc in ipairs(interiorRoot:GetDescendants()) do
			checkInteriorObj(desc)
		end
		table.insert(ambientConns, interiorRoot.DescendantAdded:Connect(checkInteriorObj))
	end

	local hidupkan = env:FindFirstChild("HidupkanBangunan")
	if hidupkan then
		dressInteriorResidents(hidupkan)
	end

	local envConn = env.ChildAdded:Connect(function(child: Instance)
		if child.Name == "WargaAmbient" then
			attachWargaAmbientFolder(child)
		elseif child.Name == "HidupkanBangunan" then
			dressInteriorResidents(child)
		end
	end)
	table.insert(ambientConns, envConn)
end

local function setAmbientWalkerAnimPaused(w: AmbientWalker, paused: boolean, now: number)
	if w.anim.stride or w.animPaused == paused then
		return
	end
	w.animPaused = paused
	if paused then
		if w.anim.idleTrack and w.anim.idleTrack.IsPlaying then
			w.anim.idleTrack:Stop(0)
		end
		if w.anim.walkTrack and w.anim.walkTrack.IsPlaying then
			w.anim.walkTrack:Stop(0)
		end
		if w.anim.runTrack and w.anim.runTrack.IsPlaying then
			w.anim.runTrack:Stop(0)
		end
	else
		if now < w.pauseUntil then
			w.playingMove = false
			if w.anim.idleTrack and not w.anim.idleTrack.IsPlaying then
				w.anim.idleTrack:Play(0.2)
			end
		else
			w.playingMove = true
			if w.mode == "jog" then
				local runRate = math.clamp(w.speed / 12.0, 0.88, 1.15)
				if w.anim.runTrack and not w.anim.runTrack.IsPlaying then
					w.anim.runTrack:Play(0.18, 1, runRate)
				elseif w.anim.walkTrack and not w.anim.walkTrack.IsPlaying then
					w.anim.walkTrack:Play(0.18, 1, 1.45)
				end
			else
				local walkRate = math.clamp(w.speed / 6.6, 0.85, 1.22)
				if w.anim.walkTrack and not w.anim.walkTrack.IsPlaying then
					w.anim.walkTrack:Play(0.18, 1, walkRate)
				end
			end
		end
	end
end

local function setWalkerMoveAnim(w: AmbientWalker, moving: boolean)
	if w.anim.stride or w.animPaused then
		return
	end
	if moving then
		if not w.playingMove then
			w.playingMove = true
			if w.anim.idleTrack and w.anim.idleTrack.IsPlaying then
				w.anim.idleTrack:Stop(0.18)
			end
			if w.mode == "jog" then
				local runRate = math.clamp(w.speed / 12.0, 0.88, 1.15)
				if w.anim.runTrack and not w.anim.runTrack.IsPlaying then
					w.anim.runTrack:Play(0.18, 1, runRate)
				elseif w.anim.walkTrack and not w.anim.walkTrack.IsPlaying then
					w.anim.walkTrack:Play(0.18, 1, 1.45)
				end
			else
				local walkRate = math.clamp(w.speed / 6.6, 0.85, 1.22)
				if w.anim.walkTrack and not w.anim.walkTrack.IsPlaying then
					w.anim.walkTrack:Play(0.18, 1, walkRate)
				end
			end
		end
	else
		if w.playingMove then
			w.playingMove = false
			if w.anim.walkTrack and w.anim.walkTrack.IsPlaying then
				w.anim.walkTrack:Stop(0.2)
			end
			if w.anim.runTrack and w.anim.runTrack.IsPlaying then
				w.anim.runTrack:Stop(0.2)
			end
			if w.anim.idleTrack and not w.anim.idleTrack.IsPlaying then
				w.anim.idleTrack:Play(0.2)
			end
		end
	end
end

local function stepAmbientWalker(w: AmbientWalker, now: number, stepDt: number, near: boolean, rain: boolean)
	local function pose()
		local cf = CFrame.lookAt(w.pos, w.pos + w.currentLook)
		if w.anim.stride then
			Stride.step(w.anim.stride, cf, stepDt, now, w.mode == "jog", rain, near)
		else
			w.rig:PivotTo(cf)
		end
	end
	if greetings[w.rig] then
		setWalkerMoveAnim(w, false)
		w.velocity = 0
		pose()
		return
	end
	if now < w.pauseUntil then
		setWalkerMoveAnim(w, false)
		w.velocity = 0
		local nextPoint = w.waypoints[w.currentIdx]
		local dir = Vector3.new(nextPoint.X - w.pos.X, 0, nextPoint.Z - w.pos.Z)
		if now > w.pauseUntil - 0.54 then
			w.currentLook = turn(CFrame.lookAt(w.pos,w.pos+w.currentLook), w.pos, dir, stepDt).LookVector
		end
		pose()
		return
	end
	setWalkerMoveAnim(w, true)

	local prevWp = w.waypoints[w.prevIdx] or w.waypoints[1]
	local target = w.waypoints[w.currentIdx]
	local flatDelta = Vector3.new(target.X - w.pos.X, 0, target.Z - w.pos.Z)
	local dist = flatDelta.Magnitude
	local ending = w.mode == "patrol" and (w.currentIdx == 1 or w.currentIdx == #w.waypoints)
	local speed = if ending then math.min(w.speed, math.sqrt(44*dist)) else w.speed
	w.velocity = math.min(speed, w.velocity + stepDt*32)
	local step = w.velocity * stepDt

	if dist <= step + 0.08 then
		w.pos = Vector3.new(target.X, target.Y, target.Z)
		w.prevIdx = w.currentIdx
		if w.mode == "loop" or w.mode == "jog" then
			w.currentIdx = (w.currentIdx % #w.waypoints) + 1
		else
			if w.forward then
				if w.currentIdx < #w.waypoints then
					w.currentIdx += 1
				else
					w.forward = false
					w.currentIdx = math.max(1, #w.waypoints - 1)
					w.pauseUntil = now + 1.1
				end
			else
				if w.currentIdx > 1 then
					w.currentIdx -= 1
				else
					w.forward = true
					w.currentIdx = math.min(#w.waypoints, 2)
					w.pauseUntil = now + 1.1
				end
			end
		end
	else
		local dir = flatDelta.Unit
		local nextXZ = w.pos + dir * step

		local segTotal = Vector3.new(target.X - prevWp.X, 0, target.Z - prevWp.Z).Magnitude
		local segDone = Vector3.new(nextXZ.X - prevWp.X, 0, nextXZ.Z - prevWp.Z).Magnitude
		local segAlpha = if segTotal > 0.05 then math.clamp(segDone / segTotal, 0, 1) else 1
		local baseY = prevWp.Y + (target.Y - prevWp.Y) * segAlpha

		-- Ikuti lengkungan jembatan kayu saat menyeberang 3 jembatan Sungai Kampung (X = 252)
		if w.bridgeX and w.bridgeHalfSpan and w.bridgeLift then
			local dxBridge = math.abs(nextXZ.X - w.bridgeX)
			if dxBridge < w.bridgeHalfSpan then
				local archT = 1 - (dxBridge / w.bridgeHalfSpan)
				baseY += w.bridgeLift * math.sin(archT * math.pi * 0.5)
			end
		end

		w.currentLook = turn(CFrame.lookAt(w.pos, w.pos + w.currentLook), w.pos, dir, stepDt).LookVector

		w.pos = Vector3.new(nextXZ.X, baseY, nextXZ.Z)
	end
	pose()
end

local function updateRallyPlayerPose(
	rp: RallyPlayer,
	desiredX: number,
	stepDt: number,
	shotIndex: number,
	triggerSwing: boolean,
	swingAngleRad: number,
	nearCamera: boolean
)
	if not rp.rig.Parent or greetings[rp.rig] then
		return
	end
	local maxMove = 13.5 * stepDt
	local dx = desiredX - rp.currentX
	local movingLaterally = math.abs(dx) > 0.14
	if math.abs(dx) <= maxMove then
		rp.currentX = desiredX
	else
		rp.currentX += math.sign(dx) * maxMove
	end

	if nearCamera then
		if movingLaterally then
			if not rp.playingWalk then
				rp.playingWalk = true
				if rp.anim.idleTrack and rp.anim.idleTrack.IsPlaying then
					rp.anim.idleTrack:Stop(0.15)
				end
				if rp.anim.walkTrack and not rp.anim.walkTrack.IsPlaying then
					rp.anim.walkTrack:Play(0.15, 1, 1.25)
				end
			end
		else
			if rp.playingWalk then
				rp.playingWalk = false
				if rp.anim.walkTrack and rp.anim.walkTrack.IsPlaying then
					rp.anim.walkTrack:Stop(0.16)
				end
				if rp.anim.idleTrack and not rp.anim.idleTrack.IsPlaying then
					rp.anim.idleTrack:Play(0.16, 1, 1.08)
				end
			end
		end

		if triggerSwing and rp.lastSwungShot ~= shotIndex then
			rp.lastSwungShot = shotIndex
			if rp.anim.swingTrack then
				rp.anim.swingTrack:Play(0.06, 1, 1.35)
			end
		end
	end

	local pos = Vector3.new(rp.currentX, rp.baseY, rp.baseZ)
	local baseForward = if rp.side == "south" then Vector3.new(0, 0, 1) else Vector3.new(0, 0, -1)
	local baseCf = CFrame.lookAt(pos, pos + baseForward)
	rp.rig:PivotTo(baseCf * CFrame.Angles(0, swingAngleRad, 0))
end

local function stepRallyCourt(court: AmbientRallyCourt, now: number, stepDt: number, nearCamera: boolean)
	local elapsed = now + court.timeOffset
	local shotFloat = elapsed / court.shotDuration
	local shotIdx = math.floor(shotFloat)
	local t = shotFloat - shotIdx -- 0..1 sepanjang pukulan saat ini

	local southHits = (shotIdx % 2) == 0
	local patternCount = #RALLY_SHOT_PATTERN
	local fromSlot = ((shotIdx - 1) % patternCount) + 1
	local toSlot = (shotIdx % patternCount) + 1

	local fromX = court.centerX + RALLY_SHOT_PATTERN[fromSlot] * court.lateralRange
	local toX = court.centerX + RALLY_SHOT_PATTERN[toSlot] * court.lateralRange

	local southHitZ = court.southZ + 1.15
	local northHitZ = court.northZ - 1.15
	local fromZ = if southHits then southHitZ else northHitZ
	local toZ = if southHits then northHitZ else southHitZ

	local ballX = fromX + (toX - fromX) * t
	local ballZ = fromZ + (toZ - fromZ) * t
	local ballY: number
	local nextT = math.min(1, t + 0.04)
	local nextX = fromX + (toX - fromX) * nextT
	local nextZ = fromZ + (toZ - fromZ) * nextT
	local nextY: number

	if court.sport == "tennis" then
		-- Lintasan tenis nyata: melambung melewati net (Z=82), memantul di lapangan lawan (t=0.76), lalu naik ke raket
		local hitY = court.courtY + 3.10
		local bounceY = court.courtY + 0.28
		local bounceT = 0.76

		local function evalTennisY(alpha: number): number
			if alpha <= bounceT then
				local u = alpha / bounceT
				local lin = hitY * (1 - u) + bounceY * u
				return lin + 4.0 * 2.75 * u * (1 - u)
			else
				local v = (alpha - bounceT) / (1 - bounceT)
				return bounceY + (hitY - bounceY) * math.sin(v * math.pi * 0.5)
			end
		end

		ballY = evalTennisY(t)
		nextY = evalTennisY(nextT)
	else
		-- Lintasan shuttlecock bulutangkis: parabolik tinggi melambung di atas net tanpa pantulan lantai
		local hitY = court.courtY + 4.15
		local arcHeight = 5.85
		ballY = hitY + 4.0 * arcHeight * t * (1 - t)
		nextY = hitY + 4.0 * arcHeight * nextT * (1 - nextT)
	end

	local ballPos = Vector3.new(ballX, ballY, ballZ)
	local velDir = Vector3.new(nextX - ballX, nextY - ballY, nextZ - ballZ)
	local ballCf = if velDir.Magnitude > 0.001
		then CFrame.lookAt(ballPos, ballPos + velDir.Unit)
		else CFrame.new(ballPos)

	if court.serverBall and court.serverBall.Parent then
		court.serverBall.CFrame = ballCf
		if court.fallbackBall then
			court.fallbackBall.Transparency = 1
		end
	elseif nearCamera then
		local fb = ensureFallbackBall(court)
		if fb then
			fb.Transparency = 0
			fb.CFrame = ballCf
		end
	end

	-- Gerakkan pemain Selatan & Utara mengejar arah jatuhnya bola/kok dan mengayun raket saat kontak
	if court.southPlayer then
		local racketOffset = -0.85 -- raket di tangan kanan pemain Selatan (menghadap +Z -> kanan adalah -X)
		local targetX = if southHits then (court.centerX + (fromX - court.centerX) * 0.35) else (toX - racketOffset)
		local swingTwist = 0
		local triggerSwing = false
		if southHits and t < 0.22 then
			triggerSwing = true
			swingTwist = math.rad(24) * math.sin((1 - t / 0.22) * math.pi * 0.5)
		elseif (not southHits) and t > 0.86 then
			triggerSwing = true
			local wind = (t - 0.86) / 0.14
			swingTwist = math.rad(-20) * wind
		end
		updateRallyPlayerPose(court.southPlayer, targetX, stepDt, shotIdx, triggerSwing, swingTwist, nearCamera)
	end

	if court.northPlayer then
		local racketOffset = 0.85 -- raket di tangan kanan pemain Utara (menghadap -Z -> kanan adalah +X)
		local targetX = if not southHits
			then (court.centerX + (fromX - court.centerX) * 0.35)
			else (toX - racketOffset)
		local swingTwist = 0
		local triggerSwing = false
		if (not southHits) and t < 0.22 then
			triggerSwing = true
			swingTwist = math.rad(24) * math.sin((1 - t / 0.22) * math.pi * 0.5)
		elseif southHits and t > 0.86 then
			triggerSwing = true
			local wind = (t - 0.86) / 0.14
			swingTwist = math.rad(-20) * wind
		end
		updateRallyPlayerPose(court.northPlayer, targetX, stepDt, shotIdx, triggerSwing, swingTwist, nearCamera)
	end
end

local function stepChatGroups(now: number, camPos: Vector3)
	local doSway = now >= nextChatSwayAt
	for groupIdx, group in ipairs(ambientChatGroupList) do
		local count = #group.speakers
		if count == 0 then
			continue
		end

		local camDist = (group.centerPos - camPos).Magnitude
		if not group.animPaused and camDist > 185.0 then
			group.animPaused = true
			for _, sp in ipairs(group.speakers) do
				if sp.anim.idleTrack and sp.anim.idleTrack.IsPlaying then
					sp.anim.idleTrack:Stop(0)
				end
			end
		elseif group.animPaused and camDist < 175.0 then
			group.animPaused = false
			for _, sp in ipairs(group.speakers) do
				if sp.anim.idleTrack and not sp.anim.idleTrack.IsPlaying then
					sp.anim.idleTrack:Play(0.25, 1, 0.95)
				end
			end
		end

		if now >= group.nextSwitchAt then
			group.nextSwitchAt = now + CHAT_TURN_INTERVAL
			group.activeSlot = (group.activeSlot % count) + 1
			local activeSpeaker = group.speakers[group.activeSlot]
			if activeSpeaker then
				activeSpeaker.lineCursor = (activeSpeaker.lineCursor % #activeSpeaker.lines) + 1
				activeSpeaker.textLabel.Text = activeSpeaker.lines[activeSpeaker.lineCursor]
			end
			for slotIdx, sp in ipairs(group.speakers) do
				sp.billboard.Enabled = (slotIdx == group.activeSlot) and not hidden[sp.rig]
			end
		end

		-- Gestur angguk/menoleh halus hanya untuk pasangan dalam radius kamera dekat (<= 85 studs, 12 Hz)
		if doSway and camDist <= 85.0 then
			for slotIdx, sp in ipairs(group.speakers) do
				if not sp.rig.Parent or greetings[sp.rig] then
					continue
				end
				local isSpeaking = (slotIdx == group.activeSlot)
				local swayAmp = if isSpeaking then math.rad(5.5) else math.rad(2.2)
				local swayYaw = math.sin(now * 2.1 + groupIdx * 1.3 + slotIdx) * swayAmp
				sp.rig:PivotTo(sp.baseCFrame * CFrame.Angles(0, swayYaw, 0))
			end
		end
	end
	if doSway then
		nextChatSwayAt = now + 0.083
	end
end

-- =============================================================================
-- R15 KARYAWAN KASIR OTOMATIS (Employees.kasir_npc_default di Counter_2 & Counter_3)
-- =============================================================================

local function findCounterFolderInPlot(plot: Model, counterIndex: number): Instance?
	local targetName = "Counter_" .. tostring(counterIndex)
	local counters = plot:FindFirstChild("Counters")
	if counters then
		local direct = counters:FindFirstChild(targetName)
		if direct then
			return direct
		end
	end
	local expZones = plot:FindFirstChild("ExpansionZones")
	if expZones then
		local inWing = expZones:FindFirstChild(targetName, true)
		if inWing then
			return inWing
		end
	end
	return nil
end

local function hasServerRenderedEmployeeRig(counterFolder: Instance): boolean
	for _, ch in ipairs(counterFolder:GetChildren()) do
		if ch:IsA("Model") and ch:FindFirstChildOfClass("Humanoid") then
			return true
		end
	end
	return false
end

local function acquireEmployeePrefab(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return nil
	end
	local empFolder = assets:FindFirstChild("Employees") or assets:FindFirstChild("EmployeeRigs")
	if empFolder then
		local prefab = empFolder:FindFirstChild("kasir_npc_default") or empFolder:FindFirstChildOfClass("Model")
		if prefab and prefab:IsA("Model") then
			return prefab
		end
	end
	local custFolder = assets:FindFirstChild("Customers") or assets:FindFirstChild("CustomerRigs")
	local fb = custFolder and (custFolder:FindFirstChild("karyawan_qris") or custFolder:FindFirstChildOfClass("Model"))
	if fb and fb:IsA("Model") then
		return fb
	end
	return nil
end

local function attachEmployeeTag(rig: Model, counterIndex: number, customName: string?)
	local head = rig:FindFirstChild("Head") or rig.PrimaryPart
	if not head or not head:IsA("BasePart") then
		return
	end
	local old = rig:FindFirstChild("EmployeeTag", true)
	if old then
		old:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "EmployeeTag"
	bb.Size = UDim2.fromOffset(128, 26)
	bb.StudsOffset = Vector3.new(0, 1.38, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 22
	bb.LightInfluence = 0
	bb.Adornee = head
	bb.Parent = rig

	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Color3.fromRGB(19, 138, 99)
	pill.BackgroundTransparency = 0.08
	pill.BorderSizePixel = 0
	pill.Parent = bb
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0.35, 0)
	cr.Parent = pill
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(246, 224, 128)
	st.Thickness = 1.4
	st.Parent = pill

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0.92, 0.80)
	lbl.Position = UDim2.fromScale(0.04, 0.10)
	lbl.BackgroundTransparency = 1
	lbl.AutoLocalize = false
	lbl.Font = Enum.Font.GothamBold
	lbl.TextColor3 = Color3.fromRGB(255, 252, 236)
	lbl.TextScaled = true
	lbl.Text = if typeof(customName) == "string" and customName ~= ""
		then customName
		else ("Kasir Loket " .. tostring(counterIndex))
	lbl.Parent = pill
end

local function destroyEmployeeVisual(key: string)
	local ev = employeeVisuals[key]
	if not ev then
		return
	end
	employeeVisuals[key] = nil
	greetings[ev.rig] = nil
	Stride.reset(ev.anim.stride)
	employeeVisualCount = math.max(0, employeeVisualCount - 1)
	if ev.anim.idleTrack and ev.anim.idleTrack.IsPlaying then
		ev.anim.idleTrack:Stop(0)
	end
	rigAnims[ev.rig] = nil
	if ev.rig.Parent then
		ev.rig:Destroy()
	end
end

local function syncEmployeeVisuals()
	if not worldContainer then
		return
	end
	local desired: { [string]: { plotIndex: number, counterIndex: number } } = {}
	local myPlotIdx = ClientState.getMyPlotIndex()
	local myHired = math.max(ClientState.getUpgradeLevel("hire_kasir"), ClientState.getUpgradeLevel("employee_count"))

	local plotsFolder = Workspace:FindFirstChild("Plots")
	if plotsFolder then
		for idx = 1, 6 do
			local plot = plotsFolder:FindFirstChild("Plot_" .. tostring(idx))
			if plot and plot:IsA("Model") then
				local attrHired = tonumber(plot:GetAttribute("ActiveEmployeeCount"))
					or tonumber(plot:GetAttribute("HireKasir"))
					or tonumber(plot:GetAttribute("EmployeeCount"))
					or 0
				local count = if myPlotIdx == idx
					then (if os.clock() < rebirthCleanupUntil then myHired else math.max(myHired, attrHired))
					else attrHired
				for _, cIdx in ipairs({ 1, 2, 3 }) do
					local cFolder = findCounterFolderInPlot(plot, cIdx)
					local hasEmpAttr = cFolder ~= nil and cFolder:GetAttribute("HasEmployee") == true
					local allowAttr = not (myPlotIdx == idx and os.clock() < rebirthCleanupUntil and myHired == 0)
					if (allowAttr and hasEmpAttr) or (cIdx >= 2 and count >= (cIdx - 1)) then
						desired[tostring(idx) .. "_" .. tostring(cIdx)] = { plotIndex = idx, counterIndex = cIdx }
					end
				end
			end
		end
	end

	-- Hapus rig karyawan yang sudah tidak aktif
	for key in pairs(employeeVisuals) do
		if not desired[key] then
			destroyEmployeeVisual(key)
		end
	end

	-- Pasang / sinkronkan R15 kasir_npc_default di Counter_2 & Counter_3
	for key, spec in pairs(desired) do
		local plot = getPlot(spec.plotIndex)
		local cFolder = if plot then findCounterFolderInPlot(plot, spec.counterIndex) else nil
		if not cFolder then
			continue
		end

		if hasServerRenderedEmployeeRig(cFolder) then
			-- Server sudah merender rig R15 penuh di counter ini -> jangan duplikasi
			if employeeVisuals[key] then
				destroyEmployeeVisual(key)
			end
			continue
		end

		local empSpot = cFolder:FindFirstChild("EmployeeSpot")
		local custSpot = cFolder:FindFirstChild("CustomerSpot")
		if not empSpot or not empSpot:IsA("BasePart") then
			continue
		end

		local existing = employeeVisuals[key]
		if existing and existing.rig.Parent then
			continue
		elseif existing then
			destroyEmployeeVisual(key)
		end

		local prefab = acquireEmployeePrefab()
		if not prefab then
			continue
		end

		local rig = prefab:Clone()
		rig.Name = string.format("KasirNPC_P%d_C%d", spec.plotIndex, spec.counterIndex)
		Wardrobe.dress(rig, rig.Name)
		local hip = measureHipOffset(rig)
		rig:SetAttribute("MeasuredHipOffset", hip)

		local floorY = empSpot.Position.Y - empSpot.Size.Y * 0.5
		local rootPos = Vector3.new(empSpot.Position.X, floorY + hip, empSpot.Position.Z)
		if spec.counterIndex == 1 and spec.plotIndex == myPlotIdx then
			rootPos += empSpot.CFrame.RightVector * 1.9
		end
		local lookDir = empSpot.CFrame.LookVector
		if custSpot and custSpot:IsA("BasePart") then
			local delta = Vector3.new(custSpot.Position.X - empSpot.Position.X, 0, custSpot.Position.Z - empSpot.Position.Z)
			if delta.Magnitude > 0.1 then
				lookDir = delta.Unit
			end
		else
			lookDir = Vector3.new(lookDir.X, 0, lookDir.Z)
			if lookDir.Magnitude < 0.05 then
				lookDir = Vector3.new(0, 0, -1)
			else
				lookDir = lookDir.Unit
			end
		end

		local spot = CFrame.lookAt(rootPos, rootPos + lookDir)
		rig:PivotTo(spot * CFrame.new(-2.3, 0, 0))
		rig.Parent = worldContainer

		local animBundle = prepareRigAnimator(rig, false)
		watchGreeting(rig)
		if not animBundle.stride and animBundle.idleTrack then
			animBundle.idleTrack:Play(0.2, 1, 0.96)
		end
		local empNameAttr = cFolder:GetAttribute("EmployeeName")
		attachEmployeeTag(rig, spec.counterIndex, if typeof(empNameAttr) == "string" then empNameAttr else nil)

		employeeVisuals[key] = {
			rig = rig,
			anim = animBundle,
			plotIndex = spec.plotIndex,
			counterIndex = spec.counterIndex,
			spot = spot,
			counter = cFolder,
			offset = -2.3,
			lastUpdate = 0,
			serving = false,
			serviceAt = 0,
		}
		employeeVisualCount += 1
	end
end

local function cleanupPlotVisualsOnRebirth(plotIndex: number?)
	rebirthCleanupUntil = os.clock() + 1.5
	local liveCustomers = ClientState.getAllCustomers()

	-- Bersihkan visual pelanggan usang di plot milik pemain agar jarak antre & slot bersih setelah Rebirth
	for id, vis in pairs(activeVisuals) do
		if vis.departing then
			if not liveCustomers[id] then vis.removed = true end
		elseif liveCustomers[id] == nil then
			local plot = getPlot(vis.plotIndex)
			if plot then
				vis.removed = true
				beginDeparture(vis, plot)
			else
				removeVisual(id)
			end
		elseif plotIndex ~= nil and vis.plotIndex == plotIndex then
			local targetCf = resolveTargetCFrame(vis.data, vis.anim.hipOffset)
			if targetCf then
				local plot = getPlot(vis.plotIndex)
				local nextWaypoints = if plot
					then buildPathWaypoints(plot, vis.currentCFrame.Position, targetCf, vis.data, vis.anim.hipOffset)
					else { targetCf }
				vis.waypoints = nextWaypoints
				vis.waypointIdx = 1
				vis.targetCFrame = nextWaypoints[#nextWaypoints]
				vis.isMoving = true
				setRigMotionState(vis, true)
			end
		end
	end

	-- Pangkas pool rig agar bersih & bebas sisa dekorasi VIP setelah Rebirth
	for _, pool in pairs(rigPools) do
		while #pool > 6 do
			local extraRig = table.remove(pool)
			if extraRig then
				clearVIPDecorations(extraRig)
				rigAnims[extraRig] = nil
				extraRig:Destroy()
			end
		end
	end

	syncEmployeeVisuals()
	task.delay(0.25, syncEmployeeVisuals)
	task.delay(0.9, syncEmployeeVisuals)
end

local function scheduleEmployeeSync()
	if employeeSyncQueued then
		return
	end
	employeeSyncQueued = true
	task.defer(function()
		employeeSyncQueued = false
		if worldContainer then
			syncEmployeeVisuals()
		end
	end)
end

local function hookPlotEmployeeSignals(plot: Model)
	if hookedEmployeePlots[plot] then
		return
	end
	hookedEmployeePlots[plot] = true
	table.insert(plotSyncConns, plot:GetAttributeChangedSignal("ActiveEmployeeCount"):Connect(scheduleEmployeeSync))
	table.insert(plotSyncConns, plot:GetAttributeChangedSignal("OwnerUserId"):Connect(scheduleEmployeeSync))
	for _, cIdx in ipairs({ 1, 2, 3 }) do
		local cFolder = findCounterFolderInPlot(plot, cIdx)
		if cFolder then
			table.insert(plotSyncConns, cFolder:GetAttributeChangedSignal("HasEmployee"):Connect(scheduleEmployeeSync))
		end
	end
end

local function clearPlotSyncSignals()
	for _, conn in ipairs(plotSyncConns) do
		conn:Disconnect()
	end
	table.clear(plotSyncConns)
	table.clear(hookedEmployeePlots)
	employeeSyncQueued = false
end

-- Kasir mendekati PC, lalu printer dan akhirnya kembali ke sisi pelanggan.
local function stepEmployee(ev: EmployeeVisual, now: number, camera: Vector3)
	local stride = ev.anim.stride
	if not stride then
		ev.rig:PivotTo(ev.spot)
		return
	end
	local near = (camera - ev.spot.Position).Magnitude < 85
	local dt = math.min(0.25, now - ev.lastUpdate)
	if not near and dt < 0.18 then return end
	ev.lastUpdate = now
	if greetings[ev.rig] then
		Stride.step(stride, stride.root.CFrame, dt, now, false, false, false)
		return
	end
	local serving = ev.counter:GetAttribute("EmployeeState") == "SERVING"
	if serving ~= ev.serving then
		ev.serving = serving
		ev.serviceAt = now
	end
	local duration = now - ev.serviceAt
	local side = if ev.counterIndex == 1 then 0.46 else 1
	local target = if not serving then 0 elseif duration < 2.4 then -1.6*side else 1.48*side
	local diff = target - ev.offset
	local motion = math.clamp(diff, -4*dt, 4*dt)
	ev.offset += motion
	local destination = ev.spot:PointToWorldSpace(Vector3.new(ev.offset,0,0))
	local heading = if math.abs(diff) > 0.3 then ev.spot.RightVector * math.sign(diff) else ev.spot.LookVector
	local cf = turn(stride.root.CFrame, destination, heading, dt)
	Stride.step(stride, cf, dt, now, false, false, near)
	if serving and math.abs(diff) < 0.1 then
		local tapping = math.sin(now*13)
		local joints = stride.joints
		joints.LeftShoulder.Transform = CFrame.Angles(0.64+0.05*tapping, -0.32, 0)
		joints.RightShoulder.Transform = CFrame.Angles(0.62-0.05*tapping, 0.32, 0)
		joints.LeftElbow.Transform = CFrame.Angles(1.27,0,0)
		joints.RightElbow.Transform = CFrame.Angles(1.3,0,0)
	end
end

local function stepCustomerMovement(vis: ActiveVisual, dt: number, now: number, near: boolean, rain: boolean)
	-- Acknowledge a greeting without delaying the server's queue timer.
	if near and vis.rig:GetAttribute("SedangDisapa") then
		greetings[vis.rig] = greetings[vis.rig] or now
	else
		greetings[vis.rig] = nil
	end
	local stride = vis.anim.stride
	local cf = vis.currentCFrame
	local gap = (vis.targetCFrame.Position - cf.Position).Magnitude
	if vis.isMoving then
		local targetSpeed = math.min(CustomersConfig.WalkSpeedStudsPerSec, math.sqrt(76*gap))
		vis.velocity = math.min(targetSpeed, vis.velocity + dt*42)
		-- Start turning before taking the first step back from the counter.
		local point = vis.waypoints[vis.waypointIdx]
		local delta = point.Position - cf.Position
		if vis.travelled < 0.1 and delta:Dot(cf.LookVector) < -0.05 then
			vis.currentCFrame = turn(cf, cf.Position, Vector3.new(delta.X,0,delta.Z), dt)
			vis.velocity = 0
		else
			advance(vis, vis.velocity * dt, dt)
		end
	else
		vis.currentCFrame = turn(cf, cf.Position, vis.targetCFrame.LookVector, dt)
	end
	if vis.departing then
		if gap <= 4 then fadeAtGate(vis, 1-gap/4) end
		if not vis.isMoving and vis.removed then
			removeVisual(vis.id)
			return
		end
	elseif vis.edgeParts then
		fadeAtGate(vis, 1-vis.travelled/4)
		if vis.travelled >= 4 then vis.edgeParts = nil end
	end
	if stride and not vis.playingSit then
		local outside = vis.road:PointToObjectSpace(vis.currentCFrame.Position).Z < -19.5
		Stride.step(stride, vis.currentCFrame, dt, now, false, rain and outside, near)
	elseif vis.playingSit and stride then
		stride.root.CFrame = vis.currentCFrame
	else
		vis.rig:PivotTo(vis.currentCFrame)
	end
end

-- Prioritaskan kasir aktif, lalu orang terdekat. Hindari label di atas
-- wajah/layanan orang di depannya saat antrean dilihat dari belakang.
local function layoutLabels(camera: Camera)
	if Players.LocalPlayer:GetAttribute("KasirTahap") then
		for _,visual in activeVisuals do visual.billboard.Enabled = false end
		return
	end
	local candidates = {}
	local height = camera.ViewportSize.Y
	for _, vis in activeVisuals do
		local bb = vis.billboard
		local head = bb.Adornee
		local visible = false
		if head and head:IsA("BasePart") and (not vis.departing or vis.travelled < 6) then
			local d = (head.Position-camera.CFrame.Position).Magnitude
			if d < 28 and d > 2 and vis.road:PointToObjectSpace(vis.currentCFrame.Position).Z > -26 then
				local screen, onScreen = camera:WorldToViewportPoint(head.Position + bb.StudsOffsetWorldSpace)
				if onScreen and screen.Y > 16 and screen.Y < height - 16 then
					table.insert(candidates, {
						pos = screen, ui = bb, dist = d,
						rank = d + (if vis.data.nodeType == "counter" then 0 else 30),
					})
					visible = true
				end
			end
		end
		if not visible then bb.Enabled = false end
	end
	table.sort(candidates, function(a,b) return a.rank < b.rank end)
	local taken: {Vector3} = {}
	local limit = if height < 500 then 2 else 3
	for _, entry in candidates do
		local width = math.clamp(math.round(176 - entry.dist * 1.2), 138, 168)
		local boxH = math.clamp(math.round(width * 0.22), 30, 36)
		local at = entry.pos
		local visible = #taken < limit
		for _, other in taken do
			if math.abs(other.X - at.X) < 166 and math.abs(other.Y - at.Y) < 42 then
				visible = false
				break
			end
		end
		entry.ui.Enabled = visible
		if visible then
			entry.ui.Size = UDim2.fromOffset(width, boxH)
			table.insert(taken, at)
		end
	end
end

function CustomerVisualController.init()
	local existing = Workspace:FindFirstChild("ClientCustomerPool")
	if existing and existing:IsA("Folder") then
		existing:Destroy()
	end
	local container = Instance.new("Folder")
	container.Name = "ClientCustomerPool"
	container.Parent = Workspace
	worldContainer = container

	startAmbientKampungCitizens()

	if not customerListenerRegistered then
		customerListenerRegistered = true
		ClientState.onCustomerChanged(function(evtKind, cust, removedInfo)
			if evtKind == "removed" then
				local removeId = if removedInfo then removedInfo.id elseif cust then cust.id else nil
				if removeId then
					local vis = activeVisuals[removeId]
					local plot = vis and getPlot(vis.plotIndex)
					if vis and plot then
						vis.removed = true
						beginDeparture(vis, plot)
					else
						removeVisual(removeId)
					end
				end
			elseif cust then
				upsertVisual(cust)
			end
		end)
	end

	if not stateListenerRegistered then
		stateListenerRegistered = true
		ClientState.onStateChanged(function(st)
			local curRebirth = st.rebirthCount or 0
			if lastKnownRebirthCount >= 0 and curRebirth > lastKnownRebirthCount then
				cleanupPlotVisualsOnRebirth(st.plotIndex)
			else
				syncEmployeeVisuals()
			end
			lastKnownRebirthCount = curRebirth
		end)
	end

	if not fxListenerRegistered then
		fxListenerRegistered = true
		ClientState.onFX(function(packet)
			if packet.kind == "rebirth_completed" then
				local pIdx = tonumber(packet.plotIndex) or ClientState.getMyPlotIndex()
				if pIdx == ClientState.getMyPlotIndex() then
					cleanupPlotVisualsOnRebirth(pIdx)
				end
			elseif packet.kind == "customer_reaction" then
				local pay: any = packet.payload or {}
				local custId: string? = if typeof(pay.customerId) == "string" and pay.customerId ~= ""
					then pay.customerId
					else nil
				if not custId then
					local pIdx = tonumber(packet.plotIndex) or ClientState.getMyPlotIndex()
					local cIdx = tonumber(packet.counterIndex)
					if pIdx and cIdx then
						for _, vis in pairs(activeVisuals) do
							if vis.plotIndex == pIdx and vis.data.counterIndex == cIdx then
								custId = vis.id
								break
							end
						end
					end
				end
				if custId then
					local vis = activeVisuals[custId]
					if vis then
						local rx = tostring(pay.reaction or pay.kind or "underchange_chill")
						local msg = if typeof(pay.message) == "string" and pay.message ~= ""
							then pay.message
							elseif typeof(pay.text) == "string" and pay.text ~= "" then pay.text
							elseif typeof(pay.line) == "string" and pay.line ~= "" then pay.line
							else nil
						local holdSec = tonumber(pay.holdSec)
						local holdOpen = if typeof(pay.holdOpen) == "boolean"
							then pay.holdOpen
							else (rx == "underchange_demand")
						applyCustomerReactionToVis(vis, rx, msg, holdSec, holdOpen)
					end
				end
			elseif packet.kind == "customer_reaction_clear" then
				local pay: any = packet.payload or {}
				local custId: string? = if typeof(pay.customerId) == "string" and pay.customerId ~= ""
					then pay.customerId
					else nil
				if custId and activeVisuals[custId] then
					hideCustomerReactionOnVis(activeVisuals[custId])
				else
					local pIdx = tonumber(packet.plotIndex) or ClientState.getMyPlotIndex()
					local cIdx = tonumber(packet.counterIndex)
					if pIdx and cIdx then
						for _, vis in pairs(activeVisuals) do
							if vis.plotIndex == pIdx and vis.data.counterIndex == cIdx then
								hideCustomerReactionOnVis(vis)
							end
						end
					end
				end
			end
		end)
	end

	for _, cust in pairs(ClientState.getAllCustomers()) do
		upsertVisual(cust)
	end
	syncEmployeeVisuals()

	clearPlotSyncSignals()
	local plotsFolder = Workspace:FindFirstChild("Plots")
	if plotsFolder then
		for idx = 1, 6 do
			local plot = plotsFolder:FindFirstChild("Plot_" .. tostring(idx))
			if plot and plot:IsA("Model") then
				hookPlotEmployeeSignals(plot)
			end
		end
		table.insert(plotSyncConns, plotsFolder.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Model") and string.sub(child.Name, 1, 5) == "Plot_" then
				hookPlotEmployeeSignals(child)
				scheduleEmployeeSync()
			end
		end))
	end

	local nextLabels = 0
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end

	renderConn = RunService.PreSimulation:Connect(function(dt: number)
		local now = os.clock()
		local clampedDt = math.min(dt, 0.1)
		local cam = Workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		local raining = Workspace:GetAttribute("KampungHujan") == true
		if cam and now >= nextLabels then
			nextLabels = now + 0.08
			layoutLabels(cam)
		end
		for _, ev in employeeVisuals do
			stepEmployee(ev, now, camPos)
		end
		for npc, neighbor in neighbors do
			if npc.Parent then
				local cf, driver = neighbor.at, neighbor.driver
				local near = (cf.Position-camPos).Magnitude < 100
				if near or driver.payung then
					Stride.step(driver, cf, clampedDt, now, false, raining and neighbor.outside, near and neighbor.outside)
				end
			end
		end

		local totalPoolRigs = activeVisualCount + employeeVisualCount
		local crowdThrottleActive = totalPoolRigs > CROWD_THROTTLE_MIN_RIGS
		local farThrottledCount = 0

		-- 1. Gerak pelanggan dan pose R15, 10 Hz di kejauhan.
		for _, vis in pairs(activeVisuals) do
			local currPos = vis.currentCFrame.Position
			local distToCam = (currPos - camPos).Magnitude
			local isFarThrottled = distToCam > FAR_CUSTOMER_THROTTLE_DIST

			if isFarThrottled then
				farThrottledCount += 1
				if now < vis.nextThrottledStepAt then
					continue
				end
				local stepDt = math.clamp(now - vis.lastStepAt, 0.01, 0.35)
				vis.lastStepAt = now
				vis.nextThrottledStepAt = now + FAR_CUSTOMER_STEP_INTERVAL

				stepCustomerMovement(vis, stepDt, now, false, raining)
			else
				local stepDt = math.clamp(now - vis.lastStepAt, 0.001, 0.35)
				vis.lastStepAt = now
				if distToCam <= 34.0 and (now - vis.lastPatienceUiAt) >= 0.10 then
					vis.lastPatienceUiAt = now
					updatePatienceVisual(vis, now)
				end
				stepCustomerReaction(vis, now)

				stepCustomerMovement(vis, stepDt, now, true, raining)
			end
		end

		if worldContainer and (
			totalPoolRigs ~= lastReportedTotalRigs
			or crowdThrottleActive ~= lastReportedCrowdThrottle
			or farThrottledCount ~= lastReportedFarThrottled
		) then
			lastReportedTotalRigs = totalPoolRigs
			lastReportedCrowdThrottle = crowdThrottleActive
			lastReportedFarThrottled = farThrottledCount
			worldContainer:SetAttribute("ActiveRigCount", totalPoolRigs)
			worldContainer:SetAttribute("CrowdThrottleActive", crowdThrottleActive)
			worldContainer:SetAttribute("FarThrottledCount", farThrottledCount)
		end

		-- 2. Perbarui pose penuh di sekitar kamera, turunkan frekuensi di kejauhan.
		local ambientCullDist = if crowdThrottleActive then CROWD_AMBIENT_CULL_RADIUS else CAMERA_CULL_RADIUS

		for _, w in ipairs(ambientWalkers) do
			if not w.rig.Parent then
				continue
			end
			local distToCam = (w.pos - camPos).Magnitude
			if distToCam > 185.0 then
				setAmbientWalkerAnimPaused(w, true, now)
			elseif distToCam < 175.0 then
				setAmbientWalkerAnimPaused(w, false, now)
			end

			if distToCam <= ambientCullDist then
				w.lastStepAt = now
				stepAmbientWalker(w, now, clampedDt, true, raining)
			elseif now >= w.nextDistantStepAt then
				local coarseDt = math.clamp(now - w.lastStepAt, 0.05, 0.45)
				w.lastStepAt = now
				w.nextDistantStepAt = now + DISTANT_LOD_INTERVAL
				stepAmbientWalker(w, now, coarseDt, false, raining)
			end
		end

		-- 3. Update reli aktif Lapangan Tenis RW & Lapangan Bulutangkis Warga
		for _, court in pairs(ambientRallyCourts) do
			local courtCenter = Vector3.new(court.centerX, court.courtY, court.netZ)
			local distToCam = (courtCenter - camPos).Magnitude
			if distToCam <= ambientCullDist then
				stepRallyCourt(court, now, clampedDt, true)
			elseif now >= court.nextDistantStepAt then
				court.nextDistantStepAt = now + DISTANT_LOD_INTERVAL
				stepRallyCourt(court, now, DISTANT_LOD_INTERVAL, false)
			end
		end

		-- 4. Update percakapan warga bergantian & micro chat bubble (MaxDistance = 20)
		stepChatGroups(now, camPos)
		stepGreetings(now)
	end)
end

function CustomerVisualController.showCustomerReaction(
	customerId: string,
	reaction: string,
	message: string?,
	holdSec: number?,
	holdOpen: boolean?
): boolean
	if typeof(customerId) ~= "string" or customerId == "" then
		return false
	end
	local vis = activeVisuals[customerId]
	if not vis then
		return false
	end
	applyCustomerReactionToVis(vis, reaction, message, holdSec, holdOpen)
	return true
end

function CustomerVisualController.clearCustomerReaction(customerId: string): boolean
	if typeof(customerId) ~= "string" or customerId == "" then
		return false
	end
	local vis = activeVisuals[customerId]
	if not vis then
		return false
	end
	hideCustomerReactionOnVis(vis)
	return true
end

function CustomerVisualController.getCustomerRig(customerId: string): Model?
	if typeof(customerId) ~= "string" or customerId == "" then
		return nil
	end
	local vis = activeVisuals[customerId]
	if vis and vis.rig and vis.rig.Parent then
		return vis.rig
	end
	return nil
end

function CustomerVisualController.getPerformanceStats(): {
	activeCustomerRigs: number,
	activeEmployeeRigs: number,
	totalPoolRigs: number,
	crowdThrottleActive: boolean,
	farThrottledCount: number,
	throttleMinRigs: number,
	throttleDistStuds: number,
	throttleIntervalSec: number,
}
	local totalRigs = activeVisualCount + employeeVisualCount
	return {
		activeCustomerRigs = activeVisualCount,
		activeEmployeeRigs = employeeVisualCount,
		totalPoolRigs = totalRigs,
		crowdThrottleActive = totalRigs > CROWD_THROTTLE_MIN_RIGS,
		farThrottledCount = math.max(0, lastReportedFarThrottled),
		throttleMinRigs = CROWD_THROTTLE_MIN_RIGS,
		throttleDistStuds = FAR_CUSTOMER_THROTTLE_DIST,
		throttleIntervalSec = FAR_CUSTOMER_STEP_INTERVAL,
	}
end

function CustomerVisualController.destroy()
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	clearPlotSyncSignals()
	clearAmbientState()
	for id in pairs(activeVisuals) do
		removeVisual(id)
	end
	for key in pairs(employeeVisuals) do
		destroyEmployeeVisual(key)
	end
	activeVisualCount = 0
	employeeVisualCount = 0
	lastReportedTotalRigs = -1
	lastReportedCrowdThrottle = false
	lastReportedFarThrottled = -1
	for _, pool in pairs(rigPools) do
		for _, pooledRig in ipairs(pool) do
			rigAnims[pooledRig] = nil
			pooledRig:Destroy()
		end
	end
	table.clear(rigPools)
	if worldContainer then
		worldContainer:Destroy()
		worldContainer = nil
	end
end

return CustomerVisualController
