--!strict
-- AnalyticsService.luau
-- Wrapper terpusat server-authoritative dengan pcall aman ke Roblox AnalyticsService
-- (logOnboardingStep, logEconomy, logCustom) + ring buffer in-memory maks 200 entri untuk audit QA Studio.

local RbxAnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")

local IS_STUDIO = RunService:IsStudio()

local AnalyticsService = {}

export type AnalyticsEventRecord = {
	seq: number,
	timestamp: number,
	clock: number,
	category: "onboarding" | "economy" | "custom" | "funnel",
	eventName: string,
	userId: number,
	step: number?,
	funnelName: string?,
	funnelSessionId: string?,
	flowType: string?,
	currency: string?,
	amount: number?,
	endingBalance: number?,
	transactionType: string?,
	itemSku: string?,
	value: number?,
	fields: { [string]: any }?,
}

local MAX_RING_BUFFER = 200

-- Field ber-kardinalitas tinggi dilarang dikirim ke CustomField01..03 Roblox Analytics agar tidak terkena grup "Other"
local HIGH_CARDINALITY_KEYS: { [string]: boolean } = {
	userid = true,
	playerid = true,
	timestamp = true,
	guid = true,
	purchaseid = true,
	sessionid = true,
	customerid = true,
}

local initialized = false
local eventSeq = 0
local eventBuffer: { AnalyticsEventRecord } = {}
local loggedOnboardingByUser: { [number]: { [number]: boolean } } = {}

local function isFiniteNumber(v: any): boolean
	return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function resolveUserId(player: any): number
	if isRealPlayer(player) then
		return (player :: Player).UserId
	end
	if typeof(player) == "table" and isFiniteNumber(player.UserId) then
		return math.floor(player.UserId)
	end
	return 0
end

local function isSyntheticOwner(player: any): boolean
	if typeof(player) == "table" and player.IsSynthetic == true then
		return true
	end
	local uid = resolveUserId(player)
	return uid < -100
end

local function sanitizeRecordFields(rawFields: { [string]: any }?): { [string]: any }?
	if typeof(rawFields) ~= "table" then
		return nil
	end
	local clean: { [string]: any } = {}
	local count = 0
	for k, v in pairs(rawFields) do
		if count >= 12 then
			break
		end
		if typeof(k) == "string" and k ~= "" and #k <= 48 then
			local tv = typeof(v)
			if tv == "string" then
				clean[k] = string.sub(v, 1, 80)
				count += 1
			elseif tv == "boolean" then
				clean[k] = v
				count += 1
			elseif isFiniteNumber(v) then
				clean[k] = v
				count += 1
			end
		end
	end
	if count == 0 then
		return nil
	end
	return clean
end

local function buildRbxCustomFields(cleanFields: { [string]: any }?): { [any]: any }?
	if not cleanFields then
		return nil
	end
	local keys: { string } = {}
	for k in pairs(cleanFields) do
		if not HIGH_CARDINALITY_KEYS[string.lower(k)] then
			table.insert(keys, k)
		end
	end
	if #keys == 0 then
		return nil
	end
	table.sort(keys)

	local slotEnums = {
		Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
		Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
		Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
	}
	local out: { [any]: any } = {}
	for idx = 1, math.min(3, #keys) do
		local k = keys[idx]
		local val = tostring(cleanFields[k])
		local formatted = string.sub(k .. "=" .. val, 1, 64)
		out[slotEnums[idx]] = formatted
	end
	return out
end

local function pushToRingBuffer(entry: AnalyticsEventRecord)
	table.insert(eventBuffer, entry)
	while #eventBuffer > MAX_RING_BUFFER do
		table.remove(eventBuffer, 1)
	end
end

function AnalyticsService.init()
	if initialized then
		return
	end
	initialized = true
end

function AnalyticsService.logOnboardingStep(
	player: any,
	stepNumber: number,
	stepName: string,
	fields: { [string]: any }?
)
	if isSyntheticOwner(player) then
		return
	end
	if not isFiniteNumber(stepNumber) or typeof(stepName) ~= "string" or stepName == "" then
		return
	end
	local cleanStep = math.clamp(math.floor(stepNumber), 1, 100)
	local userId = resolveUserId(player)

	if userId ~= 0 then
		local bucket = loggedOnboardingByUser[userId]
		if not bucket then
			bucket = {}
			loggedOnboardingByUser[userId] = bucket
		end
		if bucket[cleanStep] == true then
			return
		end
		bucket[cleanStep] = true
	end

	local cleanFields = sanitizeRecordFields(fields)
	eventSeq += 1
	pushToRingBuffer({
		seq = eventSeq,
		timestamp = os.time(),
		clock = os.clock(),
		category = "onboarding",
		eventName = string.sub(stepName, 1, 64),
		userId = userId,
		step = cleanStep,
		fields = cleanFields,
	})

	if isRealPlayer(player) and not IS_STUDIO then
		local rbxPlayer = player :: Player
		local customFields = buildRbxCustomFields(cleanFields)
		local ok = pcall(function()
			if customFields then
				RbxAnalyticsService:LogOnboardingFunnelStepEvent(rbxPlayer, cleanStep, stepName, customFields)
			else
				RbxAnalyticsService:LogOnboardingFunnelStepEvent(rbxPlayer, cleanStep, stepName)
			end
		end)
		if not ok then
			warn("[ANALYTICS] LogOnboardingFunnelStepEvent gagal")
		end
	end
end

function AnalyticsService.logEconomy(
	player: any,
	flowType: "Source" | "Sink" | Enum.AnalyticsEconomyFlowType,
	currencyType: string,
	amount: number,
	endingBalance: number,
	transactionType: string,
	itemSku: string?,
	fields: { [string]: any }?
)
	if isSyntheticOwner(player) then
		return
	end
	if not isFiniteNumber(amount) or amount <= 0 then
		return
	end
	if typeof(currencyType) ~= "string" or currencyType == "" then
		return
	end
	if typeof(transactionType) ~= "string" or transactionType == "" then
		return
	end

	local rbxFlow: Enum.AnalyticsEconomyFlowType
	local flowLabel: string
	if flowType == Enum.AnalyticsEconomyFlowType.Sink or flowType == "Sink" then
		rbxFlow = Enum.AnalyticsEconomyFlowType.Sink
		flowLabel = "Sink"
	else
		rbxFlow = Enum.AnalyticsEconomyFlowType.Source
		flowLabel = "Source"
	end

	local cleanAmount = math.max(1, math.floor(amount))
	local cleanEnding = if isFiniteNumber(endingBalance) then math.max(0, math.floor(endingBalance)) else 0
	local cleanSku = if typeof(itemSku) == "string" and itemSku ~= "" then string.sub(itemSku, 1, 48) else nil
	local cleanFields = sanitizeRecordFields(fields)

	eventSeq += 1
	pushToRingBuffer({
		seq = eventSeq,
		timestamp = os.time(),
		clock = os.clock(),
		category = "economy",
		eventName = string.sub(transactionType, 1, 48),
		userId = resolveUserId(player),
		flowType = flowLabel,
		currency = string.sub(currencyType, 1, 24),
		amount = cleanAmount,
		endingBalance = cleanEnding,
		transactionType = string.sub(transactionType, 1, 48),
		itemSku = cleanSku,
		fields = cleanFields,
	})

	if isRealPlayer(player) and not IS_STUDIO then
		local rbxPlayer = player :: Player
		local customFields = buildRbxCustomFields(cleanFields)
		local ok = pcall(function()
			RbxAnalyticsService:LogEconomyEvent(
				rbxPlayer,
				rbxFlow,
				currencyType,
				cleanAmount,
				cleanEnding,
				transactionType,
				cleanSku or "",
				customFields
			)
		end)
		if not ok then
			warn("[ANALYTICS] LogEconomyEvent gagal")
		end
	end
end

function AnalyticsService.logCustom(
	player: any,
	eventName: string,
	value: number?,
	fields: { [string]: any }?
)
	if isSyntheticOwner(player) then
		return
	end
	if typeof(eventName) ~= "string" or eventName == "" then
		return
	end

	local cleanValue: number = if isFiniteNumber(value) then value :: number else 1
	local cleanFields = sanitizeRecordFields(fields)

	eventSeq += 1
	pushToRingBuffer({
		seq = eventSeq,
		timestamp = os.time(),
		clock = os.clock(),
		category = "custom",
		eventName = string.sub(eventName, 1, 64),
		userId = resolveUserId(player),
		value = cleanValue,
		fields = cleanFields,
	})

	if isRealPlayer(player) and not IS_STUDIO then
		local rbxPlayer = player :: Player
		local customFields = buildRbxCustomFields(cleanFields)
		local ok = pcall(function()
			if customFields then
				RbxAnalyticsService:LogCustomEvent(rbxPlayer, eventName, cleanValue, customFields)
			else
				RbxAnalyticsService:LogCustomEvent(rbxPlayer, eventName, cleanValue)
			end
		end)
		if not ok then
			warn("[ANALYTICS] LogCustomEvent gagal")
		end
	end
end

function AnalyticsService.logFunnelStep(
	player: any,
	funnelName: string,
	funnelSessionId: string?,
	stepNumber: number,
	stepName: string,
	fields: { [string]: any }?
)
	if isSyntheticOwner(player) then
		return
	end
	if typeof(funnelName) ~= "string" or funnelName == "" or typeof(stepName) ~= "string" or stepName == "" then
		return
	end
	if not isFiniteNumber(stepNumber) then
		return
	end
	local cleanStep = math.clamp(math.floor(stepNumber), 1, 100)
	local cleanSession = if typeof(funnelSessionId) == "string" and funnelSessionId ~= ""
		then string.sub(funnelSessionId, 1, 64)
		else nil
	local cleanFields = sanitizeRecordFields(fields)

	eventSeq += 1
	pushToRingBuffer({
		seq = eventSeq,
		timestamp = os.time(),
		clock = os.clock(),
		category = "funnel",
		eventName = string.sub(stepName, 1, 64),
		userId = resolveUserId(player),
		step = cleanStep,
		funnelName = string.sub(funnelName, 1, 48),
		funnelSessionId = cleanSession,
		fields = cleanFields,
	})

	if isRealPlayer(player) and not IS_STUDIO then
		local rbxPlayer = player :: Player
		local customFields = buildRbxCustomFields(cleanFields)
		local ok = pcall(function()
			if cleanSession then
				RbxAnalyticsService:LogFunnelStepEvent(rbxPlayer, funnelName, cleanSession, cleanStep, stepName, customFields)
			else
				RbxAnalyticsService:LogFunnelStepEvent(rbxPlayer, funnelName, "", cleanStep, stepName, customFields)
			end
		end)
		if not ok then
			warn("[ANALYTICS] LogFunnelStepEvent gagal")
		end
	end
end

function AnalyticsService.getRecentEventsForTest(): { AnalyticsEventRecord }
	local copy: { AnalyticsEventRecord } = {}
	for _, item in ipairs(eventBuffer) do
		local entryCopy = table.clone(item)
		if item.fields then
			entryCopy.fields = table.clone(item.fields)
		end
		table.insert(copy, entryCopy)
	end
	return copy
end

function AnalyticsService.clearEventsForTest()
	table.clear(eventBuffer)
	table.clear(loggedOnboardingByUser)
	eventSeq = 0
end

function AnalyticsService.cleanupPlayer(player: any)
	local uid = resolveUserId(player)
	if uid ~= 0 then
		loggedOnboardingByUser[uid] = nil
	end
end

return AnalyticsService
