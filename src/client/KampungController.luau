--!strict
-- Satu pengendali lokal untuk dekorasi yang sudah ter-stream. Tanpa script per objek.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Weather = require(script.Parent.KampungWeather)
local Audio = require(script.Parent.KampungAudio)
local Kitten = require(script.Parent.KampungKitten)

local KampungController = {}
local player = Players.LocalPlayer
local started = false
local enabled = true
local rain = 0
local hour = 9.4
local low = true
local tier = 2
local fpsCap = 3
local savedQualityCap = 3
local budget = 1 / 60
local cf = CFrame.new
local vec = Vector3.new
local rotate = CFrame.Angles

type Motion = { base: CFrame, pivot: CFrame, offset: CFrame, fan: boolean, phase: number }
local moving: { [BasePart]: Motion } = {}
local nearby: { [BasePart]: Motion } = {}
local emitters: { [BasePart]: ParticleEmitter } = {}
local towerFaces: { [TextLabel]: boolean } = {}
local trees: { [Model]: boolean } = {}
local posterArt: { [TextLabel]: boolean } = {}
local catSource: BasePart? = nil
local cat: { pose: (number, boolean) -> (), destroy: () -> () }? = nil
local leaves: { Part } = {}
local treeCentre: Vector3? = nil
local tree: Model? = nil

local function printTower(face: TextLabel)
	local minutes = math.floor(hour * 60)
	face.Text = string.format("%02d:%02d", math.floor(minutes / 60), minutes % 60)
end

local function animatePart(p: BasePart, fan: boolean)
	if moving[p] then
		return
	end
	local base = p.CFrame
	-- Panjang tiap baling .78, jarak titik tengah ke poros .36 stud di model KipasAnginBerdiri.
	local pivot = base * cf(0, if fan then -0.36 else p.Size.Y / 2, 0)
	moving[p] = {
		base = base, pivot = pivot, offset = pivot:ToObjectSpace(base), fan = fan,
		phase = p.Position.X * 0.7 + p.Position.Z * 0.8,
	}
end

local function addSteam(p: BasePart, wok: boolean)
	if emitters[p] then
		return
	end
	local origin = Instance.new("Attachment")
	origin.Name = "UapHangat"
	origin.CFrame = p.CFrame:ToObjectSpace(cf(p.Position + vec(0, if wok then 0.32 else 0.18, 0)))
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Rate = if wok then 5 else 3
	puff.Lifetime = NumberRange.new(1.25, if wok then 2.6 else 1.6)
	puff.Speed = NumberRange.new(0.6, if wok then 1.45 else 0.9)
	puff.Acceleration = vec(0.34, 0.21, -0.12)
	puff.SpreadAngle = Vector2.new(14, 14)
	puff.Rotation = NumberRange.new(0, 360)
	puff.RotSpeed = NumberRange.new(-32, 36)
	puff.Color = ColorSequence.new(Color3.fromRGB(244, 239, 222), Color3.fromRGB(207, 209, 205))
	puff.Size = NumberSequence.new(0.12, if wok then 2.1 else 0.58)
	puff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, if wok then 0.56 else 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	puff.LightInfluence = 0.3
	puff.Enabled = false
	puff.Parent = origin
	origin.Parent = p
	emitters[p] = puff
end

local function addFountain(spout: BasePart)
	if emitters[spout] then
		return
	end
	local nozzle = Instance.new("Attachment")
	nozzle.Name = "Pancuran"
	nozzle.CFrame = spout.CFrame:ToObjectSpace(cf(spout.Position + vec(0, 0.52, 0)))
	-- Satu pancuran 1,2 stud. Tetes jatuh ke mangkuk teratas, lalu memudar.
	local spray = Instance.new("ParticleEmitter")
	spray.Name = "PercikKolam"
	spray.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	spray.Speed = NumberRange.new(6.2, 6.55)
	spray.Acceleration = vec(0, -17, 0)
	spray.SpreadAngle = Vector2.new(9, 9)
	spray.Lifetime = NumberRange.new(0.86, 0.9)
	spray.Color = ColorSequence.new(Color3.fromRGB(126, 210, 224), Color3.fromRGB(236, 247, 255))
	spray.LightInfluence = 0.32
	spray.LightEmission = 0.12
	spray.Size = NumberSequence.new(0.23, 0.13)
	spray.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(0.32, 0.08),
		NumberSequenceKeypoint.new(0.93, 0.28),
		NumberSequenceKeypoint.new(1, 1),
	})
	spray.Enabled = false
	spray.Parent = nozzle
	nozzle.Parent = spout
	emitters[spout] = spray
end

local function styleFlyer(label: TextLabel, canvas: SurfaceGui)
	if posterArt[label] or label:FindFirstChild("PitaAtas") then
		return
	end
	posterArt[label] = true
	canvas.PixelsPerStud = 168
	canvas.MaxDistance = 42
	canvas.LightInfluence = 0.45
	label.Font = Enum.Font.GothamBlack
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.18, 0)
	padding.PaddingBottom = UDim.new(0.17, 0)
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.Parent = label
	-- Label besar di tengah, cap RT dan sobekan nomor blok di tepi bawah.
	local header = Instance.new("TextLabel")
	header.Name = "PitaAtas"
	header.Text = "KABAR GANG   /   RW 02"
	header.Font = Enum.Font.GothamBlack
	header.TextScaled = true
	header.AutoLocalize = false
	header.BackgroundColor3 = label.TextColor3
	header.TextColor3 = label.BackgroundColor3
	header.BorderSizePixel = 0
	header.Position = UDim2.fromScale(0, -0.22)
	header.Size = UDim2.fromScale(1, 0.18)
	header.Parent = label
	local strip = header:Clone()
	strip.Name = "Sobekan"
	strip.BackgroundTransparency = 1
	strip.TextColor3 = label.TextColor3
	strip.Text = "|   |   |   |   |   |   |   |   |"
	strip.Position = UDim2.fromScale(0, 1.05)
	strip.Parent = label
end

local function add(d: Instance)
	if d:FindFirstAncestor("EfekJalanBasah") or d:FindFirstAncestor("ClientCustomerPool") then
		return
	end
	if d:IsA("BasePart") then
		if not d.Anchored then
			return
		end
		local name = d.Name
		if name == "BajuJemuran" or string.match(name, "^Baju_%d+$") or string.match(name, "^Renteng_%d+$") then
			animatePart(d, false)
		elseif string.match(name, "^Baling_%d+$") and d:FindFirstAncestor("KipasAnginBerdiri") then
			animatePart(d, true)
		elseif name == "Wajan" or name == "Cangkir1" then
			addSteam(d, name == "Wajan")
		elseif name == "FountainSpout" then
			addFountain(d)
		elseif name == "CatBody" and d:FindFirstAncestor("Prop_KucingTidurMiaw") and not cat then
			catSource = d
			cat = Kitten.new(d)
		else
			Weather.add(d)
		end
	elseif d:IsA("Light") then
		Weather.addLight(d)
	elseif d:IsA("Model") then
		if d.Name == "PohonBeringinAgung" or string.match(d.Name, "^PohonKampung_") or string.match(d.Name, "^PohonHero_") then
			trees[d] = true
		end
	elseif d:IsA("TextLabel") then
		local canvas = d.Parent
		if canvas and canvas:IsA("SurfaceGui") and canvas.Parent and string.match(canvas.Parent.Name, "^BrosurTiang_") then
			styleFlyer(d, canvas)
		elseif d:FindFirstAncestor("TuguJamKampung") then
			local face = d:FindFirstAncestorWhichIsA("BasePart")
			if face and string.match(face.Name, "^ClockDial_") then
				towerFaces[d] = true
				printTower(d)
			end
		end
	end
end

local function remove(d: Instance)
	if d:FindFirstAncestor("EfekJalanBasah") or d:FindFirstAncestor("ClientCustomerPool") then
		return
	end
	if d:IsA("BasePart") then
		local motion = moving[d]
		if motion then
			d.CFrame = motion.base
			moving[d], nearby[d] = nil, nil
		end
		local puff = emitters[d]
		if puff then
			local origin = puff.Parent
			if origin then
				origin:Destroy()
			end
			emitters[d] = nil
		end
		if catSource == d and cat then
			cat.destroy()
			catSource, cat = nil, nil
		end
		Weather.remove(d)
	elseif d:IsA("Light") then
		Weather.removeLight(d)
	elseif d:IsA("Model") then
		trees[d] = nil
	elseif d:IsA("TextLabel") then
		posterArt[d] = nil
		towerFaces[d] = nil
	end
end

local function changeTime()
	hour = Workspace:GetAttribute("KampungClockTime") or game:GetService("Lighting").ClockTime
	for face in towerFaces do
		printTower(face)
	end
	enabled = not player:GetAttribute("KampungEffectsOff")
	rain = Weather.time(hour, enabled)
	if not enabled then
		for p, motion in moving do
			p.CFrame = motion.base
		end
		table.clear(nearby)
		if cat then
			cat.pose(os.clock(), false)
		end
	end
end

local function chooseNearby(eye: Vector3)
	table.clear(nearby)
	if enabled then
		for p, motion in moving do
			if (eye - motion.base.Position).Magnitude < (if low then 54 else 86) then
				nearby[p] = motion
			end
		end
	end
	for p, puff in emitters do
		if puff.Name == "PercikKolam" then
			puff.Rate = if low then 16 else 28
		end
		puff.Enabled = enabled and (eye - p.Position).Magnitude < 85
	end

	local nearest: Model? = nil
	local radius = 48
	if enabled then
		for model in trees do
			local pos = model:GetPivot().Position
			local distance = (eye - pos).Magnitude
			if distance < radius then
				nearest = model
				radius = distance
			end
		end
	end
	if nearest ~= tree then
		tree = nearest
		treeCentre = if nearest then nearest:GetPivot().Position else nil
	end
	local count = if nearest then (if low then 3 else 6) else 0
	for i = #leaves + 1, count do
		local leaf = Instance.new("Part")
		leaf.Name = "DaunGugur"
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = leaf
		leaf.Size = vec(0.235, 0.028, 0.49)
		leaf.Material = Enum.Material.Grass
		leaf.Color = Color3.fromRGB(109, 147, 48):Lerp(Color3.fromRGB(225, 177, 72), i % 3 / 2)
		leaf.Anchored = true
		leaf.CanCollide, leaf.CanTouch, leaf.CanQuery, leaf.CastShadow = false, false, false, false
		leaf.Transparency = 1
		leaf.Parent = Workspace
		leaves[i] = leaf
	end
	for i = #leaves, count + 1, -1 do
		leaves[i]:Destroy()
		table.remove(leaves, i)
	end
end

local function pose(now: number, eye: Vector3)
	for p, motion in nearby do
		if motion.fan then
			p.CFrame = motion.pivot * rotate(0, 0, now * 9.4) * motion.offset
		else
			local a = math.sin(now * 1.72 + motion.phase) * 0.095 + math.sin(now * 2.8 + motion.phase) * 0.045
			p.CFrame = motion.pivot * rotate(a * (1 + rain * 0.8), 0, 0) * motion.offset
		end
	end
	local source = catSource
	if cat and source and (source.Position - eye).Magnitude < 65 then
		cat.pose(now, true)
	end
	local centre = treeCentre
	if centre then
		for i, leaf in leaves do
			local t = ((now / (5 + i * 0.45)) + i * 0.38) % 1
			local angle = i * 5.1 + now * 1.6
			local pos = vec(centre.X - 4 + 10 * t + math.sin(angle), 0.42 + (1 - t) * 11, centre.Z + i * 1.6 - 5 + math.cos(angle))
			leaf.CFrame = cf(pos) * rotate(angle * 0.65, angle, math.sin(angle))
			leaf.Transparency = math.max(0, 1 - math.min(t, 1 - t) * 8)
		end
	end
end

function KampungController.init()
	if started then
		return
	end
	started = true
	Weather.init()
	Audio.init()
	Workspace:GetAttributeChangedSignal("KampungClockTime"):Connect(changeTime)
	player:GetAttributeChangedSignal("KampungEffectsOff"):Connect(changeTime)
	changeTime()
	Workspace.DescendantAdded:Connect(add)
	Workspace.DescendantRemoving:Connect(remove)
	task.defer(function()
		local from = os.clock()
		for _, d in Workspace:GetDescendants() do
			if d:IsDescendantOf(Workspace) then
				add(d)
			end
			if os.clock() - from > 0.001 then
				task.wait()
				from = os.clock()
			end
		end
	end)

	local function refreshSavedQualityCap()
		local cap = 3
		local ok, ugs = pcall(function()
			return UserSettings():GetService("UserGameSettings")
		end)
		if ok and ugs then
			local sq = ugs.SavedQualityLevel
			if sq ~= Enum.SavedQualitySetting.Automatic then
				local lv = sq.Value
				cap = if lv <= 3 then 1 elseif lv <= 6 then 2 else 3
			end
		end
		savedQualityCap = cap
	end
	refreshSavedQualityCap()
	pcall(function()
		local ugs = UserSettings():GetService("UserGameSettings")
		ugs:GetPropertyChangedSignal("SavedQualityLevel"):Connect(refreshSavedQualityCap)
	end)

	local lastFrame, lastNearby, lastAudio = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		budget += (math.min(0.1, dt) - budget) * 0.05
		local now = os.clock()
		if now - lastNearby > 0.32 then
			lastNearby = now
			if budget > 0.0245 then
				fpsCap = 1
			elseif budget > 0.0198 then
				fpsCap = math.min(fpsCap, 2)
			elseif fpsCap == 1 and budget < 0.0205 then
				fpsCap = 2
			elseif fpsCap == 2 and budget < 0.0176 then
				fpsCap = 3
			end
			local isTouchOrCompact = UserInputService.PreferredInput == Enum.PreferredInput.Touch
				or camera.ViewportSize.Y < 460
			local deviceCap = if isTouchOrCompact then 2 else 3
			tier = math.clamp(math.min(savedQualityCap, deviceCap, fpsCap), 1, 3)
			low = tier <= 2
			chooseNearby(camera.CFrame.Position)
			local sheltered = Weather.sheltered(camera.CFrame.Position)
			Weather.step(camera.CFrame, tier)
			if now - lastAudio > 0.85 then
				lastAudio = now
				Audio.step(hour, rain, sheltered)
			end
		end
		if enabled and now - lastFrame >= (if low then 1 / 20 else 1 / 32) then
			lastFrame = now
			pose(now, camera.CFrame.Position)
			Weather.refreshReflections(camera.CFrame, tier)
		end
	end)
end

return KampungController
