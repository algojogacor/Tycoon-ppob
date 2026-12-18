--!strict
-- TanganKasir.luau
-- Menggerakkan lengan R15 asli avatar pemain di kamera kasir (ambil uang, hitung baki,
-- tekan tombol printer, serahkan uang/permen & struk) serta mengangkat tangan rig
-- pelanggan saat menerima.
-- Pangkal UpperTorso selalu diikat relatif terhadap frustum kamera aktif lewat Root.Transform
-- sehingga potongan bahu tidak pernah terlihat melayang di layar, lengan selalu masuk alami
-- dari sudut bawah-kiri / bawah-kanan, dan pose diam 0% menutupi UI kasir.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ClientState = require(script.Parent.ClientState)
local CustomerVisualController = require(script.Parent.CustomerVisualController)

local TanganKasir = {}

type Joint = AnimationConstraint | Motor6D
type ArmRig = {
	side: number, -- -1 = Left, +1 = Right
	shoulder: Joint,
	elbow: Joint,
	wrist: Joint,
	upperPart: BasePart,
	lowerPart: BasePart,
	handPart: BasePart,
	c0Sh: CFrame,
	c1Sh: CFrame,
	c0El: CFrame,
	c1El: CFrame,
	c0Wr: CFrame,
	c1Wr: CFrame,
	tElRest: CFrame,
	tWrInEl: CFrame,
	v1: Vector3,
	v2El: Vector3,
	xConst: number,
	p1Len: number,
	p2Len: number,
	restAngle: number,
	dMin: number,
	dMax: number,
	palmLocal: Vector3,
}

type BodyRig = {
	char: Model,
	hrp: BasePart,
	animator: Animator?,
	root: Joint?,
	waist: Joint?,
	c0Root: CFrame,
	restTorsoOffsetInv: CFrame,
	upperTorso: BasePart,
	left: ArmRig?,
	right: ArmRig?,
}

type HeldProp = {
	kind: "part" | "model",
	obj: Instance,
	owner: "cashierRight" | "cashierLeft" | "customerRight" | "blend",
	blendAlpha: number,
	gripCashier: CFrame,
	gripCustomer: CFrame,
	sheetStartSize: Vector3?,
	sheetEndSize: Vector3?,
	sizeAlpha: number,
}

type ActiveAction = {
	kind: "pick" | "count" | "handCash" | "press" | "pressPC" | "touchDesk" | "snapPhoto" | "handReceipt",
	startAt: number,
	duration: number,
	useLeft: boolean,
	fromCF: CFrame,
	toCF: CFrame,
	customerId: string?,
	customerRig: Model?,
	held: HeldProp?,
	destroyPropOnEnd: boolean,
	onFlash: (() -> ())?,
	flashFired: boolean?,
	onDone: (() -> ())?,
	doneFired: boolean,
	meetWorld: Vector3,
}

local RENDER_BIND = "PPOB_TanganKasirRender"
local ARM_PART_NAMES: { [string]: boolean } = {
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	["Left Arm"] = true,
	["Right Arm"] = true,
}

local localPlayer = Players.LocalPlayer
local active = false
local baseCF = CFrame.identity
local deskFolder: Folder? = nil
local currentPhase = "duduk"
local activeCounterIndex = 1
local activeCustomerId: string? = nil

local preSimConn: RBXScriptConnection? = nil
local charConns: { RBXScriptConnection } = {}
local savedTrans: { [BasePart]: number } = {}
local savedQuery: { [BasePart]: boolean } = {}

local playerRig: BodyRig? = nil
local customerRigCache: { [Model]: { torso: BasePart, arm: ArmRig, neck: Joint? } } = setmetatable({}, { __mode = "k" }) :: any

local currentAction: ActiveAction? = nil
local releaseCustRig: Model? = nil
local releaseCustUntil = 0
local releaseCustStartAt = 0
local releaseCustLastCF = CFrame.identity

-- Smoothed camera-relative pose state (prevents pops on phase/action switch)
local curTorsoCamCF = CFrame.identity
local curLeftCamCF = CFrame.identity
local curRightCamCF = CFrame.identity
local poseInitialized = false

local function isCalm(): boolean
	return GuiService.ReducedMotionEnabled or localPlayer:GetAttribute("KasirTanpaGerak") == true
end

local function smoothstep(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

local function easeOutCubic(x: number): number
	local t = math.clamp(x, 0, 1)
	local inv = 1 - t
	return 1 - inv * inv * inv
end

local function jointC0(j: Joint): CFrame
	if j:IsA("AnimationConstraint") then
		return if j.Attachment0 then j.Attachment0.CFrame else CFrame.identity
	end
	return j.C0
end

local function jointC1(j: Joint): CFrame
	if j:IsA("AnimationConstraint") then
		return if j.Attachment1 then j.Attachment1.CFrame else CFrame.identity
	end
	return j.C1
end

local function findJoints(model: Model): { [string]: Joint }
	local out: { [string]: Joint } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") or d:IsA("Motor6D") then
			if not out[d.Name] then
				out[d.Name] = d
			end
		end
	end
	return out
end

local function buildArmRig(model: Model, joints: { [string]: Joint }, prefix: string, side: number): ArmRig?
	local sh = joints[prefix .. "Shoulder"]
	local el = joints[prefix .. "Elbow"]
	local wr = joints[prefix .. "Wrist"]
	local upperPart = model:FindFirstChild(prefix .. "UpperArm")
	local lowerPart = model:FindFirstChild(prefix .. "LowerArm")
	local handPart = model:FindFirstChild(prefix .. "Hand")
	if
		not sh
		or not el
		or not wr
		or not (upperPart and upperPart:IsA("BasePart"))
		or not (lowerPart and lowerPart:IsA("BasePart"))
		or not (handPart and handPart:IsA("BasePart"))
	then
		return nil
	end

	local c0Sh, c1Sh = jointC0(sh), jointC1(sh)
	local c0El, c1El = jointC0(el), jointC1(el)
	local c0Wr, c1Wr = jointC0(wr), jointC1(wr)
	local tElRest = c1Sh:Inverse() * c0El
	local tWrInEl = c1El:Inverse() * c0Wr
	local v1 = tElRest.Position
	local v2El = tWrInEl.Position
	local u2 = tElRest:VectorToWorldSpace(v2El)
	local axisX = tElRest.XVector
	local xConst = (v1 + u2):Dot(axisX)
	local p1 = v1 - axisX * v1:Dot(axisX)
	local p2 = u2 - axisX * u2:Dot(axisX)
	local p1Len = p1.Magnitude
	local p2Len = p2.Magnitude
	if p1Len < 0.08 or p2Len < 0.08 then
		return nil
	end

	local crossVal = p1:Cross(p2):Dot(axisX)
	local dotVal = p1:Dot(p2)
	local restAngle = math.atan2(crossVal, dotVal)
	local dMin = math.sqrt(xConst * xConst + (p1Len - p2Len) ^ 2) + 0.06
	local dMax = math.sqrt(xConst * xConst + (p1Len + p2Len) ^ 2) - 0.015
	if dMax <= dMin then
		return nil
	end

	local palmLocal = Vector3.new(-side * handPart.Size.X * 0.22, -handPart.Size.Y * 0.34, -handPart.Size.Z * 0.10)
	return {
		side = side,
		shoulder = sh,
		elbow = el,
		wrist = wr,
		upperPart = upperPart,
		lowerPart = lowerPart,
		handPart = handPart,
		c0Sh = c0Sh,
		c1Sh = c1Sh,
		c0El = c0El,
		c1El = c1El,
		c0Wr = c0Wr,
		c1Wr = c1Wr,
		tElRest = tElRest,
		tWrInEl = tWrInEl,
		v1 = v1,
		v2El = v2El,
		xConst = xConst,
		p1Len = p1Len,
		p2Len = p2Len,
		restAngle = restAngle,
		dMin = dMin,
		dMax = dMax,
		palmLocal = palmLocal,
	}
end

local function buildBodyRig(char: Model): BodyRig?
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local upperTorso = char:FindFirstChild("UpperTorso")
	if not (hrp and hrp:IsA("BasePart") and upperTorso and upperTorso:IsA("BasePart")) then
		return nil
	end
	local joints = findJoints(char)
	local left = buildArmRig(char, joints, "Left", -1)
	local right = buildArmRig(char, joints, "Right", 1)
	if not left and not right then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = if hum then hum:FindFirstChildOfClass("Animator") else nil
	local root = joints.Root
	local waist = joints.Waist
	local c0Root = if root then jointC0(root) else CFrame.identity
	local c1Root = if root then jointC1(root) else CFrame.identity
	local c0Waist = if waist then jointC0(waist) else CFrame.identity
	local c1Waist = if waist then jointC1(waist) else CFrame.identity
	local restTorsoOffset = c1Root:Inverse() * c0Waist * c1Waist:Inverse()
	return {
		char = char,
		hrp = hrp,
		animator = animator,
		root = root,
		waist = waist,
		c0Root = c0Root,
		restTorsoOffsetInv = restTorsoOffset:Inverse(),
		upperTorso = upperTorso,
		left = left,
		right = right,
	}
end

-- Exact analytic 2-bone IK into AnimationConstraint/Motor6D .Transform.
local function solveArmIK(arm: ArmRig, torsoWorldCF: CFrame, targetPalmWorldCF: CFrame, poleLocal: Vector3): CFrame
	local handRot = targetPalmWorldCF.Rotation
	local palmFromWrist = handRot:VectorToWorldSpace(arm.palmLocal - arm.c1Wr.Position)
	local targetWristWorld = targetPalmWorldCF.Position - palmFromWrist

	local shPivotWorld = torsoWorldCF * arm.c0Sh
	local targetLocal = shPivotWorld:PointToObjectSpace(targetWristWorld)
	local dist = targetLocal.Magnitude
	if dist < 1e-4 then
		targetLocal = Vector3.new(arm.side * 0.2, -0.5, -0.5)
		dist = targetLocal.Magnitude
	end

	local clampedDist = math.clamp(dist, arm.dMin, arm.dMax)
	local targetDir = targetLocal / dist

	local cosBend = (clampedDist * clampedDist - arm.xConst * arm.xConst - arm.p1Len * arm.p1Len - arm.p2Len * arm.p2Len)
		/ (2 * arm.p1Len * arm.p2Len)
	local bendAngle = math.clamp(math.acos(math.clamp(cosBend, -1, 1)) - arm.restAngle, 0.06, 2.68)
	local rEl = CFrame.Angles(bendAngle, 0, 0)

	local v2Bent = rEl:VectorToWorldSpace(arm.v2El)
	local w = arm.v1 + arm.tElRest:VectorToWorldSpace(v2Bent)
	local wLen = w.Magnitude
	if wLen < 1e-4 then
		return targetPalmWorldCF
	end
	local a1 = w / wLen
	local eRest = arm.v1 - a1 * arm.v1:Dot(a1)
	if eRest.Magnitude < 1e-4 then
		eRest = Vector3.new(0, 0, 1) - a1 * a1.Z
	end
	local b1 = eRest.Unit
	local c1 = a1:Cross(b1)
	local mRest = CFrame.fromMatrix(Vector3.zero, a1, b1, c1)

	local ePole = poleLocal - targetDir * poleLocal:Dot(targetDir)
	if ePole.Magnitude < 1e-4 then
		local fb = Vector3.new(arm.side, -1, 0.3)
		ePole = fb - targetDir * fb:Dot(targetDir)
		if ePole.Magnitude < 1e-4 then
			ePole = Vector3.zAxis - targetDir * targetDir.Z
		end
	end
	local b2 = ePole.Unit
	local c2 = targetDir:Cross(b2)
	local mTarget = CFrame.fromMatrix(Vector3.zero, targetDir, b2, c2)

	local rSh = mTarget * mRest:Inverse()
	arm.shoulder.Transform = rSh
	arm.elbow.Transform = rEl

	local wristPivotWorld = shPivotWorld * rSh * arm.tElRest * rEl * arm.tWrInEl
	local rWr = (wristPivotWorld.Rotation):Inverse() * handRot * arm.c1Wr.Rotation
	arm.wrist.Transform = rWr

	local solvedHandCF = wristPivotWorld * rWr * arm.c1Wr:Inverse()
	return solvedHandCF * CFrame.new(arm.palmLocal)
end

-- Build anatomical palm orientation:
--   RightHand: -Y = fingertips, -X = palm, -Z = thumb
--   LeftHand:  -Y = fingertips, +X = palm, -Z = thumb
local function palmFrame(pos: Vector3, fingerDir: Vector3, palmNormal: Vector3, side: number): CFrame
	local yAxis = (-fingerDir).Unit
	local pNorm = palmNormal - yAxis * palmNormal:Dot(yAxis)
	if pNorm.Magnitude < 1e-4 then
		pNorm = Vector3.yAxis - yAxis * yAxis.Y
	end
	local palmUnit = pNorm.Unit
	local xAxis = if side > 0 then -palmUnit else palmUnit
	local zAxis = xAxis:Cross(yAxis)
	if zAxis.Magnitude < 1e-4 then
		return CFrame.new(pos)
	end
	zAxis = zAxis.Unit
	xAxis = yAxis:Cross(zAxis).Unit
	return CFrame.fromMatrix(pos, xAxis, yAxis, zAxis)
end

-- Build UpperTorso local CFrame in camera space for top-down drawer/printer views:
--   +X_torso = +X_cam (right), +Y_torso = +Z_cam (toward camera), -Z_torso = +Y_cam (up across drawer)
local function topDownTorsoInCam(posCam: Vector3): CFrame
	return CFrame.fromMatrix(posCam, Vector3.xAxis, Vector3.zAxis, -Vector3.yAxis)
end

local function isPlayerArmPart(part: BasePart): boolean
	return ARM_PART_NAMES[part.Name] == true and part.Parent == localPlayer.Character
end

local function applyVisibilityToPart(item: Instance)
	if not item:IsA("BasePart") then
		return
	end
	if savedTrans[item] == nil then
		savedTrans[item] = item.LocalTransparencyModifier
	end
	if isPlayerArmPart(item) then
		item.LocalTransparencyModifier = 0
		if savedQuery[item] == nil then
			savedQuery[item] = item.CanQuery
		end
		item.CanQuery = false
	else
		item.LocalTransparencyModifier = 1
	end
end

local function enforcePlayerVisibility()
	for part in savedTrans do
		if not part.Parent then
			savedTrans[part] = nil
			savedQuery[part] = nil
			continue
		end
		if isPlayerArmPart(part) then
			if part.LocalTransparencyModifier ~= 0 then
				part.LocalTransparencyModifier = 0
			end
			if part.CanQuery then
				if savedQuery[part] == nil then
					savedQuery[part] = true
				end
				part.CanQuery = false
			end
		else
			if part.LocalTransparencyModifier ~= 1 then
				part.LocalTransparencyModifier = 1
			end
		end
	end
end

local function restorePlayerVisibility()
	for part, was in savedTrans do
		if part.Parent then
			part.LocalTransparencyModifier = was
		end
	end
	table.clear(savedTrans)
	for part, wasQ in savedQuery do
		if part.Parent then
			part.CanQuery = wasQ
		end
	end
	table.clear(savedQuery)
end

local function resetRigJoints(rig: BodyRig?)
	if not rig then
		return
	end
	if rig.root and rig.root.Parent then
		rig.root.Transform = CFrame.identity
	end
	if rig.waist and rig.waist.Parent then
		rig.waist.Transform = CFrame.identity
	end
	for _, arm in { rig.left, rig.right } do
		if arm then
			if arm.shoulder.Parent then
				arm.shoulder.Transform = CFrame.identity
			end
			if arm.elbow.Parent then
				arm.elbow.Transform = CFrame.identity
			end
			if arm.wrist.Parent then
				arm.wrist.Transform = CFrame.identity
			end
		end
	end
end

local function getCustomerArmData(rig: Model): { torso: BasePart, arm: ArmRig, neck: Joint? }?
	local cached = customerRigCache[rig]
	if cached and cached.torso.Parent and cached.arm.shoulder.Parent then
		return cached
	end
	local torso = rig:FindFirstChild("UpperTorso")
	if not (torso and torso:IsA("BasePart")) then
		return nil
	end
	local joints = findJoints(rig)
	local arm = buildArmRig(rig, joints, "Right", 1)
	if not arm then
		return nil
	end
	local data = {
		torso = torso,
		arm = arm,
		neck = joints.Neck,
	}
	customerRigCache[rig] = data
	return data
end

local function findCustomerRig(custId: string?): Model?
	local id = custId or activeCustomerId
	if not id or id == "" then
		local cust = ClientState.getMyCounterCustomer(activeCounterIndex)
		id = if cust then cust.id else nil
	end
	if not id or id == "" then
		return nil
	end
	local getter = (CustomerVisualController :: any).getCustomerRig
	if typeof(getter) == "function" then
		local ok, found = pcall(getter, id)
		if ok and typeof(found) == "Instance" and found:IsA("Model") and found.Parent then
			return found
		end
	end
	local pool = Workspace:FindFirstChild("ClientCustomerPool")
	local direct = pool and pool:FindFirstChild("NPC_" .. id)
	if direct and direct:IsA("Model") then
		return direct
	end
	return nil
end

local function clearCustomerReceiveNow(rig: Model?)
	if not rig then
		return
	end
	if rig.Parent then
		rig:SetAttribute("SedangMenerima", nil)
		local data = customerRigCache[rig]
		if data then
			if data.arm.shoulder.Parent then
				data.arm.shoulder.Transform = CFrame.identity
			end
			if data.arm.elbow.Parent then
				data.arm.elbow.Transform = CFrame.identity
			end
			if data.arm.wrist.Parent then
				data.arm.wrist.Transform = CFrame.identity
			end
		end
	end
end

local function computeMeetingPoint(custRig: Model?): Vector3
	if custRig and custRig.Parent then
		local data = getCustomerArmData(custRig)
		if data then
			local shWorld = (data.torso.CFrame * data.arm.c0Sh).Position
			local shLocal = baseCF:PointToObjectSpace(shWorld)
			local reach = math.min(2.05, data.arm.dMax * 0.84)
			local meetZ = math.clamp(shLocal.Z + reach, -3.55, -2.05)
			local meetX = math.clamp(shLocal.X * 0.25 + 0.08, -0.55, 0.55)
			local meetY = math.clamp(shLocal.Y - 0.14, 0.72, 1.38)
			return baseCF:PointToWorldSpace(Vector3.new(meetX, meetY, meetZ))
		end
	end
	return baseCF:PointToWorldSpace(Vector3.new(0.05, 0.96, -2.75))
end

local function placeHeldProp(prop: HeldProp, cPalm: CFrame, custPalm: CFrame?)
	if not prop.obj.Parent then
		return
	end
	local targetCF: CFrame
	if prop.owner == "customerRight" and custPalm then
		targetCF = custPalm * prop.gripCustomer
	elseif prop.owner == "blend" and custPalm then
		targetCF = (cPalm * prop.gripCashier):Lerp(custPalm * prop.gripCustomer, smoothstep(prop.blendAlpha))
	else
		targetCF = cPalm * prop.gripCashier
	end

	if prop.kind == "part" and prop.obj:IsA("BasePart") then
		if prop.sheetStartSize and prop.sheetEndSize then
			prop.obj.Size = prop.sheetStartSize:Lerp(prop.sheetEndSize, smoothstep(prop.sizeAlpha))
		end
		prop.obj.CFrame = targetCF
	elseif prop.kind == "model" and prop.obj:IsA("Model") then
		prop.obj:PivotTo(targetCF)
	end
end

local function cleanupAction(act: ActiveAction?, callDone: boolean)
	if not act then
		return
	end
	if act.held and act.destroyPropOnEnd and act.held.obj.Parent then
		act.held.obj:Destroy()
	end
	if act.customerRig and act.customerRig.Parent then
		if releaseCustRig and releaseCustRig ~= act.customerRig then
			clearCustomerReceiveNow(releaseCustRig)
		end
		releaseCustRig = act.customerRig
		releaseCustStartAt = os.clock()
		releaseCustUntil = releaseCustStartAt + 0.34
	end
	if callDone and act.onDone and not act.doneFired then
		act.doneFired = true
		local cb = act.onDone
		task.defer(cb)
	end
end

-- Camera-local rest poses:
-- Every phase places shoulders strictly behind (+Z) or well below (-Y) the viewport frustum
-- so no severed shoulder cap ever appears, and parked hands stay 0% clear of all UI buttons/LCD/monitor.
local function getCameraRestPose(
	now: number,
	halfTanY: number,
	aspect: number
): (CFrame, CFrame, CFrame, Vector3, Vector3)
	local breath = math.sin(now * 2.1) * 0.018
	local halfTanX = halfTanY * aspect

	if currentPhase == "laci" then
		-- Top-down drawer view: torso anchored far below bottom viewport edge,
		-- hands parked neatly at extreme outer bottom-left / bottom-right corners (0% UI overlap).
		local dTorso = 2.65
		local dSh = dTorso - 0.55
		local yTorso = -(dSh * halfTanY + 1.05)
		local torsoCam = topDownTorsoInCam(Vector3.new(0, yTorso, -dTorso))

		local dHand = 3.10
		local xPark = math.min(dHand * halfTanX * 0.90, 2.38)
		local yPark = -(dHand * halfTanY * 1.02)
		local lFinger = Vector3.new(0.24, 0.88, -0.40).Unit
		local rFinger = Vector3.new(-0.24, 0.88, -0.40).Unit
		local lCam = palmFrame(Vector3.new(-xPark, yPark + breath, -dHand), lFinger, -Vector3.zAxis, -1)
		local rCam = palmFrame(Vector3.new(xPark, yPark - breath, -dHand), rFinger, -Vector3.zAxis, 1)
		return torsoCam, lCam, rCam, Vector3.new(-0.88, -0.35, 0.85), Vector3.new(0.88, -0.35, 0.85)
	elseif currentPhase == "pc" then
		-- Monitor view: shoulders behind camera (+Z), hands tucked softly below monitor bezel (0% overlap).
		local torsoCam = CFrame.new(0, -1.62, 0.45)
		local lCam = palmFrame(Vector3.new(-1.45, -1.24 + breath * 0.5, -1.25), Vector3.new(0.15, -0.15, -0.98).Unit, -Vector3.yAxis, -1)
		local rCam = palmFrame(Vector3.new(1.45, -1.24 - breath * 0.5, -1.25), Vector3.new(-0.15, -0.15, -0.98).Unit, -Vector3.yAxis, 1)
		return torsoCam, lCam, rCam, Vector3.new(-0.88, -0.78, 0.72), Vector3.new(0.88, -0.78, 0.72)
	elseif currentPhase == "struk" or currentPhase == "berkas" then
		-- Printer & document close-up views: shoulders well below bottom edge, hands parked outside lower corners (0% overlap).
		local dTorso = 2.05
		local dSh = dTorso - 0.55
		local yTorso = -(dSh * halfTanY + 0.98)
		local torsoCam = topDownTorsoInCam(Vector3.new(0, yTorso, -dTorso))

		local dHand = 2.55
		local xPark = math.min(dHand * halfTanX * 0.86, 1.85)
		local yPark = -(dHand * halfTanY * 1.00)
		local lCam = palmFrame(Vector3.new(-xPark, yPark + breath, -dHand), Vector3.new(0.22, 0.86, -0.45).Unit, -Vector3.zAxis, -1)
		local rCam = palmFrame(Vector3.new(xPark, yPark - breath, -dHand), Vector3.new(-0.22, 0.86, -0.45).Unit, -Vector3.zAxis, 1)
		return torsoCam, lCam, rCam, Vector3.new(-0.88, -0.35, 0.85), Vector3.new(0.88, -0.35, 0.85)
	elseif currentPhase == "antar" then
		-- Handover view: shoulders strictly behind & below camera lens (+Z = +0.34).
		local torsoCam = CFrame.new(0.08, -1.16, 0.34)
		local lCam = palmFrame(Vector3.new(-1.35, -1.24 + breath, -0.95), Vector3.new(0.20, -0.15, -0.96).Unit, -Vector3.yAxis, -1)
		local rCam = palmFrame(Vector3.new(0.85, -0.82 - breath, -0.98), Vector3.new(-0.18, 0.05, -0.98).Unit, Vector3.yAxis, 1)
		return torsoCam, lCam, rCam, Vector3.new(-0.88, -0.78, 0.72), Vector3.new(0.88, -0.78, 0.72)
	else
		-- "duduk": natural FP seated view; shoulders strictly behind camera (+Z = +0.62) so 0 shoulder cap ever peeks in.
		local torsoCam = CFrame.new(0, -1.22, 0.62)
		local lCam = palmFrame(Vector3.new(-1.12, -0.64 + breath, -1.14), Vector3.new(0.18, -0.16, -0.97).Unit, -Vector3.yAxis, -1)
		local rCam = palmFrame(Vector3.new(1.12, -0.64 - breath, -1.14), Vector3.new(-0.18, -0.16, -0.97).Unit, -Vector3.yAxis, 1)
		return torsoCam, lCam, rCam, Vector3.new(-0.88, -0.78, 0.72), Vector3.new(0.88, -0.78, 0.72)
	end
end

local function projectRayToDepth(pCam: Vector3, desiredDepth: number): Vector3
	local zMag = math.max(0.2, -pCam.Z)
	local scale = desiredDepth / zMag
	return Vector3.new(pCam.X * scale, pCam.Y * scale, -desiredDepth)
end

local function stepCustomerReceive(rig: Model, palmWorldCF: CFrame, nodPhase: number)
	local data = getCustomerArmData(rig)
	if not data then
		return
	end
	rig:SetAttribute("SedangMenerima", true)
	local pole = Vector3.new(0.85, -0.78, 0.72)
	local actualPalm = solveArmIK(data.arm, data.torso.CFrame, palmWorldCF, pole)
	releaseCustLastCF = actualPalm
	if data.neck and data.neck.Parent and nodPhase > 0 then
		local nod = -0.22 * math.sin(math.pi * math.clamp(nodPhase, 0, 1))
		data.neck.Transform = CFrame.Angles(nod, 0, 0)
	end
end

local function stepCustomerRelease(now: number)
	local rig = releaseCustRig
	if not rig then
		return
	end
	if not rig.Parent or now >= releaseCustUntil then
		clearCustomerReceiveNow(rig)
		releaseCustRig = nil
		return
	end
	local data = getCustomerArmData(rig)
	if not data then
		clearCustomerReceiveNow(rig)
		releaseCustRig = nil
		return
	end
	local alpha = smoothstep((now - releaseCustStartAt) / math.max(0.05, releaseCustUntil - releaseCustStartAt))
	local torsoCF = data.torso.CFrame
	local restPos = torsoCF:PointToWorldSpace(Vector3.new(1.15, -1.05, -0.15))
	local restCF = palmFrame(restPos, -torsoCF.UpVector, -torsoCF.RightVector, 1)
	local interpCF = releaseCustLastCF:Lerp(restCF, alpha)
	solveArmIK(data.arm, torsoCF, interpCF, Vector3.new(0.85, -0.78, 0.72))
end

local function updatePreSimulation(dt: number)
	if not active then
		return
	end
	local char = localPlayer.Character
	local cam = Workspace.CurrentCamera
	if not char or not char.Parent or not cam then
		return
	end
	if not playerRig or playerRig.char ~= char or not playerRig.hrp.Parent then
		playerRig = buildBodyRig(char)
		poseInitialized = false
	end
	local rig = playerRig
	if not rig then
		return
	end
	if rig.animator and rig.animator.EvaluationThrottled then
		return
	end

	local now = os.clock()
	local clampedDt = math.clamp(dt, 0.001, 0.08)
	local camCF = cam.CFrame
	local halfTanY = math.tan(math.rad(cam.FieldOfView) * 0.5)
	local vp = cam.ViewportSize
	local aspect = math.max(0.5, vp.X / math.max(1, vp.Y))

	local goalTorsoCam, goalLeftCam, goalRightCam, leftPole, rightPole = getCameraRestPose(now, halfTanY, aspect)
	local snapSpeed = 18

	local act = currentAction
	local custPalmForProp: CFrame? = nil

	if act then
		local elapsed = now - act.startAt
		local u = math.clamp(elapsed / math.max(0.05, act.duration), 0, 1)
		if RunService:IsStudio() then
			local freezeU = localPlayer:GetAttribute("_StudioTanganFreezeU")
			if typeof(freezeU) == "number" then
				u = math.clamp(freezeU, 0, 0.99)
				act.startAt = now - u * act.duration
			end
		end

		if act.kind == "pick" then
			-- Fast, fluid reach from bottom corner -> slot -> arc toward tray -> park back.
			-- Inactive hand remains parked at its outer bottom corner (0% UI occlusion).
			snapSpeed = 30
			local pFromRaw = camCF:PointToObjectSpace(act.fromCF.Position)
			local pToRaw = camCF:PointToObjectSpace(act.toCF.Position)
			local pFrom = projectRayToDepth(pFromRaw, 2.85)
			local pTo = projectRayToDepth(pToRaw, 2.65)
			-- Clamp tray drop Y so fingertips + carried bill enter tray cleanly while shoulder stays below bottom border
			pTo = Vector3.new(pTo.X, math.min(pTo.Y, 2.65 * halfTanY * 0.50), pTo.Z)

			local parkPos = if act.useLeft then goalLeftCam.Position else goalRightCam.Position
			local handPos: Vector3
			if u < 0.24 then
				handPos = parkPos:Lerp(pFrom, easeOutCubic(u / 0.24))
			elseif u < 0.80 then
				local f = smoothstep((u - 0.24) / 0.56)
				local liftTowardCam = Vector3.new(0, 0.06, 0.22) * math.sin(math.pi * f)
				handPos = pFrom:Lerp(pTo, f) + liftTowardCam
			else
				local f = smoothstep((u - 0.80) / 0.20)
				handPos = pTo:Lerp(parkPos, f)
			end

			-- Keep shoulder strictly >= 0.72 studs BELOW bottom frustum edge even on chunky Boy/Rthro avatars
			local dTorso = 2.20
			local dSh = dTorso - 0.55
			local yTorso = -(dSh * halfTanY + 0.72)
			local sideOffset = if act.useLeft then 0.85 else -0.85
			local xTorso = math.clamp(handPos.X + sideOffset, -1.65, 1.65)
			goalTorsoCam = topDownTorsoInCam(Vector3.new(xTorso, yTorso, -dTorso))

			local fingerCam = Vector3.new(if act.useLeft then 0.12 else -0.12, 0.90, -0.42).Unit
			local activeHandCF = palmFrame(handPos, fingerCam, -Vector3.zAxis, if act.useLeft then -1 else 1)
			if act.useLeft then
				goalLeftCam = activeHandCF
			else
				goalRightCam = activeHandCF
			end

			if act.held and act.held.obj:IsA("BasePart") then
				local showNote = u >= 0.20 and u <= 0.82
				act.held.obj.Transparency = if showNote then 0 else 1
				local printFace = act.held.obj:FindFirstChild("Cetak")
				if printFace and printFace:IsA("SurfaceGui") then
					printFace.Enabled = showNote
				end
			end

			if u >= 1 then
				currentAction = nil
				cleanupAction(act, true)
			end
		elseif act.kind == "count" then
			-- Crisp counting sweep with right hand entering from bottom-right corner toward the tray;
			-- left hand stays cleanly parked at outer bottom-left corner (0% blocking LCD or bills).
			snapSpeed = 26
			local pTrayRaw = camCF:PointToObjectSpace(act.toCF.Position)
			local pTray = projectRayToDepth(pTrayRaw, 2.65)
			local baseY = math.min(pTray.Y - 0.16, 2.65 * halfTanY * 0.44)
			local enterOut = math.sin(math.pi * math.clamp(u, 0, 1))
			local easeInOut = smoothstep(math.min(1, enterOut * 2.2))
			local sweepX = math.sin(u * math.pi * 4) * 0.22
			local tapZ = math.abs(math.sin(u * math.pi * 4)) * 0.14
			local countPos = Vector3.new(pTray.X + 0.08 + sweepX, baseY, -2.65 + tapZ)
			local rPos = goalRightCam.Position:Lerp(countPos, easeInOut)

			local dTorso = 2.20
			local dSh = dTorso - 0.55
			local yTorso = -(dSh * halfTanY + 0.72)
			local xTorso = math.clamp(rPos.X - 0.72, -0.35, 1.25)
			goalTorsoCam = topDownTorsoInCam(Vector3.new(xTorso, yTorso, -dTorso))

			local fingerCam = Vector3.new(-0.22, 0.88, -0.42).Unit
			goalRightCam = palmFrame(rPos, fingerCam, -Vector3.zAxis, 1)
			if u >= 1 then
				currentAction = nil
				cleanupAction(act, true)
			end
		elseif act.kind == "press" then
			snapSpeed = 30
			local pBtnRaw = camCF:PointToObjectSpace(act.toCF.Position)
			local pBtn = projectRayToDepth(pBtnRaw, 2.35)
			local pressArc = math.sin(math.pi * u)
			local rPos = goalRightCam.Position:Lerp(pBtn + Vector3.new(0, -0.05, -0.10 * pressArc), pressArc)

			local dTorso = 1.95
			local dSh = dTorso - 0.55
			local yTorso = -(dSh * halfTanY + 0.62)
			goalTorsoCam = topDownTorsoInCam(Vector3.new(math.clamp(rPos.X - 0.75, -0.4, 1.2), yTorso, -dTorso))
			goalRightCam = palmFrame(rPos, Vector3.new(-0.18, 0.86, -0.48).Unit, -Vector3.zAxis, 1)
			if u >= 1 then
				currentAction = nil
				cleanupAction(act, true)
			end
		elseif act.kind == "pressPC" then
			-- Right hand enters from lower-right corner in monitor view to press physical PC Power button;
			-- shoulders stay strictly behind camera near plane (+Z_cam = +0.24) so 0 shoulder cap ever shows.
			snapSpeed = 28
			local pBtnRaw = camCF:PointToObjectSpace(act.toCF.Position)
			local pBtn = projectRayToDepth(pBtnRaw, 1.48)
			local parkPos = goalRightCam.Position
			local hoverPos = pBtn + Vector3.new(0.02, -0.04, 0.14)
			local pushPos = pBtn + Vector3.new(0.0, -0.03, -0.05)
			local rPos: Vector3
			if u < 0.42 then
				rPos = parkPos:Lerp(hoverPos, easeOutCubic(u / 0.42))
			elseif u < 0.64 then
				local f = math.sin(math.pi * ((u - 0.42) / 0.22))
				rPos = hoverPos:Lerp(pushPos, f)
			else
				rPos = hoverPos:Lerp(parkPos, smoothstep((u - 0.64) / 0.36))
			end
			goalTorsoCam = CFrame.new(0.28, -1.32, 0.24)
			leftPole = Vector3.new(-0.88, -0.78, 0.72)
			rightPole = Vector3.new(0.88, -0.78, 0.72)
			goalRightCam = palmFrame(rPos, Vector3.new(-0.08, 0.14, -0.98).Unit, -Vector3.yAxis, 1)
			if u >= 1 then
				currentAction = nil
				cleanupAction(act, true)
			end
		elseif act.kind == "touchDesk" then
			-- Gentle reach toward customer slip on desk (right hand) or Paman Hendra's manual book (left hand).
			snapSpeed = 28
			local side = if act.useLeft then -1 else 1
			local pRaw = camCF:PointToObjectSpace(act.toCF.Position)
			local parkPos = if act.useLeft then goalLeftCam.Position else goalRightCam.Position
			local topDown = (currentPhase == "berkas" or currentPhase == "struk" or currentPhase == "laci")
			local pTarget = projectRayToDepth(pRaw, if topDown then 2.15 else 1.52)
			local arc = math.sin(math.pi * u)
			local hPos = parkPos:Lerp(pTarget + Vector3.new(0, 0.03, -0.06 * arc), arc)
			if topDown then
				local dTorso = 1.95
				local dSh = dTorso - 0.55
				local yTorso = -(dSh * halfTanY + 0.66)
				goalTorsoCam = topDownTorsoInCam(Vector3.new(math.clamp(hPos.X - side * 0.72, -1.2, 1.2), yTorso, -dTorso))
				local hCF = palmFrame(hPos, Vector3.new(-side * 0.16, 0.86, -0.48).Unit, -Vector3.zAxis, side)
				if act.useLeft then
					goalLeftCam = hCF
				else
					goalRightCam = hCF
				end
			else
				goalTorsoCam = CFrame.new(side * 0.22, -1.30, 0.26)
				leftPole = Vector3.new(-0.88, -0.78, 0.72)
				rightPole = Vector3.new(0.88, -0.78, 0.72)
				local hCF = palmFrame(hPos, Vector3.new(-side * 0.08, -0.10, -0.99).Unit, -Vector3.yAxis, side)
				if act.useLeft then
					goalLeftCam = hCF
				else
					goalRightCam = hCF
				end
			end
			if u >= 1 then
				currentAction = nil
				cleanupAction(act, true)
			end
		elseif act.kind == "snapPhoto" then
			-- Right hand raises stylized WargaChat phone to photograph the printed receipt on PrinterLoket.
			snapSpeed = 24
			local dPhone = 1.82
			local parkPos = goalRightCam.Position
			local aimPos = Vector3.new(math.min(0.62, dPhone * halfTanY * aspect * 0.36), -dPhone * halfTanY * 0.26, -dPhone)
			local rPos: Vector3
			if u < 0.34 then
				rPos = parkPos:Lerp(aimPos, easeOutCubic(u / 0.34))
			elseif u < 0.68 then
				local settle = math.sin(math.pi * ((u - 0.34) / 0.34)) * 0.02
				rPos = aimPos + Vector3.new(0, settle, 0)
				if u >= 0.44 and not act.flashFired then
					act.flashFired = true
					if act.onFlash then
						task.defer(act.onFlash)
					end
				end
			else
				rPos = aimPos:Lerp(parkPos, smoothstep((u - 0.68) / 0.32))
			end

			local dTorso = 1.90
			local dSh = dTorso - 0.55
			local yTorso = -(dSh * halfTanY + 0.68)
			goalTorsoCam = topDownTorsoInCam(Vector3.new(math.clamp(rPos.X - 0.72, -0.25, 1.1), yTorso, -dTorso))
			goalRightCam = palmFrame(rPos, Vector3.new(-0.14, 0.78, -0.60).Unit, -Vector3.zAxis, 1)
			if u >= 1 then
				currentAction = nil
				cleanupAction(act, true)
			end
		elseif act.kind == "handCash" or act.kind == "handReceipt" then
			-- Over-the-counter handover: shoulders ALWAYS stay behind camera lens (+Z_cam = +0.16),
			-- right arm enters cleanly from bottom-right and meets customer's raised right hand at `meet`.
			snapSpeed = 24
			if not act.customerRig or not act.customerRig.Parent then
				act.customerRig = findCustomerRig(act.customerId)
			end
			act.meetWorld = computeMeetingPoint(act.customerRig)
			local meet = act.meetWorld
			local fwd = baseCF.LookVector
			local up = baseCF.UpVector
			local custRig = act.customerRig
			local custChestWorld: Vector3
			if custRig and custRig.Parent then
				local cTorso = custRig:FindFirstChild("UpperTorso")
				if cTorso and cTorso:IsA("BasePart") then
					custChestWorld = cTorso.CFrame:PointToWorldSpace(Vector3.new(0.42, -0.32, -0.68))
				else
					custChestWorld = baseCF:PointToWorldSpace(Vector3.new(-0.35, 0.65, -4.65))
				end
			else
				custChestWorld = baseCF:PointToWorldSpace(Vector3.new(-0.35, 0.65, -4.65))
			end

			-- Shoulders strictly behind & below camera near plane (+Z_cam = +0.34)
			goalTorsoCam = CFrame.new(0.08, -1.16, 0.34)
			leftPole = Vector3.new(-0.88, -0.78, 0.72)
			rightPole = Vector3.new(0.88, -0.78, 0.72)
			-- Left hand parked low outside lower-left frame
			goalLeftCam = palmFrame(Vector3.new(-1.45, -1.30, -0.85), Vector3.new(0.18, -0.20, -0.96).Unit, -Vector3.yAxis, -1)

			local startHandWorld = camCF:PointToWorldSpace(Vector3.new(0.86, -0.96, -0.88))
			local liftWorld = camCF:PointToWorldSpace(Vector3.new(0.40, -0.52, -1.04))
			local rWorldPos: Vector3
			local rPalmUp: Vector3
			local custTargetPos: Vector3? = nil
			local custNod = 0

			if u < 0.24 then
				local f = easeOutCubic(u / 0.24)
				rWorldPos = startHandWorld:Lerp(liftWorld, f)
				rPalmUp = (-up):Lerp(up, f)
				if act.held then
					act.held.owner = "cashierRight"
					act.held.sizeAlpha = f * 0.35
				end
			elseif u < 0.64 then
				local f = smoothstep((u - 0.24) / 0.40)
				local arc = up * (0.16 * math.sin(math.pi * f))
				rWorldPos = liftWorld:Lerp(meet, f) + arc
				rPalmUp = up

				local custRaise = smoothstep(math.clamp((u - 0.24) / 0.38, 0, 1))
				local custStart = custChestWorld - up * 0.32
				custTargetPos = custStart:Lerp(meet + Vector3.new(0, -0.05, 0) - fwd * 0.08, custRaise)
				if act.held then
					act.held.owner = "cashierRight"
					act.held.sizeAlpha = 0.35 + 0.65 * f
				end
			elseif u < 0.76 then
				local f = smoothstep((u - 0.64) / 0.12)
				rWorldPos = meet + up * (0.03 * math.sin(math.pi * f))
				rPalmUp = up
				custTargetPos = meet - fwd * 0.05
				custNod = f * 0.5
				if act.held then
					act.held.owner = "blend"
					act.held.blendAlpha = f
					act.held.sizeAlpha = 1
				end
			else
				local f = smoothstep((u - 0.76) / 0.24)
				rWorldPos = meet:Lerp(startHandWorld, f)
				rPalmUp = up:Lerp(-up, f)
				custTargetPos = meet:Lerp(custChestWorld, f)
				custNod = 0.5 + 0.5 * f
				if act.held then
					act.held.owner = "customerRight"
					act.held.sizeAlpha = 1
				end
			end

			local rWorldCF = palmFrame(rWorldPos, (fwd - up * 0.14).Unit, rPalmUp, 1)
			goalRightCam = camCF:ToObjectSpace(rWorldCF)

			if custRig and custRig.Parent and custTargetPos then
				local custHandCF = palmFrame(custTargetPos, (-fwd - up * 0.12).Unit, up, 1)
				stepCustomerReceive(custRig, custHandCF, custNod)
				local data = customerRigCache[custRig]
				if data and data.arm.handPart.Parent then
					custPalmForProp = data.arm.handPart.CFrame * CFrame.new(data.arm.palmLocal)
				else
					custPalmForProp = custHandCF
				end
			end

			if u >= 1 then
				currentAction = nil
				if act.kind == "handReceipt" and act.held and act.held.obj:IsA("BasePart") then
					act.held.obj.Transparency = 1
					local sg = act.held.obj:FindFirstChildOfClass("SurfaceGui")
					if sg then
						sg.Enabled = false
					end
				end
				cleanupAction(act, true)
			end
		end
	else
		stepCustomerRelease(now)
	end

	-- Smoothly integrate camera-local torso & palm CFrames
	local alpha = 1 - math.exp(-clampedDt * snapSpeed)
	if not poseInitialized then
		curTorsoCamCF, curLeftCamCF, curRightCamCF = goalTorsoCam, goalLeftCam, goalRightCam
		poseInitialized = true
	else
		curTorsoCamCF = curTorsoCamCF:Lerp(goalTorsoCam, alpha)
		curLeftCamCF = curLeftCamCF:Lerp(goalLeftCam, alpha)
		curRightCamCF = curRightCamCF:Lerp(goalRightCam, alpha)
	end

	-- Place UpperTorso at EXACT camera-anchored world CFrame via Root.Transform (SeatWeld stays intact!)
	local desiredUpperTorsoWorld = camCF * curTorsoCamCF
	local hrpCF = rig.hrp.CFrame
	if rig.root and rig.root.Parent then
		rig.root.Transform = (hrpCF * rig.c0Root):Inverse() * desiredUpperTorsoWorld * rig.restTorsoOffsetInv
	end
	if rig.waist and rig.waist.Parent then
		rig.waist.Transform = CFrame.identity
	end

	local leftTargetWorld = camCF * curLeftCamCF
	local rightTargetWorld = camCF * curRightCamCF

	local solvedLeftPalm = leftTargetWorld
	local solvedRightPalm = rightTargetWorld
	if rig.left then
		solvedLeftPalm = solveArmIK(rig.left, desiredUpperTorsoWorld, leftTargetWorld, leftPole)
	end
	if rig.right then
		solvedRightPalm = solveArmIK(rig.right, desiredUpperTorsoWorld, rightTargetWorld, rightPole)
	end

	-- Update held prop immediately in PreSimulation (and reinforced in RenderStep)
	local liveAct = currentAction
	if liveAct and liveAct.held then
		local cPalm = if liveAct.useLeft then solvedLeftPalm else solvedRightPalm
		placeHeldProp(liveAct.held, cPalm, custPalmForProp)
	end

	local actionTag = if liveAct then liveAct.kind else "idle_" .. currentPhase
	if localPlayer:GetAttribute("KasirTanganAksi") ~= actionTag then
		localPlayer:SetAttribute("KasirTanganAksi", actionTag)
	end
end

local function updateRenderStep()
	if not active then
		return
	end
	enforcePlayerVisibility()
	local act = currentAction
	if not act or not act.held then
		return
	end
	local rig = playerRig
	if not rig then
		return
	end
	local arm = if act.useLeft then rig.left else rig.right
	if not arm or not arm.handPart.Parent then
		return
	end
	local cPalm = arm.handPart.CFrame * CFrame.new(arm.palmLocal)
	local custPalm: CFrame? = nil
	if act.customerRig and act.customerRig.Parent then
		local cData = customerRigCache[act.customerRig]
		if cData and cData.arm.handPart.Parent then
			custPalm = cData.arm.handPart.CFrame * CFrame.new(cData.arm.palmLocal)
		end
	end
	placeHeldProp(act.held, cPalm, custPalm)
end

local function bindCharacter(char: Model)
	for _, c in charConns do
		c:Disconnect()
	end
	table.clear(charConns)
	restorePlayerVisibility()
	playerRig = buildBodyRig(char)
	poseInitialized = false
	for _, d in char:GetDescendants() do
		applyVisibilityToPart(d)
	end
	table.insert(charConns, char.DescendantAdded:Connect(applyVisibilityToPart))
	table.insert(charConns, char.DescendantRemoving:Connect(function(d)
		if d:IsA("BasePart") then
			savedTrans[d] = nil
			savedQuery[d] = nil
		end
	end))
end

function TanganKasir.attach(base: CFrame, folder: Folder)
	if active then
		TanganKasir.detach()
	end
	active = true
	baseCF = base
	deskFolder = folder
	currentPhase = "duduk"
	poseInitialized = false
	local char = localPlayer.Character
	if char then
		bindCharacter(char)
	end
	preSimConn = RunService.PreSimulation:Connect(updatePreSimulation)
	RunService:BindToRenderStep(RENDER_BIND, Enum.RenderPriority.Camera.Value + 14, updateRenderStep)
	localPlayer:SetAttribute("KasirTanganAktif", true)
	localPlayer:SetAttribute("KasirTanganAksi", "idle_duduk")
end

function TanganKasir.detach()
	if not active then
		return
	end
	active = false
	RunService:UnbindFromRenderStep(RENDER_BIND)
	if preSimConn then
		preSimConn:Disconnect()
		preSimConn = nil
	end
	for _, c in charConns do
		c:Disconnect()
	end
	table.clear(charConns)

	if currentAction then
		local act = currentAction
		currentAction = nil
		cleanupAction(act, false)
	end
	if releaseCustRig then
		clearCustomerReceiveNow(releaseCustRig)
		releaseCustRig = nil
	end
	resetRigJoints(playerRig)
	playerRig = nil
	deskFolder = nil
	restorePlayerVisibility()
	localPlayer:SetAttribute("KasirTanganAktif", nil)
	localPlayer:SetAttribute("KasirTanganAksi", nil)
end

function TanganKasir.setPhase(phaseName: string, customerId: string?)
	if currentPhase ~= phaseName then
		currentPhase = phaseName
		-- Allow immediate clean snap into new phase's safe camera-relative anchor
		poseInitialized = false
	end
	if customerId ~= nil then
		activeCustomerId = customerId
	end
end

function TanganKasir.setCustomer(customerId: string?, counterIndex: number?)
	activeCustomerId = customerId
	if counterIndex then
		activeCounterIndex = counterIndex
	end
end

function TanganKasir.isBusyHandover(): boolean
	local act = currentAction
	return act ~= nil and (act.kind == "handCash" or act.kind == "handReceipt")
end

function TanganKasir.getHandoverProgress(): number
	local act = currentAction
	if not act or (act.kind ~= "handCash" and act.kind ~= "handReceipt") then
		return 0
	end
	return math.clamp((os.clock() - act.startAt) / math.max(0.05, act.duration), 0, 1)
end

-- First-person eye CFrame positioned cleanly at ~1.35 studs behind the palm-to-palm meeting point
-- so the real R15 right arm enters from bottom-right with shoulders behind the lens and meets customer's hand center-frame.
function TanganKasir.getHandoverView(aspect: number): (CFrame?, number?, Vector3?)
	local act = currentAction
	if not active or not act or (act.kind ~= "handCash" and act.kind ~= "handReceipt") then
		return nil, nil, nil
	end
	local meet = act.meetWorld
	local meetLocal = baseCF:PointToObjectSpace(meet)
	local eyeLocal = Vector3.new(
		math.clamp(meetLocal.X + 0.08, -0.35, 0.45),
		math.clamp(meetLocal.Y + 0.74, 1.52, 2.04),
		meetLocal.Z + 1.18
	)
	local aimLocal = Vector3.new(
		meetLocal.X * 0.55,
		math.clamp(meetLocal.Y - 0.02, 0.75, 1.32),
		meetLocal.Z - 1.35
	)
	local eye = baseCF:PointToWorldSpace(eyeLocal)
	local aim = baseCF:PointToWorldSpace(aimLocal)
	local fov = if aspect < 1.65 then 66 else 60
	return CFrame.lookAt(eye, aim), fov, aim
end

function TanganKasir.pickNote(notePart: BasePart, fromCF: CFrame, toCF: CFrame, reverse: boolean, useLeft: boolean)
	if not active or isCalm() then
		notePart:Destroy()
		return
	end
	if currentAction and (currentAction.kind == "handCash" or currentAction.kind == "handReceipt") then
		notePart:Destroy()
		return
	end
	if currentAction then
		cleanupAction(currentAction, false)
		currentAction = nil
	end
	notePart.CFrame = fromCF
	notePart.Transparency = 1
	notePart.Parent = deskFolder or Workspace
	local leftHand = useLeft and not reverse
	-- Bill printed on NormalId.Back (+Z). Keep printed face facing camera while pinched under fingertips.
	local grip = if leftHand
		then CFrame.fromMatrix(Vector3.new(0.08, -0.22, 0), Vector3.new(0, 0, -1), Vector3.new(0, -1, 0), Vector3.new(-1, 0, 0))
		else CFrame.fromMatrix(Vector3.new(-0.08, -0.22, 0), Vector3.new(0, 0, 1), Vector3.new(0, -1, 0), Vector3.new(1, 0, 0))
	currentAction = {
		kind = "pick",
		startAt = os.clock(),
		duration = if reverse then 0.28 else 0.32,
		useLeft = leftHand,
		fromCF = fromCF,
		toCF = toCF,
		customerId = nil,
		customerRig = nil,
		held = {
			kind = "part",
			obj = notePart,
			owner = if leftHand then "cashierLeft" else "cashierRight",
			blendAlpha = 0,
			gripCashier = grip,
			gripCustomer = grip,
			sheetStartSize = nil,
			sheetEndSize = nil,
			sizeAlpha = 1,
		},
		destroyPropOnEnd = true,
		onDone = nil,
		doneFired = false,
		meetWorld = toCF.Position,
	}
end

function TanganKasir.countTray(trayCF: CFrame)
	if not active or isCalm() then
		return
	end
	if currentAction and (currentAction.kind == "handCash" or currentAction.kind == "handReceipt") then
		return
	end
	if currentAction then
		cleanupAction(currentAction, false)
		currentAction = nil
	end
	currentAction = {
		kind = "count",
		startAt = os.clock(),
		duration = 0.54,
		useLeft = false,
		fromCF = trayCF,
		toCF = trayCF,
		customerId = nil,
		customerRig = nil,
		held = nil,
		destroyPropOnEnd = false,
		onDone = nil,
		doneFired = false,
		meetWorld = trayCF.Position,
	}
end

function TanganKasir.pressPrinter(buttonCF: CFrame)
	if not active or isCalm() then
		return
	end
	if currentAction and (currentAction.kind == "handCash" or currentAction.kind == "handReceipt") then
		return
	end
	if currentAction then
		cleanupAction(currentAction, false)
		currentAction = nil
	end
	currentAction = {
		kind = "press",
		startAt = os.clock(),
		duration = 0.22,
		useLeft = false,
		fromCF = buttonCF,
		toCF = buttonCF,
		customerId = nil,
		customerRig = nil,
		held = nil,
		destroyPropOnEnd = false,
		onDone = nil,
		doneFired = false,
		meetWorld = buttonCF.Position,
	}
end

function TanganKasir.pressPCPower(buttonCF: CFrame, onDone: (() -> ())?)
	if not active or isCalm() then
		if onDone then
			task.defer(onDone)
		end
		return
	end
	if currentAction and (currentAction.kind == "handCash" or currentAction.kind == "handReceipt") then
		if onDone then
			task.defer(onDone)
		end
		return
	end
	if currentAction then
		cleanupAction(currentAction, false)
		currentAction = nil
	end
	currentAction = {
		kind = "pressPC",
		startAt = os.clock(),
		duration = 0.34,
		useLeft = false,
		fromCF = buttonCF,
		toCF = buttonCF,
		customerId = nil,
		customerRig = nil,
		held = nil,
		destroyPropOnEnd = false,
		onDone = onDone,
		doneFired = false,
		meetWorld = buttonCF.Position,
	}
end

function TanganKasir.touchDeskItem(targetCF: CFrame, useLeft: boolean?, onDone: (() -> ())?)
	if not active or isCalm() then
		if onDone then
			task.defer(onDone)
		end
		return
	end
	if currentAction and (currentAction.kind == "handCash" or currentAction.kind == "handReceipt") then
		if onDone then
			task.defer(onDone)
		end
		return
	end
	if currentAction then
		cleanupAction(currentAction, false)
		currentAction = nil
	end
	currentAction = {
		kind = "touchDesk",
		startAt = os.clock(),
		duration = 0.30,
		useLeft = useLeft == true,
		fromCF = targetCF,
		toCF = targetCF,
		customerId = nil,
		customerRig = nil,
		held = nil,
		destroyPropOnEnd = false,
		onDone = onDone,
		doneFired = false,
		meetWorld = targetCF.Position,
	}
end

-- Bangun prop HP fiktif WargaChat (tanpa merek asli) untuk gestur foto struk.
local function buildReceiptCameraPhone(): Model
	local phone = Instance.new("Model")
	phone.Name = "HPFotoStruk"

	local body = Instance.new("Part")
	body.Name = "BodiHP"
	body.Size = Vector3.new(0.46, 0.86, 0.055)
	body.Color = Color3.fromHex("163632")
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide, body.CanQuery, body.CanTouch, body.CastShadow = false, false, false, false
	body.Parent = phone
	phone.PrimaryPart = body

	local bezel = Instance.new("Part")
	bezel.Name = "LisHP"
	bezel.Size = Vector3.new(0.48, 0.88, 0.036)
	bezel.Color = Color3.fromHex("D9B058")
	bezel.Material = Enum.Material.Metal
	bezel.Anchored = true
	bezel.CanCollide, bezel.CanQuery, bezel.CanTouch, bezel.CastShadow = false, false, false, false
	bezel.CFrame = body.CFrame * CFrame.new(0, 0, -0.008)
	bezel.Parent = phone

	local lens = Instance.new("Part")
	lens.Name = "LensaKamera"
	lens.Shape = Enum.PartType.Cylinder
	lens.Size = Vector3.new(0.024, 0.12, 0.12)
	lens.Color = Color3.fromHex("0B1718")
	lens.Material = Enum.Material.Glass
	lens.Anchored = true
	lens.CanCollide, lens.CanQuery, lens.CanTouch, lens.CastShadow = false, false, false, false
	lens.CFrame = body.CFrame * CFrame.new(-0.11, 0.28, -0.032) * CFrame.Angles(0, math.pi * 0.5, 0)
	lens.Parent = phone

	local sg = Instance.new("SurfaceGui")
	sg.Name = "LayarKameraHP"
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(180, 320)
	sg.LightInfluence = 0
	sg.Active = false
	sg.Parent = body

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromHex("0D2623")
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local preview = Instance.new("Frame")
	preview.Position = UDim2.fromOffset(14, 34)
	preview.Size = UDim2.fromOffset(152, 206)
	preview.BackgroundColor3 = Color3.fromHex("FAF2D6")
	preview.BorderSizePixel = 0
	preview.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("39C483")
	stroke.Thickness = 4
	stroke.Parent = preview

	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.fromOffset(180, 28)
	hdr.Position = UDim2.fromOffset(0, 4)
	hdr.BackgroundTransparency = 1
	hdr.Font = Enum.Font.GothamBold
	hdr.TextSize = 15
	hdr.TextColor3 = Color3.fromHex("8AF5BF")
	hdr.Text = "WargaChat"
	hdr.AutoLocalize = false
	hdr.Parent = bg

	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromOffset(140, 44)
	tag.Position = UDim2.fromOffset(6, 78)
	tag.BackgroundTransparency = 1
	tag.Font = Enum.Font.GothamBlack
	tag.TextSize = 22
	tag.TextColor3 = Color3.fromHex("163632")
	tag.Text = "STRUK\nLUNAS"
	tag.AutoLocalize = false
	tag.Parent = preview

	local shutter = Instance.new("Frame")
	shutter.Size = UDim2.fromOffset(44, 44)
	shutter.Position = UDim2.fromOffset(68, 256)
	shutter.BackgroundColor3 = Color3.fromHex("FFF9E6")
	shutter.BorderSizePixel = 0
	shutter.Parent = bg
	local shCorner = Instance.new("UICorner")
	shCorner.CornerRadius = UDim.new(0.5, 0)
	shCorner.Parent = shutter

	phone.WorldPivot = body.CFrame
	return phone
end

function TanganKasir.snapReceiptPhoto(sheetCF: CFrame, onFlash: (() -> ())?, onDone: (() -> ())?)
	if not active or isCalm() then
		if onFlash then
			task.defer(onFlash)
		end
		if onDone then
			task.defer(onDone)
		end
		return
	end
	if currentAction and (currentAction.kind == "handCash" or currentAction.kind == "handReceipt") then
		if onFlash then
			task.defer(onFlash)
		end
		if onDone then
			task.defer(onDone)
		end
		return
	end
	if currentAction then
		cleanupAction(currentAction, false)
		currentAction = nil
	end
	local phone = buildReceiptCameraPhone()
	phone.Parent = deskFolder or Workspace
	-- Phone screen (+Z) faces cashier camera while gripped along right palm (-X = palm normal).
	local gripPhone = CFrame.fromMatrix(
		Vector3.new(-0.14, -0.12, 0.02),
		Vector3.new(0, 0, -1),
		Vector3.new(0, -1, 0),
		Vector3.new(-1, 0, 0)
	)
	currentAction = {
		kind = "snapPhoto",
		startAt = os.clock(),
		duration = 0.88,
		useLeft = false,
		fromCF = sheetCF,
		toCF = sheetCF,
		customerId = nil,
		customerRig = nil,
		held = {
			kind = "model",
			obj = phone,
			owner = "cashierRight",
			blendAlpha = 0,
			gripCashier = gripPhone,
			gripCustomer = gripPhone,
			sheetStartSize = nil,
			sheetEndSize = nil,
			sizeAlpha = 1,
		},
		destroyPropOnEnd = true,
		onFlash = onFlash,
		flashFired = false,
		onDone = onDone,
		doneFired = false,
		meetWorld = sheetCF.Position,
	}
end

function TanganKasir.handCash(bundleModel: Model, fromCF: CFrame, customerId: string?, onDone: (() -> ())?)
	if not active or isCalm() then
		if bundleModel.Parent then
			bundleModel:Destroy()
		end
		if onDone then
			task.defer(onDone)
		end
		return
	end
	if currentAction then
		cleanupAction(currentAction, true)
		currentAction = nil
	end
	local custRig = findCustomerRig(customerId)
	local meet = computeMeetingPoint(custRig)
	bundleModel.Parent = deskFolder or Workspace
	-- Bills lie flat across upturned palm (-X = up), keeping identical world orientation on transfer.
	local gripCash = CFrame.fromMatrix(
		Vector3.new(-0.08, -0.08, 0),
		Vector3.new(0, 0, -1),
		Vector3.new(0, -1, 0),
		Vector3.new(-1, 0, 0)
	)
	local gripCust = CFrame.fromMatrix(
		Vector3.new(-0.08, -0.08, 0),
		Vector3.new(0, 0, 1),
		Vector3.new(0, 1, 0),
		Vector3.new(-1, 0, 0)
	)
	currentAction = {
		kind = "handCash",
		startAt = os.clock(),
		duration = 1.08,
		useLeft = false,
		fromCF = fromCF,
		toCF = CFrame.new(meet),
		customerId = customerId or activeCustomerId,
		customerRig = custRig,
		held = {
			kind = "model",
			obj = bundleModel,
			owner = "cashierRight",
			blendAlpha = 0,
			gripCashier = gripCash,
			gripCustomer = gripCust,
			sheetStartSize = nil,
			sheetEndSize = nil,
			sizeAlpha = 0,
		},
		destroyPropOnEnd = true,
		onDone = onDone,
		doneFired = false,
		meetWorld = meet,
	}
end

function TanganKasir.handReceipt(sheet: BasePart, fromCF: CFrame, customerId: string?, onDone: () -> ())
	if not active or isCalm() then
		task.defer(onDone)
		return
	end
	if currentAction then
		cleanupAction(currentAction, true)
		currentAction = nil
	end
	local custRig = findCustomerRig(customerId)
	local meet = computeMeetingPoint(custRig)
	local startSize = sheet.Size
	local endSize = Vector3.new(1.02, 1.14, startSize.Z)
	-- Receipt printed on NormalId.Back (+Z); angled gently upward for legibility, zero flip on handoff.
	local gripCash = CFrame.fromMatrix(
		Vector3.new(-0.10, -0.16, 0),
		Vector3.new(0, 0, -1),
		Vector3.new(0, -1, 0),
		Vector3.new(-1, 0, 0)
	) * CFrame.Angles(0.32, 0, 0)
	local gripCust = CFrame.fromMatrix(
		Vector3.new(-0.10, -0.10, 0),
		Vector3.new(0, 0, 1),
		Vector3.new(0, 1, 0),
		Vector3.new(-1, 0, 0)
	) * CFrame.Angles(0.32, 0, 0)
	currentAction = {
		kind = "handReceipt",
		startAt = os.clock(),
		duration = 1.08,
		useLeft = false,
		fromCF = fromCF,
		toCF = CFrame.new(meet),
		customerId = customerId or activeCustomerId,
		customerRig = custRig,
		held = {
			kind = "part",
			obj = sheet,
			owner = "cashierRight",
			blendAlpha = 0,
			gripCashier = gripCash,
			gripCustomer = gripCust,
			sheetStartSize = startSize,
			sheetEndSize = endSize,
			sizeAlpha = 0,
		},
		destroyPropOnEnd = false,
		onDone = onDone,
		doneFired = false,
		meetWorld = meet,
	}
end

return TanganKasir
