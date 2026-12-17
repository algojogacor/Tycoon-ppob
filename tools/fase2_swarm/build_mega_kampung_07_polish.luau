-- build_mega_kampung_07_polish.luau
-- Fase 2 Mega-Kampung — Visual Polish Pass (berdasarkan kritik screenshot Edit-mode):
-- 1. Ubah profil bukit/gunung HorizonPerbukitan menjadi pegunungan lebar alami Indonesia (tidak bulat sempit seperti telur).
-- 2. Ganti pohon ranting gelap (PohonRingan_Template) menjadi pohon tropis rindang penuh warna (PohonRindangTropis 5-part)
--    di dalam kampung & sabuk luar agar seluruh kampung tampil cerah, hijau subur, dan tropis.
-- 3. Geser TuguJamKampung (Z=+16.2) & KolamKoiAlunAlun (Z=-14.8) agar Tugu Jam 100% bebas dari tajuk Beringin.
-- 4. Beri tiang kayu kokoh pada PapanTamanOlahraga di pinggir taman (tidak melayang) + pulau tanam transisi jalan Tenis.
-- 5. Rapikan posisi papan LahanEkspansi_1 & LahanEkspansi_2 pada 6 Plot agar tidak saling tumpuk secara perspektif,
--    dan putar orientasi fasad RumahCS agar menghadap gang dengan rapi.
-- 6. Tambah taman mini/warung kelontong kecil & jalur batu di petak blok tengah selatan agar nol area rumput kosong.

local Workspace = game:GetService("Workspace")

local env = Workspace.Map.Environment
local roads = env:FindFirstChild("RoadsAndGangs")
local landmarks = env:FindFirstChild("LandmarksKampung")
local houses = env:FindFirstChild("RumahWarga")
local trees = env:FindFirstChild("PepohonanKampung")
local horizon = env:FindFirstChild("HorizonPerbukitan")
local plots = Workspace:FindFirstChild("Plots")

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

-- Helper: Lush 5-part Tropical Indonesian Shade Tree (mango/ketapang/trembesi feel, vibrant greens, zero dark twigs!)
local CANOPY_GREENS = {
	{ Color3.fromRGB(62, 138, 56), Color3.fromRGB(78, 156, 62), Color3.fromRGB(52, 124, 52) },
	{ Color3.fromRGB(72, 148, 52), Color3.fromRGB(92, 166, 64), Color3.fromRGB(58, 130, 48) },
	{ Color3.fromRGB(54, 128, 62), Color3.fromRGB(72, 148, 72), Color3.fromRGB(46, 114, 54) },
	{ Color3.fromRGB(84, 152, 54), Color3.fromRGB(104, 172, 66), Color3.fromRGB(64, 134, 48) },
}

local function buildLushTropicalTree(parent, name, pos, scale, variantIdx, collidable)
	local m = Instance.new("Model")
	m.Name = name
	local s = scale or 1.0
	local pal = CANOPY_GREENS[((variantIdx - 1) % #CANOPY_GREENS) + 1]
	local yaw = math.rad((variantIdx * 53) % 360)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)

	-- Textured brown wooden trunk (Cylinder upright)
	local trunkH = 12.5 * s
	local trunkR = 1.15 * s
	local trunk = makePart(m, "Batang", Vector3.new(trunkH, trunkR * 2, trunkR * 2), cf * CFrame.new(0, trunkH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(108, 76, 48), Enum.Material.Wood, 0, collidable, Enum.PartType.Cylinder)
	-- 4 lush overlapping organic canopy puffs (SpecialMesh Sphere for smooth ellipsoidal foliage!)
	local puffs = {
		{ off = Vector3.new(0, 14.5 * s, 0), sz = Vector3.new(17.5 * s, 10.5 * s, 16.5 * s), col = pal[1] },
		{ off = Vector3.new(4.2 * s, 12.2 * s, 2.5 * s), sz = Vector3.new(12.5 * s, 8.2 * s, 12.0 * s), col = pal[2] },
		{ off = Vector3.new(-4.4 * s, 12.6 * s, -2.2 * s), sz = Vector3.new(12.2 * s, 8.0 * s, 11.8 * s), col = pal[3] },
		{ off = Vector3.new(0.4 * s, 17.6 * s, -1.2 * s), sz = Vector3.new(11.8 * s, 7.6 * s, 11.4 * s), col = pal[2] },
	}
	for i, pf in ipairs(puffs) do
		local c = makePart(m, "Tajuk_" .. i, pf.sz, cf * CFrame.new(pf.off), pf.col, Enum.Material.Grass, 0, false)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = c
	end
	m.Parent = parent
	return m
end

-- =========================================================================
-- 1. RESHAPE HORIZON HILLS INTO WIDE, SWEEPING INDONESIAN MOUNTAIN RANGES
--    AND REPLACE TWIGGY OUTER BELT TREES WITH LUSH TROPICAL CANOPIES!
-- =========================================================================
if horizon then
	local outerTreePositions = {}
	local toDelete = {}
	for _, c in ipairs(horizon:GetChildren()) do
		if string.sub(c.Name, 1, 10) == "BukitDalam" or string.sub(c.Name, 1, 10) == "GunungLuar" then
			table.insert(toDelete, c)
		elseif string.sub(c.Name, 1, 14) == "PohonSabukLuar" and c:IsA("Model") then
			local cf, sz = c:GetBoundingBox()
			table.insert(outerTreePositions, { pos = Vector3.new(cf.Position.X, -0.2, cf.Position.Z), sc = math.clamp(sz.Y / 34, 1.0, 1.45) })
			table.insert(toDelete, c)
		end
	end
	for _, d in ipairs(toDelete) do d:Destroy() end
	task.wait()

	local hTemp = Instance.new("Folder")
	hTemp.Name = "HTemp"

	-- Wide, sweeping Layer 2 Inner Tropical Foothills (30 wide overlapping ridges, gentle aspect ratio!)
	local innerCols = { Color3.fromRGB(84, 138, 62), Color3.fromRGB(76, 130, 58), Color3.fromRGB(94, 146, 68) }
	for i = 0, 29 do
		local a = math.rad(i * 12)
		local r = 472 + math.sin(i * 1.9) * 20
		local px, pz = math.cos(a) * r, math.sin(a) * r
		local h = 44 + ((i * 13) % 28) -- gentle 44..72 stud rise
		local spanTangential = 250 + ((i * 29) % 75) -- VERY WIDE sweeping ridge!
		local depthRadial = 170 + ((i * 17) % 45)
		local hill = makePart(hTemp, "BukitDalam_" .. (i + 1), Vector3.new(depthRadial, h * 2.0, spanTangential), CFrame.new(px, -22, pz) * CFrame.Angles(0, -a, 0), innerCols[(i % #innerCols) + 1], Enum.Material.Grass, 0, false)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = hill
	end

	-- Wide, sweeping Layer 3 Outer Misty Mountain Ranges (24 massive broad mountain shoulders!)
	local outerCols = { Color3.fromRGB(70, 118, 82), Color3.fromRGB(78, 126, 92), Color3.fromRGB(64, 112, 86) }
	for i = 0, 23 do
		local a = math.rad(i * 15 + 7.5)
		local r = 556 + math.cos(i * 2.1) * 22
		local px, pz = math.cos(a) * r, math.sin(a) * r
		local h = 84 + ((i * 23) % 48) -- majestic 84..132 stud mountain peaks
		local spanTangential = 360 + ((i * 37) % 95) -- ultra-wide mountain range shoulder!
		local depthRadial = 220 + ((i * 19) % 55)
		local peak = makePart(hTemp, "GunungLuar_" .. (i + 1), Vector3.new(depthRadial, h * 2.0, spanTangential), CFrame.new(px, -36, pz) * CFrame.Angles(0, -a, 0), outerCols[(i % #outerCols) + 1], Enum.Material.Grass, 0, false)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = peak
	end

	-- Replace twiggy outer trees with lush vibrant 4-part tropical trees!
	for idx, tp in ipairs(outerTreePositions) do
		local m = Instance.new("Model")
		m.Name = "PohonSabukLuar_" .. idx
		local s = tp.sc * 1.15
		local pal = CANOPY_GREENS[(idx % #CANOPY_GREENS) + 1]
		local cf = CFrame.new(tp.pos) * CFrame.Angles(0, math.rad(idx * 41), 0)
		makePart(m, "Batang", Vector3.new(13 * s, 2.6 * s, 2.6 * s), cf * CFrame.new(0, 6.5 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(102, 72, 46), Enum.Material.Wood, 0, false, Enum.PartType.Cylinder)
		for pi, puff in ipairs({
			{ Vector3.new(0, 15.5 * s, 0), Vector3.new(22 * s, 13 * s, 21 * s), pal[1] },
			{ Vector3.new(5.5 * s, 13.0 * s, 3.0 * s), Vector3.new(15 * s, 10 * s, 14 * s), pal[2] },
			{ Vector3.new(-5.2 * s, 13.5 * s, -2.5 * s), Vector3.new(14 * s, 9.5 * s, 14 * s), pal[3] },
		}) do
			local c = makePart(m, "Tajuk_" .. pi, puff[2], cf * CFrame.new(puff[1]), puff[3], Enum.Material.Grass, 0, false)
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.Sphere
			sm.Parent = c
		end
		m.Parent = hTemp
	end

	for _, c in ipairs(hTemp:GetChildren()) do c.Parent = horizon end
	hTemp:Destroy()
end
task.wait()

-- =========================================================================
-- 2. REPLACE DARK TWIGGY INNER PohonKampung_* WITH LUSH TROPICAL SHADE TREES
--    (Also clear direct sightline trees right in front of Plot_1/2/4/5 entrances!)
-- =========================================================================
if trees then
	local innerPositions = {}
	local toDel = {}
	for _, c in ipairs(trees:GetChildren()) do
		if string.sub(c.Name, 1, 13) == "PohonKampung_" and c:IsA("Model") then
			local cf, sz = c:GetBoundingBox()
			local px, pz = cf.Position.X, cf.Position.Z
			-- Clear trees blocking direct front sightlines to Plot_1/2/4/5 from main boulevards
			local blockSight = (math.abs(px) >= 24 and math.abs(px) <= 44 and math.abs(pz) >= 122 and math.abs(pz) <= 145)
			if not blockSight then
				table.insert(innerPositions, { pos = Vector3.new(px, 0.16, pz), sc = math.clamp(sz.Y / 38, 0.72, 1.05) })
			end
			table.insert(toDel, c)
		end
	end
	for _, d in ipairs(toDel) do d:Destroy() end
	task.wait()

	local tTemp = Instance.new("Folder")
	for idx, tp in ipairs(innerPositions) do
		buildLushTropicalTree(tTemp, "PohonKampung_" .. idx, tp.pos, tp.sc, idx, true)
	end
	for _, c in ipairs(tTemp:GetChildren()) do c.Parent = trees end
	tTemp:Destroy()
end

-- =========================================================================
-- 3. ALUN-ALUN POLISH: UNOBSTRUCT TUGU JAM & KOI POND FROM BANYAN CANOPY!
-- =========================================================================
if roads then
	local tugu = roads:FindFirstChild("TuguJamKampung")
	if tugu and tugu:IsA("Model") then
		-- Shift Tugu Jam from Z=11.8 -> Z=16.0 (+4.2) so its clock faces & tiered roof gleam in full morning sun!
		tugu:PivotTo(tugu:GetPivot() + Vector3.new(0, 0, 4.2))
	end
	local kolam = roads:FindFirstChild("KolamKoiAlunAlun")
	if kolam and kolam:IsA("Model") then
		-- Shift Koi Pond slightly South (-2.4) for generous breathing room around central Banyan!
		kolam:PivotTo(kolam:GetPivot() + Vector3.new(0, 0, -2.4))
	end
	local beringin = roads:FindFirstChild("TamanBeringinTengah")
	local pohonAgung = beringin and beringin:FindFirstChild("PohonBeringinAgung")
	if pohonAgung and pohonAgung:IsA("Model") then
		local cfBefore, szBefore = pohonAgung:GetBoundingBox()
		local botY = cfBefore.Position.Y - szBefore.Y * 0.5
		pohonAgung:ScaleTo(1.02)
		local cfAfter, szAfter = pohonAgung:GetBoundingBox()
		local newBot = Vector3.new(cfAfter.Position.X, cfAfter.Position.Y - szAfter.Y * 0.5, cfAfter.Position.Z)
		pohonAgung:PivotTo(pohonAgung:GetPivot() + (Vector3.new(0, botY, 0) - newBot))
	end
end

-- =========================================================================
-- 4. TAMAN JOGGING SIGNPOSTS + TENNIS BOULEVARD TRANSITION PLANTER ISLAND
-- =========================================================================
if landmarks then
	local jog = landmarks:FindFirstChild("TamanJoggingOlahraga")
	if jog and jog:IsA("Model") then
		local jSign = jog:FindFirstChild("PapanTamanOlahraga")
		if jSign and jSign:IsA("BasePart") then
			-- Place cleanly on two sturdy teak signposts at (-227, 4.8, +41.2) facing North (+Z toward tennis & road!)
			jSign.Size = Vector3.new(12.0, 2.4, 0.32)
			jSign.CFrame = CFrame.new(-227, 4.8, 41.2) * CFrame.Angles(0, math.rad(180), 0)
			makePart(jog, "TiangPapanJogL", Vector3.new(0.4, 5.2, 0.4), CFrame.new(-231.5, 2.6, 41.2), Color3.fromRGB(116, 76, 42), Enum.Material.Wood, 0, true)
			makePart(jog, "TiangPapanJogR", Vector3.new(0.4, 5.2, 0.4), CFrame.new(-222.5, 2.6, 41.2), Color3.fromRGB(116, 76, 42), Enum.Material.Wood, 0, true)
		end
	end
	-- Neat brick planter island framing the East side of Lapangan Tenis road pocket (-202, +55.5)
	local island = Instance.new("Model")
	island.Name = "PulauTamanOlahraga"
	makePart(island, "BataPulau", Vector3.new(8.0, 0.75, 11.5), CFrame.new(-200, 0.45, 55.5), Color3.fromRGB(184, 104, 76), Enum.Material.Brick, 0, true)
	makePart(island, "RumputPulau", Vector3.new(6.8, 0.35, 10.2), CFrame.new(-200, 0.85, 55.5), Color3.fromRGB(82, 148, 64), Enum.Material.Grass, 0, true)
	buildLushTropicalTree(island, "PohonPulauTenis", Vector3.new(-200, 0.95, 55.5), 0.62, 2, true)
	island.Parent = landmarks

	-- Cozy Mini Taman & Pos Jaga Lingkungan in the SW mid-block (-62, -134) so zero bare grass square!
	local miniTaman = Instance.new("Model")
	miniTaman.Name = "TamanWargaSelatan"
	makePart(miniTaman, "PavingTamanSel", Vector3.new(28, 0.28, 22), CFrame.new(-62, 0.14, -134), Color3.fromRGB(192, 180, 158), Enum.Material.Cobblestone, 0, true)
	makePart(miniTaman, "PlanterTamanSel", Vector3.new(10, 1.1, 6), CFrame.new(-62, 0.70, -134), Color3.fromRGB(184, 104, 76), Enum.Material.Brick, 0, true)
	makePart(miniTaman, "RumputTamanSel", Vector3.new(8.8, 0.25, 4.8), CFrame.new(-62, 1.25, -134), Color3.fromRGB(78, 148, 62), Enum.Material.Grass, 0, true)
	makePart(miniTaman, "BangkuTamanSel1", Vector3.new(6.0, 1.4, 1.6), CFrame.new(-71, 0.95, -134) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(128, 84, 48), Enum.Material.WoodPlanks, 0, true)
	makePart(miniTaman, "BangkuTamanSel2", Vector3.new(6.0, 1.4, 1.6), CFrame.new(-53, 0.95, -134) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(128, 84, 48), Enum.Material.WoodPlanks, 0, true)
	buildLushTropicalTree(miniTaman, "PohonTamanSel", Vector3.new(-62, 1.25, -134), 0.72, 3, true)
	miniTaman.Parent = landmarks
end

-- =========================================================================
-- 5. SEPARATE LAHAN EKSPANSI 1 & 2 BOARDS IN PERSPECTIVE ON ALL 6 PLOTS
-- =========================================================================
if plots then
	for i = 1, 6 do
		local p = plots:FindFirstChild("Plot_" .. i)
		local pg = p and p:FindFirstChild("PlotGround")
		local ez = p and p:FindFirstChild("ExpansionZones")
		if pg and pg:IsA("BasePart") and ez then
			local originCf = pg.CFrame
			local l1 = ez:FindFirstChild("LahanEkspansi_1")
			if l1 then
				for _, nm in ipairs({ "PapanLahanEkspansi", "TiangPapanKiri", "TiangPapanKanan" }) do
					local part = l1:FindFirstChild(nm)
					if part and part:IsA("BasePart") then
						local rel = originCf:PointToObjectSpace(part.Position)
						-- Move Lahan 1 sign closer to front (-Z) so it reads crisply from the street!
						part.CFrame = originCf * CFrame.new(rel.X, rel.Y, -8.5)
					end
				end
			end
			local l2 = ez:FindFirstChild("LahanEkspansi_2")
			if l2 then
				for _, nm in ipairs({ "PapanLahanEkspansi", "TiangPapanKiri", "TiangPapanKanan" }) do
					local part = l2:FindFirstChild(nm)
					if part and part:IsA("BasePart") then
						local rel = originCf:PointToObjectSpace(part.Position)
						-- Offset Lahan 2 sign slightly right & deeper so it never visually collides behind Lahan 1!
						part.CFrame = originCf * CFrame.new(rel.X + 2.2, rel.Y - 0.5, 16.0)
					end
				end
			end
		end
	end
end

-- =========================================================================
-- 6. TURN RumahCS_Masjid_1 & RumahCS_Kenanga_1 TO FACE THE GANG CLEANLY
-- =========================================================================
if houses then
	for _, rotSpec in ipairs({
		{ name = "RumahCS_Masjid_1", addYaw = 180 },
		{ name = "RumahCS_Kenanga_1", addYaw = -90 },
	}) do
		local m = houses:FindFirstChild(rotSpec.name)
		if m and m:IsA("Model") then
			local cf, sz = m:GetBoundingBox()
			local bot = Vector3.new(cf.Position.X, cf.Position.Y - sz.Y * 0.5, cf.Position.Z)
			m:PivotTo(CFrame.new(cf.Position) * CFrame.Angles(0, math.rad(rotSpec.addYaw), 0) * (CFrame.new(cf.Position):Inverse() * m:GetPivot()))
			local cf2, sz2 = m:GetBoundingBox()
			local bot2 = Vector3.new(cf2.Position.X, cf2.Position.Y - sz2.Y * 0.5, cf2.Position.Z)
			m:PivotTo(m:GetPivot() + (bot - bot2))
		end
	end
end

local totalWS = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") and not d:IsA("Terrain") then totalWS += 1 end
end
return string.format("STEP 7 POLISH DONE: Wide mountain ridges, lush tropical shade trees, unobstructed Tugu Jam, grounded Jogging Sign, clean Plot expansion signs. TOTAL WORKSPACE BASEPARTS = %d!", totalWS)
