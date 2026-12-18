--!strict
-- tools/prepublish_audit/fix_01_p2.luau (Chunk 2/4 of fix_01_houses_and_yards.luau, stateless Edit-mode safe)
-- Stages slice [26457..52949] into ServerStorage._AuditStage_01.

local ServerStorage = game:GetService("ServerStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")

local STAGE_NAME = "_AuditStage_01"

local function getOrCreateStage(reset: boolean): ModuleScript
	local existing = ServerStorage:FindFirstChild(STAGE_NAME)
	if reset and existing then
		existing:Destroy()
		existing = nil
	end
	if existing and existing:IsA("ModuleScript") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local mod = Instance.new("ModuleScript")
	mod.Name = STAGE_NAME
	mod.Parent = ServerStorage
	return mod
end

local function writeSlice(mod: ModuleScript, offset: number, slice: string): number
	local finalLen = 0
	local ok, err = pcall(function()
		ScriptEditorService:UpdateSourceAsync(mod, function(old: string)
			if offset == 0 then
				finalLen = #slice
				return slice
			end
			assert(#old == offset, string.format("Out-of-order chunk on %s: expected offset %d, got %d", STAGE_NAME, offset, #old))
			local nextSrc = old .. slice
			finalLen = #nextSrc
			return nextSrc
		end)
	end)
	if not ok then
		local anyMod: any = mod
		local curSrc = anyMod.Source :: string
		if offset == 0 then
			anyMod.Source = slice
			finalLen = #slice
		else
			assert(#curSrc == offset, string.format("Out-of-order fallback on %s: expected %d, got %d (%s)", STAGE_NAME, offset, #curSrc, tostring(err)))
			local nextSrc = curSrc .. slice
			anyMod.Source = nextSrc
			finalLen = #nextSrc
		end
	end
	return finalLen
end

local mod = getOrCreateStage(false)
local written = writeSlice(mod, 26457, [======[
-- ARCHITECTURAL BUILDERS FOR REBUILT CS HOUSES & UPGRADED LIMASAN / BETAWI
-- (All local front faces -Z; R15 doors >= 7.1 studs; seated cleanly at minY = 0.01)
-- =========================================================================

-- Archetype A (Replaces RumahCS_Type1): Rumah Kampung Serambi Batu & Limasan Bertingkat (~30 parts)
local function buildRumahKampungSerambi(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	-- Plinth & tiled front veranda floor (footprint ~24.0 x 17.0)
	makePart(m, "FondasiBatu", Vector3.new(22.6, 0.42, 15.6), cf * CFrame.new(0, 0.21, 0.4), Color3.fromRGB(152, 148, 140), Enum.Material.Concrete, 0, true)
	makePart(m, "LantaiTeras", Vector3.new(10.8, 0.48, 4.6), cf * CFrame.new(-3.8, 0.24, -6.2), Color3.fromRGB(214, 204, 186), Enum.Material.Marble, 0, true)
	makePart(m, "UndakanTeras", Vector3.new(4.8, 0.24, 1.4), cf * CFrame.new(-3.8, 0.12, -8.8), Color3.fromRGB(176, 170, 158), Enum.Material.Concrete, 0, true)

	-- Main plastered body + emerald/sage lower wainscot band
	makePart(m, "BadanRumah", Vector3.new(21.6, 10.2, 12.6), cf * CFrame.new(0, 5.52, 1.4), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "LisDindingBawah", Vector3.new(21.85, 2.5, 12.85), cf * CFrame.new(0, 1.67, 1.4), hp.accentCol, Enum.Material.Concrete, 0, true)

	-- Iconic Indonesian front stone-pillar portico ("Serambi Depan") on front-left
	for _, px in ipairs({ -8.6, 1.0 }) do
		makePart(m, "BasisPilarTeras", Vector3.new(1.25, 2.4, 1.25), cf * CFrame.new(px, 1.68, -8.0), hp.accentCol, Enum.Material.Brick, 0, true)
		makePart(m, "PilarSerambi", Vector3.new(0.85, 6.6, 0.85), cf * CFrame.new(px, 6.18, -8.0), Color3.fromRGB(238, 236, 228), Enum.Material.Concrete, 0, true)
	end
	makePart(m, "PagarSerambiKiri", Vector3.new(0.32, 2.1, 3.2), cf * CFrame.new(-8.6, 1.53, -6.2), hp.accentCol, Enum.Material.Concrete, 0, true)
	makePart(m, "KanopiSerambi", Vector3.new(11.6, 0.42, 4.8), cf * CFrame.new(-3.8, 9.55, -6.6) * CFrame.Angles(math.rad(-7), 0, 0), hp.roofCol, Enum.Material.Slate, 0, true)
	makeDeco(m, "LisplangSerambi", Vector3.new(11.8, 0.48, 0.22), cf * CFrame.new(-3.8, 9.25, -8.95), Color3.fromRGB(246, 240, 222), Enum.Material.Wood, 0)

	-- R15 Front Door (3.4 x 7.15 studs >= 6.8!) + house number + warm porch lamp
	addR15FrontDoor(m, "PintuUtama", cf * CFrame.new(-3.8, 4.06, -4.92), 3.4, 7.15, hp.woodCol, Color3.fromRGB(88, 54, 30))
	addHouseNumberPlaque(m, cf * CFrame.new(-0.8, 6.2, -5.02), hp.houseNo, hp.accentCol, Color3.fromRGB(255, 248, 224))
	addPorchWallLantern(m, cf * CFrame.new(-6.4, 7.4, -4.96), true)

	-- Windows on Front, Left, Right, and Rear so NO camera angle ever sees a blank cube!
	addFramedWindow(m, "DepanKanan", cf * CFrame.new(5.4, 5.35, -4.92), 4.6, 3.8, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-10.82, 5.35, 1.4) * CFrame.Angles(0, math.rad(90), 0), 4.2, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKanan", cf * CFrame.new(10.82, 5.35, 1.4) * CFrame.Angles(0, math.rad(-90), 0), 4.2, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "Belakang", cf * CFrame.new(2.5, 5.35, 7.72) * CFrame.Angles(0, math.rad(180), 0), 4.2, 3.6, hp.woodCol, GLASS_WARM)

	-- Stepped 3-tier terracotta Limasan roof + carved cream fascia trim
	makePart(m, "AtapLimasanBawah", Vector3.new(24.2, 0.85, 16.2), cf * CFrame.new(0, 10.95, 1.2), hp.roofCol, Enum.Material.Slate, 0, true)
	makeDeco(m, "LisplangAtapUtama", Vector3.new(24.4, 0.36, 16.4), cf * CFrame.new(0, 10.55, 1.2), Color3.fromRGB(246, 240, 222), Enum.Material.Wood, 0)
	makePart(m, "AtapLimasanTengah", Vector3.new(18.6, 1.95, 11.4), cf * CFrame.new(0, 12.25, 1.3), hp.roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapLimasanPuncak", Vector3.new(11.8, 1.65, 6.8), cf * CFrame.new(0, 13.90, 1.4), ROOF_SIENNA, Enum.Material.Slate, 0, true)

	-- Cozy teak bench on veranda
	makePart(m, "BangkuSerambi", Vector3.new(3.4, 1.25, 1.35), cf * CFrame.new(-6.6, 1.10, -6.2), hp.woodCol, Enum.Material.WoodPlanks, 0, true)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- Archetype B (Replaces RumahCS_Type2): Rumah Pelana Kampung Tropis + Beranda Kayu & Pitched Gable Wedges (~32 parts)
local function buildRumahPelanaKampung(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	-- Base foundation & full-width front timber veranda deck (footprint ~24.0 x 18.0)
	makePart(m, "FondasiRumah", Vector3.new(22.8, 0.44, 16.8), cf * CFrame.new(0, 0.22, 0.4), Color3.fromRGB(164, 154, 140), Enum.Material.Concrete, 0, true)
	makePart(m, "LantaiBeranda", Vector3.new(21.6, 0.50, 4.4), cf * CFrame.new(0, 0.25, -6.0), Color3.fromRGB(198, 182, 158), Enum.Material.Concrete, 0, true)

	-- Main house walls + brick lower dado
	makePart(m, "DindingUtama", Vector3.new(21.6, 10.0, 12.4), cf * CFrame.new(0, 5.44, 2.2), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "LisBataBawah", Vector3.new(21.85, 2.5, 12.65), cf * CFrame.new(0, 1.69, 2.2), Color3.fromRGB(174, 96, 66), Enum.Material.Brick, 0, true)

	-- Pitched Gable Roof ("Atap Pelana") using two true opposing WedgeParts + gable wall triangle + ridge cap!
	makePart(m, "PlafonAtap", Vector3.new(24.0, 0.45, 15.6), cf * CFrame.new(0, 10.65, 2.0), hp.woodCol, Enum.Material.Wood, 0, true)
	makeWedge(
		m,
		"AtapPelanaDepan",
		Vector3.new(24.0, 4.4, 8.2),
		cf * CFrame.new(0, 13.05, -2.0) * CFrame.Angles(0, 0, 0),
		hp.roofCol,
		Enum.Material.Slate,
		true
	)
	makeWedge(
		m,
		"AtapPelanaBelakang",
		Vector3.new(24.0, 4.4, 8.2),
		cf * CFrame.new(0, 13.05, 6.2) * CFrame.Angles(0, math.rad(180), 0),
		hp.roofCol,
		Enum.Material.Slate,
		true
	)
	makeDeco(m, "NokGentengAtas", Vector3.new(24.3, 0.55, 0.75), cf * CFrame.new(0, 15.30, 2.1), ROOF_SIENNA, Enum.Material.Slate, 0)

	-- Shaded front veranda awning (high R15 clearance: Y = 9.15!) + 4 warm teak veranda posts & balustrade
	makePart(
		m,
		"KanopiBeranda",
		Vector3.new(22.4, 0.36, 4.9),
		cf * CFrame.new(0, 9.25, -6.1) * CFrame.Angles(math.rad(-9), 0, 0),
		hp.accentCol,
		Enum.Material.Metal,
		0,
		true
	)
	for _, px in ipairs({ -9.8, -3.4, 3.4, 9.8 }) do
		makePart(m, "TiangBeranda", Vector3.new(0.56, 8.6, 0.56), cf * CFrame.new(px, 4.75, -7.9), hp.woodCol, Enum.Material.Wood, 0, true)
	end
	makePart(m, "PagarBerandaL", Vector3.new(5.8, 1.95, 0.28), cf * CFrame.new(-6.6, 1.48, -7.9), hp.woodCol, Enum.Material.WoodPlanks, 0, true)
	makePart(m, "PagarBerandaR", Vector3.new(5.8, 1.95, 0.28), cf * CFrame.new(6.6, 1.48, -7.9), hp.woodCol, Enum.Material.WoodPlanks, 0, true)

	-- Center R15 Front Door (3.5 x 7.15 studs >= 6.8!) + 2 front windows + side/rear windows
	addR15FrontDoor(m, "PintuUtama", cf * CFrame.new(0, 4.08, -4.02), 3.5, 7.15, hp.woodCol, Color3.fromRGB(86, 52, 28))
	addHouseNumberPlaque(m, cf * CFrame.new(2.9, 6.25, -4.12), hp.houseNo, hp.accentCol, Color3.fromRGB(255, 250, 228))
	addPorchWallLantern(m, cf * CFrame.new(-2.8, 7.45, -4.08), true)

	addFramedWindow(m, "DepanKiri", cf * CFrame.new(-6.5, 5.35, -4.02), 3.8, 3.7, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "DepanKanan", cf * CFrame.new(6.5, 5.35, -4.02), 3.8, 3.7, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-10.82, 5.35, 2.2) * CFrame.Angles(0, math.rad(90), 0), 4.0, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKanan", cf * CFrame.new(10.82, 5.35, 2.2) * CFrame.Angles(0, math.rad(-90), 0), 4.0, 3.6, hp.woodCol, GLASS_WARM)

	-- Potted tropical plant & woven mat bench on veranda
	makePart(m, "BangkuKayuTeras", Vector3.new(3.8, 1.25, 1.35), cf * CFrame.new(6.4, 1.12, -5.8), hp.woodCol, Enum.Material.WoodPlanks, 0, true)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- Archetype C (Replaces RumahCS_Type3): Rumah Perumahan Kampung Kuning-Krem Teras Taman (~30 parts)
local function buildRumahPerumahanKuning(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	-- Base foundation + L-shaped sunny terrace & built-in flower planter box (footprint ~24.6 x 17.6)
	makePart(m, "FondasiPerumahan", Vector3.new(23.6, 0.44, 16.4), cf * CFrame.new(0, 0.22, 0.5), Color3.fromRGB(168, 160, 146), Enum.Material.Concrete, 0, true)
	makePart(m, "TerasKeramik", Vector3.new(12.4, 0.52, 4.4), cf * CFrame.new(3.6, 0.26, -5.8), Color3.fromRGB(232, 224, 206), Enum.Material.Marble, 0, true)

	-- Sunny cream-yellow main body + recessed right veranda + warm terracotta/red accent pillar & trim
	makePart(m, "BadanRumahUtama", Vector3.new(10.6, 10.4, 14.2), cf * CFrame.new(-6.0, 5.64, -0.4), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "BadanRumahSayap", Vector3.new(12.2, 10.2, 11.4), cf * CFrame.new(5.2, 5.54, 1.2), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "LisBawahBata", Vector3.new(10.85, 2.4, 14.45), cf * CFrame.new(-6.0, 1.64, -0.4), Color3.fromRGB(178, 92, 62), Enum.Material.Brick, 0, true)
	makePart(m, "LisBawahSayap", Vector3.new(12.45, 2.4, 11.65), cf * CFrame.new(5.2, 1.64, 1.2), Color3.fromRGB(178, 92, 62), Enum.Material.Brick, 0, true)

	-- Signature crimson-terracotta accent column & shaded porch overhang (honoring Type3's yellow+red motif at full R15 scale!)
	makePart(m, "PilarAksenMerah", Vector3.new(1.05, 9.2, 1.05), cf * CFrame.new(10.4, 5.12, -7.4), hp.accentCol, Enum.Material.Concrete, 0, true)
	makePart(m, "PilarTengahMerah", Vector3.new(0.85, 9.2, 0.85), cf * CFrame.new(0.2, 5.12, -7.4), hp.accentCol, Enum.Material.Concrete, 0, true)
	makePart(
		m,
		"KanopiTerasDepan",
		Vector3.new(12.6, 0.40, 4.6),
		cf * CFrame.new(5.3, 9.65, -6.1) * CFrame.Angles(math.rad(-7), 0, 0),
		hp.roofCol,
		Enum.Material.Slate,
		0,
		true
	)

	-- Front garden flower box under left picture window
	makePart(m, "KotakTamanBata", Vector3.new(8.6, 1.05, 1.8), cf * CFrame.new(-6.0, 0.82, -8.3), Color3.fromRGB(178, 92, 62), Enum.Material.Brick, 0, true)
	makeDeco(m, "SemakTamanRumah", Vector3.new(7.8, 1.15, 1.3), cf * CFrame.new(-6.0, 1.62, -8.3), Color3.fromRGB(68, 152, 56), Enum.Material.Grass, 0)

	-- R15 Front Door (3.4 x 7.15 studs >= 6.8!) on the shaded terrace
	addR15FrontDoor(m, "PintuUtama", cf * CFrame.new(3.4, 4.10, -4.52), 3.4, 7.15, hp.woodCol, Color3.fromRGB(92, 56, 30))
	addHouseNumberPlaque(m, cf * CFrame.new(0.9, 6.25, -4.62), hp.houseNo, hp.accentCol, Color3.fromRGB(255, 250, 224))
	addPorchWallLantern(m, cf * CFrame.new(6.0, 7.50, -4.58), true)

	-- Picture window on projecting left gable + terrace window + side & rear windows
	addFramedWindow(m, "DepanUtama", cf * CFrame.new(-6.0, 5.50, -7.52), 5.0, 4.0, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "DepanTeras", cf * CFrame.new(8.4, 5.45, -4.52), 3.0, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-11.32, 5.45, -0.4) * CFrame.Angles(0, math.rad(90), 0), 4.2, 3.7, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKanan", cf * CFrame.new(11.32, 5.45, 1.2) * CFrame.Angles(0, math.rad(-90), 0), 4.2, 3.7, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "Belakang", cf * CFrame.new(0.0, 5.45, 6.92) * CFrame.Angles(0, math.rad(180), 0), 4.6, 3.6, hp.woodCol, GLASS_WARM)

	-- Warm terracotta cross-hipped pitched roof
	makePart(m, "AtapUtamaBawah", Vector3.new(24.6, 0.85, 16.8), cf * CFrame.new(0, 11.10, 0.4), hp.roofCol, Enum.Material.Slate, 0, true)
	makeDeco(m, "LisplangKrem", Vector3.new(24.8, 0.36, 17.0), cf * CFrame.new(0, 10.70, 0.4), Color3.fromRGB(250, 244, 224), Enum.Material.Wood, 0)
	makeWedge(m, "AtapPelanaKiri", Vector3.new(15.6, 3.6, 11.8), cf * CFrame.new(-5.8, 13.30, 0.4) * CFrame.Angles(0, math.rad(90), 0), hp.roofCol, Enum.Material.Slate, true)
	makeWedge(m, "AtapPelanaKanan", Vector3.new(15.6, 3.6, 11.8), cf * CFrame.new(5.8, 13.30, 0.4) * CFrame.Angles(0, math.rad(-90), 0), hp.roofCol, Enum.Material.Slate, true)
	makeDeco(m, "NokAtap", Vector3.new(1.1, 0.65, 15.8), cf * CFrame.new(0, 15.15, 0.4), ROOF_SIENNA, Enum.Material.Slate, 0)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- Upgraded Custom Model 1: Rumah Kayu Limasan Jawa (R15 7.15-stud double door, side windows, minY = 0.01)
local function buildRumahKayuLimasanR15(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	makePart(m, "HalamanRumah", Vector3.new(24.8, 0.36, 20.4), cf * CFrame.new(0, 0.18, 0.2), Color3.fromRGB(178, 168, 148), Enum.Material.Cobblestone, 0, true)
	makePart(m, "LantaiTeras", Vector3.new(22.0, 0.56, 16.2), cf * CFrame.new(0, 0.36, 0.8), Color3.fromRGB(204, 188, 164), Enum.Material.Concrete, 0, true)

	-- Main timber/plaster body (height 9.8 studs so 7.15-stud carved door + transom have generous headroom)
	makePart(m, "BadanRumah", Vector3.new(20.0, 9.8, 12.5), cf * CFrame.new(0, 5.54, 2.3), hp.wallCol, Enum.Material.WoodPlanks, 0, true)
	makePart(m, "LisBawah", Vector3.new(20.3, 2.6, 12.8), cf * CFrame.new(0, 1.94, 2.3), hp.accentCol, Enum.Material.Brick, 0, true)

	-- Front wooden veranda pillars (9.5 studs) & carved balustrade
	for _, px in ipairs({ -9.4, -3.2, 3.2, 9.4 }) do
		makePart(m, "TiangKayu", Vector3.new(0.58, 9.5, 0.58), cf * CFrame.new(px, 5.38, -6.2), hp.woodCol, Enum.Material.Wood, 0, true)
	end
	makePart(m, "PagarTerasL", Vector3.new(6.2, 1.95, 0.28), cf * CFrame.new(-6.3, 1.62, -6.2), hp.woodCol, Enum.Material.WoodPlanks, 0, true)
	makePart(m, "PagarTerasR", Vector3.new(6.2, 1.95, 0.28), cf * CFrame.new(6.3, 1.62, -6.2), hp.woodCol, Enum.Material.WoodPlanks, 0, true)

	-- R15 Carved Javanese Double Door (3.6 x 7.15 studs >= 6.8!) + house plaque + windows
	addR15FrontDoor(m, "PintuUtama", cf * CFrame.new(0, 4.22, -3.98), 3.6, 7.15, hp.woodCol, Color3.fromRGB(84, 50, 26))
	addHouseNumberPlaque(m, cf * CFrame.new(2.8, 6.45, -4.08), hp.houseNo, hp.woodCol, Color3.fromRGB(255, 244, 206))
	addPorchWallLantern(m, cf * CFrame.new(-2.8, 7.65, -4.05), false)

	for i, wx in ipairs({ -6.3, 6.3 }) do
		addFramedWindow(m, "Depan_" .. i, cf * CFrame.new(wx, 5.45, -3.98), 3.4, 3.6, hp.woodCol, GLASS_WARM)
	end
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-10.02, 5.45, 2.3) * CFrame.Angles(0, math.rad(90), 0), 3.8, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKanan", cf * CFrame.new(10.02, 5.45, 2.3) * CFrame.Angles(0, math.rad(-90), 0), 3.8, 3.6, hp.woodCol, GLASS_WARM)

	-- 3-tier Javanese Limasan terracotta roof
	makePart(m, "AtapLimasan1", Vector3.new(25.0, 0.9, 19.6), cf * CFrame.new(0, 10.65, 0.7), hp.roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapLimasan2", Vector3.new(19.0, 2.0, 14.0), cf * CFrame.new(0, 12.05, 1.1), hp.roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapLimasan3", Vector3.new(12.0, 1.8, 8.2), cf * CFrame.new(0, 13.85, 1.4), hp.roofCol, Enum.Material.Slate, 0, true)

	-- Front porch wooden bench & bamboo birdcage
	makePart(m, "BangkuTeras", Vector3.new(4.2, 1.3, 1.5), cf * CFrame.new(-6.2, 1.30, -4.8), hp.woodCol, Enum.Material.WoodPlanks, 0, true)
	makeCyl(m, "SangkarBurung", 0.65, 1.4, cf * CFrame.new(6.8, 7.8, -5.6), Color3.fromRGB(214, 174, 96), Enum.Material.Wood, false)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- Upgraded Custom Model 2: Rumah Betawi Modern + Carport + Orange Toren (R15 7.15-stud door, NO redundant outer fence, NO "ACOutdoor" door-name collision!)
local function buildRumahBetawiModernR15(parent: Instance, hp: HousePlan): Model
	local m = Instance.new("Model")
	m.Name = hp.name
	local yaw = frontDirToMinusZYaw(hp.frontDir)
	local cf = CFrame.new(hp.cx, TARGET_HOUSE_MIN_Y, hp.cz) * CFrame.Angles(0, math.rad(yaw), 0)

	-- Compact paved pad (24.6 x 19.6 -> zero conflict with PolishingGangWarga yard fence!)
	makePart(m, "Pelataran", Vector3.new(24.6, 0.38, 19.6), cf * CFrame.new(0, 0.19, 0.0), Color3.fromRGB(186, 178, 162), Enum.Material.Concrete, 0, true)
	makePart(m, "LantaiTerasDepan", Vector3.new(13.6, 0.52, 3.8), cf * CFrame.new(-4.4, 0.26, -5.6), Color3.fromRGB(218, 210, 194), Enum.Material.Marble, 0, true)

	-- Main plastered body + vivid Betawi accent band
	makePart(m, "BadanUtama", Vector3.new(21.6, 10.6, 13.6), cf * CFrame.new(-1.0, 5.68, 2.2), hp.wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "LisAksen", Vector3.new(21.85, 2.6, 13.85), cf * CFrame.new(-1.0, 1.68, 2.2), hp.accentCol, Enum.Material.Concrete, 0, true)

	-- R15 Front Door (3.4 x 7.15 studs >= 6.8!) + house number + front, side & rear windows!
	addR15FrontDoor(m, "PintuRumah", cf * CFrame.new(-4.4, 4.10, -4.62), 3.4, 7.15, hp.woodCol, Color3.fromRGB(86, 52, 28))
	addHouseNumberPlaque(m, cf * CFrame.new(-1.6, 6.30, -4.72), hp.houseNo, hp.accentCol, Color3.fromRGB(255, 250, 226))
	addPorchWallLantern(m, cf * CFrame.new(-7.0, 7.50, -4.68), false)

	addFramedWindow(m, "DepanKanan", cf * CFrame.new(2.4, 5.45, -4.62), 4.2, 3.8, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "DepanKiri", cf * CFrame.new(-9.0, 5.45, -4.62), 2.8, 3.8, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "SampingKiri", cf * CFrame.new(-11.82, 5.45, 2.2) * CFrame.Angles(0, math.rad(90), 0), 4.0, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "Belakang1", cf * CFrame.new(-5.6, 5.55, 9.02) * CFrame.Angles(0, math.rad(180), 0), 3.8, 3.6, hp.woodCol, GLASS_WARM)
	addFramedWindow(m, "Belakang2", cf * CFrame.new(2.2, 5.55, 9.02) * CFrame.Angles(0, math.rad(180), 0), 3.8, 3.6, hp.woodCol, GLASS_WARM)

	-- Betawi porch eave + Carport Canopy on front-right (high R15 clearance: Y = 8.95)
	makePart(
		m,
		"KanopiTerasBetawi",
		Vector3.new(13.2, 0.34, 3.8),
		cf * CFrame.new(-4.8, 9.35, -6.1) * CFrame.Angles(math.rad(-7), 0, 0),
		hp.roofCol,
		Enum.Material.Slate,
		0,
		true
	)
	makeDeco(m, "LisplangGigiBalang", Vector3.new(13.4, 0.46, 0.18), cf * CFrame.new(-4.8, 9.02, -7.95), hp.accentCol, Enum.Material.Wood, 0)
	makePart(
		m,
		"AtapCarport",
		Vector3.new(10.8, 0.35, 8.2),
		cf * CFrame.new(6.4, 8.95, -5.4) * CFrame.Angles(math.rad(-7), 0, 0),
		hp.accentCol,
		Enum.Material.Metal,
		0,
		true
	)
	makePart(m, "TiangCarport1", Vector3.new(0.45, 8.4, 0.45), cf * CFrame.new(11.4, 4.45, -9.1), Color3.fromRGB(54, 58, 64), Enum.Material.Metal, 0, true)
	makePart(m, "TiangCarport2", Vector3.new(0.45, 8.4, 0.45), cf * CFrame.new(1.5, 4.45, -9.1), Color3.fromRGB(54, 58, 64), Enum.Material.Metal, 0, true)

	-- Stepped pitched roof
	makePart(m, "AtapUtama1", Vector3.new(24.4, 1.0, 16.4), cf * CFrame.new(-1.0, 11.45, 2.2), hp.roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapUtama2", Vector3.new(17.6, 2.3, 11.0), cf * CFrame.new(-1.0, 13.05, 2.2), hp.roofCol, Enum.Material.Slate, 0, true)

	-- Iconic Indonesian Orange Toren Air on rear concrete tower
	makePart(m, "MenaraToren", Vector3.new(3.2, 11.8, 3.2), cf * CFrame.new(10.2, 6.15, 7.2), Color3.fromRGB(218, 212, 198), Enum.Material.Concrete, 0, true)
	makeCyl(m, "TorenAirOranye", 1.55, 3.6, cf * CFrame.new(10.2, 13.85, 7.2), Color3.fromRGB(234, 118, 32), Enum.Material.SmoothPlastic, true)

	-- AC Split Outdoor unit (named UnitAC_Luar so substring "door" never triggers door telemetry!)
	makeDeco(m, "UnitAC_Luar", Vector3.new(2.2, 1.55, 0.85), cf * CFrame.new(-8.8, 8.45, -4.95), Color3.fromRGB(238, 240, 242), Enum.Material.Metal, 0)

	m.Parent = parent
	seatModelAtTargetXZAndMinY(m, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
	return m
end

-- =========================================================================
-- IN-PLACE IDEMPOTENT R15 UPGRADER FOR RumahTingkat_* & Kontrakan3Pintu_*
-- =========================================================================
local function stretchPartTopUpward(part: BasePart, targetMinHeight: number, targetMinWidth: number?)
	local bMin, bMax = partWorldBounds(part)
	local curH = bMax.Y - bMin.Y
	-- Identify which local axis corresponds to world +Y (almost always local Y on upright doors)
	local cf = part.CFrame
	local uY = math.abs(cf.UpVector.Y)
	if uY > 0.92 then
		local newSizeX = part.Size.X
		local newSizeY = part.Size.Y
		local newSizeZ = part.Size.Z
		local deltaY = 0
		if curH < targetMinHeight then
			deltaY = (targetMinHeight - curH) * 0.5
			newSizeY = targetMinHeight
		end
		if targetMinWidth then
			if newSizeX >= newSizeZ and newSizeX < targetMinWidth then
				newSizeX = targetMinWidth
			elseif newSizeZ > newSizeX and newSizeZ < targetMinWidth then
				newSizeZ = targetMinWidth
			end
		end
		if deltaY > 0.001 or newSizeX ~= part.Size.X or newSizeZ ~= part.Size.Z then
			part.Size = Vector3.new(newSizeX, newSizeY, newSizeZ)
			part.CFrame = cf + Vector3.new(0, deltaY, 0)
		end
	end
end

local function detectActualFrontUnitXZ(model: Model): Vector3
	local bMin, bMax = computeVisibleWorldAABB(model)
	local centerXZ = Vector3.new((bMin.X + bMax.X) * 0.5, 0, (bMin.Z + bMax.Z) * 0.5)
	local doorSum = Vector3.zero
	local doorCnt = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local nl = string.lower(d.Name)
			if nl == "daunpintujati" or nl == "pintuunit_2" or nl == "pintuunit_1" or nl == "pintubalkon" or string.find(nl, "pintu") then
				doorSum += Vector3.new(d.Position.X, 0, d.Position.Z) - centerXZ
				doorCnt += 1
			end
		end
	end
	if doorCnt > 0 and doorSum.Magnitude > 0.25 then
		local ax = math.abs(doorSum.X)
		local az = math.abs(doorSum.Z)
		if ax > az then
			return Vector3.new(if doorSum.X >= 0 then 1 else -1, 0, 0)
		else
			return Vector3.new(0, 0, if doorSum.Z >= 0 then 1 else -1)
		end
	end
	local lk = model:GetPivot().LookVector
	return Vector3.new(lk.X, 0, lk.Z).Unit
end

local function orientAndUpgradeExistingHouse(model: Model, hp: HousePlan)
	sanitizeModel(model)

	-- 1) Upgrade all door & door-frame heights to R15 >= 6.95..7.45 studs
	local doorTopTarget = 0
	local doorParts: { BasePart } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local nl = string.lower(d.Name)
			if nl == "kusenpintu" then
				stretchPartTopUpward(d, 7.45, 3.85)
			elseif nl == "daunpintujati" then
				stretchPartTopUpward(d, 7.05, 3.10)
				table.insert(doorParts, d)
			elseif nl == "pintubalkon" then
				stretchPartTopUpward(d, 6.95, 3.25)
			elseif string.sub(nl, 1, 10) == "pintuunit_" then
				stretchPartTopUpward(d, 7.05, 3.00)
				table.insert(doorParts, d)
			elseif string.find(nl, "pintu") or string.find(nl, "door") then
				stretchPartTopUpward(d, 7.00, nil)
			end
		end
	end

	-- Also grow any adjacent non-"pintu" door-frame trim or nudge low porch canopy on Kontrakan3Pintu so nothing clips 7.05-stud doors
	for _, dp in ipairs(doorParts) do
		local dpMin, dpMax = partWorldBounds(dp)
		if dpMax.Y > doorTopTarget then
			doorTopTarget = dpMax.Y
		end
		for _, other in ipairs(model:GetDescendants()) do
			if other:IsA("BasePart") and other ~= dp then
				local nl = string.lower(other.Name)
				if string.find(nl, "kusen") or string.find(nl, "bingkai") then
					local oMin, oMax = partWorldBounds(other)
					local overlapXZ = (oMin.X <= dpMax.X + 0.6 and oMax.X >= dpMin.X - 0.6 and oMin.Z <= dpMax.Z + 0.6 and oMax.Z >= dpMin.Z - 0.6)
					if overlapXZ and math.abs(oMin.Y - dpMin.Y) < 0.8 and oMax.Y < dpMax.Y + 0.22 then
						stretchPartTopUpward(other, (dpMax.Y - oMin.Y) + 0.26, nil)
					end
				end
			end
		end
	end
	if hp.kind == "Kontrakan" and doorTopTarget > 0 then
		for _, other in ipairs(model:GetDescendants()) do
			if other:IsA("BasePart") then
				local nl = string.lower(other.Name)
				if (string.find(nl, "kanopi") or string.find(nl, "teras")) and other.Position.Y > 6.5 then
					local oMin, _ = partWorldBounds(other)
					if oMin.Y > 6.2 and oMin.Y < doorTopTarget + 0.25 then
						other.CFrame = other.CFrame + Vector3.new(0, (doorTopTarget + 0.35) - oMin.Y, 0)
					end
				end
			end
		end
	end

	-- 2) Rotate around visible center if actual front door vector != target street frontDir
	local actualFront = detectActualFrontUnitXZ(model)
	local targetFront = dirToUnitVec(hp.frontDir)
	local dot = math.clamp(actualFront:Dot(targetFront), -1, 1)
	local crossY = actualFront.X * targetFront.Z - actualFront.Z * targetFront.X
	-- Note: in Roblox Y-up right-handed coords, rotating (x,0,z) by +theta around +Y yields (x cos + z sin, 0, -x sin + z cos)
	-- so sin(theta) = actual.Z * target.X - actual.X * target.Z = -crossY
	local deltaAng = math.atan2(-crossY, dot)
	if math.abs(deltaAng) > 0.02 then
		local bMin, bMax = computeVisibleWorldAABB(model)
		local center = (bMin + bMax) * 0.5
		local rotPivot = CFrame.new(center) * CFrame.Angles(0, deltaAng, 0) * CFrame.new(-center)
		model:PivotTo(rotPivot * model:GetPivot())
	end

	-- 3) Seat cleanly at (hp.cx, TARGET_HOUSE_MIN_Y = 0.01, hp.cz)
	seatModelAtTargetXZAndMinY(model, hp.cx, hp.cz, TARGET_HOUSE_MIN_Y)
end

-- =========================================================================
-- EXECUTE PHASE 1: REPAIR / REBUILD ALL 42 HOUSES IN RumahWarga
-- =========================================================================
local rebuiltCSCount, rebuiltCustomCount, upgradedInPlaceCount = 0, 0, 0

for idx, hp in ipairs(HOUSE_PLANS) do
	local existing = rumahFolder:FindFirstChild(hp.name)
	if hp.kind == "CS_Type1" then
		if existing then existing:Destroy() end
		buildRumahKampungSerambi(rumahFolder, hp)
		rebuiltCSCount += 1
	elseif hp.kind == "CS_Type2" then
		if existing then existing:Destroy() end
		buildRumahPelanaKampung(rumahFolder, hp)
		rebuiltCSCount += 1
	elseif hp.kind == "CS_Type3" then
		if existing then existing:Destroy() end
		buildRumahPerumahanKuning(rumahFolder, hp)
		rebuiltCSCount += 1
	elseif hp.kind == "Limasan" then
		if existing then existing:Destroy() end
		buildRumahKayuLimasanR15(rumahFolder, hp)
		rebuiltCustomCount += 1
	elseif hp.kind == "Betawi" then
		if existing then existing:Destroy() end
		buildRumahBetawiModernR15(rumahFolder, hp)
		rebuiltCustomCount += 1
	else
		if existing and existing:IsA("Model") then
			orientAndUpgradeExistingHouse(existing, hp)
			upgradedInPlaceCount += 1
		end
	end
	if idx % 10 == 0 then
]======])
return string.format("FIX_01_P2_STAGED: %d/99452 bytes -> run fix_01_p3.luau next", written)
