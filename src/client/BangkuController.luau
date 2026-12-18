--!strict
-- BangkuController.luau
-- Pengendali kursi & bangku universal sisi klien:
-- 1. Spatial Hash Grid 2D O(1) memantau semua Seat bertag "KampungSeat" (ikut StreamingEnabled, < 0.01 ms/scan di HP).
-- 2. Satu ProximityPrompt lokal terdekat ("Duduk") yang sopan (sembunyi saat duduk, modal buka, atau meja kasir ada pelanggan).
-- 3. Pill tombol "Berdiri" ramah jempol HP (>= 136x46 px, TextSize 16 >= 14px efektif) + dukungan lompat / Q / ButtonB.
-- 4. Transisi masuk-keluar duduk halus tanpa menduplikasi track sit bawaan R15 Animate (fallback otomatis untuk rig custom),
--    disertai raycast arah turun bebas meja (warung/teras/pos ronda).
-- 5. API sitCashier / standCashier untuk CashierView.luau dengan grace window replikasi SeatWeld.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local SeatsConfig = require(ReplicatedStorage.Shared.Config.Seats)

local AudioController = require(script.Parent.AudioController)
local ClientState = require(script.Parent.ClientState)
local HUDController = require(script.Parent.UI.HUDController)
local Theme = require(script.Parent.UI.Theme)

local BangkuController = {}

local R15_FALLBACK_SIT_ANIM_ID = "rbxassetid://2506281703"
local SCAN_INTERVAL_SEC = 0.18
local CASHIER_WELD_GRACE_SEC = 0.80

local localPlayer = Players.LocalPlayer
local started = false
local seatRemote: RemoteEvent? = nil

-- Spatial Hash Grid 2D: cellKey -> { [Seat]: true }
local spatialGrid: { [number]: { [Seat]: boolean } } = {}
local seatToCellKey: { [Seat]: number } = {}
local seatMoveConns: { [Seat]: RBXScriptConnection } = {}
local trackedSeatCount = 0

-- Prompt & UI Berdiri
local promptAnchor: Attachment? = nil
local sitPrompt: ProximityPrompt? = nil
local candidateSeat: Seat? = nil
local standGui: ScreenGui? = nil
local standBtn: TextButton? = nil

-- State duduk umum & kasir
local activeGeneralSeat: Seat? = nil
local standingInProgress = false
local activeTransitionId = 0

local cashierSessionActive = false
local cashierSeatTarget: Seat? = nil
local cashierGraceUntil = 0
local cashierWeldConfirmed = false
local cashierUnseatedCallback: (() -> ())? = nil
local cashierConns: { RBXScriptConnection } = {}

-- Fallback animasi hanya bila rig tidak memiliki Animate bawaan yang memutar pose Seated
local fallbackSitAnim: Animation? = nil
local fallbackTracksByAnimator: { [Animator]: AnimationTrack } = setmetatable({}, { __mode = "k" }) :: any
local activeFallbackTrack: AnimationTrack? = nil

-- Telemetri ringan untuk verifikasi biaya CPU HP di Studio
local lastScanCpuMs = 0.0
local avgScanCpuMs = 0.0
local lastNearbyChecked = 0

local function isCalmMotion(): boolean
	return GuiService.ReducedMotionEnabled or localPlayer:GetAttribute("KasirTanpaGerak") == true
end

local function flatUnit(v: Vector3, fallback: Vector3?): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude > 0.005 then
		return flat.Unit
	end
	return fallback or Vector3.new(0, 0, -1)
end

local function computeCellCoords(pos: Vector3): (number, number)
	local cs = SeatsConfig.SpatialCellSize
	return math.floor(pos.X / cs), math.floor(pos.Z / cs)
end

local function packCellKey(cx: number, cz: number): number
	-- Rentang koordinat peta +/-2048 stud -> aman dikemas dalam integer 32-bit
	return (cx + 4096) * 8192 + (cz + 4096)
end

local function registerSeatInGrid(seat: Seat)
	local oldKey = seatToCellKey[seat]
	local cx, cz = computeCellCoords(seat.Position)
	local newKey = packCellKey(cx, cz)
	if oldKey == newKey then
		return
	end
	if oldKey ~= nil then
		local oldBucket = spatialGrid[oldKey]
		if oldBucket then
			oldBucket[seat] = nil
			if next(oldBucket) == nil then
				spatialGrid[oldKey] = nil
			end
		end
	else
		trackedSeatCount += 1
	end

	local bucket = spatialGrid[newKey]
	if not bucket then
		bucket = {}
		spatialGrid[newKey] = bucket
	end
	bucket[seat] = true
	seatToCellKey[seat] = newKey
end

local function unregisterSeatFromGrid(seat: Seat)
	local oldKey = seatToCellKey[seat]
	if oldKey ~= nil then
		seatToCellKey[seat] = nil
		trackedSeatCount = math.max(0, trackedSeatCount - 1)
		local bucket = spatialGrid[oldKey]
		if bucket then
			bucket[seat] = nil
			if next(bucket) == nil then
				spatialGrid[oldKey] = nil
			end
		end
	end
	local moveConn = seatMoveConns[seat]
	if moveConn then
		moveConn:Disconnect()
		seatMoveConns[seat] = nil
	end
	if candidateSeat == seat then
		candidateSeat = nil
		if sitPrompt then
			sitPrompt.Enabled = false
		end
	end
end

local function onTaggedSeatAdded(inst: Instance)
	if not inst:IsA("Seat") then
		return
	end
	registerSeatInGrid(inst)
	if not seatMoveConns[inst] then
		seatMoveConns[inst] = inst:GetPropertyChangedSignal("CFrame"):Connect(function()
			if inst.Parent then
				registerSeatInGrid(inst)
			end
		end)
	end
end

local function getCharacterParts(): (Model?, Humanoid?, BasePart?)
	local char = localPlayer.Character
	if not char then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return nil, nil, nil
	end
	return char, hum, hrp
end

local function stopFallbackSitTrack()
	if activeFallbackTrack then
		if activeFallbackTrack.IsPlaying then
			activeFallbackTrack:Stop(0.18)
		end
		activeFallbackTrack = nil
	end
end

local function scheduleSitPoseFallbackCheck(hum: Humanoid, expectedSeat: Seat)
	task.delay(0.16, function()
		if not hum.Parent or hum.Health <= 0 then
			return
		end
		if not hum.Sit and hum.SeatPart ~= expectedSeat then
			return
		end
		local animator = hum:FindFirstChildOfClass("Animator")
		if not animator then
			return
		end
		-- Bila script Animate bawaan/custom sudah memutar track saat Seated, jangan putar track kedua (anti-kedip)
		local playing = animator:GetPlayingAnimationTracks()
		if #playing > 0 then
			return
		end

		if not fallbackSitAnim then
			local a = Instance.new("Animation")
			a.Name = "BangkuFallbackSit"
			a.AnimationId = R15_FALLBACK_SIT_ANIM_ID
			fallbackSitAnim = a
		end

		local track = fallbackTracksByAnimator[animator]
		if not track then
			local ok, loaded = pcall(function()
				return animator:LoadAnimation(fallbackSitAnim :: Animation)
			end)
			if ok and loaded then
				loaded.Priority = Enum.AnimationPriority.Movement
				loaded.Looped = true
				fallbackTracksByAnimator[animator] = loaded
				track = loaded
			end
		end
		if track and not track.IsPlaying then
			activeFallbackTrack = track
			track:Play(0.20)
		end
	end)
end

local function measureStandingHipHeight(char: Model, hum: Humanoid, hrp: BasePart): number
	if hum.HipHeight > 0.5 then
		return hum.HipHeight + hrp.Size.Y * 0.5
	end
	return math.clamp(hrp.Size.Y * 1.5, 2.5, 3.6)
end

-- Cari titik berdiri aman saat turun dari bangku agar tidak mendarat di atas meja warung/teras/catur
local function computeSafeStandCFrame(char: Model, hum: Humanoid, hrp: BasePart, seat: Seat?, isCashier: boolean): CFrame
	local standHip = measureStandingHipHeight(char, hum, hrp)
	if not seat then
		return hrp.CFrame
	end

	local seatPos = seat.Position
	local look = flatUnit(seat.CFrame.LookVector)
	local right = flatUnit(seat.CFrame.RightVector, Vector3.new(1, 0, 0))

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, seat }
	rayParams.RespectCanCollide = true

	-- Untuk kursi kasir, keluar ke arah belakang/samping area kerja (EmployeeSpot), bukan ke arah meja depan
	local dirs: { Vector3 } = if isCashier
		then { -look * 0.95, right * 1.25, -right * 1.25 }
		else {
			look * SeatsConfig.StandForwardStep,
			(look * 0.7 + right * 1.05),
			(look * 0.7 - right * 1.05),
			right * 1.35,
			-right * 1.35,
			-look * 1.25,
		}

	local chestOrigin = Vector3.new(seatPos.X, seatPos.Y + 0.85, seatPos.Z)
	local chosenXZ = Vector3.new(seatPos.X, 0, seatPos.Z) + dirs[1]

	for _, offset in ipairs(dirs) do
		local hit = Workspace:Raycast(chestOrigin, offset * 1.18, rayParams)
		if not hit then
			chosenXZ = Vector3.new(seatPos.X + offset.X, 0, seatPos.Z + offset.Z)
			break
		end
	end

	-- Raycast vertikal mencari permukaan lantai tempat kaki menapak
	local downOrigin = Vector3.new(chosenXZ.X, seatPos.Y + 2.6, chosenXZ.Z)
	local downHit = Workspace:Raycast(downOrigin, Vector3.new(0, -7.5, 0), rayParams)
	local floorY = if downHit then downHit.Position.Y else (seatPos.Y - 1.45)
	-- Cegah mendarat di atas permukaan meja yang lebih tinggi dari dudukan kursi
	if floorY > seatPos.Y + 0.35 then
		floorY = seatPos.Y - 1.45
	end

	local targetPos = Vector3.new(chosenXZ.X, floorY + standHip, chosenXZ.Z)
	return CFrame.lookAt(targetPos, targetPos + look)
end

local function tweenRootSmoothly(hrp: BasePart, goalCf: CFrame, duration: number, stopCondition: (() -> boolean)?)
	activeTransitionId += 1
	local myId = activeTransitionId
	if isCalmMotion() or duration <= 0.01 then
		hrp.CFrame = goalCf
		return
	end

	local startCf = hrp.CFrame
	local t0 = os.clock()
	task.spawn(function()
		while activeTransitionId == myId and hrp.Parent do
			if stopCondition and stopCondition() then
				break
			end
			local alpha = math.clamp((os.clock() - t0) / duration, 0, 1)
			local eased = 1 - (1 - alpha) * (1 - alpha) * (1 - alpha)
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = startCf:Lerp(goalCf, eased)
			if alpha >= 1 then
				break
			end
			RunService.PreRender:Wait()
		end
	end)
end

local function updateStandButtonLayout()
	if not standGui or not standBtn then
		return
	end
	local sz = standGui.AbsoluteSize
	local compact = sz.X > 0 and (sz.X < 970 or sz.Y < 510)
	-- Tepat di atas LeftDock (Toko/Misi: tinggi 48px di y=-14 pada compact, 60px di y=-14 pada desktop)
	standBtn.Position = UDim2.new(0.5, 0, 1, if compact then -72 else -86)
end

local function setStandButtonVisible(visible: boolean, seatLabel: string?)
	if not standBtn then
		return
	end
	updateStandButtonLayout()
	local allowVisible = visible
		and not cashierSessionActive
		and not HUDController.isAnyModalOpen()
		and localPlayer:GetAttribute("KasirTahap") == nil
	standBtn.Visible = allowVisible
	if visible and seatLabel and seatLabel ~= "" then
		standBtn.Text = "Berdiri"
	end
end

local function isExpansionWingVisibleInPlot(plot: Model, wingNum: number): boolean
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

local function isWaitingSeatUsedByCustomer(plotIndex: number, plot: Model, seat: Seat): boolean
	local nodeName = seat:GetAttribute("SeatNodeName")
	if typeof(nodeName) ~= "string" or nodeName == "" then
		return false
	end
	local seatNodes = plot:FindFirstChild("SeatNodes")
	local node = seatNodes and seatNodes:FindFirstChild(nodeName)
	if node and node:GetAttribute("NpcOccupantId") ~= nil then
		return true
	end
	for _, cust in pairs(ClientState.getAllCustomers()) do
		if cust.plotIndex == plotIndex and cust.seatNodeName == nodeName then
			if cust.state ~= "LEAVING_HAPPY" and cust.state ~= "LEAVING_ANGRY" and cust.state ~= "APPROACHING_COUNTER" then
				return true
			end
		end
	end
	return false
end

local function isSeatAvailableForLocalPlayer(seat: Seat, hrpPos: Vector3): boolean
	if seat.Disabled or seat.Occupant ~= nil or not seat:IsDescendantOf(Workspace) then
		return false
	end

	local kind = tostring(seat:GetAttribute("SeatKind") or "")
	local plotIdx = seat:GetAttribute("PlotIndex")
	if typeof(plotIdx) == "number" then
		local plots = Workspace:FindFirstChild("Plots")
		local plot = plots and plots:FindFirstChild("Plot_" .. tostring(plotIdx))
		if not plot or not plot:IsA("Model") then
			return false
		end

		local expWing = seat:GetAttribute("ExpansionWing")
		if typeof(expWing) == "number" and not isExpansionWingVisibleInPlot(plot, expWing) then
			return false
		end

		local linkedCounter = seat:GetAttribute("LinkedCounterIndex")
		if typeof(linkedCounter) == "number" then
			local counters = plot:FindFirstChild("Counters")
			local cf = counters and counters:FindFirstChild("Counter_" .. tostring(linkedCounter))
			if cf and cf:GetAttribute("HasEmployee") == true then
				return false
			end
		end

		if kind == "cashier" then
			local myPlotIdx = ClientState.getMyPlotIndex()
			local ownerId = tonumber(plot:GetAttribute("OwnerUserId")) or 0
			if ownerId ~= 0 and myPlotIdx ~= plotIdx then
				return false
			end
			local cIdx = tonumber(seat:GetAttribute("CounterIndex")) or 1
			local counters = plot:FindFirstChild("Counters")
			local cFolder = counters and counters:FindFirstChild("Counter_" .. tostring(cIdx))
			if not cFolder then
				return false
			end
			if cIdx >= 2 and (cFolder:GetAttribute("CounterUnlocked") == false or cFolder:GetAttribute("HasEmployee") == true) then
				return false
			end
			-- Bila ada pelanggan menunggu di meja kasir milik sendiri, biarkan tombol E dipakai oleh CounterPrompt ("Layani")
			if myPlotIdx == plotIdx and ClientState.getMyCounterCustomer(cIdx) ~= nil then
				return false
			end
			-- Wajib berada di sisi belakang meja kasir
			local empSpot = cFolder:FindFirstChild("EmployeeSpot")
			local custSpot = cFolder:FindFirstChild("CustomerSpot")
			if empSpot and empSpot:IsA("BasePart") and custSpot and custSpot:IsA("BasePart") then
				local dir = flatUnit(empSpot.Position - custSpot.Position)
				local mid = (empSpot.Position + custSpot.Position) * 0.5
				local rel = Vector3.new(hrpPos.X - mid.X, 0, hrpPos.Z - mid.Z)
				if rel:Dot(dir) < 1.35 then
					return false
				end
			end
		elseif kind == "waiting" then
			if isWaitingSeatUsedByCustomer(plotIdx, plot, seat) then
				return false
			end
		end
	end

	return true
end

local function scanNearestSeat()
	local t0 = os.clock()
	local checked = 0
	local bestSeat: Seat? = nil
	local bestDistSq = SeatsConfig.PromptRadius * SeatsConfig.PromptRadius

	local _, hum, hrp = getCharacterParts()
	local canShow = hum ~= nil
		and hrp ~= nil
		and not hum.Sit
		and hum.SeatPart == nil
		and not cashierSessionActive
		and not standingInProgress
		and not HUDController.isAnyModalOpen()
		and localPlayer:GetAttribute("KasirTahap") == nil

	if canShow and hrp then
		local pos = hrp.Position
		local cx, cz = computeCellCoords(pos)
		for dx = -1, 1 do
			for dz = -1, 1 do
				local bucket = spatialGrid[packCellKey(cx + dx, cz + dz)]
				if bucket then
					for seat in pairs(bucket) do
						checked += 1
						local dy = math.abs(pos.Y - seat.Position.Y)
						if dy <= 5.2 then
							local sx = pos.X - seat.Position.X
							local sz = pos.Z - seat.Position.Z
							local dSq = sx * sx + sz * sz
							if dSq < bestDistSq and isSeatAvailableForLocalPlayer(seat, pos) then
								bestDistSq = dSq
								bestSeat = seat
							end
						end
					end
				end
			end
		end
	end

	candidateSeat = bestSeat
	if activeGeneralSeat ~= nil and not cashierSessionActive then
		setStandButtonVisible(true, nil)
	end
	if sitPrompt and promptAnchor then
		if bestSeat then
			promptAnchor.WorldPosition = bestSeat.Position + Vector3.new(0, 0.55, 0)
			sitPrompt.ObjectText = tostring(bestSeat:GetAttribute("SeatLabel") or "Bangku Kampung")
			sitPrompt.Enabled = true
		else
			sitPrompt.Enabled = false
		end
	end

	local elapsedMs = (os.clock() - t0) * 1000.0
	lastScanCpuMs = elapsedMs
	avgScanCpuMs = if avgScanCpuMs <= 0 then elapsedMs else (avgScanCpuMs * 0.85 + elapsedMs * 0.15)
	lastNearbyChecked = checked
	localPlayer:SetAttribute("BangkuScanCpuMs", math.floor(avgScanCpuMs * 1000 + 0.5) / 1000)
	localPlayer:SetAttribute("BangkuTrackedSeats", trackedSeatCount)
end

local function sitOnGeneralSeat(seat: Seat)
	if cashierSessionActive or standingInProgress then
		return
	end
	local _, hum, hrp = getCharacterParts()
	if not hum or not hrp or not seatRemote then
		return
	end
	if not isSeatAvailableForLocalPlayer(seat, hrp.Position) then
		return
	end

	activeGeneralSeat = seat
	if sitPrompt then
		sitPrompt.Enabled = false
	end
	AudioController.play("sfx_ui_click")

	local scaleFactor = math.clamp(hrp.Size.Y / 2.0, 0.65, 1.45)
	local kind = tostring(seat:GetAttribute("SeatKind") or "")
	local offsetY = if kind == "cashier"
		then (SeatsConfig.CashierHipAboveSeatCenter * scaleFactor)
		else (seat.Size.Y * 0.5 + SeatsConfig.DefaultHipAboveSurface * scaleFactor)
	local goalCf = seat.CFrame * CFrame.new(0, offsetY, 0)

	tweenRootSmoothly(hrp, goalCf, 0.16, function()
		return hum.SeatPart == seat
	end)

	seatRemote:FireServer("sit", seat)
	setStandButtonVisible(true, tostring(seat:GetAttribute("SeatLabel") or "Bangku"))
	scheduleSitPoseFallbackCheck(hum, seat)
end

local function standFromGeneralSeat(viaJump: boolean?, silentClick: boolean?)
	if cashierSessionActive or standingInProgress then
		return
	end
	local char, hum, hrp = getCharacterParts()
	local prevSeat = activeGeneralSeat or (if hum and hum.SeatPart and hum.SeatPart:IsA("Seat") then hum.SeatPart else nil)
	if not prevSeat and (not hum or not hum.Sit) then
		setStandButtonVisible(false, nil)
		return
	end

	standingInProgress = true
	activeGeneralSeat = nil
	setStandButtonVisible(false, nil)
	stopFallbackSitTrack()

	if not viaJump and not silentClick then
		AudioController.play("sfx_ui_click")
	end
	if seatRemote then
		seatRemote:FireServer("stand")
	end
	if hum and hum.Sit then
		hum.Sit = false
	end

	if char and hum and hrp and prevSeat and not viaJump then
		local exitCf = computeSafeStandCFrame(char, hum, hrp, prevSeat, prevSeat:GetAttribute("SeatKind") == "cashier")
		task.delay(0.03, function()
			if hrp.Parent and not cashierSessionActive then
				tweenRootSmoothly(hrp, exitCf, 0.14, nil)
			end
		end)
	end

	task.delay(0.22, function()
		standingInProgress = false
	end)
end

local function disconnectCashierConns()
	for _, c in ipairs(cashierConns) do
		c:Disconnect()
	end
	table.clear(cashierConns)
end

-- =============================================================================
-- API KURSI KASIR UNTUK CashierView.luau (@tangan)
-- =============================================================================

function BangkuController.getCashierSeat(counter: Instance): Seat?
	local found = counter:FindFirstChild("CashierSeat")
	if found and found:IsA("Seat") then
		return found
	end
	return nil
end

function BangkuController.isCashierSeated(): boolean
	return cashierSessionActive
end

function BangkuController.sitCashier(counterIndex: number, baseCF: CFrame, onUnseated: () -> ()): boolean
	local char, hum, hrp = getCharacterParts()
	if not char or not hum or not hrp then
		return false
	end

	disconnectCashierConns()
	stopFallbackSitTrack()
	activeTransitionId += 1

	activeGeneralSeat = nil
	cashierSessionActive = true
	cashierWeldConfirmed = false
	cashierGraceUntil = os.clock() + CASHIER_WELD_GRACE_SEC
	cashierUnseatedCallback = onUnseated
	setStandButtonVisible(false, nil)
	if sitPrompt then
		sitPrompt.Enabled = false
	end

	local myPlotIdx = ClientState.getMyPlotIndex()
	local plots = Workspace:FindFirstChild("Plots")
	local plot = if myPlotIdx and plots then plots:FindFirstChild("Plot_" .. tostring(myPlotIdx)) else nil
	local counters = plot and plot:FindFirstChild("Counters")
	local counter = counters and counters:FindFirstChild("Counter_" .. tostring(counterIndex))
	local serverSeat = if counter then BangkuController.getCashierSeat(counter) else nil
	cashierSeatTarget = serverSeat
	cashierWeldConfirmed = (serverSeat ~= nil and hum.SeatPart == serverSeat)

	-- Posisi optimistis instan agar kamera & IK lengan CashierView tidak lompat sambil menunggu SeatWeld server
	local scaleFactor = math.clamp(hrp.Size.Y / 2.0, 0.65, 1.45)
	local seatCf = if serverSeat then serverSeat.CFrame else (baseCF * CFrame.new(0, -1.47, 3.45))
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = seatCf * CFrame.new(0, SeatsConfig.CashierHipAboveSeatCenter * scaleFactor, 0)
	hum.Sit = true

	if seatRemote then
		seatRemote:FireServer("sit_cashier", counterIndex)
	end
	if serverSeat then
		scheduleSitPoseFallbackCheck(hum, serverSeat)
	end

	local firedUnseated = false
	local function notifyUnseated()
		if firedUnseated or not cashierSessionActive then
			return
		end
		firedUnseated = true
		local cb = cashierUnseatedCallback
		if cb then
			cb()
		end
	end

	table.insert(
		cashierConns,
		hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
			local sp = hum.SeatPart
			if sp ~= nil and (serverSeat == nil or sp == serverSeat) then
				cashierWeldConfirmed = true
			elseif cashierWeldConfirmed and sp == nil then
				notifyUnseated()
			end
		end)
	)

	table.insert(
		cashierConns,
		hum.Seated:Connect(function(isSeated: boolean, currentSeatPart: BasePart?)
			if isSeated and currentSeatPart ~= nil then
				cashierWeldConfirmed = true
				return
			end
			if not isSeated then
				-- Abaikan kedipan Seated(false) sesaat sebelum SeatWeld server tiba selama grace window
				if not cashierWeldConfirmed and os.clock() < cashierGraceUntil then
					if hum.Parent and hum.Health > 0 then
						hum.Sit = true
					end
					return
				end
				notifyUnseated()
			end
		end)
	)

	-- Jika pemain menekan tombol Jump selama grace window, tetap izinkan keluar seketika
	table.insert(
		cashierConns,
		UserInputService.JumpRequest:Connect(function()
			if cashierSessionActive and UserInputService:GetFocusedTextBox() == nil and not GuiService.MenuIsOpen then
				-- Di mode kasir, lompat hanya keluar bila berada di fase duduk bebas (bukan sedang mengetik di PC)
				local tahap = localPlayer:GetAttribute("KasirTahap")
				if tahap == "duduk" or tahap == nil then
					notifyUnseated()
				end
			end
		end)
	)

	return true
end

function BangkuController.standCashier()
	if not cashierSessionActive then
		return
	end
	local prevSeat = cashierSeatTarget
	cashierSessionActive = false
	cashierSeatTarget = nil
	cashierWeldConfirmed = false
	cashierUnseatedCallback = nil
	disconnectCashierConns()
	stopFallbackSitTrack()

	if seatRemote then
		seatRemote:FireServer("stand")
	end

	local char, hum, hrp = getCharacterParts()
	if hum and hum.Sit then
		hum.Sit = false
	end
	if char and hum and hrp and prevSeat then
		local exitCf = computeSafeStandCFrame(char, hum, hrp, prevSeat, true)
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.CFrame = exitCf
	end
end

function BangkuController.getTelemetry(): {
	trackedSeats: number,
	lastScanCpuMs: number,
	avgScanCpuMs: number,
	lastNearbyChecked: number,
	isSittingGeneral: boolean,
	isSittingCashier: boolean,
}
	return {
		trackedSeats = trackedSeatCount,
		lastScanCpuMs = lastScanCpuMs,
		avgScanCpuMs = avgScanCpuMs,
		lastNearbyChecked = lastNearbyChecked,
		isSittingGeneral = activeGeneralSeat ~= nil,
		isSittingCashier = cashierSessionActive,
	}
end

-- =============================================================================
-- INISIALISASI PROMPT LOKAL, UI TOMBOL BERDIRI & HOOK KARAKTER
-- =============================================================================

local function bindCharacterSignals(char: Model)
	local hum = char:WaitForChild("Humanoid", 8)
	if not hum or not hum:IsA("Humanoid") then
		return
	end

	hum.Seated:Connect(function(isSeated: boolean, seatPart: BasePart?)
		if cashierSessionActive then
			return
		end
		if isSeated and seatPart and seatPart:IsA("Seat") and CollectionService:HasTag(seatPart, SeatsConfig.TagName) then
			activeGeneralSeat = seatPart
			setStandButtonVisible(true, tostring(seatPart:GetAttribute("SeatLabel") or "Bangku"))
		elseif not isSeated then
			activeGeneralSeat = nil
			stopFallbackSitTrack()
			setStandButtonVisible(false, nil)
		end
	end)

	hum.Died:Connect(function()
		activeGeneralSeat = nil
		stopFallbackSitTrack()
		setStandButtonVisible(false, nil)
	end)
end

function BangkuController.init()
	if started then
		return
	end
	started = true

	local remotesFolder = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 15)
	if remotesFolder then
		local remoteName = ((RemotesContract.ClientToServer :: any).RequestSeatAction :: string?) or "RequestSeatAction"
		local found = remotesFolder:WaitForChild(remoteName, 10)
		if found and found:IsA("RemoteEvent") then
			seatRemote = found
		end
	end

	-- Daftarkan semua Seat yang sudah ter-stream & yang masuk/keluar belakangan
	for _, inst in ipairs(CollectionService:GetTagged(SeatsConfig.TagName)) do
		onTaggedSeatAdded(inst)
	end
	CollectionService:GetInstanceAddedSignal(SeatsConfig.TagName):Connect(onTaggedSeatAdded)
	CollectionService:GetInstanceRemovedSignal(SeatsConfig.TagName):Connect(function(inst: Instance)
		if inst:IsA("Seat") then
			unregisterSeatFromGrid(inst)
		end
	end)

	-- Satu ProximityPrompt lokal di Workspace.Terrain (kebal stream-out & swap prefab kursi tunggu)
	local anchor = Instance.new("Attachment")
	anchor.Name = "DudukTerdekat"
	anchor.Parent = Workspace.Terrain
	promptAnchor = anchor

	local function shouldEnableClickablePrompt(inputType: Enum.UserInputType?): boolean
		return UserInputService.TouchEnabled or inputType == Enum.UserInputType.Touch
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PromptDudukKampung"
	prompt.ActionText = "Duduk"
	prompt.ObjectText = "Bangku Kampung"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.ClickablePrompt = shouldEnableClickablePrompt(UserInputService:GetLastInputType())
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = SeatsConfig.PromptRadius
	prompt.UIOffset = Vector2.new(0, -10)
	prompt.Enabled = false
	prompt.Parent = anchor
	sitPrompt = prompt

	UserInputService.LastInputTypeChanged:Connect(function(lastType: Enum.UserInputType)
		if sitPrompt then
			sitPrompt.ClickablePrompt = shouldEnableClickablePrompt(lastType)
		end
	end)

	prompt.Triggered:Connect(function(triggerPlayer: Player)
		if triggerPlayer ~= localPlayer then
			return
		end
		local target = candidateSeat
		if target and target.Parent then
			sitOnGeneralSeat(target)
		end
	end)

	-- UI Pill Tombol "Berdiri" ramah HP (>= 136x46 px, TextSize 16 >= 14 px efektif di Galaxy A16/A06)
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "PPOB_BangkuUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 36
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	standGui = gui

	local btn = Theme.createButton({
		Name = "BerdiriBangkuBtn",
		Text = "Berdiri",
		Parent = gui,
		Size = UDim2.fromOffset(138, 46),
		Position = UDim2.new(0.5, 0, 1, -86),
		AnchorPoint = Vector2.new(0.5, 1),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.PrimaryDark,
		TextSize = 16,
		Radius = 23,
	})
	Theme.addStroke(btn, Theme.Colors.PrimaryDark, 2)
	btn.Visible = false
	standBtn = btn
	updateStandButtonLayout()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateStandButtonLayout)

	btn.Activated:Connect(function()
		standFromGeneralSeat(false, true)
	end)

	-- Lompat (PC Space / Gamepad A / Tombol Jump Sentuh HP) & Q / ButtonB untuk berdiri
	UserInputService.JumpRequest:Connect(function()
		if cashierSessionActive then
			return
		end
		if activeGeneralSeat ~= nil then
			standFromGeneralSeat(true)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if cashierSessionActive or activeGeneralSeat == nil then
			return
		end
		if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen or HUDController.isAnyModalOpen() then
			return
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.ButtonB or (not gameProcessed and kc == Enum.KeyCode.Q) then
			standFromGeneralSeat(false)
		end
	end)

	if localPlayer.Character then
		task.spawn(bindCharacterSignals, localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(function(char: Model)
		activeGeneralSeat = nil
		stopFallbackSitTrack()
		setStandButtonVisible(false, nil)
		task.spawn(bindCharacterSignals, char)
	end)

	task.spawn(function()
		while localPlayer.Parent do
			scanNearestSeat()
			task.wait(SCAN_INTERVAL_SEC)
		end
	end)
end

return BangkuController
