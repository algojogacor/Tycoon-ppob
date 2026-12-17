--!strict
-- UpgradesConfig.luau
-- Seluruh upgrade data-driven untuk Tycoon Loket PPOB.
-- Harga disetel agar upgrade pertama (sign_level 1) terbeli <30 detik.

local UpgradesConfig = {
	pc_level = {
		displayName = "Komputer Loket",
		category = "alat",
		minLevel = 1,
		maxLevel = 5,
		tiers = {
			[1] = { name = "PC Jadul", cost = 0, processSec = 3.2, lagChance = 0.14, asset = "pc_1" },
			[2] = { name = "RAM Tambahan", cost = 10000, processSec = 2.5, lagChance = 0.09, asset = "pc_2" },
			[3] = { name = "PC Kantor Rapi", cost = 95000, processSec = 1.9, lagChance = 0.05, asset = "pc_3" },
			[4] = { name = "Dual Monitor", cost = 280000, processSec = 1.4, lagChance = 0.025, asset = "pc_4" },
			[5] = { name = "Workstation Pro", cost = 620000, processSec = 1.0, lagChance = 0.008, asset = "pc_5" },
		},
	},

	printer_level = {
		displayName = "Printer Dot Matrix 9-Pin",
		category = "alat",
		minLevel = 1,
		maxLevel = 5,
		tiers = {
			[1] = { name = "Dot Matrix Lama", cost = 0, printSec = 2.8, jamChance = 0.12, asset = "printer_1" },
			[2] = { name = "Dot Matrix Terawat", cost = 35000, printSec = 2.1, jamChance = 0.08, asset = "printer_2" },
			[3] = { name = "Dot Matrix Cepat", cost = 120000, printSec = 1.6, jamChance = 0.05, asset = "printer_3" },
			[4] = { name = "Dot Matrix Heavy-Duty", cost = 320000, printSec = 1.2, jamChance = 0.02, asset = "printer_4" },
			[5] = { name = "Printer Loket Pro", cost = 680000, printSec = 0.85, jamChance = 0.005, asset = "printer_5" },
		},
	},

	sign_level = {
		displayName = "Papan Nama Loket",
		category = "fasilitas",
		minLevel = 0,
		maxLevel = 4,
		tiers = {
			[0] = { name = "Kardus Tulis Tangan", cost = 0, spawnMult = 1.0, vipBonus = 0.0 },
			[1] = { name = "Spanduk Terpal Baru", cost = 4000, spawnMult = 1.2, vipBonus = 0.0, asset = "sign_1" },
			[2] = { name = "Banner Cetak Rapi", cost = 65000, spawnMult = 1.4, vipBonus = 0.01, asset = "sign_2" },
			[3] = { name = "Neon Box Hangat", cost = 240000, spawnMult = 1.65, vipBonus = 0.02, asset = "sign_3" },
			[4] = { name = "Signage Digital", cost = 580000, spawnMult = 1.9, vipBonus = 0.03, asset = "sign_4" },
		},
	},

	ac_level = {
		displayName = "Pendingin Ruangan",
		category = "fasilitas",
		minLevel = 0,
		maxLevel = 3,
		tiers = {
			[0] = { name = "Tanpa Kipas (Gerah)", cost = 0, patienceDrainMult = 1.15, tipMult = 1.0 },
			[1] = { name = "Kipas Angin Berdiri", cost = 20000, patienceDrainMult = 1.0, tipMult = 1.05, asset = "ac_1" },
			[2] = { name = "AC Split 1 PK", cost = 150000, patienceDrainMult = 0.85, tipMult = 1.15, asset = "ac_2" },
			[3] = { name = "AC Split Ganda", cost = 450000, patienceDrainMult = 0.75, tipMult = 1.25, asset = "ac_3" },
		},
	},

	seating_level = {
		displayName = "Kursi Tunggu Antrean",
		category = "fasilitas",
		minLevel = 0,
		maxLevel = 3,
		tiers = {
			[0] = { name = "Berdiri Aja", cost = 0, seats = 0, seatedDrainMult = 1.0 },
			[1] = { name = "Kursi Plastik (4)", cost = 55000, seats = 4, seatedDrainMult = 0.75, asset = "seating_1" },
			[2] = { name = "Bangku Besi (6)", cost = 180000, seats = 6, seatedDrainMult = 0.60, asset = "seating_2" },
			[3] = { name = "Sofa Tunggu (8)", cost = 420000, seats = 8, seatedDrainMult = 0.45, asset = "seating_3" },
		},
	},

	cash_drawer_cap = {
		displayName = "Laci Kas Kembalian",
		category = "alat",
		minLevel = 1,
		maxLevel = 4,
		tiers = {
			[1] = { name = "Kotak Kaleng Biasa", cost = 0, capMult = 1.0, autoSuggest = false },
			[2] = { name = "Laci Sekat Besi", cost = 80000, capMult = 1.5, autoSuggest = true },
			[3] = { name = "Laci Kas Besar", cost = 210000, capMult = 2.2, autoSuggest = true },
			[4] = { name = "Brankas Kasir", cost = 500000, capMult = 3.0, autoSuggest = true },
		},
	},

	wifi_router = {
		displayName = "Jaringan Wi-Fi",
		category = "alat",
		minLevel = 1,
		maxLevel = 3,
		tiers = {
			[1] = { name = "Modem Hotspot", cost = 0, timeoutChance = 0.08 },
			[2] = { name = "Router Antena Ganda", cost = 90000, timeoutChance = 0.04 },
			[3] = { name = "Fiber Optik Loket", cost = 260000, timeoutChance = 0.01 },
		},
	},

	qris_unlock = {
		displayName = "Pembayaran QRIS",
		category = "alat",
		minLevel = 0,
		maxLevel = 1,
		tiers = {
			[0] = { name = "Belum Aktif (Tunai Saja)", cost = 0, qrisChance = 0.0 },
			[1] = { name = "Standee QRIS Aktif", cost = 140000, qrisChance = 0.45, asset = "qris_standee" },
		},
	},

	plot_expand = {
		displayName = "Perluasan Bangunan",
		category = "fasilitas",
		minLevel = 0,
		maxLevel = 2,
		tiers = {
			[0] = { name = "Teras Kampung", cost = 0, commissionMult = 1.0, maxCounters = 1, asset = "plot_expand_0" },
			[1] = { name = "Etalase Kaca", cost = 220000, commissionMult = 1.2, maxCounters = 2, asset = "plot_expand_1" },
			[2] = { name = "Ruko Modern (Cabang Pasar)", cost = 650000, commissionMult = 1.45, maxCounters = 3, asset = "plot_expand_2" },
		},
	},

	counter_unlock = {
		displayName = "Loket Tambahan",
		category = "fasilitas",
		minLevel = 1,
		maxLevel = 3,
		tiers = {
			[1] = { name = "1 Loket", cost = 0, counters = 1 },
			[2] = { name = "2 Loket", cost = 300000, counters = 2, requires = { plot_expand = 1 } },
			[3] = { name = "3 Loket", cost = 750000, counters = 3, requires = { plot_expand = 2 } },
		},
	},

	employee_count = {
		displayName = "Karyawan NPC Otomatis",
		category = "karyawan",
		minLevel = 0,
		maxLevel = 3,
		tiers = {
			[0] = { name = "Belum Ada Karyawan", cost = 0, count = 0 },
			[1] = { name = "1 Karyawan", cost = 380000, count = 1 },
			[2] = { name = "2 Karyawan", cost = 680000, count = 2, requires = { counter_unlock = 2 } },
			[3] = { name = "3 Karyawan", cost = 1150000, count = 3, requires = { counter_unlock = 3 } },
		},
	},

	employee_speed = {
		displayName = "Pelatihan Karyawan",
		category = "karyawan",
		minLevel = 1,
		maxLevel = 4,
		tiers = {
			[1] = { name = "Magang Baru", cost = 0, cycleSec = 13.0 },
			[2] = { name = "Kasir Terampil", cost = 160000, cycleSec = 9.5 },
			[3] = { name = "Kasir Senior", cost = 360000, cycleSec = 7.0 },
			[4] = { name = "Super Kasir", cost = 720000, cycleSec = 5.0 },
		},
	},
}

return UpgradesConfig
