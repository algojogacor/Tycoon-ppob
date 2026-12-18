--!strict
-- tools/prepublish_audit/fix_03_p2.luau (Chunk 2/4 of fix_03_lively_interiors.luau, stateless Edit-mode safe)
-- Stages slice [26450..52882] into ServerStorage._AuditStage_03.

local ServerStorage = game:GetService("ServerStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")

local STAGE_NAME = "_AuditStage_03"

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
local written = writeSlice(mod, 26450, [======[
	mkDeco(parent, "KalengKerupuk", V(0.95, 1.35, 0.95), cf * CF(0, 0.675, 0), col or COL_BLUE, M.Metal)
	mkDeco(parent, "KacaKerupuk", V(0.72, 0.72, 0.08), cf * CF(0, 0.72, -0.46), C3(246, 232, 186), M.Glass, 0.25)
	mkCyl(parent, "TutupKerupuk", 0.36, 0.16, cf * CF(0, 1.42, 0), C3(218, 224, 228), M.Metal)
end

local function mkThermos(parent: Instance, pos: Vector3, col: Color3?)
	local cf = CF(pos)
	mkCyl(parent, "Termos", 0.28, 1.15, cf * CF(0, 0.575, 0), col or COL_RED, M.SmoothPlastic)
	mkCyl(parent, "TutupTermos", 0.24, 0.20, cf * CF(0, 1.24, 0), C3(248, 246, 238), M.SmoothPlastic)
	mkCyl(parent, "Cangkir1", 0.16, 0.36, cf * CF(0.55, 0.18, 0.15), C3(246, 242, 232), M.SmoothPlastic)
	mkCyl(parent, "Cangkir2", 0.16, 0.36, cf * CF(0.52, 0.18, -0.35), C3(72, 154, 118), M.SmoothPlastic)
end

local function mkLPG(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "GasMelon", 0.46, 1.05, cf * CF(0, 0.58, 0), COL_LPG, M.Metal)
	mkCyl(parent, "KerahGas", 0.30, 0.26, cf * CF(0, 1.20, 0), COL_LPG, M.Metal)
	mkCyl(parent, "KatupGas", 0.10, 0.22, cf * CF(0, 1.32, 0), COL_GOLD, M.Metal)
end

local function mkGalon(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "Galon19L", 0.48, 1.38, cf * CF(0, 0.69, 0), COL_GALON, M.Glass, 0.24)
	mkCyl(parent, "TutupGalon", 0.20, 0.28, cf * CF(0, 1.50, 0), C3(242, 248, 252), M.SmoothPlastic)
end

local function mkPot(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "Pot", 0.62, 1.15, cf * CF(0, 0.575, 0), COL_TERRA, M.Concrete)
	local lf = mkDeco(parent, "DaunPot", V(1.85, 1.75, 1.85), cf * CF(0, 1.85, 0), C3(58, 138, 62), M.Grass)
	Instance.new("SpecialMesh", lf).MeshType = Enum.MeshType.Sphere
end

local function mkBasket(parent: Instance, pos: Vector3, col: Color3, r: number)
	local cf = CF(pos)
	mkCyl(parent, "Bakul", 0.95, 0.72, cf * CF(0, 0.36, 0), COL_BAMBOO, M.WoodPlanks)
	for i, off in ipairs({ V(-0.34, 0.80, -0.22), V(0.32, 0.80, -0.20), V(-0.28, 0.80, 0.30), V(0.30, 0.80, 0.28), V(0, 1.04, 0.02) }) do
		mkDeco(parent, "Buah_" .. i, V(r, r * 0.88, r), cf * CF(off), col, M.SmoothPlastic, 0, Enum.PartType.Ball)
	end
end

local function mkSack(parent: Instance, pos: Vector3, yaw: number, strip: Color3?)
	local cf = CF(pos) * ANG(0, rad(yaw), 0)
	mkDeco(parent, "Karung", V(1.85, 1.15, 1.35), cf * CF(0, 0.575, 0), C3(224, 210, 178), M.Fabric)
	mkDeco(parent, "StripKarung", V(1.88, 0.24, 1.38), cf * CF(0, 0.62, 0), strip or COL_RED, M.Fabric)
end

local function mkScale(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "TaliTimbangan", 0.04, 1.6, cf * CF(0, 0.8, 0), COL_IRON, M.Metal)
	mkCyl(parent, "DialTimbangan", 0.38, 0.16, cf * ANG(rad(90), 0, 0), C3(246, 244, 232), M.Metal)
	mkCyl(parent, "BakiTimbangan", 0.55, 0.10, cf * CF(0, -1.05, 0), C3(196, 200, 206), M.Metal)
end

local function mkChess(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkDeco(parent, "PapanCatur", V(1.55, 0.08, 1.55), cf * CF(0, 0.04, 0), C3(240, 232, 212), M.Wood)
	for ix = -1, 1 do
		for iz = -1, 1 do
			if (ix + iz) % 2 == 0 then mkDeco(parent, "Petak", V(0.42, 0.02, 0.42), cf * CF(ix * 0.44, 0.09, iz * 0.44), C3(48, 42, 38), M.SmoothPlastic) end
		end
	end
	for _, px in ipairs({ -0.45, 0, 0.45 }) do
		mkCyl(parent, "BidakP", 0.08, 0.24, cf * CF(px, 0.21, -0.44), C3(248, 244, 234), M.SmoothPlastic)
		mkCyl(parent, "BidakH", 0.08, 0.24, cf * CF(px, 0.21, 0.44), C3(36, 38, 42), M.SmoothPlastic)
	end
end

local function mkKentongan(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "TaliKentongan", 0.04, 0.9, cf * CF(0, 1.35, 0), C3(92, 66, 38), M.Fabric)
	mkCyl(parent, "BambuKentongan", 0.30, 1.85, cf, COL_BAMBOO, M.Wood)
	mkDeco(parent, "Celah", V(0.14, 1.25, 0.14), cf * CF(0, 0, -0.26), C3(48, 34, 20), M.Wood)
	mkCyl(parent, "Pemukul", 0.09, 0.95, cf * CF(0.46, -0.15, 0) * ANG(0, 0, rad(22)), COL_TEAK, M.Wood)
end

local function mkBookshelf(parent: Instance, cf: CFrame, w: number, h: number)
	local m = Instance.new("Model"); m.Name = "RakBuku"
	mkPart(m, "Back", V(w, h, 0.18), cf * CF(0, h * 0.5, 0.55), COL_TEAK, M.WoodPlanks, 0, true)
	mkPart(m, "SideL", V(0.22, h, 1.25), cf * CF(-w * 0.5 + 0.11, h * 0.5, 0), COL_TEAK, M.WoodPlanks, 0, true)
	mkPart(m, "SideR", V(0.22, h, 1.25), cf * CF(w * 0.5 - 0.11, h * 0.5, 0), COL_TEAK, M.WoodPlanks, 0, true)
	local cols = { C3(214, 62, 54), C3(48, 128, 194), C3(238, 184, 42), C3(54, 158, 92), C3(168, 86, 178), C3(236, 124, 42) }
	for lv = 0, 3 do
		local sy = 0.25 + lv * ((h - 0.45) / 3)
		mkDeco(m, "Rak_" .. lv, V(w - 0.2, 0.16, 1.20), cf * CF(0, sy, 0), COL_WOOD, M.WoodPlanks)
		if lv < 3 then
			local n = math.max(4, math.floor((w - 0.6) / 0.52))
			for bi = 1, n do
				local bx = -w * 0.5 + 0.46 + (bi - 1) * ((w - 0.92) / math.max(1, n - 1))
				local bh = 0.78 + ((bi + lv) % 3) * 0.14
				mkDeco(m, "Buku", V(0.32, bh, 0.76), cf * CF(bx, sy + 0.08 + bh * 0.5, 0.05), cols[((bi + lv * 2) % #cols) + 1], M.SmoothPlastic)
			end
		end
	end
	m.Parent = parent
end

-- =========================================================================
-- 1. WARUNG TENDA PENYETAN & PECEL LELE CAK BUDI (66, -86)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_WarungPenyetan"; zf.Parent = root
	local cx, cz, py = 66.0, -86.0, 0.22

	-- Concrete pad + walkway to JalanRaya_Selatan sidewalk (100% clear of MotorWargaKampung_4 at 54, -76!)
	mkPart(zf, "AlasWarungPenyetan", V(24.0, 0.30, 16.5), CF(66.5, py - 0.15, -85.75), COL_CONC, M.Concrete, 0, true)
	mkDeco(zf, "ListAlas", V(24.4, 0.16, 16.9), CF(66.5, py - 0.18, -85.75), C3(168, 156, 138), M.Cobblestone)
	mkPart(zf, "JalurMasukWarung", V(9.6, 0.28, 12.0), CF(66.0, py - 0.14, -71.8), C3(186, 174, 152), M.Cobblestone, 0, true)

	local warung = landmarks and landmarks:FindFirstChild("WarungTendaPenyetan")
	if warung and warung:IsA("Model") then
		for _, d in ipairs(warung:GetDescendants()) do
			if d:IsA("Decal") or d:IsA("Texture") then
				d:Destroy() -- removes old blocking banner decal cleanly!
			elseif d:IsA("BasePart") then
				d.Anchored = true
				if d.Color.R > 0.80 and d.Color.G > 0.80 and d.Color.B > 0.80 then
					d.Color, d.Material = C3(246, 234, 198), M.Fabric
				end
			end
		end
		local bMin, bMax = modelBounds(warung)
		local sp = bMax - bMin
		if not warung:GetAttribute("Audit03_Oriented") or sp.Z > sp.X then
			rotModelY(warung, if sp.Z > sp.X then 90 else 0, Vector2.new(cx, cz), py)
			warung:SetAttribute("Audit03_Oriented", true)
			table.insert(stats.oriented, "WarungTendaPenyetan(+90deg->+Z)")
		end
	end

	-- High Fascia Spanduk along open +Z North eave
	local spanduk = mkDeco(zf, "SpandukWarungCakBudi", V(19.6, 1.95, 0.18), faceCF(V(cx, 8.65, -80.05), V(0, 0, 1)), COL_RED, M.Fabric)
	addSign(spanduk, Enum.NormalId.Front, "WARUNG PENYETAN & PECEL LELE CAK BUDI", "LELE GORENG • AYAM PENYET • TAHU TEMPE • SAMBAL TERASI SEGAR", COL_RED, C3(255, 248, 196), C3(255, 232, 118), COL_YELLOW)
	addSign(spanduk, Enum.NormalId.Back, "SELAMAT MENIKMATI — CAK BUDI", "SAMBAL DADAKAN • LALAPAN SEGAR • BUKA TIAP HARI", COL_RED, C3(255, 248, 196), C3(255, 232, 118), COL_YELLOW)

	-- Colorful Food Menu Board on back canvas wall
	local menu = mkDeco(zf, "PapanMenuPenyetan", V(6.8, 3.4, 0.16), faceCF(V(62.2, 5.5, -90.55), V(0, 0, 1)), C3(252, 244, 206), M.SmoothPlastic)
	addSign(menu, Enum.NormalId.Front, "MENU CAK BUDI\nPECEL LELE 15K • AYAM PENYET 18K", "TAHU TEMPE 8K • NASI UDUK 5K • ES TEH 4K", C3(246, 202, 46), C3(142, 28, 22), C3(34, 48, 36), COL_RED)

	-- Glass Etalase Food Showcase displaying fried catfish, chicken, tofu, tempeh & fresh lalapan
	local eCf = CF(62.2, py, -82.2)
	mkPart(zf, "BaseEtalase", V(4.8, 2.7, 2.2), eCf * CF(0, 1.35, 0), COL_TEAK, M.WoodPlanks, 0, true)
	mkDeco(zf, "KacaEtalase", V(4.7, 2.2, 2.0), eCf * CF(0, 3.80, 0), C3(214, 240, 248), M.Glass, 0.62)
	mkDeco(zf, "AtapEtalase", V(4.9, 0.14, 2.2), eCf * CF(0, 4.92, 0), C3(204, 208, 214), M.Metal)
	mkDeco(zf, "RakEtalase", V(4.5, 0.10, 1.8), eCf * CF(0, 3.75, 0), C3(224, 232, 236), M.Glass, 0.35)
	mkDeco(zf, "NampanAyam", V(1.9, 0.12, 1.4), eCf * CF(-1.15, 2.78, 0), C3(214, 218, 222), M.Metal)
	mkDeco(zf, "NampanLele", V(1.9, 0.12, 1.4), eCf * CF(1.15, 2.78, 0), C3(214, 218, 222), M.Metal)
	for i = -1, 1 do
		mkDeco(zf, "Ayam_" .. i, V(0.48, 0.32, 0.62), eCf * CF(-1.15 + i * 0.55, 2.98, 0) * ANG(0, rad(i * 18), 0), C3(196, 118, 38), M.SmoothPlastic, 0, Enum.PartType.Ball)
		mkDeco(zf, "Lele_" .. i, V(0.28, 0.22, 1.05), eCf * CF(1.15 + i * 0.52, 2.94, 0) * ANG(0, rad(i * 8), 0), C3(132, 82, 34), M.SmoothPlastic)
	end
	mkDeco(zf, "NampanTahu", V(1.9, 0.10, 1.4), eCf * CF(-1.15, 3.85, 0), C3(220, 224, 228), M.Metal)
	mkDeco(zf, "Tahu", V(0.68, 0.34, 0.68), eCf * CF(-1.55, 4.06, 0.12), C3(246, 212, 74), M.SmoothPlastic)
	mkDeco(zf, "Tempe", V(0.76, 0.32, 0.68), eCf * CF(-0.72, 4.05, -0.08), C3(192, 136, 62), M.SmoothPlastic)
	mkDeco(zf, "NampanLalapan", V(1.9, 0.10, 1.4), eCf * CF(1.15, 3.85, 0), C3(220, 224, 228), M.Metal)
	mkDeco(zf, "Kol", V(0.64, 0.42, 0.64), eCf * CF(0.72, 4.08, 0.15), C3(198, 232, 152), M.Grass, 0, Enum.PartType.Ball)
	mkDeco(zf, "KemangiTimun", V(0.74, 0.32, 0.68), eCf * CF(1.48, 4.04, 0.08), C3(58, 166, 66), M.Grass)
	mkDeco(zf, "Tomat", V(0.32, 0.28, 0.32), eCf * CF(1.18, 4.04, -0.36), C3(224, 48, 38), M.SmoothPlastic, 0, Enum.PartType.Ball)
	local eLbl = mkDeco(zf, "LabelEtalase", V(3.8, 0.72, 0.10), faceCF(V(62.2, 2.0, -81.05), V(0, 0, 1)), COL_YELLOW, M.SmoothPlastic)
	addSign(eLbl, Enum.NormalId.Front, "LELE • AYAM • TAHU • TEMPE • LALAPAN", nil, COL_YELLOW, C3(134, 26, 20))

	-- Sizzling Wok + 2-Burner Gas Stove + Green 3kg LPG + Stone Cobek Sambal
	mkTable(zf, "MejaKompor", V(59.0, py, -85.2), 3.6, 2.6, 2.3, C3(178, 182, 188), true)
	mkDeco(zf, "KomporGas", V(2.6, 0.38, 1.5), CF(59.0, py + 2.79, -85.2), C3(64, 68, 74), M.Metal)
	mkCyl(zf, "Wajan", 0.92, 0.42, CF(58.5, py + 3.16, -85.2), COL_IRON, M.Metal)
	mkCyl(zf, "Minyak", 0.80, 0.10, CF(58.5, py + 3.36, -85.2), C3(242, 186, 44), M.Glass, 0.2)
	mkDeco(zf, "LeleWajan", V(0.24, 0.16, 0.96), CF(58.5, py + 3.44, -85.2) * ANG(0, rad(28), 0), C3(168, 102, 34), M.SmoothPlastic)
	mkLPG(zf, V(58.6, py, -85.2))
	mkTable(zf, "MejaCobek", V(61.9, py, -85.4), 2.1, 2.5, 2.0, COL_WOOD, true)
	mkCyl(zf, "CobekBatu", 0.68, 0.32, CF(61.9, py + 2.66, -85.4), COL_STONE, M.Slate)
	mkCyl(zf, "SambalTerasi", 0.50, 0.08, CF(61.9, py + 2.83, -85.4), C3(204, 42, 28), M.SmoothPlastic)
	mkCyl(zf, "Ulekan", 0.14, 0.72, CF(62.18, py + 2.94, -85.25) * ANG(rad(62), 0, rad(25)), COL_STONE, M.Slate)
	mkKerupuk(zf, V(63.4, py, -85.6), COL_BLUE)

	-- 3 Long Eating Tables + Colorful Plastic Stools + Lesehan Woven Mat (`Tikar`)
	local tCol = C3(238, 224, 192)
	mkTable(zf, "MejaMakan_1", V(67.2, py, -83.2), 4.6, 2.5, 2.3, tCol, true)
	mkMeal(zf, V(66.4, py + 2.5, -83.0), true); mkMeal(zf, V(68.2, py + 2.5, -83.4), false)
	mkStool(zf, V(66.2, py, -81.5), COL_RED); mkStool(zf, V(68.2, py, -81.5), COL_BLUE)
	mkStool(zf, V(66.2, py, -84.9), COL_GREEN); mkStool(zf, V(68.2, py, -84.9), COL_RED)

	mkTable(zf, "MejaMakan_2", V(72.6, py, -83.2), 4.2, 2.5, 2.3, tCol, true)
	mkMeal(zf, V(72.0, py + 2.5, -83.2), true); mkMeal(zf, V(73.6, py + 2.5, -83.2), false)
	mkStool(zf, V(71.8, py, -81.5), COL_BLUE); mkStool(zf, V(73.5, py, -81.5), COL_GREEN); mkStool(zf, V(72.6, py, -84.9), COL_RED)

	mkTable(zf, "MejaMakan_3", V(72.6, py, -78.8), 4.2, 2.5, 2.2, tCol, true)
	mkMeal(zf, V(72.6, py + 2.5, -78.8), true)
	mkStool(zf, V(71.6, py, -77.3), COL_GREEN); mkStool(zf, V(73.6, py, -77.3), COL_RED)

	mkDeco(zf, "TikarLesehan", V(8.2, 0.06, 3.8), CF(69.6, py + 0.03, -88.5), COL_PANDAN, M.Fabric)
	mkDeco(zf, "LisTikar", V(8.3, 0.04, 0.24), CF(69.6, py + 0.05, -86.65), COL_RED, M.Fabric)
	mkTable(zf, "MejaLesehan", V(69.6, py + 0.06, -88.0), 4.4, 1.15, 1.8, COL_WOOD, false)
	mkMeal(zf, V(68.8, py + 1.21, -88.0), true); mkMeal(zf, V(70.5, py + 1.21, -88.0), false)

	-- 3 Warm Hanging Yellow Bulbs (Brightness = 0.40 <= 0.45)
	for i, bx in ipairs({ 60.5, 66.0, 71.5 }) do addBulb(zf, "LampuWarung_" .. i, V(bx, 7.6, -84.2), 1.4, C3(255, 212, 132), 0.40, 16, COL_YELLOW) end

	-- Cak Budi grilling at wok + 4 warga ordering / eating / lesehan!
	addNpc(zf, "CakBudi_Penyetan", "bapak_tagihan", V(59.0, py, -87.4), V(59.0, py, -83.0), "cook_wok", SK_T, C3(246, 244, 236), C3(48, 52, 60), { apron = COL_RED, headband = COL_YELLOW, prop = "spatula" })
	addNpc(zf, "PembeliPenyetan_Pesan", "karyawan_qris", V(62.2, py, -79.4), V(62.2, py, -83.5), "point_order", SK_L, C3(54, 146, 204), C3(52, 58, 70))
	addNpc(zf, "PembeliPenyetan_Makan1", "ibu_token", V(66.2, py + 1.46, -81.5), V(66.2, py + 1.46, -84.0), "sit_eat", SK_W, C3(224, 118, 138), C3(54, 46, 56), { longSleeve = true, hijab = C3(242, 186, 198) })
	addNpc(zf, "PembeliPenyetan_Makan2", "warga_ronda", V(72.6, py + 1.46, -84.9), V(72.6, py + 1.46, -82.0), "sit_eat", SK_D, C3(64, 156, 98), C3(62, 54, 46))
	addNpc(zf, "PembeliPenyetan_Lesehan", "bocil_topup", V(69.6, py + 0.08, -89.4), V(69.6, py + 0.08, -86.0), "sit_lesehan", SK_W, C3(244, 168, 48), C3(48, 72, 116))
	stats.zones += 1
end

-- =========================================================================
-- 2. BANK KAMPUNG HARAPAN INTERIOR (34..70, 83..113, floor topY=0.65)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_BankKampung"; zf.Parent = root
	local bank = landmarks and landmarks:FindFirstChild("BankKampung_SentraTukarUang")
	if bank then
		for _, gn in ipairs({ "KacaBankKiri", "KacaBankKanan", "PintuKacaBank" }) do
			local g = bank:FindFirstChild(gn)
			if g and g:IsA("BasePart") then g.Transparency = 0.56 end
		end
	end

	local fy = 0.65
	mkDeco(zf, "KarpetBank", V(7.4, 0.05, 4.4), CF(52.0, fy + 0.025, 86.2), COL_EMERALD, M.Fabric)
	mkDeco(zf, "LisKarpet", V(7.6, 0.04, 4.6), CF(52.0, fy + 0.02, 86.2), COL_GOLD, M.Fabric)

	for i, ts in ipairs({
		{ x = 41.5, t = "TELLER 1", s = "SETOR & TARIK TUNAI" },
		{ x = 52.0, t = "TELLER 2", s = "TUKAR UANG RECEH" },
		{ x = 62.5, t = "CUSTOMER SERVICE", s = "BUKA REKENING WARGA" },
	}) do
		local d = CF(ts.x, fy, 102.5)
		mkPart(zf, "MejaTeller_" .. i, V(7.6, 3.1, 2.6), d * CF(0, 1.55, 0), COL_EMERALD, M.WoodPlanks, 0, true)
		mkPart(zf, "TopTeller_" .. i, V(8.0, 0.24, 3.0), d * CF(0, 3.22, 0), COL_CREAM, M.Marble, 0, true)
		mkDeco(zf, "KacaTeller_" .. i, V(6.8, 2.2, 0.10), d * CF(0, 4.44, -1.15), C3(204, 236, 246), M.Glass, 0.52)
		mkDeco(zf, "Monitor_" .. i, V(1.5, 1.15, 0.16), d * CF(-1.4, 4.05, 0.35), C3(38, 44, 52), M.SmoothPlastic)
		mkDeco(zf, "Layar_" .. i, V(1.32, 0.94, 0.06), d * CF(-1.4, 4.05, 0.25), C3(118, 214, 172), M.SmoothPlastic)
		mkDeco(zf, "HitungUang_" .. i, V(1.0, 0.72, 0.85), d * CF(1.8, 3.70, 0.1), C3(228, 230, 234), M.Metal)
		local plq = mkDeco(zf, "PlakatTeller_" .. i, V(4.8, 1.05, 0.14), faceCF(V(ts.x, fy + 6.15, 101.4), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
		addSign(plq, Enum.NormalId.Front, ts.t, ts.s, COL_EMERALD, C3(255, 250, 224), COL_GOLD, COL_GOLD)
	end

	for i, sx in ipairs({ 44.5, 49.5, 54.5, 59.5 }) do
		mkCyl(zf, "TiangAntre_" .. i, 0.10, 2.8, CF(sx, fy + 1.45, 96.0), COL_GOLD, M.Metal)
		mkCyl(zf, "AlasAntre_" .. i, 0.42, 0.14, CF(sx, fy + 0.07, 96.0), COL_GOLD, M.Metal)
	end
	mkDeco(zf, "TaliAntreL", V(5.0, 0.12, 0.12), CF(47.0, fy + 2.45, 96.0), COL_EMERALD, M.Fabric)
	mkDeco(zf, "TaliAntreR", V(5.0, 0.12, 0.12), CF(57.0, fy + 2.45, 96.0), COL_EMERALD, M.Fabric)

	-- West Waiting Sofa + Coffee Table (visible through KacaBankKiri)
	local sCf = CF(41.2, fy, 92.2)
	mkPart(zf, "SofaBank", V(6.2, 1.35, 2.4), sCf * CF(0, 0.675, 0), COL_EMERALD, M.Fabric, 0, true)
	mkDeco(zf, "SofaBack", V(6.2, 1.85, 0.65), sCf * CF(0, 1.95, 0.92), C3(28, 134, 84), M.Fabric)
	mkDeco(zf, "SofaArmL", V(0.55, 1.85, 2.4), sCf * CF(-2.85, 1.15, 0), COL_TEAK, M.Wood)
	mkDeco(zf, "SofaArmR", V(0.55, 1.85, 2.4), sCf * CF(2.85, 1.15, 0), COL_TEAK, M.Wood)
	mkTable(zf, "MejaTungguBank", V(41.2, fy, 88.8), 3.6, 1.5, 1.8, COL_WOOD, false)
	mkDeco(zf, "BrosurBank", V(0.85, 0.08, 0.62), CF(40.6, fy + 1.54, 88.8) * ANG(0, rad(15), 0), COL_GOLD, M.SmoothPlastic)
	mkPot(zf, V(36.8, fy, 85.8)); mkPot(zf, V(67.2, fy, 85.8))

	-- East Customer Writing Desk & Queue Kiosk (visible through KacaBankKanan)
	mkTable(zf, "MejaSlipBank", V(62.8, fy, 89.2), 4.8, 3.0, 2.0, COL_CREAM, true)
	mkDeco(zf, "SlipSetor", V(1.1, 0.14, 0.8), CF(62.0, fy + 3.07, 89.2), C3(252, 250, 240), M.SmoothPlastic)
	mkPart(zf, "MesinAntrean", V(1.8, 4.6, 1.4), CF(58.4, fy + 2.3, 86.4), COL_EMERALD, M.Metal, 0, true)
	local qS = mkDeco(zf, "LayarAntrean", V(1.3, 1.1, 0.10), faceCF(V(58.4, fy + 3.5, 85.66), V(0, 0, -1)), C3(238, 248, 242), M.SmoothPlastic)
	addSign(qS, Enum.NormalId.Front, "NOMOR ANTREAN", "TEKAN TOMBOL", COL_EMERALD, C3(255, 252, 232), COL_GOLD)

	local bBan = mkDeco(zf, "SpandukDindingBank", V(20.0, 3.8, 0.18), faceCF(V(52.0, fy + 9.2, 111.75), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
	addSign(bBan, Enum.NormalId.Front, "BANK KAMPUNG HARAPAN", "AMAN • TERPERCAYA • MELAYANI KAS & TABUNGAN WARGA", COL_EMERALD, C3(255, 250, 224), COL_GOLD, COL_GOLD)
	local rBrd = mkDeco(zf, "PapanInfoBank", V(7.4, 3.2, 0.16), faceCF(V(35.3, fy + 6.4, 96.5), V(1, 0, 0)), COL_CREAM, M.SmoothPlastic)
	addSign(rBrd, Enum.NormalId.Front, "LAYANAN KAS DESA", "TUKAR RECEH • TABUNGAN PELAJAR • SETOR TUNAI", COL_EMERALD, C3(255, 252, 236), COL_GOLD, COL_GOLD)

	for i, bp in ipairs({ V(42.5, 13.4, 90.0), V(61.5, 13.4, 90.0), V(44.0, 13.4, 102.5), V(60.0, 13.4, 102.5) }) do
		addBulb(zf, "LampuBank_" .. i, bp, 1.6, C3(255, 244, 214), 0.42, 18, COL_GOLD)
	end

	addNpc(zf, "TellerBank_1", "ibu_token", V(41.5, fy, 105.0), V(41.5, fy, 95.0), "work_desk", SK_L, COL_EMERALD, C3(36, 42, 48), { longSleeve = true, hijab = C3(246, 238, 214) })
	addNpc(zf, "TellerBank_2", "karyawan_qris", V(52.0, fy, 105.0), V(52.0, fy, 95.0), "work_desk", SK_W, COL_EMERALD, C3(36, 42, 48), { longSleeve = true })
	addNpc(zf, "NasabahBank_Antre", "bapak_tagihan", V(41.5, fy, 99.6), V(41.5, fy, 104.0), "idle_friendly", SK_T, C3(196, 134, 72), C3(52, 56, 66))
	addNpc(zf, "NasabahBank_Duduk", "nenek_santai", V(41.2, fy + 1.38, 91.9), V(41.2, fy + 1.38, 86.0), "sit_wait", SK_L, C3(148, 118, 186), C3(62, 54, 68), { longSleeve = true, hijab = C3(224, 206, 242), prop = "bag" })
	stats.zones += 1
end

-- =========================================================================
-- 3. PASAR RAKYAT KAMPUNG HARAPAN (KiosPasarUtama_1, LP_1..3 & 4 Lapaks)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_PasarRakyat"; zf.Parent = root
	local py = 0.30

	-- KiosPasarUtama_1 (132, 114): Sembako, rice sacks, oil, egg trays, hanging scale, vendor
	mkSack(zf, V(126.2, py, 104.5), 12, COL_RED); mkSack(zf, V(128.4, py, 104.5), -8, COL_GREEN)
	mkSack(zf, V(127.3, py + 1.15, 104.5), 4, COL_GOLD); mkSack(zf, V(136.8, py, 104.5), -14, COL_BLUE)
	mkTable(zf, "MejaSembako", V(132.0, py, 106.0), 6.4, 2.7, 2.6, COL_WOOD, true)
	for i = 0, 2 do mkDeco(zf, "Minyak_" .. i, V(0.65, 1.05, 0.55), CF(129.8 + i * 0.85, py + 3.22, 105.6), C3(246, 212, 48), M.SmoothPlastic) end
	for i = 0, 1 do mkDeco(zf, "Telur_" .. i, V(1.1, 0.32, 1.1), CF(133.4 + i * 1.25, py + 2.86, 105.8), C3(204, 152, 98), M.SmoothPlastic) end
	mkScale(zf, V(132.0, py + 6.4, 105.4))
	local sU = mkDeco(zf, "PapanKiosSembako", V(10.5, 1.5, 0.18), faceCF(V(132.0, py + 8.6, 103.0), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
	addSign(sU, Enum.NormalId.Front, "KIOS SEMBAKO & BERAS PAK HAJI", "BERAS PULEN • MINYAK • TELUR • GULA", COL_EMERALD, C3(255, 250, 224), COL_GOLD)
	addBulb(zf, "LampuKiosUtama", V(132.0, py + 7.2, 106.5), 1.2, C3(255, 218, 144), 0.38, 16, COL_EMERALD)
	addNpc(zf, "Pedagang_Sembako", "bapak_tagihan", V(132.0, py, 108.5), V(132.0, py, 100.0), "idle_friendly", SK_T, C3(246, 242, 228), C3(54, 62, 58), { apron = COL_EMERALD })

	-- KiosPasarLP_1 (104, 118): Tropical Fruits
	mkTable(zf, "MejaBuah1", V(104.0, py, 113.5), 7.8, 2.6, 2.8, COL_WOOD, true)
	mkBasket(zf, V(101.2, py + 2.6, 113.2), C3(246, 198, 36), 0.42)
	mkBasket(zf, V(104.0, py + 2.6, 113.2), C3(218, 46, 42), 0.38)
	mkBasket(zf, V(106.8, py + 2.6, 113.2), C3(56, 152, 62), 0.56)
	mkBasket(zf, V(100.8, py, 111.0), C3(238, 126, 36), 0.46)
	mkScale(zf, V(104.0, py + 5.6, 113.0))
	local s1 = mkDeco(zf, "PapanKiosBuah", V(8.2, 1.3, 0.16), faceCF(V(104.0, py + 6.4, 110.2), V(0, 0, -1)), C3(214, 92, 34), M.SmoothPlastic)
	addSign(s1, Enum.NormalId.Front, "KIOS BUAH SEGAR BU SARI", "MANGGA • SEMANGKA • PEPAYA • PISANG", C3(214, 92, 34), C3(255, 250, 224))
	addBulb(zf, "LampuKiosLP1", V(104.0, py + 5.8, 114.5), 0.8, C3(255, 218, 144), 0.35, 14, C3(214, 92, 34))
	addNpc(zf, "Pedagang_Buah", "ibu_token", V(104.0, py, 116.2), V(104.0, py, 106.0), "idle_friendly", SK_W, C3(238, 146, 62), C3(58, 52, 48), { longSleeve = true, hijab = C3(252, 232, 178) })

	-- KiosPasarLP_2 (84, 118): Fresh Vegetables & Spices
	mkTable(zf, "MejaSayur2", V(84.0, py, 113.5), 7.8, 2.6, 2.8, COL_WOOD, true)
	mkBasket(zf, V(81.2, py + 2.6, 113.2), C3(58, 168, 62), 0.42)
	mkBasket(zf, V(84.0, py + 2.6, 113.2), C3(238, 118, 34), 0.34)
	mkBasket(zf, V(86.8, py + 2.6, 113.2), C3(142, 54, 148), 0.42)
	mkSack(zf, V(87.2, py, 111.0), 18, COL_GREEN)
	local s2 = mkDeco(zf, "PapanKiosSayur", V(8.2, 1.3, 0.16), faceCF(V(84.0, py + 6.4, 110.2), V(0, 0, -1)), C3(36, 138, 68), M.SmoothPlastic)
	addSign(s2, Enum.NormalId.Front, "KIOS SAYUR & REMPAH", "BAYAM • WORTEL • TERONG • CABAI", C3(36, 138, 68), C3(255, 250, 224))
	addBulb(zf, "LampuKiosLP2", V(84.0, py + 5.8, 114.5), 0.8, C3(255, 218, 144), 0.35, 14, C3(36, 138, 68))
	addNpc(zf, "Pedagang_Sayur", "warga_warung", V(84.0, py, 116.2), V(84.0, py, 106.0), "idle_friendly", SK_T, C3(72, 166, 98), C3(52, 54, 58), { apron = C3(236, 194, 58) })

	-- KiosPasarLP_3 (142, 86): Kerupuk Tins, Rice Sacks, Vendor & Shopper
	mkTable(zf, "MejaKelontong3", V(139.0, py, 86.0), 2.6, 2.6, 7.6, COL_WOOD, true)
	mkKerupuk(zf, V(139.0, py + 2.6, 83.6), COL_BLUE); mkKerupuk(zf, V(139.0, py + 2.6, 85.4), COL_RED)
	mkBasket(zf, V(139.0, py + 2.6, 88.0), C3(242, 188, 52), 0.40)
	mkSack(zf, V(136.4, py, 83.2), 85, COL_RED); mkSack(zf, V(136.4, py, 88.8), 95, COL_GOLD)
	local s3 = mkDeco(zf, "PapanKiosKelontong", V(8.2, 1.3, 0.16), faceCF(V(135.4, py + 6.4, 86.0), V(-1, 0, 0)), COL_BLUE, M.SmoothPlastic)
	addSign(s3, Enum.NormalId.Front, "KIOS KERUPUK & KELONTONG", "KERUPUK • BERAS • KECAP • BUMBU", COL_BLUE, C3(255, 250, 224))
	addBulb(zf, "LampuKiosLP3", V(140.5, py + 5.8, 86.0), 0.8, C3(255, 218, 144), 0.35, 14, COL_BLUE)
	addNpc(zf, "Pedagang_Kerupuk", "bapak_tagihan", V(141.6, py, 86.0), V(132.0, py, 86.0), "idle_friendly", SK_D, C3(64, 134, 198), C3(48, 52, 60))
	addNpc(zf, "Pembeli_Pasar1", "ibu_token", V(135.5, py, 86.0), V(141.0, py, 86.0), "point_order", SK_L, C3(214, 96, 136), C3(54, 48, 56), { longSleeve = true, hijab = C3(246, 214, 224), prop = "bag" })

	-- 4 Central Custom Lapak* Stalls enriched with 3D produce baskets, hanging scales, price boards & 2 vendors
	for li, ld in ipairs({
		{ x = 104, z = 92, dir = V(0, 0, -1), cols = { C3(56, 168, 58), C3(224, 48, 38), C3(112, 186, 62) }, tag = "BAYAM Rp5K • CABAI Rp35K" },
		{ x = 122, z = 92, dir = V(0, 0, -1), cols = { C3(244, 184, 34), C3(58, 152, 62), C3(238, 118, 36) }, tag = "MANGGA Rp18K • JERUK Rp15K" },
		{ x = 122, z = 106, dir = V(0, 0, 1), cols = { C3(168, 196, 214), C3(226, 204, 156), C3(142, 168, 188) }, tag = "IKAN SEGAR • TEMPE • TAHU" },
		{ x = 104, z = 106, dir = V(0, 0, 1), cols = { C3(218, 42, 34), C3(238, 188, 42), C3(178, 108, 54) }, tag = "BAWANG • KUNYIT • JAHE" },
	}) do
		for ci, col in ipairs(ld.cols) do mkBasket(zf, V(ld.x - 3.2 + (ci - 1) * 3.2, py + 3.62, ld.z), col, 0.36) end
		mkScale(zf, V(ld.x + 3.8, py + 6.4, ld.z))
		local pb = mkDeco(zf, "HargaLapak_" .. li, V(4.6, 0.85, 0.10), faceCF(V(ld.x, py + 1.85, ld.z + ld.dir.Z * 2.18), ld.dir), C3(38, 44, 40), M.SmoothPlastic)
		addSign(pb, Enum.NormalId.Front, ld.tag, nil, C3(38, 44, 40), C3(255, 246, 186))
		mkStool(zf, V(ld.x - 2.6, py, ld.z - ld.dir.Z * 3.1), COL_RED)
	end
	addNpc(zf, "PenjualLapak_Sayur", "warga_warung", V(104.0, py, 95.1), V(104.0, py, 86.0), "idle_friendly", SK_W, C3(236, 188, 72), C3(68, 56, 48), { apron = C3(38, 146, 76) })
	addNpc(zf, "PenjualLapak_Buah", "karyawan_qris", V(122.0, py, 95.1), V(122.0, py, 86.0), "idle_friendly", SK_T, C3(224, 96, 48), C3(52, 56, 66))
	stats.zones += 1
end

-- =========================================================================
-- 4. SD NEGERI & TAMAN BACAAN KAMPUNG (-268..-194, -128..-66)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_SDNegeri"; zf.Parent = root
	local school = landmarks and landmarks:FindFirstChild("SDNegeri_TamanBacaanKampung")
	local yardY = 0.32

	-- 4A. GazeboTamanBacaan (-214, -76): bookshelves, books, mat, low reading table, SD kids!
	local gazebo = school and school:FindFirstChild("GazeboTamanBacaan")
	local deckY = rayY(-214, -76, 6.0, 2.05, gazebo or school)
	if deckY < 0.8 or deckY > 4.2 then deckY = 2.05 end

	local tbSign = school and school:FindFirstChild("PapanTamanBacaan")
	if tbSign and tbSign:IsA("BasePart") then
		local sp = tbSign.Position
		mkPart(zf, "TiangTBL", V(0.32, sp.Y - yardY, 0.32), CF(sp.X, (sp.Y + yardY) * 0.5, sp.Z - 3.2), COL_TEAK, M.Wood, 0, true)
		mkPart(zf, "TiangTBR", V(0.32, sp.Y - yardY, 0.32), CF(sp.X, (sp.Y + yardY) * 0.5, sp.Z + 3.2), COL_TEAK, M.Wood, 0, true)
		if not tbSign:FindFirstChild("SignGui_Back") then
			addSign(tbSign, Enum.NormalId.Back, "TAMAN BACAAN WARGA", "PINJAM BUKU GRATIS", C3(36, 118, 162), C3(255, 252, 236))
		end
	end

	mkBookshelf(zf, faceCF(V(-218.0, deckY, -78.2), V(1, 0, 0)), 3.8, 4.4)
	mkBookshelf(zf, faceCF(V(-218.0, deckY, -73.8), V(1, 0, 0)), 3.8, 4.4)
	mkDeco(zf, "TikarBacaan", V(6.2, 0.06, 6.8), CF(-213.4, deckY + 0.03, -76.0), COL_PANDAN, M.Fabric)
	mkDeco(zf, "LisTikarBaca", V(6.3, 0.04, 0.25), CF(-213.4, deckY + 0.05, -72.65), C3(36, 118, 162), M.Fabric)
	mkTable(zf, "MejaBaca", V(-213.4, deckY + 0.06, -76.0), 2.8, 1.15, 3.6, COL_WOOD, false)
	mkDeco(zf, "Buku1", V(0.95, 0.08, 0.72), CF(-213.2, deckY + 1.25, -77.0) * ANG(0, rad(14), 0), C3(252, 248, 236), M.SmoothPlastic)
]======])
return string.format("FIX_03_P2_STAGED: %d/90860 bytes -> run fix_03_p3.luau next", written)
