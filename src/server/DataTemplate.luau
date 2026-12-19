--!strict
-- DataTemplate.luau
-- Template awal PlayerData Schema v2 & fungsi migrasi/sanitasi lossless v1 -> v2 (Server-only).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local IdpelFormat = require(ReplicatedStorage.Shared.IdpelFormat)
local PPOBConfig = require(ReplicatedStorage.Shared.Config.PPOBConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local DataTemplate = {}

DataTemplate.SCHEMA_VERSION = 2

local MAX_SAFE_INT = 9_000_000_000_000 -- batas wajar integer JSON/Luau
local MAX_DRAWER_NOTES_PER_DENOM = 10_000
local MAX_RECEIPT_HISTORY = 80
local MAX_DAILY_RECAP_ENTRIES = 40

local function isFiniteNumber(v: any): boolean
	return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function cleanNonNegInt(v: any, defaultVal: number, maxCap: number?): number
	if not isFiniteNumber(v) then
		return defaultVal
	end
	local floored = math.max(0, math.floor(v :: number))
	local cap = maxCap or MAX_SAFE_INT
	if floored > cap then
		return cap
	end
	return floored
end

local function cleanSafeString(v: any, defaultVal: string, maxBytes: number): string
	if typeof(v) ~= "string" then
		return defaultVal
	end
	if utf8.len(v) == nil then
		return defaultVal
	end
	local stripped = string.gsub(v, "%c", "")
	if #stripped > maxBytes then
		stripped = string.sub(stripped, 1, maxBytes)
		-- Pastikan pemotongan byte tidak memutus urutan UTF-8 di ujung string
		while #stripped > 0 and utf8.len(stripped) == nil do
			stripped = string.sub(stripped, 1, #stripped - 1)
		end
	end
	return stripped
end

function DataTemplate.createStarterFloat(multiplier: number?): { [string]: number }
	local mult = if isFiniteNumber(multiplier) and (multiplier :: number) > 0 then (multiplier :: number) else 1.0
	local starterFloat: { [string]: number } = {}
	for _, denomVal in ipairs(DenominationsConfig.Values) do
		local key = tostring(denomVal)
		local baseQty = DenominationsConfig.StarterFloat[key] or 0
		starterFloat[key] = math.max(0, math.floor(baseQty * mult))
	end
	return starterFloat
end

function DataTemplate.createDefaultUpgrades(): { [string]: number }
	return {
		sign_level = 0,
		pc_level = 1,
		printer_level = 1,
		ac_level = 0,
		seating_level = 0,
		drawer_level = 1,
		counter_unlock = 1,
		plot_expand = 0,
		hire_kasir = 0,
		qris_unlock = 0,
		router_backup = 0,
		stabilizer_listrik = 0,
		-- Alias kompatibilitas M1
		cash_drawer_cap = 1,
		wifi_router = 1,
		employee_count = 0,
		employee_speed = 1,
	}
end

function DataTemplate.createDefaultDailyRecap(dayKey: string?): { [string]: any }
	return {
		dayKey = if typeof(dayKey) == "string" and dayKey ~= "" then dayKey else "Hari_1",
		txCount = 0,
		totalNominal = 0,
		totalDepositCut = 0,
		totalAdminRevenue = 0,
		totalNetProfit = 0,
		wrongIdpelCount = 0,
		wrongIdpelLoss = 0,
		wrongChangeCount = 0,
		wrongChangeLoss = 0,
		entries = {},
	}
end

function DataTemplate.createDefaultNightState(): { [string]: any }
	return {
		lastSleptDay = 0,
		tiredLevel = 0,
		rollingDoorClosed = false,
		lastBurglaryLoss = 0,
		totalNightsSlept = 0,
	}
end

function DataTemplate.createDefaultLearningState(): { [string]: any }
	return {
		mastered = {
			pc_power = false,
			app_login = false,
			read_media = false,
			inquiry_check = false,
			cash_change = false,
			printer_power = false,
			ambiguous_ask = false,
			low_deposit = false,
			night_door = false,
			phone_order = false,
		},
		forgiven = {
			wrongIdpel = false,
			wrongChange = false,
		},
		adaptiveSkill = 0,
	}
end

function DataTemplate.createDefaultMonetization(): { [string]: any }
	return {
		ownedPassesBackup = {},
		starterBundleClaimed = false,
		coffeeBuffExpiresAt = 0,
		boostMultiplier = 1.5,
		kopiInventory = 0,
		bankSkipCoupons = 0,
		vipInviteTokens = 0,
		equippedRollingColor = "klasik",
		equippedUniform = "none",
		equippedSignTheme = "klasik",
		totalDonatedRobux = 0,
		donationCount = 0,
		subscriptionDailyClaimDayKey = "",
		purchaseHistory = {},
	}
end

function DataTemplate.createDefault(): { [string]: any }
	return {
		schemaVersion = DataTemplate.SCHEMA_VERSION,
		loketName = "",
		cash = 0,
		depositBalance = PPOBConfig.InitialDepositBalance,
		kasSetor = 0,
		lifetimeCommission = 0,
		reputation = 0,
		rebirthCount = 0,
		tutorialsCompleted = 0,
		totalCustomersServed = 0,
		offlineEarningsLast = 0,
		permenUsedCount = 0,
		restMode = false,
		speedBoostCooldownUntil = 0,
		drawerStock = DataTemplate.createStarterFloat(1.0),
		upgrades = DataTemplate.createDefaultUpgrades(),
		adminFeeSettings = PPOBConfig.getDefaultAdminFeeSettings(),
		dailyRecap = DataTemplate.createDefaultDailyRecap("Hari_1"),
		wargaIdpels = {},
		hasPhoneWA = false,
		nightState = DataTemplate.createDefaultNightState(),
		learningState = DataTemplate.createDefaultLearningState(),
		pendingTrayCash = {
			["1"] = 0,
			["2"] = 0,
			["3"] = 0,
		},
		boostExpiresAt = 0,
		dailyStreak = 0,
		lastDailyClaimAt = 0,
		questDayKey = "",
		dailyQuests = {},
		storyQuestsClaimed = {},
		redeemedCodes = {},
		processedReceipts = {},
		processedReceiptIds = {},
		customerpedia = {},
		goldenReceipts = {},
		goldenReceiptCount = 0,
		lastLogoutAt = 0,
		settings = {
			musicMuted = false,
			sfxMuted = false,
			lowGraphics = false,
		},
		storyProgress = {
			introSeen = false,
			prologueDone = false,
			chapter = 1,
			activeMissionId = "",
			activeStepIndex = 0,
			stepProgress = 0,
			completedMissions = {},
			unlockedTitles = {},
			unlockedCosmetics = {},
			trackedMissionId = "",
		},
		monetization = DataTemplate.createDefaultMonetization(),
	}
end

local function sanitizeUpgrades(rawUpgrades: any): { [string]: number }
	local src: { [string]: any } = if typeof(rawUpgrades) == "table" then rawUpgrades else {}

	local function readLevel(id: string, fallbackVal: number?): number
		local def = UpgradesConfig.getDefinition(id)
		local minLv = if def then def.minLevel else 0
		local maxLv = if def then def.maxLevel else 5
		local candidate = src[id]
		if not isFiniteNumber(candidate) and fallbackVal ~= nil then
			candidate = fallbackVal
		end
		if not isFiniteNumber(candidate) then
			candidate = minLv
		end
		return math.clamp(math.floor(candidate :: number), minLv, maxLv)
	end

	local legacyDrawer = if isFiniteNumber(src.cash_drawer_cap) then math.floor(src.cash_drawer_cap) else nil
	local legacyHire = if isFiniteNumber(src.employee_count) then math.floor(src.employee_count) else nil
	local legacyRouter = if isFiniteNumber(src.wifi_router) and (src.wifi_router :: number) >= 2 then 1 else nil

	local drawerLv = readLevel("drawer_level", legacyDrawer)
	local hireLv = readLevel("hire_kasir", legacyHire)
	local routerLv = readLevel("router_backup", legacyRouter)

	return {
		sign_level = readLevel("sign_level"),
		pc_level = readLevel("pc_level"),
		printer_level = readLevel("printer_level"),
		ac_level = readLevel("ac_level"),
		seating_level = readLevel("seating_level"),
		drawer_level = drawerLv,
		counter_unlock = readLevel("counter_unlock"),
		plot_expand = readLevel("plot_expand"),
		hire_kasir = hireLv,
		qris_unlock = readLevel("qris_unlock"),
		router_backup = routerLv,
		stabilizer_listrik = readLevel("stabilizer_listrik"),
		-- Alias kompatibilitas M1
		cash_drawer_cap = drawerLv,
		employee_count = hireLv,
		wifi_router = 1 + routerLv,
		employee_speed = 1 + hireLv,
	}
end

local function sanitizeDrawerStock(rawStock: any, defaultStock: { [string]: number }): { [string]: number }
	if typeof(rawStock) ~= "table" then
		return table.clone(defaultStock)
	end
	local clean: { [string]: number } = {}
	for _, denomVal in ipairs(DenominationsConfig.Values) do
		local key = tostring(denomVal)
		local rawVal = rawStock[key]
		if rawVal == nil then
			rawVal = rawStock[denomVal]
		end
		local fallback = defaultStock[key] or 0
		clean[key] = if rawVal == nil
			then fallback
			else cleanNonNegInt(rawVal, 0, MAX_DRAWER_NOTES_PER_DENOM)
	end
	return clean
end

local function sanitizeBoolFlagMap(rawMap: any, maxEntries: number): { [string]: boolean }
	local clean: { [string]: boolean } = {}
	if typeof(rawMap) ~= "table" then
		return clean
	end
	local count = 0
	for k, v in pairs(rawMap) do
		if count >= maxEntries then
			break
		end
		if typeof(k) == "string" and k ~= "" and #k <= 64 and utf8.len(k) ~= nil and v == true then
			clean[k] = true
			count += 1
		end
	end
	return clean
end

local function sanitizeDailyQuests(rawQuests: any): { { [string]: any } }
	local out: { { [string]: any } } = {}
	if typeof(rawQuests) ~= "table" then
		return out
	end
	for i = 1, math.min(#rawQuests, 12) do
		local item = rawQuests[i]
		if typeof(item) == "table" then
			local qId = cleanSafeString(item.questId or item.id, "", 64)
			if qId ~= "" then
				local target = math.max(1, cleanNonNegInt(item.target, 1, 100_000))
				local progress = cleanNonNegInt(item.progress, 0, 100_000)
				local rewardCash = cleanNonNegInt(item.rewardCash, 15000, 100_000_000)
				local rewardRep = cleanNonNegInt(item.rewardRep, 0, 10_000)
				table.insert(out, {
					questId = qId,
					progress = progress,
					target = target,
					rewardCash = rewardCash,
					rewardRep = rewardRep,
					claimed = item.claimed == true,
				})
			end
		end
	end
	return out
end

local function sanitizeCustomerpedia(
	rawPedia: any,
	goldenReceipts: { [string]: boolean }
): { [string]: { [string]: any } }
	local clean: { [string]: { [string]: any } } = {}
	if typeof(rawPedia) == "table" then
		local count = 0
		for rawArchId, rawEntry in pairs(rawPedia) do
			if count >= 48 then
				break
			end
			if typeof(rawArchId) == "string" and rawArchId ~= "" and #rawArchId <= 48 and utf8.len(rawArchId) ~= nil then
				if typeof(rawEntry) == "table" then
					local servedCount = cleanNonNegInt(rawEntry.servedCount, 0, 10_000_000)
					local manualCount = cleanNonNegInt(rawEntry.manualIdpelCount, 0, 10_000_000)
					local unlocked = (rawEntry.unlocked == true) or (servedCount > 0) or (goldenReceipts[rawArchId] == true)
					clean[rawArchId] = {
						unlocked = unlocked,
						servedCount = servedCount,
						manualIdpelCount = manualCount,
						goldenUnlocked = (goldenReceipts[rawArchId] == true) or (rawEntry.goldenUnlocked == true),
						firstSeenAt = cleanNonNegInt(rawEntry.firstSeenAt, 0, MAX_SAFE_INT),
					}
					if clean[rawArchId].goldenUnlocked == true then
						goldenReceipts[rawArchId] = true
					end
					count += 1
				elseif isFiniteNumber(rawEntry) then
					local servedCount = cleanNonNegInt(rawEntry, 0, 10_000_000)
					clean[rawArchId] = {
						unlocked = servedCount > 0 or (goldenReceipts[rawArchId] == true),
						servedCount = servedCount,
						manualIdpelCount = 0,
						goldenUnlocked = goldenReceipts[rawArchId] == true,
						firstSeenAt = 0,
					}
					count += 1
				end
			end
		end
	end

	-- Pastikan setiap Struk Emas yang sudah terbuka juga tercatat di Customerpedia
	for archId, isGolden in pairs(goldenReceipts) do
		if isGolden == true and clean[archId] == nil then
			clean[archId] = {
				unlocked = true,
				servedCount = 1,
				manualIdpelCount = 0,
				goldenUnlocked = true,
				firstSeenAt = 0,
			}
		end
	end

	return clean
end

local function sanitizeReceiptHistory(rawPrimary: any, rawFallback: any?): { string }
	local rawList = if typeof(rawPrimary) == "table" and #rawPrimary > 0
		then rawPrimary
		elseif typeof(rawFallback) == "table" then rawFallback
		else rawPrimary
	local out: { string } = {}
	if typeof(rawList) ~= "table" then
		return out
	end
	local seen: { [string]: boolean } = {}
	local cleanedAll: { string } = {}
	for i = 1, #rawList do
		local id = cleanSafeString(rawList[i], "", 96)
		if id ~= "" and not seen[id] then
			seen[id] = true
			table.insert(cleanedAll, id)
		end
	end
	local total = #cleanedAll
	local startIdx = math.max(1, total - MAX_RECEIPT_HISTORY + 1)
	for i = startIdx, total do
		table.insert(out, cleanedAll[i])
	end
	return out
end

local function sanitizeStoryProgress(rawStory: any, isVeteranSave: boolean): { [string]: any }
	local defaultPassed = isVeteranSave == true
	if typeof(rawStory) ~= "table" then
		return {
			introSeen = defaultPassed,
			prologueDone = defaultPassed,
			chapter = 1,
			activeMissionId = "",
			activeStepIndex = 0,
			stepProgress = 0,
			completedMissions = {},
			unlockedTitles = {},
			unlockedCosmetics = {},
			trackedMissionId = "",
		}
	end
	local completed = sanitizeBoolFlagMap(rawStory.completedMissions, 48)
	local hasAnyCompleted = next(completed) ~= nil
	local prologueDone = rawStory.prologueDone == true or defaultPassed or hasAnyCompleted
	local introSeen = rawStory.introSeen == true or prologueDone
	local activeId = cleanSafeString(rawStory.activeMissionId, "", 64)
	local activeStep = if activeId ~= "" then cleanNonNegInt(rawStory.activeStepIndex, 1, 32) else 0
	if activeId ~= "" and activeStep < 1 then
		activeStep = 1
	end
	local stepProg = if activeId ~= "" then cleanNonNegInt(rawStory.stepProgress, 0, 1000) else 0
	return {
		introSeen = introSeen,
		prologueDone = prologueDone,
		chapter = math.max(1, cleanNonNegInt(rawStory.chapter, 1, 16)),
		activeMissionId = activeId,
		activeStepIndex = activeStep,
		stepProgress = stepProg,
		completedMissions = completed,
		unlockedTitles = sanitizeBoolFlagMap(rawStory.unlockedTitles, 32),
		unlockedCosmetics = sanitizeBoolFlagMap(rawStory.unlockedCosmetics, 32),
		trackedMissionId = cleanSafeString(rawStory.trackedMissionId, "", 64),
	}
end

local function sanitizeAdminFeeSettings(rawFees: any): { [string]: number }
	local clean = PPOBConfig.getDefaultAdminFeeSettings()
	if typeof(rawFees) ~= "table" then
		return clean
	end
	for _, prodId in ipairs(PPOBConfig.ProductOrder) do
		local rawVal = rawFees[prodId]
		if isFiniteNumber(rawVal) then
			clean[prodId] = PPOBConfig.clampAdminFee(prodId, rawVal :: number)
		end
	end
	return clean
end

local function sanitizeDailyRecap(rawRecap: any): { [string]: any }
	local def = DataTemplate.createDefaultDailyRecap("Hari_1")
	if typeof(rawRecap) ~= "table" then
		return def
	end
	local cleanEntries: { { [string]: any } } = {}
	if typeof(rawRecap.entries) == "table" then
		local total = #rawRecap.entries
		local startIdx = math.max(1, total - MAX_DAILY_RECAP_ENTRIES + 1)
		for i = startIdx, total do
			local item = rawRecap.entries[i]
			if typeof(item) == "table" then
				local prodId = cleanSafeString(item.productId, "pln_prepaid", 32)
				local statusStr = if item.status == "SALAH_IDPEL" then "SALAH_IDPEL" else "SUKSES"
				local srcStr = if item.source == "phone" or item.source == "kolektif" then item.source else "counter"
				table.insert(cleanEntries, {
					txId = cleanSafeString(item.txId, "TX" .. tostring(i), 32),
					timeLabel = cleanSafeString(item.timeLabel, "00:00", 16),
					productId = prodId,
					productName = cleanSafeString(item.productName, prodId, 48),
					idpel = (function()
						local rawIdpel = cleanSafeString(item.idpel, "", 24)
						if rawIdpel == "" then
							return ""
						end
						return IdpelFormat.migrateIdpel(prodId, rawIdpel, cleanSafeString(item.customerName, "Warga", 48), 1)
					end)(),
					customerName = cleanSafeString(item.customerName, "Warga", 48),
					nominalPokok = cleanNonNegInt(item.nominalPokok, 0),
					baseAdmin = cleanNonNegInt(item.baseAdmin, 0, 1_000_000),
					loketAdmin = cleanNonNegInt(item.loketAdmin, 0, 1_000_000),
					totalTagihan = cleanNonNegInt(item.totalTagihan, 0),
					netProfit = cleanNonNegInt(item.netProfit, 0, 10_000_000),
					status = statusStr,
					source = srcStr,
				})
			end
		end
	end
	return {
		dayKey = cleanSafeString(rawRecap.dayKey, "Hari_1", 24),
		txCount = cleanNonNegInt(rawRecap.txCount, 0, 1_000_000),
		totalNominal = cleanNonNegInt(rawRecap.totalNominal, 0),
		totalDepositCut = cleanNonNegInt(rawRecap.totalDepositCut, 0),
		totalAdminRevenue = cleanNonNegInt(rawRecap.totalAdminRevenue, 0),
		totalNetProfit = cleanNonNegInt(rawRecap.totalNetProfit, 0),
		wrongIdpelCount = cleanNonNegInt(rawRecap.wrongIdpelCount, 0, 1_000_000),
		wrongIdpelLoss = cleanNonNegInt(rawRecap.wrongIdpelLoss, 0),
		wrongChangeCount = cleanNonNegInt(rawRecap.wrongChangeCount, 0, 1_000_000),
		wrongChangeLoss = cleanNonNegInt(rawRecap.wrongChangeLoss, 0),
		entries = cleanEntries,
	}
end

local function sanitizeNightState(rawNight: any): { [string]: any }
	local def = DataTemplate.createDefaultNightState()
	if typeof(rawNight) ~= "table" then
		return def
	end
	return {
		lastSleptDay = cleanNonNegInt(rawNight.lastSleptDay, 0, 10_000_000),
		tiredLevel = math.clamp(cleanNonNegInt(rawNight.tiredLevel, 0, 2), 0, 2),
		rollingDoorClosed = rawNight.rollingDoorClosed == true,
		lastBurglaryLoss = cleanNonNegInt(rawNight.lastBurglaryLoss, 0),
		totalNightsSlept = cleanNonNegInt(rawNight.totalNightsSlept, 0, 10_000_000),
	}
end

local LEARNING_MASTERED_KEYS: { string } = {
	"pc_power",
	"app_login",
	"read_media",
	"inquiry_check",
	"cash_change",
	"printer_power",
	"ambiguous_ask",
	"low_deposit",
	"night_door",
	"phone_order",
}

local function sanitizeLearningState(rawLearning: any): { [string]: any }
	local def = DataTemplate.createDefaultLearningState()
	if typeof(rawLearning) ~= "table" then
		return def
	end
	local rawM = if typeof(rawLearning.mastered) == "table" then rawLearning.mastered else {}
	local cleanM: { [string]: boolean } = {}
	for _, key in ipairs(LEARNING_MASTERED_KEYS) do
		cleanM[key] = rawM[key] == true
	end
	local rawF = if typeof(rawLearning.forgiven) == "table" then rawLearning.forgiven else {}
	local rawSkill = rawLearning.adaptiveSkill
	local cleanSkill = if isFiniteNumber(rawSkill)
		then math.floor(math.clamp(rawSkill :: number, -1.0, 1.0) * 1000 + 0.5) / 1000
		else 0
	return {
		mastered = cleanM,
		forgiven = {
			wrongIdpel = rawF.wrongIdpel == true,
			wrongChange = rawF.wrongChange == true,
		},
		adaptiveSkill = cleanSkill,
	}
end

local function sanitizeMonetization(rawMon: any): { [string]: any }
	local def = DataTemplate.createDefaultMonetization()
	if typeof(rawMon) ~= "table" then
		return def
	end
	local hist = sanitizeReceiptHistory(rawMon.purchaseHistory, nil)
	local boostMult = if isFiniteNumber(rawMon.boostMultiplier)
		then math.clamp(rawMon.boostMultiplier :: number, 1.0, 2.0)
		else 1.5
	return {
		ownedPassesBackup = sanitizeBoolFlagMap(rawMon.ownedPassesBackup, 32),
		starterBundleClaimed = rawMon.starterBundleClaimed == true,
		coffeeBuffExpiresAt = cleanNonNegInt(rawMon.coffeeBuffExpiresAt, 0, MAX_SAFE_INT),
		boostMultiplier = boostMult,
		kopiInventory = cleanNonNegInt(rawMon.kopiInventory, 0, 999),
		bankSkipCoupons = cleanNonNegInt(rawMon.bankSkipCoupons, 0, 999),
		vipInviteTokens = cleanNonNegInt(rawMon.vipInviteTokens, 0, 999),
		equippedRollingColor = cleanSafeString(rawMon.equippedRollingColor, "klasik", 32),
		equippedUniform = cleanSafeString(rawMon.equippedUniform, "none", 32),
		equippedSignTheme = cleanSafeString(rawMon.equippedSignTheme, "klasik", 32),
		totalDonatedRobux = cleanNonNegInt(rawMon.totalDonatedRobux, 0, 100_000_000),
		donationCount = cleanNonNegInt(rawMon.donationCount, 0, 100_000),
		subscriptionDailyClaimDayKey = cleanSafeString(rawMon.subscriptionDailyClaimDayKey, "", 16),
		purchaseHistory = hist,
	}
end

local function sanitizeWargaIdpels(rawMap: any): { [string]: { [string]: string } }
	local out: { [string]: { [string]: string } } = {}
	if typeof(rawMap) ~= "table" then
		return out
	end
	local wCount = 0
	for rawWarga, svcMap in pairs(rawMap) do
		if wCount >= 64 then
			break
		end
		if typeof(rawWarga) == "string" and typeof(svcMap) == "table" then
			local wKey = cleanSafeString(string.lower(rawWarga), "", 64)
			if wKey ~= "" then
				local cleanSvcs: { [string]: string } = {}
				local sCount = 0
				for rawSvc, rawVal in pairs(svcMap) do
					if sCount >= 14 then
						break
					end
					if typeof(rawSvc) == "string" and typeof(rawVal) == "string" then
						local prodId = IdpelFormat.canonicalProductId(rawSvc)
						local cleanVal = cleanSafeString(rawVal, "", 24)
						if prodId ~= "" and cleanVal ~= "" then
							cleanSvcs[prodId] = IdpelFormat.migrateIdpel(prodId, cleanVal, wKey, 1)
							sCount += 1
						end
					end
				end
				if sCount > 0 then
					out[wKey] = cleanSvcs
					wCount += 1
				end
			end
		end
	end
	return out
end

-- Migrasi lossless v1 -> v2 + sanitasi penuh terhadap NaN, infinity, angka negatif, dan data korup.
function DataTemplate.reconcile(saved: any): { [string]: any }
	local defaults = DataTemplate.createDefault()
	if typeof(saved) ~= "table" then
		return defaults
	end

	local prevVersion = if isFiniteNumber(saved.schemaVersion) then math.floor(saved.schemaVersion) else 1

	local tutorialsCompleted = cleanNonNegInt(saved.tutorialsCompleted, 0)
	local fallbackServed = if prevVersion < 2 and saved.totalCustomersServed == nil
		then tutorialsCompleted
		else 0

	local goldenReceipts = sanitizeBoolFlagMap(saved.goldenReceipts, 48)
	local customerpedia = sanitizeCustomerpedia(saved.customerpedia, goldenReceipts)

	local goldenCount = 0
	for _, isUnlocked in pairs(goldenReceipts) do
		if isUnlocked == true then
			goldenCount += 1
		end
	end

	local rawPending = if typeof(saved.pendingTrayCash) == "table" then saved.pendingTrayCash else {}
	local cleanPending = {
		["1"] = cleanNonNegInt(rawPending["1"] or rawPending[1], 0, 10_000_000),
		["2"] = cleanNonNegInt(rawPending["2"] or rawPending[2], 0, 10_000_000),
		["3"] = cleanNonNegInt(rawPending["3"] or rawPending[3], 0, 10_000_000),
	}

	local rawSettings = if typeof(saved.settings) == "table" then saved.settings else {}
	local cleanSettings = {
		musicMuted = rawSettings.musicMuted == true,
		sfxMuted = rawSettings.sfxMuted == true,
		lowGraphics = rawSettings.lowGraphics == true,
	}

	local cleanTotalServed = math.max(
		fallbackServed,
		cleanNonNegInt(saved.totalCustomersServed, fallbackServed)
	)
	local cleanRebirth = cleanNonNegInt(saved.rebirthCount, 0, 10_000)
	local isVeteranSave = cleanTotalServed > 0 or cleanRebirth > 0 or tutorialsCompleted > 0

	local cleanDeposit = if saved.depositBalance == nil
		then PPOBConfig.InitialDepositBalance
		else cleanNonNegInt(saved.depositBalance, PPOBConfig.InitialDepositBalance)

	local reconciled: { [string]: any } = {
		schemaVersion = DataTemplate.SCHEMA_VERSION,
		loketName = cleanSafeString(saved.loketName, "", 66),
		cash = cleanNonNegInt(saved.cash, 0),
		depositBalance = cleanDeposit,
		kasSetor = cleanNonNegInt(saved.kasSetor, 0),
		lifetimeCommission = cleanNonNegInt(saved.lifetimeCommission, 0),
		reputation = cleanNonNegInt(saved.reputation, 0),
		rebirthCount = cleanRebirth,
		tutorialsCompleted = tutorialsCompleted,
		totalCustomersServed = cleanTotalServed,
		offlineEarningsLast = cleanNonNegInt(saved.offlineEarningsLast, 0),
		permenUsedCount = cleanNonNegInt(saved.permenUsedCount, 0),
		restMode = false, -- selalu mulai BUKA saat sesi baru dimuat
		speedBoostCooldownUntil = 0,
		drawerStock = sanitizeDrawerStock(saved.drawerStock, defaults.drawerStock),
		upgrades = sanitizeUpgrades(saved.upgrades),
		adminFeeSettings = sanitizeAdminFeeSettings(saved.adminFeeSettings),
		dailyRecap = sanitizeDailyRecap(saved.dailyRecap),
		wargaIdpels = sanitizeWargaIdpels(saved.wargaIdpels),
		hasPhoneWA = saved.hasPhoneWA == true,
		nightState = sanitizeNightState(saved.nightState),
		learningState = sanitizeLearningState(saved.learningState),
		pendingTrayCash = cleanPending,
		boostExpiresAt = cleanNonNegInt(saved.boostExpiresAt, 0),
		dailyStreak = cleanNonNegInt(saved.dailyStreak, 0, 100_000),
		lastDailyClaimAt = cleanNonNegInt(saved.lastDailyClaimAt, 0),
		questDayKey = cleanSafeString(saved.questDayKey, "", 16),
		dailyQuests = sanitizeDailyQuests(saved.dailyQuests),
		storyQuestsClaimed = sanitizeBoolFlagMap(saved.storyQuestsClaimed, 64),
		redeemedCodes = sanitizeBoolFlagMap(saved.redeemedCodes, 128),
		processedReceipts = sanitizeReceiptHistory(saved.processedReceipts, saved.processedReceiptIds),
		processedReceiptIds = sanitizeReceiptHistory(saved.processedReceipts, saved.processedReceiptIds),
		customerpedia = customerpedia,
		goldenReceipts = goldenReceipts,
		goldenReceiptCount = goldenCount,
		lastLogoutAt = cleanNonNegInt(saved.lastLogoutAt, 0),
		settings = cleanSettings,
		storyProgress = sanitizeStoryProgress(saved.storyProgress, isVeteranSave),
		monetization = sanitizeMonetization(saved.monetization),
	}

	-- Sinkronkan in-place pada tabel `saved` agar pemegang referensi lama tetap konsisten
	table.clear(saved)
	for k, v in pairs(reconciled) do
		saved[k] = v
	end

	return saved
end

local function deepCloneSafe(val: any, depth: number): any
	if typeof(val) ~= "table" or depth > 8 then
		return val
	end
	local copy: { [any]: any } = {}
	for k, v in pairs(val) do
		copy[k] = deepCloneSafe(v, depth + 1)
	end
	return copy
end

-- Menghasilkan salinan baru yang bersih & aman di-serialize ke JSON DataStore (tanpa referensi bersama).
function DataTemplate.cloneForSave(data: any): { [string]: any }
	local copy = if typeof(data) == "table" then deepCloneSafe(data, 0) else {}
	return DataTemplate.reconcile(copy)
end

return DataTemplate
