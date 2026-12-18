--!strict
-- tools/prepublish_audit/fix_03_p3.luau (Chunk 3/4 of fix_03_lively_interiors.luau, stateless Edit-mode safe)
-- Stages slice [52882..79315] into ServerStorage._AuditStage_03.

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
local written = writeSlice(mod, 52882, [======[
	mkDeco(zf, "Buku2", V(0.95, 0.08, 0.72), CF(-213.6, deckY + 1.25, -75.0) * ANG(0, rad(-18), 0), C3(252, 248, 236), M.SmoothPlastic)
	mkCyl(zf, "WadahPensil", 0.16, 0.38, CF(-213.4, deckY + 1.40, -76.0), COL_YELLOW, M.SmoothPlastic)
	addBulb(zf, "LampuTamanBacaan", V(-214.0, deckY + 6.4, -76.0), 1.4, C3(255, 224, 152), 0.36, 15, C3(36, 118, 162))

	addNpc(zf, "SiswaSD_Baca1", "bocil_topup", V(-211.5, deckY + 0.08, -77.1), V(-214.0, deckY + 0.08, -77.0), "sit_lesehan", SK_W, C3(250, 250, 248), C3(186, 38, 42), { scale = 0.92, prop = "book" })
	addNpc(zf, "SiswaSD_Baca2", "bocil_topup", V(-211.5, deckY + 0.08, -74.9), V(-214.0, deckY + 0.08, -75.0), "sit_lesehan", SK_L, C3(250, 250, 248), C3(186, 38, 42), { scale = 0.90, hijab = C3(250, 250, 248), prop = "book" })
	addNpc(zf, "Warga_PilihBuku", "karyawan_qris", V(-216.2, deckY, -75.8), V(-219.0, deckY, -75.8), "point_order", SK_T, C3(58, 152, 178), C3(48, 56, 68))

	-- 4B. Hollow RuangKelas_A so 3 real classrooms (chalkboards, desks, lights, students) show through JendelaKelas_0..2!
	if school then
		for _, hn in ipairs({ "RuangKelas_A", "LisBawahKelas_A" }) do
			local p = school:FindFirstChild(hn)
			if p and p:IsA("BasePart") then p.Transparency, p.CanCollide, p.CanQuery = 1, false, false end
		end
		for idx = 0, 2 do
			local j = school:FindFirstChild("JendelaKelas_" .. idx)
			if j and j:IsA("BasePart") then j.Transparency = 0.62 end
		end
		table.insert(stats.hollowed, "SDNegeri.RuangKelas_A")
	end

	local kf, wc = 0.86, C3(252, 246, 224)
	mkPart(zf, "LantaiKelasSD", V(16.0, 0.30, 50.0), CF(-254.0, kf - 0.15, -98.0), COL_TILE, M.Marble, 0, true)
	mkPart(zf, "DindingBelakangSD", V(0.8, 10.5, 50.0), CF(-261.6, 6.1, -98.0), wc, M.Concrete, 0, true)
	mkPart(zf, "DindingSelatanSD", V(16.0, 10.5, 0.8), CF(-254.0, 6.1, -122.6), wc, M.Concrete, 0, true)
	mkPart(zf, "DindingUtaraSD", V(16.0, 10.5, 0.8), CF(-254.0, 6.1, -73.4), wc, M.Concrete, 0, true)
	mkPart(zf, "SekatKelas_1", V(15.2, 10.2, 0.6), CF(-254.0, 6.0, -106.0), wc, M.Concrete, 0, true)
	mkPart(zf, "SekatKelas_2", V(15.2, 10.2, 0.6), CF(-254.0, 6.0, -90.0), wc, M.Concrete, 0, true)
	mkPart(zf, "FasadBawahKelas", V(0.8, 3.14, 50.0), CF(-246.4, 2.43, -98.0), COL_TERRA, M.Concrete, 0, true)
	mkPart(zf, "FasadAtasKelas", V(0.8, 3.75, 50.0), CF(-246.4, 9.475, -98.0), wc, M.Concrete, 0, true)
	for pi, seg in ipairs({ { -123.0, -114.5 }, { -107.1, -98.5 }, { -91.1, -82.5 }, { -75.1, -73.0 } }) do
		mkPart(zf, "PilarKelas_" .. pi, V(0.8, 3.6, seg[2] - seg[1]), CF(-246.4, 5.8, (seg[1] + seg[2]) * 0.5), wc, M.Concrete, 0, true)
	end

	for ci, cl in ipairs({
		{ cz = -114.0, t = "KELAS 1 & 2", l = "A B C • 2 + 3 = 5 • RAJIN BELAJAR" },
		{ cz = -98.0, t = "KELAS 3 & 4", l = "PANCASILA • BHINNEKA TUNGGAL IKA" },
		{ cz = -82.0, t = "KELAS 5 & 6", l = "IPA & IPS • KAMPUNG HARAPAN" },
	}) do
		local cb = mkDeco(zf, "PapanTulis_" .. ci, V(8.6, 3.6, 0.22), faceCF(V(-261.0, kf + 4.9, cl.cz + 1.5), V(1, 0, 0)), COL_CHALK, M.SmoothPlastic)
		addSign(cb, Enum.NormalId.Front, cl.t, cl.l, COL_CHALK, C3(246, 250, 242), C3(246, 234, 152), COL_TEAK)
		mkTable(zf, "MejaGuru_" .. ci, V(-258.5, kf, cl.cz - 3.6), 2.2, 2.5, 4.2, COL_TEAK, false)
		for row = 0, 1 do
			for col = 0, 1 do
				local dx, dz = -254.6 + row * 4.2, cl.cz - 0.8 + col * 4.4
				mkTable(zf, "MejaSiswa", V(dx, kf, dz), 2.0, 2.3, 3.4, COL_WOOD, false)
				mkDeco(zf, "KursiSiswa", V(1.1, 1.4, 3.0), CF(dx + 1.45, kf + 0.7, dz), COL_TEAK, M.Wood)
			end
		end
		addBulb(zf, "LampuKelas_" .. ci, V(-254.0, 9.8, cl.cz + 1.5), 1.4, C3(255, 246, 224), 0.38, 16, C3(242, 244, 246))
	end
	addNpc(zf, "SiswaKelas_1", "bocil_topup", V(-253.2, kf + 1.42, -98.8), V(-261.0, kf + 1.42, -98.8), "sit_read", SK_W, C3(250, 250, 248), C3(186, 38, 42), { scale = 0.88 })
	addNpc(zf, "SiswaKelas_2", "bocil_topup", V(-253.2, kf + 1.42, -94.4), V(-261.0, kf + 1.42, -94.4), "sit_read", SK_L, C3(250, 250, 248), C3(186, 38, 42), { scale = 0.86, hijab = C3(250, 250, 248) })

	-- 4C. Dress up blank RuangGuru_B courtyard & East walls (prominent in cat3_04!)
	for i, gx in ipairs({ -234.0, -224.0, -214.0 }) do
		mkDeco(zf, "JendelaGuru_" .. i, V(5.4, 3.2, 0.24), CF(gx, 5.8, -110.9), C3(174, 220, 236), M.Glass, 0.32)
		mkDeco(zf, "BingkaiGuru_" .. i, V(5.8, 0.28, 0.45), CF(gx, 4.1, -110.85), COL_TEAK, M.Wood)
	end
	local mural = mkDeco(zf, "MuralSekolahTimur", V(10.6, 4.2, 0.20), faceCF(V(-204.85, 6.2, -118.0), V(1, 0, 0)), C3(246, 234, 186), M.SmoothPlastic)
	addSign(mural, Enum.NormalId.Front, "SDN KAMPUNG HARAPAN 01", "RAJIN PANGKAL PANDAI • BERSIH • RAPI • BERPRESTASI", C3(38, 118, 162), C3(255, 252, 236), C3(255, 234, 128), C3(218, 62, 46))
	mkPot(zf, V(-240.0, 0.86, -104.0)); mkPot(zf, V(-240.0, 0.86, -86.0))
	mkTable(zf, "BangkuKoridorSD", V(-224.0, yardY, -109.2), 6.2, 1.45, 1.6, COL_TEAK, true)
	stats.zones += 1
end

-- =========================================================================
-- 5. POSYANDU MELATI RW 02 (-246..-218, -241..-219, topY=0.765)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_PosyanduMelati"; zf.Parent = root
	local balaiArea = landmarks and landmarks:FindFirstChild("KompleksBalaiDesa_Posyandu")
	local posy = balaiArea and balaiArea:FindFirstChild("PosyanduMelati_RW02")
	if posy then
		for _, hn in ipairs({ "BadanPosyandu", "LisTealPosyandu", "PintuPosyandu" }) do
			local p = posy:FindFirstChild(hn)
			if p and p:IsA("BasePart") then p.Transparency, p.CanCollide, p.CanQuery = 1, false, false end
		end
		for _, jn in ipairs({ "JendelaPosyandu1", "JendelaPosyandu2" }) do
			local j = posy:FindFirstChild(jn)
			if j and j:IsA("BasePart") then j.Transparency = 0.62 end
		end
		table.insert(stats.hollowed, "PosyanduMelati_RW02")
	end

	local fy, ww = 0.765, C3(246, 250, 248)
	mkPart(zf, "DindingBelakangPosy", V(0.8, 9.6, 18.0), CF(-244.6, 5.56, -230.0), ww, M.Concrete, 0, true)
	mkPart(zf, "DindingUtaraPosy", V(20.0, 9.6, 0.8), CF(-235.0, 5.56, -221.4), ww, M.Concrete, 0, true)
	mkPart(zf, "DindingSelatanPosy", V(20.0, 9.6, 0.8), CF(-235.0, 5.56, -238.6), ww, M.Concrete, 0, true)
	mkDeco(zf, "LisTealN", V(20.2, 2.8, 0.96), CF(-235.0, 2.16, -221.4), COL_TEAL, M.Concrete)
	mkDeco(zf, "LisTealS", V(20.2, 2.8, 0.96), CF(-235.0, 2.16, -238.6), COL_TEAL, M.Concrete)
	mkPart(zf, "FasadAtasPosy", V(0.8, 2.8, 18.0), CF(-225.3, 8.95, -230.0), ww, M.Concrete, 0, true)
	mkPart(zf, "FasadBawahKiri", V(0.8, 3.0, 6.8), CF(-225.3, 2.26, -224.4), COL_TEAL, M.Concrete, 0, true)
	mkPart(zf, "FasadBawahKanan", V(0.8, 3.0, 6.8), CF(-225.3, 2.26, -235.6), COL_TEAL, M.Concrete, 0, true)
	mkPart(zf, "PilarPintuL", V(0.8, 3.8, 1.6), CF(-225.3, 5.66, -227.0), ww, M.Concrete, 0, true)
	mkPart(zf, "PilarPintuR", V(0.8, 3.8, 1.6), CF(-225.3, 5.66, -233.0), ww, M.Concrete, 0, true)
	mkPart(zf, "PilarSudutN", V(0.8, 3.8, 1.1), CF(-225.3, 5.66, -221.45), ww, M.Concrete, 0, true)
	mkPart(zf, "PilarSudutS", V(0.8, 3.8, 1.1), CF(-225.3, 5.66, -238.55), ww, M.Concrete, 0, true)
	mkDeco(zf, "DaunPintuTerbuka", V(3.6, 6.6, 0.24), CF(-227.2, fy + 3.3, -227.85), COL_TEAL, M.Wood)

	-- Registration Desk + Baby Scale Table + Medicine Cabinet + Health Posters + Waiting Chairs
	mkTable(zf, "MejaDaftarPosy", V(-231.2, fy, -225.8), 2.4, 2.7, 5.0, COL_CREAM, true)
	mkDeco(zf, "MapKMS1", V(0.95, 0.14, 1.25), CF(-231.0, fy + 2.78, -224.6), C3(246, 198, 72), M.SmoothPlastic)
	mkDeco(zf, "MapKMS2", V(0.95, 0.14, 1.25), CF(-231.2, fy + 2.78, -226.4), C3(64, 178, 168), M.SmoothPlastic)
	local pD = mkDeco(zf, "PlakatDaftar", V(3.4, 0.72, 0.14), faceCF(V(-229.95, fy + 3.12, -225.8), V(1, 0, 0)), COL_TEAL, M.SmoothPlastic)
	addSign(pD, Enum.NormalId.Front, "MEJA PENDAFTARAN & KMS", nil, COL_TEAL, C3(255, 255, 250))

	mkTable(zf, "MejaTimbangan", V(-236.5, fy, -234.8), 4.6, 2.7, 2.6, C3(224, 244, 242), true)
	mkDeco(zf, "AlasTimbang", V(2.2, 0.14, 1.6), CF(-236.2, fy + 2.78, -234.8), C3(142, 212, 232), M.Fabric)
	mkDeco(zf, "TimbangBase", V(1.5, 0.45, 1.1), CF(-236.2, fy + 3.06, -234.8), C3(248, 250, 252), M.SmoothPlastic)
	mkDeco(zf, "BakiBayi", V(1.9, 0.24, 1.25), CF(-236.2, fy + 3.42, -234.8), C3(238, 244, 246), M.SmoothPlastic)
	mkCyl(zf, "VitaminA", 0.16, 0.44, CF(-238.1, fy + 2.92, -234.5), C3(238, 134, 42), M.SmoothPlastic)

	mkPart(zf, "LemariObat", V(1.8, 6.2, 4.6), CF(-243.1, fy + 3.1, -230.0), C3(242, 248, 246), M.Metal, 0, true)
	mkDeco(zf, "PalangH", V(0.12, 0.42, 1.25), CF(-242.15, fy + 4.8, -230.0), C3(218, 46, 46), M.SmoothPlastic)
	mkDeco(zf, "PalangV", V(0.12, 1.25, 0.42), CF(-242.15, fy + 4.8, -230.0), C3(218, 46, 46), M.SmoothPlastic)

	local p1 = mkDeco(zf, "PosterPosy1", V(5.2, 3.2, 0.14), faceCF(V(-244.1, fy + 5.6, -225.2), V(1, 0, 0)), COL_TEAL, M.SmoothPlastic)
	addSign(p1, Enum.NormalId.Front, "IMUNISASI LENGKAP", "BALITA SEHAT • GENERASI KUAT RW 02", COL_TEAL, C3(255, 255, 250), C3(255, 240, 152))
	local p2 = mkDeco(zf, "PosterPosy2", V(5.2, 3.2, 0.14), faceCF(V(-244.1, fy + 5.6, -234.8), V(1, 0, 0)), C3(48, 134, 186), M.SmoothPlastic)
	addSign(p2, Enum.NormalId.Front, "GIZI SEIMBANG & VITAMIN A", "TIMBANG RUTIN TIAP BULAN", C3(48, 134, 186), C3(255, 255, 250))

	for i = 0, 2 do mkStool(zf, V(-234.5 - i * 2.4, fy, -223.2), COL_TEAL) end
	mkTable(zf, "BangkuTerasPosy1", V(-222.4, fy, -224.2), 1.6, 1.45, 4.6, COL_TEAL, true)
	mkTable(zf, "BangkuTerasPosy2", V(-222.4, fy, -235.8), 1.6, 1.45, 4.6, COL_TEAL, true)
	mkPot(zf, V(-220.4, fy, -221.2)); mkPot(zf, V(-220.4, fy, -238.8))

	addBulb(zf, "LampuPosy_1", V(-232.0, 9.2, -226.5), 1.0, C3(255, 248, 228), 0.40, 16, C3(244, 248, 248))
	addBulb(zf, "LampuPosy_2", V(-237.5, 9.2, -233.5), 1.0, C3(255, 248, 228), 0.40, 16, C3(244, 248, 248))

	addNpc(zf, "Bidan_Posyandu", "ibu_token", V(-233.2, fy, -225.8), V(-226.0, fy, -225.8), "work_desk", SK_L, C3(250, 252, 252), C3(36, 132, 126), { longSleeve = true, hijab = COL_TEAL, prop = "clipboard" })
	addNpc(zf, "IbuBalita_Posyandu", "warga_warung", V(-229.0, fy, -225.8), V(-233.5, fy, -225.8), "idle_friendly", SK_W, C3(242, 152, 168), C3(68, 56, 66), { longSleeve = true, hijab = C3(248, 212, 220) })
	addNpc(zf, "WargaTunggu_Posyandu", "nenek_santai", V(-222.2, fy + 1.46, -235.6), V(-214.0, fy + 1.46, -235.6), "sit_wait", SK_T, C3(168, 206, 162), C3(62, 54, 48), { longSleeve = true, hijab = C3(234, 224, 198) })
	stats.zones += 1
end

-- =========================================================================
-- 6. BALAI DESA PENDOPO JOGLO RW 02 (-234, -194)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_BalaiDesa"; zf.Parent = root
	local balaiArea = landmarks and landmarks:FindFirstChild("KompleksBalaiDesa_Posyandu")
	local balai = balaiArea and balaiArea:FindFirstChild("BalaiDesaPendopoJoglo_RW02")
	local deckY = 1.25

	if balai and balai:IsA("Model") then
		local bMin, bMax = modelBounds(balai)
		local bc = (bMin + bMax) * 0.5
		local eWall, wWall = 0, 0
		for _, d in ipairs(balai:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.5 then
				local pA, pB = partMinMax(d)
				local sp = pB - pA
				if sp.Y >= 5.0 and sp.Z >= 10.0 and sp.X <= 2.5 then
					local mx = (pA.X + pB.X) * 0.5
					if mx > bc.X + 1.0 then eWall += sp.Z * sp.Y elseif mx < bc.X - 1.0 then wWall += sp.Z * sp.Y end
				end
			end
		end
		if not balai:GetAttribute("Audit03_Oriented") and eWall > wWall then
			rotModelY(balai, 180, Vector2.new(bc.X, bc.Z), 0.32)
			balai:SetAttribute("Audit03_Oriented", true)
			table.insert(stats.oriented, "BalaiDesaPendopoJoglo_RW02(180deg->OpenEast)")
		end
		local hy = rayY(bc.X + 2.0, bc.Z, 5.5, 1.35, balai)
		if hy >= 0.32 and hy <= 3.5 then deckY = hy end
	end

	local tcx, tcz = -232.0, -194.0
	mkTable(zf, "MejaMusyawarah", V(tcx, deckY, tcz), 4.6, 2.6, 12.6, COL_TEAK, true)
	mkDeco(zf, "TaplakBatik", V(2.2, 0.05, 11.4), CF(tcx, deckY + 2.63, tcz), COL_EMERALD, M.Fabric)
	mkDeco(zf, "LisTaplak", V(2.35, 0.04, 11.55), CF(tcx, deckY + 2.62, tcz), COL_GOLD, M.Fabric)
	mkThermos(zf, V(tcx, deckY + 2.65, tcz - 2.0), C3(168, 72, 46))
	mkThermos(zf, V(tcx, deckY + 2.65, tcz + 2.5), C3(36, 118, 86))
	mkDeco(zf, "MapRapat", V(1.1, 0.12, 1.4), CF(tcx + 0.6, deckY + 2.69, tcz), C3(248, 246, 236), M.SmoothPlastic)
	for _, dz in ipairs({ -4.2, 0, 4.2 }) do
		mkStool(zf, V(tcx - 3.2, deckY, tcz + dz), COL_TEAK)
		mkStool(zf, V(tcx + 3.2, deckY, tcz + dz), COL_TEAK)
	end

	local wbP = V(-238.5, deckY, -185.5)
	mkPart(zf, "TiangWBL", V(0.24, 5.8, 0.24), CF(wbP.X, deckY + 2.9, wbP.Z - 2.6), COL_IRON, M.Metal, 0, true)
	mkPart(zf, "TiangWBR", V(0.24, 5.8, 0.24), CF(wbP.X, deckY + 2.9, wbP.Z + 2.6), COL_IRON, M.Metal, 0, true)
	local wb = mkDeco(zf, "PapanTulisBalai", V(5.6, 3.4, 0.20), faceCF(V(wbP.X + 0.1, deckY + 4.4, wbP.Z), V(1, 0, 0)), C3(248, 250, 252), M.SmoothPlastic)
	addSign(wb, Enum.NormalId.Front, "AGENDA MUSYAWARAH RW 02", "1. KERJA BAKTI MINGGU • 2. POSYANDU MELATI • 3. LOMBA 17-AN", C3(248, 250, 252), C3(28, 52, 42), C3(168, 56, 38), COL_TEAK)

	mkDeco(zf, "AlasBendera", V(1.5, 0.5, 1.5), CF(-238.5, deckY + 0.25, -202.5), COL_TEAK, M.Wood)
	mkCyl(zf, "TiangBendera", 0.08, 7.6, CF(-238.5, deckY + 4.0, -202.5), COL_GOLD, M.Metal)
	mkDeco(zf, "BenderaM", V(0.10, 0.95, 2.2), CF(-238.5, deckY + 7.1, -201.3), C3(214, 34, 34), M.Fabric)
	mkDeco(zf, "BenderaP", V(0.10, 0.95, 2.2), CF(-238.5, deckY + 6.15, -201.3), C3(250, 250, 248), M.Fabric)

	addBulb(zf, "LampuPendopo_1", V(tcx, deckY + 7.8, tcz - 4.2), 1.6, C3(255, 218, 146), 0.40, 18, COL_GOLD)
	addBulb(zf, "LampuPendopo_2", V(tcx, deckY + 7.8, tcz + 4.2), 1.6, C3(255, 218, 146), 0.40, 18, COL_GOLD)

	addNpc(zf, "PengurusBalai_1", "bapak_tagihan", V(tcx - 3.2, deckY + 1.46, tcz), V(tcx + 4.0, deckY + 1.46, tcz), "sit_wait", SK_T, C3(186, 128, 66), C3(46, 48, 56), { prop = "clipboard" })
	addNpc(zf, "PengurusBalai_2", "ibu_token", V(-236.8, deckY, -187.2), V(-231.0, deckY, -193.0), "point_order", SK_L, C3(48, 138, 108), C3(48, 52, 58), { longSleeve = true, hijab = C3(242, 232, 198) })
	stats.zones += 1
end

-- =========================================================================
-- 7. WARTEG BAHARI KAMPUNG (-62, 16) & RUKO PANGKAS & KELONTONG (-64, -18)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_WartegDanPangkas"; zf.Parent = root

	-- 7A. WartegBahariKampung: rotate storefront to face EAST (+X toward Alun-Alun!)
	local warteg = landmarks and landmarks:FindFirstChild("WartegBahariKampung")
	local wSub = warteg and warteg:FindFirstChild("Warteg")
	if warteg and warteg:IsA("Model") and not warteg:GetAttribute("Audit03_Oriented") then
		local tgt: Instance = wSub or warteg
		local wA, wB = modelBounds(tgt); local wc = (wA + wB) * 0.5
		local gx, gz, gc = 0, 0, 0
		for _, d in ipairs(tgt:GetDescendants()) do
			if d:IsA("BasePart") and (d.Material == M.Glass or (d.Transparency > 0.15 and d.Transparency < 0.9)) then
				local pA, pB = partMinMax(d)
				gx += (pA.X + pB.X) * 0.5; gz += (pA.Z + pB.Z) * 0.5; gc += 1
			end
		end
		local ryaw = 180
		if gc > 0 then
			local dx, dz = (gx / gc) - wc.X, (gz / gc) - wc.Z
			ryaw = if math.abs(dx) >= math.abs(dz) then (if dx > 1.0 then 0 else 180) else (if dz > 0 then 90 else -90)
		end
		if ryaw ~= 0 then
			rotModelY(tgt, ryaw, Vector2.new(-62.0, 16.0), 0.20)
			table.insert(stats.oriented, string.format("WartegBahariKampung(%+ddeg->+X)", ryaw))
		end
		local pp = warteg:FindFirstChild("PapanNamaUsaha")
		if pp and pp:IsA("BasePart") then
			local nA, nB = modelBounds(tgt)
			pp.CFrame = faceCF(V(nB.X + 0.35, 9.6, (nA.Z + nB.Z) * 0.5), V(-1, 0, 0))
		end
		for _, d in ipairs(warteg:GetDescendants()) do
			if d:IsA("Seat") then d.Disabled = true elseif d:IsA("Light") then d.Brightness = math.min(d.Brightness, 0.42) end
		end
		warteg:SetAttribute("Audit03_Oriented", true)
	end

	-- Clear of Motor_3 (-50,8), StokGasGalon_2 (-50,22), Kucing_2 (-54,18), & Alun-Alun promenade (-45.8)
	-- Coplanar-safe with fix_02 PelataranNiagaAlunBarat (topY=0.20): only add concrete slab if fix_02 apron is absent!
	local wy = 0.20
	local hasWestApron = roadsFolder and roadsFolder:FindFirstChild("PelataranNiagaAlunBarat", true) ~= nil
	if not hasWestApron then
		mkPart(zf, "TerasWarteg", V(5.8, 0.28, 9.6), CF(-49.3, wy - 0.14, 15.0), COL_CONC, M.Concrete, 0, true)
	else
		mkDeco(zf, "KesetTerasWarteg", V(5.2, 0.04, 8.8), CF(-49.3, wy + 0.02, 15.0), C3(204, 188, 162), M.Cobblestone)
		wy = 0.24
	end
	local we = CF(-50.6, wy, 15.4)
	mkPart(zf, "BaseEtalaseWarteg", V(1.6, 2.6, 3.8), we * CF(0, 1.30, 0), COL_TEAK, M.WoodPlanks, 0, true)
	mkDeco(zf, "KacaEtalaseWarteg", V(1.45, 1.9, 3.6), we * CF(0, 3.55, 0), C3(214, 240, 248), M.Glass, 0.60)
	for li, lc in ipairs({ C3(162, 74, 34), C3(214, 62, 38), C3(238, 188, 52), C3(76, 146, 54) }) do
		mkDeco(zf, "Lauk_" .. li, V(1.05, 0.30, 0.72), we * CF(0, 2.75, -1.25 + (li - 1) * 0.84), lc, M.SmoothPlastic)
	end
	mkKerupuk(zf, V(-50.6, wy + 4.52, 14.2), COL_BLUE)
	mkTable(zf, "MejaWarteg", V(-48.0, wy, 12.6), 2.0, 2.5, 3.6, C3(238, 224, 192), true)
	mkMeal(zf, V(-48.0, wy + 2.5, 11.8), true); mkMeal(zf, V(-48.0, wy + 2.5, 13.4), false)
	mkStool(zf, V(-48.0, wy, 10.3), COL_GREEN); mkStool(zf, V(-48.0, wy, 14.9), COL_RED)
	addBulb(zf, "LampuWarteg", V(-49.6, 6.8, 14.8), 1.4, C3(255, 218, 144), 0.38, 15, COL_GREEN)
	addNpc(zf, "IbuWarteg_Bahari", "warga_warung", V(-50.8, wy, 18.4), V(-45.0, wy, 15.0), "idle_friendly", SK_W, C3(58, 158, 86), C3(52, 54, 58), { longSleeve = true, apron = C3(246, 206, 64), hijab = C3(224, 242, 214) })
	addNpc(zf, "PembeliWarteg_1", "karyawan_qris", V(-48.0, wy + 1.46, 14.9), V(-48.0, wy + 1.46, 11.5), "sit_eat", SK_L, C3(58, 138, 198), C3(48, 54, 66))

	-- 7B. RukoPangkasDanKelontong: flip red-awning bays 180 deg to face EAST (+X toward Alun-Alun!)
	local pangkas = landmarks and landmarks:FindFirstChild("RukoPangkasDanKelontong")
	local rSub = pangkas and pangkas:FindFirstChild("ruko (small)")
	if pangkas and pangkas:IsA("Model") and rSub and not pangkas:GetAttribute("Audit03_Oriented") then
		local rA, rB = modelBounds(rSub); local rc = (rA + rB) * 0.5
		local rx, rn = 0, 0
		for _, d in ipairs(rSub:GetDescendants()) do
			if d:IsA("BasePart") and d.Color.R > 0.62 and d.Color.G < 0.35 and d.Color.B < 0.35 then
				local pA, pB = partMinMax(d); rx += (pA.X + pB.X) * 0.5; rn += 1
			end
		end
		if rn == 0 or (rx / rn) < rc.X then
			rotModelY(rSub, 180, Vector2.new(-64.0, -18.0), 0.20)
			table.insert(stats.oriented, "RukoPangkasDanKelontong(180deg->+X)")
		end
		local nA, nB = modelBounds(rSub); local ncz = (nA.Z + nB.Z) * 0.5
		local pp = pangkas:FindFirstChild("PapanNamaUsaha")
		if pp and pp:IsA("BasePart") then pp.CFrame = faceCF(V(nB.X + 0.35, 8.9, ncz), V(-1, 0, 0)) end
		local bp = pangkas:FindFirstChild("TiangPangkasRambut")
		if bp and bp:IsA("Model") then rotModelY(bp, 0, Vector2.new(nB.X + 0.55, -13.5), 2.5) end
		local kr = pangkas:FindFirstChild("KursiRotan")
		if kr and kr:IsA("Model") then rotModelY(kr, 0, Vector2.new(nB.X - 1.8, -24.5), 0.22) end
		pangkas:SetAttribute("Audit03_Oriented", true)
	end

	-- Clear of SepedaKeranjang_2 at (-52, -10) and coplanar-safe with fix_02 PelataranNiagaAlunBarat!
	local py2 = 0.20
	if not hasWestApron then
		mkPart(zf, "TerasPangkas", V(5.6, 0.28, 16.0), CF(-54.4, py2 - 0.14, -20.4), COL_CONC, M.Concrete, 0, true)
	else
		mkDeco(zf, "KesetTerasPangkas", V(5.0, 0.04, 14.8), CF(-54.4, py2 + 0.02, -20.4), C3(204, 188, 162), M.Cobblestone)
		py2 = 0.24
	end
	mkPart(zf, "MejaPangkas", V(1.5, 2.7, 4.6), CF(-56.2, py2 + 1.35, -18.0), COL_TEAK, M.WoodPlanks, 0, true)
	mkDeco(zf, "CerminPangkas", V(0.14, 3.2, 3.8), CF(-56.8, py2 + 4.4, -18.0), C3(196, 232, 244), M.Glass, 0.22)
	mkDeco(zf, "BingkaiCermin", V(0.22, 3.5, 4.1), CF(-56.9, py2 + 4.4, -18.0), COL_TEAK, M.Wood)
	mkCyl(zf, "BasisKursiCukur", 0.72, 0.24, CF(-53.6, py2 + 0.12, -18.0), C3(186, 192, 198), M.Metal)
	mkCyl(zf, "TiangKursiCukur", 0.22, 1.2, CF(-53.6, py2 + 0.78, -18.0), C3(186, 192, 198), M.Metal)
	mkPart(zf, "KursiCukur", V(1.8, 0.42, 1.8), CF(-53.6, py2 + 1.48, -18.0), COL_RED, M.Fabric, 0, true)
	mkDeco(zf, "SandaranCukur", V(0.36, 2.0, 1.8), CF(-52.75, py2 + 2.55, -18.0), COL_RED, M.Fabric)
	local pc = mkDeco(zf, "PapanHargaCukur", V(2.8, 2.0, 0.14), faceCF(V(-54.8, py2 + 4.6, -13.2), V(1, 0, 0)), COL_BLUE, M.SmoothPlastic)
	addSign(pc, Enum.NormalId.Front, "TARIF PANGKAS", "DEWASA 15K • ANAK 10K • PIJAT 10K", COL_BLUE, C3(255, 252, 236), COL_YELLOW)
	mkTable(zf, "RakKelontong", V(-55.6, py2, -24.8), 2.0, 2.6, 4.4, COL_WOOD, true)
	mkKerupuk(zf, V(-55.6, py2 + 2.6, -23.6), COL_GREEN); mkGalon(zf, V(-55.6, py2 + 2.6, -25.4))
	addBulb(zf, "LampuPangkas", V(-54.0, 6.2, -18.0), 1.0, C3(255, 242, 212), 0.36, 15, COL_BLUE)
	addNpc(zf, "TukangCukur_RapiJaya", "karyawan_qris", V(-52.2, py2, -16.8), V(-54.5, py2, -18.0), "work_desk", SK_T, C3(248, 250, 252), C3(46, 52, 62), { apron = COL_BLUE, prop = "scissors" })
	addNpc(zf, "Pelanggan_Pangkas", "bapak_tagihan", V(-53.6, py2 + 1.68, -18.0), V(-56.8, py2 + 1.68, -18.0), "sit_wait", SK_W, C3(246, 246, 246), C3(54, 58, 66))
	stats.zones += 1
end

-- =========================================================================
-- 8. WARUNG KOPI BU TINI (64, 14 — TerasWarungBuTini topY=0.28)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_WarungBuTini"; zf.Parent = root
	local ty = 0.28
	-- Clear of quest_bu_tini (52,19.2), Tokoh_45 (55.5,11.5), bike (56,24), cat (56,22), gas (54,8)
	mkTable(zf, "MejaKopi1", V(50.6, ty, 25.6), 3.4, 2.4, 2.2, COL_WOOD, true)
	mkThermos(zf, V(50.2, ty + 2.4, 25.6), COL_RED)
	mkCyl(zf, "Toples1", 0.36, 0.72, CF(51.4, ty + 2.76, 25.6), C3(238, 244, 248), M.Glass, 0.38)
	mkDeco(zf, "Gorengan1", V(0.48, 0.42, 0.48), CF(51.4, ty + 2.66, 25.6), C3(204, 134, 42), M.SmoothPlastic, 0, Enum.PartType.Ball)
	mkStool(zf, V(49.4, ty, 27.1), COL_BLUE); mkStool(zf, V(51.8, ty, 24.1), COL_RED)

	mkTable(zf, "MejaKopi2", V(49.8, ty, 14.4), 2.4, 2.4, 3.2, COL_WOOD, true)
	mkKerupuk(zf, V(49.8, ty + 2.4, 13.6), COL_BLUE)
	mkCyl(zf, "Toples2", 0.36, 0.72, CF(49.8, ty + 2.76, 15.2), C3(238, 244, 248), M.Glass, 0.38)
	mkStool(zf, V(49.8, ty, 16.5), COL_GREEN)

	local sCols = { COL_RED, COL_YELLOW, COL_GREEN, COL_BLUE, C3(168, 86, 46) }
	for i = 0, 5 do mkDeco(zf, "Renteng_" .. i, V(0.10, 1.35, 0.52), CF(53.6, 6.2, 16.0 + i * 1.15), sCols[(i % #sCols) + 1], M.SmoothPlastic) end
	local mt = mkDeco(zf, "MenuTini", V(3.6, 1.8, 0.14), faceCF(V(53.4, 5.2, 22.8), V(-1, 0, 0)), COL_TEAK, M.Wood)
	addSign(mt, Enum.NormalId.Front, "KOPI TUBRUK 4K • TEH 3K", "PISANG GORENG • BAKWAN • TEMPE 1K", C3(88, 52, 28), C3(255, 248, 214), COL_YELLOW)
	addBulb(zf, "LampuBuTini", V(52.2, 6.8, 19.0), 0.9, C3(255, 214, 136), 0.35, 14, COL_BLUE)

	addNpc(zf, "PelangganKopi_1", "bapak_tagihan", V(49.4, ty + 1.46, 27.1), V(51.8, ty + 1.46, 24.1), "sit_eat", SK_T, C3(196, 148, 86), C3(48, 52, 60), { prop = "cup" })
	addNpc(zf, "PelangganKopi_2", "warga_ronda", V(51.8, ty + 1.46, 24.1), V(49.4, ty + 1.46, 27.1), "sit_wait", SK_D, C3(72, 134, 178), C3(54, 48, 44))
	stats.zones += 1
end

-- =========================================================================
-- 9. POS RONDA UTAMA RT 04 (-30, 79) & POSKAMLING GG. MELATI (-154, 88)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_PosRonda"; zf.Parent = root

	local pr = landmarks and landmarks:FindFirstChild("PosRondaUtama_RT04")
	local prY = rayY(-30.0, 79.0, 6.0, 2.26, pr)
	if prY < 0.8 or prY > 3.6 then prY = 2.26 end
	mkKentongan(zf, V(-24.2, prY + 4.4, 73.2))
	mkTable(zf, "MejaCaturRT04", V(-28.0, prY, 76.0), 2.8, 1.35, 2.4, COL_WOOD, false)
	mkChess(zf, V(-28.0, prY + 1.35, 76.0))
	mkThermos(zf, V(-26.8, prY + 1.35, 75.3), COL_RED)
	local sRT = mkDeco(zf, "JadwalRT04", V(4.2, 2.2, 0.14), faceCF(V(-26.5, prY + 4.8, 83.2), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
	addSign(sRT, Enum.NormalId.Front, "JADWAL RONDA RT 04", "SENIN: PAK SLAMET • SELASA: KANG DADANG • RABU: PAK YONO", COL_EMERALD, C3(255, 250, 224), COL_YELLOW)
	addBulb(zf, "LampuPosRonda", V(-30.0, prY + 6.4, 77.5), 1.4, C3(255, 214, 134), 0.38, 16, COL_EMERALD)
	addNpc(zf, "WargaRonda_Catur1", "warga_ronda", V(-30.0, prY + 0.06, 76.0), V(-26.0, prY + 0.06, 76.0), "sit_lesehan", SK_T, C3(72, 118, 86), C3(48, 52, 56))
	addNpc(zf, "WargaRonda_Catur2", "bapak_tagihan", V(-26.0, prY + 0.06, 76.0), V(-30.0, prY + 0.06, 76.0), "sit_lesehan", SK_D, C3(218, 174, 112), C3(52, 48, 44), { prop = "cup" })

	local pm = landmarks and landmarks:FindFirstChild("Poskamling_GgMelati")
	mkPart(zf, "PelataranMelati", V(18.0, 0.28, 16.5), CF(-155.2, 0.06, 88.0), COL_CONC, M.Cobblestone, 0, true)
	if pm and pm:IsA("Model") then
		rotModelY(pm, 0, nil, 0.20) -- seat flush on PelataranMelati (topY=0.20) even after fix_02 grounding!
	end
	local pmY = rayY(-154.0, 88.0, 6.0, 2.05, pm)
	if pmY < 0.8 or pmY > 3.6 then pmY = 2.05 end
	mkKentongan(zf, V(-159.4, pmY + 4.2, 83.2))
	mkTable(zf, "MejaCaturMelati", V(-154.2, pmY, 88.0), 2.4, 1.35, 2.6, COL_WOOD, false)
	mkChess(zf, V(-154.2, pmY + 1.35, 88.0))
	mkThermos(zf, V(-154.2, pmY + 1.35, 86.6), COL_BLUE)
	local sM = mkDeco(zf, "JadwalMelati", V(4.0, 2.0, 0.14), faceCF(V(-150.2, pmY + 4.4, 88.0), V(-1, 0, 0)), COL_BLUE, M.SmoothPlastic)
	addSign(sM, Enum.NormalId.Front, "POSKAMLING GG. MELATI", "TAMU WAJIB LAPOR • JAGA KEAMANAN WARGA", COL_BLUE, C3(255, 250, 224), COL_YELLOW)
	addBulb(zf, "LampuPoskamling", V(-154.0, pmY + 6.0, 88.0), 1.2, C3(255, 214, 134), 0.38, 15, COL_BLUE)
	addNpc(zf, "Petugas_PoskamlingMelati", "warga_ronda", V(-156.2, pmY + 0.06, 88.0), V(-165.0, pmY + 0.06, 88.0), "sit_lesehan", SK_T, C3(58, 128, 76), C3(46, 56, 48), { prop = "cup" })
	stats.zones += 1
end

-- =========================================================================
-- 10. RUKO AGEN GALON & ELPIJI (-118, 96) & RUKO FOTOCOPY & LAUNDRY (-68, 96)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_RukoUtara"; zf.Parent = root
	local ry = 0.20

	local agenM = landmarks and landmarks:FindFirstChild("RukoAgenGalonDanElpiji")
	if agenM then
		local oldP = agenM:FindFirstChild("PapanNamaUsaha")
		if oldP and oldP:IsA("BasePart") then
			oldP.Transparency = 1
]======])
return string.format("FIX_03_P3_STAGED: %d/90860 bytes -> run fix_03_p4.luau next", written)
