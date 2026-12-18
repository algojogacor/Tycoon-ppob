--!strict
-- tools/prepublish_audit/fix_03_p4.luau (Chunk 4/4 of fix_03_lively_interiors.luau, stateless Edit-mode safe)
-- Stages slice [79315..90860] into ServerStorage._AuditStage_03 and executes+cleans up.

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
local written = writeSlice(mod, 79315, [======[
			for _, g in ipairs(oldP:GetChildren()) do if g:IsA("SurfaceGui") then g.Enabled = false end end
		end
	end
	local hasNorthApron = roadsFolder and roadsFolder:FindFirstChild("PelataranRukoUtaraBarat", true) ~= nil
	if not hasNorthApron then
		mkPart(zf, "ApronAgenGalon", V(36.0, 0.28, 4.2), CF(-118.0, ry - 0.14, 82.3), COL_CONC, M.Concrete, 0, true)
	end
	local aSign = mkDeco(zf, "SpandukAgenPakHendra", V(26.0, 2.3, 0.22), faceCF(V(-118.0, 11.4, 83.2), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
	addSign(aSign, Enum.NormalId.Front, "AGEN AIR GALON & GAS MELON PAK HENDRA", "ISI ULANG GALON Rp6.000 • GAS MELON 3KG Rp22.000 • ANTAR CEPAT", COL_EMERALD, C3(255, 250, 224), COL_YELLOW, COL_YELLOW)

	-- Bay 1: 8 Blue 19L Water Gallons
	mkPart(zf, "RakGalon1", V(8.2, 0.24, 2.4), CF(-129.5, ry + 0.35, 86.4), COL_TEAK, M.WoodPlanks, 0, true)
	mkDeco(zf, "RakGalon2", V(8.2, 0.22, 2.0), CF(-129.5, ry + 2.35, 86.6), COL_TEAK, M.WoodPlanks)
	for i = 0, 4 do mkGalon(zf, V(-132.7 + i * 1.6, ry + 0.48, 86.3)) end
	for i = 0, 2 do mkGalon(zf, V(-131.5 + i * 2.0, ry + 2.46, 86.6)) end

	-- Bay 2: Order Counter, Hand-Truck (`Troli Galon`), Pak Hendra & Customer
	mkTable(zf, "MejaAgenGalon", V(-118.0, ry, 86.2), 5.6, 2.8, 2.2, COL_WOOD, true)
	mkDeco(zf, "BukuAgen", V(1.1, 0.14, 0.9), CF(-118.8, ry + 2.88, 86.1), COL_BLUE, M.SmoothPlastic)
	local pA = mkDeco(zf, "HargaAgen", V(4.2, 1.35, 0.14), faceCF(V(-118.0, ry + 1.65, 85.05), V(0, 0, -1)), COL_BLUE, M.SmoothPlastic)
	addSign(pA, Enum.NormalId.Front, "GALON Rp6K • GAS 3KG Rp22K", "TERIMA PESAN ANTAR GANG", COL_BLUE, C3(255, 252, 236), COL_YELLOW)
	mkDeco(zf, "RangkaTroli", V(1.2, 3.6, 0.14), CF(-113.8, ry + 1.9, 85.4) * ANG(rad(-12), 0, 0), COL_RED, M.Metal)
	mkDeco(zf, "PlatTroli", V(1.3, 0.12, 1.1), CF(-113.8, ry + 0.32, 84.7), COL_IRON, M.Metal)
	mkGalon(zf, V(-113.8, ry + 0.40, 84.8))

	-- Bay 3: 9 Green 3kg LPG Melon Cylinders
	mkPart(zf, "RakGas", V(8.2, 0.26, 2.4), CF(-106.5, ry + 0.35, 86.4), COL_IRON, M.Metal, 0, true)
	for i = 0, 4 do mkLPG(zf, V(-109.7 + i * 1.6, ry + 0.48, 86.3)) end
	for i = 0, 3 do mkLPG(zf, V(-108.9 + i * 1.6, ry + 1.92, 86.5)) end
	local gW = mkDeco(zf, "PapanGas", V(4.8, 1.2, 0.14), faceCF(V(-106.5, ry + 5.2, 84.8), V(0, 0, -1)), COL_YELLOW, M.SmoothPlastic)
	addSign(gW, Enum.NormalId.Front, "STOK GAS 3KG PENUH", "DILARANG MEROKOK DI AREA GAS", COL_YELLOW, C3(162, 28, 22))
	addBulb(zf, "LampuAgen_1", V(-126.0, 6.2, 85.4), 0.9, C3(255, 238, 198), 0.38, 16, COL_EMERALD)
	addBulb(zf, "LampuAgen_2", V(-110.0, 6.2, 85.4), 0.9, C3(255, 238, 198), 0.38, 16, COL_EMERALD)
	addNpc(zf, "PakHendra_AgenGalon", "bapak_tagihan", V(-118.0, ry, 87.8), V(-118.0, ry, 80.0), "idle_friendly", SK_T, COL_EMERALD, C3(48, 52, 60), { prop = "clipboard" })
	addNpc(zf, "Pembeli_AgenGalon", "ibu_token", V(-118.0, ry, 83.2), V(-118.0, ry, 87.5), "point_order", SK_W, C3(232, 134, 96), C3(54, 48, 56), { longSleeve = true, hijab = C3(246, 224, 192) })

	-- RukoFotocopyDanLaundry (-68, 96): entry apron (only if fix_02 apron absent), paper reams, laundry baskets, bench & 3 posed R15s
	if not hasNorthApron then
		mkPart(zf, "ApronFotocopy", V(40.0, 0.28, 4.6), CF(-68.0, ry - 0.14, 79.8), COL_CONC, M.Concrete, 0, true)
	end
	for i = 0, 2 do mkDeco(zf, "RimA4_" .. i, V(1.1, 0.85, 1.5), CF(-83.5, ry + 0.65 + i * 0.86, 84.2) * ANG(0, rad(i * 6), 0), C3(248, 248, 244), M.SmoothPlastic) end
	local fcS = mkDeco(zf, "AFrameFotocopy", V(2.6, 3.0, 0.22), faceCF(V(-85.0, ry + 1.5, 80.5), V(0, 0, -1)), COL_YELLOW, M.SmoothPlastic)
	addSign(fcS, Enum.NormalId.Front, "FOTOCOPY & PRINT", "JILID • SCAN • ATK LENGKAP", COL_YELLOW, C3(36, 44, 52), COL_RED)
	for i, col in ipairs({ C3(224, 92, 118), C3(72, 168, 214), C3(242, 206, 78) }) do
		mkDeco(zf, "Keranjang_" .. i, V(1.8, 1.0, 1.5), CF(-54.8 + (i - 1) * 2.1, ry + 0.72, 84.0), C3(232, 238, 244), M.SmoothPlastic)
		mkDeco(zf, "BajuLipat_" .. i, V(1.5, 0.55, 1.2), CF(-54.8 + (i - 1) * 2.1, ry + 1.38, 84.0), col, M.Fabric)
	end
	mkTable(zf, "BangkuRuko", V(-68.0, ry, 80.8), 5.6, 1.45, 1.6, COL_BLUE, true)
	addNpc(zf, "Petugas_Fotocopy", "karyawan_qris", V(-77.5, ry + 0.45, 92.2), V(-77.5, ry + 0.45, 82.0), "work_desk", SK_L, C3(242, 186, 44), C3(48, 54, 64))
	addNpc(zf, "Petugas_Laundry", "ibu_token", V(-58.2, ry + 0.45, 91.5), V(-58.2, ry + 0.45, 82.0), "work_desk", SK_W, C3(58, 152, 214), C3(46, 52, 64), { longSleeve = true, hijab = C3(224, 242, 252) })
	addNpc(zf, "Pelanggan_RukoUtara", "bocil_topup", V(-68.0, ry + 1.46, 80.8), V(-68.0, ry + 1.46, 72.0), "sit_wait", SK_W, C3(82, 178, 124), C3(48, 56, 68), { prop = "bag" })
	stats.zones += 1
end

-- =========================================================================
-- 11. HALTE ANGKOT ALUN-ALUN (Locked dynamically to LantaiHalte.CFrame)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_HalteAngkot"; zf.Parent = root
	local halte = roadsFolder and roadsFolder:FindFirstChild("HalteAngkot_AlunAlun")
	local lantai = halte and halte:FindFirstChild("LantaiHalte")
	local bangku = halte and halte:FindFirstChild("BangkuHalte")
	local hCf = if lantai and lantai:IsA("BasePart") then lantai.CFrame * CF(0, lantai.Size.Y * 0.5, 0) else CF(33.5, 0.62, 33.5) * ANG(0, rad(-135), 0)

	local rb = mkDeco(zf, "PapanTrayekHalte", V(8.2, 2.8, 0.14), hCf * CF(0, 4.15, 2.28), COL_CREAM, M.SmoothPlastic)
	addSign(rb, Enum.NormalId.Front, "TRAYEK ANGKOT KAMPUNG HARAPAN", "01 PASAR RAKYAT • 02 BALAI DESA • 03 TERMINAL KOTA • TARIF Rp4.000", C3(28, 92, 152), C3(255, 252, 232), COL_YELLOW, COL_GOLD)
	mkPart(zf, "TiangStopAngkot", V(0.24, 6.4, 0.24), hCf * CF(-6.6, 3.2, -2.0), COL_GOLD, M.Metal, 0, true)
	local ss = mkDeco(zf, "RambuStop", V(2.2, 2.2, 0.16), hCf * CF(-6.6, 6.2, -2.0), COL_BLUE, M.SmoothPlastic)
	addSign(ss, Enum.NormalId.Front, "STOP", "ANGKOT", COL_BLUE, C3(255, 255, 255), COL_YELLOW, C3(255, 255, 255))
	addSign(ss, Enum.NormalId.Back, "STOP", "ANGKOT", COL_BLUE, C3(255, 255, 255), COL_YELLOW, C3(255, 255, 255))
	mkCyl(zf, "TongSampahHalte", 0.56, 1.75, hCf * CF(6.4, 0.875, 1.4), COL_EMERALD, M.Metal)
	addBulb(zf, "LampuHalte", (hCf * CF(0, 6.95, 0)).Position, 0.55, C3(255, 238, 196), 0.35, 14, COL_EMERALD)

	local sPos = if bangku and bangku:IsA("BasePart") then (bangku.CFrame * CF(-2.2, bangku.Size.Y * 0.5, -0.1)).Position else (hCf * CF(-2.2, 1.56, 1.2)).Position
	addNpc(zf, "PenumpangHalte_Duduk", "ibu_token", sPos, (hCf * CF(-2.2, 1.56, -6.0)).Position, "sit_wait", SK_W, C3(238, 132, 86), C3(52, 54, 62), { longSleeve = true, hijab = C3(246, 224, 184), prop = "bag" })
	addNpc(zf, "PenumpangHalte_Berdiri", "karyawan_qris", (hCf * CF(3.6, 0, -1.0)).Position, (hCf * CF(3.6, 0, -8.0)).Position, "idle_friendly", SK_L, C3(72, 148, 206), C3(46, 52, 62))
	stats.zones += 1
end

-- =========================================================================
-- 12. ALL 3 SAUNG PETANI (Utara, Selatan, TerasAtas)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_SaungPetani"; zf.Parent = root
	local sawah = riverFolder and riverFolder:FindFirstChild("SawahTeraseringKampung")
	for idx, sc in ipairs({
		{ name = "SaungPetani_Utara", fb = V(296, 0.45, 20), npc = "IbuPetani_AntarBekal", off = V(1.8, 0, 1.8) },
		{ name = "SaungPetani_Selatan", fb = V(296, 0.55, -120), npc = nil, off = Vector3.zero },
		{ name = "SaungPetani_TerasAtas", fb = V(324, 1.75, 172), npc = "Petani_IstirahatSaungAtas", off = V(0.4, 0, 0.8) },
	}) do
		local sm = sawah and sawah:FindFirstChild(sc.name)
		local dek = sm and sm:FindFirstChild("DekSaung")
		local bp = sc.fb
		if dek and dek:IsA("BasePart") then
			local dA, dB = partMinMax(dek)
			bp = V((dA.X + dB.X) * 0.5 + 1.4, dB.Y, (dA.Z + dB.Z) * 0.5)
		end
		local mp = bp + V(0.6, 0, 0)
		mkDeco(zf, "TikarSaung_" .. idx, V(6.4, 0.06, 5.6), CF(mp + V(0, 0.03, 0)), COL_PANDAN, M.Fabric)
		mkDeco(zf, "LisTikarSaung_" .. idx, V(6.5, 0.04, 0.22), CF(mp + V(0, 0.05, 2.75)), COL_EMERALD, M.Fabric)
		mkThermos(zf, mp + V(-1.4, 0.06, -1.2), COL_GREEN)
		mkDeco(zf, "Kendi_" .. idx, V(0.75, 0.82, 0.75), CF(mp + V(-2.2, 0.45, 0.4)), C3(168, 92, 54), M.Concrete, 0, Enum.PartType.Ball)
		mkCyl(zf, "LeherKendi_" .. idx, 0.16, 0.35, CF(mp + V(-2.2, 0.96, 0.4)), C3(168, 92, 54), M.Concrete)
		mkDeco(zf, "BesekBekal_" .. idx, V(1.15, 0.62, 1.15), CF(mp + V(0.2, 0.37, -1.4)), COL_BAMBOO, M.WoodPlanks)
		mkCyl(zf, "Caping1_" .. idx, 0.95, 0.14, CF(mp + V(1.8, 0.14, -1.5)), COL_BAMBOO, M.WoodPlanks)
		mkCyl(zf, "Caping2_" .. idx, 0.62, 0.18, CF(mp + V(1.8, 0.28, -1.5)), C3(172, 138, 76), M.WoodPlanks)
		mkCyl(zf, "Caping3_" .. idx, 0.28, 0.20, CF(mp + V(1.8, 0.44, -1.5)), C3(154, 118, 62), M.WoodPlanks)
		mkBasket(zf, mp + V(2.2, 0.06, 1.6), C3(224, 198, 72), 0.42)
		addBulb(zf, "LenteraSaung_" .. idx, mp + V(0, 6.2, 0), 1.4, C3(255, 206, 126), 0.32, 14, COL_IRON)

		if sc.npc then
			addNpc(zf, sc.npc, if idx == 1 then "ibu_token" else "bapak_tagihan", mp + sc.off + V(0, 0.08, 0), mp + V(-6.0, 0.08, 0), "sit_lesehan", SK_D, if idx == 1 then C3(228, 126, 86) else C3(186, 214, 152), C3(58, 52, 46), { longSleeve = (idx == 1), hijab = if idx == 1 then C3(244, 224, 182) else nil, prop = "cup" })
		end
	end
	stats.zones += 1
end

root.Parent = env

-- Final Self-Verification Gate (includes R15 limb height >= 3.05 & HRP proximity <= 5.5 check!)
local badScr, badLgt, badAnc, badHum, badRigHeightCount = 0, 0, 0, 0, 0
local minRigH, maxLimbHrp = math.huge, 0
for _, d in ipairs(root:GetDescendants()) do
	if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
		badScr += 1; d:Destroy()
	elseif d:IsA("Light") and d.Brightness > 0.45 then
		badLgt += 1; d.Brightness = 0.42
	elseif d:IsA("BasePart") and not d.Anchored then
		badAnc += 1; d.Anchored = true
	elseif d:IsA("Humanoid") then
		if d.EvaluateStateMachine then badHum += 1; d.EvaluateStateMachine = false end
		local mdl = d.Parent
		if mdl and mdl:IsA("Model") then
			local hrp = mdl:FindFirstChild("HumanoidRootPart")
			local rMinY, rMaxY, maxDist = math.huge, -math.huge, 0
			for _, sub in ipairs(mdl:GetDescendants()) do
				if sub:IsA("BasePart") and LIMBS[sub.Name] then
					local a, b = partMinMax(sub)
					if a.Y < rMinY then rMinY = a.Y end
					if b.Y > rMaxY then rMaxY = b.Y end
					if hrp and hrp:IsA("BasePart") then
						local hDist = math.sqrt((sub.Position.X - hrp.Position.X) ^ 2 + (sub.Position.Z - hrp.Position.Z) ^ 2)
						if hDist > maxDist then maxDist = hDist end
					end
				end
			end
			local rigH = if rMinY < math.huge then (rMaxY - rMinY) else 0
			if rigH < minRigH then minRigH = rigH end
			if maxDist > maxLimbHrp then maxLimbHrp = maxDist end
			if rigH < 3.05 or maxDist > 5.5 then
				badRigHeightCount += 1
			end
		end
	end
end
stats.badRigHeightCount = badRigHeightCount
assert(badRigHeightCount == 0, string.format("[fix_03] R15 pose gate failed: badRigHeightCount=%d (minH=%.2f, maxLimbHrp=%.2f)", badRigHeightCount, minRigH, maxLimbHrp))

return string.format(
	"FIX_03_LIVELY_INTERIORS DONE: zones=%d, createdParts=%d, warmLights=%d (all<=0.42), posedR15=%d (badRigHeightCount=%d, minRigH=%.2f, maxLimbHrp=%.2f), oriented=[%s], hollowed=[%s], auditErr(scr=%d,lgt=%d,anc=%d,hum=%d).",
	stats.zones, stats.parts, stats.lights, stats.npcs, badRigHeightCount,
	if minRigH < math.huge then minRigH else 0, maxLimbHrp,
	table.concat(stats.oriented, ", "), table.concat(stats.hollowed, ", "),
	badScr, badLgt, badAnc, badHum
)
]======])

local function fnv1a32(s: string): number
	local h = 0x811C9DC5
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		-- Exact 32-bit FNV-1a multiply by 16777619 (0x01000193) avoiding float53 precision loss
		local lo = bit32.band(h, 0xFFFF)
		local hi = bit32.rshift(h, 16)
		local mulLo = bit32.band(lo * 0x01000193, 0xFFFFFFFF)
		local mulHi = bit32.band(hi * 0x01000193, 0xFFFF)
		h = bit32.band(mulLo + bit32.lshift(mulHi, 16), 0xFFFFFFFF)
	end
	return h
end

local assembled = (mod :: any).Source :: string
if #assembled ~= 90860 then
	mod:Destroy()
	error(string.format("FIX_03_LEN_MISMATCH: got %d expected 90860", #assembled))
end
local gotHash = fnv1a32(assembled)
if gotHash ~= 1633831582 then
	mod:Destroy()
	error(string.format("FIX_03_HASH_MISMATCH: got 0x%08X expected 0x61624A9E", gotHash))
end

local runMod = mod:Clone()
runMod.Name = "_AuditExec_03_" .. tostring(math.floor(os.clock() * 1000))
runMod.Parent = ServerStorage
mod:Destroy()

local okExec, result = pcall(require, runMod)
runMod:Destroy()

-- Extra sweep: ensure zero temporary staging/exec ModuleScripts remain
for _, ch in ipairs(ServerStorage:GetChildren()) do
	if ch.Name == STAGE_NAME or string.find(ch.Name, "_AuditExec_03_", 1, true) then
		ch:Destroy()
	end
end

if not okExec then
	error("FIX_03_EXEC_FAILED: " .. tostring(result))
end
return tostring(result)
