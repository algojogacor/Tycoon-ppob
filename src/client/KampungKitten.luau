--!strict
-- Si Oyen di sisi Bang Miaw. Aset asli hanya disembunyikan di client saat rig terpasang.
-- Dua tempat tidur di atas batu bundaran, terhubung lewat sisi dalam kanstin.
local Kitten = {}
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local ginger = Color3.fromRGB(236, 136, 58)
local cinnamon = Color3.fromRGB(175, 76, 34)
local cream = Color3.fromRGB(255, 231, 191)
local pink = Color3.fromRGB(233, 130, 117)
local dark = Color3.fromRGB(56, 33, 27)

local function ease(t: number): number
	local u = math.clamp(t, 0, 1)
	return u * u * (3 - 2 * u)
end

function Kitten.new(source: BasePart)
	local home = source.Position - V(0, source.Size.Y * 0.5, 0)
	local path = V(-3.6, 0, 3.2)
	local facing = math.atan2(-path.X, -path.Z)
	local rig = Instance.new("Model")
	rig.Name = "OyenKalungHijau"
	local parts: { BasePart } = {}
	local poses: { CFrame } = {}
	local hidden: { [BasePart]: number } = {}
	local previous = -1
	local started = os.clock()

	local function shape(name: string, size: Vector3, tint: Color3, wedge: boolean?): number
		local piece: BasePart
		if wedge then
			piece = Instance.new("WedgePart")
		else
			local p = Instance.new("Part")
			-- Bentuk lonjong harus mempertahankan tiga skala yang berbeda.
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
			piece = p
		end
		piece.Name = name
		piece.Size, piece.Color = size, tint
		piece.Material = Enum.Material.SmoothPlastic
		piece.Anchored = true
		piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
		piece.CastShadow = name == "Badan" or name == "Kepala"
		piece.Parent = rig
		table.insert(parts, piece)
		table.insert(poses, CFrame.identity)
		return #parts
	end

	local torso = shape("Badan", V(0.85, 0.67, 1.24), ginger)
	local chest = shape("Dada", V(0.67, 0.56, 0.53), cream)
	local collar = shape("Kalung", V(0.69, 0.27, 0.62), Color3.fromRGB(16, 121, 83))
	local bell = shape("Lonceng", V(0.135, 0.135, 0.135), Color3.fromRGB(255, 201, 56))
	local head = shape("Kepala", V(0.86, 0.72, 0.73), ginger)
	local nose = shape("Hidung", V(0.092, 0.075, 0.071), pink)
	local face: { [number]: CFrame } = {}
	local eyes: { number } = {}
	local ears: { number } = {}
	local paws: { number } = {}
	local legs: { number } = {}
	for _, side in { -1, 1 } do
		local ear = shape("Telinga", V(0.12, 0.32, 0.33), cinnamon, true)
		table.insert(ears, ear)
		face[ear] = CF(0.27 * side, 0.33, -0.04) * A(0, math.pi * side * 0.5, -side * 0.15)
		face[shape("Pipi", V(0.245, 0.18, 0.14), cream)] = CF(0.096 * side, -0.105, -0.315)
		local eye = shape("Mata", V(0.148, 0.034, 0.044), dark)
		table.insert(eyes, eye)
		face[eye] = CF(0.19 * side, 0.012, -0.327) * A(0, -side * 0.37, side * 0.08)
		for n = 1, 2 do
			face[shape("Kumis", V(0.27, 0.018, 0.022), cream)] =
				CF(side * 0.33, -0.072 - n * 0.046, -0.3) * A(0, 0.11 * side, (n - 1.5) * -0.34 * side)
		end
		for _ = 1, 2 do
			table.insert(paws, shape("KaosKaki", V(0.23, 0.165, 0.285), cream))
			table.insert(legs, shape("Kaki", V(0.21, 0.54, 0.23), ginger))
		end
	end
	for i = -1, 1 do
		face[shape("Belang", V(0.058, 0.17, 0.066), cinnamon)] =
			CF(i * 0.1, 0.209, -0.277 + 0.014 * math.abs(i)) * A(-0.58, 0, -i * 0.06)
	end
	local tail: { number } = {}
	for i = 1, 5 do
		table.insert(tail, shape("Ekor", V(0.18, 0.185, 0.345), if i == 5 then cream elseif i % 2 == 0 then cinnamon else ginger))
	end

	local function pose(now: number, animate: boolean)
		local t = if animate then now - started else 0
		local loop = math.floor(t / 31)
		local phase = t % 31
		local out = loop % 2 == 0
		local stand = ease((phase - 25) / 0.8) * (1 - ease((phase - 29.4) / 1.25))
		if previous == 0 and t == 0 or t > 0 and t - previous < (if stand > 0 then 1/30 else 1/9) then
			return
		end
		previous = t
		local travel = ease((phase - 26) / 3.1)
		local pos = home + path * (if out then travel else 1 - travel)
		local yaw = facing + (if out then 0 else math.pi) + math.pi * ease((phase - 29.15) / 1.65)
		local root = CF(pos) * A(0, yaw, 0)
		local stride = travel * 8 * math.pi
		local moving = math.sin(math.pi * travel)
		local breath = 0.014 * math.sin(t * 2.3)
		local torsoCf = root * CF(0, 0.35 + stand * 0.295 + breath + 0.04 * moving * math.sin(stride * 2), 0)
		local headCf = root * CF((1 - stand) * 0.26, 0.376 + 0.52 * stand + breath, -0.54 - 0.08 * stand)
			* A(-0.07, (stand - 1) * 0.8, 0.15 * (1 - stand))
		poses[torso] = torsoCf
		poses[head] = headCf
		poses[chest] = torsoCf * CF(0, -0.02, -0.38)
		poses[collar] = torsoCf * CF(0, 0.035, -0.44)
		poses[bell] = torsoCf * CF(0, -0.09, -0.724)
		poses[nose] = headCf * CF(0, -0.053, -0.39)
		for i, offset in face do
			poses[i] = headCf * offset
		end
		local twitch = math.max(0, math.sin(t * 1.13)) ^ 22 * math.sin(t * 15)
		poses[ears[1]] *= A(0, 0, twitch * 0.23)
		for _, i in eyes do
			parts[i].Size = V(0.148 - stand * 0.035, 0.034 + stand * 0.098, 0.044)
		end
		for i, paw in paws do
			local side = if i <= 2 then -1 else 1
			local front = if i % 2 == 1 then -1 else 1
			local gait = stride + (if front == side then math.pi else 0)
			local x = side * 0.23
			local z = 0.36 * front + math.sin(gait) * 0.26 * moving
			local lift = math.max(0, math.cos(gait)) * moving * 0.13
			poses[paw] = root * CF(x, 0.09 + lift, z - 0.048)
			poses[legs[i]] = root * CF(x, 0.295 + lift + 0.04 * stand, z) * A(-math.sin(gait) * moving * 0.37, 0, 0)
		end
		local joint = root * CF(0, 0.24 + stand * 0.34, 0.45)
		for i, segment in tail do
			joint *= A(-stand * (if i == 1 then 0.55 else 0.14), -0.68 * (1 - stand) + 0.14 * math.sin(t * 2 + i / 3), 0)
			poses[segment] = joint * CF(0, 0, 0.12)
			joint *= CF(0, 0, 0.228)
		end
		if rig.Parent then
			workspace:BulkMoveTo(parts, poses, Enum.BulkMoveMode.FireCFrameChanged)
		else
			for i, p in parts do
				p.CFrame = poses[i]
			end
		end
	end
	pose(started, false)
	rig.Parent = source

	local function hide(p: Instance)
		if p:IsA("BasePart") and (p.Name == "CatBody" or p.Name == "CatHead" or p.Name == "CatTail") then
			hidden[p] = p.LocalTransparencyModifier
			p.LocalTransparencyModifier = 1
		end
	end
	local owner = source.Parent :: Instance
	for _, p in owner:GetChildren() do
		hide(p)
	end
	local listener = owner.ChildAdded:Connect(hide)
	local function destroy()
		listener:Disconnect()
		rig:Destroy()
		for p, alpha in hidden do
			p.LocalTransparencyModifier = alpha
		end
	end

	return { pose = pose, destroy = destroy }
end

return Kitten
