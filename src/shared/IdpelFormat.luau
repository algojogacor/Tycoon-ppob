--!strict
-- IdpelFormat.luau
-- Modul murni (bebas ketergantungan Roblox API) untuk format, generator persisten per warga,
-- pemetaan wilayah Surabaya / Kab. Malang (siap ekspansi PDAM seluruh Indonesia),
-- deteksi otomatis prefix portal PPOB, validasi format diegetik, token PLN 20 digit,
-- Virtual Account BPJS, dan migrasi data lama tanpa kehilangan progres.

local IdpelFormat = {}

export type RegionSpec = {
	id: string,
	code: string,
	areaCode: string,
	label: string,
	pdamLength: number,
	pdamAreaPrefixes: { string },
}

export type GangPlnUnit = {
	gangIndex: number,
	gangName: string,
	primary: string, -- 54xxx (mayoritas Jawa Timur)
	legacy: string, -- 51xxx (pelanggan lama <= 15%)
}

export type OperatorSpec = {
	id: string,
	name: string,
	prefixes: { string },
}

export type ValidationResult = {
	ok: boolean,
	errorCode: string?,
	cashierMessage: string?,
	customerCorrection: string?,
}

-- Registry wilayah modular (siap ditambah kode kota/kabupaten PDAM seluruh Indonesia)
IdpelFormat.Regions = {
	surabaya = {
		id = "surabaya",
		code = "3578",
		areaCode = "031",
		label = "Kota Surabaya",
		pdamLength = 8,
		pdamAreaPrefixes = { "01", "02", "04", "05", "41", "42", "49" },
	},
	kab_malang = {
		id = "kab_malang",
		code = "3507",
		areaCode = "0341",
		label = "Kab. Malang",
		pdamLength = 7,
		pdamAreaPrefixes = { "01", "02", "03", "04", "05", "06", "07", "08" },
	},
} :: { [string]: RegionSpec }

-- Kode unit pelaksana PLN UID Jawa Timur per gang (konsisten untuk Plot 1..6)
IdpelFormat.GangPlnUnits = {
	[1] = { gangIndex = 1, gangName = "Gg. Masjid", primary = "54101", legacy = "51143" },
	[2] = { gangIndex = 2, gangName = "Gg. Kenanga", primary = "54102", legacy = "51202" },
	[3] = { gangIndex = 3, gangName = "Gg. Sawah", primary = "54201", legacy = "51211" },
	[4] = { gangIndex = 4, gangName = "Gg. Mawar", primary = "54202", legacy = "51212" },
	[5] = { gangIndex = 5, gangName = "Gg. Cempaka", primary = "54301", legacy = "51261" },
	[6] = { gangIndex = 6, gangName = "Gg. Melati", primary = "54302", legacy = "51151" },
} :: { [number]: GangPlnUnit }

-- Nama parodi aman Roblox dengan prefix asli Indonesia 1:1
IdpelFormat.Operators = {
	{
		id = "telkomsip",
		name = "Telkomsip",
		prefixes = { "0811", "0812", "0813", "0821", "0822", "0823", "0851", "0852", "0853" },
	},
	{
		id = "indosatya",
		name = "Indosatya",
		prefixes = { "0814", "0815", "0816", "0855", "0856", "0857", "0858" },
	},
	{
		id = "xlink",
		name = "X-Link",
		prefixes = { "0817", "0818", "0819", "0859", "0877", "0878" },
	},
	{
		id = "trisel",
		name = "TriSel",
		prefixes = { "0895", "0896", "0897", "0898", "0899" },
	},
	{
		id = "smartpren",
		name = "SmartPren",
		prefixes = { "0881", "0882", "0883", "0884", "0885", "0886", "0887", "0888", "0889" },
	},
	{
		id = "aksis",
		name = "Aksis",
		prefixes = { "0831", "0832", "0833", "0838" },
	},
} :: { OperatorSpec }

local OPERATOR_BY_PREFIX: { [string]: OperatorSpec } = {}
local ALL_MOBILE_PREFIXES: { string } = {}
for _, op in ipairs(IdpelFormat.Operators) do
	for _, pfx in ipairs(op.prefixes) do
		OPERATOR_BY_PREFIX[pfx] = op
		table.insert(ALL_MOBILE_PREFIXES, pfx)
	end
end

local PRODUCT_ALIASES: { [string]: string } = {
	token_listrik = "pln_prepaid",
	pln_token = "pln_prepaid",
	pln_prepaid = "pln_prepaid",
	tagihan_pln = "pln_postpaid",
	pln_postpaid = "pln_postpaid",
	pdam = "pdam_kota",
	pdam_kota = "pdam_kota",
	pdam_surabaya = "pdam_kota",
	pdam_kab = "pdam_kab",
	pdam_malang = "pdam_kab",
	wifi = "wifi",
	indihome = "wifi",
	indirumah = "wifi",
	telepon_rumah = "telepon_rumah",
	telkom = "telepon_rumah",
	bpjs = "bpjs",
	gas_pgn = "gas_pgn",
	pgn = "gas_pgn",
	pulsa = "pulsa",
	topup_ewallet = "topup_ewallet",
	ewallet = "topup_ewallet",
	transfer_bank = "transfer_bank",
	paket_cod = "transfer_bank",
	cicilan = "cicilan",
	pbb = "pbb",
	kolektif = "kolektif",
}

local VALID_PLN_PREFIX_SET: { [string]: boolean } = {
	["54"] = true,
	["51"] = true,
}

local WIFI_PRIMARY_PREFIXES = { "121", "122", "125" } -- mayoritas 12x
local WIFI_ALT_PREFIXES = { "151", "152" } -- sebagian kecil Jatim 15x

local function stripDigits(raw: string?): string
	if typeof(raw) ~= "string" then
		return ""
	end
	return (string.gsub(raw, "%D", ""))
end

local function normalizeWargaKey(name: string?): string
	local s = string.lower(tostring(name or "warga"))
	s = string.gsub(s, "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	s = string.gsub(s, "%s+", " ")
	if s == "" then
		return "warga"
	end
	return s
end

-- Hash FNV-1a 32-bit murni Luau (deterministik lintas server & headless)
function IdpelFormat.hashString(str: string): number
	local h = 2166136261
	for i = 1, #str do
		h = bit32.bxor(h, string.byte(str, i))
		local lo = (h % 65536) * 0x0193
		local hi = (math.floor(h / 65536) * 0x0193) % 65536
		local shift24 = (h % 256) * 16777216
		h = (lo + hi * 65536 + shift24) % 4294967296
	end
	return math.abs(math.floor(h))
end

local function makeDeterministicDigits(seedStr: string, count: number): string
	local out = table.create(count)
	local state = IdpelFormat.hashString(seedStr)
	for i = 1, count do
		-- Campur indeks agar tidak ada pola berulang antar digit
		state = IdpelFormat.hashString(seedStr .. "#" .. tostring(i) .. ":" .. tostring(state))
		out[i] = tostring(state % 10)
	end
	return table.concat(out, "")
end

function IdpelFormat.canonicalProductId(rawId: string?): string
	if typeof(rawId) ~= "string" then
		return "pln_postpaid"
	end
	local low = string.lower(string.match(rawId, "^%s*(.-)%s*$") or "")
	return PRODUCT_ALIASES[low] or low
end

function IdpelFormat.getGangPlnUnit(gangIndex: number?): GangPlnUnit
	local idx = if typeof(gangIndex) == "number" and gangIndex >= 1 and gangIndex <= 6
		then math.floor(gangIndex)
		else 1
	return IdpelFormat.GangPlnUnits[idx] or IdpelFormat.GangPlnUnits[1]
end

function IdpelFormat.getOperatorByMobile(rawNumber: string?): OperatorSpec?
	local clean = stripDigits(rawNumber)
	if #clean < 4 then
		return nil
	end
	local pfx4 = string.sub(clean, 1, 4)
	return OPERATOR_BY_PREFIX[pfx4]
end

function IdpelFormat.getDifferentOperator(trueOpId: string, seedNum: number): OperatorSpec
	local others: { OperatorSpec } = {}
	for _, op in ipairs(IdpelFormat.Operators) do
		if op.id ~= trueOpId then
			table.insert(others, op)
		end
	end
	if #others == 0 then
		return IdpelFormat.Operators[1]
	end
	return others[(math.abs(math.floor(seedNum)) % #others) + 1]
end

-- Konversi 13 digit kartu BPJS (000xxxxxxxxxx) -> 16 digit Virtual Account (88888 + 11 digit terakhir)
function IdpelFormat.toBpjsVirtualAccount(card13: string?): string
	local clean = stripDigits(card13)
	if #clean == 16 and string.sub(clean, 1, 5) == "88888" then
		return clean
	end
	if #clean == 13 then
		return "88888" .. string.sub(clean, 3, 13)
	end
	if #clean > 11 then
		return "88888" .. string.sub(clean, #clean - 10, #clean)
	end
	return "88888" .. string.rep("0", math.max(0, 11 - #clean)) .. clean
end

-- Konversi balik VA BPJS 16 digit (88888...) -> 13 digit kartu bila cocok dengan kartu target
function IdpelFormat.isBpjsVaMatch(inputDigits: string, targetCard13: string): boolean
	local inClean = stripDigits(inputDigits)
	local cardClean = stripDigits(targetCard13)
	if #inClean == 16 and string.sub(inClean, 1, 5) == "88888" and #cardClean == 13 then
		return inClean == IdpelFormat.toBpjsVirtualAccount(cardClean)
	end
	return false
end

-- Generator nomor token listrik 20 digit deterministik, dikelompokkan 4-4-4-4-4
function IdpelFormat.generatePlnToken20(seedStr: string): string
	local digits = makeDeterministicDigits("PLN_TOKEN_20|" .. tostring(seedStr), 20)
	local groups = {
		string.sub(digits, 1, 4),
		string.sub(digits, 5, 8),
		string.sub(digits, 9, 12),
		string.sub(digits, 13, 16),
		string.sub(digits, 17, 20),
	}
	return table.concat(groups, "-")
end

-- Generator nomor pelanggan persisten per warga & layanan (konsisten lintas kunjungan)
function IdpelFormat.generatePersistentIdpel(wargaName: string?, productId: string?, gangIndex: number?): string
	local prod = IdpelFormat.canonicalProductId(productId)
	local wKey = normalizeWargaKey(wargaName)
	local unit = IdpelFormat.getGangPlnUnit(gangIndex)
	local hBase = IdpelFormat.hashString(wKey .. "|" .. prod .. "|g" .. tostring(unit.gangIndex))

	if prod == "pln_postpaid" or prod == "kolektif" then
		-- Maks ~14% pelanggan lama berawalan 51xxx, sisanya >=86% awalan 54xxx mengikuti unit gang
		local isLegacy = (IdpelFormat.hashString(wKey .. "|pln_legacy") % 100) < 14
		local pfx5 = if isLegacy then unit.legacy else unit.primary
		return pfx5 .. makeDeterministicDigits(wKey .. "|pln_post|" .. pfx5, 7)
	elseif prod == "pln_prepaid" then
		local isLegacy = (IdpelFormat.hashString(wKey .. "|pln_legacy") % 100) < 14
		local pfx5 = if isLegacy then unit.legacy else unit.primary
		return pfx5 .. makeDeterministicDigits(wKey .. "|pln_pre|" .. pfx5, 6)
	elseif prod == "pdam_kota" then
		local sby = IdpelFormat.Regions.surabaya
		local pfx2 = sby.pdamAreaPrefixes[((unit.gangIndex - 1 + (hBase % 4)) % #sby.pdamAreaPrefixes) + 1]
		-- Prefix Surabaya berawalan 0 (mis. 01/02/04/05 seperti 01042047) memakai 8 digit, sisanya 7 digit
		local tailLen = if string.sub(pfx2, 1, 1) == "0" then 6 else 5
		return pfx2 .. makeDeterministicDigits(wKey .. "|pdam_sby|" .. pfx2, tailLen)
	elseif prod == "pdam_kab" then
		local mlg = IdpelFormat.Regions.kab_malang
		local pfx2 = mlg.pdamAreaPrefixes[(hBase % #mlg.pdamAreaPrefixes) + 1]
		return pfx2 .. makeDeterministicDigits(wKey .. "|pdam_mlg|" .. pfx2, 5)
	elseif prod == "wifi" then
		-- Mayoritas (~82%) 12x, sebagian kecil (~18%) 15x Jatim, total 12 digit, tidak pernah 031
		local useAlt = (hBase % 100) < 18
		local pool = if useAlt then WIFI_ALT_PREFIXES else WIFI_PRIMARY_PREFIXES
		local pfx3 = pool[(IdpelFormat.hashString(wKey .. "|wifi_pfx") % #pool) + 1]
		return pfx3 .. makeDeterministicDigits(wKey .. "|wifi|" .. pfx3, 9)
	elseif prod == "telepon_rumah" then
		-- Kode area Surabaya 031 + 7 atau 8 digit (tidak tertukar dengan WiFi 12x)
		local tailLen = if (hBase % 3) == 0 then 8 else 7
		local firstLead = tostring(5 + (hBase % 4)) -- 5/6/7/8 khas landline Surabaya
		return "031-" .. firstLead .. makeDeterministicDigits(wKey .. "|telp_sby", tailLen - 1)
	elseif prod == "bpjs" then
		-- 13 digit diawali 000
		return "000" .. makeDeterministicDigits(wKey .. "|bpjs", 10)
	elseif prod == "gas_pgn" then
		-- 8-10 digit diawali 00
		local totalLen = 8 + (hBase % 3) -- 8, 9, atau 10 digit
		return "00" .. makeDeterministicDigits(wKey .. "|gas_pgn", totalLen - 2)
	elseif prod == "pulsa" or prod == "topup_ewallet" then
		local pfx4 = ALL_MOBILE_PREFIXES[(IdpelFormat.hashString(wKey .. "|hp_op") % #ALL_MOBILE_PREFIXES) + 1]
		local totalLen = 11 + (hBase % 3) -- 11, 12, atau 13 digit
		return pfx4 .. makeDeterministicDigits(wKey .. "|hp|" .. pfx4, totalLen - 4)
	elseif prod == "pbb" then
		-- 14 digit NOP Kab. Malang diawali kode wilayah Kemendagri Jatim 35 + Kab. Malang 07
		return "3507" .. makeDeterministicDigits(wKey .. "|pbb_mlg", 10)
	elseif prod == "transfer_bank" then
		return "880" .. makeDeterministicDigits(wKey .. "|tf_bkh", 7)
	elseif prod == "cicilan" then
		return "440" .. makeDeterministicDigits(wKey .. "|cicil", 9)
	end

	return "54101" .. makeDeterministicDigits(wKey .. "|" .. prod, 7)
end

-- Pemformat tampilan diegetik di kertas/kartu/struk/layar
function IdpelFormat.formatForDisplay(productId: string?, rawIdpel: string?): string
	local prod = IdpelFormat.canonicalProductId(productId)
	local clean = stripDigits(rawIdpel)
	if clean == "" then
		return "-"
	end
	local len = #clean

	if prod == "telepon_rumah" or (len >= 10 and len <= 11 and string.sub(clean, 1, 3) == "031") then
		return string.sub(clean, 1, 3) .. "-" .. string.sub(clean, 4, len)
	elseif prod == "pdam_kota" or prod == "pdam_kab" then
		if len == 8 then
			return string.sub(clean, 1, 4) .. " " .. string.sub(clean, 5, 8)
		elseif len == 7 then
			return string.sub(clean, 1, 3) .. " " .. string.sub(clean, 4, 7)
		end
	elseif prod == "pln_postpaid" or prod == "kolektif" then
		if len == 12 then
			return string.sub(clean, 1, 4) .. " " .. string.sub(clean, 5, 8) .. " " .. string.sub(clean, 9, 12)
		end
	elseif prod == "pln_prepaid" then
		if len == 11 then
			return string.sub(clean, 1, 4) .. " " .. string.sub(clean, 5, 8) .. " " .. string.sub(clean, 9, 11)
		end
	elseif prod == "wifi" then
		if len == 12 then
			return string.sub(clean, 1, 4) .. " " .. string.sub(clean, 5, 8) .. " " .. string.sub(clean, 9, 12)
		end
	elseif prod == "bpjs" then
		if len == 16 and string.sub(clean, 1, 5) == "88888" then
			return string.sub(clean, 1, 5)
				.. " "
				.. string.sub(clean, 6, 9)
				.. " "
				.. string.sub(clean, 10, 13)
				.. " "
				.. string.sub(clean, 14, 16)
		elseif len == 13 then
			return string.sub(clean, 1, 4)
				.. " "
				.. string.sub(clean, 5, 8)
				.. " "
				.. string.sub(clean, 9, 12)
				.. " "
				.. string.sub(clean, 13, 13)
		end
	elseif prod == "gas_pgn" then
		if len == 8 then
			return string.sub(clean, 1, 4) .. " " .. string.sub(clean, 5, 8)
		elseif len == 9 then
			return string.sub(clean, 1, 4) .. " " .. string.sub(clean, 5, 9)
		elseif len == 10 then
			return string.sub(clean, 1, 4) .. " " .. string.sub(clean, 5, 8) .. " " .. string.sub(clean, 9, 10)
		end
	elseif prod == "pulsa" or prod == "topup_ewallet" then
		if len >= 11 and len <= 13 then
			return string.sub(clean, 1, 4) .. "-" .. string.sub(clean, 5, 8) .. "-" .. string.sub(clean, 9, len)
		end
	elseif prod == "pbb" then
		if len == 14 then
			return string.sub(clean, 1, 4)
				.. " "
				.. string.sub(clean, 5, 8)
				.. " "
				.. string.sub(clean, 9, 12)
				.. " "
				.. string.sub(clean, 13, 14)
		end
	end

	-- Fallback umum berkelompok 4 digit
	local parts: { string } = {}
	local idx = 1
	while idx <= len do
		local endIdx = math.min(idx + 3, len)
		table.insert(parts, string.sub(clean, idx, endIdx))
		idx = endIdx + 1
	end
	return table.concat(parts, " ")
end

-- Deteksi otomatis layanan ala portal PPOB asli saat kasir mengetik awalan nomor.
-- Mengembalikan nil bila ambigu (mis. 7 digit PDAM Surabaya vs Kab. Malang) agar kasir memilih manual.
function IdpelFormat.detectProductFromInput(rawInput: string?, currentProductId: string?): string?
	local clean = stripDigits(rawInput)
	local len = #clean
	if len < 4 then
		return nil
	end
	local cur = if typeof(currentProductId) == "string" then IdpelFormat.canonicalProductId(currentProductId) else ""
	local pfx2 = string.sub(clean, 1, 2)
	local pfx3 = string.sub(clean, 1, 3)
	local pfx4 = string.sub(clean, 1, 4)

	-- Jangan pernah mengarahkan nomor telepon rumah 031/0341 ke WiFi
	if pfx3 == "031" or pfx4 == "0341" then
		return nil
	end

	-- PLN Jawa Timur (54xx / 51xx): 11 digit = Token Prabayar, 12 digit = Tagihan Pascabayar
	if VALID_PLN_PREFIX_SET[pfx2] then
		if cur == "kolektif" then
			return "kolektif"
		end
		if len == 11 then
			return "pln_prepaid"
		elseif len >= 12 then
			return "pln_postpaid"
		end
		if cur == "pln_prepaid" or cur == "pln_postpaid" then
			return cur
		end
		return "pln_postpaid"
	end

	-- BPJS Kesehatan: 000xxx (13 digit) atau VA 88888xxx (16 digit)
	if (len >= 5 and pfx3 == "000") or (len >= 5 and string.sub(clean, 1, 5) == "88888") then
		return "bpjs"
	end

	-- IndiRumah / WiFi: 12x atau 15x
	if pfx2 == "12" or pfx2 == "15" then
		return "wifi"
	end

	-- Nomor HP Indonesia: 08xx dengan prefix operator valid
	if pfx2 == "08" and OPERATOR_BY_PREFIX[pfx4] ~= nil then
		if cur == "topup_ewallet" then
			return "topup_ewallet"
		end
		return "pulsa"
	end

	-- PBB Kab. Malang (3507...), Cicilan (440...), Transfer Bank (880...)
	if pfx4 == "3507" then
		return "pbb"
	elseif pfx3 == "440" then
		return "cicilan"
	elseif pfx3 == "880" then
		return "transfer_bank"
	end

	-- 7 digit PDAM sengaja tidak dipaksa otomatis (kasir memilih Kota Surabaya / Kab. Malang)
	return nil
end

-- Validasi format diegetik per layanan (tanpa bahasa developer)
function IdpelFormat.validateInput(productId: string?, rawInput: string?): (boolean, string?, string?, string?)
	local prod = IdpelFormat.canonicalProductId(productId)
	local rawStr = tostring(rawInput or "")
	local clean = stripDigits(rawStr)
	local len = #clean

	if len == 0 then
		return false,
			"FORMAT_EMPTY",
			"Nomornya masih kosong, ketik dulu nomor dari kertas atau ucapan warga ya.",
			"Eh belum diketik nomornya ya Mas/Mbak, ini nomor saya."
	end

	if prod == "pln_postpaid" or prod == "kolektif" then
		local pfx2 = string.sub(clean, 1, 2)
		if len < 12 then
			return false,
				"FORMAT_SHORT",
				string.format("Nomornya kurang digit, Mas/Mbak (%d dari 12 angka). Cek lagi IDPEL listriknya ya.", len),
				"Oh, nomornya kurang digit ya Mas/Mbak. Itu IDPEL listrik pascabayar 12 angka."
		elseif len > 12 then
			return false,
				"FORMAT_LONG",
				string.format("Nomornya kelebihan digit (%d angka). IDPEL listrik pascabayar harus 12 angka.", len),
				"Kayaknya kelebihan angka deh Mas/Mbak, coba dihitung pas 12 digit ya."
		elseif not VALID_PLN_PREFIX_SET[pfx2] then
			return false,
				"FORMAT_PREFIX",
				string.format("Awalan %s bukan kode listrik wilayah Surabaya/Jatim (umumnya 54 atau 51). Cek lagi layanan atau angkanya.", pfx2),
				"Wah salah awalannya tuh Mas/Mbak, meteran listrik sini awalannya 54 atau 51."
		end
		return true, nil, nil, nil
	elseif prod == "pln_prepaid" then
		local pfx2 = string.sub(clean, 1, 2)
		if len < 11 then
			return false,
				"FORMAT_SHORT",
				string.format("Nomor meter kurang digit (%d dari 11 angka). Cek lagi nomor meteran token ya.", len),
				"Nomor meteran tokennya kurang digit Mas/Mbak, biasanya 11 angka."
		elseif len > 11 then
			return false,
				"FORMAT_LONG",
				string.format("Nomor meter kelebihan digit (%d angka). Untuk token prabayar 11 angka (12 angka itu pascabayar).", len),
				"Kelebihan angka Mas/Mbak, kalau token prabayar cuma 11 digit."
		elseif not VALID_PLN_PREFIX_SET[pfx2] then
			return false,
				"FORMAT_PREFIX",
				string.format("Awalan %s bukan kode meteran wilayah Surabaya/Jatim (umumnya 54 atau 51).", pfx2),
				"Salah catat awalan kali Mas/Mbak, nomor meter di sini depannya 54 atau 51."
		end
		return true, nil, nil, nil
	elseif prod == "pdam_kota" or prod == "pdam_kab" then
		local regionLabel = if prod == "pdam_kota" then "PDAM Kota Surabaya" else "PDAM Kab. Malang"
		if len < 7 then
			return false,
				"FORMAT_SHORT",
				string.format("Nomor %s kurang digit (%d angka, harusnya 7-8 angka). Cek nomor lengkap di struk lama atau kartunya ya.", regionLabel, len),
				"Oh iya, tadi saya cuma sebut belakangnya. Nomor lengkapnya 7-8 angka, ada di struk bulan lalu atau kartu saya."
		elseif len > 8 then
			return false,
				"FORMAT_LONG",
				string.format("Nomor %s kebanyakan digit (%d angka). Format PDAM daerah kita 7-8 angka saja.", regionLabel, len),
				"Kepanjangan itu Mas/Mbak, nomor air PDAM saya cuma 7 sampai 8 digit."
		end
		return true, nil, nil, nil
	elseif prod == "wifi" then
		if string.sub(clean, 1, 3) == "031" then
			return false,
				"FORMAT_PREFIX",
				"Awalan 031- itu nomor telepon rumah, bukan nomor internet IndiRumah (12 angka awalan 1).",
				"Eh itu nomor telepon rumah saya (031-), kalau WiFi IndiRumah yang 12 angka depannya 1 ya."
		elseif len < 12 then
			return false,
				"FORMAT_SHORT",
				string.format("Nomor internet IndiRumah kurang digit (%d dari 12 angka).", len),
				"Kurang digit Mas/Mbak, nomor IndiRumah itu 12 angka."
		elseif len > 12 then
			return false,
				"FORMAT_LONG",
				string.format("Nomor internet IndiRumah kelebihan digit (%d angka). Harusnya 12 angka.", len),
				"Kelebihan angka Mas/Mbak, nomor WiFi saya 12 angka aja."
		elseif string.sub(clean, 1, 1) ~= "1" then
			return false,
				"FORMAT_PREFIX",
				"Nomor internet IndiRumah harus diawali angka 1 (umumnya 12x).",
				"Salah depannya Mas/Mbak, nomor IndiRumah saya diawali angka 1."
		end
		return true, nil, nil, nil
	elseif prod == "telepon_rumah" then
		if string.sub(clean, 1, 3) ~= "031" then
			return false,
				"FORMAT_PREFIX",
				"Nomor telepon rumah Surabaya harus diawali kode area 031-.",
				"Lupa kode areanya Mas/Mbak, telepon rumah Surabaya pakai 031-."
		elseif len < 10 then
			return false,
				"FORMAT_SHORT",
				"Nomor telepon rumah kurang digit (kode area 031 diikuti 7-8 angka).",
				"Nomor teleponnya kurang lengkap Mas/Mbak, setelah 031- ada 7 atau 8 angka."
		elseif len > 11 then
			return false,
				"FORMAT_LONG",
				"Nomor telepon rumah kebanyakan digit (maksimal 031- dan 8 angka).",
				"Kebanyakan angka Mas/Mbak, telepon rumah paling banyak 031- plus 8 digit."
		end
		return true, nil, nil, nil
	elseif prod == "bpjs" then
		local isVa = string.sub(clean, 1, 5) == "88888"
		if isVa then
			if len ~= 16 then
				return false,
					"FORMAT_LENGTH",
					string.format("Nomor VA BPJS harus 16 angka (88888 + 11 digit terakhir kartu). Sekarang %d angka.", len),
					"Nomor VA BPJS itu 88888 diikuti 11 angka belakang kartu ya Mas/Mbak."
			end
			return true, nil, nil, nil
		end
		if len < 13 then
			return false,
				"FORMAT_SHORT",
				string.format("Nomor kartu BPJS kurang digit (%d dari 13 angka).", len),
				"Nomor kartu BPJS-nya kurang digit Mas/Mbak, pasnya 13 angka."
		elseif len > 13 then
			return false,
				"FORMAT_LONG",
				string.format("Nomor kartu BPJS kelebihan digit (%d angka). Gunakan 13 angka (atau VA 16 angka awalan 88888).", len),
				"Kebanyakan digit Mas/Mbak, kartu BPJS 13 angka (kalau VA pakai 88888)."
		elseif string.sub(clean, 1, 3) ~= "000" then
			return false,
				"FORMAT_PREFIX",
				"Nomor kartu BPJS harus diawali 000 (atau 88888 bila bayar lewat Virtual Account).",
				"Awalan kartu BPJS saya 000 Mas/Mbak, bukan itu."
		end
		return true, nil, nil, nil
	elseif prod == "gas_pgn" then
		if len < 8 or len > 10 then
			return false,
				"FORMAT_LENGTH",
				string.format("ID pelanggan Gas PGNusa harus 8 sampai 10 angka (sekarang %d angka).", len),
				"Nomor gas PGNusa saya antara 8 sampai 10 angka ya Mas/Mbak."
		elseif string.sub(clean, 1, 2) ~= "00" then
			return false,
				"FORMAT_PREFIX",
				"ID pelanggan Gas PGNusa harus diawali 00.",
				"ID gas PGNusa depannya 00 ya Mas/Mbak."
		end
		return true, nil, nil, nil
	elseif prod == "pulsa" or prod == "topup_ewallet" then
		if string.sub(clean, 1, 2) ~= "08" then
			return false,
				"FORMAT_PREFIX",
				"Nomor HP harus diawali 08.",
				"Awalan nomor HP-nya 08 ya Mas/Mbak."
		elseif len < 11 then
			return false,
				"FORMAT_SHORT",
				string.format("Nomor HP kurang digit (%d angka, minimal 11 angka).", len),
				"Nomor HP-nya kurang digit Mas/Mbak, coba cek lagi."
		elseif len > 13 then
			return false,
				"FORMAT_LONG",
				string.format("Nomor HP kelebihan digit (%d angka, maksimal 13 angka).", len),
				"Kelebihan angka Mas/Mbak, nomor HP paling panjang 13 digit."
		elseif IdpelFormat.getOperatorByMobile(clean) == nil then
			local pfx4 = string.sub(clean, 1, 4)
			return false,
				"FORMAT_PREFIX",
				string.format("Awalan %s tidak dikenal sebagai kartu operator seluler. Periksa 4 angka pertamanya ya.", pfx4),
				"Waduh awalan " .. pfx4 .. " kayaknya salah catat deh Mas/Mbak, cek ulang nomor HP saya ya."
		end
		return true, nil, nil, nil
	elseif prod == "pbb" then
		if len ~= 14 then
			return false,
				"FORMAT_LENGTH",
				string.format("NOP PBB Kab. Malang harus 14 angka (sekarang %d angka).", len),
				"Nomor PBB-nya 14 angka ya Mas/Mbak."
		elseif string.sub(clean, 1, 4) ~= "3507" then
			return false,
				"FORMAT_PREFIX",
				"NOP PBB Kab. Malang harus diawali 3507.",
				"Awalan NOP PBB Kabupaten Malang itu 3507 Mas/Mbak."
		end
		return true, nil, nil, nil
	elseif prod == "transfer_bank" then
		if len < 8 or len > 16 then
			return false,
				"FORMAT_LENGTH",
				"Nomor rekening transfer harus 8 sampai 16 angka.",
				"Nomor rekeningnya belum pas Mas/Mbak, cek ulang catatannya ya."
		end
		return true, nil, nil, nil
	elseif prod == "cicilan" then
		if len < 10 or len > 14 then
			return false,
				"FORMAT_LENGTH",
				"Nomor kontrak cicilan harus 10 sampai 14 angka.",
				"Nomor kontrak cicilannya kurang pas Mas/Mbak, coba cek lagi."
		end
		return true, nil, nil, nil
	end

	if len < 6 or len > 18 then
		return false,
			"FORMAT_LENGTH",
			"Jumlah angka nomor pelanggan belum sesuai. Periksa lagi catatan warga ya.",
			"Nomornya kayaknya belum pas Mas/Mbak, coba cek ulang."
	end
	return true, nil, nil, nil
end

-- Konversi bilangan rupiah bulat ke kalimat TERBILANG bahasa Indonesia huruf besar
local TERBILANG_ONES = { "", "SATU", "DUA", "TIGA", "EMPAT", "LIMA", "ENAM", "TUJUH", "DELAPAN", "SEMBILAN", "SEPULUH", "SEBELAS" }

local function terbilangWords(n: number): string
	if n < 12 then
		return TERBILANG_ONES[n + 1]
	elseif n < 20 then
		return TERBILANG_ONES[n - 10 + 1] .. " BELAS"
	elseif n < 100 then
		local p = math.floor(n / 10)
		local r = n % 10
		return TERBILANG_ONES[p + 1] .. " PULUH" .. (if r > 0 then (" " .. terbilangWords(r)) else "")
	elseif n < 200 then
		local r = n - 100
		return "SERATUS" .. (if r > 0 then (" " .. terbilangWords(r)) else "")
	elseif n < 1000 then
		local h = math.floor(n / 100)
		local r = n % 100
		return TERBILANG_ONES[h + 1] .. " RATUS" .. (if r > 0 then (" " .. terbilangWords(r)) else "")
	elseif n < 2000 then
		local r = n - 1000
		return "SERIBU" .. (if r > 0 then (" " .. terbilangWords(r)) else "")
	elseif n < 1000000 then
		local t = math.floor(n / 1000)
		local r = n % 1000
		return terbilangWords(t) .. " RIBU" .. (if r > 0 then (" " .. terbilangWords(r)) else "")
	elseif n < 1000000000 then
		local m = math.floor(n / 1000000)
		local r = n % 1000000
		return terbilangWords(m) .. " JUTA" .. (if r > 0 then (" " .. terbilangWords(r)) else "")
	elseif n < 1000000000000 then
		local b = math.floor(n / 1000000000)
		local r = n % 1000000000
		return terbilangWords(b) .. " MILIAR" .. (if r > 0 then (" " .. terbilangWords(r)) else "")
	end
	return tostring(n)
end

function IdpelFormat.toTerbilang(amount: number): string
	local n = math.floor(math.abs(tonumber(amount) or 0) + 0.5)
	if n == 0 then
		return "NOL RUPIAH"
	end
	return terbilangWords(n) .. " RUPIAH"
end

local RECEIPT_MONTH_SHORT = { "JAN", "FEB", "MAR", "APR", "MEI", "JUN", "JUL", "AGU", "SEP", "OKT", "NOV", "DES" }
local PLN_TARIF_LIST = { "R1/900 VA", "R1/1300 VA", "R1/2200 VA", "R1M/900 VA", "S2/4400 VA", "B1/2200 VA" }
local PDAM_TARIF_LIST = { "1.4", "2.1", "2.3", "3.1" }
local STREET_LIST_SBY = {
	"GG. HARAPAN 2 NO. 14",
	"GG. MASJID 1A NO. 08",
	"JL. KETINTANG BARU NO. 21",
	"GG. KENANGA 3 NO. 05",
	"GG. MELATI 2 NO. 17",
	"JL. WONOKROMO BARAT NO. 09",
}
local STREET_LIST_MLG = {
	"JL. KEPANJEN ASRI NO. 12",
	"GG. SAWAH INDAH NO. 06",
	"JL. LAWANG PERMAI NO. 19",
	"GG. MAWAR PUTIH NO. 03",
}

local function formatDotNumber(n: number): string
	local absVal = math.floor(math.abs(n) + 0.5)
	local raw = tostring(absVal)
	local parts: { string } = {}
	local len = #raw
	while len > 3 do
		table.insert(parts, 1, string.sub(raw, len - 2, len))
		len -= 3
	end
	table.insert(parts, 1, string.sub(raw, 1, len))
	return table.concat(parts, ".")
end

local function makeHexRef(seedStr: string, len: number): string
	local chars = "0123456789ABCDEF"
	local out = table.create(len)
	local st = IdpelFormat.hashString(seedStr)
	for i = 1, len do
		st = IdpelFormat.hashString(seedStr .. "|" .. tostring(i) .. "|" .. tostring(st))
		local idx = (st % 16) + 1
		out[i] = string.sub(chars, idx, idx)
	end
	return "NB" .. table.concat(out, "")
end

local function parseReceiptDate(dateKey: string?, isPrevMonth: boolean): (number, number, number)
	local y, m, d = 2026, 12, 19
	if typeof(dateKey) == "string" then
		local py, pm, pd = string.match(dateKey, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
		if py and pm and pd then
			y = tonumber(py) or y
			m = math.clamp(tonumber(pm) or m, 1, 12)
			d = math.clamp(tonumber(pd) or d, 1, 31)
		end
	end
	if isPrevMonth then
		m -= 1
		if m < 1 then
			m = 12
			y -= 1
		end
		d = 20
	end
	return y, m, d
end

export type ReceiptMetaParams = {
	productId: string?,
	idpel: string?,
	customerName: string?,
	nominalPokok: number?,
	loketAdmin: number?,
	totalBayar: number?,
	loketName: string?,
	dateKey: string?,
	timeLabel: string?,
	refSeed: string?,
	operatorName: string?,
	isPrevMonth: boolean?,
}

export type ReceiptMeta = {
	portalTag: string,
	title: string,
	idLabel: string,
	formattedIdpel: string,
	tarifDaya: string,
	tarifPdam: string,
	alamat: string,
	blTh: string,
	tglJatuhTempo: string,
	standMeterPln: string,
	standMeterPdam: string,
	standMeter: string,
	tagihanBlnIni: number,
	retKebersihan: number,
	denda: number,
	subTotal: number,
	loketAdmin: number,
	totalBayar: number,
	refCode: string,
	validityNotice: string,
	terbilang: string,
	printedAt: string,
	validationLine: string,
	isPdam: boolean,
	isPlnPost: boolean,
	isPlnPre: boolean,
}

-- Pembangun metadata struk otentik Surabaya / Kab. Malang (dipakai PrinterLoket & BerkasMeja struk bulan lalu)
-- Semua merek/domain/nama jalan fiktif aman Roblox (NUSABAYAR, bukan merek/PII asli).
function IdpelFormat.buildReceiptMeta(params: ReceiptMetaParams): ReceiptMeta
	local canonProd = IdpelFormat.canonicalProductId(params.productId)
	local cleanId = stripDigits(params.idpel)
	local isPrev = params.isPrevMonth == true
	local h = IdpelFormat.hashString(cleanId .. "|" .. canonProd .. (if isPrev then "|prev" else "|cur"))

	local y, m, d = parseReceiptDate(params.dateKey, isPrev)
	local monShort = RECEIPT_MONTH_SHORT[m] or "DES"
	local yy2 = string.sub(tostring(y), -2)
	local blTh = monShort .. yy2
	local tglJatuhTempo = string.format("16 - 30 %s %d", monShort, y)

	local isPdamSby = canonProd == "pdam_kota"
	local isPdamMlg = canonProd == "pdam_kab"
	local isPdam = isPdamSby or isPdamMlg
	local isPlnPost = canonProd == "pln_postpaid" or canonProd == "kolektif"
	local isPlnPre = canonProd == "pln_prepaid"

	local portalTag = if isPlnPost then "NUSABAYAR/PLN-PASCABAYAR"
		elseif isPlnPre then "NUSABAYAR/PLN-PRABAYAR"
		elseif isPdamSby then "NUSABAYAR/PDAM-SURABAYA"
		elseif isPdamMlg then "NUSABAYAR/PDAM-MALANG"
		elseif canonProd == "wifi" then "NUSABAYAR/WIFI-INDIRUMAH"
		elseif canonProd == "bpjs" then "NUSABAYAR/BPJS-KESEHATAN"
		elseif canonProd == "pulsa" then "NUSABAYAR/PULSA-SELULER"
		elseif canonProd == "topup_ewallet" then "NUSABAYAR/DOMPET-DIGITAL"
		elseif canonProd == "transfer_bank" then "NUSABAYAR/TRANSFER-BANK"
		elseif canonProd == "cicilan" then "NUSABAYAR/ANGSURAN"
		elseif canonProd == "pbb" then "NUSABAYAR/PBB-MALANG"
		else "NUSABAYAR/PPOB-UMUM"

	local title = if isPlnPost then "STRUK PEMBAYARAN TAGIHAN LISTRIK"
		elseif isPlnPre then "STRUK PEMBELIAN TOKEN LISTRIK"
		elseif isPdamSby then "STRUK BAYAR PDAM KOTA SURABAYA"
		elseif isPdamMlg then "STRUK BAYAR PDAM KAB. MALANG"
		elseif canonProd == "wifi" then "STRUK BAYAR WIFI INDIRUMAH"
		elseif canonProd == "bpjs" then "STRUK BAYAR IURAN BPJS KESEHATAN"
		elseif canonProd == "pulsa" then "STRUK ISI PULSA SELULER"
		elseif canonProd == "topup_ewallet" then "STRUK ISI DOMPET DIGITAL"
		elseif canonProd == "transfer_bank" then "BUKTI TRANSFER ANTAR BANK"
		elseif canonProd == "cicilan" then "STRUK ANGSURAN KENDARAAN"
		elseif canonProd == "pbb" then "BUKTI BAYAR PBB KAB. MALANG"
		else "STRUK PEMBAYARAN NUSABAYAR"

	local idLabel = if isPdam then "NOPEL/TRF"
		elseif isPlnPre then "NO METER"
		elseif canonProd == "bpjs" then "NO KARTU"
		elseif canonProd == "pbb" then "NOP PBB"
		elseif canonProd == "pulsa" or canonProd == "topup_ewallet" then "NO HP"
		elseif canonProd == "transfer_bank" then "NO REK"
		else "IDPEL"

	local formattedIdpel = IdpelFormat.formatForDisplay(canonProd, cleanId)
	local tarifDaya = PLN_TARIF_LIST[(IdpelFormat.hashString(cleanId .. "|trf") % #PLN_TARIF_LIST) + 1]
	local tarifPdam = PDAM_TARIF_LIST[(IdpelFormat.hashString(cleanId .. "|pdamtrf") % #PDAM_TARIF_LIST) + 1]
	local streetPool = if isPdamMlg or canonProd == "pbb" then STREET_LIST_MLG else STREET_LIST_SBY
	local alamat = streetPool[(IdpelFormat.hashString(cleanId .. "|addr") % #streetPool) + 1]

	-- Stand meter deterministik: bulan lalu lebih rendah dari bulan berjalan
	local basePln = 42000 + (IdpelFormat.hashString(cleanId .. "|smpln") % 40000)
	local stepPln = 110 + (h % 260)
	local plnPrev = if isPrev then (basePln - stepPln) else basePln
	local plnNext = plnPrev + stepPln
	local standMeterPln = string.format("%05d-%05d", math.max(10000, plnPrev), math.max(10001, plnNext))

	local basePdam = 3200 + (IdpelFormat.hashString(cleanId .. "|smpdam") % 5000)
	local stepPdam = 18 + (h % 95)
	local pdamPrev = if isPrev then (basePdam - stepPdam) else basePdam
	local pdamNext = pdamPrev + stepPdam
	local standMeterPdam = string.format("%08d - %08d", math.max(100, pdamPrev), math.max(101, pdamNext))

	-- Jika struk bulan lalu (isPrevMonth = true), nominal wajib independen dari tagihan bulan ini
	local nominalPokok: number
	local loketAdmin: number
	local totalBayar: number
	if isPrev then
		local prevH = IdpelFormat.hashString(cleanId .. "|" .. canonProd .. "|" .. blTh .. "|" .. tostring(params.refSeed or "prev_month"))
		if isPdam then
			nominalPokok = 34000 + ((prevH % 18) * 4500)
			loketAdmin = 2000
		elseif isPlnPost then
			nominalPokok = 54000 + ((prevH % 23) * 6000)
			loketAdmin = 3000
		elseif canonProd == "wifi" then
			nominalPokok = 175000 + ((prevH % 4) * 50000)
			loketAdmin = 2500
		elseif canonProd == "bpjs" then
			nominalPokok = 35000 * ((prevH % 4) + 1)
			loketAdmin = 2500
		else
			nominalPokok = 45000 + ((prevH % 10) * 15000)
			loketAdmin = 2500
		end
		totalBayar = nominalPokok + loketAdmin
	else
		local rawTot = math.max(0, math.floor((tonumber(params.totalBayar) or 0) + 0.5))
		loketAdmin = math.max(0, math.floor((tonumber(params.loketAdmin) or 0) + 0.5))
		if params.nominalPokok ~= nil then
			nominalPokok = math.max(0, math.floor((tonumber(params.nominalPokok) or 0) + 0.5))
			totalBayar = if rawTot > 0 then rawTot else (nominalPokok + loketAdmin)
		else
			totalBayar = rawTot
			nominalPokok = math.max(0, totalBayar - loketAdmin)
		end
	end

	local retKebersihan = if isPdam and nominalPokok > 2500 then 2500 else 0
	local denda = 0
	local tagihanBlnIni = math.max(0, nominalPokok - retKebersihan)
	local subTotal = tagihanBlnIni + retKebersihan + denda

	local validityNotice = if isPlnPost or isPlnPre then "Struk ini adalah bukti pembayaran listrik yang sah."
		elseif isPdamSby then "PDAM Kota Surabaya menyatakan struk ini bukti bayar sah."
		elseif isPdamMlg then "PDAM Kab. Malang menyatakan struk ini bukti bayar sah."
		else "NusaBayar menyatakan struk ini bukti pembayaran yang sah."

	local refCode = makeHexRef((params.refSeed or cleanId) .. "|" .. blTh .. "|" .. tostring(totalBayar), 16)
	local terbilang = "#" .. IdpelFormat.toTerbilang(totalBayar) .. "#"
	local loketNameClean = string.upper(if typeof(params.loketName) == "string" and params.loketName ~= "" then params.loketName else "LOKET BERKAH")
	local printedAt = loketNameClean .. " / NUSABAYAR PPOB"
	local timeClean = if typeof(params.timeLabel) == "string" and params.timeLabel ~= "" then params.timeLabel else (if isPrev then "19:18" else "09:20")
	local validationLine = string.format("%02d-%s-%d %s WIB / %s", d, monShort, y, timeClean, if isPrev then "ARSIP" else "ASLI")

	-- Pastikan helper dot formatter terpakai pada string siap cetak
	local _ = formatDotNumber(totalBayar)

	return {
		portalTag = portalTag,
		title = title,
		idLabel = idLabel,
		formattedIdpel = formattedIdpel,
		tarifDaya = tarifDaya,
		tarifPdam = tarifPdam,
		alamat = alamat,
		blTh = blTh,
		tglJatuhTempo = tglJatuhTempo,
		standMeterPln = standMeterPln,
		standMeterPdam = standMeterPdam,
		standMeter = if isPdam then standMeterPdam else standMeterPln,
		tagihanBlnIni = tagihanBlnIni,
		retKebersihan = retKebersihan,
		denda = denda,
		subTotal = subTotal,
		loketAdmin = loketAdmin,
		totalBayar = totalBayar,
		refCode = refCode,
		validityNotice = validityNotice,
		terbilang = terbilang,
		printedAt = printedAt,
		validationLine = validationLine,
		isPdam = isPdam,
		isPlnPost = isPlnPost,
		isPlnPre = isPlnPre,
	}
end

-- Migrasi nomor pelanggan lama (sekali jalan saat load save): pertahankan bila sudah valid,
-- ganti ke format Surabaya / Kab. Malang yang deterministik bila masih format lama acak.
function IdpelFormat.migrateIdpel(productId: string?, oldIdpel: string?, wargaName: string?, gangIndex: number?): string
	local ok = IdpelFormat.validateInput(productId, oldIdpel)
	if ok then
		local prod = IdpelFormat.canonicalProductId(productId)
		if prod == "telepon_rumah" then
			return IdpelFormat.formatForDisplay(prod, oldIdpel)
		end
		return stripDigits(oldIdpel)
	end
	return IdpelFormat.generatePersistentIdpel(wargaName or oldIdpel or "warga", productId, gangIndex or 1)
end

return IdpelFormat
