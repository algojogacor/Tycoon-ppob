--!strict
-- QuestService.luau
-- Layanan retensi server-authoritative Milestone 3 + v1.1 untuk Tycoon Loket PPOB:
-- 1. Daily Reward Streak 7 Hari berulang (cooldown 20 jam berbasis os.time()).
-- 2. Daily Quests (3 misi per UTC day key) + Story Milestones ("Misi Warga Kampung").
-- 3. Kode Promo / Redeem Codes (uppercase + trim, anti-duplikat).
-- 4. Customerpedia (`servedCount`, `unlocked`) & Koleksi Struk Emas (`goldenReceipts`, +1% komisi permanen maks +25%).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local QuestsConfig = require(ReplicatedStorage.Shared.Config.QuestsConfig)
local RedeemCodesConfig = require(ReplicatedStorage.Shared.Config.RedeemCodesConfig)
local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local EconomyService = require(script.Parent.EconomyService)
local PlotService = require(script.Parent.PlotService)
local AnalyticsService = require(script.Parent.AnalyticsService)

local QuestService = {}

export type TransactionHookInfo = {
	archetypeId: string,
	serviceId: string?,
	billCount: number?,
	paymentMethod: string?,
	isVIP: boolean?,
	usedManualIdpel: boolean?,
	exactIdpelMatch: boolean?,
	isEmployee: boolean?,
	plotIndex: number?,
	counterIndex: number?,
}

local initialized = false
local remotesFolder: Folder? = nil
local vipSpawnerCallback: ((number) -> (boolean, string?))? = nil
local storyHookListeners: { (Player, string, { [string]: any }?) -> () } = {}
local storyUnlockedSticky: { [Player]: { [string]: boolean } } = {}
local rng = Random.new()

local function emitStoryHook(player: Player, eventName: string, payload: { [string]: any }?)
	for _, cb in ipairs(storyHookListeners) do
		local ok, err = pcall(cb, player, eventName, payload)
		if not ok then
			warn("[QuestService] storyHook gagal: " .. tostring(err))
		end
	end
end

function QuestService.onStoryHook(callback: (Player, string, { [string]: any }?) -> ())
	if typeof(callback) == "function" then
		table.insert(storyHookListeners, callback)
	end
end

local function isFiniteNumber(v: any): boolean
	return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function fireFX(player: Player?, kind: string, plotIndex: number, counterIndex: number, payload: { [string]: any }?)
	if not remotesFolder then
		return
	end
	local fxRemote = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.FXTrigger)
	if not fxRemote or not fxRemote:IsA("RemoteEvent") then
		return
	end
	local packet = {
		kind = kind,
		plotIndex = plotIndex,
		counterIndex = counterIndex,
		payload = payload or {},
	}
	if player then
		fxRemote:FireClient(player, packet)
	else
		fxRemote:FireAllClients(packet)
	end
end

local function getRebirthMultiplierForData(data: Types.PlayerData): number
	local econAny: any = EconomyService
	if typeof(econAny.getRebirthMultiplier) == "function" then
		local mult = econAny.getRebirthMultiplier(data.rebirthCount or 0)
		if isFiniteNumber(mult) and mult >= 1 then
			return mult
		end
	end
	local count = math.max(0, math.floor(data.rebirthCount or 0))
	return 1 + (count * 0.75) + (math.floor(count / 5) * 0.5)
end

local function refreshPlayerLeaderstatsSafe(player: Player)
	local econAny: any = EconomyService
	if typeof(econAny.refreshLeaderstats) == "function" then
		econAny.refreshLeaderstats(player)
	end
end

local function ensureRetentionContainers(data: Types.PlayerData)
	local dataAny: any = data
	if typeof(dataAny.customerpedia) ~= "table" then
		dataAny.customerpedia = {}
	end
	if typeof(dataAny.goldenReceipts) ~= "table" then
		dataAny.goldenReceipts = {}
	end
	if typeof(dataAny.storyQuestsClaimed) ~= "table" then
		dataAny.storyQuestsClaimed = {}
	end
	if typeof(dataAny.redeemedCodes) ~= "table" then
		dataAny.redeemedCodes = {}
	end
	if typeof(dataAny.dailyQuests) ~= "table" then
		dataAny.dailyQuests = {}
	end
	if not isFiniteNumber(dataAny.totalCustomersServed) then
		dataAny.totalCustomersServed = math.max(0, math.floor(data.tutorialsCompleted or 0))
	end

	local count = 0
	for archId, unlocked in pairs(dataAny.goldenReceipts) do
		if typeof(archId) == "string" and unlocked == true then
			count += 1
		end
	end
	dataAny.goldenReceiptCount = count
end

local function applySmallNotesRefill(data: Types.PlayerData, notesPack: { [string]: number }?)
	local pack = notesPack or QuestsConfig.SmallNotesRefill
	local drawerLv = math.clamp(math.floor((data.upgrades and data.upgrades.drawer_level) or 1), 1, 3)
	local drawerTier = UpgradesConfig.drawer_level.tiers[drawerLv] or UpgradesConfig.drawer_level.tiers[1]
	local capMult = if drawerTier and isFiniteNumber(drawerTier.capMult) then (drawerTier.capMult :: number) else 1.0

	for denomKey, addQty in pairs(pack) do
		if isFiniteNumber(addQty) and addQty > 0 then
			local baseCap = DenominationsConfig.BaseMaxPerDenom[denomKey] or 40
			local maxCap = math.max(baseCap, math.floor(baseCap * capMult))
			local cur = if isFiniteNumber(data.drawerStock[denomKey]) then math.max(0, math.floor(data.drawerStock[denomKey])) else 0
			data.drawerStock[denomKey] = math.min(maxCap, cur + math.floor(addQty))
		end
	end
end

local function countUnlockedCustomerpedia(data: Types.PlayerData): number
	ensureRetentionContainers(data)
	local pedia = data.customerpedia :: { [string]: Types.CustomerpediaEntry }
	local unlockedCount = 0
	for archId, entry in pairs(pedia) do
		if typeof(archId) == "string" and typeof(entry) == "table" and (entry.unlocked == true or (entry.servedCount or 0) > 0) then
			unlockedCount += 1
		end
	end
	return unlockedCount
end

local function computeStoryMilestoneProgress(
	player: Player,
	data: Types.PlayerData,
	def: QuestsConfig.StoryMilestoneDef
): number
	ensureRetentionContainers(data)
	local claimedMap = data.storyQuestsClaimed :: { [string]: boolean }
	if claimedMap[def.id] == true then
		return def.target
	end

	local sticky = storyUnlockedSticky[player]
	if sticky and sticky[def.id] == true then
		return def.target
	end

	local upg: any = data.upgrades or {}
	local reb = math.max(0, math.floor(data.rebirthCount or 0))

	if def.kind == "story_serve_first" then
		local served = math.max(data.totalCustomersServed or 0, data.tutorialsCompleted or 0)
		return math.clamp(served, 0, def.target)
	elseif def.kind == "story_sign_upgrade" then
		if (tonumber(upg.sign_level) or 0) >= 1 or reb >= 1 then
			return def.target
		end
		return 0
	elseif def.kind == "story_qris_unlock" then
		if (tonumber(upg.qris_unlock) or 0) >= 1 then
			return def.target
		end
		return 0
	elseif def.kind == "story_hire_kasir" then
		if (tonumber(upg.hire_kasir) or 0) >= 1 or (tonumber(upg.employee_count) or 0) >= 1 or reb >= 1 then
			return def.target
		end
		return 0
	elseif def.kind == "story_customerpedia_5" then
		return math.clamp(countUnlockedCustomerpedia(data), 0, def.target)
	end

	return 0
end

function QuestService.setVipSpawner(callback: (number) -> (boolean, string?))
	if typeof(callback) == "function" then
		vipSpawnerCallback = callback
	end
end

function QuestService.cleanupPlayer(player: Player)
	storyUnlockedSticky[player] = nil
end

function QuestService.getGoldenReceiptCount(player: Player): number
	local data = EconomyService.getPlayerData(player)
	if not data then
		return 0
	end
	ensureRetentionContainers(data)
	return data.goldenReceiptCount or 0
end

function QuestService.getGoldenReceiptBonusMult(player: Player): number
	local count = QuestService.getGoldenReceiptCount(player)
	local bonus = math.min(
		QuestsConfig.GoldenReceiptMaxBonus,
		math.max(0, count) * QuestsConfig.GoldenReceiptBonusPerUnlock
	)
	return 1.0 + bonus
end

function QuestService.getDailyCooldownState(data: Types.PlayerData, nowOverride: number?): (boolean, number)
	local now = if isFiniteNumber(nowOverride) then math.floor(nowOverride :: number) else os.time()
	local lastClaim = if isFiniteNumber(data.lastDailyClaimAt) then math.max(0, math.floor(data.lastDailyClaimAt)) else 0
	if lastClaim <= 0 then
		return true, 0
	end
	local elapsed = math.max(0, now - lastClaim)
	if elapsed >= QuestsConfig.DailyCooldownSec then
		return true, 0
	end
	return false, math.max(0, QuestsConfig.DailyCooldownSec - elapsed)
end

-- Memastikan 3 misi harian untuk tanggal UTC hari ini tersedia di PlayerData.
function QuestService.ensureDailyQuests(player: Player): { Types.QuestState }
	local data = EconomyService.getPlayerData(player)
	if not data then
		return {}
	end
	ensureRetentionContainers(data)

	local todayKey = QuestsConfig.getUtcDayKey(os.time())
	local needsRefresh = (data.questDayKey ~= todayKey) or (#data.dailyQuests == 0)

	if needsRefresh then
		local pickedDefs = QuestsConfig.pickDailyQuestsForDay(todayKey)
		local freshQuests: { Types.QuestState } = {}
		for _, def in ipairs(pickedDefs) do
			table.insert(freshQuests, {
				questId = def.id,
				progress = 0,
				target = def.target,
				rewardCash = def.rewardCash,
				rewardRep = def.rewardRep,
				claimed = false,
			})
		end
		data.questDayKey = todayKey
		data.dailyQuests = freshQuests
	end

	return data.dailyQuests
end

local function advanceDailyQuestKind(player: Player, kind: string, amount: number?)
	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local step = if isFiniteNumber(amount) and (amount :: number) > 0 then math.floor(amount :: number) else 1
	local quests = QuestService.ensureDailyQuests(player)

	for _, q in ipairs(quests) do
		local def = QuestsConfig.DailyQuestById[q.questId]
		local qKind = if def then def.kind else q.questId
		if qKind == kind and not q.claimed then
			local prev = q.progress
			local nextProg = math.min(q.target, math.max(0, math.floor(prev)) + step)
			q.progress = nextProg
			if prev < q.target and nextProg >= q.target then
				local title = if def then def.title else q.questId
				EconomyService.sendToast(
					player,
					"info",
					string.format("Misi Harian '%s' selesai! Klaim hadiahnya di menu Misi & Warga!", title)
				)
			end
		end
	end
end

-- Membuka Struk Emas untuk archetype tertentu secara idempoten.
function QuestService.unlockGoldenReceipt(
	player: Player,
	archetypeId: string,
	plotIndex: number?,
	counterIndex: number?
): boolean
	if typeof(archetypeId) ~= "string" or archetypeId == "" then
		return false
	end
	local archCfg = CustomersConfig.getArchetype(archetypeId)
	if not archCfg then
		return false
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false
	end
	ensureRetentionContainers(data)

	local goldenMap = data.goldenReceipts :: { [string]: boolean }
	if goldenMap[archetypeId] == true then
		return false
	end

	goldenMap[archetypeId] = true
	local pedia = data.customerpedia :: { [string]: Types.CustomerpediaEntry }
	local entry = pedia[archetypeId]
	if not entry then
		entry = {
			unlocked = true,
			servedCount = 1,
			manualIdpelCount = 0,
			goldenUnlocked = true,
			firstSeenAt = os.time(),
		}
		pedia[archetypeId] = entry
	else
		entry.unlocked = true
		entry.goldenUnlocked = true
	end

	ensureRetentionContainers(data)
	local newCount = data.goldenReceiptCount or 1
	local bonusPct = math.min(25, newCount)
	local resolvedPlot = if plotIndex ~= nil then plotIndex else (PlotService.getPlayerPlotIndex(player) or 1)
	local resolvedCounter = counterIndex or 1
	local receiptTitle = archCfg.goldenReceiptTitle or ("Struk Emas " .. archCfg.roleLabel)

	fireFX(player, "golden_receipt_unlocked", resolvedPlot, resolvedCounter, {
		archetypeId = archetypeId,
		title = receiptTitle,
		roleLabel = archCfg.roleLabel,
		goldenReceiptCount = newCount,
		bonusPct = bonusPct,
	})
	EconomyService.sendToast(
		player,
		"success",
		string.format("★ STRUK EMAS BARU! %s terbuka (+1%% Komisi Permanen, total +%d%%)!", receiptTitle, bonusPct)
	)
	return true
end

-- Hook publik: dipanggil saat transaksi pelanggan selesai diserahkan.
function QuestService.recordTransaction(
	player: Player,
	infoOrArchetype: (TransactionHookInfo | string),
	argBillCount: number?,
	argPaymentMethod: string?,
	argIsVIP: boolean?,
	argUsedManualIdpel: boolean?
)
	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	ensureRetentionContainers(data)

	local info: TransactionHookInfo
	if typeof(infoOrArchetype) == "table" then
		info = infoOrArchetype
	else
		info = {
			archetypeId = if typeof(infoOrArchetype) == "string" then infoOrArchetype else "",
			billCount = argBillCount,
			paymentMethod = argPaymentMethod,
			isVIP = argIsVIP,
			usedManualIdpel = argUsedManualIdpel,
			exactIdpelMatch = true,
			isEmployee = false,
		}
	end

	data.totalCustomersServed = (data.totalCustomersServed or 0) + 1

	local archId = info.archetypeId
	local pedia = data.customerpedia :: { [string]: Types.CustomerpediaEntry }
	local goldenMap = data.goldenReceipts :: { [string]: boolean }

	if typeof(archId) == "string" and archId ~= "" and CustomersConfig.getArchetype(archId) ~= nil then
		local entry = pedia[archId]
		if not entry then
			entry = {
				unlocked = true,
				servedCount = 0,
				manualIdpelCount = 0,
				goldenUnlocked = goldenMap[archId] == true,
				firstSeenAt = os.time(),
			}
			pedia[archId] = entry
		end
		entry.unlocked = true
		entry.servedCount = (entry.servedCount or 0) + 1

		local usedManual = (info.usedManualIdpel == true) and (info.isEmployee ~= true)
		if usedManual then
			entry.manualIdpelCount = (entry.manualIdpelCount or 0) + 1
		end

		-- Cek pembukaan Struk Emas:
		-- 1) Dijamin terbuka saat melayani VIP pertama kali
		-- 2) Dijamin terbuka setiap kelipatan 5 layanan IDPEL manual pada archetype tsb
		-- 3) Peluang 15% saat IDPEL manual akurasi penuh
		if goldenMap[archId] ~= true and info.isEmployee ~= true then
			local shouldUnlock = false
			if info.isVIP == true or archId == "vip_juragan" then
				shouldUnlock = true
			elseif usedManual then
				local manualCount = entry.manualIdpelCount or 0
				if manualCount > 0 and (manualCount % QuestsConfig.GoldenReceiptManualGuaranteeEvery == 0) then
					shouldUnlock = true
				elseif info.exactIdpelMatch ~= false and rng:NextNumber() < QuestsConfig.GoldenReceiptManualChance then
					shouldUnlock = true
				end
			end

			if shouldUnlock then
				QuestService.unlockGoldenReceipt(player, archId, info.plotIndex, info.counterIndex)
			end
		end
	end

	advanceDailyQuestKind(player, "serve_customers", 1)
	if isFiniteNumber(info.billCount) and (info.billCount :: number) >= 2 then
		advanceDailyQuestKind(player, "multi_bill", 1)
	end
	if info.isVIP == true or archId == "vip_juragan" then
		advanceDailyQuestKind(player, "serve_vip", 1)
	end
	if typeof(info.paymentMethod) == "string" and string.lower(info.paymentMethod) == "qris" then
		advanceDailyQuestKind(player, "qris_or_fraud", 1)
	end

	emitStoryHook(player, "transaction_completed", {
		archetypeId = archId,
		serviceId = info.serviceId,
		isVIP = info.isVIP == true,
		isEmployee = info.isEmployee == true,
	})
end

function QuestService.recordExchange(player: Player)
	advanceDailyQuestKind(player, "exchange_cash", 1)
end

function QuestService.recordDisruptionFixed(player: Player)
	advanceDailyQuestKind(player, "fix_disruption", 1)
end

function QuestService.recordFraudRejected(player: Player, archetypeId: string?)
	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	ensureRetentionContainers(data)

	local archId = if typeof(archetypeId) == "string" and archetypeId ~= "" then archetypeId else "penipu_kasbon"
	if CustomersConfig.getArchetype(archId) ~= nil then
		local pedia = data.customerpedia :: { [string]: Types.CustomerpediaEntry }
		local goldenMap = data.goldenReceipts :: { [string]: boolean }
		local entry = pedia[archId]
		if not entry then
			entry = {
				unlocked = true,
				servedCount = 0,
				manualIdpelCount = 0,
				goldenUnlocked = goldenMap[archId] == true,
				firstSeenAt = os.time(),
			}
			pedia[archId] = entry
		end
		entry.unlocked = true
		entry.servedCount = (entry.servedCount or 0) + 1
		entry.manualIdpelCount = (entry.manualIdpelCount or 0) + 1

		if goldenMap[archId] ~= true then
			local mCount = entry.manualIdpelCount or 0
			if (mCount > 0 and mCount % QuestsConfig.GoldenReceiptManualGuaranteeEvery == 0)
				or (rng:NextNumber() < QuestsConfig.GoldenReceiptManualChance)
			then
				QuestService.unlockGoldenReceipt(player, archId)
			end
		end
	end

	advanceDailyQuestKind(player, "qris_or_fraud", 1)
	emitStoryHook(player, "fraud_rejected", {
		archetypeId = archId,
	})
end

function QuestService.recordUpgradeBought(player: Player, upgradeId: string, newLv: number)
	if typeof(upgradeId) ~= "string" or not isFiniteNumber(newLv) then
		return
	end
	local sticky = storyUnlockedSticky[player]
	if not sticky then
		sticky = {}
		storyUnlockedSticky[player] = sticky
	end
	if upgradeId == "sign_level" and newLv >= 1 then
		sticky.story_pasang_spanduk = true
	elseif upgradeId == "qris_unlock" and newLv >= 1 then
		sticky.story_go_qris = true
	elseif (upgradeId == "hire_kasir" or upgradeId == "employee_count") and newLv >= 1 then
		sticky.story_rekut_kasir = true
	end
end

-- Klaim Hadiah Harian 7 Hari berulang (cooldown 20 jam berbasis os.time()).
function QuestService.claimDailyReward(player: Player): (boolean, string?, { [string]: any }?)
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false, "Data pemain belum siap.", nil
	end
	ensureRetentionContainers(data)

	local now = os.time()
	local canClaim, remainingSec = QuestService.getDailyCooldownState(data, now)
	if not canClaim then
		local hours = math.floor(remainingSec / 3600)
		local mins = math.ceil((remainingSec % 3600) / 60)
		return false, string.format("Hadiah harian berikutnya siap dalam %dj %dm lagi!", hours, mins), nil
	end

	local prevStreak = math.max(0, math.floor(data.dailyStreak or 0))
	local dayIndex = (prevStreak % #QuestsConfig.DailyRewards) + 1
	local rewardDef = QuestsConfig.getDailyReward(dayIndex)

	-- Commit timestamp & streak lebih dulu secara atomik
	data.lastDailyClaimAt = now
	data.dailyStreak = prevStreak + 1

	local summaryParts: { string } = {}
	if rewardDef.cash > 0 then
		data.cash += rewardDef.cash
		data.lifetimeCommission += rewardDef.cash
		table.insert(summaryParts, "+" .. FormatUtil.formatRupiah(rewardDef.cash))
	end
	if rewardDef.reputation > 0 then
		data.reputation += rewardDef.reputation
		table.insert(summaryParts, string.format("+%d Reputasi", rewardDef.reputation))
	end
	if rewardDef.refillSmallNotes then
		applySmallNotesRefill(data, rewardDef.smallNotes)
		table.insert(summaryParts, "Isi Ulang Baki Receh")
	end
	if rewardDef.boostSec > 0 then
		local currentExp = if isFiniteNumber(data.boostExpiresAt) then math.floor(data.boostExpiresAt) else 0
		data.boostExpiresAt = math.max(now, currentExp) + rewardDef.boostSec
		table.insert(summaryParts, string.format("Boost Komisi 2x (%dm)", math.floor(rewardDef.boostSec / 60)))
	end
	if rewardDef.spawnVIP then
		local plotIndex = PlotService.getPlayerPlotIndex(player)
		local spawnedOk = false
		if plotIndex and vipSpawnerCallback then
			local callOk, resOk = pcall(vipSpawnerCallback, plotIndex)
			spawnedOk = (callOk and resOk == true)
		end
		if spawnedOk then
			table.insert(summaryParts, "1x Tamu VIP Juragan Dipanggil!")
		else
			local rebMult = getRebirthMultiplierForData(data)
			local bonusVipCash = math.floor((rewardDef.fallbackVipCash or 45000) * rebMult)
			data.cash += bonusVipCash
			data.lifetimeCommission += bonusVipCash
			table.insert(summaryParts, "Bonus VIP Instan +" .. FormatUtil.formatRupiah(bonusVipCash))
		end
	end

	refreshPlayerLeaderstatsSafe(player)
	if rewardDef.cash > 0 then
		AnalyticsService.logEconomy(
			player,
			"Source",
			"Rupiah",
			rewardDef.cash,
			data.cash,
			"DailyReward",
			"day_" .. tostring(dayIndex),
			{ day = dayIndex, streak = data.dailyStreak }
		)
	end
	AnalyticsService.logCustom(player, "daily_reward_claimed", dayIndex, {
		day = dayIndex,
		streak = data.dailyStreak,
		cash = rewardDef.cash,
	})
	local plotIndex = PlotService.getPlayerPlotIndex(player) or 1
	local resultPayload = {
		day = dayIndex,
		dailyStreak = data.dailyStreak,
		label = rewardDef.label,
	}
	fireFX(player, "daily_claimed", plotIndex, 1, resultPayload)

	local summaryText = if #summaryParts > 0 then table.concat(summaryParts, " & ") else rewardDef.label
	return true, string.format("Hadiah Hari %d diklaim: %s!", dayIndex, summaryText), resultPayload
end

-- Klaim Misi Harian atau Misi Warga Kampung (StoryMilestone).
function QuestService.claimQuest(player: Player, rawQuestId: any): (boolean, string?, { [string]: any }?)
	if typeof(rawQuestId) ~= "string" or rawQuestId == "" or #rawQuestId > 64 then
		return false, "ID misi tidak valid.", nil
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false, "Data pemain belum siap.", nil
	end
	ensureRetentionContainers(data)
	local quests = QuestService.ensureDailyQuests(player)
	local rebirthMult = getRebirthMultiplierForData(data)

	-- 1. Cek pada daftar Daily Quests aktif hari ini
	for _, q in ipairs(quests) do
		if q.questId == rawQuestId then
			if q.claimed then
				return false, "Hadiah misi harian ini sudah diklaim!", nil
			end
			if q.progress < q.target then
				return false, string.format("Progres misi belum penuh (%d/%d).", q.progress, q.target), nil
			end

			local def = QuestsConfig.DailyQuestById[q.questId]
			local baseCash = if def then def.rewardCash else (q.rewardCash or 25000)
			local shouldScale = if def then def.scaleWithRebirth else true
			local grantedCash = if shouldScale then math.floor(baseCash * rebirthMult) else baseCash
			local grantedRep = if def then def.rewardRep else (q.rewardRep or 2)

			q.claimed = true
			data.cash += grantedCash
			data.lifetimeCommission += grantedCash
			if grantedRep > 0 then
				data.reputation += grantedRep
			end

			refreshPlayerLeaderstatsSafe(player)
			if grantedCash > 0 then
				AnalyticsService.logEconomy(
					player,
					"Source",
					"Rupiah",
					grantedCash,
					data.cash,
					"QuestReward",
					q.questId,
					{ questId = q.questId, isStory = false }
				)
			end
			AnalyticsService.logCustom(player, "quest_claimed", grantedCash, {
				questId = q.questId,
				isStory = false,
			})
			local plotIndex = PlotService.getPlayerPlotIndex(player) or 1
			local res = {
				questId = q.questId,
				rewardCash = grantedCash,
				rewardRep = grantedRep,
				isStory = false,
			}
			fireFX(player, "quest_claimed", plotIndex, 1, res)

			local title = if def then def.title else q.questId
			return true, string.format(
				"Misi '%s' selesai! +%s & +%d Reputasi!",
				title,
				FormatUtil.formatRupiah(grantedCash),
				grantedRep
			), res
		end
	end

	-- 2. Cek pada StoryMilestones ("Misi Warga Kampung" satu-kali)
	local storyDef = QuestsConfig.StoryMilestoneById[rawQuestId]
	if storyDef then
		local claimedMap = data.storyQuestsClaimed :: { [string]: boolean }
		if claimedMap[storyDef.id] == true then
			return false, "Misi Warga ini sudah pernah kamu klaim!", nil
		end

		local progress = computeStoryMilestoneProgress(player, data, storyDef)
		if progress < storyDef.target then
			return false, string.format("Syarat Misi Warga belum terpenuhi (%d/%d).", progress, storyDef.target), nil
		end

		claimedMap[storyDef.id] = true
		data.cash += storyDef.rewardCash
		data.lifetimeCommission += storyDef.rewardCash
		if storyDef.rewardRep > 0 then
			data.reputation += storyDef.rewardRep
		end

		refreshPlayerLeaderstatsSafe(player)
		if storyDef.rewardCash > 0 then
			AnalyticsService.logEconomy(
				player,
				"Source",
				"Rupiah",
				storyDef.rewardCash,
				data.cash,
				"QuestReward",
				storyDef.id,
				{ questId = storyDef.id, isStory = true }
			)
		end
		AnalyticsService.logCustom(player, "quest_claimed", storyDef.rewardCash, {
			questId = storyDef.id,
			isStory = true,
		})
		local plotIndex = PlotService.getPlayerPlotIndex(player) or 1
		local res = {
			questId = storyDef.id,
			rewardCash = storyDef.rewardCash,
			rewardRep = storyDef.rewardRep,
			isStory = true,
		}
		fireFX(player, "quest_claimed", plotIndex, 1, res)

		return true, string.format(
			"Misi Warga '%s' diklaim! +%s & +%d Reputasi!",
			storyDef.title,
			FormatUtil.formatRupiah(storyDef.rewardCash),
			storyDef.rewardRep
		), res
	end

	return false, "Misi tidak ditemukan atau sudah berganti hari.", nil
end

-- Menukar kode promo dari RedeemCodesConfig (uppercase + trim + anti-duplikat).
function QuestService.redeemCode(player: Player, rawCode: any): (boolean, string?, { [string]: any }?)
	if typeof(rawCode) ~= "string" or #rawCode > 64 then
		return false, "Format kode promo tidak valid.", nil
	end
	local cleanCode = RedeemCodesConfig.normalizeCode(rawCode)
	if cleanCode == "" then
		return false, "Ketik kode promo terlebih dahulu ya!", nil
	end

	local data = EconomyService.getPlayerData(player)
	if not data then
		return false, "Data pemain belum siap.", nil
	end
	ensureRetentionContainers(data)

	local codeDef = RedeemCodesConfig.getCode(cleanCode)
	if not codeDef or codeDef.active ~= true then
		return false, "Kode promo tidak dikenali atau sudah tidak berlaku.", nil
	end

	if data.redeemedCodes[cleanCode] == true then
		return false, string.format("Kode '%s' sudah pernah kamu klaim sebelumnya!", cleanCode), nil
	end

	-- Tandai terpakai secara atomik sebelum pemberian hadiah
	data.redeemedCodes[cleanCode] = true

	local now = os.time()
	if codeDef.cash > 0 then
		data.cash += codeDef.cash
		data.lifetimeCommission += codeDef.cash
	end
	if codeDef.reputation > 0 then
		data.reputation += codeDef.reputation
	end
	if codeDef.refillSmallNotes then
		applySmallNotesRefill(data, codeDef.smallNotes)
	end
	if codeDef.boostSec > 0 then
		local curExp = if isFiniteNumber(data.boostExpiresAt) then math.floor(data.boostExpiresAt) else 0
		data.boostExpiresAt = math.max(now, curExp) + codeDef.boostSec
	end

	refreshPlayerLeaderstatsSafe(player)
	if codeDef.cash > 0 then
		AnalyticsService.logEconomy(
			player,
			"Source",
			"Rupiah",
			codeDef.cash,
			data.cash,
			"RedeemCode",
			cleanCode,
			{ code = cleanCode }
		)
	end
	AnalyticsService.logCustom(player, "redeem_code_claimed", math.max(1, codeDef.cash), {
		code = cleanCode,
	})
	local plotIndex = PlotService.getPlayerPlotIndex(player) or 1
	local res = {
		code = cleanCode,
		rewardCash = codeDef.cash,
		rewardRep = codeDef.reputation,
		boostSec = codeDef.boostSec,
	}
	fireFX(player, "quest_claimed", plotIndex, 1, res)

	return true, string.format("Kode %s berhasil ditukar! %s", cleanCode, codeDef.description), res
end

-- Menghasilkan payload sinkronisasi lengkap M3 untuk dikirim melalui StateSync ke client (`m3-ui`).
function QuestService.getClientPayload(player: Player): { [string]: any }
	local data = EconomyService.getPlayerData(player)
	if not data then
		return {
			dailyStreak = 0,
			canClaimDaily = false,
			dailyCooldownRemainingSec = 0,
			questDayKey = QuestsConfig.getUtcDayKey(),
			dailyQuests = {},
			storyQuestsClaimed = {},
			redeemedCodes = {},
			customerpedia = {},
			goldenReceipts = {},
			goldenReceiptCount = 0,
			goldenReceiptBonusMult = 1.0,
			totalCustomersServed = 0,
		}
	end

	ensureRetentionContainers(data)
	local activeDaily = QuestService.ensureDailyQuests(player)
	local rebirthMult = getRebirthMultiplierForData(data)
	local canClaimDaily, dailyRemSec = QuestService.getDailyCooldownState(data, os.time())

	local uiQuests: { Types.QuestState } = {}
	for _, q in ipairs(activeDaily) do
		local def = QuestsConfig.DailyQuestById[q.questId]
		local baseCash = if def then def.rewardCash else (q.rewardCash or 25000)
		local scaledCash = if (not def or def.scaleWithRebirth) then math.floor(baseCash * rebirthMult) else baseCash
		local rep = if def then def.rewardRep else (q.rewardRep or 2)
		table.insert(uiQuests, {
			questId = q.questId,
			id = q.questId,
			kind = if def then def.kind else q.questId,
			category = "daily",
			isStory = false,
			title = if def then def.title else q.questId,
			description = if def then def.description else "",
			progress = math.min(q.target, math.max(0, math.floor(q.progress))),
			target = q.target,
			rewardCash = scaledCash,
			rewardRep = rep,
			claimed = q.claimed == true,
		})
	end

	local storyClaimedMap = data.storyQuestsClaimed :: { [string]: boolean }
	for _, sDef in ipairs(QuestsConfig.StoryMilestones) do
		local isClaimed = storyClaimedMap[sDef.id] == true
		local prog = computeStoryMilestoneProgress(player, data, sDef)
		table.insert(uiQuests, {
			questId = sDef.id,
			id = sDef.id,
			kind = sDef.kind,
			category = "story",
			isStory = true,
			title = sDef.title,
			description = sDef.description,
			progress = prog,
			target = sDef.target,
			rewardCash = sDef.rewardCash,
			rewardRep = sDef.rewardRep,
			claimed = isClaimed,
		})
	end

	local pediaOut: { [string]: Types.CustomerpediaEntry } = {}
	local rawPedia = data.customerpedia :: { [string]: Types.CustomerpediaEntry }
	local rawGolden = data.goldenReceipts :: { [string]: boolean }

	for _, archId in ipairs(CustomersConfig.ArchetypeOrder) do
		local existing = rawPedia[archId]
		local isGold = rawGolden[archId] == true
		if existing then
			pediaOut[archId] = {
				unlocked = existing.unlocked == true or (existing.servedCount or 0) > 0 or isGold,
				servedCount = math.max(0, math.floor(existing.servedCount or 0)),
				manualIdpelCount = math.max(0, math.floor(existing.manualIdpelCount or 0)),
				goldenUnlocked = isGold or (existing.goldenUnlocked == true),
				firstSeenAt = existing.firstSeenAt or 0,
			}
		else
			pediaOut[archId] = {
				unlocked = isGold,
				servedCount = if isGold then 1 else 0,
				manualIdpelCount = 0,
				goldenUnlocked = isGold,
				firstSeenAt = 0,
			}
		end
	end

	local goldenCopy: { [string]: boolean } = {}
	local goldenCount = 0
	for archId, val in pairs(rawGolden) do
		if val == true then
			goldenCopy[archId] = true
			goldenCount += 1
		end
	end
	data.goldenReceiptCount = goldenCount

	local redeemedCopy: { [string]: boolean } = {}
	for codeKey, val in pairs(data.redeemedCodes) do
		if val == true then
			redeemedCopy[codeKey] = true
		end
	end

	local storyClaimedCopy: { [string]: boolean } = {}
	for sId, val in pairs(storyClaimedMap) do
		if val == true then
			storyClaimedCopy[sId] = true
		end
	end

	return {
		dailyStreak = math.max(0, math.floor(data.dailyStreak or 0)),
		canClaimDaily = canClaimDaily,
		dailyCooldownRemainingSec = dailyRemSec,
		questDayKey = data.questDayKey,
		dailyQuests = uiQuests,
		storyQuestsClaimed = storyClaimedCopy,
		redeemedCodes = redeemedCopy,
		customerpedia = pediaOut,
		goldenReceipts = goldenCopy,
		goldenReceiptCount = goldenCount,
		goldenReceiptBonusMult = QuestService.getGoldenReceiptBonusMult(player),
		totalCustomersServed = math.max(0, math.floor(data.totalCustomersServed or 0)),
	}
end

function QuestService.init(remotes: Folder)
	remotesFolder = remotes
	if initialized then
		return
	end
	initialized = true

	-- Daftarkan provider bonus Struk Emas ke EconomyService tanpa circular require
	local econAny: any = EconomyService
	if typeof(econAny.setGoldenReceiptBonusProvider) == "function" then
		econAny.setGoldenReceiptBonusProvider(QuestService.getGoldenReceiptBonusMult)
	end
end

return QuestService
