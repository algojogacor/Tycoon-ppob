--!strict
-- EconomyService.luau
-- Sumber kebenaran server (Milestone 2) untuk:
-- 1. Saldo komisi Rupiah (`cash`), reputasi, nama loket (preset + filter TextService), dan pengaturan pemain.
-- 2. Pembelian seluruh 12 upgrade dengan validasi ketat (anti-NaN, maxLevel, prerequisite eksplisit).
-- 3. Accounting uang pecahan fisik `drawerStock` NYATA (DP kembalian terbatas, Permen Darurat Rp250/butir <= Rp2.000, QRIS).
-- 4. Penukaran uang pecahan di 4 `Workspace.Map.ExchangePoints` (validasi jarak Character <= 22 studs, konservasi nilai 1:1, biaya admin).
-- 5. Gaji periodik karyawan R15, nampan kas pegawai (`employeeTrayCash`), dan `syncState` dengan metadata dinamis M2.

local BadgeService = game:GetService("BadgeService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local EmployeesConfig = require(ReplicatedStorage.Shared.Config.EmployeesConfig)
local PPOBConfig = require(ReplicatedStorage.Shared.Config.PPOBConfig)
local QuestsConfig = require(ReplicatedStorage.Shared.Config.QuestsConfig)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local DataTemplate = require(script.Parent.DataTemplate)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local AnalyticsService = require(script.Parent.AnalyticsService)
local EventService = require(script.Parent.EventService)
local MonetizationService = require(script.Parent.MonetizationService)

local EconomyService = {}

EconomyService.PERMEN_UNIT_COST = DenominationsConfig.PermenFallback.CostPerCandyRupiah -- Rp250 / butir
EconomyService.PERMEN_MAX_SHORTFALL = DenominationsConfig.PermenFallback.MaxShortfallRupiah -- Rp2.000
EconomyService.PERMEN_COVER_PER_CANDY = DenominationsConfig.PermenFallback.RupiahCoveredPerCandy -- Rp500 / butir

-- Seluruh 12 upgrade dibuka di Milestone 2 (kompatibel untuk ShopModal 4-tab & UpgradeDrawer)
EconomyService.M2_ENABLED_UPGRADES = {
	sign_level = true,
	pc_level = true,
	printer_level = true,
	ac_level = true,
	seating_level = true,
	drawer_level = true,
	counter_unlock = true,
	plot_expand = true,
	hire_kasir = true,
	qris_unlock = true,
	router_backup = true,
	stabilizer_listrik = true,
}

EconomyService.M1_ENABLED_UPGRADES = EconomyService.M2_ENABLED_UPGRADES

EconomyService.LOKET_NAME_PRESETS = {
	"Loket Berkah",
	"Loket Amanah",
	"Loket Mandiri Jaya",
	"Kios Pulsa Rakyat",
	"Loket Sumber Rejeki",
	"PPOB Sahabat Warga",
}

local CUSTOM_NAME_COOLDOWN_SEC = if RunService:IsStudio() then 15 else 60
local PRESET_NAME_COOLDOWN_SEC = 0.5
local MAX_NOTES_PER_TX = 500
local MAX_DP_CHANGE_UNITS = 2500 -- hingga Rp2.500.000 dalam satuan ribuan

local OFFLINE_MIN_SEC = 300 -- minimal 5 menit offline
local OFFLINE_MAX_CAP_SEC = 14400 -- maksimal 4 jam (14.400 detik)
local OFFLINE_BASE_RATE_PER_MIN = 12000 -- menghasilkan Rp3.000/menit/kasir sebelum rebirthMultiplier
local MAX_LEADERSTAT_INT = 2_000_000_000

-- ID Badge draft (0 = belum dipublikasikan; awardBadgeSafe otomatis no-op tanpa error!)
EconomyService.BADGE_IDS = {
	first_receipt = 0,
	first_exchange = 0,
	go_qris = 0,
	cabang_ruko = 0,
	juragan_kampung = 0,
	serve_vip = 0,
}

local DEFAULT_SURGE_INFO: Types.SurgeInfo = {
	dayName = "Hari Biasa",
	title = "Info Warga: Tagihan listrik & pulsa warga kampung ramai lancar!",
	headline = "Info Warga: Tagihan listrik & pulsa warga kampung ramai lancar!",
	description = "Semua layanan loket PPOB berjalan normal hari ini.",
	serviceIds = { "token_listrik", "pulsa" },
	boostedService = "token_listrik",
	spawnMultiplier = 1.0,
	commissionMultiplier = 1.0,
	active = false,
}

local presetAllowlistMap: { [string]: string } = {}
for _, presetName in ipairs(EconomyService.LOKET_NAME_PRESETS) do
	presetAllowlistMap[string.lower(presetName)] = presetName
end

local playerStore: { [any]: Types.PlayerData } = {}
local playerDynamicMeta: { [any]: { [string]: any } } = {}
local globalWorldMeta: { [string]: any } = {
	dayTimeLabel = "Pagi Cerah (08:00)",
	surgeInfo = DEFAULT_SURGE_INFO,
}
local metaProviders: { (Player, number?) -> { [string]: any }? } = {}
local rebirthResetCallbacks: { (Player, number?, number) -> () } = {}
local goldenReceiptBonusProvider: ((Player) -> number)? = nil
local toastSentObservers: { (Player, string, string) -> () } = {}

local lastCustomNameAt: { [Player]: number } = {}
local lastPresetNameAt: { [Player]: number } = {}
local nameFilterInFlight: { [Player]: boolean } = {}
local exchangeCooldowns: { [Player]: { [string]: number } } = {}
local awardedBadgesSession: { [Player]: { [string]: boolean } } = {}

local validDenomMap: { [string]: number } = {}
local sortedDenomsDesc: { number } = {}
local sortedDenomUnitsDesc: { number } = {}

local remotesFolder: Folder? = nil

for _, val in ipairs(DenominationsConfig.Values) do
	validDenomMap[tostring(val)] = val
	table.insert(sortedDenomsDesc, val)
end
table.sort(sortedDenomsDesc, function(a, b)
	return a > b
end)
for _, denom in ipairs(sortedDenomsDesc) do
	table.insert(sortedDenomUnitsDesc, math.floor(denom / 1000))
end

local function isFiniteNumber(n: any): boolean
	return typeof(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function isFiniteWholeNumber(n: any): boolean
	return isFiniteNumber(n) and math.floor(n :: number) == (n :: number)
end

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function cloneDrawerStock(stock: Types.DrawerStock): Types.DrawerStock
	local copy: Types.DrawerStock = {}
	for _, denom in ipairs(DenominationsConfig.Values) do
		local key = tostring(denom)
		local raw = stock[key]
		copy[key] = if isFiniteNumber(raw) then math.max(0, math.floor(raw)) else 0
	end
	return copy
end

local function sumDrawerValue(stock: Types.DrawerStock): number
	local total = 0
	for _, denom in ipairs(DenominationsConfig.Values) do
		local qty = stock[tostring(denom)] or 0
		if isFiniteNumber(qty) and qty > 0 then
			total += denom * math.floor(qty)
		end
	end
	return total
end

-- Menjamin ke-12 key upgrade M2 selalu valid + menjaga sinkronisasi key legacy M1 dari DataTemplate.
local function normalizeUpgrades(rawUpgrades: any): Types.UpgradeLevels
	local src: { [string]: any } = if typeof(rawUpgrades) == "table" then rawUpgrades else {}

	local function readClamped(id: string, fallbackVal: number?): number
		local def = UpgradesConfig.getDefinition(id)
		local minLv = if def then def.minLevel else 0
		local maxLv = if def then def.maxLevel else 5
		local v = src[id]
		if not isFiniteNumber(v) and fallbackVal ~= nil then
			v = fallbackVal
		end
		if not isFiniteNumber(v) then
			v = minLv
		end
		return math.clamp(math.floor(v :: number), minLv, maxLv)
	end

	local legacyDrawer = if isFiniteNumber(src.cash_drawer_cap) then math.floor(src.cash_drawer_cap) else nil
	local legacyHire = if isFiniteNumber(src.employee_count) then math.floor(src.employee_count) else nil
	local legacyRouter = if isFiniteNumber(src.wifi_router) and (src.wifi_router :: number) >= 2 then 1 else nil

	local signLv = readClamped("sign_level")
	local pcLv = readClamped("pc_level")
	local printerLv = readClamped("printer_level")
	local acLv = readClamped("ac_level")
	local seatingLv = readClamped("seating_level")
	local drawerLv = readClamped("drawer_level", legacyDrawer)
	local counterLv = readClamped("counter_unlock")
	local expandLv = readClamped("plot_expand")
	local hireLv = readClamped("hire_kasir", legacyHire)
	local qrisLv = readClamped("qris_unlock")
	local routerLv = readClamped("router_backup", legacyRouter)
	local stabLv = readClamped("stabilizer_listrik")

	local normalized: Types.UpgradeLevels = {
		sign_level = signLv,
		pc_level = pcLv,
		printer_level = printerLv,
		ac_level = acLv,
		seating_level = seatingLv,
		drawer_level = drawerLv,
		counter_unlock = counterLv,
		plot_expand = expandLv,
		hire_kasir = hireLv,
		qris_unlock = qrisLv,
		router_backup = routerLv,
		stabilizer_listrik = stabLv,
		-- Alias kompatibilitas M1
		cash_drawer_cap = drawerLv,
		employee_count = hireLv,
		wifi_router = 1 + routerLv,
		employee_speed = 1 + hireLv,
	}

	-- Tulis balik ke tabel sumber bila memungkinkan agar referensi langsung juga konsisten
	if typeof(rawUpgrades) == "table" then
		for k, v in pairs(normalized :: { [string]: any }) do
			rawUpgrades[k] = v
		end
	end

	return normalized
end

local function cloneUpgrades(upgrades: Types.UpgradeLevels): { [string]: number }
	local norm = normalizeUpgrades(upgrades)
	local copy: { [string]: number } = {}
	for k, v in pairs(norm :: { [string]: any }) do
		if typeof(v) == "number" then
			copy[k] = v
		end
	end
	return copy
end

local function computePendingTrayTotal(pendingTrayCash: { [string]: number }?): number
	if typeof(pendingTrayCash) ~= "table" then
		return 0
	end
	local sum = 0
	for _, amount in pairs(pendingTrayCash) do
		if isFiniteNumber(amount) and amount > 0 then
			sum += math.floor(amount)
		end
	end
	return sum
end

local function normalizeSurgeInfo(rawSurge: any): Types.SurgeInfo
	if typeof(rawSurge) == "string" and rawSurge ~= "" then
		return {
			dayName = "Hari Ini",
			title = rawSurge,
			headline = rawSurge,
			description = rawSurge,
			serviceIds = {},
			spawnMultiplier = 1.0,
			commissionMultiplier = 1.0,
			active = true,
		}
	end
	if typeof(rawSurge) ~= "table" then
		return table.clone(DEFAULT_SURGE_INFO)
	end
	local title = if typeof(rawSurge.title) == "string" and rawSurge.title ~= ""
		then rawSurge.title
		elseif typeof(rawSurge.headline) == "string" and rawSurge.headline ~= "" then rawSurge.headline
		elseif typeof(rawSurge.text) == "string" and rawSurge.text ~= "" then rawSurge.text
		else DEFAULT_SURGE_INFO.title

	local headline = if typeof(rawSurge.headline) == "string" and rawSurge.headline ~= ""
		then rawSurge.headline
		else title
	local desc = if typeof(rawSurge.description) == "string" and rawSurge.description ~= ""
		then rawSurge.description
		else headline

	local out = table.clone(rawSurge)
	out.dayName = if typeof(rawSurge.dayName) == "string" then rawSurge.dayName else "Hari Ini"
	out.title = title
	out.headline = headline
	out.description = desc
	out.serviceIds = if typeof(rawSurge.serviceIds) == "table" then rawSurge.serviceIds else nil
	out.boostedService = if typeof(rawSurge.boostedService) == "string"
		then rawSurge.boostedService
		elseif typeof(rawSurge.serviceId) == "string" then rawSurge.serviceId
		else nil
	local resolvedSpawnMult = if isFiniteNumber(rawSurge.spawnMultiplier)
		then rawSurge.spawnMultiplier
		elseif isFiniteNumber(rawSurge.spawnMult) then rawSurge.spawnMult
		else 1.0
	local resolvedCommMult = if isFiniteNumber(rawSurge.commissionMultiplier)
		then rawSurge.commissionMultiplier
		elseif isFiniteNumber(rawSurge.commissionMult) then rawSurge.commissionMult
		elseif isFiniteNumber(rawSurge.multiplier) then rawSurge.multiplier
		else 1.0
	out.spawnMultiplier = resolvedSpawnMult
	out.spawnMult = resolvedSpawnMult
	out.commissionMultiplier = resolvedCommMult
	out.commissionMult = resolvedCommMult
	out.multiplier = resolvedCommMult
	out.active = if typeof(rawSurge.active) == "boolean" then rawSurge.active else true
	return (out :: any) :: Types.SurgeInfo
end

function EconomyService.nextRebirthCost(rebirthCount: number): number
	local count = if isFiniteNumber(rebirthCount) then math.max(0, math.floor(rebirthCount)) else 0
	return math.floor(1_000_000 * (2.25 ^ count))
end

EconomyService.getNextRebirthCost = EconomyService.nextRebirthCost

function EconomyService.getRebirthMultiplier(rebirthCount: number): number
	local count = if isFiniteNumber(rebirthCount) then math.max(0, math.floor(rebirthCount)) else 0
	return 1 + (count * 0.75) + (math.floor(count / 5) * 0.5)
end

function EconomyService.getRebirthTitle(rebirthCount: number): string
	local count = if isFiniteNumber(rebirthCount) then math.max(0, math.floor(rebirthCount)) else 0
	if count <= 0 then
		return "Juragan Pemula"
	elseif count == 1 then
		return "Juragan Kampung"
	elseif count == 2 then
		return "Juragan Kecamatan"
	elseif count <= 4 then
		return "Juragan Kota"
	elseif count <= 9 then
		return "Juragan Provinsi"
	end
	return "Juragan Nasional"
end

local function computeGoldenMultFromData(data: Types.PlayerData?): number
	if not data then
		return 1.0
	end
	local count = 0
	if typeof(data.goldenReceipts) == "table" then
		for archId, val in pairs(data.goldenReceipts) do
			if typeof(archId) == "string" and val == true then
				count += 1
			end
		end
	elseif isFiniteNumber(data.goldenReceiptCount) then
		count = math.max(0, math.floor(data.goldenReceiptCount :: number))
	end
	return 1.0 + math.min(
		QuestsConfig.GoldenReceiptMaxBonus,
		count * QuestsConfig.GoldenReceiptBonusPerUnlock
	)
end

function EconomyService.setGoldenReceiptBonusProvider(provider: (Player) -> number)
	if typeof(provider) == "function" then
		goldenReceiptBonusProvider = provider
	end
end

function EconomyService.getGoldenReceiptBonusMult(player: Player): number
	if goldenReceiptBonusProvider then
		local ok, val = pcall(goldenReceiptBonusProvider, player)
		if ok and isFiniteNumber(val) and val >= 1.0 then
			return val
		end
	end
	return computeGoldenMultFromData(playerStore[player])
end

function EconomyService.getActiveBoostMultiplier(player: any): (number, number)
	local data = playerStore[player]
	if not data then
		return 1.0, 0
	end
	local now = os.time()
	local exp = if isFiniteNumber(data.boostExpiresAt) then math.floor(data.boostExpiresAt) else 0
	if exp > now then
		return 1.5, (exp - now)
	end
	return 1.0, 0
end

function EconomyService.getPassCommissionMultiplier(_player: any): number
	-- Anti-P2W: x2_komisi permanen telah diganti Sertifikat Mitra Resmi (tarif_premium).
	return 1.0
end

function EconomyService.getEventTipMultiplier(): number
	return EventService.getTipMult()
end

function EconomyService.getEffectiveEmployeeCap(player: any): number
	local data = playerStore[player]
	if not data then
		return 0
	end
	normalizeUpgrades(data.upgrades)
	local unlockedTables = 0
	for cIdx = 1, 3 do
		if PlotService.isCounterUnlocked(data.upgrades, cIdx) then
			unlockedTables += 1
		end
	end
	if MonetizationService.hasPass(player, "extra_employee") then
		return math.clamp(unlockedTables, 1, 3)
	end
	return math.clamp(unlockedTables - 1, 0, 2)
end

function EconomyService.getEffectiveEmployeeCount(player: any): number
	local data = playerStore[player]
	if not data then
		return 0
	end
	normalizeUpgrades(data.upgrades)
	local hired = math.clamp(
		math.max(data.upgrades.hire_kasir or 0, data.upgrades.employee_count or 0),
		0,
		EmployeesConfig.MaxEmployees
	)
	local bonus = if MonetizationService.hasPass(player, "extra_employee") then 1 else 0
	local cap = EconomyService.getEffectiveEmployeeCap(player)
	return math.clamp(math.min(hired + bonus, cap), 0, 3)
end

-- Wrapper aman pcall BadgeService (jika ID badge <= 0 tidak pernah memanggil backend atau error).
function EconomyService.awardBadgeSafe(player: any, badgeKey: string): boolean
	if not isRealPlayer(player) or typeof(badgeKey) ~= "string" or not player.Parent then
		return false
	end
	local badgeMap = EconomyService.BADGE_IDS :: { [string]: number }
	local badgeId = badgeMap[badgeKey]
	if not isFiniteWholeNumber(badgeId) or badgeId <= 0 then
		return false
	end

	local sessionCache = awardedBadgesSession[player]
	if not sessionCache then
		sessionCache = {}
		awardedBadgesSession[player] = sessionCache
	end
	if sessionCache[badgeKey] then
		return true
	end

	local hasOk, alreadyHas = pcall(function()
		return BadgeService:UserHasBadgeAsync(player.UserId, badgeId)
	end)
	if hasOk and alreadyHas == true then
		sessionCache[badgeKey] = true
		return true
	end

	local awardOk, awarded = pcall(function()
		return BadgeService:AwardBadge(player.UserId, badgeId)
	end)
	if awardOk and awarded == true then
		sessionCache[badgeKey] = true
		return true
	end
	return false
end

function EconomyService.refreshLeaderstats(player: any)
	if not isRealPlayer(player) then
		return
	end
	local data = playerStore[player]
	if not data or not player.Parent then
		return
	end

	local ls = player:FindFirstChild("leaderstats")
	local folder: Folder
	if ls and ls:IsA("Folder") then
		folder = ls
	else
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
	end

	local komisiInst = folder:FindFirstChild("Komisi")
	local komisiVal: IntValue
	if komisiInst and komisiInst:IsA("IntValue") then
		komisiVal = komisiInst
	else
		if komisiInst then
			komisiInst:Destroy()
		end
		komisiVal = Instance.new("IntValue")
		komisiVal.Name = "Komisi"
		komisiVal.Parent = folder
	end

	local rebirthInst = folder:FindFirstChild("Rebirth")
	local rebirthVal: IntValue
	if rebirthInst and rebirthInst:IsA("IntValue") then
		rebirthVal = rebirthInst
	else
		if rebirthInst then
			rebirthInst:Destroy()
		end
		rebirthVal = Instance.new("IntValue")
		rebirthVal.Name = "Rebirth"
		rebirthVal.Parent = folder
	end

	local cleanCash = if isFiniteNumber(data.cash) then math.clamp(math.floor(data.cash), 0, MAX_LEADERSTAT_INT) else 0
	local cleanRebirth = if isFiniteNumber(data.rebirthCount)
		then math.clamp(math.floor(data.rebirthCount), 0, MAX_LEADERSTAT_INT)
		else 0
	komisiVal.Value = cleanCash
	rebirthVal.Value = cleanRebirth
end

-- Menghitung Offline Earnings (aktif bila memiliki >= 1 kasir pegawai & offline >= 300 dtk, capped 14.400 dtk / 4 jam).
function EconomyService.computeOfflineEarnings(data: Types.PlayerData, rawOfflineSec: number): Types.OfflineEarningsInfo
	normalizeUpgrades(data.upgrades)
	local empCount = math.clamp(
		math.max(data.upgrades.hire_kasir or 0, data.upgrades.employee_count or 0),
		0,
		EmployeesConfig.MaxEmployees
	)
	local rebirthMult = EconomyService.getRebirthMultiplier(data.rebirthCount)
	local cleanRawSec = if isFiniteNumber(rawOfflineSec) then math.max(0, math.floor(rawOfflineSec)) else 0

	if empCount < 1 or cleanRawSec < OFFLINE_MIN_SEC then
		return {
			amount = 0,
			offlineSeconds = cleanRawSec,
			cappedSeconds = 0,
			employeeCount = empCount,
			rebirthMultiplier = rebirthMult,
			timestamp = os.time(),
		}
	end

	local cappedSec = math.min(OFFLINE_MAX_CAP_SEC, cleanRawSec)
	local offlineMinutes = cappedSec / 60.0
	local goldenMult = computeGoldenMultFromData(data)
	local expandTier = UpgradesConfig.plot_expand.tiers[data.upgrades.plot_expand] or UpgradesConfig.plot_expand.tiers[0]
	local branchMult = expandTier.commissionMult or 1.0

	local amount = math.max(
		1000,
		math.floor(empCount * OFFLINE_BASE_RATE_PER_MIN * offlineMinutes * 0.25 * branchMult * rebirthMult * goldenMult)
	)

	return {
		amount = amount,
		offlineSeconds = cleanRawSec,
		cappedSeconds = cappedSec,
		employeeCount = empCount,
		rebirthMultiplier = rebirthMult,
		timestamp = os.time(),
	}
end

-- QA Helper untuk menyimulasikan pemberian Offline Earnings secara deterministik.
function EconomyService.applyOfflineEarningsForTest(player: Player, simulatedOfflineSec: number): Types.OfflineEarningsInfo?
	local data = playerStore[player]
	if not data then
		return nil
	end
	local info = EconomyService.computeOfflineEarnings(data, simulatedOfflineSec)
	if info.amount > 0 then
		data.cash += info.amount
		data.lifetimeCommission += info.amount
		data.offlineEarningsLast = info.amount
	end
	EconomyService.setPlayerMeta(player, { offlineEarningsInfo = info })
	EconomyService.refreshLeaderstats(player)
	return info
end

function EconomyService.onRebirthReset(callback: (Player, number?, number) -> ())
	if typeof(callback) == "function" then
		table.insert(rebirthResetCallbacks, callback)
	end
end

-- Rebirth Simpan QoL (v1.1): mempertahankan QRIS, Laci Kas, Nama Loket, Reputasi, Customerpedia, Struk Emas, Streak, Kode Promo, & Pengaturan.
function EconomyService.handleRebirth(player: Player): (boolean, string?, number?)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain belum siap.", nil
	end
	normalizeUpgrades(data.upgrades)

	local currentRebirth = math.max(0, math.floor(data.rebirthCount or 0))
	local cost = EconomyService.nextRebirthCost(currentRebirth)
	if not isFiniteNumber(data.cash) or data.cash < cost then
		local deficit = math.max(1, cost - (if isFiniteNumber(data.cash) then math.floor(data.cash) else 0))
		return false, string.format(
			"Saldo komisi belum cukup untuk Rebirth! Butuh %s lagi.",
			FormatUtil.formatRupiah(deficit)
		), nil
	end

	-- Simpan level QoL yang dipertahankan lintas Rebirth (Revisi v1.1)
	local keptQrisLv = math.clamp(math.floor(data.upgrades.qris_unlock or 0), 0, 1)
	local keptDrawerLv = math.clamp(
		math.floor(data.upgrades.drawer_level or data.upgrades.cash_drawer_cap or 1),
		1,
		3
	)

	local nextRebirth = currentRebirth + 1
	local spentCashOnRebirth = math.max(1, math.floor(data.cash))
	data.rebirthCount = nextRebirth
	data.cash = 0
	data.depositBalance = PPOBConfig.InitialDepositBalance
	data.kasSetor = 0
	data.dailyRecap = DataTemplate.createDefaultDailyRecap("Hari_1") :: Types.DailyRecapData
	if typeof(data.nightState) == "table" then
		data.nightState.tiredLevel = 0
		data.nightState.rollingDoorClosed = false
	end
	-- Pertahankan QoL Fase 3 lintas Rebirth: adminFeeSettings & hasPhoneWA tetap utuh!
	data.pendingTrayCash = {
		["1"] = 0,
		["2"] = 0,
		["3"] = 0,
	}

	data.upgrades = normalizeUpgrades({
		sign_level = 0,
		pc_level = 1,
		printer_level = 1,
		ac_level = 0,
		seating_level = 0,
		drawer_level = keptDrawerLv,
		cash_drawer_cap = keptDrawerLv,
		counter_unlock = 1,
		plot_expand = 0,
		hire_kasir = 0,
		employee_count = 0,
		employee_speed = 1,
		qris_unlock = keptQrisLv,
		router_backup = 0,
		wifi_router = 1,
		stabilizer_listrik = 0,
	})

	-- Refill drawerStock ke StarterFloat (+50% lembar jika rebirthCount >= 2), dibatasi kapasitas laci
	local floatMult = if nextRebirth >= 2 then 1.5 else 1.0
	local drawerTier = UpgradesConfig.drawer_level.tiers[keptDrawerLv] or UpgradesConfig.drawer_level.tiers[1]
	local capMult = drawerTier.capMult or 1.0
	local nextStock: Types.DrawerStock = {}
	for _, denomVal in ipairs(DenominationsConfig.Values) do
		local key = tostring(denomVal)
		local baseFloat = DenominationsConfig.StarterFloat[key] or 0
		local maxCap = math.floor((DenominationsConfig.BaseMaxPerDenom[key] or 40) * capMult)
		nextStock[key] = math.clamp(math.floor(baseFloat * floatMult), 0, math.max(baseFloat, maxCap))
	end
	data.drawerStock = nextStock

	EconomyService.setPlayerMeta(player, {
		employeeTrayCash = 0,
		pendingTrayCash = { ["1"] = 0, ["2"] = 0, ["3"] = 0 },
		activeEmployees = 0,
	})
	EconomyService.refreshLeaderstats(player)
	EconomyService.awardBadgeSafe(player, "juragan_kampung")

	if nextRebirth == 1 then
		AnalyticsService.logOnboardingStep(player, 9, "FirstRebirth", {
			rebirthCount = nextRebirth,
		})
	end
	AnalyticsService.logEconomy(
		player,
		"Sink",
		"Rupiah",
		spentCashOnRebirth,
		0,
		"RebirthReset",
		"rebirth_" .. tostring(nextRebirth),
		{ rebirthCount = nextRebirth }
	)
	AnalyticsService.logCustom(player, "progression_rebirth", nextRebirth, {
		rebirthCount = nextRebirth,
	})

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	for _, cb in ipairs(rebirthResetCallbacks) do
		local ok, cbErr = pcall(cb, player, plotIndex, nextRebirth)
		if not ok then
			warn("[EconomyService] onRebirthReset callback gagal: " .. tostring(cbErr))
		end
	end

	local newTitle = EconomyService.getRebirthTitle(nextRebirth)
	return true, string.format(
		"Buka cabang baru berhasil! Gelar barumu di kampung: %s.",
		newTitle
	), nextRebirth
end

function EconomyService.init(remotes: Folder)
	remotesFolder = remotes
	AnalyticsService.init()
	DataService.init()
	EventService.init(remotes)
	MonetizationService.init(remotes)
end

function EconomyService.initPlayer(player: Player): Types.PlayerData
	DataService.init()
	local loadedData, _isFirstLoad = DataService.loadPlayer(player)
	local data = DataTemplate.reconcile(loadedData) :: Types.PlayerData
	data.upgrades = normalizeUpgrades(data.upgrades)
	data.drawerStock = cloneDrawerStock(data.drawerStock)
	data.permenUsedCount = if isFiniteNumber(data.permenUsedCount) then math.max(0, math.floor(data.permenUsedCount :: number)) else 0
	data.restMode = false
	data.speedBoostCooldownUntil = 0
	if typeof(data.pendingTrayCash) ~= "table" then
		data.pendingTrayCash = { ["1"] = 0, ["2"] = 0, ["3"] = 0 }
	end

	-- Hitung Offline Earnings satu kali saat sesi dimuat lalu perbarui lastLogoutAt agar tidak bisa diklaim ganda
	local now = os.time()
	local prevLogoutAt = if isFiniteNumber(data.lastLogoutAt) then math.floor(data.lastLogoutAt) else 0
	local rawOfflineSec = if prevLogoutAt > 0 and now > prevLogoutAt then (now - prevLogoutAt) else 0
	data.lastLogoutAt = now

	local offlineInfo = EconomyService.computeOfflineEarnings(data, rawOfflineSec)
	if offlineInfo.amount > 0 then
		data.cash += offlineInfo.amount
		data.lifetimeCommission += offlineInfo.amount
		data.offlineEarningsLast = offlineInfo.amount
	end

	playerStore[player] = data
	playerDynamicMeta[player] = {
		offlineEarningsInfo = offlineInfo,
	}
	DataService.bindPlayerData(player, data)
	MonetizationService.initPlayer(player)
	EconomyService.refreshLeaderstats(player)
	EconomyService.syncLearningAttributes(player)

	if offlineInfo.amount > 0 then
		task.spawn(function()
			pcall(DataService.savePlayer, player, false)
		end)
	end

	return data
end

function EconomyService.cleanupPlayer(player: Player)
	local data = playerStore[player]
	if data then
		DataService.bindPlayerData(player, data)
	end
	DataService.releasePlayer(player)

	playerStore[player] = nil
	playerDynamicMeta[player] = nil
	MonetizationService.cleanupPlayer(player)
	AnalyticsService.cleanupPlayer(player)
	lastCustomNameAt[player] = nil
	lastPresetNameAt[player] = nil
	nameFilterInFlight[player] = nil
	exchangeCooldowns[player] = nil
	awardedBadgesSession[player] = nil
end

-- Helper uji stres 6-plot: membuat PlayerData valid di memori untuk pemilik sintetis tanpa menyentuh DataStore.
function EconomyService.initSyntheticPlayer(syntheticOwner: any, opts: { [string]: any }?): Types.PlayerData
	local rawDefault = DataTemplate.createDefault()
	local data = DataTemplate.reconcile(rawDefault) :: Types.PlayerData

	local plotIndex = if typeof(syntheticOwner) == "table" and isFiniteNumber(syntheticOwner.PlotIndex)
		then math.floor(syntheticOwner.PlotIndex)
		else 2
	local presetLevel = ((plotIndex - 1) % 2) + 1 -- variasikan cabang Lv.1 & Lv.2 antar plot sintetis
	local counterLv = presetLevel + 1 -- 2 atau 3 meja terbuka
	local hireLv = presetLevel -- 1 atau 2 kasir aktif

	local customOpts: { [string]: any } = if typeof(opts) == "table" then opts else {}
	local customUpg: { [string]: any } = if typeof(customOpts.upgrades) == "table" then customOpts.upgrades else {}

	data.upgrades = normalizeUpgrades({
		sign_level = customUpg.sign_level or math.clamp(1 + presetLevel, 1, 4),
		pc_level = customUpg.pc_level or math.clamp(2 + presetLevel, 1, 5),
		printer_level = customUpg.printer_level or math.clamp(2 + presetLevel, 1, 5),
		ac_level = customUpg.ac_level or math.clamp(presetLevel, 0, 3),
		seating_level = customUpg.seating_level or math.clamp(presetLevel, 0, 3),
		drawer_level = customUpg.drawer_level or 2,
		counter_unlock = customUpg.counter_unlock or counterLv,
		plot_expand = customUpg.plot_expand or presetLevel,
		hire_kasir = customUpg.hire_kasir or hireLv,
		qris_unlock = if customUpg.qris_unlock ~= nil then customUpg.qris_unlock else 1,
		router_backup = customUpg.router_backup or (plotIndex % 2),
		stabilizer_listrik = customUpg.stabilizer_listrik or ((plotIndex + 1) % 2),
	})

	local presetNames = EconomyService.LOKET_NAME_PRESETS
	local defaultName = presetNames[((plotIndex - 1) % #presetNames) + 1] or ("Loket Warga " .. tostring(plotIndex))
	data.loketName = if typeof(customOpts.loketName) == "string" and customOpts.loketName ~= ""
		then customOpts.loketName
		else defaultName
	data.cash = if isFiniteNumber(customOpts.cash) then math.max(0, math.floor(customOpts.cash)) else 150000
	data.lifetimeCommission = data.cash
	data.reputation = if isFiniteNumber(customOpts.reputation) then math.max(0, math.floor(customOpts.reputation)) else 35
	data.tutorialsCompleted = if isFiniteNumber(customOpts.tutorialsCompleted)
		then math.max(0, math.floor(customOpts.tutorialsCompleted))
		else 6
	data.totalCustomersServed = data.tutorialsCompleted
	data.drawerStock = cloneDrawerStock(DataTemplate.createStarterFloat(1.5))

	playerStore[syntheticOwner] = data
	playerDynamicMeta[syntheticOwner] = {}
	MonetizationService.initPlayer(syntheticOwner)
	return data
end

function EconomyService.cleanupSyntheticPlayer(syntheticOwner: any)
	if syntheticOwner == nil then
		return
	end
	playerStore[syntheticOwner] = nil
	playerDynamicMeta[syntheticOwner] = nil
	MonetizationService.cleanupPlayer(syntheticOwner)
end

function EconomyService.getPlayerData(player: any): Types.PlayerData?
	local data = playerStore[player]
	if data then
		normalizeUpgrades(data.upgrades)
	end
	return data
end

-- Mendaftarkan provider metadata dinamis lintas service (opsional untuk WorldCycle/Disruption/Employee/PlotService)
function EconomyService.registerMetaProvider(provider: (Player, number?) -> { [string]: any }?)
	if typeof(provider) == "function" then
		table.insert(metaProviders, provider)
	end
end

-- Memperbarui metadata dunia global (mis. `dayTimeLabel` & `surgeInfo` dari WorldCycleService)
function EconomyService.setWorldMeta(partialMeta: { [string]: any })
	if typeof(partialMeta) ~= "table" then
		return
	end
	for k, v in pairs(partialMeta) do
		globalWorldMeta[k] = v
	end
end

-- Memperbarui metadata spesifik pemain secara sticky tanpa langsung memicu FireClient
function EconomyService.setPlayerMeta(player: any, partialMeta: { [string]: any })
	if typeof(partialMeta) ~= "table" then
		return
	end
	local bucket = playerDynamicMeta[player]
	if not bucket then
		bucket = {}
		playerDynamicMeta[player] = bucket
	end
	for k, v in pairs(partialMeta) do
		bucket[k] = v
	end
	local data = playerStore[player]
	if data then
		if typeof(partialMeta.restMode) == "boolean" then
			data.restMode = partialMeta.restMode
		end
		if isFiniteNumber(partialMeta.speedBoostCooldownUntil) then
			data.speedBoostCooldownUntil = partialMeta.speedBoostCooldownUntil
		end
	end
end

function EconomyService.syncState(player: any, plotIndex: number?, extraMeta: { [string]: any }?)
	if not isRealPlayer(player) then
		return
	end
	local data = playerStore[player]
	if not data or not remotesFolder then
		return
	end
	local stateSync = remotesFolder:FindFirstChild("StateSync")
	if not stateSync or not stateSync:IsA("RemoteEvent") then
		return
	end

	local resolvedPlotIndex = if plotIndex ~= nil then plotIndex else PlotService.getPlayerPlotIndex(player)
	local gangName = if resolvedPlotIndex then PlotService.getPlotGangName(resolvedPlotIndex) else nil

	if typeof(extraMeta) == "table" then
		EconomyService.setPlayerMeta(player, extraMeta)
	end

	local mergedMeta: { [string]: any } = {}
	for k, v in pairs(globalWorldMeta) do
		mergedMeta[k] = v
	end
	for _, provider in ipairs(metaProviders) do
		local ok, provided = pcall(provider, player, resolvedPlotIndex)
		if ok and typeof(provided) == "table" then
			for k, v in pairs(provided) do
				mergedMeta[k] = v
			end
		end
	end
	local cached = playerDynamicMeta[player]
	if cached then
		for k, v in pairs(cached) do
			mergedMeta[k] = v
		end
	end
	if typeof(extraMeta) == "table" then
		for k, v in pairs(extraMeta) do
			mergedMeta[k] = v
		end
	end

	-- Resolusi restMode: cek extraMeta/cache -> atribut Plot -> PlayerData
	local resolvedRestMode = false
	if typeof(mergedMeta.restMode) == "boolean" then
		resolvedRestMode = mergedMeta.restMode
	elseif resolvedPlotIndex then
		local plotModel = PlotService.getPlotModel(resolvedPlotIndex)
		local attrRest = if plotModel then plotModel:GetAttribute("RestMode") else nil
		if typeof(attrRest) == "boolean" then
			resolvedRestMode = attrRest
		elseif typeof(data.restMode) == "boolean" then
			resolvedRestMode = data.restMode
		end
	elseif typeof(data.restMode) == "boolean" then
		resolvedRestMode = data.restMode
	end
	data.restMode = resolvedRestMode

	-- Resolusi employeeTrayCash: pastikan selalu number >= 0 (kompatibel dengan `employeeTrayCash > 0` di HUD!)
	local resolvedTrayCash = computePendingTrayTotal(data.pendingTrayCash)
	local rawMetaTray = mergedMeta.employeeTrayCash
	if isFiniteNumber(rawMetaTray) then
		resolvedTrayCash = math.max(0, math.floor(rawMetaTray))
	elseif typeof(rawMetaTray) == "table" then
		resolvedTrayCash = computePendingTrayTotal(rawMetaTray)
	end

	local resolvedPendingMap: { [string]: number } = {
		["1"] = math.max(0, math.floor((data.pendingTrayCash and data.pendingTrayCash["1"]) or 0)),
		["2"] = math.max(0, math.floor((data.pendingTrayCash and data.pendingTrayCash["2"]) or 0)),
		["3"] = math.max(0, math.floor((data.pendingTrayCash and data.pendingTrayCash["3"]) or 0)),
	}
	if typeof(rawMetaTray) == "table" then
		for k, v in pairs(rawMetaTray) do
			if isFiniteNumber(v) then
				resolvedPendingMap[tostring(k)] = math.max(0, math.floor(v))
			end
		end
	end

	local resolvedDayLabel = if typeof(mergedMeta.dayTimeLabel) == "string" and mergedMeta.dayTimeLabel ~= ""
		then mergedMeta.dayTimeLabel
		else "Pagi Cerah (08:00)"

	local resolvedDisruptions: { [string]: any } = {}
	if typeof(mergedMeta.disruptions) == "table" then
		for k, v in pairs(mergedMeta.disruptions) do
			resolvedDisruptions[k] = v
		end
	end

	local fallbackSpeedCooldown = data.speedBoostCooldownUntil or 0
	local resolvedSpeedCooldown = if isFiniteNumber(mergedMeta.speedBoostCooldownUntil)
		then mergedMeta.speedBoostCooldownUntil :: number
		else fallbackSpeedCooldown

	local resolvedPermenCount = if isFiniteNumber(mergedMeta.permenUsedCount)
		then math.max(0, math.floor(mergedMeta.permenUsedCount))
		else math.max(0, math.floor(data.permenUsedCount or 0))

	local rebirthCount = math.max(0, math.floor(data.rebirthCount or 0))
	local rebirthMultiplier = EconomyService.getRebirthMultiplier(rebirthCount)
	local rebirthTitle = EconomyService.getRebirthTitle(rebirthCount)
	local nextRebirthCost = EconomyService.nextRebirthCost(rebirthCount)
	local goldenReceiptBonusMult = if isFiniteNumber(mergedMeta.goldenReceiptBonusMult)
		then (mergedMeta.goldenReceiptBonusMult :: number)
		else EconomyService.getGoldenReceiptBonusMult(player)
	local _, activeBoostRemSec = EconomyService.getActiveBoostMultiplier(player)

	local nowUnix = os.time()
	local lastDaily = if isFiniteNumber(data.lastDailyClaimAt) then math.max(0, math.floor(data.lastDailyClaimAt)) else 0
	local fallbackCanClaimDaily = (lastDaily <= 0) or ((nowUnix - lastDaily) >= QuestsConfig.DailyCooldownSec)
	local fallbackDailyRem = if fallbackCanClaimDaily then 0 else math.max(0, QuestsConfig.DailyCooldownSec - (nowUnix - lastDaily))

	local resolvedDailyStreak = if isFiniteNumber(mergedMeta.dailyStreak)
		then math.max(0, math.floor(mergedMeta.dailyStreak))
		else math.max(0, math.floor(data.dailyStreak or 0))
	local resolvedCanClaimDaily = if typeof(mergedMeta.canClaimDaily) == "boolean"
		then mergedMeta.canClaimDaily
		else fallbackCanClaimDaily
	local resolvedDailyRemSec = if isFiniteNumber(mergedMeta.dailyCooldownRemainingSec)
		then math.max(0, math.floor(mergedMeta.dailyCooldownRemainingSec))
		else fallbackDailyRem
	local resolvedQuestDayKey = if typeof(mergedMeta.questDayKey) == "string" and mergedMeta.questDayKey ~= ""
		then mergedMeta.questDayKey
		elseif typeof(data.questDayKey) == "string" and data.questDayKey ~= "" then data.questDayKey
		else QuestsConfig.getUtcDayKey(nowUnix)
	local resolvedDailyQuests = if typeof(mergedMeta.dailyQuests) == "table"
		then mergedMeta.dailyQuests
		elseif typeof(data.dailyQuests) == "table" then data.dailyQuests
		else {}
	local resolvedStoryClaimed = if typeof(mergedMeta.storyQuestsClaimed) == "table"
		then mergedMeta.storyQuestsClaimed
		elseif typeof(data.storyQuestsClaimed) == "table" then table.clone(data.storyQuestsClaimed)
		else {}
	local resolvedRedeemed = if typeof(mergedMeta.redeemedCodes) == "table"
		then mergedMeta.redeemedCodes
		elseif typeof(data.redeemedCodes) == "table" then table.clone(data.redeemedCodes)
		else {}
	local resolvedCustomerpedia = if typeof(mergedMeta.customerpedia) == "table"
		then mergedMeta.customerpedia
		elseif typeof(data.customerpedia) == "table" then table.clone(data.customerpedia)
		else {}
	local resolvedGoldenReceipts = if typeof(mergedMeta.goldenReceipts) == "table"
		then mergedMeta.goldenReceipts
		elseif typeof(data.goldenReceipts) == "table" then table.clone(data.goldenReceipts)
		else {}
	local resolvedGoldenCount = if isFiniteNumber(mergedMeta.goldenReceiptCount)
		then math.max(0, math.floor(mergedMeta.goldenReceiptCount))
		else math.max(0, math.floor(data.goldenReceiptCount or 0))
	local resolvedTotalServed = if isFiniteNumber(mergedMeta.totalCustomersServed)
		then math.max(0, math.floor(mergedMeta.totalCustomersServed))
		else math.max(0, math.floor(data.totalCustomersServed or data.tutorialsCompleted or 0))
	local resolvedOfflineInfo = if typeof(mergedMeta.offlineEarningsInfo) == "table"
		then mergedMeta.offlineEarningsInfo
		else {
			amount = 0,
			offlineSeconds = 0,
			cappedSeconds = 0,
			employeeCount = data.upgrades.hire_kasir or 0,
			rebirthMultiplier = rebirthMultiplier,
			timestamp = nowUnix,
		}

	local resolvedOwnedPasses = if typeof(mergedMeta.ownedPasses) == "table"
		then mergedMeta.ownedPasses
		else MonetizationService.getOwnedPasses(player)
	local resolvedBoostRemSec = if isFiniteNumber(mergedMeta.boostRemainingSec)
		then math.max(0, math.floor(mergedMeta.boostRemainingSec))
		else activeBoostRemSec
	local resolvedActiveEvent = if mergedMeta.activeEvent ~= nil
		then mergedMeta.activeEvent
		else EventService.getActiveEvent()

	local resolvedDepositBalance = EconomyService.getDepositBalance(player)
	local resolvedKasSetor = EconomyService.getKasSetor(player)
	local resolvedAdminFees = EconomyService.getAdminFeeSettings(player)
	local resolvedDailyRecap = EconomyService.getDailyRecap(player)
	local resolvedNightState = EconomyService.getNightState(player)
	local resolvedLearningState = EconomyService.getLearningState(player)

	EconomyService.refreshLeaderstats(player)
	EconomyService.syncLearningAttributes(player)

	stateSync:FireClient(player :: Player, {
		loketName = data.loketName,
		gangName = gangName,
		cash = data.cash,
		depositBalance = resolvedDepositBalance,
		kasSetor = resolvedKasSetor,
		maxDepositable = resolvedKasSetor + math.max(0, math.floor(data.cash or 0)),
		adminFeeSettings = resolvedAdminFees,
		dailyRecap = resolvedDailyRecap,
		hasPhoneWA = data.hasPhoneWA == true,
		nightState = resolvedNightState,
		learningState = resolvedLearningState,
		lifetimeCommission = data.lifetimeCommission,
		reputation = data.reputation,
		rebirthCount = rebirthCount,
		rebirthMultiplier = rebirthMultiplier,
		rebirthTitle = rebirthTitle,
		nextRebirthCost = nextRebirthCost,
		tutorialsCompleted = data.tutorialsCompleted,
		totalCustomersServed = resolvedTotalServed,
		drawerStock = cloneDrawerStock(data.drawerStock),
		upgrades = cloneUpgrades(data.upgrades),
		settings = {
			musicMuted = data.settings.musicMuted,
			sfxMuted = data.settings.sfxMuted,
			lowGraphics = data.settings.lowGraphics,
		},
		plotIndex = resolvedPlotIndex,
		m1EnabledUpgrades = EconomyService.M2_ENABLED_UPGRADES,
		m2EnabledUpgrades = EconomyService.M2_ENABLED_UPGRADES,
		enabledUpgrades = EconomyService.M2_ENABLED_UPGRADES,
		dayTimeLabel = resolvedDayLabel,
		clockTime = if isFiniteNumber(mergedMeta.clockTime) then mergedMeta.clockTime else nil,
		surgeInfo = normalizeSurgeInfo(mergedMeta.surgeInfo),
		disruptions = resolvedDisruptions,
		employeeTrayCash = resolvedTrayCash,
		pendingTrayCash = resolvedPendingMap,
		activeEmployees = if isFiniteNumber(mergedMeta.activeEmployees)
			then math.max(0, math.floor(mergedMeta.activeEmployees))
			else EconomyService.getEffectiveEmployeeCount(player),
		maxActiveEmployees = EconomyService.getEffectiveEmployeeCap(player),
		restMode = resolvedRestMode,
		speedBoostCooldownUntil = resolvedSpeedCooldown,
		permenUsedCount = resolvedPermenCount,
		-- Kontrak Milestone 3 + v1.1 Retention untuk `m3-ui`
		dailyStreak = resolvedDailyStreak,
		canClaimDaily = resolvedCanClaimDaily,
		dailyCooldownRemainingSec = resolvedDailyRemSec,
		questDayKey = resolvedQuestDayKey,
		dailyQuests = resolvedDailyQuests,
		storyQuestsClaimed = resolvedStoryClaimed,
		redeemedCodes = resolvedRedeemed,
		customerpedia = resolvedCustomerpedia,
		goldenReceipts = resolvedGoldenReceipts,
		goldenReceiptCount = resolvedGoldenCount,
		goldenReceiptBonusMult = goldenReceiptBonusMult,
		offlineEarningsInfo = resolvedOfflineInfo,
		boostExpiresAt = data.boostExpiresAt or 0,
		activeBoostRemainingSec = resolvedBoostRemSec,
		-- Kontrak Milestone 4 (Monetization & Seasonal Event)
		ownedPasses = resolvedOwnedPasses,
		boostRemainingSec = resolvedBoostRemSec,
		activeEvent = resolvedActiveEvent,
		coffeeBuffExpiresAt = if typeof((data :: any).monetization) == "table" then (tonumber((data :: any).monetization.coffeeBuffExpiresAt) or 0) else 0,
		coffeeBuffRemainingSec = if typeof((data :: any).monetization) == "table"
			then math.max(0, math.floor((tonumber((data :: any).monetization.coffeeBuffExpiresAt) or 0) - os.time()))
			else 0,
		bankSkipCoupons = if typeof((data :: any).monetization) == "table" then math.floor(tonumber((data :: any).monetization.bankSkipCoupons) or 0) else 0,
		kopiInventory = if typeof((data :: any).monetization) == "table" then math.floor(tonumber((data :: any).monetization.kopiInventory) or 0) else 0,
		vipInviteTokens = if typeof((data :: any).monetization) == "table" then math.floor(tonumber((data :: any).monetization.vipInviteTokens) or 0) else 0,
		totalDonatedRobux = if typeof((data :: any).monetization) == "table" then math.floor(tonumber((data :: any).monetization.totalDonatedRobux) or 0) else 0,
	})
end

function EconomyService.onToastSent(cb: (Player, string, string) -> ())
	table.insert(toastSentObservers, cb)
end

function EconomyService.sendToast(player: any, level: "info" | "warn" | "error" | "success", text: string)
	if not isRealPlayer(player) or not remotesFolder then
		return
	end
	local toastRemote = remotesFolder:FindFirstChild("NotificationToast")
	if toastRemote and toastRemote:IsA("RemoteEvent") then
		toastRemote:FireClient(player :: Player, {
			level = level,
			text = text,
		})
	end
	for _, obs in ipairs(toastSentObservers) do
		pcall(obs, player :: Player, level, text)
	end
end

-- Memecah nominal Rupiah menjadi pecahan uang kertas nyata (opsional dibatasi pecahan <= maxDenomAllowed).
function EconomyService.decomposeAmountToNotes(amount: number, maxDenomAllowed: number?): Types.DrawerStock
	local notes: Types.DrawerStock = {}
	if not isFiniteNumber(amount) or amount <= 0 then
		return notes
	end
	local cap = if isFiniteNumber(maxDenomAllowed) then (maxDenomAllowed :: number) else math.huge
	local remaining = math.max(0, math.floor(amount))
	for _, denom in ipairs(sortedDenomsDesc) do
		if denom <= cap then
			local count = math.floor(remaining / denom)
			if count > 0 then
				notes[tostring(denom)] = count
				remaining -= count * denom
			end
		end
	end
	return notes
end

-- Bounded Coin-Change DP dalam satuan Rp1.000:
-- Mengembalikan array jangkauan `0..maxUnits` beserta rekonstruksi lembar uang yang dipakai tanpa melebihi stok laci.
local function runBoundedChangeDP(
	stock: Types.DrawerStock,
	maxUnits: number
): ({ [number]: boolean }, { [number]: number }, { [number]: number })
	local reachable: { [number]: boolean } = { [0] = true }
	local prevUnit: { [number]: number } = {}
	local usedDenomUnit: { [number]: number } = {}

	if maxUnits <= 0 then
		return reachable, prevUnit, usedDenomUnit
	end

	for idx, denom in ipairs(sortedDenomsDesc) do
		local dUnit = sortedDenomUnitsDesc[idx]
		if dUnit <= maxUnits then
			local rawAvail = stock[tostring(denom)]
			local avail = if isFiniteNumber(rawAvail) then math.max(0, math.floor(rawAvail)) else 0
			local maxNeededCopies = math.min(avail, math.floor(maxUnits / dUnit))
			for _ = 1, maxNeededCopies do
				for u = maxUnits, dUnit, -1 do
					if not reachable[u] and reachable[u - dUnit] then
						reachable[u] = true
						prevUnit[u] = u - dUnit
						usedDenomUnit[u] = dUnit
					end
				end
			end
		end
	end

	return reachable, prevUnit, usedDenomUnit
end

local function reconstructPlanFromDP(
	targetUnit: number,
	prevUnit: { [number]: number },
	usedDenomUnit: { [number]: number }
): Types.DrawerStock
	local plan: Types.DrawerStock = {}
	local cur = targetUnit
	local guard = 0
	while cur > 0 and guard < 3000 do
		guard += 1
		local dUnit = usedDenomUnit[cur]
		local pUnit = prevUnit[cur]
		if not dUnit or pUnit == nil then
			break
		end
		local key = tostring(dUnit * 1000)
		plan[key] = (plan[key] or 0) + 1
		cur = pUnit
	end
	return plan
end

-- Mengecek & menyusun kombinasi pecahan di `stock` yang membentuk tepat `targetChange` (Greedy fast-path + Bounded DP).
function EconomyService.suggestChange(stock: Types.DrawerStock, targetChange: number): Types.DrawerStock?
	if typeof(stock) ~= "table" or not isFiniteNumber(targetChange) then
		return nil
	end
	if targetChange == 0 then
		return {}
	end
	if targetChange < 0 or targetChange % 1000 ~= 0 then
		return nil
	end

	-- 1. Fast-path greedy
	local remaining = targetChange
	local greedyPlan: Types.DrawerStock = {}
	for _, denom in ipairs(sortedDenomsDesc) do
		if remaining <= 0 then
			break
		end
		local key = tostring(denom)
		local rawAvail = stock[key]
		local avail = if isFiniteNumber(rawAvail) then math.max(0, math.floor(rawAvail)) else 0
		if avail > 0 and denom <= remaining then
			local useCount = math.min(avail, math.floor(remaining / denom))
			if useCount > 0 then
				greedyPlan[key] = useCount
				remaining -= useCount * denom
			end
		end
	end
	if remaining == 0 then
		return greedyPlan
	end

	-- 2. Bounded Coin-Change DP (menangani kasus seperti kembalian 6k dengan stok {5k=1, 2k=3, 1k=0}!)
	local targetUnits = math.floor(targetChange / 1000)
	if targetUnits > MAX_DP_CHANGE_UNITS then
		return nil
	end
	local reachable, prevUnit, usedDenomUnit = runBoundedChangeDP(stock, targetUnits)
	if reachable[targetUnits] then
		return reconstructPlanFromDP(targetUnits, prevUnit, usedDenomUnit)
	end

	return nil
end

function EconomyService.canMakeExactChange(drawerStock: Types.DrawerStock, changeAmount: number): boolean
	return EconomyService.suggestChange(drawerStock, changeAmount) ~= nil
end

-- Alias kompatibilitas M1
EconomyService.canMakeChange = EconomyService.canMakeExactChange

-- Merencanakan pembayaran kembalian darurat dengan Permen (hanya valid bila terdapat kombinasi uang laci
-- yang menyisakan kekurangan `1 <= sisa <= Rp2.000`).
function EconomyService.planPermenFallback(
	drawerStock: Types.DrawerStock,
	changeAmount: number
): (boolean, Types.DrawerStock?, number, number)
	if typeof(drawerStock) ~= "table" or not isFiniteNumber(changeAmount) then
		return false, nil, 0, 0
	end
	local cleanChange = math.floor(changeAmount)
	if cleanChange <= 0 then
		return false, nil, 0, 0
	end

	local maxCashFloor = math.max(0, cleanChange - EconomyService.PERMEN_MAX_SHORTFALL)
	local ceilingUnits = math.min(MAX_DP_CHANGE_UNITS, math.floor((cleanChange - 1) / 1000))

	if ceilingUnits < 0 then
		-- changeAmount < 1000 (mis. Rp500) -> 0 uang kertas + seluruhnya permen
		local permenCount = math.max(1, math.ceil(cleanChange / EconomyService.PERMEN_COVER_PER_CANDY))
		return true, {}, cleanChange, permenCount
	end

	local reachable, prevUnit, usedDenomUnit = runBoundedChangeDP(drawerStock, ceilingUnits)
	local minUnit = math.ceil(maxCashFloor / 1000)

	for u = ceilingUnits, minUnit, -1 do
		if reachable[u] then
			local cashCovered = u * 1000
			local shortfall = cleanChange - cashCovered
			if shortfall > 0 and shortfall <= EconomyService.PERMEN_MAX_SHORTFALL then
				local plan = reconstructPlanFromDP(u, prevUnit, usedDenomUnit)
				local permenCount = math.max(1, math.ceil(shortfall / EconomyService.PERMEN_COVER_PER_CANDY))
				return true, plan, shortfall, permenCount
			end
		end
	end

	return false, nil, 0, 0
end

-- Mengecek apakah laci kas memenuhi syarat penyelamat `Permen Darurat` (sisa kekurangan kembalian <= Rp2.000).
function EconomyService.hasEnoughForPermenFallback(
	drawerStock: Types.DrawerStock,
	changeAmount: number
): (boolean, number, number, Types.DrawerStock?)
	local ok, plan, shortfall, permenCount = EconomyService.planPermenFallback(drawerStock, changeAmount)
	if not ok then
		return false, 0, 0, nil
	end
	return true, shortfall, permenCount, plan
end

local function sanitizeNotesMap(rawNotes: any, allowZeroOrNil: boolean): (boolean, Types.DrawerStock?, number, string?)
	if rawNotes == nil and allowZeroOrNil then
		return true, {}, 0, nil
	end
	if isFiniteNumber(rawNotes) then
		local amt = math.floor(rawNotes :: number)
		if amt < 0 or amt % 1000 ~= 0 then
			return false, nil, 0, "Nominal uang tunai harus kelipatan Rp1.000 yang valid."
		end
		return true, EconomyService.decomposeAmountToNotes(amt), amt, nil
	end
	if typeof(rawNotes) ~= "table" then
		return false, nil, 0, "Format pecahan uang tidak valid."
	end

	local clean: Types.DrawerStock = {}
	local totalRupiah = 0
	local keyCount = 0

	for rawKey, rawQty in pairs(rawNotes) do
		keyCount += 1
		if keyCount > 16 then
			return false, nil, 0, "Terlalu banyak entri pecahan."
		end
		local strKey = if typeof(rawKey) == "number" and isFiniteWholeNumber(rawKey)
			then tostring(rawKey)
			elseif typeof(rawKey) == "string" then rawKey
			else nil
		if not strKey then
			return false, nil, 0, "Kunci pecahan uang tidak valid."
		end
		local denomVal = validDenomMap[strKey]
		if not denomVal then
			return false, nil, 0, "Pecahan uang tidak dikenali."
		end
		if not isFiniteWholeNumber(rawQty) then
			return false, nil, 0, "Jumlah lembar pecahan harus bilangan bulat."
		end
		local qty = rawQty :: number
		if qty < 0 or qty > MAX_NOTES_PER_TX then
			return false, nil, 0, "Jumlah lembar pecahan di luar batas wajar."
		end
		if qty > 0 then
			clean[strKey] = (clean[strKey] or 0) + qty
			totalRupiah += denomVal * qty
		end
	end

	return true, clean, totalRupiah, nil
end

-- Accounting nyata `drawerStock`: menambahkan `tenderedNotes` dari pelanggan dan mengurangi `changeNotes` dari laci kasir.
-- Menolak transaksi apabila stok laci tidak memiliki cukup lembar untuk `changeNotes` yang diminta.
function EconomyService.applyCustomerCashPayment(
	player: Player,
	tenderedNotes: any,
	changeNotes: any,
	allowPermenFallback: boolean?
): (boolean, string?, number)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan.", 0
	end

	local okTender, cleanTender, _tenderTotal, tenderErr = sanitizeNotesMap(tenderedNotes, true)
	if not okTender or not cleanTender then
		return false, tenderErr or "Uang bayaran pelanggan tidak valid.", 0
	end

	local resolvedChangePlan: Types.DrawerStock
	local permenCountUsed = 0

	if isFiniteNumber(changeNotes) then
		local targetChange = math.floor(changeNotes :: number)
		if targetChange < 0 then
			return false, "Nominal kembalian tidak valid.", 0
		elseif targetChange == 0 then
			resolvedChangePlan = {}
		else
			local exactPlan = EconomyService.suggestChange(data.drawerStock, targetChange)
			if exactPlan then
				resolvedChangePlan = exactPlan
			elseif allowPermenFallback == true then
				local fbOk, fbPlan, _shortfall, fbPermen = EconomyService.planPermenFallback(data.drawerStock, targetChange)
				if not fbOk or not fbPlan then
					return false, "Pecahan kecil di laci kurang (sisa kekurangan melebihi batas Permen Darurat Rp2.000).", 0
				end
				resolvedChangePlan = fbPlan
				permenCountUsed = fbPermen
			else
				return false, "Stok pecahan kembalian di laci tidak cukup! Tukar uang dulu atau pakai opsi penyelamat.", 0
			end
		end
	else
		local okChange, cleanChange, _changeTotal, changeErr = sanitizeNotesMap(changeNotes, true)
		if not okChange or not cleanChange then
			return false, changeErr or "Pecahan kembalian tidak valid.", 0
		end
		resolvedChangePlan = cleanChange
	end

	-- Cek ketersediaan setiap lembar kembalian terhadap drawerStock saat ini SEBELUM mutasi
	for denomKey, qty in pairs(resolvedChangePlan) do
		if qty > 0 then
			local available = data.drawerStock[denomKey] or 0
			if qty > available then
				local denomVal = validDenomMap[denomKey] or 1000
				return false, string.format(
					"Stok pecahan %s di laci kurang (tersedia %d lembar).",
					FormatUtil.formatRupiah(denomVal),
					available
				), 0
			end
		end
	end

	-- Commit atomik: kurangi changeNotes yang keluar dari laci, lalu tambahkan tenderedNotes dari pelanggan
	for denomKey, qty in pairs(resolvedChangePlan) do
		if qty > 0 then
			data.drawerStock[denomKey] = math.max(0, (data.drawerStock[denomKey] or 0) - qty)
		end
	end
	for denomKey, qty in pairs(cleanTender) do
		if qty > 0 then
			data.drawerStock[denomKey] = (data.drawerStock[denomKey] or 0) + qty
		end
	end

	return true, nil, permenCountUsed
end

-- Helper praktis untuk menyelesaikan pembayaran tunai dengan Permen Darurat secara atomik.
function EconomyService.applyPermenFallbackPayment(
	player: Player,
	tenderedNotes: any,
	expectedChange: number
): (boolean, string?, number, number)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan.", 0, 0
	end
	local fbOk, fbPlan, shortfall, permenCount = EconomyService.planPermenFallback(data.drawerStock, expectedChange)
	if not fbOk or not fbPlan then
		return false, "Permen Darurat hanya bisa menutup kekurangan kembalian maksimal Rp2.000!", 0, 0
	end
	local payOk, payErr = EconomyService.applyCustomerCashPayment(player, tenderedNotes, fbPlan, false)
	if not payOk then
		return false, payErr, 0, 0
	end
	return true, nil, permenCount, shortfall
end

-- Validasi 100% di server atas pecahan kembalian yang dipilih pemain di PaymentModal (M1 & M2 compatible)
function EconomyService.validateAndApplyCashChange(
	player: Player,
	paidAmount: number,
	selectedNotes: any,
	expectedChange: number
): (boolean, string?)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan."
	end
	if not isFiniteWholeNumber(paidAmount) or paidAmount < 0 then
		return false, "Nominal pembayaran pelanggan tidak valid."
	end
	if not isFiniteWholeNumber(expectedChange) or expectedChange < 0 then
		return false, "Nominal kembalian target tidak valid."
	end

	local okChange, sanitized, totalSelected, sanitizeErr = sanitizeNotesMap(selectedNotes, false)
	if not okChange or not sanitized then
		return false, sanitizeErr or "Format pecahan kembalian tidak valid."
	end

	for denomKey, qty in pairs(sanitized) do
		if qty > 0 then
			local available = data.drawerStock[denomKey] or 0
			if qty > available then
				local denomVal = validDenomMap[denomKey] or 1000
				return false, string.format(
					"Stok pecahan %s di laci kurang (tersedia %d lembar).",
					FormatUtil.formatRupiah(denomVal),
					available
				)
			end
		end
	end

	if totalSelected ~= expectedChange then
		if expectedChange == 0 then
			return false, "Uang pelanggan sudah pas! Tidak perlu memberi kembalian."
		end
		return false, string.format(
			"Kembalian belum pas! Seharusnya %s, yang dipilih %s.",
			FormatUtil.formatRupiah(expectedChange),
			FormatUtil.formatRupiah(totalSelected)
		)
	end

	local receivedNotes = EconomyService.decomposeAmountToNotes(paidAmount)
	local applyOk, applyErr = EconomyService.applyCustomerCashPayment(player, receivedNotes, sanitized, false)
	return applyOk, applyErr
end

export type RewardBreakdown = {
	commission: number,
	tip: number,
	manualBonus: number,
	permenCount: number?,
	permenCost: number?,
	totalCashEarned: number,
	reputationGain: number,
}

export type PayoutResult = {
	commission: number,
	tip: number,
	permenCount: number,
	permenCost: number,
	totalCashEarned: number,
	netCash: number,
	reputationDelta: number,
	newCash: number,
	newReputation: number,
}

-- Memberikan payout transaksi server-authoritative (komisi, tip, perubahan reputasi, potongan modal permen Rp250/butir).
function EconomyService.grantTransactionPayout(
	player: Player,
	commission: number,
	tip: number,
	repDelta: number,
	permenCount: number?
): (PayoutResult?, number)
	local data = playerStore[player]
	if not data then
		return nil, 0
	end

	local safeCommission = if isFiniteNumber(commission) then math.floor(commission) else 0
	local safeTip = if isFiniteNumber(tip) then math.max(0, math.floor(tip)) else 0
	local safeRepDelta = if isFiniteNumber(repDelta) then math.floor(repDelta) else 0
	local safePermen = if isFiniteNumber(permenCount) and (permenCount :: number) > 0
		then math.min(20, math.floor(permenCount :: number))
		else 0

	local permenCost = safePermen * EconomyService.PERMEN_UNIT_COST
	local netCash = safeCommission + safeTip - permenCost

	data.cash = math.max(0, data.cash + netCash)
	if netCash > 0 then
		data.lifetimeCommission += netCash
	end
	if safeCommission > 0 then
		data.tutorialsCompleted += 1
	end
	if safePermen > 0 then
		data.permenUsedCount = (data.permenUsedCount or 0) + safePermen
	end
	data.reputation = math.max(0, data.reputation + safeRepDelta)
	EconomyService.refreshLeaderstats(player)

	return {
		commission = safeCommission,
		tip = safeTip,
		permenCount = safePermen,
		permenCost = permenCost,
		totalCashEarned = netCash,
		netCash = netCash,
		reputationDelta = safeRepDelta,
		newCash = data.cash,
		newReputation = data.reputation,
	}, netCash
end

-- Menghitung & memberikan reward penuh dari objek TransactionOrder (kompatibel penuh dengan M1 & M2).
function EconomyService.awardTransactionReward(
	player: Player,
	order: Types.TransactionOrder,
	patienceRatio: number,
	archetypeTipMult: number,
	usedManualIdpel: boolean,
	billCountMatched: boolean,
	permenCount: number?,
	extraTipMult: number?
): RewardBreakdown
	local data = playerStore[player] :: Types.PlayerData
	normalizeUpgrades(data.upgrades)

	local expandTier = UpgradesConfig.plot_expand.tiers[data.upgrades.plot_expand] or UpgradesConfig.plot_expand.tiers[0]
	local acTier = UpgradesConfig.ac_level.tiers[data.upgrades.ac_level] or UpgradesConfig.ac_level.tiers[0]

	local branchMult = expandTier.commissionMult or 1.0
	local rebirthMult = EconomyService.getRebirthMultiplier(data.rebirthCount)
	local goldenMult = EconomyService.getGoldenReceiptBonusMult(player)
	local boostMult, _ = EconomyService.getActiveBoostMultiplier(player)
	local passKomisiMult = EconomyService.getPassCommissionMultiplier(player)
	local eventCommMult = EventService.getCommissionMult()
	local eventTipMult = EventService.getTipMult()

	local rawBaseCommission = if isFiniteNumber(order.baseCommission) then math.max(0, order.baseCommission) else 0
	local svcCfg = TransactionsConfig.Services[order.serviceId]
	local unscaledBase = if svcCfg then (svcCfg.commissionPerUnit * math.max(1, order.billCount or 1)) else rawBaseCommission
	local vipCommMult = CustomersConfig.VIPCommissionMult or 3.0
	-- Hindari penggandaan 3x ganda bila order.baseCommission dari CustomerService sudah mencakup 3x VIP
	local effectiveBaseComm = if order.isVIP and rawBaseCommission < math.floor(unscaledBase * 2.5)
		then math.floor(rawBaseCommission * vipCommMult)
		else rawBaseCommission

	local finalCommission = math.floor(
		effectiveBaseComm * branchMult * rebirthMult * goldenMult * boostMult * passKomisiMult * eventCommMult
	)

	local safeRatio = if isFiniteNumber(patienceRatio) then math.clamp(patienceRatio, 0, 1) else 0.5
	local satisfactionFactor = 0.1 + (safeRatio * 0.25)
	if billCountMatched then
		satisfactionFactor += 0.05
	end
	local safeArchTip = if isFiniteNumber(archetypeTipMult) then math.max(0, archetypeTipMult) else 1.0
	local safeExtraTip = if isFiniteNumber(extraTipMult) and (extraTipMult :: number) > 0
		then (extraTipMult :: number)
		else 1.0
	-- Jika safeArchTip untuk VIP belum menyertakan 2.5x, terapkan VIPTipMult = 2.5
	local vipTipMult = if order.isVIP and safeArchTip < 2.0 then (CustomersConfig.VIPTipMult or 2.5) else 1.0

	local tip = math.floor(
		effectiveBaseComm
			* satisfactionFactor
			* safeArchTip
			* (acTier.tipMult or 1.0)
			* vipTipMult
			* safeExtraTip
			* eventTipMult
			* rebirthMult
	)

	local manualBonus = if usedManualIdpel then 500 else 0

	local repGain = 2
	if safeRatio >= 0.5 then
		repGain += 1
	end
	if billCountMatched and order.billCount >= 2 then
		repGain += 1
	end
	if order.isVIP then
		repGain += 2
	end

	local payout, _net = EconomyService.grantTransactionPayout(
		player,
		finalCommission + manualBonus,
		tip,
		repGain,
		permenCount or order.permenCount
	)
	local permenUsed = if payout then payout.permenCount else 0
	local permenCost = if payout then payout.permenCost else 0
	local netEarned = if payout then payout.totalCashEarned else (finalCommission + tip + manualBonus)

	return {
		commission = finalCommission,
		tip = tip,
		manualBonus = manualBonus,
		permenCount = permenUsed,
		permenCost = permenCost,
		totalCashEarned = netEarned,
		reputationGain = repGain,
	}
end

-- Memotong gaji periodik pegawai R15 secara aman (tidak pernah membuat saldo minus).
function EconomyService.deductEmployeeWage(player: any, amount: number): (boolean, number)
	local data = playerStore[player]
	if not data then
		return false, 0
	end
	if not isFiniteNumber(amount) then
		return false, 0
	end
	local wage = math.floor(amount)
	if wage <= 0 then
		return true, 0
	end
	if data.cash < wage then
		return false, 0
	end
	data.cash -= wage
	EconomyService.refreshLeaderstats(player)
	return true, wage
end

-- Menambah uang hasil kerja pegawai R15 ke nampan kas counter (`Counter_2` / `Counter_3`) hingga batas MaxTrayCashPerCounter.
function EconomyService.addEmployeeTrayCash(player: any, counterIndex: number, amount: number): (number, boolean)
	local data = playerStore[player]
	if not data or not isFiniteWholeNumber(counterIndex) or not isFiniteNumber(amount) then
		return 0, false
	end
	local addAmt = math.max(0, math.floor(amount))
	if addAmt == 0 then
		return 0, false
	end
	if typeof(data.pendingTrayCash) ~= "table" then
		data.pendingTrayCash = { ["1"] = 0, ["2"] = 0, ["3"] = 0 }
	end
	local key = tostring(counterIndex)
	local current = math.max(0, math.floor(data.pendingTrayCash[key] or 0))
	local cap = EmployeesConfig.MaxTrayCashPerCounter
	local nextVal = math.min(cap, current + addAmt)
	local added = math.max(0, nextVal - current)
	data.pendingTrayCash[key] = nextVal

	local totalTray = computePendingTrayTotal(data.pendingTrayCash)
	EconomyService.setPlayerMeta(player, { employeeTrayCash = totalTray })
	return added, nextVal >= cap
end

-- Mengambil uang dari nampan kas pegawai (`counterIndex` tertentu atau seluruh nampan jika `nil`) ke `data.cash`.
function EconomyService.collectEmployeeTrayCash(player: any, counterIndex: number?): (number, string?)
	local data = playerStore[player]
	if not data then
		return 0, "Data pemain tidak ditemukan."
	end
	if typeof(data.pendingTrayCash) ~= "table" then
		data.pendingTrayCash = { ["1"] = 0, ["2"] = 0, ["3"] = 0 }
		return 0, "Belum ada komisi pegawai di nampan."
	end

	local collected = 0
	if counterIndex ~= nil then
		if not isFiniteWholeNumber(counterIndex) then
			return 0, "Nomor loket tidak valid."
		end
		local key = tostring(counterIndex)
		local amt = math.max(0, math.floor(data.pendingTrayCash[key] or 0))
		data.pendingTrayCash[key] = 0
		collected = amt
	else
		for key, rawAmt in pairs(data.pendingTrayCash) do
			local amt = if isFiniteNumber(rawAmt) then math.max(0, math.floor(rawAmt)) else 0
			collected += amt
			data.pendingTrayCash[key] = 0
		end
	end

	if collected <= 0 then
		return 0, "Nampan komisi pegawai masih kosong."
	end

	data.cash += collected
	data.lifetimeCommission += collected
	local remainingTotal = computePendingTrayTotal(data.pendingTrayCash)
	EconomyService.setPlayerMeta(player, { employeeTrayCash = remainingTotal })
	EconomyService.refreshLeaderstats(player)
	return collected, nil
end

function EconomyService.penalizeAngryLeave(player: any)
	local data = playerStore[player]
	if not data then
		return
	end
	data.reputation = math.max(0, data.reputation - 1)
end

-- Validasi jarak server-authoritative terhadap `Workspace.Map.ExchangePoints[pointId]` (<= 22 studs!).
local function validatePlayerDistanceToExchangePoint(
	player: Player,
	pointId: string,
	pointCfg: DenominationsConfig.ExchangePointConfig
): (boolean, string?)
	local character = player.Character
	if not character then
		return false, "Karakter belum siap."
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return false, "Karakter tidak aktif."
	end

	local hrpPos = hrp.Position
	if not isFiniteNumber(hrpPos.X) or not isFiniteNumber(hrpPos.Y) or not isFiniteNumber(hrpPos.Z) then
		return false, "Posisi karakter tidak valid."
	end

	local maxRadius = pointCfg.radius or DenominationsConfig.ValidationRadiusStuds or 22
	local mapFolder = Workspace:FindFirstChild("Map")
	local exFolder = mapFolder and mapFolder:FindFirstChild("ExchangePoints")
	local pointInst = exFolder and exFolder:FindFirstChild(pointId)

	local bestDist = math.huge
	if pointInst then
		local promptPart = pointInst:FindFirstChild("PromptPart", true)
		if promptPart and promptPart:IsA("BasePart") then
			bestDist = math.min(bestDist, (hrpPos - promptPart.Position).Magnitude)
		end
		local npcAnchor = pointInst:FindFirstChild("NPCAnchor", true)
		if npcAnchor and npcAnchor:IsA("BasePart") then
			bestDist = math.min(bestDist, (hrpPos - npcAnchor.Position).Magnitude)
		end
		if pointInst:IsA("Model") then
			bestDist = math.min(bestDist, (hrpPos - pointInst:GetPivot().Position).Magnitude)
		elseif pointInst:IsA("BasePart") then
			bestDist = math.min(bestDist, (hrpPos - pointInst.Position).Magnitude)
		end
	end

	-- Di Bank Kampung Harapan, izinkan juga berdiri di depan Teller 1 / Teller 2 di dalam gedung bank
	if pointId == "pos_bank_lokal" then
		local envFolder = mapFolder and mapFolder:FindFirstChild("Environment")
		local hidupFolder = envFolder and envFolder:FindFirstChild("HidupkanBangunan")
		local interiorBank = hidupFolder and hidupFolder:FindFirstChild("Interior_BankKampung")
		if interiorBank then
			for _, nodeName in ipairs({ "TopTeller_2", "MejaTeller_2", "TopTeller_1", "MejaTeller_1" }) do
				local node = interiorBank:FindFirstChild(nodeName, true)
				if node and node:IsA("BasePart") then
					bestDist = math.min(bestDist, (hrpPos - node.Position).Magnitude)
				elseif node and node:IsA("Model") then
					bestDist = math.min(bestDist, (hrpPos - node:GetPivot().Position).Magnitude)
				end
			end
		end
	end

	-- Fallback ke koordinat kontrak jika instance belum dimuat di mode tes terisolasi
	if bestDist == math.huge then
		bestDist = (hrpPos - pointCfg.position).Magnitude
	end

	if bestDist > maxRadius then
		return false, string.format(
			"Terlalu jauh dari %s! Jalan mendekat ke petugasnya dulu ya.",
			pointCfg.displayName
		)
	end

	return true, nil
end

-- Penukaran uang pecahan server-authoritative di 4 ExchangePoints kampung.
-- Mendukung 3 pola pemanggilan:
--   1) `handleExchangeCash(player, pointId, desiredDenom, batchCount)` (kontrak utama M2)
--   2) `handleExchangeCash(player, pointId, giveDenom, count, receiveDenom)` (pola eksplisit 4-arg)
--   3) `handleExchangeCash(player, { pointId = ..., desiredDenom = ..., batchCount = ... })`
function EconomyService.handleExchangeCash(
	player: Player,
	arg1: any,
	arg2: any,
	arg3: any,
	arg4: any
): (boolean, string?, Types.DrawerStock?)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan.", nil
	end
	normalizeUpgrades(data.upgrades)

	local pointId: any = arg1
	local isExplicitFourArg = false
	local desiredDenomRaw: any = arg2
	local batchCountRaw: any = arg3
	local explicitGiveDenomRaw: any = nil
	local explicitGiveCountRaw: any = nil

	if typeof(arg1) == "table" then
		pointId = arg1.pointId
		if arg1.giveDenom ~= nil and arg1.receiveDenom ~= nil then
			isExplicitFourArg = true
			explicitGiveDenomRaw = arg1.giveDenom
			explicitGiveCountRaw = arg1.count or arg1.giveCount or 1
			desiredDenomRaw = arg1.receiveDenom
		else
			desiredDenomRaw = arg1.desiredDenom or arg1.targetDenom or arg1.receiveDenom or arg1.denom
			batchCountRaw = arg1.batchCount or arg1.batches or arg1.count or 1
		end
	elseif arg4 ~= nil then
		isExplicitFourArg = true
		explicitGiveDenomRaw = arg2
		explicitGiveCountRaw = arg3
		desiredDenomRaw = arg4
	end

	if typeof(pointId) ~= "string" then
		return false, "Titik penukaran tidak valid.", nil
	end
	local pointCfg = DenominationsConfig.ExchangePoints[pointId]
	if not pointCfg then
		return false, "Lokasi tukar uang tidak dikenali.", nil
	end

	if data.upgrades.plot_expand < (pointCfg.minPlotExpand or 0) then
		return false, string.format(
			"%s baru melayani penukaran uang setelah bangunan loketmu diperluas!",
			pointCfg.displayName
		), nil
	end

	local nearOk, nearErr = validatePlayerDistanceToExchangePoint(player, pointId, pointCfg)
	if not nearOk then
		return false, nearErr, nil
	end

	-- Cooldown anti-spam per titik penukaran
	local now = os.clock()
	local cdBucket = exchangeCooldowns[player]
	if not cdBucket then
		cdBucket = {}
		exchangeCooldowns[player] = cdBucket
	end
	local lastAt = cdBucket[pointId] or 0
	local cdSec = math.max(0.4, pointCfg.cooldownSec or 1.5)
	if now - lastAt < cdSec then
		return false, string.format("Petugas %s masih menghitung uang, tunggu sebentar ya!", pointCfg.displayName), nil
	end

	local desiredNum = if typeof(desiredDenomRaw) == "string" then tonumber(desiredDenomRaw) else desiredDenomRaw
	if not isFiniteWholeNumber(desiredNum) then
		return false, "Pecahan tujuan tidak valid.", nil
	end
	local desiredDenom = desiredNum :: number
	local desiredKey = tostring(desiredDenom)
	if not validDenomMap[desiredKey] then
		return false, "Pecahan Rupiah tujuan tidak dikenali.", nil
	end

	local allowed = false
	for _, allowedVal in ipairs(pointCfg.allowedReceive) do
		if allowedVal == desiredDenom then
			allowed = true
			break
		end
	end
	if not allowed then
		return false, string.format(
			"%s tidak menyediakan pecahan %s.",
			pointCfg.displayName,
			FormatUtil.formatRupiah(desiredDenom)
		), nil
	end

	local adminFee = math.max(0, math.floor(pointCfg.adminFee or pointCfg.fee or 0))
	if adminFee > 0 and data.cash < adminFee then
		return false, string.format(
			"Saldo komisi kurang untuk biaya admin %s (%s). Kamu bisa tukar gratis di Tukang Parkir atau Bank Kampung!",
			pointCfg.displayName,
			FormatUtil.formatRupiah(adminFee)
		), nil
	end

	local drawerTier = UpgradesConfig.drawer_level.tiers[data.upgrades.drawer_level]
		or UpgradesConfig.drawer_level.tiers[1]
	local vipCapBonus = if MonetizationService.hasPass(player, "vip_loket") then 1.2 else 1.0
	local capMult = (drawerTier.capMult or 1.0) * vipCapBonus
	local maxCapForTarget = math.floor((DenominationsConfig.BaseMaxPerDenom[desiredKey] or 35) * capMult)
	local currentTargetStock = data.drawerStock[desiredKey] or 0

	if isExplicitFourArg then
		local giveNum = if typeof(explicitGiveDenomRaw) == "string"
			then tonumber(explicitGiveDenomRaw)
			else explicitGiveDenomRaw
		local countNum = if typeof(explicitGiveCountRaw) == "string"
			then tonumber(explicitGiveCountRaw)
			else explicitGiveCountRaw

		if not isFiniteWholeNumber(giveNum) or not isFiniteWholeNumber(countNum) then
			return false, "Data pecahan yang diserahkan tidak valid.", nil
		end
		local giveDenom = giveNum :: number
		local giveCount = countNum :: number
		local giveKey = tostring(giveDenom)
		if not validDenomMap[giveKey] or giveCount < 1 or giveCount > MAX_NOTES_PER_TX then
			return false, "Jumlah pecahan yang diserahkan tidak valid.", nil
		end
		if giveDenom <= desiredDenom then
			return false, "Pilih pecahan yang lebih besar untuk dipecah ke pecahan kecil!", nil
		end
		local totalValue = giveDenom * giveCount
		if totalValue > pointCfg.maxValuePerVisit then
			return false, string.format(
				"Melebihi batas tukar %s (%s per transaksi).",
				pointCfg.displayName,
				FormatUtil.formatRupiah(pointCfg.maxValuePerVisit)
			), nil
		end
		if totalValue % desiredDenom ~= 0 then
			return false, "Nilai pecahan tidak habis dibagi pecahan tujuan.", nil
		end
		local availGive = data.drawerStock[giveKey] or 0
		if availGive < giveCount then
			return false, string.format(
				"Stok pecahan %s di lacimu kurang (tersedia %d lembar).",
				FormatUtil.formatRupiah(giveDenom),
				availGive
			), nil
		end
		local receiveNotes = math.floor(totalValue / desiredDenom)
		if currentTargetStock + receiveNotes > maxCapForTarget then
			return false, string.format(
				"Sekat pecahan %s di laci penuh (maksimal %d lembar, beli laci kas yang lebih besar di toko!).",
				FormatUtil.formatRupiah(desiredDenom),
				maxCapForTarget
			), nil
		end

		data.drawerStock[giveKey] = availGive - giveCount
		data.drawerStock[desiredKey] = currentTargetStock + receiveNotes
		if adminFee > 0 then
			data.cash = math.max(0, data.cash - adminFee)
			AnalyticsService.logEconomy(player, "Sink", "Rupiah", adminFee, data.cash, "CashExchangeFee", pointId)
		end
		cdBucket[pointId] = now
		AnalyticsService.logOnboardingStep(player, 6, "FirstCashExchange", { pointId = pointId })
		AnalyticsService.logCustom(player, "economy_exchange_completed", totalValue, {
			pointId = pointId,
			denom = desiredKey,
		})
		EconomyService.syncState(player)
		return true, string.format(
			"Berhasil memecah %d× %s menjadi %d× %s di %s!",
			giveCount,
			FormatUtil.formatRupiah(giveDenom),
			receiveNotes,
			FormatUtil.formatRupiah(desiredDenom),
			pointCfg.displayName
		), cloneDrawerStock(data.drawerStock)
	end

	-- Kontrak utama M2: `handleExchangeCash(player, pointId, desiredDenom, batchCount)`
	local parsedBatch = if batchCountRaw == nil
		then 1
		elseif typeof(batchCountRaw) == "string" then tonumber(batchCountRaw)
		else batchCountRaw
	if not isFiniteWholeNumber(parsedBatch) then
		return false, "Jumlah paket tukar harus bilangan bulat.", nil
	end
	local batchCount = parsedBatch :: number
	local maxBatches = pointCfg.stockBatchesPerVisit or 5
	if batchCount < 1 or batchCount > maxBatches then
		return false, string.format(
			"Jumlah tukar di %s harus antara 1 sampai %d paket.",
			pointCfg.displayName,
			maxBatches
		), nil
	end

	local notesPerBatch = (pointCfg.batchNotes and pointCfg.batchNotes[desiredKey])
		or math.max(1, math.floor((pointCfg.defaultBatchValue or 10000) / desiredDenom))
	local requestedValue = desiredDenom * notesPerBatch * batchCount

	-- Kumpulkan uang pecahan di laci yang nilainya > desiredDenom (mulai dari 100k -> 50k -> 20k -> dst.)
	local takenNotes: Types.DrawerStock = {}
	local collectedValue = 0
	local highestTakenDenom = 0

	for _, denom in ipairs(sortedDenomsDesc) do
		if denom > desiredDenom and collectedValue < requestedValue then
			local key = tostring(denom)
			local avail = data.drawerStock[key] or 0
			if avail > 0 then
				local stillNeeded = requestedValue - collectedValue
				local takeQty = math.min(avail, math.ceil(stillNeeded / denom))
				if takeQty > 0 then
					takenNotes[key] = takeQty
					collectedValue += takeQty * denom
					if denom > highestTakenDenom then
						highestTakenDenom = denom
					end
				end
			end
		end
	end

	-- Anti-softlock: bila pemain minta 1 batch tapi total uang besarnya lebih kecil dari 1 batch penuh
	-- (mis. hanya punya 1x Rp5.000 dan minta receh Rp1.000), pecah sebanyak yang ia punya!
	local actualTargetValue = requestedValue
	if collectedValue < requestedValue then
		if batchCount == 1 and collectedValue >= desiredDenom then
			actualTargetValue = math.floor(collectedValue / desiredDenom) * desiredDenom
		else
			return false, string.format(
				"Pecahan uang besar (>%s) di lacimu belum cukup untuk ditukar.",
				FormatUtil.formatRupiah(desiredDenom)
			), nil
		end
	end

	if actualTargetValue <= 0 or actualTargetValue > pointCfg.maxValuePerVisit then
		return false, "Nominal penukaran melebihi batas kunjungan.", nil
	end

	local receiveNotesCount = math.floor(actualTargetValue / desiredDenom)

	-- Kembalian selisih pecahan besar (mis. pecah 1x 50k untuk 20k receh -> sisa 30k kembali sebagai 20k + 10k)
	local overage = collectedValue - actualTargetValue
	local maxRemainderDenom = if highestTakenDenom > 1000 then (highestTakenDenom - 1) else 1000
	local remainderNotes = EconomyService.decomposeAmountToNotes(overage, maxRemainderDenom)
	local remainderTargetNotes = remainderNotes[desiredKey] or 0

	if currentTargetStock + receiveNotesCount + remainderTargetNotes > maxCapForTarget then
		local roomLeft = math.max(0, maxCapForTarget - currentTargetStock)
		if roomLeft <= 0 then
			return false, string.format(
				"Sekat laci untuk pecahan %s sudah penuh (%d/%d lembar)! Beli laci kas yang lebih besar di toko.",
				FormatUtil.formatRupiah(desiredDenom),
				currentTargetStock,
				maxCapForTarget
			), nil
		end
		return false, string.format(
			"Sekat pecahan %s hanya muat +%d lembar lagi (maks %d lembar).",
			FormatUtil.formatRupiah(desiredDenom),
			roomLeft,
			maxCapForTarget
		), nil
	end

	-- Verifikasi ketat konservasi 1:1 nilai fisik drawerStock sebelum commit!
	local beforeTotal = sumDrawerValue(data.drawerStock)
	local nextDrawer = cloneDrawerStock(data.drawerStock)
	for denomKey, qty in pairs(takenNotes) do
		nextDrawer[denomKey] = math.max(0, (nextDrawer[denomKey] or 0) - qty)
	end
	nextDrawer[desiredKey] = (nextDrawer[desiredKey] or 0) + receiveNotesCount
	for denomKey, qty in pairs(remainderNotes) do
		nextDrawer[denomKey] = (nextDrawer[denomKey] or 0) + qty
	end

	if (nextDrawer[desiredKey] or 0) > maxCapForTarget then
		local roomLeft = math.max(0, maxCapForTarget - currentTargetStock)
		return false, string.format(
			"Sekat pecahan %s hanya muat +%d lembar lagi (maks %d lembar).",
			FormatUtil.formatRupiah(desiredDenom),
			roomLeft,
			maxCapForTarget
		), nil
	end

	if sumDrawerValue(nextDrawer) ~= beforeTotal then
		return false, "Gagal memverifikasi keseimbangan pecahan kas. Coba jumlah lain.", nil
	end

	data.drawerStock = nextDrawer
	if adminFee > 0 then
		data.cash = math.max(0, data.cash - adminFee)
		AnalyticsService.logEconomy(player, "Sink", "Rupiah", adminFee, data.cash, "CashExchangeFee", pointId)
	end
	cdBucket[pointId] = now

	AnalyticsService.logOnboardingStep(player, 6, "FirstCashExchange", { pointId = pointId })
	AnalyticsService.logCustom(player, "economy_exchange_completed", actualTargetValue, {
		pointId = pointId,
		denom = desiredKey,
	})

	EconomyService.syncState(player)
	local feeSuffix = if adminFee > 0
		then string.format(" (Admin -%s)", FormatUtil.formatRupiah(adminFee))
		else " (Gratis Admin)"
	return true, string.format(
		"Tukar uang berhasil! +%d lembar %s dari %s%s.",
		receiveNotesCount,
		FormatUtil.formatRupiah(desiredDenom),
		pointCfg.displayName,
		feeSuffix
	), cloneDrawerStock(data.drawerStock)
end

-- Pembelian seluruh 12 upgrade server-authoritative dengan pengecekan prerequisite, maxLevel, saldo, dan anti-NaN.
function EconomyService.buyUpgrade(player: Player, upgradeId: any): (boolean, string?, number?)
	if typeof(upgradeId) ~= "string" then
		return false, "ID upgrade tidak valid.", nil
	end

	-- Konvensi Draft Monetisasi Milestone 4 ("draft:<itemKey>") -> teruskan ke MonetizationService
	if string.sub(upgradeId, 1, 6) == "draft:" then
		local itemKey = string.sub(upgradeId, 7)
		local draftOk, draftMsg = MonetizationService.handleDraftAction(player, itemKey)
		return draftOk, draftMsg, nil
	end

	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan.", nil
	end
	if not EconomyService.M2_ENABLED_UPGRADES[upgradeId] then
		return false, "Upgrade tersebut tidak tersedia.", nil
	end

	local upgradeDef = UpgradesConfig.getDefinition(upgradeId)
	if not upgradeDef then
		return false, "Upgrade tidak ditemukan.", nil
	end

	local normUpgrades = normalizeUpgrades(data.upgrades)
	local currentLevel = (normUpgrades :: any)[upgradeId] :: number?
	if currentLevel == nil or not isFiniteWholeNumber(currentLevel) then
		return false, "Level upgrade tidak valid.", nil
	end
	if currentLevel >= upgradeDef.maxLevel then
		return false, upgradeDef.displayName .. " sudah memakai perlengkapan terbaik!", nil
	end

	local nextLevel = currentLevel + 1
	local prereqOk, prereqErr = UpgradesConfig.checkPrerequisite(upgradeId, normUpgrades :: any, nextLevel)
	if not prereqOk then
		return false, prereqErr or "Syarat upgrade sebelumnya belum terpenuhi.", nil
	end

	local nextTier = upgradeDef.tiers[nextLevel]
	if not nextTier then
		return false, "Tier upgrade berikutnya tidak ditemukan.", nil
	end

	local cost = nextTier.cost
	if not isFiniteNumber(cost) or cost < 0 then
		return false, "Harga upgrade tidak valid.", nil
	end
	if not isFiniteNumber(data.cash) or data.cash < cost then
		local deficit = math.max(1, cost - (if isFiniteNumber(data.cash) then data.cash else 0))
		return false, string.format("Saldo komisi kurang! Butuh %s lagi.", FormatUtil.formatRupiah(deficit)), nil
	end

	data.cash -= cost
	local upgradesMap = data.upgrades :: any
	upgradesMap[upgradeId] = nextLevel
	normalizeUpgrades(data.upgrades)
	EconomyService.refreshLeaderstats(player)

	AnalyticsService.logOnboardingStep(player, 5, "BeliUpgradePertama", { upgradeId = upgradeId })
	if upgradeId == "qris_unlock" and nextLevel >= 1 then
		AnalyticsService.logOnboardingStep(player, 7, "FirstQRISUnlocked", { upgradeId = upgradeId })
	elseif upgradeId == "hire_kasir" and nextLevel >= 1 then
		AnalyticsService.logOnboardingStep(player, 8, "FirstKasirHired", { level = nextLevel })
	end
	if cost > 0 then
		AnalyticsService.logEconomy(
			player,
			"Sink",
			"Rupiah",
			cost,
			data.cash,
			"UpgradePurchase",
			upgradeId,
			{ newLevel = nextLevel }
		)
	end
	AnalyticsService.logCustom(player, "upgrade_bought", nextLevel, {
		upgradeId = upgradeId,
		newLevel = nextLevel,
		cost = cost,
	})

	return true, string.format("Perlengkapan diperbarui: %s Level %d (%s)!", upgradeDef.displayName, nextLevel, nextTier.name), nextLevel
end

-- Alias untuk kontrak lintas service (`m2-gameplay` & `TransactionService`)
EconomyService.purchaseUpgrade = EconomyService.buyUpgrade

function EconomyService.setLoketName(player: Player, rawInput: any): (boolean, string?)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain belum siap. Coba sebentar lagi ya!"
	end
	if typeof(rawInput) ~= "string" then
		return false, "Format nama loket tidak valid."
	end
	if #rawInput > 120 then
		return false, "Nama loket maksimal 22 karakter ya!"
	end

	-- Bersihkan karakter kontrol, rapikan spasi ganda, dan pangkas spasi tepi
	local cleaned = string.gsub(rawInput, "%c", "")
	cleaned = string.gsub(cleaned, "%s+", " ")
	cleaned = string.match(cleaned, "^%s*(.-)%s*$") or ""

	local charLen = utf8.len(cleaned)
	if not charLen then
		return false, "Nama loket memakai karakter yang tidak didukung."
	end
	if charLen < 3 then
		return false, "Nama loket minimal 3 karakter ya!"
	end
	if charLen > 22 then
		return false, "Nama loket maksimal 22 karakter ya!"
	end

	local _, alnumCount = string.gsub(cleaned, "%w", "")
	if alnumCount < 2 then
		return false, "Nama loket harus memakai huruf atau angka yang jelas ya!"
	end

	local finalName: string
	local canonicalPreset = presetAllowlistMap[string.lower(cleaned)]

	if canonicalPreset then
		local now = os.clock()
		local lastPreset = lastPresetNameAt[player]
		if lastPreset and (now - lastPreset) < PRESET_NAME_COOLDOWN_SEC then
			return false, "Pelan-pelan ya pilih nama loketnya!"
		end
		lastPresetNameAt[player] = now
		finalName = canonicalPreset
	else
		if nameFilterInFlight[player] then
			return false, "Nama loket sedang dicek, tunggu sebentar ya!"
		end

		local now = os.clock()
		local lastCustom = lastCustomNameAt[player]
		if lastCustom and (now - lastCustom) < CUSTOM_NAME_COOLDOWN_SEC then
			return false, "Tunggu sebentar sebelum mengganti tulisan papan nama lagi, atau pilih nama siap pakai!"
		end

		nameFilterInFlight[player] = true
		lastCustomNameAt[player] = now

		local filterOk, filteredOrErr = pcall(function()
			local filterResult = TextService:FilterStringAsync(
				cleaned,
				player.UserId,
				Enum.TextFilterContext.PublicChat
			)
			return filterResult:GetNonChatStringForBroadcastAsync()
		end)

		nameFilterInFlight[player] = nil

		if not player.Parent or playerStore[player] ~= data then
			return false, nil
		end

		if not filterOk or typeof(filteredOrErr) ~= "string" then
			return false, "Pengecekan nama sedang sibuk. Coba sebentar lagi atau pilih nama siap pakai ya!"
		end

		local filtered = string.gsub(filteredOrErr, "%c", "")
		filtered = string.gsub(filtered, "%s+", " ")
		filtered = string.match(filtered, "^%s*(.-)%s*$") or ""

		local strippedCheck = string.gsub(filtered, "[#%s%p]", "")
		if filtered == "" or strippedCheck == "" or string.find(filtered, "⏱", 1, true) ~= nil then
			return false, "Nama loket tersebut belum bisa dipasang di papan. Yuk pakai nama lain yang sopan!"
		end

		local filteredLen = utf8.len(filtered)
		if not filteredLen or filteredLen < 3 then
			return false, "Nama loket terlalu pendek setelah difilter. Coba nama lain ya!"
		end
		if filteredLen > 22 then
			local byteEnd = utf8.offset(filtered, 23)
			if byteEnd then
				filtered = string.sub(filtered, 1, byteEnd - 1)
				filtered = string.match(filtered, "^%s*(.-)%s*$") or filtered
			end
		end

		finalName = filtered
	end

	data.loketName = finalName
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if plotIndex then
		PlotService.setPlotCustomLoketName(plotIndex, finalName)
	end

	EconomyService.syncState(player, plotIndex)
	EconomyService.sendToast(
		player,
		"success",
		string.format("Nama usaha resmi dipasang: %s!", finalName)
	)
	return true, finalName
end

function EconomyService.updateSetting(player: Player, key: any, value: any): boolean
	local data = playerStore[player]
	if not data then
		return false
	end
	if typeof(key) ~= "string" or typeof(value) ~= "boolean" then
		return false
	end
	if key == "musicMuted" or key == "sfxMuted" or key == "lowGraphics" then
		local settingsMap = data.settings :: { [string]: boolean }
		settingsMap[key] = value
		return true
	end
	return false
end

-- =====================================================================
-- FASE 3: SALDO DEPOSIT NUSABAYAR, BIAYA ADMIN, REKAP HARIAN, HP & MALAM
-- =====================================================================

local function ensurePPOBStateOnData(data: Types.PlayerData)
	if not isFiniteNumber(data.depositBalance) then
		data.depositBalance = PPOBConfig.InitialDepositBalance
	else
		data.depositBalance = math.max(0, math.floor(data.depositBalance :: number))
	end
	if not isFiniteNumber(data.kasSetor) then
		data.kasSetor = 0
	else
		data.kasSetor = math.max(0, math.floor(data.kasSetor :: number))
	end
	if typeof(data.adminFeeSettings) ~= "table" then
		data.adminFeeSettings = PPOBConfig.getDefaultAdminFeeSettings()
	else
		local fees = data.adminFeeSettings :: { [string]: number }
		for _, prodId in ipairs(PPOBConfig.ProductOrder) do
			local prod = PPOBConfig.Products[prodId]
			if prod then
				local cur = fees[prodId]
				if not isFiniteNumber(cur) then
					fees[prodId] = prod.defaultAdmin
				else
					fees[prodId] = PPOBConfig.clampAdminFee(prodId, cur :: number)
				end
			end
		end
	end
	if typeof(data.dailyRecap) ~= "table" then
		data.dailyRecap = DataTemplate.createDefaultDailyRecap("Hari_1") :: Types.DailyRecapData
	elseif typeof((data.dailyRecap :: any).entries) ~= "table" then
		(data.dailyRecap :: any).entries = {}
	end
	if typeof(data.hasPhoneWA) ~= "boolean" then
		data.hasPhoneWA = false
	end
	if typeof(data.nightState) ~= "table" then
		data.nightState = DataTemplate.createDefaultNightState() :: Types.NightStateData
	end
	if typeof(data.learningState) ~= "table" then
		data.learningState = DataTemplate.createDefaultLearningState() :: Types.LearningStateData
	else
		local lsAny: any = data.learningState
		local defLs = DataTemplate.createDefaultLearningState()
		if typeof(lsAny.mastered) ~= "table" then
			lsAny.mastered = defLs.mastered
		else
			for k, v in pairs(defLs.mastered) do
				if typeof(lsAny.mastered[k]) ~= "boolean" then
					lsAny.mastered[k] = v
				end
			end
		end
		if typeof(lsAny.forgiven) ~= "table" then
			lsAny.forgiven = defLs.forgiven
		else
			lsAny.forgiven.wrongIdpel = lsAny.forgiven.wrongIdpel == true
			lsAny.forgiven.wrongChange = lsAny.forgiven.wrongChange == true
		end
		if not isFiniteNumber(lsAny.adaptiveSkill) then
			lsAny.adaptiveSkill = 0
		else
			lsAny.adaptiveSkill = math.floor(math.clamp(lsAny.adaptiveSkill, -1.0, 1.0) * 1000 + 0.5) / 1000
		end
	end
end

function EconomyService.getDepositBalance(player: any): number
	local data = playerStore[player]
	if not data then
		return 0
	end
	ensurePPOBStateOnData(data)
	return data.depositBalance :: number
end

function EconomyService.getKasSetor(player: any): number
	local data = playerStore[player]
	if not data then
		return 0
	end
	ensurePPOBStateOnData(data)
	return data.kasSetor :: number
end

function EconomyService.getMaxDepositable(player: any): number
	local data = playerStore[player]
	if not data then
		return 0
	end
	ensurePPOBStateOnData(data)
	return (data.kasSetor :: number) + math.max(0, math.floor(data.cash or 0))
end

function EconomyService.deductDeposit(player: any, amount: number, reasonProductId: string?): (boolean, string?, number)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan.", 0
	end
	ensurePPOBStateOnData(data)
	if not isFiniteWholeNumber(amount) or amount <= 0 then
		return false, "Nominal potong deposit tidak valid.", data.depositBalance :: number
	end
	local cur = data.depositBalance :: number
	if cur < amount then
		return false, string.format(
			"Saldo Deposit Tidak Cukup! Butuh %s, saldo %s. Isi deposit di Bank Kampung / ATM.",
			FormatUtil.formatRupiah(amount),
			FormatUtil.formatRupiah(cur)
		), cur
	end
	local nextBal = cur - amount
	data.depositBalance = nextBal
	if isRealPlayer(player) then
		AnalyticsService.logEconomy(
			player :: Player,
			"Sink",
			"Deposit",
			amount,
			nextBal,
			"PPOBPayment",
			reasonProductId or "ppob"
		)
	end
	return true, nil, nextBal
end

function EconomyService.addKasSetor(player: any, amount: number): number
	local data = playerStore[player]
	if not data or not isFiniteNumber(amount) then
		return 0
	end
	ensurePPOBStateOnData(data)
	local addAmt = math.max(0, math.floor(amount))
	if addAmt > 0 then
		data.kasSetor = (data.kasSetor :: number) + addAmt
	end
	return data.kasSetor :: number
end

function EconomyService.deductFromLoketFunds(player: any, amount: number): number
	local data = playerStore[player]
	if not data or not isFiniteNumber(amount) then
		return 0
	end
	ensurePPOBStateOnData(data)
	local need = math.max(0, math.floor(amount))
	if need == 0 then
		return 0
	end
	local curSetor = data.kasSetor :: number
	local fromSetor = math.min(curSetor, need)
	data.kasSetor = curSetor - fromSetor
	local rem = need - fromSetor
	local fromCash = math.min(math.max(0, math.floor(data.cash or 0)), rem)
	data.cash = math.max(0, math.floor(data.cash or 0) - fromCash)
	EconomyService.refreshLeaderstats(player)
	return fromSetor + fromCash
end

function EconomyService.addDepositBalance(player: any, amount: number, reason: string?): (boolean, number)
	local data = playerStore[player]
	if not data or not isFiniteWholeNumber(amount) or amount <= 0 then
		return false, 0
	end
	ensurePPOBStateOnData(data)
	local addAmt = math.floor(amount)
	local prev = math.max(0, math.floor(tonumber(data.depositBalance) or 0))
	local nextBal = prev + addAmt
	data.depositBalance = nextBal
	EconomyService.refreshLeaderstats(player)
	if isRealPlayer(player) then
		AnalyticsService.logEconomy(
			player :: Player,
			"Source",
			"Deposit",
			addAmt,
			nextBal,
			tostring(reason or "DepositTopup"),
			tostring(reason or "deposit_darurat")
		)
	end
	return true, nextBal
end

function EconomyService.depositToNusaBayar(
	player: any,
	amount: number,
	source: string?,
	channel: string?
): (
	boolean,
	string?,
	{
		fromKasSetor: number,
		fromCash: number,
		amount: number,
		adminFee: number,
		netDeposit: number,
		previousDepositBalance: number,
		newDepositBalance: number,
		newKasSetor: number,
		newCash: number,
	}?
)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan.", nil
	end
	ensurePPOBStateOnData(data)
	if not isFiniteWholeNumber(amount) then
		return false, "Nominal setor harus bilangan bulat.", nil
	end
	local cfg = PPOBConfig.Deposit
	local resolvedChannel = if typeof(channel) == "string" and string.lower(channel) == "atm" then "atm" else "teller"
	local adminFee = if resolvedChannel == "atm"
		then (if MonetizationService.hasPass(player, "tarif_premium") then 0 else math.max(0, math.floor(tonumber(cfg.AtmAdminFee) or 6000)))
		else math.max(0, math.floor(tonumber(cfg.TellerAdminFee) or 0))
	if amount < cfg.MinAmount or amount > cfg.MaxAmount or amount % cfg.StepAmount ~= 0 then
		return false, string.format(
			"Nominal setor harus kelipatan Rp1.000 antara %s s/d %s.",
			FormatUtil.formatRupiah(cfg.MinAmount),
			FormatUtil.formatRupiah(cfg.MaxAmount)
		), nil
	end
	if amount <= adminFee then
		return false, string.format(
			"Nominal setor harus lebih besar dari biaya admin bank (%s).",
			FormatUtil.formatRupiah(adminFee)
		), nil
	end

	local curSetor = data.kasSetor :: number
	local curCash = math.max(0, math.floor(data.cash or 0))
	local srcMode = if typeof(source) == "string" then string.lower(source) else "auto"

	local fromSetor = 0
	local fromCash = 0
	if srcMode == "setor" then
		if curSetor < amount then
			return false, string.format("Uang setoran tagihan kurang (tersedia %s).", FormatUtil.formatRupiah(curSetor)), nil
		end
		fromSetor = amount
	elseif srcMode == "cash" then
		if curCash < amount then
			return false, string.format("Saldo kas komisi kurang (tersedia %s).", FormatUtil.formatRupiah(curCash)), nil
		end
		fromCash = amount
	else
		local totalAvail = curSetor + curCash
		if totalAvail < amount then
			return false, string.format(
				"Uang kas/setoran tidak cukup! Tersedia %s (Setoran %s + Kas %s).",
				FormatUtil.formatRupiah(totalAvail),
				FormatUtil.formatRupiah(curSetor),
				FormatUtil.formatRupiah(curCash)
			), nil
		end
		fromSetor = math.min(curSetor, amount)
		fromCash = amount - fromSetor
	end

	-- Commit atomik konservatif: uang tunai berkurang penuh sebesar `amount`,
	-- deposit hanya bertambah `netDeposit = amount - adminFee` (ATM dipotong admin bank Rp6.000, Teller Rp0).
	local prevDeposit = math.max(0, math.floor(data.depositBalance :: number))
	local netDeposit = amount - adminFee
	assert(fromSetor + fromCash == amount, "deposit cash conservation invariant violated")
	assert(netDeposit >= 0 and netDeposit <= amount, "deposit net credit invariant violated")

	data.kasSetor = curSetor - fromSetor
	data.cash = curCash - fromCash
	data.depositBalance = prevDeposit + netDeposit
	EconomyService.refreshLeaderstats(player)

	if isRealPlayer(player) then
		AnalyticsService.logEconomy(
			player :: Player,
			"Source",
			"Deposit",
			netDeposit,
			data.depositBalance :: number,
			"BankDeposit",
			resolvedChannel .. ":" .. srcMode
		)
		if adminFee > 0 then
			AnalyticsService.logEconomy(
				player :: Player,
				"Sink",
				"Rupiah",
				adminFee,
				data.cash,
				"BankDepositAdminFee",
				resolvedChannel
			)
		end
	end

	return true, nil, {
		fromKasSetor = fromSetor,
		fromCash = fromCash,
		amount = amount,
		adminFee = adminFee,
		netDeposit = netDeposit,
		previousDepositBalance = prevDeposit,
		newDepositBalance = data.depositBalance :: number,
		newKasSetor = data.kasSetor :: number,
		newCash = data.cash,
	}
end

function EconomyService.getAdminFeeSettings(player: any): { [string]: number }
	local data = playerStore[player]
	if not data then
		return PPOBConfig.getDefaultAdminFeeSettings()
	end
	ensurePPOBStateOnData(data)
	return table.clone(data.adminFeeSettings :: { [string]: number })
end

function EconomyService.getProductAdminFee(player: any, productId: string): (number, number, PPOBConfig.AdminTierEval)
	local prod = PPOBConfig.getProduct(productId) or PPOBConfig.Products.pln_prepaid
	local data = playerStore[player]
	local configured = prod.defaultAdmin
	if data then
		ensurePPOBStateOnData(data)
		local raw = (data.adminFeeSettings :: { [string]: number })[prod.id]
		if isFiniteNumber(raw) then
			configured = PPOBConfig.clampAdminFee(prod.id, raw)
		end
	end
	local bonusFair = if MonetizationService.hasPass(player, "tarif_premium") then 1000 else 0
	local evalInfo = PPOBConfig.evaluateAdminFee(prod.id, configured, bonusFair)
	return evalInfo.loketAdmin, prod.baseAdmin, evalInfo
end

function EconomyService.setProductAdminFee(
	player: any,
	rawProductId: any,
	rawFee: any
): (boolean, string?, number?, PPOBConfig.AdminTierEval?)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan.", nil, nil
	end
	ensurePPOBStateOnData(data)
	local prod = PPOBConfig.getProduct(rawProductId)
	if not prod then
		return false, "Produk PPOB tidak dikenali.", nil, nil
	end
	if not isFiniteNumber(rawFee) then
		return false, "Nominal biaya admin harus berupa angka valid.", nil, nil
	end
	local clamped = PPOBConfig.clampAdminFee(prod.id, rawFee :: number)
	local fees = data.adminFeeSettings :: { [string]: number }
	fees[prod.id] = clamped
	local bonusFair = if MonetizationService.hasPass(player, "tarif_premium") then 1000 else 0
	local evalInfo = PPOBConfig.evaluateAdminFee(prod.id, clamped, bonusFair)
	return true, string.format(
		"Biaya admin %s dipasang %s (untung bersih %s per lembar).",
		prod.shortLabel,
		FormatUtil.formatRupiah(clamped),
		FormatUtil.formatRupiah(evalInfo.margin)
	), clamped, evalInfo
end

-- Accounting kembalian manual fleksibel (Item 12: menerima nominal pas, kelebihan, atau kekurangan selama stok laci cukup).
function EconomyService.applyFlexibleCashChange(
	player: Player,
	tenderedNotes: any,
	changeNotes: any,
	applyTender: boolean
): (boolean, string?, number, Types.DrawerStock?)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan.", 0, nil
	end
	local okTender, cleanTender, _tenderTotal, tenderErr = sanitizeNotesMap(tenderedNotes, true)
	if not okTender or not cleanTender then
		return false, tenderErr or "Uang bayaran pelanggan tidak valid.", 0, nil
	end
	local okChange, cleanChange, givenTotal, changeErr = sanitizeNotesMap(changeNotes, true)
	if not okChange or not cleanChange then
		return false, changeErr or "Format pecahan kembalian tidak valid.", 0, nil
	end

	-- Cek ketersediaan stok laci SEBELUM mutasi
	for denomKey, qty in pairs(cleanChange) do
		if qty > 0 then
			local available = data.drawerStock[denomKey] or 0
			if qty > available then
				local denomVal = validDenomMap[denomKey] or 1000
				return false, string.format(
					"Stok pecahan %s di laci kurang (tersedia %d lembar).",
					FormatUtil.formatRupiah(denomVal),
					available
				), 0, nil
			end
		end
	end

	for denomKey, qty in pairs(cleanChange) do
		if qty > 0 then
			data.drawerStock[denomKey] = math.max(0, (data.drawerStock[denomKey] or 0) - qty)
		end
	end
	if applyTender then
		for denomKey, qty in pairs(cleanTender) do
			if qty > 0 then
				data.drawerStock[denomKey] = (data.drawerStock[denomKey] or 0) + qty
			end
		end
	end

	return true, nil, givenTotal, cleanChange
end

function EconomyService.returnNotesToDrawer(player: Player, amount: number)
	local data = playerStore[player]
	if not data or not isFiniteNumber(amount) or amount <= 0 then
		return
	end
	local notes = EconomyService.decomposeAmountToNotes(math.floor(amount))
	for denomKey, qty in pairs(notes) do
		if qty > 0 then
			data.drawerStock[denomKey] = (data.drawerStock[denomKey] or 0) + qty
		end
	end
end

function EconomyService.applyReputationDelta(player: any, delta: number): number
	local data = playerStore[player]
	if not data or not isFiniteNumber(delta) then
		return 0
	end
	data.reputation = math.max(0, math.floor((data.reputation or 0) + math.floor(delta)))
	return data.reputation
end

function EconomyService.getDailyRecap(player: any): Types.DailyRecapData
	local data = playerStore[player]
	if not data then
		return DataTemplate.createDefaultDailyRecap("Hari_1") :: Types.DailyRecapData
	end
	ensurePPOBStateOnData(data)
	local rec = data.dailyRecap :: Types.DailyRecapData
	local entriesCopy: { Types.DailyRecapEntry } = {}
	for i, item in ipairs(rec.entries) do
		entriesCopy[i] = table.clone(item)
	end
	return {
		dayKey = rec.dayKey,
		txCount = rec.txCount,
		totalNominal = rec.totalNominal,
		totalDepositCut = rec.totalDepositCut,
		totalAdminRevenue = rec.totalAdminRevenue,
		totalNetProfit = rec.totalNetProfit,
		wrongIdpelCount = rec.wrongIdpelCount,
		wrongIdpelLoss = rec.wrongIdpelLoss,
		wrongChangeCount = rec.wrongChangeCount,
		wrongChangeLoss = rec.wrongChangeLoss,
		entries = entriesCopy,
	}
end

function EconomyService.recordDailyRecapEntry(player: any, entry: Types.DailyRecapEntry)
	local data = playerStore[player]
	if not data then
		return
	end
	ensurePPOBStateOnData(data)
	local rec = data.dailyRecap :: Types.DailyRecapData
	local cleanEntry = table.clone(entry)

	if cleanEntry.status == "SALAH_IDPEL" then
		rec.wrongIdpelCount += 1
		rec.wrongIdpelLoss += math.max(0, math.floor(cleanEntry.nominalPokok + cleanEntry.baseAdmin))
		rec.totalDepositCut += math.max(0, math.floor(cleanEntry.nominalPokok + cleanEntry.baseAdmin))
	else
		rec.txCount += 1
		rec.totalNominal += math.max(0, math.floor(cleanEntry.nominalPokok))
		rec.totalDepositCut += math.max(0, math.floor(cleanEntry.nominalPokok + cleanEntry.baseAdmin))
		rec.totalAdminRevenue += math.max(0, math.floor(cleanEntry.loketAdmin))
		rec.totalNetProfit += math.max(0, math.floor(cleanEntry.netProfit))
	end

	table.insert(rec.entries, cleanEntry)
	while #rec.entries > 40 do
		table.remove(rec.entries, 1)
	end
end

function EconomyService.recordWrongChangeLoss(player: any, lossAmount: number)
	local data = playerStore[player]
	if not data or not isFiniteNumber(lossAmount) or lossAmount <= 0 then
		return
	end
	ensurePPOBStateOnData(data)
	local rec = data.dailyRecap :: Types.DailyRecapData
	rec.wrongChangeCount += 1
	rec.wrongChangeLoss += math.floor(lossAmount)
end

function EconomyService.resetDailyRecap(player: any, newDayKey: string?)
	local data = playerStore[player]
	if not data then
		return
	end
	ensurePPOBStateOnData(data)
	data.dailyRecap = DataTemplate.createDefaultDailyRecap(newDayKey) :: Types.DailyRecapData
end

-- API lintas worker untuk `cerita` (`PhoneOrderService`): HP WargaChat & settlement transfer
function EconomyService.hasPhoneWA(player: any): boolean
	local data = playerStore[player]
	if not data then
		return false
	end
	ensurePPOBStateOnData(data)
	return data.hasPhoneWA == true
end

function EconomyService.unlockPhoneWA(player: any): boolean
	local data = playerStore[player]
	if not data then
		return false
	end
	ensurePPOBStateOnData(data)
	if data.hasPhoneWA == true then
		return false
	end
	data.hasPhoneWA = true
	EconomyService.syncState(player)
	return true
end

function EconomyService.creditPhoneOrderTransfer(
	player: Player,
	totalCustomerPay: number,
	commissionNet: number,
	productId: string?
): (boolean, { cashAdded: number, kasSetorAdded: number, newCash: number, newKasSetor: number }?)
	local data = playerStore[player]
	if not data then
		return false, nil
	end
	ensurePPOBStateOnData(data)
	if not isFiniteNumber(totalCustomerPay) or not isFiniteNumber(commissionNet) then
		return false, nil
	end

	local cleanTotal = math.max(0, math.floor(totalCustomerPay))
	local cleanNet = math.clamp(math.floor(commissionNet), 0, cleanTotal)
	local modalBack = math.max(0, cleanTotal - cleanNet)

	normalizeUpgrades(data.upgrades)
	local expandTier = UpgradesConfig.plot_expand.tiers[data.upgrades.plot_expand] or UpgradesConfig.plot_expand.tiers[0]
	local branchMult = expandTier.commissionMult or 1.0
	local rebirthMult = EconomyService.getRebirthMultiplier(data.rebirthCount or 0)
	local goldenMult = EconomyService.getGoldenReceiptBonusMult(player)
	local boostMult, _ = EconomyService.getActiveBoostMultiplier(player)
	local passKomisiMult = EconomyService.getPassCommissionMultiplier(player)
	local eventCommMult = EventService.getCommissionMult()

	-- Pengali hanya diterapkan pada margin komisi (tidak mencetak uang pokok gaib!)
	local scaledProfit = math.floor(cleanNet * branchMult * rebirthMult * goldenMult * boostMult * passKomisiMult * eventCommMult)

	data.kasSetor = (data.kasSetor :: number) + modalBack
	data.cash = math.max(0, (data.cash or 0) + scaledProfit)
	data.lifetimeCommission = (data.lifetimeCommission or 0) + scaledProfit
	data.tutorialsCompleted = (data.tutorialsCompleted or 0) + 1
	data.totalCustomersServed = (data.totalCustomersServed or 0) + 1
	EconomyService.refreshLeaderstats(player)

	if isRealPlayer(player) and scaledProfit > 0 then
		AnalyticsService.logEconomy(
			player,
			"Source",
			"Rupiah",
			scaledProfit,
			data.cash,
			"PhoneOrderPayout",
			productId or "wargachat"
		)
	end

	if productId ~= "kolektif" then
		EconomyService.markLearningMastered(player, "phone_order")
	end
	EconomyService.syncState(player)
	return true, {
		cashAdded = scaledProfit,
		kasSetorAdded = modalBack,
		newCash = data.cash,
		newKasSetor = data.kasSetor :: number,
	}
end

-- API lintas worker untuk `malam` (`NightSecurityService`): status malam & kerugian kemalingan 15%-25%
function EconomyService.getNightState(player: any): Types.NightStateData
	local data = playerStore[player]
	if not data then
		return DataTemplate.createDefaultNightState() :: Types.NightStateData
	end
	ensurePPOBStateOnData(data)
	return table.clone(data.nightState :: Types.NightStateData)
end

function EconomyService.setNightState(player: any, partial: { [string]: any })
	local data = playerStore[player]
	if not data or typeof(partial) ~= "table" then
		return
	end
	ensurePPOBStateOnData(data)
	local ns = data.nightState :: Types.NightStateData
	if isFiniteNumber(partial.lastSleptDay) then
		ns.lastSleptDay = math.max(0, math.floor(partial.lastSleptDay))
	end
	if isFiniteNumber(partial.tiredLevel) then
		ns.tiredLevel = math.clamp(math.floor(partial.tiredLevel), 0, 2)
	end
	if typeof(partial.rollingDoorClosed) == "boolean" then
		ns.rollingDoorClosed = partial.rollingDoorClosed
	end
	if isFiniteNumber(partial.lastBurglaryLoss) then
		ns.lastBurglaryLoss = math.max(0, math.floor(partial.lastBurglaryLoss))
	end
	if isFiniteNumber(partial.totalNightsSlept) then
		ns.totalNightsSlept = math.max(0, math.floor(partial.totalNightsSlept))
	end
end

function EconomyService.applyNightBurglaryLoss(player: any, lossRate: number): (number, number)
	local data = playerStore[player]
	if not data then
		return 0, 0
	end
	ensurePPOBStateOnData(data)
	local rate = if isFiniteNumber(lossRate) then math.clamp(lossRate, 0, 0.5) else 0.20

	local curCash = math.max(0, math.floor(data.cash or 0))
	local cashLost = math.floor(curCash * rate)
	data.cash = math.max(0, curCash - cashLost)

	local curSetor = data.kasSetor :: number
	local setorLost = math.floor(curSetor * rate)
	data.kasSetor = math.max(0, curSetor - setorLost)

	-- Potong juga sebagian lembar di laci tunai secara proporsional (sisakan minimal 2 lembar receh kecil agar anti-softlock)
	local drawerNotesLostValue = 0
	for _, denom in ipairs(sortedDenomsDesc) do
		local key = tostring(denom)
		local qty = math.max(0, math.floor(data.drawerStock[key] or 0))
		local floorKeep = if denom <= 5000 then 2 else 0
		local stealable = math.max(0, qty - floorKeep)
		if stealable > 0 then
			local take = math.floor(stealable * rate)
			if take > 0 then
				data.drawerStock[key] = qty - take
				drawerNotesLostValue += take * denom
			end
		end
	end

	local drawerLost = setorLost + drawerNotesLostValue
	local totalLost = cashLost + drawerLost
	local ns = data.nightState :: Types.NightStateData
	ns.lastBurglaryLoss = totalLost

	EconomyService.refreshLeaderstats(player)
	if isRealPlayer(player) and totalLost > 0 then
		AnalyticsService.logEconomy(
			player :: Player,
			"Sink",
			"Rupiah",
			totalLost,
			data.cash,
			"NightBurglary",
			"rolling_door_open"
		)
	end
	EconomyService.syncState(player)
	return cashLost, drawerLost
end

function EconomyService.syncLearningAttributes(player: any)
	if not isRealPlayer(player) then
		return
	end
	local ls = EconomyService.getLearningState(player)
	local pl = player :: Player
	pcall(function()
		pl:SetAttribute("LearnMasteredJson", HttpService:JSONEncode(ls.mastered))
		pl:SetAttribute("LearnForgivenJson", HttpService:JSONEncode(ls.forgiven))
	end)
end

function EconomyService.getLearningState(player: any): Types.LearningStateData
	local data = playerStore[player]
	if not data then
		return DataTemplate.createDefaultLearningState() :: Types.LearningStateData
	end
	ensurePPOBStateOnData(data)
	local ls = data.learningState :: Types.LearningStateData
	return {
		mastered = table.clone(ls.mastered) :: any,
		forgiven = table.clone(ls.forgiven) :: any,
	}
end

function EconomyService.markLearningMastered(player: any, stepKey: string): boolean
	local data = playerStore[player]
	if not data or typeof(stepKey) ~= "string" then
		return false
	end
	ensurePPOBStateOnData(data)
	local ls = data.learningState :: Types.LearningStateData
	local mAny: any = ls.mastered
	if typeof(mAny[stepKey]) ~= "boolean" then
		return false
	end
	if mAny[stepKey] == true then
		return false
	end
	mAny[stepKey] = true
	EconomyService.syncLearningAttributes(player)
	return true
end

function EconomyService.isLearningForgivenUsed(player: any, kind: "wrongIdpel" | "wrongChange"): boolean
	local data = playerStore[player]
	if not data then
		return true
	end
	ensurePPOBStateOnData(data)
	local ls = data.learningState :: Types.LearningStateData
	local fAny: any = ls.forgiven
	return fAny[kind] == true
end

function EconomyService.consumeLearningForgiveness(player: any, kind: "wrongIdpel" | "wrongChange"): boolean
	local data = playerStore[player]
	if not data then
		return false
	end
	ensurePPOBStateOnData(data)
	local ls = data.learningState :: Types.LearningStateData
	local fAny: any = ls.forgiven
	if fAny[kind] ~= false then
		return false
	end
	fAny[kind] = true
	EconomyService.syncLearningAttributes(player)
	return true
end

function EconomyService.getAdaptiveSkill(player: any): number
	local data = playerStore[player]
	if not data then
		return 0
	end
	ensurePPOBStateOnData(data)
	local lsAny: any = data.learningState
	return if isFiniteNumber(lsAny.adaptiveSkill) then math.clamp(lsAny.adaptiveSkill, -1.0, 1.0) else 0
end

function EconomyService.recordAdaptiveOutcome(
	player: any,
	outcome: "fast_success" | "normal_success" | "failure"
): number
	local data = playerStore[player]
	if not data then
		return 0
	end
	ensurePPOBStateOnData(data)
	local lsAny: any = data.learningState
	local nextSkill = CustomersConfig.updateAdaptiveSkill(lsAny.adaptiveSkill, outcome)
	lsAny.adaptiveSkill = nextSkill
	return nextSkill
end

function EconomyService.setAdaptiveSkillForTest(player: any, skill: number): number
	if not RunService:IsStudio() then
		return 0
	end
	local data = playerStore[player]
	if not data then
		return 0
	end
	ensurePPOBStateOnData(data)
	local clean = if isFiniteNumber(skill)
		then math.floor(math.clamp(skill, -1.0, 1.0) * 1000 + 0.5) / 1000
		else 0
	(data.learningState :: any).adaptiveSkill = clean
	return clean
end

function EconomyService.resetLearningStateForTest(player: any, markForgivenUsed: boolean?)
	if not RunService:IsStudio() then
		return
	end
	local data = playerStore[player]
	if not data then
		return
	end
	data.learningState = DataTemplate.createDefaultLearningState() :: Types.LearningStateData
	if markForgivenUsed == true then
		(data.learningState :: any).forgiven.wrongIdpel = true;
		(data.learningState :: any).forgiven.wrongChange = true
	end
	EconomyService.syncLearningAttributes(player)
end

function EconomyService.setDepositBalanceForTest(player: any, amount: number): (boolean, number)
	if not RunService:IsStudio() then
		return false, 0
	end
	local data = playerStore[player]
	if not data or not isFiniteNumber(amount) then
		return false, 0
	end
	ensurePPOBStateOnData(data)
	data.depositBalance = math.max(0, math.floor(amount))
	EconomyService.syncState(player)
	return true, data.depositBalance :: number
end

return EconomyService
