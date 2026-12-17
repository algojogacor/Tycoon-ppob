--!strict
-- Types.luau
-- Kontrak tipe terpusat untuk Tycoon Loket PPOB (Shared — Milestone 1 & Milestone 2).

export type ServiceId =
	"pulsa"
	| "token_listrik"
	| "tagihan_pln"
	| "pln_token"
	| "pln_postpaid"
	| "pdam"
	| "bpjs"
	| "transfer_bank"
	| "topup_ewallet"
	| "ewallet"
	| "paket_cod"

export type PaymentMethod = "cash" | "qris" | "CASH" | "QRIS"

export type DenomValue = number -- nilai valid: 1000 | 2000 | 5000 | 10000 | 20000 | 50000 | 100000

export type DrawerStock = {
	[string]: number, -- key = tostring(denomValue), contoh "5000" = 8
}

export type DisruptionKind = "PC_STALLED" | "PRINTER_JAMMED" | "ROUTER_DOWN" | "MCB_JEGLEK"

export type DisruptionState = {
	kind: DisruptionKind,
	active: boolean,
	counterIndex: number?,
	clicksRemaining: number?,
	clicksRequired: number?,
	startedAt: number?,
	mitigated: boolean?,
	hasCatCameo: boolean?,
	label: string?,
}

export type SurgeInfo = {
	dayIndex: number?,
	dayName: string?,
	serviceId: string?,
	serviceAlias: string?,
	serviceName: string?,
	title: string,
	headline: string?,
	description: string?,
	serviceIds: { string }?,
	boostedService: string?,
	spawnMult: number?,
	spawnMultiplier: number?,
	commissionMult: number?,
	commissionMultiplier: number?,
	multiplier: number?,
	serviceWeightMult: number?,
	active: boolean?,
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
	| "POSTPONED"
	| "QRIS_CONFIRM"
	| "READY_TO_PRINT"
	| "PRINTING_RECEIPT"
	| "PRINTER_JAMMED"
	| "READY_HANDOVER"
	| "COMPLETED"
	| "FRAUD_REJECTED"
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
	isFraud: boolean?,
	permenFallbackUsed: boolean?,
	permenCount: number?,
}

export type CustomerRecord = {
	id: string,
	archetypeId: string,
	displayName: string,
	greeting: string,
	state: CustomerState,
	nodeType: "queue" | "seat" | "counter" | "none",
	nodeIndex: number,
	seatNodeName: string?,
	counterIndex: number?,
	patience: number,
	patienceMax: number,
	drainRatePerSec: number,
	order: TransactionOrder,
	idpelVerified: boolean,
	billCountMatched: boolean,
	timingBonusApplied: boolean,
	isFraud: boolean?,
	fraudKind: string?,
	fraudHint: string?,
	isPostponed: boolean?,
	postponedUntil: number?,
	speedBoostUsed: boolean?,
	createdAt: number,
}

export type UpgradeId =
	"sign_level"
	| "pc_level"
	| "printer_level"
	| "ac_level"
	| "seating_level"
	| "drawer_level"
	| "counter_unlock"
	| "plot_expand"
	| "hire_kasir"
	| "qris_unlock"
	| "router_backup"
	| "stabilizer_listrik"

export type UpgradeLevels = {
	sign_level: number,
	pc_level: number,
	printer_level: number,
	ac_level: number,
	seating_level: number,
	drawer_level: number,
	counter_unlock: number,
	plot_expand: number,
	hire_kasir: number,
	qris_unlock: number,
	router_backup: number,
	stabilizer_listrik: number,
	-- Alias kompatibilitas M1 / DataTemplate
	cash_drawer_cap: number?,
	wifi_router: number?,
	employee_count: number?,
	employee_speed: number?,
}

export type QuestState = {
	questId: string,
	id: string?,
	kind: string?,
	category: string?,
	isStory: boolean?,
	title: string?,
	description: string?,
	progress: number,
	target: number,
	rewardCash: number,
	rewardRep: number?,
	claimed: boolean,
}

export type CustomerpediaEntry = {
	unlocked: boolean,
	servedCount: number,
	manualIdpelCount: number?,
	goldenUnlocked: boolean?,
	firstSeenAt: number?,
}

export type OfflineEarningsInfo = {
	amount: number,
	offlineSeconds: number,
	cappedSeconds: number,
	employeeCount: number,
	rebirthMultiplier: number,
	timestamp: number,
}

export type ActiveSeasonalEvent = {
	id: string,
	displayName: string,
	description: string,
	remainingSec: number,
	billTrafficMult: number,
	ewalletMult: number,
	disruptionRateMult: number,
	tipMult: number,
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
	storyQuestsClaimed: { [string]: boolean }?,
	redeemedCodes: { [string]: boolean },
	processedReceipts: { string },
	processedReceiptIds: { string },
	lastLogoutAt: number,
	settings: PlayerSettings,
	permenUsedCount: number?,
	restMode: boolean?,
	speedBoostCooldownUntil: number?,
	-- Milestone 3 + v1.1 Retention fields
	customerpedia: { [string]: CustomerpediaEntry }?,
	goldenReceipts: { [string]: boolean }?,
	goldenReceiptCount: number?,
	offlineEarningsLast: number?,
	totalCustomersServed: number?,
}

export type SyncedState = {
	cash: number,
	lifetimeCommission: number,
	reputation: number,
	rebirthCount: number,
	tutorialsCompleted: number,
	drawerStock: DrawerStock,
	upgrades: { [string]: number },
	settings: PlayerSettings,
	plotIndex: number?,
	loketName: string?,
	gangName: string?,
	m1EnabledUpgrades: { [string]: boolean },
	m2EnabledUpgrades: { [string]: boolean }?,
	dayTimeLabel: string,
	surgeInfo: SurgeInfo?,
	disruptions: { [string]: any },
	employeeTrayCash: number,
	pendingTrayCash: { [string]: number }?,
	restMode: boolean,
	speedBoostCooldownUntil: number,
	permenUsedCount: number,
	-- Milestone 3 + v1.1 Retention synced fields
	rebirthMultiplier: number?,
	rebirthTitle: string?,
	nextRebirthCost: number?,
	dailyStreak: number?,
	canClaimDaily: boolean?,
	dailyCooldownRemainingSec: number?,
	questDayKey: string?,
	dailyQuests: { QuestState }?,
	storyQuestsClaimed: { [string]: boolean }?,
	redeemedCodes: { [string]: boolean }?,
	customerpedia: { [string]: CustomerpediaEntry }?,
	goldenReceipts: { [string]: boolean }?,
	goldenReceiptCount: number?,
	goldenReceiptBonusMult: number?,
	offlineEarningsInfo: OfflineEarningsInfo?,
	totalCustomersServed: number?,
	boostExpiresAt: number?,
	activeBoostRemainingSec: number?,
	-- Milestone 4 Monetization & Seasonal Event synced fields
	ownedPasses: { [string]: boolean }?,
	boostRemainingSec: number?,
	activeEvent: ActiveSeasonalEvent?,
}

return nil
