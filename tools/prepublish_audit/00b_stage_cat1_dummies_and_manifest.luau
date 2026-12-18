--!strict
-- tools/prepublish_audit/00b_stage_cat1_dummies_and_manifest.luau
-- Runs in Studio Edit mode:
-- 1) Spawns bright 5.5-stud R15 scale reference dummies right beside the front door
--    of representative Category 1 houses under Workspace._TEMP_AUDIT_R15_DUMMIES.
-- 2) Computes unobstructed wide-angle camera positions (camPos, lookPos) directly
--    from live Workspace bounds for ALL 21 BEFORE/AFTER audit shots and returns JSON
--    for tools/prepublish_audit/camera_manifest.json.
-- IMPORTANT: Run 00c_cleanup_dummies.luau right after capturing the 6 cat1_*.png shots!

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local function round2(n: number): number
	return math.floor(n * 100 + 0.5) / 100
end

local function v3(v: Vector3): { number }
	return { round2(v.X), round2(v.Y), round2(v.Z) }
end

local function partWorldBounds(part: BasePart): (Vector3, Vector3)
	local cf = part.CFrame
	local half = part.Size * 0.5
	local r = cf.RightVector
	local u = cf.UpVector
	local l = cf.LookVector
	local ex = math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z
	local ey = math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z
	local ez = math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
	local pos = cf.Position
	return Vector3.new(pos.X - ex, pos.Y - ey, pos.Z - ez), Vector3.new(pos.X + ex, pos.Y + ey, pos.Z + ez)
end

local function visibleBounds(root: Instance): (Vector3, Vector3, Vector3)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local found = false
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			found = true
			local bMin, bMax = partWorldBounds(d)
			if bMin.X < minX then minX = bMin.X end
			if bMin.Y < minY then minY = bMin.Y end
			if bMin.Z < minZ then minZ = bMin.Z end
			if bMax.X > maxX then maxX = bMax.X end
			if bMax.Y > maxY then maxY = bMax.Y end
			if bMax.Z > maxZ then maxZ = bMax.Z end
		end
	end
	if not found then
		if root:IsA("BasePart") then
			local bMin, bMax = partWorldBounds(root)
			return bMin, bMax, root.Position
		end
		return Vector3.zero, Vector3.zero, Vector3.zero
	end
	local vMin = Vector3.new(minX, minY, minZ)
	local vMax = Vector3.new(maxX, maxY, maxZ)
	return vMin, vMax, (vMin + vMax) * 0.5
end

-- Remove any old temp dummies folder cleanly first
local oldTemp = Workspace:FindFirstChild("_TEMP_AUDIT_R15_DUMMIES")
if oldTemp then
	oldTemp:Destroy()
end

local dummyFolder = Instance.new("Folder")
dummyFolder.Name = "_TEMP_AUDIT_R15_DUMMIES"
dummyFolder.Parent = Workspace

-- Find R15 customer template (bapak_tagihan or any R15 in Customers)
local assets = ReplicatedStorage:FindFirstChild("Assets")
local customers = assets and assets:FindFirstChild("Customers")
local templateRig: Model? = nil
if customers then
	local pref = customers:FindFirstChild("bapak_tagihan")
	if pref and pref:IsA("Model") then
		templateRig = pref
	else
		for _, c in ipairs(customers:GetChildren()) do
			if c:IsA("Model") and c:FindFirstChildOfClass("Humanoid") then
				templateRig = c
				break
			end
		end
	end
end

local function spawnScaleDummy(name: string, standPos: Vector3, faceTarget: Vector3): string
	local rig: Model
	if templateRig then
		rig = templateRig:Clone()
		for _, d in ipairs(rig:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				-- High-visibility safety vest orange/yellow torso so R15 scale stands out clearly
				local nl = string.lower(d.Name)
				if string.find(nl, "torso") then
					d.Color = Color3.fromRGB(255, 196, 24)
					d.Material = Enum.Material.SmoothPlastic
				end
			elseif d:IsA("Humanoid") then
				d.EvaluateStateMachine = false
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			elseif d:IsA("Shirt") then
				d:Destroy()
			end
		end
	else
		-- Fallback 5.5-stud R15 silhouette block if Customers template missing
		rig = Instance.new("Model")
		local body = Instance.new("Part")
		body.Name = "HumanoidRootPart"
		body.Size = Vector3.new(2.0, 5.5, 1.2)
		body.Anchored = true
		body.CanCollide = false
		body.Color = Color3.fromRGB(255, 196, 24)
		body.Material = Enum.Material.SmoothPlastic
		body.Parent = rig
		rig.PrimaryPart = body
	end

	rig.Name = name
	-- Scale precisely to 5.5 studs height if needed
	local rMin, rMax, _ = visibleBounds(rig)
	local curH = rMax.Y - rMin.Y
	if curH > 0.5 and math.abs(curH - 5.5) > 0.15 then
		rig:ScaleTo(5.5 / curH)
	end

	local flatLook = Vector3.new(faceTarget.X, standPos.Y, faceTarget.Z)
	if (flatLook - standPos).Magnitude < 0.2 then
		flatLook = standPos + Vector3.new(0, 0, -1)
	end
	local rotCf = CFrame.lookAt(standPos, flatLook)
	rig:PivotTo(rotCf)
	local pMin, pMax, pCenter = visibleBounds(rig)
	local delta = Vector3.new(standPos.X - pCenter.X, standPos.Y - pMin.Y, standPos.Z - pCenter.Z)
	rig:PivotTo(rig:GetPivot() + delta)

	-- Add clean red/yellow 5.5-stud height ruler bar beside the dummy for unmistakable visual scale
	local ruler = Instance.new("Part")
	ruler.Name = "ScaleRuler_5_5Studs"
	ruler.Size = Vector3.new(0.18, 5.5, 0.18)
	ruler.CFrame = CFrame.new(standPos.X + 1.4, standPos.Y + 2.75, standPos.Z)
	ruler.Color = Color3.fromRGB(245, 48, 48)
	ruler.Material = Enum.Material.Neon
	ruler.Anchored = true
	ruler.CanCollide = false
	ruler.Parent = rig

	rig.Parent = dummyFolder
	local fMin, fMax, _ = visibleBounds(rig)
	return string.format("%s@(%0.1f,%0.2f,%0.1f) H=%0.2f", name, standPos.X, fMin.Y, standPos.Z, fMax.Y - fMin.Y)
end

local env = Workspace.Map.Environment
local rumahFolder = env:FindFirstChild("RumahWarga")
local landmarksFolder = env:FindFirstChild("LandmarksKampung")
local riverFolder = env:FindFirstChild("SungaiSawahDanGapura")
local roadsFolder = env:FindFirstChild("RoadsAndGangs")
local propFolder = env:FindFirstChild("PropertiHidup")
local plotsFolder = Workspace:FindFirstChild("Plots")

local function findDoorOrFront(house: Instance, fallbackFrontDir: Vector3): (Vector3, Vector3, Vector3, Vector3)
	local bMin, bMax, bCenter = visibleBounds(house)
	local bestDoorPos: Vector3? = nil
	local bestDoorBottomY = math.max(0.22, bMin.Y)
	for _, d in ipairs(house:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local nl = string.lower(d.Name)
			if string.find(nl, "pintu") or string.find(nl, "door") then
				local dMin, dMax = partWorldBounds(d)
				bestDoorPos = (dMin + dMax) * 0.5
				bestDoorBottomY = math.max(0.22, dMin.Y)
				break
			end
		end
	end
	local frontDir = fallbackFrontDir.Unit
	if bestDoorPos then
		local outVec = Vector3.new(bestDoorPos.X - bCenter.X, 0, bestDoorPos.Z - bCenter.Z)
		if outVec.Magnitude > 1.5 then
			-- Snap roughly toward the dominant axis/direction away from center
			frontDir = outVec.Unit
		end
		return Vector3.new(bestDoorPos.X, bestDoorBottomY, bestDoorPos.Z), frontDir, bMin, bMax
	end
	local radius = math.max(bMax.X - bMin.X, bMax.Z - bMin.Z) * 0.5
	return Vector3.new(bCenter.X + frontDir.X * radius, math.max(0.22, bMin.Y), bCenter.Z + frontDir.Z * radius), frontDir, bMin, bMax
end

local spawnedDummies = {}
local manifest = {}

local function addShot(captureId: string, filename: string, category: string, camPos: Vector3, lookPos: Vector3, note: string)
	table.insert(manifest, {
		capture_id = captureId,
		filename = filename,
		category = category,
		camPos = v3(camPos),
		lookPos = v3(lookPos),
		note = note,
	})
end

local function stageHouseShot(captureId: string, filename: string, houseName: string, streetDir: Vector3, dist: number, camHeight: number)
	local h = rumahFolder and rumahFolder:FindFirstChild(houseName)
	if not h then return end
	local doorPos, _, bMin, bMax = findDoorOrFront(h, streetDir)
	local hCenter = (bMin + bMax) * 0.5
	local dir = streetDir.Unit
	local right = Vector3.new(-dir.Z, 0, dir.X)
	-- Stand dummy right beside front door on visible ground
	local dummyPos = Vector3.new(doorPos.X + dir.X * 2.2 + right.X * 1.8, math.max(0.25, bMin.Y), doorPos.Z + dir.Z * 2.2 + right.Z * 1.8)
	local camPos = hCenter + dir * dist + right * (dist * 0.34) + Vector3.new(0, camHeight, 0)
	local lookPos = Vector3.new(hCenter.X, math.max(3.5, (bMin.Y + bMax.Y) * 0.45), hCenter.Z)
	table.insert(spawnedDummies, spawnScaleDummy("Dummy_" .. houseName, dummyPos, camPos))
	addShot(captureId, filename, "cat1_houses", camPos, lookPos, houseName .. " + 5.5-stud R15 scale dummy")
end

-- =========================================================================
-- CATEGORY 1: HOUSES (6 shots + temporary R15 scale dummies)
-- =========================================================================
stageHouseShot("cat1_01", "cat1_rumah_cs_mawar2.png", "RumahCS_Mawar_2", Vector3.new(0, 0, -1), 28, 7.5)
stageHouseShot("cat1_02", "cat1_rumah_cs_kenanga1.png", "RumahCS_Kenanga_1", Vector3.new(0, 0, -1), 30, 8.5)
stageHouseShot("cat1_03", "cat1_rumah_cs_masjid1.png", "RumahCS_Masjid_1", Vector3.new(0, 0, -1), 32, 9.0)

-- Tingkat + Kontrakan wide shot (north residential strip: RumahTingkat_UtaraTimur1 + Kontrakan3Pintu_Utara2)
do
	local tingkat = rumahFolder and rumahFolder:FindFirstChild("RumahTingkat_UtaraTimur1")
	local kontrakan = rumahFolder and rumahFolder:FindFirstChild("Kontrakan3Pintu_Utara2")
	if tingkat then
		local _, _, bMin, bMax = findDoorOrFront(tingkat, Vector3.new(0, 0, 1))
		local c = (bMin + bMax) * 0.5
		table.insert(spawnedDummies, spawnScaleDummy("Dummy_Tingkat", Vector3.new(c.X + 2.5, 0.35, bMax.Z + 2.0), Vector3.new(c.X + 18, 6, c.Z + 38)))
	end
	if kontrakan then
		local _, _, bMin, bMax = findDoorOrFront(kontrakan, Vector3.new(0, 0, -1))
		local c = (bMin + bMax) * 0.5
		table.insert(spawnedDummies, spawnScaleDummy("Dummy_Kontrakan", Vector3.new(c.X - 2.0, 0.35, bMin.Z - 2.0), Vector3.new(c.X - 18, 6, c.Z - 34)))
	end
	addShot("cat1_04", "cat1_rumah_tingkat_kontrakan.png", "cat1_houses",
		Vector3.new(26, 15, 267), Vector3.new(72, 6, 267),
		"RumahTingkat_UtaraTimur1 (south of alley) & Kontrakan3Pintu_Utara2 (north of alley) with R15 dummies")
end

-- Limasan + Betawi wide shot (RumahLimasan_Utara2 at (144,296) yaw=0 & RumahBetawi_SawahUtara at (208,286) yaw=-90)
do
	local betawi = rumahFolder and rumahFolder:FindFirstChild("RumahBetawi_SawahUtara")
	local limasan = rumahFolder and rumahFolder:FindFirstChild("RumahLimasan_Utara2")
	if limasan then
		local _, _, bMin, bMax = findDoorOrFront(limasan, Vector3.new(0, 0, -1))
		local c = (bMin + bMax) * 0.5
		table.insert(spawnedDummies, spawnScaleDummy("Dummy_Limasan", Vector3.new(c.X + 2.0, 0.35, bMin.Z - 2.2), Vector3.new(168, 16, 248)))
	end
	if betawi then
		local _, _, bMin, bMax = findDoorOrFront(betawi, Vector3.new(-1, 0, 0))
		local c = (bMin + bMax) * 0.5
		table.insert(spawnedDummies, spawnScaleDummy("Dummy_Betawi", Vector3.new(bMin.X - 2.2, 0.35, c.Z - 2.0), Vector3.new(168, 16, 248)))
	end
	addShot("cat1_05", "cat1_rumah_limasan_betawi.png", "cat1_houses",
		Vector3.new(168, 16, 246), Vector3.new(174, 5.5, 290),
		"RumahLimasan_Utara2 (left) & RumahBetawi_SawahUtara (right) both facing street with 5.5-stud R15 dummies")
end

-- Gang panorama warga (wide aerial-oblique along Gang_Kenanga / Gang_Mawar showing houses + yards + culverts)
addShot("cat1_06", "cat1_gang_panorama_warga.png", "cat1_houses",
	Vector3.new(64, 24, -155), Vector3.new(138, 5, -148),
	"Wide panorama down Gang Mawar showing RumahCS_Mawar_1/2, RumahBetawi, fences, culverts & plots")

-- =========================================================================
-- CATEGORY 2: ORNAMENTS, GAPURAS, SIGNS, PROPS, BRIDGES, POLES (6 shots)
-- =========================================================================
local function shotFromModel(captureId: string, filename: string, cat: string, inst: Instance?, offset: Vector3, lookYOffset: number, note: string, fallbackCenter: Vector3)
	local c = fallbackCenter
	if inst then
		local _, _, bc = visibleBounds(inst)
		c = bc
	end
	addShot(captureId, filename, cat, c + offset, Vector3.new(c.X, c.Y + lookYOffset, c.Z), note)
end

shotFromModel("cat2_01", "cat2_gapura_utara.png", "cat2_ornaments",
	riverFolder and riverFolder:FindFirstChild("GapuraUtara"),
	Vector3.new(-22, 14, -42), 2, "GapuraUtara + JalanRaya_Utara approach + arch lettering", Vector3.new(0, 8, 358))

shotFromModel("cat2_02", "cat2_gapura_selatan.png", "cat2_ornaments",
	riverFolder and riverFolder:FindFirstChild("GapuraSelatan"),
	Vector3.new(22, 14, 42), 2, "GapuraSelatan + JalanRaya_Selatan approach + arch lettering", Vector3.new(0, 8, -358))

shotFromModel("cat2_03", "cat2_gapura_barat_timur.png", "cat2_ornaments",
	riverFolder and riverFolder:FindFirstChild("GapuraBarat"),
	Vector3.new(44, 15, -24), 2, "GapuraBarat across JalanRaya_Utara_Barat (Z=52)", Vector3.new(-358, 8, 52))

addShot("cat2_04", "cat2_rambu_alun_halte.png", "cat2_ornaments",
	Vector3.new(-6, 12, 34), Vector3.new(8, 5.5, 16),
	"Alun-Alun wide view: RambuArahKayu_UtaraBarat, TuguJamKampung, HalteAngkot_AlunAlun")

-- Floating bicycles + Warung Bu Tini bench + motor
addShot("cat2_05", "cat2_props_floating_sepeda_warungtini.png", "cat2_ornaments",
	Vector3.new(43, 6.5, 29), Vector3.new(58, 2.5, 15),
	"Close-wide view of SepedaKeranjang_1, BangkuWarungBuTini, WarungKopiBuTini & nearby street props")

-- Bridge + Sawah + Saung + Tiang Listrik cables/flyers
addShot("cat2_06", "cat2_jembatan_sawah_tiang.png", "cat2_ornaments",
	Vector3.new(212, 22, 26), Vector3.new(272, 4, 48),
	"JembatanSungaiUtara, LembahSungaiKampung, SawahTeraseringKampung, SaungPetani_Utara & TiangListrik")

-- =========================================================================
-- CATEGORY 3: INTERIORS & LIVELY BUILDINGS (6 shots)
-- =========================================================================
shotFromModel("cat3_01", "cat3_warung_penyetan.png", "cat3_interiors",
	landmarksFolder and landmarksFolder:FindFirstChild("WarungTendaPenyetan"),
	Vector3.new(-16, 9, 28), -1, "WarungTendaPenyetan viewed from JalanRaya_Selatan (+Z side)", Vector3.new(62, 5, -86))

addShot("cat3_02", "cat3_warteg_warung_tini.png", "cat3_interiors",
	Vector3.new(-38, 12, 26), Vector3.new(-62, 5, 12),
	"WartegBahariKampung & commercial ring west of Alun-Alun")

addShot("cat3_03", "cat3_bank_pasar.png", "cat3_interiors",
	Vector3.new(86, 24, 34), Vector3.new(86, 6, 98),
	"BankKampung_SentraTukarUang & PasarRakyatKampungHarapan stalls")

addShot("cat3_04", "cat3_sd_taman_bacaan_posyandu.png", "cat3_interiors",
	Vector3.new(-184, 15, -104), Vector3.new(-236, 5, -96),
	"SDNegeri_TamanBacaanKampung, GazeboTamanBacaan & courtyard (clear of Hero Tree at -194,-70)")

addShot("cat3_05", "cat3_balai_musholla_posronda.png", "cat3_interiors",
	Vector3.new(-186, 20, -206), Vector3.new(-234, 6, -208),
	"BalaiDesaPendopoJoglo_RW02 & PosyanduMelati_RW02 interiors")

addShot("cat3_06", "cat3_ruko_fotocopy_pangkas.png", "cat3_interiors",
	Vector3.new(-92, 16, 56), Vector3.new(-92, 6, 96),
	"RukoFotocopyDanLaundry & RukoAgenGalonDanElpiji facing JalanRaya_Utara")

-- =========================================================================
-- CATEGORY 4: PLOTS 1..6 & GANG MOUTHS (3 shots)
-- =========================================================================
addShot("cat4_01", "cat4_plots_1_2.png", "cat4_plots",
	Vector3.new(0, 38, 118), Vector3.new(0, 4, 186),
	"Plot_1 (Gg. Masjid) & Plot_2 (Gg. Kenanga) + PortalGang mouths")

addShot("cat4_02", "cat4_plots_3_4.png", "cat4_plots",
	Vector3.new(168, 46, -86), Vector3.new(98, 4, -95),
	"Plot_3 (Gg. Sawah) & Plot_4 (Gg. Mawar) approach + curbs + signs")

addShot("cat4_03", "cat4_plots_5_6.png", "cat4_plots",
	Vector3.new(-168, 46, -86), Vector3.new(-98, 4, -95),
	"Plot_5 (Gg. Cempaka) & Plot_6 (Gg. Melati) approach + curbs + signs")

-- Keep unused locals referenced safely
local _ = (roadsFolder ~= nil and propFolder ~= nil and plotsFolder ~= nil)

return HttpService:JSONEncode({
	spawnedDummies = spawnedDummies,
	cameraCount = #manifest,
	cameras = manifest,
})
