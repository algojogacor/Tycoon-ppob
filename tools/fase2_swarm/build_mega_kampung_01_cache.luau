-- build_mega_kampung_01_cache.luau
-- Fase 2 Mega-Kampung (760x760 + 1160x1160 Horizon)
-- Langkah 1: Backup & cache seluruh model kurasi dari Workspace.Map.Environment & Workspace.Plots.Plot_1
-- ke ServerStorage._MegaCache sebelum map lama dibersihkan.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")

local existing = ServerStorage:FindFirstChild("_MegaCache")
if existing then
	existing:Destroy()
end

local cache = Instance.new("Folder")
cache.Name = "_MegaCache"

local function sanitizeModel(inst: Instance)
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
			if d:IsA("BaseScript") then
				d.Disabled = true
			end
			d:Destroy()
		elseif d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
			d:Destroy()
		elseif d:IsA("Seat") or d:IsA("VehicleSeat") then
			d.Disabled = true
		elseif d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("Light") then
			d.Brightness = math.min(d.Brightness, 0.45)
			d.Range = math.min(d.Range, 18)
		end
	end
end

local cachedNames = {}
local function cacheClone(src: Instance?, targetName: string)
	if not src then
		table.insert(cachedNames, "MISSING:" .. targetName)
		return
	end
	local clone = src:Clone()
	clone.Name = targetName
	sanitizeModel(clone)
	clone.Parent = cache
	local bp = 0
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			bp += 1
		end
	end
	table.insert(cachedNames, string.format("OK:%s(%d)", targetName, bp))
end

local plots = Workspace:FindFirstChild("Plots")
local env = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Environment")

-- 1. Plot_1 Master Template (preserve exact interior props & anchors)
if plots then
	local p1 = plots:FindFirstChild("Plot_1")
	if p1 then
		local p1Clone = p1:Clone()
		p1Clone.Name = "Plot_1_Template"
		-- Strip any runtime scripts if any, keep anchors/prompts clean
		for _, d in ipairs(p1Clone:GetDescendants()) do
			if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		p1Clone.Parent = cache
		table.insert(cachedNames, "OK:Plot_1_Template")
	end
end

-- 2. Curated Landmarks
local lm = env and env:FindFirstChild("LandmarksKampung")
if lm then
	for _, name in ipairs({
		"WarungKopiBuTini",
		"PosRondaUtama_RT04",
		"WartegBahariKampung",
		"RukoFotocopyDanLaundry",
		"RukoPangkasDanKelontong",
		"RukoAgenGalonDanElpiji",
		"WarungTendaPenyetan",
		"MushollaAlIkhlas",
		"PaviliunBedugMusholla",
		"LapanganBulutangkisWarga",
		"GerobakBaksoLapangan",
		"BalaiWargaJoglo_RT04",
		"Poskamling_GgMelati",
		"GerobakMieAyamKampung",
		"GerobakGorenganSore",
		"AngkotParkir_Utara",
		"AngkotParkir_Barat",
		"BangkuKayuPanjang",
	}) do
		cacheClone(lm:FindFirstChild(name), name)
	end
end

-- 3. Curated Citizen Houses (all distinct types)
local rw = env and env:FindFirstChild("RumahWarga")
if rw then
	cacheClone(rw:FindFirstChild("RumahTingkat_PakRT"), "RumahTingkat_Template")
	cacheClone(rw:FindFirstChild("Kontrakan3Pintu_GgMasjid"), "Kontrakan3Pintu_Template")
	cacheClone(rw:FindFirstChild("RumahWarga_Masjid1"), "RumahCS_Type1")
	cacheClone(rw:FindFirstChild("RumahWarga_Masjid2"), "RumahCS_Type2")
	cacheClone(rw:FindFirstChild("RumahWarga_Kenanga2"), "RumahCS_Type3")
end

-- 4. Bridges, Gapura, Saung, Banana Trees
local ss = env and env:FindFirstChild("SungaiSawahDanGapura")
if ss then
	cacheClone(ss:FindFirstChild("GapuraMasuk_Utara"), "GapuraTemplate")
	cacheClone(ss:FindFirstChild("JembatanSungaiUtara"), "JembatanTemplate")
	cacheClone(ss:FindFirstChild("SaungPetaniSawah"), "SaungTemplate")
	cacheClone(ss:FindFirstChild("PohonPisang_1"), "PohonPisang_Template")
end

-- 5. Trees & Bushes (both hero 36-bp tree and ultra-light 2-bp tree!)
local ph = env and env:FindFirstChild("PepohonanKampung")
if ph then
	cacheClone(ph:FindFirstChild("PohonKampung_1"), "PohonHero_Template")
	cacheClone(ph:FindFirstChild("PohonKampung_5"), "PohonRingan_Template")
	cacheClone(ph:FindFirstChild("PohonKelapa_1"), "PohonKelapa_Template")
	cacheClone(ph:FindFirstChild("RumpunBambu_1"), "RumpunBambu_Template")
	cacheClone(ph:FindFirstChild("SemakBunga_1"), "SemakBunga_Template")
end

-- 6. Bundaran Props (Banyan, Benches, Pots, Trash)
local rg = env and env:FindFirstChild("RoadsAndGangs")
if rg then
	cacheClone(rg:FindFirstChild("PohonBeringinBundaran"), "BeringinTemplate")
	cacheClone(rg:FindFirstChild("BangkuBundaran1"), "BangkuTamanTemplate")
	cacheClone(rg:FindFirstChild("PotBundaran1"), "PotTamanTemplate")
	cacheClone(rg:FindFirstChild("TongSampahBundaran"), "TongSampahTemplate")
	cacheClone(rg:FindFirstChild("BungaBundaran1"), "BungaKecilTemplate")
end

-- 7. Tiang Listrik
local tk = env and env:FindFirstChild("TiangDanKabel")
if tk then
	cacheClone(tk:FindFirstChild("TiangListrik_1"), "TiangListrik_Template")
end

-- 8. Living Props
local pr = env and env:FindFirstChild("PropertiHidup")
if pr then
	cacheClone(pr:FindFirstChild("JemuranWarga_1"), "JemuranTemplate")
	cacheClone(pr:FindFirstChild("StokGasGalon_WarungTini"), "StokGasGalonTemplate")
	cacheClone(pr:FindFirstChild("MotorWargaKampung_1"), "MotorTemplate")
	cacheClone(pr:FindFirstChild("SepedaKeranjang_1"), "SepedaTemplate")
	cacheClone(pr:FindFirstChild("KucingKampung_1"), "KucingTemplate")
	cacheClone(pr:FindFirstChild("PenjahitTerasKontrakan"), "PenjahitTemplate")
	cacheClone(pr:FindFirstChild("GentongAirMusholla"), "GentongAirTemplate")
end

cache.Parent = ServerStorage

return string.format("CACHED %d templates into ServerStorage._MegaCache:\n%s", #cache:GetChildren(), table.concat(cachedNames, "\n"))
