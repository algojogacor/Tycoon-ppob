--!strict
-- StoryController.luau
-- Pengendali klien untuk cerita utama model GTA di Tycoon Loket PPOB:
-- 1. Prolog sinematik 3-shot ringan (skippable, hormati ReducedMotion/KasirTanpaGerak, aman terhadap CashierView).
-- 2. Penanda misi 3D ala GTA (ikon huruf, cincin lantai berdenyut, sorotan tipis) aman terhadap StreamingEnabled.
-- 3. Framing kamera medium saat dialog warga (cek raycast anti-tembus tembok, pulih bersih saat selesai/menjauh).
-- 4. Dekorasi kosmetik 3D lokal di loket sendiri (Cangkir Kopi & Buku Paman, Stiker Dilarang Kasbon, Piagam RW 02).
-- 5. Integrasi QuestPrompt: mengarahkan interaksi 6 QuestNPCs ke StoryService tanpa merusak QuestModal.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)

local AudioController = require(script.Parent.AudioController)
local ClientState = require(script.Parent.ClientState)
local HUDController = require(script.Parent.UI.HUDController)
local QuestModal = require(script.Parent.UI.QuestModal)
local StoryUI = require(script.Parent.UI.StoryUI)
local Theme = require(script.Parent.UI.Theme)

local StoryController = {}

local player = Players.LocalPlayer
local CINE_BIND = "PPOB_StoryCamera"
local started = false

local storyState: StoryUI.StoryClientState = {
	introSeen = true,
	prologueDone = false,
	chapter = 1,
	activeMissionId = "",
	activeStepIndex = 0,
	stepProgress = 0,
	completedMissions = {},
	unlockedTitles = {},
	unlockedCosmetics = {},
	trackedMissionId = "",
	availableMissionIds = {},
	bab1Complete = false,
	bab2Complete = false,
	bab3Complete = false,
	season1Complete = false,
}

-- Camera state for Prolog / Finale / NPC dialogue framing
local cameraActive = false
local cameraToken = 0
local savedCamType: Enum.CameraType = Enum.CameraType.Custom
local savedCamFov = 70
local savedCamCF = CFrame.identity
local cineStopRequested = false
local introPlayedThisSession = false
local dialogNpcPos: Vector3? = nil
local hiddenLocalParts: { [BasePart]: number } = {}
local hiddenNpcBillboards: { [BillboardGui]: boolean } = {}
local onIntroFinishedCallback: (() -> ())? = nil

local function restoreNpcNameplates()
	for bb, origEnabled in pairs(hiddenNpcBillboards) do
		if bb.Parent then
			bb.Enabled = origEnabled
		end
	end
	table.clear(hiddenNpcBillboards)
end

local function hideNpcNameplates(npcId: string)
	restoreNpcNameplates()
	local mapFolder = Workspace:FindFirstChild("Map")
	local qFolder = if mapFolder then mapFolder:FindFirstChild("QuestNPCs") else nil
	local model = if qFolder then qFolder:FindFirstChild(npcId) else nil
	if not model then
		return
	end
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BillboardGui") then
			hiddenNpcBillboards[desc] = desc.Enabled
			desc.Enabled = false
		end
	end
end

local function setLocalCharacterHidden(hide: boolean)
	if not hide then
		for part, origLtm in pairs(hiddenLocalParts) do
			if part.Parent then
				part.LocalTransparencyModifier = origLtm
			end
		end
		table.clear(hiddenLocalParts)
		return
	end
	if next(hiddenLocalParts) ~= nil then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	for _, desc in ipairs(char:GetDescendants()) do
		if desc:IsA("BasePart") then
			hiddenLocalParts[desc] = desc.LocalTransparencyModifier
			desc.LocalTransparencyModifier = 1
		end
	end
end

-- World Blips (local client-only folder, safe under StreamingEnabled)
local blipsFolder: Folder? = nil
type BlipEntry = {
	key: string,
	anchor: BasePart,
	ring: BasePart,
	beam: BasePart,
	billboard: BillboardGui,
	tagLbl: TextLabel,
	subLbl: TextLabel,
	basePos: Vector3,
	isTracked: boolean,
}
local activeBlips: { [string]: BlipEntry } = {}

-- Cosmetic keepsakes mounted locally on player's own plot
local keepsakeFolder: Folder? = nil
local keepsakePlotIndex: number? = nil
local lastCosmeticSig = ""

local function isReducedMotion(): boolean
	return GuiService.ReducedMotionEnabled or player:GetAttribute("KasirTanpaGerak") == true
end

local function isInCashierView(): boolean
	return player:GetAttribute("KasirTahap") ~= nil
end

local function getLocalHRP(): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function fireStoryAction(action: string, arg: any?)
	local remoteName = (RemotesContract.ClientToServer :: any).RequestStoryAction or "RequestStoryAction"
	if arg ~= nil then
		ClientState.fireServer(remoteName, action, arg)
	else
		ClientState.fireServer(remoteName, action)
	end
end

local function getMyPlotModel(): Model?
	local idx = ClientState.getMyPlotIndex()
	if not idx then
		return nil
	end
	local plots = Workspace:FindFirstChild("Plots")
	local plot = if plots then plots:FindFirstChild("Plot_" .. tostring(idx)) else nil
	if plot and plot:IsA("Model") then
		return plot
	end
	return nil
end

local function getOwnPlotWaypointPos(): Vector3?
	local plot = getMyPlotModel()
	if not plot then
		return nil
	end
	local counters = plot:FindFirstChild("Counters")
	local c1 = if counters then counters:FindFirstChild("Counter_1") else nil
	local emp = if c1 then c1:FindFirstChild("EmployeeSpot") else nil
	if emp and emp:IsA("BasePart") then
		return emp.Position
	end
	return plot:GetPivot().Position
end

local function getNpcLivePos(npcId: string): (Vector3, Vector3?)
	local spec = StoryConfig.getNpc(npcId)
	local fallbackPos = if spec then spec.worldPos else Vector3.zero
	local mapFolder = Workspace:FindFirstChild("Map")
	local qFolder = if mapFolder then mapFolder:FindFirstChild("QuestNPCs") else nil
	local model = if qFolder then qFolder:FindFirstChild(npcId) else nil
	if model and model:IsA("Model") then
		local hrp = model:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return Vector3.new(hrp.Position.X, hrp.Position.Y - 2.9, hrp.Position.Z), hrp.CFrame.LookVector
		end
		local pivot = model:GetPivot()
		return pivot.Position, pivot.LookVector
	end
	return fallbackPos, nil
end

-- ============================================================================
-- KAMERA SINEMATIK RINGAN (Hormati CashierView, ReducedMotion, & Raycast)
-- ============================================================================
local function normalizeGameplayCameraType(camType: Enum.CameraType): Enum.CameraType
	if camType == Enum.CameraType.Scriptable or camType == Enum.CameraType.Fixed then
		return Enum.CameraType.Custom
	end
	return camType
end

local function releaseStoryCamera()
	restoreNpcNameplates()
	setLocalCharacterHidden(false)
	if not cameraActive then
		return
	end
	cameraActive = false
	cameraToken += 1
	pcall(function()
		RunService:UnbindFromRenderStep(CINE_BIND)
	end)
	player:SetAttribute("StoryCinematicActive", nil)
	local cam = Workspace.CurrentCamera
	if cam and not isInCashierView() then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
		cam.FieldOfView = if savedCamFov >= 55 and savedCamFov <= 90 then savedCamFov else 70
		cam.CameraType = normalizeGameplayCameraType(savedCamType)
	end
end

local function computeSafeNpcCameraCFrame(npcId: string): (CFrame?, number)
	local basePos, lookVec = getNpcLivePos(npcId)
	local forward = if lookVec and Vector3.new(lookVec.X, 0, lookVec.Z).Magnitude > 0.1
		then Vector3.new(lookVec.X, 0, lookVec.Z).Unit
		else Vector3.new(0, 0, 1)
	local right = forward:Cross(Vector3.yAxis)
	local headPos = basePos + Vector3.new(0, 4.4, 0)
	local desiredPos = headPos + forward * 8.2 + right * 1.3 + Vector3.new(0, 0.55, 0)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if player.Character then
		table.insert(ignore, player.Character)
	end
	local mapFolder = Workspace:FindFirstChild("Map")
	local qFolder = if mapFolder then mapFolder:FindFirstChild("QuestNPCs") else nil
	if qFolder then
		table.insert(ignore, qFolder)
	end
	params.FilterDescendantsInstances = ignore

	local ray = Workspace:Raycast(headPos, desiredPos - headPos, params)
	local finalPos = desiredPos
	if ray then
		local dist = (ray.Position - headPos).Magnitude
		if dist < 3.4 then
			-- Terlalu dekat dinding/tiang -> biarkan kamera gameplay saja agar tidak tembus
			return nil, 70
		end
		finalPos = headPos + (desiredPos - headPos).Unit * (dist - 0.6)
	end
	return CFrame.lookAt(finalPos, headPos + Vector3.new(0, 0.45, 0)), 50
end

local function focusCameraOnNpc(npcId: string)
	hideNpcNameplates(npcId)
	if isReducedMotion() or isInCashierView() then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local targetCF, targetFov = computeSafeNpcCameraCFrame(npcId)
	if not targetCF then
		return
	end

	releaseStoryCamera()
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	setLocalCharacterHidden(true)
	cameraActive = true
	cameraToken += 1
	local myToken = cameraToken
	savedCamType = normalizeGameplayCameraType(cam.CameraType)
	savedCamFov = if cam.FieldOfView >= 55 and cam.FieldOfView <= 90 then cam.FieldOfView else 70
	savedCamCF = cam.CFrame

	local startCF = cam.CFrame
	local startFov = cam.FieldOfView
	local startAt = os.clock()
	local dur = 0.36

	RunService:BindToRenderStep(CINE_BIND, Enum.RenderPriority.Camera.Value + 8, function()
		if not cameraActive or myToken ~= cameraToken or isInCashierView() then
			releaseStoryCamera()
			return
		end
		local c = Workspace.CurrentCamera
		if not c then
			return
		end
		local alpha = math.clamp((os.clock() - startAt) / dur, 0, 1)
		local smooth = alpha * alpha * (3 - 2 * alpha)
		c.CameraType = Enum.CameraType.Scriptable
		c.CFrame = startCF:Lerp(targetCF, smooth)
		c.FieldOfView = startFov + (targetFov - startFov) * smooth
	end)
end

local function resolvePrologShotCamera(focusKind: string): (CFrame, CFrame)
	local plot = getMyPlotModel()
	local ground = if plot then plot:FindFirstChild("PlotGround") else nil
	local groundCF = if ground and ground:IsA("BasePart")
		then ground.CFrame
		elseif plot then plot:GetPivot()
		else CFrame.new(0, 0, 0)

	if focusKind == "bundaran" then
		local lookAt = Vector3.new(0, 4.5, 0)
		local fromPos = Vector3.new(-32, 24, -42)
		local toPos = Vector3.new(-16, 18, -38)
		return CFrame.lookAt(fromPos, lookAt), CFrame.lookAt(toPos, lookAt)
	elseif focusKind == "plot_facade" then
		local facadeTarget = groundCF:PointToWorldSpace(Vector3.new(0, 6.5, -6))
		local fromPos = groundCF:PointToWorldSpace(Vector3.new(-18, 13, -38))
		local toPos = groundCF:PointToWorldSpace(Vector3.new(-6, 9.5, -28))
		return CFrame.lookAt(fromPos, facadeTarget), CFrame.lookAt(toPos, facadeTarget)
	else
		local visitorPos = player:GetAttribute("OpeningVisitor")
		local target = if typeof(visitorPos) == "Vector3"
			then visitorPos + Vector3.new(0, 1.5, 0)
			else groundCF:PointToWorldSpace(Vector3.new(-6, 4.5, -20))
		local fromPos = groundCF:PointToWorldSpace(Vector3.new(12, 10, -34))
		local toPos = groundCF:PointToWorldSpace(Vector3.new(4, 7.5, -26))
		return CFrame.lookAt(fromPos, target), CFrame.lookAt(toPos, target)
	end
end

local function playPrologCinematic(isReplay: boolean)
	if isInCashierView() then
		if not isReplay then
			fireStoryAction("finish_intro")
		end
		return
	end
	if StoryUI.isCinematicVisible() then
		return
	end

	releaseStoryCamera()
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	cineStopRequested = false
	cameraActive = true
	cameraToken += 1
	local myToken = cameraToken
	player:SetAttribute("StoryCinematicActive", true)

	local cam = Workspace.CurrentCamera
	if cam then
		savedCamType = normalizeGameplayCameraType(cam.CameraType)
		savedCamFov = if cam.FieldOfView >= 55 and cam.FieldOfView <= 90 then cam.FieldOfView else 70
		savedCamCF = cam.CFrame
	end

	local calm = isReducedMotion()
	local shots = StoryConfig.Prolog.shots
	local currentStartCF = CFrame.identity
	local currentEndCF = CFrame.identity
	local currentFov = 42
	local shotStartAt = os.clock()
	local shotDur = 4.0

	if not calm and cam then
		RunService:BindToRenderStep(CINE_BIND, Enum.RenderPriority.Camera.Value + 10, function()
			if not cameraActive or myToken ~= cameraToken or isInCashierView() then
				releaseStoryCamera()
				return
			end
			local c = Workspace.CurrentCamera
			if not c then
				return
			end
			local alpha = math.clamp((os.clock() - shotStartAt) / math.max(0.2, shotDur), 0, 1)
			local smooth = alpha * alpha * (3 - 2 * alpha)
			c.CameraType = Enum.CameraType.Scriptable
			c.CFrame = currentStartCF:Lerp(currentEndCF, smooth)
			c.FieldOfView = currentFov
		end)
	end

	task.spawn(function()
		for idx, shot in ipairs(shots) do
			if cineStopRequested or myToken ~= cameraToken then
				break
			end
			local sCF, eCF = resolvePrologShotCamera(shot.focusKind)
			currentStartCF = sCF
			currentEndCF = if calm then sCF else eCF
			currentFov = shot.fov
			shotStartAt = os.clock()
			shotDur = shot.duration

			if idx == 1 then
				StoryUI.showCinematic(StoryConfig.Prolog.title, shot.speaker, shot.caption)
			else
				StoryUI.updateCinematicCaption(shot.speaker, shot.caption)
			end

			local deadline = os.clock() + shot.duration
			while os.clock() < deadline do
				if cineStopRequested or myToken ~= cameraToken then
					break
				end
				task.wait(0.08)
			end
		end

		StoryUI.hideCinematic()
		releaseStoryCamera()
		if not isReplay then
			fireStoryAction("finish_intro")
			if onIntroFinishedCallback then
				pcall(onIntroFinishedCallback)
			end
		end
	end)
end

-- ============================================================================
-- PENANDA MISI DUNIA MODEL GTA (3D Blip + Ground Corona + Light Pillar)
-- ============================================================================
local function ensureBlipsFolder(): Folder
	if blipsFolder and blipsFolder.Parent then
		return blipsFolder
	end
	local old = Workspace:FindFirstChild("StoryBlips")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "StoryBlips"
	f.Parent = Workspace
	blipsFolder = f
	return f
end

local function clearAllBlips()
	for _, entry in pairs(activeBlips) do
		if entry.anchor.Parent then
			entry.anchor:Destroy()
		end
		if entry.ring.Parent then
			entry.ring:Destroy()
		end
		if entry.beam.Parent then
			entry.beam:Destroy()
		end
	end
	table.clear(activeBlips)
end

local function createBlip(
	key: string,
	worldPos: Vector3,
	tagText: string,
	subText: string,
	color: Color3,
	isTracked: boolean
): BlipEntry
	local root = ensureBlipsFolder()

	local anchor = Instance.new("Part")
	anchor.Name = "BlipAnchor_" .. key
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Position = worldPos + Vector3.new(0, 7.6, 0)
	anchor.Parent = root

	-- Cincin lantai gaya corona GTA (ringan, 0 fisika, bebas z-fighting di +0.08)
	local ring = Instance.new("Part")
	ring.Name = "BlipCorona_" .. key
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.14, 5.4, 5.4)
	ring.CFrame = CFrame.new(worldPos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = if isTracked then 0.42 else 0.62
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = root

	-- Sorotan tipis vertikal agar mudah dilihat dari ujung jalan kampung
	local beam = Instance.new("Part")
	beam.Name = "BlipPillar_" .. key
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(if isTracked then 24 else 14, if isTracked then 0.55 else 0.35, if isTracked then 0.55 else 0.35)
	beam.CFrame = CFrame.new(worldPos + Vector3.new(0, if isTracked then 12 else 7, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Transparency = if isTracked then 0.72 else 0.84
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Parent = root

	local bb = Instance.new("BillboardGui")
	bb.Name = "StoryBlipGui"
	bb.Adornee = anchor
	bb.Size = UDim2.fromOffset(146, 54)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 1.4, 0)
	bb.AlwaysOnTop = isTracked
	bb.LightInfluence = 0
	bb.MaxDistance = if isTracked then 460 else 280
	bb.Active = false
	bb.Parent = anchor

	local container = Instance.new("Frame")
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.Parent = bb

	local badge = Instance.new("Frame")
	badge.Name = "IconCircle"
	badge.Size = UDim2.fromOffset(32, 32)
	badge.Position = UDim2.new(0.5, 0, 0, 0)
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.BackgroundColor3 = color
	badge.BorderSizePixel = 0
	badge.Parent = container
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = badge
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromHex("133C33")
	s.Thickness = 2
	s.Parent = badge

	local tagLbl = Instance.new("TextLabel")
	tagLbl.Name = "Tag"
	tagLbl.Size = UDim2.fromScale(1, 1)
	tagLbl.BackgroundTransparency = 1
	tagLbl.Font = Enum.Font.BuilderSansExtraBold
	tagLbl.TextSize = 14
	tagLbl.TextColor3 = Color3.fromHex("133C33")
	tagLbl.Text = tagText
	tagLbl.AutoLocalize = false
	tagLbl.Parent = badge

	local pill = Instance.new("Frame")
	pill.Name = "SubPill"
	pill.Size = UDim2.new(1, 0, 0, 20)
	pill.Position = UDim2.fromOffset(0, 34)
	pill.BackgroundColor3 = Color3.fromHex("102F2A")
	pill.BackgroundTransparency = 0.12
	pill.BorderSizePixel = 0
	pill.Parent = container
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 6)
	pc.Parent = pill
	local ps = Instance.new("UIStroke")
	ps.Color = color
	ps.Thickness = 1.4
	ps.Parent = pill

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "SubLabel"
	subLbl.Size = UDim2.new(1, -8, 1, 0)
	subLbl.Position = UDim2.fromOffset(4, 0)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.BuilderSansBold
	subLbl.TextSize = 13
	subLbl.TextColor3 = Color3.fromHex("FFFDF1")
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.Text = subText
	subLbl.AutoLocalize = false
	subLbl.Parent = pill

	local entry: BlipEntry = {
		key = key,
		anchor = anchor,
		ring = ring,
		beam = beam,
		billboard = bb,
		tagLbl = tagLbl,
		subLbl = subLbl,
		basePos = worldPos,
		isTracked = isTracked,
	}
	activeBlips[key] = entry
	return entry
end

local function updateNpcPromptLabels()
	local mapFolder = Workspace:FindFirstChild("Map")
	local qFolder = if mapFolder then mapFolder:FindFirstChild("QuestNPCs") else nil
	if not qFolder then
		return
	end

	local activeStep = if storyState.activeMissionId ~= ""
		then StoryConfig.getStep(storyState.activeMissionId, storyState.activeStepIndex)
		else nil

	local availGivers: { [string]: boolean } = {}
	for _, mId in ipairs(storyState.availableMissionIds) do
		local m = StoryConfig.getMission(mId)
		if m then
			availGivers[m.giverNpcId] = true
		end
	end

	for _, npcId in ipairs(StoryConfig.NpcOrder) do
		local model = qFolder:FindFirstChild(npcId)
		local pp = if model then model:FindFirstChild("PromptPart") else nil
		local qp = if pp then pp:FindFirstChild("QuestPrompt") else nil
		if qp and qp:IsA("ProximityPrompt") then
			if activeStep and activeStep.kind == "talk_npc" and activeStep.targetNpcId == npcId then
				qp.ActionText = "Lanjut Misi"
			elseif storyState.prologueDone and availGivers[npcId] then
				qp.ActionText = "Mulai Misi"
			else
				qp.ActionText = "Ngobrol"
			end
		end
	end
end

local function rebuildWorldBlips()
	clearAllBlips()
	updateNpcPromptLabels()

	if not storyState.prologueDone then
		StoryUI.setTrackerInfo("PROLOG", "Ikuti langkah buka loket", "", Color3.fromRGB(255, 207, 56), false)
		return
	end

	-- Kasus 1: Ada misi Bab 1 aktif -> tampilkan 1 blip tujuan aktif
	if storyState.activeMissionId ~= "" then
		local m = StoryConfig.getMission(storyState.activeMissionId)
		local st = if m then m.steps[storyState.activeStepIndex] else nil
		if m and st then
			local targetPos: Vector3? = nil
			local tag = m.blipTag
			local label = st.blipLabel or m.title
			if st.waypoint == "npc" and st.targetNpcId then
				local p = getNpcLivePos(st.targetNpcId)
				local spec = StoryConfig.getNpc(st.targetNpcId)
				targetPos = p
				if spec then
					tag = spec.shortTag
				end
			elseif st.waypoint == "own_plot" then
				targetPos = getOwnPlotWaypointPos()
				tag = "LK"
			end

			if targetPos then
				createBlip("active_" .. st.id, targetPos, tag, label, m.blipColor, true)
			end
			local progSuffix = if st.targetCount and st.targetCount > 1
				then string.format(" (%d/%d)", storyState.stepProgress, st.targetCount)
				else ""
			StoryUI.setTrackerInfo("MISI " .. m.code, st.shortObjective .. progSuffix, "", m.blipColor, true)
			return
		end
	end

	-- Kasus 2: Bebas (belum ambil misi) -> tampilkan blip GTA di NPC pemberi misi yang tersedia
	if #storyState.availableMissionIds > 0 then
		local pinnedId = storyState.trackedMissionId
		if pinnedId == "" then
			pinnedId = storyState.availableMissionIds[1]
		end
		local pinnedMission = StoryConfig.getMission(pinnedId) or StoryConfig.getMission(storyState.availableMissionIds[1])
		for _, mId in ipairs(storyState.availableMissionIds) do
			local m = StoryConfig.getMission(mId)
			if m then
				local npcSpec = StoryConfig.getNpc(m.giverNpcId)
				local pos = getNpcLivePos(m.giverNpcId)
				local isPin = (pinnedMission ~= nil and m.id == pinnedMission.id)
				createBlip("giver_" .. m.id, pos, m.blipTag, if npcSpec then npcSpec.displayName else m.title, m.blipColor, isPin)
			end
		end
		if pinnedMission then
			local npcSpec = StoryConfig.getNpc(pinnedMission.giverNpcId)
			local goalShort = "Temui " .. (if npcSpec then npcSpec.displayName else "Warga")
			StoryUI.setTrackerInfo(
				"BAB " .. tostring(pinnedMission.chapter) .. " • " .. pinnedMission.code,
				goalShort,
				"",
				pinnedMission.blipColor,
				true
			)
			return
		end
	end

	-- Kasus 3: Seluruh Musim 1 (Bab 1-3) sudah selesai -> tampilkan penanda cliffhanger menuju Bab 4 (bukan "Tamat")
	if storyState.season1Complete then
		StoryUI.setTrackerInfo(
			StoryConfig.SEASON_CLIFFHANGER_TRACKER_TAG,
			StoryConfig.SEASON_CLIFFHANGER_TRACKER_GOAL,
			"",
			Color3.fromRGB(246, 188, 52),
			true
		)
	else
		StoryUI.setTrackerInfo("CERITA", "Catatan Kampung", "", Color3.fromRGB(246, 188, 52), true)
	end
end

-- ============================================================================
-- KOSMETIK 3D LOKAL KENANG-KENANGAN DI LOKET PEMAIN (0 dampak ekonomi/fisika)
-- ============================================================================
local function clearKeepsakes()
	if keepsakeFolder then
		keepsakeFolder:Destroy()
		keepsakeFolder = nil
	end
	keepsakePlotIndex = nil
	lastCosmeticSig = ""
end

local function makeKeepsakePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function rebuildLoketKeepsakes()
	local plotIdx = ClientState.getMyPlotIndex()
	local plot = getMyPlotModel()
	if not plotIdx or not plot then
		clearKeepsakes()
		return
	end
	local cos = storyState.unlockedCosmetics or {}
	local sig = tostring(plotIdx)
		.. "|" .. tostring(cos.cangkir_bu_tini == true)
		.. "|" .. tostring(cos.stiker_anti_kasbon == true)
		.. "|" .. tostring(cos.piagam_rw02 == true)
		.. "|" .. tostring(cos.map_arsip_bank == true)
		.. "|" .. tostring(cos.lampu_meja_kuningan == true)
		.. "|" .. tostring(cos.plakat_nama_baik_paman == true)
		.. "|" .. tostring(cos.kotak_kunci_rk02 == true)
	if sig == lastCosmeticSig and keepsakeFolder and keepsakeFolder.Parent == plot then
		return
	end
	clearKeepsakes()
	lastCosmeticSig = sig
	keepsakePlotIndex = plotIdx

	local hasAnyCosmetic = cos.cangkir_bu_tini
		or cos.stiker_anti_kasbon
		or cos.piagam_rw02
		or cos.map_arsip_bank
		or cos.lampu_meja_kuningan
		or cos.plakat_nama_baik_paman
		or cos.kotak_kunci_rk02
	if not hasAnyCosmetic then
		return
	end

	local ground = plot:FindFirstChild("PlotGround")
	local cf = if ground and ground:IsA("BasePart") then ground.CFrame else plot:GetPivot()

	-- Basis lokal meja Counter_1 yang konsisten di ke-6 plot radial (selaras CashierView)
	local counters = plot:FindFirstChild("Counters")
	local counter1 = if counters then counters:FindFirstChild("Counter_1") else nil
	local empSpot = if counter1 then counter1:FindFirstChild("EmployeeSpot") else nil
	local custSpot = if counter1 then counter1:FindFirstChild("CustomerSpot") else nil
	local printerAnchor = if counter1 then counter1:FindFirstChild("PrinterAnchor") else nil
	local interactPart = if counter1 then counter1:FindFirstChild("InteractPart") else nil

	local deskBasis: CFrame? = nil
	if empSpot and empSpot:IsA("BasePart") and custSpot and custSpot:IsA("BasePart")
		and printerAnchor and printerAnchor:IsA("BasePart") and interactPart and interactPart:IsA("BasePart") then
		local front = ((custSpot.Position - empSpot.Position) * Vector3.new(1, 0, 1)).Unit
		local origin = Vector3.new(interactPart.Position.X, printerAnchor.Position.Y + 0.012, interactPart.Position.Z)
		deskBasis = CFrame.lookAt(origin, origin + front)
	end

	local folder = Instance.new("Folder")
	folder.Name = "KenangKenanganCerita"
	folder.Parent = plot
	keepsakeFolder = folder

	-- 1. Cangkir Kopi Bu Tini & Buku Catatan Paman (di sudut kanan kasir / kiri antrean, bebas PC/Laci/Printer)
	if cos.cangkir_bu_tini then
		local baseSpot = if deskBasis
			then deskBasis * CFrame.new(3.65, 0.02, -0.35)
			else cf * CFrame.new(-8.5, 3.6, -2.5)

		-- Buku Catatan Paman Hendra
		makeKeepsakePart(folder, "BukuPaman", Vector3.new(1.15, 0.14, 0.85), baseSpot * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, math.rad(12), 0), Color3.fromRGB(46, 98, 76), Enum.Material.Fabric)
		makeKeepsakePart(folder, "KertasBukuPaman", Vector3.new(1.06, 0.10, 0.78), baseSpot * CFrame.new(0.03, 0.07, 0) * CFrame.Angles(0, math.rad(12), 0), Color3.fromRGB(252, 245, 224), Enum.Material.SmoothPlastic)
		-- Cangkir Kopi keramik krem + lepek
		makeKeepsakePart(folder, "LepekKopi", Vector3.new(0.08, 0.78, 0.78), baseSpot * CFrame.new(0.85, 0.04, -0.15) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(246, 242, 232), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeKeepsakePart(folder, "CangkirKopi", Vector3.new(0.54, 0.48, 0.48), baseSpot * CFrame.new(0.85, 0.31, -0.15) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(250, 246, 236), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeKeepsakePart(folder, "IsiKopi", Vector3.new(0.08, 0.40, 0.40), baseSpot * CFrame.new(0.85, 0.54, -0.15) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(72, 42, 22), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end

	-- 2. Stiker "DILARANG KASBON" menempel rata di sisi depan meja kasir menghadap antrean warga (raycast flush)
	if cos.stiker_anti_kasbon then
		local stickerCf = if deskBasis
			then deskBasis * CFrame.new(-2.8, -1.1, -2.06)
			else cf * CFrame.new(-15.2, 2.6, -5.2)
		if deskBasis then
			local frontDir = deskBasis.LookVector
			local rayStart = deskBasis:PointToWorldSpace(Vector3.new(-2.8, -1.1, -4.5))
			local rParams = RaycastParams.new()
			rParams.FilterType = Enum.RaycastFilterType.Include
			rParams.FilterDescendantsInstances = { plot }
			local hit = Workspace:Raycast(rayStart, -frontDir * 5.0, rParams)
			if hit and hit.Instance and not hit.Instance:IsDescendantOf(folder) then
				local pPos = hit.Position + frontDir * 0.05
				stickerCf = CFrame.lookAt(pPos, pPos + frontDir)
			end
		end
		local sticker = makeKeepsakePart(
			folder,
			"StikerAntiKasbon",
			Vector3.new(2.2, 1.25, 0.08),
			stickerCf,
			Color3.fromRGB(186, 48, 36),
			Enum.Material.SmoothPlastic
		)
		local sg = Instance.new("SurfaceGui")
		sg.Name = "StikerGui"
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(320, 190)
		sg.LightInfluence = 0.25
		sg.Parent = sticker

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(255, 248, 224)
		bg.BorderSizePixel = 0
		bg.Parent = sg
		Theme.addStroke(bg, Color3.fromRGB(186, 48, 36), 10)

		local top = Instance.new("TextLabel")
		top.Size = UDim2.new(0.92, 0, 0.48, 0)
		top.Position = UDim2.new(0.04, 0, 0.08, 0)
		top.BackgroundTransparency = 1
		top.Font = Enum.Font.GothamBlack
		top.TextScaled = true
		top.TextColor3 = Color3.fromRGB(186, 48, 36)
		top.Text = "DILARANG KASBON!"
		top.AutoLocalize = false
		top.Parent = bg

		local bot = Instance.new("TextLabel")
		bot.Size = UDim2.new(0.92, 0, 0.34, 0)
		bot.Position = UDim2.new(0.04, 0, 0.58, 0)
		bot.BackgroundTransparency = 1
		bot.Font = Enum.Font.GothamBold
		bot.TextScaled = true
		bot.TextColor3 = Color3.fromRGB(24, 58, 48)
		bot.Text = "LOKET JUJUR RW 02 • TUNAI / QRIS"
		bot.AutoLocalize = false
		bot.Parent = bg
	end

	-- 3. Piagam Apresiasi RW 02 berbingkai kayu-emas menempel rata pada dinding belakang kanan-atas (di atas kotak MCB, sebelah jam & PosterLayananResmi)
	if cos.piagam_rw02 then
		local posterPart = plot:FindFirstChild("PosterLayananResmi", true)
		local plaqueCf: CFrame
		if posterPart and posterPart:IsA("BasePart") and deskBasis then
			local frontDir = deskBasis.LookVector
			local viewerRight = -deskBasis.RightVector
			local posterW = math.max(posterPart.Size.X, posterPart.Size.Z)
			local plaquePos = posterPart.Position + viewerRight * (posterW * 0.5 + 2.45) + Vector3.new(0, 1.35, 0) + frontDir * 0.08
			plaqueCf = CFrame.lookAt(plaquePos, plaquePos + frontDir)
		elseif posterPart and posterPart:IsA("BasePart") then
			plaqueCf = posterPart.CFrame * CFrame.new(posterPart.Size.X * 0.5 + 2.4, 1.35, -0.04)
		else
			plaqueCf = cf * CFrame.new(-3.2, 8.2, 12.15)
		end
		makeKeepsakePart(folder, "BingkaiPiagamRW02", Vector3.new(3.7, 2.7, 0.14), plaqueCf, Color3.fromRGB(122, 74, 34), Enum.Material.Wood)
		local face = makeKeepsakePart(folder, "IsiPiagamRW02", Vector3.new(3.3, 2.3, 0.08), plaqueCf * CFrame.new(0, 0, -0.07), Color3.fromRGB(255, 248, 220), Enum.Material.SmoothPlastic)

		local sg = Instance.new("SurfaceGui")
		sg.Name = "PiagamGui"
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(440, 300)
		sg.LightInfluence = 0.25
		sg.Parent = face

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(255, 249, 224)
		bg.BorderSizePixel = 0
		bg.Parent = sg
		Theme.addStroke(bg, Color3.fromRGB(218, 168, 42), 10)

		local h = Instance.new("TextLabel")
		h.Size = UDim2.new(0.92, 0, 0.24, 0)
		h.Position = UDim2.new(0.04, 0, 0.10, 0)
		h.BackgroundTransparency = 1
		h.Font = Enum.Font.GothamBlack
		h.TextScaled = true
		h.TextColor3 = Color3.fromRGB(8, 108, 76)
		h.Text = "PIAGAM PENGHARGAAN RW 02"
		h.AutoLocalize = false
		h.Parent = bg

		local m = Instance.new("TextLabel")
		m.Size = UDim2.new(0.90, 0, 0.28, 0)
		m.Position = UDim2.new(0.05, 0, 0.39, 0)
		m.BackgroundTransparency = 1
		m.Font = Enum.Font.GothamBlack
		m.TextScaled = true
		m.TextColor3 = Color3.fromRGB(142, 86, 12)
		m.Text = "LOKET ANDALAN WARGA"
		m.AutoLocalize = false
		m.Parent = bg

		local f = Instance.new("TextLabel")
		f.Size = UDim2.new(0.90, 0, 0.20, 0)
		f.Position = UDim2.new(0.05, 0, 0.72, 0)
		f.BackgroundTransparency = 1
		f.Font = Enum.Font.GothamBold
		f.TextScaled = true
		f.TextColor3 = Color3.fromRGB(36, 56, 50)
		f.Text = "Kampung Harapan • Penerus Kios Paman Hendra"
		f.AutoLocalize = false
		f.Parent = bg
	end

	-- 4. Map Arsip Hijau Bank (Bab 2 Misi 2.1: map resmi 14 resi lansia di sisi kanan meja dekat Buku Paman)
	if cos.map_arsip_bank then
		local folderSpot = if deskBasis
			then deskBasis * CFrame.new(3.52, 0.02, 0.56)
			else cf * CFrame.new(-8.4, 3.6, -1.7)
		makeKeepsakePart(
			folder,
			"MapArsipBank",
			Vector3.new(1.22, 0.10, 0.92),
			folderSpot * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, math.rad(-8), 0),
			Color3.fromRGB(28, 128, 86),
			Enum.Material.SmoothPlastic
		)
		local pita = makeKeepsakePart(
			folder,
			"LabelMapArsipBank",
			Vector3.new(0.84, 0.03, 0.34),
			folderSpot * CFrame.new(0, 0.11, -0.06) * CFrame.Angles(0, math.rad(-8), 0),
			Color3.fromRGB(252, 248, 232),
			Enum.Material.SmoothPlastic
		)
		local sg = Instance.new("SurfaceGui")
		sg.Name = "MapArsipGui"
		sg.Face = Enum.NormalId.Top
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(220, 90)
		sg.LightInfluence = 0.25
		sg.Parent = pita
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(16, 76, 52)
		lbl.Text = "ARSIP BANK • 14 RESI"
		lbl.AutoLocalize = false
		lbl.Parent = sg
	end

	-- 5. Lampu Kerja Kuningan Paman Hendra (Bab 2 Misi 2.3: sudut belakang-kiri meja kasir agar sudut depan-kiri bebas untuk BukuPanduanLoket & BerkasMeja)
	if cos.lampu_meja_kuningan then
		local lampSpot = if deskBasis
			then deskBasis * CFrame.new(-3.72, 0.02, 0.64)
			else cf * CFrame.new(-14.6, 3.6, -1.9)
		makeKeepsakePart(
			folder,
			"AlasLampuKuningan",
			Vector3.new(0.12, 0.72, 0.72),
			lampSpot * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(204, 158, 52),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		makeKeepsakePart(
			folder,
			"TiangLampuKuningan",
			Vector3.new(1.18, 0.11, 0.11),
			lampSpot * CFrame.new(0, 0.68, 0.08) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(214, 168, 58),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		makeKeepsakePart(
			folder,
			"KapLampuKuningan",
			Vector3.new(0.86, 0.32, 0.52),
			lampSpot * CFrame.new(0, 1.24, -0.06) * CFrame.Angles(math.rad(16), 0, 0),
			Color3.fromRGB(32, 118, 78),
			Enum.Material.Glass
		)
		local bulb = makeKeepsakePart(
			folder,
			"BohlamLampuKuningan",
			Vector3.new(0.22, 0.22, 0.22),
			lampSpot * CFrame.new(0, 1.12, -0.06),
			Color3.fromRGB(255, 226, 146),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		local plLight = Instance.new("PointLight")
		plLight.Color = Color3.fromRGB(255, 218, 142)
		plLight.Brightness = 0.55
		plLight.Range = 5.5
		plLight.Shadows = false
		plLight.Parent = bulb
	end

	-- 6. Plakat Kayu "Kios Jujur Paman Hendra" (Bab 3 Misi 3.1: menempel di dinding belakang tepat di atas PosterLayananResmi)
	if cos.plakat_nama_baik_paman then
		local posterPart = plot:FindFirstChild("PosterLayananResmi", true)
		local honorCf: CFrame
		if posterPart and posterPart:IsA("BasePart") and deskBasis then
			local frontDir = deskBasis.LookVector
			local viewerRight = -deskBasis.RightVector
			local posterH = posterPart.Size.Y
			local honorPos = posterPart.Position - viewerRight * 0.25 + Vector3.new(0, posterH * 0.5 + 1.22, 0) + frontDir * 0.08
			honorCf = CFrame.lookAt(honorPos, honorPos + frontDir)
		elseif posterPart and posterPart:IsA("BasePart") then
			honorCf = posterPart.CFrame * CFrame.new(-0.25, posterPart.Size.Y * 0.5 + 1.22, -0.04)
		else
			honorCf = cf * CFrame.new(-7.0, 9.4, 12.15)
		end
		makeKeepsakePart(
			folder,
			"PlakatNamaBaikPaman",
			Vector3.new(3.5, 1.65, 0.14),
			honorCf,
			Color3.fromRGB(96, 56, 26),
			Enum.Material.Wood
		)
		local honorFace = makeKeepsakePart(
			folder,
			"IsiPlakatPaman",
			Vector3.new(3.18, 1.34, 0.08),
			honorCf * CFrame.new(0, 0, -0.07),
			Color3.fromRGB(246, 224, 168),
			Enum.Material.SmoothPlastic
		)
		local sg = Instance.new("SurfaceGui")
		sg.Name = "PlakatPamanGui"
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(440, 190)
		sg.LightInfluence = 0.25
		sg.Parent = honorFace

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(252, 238, 196)
		bg.BorderSizePixel = 0
		bg.Parent = sg
		Theme.addStroke(bg, Color3.fromRGB(132, 78, 22), 8)

		local t1 = Instance.new("TextLabel")
		t1.Size = UDim2.new(0.92, 0, 0.44, 0)
		t1.Position = UDim2.new(0.04, 0, 0.10, 0)
		t1.BackgroundTransparency = 1
		t1.Font = Enum.Font.GothamBlack
		t1.TextScaled = true
		t1.TextColor3 = Color3.fromRGB(92, 48, 14)
		t1.Text = "KIOS JUJUR PAMAN HENDRA"
		t1.AutoLocalize = false
		t1.Parent = bg

		local t2 = Instance.new("TextLabel")
		t2.Size = UDim2.new(0.90, 0, 0.30, 0)
		t2.Position = UDim2.new(0.05, 0, 0.58, 0)
		t2.BackgroundTransparency = 1
		t2.Font = Enum.Font.GothamBold
		t2.TextScaled = true
		t2.TextColor3 = Color3.fromRGB(18, 88, 62)
		t2.Text = "AMANAH WARGA MUSHOLLA & RW 02"
		t2.AutoLocalize = false
		t2.Parent = bg
	end

	-- 7. Kotak Kunci Kuningan RK-02 & Amplop Tantangan Pak Surya (Bab 3 Cliffhanger Misi 3.3: di sisi belakang-kanan meja dekat Map Arsip agar tidak bertumpuk dengan BukuPanduanLoket)
	if cos.kotak_kunci_rk02 then
		local boxSpot = if deskBasis
			then deskBasis * CFrame.new(2.38, 0.02, 0.56)
			else cf * CFrame.new(-9.6, 3.6, -1.7)
		makeKeepsakePart(
			folder,
			"KotakKunciRK02",
			Vector3.new(0.92, 0.22, 0.68),
			boxSpot * CFrame.new(0, 0.11, 0) * CFrame.Angles(0, math.rad(-14), 0),
			Color3.fromRGB(84, 46, 24),
			Enum.Material.Wood
		)
		makeKeepsakePart(
			folder,
			"KunciKuninganRK02",
			Vector3.new(0.56, 0.06, 0.16),
			boxSpot * CFrame.new(0.04, 0.25, -0.02) * CFrame.Angles(0, math.rad(22), 0),
			Color3.fromRGB(232, 186, 56),
			Enum.Material.Metal
		)
		local env = makeKeepsakePart(
			folder,
			"AmplopTanpaPerangko",
			Vector3.new(0.96, 0.04, 0.58),
			boxSpot * CFrame.new(0.76, 0.03, 0.06) * CFrame.Angles(0, math.rad(11), 0),
			Color3.fromRGB(208, 172, 122),
			Enum.Material.SmoothPlastic
		)
		local sg = Instance.new("SurfaceGui")
		sg.Name = "AmplopRK02Gui"
		sg.Face = Enum.NormalId.Top
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(220, 120)
		sg.LightInfluence = 0.25
		sg.Parent = env
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(78, 34, 16)
		lbl.Text = "RK-02 • TERTANDA: S."
		lbl.AutoLocalize = false
		lbl.Parent = sg
	end
end

-- ============================================================================
-- PENANGANAN EVENT DARI SERVER (StorySync) & INTERAKSI QUESTPROMPT
-- ============================================================================
local function handleStoryEvent(ev: { kind: string, data: { [string]: any }? })
	local kind = ev.kind
	local data = ev.data or {}

	if kind == "play_intro" then
		-- Beri jeda singkat agar framing spawn awal & atribut OpeningTarget siap
		task.delay(0.55, function()
			if not introPlayedThisSession and not storyState.introSeen and not storyState.prologueDone then
				introPlayedThisSession = true
				playPrologCinematic(false)
			end
		end)
	elseif kind == "dialogue" then
		local lines = data.lines
		if typeof(lines) == "table" and #lines > 0 then
			local npcId = if typeof(data.npcId) == "string" then data.npcId else nil
			if npcId then
				dialogNpcPos = getNpcLivePos(npcId)
				focusCameraOnNpc(npcId)
			end
			StoryUI.openDialogue(lines, npcId, data.allowQuestModal == true, function()
				dialogNpcPos = nil
				releaseStoryCamera()
			end)
		end
	elseif kind == "mission_started" then
		local npcId = if typeof(data.npcId) == "string" then data.npcId else nil
		local lines = data.dialogue
		local code = tostring(data.code or "1.1")
		local title = tostring(data.title or "Misi Baru")
		local obj = tostring(data.objectiveText or "")
		local function showStartBanner()
			dialogNpcPos = nil
			releaseStoryCamera()
			AudioController.play("sfx_pc_ding")
			StoryUI.showBanner("MISI " .. code .. " DIMULAI", title, obj, 3.6, false)
		end
		if typeof(lines) == "table" and #lines > 0 then
			if npcId then
				dialogNpcPos = getNpcLivePos(npcId)
				focusCameraOnNpc(npcId)
			end
			StoryUI.openDialogue(lines, npcId, false, showStartBanner)
		else
			showStartBanner()
		end
	elseif kind == "step_updated" then
		local npcId = if typeof(data.npcId) == "string" then data.npcId else nil
		local lines = data.dialogue
		local obj = tostring(data.objectiveText or "")
		local function afterStepDialog()
			dialogNpcPos = nil
			releaseStoryCamera()
			if obj ~= "" then
				HUDController.showToast("info", "Tujuan baru: " .. obj)
			end
		end
		if typeof(lines) == "table" and #lines > 0 then
			if npcId then
				dialogNpcPos = getNpcLivePos(npcId)
				focusCameraOnNpc(npcId)
			end
			StoryUI.openDialogue(lines, npcId, false, afterStepDialog)
		else
			afterStepDialog()
		end
	elseif kind == "mission_completed" or kind == "chapter_completed" then
		local npcId = if typeof(data.npcId) == "string" then data.npcId else nil
		local lines = data.dialogue
		local bTitle = tostring(data.bannerTitle or "MISI SELESAI!")
		local bSub = tostring(data.bannerSub or "")
		local isFinale = kind == "chapter_completed"
		local isCliffhanger = data.isSeasonCliffhanger == true
		local completedChapterNum = tonumber(data.chapter) or storyState.chapter
		local hintText = if typeof(data.milestoneHintText) == "string" then data.milestoneHintText else nil
		local function showFinishBanner()
			dialogNpcPos = nil
			releaseStoryCamera()
			AudioController.play(if isFinale then "sfx_upgrade_buy" else "sfx_coin_reward")
			local eyebrow = if isCliffhanger
				then "AKHIR MUSIM 1"
				elseif isFinale then ("BAB " .. tostring(completedChapterNum) .. " SELESAI")
				else "CERITA KAMPUNG"
			StoryUI.showBanner(eyebrow, bTitle, bSub, if isCliffhanger then 8.0 elseif isFinale then 4.5 else 3.6, isFinale)
			if hintText and hintText ~= "" then
				task.delay(3.8, function()
					HUDController.showToast("info", hintText)
				end)
			end
		end
		if typeof(lines) == "table" and #lines > 0 then
			if npcId then
				dialogNpcPos = getNpcLivePos(npcId)
				focusCameraOnNpc(npcId)
			end
			StoryUI.openDialogue(lines, npcId, false, showFinishBanner)
		else
			showFinishBanner()
		end
	elseif kind == "prologue_completed" then
		AudioController.play("sfx_pc_ding")
		StoryUI.showBanner("PROLOG SELESAI", "Bab 1 Terbuka!", "Bebas jualan atau temui Bu Tini [BT] di Warung Kopi", 4.0, true)
	end
end

local function onStorySync(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	storyState = {
		introSeen = payload.introSeen == true,
		prologueDone = payload.prologueDone == true,
		chapter = tonumber(payload.chapter) or 1,
		activeMissionId = if typeof(payload.activeMissionId) == "string" then payload.activeMissionId else "",
		activeStepIndex = tonumber(payload.activeStepIndex) or 0,
		stepProgress = tonumber(payload.stepProgress) or 0,
		completedMissions = if typeof(payload.completedMissions) == "table" then payload.completedMissions else {},
		unlockedTitles = if typeof(payload.unlockedTitles) == "table" then payload.unlockedTitles else {},
		unlockedCosmetics = if typeof(payload.unlockedCosmetics) == "table" then payload.unlockedCosmetics else {},
		trackedMissionId = if typeof(payload.trackedMissionId) == "string" then payload.trackedMissionId else "",
		availableMissionIds = if typeof(payload.availableMissionIds) == "table" then payload.availableMissionIds else {},
		bab1Complete = payload.bab1Complete == true,
		bab2Complete = payload.bab2Complete == true,
		bab3Complete = payload.bab3Complete == true,
		season1Complete = payload.season1Complete == true,
	}

	StoryUI.updateState(storyState)
	rebuildWorldBlips()
	rebuildLoketKeepsakes()

	if typeof(payload.event) == "table" and typeof(payload.event.kind) == "string" then
		handleStoryEvent(payload.event)
	elseif not introPlayedThisSession and not storyState.introSeen and not storyState.prologueDone
		and (tonumber(player:GetAttribute("OpeningStep")) or 0) == 1 then
		introPlayedThisSession = true
		task.delay(0.55, function()
			if not storyState.introSeen and not storyState.prologueDone then
				playPrologCinematic(false)
			end
		end)
	end
end

-- Dipanggil oleh InteractionController / init.client saat pemain menekan QuestPrompt [E] pada QuestNPCs
function StoryController.handleQuestPrompt(prompt: ProximityPrompt?): boolean
	if not prompt then
		return false
	end
	local model = prompt.Parent and prompt.Parent.Parent
	if not model or not model:IsA("Model") then
		return false
	end
	local rawId = model:GetAttribute("QuestNpcId")
	local npcId = if typeof(rawId) == "string" and rawId ~= "" then rawId else model.Name
	if not StoryConfig.getNpc(npcId) then
		return false
	end
	fireStoryAction("interact_npc", npcId)
	return true
end

function StoryController.openJournal()
	StoryUI.openJournal()
end

function StoryController.isCameraOwned(): boolean
	return cameraActive
end

function StoryController.forceReleaseCamera()
	cineStopRequested = true
	StoryUI.hideCinematic()
	dialogNpcPos = nil
	releaseStoryCamera()
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
end

function StoryController.recoverStuckStep()
	if StoryUI.isDialogueOpen() then
		StoryUI.closeDialogue(false)
	end
	StoryController.forceReleaseCamera()
	fireStoryAction("recover_stuck_step")
end

function StoryController.closeAll()
	cineStopRequested = true
	StoryUI.hideCinematic()
	StoryUI.closeDialogue(false)
	StoryUI.closeJournal()
	dialogNpcPos = nil
	releaseStoryCamera()
end

function StoryController.getClientState(): StoryUI.StoryClientState
	return storyState
end

function StoryController.setOnIntroFinished(cb: (() -> ())?)
	onIntroFinishedCallback = cb
end

function StoryController.init(mainGui: ScreenGui)
	if started then
		return
	end
	started = true

	StoryUI.init(mainGui)
	StoryUI.setCallbacks({
		onSkipCinematic = function()
			cineStopRequested = true
		end,
		onDialogueFinished = function()
			dialogNpcPos = nil
			releaseStoryCamera()
		end,
		onOpenQuestModal = function()
			QuestModal.open("misi")
		end,
		onTrackMission = function(missionId: string)
			fireStoryAction("track_mission", missionId)
		end,
		onAbandonMission = function()
			fireStoryAction("abandon_mission")
		end,
		onRecoverStuck = function()
			StoryController.recoverStuckStep()
		end,
		onReplayProlog = function()
			playPrologCinematic(true)
		end,
	})

	local remotes = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 10)
	local syncName = (RemotesContract.ServerToClient :: any).StorySync or "StorySync"
	local syncRemote = if remotes then remotes:WaitForChild(syncName, 10) else nil
	if syncRemote and syncRemote:IsA("RemoteEvent") then
		syncRemote.OnClientEvent:Connect(onStorySync)
	end

	ClientState.onStateChanged(function()
		rebuildLoketKeepsakes()
		StoryUI.refreshTrackerVisibility()
	end)

	player.CharacterRemoving:Connect(function()
		StoryController.closeAll()
	end)

	-- Loop ringan 4 Hz: update jarak blip/tracker, denyut corona GTA, sembunyikan blip saat modal/kasir,
	-- serta auto-tutup dialog bila pemain menjauh > 18 stud dari NPC.
	task.spawn(function()
		while player.Parent do
			task.wait(0.25)
			StoryUI.refreshTrackerVisibility()
			local hrp = getLocalHRP()

			if dialogNpcPos and StoryUI.isDialogueOpen() and hrp then
				if (hrp.Position - dialogNpcPos).Magnitude > 18 then
					StoryUI.closeDialogue(true)
				end
			end

			local hideBlips = StoryUI.isCinematicVisible()
				or isInCashierView()
				or HUDController.isAnyModalOpen()
				or (tonumber(player:GetAttribute("OpeningStep")) or 0) > 0

			local pulse = 0.5 + 0.5 * math.sin(os.clock() * 3.4)
			local trackedDistText = ""
			local trackedAnchorPos: Vector3? = nil

			for _, entry in pairs(activeBlips) do
				-- Ikuti posisi live NPC kalau sudah ter-stream masuk
				if string.sub(entry.key, 1, 6) == "giver_" then
					local m = StoryConfig.getMission(string.sub(entry.key, 7))
					if m then
						entry.basePos = getNpcLivePos(m.giverNpcId)
					end
				elseif string.sub(entry.key, 1, 7) == "active_" then
					local st = StoryConfig.getStep(storyState.activeMissionId, storyState.activeStepIndex)
					if st and st.waypoint == "npc" and st.targetNpcId then
						entry.basePos = getNpcLivePos(st.targetNpcId)
					elseif st and st.waypoint == "own_plot" then
						entry.basePos = getOwnPlotWaypointPos() or entry.basePos
					end
				end

				entry.anchor.Position = entry.basePos + Vector3.new(0, 7.4 + pulse * 0.45, 0)
				entry.ring.CFrame = CFrame.new(entry.basePos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
				local ringDia = if entry.isTracked then (5.0 + pulse * 0.9) else 4.6
				entry.ring.Size = Vector3.new(0.14, ringDia, ringDia)
				entry.ring.Transparency = if hideBlips then 1 elseif entry.isTracked then (0.34 + (1 - pulse) * 0.22) else 0.62
				entry.beam.CFrame = CFrame.new(entry.basePos + Vector3.new(0, if entry.isTracked then 12 else 7, 0)) * CFrame.Angles(0, 0, math.rad(90))
				entry.beam.Transparency = if hideBlips then 1 elseif entry.isTracked then 0.72 else 0.85

				local nearHide = false
				if hrp then
					local distStuds = (hrp.Position - entry.basePos).Magnitude
					local meters = math.max(1, math.floor(distStuds * 0.3 + 0.5))
					if entry.isTracked then
						trackedDistText = tostring(meters) .. " m"
						trackedAnchorPos = entry.basePos
					end
					nearHide = distStuds < 7.5
				end
				entry.billboard.Enabled = not hideBlips and not nearHide
			end

			if trackedAnchorPos and trackedDistText ~= "" then
				-- Perbarui teks jarak langsung di pill pelacak kanan-atas tanpa membuat ulang objek
				local pg = player:FindFirstChild("PlayerGui")
				local hud = if pg then pg:FindFirstChild("PPOB_MainHUD") else nil
				local root = if hud then hud:FindFirstChild("HUDRoot") else nil
				local tr = if root then root:FindFirstChild("StoryTrackerBtn") else nil
				local distLbl = if tr then tr:FindFirstChild("StoryDist") else nil
				if distLbl and distLbl:IsA("TextLabel") and distLbl.Text ~= trackedDistText then
					distLbl.Text = trackedDistText
				end
			end

			updateNpcPromptLabels()
		end
	end)

	-- Bridge QA khusus Studio (tidak pernah aktif di server produksi)
	if RunService:IsStudio() then
		local pg = player:WaitForChild("PlayerGui")
		local old = pg:FindFirstChild("_StudioStoryClientBridge")
		if old then
			old:Destroy()
		end
		local cbf = Instance.new("BindableFunction")
		cbf.Name = "_StudioStoryClientBridge"
		cbf.OnInvoke = function(action: string, arg1: any): (any, any)
			if action == "getState" then
				local blipCount = 0
				for _ in pairs(activeBlips) do
					blipCount += 1
				end
				return {
					storyState = storyState,
					cinematicVisible = StoryUI.isCinematicVisible(),
					dialogueOpen = StoryUI.isDialogueOpen(),
					journalOpen = StoryUI.isJournalOpen(),
					blipCount = blipCount,
					keepsakesMounted = keepsakeFolder ~= nil and keepsakeFolder.Parent ~= nil,
				}, nil
			elseif action == "skipCinematic" then
				cineStopRequested = true
				return true, nil
			elseif action == "advanceDialogue" then
				if StoryUI.isDialogueOpen() then
					StoryUI.closeDialogue(true)
					return true, nil
				end
				return false, "no dialogue open"
			elseif action == "openJournal" then
				StoryUI.openJournal(arg1)
				return StoryUI.isJournalOpen(), nil
			elseif action == "closeJournal" then
				StoryUI.closeJournal()
				return true, nil
			elseif action == "replayProlog" then
				introPlayedThisSession = false
				playPrologCinematic(true)
				return true, nil
			elseif action == "interactNpc" and typeof(arg1) == "string" then
				fireStoryAction("interact_npc", arg1)
				return true, nil
			elseif action == "abandonMission" then
				fireStoryAction("abandon_mission")
				return true, nil
			elseif action == "recoverStuck" then
				StoryController.recoverStuckStep()
				return true, nil
			end
			return false, "unknown action: " .. tostring(action)
		end
		cbf.Parent = pg
	end

	-- Minta sinkronisasi awal state cerita dari server
	task.defer(function()
		fireStoryAction("request_sync")
	end)
end

return StoryController
