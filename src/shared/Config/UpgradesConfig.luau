--!strict
-- UpgradesConfig.luau
-- Seluruh 12 upgrade data-driven Milestone 2 untuk Tycoon Loket PPOB (sesuai Revisi v1.1).
-- Harga disetel agar upgrade pertama (sign_level Lv.1 = Rp4.000) tetap terbeli <30 detik,
-- lengkap dengan validasi prerequisite eksplisit untuk Shop 4-tab & EconomyService.

export type UpgradeTier = {
	name: string,
	cost: number,
	description: string,
	asset: string?,
	requires: { [string]: number }?,
	-- Efek spesifik per jenis upgrade:
	processSec: number?,
	lagChance: number?,
	printSec: number?,
	jamChance: number?,
	spawnMult: number?,
	vipBonus: number?,
	patienceDrainMult: number?,
	tipMult: number?,
	seats: number?,
	seatedDrainMult: number?,
	capMult: number?,
	autoSuggest: boolean?,
	qrisChance: number?,
	routerDownMult: number?,
	autoRecoverSec: number?,
	mcbTripMult: number?,
	commissionMult: number?,
	maxCounters: number?,
	counters: number?,
	count: number?,
}

export type UpgradeDefinition = {
	id: string,
	displayName: string,
	category: "alat" | "fasilitas" | "karyawan",
	tab: "Peralatan" | "Kenyamanan & Lahan" | "Karyawan",
	minLevel: number,
	maxLevel: number,
	tiers: { [number]: UpgradeTier },
}

local UPGRADE_ORDER: { string } = {
	-- Tab 1: Peralatan (6 upgrade)
	"pc_level",
	"printer_level",
	"drawer_level",
	"qris_unlock",
	"router_backup",
	"stabilizer_listrik",
	-- Tab 2: Kenyamanan & Lahan (5 upgrade)
	"sign_level",
	"ac_level",
	"seating_level",
	"plot_expand",
	"counter_unlock",
	-- Tab 3: Karyawan (1 upgrade multi-tier untuk Loket 2 & Loket 3)
	"hire_kasir",
}

local PREREQ_CHECK_ORDER: { string } = {
	"plot_expand",
	"counter_unlock",
	"sign_level",
	"pc_level",
	"printer_level",
	"drawer_level",
	"ac_level",
	"seating_level",
	"qris_unlock",
	"router_backup",
	"stabilizer_listrik",
	"hire_kasir",
}

local DEFINITIONS: { [string]: UpgradeDefinition } = {
	sign_level = {
		id = "sign_level",
		displayName = "Papan Nama Loket",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 0,
		maxLevel = 4,
		tiers = {
			[0] = {
				name = "Kardus Tulis Tangan",
				cost = 0,
				spawnMult = 1.0,
				vipBonus = 0.0,
				asset = "sign_0",
				description = "Plang kardus sederhana di depan teras loket.",
			},
			[1] = {
				name = "Spanduk Terpal Baru",
				cost = 4000,
				spawnMult = 1.2,
				vipBonus = 0.0,
				asset = "sign_1",
				description = "+20% pelanggan datang ke loket, spanduk rapi!",
			},
			[2] = {
				name = "Banner Cetak Rapi",
				cost = 65000,
				spawnMult = 1.4,
				vipBonus = 0.01,
				asset = "sign_2",
				description = "+40% laju warga & mulai menarik pelanggan besar.",
			},
			[3] = {
				name = "Neon Box Hangat",
				cost = 240000,
				spawnMult = 1.65,
				vipBonus = 0.02,
				asset = "sign_3",
				description = "+65% laju pelanggan, menyala terang saat sore & malam.",
			},
			[4] = {
				name = "Signage Digital LED",
				cost = 580000,
				spawnMult = 1.9,
				vipBonus = 0.03,
				asset = "sign_4",
				description = "+90% laju pelanggan & peluang tamu VIP maksimal!",
			},
		},
	},

	pc_level = {
		id = "pc_level",
		displayName = "Komputer Loket",
		category = "alat",
		tab = "Peralatan",
		minLevel = 1,
		maxLevel = 5,
		tiers = {
			[1] = {
				name = "PC Jadul",
				cost = 0,
				processSec = 3.2,
				lagChance = 0.14,
				asset = "pc_1",
				description = "Komputer tabung lawas, proses 3.2 dtk & kadang ngelag.",
			},
			[2] = {
				name = "RAM Tambahan",
				cost = 10000,
				processSec = 2.5,
				lagChance = 0.09,
				asset = "pc_2",
				description = "Proses cek IDPEL turun ke 2.5 dtk, jarang macet.",
			},
			[3] = {
				name = "PC Kantor Rapi",
				cost = 95000,
				processSec = 1.9,
				lagChance = 0.05,
				asset = "pc_3",
				description = "Monitor LCD bersih, proses makin ringan 1.9 dtk.",
			},
			[4] = {
				name = "Dual Monitor Kasir",
				cost = 280000,
				processSec = 1.4,
				lagChance = 0.025,
				asset = "pc_4",
				description = "Layar ganda kasir cekatan, proses cepat 1.4 dtk.",
			},
			[5] = {
				name = "Workstation Pro",
				cost = 620000,
				processSec = 1.0,
				lagChance = 0.008,
				asset = "pc_5",
				description = "Proses kilat 1.0 dtk & nyaris anti-macet!",
			},
		},
	},

	printer_level = {
		id = "printer_level",
		displayName = "Printer Dot Matrix 9-Pin",
		category = "alat",
		tab = "Peralatan",
		minLevel = 1,
		maxLevel = 5,
		tiers = {
			[1] = {
				name = "Dot Matrix Lama",
				cost = 0,
				printSec = 2.8,
				jamChance = 0.12,
				asset = "printer_1",
				description = "Printer pita 9-pin klasik, cetak 2.8 dtk.",
			},
			[2] = {
				name = "Dot Matrix Terawat",
				cost = 35000,
				printSec = 2.1,
				jamChance = 0.08,
				asset = "printer_2",
				description = "Pita baru, cetak struk 2.1 dtk & jarang nyangkut.",
			},
			[3] = {
				name = "Dot Matrix Cepat",
				cost = 120000,
				printSec = 1.6,
				jamChance = 0.05,
				asset = "printer_3",
				description = "Dilengkapi rak kertas kontinyu, cetak 1.6 dtk.",
			},
			[4] = {
				name = "Dot Matrix Heavy-Duty",
				cost = 320000,
				printSec = 1.2,
				jamChance = 0.02,
				asset = "printer_4",
				description = "Tahan cetak struk bertumpuk 1.2 dtk.",
			},
			[5] = {
				name = "Printer Loket Pro",
				cost = 680000,
				printSec = 0.85,
				jamChance = 0.005,
				asset = "printer_5",
				description = "Cetak struk super kencang 0.85 dtk & stabil!",
			},
		},
	},

	ac_level = {
		id = "ac_level",
		displayName = "Pendingin Ruangan",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 0,
		maxLevel = 3,
		tiers = {
			[0] = {
				name = "Tanpa Kipas",
				cost = 0,
				patienceDrainMult = 1.0,
				tipMult = 1.0,
				description = "Ruangan belum memakai pendingin.",
			},
			[1] = {
				name = "Kipas Angin Berdiri",
				cost = 20000,
				patienceDrainMult = 0.86,
				tipMult = 1.05,
				asset = "ac_1",
				description = "Angin sepoi membuat pelanggan lebih betah menunggu.",
			},
			[2] = {
				name = "AC Split 1 PK",
				cost = 150000,
				patienceDrainMult = 0.74,
				tipMult = 1.15,
				asset = "ac_2",
				description = "Ruangan terasa adem, warga jauh lebih sabar mengantre.",
			},
			[3] = {
				name = "AC Split Ganda + Purifier",
				cost = 450000,
				patienceDrainMult = 0.62,
				tipMult = 1.25,
				asset = "ac_3",
				description = "Sejuk merata ke seluruh loket, antrean terasa sangat nyaman.",
			},
		},
	},

	seating_level = {
		id = "seating_level",
		displayName = "Kursi Tunggu Antrean",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 0,
		maxLevel = 3,
		tiers = {
			[0] = {
				name = "Berdiri Aja",
				cost = 0,
				seats = 0,
				seatedDrainMult = 1.0,
				description = "Belum ada kursi tunggu, semua antrean berdiri.",
			},
			[1] = {
				name = "Kursi Plastik (4 Kursi)",
				cost = 55000,
				seats = 4,
				seatedDrainMult = 0.62,
				asset = "seating_1",
				description = "Pasang 4 kursi plastik agar warga bisa duduk santai saat mengantre.",
			},
			[2] = {
				name = "Bangku Besi (6 Kursi)",
				cost = 180000,
				seats = 6,
				seatedDrainMult = 0.52,
				asset = "seating_2",
				description = "Pasang 6 bangku tunggu besi agar antrean duduk jauh lebih sabar.",
			},
			[3] = {
				name = "Sofa Tunggu (8 Kursi)",
				cost = 420000,
				seats = 8,
				seatedDrainMult = 0.42,
				asset = "seating_3",
				description = "Pasang 8 sofa tunggu empuk agar warga betah menunggu giliran.",
			},
		},
	},

	drawer_level = {
		id = "drawer_level",
		displayName = "Laci Kas Kembalian",
		category = "alat",
		tab = "Peralatan",
		minLevel = 1,
		maxLevel = 3,
		tiers = {
			[1] = {
				name = "Kotak Kaleng Biasa",
				cost = 0,
				capMult = 1.0,
				autoSuggest = false,
				description = "Kapasitas laci kas dasar per pecahan Rupiah.",
			},
			[2] = {
				name = "Laci Sekat Besi",
				cost = 80000,
				capMult = 1.6,
				autoSuggest = true,
				description = "Kapasitas pecahan +60% & bantu susun kembalian rapi.",
			},
			[3] = {
				name = "Brankas Kasir Besar",
				cost = 240000,
				capMult = 2.5,
				autoSuggest = true,
				description = "Kapasitas pecahan 2.5x lipat, stok receh jauh lebih lega!",
			},
		},
	},

	counter_unlock = {
		id = "counter_unlock",
		displayName = "Meja Loket Tambahan",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 1,
		maxLevel = 3,
		tiers = {
			[1] = {
				name = "1 Meja Loket",
				cost = 0,
				counters = 1,
				description = "Meja Loket 1 aktif untuk melayani warga.",
			},
			[2] = {
				name = "2 Meja Loket",
				cost = 300000,
				counters = 2,
				requires = { plot_expand = 1 },
				description = "Aktifkan Counter 2 di sayap kanan (syarat Kasir Pegawai #1).",
			},
			[3] = {
				name = "3 Meja Loket",
				cost = 750000,
				counters = 3,
				requires = { plot_expand = 2 },
				description = "Aktifkan Counter 3 di sayap penuh (syarat Kasir Pegawai #2).",
			},
		},
	},

	plot_expand = {
		id = "plot_expand",
		displayName = "Perluasan Bangunan",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 0,
		maxLevel = 2,
		tiers = {
			[0] = {
				name = "Teras Kampung",
				cost = 0,
				commissionMult = 1.0,
				maxCounters = 1,
				asset = "plot_expand_0",
				description = "Loket awal di mulut gang kampung.",
			},
			[1] = {
				name = "Etalase Kaca (Sayap #1)",
				cost = 220000,
				commissionMult = 1.2,
				maxCounters = 2,
				asset = "plot_expand_1",
				description = "Buka lahan Sayap #1 (+20% komisi, buka layanan baru & slot Loket 2).",
			},
			[2] = {
				name = "Ruko Modern (Sayap #2)",
				cost = 650000,
				commissionMult = 1.45,
				maxCounters = 3,
				asset = "plot_expand_2",
				description = "Buka kavling penuh (+45% komisi & slot Loket 3)!",
			},
		},
	},

	hire_kasir = {
		id = "hire_kasir",
		displayName = "Rekrut Kasir Pegawai",
		category = "karyawan",
		tab = "Karyawan",
		minLevel = 0,
		maxLevel = 2,
		tiers = {
			[0] = {
				name = "Belum Ada Pegawai",
				cost = 0,
				count = 0,
				description = "Semua pelanggan dilayani sendiri olehmu di Loket 1.",
			},
			[1] = {
				name = "Kasir Pegawai #1 (Loket 2)",
				cost = 380000,
				count = 1,
				requires = { counter_unlock = 2 },
				asset = "kasir_npc_default",
				description = "Kasir R15 otomatis melayani pelanggan di Loket 2 & menumpuk komisi di nampan.",
			},
			[2] = {
				name = "Kasir Pegawai #2 (Loket 3)",
				cost = 780000,
				count = 2,
				requires = { counter_unlock = 3 },
				asset = "kasir_npc_default",
				description = "Kasir R15 kedua otomatis melayani pelanggan di Loket 3!",
			},
		},
	},

	qris_unlock = {
		id = "qris_unlock",
		displayName = "Pembayaran QRIS",
		category = "alat",
		tab = "Peralatan",
		minLevel = 0,
		maxLevel = 1,
		tiers = {
			[0] = {
				name = "Belum Aktif (Tunai Saja)",
				cost = 0,
				qrisChance = 0.0,
				description = "Pembayaran masih tunai dan wajib susun kembalian.",
			},
			[1] = {
				name = "Standee QRIS Aktif",
				cost = 140000,
				qrisChance = 0.45,
				asset = "qris_standee",
				description = "Buka opsi scan QRIS instan bebas uang kembalian fisik!",
			},
		},
	},

	router_backup = {
		id = "router_backup",
		displayName = "Router Wi-Fi Cadangan",
		category = "alat",
		tab = "Peralatan",
		minLevel = 0,
		maxLevel = 1,
		tiers = {
			[0] = {
				name = "Modem Standar",
				cost = 0,
				routerDownMult = 1.0,
				autoRecoverSec = 0,
				description = "Koneksi internet dasar, perlu restart manual bila putus.",
			},
			[1] = {
				name = "Router Antena Ganda + Backup",
				cost = 110000,
				routerDownMult = 0.35,
				autoRecoverSec = 6.0,
				asset = "router_box",
				description = "Pangkas risiko koneksi putus 65% agar QRIS & PC tetap ngebut!",
			},
		},
	},

	stabilizer_listrik = {
		id = "stabilizer_listrik",
		displayName = "Stabilizer Listrik MCB",
		category = "alat",
		tab = "Peralatan",
		minLevel = 0,
		maxLevel = 1,
		tiers = {
			[0] = {
				name = "Daya Listrik Standar",
				cost = 0,
				mcbTripMult = 1.0,
				description = "MCB loket bisa jeglek saat beban alat sedang tinggi.",
			},
			[1] = {
				name = "Stabilizer Tegangan Otomatis",
				cost = 135000,
				mcbTripMult = 0.30,
				description = "Pangkas risiko MCB jeglek 70% walau AC & semua loket menyala!",
			},
		},
	},
}

local UpgradesConfig = {
	Order = UPGRADE_ORDER,
	Tabs = { "Peralatan", "Kenyamanan & Lahan", "Karyawan", "Toko VIP [Draft]" },
	Definitions = DEFINITIONS,

	sign_level = DEFINITIONS.sign_level,
	pc_level = DEFINITIONS.pc_level,
	printer_level = DEFINITIONS.printer_level,
	ac_level = DEFINITIONS.ac_level,
	seating_level = DEFINITIONS.seating_level,
	drawer_level = DEFINITIONS.drawer_level,
	counter_unlock = DEFINITIONS.counter_unlock,
	plot_expand = DEFINITIONS.plot_expand,
	hire_kasir = DEFINITIONS.hire_kasir,
	qris_unlock = DEFINITIONS.qris_unlock,
	router_backup = DEFINITIONS.router_backup,
	stabilizer_listrik = DEFINITIONS.stabilizer_listrik,
}

function UpgradesConfig.getDefinition(upgradeId: string): UpgradeDefinition?
	if typeof(upgradeId) ~= "string" then
		return nil
	end
	return DEFINITIONS[upgradeId]
end

-- Mengecek apakah prerequisite untuk naik ke level berikutnya (atau `targetLevel` eksplisit) sudah terpenuhi.
-- Mengembalikan `(true, nil)` bila terpenuhi (atau sudah maxLevel), atau `(false, pesanBahasaIndonesia)` bila terkunci.
function UpgradesConfig.checkPrerequisite(
	upgradeId: string,
	upgrades: { [string]: number }?,
	targetLevel: number?
): (boolean, string?)
	if typeof(upgradeId) ~= "string" then
		return false, "ID upgrade tidak valid."
	end
	local def = DEFINITIONS[upgradeId]
	if not def then
		return false, "Upgrade tidak ditemukan."
	end

	local stateMap: { [string]: number } = upgrades or {}
	local rawCur = stateMap[upgradeId]
	local currentLevel = if typeof(rawCur) == "number" and rawCur == rawCur then math.floor(rawCur) else def.minLevel
	local desiredLevel = if typeof(targetLevel) == "number" and targetLevel == targetLevel
		then math.floor(targetLevel)
		else (currentLevel + 1)

	if desiredLevel <= def.minLevel or desiredLevel > def.maxLevel then
		return true, nil
	end

	local tier = def.tiers[desiredLevel]
	if not tier or not tier.requires then
		return true, nil
	end

	for _, reqId in ipairs(PREREQ_CHECK_ORDER) do
		local reqMinLv = tier.requires[reqId]
		if reqMinLv ~= nil then
			local reqDef = DEFINITIONS[reqId]
			local defaultLv = if reqDef then reqDef.minLevel else 0
			local rawOwnedLv = stateMap[reqId]
			local ownedLv = if typeof(rawOwnedLv) == "number" and rawOwnedLv == rawOwnedLv
				then math.floor(rawOwnedLv)
				else defaultLv

			if ownedLv < reqMinLv then
				local reqName = if reqDef then reqDef.displayName else reqId
				local reqTier = if reqDef then reqDef.tiers[reqMinLv] else nil
				local reqTierLabel = if reqTier then string.format(" (%s)", reqTier.name) else ""
				return false, string.format("Butuh %s Lv.%d%s dulu!", reqName, reqMinLv, reqTierLabel)
			end
		end
	end

	-- Fallback bila ada key prerequisite di luar PREREQ_CHECK_ORDER
	for reqId, reqMinLv in pairs(tier.requires) do
		local reqDef = DEFINITIONS[reqId]
		local defaultLv = if reqDef then reqDef.minLevel else 0
		local rawOwnedLv = stateMap[reqId]
		local ownedLv = if typeof(rawOwnedLv) == "number" and rawOwnedLv == rawOwnedLv
			then math.floor(rawOwnedLv)
			else defaultLv
		if ownedLv < reqMinLv then
			local reqName = if reqDef then reqDef.displayName else reqId
			return false, string.format("Butuh %s Lv.%d dulu!", reqName, reqMinLv)
		end
	end

	return true, nil
end

return UpgradesConfig
