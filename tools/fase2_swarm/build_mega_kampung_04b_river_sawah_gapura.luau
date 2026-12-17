-- build_mega_kampung_04b_river_sawah_gapura.luau
-- Fase 2 Mega-Kampung (760x760)
-- Langkah 4B: Lembah Sungai Lebar (X=+252, lebar 24, Z=-440..+440), 3 Jembatan Lengkung + BridgeWalkRamp,
-- Dermaga Pemancing Kayu (+238, 0.85, +12), Sawah Terasering 3 Tingkat (X=+276..+372, Z=-300..+300) + 3 Saung Petani,
-- serta 4 Gapura Kampung di 4 pintu masuk jalan raya utama.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")

local cache = ServerStorage:FindFirstChild("_MegaCache")
assert(cache, "ServerStorage._MegaCache tidak ditemukan!")

local env = Workspace.Map.Environment
local riverFolder = env:FindFirstChild("SungaiSawahDanGapura")
riverFolder:ClearAllChildren()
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

local temp = Instance.new("Folder")
temp.Name = "RiverSawahTemp"

-- =========================================================================
-- 1. LEMBAH SUNGAI LEBAR (X = +252, width 24 -> X=+240..+264, Z=-440..+440)
-- =========================================================================
local riverM = Instance.new("Model")
riverM.Name = "LembahSungaiKampung"
-- Stone riverbed (topY = 0.06, never y=0.00!)
makePart(riverM, "DasarSungai", Vector3.new(25.0, 0.24, 880), CFrame.new(252, -0.06, 0), Color3.fromRGB(78, 92, 82), Enum.Material.Slate, 0, true)
-- Clear tropical emerald-blue river water (topY = 0.30, non-collide so smooth feel; shallow so players can splash or cross bridges!)
makePart(riverM, "AirSungaiKampung", Vector3.new(23.6, 0.26, 880), CFrame.new(252, 0.17, 0), Color3.fromRGB(58, 148, 152), Enum.Material.Glass, 0.22, false)
-- Subtle foam ripples along river center
for z = -340, 340, 48 do
	makePart(riverM, "RiakSungai", Vector3.new(1.8, 0.04, 14.0), CFrame.new(252 + ((z % 96 == 0) and -3.5 or 3.5), 0.31, z), Color3.fromRGB(168, 224, 228), Enum.Material.SmoothPlastic, 0.45, false)
end
-- Stepped Stone River Embankments (TanggulBatuKali) on both banks (X=239.2 & X=264.8), split at the 3 bridge openings!
local bankSegs = { { -440, -198 }, { -182, -62 }, { -42, 42 }, { 62, 440 } }
for i, seg in ipairs(bankSegs) do
	local len = seg[2] - seg[1]
	local midZ = (seg[1] + seg[2]) * 0.5
	makePart(riverM, "TanggulBarat_" .. i, Vector3.new(2.2, 1.35, len), CFrame.new(239.2, 0.58, midZ), Color3.fromRGB(132, 126, 116), Enum.Material.Cobblestone, 0, true)
	makePart(riverM, "TanggulTimur_" .. i, Vector3.new(2.2, 1.35, len), CFrame.new(264.8, 0.58, midZ), Color3.fromRGB(132, 126, 116), Enum.Material.Cobblestone, 0, true)
	-- Grassy stepped riverbank lip behind embankments
	makePart(riverM, "BantaranBarat_" .. i, Vector3.new(6.0, 0.55, len), CFrame.new(235.2, 0.20, midZ), Color3.fromRGB(92, 144, 68), Enum.Material.Grass, 0, true)
	makePart(riverM, "BantaranTimur_" .. i, Vector3.new(6.0, 0.55, len), CFrame.new(268.8, 0.20, midZ), Color3.fromRGB(92, 144, 68), Enum.Material.Grass, 0, true)
end
-- Natural river boulders along embankments
for _, bp in ipairs({
	{ 240.8, 0.55, 86, 3.2 }, { 263.2, 0.55, 112, 3.6 }, { 241.0, 0.55, -24, 2.8 },
	{ 262.8, 0.55, -88, 3.8 }, { 241.2, 0.55, -148, 3.0 }, { 263.4, 0.55, 188, 4.0 },
}) do
	makePart(riverM, "BatuSungai", Vector3.new(bp[4], bp[4] * 0.62, bp[4] * 0.85), CFrame.new(bp[1], bp[2], bp[3]) * CFrame.Angles(0, math.rad(bp[3]), 0), Color3.fromRGB(122, 120, 114), Enum.Material.Rock, 0, true, Enum.PartType.Ball)
end
riverM.Parent = temp

-- =========================================================================
-- 2. 3 ARCHED BRIDGES (Z = +52, Z = -52, Z = -190) WITH SMOOTH WALK RAMPS
-- =========================================================================
local function buildBridge(name, zPos, bridgeWidth, peakY, scaleFactor)
	local m = Instance.new("Model")
	m.Name = name
	-- Visual arched bridge mesh scaled to span X=234..270 (36 studs wide!)
	local vis = placeCached("JembatanTemplate", m, Vector3.new(252, -0.35, zPos), 0, scaleFactor, "MeshJembatan")
	if vis then
		for _, d in ipairs(vis:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false -- collision handled by smooth invisible BridgeWalkRamp!
			end
		end
	end
	-- Stone bridge abutments at both ends (X=235.5 & X=268.5)
	makePart(m, "AbutmentBarat", Vector3.new(4.2, 1.4, bridgeWidth + 1.8), CFrame.new(235.2, 0.52, zPos), Color3.fromRGB(146, 138, 126), Enum.Material.Cobblestone, 0, true)
	makePart(m, "AbutmentTimur", Vector3.new(4.2, 1.4, bridgeWidth + 1.8), CFrame.new(268.8, 0.52, zPos), Color3.fromRGB(146, 138, 126), Enum.Material.Cobblestone, 0, true)

	-- Smooth invisible walkable BridgeWalkRamp (west rise, flat top deck, east descend)
	local riseAngle = math.atan2(peakY - 0.22, 12.0)
	local rampLen = math.sqrt((peakY - 0.22)^2 + 12.0^2)
	local midY = (peakY + 0.22) * 0.5 - 0.16
	makePart(m, "BridgeWalkRamp_W", Vector3.new(rampLen, 0.36, bridgeWidth), CFrame.new(241.5, midY, zPos) * CFrame.Angles(0, 0, riseAngle), Color3.fromRGB(180, 140, 96), Enum.Material.WoodPlanks, 1, true)
	makePart(m, "BridgeWalkRamp_Top", Vector3.new(9.5, 0.36, bridgeWidth), CFrame.new(252.0, peakY - 0.18, zPos), Color3.fromRGB(180, 140, 96), Enum.Material.WoodPlanks, 1, true)
	makePart(m, "BridgeWalkRamp_E", Vector3.new(rampLen, 0.36, bridgeWidth), CFrame.new(262.5, midY, zPos) * CFrame.Angles(0, 0, -riseAngle), Color3.fromRGB(180, 140, 96), Enum.Material.WoodPlanks, 1, true)
	-- Visible wooden deck planks layered neatly along the ramp so players & NPCs never float!
	makePart(m, "DekJembatan_W", Vector3.new(rampLen, 0.24, bridgeWidth - 0.6), CFrame.new(241.5, midY - 0.04, zPos) * CFrame.Angles(0, 0, riseAngle), Color3.fromRGB(134, 92, 54), Enum.Material.WoodPlanks, 0, false)
	makePart(m, "DekJembatan_Top", Vector3.new(9.5, 0.24, bridgeWidth - 0.6), CFrame.new(252.0, peakY - 0.22, zPos), Color3.fromRGB(134, 92, 54), Enum.Material.WoodPlanks, 0, false)
	makePart(m, "DekJembatan_E", Vector3.new(rampLen, 0.24, bridgeWidth - 0.6), CFrame.new(262.5, midY - 0.04, zPos) * CFrame.Angles(0, 0, -riseAngle), Color3.fromRGB(134, 92, 54), Enum.Material.WoodPlanks, 0, false)

	m.Parent = temp
end

buildBridge("JembatanSungaiUtara", 52, 13.0, 2.78, 1.38)
buildBridge("JembatanSungaiSelatan", -52, 13.0, 2.78, 1.38)
buildBridge("JembatanSungaiKampungSelatan", -190, 9.6, 2.58, 1.28)

-- =========================================================================
-- 3. DERMAGA PEMANCING KAYU at (+238, 0.85, +12) -> Pak Darto at (+239.2, 0.85, +12.0)!
-- =========================================================================
local pier = Instance.new("Model")
pier.Name = "DermagaPemancingKayu"
-- Access plank ramp from riverbank X=231 to pier deck X=234..243 (topY = 0.85!)
makePart(pier, "DekDermagaUtama", Vector3.new(10.5, 0.34, 11.0), CFrame.new(237.8, 0.68, 12.0), Color3.fromRGB(138, 94, 56), Enum.Material.WoodPlanks, 0, true)
makePart(pier, "TanggaDermaga", Vector3.new(3.2, 0.32, 6.0), CFrame.new(231.5, 0.42, 12.0) * CFrame.Angles(0, 0, math.rad(14)), Color3.fromRGB(138, 94, 56), Enum.Material.WoodPlanks, 0, true)
-- Pilings into riverbed
for _, px in ipairs({ 233.5, 238.0, 242.5 }) do
	for _, pz in ipairs({ 7.2, 16.8 }) do
		makePart(pier, "TiangDermaga", Vector3.new(0.65, 4.4, 0.65), CFrame.new(px, 1.4, pz), Color3.fromRGB(96, 66, 40), Enum.Material.Wood, 0, true)
	end
end
-- Side railings (leaving East edge X=242.5 open for fishing!)
makePart(pier, "RelDermagaUtara", Vector3.new(9.2, 0.22, 0.24), CFrame.new(238.0, 3.2, 16.8), Color3.fromRGB(148, 106, 64), Enum.Material.Wood, 0, true)
makePart(pier, "RelDermagaSelatan", Vector3.new(9.2, 0.22, 0.24), CFrame.new(238.0, 3.2, 7.2), Color3.fromRGB(148, 106, 64), Enum.Material.Wood, 0, true)
-- Fishing bait bucket, wooden stool & cooler box beside Pak Darto
makePart(pier, "BangkuPemancing", Vector3.new(1.5, 1.1, 1.5), CFrame.new(237.6, 1.4, 9.6), Color3.fromRGB(156, 112, 68), Enum.Material.Wood, 0, true)
makePart(pier, "EmberUmpan", Vector3.new(1.2, 1.1, 1.2), CFrame.new(239.4, 1.4, 14.5), Color3.fromRGB(48, 128, 178), Enum.Material.SmoothPlastic, 0, true, Enum.PartType.Cylinder).CFrame = CFrame.new(239.4, 1.4, 14.5) * CFrame.Angles(0, 0, math.rad(90))
makePart(pier, "KotakIkan", Vector3.new(2.2, 1.2, 1.6), CFrame.new(236.2, 1.45, 14.8), Color3.fromRGB(224, 72, 54), Enum.Material.SmoothPlastic, 0, true)
pier.Parent = temp

-- =========================================================================
-- 4. MULTI-TIER TERRACED SAWAH HILLSIDE (X=+276..+372, Z=-300..+300) + 3 SAUNG PETANI
-- =========================================================================
local sawah = Instance.new("Model")
sawah.Name = "SawahTeraseringKampung"

local TIERS = {
	{ x = 291, w = 28, y = 0.40, riceCol = Color3.fromRGB(112, 174, 58), waterCol = Color3.fromRGB(78, 118, 72) },
	{ x = 323, w = 30, y = 1.65, riceCol = Color3.fromRGB(134, 184, 54), waterCol = Color3.fromRGB(84, 122, 68) },
	{ x = 355, w = 30, y = 3.15, riceCol = Color3.fromRGB(178, 186, 62), waterCol = Color3.fromRGB(96, 124, 66) },
}

-- 4 big Z zones avoiding the 2 eastern boulevards (Z=40..64, Z=-64..-40) and southern footbridge lane (Z=-200..-180)
local SAWAH_Z_ZONES = {
	{ z1 = 72,   z2 = 288, rows = 4 },
	{ z1 = -34,  z2 = 34,  rows = 2 },
	{ z1 = -174, z2 = -70, rows = 2 },
	{ z1 = -294, z2 = -204, rows = 2 },
}

for zIdx, zone in ipairs(SAWAH_Z_ZONES) do
	local totalZ = zone.z2 - zone.z1
	local padLen = (totalZ - (zone.rows - 1) * 4) / zone.rows
	for r = 1, zone.rows do
		local cz = zone.z1 + (r - 0.5) * padLen + (r - 1) * 4
		for tIdx, tier in ipairs(TIERS) do
			-- Leave clear dry pad at Saung Utara (+295, +20) & Saung Selatan (+295, -120)
			local isSaungSlot = (tIdx == 1) and ((math.abs(cz - 17) < 22) or (math.abs(cz + 122) < 28))
			-- Earthen terrace foundation + retaining stone wall on West edge
			makePart(sawah, string.format("Teras_%d_%d_%d", zIdx, r, tIdx), Vector3.new(tier.w, tier.y + 0.5, padLen), CFrame.new(tier.x, (tier.y - 0.5) * 0.5, cz), Color3.fromRGB(116, 94, 66), Enum.Material.Ground, 0, true)
			if tIdx > 1 then
				makePart(sawah, "DindingTeras", Vector3.new(1.4, tier.y + 0.4, padLen + 1.0), CFrame.new(tier.x - tier.w * 0.5 - 0.5, tier.y * 0.5, cz), Color3.fromRGB(128, 122, 112), Enum.Material.Cobblestone, 0, true)
			end
			if not isSaungSlot then
				-- Olive-green paddy water layer (never reflective white!)
				makePart(sawah, "AirSawah", Vector3.new(tier.w - 3.0, 0.12, padLen - 3.0), CFrame.new(tier.x, tier.y + 0.04, cz), tier.waterCol, Enum.Material.SmoothPlastic, 0.15, false)
				-- Lush multi-row rice crop strips (efficient 3 strips per paddy -> looks rich at tiny part cost!)
				for strip = -1, 1 do
					makePart(sawah, "HamparanPadi", Vector3.new(tier.w - 5.5, 1.45, (padLen - 7.0) / 3.4), CFrame.new(tier.x, tier.y + 0.72, cz + strip * (padLen * 0.28)), tier.riceCol, Enum.Material.Grass, 0, false)
				end
			else
				-- Raised dry earthen yard for Saung Petani!
				makePart(sawah, "PelataranSaung", Vector3.new(tier.w - 1.5, 0.22, padLen - 2.0), CFrame.new(tier.x, tier.y + 0.06, cz), Color3.fromRGB(152, 126, 86), Enum.Material.Ground, 0, true)
			end
		end
	end
end

-- 3 SAUNG PETANI (Utara at (+296, +20), Selatan at (+296, -120), Teras Atas at (+324, +172))
-- With front wooden decks extending to X=+291 at topY=0.45..0.55 for Mang Ujang & Pak Karso!
local function placeSaungWithDeck(name, pos, deckY, yawDeg)
	local m = Instance.new("Model")
	m.Name = name
	makePart(m, "DekSaung", Vector3.new(14, 0.36, 13), CFrame.new(pos.X - 2.0, deckY - 0.18, pos.Z), Color3.fromRGB(142, 98, 56), Enum.Material.WoodPlanks, 0, true)
	placeCached("SaungTemplate", m, Vector3.new(pos.X + 1.5, deckY, pos.Z), yawDeg, 1.1, "SaungStruktur")
	m.Parent = sawah
end
placeSaungWithDeck("SaungPetani_Utara", Vector3.new(296, 0.45, 20), 0.45, -90)
placeSaungWithDeck("SaungPetani_Selatan", Vector3.new(296, 0.55, -120), 0.55, -90)
placeSaungWithDeck("SaungPetani_TerasAtas", Vector3.new(324, 1.75, 172), 1.75, -90)
sawah.Parent = temp

-- =========================================================================
-- 5. 4 GRAND GAPURA KAMPUNG AT ALL 4 CARDINAL BOULEVARD ENTRANCES
-- =========================================================================
placeCached("GapuraTemplate", temp, Vector3.new(0, 0.20, 358), 0, 1.08, "GapuraUtara")
placeCached("GapuraTemplate", temp, Vector3.new(0, 0.20, -358), 180, 1.08, "GapuraSelatan")
placeCached("GapuraTemplate", temp, Vector3.new(-358, 0.20, 52), 90, 1.02, "GapuraBarat")
placeCached("GapuraTemplate", temp, Vector3.new(358, 0.20, 52), -90, 1.02, "GapuraTimur")

for _, c in ipairs(temp:GetChildren()) do
	c.Parent = riverFolder
end
temp:Destroy()

local bpCount = 0
for _, d in ipairs(riverFolder:GetDescendants()) do
	if d:IsA("BasePart") then bpCount += 1 end
end
return string.format("STEP 4B DONE: Wide River (X=+252), 3 Arched Bridges+WalkRamps, Dermaga Pemancing (+238,+12), 3-Tier Terraced Sawah + 3 Saung Petani, and 4 Gapuras built (%d BaseParts).", bpCount)
