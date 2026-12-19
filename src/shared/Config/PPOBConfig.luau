--!strict
-- PPOBConfig.luau
-- Konfigurasi terpusat portal web fiktif "NusaBayar PPOB" (Fase 3).
-- Bebas merek/logo nyata: bank fiktif kampung, 11+ produk PPOB, booting per pc_level,
-- kurva adil biaya admin, captcha angka piksel 5x7, risiko salah IDPEL/kembalian, kolektif RT, & setor deposit.

export type FictionalBank = {
	id: string,
	code: string,
	name: string,
	shortName: string,
}

export type BootSpec = {
	level: number,
	durationSec: number,
	specLabel: string,
	biosNote: string,
}

export type ProductConfig = {
	id: string,
	displayName: string,
	shortLabel: string,
	category: string,
	searchKeywords: string,
	baseAdmin: number, -- biaya admin pusat/bank yang memotong saldo deposit
	defaultAdmin: number, -- biaya admin bawaan ke pelanggan (kelipatan Rp1.000)
	minAdmin: number,
	maxAdmin: number,
	cheapMax: number, -- <= cheapMax => Murah
	fairMax: number, -- <= fairMax => Wajar
	priceyMax: number, -- <= priceyMax => Agak Mahal; > priceyMax => Kemahalan
	idpelLength: number,
	idpelPrefix: string,
	unitLabel: string,
	decoyAmounts: { number },
	requiresTransferForm: boolean?,
	isCollective: boolean?,
	legacyServiceId: string?,
}

export type AdminTierId = "murah" | "wajar" | "agak_mahal" | "kemahalan"

export type AdminTierEval = {
	tier: AdminTierId,
	label: string,
	colorKey: string,
	margin: number,
	baseAdmin: number,
	loketAdmin: number,
	complainChance: number,
	walkoutChance: number,
	repPenalty: number,
	tipMult: number,
}

export type KolektifMember = {
	idpel: string,
	customerName: string,
	productId: string,
	period: string,
	nominalPokok: number,
}

export type KolektifGroup = {
	id: string,
	name: string,
	collectorName: string,
	rtLabel: string,
	items: { KolektifMember },
}

local PPOBConfig = {}

PPOBConfig.AppBrand = {
	Name = "NusaBayar PPOB",
	ShortName = "NusaBayar",
	Tagline = "Portal Loket Pembayaran Online Warga",
	DefaultUsername = "agen_harapan01",
	MaskedPassword = "••••••••",
	Version = "v3.2 Web",
}

PPOBConfig.InitialDepositBalance = 250000 -- Rp250.000 saldo deposit awal pemain
PPOBConfig.AdminFeeStep = 1000
PPOBConfig.TransferBeritaMaxLen = 18

PPOBConfig.FictionalBanks = {
	{
		id = "BKH",
		code = "011",
		name = "Bank Kampung Harapan",
		shortName = "BKH",
	},
	{
		id = "BNU",
		code = "022",
		name = "Bank Nusantara",
		shortName = "BNU",
	},
	{
		id = "BWS",
		code = "033",
		name = "Bank Warga Sejahtera",
		shortName = "BWS",
	},
	{
		id = "BSM",
		code = "044",
		name = "Bank Sawah Makmur",
		shortName = "BSM",
	},
} :: { FictionalBank }

PPOBConfig.RecipientCities = {
	"Kota Harapan",
	"Kab. Sukamaju",
	"Kota Tasikmalaya",
	"Kab. Garut",
	"Kota Bandung",
	"Kab. Ciamis",
	"Kota Cirebon",
	"Kab. Banyumas",
}

PPOBConfig.BootDurationByPCLevel = {
	[1] = {
		level = 1,
		durationSec = 3.2,
		specLabel = "PC Level 1 - Komputer Rakitan",
		biosNote = "Menyiapkan layar kerja...",
	},
	[2] = {
		level = 2,
		durationSec = 2.4,
		specLabel = "PC Level 2 - Komputer Tambahan Memori",
		biosNote = "Menghubungkan perangkat loket...",
	},
	[3] = {
		level = 3,
		durationSec = 1.7,
		specLabel = "PC Level 3 - Komputer Kantor",
		biosNote = "Membuka meja kerja...",
	},
	[4] = {
		level = 4,
		durationSec = 1.1,
		specLabel = "PC Level 4 - Komputer Layar Ganda",
		biosNote = "Menyalakan layar kasir...",
	},
	[5] = {
		level = 5,
		durationSec = 0.6,
		specLabel = "PC Level 5 - Komputer Kasir Utama",
		biosNote = "Siap digunakan...",
	},
} :: { [number]: BootSpec }

-- Durasi progress bar hijau "Proses Pembayaran" (cepat & responsif mengikuti pc_level)
PPOBConfig.PayProgressByPCLevel = {
	[1] = 1.35,
	[2] = 1.05,
	[3] = 0.80,
	[4] = 0.60,
	[5] = 0.45,
} :: { [number]: number }

PPOBConfig.Captcha = {
	NormalDigits = 4,
	TiredDigits = 5,
	Width = 5,
	Height = 7,
	NormalNoiseDensity = 0.14,
	TiredNoiseDensity = 0.28,
	NormalJitterDeg = 5,
	TiredJitterDeg = 14,
	ExpirySec = 300,
	PixelFont5x7 = {
		["0"] = { "01110", "10001", "10011", "10101", "11001", "10001", "01110" },
		["1"] = { "00100", "01100", "00100", "00100", "00100", "00100", "01110" },
		["2"] = { "01110", "10001", "00001", "00110", "01000", "10000", "11111" },
		["3"] = { "11110", "00001", "00001", "01110", "00001", "00001", "11110" },
		["4"] = { "00010", "00110", "01010", "10010", "11111", "00010", "00010" },
		["5"] = { "11111", "10000", "11110", "00001", "00001", "10001", "01110" },
		["6"] = { "01110", "10000", "10000", "11110", "10001", "10001", "01110" },
		["7"] = { "11111", "00001", "00010", "00100", "01000", "01000", "01000" },
		["8"] = { "01110", "10001", "10001", "01110", "10001", "10001", "01110" },
		["9"] = { "01110", "10001", "10001", "01111", "00001", "00001", "01110" },
	} :: { [string]: { string } },
}

PPOBConfig.ProductOrder = {
	"pln_prepaid",
	"pln_postpaid",
	"pdam_kota",
	"pdam_kab",
	"bpjs",
	"wifi",
	"pulsa",
	"transfer_bank",
	"kolektif",
	"cicilan",
	"pbb",
	"topup_ewallet",
}

PPOBConfig.Products = {
	pln_prepaid = {
		id = "pln_prepaid",
		displayName = "PLN Prabayar / Token Listrik",
		shortLabel = "TOKEN PLN",
		category = "Listrik",
		searchKeywords = "pln prabayar token listrik meteran pulsa listrik",
		baseAdmin = 1500,
		defaultAdmin = 4000,
		minAdmin = 2000,
		maxAdmin = 9000,
		cheapMax = 3000,
		fairMax = 5000,
		priceyMax = 6500,
		idpelLength = 11,
		idpelPrefix = "54101",
		unitLabel = "Token",
		decoyAmounts = { 20000, 50000, 100000 },
		legacyServiceId = "token_listrik",
	},
	pln_postpaid = {
		id = "pln_postpaid",
		displayName = "PLN Pascabayar / Tagihan Listrik",
		shortLabel = "TAGIHAN PLN",
		category = "Listrik",
		searchKeywords = "pln pascabayar tagihan listrik bulanan rekening listrik",
		baseAdmin = 2000,
		defaultAdmin = 5000,
		minAdmin = 2000,
		maxAdmin = 10000,
		cheapMax = 3500,
		fairMax = 5500,
		priceyMax = 7500,
		idpelLength = 12,
		idpelPrefix = "54101",
		unitLabel = "Bulan",
		decoyAmounts = { 48000, 65000, 85000, 112000 },
		legacyServiceId = "tagihan_pln",
	},
	pdam_kota = {
		id = "pdam_kota",
		displayName = "PDAM Kota Surabaya",
		shortLabel = "PDAM SBY",
		category = "Air (PDAM)",
		searchKeywords = "pdam kota surabaya air bersih ledeng pam surya sembada",
		baseAdmin = 2000,
		defaultAdmin = 5000,
		minAdmin = 2000,
		maxAdmin = 10000,
		cheapMax = 3500,
		fairMax = 5500,
		priceyMax = 7500,
		idpelLength = 8,
		idpelPrefix = "01",
		unitLabel = "Bulan",
		decoyAmounts = { 38000, 55000, 72000, 95000 },
		legacyServiceId = "pdam",
	},
	pdam_kab = {
		id = "pdam_kab",
		displayName = "PDAM Kab. Malang",
		shortLabel = "PDAM MLG",
		category = "Air (PDAM)",
		searchKeywords = "pdam kabupaten malang kanjuruhan desa air bersih ledeng",
		baseAdmin = 2000,
		defaultAdmin = 5000,
		minAdmin = 2000,
		maxAdmin = 10000,
		cheapMax = 3500,
		fairMax = 5500,
		priceyMax = 7500,
		idpelLength = 7,
		idpelPrefix = "04",
		unitLabel = "Bulan",
		decoyAmounts = { 32000, 46000, 64000, 82000 },
		legacyServiceId = "pdam_kab",
	},
	bpjs = {
		id = "bpjs",
		displayName = "BPJS Kesehatan",
		shortLabel = "BPJS",
		category = "Asuransi",
		searchKeywords = "bpjs kesehatan asuransi iuran warga",
		baseAdmin = 2500,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4000,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 13,
		idpelPrefix = "000",
		unitLabel = "Bulan",
		decoyAmounts = { 35000, 50000, 70000, 100000 },
		legacyServiceId = "bpjs",
	},
	wifi = {
		id = "wifi",
		displayName = "Internet & WiFi (IndiRumah)",
		shortLabel = "INDIRUMAH",
		category = "Internet & TV",
		searchKeywords = "wifi internet rumah indirumah fiber broadband tagihan net",
		baseAdmin = 2500,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4000,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 12,
		idpelPrefix = "122",
		unitLabel = "Bulan",
		decoyAmounts = { 95000, 125000, 150000 },
		legacyServiceId = "wifi",
	},
	pulsa = {
		id = "pulsa",
		displayName = "Pulsa & Paket Data",
		shortLabel = "PULSA",
		category = "Pulsa & Data",
		searchKeywords = "pulsa paket data kuota hp seluler telkomsip indosatya xlink trisel smartpren aksis",
		baseAdmin = 1000,
		defaultAdmin = 3000,
		minAdmin = 1000,
		maxAdmin = 8000,
		cheapMax = 2000,
		fairMax = 4000,
		priceyMax = 5500,
		idpelLength = 12,
		idpelPrefix = "0812",
		unitLabel = "Paket",
		decoyAmounts = { 10000, 20000, 25000, 50000 },
		legacyServiceId = "pulsa",
	},
	transfer_bank = {
		id = "transfer_bank",
		displayName = "Transfer Bank",
		shortLabel = "TRANSFER",
		category = "Finance & Transfer",
		searchKeywords = "transfer bank kirim uang rekening bkh bnu bws bsm",
		baseAdmin = 6500,
		defaultAdmin = 10000,
		minAdmin = 7000,
		maxAdmin = 25000,
		cheapMax = 9000,
		fairMax = 14000,
		priceyMax = 18000,
		idpelLength = 10,
		idpelPrefix = "880",
		unitLabel = "Transfer",
		decoyAmounts = { 50000, 100000, 150000 },
		requiresTransferForm = true,
		legacyServiceId = "transfer_bank",
	},
	kolektif = {
		id = "kolektif",
		displayName = "Pelunasan Kolektif Warga/RT",
		shortLabel = "KOLEKTIF",
		category = "Kolektif",
		searchKeywords = "kolektif rt pengepul kelompok rekap warga",
		baseAdmin = 3000,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4500,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 12,
		idpelPrefix = "54101",
		unitLabel = "Tagihan",
		decoyAmounts = { 35000, 48000, 62000 },
		isCollective = true,
		legacyServiceId = "kolektif",
	},
	cicilan = {
		id = "cicilan",
		displayName = "Cicilan Finance",
		shortLabel = "CICILAN",
		category = "Finance & Transfer",
		searchKeywords = "cicilan finance kredit motor angsuran multifinance",
		baseAdmin = 2500,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4000,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 12,
		idpelPrefix = "440",
		unitLabel = "Angsuran",
		decoyAmounts = { 75000, 105000, 135000 },
		legacyServiceId = "cicilan",
	},
	pbb = {
		id = "pbb",
		displayName = "PBB Kab. Malang",
		shortLabel = "PBB",
		category = "Pajak Daerah",
		searchKeywords = "pbb pajak bumi bangunan kabupaten malang daerah",
		baseAdmin = 2500,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4000,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 14,
		idpelPrefix = "3507",
		unitLabel = "SPPT",
		decoyAmounts = { 45000, 65000, 90000 },
		legacyServiceId = "pbb",
	},
	topup_ewallet = {
		id = "topup_ewallet",
		displayName = "Top-Up Dompet Digital",
		shortLabel = "DOMPET",
		category = "Dompet Digital",
		searchKeywords = "topup dompet digital ewallet e-wallet saldo",
		baseAdmin = 1500,
		defaultAdmin = 4000,
		minAdmin = 2000,
		maxAdmin = 9000,
		cheapMax = 3000,
		fairMax = 5000,
		priceyMax = 6500,
		idpelLength = 12,
		idpelPrefix = "0812",
		unitLabel = "Top-Up",
		decoyAmounts = { 20000, 30000, 50000, 100000 },
		legacyServiceId = "topup_ewallet",
	},
} :: { [string]: ProductConfig }

-- Peta alias ID layanan lama (M1/M2) -> ID produk kanonis NusaBayar PPOB
PPOBConfig.ProductAliases = {
	token_listrik = "pln_prepaid",
	pln_token = "pln_prepaid",
	pln_prepaid = "pln_prepaid",
	tagihan_pln = "pln_postpaid",
	pln_postpaid = "pln_postpaid",
	pdam = "pdam_kota",
	pdam_kota = "pdam_kota",
	pdam_kab = "pdam_kab",
	bpjs = "bpjs",
	wifi = "wifi",
	pulsa = "pulsa",
	transfer_bank = "transfer_bank",
	paket_cod = "transfer_bank",
	kolektif = "kolektif",
	cicilan = "cicilan",
	pbb = "pbb",
	topup_ewallet = "topup_ewallet",
	ewallet = "topup_ewallet",
} :: { [string]: string }

-- Kurva reaksi pelanggan terhadap biaya admin loket
PPOBConfig.AdminReaction = {
	MurahTipMult = 1.15,
	WajarTipMult = 1.0,
	AgakMahalComplainChance = 0.25,
	AgakMahalTipMult = 0.0,
	KemahalanWalkoutChance = 0.55,
	KemahalanRepPenalty = 1,
	KemahalanTipMult = 0.0,
	ComplainLines = {
		"Biaya adminnya agak mahal nih, lain kali turunin dikit ya...",
		"Waduh adminnya lumayan juga ya, ya sudah deh buru-buru.",
	},
	WalkoutLines = {
		"Wah biaya adminnya kemahalan banget! Mending bayar di sebelah aja deh!",
		"Astaga admin setinggi itu?! Batal aja ah, cari loket lain!",
	},
}

-- Bobot adil salah ketik IDPEL / salah produk (Item 11)
PPOBConfig.WrongIdpel = {
	NotFoundChance = 0.45, -- ~45% ERROR_NOT_FOUND (Rp0 rugi)
	WrongTargetChance = 0.55, -- ~55% WRONG_TARGET (Nama Pelanggan warga lain tampil jelas)
	WrongPaidPatiencePenalty = 12,
	RejectLines = {
		"Lho Mas/Mbak, kok struknya nama orang lain?! Nomor saya kan beda!",
		"Eh sebentar, itu bukan nama saya! Nomornya salah ketik tuh!",
	},
	DecoyCustomerNames = {
		"H. Ahmad Sudirman",
		"Ibu Komariah",
		"Bpk. Tatang Sutarman",
		"Siti Rahmawati",
		"Dede Kurniawan",
		"Hj. Aminah",
		"Bpk. Yayan Mulyana",
		"Neneng Rosita",
		"Bpk. Asep Saepudin",
		"Ibu Yuyun Wahyuni",
		"Kang Ujang Hidayat",
		"Ibu Lilis Suryani",
		"Bpk. Cecep Supriatna",
		"Mbak Ratih Permata",
		"Bpk. Hendri Gunawan",
		"Ibu Nani Kurniati",
		"Mas Agus Pratama",
		"Ibu Kokom Komalasari",
		"Bpk. Dedi Iskandar",
		"Teh Rina Marlina",
		"Bpk. Wawan Setiawan",
		"Ibu Tuti Alawiyah",
		"Mas Fajar Nugroho",
		"Ibu Rohayati",
	},
}

-- Bobot adil kembalian salah kasih (Item 12)
PPOBConfig.ChangeFairness = {
	OverchangeHonestChance = 0.60, -- ~60% jujur mengembalikan selisih lebih
	OverchangeKeepChance = 0.40, -- ~40% aji mumpung bawa pergi
	UnderchangeSmallMax = 2000,
	UnderchangeSmallChillChance = 0.35, -- <=Rp2rb cuek
	UnderchangeSmallAnnoyedChance = 0.35, -- <=Rp2rb kesal (-2..-4 Rep)
	UnderchangeSmallDemandChance = 0.30, -- <=Rp2rb menagih di tempat
	UnderchangeMidMax = 5000,
	UnderchangeMidAnnoyedChance = 0.45, -- Rp2.001..Rp5.000 kesal
	UnderchangeMidDemandChance = 0.55, -- Rp2.001..Rp5.000 menagih di tempat
	UnderchangeForceDemandAbove = 5000, -- >Rp5.000 100% menagih di tempat
	AnnoyedRepLossSmall = 2,
	AnnoyedRepLossMid = 3,
	AnnoyedRepLossHigh = 4,
}

-- Parameter setor deposit Bank Kampung Harapan (Teller antre vs ATM error) — Item 7
PPOBConfig.Deposit = {
	MinAmount = 10000,
	MaxAmount = 50000000,
	StepAmount = 1000,
	AtmAdminFee = 6000, -- biaya admin bank per setor lewat mesin ATM
	TellerAdminFee = 0, -- gratis biaya admin lewat Meja Teller
	MaxDistanceStuds = 24,
	MaxQueueDistanceStuds = 32,
	AtmProcessSec = 2.0,
	AtmErrorChance = 0.35, -- ~35% ATM ERROR E-91
	AtmErrorCooldownSec = 45,
	AtmErrorCode = "E-91",
	AtmFallbackPosition = Vector3.new(64.2, 0.65, 78.6),
	TellerFallbackPosition = Vector3.new(52.0, 2.85, 76.0),
	TellerQueueChance = 0.95, -- ~95% antre 2-4 nasabah (7-14 dtk nyata, beda jelas dari ATM instan)
	TellerQueueMinAhead = 2,
	TellerQueueMaxAhead = 4,
	TellerSecPerAhead = 3.5,
	TellerNoQueueSec = 1.8,
}

-- Kelompok Kolektif Warga/RT (tab KOLEKTIF + Preview/Cetak Rekap seperti referensi)
PPOBConfig.KolektifGroups = {
	{
		id = "rt01_masjid",
		name = "Kolektif RT 01 Gg. Masjid",
		collectorName = "Ibu Mamih (Pengepul RT 01)",
		rtLabel = "RT 01 / RW 02",
		items = {
			{ idpel = "541010459022", customerName = "IBU RUQOYAH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 32000 },
			{ idpel = "541010543347", customerName = "BPK. ENENG KOSIM", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 55000 },
			{ idpel = "541013944285", customerName = "BPK. MAMAN", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 45000 },
			{ idpel = "541014005746", customerName = "IBU ENOK NURKAMILAH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 48000 },
		},
	},
	{
		id = "rt02_kenanga",
		name = "Kolektif RT 02 Gg. Kenanga",
		collectorName = "Pak Dadan (Ketua RT 02)",
		rtLabel = "RT 02 / RW 02",
		items = {
			{ idpel = "541020548584", customerName = "IBU MUTMAINNAH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 68000 },
			{ idpel = "541020519876", customerName = "IBU ROKAYAH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 41000 },
			{ idpel = "4986601", customerName = "BPK. ADE SUPARMAN", productId = "pdam_kota", period = "DES/2026", nominalPokok = 36000 },
			{ idpel = "4986619", customerName = "IBU IMAS SITI", productId = "pdam_kota", period = "DES/2026", nominalPokok = 42000 },
		},
	},
	{
		id = "rt03_sawah",
		name = "Kolektif RT 03 Gg. Sawah",
		collectorName = "Ibu Yanti (Koordinator RT 03)",
		rtLabel = "RT 03 / RW 02",
		items = {
			{ idpel = "542018802114", customerName = "BPK. UJANG SAEPUL", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 52000 },
			{ idpel = "542018802290", customerName = "IBU NENGSIH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 39000 },
			{ idpel = "0412839", customerName = "BPK. KARMAN", productId = "pdam_kab", period = "DES/2026", nominalPokok = 34000 },
		},
	},
} :: { KolektifGroup }

PPOBConfig.NaturalProductLabels = {
	pln_prepaid = "Token Listrik",
	pln_postpaid = "Tagihan Listrik",
	pdam_kota = "Air PDAM Surabaya",
	pdam_kab = "Air PDAM Kab. Malang",
	bpjs = "Iuran BPJS",
	wifi = "WiFi IndiRumah",
	pulsa = "Pulsa HP",
	transfer_bank = "Transfer Bank",
	kolektif = "Tagihan Kolektif RT",
	cicilan = "Cicilan Kendaraan",
	pbb = "Pajak PBB Kab. Malang",
	topup_ewallet = "Isi Dompet Digital",
} :: { [string]: string }

function PPOBConfig.getNaturalProductLabel(rawId: any, bankCode: string?): string
	local canonical = PPOBConfig.resolveProductId(rawId) or tostring(rawId or "")
	if canonical == "transfer_bank" and typeof(bankCode) == "string" and bankCode ~= "" then
		return "Transfer Bank " .. string.upper(bankCode)
	end
	local natural = PPOBConfig.NaturalProductLabels[canonical]
	if natural then
		return natural
	end
	local prod = PPOBConfig.Products[canonical]
	return if prod then prod.displayName else "Pembayaran Loket"
end

function PPOBConfig.resolveProductId(rawId: any): string?
	if typeof(rawId) ~= "string" then
		return nil
	end
	local key = string.lower(string.match(rawId, "^%s*(.-)%s*$") or "")
	if PPOBConfig.Products[key] then
		return key
	end
	return PPOBConfig.ProductAliases[key]
end

function PPOBConfig.getProduct(rawId: any): ProductConfig?
	local canonical = PPOBConfig.resolveProductId(rawId)
	if not canonical then
		return nil
	end
	return PPOBConfig.Products[canonical]
end

function PPOBConfig.getBootSpec(pcLevel: number?): BootSpec
	local lv = if typeof(pcLevel) == "number" and pcLevel == pcLevel
		then math.clamp(math.floor(pcLevel), 1, 5)
		else 1
	return PPOBConfig.BootDurationByPCLevel[lv] or PPOBConfig.BootDurationByPCLevel[1]
end

function PPOBConfig.getPayProgressSec(pcLevel: number?): number
	local lv = if typeof(pcLevel) == "number" and pcLevel == pcLevel
		then math.clamp(math.floor(pcLevel), 1, 5)
		else 1
	return PPOBConfig.PayProgressByPCLevel[lv] or 1.0
end

function PPOBConfig.getDefaultAdminFeeSettings(): { [string]: number }
	local out: { [string]: number } = {}
	for _, prodId in ipairs(PPOBConfig.ProductOrder) do
		local prod = PPOBConfig.Products[prodId]
		if prod then
			out[prodId] = prod.defaultAdmin
		end
	end
	return out
end

function PPOBConfig.clampAdminFee(productId: string, rawFee: number): number
	local prod = PPOBConfig.getProduct(productId)
	if not prod then
		return 3000
	end
	if typeof(rawFee) ~= "number" or rawFee ~= rawFee or rawFee == math.huge or rawFee == -math.huge then
		return prod.defaultAdmin
	end
	local step = PPOBConfig.AdminFeeStep
	local rounded = math.floor((rawFee / step) + 0.5) * step
	return math.clamp(rounded, prod.minAdmin, prod.maxAdmin)
end

function PPOBConfig.evaluateAdminFee(productId: string, loketAdmin: number, bonusFairCeiling: number?): AdminTierEval
	local prod = PPOBConfig.getProduct(productId) or PPOBConfig.Products.pln_prepaid
	local fee = PPOBConfig.clampAdminFee(prod.id, loketAdmin)
	local margin = math.max(0, fee - prod.baseAdmin)
	local react = PPOBConfig.AdminReaction
	local extraFair = if typeof(bonusFairCeiling) == "number" and bonusFairCeiling > 0
		then math.floor(bonusFairCeiling)
		else 0
	local effFairMax = prod.fairMax + extraFair
	local effPriceyMax = prod.priceyMax + extraFair

	if fee <= prod.cheapMax then
		return {
			tier = "murah",
			label = "Murah",
			colorKey = "green",
			margin = margin,
			baseAdmin = prod.baseAdmin,
			loketAdmin = fee,
			complainChance = 0,
			walkoutChance = 0,
			repPenalty = 0,
			tipMult = react.MurahTipMult,
		}
	elseif fee <= effFairMax then
		return {
			tier = "wajar",
			label = "Wajar",
			colorKey = "teal",
			margin = margin,
			baseAdmin = prod.baseAdmin,
			loketAdmin = fee,
			complainChance = 0,
			walkoutChance = 0,
			repPenalty = 0,
			tipMult = react.WajarTipMult,
		}
	elseif fee <= effPriceyMax then
		return {
			tier = "agak_mahal",
			label = "Agak Mahal",
			colorKey = "amber",
			margin = margin,
			baseAdmin = prod.baseAdmin,
			loketAdmin = fee,
			complainChance = react.AgakMahalComplainChance,
			walkoutChance = 0,
			repPenalty = 0,
			tipMult = react.AgakMahalTipMult,
		}
	else
		return {
			tier = "kemahalan",
			label = "Kemahalan",
			colorKey = "red",
			margin = margin,
			baseAdmin = prod.baseAdmin,
			loketAdmin = fee,
			complainChance = 0.30,
			walkoutChance = react.KemahalanWalkoutChance,
			repPenalty = react.KemahalanRepPenalty,
			tipMult = react.KemahalanTipMult,
		}
	end
end

function PPOBConfig.getBankById(bankId: any): FictionalBank?
	if typeof(bankId) ~= "string" then
		return nil
	end
	local up = string.upper(string.match(bankId, "^%s*(.-)%s*$") or "")
	for _, bank in ipairs(PPOBConfig.FictionalBanks) do
		if bank.id == up or bank.shortName == up or string.upper(bank.name) == up then
			return bank
		end
	end
	return nil
end

function PPOBConfig.getKolektifGroup(groupId: any): KolektifGroup?
	if typeof(groupId) ~= "string" then
		return nil
	end
	for _, group in ipairs(PPOBConfig.KolektifGroups) do
		if group.id == groupId then
			return group
		end
	end
	return nil
end

function PPOBConfig.searchProducts(query: string?): { ProductConfig }
	local q = if typeof(query) == "string"
		then string.lower(string.match(query, "^%s*(.-)%s*$") or "")
		else ""
	local out: { ProductConfig } = {}
	for _, prodId in ipairs(PPOBConfig.ProductOrder) do
		local prod = PPOBConfig.Products[prodId]
		if prod then
			if q == "" then
				table.insert(out, prod)
			else
				local haystack = string.lower(
					prod.id .. " " .. prod.displayName .. " " .. prod.shortLabel .. " " .. prod.category .. " " .. prod.searchKeywords
				)
				if string.find(haystack, q, 1, true) ~= nil then
					table.insert(out, prod)
				end
			end
		end
	end
	return out
end

function PPOBConfig.buildCaptchaMatrices(code: string): { { string } }
	local out: { { string } } = {}
	for i = 1, #code do
		local ch = string.sub(code, i, i)
		local bmp = PPOBConfig.Captcha.PixelFont5x7[ch] or PPOBConfig.Captcha.PixelFont5x7["0"]
		table.insert(out, table.clone(bmp))
	end
	return out
end

PPOBConfig.Banks = PPOBConfig.FictionalBanks

-- Daftar produk berurutan (`ProductsList`) + alias `keywords` agar langsung terbaca UI klien
PPOBConfig.ProductsList = {} :: { ProductConfig }
for _, prodId in ipairs(PPOBConfig.ProductOrder) do
	local prod = PPOBConfig.Products[prodId]
	if prod then
		local prodAny: any = prod
		prodAny.keywords = prod.searchKeywords
		prodAny.name = prod.displayName
		table.insert(PPOBConfig.ProductsList, prod)
	end
end

return PPOBConfig
