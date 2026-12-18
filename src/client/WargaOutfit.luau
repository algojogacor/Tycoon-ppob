--!strict
-- Busana, warna kulit Indonesia, ekspresi wajah modular R15, dan kostum easter egg
-- pelanggan spesial (murni kosmetik sisi klien, 0 fisika server, aman untuk rig pool).

local Wardrobe = {}
local hex = Color3.fromHex
local rgb = Color3.fromRGB
local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad

export type DressOptions = {
	seed: number?,
	archetypeId: string?,
	specialId: string?,
	faceOnly: boolean?,
}

-- 8 warna kulit Indonesia yang hangat & beragam (kuning langsat s/d sawo matang/timur).
local SKIN_TONES: { Color3 } = {
	hex("F2C8A4"), -- 1: Kuning langsat cerah
	hex("E9B892"), -- 2: Kuning langsat hangat
	hex("DFAA81"), -- 3: Krem tropis
	hex("D3996E"), -- 4: Sawo matang muda
	hex("C5885D"), -- 5: Sawo matang klasik
	hex("B4774E"), -- 6: Sawo matang hangat
	hex("9F6641"), -- 7: Cokelat manis
	hex("8B5636"), -- 8: Cokelat tua timur
}

local HAIR_COLORS: { Color3 } = {
	rgb(26, 24, 24), -- Hitam alami
	rgb(44, 32, 24), -- Hitam kecokelatan
	rgb(68, 46, 32), -- Cokelat tua hangat
	rgb(54, 42, 36), -- Arang cokelat
}
local ELDER_HAIR = rgb(186, 184, 178)
local EYE_DARK = rgb(26, 22, 20)
local EYE_SPARK = rgb(252, 252, 250)

-- 16 palet busana kampung hangat (baju luar, kerudung/aksen kepala, lis/saku).
local looks: { { Color3 } } = {
	{ hex("176D71"), hex("F3C368"), hex("FFE0A1") },
	{ hex("CB652D"), hex("FCE0AC"), hex("723B27") },
	{ hex("425B8A"), hex("BDDBDF"), hex("D9F2E8") },
	{ hex("82A150"), hex("64445E"), hex("F9D77B") },
	{ hex("99597C"), hex("E9B9AA"), hex("753652") },
	{ hex("208360"), hex("B9DA94"), hex("FFDF74") },
	{ hex("E6BA60"), hex("34685A"), hex("6E492D") },
	{ hex("6B5688"), hex("E4BCDF"), hex("FCE6BD") },
	{ hex("AE4936"), hex("542D3D"), hex("FFCCA4") },
	{ hex("4593AB"), hex("254C72"), hex("F8E6C5") },
	{ hex("DB8870"), hex("7C3F4F"), hex("FFE698") },
	{ hex("E9DEBD"), hex("727D38"), hex("314E3D") },
	{ hex("2F6E53"), hex("F0D399"), hex("FFD166") },
	{ hex("8E4A3B"), hex("F2D0A9"), hex("4A2C2A") },
	{ hex("3B6978"), hex("E7DFC6"), hex("F2A365") },
	{ hex("A2673B"), hex("DCE2C8"), hex("523A28") },
}

local pants: { Color3 } = {
	hex("373958"),
	hex("664737"),
	hex("344E4E"),
	hex("47334B"),
	hex("38455A"),
	hex("4F4339"),
	hex("2D3A3A"),
}

local HIJAB_PALETTE: { Color3 } = {
	hex("E8C89E"),
	hex("C66B49"),
	hex("4A7C6F"),
	hex("8F5D73"),
	hex("D4A359"),
	hex("5C768D"),
	hex("7B8F5A"),
	hex("B85D4B"),
}

local CAP_PALETTE: { Color3 } = {
	hex("2E5A44"),
	hex("3B536E"),
	hex("8C4A32"),
	hex("5C5346"),
	hex("2B3A42"),
}

local KOPIAH_PALETTE: { Color3 } = {
	hex("3B322C"),
	hex("274437"),
	hex("5A3E2B"),
	hex("4A2E35"),
}

local special: { [string]: number } = {
	Warga_13_GangMasjid_A = 7,
	Warga_14_GangMasjid_B = 1,
	quest_mbak_rani = 6,
	quest_bu_tini = 2,
	quest_pak_rt = 7,
	quest_pak_guru = 12,
	quest_ustadz_hasyim = 12,
	quest_pak_darto = 10,
	Tetangga_warga_ronda = 3,
	["Bu Ratna"] = 8,
	["Bu Wati"] = 7,
	["Bu Endang"] = 6,
	Cameo_53_BangBrandoHeadsetMerah = 13,
	Cameo_54_BangMiawHeadsetOranye = 15,
}

type FixedProfile = {
	skin: number,
	eye: number,
	brow: number,
	mouth: number,
	mustache: number, -- 0=none, 1=thin, 2=thick, 3=goatee, 4=beard
	glasses: number, -- 0=none, 1=round, 2=rect, 3=reading, 4=shades
	headwear: string?, -- "none" | "peci_black" | "peci_white" | "kopiah" | "hijab" | "cap" | "hair_short" | "hair_bun"
	elder: boolean?,
}

local FIXED_PROFILES: { [string]: FixedProfile } = {
	["Bu Sari"] = { skin = 3, eye = 1, brow = 1, mouth = 1, mustache = 0, glasses = 0, headwear = "none" },
	Tetangga_ibu_token = { skin = 3, eye = 1, brow = 1, mouth = 1, mustache = 0, glasses = 0, headwear = "none" },
	["Pak Darto"] = { skin = 6, eye = 5, brow = 3, mouth = 2, mustache = 2, glasses = 0, headwear = "peci_black" },
	Tetangga_warga_ronda = { skin = 6, eye = 5, brow = 3, mouth = 2, mustache = 2, glasses = 0, headwear = "peci_black" },
	quest_pak_darto = { skin = 6, eye = 5, brow = 3, mouth = 2, mustache = 2, glasses = 0, headwear = "peci_black" },
	quest_bu_tini = { skin = 4, eye = 2, brow = 1, mouth = 2, mustache = 0, glasses = 0, headwear = "hijab" },
	quest_mbak_rani = { skin = 2, eye = 1, brow = 5, mouth = 1, mustache = 0, glasses = 2, headwear = "hijab" },
	quest_pak_rt = { skin = 5, eye = 3, brow = 3, mouth = 1, mustache = 2, glasses = 1, headwear = "peci_black" },
	quest_pak_guru = { skin = 3, eye = 3, brow = 2, mouth = 4, mustache = 1, glasses = 3, headwear = "hair_short" },
	quest_ustadz_hasyim = { skin = 4, eye = 5, brow = 2, mouth = 1, mustache = 4, glasses = 1, headwear = "peci_white" },
	Cameo_53_BangBrandoHeadsetMerah = { skin = 2, eye = 4, brow = 4, mouth = 2, mustache = 0, glasses = 2, headwear = "none" },
	Cameo_54_BangMiawHeadsetOranye = { skin = 3, eye = 2, brow = 1, mouth = 1, mustache = 1, glasses = 0, headwear = "cap" },
}

local FEMALE_TOKENS = {
	"bu ", "mbak ", "yu ", "nenek", "mbah ", "ibu ", "hajah",
	"wulan", "tika", "dita", "mira", "fitri", "salsa", "putri", "nisa", "lia", "nadia", "rina", "kartika",
	"sari", "ratna", "wati", "endang", "tini", "rani", "rini", "ani", "euis", "lilis", "ayu", "ida",
	"yati", "mala", "dewi", "eni", "ratih", "elin", "ira", "sinta", "ningsih", "marni", "lestari", "kader",
	"darmi", "parmi", "sumi", "aminah", "ibu_token", "nenek_santai", "posyandu",
}

local KID_TOKENS = {
	"bocil", "siswa", "sd_", "dika", "rafi", "bima", "gilang", "anak",
}

local ELDER_TOKENS = {
	"nenek", "mbah", "haji", "hajah", "sesepuh", "nenek_santai", "karso",
}

local function hashString(text: string): number
	local h = 2166136261
	for i = 1, #text do
		h = bit32.bxor(h, string.byte(text, i))
		h = (h * 16777619) % 2147483647
	end
	return h
end

local function hasAnyToken(haystack: string, list: { string }): boolean
	for _, tok in ipairs(list) do
		if string.find(haystack, tok, 1, true) ~= nil then
			return true
		end
	end
	return false
end

local function makeCosmeticPart(
	parent: Instance,
	anchor: BasePart,
	name: string,
	size: Vector3,
	offsetCf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Massless = true
	p.Anchored = anchor.Anchored
	p.CFrame = anchor.CFrame * offsetCf
	local weld = Instance.new("WeldConstraint")
	weld.Name = "CosmeticWeld_" .. name
	weld.Part0 = anchor
	weld.Part1 = p
	weld.Parent = p
	p.Parent = parent
	return p
end

local function clearFolder(rig: Model, folderName: string)
	local existing = rig:FindFirstChild(folderName)
	if existing then
		existing:Destroy()
	end
end

local function resetFolder(rig: Model, folderName: string): Folder
	clearFolder(rig, folderName)
	local f = Instance.new("Folder")
	f.Name = folderName
	f.Parent = rig
	return f
end

-- Posisi permukaan depan kepala R15 mengikuti penampang elips silindris Head (-Z = depan).
local function headSurfaceCF(head: BasePart, nx: number, ny: number, extraOut: number?): CFrame
	local hx = head.Size.X * 0.5
	local hy = head.Size.Y * 0.5
	local hz = head.Size.Z * 0.5
	local clampedX = math.clamp(nx, -0.72, 0.72)
	local cosX = math.sqrt(math.max(0.12, 1 - clampedX * clampedX))
	local bevel = math.max(0, math.abs(ny) - 0.30) * 0.18
	local x = clampedX * hx
	local y = ny * hy
	local z = -(hz * cosX * (1 - bevel) + (extraOut or 0.008))
	local yaw = math.atan2(-x, -z)
	return CF(x, y, z) * ANG(0, yaw, 0)
end

local function scarfColor(handle: BasePart, color: Color3)
	local mesh = handle:FindFirstChildOfClass("SpecialMesh")
	if mesh and mesh.TextureId ~= "" then
		mesh.VertexColor = V3(color.R, color.G, color.B)
	else
		if handle:IsA("MeshPart") then
			handle.TextureContent = Content.none
		end
		handle.Color = color
	end
end

local function detectExistingHeadGear(rig: Model): (boolean, boolean, boolean)
	local hasHijab = false
	local hasHat = false
	local hasGlasses = false
	for _, child in ipairs(rig:GetChildren()) do
		if child:IsA("Accessory") then
			local low = string.lower(child.Name)
			local handle = child:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local mesh = handle:FindFirstChildOfClass("SpecialMesh")
				local tex = if handle:IsA("MeshPart")
					then handle.TextureID
					elseif mesh then mesh.TextureId
					else ""
				if tex:find("130950647096580") or handle:GetAttribute("Kerudung") or low:find("hijab") or low:find("kerudung") then
					hasHijab = true
					hasHat = true
				elseif low:find("glass") or low:find("shade") or low:find("kacamata") then
					hasGlasses = true
				else
					hasHat = true
				end
			end
		elseif child:IsA("BasePart") then
			local low = string.lower(child.Name)
			if low:find("kerudung") or low:find("hijab") then
				hasHijab = true
				hasHat = true
			elseif low:find("peci") or low:find("topi") or low:find("cap") or low:find("ikatkepala") then
				hasHat = true
			elseif low:find("kacamata") then
				hasGlasses = true
			end
		elseif child:IsA("Folder") and (child.Name == "CitizenProps" or child.Name == "SportGear") then
			for _, sub in ipairs(child:GetChildren()) do
				local low = string.lower(sub.Name)
				if low:find("caping") or low:find("headband") or low:find("headset") or low:find("peci") or low:find("topi") then
					hasHat = true
				elseif low:find("kacamata") then
					hasGlasses = true
				end
			end
		end
	end
	return hasHijab, hasHat, hasGlasses
end

local function sanitizeCameoProps(rig: Model, identity: string)
	if identity ~= "Cameo_53_BangBrandoHeadsetMerah" and identity ~= "Cameo_54_BangMiawHeadsetOranye" then
		return
	end
	local props = rig:FindFirstChild("CitizenProps")
	if not props then
		return
	end
	for _, ch in ipairs(props:GetChildren()) do
		if ch.Name == "CatEarL" or ch.Name == "CatEarR" then
			ch:Destroy()
		elseif ch:IsA("BasePart") and string.sub(ch.Name, 1, 7) == "Headset" then
			ch.Color = if identity == "Cameo_53_BangBrandoHeadsetMerah"
				then hex("1F7A5C")
				else hex("355C7D")
		end
	end
end

local function applySkinTone(rig: Model, skinColor: Color3, shortSleeves: boolean)
	for _, limbName in ipairs({ "Head", "LeftHand", "RightHand" }) do
		local limb = rig:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			limb.Color = skinColor
		end
	end
	if shortSleeves then
		for _, armName in ipairs({ "LeftLowerArm", "RightLowerArm" }) do
			local arm = rig:FindFirstChild(armName)
			if arm and arm:IsA("BasePart") then
				arm.Color = skinColor
			end
		end
	end
end

local function buildModularFace(
	rig: Model,
	head: BasePart,
	skinColor: Color3,
	hairColor: Color3,
	eyeStyle: number,
	browStyle: number,
	mouthStyle: number,
	mustacheStyle: number,
	glassesStyle: number,
	isFemale: boolean,
	isElder: boolean
)
	-- Sembunyikan decal wajah bawaan yang seragam agar fitur modular tampil bersih.
	for _, ch in ipairs(head:GetChildren()) do
		if ch:IsA("Decal") then
			ch.Transparency = 1
		end
	end

	local kit = resetFolder(rig, "WargaFaceKit")
	local sx = head.Size.X
	local sy = head.Size.Y
	local thick = 0.040
	local lipDark = skinColor:Lerp(rgb(78, 34, 30), if isFemale then 0.58 else 0.50)
	local noseShade = skinColor:Lerp(rgb(112, 68, 46), 0.24)

	-- Hidung mungil lembut di tengah wajah supaya proporsi terasa hidup.
	makeCosmeticPart(
		kit,
		head,
		"NoseBridge",
		V3(0.055 * sx, 0.085 * sy, 0.044),
		headSurfaceCF(head, 0, -0.02, 0.010),
		noseShade,
		Enum.Material.SmoothPlastic
	)

	-- 1. MATA (6 gaya)
	for _, side in ipairs({ -1, 1 }) do
		local tag = if side < 0 then "L" else "R"
		local ex = side * 0.255
		if eyeStyle == 2 then
			-- Mata sabit tersenyum ramah (^ halus)
			makeCosmeticPart(
				kit,
				head,
				"EyeArcA_" .. tag,
				V3(0.082 * sx, 0.034 * sy, thick),
				headSurfaceCF(head, ex - side * 0.032, 0.095, 0.008) * ANG(0, 0, rad(side * 18)),
				EYE_DARK
			)
			makeCosmeticPart(
				kit,
				head,
				"EyeArcB_" .. tag,
				V3(0.082 * sx, 0.034 * sy, thick),
				headSurfaceCF(head, ex + side * 0.032, 0.095, 0.008) * ANG(0, 0, rad(-side * 18)),
				EYE_DARK
			)
		elseif eyeStyle == 5 then
			-- Mata bijak tenang horizontal + kelopak lembut
			makeCosmeticPart(
				kit,
				head,
				"EyeCalm_" .. tag,
				V3(0.115 * sx, 0.068 * sy, thick),
				headSurfaceCF(head, ex, 0.088, 0.008),
				EYE_DARK
			)
			makeCosmeticPart(
				kit,
				head,
				"EyeSpark_" .. tag,
				V3(0.030 * sx, 0.028 * sy, thick + 0.006),
				headSurfaceCF(head, ex - side * 0.022, 0.104, 0.011),
				EYE_SPARK
			)
		else
			local eyeW = if eyeStyle == 4 then 0.098 * sx elseif eyeStyle == 3 then 0.092 * sx else 0.086 * sx
			local eyeH = if eyeStyle == 4 then 0.132 * sy elseif eyeStyle == 3 then 0.096 * sy else 0.116 * sy
			local tilt = if eyeStyle == 6 then rad(-side * 6) else 0
			makeCosmeticPart(
				kit,
				head,
				"Eye_" .. tag,
				V3(eyeW, eyeH, thick),
				headSurfaceCF(head, ex, 0.095, 0.008) * ANG(0, 0, tilt),
				EYE_DARK
			)
			makeCosmeticPart(
				kit,
				head,
				"EyeSpark_" .. tag,
				V3(0.030 * sx, 0.032 * sy, thick + 0.006),
				headSurfaceCF(head, ex - side * 0.018, 0.126, 0.011),
				EYE_SPARK
			)
			if eyeStyle == 3 then
				-- Kelopak atas santai
				makeCosmeticPart(
					kit,
					head,
					"Eyelid_" .. tag,
					V3(eyeW * 1.08, 0.030 * sy, thick + 0.008),
					headSurfaceCF(head, ex, 0.138, 0.011),
					noseShade
				)
			end
		end
	end

	-- 2. ALIS (6 gaya)
	for _, side in ipairs({ -1, 1 }) do
		local tag = if side < 0 then "L" else "R"
		local bx = side * 0.262
		local bw = if browStyle == 3 then 0.156 * sx elseif browStyle == 5 then 0.126 * sx else 0.140 * sx
		local bh = if browStyle == 3 then 0.046 * sy elseif browStyle == 5 then 0.024 * sy else 0.033 * sy
		local by = if browStyle == 4 then 0.258 else 0.238
		local bTilt = 0
		if browStyle == 1 then
			bTilt = rad(-side * 7) -- ramah
		elseif browStyle == 4 then
			bTilt = rad(-side * 12) -- ceria terangkat
		elseif browStyle == 6 then
			bTilt = rad(side * 8) -- fokus serius
		elseif browStyle == 5 then
			bTilt = rad(-side * 5) -- anggun tipis
		end
		makeCosmeticPart(
			kit,
			head,
			"Brow_" .. tag,
			V3(bw, bh, thick),
			headSurfaceCF(head, bx, by, 0.009) * ANG(0, 0, bTilt),
			hairColor
		)
	end

	-- Kerutan halus ramah di dahi untuk warga sesepuh
	if isElder then
		makeCosmeticPart(
			kit,
			head,
			"ElderCrease",
			V3(0.24 * sx, 0.018 * sy, 0.032),
			headSurfaceCF(head, 0, 0.325, 0.004),
			noseShade
		)
	end

	-- 3. MULUT / EKSPRESI (6 gaya)
	if mouthStyle == 1 then
		-- Senyum hangat dua segmen (◡)
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				kit,
				head,
				"Smile_" .. (if side < 0 then "L" else "R"),
				V3(0.108 * sx, 0.034 * sy, thick),
				headSurfaceCF(head, side * 0.068, -0.215, 0.008) * ANG(0, 0, rad(side * 14)),
				lipDark
			)
		end
	elseif mouthStyle == 2 then
		-- Senyum lebar ceria + aksen gigi bersih
		makeCosmeticPart(
			kit,
			head,
			"GrinBase",
			V3(0.235 * sx, 0.078 * sy, thick),
			headSurfaceCF(head, 0, -0.218, 0.008),
			lipDark
		)
		makeCosmeticPart(
			kit,
			head,
			"GrinTeeth",
			V3(0.185 * sx, 0.034 * sy, thick + 0.006),
			headSurfaceCF(head, 0, -0.198, 0.011),
			rgb(250, 248, 242)
		)
	elseif mouthStyle == 3 then
		-- Senyum miring santai (smirk ramah)
		makeCosmeticPart(
			kit,
			head,
			"SmirkMain",
			V3(0.175 * sx, 0.033 * sy, thick),
			headSurfaceCF(head, 0.018, -0.215, 0.008) * ANG(0, 0, rad(8)),
			lipDark
		)
		makeCosmeticPart(
			kit,
			head,
			"SmirkCorner",
			V3(0.055 * sx, 0.030 * sy, thick),
			headSurfaceCF(head, 0.135, -0.195, 0.008) * ANG(0, 0, rad(24)),
			lipDark
		)
	elseif mouthStyle == 4 then
		-- Tenang sopan (bibir pendek lembut, tidak kaku panjang)
		makeCosmeticPart(
			kit,
			head,
			"CalmMouth",
			V3(0.145 * sx, 0.032 * sy, thick),
			headSurfaceCF(head, 0, -0.218, 0.008),
			lipDark
		)
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				kit,
				head,
				"CalmCorner_" .. (if side < 0 then "L" else "R"),
				V3(0.045 * sx, 0.028 * sy, thick),
				headSurfaceCF(head, side * 0.092, -0.208, 0.008) * ANG(0, 0, rad(side * 12)),
				lipDark
			)
		end
	elseif mouthStyle == 5 then
		-- Sapa ramah terbuka kecil ("o" ngobrol)
		makeCosmeticPart(
			kit,
			head,
			"ChatMouth",
			V3(0.115 * sx, 0.072 * sy, thick),
			headSurfaceCF(head, 0, -0.220, 0.008),
			lipDark
		)
	else
		-- Tawa hangat ramah
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				kit,
				head,
				"Laugh_" .. (if side < 0 then "L" else "R"),
				V3(0.118 * sx, 0.038 * sy, thick),
				headSurfaceCF(head, side * 0.072, -0.212, 0.008) * ANG(0, 0, rad(side * 18)),
				lipDark
			)
		end
	end

	-- Rona pipi hangat halus pada sebagian wajah ibu/mbak/bocil ceria
	if isFemale and (mouthStyle == 1 or mouthStyle == 2) then
		local blush = skinColor:Lerp(rgb(226, 118, 108), 0.32)
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				kit,
				head,
				"Cheek_" .. (if side < 0 then "L" else "R"),
				V3(0.088 * sx, 0.042 * sy, 0.032),
				headSurfaceCF(head, side * 0.35, -0.075, 0.005),
				blush
			)
		end
	end

	-- 4. KUMIS / JANGGUT (hanya pria dewasa)
	if mustacheStyle == 1 then
		-- Kumis tipis rapi
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				kit,
				head,
				"MustacheThin_" .. (if side < 0 then "L" else "R"),
				V3(0.105 * sx, 0.028 * sy, thick + 0.006),
				headSurfaceCF(head, side * 0.072, -0.132, 0.011) * ANG(0, 0, rad(-side * 10)),
				hairColor
			)
		end
	elseif mustacheStyle == 2 then
		-- Kumis bapak tebal klasik Indonesia
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				kit,
				head,
				"MustacheThick_" .. (if side < 0 then "L" else "R"),
				V3(0.132 * sx, 0.048 * sy, thick + 0.010),
				headSurfaceCF(head, side * 0.080, -0.128, 0.013) * ANG(0, 0, rad(-side * 13)),
				hairColor
			)
		end
	elseif mustacheStyle == 3 then
		-- Kumis rapi + janggut dagu tipis (goatee)
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				kit,
				head,
				"GoateeM_" .. (if side < 0 then "L" else "R"),
				V3(0.098 * sx, 0.028 * sy, thick + 0.006),
				headSurfaceCF(head, side * 0.068, -0.132, 0.011) * ANG(0, 0, rad(-side * 9)),
				hairColor
			)
		end
		makeCosmeticPart(
			kit,
			head,
			"GoateeChin",
			V3(0.115 * sx, 0.075 * sy, thick + 0.008),
			headSurfaceCF(head, 0, -0.345, 0.011),
			hairColor
		)
	elseif mustacheStyle == 4 then
		-- Janggut teduh ustaz / sesepuh
		makeCosmeticPart(
			kit,
			head,
			"BeardChin",
			V3(0.28 * sx, 0.11 * sy, thick + 0.010),
			headSurfaceCF(head, 0, -0.355, 0.012),
			hairColor
		)
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				kit,
				head,
				"BeardSide_" .. (if side < 0 then "L" else "R"),
				V3(0.09 * sx, 0.14 * sy, thick + 0.008),
				headSurfaceCF(head, side * 0.25, -0.29, 0.010) * ANG(0, 0, rad(side * 18)),
				hairColor
			)
		end
	end

	-- 5. KACAMATA (4 gaya aktif; 0 = tanpa kacamata)
	if glassesStyle > 0 then
		local frameCol = if glassesStyle == 1
			then rgb(186, 148, 68)
			elseif glassesStyle == 3 then rgb(98, 76, 58)
			else rgb(32, 34, 40)
		local lensCol = if glassesStyle == 4 then rgb(28, 32, 38) else rgb(214, 236, 245)
		local lensTr = if glassesStyle == 4 then 0.12 else 0.62
		local gy = if glassesStyle == 3 then 0.048 else 0.095

		makeCosmeticPart(
			kit,
			head,
			"GlassesBridge",
			V3(0.11 * sx, 0.026 * sy, 0.036),
			headSurfaceCF(head, 0, gy + 0.02, 0.032),
			frameCol,
			Enum.Material.Metal
		)
		for _, side in ipairs({ -1, 1 }) do
			local tag = if side < 0 then "L" else "R"
			local gx = side * 0.255
			if glassesStyle == 1 then
				-- Bulat tipis
				makeCosmeticPart(
					kit,
					head,
					"GlassesRound_" .. tag,
					V3(0.036, 0.215 * sy, 0.215 * sx),
					headSurfaceCF(head, gx, gy, 0.030) * ANG(0, rad(90), 0),
					lensCol,
					Enum.Material.Glass,
					Enum.PartType.Cylinder,
					lensTr
				)
				makeCosmeticPart(
					kit,
					head,
					"GlassesRimTop_" .. tag,
					V3(0.195 * sx, 0.024 * sy, 0.040),
					headSurfaceCF(head, gx, gy + 0.095, 0.032),
					frameCol,
					Enum.Material.Metal
				)
			else
				-- Kotak kerja / baca / hitam
				local lh = if glassesStyle == 3 then 0.135 * sy else 0.178 * sy
				makeCosmeticPart(
					kit,
					head,
					"GlassesLens_" .. tag,
					V3(0.215 * sx, lh, 0.032),
					headSurfaceCF(head, gx, gy, 0.030),
					lensCol,
					Enum.Material.SmoothPlastic,
					nil,
					lensTr
				)
				makeCosmeticPart(
					kit,
					head,
					"GlassesTop_" .. tag,
					V3(0.230 * sx, 0.026 * sy, 0.040),
					headSurfaceCF(head, gx, gy + (lh / sy) * 0.52, 0.034),
					frameCol,
					Enum.Material.Metal
				)
			end
		end
	end
end

local function buildHeadwear(
	rig: Model,
	head: BasePart,
	torso: BasePart,
	kind: string,
	primaryColor: Color3,
	accentColor: Color3,
	hairColor: Color3
)
	clearFolder(rig, "WargaHeadwear")
	if kind == "none" or kind == "" then
		return
	end
	local hw = resetFolder(rig, "WargaHeadwear")
	local sx, sy, sz = head.Size.X, head.Size.Y, head.Size.Z

	if kind == "peci_black" or kind == "peci_white" then
		local col = if kind == "peci_white" then rgb(244, 242, 234) else rgb(26, 26, 30)
		local trim = if kind == "peci_white" then hex("D6B85A") else hex("C89D3C")
		makeCosmeticPart(
			hw,
			head,
			"PeciBody",
			V3(sx * 1.03, sy * 0.44, sz * 1.07),
			CF(0, sy * 0.43, 0.01),
			col,
			Enum.Material.Fabric
		)
		makeCosmeticPart(
			hw,
			head,
			"PeciPin",
			V3(0.14 * sx, 0.05 * sy, 0.035),
			CF(-sx * 0.24, sy * 0.38, -(sz * 0.54)),
			trim,
			Enum.Material.Metal
		)
	elseif kind == "kopiah" then
		makeCosmeticPart(
			hw,
			head,
			"KopiahCrown",
			V3(sy * 0.42, sx * 1.05, sz * 1.05),
			CF(0, sy * 0.40, 0.02) * ANG(0, 0, rad(90)),
			primaryColor,
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
		makeCosmeticPart(
			hw,
			head,
			"KopiahBand",
			V3(sy * 0.11, sx * 1.07, sz * 1.07),
			CF(0, sy * 0.25, 0.02) * ANG(0, 0, rad(90)),
			accentColor,
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
	elseif kind == "cap" or kind == "cap_back" then
		local back = kind == "cap_back"
		makeCosmeticPart(
			hw,
			head,
			"CapCrown",
			V3(sx * 1.05, sy * 0.36, sz * 1.06),
			CF(0, sy * 0.40, 0),
			primaryColor,
			Enum.Material.Fabric
		)
		makeCosmeticPart(
			hw,
			head,
			"CapVisor",
			V3(sx * 0.88, 0.09, sz * 0.48),
			CF(0, sy * 0.25, if back then (sz * 0.62) else -(sz * 0.62)) * ANG(rad(if back then -8 else 8), 0, 0),
			accentColor,
			Enum.Material.Fabric
		)
	elseif kind == "bucket_hat" then
		makeCosmeticPart(
			hw,
			head,
			"BucketBrim",
			V3(0.12, sx * 1.44, sz * 1.44),
			CF(0, sy * 0.28, 0) * ANG(0, 0, rad(90)),
			primaryColor,
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
		makeCosmeticPart(
			hw,
			head,
			"BucketCrown",
			V3(sy * 0.38, sx * 1.06, sz * 1.06),
			CF(0, sy * 0.46, 0) * ANG(0, 0, rad(90)),
			primaryColor,
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
		makeCosmeticPart(
			hw,
			head,
			"BucketRibbon",
			V3(0.11, sx * 1.09, sz * 1.09),
			CF(0, sy * 0.34, 0) * ANG(0, 0, rad(90)),
			accentColor,
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
	elseif kind == "hijab" then
		-- Ciput dalam + tudung kerudung menutup kepala, samping pipi, dan bahu dengan rapi
		makeCosmeticPart(
			hw,
			head,
			"CiputDahi",
			V3(sx * 0.96, sy * 0.20, sz * 0.98),
			CF(0, sy * 0.36, -0.03),
			accentColor,
			Enum.Material.Fabric
		)
		makeCosmeticPart(
			hw,
			head,
			"KerudungAtas",
			V3(sx * 1.12, sy * 0.46, sz * 1.14),
			CF(0, sy * 0.42, 0.05),
			primaryColor,
			Enum.Material.Fabric
		)
		makeCosmeticPart(
			hw,
			head,
			"KerudungBelakang",
			V3(sx * 1.10, sy * 0.92, sz * 0.48),
			CF(0, -sy * 0.02, sz * 0.36),
			primaryColor,
			Enum.Material.Fabric
		)
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				hw,
				head,
				"KerudungSisi_" .. (if side < 0 then "L" else "R"),
				V3(sx * 0.22, sy * 0.88, sz * 0.86),
				CF(side * sx * 0.50, -sy * 0.04, 0.06),
				primaryColor,
				Enum.Material.Fabric
			)
		end
		makeCosmeticPart(
			hw,
			torso,
			"KerudungDada",
			V3(torso.Size.X * 0.94, 0.44, torso.Size.Z + 0.10),
			CF(0, torso.Size.Y * 0.34, -0.02),
			primaryColor,
			Enum.Material.Fabric
		)
	elseif kind == "hair_short" then
		makeCosmeticPart(
			hw,
			head,
			"RambutAtas",
			V3(sx * 1.06, sy * 0.30, sz * 1.08),
			CF(0, sy * 0.45, 0.03),
			hairColor,
			Enum.Material.SmoothPlastic
		)
		makeCosmeticPart(
			hw,
			head,
			"RambutBelakang",
			V3(sx * 1.02, sy * 0.54, sz * 0.26),
			CF(0, sy * 0.14, sz * 0.44),
			hairColor,
			Enum.Material.SmoothPlastic
		)
		makeCosmeticPart(
			hw,
			head,
			"JambulSamping",
			V3(sx * 0.52, sy * 0.14, sz * 0.24),
			CF(-sx * 0.18, sy * 0.37, -(sz * 0.46)) * ANG(0, 0, rad(-8)),
			hairColor,
			Enum.Material.SmoothPlastic
		)
	elseif kind == "hair_bun" then
		makeCosmeticPart(
			hw,
			head,
			"RambutIbuAtas",
			V3(sx * 1.07, sy * 0.32, sz * 1.08),
			CF(0, sy * 0.44, 0.04),
			hairColor,
			Enum.Material.SmoothPlastic
		)
		makeCosmeticPart(
			hw,
			head,
			"RambutIbuBelakang",
			V3(sx * 1.04, sy * 0.66, sz * 0.30),
			CF(0, sy * 0.08, sz * 0.44),
			hairColor,
			Enum.Material.SmoothPlastic
		)
		makeCosmeticPart(
			hw,
			head,
			"SanggulBelakang",
			V3(sx * 0.48, sy * 0.44, sz * 0.42),
			CF(0, -sy * 0.04, sz * 0.64),
			hairColor,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
	end
end

local function applySpecialCreatorCostume(
	rig: Model,
	head: BasePart,
	torso: BasePart,
	specialId: string,
	seed: number,
	isFemale: boolean
): boolean
	clearFolder(rig, "WargaSpecialProps")
	clearFolder(rig, "WargaOutfitTrim")

	local shirt = rig:FindFirstChildOfClass("Shirt")
	if shirt then
		shirt:Destroy()
	end
	local oldPants = rig:FindFirstChildOfClass("Pants")
	if oldPants then
		oldPants:Destroy()
	end
	local body = rig:FindFirstChildOfClass("BodyColors")
	if body then
		body:Destroy()
	end
	-- Sembunyikan aksesori bawaan template bila bertabrakan dengan topi/headset kreator
	for _, ch in ipairs(rig:GetChildren()) do
		if ch:IsA("Accessory") then
			local h = ch:FindFirstChild("Handle")
			if h and h:IsA("BasePart") then
				h.Transparency = 1
			end
		end
	end

	local props = resetFolder(rig, "WargaSpecialProps")
	local skin = SKIN_TONES[1 + (seed % #SKIN_TONES)]
	local hair = HAIR_COLORS[1 + ((seed // 3) % #HAIR_COLORS)]
	local lHand = rig:FindFirstChild("LeftHand")

	local topCol = hex("208360")
	local sleeveShort = false
	local pantsCol = hex("2D3A3A")
	local shoeCol = hex("242337")

	if specialId == "kreator_kuliner" then
		-- Vlogger Kuliner Kampung: jaket hangat kuning-kunyit & merah sambal + bucket hat + action-cam tongsis mini
		topCol = hex("E89F29")
		pantsCol = hex("3B4954")
		shoeCol = hex("7A3B2E")
		sleeveShort = false
		buildModularFace(rig, head, skin, hair, 2, 4, 2, 0, 0, isFemale, false)
		buildHeadwear(rig, head, torso, if isFemale then "hijab" else "bucket_hat", hex("F4E3C1"), hex("C84630"), hair)
		makeCosmeticPart(
			props,
			torso,
			"SelempangKuliner",
			V3(0.24, torso.Size.Y * 0.96, torso.Size.Z + 0.08),
			CF(0.12, 0, 0) * ANG(0, 0, rad(26)),
			hex("5E3A24"),
			Enum.Material.Fabric
		)
		if lHand and lHand:IsA("BasePart") then
			makeCosmeticPart(
				props,
				lHand,
				"TongsisVlog",
				V3(0.09, 0.09, 0.92),
				CF(0, -0.06, -0.46) * ANG(rad(-28), 0, 0),
				rgb(44, 48, 54),
				Enum.Material.Metal
			)
			makeCosmeticPart(
				props,
				lHand,
				"KameraSakuVlog",
				V3(0.32, 0.22, 0.16),
				CF(0, 0.36, -0.84) * ANG(rad(-14), 0, 0),
				rgb(32, 36, 42),
				Enum.Material.SmoothPlastic
			)
			makeCosmeticPart(
				props,
				lHand,
				"LensaVlog",
				V3(0.08, 0.12, 0.12),
				CF(0.06, 0.36, -0.75) * ANG(0, rad(90), 0),
				hex("3EC1D3"),
				Enum.Material.Glass,
				Enum.PartType.Cylinder
			)
		end
	elseif specialId == "kreator_streamer" then
		-- Streamer Mabar Kosan: hoodie zamrud gelap aksen kuning emas + headset mic zamrud (tanpa logo/telinga kucing)
		topCol = hex("165B4C")
		pantsCol = hex("262B38")
		shoeCol = hex("E8E4D8")
		sleeveShort = false
		buildModularFace(rig, head, skin, hair, 4, 4, 2, 0, 2, isFemale, false)
		buildHeadwear(rig, head, torso, if isFemale then "hijab" else "hair_short", hex("1E6F5C"), hex("F4C95D"), hair)
		-- Headset over-ear + boom mic orisinal
		local hsCol = hex("F4C95D")
		makeCosmeticPart(
			props,
			head,
			"StreamerArch",
			V3(head.Size.X * 1.16, 0.15, 0.20),
			CF(0, head.Size.Y * 0.54, 0),
			hsCol,
			Enum.Material.SmoothPlastic
		)
		for _, side in ipairs({ -1, 1 }) do
			makeCosmeticPart(
				props,
				head,
				"StreamerCup_" .. (if side < 0 then "L" else "R"),
				V3(0.18, 0.44, 0.42),
				CF(side * head.Size.X * 0.57, 0.05, 0),
				hsCol,
				Enum.Material.SmoothPlastic
			)
		end
		makeCosmeticPart(
			props,
			head,
			"StreamerBoomMic",
			V3(0.06, 0.06, 0.46),
			CF(-head.Size.X * 0.48, -0.14, -0.26) * ANG(rad(12), rad(-22), 0),
			rgb(36, 40, 46),
			Enum.Material.Metal
		)
		makeCosmeticPart(
			props,
			torso,
			"SakuHoodie",
			V3(torso.Size.X * 0.72, 0.48, 0.06),
			CF(0, -torso.Size.Y * 0.22, -(torso.Size.Z * 0.5 + 0.03)),
			hex("F4C95D"),
			Enum.Material.Fabric
		)
	elseif specialId == "kreator_eksperimen" then
		-- Kreator Tantangan Warga: kemeja tropis koral-toska lengan pendek + topi balik + clip-on mic kerah
		topCol = hex("D95D39")
		pantsCol = hex("2F4858")
		shoeCol = hex("F2D0A9")
		sleeveShort = not isFemale
		buildModularFace(rig, head, skin, hair, 4, 1, 6, 0, 1, isFemale, false)
		buildHeadwear(rig, head, torso, if isFemale then "hijab" else "cap_back", hex("2EC4B6"), hex("FFBF69"), hair)
		makeCosmeticPart(
			props,
			torso,
			"KaosDalamKrem",
			V3(torso.Size.X * 0.42, torso.Size.Y * 0.92, 0.05),
			CF(0, -0.02, -(torso.Size.Z * 0.5 + 0.025)),
			hex("FAF3DD"),
			Enum.Material.Fabric
		)
		makeCosmeticPart(
			props,
			torso,
			"MicKerahKecil",
			V3(0.14, 0.18, 0.10),
			CF(-0.22, torso.Size.Y * 0.30, -(torso.Size.Z * 0.5 + 0.06)),
			rgb(28, 30, 36),
			Enum.Material.SmoothPlastic
		)
	elseif specialId == "kreator_gadget" then
		-- Pengulas Gawai & Tekno: polo arang rapi + lanyard ulasan tekno + gawai uji polos di tangan kiri
		topCol = hex("2B3440")
		pantsCol = hex("4A5568")
		shoeCol = hex("1F242D")
		sleeveShort = not isFemale
		buildModularFace(rig, head, skin, hair, 3, 2, 3, if isFemale then 0 else 1, 2, isFemale, false)
		buildHeadwear(rig, head, torso, if isFemale then "hijab" else "hair_short", hex("4A6FA5"), hex("E2E8F0"), hair)
		makeCosmeticPart(
			props,
			torso,
			"KartuPersTekno",
			V3(0.34, 0.46, 0.06),
			CF(0.24, 0.06, -(torso.Size.Z * 0.5 + 0.04)),
			hex("38B2AC"),
			Enum.Material.SmoothPlastic
		)
		if lHand and lHand:IsA("BasePart") then
			makeCosmeticPart(
				props,
				lHand,
				"GawaiUjiPolos",
				V3(0.08, 0.34, 0.64),
				CF(0, -0.10, -0.26) * ANG(rad(-20), 0, rad(12)),
				hex("63B3ED"),
				Enum.Material.Metal
			)
		end
	else
		return false
	end

	for _, child in ipairs(rig:GetChildren()) do
		if not child:IsA("BasePart") then
			continue
		end
		if child.Name:match("Torso$") or child.Name:match("UpperArm$") then
			child.Color = topCol
		elseif child.Name:match("LowerArm$") then
			child.Color = if sleeveShort then skin else topCol
		elseif child.Name:match("Leg$") then
			child.Color = pantsCol
		elseif child.Name:match("Foot$") then
			child.Color = shoeCol
		end
	end
	applySkinTone(rig, skin, sleeveShort)
	return true
end

function Wardrobe.dress(rig: Model, identity: string, opts: DressOptions?)
	local torso = rig:FindFirstChild("UpperTorso")
	local head = rig:FindFirstChild("Head")
	if not (torso and torso:IsA("BasePart") and head and head:IsA("BasePart")) then
		return
	end
	if rig:GetAttribute("Undangan") then
		return
	end

	-- Pulihkan transparansi aksesori bila rig berasal dari pool yang sebelumnya dipakai easter egg
	for _, ch in ipairs(rig:GetChildren()) do
		if ch:IsA("Accessory") then
			local h = ch:FindFirstChild("Handle")
			if h and h:IsA("BasePart") and h.Transparency >= 0.99 then
				h.Transparency = 0
			end
		end
	end
	clearFolder(rig, "WargaSpecialProps")
	sanitizeCameoProps(rig, identity)

	local archId = if opts and typeof(opts.archetypeId) == "string" then opts.archetypeId else ""
	local specialId = if opts and typeof(opts.specialId) == "string" and opts.specialId ~= "" then opts.specialId else nil

	local seed = if opts and typeof(opts.seed) == "number" then math.abs(math.floor(opts.seed)) else nil
	if not seed then
		local numMatch = tonumber(identity:match("_(%d+)_"))
		if numMatch then
			seed = numMatch * 131 + (hashString(identity) % 97)
		else
			seed = hashString(identity .. "|" .. archId)
		end
	end
	local s = seed :: number

	local lowerIdentity = string.lower(identity .. " " .. archId)
	local hasHijab, hasHat, hasGlasses = detectExistingHeadGear(rig)
	local shirt = rig:FindFirstChildOfClass("Shirt")
	local scarfFromShirt = if shirt then shirt.ShirtTemplate:find("8564276614") ~= nil else false
	local isFemale = hasHijab or scarfFromShirt or hasAnyToken(lowerIdentity, FEMALE_TOKENS)
	local isKid = (not isFemale) and hasAnyToken(lowerIdentity, KID_TOKENS)
	local isElder = hasAnyToken(lowerIdentity, ELDER_TOKENS)

	-- Easter egg pelanggan spesial (kostum + wajah parodi orisinal)
	if specialId and applySpecialCreatorCostume(rig, head, torso, specialId, s, isFemale) then
		return
	end

	-- Profil wajah & kulit (tetap untuk tokoh bernama tetap, unik untuk warga & pelanggan)
	local fixed = FIXED_PROFILES[identity]
	local skinIdx = if fixed then fixed.skin else (1 + (s % #SKIN_TONES))
	local skinColor = SKIN_TONES[skinIdx]
	local elderFlag = if fixed and fixed.elder ~= nil then fixed.elder else isElder
	local hairColor = if elderFlag then ELDER_HAIR else HAIR_COLORS[1 + ((s // 8) % #HAIR_COLORS)]

	local eyeStyle = if fixed then fixed.eye else (1 + ((s // 5) % 6))
	local browStyle = if fixed then fixed.brow else (1 + ((s // 11) % 6))
	local mouthStyle = if fixed then fixed.mouth else (1 + ((s // 17) % 6))

	local mustacheStyle = 0
	if fixed then
		mustacheStyle = fixed.mustache
	elseif (not isFemale) and (not isKid) then
		local mRoll = (s // 23) % 7
		-- 0,1,2 = polos; 3 = tipis; 4 = tebal bapak; 5 = goatee; 6 = janggut
		if mRoll == 3 then
			mustacheStyle = 1
		elseif mRoll == 4 then
			mustacheStyle = 2
		elseif mRoll == 5 then
			mustacheStyle = 3
		elseif mRoll == 6 and (elderFlag or archId == "bapak_tagihan" or archId == "pedagang_pasar") then
			mustacheStyle = 4
		end
	end

	local glassesStyle = 0
	if fixed then
		glassesStyle = fixed.glasses
	elseif not hasGlasses then
		local gRoll = (s // 29) % 8
		if gRoll == 1 then
			glassesStyle = 1 -- bulat
		elseif gRoll == 2 then
			glassesStyle = 2 -- kotak
		elseif gRoll == 3 and (elderFlag or archId == "bapak_tagihan" or archId == "nenek_santai") then
			glassesStyle = 3 -- baca
		elseif gRoll == 4 and (not isKid) and archId ~= "nenek_santai" then
			glassesStyle = 4 -- teduh
		end
	end

	buildModularFace(
		rig,
		head,
		skinColor,
		hairColor,
		eyeStyle,
		browStyle,
		mouthStyle,
		mustacheStyle,
		glassesStyle,
		isFemale,
		elderFlag == true
	)

	-- Penutup kepala / rambut tambahan bila rig belum memiliki topi/kerudung bawaan
	local headwearKind = "none"
	if fixed and fixed.headwear then
		headwearKind = if hasHat and fixed.headwear ~= "none" then "none" else fixed.headwear
	elseif not hasHat then
		if isFemale then
			local fRoll = (s // 37) % 5
			if fRoll <= 2 then
				headwearKind = "hijab"
			else
				headwearKind = "hair_bun"
			end
		elseif isKid then
			headwearKind = if ((s // 37) % 2) == 0 then "cap" else "hair_short"
		else
			local mHeadRoll = (s // 37) % 6
			if mHeadRoll == 0 then
				headwearKind = "peci_black"
			elseif mHeadRoll == 1 then
				headwearKind = if elderFlag then "peci_white" else "kopiah"
			elseif mHeadRoll == 2 then
				headwearKind = "cap"
			elseif mHeadRoll == 3 then
				headwearKind = "kopiah"
			else
				headwearKind = "hair_short"
			end
		end
	end

	local staff = string.match(identity, "^KasirNPC_") ~= nil
	local index = special[identity] or (1 + (s % #looks))
	local colors = looks[index]

	local hwPrimary = colors[2]
	local hwAccent = colors[3]
	if headwearKind == "hijab" then
		hwPrimary = HIJAB_PALETTE[1 + ((s // 41) % #HIJAB_PALETTE)]
		hwAccent = colors[3]
	elseif headwearKind == "cap" then
		hwPrimary = CAP_PALETTE[1 + ((s // 43) % #CAP_PALETTE)]
		hwAccent = colors[2]
	elseif headwearKind == "kopiah" then
		hwPrimary = KOPIAH_PALETTE[1 + ((s // 47) % #KOPIAH_PALETTE)]
		hwAccent = colors[3]
	end
	buildHeadwear(rig, head, torso, headwearKind, hwPrimary, hwAccent, hairColor)

	-- Bu Sari, VIP, olahraga, atau seragam khusus hanya memperbarui kulit & wajah tanpa merusak seragam.
	local athletic = rig:FindFirstChild("SportGear") ~= nil
	local faceOnly = (opts and opts.faceOnly == true)
		or identity == "Tetangga_ibu_token"
		or identity == "Bu Sari"
		or archId == "vip_juragan"
		or archId == "penipu_kasbon"
		or athletic
		or identity:match("^Attendant_") ~= nil

	local scarf = hasHijab or headwearKind == "hijab" or scarfFromShirt
	for _, child in ipairs(rig:GetChildren()) do
		if not child:IsA("Accessory") then
			continue
		end
		local handle = child:FindFirstChild("Handle")
		if not handle or not handle:IsA("BasePart") then
			continue
		end
		local mesh = handle:FindFirstChildOfClass("SpecialMesh")
		local tex = if handle:IsA("MeshPart")
			then handle.TextureID
			elseif mesh then mesh.TextureId
			else ""
		if (not faceOnly) and (tex:find("130950647096580") or handle:GetAttribute("Kerudung")) then
			handle:SetAttribute("Kerudung", true)
			scarfColor(handle, HIJAB_PALETTE[1 + ((s // 19) % #HIJAB_PALETTE)])
			scarf = true
		end
	end

	if faceOnly then
		applySkinTone(rig, skinColor, athletic)
		return
	end

	-- Pertahankan sebagian kemeja batik asli pada warga ambient pria agar tekstur tetap kaya,
	-- namun tetap terapkan warna kulit yang beragam.
	if not scarf and not staff and not special[identity] and identity:match("^Warga_") and (s % 4 == 0) then
		applySkinTone(rig, skinColor, false)
		return
	end

	if shirt then
		shirt:Destroy()
	end
	local oldPants = rig:FindFirstChildOfClass("Pants")
	if oldPants then
		oldPants:Destroy()
	end
	local body = rig:FindFirstChildOfClass("BodyColors")
	if body then
		body:Destroy()
	end

	local blouse = if staff then looks[({ 6, 1, 13 })[1 + (s % 3)]][1] else colors[1]
	local embroidery = if staff then hex("FFDA73") else colors[3]
	local trousers = pants[1 + ((s + (s // 12)) % #pants)]
	local shortSleeves = (not scarf) and (not staff) and (not elderFlag) and ((s // 53) % 2 == 1)

	for _, child in ipairs(rig:GetChildren()) do
		if not child:IsA("BasePart") then
			continue
		end
		if child.Name:match("Torso$") or child.Name:match("UpperArm$") then
			child.Color = blouse
		elseif child.Name:match("LowerArm$") then
			child.Color = if shortSleeves then skinColor else blouse
		elseif child.Name:match("Leg$") then
			child.Color = trousers
		elseif child.Name:match("Foot$") then
			child.Color = if (s % 2) == 0 then hex("493328") else hex("242337")
		end
	end
	applySkinTone(rig, skinColor, shortSleeves)

	local trimFolder = resetFolder(rig, "WargaOutfitTrim")
	local front = -torso.Size.Z / 2
	if scarf then
		makeCosmeticPart(
			trimFolder,
			torso,
			"LisTenun",
			V3(torso.Size.X, 0.10, torso.Size.Z + 0.03),
			CF(0, -torso.Size.Y * 0.39, 0),
			embroidery,
			Enum.Material.Fabric
		)
		makeCosmeticPart(
			trimFolder,
			torso,
			"BrosKuningan",
			V3(0.18, 0.18, 0.08),
			CF(-0.43, 0.27, front - 0.075) * ANG(0, 0, math.pi / 4),
			hex("FFD459"),
			Enum.Material.Metal
		)
	elseif not rig:FindFirstChild("CelemekWarung") then
		makeCosmeticPart(
			trimFolder,
			torso,
			"SakuKemeja",
			V3(0.43, 0.40, 0.04),
			CF(-0.51, 0.04, front - 0.025),
			blouse:Lerp(embroidery, 0.26),
			Enum.Material.Fabric
		)
		makeCosmeticPart(
			trimFolder,
			torso,
			"BibirSaku",
			V3(0.44, 0.08, 0.04),
			CF(-0.51, 0.225, front - 0.05),
			embroidery,
			Enum.Material.Fabric
		)
		if (s // 59) % 2 == 1 then
			makeCosmeticPart(
				trimFolder,
				torso,
				"LajurBatikTengah",
				V3(0.22, torso.Size.Y * 0.94, 0.035),
				CF(0, -0.02, front - 0.02),
				embroidery:Lerp(blouse, 0.35),
				Enum.Material.Fabric
			)
		end
	end

	local bag = rig:FindFirstChild("TasBelanjaPasar", true)
	if bag and bag:IsA("BasePart") then
		bag.Color = if identity == "Warga_14_GangMasjid_B" then hex("C76A2F") else embroidery
		local oldRibbon = rig:FindFirstChild("PitaKeranjang")
		if oldRibbon then
			oldRibbon:Destroy()
		end
		makeCosmeticPart(
			trimFolder,
			bag,
			"PitaKeranjang",
			V3(bag.Size.X + 0.035, 0.13, bag.Size.Z + 0.035),
			CF(0, bag.Size.Y * 0.2, 0),
			colors[2],
			Enum.Material.Fabric
		)
	end
end

-- Sebagian warga Interior_* merupakan R15 statis dengan seluruh part Anchored dan
-- sendi dilepas. Bangun ulang hanya sendi yang kurang pada salinan tamu lokal.
local links = {
	{ "Root", "HumanoidRootPart", "LowerTorso" },
	{ "Waist", "LowerTorso", "UpperTorso" },
	{ "Neck", "UpperTorso", "Head" },
}
for _, side in { "Right", "Left" } do
	table.insert(links, { side .. "Shoulder", "UpperTorso", side .. "UpperArm" })
	table.insert(links, { side .. "Elbow", side .. "UpperArm", side .. "LowerArm" })
	table.insert(links, { side .. "Wrist", side .. "LowerArm", side .. "Hand" })
	table.insert(links, { side .. "Hip", "LowerTorso", side .. "UpperLeg" })
	table.insert(links, { side .. "Knee", side .. "UpperLeg", side .. "LowerLeg" })
	table.insert(links, { side .. "Ankle", side .. "LowerLeg", side .. "Foot" })
end
local carries: { [string]: string } = {
	Celemek = "UpperTorso",
	KerudungBahu = "UpperTorso",
	KerudungAtas = "Head",
	IkatKepala = "Head",
	TasBelanja = "LeftHand",
}

function Wardrobe.prepareVisitor(rig: Model): number?
	local root = rig:FindFirstChild("HumanoidRootPart")
	local head = rig:FindFirstChild("Head")
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and head and head:IsA("BasePart") and hum) then
		return nil
	end
	if not head.Anchored then
		return hum.HipHeight + root.Size.Y / 2
	end
	local limbs: { [string]: BasePart } = { HumanoidRootPart = root }
	local joints: { [string]: boolean } = {}
	local connected: { [BasePart]: boolean } = {}
	for _, item in rig:GetDescendants() do
		if item:IsA("AnimationConstraint") or item:IsA("Motor6D") then
			joints[item.Name] = true
		elseif item:IsA("Weld") or item:IsA("WeldConstraint") then
			if item.Part0 then
				connected[item.Part0] = true
			end
			if item.Part1 then
				connected[item.Part1] = true
			end
		end
	end
	local rest: { [string]: CFrame } = { HumanoidRootPart = CFrame.identity }
	for _, link in links do
		local jointName, parent, child = link[1], link[2], link[3]
		local a, b = limbs[parent], rig:FindFirstChild(child)
		if not a or not b or not b:IsA("BasePart") then
			return nil
		end
		local att = jointName .. "RigAttachment"
		local p, q = a:FindFirstChild(att), b:FindFirstChild(att)
		if not (p and p:IsA("Attachment") and q and q:IsA("Attachment")) then
			return nil
		end
		limbs[child] = b
		rest[child] = rest[parent] * p.CFrame * q.CFrame:Inverse()
		if not joints[jointName] then
			local joint = Instance.new("Motor6D")
			joint.Name = jointName
			joint.C0, joint.C1 = p.CFrame, q.CFrame
			joint.Part0, joint.Part1 = a, b
			joint.Parent = b
		end
	end
	for _, part in rig:GetDescendants() do
		if not part:IsA("BasePart") or limbs[part.Name] or connected[part] then
			continue
		end
		local host = carries[part.Name]
		if not host and part:FindFirstAncestor("RoleProps") then
			part:Destroy()
			continue
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = limbs[host or "Head"], part
		weld.Parent = part
		part.Massless = true
	end
	return -rest.RightFoot.Position.Y + limbs.RightFoot.Size.Y / 2
end

return Wardrobe
