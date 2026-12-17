--!strict
-- DenominationsConfig.luau
-- Daftar pecahan Rupiah, modal awal baki kembalian, aturan Permen Darurat,
-- dan 4 titik tukar uang kampung (Workspace.Map.ExchangePoints.<id>) bebas merek asli.

export type ExchangePointConfig = {
	id: string,
	displayName: string,
	attendantName: string,
	description: string,
	position: Vector3,
	radius: number,
	maxDistanceStuds: number,
	adminFee: number,
	fee: number,
	targetDenominations: { number },
	allowedReceive: { number },
	batchNotes: { [string]: number },
	defaultBatchValue: number,
	stockBatchesPerVisit: number,
	maxBatches: number,
	maxValuePerVisit: number,
	cooldownSec: number,
	minPlotExpand: number,
}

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

	-- Parameter Permen Darurat (saat sisa kembalian <= Rp2.000 & pecahan kecil di laci kurang)
	PermenFallback = {
		MaxShortfallRupiah = 2000,
		RupiahCoveredPerCandy = 500, -- Rp1.000 = 2 permen, Rp2.000 = 4 permen
		CostPerCandyRupiah = 250, -- biaya modal Rp250/butir dipotong dari komisi kasir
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

	-- Kapasitas dasar jumlah lembar per pecahan sebelum upgrade drawer_level
	BaseMaxPerDenom = {
		["1000"] = 40,
		["2000"] = 40,
		["5000"] = 32,
		["10000"] = 24,
		["20000"] = 18,
		["50000"] = 16,
		["100000"] = 16,
	},

	-- Radius interaksi & validasi server maksimum terhadap Workspace.Map.ExchangePoints[pointId]
	ValidationRadiusStuds = 22,

	ExchangePointOrder = {
		"tukang_parkir",
		"minimarket_lokal",
		"spbu_umum",
		"pos_bank_lokal",
	},

	-- 4 Titik Tukar Uang Kampung sesuai koordinat Stage 0 (02_exchange_and_quest_npcs.luau)
	ExchangePoints = {
		tukang_parkir = {
			id = "tukang_parkir",
			displayName = "Tukang Parkir Alun-Alun",
			attendantName = "Bang Joni",
			description = "Dekat bundaran & halte! Bebas biaya admin, khusus receh 1k–5k.",
			position = Vector3.new(42.7, 3.28, 32.6),
			radius = 22,
			maxDistanceStuds = 22,
			adminFee = 0,
			fee = 0,
			targetDenominations = { 1000, 2000, 5000 },
			allowedReceive = { 1000, 2000, 5000 },
			batchNotes = {
				["1000"] = 10, -- Rp10.000 / batch
				["2000"] = 5, -- Rp10.000 / batch
				["5000"] = 2, -- Rp10.000 / batch
			},
			defaultBatchValue = 10000,
			stockBatchesPerVisit = 5,
			maxBatches = 5,
			maxValuePerVisit = 50000,
			cooldownSec = 2.0,
			minPlotExpand = 0,
		},

		minimarket_lokal = {
			id = "minimarket_lokal",
			displayName = "Minimarket Warga",
			attendantName = "Mbak Sinta",
			description = "Deret ruko tenggara bundaran. Praktis pecah Rp50k/Rp100k ke 5k–20k.",
			position = Vector3.new(57.6, 3.32, -13.2),
			radius = 22,
			maxDistanceStuds = 22,
			adminFee = 500,
			fee = 500,
			targetDenominations = { 5000, 10000, 20000 },
			allowedReceive = { 5000, 10000, 20000 },
			batchNotes = {
				["5000"] = 4, -- Rp20.000 / batch
				["10000"] = 2, -- Rp20.000 / batch
				["20000"] = 1, -- Rp20.000 / batch
			},
			defaultBatchValue = 20000,
			stockBatchesPerVisit = 8,
			maxBatches = 8,
			maxValuePerVisit = 200000,
			cooldownSec = 1.5,
			minPlotExpand = 0,
		},

		spbu_umum = {
			id = "spbu_umum",
			displayName = "Pos BBM Umum",
			attendantName = "Mas Hendra",
			description = "Jalan raya utara. Stok uang pecahan menengah-besar selalu melimpah.",
			position = Vector3.new(31.4, 3.84, -116.0),
			radius = 22,
			maxDistanceStuds = 22,
			adminFee = 1000,
			fee = 1000,
			targetDenominations = { 5000, 10000, 20000, 50000 },
			allowedReceive = { 5000, 10000, 20000, 50000 },
			batchNotes = {
				["5000"] = 10, -- Rp50.000 / batch
				["10000"] = 5, -- Rp50.000 / batch
				["20000"] = 2, -- Rp40.000 / batch
				["50000"] = 1, -- Rp50.000 / batch
			},
			defaultBatchValue = 50000,
			stockBatchesPerVisit = 10,
			maxBatches = 10,
			maxValuePerVisit = 500000,
			cooldownSec = 1.5,
			minPlotExpand = 0,
		},

		pos_bank_lokal = {
			id = "pos_bank_lokal",
			displayName = "Bank Kampung Harapan",
			attendantName = "Mas Bima",
			description = "Loket tukar resmi bank kampung! Pecahan lengkap 1k–50k tanpa biaya admin.",
			position = Vector3.new(52.0, 2.85, 76.0),
			radius = 22,
			maxDistanceStuds = 22,
			adminFee = 0,
			fee = 0,
			targetDenominations = { 1000, 2000, 5000, 10000, 20000, 50000 },
			allowedReceive = { 1000, 2000, 5000, 10000, 20000, 50000 },
			batchNotes = {
				["1000"] = 20, -- Rp20.000 / batch
				["2000"] = 10, -- Rp20.000 / batch
				["5000"] = 10, -- Rp50.000 / batch
				["10000"] = 5, -- Rp50.000 / batch
				["20000"] = 5, -- Rp100.000 / batch
				["50000"] = 2, -- Rp100.000 / batch
			},
			defaultBatchValue = 50000,
			stockBatchesPerVisit = 15,
			maxBatches = 15,
			maxValuePerVisit = 1500000,
			cooldownSec = 1.0,
			minPlotExpand = 0,
		},
	} :: { [string]: ExchangePointConfig },
}

return DenominationsConfig
