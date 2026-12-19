--!strict
-- CustomersConfig.luau
-- Konfigurasi lengkap 7 layanan PPOB & seluruh 9 archetype pelanggan R15 lokal Indonesia (Milestone 2).
-- Mencakup mahasiswa_skripsi, pedagang_pasar, vip_juragan, dan penipu_kasbon (modus kasbon/uang mencurigakan).

export type ArchetypeConfig = {
	id: string,
	rigName: string,
	displayNames: { string },
	roleLabel: string,
	lore: string?,
	bio: string?,
	goldenReceiptTitle: string?,
	rarityLabel: string?,
	accentColor: Color3?,
	preferredServices: { string },
	patienceMin: number,
	patienceMax: number,
	tipMultiplier: number,
	multiBillChance: number,
	weight: number,
	exactCashAcceptChance: number,
	exactCashChance: number,
	prefersQris: boolean,
	qrisBias: number,
	largeNoteBias: number,
	isVIP: boolean,
	isFraud: boolean,
	fraudMode: string?,
	fraudHint: string?,
	fraudPenaltyCash: number?,
	fraudRejectRepBonus: number?,
	minCompletedTutorials: number,
	greetings: { string },
	happyLines: { string },
	angryLines: { string },
	fraudRejectedLines: { string }?,
}

export type ExtraServiceInfo = {
	id: string,
	transactionsConfigKey: string,
	displayName: string,
	shortLabel: string,
	unitAmounts: { number },
	commissionPerUnit: number,
	minBills: number,
	maxBills: number,
	idpelLength: number,
	idpelPrefix: string,
	minReputation: number,
	minPlotExpand: number,
	enabled: boolean,
}

-- Peta alias dua arah antara ID layanan M2 & key pada TransactionsConfig.Services
local SERVICE_ALIASES: { [string]: string } = {
	pulsa = "pulsa",
	token_listrik = "token_listrik",
	pln_token = "token_listrik",
	tagihan_pln = "tagihan_pln",
	pln_postpaid = "tagihan_pln",
	pdam = "pdam",
	bpjs = "bpjs",
	topup_ewallet = "topup_ewallet",
	ewallet = "topup_ewallet",
	transfer_bank = "transfer_bank",
	paket_cod = "transfer_bank",
}

local EXTRA_SERVICE_CATALOG: { [string]: ExtraServiceInfo } = {
	pulsa = {
		id = "pulsa",
		transactionsConfigKey = "pulsa",
		displayName = "Pulsa & Paket Data",
		shortLabel = "PULSA",
		unitAmounts = { 10000, 15000, 20000, 25000, 50000 },
		commissionPerUnit = 2500,
		minBills = 1,
		maxBills = 2,
		idpelLength = 12,
		idpelPrefix = "0812",
		minReputation = 0,
		minPlotExpand = 0,
		enabled = true,
	},
	pln_token = {
		id = "pln_token",
		transactionsConfigKey = "token_listrik",
		displayName = "Token Listrik",
		shortLabel = "TOKEN",
		unitAmounts = { 20000, 50000, 100000 },
		commissionPerUnit = 3000,
		minBills = 1,
		maxBills = 2,
		idpelLength = 11,
		idpelPrefix = "54101",
		minReputation = 0,
		minPlotExpand = 0,
		enabled = true,
	},
	pln_postpaid = {
		id = "pln_postpaid",
		transactionsConfigKey = "tagihan_pln",
		displayName = "Tagihan Listrik Bulanan",
		shortLabel = "LISTRIK",
		unitAmounts = { 65000, 85000, 110000, 150000 },
		commissionPerUnit = 3500,
		minBills = 1,
		maxBills = 3,
		idpelLength = 12,
		idpelPrefix = "54101",
		minReputation = 3,
		minPlotExpand = 0,
		enabled = true,
	},
	pdam = {
		id = "pdam",
		transactionsConfigKey = "pdam",
		displayName = "Air Bersih (PDAM Surabaya)",
		shortLabel = "PDAM SBY",
		unitAmounts = { 40000, 55000, 75000, 95000 },
		commissionPerUnit = 3500,
		minBills = 1,
		maxBills = 3,
		idpelLength = 7,
		idpelPrefix = "49",
		minReputation = 6,
		minPlotExpand = 0,
		enabled = true,
	},
	bpjs = {
		id = "bpjs",
		transactionsConfigKey = "bpjs",
		displayName = "Iuran Kesehatan Warga",
		shortLabel = "KESEHATAN",
		unitAmounts = { 35000, 50000, 100000 },
		commissionPerUnit = 4000,
		minBills = 1,
		maxBills = 4,
		idpelLength = 13,
		idpelPrefix = "000",
		minReputation = 10,
		minPlotExpand = 0,
		enabled = true,
	},
	ewallet = {
		id = "ewallet",
		transactionsConfigKey = "topup_ewallet",
		displayName = "Top-Up Dompet Digital",
		shortLabel = "E-WALLET",
		unitAmounts = { 20000, 30000, 50000, 100000 },
		commissionPerUnit = 3000,
		minBills = 1,
		maxBills = 3,
		idpelLength = 12,
		idpelPrefix = "0812",
		minReputation = 4,
		minPlotExpand = 0,
		enabled = true,
	},
	paket_cod = {
		id = "paket_cod",
		transactionsConfigKey = "transfer_bank",
		displayName = "Paket COD & Transfer",
		shortLabel = "PAKET COD",
		unitAmounts = { 35000, 50000, 100000, 150000 },
		commissionPerUnit = 4500,
		minBills = 1,
		maxBills = 2,
		idpelLength = 10,
		idpelPrefix = "880",
		minReputation = 8,
		minPlotExpand = 0,
		enabled = true,
	},
}

local CustomersConfig = {
	-- Parameter antrean dasar (Pivot v1.1: antrean R15 lega >=4.7 studs, ditambah kursi tunggu SeatNode_01..08)
	FirstSpawnDelaySec = 1.0,
	BaseSpawnIntervalSec = 5.0,
	MinSpawnIntervalSec = 2.8,
	MaxStandingQueue = 6,
	MaxSeatedQueue = 8,
	WalkSpeedStudsPerSec = 10.5,
	PatienceTickSec = 0.25,
	PostponeFreezeSec = 45.0,
	SpeedBoostProcessMult = 0.75, -- "Proses Ngebut!" +25% lebih cepat / +25% bonus tip
	SpeedBoostTipBonusMult = 1.25,
	SpeedBoostCooldownSec = 8.0,

	-- Kesabaran Adaptif Fleksibel (DDA) 100% server-authoritative (TIDAK bocor ke UI pemain)
	AdaptivePatience = {
		FirstCustomerPatienceSec = 240,
		MinPatienceSec = 46, -- floor absolut aman untuk warga reguler agar adil diketik manual
		MinPatienceComplexSec = 54, -- floor absolut aman untuk multi-tagihan / transfer_bank
		MaxPatienceSec = 240, -- ceiling absolut
		-- Progresi Hari & Jam Terbang (pemula sangat longgar -> makin hari makin menantang)
		BeginnerMaxDay = 2,
		BeginnerMaxServed = 8,
		BeginnerStartMult = 1.85,
		BeginnerEndMult = 1.65,
		MidStartDay = 3,
		MidEndDay = 6,
		MidStartServed = 9,
		MidEndServed = 40,
		MidStartMult = 1.45,
		MidEndMult = 1.05,
		VeteranStartMult = 0.95,
		VeteranMinMult = 0.82,
		-- Adaptif Gaya Main (`adaptiveSkill` di [-1.0 .. +1.0])
		SkillMin = -1.0,
		SkillMax = 1.0,
		SkillDeltaFastSuccess = 0.10,
		SkillDeltaNormalSuccess = 0.04,
		SkillDeltaFailure = -0.22,
		FastSuccessPatienceRatio = 0.55,
		StruggleRelaxMax = 0.42, -- skill < 0 => 1.0 + abs(skill) * 0.42 (hingga +42%)
		ProTightenMax = 0.26, -- skill > 0 => 1.0 - skill * 0.26 (hingga -26%)
		-- Perlindungan adil saat sedang dilayani & kursi tunggu
		ActiveServeDrainMult = 0.60,
		PrintingHandoverDrainMult = 0.25,
		DisruptionDrainMult = 0.15,
		SeatedBaseDrainMult = 0.62,
		TiredDrainMult = 1.20,
		MaxEffectiveDrainMult = 1.20,
	},

	-- Parameter Pelanggan VIP Langka (Milestone 3)
	vipCommissionMult = 3.0,
	VIPCommissionMult = 3.0,
	vipTipMult = 2.5,
	VIPTipMult = 2.5,
	baseVipSpawnRate = 0.05,
	BaseVIPSpawnRate = 0.05,

	-- Kompatibilitas onboarding awal (2 pelanggan pertama tetap layanan sederhana agar <60 dtk)
	OnboardingServices = {
		"pulsa",
		"token_listrik",
		"tagihan_pln",
	},

	-- Seluruh 7 layanan PPOB aktif di Milestone 2 (kompatibel penuh dengan TransactionsConfig.Services)
	Milestone1Services = {
		"pulsa",
		"token_listrik",
		"tagihan_pln",
		"pdam",
		"bpjs",
		"topup_ewallet",
		"transfer_bank",
	},

	ActiveServices = {
		"pulsa",
		"token_listrik",
		"tagihan_pln",
		"pdam",
		"bpjs",
		"topup_ewallet",
		"transfer_bank",
	},

	Milestone2ServiceAliases = {
		"pulsa",
		"pln_token",
		"pln_postpaid",
		"pdam",
		"bpjs",
		"ewallet",
		"paket_cod",
	},

	ServiceAliases = SERVICE_ALIASES,
	ServiceCatalog = EXTRA_SERVICE_CATALOG,

	Archetypes = {
		ibu_token = {
			id = "ibu_token",
			rigName = "ibu_token",
			displayNames = { "Bu Sari", "Bu Ratna", "Bu Wati", "Bu Endang" },
			roleLabel = "Ibu Token Darurat",
			lore = "Langganan setia gang masjid yang baru sadar token listrik habis pas nasi di penanak setengah matang. Kalau dilayani kilat sebelum kulkas mati, doanya tulus banget!",
			bio = "Warga ibu rumah tangga yang sering buru-buru beli token listrik sebelum meteran rumah padam.",
			goldenReceiptTitle = "Struk Emas Penyelamat Dapur",
			rarityLabel = "Warga Umum",
			accentColor = Color3.fromRGB(234, 138, 56),
			preferredServices = { "token_listrik", "pln_token", "tagihan_pln", "pln_postpaid", "pdam" },
			patienceMin = 56,
			patienceMax = 70,
			tipMultiplier = 1.25,
			multiBillChance = 0.35,
			weight = 22,
			exactCashAcceptChance = 0.55,
			exactCashChance = 0.55,
			prefersQris = false,
			qrisBias = 0.35,
			largeNoteBias = 0.45,
			isVIP = false,
			isFraud = false,
			minCompletedTutorials = 0,
			greetings = {
				"Bang cepetan dong, meteran di rumah udah bunyi tit-tit-tit!",
				"Mas, beli token listrik ya, kulkas udah mau mati nih!",
				"Tolong prosesin listrik sama air dulu ya Bang, lagi masak nasi soalnya.",
			},
			happyLines = {
				"Alhamdulillah keburu sebelum gelap! Makasih ya Bang!",
				"Mantap cepat banget, langsung kumasukin kodenya nih.",
				"Makasih ya Mas, berkah selalu loketnya!",
			},
			angryLines = {
				"Aduh keburu mati lampu nih! Pindah loket sebelah aja deh!",
				"Lama banget ya, meteran di rumah udah bunyi terus!",
			},
		},

		bapak_tagihan = {
			id = "bapak_tagihan",
			rigName = "bapak_tagihan",
			displayNames = { "Pak Hendra", "Pak Budi", "Pak Slamet", "Pak Agus" },
			roleLabel = "Bapak Tagihan Numpuk",
			lore = "Selalu datang bawa buku catatan kecil berisi deretan nomor IDPEL sekeluarga. Paling senang kalau struk dot matrix tercetak jelas buat arsip bulanan di laci bufet.",
			bio = "Kepala keluarga rapi yang suka membayar tagihan listrik, air PDAM, dan kesehatan sekaligus.",
			goldenReceiptTitle = "Struk Emas Arsip Keluarga",
			rarityLabel = "Warga Umum",
			accentColor = Color3.fromRGB(68, 138, 204),
			preferredServices = { "tagihan_pln", "pln_postpaid", "pdam", "bpjs", "token_listrik", "pln_token" },
			patienceMin = 68,
			patienceMax = 84,
			tipMultiplier = 1.2,
			multiBillChance = 0.75,
			weight = 18,
			exactCashAcceptChance = 0.65,
			exactCashChance = 0.65,
			prefersQris = false,
			qrisBias = 0.30,
			largeNoteBias = 0.60,
			isVIP = false,
			isFraud = false,
			minCompletedTutorials = 0,
			greetings = {
				"Sekalian bayar listrik sama PDAM ya Mas, ini IDPEL-nya udah kucatat.",
				"Bang, tolong cek tagihan rumah beberapa bulan sekalian ya.",
				"Mas, bayar iuran bulanan keluarga ya, struknya jangan lupa dicetak.",
			},
			happyLines = {
				"Sip, struknya rapi buat laporan istri di rumah.",
				"Nah gini baru enak, jelas tercetak semua. Makasih Mas!",
				"Mantap, bulan depan bayar tagihan di sini lagi deh.",
			},
			angryLines = {
				"Wah kelamaan nunggu nih, nanti sore aja deh baliknya.",
				"Antreannya nggak gerak-gerak, lain kali aja ya Mas.",
			},
		},

		bocil_topup = {
			id = "bocil_topup",
			rigName = "bocil_topup",
			displayNames = { "Dika", "Rafi", "Bima", "Gilang" },
			roleLabel = "Bocil Pulsa & Kuota",
			lore = "Anak-anak kampung yang lari dari pos ronda sambil menggenggam uang receh tabungan demi beli kuota malam dan top-up dompet digital bareng teman satu geng.",
			bio = "Bocah ceria langganan isi pulsa dan kuota internet sepulang main sore di lapangan.",
			goldenReceiptTitle = "Struk Emas Kapten Mabar",
			rarityLabel = "Warga Umum",
			accentColor = Color3.fromRGB(76, 178, 112),
			preferredServices = { "pulsa", "topup_ewallet", "ewallet" },
			patienceMin = 60,
			patienceMax = 75,
			tipMultiplier = 1.0,
			multiBillChance = 0.25,
			weight = 16,
			exactCashAcceptChance = 0.45,
			exactCashChance = 0.45,
			prefersQris = false,
			qrisBias = 0.40,
			largeNoteBias = 0.50,
			isVIP = false,
			isFraud = false,
			minCompletedTutorials = 0,
			greetings = {
				"Om, isi pulsa sama top-up dompet digital dong, bentar lagi mabar!",
				"Bang, beli pulsa ya! Uangnya dari celengan sama dikasih Ibu nih.",
				"Om, isi kuota malam dong, temen satu tim udah nunggu!",
			},
			happyLines = {
				"Mantap Om, langsung masuk! Makasih ya!",
				"Asik udah masuk, gas mabar! Makasih Bang!",
				"Makasih Om, besok jajan pulsa sini lagi!",
			},
			angryLines = {
				"Yah keburu ditinggal temen mabar, gajadi deh Om!",
				"Lama banget Bang, beli di depan gang aja ah.",
			},
		},

		karyawan_qris = {
			id = "karyawan_qris",
			rigName = "karyawan_qris",
			displayNames = { "Mas Dimas", "Mbak Nadia", "Mas Fajar", "Mbak Rina" },
			roleLabel = "Karyawan Buru-buru",
			lore = "Pekerja kantoran yang mampir loket sambil melirik jam tangan tiap lima detik. Begitu lihat standee QRIS di meja kasir, wajahnya langsung lega dan royal kasih tip kopi!",
			bio = "Pekerja komuter serba praktis yang mengutamakan pembayaran scan QRIS cepat tanpa kembalian.",
			goldenReceiptTitle = "Struk Emas Anti-Telat Ngantor",
			rarityLabel = "Warga Sibuk",
			accentColor = Color3.fromRGB(52, 168, 178),
			preferredServices = { "topup_ewallet", "ewallet", "pulsa", "transfer_bank", "paket_cod", "token_listrik", "pln_token" },
			patienceMin = 50,
			patienceMax = 64,
			tipMultiplier = 1.35,
			multiBillChance = 0.45,
			weight = 14,
			exactCashAcceptChance = 0.35,
			exactCashChance = 0.35,
			prefersQris = true,
			qrisBias = 0.80,
			largeNoteBias = 0.55,
			isVIP = false,
			isFraud = false,
			minCompletedTutorials = 0,
			greetings = {
				"Bang, bisa scan QRIS kan? Lagi ngejar jam masuk kantor nih.",
				"Mas, prosesin bentar ya, istirahat makan siang mau habis.",
				"Tolong bayarin paket COD sama e-wallet cepat ya Bang, habis ini rapat.",
			},
			happyLines = {
				"Wih ngebut banget pelayanannya, makasih ya!",
				"Keren, praktis dan cepat! Nih lebihnya buat ngopi Bang.",
				"Makasih banyak Mas, aman nggak telat masuk kantor!",
			},
			angryLines = {
				"Aduh udah mepet jam kantor, cabut dulu deh!",
				"Lama banget antreannya, lain kali aja ya.",
			},
		},

		nenek_santai = {
			id = "nenek_santai",
			rigName = "nenek_santai",
			displayNames = { "Nenek Sumi", "Mbah Yati", "Ibu Hajah Aminah" },
			roleLabel = "Nenek Santai",
			lore = "Sesepuh kampung yang paling sabar duduk di kursi tunggu sambil menyapa semua tetangga. Uang tunainya selalu dilipat rapi dari dompet kain batik kesayangan.",
			bio = "Sesepuh kampung ramah dengan kesabaran ekstra dan hampir selalu membawa uang pecahan pas.",
			goldenReceiptTitle = "Struk Emas Doa Sesepuh",
			rarityLabel = "Warga Ramah",
			accentColor = Color3.fromRGB(162, 124, 198),
			preferredServices = { "bpjs", "pdam", "token_listrik", "pln_token", "tagihan_pln", "pln_postpaid" },
			patienceMin = 88,
			patienceMax = 110,
			tipMultiplier = 1.15,
			multiBillChance = 0.35,
			weight = 10,
			exactCashAcceptChance = 0.85,
			exactCashChance = 0.85,
			prefersQris = false,
			qrisBias = 0.15,
			largeNoteBias = 0.30,
			isVIP = false,
			isFraud = false,
			minCompletedTutorials = 0,
			greetings = {
				"Nak, tolong cekin iuran kesehatan sama listrik nenek ya, pelan-pelan aja.",
				"Mas, nenek mau bayar air PDAM sama beli token buat di rumah ya.",
				"Tolong bantu bayarin tagihan nenek ya Nak, ini catatannya.",
			},
			happyLines = {
				"Makasih banyak ya Nak, sehat dan lancar terus rezekinya.",
				"Alhamdulillah, ramah sekali pelayanannya. Makasih Nak.",
				"Struknya nenek simpan baik-baik ya Nak, terima kasih.",
			},
			angryLines = {
				"Aduh kaki nenek udah pegal berdiri lama, pulang dulu ya Nak.",
			},
		},

		mahasiswa_skripsi = {
			id = "mahasiswa_skripsi",
			rigName = "mahasiswa_skripsi",
			displayNames = { "Kak Raka", "Kak Putri", "Kak Bagas", "Kak Nisa" },
			roleLabel = "Mahasiswa Skripsi Ngebut",
			lore = "Penghuni kosan ujung gang yang hidupnya bergantung pada kuota darurat, token listrik tengah malam, dan tebusan paket buku referensi sebelum jadwal bimbingan dosen.",
			bio = "Anak kos semester akhir yang butuh proses serba kilat demi mengejar tenggat revisi.",
			goldenReceiptTitle = "Struk Emas Lulus Sidang",
			rarityLabel = "Warga Kosan",
			accentColor = Color3.fromRGB(92, 142, 230),
			preferredServices = { "pulsa", "topup_ewallet", "ewallet", "token_listrik", "pln_token", "transfer_bank", "paket_cod" },
			patienceMin = 46,
			patienceMax = 60,
			tipMultiplier = 1.45,
			multiBillChance = 0.68,
			weight = 12,
			exactCashAcceptChance = 0.50,
			exactCashChance = 0.55,
			prefersQris = true,
			qrisBias = 0.75,
			largeNoteBias = 0.45,
			isVIP = false,
			isFraud = false,
			minCompletedTutorials = 1,
			greetings = {
				"Bang tolong ngebut isi kuota sama listrik kosan ya, dosen pembimbing udah chat!",
				"Mas, sekalian tebus paket COD buku referensi sama e-wallet ya, deadline revisi malam ini!",
				"Tolong proses kilat Bang, Wi-Fi kosan mati padahal mau unggah bab empat!",
			},
			happyLines = {
				"Wah penyelamat skripsi nih! Makasih banyak Bang, nih bonus tip!",
				"Gokil kenceng banget prosesnya, aman sidang minggu depan!",
				"Mantap Mas, langganan anak kosan satu gang nih!",
			},
			angryLines = {
				"Waduh keburu ditutup portal kampusnya, cari konter lain dulu Bang!",
				"Lama banget nih, dosenku udah nunggu di Zoom!",
			},
		},

		pedagang_pasar = {
			id = "pedagang_pasar",
			rigName = "pedagang_pasar",
			displayNames = { "Yu Darmi", "Pak Haji Somad", "Bu Parmi", "Kang Ujang" },
			roleLabel = "Pedagang Pasar Rakyat",
			lore = "Pulang kulakan subuh langsung mampir loket buat setor belanja dagangan dan bayar listrik kios. Biasanya menyodorkan lembaran Rp50.000 atau Rp100.000 hasil jualan pagi.",
			bio = "Pedagang ulet dengan transaksi bernominal besar dan lembaran uang tunai pecahan tinggi.",
			goldenReceiptTitle = "Struk Emas Laris Manis Pasar",
			rarityLabel = "Mitra Usaha",
			accentColor = Color3.fromRGB(204, 148, 52),
			preferredServices = { "transfer_bank", "paket_cod", "tagihan_pln", "pln_postpaid", "pdam", "bpjs" },
			patienceMin = 64,
			patienceMax = 80,
			tipMultiplier = 1.40,
			multiBillChance = 0.72,
			weight = 12,
			exactCashAcceptChance = 0.80,
			exactCashChance = 0.72,
			prefersQris = false,
			qrisBias = 0.30,
			largeNoteBias = 0.82,
			isVIP = false,
			isFraud = false,
			minCompletedTutorials = 1,
			greetings = {
				"Mas, setoran belanja kios pasar sekalian bayar listrik sama air ya, nominalnya agak gede!",
				"Bang, titip transfer kulakan sayur sama tebus paket COD dagangan ya!",
				"Tolong itungin tagihan kios tiga bulan ya Mas, ini uang hasil dagang pagi tadi.",
			},
			happyLines = {
				"Cocok hitungannya pas! Nih lebihnya buat beli gorengan ya Mas!",
				"Enak bayar di sini, kasirnya cekatan nggak salah hitung. Laris manis ya!",
				"Sip, beres setoran pasar hari ini. Makasih banyak Bang!",
			},
			angryLines = {
				"Waduh kios di pasar nggak ada yang jaga kalau kelamaan antre, balik dulu deh!",
				"Lama bener Mas, keburu layu sayur daganganku!",
			},
		},

		penipu_kasbon = {
			id = "penipu_kasbon",
			rigName = "penipu_kasbon",
			displayNames = { "Bang Modusan", "Oknum Kasbon", "Mas Ngeles", "Kang Tipu" },
			roleLabel = "Terindikasi Modus Kasbon",
			lore = "Suka pura-pura akrab ngaku kenalan pengurus RT supaya diizinkan kasbon pulsa atau menyodorkan bukti transfer editan. Kasir bermata jeli wajib tegas menolak!",
			bio = "Oknum bermodus kasbon dan bukti bayar palsu — tolak tegas agar saldo aman dan reputasi naik!",
			goldenReceiptTitle = "Struk Emas Perisai Anti-Kasbon",
			rarityLabel = "Waspada Modus",
			accentColor = Color3.fromRGB(214, 78, 72),
			preferredServices = { "pulsa", "topup_ewallet", "ewallet", "transfer_bank", "paket_cod" },
			patienceMin = 44,
			patienceMax = 58,
			tipMultiplier = 0.0,
			multiBillChance = 0.50,
			weight = 7,
			exactCashAcceptChance = 0.0,
			exactCashChance = 0.0,
			prefersQris = false,
			qrisBias = 0.0,
			largeNoteBias = 0.90,
			isVIP = false,
			isFraud = true,
			fraudMode = "KASBON_MODUS",
			fraudHint = "Minta kasbon dulu / uang meragukan — tolak sebelum rugi!",
			fraudPenaltyCash = 7500,
			fraudRejectRepBonus = 2,
			minCompletedTutorials = 3, -- Tidak pernah muncul saat 3 transaksi onboarding awal!
			greetings = {
				"Ssst Bang, isiin dulu ya, dompet ketinggalan di jok motor... besok kubayar dua kali lipat!",
				"Mas, cetak struknya dulu aja buat bukti, uangnya nyusul habis gajian minggu depan ya hehe.",
				"Bang, prosesin cepat jangan dilihat lama-lama uangnya, agak luntur kehujanan dikit kok!",
			},
			happyLines = {
				"Hehe makasih ya Bang udah dikasih kasbon... kapan-kapan mampir lagi!",
			},
			angryLines = {
				"Ck, lama amat, padahal cuma minta talangin sebentar!",
			},
			fraudRejectedLines = {
				"Eh ketahuan ya Bang! Yaudah gajadi kasbon deh, jeli amat kasirnya!",
				"Waduh galak bener loketnya nggak terima kasbon, kabur ah!",
				"Yah gagal modusnya, kasir sini matanya tajam bener!",
			},
		},

		vip_juragan = {
			id = "vip_juragan",
			rigName = "vip_juragan",
			displayNames = { "Juragan Haryo", "Bos Hendrawan", "Bu Hajah Kartika" },
			roleLabel = "Juragan Ruko (Tamu VIP)",
			lore = "Pemilik deretan kontrakan dan gudang sembako se-kecamatan. Sekali datang langsung borong banyak tagihan dengan komisi 3x lipat, tip 2,5x, serta jaminan Struk Emas!",
			bio = "Tamu VIP langka pembawa borongan tagihan usaha dengan komisi 3,0x dan bonus tip 2,5x!",
			goldenReceiptTitle = "Struk Emas Mahkota Juragan",
			rarityLabel = "Tamu VIP Langka",
			accentColor = Color3.fromRGB(242, 188, 42),
			preferredServices = { "transfer_bank", "paket_cod", "tagihan_pln", "pln_postpaid", "bpjs", "pdam" },
			patienceMin = 54,
			patienceMax = 68,
			tipMultiplier = 2.5,
			multiBillChance = 0.85,
			weight = 6,
			exactCashAcceptChance = 0.60,
			exactCashChance = 0.60,
			prefersQris = true,
			qrisBias = 0.65,
			largeNoteBias = 0.90,
			isVIP = true,
			isFraud = false,
			minCompletedTutorials = 2,
			greetings = {
				"Mas, bayar tagihan ruko sama kontrakan beberapa pintu sekalian ya. Kalau cekatan ada bonus besar!",
				"Bang, prosesin setoran usaha sama listrik gudang cepat ya, struknya yang rapi!",
			},
			happyLines = {
				"Pelayanan kelas satu! Nih bonus spesial buat loket andalan kampung!",
				"Cekatan dan akurat! Pantas loketmu makin ramai, pertahankan!",
			},
			angryLines = {
				"Wah saya ada jadwal ketemu klien, belum sempat nunggu lama Mas.",
			},
		},
	} :: { [string]: ArchetypeConfig },

	ArchetypeOrder = {
		"ibu_token",
		"bapak_tagihan",
		"bocil_topup",
		"karyawan_qris",
		"nenek_santai",
		"mahasiswa_skripsi",
		"pedagang_pasar",
		"penipu_kasbon",
		"vip_juragan",
	},
}

-- Mengonversi ID layanan alias M2 (mis. "pln_token", "ewallet", "paket_cod") ke key TransactionsConfig.Services
function CustomersConfig.resolveServiceId(serviceId: string): string
	if typeof(serviceId) ~= "string" then
		return "pulsa"
	end
	return SERVICE_ALIASES[serviceId] or serviceId
end

function CustomersConfig.getArchetype(archetypeId: string): ArchetypeConfig?
	if typeof(archetypeId) ~= "string" then
		return nil
	end
	return CustomersConfig.Archetypes[archetypeId]
end

-- Menghitung peluang spawn efektif pelanggan VIP (~5% dasar + bonus papan nama loket).
function CustomersConfig.getVIPSpawnChance(signLevel: number?, vipBonusOverride: number?): number
	local vipArch = CustomersConfig.Archetypes.vip_juragan
	local vipWeight = if vipArch then vipArch.weight else 6
	local bonus = 0
	if typeof(vipBonusOverride) == "number" and vipBonusOverride == vipBonusOverride then
		bonus = math.max(0, vipBonusOverride)
	elseif typeof(signLevel) == "number" and signLevel == signLevel then
		local lv = math.clamp(math.floor(signLevel), 0, 4)
		if lv >= 2 then
			bonus = (lv - 1) * 0.01
		end
	end
	local boostedVipWeight = vipWeight + math.floor(bonus * 200)
	local totalWeight = 0
	for _, id in ipairs(CustomersConfig.ArchetypeOrder) do
		local arch = CustomersConfig.Archetypes[id]
		if arch then
			if arch.isVIP then
				totalWeight += boostedVipWeight
			else
				totalWeight += arch.weight
			end
		end
	end
	if totalWeight <= 0 then
		return CustomersConfig.BaseVIPSpawnRate
	end
	return boostedVipWeight / totalWeight
end

export type AdaptivePatienceParams = {
	basePatience: number,
	dayIndex: number?,
	totalServed: number?,
	adaptiveSkill: number?,
	isFirst: boolean?,
	isComplexOrder: boolean?,
}

export type AdaptivePatienceBreakdown = {
	progressMult: number,
	skillMult: number,
	floorSec: number,
	ceilingSec: number,
	rawScaled: number,
}

export type EffectiveDrainParams = {
	state: string,
	acDrainMult: number?,
	seatedDrainMult: number?,
	isPlayerBehindCounter: boolean?,
	tiredLevel: number?,
}

local function isFinite(n: any): boolean
	return typeof(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- Pengali progresi hari & jam terbang: awal longgar (~1.85x) -> menengah (1.45x..1.05x) -> mahir (0.95x..0.82x).
function CustomersConfig.computeProgressionPatienceMult(dayIndex: number?, totalServed: number?): number
	local cfg = CustomersConfig.AdaptivePatience
	local day = if isFinite(dayIndex) then math.max(1, math.floor(dayIndex :: number)) else 1
	local served = if isFinite(totalServed) then math.max(0, math.floor(totalServed :: number)) else 0

	local dayMult: number
	if day <= cfg.BeginnerMaxDay then
		local span = math.max(1, cfg.BeginnerMaxDay)
		local frac = math.clamp((day - 1) / span, 0, 1)
		dayMult = cfg.BeginnerStartMult - frac * (cfg.BeginnerStartMult - cfg.BeginnerEndMult)
	elseif day <= cfg.MidEndDay then
		local span = math.max(1, cfg.MidEndDay - cfg.MidStartDay)
		local frac = math.clamp((day - cfg.MidStartDay) / span, 0, 1)
		dayMult = cfg.MidStartMult - frac * (cfg.MidStartMult - cfg.MidEndMult)
	else
		local extraDays = math.min(10, math.max(0, day - (cfg.MidEndDay + 1)))
		dayMult = math.max(
			cfg.VeteranMinMult,
			cfg.VeteranStartMult - (extraDays / 10) * (cfg.VeteranStartMult - cfg.VeteranMinMult)
		)
	end

	local servedMult: number
	if served <= cfg.BeginnerMaxServed then
		local frac = math.clamp(served / math.max(1, cfg.BeginnerMaxServed), 0, 1)
		servedMult = cfg.BeginnerStartMult - frac * (cfg.BeginnerStartMult - cfg.BeginnerEndMult)
	elseif served <= cfg.MidEndServed then
		local span = math.max(1, cfg.MidEndServed - cfg.MidStartServed)
		local frac = math.clamp((served - cfg.MidStartServed) / span, 0, 1)
		servedMult = cfg.MidStartMult - frac * (cfg.MidStartMult - cfg.MidEndMult)
	else
		local extraServed = math.min(60, math.max(0, served - (cfg.MidEndServed + 1)))
		servedMult = math.max(
			cfg.VeteranMinMult,
			cfg.VeteranStartMult - (extraServed / 60) * (cfg.VeteranStartMult - cfg.VeteranMinMult)
		)
	end

	return math.min(dayMult, servedMult)
end

-- Memperbarui skor adaptif performa pemain pada rentang [-1.0 .. +1.0].
function CustomersConfig.updateAdaptiveSkill(
	currentSkill: number?,
	outcome: "fast_success" | "normal_success" | "failure"
): number
	local cfg = CustomersConfig.AdaptivePatience
	local cur = if isFinite(currentSkill) then math.clamp(currentSkill :: number, cfg.SkillMin, cfg.SkillMax) else 0
	local delta = 0
	if outcome == "fast_success" then
		delta = cfg.SkillDeltaFastSuccess
	elseif outcome == "normal_success" then
		delta = cfg.SkillDeltaNormalSuccess
	elseif outcome == "failure" then
		delta = cfg.SkillDeltaFailure
	end
	local nextVal = math.clamp(cur + delta, cfg.SkillMin, cfg.SkillMax)
	-- Bulatkan ke 3 desimal agar tidak terjadi drift floating-point
	return math.floor(nextVal * 1000 + 0.5) / 1000
end

-- Fungsi murni penghitung durasi kesabaran adaptif (DDA) dengan floor & ceiling aman.
function CustomersConfig.computeAdaptivePatience(params: AdaptivePatienceParams): (number, AdaptivePatienceBreakdown)
	local cfg = CustomersConfig.AdaptivePatience
	local isFirst = params.isFirst == true
	local isComplex = params.isComplexOrder == true
	local floorSec = if isComplex then cfg.MinPatienceComplexSec else cfg.MinPatienceSec
	local ceilingSec = cfg.MaxPatienceSec

	if isFirst then
		return cfg.FirstCustomerPatienceSec, {
			progressMult = cfg.BeginnerStartMult,
			skillMult = 1.0,
			floorSec = floorSec,
			ceilingSec = ceilingSec,
			rawScaled = cfg.FirstCustomerPatienceSec,
		}
	end

	local baseSec = if isFinite(params.basePatience) then math.max(30, params.basePatience) else 65
	local progressMult = CustomersConfig.computeProgressionPatienceMult(params.dayIndex, params.totalServed)
	local skill = if isFinite(params.adaptiveSkill)
		then math.clamp(params.adaptiveSkill :: number, cfg.SkillMin, cfg.SkillMax)
		else 0

	local skillMult: number
	if skill < 0 then
		skillMult = 1.0 + math.abs(skill) * cfg.StruggleRelaxMax
	elseif skill > 0 then
		skillMult = 1.0 - skill * cfg.ProTightenMax
	else
		skillMult = 1.0
	end

	local rawScaled = baseSec * progressMult * skillMult
	local finalSec = math.clamp(math.floor(rawScaled + 0.5), floorSec, ceilingSec)
	return finalSec, {
		progressMult = progressMult,
		skillMult = skillMult,
		floorSec = floorSec,
		ceilingSec = ceilingSec,
		rawScaled = rawScaled,
	}
end

-- Fungsi murni laju berkurangnya kesabaran per detik (perlindungan aktif di meja, AC, kursi tunggu, & ngantuk).
function CustomersConfig.computeEffectiveDrainRate(params: EffectiveDrainParams): number
	local cfg = CustomersConfig.AdaptivePatience
	local st = tostring(params.state or "")
	local stateMult = 0

	if st == "QUEUING_STANDING" then
		stateMult = 1.0
	elseif st == "QUEUING_SEATED" then
		local seatRaw = if isFinite(params.seatedDrainMult) then (params.seatedDrainMult :: number) else cfg.SeatedBaseDrainMult
		stateMult = math.clamp(math.min(cfg.SeatedBaseDrainMult, seatRaw), 0.30, cfg.SeatedBaseDrainMult)
	elseif st == "WAITING_INPUT" then
		stateMult = if params.isPlayerBehindCounter == true then cfg.ActiveServeDrainMult else 1.0
	elseif st == "CASH_HANDLING" or st == "AWAITING_PAYMENT" or st == "QRIS_CONFIRM" or st == "READY_TO_PRINT" or st == "PROCESSING_PC" then
		stateMult = cfg.ActiveServeDrainMult
	elseif st == "PRINTING_RECEIPT" or st == "READY_HANDOVER" then
		stateMult = cfg.PrintingHandoverDrainMult
	elseif st == "PC_STALLED" or st == "PRINTER_JAMMED" then
		stateMult = cfg.DisruptionDrainMult
	else
		return 0
	end

	local acMult = if isFinite(params.acDrainMult) then math.clamp(params.acDrainMult :: number, 0.50, 1.0) else 1.0
	local tiredLv = if isFinite(params.tiredLevel) then math.max(0, math.floor(params.tiredLevel :: number)) else 0
	local tiredMult = if tiredLv > 0 then cfg.TiredDrainMult else 1.0

	-- Hormati efek ngantuk (+20% drain) tanpa melewati batas adil saat pemain sedang aktif melayani/mencetak
	local effective = stateMult * acMult * tiredMult
	local cap = if st == "PRINTING_RECEIPT" or st == "READY_HANDOVER"
		then cfg.PrintingHandoverDrainMult * tiredMult
		elseif st == "QUEUING_SEATED" then stateMult * tiredMult
		else cfg.MaxEffectiveDrainMult
	return math.min(effective, cap)
end

return CustomersConfig
