--!strict
-- TransactionsConfig.luau
-- Konfigurasi layanan PPOB generik (tanpa merek perusahaan swasta asli).
-- Update konten layanan baru cukup menambah baris di tabel Services.

export type ServiceConfig = {
	id: string,
	displayName: string,
	shortLabel: string,
	unitAmounts: { number }, -- kelipatan Rp1.000 agar kembalian ramah HP
	commissionPerUnit: number,
	minBills: number,
	maxBills: number,
	idpelLength: number,
	idpelPrefix: string,
	minReputation: number,
	minPlotExpand: number,
	enabled: boolean,
}

local TransactionsConfig: { Services: { [string]: ServiceConfig }, Order: { string } } = {
	Order = {
		"pulsa",
		"token_listrik",
		"tagihan_pln",
		"pdam",
		"bpjs",
		"transfer_bank",
		"topup_ewallet",
	},

	Services = {
		pulsa = {
			id = "pulsa",
			displayName = "Pulsa & Paket Data",
			shortLabel = "PULSA",
			unitAmounts = { 10000, 15000, 20000, 25000, 50000 },
			commissionPerUnit = 2500,
			minBills = 1,
			maxBills = 2,
			idpelLength = 12,
			idpelPrefix = "081",
			minReputation = 0,
			minPlotExpand = 0,
			enabled = true,
		},

		token_listrik = {
			id = "token_listrik",
			displayName = "Token Listrik",
			shortLabel = "TOKEN",
			unitAmounts = { 20000, 50000, 100000 },
			commissionPerUnit = 3000,
			minBills = 1,
			maxBills = 2,
			idpelLength = 11,
			idpelPrefix = "321",
			minReputation = 0,
			minPlotExpand = 0,
			enabled = true,
		},

		tagihan_pln = {
			id = "tagihan_pln",
			displayName = "Tagihan PLN",
			shortLabel = "PLN",
			unitAmounts = { 65000, 85000, 110000, 150000 },
			commissionPerUnit = 3500,
			minBills = 1,
			maxBills = 3,
			idpelLength = 12,
			idpelPrefix = "521",
			minReputation = 5,
			minPlotExpand = 0,
			enabled = true,
		},

		pdam = {
			id = "pdam",
			displayName = "Air Bersih (PDAM)",
			shortLabel = "PDAM",
			unitAmounts = { 40000, 55000, 75000, 95000 },
			commissionPerUnit = 3500,
			minBills = 1,
			maxBills = 3,
			idpelLength = 10,
			idpelPrefix = "770",
			minReputation = 10,
			minPlotExpand = 0,
			enabled = true,
		},

		bpjs = {
			id = "bpjs",
			displayName = "Jaminan Kesehatan (BPJS)",
			shortLabel = "BPJS",
			unitAmounts = { 35000, 50000, 100000 },
			commissionPerUnit = 4000,
			minBills = 1,
			maxBills = 4,
			idpelLength = 13,
			idpelPrefix = "000",
			minReputation = 20,
			minPlotExpand = 0,
			enabled = true,
		},

		transfer_bank = {
			id = "transfer_bank",
			displayName = "Transfer Antar-Bank",
			shortLabel = "TRANSFER",
			unitAmounts = { 50000, 100000, 150000, 250000 },
			commissionPerUnit = 5000,
			minBills = 1,
			maxBills = 2,
			idpelLength = 10,
			idpelPrefix = "880",
			minReputation = 0,
			minPlotExpand = 1,
			enabled = true,
		},

		topup_ewallet = {
			id = "topup_ewallet",
			displayName = "Top-Up Dompet Digital",
			shortLabel = "E-WALLET",
			unitAmounts = { 20000, 30000, 50000, 100000 },
			commissionPerUnit = 3000,
			minBills = 1,
			maxBills = 3,
			idpelLength = 12,
			idpelPrefix = "089",
			minReputation = 0,
			minPlotExpand = 1,
			enabled = true,
		},

		-- Roadmap pasca-v1 (biarkan disabled):
		-- tiket_kereta, asuransi, gadai
	},
}

return TransactionsConfig
