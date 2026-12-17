--!strict
-- EconomyService.luau
-- Sumber kebenaran server untuk saldo Rupiah, reputasi, baki pecahan kembalian (drawerStock),
-- nama loket pilihan pemain (preset aman + filter TextService), perhitungan komisi/tip, dan pembelian upgrade.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Types = require(ReplicatedStorage.Shared.Types)
local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local DataTemplate = require(script.Parent.DataTemplate)
local PlotService = require(script.Parent.PlotService)

local EconomyService = {}

-- Upgrade yang dibuka untuk inspeksi & pembelian di Upgrade Drawer (termasuk perluasan kavling 68x56)
EconomyService.M1_ENABLED_UPGRADES = {
	sign_level = true,
	pc_level = true,
	plot_expand = true,
}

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

local presetAllowlistMap: { [string]: string } = {}
for _, presetName in ipairs(EconomyService.LOKET_NAME_PRESETS) do
	presetAllowlistMap[string.lower(presetName)] = presetName
end

local playerStore: { [Player]: Types.PlayerData } = {}
local lastCustomNameAt: { [Player]: number } = {}
local lastPresetNameAt: { [Player]: number } = {}
local nameFilterInFlight: { [Player]: boolean } = {}
local validDenomMap: { [string]: number } = {}
local sortedDenomsDesc: { number } = {}

local remotesFolder: Folder? = nil

for _, val in ipairs(DenominationsConfig.Values) do
	validDenomMap[tostring(val)] = val
	table.insert(sortedDenomsDesc, val)
end
table.sort(sortedDenomsDesc, function(a, b)
	return a > b
end)

local function cloneDrawerStock(stock: Types.DrawerStock): Types.DrawerStock
	local copy: Types.DrawerStock = {}
	for k, v in pairs(stock) do
		copy[k] = v
	end
	return copy
end

local function cloneUpgrades(upgrades: Types.UpgradeLevels): Types.UpgradeLevels
	return {
		pc_level = upgrades.pc_level,
		printer_level = upgrades.printer_level,
		seating_level = upgrades.seating_level,
		ac_level = upgrades.ac_level,
		sign_level = upgrades.sign_level,
		qris_unlock = upgrades.qris_unlock,
		plot_expand = upgrades.plot_expand,
		counter_unlock = upgrades.counter_unlock,
		employee_count = upgrades.employee_count,
		employee_speed = upgrades.employee_speed,
		cash_drawer_cap = upgrades.cash_drawer_cap,
		wifi_router = upgrades.wifi_router,
	}
end

function EconomyService.init(remotes: Folder)
	remotesFolder = remotes
end

function EconomyService.initPlayer(player: Player): Types.PlayerData
	local data = DataTemplate.createDefault() :: Types.PlayerData
	playerStore[player] = data
	return data
end

function EconomyService.cleanupPlayer(player: Player)
	playerStore[player] = nil
	lastCustomNameAt[player] = nil
	lastPresetNameAt[player] = nil
	nameFilterInFlight[player] = nil
end

function EconomyService.getPlayerData(player: Player): Types.PlayerData?
	return playerStore[player]
end

function EconomyService.syncState(player: Player, plotIndex: number?)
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

	stateSync:FireClient(player, {
		loketName = data.loketName,
		gangName = gangName,
		cash = data.cash,
		lifetimeCommission = data.lifetimeCommission,
		reputation = data.reputation,
		rebirthCount = data.rebirthCount,
		tutorialsCompleted = data.tutorialsCompleted,
		drawerStock = cloneDrawerStock(data.drawerStock),
		upgrades = cloneUpgrades(data.upgrades),
		settings = {
			musicMuted = data.settings.musicMuted,
			sfxMuted = data.settings.sfxMuted,
			lowGraphics = data.settings.lowGraphics,
		},
		plotIndex = resolvedPlotIndex,
		m1EnabledUpgrades = EconomyService.M1_ENABLED_UPGRADES,
	})
end

function EconomyService.sendToast(player: Player, level: "info" | "warn" | "error" | "success", text: string)
	if not remotesFolder then
		return
	end
	local toastRemote = remotesFolder:FindFirstChild("NotificationToast")
	if toastRemote and toastRemote:IsA("RemoteEvent") then
		toastRemote:FireClient(player, {
			level = level,
			text = text,
		})
	end
end

-- Memecah uang bayaran pelanggan menjadi pecahan Rupiah nyata (100k, 50k, 20k, dst.)
function EconomyService.decomposeAmountToNotes(amount: number): Types.DrawerStock
	local notes: Types.DrawerStock = {}
	local remaining = math.max(0, math.floor(amount))
	for _, denom in ipairs(sortedDenomsDesc) do
		local count = math.floor(remaining / denom)
		if count > 0 then
			notes[tostring(denom)] = count
			remaining -= count * denom
		end
	end
	return notes
end

-- Mengecek apakah stok laci kas saat ini mampu membentuk kembalian persis `targetChange`
function EconomyService.suggestChange(stock: Types.DrawerStock, targetChange: number): Types.DrawerStock?
	if targetChange == 0 then
		return {}
	end
	if targetChange < 0 or targetChange % 1000 ~= 0 then
		return nil
	end

	local remaining = targetChange
	local plan: Types.DrawerStock = {}

	for _, denom in ipairs(sortedDenomsDesc) do
		if remaining <= 0 then
			break
		end
		local key = tostring(denom)
		local avail = stock[key] or 0
		if avail > 0 and denom <= remaining then
			local useCount = math.min(avail, math.floor(remaining / denom))
			if useCount > 0 then
				plan[key] = useCount
				remaining -= useCount * denom
			end
		end
	end

	if remaining == 0 then
		return plan
	end
	return nil
end

function EconomyService.canMakeChange(stock: Types.DrawerStock, targetChange: number): boolean
	return EconomyService.suggestChange(stock, targetChange) ~= nil
end

-- Validasi 100% di server atas pecahan kembalian yang dipilih pemain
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
	if typeof(selectedNotes) ~= "table" then
		return false, "Format pecahan kembalian tidak valid."
	end

	local totalSelected = 0
	local sanitized: { [string]: number } = {}

	for rawKey, rawQty in pairs(selectedNotes) do
		if typeof(rawKey) ~= "string" or typeof(rawQty) ~= "number" then
			return false, "Data pecahan tidak valid."
		end
		local denomVal = validDenomMap[rawKey]
		if not denomVal then
			return false, "Pecahan uang tidak dikenali."
		end
		if rawQty ~= rawQty or rawQty == math.huge or rawQty == -math.huge then
			return false, "Jumlah lembar tidak valid."
		end
		if rawQty < 0 or math.floor(rawQty) ~= rawQty or rawQty > 500 then
			return false, "Jumlah lembar pecahan harus bilangan bulat positif."
		end
		if rawQty > 0 then
			local available = data.drawerStock[rawKey] or 0
			if rawQty > available then
				return false, string.format(
					"Stok pecahan %s di laci kurang (tersedia %d lembar).",
					FormatUtil.formatRupiah(denomVal),
					available
				)
			end
			sanitized[rawKey] = rawQty
			totalSelected += denomVal * rawQty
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

	-- Commit atomik ke drawerStock: kurangi kembalian lalu masukkan uang bayaran pelanggan
	for denomKey, qty in pairs(sanitized) do
		data.drawerStock[denomKey] = (data.drawerStock[denomKey] or 0) - qty
	end

	local receivedNotes = EconomyService.decomposeAmountToNotes(paidAmount)
	for denomKey, qty in pairs(receivedNotes) do
		data.drawerStock[denomKey] = (data.drawerStock[denomKey] or 0) + qty
	end

	return true, nil
end

export type RewardBreakdown = {
	commission: number,
	tip: number,
	manualBonus: number,
	totalCashEarned: number,
	reputationGain: number,
}

function EconomyService.awardTransactionReward(
	player: Player,
	order: Types.TransactionOrder,
	patienceRatio: number,
	archetypeTipMult: number,
	usedManualIdpel: boolean,
	billCountMatched: boolean
): RewardBreakdown
	local data = playerStore[player] :: Types.PlayerData

	local expandTier = UpgradesConfig.plot_expand.tiers[data.upgrades.plot_expand] or UpgradesConfig.plot_expand.tiers[0]
	local acTier = UpgradesConfig.ac_level.tiers[data.upgrades.ac_level] or UpgradesConfig.ac_level.tiers[0]

	local branchMult = expandTier.commissionMult or 1.0
	local rebirthMult = 1 + (data.rebirthCount * 0.75)
	local baseCommission = order.baseCommission

	local finalCommission = math.floor(baseCommission * branchMult * rebirthMult)

	local clampedRatio = math.clamp(patienceRatio, 0, 1)
	local satisfactionFactor = 0.1 + (clampedRatio * 0.25)
	if billCountMatched then
		satisfactionFactor += 0.05
	end
	local tip = math.floor(baseCommission * satisfactionFactor * archetypeTipMult * (acTier.tipMult or 1.0) * rebirthMult)

	local manualBonus = if usedManualIdpel then 500 else 0
	local totalCashEarned = finalCommission + tip + manualBonus

	local repGain = 2
	if clampedRatio >= 0.5 then
		repGain += 1
	end
	if billCountMatched and order.billCount >= 2 then
		repGain += 1
	end

	data.cash += totalCashEarned
	data.lifetimeCommission += totalCashEarned
	data.reputation += repGain
	data.tutorialsCompleted += 1

	return {
		commission = finalCommission,
		tip = tip,
		manualBonus = manualBonus,
		totalCashEarned = totalCashEarned,
		reputationGain = repGain,
	}
end

function EconomyService.penalizeAngryLeave(player: Player)
	local data = playerStore[player]
	if not data then
		return
	end
	data.reputation = math.max(0, data.reputation - 1)
end

function EconomyService.buyUpgrade(player: Player, upgradeId: any): (boolean, string?, number?)
	local data = playerStore[player]
	if not data then
		return false, "Data pemain tidak ditemukan.", nil
	end
	if typeof(upgradeId) ~= "string" then
		return false, "ID upgrade tidak valid.", nil
	end
	if not EconomyService.M1_ENABLED_UPGRADES[upgradeId] then
		return false, "Upgrade ini belum dibuka di Milestone 1.", nil
	end

	local upgradeDef = (UpgradesConfig :: any)[upgradeId]
	if not upgradeDef then
		return false, "Upgrade tidak ditemukan.", nil
	end

	local currentLevel = (data.upgrades :: any)[upgradeId] :: number?
	if currentLevel == nil then
		return false, "Level upgrade tidak valid.", nil
	end
	if currentLevel >= upgradeDef.maxLevel then
		return false, upgradeDef.displayName .. " sudah level maksimal!", nil
	end

	local nextLevel = currentLevel + 1
	local nextTier = upgradeDef.tiers[nextLevel]
	if not nextTier then
		return false, "Tier upgrade berikutnya tidak ditemukan.", nil
	end

	local cost = nextTier.cost :: number
	if data.cash < cost then
		return false, string.format(
			"Saldo kurang! Butuh %s lagi.",
			FormatUtil.formatRupiah(cost - data.cash)
		), nil
	end

	data.cash -= cost
	local upgradesMap = data.upgrades :: { [string]: number }
	upgradesMap[upgradeId] = nextLevel

	return true, string.format("Berhasil upgrade %s ke %s!", upgradeDef.displayName, nextTier.name), nextLevel
end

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
			local waitSec = math.max(1, math.ceil(CUSTOM_NAME_COOLDOWN_SEC - (now - lastCustom)))
			return false, string.format(
				"Tunggu %d detik lagi untuk ketik nama baru, atau pilih nama preset instan!",
				waitSec
			)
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
			return false, "Filter teks sedang sibuk. Coba lagi sebentar atau pilih nama preset ya!"
		end

		local filtered = string.gsub(filteredOrErr, "%c", "")
		filtered = string.gsub(filtered, "%s+", " ")
		filtered = string.match(filtered, "^%s*(.-)%s*$") or ""

		local strippedCheck = string.gsub(filtered, "[#%s%p]", "")
		if filtered == "" or strippedCheck == "" or string.find(filtered, "⏱", 1, true) ~= nil then
			return false, "Nama loket tersebut disensor sistem. Yuk pakai nama lain yang sopan atau pilih preset!"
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

return EconomyService
