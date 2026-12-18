--!strict
-- Pemain tetap digerakkan Roblox. Pose ini hanya untuk R15 visual lokal.
-- Fase diturunkan dari jarak di tanah, sehingga satu langkah selalu membawa
-- badan sejauh ayunan kaki tumpu, termasuk saat melambat atau FPS berubah.
local Payung = require(script.Parent.Payung)
local Stride = {}
local tau = math.pi * 2
local up = Vector3.yAxis
local probe = RaycastParams.new()
probe.RespectCanCollide = true
probe.IgnoreWater = true

type Joint = AnimationConstraint | Motor6D
export type Driver = {
	root: BasePart,
	hand: BasePart?,
	joints: { [string]: Joint },
	hip: number,
	restLift: number,
	halfWidth: number,
	upper: number,
	lower: number,
	radius: number,
	sole: number,
	seed: number,
	last: Vector3?,
	phase: number,
	blend: number,
	ground: number?,
	rightFloor: number?,
	leftFloor: number?,
	rayAt: number,
	payung: Model?,
	carry: number,
}

local function offset(joint: Joint, parent: boolean): Vector3
	if joint:IsA("AnimationConstraint") then
		local attachment = if parent then joint.Attachment0 else joint.Attachment1
		return if attachment then attachment.Position else Vector3.zero
	end
	return if parent then joint.C0.Position else joint.C1.Position
end

-- Some older builders treated every limb without a JointInstance as a
-- detached prop and welded it to the head. Preserve all real accessory welds.
function Stride.bind(rig: Model, hip: number): Driver?
	local root = rig:FindFirstChild("HumanoidRootPart")
	local foot = rig:FindFirstChild("RightFoot")
	if not (root and root:IsA("BasePart") and foot and foot:IsA("BasePart")) then
		return nil
	end
	local nodes = rig:GetDescendants()
	local joints: { [string]: Joint } = {}
	local limbs: { [BasePart]: boolean } = {}
	for _, item in nodes do
		if item:IsA("AnimationConstraint") or item:IsA("Motor6D") then
			joints[item.Name] = item
			if item:IsA("AnimationConstraint") then
				local limb = item.Attachment1 and item.Attachment1.Parent
				if limb and limb:IsA("BasePart") then limbs[limb] = true end
			elseif item.Part1 then
				limbs[item.Part1] = true
			end
		end
	end
	for _, item in nodes do
		if item:IsA("WeldConstraint") and item.Part1 and limbs[item.Part1]
			and (item.Name:sub(1,9) == "AutoWeld_" or item.Part0 == root or (item.Part0 and limbs[item.Part0])) then
			item.Enabled = false
		end
	end
	for _, name in { "Root", "Waist", "Neck", "RightHip", "LeftHip", "RightKnee", "LeftKnee",
		"RightAnkle", "LeftAnkle", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "RightWrist" } do
		if not joints[name] then
			return nil
		end
	end
	local h, k, a = joints.RightHip, joints.RightKnee, joints.RightAnkle
	local upper = (offset(h, false) - offset(k, true)).Magnitude
	local lower = (offset(k, false) - offset(a, true)).Magnitude
	if math.min(upper, lower) < 0.1 then
		return nil
	end
	-- Ambient waypoints include MeasuredHipOffset from the *posed* prefab.
	-- Recover the straight leg's own root-to-sole height once, after scaling.
	-- Applying the difference at Root keeps both the waypoints and the
	-- ground ray origins in their original frame of reference.
	local sole = offset(a, false).Y + foot.Size.Y * 0.5
	local pelvis = offset(joints.Root, false).Y - offset(joints.Root, true).Y - offset(h, true).Y
	local restLift = pelvis + upper + lower + sole - hip
	local seed = 0
	for i = 1, #rig.Name do
		seed += string.byte(rig.Name, i)
	end
	return {
		root = root, hand = rig:FindFirstChild("RightHand") :: BasePart?, joints = joints,
		hip = hip, restLift = restLift, halfWidth = offset(h, true).X, upper = upper, lower = lower,
		radius = foot.Size.Z * 0.5, sole = sole,
		seed = seed, last = nil, phase = (seed % 17) / 17, blend = 0,
		ground = nil, leftFloor = nil, rightFloor = nil, rayAt = 0, payung = nil, carry = 0,
	}
end

function Stride.reset(d: Driver?)
	if not d then return end
	if d.payung then
		d.payung:Destroy()
		d.payung = nil
	end
	d.last, d.ground = nil, nil
	d.leftFloor, d.rightFloor = nil, nil
	d.blend, d.carry, d.rayAt = 0, 0, 0
	for _, joint in d.joints do
		joint.Transform = CFrame.identity
	end
end

-- Signed ankle travel relative to the pelvis, heel rise, toe pitch.
-- A planted foot moves back at exactly the same speed as the body moves
-- forward. Cubic return matches that velocity at lift-off and heel strike.
local function footPath(d: Driver, phase: number, stride: number, jogging: boolean): (number, number, number)
	local stance = if jogging then 0.336 else 0.51
	local span = stride * stance
	local z, lift, angle
	if phase <= stance then
		local t = phase / stance
		z = span * (0.5 - t)
		lift = 0
		angle = 0.29 * math.max(0, 1 - 3.7 * t)^2 - 0.53 * math.max(0, 3.8*t - 2.8)^2
	else
		local t = (phase - stance) / (1 - stance)
		z = span * (t*t*(3 - 2*t) - 0.5) - stride*(1-stance)*t*(1-t)*(1-2*t)
		lift = math.sin(math.pi*t) * (if jogging then 0.5 else 0.18) * (1.5 - t)
		angle = -0.53 * (1-t) + 0.29*t - 0.22 * math.sin(tau*t)
	end
	angle *= d.blend
	-- Pivot around the heel or toe, not through the floor.
	local tip = math.sign(angle)*d.radius
	return z*d.blend - tip*(1-math.cos(angle)) - d.sole*math.sin(angle),
		lift*d.blend + tip*math.sin(angle) - d.sole*(1-math.cos(angle)), angle
end

local function bend(
	d: Driver, hip: Joint, knee: Joint, ankle: Joint,
	forward: number, down: number, pitch: number, twist: number, sway: number
)
	-- Two links in the sagittal plane. Positive X sends the knee forward
	-- on Roblox's -Z axis. Stay on one branch even at full extension.
	local a, b = d.upper, d.lower
	local length = math.sqrt(down*down + sway*sway)
	local reach = math.sqrt(length*length + forward*forward)
	local thigh = math.atan2(forward, length) + math.acos(math.clamp((a*a+reach*reach-b*b) / (2*a*reach), -1, 1))
	local shin = -math.acos(math.clamp((reach*reach-a*a-b*b) / (2*a*b), -1, 1))
	local roll = math.atan2(-sway, down)
	hip.Transform = CFrame.Angles(0,-twist,0) * CFrame.Angles(0,0,roll) * CFrame.Angles(thigh,0,0)
	knee.Transform = CFrame.Angles(shin,0,0)
	ankle.Transform = CFrame.Angles(-thigh-shin,0,0) * CFrame.Angles(0,0,-roll) * CFrame.Angles(pitch,0,0)
end

local function groundAt(pos: Vector3, expected: number): number
	local from = Vector3.new(pos.X, expected + 1.05, pos.Z)
	local hit = workspace:Raycast(from, -up * 2.1, probe)
	if hit and hit.Normal.Y > 0.72 and hit.Instance.Anchored and hit.Instance.Transparency < 1 then
		return hit.Position.Y
	end
	return expected
end

local function animate(d: Driver, now: number, jogging: boolean, stride: number, probeFeet: boolean)
	local j = d.joints
	local p, weight = d.phase, d.blend
	local extent = d.upper + d.lower
	local beat = p*tau
	local yaw = 0.115 * math.cos(beat + 0.06) * weight
	local sway = 0.058 * math.sin(beat) * weight
	local rz, rh, ra = footPath(d, p, stride, jogging)
	local lz, lh, la = footPath(d, (p + 0.5) % 1, stride, jogging)
	local floor = d.root.Position.Y - d.hip
	if probeFeet then
		local cf = d.root.CFrame
		d.rightFloor = groundAt(cf:PointToWorldSpace(Vector3.new(d.halfWidth,0,-rz)), floor)
		d.leftFloor = groundAt(cf:PointToWorldSpace(Vector3.new(-d.halfWidth,0,-lz)), floor)
	end
	rh += math.clamp((d.rightFloor or floor) - floor, -0.28, 0.28)
	lh += math.clamp((d.leftFloor or floor) - floor, -0.28, 0.28)
	local shift = d.halfWidth * math.sin(yaw)
	rz -= shift
	lz += shift
	-- Vault over the stance leg. Keep both ankles in reach to avoid a
	-- floating support foot when the root is at the top of its arc.
	local reach2 = (extent - 0.008)^2 - sway*sway
	local bob = if jogging then 0.143 + 0.068*math.cos(beat*2 - 1.35) else 0.115 + 0.078*math.cos(beat*2 + 0.06)
	local drop = math.max(
		bob*weight + 0.009,
		extent-rh-math.sqrt(math.max(0, reach2-rz*rz)),
		extent-lh-math.sqrt(math.max(0, reach2-lz*lz))
	)
	j.Root.Transform = CFrame.new(sway, d.restLift-drop, 0) * CFrame.Angles(0,yaw,0)
	bend(d, j.RightHip,j.RightKnee,j.RightAnkle, rz, extent-drop-rh, ra, yaw, sway)
	bend(d, j.LeftHip,j.LeftKnee,j.LeftAnkle, lz, extent-drop-lh, la, yaw, sway)

	local breath = math.sin(now*2.15 + d.seed)
	local twist = -0.1 * math.cos(beat + 0.24) * weight
	local lean = (if jogging then -0.18 else -0.061) * weight + 0.012*breath
	local roll = -0.036*math.sin(beat)*weight
	j.Waist.Transform = CFrame.Angles(lean, twist-yaw, roll)
	j.Neck.Transform = CFrame.Angles(-lean*0.74 + 0.018*breath, -twist*0.82, -roll*0.7)
	local swing = math.cos(beat - 0.31)*weight
	local amplitude = if jogging then 0.73 else 0.46
	local elbow = 0.135 + weight*(if jogging then 1.02 else 0.2)
	j.LeftShoulder.Transform = CFrame.Angles(-0.06 + amplitude*swing, 0, -0.067 - 0.014*breath)
	j.LeftElbow.Transform = CFrame.Angles(elbow + 0.11*swing,0,0)
	-- Selama kontak di meja, tangan kanan mengikuti uang atau struk (dikendalikan TanganKasir).
	local rig = d.root.Parent
	if rig and rig:GetAttribute("SedangMenerima") then
		if not rig:GetAttribute("PoseLeherManual") then
			j.Neck.Transform = j.Neck.Transform * CFrame.Angles(-0.09, 0, 0)
		end
		return
	end
	local carry = d.carry
	j.RightShoulder.Transform = CFrame.Angles(-0.07 - amplitude*swing, 0, 0.072 + 0.012*breath)
		:Lerp(CFrame.Angles(0.34 - lean, -twist, 0.02), carry)
	j.RightElbow.Transform = CFrame.Angles((elbow - 0.11*swing)*(1-carry) + carry*1.18,0,0)
	j.RightWrist.Transform = CFrame.Angles(-0.124*carry,0,0)
end

function Stride.step(d: Driver, cf: CFrame, dt: number, now: number, jog: boolean, rain: boolean, near: boolean)
	local pos = cf.Position
	local delta = pos - (d.last or pos)
	local travel = math.sqrt(delta.X*delta.X + delta.Z*delta.Z)
	d.last = pos
	local stride = (d.upper+d.lower) * (if jog then 3.3 else 2.46)
	d.phase = (d.phase + travel/stride) % 1
	local target = if travel > 0.001 then 1 else 0
	d.blend += (target - d.blend)*(1-math.exp(-dt*18))
	if rain and near then
		d.carry = math.min(1, d.carry + dt*4.3)
		if d.carry >= 0.94 and not d.payung and d.hand then
			d.payung = Payung.make(d.hand, d.hip, d.seed)
		end
	else
		if d.payung then
			d.payung:Destroy()
			d.payung = nil
		end
		d.carry = math.max(0, d.carry-dt*4.3)
	end
	local floor = pos.Y - d.hip
	local sample = near and now >= d.rayAt
	if sample then
		d.rayAt = now + (if target == 1 then 0.055 else 0.55)
		d.ground = groundAt(pos, floor)
	elseif not near then
		d.ground = nil
		d.leftFloor, d.rightFloor = nil, nil
	end
	local y = (d.ground or floor) + d.hip
	local root = d.root
	if delta.Magnitude < 3 and (root.Position - pos).Magnitude < 3 then
		y = root.Position.Y + (y-root.Position.Y) * (1-math.exp(-dt*22))
	end
	-- Move only the anchored root. PivotTo on the entire character can
	-- restore cached part offsets over the freshly evaluated joint pose.
	root.CFrame = cf + up*(y-pos.Y)
	animate(d, now, jog, stride, sample)
end

return Stride
