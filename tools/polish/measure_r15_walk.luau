--!strict
-- Read-only Studio Play client probe. Stand beside a route, wait until the
-- subject is on a straight segment, change targetName if needed, then run.
local targetName = "" -- e.g. "NPC_p1_c1", "KasirNPC_P1_C2" or "Warga_18_GangMawar"
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera
local map = workspace:FindFirstChild("Map")
local env = map and map:FindFirstChild("Environment")
local crowd = env and env:FindFirstChild("WargaAmbient")
local clients = workspace:FindFirstChild("ClientCustomerPool")
assert(RunService:IsRunning() and RunService:IsClient() and camera and clients and crowd, "Perlu klien Play")
local found: Model? = nil
local closest = math.huge
for _, folder in {clients, crowd} do
	for _, rig in folder:GetChildren() do
		if not rig:IsA("Model") then continue end
		local tag = rig:GetAttribute("AmbientMode")
		local walker = tag == "patrol" or tag == "loop" or tag == "jog"
		if rig.Name ~= targetName and not (targetName == "" and walker) then continue end
		local dist = (camera.CFrame.Position-rig:GetPivot().Position).Magnitude
		if dist < closest then
			closest = dist
			found = rig
		end
	end
end
assert(found, "Rig tak ditemukan")
local rig = found :: Model
local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
local foot = rig:FindFirstChild("RightFoot") :: BasePart
local hand = rig:FindFirstChild("LeftHand") :: BasePart
assert(root and foot and hand, "Perlu R15")
local probe = RaycastParams.new()
probe.RespectCanCollide = true
local start = os.clock()
local last = root.Position
local travel, samples, hits, stance, below, slip, distance = 0, 0, 0, 0, 0, 0, 0
local maxLeg, minLeg, maxArm, minArm = -math.huge, math.huge, -math.huge, math.huge
local maxClearance, minClearance = -math.huge, math.huge
local previousFlat: Vector3? = nil
local previousLook: Vector3? = nil
local flat = Vector3.new(1, 0, 1)
repeat
	RunService.PostSimulation:Wait()
	if not rig.Parent then break end
	local cf = root.CFrame
	local delta = ((cf.Position - last)*flat).Magnitude
	samples += 1
	travel += delta
	last = cf.Position
	local z = cf:PointToObjectSpace(foot.Position).Z
	local a = cf:PointToObjectSpace(hand.Position).Z
	maxLeg, minLeg = math.max(maxLeg,z), math.min(minLeg,z)
	maxArm, minArm = math.max(maxArm,a), math.min(minArm,a)
	local hit = workspace:Raycast(foot.Position + Vector3.yAxis, -Vector3.yAxis*3, probe)
	local fc = foot.CFrame
	local p: Vector3? = nil
	if hit and hit.Instance.Anchored and hit.Normal.Y > 0.95 then
		hits += 1
		local half = foot.Size*0.5
		local height = math.abs(fc.UpVector.Y)*half.Y + math.abs(fc.LookVector.Y)*half.Z
			+ math.abs(fc.RightVector.Y)*half.X
		local clearance = foot.Position.Y - height - hit.Position.Y
		maxClearance, minClearance = math.max(maxClearance,clearance), math.min(minClearance,clearance)
		if clearance < -0.05 then below += 1 end
		if math.abs(clearance) < 0.06 and fc.UpVector.Y > 0.99 and delta > 0.01 then
			p = foot.Position
			if previousFlat and previousLook and previousLook:Dot(cf.LookVector) > 0.9999 then
				stance += 1
				slip += ((p - previousFlat)*flat).Magnitude
				distance += delta
			end
		end
	end
	previousFlat, previousLook = p, cf.LookVector
until os.clock()-start > 1.6
return {
	name = rig.Name, samples = samples, travelStuds = travel, seconds = os.clock()-start,
	footRangeStuds = maxLeg-minLeg, handRangeStuds = maxArm-minArm,
	groundSamples = hits, belowMinus005 = below,
	minClearance = if hits > 0 then minClearance else nil,
	maxClearance = if hits > 0 then maxClearance else nil,
	flatStancePairs = stance,
	flatStanceSlipPercent = if distance > 0 then 100*slip/distance else nil,
}
