--!strict
-- Types.luau
-- Kontrak tipe terpusat untuk Tycoon Loket PPOB (Shared).

export type ServiceId =
	"pulsa"
	| "token_listrik"
	| "tagihan_pln"
	| "pdam"
	| "bpjs"
	| "transfer_bank"
	| "topup_ewallet"

export type PaymentMethod = "cash" | "qris"

export type DenomValue = number -- nilai valid: 1000 | 2000 | 5000 | 10000 | 20000 | 50000 | 100000

export type DrawerStock = {
	[string]: number, -- key = tostring(denomValue), contoh "5000" = 8
}

export type CustomerState =
	"SPAWNING"
	| "QUEUING_STANDING"
	| "QUEUING_SEATED"
	| "APPROACHING_COUNTER"
	| "WAITING_INPUT"
	| "PROCESSING_PC"
	| "PC_STALLED"
	| "AWAITING_PAYMENT"
	| "CASH_HANDLING"
	| "QRIS_CONFIRM"
	| "READY_TO_PRINT"
	| "PRINTING_RECEIPT"
	| "PRINTER_JAMMED"
	| "READY_HANDOVER"
	| "COMPLETED"
	| "LEAVING_HAPPY"
	| "LEAVING_ANGRY"

export type TransactionOrder = {
	serviceId: ServiceId,
	idpel: string,
	billCount: number,
	unitAmount: number,
	totalBill: number,
	baseCommission: number,
	paymentMethod: PaymentMethod,
	paidAmount: number,
	expectedChange: number,
	isVIP: boolean,
}

export type CustomerRecord = {
	id: string,
	archetypeId: string,
	displayName: string,
	greeting: string,
	state: CustomerState,
	nodeType: "queue" | "seat" | "counter" | "none",
	nodeIndex: number,
	counterIndex: number?,
	patience: number,
	patienceMax: number,
	drainRatePerSec: number,
	order: TransactionOrder,
	idpelVerified: boolean,
	billCountMatched: boolean,
	timingBonusApplied: boolean,
	createdAt: number,
}

export type UpgradeLevels = {
	pc_level: number,
	printer_level: number,
	seating_level: number,
	ac_level: number,
	sign_level: number,
	qris_unlock: number,
	plot_expand: number,
	counter_unlock: number,
	employee_count: number,
	employee_speed: number,
	cash_drawer_cap: number,
	wifi_router: number,
}

export type QuestState = {
	questId: string,
	progress: number,
	target: number,
	rewardCash: number,
	claimed: boolean,
}

export type PlayerSettings = {
	musicMuted: boolean,
	sfxMuted: boolean,
	lowGraphics: boolean,
}

export type PlayerData = {
	schemaVersion: number,
	loketName: string,
	cash: number,
	lifetimeCommission: number,
	reputation: number,
	rebirthCount: number,
	tutorialsCompleted: number,
	drawerStock: DrawerStock,
	upgrades: UpgradeLevels,
	pendingTrayCash: { [string]: number }, -- key = tostring(counterIndex)
	boostExpiresAt: number,
	dailyStreak: number,
	lastDailyClaimAt: number,
	questDayKey: string,
	dailyQuests: { QuestState },
	redeemedCodes: { [string]: boolean },
	processedReceiptIds: { string },
	lastLogoutAt: number,
	settings: PlayerSettings,
}

return nil
