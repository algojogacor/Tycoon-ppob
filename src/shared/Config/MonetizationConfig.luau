--!strict
-- MonetizationConfig.luau
-- Sumber tunggal katalog Kemitraan & Apresiasi Loket (Batch 1 Soft Launch).
-- Prinsip: 100% anti pay-to-win, tanpa paket uang tunai, tanpa x2 komisi permanen,
-- semua durasi berbasis waktu asli dunia nyata (os.time()), donasi sukarela 0 efek gameplay.
-- Catatan ID: diisi dengan ID resmi Roblox Open Cloud saat tempat tersambung ke Studio.

export type GamePassDef = {
	id: number,
	key: string,
	category: "pemula" | "kemitraan" | "tampilan",
	displayName: string,
	shortTag: string,
	fallbackPriceRobux: number,
	description: string,
	effectSummary: string,
	isOneTimeBundle: boolean?,
	starterGrants: {
		depositRupiah: number,
		kopiCount: number,
		bankCoupons: number,
		uniformKey: string,
		signThemeKey: string,
	}?,
}

export type DevProductDef = {
	id: number,
	key: string,
	category: "bekal" | "donasi",
	displayName: string,
	shortTag: string,
	fallbackPriceRobux: number,
	description: string,
	effectSummary: string,
	durationRealSec: number?,
	durationLabel: string?,
	boostMult: number?,
	couponCount: number?,
	depositReward: number?,
	isDonation: boolean?,
	gameplayAdvantage: boolean?,
	donorTitleLabel: string?,
}

export type SubscriptionDef = {
	id: string,
	key: string,
	enabled: boolean,
	displayName: string,
	fallbackPriceRobux: number,
	description: string,
	dailyCash: number,
	dailyKopi: number,
	dailyKupon: number,
	badgeTitle: string,
}

export type RollingColorOption = {
	key: string,
	label: string,
	slatLight: Color3,
	slatShade: Color3,
	boxCream: Color3,
	trim: Color3,
	requiresPass: string?,
}

export type UniformOption = {
	key: string,
	label: string,
	vestColor: Color3,
	accentColor: Color3,
	requiresPass: string?,
}

export type SignThemeOption = {
	key: string,
	label: string,
	borderColor: Color3,
	bgColor: Color3,
	textColor: Color3,
	glowColor: Color3?,
	requiresPass: string?,
}

export type DonorTier = {
	minRobux: number,
	title: string,
	badgeColor: Color3,
}

local BATCH1_PASS_ORDER: { string } = {
	"starter_juragan",
	"rolling_auto",
	"auto_collect",
	"fast_process_2x",
	"tarif_premium",
	"vip_loket",
}

local BATCH1_COSMETIC_ORDER: { string } = {
	"cos_rolling_colors",
	"cos_seragam_pack",
	"cos_papan_neon",
}

local BATCH1_CONSUMABLE_ORDER: { string } = {
	"kopi_lembur",
	"kupon_bank_3x",
	"deposit_darurat",
	"boost_komisi_30m",
	"boost_komisi_60m",
	"traktir_kampung_event",
	"spawn_vip_customer",
}

local BATCH1_DONATION_ORDER: { string } = {
	"donasi_gorengan",
	"donasi_esteh",
	"donasi_kopisusu",
	"donasi_nasipadang",
	"donasi_tumpeng",
	"donasi_kehormatan",
}

local GAME_PASSES: { [string]: GamePassDef } = {
	starter_juragan = {
		id = 2132601322,
		key = "starter_juragan",
		category = "pemula",
		displayName = "Paket Modal Awal Juragan",
		shortTag = "PAKET PEMULA",
		fallbackPriceRobux = 29,
		description = "1x paket pembuka: Rompi Koperasi, Bingkai Papan Nama Emas, 2x Kopi Lembur (15 menit asli), 1x Kupon Cepat Bank, dan Deposit Darurat Rp50.000.",
		effectSummary = "Rompi + Bingkai Emas + 2 Kopi + 1 Kupon Bank + Deposit Rp50.000 (1x klaim permanen).",
		isOneTimeBundle = true,
		starterGrants = {
			depositRupiah = 50000,
			kopiCount = 2,
			bankCoupons = 1,
			uniformKey = "rompi_koperasi",
			signThemeKey = "emas_juragan",
		},
	},
	rolling_auto = {
		id = 2128891500,
		key = "rolling_auto",
		category = "kemitraan",
		displayName = "Motor Rolling Door Otomatis",
		shortTag = "OTOMATIS",
		fallbackPriceRobux = 49,
		description = "Rolling door loket otomatis menutup aman saat malam atau tidur dan membuka pagi hari, bebas lupa kunci loket.",
		effectSummary = "Tutup otomatis saat malam/tidur (0% risiko maling) & buka otomatis saat pagi.",
	},
	auto_collect = {
		id = 2129027517,
		key = "auto_collect",
		category = "kemitraan",
		displayName = "Setoran Baki Otomatis",
		shortTag = "KENYAMANAN",
		fallbackPriceRobux = 69,
		description = "Komisi dari baki pegawai kasir otomatis masuk ke saldo kas tanpa perlu dipungut manual.",
		effectSummary = "Hasil kasir pegawai langsung masuk saldo kas, pegawai tidak berhenti karena baki penuh.",
	},
	fast_process_2x = {
		id = 2130291456,
		key = "fast_process_2x",
		category = "kemitraan",
		displayName = "Perangkat Loket Seri Kilat",
		shortTag = "KECEPATAN",
		fallbackPriceRobux = 89,
		description = "Komputer NusaBayar dan mesin cetak struk bekerja 2x lebih cepat dengan aksen Seri Kilat.",
		effectSummary = "Booting PC, cek tagihan, dan cetak struk 2x lebih cepat selamanya.",
	},
	tarif_premium = {
		id = 2132811258,
		key = "tarif_premium",
		category = "kemitraan",
		displayName = "Sertifikat Mitra Resmi",
		shortTag = "MITRA RESMI",
		fallbackPriceRobux = 99,
		description = "Piagam resmi di dinding loket: batas tarif admin wajar naik +Rp1.000 tanpa keluhan dan bebas biaya admin ATM Rp6.000.",
		effectSummary = "Batas tarif wajar +Rp1.000 di semua layanan & setor ATM gratis admin (Rp0).",
	},
	vip_loket = {
		id = 2129099419,
		key = "vip_loket",
		category = "kemitraan",
		displayName = "Loket Mitra Utama VIP",
		shortTag = "PRESTISE",
		fallbackPriceRobux = 179,
		description = "Dekorasi ruko kehormatan, +20% kapasitas laci kas, +5% peluang Tamu VIP Juragan, dan akses Gazebo Santai Mitra.",
		effectSummary = "Karpet emas, +20% laci kas, +5% peluang Tamu VIP, & akses Gazebo Santai Mitra.",
	},
	cos_rolling_colors = {
		id = 2129877487,
		key = "cos_rolling_colors",
		category = "tampilan",
		displayName = "Katalog Cat Rolling Door",
		shortTag = "KOSMETIK",
		fallbackPriceRobux = 29,
		description = "Kosmetik permanen: bebas ganti 6 warna cat rolling door loket kapan saja.",
		effectSummary = "Buka 6 pilihan warna cat rolling door (tanpa bonus gameplay).",
	},
	cos_seragam_pack = {
		id = 2130225447,
		key = "cos_seragam_pack",
		category = "tampilan",
		displayName = "Lemari Seragam Kasir",
		shortTag = "KOSMETIK",
		fallbackPriceRobux = 29,
		description = "Kosmetik permanen: 3 gaya seragam kasir (Rompi Koperasi, Batik Juragan, Jaket Kampung) untukmu dan pegawai.",
		effectSummary = "Buka 3 pilihan seragam kasir rapi (tanpa bonus gameplay).",
	},
	cos_papan_neon = {
		id = 2129563456,
		key = "cos_papan_neon",
		category = "tampilan",
		displayName = "Papan Nama Neon Pilihan",
		shortTag = "KOSMETIK",
		fallbackPriceRobux = 39,
		description = "Kosmetik permanen: ganti gaya bingkai lampu neon dan huruf papan nama loketmu.",
		effectSummary = "Buka pilihan tema bingkai lampu papan nama loket (tanpa bonus gameplay).",
	},
}

local DEVELOPER_PRODUCTS: { [string]: DevProductDef } = {
	kopi_lembur = {
		id = 3747986224,
		key = "kopi_lembur",
		category = "bekal",
		displayName = "Kopi Tubruk Lembur",
		shortTag = "15 MENIT ASLI",
		fallbackPriceRobux = 15,
		durationRealSec = 900,
		durationLabel = "15 Menit Asli",
		description = "Hilangkan rasa ngantuk seketika dan tetap bugar serta gesit selama 15 menit waktu asli dunia nyata.",
		effectSummary = "Hapus status ngantuk + jalan lebih gesit selama 15 menit asli (tetap jalan walau pindah server).",
	},
	kupon_bank_3x = {
		id = 3747986232,
		key = "kupon_bank_3x",
		category = "bekal",
		displayName = "Kupon Jalur Cepat Bank (3x)",
		shortTag = "3 KUPON",
		fallbackPriceRobux = 19,
		couponCount = 3,
		description = "Dapat 3 kupon permanen untuk langsung setor di Teller Bank tanpa antre atau melewati ATM gangguan E-91.",
		effectSummary = "Tambah +3 kupon jalur cepat bank (tersimpan di akun sampai dipakai).",
	},
	deposit_darurat = {
		id = 3747986236,
		key = "deposit_darurat",
		category = "bekal",
		displayName = "Tambahan Saldo Loket",
		shortTag = "DEPOSIT PPOB",
		fallbackPriceRobux = 25,
		depositReward = 150000,
		description = "Tambah +Rp150.000 langsung ke Saldo Deposit PPOB untuk modal transaksi warga (bukan uang tunai upgrade).",
		effectSummary = "+Rp150.000 Saldo Deposit NusaBayar (khusus modal transaksi, bukan saldo upgrade).",
	},
	boost_komisi_30m = {
		id = 3747986334,
		key = "boost_komisi_30m",
		category = "bekal",
		displayName = "Spanduk Promo +50% (30 Menit Asli)",
		shortTag = "30 MENIT ASLI",
		fallbackPriceRobux = 29,
		durationRealSec = 1800,
		durationLabel = "30 Menit Asli",
		boostMult = 1.5,
		description = "Komisi jasa loket naik +50% selama 30 menit waktu asli dunia nyata, tetap aktif walau pindah server.",
		effectSummary = "Komisi +50% selama 30 menit asli dunia nyata (ditumpuk jika dibeli lagi).",
	},
	boost_komisi_60m = {
		id = 3747986344,
		key = "boost_komisi_60m",
		category = "bekal",
		displayName = "Spanduk Promo +50% (1 Jam Asli)",
		shortTag = "1 JAM ASLI",
		fallbackPriceRobux = 49,
		durationRealSec = 3600,
		durationLabel = "1 Jam Asli",
		boostMult = 1.5,
		description = "Komisi jasa loket naik +50% selama 1 jam (60 menit) waktu asli dunia nyata, tetap aktif walau pindah server.",
		effectSummary = "Komisi +50% selama 1 jam asli (60 menit dunia nyata, ditumpuk jika dibeli lagi).",
	},
	traktir_kampung_event = {
		id = 3747986350,
		key = "traktir_kampung_event",
		category = "bekal",
		displayName = "Selamatan Berkah Kampung",
		shortTag = "10 MENIT ASLI",
		fallbackPriceRobux = 29,
		durationRealSec = 600,
		durationLabel = "10 Menit Asli",
		description = "Hidupkan suasana Jumat Berkah se-server selama 10 menit waktu asli: tip warga lebih ramah dan alat jarang gangguan.",
		effectSummary = "Jumat Berkah untuk semua pemain di server selama 10 menit asli (+namamu diumumkan!).",
	},
	spawn_vip_customer = {
		id = 3747986422,
		key = "spawn_vip_customer",
		category = "bekal",
		displayName = "Undangan Juragan Ruko",
		shortTag = "TAMU VIP",
		fallbackPriceRobux = 35,
		description = "Undang 1 Pelanggan VIP Juragan langsung ke loketmu (tersimpan jadi kupon undangan bila antrean sedang penuh).",
		effectSummary = "1 Tamu VIP Juragan datang sekarang (atau masuk kantong kupon bila loket penuh/tutup).",
	},

	-- 6 Tingkatan Donasi Sukarela Pengembang (aktif hari pertama, 0 keunggulan gameplay)
	donasi_gorengan = {
		id = 3747986431,
		key = "donasi_gorengan",
		category = "donasi",
		displayName = "Traktir Gorengan",
		shortTag = "DONASI",
		fallbackPriceRobux = 10,
		isDonation = true,
		gameplayAdvantage = false,
		donorTitleLabel = "Sahabat Loket",
		description = "Donasi sukarela untuk mendukung pengembang. Tanpa keuntungan permainan apa pun. Nama tampil di Papan Donatur.",
		effectSummary = "Apresiasi murni: nama di Papan Donatur & gelar Sahabat Loket (0 bonus gameplay).",
	},
	donasi_esteh = {
		id = 3747986438,
		key = "donasi_esteh",
		category = "donasi",
		displayName = "Traktir Es Teh Manis",
		shortTag = "DONASI",
		fallbackPriceRobux = 25,
		isDonation = true,
		gameplayAdvantage = false,
		donorTitleLabel = "Teman Ngopi",
		description = "Donasi sukarela untuk mendukung pengembang. Tanpa keuntungan permainan apa pun. Nama tampil di Papan Donatur.",
		effectSummary = "Apresiasi murni: nama di Papan Donatur & gelar Teman Ngopi (0 bonus gameplay).",
	},
	donasi_kopisusu = {
		id = 3747986537,
		key = "donasi_kopisusu",
		category = "donasi",
		displayName = "Traktir Kopi Susu",
		shortTag = "DONASI",
		fallbackPriceRobux = 50,
		isDonation = true,
		gameplayAdvantage = false,
		donorTitleLabel = "Pendukung Kampung",
		description = "Donasi sukarela untuk mendukung pengembang. Tanpa keuntungan permainan apa pun. Nama tampil di Papan Donatur.",
		effectSummary = "Apresiasi murni: nama di Papan Donatur & gelar Pendukung Kampung (0 bonus gameplay).",
	},
	donasi_nasipadang = {
		id = 3747986545,
		key = "donasi_nasipadang",
		category = "donasi",
		displayName = "Traktir Nasi Padang",
		shortTag = "DONASI",
		fallbackPriceRobux = 100,
		isDonation = true,
		gameplayAdvantage = false,
		donorTitleLabel = "Dermawan Gang",
		description = "Donasi sukarela untuk mendukung pengembang. Tanpa keuntungan permainan apa pun. Nama tampil di Papan Donatur.",
		effectSummary = "Apresiasi murni: nama di Papan Donatur & gelar Dermawan Gang (0 bonus gameplay).",
	},
	donasi_tumpeng = {
		id = 3747986551,
		key = "donasi_tumpeng",
		category = "donasi",
		displayName = "Traktir Tumpeng Kampung",
		shortTag = "DONASI",
		fallbackPriceRobux = 250,
		isDonation = true,
		gameplayAdvantage = false,
		donorTitleLabel = "Juragan Dermawan",
		description = "Donasi sukarela untuk mendukung pengembang. Tanpa keuntungan permainan apa pun. Nama tampil di Papan Donatur.",
		effectSummary = "Apresiasi murni: nama di Papan Donatur & gelar Juragan Dermawan (0 bonus gameplay).",
	},
	donasi_kehormatan = {
		id = 3747986641,
		key = "donasi_kehormatan",
		category = "donasi",
		displayName = "Donatur Kehormatan Kampung",
		shortTag = "DONASI",
		fallbackPriceRobux = 500,
		isDonation = true,
		gameplayAdvantage = false,
		donorTitleLabel = "Sesepuh Donatur",
		description = "Donasi sukarela untuk mendukung pengembang. Tanpa keuntungan permainan apa pun. Nama tampil di Papan Donatur.",
		effectSummary = "Apresiasi murni: nama di Papan Donatur & gelar Sesepuh Donatur (0 bonus gameplay).",
	},
}

-- Slot Langganan Bulanan siap pakai (NONAKTIF dulu sampai dibuat di Creator Hub)
local SUBSCRIPTION: SubscriptionDef = {
	id = "",
	key = "sub_paguyuban",
	enabled = false,
	displayName = "Anggota Paguyuban Juragan",
	fallbackPriceRobux = 49,
	description = "Gelar Anggota Paguyuban & klaim harian 1x Kopi Lembur (15 menit asli), 1x Kupon Bank, dan Rp25.000 kas operasional.",
	dailyCash = 25000,
	dailyKopi = 1,
	dailyKupon = 1,
	badgeTitle = "Anggota Paguyuban",
}

local ROLLING_DOOR_COLORS: { RollingColorOption } = {
	{
		key = "klasik",
		label = "Krim Klasik",
		slatLight = Color3.fromRGB(238, 228, 204),
		slatShade = Color3.fromRGB(222, 210, 184),
		boxCream = Color3.fromRGB(224, 214, 192),
		trim = Color3.fromRGB(24, 96, 66),
		requiresPass = nil,
	},
	{
		key = "biru_telur",
		label = "Biru Telur Asin",
		slatLight = Color3.fromRGB(168, 216, 214),
		slatShade = Color3.fromRGB(142, 194, 194),
		boxCream = Color3.fromRGB(210, 232, 230),
		trim = Color3.fromRGB(28, 102, 114),
		requiresPass = "cos_rolling_colors",
	},
	{
		key = "hijau_lumut",
		label = "Hijau Lumut",
		slatLight = Color3.fromRGB(122, 168, 128),
		slatShade = Color3.fromRGB(98, 144, 104),
		boxCream = Color3.fromRGB(194, 218, 192),
		trim = Color3.fromRGB(36, 78, 46),
		requiresPass = "cos_rolling_colors",
	},
	{
		key = "merah_bata",
		label = "Merah Bata",
		slatLight = Color3.fromRGB(198, 112, 94),
		slatShade = Color3.fromRGB(172, 88, 72),
		boxCream = Color3.fromRGB(226, 194, 182),
		trim = Color3.fromRGB(126, 44, 34),
		requiresPass = "cos_rolling_colors",
	},
	{
		key = "kuning_kunyit",
		label = "Kuning Kunyit",
		slatLight = Color3.fromRGB(238, 198, 92),
		slatShade = Color3.fromRGB(218, 174, 68),
		boxCream = Color3.fromRGB(244, 228, 180),
		trim = Color3.fromRGB(148, 102, 22),
		requiresPass = "cos_rolling_colors",
	},
	{
		key = "hitam_doff",
		label = "Hitam Doff",
		slatLight = Color3.fromRGB(64, 70, 78),
		slatShade = Color3.fromRGB(48, 54, 62),
		boxCream = Color3.fromRGB(88, 94, 104),
		trim = Color3.fromRGB(224, 180, 56),
		requiresPass = "cos_rolling_colors",
	},
}

local UNIFORM_STYLES: { UniformOption } = {
	{
		key = "none",
		label = "Pakaian Bebas",
		vestColor = Color3.fromRGB(255, 255, 255),
		accentColor = Color3.fromRGB(255, 255, 255),
		requiresPass = nil,
	},
	{
		key = "rompi_koperasi",
		label = "Rompi Koperasi",
		vestColor = Color3.fromRGB(22, 104, 72),
		accentColor = Color3.fromRGB(234, 188, 62),
		requiresPass = "starter_juragan", -- juga terbuka bila punya cos_seragam_pack (dicek di helper)
	},
	{
		key = "batik_juragan",
		label = "Batik Juragan",
		vestColor = Color3.fromRGB(122, 66, 36),
		accentColor = Color3.fromRGB(236, 196, 114),
		requiresPass = "cos_seragam_pack",
	},
	{
		key = "jaket_kampung",
		label = "Jaket Kampung",
		vestColor = Color3.fromRGB(36, 82, 128),
		accentColor = Color3.fromRGB(240, 210, 96),
		requiresPass = "cos_seragam_pack",
	},
}

local SIGN_THEMES: { SignThemeOption } = {
	{
		key = "klasik",
		label = "Hijau Kampung",
		borderColor = Color3.fromRGB(24, 96, 66),
		bgColor = Color3.fromRGB(248, 244, 232),
		textColor = Color3.fromRGB(16, 62, 44),
		glowColor = nil,
		requiresPass = nil,
	},
	{
		key = "emas_juragan",
		label = "Bingkai Emas",
		borderColor = Color3.fromRGB(226, 178, 48),
		bgColor = Color3.fromRGB(26, 62, 46),
		textColor = Color3.fromRGB(255, 232, 148),
		glowColor = Color3.fromRGB(255, 218, 110),
		requiresPass = "starter_juragan", -- juga terbuka bila punya cos_papan_neon
	},
	{
		key = "neon_hijau",
		label = "Neon Zamrud",
		borderColor = Color3.fromRGB(48, 214, 142),
		bgColor = Color3.fromRGB(14, 48, 38),
		textColor = Color3.fromRGB(194, 255, 224),
		glowColor = Color3.fromRGB(74, 240, 168),
		requiresPass = "cos_papan_neon",
	},
	{
		key = "biru_modern",
		label = "Neon Biru Langit",
		borderColor = Color3.fromRGB(76, 186, 250),
		bgColor = Color3.fromRGB(18, 42, 68),
		textColor = Color3.fromRGB(220, 244, 255),
		glowColor = Color3.fromRGB(102, 204, 255),
		requiresPass = "cos_papan_neon",
	},
}

local DONOR_TIERS: { DonorTier } = {
	{ minRobux = 500, title = "Sesepuh Donatur", badgeColor = Color3.fromRGB(230, 178, 38) },
	{ minRobux = 250, title = "Juragan Dermawan", badgeColor = Color3.fromRGB(218, 132, 34) },
	{ minRobux = 100, title = "Dermawan Gang", badgeColor = Color3.fromRGB(36, 152, 108) },
	{ minRobux = 50, title = "Pendukung Kampung", badgeColor = Color3.fromRGB(44, 136, 184) },
	{ minRobux = 25, title = "Teman Ngopi", badgeColor = Color3.fromRGB(122, 104, 174) },
	{ minRobux = 10, title = "Sahabat Loket", badgeColor = Color3.fromRGB(132, 112, 84) },
}

local MonetizationConfig = {
	DonorBoardStoreLive = "LoketPPOB_DonaturGlobal_v1",
	DonorBoardStoreStudio = "LoketPPOB_DonaturStudio_v1",
	DonationDisclaimer = "Donasi sukarela untuk mendukung pengembang — tidak memberi keuntungan permainan apa pun.",
	RealTimeNote = "Semua durasi menggunakan waktu asli dunia nyata dan tetap berjalan walau pindah server.",

	Batch1PassOrder = BATCH1_PASS_ORDER,
	Batch1CosmeticOrder = BATCH1_COSMETIC_ORDER,
	Batch1ConsumableOrder = BATCH1_CONSUMABLE_ORDER,
	Batch1DonationOrder = BATCH1_DONATION_ORDER,

	GamePasses = GAME_PASSES,
	DeveloperProducts = DEVELOPER_PRODUCTS,
	Subscription = SUBSCRIPTION,

	RollingDoorColors = ROLLING_DOOR_COLORS,
	UniformStyles = UNIFORM_STYLES,
	SignThemes = SIGN_THEMES,
	DonorTiers = DONOR_TIERS,

	ThankYouLines = {
		"Bu Tini: \"Wah makasih banyak ya sudah ikut dukung loket kampung kita!\"",
		"Bu Sari: \"Terima kasih kebaikan hatinya, semoga rezekinya lancar terus ya!\"",
		"Pak RT: \"Nama kamu sudah kami pajang di Papan Donatur Kampung Harapan!\"",
	},
}

function MonetizationConfig.getItem(itemKey: string): ("gamepass" | "devproduct" | nil, any)
	if typeof(itemKey) ~= "string" then
		return nil, nil
	end
	local gp = GAME_PASSES[itemKey]
	if gp then
		return "gamepass", gp
	end
	local dp = DEVELOPER_PRODUCTS[itemKey]
	if dp then
		return "devproduct", dp
	end
	return nil, nil
end

function MonetizationConfig.getRollingColor(colorKey: string?): RollingColorOption
	for _, opt in ipairs(ROLLING_DOOR_COLORS) do
		if opt.key == colorKey then
			return opt
		end
	end
	return ROLLING_DOOR_COLORS[1]
end

function MonetizationConfig.getUniformStyle(uniformKey: string?): UniformOption
	for _, opt in ipairs(UNIFORM_STYLES) do
		if opt.key == uniformKey then
			return opt
		end
	end
	return UNIFORM_STYLES[1]
end

function MonetizationConfig.getSignTheme(themeKey: string?): SignThemeOption
	for _, opt in ipairs(SIGN_THEMES) do
		if opt.key == themeKey then
			return opt
		end
	end
	return SIGN_THEMES[1]
end

function MonetizationConfig.isUniformUnlockedByPasses(uniformKey: string, ownedPasses: { [string]: boolean }?): boolean
	if uniformKey == "none" then
		return true
	end
	local owned = ownedPasses or {}
	if uniformKey == "rompi_koperasi" then
		return owned.starter_juragan == true or owned.cos_seragam_pack == true
	end
	local opt = MonetizationConfig.getUniformStyle(uniformKey)
	if not opt.requiresPass then
		return true
	end
	return owned[opt.requiresPass] == true
end

function MonetizationConfig.isSignThemeUnlockedByPasses(themeKey: string, ownedPasses: { [string]: boolean }?): boolean
	if themeKey == "klasik" then
		return true
	end
	local owned = ownedPasses or {}
	if themeKey == "emas_juragan" then
		return owned.starter_juragan == true or owned.cos_papan_neon == true
	end
	local opt = MonetizationConfig.getSignTheme(themeKey)
	if not opt.requiresPass then
		return true
	end
	return owned[opt.requiresPass] == true
end

function MonetizationConfig.getDonorTier(totalRobux: number): DonorTier?
	local amt = math.max(0, math.floor(tonumber(totalRobux) or 0))
	for _, tier in ipairs(DONOR_TIERS) do
		if amt >= tier.minRobux then
			return tier
		end
	end
	return nil
end

function MonetizationConfig.formatRealDuration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s <= 0 then
		return "00:00"
	end
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local rem = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, rem)
	end
	return string.format("%02d:%02d", m, rem)
end

return MonetizationConfig
