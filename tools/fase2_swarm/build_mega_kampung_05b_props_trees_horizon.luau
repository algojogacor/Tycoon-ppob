-- build_mega_kampung_05b_props_trees_horizon.luau
-- Fase 2 Mega-Kampung (760x760 aktif + 1160x1160 sabuk cakrawala 3 lapis)
-- Langkah 5B: PropertiHidup (jemuran, gas melon/galon, motor, sepeda, kucing, kebun pekarangan),
-- PepohonanKampung (~198 pohon rindang, kelapa, pisang, bambu, semak bunga),
-- HorizonPerbukitan 3 lapis (radius 358..585 studs: pepohonan & rumah siluet + 2 cincin bukit & pegunungan tenggelam),
-- serta PerimeterBarriers tak terlihat di ±384.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")

local cache = ServerStorage:FindFirstChild("_MegaCache")
assert(cache, "ServerStorage._MegaCache tidak ditemukan!")

local env = Workspace.Map.Environment
local propFolder = env:FindFirstChild("PropertiHidup")
local treeFolder = env:FindFirstChild("PepohonanKampung")
local horizonFolder = env:FindFirstChild("HorizonPerbukitan")
local barrierFolder = env:FindFirstChild("PerimeterBarriers")
propFolder:ClearAllChildren()
treeFolder:ClearAllChildren()
horizonFolder:ClearAllChildren()
barrierFolder:ClearAllChildren()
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

-- =========================================================================
-- 1. PROPERTI HIDUP (Clotheslines, LPG/Galon, Scooters, Bicycles, Cats, Kebun)
-- =========================================================================
local propTemp = Instance.new("Folder")
propTemp.Name = "PropTemp"

-- 14 Jemuran Baju Warna-Warni
local jemuranSpots = {
	{ -116, 174, 15 }, { -146, 202, 85 }, { 116, 174, -20 }, { 148, 206, 75 },
	{ 192, 32, 90 }, { 192, -32, -85 }, { 116, -172, 12 }, { -116, -172, -18 },
	{ -62, 278, 5 }, { 62, 278, -10 }, { 62, -278, 8 }, { -62, -278, -12 },
	{ -304, 122, 90 }, { -304, -122, 88 },
}
for i, j in ipairs(jemuranSpots) do
	placeCached("JemuranTemplate", propTemp, Vector3.new(j[1], 0.22, j[2]), j[3], 1.0, "JemuranWarga_" .. i)
end

-- 10 Stok Gas Melon & Galon Air Biru
local gasSpots = {
	{ 54, 8, 0 }, { -50, 22, 90 }, { -102, 78, 0 }, { 76, 80, 180 },
	{ -80, 278, 0 }, { 80, 278, 180 }, { 80, -278, 0 }, { -80, -278, 180 },
	{ 196, 222, 90 }, { -306, 98, 90 },
}
for i, g in ipairs(gasSpots) do
	placeCached("StokGasGalonTemplate", propTemp, Vector3.new(g[1], 0.22, g[2]), g[3], 1.0, "StokGasGalon_" .. i)
end

-- 4 Extra Parked Scooters (in addition to 6 scooters on plots = 10 total!)
local motorSpots = {
	{ 46, 67, -25 }, { 100, 68, 35 }, { -50, 8, 115 }, { 54, -76, -140 },
}
for i, m in ipairs(motorSpots) do
	placeCached("MotorTemplate", propTemp, Vector3.new(m[1], 0.22, m[2]), m[3], 1.0, "MotorWargaKampung_" .. i)
end

-- 14 Basket Bicycles (1 bp each!)
local bikeSpots = {
	{ 56, 24, -40 }, { -52, -10, 80 }, { -198, 186, -70 }, { -198, -86, -110 },
	{ -198, -186, 45 }, { 196, 98, -80 }, { -204, 60, 15 }, { 286, 24, -60 },
	{ 286, -114, 120 }, { -120, 162, 20 }, { 120, 162, -30 }, { 120, -162, 160 },
	{ -120, -162, 145 }, { -306, 22, 85 },
}
for i, b in ipairs(bikeSpots) do
	placeCached("SepedaTemplate", propTemp, Vector3.new(b[1], 0.22, b[2]), b[3], 1.0, "SepedaKeranjang_" .. i)
end

-- 12 Sleeping Village Cats (1 bp each!)
local catSpots = {
	{ 56, 22, 30 }, { -54, 18, -45 }, { -202, 188, 15 }, { -202, -102, 80 },
	{ -202, -200, -30 }, { 78, 92, 60 }, { 290, 18, -20 }, { -126, 178, 100 },
	{ 126, 178, -90 }, { 126, -178, 45 }, { -126, -178, -60 }, { -308, 18, 25 },
}
for i, c in ipairs(catSpots) do
	placeCached("KucingTemplate", propTemp, Vector3.new(c[1], 0.24, c[2]), c[3], 1.0, "KucingKampung_" .. i)
end

-- Signature storytelling props
placeCached("PenjahitTemplate", propTemp, Vector3.new(-88, 0.24, 282), 0, 1.0, "PenjahitTerasKontrakan")
placeCached("GentongAirTemplate", propTemp, Vector3.new(-214, 0.32, 206), -45, 1.0, "GentongAirMusholla")

-- Street-corner Benches & Trash Cans along boulevards & districts
for i, sp in ipairs({
	{ 34, 65, 0 }, { 96, 65, 0 }, { -46, 65, 0 }, { -134, 65, 0 },
	{ 46, -65, 180 }, { -46, -65, 180 }, { -196, -148, 0 }, { -196, 148, 180 },
}) do
	placeCached("BangkuTamanTemplate", propTemp, Vector3.new(sp[1], 0.26, sp[2]), sp[3], 1.0, "BangkuJalan_" .. i)
	placeCached("TongSampahTemplate", propTemp, Vector3.new(sp[1] + 5.2, 0.26, sp[2]), 0, 1.0, "TongSampahJalan_" .. i)
end

-- West Pekarangan Kebun (Vegetable beds + bamboo garden fences filling NW/SW west lots!)
local function buildKebunPekarangan(name, cx, cz)
	local m = Instance.new("Model")
	m.Name = name
	for row = -1, 1 do
		makePart(m, "BedengTanah_" .. (row + 2), Vector3.new(22, 0.55, 5.2), CFrame.new(cx, 0.20, cz + row * 8.5), Color3.fromRGB(108, 78, 52), Enum.Material.Ground, 0, true)
		makePart(m, "TanamanSayur_" .. (row + 2), Vector3.new(20, 0.95, 3.8), CFrame.new(cx, 0.85, cz + row * 8.5), Color3.fromRGB(68, 154, 58), Enum.Material.Grass, 0, false)
	end
	makePart(m, "PagarBambuN", Vector3.new(26, 2.2, 0.24), CFrame.new(cx, 1.1, cz + 14), Color3.fromRGB(168, 142, 82), Enum.Material.WoodPlanks, 0, true)
	makePart(m, "PagarBambuS", Vector3.new(26, 2.2, 0.24), CFrame.new(cx, 1.1, cz - 14), Color3.fromRGB(168, 142, 82), Enum.Material.WoodPlanks, 0, true)
	m.Parent = propTemp
end
buildKebunPekarangan("KebunPekarangan_BaratUtara", -324, 240)
buildKebunPekarangan("KebunPekarangan_BaratTengah", -324, -64)
buildKebunPekarangan("KebunPekarangan_BaratSelatan", -324, -242)
buildKebunPekarangan("KebunPekarangan_TimurUtara", 206, 318)
buildKebunPekarangan("KebunPekarangan_TimurSelatan", 206, -318)

for _, c in ipairs(propTemp:GetChildren()) do
	c.Parent = propFolder
end
propTemp:Destroy()
task.wait()

-- =========================================================================
-- 2. PEPONONAN KAMPUNG (~198 LUSH TROPICAL TREES, PALMS, BANANAS, BAMBOO, FLOWERS)
-- =========================================================================
local treeTemp = Instance.new("Folder")
treeTemp.Name = "TreeTemp"

-- 4 Hero Lush Trees (36 bp each) at prime landmark focal corners
for i, hp in ipairs({
	{ 28, 86, 0.95 }, { -194, 212, 1.0 }, { -194, -172, 1.0 }, { -194, -70, 0.95 },
}) do
	placeCached("PohonHero_Template", treeTemp, Vector3.new(hp[1], 0.18, hp[2]), i * 65, hp[3], "PohonHero_" .. i)
end

-- 78 Lightweight Lush Canopy Trees (PohonRingan_Template = ONLY 2 bp each!!)
-- Filling every street corner, park edge, backyard, and outer district block!
local ringanSpots = {
	-- Alun-Alun outer corners & main boulevards
	{ -38, 36 }, { 38, 36 }, { -38, -36 }, { 38, -36 },
	{ -24, 118 }, { 24, 118 }, { -24, -118 }, { 24, -118 },
	{ -24, 232 }, { 24, 232 }, { -24, -232 }, { 24, -232 },
	{ -24, 336 }, { 24, 336 }, { -24, -336 }, { 24, -336 },
	-- Along JalanRaya_Utara & Selatan
	{ -86, 32 }, { -86, -32 }, { 88, 32 }, { 88, -32 },
	{ -154, 130 }, { -154, -130 }, { 154, 136 }, { 154, -136 },
	{ 192, 68 }, { 222, 68 }, { 192, -68 }, { 222, -68 },
	{ -192, 134 }, { -266, 134 }, { -266, 68 }, { -266, -18 },
	{ -266, -142 }, { -266, -252 }, { -266, 240 },
	-- Sports & West Quest Districts framing
	{ -192, 118 }, { -254, 124 }, { -194, -14 }, { -256, -24 },
	{ -272, 180 }, { -272, 214 }, { -272, -88 }, { -272, -196 },
	-- Mid-district backyards (between plots, gangs, and houses)
	{ -96, 132 }, { -28, 132 }, { 28, 132 }, { 96, 132 },
	{ -96, -132 }, { -28, -132 }, { 28, -132 }, { 96, -132 },
	{ -108, 228 }, { 108, 228 }, { -108, -228 }, { 108, -228 },
	{ -88, 334 }, { -164, 334 }, { -248, 334 }, { -328, 322 },
	{ 88, 334 }, { 164, 334 }, { 226, 334 },
	{ -88, -334 }, { -164, -334 }, { -248, -334 }, { -328, -322 },
	{ 88, -334 }, { 164, -334 }, { 226, -334 },
	-- Far West & Far East framing inside 760x760
	{ -352, 270 }, { -352, 165 }, { -352, 92 }, { -352, -10 },
	{ -352, -95 }, { -352, -180 }, { -352, -275 },
	{ 352, 316 }, { 352, -316 },
}
for i, sp in ipairs(ringanSpots) do
	local sc = 0.72 + ((i % 4) * 0.08)
	placeCached("PohonRingan_Template", treeTemp, Vector3.new(sp[1], 0.14, sp[2]), (i * 47) % 360, sc, "PohonKampung_" .. i)
end

-- 42 Tropical Coconut Palms (3 bp each!) lining the River Valley, Terraced Sawah & Village Yards
local palmSpots = {
	-- West bank of wide river (X = 232)
	{ 232, 305 }, { 232, 245 }, { 232, 185 }, { 232, 125 }, { 232, 82 },
	{ 232, -16 }, { 232, -82 }, { 232, -142 }, { 232, -235 }, { 232, -295 },
	-- East bank of wide river (X = 272)
	{ 272, 295 }, { 272, 225 }, { 272, 155 }, { 272, 88 }, { 272, 26 },
	{ 272, -22 }, { 272, -88 }, { 272, -155 }, { 272, -230 }, { 272, -295 },
	-- Scattered across Sawah hillside & terraces
	{ 306, 268 }, { 340, 220 }, { 366, 140 }, { 308, 72 }, { 342, 18 },
	{ 368, -28 }, { 308, -96 }, { 342, -152 }, { 366, -242 }, { 312, -286 },
	-- Village coconut accents (West & North/South kampung yards)
	{ -158, 228 }, { 158, 228 }, { -158, -228 }, { 158, -228 },
	{ -280, 156 }, { -280, -156 }, { -342, 138 }, { -342, -138 },
	{ -42, 326 }, { 42, 326 }, { -42, -326 }, { 42, -326 },
}
for i, cp in ipairs(palmSpots) do
	local sc = 0.92 + ((i % 3) * 0.14)
	placeCached("PohonKelapa_Template", treeTemp, Vector3.new(cp[1], 0.18, cp[2]), (i * 53) % 360, sc, "PohonKelapa_" .. i)
end

-- 22 Banana Tree Clumps (9 bp each) along riverbanks & west gardens
local bananaSpots = {
	{ 233, 212 }, { 233, 148 }, { 233, 28 }, { 233, -108 }, { 233, -212 }, { 233, -268 },
	{ 271, 256 }, { 271, 186 }, { 271, 118 }, { 271, -6 }, { 271, -124 }, { 271, -264 },
	{ -340, 252 }, { -340, 224 }, { -340, -52 }, { -340, -78 }, { -340, -230 }, { -340, -256 },
	{ 188, 308 }, { 220, 308 }, { 188, -308 }, { 220, -308 },
}
for i, bp in ipairs(bananaSpots) do
	placeCached("PohonPisang_Template", treeTemp, Vector3.new(bp[1], 0.18, bp[2]), (i * 61) % 360, 1.0, "PohonPisang_" .. i)
end

-- 16 Bamboo Clumps (12 bp each) framing riverbanks, sawah hillside & gapuras
local bambooSpots = {
	{ 234, 336 }, { 270, 336 }, { 234, -336 }, { 270, -336 },
	{ 368, 286 }, { 368, 196 }, { 368, 86 }, { 368, -86 }, { 368, -196 }, { 368, -286 },
	{ -24, 356 }, { 24, 356 }, { -24, -356 }, { 24, -356 },
	{ -356, 74 }, { -356, 30 },
}
for i, bm in ipairs(bambooSpots) do
	placeCached("RumpunBambu_Template", treeTemp, Vector3.new(bm[1], 0.18, bm[2]), (i * 39) % 360, 1.05, "RumpunBambu_" .. i)
end

-- 28 Flower Bushes (1 bp each!) brightening plazas, sports park, bank, school, musholla & intersections
local flowerSpots = {
	{ 34, 70 }, { 70, 70 }, { 76, 70 }, { 142, 70 },
	{ -46, 34 }, { 46, 34 }, { -46, -34 }, { 46, -34 },
	{ -198, 42 }, { -256, 42 }, { -198, -10 }, { -256, -10 },
	{ -196, 170 }, { -196, 220 }, { -196, -72 }, { -196, -124 },
	{ -196, -174 }, { -196, -242 }, { 190, 90 }, { 224, 90 },
	{ -22, 168 }, { 22, 168 }, { -22, -168 }, { 22, -168 },
	{ -22, 276 }, { 22, 276 }, { -22, -276 }, { 22, -276 },
}
for i, fl in ipairs(flowerSpots) do
	placeCached("SemakBunga_Template", treeTemp, Vector3.new(fl[1], 0.18, fl[2]), (i * 51) % 360, 0.58, "SemakBunga_" .. i)
end

for _, c in ipairs(treeTemp:GetChildren()) do
	c.Parent = treeFolder
end
treeTemp:Destroy()
task.wait()

-- =========================================================================
-- 3. 3-LAYER 360° HORIZON BELT (RADIUS 358..585 STUDS -> 1,160x1,160 WORLD!)
-- =========================================================================
local hTemp = Instance.new("Folder")
hTemp.Name = "HorizonTemp"

-- Layer 1A: 72 Dense Outer Belt Trees at radius 386..428 (PohonRingan_Template = 2 bp each!)
for i = 0, 71 do
	local a = math.rad(i * 5)
	local r = 392 + ((i % 3) * 14)
	local px = math.cos(a) * r
	local pz = math.sin(a) * r
	-- Keep road openings right at gapuras clean, place dense trees right behind at r=418
	if (math.abs(px) < 22 and math.abs(pz) > 340) or (math.abs(pz - 52) < 20 and math.abs(px) > 340) then
		r = 428
		px = math.cos(a) * r
		pz = math.sin(a) * r
	end
	local sc = 1.15 + ((i % 4) * 0.14)
	placeCached("PohonRingan_Template", hTemp, Vector3.new(px, -0.20, pz), (i * 37) % 360, sc, "PohonSabukLuar_" .. (i + 1))
end

-- Layer 1B: 24 Distant Outer Village Silhouette Houses (radius 398..435, 5 bp each!)
-- Gives authentic Bakso Simulator "village continues into foothills" horizon depth!
local silWalls = {
	Color3.fromRGB(242, 232, 206), Color3.fromRGB(224, 236, 218),
	Color3.fromRGB(244, 224, 198), Color3.fromRGB(220, 232, 240),
}
local silRoofs = {
	Color3.fromRGB(168, 72, 46), Color3.fromRGB(148, 64, 42),
	Color3.fromRGB(48, 108, 68), Color3.fromRGB(158, 86, 44),
}
for i = 0, 23 do
	local a = math.rad(i * 15 + 7.5)
	local r = 408 + ((i % 2) * 22)
	local px = math.cos(a) * r
	local pz = math.sin(a) * r
	-- Avoid placing silhouettes directly on top of the eastern river corridor X=240..265
	if not (px > 228 and px < 276) then
		local m = Instance.new("Model")
		m.Name = "RumahSiluetLuar_" .. (i + 1)
		local yaw = math.atan2(-px, -pz)
		local cf = CFrame.new(px, 0, pz) * CFrame.Angles(0, yaw, 0)
		local hgt = 11 + (i % 3) * 4.5
		local w = 24 + (i % 2) * 8
		local wCol = silWalls[(i % #silWalls) + 1]
		local rCol = silRoofs[(i % #silRoofs) + 1]
		makePart(m, "SilBody", Vector3.new(w, hgt, 18), cf * CFrame.new(0, hgt * 0.5 - 0.1, 0), wCol, Enum.Material.Concrete, 0, false)
		makePart(m, "SilRoof1", Vector3.new(w + 3.5, 1.4, 21), cf * CFrame.new(0, hgt + 0.6, 0), rCol, Enum.Material.Slate, 0, false)
		makePart(m, "SilRoof2", Vector3.new(w - 4, 3.2, 14), cf * CFrame.new(0, hgt + 2.8, 0), rCol, Enum.Material.Slate, 0, false)
		makePart(m, "SilWin1", Vector3.new(5.5, 3.2, 0.3), cf * CFrame.new(-w * 0.24, hgt * 0.55, -9.1), Color3.fromRGB(142, 174, 188), Enum.Material.Glass, 0.25, false)
		makePart(m, "SilWin2", Vector3.new(5.5, 3.2, 0.3), cf * CFrame.new(w * 0.24, hgt * 0.55, -9.1), Color3.fromRGB(142, 174, 188), Enum.Material.Glass, 0.25, false)
		m.Parent = hTemp
	end
end

-- Layer 2: 30 Inner Staggered Rolling Green Tropical Hills (radius 448..506, SUNK -18 studs!)
local innerHillCols = {
	Color3.fromRGB(82, 134, 64), Color3.fromRGB(74, 126, 62), Color3.fromRGB(92, 142, 68),
}
for i = 0, 29 do
	local a = math.rad(i * 12)
	local r = 468 + math.sin(i * 1.9) * 24
	local px = math.cos(a) * r
	local pz = math.sin(a) * r
	local h = 58 + ((i * 17) % 42)
	local diamX = 115 + ((i * 23) % 48)
	local diamZ = 105 + ((i * 19) % 42)
	local col = innerHillCols[(i % #innerHillCols) + 1]
	-- Stretched rounded hillside sphere sunk deeply below y=-0.08 so ZERO sky sliver ever shows underneath!
	local hill = makePart(hTemp, "BukitDalam_" .. (i + 1), Vector3.new(diamX, h * 2.0, diamZ), CFrame.new(px, -18, pz) * CFrame.Angles(0, a, 0), col, Enum.Material.Grass, 0, false, Enum.PartType.Ball)
	-- Note: Ball uses min(X,Y,Z) in Roblox! Use SpecialMesh Sphere on a Block so true non-uniform ellipsoidal rolling hills render organically!
	hill.Shape = Enum.PartType.Block
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = hill
end

-- Layer 3: 26 Grand Outer Misty Mountain Ridges (radius 532..585, SUNK -26 studs!)
local outerHillCols = {
	Color3.fromRGB(68, 114, 78), Color3.fromRGB(76, 122, 88), Color3.fromRGB(64, 108, 82),
}
for i = 0, 25 do
	local a = math.rad(i * (360 / 26) + 6)
	local r = 552 + math.cos(i * 2.3) * 28
	local px = math.cos(a) * r
	local pz = math.sin(a) * r
	local h = 112 + ((i * 29) % 74)
	local diamX = 168 + ((i * 31) % 66)
	local diamZ = 152 + ((i * 27) % 58)
	local col = outerHillCols[(i % #outerHillCols) + 1]
	local peak = makePart(hTemp, "GunungLuar_" .. (i + 1), Vector3.new(diamX, h * 2.0, diamZ), CFrame.new(px, -26, pz) * CFrame.Angles(0, a, 0), col, Enum.Material.Grass, 0, false)
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = peak
end

for _, c in ipairs(hTemp:GetChildren()) do
	c.Parent = horizonFolder
end
hTemp:Destroy()

-- =========================================================================
-- 4. INVISIBLE PERIMETER BARRIERS AT ±384 (Overlapping corners per roblox-map P16!)
-- =========================================================================
makePart(barrierFolder, "Barrier_North", Vector3.new(784, 64, 4), CFrame.new(0, 32, 384), Color3.fromRGB(255, 0, 0), Enum.Material.SmoothPlastic, 1, true)
makePart(barrierFolder, "Barrier_South", Vector3.new(784, 64, 4), CFrame.new(0, 32, -384), Color3.fromRGB(255, 0, 0), Enum.Material.SmoothPlastic, 1, true)
makePart(barrierFolder, "Barrier_East",  Vector3.new(4, 64, 784), CFrame.new(384, 32, 0), Color3.fromRGB(255, 0, 0), Enum.Material.SmoothPlastic, 1, true)
makePart(barrierFolder, "Barrier_West",  Vector3.new(4, 64, 784), CFrame.new(-384, 32, 0), Color3.fromRGB(255, 0, 0), Enum.Material.SmoothPlastic, 1, true)

local pC, tC, hC = 0, 0, 0
for _, d in ipairs(propFolder:GetDescendants()) do if d:IsA("BasePart") then pC += 1 end end
for _, d in ipairs(treeFolder:GetDescendants()) do if d:IsA("BasePart") then tC += 1 end end
for _, d in ipairs(horizonFolder:GetDescendants()) do if d:IsA("BasePart") then hC += 1 end end

local totalWS = 0
for _, d in ipairs(Workspace:GetDescendants()) do if d:IsA("BasePart") then totalWS += 1 end end

return string.format("STEP 5B DONE: PropertiHidup(%d bp) + PepohonanKampung(%d models, %d bp) + 3-Layer Horizon(%d bp) + 4 Barriers. TOTAL WORKSPACE BASEPARTS = %d!",
	pC, #treeFolder:GetChildren(), tC, hC, totalWS)
