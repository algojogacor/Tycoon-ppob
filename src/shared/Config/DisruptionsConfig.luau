--!strict
-- DisruptionsConfig.luau
-- Konfigurasi gangguan fisik operasional loket PPOB (Milestone 2 — Revisi v1.1):
-- PC_STALLED (klik perbaikan PC), PRINTER_JAMMED (kertas macet + cameo kucing_tidur),
-- ROUTER_DOWN (reset di RouterAnchor, dimitigasi router_backup),
-- MCB_JEGLEK (lampu loket meredup sampai naikkan saklar di MCBAnchor, dimitigasi stabilizer_listrik).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

export type DisruptionDefinition = {
	kind: "PC_STALLED" | "PRINTER_JAMMED" | "ROUTER_DOWN" | "MCB_JEGLEK",
	scope: "counter" | "plot",
	displayName: string,
	shortBanner: string,
	fixActionText: string,
	baseChance: number,
	mitigatedChanceMult: number,
	clicksRequired: number,
	mitigationUpgrade: string,
	anchorName: string,
	promptName: string?,
	sfxRole: string,
	-- Parameter efek spesifik:
	processSlowdownMult: number?,
	qrisCommissionMult: number?,
	blocksVerification: boolean?,
	blocksPrinting: boolean?,
	blocksQris: boolean?,
	blocksPCAndPrinter: boolean?,
	dimLightFactor: number?,
	patienceDrainMult: number?,
	autoRecoverSecWithBackup: number?,
	catCameoChance: number?,
	catCameoAsset: string?,
	catCameoOffset: CFrame?,
	toastTrigger: string,
	toastProgress: string,
	toastResolved: string,
}

local DEFINITIONS: { [string]: DisruptionDefinition } = {
	PC_STALLED = {
		kind = "PC_STALLED",
		scope = "counter",
		displayName = "Komputer Kasir Ngelag",
		shortBanner = "PC Kasir Ngelag! Ketuk perbaikan cepat!",
		fixActionText = "Segarkan / Gebrak Pelan PC",
		baseChance = 0.14,
		mitigatedChanceMult = 1.0, -- mengikuti lagChance pada UpgradesConfig.pc_level
		clicksRequired = 3,
		mitigationUpgrade = "pc_level",
		anchorName = "PCAnchor",
		promptName = nil,
		sfxRole = "sfx_pc_lag",
		processSlowdownMult = 2.5,
		blocksVerification = true,
		toastTrigger = "Waduh, PC kasir ngelag mendadak! Ketuk tombol perbaikan 3x biar normal lagi!",
		toastProgress = "Memulihkan PC kasir... ketuk sekali lagi!",
		toastResolved = "Sip, PC kasir sudah lancar jaya lagi!",
	},

	PRINTER_JAMMED = {
		kind = "PRINTER_JAMMED",
		scope = "counter",
		displayName = "Printer Dot Matrix Macet",
		shortBanner = "Printer Macet! Bereskan kertas / angkat kucing!",
		fixActionText = "Bereskan Kertas & Kucing",
		baseChance = 0.12,
		mitigatedChanceMult = 1.0, -- mengikuti jamChance pada UpgradesConfig.printer_level
		clicksRequired = 3,
		mitigationUpgrade = "printer_level",
		anchorName = "PrinterAnchor",
		promptName = nil,
		sfxRole = "sfx_printer_jam",
		blocksPrinting = true,
		catCameoChance = 0.70,
		catCameoAsset = "kucing_tidur",
		catCameoOffset = CFrame.new(0, 0.82, 0),
		toastTrigger = "Kertas struk macet (malah ditidurin kucing kampung karena hangat)! Bereskan printer dulu!",
		toastProgress = "Merapikan jalur kertas kontinyu... sedikit lagi!",
		toastResolved = "Jalur kertas rapi & si kucing udah minggir santai. Siap cetak struk!",
	},

	ROUTER_DOWN = {
		kind = "ROUTER_DOWN",
		scope = "plot",
		displayName = "Koneksi Router Putus",
		shortBanner = "Sinyal Router Putus! Restart di dinding belakang!",
		fixActionText = "Restart Router Wi-Fi",
		baseChance = 0.08,
		mitigatedChanceMult = 0.35, -- saat router_backup >= 1
		clicksRequired = 1,
		mitigationUpgrade = "router_backup",
		anchorName = "RouterAnchor",
		promptName = "RouterPrompt",
		sfxRole = "sfx_pc_lag",
		processSlowdownMult = 2.2,
		qrisCommissionMult = 0.80,
		blocksQris = true,
		autoRecoverSecWithBackup = 6.0,
		toastTrigger = "Sinyal internet loket putus! QRIS tertahan & PC melambat — restart Router di dinding belakang!",
		toastProgress = "Merestart modem loket...",
		toastResolved = "Lampu router hijau lagi! Sinyal QRIS & koneksi PPOB kembali ngebut!",
	},

	MCB_JEGLEK = {
		kind = "MCB_JEGLEK",
		scope = "plot",
		displayName = "Listrik MCB Jeglek",
		shortBanner = "MCB Listrik Jeglek! Naikkan saklar di dinding!",
		fixActionText = "Naikkan Saklar MCB",
		baseChance = 0.06,
		mitigatedChanceMult = 0.30, -- saat stabilizer_listrik >= 1
		clicksRequired = 1,
		mitigationUpgrade = "stabilizer_listrik",
		anchorName = "MCBAnchor",
		promptName = "MCBPrompt",
		sfxRole = "sfx_customer_angry",
		dimLightFactor = 0.22,
		patienceDrainMult = 1.20,
		blocksPCAndPrinter = true,
		toastTrigger = "Ctak! Saklar MCB loket jeglek, lampu ruangan meredup! Naikkan saklar MCB di dinding belakang!",
		toastProgress = "Menaikkan tuas saklar MCB...",
		toastResolved = "Listrik loket nyala terang kembali! Komputer & printer siap dipakai!",
	},
}

local DisruptionsConfig = {
	-- Perlindungan onboarding: minimal 3 transaksi selesai sebelum gangguan acak boleh muncul
	GraceTransactions = 3,
	OnboardingSafeTransactions = 3,
	MinCompletedTx = 3,

	-- Pacing adil anti-spam (Director Pacing v1.1)
	GlobalCooldownSec = 26.0,
	CooldownSec = 26.0,
	RandomTickIntervalSec = 10.0,
	CheckIntervalSec = 10.0,
	MaxConcurrentPerPlot = 1,
	MaxFixDistanceStuds = 16.0,

	Order = {
		"PC_STALLED",
		"PRINTER_JAMMED",
		"ROUTER_DOWN",
		"MCB_JEGLEK",
	},

	Definitions = DEFINITIONS,
	Disruptions = DEFINITIONS,

	PC_STALLED = DEFINITIONS.PC_STALLED,
	PRINTER_JAMMED = DEFINITIONS.PRINTER_JAMMED,
	ROUTER_DOWN = DEFINITIONS.ROUTER_DOWN,
	MCB_JEGLEK = DEFINITIONS.MCB_JEGLEK,
}

function DisruptionsConfig.getDefinition(kind: string): DisruptionDefinition?
	if typeof(kind) ~= "string" then
		return nil
	end
	return DEFINITIONS[kind]
end

-- Menghitung peluang efektif gangguan berdasarkan level upgrade mitigasi pemain saat ini.
function DisruptionsConfig.getEffectiveChance(kind: string, upgrades: { [string]: number }?): number
	local def = DEFINITIONS[kind]
	if not def then
		return 0
	end
	local upg = upgrades or {}

	if kind == "PC_STALLED" then
		local pcLv = upg.pc_level or 1
		local tier = UpgradesConfig.pc_level.tiers[pcLv] or UpgradesConfig.pc_level.tiers[1]
		return tier.lagChance or def.baseChance
	elseif kind == "PRINTER_JAMMED" then
		local prLv = upg.printer_level or 1
		local tier = UpgradesConfig.printer_level.tiers[prLv] or UpgradesConfig.printer_level.tiers[1]
		return tier.jamChance or def.baseChance
	elseif kind == "ROUTER_DOWN" then
		local hasBackup = (upg.router_backup or 0) >= 1
		local tier = UpgradesConfig.router_backup.tiers[if hasBackup then 1 else 0]
		local mult = if tier and tier.routerDownMult then tier.routerDownMult else 1.0
		return def.baseChance * mult
	elseif kind == "MCB_JEGLEK" then
		local hasStab = (upg.stabilizer_listrik or 0) >= 1
		local tier = UpgradesConfig.stabilizer_listrik.tiers[if hasStab then 1 else 0]
		local mult = if tier and tier.mcbTripMult then tier.mcbTripMult else 1.0
		-- Beban ekstra kecil bila AC besar & beberapa loket aktif tanpa stabilizer
		local loadBonus = 0
		if not hasStab then
			if (upg.ac_level or 0) >= 2 then
				loadBonus += 0.015
			end
			if (upg.counter_unlock or 1) >= 2 then
				loadBonus += 0.015
			end
		end
		return (def.baseChance + loadBonus) * mult
	end

	return def.baseChance
end

return DisruptionsConfig
