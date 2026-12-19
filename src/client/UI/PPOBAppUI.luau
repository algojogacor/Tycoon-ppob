--!strict
-- PPOBAppUI.luau
-- Sistem Operasi Komputer Kasir "NusaOS 11" + Browser "NusaBayar PPOB" pada monitor 3D PPOB_Monitor (1110x548).
-- Pengalaman OS desktop diegetik tanpa bocoran bahasa mekanik developer:
--   1. Layar Mati -> Tombol Daya -> Booting NusaOS 11 sesuai perangkat keras komputer loket.
--   2. Desktop NusaOS 11: wallpaper ilustratif Nusantara, 5 ikon aplikasi vektor squircle glossy custom
--      (NusaBayar Browser, Rekap & Pembukuan, Tarif Admin, Utilitas Printer, Kolektif Warga),
--      widget kanan (Status Loket BUKA/ISTIRAHAT, Status Perangkat, Kas Digital Hari Ini),
--      Taskbar 44px + Start Menu interaktif (termasuk Matikan Komputer) + System Tray live.
--   3. Jendela Browser NusaBayar lebar penuh 1110x504 di atas taskbar (0 sidebar otomatis pelanggan meja,
--      karena pelanggan tatap muka menyerahkan berkas fisik / kartu / lisan langsung di atas meja kasir):
--      titlebar + URL HTTPS + Minimize/Close ke Desktop tanpa keluar sesi, Login Kode Keamanan Piksel 5x7,
--      Area Kerja Portal 1110x466 proporsional + Papan Angka sentuh di kanan, Dropdown Layanan lebar 838px
--      rata kiri dengan filter kategori & pencarian ketik live + ikon vektor per layanan, kartu lirikan layar
--      HP WargaChat khusus saat ada pesanan ponsel aktif (0 auto-copy), Transfer Bank, Kolektif RT,
--      Laporan Rekap Harian, Arsip Cetak Ulang, dan Pengaturan Tarif Admin.
-- 0 emoji, 0 em-dash, 0 persentase RNG, 0 teks terpotong, 100% kontrak server RequestPPOBAction / PPOBStateSync.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local IdpelFormat = require(ReplicatedStorage.Shared.IdpelFormat)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local Audio = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Art = require(script.Parent.NusaDesktopArt)
local Theme = require(script.Parent.Theme)

local PPOBAppUI = {}

local F = Theme.Fonts
local offset = UDim2.fromOffset
local hex = Color3.fromHex

-- Palet warna terarah: Nusantara Slate Chrome + Paper White Portal + Emerald/Gold Semantic
local CHROME_DARK = hex("122533")
local CHROME_TAB = hex("1F3B50")
local CHROME_URL = hex("0B1822")
local TASKBAR_BG = hex("0D1C26")
local TASKBAR_PILL = hex("183040")
local TASKBAR_ACTIVE = hex("20445C")
local START_BG = hex("10222E")
local WIDGET_BG = hex("0E222D")
local WIDGET_STROKE = hex("2D5266")

local BLUE_NAV = hex("0E5FA4")
local BLUE_DARK = hex("0A4073")
local BLUE_BTN = hex("126FC0")
local BLUE_SOFT = hex("E4F2FC")
local PHONE_BEZEL = hex("0F172A")
local PHONE_HEADER = hex("0F766E")
local PHONE_SCREEN = hex("F0FDFA")
local INK_DARK = hex("0F1E28")
local INK_MUTED = hex("475569")
local BORDER_SOFT = hex("CBD5E1")
local BORDER_MID = hex("94A3B8")
local TABLE_HEAD = hex("111827")
local ROW_SUCCESS = hex("DCFCE7")
local ROW_WARN = hex("FEF3C7")
local ROW_ERR = hex("FEE2E2")
local EMERALD = hex("15803D")
local EMERALD_DARK = hex("0E6245")
local GOLD_ACCENT = hex("FACC15")

export type ProductDef = {
	id: string,
	name: string,
	shortLabel: string,
	category: string,
	baseAdmin: number,
	minAdmin: number,
	defaultAdmin: number,
	fairMax: number,
	maxAdmin: number,
	keywords: string,
}

export type BankDef = {
	id: string,
	code: string,
	name: string,
}

local FALLBACK_PRODUCTS: { ProductDef } = {
	{ id = "pln_prepaid", name = "PLN Prabayar / Token Listrik", shortLabel = "PLN Prabayar", category = "Listrik", baseAdmin = 1500, minAdmin = 2000, defaultAdmin = 4000, fairMax = 5000, maxAdmin = 9000, keywords = "pln listrik token prabayar setrum" },
	{ id = "pln_postpaid", name = "PLN Pascabayar / Tagihan Listrik", shortLabel = "PLN Tagihan", category = "Listrik", baseAdmin = 2000, minAdmin = 2000, defaultAdmin = 5000, fairMax = 5500, maxAdmin = 10000, keywords = "pln listrik pascabayar tagihan bulanan" },
	{ id = "pdam_kota", name = "PDAM Kota", shortLabel = "PDAM Kota", category = "Air (PDAM)", baseAdmin = 2000, minAdmin = 2000, defaultAdmin = 5000, fairMax = 5500, maxAdmin = 10000, keywords = "pdam air kota tirta ledeng" },
	{ id = "pdam_kab", name = "PDAM Kabupaten", shortLabel = "PDAM Kab.", category = "Air (PDAM)", baseAdmin = 2000, minAdmin = 2000, defaultAdmin = 5000, fairMax = 5500, maxAdmin = 10000, keywords = "pdam air kabupaten kab desa" },
	{ id = "bpjs", name = "BPJS Kesehatan", shortLabel = "BPJS Kesehatan", category = "Asuransi Kesehatan", baseAdmin = 2500, minAdmin = 3000, defaultAdmin = 6000, fairMax = 6500, maxAdmin = 12000, keywords = "bpjs kesehatan asuransi iuran" },
	{ id = "wifi", name = "Internet & WiFi Rumah", shortLabel = "WiFi Rumah", category = "Internet & TV", baseAdmin = 2500, minAdmin = 3000, defaultAdmin = 6000, fairMax = 6500, maxAdmin = 12000, keywords = "wifi internet rumah fiber broadband" },
	{ id = "pulsa", name = "Pulsa & Paket Data", shortLabel = "Pulsa & Data", category = "Pulsa & Data", baseAdmin = 1000, minAdmin = 1000, defaultAdmin = 3000, fairMax = 4000, maxAdmin = 8000, keywords = "pulsa kuota data hp seluler" },
	{ id = "transfer_bank", name = "Transfer Bank Antarbank", shortLabel = "Transfer Bank", category = "Keuangan & Transfer", baseAdmin = 6500, minAdmin = 7000, defaultAdmin = 10000, fairMax = 14000, maxAdmin = 25000, keywords = "transfer bank kirim uang rekening" },
	{ id = "kolektif", name = "Pelunasan Kolektif Warga/RT", shortLabel = "Kolektif RT", category = "Kolektif", baseAdmin = 3000, minAdmin = 3000, defaultAdmin = 6000, fairMax = 6500, maxAdmin = 12000, keywords = "kolektif rt pengepul rombongan" },
	{ id = "cicilan", name = "Angsuran & Cicilan Kendaraan", shortLabel = "Cicilan Kendaraan", category = "Keuangan & Transfer", baseAdmin = 2500, minAdmin = 3000, defaultAdmin = 6000, fairMax = 6500, maxAdmin = 12000, keywords = "cicilan finance kredit motor" },
	{ id = "pbb", name = "Pajak Bumi & Bangunan (PBB)", shortLabel = "PBB Daerah", category = "Pajak Daerah", baseAdmin = 2500, minAdmin = 3000, defaultAdmin = 6000, fairMax = 6500, maxAdmin = 12000, keywords = "pbb pajak daerah kabupaten" },
	{ id = "topup_ewallet", name = "Isi Saldo Dompet Digital", shortLabel = "Dompet Digital", category = "Dompet Digital", baseAdmin = 1500, minAdmin = 2000, defaultAdmin = 4000, fairMax = 5000, maxAdmin = 9000, keywords = "topup dompet digital ewallet saldo" },
}

local SERVICE_TO_PRODUCT_ALIAS: { [string]: string } = {
	token_listrik = "pln_prepaid",
	pln_token = "pln_prepaid",
	tagihan_pln = "pln_postpaid",
	pdam = "pdam_kota",
	ewallet = "topup_ewallet",
	paket_cod = "transfer_bank",
}

local CONCISE_PRODUCT_NAMES: { [string]: string } = {
	pln_prepaid = "PLN Prabayar",
	pln_postpaid = "PLN Tagihan",
	pdam_kota = "PDAM Kota",
	pdam_kab = "PDAM Kabupaten",
	bpjs = "BPJS Kesehatan",
	wifi = "WiFi Rumah",
	pulsa = "Pulsa & Data",
	transfer_bank = "Transfer Bank",
	kolektif = "Kolektif RT",
	cicilan = "Cicilan Kendaraan",
	pbb = "PBB Daerah",
	topup_ewallet = "Dompet Digital",
}

local FALLBACK_BANKS: { BankDef } = {
	{ id = "BKH", code = "BKH", name = "Bank Kampung Harapan (BKH)" },
	{ id = "BNU", code = "BNU", name = "Bank Nusantara (BNU)" },
	{ id = "BWS", code = "BWS", name = "Bank Warga Sejahtera (BWS)" },
	{ id = "BSM", code = "BSM", name = "Bank Sawah Makmur (BSM)" },
}

local FALLBACK_CITIES: { string } = {
	"Kota Harapan",
	"Kab. Sukamaju",
	"Kota Tasikmalaya",
	"Kab. Garut",
	"Kota Bandung",
	"Kab. Ciamis",
}

local FALLBACK_DIGITS_5X7: { [string]: { string } } = {
	["0"] = { "01110", "10001", "10011", "10101", "11001", "10001", "01110" },
	["1"] = { "00100", "01100", "00100", "00100", "00100", "00100", "01110" },
	["2"] = { "01110", "10001", "00001", "00110", "01000", "10000", "11111" },
	["3"] = { "11110", "00001", "00001", "01110", "00001", "00001", "11110" },
	["4"] = { "00010", "00110", "01010", "10010", "11111", "00010", "00010" },
	["5"] = { "11111", "10000", "11110", "00001", "00001", "10001", "01110" },
	["6"] = { "01110", "10000", "10000", "11110", "10001", "10001", "01110" },
	["7"] = { "11111", "00001", "00010", "00100", "01000", "01000", "01000" },
	["8"] = { "01110", "10001", "10001", "01110", "10001", "10001", "01110" },
	["9"] = { "01110", "10001", "10001", "01111", "00001", "00001", "01110" },
}

local BOOT_SPEC_FALLBACK: { [number]: { dur: number, spec: string, note: string } } = {
	[1] = { dur = 3.2, spec = "NusaPC • Level 1 (Rakitan HDD)", note = "Memeriksa memori dan memuat layanan sistem NusaOS..." },
	[2] = { dur = 2.4, spec = "NusaPC • Level 2 (Niaga SATA)", note = "Memuat layanan jaringan dan antarmuka desktop..." },
	[3] = { dur = 1.7, spec = "NusaPC • Level 3 (Kantor SSD)", note = "Menyiapkan ruang kerja NusaOS 11..." },
	[4] = { dur = 1.1, spec = "NusaPC • Level 4 (Kasir SSD Cepat)", note = "Memulai layanan perangkat kasir..." },
	[5] = { dur = 0.6, spec = "NusaPC • Level 5 (Workstation NVMe)", note = "Sistem siap digunakan..." },
}

local CATEGORY_FILTERS: { { id: string, label: string, width: number } } = {
	{ id = "Semua", label = "Semua", width = 94 },
	{ id = "Listrik", label = "Listrik", width = 96 },
	{ id = "PDAM", label = "Air PDAM", width = 114 },
	{ id = "BPJS", label = "BPJS & WiFi", width = 142 },
	{ id = "Pulsa", label = "Pulsa", width = 92 },
	{ id = "Transfer", label = "Transfer", width = 114 },
	{ id = "Kolektif", label = "Kolektif", width = 112 },
}

local KEY_DIGITS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Zero] = "0",
	[Enum.KeyCode.One] = "1",
	[Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3",
	[Enum.KeyCode.Four] = "4",
	[Enum.KeyCode.Five] = "5",
	[Enum.KeyCode.Six] = "6",
	[Enum.KeyCode.Seven] = "7",
	[Enum.KeyCode.Eight] = "8",
	[Enum.KeyCode.Nine] = "9",
	[Enum.KeyCode.KeypadZero] = "0",
	[Enum.KeyCode.KeypadOne] = "1",
	[Enum.KeyCode.KeypadTwo] = "2",
	[Enum.KeyCode.KeypadThree] = "3",
	[Enum.KeyCode.KeypadFour] = "4",
	[Enum.KeyCode.KeypadFive] = "5",
	[Enum.KeyCode.KeypadSix] = "6",
	[Enum.KeyCode.KeypadSeven] = "7",
	[Enum.KeyCode.KeypadEight] = "8",
	[Enum.KeyCode.KeypadNine] = "9",
}

local ERROR_CODE_MESSAGES: { [string]: string } = {
	CAPTCHA_WRONG = "Kode keamanan tidak sesuai. Silakan ketik ulang.",
	CAPTCHA_EXPIRED = "Masa berlaku kode keamanan habis. Muat kode baru.",
	NOT_AT_LOGIN = "Silakan buka halaman masuk NusaBayar terlebih dahulu.",
	PC_OFF = "Komputer belum menyala.",
	PC_NOT_LOGGED_IN = "Sesi belum aktif. Silakan masuk terlebih dahulu.",
	PC_BLOCKED = "Sistem sedang mengalami gangguan koneksi.",
	MCB_JEGLEK = "Aliran listrik terputus. Periksa saklar listrik ruangan.",
	PRINTER_OFF = "Printer belum menyala. Periksa tombol daya printer.",
	INSUFFICIENT_DEPOSIT = "Saldo deposit tidak mencukupi untuk transaksi ini.",
	ERROR_NOT_FOUND = "Nomor pelanggan tidak terdaftar pada pusat data.",
	AMOUNT_MISMATCH = "Nominal pengiriman tidak sesuai permintaan.",
	ADMIN_TOO_HIGH = "Transaksi dibatalkan oleh pelanggan.",
	WRONG_TARGET_PAID = "Pembayaran tercatat pada nomor tujuan tersebut.",
	KOLEKTIF_ALREADY_SETTLED = "Tagihan kolektif kelompok ini sudah dilunasi hari ini.",
}

local EM_DASH_UTF8 = string.char(226, 128, 148)

local function sanitizeDiegeticText(raw: string): string
	local s = string.gsub(raw, EM_DASH_UTF8, "-")
	s = string.gsub(s, "%s*%(Rp0[^%)]*%)", "")
	s = string.gsub(s, "%s*%(-?%d+%s*Rep[^%)]*%)", "")
	s = string.gsub(s, "%s*%(Tip%s+Rp0%)", "")
	return s
end

local sharedPPOBConfig: any = nil
local triedRequireConfig = false

local function getPPOBConfig(): any
	if not triedRequireConfig then
		local cfgFolder = ReplicatedStorage:FindFirstChild("Shared") and ReplicatedStorage.Shared:FindFirstChild("Config")
		local mod = cfgFolder and cfgFolder:FindFirstChild("PPOBConfig")
		if mod and mod:IsA("ModuleScript") then
			triedRequireConfig = true
			local ok, loaded = pcall(require, mod)
			if ok and typeof(loaded) == "table" then
				sharedPPOBConfig = loaded
			end
		end
	end
	return sharedPPOBConfig
end

local function getProducts(): { ProductDef }
	local cfg = getPPOBConfig()
	if cfg and typeof(cfg.ProductsList) == "table" and #cfg.ProductsList > 0 then
		local out: { ProductDef } = {}
		for _, p in ipairs(cfg.ProductsList) do
			if typeof(p) == "table" and typeof(p.id) == "string" then
				table.insert(out, {
					id = p.id,
					name = sanitizeDiegeticText(tostring(p.displayName or p.name or p.id)),
					shortLabel = CONCISE_PRODUCT_NAMES[p.id] or sanitizeDiegeticText(tostring(p.shortLabel or p.displayName or p.id)),
					category = sanitizeDiegeticText(tostring(p.category or "PPOB")),
					baseAdmin = tonumber(p.baseAdmin) or 2000,
					minAdmin = tonumber(p.minAdmin) or 2000,
					defaultAdmin = tonumber(p.defaultAdmin) or 3000,
					fairMax = tonumber(p.fairMax) or 4500,
					maxAdmin = tonumber(p.maxAdmin) or 8000,
					keywords = string.lower(tostring(p.keywords or p.searchKeywords or p.displayName or p.name or p.id)),
				})
			end
		end
		if #out > 0 then
			return out
		end
	end
	return FALLBACK_PRODUCTS
end

local function getProductById(pid: string): ProductDef
	local canonical = SERVICE_TO_PRODUCT_ALIAS[pid] or pid
	for _, p in ipairs(getProducts()) do
		if p.id == canonical or p.id == pid then
			return p
		end
	end
	return FALLBACK_PRODUCTS[1]
end

local function matchesCategoryFilter(prod: ProductDef, catFilter: string): boolean
	if catFilter == "Semua" then
		return true
	end
	local id = string.lower(prod.id)
	local cat = string.lower(prod.category)
	if catFilter == "Listrik" then
		return string.find(id, "pln", 1, true) ~= nil or string.find(cat, "listrik", 1, true) ~= nil
	elseif catFilter == "PDAM" then
		return string.find(id, "pdam", 1, true) ~= nil or string.find(cat, "air", 1, true) ~= nil
	elseif catFilter == "BPJS" then
		return id == "bpjs" or id == "wifi" or string.find(cat, "asuransi", 1, true) ~= nil or string.find(cat, "internet", 1, true) ~= nil
	elseif catFilter == "Pulsa" then
		return id == "pulsa" or id == "topup_ewallet" or string.find(cat, "pulsa", 1, true) ~= nil or string.find(cat, "dompet", 1, true) ~= nil
	elseif catFilter == "Transfer" then
		return id == "transfer_bank" or id == "cicilan" or string.find(cat, "transfer", 1, true) ~= nil or string.find(cat, "finance", 1, true) ~= nil or string.find(cat, "keuangan", 1, true) ~= nil
	elseif catFilter == "Kolektif" then
		return id == "kolektif" or id == "pbb" or string.find(cat, "kolektif", 1, true) ~= nil or string.find(cat, "pajak", 1, true) ~= nil
	end
	return true
end

local function getBanks(): { BankDef }
	local cfg = getPPOBConfig()
	if cfg and typeof(cfg.Banks) == "table" and #cfg.Banks > 0 then
		local out: { BankDef } = {}
		for _, b in ipairs(cfg.Banks) do
			if typeof(b) == "table" then
				local bid = tostring(b.id or b.shortName or "BKH")
				local bname = sanitizeDiegeticText(tostring(b.name or b.displayName or "Bank Kampung Harapan"))
				table.insert(out, {
					id = bid,
					code = tostring(b.shortName or b.id or b.code or "BKH"),
					name = bname,
				})
			end
		end
		if #out > 0 then
			return out
		end
	end
	return FALLBACK_BANKS
end

local function getCities(): { string }
	local cfg = getPPOBConfig()
	if cfg and typeof(cfg.RecipientCities) == "table" and #cfg.RecipientCities > 0 then
		return cfg.RecipientCities
	end
	return FALLBACK_CITIES
end

local syncData: { [string]: any } = {
	depositBalance = 250000,
	kasSetor = 0,
	tiredLevel = 0,
	atmErrorRemainingSec = 0,
	adminFeeSettings = {},
	counters = {},
	dailyRecap = {
		txCount = 0,
		totalNominal = 0,
		totalDepositCut = 0,
		totalAdminRevenue = 0,
		totalNetProfit = 0,
		wrongIdpelLoss = 0,
		wrongChangeLoss = 0,
		entries = {},
	},
	kolektifGroups = {
		{ id = "rt01_masjid", name = "Kolektif RT 01 Gg. Masjid", collectorName = "Ibu Mamih", itemCount = 4, settledToday = false },
		{ id = "rt02_kenanga", name = "Kolektif RT 02 Gg. Kenanga", collectorName = "Pak Dadan", itemCount = 4, settledToday = false },
		{ id = "rt03_sawah", name = "Kolektif RT 03 Gg. Sawah", collectorName = "Ibu Yanti", itemCount = 3, settledToday = false },
	},
}

local activePhoneOrder: any = nil
local syncListeners: { ({ [string]: any }) -> () } = {}
local remotesBound = false
local ppobActionRemote: RemoteEvent? = nil

local function notifySyncListeners()
	for _, cb in ipairs(syncListeners) do
		task.spawn(cb, syncData)
	end
end

function PPOBAppUI.onSyncChanged(cb: ({ [string]: any }) -> ())
	table.insert(syncListeners, cb)
end

function PPOBAppUI.getDepositBalance(): number
	local st = ClientState.getState() :: any
	if typeof(syncData.depositBalance) == "number" then
		return syncData.depositBalance
	elseif typeof(st.depositBalance) == "number" then
		return st.depositBalance
	end
	return 250000
end

function PPOBAppUI.getSyncSnapshot(): { [string]: any }
	return syncData
end

local function firePPOB(payload: { [string]: any })
	if ppobActionRemote then
		ppobActionRemote:FireServer(payload)
	else
		ClientState.fireServer(RemotesContract.ClientToServer.RequestPPOBAction, payload)
	end
end

local function bindRemotesOnce()
	if remotesBound then
		return
	end
	remotesBound = true

	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 15)
		if not folder then
			return
		end
		local req = folder:FindFirstChild(RemotesContract.ClientToServer.RequestPPOBAction)
		if req and req:IsA("RemoteEvent") then
			ppobActionRemote = req
		end

		local syncRemote = folder:FindFirstChild(RemotesContract.ServerToClient.PPOBStateSync)
		if syncRemote and syncRemote:IsA("RemoteEvent") then
			syncRemote.OnClientEvent:Connect(function(payload: any)
				if typeof(payload) ~= "table" then
					return
				end
				syncData.lastError = nil
				for k, v in pairs(payload) do
					syncData[k] = v
				end
				notifySyncListeners()
			end)
		end

		local depRemote = folder:FindFirstChild(RemotesContract.ServerToClient.DepositEvent)
		if depRemote and depRemote:IsA("RemoteEvent") then
			depRemote.OnClientEvent:Connect(function(ev: any)
				if typeof(ev) == "table" then
					if typeof(ev.newDepositBalance) == "number" then
						syncData.depositBalance = ev.newDepositBalance
					end
					if typeof(ev.atmCooldownRemainingSec) == "number" then
						syncData.atmErrorRemainingSec = ev.atmCooldownRemainingSec
					end
					notifySyncListeners()
				end
			end)
		end

		local nightRemote = folder:FindFirstChild(RemotesContract.ServerToClient.NightStateSync)
		if nightRemote and nightRemote:IsA("RemoteEvent") then
			nightRemote.OnClientEvent:Connect(function(ns: any)
				if typeof(ns) == "table" and typeof(ns.tiredLevel) == "number" then
					syncData.tiredLevel = ns.tiredLevel
					notifySyncListeners()
				end
			end)
		end

		local phoneRemote = folder:FindFirstChild(RemotesContract.ServerToClient.PhoneOrderSync)
		if phoneRemote and phoneRemote:IsA("RemoteEvent") then
			phoneRemote.OnClientEvent:Connect(function(ps: any)
				if typeof(ps) ~= "table" then
					return
				end
				activePhoneOrder = if typeof(ps.selectedOrder) == "table"
					then ps.selectedOrder
					elseif typeof(ps.activeOrder) == "table" then ps.activeOrder
					else nil
				local list = if typeof(ps.activeOrders) == "table"
					then ps.activeOrders
					elseif typeof(ps.orders) == "table" then ps.orders
					else nil
				if not activePhoneOrder and list then
					local selId = if typeof(ps.selectedOrderId) == "string" then ps.selectedOrderId else ""
					if selId ~= "" then
						for _, ord in ipairs(list) do
							if typeof(ord) == "table" and ord.orderId == selId then
								activePhoneOrder = ord
								break
							end
						end
					end
					if not activePhoneOrder then
						for _, ord in ipairs(list) do
							if typeof(ord) == "table" then
								local stOrd = tostring(ord.status or "")
								if stOrd == "SELECTED" or stOrd == "PENDING" or stOrd == "PAID" or stOrd == "PRINTED" then
									activePhoneOrder = ord
									break
								end
							end
						end
					end
				end
				notifySyncListeners()
			end)
		end

		local phoneReq = folder:FindFirstChild(RemotesContract.ClientToServer.RequestPhoneAction)
		if phoneReq and phoneReq:IsA("RemoteEvent") then
			phoneReq:FireServer({ action = "sync" })
		end

		ClientState.onStateChanged(function(st: any)
			if typeof(st.depositBalance) == "number" then
				syncData.depositBalance = st.depositBalance
			end
			if typeof(st.adminFeeSettings) == "table" then
				syncData.adminFeeSettings = st.adminFeeSettings
			end
			if typeof(st.nightState) == "table" and typeof(st.nightState.tiredLevel) == "number" then
				syncData.tiredLevel = st.nightState.tiredLevel
			end
			notifySyncListeners()
		end)

		local lp = Players.LocalPlayer
		if lp then
			lp:GetAttributeChangedSignal("TiredLevel"):Connect(function()
				syncData.tiredLevel = tonumber(lp:GetAttribute("TiredLevel")) or 0
				notifySyncListeners()
			end)
		end

		firePPOB({ action = "sync" })
	end)
end

-- =============================================================================
-- HELPER PEMBANGUN ELEMEN UI PRESISI (0 TRUNCATE, 0 EMOJI, HOVER STABIL)
-- =============================================================================

local function clearChildren(container: Instance)
	for _, ch in ipairs(container:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

local function makeFrame(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	bg: Color3,
	radius: number?,
	z: number?,
	bgTrans: number?
): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = offset(x, y)
	f.Size = offset(w, h)
	f.BackgroundColor3 = bg
	f.BackgroundTransparency = bgTrans or 0
	f.BorderSizePixel = 0
	if z then
		f.ZIndex = z
	end
	if radius and radius > 0 then
		Theme.addCorner(f, radius)
	end
	f.Parent = parent
	return f
end

local function makeLabel(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number,
	color: Color3,
	font: Enum.Font,
	text: string,
	align: Enum.TextXAlignment?,
	z: number?
): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Position = offset(x, y)
	t.Size = offset(w, h)
	t.BackgroundTransparency = 1
	t.AutoLocalize = false
	t.RichText = false
	t.Text = text
	t.TextColor3 = color
	t.TextSize = math.max(19, size)
	t.Font = font
	t.TextTruncate = Enum.TextTruncate.None
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	if z then
		t.ZIndex = z
	end
	t.Parent = parent
	return t
end

local function makeFlatBtn(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	bg: Color3,
	ink: Color3,
	text: string,
	size: number,
	radius: number?,
	strokeColor: Color3?,
	z: number?,
	bgTrans: number?
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Position = offset(x, y)
	btn.Size = offset(w, h)
	btn.BackgroundColor3 = bg
	btn.BackgroundTransparency = bgTrans or 0
	btn.TextColor3 = ink
	btn.Text = text
	btn.TextSize = math.max(21, size)
	btn.Font = F.Heading
	btn.AutoButtonColor = false
	btn.AutoLocalize = false
	btn.RichText = false
	btn.BorderSizePixel = 0
	btn.TextTruncate = Enum.TextTruncate.None
	if z then
		btn.ZIndex = z
	end
	if radius and radius > 0 then
		Theme.addCorner(btn, radius)
	end
	if strokeColor then
		Theme.addStroke(btn, strokeColor, 1.5)
	end
	btn.Parent = parent

	local hoverOverlay = Instance.new("Frame")
	hoverOverlay.Name = "HoverTint"
	hoverOverlay.Size = UDim2.fromScale(1, 1)
	hoverOverlay.BackgroundColor3 = Color3.new(1, 1, 1)
	hoverOverlay.BackgroundTransparency = 1
	hoverOverlay.BorderSizePixel = 0
	hoverOverlay.ZIndex = (z or btn.ZIndex) + 3
	if radius and radius > 0 then
		Theme.addCorner(hoverOverlay, radius)
	end
	hoverOverlay.Parent = btn

	btn:GetPropertyChangedSignal("GuiState"):Connect(function()
		if not btn.Active then
			hoverOverlay.BackgroundTransparency = 1
			return
		end
		local gs = btn.GuiState
		if gs == Enum.GuiState.Press then
			hoverOverlay.BackgroundTransparency = 0.80
		elseif gs == Enum.GuiState.Hover then
			hoverOverlay.BackgroundTransparency = 0.89
		else
			hoverOverlay.BackgroundTransparency = 1
		end
	end)
	return btn
end

local function computeAdminFairness(prod: ProductDef, fee: number): (string, Color3, Color3)
	local cfg = getPPOBConfig()
	if cfg and typeof(cfg.evaluateAdminFee) == "function" then
		local ok, eval = pcall(cfg.evaluateAdminFee, prod.id, fee)
		if ok and typeof(eval) == "table" and typeof(eval.tier) == "string" then
			if eval.tier == "murah" then
				return "Tarif Hemat", hex("DCFCE7"), hex("0E6245")
			elseif eval.tier == "wajar" then
				return "Tarif Standar", hex("E0F2FE"), hex("0B4F8A")
			elseif eval.tier == "agak_mahal" then
				return "Tarif Tinggi", hex("FEF3C7"), hex("92400E")
			else
				return "Batas Atas", hex("FEE2E2"), hex("991B1B")
			end
		end
	end
	if fee <= prod.minAdmin + 500 then
		return "Tarif Hemat", hex("DCFCE7"), hex("0E6245")
	elseif fee <= prod.fairMax then
		return "Tarif Standar", hex("E0F2FE"), hex("0B4F8A")
	elseif fee <= math.floor((prod.fairMax + prod.maxAdmin) * 0.5) then
		return "Tarif Tinggi", hex("FEF3C7"), hex("92400E")
	else
		return "Batas Atas", hex("FEE2E2"), hex("991B1B")
	end
end

local function buildNumpadGrid(
	parent: Frame,
	baseZ: number,
	onKey: (string) -> (),
	onOk: () -> (),
	okText: string
): TextLabel
	local headerLbl = makeLabel(parent, "NumpadCaption", 8, 6, 208, 26, 20, INK_MUTED, F.Heading, "Papan Angka", Enum.TextXAlignment.Center, baseZ + 1)

	local layoutOrder = { "7", "8", "9", "4", "5", "6", "1", "2", "3", "Clr", "0", "Del" }
	for idx, keyId in ipairs(layoutOrder) do
		local col = (idx - 1) % 3
		local row = math.floor((idx - 1) / 3)
		local isClr = keyId == "Clr"
		local isDel = keyId == "Del"
		local bg = if isClr then hex("FEE2E2") elseif isDel then hex("FEF3C7") else hex("FFFFFF")
		local ink = if isClr then hex("B91C1C") elseif isDel then hex("92400E") else INK_DARK
		local label = if isClr then "C" elseif isDel then "" else keyId

		local btn = makeFlatBtn(
			parent,
			"Key_" .. keyId,
			8 + col * 71,
			36 + row * 72,
			66,
			65,
			bg,
			ink,
			label,
			if isClr then 28 else 32,
			9,
			if isClr then hex("FCA5A5") elseif isDel then hex("FCD34D") else BORDER_SOFT,
			baseZ + 1
		)
		if isDel then
			Art.drawSystemIcon(btn, "backspace", 28, UDim2.fromScale(0.5, 0.5), hex("92400E"), { bg = hex("FEF3C7") })
		end
		btn.Activated:Connect(function()
			onKey(keyId)
		end)
	end

	local okBtn = makeFlatBtn(
		parent,
		"NumpadOkBtn",
		8,
		326,
		208,
		60,
		EMERALD,
		hex("FFFFFF"),
		okText,
		26,
		9,
		hex("0E5E2D"),
		baseZ + 1
	)
	okBtn.Activated:Connect(onOk)

	return headerLbl
end

-- =============================================================================
-- HELPER PEMBANGUN LAYAR MODULAR (MENJAGA JUMLAH REGISTER LUAU TETAP RENDAH)
-- =============================================================================

local function buildOffAndBootScreens(holder: Frame, ui: { [string]: any })
	-- 1. LAYAR MATI (OFF, 1110 x 548)
	local offScreen = makeFrame(holder, "LayarMati", 0, 0, 1110, 548, hex("091117"), 0, 5)
	makeLabel(offScreen, "OffCornerStatus", 700, 18, 388, 28, 22, hex("64748B"), F.SemiBold, "Tidak Ada Sinyal Input", Enum.TextXAlignment.Right, 6)

	local offMedallion = makeFrame(offScreen, "PowerMedallion", 503, 126, 104, 104, hex("12222E"), 52, 6)
	Theme.addStroke(offMedallion, hex("294B63"), 2)
	Art.drawSystemIcon(offMedallion, "power", 56, UDim2.fromScale(0.5, 0.5), hex("38BDF8"), { bg = hex("12222E") })

	makeLabel(offScreen, "JudulMati", 80, 246, 950, 42, 34, hex("E2E8F0"), F.Heading, "Komputer Mati", Enum.TextXAlignment.Center, 6)
	makeLabel(offScreen, "SubMati", 80, 294, 950, 34, 24, hex("94A3B8"), F.SemiBold, "Tekan tombol daya untuk menyalakan perangkat", Enum.TextXAlignment.Center, 6)

	local powerOnBtn = makeFlatBtn(offScreen, "PowerOnPCBtn", 375, 356, 360, 68, EMERALD, hex("FFFFFF"), "", 28, 12, hex("34D399"), 6)
	Art.drawSystemIcon(powerOnBtn, "power", 28, UDim2.fromOffset(38, 34), hex("FFFFFF"), { bg = EMERALD })
	makeLabel(powerOnBtn, "PowerOnText", 62, 0, 286, 68, 27, hex("FFFFFF"), F.Heading, "Nyalakan Komputer", Enum.TextXAlignment.Center, 7)

	ui.offScreen = offScreen
	ui.powerOnBtn = powerOnBtn

	-- 2. LAYAR BOOTING NUSAOS 11 (1110 x 548)
	local bootScreen = makeFrame(holder, "LayarBooting", 0, 0, 1110, 548, hex("0B1622"), 0, 5)
	bootScreen.Visible = false

	Art.drawBootLogo(bootScreen, 108, UDim2.fromOffset(555, 134), 6)
	makeLabel(bootScreen, "BootBrandTitle", 160, 198, 790, 46, 38, hex("F8FAFC"), F.Heading, "NusaOS 11", Enum.TextXAlignment.Center, 6)
	makeLabel(bootScreen, "BootBrandSub", 160, 246, 790, 32, 24, hex("94A3B8"), F.SemiBold, "Sistem Operasi Niaga Nusantara", Enum.TextXAlignment.Center, 6)

	local bootSpecCard = makeFrame(bootScreen, "KartuSpekBoot", 255, 294, 600, 86, hex("122334"), 12, 6)
	Theme.addStroke(bootSpecCard, hex("254560"), 1.6)
	ui.bootSpecLbl = makeLabel(bootSpecCard, "SpekBIOS", 20, 10, 560, 32, 25, hex("6EE7B7"), F.Heading, "NusaPC • Level 1 (Rakitan HDD)", Enum.TextXAlignment.Center, 7)
	ui.bootStepLbl = makeLabel(bootSpecCard, "StatusBoot", 20, 46, 560, 30, 22, hex("CBD5E1"), F.SemiBold, "Memeriksa memori dan memuat layanan sistem NusaOS...", Enum.TextXAlignment.Center, 7)

	local bootTrack = makeFrame(bootScreen, "RelBoot", 255, 404, 600, 16, hex("1E293B"), 8, 6)
	ui.bootFill = makeFrame(bootTrack, "IsiBoot", 0, 0, 32, 16, hex("22C58B"), 8, 7)
	makeLabel(bootScreen, "InfoUpgradeFoot", 160, 438, 790, 30, 21, hex("64748B"), F.SemiBold, "Hak Cipta Sistem Nusantara", Enum.TextXAlignment.Center, 6)

	ui.bootScreen = bootScreen
end

local function buildDesktopScreen(holder: Frame, ui: { [string]: any })
	local desktopScreen = makeFrame(holder, "LayarDesktop", 0, 0, 1110, 504, hex("165E73"), 0, 5)
	desktopScreen.Visible = false
	Art.drawWallpaper(desktopScreen, 5)

	local function makeIconTile(btnName: string, appId: string, caption: string, col: number, row: number): TextButton
		local tile = makeFlatBtn(desktopScreen, btnName, 24 + col * 176, 22 + row * 154, 160, 138, hex("0B232E"), hex("FFFFFF"), "", 23, 14, nil, 12, 0.74)
		Art.drawAppIcon(tile, appId, 64, UDim2.fromOffset(80, 42), Vector2.new(0.5, 0.5), 13)
		local capBg = makeFrame(tile, "CapPill", 4, 80, 152, 54, hex("081C24"), 8, 13, 0.28)
		local capLbl = makeLabel(capBg, "IconCaption", 4, 2, 144, 50, 22, hex("F8FAFC"), F.Heading, caption, Enum.TextXAlignment.Center, 14)
		capLbl.TextWrapped = true
		return tile
	end

	-- 5 Ikon Aplikasi Desktop (Panduan Loket dihapus total dari PC karena 100% berada di Buku Fisik di meja!)
	ui.iconPortalBtn = makeIconTile("OpenNusaBayarBtn", "nusabayar", "NusaBayar\nBrowser", 0, 0)
	ui.iconRecapBtn = makeIconTile("OpenRecapDesktopBtn", "rekap", "Rekap &\nPembukuan", 1, 0)
	ui.iconAdminBtn = makeIconTile("OpenAdminDesktopBtn", "admin", "Tarif\nAdmin", 0, 1)
	ui.iconPrinterUtilBtn = makeIconTile("OpenPrinterUtilBtn", "printer", "Utilitas\nPrinter", 1, 1)
	ui.iconKolektifBtn = makeIconTile("OpenKolektifDesktopBtn", "kolektif", "Kolektif\nWarga", 0, 2)

	-- Widget 1: Status Loket BUKA / ISTIRAHAT
	local statusWidget = makeFrame(desktopScreen, "StatusLoketWidget", 712, 22, 376, 136, WIDGET_BG, 14, 12, 0.08)
	Theme.addStroke(statusWidget, WIDGET_STROKE, 1.5)
	makeLabel(statusWidget, "StatusWidgetTag", 16, 10, 160, 26, 22, hex("93C5FD"), F.Heading, "STATUS LOKET", Enum.TextXAlignment.Left, 13)
	ui.deskLoketNameLbl = makeLabel(statusWidget, "DeskLoketSub", 178, 10, 182, 26, 22, hex("FDE68A"), F.SemiBold, "Loket Kampung", Enum.TextXAlignment.Right, 13)
	ui.loketOpenBtn = makeFlatBtn(statusWidget, "LoketOpenToggleBtn", 16, 46, 166, 48, EMERALD, hex("FFFFFF"), "BUKA", 25, 10, hex("4ADE80"), 13)
	ui.loketCloseBtn = makeFlatBtn(statusWidget, "LoketCloseToggleBtn", 194, 46, 166, 48, hex("1E293B"), hex("CBD5E1"), "ISTIRAHAT", 25, 10, hex("475569"), 13)
	ui.loketStatusSubLbl = makeLabel(statusWidget, "LoketModeStatus", 16, 102, 344, 26, 22, hex("CBD5E1"), F.SemiBold, "Papan depan: Buka melayani warga", Enum.TextXAlignment.Left, 13)

	-- Widget 2: Status Perangkat
	local hwWidget = makeFrame(desktopScreen, "PerangkatWidget", 712, 172, 376, 156, WIDGET_BG, 14, 12, 0.08)
	Theme.addStroke(hwWidget, WIDGET_STROKE, 1.5)
	makeLabel(hwWidget, "PerangkatTag", 16, 10, 344, 26, 22, hex("93C5FD"), F.Heading, "STATUS PERANGKAT", Enum.TextXAlignment.Left, 13)
	ui.hwPcDot = makeFrame(hwWidget, "PcDot", 16, 52, 12, 12, hex("22C55E"), 6, 13)
	ui.hwPcLbl = makeLabel(hwWidget, "PcHealthStatus", 36, 44, 326, 28, 22, hex("F1F5F9"), F.SemiBold, "NusaPC • Level 1: Normal", Enum.TextXAlignment.Left, 13)
	ui.hwRouterDot = makeFrame(hwWidget, "RouterDot", 16, 88, 12, 12, hex("22C55E"), 6, 13)
	ui.hwRouterLbl = makeLabel(hwWidget, "RouterHealthStatus", 36, 80, 326, 28, 22, hex("F1F5F9"), F.SemiBold, "Jaringan Wi-Fi: Terhubung", Enum.TextXAlignment.Left, 13)
	ui.hwPrinterDot = makeFrame(hwWidget, "PrinterDot", 16, 124, 12, 12, hex("EF4444"), 6, 13)
	ui.hwPrinterLbl = makeLabel(hwWidget, "PrinterHealthStatus", 36, 116, 194, 28, 22, hex("F1F5F9"), F.SemiBold, "Printer: Mati", Enum.TextXAlignment.Left, 13)
	ui.printerDeskBtn = makeFlatBtn(hwWidget, "TogglePrinterDeskBtn", 236, 112, 124, 34, hex("1E3A4C"), hex("F8FAFC"), "Nyalakan", 22, 8, hex("38BDF8"), 13)

	-- Widget 3: Kas Digital Hari Ini
	local finWidget = makeFrame(desktopScreen, "KeuanganWidget", 712, 342, 376, 144, hex("0D2923"), 14, 12, 0.06)
	Theme.addStroke(finWidget, hex("CA8A04"), 1.6)
	makeLabel(finWidget, "KeuanganTag", 16, 10, 344, 26, 22, hex("6EE7B7"), F.Heading, "KAS DIGITAL HARI INI", Enum.TextXAlignment.Left, 13)
	makeLabel(finWidget, "DeskDepCaption", 16, 44, 160, 30, 22, hex("D1FAE5"), F.SemiBold, "Saldo Deposit", Enum.TextXAlignment.Left, 13)
	ui.deskDepositLbl = makeLabel(finWidget, "SaldoDepositDesk", 178, 40, 182, 34, 28, GOLD_ACCENT, F.Heading, "Rp250.000", Enum.TextXAlignment.Right, 13)
	makeLabel(finWidget, "DeskProfitCaption", 16, 80, 160, 28, 22, hex("D1FAE5"), F.SemiBold, "Pendapatan Jasa", Enum.TextXAlignment.Left, 13)
	ui.deskProfitLbl = makeLabel(finWidget, "LabaHariIniDesk", 178, 78, 182, 30, 25, hex("4ADE80"), F.Heading, "+Rp0", Enum.TextXAlignment.Right, 13)
	makeLabel(finWidget, "DeskTxCaption", 16, 112, 184, 26, 22, hex("94A3B8"), F.SemiBold, "Transaksi Tercatat", Enum.TextXAlignment.Left, 13)
	ui.deskTxCountLbl = makeLabel(finWidget, "TxCountSub", 202, 112, 158, 26, 22, hex("E2E8F0"), F.SemiBold, "0 transaksi", Enum.TextXAlignment.Right, 13)

	ui.desktopScreen = desktopScreen
end

local function buildBrowserChromeAndLogin(holder: Frame, ui: { [string]: any })
	local browserWindow = makeFrame(holder, "JendelaBrowserNusaBayar", 0, 0, 1110, 504, hex("FFFFFF"), 0, 20)
	browserWindow.Visible = false
	ui.browserWindow = browserWindow

	local browserChrome = makeFrame(browserWindow, "BrowserChromeBar", 0, 0, 1110, 38, CHROME_DARK, 0, 21)
	local browserTabPill = makeFrame(browserChrome, "BrowserTabPill", 8, 5, 246, 28, CHROME_TAB, 8, 22)
	Art.drawSystemIcon(browserTabPill, "globe_mini", 18, UDim2.fromOffset(16, 14), hex("7DD3FC"))
	makeLabel(browserTabPill, "BrowserTabCaption", 32, 0, 208, 28, 22, hex("F8FAFC"), F.Heading, "NusaBayar PPOB", Enum.TextXAlignment.Left, 23)

	local urlBar = makeFrame(browserChrome, "BrowserUrlBar", 262, 5, 686, 28, CHROME_URL, 14, 22)
	Theme.addStroke(urlBar, hex("244257"), 1.2)
	Art.drawSystemIcon(urlBar, "lock", 16, UDim2.fromOffset(16, 14), hex("34D399"))
	ui.browserUrlLbl = makeLabel(urlBar, "BrowserUrlCaption", 32, 0, 642, 28, 22, hex("CBE5F6"), F.Mono, "https://agen.nusabayar.id/transaksi", Enum.TextXAlignment.Left, 23)

	ui.winMinBtn = makeFlatBtn(browserChrome, "BrowserMinimizeBtn", 958, 5, 44, 28, CHROME_TAB, hex("F8FAFC"), "", 22, 6, nil, 22)
	Art.drawSystemIcon(ui.winMinBtn, "win_min", 18, UDim2.fromScale(0.5, 0.5), hex("F8FAFC"))
	local winMaxBox = makeFrame(browserChrome, "BrowserMaxBox", 1006, 5, 44, 28, CHROME_TAB, 6, 22, 0.45)
	Art.drawSystemIcon(winMaxBox, "win_max", 16, UDim2.fromScale(0.5, 0.5), hex("94A3B8"))
	ui.winCloseBtn = makeFlatBtn(browserChrome, "BrowserCloseBtn", 1054, 5, 48, 28, hex("B91C1C"), hex("FFFFFF"), "", 22, 6, nil, 22)
	Art.drawSystemIcon(ui.winCloseBtn, "win_close", 16, UDim2.fromScale(0.5, 0.5), hex("FFFFFF"))

	-- HALAMAN LOGIN WEB NUSABAYAR (1110 x 466)
	local loginScreen = makeFrame(browserWindow, "LayarLoginWeb", 0, 38, 1110, 466, BLUE_SOFT, 0, 21)
	loginScreen.Visible = false
	ui.loginScreen = loginScreen

	local loginInfoCard = makeFrame(loginScreen, "KartuInfoLogin", 28, 18, 326, 430, BLUE_DARK, 12, 22)
	Art.drawAppIcon(loginInfoCard, "nusabayar", 64, UDim2.fromOffset(54, 54), Vector2.new(0.5, 0.5), 23)
	makeLabel(loginInfoCard, "BrandLoginTitle", 98, 24, 214, 34, 29, hex("FFFFFF"), F.Heading, "NusaBayar", Enum.TextXAlignment.Left, 23)
	makeLabel(loginInfoCard, "BrandLoginSub", 98, 56, 214, 28, 22, hex("BAE6FD"), F.SemiBold, "Portal Resmi Agen", Enum.TextXAlignment.Left, 23)
	makeFrame(loginInfoCard, "DivLoginInfo", 20, 102, 286, 2, hex("1D5E96"), 0, 23)

	local loginBullets = {
		"Layanan tagihan resmi terpadu",
		"Potong saldo deposit otomatis",
		"Bukti bayar tercetak seketika",
		"Pembukuan kas harian rapi",
	}
	for bIdx, bText in ipairs(loginBullets) do
		local by = 118 + (bIdx - 1) * 52
		Art.drawSystemIcon(loginInfoCard, "check", 18, UDim2.fromOffset(28, by + 15), hex("4ADE80"))
		local bl = makeLabel(loginInfoCard, "LoginInfoSub_" .. tostring(bIdx), 46, by, 266, 44, 20, hex("E0F2FE"), F.SemiBold, bText, Enum.TextXAlignment.Left, 23)
		bl.TextWrapped = true
	end

	local loginDepCard = makeFrame(loginInfoCard, "LoginDepositCard", 18, 342, 290, 72, hex("072F54"), 10, 23)
	Theme.addStroke(loginDepCard, hex("CA8A04"), 1.4)
	makeLabel(loginDepCard, "LoginDepCaption", 14, 8, 262, 24, 22, hex("BAE6FD"), F.SemiBold, "Saldo Deposit Agen", Enum.TextXAlignment.Left, 24)
	ui.loginDepValLbl = makeLabel(loginDepCard, "LoginDepVal", 14, 34, 262, 32, 27, GOLD_ACCENT, F.Heading, "Rp250.000", Enum.TextXAlignment.Left, 24)

	local loginCard = makeFrame(loginScreen, "KartuLogin", 374, 18, 432, 430, hex("FFFFFF"), 12, 22)
	Theme.addStroke(loginCard, BORDER_MID, 1.8)
	local loginTop = makeFrame(loginCard, "HeaderLogin", 0, 0, 432, 46, BLUE_NAV, 10, 23)
	makeLabel(loginTop, "TeksLogIn", 18, 0, 396, 46, 26, hex("FFFFFF"), F.Heading, "Masuk Akun Agen Loket", Enum.TextXAlignment.Left, 24)

	local userBox = makeFrame(loginCard, "KotakUser", 16, 58, 400, 42, hex("F1F5F9"), 8, 23)
	Theme.addStroke(userBox, BORDER_SOFT, 1.4)
	ui.userLbl = makeLabel(userBox, "UserTerisi", 14, 0, 372, 42, 24, INK_DARK, F.Mono, "agen_harapan01  •  ••••••••", Enum.TextXAlignment.Left, 24)

	ui.captchaCanvas = makeFrame(loginCard, "KanvasCaptchaPixel", 16, 110, 328, 92, hex("0F172A"), 8, 23)
	Theme.addStroke(ui.captchaCanvas, INK_DARK, 1.8)
	ui.refreshCaptchaBtn = makeFlatBtn(loginCard, "RefreshCaptchaBtn", 354, 110, 62, 92, BLUE_SOFT, BLUE_DARK, "", 24, 8, BLUE_NAV, 23)
	Art.drawSystemIcon(ui.refreshCaptchaBtn, "refresh", 30, UDim2.fromScale(0.5, 0.5), BLUE_DARK, { bg = BLUE_SOFT })

	ui.captchaStatusLbl = makeLabel(loginCard, "InfoCaptchaStatus", 16, 208, 400, 30, 22, BLUE_DARK, F.SemiBold, "Masukkan kode keamanan di atas", Enum.TextXAlignment.Left, 23)

	local captchaInputBox = makeFrame(loginCard, "KotakVerifikasi", 16, 244, 400, 62, hex("FFFFFF"), 8, 23)
	ui.captchaInputStroke = Theme.addStroke(captchaInputBox, BLUE_NAV, 2.4)
	ui.captchaInputLbl = makeLabel(captchaInputBox, "InputCaptcha", 12, 0, 376, 62, 36, INK_DARK, F.Mono, "_ _ _ _", Enum.TextXAlignment.Center, 24)

	ui.verifyLoginBtn = makeFlatBtn(loginCard, "VerifyLoginBtn", 16, 320, 400, 62, BLUE_BTN, hex("FFFFFF"), "Verifikasi & Masuk", 28, 9, BLUE_DARK, 23)
	makeLabel(loginCard, "LoginHelpFoot", 12, 392, 408, 28, 20, INK_MUTED, F.SemiBold, "Jaga kerahasiaan kode akses akun loket Anda", Enum.TextXAlignment.Center, 23)

	ui.loginNumpadCard = makeFrame(loginScreen, "NumpadLoginCard", 848, 28, 224, 398, hex("F8FAFC"), 12, 22)
	Theme.addStroke(ui.loginNumpadCard, BORDER_SOFT, 1.6)
end

local function buildMainPortalUI(ui: { [string]: any }, st: { [string]: any })
	local mainWeb = makeFrame(ui.browserWindow, "LayarPortalUtama", 0, 38, 1110, 466, hex("FFFFFF"), 0, 21)
	mainWeb.Visible = false
	ui.mainWeb = mainWeb

	-- AREA KERJA WEB LEBAR PENUH 1110 x 466 (0 SIDEBAR OTOMATIS PELANGGAN MEJA!)
	local rightWork = makeFrame(mainWeb, "AreaKerjaKanan", 0, 0, 1110, 466, hex("FFFFFF"), 0, 22)

	-- Bar Navigasi Atas Biru (1110 x 56)
	local navBar = makeFrame(rightWork, "BarNavigasiBiru", 0, 0, 1110, 56, BLUE_NAV, 0, 23)
	local brandHolder = makeFrame(navBar, "BrandPortalKiri", 12, 8, 168, 40, BLUE_DARK, 8, 24, 0.35)
	Art.drawSystemIcon(brandHolder, "globe_mini", 22, UDim2.fromOffset(20, 20), hex("7DD3FC"))
	makeLabel(brandHolder, "BrandPortalText", 36, 0, 126, 40, 25, hex("FFFFFF"), F.Heading, "NusaBayar", Enum.TextXAlignment.Left, 25)

	ui.tabTransaksiBtn = makeFlatBtn(navBar, "Tab_TRANSAKSI", 188, 6, 134, 44, BLUE_DARK, hex("FFFFFF"), "TRANSAKSI", 22, 7, nil, 24)
	ui.tabKolektifBtn = makeFlatBtn(navBar, "Tab_KOLEKTIF", 328, 6, 124, 44, BLUE_NAV, hex("FFFFFF"), "KOLEKTIF", 22, 7, nil, 24)
	ui.tabLaporanBtn = makeFlatBtn(navBar, "Tab_LAPORAN", 458, 6, 122, 44, BLUE_NAV, hex("FFFFFF"), "LAPORAN", 22, 7, nil, 24)
	ui.tabReprintBtn = makeFlatBtn(navBar, "Tab_CETAK_ULANG", 586, 6, 162, 44, BLUE_NAV, hex("FFFFFF"), "CETAK ULANG", 22, 7, nil, 24)
	ui.tabAdminBtn = makeFlatBtn(navBar, "Tab_ADMIN", 754, 6, 152, 44, GOLD_ACCENT, INK_DARK, "TARIF ADMIN", 22, 7, hex("CA8A04"), 24)

	local depositBox = makeFrame(navBar, "KotakDepositKanan", 914, 3, 186, 50, hex("073561"), 8, 24)
	Theme.addStroke(depositBox, GOLD_ACCENT, 1.4)
	ui.serverClockLbl = makeLabel(depositBox, "WaktuServer", 6, 2, 172, 22, 21, hex("BAE6FD"), F.SemiBold, "09:00 WIB", Enum.TextXAlignment.Right, 25)
	ui.depositValLbl = makeLabel(depositBox, "SaldoDepositHeader", 6, 23, 172, 26, 24, GOLD_ACCENT, F.Heading, "Rp250.000", Enum.TextXAlignment.Right, 25)

	-- HALAMAN TRANSAKSI LEBAR PENUH (1110 x 410)
	local txPage = makeFrame(rightWork, "HalamanTransaksi", 0, 56, 1110, 410, hex("FFFFFF"), 0, 23)
	ui.txPage = txPage

	local idFieldBtn = makeFlatBtn(txPage, "FocusIdpelBtn", 16, 8, 314, 54, hex("FFFFFF"), INK_DARK, "Nomor Pelanggan / Rekening", 23, 8, BLUE_NAV, 24)
	idFieldBtn.TextXAlignment = Enum.TextXAlignment.Left
	Theme.addPadding(idFieldBtn, 0, 0, 14, 10)
	ui.idFieldBtn = idFieldBtn

	local productDropBtn = makeFlatBtn(txPage, "ProductDropdownBtn", 338, 8, 322, 54, hex("F1F5F9"), INK_DARK, "", 22, 8, BORDER_MID, 24)
	ui.prodDropIconHolder = makeFrame(productDropBtn, "ProdDropIcon", 10, 12, 30, 30, hex("FFFFFF"), 0, 25, 1)
	ui.productDropLbl = makeLabel(productDropBtn, "ProdDropLabel", 48, 0, 242, 54, 23, INK_DARK, F.Heading, "PLN Prabayar", Enum.TextXAlignment.Left, 25)
	Art.drawSystemIcon(productDropBtn, "chevron_down", 16, UDim2.fromOffset(302, 27), INK_MUTED)
	ui.productDropBtn = productDropBtn

	ui.inquiryOkBtn = makeFlatBtn(txPage, "InquiryOkBtn", 668, 8, 90, 54, EMERALD, hex("FFFFFF"), "OK", 26, 8, hex("0E5E2D"), 24)
	ui.inquiryResetBtn = makeFlatBtn(txPage, "InquiryResetBtn", 764, 8, 90, 54, hex("E2E8F0"), INK_DARK, "RESET", 22, 8, BORDER_MID, 24)

	local tblHeader = makeFrame(txPage, "HeaderTabelHitam", 16, 68, 838, 34, TABLE_HEAD, 6, 24)
	makeLabel(tblHeader, "ColProduk", 14, 0, 206, 34, 22, hex("E2E8F0"), F.Heading, "Layanan", Enum.TextXAlignment.Left, 25)
	makeLabel(tblHeader, "ColNama", 226, 0, 260, 34, 22, GOLD_ACCENT, F.Heading, "Nama Pelanggan", Enum.TextXAlignment.Left, 25)
	makeLabel(tblHeader, "ColKet", 492, 0, 200, 34, 22, hex("E2E8F0"), F.Heading, "Rincian Tagihan", Enum.TextXAlignment.Left, 25)
	makeLabel(tblHeader, "ColTot", 698, 0, 126, 34, 22, hex("E2E8F0"), F.Heading, "Total", Enum.TextXAlignment.Right, 25)

	local inquiryCard = makeFrame(txPage, "BarisInquiry", 16, 106, 838, 228, hex("F8FAFC"), 8, 24)
	Theme.addStroke(inquiryCard, BORDER_SOFT, 1.5)
	ui.inquiryCard = inquiryCard

	local inqStatusBanner = makeFrame(inquiryCard, "PitaStatusInquiry", 12, 8, 814, 36, hex("E0F2FE"), 6, 25)
	ui.inqStatusBanner = inqStatusBanner
	ui.inqStatusIconHolder = makeFrame(inqStatusBanner, "StatusIconBox", 10, 9, 18, 18, hex("000000"), 0, 26, 1)
	ui.inqStatusLbl = makeLabel(inqStatusBanner, "TeksStatusInquiry", 36, 0, 766, 36, 22, BLUE_DARK, F.Heading, "Masukkan nomor pelanggan, pilih layanan, lalu klik OK", Enum.TextXAlignment.Left, 26)
	ui.inqStatusLbl.TextWrapped = true
	ui.inqStatusLbl.TextScaled = true
	local inqStatusCon = Instance.new("UITextSizeConstraint")
	inqStatusCon.MaxTextSize = 20
	inqStatusCon.MinTextSize = 11
	inqStatusCon.Parent = ui.inqStatusLbl

	local inqNameStrip = makeFrame(inquiryCard, "StripNamaPelanggan", 12, 50, 814, 46, hex("FFFFFF"), 7, 25)
	ui.inqNameStrip = inqNameStrip
	ui.inqNameAccent = makeFrame(inqNameStrip, "AksenNama", 0, 0, 6, 46, BLUE_NAV, 3, 26)
	Theme.addStroke(inqNameStrip, BORDER_SOFT, 1.2)
	ui.inqCustomerNameLbl = makeLabel(inqNameStrip, "NamaPelangganHasil", 18, 0, 784, 46, 27, INK_DARK, F.Heading, "Belum ada data tagihan aktif", Enum.TextXAlignment.Left, 26)

	local inqDetailLeftLbl = makeLabel(inquiryCard, "RincianKiriSub", 14, 104, 468, 114, 22, INK_DARK, F.SemiBold, "", Enum.TextXAlignment.Left, 25)
	inqDetailLeftLbl.TextWrapped = true
	inqDetailLeftLbl.TextYAlignment = Enum.TextYAlignment.Top
	ui.inqDetailLeftLbl = inqDetailLeftLbl

	local finBox = makeFrame(inquiryCard, "KotakRincianBiaya", 496, 102, 330, 118, hex("FFFFFF"), 8, 25)
	Theme.addStroke(finBox, BORDER_SOFT, 1.4)
	ui.finRow1Key = makeLabel(finBox, "FinKey1Meta", 14, 8, 156, 30, 22, INK_MUTED, F.SemiBold, "Potong Deposit", Enum.TextXAlignment.Left, 26)
	ui.finRow1Val = makeLabel(finBox, "FinVal1Meta", 172, 8, 144, 30, 22, hex("B91C1C"), F.Heading, "Rp0", Enum.TextXAlignment.Right, 26)
	ui.finRow2Key = makeLabel(finBox, "FinKey2Meta", 14, 41, 156, 30, 22, INK_MUTED, F.SemiBold, "Total Tagihan", Enum.TextXAlignment.Left, 26)
	ui.finRow2Val = makeLabel(finBox, "FinVal2Meta", 172, 41, 144, 30, 23, BLUE_DARK, F.Heading, "Rp0", Enum.TextXAlignment.Right, 26)
	makeFrame(finBox, "FinDiv", 14, 75, 302, 2, hex("E2E8F0"), 0, 26)
	ui.finRow3Key = makeLabel(finBox, "FinKey3Meta", 14, 81, 156, 30, 22, EMERALD_DARK, F.Heading, "Biaya Jasa Agen", Enum.TextXAlignment.Left, 26)
	ui.finRow3Val = makeLabel(finBox, "FinVal3Meta", 172, 81, 144, 30, 23, EMERALD, F.Heading, "+Rp0", Enum.TextXAlignment.Right, 26)

	local txFooter = makeFrame(txPage, "BarisBawahTransaksi", 16, 340, 838, 62, hex("F1F5F9"), 8, 24)
	Theme.addStroke(txFooter, BORDER_SOFT, 1.4)
	ui.previewRekapBtn = makeFlatBtn(txFooter, "PreviewRekapBtn", 8, 7, 154, 48, hex("FFFFFF"), INK_DARK, "Lihat Rekap", 22, 8, BORDER_MID, 25)
	ui.cetakRekapBtn = makeFlatBtn(txFooter, "CetakRekapBtn", 168, 7, 146, 48, hex("FFFFFF"), INK_DARK, "Cetak Rekap", 22, 8, BORDER_MID, 25)

	-- Tombol melirik HP WargaChat (HANYA tampil bila ada pesanan HP aktif, tidak pernah muncul untuk pelanggan meja!)
	local togglePhoneBtn = makeFlatBtn(txFooter, "TogglePhonePeekBtn", 320, 7, 178, 48, hex("CCFBF1"), PHONE_HEADER, "", 22, 8, hex("14B8A6"), 25)
	Art.drawSystemIcon(togglePhoneBtn, "smartphone", 22, UDim2.fromOffset(22, 24), PHONE_BEZEL, { screen = PHONE_HEADER })
	ui.togglePhoneLbl = makeLabel(togglePhoneBtn, "TogglePhoneCaption", 38, 0, 134, 48, 21, hex("0F5145"), F.Heading, "HP WargaChat", Enum.TextXAlignment.Left, 26)
	togglePhoneBtn.Visible = false
	ui.togglePhoneBtn = togglePhoneBtn

	-- Tombol kontekstual Tolak Kasbon (HANYA tampil saat penipu kasbon meminta utang, 0 bocoran IDPEL/nominal)
	ui.rejectFraudBtn = makeFlatBtn(txFooter, "RejectFraudBtn", 320, 7, 170, 48, hex("DC2626"), hex("FFFFFF"), "Tolak Kasbon", 22, 8, hex("991B1B"), 26)
	ui.rejectFraudBtn.Visible = false

	local grandTotalLbl = makeLabel(txFooter, "GrandTotalText", 506, 4, 156, 54, 22, INK_DARK, F.Heading, "Total Tagihan\nRp0", Enum.TextXAlignment.Right, 25)
	grandTotalLbl.TextWrapped = true
	ui.grandTotalLbl = grandTotalLbl
	ui.bayarBtn = makeFlatBtn(txFooter, "BayarBtn", 670, 7, 160, 48, BLUE_BTN, hex("FFFFFF"), "BAYAR", 24, 8, BLUE_DARK, 25)

	ui.txNumpadCard = makeFrame(txPage, "NumpadSentuh", 870, 8, 224, 394, hex("EFF5F9"), 10, 24)
	Theme.addStroke(ui.txNumpadCard, BORDER_SOFT, 1.5)

	-- KARTU LIRIKAN LAYAR HP WARGACHAT DI POJOK KIRI BAWAH (0 AUTO-COPY, 0 PELANGGAN MEJA!)
	local phonePeek = makeFrame(txPage, "LayarHPLirikan", 16, 128, 286, 268, PHONE_BEZEL, 18, 36)
	phonePeek.Visible = false
	Theme.addStroke(phonePeek, hex("475569"), 2.2)
	makeFrame(phonePeek, "SpeakerNotch", 118, 6, 50, 4, hex("334155"), 2, 37)
	ui.phonePeek = phonePeek

	local phoneScreen = makeFrame(phonePeek, "LayarDalamHP", 8, 15, 270, 244, PHONE_SCREEN, 12, 37)
	local phoneTopBar = makeFrame(phoneScreen, "HeaderWargaChat", 0, 0, 270, 38, PHONE_HEADER, 10, 38)
	Art.drawSystemIcon(phoneTopBar, "chat", 18, UDim2.fromOffset(18, 19), GOLD_ACCENT)
	makeLabel(phoneTopBar, "WargaChatAppTitle", 34, 0, 148, 38, 21, hex("FFFFFF"), F.Heading, "WargaChat", Enum.TextXAlignment.Left, 39)
	ui.closePhonePeekBtn = makeFlatBtn(phoneTopBar, "ClosePhonePeekBtn", 190, 5, 74, 28, hex("115E59"), hex("CCFBF1"), "Tutup", 21, 6, hex("2DD4BF"), 39)

	ui.phoneSenderLbl = makeLabel(phoneScreen, "PengirimChat", 10, 42, 250, 28, 22, INK_DARK, F.Heading, "Warga", Enum.TextXAlignment.Left, 38)
	local phoneBubble = makeFrame(phoneScreen, "GelembungPesan", 10, 74, 250, 160, hex("FFFFFF"), 10, 38)
	Theme.addStroke(phoneBubble, hex("99F6E4"), 1.4)
	local phoneMsgLbl = makeLabel(phoneBubble, "IsiPesanChat", 10, 8, 230, 74, 20, hex("1E293B"), F.SemiBold, "", Enum.TextXAlignment.Left, 39)
	phoneMsgLbl.TextWrapped = true
	phoneMsgLbl.TextYAlignment = Enum.TextYAlignment.Top
	ui.phoneMsgLbl = phoneMsgLbl

	local phoneIdStrip = makeFrame(phoneBubble, "BarisNomorChat", 10, 86, 230, 38, hex("FEF3C7"), 7, 39)
	Theme.addStroke(phoneIdStrip, hex("D97706"), 1.2)
	ui.phoneIdLbl = makeLabel(phoneIdStrip, "NomorPesanChat", 8, 0, 214, 38, 22, INK_DARK, F.Mono, "-", Enum.TextXAlignment.Center, 40)
	ui.phoneExtraLbl = makeLabel(phoneBubble, "InfoTambahanChat", 10, 128, 230, 26, 19, PHONE_HEADER, F.SemiBold, "", Enum.TextXAlignment.Left, 39)

	-- DROPDOWN PRODUK LEBAR 838px & RATA KIRI UTUH (0 TEKS TERPOTONG!)
	local dropdownOverlay = makeFrame(txPage, "DropdownProdukOverlay", 16, 64, 838, 338, hex("FFFFFF"), 10, 38)
	dropdownOverlay.Visible = false
	Theme.addStroke(dropdownOverlay, BLUE_DARK, 2.2)
	ui.dropdownOverlay = dropdownOverlay

	local searchBoxHolder = makeFrame(dropdownOverlay, "KotakCariProduk", 12, 8, 716, 42, hex("F8FAFC"), 8, 39)
	Theme.addStroke(searchBoxHolder, BLUE_NAV, 1.8)
	Art.drawSystemIcon(searchBoxHolder, "search", 20, UDim2.fromOffset(20, 21), BLUE_NAV)
	local productSearchBox = Instance.new("TextBox")
	productSearchBox.Name = "CariProdukInput"
	productSearchBox.Position = offset(40, 0)
	productSearchBox.Size = offset(666, 42)
	productSearchBox.BackgroundTransparency = 1
	productSearchBox.ClearTextOnFocus = false
	productSearchBox.AutoLocalize = false
	productSearchBox.Font = F.SemiBold
	productSearchBox.TextSize = 23
	productSearchBox.TextColor3 = INK_DARK
	productSearchBox.PlaceholderText = "Cari layanan: listrik, pdam, bpjs, wifi, pulsa, transfer..."
	productSearchBox.PlaceholderColor3 = INK_MUTED
	productSearchBox.Text = ""
	productSearchBox.TextXAlignment = Enum.TextXAlignment.Left
	productSearchBox.ZIndex = 40
	productSearchBox.Parent = searchBoxHolder
	ui.productSearchBox = productSearchBox

	ui.closeDropBtn = makeFlatBtn(dropdownOverlay, "TutupDropdownBtn", 736, 8, 90, 42, hex("FEE2E2"), hex("B91C1C"), "Tutup", 22, 8, hex("FCA5A5"), 39)

	local catBar = makeFrame(dropdownOverlay, "BarFilterKategori", 12, 56, 814, 34, hex("FFFFFF"), 0, 39, 1)
	local catBtns: { [string]: TextButton } = {}
	local catX = 0
	for _, catDef in ipairs(CATEGORY_FILTERS) do
		catBtns[catDef.id] = makeFlatBtn(
			catBar,
			"CatFilter_" .. catDef.id,
			catX,
			0,
			catDef.width,
			34,
			if catDef.id == "Semua" then BLUE_NAV else hex("F1F5F9"),
			if catDef.id == "Semua" then hex("FFFFFF") else INK_DARK,
			catDef.label,
			21,
			7,
			BORDER_SOFT,
			40
		)
		catX += catDef.width + 8
	end
	ui.catFilterButtons = catBtns

	local productListScroll = Instance.new("ScrollingFrame")
	productListScroll.Name = "DaftarProdukScroll"
	productListScroll.Position = offset(12, 96)
	productListScroll.Size = offset(814, 234)
	productListScroll.BackgroundTransparency = 1
	productListScroll.BorderSizePixel = 0
	productListScroll.ScrollBarThickness = 8
	productListScroll.ScrollBarImageColor3 = BLUE_NAV
	productListScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	productListScroll.CanvasSize = offset(0, 0)
	productListScroll.ZIndex = 39
	productListScroll.Parent = dropdownOverlay
	local prodListLayout = Instance.new("UIListLayout")
	prodListLayout.Padding = UDim.new(0, 6)
	prodListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	prodListLayout.Parent = productListScroll
	ui.productListScroll = productListScroll

	-- OVERLAY FORM TRANSFER BANK (838 x 394)
	local transferOverlay = makeFrame(txPage, "FormTransferOverlay", 16, 8, 838, 394, hex("FFFFFF"), 10, 40)
	transferOverlay.Visible = false
	Theme.addStroke(transferOverlay, BLUE_DARK, 2.4)
	ui.transferOverlay = transferOverlay
	local tfHead = makeFrame(transferOverlay, "HeaderTransfer", 0, 0, 838, 44, BLUE_DARK, 8, 41)
	makeLabel(tfHead, "JudulTransfer", 18, 0, 802, 44, 25, hex("FFFFFF"), F.Heading, "Formulir Pengiriman Uang Antarbank", Enum.TextXAlignment.Left, 42)

	ui.tfRekLbl = makeLabel(transferOverlay, "RekTujuanInfo", 18, 52, 802, 32, 24, INK_DARK, F.Mono, "Rekening Tujuan: -", Enum.TextXAlignment.Left, 41)
	ui.cycleBankBtn = makeFlatBtn(transferOverlay, "PilihBankTujuanBtn", 18, 90, 394, 56, hex("EFF6FF"), BLUE_DARK, "Bank Tujuan: BKH", 23, 8, BLUE_NAV, 41)
	ui.cycleCityBtn = makeFlatBtn(transferOverlay, "PilihKotaTujuanBtn", 426, 90, 394, 56, hex("EFF6FF"), BLUE_DARK, "Kota Tujuan: Kota Harapan", 23, 8, BLUE_NAV, 41)
	ui.tfAmtBtn = makeFlatBtn(transferOverlay, "FokusNominalTransferBtn", 18, 156, 394, 56, hex("FEFCE8"), INK_DARK, "Nominal Kirim: Rp0", 24, 8, hex("CA8A04"), 41)

	local beritaHolder = makeFrame(transferOverlay, "KotakBeritaTransfer", 426, 156, 394, 56, hex("F8FAFC"), 8, 41)
	Theme.addStroke(beritaHolder, BORDER_MID, 1.5)
	local beritaBox = Instance.new("TextBox")
	beritaBox.Name = "BeritaTransferInput"
	beritaBox.Position = offset(12, 0)
	beritaBox.Size = offset(370, 56)
	beritaBox.BackgroundTransparency = 1
	beritaBox.ClearTextOnFocus = false
	beritaBox.AutoLocalize = false
	beritaBox.Font = F.SemiBold
	beritaBox.TextSize = 23
	beritaBox.TextColor3 = INK_DARK
	beritaBox.PlaceholderText = "Keterangan kirim (maks. 18 huruf)"
	beritaBox.Text = st.transferBeritaText
	beritaBox.TextXAlignment = Enum.TextXAlignment.Left
	beritaBox.ZIndex = 42
	beritaBox.Parent = beritaHolder
	beritaBox:GetPropertyChangedSignal("Text"):Connect(function()
		if #beritaBox.Text > 18 then
			beritaBox.Text = string.sub(beritaBox.Text, 1, 18)
		end
		st.transferBeritaText = beritaBox.Text
	end)

	local tfKtpBox = makeFrame(transferOverlay, "KotakKtpTransfer", 18, 224, 802, 86, hex("F0FDF4"), 8, 41)
	Theme.addStroke(tfKtpBox, hex("86EFAC"), 1.4)
	local tfKtpInfoLbl = makeLabel(tfKtpBox, "InfoPengirimKTPSub", 14, 10, 774, 68, 22, hex("166534"), F.SemiBold, "Pastikan bank tujuan, nomor rekening, dan nominal kirim telah sesuai.\nDana yang sudah dikirimkan ke bank tujuan tidak dapat ditarik kembali.", Enum.TextXAlignment.Left, 42)
	tfKtpInfoLbl.TextWrapped = true
	tfKtpInfoLbl.TextYAlignment = Enum.TextYAlignment.Top
	ui.tfKtpInfoLbl = tfKtpInfoLbl

	ui.tfCancelBtn = makeFlatBtn(transferOverlay, "BatalTransferBtn", 18, 322, 210, 56, hex("FEE2E2"), hex("B91C1C"), "Kembali", 24, 8, hex("FCA5A5"), 41)
	ui.tfSubmitBtn = makeFlatBtn(transferOverlay, "KirimTransferInquiryBtn", 242, 322, 578, 56, BLUE_BTN, hex("FFFFFF"), "Cek Rekening & Biaya Pengiriman", 25, 8, BLUE_DARK, 41)

	-- SUB-HALAMAN LEBAR PENUH (1110 x 410): KOLEKTIF, LAPORAN, CETAK ULANG, TARIF ADMIN
	local subPage = makeFrame(rightWork, "HalamanSubPortal", 0, 56, 1110, 410, hex("F8FAFC"), 0, 23)
	subPage.Visible = false
	ui.subPage = subPage
	ui.subTitleLbl = makeLabel(subPage, "JudulSubHalaman", 20, 12, 808, 36, 26, BLUE_DARK, F.Heading, "REKAP PEMBUKUAN HARIAN LOKET", Enum.TextXAlignment.Left, 24)
	ui.subActionBtn = makeFlatBtn(subPage, "AksiUtamaSubBtn", 844, 6, 246, 46, BLUE_BTN, hex("FFFFFF"), "Cetak Rekap", 23, 8, BLUE_DARK, 24)

	local subScroll = Instance.new("ScrollingFrame")
	subScroll.Name = "IsiSubScroll"
	subScroll.Position = offset(20, 60)
	subScroll.Size = offset(1070, 342)
	subScroll.BackgroundTransparency = 1
	subScroll.BorderSizePixel = 0
	subScroll.ScrollBarThickness = 8
	subScroll.ScrollBarImageColor3 = BLUE_NAV
	subScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	subScroll.CanvasSize = offset(0, 0)
	subScroll.ZIndex = 24
	subScroll.Parent = subPage
	local subLayout = Instance.new("UIListLayout")
	subLayout.Padding = UDim.new(0, 8)
	subLayout.SortOrder = Enum.SortOrder.LayoutOrder
	subLayout.Parent = subScroll
	ui.subScroll = subScroll

	-- OVERLAY KONFIRMASI BAYAR & PROSES SERVER / GANGGUAN (1110 x 466)
	local confirmScrim = makeFrame(rightWork, "ScrimKonfirmasi", 0, 0, 1110, 466, hex("09141C"), 0, 43, 0.42)
	confirmScrim.Visible = false
	ui.confirmScrim = confirmScrim
	local confirmOverlay = makeFrame(confirmScrim, "PopupKonfirmasiBayar", 225, 48, 660, 368, hex("FFFFFF"), 12, 44)
	Theme.addStroke(confirmOverlay, BLUE_DARK, 2.5)
	local cfTop = makeFrame(confirmOverlay, "HeaderKonfirmasi", 0, 0, 660, 48, BLUE_DARK, 10, 45)
	makeLabel(cfTop, "JudulKonfirmasi", 18, 0, 624, 48, 26, hex("FFFFFF"), F.Heading, "Konfirmasi Pembayaran Tagihan", Enum.TextXAlignment.Left, 46)
	local cfBodyLbl = makeLabel(confirmOverlay, "IsiKonfirmasi", 20, 60, 620, 224, 23, INK_DARK, F.SemiBold, "", Enum.TextXAlignment.Left, 45)
	cfBodyLbl.TextWrapped = true
	cfBodyLbl.TextYAlignment = Enum.TextYAlignment.Top
	ui.cfBodyLbl = cfBodyLbl
	ui.cfCancelBtn = makeFlatBtn(confirmOverlay, "BatalKonfirmasiBayarBtn", 20, 296, 210, 56, hex("E2E8F0"), INK_DARK, "Kembali", 24, 9, BORDER_MID, 45)
	ui.cfPayNowBtn = makeFlatBtn(confirmOverlay, "KonfirmasiBayarSekarangBtn", 244, 296, 396, 56, EMERALD, hex("FFFFFF"), "Proses Pembayaran", 25, 9, hex("0E5E2D"), 45)

	local busyScrim = makeFrame(rightWork, "ScrimProses", 0, 0, 1110, 466, hex("09141C"), 0, 46, 0.40)
	busyScrim.Visible = false
	ui.busyScrim = busyScrim
	local busyOverlay = makeFrame(busyScrim, "OverlayProsesServer", 195, 88, 720, 290, hex("FFFFFF"), 12, 47)
	Theme.addStroke(busyOverlay, BLUE_DARK, 2.4)
	ui.busyIconHolder = makeFrame(busyOverlay, "BusyIconHolder", 340, 20, 40, 40, hex("FFFFFF"), 0, 48, 1)
	ui.busyTitleLbl = makeLabel(busyOverlay, "JudulProses", 24, 66, 672, 40, 29, BLUE_DARK, F.Heading, "Memproses Pembayaran...", Enum.TextXAlignment.Center, 48)
	local busySubLbl = makeLabel(busyOverlay, "SubProsesSub", 24, 110, 672, 54, 23, INK_DARK, F.SemiBold, "Menghubungi pusat layanan NusaBayar", Enum.TextXAlignment.Center, 48)
	busySubLbl.TextWrapped = true
	ui.busySubLbl = busySubLbl
	ui.busyTrack = makeFrame(busyOverlay, "RelProsesHijau", 60, 184, 600, 22, hex("E2E8F0"), 8, 48)
	ui.busyFill = makeFrame(ui.busyTrack, "IsiProsesHijau", 0, 0, 30, 22, hex("16A34A"), 8, 49)
	ui.fixStalledBtn = makeFlatBtn(busyOverlay, "FixStalledPCBtn", 180, 204, 360, 62, hex("DC2626"), hex("FFFFFF"), "Pulihkan Sistem", 26, 10, hex("991B1B"), 49)
	ui.fixStalledBtn.Visible = false
end

local function buildUtilityAndTaskbarUI(holder: Frame, ui: { [string]: any })
	-- JENDELA UTILITAS PERANGKAT CETAK (Panduan Loket dihapus total dari OS!)
	local utilWindow = makeFrame(holder, "JendelaUtilitasOS", 130, 30, 850, 444, hex("FFFFFF"), 12, 26)
	utilWindow.Visible = false
	Theme.addStroke(utilWindow, CHROME_DARK, 2.2)
	ui.utilWindow = utilWindow

	local utilTop = makeFrame(utilWindow, "HeaderUtilitas", 0, 0, 850, 44, CHROME_DARK, 10, 27)
	ui.utilTitleLbl = makeLabel(utilTop, "JudulUtilitas", 18, 0, 740, 44, 24, hex("FFFFFF"), F.Heading, "Pengaturan Perangkat Cetak", Enum.TextXAlignment.Left, 28)
	ui.closeUtilBtn = makeFlatBtn(utilTop, "CloseUtilWindowBtn", 794, 7, 46, 30, hex("B91C1C"), hex("FFFFFF"), "", 22, 6, nil, 28)
	Art.drawSystemIcon(ui.closeUtilBtn, "win_close", 16, UDim2.fromScale(0.5, 0.5), hex("FFFFFF"))

	local printerUtilPane = makeFrame(utilWindow, "PaneUtilitasPrinter", 0, 44, 850, 400, hex("F8FAFC"), 0, 27)
	ui.printerUtilPane = printerUtilPane
	Art.drawAppIcon(printerUtilPane, "printer", 76, UDim2.fromOffset(74, 78), Vector2.new(0.5, 0.5), 28)
	ui.utilPrinterTitle = makeLabel(printerUtilPane, "PrinterStatusTitle", 132, 38, 690, 36, 28, INK_DARK, F.Heading, "Printer Pita NusaPrint LX: Mati", Enum.TextXAlignment.Left, 28)
	local utilPrinterSub = makeLabel(printerUtilPane, "PrinterStatusSub", 132, 78, 690, 48, 22, INK_MUTED, F.SemiBold, "Kelola daya perangkat cetak struk dan buku rekap harian pada meja kasir.", Enum.TextXAlignment.Left, 28)
	utilPrinterSub.TextWrapped = true

	local utilPrinterCard = makeFrame(printerUtilPane, "KartuInfoPrinter", 32, 148, 786, 134, hex("FFFFFF"), 10, 28)
	Theme.addStroke(utilPrinterCard, BORDER_SOFT, 1.5)
	local utilPrinterSpecsLbl = makeLabel(utilPrinterCard, "SpecPrinterSub", 20, 14, 746, 106, 23, INK_DARK, F.SemiBold, "", Enum.TextXAlignment.Left, 29)
	utilPrinterSpecsLbl.TextWrapped = true
	utilPrinterSpecsLbl.TextYAlignment = Enum.TextYAlignment.Top
	ui.utilPrinterSpecsLbl = utilPrinterSpecsLbl

	ui.utilPrinterToggleBtn = makeFlatBtn(printerUtilPane, "UtilPrinterToggleBtn", 32, 306, 360, 62, EMERALD, hex("FFFFFF"), "Nyalakan Daya Printer", 25, 10, hex("0E5E2D"), 28)
	ui.utilOpenRecapBtn = makeFlatBtn(printerUtilPane, "UtilOpenRecapBtn", 412, 306, 406, 62, BLUE_BTN, hex("FFFFFF"), "Buka Laporan & Cetak Rekap", 24, 10, BLUE_DARK, 28)

	-- WINDOWS TASKBAR BAWAH (44px) + START MENU POPUP
	local taskbar = makeFrame(holder, "TaskbarOS", 0, 504, 1110, 44, TASKBAR_BG, 0, 50)
	taskbar.Visible = false
	makeFrame(taskbar, "TaskbarHairline", 0, 0, 1110, 1, hex("2B4C5E"), 0, 51)
	ui.taskbar = taskbar

	local startMenuBtn = makeFlatBtn(taskbar, "StartMenuBtn", 6, 4, 116, 36, TASKBAR_PILL, hex("FFFFFF"), "", 22, 8, hex("2E5266"), 51)
	Art.drawSystemIcon(startMenuBtn, "start", 20, UDim2.fromOffset(20, 18))
	makeLabel(startMenuBtn, "StartCaption", 36, 0, 74, 36, 22, hex("F8FAFC"), F.Heading, "Mulai", Enum.TextXAlignment.Left, 52)
	ui.startMenuBtn = startMenuBtn

	local tbNusaBtn = makeFlatBtn(taskbar, "TaskbarNusaBayarBtn", 128, 4, 236, 36, TASKBAR_ACTIVE, hex("FFFFFF"), "", 22, 8, hex("38BDF8"), 51)
	Art.drawSystemIcon(tbNusaBtn, "globe_mini", 18, UDim2.fromOffset(18, 18), hex("7DD3FC"))
	ui.tbNusaLbl = makeLabel(tbNusaBtn, "TbNusaCaption", 34, 0, 196, 36, 22, hex("F8FAFC"), F.Heading, "NusaBayar PPOB", Enum.TextXAlignment.Left, 52)
	ui.tbNusaIndicator = makeFrame(tbNusaBtn, "TbNusaLine", 68, 32, 100, 3, hex("38BDF8"), 2, 52)
	ui.tbNusaBtn = tbNusaBtn

	local tbPrinterBtn = makeFlatBtn(taskbar, "TaskbarPrinterBtn", 370, 4, 174, 36, TASKBAR_PILL, hex("FFFFFF"), "", 22, 8, hex("335061"), 51)
	ui.tbPrinterIconHolder = makeFrame(tbPrinterBtn, "TbPrinterIcon", 8, 8, 20, 20, hex("000000"), 0, 52, 1)
	ui.tbPrinterLbl = makeLabel(tbPrinterBtn, "TbPrinterStatus", 34, 0, 134, 36, 22, hex("F8FAFC"), F.SemiBold, "Printer Mati", Enum.TextXAlignment.Left, 52)
	ui.tbPrinterBtn = tbPrinterBtn

	ui.tbExtraBtn = makeFlatBtn(taskbar, "TaskbarExtraAppBtn", 550, 4, 152, 36, TASKBAR_ACTIVE, hex("FFFFFF"), "Utilitas Printer", 21, 8, hex("6EE7B7"), 51)
	ui.tbExtraBtn.Visible = false

	ui.trayWifiHolder = makeFrame(taskbar, "TrayWifiHolder", 708, 6, 30, 32, hex("000000"), 0, 51, 1)
	ui.trayAudioHolder = makeFrame(taskbar, "TrayAudioHolder", 740, 6, 28, 32, hex("000000"), 0, 51, 1)
	ui.trayBatteryHolder = makeFrame(taskbar, "TrayBatteryHolder", 772, 6, 30, 32, hex("000000"), 0, 51, 1)

	local trayDepPill = makeFrame(taskbar, "TrayDepositPill", 808, 5, 162, 34, hex("10362B"), 8, 51)
	ui.trayDepStroke = Theme.addStroke(trayDepPill, hex("CA8A04"), 1.3)
	ui.trayDepLbl = makeLabel(trayDepPill, "TrayDepCaption", 8, 0, 146, 34, 22, GOLD_ACCENT, F.Heading, "Rp250.000", Enum.TextXAlignment.Center, 52)
	ui.trayClockLbl = makeLabel(taskbar, "TrayClockStatus", 974, 4, 130, 36, 22, hex("F1F5F9"), F.SemiBold, "09:00 WIB", Enum.TextXAlignment.Right, 51)

	-- START MENU POPUP (5 Pintasan Aplikasi + Matikan Komputer)
	local startMenu = makeFrame(holder, "StartMenuPopup", 8, 174, 360, 324, START_BG, 12, 56)
	startMenu.Visible = false
	Theme.addStroke(startMenu, hex("335A70"), 1.8)
	ui.startMenu = startMenu

	local startHead = makeFrame(startMenu, "StartHeader", 0, 0, 360, 62, hex("163040"), 10, 57)
	Art.drawBootLogo(startHead, 40, UDim2.fromOffset(30, 31), 58)
	ui.startLoketLbl = makeLabel(startHead, "StartLoketName", 58, 8, 290, 26, 24, hex("FFFFFF"), F.Heading, "Loket Kampung", Enum.TextXAlignment.Left, 58)
	ui.startSubLbl = makeLabel(startHead, "StartMetaSub", 58, 34, 290, 24, 21, hex("93C5FD"), F.SemiBold, "NusaPC • Level 1 • NusaOS 11", Enum.TextXAlignment.Left, 58)

	local shortcuts = {
		{ name = "StartApp_NusaBayar", icon = "nusabayar", label = "NusaBayar Browser PPOB" },
		{ name = "StartApp_Rekap", icon = "rekap", label = "Rekap & Pembukuan" },
		{ name = "StartApp_Admin", icon = "admin", label = "Pengaturan Tarif Admin" },
		{ name = "StartApp_Kolektif", icon = "kolektif", label = "Kolektif Warga / RT" },
		{ name = "StartApp_Printer", icon = "printer", label = "Utilitas Printer" },
	}
	local scBtns: { [string]: TextButton } = {}
	for idx, sc in ipairs(shortcuts) do
		local rowBtn = makeFlatBtn(startMenu, sc.name, 10, 68 + (idx - 1) * 38, 340, 34, hex("162C3A"), hex("F8FAFC"), "", 22, 7, nil, 57)
		Art.drawAppIcon(rowBtn, sc.icon, 26, UDim2.fromOffset(19, 17), Vector2.new(0.5, 0.5), 58)
		makeLabel(rowBtn, "StartRowCaption", 40, 0, 292, 34, 22, hex("F1F5F9"), F.SemiBold, sc.label, Enum.TextXAlignment.Left, 58)
		scBtns[sc.name] = rowBtn
	end
	ui.startShortcutBtns = scBtns

	makeFrame(startMenu, "StartFooterDiv", 10, 264, 340, 1, hex("28485C"), 0, 57)
	makeLabel(startMenu, "StartVerFoot", 14, 276, 126, 34, 21, hex("94A3B8"), F.SemiBold, "NusaOS 11", Enum.TextXAlignment.Left, 57)

	local turnOffPcBtn = makeFlatBtn(startMenu, "TurnOffPCBtn", 142, 272, 208, 42, hex("991B1B"), hex("FFFFFF"), "", 22, 8, hex("EF4444"), 57)
	Art.drawSystemIcon(turnOffPcBtn, "power", 18, UDim2.fromOffset(20, 21), hex("FFFFFF"), { bg = hex("991B1B") })
	makeLabel(turnOffPcBtn, "TurnOffCaption", 36, 0, 166, 42, 22, hex("FFFFFF"), F.Heading, "Matikan Komputer", Enum.TextXAlignment.Left, 58)
	ui.turnOffPcBtn = turnOffPcBtn
end

-- =============================================================================
-- INSTANCE PORTAL MONITOR 1110x548 (NusaOS 11 + NusaBayar PPOB)
-- =============================================================================

export type AppInstance = {
	root: Frame,
	setContext: (counterIdx: number, cust: ClientState.ClientCustomer?, isStalled: boolean, isProcessing: boolean) -> (),
	handleKeyInput: (keyCode: Enum.KeyCode) -> boolean,
	getPowerState: () -> string,
	triggerPhysicalPower: () -> (),
	showProcessingBar: (durationSec: number) -> (),
}

function PPOBAppUI.mountInto(
	parentRoot: Frame,
	callbacks: {
		onPhysicalPowerRequested: (() -> ())?,
		onRejectFraud: (() -> ())?,
		onFixStalled: (() -> ())?,
		onRequestSpecialPrint: ((mode: string, data: any) -> ())?,
	}
): AppInstance
	bindRemotesOnce()

	local holder = makeFrame(parentRoot, "NusaBayarRoot", 0, 0, 1110, 548, hex("0A1116"), 0, 1)
	holder.ClipsDescendants = true

	local st: { [string]: any } = {
		counterIndex = 1,
		currentCustomer = nil :: ClientState.ClientCustomer?,
		lastCustomerId = "",
		stalledFlag = false,
		activeWindow = "NONE", -- "NONE" | "NUSABAYAR" | "PRINTER_UTIL"
		startMenuOpen = false,
		lastObservedPcState = "OFF",
		activeTab = "TRANSAKSI",
		activeInputTarget = "IDPEL",
		phonePeekOpen = true,
		lastPhoneOrderId = "",
		selectedCategoryFilter = "Semua",
		captchaTyped = "",
		idpelTyped = "",
		selectedProductId = "pln_prepaid",
		manualProductSelected = false,
		dropdownOpen = false,
		transferModalOpen = false,
		confirmPayOpen = false,
		recapPreviewOpen = false,
		selectedBankIdx = 1,
		selectedCityIdx = 1,
		transferAmountDigits = "",
		transferBeritaText = "TRANSFER LOKET",
		localStatusBanner = "",
		localStatusIsErr = false,
		payAnimTween = nil :: Tween?,
		bootAnimTween = nil :: Tween?,
		lastBootCounterState = "",
		lastTrayKey = "",
		lastProdIconId = "",
		lastStatusIconKind = "",
		lastBusyIconKind = "",
	}

	local ui: { [string]: any } = {}
	local captchaPixelPool: { Frame } = {}
	local noisePixelPool: { Frame } = {}

	buildOffAndBootScreens(holder, ui)
	buildDesktopScreen(holder, ui)
	buildBrowserChromeAndLogin(holder, ui)
	buildMainPortalUI(ui, st)
	buildUtilityAndTaskbarUI(holder, ui)

	local function getCounterSync(): { [string]: any }
		local map = syncData.counters
		if typeof(map) == "table" then
			local entry = map[tostring(st.counterIndex)] or map[st.counterIndex]
			if typeof(entry) == "table" then
				return entry
			end
		end
		return { pcState = "OFF", printerPowerOn = false }
	end

	local function getEffectiveLoketAdmin(prod: ProductDef): number
		local map = syncData.adminFeeSettings
		if typeof(map) == "table" and typeof(map[prod.id]) == "number" then
			return map[prod.id]
		end
		return prod.defaultAdmin
	end

	local function renderCaptchaMatrix(cap: any)
		for _, f in ipairs(captchaPixelPool) do
			f.Visible = false
		end
		for _, f in ipairs(noisePixelPool) do
			f.Visible = false
		end

		local matrices: { any } = {}
		local tired = (tonumber(syncData.tiredLevel) or 0) > 0
		if typeof(cap) == "table" and typeof(cap.matrices) == "table" and #cap.matrices > 0 then
			matrices = cap.matrices
			if cap.isTired == true then
				tired = true
			end
		else
			local fallbackCode = if tired then "48427" else "4842"
			for i = 1, #fallbackCode do
				local ch = string.sub(fallbackCode, i, i)
				table.insert(matrices, FALLBACK_DIGITS_5X7[ch] or FALLBACK_DIGITS_5X7["4"])
			end
		end

		local digitCount = #matrices
		local cellW = if digitCount >= 5 then 8 else 10
		local cellH = 8
		local digitSpan = 5 * cellW + (if digitCount >= 5 then 14 else 18)
		local totalW = digitCount * digitSpan - 14
		local startX = math.max(12, math.floor((328 - totalW) * 0.5))
		local baseY = 16
		local seedStr = tostring(if typeof(cap) == "table" then (cap.challengeId or digitCount) else "seed")
		local seed = 17
		for i = 1, #seedStr do
			seed = (seed * 31 + string.byte(seedStr, i)) % 9973
		end

		local usedPixels = 0
		for dIdx, mat in ipairs(matrices) do
			local jitterY = if tired then (((seed + dIdx * 7) % 5) - 2) * 3 else (((seed + dIdx * 3) % 3) - 1) * 2
			local shear = if tired and dIdx % 2 == 0 then -1 else 1
			for r = 1, 7 do
				local rowVal = if typeof(mat) == "table" then mat[r] else nil
				for c = 1, 5 do
					local on = false
					if typeof(rowVal) == "string" then
						local ch = string.sub(rowVal, c, c)
						on = (ch == "#" or ch == "1" or ch == "X" or ch == "*" or ch == "@")
					elseif typeof(rowVal) == "table" then
						local vCell = rowVal[c]
						on = (vCell == true or vCell == 1 or vCell == "#")
					end
					if on then
						usedPixels += 1
						local px = captchaPixelPool[usedPixels]
						if not px then
							px = Instance.new("Frame")
							px.Name = "Px"
							px.BorderSizePixel = 0
							px.ZIndex = 24
							px.Parent = ui.captchaCanvas
							captchaPixelPool[usedPixels] = px
						end
						local shiftX = if tired then math.floor((r - 4) * shear * 1.3) else 0
						px.Position = offset(startX + (dIdx - 1) * digitSpan + (c - 1) * cellW + shiftX, baseY + (r - 1) * cellH + jitterY)
						px.Size = offset(cellW - 1, cellH - 1)
						local shade = if tired and (r + c + dIdx) % 3 == 0 then 195 else 248
						px.BackgroundColor3 = Color3.fromRGB(shade, shade, shade)
						px.Visible = true
					end
				end
			end
		end

		local noiseCount = if tired then 38 else 14
		for n = 1, noiseCount do
			local nf = noisePixelPool[n]
			if not nf then
				nf = Instance.new("Frame")
				nf.Name = "Noise"
				nf.BorderSizePixel = 0
				nf.ZIndex = 24
				nf.Parent = ui.captchaCanvas
				noisePixelPool[n] = nf
			end
			local nx = 8 + ((seed * n * 13 + n * 29) % 308)
			local ny = 6 + ((seed * n * 7 + n * 19) % 78)
			local nw = if tired and n % 4 == 0 then 13 else 5
			local nh = if tired and n % 5 == 0 then 3 else 4
			nf.Position = offset(nx, ny)
			nf.Size = offset(nw, nh)
			local lum = if n % 2 == 0 then 210 else 120
			nf.BackgroundColor3 = Color3.fromRGB(lum, lum, lum)
			nf.Visible = true
		end
	end

	local refreshAll: () -> ()

	local function openBrowserOnTab(tab: string?)
		Audio.play("sfx_ui_click")
		st.startMenuOpen = false
		if tab then
			st.activeTab = tab
			st.recapPreviewOpen = false
		end
		st.activeWindow = "NUSABAYAR"
		local pcState = tostring(getCounterSync().pcState or "OFF")
		if pcState == "DESKTOP" then
			st.captchaTyped = ""
			st.localStatusBanner = ""
			st.localStatusIsErr = false
			firePPOB({ action = "open_app", counterIndex = st.counterIndex })
		end
		refreshAll()
	end

	local function openUtilityWindow(kind: string)
		Audio.play("sfx_ui_click")
		st.startMenuOpen = false
		st.activeWindow = kind
		refreshAll()
	end

	local function rebuildProductDropdownRows()
		for _, ch in ipairs(ui.productListScroll:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local q = string.lower(string.gsub(ui.productSearchBox.Text, "^%s*(.-)%s*$", "%1") or "")
		local orderIdx = 0
		for _, prod in ipairs(getProducts()) do
			local catOk = matchesCategoryFilter(prod, st.selectedCategoryFilter)
			local hay = string.lower(prod.name .. " " .. prod.category .. " " .. prod.keywords .. " " .. prod.id)
			local qOk = (q == "" or string.find(hay, q, 1, true) ~= nil)
			if catOk and qOk then
				orderIdx += 1
				local adm = getEffectiveLoketAdmin(prod)
				local isSel = prod.id == st.selectedProductId
				local rowBtn = Instance.new("TextButton")
				rowBtn.Name = "Prod_" .. prod.id
				rowBtn.Size = UDim2.new(1, -12, 0, 54)
				rowBtn.BackgroundColor3 = if isSel then hex("E0F2FE") else hex("F8FAFC")
				rowBtn.Text = ""
				rowBtn.AutoButtonColor = false
				rowBtn.AutoLocalize = false
				rowBtn.BorderSizePixel = 0
				rowBtn.LayoutOrder = orderIdx
				rowBtn.ZIndex = 40
				Theme.addCorner(rowBtn, 8)
				Theme.addStroke(rowBtn, if isSel then BLUE_NAV else BORDER_SOFT, if isSel then 1.8 else 1.2)
				rowBtn.Parent = ui.productListScroll

				Art.drawProductIcon(rowBtn, prod.id, 34, UDim2.fromOffset(26, 27), 41)
				makeLabel(rowBtn, "ProdRowName", 54, 4, 540, 26, 23, INK_DARK, F.Heading, prod.name, Enum.TextXAlignment.Left, 41)
				makeLabel(rowBtn, "ProdRowCatTag", 54, 29, 540, 22, 20, INK_MUTED, F.SemiBold, prod.category, Enum.TextXAlignment.Left, 41)

				local admPill = makeFrame(rowBtn, "AdminBadgePill", 604, 10, 188, 34, if isSel then BLUE_NAV else hex("E2E8F0"), 7, 41)
				makeLabel(
					admPill,
					"AdminRowBadge",
					6,
					0,
					176,
					34,
					21,
					if isSel then hex("FFFFFF") else BLUE_DARK,
					F.Heading,
					"Biaya Admin " .. FormatUtil.formatRupiah(adm),
					Enum.TextXAlignment.Center,
					42
				)

				rowBtn.Activated:Connect(function()
					Audio.play("sfx_ui_click")
					st.selectedProductId = prod.id
					st.manualProductSelected = true
					st.dropdownOpen = false
					if prod.id == "transfer_bank" then
						st.transferModalOpen = true
						st.activeInputTarget = "TRANSFER_AMT"
					else
						st.activeInputTarget = "IDPEL"
					end
					refreshAll()
				end)
			end
		end
		if orderIdx == 0 then
			makeLabel(ui.productListScroll, "KosongSub", 0, 0, 790, 60, 23, INK_MUTED, F.SemiBold, "Tidak ditemukan layanan yang sesuai pencarian", Enum.TextXAlignment.Center, 40)
		end
	end

	local function rebuildSubPage()
		for _, ch in ipairs(ui.subScroll:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end

		if st.activeTab == "ADMIN" then
			ui.subTitleLbl.Text = "PENGATURAN TARIF BIAYA ADMIN LOKET"
			ui.subActionBtn.Text = "Kembali ke Transaksi"
			for idx, prod in ipairs(getProducts()) do
				local curFee = getEffectiveLoketAdmin(prod)
				local margin = curFee - prod.baseAdmin
				local tierText, tierBg, tierInk = computeAdminFairness(prod, curFee)

				local row = makeFrame(ui.subScroll, "AdminRow_" .. prod.id, 0, 0, 1052, 74, hex("FFFFFF"), 9, 25)
				row.LayoutOrder = idx
				Theme.addStroke(row, BORDER_SOFT, 1.4)

				Art.drawProductIcon(row, prod.id, 38, UDim2.fromOffset(30, 37), 26)
				makeLabel(row, "NamaProduk", 60, 8, 444, 28, 24, INK_DARK, F.Heading, prod.name, Enum.TextXAlignment.Left, 26)
				makeLabel(
					row,
					"InfoMargin",
					60,
					38,
					444,
					26,
					20,
					EMERALD_DARK,
					F.SemiBold,
					string.format("Potongan Pusat %s • Margin Loket %s", FormatUtil.formatRupiah(prod.baseAdmin), FormatUtil.formatRupiah(margin)),
					Enum.TextXAlignment.Left,
					26
				)

				local badgeFrame = makeFrame(row, "BadgeWajar", 516, 17, 196, 40, tierBg, 8, 26)
				makeLabel(badgeFrame, "TeksWajar", 6, 0, 184, 40, 21, tierInk, F.Heading, tierText, Enum.TextXAlignment.Center, 27)

				local minusBtn = makeFlatBtn(row, "AdminMinus_" .. prod.id, 728, 12, 82, 50, hex("F1F5F9"), INK_DARK, "-1.000", 22, 8, BORDER_MID, 26)
				makeLabel(row, "NilaiAdmin", 816, 12, 138, 50, 24, BLUE_DARK, F.Heading, FormatUtil.formatRupiah(curFee), Enum.TextXAlignment.Center, 26)
				local plusBtn = makeFlatBtn(row, "AdminPlus_" .. prod.id, 960, 12, 82, 50, hex("DBEAFE"), BLUE_DARK, "+1.000", 22, 8, BLUE_NAV, 26)

				minusBtn.Activated:Connect(function()
					Audio.play("sfx_ui_click")
					local nextFee = math.max(prod.minAdmin, curFee - 1000)
					firePPOB({ action = "set_admin_fee", productId = prod.id, fee = nextFee })
				end)
				plusBtn.Activated:Connect(function()
					Audio.play("sfx_ui_click")
					local nextFee = math.min(prod.maxAdmin, curFee + 1000)
					firePPOB({ action = "set_admin_fee", productId = prod.id, fee = nextFee })
				end)
			end
		elseif st.activeTab == "KOLEKTIF" then
			ui.subTitleLbl.Text = "DAFTAR TAGIHAN KOLEKTIF WARGA RT"
			ui.subActionBtn.Text = "Kembali ke Transaksi"
			local groups = if typeof(syncData.kolektifGroups) == "table" then syncData.kolektifGroups else {}
			for idx, grp in ipairs(groups) do
				local settled = grp.settledToday == true
				local row = makeFrame(ui.subScroll, "Kolektif_" .. tostring(grp.id), 0, 0, 1052, 82, hex("FFFFFF"), 9, 25)
				row.LayoutOrder = idx
				Theme.addStroke(row, BORDER_SOFT, 1.4)

				Art.drawProductIcon(row, "kolektif", 40, UDim2.fromOffset(30, 41), 26)
				makeLabel(row, "NamaGrup", 62, 10, 720, 30, 26, INK_DARK, F.Heading, sanitizeDiegeticText(tostring(grp.name or grp.id)), Enum.TextXAlignment.Left, 26)
				makeLabel(
					row,
					"InfoPengepulSub",
					62,
					44,
					720,
					28,
					22,
					INK_MUTED,
					F.SemiBold,
					string.format("Koordinator: %s • %d tagihan warga", sanitizeDiegeticText(tostring(grp.collectorName or "Warga")), tonumber(grp.itemCount) or 4),
					Enum.TextXAlignment.Left,
					26
				)
				local procBtn = makeFlatBtn(
					row,
					"ProsesKolektif_" .. tostring(grp.id),
					804,
					15,
					232,
					52,
					if settled then hex("E2E8F0") else BLUE_BTN,
					if settled then INK_MUTED else hex("FFFFFF"),
					if settled then "Lunas Hari Ini" else "Proses Tagihan",
					23,
					8,
					if settled then BORDER_SOFT else BLUE_DARK,
					26
				)
				procBtn.Active = not settled
				procBtn.Activated:Connect(function()
					if settled then
						return
					end
					Audio.play("sfx_ui_click")
					firePPOB({ action = "kolektif_inquiry", counterIndex = st.counterIndex, groupId = grp.id })
					st.activeTab = "TRANSAKSI"
					refreshAll()
				end)
			end
		elseif st.activeTab == "LAPORAN" or st.recapPreviewOpen then
			ui.subTitleLbl.Text = "REKAP PEMBUKUAN HARIAN LOKET"
			ui.subActionBtn.Text = "Cetak Rekap"
			local rec = if typeof(syncData.dailyRecap) == "table" then syncData.dailyRecap else {}
			local summaryRow = makeFrame(ui.subScroll, "RingkasanRekap", 0, 0, 1052, 124, hex("F8FAFC"), 0, 25, 1)
			summaryRow.LayoutOrder = 1

			local function makeStatTile(x: number, w: number, title: string, mainVal: string, subVal: string, border: Color3, valCol: Color3)
				local card = makeFrame(summaryRow, "Stat_" .. title, x, 0, w, 120, hex("FFFFFF"), 9, 25)
				Theme.addStroke(card, border, 1.6)
				makeLabel(card, "StatTag", 16, 10, w - 32, 24, 22, INK_MUTED, F.Heading, title, Enum.TextXAlignment.Left, 26)
				makeLabel(card, "StatVal", 16, 38, w - 32, 36, 29, valCol, F.Heading, mainVal, Enum.TextXAlignment.Left, 26)
				makeLabel(card, "StatSub", 16, 80, w - 32, 28, 22, INK_DARK, F.SemiBold, subVal, Enum.TextXAlignment.Left, 26)
			end

			makeStatTile(
				0,
				340,
				"Total Transaksi",
				string.format("%d Transaksi", tonumber(rec.txCount) or 0),
				"Nilai Pokok " .. FormatUtil.formatRupiah(tonumber(rec.totalNominal) or 0),
				BLUE_NAV,
				BLUE_DARK
			)
			makeStatTile(
				356,
				340,
				"Pendapatan Jasa",
				"+" .. FormatUtil.formatRupiah(tonumber(rec.totalNetProfit) or 0),
				"Total Biaya Admin " .. FormatUtil.formatRupiah(tonumber(rec.totalAdminRevenue) or 0),
				EMERALD,
				EMERALD
			)
			local totalLoss = (tonumber(rec.wrongIdpelLoss) or 0) + (tonumber(rec.wrongChangeLoss) or 0)
			makeStatTile(
				712,
				340,
				"Selisih & Koreksi Kas",
				"-" .. FormatUtil.formatRupiah(totalLoss),
				string.format("Koreksi Nomor: %d transaksi", tonumber(rec.wrongIdpelCount) or 0),
				if totalLoss > 0 then hex("DC2626") else BORDER_MID,
				if totalLoss > 0 then hex("B91C1C") else INK_MUTED
			)

			local entries = if typeof(rec.entries) == "table" then rec.entries else {}
			if #entries == 0 then
				local emptyCard = makeFrame(ui.subScroll, "EmptyRekap", 0, 0, 1052, 74, hex("FFFFFF"), 9, 25)
				emptyCard.LayoutOrder = 2
				Theme.addStroke(emptyCard, BORDER_SOFT, 1.2)
				makeLabel(emptyCard, "EmptyRekapSub", 16, 0, 1020, 74, 23, INK_MUTED, F.SemiBold, "Belum ada transaksi pembayaran yang tercatat pada buku hari ini.", Enum.TextXAlignment.Center, 26)
			else
				for idx = #entries, math.max(1, #entries - 8), -1 do
					local e = entries[idx]
					if typeof(e) == "table" then
						local erow = makeFrame(ui.subScroll, "Entry_" .. tostring(idx), 0, 0, 1052, 52, hex("FFFFFF"), 7, 25)
						erow.LayoutOrder = 10 + (#entries - idx)
						Theme.addStroke(erow, BORDER_SOFT, 1.2)
						local prodDef = getProductById(tostring(e.productId or "pln_prepaid"))
						makeLabel(erow, "EntryNoMeta", 14, 0, 64, 52, 22, INK_MUTED, F.Mono, "#" .. tostring(idx), Enum.TextXAlignment.Left, 26)
						makeLabel(erow, "EntryProd", 82, 0, 232, 52, 23, BLUE_DARK, F.Heading, prodDef.shortLabel, Enum.TextXAlignment.Left, 26)
						makeLabel(erow, "EntryCust", 320, 0, 280, 52, 23, INK_DARK, F.SemiBold, sanitizeDiegeticText(tostring(e.customerName or "Warga")), Enum.TextXAlignment.Left, 26)
						makeLabel(erow, "EntryIdMeta", 608, 0, 234, 52, 23, INK_MUTED, F.Mono, FormatUtil.formatIdpelGrouped(tostring(e.idpel or "-")), Enum.TextXAlignment.Left, 26)
						makeLabel(erow, "EntryTot", 848, 0, 188, 52, 24, EMERALD_DARK, F.Heading, FormatUtil.formatRupiah(tonumber(e.totalTagihan or e.total) or 0), Enum.TextXAlignment.Right, 26)
					end
				end
			end
		elseif st.activeTab == "CETAK_ULANG" then
			ui.subTitleLbl.Text = "ARSIP STRUK PEMBAYARAN HARI INI"
			ui.subActionBtn.Text = "Cetak Terakhir"
			local rec = if typeof(syncData.dailyRecap) == "table" then syncData.dailyRecap else {}
			local entries = if typeof(rec.entries) == "table" then rec.entries else {}
			if #entries == 0 then
				local info = makeFrame(ui.subScroll, "KosongReprint", 0, 0, 1052, 84, hex("FFFFFF"), 9, 25)
				Theme.addStroke(info, BORDER_SOFT, 1.2)
				makeLabel(info, "TeksKosongSub", 16, 0, 1020, 84, 23, INK_MUTED, F.SemiBold, "Belum ada arsip struk pembayaran hari ini.", Enum.TextXAlignment.Center, 26)
			else
				for idx = #entries, math.max(1, #entries - 6), -1 do
					local e = entries[idx]
					if typeof(e) == "table" then
						local row = makeFrame(ui.subScroll, "Reprint_" .. tostring(idx), 0, 0, 1052, 76, hex("FFFFFF"), 9, 25)
						row.LayoutOrder = #entries - idx + 1
						Theme.addStroke(row, BORDER_SOFT, 1.4)
						local prodDef = getProductById(tostring(e.productId or "pln_prepaid"))
						Art.drawProductIcon(row, prodDef.id, 38, UDim2.fromOffset(30, 38), 26)
						makeLabel(
							row,
							"ReprintCust",
							62,
							8,
							726,
							30,
							25,
							INK_DARK,
							F.Heading,
							string.format("%s • %s", sanitizeDiegeticText(tostring(e.customerName or "Warga")), prodDef.name),
							Enum.TextXAlignment.Left,
							26
						)
						makeLabel(
							row,
							"ReprintMeta",
							62,
							40,
							726,
							26,
							22,
							INK_MUTED,
							F.Mono,
							string.format("Nomor: %s • Total %s", FormatUtil.formatIdpelGrouped(tostring(e.idpel or "-")), FormatUtil.formatRupiah(tonumber(e.totalTagihan or e.total) or 0)),
							Enum.TextXAlignment.Left,
							26
						)
						local rpBtn = makeFlatBtn(row, "BtnCetakUlang_" .. tostring(idx), 812, 13, 224, 50, BLUE_BTN, hex("FFFFFF"), "Cetak Ulang", 23, 8, BLUE_DARK, 26)
						rpBtn.Activated:Connect(function()
							Audio.play("sfx_ui_click")
							firePPOB({ action = "reprint_last", counterIndex = st.counterIndex, txId = e.txId })
							if callbacks.onRequestSpecialPrint then
								callbacks.onRequestSpecialPrint("reprint", e)
							end
						end)
					end
				end
			end
		end
	end

	-- =========================================================================
	-- REFRESH UTAMA SELURUH LAYAR MONITOR NUSAOS 11
	-- =========================================================================
	refreshAll = function()
		local cSync = getCounterSync()
		local pcState = tostring(cSync.pcState or "OFF")
		local printerOn = cSync.printerPowerOn == true
		local deposit = PPOBAppUI.getDepositBalance()
		local stLoket = ClientState.getState()
		local tired = (tonumber(syncData.tiredLevel) or tonumber(Players.LocalPlayer:GetAttribute("TiredLevel")) or 0) > 0
		local routerDown = ClientState.hasActiveDisruption("ROUTER_DOWN", st.counterIndex) or ClientState.hasActiveDisruption("ROUTER_DOWN", 1)
		local mcbDown = ClientState.hasActiveDisruption("MCB_JEGLEK", 1)
		local pcStalled = st.stalledFlag or ClientState.hasActiveDisruption("PC_STALLED", st.counterIndex)
		local printerJammed = ClientState.hasActiveDisruption("PRINTER_JAMMED", st.counterIndex)
		local pcLv = math.clamp(ClientState.getUpgradeLevel("pc_level"), 1, 5)
		local prLv = math.clamp(ClientState.getUpgradeLevel("printer_level"), 1, 5)

		if pcState ~= st.lastObservedPcState then
			if pcState == "OFF" or pcState == "BOOTING" then
				st.activeWindow = "NONE"
				st.startMenuOpen = false
			elseif pcState == "DESKTOP" then
				if st.activeWindow == "NUSABAYAR" then
					st.activeWindow = "NONE"
				end
			elseif pcState == "APP_LOGIN" or pcState == "APP_MAIN" then
				st.activeWindow = "NUSABAYAR"
				st.startMenuOpen = false
			end
			st.lastObservedPcState = pcState
		end

		local isOsRunning = (pcState == "DESKTOP" or pcState == "APP_LOGIN" or pcState == "APP_MAIN")
		ui.offScreen.Visible = (pcState == "OFF")
		ui.bootScreen.Visible = (pcState == "BOOTING")
		ui.taskbar.Visible = isOsRunning

		if not isOsRunning then
			ui.desktopScreen.Visible = false
			ui.browserWindow.Visible = false
			ui.utilWindow.Visible = false
			ui.startMenu.Visible = false
		else
			local showBrowser = (st.activeWindow == "NUSABAYAR") and (pcState == "APP_LOGIN" or pcState == "APP_MAIN")
			local showUtil = (st.activeWindow == "PRINTER_UTIL")
			ui.desktopScreen.Visible = not showBrowser
			ui.browserWindow.Visible = showBrowser
			ui.utilWindow.Visible = showUtil
			ui.startMenu.Visible = st.startMenuOpen
		end

		if pcState == "BOOTING" then
			local cfg = getPPOBConfig()
			local bSpec = if cfg and typeof(cfg.getBootSpec) == "function" then cfg.getBootSpec(pcLv) else nil
			local fb = BOOT_SPEC_FALLBACK[pcLv] or BOOT_SPEC_FALLBACK[1]
			local dur = tonumber(cSync.bootDurationSec) or (if bSpec then tonumber(bSpec.durationSec) else nil) or fb.dur
			ui.bootSpecLbl.Text = fb.spec
			ui.bootStepLbl.Text = fb.note
			if st.lastBootCounterState ~= ("BOOT_" .. tostring(st.counterIndex)) then
				st.lastBootCounterState = "BOOT_" .. tostring(st.counterIndex)
				if st.bootAnimTween then
					st.bootAnimTween:Cancel()
				end
				ui.bootFill.Size = UDim2.new(0.06, 0, 1, 0)
				local tw = TweenService:Create(ui.bootFill, TweenInfo.new(math.max(0.2, dur), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = UDim2.new(1, 0, 1, 0),
				})
				st.bootAnimTween = tw
				tw:Play()
			end
		else
			st.lastBootCounterState = pcState
		end

		if not isOsRunning then
			return
		end

		local rawClock = tostring(stLoket.dayTimeLabel or "09:00")
		local hhmm = string.match(rawClock, "%d%d:%d%d") or "09:00"
		ui.trayClockLbl.Text = hhmm .. " WIB"

		ui.trayDepLbl.Text = FormatUtil.formatRupiah(deposit)
		ui.trayDepLbl.TextColor3 = if deposit < 50000 then hex("FCA5A5") else GOLD_ACCENT
		ui.trayDepStroke.Color = if deposit < 50000 then hex("EF4444") else hex("CA8A04")

		local loketDisplay = if typeof(stLoket.loketName) == "string" and stLoket.loketName ~= ""
			then sanitizeDiegeticText(stLoket.loketName)
			else "Loket Kampung"
		ui.startLoketLbl.Text = loketDisplay
		ui.startSubLbl.Text = string.format("NusaPC • Level %d • NusaOS 11", pcLv)

		local nusaLoggedIn = (pcState == "APP_MAIN")
		local nusaOpenNow = ui.browserWindow.Visible
		ui.tbNusaBtn.BackgroundColor3 = if nusaOpenNow then TASKBAR_ACTIVE elseif nusaLoggedIn or pcState == "APP_LOGIN" then TASKBAR_PILL else hex("122633")
		ui.tbNusaIndicator.Visible = (nusaOpenNow or nusaLoggedIn or pcState == "APP_LOGIN")
		ui.tbNusaIndicator.BackgroundColor3 = if nusaOpenNow then hex("38BDF8") else hex("64748B")
		ui.tbNusaLbl.Text = if nusaLoggedIn then "NusaBayar (Aktif)" elseif pcState == "APP_LOGIN" then "NusaBayar (Masuk)" else "NusaBayar PPOB"

		ui.tbPrinterLbl.Text = if printerOn then "Printer Menyala" else "Printer Mati"
		ui.tbPrinterBtn.BackgroundColor3 = if printerOn then hex("103B2E") else hex("3B1C1E")

		if st.activeWindow == "PRINTER_UTIL" then
			ui.tbExtraBtn.Visible = true
			ui.tbExtraBtn.Text = "Utilitas Printer"
		else
			ui.tbExtraBtn.Visible = false
		end

		local sfxMuted = stLoket.settings and stLoket.settings.sfxMuted == true
		local trayKey = string.format("%s|%s|%s|%s", tostring(routerDown), tostring(sfxMuted), tostring(mcbDown), tostring(printerOn))
		if trayKey ~= st.lastTrayKey then
			st.lastTrayKey = trayKey
			clearChildren(ui.trayWifiHolder)
			Art.drawSystemIcon(ui.trayWifiHolder, "wifi", 22, UDim2.fromScale(0.5, 0.5), hex("E2E8F0"), { down = routerDown })
			clearChildren(ui.trayAudioHolder)
			Art.drawSystemIcon(ui.trayAudioHolder, "speaker", 20, UDim2.fromScale(0.5, 0.5), hex("E2E8F0"), { muted = sfxMuted })
			clearChildren(ui.trayBatteryHolder)
			Art.drawSystemIcon(ui.trayBatteryHolder, "battery", 22, UDim2.fromScale(0.5, 0.5), hex("E2E8F0"), { warn = mcbDown })
			clearChildren(ui.tbPrinterIconHolder)
			Art.drawSystemIcon(ui.tbPrinterIconHolder, "printer_mini", 20, UDim2.fromScale(0.5, 0.5), hex("E2E8F0"), { on = printerOn })
		end

		if ui.desktopScreen.Visible then
			ui.deskLoketNameLbl.Text = loketDisplay
			if stLoket.restMode == true then
				ui.loketOpenBtn.BackgroundColor3 = hex("1E293B")
				ui.loketOpenBtn.TextColor3 = hex("94A3B8")
				ui.loketCloseBtn.BackgroundColor3 = hex("C2410C")
				ui.loketCloseBtn.TextColor3 = hex("FFFFFF")
				ui.loketStatusSubLbl.Text = "Papan depan: Istirahat sementara"
			else
				ui.loketOpenBtn.BackgroundColor3 = EMERALD
				ui.loketOpenBtn.TextColor3 = hex("FFFFFF")
				ui.loketCloseBtn.BackgroundColor3 = hex("1E293B")
				ui.loketCloseBtn.TextColor3 = hex("94A3B8")
				ui.loketStatusSubLbl.Text = "Papan depan: Buka melayani warga"
			end

			ui.hwPcDot.BackgroundColor3 = if pcStalled then hex("EF4444") else hex("22C55E")
			ui.hwPcLbl.Text = if pcStalled
				then string.format("NusaPC • Level %d: Gangguan", pcLv)
				else string.format("NusaPC • Level %d: Normal", pcLv)
			ui.hwRouterDot.BackgroundColor3 = if routerDown then hex("EF4444") else hex("22C55E")
			ui.hwRouterLbl.Text = if routerDown then "Jaringan Wi-Fi: Terputus" else "Jaringan Wi-Fi: Terhubung"
			ui.hwPrinterDot.BackgroundColor3 = if printerJammed then hex("F59E0B") elseif printerOn then hex("22C55E") else hex("EF4444")
			ui.hwPrinterLbl.Text = if printerJammed then "Printer: Kertas Macet" elseif printerOn then "Printer: Menyala" else "Printer: Mati"
			ui.printerDeskBtn.Text = if printerOn then "Matikan" else "Nyalakan"
			ui.printerDeskBtn.BackgroundColor3 = if printerOn then hex("7F1D1D") else EMERALD

			local rec = if typeof(syncData.dailyRecap) == "table" then syncData.dailyRecap else {}
			ui.deskDepositLbl.Text = FormatUtil.formatRupiah(deposit)
			ui.deskDepositLbl.TextColor3 = if deposit < 50000 then hex("FCA5A5") else GOLD_ACCENT
			ui.deskProfitLbl.Text = "+" .. FormatUtil.formatRupiah(tonumber(rec.totalNetProfit) or 0)
			ui.deskTxCountLbl.Text = string.format("%d transaksi", tonumber(rec.txCount) or 0)
		end

		if ui.utilWindow.Visible then
			ui.printerUtilPane.Visible = true
			ui.utilTitleLbl.Text = "Pengaturan Perangkat Cetak"
			ui.utilPrinterTitle.Text = if printerJammed
				then "Printer Pita NusaPrint LX: Kertas Tersangkut"
				elseif printerOn then "Printer Pita NusaPrint LX: Menyala"
				else "Printer Pita NusaPrint LX: Mati"
			ui.utilPrinterTitle.TextColor3 = if printerJammed then hex("B45309") elseif printerOn then EMERALD_DARK else hex("B91C1C")
			ui.utilPrinterSpecsLbl.Text = string.format(
				"Perangkat      :  NusaPrint LX • Level %d\nStatus Daya    :  %s\nKondisi Kertas :  %s\nSambungan      :  Kabel USB Meja Kasir Terhubung",
				prLv,
				if printerOn then "Menyala (Siap Mencetak)" else "Mati",
				if printerJammed then "Kertas tersangkut pada jalur penarik" else "Kertas struk & pita karbon siap"
			)
			ui.utilPrinterToggleBtn.Text = if printerOn then "Matikan Daya Printer" else "Nyalakan Daya Printer"
			ui.utilPrinterToggleBtn.BackgroundColor3 = if printerOn then hex("991B1B") else EMERALD
		end

		if not ui.browserWindow.Visible then
			return
		end

		ui.loginScreen.Visible = (pcState == "APP_LOGIN")
		ui.mainWeb.Visible = (pcState == "APP_MAIN")

		if pcState == "APP_LOGIN" then
			ui.browserUrlLbl.Text = "https://agen.nusabayar.id/login"
			st.activeInputTarget = "CAPTCHA"
			ui.loginNumpadCaption.Text = "Papan Angka"
			ui.loginDepValLbl.Text = FormatUtil.formatRupiah(deposit)

			local cap = cSync.captcha
			local digitsTarget = if typeof(cap) == "table" and typeof(cap.digitsCount) == "number"
				then cap.digitsCount
				else (if tired then 5 else 4)
			renderCaptchaMatrix(cap)

			local slug = string.lower(string.gsub(tostring(stLoket.loketName or "harapan01"), "[^%w]", ""))
			if slug == "" then
				slug = "harapan01"
			end
			ui.userLbl.Text = string.sub("agen_" .. slug, 1, 16) .. "  •  ••••••••"

			local padded = st.captchaTyped .. string.rep("_", math.max(0, digitsTarget - #st.captchaTyped))
			ui.captchaInputLbl.Text = table.concat(string.split(padded, ""), " ")
			if st.localStatusBanner ~= "" and st.localStatusIsErr then
				ui.captchaStatusLbl.Text = st.localStatusBanner
				ui.captchaStatusLbl.TextColor3 = hex("B91C1C")
				ui.captchaInputStroke.Color = hex("DC2626")
			elseif tired then
				ui.captchaStatusLbl.Text = "Verifikasi tambahan aktif, ketik kode di atas"
				ui.captchaStatusLbl.TextColor3 = hex("B45309")
				ui.captchaInputStroke.Color = BLUE_NAV
			else
				ui.captchaStatusLbl.Text = "Masukkan kode keamanan di atas lalu klik Masuk"
				ui.captchaStatusLbl.TextColor3 = BLUE_DARK
				ui.captchaInputStroke.Color = BLUE_NAV
			end
			return
		end

		-- APP_MAIN (Portal Lebar Penuh 1110px)
		local urlPath = if st.recapPreviewOpen or st.activeTab == "LAPORAN"
			then "laporan-rekap"
			elseif st.activeTab == "KOLEKTIF" then "kolektif"
			elseif st.activeTab == "CETAK_ULANG" then "cetak-ulang"
			elseif st.activeTab == "ADMIN" then "pengaturan-admin"
			else "transaksi"
		ui.browserUrlLbl.Text = "https://agen.nusabayar.id/" .. urlPath

		ui.serverClockLbl.Text = hhmm .. " WIB"
		ui.depositValLbl.Text = FormatUtil.formatRupiah(deposit)
		ui.depositValLbl.TextColor3 = if deposit < 50000 then hex("FCA5A5") else GOLD_ACCENT

		local cust = st.currentCustomer
		local isFraud = cust ~= nil and (cust.archetypeId == "penipu_kasbon" or cust.isFraud == true or cust.fraudSuspected == true)

		if cust then
			local ord: any = cust.order
			local meta: any = (cust :: any).ppobMeta or (if typeof(ord) == "table" then ord.ppobMeta else nil)
			if typeof(meta) == "table" and typeof(meta.senderKtp) == "string" and meta.senderKtp ~= "" then
				ui.tfKtpInfoLbl.Text = string.format(
					"Identitas Pengirim: %s • KTP: %s\nPastikan bank tujuan, nomor rekening, dan nominal kirim telah sesuai.",
					sanitizeDiegeticText(cust.displayName),
					sanitizeDiegeticText(meta.senderKtp)
				)
			end
		end

		-- Kartu lirikan layar HP WargaChat (HANYA untuk pesanan HP aktif, tidak pernah untuk pelanggan meja!)
		local hasPhoneOrd = (activePhoneOrder ~= nil)
		if hasPhoneOrd then
			local ordId = tostring(activePhoneOrder.orderId or "")
			if ordId ~= "" and ordId ~= st.lastPhoneOrderId then
				st.lastPhoneOrderId = ordId
				st.phonePeekOpen = true
			end
		else
			st.lastPhoneOrderId = ""
		end

		for _, pair in ipairs({
			{ ui.tabTransaksiBtn, "TRANSAKSI" },
			{ ui.tabKolektifBtn, "KOLEKTIF" },
			{ ui.tabLaporanBtn, "LAPORAN" },
			{ ui.tabReprintBtn, "CETAK_ULANG" },
		}) do
			local b = pair[1] :: TextButton
			b.BackgroundColor3 = if st.activeTab == pair[2] and not st.recapPreviewOpen then BLUE_DARK else BLUE_NAV
		end
		ui.tabAdminBtn.BackgroundColor3 = if st.activeTab == "ADMIN" then hex("F59E0B") else GOLD_ACCENT

		local onTx = (st.activeTab == "TRANSAKSI" and not st.recapPreviewOpen)
		ui.txPage.Visible = onTx
		ui.subPage.Visible = not onTx

		if not onTx then
			rebuildSubPage()
		else
			local curProd = getProductById(st.selectedProductId)
			if #st.idpelTyped > 0 then
				ui.idFieldBtn.Text = FormatUtil.formatIdpelGrouped(st.idpelTyped)
				ui.idFieldBtn.Font = F.Mono
				ui.idFieldBtn.TextColor3 = INK_DARK
			else
				ui.idFieldBtn.Text = "Nomor Pelanggan / Rekening"
				ui.idFieldBtn.Font = F.SemiBold
				ui.idFieldBtn.TextColor3 = INK_MUTED
			end
			ui.idFieldBtn.BackgroundColor3 = if st.activeInputTarget == "IDPEL" then hex("EFF6FF") else hex("FFFFFF")
			ui.productDropLbl.Text = curProd.shortLabel

			if curProd.id ~= st.lastProdIconId then
				st.lastProdIconId = curProd.id
				clearChildren(ui.prodDropIconHolder)
				Art.drawProductIcon(ui.prodDropIconHolder, curProd.id, 30, UDim2.fromScale(0.5, 0.5), 25)
			end

			ui.txNumpadCaption.Text = if st.activeInputTarget == "TRANSFER_AMT" then "Nominal Kirim" else "Papan Angka"

			ui.rejectFraudBtn.Visible = isFraud
			ui.togglePhoneBtn.Visible = (not isFraud) and hasPhoneOrd
			if hasPhoneOrd then
				ui.togglePhoneLbl.Text = if st.phonePeekOpen then "Tutup HP" else "HP WargaChat"
				local pDef = getProductById(tostring(activePhoneOrder.productId or "pln_prepaid"))
				ui.phoneSenderLbl.Text = sanitizeDiegeticText(tostring(activePhoneOrder.senderName or activePhoneOrder.customerName or "Warga")) .. " • " .. pDef.shortLabel
				ui.phoneMsgLbl.Text = sanitizeDiegeticText(tostring(activePhoneOrder.requestText or activePhoneOrder.message or ("Tolong bayarkan " .. pDef.shortLabel)))
				ui.phoneIdLbl.Text = FormatUtil.formatIdpelGrouped(tostring(activePhoneOrder.idpel or ""))
				if pDef.id == "transfer_bank" then
					local bStr = sanitizeDiegeticText(tostring(activePhoneOrder.transferBank or activePhoneOrder.transferBankCode or "BKH"))
					local amt = FormatUtil.formatRupiah(tonumber(activePhoneOrder.nominalPokok) or 0)
					ui.phoneExtraLbl.Text = bStr .. " • " .. amt
				elseif pDef.id == "pln_prepaid" or pDef.id == "pulsa" or pDef.id == "topup_ewallet" then
					ui.phoneExtraLbl.Text = "Nominal pesan: " .. FormatUtil.formatRupiah(tonumber(activePhoneOrder.nominalPokok) or 0)
				else
					ui.phoneExtraLbl.Text = "Kirim foto struk seusai bayar"
				end
			end
			ui.phonePeek.Visible = hasPhoneOrd and st.phonePeekOpen and (not st.dropdownOpen) and (not st.transferModalOpen) and (not st.confirmPayOpen)

			ui.dropdownOverlay.Visible = st.dropdownOpen
			if st.dropdownOpen then
				for catId, btn in pairs(ui.catFilterButtons) do
					local isSel = (catId == st.selectedCategoryFilter)
					btn.BackgroundColor3 = if isSel then BLUE_NAV else hex("F1F5F9")
					btn.TextColor3 = if isSel then hex("FFFFFF") else INK_DARK
				end
				rebuildProductDropdownRows()
			end

			ui.transferOverlay.Visible = st.transferModalOpen
			if st.transferModalOpen then
				local banks = getBanks()
				local cities = getCities()
				local b = banks[((st.selectedBankIdx - 1) % #banks) + 1]
				local city = cities[((st.selectedCityIdx - 1) % #cities) + 1]
				ui.tfRekLbl.Text = "Rekening Tujuan: " .. (if #st.idpelTyped > 0 then FormatUtil.formatIdpelGrouped(st.idpelTyped) else "(isi pada kolom Nomor Pelanggan)")
				ui.cycleBankBtn.Text = "Bank Tujuan: " .. b.code
				ui.cycleCityBtn.Text = "Kota Tujuan: " .. sanitizeDiegeticText(city)
				ui.tfAmtBtn.Text = "Nominal Kirim: " .. FormatUtil.formatRupiah(tonumber(st.transferAmountDigits) or 0)
				ui.tfAmtBtn.BackgroundColor3 = if st.activeInputTarget == "TRANSFER_AMT" then hex("FEF9C3") else hex("FEFCE8")
			end

			local activeInq = cSync.activeInquiry
			local inqErr = cSync.inquiryError
			local wantedStatusIcon = "check"
			local statusIconCol = BLUE_DARK

			if typeof(inqErr) == "table" and tostring(inqErr.message or "") ~= "" then
				local errClean = sanitizeDiegeticText(tostring(inqErr.message))
				local errCode = tostring(inqErr.code or "")
				local isAmbiguous = errCode == "ERROR_AMBIGUOUS_DIGIT"
				local isFormatErr = string.sub(errCode, 1, 7) == "FORMAT_"
				if isAmbiguous then
					ui.inquiryCard.BackgroundColor3 = hex("FFFBEB")
					ui.inqStatusBanner.BackgroundColor3 = hex("FEF3C7")
					ui.inqStatusLbl.TextColor3 = hex("92400E")
					ui.inqStatusLbl.Text = errClean
					ui.inqNameStrip.BackgroundColor3 = hex("FFFFFF")
					ui.inqNameAccent.BackgroundColor3 = hex("D97706")
					ui.inqCustomerNameLbl.Text = "Angka di kertas coretan kurang jelas"
					ui.inqCustomerNameLbl.TextColor3 = hex("92400E")
					ui.inqDetailLeftLbl.Text = "Klik 'Lihat Berkas' lalu tombol 'Tanya Pelanggan'\nagar warga menyebutkan angka aslinya dengan jelas."
				elseif isFormatErr then
					ui.inquiryCard.BackgroundColor3 = hex("FFFBEB")
					ui.inqStatusBanner.BackgroundColor3 = hex("FEF3C7")
					ui.inqStatusLbl.TextColor3 = hex("92400E")
					ui.inqStatusLbl.Text = errClean
					ui.inqNameStrip.BackgroundColor3 = hex("FFFFFF")
					ui.inqNameAccent.BackgroundColor3 = hex("D97706")
					ui.inqCustomerNameLbl.Text = "Periksa Format Nomor Pelanggan"
					ui.inqCustomerNameLbl.TextColor3 = hex("92400E")
					ui.inqDetailLeftLbl.Text = "Cocokkan jumlah angka & layanan dengan kertas/kartu warga,\nlalu tekan OK kembali."
				else
					ui.inquiryCard.BackgroundColor3 = hex("FEF2F2")
					ui.inqStatusBanner.BackgroundColor3 = ROW_ERR
					ui.inqStatusLbl.TextColor3 = hex("991B1B")
					ui.inqStatusLbl.Text = errClean
					ui.inqNameStrip.BackgroundColor3 = hex("FFFFFF")
					ui.inqNameAccent.BackgroundColor3 = hex("DC2626")
					ui.inqCustomerNameLbl.Text = "Data nomor tujuan tidak ditemukan"
					ui.inqCustomerNameLbl.TextColor3 = hex("991B1B")
					ui.inqDetailLeftLbl.Text = "Periksa kembali nomor tujuan dan layanan yang dipilih,\nlalu tekan OK untuk mengecek ulang."
				end
				ui.finRow1Key.Text = "Potong Deposit"
				ui.finRow1Val.Text = "Rp0"
				ui.finRow2Key.Text = "Total Tagihan"
				ui.finRow2Val.Text = "Rp0"
				ui.finRow3Key.Text = "Biaya Jasa Agen"
				ui.finRow3Val.Text = "+Rp0"
				ui.grandTotalLbl.Text = "Total Tagihan\nRp0"
				ui.bayarBtn.Active = false
				ui.bayarBtn.BackgroundColor3 = hex("94A3B8")
				ui.bayarBtn.Text = "BAYAR"
				wantedStatusIcon = "cross"
				statusIconCol = if isAmbiguous or isFormatErr then hex("D97706") else hex("DC2626")
			elseif typeof(activeInq) == "table" then
				local stInq = tostring(activeInq.status or "INQUIRY_READY")
				local isPaid = (stInq == "SUKSES" or stInq == "PAID")
				local isProcessing = (stInq == "PROCESSING")
				local isWrongPaid = (stInq == "WRONG_TARGET_PAID")
				local isPhonePaid = isPaid and tostring(activeInq.source or "") == "phone"

				ui.inquiryCard.BackgroundColor3 = if isPaid then ROW_SUCCESS elseif isWrongPaid then ROW_ERR else ROW_WARN
				ui.inqStatusBanner.BackgroundColor3 = if isPaid then EMERALD elseif isWrongPaid then hex("DC2626") else hex("DBEAFE")
				ui.inqStatusLbl.TextColor3 = if isPaid or isWrongPaid then hex("FFFFFF") else BLUE_DARK
				ui.inqStatusLbl.Text = if isPhonePaid
					then "PEMBAYARAN BERHASIL: Cetak struk untuk pesanan WargaChat"
					elseif isPaid then "PEMBAYARAN BERHASIL: Bukti transaksi siap dicetak"
					elseif isProcessing then "Memproses pemotongan saldo deposit..."
					elseif isWrongPaid then "TRANSAKSI TERCATAT: Nomor tujuan bukan milik pemesan"
					else "Data Tagihan Pelanggan Ditemukan"

				wantedStatusIcon = if isPaid then "check" elseif isWrongPaid then "cross" else "alert"
				statusIconCol = if isPaid or isWrongPaid then hex("FFFFFF") else BLUE_DARK

				ui.inqNameStrip.BackgroundColor3 = if isPaid then hex("F0FDF4") elseif isWrongPaid then hex("FEF2F2") else hex("FFFBEB")
				ui.inqNameAccent.BackgroundColor3 = if isPaid then EMERALD elseif isWrongPaid then hex("DC2626") else hex("D97706")
				ui.inqCustomerNameLbl.Text = "PELANGGAN: " .. string.upper(sanitizeDiegeticText(tostring(activeInq.customerName or "WARGA")))
				ui.inqCustomerNameLbl.TextColor3 = INK_DARK

				local pokok = tonumber(activeInq.nominalPokok) or 0
				local bAdm = tonumber(activeInq.baseAdmin) or 0
				local lAdm = tonumber(activeInq.loketAdmin) or 0
				local tot = tonumber(activeInq.totalTagihan) or (pokok + lAdm)
				local depCut = tonumber(activeInq.depositCost) or (pokok + bAdm)
				local netProfit = math.max(0, lAdm - bAdm)

				local descLine = sanitizeDiegeticText(tostring(activeInq.description or ("Tagihan Pokok " .. FormatUtil.formatRupiah(pokok))))
				if typeof(activeInq.tokenCode) == "string" and activeInq.tokenCode ~= "" then
					descLine = "TOKEN: " .. activeInq.tokenCode .. " | " .. descLine
				end
				ui.inqDetailLeftLbl.Text = string.format(
					"%s\nNomor Tujuan: %s\n%s",
					sanitizeDiegeticText(tostring(activeInq.productName or curProd.name)),
					IdpelFormat.formatForDisplay(tostring(activeInq.productId or st.selectedProductId), tostring(activeInq.idpel or st.idpelTyped)),
					descLine
				)

				ui.finRow1Key.Text = "Potong Deposit"
				ui.finRow1Val.Text = FormatUtil.formatRupiah(depCut)
				ui.finRow1Val.TextColor3 = hex("B91C1C")
				ui.finRow2Key.Text = "Total Tagihan"
				ui.finRow2Val.Text = FormatUtil.formatRupiah(tot)
				ui.finRow2Val.TextColor3 = BLUE_DARK
				ui.finRow3Key.Text = "Biaya Jasa Agen"
				ui.finRow3Val.Text = "+" .. FormatUtil.formatRupiah(netProfit)
				ui.finRow3Val.TextColor3 = EMERALD

				ui.grandTotalLbl.Text = "Total Tagihan\n" .. FormatUtil.formatRupiah(tot)

				local canPay = not isPaid and not isProcessing and not isWrongPaid and deposit >= depCut
				ui.bayarBtn.Active = isPhonePaid or (not isPaid and not isProcessing and not isWrongPaid)
				ui.bayarBtn.BackgroundColor3 = if isPhonePaid
					then BLUE_DARK
					elseif isPaid then EMERALD
					elseif isProcessing then hex("94A3B8")
					elseif not canPay then hex("DC2626")
					else BLUE_BTN
				ui.bayarBtn.Text = if isPhonePaid
					then "CETAK STRUK"
					elseif isPaid then "LUNAS"
					elseif isProcessing then "PROSES..."
					elseif deposit < depCut then "SALDO KURANG"
					else "BAYAR"

				if st.confirmPayOpen then
					ui.cfBodyLbl.Text = string.format(
						"Nama Pelanggan  :  %s\nLayanan & Nomor :  %s (%s)\nPotong Deposit  :  %s\nTotal Tagihan   :  %s\nBiaya Jasa Agen :  %s\n\nTransaksi yang telah diproses tidak dapat dibatalkan.",
						sanitizeDiegeticText(tostring(activeInq.customerName or "-")),
						sanitizeDiegeticText(tostring(activeInq.productName or curProd.name)),
						FormatUtil.formatIdpelGrouped(tostring(activeInq.idpel or "-")),
						FormatUtil.formatRupiah(depCut),
						FormatUtil.formatRupiah(tot),
						FormatUtil.formatRupiah(netProfit)
					)
				end
			else
				ui.inquiryCard.BackgroundColor3 = hex("F8FAFC")
				ui.inqStatusBanner.BackgroundColor3 = if st.localStatusIsErr then ROW_ERR else hex("E0F2FE")
				ui.inqStatusLbl.TextColor3 = if st.localStatusIsErr then hex("991B1B") else BLUE_DARK
				ui.inqStatusLbl.Text = if st.localStatusBanner ~= ""
					then st.localStatusBanner
					else "Masukkan nomor pelanggan, pilih layanan, lalu klik OK"
				wantedStatusIcon = if st.localStatusIsErr then "alert" else "check"
				statusIconCol = if st.localStatusIsErr then hex("DC2626") else BLUE_NAV

				ui.inqNameStrip.BackgroundColor3 = hex("FFFFFF")
				ui.inqNameAccent.BackgroundColor3 = BORDER_MID
				ui.inqCustomerNameLbl.Text = "Belum ada data tagihan aktif"
				ui.inqCustomerNameLbl.TextColor3 = INK_MUTED
				ui.inqDetailLeftLbl.Text = "Pilih layanan pembayaran pada menu di atas.\nPastikan nomor tujuan sudah sesuai sebelum menekan OK."

				local rec = if typeof(syncData.dailyRecap) == "table" then syncData.dailyRecap else {}
				ui.finRow1Key.Text = "Saldo Deposit"
				ui.finRow1Val.Text = FormatUtil.formatRupiah(deposit)
				ui.finRow1Val.TextColor3 = BLUE_DARK
				ui.finRow2Key.Text = "Transaksi"
				ui.finRow2Val.Text = tostring(tonumber(rec.txCount) or 0) .. " tercatat"
				ui.finRow2Val.TextColor3 = INK_DARK
				ui.finRow3Key.Text = "Pendapatan Jasa"
				ui.finRow3Val.Text = "+" .. FormatUtil.formatRupiah(tonumber(rec.totalNetProfit) or 0)
				ui.finRow3Val.TextColor3 = EMERALD

				ui.grandTotalLbl.Text = "Total Tagihan\nRp0"
				ui.bayarBtn.Active = false
				ui.bayarBtn.BackgroundColor3 = hex("94A3B8")
				ui.bayarBtn.Text = "BAYAR"
				st.confirmPayOpen = false
			end

			local statusKey = wantedStatusIcon .. "_" .. statusIconCol:ToHex()
			if statusKey ~= st.lastStatusIconKind then
				st.lastStatusIconKind = statusKey
				clearChildren(ui.inqStatusIconHolder)
				Art.drawSystemIcon(ui.inqStatusIconHolder, wantedStatusIcon, 18, UDim2.fromScale(0.5, 0.5), statusIconCol)
			end

			ui.confirmScrim.Visible = st.confirmPayOpen
		end

		if pcStalled then
			ui.busyScrim.Visible = true
			ui.busyTitleLbl.Text = "Sistem Tidak Merespons"
			ui.busyTitleLbl.TextColor3 = hex("B91C1C")
			ui.busySubLbl.Text = "Layanan transaksi terhenti sementara. Tekan Pulihkan Sistem untuk menyambung ulang."
			ui.busyTrack.Visible = false
			ui.fixStalledBtn.Visible = true
			if st.lastBusyIconKind ~= "alert" then
				st.lastBusyIconKind = "alert"
				clearChildren(ui.busyIconHolder)
				Art.drawSystemIcon(ui.busyIconHolder, "alert", 36, UDim2.fromScale(0.5, 0.5), hex("DC2626"))
			end
		elseif not st.payAnimTween then
			ui.busyScrim.Visible = false
		end
	end

	-- =========================================================================
	-- AKSI INPUT, PAPAN ANGKA, & KONEKSI TOMBOL
	-- =========================================================================
	local function appendDigitToActiveField(d: string)
		Audio.play("sfx_numpad_beep")
		st.localStatusBanner = ""
		st.localStatusIsErr = false
		if st.activeInputTarget == "CAPTCHA" then
			local cSync = getCounterSync()
			local maxLen = if typeof(cSync.captcha) == "table" and typeof(cSync.captcha.digitsCount) == "number"
				then cSync.captcha.digitsCount
				else 6
			if d == "Clr" then
				st.captchaTyped = ""
			elseif d == "Del" then
				st.captchaTyped = string.sub(st.captchaTyped, 1, -2)
			elseif #st.captchaTyped < maxLen then
				st.captchaTyped ..= d
			end
		elseif st.activeInputTarget == "TRANSFER_AMT" then
			if d == "Clr" then
				st.transferAmountDigits = ""
			elseif d == "Del" then
				st.transferAmountDigits = string.sub(st.transferAmountDigits, 1, -2)
			elseif #st.transferAmountDigits < 8 then
				if not (#st.transferAmountDigits == 0 and d == "0") then
					st.transferAmountDigits ..= d
				end
			end
		else
			if d == "Clr" then
				st.idpelTyped = ""
				st.manualProductSelected = false
			elseif d == "Del" then
				st.idpelTyped = string.sub(st.idpelTyped, 1, -2)
				if st.idpelTyped == "" then
					st.manualProductSelected = false
				end
			elseif #st.idpelTyped < 16 then
				st.idpelTyped ..= d
			end
			-- Deteksi otomatis layanan dari prefix nomor ala portal PPOB asli (7 digit PDAM dibiarkan manual)
			if not st.manualProductSelected and #st.idpelTyped >= 4 then
				local detected = IdpelFormat.detectProductFromInput(st.idpelTyped, st.selectedProductId)
				if detected and detected ~= st.selectedProductId then
					st.selectedProductId = detected
				end
			end
		end
		refreshAll()
	end

	local function submitCaptchaNow()
		if #st.captchaTyped < 4 then
			st.localStatusBanner = "Masukkan seluruh digit kode keamanan terlebih dahulu"
			st.localStatusIsErr = true
			Audio.play("sfx_pc_lag")
			refreshAll()
			return
		end
		Audio.play("sfx_ui_click")
		local submitted = st.captchaTyped
		st.captchaTyped = ""
		firePPOB({ action = "verify_login", counterIndex = st.counterIndex, captchaInput = submitted })
	end

	local function submitInquiryNow()
		if #st.idpelTyped < 3 then
			st.localStatusBanner = "Nomornya kurang digit, ketik minimal 3 angka dulu ya"
			st.localStatusIsErr = true
			Audio.play("sfx_pc_lag")
			refreshAll()
			return
		end
		if st.selectedProductId == "transfer_bank" and not st.transferModalOpen then
			if (tonumber(st.transferAmountDigits) or 0) <= 0 then
				st.transferModalOpen = true
				st.activeInputTarget = "TRANSFER_AMT"
				refreshAll()
				return
			end
		end
		local banks = getBanks()
		local cities = getCities()
		local chosenBank = banks[((st.selectedBankIdx - 1) % #banks) + 1]
		local chosenCity = cities[((st.selectedCityIdx - 1) % #cities) + 1]
		st.transferModalOpen = false
		st.activeInputTarget = "IDPEL"
		st.localStatusBanner = "Mengecek data tagihan ke pusat layanan NusaBayar..."
		st.localStatusIsErr = false
		Audio.play("sfx_ui_click")
		firePPOB({
			action = "inquiry",
			counterIndex = st.counterIndex,
			productId = st.selectedProductId,
			idpel = st.idpelTyped,
			source = "auto",
			phoneOrderId = if activePhoneOrder then activePhoneOrder.orderId else nil,
			transferBankId = if st.selectedProductId == "transfer_bank" then chosenBank.id else nil,
			transferCity = if st.selectedProductId == "transfer_bank" then chosenCity else nil,
			transferBerita = if st.selectedProductId == "transfer_bank" then st.transferBeritaText else nil,
			transferAmount = if st.selectedProductId == "transfer_bank" then (tonumber(st.transferAmountDigits) or 0) else nil,
		})
		refreshAll()
	end

	local function playPaymentProgressBar(durationSec: number)
		if st.payAnimTween then
			st.payAnimTween:Cancel()
		end
		ui.busyScrim.Visible = true
		ui.fixStalledBtn.Visible = false
		ui.busyTrack.Visible = true
		ui.busyTitleLbl.Text = "Memproses Pembayaran..."
		ui.busyTitleLbl.TextColor3 = BLUE_DARK
		ui.busySubLbl.Text = "Memotong saldo deposit dan menerbitkan bukti bayar NusaBayar"
		if st.lastBusyIconKind ~= "globe" then
			st.lastBusyIconKind = "globe"
			clearChildren(ui.busyIconHolder)
			Art.drawSystemIcon(ui.busyIconHolder, "globe_mini", 34, UDim2.fromScale(0.5, 0.5), BLUE_NAV)
		end
		ui.busyFill.Size = UDim2.new(0.05, 0, 1, 0)
		local tw = TweenService:Create(ui.busyFill, TweenInfo.new(math.max(0.35, durationSec), Enum.EasingStyle.Linear), {
			Size = UDim2.new(1, 0, 1, 0),
		})
		st.payAnimTween = tw
		tw:Play()
		tw.Completed:Connect(function()
			if st.payAnimTween == tw then
				st.payAnimTween = nil
				refreshAll()
			end
		end)
	end

	local function triggerPowerAction()
		Audio.play("sfx_ui_click")
		if callbacks.onPhysicalPowerRequested then
			callbacks.onPhysicalPowerRequested()
		end
		firePPOB({ action = "power_pc", counterIndex = st.counterIndex })
	end

	ui.loginNumpadCaption = buildNumpadGrid(ui.loginNumpadCard, 23, appendDigitToActiveField, submitCaptchaNow, "MASUK")
	ui.txNumpadCaption = buildNumpadGrid(ui.txNumpadCard, 25, appendDigitToActiveField, function()
		if st.transferModalOpen and (tonumber(st.transferAmountDigits) or 0) < 10000 then
			st.localStatusBanner = "Nominal pengiriman minimal Rp10.000"
			st.localStatusIsErr = true
			st.transferModalOpen = false
			Audio.play("sfx_pc_lag")
			refreshAll()
			return
		end
		submitInquiryNow()
	end, "CEK / OK")

	-- Koneksi tombol Desktop, Taskbar, Start Menu, & Browser
	ui.powerOnBtn.Activated:Connect(triggerPowerAction)
	ui.turnOffPcBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.startMenuOpen = false
		st.activeWindow = "NONE"
		firePPOB({ action = "power_pc", counterIndex = st.counterIndex, turnOff = true })
		refreshAll()
	end)
	ui.startMenuBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.startMenuOpen = not st.startMenuOpen
		refreshAll()
	end)
	ui.tbNusaBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.startMenuOpen = false
		local pcState = tostring(getCounterSync().pcState or "OFF")
		if st.activeWindow == "NUSABAYAR" and (pcState == "APP_LOGIN" or pcState == "APP_MAIN") then
			st.activeWindow = "NONE"
			refreshAll()
		else
			openBrowserOnTab(nil)
		end
	end)
	ui.tbPrinterBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		firePPOB({ action = "toggle_printer", counterIndex = st.counterIndex })
	end)
	ui.tbExtraBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.activeWindow = "NONE"
		refreshAll()
	end)
	ui.printerDeskBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		firePPOB({ action = "toggle_printer", counterIndex = st.counterIndex })
	end)
	ui.loketOpenBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		if ClientState.getState().restMode == true then
			local toggleRemote = ((RemotesContract.ClientToServer :: any).RequestToggleLoketOpen :: string?) or "RequestToggleLoketOpen"
			ClientState.fireServer(toggleRemote, false)
		end
	end)
	ui.loketCloseBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		if ClientState.getState().restMode ~= true then
			local toggleRemote = ((RemotesContract.ClientToServer :: any).RequestToggleLoketOpen :: string?) or "RequestToggleLoketOpen"
			ClientState.fireServer(toggleRemote, true)
		end
	end)

	ui.iconPortalBtn.Activated:Connect(function() openBrowserOnTab("TRANSAKSI") end)
	ui.iconRecapBtn.Activated:Connect(function() openBrowserOnTab("LAPORAN") end)
	ui.iconAdminBtn.Activated:Connect(function() openBrowserOnTab("ADMIN") end)
	ui.iconKolektifBtn.Activated:Connect(function() openBrowserOnTab("KOLEKTIF") end)
	ui.iconPrinterUtilBtn.Activated:Connect(function() openUtilityWindow("PRINTER_UTIL") end)

	ui.startShortcutBtns.StartApp_NusaBayar.Activated:Connect(function() openBrowserOnTab("TRANSAKSI") end)
	ui.startShortcutBtns.StartApp_Rekap.Activated:Connect(function() openBrowserOnTab("LAPORAN") end)
	ui.startShortcutBtns.StartApp_Admin.Activated:Connect(function() openBrowserOnTab("ADMIN") end)
	ui.startShortcutBtns.StartApp_Kolektif.Activated:Connect(function() openBrowserOnTab("KOLEKTIF") end)
	ui.startShortcutBtns.StartApp_Printer.Activated:Connect(function() openUtilityWindow("PRINTER_UTIL") end)

	local function minimizeToDesktop()
		Audio.play("sfx_ui_click")
		st.activeWindow = "NONE"
		st.dropdownOpen = false
		st.confirmPayOpen = false
		refreshAll()
	end
	ui.winMinBtn.Activated:Connect(minimizeToDesktop)
	ui.winCloseBtn.Activated:Connect(minimizeToDesktop)
	ui.closeUtilBtn.Activated:Connect(minimizeToDesktop)
	ui.utilPrinterToggleBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		firePPOB({ action = "toggle_printer", counterIndex = st.counterIndex })
	end)
	ui.utilOpenRecapBtn.Activated:Connect(function() openBrowserOnTab("LAPORAN") end)

	ui.refreshCaptchaBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.captchaTyped = ""
		st.localStatusBanner = ""
		st.localStatusIsErr = false
		firePPOB({ action = "request_captcha", counterIndex = st.counterIndex })
	end)
	ui.verifyLoginBtn.Activated:Connect(submitCaptchaNow)

	ui.togglePhoneBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.phonePeekOpen = not st.phonePeekOpen
		refreshAll()
	end)
	ui.closePhonePeekBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.phonePeekOpen = false
		refreshAll()
	end)
	ui.rejectFraudBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		if callbacks.onRejectFraud then
			callbacks.onRejectFraud()
		end
	end)
	ui.fixStalledBtn.Activated:Connect(function()
		Audio.play("sfx_pc_lag")
		if callbacks.onFixStalled then
			callbacks.onFixStalled()
		end
	end)

	local function selectMainTab(tab: string)
		Audio.play("sfx_ui_click")
		st.activeTab = tab
		st.recapPreviewOpen = false
		st.dropdownOpen = false
		st.confirmPayOpen = false
		st.startMenuOpen = false
		refreshAll()
	end
	ui.tabTransaksiBtn.Activated:Connect(function() selectMainTab("TRANSAKSI") end)
	ui.tabKolektifBtn.Activated:Connect(function() selectMainTab("KOLEKTIF") end)
	ui.tabLaporanBtn.Activated:Connect(function() selectMainTab("LAPORAN") end)
	ui.tabReprintBtn.Activated:Connect(function() selectMainTab("CETAK_ULANG") end)
	ui.tabAdminBtn.Activated:Connect(function() selectMainTab("ADMIN") end)

	ui.idFieldBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.activeInputTarget = "IDPEL"
		st.dropdownOpen = false
		refreshAll()
	end)
	ui.productDropBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.dropdownOpen = not st.dropdownOpen
		if st.dropdownOpen then
			ui.productSearchBox.Text = ""
			st.selectedCategoryFilter = "Semua"
		end
		refreshAll()
	end)
	ui.closeDropBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.dropdownOpen = false
		refreshAll()
	end)
	for catId, btn in pairs(ui.catFilterButtons) do
		btn.Activated:Connect(function()
			Audio.play("sfx_ui_click")
			st.selectedCategoryFilter = catId
			refreshAll()
		end)
	end
	ui.productSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if st.dropdownOpen then
			rebuildProductDropdownRows()
		end
	end)

	ui.inquiryOkBtn.Activated:Connect(submitInquiryNow)
	ui.inquiryResetBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.idpelTyped = ""
		st.manualProductSelected = false
		st.transferAmountDigits = ""
		st.localStatusBanner = ""
		st.localStatusIsErr = false
		st.confirmPayOpen = false
		st.transferModalOpen = false
		st.activeInputTarget = "IDPEL"
		firePPOB({ action = "reset_inquiry", counterIndex = st.counterIndex })
		refreshAll()
	end)

	ui.cycleBankBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.selectedBankIdx = (st.selectedBankIdx % #getBanks()) + 1
		refreshAll()
	end)
	ui.cycleCityBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.selectedCityIdx = (st.selectedCityIdx % #getCities()) + 1
		refreshAll()
	end)
	ui.tfAmtBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.activeInputTarget = "TRANSFER_AMT"
		refreshAll()
	end)
	ui.tfCancelBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.transferModalOpen = false
		st.activeInputTarget = "IDPEL"
		refreshAll()
	end)
	ui.tfSubmitBtn.Activated:Connect(function()
		if (tonumber(st.transferAmountDigits) or 0) < 10000 then
			st.localStatusBanner = "Nominal pengiriman minimal Rp10.000"
			st.localStatusIsErr = true
			st.transferModalOpen = false
			Audio.play("sfx_pc_lag")
			refreshAll()
			return
		end
		submitInquiryNow()
	end)

	ui.previewRekapBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.recapPreviewOpen = true
		refreshAll()
	end)
	ui.cetakRekapBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		local cSync = getCounterSync()
		local modeRecap = if typeof(cSync.activeInquiry) == "table" and cSync.activeInquiry.kolektifItems ~= nil
			then "kolektif"
			else "daily"
		firePPOB({ action = "print_recap", counterIndex = st.counterIndex, mode = modeRecap })
		if callbacks.onRequestSpecialPrint then
			callbacks.onRequestSpecialPrint("recap", syncData.dailyRecap)
		end
	end)
	ui.subActionBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		if st.activeTab == "LAPORAN" or st.recapPreviewOpen then
			firePPOB({ action = "print_recap", counterIndex = st.counterIndex, mode = "daily" })
			if callbacks.onRequestSpecialPrint then
				callbacks.onRequestSpecialPrint("recap", syncData.dailyRecap)
			end
		elseif st.activeTab == "CETAK_ULANG" then
			firePPOB({ action = "reprint_last", counterIndex = st.counterIndex })
			if callbacks.onRequestSpecialPrint then
				callbacks.onRequestSpecialPrint("reprint", syncData.dailyRecap)
			end
		else
			st.activeTab = "TRANSAKSI"
			st.recapPreviewOpen = false
			refreshAll()
		end
	end)

	ui.bayarBtn.Activated:Connect(function()
		local cSync = getCounterSync()
		local inq = cSync.activeInquiry
		if typeof(inq) ~= "table" then
			return
		end
		local stInq = tostring(inq.status or "INQUIRY_READY")
		if (stInq == "SUKSES" or stInq == "PAID") and tostring(inq.source or "") == "phone" then
			Audio.play("sfx_ui_click")
			firePPOB({ action = "print_phone_receipt", counterIndex = st.counterIndex, phoneOrderId = inq.phoneOrderId })
			return
		end
		if stInq == "SUKSES" or stInq == "PAID" or stInq == "PROCESSING" or stInq == "WRONG_TARGET_PAID" then
			return
		end
		local depCut = tonumber(inq.depositCost) or ((tonumber(inq.nominalPokok) or 0) + (tonumber(inq.baseAdmin) or 0))
		if PPOBAppUI.getDepositBalance() < depCut then
			st.localStatusBanner = "Saldo deposit tidak mencukupi untuk transaksi ini."
			st.localStatusIsErr = true
			Audio.play("sfx_pc_lag")
			refreshAll()
			return
		end
		Audio.play("sfx_ui_click")
		st.confirmPayOpen = true
		refreshAll()
	end)

	ui.cfCancelBtn.Activated:Connect(function()
		Audio.play("sfx_ui_click")
		st.confirmPayOpen = false
		refreshAll()
	end)
	ui.cfPayNowBtn.Activated:Connect(function()
		local cSync = getCounterSync()
		local inq = cSync.activeInquiry
		st.confirmPayOpen = false
		Audio.play("sfx_pc_ding")
		playPaymentProgressBar(0.75)
		firePPOB({
			action = "pay",
			counterIndex = st.counterIndex,
			inquiryId = if typeof(inq) == "table" then inq.inquiryId else nil,
		})
	end)

	PPOBAppUI.onSyncChanged(function(snap)
		if typeof(snap.lastError) == "string" and snap.lastError ~= "" then
			local codeStr = snap.lastError
			st.localStatusBanner = sanitizeDiegeticText(ERROR_CODE_MESSAGES[codeStr] or codeStr)
			st.localStatusIsErr = true
		end
		refreshAll()
	end)

	local instance: AppInstance = {
		root = holder,
		setContext = function(cIdx: number, cust: ClientState.ClientCustomer?, isStalled: boolean, _isProcessing: boolean)
			local prevCust = st.currentCustomer
			local nextCustId = if cust then tostring(cust.id) else ""
			local switchedToDifferentCustomer = (nextCustId ~= "" and st.lastCustomerId ~= "" and nextCustId ~= st.lastCustomerId)
			local customerLeftCounter = (prevCust ~= nil and cust == nil)
			if nextCustId ~= "" then
				st.lastCustomerId = nextCustId
			elseif customerLeftCounter then
				st.lastCustomerId = ""
			end
			st.counterIndex = cIdx
			st.currentCustomer = cust
			st.stalledFlag = isStalled
			if switchedToDifferentCustomer or customerLeftCounter then
				st.idpelTyped = ""
				st.manualProductSelected = false
				st.transferAmountDigits = ""
				st.confirmPayOpen = false
				st.transferModalOpen = false
				st.dropdownOpen = false
				st.localStatusBanner = ""
				st.localStatusIsErr = false
				st.activeInputTarget = "IDPEL"
			end
			refreshAll()
		end,
		handleKeyInput = function(code: Enum.KeyCode): boolean
			local cSync = getCounterSync()
			local pcState = tostring(cSync.pcState or "OFF")
			if st.stalledFlag then
				if code == Enum.KeyCode.E or code == Enum.KeyCode.F or code == Enum.KeyCode.Return then
					if callbacks.onFixStalled then
						callbacks.onFixStalled()
					end
					return true
				end
				return false
			end
			if pcState == "OFF" then
				if code == Enum.KeyCode.Return or code == Enum.KeyCode.E then
					triggerPowerAction()
					return true
				end
				return false
			end
			if code == Enum.KeyCode.Escape then
				if st.startMenuOpen then
					st.startMenuOpen = false
					refreshAll()
					return true
				elseif st.dropdownOpen then
					st.dropdownOpen = false
					refreshAll()
					return true
				elseif st.confirmPayOpen then
					st.confirmPayOpen = false
					refreshAll()
					return true
				elseif st.transferModalOpen then
					st.transferModalOpen = false
					st.activeInputTarget = "IDPEL"
					refreshAll()
					return true
				elseif st.activeWindow == "PRINTER_UTIL" then
					st.activeWindow = "NONE"
					refreshAll()
					return true
				end
				return false
			end

			local d = KEY_DIGITS[code]
			if d and ui.browserWindow.Visible then
				appendDigitToActiveField(d)
				return true
			elseif (code == Enum.KeyCode.Backspace or code == Enum.KeyCode.Delete) and ui.browserWindow.Visible then
				appendDigitToActiveField("Del")
				return true
			elseif code == Enum.KeyCode.Return or code == Enum.KeyCode.KeypadEnter then
				if pcState == "DESKTOP" or not ui.browserWindow.Visible then
					openBrowserOnTab(nil)
					return true
				elseif pcState == "APP_LOGIN" then
					submitCaptchaNow()
					return true
				elseif pcState == "APP_MAIN" and st.activeTab == "TRANSAKSI" then
					if st.confirmPayOpen then
						local inq = cSync.activeInquiry
						st.confirmPayOpen = false
						playPaymentProgressBar(0.75)
						firePPOB({ action = "pay", counterIndex = st.counterIndex, inquiryId = if typeof(inq) == "table" then inq.inquiryId else nil })
					elseif
						typeof(cSync.activeInquiry) == "table"
						and (tostring(cSync.activeInquiry.status or "INQUIRY_READY") == "INQUIRY_READY" or tostring(cSync.activeInquiry.status) == "OK")
					then
						st.confirmPayOpen = true
						refreshAll()
					else
						submitInquiryNow()
					end
					return true
				end
			end
			return false
		end,
		getPowerState = function(): string
			return tostring(getCounterSync().pcState or "OFF")
		end,
		triggerPhysicalPower = triggerPowerAction,
		showProcessingBar = playPaymentProgressBar,
	}

	refreshAll()
	return instance
end

return PPOBAppUI
