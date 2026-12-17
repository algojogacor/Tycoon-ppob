-- tools/stage0_polish/02_exchange_and_quest_npcs.luau
-- Stage 0 World Contract:
-- 1. Builds Workspace.Map.ExchangePoints with 4 distinct Indonesian models:
--    - tukang_parkir (near Alun-Alun / Halte Angkot)
--    - minimarket_lokal (at Deret Ruko / Warung SE ring — generic, 0 real brands)
--    - spbu_umum ("POS BBM UMUM & TUKAR PECAHAN" on main boulevard — generic red-cream, 0 real brands)
--    - pos_bank_lokal (on Bank Kampung Harapan marble portico at (+52, 0.65, +76))
--    Each has: R15 attendant, NPCAnchor, PromptPart + ProximityPrompt named ExchangePrompt
--    (ActionText="Tukar Uang", ClickablePrompt=false, RequiresLineOfSight=false, MaxActivationDistance=10).
-- 2. Builds Workspace.Map.QuestNPCs with 6 distinct R15 Story Quest Givers:
--    - quest_bu_tini (Warung Bu Tini)
--    - quest_mbak_rani (Bank Kampung Harapan)
--    - quest_pak_rt (Balai Desa Joglo RW 02)
--    - quest_pak_guru (SD Negeri Kampung Harapan)
--    - quest_ustadz_hasyim (Musholla Agung Al-Ikhlas)
--    - quest_pak_darto (Dermaga Pancing Sungai)
--    Each has: R15 rig, PromptPart + ProximityPrompt named QuestPrompt
--    (ActionText="Ngobrol", ClickablePrompt=false, RequiresLineOfSight=false, MaxActivationDistance=10)
--    and subtle overhead nameplate (MaxDistance=28, AlwaysOnTop=false).
--
-- Idempotent & Zero-Script & Zero-Physics on NPCs (Anchored HRP, EvaluateStateMachine=false).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local mapFolder = Workspace:FindFirstChild("Map")
assert(mapFolder, "[02_exchange_and_quest_npcs] Workspace.Map tidak ditemukan!")
local env = mapFolder:FindFirstChild("Environment")

local assets = ReplicatedStorage:FindFirstChild("Assets")
assert(assets, "[02_exchange_and_quest_npcs] ReplicatedStorage.Assets tidak ditemukan!")
local customersFolder = assets:FindFirstChild("Customers") or assets:FindFirstChild("CustomerRigs")
assert(customersFolder, "[02_exchange_and_quest_npcs] ReplicatedStorage.Assets.Customers tidak ditemukan!")

-- Reset target folders idempotently
local oldEx = mapFolder:FindFirstChild("ExchangePoints")
if oldEx then oldEx:Destroy() end
local oldQuests = mapFolder:FindFirstChild("QuestNPCs")
if oldQuests then oldQuests:Destroy() end
task.wait()

local exchangeRoot = Instance.new("Folder")
exchangeRoot.Name = "ExchangePoints"
exchangeRoot.Parent = mapFolder

local questRoot = Instance.new("Folder")
questRoot.Name = "QuestNPCs"
questRoot.Parent = mapFolder

-- Keep backward-compatible Workspace.Map.ExchangePoint Part at (+52, 0.65, +76)
local legacyEx = mapFolder:FindFirstChild("ExchangePoint")
if legacyEx and legacyEx:IsA("BasePart") then
	legacyEx.CFrame = CFrame.new(52, 0.65, 76)
	legacyEx.Anchored = true
	legacyEx.CanCollide = false
	legacyEx.CanQuery = false
	legacyEx.Transparency = 1
end

local createdParts = 0

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	canCollide: boolean?,
	canQuery: boolean?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	if shape then p.Shape = shape end
	p.Anchored = true
	local col = if canCollide == nil then true else canCollide
	p.CanCollide = col
	p.CanQuery = if canQuery == nil then col else canQuery
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	createdParts += 1
	return p
end

local function makeDeco(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?
): Part
	return makePart(parent, name, size, cf, color, material, transparency, false, false, shape)
end

local function makeCyl(
	parent: Instance,
	name: string,
	radius: number,
	height: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?
): Part
	return makePart(
		parent,
		name,
		Vector3.new(height, radius * 2, radius * 2),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		0,
		canCollide,
		canCollide,
		Enum.PartType.Cylinder
	)
end

local function makeInvisibleAnchor(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	createdParts += 1
	return p
end

local function addSign(part: BasePart, face: Enum.NormalId, title: string, subtitle: string?, bgCol: Color3, fgCol: Color3, subCol: Color3?, strokeCol: Color3?)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SignGui"
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0.2
	sg.Parent = part

	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = bgCol
	f.BorderSizePixel = 0
	f.Parent = sg

	if strokeCol then
		local st = Instance.new("UIStroke")
		st.Color = strokeCol
		st.Thickness = 4
		st.Parent = f
	end

	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.Size = if subtitle then UDim2.new(0.94, 0, 0.56, 0) else UDim2.new(0.94, 0, 0.84, 0)
	t.Position = UDim2.new(0.03, 0, 0.08, 0)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextWrapped = true
	t.TextColor3 = fgCol
	t.Text = title
	t.AutoLocalize = false
	t.Parent = f

	if subtitle then
		local s = Instance.new("TextLabel")
		s.Name = "Subtitle"
		s.Size = UDim2.new(0.92, 0, 0.30, 0)
		s.Position = UDim2.new(0.04, 0, 0.65, 0)
		s.BackgroundTransparency = 1
		s.Font = Enum.Font.GothamBold
		s.TextScaled = true
		s.TextWrapped = true
		s.TextColor3 = subCol or Color3.fromRGB(255, 240, 178)
		s.Text = subtitle
		s.AutoLocalize = false
		s.Parent = f
	end
end

-- =========================================================================
-- R15 NPC HELPER (CLONES VERIFIED R15 RIGS, ZERO SCRIPTS, ZERO PHYSICS)
-- =========================================================================
local R15_LIMBS: { [string]: boolean } = {
	Head = true, UpperTorso = true, LowerTorso = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
	RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
	RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
}

local function measureHipOffset(rig: Model): number
	local attr = rig:GetAttribute("MeasuredHipOffset")
	if typeof(attr) == "number" and attr >= 2.2 and attr <= 4.2 then
		return attr
	end
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then return 3.0 end
	local minY = math.huge
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") and R15_LIMBS[d.Name] then
			local by = d.Position.Y - d.Size.Y * 0.5
			if by < minY then minY = by end
		end
	end
	if minY == math.huge then return 3.0 end
	return math.clamp(hrp.Position.Y - minY, 2.2, 4.2)
end

local function weldPartTo(targetPart: BasePart, prop: BasePart, offsetCf: CFrame)
	prop.CFrame = targetPart.CFrame * offsetCf
	prop.Anchored = false
	prop.CanCollide = false
	prop.CanQuery = false
	prop.CanTouch = false
	prop.Massless = true
	local wc = Instance.new("WeldConstraint")
	wc.Part0 = targetPart
	wc.Part1 = prop
	wc.Parent = prop
end

local function addSubtleNameplate(rig: Model, nameText: string, roleText: string, accentColor: Color3)
	local head = rig:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end

	local old = head:FindFirstChild("NpcNameplate")
	if old then old:Destroy() end

	local bb = Instance.new("BillboardGui")
	bb.Name = "NpcNameplate"
	bb.Adornee = head
	bb.Size = UDim2.fromOffset(146, 36)
	bb.StudsOffset = Vector3.new(0, 2.15, 0)
	bb.MaxDistance = 28
	bb.AlwaysOnTop = false
	bb.Active = false
	bb.Parent = head

	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Color3.fromRGB(28, 34, 32)
	pill.BackgroundTransparency = 0.18
	pill.BorderSizePixel = 0
	pill.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = pill

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 1.6
	stroke.Parent = pill

	local main = Instance.new("TextLabel")
	main.Name = "NameLabel"
	main.Size = UDim2.new(0.92, 0, 0.56, 0)
	main.Position = UDim2.new(0.04, 0, 0.04, 0)
	main.BackgroundTransparency = 1
	main.Font = Enum.Font.GothamBold
	main.TextScaled = true
	main.TextColor3 = Color3.fromRGB(255, 250, 232)
	main.Text = nameText
	main.AutoLocalize = false
	main.Parent = pill

	local sub = Instance.new("TextLabel")
	sub.Name = "RoleLabel"
	sub.Size = UDim2.new(0.92, 0, 0.36, 0)
	sub.Position = UDim2.new(0.04, 0, 0.58, 0)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.Gotham
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(244, 224, 152)
	sub.Text = roleText
	sub.AutoLocalize = false
	sub.Parent = pill
end

local function spawnR15Npc(
	parent: Instance,
	rigName: string,
	templateKey: string,
	floorPos: Vector3,
	lookAtPos: Vector3,
	style: {
		skin: Color3?,
		shirt: Color3?,
		pants: Color3?,
		hat: Color3?,
		prop: string?,
		propColor: Color3?,
		nameplateTitle: string?,
		nameplateRole: string?,
		nameplateAccent: Color3?,
	}
): Model
	local tpl = customersFolder:FindFirstChild(templateKey)
		or customersFolder:FindFirstChild("bapak_tagihan")
		or customersFolder:FindFirstChildOfClass("Model")
	assert(tpl and tpl:IsA("Model"), "[02_exchange_and_quest_npcs] Tidak ada template R15 di ReplicatedStorage.Assets.Customers!")

	local rig = tpl:Clone()
	rig.Name = rigName
	local hip = measureHipOffset(rig)
	rig:SetAttribute("MeasuredHipOffset", hip)

	-- Strip any stray scripts, sounds, prompts, old billboards
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("BillboardGui") then
			d:Destroy()
		end
	end

	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	assert(hrp and hrp:IsA("BasePart"), "R15 rig missing HumanoidRootPart: " .. rigName)
	rig.PrimaryPart = hrp

	-- Style clothing & skin cleanly
	local bc = rig:FindFirstChildOfClass("BodyColors")
	if style.skin then
		if bc then
			bc.HeadColor3 = style.skin
			bc.LeftArmColor3 = style.skin
			bc.RightArmColor3 = style.skin
		end
		for _, nm in ipairs({ "Head", "LeftHand", "RightHand" }) do
			local p = rig:FindFirstChild(nm)
			if p and p:IsA("BasePart") then p.Color = style.skin end
		end
	end
	if style.shirt then
		local s = rig:FindFirstChildOfClass("Shirt")
		if s then
			s.Color3 = style.shirt
		else
			if bc then bc.TorsoColor3 = style.shirt end
			local ut = rig:FindFirstChild("UpperTorso")
			if ut and ut:IsA("BasePart") then ut.Color = style.shirt end
		end
	end
	if style.pants then
		local pt = rig:FindFirstChildOfClass("Pants")
		if pt then
			pt.Color3 = style.pants
		else
			if bc then
				bc.LeftLegColor3 = style.pants
				bc.RightLegColor3 = style.pants
			end
		end
	end
	if style.hat then
		for _, ch in ipairs(rig:GetChildren()) do
			if ch:IsA("Accessory") then
				local h = ch:FindFirstChild("Handle")
				if h and h:IsA("BasePart") then
					local sm = h:FindFirstChildOfClass("SpecialMesh")
					if sm and sm.TextureId ~= "" then
						sm.VertexColor = Vector3.new(style.hat.R, style.hat.G, style.hat.B)
					else
						h.Color = style.hat
					end
				end
			elseif ch:IsA("BasePart") and (ch.Name == "Hijab" or ch.Name == "Peci" or ch.Name == "Cap") then
				ch.Color = style.hat
			end
		end
	end

	-- Position upright facing target BEFORE attaching custom welded props
	local rootPos = Vector3.new(floorPos.X, floorPos.Y + hip, floorPos.Z)
	local flatLook = Vector3.new(lookAtPos.X, rootPos.Y, lookAtPos.Z)
	if (flatLook - rootPos).Magnitude < 0.1 then
		flatLook = rootPos + Vector3.new(0, 0, -5)
	end
	rig:PivotTo(CFrame.lookAt(rootPos, flatLook))

	-- Attach optional Indonesian role prop welded cleanly to torso/hand/head
	local ut = rig:FindFirstChild("UpperTorso") :: BasePart?
	local rHand = rig:FindFirstChild("RightHand") :: BasePart?
	local head = rig:FindFirstChild("Head") :: BasePart?
	if style.prop == "parking_vest" and ut then
		local vest = Instance.new("Part")
		vest.Name = "RompiParkir"
		vest.Size = Vector3.new(ut.Size.X + 0.14, ut.Size.Y + 0.06, ut.Size.Z + 0.14)
		vest.Color = Color3.fromRGB(246, 118, 28)
		vest.Material = Enum.Material.Fabric
		vest.Parent = rig
		weldPartTo(ut, vest, CFrame.new(0, 0, 0))
		local stripe = Instance.new("Part")
		stripe.Name = "StripReflektor"
		stripe.Size = Vector3.new(ut.Size.X + 0.18, 0.22, ut.Size.Z + 0.18)
		stripe.Color = Color3.fromRGB(224, 232, 214)
		stripe.Material = Enum.Material.SmoothPlastic
		stripe.Parent = rig
		weldPartTo(ut, stripe, CFrame.new(0, -0.25, 0))
	elseif style.prop == "apron" and ut then
		local apron = Instance.new("Part")
		apron.Name = "CelemekWarung"
		apron.Size = Vector3.new(ut.Size.X * 0.92, 1.85, 0.12)
		apron.Color = style.propColor or Color3.fromRGB(32, 148, 102)
		apron.Material = Enum.Material.Fabric
		apron.Parent = rig
		weldPartTo(ut, apron, CFrame.new(0, -0.55, -(ut.Size.Z * 0.5 + 0.05)))
	elseif style.prop == "lanyard" and ut then
		local badge = Instance.new("Part")
		badge.Name = "KartuID"
		badge.Size = Vector3.new(0.45, 0.62, 0.06)
		badge.Color = style.propColor or Color3.fromRGB(248, 246, 236)
		badge.Material = Enum.Material.SmoothPlastic
		badge.Parent = rig
		weldPartTo(ut, badge, CFrame.new(0.28, 0.05, -(ut.Size.Z * 0.5 + 0.05)))
	elseif style.prop == "clipboard" and rHand then
		local board = Instance.new("Part")
		board.Name = "PapanCatat"
		board.Size = Vector3.new(0.85, 1.10, 0.08)
		board.Color = Color3.fromRGB(134, 88, 48)
		board.Material = Enum.Material.Wood
		board.Parent = rig
		weldPartTo(rHand, board, CFrame.new(0, -0.25, -0.45) * CFrame.Angles(math.rad(-25), 0, 0))
	elseif style.prop == "book" and rHand then
		local book = Instance.new("Part")
		book.Name = "BukuPelajaran"
		book.Size = Vector3.new(0.75, 0.98, 0.18)
		book.Color = Color3.fromRGB(38, 102, 168)
		book.Material = Enum.Material.SmoothPlastic
		book.Parent = rig
		weldPartTo(rHand, book, CFrame.new(0, -0.22, -0.42) * CFrame.Angles(math.rad(-20), 0, 0))
	elseif style.prop == "peci_white" and head then
		local peci = Instance.new("Part")
		peci.Name = "PeciPutih"
		peci.Size = Vector3.new(1.18, 0.52, 1.24)
		peci.Color = Color3.fromRGB(248, 248, 244)
		peci.Material = Enum.Material.Fabric
		peci.Parent = rig
		weldPartTo(head, peci, CFrame.new(0, 0.58, 0))
	elseif style.prop == "fishing_rod" and rHand then
		local rod = Instance.new("Part")
		rod.Name = "JoranBambu"
		rod.Shape = Enum.PartType.Cylinder
		rod.Size = Vector3.new(7.4, 0.14, 0.14)
		rod.Color = Color3.fromRGB(168, 134, 68)
		rod.Material = Enum.Material.Wood
		rod.Parent = rig
		weldPartTo(rHand, rod, CFrame.new(0, 0.25, -3.2) * CFrame.Angles(0, math.rad(90), math.rad(22)))
		local line = Instance.new("Part")
		line.Name = "TaliPancing"
		line.Size = Vector3.new(0.04, 4.2, 0.04)
		line.Color = Color3.fromRGB(224, 232, 236)
		line.Material = Enum.Material.SmoothPlastic
		line.Parent = rig
		weldPartTo(rHand, line, CFrame.new(0, -1.2, -6.4))
	end

	-- Lock Zero-Physics R15 (HRP Anchored, all other parts unanchored+welded+massless+non-collide)
	local connected: { [BasePart]: boolean } = { [hrp] = true }
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			if (d :: any).Part0 then connected[(d :: any).Part0] = true end
			if (d :: any).Part1 then connected[(d :: any).Part1] = true end
		end
	end
	local fallbackWeld = (head or hrp) :: BasePart
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			if d == hrp then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			else
				if not connected[d] then
					local wc = Instance.new("WeldConstraint")
					wc.Part0 = fallbackWeld
					wc.Part1 = d
					wc.Parent = d
				end
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
			end
		end
	end

	local hum = rig:FindFirstChildOfClass("Humanoid") or Instance.new("Humanoid")
	hum.Parent = rig
	hum.EvaluateStateMachine = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	if not hum:FindFirstChildOfClass("Animator") then
		local anim = Instance.new("Animator")
		anim.Parent = hum
	end

	if style.nameplateTitle then
		addSubtleNameplate(rig, style.nameplateTitle, style.nameplateRole or "", style.nameplateAccent or Color3.fromRGB(242, 198, 68))
	end

	rig.Parent = parent
	return rig
end

-- =========================================================================
-- DEDUPLICATE OVERLAPPING AMBIENT TOKOH IN WargaAmbient (KEEPING ALL 54 ALIVE!)
-- =========================================================================
local wargaAmbient = env and env:FindFirstChild("WargaAmbient")
if wargaAmbient then
	local function relocateAmbient(npcName: string, newFloor: Vector3, newLook: Vector3, newRole: string)
		local npc = wargaAmbient:FindFirstChild(npcName)
		if npc and npc:IsA("Model") then
			local hip = measureHipOffset(npc)
			local pos = Vector3.new(newFloor.X, newFloor.Y + hip, newFloor.Z)
			local look = Vector3.new(newLook.X, pos.Y, newLook.Z)
			npc:PivotTo(CFrame.lookAt(pos, look))
			npc:SetAttribute("HomeX", newFloor.X)
			npc:SetAttribute("HomeZ", newFloor.Z)
			npc:SetAttribute("RoleTitle", newRole)
		end
	end
	-- Relocate the 3 static Tokoh that overlap QuestNPCs to friendly nearby helper spots (0 twins, still 54 citizens!)
	relocateAmbient("Tokoh_45_BuTiniWarungKopi", Vector3.new(55.5, 0.28, 11.5), Vector3.new(52.0, 0.28, 18.0), "Pelanggan Kopi Warung")
	relocateAmbient("Tokoh_46_MbakRaniTellerBank", Vector3.new(60.5, 0.65, 75.8), Vector3.new(52.0, 0.65, 65.0), "Satpam Bank Kampung")
	relocateAmbient("Tokoh_49_PakDartoPemancingDermaga", Vector3.new(235.6, 0.85, 9.0), Vector3.new(240.0, 0.85, 12.2), "Teman Mancing Sungai")
end

-- =========================================================================
-- PART 1: 4 INDONESIAN EXCHANGE POINTS (Workspace.Map.ExchangePoints)
-- =========================================================================
local COL_CREAM = Color3.fromRGB(246, 238, 220)
local COL_WOOD = Color3.fromRGB(124, 80, 44)
local COL_EMERALD = Color3.fromRGB(22, 124, 76)
local COL_GOLD = Color3.fromRGB(226, 178, 52)
local COL_SPBU_RED = Color3.fromRGB(196, 46, 42)

-- Clear any inner PohonKampung directly colliding with the SPBU forecourt (+35, -116) or Minimarket (+66, -18)
local treesFolder = env and env:FindFirstChild("PepohonanKampung")
if treesFolder then
	for _, tr in ipairs(treesFolder:GetChildren()) do
		if tr:IsA("Model") then
			local tcf = tr:GetBoundingBox()
			local p = tcf.Position
			local inSpbu = (p.X >= 18 and p.X <= 53 and p.Z >= -134 and p.Z <= -98)
			local inMini = (p.X >= 52 and p.X <= 80 and p.Z >= -32 and p.Z <= -4)
			local inParkir = (p.X >= 36 and p.X <= 48 and p.Z >= 27 and p.Z <= 38)
			if inSpbu or inMini or inParkir then
				tr:Destroy()
			end
		end
	end
end

local function attachExchangePrompt(model: Model, promptPos: Vector3, objectText: string, exchangeId: string)
	local pp = makeInvisibleAnchor(model, "PromptPart", Vector3.new(2.2, 2.2, 2.2), CFrame.new(promptPos))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ExchangePrompt"
	prompt.ActionText = "Tukar Uang"
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.ClickablePrompt = false
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 10
	prompt.Enabled = true
	prompt.Parent = pp
	model:SetAttribute("ExchangePointId", exchangeId)
end

-- -------------------------------------------------------------------------
-- 1) tukang_parkir (near Alun-Alun / Halte Angkot at +42.5, 0.22, +32.5)
-- -------------------------------------------------------------------------
do
	local m = Instance.new("Model")
	m.Name = "tukang_parkir"
	local cf = CFrame.new(42.5, 0.22, 32.5) * CFrame.Angles(0, math.rad(52), 0) -- faces SW toward Alun-Alun & Halte

	makePart(m, "AlasPosParkir", Vector3.new(8.2, 0.24, 7.6), cf * CFrame.new(0, 0.04, 0), Color3.fromRGB(182, 174, 158), Enum.Material.Concrete, 0, true)
	-- Striped Orange-White Parking Umbrella (Payung Parkir)
	makeCyl(m, "TiangPayung", 0.14, 8.2, cf * CFrame.new(1.8, 4.2, 1.2), Color3.fromRGB(168, 172, 178), Enum.Material.Metal, true)
	for i = 0, 5 do
		local a = math.rad(i * 60)
		local col = if i % 2 == 0 then Color3.fromRGB(236, 118, 34) else Color3.fromRGB(248, 246, 238)
		local segCf = cf * CFrame.new(1.8, 8.15, 1.2) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-18), 0, 0) * CFrame.new(0, 0, -1.65)
		makeDeco(m, "KanopiPayung_" .. (i + 1), Vector3.new(2.2, 0.14, 3.4), segCf, col, Enum.Material.Fabric, 0)
	end
	-- Folding stool, money box, 2 orange traffic cones, and Blue "P" Parking Signboard
	makeDeco(m, "BangkuLipat", Vector3.new(1.6, 1.3, 1.4), cf * CFrame.new(1.9, 0.80, 1.6), Color3.fromRGB(48, 118, 178), Enum.Material.SmoothPlastic, 0)
	makeDeco(m, "KotakReceh", Vector3.new(1.1, 0.55, 0.8), cf * CFrame.new(0.4, 1.0, 1.5), COL_WOOD, Enum.Material.WoodPlanks, 0)
	for cIdx, cx in ipairs({ -2.8, 2.8 }) do
		makeDeco(m, "ConeBase_" .. cIdx, Vector3.new(1.1, 0.16, 1.1), cf * CFrame.new(cx, 0.24, -2.8), Color3.fromRGB(234, 96, 32), Enum.Material.SmoothPlastic, 0)
		makeCyl(m, "ConeBody_" .. cIdx, 0.36, 1.5, cf * CFrame.new(cx, 1.05, -2.8), Color3.fromRGB(234, 96, 32), Enum.Material.SmoothPlastic, false)
	end
	makeCyl(m, "TiangPapanP", 0.12, 6.2, cf * CFrame.new(-2.4, 3.2, 1.6), Color3.fromRGB(168, 174, 180), Enum.Material.Metal, true)
	local pSign = makeDeco(m, "PapanParkirP", Vector3.new(3.4, 2.6, 0.18), cf * CFrame.new(-2.4, 5.6, 1.52), Color3.fromRGB(28, 92, 168), Enum.Material.SmoothPlastic, 0)
	addSign(pSign, Enum.NormalId.Front, "POS PARKIR", "TUKAR RECEH 1K–5K", Color3.fromRGB(28, 92, 168), Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 234, 134), Color3.fromRGB(255, 255, 255))

	local npcFloor = (cf * CFrame.new(-0.2, 0.16, 0.4)).Position
	local lookTarget = (cf * CFrame.new(-0.2, 0.16, -6.0)).Position
	makeInvisibleAnchor(m, "NPCAnchor", Vector3.new(2, 0.4, 2), CFrame.lookAt(npcFloor + Vector3.new(0, 0.2, 0), lookTarget + Vector3.new(0, 0.2, 0)))
	spawnR15Npc(m, "Attendant_TukangParkir", "warga_ronda", npcFloor, lookTarget, {
		skin = Color3.fromRGB(206, 152, 114),
		shirt = Color3.fromRGB(58, 72, 92),
		pants = Color3.fromRGB(48, 52, 58),
		hat = Color3.fromRGB(236, 118, 34),
		prop = "parking_vest",
		nameplateTitle = "Bang Joni",
		nameplateRole = "Tukang Parkir • Tukar Receh",
		nameplateAccent = Color3.fromRGB(246, 138, 42),
	})
	attachExchangePrompt(m, npcFloor + Vector3.new(0, 2.9, 0), "Tukang Parkir (Receh 1k–5k)", "tukang_parkir")
	m.Parent = exchangeRoot
end

-- -------------------------------------------------------------------------
-- 2) minimarket_lokal (Deret Ruko / Warung SE Ring at +66, 0.22, -18, facing West)
-- -------------------------------------------------------------------------
do
	local m = Instance.new("Model")
	m.Name = "minimarket_lokal"
	local cf = CFrame.new(66.0, 0.22, -18.0) * CFrame.Angles(0, math.rad(90), 0) -- -Z_local faces -X (toward Alun-Alun!)

	makePart(m, "PelataranMini", Vector3.new(22.0, 0.28, 22.0), cf * CFrame.new(0, 0.04, 0), Color3.fromRGB(192, 184, 168), Enum.Material.Concrete, 0, true)
	makePart(m, "LantaiMini", Vector3.new(20.0, 0.45, 16.0), cf * CFrame.new(0, 0.36, 2.0), Color3.fromRGB(242, 238, 228), Enum.Material.Marble, 0, true)
	makePart(m, "BadanMini", Vector3.new(19.2, 10.6, 14.5), cf * CFrame.new(0, 5.85, 2.6), COL_CREAM, Enum.Material.Concrete, 0, true)
	makePart(m, "LisHijauMini", Vector3.new(19.5, 2.4, 14.8), cf * CFrame.new(0, 1.80, 2.6), COL_EMERALD, Enum.Material.Concrete, 0, true)
	-- Storefront glass + visible interior shelving stripes + double door
	makePart(m, "KacaMiniL", Vector3.new(6.2, 6.2, 0.24), cf * CFrame.new(-5.8, 5.6, -4.7), Color3.fromRGB(184, 226, 238), Enum.Material.Glass, 0.38, true)
	makePart(m, "KacaMiniR", Vector3.new(6.2, 6.2, 0.24), cf * CFrame.new(5.8, 5.6, -4.7), Color3.fromRGB(184, 226, 238), Enum.Material.Glass, 0.38, true)
	makePart(m, "PintuMini", Vector3.new(4.8, 7.2, 0.24), cf * CFrame.new(0, 4.2, -4.7), Color3.fromRGB(164, 214, 228), Enum.Material.Glass, 0.42, true)
	-- Striped Emerald-Gold-Cream Awning + Stepped Roof
	for i = 0, 5 do
		local c = if i % 3 == 0 then COL_EMERALD elseif i % 3 == 1 then COL_GOLD else COL_CREAM
		makeDeco(m, "KanopiMini_" .. (i + 1), Vector3.new(3.4, 0.22, 4.4), cf * CFrame.new(-8.5 + i * 3.4, 9.6, -6.6) * CFrame.Angles(math.rad(-14), 0, 0), c, Enum.Material.Fabric, 0)
	end
	makePart(m, "AtapMini1", Vector3.new(21.6, 0.85, 17.2), cf * CFrame.new(0, 11.6, 2.4), Color3.fromRGB(24, 98, 62), Enum.Material.Slate, 0, true)
	makePart(m, "AtapMini2", Vector3.new(15.6, 1.8, 11.6), cf * CFrame.new(0, 12.9, 2.4), Color3.fromRGB(18, 82, 52), Enum.Material.Slate, 0, true)
	-- Fascia Sign ("MINIMARKET WARGA • SERBA ADA & TUKAR PECAHAN", elevated cleanly above awning!)
	local mSign = makeDeco(m, "PapanMinimarket", Vector3.new(18.6, 2.7, 0.32), cf * CFrame.new(0, 12.6, -5.2), COL_EMERALD, Enum.Material.SmoothPlastic, 0)
	addSign(mSign, Enum.NormalId.Front, "MINIMARKET WARGA", "SERBA ADA • TUKAR PECAHAN 5K / 10K / 20K", COL_EMERALD, Color3.fromRGB(255, 252, 236), Color3.fromRGB(255, 232, 134), COL_GOLD)
	-- Outdoor Exchange Counter Desk + Standee + Bench
	makePart(m, "MejaKasirLuar", Vector3.new(4.4, 3.0, 2.0), cf * CFrame.new(-4.8, 2.0, -7.2), COL_WOOD, Enum.Material.WoodPlanks, 0, true)
	makeDeco(m, "BangkuTerasMini", Vector3.new(5.2, 1.35, 1.5), cf * CFrame.new(5.8, 1.25, -7.4), COL_WOOD, Enum.Material.WoodPlanks, 0)
	local standee = makeDeco(m, "StandeeTukarMini", Vector3.new(2.2, 3.4, 0.22), cf * CFrame.new(1.6, 2.25, -8.8), COL_GOLD, Enum.Material.SmoothPlastic, 0)
	addSign(standee, Enum.NormalId.Front, "TUKAR UANG", "5K • 10K • 20K", Color3.fromRGB(26, 108, 68), Color3.fromRGB(255, 252, 232))

	local npcFloor = (cf * CFrame.new(-4.8, 0.58, -5.8)).Position
	local lookTarget = (cf * CFrame.new(-4.8, 0.58, -12.0)).Position
	makeInvisibleAnchor(m, "NPCAnchor", Vector3.new(2, 0.4, 2), CFrame.lookAt(npcFloor + Vector3.new(0, 0.2, 0), lookTarget + Vector3.new(0, 0.2, 0)))
	spawnR15Npc(m, "Attendant_Minimarket", "karyawan_qris", npcFloor, lookTarget, {
		skin = Color3.fromRGB(238, 198, 166),
		shirt = Color3.fromRGB(32, 152, 92),
		pants = Color3.fromRGB(42, 48, 56),
		prop = "lanyard",
		propColor = COL_GOLD,
		nameplateTitle = "Mbak Sinta",
		nameplateRole = "Kasir Minimarket • Tukar Uang",
		nameplateAccent = Color3.fromRGB(42, 186, 114),
	})
	attachExchangePrompt(m, (cf * CFrame.new(-4.8, 3.1, -8.4)).Position, "Minimarket Warga (5k–20k)", "minimarket_lokal")
	m.Parent = exchangeRoot
end

-- -------------------------------------------------------------------------
-- 3) spbu_umum ("POS BBM UMUM & TUKAR PECAHAN" on main boulevard +35, 0.22, -116, facing West)
--    Generic red-cream palette, ZERO real brands!
-- -------------------------------------------------------------------------
do
	local m = Instance.new("Model")
	m.Name = "spbu_umum"
	local cf = CFrame.new(35.0, 0.22, -116.0) * CFrame.Angles(0, math.rad(90), 0) -- -Z_local faces -X (JalanRaya_UtaraSelatan!)

	-- Concrete forecourt & driveway apron connecting cleanly to JalanRaya_UtaraSelatan
	makePart(m, "ForecourtSPBU", Vector3.new(32.0, 0.28, 28.0), cf * CFrame.new(0, 0.04, 0), Color3.fromRGB(168, 166, 160), Enum.Material.Concrete, 0, true)
	makePart(m, "AksesJalanSPBU", Vector3.new(22.0, 0.24, 6.2), cf * CFrame.new(0, 0.02, -16.2), Color3.fromRGB(154, 152, 146), Enum.Material.Concrete, 0, true)
	-- Tall Generic Red-Cream Canopy on 4 Sturdy Columns
	for _, px in ipairs({ -9.5, 9.5 }) do
		for _, pz in ipairs({ -6.5, 4.5 }) do
			makePart(m, "TiangKanopiSPBU", Vector3.new(1.5, 13.6, 1.5), cf * CFrame.new(px, 7.0, pz), COL_CREAM, Enum.Material.Concrete, 0, true)
			makePart(m, "BasisTiangSPBU", Vector3.new(1.85, 2.8, 1.85), cf * CFrame.new(px, 1.6, pz), COL_SPBU_RED, Enum.Material.Concrete, 0, true)
		end
	end
	makePart(m, "AtapKanopiSPBU", Vector3.new(26.5, 1.8, 17.5), cf * CFrame.new(0, 14.5, -1.0), COL_CREAM, Enum.Material.Metal, 0, true)
	makePart(m, "LisMerahKanopi", Vector3.new(26.9, 1.1, 17.9), cf * CFrame.new(0, 15.65, -1.0), COL_SPBU_RED, Enum.Material.SmoothPlastic, 0, false)
	local spbuSign = makeDeco(m, "PapanUtamaSPBU", Vector3.new(24.0, 2.6, 0.35), cf * CFrame.new(0, 15.0, -10.1), COL_SPBU_RED, Enum.Material.SmoothPlastic, 0)
	addSign(spbuSign, Enum.NormalId.Front, "POS BBM UMUM & TUKAR PECAHAN", "ISI BAHAN BAKAR • LAYANAN TUKAR UANG BESAR", COL_SPBU_RED, Color3.fromRGB(255, 250, 236), Color3.fromRGB(255, 234, 164), COL_CREAM)

	-- Raised Pump Island + 2 Generic Red-Cream Fuel Dispensers + Protective Yellow Bollards
	makePart(m, "PulauPompaBBM", Vector3.new(14.0, 0.55, 3.8), cf * CFrame.new(0, 0.45, -1.0), Color3.fromRGB(218, 212, 200), Enum.Material.Concrete, 0, true)
	for pIdx, px in ipairs({ -3.8, 3.8 }) do
		makePart(m, "DispenserBBM_" .. pIdx, Vector3.new(2.2, 5.2, 1.8), cf * CFrame.new(px, 3.3, -1.0), COL_CREAM, Enum.Material.Metal, 0, true)
		makeDeco(m, "TopiDispenser_" .. pIdx, Vector3.new(2.35, 1.15, 1.95), cf * CFrame.new(px, 5.7, -1.0), COL_SPBU_RED, Enum.Material.SmoothPlastic, 0)
		local meter = makeDeco(m, "LayarMeter_" .. pIdx, Vector3.new(1.5, 1.0, 0.12), cf * CFrame.new(px, 4.1, -1.94), Color3.fromRGB(32, 42, 46), Enum.Material.SmoothPlastic, 0)
		addSign(meter, Enum.NormalId.Front, "Rp 10.000", "LITER 01.00", Color3.fromRGB(26, 46, 38), Color3.fromRGB(134, 246, 158))
		makeDeco(m, "SelangBBM_" .. pIdx, Vector3.new(0.18, 2.8, 0.18), cf * CFrame.new(px + 1.18, 3.4, -1.0), Color3.fromRGB(36, 38, 42), Enum.Material.SmoothPlastic, 0)
	end
	for _, bx in ipairs({ -6.8, 6.8 }) do
		makeCyl(m, "BollardSPBU", 0.24, 2.4, cf * CFrame.new(bx, 1.5, -1.0), Color3.fromRGB(238, 194, 34), Enum.Material.Metal, false)
	end

	-- Rear Cream-Red Operator Booth + Safety Sign + Fire Extinguisher
	makePart(m, "PosKasirSPBU", Vector3.new(11.0, 7.6, 5.4), cf * CFrame.new(0, 4.0, 9.8), COL_CREAM, Enum.Material.Concrete, 0, true)
	makePart(m, "LisPosSPBU", Vector3.new(11.3, 1.8, 5.7), cf * CFrame.new(0, 1.1, 9.8), COL_SPBU_RED, Enum.Material.Concrete, 0, true)
	makePart(m, "KacaPosSPBU", Vector3.new(6.8, 3.2, 0.24), cf * CFrame.new(0, 4.4, 7.05), Color3.fromRGB(184, 224, 238), Enum.Material.Glass, 0.35, true)
	makePart(m, "AtapPosSPBU", Vector3.new(12.2, 0.55, 6.6), cf * CFrame.new(0, 8.05, 9.8), COL_SPBU_RED, Enum.Material.Metal, 0, true)
	makeCyl(m, "TabungAPAR", 0.35, 1.9, cf * CFrame.new(-4.8, 1.2, 6.8), Color3.fromRGB(214, 38, 34), Enum.Material.Metal, false)

	local npcFloor = (cf * CFrame.new(0, 0.72, -3.6)).Position
	local lookTarget = (cf * CFrame.new(0, 0.72, -12.0)).Position
	makeInvisibleAnchor(m, "NPCAnchor", Vector3.new(2, 0.4, 2), CFrame.lookAt(npcFloor + Vector3.new(0, 0.2, 0), lookTarget + Vector3.new(0, 0.2, 0)))
	spawnR15Npc(m, "Attendant_SPBU", "bapak_tagihan", npcFloor, lookTarget, {
		skin = Color3.fromRGB(214, 162, 122),
		shirt = COL_SPBU_RED,
		pants = Color3.fromRGB(52, 56, 64),
		hat = COL_SPBU_RED,
		prop = "lanyard",
		propColor = COL_CREAM,
		nameplateTitle = "Mas Hendra",
		nameplateRole = "Petugas Pos BBM • Tukar Besar",
		nameplateAccent = Color3.fromRGB(232, 74, 62),
	})
	attachExchangePrompt(m, npcFloor + Vector3.new(0, 2.9, 0), "Pos BBM Umum (Kapasitas Besar)", "spbu_umum")
	m.Parent = exchangeRoot
end

-- -------------------------------------------------------------------------
-- 4) pos_bank_lokal (inside/beside Bank Kampung Harapan at (+52, 0.65, +76))
-- -------------------------------------------------------------------------
do
	local m = Instance.new("Model")
	m.Name = "pos_bank_lokal"
	-- Centered cleanly on Bank Kampung Harapan marble portico at (+52, 0.65, +76) facing South (-Z)
	local deskCf = CFrame.new(53.4, 0.65, 78.2)
	makePart(m, "MejaKasBankUtama", Vector3.new(5.6, 3.1, 2.2), deskCf * CFrame.new(0, 1.55, 0), COL_EMERALD, Enum.Material.WoodPlanks, 0, true)
	makePart(m, "TopMejaMarmerBank", Vector3.new(6.0, 0.24, 2.5), deskCf * CFrame.new(0, 3.22, 0), Color3.fromRGB(246, 242, 232), Enum.Material.Marble, 0, true)
	-- Tabletop Money Counter & Brass Teller Plaque
	makeDeco(m, "MesinHitungUang", Vector3.new(1.1, 0.78, 0.95), deskCf * CFrame.new(1.7, 3.72, 0.1), Color3.fromRGB(224, 226, 230), Enum.Material.Metal, 0)
	local plaque = makeDeco(m, "PlakatKasBank", Vector3.new(3.6, 0.95, 0.14), deskCf * CFrame.new(-0.6, 3.82, -0.95), COL_EMERALD, Enum.Material.SmoothPlastic, 0)
	addSign(plaque, Enum.NormalId.Front, "LOKET TUKAR BANK", "PECAHAN LENGKAP & RESMI", COL_EMERALD, Color3.fromRGB(255, 250, 224), COL_GOLD, COL_GOLD)
	-- 2 Brass Queue Stanchions framing the exchange spot
	for sIdx, sx in ipairs({ 49.6, 56.8 }) do
		makeCyl(m, "TiangAntreBank_" .. sIdx, 0.12, 3.0, CFrame.new(sx, 2.15, 75.2), COL_GOLD, Enum.Material.Metal, false)
		makeCyl(m, "AlasAntreBank_" .. sIdx, 0.45, 0.16, CFrame.new(sx, 0.73, 75.2), COL_GOLD, Enum.Material.Metal, false)
	end

	local npcFloor = Vector3.new(53.4, 0.65, 79.9)
	local lookTarget = Vector3.new(52.0, 0.65, 68.0)
	makeInvisibleAnchor(m, "NPCAnchor", Vector3.new(2, 0.4, 2), CFrame.lookAt(npcFloor + Vector3.new(0, 0.2, 0), lookTarget + Vector3.new(0, 0.2, 0)))
	spawnR15Npc(m, "Attendant_BankLokal", "karyawan_qris", npcFloor, lookTarget, {
		skin = Color3.fromRGB(232, 190, 158),
		shirt = Color3.fromRGB(24, 118, 76),
		pants = Color3.fromRGB(36, 42, 48),
		prop = "lanyard",
		propColor = COL_GOLD,
		nameplateTitle = "Mas Bima",
		nameplateRole = "Teller Bank • Tukar Uang Resmi",
		nameplateAccent = COL_GOLD,
	})
	-- PromptPart sits RIGHT at (+52, 2.85, +76) matching contract!
	attachExchangePrompt(m, Vector3.new(52.0, 2.85, 76.0), "Bank Kampung Harapan (Resmi)", "pos_bank_lokal")
	m.Parent = exchangeRoot
end

task.wait()

-- =========================================================================
-- PART 2: 6 DISTINCT R15 STORY QUEST GIVER NPCs (Workspace.Map.QuestNPCs)
-- =========================================================================
local QUEST_SPECS = {
	{
		id = "quest_bu_tini",
		displayName = "Bu Tini",
		roleTitle = "Pemilik Warung Kopi • Quest",
		template = "warga_warung",
		floorPos = Vector3.new(52.0, 0.28, 19.2),
		lookAt = Vector3.new(38.0, 0.28, 28.0),
		skin = Color3.fromRGB(228, 182, 146),
		shirt = Color3.fromRGB(248, 206, 168),
		pants = Color3.fromRGB(88, 62, 48),
		prop = "apron",
		propColor = Color3.fromRGB(32, 148, 102),
		accent = Color3.fromRGB(246, 188, 62),
	},
	{
		id = "quest_mbak_rani",
		displayName = "Mbak Rani",
		roleTitle = "Staf Bank Kampung • Quest",
		template = "ibu_token",
		floorPos = Vector3.new(46.2, 0.65, 75.8),
		lookAt = Vector3.new(47.5, 0.65, 64.0),
		skin = Color3.fromRGB(240, 202, 172),
		shirt = Color3.fromRGB(186, 238, 214),
		hat = Color3.fromRGB(22, 128, 86),
		prop = "lanyard",
		propColor = COL_GOLD,
		accent = Color3.fromRGB(48, 202, 134),
	},
	{
		id = "quest_pak_rt",
		displayName = "Pak RT",
		roleTitle = "Pengurus Balai Desa RW 02 • Quest",
		template = "warga_ronda",
		floorPos = Vector3.new(-215.5, 0.32, -194.0),
		lookAt = Vector3.new(-196.0, 0.32, -194.0),
		skin = Color3.fromRGB(214, 164, 124),
		shirt = Color3.fromRGB(196, 136, 74),
		pants = Color3.fromRGB(46, 48, 54),
		hat = Color3.fromRGB(30, 32, 36),
		prop = "clipboard",
		accent = Color3.fromRGB(238, 162, 54),
	},
	{
		id = "quest_pak_guru",
		displayName = "Pak Guru",
		roleTitle = "Guru SD Negeri 01 • Quest",
		template = "karyawan_qris",
		floorPos = Vector3.new(-216.0, 0.32, -96.0),
		lookAt = Vector3.new(-196.0, 0.32, -96.0),
		skin = Color3.fromRGB(228, 184, 148),
		shirt = Color3.fromRGB(216, 198, 152),
		pants = Color3.fromRGB(122, 108, 78),
		prop = "book",
		accent = Color3.fromRGB(72, 168, 232),
	},
	{
		id = "quest_ustadz_hasyim",
		displayName = "Ustadz Hasyim",
		roleTitle = "Pengurus Musholla Al-Ikhlas • Quest",
		template = "bapak_tagihan",
		floorPos = Vector3.new(-216.5, 0.32, 194.0),
		lookAt = Vector3.new(-196.0, 0.32, 194.0),
		skin = Color3.fromRGB(226, 182, 146),
		shirt = Color3.fromRGB(248, 250, 246),
		pants = Color3.fromRGB(44, 72, 62),
		prop = "peci_white",
		accent = Color3.fromRGB(76, 198, 132),
	},
	{
		id = "quest_pak_darto",
		displayName = "Pak Darto",
		roleTitle = "Pemancing Dermaga Sungai • Quest",
		template = "warga_ronda",
		floorPos = Vector3.new(240.0, 0.85, 12.2),
		lookAt = Vector3.new(254.0, 0.85, 12.2),
		skin = Color3.fromRGB(196, 142, 102),
		shirt = Color3.fromRGB(178, 218, 232),
		pants = Color3.fromRGB(78, 86, 72),
		hat = Color3.fromRGB(214, 178, 108),
		prop = "fishing_rod",
		accent = Color3.fromRGB(78, 188, 212),
	},
}

for _, q in ipairs(QUEST_SPECS) do
	local rig = spawnR15Npc(questRoot, q.id, q.template, q.floorPos, q.lookAt, {
		skin = q.skin,
		shirt = q.shirt,
		pants = q.pants,
		hat = q.hat,
		prop = q.prop,
		propColor = q.propColor,
		nameplateTitle = q.displayName,
		nameplateRole = q.roleTitle,
		nameplateAccent = q.accent,
	})
	rig:SetAttribute("QuestNpcId", q.id)
	rig:SetAttribute("DisplayName", q.displayName)
	rig:SetAttribute("RoleTitle", q.roleTitle)

	local pp = makeInvisibleAnchor(rig, "PromptPart", Vector3.new(2.2, 2.2, 2.2), CFrame.new(q.floorPos + Vector3.new(0, 2.9, 0)))
	local qp = Instance.new("ProximityPrompt")
	qp.Name = "QuestPrompt"
	qp.ActionText = "Ngobrol"
	qp.ObjectText = q.displayName
	qp.KeyboardKeyCode = Enum.KeyCode.E
	qp.HoldDuration = 0
	qp.ClickablePrompt = false
	qp.RequiresLineOfSight = false
	qp.MaxActivationDistance = 10
	qp.Enabled = true
	qp.Parent = pp
end

-- Final audit: 0 scripts inside ExchangePoints & QuestNPCs
local stray = 0
for _, root in ipairs({ exchangeRoot, questRoot }) do
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			stray += 1
			d:Destroy()
		end
	end
end

return string.format(
	"02_EXCHANGE_AND_QUEST_NPCS DONE: Built %d ExchangePoints (tukang_parkir, minimarket_lokal, spbu_umum, pos_bank_lokal) + %d R15 QuestNPCs (quest_bu_tini..quest_pak_darto). Created %d BaseParts, strayScripts=%d.",
	#exchangeRoot:GetChildren(),
	#questRoot:GetChildren(),
	createdParts,
	stray
)
