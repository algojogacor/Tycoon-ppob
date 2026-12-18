--!strict
-- ShopModal.luau
-- Menu Toko & Upgrade 4 Tab bersih untuk Milestone 4:
--   1. Peralatan (PC, Printer, Laci Kas, QRIS, Router, Stabilizer)
--   2. Kenyamanan & Lahan (Papan Nama, Pendingin/AC, Kursi Tunggu, Perluasan Lahan, Loket Tambahan)
--   3. Karyawan (Rekrut Kasir R15, Pelatihan Karyawan)
--   4. Sultan (Draft) (5 GamePass & 5 DeveloperProduct dari MonetizationConfig, MODE DRAFT ID=0, ✓ AKTIF, tanpa prompt Robux)
-- Responsif HP kecil (568x320) hingga Desktop 1080p dengan ModalResponsiveScale, pure Frame ringan, cek prerequisite visual.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local AudioController = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Theme)

local ShopModal = {}

type TabId = "peralatan" | "kenyamanan" | "karyawan" | "vip"

type TabSpec = {
	id: TabId,
	label: string,
	isVip: boolean?,
}

local TABS: { TabSpec } = {
	{ id = "peralatan", label = "Peralatan" },
	{ id = "kenyamanan", label = "Kenyamanan & Lahan" },
	{ id = "karyawan", label = "Karyawan" },
	{ id = "vip", label = "Sultan (Draft)", isVip = true },
}

local TAB_ALIASES: { [string]: TabId } = {
	peralatan = "peralatan",
	alat = "peralatan",
	kenyamanan = "kenyamanan",
	lahan = "kenyamanan",
	fasilitas = "kenyamanan",
	karyawan = "karyawan",
	pegawai = "karyawan",
	vip = "vip",
	sultan = "vip",
	draft = "vip",
	sultan_draft = "vip",
}

-- Urutan tampil yang terstruktur & mudah dipindai pemain di tiap tab
local TAB_ORDER_MAP: { [string]: { tab: TabId, order: number } } = {
	pc_level = { tab = "peralatan", order = 1 },
	printer_level = { tab = "peralatan", order = 2 },
	drawer_level = { tab = "peralatan", order = 3 },
	cash_drawer_cap = { tab = "peralatan", order = 3 },
	qris_unlock = { tab = "peralatan", order = 4 },
	router_backup = { tab = "peralatan", order = 5 },
	wifi_router = { tab = "peralatan", order = 5 },
	stabilizer_listrik = { tab = "peralatan", order = 6 },

	sign_level = { tab = "kenyamanan", order = 1 },
	ac_level = { tab = "kenyamanan", order = 2 },
	seating_level = { tab = "kenyamanan", order = 3 },
	plot_expand = { tab = "kenyamanan", order = 4 },
	counter_unlock = { tab = "kenyamanan", order = 5 },

	hire_kasir = { tab = "karyawan", order = 1 },
	employee_count = { tab = "karyawan", order = 1 },
	employee_speed = { tab = "karyawan", order = 2 },
}

local GAMEPASS_ORDER = {
	"x2_komisi",
	"auto_collect",
	"fast_process_2x",
	"extra_employee",
	"vip_loket",
}

local DEVPRODUCT_ORDER = {
	"boost_komisi_30m",
	"spawn_vip_customer",
	"cash_pack_small",
	"cash_pack_med",
	"cash_pack_large",
}

local cardFrame: Frame? = nil
local cashHeaderLabel: TextLabel? = nil
local vipNoticeBanner: Frame? = nil
local contentScroll: ScrollingFrame? = nil
local tabButtons: { [TabId]: TextButton } = {}
local tabDots: { [TabId]: Frame } = {}

local activeTab: TabId = "peralatan"
local isOpen = false
local isDirty = true
local lastShopSignature = ""
local windowToken = 0
local activeTween: Tween? = nil

local function computeShopSignature(tabId: TabId, state: ClientState.SyncedState): string
	local parts: { string } = {
		tabId,
		tostring(math.floor(state.cash or 0)),
	}
	local upgKeys: { string } = {}
	if typeof(state.upgrades) == "table" then
		for k in pairs(state.upgrades) do
			table.insert(upgKeys, k)
		end
		table.sort(upgKeys)
		for _, k in ipairs(upgKeys) do
			table.insert(parts, k .. "=" .. tostring(state.upgrades[k]))
		end
	end
	local passKeys: { string } = {}
	if typeof(state.ownedPasses) == "table" then
		for k, v in pairs(state.ownedPasses) do
			if v == true then
				table.insert(passKeys, k)
			end
		end
		table.sort(passKeys)
		for _, k in ipairs(passKeys) do
			table.insert(parts, "pass:" .. k)
		end
	end
	return table.concat(parts, "|")
end

local onOpenedCallback: (() -> ())? = nil
local onClosedCallback: (() -> ())? = nil
local onRenameCallback: (() -> ())? = nil
local onDraftNoticeCallback: ((string) -> ())? = nil

function ShopModal.onOpened(cb: () -> ())
	onOpenedCallback = cb
end

function ShopModal.onClosed(cb: () -> ())
	onClosedCallback = cb
end

function ShopModal.onRenameClicked(cb: () -> ())
	onRenameCallback = cb
end

function ShopModal.onDraftNotice(cb: (string) -> ())
	onDraftNoticeCallback = cb
end

function ShopModal.isVisible(): boolean
	return isOpen and cardFrame ~= nil and cardFrame.Visible
end

function ShopModal.getActiveTab(): TabId
	return activeTab
end

local function isUpgradeDef(entry: any): boolean
	return typeof(entry) == "table"
		and typeof(entry.displayName) == "string"
		and typeof(entry.tiers) == "table"
		and typeof(entry.maxLevel) == "number"
end

local function resolveUpgradeTab(upgradeId: string, def: any): (TabId, number)
	local mapped = TAB_ORDER_MAP[upgradeId]
	if mapped then
		return mapped.tab, mapped.order
	end
	local cat = string.lower(tostring(def.category or ""))
	if cat == "karyawan" or cat == "pegawai" or cat == "employee" then
		return "karyawan", 50
	elseif cat == "fasilitas" or cat == "kenyamanan" or cat == "lahan" or cat == "comfort" then
		return "kenyamanan", 50
	end
	return "peralatan", 50
end

local function getUpgradeDisplayName(upgradeId: string): string
	local def = (UpgradesConfig :: any)[upgradeId]
	if isUpgradeDef(def) then
		return def.displayName
	end
	return upgradeId
end

local function evaluatePrerequisite(upgradeId: string, def: any, nextTier: any, upgrades: { [string]: number }): (boolean, string?)
	local cfgAny = UpgradesConfig :: any
	if typeof(cfgAny.checkPrerequisite) == "function" then
		local ok, passed, reason = pcall(cfgAny.checkPrerequisite, upgradeId, upgrades)
		if ok and typeof(passed) == "boolean" then
			return passed, if typeof(reason) == "string" and reason ~= "" then reason else nil
		end
	end

	local reqMap = if typeof(nextTier) == "table" then nextTier.requires else nil
	if typeof(reqMap) ~= "table" then
		return true, nil
	end

	for reqId, reqLevel in pairs(reqMap) do
		if typeof(reqId) == "string" and typeof(reqLevel) == "number" then
			local curLv = ClientState.getUpgradeLevel(reqId)
			if curLv < reqLevel then
				local reqName = getUpgradeDisplayName(reqId)
				return false, string.format("Butuh %s Lv.%d (saat ini Lv.%d)", reqName, reqLevel, curLv)
			end
		end
	end
	return true, nil
end

local function describeTierEffect(upgradeId: string, nextTier: any): string
	if typeof(nextTier) ~= "table" then
		return "Sudah mencapai level maksimal!"
	end
	if typeof(nextTier.description) == "string" and nextTier.description ~= "" then
		return nextTier.description
	end
	if typeof(nextTier.desc) == "string" and nextTier.desc ~= "" then
		return nextTier.desc
	end

	local parts: { string } = {}
	if typeof(nextTier.processSec) == "number" then
		table.insert(parts, string.format("Proses cek PC %.1f dtk", nextTier.processSec))
	end
	if typeof(nextTier.printSec) == "number" then
		table.insert(parts, string.format("Cetak struk %.1f dtk", nextTier.printSec))
	end
	if typeof(nextTier.lagChance) == "number" then
		table.insert(parts, string.format("Risiko lemot %d%%", math.floor(nextTier.lagChance * 100 + 0.5)))
	end
	if typeof(nextTier.jamChance) == "number" then
		table.insert(parts, string.format("Risiko macet %d%%", math.floor(nextTier.jamChance * 100 + 0.5)))
	end
	if typeof(nextTier.spawnMult) == "number" and nextTier.spawnMult > 1 then
		table.insert(parts, string.format("+%d%% ramai warga datang", math.floor((nextTier.spawnMult - 1) * 100 + 0.5)))
	end
	if typeof(nextTier.patienceDrainMult) == "number" then
		local savePct = math.floor((1.15 - nextTier.patienceDrainMult) * 100 + 0.5)
		if savePct > 0 then
			table.insert(parts, string.format("Ruangan sejuk (sabar lebih awet)", savePct))
		end
	end
	if typeof(nextTier.tipMult) == "number" and nextTier.tipMult > 1 then
		table.insert(parts, string.format("Bonus tip +%d%%", math.floor((nextTier.tipMult - 1) * 100 + 0.5)))
	end
	if typeof(nextTier.seats) == "number" and nextTier.seats > 0 then
		table.insert(parts, string.format("%d kursi tunggu nyaman", nextTier.seats))
	end
	if typeof(nextTier.capMult) == "number" and nextTier.capMult > 1 then
		table.insert(parts, string.format("Kapasitas laci ×%.1f", nextTier.capMult))
	end
	if nextTier.autoSuggest == true then
		table.insert(parts, "Buka fitur Saran Kembalian")
	end
	if typeof(nextTier.qrisChance) == "number" and nextTier.qrisChance > 0 then
		table.insert(parts, "Terima bayar QRIS tanpa kembalian fisik!")
	end
	if typeof(nextTier.timeoutChance) == "number" then
		table.insert(parts, string.format("Koneksi stabil (risiko putus %d%%)", math.floor(nextTier.timeoutChance * 100 + 0.5)))
	end
	if typeof(nextTier.commissionMult) == "number" and nextTier.commissionMult > 1 then
		table.insert(parts, string.format("Komisi +%d%% + buka lahan sayap", math.floor((nextTier.commissionMult - 1) * 100 + 0.5)))
	end
	if typeof(nextTier.counters) == "number" and nextTier.counters >= 2 then
		table.insert(parts, string.format("Buka Meja Loket #%d untuk pegawai", nextTier.counters))
	end
	if typeof(nextTier.count) == "number" and nextTier.count >= 1 then
		table.insert(parts, string.format("Aktifkan %d Kasir R15 otomatis", nextTier.count))
	end
	if typeof(nextTier.cycleSec) == "number" then
		table.insert(parts, string.format("Kecepatan kasir %.1f dtk/pelanggan", nextTier.cycleSec))
	end

	if #parts == 0 then
		if upgradeId == "router_backup" then
			return "Backup modem otomatis — cegah gangguan Router Wi-Fi putus!"
		elseif upgradeId == "stabilizer_listrik" then
			return "Stabilizer tegangan — cegah listrik MCB jeglek saat loket ramai!"
		elseif upgradeId == "hire_kasir" then
			return "Rekrut Kasir R15 otomatis untuk melayani pelanggan di loket tambahan!"
		elseif upgradeId == "drawer_level" then
			return "Perbesar kapasitas laci pecahan & aktifkan Saran Kembalian otomatis!"
		end
		return "Meningkatkan performa & kapasitas operasional loketmu."
	end
	return table.concat(parts, " • ")
end

local function collectTabUpgrades(targetTab: TabId): { { id: string, def: any, order: number } }
	local list: { { id: string, def: any, order: number } } = {}
	local seen: { [string]: boolean } = {}
	local cfgAny = UpgradesConfig :: any

	-- Prioritaskan urutan resmi UpgradesConfig.Order bila tersedia (12 upgrade M2)
	if typeof(cfgAny.Order) == "table" then
		for idx, id in ipairs(cfgAny.Order) do
			if typeof(id) == "string" and not seen[id] then
				local val = cfgAny[id] or (typeof(cfgAny.Definitions) == "table" and cfgAny.Definitions[id])
				if isUpgradeDef(val) then
					seen[id] = true
					local tab = resolveUpgradeTab(id, val)
					if tab == targetTab then
						table.insert(list, { id = id, def = val, order = idx })
					end
				end
			end
		end
	end

	for key, val in pairs(cfgAny) do
		if typeof(key) == "string" and not seen[key] and isUpgradeDef(val) then
			seen[key] = true
			local tab, ord = resolveUpgradeTab(key, val)
			if tab == targetTab then
				table.insert(list, { id = key, def = val, order = 100 + ord })
			end
		end
	end

	table.sort(list, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.id < b.id
	end)
	return list
end

function ShopModal.hasAnyAffordableUpgrade(state: ClientState.SyncedState): boolean
	for key, def in pairs(UpgradesConfig :: any) do
		if typeof(key) == "string" and isUpgradeDef(def) then
			local curLv = ClientState.getUpgradeLevel(key)
			if curLv < def.maxLevel then
				local nextTier = def.tiers[curLv + 1]
				if nextTier and typeof(nextTier.cost) == "number" and state.cash >= nextTier.cost then
					local prereqOk = evaluatePrerequisite(key, def, nextTier, state.upgrades)
					if prereqOk then
						return true
					end
				end
			end
		end
	end
	return false
end

local function hasAffordableInTab(tabId: TabId, state: ClientState.SyncedState): boolean
	if tabId == "vip" then
		return false
	end
	for _, entry in ipairs(collectTabUpgrades(tabId)) do
		local def = entry.def
		local curLv = ClientState.getUpgradeLevel(entry.id)
		if curLv < def.maxLevel then
			local nextTier = def.tiers[curLv + 1]
			if nextTier and typeof(nextTier.cost) == "number" and state.cash >= nextTier.cost then
				local prereqOk = evaluatePrerequisite(entry.id, def, nextTier, state.upgrades)
				if prereqOk then
					return true
				end
			end
		end
	end
	return false
end

local function clearScrollCards()
	if not contentScroll then
		return
	end
	for _, child in ipairs(contentScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

local function renderUpgradeCards(tabId: TabId, state: ClientState.SyncedState)
	if not contentScroll then
		return
	end
	local items = collectTabUpgrades(tabId)
	for idx, entry in ipairs(items) do
		local upgradeId = entry.id
		local def = entry.def
		local minLv = if typeof(def.minLevel) == "number" then def.minLevel else 0
		local maxLv = def.maxLevel :: number
		local curLv = math.max(minLv, ClientState.getUpgradeLevel(upgradeId))
		local curTier = def.tiers[curLv]
		local nextTier = if curLv < maxLv then def.tiers[curLv + 1] else nil
		local isMax = nextTier == nil

		local prereqOk, prereqReason = true, nil
		if not isMax then
			prereqOk, prereqReason = evaluatePrerequisite(upgradeId, def, nextTier, state.upgrades)
		end

		local nextCost = if nextTier and typeof(nextTier.cost) == "number" then nextTier.cost else 0
		local canBuy = (not isMax) and prereqOk and (state.cash >= nextCost)

		local card = Instance.new("Frame")
		card.Name = "ShopCard_" .. upgradeId
		card.Size = UDim2.fromOffset(420, 148)
		card.BackgroundColor3 = Theme.Colors.SurfaceWhite
		card.BorderSizePixel = 0
		card.LayoutOrder = idx
		card.Parent = contentScroll
		Theme.addCorner(card, 12)
		local strokeColor = if canBuy
			then Theme.Colors.Primary
			elseif not prereqOk then Theme.Colors.Warn
			else Theme.Colors.Border
		Theme.addStroke(card, strokeColor, if canBuy then 2 else 1.4)
		Theme.addPadding(card, 10, 10, 12, 12)

		-- Baris judul + badge level
		local topRow = Instance.new("Frame")
		topRow.Size = UDim2.new(1, 0, 0, 22)
		topRow.BackgroundTransparency = 1
		topRow.Parent = card

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -78, 1, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.AutoLocalize = false
		titleLbl.Text = def.displayName
		titleLbl.TextColor3 = Theme.Colors.TextMain
		titleLbl.Font = Theme.Fonts.Heading
		titleLbl.TextSize = 15
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.Parent = topRow

		local lvBadge = Instance.new("TextLabel")
		lvBadge.Size = UDim2.fromOffset(72, 22)
		lvBadge.Position = UDim2.new(1, 0, 0, 0)
		lvBadge.AnchorPoint = Vector2.new(1, 0)
		lvBadge.BackgroundColor3 = if isMax then Theme.Colors.PrimarySoft else Theme.Colors.SurfaceSubtle
		lvBadge.Text = if isMax then "MAKS" else string.format("Lv.%d/%d", curLv, maxLv)
		lvBadge.TextColor3 = if isMax then Theme.Colors.PrimaryDark else Theme.Colors.TextMain
		lvBadge.Font = Theme.Fonts.Heading
		lvBadge.TextSize = 11
		lvBadge.Parent = topRow
		Theme.addCorner(lvBadge, 6)

		-- Info tier saat ini
		local curName = if curTier and typeof(curTier.name) == "string" then curTier.name else "Belum terpasang"
		local nextName = if nextTier and typeof(nextTier.name) == "string" then nextTier.name else ""
		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(1, 0, 0, 18)
		subLbl.Position = UDim2.new(0, 0, 0, 24)
		subLbl.BackgroundTransparency = 1
		subLbl.AutoLocalize = false
		subLbl.Text = if isMax
			then "Terpasang: " .. curName
			else string.format("Saat ini: %s  →  %s", curName, nextName)
		subLbl.TextColor3 = Theme.Colors.TextMuted
		subLbl.Font = Theme.Fonts.SemiBold
		subLbl.TextSize = 11
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.Parent = card

		-- Area efek atau blok peringatan prerequisite
		if not isMax and not prereqOk then
			local lockBox = Instance.new("Frame")
			lockBox.Size = UDim2.new(1, 0, 0, 36)
			lockBox.Position = UDim2.new(0, 0, 0, 46)
			lockBox.BackgroundColor3 = Theme.Colors.WarnSoft
			lockBox.BorderSizePixel = 0
			lockBox.Parent = card
			Theme.addCorner(lockBox, 8)
			Theme.addStroke(lockBox, Theme.Colors.Warn, 1)
			Theme.addPadding(lockBox, 4, 4, 8, 8)

			local lockLbl = Instance.new("TextLabel")
			lockLbl.Size = UDim2.fromScale(1, 1)
			lockLbl.BackgroundTransparency = 1
			lockLbl.AutoLocalize = false
			lockLbl.Text = "🔒 " .. (prereqReason or "Syarat upgrade sebelumnya belum terpenuhi")
			lockLbl.TextColor3 = Theme.Colors.GoldText
			lockLbl.Font = Theme.Fonts.SemiBold
			lockLbl.TextSize = 11
			lockLbl.TextWrapped = true
			lockLbl.TextXAlignment = Enum.TextXAlignment.Left
			lockLbl.Parent = lockBox
		else
			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, 0, 0, 38)
			descLbl.Position = UDim2.new(0, 0, 0, 45)
			descLbl.BackgroundTransparency = 1
			descLbl.ClipsDescendants = true
			descLbl.AutoLocalize = false
			descLbl.Text = if isMax
				then "Upgrade sudah maksimal — performa loket optimal!"
				else describeTierEffect(upgradeId, nextTier)
			descLbl.TextColor3 = Theme.Colors.PrimaryDark
			descLbl.Font = Theme.Fonts.Body
			descLbl.TextSize = 12
			descLbl.TextWrapped = true
			descLbl.TextTruncate = Enum.TextTruncate.AtEnd
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextYAlignment = Enum.TextYAlignment.Top
			descLbl.Parent = card
		end

		-- Tombol beli bawah (>= 40px ramah jempol)
		local btnText: string
		local btnBg: Color3
		local btnTxtCol: Color3
		if isMax then
			btnText = "✓ SUDAH MAKSIMAL"
			btnBg = Theme.Colors.PrimarySoft
			btnTxtCol = Theme.Colors.PrimaryDark
		elseif not prereqOk then
			btnText = "🔒 TERKUNCI — " .. FormatUtil.formatRupiah(nextCost)
			btnBg = Theme.Colors.SurfaceSubtle
			btnTxtCol = Theme.Colors.TextMuted
		elseif canBuy then
			btnText = "BELI — " .. FormatUtil.formatRupiah(nextCost)
			btnBg = Theme.Colors.Primary
			btnTxtCol = Theme.Colors.TextInverse
		else
			local shortfall = math.max(0, nextCost - state.cash)
			btnText = string.format("%s (Kurang %s)", FormatUtil.formatRupiah(nextCost), FormatUtil.formatShortRupiah(shortfall))
			btnBg = Theme.Colors.BorderStrong
			btnTxtCol = Theme.Colors.TextInverse
		end

		local buyBtn = Theme.createButton({
			Name = "BuyUpgradeBtn_" .. upgradeId,
			Text = btnText,
			Size = UDim2.new(1, 0, 0, 40),
			Position = UDim2.new(0, 0, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BgColor = btnBg,
			TextColor = btnTxtCol,
			Font = Theme.Fonts.Heading,
			TextSize = 13,
			Radius = 9,
			Parent = card,
		})
		buyBtn.AutoLocalize = false
		buyBtn.Active = canBuy
		buyBtn.MouseButton1Click:Connect(function()
			if not canBuy then
				return
			end
			AudioController.play("sfx_ui_click")
			ClientState.requestBuyUpgrade(upgradeId)
		end)
	end
end

local function renderVipDraftCards(state: ClientState.SyncedState)
	if not contentScroll then
		return
	end
	local orderIdx = 0
	local ownedPasses = state.ownedPasses or {}

	local function buildDraftCard(kindLabel: string, isGamePass: boolean, itemKey: string, item: any, descText: string)
		orderIdx += 1
		local priceRobux = tonumber(item.draftPriceRobux) or 0
		local title = tostring(item.displayName or itemKey)
		local isOwned = isGamePass and (ownedPasses[itemKey] == true or ClientState.hasPass(itemKey))

		local card = Instance.new("Frame")
		card.Name = "VipDraft_" .. itemKey
		card.Size = UDim2.fromOffset(420, 148)
		card.BackgroundColor3 = if isOwned then Theme.Colors.PrimarySoft else Theme.Colors.GoldSoft
		card.BorderSizePixel = 0
		card.LayoutOrder = orderIdx
		card.Parent = contentScroll
		Theme.addCorner(card, 12)
		Theme.addStroke(card, if isOwned then Theme.Colors.Primary else Theme.Colors.Gold, if isOwned then 2.2 else 1.8)
		Theme.addPadding(card, 10, 10, 12, 12)

		local topRow = Instance.new("Frame")
		topRow.Size = UDim2.new(1, 0, 0, 22)
		topRow.BackgroundTransparency = 1
		topRow.Parent = card

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -132, 1, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.AutoLocalize = false
		titleLbl.RichText = false
		titleLbl.Text = title
		titleLbl.TextColor3 = Theme.Colors.TextMain
		titleLbl.Font = Theme.Fonts.Heading
		titleLbl.TextSize = 15
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.Parent = topRow

		local draftBadge = Instance.new("TextLabel")
		draftBadge.Name = "DraftModeBadge"
		draftBadge.Size = UDim2.fromOffset(126, 22)
		draftBadge.Position = UDim2.new(1, 0, 0, 0)
		draftBadge.AnchorPoint = Vector2.new(1, 0)
		draftBadge.BackgroundColor3 = Theme.Colors.Gold
		draftBadge.AutoLocalize = false
		draftBadge.RichText = false
		draftBadge.Text = "MODE DRAFT (ID=0)"
		draftBadge.TextColor3 = Theme.Colors.TextMain
		draftBadge.Font = Theme.Fonts.Heading
		draftBadge.TextSize = 11
		draftBadge.Parent = topRow
		Theme.addCorner(draftBadge, 6)

		-- Baris tipe item & badge ✓ AKTIF untuk GamePass yang dimiliki di state.ownedPasses
		local metaRow = Instance.new("Frame")
		metaRow.Size = UDim2.new(1, 0, 0, 18)
		metaRow.Position = UDim2.new(0, 0, 0, 24)
		metaRow.BackgroundTransparency = 1
		metaRow.Parent = card

		local kindLbl = Instance.new("TextLabel")
		kindLbl.Size = UDim2.new(1, if isOwned then -82 else 0, 1, 0)
		kindLbl.BackgroundTransparency = 1
		kindLbl.AutoLocalize = false
		kindLbl.RichText = false
		kindLbl.Text = string.format("%s  •  Harga Draft: R$ %d", kindLabel, priceRobux)
		kindLbl.TextColor3 = if isOwned then Theme.Colors.PrimaryDark else Theme.Colors.TextMuted
		kindLbl.Font = Theme.Fonts.SemiBold
		kindLbl.TextSize = 11
		kindLbl.TextTruncate = Enum.TextTruncate.AtEnd
		kindLbl.TextXAlignment = Enum.TextXAlignment.Left
		kindLbl.Parent = metaRow

		if isOwned then
			local activeBadge = Instance.new("TextLabel")
			activeBadge.Name = "OwnedPassBadge"
			activeBadge.Size = UDim2.fromOffset(76, 18)
			activeBadge.Position = UDim2.new(1, 0, 0, 0)
			activeBadge.AnchorPoint = Vector2.new(1, 0)
			activeBadge.BackgroundColor3 = Theme.Colors.Primary
			activeBadge.AutoLocalize = false
			activeBadge.RichText = false
			activeBadge.Text = "✓ AKTIF"
			activeBadge.TextColor3 = Theme.Colors.TextInverse
			activeBadge.Font = Theme.Fonts.Heading
			activeBadge.TextSize = 11
			activeBadge.Parent = metaRow
			Theme.addCorner(activeBadge, 5)
		end

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, 0, 0, 38)
		descLbl.Position = UDim2.new(0, 0, 0, 44)
		descLbl.BackgroundTransparency = 1
		descLbl.ClipsDescendants = true
		descLbl.AutoLocalize = false
		descLbl.RichText = false
		descLbl.Text = descText
		descLbl.TextColor3 = if isOwned then Theme.Colors.PrimaryDark else Theme.Colors.GoldText
		descLbl.Font = Theme.Fonts.Body
		descLbl.TextSize = 12
		descLbl.TextWrapped = true
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextYAlignment = Enum.TextYAlignment.Top
		descLbl.Parent = card

		local btnText = if isOwned
			then string.format("✓ AKTIF  •  R$ %d (Mode Draft)", priceRobux)
			else string.format("R$ %d  •  Uji Mode Draft", priceRobux)
		local btn = Theme.createButton({
			Name = "DraftBuy_" .. itemKey,
			Text = btnText,
			Size = UDim2.new(1, 0, 0, 40),
			Position = UDim2.new(0, 0, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BgColor = if isOwned then Theme.Colors.Primary else Theme.Colors.Gold,
			TextColor = if isOwned then Theme.Colors.TextInverse else Theme.Colors.TextMain,
			Font = Theme.Fonts.Heading,
			TextSize = 13,
			Radius = 9,
			Parent = card,
		})
		btn.AutoLocalize = false
		btn.RichText = false
		btn.MouseButton1Click:Connect(function()
			AudioController.play("sfx_ui_click")
			-- Konvensi M4: kirim "draft:<itemKey>" ke server via RequestBuyUpgrade (tanpa prompt Robux sisi client)
			ClientState.requestDraftItem(itemKey)
		end)
	end

	-- 1. Game Passes (read-only dari MonetizationConfig)
	local seenPass: { [string]: boolean } = {}
	for _, key in ipairs(GAMEPASS_ORDER) do
		local item = (MonetizationConfig.GamePasses :: any)[key]
		if typeof(item) == "table" then
			seenPass[key] = true
			buildDraftCard("GAME PASS", true, key, item, tostring(item.description or "Keuntungan permanen VIP Loket."))
		end
	end
	for key, item in pairs(MonetizationConfig.GamePasses :: any) do
		if not seenPass[key] and typeof(item) == "table" then
			buildDraftCard("GAME PASS", true, key, item, tostring(item.description or "Keuntungan permanen VIP Loket."))
		end
	end

	-- 2. Developer Products (read-only dari MonetizationConfig)
	local seenProd: { [string]: boolean } = {}
	local function describeDevProduct(item: any): string
		if typeof(item.description) == "string" and item.description ~= "" then
			return item.description
		end
		if typeof(item.baseCashReward) == "number" then
			return "Paket dana usaha instan senilai " .. FormatUtil.formatRupiah(item.baseCashReward) .. " (skala Rebirth)."
		end
		if typeof(item.durationSeconds) == "number" then
			local mins = math.max(1, math.floor(item.durationSeconds / 60))
			return string.format("Gandakan komisi transaksi 2x selama %d menit.", mins)
		end
		return "Panggil pelanggan VIP Juragan langsung ke antrean loketmu!"
	end

	for _, key in ipairs(DEVPRODUCT_ORDER) do
		local item = (MonetizationConfig.DeveloperProducts :: any)[key]
		if typeof(item) == "table" then
			seenProd[key] = true
			buildDraftCard("PRODUK ROBUX", false, key, item, describeDevProduct(item))
		end
	end
	for key, item in pairs(MonetizationConfig.DeveloperProducts :: any) do
		if not seenProd[key] and typeof(item) == "table" then
			buildDraftCard("PRODUK ROBUX", false, key, item, describeDevProduct(item))
		end
	end
end

local function refreshView(resetScroll: boolean?)
	local state = ClientState.getState()
	if cashHeaderLabel then
		cashHeaderLabel.Text = "Saldo: " .. FormatUtil.formatRupiah(state.cash)
	end

	for _, spec in ipairs(TABS) do
		local btn = tabButtons[spec.id]
		if btn then
			local isActive = (spec.id == activeTab)
			if spec.isVip then
				btn.BackgroundColor3 = if isActive then Theme.Colors.Gold else Theme.Colors.GoldSoft
				btn.TextColor3 = if isActive then Theme.Colors.TextMain else Theme.Colors.GoldText
			else
				btn.BackgroundColor3 = if isActive then Theme.Colors.Primary else Theme.Colors.SurfaceWhite
				btn.TextColor3 = if isActive then Theme.Colors.TextInverse else Theme.Colors.TextMain
			end
		end
		local dot = tabDots[spec.id]
		if dot then
			dot.Visible = hasAffordableInTab(spec.id, state)
		end
	end

	if vipNoticeBanner then
		vipNoticeBanner.Visible = (activeTab == "vip")
	end

	if contentScroll then
		if activeTab == "vip" then
			contentScroll.Position = UDim2.new(0, 14, 0, 140)
			contentScroll.Size = UDim2.new(1, -28, 1, -152)
		else
			contentScroll.Position = UDim2.new(0, 14, 0, 102)
			contentScroll.Size = UDim2.new(1, -28, 1, -114)
		end
		if resetScroll then
			contentScroll.CanvasPosition = Vector2.zero
		end
	end

	clearScrollCards()
	if activeTab == "vip" then
		renderVipDraftCards(state)
	else
		renderUpgradeCards(activeTab, state)
	end
	lastShopSignature = computeShopSignature(activeTab, state)
	isDirty = false
end

function ShopModal.open(defaultTab: string?)
	if not cardFrame then
		return
	end
	if typeof(defaultTab) == "string" and defaultTab ~= "" then
		local mapped = TAB_ALIASES[string.lower(defaultTab)]
		if mapped then
			activeTab = mapped
		end
	end
	windowToken += 1
	local myToken = windowToken
	isOpen = true

	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	refreshView(true)

	cardFrame.Position = UDim2.fromScale(0.5, 0.57)
	cardFrame.Visible = true
	if onOpenedCallback then
		onOpenedCallback()
	end

	local tw = TweenService:Create(
		cardFrame,
		TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.fromScale(0.5, 0.54) }
	)
	activeTween = tw
	tw.Completed:Connect(function()
		if windowToken == myToken and activeTween == tw then
			activeTween = nil
		end
	end)
	tw:Play()
end

function ShopModal.close()
	if not cardFrame then
		return
	end
	local wasOpen = isOpen
	windowToken += 1
	isOpen = false

	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end

	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(cardFrame) then
		GuiService.SelectedObject = nil
	end

	cardFrame.Visible = false
	if wasOpen and onClosedCallback then
		onClosedCallback()
	end
end

function ShopModal.toggle()
	if ShopModal.isVisible() then
		ShopModal.close()
	else
		ShopModal.open()
	end
end

function ShopModal.init(parentGui: ScreenGui)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	-- Panel toko responsif (920x468 di basis 1280x720 -> nyaman di HP lanskap maupun Desktop)
	local card = Instance.new("Frame")
	card.Name = "ShopModal"
	card.Size = UDim2.fromOffset(920, 468)
	card.Position = UDim2.fromScale(0.5, 0.54)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Theme.Colors.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.SelectionGroup = true
	card.Visible = false
	card.ZIndex = 20
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.Primary, 2)
	Theme.attachModalScale(card, { baseWidth = 920, baseHeight = 468, posScaleY = 0.54 })
	cardFrame = card

	-- Header hijau loket + aksen emas
	local header = Instance.new("Frame")
	header.Name = "ShopHeader"
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = Theme.Colors.Primary
	header.BorderSizePixel = 0
	header.Parent = card
	Theme.addCorner(header, 14)

	local headerFlat = Instance.new("Frame")
	headerFlat.Size = UDim2.new(1, 0, 0, 14)
	headerFlat.Position = UDim2.new(0, 0, 1, -14)
	headerFlat.BackgroundColor3 = Theme.Colors.Primary
	headerFlat.BorderSizePixel = 0
	headerFlat.Parent = header

	local goldLine = Instance.new("Frame")
	goldLine.Size = UDim2.new(1, 0, 0, 3)
	goldLine.Position = UDim2.new(0, 0, 1, -3)
	goldLine.BackgroundColor3 = Theme.Colors.Gold
	goldLine.BorderSizePixel = 0
	goldLine.Parent = header

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(1, -430, 1, 0)
	hTitle.Position = UDim2.new(0, 16, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.Text = "TOKO & UPGRADE LOKET PPOB"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 17
	hTitle.TextTruncate = Enum.TextTruncate.AtEnd
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local cashPill = Instance.new("Frame")
	cashPill.Size = UDim2.fromOffset(200, 30)
	cashPill.Position = UDim2.new(1, -208, 0.5, -1)
	cashPill.AnchorPoint = Vector2.new(1, 0.5)
	cashPill.BackgroundColor3 = Theme.Colors.GoldSoft
	cashPill.BorderSizePixel = 0
	cashPill.Parent = header
	Theme.addCorner(cashPill, 8)
	Theme.addPadding(cashPill, 0, 0, 10, 10)

	local cashLbl = Instance.new("TextLabel")
	cashLbl.Name = "ShopCashLabel"
	cashLbl.Size = UDim2.fromScale(1, 1)
	cashLbl.BackgroundTransparency = 1
	cashLbl.AutoLocalize = false
	cashLbl.Text = "Saldo: Rp0"
	cashLbl.TextColor3 = Theme.Colors.GoldText
	cashLbl.Font = Theme.Fonts.Heading
	cashLbl.TextSize = 13
	cashLbl.TextTruncate = Enum.TextTruncate.AtEnd
	cashLbl.Parent = cashPill
	cashHeaderLabel = cashLbl

	local renameBtn = Theme.createButton({
		Name = "ShopRenameBtn",
		Text = "UBAH NAMA",
		Size = UDim2.fromOffset(136, 36),
		Position = UDim2.new(1, -62, 0.5, -1),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 8,
		Parent = header,
	})
	renameBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		ShopModal.close()
		if onRenameCallback then
			onRenameCallback()
		end
	end)

	local closeBtn = Theme.createButton({
		Name = "CloseShopBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 36),
		Position = UDim2.new(1, -10, 0.5, -1),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.PrimaryDark,
		TextColor = Theme.Colors.TextInverse,
		TextSize = 16,
		Radius = 8,
		Parent = header,
	})
	closeBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		ShopModal.close()
	end)

	-- Baris 4 Tab bersih
	local tabBar = Instance.new("Frame")
	tabBar.Name = "ShopTabBar"
	tabBar.Size = UDim2.new(1, -28, 0, 40)
	tabBar.Position = UDim2.new(0, 14, 0, 56)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = card

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0.012, 0)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar

	table.clear(tabButtons)
	table.clear(tabDots)
	for idx, spec in ipairs(TABS) do
		local tBtn = Theme.createButton({
			Name = "Tab_" .. spec.id,
			Text = spec.label,
			Size = UDim2.new(0.241, 0, 1, 0),
			BgColor = if spec.isVip then Theme.Colors.GoldSoft else Theme.Colors.SurfaceWhite,
			TextColor = if spec.isVip then Theme.Colors.GoldText else Theme.Colors.TextMain,
			Font = Theme.Fonts.Heading,
			TextSize = 13,
			Radius = 9,
			LayoutOrder = idx,
			Parent = tabBar,
		})
		tBtn.AutoLocalize = false
		tBtn.TextTruncate = Enum.TextTruncate.AtEnd
		Theme.addStroke(tBtn, if spec.isVip then Theme.Colors.Gold else Theme.Colors.Border, 1.4)

		local dot = Instance.new("Frame")
		dot.Name = "TabDot"
		dot.Size = UDim2.fromOffset(10, 10)
		dot.Position = UDim2.new(1, -10, 0, 8)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BackgroundColor3 = Theme.Colors.Gold
		dot.Visible = false
		dot.Parent = tBtn
		Theme.addCorner(dot, 5)
		Theme.addStroke(dot, Theme.Colors.SurfaceWhite, 1.5)

		tBtn.MouseButton1Click:Connect(function()
			AudioController.play("sfx_ui_click")
			if activeTab ~= spec.id then
				activeTab = spec.id
				refreshView(true)
			end
		end)

		tabButtons[spec.id] = tBtn
		tabDots[spec.id] = dot
	end

	-- Pita informasi khusus tab Toko VIP [Draft]
	local vipBanner = Instance.new("Frame")
	vipBanner.Name = "VipDraftBanner"
	vipBanner.Size = UDim2.new(1, -28, 0, 30)
	vipBanner.Position = UDim2.new(0, 14, 0, 102)
	vipBanner.BackgroundColor3 = Theme.Colors.WarnSoft
	vipBanner.BorderSizePixel = 0
	vipBanner.Visible = false
	vipBanner.Parent = card
	Theme.addCorner(vipBanner, 8)
	Theme.addStroke(vipBanner, Theme.Colors.Warn, 1.2)
	Theme.addPadding(vipBanner, 0, 0, 10, 10)
	vipNoticeBanner = vipBanner

	local vipBannerText = Instance.new("TextLabel")
	vipBannerText.Size = UDim2.fromScale(1, 1)
	vipBannerText.BackgroundTransparency = 1
	vipBannerText.AutoLocalize = false
	vipBannerText.RichText = false
	vipBannerText.Text = "MODE DRAFT (ID=0) — Harga Robux di tab Sultan masih rancangan uji coba dan tidak memotong Robux."
	vipBannerText.TextColor3 = Theme.Colors.GoldText
	vipBannerText.Font = Theme.Fonts.SemiBold
	vipBannerText.TextSize = 12
	vipBannerText.TextTruncate = Enum.TextTruncate.AtEnd
	vipBannerText.TextXAlignment = Enum.TextXAlignment.Left
	vipBannerText.Parent = vipBanner

	-- ScrollingFrame 2 kolom (VerticalAlignment = Top wajib agar tidak loncat ke tengah per roblox-ui)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "ShopCardsScroll"
	scroll.Size = UDim2.new(1, -28, 1, -114)
	scroll.Position = UDim2.new(0, 14, 0, 102)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Theme.Colors.BorderStrong
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.Parent = card
	contentScroll = scroll

	Theme.addPadding(scroll, 2, 10, 2, 6)

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.486, 0, 0, 148)
	grid.CellPadding = UDim2.new(0.024, 0, 0, 10)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Left
	grid.VerticalAlignment = Enum.VerticalAlignment.Top
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	ClientState.onStateChanged(function(st)
		if not ShopModal.isVisible() then
			isDirty = true
			return
		end
		local sig = computeShopSignature(activeTab, st)
		if isDirty or sig ~= lastShopSignature then
			refreshView(false)
		end
	end)

	ClientState.onMonetizationPrompt(function(packet)
		local nameStr = tostring(packet.displayName or packet.key or "Item VIP")
		local notice = string.format("[Draft] %s belum diaktifkan untuk pembelian Robux.", nameStr)
		if onDraftNoticeCallback then
			onDraftNoticeCallback(notice)
		end
	end)
end

return ShopModal
