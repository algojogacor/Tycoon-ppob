--!strict
-- ClientState.luau
-- Cache read-only sisi client yang disinkronkan dari Server via StateSync & event pelanggan (M1 + M2 + M3).
-- Menyediakan normalisasi state M2/M3 defensif, getter Retention/Rebirth, + helper remote client-to-server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventsConfig = require(ReplicatedStorage.Shared.Config.EventsConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local ClientState = {}

export type SurgeInfo = {
	serviceId: string?,
	serviceName: string?,
	dayName: string?,
	title: string?,
	headline: string?,
	label: string?,
	description: string?,
	multiplier: number?,
	commissionMult: number?,
	commissionMultiplier: number?,
	spawnMult: number?,
}

export type ActiveDisruption = {
	kind: string,
	counterIndex: number,
	label: string,
	actionHint: string?,
	tapsDone: number?,
	tapsRequired: number?,
	remainingSec: number?,
	raw: any,
}

export type QuestEntry = {
	questId: string,
	title: string,
	description: string,
	kind: string, -- "daily" | "story"
	progress: number,
	target: number,
	rewardCash: number,
	rewardRep: number,
	claimed: boolean,
}

export type CustomerpediaEntry = {
	servedCount: number,
	unlocked: boolean,
	goldenUnlocked: boolean,
}

export type OfflineEarningsInfo = {
	amount: number,
	offlineSeconds: number,
	employeeCount: number,
}

export type ActiveEventInfo = {
	id: string,
	displayName: string,
	description: string,
	remainingSec: number,
	billTrafficMult: number,
	ewalletMult: number,
	disruptionRateMult: number,
	tipMult: number,
}

export type SyncedState = {
	cash: number,
	lifetimeCommission: number,
	reputation: number,
	rebirthCount: number,
	tutorialsCompleted: number,
	drawerStock: { [string]: number },
	upgrades: { [string]: number },
	settings: {
		musicMuted: boolean,
		sfxMuted: boolean,
		lowGraphics: boolean,
	},
	plotIndex: number?,
	loketName: string?,
	gangName: string?,
	m1EnabledUpgrades: { [string]: boolean }?,
	m2EnabledUpgrades: { [string]: boolean }?,
	-- Milestone 2 dynamic operational fields
	dayTimeLabel: string?,
	surgeInfo: SurgeInfo | string | nil,
	disruptions: { [any]: any }?,
	employeeTrayCash: number?,
	pendingTrayCash: { [string]: number }?,
	restMode: boolean?,
	speedBoostCooldownUntil: number?,
	permenUsedCount: number?,
	-- Milestone 3 + v1.1 Retention fields
	rebirthMultiplier: number,
	rebirthTitle: string,
	nextRebirthCost: number,
	dailyStreak: number,
	canClaimDaily: boolean,
	dailyCooldownRemainingSec: number,
	questDayKey: string?,
	dailyQuests: { QuestEntry },
	storyQuests: { QuestEntry }?,
	storyQuestsClaimed: { [string]: boolean },
	redeemedCodes: { [string]: boolean },
	customerpedia: { [string]: CustomerpediaEntry },
	goldenReceipts: { [string]: boolean },
	goldenReceiptCount: number,
	goldenReceiptBonusMult: number,
	offlineEarningsInfo: OfflineEarningsInfo?,
	totalCustomersServed: number,
	-- Milestone 4: Seasonal Event, Boost Countdown & Monetization fields
	activeEvent: ActiveEventInfo?,
	boostRemainingSec: number,
	ownedPasses: { [string]: boolean },
	coffeeBuffExpiresAt: number?,
	coffeeBuffRemainingSec: number?,
	bankSkipCoupons: number?,
	kopiInventory: number?,
	vipInviteTokens: number?,
	totalDonatedRobux: number?,
	donorTitle: string?,
}

export type ClientCustomer = {
	plotIndex: number,
	id: string,
	archetypeId: string,
	displayName: string,
	greeting: string,
	state: string,
	nodeType: string,
	nodeIndex: number,
	seatNodeName: string?,
	counterIndex: number?,
	patience: number,
	patienceMax: number,
	drainRatePerSec: number,
	order: {
		serviceId: string,
		idpel: string,
		billCount: number,
		unitAmount: number,
		totalBill: number,
		baseCommission: number,
		paymentMethod: string,
		paidAmount: number,
		expectedChange: number,
		isVIP: boolean,
		tenderedNotes: { [string]: number }?,
		preferredMethod: string?,
	},
	idpelVerified: boolean,
	billCountMatched: boolean,
	timingBonusApplied: boolean?,
	speedBoostUsed: boolean?,
	isFraud: boolean?,
	fraudSuspected: boolean?,
	fraudHint: string?,
	isPostponed: boolean?,
	postponed: boolean?,
	postponedUntil: number?,
	postponedOnce: boolean?,
	askedExactCash: boolean?,
	supportsQris: boolean?,
	prefersQris: boolean?,
	createdAt: number,
	spawnedAt: number?,
	invitedFrom: string?,
	serverTime: number,
	receivedAt: number,
}

local UPGRADE_ALIASES: { [string]: string } = {
	drawer_level = "cash_drawer_cap",
	cash_drawer_cap = "drawer_level",
	hire_kasir = "employee_count",
	employee_count = "hire_kasir",
}

local DISRUPTION_LABELS: { [string]: string } = {
	PC_STALLED = "PC Loket Lemot / Macet",
	PRINTER_JAMMED = "Printer Dot Matrix Macet",
	ROUTER_DOWN = "Router Wi-Fi Putus",
	MCB_JEGLEK = "Listrik MCB Jeglek",
}

local DISRUPTION_PRIORITY: { [string]: number } = {
	MCB_JEGLEK = 1,
	ROUTER_DOWN = 2,
	PRINTER_JAMMED = 3,
	PC_STALLED = 4,
}

local EVENT_DISPLAY_FALLBACKS: { [string]: { displayName: string, description: string } } = {
	awal_bulan = {
		displayName = "Awal Bulan",
		description = "Gajian baru cair! Antrean tagihan bulanan & PLN melonjak ramai.",
	},
	tanggal_tua = {
		displayName = "Tanggal Tua",
		description = "Warga pilih transaksi eceran & top-up e-wallet hemat.",
	},
	mati_lampu_massal = {
		displayName = "Mati Lampu Massal",
		description = "Gangguan listrik meningkat — token listrik ramai dicari warga!",
	},
	jumat_berkah = {
		displayName = "Jumat Berkah",
		description = "Suasana kampung ramah — warga lebih royal memberi tip komisi!",
	},
}

local DEFAULT_UPGRADES: { [string]: number } = {
	pc_level = 1,
	printer_level = 1,
	seating_level = 0,
	ac_level = 0,
	sign_level = 0,
	qris_unlock = 0,
	plot_expand = 0,
	counter_unlock = 1,
	employee_count = 0,
	hire_kasir = 0,
	employee_speed = 1,
	cash_drawer_cap = 1,
	drawer_level = 1,
	wifi_router = 1,
	router_backup = 0,
	stabilizer_listrik = 0,
}

local function computeRebirthMultiplier(rebirthCount: number): number
	local lvl = math.max(0, math.floor(rebirthCount))
	return 1 + (lvl * 0.75) + (math.floor(lvl / 5) * 0.5)
end

local function computeNextRebirthCost(rebirthCount: number): number
	local lvl = math.max(0, math.floor(rebirthCount))
	return math.floor(1_000_000 * (2.25 ^ lvl))
end

local function computeRebirthTitle(rebirthCount: number): string
	local lvl = math.max(0, math.floor(rebirthCount))
	if lvl >= 10 then
		return "Juragan Nasional"
	elseif lvl >= 5 then
		return "Juragan Provinsi"
	elseif lvl >= 3 then
		return "Juragan Kota"
	elseif lvl == 2 then
		return "Juragan Kecamatan"
	elseif lvl == 1 then
		return "Juragan Kampung"
	end
	return "Juragan Pemula"
end

local function normalizeQuestList(rawList: any, defaultKind: string): { QuestEntry }
	local out: { QuestEntry } = {}
	if typeof(rawList) ~= "table" then
		return out
	end
	for idx, item in ipairs(rawList) do
		if typeof(item) == "table" then
			local qId = if typeof(item.questId) == "string" and item.questId ~= ""
				then item.questId
				elseif typeof(item.id) == "string" and item.id ~= "" then item.id
				else ("quest_" .. tostring(idx))
			local isStoryFlag = item.isStory == true
				or string.lower(tostring(item.kind or item.category or "")) == "story"
				or string.sub(qId, 1, 6) == "story_"
			local kindStr = if isStoryFlag then "story" else defaultKind
			local titleStr = if typeof(item.title) == "string" and item.title ~= ""
				then item.title
				elseif typeof(item.label) == "string" and item.label ~= "" then item.label
				elseif typeof(item.displayName) == "string" and item.displayName ~= "" then item.displayName
				else qId
			local descStr = if typeof(item.description) == "string" and item.description ~= ""
				then item.description
				elseif typeof(item.desc) == "string" and item.desc ~= "" then item.desc
				else ""
			local prog = math.max(0, math.floor(tonumber(item.progress) or 0))
			local tgt = math.max(1, math.floor(tonumber(item.target) or 1))
			local rewCash = math.max(0, math.floor(tonumber(item.rewardCash) or 0))
			local rewRep = math.max(0, math.floor(tonumber(item.rewardRep) or tonumber(item.rewardReputation) or 0))
			table.insert(out, {
				questId = qId,
				title = titleStr,
				description = descStr,
				kind = kindStr,
				progress = prog,
				target = tgt,
				rewardCash = rewCash,
				rewardRep = rewRep,
				claimed = item.claimed == true,
			})
		end
	end
	return out
end

local function normalizeBoolMap(raw: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if typeof(raw) ~= "table" then
		return out
	end
	for k, v in pairs(raw) do
		if typeof(k) == "string" and k ~= "" and v == true then
			out[k] = true
		elseif typeof(k) == "number" and typeof(v) == "string" and v ~= "" then
			out[v] = true
		end
	end
	return out
end

local function normalizeCustomerpedia(rawPed: any, goldenMap: { [string]: boolean }): { [string]: CustomerpediaEntry }
	local out: { [string]: CustomerpediaEntry } = {}
	if typeof(rawPed) == "table" then
		for archId, val in pairs(rawPed) do
			if typeof(archId) == "string" and archId ~= "" then
				if typeof(val) == "number" then
					local cnt = math.max(0, math.floor(val))
					out[archId] = {
						servedCount = cnt,
						unlocked = cnt > 0 or goldenMap[archId] == true,
						goldenUnlocked = goldenMap[archId] == true,
					}
				elseif typeof(val) == "table" then
					local cnt = math.max(0, math.floor(tonumber(val.servedCount) or tonumber(val.served) or tonumber(val.count) or 0))
					local isGold = goldenMap[archId] == true or val.goldenUnlocked == true or val.goldenReceipt == true
					if isGold then
						goldenMap[archId] = true
					end
					out[archId] = {
						servedCount = cnt,
						unlocked = val.unlocked == true or cnt > 0 or isGold,
						goldenUnlocked = isGold,
					}
				elseif val == true then
					out[archId] = {
						servedCount = 1,
						unlocked = true,
						goldenUnlocked = goldenMap[archId] == true,
					}
				end
			end
		end
	end
	for archId, isGold in pairs(goldenMap) do
		if isGold and not out[archId] then
			out[archId] = {
				servedCount = 1,
				unlocked = true,
				goldenUnlocked = true,
			}
		end
	end
	return out
end

local function normalizeOfflineEarnings(raw: any): OfflineEarningsInfo?
	if typeof(raw) ~= "table" then
		return nil
	end
	local amt = math.floor(tonumber(raw.amount) or tonumber(raw.cash) or tonumber(raw.earned) or 0)
	if amt <= 0 then
		return nil
	end
	local sec = math.max(0, math.floor(tonumber(raw.offlineSeconds) or tonumber(raw.elapsedSec) or tonumber(raw.seconds) or 0))
	local emp = math.max(0, math.floor(tonumber(raw.employeeCount) or tonumber(raw.employees) or 0))
	return {
		amount = amt,
		offlineSeconds = sec,
		employeeCount = emp,
	}
end

local function normalizeActiveEvent(raw: any): ActiveEventInfo?
	if raw == nil or raw == false then
		return nil
	end
	local eventId = ""
	if typeof(raw) == "string" then
		eventId = string.match(raw, "^%s*(.-)%s*$") or ""
		if eventId == "" then
			return nil
		end
	elseif typeof(raw) == "table" then
		if raw.active == false then
			return nil
		end
		local rawId = raw.id or raw.eventId or raw.key
		if typeof(rawId) == "string" then
			eventId = string.match(rawId, "^%s*(.-)%s*$") or ""
		end
		if eventId == "" then
			if typeof(raw.displayName) == "string" and raw.displayName ~= "" then
				eventId = string.lower(string.gsub(raw.displayName, "%s+", "_"))
			else
				return nil
			end
		end
	else
		return nil
	end

	local cfgEvents = (EventsConfig :: any).Events
	local cfgEntry = if typeof(cfgEvents) == "table" then cfgEvents[eventId] else nil
	local fb = EVENT_DISPLAY_FALLBACKS[eventId]

	local displayName = ""
	if typeof(raw) == "table" and typeof(raw.displayName) == "string" and raw.displayName ~= "" then
		displayName = raw.displayName
	elseif typeof(raw) == "table" and typeof(raw.title) == "string" and raw.title ~= "" then
		displayName = raw.title
	elseif typeof(cfgEntry) == "table" and typeof(cfgEntry.displayName) == "string" and cfgEntry.displayName ~= "" then
		displayName = cfgEntry.displayName
	elseif fb then
		displayName = fb.displayName
	else
		displayName = eventId
	end

	local description = ""
	if typeof(raw) == "table" and typeof(raw.description) == "string" and raw.description ~= "" then
		description = raw.description
	elseif typeof(cfgEntry) == "table" and typeof(cfgEntry.description) == "string" and cfgEntry.description ~= "" then
		description = cfgEntry.description
	elseif typeof(cfgEntry) == "table" and typeof(cfgEntry.greetingNote) == "string" and cfgEntry.greetingNote ~= "" then
		description = cfgEntry.greetingNote
	elseif fb then
		description = fb.description
	end

	local remSec = 0
	local billMult = 1.0
	local ewalletMult = 1.0
	local disruptMult = 1.0
	local tipMult = 1.0

	if typeof(raw) == "table" then
		remSec = math.max(0, math.floor(tonumber(raw.remainingSec) or tonumber(raw.remainingSeconds) or tonumber(raw.durationRemainingSec) or 0))
		billMult = tonumber(raw.billTrafficMult) or tonumber(raw.spawnMult) or 1.0
		ewalletMult = tonumber(raw.ewalletMult) or 1.0
		disruptMult = tonumber(raw.disruptionRateMult) or 1.0
		tipMult = tonumber(raw.tipMult) or 1.0
	elseif typeof(cfgEntry) == "table" then
		billMult = tonumber(cfgEntry.billTrafficMult) or tonumber(cfgEntry.spawnMult) or 1.0
		ewalletMult = tonumber(cfgEntry.ewalletMult) or 1.0
		disruptMult = tonumber(cfgEntry.disruptionRateMult) or 1.0
		tipMult = tonumber(cfgEntry.tipMult) or 1.0
	end

	return {
		id = eventId,
		displayName = displayName,
		description = description,
		remainingSec = remSec,
		billTrafficMult = billMult,
		ewalletMult = ewalletMult,
		disruptionRateMult = disruptMult,
		tipMult = tipMult,
	}
end

local function resolveBoostRemainingSec(payload: any): number
	local direct = tonumber(payload.boostRemainingSec)
	if direct ~= nil then
		return math.max(0, math.floor(direct))
	end
	local alt = tonumber(payload.activeBoostRemainingSec)
	if alt ~= nil then
		return math.max(0, math.floor(alt))
	end
	local expAt = tonumber(payload.boostExpiresAt)
	if expAt ~= nil and expAt > 1_600_000_000 then
		return math.max(0, math.floor(expAt - os.time()))
	end
	return 0
end

local currentState: SyncedState = {
	cash = 0,
	lifetimeCommission = 0,
	reputation = 0,
	rebirthCount = 0,
	tutorialsCompleted = 0,
	drawerStock = {},
	upgrades = table.clone(DEFAULT_UPGRADES),
	settings = {
		musicMuted = false,
		sfxMuted = false,
		lowGraphics = false,
	},
	plotIndex = nil,
	loketName = "",
	gangName = nil,
	m1EnabledUpgrades = {
		sign_level = true,
		pc_level = true,
		plot_expand = true,
	},
	m2EnabledUpgrades = nil,
	dayTimeLabel = "08:00 • Pagi Cerah",
	surgeInfo = nil,
	disruptions = {},
	employeeTrayCash = 0,
	pendingTrayCash = nil,
	restMode = false,
	speedBoostCooldownUntil = 0,
	permenUsedCount = 0,
	-- M3 defaults
	rebirthMultiplier = computeRebirthMultiplier(0),
	rebirthTitle = computeRebirthTitle(0),
	nextRebirthCost = computeNextRebirthCost(0),
	dailyStreak = 0,
	canClaimDaily = false,
	dailyCooldownRemainingSec = 0,
	questDayKey = nil,
	dailyQuests = {},
	storyQuests = nil,
	storyQuestsClaimed = {},
	redeemedCodes = {},
	customerpedia = {},
	goldenReceipts = {},
	goldenReceiptCount = 0,
	goldenReceiptBonusMult = 1.0,
	offlineEarningsInfo = nil,
	totalCustomersServed = 0,
	-- M4 defaults
	activeEvent = nil,
	boostRemainingSec = 0,
	ownedPasses = {},
}

local customersById: { [string]: ClientCustomer } = {}
local remotesFolder: Folder? = nil
local serverClockOffset: number? = nil
local lastStateSyncAt: number = os.clock()

local stateListeners: { (SyncedState) -> () } = {}
local customerListeners: { (string, ClientCustomer?, { plotIndex: number, id: string }?) -> () } = {}
local fxListeners: { ({ [string]: any }) -> () } = {}
local toastListeners: { ({ level: string, text: string }) -> () } = {}
local monetizationListeners: { ({ [string]: any }) -> () } = {}

local function normalizeStatePayload(payload: any): SyncedState
	local mergedUpgrades: { [string]: number } = table.clone(DEFAULT_UPGRADES)
	if typeof(payload.upgrades) == "table" then
		for k, v in pairs(payload.upgrades) do
			if typeof(k) == "string" and typeof(v) == "number" then
				mergedUpgrades[k] = v
			end
		end
	end

	local rawSettings = if typeof(payload.settings) == "table" then payload.settings else {}
	local rebirthCountVal = if typeof(payload.rebirthCount) == "number" then math.max(0, math.floor(payload.rebirthCount)) else 0
	local rebirthMultVal = if typeof(payload.rebirthMultiplier) == "number" and payload.rebirthMultiplier >= 1
		then payload.rebirthMultiplier
		else computeRebirthMultiplier(rebirthCountVal)
	local rebirthTitleVal = if typeof(payload.rebirthTitle) == "string" and payload.rebirthTitle ~= ""
		then payload.rebirthTitle
		else computeRebirthTitle(rebirthCountVal)
	local nextRebirthCostVal = if typeof(payload.nextRebirthCost) == "number" and payload.nextRebirthCost > 0
		then math.floor(payload.nextRebirthCost)
		else computeNextRebirthCost(rebirthCountVal)

	local goldenMap = normalizeBoolMap(payload.goldenReceipts)
	local pedMap = normalizeCustomerpedia(payload.customerpedia, goldenMap)
	local countedGolden = 0
	for _, unlocked in pairs(goldenMap) do
		if unlocked then
			countedGolden += 1
		end
	end
	local goldenCountVal = if typeof(payload.goldenReceiptCount) == "number"
		then math.max(countedGolden, math.floor(payload.goldenReceiptCount))
		else countedGolden
	local goldenBonusMultVal = if typeof(payload.goldenReceiptBonusMult) == "number" and payload.goldenReceiptBonusMult >= 0
		then payload.goldenReceiptBonusMult
		else (1 + math.min(25, goldenCountVal) * 0.01)

	local dailyQuestsList = normalizeQuestList(payload.dailyQuests, "daily")
	local storyQuestsList: { QuestEntry }? = nil
	if typeof(payload.storyQuests) == "table" then
		storyQuestsList = normalizeQuestList(payload.storyQuests, "story")
	end

	local dailyCooldownSec = if typeof(payload.dailyCooldownRemainingSec) == "number"
		then math.max(0, math.floor(payload.dailyCooldownRemainingSec))
		else 0
	local canClaimDailyVal = if typeof(payload.canClaimDaily) == "boolean"
		then payload.canClaimDaily
		else false

	local totalServedVal = if typeof(payload.totalCustomersServed) == "number"
		then math.max(0, math.floor(payload.totalCustomersServed))
		else 0

	local normalized: SyncedState = {
		cash = if typeof(payload.cash) == "number" then payload.cash else 0,
		lifetimeCommission = if typeof(payload.lifetimeCommission) == "number" then payload.lifetimeCommission else 0,
		reputation = if typeof(payload.reputation) == "number" then payload.reputation else 0,
		rebirthCount = rebirthCountVal,
		tutorialsCompleted = if typeof(payload.tutorialsCompleted) == "number" then payload.tutorialsCompleted else 0,
		drawerStock = if typeof(payload.drawerStock) == "table" then payload.drawerStock else {},
		upgrades = mergedUpgrades,
		settings = {
			musicMuted = rawSettings.musicMuted == true,
			sfxMuted = rawSettings.sfxMuted == true,
			lowGraphics = rawSettings.lowGraphics == true,
		},
		plotIndex = if typeof(payload.plotIndex) == "number" then payload.plotIndex else nil,
		loketName = if typeof(payload.loketName) == "string" then payload.loketName else "",
		gangName = if typeof(payload.gangName) == "string" then payload.gangName else nil,
		m1EnabledUpgrades = if typeof(payload.m1EnabledUpgrades) == "table"
			then payload.m1EnabledUpgrades
			else currentState.m1EnabledUpgrades,
		m2EnabledUpgrades = if typeof(payload.m2EnabledUpgrades) == "table" then payload.m2EnabledUpgrades else nil,
		dayTimeLabel = if typeof(payload.dayTimeLabel) == "string" and payload.dayTimeLabel ~= ""
			then payload.dayTimeLabel
			else (currentState.dayTimeLabel or "08:00 • Pagi Cerah"),
		surgeInfo = payload.surgeInfo,
		disruptions = if typeof(payload.disruptions) == "table" then payload.disruptions else {},
		employeeTrayCash = if typeof(payload.employeeTrayCash) == "number" then payload.employeeTrayCash else 0,
		pendingTrayCash = if typeof(payload.pendingTrayCash) == "table" then payload.pendingTrayCash else nil,
		restMode = payload.restMode == true,
		speedBoostCooldownUntil = if typeof(payload.speedBoostCooldownUntil) == "number"
			then payload.speedBoostCooldownUntil
			else 0,
		permenUsedCount = if typeof(payload.permenUsedCount) == "number" then payload.permenUsedCount else 0,
		-- Milestone 3 + v1.1 Retention fields
		rebirthMultiplier = rebirthMultVal,
		rebirthTitle = rebirthTitleVal,
		nextRebirthCost = nextRebirthCostVal,
		dailyStreak = if typeof(payload.dailyStreak) == "number" then math.max(0, math.floor(payload.dailyStreak)) else 0,
		canClaimDaily = canClaimDailyVal,
		dailyCooldownRemainingSec = dailyCooldownSec,
		questDayKey = if typeof(payload.questDayKey) == "string" and payload.questDayKey ~= "" then payload.questDayKey else nil,
		dailyQuests = dailyQuestsList,
		storyQuests = storyQuestsList,
		storyQuestsClaimed = normalizeBoolMap(payload.storyQuestsClaimed),
		redeemedCodes = normalizeBoolMap(payload.redeemedCodes),
		customerpedia = pedMap,
		goldenReceipts = goldenMap,
		goldenReceiptCount = goldenCountVal,
		goldenReceiptBonusMult = goldenBonusMultVal,
		offlineEarningsInfo = normalizeOfflineEarnings(payload.offlineEarningsInfo),
		totalCustomersServed = totalServedVal,
		-- Milestone 4: Seasonal Event, Boost Countdown & Monetization fields
		activeEvent = normalizeActiveEvent(payload.activeEvent),
		boostRemainingSec = resolveBoostRemainingSec(payload),
		ownedPasses = normalizeBoolMap(payload.ownedPasses),
		coffeeBuffExpiresAt = if typeof(payload.coffeeBuffExpiresAt) == "number" then payload.coffeeBuffExpiresAt else 0,
		coffeeBuffRemainingSec = if typeof(payload.coffeeBuffRemainingSec) == "number" then payload.coffeeBuffRemainingSec else 0,
		bankSkipCoupons = if typeof(payload.bankSkipCoupons) == "number" then math.max(0, math.floor(payload.bankSkipCoupons)) else 0,
		kopiInventory = if typeof(payload.kopiInventory) == "number" then math.max(0, math.floor(payload.kopiInventory)) else 0,
		vipInviteTokens = if typeof(payload.vipInviteTokens) == "number" then math.max(0, math.floor(payload.vipInviteTokens)) else 0,
		totalDonatedRobux = if typeof(payload.totalDonatedRobux) == "number" then math.max(0, math.floor(payload.totalDonatedRobux)) else 0,
		donorTitle = if typeof(payload.donorTitle) == "string" then payload.donorTitle else "",
	}

	return normalized
end

function ClientState.getState(): SyncedState
	return currentState
end

function ClientState.getMyPlotIndex(): number?
	return currentState.plotIndex
end

function ClientState.getUpgradeLevel(upgradeId: string): number
	local upgrades = currentState.upgrades
	if not upgrades then
		return 0
	end
	if upgradeId == "router_backup" then
		local directRouter = upgrades.router_backup
		local legacyWifi = upgrades.wifi_router
		local fromLegacy = if typeof(legacyWifi) == "number" then math.max(0, legacyWifi - 1) else 0
		if typeof(directRouter) == "number" then
			return math.max(directRouter, fromLegacy)
		end
		return fromLegacy
	elseif upgradeId == "wifi_router" then
		local directWifi = upgrades.wifi_router
		local routerBackup = upgrades.router_backup
		local fromBackup = if typeof(routerBackup) == "number" then (1 + routerBackup) else 1
		if typeof(directWifi) == "number" then
			return math.max(directWifi, fromBackup)
		end
		return fromBackup
	end
	local direct = upgrades[upgradeId]
	if typeof(direct) == "number" then
		-- Jika ada alias (mis. hire_kasir <-> employee_count), pilih yang lebih tinggi bila salah satunya > 0
		local aliasKey = UPGRADE_ALIASES[upgradeId]
		if aliasKey then
			local aliasVal = upgrades[aliasKey]
			if typeof(aliasVal) == "number" and aliasVal > direct then
				return aliasVal
			end
		end
		return direct
	end
	local aliasKey = UPGRADE_ALIASES[upgradeId]
	if aliasKey and typeof(upgrades[aliasKey]) == "number" then
		return upgrades[aliasKey]
	end
	return 0
end

function ClientState.getEmployeeTrayCash(): number
	local direct = currentState.employeeTrayCash
	if typeof(direct) == "number" and direct > 0 then
		return math.floor(direct)
	end
	local pending = currentState.pendingTrayCash
	if typeof(pending) == "table" then
		local sum = 0
		for _, v in pairs(pending) do
			if typeof(v) == "number" and v > 0 then
				sum += v
			end
		end
		return math.floor(sum)
	end
	return 0
end

function ClientState.getSpeedBoostCooldownRemaining(): number
	local untilVal = currentState.speedBoostCooldownUntil or 0
	if untilVal <= 0 then
		return 0
	end
	if untilVal > 1_600_000_000 then
		return math.max(0, untilVal - os.time())
	end
	if serverClockOffset ~= nil then
		local estServerNow = os.clock() + serverClockOffset
		return math.max(0, untilVal - estServerNow)
	end
	if untilVal < 120 then
		return math.max(0, untilVal)
	end
	return math.max(0, untilVal - os.clock())
end

function ClientState.getSurgeTickerText(): string
	local info = currentState.surgeInfo
	if typeof(info) == "string" and info ~= "" then
		return info
	end
	if typeof(info) == "table" then
		local tbl = info :: SurgeInfo
		if typeof(tbl.headline) == "string" and tbl.headline ~= "" then
			return tbl.headline
		end
		if typeof(tbl.label) == "string" and tbl.label ~= "" then
			return tbl.label
		end
		if typeof(tbl.title) == "string" and tbl.title ~= "" then
			return "Info Warga: " .. tbl.title
		end
		local svcName = tbl.serviceName or tbl.serviceId
		if typeof(svcName) == "string" and svcName ~= "" then
			local mult = tbl.commissionMult or tbl.commissionMultiplier or tbl.multiplier or 1
			if mult > 1.01 then
				local pct = math.floor((mult - 1) * 100 + 0.5)
				return string.format("Info Warga: %s lagi rame (+%d%%)!", svcName, pct)
			end
			return "Info Warga: " .. svcName .. " lagi banyak dicari!"
		end
	end
	return "Info Warga: Suasana kampung ramai lancar"
end

function ClientState.getActiveDisruptions(): { ActiveDisruption }
	local out: { ActiveDisruption } = {}
	local rawMap = currentState.disruptions
	if typeof(rawMap) ~= "table" then
		return out
	end

	local seenKey: { [string]: boolean } = {}
	local function pushEntry(kind: string, counterIdx: number, remSec: number?, rawItem: any)
		local upperKind = string.upper(kind)
		local dedup = upperKind .. "_" .. tostring(counterIdx)
		if seenKey[dedup] then
			return
		end
		seenKey[dedup] = true
		local label = DISRUPTION_LABELS[upperKind] or upperKind
		if typeof(rawItem) == "table" and typeof(rawItem.label) == "string" and rawItem.label ~= "" then
			label = rawItem.label
		elseif typeof(rawItem) == "table" and typeof(rawItem.displayName) == "string" and rawItem.displayName ~= "" then
			label = rawItem.displayName
		end
		local actionHint: string? = nil
		local tapsDone: number? = nil
		local tapsRequired: number? = nil
		if typeof(rawItem) == "table" then
			if typeof(rawItem.actionHint) == "string" and rawItem.actionHint ~= "" then
				actionHint = rawItem.actionHint
			end
			tapsDone = tonumber(rawItem.tapsDone)
			tapsRequired = tonumber(rawItem.tapsRequired) or tonumber(rawItem.clicksRequired)
		end
		table.insert(out, {
			kind = upperKind,
			counterIndex = counterIdx,
			label = label,
			actionHint = actionHint,
			tapsDone = tapsDone,
			tapsRequired = tapsRequired,
			remainingSec = remSec,
			raw = rawItem,
		})
	end

	for k, v in pairs(rawMap) do
		if typeof(k) == "number" and typeof(v) == "table" then
			-- Bentuk array: { { kind = "PC_STALLED", counterIndex = 1, active = true }, ... }
			local isActive = (v.active ~= false) and (v.isActive ~= false)
			local kindStr = if typeof(v.kind) == "string"
				then v.kind
				elseif typeof(v.type) == "string" then v.type
				else nil
			if isActive and kindStr and kindStr ~= "" then
				local cIdx = tonumber(v.counterIndex) or 1
				local rem = tonumber(v.remainingSec)
				pushEntry(kindStr, cIdx, rem, v)
			end
		elseif typeof(k) == "string" then
			if v == true then
				-- Bentuk map boolean: { ROUTER_DOWN = true }
				pushEntry(k, 1, nil, v)
			elseif typeof(v) == "table" then
				local isActive = (v.active ~= false) and (v.isActive ~= false)
				if isActive then
					local kindStr = if typeof(v.kind) == "string" and v.kind ~= "" then v.kind else k
					local cIdx = tonumber(v.counterIndex) or 1
					local rem = tonumber(v.remainingSec)
					pushEntry(kindStr, cIdx, rem, v)
				end
			end
		end
	end

	table.sort(out, function(a, b)
		local pa = DISRUPTION_PRIORITY[a.kind] or 99
		local pb = DISRUPTION_PRIORITY[b.kind] or 99
		if pa ~= pb then
			return pa < pb
		end
		return a.counterIndex < b.counterIndex
	end)

	return out
end

function ClientState.hasActiveDisruption(kind: string, counterIndex: number?): boolean
	local targetKind = string.upper(kind)
	for _, item in ipairs(ClientState.getActiveDisruptions()) do
		if item.kind == targetKind then
			if counterIndex == nil or item.counterIndex == counterIndex or targetKind == "ROUTER_DOWN" or targetKind == "MCB_JEGLEK" then
				return true
			end
		end
	end
	return false
end

function ClientState.getCustomerById(id: string): ClientCustomer?
	return customersById[id]
end

function ClientState.getAllCustomers(): { [string]: ClientCustomer }
	return customersById
end

function ClientState.getMyCounterCustomer(counterIndex: number): ClientCustomer?
	local myPlot = currentState.plotIndex
	if not myPlot then
		return nil
	end
	for _, cust in pairs(customersById) do
		if cust.plotIndex == myPlot and cust.counterIndex == counterIndex and cust.nodeType == "counter" then
			return cust
		end
	end
	return nil
end

function ClientState.getRemote(name: string): RemoteEvent?
	if not remotesFolder then
		return nil
	end
	local r = remotesFolder:FindFirstChild(name)
	if r and r:IsA("RemoteEvent") then
		return r
	end
	return nil
end

function ClientState.fireServer(remoteName: string, ...: any)
	local remote = ClientState.getRemote(remoteName)
	if remote then
		remote:FireServer(...)
	end
end

-- === Dedicated M2 Client-to-Server Remote Helpers ===

function ClientState.requestSelectPayment(counterIndex: number, method: string)
	ClientState.fireServer(RemotesContract.ClientToServer.RequestSelectPayment, counterIndex, method)
end

function ClientState.requestAskExactCash(counterIndex: number, action: string)
	ClientState.fireServer(RemotesContract.ClientToServer.RequestAskExactCash, counterIndex, action)
end

function ClientState.requestFixMachine(kind: string, counterIndex: number?)
	ClientState.fireServer(RemotesContract.ClientToServer.RequestFixMachine, kind, counterIndex or 1)
end

function ClientState.requestExchangeCash(pointId: string, desiredDenom: number, batchCount: number, giveNotes: { [string]: number }?)
	if giveNotes ~= nil then
		ClientState.fireServer(RemotesContract.ClientToServer.RequestExchangeCash, pointId, desiredDenom, batchCount, giveNotes)
	else
		ClientState.fireServer(RemotesContract.ClientToServer.RequestExchangeCash, pointId, desiredDenom, batchCount)
	end
end

function ClientState.requestCollectTray(counterIndex: number?)
	if counterIndex ~= nil then
		ClientState.fireServer(RemotesContract.ClientToServer.RequestCollectTray, counterIndex)
	else
		ClientState.fireServer(RemotesContract.ClientToServer.RequestCollectTray)
	end
end

function ClientState.requestBuyUpgrade(upgradeId: string)
	ClientState.fireServer(RemotesContract.ClientToServer.RequestBuyUpgrade, upgradeId)
end

-- === Dedicated M3 + v1.1 Retention Getters ===

function ClientState.getRebirthCount(): number
	return currentState.rebirthCount or 0
end

function ClientState.getRebirthMultiplier(): number
	return currentState.rebirthMultiplier or computeRebirthMultiplier(currentState.rebirthCount or 0)
end

function ClientState.getRebirthTitle(): string
	return currentState.rebirthTitle or computeRebirthTitle(currentState.rebirthCount or 0)
end

function ClientState.getNextRebirthCost(): number
	return currentState.nextRebirthCost or computeNextRebirthCost(currentState.rebirthCount or 0)
end

function ClientState.getRebirthMultiplierForLevel(level: number): number
	return computeRebirthMultiplier(level)
end

function ClientState.getRebirthTitleForLevel(level: number): string
	return computeRebirthTitle(level)
end

function ClientState.getRebirthCostForLevel(level: number): number
	return computeNextRebirthCost(level)
end

function ClientState.canAffordRebirth(): boolean
	return (currentState.cash or 0) >= ClientState.getNextRebirthCost()
end

function ClientState.getDailyStreak(): number
	return currentState.dailyStreak or 0
end

function ClientState.getDailyCooldownRemainingSec(): number
	local baseRem = currentState.dailyCooldownRemainingSec or 0
	if baseRem <= 0 then
		return 0
	end
	local elapsed = math.max(0, os.clock() - lastStateSyncAt)
	return math.max(0, math.floor(baseRem - elapsed))
end

function ClientState.canClaimDaily(): boolean
	if currentState.canClaimDaily == true then
		return true
	end
	if (currentState.dailyCooldownRemainingSec or 0) > 0 and ClientState.getDailyCooldownRemainingSec() <= 0 then
		return true
	end
	return false
end

function ClientState.getDailyQuests(): { QuestEntry }
	return currentState.dailyQuests or {}
end

function ClientState.getStoryQuests(): { QuestEntry }?
	return currentState.storyQuests
end

function ClientState.getStoryQuestsClaimed(): { [string]: boolean }
	return currentState.storyQuestsClaimed or {}
end

function ClientState.getRedeemedCodes(): { [string]: boolean }
	return currentState.redeemedCodes or {}
end

function ClientState.getCustomerpedia(): { [string]: CustomerpediaEntry }
	return currentState.customerpedia or {}
end

function ClientState.getCustomerpediaEntry(archetypeId: string): CustomerpediaEntry
	local ped = currentState.customerpedia
	local entry = if ped then ped[archetypeId] else nil
	if entry then
		return entry
	end
	local isGold = currentState.goldenReceipts ~= nil and currentState.goldenReceipts[archetypeId] == true
	return {
		servedCount = if isGold then 1 else 0,
		unlocked = isGold,
		goldenUnlocked = isGold,
	}
end

function ClientState.getGoldenReceipts(): { [string]: boolean }
	return currentState.goldenReceipts or {}
end

function ClientState.getGoldenReceiptCount(): number
	return currentState.goldenReceiptCount or 0
end

function ClientState.getGoldenReceiptBonusMult(): number
	return currentState.goldenReceiptBonusMult or 1.0
end

function ClientState.getGoldenReceiptBonusPercent(): number
	local mult = ClientState.getGoldenReceiptBonusMult()
	if mult >= 1 then
		return math.max(0, math.floor((mult - 1) * 100 + 0.5))
	elseif mult > 0 then
		return math.max(0, math.floor(mult * 100 + 0.5))
	end
	return math.min(25, ClientState.getGoldenReceiptCount())
end

function ClientState.getOfflineEarningsInfo(): OfflineEarningsInfo?
	return currentState.offlineEarningsInfo
end

function ClientState.getTotalCustomersServed(): number
	return currentState.totalCustomersServed or 0
end

function ClientState.hasAnyClaimableQuest(): boolean
	for _, q in ipairs(ClientState.getDailyQuests()) do
		if not q.claimed and q.progress >= q.target then
			return true
		end
	end
	local storyList = currentState.storyQuests
	if storyList then
		for _, q in ipairs(storyList) do
			if not q.claimed and q.progress >= q.target then
				return true
			end
		end
	end
	return false
end

function ClientState.hasAnyClaimableQuestOrDaily(): boolean
	return ClientState.canClaimDaily() or ClientState.hasAnyClaimableQuest()
end

-- === Dedicated M3 Client-to-Server Action Helpers ===

function ClientState.requestRebirth()
	ClientState.fireServer(RemotesContract.ClientToServer.RequestRebirth)
end

function ClientState.requestClaimDailyReward()
	ClientState.fireServer(RemotesContract.ClientToServer.RequestClaimDailyReward)
end

function ClientState.requestClaimQuest(questId: string)
	if typeof(questId) ~= "string" then
		return
	end
	local cleaned = string.match(questId, "^%s*(.-)%s*$") or ""
	if cleaned == "" then
		return
	end
	ClientState.fireServer(RemotesContract.ClientToServer.RequestClaimQuest, cleaned)
end

function ClientState.requestRedeemCode(code: string)
	if typeof(code) ~= "string" then
		return
	end
	local stripped = string.gsub(code, "[%c]", "")
	local trimmed = string.match(stripped, "^%s*(.-)%s*$") or ""
	local upperCode = string.upper(trimmed)
	if upperCode == "" then
		return
	end
	ClientState.fireServer(RemotesContract.ClientToServer.RequestRedeemCode, upperCode)
end

-- === Dedicated M4 Selectors & Draft Monetization Helper ===

function ClientState.getActiveEvent(): ActiveEventInfo?
	local ev = currentState.activeEvent
	if not ev then
		return nil
	end
	if ev.remainingSec > 0 then
		local elapsed = math.max(0, os.clock() - lastStateSyncAt)
		local liveRem = math.max(0, math.ceil(ev.remainingSec - elapsed))
		return {
			id = ev.id,
			displayName = ev.displayName,
			description = ev.description,
			remainingSec = liveRem,
			billTrafficMult = ev.billTrafficMult,
			ewalletMult = ev.ewalletMult,
			disruptionRateMult = ev.disruptionRateMult,
			tipMult = ev.tipMult,
		}
	end
	return ev
end

function ClientState.getBoostRemainingSec(): number
	local baseRem = currentState.boostRemainingSec or 0
	if baseRem <= 0 then
		return 0
	end
	local elapsed = math.max(0, os.clock() - lastStateSyncAt)
	local rem = baseRem - elapsed
	if rem <= 0 then
		return 0
	end
	return math.ceil(rem)
end

function ClientState.getOwnedPasses(): { [string]: boolean }
	return currentState.ownedPasses or {}
end

function ClientState.hasPass(key: string): boolean
	if typeof(key) ~= "string" or key == "" then
		return false
	end
	local passes = currentState.ownedPasses
	return passes ~= nil and passes[key] == true
end

function ClientState.requestDraftItem(itemKey: string)
	if typeof(itemKey) ~= "string" then
		return
	end
	local cleaned = string.match(itemKey, "^%s*(.-)%s*$") or ""
	if cleaned == "" then
		return
	end
	local payload = if string.sub(cleaned, 1, 6) == "draft:" then cleaned else ("draft:" .. cleaned)
	ClientState.fireServer(RemotesContract.ClientToServer.RequestBuyUpgrade, payload)
end

-- === Subscriptions ===

function ClientState.onStateChanged(cb: (SyncedState) -> ())
	table.insert(stateListeners, cb)
end

function ClientState.onCustomerChanged(cb: (string, ClientCustomer?, { plotIndex: number, id: string }?) -> ())
	table.insert(customerListeners, cb)
end

function ClientState.onFX(cb: ({ [string]: any }) -> ())
	table.insert(fxListeners, cb)
end

function ClientState.onToast(cb: ({ level: string, text: string }) -> ())
	table.insert(toastListeners, cb)
end

function ClientState.onMonetizationPrompt(cb: ({ [string]: any }) -> ())
	table.insert(monetizationListeners, cb)
end

function ClientState.init(): boolean
	local folder = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 10)
	if not folder or not folder:IsA("Folder") then
		warn("[ClientState] ReplicatedStorage.Remotes tidak ditemukan.")
		return false
	end
	remotesFolder = folder

	local stateSync = ClientState.getRemote(RemotesContract.ServerToClient.StateSync)
	if stateSync then
		stateSync.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			lastStateSyncAt = os.clock()
			currentState = normalizeStatePayload(payload)
			for _, cb in ipairs(stateListeners) do
				cb(currentState)
			end
		end)
	end

	local spawned = ClientState.getRemote(RemotesContract.ServerToClient.CustomerSpawned)
	if spawned then
		spawned.OnClientEvent:Connect(function(payload: ClientCustomer)
			if typeof(payload) ~= "table" or not payload.id then
				return
			end
			payload.receivedAt = os.clock()
			if typeof(payload.serverTime) == "number" then
				serverClockOffset = payload.serverTime - payload.receivedAt
			end
			local existed = customersById[payload.id] ~= nil
			customersById[payload.id] = payload
			local evtKind = if existed then "updated" else "spawned"
			for _, cb in ipairs(customerListeners) do
				cb(evtKind, payload, nil)
			end
		end)
	end

	local updated = ClientState.getRemote(RemotesContract.ServerToClient.CustomerUpdated)
	if updated then
		updated.OnClientEvent:Connect(function(payload: ClientCustomer)
			if typeof(payload) ~= "table" or not payload.id then
				return
			end
			payload.receivedAt = os.clock()
			if typeof(payload.serverTime) == "number" then
				serverClockOffset = payload.serverTime - payload.receivedAt
			end
			local existed = customersById[payload.id] ~= nil
			customersById[payload.id] = payload
			local evtKind = if existed then "updated" else "spawned"
			for _, cb in ipairs(customerListeners) do
				cb(evtKind, payload, nil)
			end
		end)
	end

	local removed = ClientState.getRemote(RemotesContract.ServerToClient.CustomerRemoved)
	if removed then
		removed.OnClientEvent:Connect(function(payload: { plotIndex: number, id: string })
			if typeof(payload) ~= "table" or not payload.id then
				return
			end
			local prev = customersById[payload.id]
			customersById[payload.id] = nil
			for _, cb in ipairs(customerListeners) do
				cb("removed", prev, payload)
			end
		end)
	end

	local fxRemote = ClientState.getRemote(RemotesContract.ServerToClient.FXTrigger)
	if fxRemote then
		fxRemote.OnClientEvent:Connect(function(packet: { [string]: any })
			if typeof(packet) ~= "table" then
				return
			end
			for _, cb in ipairs(fxListeners) do
				cb(packet)
			end
		end)
	end

	local toastRemote = ClientState.getRemote(RemotesContract.ServerToClient.NotificationToast)
	if toastRemote then
		toastRemote.OnClientEvent:Connect(function(toast: { level: string, text: string })
			if typeof(toast) ~= "table" or typeof(toast.text) ~= "string" then
				return
			end
			for _, cb in ipairs(toastListeners) do
				cb(toast)
			end
		end)
	end

	local monetRemote = ClientState.getRemote(RemotesContract.ServerToClient.PromptMonetization)
	if monetRemote then
		monetRemote.OnClientEvent:Connect(function(packet: any)
			local data = if typeof(packet) == "table" then packet else { key = tostring(packet) }
			for _, cb in ipairs(monetizationListeners) do
				cb(data)
			end
		end)
	end

	return true
end

function ClientState.requestInitialSync()
	ClientState.fireServer(RemotesContract.ClientToServer.RequestSyncState)
end

return ClientState
