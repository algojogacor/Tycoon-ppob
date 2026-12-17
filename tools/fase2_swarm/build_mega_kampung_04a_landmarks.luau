-- build_mega_kampung_04a_landmarks.luau
-- Fase 2 Mega-Kampung (760x760)
-- Langkah 4A: 3 Distrik Landmark Utama & Quest Cerita:
--   1. Sentra Pasar Rakyat & Kantor Kas Bank Kampung / Sentra Tukar Uang Receh + Ring Niaga Alun-Alun
--   2. Kompleks Olahraga: Lapangan Tenis RW (-228,+82), Lintasan Jogging Taman Olahraga (-228,+17) + Gazebo, Lapangan Bulutangkis (+208,+110)
--   3. Kompleks Quest Cerita Barat: Musholla Agung Al-Ikhlas + Taman Wudhu (-238,+195), SD Negeri & Taman Bacaan (-238,-95), Balai Desa + Posyandu Melati (-236,-195)

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")

local cache = ServerStorage:FindFirstChild("_MegaCache")
assert(cache, "ServerStorage._MegaCache tidak ditemukan!")

local env = Workspace.Map.Environment
local roadsFolder = env:FindFirstChild("RoadsAndGangs")
local landmarksFolder = env:FindFirstChild("LandmarksKampung")
landmarksFolder:ClearAllChildren()
task.wait()

-- Trim JalanRaya_Utara_Barat north edge right in front of Lapangan Tenis RW (X=-250..-205) so court Z=50.5..113.5 has ZERO road overlap!
if roadsFolder then
	local jub = roadsFolder:FindFirstChild("JalanRaya_Utara_Barat")
	if jub and jub:IsA("BasePart") then
		-- Split into 3 parts: [-375..-252] full width (Z=43..61), [-252..-204] sports frontage lane (Z=43..49.5), [-204..-11] full width (Z=43..61)
		jub:Destroy()
		local function addRoadStrip(nm, x1, x2, z1, z2)
			local p = Instance.new("Part")
			p.Name = nm
			p.Size = Vector3.new(x2 - x1, 0.24, z2 - z1)
			p.CFrame = CFrame.new((x1 + x2) * 0.5, 0.06, (z1 + z2) * 0.5)
			p.Color = Color3.fromRGB(58, 60, 66)
			p.Material = Enum.Material.Asphalt
			p.Anchored = true
			p.CanCollide = true
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Parent = roadsFolder
		end
		addRoadStrip("JalanRaya_Utara_Barat_Far", -375, -252, 43, 61)
		addRoadStrip("JalanRaya_Utara_Barat_SportLane", -252, -204, 43, 49.5)
		addRoadStrip("JalanRaya_Utara_Barat_Mid", -204, -11, 43, 61)
	end
	-- Remove north sidewalk & road dashes inside X=-250..-205, Z=49.5..68
	for _, c in ipairs(roadsFolder:GetChildren()) do
		if c:IsA("BasePart") then
			if (c.Name == "MarkaEW" or string.find(c.Name, "TrotoarU_N_2")) and c.Position.X > -254 and c.Position.X < -202 and c.Position.Z > 49.5 and c.Position.Z < 70 then
				c:Destroy()
			end
		end
	end
end

-- Helpers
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

local function makeCyl(parent, name, radius, height, pos, color, material, canCollide)
	return makePart(parent, name, Vector3.new(height, radius * 2, radius * 2), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, material, 0, canCollide, Enum.PartType.Cylinder)
end

local function addSign(part, face, title, subtitle, bgColor, textColor, subColor)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SignGui"
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0.15
	sg.Parent = part

	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = bgColor
	f.BorderSizePixel = 0
	f.Parent = sg

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(246, 224, 146)
	st.Thickness = 4
	st.Parent = f

	local t = Instance.new("TextLabel")
	t.Size = if subtitle then UDim2.new(0.94, 0, 0.56, 0) else UDim2.new(0.94, 0, 0.84, 0)
	t.Position = UDim2.new(0.03, 0, 0.08, 0)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = textColor or Color3.fromRGB(255, 252, 236)
	t.Text = title
	t.AutoLocalize = false
	t.Parent = f

	if subtitle then
		local s = Instance.new("TextLabel")
		s.Size = UDim2.new(0.92, 0, 0.30, 0)
		s.Position = UDim2.new(0.04, 0, 0.65, 0)
		s.BackgroundTransparency = 1
		s.Font = Enum.Font.GothamBold
		s.TextScaled = true
		s.TextColor3 = subColor or Color3.fromRGB(255, 236, 166)
		s.Text = subtitle
		s.AutoLocalize = false
		s.Parent = f
	end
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

local temp = Instance.new("Folder")
temp.Name = "LandmarksTemp"

local COL_CREAM = Color3.fromRGB(246, 238, 220)
local COL_GREEN = Color3.fromRGB(20, 108, 66)
local COL_GOLD = Color3.fromRGB(218, 174, 58)
local COL_ROOF_RED = Color3.fromRGB(178, 72, 46)
local COL_WOOD = Color3.fromRGB(128, 84, 48)
local COL_MARBLE = Color3.fromRGB(234, 228, 214)

-- =========================================================================
-- DISTRICT 1A: KANTOR KAS BANK KAMPUNG & SENTRA TUKAR UANG RECEH
-- Center X=+52, Z=+98; Front stepped terrace Z=+71..+81 (topY=0.65 -> ExchangePoint & Mbak Rani!)
-- =========================================================================
local bank = Instance.new("Model")
bank.Name = "BankKampung_SentraTukarUang"
-- Wide entrance plaza connecting from JalanRaya_Utara sidewalk Z=66
makePart(bank, "PlazaDepanBank", Vector3.new(40, 0.30, 12), CFrame.new(52, 0.15, 71), Color3.fromRGB(196, 184, 162), Enum.Material.Cobblestone, 0, true)
-- Raised marble front terrace (Z=73..82, topY=0.65 -> matches ExchangePoint (+52,0.65,+76) & Mbak Rani (+49.2,0.65,+75.2)!)
makePart(bank, "TerasBankUtama", Vector3.new(36, 0.65, 11), CFrame.new(52, 0.325, 77.5), COL_MARBLE, Enum.Material.Marble, 0, true)
makePart(bank, "TanggaBank1", Vector3.new(18, 0.34, 2.2), CFrame.new(52, 0.17, 71.4), Color3.fromRGB(216, 210, 198), Enum.Material.Concrete, 0, true)
-- Main Bank Hall (X=34..70, Z=83..113)
makePart(bank, "LantaiBank", Vector3.new(36, 0.65, 30), CFrame.new(52, 0.325, 98), COL_MARBLE, Enum.Material.Marble, 0, true)
makePart(bank, "DindingBelakangBank", Vector3.new(36, 15.0, 1.1), CFrame.new(52, 8.15, 112.5), COL_CREAM, Enum.Material.Concrete, 0, true)
makePart(bank, "DindingKiriBank", Vector3.new(1.1, 15.0, 30), CFrame.new(34.5, 8.15, 98), COL_CREAM, Enum.Material.Concrete, 0, true)
makePart(bank, "DindingKananBank", Vector3.new(1.1, 15.0, 30), CFrame.new(69.5, 8.15, 98), COL_CREAM, Enum.Material.Concrete, 0, true)
-- Emerald base wainscot all around
makePart(bank, "LisBawahBankW", Vector3.new(1.3, 3.2, 30.2), CFrame.new(34.5, 2.25, 98), COL_GREEN, Enum.Material.Concrete, 0, true)
makePart(bank, "LisBawahBankE", Vector3.new(1.3, 3.2, 30.2), CFrame.new(69.5, 2.25, 98), COL_GREEN, Enum.Material.Concrete, 0, true)
-- Front glazed bank facade with teller windows & central double doors
makePart(bank, "FasadAtasBank", Vector3.new(36, 4.4, 1.0), CFrame.new(52, 13.45, 83.2), COL_CREAM, Enum.Material.Concrete, 0, true)
makePart(bank, "FasadKiriBawah", Vector3.new(12, 3.4, 1.0), CFrame.new(40.5, 2.35, 83.2), COL_GREEN, Enum.Material.Concrete, 0, true)
makePart(bank, "FasadKananBawah", Vector3.new(12, 3.4, 1.0), CFrame.new(63.5, 2.35, 83.2), COL_GREEN, Enum.Material.Concrete, 0, true)
makePart(bank, "KacaBankKiri", Vector3.new(11.4, 7.2, 0.25), CFrame.new(40.5, 7.65, 83.2), Color3.fromRGB(178, 220, 234), Enum.Material.Glass, 0.35, true)
makePart(bank, "KacaBankKanan", Vector3.new(11.4, 7.2, 0.25), CFrame.new(63.5, 7.65, 83.2), Color3.fromRGB(178, 220, 234), Enum.Material.Glass, 0.35, true)
makePart(bank, "PintuKacaBank", Vector3.new(8.2, 9.2, 0.22), CFrame.new(52, 5.25, 83.2), Color3.fromRGB(154, 206, 224), Enum.Material.Glass, 0.42, false)
-- 4 Grand Classical Fluted Portico Columns at Z = 73.5 (framing Mbak Rani & ExchangePoint cleanly!)
for _, cx in ipairs({ 36.5, 44.5, 59.5, 67.5 }) do
	makePart(bank, "BasisKolom", Vector3.new(2.2, 1.1, 2.2), CFrame.new(cx, 1.2, 73.8), COL_MARBLE, Enum.Material.Marble, 0, true)
	makeCyl(bank, "KolomBank", 0.78, 12.6, Vector3.new(cx, 8.0, 73.8), Color3.fromRGB(248, 244, 232), Enum.Material.Marble, true)
	makePart(bank, "KapitalKolom", Vector3.new(2.3, 0.9, 2.3), CFrame.new(cx, 14.5, 73.8), COL_GOLD, Enum.Material.Metal, 0, true)
end
-- Portico Entablature, Pediment & Emerald-Gold Fascia Signboard
makePart(bank, "KanopiPortiko", Vector3.new(38.0, 1.4, 12.5), CFrame.new(52, 15.65, 78.8), COL_CREAM, Enum.Material.Concrete, 0, true)
makePart(bank, "LisEmasBank", Vector3.new(38.4, 0.42, 12.8), CFrame.new(52, 14.85, 78.8), COL_GOLD, Enum.Material.Metal, 0, false)
local bankSign = makePart(bank, "PapanBankUtama", Vector3.new(30.0, 3.6, 0.45), CFrame.new(52, 17.9, 73.2), COL_GREEN, Enum.Material.SmoothPlastic, 0, false)
addSign(bankSign, Enum.NormalId.Front, "BANK KAMPUNG HARAPAN", "SENTRA TUKAR UANG RECEH & KAS WARGA", COL_GREEN, Color3.fromRGB(255, 248, 214), Color3.fromRGB(255, 222, 118))
-- Grand Hip Roof (2 stepped tiers, terracotta-emerald Indonesian civic roof)
makePart(bank, "AtapBank1", Vector3.new(40.0, 1.0, 36.0), CFrame.new(52, 16.3, 96), Color3.fromRGB(22, 92, 58), Enum.Material.Slate, 0, true)
makePart(bank, "AtapBank2", Vector3.new(32.0, 2.2, 26.0), CFrame.new(52, 17.9, 98), Color3.fromRGB(18, 78, 48), Enum.Material.Slate, 0, true)
makePart(bank, "AtapBankPuncak", Vector3.new(20.0, 1.8, 16.0), CFrame.new(52, 19.9, 98), COL_GOLD, Enum.Material.Metal, 0, true)
-- Outdoor "Loket Tukar Receh" Kiosk Booth on terrace (left of Mbak Rani, X=41.5, Z=77)
makePart(bank, "MejaTukarReceh", Vector3.new(5.4, 3.2, 2.2), CFrame.new(42.0, 2.25, 77.2), COL_WOOD, Enum.Material.WoodPlanks, 0, true)
local boothSign = makePart(bank, "PapanTukarReceh", Vector3.new(5.2, 1.4, 0.2), CFrame.new(42.0, 5.2, 76.2), COL_GREEN, Enum.Material.SmoothPlastic, 0, false)
addSign(boothSign, Enum.NormalId.Front, "TUKAR UANG RECEH", "Rp1.000 • Rp2.000 • Rp5.000", COL_GREEN, Color3.fromRGB(255, 250, 224))
-- Outdoor ATM Booth on right terrace (X=63.0, Z=77.5)
makePart(bank, "BilikATM", Vector3.new(3.4, 6.2, 2.8), CFrame.new(63.2, 3.75, 78.0), Color3.fromRGB(28, 86, 134), Enum.Material.Metal, 0, true)
local atmScr = makePart(bank, "LayarATM", Vector3.new(1.8, 1.4, 0.12), CFrame.new(63.2, 4.4, 76.55), Color3.fromRGB(132, 220, 242), Enum.Material.SmoothPlastic, 0, false)
addSign(atmScr, Enum.NormalId.Front, "ATM KAS DESA", "BUKA 24 JAM", Color3.fromRGB(22, 68, 114), Color3.fromRGB(222, 248, 255))
placeCached("PotTamanTemplate", bank, Vector3.new(35.0, 0.65, 72.8), 15, 1.0, "PotBankKiri")
placeCached("PotTamanTemplate", bank, Vector3.new(69.0, 0.65, 72.8), -15, 1.0, "PotBankKanan")
bank.Parent = temp

-- =========================================================================
-- DISTRICT 1B: SENTRA PASAR RAKYAT KAMPUNG HARAPAN (X = +76..+154, Z = +70..+136)
-- (Keeps open bustling aisle at X=+76..+92, Z=+72..+96 for chatting pair Ngobrol_31/32 at (81..84.2, 84)!)
-- =========================================================================
local pasar = Instance.new("Model")
pasar.Name = "PasarRakyatKampungHarapan"
makePart(pasar, "PlazaPasarRakyat", Vector3.new(78, 0.30, 62), CFrame.new(115, 0.15, 102), Color3.fromRGB(184, 170, 148), Enum.Material.Cobblestone, 0, true)

-- Grand Market Entrance Arch at (+108, 0.30, +72) facing JalanRaya_Utara
for _, sx in ipairs({ -10.5, 10.5 }) do
	makePart(pasar, "PilarGerbangPasar", Vector3.new(1.8, 11.5, 1.8), CFrame.new(108 + sx, 6.05, 72), COL_ROOF_RED, Enum.Material.Brick, 0, true)
	makePart(pasar, "TopiPilarPasar", Vector3.new(2.2, 0.5, 2.2), CFrame.new(108 + sx, 12.0, 72), COL_GOLD, Enum.Material.Concrete, 0, true)
end
local pasarArch = makePart(pasar, "PapanGerbangPasar", Vector3.new(23.6, 3.3, 0.55), CFrame.new(108, 12.4, 70.85), Color3.fromRGB(168, 46, 36), Enum.Material.SmoothPlastic, 0, false)
addSign(pasarArch, Enum.NormalId.Front, "PASAR RAKYAT KAMPUNG HARAPAN", "SAYUR SEGAR • BUAH LOKAL • IKAN • SEMBAKO", Color3.fromRGB(168, 46, 36), Color3.fromRGB(255, 248, 212))
addSign(pasarArch, Enum.NormalId.Back, "SELAMAT BERBELANJA WARGA", "JAGA KEBERSIHAN PASAR BERSAMA", Color3.fromRGB(168, 46, 36), Color3.fromRGB(255, 248, 212))

-- Place audited Creator Store Market Stalls!
placeCached("MarketStallSimple_CS", pasar, Vector3.new(132, 0.30, 114), 180, 0.85, "KiosPasarUtama_1")
placeCached("MarketStallLP_CS", pasar, Vector3.new(104, 0.30, 118), 0, 0.72, "KiosPasarLP_1")
placeCached("MarketStallLP_CS", pasar, Vector3.new(84, 0.30, 118), 0, 0.72, "KiosPasarLP_2")
placeCached("MarketStallLP_CS", pasar, Vector3.new(142, 0.30, 86), 90, 0.72, "KiosPasarLP_3")

-- 4 Vibrant Custom Indonesian Colorful-Tarp Produce Stalls (fruit/veggie/fish/spice crates!)
local function buildIndonesianStall(name, pos, yawDeg, tarpA, tarpB, label, crateCols)
	local m = Instance.new("Model")
	m.Name = name
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	-- Table counter
	makePart(m, "MejaLapak", Vector3.new(10.5, 2.8, 4.2), cf * CFrame.new(0, 1.4, 0), COL_WOOD, Enum.Material.WoodPlanks, 0, true)
	-- 4 bamboo/wood corner posts
	for _, px in ipairs({ -5.0, 5.0 }) do
		for _, pz in ipairs({ -2.0, 2.0 }) do
			makePart(m, "TiangLapak", Vector3.new(0.32, 7.8, 0.32), cf * CFrame.new(px, 3.9, pz), Color3.fromRGB(142, 102, 56), Enum.Material.Wood, 0, true)
		end
	end
	-- Striped colorful tarp awning
	for i = 0, 4 do
		local c = if i % 2 == 0 then tarpA else tarpB
		makePart(m, "Terpal_" .. i, Vector3.new(2.3, 0.16, 6.2), cf * CFrame.new(-4.6 + i * 2.3, 7.9, 0) * CFrame.Angles(math.rad(-10), 0, 0), c, Enum.Material.Fabric, 0, false)
	end
	-- 3 produce crates with colorful goods on top of table
	for i, cCol in ipairs(crateCols) do
		local cx = -3.2 + (i - 1) * 3.2
		makePart(m, "Peti_" .. i, Vector3.new(2.6, 0.75, 2.4), cf * CFrame.new(cx, 3.15, 0), Color3.fromRGB(154, 114, 68), Enum.Material.WoodPlanks, 0, true)
		makePart(m, "IsiDagangan_" .. i, Vector3.new(2.2, 0.55, 2.0), cf * CFrame.new(cx, 3.65, 0), cCol, Enum.Material.Grass, 0, false)
	end
	local sgn = makePart(m, "PapanLapak", Vector3.new(7.2, 1.15, 0.16), cf * CFrame.new(0, 6.8, -2.2), tarpA, Enum.Material.SmoothPlastic, 0, false)
	addSign(sgn, Enum.NormalId.Front, label, nil, tarpA, Color3.fromRGB(255, 252, 236))
	m.Parent = pasar
end

buildIndonesianStall("LapakSayurSegar", Vector3.new(104, 0.30, 92), 0, Color3.fromRGB(34, 144, 72), Color3.fromRGB(248, 244, 228), "SAYUR SEGAR", { Color3.fromRGB(64, 168, 62), Color3.fromRGB(224, 62, 42), Color3.fromRGB(118, 186, 68) })
buildIndonesianStall("LapakBuahLokal", Vector3.new(122, 0.30, 92), 0, Color3.fromRGB(218, 92, 34), Color3.fromRGB(252, 244, 212), "BUAH LOKAL", { Color3.fromRGB(244, 178, 34), Color3.fromRGB(62, 152, 66), Color3.fromRGB(238, 122, 36) })
buildIndonesianStall("LapakIkanLauk", Vector3.new(122, 0.30, 106), 180, Color3.fromRGB(36, 112, 178), Color3.fromRGB(246, 248, 252), "IKAN & LAUK", { Color3.fromRGB(178, 214, 232), Color3.fromRGB(232, 212, 164), Color3.fromRGB(152, 176, 198) })
buildIndonesianStall("LapakBumbuDapur", Vector3.new(104, 0.30, 106), 180, Color3.fromRGB(186, 48, 56), Color3.fromRGB(252, 234, 156), "BUMBU & CABAI", { Color3.fromRGB(218, 46, 38), Color3.fromRGB(238, 188, 46), Color3.fromRGB(168, 102, 54) })
pasar.Parent = temp

-- =========================================================================
-- DISTRICT 1C: CURATED COMMERCIAL RING AROUND ALUN-ALUN & BOULEVARDS
-- =========================================================================
-- Warung Kopi Bu Tini at (+64, 0.20, +16) -> front veranda/counter opens right at (+52, +19.2) for Bu Tini!
makePart(temp, "TerasWarungBuTini", Vector3.new(26, 0.28, 26), CFrame.new(61, 0.14, 16), Color3.fromRGB(184, 172, 152), Enum.Material.Concrete, 0, true)
placeCached("WarungKopiBuTini", temp, Vector3.new(64, 0.28, 14), -90, 1.0, "WarungKopiBuTini")
placeCached("BangkuKayuPanjang", temp, Vector3.new(53.5, 0.28, 11.5), 90, 1.0, "BangkuWarungBuTini")

-- Pos Ronda Utama RT 04 at (-30, 0.22, +78) facing South (Pak RT Slamet at (-33, +66.5) & Kang Dadang/Pak Yono at (-26.5..-23.3, +65.5)!)
makePart(temp, "PelataranPosRonda", Vector3.new(24, 0.30, 22), CFrame.new(-30, 0.15, 76), Color3.fromRGB(178, 168, 150), Enum.Material.Cobblestone, 0, true)
placeCached("PosRondaUtama_RT04", temp, Vector3.new(-30, 0.30, 79), 0, 1.0, "PosRondaUtama_RT04")

-- Warteg Bahari & Ruko Pangkas Rambut on West side of Alun-Alun (X = -62, Z = ±16, facing East toward Alun-Alun!)
placeCached("WartegBahariKampung", temp, Vector3.new(-62, 0.20, 16), 90, 1.0, "WartegBahariKampung")
placeCached("RukoPangkasDanKelontong", temp, Vector3.new(-64, 0.20, -18), 90, 1.0, "RukoPangkasDanKelontong")

-- Ruko Fotocopy & Laundry + Ruko Agen Gas Melon & Galon along north of JalanRaya_Utara (West block!)
placeCached("RukoFotocopyDanLaundry", temp, Vector3.new(-68, 0.20, 96), 0, 1.0, "RukoFotocopyDanLaundry")
placeCached("RukoAgenGalonDanElpiji", temp, Vector3.new(-118, 0.20, 96), 0, 1.0, "RukoAgenGalonDanElpiji")

-- Warung Tenda Penyetan on South-East side of Alun-Alun (+62, -88) facing North onto JalanRaya_Selatan!
placeCached("WarungTendaPenyetan", temp, Vector3.new(62, 0.20, -86), 180, 1.0, "WarungTendaPenyetan")

-- Gerobak Jajanan Keliling (Bang Fikri Bakso stands right at (+26, -40.5)!)
placeCached("GerobakBaksoLapangan", temp, Vector3.new(30.5, 0.26, -41.5), -90, 1.0, "GerobakBaksoLapangan")
placeCached("GerobakMieAyamKampung", temp, Vector3.new(80.0, 0.28, 72.0), 0, 1.0, "GerobakMieAyamKampung")
placeCached("GerobakGorenganSore", temp, Vector3.new(-50.0, 0.24, -36.5), 180, 1.0, "GerobakGorenganSore")

-- Parked Angkots
placeCached("AngkotParkir_Utara", temp, Vector3.new(17.5, 0.20, 92.0), 175, 1.0, "AngkotParkir_Utara")
placeCached("AngkotParkir_Barat", temp, Vector3.new(-92.0, 0.20, 47.0), -88, 1.0, "AngkotParkir_Barat")

-- =========================================================================
-- DISTRICT 2A: FULL FENCED LAPANGAN TENIS RW at (-228, 0.18, +82)
-- Playing surface X=-246..-210 (36w), Z=+50.5..+113.5 (63L), Net Z=+82,
-- Players at (-228, +60) & (-228, +104), Umpire seat at (-210.8, 1.65, +82), Spectators at (-206.8, +74.5..77.8)!
-- =========================================================================
local tennis = Instance.new("Model")
tennis.Name = "LapanganTenisRW"
local tx, tz = -228, 82
-- Outer spectator apron (extends East to X=-203 for spectators & benches)
makePart(tennis, "ApronPenontonTenis", Vector3.new(46, 0.24, 66), CFrame.new(tx + 3, 0.12, tz), Color3.fromRGB(168, 164, 156), Enum.Material.Concrete, 0, true)
-- Tournament Green Outer Court (36 x 62, topY = 0.32)
makePart(tennis, "LapanganHijauLuar", Vector3.new(36, 0.28, 62), CFrame.new(tx, 0.18, tz), Color3.fromRGB(42, 126, 78), Enum.Material.Concrete, 0, true)
-- Tournament Royal-Blue Inner Court (22 x 48, topY = 0.34 -> players stand at Y=0.34!)
makePart(tennis, "LapanganBiruDalam", Vector3.new(22, 0.06, 48), CFrame.new(tx, 0.31, tz), Color3.fromRGB(38, 102, 168), Enum.Material.Concrete, 0, true)
-- Crisp White Tournament Lines (topY = 0.365, CanCollide=false)
local function tLine(nm, w, l, dx, dz)
	makePart(tennis, nm, Vector3.new(w, 0.03, l), CFrame.new(tx + dx, 0.355, tz + dz), Color3.fromRGB(248, 250, 252), Enum.Material.SmoothPlastic, 0, false)
end
tLine("BaselineS", 22.0, 0.28, 0, -24)
tLine("BaselineN", 22.0, 0.28, 0, 24)
tLine("DoublesL", 0.28, 48.0, -11, 0)
tLine("DoublesR", 0.28, 48.0, 11, 0)
tLine("SinglesL", 0.24, 48.0, -8.2, 0)
tLine("SinglesR", 0.24, 48.0, 8.2, 0)
tLine("ServiceS", 16.4, 0.24, 0, -12.5)
tLine("ServiceN", 16.4, 0.24, 0, 12.5)
tLine("CenterService", 0.24, 25.0, 0, 0)

-- Tennis Net at Z = +82
makeCyl(tennis, "TiangNetW", 0.20, 3.8, Vector3.new(tx - 12.2, 2.1, tz), Color3.fromRGB(36, 92, 54), Enum.Material.Metal, true)
makeCyl(tennis, "TiangNetE", 0.20, 3.8, Vector3.new(tx + 12.2, 2.1, tz), Color3.fromRGB(36, 92, 54), Enum.Material.Metal, true)
makePart(tennis, "PitaAtasNet", Vector3.new(24.4, 0.22, 0.14), CFrame.new(tx, 3.45, tz), Color3.fromRGB(252, 252, 252), Enum.Material.Fabric, 0, true)
makePart(tennis, "JaringNetTenis", Vector3.new(24.2, 2.9, 0.08), CFrame.new(tx, 1.9, tz), Color3.fromRGB(36, 40, 44), Enum.Material.DiamondPlate, 0.45, false)

-- Tall Green Chain-Link Perimeter Fence (height 10.5, with open East entrance gate Z=+64..+72!)
local fenceCol = Color3.fromRGB(34, 88, 54)
local meshCol = Color3.fromRGB(48, 96, 66)
local function addFenceSeg(nm, x1, z1, x2, z2)
	local len = math.sqrt((x2 - x1)^2 + (z2 - z1)^2)
	local mid = Vector3.new((x1 + x2) * 0.5, 5.4, (z1 + z2) * 0.5)
	local cf = CFrame.lookAt(mid, Vector3.new(x2, 5.4, z2))
	-- Top & bottom steel rails + semi-transparent wire mesh panel
	makePart(tennis, nm .. "_Top", Vector3.new(0.24, 0.24, len), cf * CFrame.new(0, 5.0, 0), fenceCol, Enum.Material.Metal, 0, true)
	makePart(tennis, nm .. "_Mid", Vector3.new(0.18, 0.18, len), cf, fenceCol, Enum.Material.Metal, 0, false)
	makePart(tennis, nm .. "_Mesh", Vector3.new(0.08, 10.0, len), cf, meshCol, Enum.Material.DiamondPlate, 0.68, true)
end
-- West, North, South full fences + East split around open entrance gate Z=64..71
addFenceSeg("PagarBarat", tx - 17.8, tz - 30.8, tx - 17.8, tz + 30.8)
addFenceSeg("PagarUtara", tx - 17.8, tz + 30.8, tx + 17.8, tz + 30.8)
addFenceSeg("PagarSelatan", tx - 17.8, tz - 30.8, tx + 17.8, tz - 30.8)
addFenceSeg("PagarTimurS", tx + 17.8, tz - 30.8, tx + 17.8, tz - 18.0)
addFenceSeg("PagarTimurN", tx + 17.8, tz - 11.0, tx + 17.8, tz + 30.8)
-- Corner & gate steel posts + 4 tall court floodlight poles!
for _, cp in ipairs({ { -17.8, -30.8 }, { 17.8, -30.8 }, { -17.8, 30.8 }, { 17.8, 30.8 } }) do
	makeCyl(tennis, "TiangLampuTenis", 0.34, 24.0, Vector3.new(tx + cp[1], 12.2, tz + cp[2]), Color3.fromRGB(54, 64, 58), Enum.Material.Metal, true)
	makePart(tennis, "KapLampuTenis", Vector3.new(2.8, 1.1, 1.4), CFrame.new(tx + cp[1] * 0.92, 24.0, tz + cp[2] * 0.92), Color3.fromRGB(238, 242, 246), Enum.Material.Metal, 0, false)
end

-- Umpire High Chair RIGHT at (-210.8, 1.65, +82.0) for Pak Juri Wasit Tenis!
makePart(tennis, "TiangWasit1", Vector3.new(0.24, 3.0, 0.24), CFrame.new(-211.5, 1.8, 81.2), Color3.fromRGB(236, 240, 242), Enum.Material.Metal, 0, true)
makePart(tennis, "TiangWasit2", Vector3.new(0.24, 3.0, 0.24), CFrame.new(-211.5, 1.8, 82.8), Color3.fromRGB(236, 240, 242), Enum.Material.Metal, 0, true)
makePart(tennis, "TiangWasit3", Vector3.new(0.24, 3.0, 0.24), CFrame.new(-210.1, 1.8, 81.2), Color3.fromRGB(236, 240, 242), Enum.Material.Metal, 0, true)
makePart(tennis, "TiangWasit4", Vector3.new(0.24, 3.0, 0.24), CFrame.new(-210.1, 1.8, 82.8), Color3.fromRGB(236, 240, 242), Enum.Material.Metal, 0, true)
makePart(tennis, "KursiWasitSeat", Vector3.new(2.2, 0.28, 2.2), CFrame.new(-210.8, 1.62, 82.0), Color3.fromRGB(32, 118, 72), Enum.Material.SmoothPlastic, 0, true)
makePart(tennis, "KursiWasitBack", Vector3.new(0.28, 1.8, 2.2), CFrame.new(-209.8, 2.55, 82.0), Color3.fromRGB(32, 118, 72), Enum.Material.SmoothPlastic, 0, true)

-- Covered Player Benches & Tennis Signboard
makePart(tennis, "KanopiBangkuTenis", Vector3.new(3.2, 0.24, 11.0), CFrame.new(-244.0, 7.2, 82.0), COL_GREEN, Enum.Material.Metal, 0, false)
makePart(tennis, "BangkuPemainTenis", Vector3.new(1.8, 1.4, 9.6), CFrame.new(-244.0, 1.0, 82.0), COL_WOOD, Enum.Material.WoodPlanks, 0, true)
local tSign = makePart(tennis, "PapanLapanganTenis", Vector3.new(14.0, 2.6, 0.35), CFrame.new(tx, 12.0, tz - 30.8), COL_GREEN, Enum.Material.SmoothPlastic, 0, false)
addSign(tSign, Enum.NormalId.Front, "LAPANGAN TENIS RW 02", "KOMPLEKS OLAHRAGA KAMPUNG HARAPAN", COL_GREEN, Color3.fromRGB(255, 250, 224))
placeCached("FountainTaman_CS", tennis, Vector3.new(-206.5, 0.30, 64.0), -90, 1.0, "PancuranAirTenis")
tennis.Parent = temp

-- =========================================================================
-- DISTRICT 2B: LINTASAN JOGGING TAMAN OLAHRAGA at (-227, 0.17, +17)
-- Joggers loop on (-256,-2) -> (-198,-2) -> (-198,+36) -> (-256,+36) at Y=0.30!
-- =========================================================================
local jogPark = Instance.new("Model")
jogPark.Name = "TamanJoggingOlahraga"
-- Full terracotta oval-rectangular track pad (outer X=-260..-194, Z=-6..+40, topY = 0.30)
makePart(jogPark, "TrackJoggingBase", Vector3.new(66, 0.28, 46), CFrame.new(-227, 0.16, 17), Color3.fromRGB(186, 82, 58), Enum.Material.Concrete, 0, true)
-- White track lane divider lines around the jogger path
makePart(jogPark, "GarisTrackN", Vector3.new(58, 0.03, 0.25), CFrame.new(-227, 0.315, 36), Color3.fromRGB(246, 244, 236), Enum.Material.SmoothPlastic, 0, false)
makePart(jogPark, "GarisTrackS", Vector3.new(58, 0.03, 0.25), CFrame.new(-227, 0.315, -2), Color3.fromRGB(246, 244, 236), Enum.Material.SmoothPlastic, 0, false)
makePart(jogPark, "GarisTrackW", Vector3.new(0.25, 0.03, 38), CFrame.new(-256, 0.315, 17), Color3.fromRGB(246, 244, 236), Enum.Material.SmoothPlastic, 0, false)
makePart(jogPark, "GarisTrackE", Vector3.new(0.25, 0.03, 38), CFrame.new(-198, 0.315, 17), Color3.fromRGB(246, 244, 236), Enum.Material.SmoothPlastic, 0, false)
-- Lush central park garden island inside the track (X=-250..-204, Z=+4..+30, topY = 0.38 -> clear of joggers at -2/+36/-256/-198!)
makePart(jogPark, "TamanTengahJogging", Vector3.new(46, 0.36, 26), CFrame.new(-227, 0.20, 17), Color3.fromRGB(92, 152, 68), Enum.Material.Grass, 0, true)
makePart(jogPark, "JalanSetapakTaman", Vector3.new(44, 0.08, 4.2), CFrame.new(-227, 0.38, 17), Color3.fromRGB(198, 184, 158), Enum.Material.Cobblestone, 0, true)
-- Audited Creator Store Southeast Asian Wooden Gazebo / Pondok right in the center!
placeCached("GazeboPondok_CS", jogPark, Vector3.new(-227, 0.42, 17), 0, 1.0, "GazeboTamanJogging")
-- Outdoor Calisthenics / Pull-Up & Parallel Exercise Bars on West side of island (-242, +17)
for _, bx in ipairs({ -244, -240 }) do
	makeCyl(jogPark, "TiangPullUp", 0.16, 8.2, Vector3.new(bx, 4.4, 22), Color3.fromRGB(224, 168, 32), Enum.Material.Metal, true)
end
makeCyl(jogPark, "PalangPullUp", 0.14, 4.4, Vector3.new(-242, 8.2, 22), Color3.fromRGB(48, 54, 62), Enum.Material.Metal, true).CFrame = CFrame.new(-242, 8.2, 22)
for _, bx in ipairs({ -244, -241 }) do
	makePart(jogPark, "PalangDip", Vector3.new(0.18, 0.18, 6.2), CFrame.new(bx, 4.0, 11.5), Color3.fromRGB(42, 138, 186), Enum.Material.Metal, 0, true)
	makePart(jogPark, "TiangDipA", Vector3.new(0.20, 3.6, 0.20), CFrame.new(bx, 2.2, 8.8), Color3.fromRGB(42, 138, 186), Enum.Material.Metal, 0, true)
	makePart(jogPark, "TiangDipB", Vector3.new(0.20, 3.6, 0.20), CFrame.new(bx, 2.2, 14.2), Color3.fromRGB(42, 138, 186), Enum.Material.Metal, 0, true)
end
-- Park benches, drinking fountain & flowers inside island
placeCached("BangkuTamanTemplate", jogPark, Vector3.new(-213, 0.38, 22), 180, 1.0, "BangkuJogging_1")
placeCached("BangkuTamanTemplate", jogPark, Vector3.new(-213, 0.38, 12), 0, 1.0, "BangkuJogging_2")
placeCached("FountainTaman_CS", jogPark, Vector3.new(-208, 0.38, 17), -90, 1.0, "PancuranAirJogging")
placeCached("BungaKecilTemplate", jogPark, Vector3.new(-238, 0.38, 26), 20, 0.9, "BungaJog_1")
placeCached("BungaKecilTemplate", jogPark, Vector3.new(-216, 0.38, 8), 110, 0.9, "BungaJog_2")
local jSign = makePart(jogPark, "PapanTamanOlahraga", Vector3.new(11.0, 2.4, 0.3), CFrame.new(-192.5, 5.2, 17), Color3.fromRGB(186, 82, 58), Enum.Material.SmoothPlastic, 0, false)
jSign.CFrame = CFrame.new(-192.5, 5.2, 17) * CFrame.Angles(0, math.rad(-90), 0)
addSign(jSign, Enum.NormalId.Front, "TAMAN JOGGING & KEBUGARAN", "LINTASAN LARI PAGI WARGA RW 02", Color3.fromRGB(168, 68, 46), Color3.fromRGB(255, 250, 224))
jogPark.Parent = temp

-- =========================================================================
-- DISTRICT 2C: LAPANGAN BULUTANGKIS WARGA at (+208, 0.18, +110)
-- Players at (+208, +97) & (+208, +123), Net at Z=+110!
-- =========================================================================
makePart(temp, "AlasBulutangkis", Vector3.new(30, 0.28, 46), CFrame.new(208, 0.16, 110), Color3.fromRGB(182, 174, 158), Enum.Material.Concrete, 0, true)
placeCached("LapanganBulutangkisWarga", temp, Vector3.new(208, 0.30, 110), 0, 1.0, "LapanganBulutangkisWarga")
placeCached("BangkuKayuPanjang", temp, Vector3.new(194, 0.30, 110), 90, 1.0, "BangkuPenontonBadminton")

-- =========================================================================
-- DISTRICT 3A: MUSHOLLA AGUNG AL-IKHLAS + PAVILIUN BEDUG + TAMAN WUDHU
-- Building at (-238, 0.22, +195) facing East; Courtyard extends to X=-196 (Haji Ridwan & Ustaz Farhan at (-204, +192..195.2)!)
-- =========================================================================
local mushollaArea = Instance.new("Model")
mushollaArea.Name = "KompleksMushollaAgung"
makePart(mushollaArea, "PelataranMusholla", Vector3.new(72, 0.32, 56), CFrame.new(-228, 0.16, 195), Color3.fromRGB(204, 196, 178), Enum.Material.Cobblestone, 0, true)
placeCached("MushollaAlIkhlas", mushollaArea, Vector3.new(-238, 0.32, 195), -90, 1.0, "MushollaAlIkhlas")
placeCached("PaviliunBedugMusholla", mushollaArea, Vector3.new(-208, 0.32, 177), -90, 1.0, "PaviliunBedugMusholla")
-- Taman Wudhu & Kolam Kaki (X=-210, Z=+213)
makePart(mushollaArea, "LantaiWudhu", Vector3.new(14, 0.30, 10), CFrame.new(-210, 0.46, 213), Color3.fromRGB(218, 232, 228), Enum.Material.Marble, 0, true)
makePart(mushollaArea, "DindingKranWudhu", Vector3.new(13, 3.6, 0.6), CFrame.new(-210, 2.4, 217.4), COL_GREEN, Enum.Material.Concrete, 0, true)
makePart(mushollaArea, "AtapWudhu", Vector3.new(15, 0.45, 11), CFrame.new(-210, 8.2, 213), Color3.fromRGB(26, 118, 72), Enum.Material.Slate, 0, true)
for _, wx in ipairs({ -216.5, -203.5 }) do
	makePart(mushollaArea, "TiangWudhu", Vector3.new(0.55, 7.6, 0.55), CFrame.new(wx, 4.4, 208.5), COL_CREAM, Enum.Material.Concrete, 0, true)
	makePart(mushollaArea, "TiangWudhuB", Vector3.new(0.55, 7.6, 0.55), CFrame.new(wx, 4.4, 217.4), COL_CREAM, Enum.Material.Concrete, 0, true)
end
local wudhuWater = makePart(mushollaArea, "KolamKakiWudhu", Vector3.new(12, 0.16, 2.2), CFrame.new(-210, 0.65, 215.8), Color3.fromRGB(92, 186, 198), Enum.Material.Glass, 0.25, false)
local mSign = makePart(mushollaArea, "PapanMusholla", Vector3.new(12.0, 2.4, 0.3), CFrame.new(-194, 5.5, 182) * CFrame.Angles(0, math.rad(-90), 0), COL_GREEN, Enum.Material.SmoothPlastic, 0, false)
addSign(mSign, Enum.NormalId.Front, "MUSHOLLA AGUNG AL-IKHLAS", "TEMPAT WUDHU & TAMAN PENGAJIAN WARGA", COL_GREEN, Color3.fromRGB(255, 252, 232))
mushollaArea.Parent = temp

-- =========================================================================
-- DISTRICT 3B: SD NEGERI & TAMAN BACAAN KAMPUNG HARAPAN at (-236, 0.16, -95)
-- L-shaped Indonesian red-roof school + flagpole + ceremony courtyard + noticeboard + Gazebo Taman Bacaan!
-- (Pak Guru Arif & Bu Guru Lestari converse right on courtyard at (-204, 0.32, -92..-95.2)!)
-- =========================================================================
local school = Instance.new("Model")
school.Name = "SDNegeri_TamanBacaanKampung"
-- Ceremony courtyard (X=-268..-194, Z=-130..-66, topY = 0.32)
makePart(school, "HalamanUpacaraSD", Vector3.new(74, 0.32, 62), CFrame.new(-231, 0.16, -97), Color3.fromRGB(196, 190, 178), Enum.Material.Concrete, 0, true)
-- Main L-Wing A (North-South classroom block along West edge X=-262..-242, Z=-124..-72)
makePart(school, "KoridorSD_A", Vector3.new(24, 0.55, 52), CFrame.new(-250, 0.58, -98), Color3.fromRGB(238, 232, 218), Enum.Material.Marble, 0, true)
makePart(school, "RuangKelas_A", Vector3.new(16, 10.5, 50), CFrame.new(-254, 6.1, -98), Color3.fromRGB(252, 246, 224), Enum.Material.Concrete, 0, true)
makePart(school, "LisBawahKelas_A", Vector3.new(16.2, 2.8, 50.2), CFrame.new(-254, 2.25, -98), Color3.fromRGB(194, 128, 72), Enum.Material.Concrete, 0, true)
-- Veranda pillars & classroom windows/doors facing courtyard (+X)
for idx = 0, 5 do
	local pz = -121 + idx * 9.2
	makePart(school, "TiangTerasSD_" .. idx, Vector3.new(0.75, 9.8, 0.75), CFrame.new(-238.8, 5.75, pz), Color3.fromRGB(246, 242, 232), Enum.Material.Concrete, 0, true)
end
for idx = 0, 2 do
	local cz = -114 + idx * 16
	makePart(school, "PintuKelas_" .. idx, Vector3.new(0.3, 6.6, 3.2), CFrame.new(-245.9, 4.15, cz - 4.2), COL_WOOD, Enum.Material.WoodPlanks, 0, true)
	makePart(school, "JendelaKelas_" .. idx, Vector3.new(0.25, 3.6, 7.4), CFrame.new(-245.9, 5.8, cz + 3.2), Color3.fromRGB(168, 216, 232), Enum.Material.Glass, 0.35, false)
end
-- Pitched Indonesian Terracotta Roof on Wing A
makePart(school, "AtapSD_A1", Vector3.new(27, 1.0, 55), CFrame.new(-250, 11.4, -98), COL_ROOF_RED, Enum.Material.Slate, 0, true)
makePart(school, "AtapSD_A2", Vector3.new(20, 2.2, 48), CFrame.new(-251, 13.0, -98), Color3.fromRGB(162, 62, 38), Enum.Material.Slate, 0, true)
makePart(school, "AtapSD_A3", Vector3.new(10, 2.0, 42), CFrame.new(-252, 15.0, -98), COL_ROOF_RED, Enum.Material.Slate, 0, true)

-- L-Wing B (East-West Teachers' Room & Library along South edge X=-244..-204, Z=-124..-108)
makePart(school, "RuangGuru_B", Vector3.new(38, 10.2, 14), CFrame.new(-224, 5.95, -118), Color3.fromRGB(252, 246, 224), Enum.Material.Concrete, 0, true)
makePart(school, "LisBawahGuru_B", Vector3.new(38.2, 2.8, 14.2), CFrame.new(-224, 2.25, -118), Color3.fromRGB(194, 128, 72), Enum.Material.Concrete, 0, true)
makePart(school, "AtapSD_B1", Vector3.new(42, 1.0, 20), CFrame.new(-224, 11.4, -117), COL_ROOF_RED, Enum.Material.Slate, 0, true)
makePart(school, "AtapSD_B2", Vector3.new(34, 2.2, 14), CFrame.new(-224, 13.0, -117), Color3.fromRGB(162, 62, 38), Enum.Material.Slate, 0, true)
-- School Facade Banner & Story-Quest Noticeboard!
local sdSign = makePart(school, "PapanSekolahSD", Vector3.new(22.0, 3.2, 0.35), CFrame.new(-244.5, 10.6, -98) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(178, 44, 42), Enum.Material.SmoothPlastic, 0, false)
addSign(sdSign, Enum.NormalId.Front, "SD NEGERI KAMPUNG HARAPAN 01", "BELAJAR • BERMAIN • PRESTASI", Color3.fromRGB(178, 44, 42), Color3.fromRGB(255, 250, 232))
local mading = makePart(school, "PapanPengumumanSekolah", Vector3.new(6.8, 3.6, 0.35), CFrame.new(-214, 4.2, -108.5), COL_WOOD, Enum.Material.WoodPlanks, 0, true)
addSign(mading, Enum.NormalId.Back, "MADING & INFO WARGA SD", "Lomba 17-an • Taman Bacaan Buka Tiap Sore!", Color3.fromRGB(48, 92, 62), Color3.fromRGB(255, 250, 224))

-- School Flagpole in ceremony courtyard (-222, 0.32, -88)
makePart(school, "AlasBenderaSD", Vector3.new(2.4, 0.6, 2.4), CFrame.new(-222, 0.62, -88), COL_CREAM, Enum.Material.Concrete, 0, true)
makeCyl(school, "TiangBenderaSD", 0.16, 18.0, Vector3.new(-222, 9.6, -88), Color3.fromRGB(234, 236, 238), Enum.Material.Metal, true)
makePart(school, "BenderaSD_M", Vector3.new(3.6, 1.1, 0.1), CFrame.new(-220.2, 17.6, -88), Color3.fromRGB(214, 34, 34), Enum.Material.Fabric, 0, false)
makePart(school, "BenderaSD_P", Vector3.new(3.6, 1.1, 0.1), CFrame.new(-220.2, 16.5, -88), Color3.fromRGB(248, 248, 246), Enum.Material.Fabric, 0, false)

-- Taman Bacaan Gazebo at NE corner of school yard (-214, 0.32, -76)
placeCached("GazeboPondok_CS", school, Vector3.new(-214, 0.32, -76), 180, 0.92, "GazeboTamanBacaan")
local tbSign = makePart(school, "PapanTamanBacaan", Vector3.new(8.2, 1.6, 0.24), CFrame.new(-206.5, 6.2, -76) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(36, 118, 162), Enum.Material.SmoothPlastic, 0, false)
addSign(tbSign, Enum.NormalId.Front, "TAMAN BACAAN WARGA", "PINJAM BUKU GRATIS", Color3.fromRGB(36, 118, 162), Color3.fromRGB(255, 252, 236))
-- Front low red-white school fence along East edge X=-194.5 leaving wide entry gate Z=-100..-88!
makePart(school, "PagarSekolahS", Vector3.new(0.6, 3.2, 26), CFrame.new(-194.5, 1.9, -114), Color3.fromRGB(242, 238, 228), Enum.Material.Concrete, 0, true)
makePart(school, "PagarSekolahN", Vector3.new(0.6, 3.2, 20), CFrame.new(-194.5, 1.9, -76), Color3.fromRGB(242, 238, 228), Enum.Material.Concrete, 0, true)
school.Parent = temp

-- =========================================================================
-- DISTRICT 3C: BALAI DESA PENDOPO JOGLO BESAR RW 02 & POSYANDU MELATI
-- Balai Desa at (-236, 0.22, -195) facing East; Courtyard reaches X=-196 (Pak Sekdes & Bu Kader at (-204, -192..-195.2)!)
-- Posyandu Melati right beside it at (-232, 0.22, -230) facing East!
-- =========================================================================
local balaiArea = Instance.new("Model")
balaiArea.Name = "KompleksBalaiDesa_Posyandu"
makePart(balaiArea, "PelataranBalaiDesa", Vector3.new(72, 0.32, 74), CFrame.new(-228, 0.16, -208), Color3.fromRGB(196, 186, 166), Enum.Material.Cobblestone, 0, true)
placeCached("BalaiWargaJoglo_RT04", balaiArea, Vector3.new(-234, 0.32, -194), -90, 1.15, "BalaiDesaPendopoJoglo_RW02")
local bSign = makePart(balaiArea, "PapanBalaiDesa", Vector3.new(16.0, 2.8, 0.35), CFrame.new(-196, 6.2, -184) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(116, 66, 34), Enum.Material.WoodPlanks, 0, false)
addSign(bSign, Enum.NormalId.Front, "BALAI DESA PENDOPO JOGLO RW 02", "PUSAT MUSYAWARAH & QUEST WARGA", Color3.fromRGB(92, 54, 28), Color3.fromRGB(255, 246, 208))

-- Posyandu Melati RW 02 at (-232, 0.32, -230) facing East
local posy = Instance.new("Model")
posy.Name = "PosyanduMelati_RW02"
makePart(posy, "LantaiPosyandu", Vector3.new(26, 0.45, 20), CFrame.new(-232, 0.54, -230), Color3.fromRGB(238, 244, 242), Enum.Material.Marble, 0, true)
makePart(posy, "BadanPosyandu", Vector3.new(20, 9.6, 18), CFrame.new(-235, 5.55, -230), Color3.fromRGB(246, 250, 248), Enum.Material.Concrete, 0, true)
makePart(posy, "LisTealPosyandu", Vector3.new(20.2, 2.8, 18.2), CFrame.new(-235, 2.15, -230), Color3.fromRGB(36, 152, 142), Enum.Material.Concrete, 0, true)
makePart(posy, "PintuPosyandu", Vector3.new(0.28, 6.8, 4.2), CFrame.new(-224.9, 4.15, -230), Color3.fromRGB(32, 134, 126), Enum.Material.Wood, 0, true)
makePart(posy, "JendelaPosyandu1", Vector3.new(0.24, 3.6, 4.2), CFrame.new(-224.9, 5.6, -224), Color3.fromRGB(182, 228, 236), Enum.Material.Glass, 0.35, false)
makePart(posy, "JendelaPosyandu2", Vector3.new(0.24, 3.6, 4.2), CFrame.new(-224.9, 5.6, -236), Color3.fromRGB(182, 228, 236), Enum.Material.Glass, 0.35, false)
makePart(posy, "AtapPosyandu1", Vector3.new(28, 0.9, 22), CFrame.new(-232, 10.7, -230), Color3.fromRGB(28, 124, 118), Enum.Material.Slate, 0, true)
makePart(posy, "AtapPosyandu2", Vector3.new(20, 2.0, 15), CFrame.new(-233, 12.1, -230), Color3.fromRGB(22, 102, 98), Enum.Material.Slate, 0, true)
for _, pz in ipairs({ -238.5, -221.5 }) do
	makePart(posy, "TiangTerasPosy", Vector3.new(0.65, 9.4, 0.65), CFrame.new(-219.8, 5.45, pz), Color3.fromRGB(244, 248, 246), Enum.Material.Concrete, 0, true)
end
local pySign = makePart(posy, "PapanPosyandu", Vector3.new(13.5, 2.4, 0.3), CFrame.new(-219.5, 9.2, -230) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(32, 146, 136), Enum.Material.SmoothPlastic, 0, false)
addSign(pySign, Enum.NormalId.Front, "POSYANDU MELATI RW 02", "LAYANAN KESEHATAN BALITA & LANSIA", Color3.fromRGB(28, 132, 124), Color3.fromRGB(255, 255, 250))
posy.Parent = balaiArea
balaiArea.Parent = temp

-- Poskamling Gg. Melati at (-154, 0.22, +88) facing West onto Gg. Melati!
placeCached("Poskamling_GgMelati", temp, Vector3.new(-154, 0.20, 88), 90, 1.0, "Poskamling_GgMelati")

-- Parent all landmarks cleanly in one pass
for _, c in ipairs(temp:GetChildren()) do
	c.Parent = landmarksFolder
end
temp:Destroy()

local bpCount = 0
for _, d in ipairs(landmarksFolder:GetDescendants()) do
	if d:IsA("BasePart") then bpCount += 1 end
end
return string.format("STEP 4A DONE: 3 Landmark Districts built (Bank Kampung, Pasar Rakyat, Commercial Ring, Lapangan Tenis RW, Taman Jogging+Gazebo, Bulutangkis, Musholla+Wudhu, SD Negeri+Taman Bacaan, Balai Desa+Posyandu) -> %d BaseParts.", bpCount)
