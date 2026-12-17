--!strict
-- tools/fase2_swarm/install_ambient_crowd.luau
-- Memasang 54 warga ambient R15 penuh warna + properti olahraga (TennisBall, Shuttlecock, raket, pancingan,
-- tas belanja pasar, caping petani, headset kreator cameo) ke Workspace.Map.Environment.WargaAmbient.
-- Dirancang untuk dijalankan di Studio Edit mode setelah peta 760x760 selesai dibangun.
-- Zero server physics: hanya HumanoidRootPart yang Anchored = true, Humanoid.EvaluateStateMachine = false,
-- seluruh limb & aksesoris ter-weld dengan CanCollide/CanQuery/CanTouch = false.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local map = Workspace:FindFirstChild("Map")
assert(map, "[install_ambient_crowd] Workspace.Map tidak ditemukan!")

local env = map:FindFirstChild("Environment")
if not env then
	local newEnv = Instance.new("Folder")
	newEnv.Name = "Environment"
	newEnv.Parent = map
	env = newEnv
end
local envFolder = env :: Instance

local assets = ReplicatedStorage:FindFirstChild("Assets")
assert(assets, "[install_ambient_crowd] ReplicatedStorage.Assets tidak ditemukan!")

local customersFolder = assets:FindFirstChild("Customers") or assets:FindFirstChild("CustomerRigs")
assert(customersFolder, "[install_ambient_crowd] ReplicatedStorage.Assets.Customers tidak ditemukan!")

-- Bersihkan folder WargaAmbient lama serta NPC statis duplikat lama bila masih tersisa
local oldWarga = envFolder:FindFirstChild("WargaAmbient")
if oldWarga then
	oldWarga:Destroy()
end
for _, legacyName in ipairs({ "NPC_BuTiniWarung", "NPC_PakRTRonda" }) do
	local oldLegacy = envFolder:FindFirstChild(legacyName)
	if oldLegacy then
		oldLegacy:Destroy()
	end
end

-- Raycast ringan jarak pendek di bawah kanopi/atap untuk mencari tinggi permukaan lantai/trotoar eksak
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { map }
rayParams.IgnoreWater = true

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include
overlapParams.FilterDescendantsInstances = { map }

local function resolveSurfaceY(x: number, z: number, expectedY: number): number
	local origin = Vector3.new(x, expectedY + 2.35, z)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -3.6, 0), rayParams)
	if hit and hit.Instance and hit.Instance.CanCollide then
		if math.abs(hit.Position.Y - expectedY) <= 1.55 then
			return hit.Position.Y
		end
	end
	return expectedY
end

local function isChestSpaceClear(x: number, z: number, floorY: number): boolean
	local parts = Workspace:GetPartBoundsInBox(
		CFrame.new(x, floorY + 2.6, z),
		Vector3.new(1.45, 3.0, 1.45),
		overlapParams
	)
	for _, p in ipairs(parts) do
		if p.CanCollide and p.Transparency < 0.95 then
			local topY = p.Position.Y + p.Size.Y * 0.5
			if topY > floorY + 0.85 then
				return false
			end
		end
	end
	return true
end

local function nudgeClearOfObstacles(x: number, z: number, expectedY: number): (number, number, number)
	local baseFloorY = resolveSurfaceY(x, z, expectedY)
	if isChestSpaceClear(x, z, baseFloorY) then
		return x, z, baseFloorY
	end
	local radii = { 2.0, 3.6, 5.2 }
	local dirs = {
		{ 1, 0 },
		{ -1, 0 },
		{ 0, 1 },
		{ 0, -1 },
		{ 0.707, 0.707 },
		{ -0.707, 0.707 },
		{ 0.707, -0.707 },
		{ -0.707, -0.707 },
	}
	for _, r in ipairs(radii) do
		for _, d in ipairs(dirs) do
			local nx = x + d[1] * r
			local nz = z + d[2] * r
			local nFloorY = resolveSurfaceY(nx, nz, expectedY)
			if isChestSpaceClear(nx, nz, nFloorY) then
				return nx, nz, nFloorY
			end
		end
	end
	return x, z, baseFloorY
end

local function findTennisUmpirePlacement(): (number, number, number, string)
	-- Cari kursi tinggi wasit di sekitar net Lapangan Tenis RW (-228, +82) bila dibangun oleh mega-map-builder
	local searchParts = Workspace:GetPartBoundsInBox(
		CFrame.new(-228.0, 3.2, 82.0),
		Vector3.new(42.0, 7.0, 14.0),
		overlapParams
	)
	local bestSeat: BasePart? = nil
	local bestScore = -math.huge
	for _, p in ipairs(searchParts) do
		local lowerName = string.lower(p.Name)
		local parentName = if p.Parent then string.lower(p.Parent.Name) else ""
		local dx = math.abs(p.Position.X - (-228.0))
		local dz = math.abs(p.Position.Z - 82.0)
		local topY = p.Position.Y + p.Size.Y * 0.5
		local looksLikeUmpire = string.find(lowerName, "umpire") ~= nil
			or string.find(lowerName, "wasit") ~= nil
			or string.find(lowerName, "seat") ~= nil
			or string.find(parentName, "umpire") ~= nil
			or string.find(parentName, "wasit") ~= nil
		if looksLikeUmpire and dx >= 10.0 and dx <= 21.0 and dz <= 6.0 and topY >= 1.8 and topY <= 6.2 then
			if p.Size.X >= 0.8 and p.Size.Z >= 0.8 and p.Size.Y <= 1.5 then
				local score = topY + (if string.find(lowerName, "seat") then 5 else 0)
				if score > bestScore then
					bestScore = score
					bestSeat = p
				end
			end
		end
	end
	if bestSeat then
		local seatTopY = bestSeat.Position.Y + bestSeat.Size.Y * 0.5
		return bestSeat.Position.X, bestSeat.Position.Z, seatTopY - 1.15, "sit"
	end
	-- Fallback berdiri tegak rapi di pinggir net dalam lapangan agar nol risiko melayang
	local floorY = resolveSurfaceY(-212.5, 82.0, 0.34)
	return -212.5, 82.0, floorY, "idle"
end

local R15_LIMB_NAMES: { [string]: boolean } = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
}

local function measureHipOffset(rig: Model): number
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return 3.0
	end
	local minY = math.huge
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") and R15_LIMB_NAMES[d.Name] then
			local bottomY = d.Position.Y - d.Size.Y * 0.5
			if bottomY < minY then
				minY = bottomY
			end
		end
	end
	if minY == math.huge then
		for _, d in ipairs(rig:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				local bottomY = d.Position.Y - d.Size.Y * 0.5
				if bottomY < minY then
					minY = bottomY
				end
			end
		end
	end
	if minY == math.huge then
		return 3.0
	end
	return math.clamp(hrp.Position.Y - minY, 2.2, 4.2)
end

local TEMPLATE_FALLBACKS: { [string]: { string } } = {
	ibu_token = { "ibu_token", "warga_warung", "nenek_santai" },
	bapak_tagihan = { "bapak_tagihan", "warga_ronda", "karyawan_qris" },
	bocil_topup = { "bocil_topup", "karyawan_qris" },
	karyawan_qris = { "karyawan_qris", "bapak_tagihan" },
	nenek_santai = { "nenek_santai", "ibu_token" },
	warga_warung = { "warga_warung", "ibu_token", "karyawan_qris" },
	warga_ronda = { "warga_ronda", "bapak_tagihan", "karyawan_qris" },
}

local templateHipCache: { [Model]: number } = {}

local function cloneBaseTemplate(templateKey: string): (Model, number)
	local candidates = TEMPLATE_FALLBACKS[templateKey] or { templateKey }
	local chosen: Model? = nil
	for _, name in ipairs(candidates) do
		local found = customersFolder:FindFirstChild(name)
		if found and found:IsA("Model") then
			chosen = found
			break
		end
	end
	if not chosen then
		for _, child in ipairs(customersFolder:GetChildren()) do
			if child:IsA("Model") then
				chosen = child
				break
			end
		end
	end
	assert(chosen, "[install_ambient_crowd] Tidak ada Model R15 di ReplicatedStorage.Assets.Customers!")
	local baseModel = chosen :: Model
	local hip = templateHipCache[baseModel]
	if not hip then
		local attr = baseModel:GetAttribute("MeasuredHipOffset")
		if typeof(attr) == "number" then
			hip = attr
		else
			hip = measureHipOffset(baseModel)
		end
		templateHipCache[baseModel] = hip
	end
	local cloned = baseModel:Clone()
	cloned:SetAttribute("MeasuredHipOffset", hip)
	return cloned, hip :: number
end

local function makePropPart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function weldPropToLimb(limb: BasePart, prop: BasePart, offsetCf: CFrame)
	prop.CFrame = limb.CFrame * offsetCf
	local wc = Instance.new("WeldConstraint")
	wc.Name = "PropWeld_" .. prop.Name
	wc.Part0 = limb
	wc.Part1 = prop
	wc.Parent = prop
end

local function attachSportyTrim(
	rig: Model,
	jerseyColor: Color3,
	trimColor: Color3,
	shortsColor: Color3,
	shoeNeonColor: Color3,
	headbandColor: Color3,
	skinColor: Color3
)
	-- Hapus Shirt, Pants, dan BodyColors agar warna segmen R15 (kaos lengan pendek, celana pendek, sepatu) tampil bersih
	for _, child in ipairs(rig:GetChildren()) do
		if child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") or child:IsA("BodyColors") then
			child:Destroy()
		end
	end

	local colorMap: { [string]: Color3 } = {
		Head = skinColor,
		UpperTorso = jerseyColor,
		LeftUpperArm = jerseyColor,
		RightUpperArm = jerseyColor,
		LeftLowerArm = skinColor,
		RightLowerArm = skinColor,
		LeftHand = skinColor,
		RightHand = skinColor,
		LowerTorso = shortsColor,
		LeftUpperLeg = shortsColor,
		RightUpperLeg = shortsColor,
		LeftLowerLeg = skinColor,
		RightLowerLeg = skinColor,
		LeftFoot = Color3.fromRGB(242, 245, 250),
		RightFoot = Color3.fromRGB(242, 245, 250),
	}
	for limbName, col in pairs(colorMap) do
		local limb = rig:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			limb.Color = col
		end
	end

	local propFolder = Instance.new("Folder")
	propFolder.Name = "SportGear"
	propFolder.Parent = rig

	local head = rig:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local band = makePropPart(
			"SportHeadband",
			Vector3.new(head.Size.X * 1.06, 0.20, head.Size.Z * 1.06),
			headbandColor,
			Enum.Material.Fabric,
			propFolder
		)
		weldPropToLimb(head, band, CFrame.new(0, head.Size.Y * 0.24, 0))
	end

	local upperTorso = rig:FindFirstChild("UpperTorso")
	if upperTorso and upperTorso:IsA("BasePart") then
		local stripe = makePropPart(
			"JerseyStripe",
			Vector3.new(upperTorso.Size.X * 1.03, 0.26, upperTorso.Size.Z * 1.04),
			trimColor,
			Enum.Material.Fabric,
			propFolder
		)
		weldPropToLimb(upperTorso, stripe, CFrame.new(0, 0.16, 0))
	end

	for _, footName in ipairs({ "LeftFoot", "RightFoot" }) do
		local foot = rig:FindFirstChild(footName)
		if foot and foot:IsA("BasePart") then
			local sole = makePropPart(
				footName .. "_NeonSole",
				Vector3.new(foot.Size.X * 1.06, 0.14, foot.Size.Z * 1.08),
				shoeNeonColor,
				Enum.Material.SmoothPlastic,
				propFolder
			)
			weldPropToLimb(foot, sole, CFrame.new(0, -foot.Size.Y * 0.36, 0))
		end
	end
end

local function attachHandOrHeadProp(rig: Model, propKind: string, accentColor: Color3?)
	local propFolder = rig:FindFirstChild("CitizenProps")
	if not propFolder then
		local f = Instance.new("Folder")
		f.Name = "CitizenProps"
		f.Parent = rig
		propFolder = f
	end
	local folder = propFolder :: Instance
	local accent = accentColor or Color3.fromRGB(228, 72, 64)

	if propKind == "tennis_racket" then
		local hand = rig:FindFirstChild("RightHand")
		if hand and hand:IsA("BasePart") then
			local handle = makePropPart(
				"TennisGrip",
				Vector3.new(0.14, 0.14, 0.85),
				Color3.fromRGB(34, 38, 46),
				Enum.Material.Fabric,
				folder
			)
			weldPropToLimb(hand, handle, CFrame.new(0, -0.05, -0.42))

			local rim = makePropPart(
				"TennisRim",
				Vector3.new(0.10, 0.96, 1.18),
				accent,
				Enum.Material.Metal,
				folder,
				Enum.PartType.Cylinder
			)
			weldPropToLimb(hand, rim, CFrame.new(0, -0.05, -1.38) * CFrame.Angles(0, 0, math.rad(90)))

			local strings = makePropPart(
				"TennisStrings",
				Vector3.new(0.04, 0.82, 1.02),
				Color3.fromRGB(245, 248, 250),
				Enum.Material.Fabric,
				folder
			)
			strings.Transparency = 0.32
			weldPropToLimb(hand, strings, CFrame.new(0, -0.05, -1.38) * CFrame.Angles(0, 0, math.rad(90)))
		end
	elseif propKind == "badminton_racket" then
		local hand = rig:FindFirstChild("RightHand")
		if hand and hand:IsA("BasePart") then
			local grip = makePropPart(
				"BadmintonGrip",
				Vector3.new(0.11, 0.11, 0.65),
				Color3.fromRGB(28, 128, 196),
				Enum.Material.Fabric,
				folder
			)
			weldPropToLimb(hand, grip, CFrame.new(0, -0.02, -0.32))

			local shaft = makePropPart(
				"BadmintonShaft",
				Vector3.new(0.06, 0.06, 0.78),
				Color3.fromRGB(214, 220, 228),
				Enum.Material.Metal,
				folder
			)
			weldPropToLimb(hand, shaft, CFrame.new(0, -0.02, -0.95))

			local headRim = makePropPart(
				"BadmintonHead",
				Vector3.new(0.07, 0.74, 0.92),
				accent,
				Enum.Material.Metal,
				folder
			)
			weldPropToLimb(hand, headRim, CFrame.new(0, -0.02, -1.72) * CFrame.Angles(0, 0, math.rad(90)))

			local netMesh = makePropPart(
				"BadmintonStrings",
				Vector3.new(0.03, 0.62, 0.78),
				Color3.fromRGB(250, 250, 252),
				Enum.Material.Fabric,
				folder
			)
			netMesh.Transparency = 0.38
			weldPropToLimb(hand, netMesh, CFrame.new(0, -0.02, -1.72) * CFrame.Angles(0, 0, math.rad(90)))
		end
	elseif propKind == "shopping_bag" then
		local hand = rig:FindFirstChild("LeftHand") or rig:FindFirstChild("RightHand")
		if hand and hand:IsA("BasePart") then
			local bag = makePropPart(
				"TasBelanjaPasar",
				Vector3.new(0.46, 1.02, 0.88),
				accent,
				Enum.Material.Fabric,
				folder
			)
			weldPropToLimb(hand, bag, CFrame.new(-0.18, -0.68, 0))

			local strap = makePropPart(
				"TaliTasBelanja",
				Vector3.new(0.10, 0.42, 0.44),
				Color3.fromRGB(244, 236, 218),
				Enum.Material.Fabric,
				folder
			)
			weldPropToLimb(hand, strap, CFrame.new(-0.12, -0.14, 0))

			local veggies = makePropPart(
				"SayurSegar",
				Vector3.new(0.34, 0.34, 0.56),
				Color3.fromRGB(72, 168, 78),
				Enum.Material.Grass,
				folder
			)
			weldPropToLimb(hand, veggies, CFrame.new(-0.18, -0.12, 0.08))
		end
	elseif propKind == "fishing_rod" then
		local hand = rig:FindFirstChild("RightHand")
		if hand and hand:IsA("BasePart") then
			local bamboo = makePropPart(
				"JoranBambu",
				Vector3.new(0.12, 0.12, 5.2),
				Color3.fromRGB(186, 148, 78),
				Enum.Material.Wood,
				folder
			)
			weldPropToLimb(hand, bamboo, CFrame.Angles(math.rad(24), 0, 0) * CFrame.new(0, 0.15, -2.35))

			local line = makePropPart(
				"SenarPancing",
				Vector3.new(0.03, 3.1, 0.03),
				Color3.fromRGB(232, 240, 246),
				Enum.Material.SmoothPlastic,
				folder
			)
			line.Transparency = 0.25
			weldPropToLimb(hand, line, CFrame.new(0, 0.52, -4.65))

			local bobber = makePropPart(
				"PelampungPancing",
				Vector3.new(0.24, 0.24, 0.24),
				Color3.fromRGB(232, 58, 48),
				Enum.Material.SmoothPlastic,
				folder,
				Enum.PartType.Ball
			)
			weldPropToLimb(hand, bobber, CFrame.new(0, -1.02, -4.65))
		end
	elseif propKind == "caping" then
		local head = rig:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local brimLow = makePropPart(
				"CapingBrimLow",
				Vector3.new(0.22, 2.55, 2.55),
				Color3.fromRGB(204, 166, 98),
				Enum.Material.WoodPlanks,
				folder,
				Enum.PartType.Cylinder
			)
			weldPropToLimb(head, brimLow, CFrame.new(0, head.Size.Y * 0.48, 0) * CFrame.Angles(0, 0, math.rad(90)))

			local brimMid = makePropPart(
				"CapingBrimMid",
				Vector3.new(0.26, 1.72, 1.72),
				Color3.fromRGB(192, 152, 86),
				Enum.Material.WoodPlanks,
				folder,
				Enum.PartType.Cylinder
			)
			weldPropToLimb(head, brimMid, CFrame.new(0, head.Size.Y * 0.68, 0) * CFrame.Angles(0, 0, math.rad(90)))

			local peak = makePropPart(
				"CapingPeak",
				Vector3.new(0.28, 0.86, 0.86),
				Color3.fromRGB(174, 134, 72),
				Enum.Material.WoodPlanks,
				folder,
				Enum.PartType.Cylinder
			)
			weldPropToLimb(head, peak, CFrame.new(0, head.Size.Y * 0.90, 0) * CFrame.Angles(0, 0, math.rad(90)))
		end
	elseif propKind == "headset_red" or propKind == "headset_orange" then
		local head = rig:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local mainCol = if propKind == "headset_red"
				then Color3.fromRGB(218, 42, 46)
				else Color3.fromRGB(244, 134, 34)

			local arch = makePropPart(
				"HeadsetArch",
				Vector3.new(head.Size.X * 1.18, 0.18, 0.24),
				mainCol,
				Enum.Material.SmoothPlastic,
				folder
			)
			weldPropToLimb(head, arch, CFrame.new(0, head.Size.Y * 0.56, 0))

			for _, side in ipairs({ -1, 1 }) do
				local cup = makePropPart(
					if side < 0 then "HeadsetCupL" else "HeadsetCupR",
					Vector3.new(0.22, 0.52, 0.48),
					mainCol,
					Enum.Material.SmoothPlastic,
					folder
				)
				weldPropToLimb(head, cup, CFrame.new(side * (head.Size.X * 0.58), 0.04, 0))

				if propKind == "headset_orange" then
					local catEar = makePropPart(
						if side < 0 then "CatEarL" else "CatEarR",
						Vector3.new(0.22, 0.30, 0.16),
						Color3.fromRGB(248, 146, 42),
						Enum.Material.SmoothPlastic,
						folder
					)
					weldPropToLimb(
						head,
						catEar,
						CFrame.new(side * 0.38, head.Size.Y * 0.72, 0) * CFrame.Angles(0, 0, math.rad(-side * 16))
					)
				end
			end
		end
	elseif propKind == "apron" then
		local upperTorso = rig:FindFirstChild("UpperTorso")
		if upperTorso and upperTorso:IsA("BasePart") then
			local apron = makePropPart(
				"CelemekWarung",
				Vector3.new(upperTorso.Size.X * 0.86, 1.55, 0.10),
				accent,
				Enum.Material.Fabric,
				folder
			)
			weldPropToLimb(upperTorso, apron, CFrame.new(0, -0.35, -upperTorso.Size.Z * 0.52))
		end
	elseif propKind == "bank_lanyard" then
		local upperTorso = rig:FindFirstChild("UpperTorso")
		if upperTorso and upperTorso:IsA("BasePart") then
			local badge = makePropPart(
				"IdCardBankKampung",
				Vector3.new(0.36, 0.48, 0.08),
				Color3.fromRGB(246, 242, 228),
				Enum.Material.SmoothPlastic,
				folder
			)
			weldPropToLimb(upperTorso, badge, CFrame.new(0.22, 0.06, -upperTorso.Size.Z * 0.53))
		end
	elseif propKind == "coffee_cup" then
		local hand = rig:FindFirstChild("RightHand")
		if hand and hand:IsA("BasePart") then
			local cup = makePropPart(
				"GelasKopiHangat",
				Vector3.new(0.38, 0.32, 0.32),
				Color3.fromRGB(236, 228, 212),
				Enum.Material.SmoothPlastic,
				folder,
				Enum.PartType.Cylinder
			)
			weldPropToLimb(hand, cup, CFrame.new(0, -0.10, -0.18) * CFrame.Angles(0, 0, math.rad(90)))
		end
	end
end

type SportySpec = {
	jerseyColor: Color3,
	trimColor: Color3,
	shortsColor: Color3,
	shoeNeonColor: Color3,
	headbandColor: Color3,
}

type Waypoint2D = {
	x: number,
	z: number,
	y: number?,
}

type CitizenSpec = {
	name: string,
	roleTitle: string,
	template: string,
	mode: string,
	x: number,
	z: number,
	expectedY: number?,
	lookAtX: number?,
	lookAtZ: number?,
	waypoints: { Waypoint2D }?,
	walkSpeed: number?,
	bridgeX: number?,
	bridgeHalfSpan: number?,
	bridgeLift: number?,
	shirtTint: Color3?,
	pantsTint: Color3?,
	skinColor: Color3?,
	hatTint: Color3?,
	sporty: SportySpec?,
	prop: string?,
	propColor: Color3?,
	chatPairId: string?,
	chatSpeakerIdx: number?,
	chatLines: string?,
	rallyGroup: string?,
	rallySide: string?,
}

local SKIN_WARM = Color3.fromRGB(224, 182, 146)
local SKIN_LIGHT = Color3.fromRGB(238, 204, 172)
local SKIN_TAN = Color3.fromRGB(202, 156, 120)
local SKIN_DEEP = Color3.fromRGB(178, 132, 98)

local CITIZEN_SPECS: { CitizenSpec } = {
	-- =========================================================================
	-- A. 20 WARGA PEJALAN KAKI ("patrol" & "loop") DI BOULEVARD, 6 GANG, PASAR & 3 JEMBATAN
	-- =========================================================================
	{
		name = "Warga_01_PejalanBundaranLoop",
		roleTitle = "Warga Jalan Pagi Bundaran",
		template = "karyawan_qris",
		mode = "loop",
		x = -13.5,
		z = 40.5,
		walkSpeed = 6.8,
		shirtTint = Color3.fromRGB(168, 224, 255),
		pantsTint = Color3.fromRGB(190, 198, 214),
		skinColor = SKIN_LIGHT,
		waypoints = {
			{ x = -13.5, z = 40.5 },
			{ x = -13.5, z = 148.0 },
			{ x = 13.5, z = 148.0 },
			{ x = 13.5, z = 40.5 },
			{ x = 34.0, z = 34.0 },
			{ x = 34.0, z = -34.0 },
			{ x = 13.5, z = -40.5 },
			{ x = -13.5, z = -40.5 },
		},
	},
	{
		name = "Warga_02_BoulevardUtaraBarat",
		roleTitle = "Warga Trotoar Utara Barat",
		template = "bapak_tagihan",
		mode = "patrol",
		x = -13.5,
		z = 66.0,
		walkSpeed = 6.4,
		shirtTint = Color3.fromRGB(245, 220, 184),
		pantsTint = Color3.fromRGB(210, 210, 220),
		skinColor = SKIN_TAN,
		waypoints = {
			{ x = -13.5, z = 66.0 },
			{ x = -13.5, z = 152.0 },
			{ x = -13.5, z = 250.0 },
			{ x = -13.5, z = 325.0 },
		},
	},
	{
		name = "Warga_03_BoulevardUtaraTimur",
		roleTitle = "Ibu Belanja ke Arah Pasar",
		template = "ibu_token",
		mode = "patrol",
		x = 13.5,
		z = 315.0,
		walkSpeed = 6.5,
		shirtTint = Color3.fromRGB(255, 212, 224),
		hatTint = Color3.fromRGB(238, 134, 158),
		skinColor = SKIN_WARM,
		prop = "shopping_bag",
		propColor = Color3.fromRGB(234, 118, 62),
		waypoints = {
			{ x = 13.5, z = 315.0 },
			{ x = 13.5, z = 152.0 },
			{ x = 13.5, z = 63.5 },
			{ x = 54.0, z = 63.5 },
		},
	},
	{
		name = "Warga_04_BoulevardSelatanBarat",
		roleTitle = "Warga Trotoar Selatan Barat",
		template = "karyawan_qris",
		mode = "patrol",
		x = -13.5,
		z = -66.0,
		walkSpeed = 7.1,
		shirtTint = Color3.fromRGB(255, 236, 178),
		pantsTint = Color3.fromRGB(185, 195, 210),
		skinColor = SKIN_WARM,
		waypoints = {
			{ x = -13.5, z = -66.0 },
			{ x = -13.5, z = -152.0 },
			{ x = -13.5, z = -255.0 },
			{ x = -13.5, z = -325.0 },
		},
	},
	{
		name = "Warga_05_BoulevardSelatanTimur",
		roleTitle = "Warga Trotoar Selatan Timur",
		template = "nenek_santai",
		mode = "patrol",
		x = 13.5,
		z = -310.0,
		walkSpeed = 5.8,
		shirtTint = Color3.fromRGB(230, 208, 252),
		hatTint = Color3.fromRGB(218, 196, 238),
		skinColor = SKIN_LIGHT,
		waypoints = {
			{ x = 13.5, z = -310.0 },
			{ x = 13.5, z = -152.0 },
			{ x = 13.5, z = -63.5 },
			{ x = 112.0, z = -63.5 },
		},
	},
	{
		name = "Warga_06_JalanUtaraKeTamanTenis",
		roleTitle = "Warga Jalan Raya Barat",
		template = "bocil_topup",
		mode = "patrol",
		x = -52.0,
		z = 40.5,
		walkSpeed = 7.4,
		shirtTint = Color3.fromRGB(184, 246, 224),
		hatTint = Color3.fromRGB(52, 168, 214),
		skinColor = SKIN_WARM,
		waypoints = {
			{ x = -52.0, z = 40.5 },
			{ x = -175.0, z = 40.5 },
			{ x = -228.0, z = 40.5 },
			{ x = -318.0, z = 40.5 },
		},
	},
	{
		name = "Warga_07_PromenadePasarBank",
		roleTitle = "Ibu Belanja Sayur Pasar Rakyat",
		template = "warga_warung",
		mode = "patrol",
		x = 38.0,
		z = 63.5,
		walkSpeed = 6.3,
		shirtTint = Color3.fromRGB(255, 224, 186),
		skinColor = SKIN_WARM,
		prop = "shopping_bag",
		propColor = Color3.fromRGB(46, 158, 112),
		waypoints = {
			{ x = 38.0, z = 63.5 },
			{ x = 76.0, z = 63.5 },
			{ x = 118.0, z = 63.5 },
			{ x = 168.0, z = 63.5 },
		},
	},
	{
		name = "Warga_08_SeberangJembatanUtara_A",
		roleTitle = "Warga Menyeberang Jembatan Sungai Utara",
		template = "ibu_token",
		mode = "patrol",
		x = 182.0,
		z = 63.5,
		walkSpeed = 6.6,
		bridgeX = 252.0,
		bridgeHalfSpan = 16.0,
		bridgeLift = 2.6,
		shirtTint = Color3.fromRGB(196, 242, 214),
		hatTint = Color3.fromRGB(76, 172, 128),
		skinColor = SKIN_WARM,
		prop = "shopping_bag",
		propColor = Color3.fromRGB(224, 168, 52),
		waypoints = {
			{ x = 182.0, z = 63.5 },
			{ x = 233.0, z = 53.0 },
			{ x = 271.0, z = 53.0 },
			{ x = 312.0, z = 48.0 },
		},
	},
	{
		name = "Warga_09_SeberangJembatanUtara_B",
		roleTitle = "Bapak dari Sawah ke Pasar",
		template = "bapak_tagihan",
		mode = "patrol",
		x = 322.0,
		z = 50.5,
		walkSpeed = 6.7,
		bridgeX = 252.0,
		bridgeHalfSpan = 16.0,
		bridgeLift = 2.6,
		shirtTint = Color3.fromRGB(214, 232, 255),
		skinColor = SKIN_DEEP,
		waypoints = {
			{ x = 322.0, z = 50.5 },
			{ x = 271.0, z = 50.5 },
			{ x = 233.0, z = 50.5 },
			{ x = 175.0, z = 40.5 },
			{ x = 92.0, z = 40.5 },
		},
	},
	{
		name = "Warga_10_JalanSelatanSekolah",
		roleTitle = "Anak Sekolah Jalan Pulang",
		template = "bocil_topup",
		mode = "patrol",
		x = -48.0,
		z = -63.5,
		walkSpeed = 7.3,
		shirtTint = Color3.fromRGB(252, 248, 242),
		pantsTint = Color3.fromRGB(196, 68, 68),
		hatTint = Color3.fromRGB(196, 56, 56),
		skinColor = SKIN_WARM,
		waypoints = {
			{ x = -48.0, z = -63.5 },
			{ x = -175.0, z = -63.5 },
			{ x = -225.0, z = -63.5 },
			{ x = -315.0, z = -63.5 },
		},
	},
	{
		name = "Warga_11_SeberangJembatanSelatan",
		roleTitle = "Warga Menyeberang Jembatan Sungai Selatan",
		template = "warga_ronda",
		mode = "patrol",
		x = 96.0,
		z = -40.5,
		walkSpeed = 6.8,
		bridgeX = 252.0,
		bridgeHalfSpan = 16.0,
		bridgeLift = 2.6,
		shirtTint = Color3.fromRGB(238, 214, 178),
		skinColor = SKIN_TAN,
		waypoints = {
			{ x = 96.0, z = -40.5 },
			{ x = 175.0, z = -40.5 },
			{ x = 233.0, z = -51.5 },
			{ x = 271.0, z = -51.5 },
			{ x = 316.0, z = -51.5 },
		},
	},
	{
		name = "Warga_12_JembatanKakiSelatanKeSawah",
		roleTitle = "Petani Menyeberang Jembatan Kaki Ketiga",
		template = "bapak_tagihan",
		mode = "patrol",
		x = 175.0,
		z = -152.0,
		walkSpeed = 6.3,
		bridgeX = 252.0,
		bridgeHalfSpan = 16.0,
		bridgeLift = 2.4,
		shirtTint = Color3.fromRGB(212, 238, 192),
		skinColor = SKIN_DEEP,
		prop = "caping",
		waypoints = {
			{ x = 175.0, z = -152.0 },
			{ x = 175.0, z = -190.0 },
			{ x = 233.0, z = -190.0 },
			{ x = 271.0, z = -190.0 },
			{ x = 288.0, z = -142.0 },
		},
	},
	{
		name = "Warga_13_GangMasjid_A",
		roleTitle = "Warga Lalu Lalang Gg. Masjid",
		template = "bapak_tagihan",
		mode = "patrol",
		x = -22.0,
		z = 152.0,
		walkSpeed = 6.5,
		shirtTint = Color3.fromRGB(224, 246, 232),
		hatTint = Color3.fromRGB(36, 38, 42),
		skinColor = SKIN_TAN,
		waypoints = {
			{ x = -22.0, z = 152.0 },
			{ x = -62.0, z = 152.0 },
			{ x = -175.0, z = 152.0 },
			{ x = -288.0, z = 152.0 },
		},
	},
	{
		name = "Warga_14_GangMasjid_B",
		roleTitle = "Ibu Pulang dari Musholla & Pasar",
		template = "ibu_token",
		mode = "patrol",
		x = -255.0,
		z = 152.0,
		walkSpeed = 6.4,
		shirtTint = Color3.fromRGB(255, 228, 196),
		hatTint = Color3.fromRGB(218, 152, 84),
		skinColor = SKIN_LIGHT,
		prop = "shopping_bag",
		propColor = Color3.fromRGB(198, 68, 96),
		waypoints = {
			{ x = -255.0, z = 152.0 },
			{ x = -175.0, z = 152.0 },
			{ x = -62.0, z = 152.0 },
			{ x = -13.5, z = 152.0 },
			{ x = -13.5, z = 82.0 },
		},
	},
	{
		name = "Warga_15_GangKenanga",
		roleTitle = "Warga Lalu Lalang Gg. Kenanga",
		template = "karyawan_qris",
		mode = "patrol",
		x = 20.0,
		z = 152.0,
		walkSpeed = 7.0,
		shirtTint = Color3.fromRGB(192, 238, 255),
		skinColor = SKIN_LIGHT,
		waypoints = {
			{ x = 20.0, z = 152.0 },
			{ x = 62.0, z = 152.0 },
			{ x = 175.0, z = 152.0 },
			{ x = 226.0, z = 152.0 },
		},
	},
	{
		name = "Warga_16_LoopBlokPasarKenanga",
		roleTitle = "Ibu Keliling Blok Pasar & Gg. Kenanga",
		template = "warga_warung",
		mode = "loop",
		x = 44.0,
		z = 63.5,
		walkSpeed = 6.7,
		shirtTint = Color3.fromRGB(246, 198, 224),
		skinColor = SKIN_WARM,
		prop = "shopping_bag",
		propColor = Color3.fromRGB(52, 134, 198),
		waypoints = {
			{ x = 44.0, z = 63.5 },
			{ x = 132.0, z = 63.5 },
			{ x = 175.0, z = 63.5 },
			{ x = 175.0, z = 152.0 },
			{ x = 62.0, z = 152.0 },
			{ x = 13.5, z = 152.0 },
			{ x = 13.5, z = 63.5 },
		},
	},
	{
		name = "Warga_17_GangSawah",
		roleTitle = "Warga Lalu Lalang Gg. Sawah",
		template = "bocil_topup",
		mode = "patrol",
		x = 175.0,
		z = 235.0,
		walkSpeed = 7.5,
		shirtTint = Color3.fromRGB(255, 224, 146),
		hatTint = Color3.fromRGB(234, 128, 36),
		skinColor = SKIN_WARM,
		waypoints = {
			{ x = 175.0, z = 235.0 },
			{ x = 175.0, z = 96.0 },
			{ x = 175.0, z = 0.0 },
			{ x = 175.0, z = -124.0 },
		},
	},
	{
		name = "Warga_18_GangMawar",
		roleTitle = "Warga Lalu Lalang Gg. Mawar",
		template = "ibu_token",
		mode = "patrol",
		x = 20.0,
		z = -152.0,
		walkSpeed = 6.5,
		shirtTint = Color3.fromRGB(186, 236, 232),
		hatTint = Color3.fromRGB(56, 162, 156),
		skinColor = SKIN_LIGHT,
		waypoints = {
			{ x = 20.0, z = -152.0 },
			{ x = 62.0, z = -152.0 },
			{ x = 175.0, z = -152.0 },
			{ x = 224.0, z = -152.0 },
		},
	},
	{
		name = "Warga_19_GangCempaka",
		roleTitle = "Warga Lalu Lalang Gg. Cempaka",
		template = "nenek_santai",
		mode = "patrol",
		x = -22.0,
		z = -152.0,
		walkSpeed = 5.9,
		shirtTint = Color3.fromRGB(246, 224, 198),
		hatTint = Color3.fromRGB(224, 196, 168),
		skinColor = SKIN_WARM,
		waypoints = {
			{ x = -22.0, z = -152.0 },
			{ x = -62.0, z = -152.0 },
			{ x = -175.0, z = -152.0 },
			{ x = -286.0, z = -152.0 },
		},
	},
	{
		name = "Warga_20_LoopGangMelatiBarat",
		roleTitle = "Warga Keliling Gg. Melati & Blok Barat",
		template = "karyawan_qris",
		mode = "loop",
		x = -175.0,
		z = 0.0,
		walkSpeed = 7.2,
		shirtTint = Color3.fromRGB(212, 248, 196),
		skinColor = SKIN_TAN,
		waypoints = {
			{ x = -175.0, z = 0.0 },
			{ x = -175.0, z = 63.5 },
			{ x = -175.0, z = 152.0 },
			{ x = -62.0, z = 152.0 },
			{ x = -13.5, z = 152.0 },
			{ x = -13.5, z = 40.5 },
			{ x = -13.5, z = -40.5 },
			{ x = -13.5, z = -152.0 },
			{ x = -62.0, z = -152.0 },
			{ x = -175.0, z = -152.0 },
		},
	},

	-- =========================================================================
	-- B. 6 WARGA JOGGING PAGI ("jog": 4 DI LINTASAN TAMAN OLAHRAGA + 2 DI ALUN-ALUN)
	-- =========================================================================
	{
		name = "Jogger_21_TamanTrack_A",
		roleTitle = "Pelari Pagi Taman Olahraga",
		template = "karyawan_qris",
		mode = "jog",
		x = -256.0,
		z = -2.0,
		expectedY = 0.30,
		walkSpeed = 11.4,
		skinColor = SKIN_LIGHT,
		sporty = {
			jerseyColor = Color3.fromRGB(32, 168, 224),
			trimColor = Color3.fromRGB(248, 252, 255),
			shortsColor = Color3.fromRGB(34, 42, 58),
			shoeNeonColor = Color3.fromRGB(142, 246, 64),
			headbandColor = Color3.fromRGB(244, 86, 64),
		},
		waypoints = {
			{ x = -256.0, z = -2.0, y = 0.30 },
			{ x = -198.0, z = -2.0, y = 0.30 },
			{ x = -198.0, z = 36.0, y = 0.30 },
			{ x = -256.0, z = 36.0, y = 0.30 },
		},
	},
	{
		name = "Jogger_22_TamanTrack_B",
		roleTitle = "Pelari Pagi Taman Olahraga",
		template = "warga_warung",
		mode = "jog",
		x = -198.0,
		z = -2.0,
		expectedY = 0.30,
		walkSpeed = 11.9,
		skinColor = SKIN_WARM,
		sporty = {
			jerseyColor = Color3.fromRGB(242, 92, 118),
			trimColor = Color3.fromRGB(255, 238, 146),
			shortsColor = Color3.fromRGB(46, 50, 66),
			shoeNeonColor = Color3.fromRGB(72, 236, 214),
			headbandColor = Color3.fromRGB(252, 248, 242),
		},
		waypoints = {
			{ x = -198.0, z = -2.0, y = 0.30 },
			{ x = -198.0, z = 36.0, y = 0.30 },
			{ x = -256.0, z = 36.0, y = 0.30 },
			{ x = -256.0, z = -2.0, y = 0.30 },
		},
	},
	{
		name = "Jogger_23_TamanTrack_C",
		roleTitle = "Pelari Pagi Taman Olahraga",
		template = "bapak_tagihan",
		mode = "jog",
		x = -198.0,
		z = 36.0,
		expectedY = 0.30,
		walkSpeed = 11.2,
		skinColor = SKIN_TAN,
		sporty = {
			jerseyColor = Color3.fromRGB(46, 186, 118),
			trimColor = Color3.fromRGB(250, 236, 98),
			shortsColor = Color3.fromRGB(38, 46, 54),
			shoeNeonColor = Color3.fromRGB(255, 164, 42),
			headbandColor = Color3.fromRGB(46, 186, 118),
		},
		waypoints = {
			{ x = -198.0, z = 36.0, y = 0.30 },
			{ x = -256.0, z = 36.0, y = 0.30 },
			{ x = -256.0, z = -2.0, y = 0.30 },
			{ x = -198.0, z = -2.0, y = 0.30 },
		},
	},
	{
		name = "Jogger_24_TamanTrack_D",
		roleTitle = "Pelari Muda Taman Olahraga",
		template = "bocil_topup",
		mode = "jog",
		x = -256.0,
		z = 36.0,
		expectedY = 0.30,
		walkSpeed = 12.6,
		skinColor = SKIN_WARM,
		sporty = {
			jerseyColor = Color3.fromRGB(246, 168, 38),
			trimColor = Color3.fromRGB(34, 44, 62),
			shortsColor = Color3.fromRGB(34, 62, 112),
			shoeNeonColor = Color3.fromRGB(118, 248, 86),
			headbandColor = Color3.fromRGB(38, 162, 238),
		},
		waypoints = {
			{ x = -256.0, z = 36.0, y = 0.30 },
			{ x = -256.0, z = -2.0, y = 0.30 },
			{ x = -198.0, z = -2.0, y = 0.30 },
			{ x = -198.0, z = 36.0, y = 0.30 },
		},
	},
	{
		name = "Jogger_25_BundaranPromenade_A",
		roleTitle = "Jogger Pagi Alun-Alun Bundaran",
		template = "karyawan_qris",
		mode = "jog",
		x = 0.0,
		z = 44.5,
		expectedY = 0.30,
		walkSpeed = 11.8,
		skinColor = SKIN_LIGHT,
		sporty = {
			jerseyColor = Color3.fromRGB(236, 78, 66),
			trimColor = Color3.fromRGB(252, 250, 244),
			shortsColor = Color3.fromRGB(36, 40, 52),
			shoeNeonColor = Color3.fromRGB(248, 224, 54),
			headbandColor = Color3.fromRGB(236, 78, 66),
		},
		waypoints = {
			{ x = 0.0, z = 44.5, y = 0.30 },
			{ x = 31.5, z = 31.5, y = 0.30 },
			{ x = 44.5, z = 0.0, y = 0.30 },
			{ x = 31.5, z = -31.5, y = 0.30 },
			{ x = 0.0, z = -44.5, y = 0.30 },
			{ x = -31.5, z = -31.5, y = 0.30 },
			{ x = -44.5, z = 0.0, y = 0.30 },
			{ x = -31.5, z = 31.5, y = 0.30 },
		},
	},
	{
		name = "Jogger_26_BundaranPromenade_B",
		roleTitle = "Jogger Pagi Alun-Alun Bundaran",
		template = "ibu_token",
		mode = "jog",
		x = 0.0,
		z = -44.5,
		expectedY = 0.30,
		walkSpeed = 12.3,
		skinColor = SKIN_WARM,
		sporty = {
			jerseyColor = Color3.fromRGB(54, 184, 178),
			trimColor = Color3.fromRGB(252, 246, 176),
			shortsColor = Color3.fromRGB(44, 52, 68),
			shoeNeonColor = Color3.fromRGB(250, 112, 168),
			headbandColor = Color3.fromRGB(252, 232, 92),
		},
		waypoints = {
			{ x = 0.0, z = -44.5, y = 0.30 },
			{ x = -31.5, z = -31.5, y = 0.30 },
			{ x = -44.5, z = 0.0, y = 0.30 },
			{ x = -31.5, z = 31.5, y = 0.30 },
			{ x = 0.0, z = 44.5, y = 0.30 },
			{ x = 31.5, z = 31.5, y = 0.30 },
			{ x = 44.5, z = 0.0, y = 0.30 },
			{ x = 31.5, z = -31.5, y = 0.30 },
		},
	},

	-- =========================================================================
	-- C. 4 ATLET RAKET AKTIF ("tennis_rally" DI LAPANGAN TENIS RW & "badminton_rally")
	-- =========================================================================
	{
		name = "Atlet_27_TenisSelatan_PakHadi",
		roleTitle = "Pemain Tenis RW (Selatan)",
		template = "karyawan_qris",
		mode = "tennis_rally",
		rallyGroup = "LapanganTenisRW",
		rallySide = "south",
		x = -228.0,
		z = 60.0,
		expectedY = 0.34,
		lookAtX = -228.0,
		lookAtZ = 104.0,
		skinColor = SKIN_LIGHT,
		sporty = {
			jerseyColor = Color3.fromRGB(246, 248, 252),
			trimColor = Color3.fromRGB(24, 138, 94),
			shortsColor = Color3.fromRGB(28, 72, 128),
			shoeNeonColor = Color3.fromRGB(204, 246, 56),
			headbandColor = Color3.fromRGB(24, 138, 94),
		},
		prop = "tennis_racket",
		propColor = Color3.fromRGB(224, 58, 52),
	},
	{
		name = "Atlet_28_TenisUtara_MasRangga",
		roleTitle = "Pemain Tenis RW (Utara)",
		template = "bapak_tagihan",
		mode = "tennis_rally",
		rallyGroup = "LapanganTenisRW",
		rallySide = "north",
		x = -228.0,
		z = 104.0,
		expectedY = 0.34,
		lookAtX = -228.0,
		lookAtZ = 60.0,
		skinColor = SKIN_TAN,
		sporty = {
			jerseyColor = Color3.fromRGB(38, 124, 212),
			trimColor = Color3.fromRGB(252, 232, 86),
			shortsColor = Color3.fromRGB(242, 245, 248),
			shoeNeonColor = Color3.fromRGB(252, 152, 42),
			headbandColor = Color3.fromRGB(252, 232, 86),
		},
		prop = "tennis_racket",
		propColor = Color3.fromRGB(42, 148, 232),
	},
	{
		name = "Atlet_29_BulutangkisSelatan_KangReza",
		roleTitle = "Pemain Bulutangkis Warga (Selatan)",
		template = "karyawan_qris",
		mode = "badminton_rally",
		rallyGroup = "LapanganBulutangkisWarga",
		rallySide = "south",
		x = 208.0,
		z = 97.0,
		expectedY = 0.34,
		lookAtX = 208.0,
		lookAtZ = 123.0,
		skinColor = SKIN_WARM,
		sporty = {
			jerseyColor = Color3.fromRGB(218, 48, 58),
			trimColor = Color3.fromRGB(252, 248, 242),
			shortsColor = Color3.fromRGB(32, 36, 46),
			shoeNeonColor = Color3.fromRGB(252, 218, 56),
			headbandColor = Color3.fromRGB(252, 248, 242),
		},
		prop = "badminton_racket",
		propColor = Color3.fromRGB(238, 64, 58),
	},
	{
		name = "Atlet_30_BulutangkisUtara_MasBayu",
		roleTitle = "Pemain Bulutangkis Warga (Utara)",
		template = "bocil_topup",
		mode = "badminton_rally",
		rallyGroup = "LapanganBulutangkisWarga",
		rallySide = "north",
		x = 208.0,
		z = 123.0,
		expectedY = 0.34,
		lookAtX = 208.0,
		lookAtZ = 97.0,
		skinColor = SKIN_TAN,
		sporty = {
			jerseyColor = Color3.fromRGB(246, 188, 38),
			trimColor = Color3.fromRGB(26, 98, 176),
			shortsColor = Color3.fromRGB(28, 48, 86),
			shoeNeonColor = Color3.fromRGB(84, 242, 168),
			headbandColor = Color3.fromRGB(26, 98, 176),
		},
		prop = "badminton_racket",
		propColor = Color3.fromRGB(38, 168, 232),
	},

	-- =========================================================================
	-- D. 14 WARGA MENGOBROL DALAM 7 PASANGAN ("chat" DENGAN MICRO CHAT BUBBLE BERGANTIAN)
	-- =========================================================================
	-- Pasangan 1: Sentra Pasar Rakyat
	{
		name = "Ngobrol_31_Pasar_BuNingsih",
		roleTitle = "Ibu Belanja Pasar",
		template = "ibu_token",
		mode = "chat",
		chatPairId = "pair_1_pasar",
		chatSpeakerIdx = 1,
		chatLines = "Pagi Bu, sayur bayam di pasar segar-segar ya!|Sekalian beli cabai buat masak siang.|Habis ini mampir beli token listrik di loket ah.",
		x = 81.0,
		z = 84.0,
		expectedY = 0.32,
		lookAtX = 84.2,
		lookAtZ = 84.0,
		shirtTint = Color3.fromRGB(252, 198, 186),
		hatTint = Color3.fromRGB(224, 112, 104),
		skinColor = SKIN_WARM,
		prop = "shopping_bag",
		propColor = Color3.fromRGB(228, 96, 68),
	},
	{
		name = "Ngobrol_32_Pasar_BuMarni",
		roleTitle = "Tetangga Belanja Pasar",
		template = "warga_warung",
		mode = "chat",
		chatPairId = "pair_1_pasar",
		chatSpeakerIdx = 2,
		chatLines = "Iya nih Bu, tempe sama ikannya juga baru datang!|Harga bawang pagi ini lumayan ramah di kantong.|Eh sama, pulsa HP anak saya juga pas mau habis!",
		x = 84.2,
		z = 84.0,
		expectedY = 0.32,
		lookAtX = 81.0,
		lookAtZ = 84.0,
		shirtTint = Color3.fromRGB(196, 242, 218),
		skinColor = SKIN_LIGHT,
		prop = "shopping_bag",
		propColor = Color3.fromRGB(54, 166, 118),
	},

	-- Pasangan 2: Depan Kantor Kas Bank Kampung / Sentra Tukar Uang Receh
	{
		name = "Ngobrol_33_Bank_PakRahmat",
		roleTitle = "Pedagang Tukar Uang Receh",
		template = "bapak_tagihan",
		mode = "chat",
		chatPairId = "pair_2_bank",
		chatSpeakerIdx = 1,
		chatLines = "Untung ada Bank Kampung buat tukar uang receh!|Pagi-pagi pembeli suka bayar pakai pecahan seratus ribu.|Pelayanan tukar receh di sini cepat juga ya.",
		x = 55.5,
		z = 68.5,
		expectedY = 0.32,
		lookAtX = 58.7,
		lookAtZ = 68.5,
		shirtTint = Color3.fromRGB(214, 236, 255),
		skinColor = SKIN_TAN,
	},
	{
		name = "Ngobrol_34_Bank_MasWahyu",
		roleTitle = "Warga Nasabah Bank Kampung",
		template = "karyawan_qris",
		mode = "chat",
		chatPairId = "pair_2_bank",
		chatSpeakerIdx = 2,
		chatLines = "Betul Pak, pecahan dua ribuan baru rapi banget!|Penjaga loket PPOB juga sering tukar kembalian ke sini.|Aman deh nggak bingung cari kembalian lagi.",
		x = 58.7,
		z = 68.5,
		expectedY = 0.32,
		lookAtX = 55.5,
		lookAtZ = 68.5,
		shirtTint = Color3.fromRGB(248, 242, 212),
		skinColor = SKIN_LIGHT,
	},

	-- Pasangan 3: Pos Ronda & Sudut Gang
	{
		name = "Ngobrol_35_Ronda_KangDadang",
		roleTitle = "Warga Jaga Pos Ronda",
		template = "warga_ronda",
		mode = "chat",
		chatPairId = "pair_3_ronda",
		chatSpeakerIdx = 1,
		chatLines = "Nanti malam jadwal ronda giliran RT empat ya Kang?|Kopi hitam sama gorengan hangat udah siap belum?|Kampung kita makin ramai sejak banyak loket buka!",
		x = -26.5,
		z = 65.5,
		expectedY = 0.32,
		lookAtX = -23.3,
		lookAtZ = 65.5,
		shirtTint = Color3.fromRGB(198, 218, 238),
		skinColor = SKIN_DEEP,
	},
	{
		name = "Ngobrol_36_Ronda_PakYono",
		roleTitle = "Warga Sudut Gang",
		template = "bapak_tagihan",
		mode = "chat",
		chatPairId = "pair_3_ronda",
		chatSpeakerIdx = 2,
		chatLines = "Siap Kang, kentongan bambu juga udah dicek aman!|Beres, nanti sore saya pesan pisang goreng Bu Tini.|Iya, bayar listrik nggak perlu jauh-jauh ke kecamatan.",
		x = -23.3,
		z = 65.5,
		expectedY = 0.32,
		lookAtX = -26.5,
		lookAtZ = 65.5,
		shirtTint = Color3.fromRGB(238, 212, 176),
		skinColor = SKIN_TAN,
	},

	-- Pasangan 4: Depan SD Negeri & Taman Bacaan Kampung Harapan
	{
		name = "Ngobrol_37_Sekolah_PakGuruArif",
		roleTitle = "Guru SD Kampung Harapan",
		template = "karyawan_qris",
		mode = "chat",
		chatPairId = "pair_4_sekolah",
		chatSpeakerIdx = 1,
		chatLines = "Anak-anak makin rajin mampir ke Taman Bacaan ya Bu.|Buku cerita rakyat yang baru langsung dipinjam semua.|Siang nanti saya mau bayar tagihan listrik sekolah.",
		x = -204.0,
		z = -92.0,
		expectedY = 0.32,
		lookAtX = -204.0,
		lookAtZ = -95.2,
		shirtTint = Color3.fromRGB(232, 222, 196),
		skinColor = SKIN_LIGHT,
	},
	{
		name = "Ngobrol_38_Sekolah_BuGuruLestari",
		roleTitle = "Pengurus Taman Bacaan",
		template = "ibu_token",
		mode = "chat",
		chatPairId = "pair_4_sekolah",
		chatSpeakerIdx = 2,
		chatLines = "Alhamdulillah Pak, halaman sekolah jadi hidup terus!|Sore-sore banyak adik-adik baca komik sambil teduh.|Bayar di loket gang depan aja Pak, struknya rapi.",
		x = -204.0,
		z = -95.2,
		expectedY = 0.32,
		lookAtX = -204.0,
		lookAtZ = -92.0,
		shirtTint = Color3.fromRGB(198, 232, 248),
		hatTint = Color3.fromRGB(78, 148, 198),
		skinColor = SKIN_WARM,
	},

	-- Pasangan 5: Balai Desa Pendopo Joglo RW 02
	{
		name = "Ngobrol_39_BalaiDesa_PakSekdes",
		roleTitle = "Perangkat Balai Desa RW 02",
		template = "bapak_tagihan",
		mode = "chat",
		chatPairId = "pair_5_balai",
		chatSpeakerIdx = 1,
		chatLines = "Hari Minggu besok kerja bakti bersihkan selokan ya Bu.|Pendopo Balai Desa juga siap dipakai rapat warga.|Senang lihat usaha warga kampung tumbuh pesat.",
		x = -204.0,
		z = -192.0,
		expectedY = 0.32,
		lookAtX = -204.0,
		lookAtZ = -195.2,
		shirtTint = Color3.fromRGB(224, 198, 162),
		skinColor = SKIN_TAN,
	},
	{
		name = "Ngobrol_40_BalaiDesa_BuKader",
		roleTitle = "Kader Posyandu Melati",
		template = "nenek_santai",
		mode = "chat",
		chatPairId = "pair_5_balai",
		chatSpeakerIdx = 2,
		chatLines = "Siap Pak Sekdes, ibu-ibu udah siap bikin bubur kacang!|Posyandu Melati pagi tadi juga ramai balita sehat.|Betul Pak, kampung jadi terang dan semarak!",
		x = -204.0,
		z = -195.2,
		expectedY = 0.32,
		lookAtX = -204.0,
		lookAtZ = -192.0,
		shirtTint = Color3.fromRGB(196, 242, 224),
		hatTint = Color3.fromRGB(98, 186, 152),
		skinColor = SKIN_LIGHT,
	},

	-- Pasangan 6: Pelataran Musholla Agung Al-Ikhlas
	{
		name = "Ngobrol_41_Musholla_HajiRidwan",
		roleTitle = "Takmir Musholla Al-Ikhlas",
		template = "bapak_tagihan",
		mode = "chat",
		chatPairId = "pair_6_musholla",
		chatSpeakerIdx = 1,
		chatLines = "Adem bener angin pagi di pelataran Musholla ya Ustaz.|Air tempat wudhu mengalir jernih hari ini.|Jangan lupa beli token listrik musholla sebelum sore.",
		x = -204.0,
		z = 192.0,
		expectedY = 0.32,
		lookAtX = -204.0,
		lookAtZ = 195.2,
		shirtTint = Color3.fromRGB(248, 250, 246),
		hatTint = Color3.fromRGB(242, 244, 240),
		skinColor = SKIN_LIGHT,
	},
	{
		name = "Ngobrol_42_Musholla_UstazFarhan",
		roleTitle = "Pengajar Mengaji Sore",
		template = "karyawan_qris",
		mode = "chat",
		chatPairId = "pair_6_musholla",
		chatSpeakerIdx = 2,
		chatLines = "Alhamdulillah Pak Haji, pohonnya rindang sekali.|Bedug kayu juga sudah dibersihkan anak-anak remaja.|Siap Pak Haji, sekalian jalan lewat Gang Masjid!",
		x = -204.0,
		z = 195.2,
		expectedY = 0.32,
		lookAtX = -204.0,
		lookAtZ = 192.0,
		shirtTint = Color3.fromRGB(208, 238, 216),
		skinColor = SKIN_WARM,
	},

	-- Pasangan 7: 2 Penonton Pinggir Lapangan Tenis RW & Sudut Gang Olahraga
	{
		name = "Ngobrol_43_PenontonTenis_MasAldi",
		roleTitle = "Penonton Lapangan Tenis RW",
		template = "karyawan_qris",
		mode = "chat",
		chatPairId = "pair_7_tenis",
		chatSpeakerIdx = 1,
		chatLines = "Wih seru bener reli tenis RW pagi ini Bang!|Pukulan forehand Pak Hadi makin tajam aja tuh!|Habis nonton satu set kita ngopi di Bu Tini yuk.",
		x = -206.8,
		z = 74.5,
		expectedY = 0.32,
		lookAtX = -212.0,
		lookAtZ = 78.5,
		shirtTint = Color3.fromRGB(255, 224, 162),
		skinColor = SKIN_WARM,
	},
	{
		name = "Ngobrol_44_PenontonTenis_BangTogar",
		roleTitle = "Penonton Lapangan Tenis RW",
		template = "warga_ronda",
		mode = "chat",
		chatPairId = "pair_7_tenis",
		chatSpeakerIdx = 2,
		chatLines = "Iya nih, Mas Rangga juga gesit ngejar bola silang!|Lapangan tenis kampung kita berasa turnamen beneran!|Gas, sekalian mampir isi kuota di loket depan ya!",
		x = -206.8,
		z = 77.8,
		expectedY = 0.32,
		lookAtX = -212.0,
		lookAtZ = 75.5,
		shirtTint = Color3.fromRGB(184, 228, 252),
		skinColor = SKIN_TAN,
	},

	-- =========================================================================
	-- E. 10 PENJAGA WARUNG / BANK / PEMANCING / PETANI / WASIT / CAMEO KREATOR
	-- =========================================================================
	{
		name = "Tokoh_45_BuTiniWarungKopi",
		roleTitle = "Pemilik Warung Kopi Bu Tini",
		template = "warga_warung",
		mode = "idle",
		x = 52.0,
		z = 19.2,
		expectedY = 0.32,
		lookAtX = 52.0,
		lookAtZ = 36.0,
		shirtTint = Color3.fromRGB(252, 208, 174),
		skinColor = SKIN_WARM,
		prop = "apron",
		propColor = Color3.fromRGB(32, 148, 102),
	},
	{
		name = "Tokoh_46_MbakRaniTellerBank",
		roleTitle = "Petugas Kas Bank & Tukar Receh",
		template = "ibu_token",
		mode = "idle",
		x = 49.2,
		z = 75.2,
		expectedY = 0.65,
		lookAtX = 52.0,
		lookAtZ = 64.0,
		shirtTint = Color3.fromRGB(182, 236, 214),
		hatTint = Color3.fromRGB(24, 134, 96),
		skinColor = SKIN_LIGHT,
		prop = "bank_lanyard",
	},
	{
		name = "Tokoh_47_PakRTSlamet",
		roleTitle = "Ketua RT 04 Pak Slamet",
		template = "warga_ronda",
		mode = "idle",
		x = -33.0,
		z = 66.5,
		expectedY = 0.35,
		lookAtX = -18.0,
		lookAtZ = 52.0,
		shirtTint = Color3.fromRGB(224, 196, 152),
		hatTint = Color3.fromRGB(32, 32, 36),
		skinColor = SKIN_TAN,
		prop = "coffee_cup",
	},
	{
		name = "Tokoh_48_BangFikriBakso",
		roleTitle = "Penjual Bakso Keliling Kampung",
		template = "bapak_tagihan",
		mode = "idle",
		x = 26.0,
		z = -40.5,
		expectedY = 0.32,
		lookAtX = 12.0,
		lookAtZ = -24.0,
		shirtTint = Color3.fromRGB(250, 224, 184),
		skinColor = SKIN_WARM,
		prop = "apron",
		propColor = Color3.fromRGB(214, 62, 54),
	},
	{
		name = "Tokoh_49_PakDartoPemancingDermaga",
		roleTitle = "Pemancing Santai Dermaga Sungai",
		template = "warga_ronda",
		mode = "idle",
		x = 239.2,
		z = 12.0,
		expectedY = 0.85,
		lookAtX = 252.0,
		lookAtZ = 12.0,
		shirtTint = Color3.fromRGB(186, 224, 238),
		skinColor = SKIN_DEEP,
		prop = "fishing_rod",
	},
	{
		name = "Tokoh_50_MangUjangPetaniUtara",
		roleTitle = "Petani Saung Sawah Utara",
		template = "bapak_tagihan",
		mode = "idle",
		x = 293.0,
		z = 20.0,
		expectedY = 0.45,
		lookAtX = 272.0,
		lookAtZ = 20.0,
		shirtTint = Color3.fromRGB(218, 236, 188),
		skinColor = SKIN_DEEP,
		prop = "caping",
	},
	{
		name = "Tokoh_51_PakKarsoPetaniSelatan",
		roleTitle = "Petani Saung Sawah Selatan",
		template = "warga_ronda",
		mode = "idle",
		x = 293.0,
		z = -120.0,
		expectedY = 0.45,
		lookAtX = 272.0,
		lookAtZ = -120.0,
		shirtTint = Color3.fromRGB(236, 218, 174),
		skinColor = SKIN_DEEP,
		prop = "caping",
	},
	{
		name = "Tokoh_52_PakJuriWasitTenis",
		roleTitle = "Wasit Lapangan Tenis RW",
		template = "karyawan_qris",
		mode = "umpire_auto",
		x = -212.5,
		z = 82.0,
		expectedY = 0.34,
		lookAtX = -228.0,
		lookAtZ = 82.0,
		shirtTint = Color3.fromRGB(252, 246, 186),
		pantsTint = Color3.fromRGB(42, 56, 78),
		skinColor = SKIN_LIGHT,
	},
	{
		name = "Cameo_53_BangBrandoHeadsetMerah",
		roleTitle = "Bang Brando (Tamu Gamer Kampung)",
		template = "karyawan_qris",
		mode = "idle",
		x = -19.5,
		z = 19.5,
		expectedY = 0.32,
		lookAtX = 0.0,
		lookAtZ = 0.0,
		shirtTint = Color3.fromRGB(244, 246, 250),
		pantsTint = Color3.fromRGB(36, 40, 52),
		skinColor = SKIN_LIGHT,
		prop = "headset_red",
	},
	{
		name = "Cameo_54_BangMiawHeadsetOranye",
		roleTitle = "Bang Miaw & Kucing Tidur",
		template = "karyawan_qris",
		mode = "idle",
		x = 19.5,
		z = 19.5,
		expectedY = 0.32,
		lookAtX = 21.0,
		lookAtZ = 20.6,
		shirtTint = Color3.fromRGB(255, 224, 176),
		pantsTint = Color3.fromRGB(48, 56, 74),
		skinColor = SKIN_LIGHT,
		prop = "headset_orange",
	},
}

assert(#CITIZEN_SPECS == 54, "[install_ambient_crowd] Jumlah spesifikasi warga harus tepat 54!")

-- Bangun folder WargaAmbient secara detached terlebih dahulu agar cepat (<1 ms attach!)
local wargaFolder = Instance.new("Folder")
wargaFolder.Name = "WargaAmbient"

local function sanitizeAndLockZeroPhysicsRig(rig: Model)
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	assert(hrp and hrp:IsA("BasePart"), "[install_ambient_crowd] Rig kehilangan HumanoidRootPart: " .. rig.Name)
	local rootPart = hrp :: BasePart
	rig.PrimaryPart = rootPart
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	-- Hapus script/sound/prompt bila ada dari aset lama
	for _, desc in ipairs(rig:GetDescendants()) do
		if
			desc:IsA("LuaSourceContainer")
			or desc:IsA("Sound")
			or desc:IsA("ProximityPrompt")
			or desc:IsA("ClickDetector")
		then
			desc:Destroy()
		end
	end

	-- Catat semua BasePart yang sudah terhubung lewat Motor6D / Weld / AccessoryWeld / WeldConstraint
	local connectedParts: { [BasePart]: boolean } = {
		[rootPart] = true,
	}
	for _, desc in ipairs(rig:GetDescendants()) do
		if desc:IsA("JointInstance") then
			local p0 = desc.Part0
			local p1 = desc.Part1
			if p0 then
				connectedParts[p0] = true
			end
			if p1 then
				connectedParts[p1] = true
			end
		elseif desc:IsA("WeldConstraint") then
			local p0 = desc.Part0
			local p1 = desc.Part1
			if p0 then
				connectedParts[p0] = true
			end
			if p1 then
				connectedParts[p1] = true
			end
		end
	end

	local headPart = rig:FindFirstChild("Head")
	local fallbackWeldTarget: BasePart = if headPart and headPart:IsA("BasePart") then headPart else rootPart

	for _, desc in ipairs(rig:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc == rootPart then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
			else
				if not connectedParts[desc] then
					local wc = Instance.new("WeldConstraint")
					wc.Name = "AutoWeld_" .. desc.Name
					wc.Part0 = fallbackWeldTarget
					wc.Part1 = desc
					wc.Parent = desc
					connectedParts[desc] = true
				end
				desc.Anchored = false
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CanTouch = false
				desc.Massless = true
			end
		end
	end

	local hum = rig:FindFirstChildOfClass("Humanoid")
	if not hum then
		local newHum = Instance.new("Humanoid")
		newHum.Parent = rig
		hum = newHum
	end
	local humanoid = hum :: Humanoid
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	if not humanoid:FindFirstChildOfClass("Animator") then
		local animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
end

local function applyOutfitColors(rig: Model, spec: CitizenSpec)
	if spec.sporty then
		local sp = spec.sporty
		attachSportyTrim(
			rig,
			sp.jerseyColor,
			sp.trimColor,
			sp.shortsColor,
			sp.shoeNeonColor,
			sp.headbandColor,
			spec.skinColor or SKIN_WARM
		)
	else
		local bc = rig:FindFirstChildOfClass("BodyColors")
		if spec.skinColor then
			if bc then
				bc.HeadColor3 = spec.skinColor
				bc.LeftArmColor3 = spec.skinColor
				bc.RightArmColor3 = spec.skinColor
			end
			for _, limbName in ipairs({ "Head", "LeftHand", "RightHand" }) do
				local limb = rig:FindFirstChild(limbName)
				if limb and limb:IsA("BasePart") then
					limb.Color = spec.skinColor
				end
			end
		end

		if spec.shirtTint then
			local shirt = rig:FindFirstChildOfClass("Shirt")
			if shirt then
				shirt.Color3 = spec.shirtTint
			else
				if bc then
					bc.TorsoColor3 = spec.shirtTint
				end
				local ut = rig:FindFirstChild("UpperTorso")
				if ut and ut:IsA("BasePart") then
					ut.Color = spec.shirtTint
				end
			end
		end

		if spec.pantsTint then
			local pants = rig:FindFirstChildOfClass("Pants")
			if pants then
				pants.Color3 = spec.pantsTint
			else
				if bc then
					bc.LeftLegColor3 = spec.pantsTint
					bc.RightLegColor3 = spec.pantsTint
				end
				for _, legName in ipairs({ "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }) do
					local leg = rig:FindFirstChild(legName)
					if leg and leg:IsA("BasePart") then
						leg.Color = spec.pantsTint
					end
				end
			end
		end

		if spec.hatTint then
			for _, child in ipairs(rig:GetChildren()) do
				if child:IsA("Accessory") then
					local handle = child:FindFirstChild("Handle")
					if handle and handle:IsA("BasePart") then
						if handle:IsA("MeshPart") then
							if handle.TextureID == "" then
								handle.Color = spec.hatTint
							end
						else
							local sm = handle:FindFirstChildOfClass("SpecialMesh")
							if sm and sm.TextureId ~= "" then
								sm.VertexColor = Vector3.new(spec.hatTint.R, spec.hatTint.G, spec.hatTint.B)
							else
								handle.Color = spec.hatTint
							end
						end
					end
				elseif child:IsA("BasePart") and (child.Name == "Hijab" or child.Name == "Peci" or child.Name == "Cap") then
					child.Color = spec.hatTint
				end
			end
		end
	end

	if spec.prop then
		attachHandOrHeadProp(rig, spec.prop, spec.propColor)
	end
end

for _, spec in ipairs(CITIZEN_SPECS) do
	local rig, hipOffset = cloneBaseTemplate(spec.template)
	rig.Name = spec.name

	applyOutfitColors(rig, spec)
	sanitizeAndLockZeroPhysicsRig(rig)

	local expectedBaseY = spec.expectedY or 0.30
	local spawnX = spec.x
	local spawnZ = spec.z
	local startFloorY: number
	local resolvedMode = spec.mode

	if spec.mode == "umpire_auto" then
		spawnX, spawnZ, startFloorY, resolvedMode = findTennisUmpirePlacement()
	elseif spec.mode == "idle" or spec.mode == "chat" or spec.mode == "sit" then
		spawnX, spawnZ, startFloorY = nudgeClearOfObstacles(spec.x, spec.z, expectedBaseY)
	else
		startFloorY = resolveSurfaceY(spec.x, spec.z, expectedBaseY)
	end
	local startPos = Vector3.new(spawnX, startFloorY + hipOffset, spawnZ)

	local lookTarget: Vector3
	if spec.waypoints and #spec.waypoints >= 2 then
		local wp2 = spec.waypoints[2]
		lookTarget = Vector3.new(wp2.x, startPos.Y, wp2.z)
	elseif spec.lookAtX and spec.lookAtZ then
		lookTarget = Vector3.new(spec.lookAtX, startPos.Y, spec.lookAtZ)
	else
		lookTarget = startPos + Vector3.new(0, 0, 1)
	end
	if (lookTarget - startPos).Magnitude < 0.01 then
		lookTarget = startPos + Vector3.new(0, 0, 1)
	end

	rig:PivotTo(CFrame.lookAt(startPos, lookTarget))

	-- Set atribut perilaku ambient client-side
	rig:SetAttribute("AmbientMode", resolvedMode)
	rig:SetAttribute("RoleTitle", spec.roleTitle)
	rig:SetAttribute("FloorY", startFloorY)

	if spec.walkSpeed then
		rig:SetAttribute("WalkSpeed", spec.walkSpeed)
	end
	if spec.bridgeX and spec.bridgeHalfSpan and spec.bridgeLift then
		rig:SetAttribute("BridgeX", spec.bridgeX)
		rig:SetAttribute("BridgeHalfSpan", spec.bridgeHalfSpan)
		rig:SetAttribute("BridgeLift", spec.bridgeLift)
	end

	if spec.waypoints and #spec.waypoints >= 2 then
		rig:SetAttribute("WaypointCount", #spec.waypoints)
		for wpIdx, wp in ipairs(spec.waypoints) do
			local wpFloorY = resolveSurfaceY(wp.x, wp.z, wp.y or expectedBaseY)
			local wpVec = Vector3.new(wp.x, wpFloorY + hipOffset, wp.z)
			rig:SetAttribute("Waypoint_" .. tostring(wpIdx), wpVec)
		end
		-- Kompatibilitas mundur dengan atribut PatrolTo
		local lastWp = spec.waypoints[#spec.waypoints]
		local lastFloorY = resolveSurfaceY(lastWp.x, lastWp.z, lastWp.y or expectedBaseY)
		rig:SetAttribute("PatrolTo", Vector3.new(lastWp.x, lastFloorY + hipOffset, lastWp.z))
	end

	if spec.chatPairId then
		rig:SetAttribute("ChatPairId", spec.chatPairId)
	end
	if spec.chatSpeakerIdx then
		rig:SetAttribute("ChatSpeakerIndex", spec.chatSpeakerIdx)
	end
	if spec.chatLines then
		rig:SetAttribute("ChatLines", spec.chatLines)
	end

	if spec.rallyGroup then
		rig:SetAttribute("RallyGroup", spec.rallyGroup)
	end
	if spec.rallySide then
		rig:SetAttribute("RallySide", spec.rallySide)
	end

	rig.Parent = wargaFolder
end

-- =========================================================================
-- F. BOLA TENIS & SHUTTLECOCK AKTIF + KUCING ORANYE TIDUR DI SAMPING BANG MIAW
-- =========================================================================
local tennisCourtY = resolveSurfaceY(-228.0, 82.0, 0.32)
local tennisBall = Instance.new("Part")
tennisBall.Name = "TennisBall"
tennisBall.Shape = Enum.PartType.Ball
tennisBall.Size = Vector3.new(0.55, 0.55, 0.55)
tennisBall.Color = Color3.fromRGB(220, 248, 54)
tennisBall.Material = Enum.Material.SmoothPlastic
tennisBall.TopSurface = Enum.SurfaceType.Smooth
tennisBall.BottomSurface = Enum.SurfaceType.Smooth
tennisBall.Anchored = true
tennisBall.CanCollide = false
tennisBall.CanQuery = false
tennisBall.CanTouch = false
tennisBall.CastShadow = true
tennisBall.CFrame = CFrame.new(-228.0, tennisCourtY + 3.6, 82.0)
tennisBall:SetAttribute("CourtGroundY", tennisCourtY)
tennisBall.Parent = wargaFolder

local badmintonCourtY = resolveSurfaceY(208.0, 110.0, 0.32)
local shuttlecock = Instance.new("Part")
shuttlecock.Name = "Shuttlecock"
shuttlecock.Size = Vector3.new(0.42, 0.42, 0.62)
shuttlecock.Color = Color3.fromRGB(250, 250, 252)
shuttlecock.Material = Enum.Material.SmoothPlastic
shuttlecock.TopSurface = Enum.SurfaceType.Smooth
shuttlecock.BottomSurface = Enum.SurfaceType.Smooth
shuttlecock.Anchored = true
shuttlecock.CanCollide = false
shuttlecock.CanQuery = false
shuttlecock.CanTouch = false
shuttlecock.CastShadow = false
shuttlecock.CFrame = CFrame.new(208.0, badmintonCourtY + 5.8, 110.0)
shuttlecock:SetAttribute("CourtGroundY", badmintonCourtY)
shuttlecock.Parent = wargaFolder

-- Kucing kampung oranye meringkuk tidur di dekat kaki Bang Miaw (Folder, bukan Model NPC agar hitungan Model = tepat 54)
local catFloorY = resolveSurfaceY(21.0, 20.6, 0.32)
local catFolder = Instance.new("Folder")
catFolder.Name = "Prop_KucingTidurMiaw"

local function makeStaticCatPart(name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = catFolder
end

local catOrange = Color3.fromRGB(238, 146, 54)
local catCream = Color3.fromRGB(250, 236, 210)
makeStaticCatPart(
	"CatBody",
	Vector3.new(1.25, 0.62, 0.96),
	CFrame.new(21.0, catFloorY + 0.31, 20.6) * CFrame.Angles(0, math.rad(28), 0),
	catOrange,
	Enum.PartType.Ball
)
makeStaticCatPart(
	"CatHead",
	Vector3.new(0.68, 0.58, 0.64),
	CFrame.new(20.52, catFloorY + 0.36, 20.28) * CFrame.Angles(0, math.rad(15), 0),
	catOrange,
	Enum.PartType.Ball
)
makeStaticCatPart(
	"CatTail",
	Vector3.new(0.22, 0.20, 0.78),
	CFrame.new(21.52, catFloorY + 0.16, 20.92) * CFrame.Angles(0, math.rad(-35), 0),
	catCream
)
catFolder.Parent = wargaFolder

-- Parent sekali ke Workspace.Map.Environment untuk performa optimal
wargaFolder.Parent = envFolder

return {
	status = "ok",
	citizenModelsInstalled = #CITIZEN_SPECS,
	tennisBall = tennisBall:GetFullName(),
	shuttlecock = shuttlecock:GetFullName(),
	container = wargaFolder:GetFullName(),
}
