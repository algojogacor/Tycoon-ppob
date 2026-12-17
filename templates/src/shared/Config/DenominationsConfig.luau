--!strict
-- DenominationsConfig.luau
-- Daftar pecahan Rupiah, modal awal baki kembalian, dan titik tukar uang sekitar.
-- Gunakan nama generik (tanpa merek minimarket/SPBU asli).

local DenominationsConfig = {
	-- Urut kecil ke besar
	Values = { 1000, 2000, 5000, 10000, 20000, 50000, 100000 },

	-- Label singkat di UI baki kasir
	Labels = {
		["1000"] = "1k",
		["2000"] = "2k",
		["5000"] = "5k",
		["10000"] = "10k",
		["20000"] = "20k",
		["50000"] = "50k",
		["100000"] = "100k",
	},

	-- Modal kembalian awal (total nilai Rp160.000)
	StarterFloat = {
		["1000"] = 10,
		["2000"] = 10,
		["5000"] = 8,
		["10000"] = 5,
		["20000"] = 2,
		["50000"] = 0,
		["100000"] = 0,
	},

	-- Kapasitas dasar jumlah lembar per pecahan sebelum upgrade cash_drawer_cap
	BaseMaxPerDenom = {
		["1000"] = 25,
		["2000"] = 25,
		["5000"] = 20,
		["10000"] = 15,
		["20000"] = 10,
		["50000"] = 10,
		["100000"] = 10,
	},

	-- Titik tukar uang di Workspace.Map.ExchangePoints.<id>
	ExchangePoints = {
		tukang_parkir = {
			id = "tukang_parkir",
			displayName = "Tukang Parkir",
			description = "Dekat loket! Khusus uang receh & pecahan kecil.",
			allowedReceive = { 1000, 2000, 5000 },
			maxValuePerVisit = 50000,
			fee = 0,
			cooldownSec = 15,
			minPlotExpand = 0,
		},
		minimarket_lokal = {
			id = "minimarket_lokal",
			displayName = "Minimarket Warga",
			description = "Seberang jalan. Cocok buat pecah Rp50k / Rp100k.",
			allowedReceive = { 5000, 10000, 20000 },
			maxValuePerVisit = 200000,
			fee = 0,
			cooldownSec = 10,
			minPlotExpand = 0,
		},
		spbu_umum = {
			id = "spbu_umum",
			displayName = "SPBU Umum",
			description = "Stok lumayan banyak untuk loket ramai.",
			allowedReceive = { 5000, 10000, 20000, 50000 },
			maxValuePerVisit = 500000,
			fee = 0,
			cooldownSec = 5,
			minPlotExpand = 0,
		},
		pos_bank_lokal = {
			id = "pos_bank_lokal",
			displayName = "Pos Penukaran",
			description = "Kapasitas besar untuk cabang ruko sibuk.",
			allowedReceive = { 1000, 2000, 5000, 10000, 20000, 50000 },
			maxValuePerVisit = 1500000,
			fee = 0,
			cooldownSec = 3,
			minPlotExpand = 1,
		},
	},
}

return DenominationsConfig
