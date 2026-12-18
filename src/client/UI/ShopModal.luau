--!strict
-- ShopModal.luau
-- Menu Toko Perlengkapan Loket 4 Tab untuk Milestone 4:
--   1. Peralatan (Komputer, Printer, Laci Kas, QRIS, Router, Stabilizer)
--   2. Ruang Loket (Papan Nama, Pendingin, Kursi Tunggu, Perluasan Bangunan, Meja Tambahan)
--   3. Pegawai (Rekrut Pegawai Kasir)
--   4. Paket Juragan (Contoh paket kemitraan dari MonetizationConfig dalam uji coba gratis tanpa prompt Robux)
-- Responsif HP kecil (568x320) hingga Desktop 1080p dengan ModalResponsiveScale, pure Frame ringan, cek syarat bertahap.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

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
	{ id = "kenyamanan", label = "Ruang Loket" },
	{ id = "karyawan", label = "Pegawai" },
	{ id = "vip", label = "Paket Juragan", isVip = true },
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

local DIEGETIC_TIER_DESCRIPTIONS: { [string]: { [number]: string } } = {
	sign_level = {
		[1] = "Spanduk terpal terang di depan teras supaya warga gang mudah melihat loketmu.",
		[2] = "Spanduk cetak tebal yang rapi, menarik warga dari jalan kampung sebelah.",
		[3] = "Papan lampu hangat yang tetap menyala jelas saat sore dan malam hari.",
		[4] = "Papan nama terang di mulut gang, dikenal sampai pedagang dan juragan ruko.",
	},
	pc_level = {
		[2] = "Tambah keping memori supaya layar tagihan tidak gampang membeku.",
		[3] = "Komputer meja layar datar yang enteng dipakai mengetik nomor pelanggan.",
		[4] = "Dua layar kerja sekaligus supaya cek berkas dan tagihan jauh lebih sigap.",
		[5] = "Perangkat kasir rakitan terbaik, buka layar layanan terasa ringan.",
	},
	printer_level = {
		[2] = "Ganti pita baru dan bersihkan roda kertas supaya cetakan struk jarang selip.",
		[3] = "Dilengkapi dudukan kertas gulung panjang untuk antrean warga yang padat.",
		[4] = "Mesin cetak paku baja yang tangguh mencetak struk berlembar-lembar.",
		[5] = "Mesin cetak loket kelas berat, hasil ketikan tajam dan tarikan kertas mulus.",
	},
	ac_level = {
		[1] = "Kipas angin berdiri buat mengusir pengap di ruang tunggu teras loket.",
		[2] = "Pendingin dinding satu unit, warga betah mengantre di dalam ruangan adem.",
		[3] = "Dua pendingin dinding dengan penyaring udara, ruang loket sejuk sepanjang hari.",
	},
	seating_level = {
		[1] = "Empat kursi plastik di ruang tunggu supaya warga tidak pegal berdiri.",
		[2] = "Enam bangku besi deret seperti ruang tunggu balai warga yang rapi.",
		[3] = "Delapan kursi busa empuk buat warga lanjut usia dan ibu-ibu yang mengantre.",
	},
	drawer_level = {
		[2] = "Laci besi bersekat rapi yang muat lebih banyak uang receh kembalian.",
		[3] = "Laci kas besar berlapis baja, sanggup menampung tumpukan uang pecahan harian.",
	},
	counter_unlock = {
		[2] = "Buka meja pelayanan kedua di sayap kanan untuk ditempati pegawai kasir.",
		[3] = "Buka meja pelayanan ketiga supaya tiga antrean warga bisa jalan bersamaan.",
	},
	plot_expand = {
		[1] = "Renovasi teras jadi ruang kaca lebih lega dan siapkan tempat untuk meja kedua.",
		[2] = "Bangun ruko penuh dua sayap, sanggup menampung tiga meja pelayanan sekaligus.",
	},
	hire_kasir = {
		[1] = "Pekerjakan pegawai kasir pertama untuk menjaga meja kedua dan mengumpulkan setoran.",
		[2] = "Pekerjakan pegawai kasir kedua di meja ketiga supaya antrean panjang cepat terurai.",
	},
	qris_unlock = {
		[1] = "Pasang papan kode bayar nontunai di meja, praktis tanpa repot menghitung receh.",
	},
	router_backup = {
		[1] = "Perangkat pemancar cadangan dua antena supaya sambungan loket tidak gampang putus.",
	},
	stabilizer_listrik = {
		[1] = "Penjaga tegangan arus supaya sekring loket tidak mudah turun saat semua alat menyala.",
	},
}

local DIEGETIC_VIP_TITLES: { [string]: string } = {
	x2_komisi = "Setoran Mitra Ganda",
	auto_collect = "Setoran Baki Otomatis",
	vip_loket = "Ruko Mitra Utama",
	extra_employee = "Pegawai Tambahan",
	fast_process_2x = "Jalur Mitra Prioritas",
	cash_pack_small = "Suntikan Modal Kecil",
	cash_pack_med = "Suntikan Modal Sedang",
	cash_pack_large = "Suntikan Modal Besar",
	boost_komisi_30m = "Kabar Loket Ramai",
	spawn_vip_customer = "Undangan Juragan Ruko",
}

local DIEGETIC_VIP_DESCRIPTIONS: { [string]: string } = {
	x2_komisi = "Komisi jasa loket dari setiap pembayaran tagihan warga menjadi dua kali lipat.",
	auto_collect = "Uang hasil pelayanan pegawai kasir langsung masuk ke pembukuan kasmu.",
	vip_loket = "Dekorasi ruko kehormatan, laci kembalian lebih lapang, dan warga ruko besar lebih sering mampir.",
	extra_employee = "Tambah satu kursi tugas untuk pegawai kasir bantu melayani warga.",
	fast_process_2x = "Sambungan cek tagihan di komputer dan gerak mesin cetak struk jauh lebih gegas.",
	cash_pack_small = "Tambahan modal tunai Rp75.000 untuk mengisi kas harian loket.",
	cash_pack_med = "Tambahan modal tunai Rp200.000 untuk belanja perlengkapan ruko.",
	cash_pack_large = "Tambahan modal tunai Rp500.000 untuk perluasan ruko besar.",
	boost_komisi_30m = "Selama setengah jam komisi jasa pelayanan loket menjadi dua kali lipat.",
	spawn_vip_customer = "Mengundang langganan pemilik ruko besar untuk datang bertransaksi di loketmu.",
}

local function humanizeShopCopy(raw: string): string
	local s = string.gsub(raw, "—", "-")
	s = string.gsub(s, "–", "-")
	s = string.gsub(s, "Kasir R15", "pegawai kasir")
	s = string.gsub(s, "karyawan NPC", "pegawai kasir")
	s = string.gsub(s, "Lv%.(%d+)", "Level %1")
	s = string.gsub(s, "Butuh ", "Pasang ")
	s = string.gsub(s, "%s*%+?%-?%d+%%", "")
	s = string.gsub(s, "%s%s+", " ")
	return (string.match(s, "^%s*(.-)%s*$") or s)
end

local function evaluatePrerequisite(
	upgradeId: string,
	def: any,
	nextTier: any,
	upgrades: { [string]: number }
): (boolean, string?)
	local cfgAny = UpgradesConfig :: any
	if typeof(cfgAny.checkPrerequisite) == "function" then
		local ok, passed, reason = pcall(cfgAny.checkPrerequisite, upgradeId, upgrades)
		if ok and typeof(passed) == "boolean" then
			local cleanedReason = if typeof(reason) == "string" and reason ~= "" then humanizeShopCopy(reason) else nil
			return passed, cleanedReason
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
				return false, string.format("Pasang %s Level %d dulu (sekarang Level %d).", reqName, reqLevel, curLv)
			end
		end
	end
	return true, nil
end

local function describeTierEffect(upgradeId: string, nextLevel: number, nextTier: any): string
	if typeof(nextTier) ~= "table" then
		return "Perlengkapan terbaik sudah terpasang di loketmu."
	end
	local byUpgrade = DIEGETIC_TIER_DESCRIPTIONS[upgradeId]
	if byUpgrade and typeof(byUpgrade[nextLevel]) == "string" then
		return byUpgrade[nextLevel]
	end
	if typeof(nextTier.description) == "string" and nextTier.description ~= "" then
		return humanizeShopCopy(nextTier.description)
	end
	if typeof(nextTier.desc) == "string" and nextTier.desc ~= "" then
		return humanizeShopCopy(nextTier.desc)
	end
	return "Melengkapi peralatan kerja supaya pelayanan warga di loket makin lancar."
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
		topRow.Size = UDim2.new(1, 0, 0, 24)
		topRow.BackgroundTransparency = 1
		topRow.Parent = card

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -94, 1, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.AutoLocalize = false
		titleLbl.Text = def.displayName
		titleLbl.TextColor3 = Theme.Colors.TextMain
		titleLbl.Font = Theme.Fonts.Heading
		titleLbl.TextSize = 16
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.Parent = topRow

		local lvBadge = Instance.new("TextLabel")
		lvBadge.Size = UDim2.fromOffset(88, 24)
		lvBadge.Position = UDim2.new(1, 0, 0, 0)
		lvBadge.AnchorPoint = Vector2.new(1, 0)
		lvBadge.BackgroundColor3 = if isMax then Theme.Colors.PrimarySoft else Theme.Colors.SurfaceSubtle
		lvBadge.Text = string.format("Level %d/%d", curLv, maxLv)
		lvBadge.TextColor3 = if isMax then Theme.Colors.PrimaryDark else Theme.Colors.TextMain
		lvBadge.Font = Theme.Fonts.Heading
		lvBadge.TextSize = 12
		lvBadge.Parent = topRow
		Theme.addCorner(lvBadge, 6)

		-- Info level perangkat saat ini -> level berikutnya (sesuai arahan #151)
		local curName = if curTier and typeof(curTier.name) == "string" then curTier.name else "Belum terpasang"
		local nextName = if nextTier and typeof(nextTier.name) == "string" then nextTier.name else ""
		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(1, 0, 0, 20)
		subLbl.Position = UDim2.new(0, 0, 0, 26)
		subLbl.BackgroundTransparency = 1
		subLbl.AutoLocalize = false
		subLbl.Text = if isMax
			then string.format("Level %d: %s (Lengkap)", curLv, curName)
			else string.format("Level %d: %s  ->  Level %d: %s", curLv, curName, curLv + 1, nextName)
		subLbl.TextColor3 = Theme.Colors.TextMuted
		subLbl.Font = Theme.Fonts.SemiBold
		subLbl.TextSize = 13
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.Parent = card

		-- Area efek atau blok peringatan prerequisite
		if not isMax and not prereqOk then
			local lockBox = Instance.new("Frame")
			lockBox.Size = UDim2.new(1, 0, 0, 44)
			lockBox.Position = UDim2.new(0, 0, 0, 48)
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
			lockLbl.Text = (prereqReason or "Perlengkapan tahap sebelumnya belum dipasang.")
			lockLbl.TextColor3 = Theme.Colors.GoldText
			lockLbl.Font = Theme.Fonts.SemiBold
			lockLbl.TextSize = 13
			lockLbl.TextWrapped = true
			lockLbl.TextXAlignment = Enum.TextXAlignment.Left
			lockLbl.Parent = lockBox
		else
			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, 0, 0, 46)
			descLbl.Position = UDim2.new(0, 0, 0, 48)
			descLbl.BackgroundTransparency = 1
			descLbl.ClipsDescendants = true
			descLbl.AutoLocalize = false
			descLbl.Text = if isMax
				then "Perlengkapan terbaik sudah terpasang di loketmu."
				else describeTierEffect(upgradeId, curLv + 1, nextTier)
			descLbl.TextColor3 = Theme.Colors.PrimaryDark
			descLbl.Font = Theme.Fonts.Body
			descLbl.TextSize = 14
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
			btnText = "SUDAH TERPASANG"
			btnBg = Theme.Colors.PrimarySoft
			btnTxtCol = Theme.Colors.PrimaryDark
		elseif not prereqOk then
			btnText = "BELUM SIAP - " .. FormatUtil.formatRupiah(nextCost)
			btnBg = Theme.Colors.SurfaceSubtle
			btnTxtCol = Theme.Colors.TextMuted
		elseif canBuy then
			btnText = "PASANG - " .. FormatUtil.formatRupiah(nextCost)
			btnBg = Theme.Colors.Primary
			btnTxtCol = Theme.Colors.TextInverse
		else
			local shortfall = math.max(0, nextCost - state.cash)
			btnText =
				string.format("%s (Kurang %s)", FormatUtil.formatRupiah(nextCost), FormatUtil.formatShortRupiah(shortfall))
			btnBg = Theme.Colors.SurfaceSubtle
			btnTxtCol = Theme.Colors.TextMuted
		end

		local buyBtn = Theme.createButton({
			Name = "BuyUpgradeBtn_" .. upgradeId,
			Text = btnText,
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.new(0, 0, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BgColor = btnBg,
			TextColor = btnTxtCol,
			Font = Theme.Fonts.Heading,
			TextSize = 14,
			Radius = 9,
			Parent = card,
		})
		buyBtn.AutoLocalize = false
		buyBtn.Active = canBuy
		buyBtn.Activated:Connect(function()
			if not canBuy then
				return
			end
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
		local title = DIEGETIC_VIP_TITLES[itemKey] or humanizeShopCopy(tostring(item.displayName or itemKey))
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
		topRow.Size = UDim2.new(1, 0, 0, 24)
		topRow.BackgroundTransparency = 1
		topRow.Parent = card

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -142, 1, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.AutoLocalize = false
		titleLbl.RichText = false
		titleLbl.Text = title
		titleLbl.TextColor3 = Theme.Colors.TextMain
		titleLbl.Font = Theme.Fonts.Heading
		titleLbl.TextSize = 16
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.Parent = topRow

		local draftBadge = Instance.new("TextLabel")
		draftBadge.Name = "DraftModeBadge"
		draftBadge.Size = UDim2.fromOffset(136, 24)
		draftBadge.Position = UDim2.new(1, 0, 0, 0)
		draftBadge.AnchorPoint = Vector2.new(1, 0)
		draftBadge.BackgroundColor3 = Theme.Colors.Gold
		draftBadge.AutoLocalize = false
		draftBadge.RichText = false
		draftBadge.Text = "UJI COBA GRATIS"
		draftBadge.TextColor3 = Theme.Colors.TextMain
		draftBadge.Font = Theme.Fonts.Heading
		draftBadge.TextSize = 12
		draftBadge.Parent = topRow
		Theme.addCorner(draftBadge, 6)

		-- Baris tipe item & badge AKTIF untuk GamePass yang dimiliki di state.ownedPasses
		local metaRow = Instance.new("Frame")
		metaRow.Size = UDim2.new(1, 0, 0, 20)
		metaRow.Position = UDim2.new(0, 0, 0, 26)
		metaRow.BackgroundTransparency = 1
		metaRow.Parent = card

		local kindLbl = Instance.new("TextLabel")
		kindLbl.Size = UDim2.new(1, if isOwned then -86 else 0, 1, 0)
		kindLbl.BackgroundTransparency = 1
		kindLbl.AutoLocalize = false
		kindLbl.RichText = false
		kindLbl.Text = string.format("%s  •  Rencana R$ %d", kindLabel, priceRobux)
		kindLbl.TextColor3 = if isOwned then Theme.Colors.PrimaryDark else Theme.Colors.TextMuted
		kindLbl.Font = Theme.Fonts.SemiBold
		kindLbl.TextSize = 13
		kindLbl.TextTruncate = Enum.TextTruncate.AtEnd
		kindLbl.TextXAlignment = Enum.TextXAlignment.Left
		kindLbl.Parent = metaRow

		if isOwned then
			local activeBadge = Instance.new("TextLabel")
			activeBadge.Name = "OwnedPassBadge"
			activeBadge.Size = UDim2.fromOffset(80, 20)
			activeBadge.Position = UDim2.new(1, 0, 0, 0)
			activeBadge.AnchorPoint = Vector2.new(1, 0)
			activeBadge.BackgroundColor3 = Theme.Colors.Primary
			activeBadge.AutoLocalize = false
			activeBadge.RichText = false
			activeBadge.Text = "AKTIF"
			activeBadge.TextColor3 = Theme.Colors.TextInverse
			activeBadge.Font = Theme.Fonts.Heading
			activeBadge.TextSize = 12
			activeBadge.Parent = metaRow
			Theme.addCorner(activeBadge, 5)
		end

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(1, 0, 0, 46)
		descLbl.Position = UDim2.new(0, 0, 0, 48)
		descLbl.BackgroundTransparency = 1
		descLbl.ClipsDescendants = true
		descLbl.AutoLocalize = false
		descLbl.RichText = false
		descLbl.Text = descText
		descLbl.TextColor3 = if isOwned then Theme.Colors.PrimaryDark else Theme.Colors.GoldText
		descLbl.Font = Theme.Fonts.Body
		descLbl.TextSize = 14
		descLbl.TextWrapped = true
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextYAlignment = Enum.TextYAlignment.Top
		descLbl.Parent = card

		local btnText = if isOwned
			then string.format("TERPASANG  •  R$ %d (Uji Coba)", priceRobux)
			else string.format("COBA PAKET  •  R$ %d", priceRobux)
		local btn = Theme.createButton({
			Name = "DraftBuy_" .. itemKey,
			Text = btnText,
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.new(0, 0, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BgColor = if isOwned then Theme.Colors.Primary else Theme.Colors.Gold,
			TextColor = if isOwned then Theme.Colors.TextInverse else Theme.Colors.TextMain,
			Font = Theme.Fonts.Heading,
			TextSize = 14,
			Radius = 9,
			Parent = card,
		})
		btn.AutoLocalize = false
		btn.RichText = false
		btn.Activated:Connect(function()
			-- Konvensi M4: kirim "draft:<itemKey>" ke server via RequestBuyUpgrade (tanpa prompt Robux sisi client)
			ClientState.requestDraftItem(itemKey)
		end)
	end

	-- 1. Paket Langganan Mitra (read-only dari MonetizationConfig)
	local seenPass: { [string]: boolean } = {}
	local function describePass(itemKey: string, item: any): string
		if DIEGETIC_VIP_DESCRIPTIONS[itemKey] then
			return DIEGETIC_VIP_DESCRIPTIONS[itemKey]
		end
		return humanizeShopCopy(tostring(item.description or "Kemudahan tetap untuk operasional loket."))
	end
	for _, key in ipairs(GAMEPASS_ORDER) do
		local item = (MonetizationConfig.GamePasses :: any)[key]
		if typeof(item) == "table" then
			seenPass[key] = true
			buildDraftCard("LANGGANAN MITRA", true, key, item, describePass(key, item))
		end
	end
	for key, item in pairs(MonetizationConfig.GamePasses :: any) do
		if not seenPass[key] and typeof(item) == "table" then
			buildDraftCard("LANGGANAN MITRA", true, key, item, describePass(key, item))
		end
	end

	-- 2. Paket Modal & Undangan (read-only dari MonetizationConfig)
	local seenProd: { [string]: boolean } = {}
	local function describeDevProduct(itemKey: string, item: any): string
		if DIEGETIC_VIP_DESCRIPTIONS[itemKey] then
			return DIEGETIC_VIP_DESCRIPTIONS[itemKey]
		end
		if typeof(item.description) == "string" and item.description ~= "" then
			return humanizeShopCopy(item.description)
		end
		if typeof(item.baseCashReward) == "number" then
			return "Tambahan modal usaha " .. FormatUtil.formatRupiah(item.baseCashReward) .. " untuk mengisi kas loket."
		end
		if typeof(item.durationSeconds) == "number" then
			local mins = math.max(1, math.floor(item.durationSeconds / 60))
			return string.format("Selama %d menit komisi jasa loket menjadi dua kali lipat.", mins)
		end
		return "Mengundang langganan pemilik ruko besar untuk bertransaksi di loketmu."
	end

	for _, key in ipairs(DEVPRODUCT_ORDER) do
		local item = (MonetizationConfig.DeveloperProducts :: any)[key]
		if typeof(item) == "table" then
			seenProd[key] = true
			buildDraftCard("PAKET USAHA", false, key, item, describeDevProduct(key, item))
		end
	end
	for key, item in pairs(MonetizationConfig.DeveloperProducts :: any) do
		if not seenProd[key] and typeof(item) == "table" then
			buildDraftCard("PAKET USAHA", false, key, item, describeDevProduct(key, item))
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
			contentScroll.Position = UDim2.new(0, 14, 0, 154)
			contentScroll.Size = UDim2.new(1, -28, 1, -166)
		else
			contentScroll.Position = UDim2.new(0, 14, 0, 110)
			contentScroll.Size = UDim2.new(1, -28, 1, -122)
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
	isOpen = true

	refreshView(true)

	Theme.present(cardFrame)
	if onOpenedCallback then
		onOpenedCallback()
	end
end

function ShopModal.close()
	if not cardFrame then
		return
	end
	local wasOpen = isOpen
	isOpen = false

	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(cardFrame) then
		GuiService.SelectedObject = nil
	end

	Theme.dismiss(cardFrame)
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
	header.Size = UDim2.new(1, 0, 0, 50)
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
	hTitle.Size = UDim2.new(1, -378, 1, 0)
	hTitle.Position = UDim2.new(0, 16, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.Text = "TOKO LOKET"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 18
	hTitle.TextTruncate = Enum.TextTruncate.AtEnd
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local cashPill = Instance.new("Frame")
	cashPill.Size = UDim2.fromOffset(156, 32)
	cashPill.Position = UDim2.new(1, -192, 0.5, -1)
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
	cashLbl.TextSize = 14
	cashLbl.TextTruncate = Enum.TextTruncate.AtEnd
	cashLbl.Parent = cashPill
	cashHeaderLabel = cashLbl

	local renameBtn = Theme.createButton({
		Name = "ShopRenameBtn",
		Text = "UBAH NAMA",
		Size = UDim2.fromOffset(118, 44),
		Position = UDim2.new(1, -62, 0.5, -1),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Radius = 8,
		Parent = header,
	})
	renameBtn.Activated:Connect(function()
		ShopModal.close()
		if onRenameCallback then
			onRenameCallback()
		end
	end)

	local closeBtn = Theme.createButton({
		Name = "CloseShopBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -10, 0.5, -1),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.PrimaryDark,
		TextColor = Theme.Colors.TextInverse,
		TextSize = 16,
		Radius = 8,
		Parent = header,
	})
	closeBtn.Activated:Connect(function()
		ShopModal.close()
	end)

	-- Baris 4 Tab bersih
	local tabBar = Instance.new("Frame")
	tabBar.Name = "ShopTabBar"
	tabBar.Size = UDim2.new(1, -28, 0, 44)
	tabBar.Position = UDim2.new(0, 14, 0, 58)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = card

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar

	table.clear(tabButtons)
	table.clear(tabDots)
	for idx, spec in ipairs(TABS) do
		local tBtn = Theme.createButton({
			Name = "Tab_" .. spec.id,
			Text = spec.label,
			Size = UDim2.new(0.25, -6, 1, 0),
			BgColor = if spec.isVip then Theme.Colors.GoldSoft else Theme.Colors.SurfaceWhite,
			TextColor = if spec.isVip then Theme.Colors.GoldText else Theme.Colors.TextMain,
			Font = Theme.Fonts.Heading,
			TextSize = 14,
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

		tBtn.Activated:Connect(function()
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
	vipBanner.Size = UDim2.new(1, -28, 0, 36)
	vipBanner.Position = UDim2.new(0, 14, 0, 110)
	vipBanner.BackgroundColor3 = Theme.Colors.WarnSoft
	vipBanner.BorderSizePixel = 0
	vipBanner.Visible = false
	vipBanner.Parent = card
	Theme.addCorner(vipBanner, 8)
	Theme.addStroke(vipBanner, Theme.Colors.Warn, 1.2)
	Theme.addPadding(vipBanner, 2, 2, 10, 10)
	vipNoticeBanner = vipBanner

	local vipBannerText = Instance.new("TextLabel")
	vipBannerText.Size = UDim2.fromScale(1, 1)
	vipBannerText.BackgroundTransparency = 1
	vipBannerText.AutoLocalize = false
	vipBannerText.RichText = false
	vipBannerText.Text =
		"Halaman Paket Juragan masih tahap uji coba gratis dan belum memotong Robux."
	vipBannerText.TextColor3 = Theme.Colors.GoldText
	vipBannerText.Font = Theme.Fonts.SemiBold
	vipBannerText.TextSize = 13
	vipBannerText.TextWrapped = true
	vipBannerText.TextTruncate = Enum.TextTruncate.AtEnd
	vipBannerText.TextXAlignment = Enum.TextXAlignment.Left
	vipBannerText.Parent = vipBanner

	-- ScrollingFrame 2 kolom (VerticalAlignment = Top wajib agar tidak loncat ke tengah per roblox-ui)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "ShopCardsScroll"
	scroll.Size = UDim2.new(1, -28, 1, -122)
	scroll.Position = UDim2.new(0, 14, 0, 110)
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

	Theme.catalog(scroll, 352, 174, 2)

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
		local rawKey = tostring(packet.key or "")
		local nameStr = DIEGETIC_VIP_TITLES[rawKey] or humanizeShopCopy(tostring(packet.displayName or rawKey or "Paket Mitra"))
		local notice = string.format("Paket %s masih uji coba gratis dan belum memakai Robux.", nameStr)
		if onDraftNoticeCallback then
			onDraftNoticeCallback(notice)
		end
	end)
end

return ShopModal
