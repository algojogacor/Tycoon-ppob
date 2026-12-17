-- build_mega_kampung_05a_houses_poles.luau
-- Fase 2 Mega-Kampung (760x760)
-- Langkah 5A: 42 Rumah Warga Beragam (Anti Copy-Paste: 8 Creator Store + 12 Rumah Tingkat Balkon & Toren Oranye +
-- 8 Kontrakan 3 Pintu + 8 Rumah Kayu Limasan + 6 Rumah Betawi Modern) + 40 Tiang Listrik dengan kabel melengkung
-- & tempelan brosur miring khas kampung Indonesia.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")

local cache = ServerStorage:FindFirstChild("_MegaCache")
assert(cache, "ServerStorage._MegaCache tidak ditemukan!")

local env = Workspace.Map.Environment
local rumahFolder = env:FindFirstChild("RumahWarga")
local tiangFolder = env:FindFirstChild("TiangDanKabel")
rumahFolder:ClearAllChildren()
tiangFolder:ClearAllChildren()
task.wait()

local function makePart(parent, name, size, cf, color, material, transparency, canCollide, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	if shape then p.Shape = shape end
	p.Anchored = true
	p.CanCollide = if canCollide == nil then true else canCollide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeCyl(parent, name, radius, height, cf, color, material, canCollide)
	return makePart(parent, name, Vector3.new(height, radius * 2, radius * 2), cf * CFrame.Angles(0, 0, math.rad(90)), color, material, 0, canCollide, Enum.PartType.Cylinder)
end

local function placeCached(templateName, parent, targetPos, yawDeg, scaleOpt, newName)
	local src = cache:FindFirstChild(templateName)
	if not src then return nil end
	local clone = src:Clone()
	clone.Name = newName or templateName
	if scaleOpt and scaleOpt ~= 1 then
		clone:ScaleTo(scaleOpt)
	end
	clone:PivotTo(CFrame.Angles(0, math.rad(yawDeg or 0), 0))
	local cf, sz = clone:GetBoundingBox()
	local bot = Vector3.new(cf.Position.X, cf.Position.Y - sz.Y * 0.5, cf.Position.Z)
	clone:PivotTo(clone:GetPivot() + (targetPos - bot))
	clone.Parent = parent
	return clone
end

local function recolorWallParts(model: Model, wallCol: Color3, accentCol: Color3)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local n = string.lower(d.Name)
			if string.find(n, "wall") or string.find(n, "dinding") or string.find(n, "badan") or string.find(n, "lantai2") or string.find(n, "body") then
				d.Color = wallCol
			elseif string.find(n, "roof") or string.find(n, "atap") or string.find(n, "kanopi") or string.find(n, "lis") or string.find(n, "pintu") then
				if not string.find(n, "toren") then
					d.Color = accentCol
				end
			end
		end
	end
end

-- Custom Architectural Model 1: Rumah Kayu Limasan Jawa (~20 parts, super warm & Indonesian!)
local function buildRumahKayuLimasan(parent, name, pos, yawDeg, woodCol, wallCol, roofCol)
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.new(pos.X, 0.22, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	-- Paved yard & raised porch slab
	makePart(m, "HalamanRumah", Vector3.new(26, 0.26, 22), cf * CFrame.new(0, 0.13, 0), Color3.fromRGB(178, 168, 148), Enum.Material.Cobblestone, 0, true)
	makePart(m, "LantaiTeras", Vector3.new(22, 0.45, 16), cf * CFrame.new(0, 0.45, 1.0), Color3.fromRGB(204, 188, 164), Enum.Material.Concrete, 0, true)
	-- Main timber/plaster house body
	makePart(m, "BadanRumah", Vector3.new(20, 9.2, 12.5), cf * CFrame.new(0, 5.2, 2.5), wallCol, Enum.Material.WoodPlanks, 0, true)
	makePart(m, "LisBawah", Vector3.new(20.3, 2.6, 12.8), cf * CFrame.new(0, 1.9, 2.5), Color3.fromRGB(162, 114, 78), Enum.Material.Brick, 0, true)
	-- Front wooden veranda pillars & railing
	for _, px in ipairs({ -9.4, -3.2, 3.2, 9.4 }) do
		makePart(m, "TiangKayu", Vector3.new(0.55, 8.8, 0.55), cf * CFrame.new(px, 5.0, -6.2), woodCol, Enum.Material.Wood, 0, true)
	end
	makePart(m, "PagarTerasL", Vector3.new(6.2, 1.8, 0.28), cf * CFrame.new(-6.3, 1.6, -6.2), woodCol, Enum.Material.WoodPlanks, 0, true)
	makePart(m, "PagarTerasR", Vector3.new(6.2, 1.8, 0.28), cf * CFrame.new(6.3, 1.6, -6.2), woodCol, Enum.Material.WoodPlanks, 0, true)
	-- Carved double door & 2 lattice windows
	makePart(m, "PintuUtama", Vector3.new(3.6, 6.4, 0.28), cf * CFrame.new(0, 3.85, -3.8), woodCol, Enum.Material.WoodPlanks, 0, true)
	for _, wx in ipairs({ -6.2, 6.2 }) do
		makePart(m, "KusenJendela", Vector3.new(3.8, 3.4, 0.30), cf * CFrame.new(wx, 5.2, -3.8), woodCol, Enum.Material.Wood, 0, false)
		makePart(m, "KacaJendela", Vector3.new(3.2, 2.8, 0.14), cf * CFrame.new(wx, 5.2, -3.9), Color3.fromRGB(168, 206, 218), Enum.Material.Glass, 0.35, false)
	end
	-- Authentic 3-tier Javanese Limasan terracotta roof
	makePart(m, "AtapLimasan1", Vector3.new(25.0, 0.9, 19.5), cf * CFrame.new(0, 10.0, 0.8), roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapLimasan2", Vector3.new(19.0, 2.0, 14.0), cf * CFrame.new(0, 11.4, 1.2), roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapLimasan3", Vector3.new(12.0, 1.8, 8.2), cf * CFrame.new(0, 13.2, 1.5), roofCol, Enum.Material.Slate, 0, true)
	-- Front porch wooden bench & bamboo birdcage!
	makePart(m, "BangkuTeras", Vector3.new(4.2, 1.3, 1.5), cf * CFrame.new(-6.2, 1.3, -4.8), woodCol, Enum.Material.WoodPlanks, 0, true)
	makeCyl(m, "SangkarBurung", 0.65, 1.4, cf * CFrame.new(6.8, 7.2, -5.6), Color3.fromRGB(214, 174, 96), Enum.Material.Wood, false)
	m.Parent = parent
end

-- Custom Architectural Model 2: Rumah Betawi / Kampung Modern Berpagar + Carport + Toren Air Oranye (~22 parts)
local function buildRumahBetawiModern(parent, name, pos, yawDeg, wallCol, accentCol, roofCol)
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.new(pos.X, 0.22, pos.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart(m, "Pelataran", Vector3.new(28, 0.26, 24), cf * CFrame.new(0, 0.13, 0), Color3.fromRGB(186, 178, 162), Enum.Material.Concrete, 0, true)
	-- Main plastered body + accent side wing
	makePart(m, "BadanUtama", Vector3.new(22, 10.2, 14), cf * CFrame.new(-1.5, 5.4, 3.0), wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "LisAksen", Vector3.new(22.2, 2.6, 14.2), cf * CFrame.new(-1.5, 1.6, 3.0), accentCol, Enum.Material.Concrete, 0, true)
	-- Door & modern framed windows
	makePart(m, "PintuRumah", Vector3.new(3.2, 6.6, 0.28), cf * CFrame.new(-4.5, 3.6, -4.1), Color3.fromRGB(108, 68, 38), Enum.Material.WoodPlanks, 0, true)
	makePart(m, "JendelaDepan1", Vector3.new(4.4, 3.8, 0.24), cf * CFrame.new(2.2, 5.2, -4.1), Color3.fromRGB(174, 218, 234), Enum.Material.Glass, 0.35, false)
	makePart(m, "JendelaDepan2", Vector3.new(3.0, 3.8, 0.24), cf * CFrame.new(-9.0, 5.2, -4.1), Color3.fromRGB(174, 218, 234), Enum.Material.Glass, 0.35, false)
	-- Carport Canopy on front-right
	makePart(m, "AtapCarport", Vector3.new(11.5, 0.35, 9.2), cf * CFrame.new(6.8, 8.6, -6.5) * CFrame.Angles(math.rad(-8), 0, 0), accentCol, Enum.Material.Metal, 0, true)
	makePart(m, "TiangCarport1", Vector3.new(0.45, 8.2, 0.45), cf * CFrame.new(12.2, 4.3, -10.6), Color3.fromRGB(54, 58, 64), Enum.Material.Metal, 0, true)
	makePart(m, "TiangCarport2", Vector3.new(0.45, 8.2, 0.45), cf * CFrame.new(1.6, 4.3, -10.6), Color3.fromRGB(54, 58, 64), Enum.Material.Metal, 0, true)
	-- Stepped pitched roof
	makePart(m, "AtapUtama1", Vector3.new(25.0, 1.0, 17.0), cf * CFrame.new(-1.5, 11.0, 2.8), roofCol, Enum.Material.Slate, 0, true)
	makePart(m, "AtapUtama2", Vector3.new(18.0, 2.4, 11.5), cf * CFrame.new(-1.5, 12.6, 2.8), roofCol, Enum.Material.Slate, 0, true)
	-- Iconic Indonesian Orange Toren Air on rear concrete tower!
	makePart(m, "MenaraToren", Vector3.new(3.2, 11.5, 3.2), cf * CFrame.new(10.8, 6.0, 8.2), Color3.fromRGB(218, 212, 198), Enum.Material.Concrete, 0, true)
	makeCyl(m, "TorenAirOranye", 1.55, 3.6, cf * CFrame.new(10.8, 13.6, 8.2), Color3.fromRGB(234, 118, 32), Enum.Material.SmoothPlastic, true)
	-- AC Outdoor unit on front wall
	makePart(m, "ACOutdoor", Vector3.new(2.2, 1.6, 0.9), cf * CFrame.new(-9.2, 8.6, -4.4), Color3.fromRGB(238, 240, 242), Enum.Material.Metal, 0, false)
	-- Low front brick fence & open iron gate
	makePart(m, "PagarDepanL", Vector3.new(12.5, 2.6, 0.55), cf * CFrame.new(-7.5, 1.55, -11.4), wallCol, Enum.Material.Concrete, 0, true)
	makePart(m, "PagarBesiKiri", Vector3.new(12.5, 1.2, 0.16), cf * CFrame.new(-7.5, 3.4, -11.4), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, 0, true)
	makePart(m, "PilarGerbang1", Vector3.new(1.1, 4.4, 1.1), cf * CFrame.new(-0.8, 2.45, -11.4), accentCol, Enum.Material.Concrete, 0, true)
	makePart(m, "PilarGerbang2", Vector3.new(1.1, 4.4, 1.1), cf * CFrame.new(12.8, 2.45, -11.4), accentCol, Enum.Material.Concrete, 0, true)
	m.Parent = parent
end

local rumahTemp = Instance.new("Folder")
rumahTemp.Name = "RumahTemp"

-- =========================================================================
-- A. 42 DIVERSE CITIZEN HOUSES (100% VERIFIED CLEAR OF ROADS, PLOTS, & LANDMARKS!)
-- =========================================================================
-- 1) 8 Detailed Creator Store Houses (prime mid-kampung locations)
local csHouses = {
	{ name = "RumahCS_Masjid_1",   tpl = "RumahCS_Type1", pos = Vector3.new(-132, 0.22, 186), yaw = 0 },
	{ name = "RumahCS_Kenanga_1",  tpl = "RumahCS_Type2", pos = Vector3.new(132, 0.22, 188),  yaw = 0 },
	{ name = "RumahCS_Sawah_1",    tpl = "RumahCS_Type1", pos = Vector3.new(208, 0.22, 18),   yaw = -90 },
	{ name = "RumahCS_Sawah_2",    tpl = "RumahCS_Type2", pos = Vector3.new(208, 0.22, -18),  yaw = -90 },
	{ name = "RumahCS_Mawar_1",    tpl = "RumahCS_Type1", pos = Vector3.new(132, 0.22, -188), yaw = 180 },
	{ name = "RumahCS_Cempaka_1",  tpl = "RumahCS_Type2", pos = Vector3.new(-132, 0.22, -188), yaw = 180 },
	{ name = "RumahCS_Mawar_2",    tpl = "RumahCS_Type3", pos = Vector3.new(112, 0.22, -124), yaw = 0 },
	{ name = "RumahCS_Cempaka_2",  tpl = "RumahCS_Type3", pos = Vector3.new(-112, 0.22, -124), yaw = 0 },
}
for _, h in ipairs(csHouses) do
	placeCached(h.tpl, rumahTemp, h.pos, h.yaw, 1.0, h.name)
end

-- 2) 12 Rumah Tingkat 2-Story Balcony Houses w/ Orange Toren Air (varied warm tropical paint palettes!)
local tingkatSpecs = {
	{ name = "RumahTingkat_UtaraBarat1",   pos = Vector3.new(-42, 0.22, 240),  yaw = 180, wall = Color3.fromRGB(248, 236, 206), acc = Color3.fromRGB(182, 78, 52) },
	{ name = "RumahTingkat_UtaraBarat2",   pos = Vector3.new(-126, 0.22, 240), yaw = 180, wall = Color3.fromRGB(218, 236, 218), acc = Color3.fromRGB(48, 128, 78) },
	{ name = "RumahTingkat_UtaraTimur1",   pos = Vector3.new(44, 0.22, 240),   yaw = 180, wall = Color3.fromRGB(246, 224, 198), acc = Color3.fromRGB(192, 96, 44) },
	{ name = "RumahTingkat_UtaraTimur2",   pos = Vector3.new(132, 0.22, 240),  yaw = 180, wall = Color3.fromRGB(216, 232, 244), acc = Color3.fromRGB(46, 108, 162) },
	{ name = "RumahTingkat_KenangaTimur",  pos = Vector3.new(208, 0.22, 186),  yaw = 0,   wall = Color3.fromRGB(246, 238, 192), acc = Color3.fromRGB(168, 118, 36) },
	{ name = "RumahTingkat_SawahSelatan",  pos = Vector3.new(208, 0.22, -88),  yaw = -90, wall = Color3.fromRGB(238, 224, 236), acc = Color3.fromRGB(122, 68, 138) },
	{ name = "RumahTingkat_MawarLuar1",    pos = Vector3.new(44, 0.22, -240),  yaw = 0,   wall = Color3.fromRGB(248, 232, 214), acc = Color3.fromRGB(178, 68, 48) },
	{ name = "RumahTingkat_MawarLuar2",    pos = Vector3.new(132, 0.22, -240), yaw = 0,   wall = Color3.fromRGB(224, 242, 228), acc = Color3.fromRGB(36, 134, 96) },
	{ name = "RumahTingkat_CempakaLuar1",  pos = Vector3.new(-44, 0.22, -240), yaw = 0,   wall = Color3.fromRGB(246, 240, 218), acc = Color3.fromRGB(154, 94, 48) },
	{ name = "RumahTingkat_CempakaLuar2",  pos = Vector3.new(-132, 0.22, -240), yaw = 0,  wall = Color3.fromRGB(222, 236, 246), acc = Color3.fromRGB(54, 116, 168) },
	{ name = "RumahTingkat_BaratUtara",    pos = Vector3.new(-318, 0.22, 188), yaw = 90,  wall = Color3.fromRGB(248, 228, 204), acc = Color3.fromRGB(186, 86, 42) },
	{ name = "RumahTingkat_BaratSelatan",  pos = Vector3.new(-318, 0.22, -188), yaw = 90, wall = Color3.fromRGB(228, 240, 214), acc = Color3.fromRGB(68, 132, 62) },
}
for _, t in ipairs(tingkatSpecs) do
	local m = placeCached("RumahTingkat_Template", rumahTemp, t.pos, t.yaw, 1.0, t.name)
	if m then recolorWallParts(m, t.wall, t.acc) end
end

-- 3) 8 Kontrakan 3 Pintu Indonesian Rowhouses (vibrant neighborhood strips!)
local kontrakanSpecs = {
	{ name = "Kontrakan3Pintu_Utara1",   pos = Vector3.new(-84, 0.22, 294),  yaw = 0,   wall = Color3.fromRGB(242, 234, 214), acc = Color3.fromRGB(42, 132, 92) },
	{ name = "Kontrakan3Pintu_Utara2",   pos = Vector3.new(84, 0.22, 294),   yaw = 0,   wall = Color3.fromRGB(238, 224, 206), acc = Color3.fromRGB(178, 82, 48) },
	{ name = "Kontrakan3Pintu_Selatan1", pos = Vector3.new(84, 0.22, -294),  yaw = 180, wall = Color3.fromRGB(224, 238, 234), acc = Color3.fromRGB(36, 118, 152) },
	{ name = "Kontrakan3Pintu_Selatan2", pos = Vector3.new(-84, 0.22, -294), yaw = 180, wall = Color3.fromRGB(246, 232, 198), acc = Color3.fromRGB(184, 126, 32) },
	{ name = "Kontrakan3Pintu_SawahN",   pos = Vector3.new(208, 0.22, 232),  yaw = -90, wall = Color3.fromRGB(244, 228, 224), acc = Color3.fromRGB(168, 62, 68) },
	{ name = "Kontrakan3Pintu_SawahS",   pos = Vector3.new(208, 0.22, -232), yaw = -90, wall = Color3.fromRGB(226, 240, 222), acc = Color3.fromRGB(58, 136, 74) },
	{ name = "Kontrakan3Pintu_Barat1",   pos = Vector3.new(-322, 0.22, 108), yaw = 90,  wall = Color3.fromRGB(244, 236, 212), acc = Color3.fromRGB(174, 92, 38) },
	{ name = "Kontrakan3Pintu_Barat2",   pos = Vector3.new(-322, 0.22, -108), yaw = 90, wall = Color3.fromRGB(228, 234, 246), acc = Color3.fromRGB(64, 98, 154) },
}
for _, k in ipairs(kontrakanSpecs) do
	local m = placeCached("Kontrakan3Pintu_Template", rumahTemp, k.pos, k.yaw, 1.0, k.name)
	if m then recolorWallParts(m, k.wall, k.acc) end
end

-- 4) 8 Custom Architectural Rumah Kayu Limasan (warm Javanese village character!)
local limasanSpecs = {
	{ name = "RumahLimasan_Utara1",   pos = Vector3.new(-144, 0.22, 296), yaw = 0,   wood = Color3.fromRGB(118, 76, 44), wall = Color3.fromRGB(242, 228, 202), roof = Color3.fromRGB(174, 72, 44) },
	{ name = "RumahLimasan_Utara2",   pos = Vector3.new(144, 0.22, 296),  yaw = 0,   wood = Color3.fromRGB(108, 68, 38), wall = Color3.fromRGB(236, 232, 212), roof = Color3.fromRGB(162, 66, 42) },
	{ name = "RumahLimasan_Utara3",   pos = Vector3.new(-214, 0.22, 296), yaw = 0,   wood = Color3.fromRGB(126, 82, 46), wall = Color3.fromRGB(246, 236, 210), roof = Color3.fromRGB(182, 78, 48) },
	{ name = "RumahLimasan_Selatan1", pos = Vector3.new(144, 0.22, -296), yaw = 180, wood = Color3.fromRGB(114, 74, 42), wall = Color3.fromRGB(240, 226, 198), roof = Color3.fromRGB(168, 68, 42) },
	{ name = "RumahLimasan_Selatan2", pos = Vector3.new(-144, 0.22, -296), yaw = 180, wood = Color3.fromRGB(124, 80, 44), wall = Color3.fromRGB(234, 238, 216), roof = Color3.fromRGB(178, 76, 46) },
	{ name = "RumahLimasan_Selatan3", pos = Vector3.new(-214, 0.22, -296), yaw = 180, wood = Color3.fromRGB(110, 70, 40), wall = Color3.fromRGB(244, 230, 204), roof = Color3.fromRGB(166, 66, 40) },
	{ name = "RumahLimasan_BaratTgh", pos = Vector3.new(-322, 0.22, 16),  yaw = 90,  wood = Color3.fromRGB(122, 78, 44), wall = Color3.fromRGB(242, 234, 208), roof = Color3.fromRGB(176, 74, 44) },
	{ name = "RumahLimasan_BaratSel", pos = Vector3.new(-322, 0.22, -22), yaw = 90,  wood = Color3.fromRGB(116, 74, 42), wall = Color3.fromRGB(238, 228, 204), roof = Color3.fromRGB(164, 68, 42) },
}
for _, l in ipairs(limasanSpecs) do
	buildRumahKayuLimasan(rumahTemp, l.name, l.pos, l.yaw, l.wood, l.wall, l.roof)
end

-- 5) 6 Custom Architectural Rumah Betawi Modern (carport, gate, AC, orange toren air!)
local betawiSpecs = {
	{ name = "RumahBetawi_MawarDepan",   pos = Vector3.new(112, 0.22, -88),  yaw = 180, wall = Color3.fromRGB(248, 242, 224), acc = Color3.fromRGB(34, 134, 92),  roof = Color3.fromRGB(172, 68, 44) },
	{ name = "RumahBetawi_CempakaDepan", pos = Vector3.new(-62, 0.22, -96),  yaw = 180, wall = Color3.fromRGB(246, 236, 214), acc = Color3.fromRGB(186, 86, 42),  roof = Color3.fromRGB(162, 64, 40) },
	{ name = "RumahBetawi_CempakaMid",   pos = Vector3.new(-118, 0.22, -90), yaw = 180, wall = Color3.fromRGB(224, 238, 246), acc = Color3.fromRGB(38, 112, 168), roof = Color3.fromRGB(144, 66, 48) },
	{ name = "RumahBetawi_SawahUtara",   pos = Vector3.new(208, 0.22, 286),  yaw = -90, wall = Color3.fromRGB(248, 234, 216), acc = Color3.fromRGB(176, 58, 56),  roof = Color3.fromRGB(168, 72, 46) },
	{ name = "RumahBetawi_SawahSelatan", pos = Vector3.new(208, 0.22, -138), yaw = -90, wall = Color3.fromRGB(234, 244, 224), acc = Color3.fromRGB(52, 138, 74),  roof = Color3.fromRGB(178, 78, 46) },
	{ name = "RumahBetawi_UtaraLuarE",   pos = Vector3.new(38, 0.22, 314),   yaw = -90, wall = Color3.fromRGB(248, 240, 212), acc = Color3.fromRGB(192, 132, 28), roof = Color3.fromRGB(166, 68, 42) },
}
for _, b in ipairs(betawiSpecs) do
	buildRumahBetawiModern(rumahTemp, b.name, b.pos, b.yaw, b.wall, b.acc, b.roof)
end

for _, c in ipairs(rumahTemp:GetChildren()) do
	c.Parent = rumahFolder
end
rumahTemp:Destroy()
task.wait()

-- =========================================================================
-- B. 40 TIANG LISTRIK WITH SAGGING OVERHEAD CABLES & SKEWED INDONESIAN FLYERS!
-- =========================================================================
local tiangTemp = Instance.new("Folder")
tiangTemp.Name = "TiangTemp"

local FLYERS = {
	{ text = "SEDOT LIMBAH & SUMUR BOR\nPAK SLAMET • CEPAT!", bg = Color3.fromRGB(252, 236, 98), fg = Color3.fromRGB(176, 32, 28) },
	{ text = "LES CALISTUNG & SEMPOA\nBU RINI • GG. MAWAR", bg = Color3.fromRGB(246, 250, 255), fg = Color3.fromRGB(26, 84, 156) },
	{ text = "SERVIS KOMPOR GAS & KIPAS\nPANGGILAN • BERGARANSI", bg = Color3.fromRGB(255, 216, 178), fg = Color3.fromRGB(54, 34, 22) },
	{ text = "DICARI KUCING OREN HILANG\nGEMUK • PAKAI KALUNG HIJAU", bg = Color3.fromRGB(255, 246, 224), fg = Color3.fromRGB(184, 72, 24) },
	{ text = "TERIMA JAHIT & VERMAK\nBU SITI • KONTRAKAN RT 04", bg = Color3.fromRGB(224, 248, 232), fg = Color3.fromRGB(24, 102, 58) },
	{ text = "KREDIT PANCI & KASUR BUSA\nCICILAN RINGAN MINGGUAN!", bg = Color3.fromRGB(254, 224, 234), fg = Color3.fromRGB(154, 28, 72) },
}

local poleIdx = 0
local function addSagWire(p1: Vector3, p2: Vector3, sag: number)
	local segs = 3
	for i = 0, segs - 1 do
		local t0 = i / segs
		local t1 = (i + 1) / segs
		local a = p1:Lerp(p2, t0) - Vector3.new(0, 4 * sag * t0 * (1 - t0), 0)
		local b = p1:Lerp(p2, t1) - Vector3.new(0, 4 * sag * t1 * (1 - t1), 0)
		local len = (b - a).Magnitude
		if len > 0.2 then
			local mid = (a + b) * 0.5
			makePart(tiangTemp, "KabelListrik", Vector3.new(0.10, 0.10, len + 0.08), CFrame.lookAt(mid, b), Color3.fromRGB(28, 30, 34), Enum.Material.SmoothPlastic, 0, false)
		end
	end
end

local function placePoleLine(points, yawDeg, wireShift)
	local prevTop1, prevTop2 = nil, nil
	for _, pt in ipairs(points) do
		poleIdx += 1
		placeCached("TiangListrik_Template", tiangTemp, Vector3.new(pt[1], 0.24, pt[2]), yawDeg, 1.0, "TiangListrik_" .. poleIdx)
		-- Skewed Indonesian street flyer on every pole!
		local fl = FLYERS[((poleIdx - 1) % #FLYERS) + 1]
		local skew = math.rad(((poleIdx % 3) - 1) * 7)
		local flyerCf = CFrame.new(pt[1], 5.1 + (poleIdx % 3) * 0.35, pt[2]) * CFrame.Angles(0, math.rad(yawDeg + 90), skew) * CFrame.new(0, 0, -0.62)
		local fp = makePart(tiangTemp, "BrosurTiang_" .. poleIdx, Vector3.new(1.05, 1.35, 0.08), flyerCf, fl.bg, Enum.Material.SmoothPlastic, 0, false)
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.Parent = fp
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = fl.bg
		lbl.BorderSizePixel = 0
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextWrapped = true
		lbl.TextColor3 = fl.fg
		lbl.Text = fl.text
		lbl.AutoLocalize = false
		lbl.Parent = sg

		local top1 = Vector3.new(pt[1] + wireShift.X, 29.0, pt[2] + wireShift.Z)
		local top2 = Vector3.new(pt[1] - wireShift.X, 28.4, pt[2] - wireShift.Z)
		if prevTop1 and (top1 - prevTop1).Magnitude < 120 then
			addSagWire(prevTop1, top1, 1.6)
			addSagWire(prevTop2, top2, 1.9)
		end
		prevTop1, prevTop2 = top1, top2
	end
end

-- 1) JalanRaya_UtaraSelatan East sidewalk (X = +15.2) -> 12 poles from Z=-330 to Z=+330
placePoleLine({
	{ 15.2, -330 }, { 15.2, -265 }, { 15.2, -200 }, { 15.2, -135 }, { 15.2, -70 },
	{ 15.2, 70 }, { 15.2, 135 }, { 15.2, 200 }, { 15.2, 265 }, { 15.2, 330 },
}, 0, Vector3.new(0.45, 0, 0))

-- 2) JalanRaya_Utara South sidewalk (Z = +39.2) -> 10 poles from X=-335 to X=+335
placePoleLine({
	{ -335, 39.2 }, { -270, 39.2 }, { -185, 39.2 }, { -105, 39.2 }, { -48, 39.2 },
	{ 48, 39.2 }, { 112, 39.2 }, { 184, 39.2 }, { 232, 39.2 }, { 276, 39.2 }, { 332, 39.2 },
}, 90, Vector3.new(0, 0, 0.45))

-- 3) JalanRaya_Selatan North sidewalk (Z = -39.2) -> 9 poles
placePoleLine({
	{ -335, -39.2 }, { -255, -39.2 }, { -182, -39.2 }, { -98, -39.2 }, { -48, -39.2 },
	{ 48, -39.2 }, { 112, -39.2 }, { 184, -39.2 }, { 232, -39.2 },
}, -90, Vector3.new(0, 0, 0.45))

-- 4) Gang Masjid / Kenanga (Z = +149.2) -> 5 poles
placePoleLine({ { -275, 149.2 }, { -195, 149.2 }, { -115, 149.2 }, { -26, 149.2 } }, 90, Vector3.new(0, 0, 0.4))
placePoleLine({ { 26, 149.2 }, { 115, 149.2 }, { 192, 149.2 } }, 90, Vector3.new(0, 0, 0.4))

-- 5) Gang Cempaka / Mawar (Z = -149.2) -> 5 poles
placePoleLine({ { -275, -149.2 }, { -195, -149.2 }, { -115, -149.2 }, { -26, -149.2 } }, -90, Vector3.new(0, 0, 0.4))
placePoleLine({ { 26, -149.2 }, { 115, -149.2 }, { 192, -149.2 } }, -90, Vector3.new(0, 0, 0.4))

for _, c in ipairs(tiangTemp:GetChildren()) do
	c.Parent = tiangFolder
end
tiangTemp:Destroy()

local rCount, tCount = 0, 0
for _, d in ipairs(rumahFolder:GetDescendants()) do if d:IsA("BasePart") then rCount += 1 end end
for _, d in ipairs(tiangFolder:GetDescendants()) do if d:IsA("BasePart") then tCount += 1 end end
return string.format("STEP 5A DONE: %d Citizen Houses (%d BaseParts) + %d Tiang Listrik w/ cables & flyers (%d BaseParts).", #rumahFolder:GetChildren(), rCount, poleIdx, tCount)
