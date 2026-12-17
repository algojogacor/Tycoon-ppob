--!strict
-- DataTemplate.luau
-- Template awal PlayerData Schema v2 & fungsi migrasi/sanitasi lossless v1 -> v2 (Server-only).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local DataTemplate = {}

DataTemplate.SCHEMA_VERSION = 2

local MAX_SAFE_INT = 9_000_000_000_000 -- batas wajar integer JSON/Luau
local MAX_DRAWER_NOTES_PER_DENOM = 10_000
local MAX_RECEIPT_HISTORY = 80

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

function DataTemplate.createDefault(): { [string]: any }
	return {
		schemaVersion = DataTemplate.SCHEMA_VERSION,
		loketName = "",
		cash = 0,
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

	local reconciled: { [string]: any } = {
		schemaVersion = DataTemplate.SCHEMA_VERSION,
		loketName = cleanSafeString(saved.loketName, "", 66),
		cash = cleanNonNegInt(saved.cash, 0),
		lifetimeCommission = cleanNonNegInt(saved.lifetimeCommission, 0),
		reputation = cleanNonNegInt(saved.reputation, 0),
		rebirthCount = cleanNonNegInt(saved.rebirthCount, 0, 10_000),
		tutorialsCompleted = tutorialsCompleted,
		totalCustomersServed = math.max(
			fallbackServed,
			cleanNonNegInt(saved.totalCustomersServed, fallbackServed)
		),
		offlineEarningsLast = cleanNonNegInt(saved.offlineEarningsLast, 0),
		permenUsedCount = cleanNonNegInt(saved.permenUsedCount, 0),
		restMode = false, -- selalu mulai BUKA saat sesi baru dimuat
		speedBoostCooldownUntil = 0,
		drawerStock = sanitizeDrawerStock(saved.drawerStock, defaults.drawerStock),
		upgrades = sanitizeUpgrades(saved.upgrades),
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
	}

	-- Sinkronkan in-place pada tabel `saved` agar pemegang referensi lama tetap konsisten
	table.clear(saved)
	for k, v in pairs(reconciled) do
		saved[k] = v
	end

	return saved
end

-- Menghasilkan salinan baru yang bersih & aman di-serialize ke JSON DataStore (tanpa referensi bersama).
function DataTemplate.cloneForSave(data: any): { [string]: any }
	local copy: { [string]: any } = {}
	if typeof(data) == "table" then
		for k, v in pairs(data) do
			if typeof(v) == "table" then
				local sub: { [any]: any } = {}
				for sk, sv in pairs(v) do
					if typeof(sv) == "table" then
						sub[sk] = table.clone(sv)
					else
						sub[sk] = sv
					end
				end
				copy[k] = sub
			else
				copy[k] = v
			end
		end
	end
	return DataTemplate.reconcile(copy)
end

return DataTemplate
