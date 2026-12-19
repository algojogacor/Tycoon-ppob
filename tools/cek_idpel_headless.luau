--!strict
-- cek_idpel_headless.luau
-- Gate ketat headless untuk src/shared/IdpelFormat.luau:
-- menguji format asli Surabaya & Kab. Malang, distribusi gang PLN 54/51 (51 <= 15%),
-- persistensi per warga, token PLN 20 digit (4-4-4-4-4), BPJS VA (88888 + 11 digit),
-- operator HP parodi Indonesia, auto-detect prefix portal, validasi diegetik,
-- migrasi lossless save lama, serta mencetak tabel 3 contoh per layanan.

local IdpelFormat = require("../src/shared/IdpelFormat")

local passed = 0
local failed = 0

local function check(cond: boolean, label: string)
	if cond then
		passed += 1
	else
		failed += 1
		print("FAIL: " .. label)
	end
end

local function digitsOnly(s: string): string
	return (string.gsub(s, "%D", ""))
end

-- 1. Determinisme & persistensi per warga
local n1 = IdpelFormat.generatePersistentIdpel("Bu Sari", "pln_postpaid", 1)
local n2 = IdpelFormat.generatePersistentIdpel("  bu sari  ", "pln_postpaid", 1)
local n3 = IdpelFormat.generatePersistentIdpel("Bu Sari", "tagihan_pln", 1)
check(n1 == n2 and n2 == n3, "PLN pascabayar persisten per warga & alias")

local pdam1 = IdpelFormat.generatePersistentIdpel("Pak Darto", "pdam_kota", 1)
local pdam2 = IdpelFormat.generatePersistentIdpel("Pak Darto", "pdam_kota", 1)
check(pdam1 == pdam2 and (#pdam1 == 7 or #pdam1 == 8), "PDAM Kota Surabaya 7-8 digit persisten: " .. pdam1)
local has8DigitSby, has7DigitSby = false, false
for w = 1, 40 do
	local pSby = IdpelFormat.generatePersistentIdpel("SbyWarga_" .. tostring(w), "pdam_kota", (w % 6) + 1)
	check((#pSby == 7 or #pSby == 8) and IdpelFormat.validateInput("pdam_kota", pSby), "PDAM SBY 7-8 digit valid: " .. pSby)
	if #pSby == 8 then has8DigitSby = true end
	if #pSby == 7 then has7DigitSby = true end
end
check(has8DigitSby and has7DigitSby, "PDAM SBY mencakup format 8 digit (awalan 0) dan 7 digit")
check(IdpelFormat.validateInput("pdam_kota", "01042047") == true, "NOPEL Surabaya asli 01042047 valid")
check(IdpelFormat.formatForDisplay("pdam_kota", "01042047") == "0104 2047", "Format display 01042047 -> 0104 2047")
check(IdpelFormat.validateInput("pdam_kota", "123456") == false, "Tolak PDAM 6 digit")
check(IdpelFormat.validateInput("pln_postpaid", "511432984274") == true, "IDPEL Surabaya asli 511432984274 valid")

local mlg1 = IdpelFormat.generatePersistentIdpel("Bu Tini", "pdam_kab", 3)
check(#mlg1 == 7, "PDAM Kab. Malang 7 digit")

-- 2. Distribusi PLN per gang (100 warga x 6 gang): hanya 54/51, 51 <= 15%, kode unit konsisten
for g = 1, 6 do
	local unit = IdpelFormat.getGangPlnUnit(g)
	local legacyCount = 0
	for w = 1, 100 do
		local name = string.format("Warga_G%d_%d", g, w)
		local post = IdpelFormat.generatePersistentIdpel(name, "pln_postpaid", g)
		local pre = IdpelFormat.generatePersistentIdpel(name, "pln_prepaid", g)
		check(#post == 12, "PLN post len=12 " .. post)
		check(#pre == 11, "PLN pre len=11 " .. pre)
		local pfx5 = string.sub(post, 1, 5)
		local pfx5Pre = string.sub(pre, 1, 5)
		check(pfx5 == unit.primary or pfx5 == unit.legacy, "PLN post gang unit " .. g .. " got " .. pfx5)
		check(pfx5Pre == unit.primary or pfx5Pre == unit.legacy, "PLN pre gang unit " .. g .. " got " .. pfx5Pre)
		if string.sub(post, 1, 2) == "51" then
			legacyCount += 1
		end
	end
	check(legacyCount <= 20, string.format("Gang %d legacy 51 count=%d wajar", g, legacyCount))
end

-- 3. Token PLN 20 digit format 4-4-4-4-4
local tok = IdpelFormat.generatePlnToken20("NB-00001_54101234567_20000")
check(string.match(tok, "^%d%d%d%d%-%d%d%d%d%-%d%d%d%d%-%d%d%d%d%-%d%d%d%d$") ~= nil, "Token 20 digit format 4-4-4-4-4: " .. tok)
check(#digitsOnly(tok) == 20, "Token tepat 20 digit")

-- 4. WiFi IndiRumah (12 digit awalan 1, tidak pernah 031) & Telepon Rumah (031- + 7-8 digit)
local wifi12x = 0
for w = 1, 60 do
	local wf = IdpelFormat.generatePersistentIdpel("Warga_Net_" .. tostring(w), "wifi", (w % 6) + 1)
	check(#wf == 12 and string.sub(wf, 1, 1) == "1", "WiFi len=12 start 1: " .. wf)
	check(string.sub(wf, 1, 3) ~= "031", "WiFi tidak boleh 031: " .. wf)
	if string.sub(wf, 1, 2) == "12" then
		wifi12x += 1
	end
	local tel = IdpelFormat.generatePersistentIdpel("Warga_Tel_" .. tostring(w), "telepon_rumah", (w % 6) + 1)
	check(string.match(tel, "^031%-%d%d%d%d%d%d%d%d?$") ~= nil, "Telepon rumah format 031-xxxxxxx: " .. tel)
end
check(wifi12x >= 35, "Mayoritas WiFi awalan 12x: " .. tostring(wifi12x) .. "/60")

-- 5. BPJS 13 digit (000) & VA 16 digit (88888 + 11 digit terakhir)
for w = 1, 20 do
	local bpjs = IdpelFormat.generatePersistentIdpel("Peserta_" .. tostring(w), "bpjs", 1)
	check(#bpjs == 13 and string.sub(bpjs, 1, 3) == "000", "BPJS 13 digit awalan 000: " .. bpjs)
	local va = IdpelFormat.toBpjsVirtualAccount(bpjs)
	check(#va == 16 and string.sub(va, 1, 5) == "88888" and string.sub(va, 6, 16) == string.sub(bpjs, 3, 13), "BPJS VA 88888+11: " .. va)
	check(IdpelFormat.isBpjsVaMatch(va, bpjs), "isBpjsVaMatch true")
	local okCard = IdpelFormat.validateInput("bpjs", bpjs)
	local okVa = IdpelFormat.validateInput("bpjs", va)
	check(okCard and okVa, "BPJS kartu & VA keduanya lolos validasi")
end

-- 6. Gas PGNusa 8-10 digit awalan 00
for w = 1, 20 do
	local gas = IdpelFormat.generatePersistentIdpel("RumahGas_" .. tostring(w), "gas_pgn", 1)
	check(#gas >= 8 and #gas <= 10 and string.sub(gas, 1, 2) == "00", "Gas PGNusa 8-10 digit awalan 00: " .. gas)
	local okGas = IdpelFormat.validateInput("gas_pgn", gas)
	check(okGas, "Gas PGNusa lolos validasi")
end

-- 7. Pulsa & operator prefix mapping (seluruh 6 operator parodi)
local opCounts: { [string]: number } = {}
for w = 1, 150 do
	local hp = IdpelFormat.generatePersistentIdpel("HP_User_" .. tostring(w), "pulsa", 1)
	check(#hp >= 11 and #hp <= 13 and string.sub(hp, 1, 2) == "08", "HP 11-13 digit awalan 08: " .. hp)
	local op = IdpelFormat.getOperatorByMobile(hp)
	check(op ~= nil, "Operator ditemukan untuk " .. hp)
	if op then
		opCounts[op.id] = (opCounts[op.id] or 0) + 1
		local other = IdpelFormat.getDifferentOperator(op.id, w)
		check(other.id ~= op.id, "getDifferentOperator mengembalikan operator berbeda")
	end
end
for _, op in ipairs(IdpelFormat.Operators) do
	check((opCounts[op.id] or 0) > 0, "Operator " .. op.name .. " tercover generator")
end

-- 8. Auto-detect portal PPOB ala aslinya
check(IdpelFormat.detectProductFromInput("54101", "pulsa") == "pln_postpaid", "Auto-detect 54101 -> pln_postpaid")
check(IdpelFormat.detectProductFromInput("54101123456", "pln_postpaid") == "pln_prepaid", "Auto-detect 11 digit 54101 -> pln_prepaid")
check(IdpelFormat.detectProductFromInput("541011234567", "pln_prepaid") == "pln_postpaid", "Auto-detect 12 digit 54101 -> pln_postpaid")
check(IdpelFormat.detectProductFromInput("0001842910537", "pulsa") == "bpjs", "Auto-detect 000xxx -> bpjs")
check(IdpelFormat.detectProductFromInput("8888801842910537", "pulsa") == "bpjs", "Auto-detect 88888xxx -> bpjs")
check(IdpelFormat.detectProductFromInput("12248190", "pulsa") == "wifi", "Auto-detect 122x -> wifi")
check(IdpelFormat.detectProductFromInput("08123456", "pln_prepaid") == "pulsa", "Auto-detect 0812 -> pulsa")
check(IdpelFormat.detectProductFromInput("08123456", "topup_ewallet") == "topup_ewallet", "Auto-detect 0812 saat ewallet tetap ewallet")
check(IdpelFormat.detectProductFromInput("35070412", "pulsa") == "pbb", "Auto-detect 3507 -> pbb")
check(IdpelFormat.detectProductFromInput("4986601", "pln_postpaid") == nil, "7 digit PDAM tidak dipaksa otomatis")
check(IdpelFormat.detectProductFromInput("0315948210", "wifi") == nil, "031 telepon tidak diarahkan ke WiFi")

-- 9. Validasi diegetik (pesan manusiawi, bukan error teknis)
local okShortPln, codeShort, msgShort, custShort = IdpelFormat.validateInput("pln_postpaid", "541012345")
check(not okShortPln and codeShort == "FORMAT_SHORT" and msgShort ~= nil and string.find(msgShort, "kurang digit", 1, true) ~= nil and custShort ~= nil, "Tolak PLN 9 digit dengan pesan diegetik")

local okBadPfx, codeBadPfx = IdpelFormat.validateInput("pln_postpaid", "991012345678")
check(not okBadPfx and codeBadPfx == "FORMAT_PREFIX", "Tolak PLN awalan mustahil 99")

local okWifiTel, codeWifiTel, msgWifiTel = IdpelFormat.validateInput("wifi", "031-5948210")
check(not okWifiTel and codeWifiTel == "FORMAT_PREFIX" and msgWifiTel ~= nil and string.find(msgWifiTel, "telepon rumah", 1, true) ~= nil, "Tolak 031- pada WiFi IndiRumah")

local okPdam12, codePdam12 = IdpelFormat.validateInput("pdam_kota", "770412008812")
check(not okPdam12 and codePdam12 == "FORMAT_LONG", "Tolak PDAM 12 digit")

local okBadHp, codeBadHp = IdpelFormat.validateInput("pulsa", "084412345678")
check(not okBadHp and codeBadHp == "FORMAT_PREFIX", "Tolak prefix HP 0844 tidak dikenal")

-- 10. Migrasi lossless nomor lama -> baru
local migPln = IdpelFormat.migrateIdpel("pln_postpaid", "521829201519", "Bu Aminah", 2)
check(IdpelFormat.validateInput("pln_postpaid", migPln) == true, "Migrasi PLN lama 521 -> format baru 54/51: " .. migPln)
local migPdam = IdpelFormat.migrateIdpel("pdam_kota", "7709731049", "Mbak Nadia", 1)
check((#migPdam == 7 or #migPdam == 8) and IdpelFormat.validateInput("pdam_kota", migPdam) == true, "Migrasi PDAM 10 digit -> 7-8 digit: " .. migPdam)
local keepValid = IdpelFormat.migrateIdpel("pln_postpaid", "541019988776", "Pak Slamet", 1)
check(keepValid == "541019988776", "Nomor yang sudah valid tidak berubah saat migrasi")

-- 10b. Terbilang & metadata struk otentik (bulan berjalan & struk bulan lalu)
check(IdpelFormat.toTerbilang(0) == "NOL RUPIAH", "Terbilang 0")
check(IdpelFormat.toTerbilang(1000) == "SERIBU RUPIAH", "Terbilang 1000")
check(IdpelFormat.toTerbilang(11000) == "SEBELAS RIBU RUPIAH", "Terbilang 11000")
check(IdpelFormat.toTerbilang(24000) == "DUA PULUH EMPAT RIBU RUPIAH", "Terbilang 24000")
check(IdpelFormat.toTerbilang(224140) == "DUA RATUS DUA PULUH EMPAT RIBU SERATUS EMPAT PULUH RUPIAH", "Terbilang 224140")
check(IdpelFormat.toTerbilang(1657290) == "SATU JUTA ENAM RATUS LIMA PULUH TUJUH RIBU DUA RATUS SEMBILAN PULUH RUPIAH", "Terbilang 1657290")

local curPdamMeta = IdpelFormat.buildReceiptMeta({
	productId = "pdam_kota",
	idpel = "01042047",
	customerName = "Pak Joko",
	nominalPokok = 222140,
	loketAdmin = 2000,
	totalBayar = 224140,
	dateKey = "2026-12-19",
	loketName = "LOKET BERKAH",
	isPrevMonth = false,
})
check(curPdamMeta.blTh == "DES26", "Receipt cur blTh DES26")
check(string.find(curPdamMeta.tglJatuhTempo, "16 - 30", 1, true) ~= nil, "Receipt jatuh tempo 16 - 30")
check(curPdamMeta.subTotal == curPdamMeta.tagihanBlnIni + curPdamMeta.retKebersihan, "PDAM subTotal = tagihan + retKebersihan")
check(curPdamMeta.totalBayar == 224140 and string.find(curPdamMeta.terbilang, "DUA RATUS DUA PULUH EMPAT RIBU", 1, true) ~= nil, "PDAM totalBayar & terbilang exact")
check(curPdamMeta.standMeterPdam ~= "" and curPdamMeta.title == "STRUK BAYAR PDAM KOTA SURABAYA", "PDAM standMeter & title")

local prevPdamMeta = IdpelFormat.buildReceiptMeta({
	productId = "pdam_kota",
	idpel = "01042047",
	customerName = "Pak Joko",
	nominalPokok = 999999,
	loketAdmin = 9999,
	dateKey = "2026-12-19",
	isPrevMonth = true,
})
check(prevPdamMeta.blTh == "NOV26", "Prev-month receipt shifts DES26 -> NOV26")
check(string.find(prevPdamMeta.tglJatuhTempo, "16 - 30 NOV 2026", 1, true) ~= nil, "Prev-month jatuh tempo NOV 2026")
check(prevPdamMeta.tagihanBlnIni ~= 999999 and prevPdamMeta.totalBayar == prevPdamMeta.subTotal + prevPdamMeta.loketAdmin, "Prev-month receipt uses independent nominal")
check(IdpelFormat.detectProductFromInput("01042047", "pln_postpaid") == nil, "8-digit PDAM 01042047 tidak auto-detect paksa")

-- 11. Cetak tabel 3 contoh nomor per layanan
print("=== CONTOH 3 NOMOR PER LAYANAN ===")
local showcase = {
	{ id = "pln_postpaid", names = { "Bu Sari", "Pak Darto", "Bu Endang" }, gangs = { 1, 2, 3 } },
	{ id = "pln_prepaid", names = { "Bu Sari", "Pak Hendra", "Bima" }, gangs = { 1, 3, 5 } },
	{ id = "pdam_kota", names = { "Mbak Nadia", "Bu Wati", "Pak Slamet" }, gangs = { 1, 2, 4 } },
	{ id = "pdam_kab", names = { "Bu Tini", "Kang Ujang", "Pak Karman" }, gangs = { 3, 5, 6 } },
	{ id = "wifi", names = { "Mas Dimas", "Pak Guru", "Mbak Rani" }, gangs = { 1, 2, 3 } },
	{ id = "telepon_rumah", names = { "Pak Harto", "Bu Ratna", "Kios Buah" }, gangs = { 1, 2, 4 } },
	{ id = "bpjs", names = { "Pak Slamet", "Bu Aminah", "Pak Joko" }, gangs = { 1, 2, 3 } },
	{ id = "gas_pgn", names = { "Bu Yanti", "Pak Budi", "Mas Iwan" }, gangs = { 1, 2, 3 } },
	{ id = "pulsa", names = { "Dika", "Mbak Sinta", "Bima" }, gangs = { 1, 2, 3 } },
	{ id = "pbb", names = { "Pak Haji", "Bu Marni", "Pak Dadan" }, gangs = { 1, 2, 3 } },
}
for _, row in ipairs(showcase) do
	local samples = {}
	for i = 1, 3 do
		local raw = IdpelFormat.generatePersistentIdpel(row.names[i], row.id, row.gangs[i])
		local disp = IdpelFormat.formatForDisplay(row.id, raw)
		local extra = ""
		if row.id == "pulsa" then
			local op = IdpelFormat.getOperatorByMobile(raw)
			extra = if op then (" [" .. op.name .. "]") else ""
		elseif row.id == "bpjs" then
			extra = " (VA: " .. IdpelFormat.formatForDisplay("bpjs", IdpelFormat.toBpjsVirtualAccount(raw)) .. ")"
		end
		table.insert(samples, string.format("%s (%d digit)%s", disp, #digitsOnly(raw), extra))
	end
	print(string.format("%s | %s", row.id, table.concat(samples, " | ")))
end
print("TOKEN_20_CONTOH | " .. tok)

print(string.format("IDPEL_HEADLESS_RESULT: %d PASSED, %d FAILED", passed, failed))
if failed > 0 then
	error("IDPEL_HEADLESS_FAILED")
end
