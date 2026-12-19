-- tools/cerita_qa/uji_cerita_ketat_headless.luau
-- Suite uji cerita STRICT ZERO-TOLERANCE (berjalan < 1 detik di tools/bin/luau.exe, exit code != 0 bila ADA 1 kegagalan).
-- Menguji kode produksi verbatim (StoryConfig, DataTemplate, StoryService) + require live ManualBookConfig.luau:
--   1. Validasi graf ketat StoryConfig.validateGraph() + konten 11 misi (Bab 1-3) + ManualBookConfig + injeksi dummy Bab 4.
--   2. Simulasi penuh state machine StoryService dari pemain baru -> Prolog -> 11/11 misi -> 6 gelar & 7 kosmetik -> Cliffhanger RK-02.
--   3. Keamanan jarak/fuzzing/rate-limit/0 inflasi uang & reputasi + anti-farming cooldown.
--   4. Persistensi keluar-masuk server di 4 titik (tengah Bab 1, tengah Bab 2, tengah Bab 3, pasca-cliffhanger)
--      serta uji DataTemplate.reconcile pada pemain baru, veteran v2, pasca-Bab 1 lama, dan payload korup/malicious.
-- Dibangkitkan ulang via: python tools/cerita_qa/refresh_uji_cerita_headless.py

local _realRequire = require
local ManualBookConfig = _realRequire("../../src/shared/Config/ManualBookConfig")

-- ============================================================================
-- 1. HARNESS RUNTIME ROBLOX DETERMINISTIK (Vector3, Color3, task, os.clock, game)
-- ============================================================================
local simClock = 100.0
local origOs = os
local os = {
	clock = function(): number
		return simClock
	end,
	time = function(): number
		return origOs.time()
	end,
	date = origOs.date,
	difftime = origOs.difftime,
}

local function advanceClock(dt: number)
	simClock += dt
end

local Vec3MT: any = {}
Vec3MT.__index = function(self: any, k: string): any
	if k == "Magnitude" then
		return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
	elseif k == "Unit" then
		local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
		if m == 0 then
			return Vector3.new(0, 0, 0)
		end
		return Vector3.new(self.X / m, self.Y / m, self.Z / m)
	end
	return nil
end
Vec3MT.__sub = function(a: any, b: any): any
	return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
Vec3MT.__add = function(a: any, b: any): any
	return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end

Vector3 = {}
function Vector3.new(x: number?, y: number?, z: number?): any
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vec3MT)
end
Vector3.zero = Vector3.new(0, 0, 0)
Vector3.yAxis = Vector3.new(0, 1, 0)

Color3 = {
	fromRGB = function(r: number, g: number, b: number)
		return { R = r / 255, G = g / 255, B = b / 255 }
	end,
}

local task = {
	spawn = function(fn: any, ...: any)
		fn(...)
	end,
	defer = function(fn: any, ...: any)
		fn(...)
	end,
	wait = function(dt: number?)
		advanceClock(dt or 0.03)
		return dt or 0.03
	end,
}

local capturedWarnings: { string } = {}
local function warn(...: any)
	local bits = {}
	for i = 1, select("#", ...) do
		table.insert(bits, tostring(select(i, ...)))
	end
	table.insert(capturedWarnings, table.concat(bits, " "))
end

-- Node Instance tiruan untuk RemoteEvent, BindableFunction, Folder, Player, Character
local function makeNode(className: string, name: string): any
	local node: any = {
		ClassName = className,
		Name = name,
		Parent = nil,
		_children = {},
		_attrs = {},
		_serverListeners = {},
		_clientPackets = {},
		OnInvoke = nil,
	}
	function node:IsA(cls: string): boolean
		return self.ClassName == cls
			or (cls == "BasePart" and (self.ClassName == "Part" or self.ClassName == "BasePart"))
			or (cls == "Instance")
	end
	function node:FindFirstChild(childName: string): any
		for _, ch in ipairs(self._children) do
			if ch.Name == childName then
				return ch
			end
		end
		return nil
	end
	function node:FindFirstChildOfClass(cls: string): any
		for _, ch in ipairs(self._children) do
			if ch:IsA(cls) then
				return ch
			end
		end
		return nil
	end
	function node:SetAttribute(k: string, v: any)
		self._attrs[k] = v
	end
	function node:GetAttribute(k: string): any
		return self._attrs[k]
	end
	function node:Destroy()
		if self.Parent and self.Parent._children then
			for i, ch in ipairs(self.Parent._children) do
				if ch == self then
					table.remove(self.Parent._children, i)
					break
				end
			end
		end
		self.Parent = nil
	end
	node.OnServerEvent = {
		Connect = function(_self: any, fn: any)
			table.insert(node._serverListeners, fn)
			return { Disconnect = function() end }
		end,
	}
	function node:FireClient(pl: any, payload: any)
		table.insert(self._clientPackets, { player = pl, payload = payload })
	end
	function node:_fireServerForTest(pl: any, ...: any)
		for _, fn in ipairs(self._serverListeners) do
			fn(pl, ...)
		end
	end

	local mt = {
		__newindex = function(t: any, k: string, v: any)
			if k == "Parent" then
				local oldP = rawget(t, "Parent")
				if oldP and oldP._children then
					for i, ch in ipairs(oldP._children) do
						if ch == t then
							table.remove(oldP._children, i)
							break
						end
					end
				end
				rawset(t, "Parent", v)
				if v and v._children then
					table.insert(v._children, t)
				end
			else
				rawset(t, k, v)
			end
		end,
	}
	return setmetatable(node, mt)
end

local Instance = {
	new = function(cls: string): any
		return makeNode(cls, cls)
	end,
}

local fakePlayersList: { any } = {}
local fakeServices: { [string]: any } = {
	ReplicatedStorage = makeNode("ReplicatedStorage", "ReplicatedStorage"),
	ServerScriptService = makeNode("ServerScriptService", "ServerScriptService"),
	Workspace = makeNode("Workspace", "Workspace"),
	RunService = {
		IsStudio = function(): boolean
			return true
		end,
	},
	Players = {
		GetPlayers = function()
			return fakePlayersList
		end,
	},
}

local game = {
	GetService = function(_self: any, name: string): any
		return fakeServices[name]
	end,
}

local __MODS: { [string]: any } = {}
__MODS.Types = {}
__MODS.RemotesContract = {
	FolderName = "Remotes",
	ClientToServer = { RequestStoryAction = "RequestStoryAction" },
	ServerToClient = { StorySync = "StorySync" },
}

-- ============================================================================
-- 2. MODUL PRODUKSI VERBATIM (Denominations, PPOB, Upgrades, StoryConfig, DataTemplate)
-- ============================================================================
__MODS.DenominationsConfig = (function()
-- (embedded verbatim from src/shared/Config/DenominationsConfig.luau)
-- DenominationsConfig.luau
-- Daftar pecahan Rupiah, modal awal baki kembalian, aturan Permen Darurat,
-- dan 4 titik tukar uang kampung (Workspace.Map.ExchangePoints.<id>) bebas merek asli.

export type ExchangePointConfig = {
	id: string,
	displayName: string,
	attendantName: string,
	description: string,
	position: Vector3,
	radius: number,
	maxDistanceStuds: number,
	adminFee: number,
	fee: number,
	targetDenominations: { number },
	allowedReceive: { number },
	batchNotes: { [string]: number },
	defaultBatchValue: number,
	stockBatchesPerVisit: number,
	maxBatches: number,
	maxValuePerVisit: number,
	cooldownSec: number,
	minPlotExpand: number,
}

local DenominationsConfig = {
	-- Urut kecil ke besar
	Values = { 1000, 2000, 5000, 10000, 20000, 50000, 100000 },

	-- Label singkat di UI baki kasir
	Labels = {
		["1000"] = "1k",
		["2000"] = "2k",
		["5000"] = "5k",
		["10000"] = "10k",
		["20000"] = "20k",
		["50000"] = "50k",
		["100000"] = "100k",
	},

	-- Parameter Permen Darurat (saat sisa kembalian <= Rp2.000 & pecahan kecil di laci kurang)
	PermenFallback = {
		MaxShortfallRupiah = 2000,
		RupiahCoveredPerCandy = 500, -- Rp1.000 = 2 permen, Rp2.000 = 4 permen
		CostPerCandyRupiah = 250, -- biaya modal Rp250/butir dipotong dari komisi kasir
	},

	-- Modal kembalian awal (total nilai Rp160.000)
	StarterFloat = {
		["1000"] = 10,
		["2000"] = 10,
		["5000"] = 8,
		["10000"] = 5,
		["20000"] = 2,
		["50000"] = 0,
		["100000"] = 0,
	},

	-- Kapasitas dasar jumlah lembar per pecahan sebelum upgrade drawer_level
	BaseMaxPerDenom = {
		["1000"] = 40,
		["2000"] = 40,
		["5000"] = 32,
		["10000"] = 24,
		["20000"] = 18,
		["50000"] = 16,
		["100000"] = 16,
	},

	-- Radius interaksi & validasi server maksimum terhadap Workspace.Map.ExchangePoints[pointId]
	ValidationRadiusStuds = 22,

	ExchangePointOrder = {
		"tukang_parkir",
		"minimarket_lokal",
		"spbu_umum",
		"pos_bank_lokal",
	},

	-- 4 Titik Tukar Uang Kampung sesuai koordinat Stage 0 (02_exchange_and_quest_npcs.luau)
	ExchangePoints = {
		tukang_parkir = {
			id = "tukang_parkir",
			displayName = "Tukang Parkir Alun-Alun",
			attendantName = "Bang Joni",
			description = "Dekat bundaran & halte! Bebas biaya admin, khusus receh 1k–5k.",
			position = Vector3.new(42.7, 3.28, 32.6),
			radius = 22,
			maxDistanceStuds = 22,
			adminFee = 0,
			fee = 0,
			targetDenominations = { 1000, 2000, 5000 },
			allowedReceive = { 1000, 2000, 5000 },
			batchNotes = {
				["1000"] = 10, -- Rp10.000 / batch
				["2000"] = 5, -- Rp10.000 / batch
				["5000"] = 2, -- Rp10.000 / batch
			},
			defaultBatchValue = 10000,
			stockBatchesPerVisit = 5,
			maxBatches = 5,
			maxValuePerVisit = 50000,
			cooldownSec = 2.0,
			minPlotExpand = 0,
		},

		minimarket_lokal = {
			id = "minimarket_lokal",
			displayName = "Minimarket Warga",
			attendantName = "Mbak Sinta",
			description = "Deret ruko tenggara bundaran. Praktis pecah Rp50k/Rp100k ke 5k–20k.",
			position = Vector3.new(57.6, 3.32, -13.2),
			radius = 22,
			maxDistanceStuds = 22,
			adminFee = 500,
			fee = 500,
			targetDenominations = { 5000, 10000, 20000 },
			allowedReceive = { 5000, 10000, 20000 },
			batchNotes = {
				["5000"] = 4, -- Rp20.000 / batch
				["10000"] = 2, -- Rp20.000 / batch
				["20000"] = 1, -- Rp20.000 / batch
			},
			defaultBatchValue = 20000,
			stockBatchesPerVisit = 8,
			maxBatches = 8,
			maxValuePerVisit = 200000,
			cooldownSec = 1.5,
			minPlotExpand = 0,
		},

		spbu_umum = {
			id = "spbu_umum",
			displayName = "Pos BBM Umum",
			attendantName = "Mas Hendra",
			description = "Jalan raya utara. Stok uang pecahan menengah-besar selalu melimpah.",
			position = Vector3.new(31.4, 3.84, -116.0),
			radius = 22,
			maxDistanceStuds = 22,
			adminFee = 1000,
			fee = 1000,
			targetDenominations = { 5000, 10000, 20000, 50000 },
			allowedReceive = { 5000, 10000, 20000, 50000 },
			batchNotes = {
				["5000"] = 10, -- Rp50.000 / batch
				["10000"] = 5, -- Rp50.000 / batch
				["20000"] = 2, -- Rp40.000 / batch
				["50000"] = 1, -- Rp50.000 / batch
			},
			defaultBatchValue = 50000,
			stockBatchesPerVisit = 10,
			maxBatches = 10,
			maxValuePerVisit = 500000,
			cooldownSec = 1.5,
			minPlotExpand = 0,
		},

		pos_bank_lokal = {
			id = "pos_bank_lokal",
			displayName = "Bank Kampung Harapan",
			attendantName = "Mas Bima",
			description = "Loket tukar resmi bank kampung! Pecahan lengkap 1k–50k tanpa biaya admin.",
			position = Vector3.new(52.0, 2.85, 76.0),
			radius = 22,
			maxDistanceStuds = 22,
			adminFee = 0,
			fee = 0,
			targetDenominations = { 1000, 2000, 5000, 10000, 20000, 50000 },
			allowedReceive = { 1000, 2000, 5000, 10000, 20000, 50000 },
			batchNotes = {
				["1000"] = 20, -- Rp20.000 / batch
				["2000"] = 10, -- Rp20.000 / batch
				["5000"] = 10, -- Rp50.000 / batch
				["10000"] = 5, -- Rp50.000 / batch
				["20000"] = 5, -- Rp100.000 / batch
				["50000"] = 2, -- Rp100.000 / batch
			},
			defaultBatchValue = 50000,
			stockBatchesPerVisit = 15,
			maxBatches = 15,
			maxValuePerVisit = 1500000,
			cooldownSec = 1.0,
			minPlotExpand = 0,
		},
	} :: { [string]: ExchangePointConfig },
}

return DenominationsConfig
end)()

__MODS.PPOBConfig = (function()
-- (embedded verbatim from src/shared/Config/PPOBConfig.luau)
-- PPOBConfig.luau
-- Konfigurasi terpusat portal web fiktif "NusaBayar PPOB" (Fase 3).
-- Bebas merek/logo nyata: bank fiktif kampung, 11+ produk PPOB, booting per pc_level,
-- kurva adil biaya admin, captcha angka piksel 5x7, risiko salah IDPEL/kembalian, kolektif RT, & setor deposit.

export type FictionalBank = {
	id: string,
	code: string,
	name: string,
	shortName: string,
}

export type BootSpec = {
	level: number,
	durationSec: number,
	specLabel: string,
	biosNote: string,
}

export type ProductConfig = {
	id: string,
	displayName: string,
	shortLabel: string,
	category: string,
	searchKeywords: string,
	baseAdmin: number, -- biaya admin pusat/bank yang memotong saldo deposit
	defaultAdmin: number, -- biaya admin bawaan ke pelanggan (kelipatan Rp1.000)
	minAdmin: number,
	maxAdmin: number,
	cheapMax: number, -- <= cheapMax => Murah
	fairMax: number, -- <= fairMax => Wajar
	priceyMax: number, -- <= priceyMax => Agak Mahal; > priceyMax => Kemahalan
	idpelLength: number,
	idpelPrefix: string,
	unitLabel: string,
	decoyAmounts: { number },
	requiresTransferForm: boolean?,
	isCollective: boolean?,
	legacyServiceId: string?,
}

export type AdminTierId = "murah" | "wajar" | "agak_mahal" | "kemahalan"

export type AdminTierEval = {
	tier: AdminTierId,
	label: string,
	colorKey: string,
	margin: number,
	baseAdmin: number,
	loketAdmin: number,
	complainChance: number,
	walkoutChance: number,
	repPenalty: number,
	tipMult: number,
}

export type KolektifMember = {
	idpel: string,
	customerName: string,
	productId: string,
	period: string,
	nominalPokok: number,
}

export type KolektifGroup = {
	id: string,
	name: string,
	collectorName: string,
	rtLabel: string,
	items: { KolektifMember },
}

local PPOBConfig = {}

PPOBConfig.AppBrand = {
	Name = "NusaBayar PPOB",
	ShortName = "NusaBayar",
	Tagline = "Portal Loket Pembayaran Online Warga",
	DefaultUsername = "agen_harapan01",
	MaskedPassword = "••••••••",
	Version = "v3.2 Web",
}

PPOBConfig.InitialDepositBalance = 250000 -- Rp250.000 saldo deposit awal pemain
PPOBConfig.AdminFeeStep = 1000
PPOBConfig.TransferBeritaMaxLen = 18

PPOBConfig.FictionalBanks = {
	{
		id = "BKH",
		code = "011",
		name = "Bank Kampung Harapan",
		shortName = "BKH",
	},
	{
		id = "BNU",
		code = "022",
		name = "Bank Nusantara",
		shortName = "BNU",
	},
	{
		id = "BWS",
		code = "033",
		name = "Bank Warga Sejahtera",
		shortName = "BWS",
	},
	{
		id = "BSM",
		code = "044",
		name = "Bank Sawah Makmur",
		shortName = "BSM",
	},
} :: { FictionalBank }

PPOBConfig.RecipientCities = {
	"Kota Harapan",
	"Kab. Sukamaju",
	"Kota Tasikmalaya",
	"Kab. Garut",
	"Kota Bandung",
	"Kab. Ciamis",
	"Kota Cirebon",
	"Kab. Banyumas",
}

PPOBConfig.BootDurationByPCLevel = {
	[1] = {
		level = 1,
		durationSec = 3.2,
		specLabel = "PC Level 1 - Komputer Rakitan",
		biosNote = "Menyiapkan layar kerja...",
	},
	[2] = {
		level = 2,
		durationSec = 2.4,
		specLabel = "PC Level 2 - Komputer Tambahan Memori",
		biosNote = "Menghubungkan perangkat loket...",
	},
	[3] = {
		level = 3,
		durationSec = 1.7,
		specLabel = "PC Level 3 - Komputer Kantor",
		biosNote = "Membuka meja kerja...",
	},
	[4] = {
		level = 4,
		durationSec = 1.1,
		specLabel = "PC Level 4 - Komputer Layar Ganda",
		biosNote = "Menyalakan layar kasir...",
	},
	[5] = {
		level = 5,
		durationSec = 0.6,
		specLabel = "PC Level 5 - Komputer Kasir Utama",
		biosNote = "Siap digunakan...",
	},
} :: { [number]: BootSpec }

-- Durasi progress bar hijau "Proses Pembayaran" (cepat & responsif mengikuti pc_level)
PPOBConfig.PayProgressByPCLevel = {
	[1] = 1.35,
	[2] = 1.05,
	[3] = 0.80,
	[4] = 0.60,
	[5] = 0.45,
} :: { [number]: number }

PPOBConfig.Captcha = {
	NormalDigits = 4,
	TiredDigits = 5,
	Width = 5,
	Height = 7,
	NormalNoiseDensity = 0.14,
	TiredNoiseDensity = 0.28,
	NormalJitterDeg = 5,
	TiredJitterDeg = 14,
	ExpirySec = 300,
	PixelFont5x7 = {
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
	} :: { [string]: { string } },
}

PPOBConfig.ProductOrder = {
	"pln_prepaid",
	"pln_postpaid",
	"pdam_kota",
	"pdam_kab",
	"bpjs",
	"wifi",
	"pulsa",
	"transfer_bank",
	"kolektif",
	"cicilan",
	"pbb",
	"topup_ewallet",
}

PPOBConfig.Products = {
	pln_prepaid = {
		id = "pln_prepaid",
		displayName = "PLN Prabayar / Token Listrik",
		shortLabel = "TOKEN PLN",
		category = "Listrik",
		searchKeywords = "pln prabayar token listrik meteran pulsa listrik",
		baseAdmin = 1500,
		defaultAdmin = 4000,
		minAdmin = 2000,
		maxAdmin = 9000,
		cheapMax = 3000,
		fairMax = 5000,
		priceyMax = 6500,
		idpelLength = 11,
		idpelPrefix = "321",
		unitLabel = "Token",
		decoyAmounts = { 20000, 50000, 100000 },
		legacyServiceId = "token_listrik",
	},
	pln_postpaid = {
		id = "pln_postpaid",
		displayName = "PLN Pascabayar / Tagihan Listrik",
		shortLabel = "TAGIHAN PLN",
		category = "Listrik",
		searchKeywords = "pln pascabayar tagihan listrik bulanan rekening listrik",
		baseAdmin = 2000,
		defaultAdmin = 5000,
		minAdmin = 2000,
		maxAdmin = 10000,
		cheapMax = 3500,
		fairMax = 5500,
		priceyMax = 7500,
		idpelLength = 12,
		idpelPrefix = "521",
		unitLabel = "Bulan",
		decoyAmounts = { 48000, 65000, 85000, 112000 },
		legacyServiceId = "tagihan_pln",
	},
	pdam_kota = {
		id = "pdam_kota",
		displayName = "PDAM Kota",
		shortLabel = "PDAM KOTA",
		category = "Air (PDAM)",
		searchKeywords = "pdam kota air bersih ledeng pam",
		baseAdmin = 2000,
		defaultAdmin = 5000,
		minAdmin = 2000,
		maxAdmin = 10000,
		cheapMax = 3500,
		fairMax = 5500,
		priceyMax = 7500,
		idpelLength = 10,
		idpelPrefix = "770",
		unitLabel = "Bulan",
		decoyAmounts = { 38000, 55000, 72000, 95000 },
		legacyServiceId = "pdam",
	},
	pdam_kab = {
		id = "pdam_kab",
		displayName = "PDAM Kabupaten",
		shortLabel = "PDAM KAB",
		category = "Air (PDAM)",
		searchKeywords = "pdam kabupaten desa air bersih ledeng",
		baseAdmin = 2000,
		defaultAdmin = 5000,
		minAdmin = 2000,
		maxAdmin = 10000,
		cheapMax = 3500,
		fairMax = 5500,
		priceyMax = 7500,
		idpelLength = 10,
		idpelPrefix = "771",
		unitLabel = "Bulan",
		decoyAmounts = { 32000, 46000, 64000, 82000 },
		legacyServiceId = "pdam_kab",
	},
	bpjs = {
		id = "bpjs",
		displayName = "BPJS Kesehatan",
		shortLabel = "BPJS",
		category = "Asuransi",
		searchKeywords = "bpjs kesehatan asuransi iuran warga",
		baseAdmin = 2500,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4000,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 13,
		idpelPrefix = "000",
		unitLabel = "Bulan",
		decoyAmounts = { 35000, 50000, 70000, 100000 },
		legacyServiceId = "bpjs",
	},
	wifi = {
		id = "wifi",
		displayName = "Internet & WiFi Rumah",
		shortLabel = "WIFI",
		category = "Internet & TV",
		searchKeywords = "wifi internet rumah fiber broadband tagihan net",
		baseAdmin = 2500,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4000,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 12,
		idpelPrefix = "122",
		unitLabel = "Bulan",
		decoyAmounts = { 95000, 125000, 150000 },
		legacyServiceId = "wifi",
	},
	pulsa = {
		id = "pulsa",
		displayName = "Pulsa & Paket Data",
		shortLabel = "PULSA",
		category = "Pulsa & Data",
		searchKeywords = "pulsa paket data kuota hp seluler",
		baseAdmin = 1000,
		defaultAdmin = 3000,
		minAdmin = 1000,
		maxAdmin = 8000,
		cheapMax = 2000,
		fairMax = 4000,
		priceyMax = 5500,
		idpelLength = 12,
		idpelPrefix = "081",
		unitLabel = "Paket",
		decoyAmounts = { 10000, 20000, 25000, 50000 },
		legacyServiceId = "pulsa",
	},
	transfer_bank = {
		id = "transfer_bank",
		displayName = "Transfer Bank",
		shortLabel = "TRANSFER",
		category = "Finance & Transfer",
		searchKeywords = "transfer bank kirim uang rekening bkh bnu bws bsm",
		baseAdmin = 6500,
		defaultAdmin = 10000,
		minAdmin = 7000,
		maxAdmin = 25000,
		cheapMax = 9000,
		fairMax = 14000,
		priceyMax = 18000,
		idpelLength = 10,
		idpelPrefix = "880",
		unitLabel = "Transfer",
		decoyAmounts = { 50000, 100000, 150000 },
		requiresTransferForm = true,
		legacyServiceId = "transfer_bank",
	},
	kolektif = {
		id = "kolektif",
		displayName = "Pelunasan Kolektif Warga/RT",
		shortLabel = "KOLEKTIF",
		category = "Kolektif",
		searchKeywords = "kolektif rt pengepul kelompok rekap warga",
		baseAdmin = 3000,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4500,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 12,
		idpelPrefix = "532",
		unitLabel = "Tagihan",
		decoyAmounts = { 35000, 48000, 62000 },
		isCollective = true,
		legacyServiceId = "kolektif",
	},
	cicilan = {
		id = "cicilan",
		displayName = "Cicilan Finance",
		shortLabel = "CICILAN",
		category = "Finance & Transfer",
		searchKeywords = "cicilan finance kredit motor angsuran multifinance",
		baseAdmin = 2500,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4000,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 12,
		idpelPrefix = "440",
		unitLabel = "Angsuran",
		decoyAmounts = { 75000, 105000, 135000 },
		legacyServiceId = "cicilan",
	},
	pbb = {
		id = "pbb",
		displayName = "PBB Kabupaten",
		shortLabel = "PBB",
		category = "Pajak Daerah",
		searchKeywords = "pbb pajak bumi bangunan kabupaten daerah",
		baseAdmin = 2500,
		defaultAdmin = 6000,
		minAdmin = 3000,
		maxAdmin = 12000,
		cheapMax = 4000,
		fairMax = 6500,
		priceyMax = 8500,
		idpelLength = 14,
		idpelPrefix = "320",
		unitLabel = "SPPT",
		decoyAmounts = { 45000, 65000, 90000 },
		legacyServiceId = "pbb",
	},
	topup_ewallet = {
		id = "topup_ewallet",
		displayName = "Top-Up Dompet Digital",
		shortLabel = "DOMPET",
		category = "Dompet Digital",
		searchKeywords = "topup dompet digital ewallet e-wallet saldo",
		baseAdmin = 1500,
		defaultAdmin = 4000,
		minAdmin = 2000,
		maxAdmin = 9000,
		cheapMax = 3000,
		fairMax = 5000,
		priceyMax = 6500,
		idpelLength = 12,
		idpelPrefix = "089",
		unitLabel = "Top-Up",
		decoyAmounts = { 20000, 30000, 50000, 100000 },
		legacyServiceId = "topup_ewallet",
	},
} :: { [string]: ProductConfig }

-- Peta alias ID layanan lama (M1/M2) -> ID produk kanonis NusaBayar PPOB
PPOBConfig.ProductAliases = {
	token_listrik = "pln_prepaid",
	pln_token = "pln_prepaid",
	pln_prepaid = "pln_prepaid",
	tagihan_pln = "pln_postpaid",
	pln_postpaid = "pln_postpaid",
	pdam = "pdam_kota",
	pdam_kota = "pdam_kota",
	pdam_kab = "pdam_kab",
	bpjs = "bpjs",
	wifi = "wifi",
	pulsa = "pulsa",
	transfer_bank = "transfer_bank",
	paket_cod = "transfer_bank",
	kolektif = "kolektif",
	cicilan = "cicilan",
	pbb = "pbb",
	topup_ewallet = "topup_ewallet",
	ewallet = "topup_ewallet",
} :: { [string]: string }

-- Kurva reaksi pelanggan terhadap biaya admin loket
PPOBConfig.AdminReaction = {
	MurahTipMult = 1.15,
	WajarTipMult = 1.0,
	AgakMahalComplainChance = 0.25,
	AgakMahalTipMult = 0.0,
	KemahalanWalkoutChance = 0.55,
	KemahalanRepPenalty = 1,
	KemahalanTipMult = 0.0,
	ComplainLines = {
		"Biaya adminnya agak mahal nih, lain kali turunin dikit ya...",
		"Waduh adminnya lumayan juga ya, ya sudah deh buru-buru.",
	},
	WalkoutLines = {
		"Wah biaya adminnya kemahalan banget! Mending bayar di sebelah aja deh!",
		"Astaga admin setinggi itu?! Batal aja ah, cari loket lain!",
	},
}

-- Bobot adil salah ketik IDPEL / salah produk (Item 11)
PPOBConfig.WrongIdpel = {
	NotFoundChance = 0.45, -- ~45% ERROR_NOT_FOUND (Rp0 rugi)
	WrongTargetChance = 0.55, -- ~55% WRONG_TARGET (Nama Pelanggan warga lain tampil jelas)
	WrongPaidPatiencePenalty = 12,
	RejectLines = {
		"Lho Mas/Mbak, kok struknya nama orang lain?! Nomor saya kan beda!",
		"Eh sebentar, itu bukan nama saya! Nomornya salah ketik tuh!",
	},
	DecoyCustomerNames = {
		"H. Ahmad Sudirman",
		"Ibu Komariah",
		"Bpk. Tatang Sutarman",
		"Siti Rahmawati",
		"Dede Kurniawan",
		"Hj. Aminah",
		"Bpk. Yayan Mulyana",
		"Neneng Rosita",
		"Bpk. Asep Saepudin",
		"Ibu Yuyun Wahyuni",
		"Kang Ujang Hidayat",
		"Ibu Lilis Suryani",
		"Bpk. Cecep Supriatna",
		"Mbak Ratih Permata",
		"Bpk. Hendri Gunawan",
		"Ibu Nani Kurniati",
		"Mas Agus Pratama",
		"Ibu Kokom Komalasari",
		"Bpk. Dedi Iskandar",
		"Teh Rina Marlina",
		"Bpk. Wawan Setiawan",
		"Ibu Tuti Alawiyah",
		"Mas Fajar Nugroho",
		"Ibu Rohayati",
	},
}

-- Bobot adil kembalian salah kasih (Item 12)
PPOBConfig.ChangeFairness = {
	OverchangeHonestChance = 0.60, -- ~60% jujur mengembalikan selisih lebih
	OverchangeKeepChance = 0.40, -- ~40% aji mumpung bawa pergi
	UnderchangeSmallMax = 2000,
	UnderchangeSmallChillChance = 0.35, -- <=Rp2rb cuek
	UnderchangeSmallAnnoyedChance = 0.35, -- <=Rp2rb kesal (-2..-4 Rep)
	UnderchangeSmallDemandChance = 0.30, -- <=Rp2rb menagih di tempat
	UnderchangeMidMax = 5000,
	UnderchangeMidAnnoyedChance = 0.45, -- Rp2.001..Rp5.000 kesal
	UnderchangeMidDemandChance = 0.55, -- Rp2.001..Rp5.000 menagih di tempat
	UnderchangeForceDemandAbove = 5000, -- >Rp5.000 100% menagih di tempat
	AnnoyedRepLossSmall = 2,
	AnnoyedRepLossMid = 3,
	AnnoyedRepLossHigh = 4,
}

-- Parameter setor deposit Bank Kampung Harapan (Teller antre vs ATM error) — Item 7
PPOBConfig.Deposit = {
	MinAmount = 10000,
	MaxAmount = 50000000,
	StepAmount = 1000,
	AtmAdminFee = 2000, -- biaya admin bank per setor lewat mesin ATM
	TellerAdminFee = 0, -- gratis biaya admin lewat Meja Teller
	MaxDistanceStuds = 24,
	MaxQueueDistanceStuds = 32,
	AtmProcessSec = 2.0,
	AtmErrorChance = 0.35, -- ~35% ATM ERROR E-91
	AtmErrorCooldownSec = 45,
	AtmErrorCode = "E-91",
	AtmFallbackPosition = Vector3.new(64.2, 0.65, 78.6),
	TellerFallbackPosition = Vector3.new(52.0, 2.85, 76.0),
	TellerQueueChance = 0.65, -- ~65% antre 1-3 nasabah (4-12 dtk nyata)
	TellerQueueMinAhead = 1,
	TellerQueueMaxAhead = 3,
	TellerSecPerAhead = 4.0,
	TellerNoQueueSec = 1.8,
}

-- Kelompok Kolektif Warga/RT (tab KOLEKTIF + Preview/Cetak Rekap seperti referensi)
PPOBConfig.KolektifGroups = {
	{
		id = "rt01_masjid",
		name = "Kolektif RT 01 Gg. Masjid",
		collectorName = "Ibu Mamih (Pengepul RT 01)",
		rtLabel = "RT 01 / RW 02",
		items = {
			{ idpel = "532310459022", customerName = "IBU RUQOYAH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 32000 },
			{ idpel = "532310543347", customerName = "BPK. ENENG KOSIM", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 55000 },
			{ idpel = "532313944285", customerName = "BPK. MAMAN", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 45000 },
			{ idpel = "532314005746", customerName = "IBU ENOK NURKAMILAH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 48000 },
		},
	},
	{
		id = "rt02_kenanga",
		name = "Kolektif RT 02 Gg. Kenanga",
		collectorName = "Pak Dadan (Ketua RT 02)",
		rtLabel = "RT 02 / RW 02",
		items = {
			{ idpel = "532310548584", customerName = "IBU MUTMAINNAH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 68000 },
			{ idpel = "532310519876", customerName = "IBU ROKAYAH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 41000 },
			{ idpel = "770412008812", customerName = "BPK. ADE SUPARMAN", productId = "pdam_kota", period = "DES/2026", nominalPokok = 36000 },
			{ idpel = "770412009944", customerName = "IBU IMAS SITI", productId = "pdam_kota", period = "DES/2026", nominalPokok = 42000 },
		},
	},
	{
		id = "rt03_sawah",
		name = "Kolektif RT 03 Gg. Sawah",
		collectorName = "Ibu Yanti (Koordinator RT 03)",
		rtLabel = "RT 03 / RW 02",
		items = {
			{ idpel = "532318802114", customerName = "BPK. UJANG SAEPUL", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 52000 },
			{ idpel = "532318802290", customerName = "IBU NENGSIH", productId = "pln_postpaid", period = "DES/2026", nominalPokok = 39000 },
			{ idpel = "771005412018", customerName = "BPK. KARMAN", productId = "pdam_kab", period = "DES/2026", nominalPokok = 34000 },
		},
	},
} :: { KolektifGroup }

PPOBConfig.NaturalProductLabels = {
	pln_prepaid = "Token Listrik",
	pln_postpaid = "Tagihan Listrik",
	pdam_kota = "Air PDAM Kota",
	pdam_kab = "Air PDAM Kab.",
	bpjs = "Iuran BPJS",
	wifi = "WiFi Rumah",
	pulsa = "Pulsa HP",
	transfer_bank = "Transfer Bank",
	kolektif = "Tagihan Kolektif RT",
	cicilan = "Cicilan Kendaraan",
	pbb = "Pajak PBB",
	topup_ewallet = "Isi Dompet Digital",
} :: { [string]: string }

function PPOBConfig.getNaturalProductLabel(rawId: any, bankCode: string?): string
	local canonical = PPOBConfig.resolveProductId(rawId) or tostring(rawId or "")
	if canonical == "transfer_bank" and typeof(bankCode) == "string" and bankCode ~= "" then
		return "Transfer Bank " .. string.upper(bankCode)
	end
	local natural = PPOBConfig.NaturalProductLabels[canonical]
	if natural then
		return natural
	end
	local prod = PPOBConfig.Products[canonical]
	return if prod then prod.displayName else "Pembayaran Loket"
end

function PPOBConfig.resolveProductId(rawId: any): string?
	if typeof(rawId) ~= "string" then
		return nil
	end
	local key = string.lower(string.match(rawId, "^%s*(.-)%s*$") or "")
	if PPOBConfig.Products[key] then
		return key
	end
	return PPOBConfig.ProductAliases[key]
end

function PPOBConfig.getProduct(rawId: any): ProductConfig?
	local canonical = PPOBConfig.resolveProductId(rawId)
	if not canonical then
		return nil
	end
	return PPOBConfig.Products[canonical]
end

function PPOBConfig.getBootSpec(pcLevel: number?): BootSpec
	local lv = if typeof(pcLevel) == "number" and pcLevel == pcLevel
		then math.clamp(math.floor(pcLevel), 1, 5)
		else 1
	return PPOBConfig.BootDurationByPCLevel[lv] or PPOBConfig.BootDurationByPCLevel[1]
end

function PPOBConfig.getPayProgressSec(pcLevel: number?): number
	local lv = if typeof(pcLevel) == "number" and pcLevel == pcLevel
		then math.clamp(math.floor(pcLevel), 1, 5)
		else 1
	return PPOBConfig.PayProgressByPCLevel[lv] or 1.0
end

function PPOBConfig.getDefaultAdminFeeSettings(): { [string]: number }
	local out: { [string]: number } = {}
	for _, prodId in ipairs(PPOBConfig.ProductOrder) do
		local prod = PPOBConfig.Products[prodId]
		if prod then
			out[prodId] = prod.defaultAdmin
		end
	end
	return out
end

function PPOBConfig.clampAdminFee(productId: string, rawFee: number): number
	local prod = PPOBConfig.getProduct(productId)
	if not prod then
		return 3000
	end
	if typeof(rawFee) ~= "number" or rawFee ~= rawFee or rawFee == math.huge or rawFee == -math.huge then
		return prod.defaultAdmin
	end
	local step = PPOBConfig.AdminFeeStep
	local rounded = math.floor((rawFee / step) + 0.5) * step
	return math.clamp(rounded, prod.minAdmin, prod.maxAdmin)
end

function PPOBConfig.evaluateAdminFee(productId: string, loketAdmin: number): AdminTierEval
	local prod = PPOBConfig.getProduct(productId) or PPOBConfig.Products.pln_prepaid
	local fee = PPOBConfig.clampAdminFee(prod.id, loketAdmin)
	local margin = math.max(0, fee - prod.baseAdmin)
	local react = PPOBConfig.AdminReaction

	if fee <= prod.cheapMax then
		return {
			tier = "murah",
			label = "Murah",
			colorKey = "green",
			margin = margin,
			baseAdmin = prod.baseAdmin,
			loketAdmin = fee,
			complainChance = 0,
			walkoutChance = 0,
			repPenalty = 0,
			tipMult = react.MurahTipMult,
		}
	elseif fee <= prod.fairMax then
		return {
			tier = "wajar",
			label = "Wajar",
			colorKey = "teal",
			margin = margin,
			baseAdmin = prod.baseAdmin,
			loketAdmin = fee,
			complainChance = 0,
			walkoutChance = 0,
			repPenalty = 0,
			tipMult = react.WajarTipMult,
		}
	elseif fee <= prod.priceyMax then
		return {
			tier = "agak_mahal",
			label = "Agak Mahal",
			colorKey = "amber",
			margin = margin,
			baseAdmin = prod.baseAdmin,
			loketAdmin = fee,
			complainChance = react.AgakMahalComplainChance,
			walkoutChance = 0,
			repPenalty = 0,
			tipMult = react.AgakMahalTipMult,
		}
	else
		return {
			tier = "kemahalan",
			label = "Kemahalan",
			colorKey = "red",
			margin = margin,
			baseAdmin = prod.baseAdmin,
			loketAdmin = fee,
			complainChance = 0.30,
			walkoutChance = react.KemahalanWalkoutChance,
			repPenalty = react.KemahalanRepPenalty,
			tipMult = react.KemahalanTipMult,
		}
	end
end

function PPOBConfig.getBankById(bankId: any): FictionalBank?
	if typeof(bankId) ~= "string" then
		return nil
	end
	local up = string.upper(string.match(bankId, "^%s*(.-)%s*$") or "")
	for _, bank in ipairs(PPOBConfig.FictionalBanks) do
		if bank.id == up or bank.shortName == up or string.upper(bank.name) == up then
			return bank
		end
	end
	return nil
end

function PPOBConfig.getKolektifGroup(groupId: any): KolektifGroup?
	if typeof(groupId) ~= "string" then
		return nil
	end
	for _, group in ipairs(PPOBConfig.KolektifGroups) do
		if group.id == groupId then
			return group
		end
	end
	return nil
end

function PPOBConfig.searchProducts(query: string?): { ProductConfig }
	local q = if typeof(query) == "string"
		then string.lower(string.match(query, "^%s*(.-)%s*$") or "")
		else ""
	local out: { ProductConfig } = {}
	for _, prodId in ipairs(PPOBConfig.ProductOrder) do
		local prod = PPOBConfig.Products[prodId]
		if prod then
			if q == "" then
				table.insert(out, prod)
			else
				local haystack = string.lower(
					prod.id .. " " .. prod.displayName .. " " .. prod.shortLabel .. " " .. prod.category .. " " .. prod.searchKeywords
				)
				if string.find(haystack, q, 1, true) ~= nil then
					table.insert(out, prod)
				end
			end
		end
	end
	return out
end

function PPOBConfig.buildCaptchaMatrices(code: string): { { string } }
	local out: { { string } } = {}
	for i = 1, #code do
		local ch = string.sub(code, i, i)
		local bmp = PPOBConfig.Captcha.PixelFont5x7[ch] or PPOBConfig.Captcha.PixelFont5x7["0"]
		table.insert(out, table.clone(bmp))
	end
	return out
end

PPOBConfig.Banks = PPOBConfig.FictionalBanks

-- Daftar produk berurutan (`ProductsList`) + alias `keywords` agar langsung terbaca UI klien
PPOBConfig.ProductsList = {} :: { ProductConfig }
for _, prodId in ipairs(PPOBConfig.ProductOrder) do
	local prod = PPOBConfig.Products[prodId]
	if prod then
		local prodAny: any = prod
		prodAny.keywords = prod.searchKeywords
		prodAny.name = prod.displayName
		table.insert(PPOBConfig.ProductsList, prod)
	end
end

return PPOBConfig
end)()

__MODS.UpgradesConfig = (function()
-- (embedded verbatim from src/shared/Config/UpgradesConfig.luau)
-- UpgradesConfig.luau
-- Seluruh 12 upgrade data-driven Milestone 2 untuk Tycoon Loket PPOB (sesuai Revisi v1.1).
-- Harga disetel agar upgrade pertama (sign_level Lv.1 = Rp4.000) tetap terbeli <30 detik,
-- lengkap dengan validasi prerequisite eksplisit untuk Shop 4-tab & EconomyService.

export type UpgradeTier = {
	name: string,
	cost: number,
	description: string,
	asset: string?,
	requires: { [string]: number }?,
	-- Efek spesifik per jenis upgrade:
	processSec: number?,
	lagChance: number?,
	printSec: number?,
	jamChance: number?,
	spawnMult: number?,
	vipBonus: number?,
	patienceDrainMult: number?,
	tipMult: number?,
	seats: number?,
	seatedDrainMult: number?,
	capMult: number?,
	autoSuggest: boolean?,
	qrisChance: number?,
	routerDownMult: number?,
	autoRecoverSec: number?,
	mcbTripMult: number?,
	commissionMult: number?,
	maxCounters: number?,
	counters: number?,
	count: number?,
}

export type UpgradeDefinition = {
	id: string,
	displayName: string,
	category: "alat" | "fasilitas" | "karyawan",
	tab: "Peralatan" | "Kenyamanan & Lahan" | "Karyawan",
	minLevel: number,
	maxLevel: number,
	tiers: { [number]: UpgradeTier },
}

local UPGRADE_ORDER: { string } = {
	-- Tab 1: Peralatan (6 upgrade)
	"pc_level",
	"printer_level",
	"drawer_level",
	"qris_unlock",
	"router_backup",
	"stabilizer_listrik",
	-- Tab 2: Kenyamanan & Lahan (5 upgrade)
	"sign_level",
	"ac_level",
	"seating_level",
	"plot_expand",
	"counter_unlock",
	-- Tab 3: Karyawan (1 upgrade multi-tier untuk Loket 2 & Loket 3)
	"hire_kasir",
}

local PREREQ_CHECK_ORDER: { string } = {
	"plot_expand",
	"counter_unlock",
	"sign_level",
	"pc_level",
	"printer_level",
	"drawer_level",
	"ac_level",
	"seating_level",
	"qris_unlock",
	"router_backup",
	"stabilizer_listrik",
	"hire_kasir",
}

local DEFINITIONS: { [string]: UpgradeDefinition } = {
	sign_level = {
		id = "sign_level",
		displayName = "Papan Nama Loket",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 0,
		maxLevel = 4,
		tiers = {
			[0] = {
				name = "Kardus Tulis Tangan",
				cost = 0,
				spawnMult = 1.0,
				vipBonus = 0.0,
				asset = "sign_0",
				description = "Plang kardus sederhana di depan teras loket.",
			},
			[1] = {
				name = "Spanduk Terpal Baru",
				cost = 4000,
				spawnMult = 1.2,
				vipBonus = 0.0,
				asset = "sign_1",
				description = "+20% pelanggan datang ke loket, spanduk rapi!",
			},
			[2] = {
				name = "Banner Cetak Rapi",
				cost = 65000,
				spawnMult = 1.4,
				vipBonus = 0.01,
				asset = "sign_2",
				description = "+40% laju warga & mulai menarik pelanggan besar.",
			},
			[3] = {
				name = "Neon Box Hangat",
				cost = 240000,
				spawnMult = 1.65,
				vipBonus = 0.02,
				asset = "sign_3",
				description = "+65% laju pelanggan, menyala terang saat sore & malam.",
			},
			[4] = {
				name = "Signage Digital LED",
				cost = 580000,
				spawnMult = 1.9,
				vipBonus = 0.03,
				asset = "sign_4",
				description = "+90% laju pelanggan & peluang tamu VIP maksimal!",
			},
		},
	},

	pc_level = {
		id = "pc_level",
		displayName = "Komputer Loket",
		category = "alat",
		tab = "Peralatan",
		minLevel = 1,
		maxLevel = 5,
		tiers = {
			[1] = {
				name = "PC Jadul",
				cost = 0,
				processSec = 3.2,
				lagChance = 0.14,
				asset = "pc_1",
				description = "Komputer tabung lawas, proses 3.2 dtk & kadang ngelag.",
			},
			[2] = {
				name = "RAM Tambahan",
				cost = 10000,
				processSec = 2.5,
				lagChance = 0.09,
				asset = "pc_2",
				description = "Proses cek IDPEL turun ke 2.5 dtk, jarang macet.",
			},
			[3] = {
				name = "PC Kantor Rapi",
				cost = 95000,
				processSec = 1.9,
				lagChance = 0.05,
				asset = "pc_3",
				description = "Monitor LCD bersih, proses makin ringan 1.9 dtk.",
			},
			[4] = {
				name = "Dual Monitor Kasir",
				cost = 280000,
				processSec = 1.4,
				lagChance = 0.025,
				asset = "pc_4",
				description = "Layar ganda kasir cekatan, proses cepat 1.4 dtk.",
			},
			[5] = {
				name = "Workstation Pro",
				cost = 620000,
				processSec = 1.0,
				lagChance = 0.008,
				asset = "pc_5",
				description = "Proses kilat 1.0 dtk & nyaris anti-macet!",
			},
		},
	},

	printer_level = {
		id = "printer_level",
		displayName = "Printer Dot Matrix 9-Pin",
		category = "alat",
		tab = "Peralatan",
		minLevel = 1,
		maxLevel = 5,
		tiers = {
			[1] = {
				name = "Dot Matrix Lama",
				cost = 0,
				printSec = 2.8,
				jamChance = 0.12,
				asset = "printer_1",
				description = "Printer pita 9-pin klasik, cetak 2.8 dtk.",
			},
			[2] = {
				name = "Dot Matrix Terawat",
				cost = 35000,
				printSec = 2.1,
				jamChance = 0.08,
				asset = "printer_2",
				description = "Pita baru, cetak struk 2.1 dtk & jarang nyangkut.",
			},
			[3] = {
				name = "Dot Matrix Cepat",
				cost = 120000,
				printSec = 1.6,
				jamChance = 0.05,
				asset = "printer_3",
				description = "Dilengkapi rak kertas kontinyu, cetak 1.6 dtk.",
			},
			[4] = {
				name = "Dot Matrix Heavy-Duty",
				cost = 320000,
				printSec = 1.2,
				jamChance = 0.02,
				asset = "printer_4",
				description = "Tahan cetak struk bertumpuk 1.2 dtk.",
			},
			[5] = {
				name = "Printer Loket Pro",
				cost = 680000,
				printSec = 0.85,
				jamChance = 0.005,
				asset = "printer_5",
				description = "Cetak struk super kencang 0.85 dtk & stabil!",
			},
		},
	},

	ac_level = {
		id = "ac_level",
		displayName = "Pendingin Ruangan",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 0,
		maxLevel = 3,
		tiers = {
			[0] = {
				name = "Tanpa Kipas",
				cost = 0,
				patienceDrainMult = 1.0,
				tipMult = 1.0,
				description = "Ruangan belum memakai pendingin.",
			},
			[1] = {
				name = "Kipas Angin Berdiri",
				cost = 20000,
				patienceDrainMult = 0.86,
				tipMult = 1.05,
				asset = "ac_1",
				description = "Angin sepoi membuat pelanggan lebih betah menunggu.",
			},
			[2] = {
				name = "AC Split 1 PK",
				cost = 150000,
				patienceDrainMult = 0.74,
				tipMult = 1.15,
				asset = "ac_2",
				description = "Ruangan terasa adem, warga jauh lebih sabar mengantre.",
			},
			[3] = {
				name = "AC Split Ganda + Purifier",
				cost = 450000,
				patienceDrainMult = 0.62,
				tipMult = 1.25,
				asset = "ac_3",
				description = "Sejuk merata ke seluruh loket, antrean terasa sangat nyaman.",
			},
		},
	},

	seating_level = {
		id = "seating_level",
		displayName = "Kursi Tunggu Antrean",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 0,
		maxLevel = 3,
		tiers = {
			[0] = {
				name = "Berdiri Aja",
				cost = 0,
				seats = 0,
				seatedDrainMult = 1.0,
				description = "Belum ada kursi tunggu, semua antrean berdiri.",
			},
			[1] = {
				name = "Kursi Plastik (4 Kursi)",
				cost = 55000,
				seats = 4,
				seatedDrainMult = 0.62,
				asset = "seating_1",
				description = "Pasang 4 kursi plastik agar warga bisa duduk santai saat mengantre.",
			},
			[2] = {
				name = "Bangku Besi (6 Kursi)",
				cost = 180000,
				seats = 6,
				seatedDrainMult = 0.52,
				asset = "seating_2",
				description = "Pasang 6 bangku tunggu besi agar antrean duduk jauh lebih sabar.",
			},
			[3] = {
				name = "Sofa Tunggu (8 Kursi)",
				cost = 420000,
				seats = 8,
				seatedDrainMult = 0.42,
				asset = "seating_3",
				description = "Pasang 8 sofa tunggu empuk agar warga betah menunggu giliran.",
			},
		},
	},

	drawer_level = {
		id = "drawer_level",
		displayName = "Laci Kas Kembalian",
		category = "alat",
		tab = "Peralatan",
		minLevel = 1,
		maxLevel = 3,
		tiers = {
			[1] = {
				name = "Kotak Kaleng Biasa",
				cost = 0,
				capMult = 1.0,
				autoSuggest = false,
				description = "Kapasitas laci kas dasar per pecahan Rupiah.",
			},
			[2] = {
				name = "Laci Sekat Besi",
				cost = 80000,
				capMult = 1.6,
				autoSuggest = true,
				description = "Kapasitas pecahan +60% & bantu susun kembalian rapi.",
			},
			[3] = {
				name = "Brankas Kasir Besar",
				cost = 240000,
				capMult = 2.5,
				autoSuggest = true,
				description = "Kapasitas pecahan 2.5x lipat, stok receh jauh lebih lega!",
			},
		},
	},

	counter_unlock = {
		id = "counter_unlock",
		displayName = "Meja Loket Tambahan",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 1,
		maxLevel = 3,
		tiers = {
			[1] = {
				name = "1 Meja Loket",
				cost = 0,
				counters = 1,
				description = "Meja Loket 1 aktif untuk melayani warga.",
			},
			[2] = {
				name = "2 Meja Loket",
				cost = 300000,
				counters = 2,
				requires = { plot_expand = 1 },
				description = "Aktifkan Counter 2 di sayap kanan (syarat Kasir Pegawai #1).",
			},
			[3] = {
				name = "3 Meja Loket",
				cost = 750000,
				counters = 3,
				requires = { plot_expand = 2 },
				description = "Aktifkan Counter 3 di sayap penuh (syarat Kasir Pegawai #2).",
			},
		},
	},

	plot_expand = {
		id = "plot_expand",
		displayName = "Perluasan Bangunan",
		category = "fasilitas",
		tab = "Kenyamanan & Lahan",
		minLevel = 0,
		maxLevel = 2,
		tiers = {
			[0] = {
				name = "Teras Kampung",
				cost = 0,
				commissionMult = 1.0,
				maxCounters = 1,
				asset = "plot_expand_0",
				description = "Loket awal di mulut gang kampung.",
			},
			[1] = {
				name = "Etalase Kaca (Sayap #1)",
				cost = 220000,
				commissionMult = 1.2,
				maxCounters = 2,
				asset = "plot_expand_1",
				description = "Buka lahan Sayap #1 (+20% komisi, buka layanan baru & slot Loket 2).",
			},
			[2] = {
				name = "Ruko Modern (Sayap #2)",
				cost = 650000,
				commissionMult = 1.45,
				maxCounters = 3,
				asset = "plot_expand_2",
				description = "Buka kavling penuh (+45% komisi & slot Loket 3)!",
			},
		},
	},

	hire_kasir = {
		id = "hire_kasir",
		displayName = "Rekrut Kasir Pegawai",
		category = "karyawan",
		tab = "Karyawan",
		minLevel = 0,
		maxLevel = 2,
		tiers = {
			[0] = {
				name = "Belum Ada Pegawai",
				cost = 0,
				count = 0,
				description = "Semua pelanggan dilayani sendiri olehmu di Loket 1.",
			},
			[1] = {
				name = "Kasir Pegawai #1 (Loket 2)",
				cost = 380000,
				count = 1,
				requires = { counter_unlock = 2 },
				asset = "kasir_npc_default",
				description = "Kasir R15 otomatis melayani pelanggan di Loket 2 & menumpuk komisi di nampan.",
			},
			[2] = {
				name = "Kasir Pegawai #2 (Loket 3)",
				cost = 780000,
				count = 2,
				requires = { counter_unlock = 3 },
				asset = "kasir_npc_default",
				description = "Kasir R15 kedua otomatis melayani pelanggan di Loket 3!",
			},
		},
	},

	qris_unlock = {
		id = "qris_unlock",
		displayName = "Pembayaran QRIS",
		category = "alat",
		tab = "Peralatan",
		minLevel = 0,
		maxLevel = 1,
		tiers = {
			[0] = {
				name = "Belum Aktif (Tunai Saja)",
				cost = 0,
				qrisChance = 0.0,
				description = "Pembayaran masih tunai dan wajib susun kembalian.",
			},
			[1] = {
				name = "Standee QRIS Aktif",
				cost = 140000,
				qrisChance = 0.45,
				asset = "qris_standee",
				description = "Buka opsi scan QRIS instan bebas uang kembalian fisik!",
			},
		},
	},

	router_backup = {
		id = "router_backup",
		displayName = "Router Wi-Fi Cadangan",
		category = "alat",
		tab = "Peralatan",
		minLevel = 0,
		maxLevel = 1,
		tiers = {
			[0] = {
				name = "Modem Standar",
				cost = 0,
				routerDownMult = 1.0,
				autoRecoverSec = 0,
				description = "Koneksi internet dasar, perlu restart manual bila putus.",
			},
			[1] = {
				name = "Router Antena Ganda + Backup",
				cost = 110000,
				routerDownMult = 0.35,
				autoRecoverSec = 6.0,
				asset = "router_box",
				description = "Pangkas risiko koneksi putus 65% agar QRIS & PC tetap ngebut!",
			},
		},
	},

	stabilizer_listrik = {
		id = "stabilizer_listrik",
		displayName = "Stabilizer Listrik MCB",
		category = "alat",
		tab = "Peralatan",
		minLevel = 0,
		maxLevel = 1,
		tiers = {
			[0] = {
				name = "Daya Listrik Standar",
				cost = 0,
				mcbTripMult = 1.0,
				description = "MCB loket bisa jeglek saat beban alat sedang tinggi.",
			},
			[1] = {
				name = "Stabilizer Tegangan Otomatis",
				cost = 135000,
				mcbTripMult = 0.30,
				description = "Pangkas risiko MCB jeglek 70% walau AC & semua loket menyala!",
			},
		},
	},
}

local UpgradesConfig = {
	Order = UPGRADE_ORDER,
	Tabs = { "Peralatan", "Kenyamanan & Lahan", "Karyawan", "Toko VIP [Draft]" },
	Definitions = DEFINITIONS,

	sign_level = DEFINITIONS.sign_level,
	pc_level = DEFINITIONS.pc_level,
	printer_level = DEFINITIONS.printer_level,
	ac_level = DEFINITIONS.ac_level,
	seating_level = DEFINITIONS.seating_level,
	drawer_level = DEFINITIONS.drawer_level,
	counter_unlock = DEFINITIONS.counter_unlock,
	plot_expand = DEFINITIONS.plot_expand,
	hire_kasir = DEFINITIONS.hire_kasir,
	qris_unlock = DEFINITIONS.qris_unlock,
	router_backup = DEFINITIONS.router_backup,
	stabilizer_listrik = DEFINITIONS.stabilizer_listrik,
}

function UpgradesConfig.getDefinition(upgradeId: string): UpgradeDefinition?
	if typeof(upgradeId) ~= "string" then
		return nil
	end
	return DEFINITIONS[upgradeId]
end

-- Mengecek apakah prerequisite untuk naik ke level berikutnya (atau `targetLevel` eksplisit) sudah terpenuhi.
-- Mengembalikan `(true, nil)` bila terpenuhi (atau sudah maxLevel), atau `(false, pesanBahasaIndonesia)` bila terkunci.
function UpgradesConfig.checkPrerequisite(
	upgradeId: string,
	upgrades: { [string]: number }?,
	targetLevel: number?
): (boolean, string?)
	if typeof(upgradeId) ~= "string" then
		return false, "ID upgrade tidak valid."
	end
	local def = DEFINITIONS[upgradeId]
	if not def then
		return false, "Upgrade tidak ditemukan."
	end

	local stateMap: { [string]: number } = upgrades or {}
	local rawCur = stateMap[upgradeId]
	local currentLevel = if typeof(rawCur) == "number" and rawCur == rawCur then math.floor(rawCur) else def.minLevel
	local desiredLevel = if typeof(targetLevel) == "number" and targetLevel == targetLevel
		then math.floor(targetLevel)
		else (currentLevel + 1)

	if desiredLevel <= def.minLevel or desiredLevel > def.maxLevel then
		return true, nil
	end

	local tier = def.tiers[desiredLevel]
	if not tier or not tier.requires then
		return true, nil
	end

	for _, reqId in ipairs(PREREQ_CHECK_ORDER) do
		local reqMinLv = tier.requires[reqId]
		if reqMinLv ~= nil then
			local reqDef = DEFINITIONS[reqId]
			local defaultLv = if reqDef then reqDef.minLevel else 0
			local rawOwnedLv = stateMap[reqId]
			local ownedLv = if typeof(rawOwnedLv) == "number" and rawOwnedLv == rawOwnedLv
				then math.floor(rawOwnedLv)
				else defaultLv

			if ownedLv < reqMinLv then
				local reqName = if reqDef then reqDef.displayName else reqId
				local reqTier = if reqDef then reqDef.tiers[reqMinLv] else nil
				local reqTierLabel = if reqTier then string.format(" (%s)", reqTier.name) else ""
				return false, string.format("Butuh %s Lv.%d%s dulu!", reqName, reqMinLv, reqTierLabel)
			end
		end
	end

	-- Fallback bila ada key prerequisite di luar PREREQ_CHECK_ORDER
	for reqId, reqMinLv in pairs(tier.requires) do
		local reqDef = DEFINITIONS[reqId]
		local defaultLv = if reqDef then reqDef.minLevel else 0
		local rawOwnedLv = stateMap[reqId]
		local ownedLv = if typeof(rawOwnedLv) == "number" and rawOwnedLv == rawOwnedLv
			then math.floor(rawOwnedLv)
			else defaultLv
		if ownedLv < reqMinLv then
			local reqName = if reqDef then reqDef.displayName else reqId
			return false, string.format("Butuh %s Lv.%d dulu!", reqName, reqMinLv)
		end
	end

	return true, nil
end

return UpgradesConfig
end)()

__MODS.StoryConfig = (function()
-- (embedded verbatim from src/shared/Config/StoryConfig.luau)
-- StoryConfig.luau
-- Konfigurasi cerita utama model GTA untuk Tycoon Loket PPOB (Musim 1 Penuh: Prolog + Bab 1 + Bab 2 + Bab 3):
-- - Prolog ("Kunci Kios Paman"): 3 shot sinematik ringan (bisa dilewati) yang menyambung ke OpeningService.
-- - 6 tokoh QuestNPCs kanonis di Kampung Harapan RW 02 (koordinat tetap untuk blip dunia walau StreamingEnabled).
-- - Struktur modular per bab (Bab1, Bab2, Bab3) sehingga penambahan Bab 4+ di pembaruan berikutnya tidak memerlukan
--   perombakan StoryService / StoryController / StoryUI.
-- - CastRegistry, Relationships, ConflictSeeds, dan StoryConfig.validateGraph() untuk menjaga keutuhan graf cerita.
-- - Akhir Bab 3 menyelesaikan busur Musim 1 (nama baik Paman Hendra pulih) sekaligus menggantung secara jelas
--   (cliffhanger Kunci Kuningan RK-02 & tantangan perang tarif Pak Surya menuju Bab 4).
-- Catatan keras: TIDAK ADA hadiah uang/reputasi baru; semua hadiah murni naratif & kosmetik 3D lokal di loket.

export type DialogueLine = {
	speaker: string,
	role: string,
	text: string,
}

export type PrologShot = {
	id: string,
	duration: number,
	focusKind: "bundaran" | "plot_facade" | "gang_entrance",
	fov: number,
	speaker: string,
	caption: string,
}

export type QuestNpcSpec = {
	id: string,
	displayName: string,
	shortTag: string,
	roleTitle: string,
	landmark: string,
	worldPos: Vector3,
	blipColor: Color3,
	idleBeforeBab1: string,
	idleDuringBab1: string,
	idleAfterBab1: string,
	idleAfterBab2: string,
	idleAfterSeason1: string,
}

export type StoryCustomerSpec = {
	archetypeId: string,
	displayName: string,
	greeting: string,
}

export type MissionStep = {
	id: string,
	kind: "talk_npc" | "serve_customers" | "reject_fraud",
	objectiveText: string,
	shortObjective: string,
	targetNpcId: string?,
	targetCount: number?,
	waypoint: "npc" | "own_plot",
	blipLabel: string?,
	dialogue: { DialogueLine }?,
	storyCustomer: StoryCustomerSpec?,
}

export type NarrativeReward = {
	loreId: string,
	loreTitle: string,
	loreBody: string,
	titleId: string?,
	titleLabel: string?,
	cosmeticId: string?,
	cosmeticLabel: string?,
	milestoneHintId: string?,
	milestoneHintText: string?,
}

export type MissionDef = {
	id: string,
	chapter: number,
	order: number,
	code: string,
	title: string,
	subtitle: string,
	giverNpcId: string,
	blipTag: string,
	blipColor: Color3,
	requiresCompleted: { string },
	introDialogue: { DialogueLine },
	steps: { MissionStep },
	completeDialogue: { DialogueLine }?,
	completeBannerTitle: string,
	completeBannerSub: string,
	isChapterFinale: boolean?,
	isSeasonCliffhanger: boolean?,
	reward: NarrativeReward,
}

export type ChapterModule = {
	chapter: number,
	tabId: string,
	tabLabel: string,
	title: string,
	subtitle: string,
	status: "playable",
	synopsis: string,
	missions: { MissionDef },
}

export type ChapterDef = {
	chapter: number,
	tabId: string,
	tabLabel: string,
	title: string,
	subtitle: string,
	status: "playable",
	synopsis: string,
	missionIds: { string },
}

export type CastEntry = {
	id: string,
	displayName: string,
	presence: "world_npc" | "story_customer" | "offscreen_anchor",
	roleTitle: string,
	affiliation: string,
	bio: string,
	debutChapter: number,
}

export type RelationshipEdge = {
	fromId: string,
	toId: string,
	relation: string,
	notes: string,
}

export type ConflictSeed = {
	id: string,
	plantedInMissionId: string,
	payoffStatus: "resolved_season1" | "active_cliffhanger_bab4",
	summary: string,
	bab4Hook: string,
}

local StoryConfig = {}

StoryConfig.MAX_INTERACT_DISTANCE = 16.0
StoryConfig.ACTION_RATE_LIMIT_SEC = 0.35
StoryConfig.STORY_CUSTOMER_REQUEUE_COOLDOWN_SEC = 28.0
StoryConfig.STORY_CUSTOMER_ABANDON_COOLDOWN_SEC = 90.0

StoryConfig.SEASON_NUMBER = 1
StoryConfig.NEXT_CHAPTER_NUMBER = 4
StoryConfig.SEASON_CLIFFHANGER_LABEL = "Akhir Musim 1 - Bersambung ke Bab 4"
StoryConfig.SEASON_CLIFFHANGER_TRACKER_TAG = "AKHIR MUSIM 1"
StoryConfig.SEASON_CLIFFHANGER_TRACKER_GOAL = "Bersambung ke Bab 4"

-- Adegan pembuka singkat (~13 detik total, 3 shot) yang selalu bisa dilewati sejak detik ke-0.
StoryConfig.Prolog = {
	title = "PROLOG • KUNCI KIOS PAMAN",
	shots = {
		{
			id = "shot_bundaran",
			duration = 4.4,
			focusKind = "bundaran",
			fov = 44,
			speaker = "SURAT PAMAN HENDRA",
			caption = "Kampung Harapan, RW 02. Setahun kios bayar listrik milik Paman tutup, warga jadi repot harus jauh-jauh ke kota.",
		},
		{
			id = "shot_loket",
			duration = 4.5,
			focusKind = "plot_facade",
			fov = 38,
			speaker = "SURAT PAMAN HENDRA",
			caption = "“Kunci kios di mulut gang Paman titip ke kamu. PC tabung sama printer 9-pin-nya masih kuat buat bantu warga.”",
		},
		{
			id = "shot_gang",
			duration = 4.1,
			focusKind = "gang_entrance",
			fov = 40,
			speaker = "HARI PERTAMA",
			caption = "Baru juga buka pintu, Bu Sari sudah celingukan di mulut gang. Yuk samperin dulu, habis itu kamu bebas atur loket!",
		},
	} :: { PrologShot },
	afterPrologueToast = "Prolog beres! Kamu bebas jualan, keliling kampung, atau temui Bu Tini [BT] di Warung Kopi buat mulai Bab 1.",
}

-- 6 tokoh QuestNPCs yang berdiri di Workspace.Map.QuestNPCs (koordinat kanonis Stage 0).
local NPCS: { [string]: QuestNpcSpec } = {
	quest_bu_tini = {
		id = "quest_bu_tini",
		displayName = "Bu Tini",
		shortTag = "BT",
		roleTitle = "Pemilik Warung Kopi",
		landmark = "Warung Kopi Bu Tini",
		worldPos = Vector3.new(52.0, 0.28, 19.2),
		blipColor = Color3.fromRGB(246, 188, 52),
		idleBeforeBab1 = "Eh, keponakannya Pak Hendra ya? Layani dulu pelanggan pertamamu, nanti mampir ngopi sini ya!",
		idleDuringBab1 = "Semangat terus jaga loketnya! Kalau capek, mampir duduk di bangku warung sini aja.",
		idleAfterBab1 = "Kopi hangat selalu siap buat loket andalan RW 02! Eh, Mbak Rani di Bank tadi bilang nemu arsip lama kios Pamanmu lho.",
		idleAfterBab2 = "Lampu kuningan Pamanmu sudah nyala terang di meja loket ya? Kabarnya Pak Darto di Dermaga juga nemu kertas penting!",
		idleAfterSeason1 = "Tiap subuh saya sekarang ikut mengawasi ruko seberang jalan itu. Tenang saja, pelanggan setia warung ini tetap dukung loketmu saat ruko itu buka nanti!",
	},
	quest_mbak_rani = {
		id = "quest_mbak_rani",
		displayName = "Mbak Rani",
		shortTag = "MR",
		roleTitle = "Staf Bank Kampung Harapan",
		landmark = "Bank Kampung Harapan",
		worldPos = Vector3.new(46.2, 0.65, 75.8),
		blipColor = Color3.fromRGB(36, 178, 118),
		idleBeforeBab1 = "Halo! Kalau nanti laci kasirmu kehabisan uang kecil, teras bank ini selalu siap buat tukar receh ya.",
		idleDuringBab1 = "Pelayanan loketmu makin lancar kelihatannya. Jangan lupa cek stok pecahan 1.000 sama 5.000 di laci ya!",
		idleAfterBab1 = "Selamat atas Piagam RW 02! Kebetulan saya baru merapikan arsip setoran tahun lalu, mampir ke Bank kalau siap lanjut ya.",
		idleAfterBab2 = "Nama Pak Surya di berkas izin ruko seberang itu bikin saya waspada. Kalau Pak Darto nemu bukti tambahan, bawa ke saya ya!",
		idleAfterSeason1 = "Kunci RK-02 dan surat tantangan tarif admin Rp0 dari Pak Surya masih saya catat di buku pengawasan bank. Kita hadapi sama-sama saat terpal ruko itu dibuka!",
	},
	quest_pak_darto = {
		id = "quest_pak_darto",
		displayName = "Pak Darto",
		shortTag = "PD",
		roleTitle = "Pemancing Dermaga Sungai",
		landmark = "Dermaga Pancing Sungai",
		worldPos = Vector3.new(240.0, 0.85, 12.2),
		blipColor = Color3.fromRGB(56, 168, 212),
		idleBeforeBab1 = "Ikan sungai pagi ini lumayan tenang. Beresin dulu urusan loket pertamamu, nanti mampir dermaga sini!",
		idleDuringBab1 = "Wah, jalan-jalan sampai pinggir kali juga? Angin sawah di sini memang paling enak buat rehat sebentar.",
		idleAfterBab1 = "Dari seberang sungai aja warga sudah hafal nama loketmu sekarang. Mantap betul penerus Pak Hendra!",
		idleAfterBab2 = "Pas beres-beres kotak umpan tua titipan Pamanmu, saya nemu lipatan kertas buku kas! Sini mampir kalau mau lihat.",
		idleAfterSeason1 = "Biarpun Pak Surya buka ruko besar minggu depan, warga timur sungai nggak bakal lupa siapa yang tulus bantu kampung sejak awal.",
	},
	quest_pak_guru = {
		id = "quest_pak_guru",
		displayName = "Pak Guru",
		shortTag = "PG",
		roleTitle = "Guru SD Negeri 01",
		landmark = "SD Negeri 01",
		worldPos = Vector3.new(-216.0, 0.32, -96.0),
		blipColor = Color3.fromRGB(72, 152, 224),
		idleBeforeBab1 = "Selamat datang di Kampung Harapan, Nak! Nanti kalau ada waktu luang, main-main ke depan SD sini ya.",
		idleDuringBab1 = "Anak-anak sering cerita sekarang orang tuanya nggak perlu jauh-jauh bayar listrik. Kerja bagus!",
		idleAfterBab1 = "Terima kasih sudah teliti melayani warga. Oh iya, nanti mampir ya kalau antrean wali murid sore mulai ramai.",
		idleAfterBab2 = "Arsip sewa ruko lama sudah membuktikan siapa pemilik modal di seberang gang. Tinggal kita bersihkan nama Paman Hendra sampai tuntas!",
		idleAfterSeason1 = "Lega rasanya nama baik Pak Hendra sudah bersih di depan warga. Soal perang tarif ruko RK-02 nanti, warga SD siap jadi saksi kejujuranmu.",
	},
	quest_ustadz_hasyim = {
		id = "quest_ustadz_hasyim",
		displayName = "Ustadz Hasyim",
		shortTag = "UH",
		roleTitle = "Pengurus Musholla Al-Ikhlas",
		landmark = "Musholla Agung Al-Ikhlas",
		worldPos = Vector3.new(-216.5, 0.32, 194.0),
		blipColor = Color3.fromRGB(48, 174, 114),
		idleBeforeBab1 = "Assalamualaikum, Nak. Semoga kios peninggalan Pak Hendra membawa berkah bagi satu kampung.",
		idleDuringBab1 = "Kalau lagi ramai jangan lupa tarik napas. Bisa istirahat sebentar dengan membalik papan loket kalau capek.",
		idleAfterBab1 = "Alhamdulillah, kiosmu jadi tempat warga saling bantu. Ruko tersegel di seberang gang masjid itu belakangan mulai ramai orang ukur-ukur.",
		idleAfterBab2 = "Jamaah sepuh di Musholla siap bersaksi betapa baiknya Pamanmu dulu. Kebenaran pasti menemukan jalannya, Nak.",
		idleAfterSeason1 = "Plakat Kios Jujur sudah terpasang di loketmu. Jangan gentar menghadapi gertakan ruko seberang pekan depan, rezeki yang jujur tidak akan tertukar.",
	},
	quest_pak_rt = {
		id = "quest_pak_rt",
		displayName = "Pak RT",
		shortTag = "RT",
		roleTitle = "Ketua RT • Balai Desa RW 02",
		landmark = "Balai Desa Joglo RW 02",
		worldPos = Vector3.new(-215.5, 0.32, -194.0),
		blipColor = Color3.fromRGB(234, 134, 42),
		idleBeforeBab1 = "Oh, kamu yang pegang kios Pak Hendra! Beresin pembukaan loket dulu ya, nanti kita ngobrol di Balai.",
		idleDuringBab1 = "Warga lagi pada cerita loket di mulut gang sudah hidup lagi. Teruskan ya, nanti saya pantau dari Balai!",
		idleAfterBab1 = "Piagam RW 02 sudah terpajang di loketmu! Kabarnya Mbak Rani di Bank baru menemukan berkas setoran lama, coba tengok ke sana.",
		idleAfterBab2 = "Berkas izin ruko Surya Mandiri masih saya tahan sampai urusan koperasi lama jelas. Temui Pak Darto, katanya ada bukti baru soal Pamanmu!",
		idleAfterSeason1 = "Simpan baik-baik kunci kuningan RK-02 itu di loketmu, Nak. Begitu terpal ruko Pak Surya dibuka pekan depan, satu RW 02 bakal melihat siapa yang benar-benar amanah.",
	},
}

StoryConfig.Npcs = NPCS
StoryConfig.NpcOrder = {
	"quest_bu_tini",
	"quest_mbak_rani",
	"quest_pak_darto",
	"quest_pak_guru",
	"quest_ustadz_hasyim",
	"quest_pak_rt",
}

-- ============================================================================
-- MODUL BAB 1: KABAR DARI MULUT GANG (4 Misi Penuh)
-- ============================================================================
local Bab1: ChapterModule = {
	chapter = 1,
	tabId = "bab1",
	tabLabel = "Bab 1",
	title = "Bab 1: Kabar Dari Mulut Gang",
	subtitle = "4 Misi Warga • Awal Kios Warisan Paman",
	status = "playable",
	synopsis = "Ambil buku catatan Paman Hendra yang halamannya robek separuh di Warung Bu Tini, sebarkan kabar ke Dermaga Sungai, gagalkan modus Bang Modusan, dan raih Piagam Loket Andalan RW 02.",
	missions = {
		{
			id = "b1_m1_kopi_bu_tini",
			chapter = 1,
			order = 1,
			code = "1.1",
			title = "Warung Kopi & Buku Lama",
			subtitle = "Ambil buku catatan Paman Hendra lewat Bu Tini",
			giverNpcId = "quest_bu_tini",
			blipTag = "BT",
			blipColor = Color3.fromRGB(246, 188, 52),
			requiresCompleted = {},
			introDialogue = {
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Akhirnya mampir juga keponakannya Pak Hendra! Pamanmu dulu langganan ngopi pagi di sini sebelum pindah merawat cucunya.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Sebelum berangkat, beliau nitip Buku Catatan Pelanggan Lama buat kamu. Anehnya, halaman paling belakang bukunya ada yang robek separuh.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Biar afdal, kenalan dulu sama Mbak Rani di Bank Kampung Harapan supaya tahu tempat tukar receh kalau laci tipis. Habis itu balik ke sini ambil bukunya ya!",
				},
			},
			steps = {
				{
					id = "temui_mbak_rani",
					kind = "talk_npc",
					objectiveText = "Kenalan dengan Mbak Rani di Bank Kampung Harapan",
					shortObjective = "Temui Mbak Rani di Bank",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Oh, kamu yang meneruskan kios Pak Hendra! Senang kenalan. Warga sekitar sini memang sering bayar tagihan pakai uang lembaran besar.",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Kalau receh di laci kasirmu menipis, kamu bebas tukar pecahan di Bank sini, Tukang Parkir Alun-Alun, Minimarket, atau Pos BBM. Salam buat Bu Tini ya!",
						},
					},
				},
				{
					id = "kembali_bu_tini",
					kind = "talk_npc",
					objectiveText = "Kembali ke Warung Bu Tini untuk mengambil Buku Catatan Paman",
					shortObjective = "Balik ke Bu Tini",
					targetNpcId = "quest_bu_tini",
					waypoint = "npc",
					blipLabel = "BU TINI",
					dialogue = {
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Mantap, sudah akrab sama Mbak Rani! Nih, Buku Catatan Paman Hendra sama cangkir kopi kenang-kenangan buat meja loketmu.",
						},
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Lihat sisa halaman belakang yang robek itu: ada tulisan tangan Paman, 'Waspada yang ngaku suruhan RT minta kasbon pulsa.' Pak Darto di Dermaga Sungai tadi juga nyariin kamu!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 1.1 SELESAI!",
			completeBannerSub = "Buku Catatan Paman & Cangkir Kopi Bu Tini terpajang di loketmu",
			reward = {
				loreId = "lore_buku_paman",
				loreTitle = "Buku Catatan Paman yang Robek",
				loreBody = "Buku tulis bergaris berisi daftar pelanggan lama RW 02. Halaman paling belakangnya robek separuh, menyisakan pesan miring: 'Waspada oknum yang bawa nama Pak RT buat minta kasbon pulsa.'",
				cosmeticId = "cangkir_bu_tini",
				cosmeticLabel = "Cangkir Kopi & Buku Paman di meja loket",
				milestoneHintId = "story_struk_pertama",
				milestoneHintText = "Buku catatan lama Paman Hendra dan cangkir kopi Bu Tini kini tersimpan di meja loketmu.",
			},
		},
		{
			id = "b1_m2_kabar_dermaga",
			chapter = 1,
			order = 2,
			code = "1.2",
			title = "Tebar Kabar Lewat Pak Darto",
			subtitle = "Buktikan loket hidup lagi kepada warga timur sungai",
			giverNpcId = "quest_pak_darto",
			blipTag = "PD",
			blipColor = Color3.fromRGB(56, 168, 212),
			requiresCompleted = { "b1_m1_kopi_bu_tini" },
			introDialogue = {
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Hahaha, kuat juga kamu jalan kaki sampai Dermaga Sungai! Enak kan angin sawah di timur kampung sini?",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Warga seberang sungai masih setengah percaya kios Pak Hendra buka lagi. Tahun lalu sempat ada kabar burung jahat yang nuduh kios Pamanmu tutup gara-gara selisih uang setoran.",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Padahal saya kenal betul Pamanmu orang jujur! Coba layani 2 warga lagi di loketmu sampai struknya beres, lalu kabari saya biar saya sebarin kabar baik ke Pasar!",
				},
			},
			steps = {
				{
					id = "layani_dua_warga",
					kind = "serve_customers",
					objectiveText = "Layani 2 pelanggan sampai serah terima struk di loketmu",
					shortObjective = "Layani 2 warga di loket",
					targetCount = 2,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
				{
					id = "lapor_pak_darto",
					kind = "talk_npc",
					objectiveText = "Kembali lapor ke Pak Darto di Dermaga Sungai",
					shortObjective = "Lapor ke Pak Darto",
					targetNpcId = "quest_pak_darto",
					waypoint = "npc",
					blipLabel = "PAK DARTO",
					dialogue = {
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Nah gitu dong! Suara printer dot-matrix loketmu sampai dipuji ibu-ibu yang barusan lewat jembatan sungai.",
						},
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Tapi hati-hati ya, barusan Mbak Rani dari Bank nitip pesan penting: oknum yang dulu sering ngerecokin Pamanmu kelihatan lagi di sekitar Alun-Alun. Temui Mbak Rani kalau sempat!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 1.2 SELESAI!",
			completeBannerSub = "Kabar loketmu menyebar sampai warga timur sungai",
			reward = {
				loreId = "lore_timur_sungai",
				loreTitle = "Desas-Desus di Dermaga Sungai",
				loreBody = "Pak Darto membantu meyakinkan warga pasar dan sawah bahwa kios mulut gang sudah buka kembali, sekaligus mengungkap bahwa Paman Hendra pernah difitnah soal selisih setoran sebelum tutup.",
				titleId = "penerus_kios_paman",
				titleLabel = "Penerus Kios Paman",
				milestoneHintId = "story_pasang_spanduk",
				milestoneHintText = "Kabar loketmu sudah menyebar sampai pasar dan dermaga timur sungai.",
			},
		},
		{
			id = "b1_m3_jejak_kasbon",
			chapter = 1,
			order = 3,
			code = "1.3",
			title = "Modus Oknum Kasbon",
			subtitle = "Cek ciri oknum ke Pak Guru & tolak modusnya di loket",
			giverNpcId = "quest_mbak_rani",
			blipTag = "MR",
			blipColor = Color3.fromRGB(36, 178, 118),
			requiresCompleted = { "b1_m2_kabar_dermaga" },
			introDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Untung kamu cepat mampir! Tadi saya lihat pria yang dulu sering bikin Pak Hendra pusing. Warga sini menjulukinya Bang Modusan.",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Modusnya selalu sama: mencatut nama pengurus RT dan maksa minta isiin pulsa kasbon duluan saat antrean ramai.",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Coba cek dulu ke Pak Guru di SD Negeri 01 karena beliau menyimpan arsip surat edaran RT asli. Habis itu jaga loketmu, kalau Bang Modusan muncul langsung tolak tegas di meja kasir!",
				},
			},
			steps = {
				{
					id = "cek_pak_guru",
					kind = "talk_npc",
					objectiveText = "Konfirmasi ciri oknum kasbon ke Pak Guru di SD Negeri 01",
					shortObjective = "Tanya Pak Guru di SD",
					targetNpcId = "quest_pak_guru",
					waypoint = "npc",
					blipLabel = "PAK GURU",
					dialogue = {
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Betul, Nak. Pak RT tidak pernah menyuruh siapa pun ambil pulsa atau bayar tagihan pakai kasbon atas nama Balai Desa.",
						},
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Ciri orangnya gampang dikenali: bicaranya mendesak dan suka berbisik bawa-bawa nama RT. Sekarang balik ke loketmu, pastikan papan BUKA, dan tolak tegas kalau dia datang!",
						},
					},
				},
				{
					id = "tolak_bang_modusan",
					kind = "reject_fraud",
					objectiveText = "Jaga loketmu dalam keadaan BUKA dan tolak tegas Bang Modusan saat dia datang",
					shortObjective = "Tolak Bang Modusan",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
					storyCustomer = {
						archetypeId = "penipu_kasbon",
						displayName = "Bang Modusan",
						greeting = "Ssst Bang, aku suruhan Pak RT! Isiin pulsa dulu ya, catat kasbon, nanti sore dibayar!",
					},
				},
			},
			completeDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Kabar Dari Warga",
					text = "Tegas banget! Bang Modusan langsung ngeloyor pergi begitu kamu tolak di depan warga. Pak RT di Balai Desa Joglo sampai ingin ketemu kamu langsung!",
				},
			},
			completeBannerTitle = "MISI 1.3 SELESAI!",
			completeBannerSub = "Stiker 'Dilarang Kasbon' terpasang di meja loket • Pak RT mengundang ke Balai",
			reward = {
				loreId = "lore_anti_kasbon",
				loreTitle = "Gagalnya Gertakan Bang Modusan",
				loreBody = "Berkat konfirmasi Pak Guru dan ketegasan di meja kasir, modus kasbon pencatut nama RT berhasil dipatahkan di hadapan antrean warga.",
				cosmeticId = "stiker_anti_kasbon",
				cosmeticLabel = "Stiker 'Dilarang Kasbon' di meja loket",
			},
		},
		{
			id = "b1_m4_rapat_balai_rt",
			chapter = 1,
			order = 4,
			code = "1.4",
			title = "Restu Balai Warga RW 02",
			subtitle = "Penutup Bab 1 • Antar salam ke Musholla & terima Piagam RW 02",
			giverNpcId = "quest_pak_rt",
			blipTag = "RT",
			blipColor = Color3.fromRGB(234, 134, 42),
			requiresCompleted = { "b1_m3_jejak_kasbon" },
			isChapterFinale = true,
			introDialogue = {
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Silakan masuk, Nak! Saya sudah dengar kabar bagus dari Bu Tini, Pak Darto, Mbak Rani, sampai Pak Guru soal pelayanan loketmu.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Warga senang kios mulut gang hidup lagi, apalagi kamu berani menolak oknum kasbon yang dulu bikin nama kios Pamanmu sempat digosipkan miring.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Pengurus RW sudah menyiapkan Piagam Loket Andalan buatmu. Sebelum saya serahkan, tolong sampaikan salam syukuran ke Ustadz Hasyim di Musholla Al-Ikhlas dulu ya!",
				},
			},
			steps = {
				{
					id = "temui_ustadz_hasyim",
					kind = "talk_npc",
					objectiveText = "Sampaikan salam Pak RT ke Ustadz Hasyim di Musholla Agung Al-Ikhlas",
					shortObjective = "Temui Ustadz Hasyim",
					targetNpcId = "quest_ustadz_hasyim",
					waypoint = "npc",
					blipLabel = "USTADZ HASYIM",
					dialogue = {
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Waalaikumsalam, Nak. Alhamdulillah, salam Pak RT saya terima. Jamaah lansia sekitar Musholla sangat terbantu sejak kiosmu buka kembali.",
						},
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Ngomong-ngomong, semalam lampu ruko tersegel di seberang gang masjid sempat menyala. Ada mobil kota berhenti dan orang-orangnya mengukur plang toko. Kembali ke Balai Desa ya, Pak RT sudah menunggu!",
						},
					},
				},
				{
					id = "terima_piagam_rt",
					kind = "talk_npc",
					objectiveText = "Kembali ke Pak RT di Balai Desa Joglo RW 02 untuk menerima Piagam",
					shortObjective = "Kembali ke Pak RT",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Atas nama warga RW 02 Kampung Harapan, saya serahkan Piagam Loket Andalan untuk kiosmu! Pajang baik-baik di dinding belakang kasir ya.",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Oh iya, Mbak Rani di Bank barusan kirim kabar: waktu bongkar gudang arsip tahun lalu, dia menemukan map mutasi lama milik kios Paman Hendra. Temui Mbak Rani di Bank kapan pun kamu sempat menengok berkas itu!",
						},
					},
				},
			},
			completeBannerTitle = "BAB 1 SELESAI!",
			completeBannerSub = "Piagam RW 02 terpasang • Bab 2 terbuka di Mbak Rani [MR]",
			reward = {
				loreId = "lore_piagam_rw02",
				loreTitle = "Piagam Loket Andalan RW 02",
				loreBody = "Diserahkan langsung oleh Pak RT di Balai Desa Joglo. Di balik kabar gembira itu, lampu ruko tersegel seberang gang masjid mulai menyala pada malam hari dan Mbak Rani menemukan map arsip lama kios Paman Hendra.",
				titleId = "loket_andalan_rw02",
				titleLabel = "Loket Andalan RW 02",
				cosmeticId = "piagam_rw02",
				cosmeticLabel = "Piagam Apresiasi RW 02 di dinding loket",
				milestoneHintId = "story_go_qris",
				milestoneHintText = "Bab 2 terbuka! Kamu bebas jualan atau temui Mbak Rani [MR] di Bank Kampung Harapan.",
			},
		},
	},
}

-- ============================================================================
-- MODUL BAB 2: BAYANG-BAYANG RUKO SEBERANG (4 Misi Penuh)
-- ============================================================================
local Bab2: ChapterModule = {
	chapter = 2,
	tabId = "bab2",
	tabLabel = "Bab 2",
	title = "Bab 2: Bayang-Bayang Ruko Seberang",
	subtitle = "4 Misi Warga • Misteri Mutasi Lama & Pemilik Modal",
	status = "playable",
	synopsis = "Telusuri map arsip setoran lama bersama Mbak Rani, patahkan selebaran gelap di jam ramai sekolah, gagalkan bukti bayar tempelan Mas Sliwer, dan ungkap sosok Pak Surya di balik ruko tersegel.",
	missions = {
		{
			id = "b2_m1_arsip_bank",
			chapter = 2,
			order = 5,
			code = "2.1",
			title = "Selisih Arsip Setoran",
			subtitle = "Cocokkan daftar 14 resi lama dengan Ustadz Hasyim",
			giverNpcId = "quest_mbak_rani",
			blipTag = "MR",
			blipColor = Color3.fromRGB(36, 178, 118),
			requiresCompleted = { "b1_m4_rapat_balai_rt" },
			introDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Syukurlah kamu datang! Lihat map hijau dari gudang arsip tahun lalu ini: ada 14 resi listrik warga RW 02 yang disetor tunai oleh Pak Hendra sehari sebelum kiosnya tutup.",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Aneh sekali, waktu itu ada orang luar yang menyebar isu di pasar bahwa uang setoran ke-14 pelanggan ini hilang. Padahal di buku besar bank jelas tercatat LUNAS!",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Nama-nama di resi ini kebanyakan warga sepuh sekitar Musholla. Tolong tanyakan ke Ustadz Hasyim di Musholla Al-Ikhlas, lalu kembali ke sini ya!",
				},
			},
			steps = {
				{
					id = "cocokkan_ke_ustadz",
					kind = "talk_npc",
					objectiveText = "Tanyakan daftar 14 warga lansia di resi lama kepada Ustadz Hasyim",
					shortObjective = "Tanya Ustadz Hasyim",
					targetNpcId = "quest_ustadz_hasyim",
					waypoint = "npc",
					blipLabel = "USTADZ HASYIM",
					dialogue = {
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Masyaallah, saya hafal keempat belas nama ini, Nak! Itu para lansia yang tahun lalu kesulitan bayar listrik waktu musim panen gagal.",
						},
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Waktu itu listrik mereka tahu-tahu sudah lunas tanpa ada yang tahu siapa yang membayarkan. Hanya halaman rincian buku kas Pamanmu yang hilang yang bisa menjawabnya. Sampaikan ke Mbak Rani ya!",
						},
					},
				},
				{
					id = "ambil_map_arsip",
					kind = "talk_npc",
					objectiveText = "Kembali ke Mbak Rani di Bank untuk menyimpan salinan Map Arsip",
					shortObjective = "Balik ke Mbak Rani",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Berarti dugaan kita makin kuat: Pamanmu bukan menggelapkan setoran, malah diam-diam menolong warga! Simpan Map Arsip Hijau ini di meja loketmu supaya aman.",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Ngomong-ngomong, barusan Pak Guru dari SD Negeri 01 tampak cemas mencari kamu. Katanya ada selebaran aneh beredar di kalangan wali murid!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 2.1 SELESAI!",
			completeBannerSub = "Map Arsip Hijau Bank tersimpan rapi di meja loketmu",
			reward = {
				loreId = "lore_arsip_mutasi",
				loreTitle = "Empat Belas Resi yang Lunas",
				loreBody = "Arsip resmi Bank Kampung Harapan membuktikan 14 tagihan warga lansia tahun lalu telah dibayar lunas sehari sebelum kios Paman Hendra tutup, membantah isu uang hilang yang sempat beredar.",
				cosmeticId = "map_arsip_bank",
				cosmeticLabel = "Map Arsip Hijau Bank di meja loket",
			},
		},
		{
			id = "b2_m2_antrean_sore",
			chapter = 2,
			order = 6,
			code = "2.2",
			title = "Ujian Jam Sibuk Kampung",
			subtitle = "Patahkan isu selebaran gelap dengan layanan cekatan",
			giverNpcId = "quest_pak_guru",
			blipTag = "PG",
			blipColor = Color3.fromRGB(72, 152, 224),
			requiresCompleted = { "b2_m1_arsip_bank" },
			introDialogue = {
				{
					speaker = "Pak Guru",
					role = "Guru SD Negeri 01",
					text = "Lihat kertas selebaran tanpa nama yang ditempel di pagar sekolah pagi tadi, Nak. Tulisannya menyindir loket kecil mulut gang lambat dan sering salah hitung kembalian.",
				},
				{
					speaker = "Pak Guru",
					role = "Guru SD Negeri 01",
					text = "Di bawahnya tertulis kalimat promosi: 'Tunggu hadirnya Loket Modern Seberang Jalan, cepat dan bebas antre.' Wali murid jadi bertanya-tanya.",
				},
				{
					speaker = "Pak Guru",
					role = "Guru SD Negeri 01",
					text = "Cara terbaik menjawab sindiran begini bukan dengan marah, tapi bukti nyata. Pulanglah ke loketmu, layani 2 pelanggan dengan rapi sampai tuntas, lalu tanya Bu Tini siapa yang menempel selebaran itu!",
				},
			},
			steps = {
				{
					id = "layani_jam_sibuk",
					kind = "serve_customers",
					objectiveText = "Layani 2 pelanggan dengan rapi di loketmu untuk menjawab keraguan warga",
					shortObjective = "Layani 2 warga di loket",
					targetCount = 2,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
				{
					id = "tanya_saksi_bu_tini",
					kind = "talk_npc",
					objectiveText = "Temui Bu Tini di Warung Kopi untuk melacak penyebar selebaran",
					shortObjective = "Tanya Bu Tini",
					targetNpcId = "quest_bu_tini",
					waypoint = "npc",
					blipLabel = "BU TINI",
					dialogue = {
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Wali murid SD barusan lewat warung sambil memuji struk loketmu cepat dan uang kembaliannya pas! Selebaran gelap itu langsung nggak laku.",
						},
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Soal siapa yang nyebar, subuh tadi saya lihat pemuda berjaket licin turun dari mobil sedan gelap dekat ruko tersegel. Ngobrol sama saya lagi sebentar ya, gerak-gerik orang itu mencurigakan banget!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 2.2 SELESAI!",
			completeBannerSub = "Gelar 'Kasir Tangan Cepat' diraih • Warga makin percaya pada loketmu",
			reward = {
				loreId = "lore_selebaran_gelap",
				loreTitle = "Selebaran Tanpa Nama di Pagar SD",
				loreBody = "Upaya menjatuhkan reputasi loket mulut gang lewat selebaran gelap gagal total setelah warga merasakan langsung pelayanan kasir yang cepat dan jujur.",
				titleId = "kasir_tangan_cepat",
				titleLabel = "Kasir Tangan Cepat",
			},
		},
		{
			id = "b2_m3_struk_editan",
			chapter = 2,
			order = 7,
			code = "2.3",
			title = "Jebakan Bukti Bayar Palsu",
			subtitle = "Lacak Mas Sliwer lewat Pak Darto & tolak jebakannya",
			giverNpcId = "quest_bu_tini",
			blipTag = "BT",
			blipColor = Color3.fromRGB(246, 188, 52),
			requiresCompleted = { "b2_m2_antrean_sore" },
			introDialogue = {
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Nah, dengar baik-baik: pemuda berjaket licin tadi sempat beli es teh di sini, tapi matanya sibuk memotret kertas struk bekas di keranjang sampah warung!",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Pak Darto yang habis angkat joran dari sungai langsung mengenali wajahnya dari pasar kota. Katanya orang itu spesialis bikin kasir loket tekor.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Cepat tanya Pak Darto di Dermaga Sungai soal modus orang itu, lalu jaga loketmu baik-baik!",
				},
			},
			steps = {
				{
					id = "tanya_ciri_mas_sliwer",
					kind = "talk_npc",
					objectiveText = "Tanyakan modus pemuda berjaket licin kepada Pak Darto di Dermaga Sungai",
					shortObjective = "Temui Pak Darto",
					targetNpcId = "quest_pak_darto",
					waypoint = "npc",
					blipLabel = "PAK DARTO",
					dialogue = {
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Oh, si jaket licin itu julukannya Mas Sliwer! Dia suka pamer gambar bukti bayar tempelan di layar HP sambil pura-pura buru-buru minta struk atau kembalian.",
						},
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Kalau kasir lengah dan asal cetak, loketmu bisa dituduh tekor dan tidak teliti! Balik ke loketmu sekarang, pastikan BUKA, dan langsung tolak tegas begitu Mas Sliwer beraksi!",
						},
					},
				},
				{
					id = "tolak_mas_sliwer",
					kind = "reject_fraud",
					objectiveText = "Jaga loketmu dalam keadaan BUKA dan tolak tegas Mas Sliwer saat dia datang",
					shortObjective = "Tolak Mas Sliwer",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
					storyCustomer = {
						archetypeId = "penipu_kasbon",
						displayName = "Mas Sliwer",
						greeting = "Mas, ini bukti bayarnya udah masuk kok di layar HP saya, cepetan cetak struknya ya saya buru-buru!",
					},
				},
			},
			completeDialogue = {
				{
					speaker = "Bu Tini",
					role = "Kabar Dari Warung Kopi",
					text = "Haha, Mas Sliwer pucat pasi waktu kamu tolak, lalu lari terbirit-birit masuk ke pintu belakang ruko tersegel! Saya kirimkan Lampu Kerja Kuningan Pamanmu yang baru selesai diservis buat meja loketmu. Pak RT juga memanggilmu ke Balai Desa!",
				},
			},
			completeBannerTitle = "MISI 2.3 SELESAI!",
			completeBannerSub = "Lampu Kerja Kuningan menyala di meja loket • Pak RT menunggu di Balai Desa",
			reward = {
				loreId = "lore_lampu_kuningan",
				loreTitle = "Jejak Lari ke Ruko Tersegel",
				loreBody = "Mas Sliwer gagal menjebak loketmu dengan bukti bayar palsu dan kepergok kabur ke halaman belakang ruko tersegel. Lampu kerja kuningan peninggalan Paman Hendra kini menerangi meja kasirmu.",
				cosmeticId = "lampu_meja_kuningan",
				cosmeticLabel = "Lampu Kerja Kuningan di meja loket",
			},
		},
		{
			id = "b2_m4_gembok_ruko",
			chapter = 2,
			order = 8,
			code = "2.4",
			title = "Saksi di Balik Ruko Tersegel",
			subtitle = "Penutup Bab 2 • Ungkap nama pemohon izin ruko seberang jalan",
			giverNpcId = "quest_pak_rt",
			blipTag = "RT",
			blipColor = Color3.fromRGB(234, 134, 42),
			requiresCompleted = { "b2_m3_struk_editan" },
			isChapterFinale = true,
			introDialogue = {
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Pas sekali kamu tiba, Nak. Siang ini meja Balai Desa kedatangan berkas permohonan buka usaha baru untuk ruko tersegel di seberang gang masjid.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Nama pemohonnya tidak asing di telinga saya, seperti pernah tercatat dalam sengketa sewa kios lama setahun silam.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Tolong ambilkan catatan buku tamu RW tahun lalu yang dititip di lemari arsip Pak Guru SD Negeri 01, lalu bawa laporannya ke saya!",
				},
			},
			steps = {
				{
					id = "cek_arsip_pak_guru",
					kind = "talk_npc",
					objectiveText = "Periksa catatan sengketa sewa tahun lalu pada Pak Guru di SD Negeri 01",
					shortObjective = "Temui Pak Guru",
					targetNpcId = "quest_pak_guru",
					waypoint = "npc",
					blipLabel = "PAK GURU",
					dialogue = {
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Ketemu, Nak! Tertulis jelas di sini: setahun lalu seorang pemodal bernama Pak Surya datang menawar paksa kios mulut gang milik Paman Hendra untuk dijadikan cabang usahanya.",
						},
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Pamanmu menolak karena tidak mau biaya admin warga kampung dinaikkan sesuka hati. Tak lama sesudah penolakan itu, muncul gosip miring soal selisih setoran! Segera laporkan ini ke Pak RT!",
						},
					},
				},
				{
					id = "lapor_finale_bab2",
					kind = "talk_npc",
					objectiveText = "Kembali ke Pak RT di Balai Desa Joglo RW 02 membawa temuan soal Pak Surya",
					shortObjective = "Lapor ke Pak RT",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Pak Surya! Pantas saja di balik terpal ruko seberang itu tadi terlihat papan baru bertuliskan 'Loket & Koperasi Terpadu Surya Mandiri'. Semuanya mulai tersambung sekarang.",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Dan ada kabar mengejutkan satu lagi: Pak Darto baru kirim pesan dari Dermaga Sungai, dia menemukan potongan kertas tua di kotak pancing titipan Pamanmu! Temui Pak Darto di Dermaga Sungai untuk melihat potongan kertas itu!",
						},
					},
				},
			},
			completeBannerTitle = "BAB 2 SELESAI!",
			completeBannerSub = "Gelar 'Penjaga Amanah Kampung' • Bab 3 terbuka di Pak Darto [PD]",
			reward = {
				loreId = "lore_bayang_pak_surya",
				loreTitle = "Sosok di Balik Terpal Ruko",
				loreBody = "Arsip RW mengungkap bahwa Pak Surya, pemodal di balik rencana pembukaan ruko 'Surya Mandiri', pernah ditolak Paman Hendra setahun lalu saat hendak membeli paksa kios mulut gang.",
				titleId = "penjaga_amanah_kampung",
				titleLabel = "Penjaga Amanah Kampung",
				milestoneHintText = "Bab 3 terbuka! Temui Pak Darto [PD] di Dermaga Sungai untuk menyibak potongan buku kas Paman.",
			},
		},
	},
}

-- ============================================================================
-- MODUL BAB 3: NAMA BAIK PAMAN HENDRA (3 Misi Penuh + Cliffhanger ke Bab 4)
-- ============================================================================
local Bab3: ChapterModule = {
	chapter = 3,
	tabId = "bab3",
	tabLabel = "Bab 3",
	title = "Bab 3: Nama Baik Paman Hendra",
	subtitle = "3 Misi Warga • Pemulihan Nama Baik & Tantangan Baru",
	status = "playable",
	synopsis = "Satukan potongan halaman robek buku kas Paman Hendra, hadapi gertakan terakhir di depan antrean warga sebelum pengumuman resmi Balai Desa, dan terima amplop misterius berkunci RK-02 yang membuka jalan ke Bab 4.",
	missions = {
		{
			id = "b3_m1_halaman_robek",
			chapter = 3,
			order = 9,
			code = "3.1",
			title = "Potongan Buku Kas Lama",
			subtitle = "Cocokkan kertas robek dari kotak pancing Paman ke Bank & Musholla",
			giverNpcId = "quest_pak_darto",
			blipTag = "PD",
			blipColor = Color3.fromRGB(56, 168, 212),
			requiresCompleted = { "b2_m4_gembok_ruko" },
			introDialogue = {
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Sini, lihat apa yang saya temukan di dasar kotak kail tua milik Pamanmu! Waktu saya bersihkan karatnya, ada lipatan kertas bergaris yang terbungkus plastik rapat.",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Pinggiran sobekannya persis jodoh sama halaman belakang Buku Catatan Paman yang kamu simpan di meja loket sejak Bab 1!",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Di kertas ini ada angka tabungan pribadi Pamanmu dan 14 nomor pelanggan. Cepat bawa ke Mbak Rani di Bank buat dicocokkan sama arsip mutasi resmi!",
				},
			},
			steps = {
				{
					id = "verifikasi_mbak_rani",
					kind = "talk_npc",
					objectiveText = "Cocokkan potongan halaman buku kas Paman pada Mbak Rani di Bank Kampung Harapan",
					shortObjective = "Verifikasi ke Mbak Rani",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Ya ampun... angkanya cocok sampai rupiah terakhir! Tanggal penarikan tabungan pribadi Pak Hendra sama persis dengan jam pelunasan 14 resi listrik lansia itu!",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Pamanmu merobek halamannya sendiri supaya tidak ada warga lansia yang merasa berutang budi, meski beliau malah difitnah tekor oleh pesaingnya. Segera tunjukkan bukti utuh ini ke Ustadz Hasyim!",
						},
					},
				},
				{
					id = "saksi_ustadz_hasyim",
					kind = "talk_npc",
					objectiveText = "Bawa bukti pelunasan tabungan Paman kepada Ustadz Hasyim di Musholla Al-Ikhlas",
					shortObjective = "Temui Ustadz Hasyim",
					targetNpcId = "quest_ustadz_hasyim",
					waypoint = "npc",
					blipLabel = "USTADZ HASYIM",
					dialogue = {
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Alhamdulillah, akhirnya terang benderang! Kebaikan yang disembunyikan rapat-rapat oleh Pamanmu kini berbicara sendiri membela kehormatannya.",
						},
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Warga Musholla sudah mengukir Plakat Kayu 'Kios Jujur Paman Hendra' untuk dinding loketmu. Ngobrol lagi dengan saya begitu siap ya, kita kawal pengumuman resminya ke Balai Desa!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 3.1 SELESAI!",
			completeBannerSub = "Plakat Kayu 'Kios Jujur Paman Hendra' terpasang di dinding loketmu",
			reward = {
				loreId = "lore_halaman_robek_utuh",
				loreTitle = "Rahasia Halaman yang Dirobek",
				loreBody = "Potongan kertas dari kotak pancing Pak Darto menyatu sempurna dengan Buku Catatan Paman: Paman Hendra melunasi tagihan 14 warga lansia memakai tabungannya sendiri dan merobek halamannya agar sedekahnya tidak diketahui orang.",
				cosmeticId = "plakat_nama_baik_paman",
				cosmeticLabel = "Plakat Kayu 'Kios Jujur Paman Hendra' di dinding loket",
			},
		},
		{
			id = "b3_m2_sidang_warga",
			chapter = 3,
			order = 10,
			code = "3.2",
			title = "Pembuktian di Depan Antrean",
			subtitle = "Usir penagih gadungan, layani warga, & pulihkan nama Paman di Balai Desa",
			giverNpcId = "quest_ustadz_hasyim",
			blipTag = "UH",
			blipColor = Color3.fromRGB(48, 174, 114),
			requiresCompleted = { "b3_m1_halaman_robek" },
			introDialogue = {
				{
					speaker = "Ustadz Hasyim",
					role = "Pengurus Musholla Al-Ikhlas",
					text = "Nak, kabar bahwa bukti kejujuran Pamanmu sudah utuh rupanya terdengar sampai ke pihak seberang jalan. Mereka mulai panik sebelum rapat pengumuman di Balai Desa dimulai.",
				},
				{
					speaker = "Ustadz Hasyim",
					role = "Pengurus Musholla Al-Ikhlas",
					text = "Tadi ada pria berbadan besar bernama Bang Gertak berjalan menuju loketmu sambil koar-koar mau menagih 'tunggakan lama' palsu supaya antrean warga bubar.",
				},
				{
					speaker = "Ustadz Hasyim",
					role = "Pengurus Musholla Al-Ikhlas",
					text = "Kembalilah ke loketmu! Tolak gertakannya tanpa ragu, layani 2 warga berikutnya dengan tenang sebagai bukti loketmu tak tergoyahkan, lalu hadiri pengumuman Pak RT di Balai Desa!",
				},
			},
			steps = {
				{
					id = "tolak_bang_gertak",
					kind = "reject_fraud",
					objectiveText = "Jaga loketmu dalam keadaan BUKA dan tolak tegas Bang Gertak saat dia menggertak",
					shortObjective = "Tolak Bang Gertak",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
					storyCustomer = {
						archetypeId = "penipu_kasbon",
						displayName = "Bang Gertak",
						greeting = "Heh kasir baru! Kios pamanmu ini masih punya tunggakan lama, sini setor pulsa sama kas laci sekarang kalau nggak mau malu!",
					},
				},
				{
					id = "layani_warga_saksi",
					kind = "serve_customers",
					objectiveText = "Layani 2 pelanggan dengan tenang di depan antrean warga setelah Bang Gertak pergi",
					shortObjective = "Layani 2 warga di loket",
					targetCount = 2,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
				{
					id = "pengumuman_balai_rt",
					kind = "talk_npc",
					objectiveText = "Hadiri pengumuman pemulihan nama baik Paman Hendra pada Pak RT di Balai Desa",
					shortObjective = "Temui Pak RT di Balai",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Di hadapan seluruh pengurus RW 02, saya nyatakan hari ini nama baik Bapak Hendra bersih seratus persen! Warga kampung bertepuk tangan bangga melihat ketegasanmu di loket tadi!",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Eh, tunggu sebentar... Bu Tini barusan menitip pesan lewat kurir desa: ada dua pucuk surat yang baru saja tiba untukmu di Warung Kopi, salah satunya tampak ganjil. Segera temui Bu Tini ya!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 3.2 SELESAI!",
			completeBannerSub = "Nama baik Paman Hendra pulih di RW 02 • Bu Tini memegang surat misterius",
			reward = {
				loreId = "lore_pemulihan_nama_paman",
				loreTitle = "Tepuk Tangan di Balai Desa Joglo",
				loreBody = "Setelah Bang Gertak terusir di hadapan antrean warga, Pak RT secara resmi membersihkan nama baik Paman Hendra di Balai Desa RW 02.",
				titleId = "kebanggaan_kampung_harapan",
				titleLabel = "Kebanggaan Kampung Harapan",
			},
		},
		{
			id = "b3_m3_amplop_seberang_jalan",
			chapter = 3,
			order = 11,
			code = "3.3",
			title = "Surat Tanpa Perangko",
			subtitle = "Akhir Musim 1 • Kunci Kuningan RK-02 & bayang perang tarif Bab 4",
			giverNpcId = "quest_bu_tini",
			blipTag = "BT",
			blipColor = Color3.fromRGB(246, 188, 52),
			requiresCompleted = { "b3_m2_sidang_warga" },
			isChapterFinale = true,
			isSeasonCliffhanger = true,
			introDialogue = {
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Selamat ya, Nak! Ini surat pos resmi dari Pamanmu di kota. Beliau menulis betapa leganya mendengar kabar dari Pak RT, dan mempercayakan masa depan kios sepenuhnya di tanganmu.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Tapi... ada satu amplop cokelat lagi tanpa perangko yang diselipkan seseorang di kolong pintu warung subuh tadi, khusus ditujukan buat 'Kasir Kios Mulut Gang'.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Isinya berat: sebatang kunci kuningan tua bertuliskan kode RK-02 dan selembar kartu ketikan rapi! Coba bawa ke Mbak Rani di Bank, dia paling hafal kode loker aset kampung!",
				},
			},
			steps = {
				{
					id = "periksa_kunci_ke_rani",
					kind = "talk_npc",
					objectiveText = "Periksakan kunci kuningan RK-02 & kartu tanpa perangko kepada Mbak Rani di Bank",
					shortObjective = "Bawa kunci ke Mbak Rani",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Tunggu dulu... kode RK-02 di kunci kuningan ini adalah nomor kavling lama Ruko Koperasi Warga di seberang gang masjid yang tersegel lima tahun lalu!",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Dan baca isi kartunya: 'Selamat atas tepuk tangan warga RW 02. Nikmati minggu tenangmu. Pekan depan terpal Ruko RK-02 dibuka, Loket Terpadu Surya Mandiri melayani semua tagihan dengan biaya admin Rp0. Mari lihat berapa lama kios kecil Hendra bertahan. Tertanda: S.'",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Ini tantangan perang tarif terbuka dari Pak Surya! Cepat tunjukkan kunci RK-02 dan kartu ini ke Pak RT di Balai Desa!",
						},
					},
				},
				{
					id = "siaga_bab4_pak_rt",
					kind = "talk_npc",
					objectiveText = "Serahkan laporan tantangan Pak Surya & kunci RK-02 kepada Pak RT di Balai Desa",
					shortObjective = "Temui Pak RT di Balai",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Admin Rp0 untuk mematikan usaha warga kecil, lalu memonopoli koperasi kampung... persis cara Pak Surya di kecamatan sebelah! Dan entah bagaimana dia memegang duplikat kunci RK-02.",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Simpan Kotak Kunci RK-02 dan surat tantangan ini di meja loketmu, Nak. Nama baik Paman Hendra sudah kita menangkan hari ini, tapi badai sesungguhnya baru akan dimulai saat terpal ruko itu dibuka!",
						},
						{
							speaker = "Pak RT",
							role = "Akhir Musim 1 - Bersambung ke Bab 4",
							text = "Teruskan usahamu, perkuat loket dan kepercayaan pelangganmu. Begitu pintu Ruko Surya Mandiri dibuka pekan depan, satu Kampung Harapan berdiri di belakangmu!",
						},
					},
				},
			},
			completeBannerTitle = "AKHIR MUSIM 1 • BERSAMBUNG KE BAB 4",
			completeBannerSub = "Kotak Kunci RK-02 tersimpan di meja loket • Badai Ruko Seberang segera dimulai",
			reward = {
				loreId = "lore_cliffhanger_rk02",
				loreTitle = "Kunci RK-02 & Tantangan Admin Rp0",
				loreBody = "Tepat setelah nama baik Paman Hendra pulih, sepucuk amplop tanpa perangko berisi kunci kuningan RK-02 dan pesan berinisial 'S.' tiba: Pak Surya siap membuka Ruko Surya Mandiri di seberang jalan dengan perang tarif admin Rp0. Kisah berlanjut ke Bab 4!",
				titleId = "pemegang_kunci_rk02",
				titleLabel = "Pemegang Kunci RK-02",
				cosmeticId = "kotak_kunci_rk02",
				cosmeticLabel = "Kotak Kunci RK-02 & Amplop Tantangan di meja loket",
				milestoneHintText = "Akhir Musim 1 - Bersambung ke Bab 4! Kamu bebas terus mengembangkan loket sambil menanti terbukanya Ruko RK-02.",
			},
		},
	},
}

-- ============================================================================
-- PERAKITAN MODULAR BAB (Tambahkan Bab4 di daftar ini pada update berikutnya)
-- ============================================================================
local CHAPTER_MODULES: { ChapterModule } = {
	Bab1,
	Bab2,
	Bab3,
}

local MISSIONS: { MissionDef } = {}
local MISSION_BY_ID: { [string]: MissionDef } = {}
local CHAPTERS: { ChapterDef } = {}
local CHAPTER_BY_NUM: { [number]: ChapterDef } = {}

for _, chMod in ipairs(CHAPTER_MODULES) do
	local mIds: { string } = {}
	for _, m in ipairs(chMod.missions) do
		table.insert(MISSIONS, m)
		MISSION_BY_ID[m.id] = m
		table.insert(mIds, m.id)
	end
	local chDef: ChapterDef = {
		chapter = chMod.chapter,
		tabId = chMod.tabId,
		tabLabel = chMod.tabLabel,
		title = chMod.title,
		subtitle = chMod.subtitle,
		status = chMod.status,
		synopsis = chMod.synopsis,
		missionIds = mIds,
	}
	table.insert(CHAPTERS, chDef)
	CHAPTER_BY_NUM[chDef.chapter] = chDef
end

StoryConfig.ChapterModules = CHAPTER_MODULES
StoryConfig.Chapters = CHAPTERS
StoryConfig.ChapterByNumber = CHAPTER_BY_NUM
StoryConfig.Missions = MISSIONS
StoryConfig.MissionById = MISSION_BY_ID

StoryConfig.Titles = {
	penerus_kios_paman = "Penerus Kios Paman",
	loket_andalan_rw02 = "Loket Andalan RW 02",
	kasir_tangan_cepat = "Kasir Tangan Cepat",
	penjaga_amanah_kampung = "Penjaga Amanah Kampung",
	kebanggaan_kampung_harapan = "Kebanggaan Kampung Harapan",
	pemegang_kunci_rk02 = "Pemegang Kunci RK-02",
}

StoryConfig.TitlePriorityOrder = {
	"pemegang_kunci_rk02",
	"kebanggaan_kampung_harapan",
	"penjaga_amanah_kampung",
	"kasir_tangan_cepat",
	"loket_andalan_rw02",
	"penerus_kios_paman",
}

StoryConfig.Cosmetics = {
	cangkir_bu_tini = "Cangkir Kopi & Buku Paman",
	stiker_anti_kasbon = "Stiker Dilarang Kasbon",
	piagam_rw02 = "Piagam Apresiasi RW 02",
	map_arsip_bank = "Map Arsip Hijau Bank",
	lampu_meja_kuningan = "Lampu Kerja Kuningan",
	plakat_nama_baik_paman = "Plakat Kios Jujur Paman Hendra",
	kotak_kunci_rk02 = "Kotak Kunci Kuningan RK-02",
}

-- ============================================================================
-- FONDASI EKSTENSI BAB 4+: CAST REGISTRY, RELATIONSHIPS, & CONFLICT SEEDS
-- ============================================================================
StoryConfig.CastRegistry = {
	quest_bu_tini = {
		id = "quest_bu_tini",
		displayName = "Bu Tini",
		presence = "world_npc",
		roleTitle = "Pemilik Warung Kopi",
		affiliation = "Warung Kopi Mulut Gang",
		bio = "Sahabat ngopi pagi Paman Hendra yang menyimpan buku catatan lama dan selalu paling cepat menangkap gerak-gerik orang asing di jalan utama.",
		debutChapter = 1,
	},
	quest_mbak_rani = {
		id = "quest_mbak_rani",
		displayName = "Mbak Rani",
		presence = "world_npc",
		roleTitle = "Staf Bank Kampung Harapan",
		affiliation = "Bank Kampung Harapan",
		bio = "Mantan murid SD Pak Guru yang kini mengurus mutasi setoran dan penukaran pecahan kecil loket warga RW 02.",
		debutChapter = 1,
	},
	quest_pak_darto = {
		id = "quest_pak_darto",
		displayName = "Pak Darto",
		presence = "world_npc",
		roleTitle = "Pemancing Dermaga Sungai",
		affiliation = "Warga Timur Sungai & Pasar",
		bio = "Teman memancing Paman Hendra yang menghubungkan kabar loket mulut gang ke warga pasar serta menyimpan kotak pancing tua milik Paman.",
		debutChapter = 1,
	},
	quest_pak_guru = {
		id = "quest_pak_guru",
		displayName = "Pak Guru",
		presence = "world_npc",
		roleTitle = "Guru SD Negeri 01",
		affiliation = "SD Negeri 01 Kampung Harapan",
		bio = "Pendidik senior kampung yang rajin mengarsipkan surat edaran resmi dan buku tamu sengketa RW.",
		debutChapter = 1,
	},
	quest_ustadz_hasyim = {
		id = "quest_ustadz_hasyim",
		displayName = "Ustadz Hasyim",
		presence = "world_npc",
		roleTitle = "Pengurus Musholla Al-Ikhlas",
		affiliation = "Musholla Agung Al-Ikhlas",
		bio = "Tokoh panutan warga dan pelindung jamaah lansia yang menjadi saksi ketulusan diam-diam Paman Hendra.",
		debutChapter = 1,
	},
	quest_pak_rt = {
		id = "quest_pak_rt",
		displayName = "Pak RT",
		presence = "world_npc",
		roleTitle = "Ketua RT • Balai Desa RW 02",
		affiliation = "Balai Desa Joglo RW 02",
		bio = "Pemimpin warga RW 02 yang berhati-hati menimbang izin ruko baru demi melindungi usaha kecil warga kampung.",
		debutChapter = 1,
	},
	paman_hendra = {
		id = "paman_hendra",
		displayName = "Paman Hendra",
		presence = "offscreen_anchor",
		roleTitle = "Pendiri Kios Listrik Mulut Gang",
		affiliation = "Keluarga Pemain",
		bio = "Perintis loket pertama RW 02 yang menalangi tagihan 14 lansia dari tabungannya sendiri sebelum pindah ke kota dan menitipkan kunci kios kepada pemain.",
		debutChapter = 1,
	},
	pak_surya = {
		id = "pak_surya",
		displayName = "Pak Surya ('S.')",
		presence = "offscreen_anchor",
		roleTitle = "Pemodal Loket & Koperasi Surya Mandiri",
		affiliation = "Ruko Tersegel RK-02 Seberang Gang Masjid",
		bio = "Pemodal luar yang pernah ditolak saat menawar paksa kios Paman Hendra, kini bersiap membuka Ruko RK-02 dengan strategi perang tarif admin Rp0 di Bab 4.",
		debutChapter = 2,
	},
	bang_modusan = {
		id = "bang_modusan",
		displayName = "Bang Modusan",
		presence = "story_customer",
		roleTitle = "Oknum Kasbon Pencatut RT",
		affiliation = "Pengganggu Lepas",
		bio = "Penipu receh yang suka membisikkan nama pengurus RT untuk meminta kasbon pulsa di tengah antrean ramai.",
		debutChapter = 1,
	},
	mas_sliwer = {
		id = "mas_sliwer",
		displayName = "Mas Sliwer",
		presence = "story_customer",
		roleTitle = "Pemalsu Tangkapan Bukti Bayar",
		affiliation = "Suruhan Ruko Seberang",
		bio = "Pemuda berjaket licin yang memotret struk bekas untuk menjebak kasir loket dan kepergok kabur ke halaman belakang Ruko RK-02.",
		debutChapter = 2,
	},
	bang_gertak = {
		id = "bang_gertak",
		displayName = "Bang Gertak",
		presence = "story_customer",
		roleTitle = "Penagih Tunggakan Gadungan",
		affiliation = "Suruhan Pak Surya",
		bio = "Penggertak berbadan besar yang dikirim menjelang sidang Balai Desa untuk mengacaukan antrean loket pemain.",
		debutChapter = 3,
	},
} :: { [string]: CastEntry }

StoryConfig.Relationships = {
	{
		fromId = "paman_hendra",
		toId = "quest_bu_tini",
		relation = "sahabat_lama",
		notes = "Menitipkan Buku Catatan Pelanggan Lama di Warung Kopi Bu Tini sebelum pindah ke kota.",
	},
	{
		fromId = "paman_hendra",
		toId = "quest_pak_darto",
		relation = "kawan_pancing",
		notes = "Menitipkan kotak umpan tua yang ternyata menyimpan potongan halaman robek buku kas asli.",
	},
	{
		fromId = "quest_pak_guru",
		toId = "quest_mbak_rani",
		relation = "guru_dan_mantan_murid",
		notes = "Saling mencocokkan arsip buku tamu RW dan mutasi Bank Kampung Harapan.",
	},
	{
		fromId = "pak_surya",
		toId = "paman_hendra",
		relation = "pesaing_lama",
		notes = "Tawaran paksa Pak Surya membeli kios mulut gang tahun lalu ditolak Paman Hendra demi menjaga tarif warga tetap wajar.",
	},
	{
		fromId = "pak_surya",
		toId = "mas_sliwer",
		relation = "pemberi_order_gelap",
		notes = "Mas Sliwer menyebar selebaran gelap di SD dan kabur ke pintu belakang Ruko RK-02 setelah ditolak pemain.",
	},
	{
		fromId = "pak_surya",
		toId = "quest_pak_rt",
		relation = "pemohon_izin_ruko",
		notes = "Mengajukan pembukaan Ruko RK-02 bernama Surya Mandiri sambil mengirim tantangan perang tarif admin Rp0.",
	},
} :: { RelationshipEdge }

StoryConfig.ConflictSeeds = {
	{
		id = "seed_halaman_robek_paman",
		plantedInMissionId = "b1_m1_kopi_bu_tini",
		payoffStatus = "resolved_season1",
		summary = "Halaman belakang Buku Catatan Paman robek separuh dan sempat memicu fitnah selisih uang setoran 14 warga lansia.",
		bab4Hook = "Keteladanan Paman Hendra menjadi modal kepercayaan utama warga RW 02 saat menghadapi promo agresif Pak Surya.",
	},
	{
		id = "seed_ruko_tersegel_rk02",
		plantedInMissionId = "b1_m4_rapat_balai_rt",
		payoffStatus = "active_cliffhanger_bab4",
		summary = "Lampu ruko tersegel seberang gang masjid menyala malam-malam, lalu terungkap milik koperasi lama berkode kavling RK-02 yang diklaim Pak Surya.",
		bab4Hook = "Bab 4 akan membongkar bagaimana Pak Surya memperoleh duplikat kunci RK-02 dan hak sewa koperasi desa lima tahun silam.",
	},
	{
		id = "seed_perang_tarif_admin_nol",
		plantedInMissionId = "b3_m3_amplop_seberang_jalan",
		payoffStatus = "active_cliffhanger_bab4",
		summary = "Surat tanpa perangko berinisial 'S.' menantang loket pemain dengan promo biaya admin Rp0 di Ruko Surya Mandiri pekan depan.",
		bab4Hook = "Bab 4 mempertemukan kualitas layanan tulus & kecepatan loket pemain melawan bakar uang sementara milik Loket Terpadu Surya Mandiri.",
	},
	{
		id = "seed_jaringan_oknum_seberang",
		plantedInMissionId = "b2_m3_struk_editan",
		payoffStatus = "active_cliffhanger_bab4",
		summary = "Mas Sliwer dan Bang Gertak terbukti bukan penipu tunggal, melainkan suruhan yang berlindung di balik halaman Ruko RK-02.",
		bab4Hook = "Bab 4 menghadirkan modus gangguan baru serta pilihan apakah mantan pesuruh lokal akan berbalik menjadi saksi bagi RW 02.",
	},
} :: { ConflictSeed }

-- ============================================================================
-- HELPER KUERI CERITA & VALIDASI GRAF OTOMATIS
-- ============================================================================
function StoryConfig.getNpc(npcId: string): QuestNpcSpec?
	if typeof(npcId) ~= "string" then
		return nil
	end
	return NPCS[npcId]
end

function StoryConfig.getMission(missionId: string): MissionDef?
	if typeof(missionId) ~= "string" then
		return nil
	end
	return MISSION_BY_ID[missionId]
end

function StoryConfig.getStep(missionId: string, stepIndex: number): MissionStep?
	local m = StoryConfig.getMission(missionId)
	if not m then
		return nil
	end
	return m.steps[stepIndex]
end

function StoryConfig.getChapter(chapterNum: number): ChapterDef?
	return CHAPTER_BY_NUM[chapterNum]
end

function StoryConfig.getChapterMissions(chapterNum: number): { MissionDef }
	local out: { MissionDef } = {}
	local ch = CHAPTER_BY_NUM[chapterNum]
	if not ch then
		return out
	end
	for _, mId in ipairs(ch.missionIds) do
		local m = MISSION_BY_ID[mId]
		if m then
			table.insert(out, m)
		end
	end
	return out
end

function StoryConfig.isChapterComplete(chapterNum: number, completedMissions: { [string]: boolean }?): boolean
	if typeof(completedMissions) ~= "table" then
		return false
	end
	local ch = CHAPTER_BY_NUM[chapterNum]
	if not ch or #ch.missionIds == 0 then
		return false
	end
	for _, mId in ipairs(ch.missionIds) do
		if completedMissions[mId] ~= true then
			return false
		end
	end
	return true
end

function StoryConfig.isBab1Complete(completedMissions: { [string]: boolean }?): boolean
	return StoryConfig.isChapterComplete(1, completedMissions)
end

function StoryConfig.isSeason1Complete(completedMissions: { [string]: boolean }?): boolean
	for _, ch in ipairs(CHAPTERS) do
		if not StoryConfig.isChapterComplete(ch.chapter, completedMissions) then
			return false
		end
	end
	return #CHAPTERS > 0
end

-- Menghitung bab aktif pemain secara deterministik dari daftar misi yang sudah selesai
-- (tanpa mereset progres pemain yang sedang di tengah Bab 1, Bab 2, atau Bab 3).
function StoryConfig.computeCurrentChapter(completedMissions: { [string]: boolean }?, activeMissionId: string?): number
	if typeof(activeMissionId) == "string" and activeMissionId ~= "" then
		local activeM = MISSION_BY_ID[activeMissionId]
		if activeM then
			return activeM.chapter
		end
	end
	local done = if typeof(completedMissions) == "table" then completedMissions else {}
	local highestChapter = 1
	for _, ch in ipairs(CHAPTERS) do
		if not StoryConfig.isChapterComplete(ch.chapter, done) then
			return ch.chapter
		end
		highestChapter = ch.chapter
	end
	return highestChapter
end

function StoryConfig.getNpcIdleText(npcId: string, completedMissions: { [string]: boolean }?): string
	local spec = StoryConfig.getNpc(npcId)
	if not spec then
		return ""
	end
	if StoryConfig.isSeason1Complete(completedMissions) then
		return spec.idleAfterSeason1
	elseif StoryConfig.isChapterComplete(2, completedMissions) then
		return spec.idleAfterBab2
	elseif StoryConfig.isChapterComplete(1, completedMissions) then
		return spec.idleAfterBab1
	end
	return spec.idleDuringBab1
end

function StoryConfig.getBestUnlockedTitleLabel(unlockedTitles: { [string]: boolean }?): string
	if typeof(unlockedTitles) == "table" then
		for _, tId in ipairs(StoryConfig.TitlePriorityOrder) do
			if unlockedTitles[tId] == true and StoryConfig.Titles[tId] then
				return "Gelar: " .. StoryConfig.Titles[tId]
			end
		end
	end
	return "Pendatang Baru Kampung"
end

function StoryConfig.getAvailableMissionIds(
	prologueDone: boolean,
	activeMissionId: string,
	completedMissions: { [string]: boolean }?
): { string }
	local out: { string } = {}
	if not prologueDone or activeMissionId ~= "" then
		return out
	end
	local done = completedMissions or {}
	for _, m in ipairs(MISSIONS) do
		if done[m.id] ~= true then
			local ready = true
			for _, reqId in ipairs(m.requiresCompleted) do
				if done[reqId] ~= true then
					ready = false
					break
				end
			end
			if ready then
				table.insert(out, m.id)
			end
		end
	end
	return out
end

-- Pemeriksa konsistensi terprogram untuk seluruh graf cerita (bab, prasyarat DAG, NPC, langkah, reward, cliffhanger).
function StoryConfig.validateGraph(): (boolean, { string }, { [string]: any })
	local errors: { string } = {}
	local seenMissionIds: { [string]: boolean } = {}
	local seenCodes: { [string]: boolean } = {}
	local seenLoreIds: { [string]: boolean } = {}
	local cliffhangerCount = 0

	if #CHAPTERS < 3 then
		table.insert(errors, "Jumlah bab playable kurang dari 3")
	end

	for idx, ch in ipairs(CHAPTERS) do
		if ch.chapter ~= idx then
			table.insert(errors, string.format("Nomor bab tidak berurutan pada indeks %d (dapat %s)", idx, tostring(ch.chapter)))
		end
		if (ch :: any).status ~= "playable" then
			table.insert(errors, string.format("Bab %d bukan status playable", ch.chapter))
		end
		if #ch.missionIds == 0 then
			table.insert(errors, string.format("Bab %d tidak memiliki misi", ch.chapter))
		end
	end

	for idx, m in ipairs(MISSIONS) do
		if seenMissionIds[m.id] then
			table.insert(errors, "Duplikasi mission.id: " .. tostring(m.id))
		end
		seenMissionIds[m.id] = true

		if seenCodes[m.code] then
			table.insert(errors, "Duplikasi mission.code: " .. tostring(m.code))
		end
		seenCodes[m.code] = true

		if m.order ~= idx then
			table.insert(errors, string.format("Urutan order misi %s (%d) tidak sama dengan indeks %d", m.id, m.order, idx))
		end

		if not CHAPTER_BY_NUM[m.chapter] then
			table.insert(errors, string.format("Misi %s merujuk bab tidak valid: %s", m.id, tostring(m.chapter)))
		end

		if not NPCS[m.giverNpcId] then
			table.insert(errors, string.format("Misi %s merujuk giverNpcId tidak dikenal: %s", m.id, tostring(m.giverNpcId)))
		end

		if #m.introDialogue == 0 then
			table.insert(errors, string.format("Misi %s tidak memiliki introDialogue", m.id))
		end

		if #m.steps == 0 then
			table.insert(errors, string.format("Misi %s tidak memiliki langkah (steps)", m.id))
		end

		for sIdx, st in ipairs(m.steps) do
			if st.kind == "talk_npc" then
				if not st.targetNpcId or not NPCS[st.targetNpcId] then
					table.insert(errors, string.format("Misi %s step %d talk_npc memiliki targetNpcId tidak valid", m.id, sIdx))
				end
				if st.waypoint ~= "npc" then
					table.insert(errors, string.format("Misi %s step %d talk_npc wajib waypoint='npc'", m.id, sIdx))
				end
				if not st.dialogue or #st.dialogue == 0 then
					table.insert(errors, string.format("Misi %s step %d talk_npc tidak memiliki dialog", m.id, sIdx))
				end
			elseif st.kind == "serve_customers" then
				if not st.targetCount or st.targetCount < 1 then
					table.insert(errors, string.format("Misi %s step %d serve_customers wajib targetCount >= 1", m.id, sIdx))
				end
				if st.waypoint ~= "own_plot" then
					table.insert(errors, string.format("Misi %s step %d serve_customers wajib waypoint='own_plot'", m.id, sIdx))
				end
			elseif st.kind == "reject_fraud" then
				if not st.storyCustomer or st.storyCustomer.archetypeId == "" or st.storyCustomer.displayName == "" then
					table.insert(errors, string.format("Misi %s step %d reject_fraud wajib punya storyCustomer lengkap", m.id, sIdx))
				end
				if st.waypoint ~= "own_plot" then
					table.insert(errors, string.format("Misi %s step %d reject_fraud wajib waypoint='own_plot'", m.id, sIdx))
				end
			else
				table.insert(errors, string.format("Misi %s step %d memiliki kind tidak dikenal: %s", m.id, sIdx, tostring(st.kind)))
			end
		end

		if not m.reward or m.reward.loreId == "" or m.reward.loreTitle == "" or m.reward.loreBody == "" then
			table.insert(errors, string.format("Misi %s memiliki reward lore tidak lengkap", m.id))
		else
			if seenLoreIds[m.reward.loreId] then
				table.insert(errors, "Duplikasi loreId: " .. m.reward.loreId)
			end
			seenLoreIds[m.reward.loreId] = true
		end

		if m.reward and m.reward.titleId and not StoryConfig.Titles[m.reward.titleId] then
			table.insert(errors, string.format("Misi %s merujuk titleId tidak terdaftar: %s", m.id, m.reward.titleId))
		end
		if m.reward and m.reward.cosmeticId and not StoryConfig.Cosmetics[m.reward.cosmeticId] then
			table.insert(errors, string.format("Misi %s merujuk cosmeticId tidak terdaftar: %s", m.id, m.reward.cosmeticId))
		end

		if m.isSeasonCliffhanger == true then
			cliffhangerCount += 1
		end
	end

	-- Cek prasyarat ada dan bebas siklus / yatim dengan simulasi penyelesaian dari awal sampai akhir
	for _, m in ipairs(MISSIONS) do
		for _, reqId in ipairs(m.requiresCompleted) do
			if not MISSION_BY_ID[reqId] then
				table.insert(errors, string.format("Misi %s bergantung pada prasyarat tidak dikenal: %s", m.id, tostring(reqId)))
			end
		end
	end

	local simDone: { [string]: boolean } = {}
	local simWalkOrder: { string } = {}
	local maxPasses = #MISSIONS + 2
	for _ = 1, maxPasses do
		local avail = StoryConfig.getAvailableMissionIds(true, "", simDone)
		if #avail == 0 then
			break
		end
		for _, nextId in ipairs(avail) do
			simDone[nextId] = true
			table.insert(simWalkOrder, nextId)
		end
	end

	if #simWalkOrder ~= #MISSIONS then
		table.insert(
			errors,
			string.format("Graf prasyarat macet/siklus: hanya %d dari %d misi dapat dicapai dari Prolog", #simWalkOrder, #MISSIONS)
		)
	end

	local lastMission = MISSIONS[#MISSIONS]
	if not lastMission or lastMission.isSeasonCliffhanger ~= true then
		table.insert(errors, "Misi penutup Musim 1 wajib bertanda isSeasonCliffhanger = true")
	end
	if cliffhangerCount ~= 1 then
		table.insert(errors, string.format("Tepat 1 misi wajib bertanda isSeasonCliffhanger, ditemukan %d", cliffhangerCount))
	end

	-- Cek CastRegistry, Relationships, dan ConflictSeeds
	for _, edge in ipairs(StoryConfig.Relationships) do
		if not StoryConfig.CastRegistry[edge.fromId] then
			table.insert(errors, "Relationships.fromId tidak ada di CastRegistry: " .. tostring(edge.fromId))
		end
		if not StoryConfig.CastRegistry[edge.toId] then
			table.insert(errors, "Relationships.toId tidak ada di CastRegistry: " .. tostring(edge.toId))
		end
	end

	local activeHooks = 0
	for _, seed in ipairs(StoryConfig.ConflictSeeds) do
		if not MISSION_BY_ID[seed.plantedInMissionId] then
			table.insert(errors, "ConflictSeed merujuk misi tidak dikenal: " .. tostring(seed.plantedInMissionId))
		end
		if seed.payoffStatus == "active_cliffhanger_bab4" then
			activeHooks += 1
		end
	end
	if activeHooks < 2 then
		table.insert(errors, "ConflictSeeds wajib memiliki minimal 2 benih aktif menuju Bab 4")
	end

	return #errors == 0, errors, {
		chapterCount = #CHAPTERS,
		missionCount = #MISSIONS,
		reachableCount = #simWalkOrder,
		castCount = (function()
			local n = 0
			for _ in pairs(StoryConfig.CastRegistry) do
				n += 1
			end
			return n
		end)(),
		relationshipCount = #StoryConfig.Relationships,
		conflictSeedCount = #StoryConfig.ConflictSeeds,
		seasonCliffhangerLabel = StoryConfig.SEASON_CLIFFHANGER_LABEL,
	}
end

return table.freeze(StoryConfig)
end)()

local StoryConfigWithDummyBab4 = (function()
-- (embedded verbatim from src/shared/Config/StoryConfig.luau)
-- StoryConfig.luau
-- Konfigurasi cerita utama model GTA untuk Tycoon Loket PPOB (Musim 1 Penuh: Prolog + Bab 1 + Bab 2 + Bab 3):
-- - Prolog ("Kunci Kios Paman"): 3 shot sinematik ringan (bisa dilewati) yang menyambung ke OpeningService.
-- - 6 tokoh QuestNPCs kanonis di Kampung Harapan RW 02 (koordinat tetap untuk blip dunia walau StreamingEnabled).
-- - Struktur modular per bab (Bab1, Bab2, Bab3) sehingga penambahan Bab 4+ di pembaruan berikutnya tidak memerlukan
--   perombakan StoryService / StoryController / StoryUI.
-- - CastRegistry, Relationships, ConflictSeeds, dan StoryConfig.validateGraph() untuk menjaga keutuhan graf cerita.
-- - Akhir Bab 3 menyelesaikan busur Musim 1 (nama baik Paman Hendra pulih) sekaligus menggantung secara jelas
--   (cliffhanger Kunci Kuningan RK-02 & tantangan perang tarif Pak Surya menuju Bab 4).
-- Catatan keras: TIDAK ADA hadiah uang/reputasi baru; semua hadiah murni naratif & kosmetik 3D lokal di loket.

export type DialogueLine = {
	speaker: string,
	role: string,
	text: string,
}

export type PrologShot = {
	id: string,
	duration: number,
	focusKind: "bundaran" | "plot_facade" | "gang_entrance",
	fov: number,
	speaker: string,
	caption: string,
}

export type QuestNpcSpec = {
	id: string,
	displayName: string,
	shortTag: string,
	roleTitle: string,
	landmark: string,
	worldPos: Vector3,
	blipColor: Color3,
	idleBeforeBab1: string,
	idleDuringBab1: string,
	idleAfterBab1: string,
	idleAfterBab2: string,
	idleAfterSeason1: string,
}

export type StoryCustomerSpec = {
	archetypeId: string,
	displayName: string,
	greeting: string,
}

export type MissionStep = {
	id: string,
	kind: "talk_npc" | "serve_customers" | "reject_fraud",
	objectiveText: string,
	shortObjective: string,
	targetNpcId: string?,
	targetCount: number?,
	waypoint: "npc" | "own_plot",
	blipLabel: string?,
	dialogue: { DialogueLine }?,
	storyCustomer: StoryCustomerSpec?,
}

export type NarrativeReward = {
	loreId: string,
	loreTitle: string,
	loreBody: string,
	titleId: string?,
	titleLabel: string?,
	cosmeticId: string?,
	cosmeticLabel: string?,
	milestoneHintId: string?,
	milestoneHintText: string?,
}

export type MissionDef = {
	id: string,
	chapter: number,
	order: number,
	code: string,
	title: string,
	subtitle: string,
	giverNpcId: string,
	blipTag: string,
	blipColor: Color3,
	requiresCompleted: { string },
	introDialogue: { DialogueLine },
	steps: { MissionStep },
	completeDialogue: { DialogueLine }?,
	completeBannerTitle: string,
	completeBannerSub: string,
	isChapterFinale: boolean?,
	isSeasonCliffhanger: boolean?,
	reward: NarrativeReward,
}

export type ChapterModule = {
	chapter: number,
	tabId: string,
	tabLabel: string,
	title: string,
	subtitle: string,
	status: "playable",
	synopsis: string,
	missions: { MissionDef },
}

export type ChapterDef = {
	chapter: number,
	tabId: string,
	tabLabel: string,
	title: string,
	subtitle: string,
	status: "playable",
	synopsis: string,
	missionIds: { string },
}

export type CastEntry = {
	id: string,
	displayName: string,
	presence: "world_npc" | "story_customer" | "offscreen_anchor",
	roleTitle: string,
	affiliation: string,
	bio: string,
	debutChapter: number,
}

export type RelationshipEdge = {
	fromId: string,
	toId: string,
	relation: string,
	notes: string,
}

export type ConflictSeed = {
	id: string,
	plantedInMissionId: string,
	payoffStatus: "resolved_season1" | "active_cliffhanger_bab4",
	summary: string,
	bab4Hook: string,
}

local StoryConfig = {}

StoryConfig.MAX_INTERACT_DISTANCE = 16.0
StoryConfig.ACTION_RATE_LIMIT_SEC = 0.35
StoryConfig.STORY_CUSTOMER_REQUEUE_COOLDOWN_SEC = 28.0
StoryConfig.STORY_CUSTOMER_ABANDON_COOLDOWN_SEC = 90.0

StoryConfig.SEASON_NUMBER = 1
StoryConfig.NEXT_CHAPTER_NUMBER = 4
StoryConfig.SEASON_CLIFFHANGER_LABEL = "Akhir Musim 1 - Bersambung ke Bab 4"
StoryConfig.SEASON_CLIFFHANGER_TRACKER_TAG = "AKHIR MUSIM 1"
StoryConfig.SEASON_CLIFFHANGER_TRACKER_GOAL = "Bersambung ke Bab 4"

-- Adegan pembuka singkat (~13 detik total, 3 shot) yang selalu bisa dilewati sejak detik ke-0.
StoryConfig.Prolog = {
	title = "PROLOG • KUNCI KIOS PAMAN",
	shots = {
		{
			id = "shot_bundaran",
			duration = 4.4,
			focusKind = "bundaran",
			fov = 44,
			speaker = "SURAT PAMAN HENDRA",
			caption = "Kampung Harapan, RW 02. Setahun kios bayar listrik milik Paman tutup, warga jadi repot harus jauh-jauh ke kota.",
		},
		{
			id = "shot_loket",
			duration = 4.5,
			focusKind = "plot_facade",
			fov = 38,
			speaker = "SURAT PAMAN HENDRA",
			caption = "“Kunci kios di mulut gang Paman titip ke kamu. PC tabung sama printer 9-pin-nya masih kuat buat bantu warga.”",
		},
		{
			id = "shot_gang",
			duration = 4.1,
			focusKind = "gang_entrance",
			fov = 40,
			speaker = "HARI PERTAMA",
			caption = "Baru juga buka pintu, Bu Sari sudah celingukan di mulut gang. Yuk samperin dulu, habis itu kamu bebas atur loket!",
		},
	} :: { PrologShot },
	afterPrologueToast = "Prolog beres! Kamu bebas jualan, keliling kampung, atau temui Bu Tini [BT] di Warung Kopi buat mulai Bab 1.",
}

-- 6 tokoh QuestNPCs yang berdiri di Workspace.Map.QuestNPCs (koordinat kanonis Stage 0).
local NPCS: { [string]: QuestNpcSpec } = {
	quest_bu_tini = {
		id = "quest_bu_tini",
		displayName = "Bu Tini",
		shortTag = "BT",
		roleTitle = "Pemilik Warung Kopi",
		landmark = "Warung Kopi Bu Tini",
		worldPos = Vector3.new(52.0, 0.28, 19.2),
		blipColor = Color3.fromRGB(246, 188, 52),
		idleBeforeBab1 = "Eh, keponakannya Pak Hendra ya? Layani dulu pelanggan pertamamu, nanti mampir ngopi sini ya!",
		idleDuringBab1 = "Semangat terus jaga loketnya! Kalau capek, mampir duduk di bangku warung sini aja.",
		idleAfterBab1 = "Kopi hangat selalu siap buat loket andalan RW 02! Eh, Mbak Rani di Bank tadi bilang nemu arsip lama kios Pamanmu lho.",
		idleAfterBab2 = "Lampu kuningan Pamanmu sudah nyala terang di meja loket ya? Kabarnya Pak Darto di Dermaga juga nemu kertas penting!",
		idleAfterSeason1 = "Tiap subuh saya sekarang ikut mengawasi ruko seberang jalan itu. Tenang saja, pelanggan setia warung ini tetap dukung loketmu saat ruko itu buka nanti!",
	},
	quest_mbak_rani = {
		id = "quest_mbak_rani",
		displayName = "Mbak Rani",
		shortTag = "MR",
		roleTitle = "Staf Bank Kampung Harapan",
		landmark = "Bank Kampung Harapan",
		worldPos = Vector3.new(46.2, 0.65, 75.8),
		blipColor = Color3.fromRGB(36, 178, 118),
		idleBeforeBab1 = "Halo! Kalau nanti laci kasirmu kehabisan uang kecil, teras bank ini selalu siap buat tukar receh ya.",
		idleDuringBab1 = "Pelayanan loketmu makin lancar kelihatannya. Jangan lupa cek stok pecahan 1.000 sama 5.000 di laci ya!",
		idleAfterBab1 = "Selamat atas Piagam RW 02! Kebetulan saya baru merapikan arsip setoran tahun lalu, mampir ke Bank kalau siap lanjut ya.",
		idleAfterBab2 = "Nama Pak Surya di berkas izin ruko seberang itu bikin saya waspada. Kalau Pak Darto nemu bukti tambahan, bawa ke saya ya!",
		idleAfterSeason1 = "Kunci RK-02 dan surat tantangan tarif admin Rp0 dari Pak Surya masih saya catat di buku pengawasan bank. Kita hadapi sama-sama saat terpal ruko itu dibuka!",
	},
	quest_pak_darto = {
		id = "quest_pak_darto",
		displayName = "Pak Darto",
		shortTag = "PD",
		roleTitle = "Pemancing Dermaga Sungai",
		landmark = "Dermaga Pancing Sungai",
		worldPos = Vector3.new(240.0, 0.85, 12.2),
		blipColor = Color3.fromRGB(56, 168, 212),
		idleBeforeBab1 = "Ikan sungai pagi ini lumayan tenang. Beresin dulu urusan loket pertamamu, nanti mampir dermaga sini!",
		idleDuringBab1 = "Wah, jalan-jalan sampai pinggir kali juga? Angin sawah di sini memang paling enak buat rehat sebentar.",
		idleAfterBab1 = "Dari seberang sungai aja warga sudah hafal nama loketmu sekarang. Mantap betul penerus Pak Hendra!",
		idleAfterBab2 = "Pas beres-beres kotak umpan tua titipan Pamanmu, saya nemu lipatan kertas buku kas! Sini mampir kalau mau lihat.",
		idleAfterSeason1 = "Biarpun Pak Surya buka ruko besar minggu depan, warga timur sungai nggak bakal lupa siapa yang tulus bantu kampung sejak awal.",
	},
	quest_pak_guru = {
		id = "quest_pak_guru",
		displayName = "Pak Guru",
		shortTag = "PG",
		roleTitle = "Guru SD Negeri 01",
		landmark = "SD Negeri 01",
		worldPos = Vector3.new(-216.0, 0.32, -96.0),
		blipColor = Color3.fromRGB(72, 152, 224),
		idleBeforeBab1 = "Selamat datang di Kampung Harapan, Nak! Nanti kalau ada waktu luang, main-main ke depan SD sini ya.",
		idleDuringBab1 = "Anak-anak sering cerita sekarang orang tuanya nggak perlu jauh-jauh bayar listrik. Kerja bagus!",
		idleAfterBab1 = "Terima kasih sudah teliti melayani warga. Oh iya, nanti mampir ya kalau antrean wali murid sore mulai ramai.",
		idleAfterBab2 = "Arsip sewa ruko lama sudah membuktikan siapa pemilik modal di seberang gang. Tinggal kita bersihkan nama Paman Hendra sampai tuntas!",
		idleAfterSeason1 = "Lega rasanya nama baik Pak Hendra sudah bersih di depan warga. Soal perang tarif ruko RK-02 nanti, warga SD siap jadi saksi kejujuranmu.",
	},
	quest_ustadz_hasyim = {
		id = "quest_ustadz_hasyim",
		displayName = "Ustadz Hasyim",
		shortTag = "UH",
		roleTitle = "Pengurus Musholla Al-Ikhlas",
		landmark = "Musholla Agung Al-Ikhlas",
		worldPos = Vector3.new(-216.5, 0.32, 194.0),
		blipColor = Color3.fromRGB(48, 174, 114),
		idleBeforeBab1 = "Assalamualaikum, Nak. Semoga kios peninggalan Pak Hendra membawa berkah bagi satu kampung.",
		idleDuringBab1 = "Kalau lagi ramai jangan lupa tarik napas. Bisa istirahat sebentar dengan membalik papan loket kalau capek.",
		idleAfterBab1 = "Alhamdulillah, kiosmu jadi tempat warga saling bantu. Ruko tersegel di seberang gang masjid itu belakangan mulai ramai orang ukur-ukur.",
		idleAfterBab2 = "Jamaah sepuh di Musholla siap bersaksi betapa baiknya Pamanmu dulu. Kebenaran pasti menemukan jalannya, Nak.",
		idleAfterSeason1 = "Plakat Kios Jujur sudah terpasang di loketmu. Jangan gentar menghadapi gertakan ruko seberang pekan depan, rezeki yang jujur tidak akan tertukar.",
	},
	quest_pak_rt = {
		id = "quest_pak_rt",
		displayName = "Pak RT",
		shortTag = "RT",
		roleTitle = "Ketua RT • Balai Desa RW 02",
		landmark = "Balai Desa Joglo RW 02",
		worldPos = Vector3.new(-215.5, 0.32, -194.0),
		blipColor = Color3.fromRGB(234, 134, 42),
		idleBeforeBab1 = "Oh, kamu yang pegang kios Pak Hendra! Beresin pembukaan loket dulu ya, nanti kita ngobrol di Balai.",
		idleDuringBab1 = "Warga lagi pada cerita loket di mulut gang sudah hidup lagi. Teruskan ya, nanti saya pantau dari Balai!",
		idleAfterBab1 = "Piagam RW 02 sudah terpajang di loketmu! Kabarnya Mbak Rani di Bank baru menemukan berkas setoran lama, coba tengok ke sana.",
		idleAfterBab2 = "Berkas izin ruko Surya Mandiri masih saya tahan sampai urusan koperasi lama jelas. Temui Pak Darto, katanya ada bukti baru soal Pamanmu!",
		idleAfterSeason1 = "Simpan baik-baik kunci kuningan RK-02 itu di loketmu, Nak. Begitu terpal ruko Pak Surya dibuka pekan depan, satu RW 02 bakal melihat siapa yang benar-benar amanah.",
	},
}

StoryConfig.Npcs = NPCS
StoryConfig.NpcOrder = {
	"quest_bu_tini",
	"quest_mbak_rani",
	"quest_pak_darto",
	"quest_pak_guru",
	"quest_ustadz_hasyim",
	"quest_pak_rt",
}

-- ============================================================================
-- MODUL BAB 1: KABAR DARI MULUT GANG (4 Misi Penuh)
-- ============================================================================
local Bab1: ChapterModule = {
	chapter = 1,
	tabId = "bab1",
	tabLabel = "Bab 1",
	title = "Bab 1: Kabar Dari Mulut Gang",
	subtitle = "4 Misi Warga • Awal Kios Warisan Paman",
	status = "playable",
	synopsis = "Ambil buku catatan Paman Hendra yang halamannya robek separuh di Warung Bu Tini, sebarkan kabar ke Dermaga Sungai, gagalkan modus Bang Modusan, dan raih Piagam Loket Andalan RW 02.",
	missions = {
		{
			id = "b1_m1_kopi_bu_tini",
			chapter = 1,
			order = 1,
			code = "1.1",
			title = "Warung Kopi & Buku Lama",
			subtitle = "Ambil buku catatan Paman Hendra lewat Bu Tini",
			giverNpcId = "quest_bu_tini",
			blipTag = "BT",
			blipColor = Color3.fromRGB(246, 188, 52),
			requiresCompleted = {},
			introDialogue = {
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Akhirnya mampir juga keponakannya Pak Hendra! Pamanmu dulu langganan ngopi pagi di sini sebelum pindah merawat cucunya.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Sebelum berangkat, beliau nitip Buku Catatan Pelanggan Lama buat kamu. Anehnya, halaman paling belakang bukunya ada yang robek separuh.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Biar afdal, kenalan dulu sama Mbak Rani di Bank Kampung Harapan supaya tahu tempat tukar receh kalau laci tipis. Habis itu balik ke sini ambil bukunya ya!",
				},
			},
			steps = {
				{
					id = "temui_mbak_rani",
					kind = "talk_npc",
					objectiveText = "Kenalan dengan Mbak Rani di Bank Kampung Harapan",
					shortObjective = "Temui Mbak Rani di Bank",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Oh, kamu yang meneruskan kios Pak Hendra! Senang kenalan. Warga sekitar sini memang sering bayar tagihan pakai uang lembaran besar.",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Kalau receh di laci kasirmu menipis, kamu bebas tukar pecahan di Bank sini, Tukang Parkir Alun-Alun, Minimarket, atau Pos BBM. Salam buat Bu Tini ya!",
						},
					},
				},
				{
					id = "kembali_bu_tini",
					kind = "talk_npc",
					objectiveText = "Kembali ke Warung Bu Tini untuk mengambil Buku Catatan Paman",
					shortObjective = "Balik ke Bu Tini",
					targetNpcId = "quest_bu_tini",
					waypoint = "npc",
					blipLabel = "BU TINI",
					dialogue = {
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Mantap, sudah akrab sama Mbak Rani! Nih, Buku Catatan Paman Hendra sama cangkir kopi kenang-kenangan buat meja loketmu.",
						},
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Lihat sisa halaman belakang yang robek itu: ada tulisan tangan Paman, 'Waspada yang ngaku suruhan RT minta kasbon pulsa.' Pak Darto di Dermaga Sungai tadi juga nyariin kamu!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 1.1 SELESAI!",
			completeBannerSub = "Buku Catatan Paman & Cangkir Kopi Bu Tini terpajang di loketmu",
			reward = {
				loreId = "lore_buku_paman",
				loreTitle = "Buku Catatan Paman yang Robek",
				loreBody = "Buku tulis bergaris berisi daftar pelanggan lama RW 02. Halaman paling belakangnya robek separuh, menyisakan pesan miring: 'Waspada oknum yang bawa nama Pak RT buat minta kasbon pulsa.'",
				cosmeticId = "cangkir_bu_tini",
				cosmeticLabel = "Cangkir Kopi & Buku Paman di meja loket",
				milestoneHintId = "story_struk_pertama",
				milestoneHintText = "Buku catatan lama Paman Hendra dan cangkir kopi Bu Tini kini tersimpan di meja loketmu.",
			},
		},
		{
			id = "b1_m2_kabar_dermaga",
			chapter = 1,
			order = 2,
			code = "1.2",
			title = "Tebar Kabar Lewat Pak Darto",
			subtitle = "Buktikan loket hidup lagi kepada warga timur sungai",
			giverNpcId = "quest_pak_darto",
			blipTag = "PD",
			blipColor = Color3.fromRGB(56, 168, 212),
			requiresCompleted = { "b1_m1_kopi_bu_tini" },
			introDialogue = {
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Hahaha, kuat juga kamu jalan kaki sampai Dermaga Sungai! Enak kan angin sawah di timur kampung sini?",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Warga seberang sungai masih setengah percaya kios Pak Hendra buka lagi. Tahun lalu sempat ada kabar burung jahat yang nuduh kios Pamanmu tutup gara-gara selisih uang setoran.",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Padahal saya kenal betul Pamanmu orang jujur! Coba layani 2 warga lagi di loketmu sampai struknya beres, lalu kabari saya biar saya sebarin kabar baik ke Pasar!",
				},
			},
			steps = {
				{
					id = "layani_dua_warga",
					kind = "serve_customers",
					objectiveText = "Layani 2 pelanggan sampai serah terima struk di loketmu",
					shortObjective = "Layani 2 warga di loket",
					targetCount = 2,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
				{
					id = "lapor_pak_darto",
					kind = "talk_npc",
					objectiveText = "Kembali lapor ke Pak Darto di Dermaga Sungai",
					shortObjective = "Lapor ke Pak Darto",
					targetNpcId = "quest_pak_darto",
					waypoint = "npc",
					blipLabel = "PAK DARTO",
					dialogue = {
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Nah gitu dong! Suara printer dot-matrix loketmu sampai dipuji ibu-ibu yang barusan lewat jembatan sungai.",
						},
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Tapi hati-hati ya, barusan Mbak Rani dari Bank nitip pesan penting: oknum yang dulu sering ngerecokin Pamanmu kelihatan lagi di sekitar Alun-Alun. Temui Mbak Rani kalau sempat!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 1.2 SELESAI!",
			completeBannerSub = "Kabar loketmu menyebar sampai warga timur sungai",
			reward = {
				loreId = "lore_timur_sungai",
				loreTitle = "Desas-Desus di Dermaga Sungai",
				loreBody = "Pak Darto membantu meyakinkan warga pasar dan sawah bahwa kios mulut gang sudah buka kembali, sekaligus mengungkap bahwa Paman Hendra pernah difitnah soal selisih setoran sebelum tutup.",
				titleId = "penerus_kios_paman",
				titleLabel = "Penerus Kios Paman",
				milestoneHintId = "story_pasang_spanduk",
				milestoneHintText = "Kabar loketmu sudah menyebar sampai pasar dan dermaga timur sungai.",
			},
		},
		{
			id = "b1_m3_jejak_kasbon",
			chapter = 1,
			order = 3,
			code = "1.3",
			title = "Modus Oknum Kasbon",
			subtitle = "Cek ciri oknum ke Pak Guru & tolak modusnya di loket",
			giverNpcId = "quest_mbak_rani",
			blipTag = "MR",
			blipColor = Color3.fromRGB(36, 178, 118),
			requiresCompleted = { "b1_m2_kabar_dermaga" },
			introDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Untung kamu cepat mampir! Tadi saya lihat pria yang dulu sering bikin Pak Hendra pusing. Warga sini menjulukinya Bang Modusan.",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Modusnya selalu sama: mencatut nama pengurus RT dan maksa minta isiin pulsa kasbon duluan saat antrean ramai.",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Coba cek dulu ke Pak Guru di SD Negeri 01 karena beliau menyimpan arsip surat edaran RT asli. Habis itu jaga loketmu, kalau Bang Modusan muncul langsung tolak tegas di meja kasir!",
				},
			},
			steps = {
				{
					id = "cek_pak_guru",
					kind = "talk_npc",
					objectiveText = "Konfirmasi ciri oknum kasbon ke Pak Guru di SD Negeri 01",
					shortObjective = "Tanya Pak Guru di SD",
					targetNpcId = "quest_pak_guru",
					waypoint = "npc",
					blipLabel = "PAK GURU",
					dialogue = {
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Betul, Nak. Pak RT tidak pernah menyuruh siapa pun ambil pulsa atau bayar tagihan pakai kasbon atas nama Balai Desa.",
						},
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Ciri orangnya gampang dikenali: bicaranya mendesak dan suka berbisik bawa-bawa nama RT. Sekarang balik ke loketmu, pastikan papan BUKA, dan tolak tegas kalau dia datang!",
						},
					},
				},
				{
					id = "tolak_bang_modusan",
					kind = "reject_fraud",
					objectiveText = "Jaga loketmu dalam keadaan BUKA dan tolak tegas Bang Modusan saat dia datang",
					shortObjective = "Tolak Bang Modusan",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
					storyCustomer = {
						archetypeId = "penipu_kasbon",
						displayName = "Bang Modusan",
						greeting = "Ssst Bang, aku suruhan Pak RT! Isiin pulsa dulu ya, catat kasbon, nanti sore dibayar!",
					},
				},
			},
			completeDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Kabar Dari Warga",
					text = "Tegas banget! Bang Modusan langsung ngeloyor pergi begitu kamu tolak di depan warga. Pak RT di Balai Desa Joglo sampai ingin ketemu kamu langsung!",
				},
			},
			completeBannerTitle = "MISI 1.3 SELESAI!",
			completeBannerSub = "Stiker 'Dilarang Kasbon' terpasang di meja loket • Pak RT mengundang ke Balai",
			reward = {
				loreId = "lore_anti_kasbon",
				loreTitle = "Gagalnya Gertakan Bang Modusan",
				loreBody = "Berkat konfirmasi Pak Guru dan ketegasan di meja kasir, modus kasbon pencatut nama RT berhasil dipatahkan di hadapan antrean warga.",
				cosmeticId = "stiker_anti_kasbon",
				cosmeticLabel = "Stiker 'Dilarang Kasbon' di meja loket",
			},
		},
		{
			id = "b1_m4_rapat_balai_rt",
			chapter = 1,
			order = 4,
			code = "1.4",
			title = "Restu Balai Warga RW 02",
			subtitle = "Penutup Bab 1 • Antar salam ke Musholla & terima Piagam RW 02",
			giverNpcId = "quest_pak_rt",
			blipTag = "RT",
			blipColor = Color3.fromRGB(234, 134, 42),
			requiresCompleted = { "b1_m3_jejak_kasbon" },
			isChapterFinale = true,
			introDialogue = {
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Silakan masuk, Nak! Saya sudah dengar kabar bagus dari Bu Tini, Pak Darto, Mbak Rani, sampai Pak Guru soal pelayanan loketmu.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Warga senang kios mulut gang hidup lagi, apalagi kamu berani menolak oknum kasbon yang dulu bikin nama kios Pamanmu sempat digosipkan miring.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Pengurus RW sudah menyiapkan Piagam Loket Andalan buatmu. Sebelum saya serahkan, tolong sampaikan salam syukuran ke Ustadz Hasyim di Musholla Al-Ikhlas dulu ya!",
				},
			},
			steps = {
				{
					id = "temui_ustadz_hasyim",
					kind = "talk_npc",
					objectiveText = "Sampaikan salam Pak RT ke Ustadz Hasyim di Musholla Agung Al-Ikhlas",
					shortObjective = "Temui Ustadz Hasyim",
					targetNpcId = "quest_ustadz_hasyim",
					waypoint = "npc",
					blipLabel = "USTADZ HASYIM",
					dialogue = {
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Waalaikumsalam, Nak. Alhamdulillah, salam Pak RT saya terima. Jamaah lansia sekitar Musholla sangat terbantu sejak kiosmu buka kembali.",
						},
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Ngomong-ngomong, semalam lampu ruko tersegel di seberang gang masjid sempat menyala. Ada mobil kota berhenti dan orang-orangnya mengukur plang toko. Kembali ke Balai Desa ya, Pak RT sudah menunggu!",
						},
					},
				},
				{
					id = "terima_piagam_rt",
					kind = "talk_npc",
					objectiveText = "Kembali ke Pak RT di Balai Desa Joglo RW 02 untuk menerima Piagam",
					shortObjective = "Kembali ke Pak RT",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Atas nama warga RW 02 Kampung Harapan, saya serahkan Piagam Loket Andalan untuk kiosmu! Pajang baik-baik di dinding belakang kasir ya.",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Oh iya, Mbak Rani di Bank barusan kirim kabar: waktu bongkar gudang arsip tahun lalu, dia menemukan map mutasi lama milik kios Paman Hendra. Temui Mbak Rani di Bank kapan pun kamu sempat menengok berkas itu!",
						},
					},
				},
			},
			completeBannerTitle = "BAB 1 SELESAI!",
			completeBannerSub = "Piagam RW 02 terpasang • Bab 2 terbuka di Mbak Rani [MR]",
			reward = {
				loreId = "lore_piagam_rw02",
				loreTitle = "Piagam Loket Andalan RW 02",
				loreBody = "Diserahkan langsung oleh Pak RT di Balai Desa Joglo. Di balik kabar gembira itu, lampu ruko tersegel seberang gang masjid mulai menyala pada malam hari dan Mbak Rani menemukan map arsip lama kios Paman Hendra.",
				titleId = "loket_andalan_rw02",
				titleLabel = "Loket Andalan RW 02",
				cosmeticId = "piagam_rw02",
				cosmeticLabel = "Piagam Apresiasi RW 02 di dinding loket",
				milestoneHintId = "story_go_qris",
				milestoneHintText = "Bab 2 terbuka! Kamu bebas jualan atau temui Mbak Rani [MR] di Bank Kampung Harapan.",
			},
		},
	},
}

-- ============================================================================
-- MODUL BAB 2: BAYANG-BAYANG RUKO SEBERANG (4 Misi Penuh)
-- ============================================================================
local Bab2: ChapterModule = {
	chapter = 2,
	tabId = "bab2",
	tabLabel = "Bab 2",
	title = "Bab 2: Bayang-Bayang Ruko Seberang",
	subtitle = "4 Misi Warga • Misteri Mutasi Lama & Pemilik Modal",
	status = "playable",
	synopsis = "Telusuri map arsip setoran lama bersama Mbak Rani, patahkan selebaran gelap di jam ramai sekolah, gagalkan bukti bayar tempelan Mas Sliwer, dan ungkap sosok Pak Surya di balik ruko tersegel.",
	missions = {
		{
			id = "b2_m1_arsip_bank",
			chapter = 2,
			order = 5,
			code = "2.1",
			title = "Selisih Arsip Setoran",
			subtitle = "Cocokkan daftar 14 resi lama dengan Ustadz Hasyim",
			giverNpcId = "quest_mbak_rani",
			blipTag = "MR",
			blipColor = Color3.fromRGB(36, 178, 118),
			requiresCompleted = { "b1_m4_rapat_balai_rt" },
			introDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Syukurlah kamu datang! Lihat map hijau dari gudang arsip tahun lalu ini: ada 14 resi listrik warga RW 02 yang disetor tunai oleh Pak Hendra sehari sebelum kiosnya tutup.",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Aneh sekali, waktu itu ada orang luar yang menyebar isu di pasar bahwa uang setoran ke-14 pelanggan ini hilang. Padahal di buku besar bank jelas tercatat LUNAS!",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Nama-nama di resi ini kebanyakan warga sepuh sekitar Musholla. Tolong tanyakan ke Ustadz Hasyim di Musholla Al-Ikhlas, lalu kembali ke sini ya!",
				},
			},
			steps = {
				{
					id = "cocokkan_ke_ustadz",
					kind = "talk_npc",
					objectiveText = "Tanyakan daftar 14 warga lansia di resi lama kepada Ustadz Hasyim",
					shortObjective = "Tanya Ustadz Hasyim",
					targetNpcId = "quest_ustadz_hasyim",
					waypoint = "npc",
					blipLabel = "USTADZ HASYIM",
					dialogue = {
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Masyaallah, saya hafal keempat belas nama ini, Nak! Itu para lansia yang tahun lalu kesulitan bayar listrik waktu musim panen gagal.",
						},
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Waktu itu listrik mereka tahu-tahu sudah lunas tanpa ada yang tahu siapa yang membayarkan. Hanya halaman rincian buku kas Pamanmu yang hilang yang bisa menjawabnya. Sampaikan ke Mbak Rani ya!",
						},
					},
				},
				{
					id = "ambil_map_arsip",
					kind = "talk_npc",
					objectiveText = "Kembali ke Mbak Rani di Bank untuk menyimpan salinan Map Arsip",
					shortObjective = "Balik ke Mbak Rani",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Berarti dugaan kita makin kuat: Pamanmu bukan menggelapkan setoran, malah diam-diam menolong warga! Simpan Map Arsip Hijau ini di meja loketmu supaya aman.",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Ngomong-ngomong, barusan Pak Guru dari SD Negeri 01 tampak cemas mencari kamu. Katanya ada selebaran aneh beredar di kalangan wali murid!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 2.1 SELESAI!",
			completeBannerSub = "Map Arsip Hijau Bank tersimpan rapi di meja loketmu",
			reward = {
				loreId = "lore_arsip_mutasi",
				loreTitle = "Empat Belas Resi yang Lunas",
				loreBody = "Arsip resmi Bank Kampung Harapan membuktikan 14 tagihan warga lansia tahun lalu telah dibayar lunas sehari sebelum kios Paman Hendra tutup, membantah isu uang hilang yang sempat beredar.",
				cosmeticId = "map_arsip_bank",
				cosmeticLabel = "Map Arsip Hijau Bank di meja loket",
			},
		},
		{
			id = "b2_m2_antrean_sore",
			chapter = 2,
			order = 6,
			code = "2.2",
			title = "Ujian Jam Sibuk Kampung",
			subtitle = "Patahkan isu selebaran gelap dengan layanan cekatan",
			giverNpcId = "quest_pak_guru",
			blipTag = "PG",
			blipColor = Color3.fromRGB(72, 152, 224),
			requiresCompleted = { "b2_m1_arsip_bank" },
			introDialogue = {
				{
					speaker = "Pak Guru",
					role = "Guru SD Negeri 01",
					text = "Lihat kertas selebaran tanpa nama yang ditempel di pagar sekolah pagi tadi, Nak. Tulisannya menyindir loket kecil mulut gang lambat dan sering salah hitung kembalian.",
				},
				{
					speaker = "Pak Guru",
					role = "Guru SD Negeri 01",
					text = "Di bawahnya tertulis kalimat promosi: 'Tunggu hadirnya Loket Modern Seberang Jalan, cepat dan bebas antre.' Wali murid jadi bertanya-tanya.",
				},
				{
					speaker = "Pak Guru",
					role = "Guru SD Negeri 01",
					text = "Cara terbaik menjawab sindiran begini bukan dengan marah, tapi bukti nyata. Pulanglah ke loketmu, layani 2 pelanggan dengan rapi sampai tuntas, lalu tanya Bu Tini siapa yang menempel selebaran itu!",
				},
			},
			steps = {
				{
					id = "layani_jam_sibuk",
					kind = "serve_customers",
					objectiveText = "Layani 2 pelanggan dengan rapi di loketmu untuk menjawab keraguan warga",
					shortObjective = "Layani 2 warga di loket",
					targetCount = 2,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
				{
					id = "tanya_saksi_bu_tini",
					kind = "talk_npc",
					objectiveText = "Temui Bu Tini di Warung Kopi untuk melacak penyebar selebaran",
					shortObjective = "Tanya Bu Tini",
					targetNpcId = "quest_bu_tini",
					waypoint = "npc",
					blipLabel = "BU TINI",
					dialogue = {
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Wali murid SD barusan lewat warung sambil memuji struk loketmu cepat dan uang kembaliannya pas! Selebaran gelap itu langsung nggak laku.",
						},
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Soal siapa yang nyebar, subuh tadi saya lihat pemuda berjaket licin turun dari mobil sedan gelap dekat ruko tersegel. Ngobrol sama saya lagi sebentar ya, gerak-gerik orang itu mencurigakan banget!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 2.2 SELESAI!",
			completeBannerSub = "Gelar 'Kasir Tangan Cepat' diraih • Warga makin percaya pada loketmu",
			reward = {
				loreId = "lore_selebaran_gelap",
				loreTitle = "Selebaran Tanpa Nama di Pagar SD",
				loreBody = "Upaya menjatuhkan reputasi loket mulut gang lewat selebaran gelap gagal total setelah warga merasakan langsung pelayanan kasir yang cepat dan jujur.",
				titleId = "kasir_tangan_cepat",
				titleLabel = "Kasir Tangan Cepat",
			},
		},
		{
			id = "b2_m3_struk_editan",
			chapter = 2,
			order = 7,
			code = "2.3",
			title = "Jebakan Bukti Bayar Palsu",
			subtitle = "Lacak Mas Sliwer lewat Pak Darto & tolak jebakannya",
			giverNpcId = "quest_bu_tini",
			blipTag = "BT",
			blipColor = Color3.fromRGB(246, 188, 52),
			requiresCompleted = { "b2_m2_antrean_sore" },
			introDialogue = {
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Nah, dengar baik-baik: pemuda berjaket licin tadi sempat beli es teh di sini, tapi matanya sibuk memotret kertas struk bekas di keranjang sampah warung!",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Pak Darto yang habis angkat joran dari sungai langsung mengenali wajahnya dari pasar kota. Katanya orang itu spesialis bikin kasir loket tekor.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Cepat tanya Pak Darto di Dermaga Sungai soal modus orang itu, lalu jaga loketmu baik-baik!",
				},
			},
			steps = {
				{
					id = "tanya_ciri_mas_sliwer",
					kind = "talk_npc",
					objectiveText = "Tanyakan modus pemuda berjaket licin kepada Pak Darto di Dermaga Sungai",
					shortObjective = "Temui Pak Darto",
					targetNpcId = "quest_pak_darto",
					waypoint = "npc",
					blipLabel = "PAK DARTO",
					dialogue = {
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Oh, si jaket licin itu julukannya Mas Sliwer! Dia suka pamer gambar bukti bayar tempelan di layar HP sambil pura-pura buru-buru minta struk atau kembalian.",
						},
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Kalau kasir lengah dan asal cetak, loketmu bisa dituduh tekor dan tidak teliti! Balik ke loketmu sekarang, pastikan BUKA, dan langsung tolak tegas begitu Mas Sliwer beraksi!",
						},
					},
				},
				{
					id = "tolak_mas_sliwer",
					kind = "reject_fraud",
					objectiveText = "Jaga loketmu dalam keadaan BUKA dan tolak tegas Mas Sliwer saat dia datang",
					shortObjective = "Tolak Mas Sliwer",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
					storyCustomer = {
						archetypeId = "penipu_kasbon",
						displayName = "Mas Sliwer",
						greeting = "Mas, ini bukti bayarnya udah masuk kok di layar HP saya, cepetan cetak struknya ya saya buru-buru!",
					},
				},
			},
			completeDialogue = {
				{
					speaker = "Bu Tini",
					role = "Kabar Dari Warung Kopi",
					text = "Haha, Mas Sliwer pucat pasi waktu kamu tolak, lalu lari terbirit-birit masuk ke pintu belakang ruko tersegel! Saya kirimkan Lampu Kerja Kuningan Pamanmu yang baru selesai diservis buat meja loketmu. Pak RT juga memanggilmu ke Balai Desa!",
				},
			},
			completeBannerTitle = "MISI 2.3 SELESAI!",
			completeBannerSub = "Lampu Kerja Kuningan menyala di meja loket • Pak RT menunggu di Balai Desa",
			reward = {
				loreId = "lore_lampu_kuningan",
				loreTitle = "Jejak Lari ke Ruko Tersegel",
				loreBody = "Mas Sliwer gagal menjebak loketmu dengan bukti bayar palsu dan kepergok kabur ke halaman belakang ruko tersegel. Lampu kerja kuningan peninggalan Paman Hendra kini menerangi meja kasirmu.",
				cosmeticId = "lampu_meja_kuningan",
				cosmeticLabel = "Lampu Kerja Kuningan di meja loket",
			},
		},
		{
			id = "b2_m4_gembok_ruko",
			chapter = 2,
			order = 8,
			code = "2.4",
			title = "Saksi di Balik Ruko Tersegel",
			subtitle = "Penutup Bab 2 • Ungkap nama pemohon izin ruko seberang jalan",
			giverNpcId = "quest_pak_rt",
			blipTag = "RT",
			blipColor = Color3.fromRGB(234, 134, 42),
			requiresCompleted = { "b2_m3_struk_editan" },
			isChapterFinale = true,
			introDialogue = {
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Pas sekali kamu tiba, Nak. Siang ini meja Balai Desa kedatangan berkas permohonan buka usaha baru untuk ruko tersegel di seberang gang masjid.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Nama pemohonnya tidak asing di telinga saya, seperti pernah tercatat dalam sengketa sewa kios lama setahun silam.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Tolong ambilkan catatan buku tamu RW tahun lalu yang dititip di lemari arsip Pak Guru SD Negeri 01, lalu bawa laporannya ke saya!",
				},
			},
			steps = {
				{
					id = "cek_arsip_pak_guru",
					kind = "talk_npc",
					objectiveText = "Periksa catatan sengketa sewa tahun lalu pada Pak Guru di SD Negeri 01",
					shortObjective = "Temui Pak Guru",
					targetNpcId = "quest_pak_guru",
					waypoint = "npc",
					blipLabel = "PAK GURU",
					dialogue = {
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Ketemu, Nak! Tertulis jelas di sini: setahun lalu seorang pemodal bernama Pak Surya datang menawar paksa kios mulut gang milik Paman Hendra untuk dijadikan cabang usahanya.",
						},
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Pamanmu menolak karena tidak mau biaya admin warga kampung dinaikkan sesuka hati. Tak lama sesudah penolakan itu, muncul gosip miring soal selisih setoran! Segera laporkan ini ke Pak RT!",
						},
					},
				},
				{
					id = "lapor_finale_bab2",
					kind = "talk_npc",
					objectiveText = "Kembali ke Pak RT di Balai Desa Joglo RW 02 membawa temuan soal Pak Surya",
					shortObjective = "Lapor ke Pak RT",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Pak Surya! Pantas saja di balik terpal ruko seberang itu tadi terlihat papan baru bertuliskan 'Loket & Koperasi Terpadu Surya Mandiri'. Semuanya mulai tersambung sekarang.",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Dan ada kabar mengejutkan satu lagi: Pak Darto baru kirim pesan dari Dermaga Sungai, dia menemukan potongan kertas tua di kotak pancing titipan Pamanmu! Temui Pak Darto di Dermaga Sungai untuk melihat potongan kertas itu!",
						},
					},
				},
			},
			completeBannerTitle = "BAB 2 SELESAI!",
			completeBannerSub = "Gelar 'Penjaga Amanah Kampung' • Bab 3 terbuka di Pak Darto [PD]",
			reward = {
				loreId = "lore_bayang_pak_surya",
				loreTitle = "Sosok di Balik Terpal Ruko",
				loreBody = "Arsip RW mengungkap bahwa Pak Surya, pemodal di balik rencana pembukaan ruko 'Surya Mandiri', pernah ditolak Paman Hendra setahun lalu saat hendak membeli paksa kios mulut gang.",
				titleId = "penjaga_amanah_kampung",
				titleLabel = "Penjaga Amanah Kampung",
				milestoneHintText = "Bab 3 terbuka! Temui Pak Darto [PD] di Dermaga Sungai untuk menyibak potongan buku kas Paman.",
			},
		},
	},
}

-- ============================================================================
-- MODUL BAB 3: NAMA BAIK PAMAN HENDRA (3 Misi Penuh + Cliffhanger ke Bab 4)
-- ============================================================================
local Bab3: ChapterModule = {
	chapter = 3,
	tabId = "bab3",
	tabLabel = "Bab 3",
	title = "Bab 3: Nama Baik Paman Hendra",
	subtitle = "3 Misi Warga • Pemulihan Nama Baik & Tantangan Baru",
	status = "playable",
	synopsis = "Satukan potongan halaman robek buku kas Paman Hendra, hadapi gertakan terakhir di depan antrean warga sebelum pengumuman resmi Balai Desa, dan terima amplop misterius berkunci RK-02 yang membuka jalan ke Bab 4.",
	missions = {
		{
			id = "b3_m1_halaman_robek",
			chapter = 3,
			order = 9,
			code = "3.1",
			title = "Potongan Buku Kas Lama",
			subtitle = "Cocokkan kertas robek dari kotak pancing Paman ke Bank & Musholla",
			giverNpcId = "quest_pak_darto",
			blipTag = "PD",
			blipColor = Color3.fromRGB(56, 168, 212),
			requiresCompleted = { "b2_m4_gembok_ruko" },
			introDialogue = {
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Sini, lihat apa yang saya temukan di dasar kotak kail tua milik Pamanmu! Waktu saya bersihkan karatnya, ada lipatan kertas bergaris yang terbungkus plastik rapat.",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Pinggiran sobekannya persis jodoh sama halaman belakang Buku Catatan Paman yang kamu simpan di meja loket sejak Bab 1!",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Di kertas ini ada angka tabungan pribadi Pamanmu dan 14 nomor pelanggan. Cepat bawa ke Mbak Rani di Bank buat dicocokkan sama arsip mutasi resmi!",
				},
			},
			steps = {
				{
					id = "verifikasi_mbak_rani",
					kind = "talk_npc",
					objectiveText = "Cocokkan potongan halaman buku kas Paman pada Mbak Rani di Bank Kampung Harapan",
					shortObjective = "Verifikasi ke Mbak Rani",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Ya ampun... angkanya cocok sampai rupiah terakhir! Tanggal penarikan tabungan pribadi Pak Hendra sama persis dengan jam pelunasan 14 resi listrik lansia itu!",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Pamanmu merobek halamannya sendiri supaya tidak ada warga lansia yang merasa berutang budi, meski beliau malah difitnah tekor oleh pesaingnya. Segera tunjukkan bukti utuh ini ke Ustadz Hasyim!",
						},
					},
				},
				{
					id = "saksi_ustadz_hasyim",
					kind = "talk_npc",
					objectiveText = "Bawa bukti pelunasan tabungan Paman kepada Ustadz Hasyim di Musholla Al-Ikhlas",
					shortObjective = "Temui Ustadz Hasyim",
					targetNpcId = "quest_ustadz_hasyim",
					waypoint = "npc",
					blipLabel = "USTADZ HASYIM",
					dialogue = {
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Alhamdulillah, akhirnya terang benderang! Kebaikan yang disembunyikan rapat-rapat oleh Pamanmu kini berbicara sendiri membela kehormatannya.",
						},
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Warga Musholla sudah mengukir Plakat Kayu 'Kios Jujur Paman Hendra' untuk dinding loketmu. Ngobrol lagi dengan saya begitu siap ya, kita kawal pengumuman resminya ke Balai Desa!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 3.1 SELESAI!",
			completeBannerSub = "Plakat Kayu 'Kios Jujur Paman Hendra' terpasang di dinding loketmu",
			reward = {
				loreId = "lore_halaman_robek_utuh",
				loreTitle = "Rahasia Halaman yang Dirobek",
				loreBody = "Potongan kertas dari kotak pancing Pak Darto menyatu sempurna dengan Buku Catatan Paman: Paman Hendra melunasi tagihan 14 warga lansia memakai tabungannya sendiri dan merobek halamannya agar sedekahnya tidak diketahui orang.",
				cosmeticId = "plakat_nama_baik_paman",
				cosmeticLabel = "Plakat Kayu 'Kios Jujur Paman Hendra' di dinding loket",
			},
		},
		{
			id = "b3_m2_sidang_warga",
			chapter = 3,
			order = 10,
			code = "3.2",
			title = "Pembuktian di Depan Antrean",
			subtitle = "Usir penagih gadungan, layani warga, & pulihkan nama Paman di Balai Desa",
			giverNpcId = "quest_ustadz_hasyim",
			blipTag = "UH",
			blipColor = Color3.fromRGB(48, 174, 114),
			requiresCompleted = { "b3_m1_halaman_robek" },
			introDialogue = {
				{
					speaker = "Ustadz Hasyim",
					role = "Pengurus Musholla Al-Ikhlas",
					text = "Nak, kabar bahwa bukti kejujuran Pamanmu sudah utuh rupanya terdengar sampai ke pihak seberang jalan. Mereka mulai panik sebelum rapat pengumuman di Balai Desa dimulai.",
				},
				{
					speaker = "Ustadz Hasyim",
					role = "Pengurus Musholla Al-Ikhlas",
					text = "Tadi ada pria berbadan besar bernama Bang Gertak berjalan menuju loketmu sambil koar-koar mau menagih 'tunggakan lama' palsu supaya antrean warga bubar.",
				},
				{
					speaker = "Ustadz Hasyim",
					role = "Pengurus Musholla Al-Ikhlas",
					text = "Kembalilah ke loketmu! Tolak gertakannya tanpa ragu, layani 2 warga berikutnya dengan tenang sebagai bukti loketmu tak tergoyahkan, lalu hadiri pengumuman Pak RT di Balai Desa!",
				},
			},
			steps = {
				{
					id = "tolak_bang_gertak",
					kind = "reject_fraud",
					objectiveText = "Jaga loketmu dalam keadaan BUKA dan tolak tegas Bang Gertak saat dia menggertak",
					shortObjective = "Tolak Bang Gertak",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
					storyCustomer = {
						archetypeId = "penipu_kasbon",
						displayName = "Bang Gertak",
						greeting = "Heh kasir baru! Kios pamanmu ini masih punya tunggakan lama, sini setor pulsa sama kas laci sekarang kalau nggak mau malu!",
					},
				},
				{
					id = "layani_warga_saksi",
					kind = "serve_customers",
					objectiveText = "Layani 2 pelanggan dengan tenang di depan antrean warga setelah Bang Gertak pergi",
					shortObjective = "Layani 2 warga di loket",
					targetCount = 2,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
				{
					id = "pengumuman_balai_rt",
					kind = "talk_npc",
					objectiveText = "Hadiri pengumuman pemulihan nama baik Paman Hendra pada Pak RT di Balai Desa",
					shortObjective = "Temui Pak RT di Balai",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Di hadapan seluruh pengurus RW 02, saya nyatakan hari ini nama baik Bapak Hendra bersih seratus persen! Warga kampung bertepuk tangan bangga melihat ketegasanmu di loket tadi!",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Eh, tunggu sebentar... Bu Tini barusan menitip pesan lewat kurir desa: ada dua pucuk surat yang baru saja tiba untukmu di Warung Kopi, salah satunya tampak ganjil. Segera temui Bu Tini ya!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 3.2 SELESAI!",
			completeBannerSub = "Nama baik Paman Hendra pulih di RW 02 • Bu Tini memegang surat misterius",
			reward = {
				loreId = "lore_pemulihan_nama_paman",
				loreTitle = "Tepuk Tangan di Balai Desa Joglo",
				loreBody = "Setelah Bang Gertak terusir di hadapan antrean warga, Pak RT secara resmi membersihkan nama baik Paman Hendra di Balai Desa RW 02.",
				titleId = "kebanggaan_kampung_harapan",
				titleLabel = "Kebanggaan Kampung Harapan",
			},
		},
		{
			id = "b3_m3_amplop_seberang_jalan",
			chapter = 3,
			order = 11,
			code = "3.3",
			title = "Surat Tanpa Perangko",
			subtitle = "Akhir Musim 1 • Kunci Kuningan RK-02 & bayang perang tarif Bab 4",
			giverNpcId = "quest_bu_tini",
			blipTag = "BT",
			blipColor = Color3.fromRGB(246, 188, 52),
			requiresCompleted = { "b3_m2_sidang_warga" },
			isChapterFinale = true,
			isSeasonCliffhanger = true,
			introDialogue = {
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Selamat ya, Nak! Ini surat pos resmi dari Pamanmu di kota. Beliau menulis betapa leganya mendengar kabar dari Pak RT, dan mempercayakan masa depan kios sepenuhnya di tanganmu.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Tapi... ada satu amplop cokelat lagi tanpa perangko yang diselipkan seseorang di kolong pintu warung subuh tadi, khusus ditujukan buat 'Kasir Kios Mulut Gang'.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Isinya berat: sebatang kunci kuningan tua bertuliskan kode RK-02 dan selembar kartu ketikan rapi! Coba bawa ke Mbak Rani di Bank, dia paling hafal kode loker aset kampung!",
				},
			},
			steps = {
				{
					id = "periksa_kunci_ke_rani",
					kind = "talk_npc",
					objectiveText = "Periksakan kunci kuningan RK-02 & kartu tanpa perangko kepada Mbak Rani di Bank",
					shortObjective = "Bawa kunci ke Mbak Rani",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Tunggu dulu... kode RK-02 di kunci kuningan ini adalah nomor kavling lama Ruko Koperasi Warga di seberang gang masjid yang tersegel lima tahun lalu!",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Dan baca isi kartunya: 'Selamat atas tepuk tangan warga RW 02. Nikmati minggu tenangmu. Pekan depan terpal Ruko RK-02 dibuka, Loket Terpadu Surya Mandiri melayani semua tagihan dengan biaya admin Rp0. Mari lihat berapa lama kios kecil Hendra bertahan. Tertanda: S.'",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Ini tantangan perang tarif terbuka dari Pak Surya! Cepat tunjukkan kunci RK-02 dan kartu ini ke Pak RT di Balai Desa!",
						},
					},
				},
				{
					id = "siaga_bab4_pak_rt",
					kind = "talk_npc",
					objectiveText = "Serahkan laporan tantangan Pak Surya & kunci RK-02 kepada Pak RT di Balai Desa",
					shortObjective = "Temui Pak RT di Balai",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Admin Rp0 untuk mematikan usaha warga kecil, lalu memonopoli koperasi kampung... persis cara Pak Surya di kecamatan sebelah! Dan entah bagaimana dia memegang duplikat kunci RK-02.",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Simpan Kotak Kunci RK-02 dan surat tantangan ini di meja loketmu, Nak. Nama baik Paman Hendra sudah kita menangkan hari ini, tapi badai sesungguhnya baru akan dimulai saat terpal ruko itu dibuka!",
						},
						{
							speaker = "Pak RT",
							role = "Akhir Musim 1 - Bersambung ke Bab 4",
							text = "Teruskan usahamu, perkuat loket dan kepercayaan pelangganmu. Begitu pintu Ruko Surya Mandiri dibuka pekan depan, satu Kampung Harapan berdiri di belakangmu!",
						},
					},
				},
			},
			completeBannerTitle = "AKHIR MUSIM 1 • BERSAMBUNG KE BAB 4",
			completeBannerSub = "Kotak Kunci RK-02 tersimpan di meja loket • Badai Ruko Seberang segera dimulai",
			reward = {
				loreId = "lore_cliffhanger_rk02",
				loreTitle = "Kunci RK-02 & Tantangan Admin Rp0",
				loreBody = "Tepat setelah nama baik Paman Hendra pulih, sepucuk amplop tanpa perangko berisi kunci kuningan RK-02 dan pesan berinisial 'S.' tiba: Pak Surya siap membuka Ruko Surya Mandiri di seberang jalan dengan perang tarif admin Rp0. Kisah berlanjut ke Bab 4!",
				titleId = "pemegang_kunci_rk02",
				titleLabel = "Pemegang Kunci RK-02",
				cosmeticId = "kotak_kunci_rk02",
				cosmeticLabel = "Kotak Kunci RK-02 & Amplop Tantangan di meja loket",
				milestoneHintText = "Akhir Musim 1 - Bersambung ke Bab 4! Kamu bebas terus mengembangkan loket sambil menanti terbukanya Ruko RK-02.",
			},
		},
	},
}

-- ============================================================================
-- PERAKITAN MODULAR BAB (Tambahkan Bab4 di daftar ini pada update berikutnya)
-- ============================================================================

local DummyBab4: ChapterModule = {
	chapter = 4,
	tabId = "bab4",
	tabLabel = "Bab 4",
	title = "Bab 4: Perang Tarif Ruko RK-02 (Uji Modular)",
	subtitle = "2 Misi Uji Ekstensi Modular",
	status = "playable",
	synopsis = "Simulasi injeksi Bab 4 untuk membuktikan struktur modular StoryConfig bebas hardcode 3 bab.",
	missions = {
		{
			id = "b4_m1_gerbang_ruko_rk02",
			chapter = 4,
			order = 12,
			code = "4.1",
			title = "Terpal Terbuka di Seberang Jalan",
			subtitle = "Uji kelanjutan langsung dari b3_m3_amplop_seberang_jalan",
			giverNpcId = "quest_pak_rt",
			blipTag = "RT",
			blipColor = Color3.fromRGB(234, 134, 42),
			requiresCompleted = { "b3_m3_amplop_seberang_jalan" },
			introDialogue = {
				{
					speaker = "Pak RT",
					role = "Ketua RT",
					text = "Terpal Ruko RK-02 resmi dibuka pagi ini, mari kita pantau bersama di lapangan.",
				},
			},
			steps = {
				{
					id = "cek_warga_bu_tini",
					kind = "talk_npc",
					objectiveText = "Cek kabar antrean warga bersama Bu Tini di Warung Kopi",
					shortObjective = "Temui Bu Tini",
					targetNpcId = "quest_bu_tini",
					waypoint = "npc",
					blipLabel = "BU TINI",
					dialogue = {
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Pelanggan lama tetap memilih loketmu karena pelayanannya jujur dan teliti.",
						},
					},
				},
			},
			completeBannerTitle = "MISI 4.1 SELESAI!",
			completeBannerSub = "Simulasi pembukaan Bab 4 berhasil",
			reward = {
				loreId = "lore_uji_bab4_m1",
				loreTitle = "Catatan Uji Bab 4",
				loreBody = "Entri uji untuk memastikan penambahan Bab 4 berjalan tanpa mengubah layanan maupun UI.",
			},
		},
		{
			id = "b4_m2_duel_layanan_warga",
			chapter = 4,
			order = 13,
			code = "4.2",
			title = "Ujian Ketulusan Layanan",
			subtitle = "Penutup uji injeksi Bab 4",
			giverNpcId = "quest_mbak_rani",
			blipTag = "MR",
			blipColor = Color3.fromRGB(36, 178, 118),
			requiresCompleted = { "b4_m1_gerbang_ruko_rk02" },
			isChapterFinale = true,
			isSeasonCliffhanger = true,
			introDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Buktikan layanan loketmu tetap cepat dan rapi di hadapan warga kampung.",
				},
			},
			steps = {
				{
					id = "layani_uji_b4",
					kind = "serve_customers",
					objectiveText = "Layani 1 warga dengan rapi di loket sendiri",
					shortObjective = "Layani 1 warga",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
			},
			completeBannerTitle = "AKHIR BAB 4 UJI • BERSAMBUNG KE BAB 5",
			completeBannerSub = "Injeksi modular Bab 4 tervalidasi penuh",
			reward = {
				loreId = "lore_uji_bab4_m2",
				loreTitle = "Penutup Uji Bab 4",
				loreBody = "Menandai akhir simulasi Bab 4 dengan cliffhanger baru menuju Bab 5.",
			},
		},
	},
}
Bab3.missions[3].isSeasonCliffhanger = false
local CHAPTER_MODULES: { ChapterModule } = {
	Bab1,
	Bab2,
	Bab3,
	DummyBab4,
}

local MISSIONS: { MissionDef } = {}
local MISSION_BY_ID: { [string]: MissionDef } = {}
local CHAPTERS: { ChapterDef } = {}
local CHAPTER_BY_NUM: { [number]: ChapterDef } = {}

for _, chMod in ipairs(CHAPTER_MODULES) do
	local mIds: { string } = {}
	for _, m in ipairs(chMod.missions) do
		table.insert(MISSIONS, m)
		MISSION_BY_ID[m.id] = m
		table.insert(mIds, m.id)
	end
	local chDef: ChapterDef = {
		chapter = chMod.chapter,
		tabId = chMod.tabId,
		tabLabel = chMod.tabLabel,
		title = chMod.title,
		subtitle = chMod.subtitle,
		status = chMod.status,
		synopsis = chMod.synopsis,
		missionIds = mIds,
	}
	table.insert(CHAPTERS, chDef)
	CHAPTER_BY_NUM[chDef.chapter] = chDef
end

StoryConfig.ChapterModules = CHAPTER_MODULES
StoryConfig.Chapters = CHAPTERS
StoryConfig.ChapterByNumber = CHAPTER_BY_NUM
StoryConfig.Missions = MISSIONS
StoryConfig.MissionById = MISSION_BY_ID

StoryConfig.Titles = {
	penerus_kios_paman = "Penerus Kios Paman",
	loket_andalan_rw02 = "Loket Andalan RW 02",
	kasir_tangan_cepat = "Kasir Tangan Cepat",
	penjaga_amanah_kampung = "Penjaga Amanah Kampung",
	kebanggaan_kampung_harapan = "Kebanggaan Kampung Harapan",
	pemegang_kunci_rk02 = "Pemegang Kunci RK-02",
}

StoryConfig.TitlePriorityOrder = {
	"pemegang_kunci_rk02",
	"kebanggaan_kampung_harapan",
	"penjaga_amanah_kampung",
	"kasir_tangan_cepat",
	"loket_andalan_rw02",
	"penerus_kios_paman",
}

StoryConfig.Cosmetics = {
	cangkir_bu_tini = "Cangkir Kopi & Buku Paman",
	stiker_anti_kasbon = "Stiker Dilarang Kasbon",
	piagam_rw02 = "Piagam Apresiasi RW 02",
	map_arsip_bank = "Map Arsip Hijau Bank",
	lampu_meja_kuningan = "Lampu Kerja Kuningan",
	plakat_nama_baik_paman = "Plakat Kios Jujur Paman Hendra",
	kotak_kunci_rk02 = "Kotak Kunci Kuningan RK-02",
}

-- ============================================================================
-- FONDASI EKSTENSI BAB 4+: CAST REGISTRY, RELATIONSHIPS, & CONFLICT SEEDS
-- ============================================================================
StoryConfig.CastRegistry = {
	quest_bu_tini = {
		id = "quest_bu_tini",
		displayName = "Bu Tini",
		presence = "world_npc",
		roleTitle = "Pemilik Warung Kopi",
		affiliation = "Warung Kopi Mulut Gang",
		bio = "Sahabat ngopi pagi Paman Hendra yang menyimpan buku catatan lama dan selalu paling cepat menangkap gerak-gerik orang asing di jalan utama.",
		debutChapter = 1,
	},
	quest_mbak_rani = {
		id = "quest_mbak_rani",
		displayName = "Mbak Rani",
		presence = "world_npc",
		roleTitle = "Staf Bank Kampung Harapan",
		affiliation = "Bank Kampung Harapan",
		bio = "Mantan murid SD Pak Guru yang kini mengurus mutasi setoran dan penukaran pecahan kecil loket warga RW 02.",
		debutChapter = 1,
	},
	quest_pak_darto = {
		id = "quest_pak_darto",
		displayName = "Pak Darto",
		presence = "world_npc",
		roleTitle = "Pemancing Dermaga Sungai",
		affiliation = "Warga Timur Sungai & Pasar",
		bio = "Teman memancing Paman Hendra yang menghubungkan kabar loket mulut gang ke warga pasar serta menyimpan kotak pancing tua milik Paman.",
		debutChapter = 1,
	},
	quest_pak_guru = {
		id = "quest_pak_guru",
		displayName = "Pak Guru",
		presence = "world_npc",
		roleTitle = "Guru SD Negeri 01",
		affiliation = "SD Negeri 01 Kampung Harapan",
		bio = "Pendidik senior kampung yang rajin mengarsipkan surat edaran resmi dan buku tamu sengketa RW.",
		debutChapter = 1,
	},
	quest_ustadz_hasyim = {
		id = "quest_ustadz_hasyim",
		displayName = "Ustadz Hasyim",
		presence = "world_npc",
		roleTitle = "Pengurus Musholla Al-Ikhlas",
		affiliation = "Musholla Agung Al-Ikhlas",
		bio = "Tokoh panutan warga dan pelindung jamaah lansia yang menjadi saksi ketulusan diam-diam Paman Hendra.",
		debutChapter = 1,
	},
	quest_pak_rt = {
		id = "quest_pak_rt",
		displayName = "Pak RT",
		presence = "world_npc",
		roleTitle = "Ketua RT • Balai Desa RW 02",
		affiliation = "Balai Desa Joglo RW 02",
		bio = "Pemimpin warga RW 02 yang berhati-hati menimbang izin ruko baru demi melindungi usaha kecil warga kampung.",
		debutChapter = 1,
	},
	paman_hendra = {
		id = "paman_hendra",
		displayName = "Paman Hendra",
		presence = "offscreen_anchor",
		roleTitle = "Pendiri Kios Listrik Mulut Gang",
		affiliation = "Keluarga Pemain",
		bio = "Perintis loket pertama RW 02 yang menalangi tagihan 14 lansia dari tabungannya sendiri sebelum pindah ke kota dan menitipkan kunci kios kepada pemain.",
		debutChapter = 1,
	},
	pak_surya = {
		id = "pak_surya",
		displayName = "Pak Surya ('S.')",
		presence = "offscreen_anchor",
		roleTitle = "Pemodal Loket & Koperasi Surya Mandiri",
		affiliation = "Ruko Tersegel RK-02 Seberang Gang Masjid",
		bio = "Pemodal luar yang pernah ditolak saat menawar paksa kios Paman Hendra, kini bersiap membuka Ruko RK-02 dengan strategi perang tarif admin Rp0 di Bab 4.",
		debutChapter = 2,
	},
	bang_modusan = {
		id = "bang_modusan",
		displayName = "Bang Modusan",
		presence = "story_customer",
		roleTitle = "Oknum Kasbon Pencatut RT",
		affiliation = "Pengganggu Lepas",
		bio = "Penipu receh yang suka membisikkan nama pengurus RT untuk meminta kasbon pulsa di tengah antrean ramai.",
		debutChapter = 1,
	},
	mas_sliwer = {
		id = "mas_sliwer",
		displayName = "Mas Sliwer",
		presence = "story_customer",
		roleTitle = "Pemalsu Tangkapan Bukti Bayar",
		affiliation = "Suruhan Ruko Seberang",
		bio = "Pemuda berjaket licin yang memotret struk bekas untuk menjebak kasir loket dan kepergok kabur ke halaman belakang Ruko RK-02.",
		debutChapter = 2,
	},
	bang_gertak = {
		id = "bang_gertak",
		displayName = "Bang Gertak",
		presence = "story_customer",
		roleTitle = "Penagih Tunggakan Gadungan",
		affiliation = "Suruhan Pak Surya",
		bio = "Penggertak berbadan besar yang dikirim menjelang sidang Balai Desa untuk mengacaukan antrean loket pemain.",
		debutChapter = 3,
	},
} :: { [string]: CastEntry }

StoryConfig.Relationships = {
	{
		fromId = "paman_hendra",
		toId = "quest_bu_tini",
		relation = "sahabat_lama",
		notes = "Menitipkan Buku Catatan Pelanggan Lama di Warung Kopi Bu Tini sebelum pindah ke kota.",
	},
	{
		fromId = "paman_hendra",
		toId = "quest_pak_darto",
		relation = "kawan_pancing",
		notes = "Menitipkan kotak umpan tua yang ternyata menyimpan potongan halaman robek buku kas asli.",
	},
	{
		fromId = "quest_pak_guru",
		toId = "quest_mbak_rani",
		relation = "guru_dan_mantan_murid",
		notes = "Saling mencocokkan arsip buku tamu RW dan mutasi Bank Kampung Harapan.",
	},
	{
		fromId = "pak_surya",
		toId = "paman_hendra",
		relation = "pesaing_lama",
		notes = "Tawaran paksa Pak Surya membeli kios mulut gang tahun lalu ditolak Paman Hendra demi menjaga tarif warga tetap wajar.",
	},
	{
		fromId = "pak_surya",
		toId = "mas_sliwer",
		relation = "pemberi_order_gelap",
		notes = "Mas Sliwer menyebar selebaran gelap di SD dan kabur ke pintu belakang Ruko RK-02 setelah ditolak pemain.",
	},
	{
		fromId = "pak_surya",
		toId = "quest_pak_rt",
		relation = "pemohon_izin_ruko",
		notes = "Mengajukan pembukaan Ruko RK-02 bernama Surya Mandiri sambil mengirim tantangan perang tarif admin Rp0.",
	},
} :: { RelationshipEdge }

StoryConfig.ConflictSeeds = {
	{
		id = "seed_halaman_robek_paman",
		plantedInMissionId = "b1_m1_kopi_bu_tini",
		payoffStatus = "resolved_season1",
		summary = "Halaman belakang Buku Catatan Paman robek separuh dan sempat memicu fitnah selisih uang setoran 14 warga lansia.",
		bab4Hook = "Keteladanan Paman Hendra menjadi modal kepercayaan utama warga RW 02 saat menghadapi promo agresif Pak Surya.",
	},
	{
		id = "seed_ruko_tersegel_rk02",
		plantedInMissionId = "b1_m4_rapat_balai_rt",
		payoffStatus = "active_cliffhanger_bab4",
		summary = "Lampu ruko tersegel seberang gang masjid menyala malam-malam, lalu terungkap milik koperasi lama berkode kavling RK-02 yang diklaim Pak Surya.",
		bab4Hook = "Bab 4 akan membongkar bagaimana Pak Surya memperoleh duplikat kunci RK-02 dan hak sewa koperasi desa lima tahun silam.",
	},
	{
		id = "seed_perang_tarif_admin_nol",
		plantedInMissionId = "b3_m3_amplop_seberang_jalan",
		payoffStatus = "active_cliffhanger_bab4",
		summary = "Surat tanpa perangko berinisial 'S.' menantang loket pemain dengan promo biaya admin Rp0 di Ruko Surya Mandiri pekan depan.",
		bab4Hook = "Bab 4 mempertemukan kualitas layanan tulus & kecepatan loket pemain melawan bakar uang sementara milik Loket Terpadu Surya Mandiri.",
	},
	{
		id = "seed_jaringan_oknum_seberang",
		plantedInMissionId = "b2_m3_struk_editan",
		payoffStatus = "active_cliffhanger_bab4",
		summary = "Mas Sliwer dan Bang Gertak terbukti bukan penipu tunggal, melainkan suruhan yang berlindung di balik halaman Ruko RK-02.",
		bab4Hook = "Bab 4 menghadirkan modus gangguan baru serta pilihan apakah mantan pesuruh lokal akan berbalik menjadi saksi bagi RW 02.",
	},
} :: { ConflictSeed }

-- ============================================================================
-- HELPER KUERI CERITA & VALIDASI GRAF OTOMATIS
-- ============================================================================
function StoryConfig.getNpc(npcId: string): QuestNpcSpec?
	if typeof(npcId) ~= "string" then
		return nil
	end
	return NPCS[npcId]
end

function StoryConfig.getMission(missionId: string): MissionDef?
	if typeof(missionId) ~= "string" then
		return nil
	end
	return MISSION_BY_ID[missionId]
end

function StoryConfig.getStep(missionId: string, stepIndex: number): MissionStep?
	local m = StoryConfig.getMission(missionId)
	if not m then
		return nil
	end
	return m.steps[stepIndex]
end

function StoryConfig.getChapter(chapterNum: number): ChapterDef?
	return CHAPTER_BY_NUM[chapterNum]
end

function StoryConfig.getChapterMissions(chapterNum: number): { MissionDef }
	local out: { MissionDef } = {}
	local ch = CHAPTER_BY_NUM[chapterNum]
	if not ch then
		return out
	end
	for _, mId in ipairs(ch.missionIds) do
		local m = MISSION_BY_ID[mId]
		if m then
			table.insert(out, m)
		end
	end
	return out
end

function StoryConfig.isChapterComplete(chapterNum: number, completedMissions: { [string]: boolean }?): boolean
	if typeof(completedMissions) ~= "table" then
		return false
	end
	local ch = CHAPTER_BY_NUM[chapterNum]
	if not ch or #ch.missionIds == 0 then
		return false
	end
	for _, mId in ipairs(ch.missionIds) do
		if completedMissions[mId] ~= true then
			return false
		end
	end
	return true
end

function StoryConfig.isBab1Complete(completedMissions: { [string]: boolean }?): boolean
	return StoryConfig.isChapterComplete(1, completedMissions)
end

function StoryConfig.isSeason1Complete(completedMissions: { [string]: boolean }?): boolean
	for _, ch in ipairs(CHAPTERS) do
		if not StoryConfig.isChapterComplete(ch.chapter, completedMissions) then
			return false
		end
	end
	return #CHAPTERS > 0
end

-- Menghitung bab aktif pemain secara deterministik dari daftar misi yang sudah selesai
-- (tanpa mereset progres pemain yang sedang di tengah Bab 1, Bab 2, atau Bab 3).
function StoryConfig.computeCurrentChapter(completedMissions: { [string]: boolean }?, activeMissionId: string?): number
	if typeof(activeMissionId) == "string" and activeMissionId ~= "" then
		local activeM = MISSION_BY_ID[activeMissionId]
		if activeM then
			return activeM.chapter
		end
	end
	local done = if typeof(completedMissions) == "table" then completedMissions else {}
	local highestChapter = 1
	for _, ch in ipairs(CHAPTERS) do
		if not StoryConfig.isChapterComplete(ch.chapter, done) then
			return ch.chapter
		end
		highestChapter = ch.chapter
	end
	return highestChapter
end

function StoryConfig.getNpcIdleText(npcId: string, completedMissions: { [string]: boolean }?): string
	local spec = StoryConfig.getNpc(npcId)
	if not spec then
		return ""
	end
	if StoryConfig.isSeason1Complete(completedMissions) then
		return spec.idleAfterSeason1
	elseif StoryConfig.isChapterComplete(2, completedMissions) then
		return spec.idleAfterBab2
	elseif StoryConfig.isChapterComplete(1, completedMissions) then
		return spec.idleAfterBab1
	end
	return spec.idleDuringBab1
end

function StoryConfig.getBestUnlockedTitleLabel(unlockedTitles: { [string]: boolean }?): string
	if typeof(unlockedTitles) == "table" then
		for _, tId in ipairs(StoryConfig.TitlePriorityOrder) do
			if unlockedTitles[tId] == true and StoryConfig.Titles[tId] then
				return "Gelar: " .. StoryConfig.Titles[tId]
			end
		end
	end
	return "Pendatang Baru Kampung"
end

function StoryConfig.getAvailableMissionIds(
	prologueDone: boolean,
	activeMissionId: string,
	completedMissions: { [string]: boolean }?
): { string }
	local out: { string } = {}
	if not prologueDone or activeMissionId ~= "" then
		return out
	end
	local done = completedMissions or {}
	for _, m in ipairs(MISSIONS) do
		if done[m.id] ~= true then
			local ready = true
			for _, reqId in ipairs(m.requiresCompleted) do
				if done[reqId] ~= true then
					ready = false
					break
				end
			end
			if ready then
				table.insert(out, m.id)
			end
		end
	end
	return out
end

-- Pemeriksa konsistensi terprogram untuk seluruh graf cerita (bab, prasyarat DAG, NPC, langkah, reward, cliffhanger).
function StoryConfig.validateGraph(): (boolean, { string }, { [string]: any })
	local errors: { string } = {}
	local seenMissionIds: { [string]: boolean } = {}
	local seenCodes: { [string]: boolean } = {}
	local seenLoreIds: { [string]: boolean } = {}
	local cliffhangerCount = 0

	if #CHAPTERS < 3 then
		table.insert(errors, "Jumlah bab playable kurang dari 3")
	end

	for idx, ch in ipairs(CHAPTERS) do
		if ch.chapter ~= idx then
			table.insert(errors, string.format("Nomor bab tidak berurutan pada indeks %d (dapat %s)", idx, tostring(ch.chapter)))
		end
		if (ch :: any).status ~= "playable" then
			table.insert(errors, string.format("Bab %d bukan status playable", ch.chapter))
		end
		if #ch.missionIds == 0 then
			table.insert(errors, string.format("Bab %d tidak memiliki misi", ch.chapter))
		end
	end

	for idx, m in ipairs(MISSIONS) do
		if seenMissionIds[m.id] then
			table.insert(errors, "Duplikasi mission.id: " .. tostring(m.id))
		end
		seenMissionIds[m.id] = true

		if seenCodes[m.code] then
			table.insert(errors, "Duplikasi mission.code: " .. tostring(m.code))
		end
		seenCodes[m.code] = true

		if m.order ~= idx then
			table.insert(errors, string.format("Urutan order misi %s (%d) tidak sama dengan indeks %d", m.id, m.order, idx))
		end

		if not CHAPTER_BY_NUM[m.chapter] then
			table.insert(errors, string.format("Misi %s merujuk bab tidak valid: %s", m.id, tostring(m.chapter)))
		end

		if not NPCS[m.giverNpcId] then
			table.insert(errors, string.format("Misi %s merujuk giverNpcId tidak dikenal: %s", m.id, tostring(m.giverNpcId)))
		end

		if #m.introDialogue == 0 then
			table.insert(errors, string.format("Misi %s tidak memiliki introDialogue", m.id))
		end

		if #m.steps == 0 then
			table.insert(errors, string.format("Misi %s tidak memiliki langkah (steps)", m.id))
		end

		for sIdx, st in ipairs(m.steps) do
			if st.kind == "talk_npc" then
				if not st.targetNpcId or not NPCS[st.targetNpcId] then
					table.insert(errors, string.format("Misi %s step %d talk_npc memiliki targetNpcId tidak valid", m.id, sIdx))
				end
				if st.waypoint ~= "npc" then
					table.insert(errors, string.format("Misi %s step %d talk_npc wajib waypoint='npc'", m.id, sIdx))
				end
				if not st.dialogue or #st.dialogue == 0 then
					table.insert(errors, string.format("Misi %s step %d talk_npc tidak memiliki dialog", m.id, sIdx))
				end
			elseif st.kind == "serve_customers" then
				if not st.targetCount or st.targetCount < 1 then
					table.insert(errors, string.format("Misi %s step %d serve_customers wajib targetCount >= 1", m.id, sIdx))
				end
				if st.waypoint ~= "own_plot" then
					table.insert(errors, string.format("Misi %s step %d serve_customers wajib waypoint='own_plot'", m.id, sIdx))
				end
			elseif st.kind == "reject_fraud" then
				if not st.storyCustomer or st.storyCustomer.archetypeId == "" or st.storyCustomer.displayName == "" then
					table.insert(errors, string.format("Misi %s step %d reject_fraud wajib punya storyCustomer lengkap", m.id, sIdx))
				end
				if st.waypoint ~= "own_plot" then
					table.insert(errors, string.format("Misi %s step %d reject_fraud wajib waypoint='own_plot'", m.id, sIdx))
				end
			else
				table.insert(errors, string.format("Misi %s step %d memiliki kind tidak dikenal: %s", m.id, sIdx, tostring(st.kind)))
			end
		end

		if not m.reward or m.reward.loreId == "" or m.reward.loreTitle == "" or m.reward.loreBody == "" then
			table.insert(errors, string.format("Misi %s memiliki reward lore tidak lengkap", m.id))
		else
			if seenLoreIds[m.reward.loreId] then
				table.insert(errors, "Duplikasi loreId: " .. m.reward.loreId)
			end
			seenLoreIds[m.reward.loreId] = true
		end

		if m.reward and m.reward.titleId and not StoryConfig.Titles[m.reward.titleId] then
			table.insert(errors, string.format("Misi %s merujuk titleId tidak terdaftar: %s", m.id, m.reward.titleId))
		end
		if m.reward and m.reward.cosmeticId and not StoryConfig.Cosmetics[m.reward.cosmeticId] then
			table.insert(errors, string.format("Misi %s merujuk cosmeticId tidak terdaftar: %s", m.id, m.reward.cosmeticId))
		end

		if m.isSeasonCliffhanger == true then
			cliffhangerCount += 1
		end
	end

	-- Cek prasyarat ada dan bebas siklus / yatim dengan simulasi penyelesaian dari awal sampai akhir
	for _, m in ipairs(MISSIONS) do
		for _, reqId in ipairs(m.requiresCompleted) do
			if not MISSION_BY_ID[reqId] then
				table.insert(errors, string.format("Misi %s bergantung pada prasyarat tidak dikenal: %s", m.id, tostring(reqId)))
			end
		end
	end

	local simDone: { [string]: boolean } = {}
	local simWalkOrder: { string } = {}
	local maxPasses = #MISSIONS + 2
	for _ = 1, maxPasses do
		local avail = StoryConfig.getAvailableMissionIds(true, "", simDone)
		if #avail == 0 then
			break
		end
		for _, nextId in ipairs(avail) do
			simDone[nextId] = true
			table.insert(simWalkOrder, nextId)
		end
	end

	if #simWalkOrder ~= #MISSIONS then
		table.insert(
			errors,
			string.format("Graf prasyarat macet/siklus: hanya %d dari %d misi dapat dicapai dari Prolog", #simWalkOrder, #MISSIONS)
		)
	end

	local lastMission = MISSIONS[#MISSIONS]
	if not lastMission or lastMission.isSeasonCliffhanger ~= true then
		table.insert(errors, "Misi penutup Musim 1 wajib bertanda isSeasonCliffhanger = true")
	end
	if cliffhangerCount ~= 1 then
		table.insert(errors, string.format("Tepat 1 misi wajib bertanda isSeasonCliffhanger, ditemukan %d", cliffhangerCount))
	end

	-- Cek CastRegistry, Relationships, dan ConflictSeeds
	for _, edge in ipairs(StoryConfig.Relationships) do
		if not StoryConfig.CastRegistry[edge.fromId] then
			table.insert(errors, "Relationships.fromId tidak ada di CastRegistry: " .. tostring(edge.fromId))
		end
		if not StoryConfig.CastRegistry[edge.toId] then
			table.insert(errors, "Relationships.toId tidak ada di CastRegistry: " .. tostring(edge.toId))
		end
	end

	local activeHooks = 0
	for _, seed in ipairs(StoryConfig.ConflictSeeds) do
		if not MISSION_BY_ID[seed.plantedInMissionId] then
			table.insert(errors, "ConflictSeed merujuk misi tidak dikenal: " .. tostring(seed.plantedInMissionId))
		end
		if seed.payoffStatus == "active_cliffhanger_bab4" then
			activeHooks += 1
		end
	end
	if activeHooks < 2 then
		table.insert(errors, "ConflictSeeds wajib memiliki minimal 2 benih aktif menuju Bab 4")
	end

	return #errors == 0, errors, {
		chapterCount = #CHAPTERS,
		missionCount = #MISSIONS,
		reachableCount = #simWalkOrder,
		castCount = (function()
			local n = 0
			for _ in pairs(StoryConfig.CastRegistry) do
				n += 1
			end
			return n
		end)(),
		relationshipCount = #StoryConfig.Relationships,
		conflictSeedCount = #StoryConfig.ConflictSeeds,
		seasonCliffhangerLabel = StoryConfig.SEASON_CLIFFHANGER_LABEL,
	}
end

return table.freeze(StoryConfig)
end)()

__MODS.DataTemplate = (function()
-- (embedded verbatim from src/server/DataTemplate.luau)
-- DataTemplate.luau
-- Template awal PlayerData Schema v2 & fungsi migrasi/sanitasi lossless v1 -> v2 (Server-only).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DenominationsConfig = __MODS.DenominationsConfig
local PPOBConfig = __MODS.PPOBConfig
local UpgradesConfig = __MODS.UpgradesConfig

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
					idpel = cleanSafeString(item.idpel, "", 24),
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
end)()

-- Spy & Stub layanan server untuk menjalankan StoryService.luau secara deterministik penuh
local spyState = {
	saveCount = 0,
	saveLog = {} :: { string },
	toasts = {} :: { { level: string, text: string } },
	queuedStoryCustomers = {} :: { { plotIndex: number, opts: any } },
	clearedStoryQueues = 0,
	analyticsEvents = {} :: { { name: string, value: number, fields: any } },
	openingStepByPlot = {} :: { [number]: number },
	openingCompletedCb = nil :: any,
	storyHookCb = nil :: any,
	playerDataByPlayer = {} :: { [any]: any },
	plotByPlayer = {} :: { [any]: number },
}

__MODS.DataService = {
	savePlayer = function(pl: any, _releaseLock: boolean?): boolean
		spyState.saveCount += 1
		local d = spyState.playerDataByPlayer[pl]
		local sp = d and d.storyProgress
		local tag = if sp
			then string.format("ch=%d|act=%s|st=%d|pr=%d", sp.chapter or 0, tostring(sp.activeMissionId), sp.activeStepIndex or 0, sp.stepProgress or 0)
			else "nil"
		table.insert(spyState.saveLog, tag)
		return true
	end,
	simulateRoundTripForTest = function(pl: any): (boolean, any, string?)
		local d = spyState.playerDataByPlayer[pl]
		if not d then
			return false, nil, "no data"
		end
		local cloned = __MODS.DataTemplate.cloneForSave(d)
		local reconciled = __MODS.DataTemplate.reconcile(cloned)
		return true, reconciled, nil
	end,
}

__MODS.EconomyService = {
	getPlayerData = function(pl: any): any
		return spyState.playerDataByPlayer[pl]
	end,
	sendToast = function(_pl: any, level: string, text: string)
		table.insert(spyState.toasts, { level = level, text = text })
	end,
}

__MODS.PlotService = {
	getPlayerPlotIndex = function(pl: any): number?
		return spyState.plotByPlayer[pl]
	end,
}

__MODS.OpeningService = {
	step = function(plotIndex: number): number
		return spyState.openingStepByPlot[plotIndex] or 0
	end,
	onCompleted = function(cb: any)
		spyState.openingCompletedCb = cb
	end,
}

__MODS.QuestService = {
	onStoryHook = function(cb: any)
		spyState.storyHookCb = cb
	end,
}

__MODS.CustomerService = {
	queueStoryCustomer = function(plotIndex: number, opts: any): boolean
		table.insert(spyState.queuedStoryCustomers, { plotIndex = plotIndex, opts = opts })
		return true
	end,
	clearStoryCustomerQueue = function(_plotIndex: number)
		spyState.clearedStoryQueues += 1
	end,
}

__MODS.AnalyticsService = {
	logCustom = function(_pl: any, name: string, value: number, fields: any?)
		table.insert(spyState.analyticsEvents, { name = name, value = value, fields = fields })
	end,
}

local StoryService = (function()
-- (embedded verbatim from src/server/StoryService.luau)
-- StoryService.luau
-- Layanan cerita utama model GTA yang 100% server-authoritative untuk Tycoon Loket PPOB.
-- Menjamin:
-- 1. Validasi server ketat (tipe, panjang, UTF-8, allowlist ID, rate limit, jarak NPC <= 16 stud).
-- 2. TIDAK ADA sumber uang atau reputasi baru (hadiah murni naratif & kosmetik lokal).
-- 3. Pelanggan khusus cerita Misi 1.3 ("Bang Modusan") MENGGANTIKAN satu kedatangan reguler via CustomerService
--    dengan cooldown anti-farming (tidak menambah jumlah kedatangan / reputasi ekstra).
-- 4. Pemain lama (save lama tanpa field storyProgress) otomatis prologueDone = true, tidak dipaksa prolog.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Types = __MODS.Types
local RemotesContract = __MODS.RemotesContract
local StoryConfig = __MODS.StoryConfig

local DataTemplate = __MODS.DataTemplate
local DataService = __MODS.DataService
local EconomyService = __MODS.EconomyService
local PlotService = __MODS.PlotService
local OpeningService = __MODS.OpeningService
local QuestService = __MODS.QuestService
local CustomerService = __MODS.CustomerService
local AnalyticsService = __MODS.AnalyticsService

local StoryService = {}

local initialized = false
local remotesFolder: Folder? = nil
local lastActionAt: { [Player]: number } = {}
local lastRecoverAt: { [Player]: number } = {}
local lastStoryCustomerQueuedAt: { [Player]: number } = {}

local function isSafeShortString(v: any, maxLen: number): boolean
	return typeof(v) == "string" and #v <= maxLen and utf8.len(v) ~= nil
end

local function checkRateLimit(player: Player, cooldownSec: number): boolean
	local now = os.clock()
	local prev = lastActionAt[player] or -10
	if now - prev < cooldownSec then
		return false
	end
	lastActionAt[player] = now
	return true
end

local function ensureStoryProgress(data: Types.PlayerData): Types.StoryProgressData
	local dataAny: any = data
	local sp = dataAny.storyProgress
	local isVeteran = (data.totalCustomersServed or 0) > 0
		or (data.rebirthCount or 0) > 0
		or (data.tutorialsCompleted or 0) > 0
	if typeof(sp) ~= "table" then
		sp = {
			introSeen = isVeteran,
			prologueDone = isVeteran,
			chapter = 1,
			activeMissionId = "",
			activeStepIndex = 0,
			stepProgress = 0,
			completedMissions = {},
			unlockedTitles = {},
			unlockedCosmetics = {},
			trackedMissionId = "",
		}
		dataAny.storyProgress = sp
	end
	if typeof(sp.completedMissions) ~= "table" then
		sp.completedMissions = {}
	end
	if typeof(sp.unlockedTitles) ~= "table" then
		sp.unlockedTitles = {}
	end
	if typeof(sp.unlockedCosmetics) ~= "table" then
		sp.unlockedCosmetics = {}
	end
	-- Catatan penting: JANGAN mengeset sp.prologueDone = true di sini berdasarkan
	-- totalCustomersServed > 0 karena saat transaksi pertama (Bu Sari) tuntas,
	-- TransactionService menaikkan totalCustomersServed = 1 tepat sebelum
	-- OpeningService.complete -> StoryService.onOpeningCompleted dipanggil!
	-- Deteksi pemain lama hanya dilakukan saat tabel baru dibuat (baris 57-71) & initPlayer.
	-- Pastikan activeMissionId valid sesuai config saat ini
	if sp.activeMissionId ~= "" then
		local m = StoryConfig.getMission(sp.activeMissionId)
		if not m or sp.completedMissions[sp.activeMissionId] == true then
			sp.activeMissionId = ""
			sp.activeStepIndex = 0
			sp.stepProgress = 0
		else
			sp.activeStepIndex = math.clamp(math.floor(sp.activeStepIndex or 1), 1, #m.steps)
			sp.stepProgress = math.max(0, math.floor(sp.stepProgress or 0))
		end
	end
	-- Sinkronkan nomor bab secara deterministik dari misi yang selesai/aktif tanpa pernah mereset progres lama
	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, sp.activeMissionId)
	return sp :: Types.StoryProgressData
end

local function copyBoolMap(src: { [string]: boolean }?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if typeof(src) == "table" then
		for k, v in pairs(src) do
			if typeof(k) == "string" and v == true then
				out[k] = true
			end
		end
	end
	return out
end

local function countMapKeys(src: { [string]: boolean }?): number
	local n = 0
	if typeof(src) == "table" then
		for _, v in pairs(src) do
			if v == true then
				n += 1
			end
		end
	end
	return n
end

local function resolveNpcWorldPos(npcId: string): Vector3?
	local spec = StoryConfig.getNpc(npcId)
	if not spec then
		return nil
	end
	local mapFolder = Workspace:FindFirstChild("Map")
	local questFolder = if mapFolder then mapFolder:FindFirstChild("QuestNPCs") else nil
	local npcModel = if questFolder then questFolder:FindFirstChild(npcId) else nil
	if npcModel and npcModel:IsA("Model") then
		local promptPart = npcModel:FindFirstChild("PromptPart")
		if promptPart and promptPart:IsA("BasePart") then
			return promptPart.Position
		end
		return npcModel:GetPivot().Position
	end
	return spec.worldPos
end

local function isPlayerAliveNear(player: Player, targetPos: Vector3, maxDist: number): boolean
	local char = player.Character
	if not char then
		return false
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
		return false
	end
	local delta = hrp.Position - targetPos
	local planar = Vector3.new(delta.X, 0, delta.Z).Magnitude
	return planar <= maxDist and math.abs(delta.Y) <= 10.0
end

local function syncPlayerAttributes(player: Player, sp: Types.StoryProgressData)
	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, sp.activeMissionId)
	player:SetAttribute("StoryIntroSeen", sp.introSeen == true)
	player:SetAttribute("StoryPrologueDone", sp.prologueDone == true)
	player:SetAttribute("StoryChapter", sp.chapter)
	player:SetAttribute("StoryActiveMission", sp.activeMissionId)
	player:SetAttribute("StoryStepIndex", sp.activeStepIndex)
	player:SetAttribute("StoryStepProgress", sp.stepProgress)
	player:SetAttribute("StoryCompletedCount", countMapKeys(sp.completedMissions))
	player:SetAttribute("StoryBab1Complete", StoryConfig.isChapterComplete(1, sp.completedMissions))
	player:SetAttribute("StoryBab2Complete", StoryConfig.isChapterComplete(2, sp.completedMissions))
	player:SetAttribute("StoryBab3Complete", StoryConfig.isChapterComplete(3, sp.completedMissions))
	player:SetAttribute("StorySeason1Complete", StoryConfig.isSeason1Complete(sp.completedMissions))
end

local function buildSyncPayload(
	player: Player,
	sp: Types.StoryProgressData,
	eventKind: string?,
	eventData: { [string]: any }?
): { [string]: any }
	local available = StoryConfig.getAvailableMissionIds(sp.prologueDone, sp.activeMissionId, sp.completedMissions)
	local tracked = sp.trackedMissionId
	if sp.activeMissionId ~= "" then
		tracked = sp.activeMissionId
	elseif tracked ~= "" then
		local stillAvail = false
		for _, id in ipairs(available) do
			if id == tracked then
				stillAvail = true
				break
			end
		end
		if not stillAvail then
			tracked = available[1] or ""
		end
	elseif #available > 0 then
		tracked = available[1]
	end

	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, sp.activeMissionId)
	return {
		introSeen = sp.introSeen == true,
		prologueDone = sp.prologueDone == true,
		chapter = sp.chapter,
		activeMissionId = sp.activeMissionId,
		activeStepIndex = sp.activeStepIndex,
		stepProgress = sp.stepProgress,
		completedMissions = copyBoolMap(sp.completedMissions),
		unlockedTitles = copyBoolMap(sp.unlockedTitles),
		unlockedCosmetics = copyBoolMap(sp.unlockedCosmetics),
		trackedMissionId = tracked,
		availableMissionIds = available,
		bab1Complete = StoryConfig.isChapterComplete(1, sp.completedMissions),
		bab2Complete = StoryConfig.isChapterComplete(2, sp.completedMissions),
		bab3Complete = StoryConfig.isChapterComplete(3, sp.completedMissions),
		season1Complete = StoryConfig.isSeason1Complete(sp.completedMissions),
		event = if eventKind then { kind = eventKind, data = eventData or {} } else nil,
	}
end

local function pushStorySync(
	player: Player,
	sp: Types.StoryProgressData,
	eventKind: string?,
	eventData: { [string]: any }?
)
	syncPlayerAttributes(player, sp)
	if not remotesFolder or not player.Parent then
		return
	end
	local remoteName = (RemotesContract.ServerToClient :: any).StorySync or "StorySync"
	local remote = remotesFolder:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireClient(player, buildSyncPayload(player, sp, eventKind, eventData))
	end
end

local function savePlayerAsync(player: Player)
	task.spawn(function()
		if player.Parent then
			pcall(DataService.savePlayer, player, false)
		end
	end)
end

-- Antrekan pelanggan khusus cerita (mis. Bang Modusan Misi 1.3) MENGGANTIKAN satu kedatangan reguler.
-- Memakai cooldown anti-farming sehingga abandon/restart tidak bisa memproduksi pelanggan penipu ekstra.
local function tryQueueStoryCustomerForStep(player: Player, mission: StoryConfig.MissionDef, step: StoryConfig.MissionStep)
	if step.kind ~= "reject_fraud" or not step.storyCustomer then
		return
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		return
	end
	local now = os.clock()
	local lastQueued = lastStoryCustomerQueuedAt[player] or -1000
	if now - lastQueued < StoryConfig.STORY_CUSTOMER_REQUEUE_COOLDOWN_SEC then
		return
	end
	local csAny: any = CustomerService
	if typeof(csAny.queueStoryCustomer) == "function" then
		local ok, queued = pcall(csAny.queueStoryCustomer, plotIndex, {
			archetypeId = step.storyCustomer.archetypeId,
			displayName = step.storyCustomer.displayName,
			greeting = step.storyCustomer.greeting,
			missionId = mission.id,
		})
		if ok and queued == true then
			lastStoryCustomerQueuedAt[player] = now
		end
	end
end

local function completeMission(
	player: Player,
	sp: Types.StoryProgressData,
	mission: StoryConfig.MissionDef,
	overrideDialogue: { StoryConfig.DialogueLine }?
)
	local prevChapter = sp.chapter
	sp.completedMissions[mission.id] = true
	sp.activeMissionId = ""
	sp.activeStepIndex = 0
	sp.stepProgress = 0
	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, "")

	if mission.reward.titleId and mission.reward.titleId ~= "" then
		sp.unlockedTitles[mission.reward.titleId] = true
	end
	if mission.reward.cosmeticId and mission.reward.cosmeticId ~= "" then
		sp.unlockedCosmetics[mission.reward.cosmeticId] = true
	end

	local nextAvail = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
	sp.trackedMissionId = nextAvail[1] or ""

	AnalyticsService.logCustom(player, "story_mission_completed", mission.order, {
		missionId = mission.id,
		chapter = mission.chapter,
		nextChapter = sp.chapter,
		isFinale = mission.isChapterFinale == true,
		isCliffhanger = mission.isSeasonCliffhanger == true,
	})
	if sp.chapter > prevChapter then
		AnalyticsService.logCustom(player, "story_chapter_advanced", sp.chapter, {
			fromChapter = prevChapter,
			toChapter = sp.chapter,
		})
	end

	local eventKind = if mission.isChapterFinale then "chapter_completed" else "mission_completed"
	pushStorySync(player, sp, eventKind, {
		missionId = mission.id,
		chapter = mission.chapter,
		nextChapter = sp.chapter,
		isSeasonCliffhanger = mission.isSeasonCliffhanger == true,
		code = mission.code,
		title = mission.title,
		bannerTitle = mission.completeBannerTitle,
		bannerSub = mission.completeBannerSub,
		cosmeticId = mission.reward.cosmeticId,
		cosmeticLabel = mission.reward.cosmeticLabel,
		titleLabel = mission.reward.titleLabel,
		milestoneHintText = mission.reward.milestoneHintText,
		dialogue = overrideDialogue or mission.completeDialogue,
		npcId = mission.giverNpcId,
	})
	savePlayerAsync(player)
end

local function advanceMissionStep(
	player: Player,
	sp: Types.StoryProgressData,
	mission: StoryConfig.MissionDef,
	stepDialogue: { StoryConfig.DialogueLine }?,
	npcIdForCamera: string?
)
	local nextIndex = sp.activeStepIndex + 1
	if nextIndex > #mission.steps then
		completeMission(player, sp, mission, stepDialogue)
		return
	end

	sp.activeStepIndex = nextIndex
	sp.stepProgress = 0
	local nextStep = mission.steps[nextIndex]
	if nextStep then
		tryQueueStoryCustomerForStep(player, mission, nextStep)
	end

	pushStorySync(player, sp, "step_updated", {
		missionId = mission.id,
		stepIndex = nextIndex,
		dialogue = stepDialogue,
		npcId = npcIdForCamera,
		objectiveText = if nextStep then nextStep.objectiveText else "",
	})
	savePlayerAsync(player)
end

local function handleInteractNpc(player: Player, rawNpcId: any)
	if not isSafeShortString(rawNpcId, 64) then
		return
	end
	local npcId = rawNpcId :: string
	local npcSpec = StoryConfig.getNpc(npcId)
	if not npcSpec then
		return
	end

	local npcPos = resolveNpcWorldPos(npcId)
	if not npcPos or not isPlayerAliveNear(player, npcPos, StoryConfig.MAX_INTERACT_DISTANCE) then
		EconomyService.sendToast(player, "info", "Dekati " .. npcSpec.displayName .. " dulu buat ngobrol, ya.")
		return
	end

	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)

	-- 1. Jika pemain masih di tengah Prolog (Opening belum beres), beri dialog hangat tanpa kunci
	if not sp.prologueDone then
		pushStorySync(player, sp, "dialogue", {
			npcId = npcId,
			allowQuestModal = true,
			lines = {
				{
					speaker = npcSpec.displayName,
					role = npcSpec.roleTitle,
					text = npcSpec.idleBeforeBab1,
				},
			},
		})
		return
	end

	-- 2. Jika ada misi aktif
	if sp.activeMissionId ~= "" then
		local activeMission = StoryConfig.getMission(sp.activeMissionId)
		local activeStep = if activeMission then activeMission.steps[sp.activeStepIndex] else nil

		if activeMission and activeStep then
			-- Cocok dengan langkah talk_npc aktif -> majukan langkah / selesaikan misi!
			if activeStep.kind == "talk_npc" and activeStep.targetNpcId == npcId then
				advanceMissionStep(player, sp, activeMission, activeStep.dialogue, npcId)
				return
			end

			-- Jika pemain sedang di langkah reject_fraud dan balik ngobrol dengan pemberi misi / kontak langkah sebelumnya,
			-- bantu antrekan ulang pelanggan cerita secara aman (hanya jika cooldown terpenuhi) + beri pengingat kontekstual.
			local prevStep = if sp.activeStepIndex > 1 then activeMission.steps[sp.activeStepIndex - 1] else nil
			local prevNpcId = if prevStep then prevStep.targetNpcId else nil
			if activeStep.kind == "reject_fraud" and (npcId == activeMission.giverNpcId or (prevNpcId ~= nil and npcId == prevNpcId)) then
				tryQueueStoryCustomerForStep(player, activeMission, activeStep)
				local fraudName = if activeStep.storyCustomer and activeStep.storyCustomer.displayName ~= ""
					then activeStep.storyCustomer.displayName
					else "oknum penipu"
				pushStorySync(player, sp, "dialogue", {
					npcId = npcId,
					allowQuestModal = true,
					lines = {
						{
							speaker = npcSpec.displayName,
							role = npcSpec.roleTitle,
							text = "Balik ke loketmu dan pastikan papannya BUKA ya! Begitu " .. fraudName .. " mampir beraksi, langsung tolak tegas di meja kasir!",
						},
					},
				})
				return
			end

			-- Jika bicara dengan NPC pemberi misi aktif sambil langkah belum selesai -> pengingat ramah
			if npcId == activeMission.giverNpcId then
				pushStorySync(player, sp, "dialogue", {
					npcId = npcId,
					allowQuestModal = true,
					lines = {
						{
							speaker = npcSpec.displayName,
							role = npcSpec.roleTitle,
							text = "Masih jalan misi '" .. activeMission.title .. "' nih! Tujuan sekarang: " .. activeStep.objectiveText .. ".",
						},
					},
				})
				return
			end
		end
	end

	-- 3. Jika tidak ada misi aktif, cek apakah NPC ini menawarkan misi cerita yang siap dimulai!
	if sp.activeMissionId == "" then
		local availIds = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
		for _, mId in ipairs(availIds) do
			local m = StoryConfig.getMission(mId)
			if m and m.giverNpcId == npcId then
				sp.activeMissionId = m.id
				sp.activeStepIndex = 1
				sp.stepProgress = 0
				sp.trackedMissionId = m.id
				sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, m.id)
				local firstStep = m.steps[1]
				if firstStep then
					tryQueueStoryCustomerForStep(player, m, firstStep)
				end
				AnalyticsService.logCustom(player, "story_mission_started", m.order, {
					missionId = m.id,
					chapter = m.chapter,
				})
				pushStorySync(player, sp, "mission_started", {
					missionId = m.id,
					chapter = m.chapter,
					code = m.code,
					title = m.title,
					subtitle = m.subtitle,
					npcId = npcId,
					dialogue = m.introDialogue,
					objectiveText = if firstStep then firstStep.objectiveText else "",
				})
				savePlayerAsync(player)
				return
			end
		end
	end

	-- 4. Tidak ada langkah cerita di NPC ini -> sapaan kontekstual per bab + tombol opsional buka Misi Harian
	local idleText = StoryConfig.getNpcIdleText(npcId, sp.completedMissions)

	pushStorySync(player, sp, "dialogue", {
		npcId = npcId,
		allowQuestModal = true,
		lines = {
			{
				speaker = npcSpec.displayName,
				role = npcSpec.roleTitle,
				text = idleText,
			},
		},
	})
end

local function handleStoryRemote(player: Player, rawAction: any, rawArg: any)
	if not isSafeShortString(rawAction, 32) then
		return
	end
	local action = rawAction :: string
	local cooldown = if action == "request_sync" then 0.45 else StoryConfig.ACTION_RATE_LIMIT_SEC
	if not checkRateLimit(player, cooldown) then
		return
	end

	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)

	if action == "request_sync" then
		pushStorySync(player, sp, nil, nil)
		return
	elseif action == "finish_intro" then
		if not sp.introSeen then
			sp.introSeen = true
			AnalyticsService.logCustom(player, "story_intro_seen", 1)
			pushStorySync(player, sp, nil, nil)
			savePlayerAsync(player)
		end
		return
	elseif action == "interact_npc" then
		handleInteractNpc(player, rawArg)
		return
	elseif action == "abandon_mission" then
		if sp.activeMissionId == "" then
			return
		end
		local prevId = sp.activeMissionId
		local prevMission = StoryConfig.getMission(prevId)
		sp.activeMissionId = ""
		sp.activeStepIndex = 0
		sp.stepProgress = 0
		local avail = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
		sp.trackedMissionId = avail[1] or ""
		-- Anti-farming: tahan antrean pelanggan cerita bila pemain membatalkan misi aktif
		lastStoryCustomerQueuedAt[player] = math.max(
			lastStoryCustomerQueuedAt[player] or 0,
			os.clock() + (StoryConfig.STORY_CUSTOMER_ABANDON_COOLDOWN_SEC - StoryConfig.STORY_CUSTOMER_REQUEUE_COOLDOWN_SEC)
		)
		local csAny: any = CustomerService
		local plotIndex = PlotService.getPlayerPlotIndex(player)
		if plotIndex and typeof(csAny.clearStoryCustomerQueue) == "function" then
			pcall(csAny.clearStoryCustomerQueue, plotIndex)
		end
		pushStorySync(player, sp, "mission_abandoned", {
			missionId = prevId,
			title = if prevMission then prevMission.title else prevId,
		})
		EconomyService.sendToast(player, "info", "Misi dijeda. Kamu bebas jualan atau mulai lagi nanti lewat warga bertanda!")
		savePlayerAsync(player)
		return
	elseif action == "track_mission" then
		if rawArg ~= nil and not isSafeShortString(rawArg, 64) then
			return
		end
		local wanted = if typeof(rawArg) == "string" then rawArg else ""
		if wanted == "" then
			sp.trackedMissionId = ""
			pushStorySync(player, sp, nil, nil)
			return
		end
		if StoryConfig.getMission(wanted) ~= nil then
			sp.trackedMissionId = wanted
			pushStorySync(player, sp, nil, nil)
		end
		return
	elseif action == "recover_stuck_step" then
		local now = os.clock()
		local prevRec = lastRecoverAt[player] or -10
		if now - prevRec < 5.0 then
			EconomyService.sendToast(player, "warn", "Tunggu sebentar sebelum mengulang langkah misi lagi.")
			return
		end
		lastRecoverAt[player] = now

		-- Tidak pernah menghapus completedMissions, unlockedTitles, unlockedCosmetics, atau progres bab sebelumnya!
		local plotIndex = PlotService.getPlayerPlotIndex(player)
		local openingStep = if plotIndex then OpeningService.step(plotIndex) else 0
		local recoveredMsg = ""

		if (not sp.prologueDone) and (openingStep == 0 or (data.totalCustomersServed or 0) >= 1) then
			sp.prologueDone = true
			sp.introSeen = true
			recoveredMsg = "Status prolog sudah dipulihkan! Misi warga siap dilanjutkan."
		end

		if sp.activeMissionId ~= "" then
			local m = StoryConfig.getMission(sp.activeMissionId)
			if not m or sp.completedMissions[sp.activeMissionId] == true then
				sp.activeMissionId = ""
				sp.activeStepIndex = 0
				sp.stepProgress = 0
				local avail = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
				sp.trackedMissionId = avail[1] or ""
				recoveredMsg = "Penanda misi lama yang tidak sinkron sudah dibersihkan. Silakan lanjut dari misi tersedia."
			else
				sp.activeStepIndex = math.clamp(math.floor(sp.activeStepIndex or 1), 1, #m.steps)
				sp.stepProgress = 0
				local st = m.steps[sp.activeStepIndex]
				if st and st.kind == "reject_fraud" then
					-- Bersihkan antrean pelanggan cerita lama & antrekan ulang dengan aman
					lastStoryCustomerQueuedAt[player] = nil
					local csAny: any = CustomerService
					if plotIndex and typeof(csAny.clearStoryCustomerQueue) == "function" then
						pcall(csAny.clearStoryCustomerQueue, plotIndex)
					end
					tryQueueStoryCustomerForStep(player, m, st)
				end
				recoveredMsg = string.format(
					"Langkah '%s' pada misi %s sudah diulang dengan aman. Progres bab sebelumnya tetap utuh!",
					if st then st.shortObjective else "aktif",
					m.code
				)
			end
		elseif recoveredMsg == "" then
			local avail = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
			sp.trackedMissionId = avail[1] or ""
			recoveredMsg = if #avail > 0
				then "Penanda misi aktif disegarkan. Ikuti penanda warga yang menyala!"
				else "Tidak ada misi nyangkut saat ini. Semua progres ceritamu tersimpan aman."
		end

		AnalyticsService.logCustom(player, "story_step_recovered", sp.chapter, {
			missionId = sp.activeMissionId,
			stepIndex = sp.activeStepIndex,
		})
		pushStorySync(player, sp, "step_recovered", {
			missionId = sp.activeMissionId,
			stepIndex = sp.activeStepIndex,
			message = recoveredMsg,
		})
		EconomyService.sendToast(player, "info", recoveredMsg)
		savePlayerAsync(player)
		return
	end
end

local function onGameplayEvent(player: Player, eventName: string, payload: { [string]: any }?)
	if not player or not player.Parent then
		return
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)
	if sp.activeMissionId == "" then
		return
	end

	local mission = StoryConfig.getMission(sp.activeMissionId)
	local step = if mission then mission.steps[sp.activeStepIndex] else nil
	if not mission or not step then
		return
	end

	if eventName == "transaction_completed" and step.kind == "serve_customers" then
		local targetCount = math.max(1, step.targetCount or 1)
		sp.stepProgress = math.min(targetCount, sp.stepProgress + 1)
		if sp.stepProgress >= targetCount then
			advanceMissionStep(player, sp, mission, nil, nil)
			EconomyService.sendToast(player, "success", "Target layani warga beres! Lanjut langkah berikutnya di penanda misi.")
		else
			pushStorySync(player, sp, "step_progress", {
				missionId = mission.id,
				stepIndex = sp.activeStepIndex,
				stepProgress = sp.stepProgress,
				targetCount = targetCount,
			})
			EconomyService.sendToast(
				player,
				"info",
				string.format("Misi '%s': %d/%d warga terlayani!", mission.title, sp.stepProgress, targetCount)
			)
			savePlayerAsync(player)
		end
	elseif eventName == "transaction_completed" and step.kind == "reject_fraud" then
		-- Jika pelanggan biasa terlayani saat menunggu Bang Modusan, pastikan antrean Bang Modusan tetap dijadwalkan bila belum aktif
		tryQueueStoryCustomerForStep(player, mission, step)
	elseif eventName == "fraud_rejected" and step.kind == "reject_fraud" then
		local targetCount = math.max(1, step.targetCount or 1)
		sp.stepProgress = math.min(targetCount, sp.stepProgress + 1)
		if sp.stepProgress >= targetCount then
			advanceMissionStep(player, sp, mission, nil, nil)
		else
			pushStorySync(player, sp, "step_progress", {
				missionId = mission.id,
				stepIndex = sp.activeStepIndex,
				stepProgress = sp.stepProgress,
				targetCount = targetCount,
			})
			savePlayerAsync(player)
		end
	end
end

function StoryService.onOpeningCompleted(player: Player, _plotIndex: number)
	if not player or not player.Parent then
		return
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)
	if sp.prologueDone then
		return
	end
	sp.introSeen = true
	sp.prologueDone = true
	local avail = StoryConfig.getAvailableMissionIds(true, "", sp.completedMissions)
	sp.trackedMissionId = avail[1] or ""
	AnalyticsService.logCustom(player, "story_prologue_completed", 1)
	pushStorySync(player, sp, "prologue_completed", {
		message = StoryConfig.Prolog.afterPrologueToast,
	})
	EconomyService.sendToast(player, "info", StoryConfig.Prolog.afterPrologueToast)
	savePlayerAsync(player)
end

function StoryService.initPlayer(player: Player)
	if not player or not player.Parent then
		return
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	local openingStep = if plotIndex then OpeningService.step(plotIndex) else 0

	-- Jika Opening sudah 0 atau save lama (veteran) saat masuk sesi, pastikan prologueDone = true
	local isVeteranOnJoin = (data.totalCustomersServed or 0) > 0
		or (data.rebirthCount or 0) > 0
		or (data.tutorialsCompleted or 0) > 0
	if (openingStep == 0 or isVeteranOnJoin) and not sp.prologueDone then
		sp.prologueDone = true
		sp.introSeen = true
	end
	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, sp.activeMissionId)

	-- Jika pemain masuk kembali saat Misi 1.3 Step 2 aktif, antrekan Bang Modusan menggantikan kedatangan reguler berikutnya
	if sp.activeMissionId ~= "" then
		local m = StoryConfig.getMission(sp.activeMissionId)
		local st = if m then m.steps[sp.activeStepIndex] else nil
		if m and st then
			tryQueueStoryCustomerForStep(player, m, st)
		end
	end

	local shouldPlayIntro = (openingStep == 1) and (not sp.introSeen) and (not sp.prologueDone)
	task.defer(function()
		if not player.Parent then
			return
		end
		pushStorySync(player, sp, if shouldPlayIntro then "play_intro" else nil, nil)
	end)
end

function StoryService.getDebugSnapshot(player: Player): { [string]: any }
	local data = EconomyService.getPlayerData(player)
	if not data then
		return {
			chapter = 1,
			prologueDone = false,
			activeMissionId = "",
			activeMissionTitle = "-",
			activeStepIndex = 0,
			activeStepId = "-",
			activeStepKind = "-",
			objectiveText = "-",
			targetNpcId = "-",
			stepProgress = 0,
			targetCount = 0,
			completedCount = 0,
		}
	end
	local sp = ensureStoryProgress(data)
	local m = if sp.activeMissionId ~= "" then StoryConfig.getMission(sp.activeMissionId) else nil
	local st = if m then m.steps[sp.activeStepIndex] else nil
	return {
		chapter = sp.chapter,
		prologueDone = sp.prologueDone == true,
		activeMissionId = sp.activeMissionId,
		activeMissionTitle = if m then m.title else "-",
		activeStepIndex = sp.activeStepIndex,
		activeStepId = if st then st.id else "-",
		activeStepKind = if st then st.kind else "-",
		objectiveText = if st then st.objectiveText else "-",
		targetNpcId = if st and st.targetNpcId then st.targetNpcId else "-",
		stepProgress = sp.stepProgress,
		targetCount = if st then (st.targetCount or 1) else 0,
		completedCount = countMapKeys(sp.completedMissions),
	}
end

function StoryService.cleanupPlayer(player: Player)
	lastActionAt[player] = nil
	lastRecoverAt[player] = nil
	lastStoryCustomerQueuedAt[player] = nil
end

-- Studio-only QA helpers (tidak pernah aktif di server live/produksi)
function StoryService.getStateForTest(player: Player): { [string]: any }?
	if not RunService:IsStudio() then
		return nil
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return nil
	end
	local sp = ensureStoryProgress(data)
	return buildSyncPayload(player, sp, nil, nil)
end

function StoryService.resetForTest(player: Player, asVeteran: boolean?): (boolean, { [string]: any }?)
	if not RunService:IsStudio() then
		return false, nil
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false, nil
	end
	local vet = asVeteran == true
	local dataAny: any = data
	dataAny.storyProgress = {
		introSeen = vet,
		prologueDone = vet,
		chapter = 1,
		activeMissionId = "",
		activeStepIndex = 0,
		stepProgress = 0,
		completedMissions = {},
		unlockedTitles = {},
		unlockedCosmetics = {},
		trackedMissionId = if vet then "b1_m1_kopi_bu_tini" else "",
	}
	lastActionAt[player] = nil
	lastStoryCustomerQueuedAt[player] = nil
	local sp = ensureStoryProgress(data)
	pushStorySync(player, sp, if not vet then "play_intro" else nil, nil)
	return true, buildSyncPayload(player, sp, nil, nil)
end

function StoryService.dispatchForTest(player: Player, resetRateLimit: boolean?, ...: any): (boolean, string?)
	if not RunService:IsStudio() then
		return false, "studio only"
	end
	if resetRateLimit == true then
		lastActionAt[player] = nil
	end
	local packed = table.pack(...)
	local ok, err = pcall(function()
		handleStoryRemote(player, packed[1], packed[2])
	end)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

local function installStudioBridge()
	if not RunService:IsStudio() then
		return
	end
	local old = ServerScriptService:FindFirstChild("_StudioStoryServerBridge")
	if old then
		old:Destroy()
	end
	local bf = Instance.new("BindableFunction")
	bf.Name = "_StudioStoryServerBridge"
	bf.OnInvoke = function(action: string, arg1: any): (any, any)
		local pl = Players:GetPlayers()[1]
		if action == "validateGraph" then
			local okGraph, errs, summary = StoryConfig.validateGraph()
			return okGraph, {
				ok = okGraph,
				errors = errs,
				summary = summary,
			}
		elseif action == "testVeteranMigration" then
			-- Uji migrasi save v1/v2 lama tanpa storyProgress + save lama di tengah Bab 1 + save lama pasca Bab 1 + pemain baru
			local oldSave = {
				schemaVersion = 2,
				loketName = "Loket Lama Jaya",
				cash = 125000,
				reputation = 34,
				rebirthCount = 0,
				tutorialsCompleted = 5,
				totalCustomersServed = 12,
				upgrades = { sign_level = 2, pc_level = 2, printer_level = 1, drawer_level = 1, counter_unlock = 1 },
			}
			local migrated = DataTemplate.reconcile(oldSave)
			local sp = ensureStoryProgress(migrated)

			local freshDefault = DataTemplate.reconcile({})
			local freshSp = ensureStoryProgress(freshDefault)

			local midBab1Save = DataTemplate.reconcile({
				totalCustomersServed = 4,
				storyProgress = {
					introSeen = true,
					prologueDone = true,
					chapter = 1,
					activeMissionId = "b1_m2_kabar_dermaga",
					activeStepIndex = 1,
					stepProgress = 1,
					completedMissions = { b1_m1_kopi_bu_tini = true },
					unlockedTitles = {},
					unlockedCosmetics = { cangkir_bu_tini = true },
				},
			})
			local midBab1Sp = ensureStoryProgress(midBab1Save)

			local finishedBab1Legacy = DataTemplate.reconcile({
				totalCustomersServed = 10,
				storyProgress = {
					introSeen = true,
					prologueDone = true,
					chapter = 1,
					activeMissionId = "",
					activeStepIndex = 0,
					stepProgress = 0,
					completedMissions = {
						b1_m1_kopi_bu_tini = true,
						b1_m2_kabar_dermaga = true,
						b1_m3_jejak_kasbon = true,
						b1_m4_rapat_balai_rt = true,
					},
					unlockedTitles = { penerus_kios_paman = true, loket_andalan_rw02 = true },
					unlockedCosmetics = { cangkir_bu_tini = true, stiker_anti_kasbon = true, piagam_rw02 = true },
				},
			})
			local finishedBab1Sp = ensureStoryProgress(finishedBab1Legacy)
			local nextAfterBab1 = StoryConfig.getAvailableMissionIds(true, "", finishedBab1Sp.completedMissions)

			local ok = typeof(sp) == "table"
				and sp.introSeen == true
				and sp.prologueDone == true
				and sp.activeMissionId == ""
				and migrated.cash == 125000
				and migrated.reputation == 34
				and migrated.loketName == "Loket Lama Jaya"
				and freshSp.prologueDone == false
				and freshSp.introSeen == false
				and freshSp.chapter == 1
				and midBab1Sp.chapter == 1
				and midBab1Sp.activeMissionId == "b1_m2_kabar_dermaga"
				and midBab1Sp.activeStepIndex == 1
				and midBab1Sp.stepProgress == 1
				and finishedBab1Sp.chapter == 2
				and nextAfterBab1[1] == "b2_m1_arsip_bank"
			return ok, {
				cash = migrated.cash,
				reputation = migrated.reputation,
				storyProgress = sp,
				freshStartsAtArrival = (freshSp.prologueDone == false and freshSp.introSeen == false),
				midBab1Preserved = (midBab1Sp.activeMissionId == "b1_m2_kabar_dermaga" and midBab1Sp.stepProgress == 1),
				bab1LegacyPromotedToBab2 = (finishedBab1Sp.chapter == 2 and nextAfterBab1[1] == "b2_m1_arsip_bank"),
			}
		end
		if not pl then
			return false, "tidak ada pemain"
		end
		if action == "getState" then
			return true, StoryService.getStateForTest(pl)
		elseif action == "testLeaveRejoinRoundTrip" then
			local liveData = EconomyService.getPlayerData(pl)
			if not liveData then
				return false, "PlayerData belum siap"
			end
			local beforeSp = ensureStoryProgress(liveData)
			local beforeChapter = beforeSp.chapter
			local beforeActive = beforeSp.activeMissionId
			local beforeStep = beforeSp.activeStepIndex
			local beforeProg = beforeSp.stepProgress
			local beforeCompleted = countMapKeys(beforeSp.completedMissions)
			local beforeTitles = countMapKeys(beforeSp.unlockedTitles)
			local beforeCosmetics = countMapKeys(beforeSp.unlockedCosmetics)
			local beforePrologue = beforeSp.prologueDone == true

			local savedOk = DataService.savePlayer(pl, false)
			local rtOk, rtData, rtErr = DataService.simulateRoundTripForTest(pl)
			if not rtOk or not rtData then
				return false, "simulateRoundTripForTest gagal: " .. tostring(rtErr)
			end
			-- Terapkan hasil deserialisasi + DataTemplate.reconcile kembali ke sesi & panggil initPlayer (simulasi keluar-masuk server)
			local liveAny: any = liveData
			local rtAny: any = rtData
			liveAny.storyProgress = rtAny.storyProgress
			StoryService.initPlayer(pl)
			local afterState = StoryService.getStateForTest(pl)
			local afterSp = ensureStoryProgress(liveData)
			local match = rtOk
				and afterSp.prologueDone == beforePrologue
				and afterSp.chapter == beforeChapter
				and afterSp.activeMissionId == beforeActive
				and afterSp.activeStepIndex == beforeStep
				and afterSp.stepProgress == beforeProg
				and countMapKeys(afterSp.completedMissions) == beforeCompleted
				and countMapKeys(afterSp.unlockedTitles) == beforeTitles
				and countMapKeys(afterSp.unlockedCosmetics) == beforeCosmetics
			return match, {
				savedOk = savedOk,
				roundTripOk = rtOk,
				match = match,
				chapter = afterSp.chapter,
				activeMissionId = afterSp.activeMissionId,
				activeStepIndex = afterSp.activeStepIndex,
				stepProgress = afterSp.stepProgress,
				completedCount = countMapKeys(afterSp.completedMissions),
				titlesCount = countMapKeys(afterSp.unlockedTitles),
				cosmeticsCount = countMapKeys(afterSp.unlockedCosmetics),
				season1Complete = if afterState then afterState.season1Complete else false,
				availableMissionIds = if afterState then afterState.availableMissionIds else {},
			}
		elseif action == "resetForTest" then
			return StoryService.resetForTest(pl, arg1 == true)
		elseif action == "completeSeason1ForTest" then
			local liveData = EconomyService.getPlayerData(pl)
			if not liveData then
				return false, "PlayerData belum siap"
			end
			local completedMap: { [string]: boolean } = {}
			local titlesMap: { [string]: boolean } = {}
			local cosmeticsMap: { [string]: boolean } = {}
			for _, m in ipairs(StoryConfig.Missions) do
				completedMap[m.id] = true
				if m.reward.titleId and m.reward.titleId ~= "" then
					titlesMap[m.reward.titleId] = true
				end
				if m.reward.cosmeticId and m.reward.cosmeticId ~= "" then
					cosmeticsMap[m.reward.cosmeticId] = true
				end
			end
			local liveAny: any = liveData
			liveAny.storyProgress = {
				introSeen = true,
				prologueDone = true,
				chapter = #StoryConfig.Chapters,
				activeMissionId = "",
				activeStepIndex = 0,
				stepProgress = 0,
				completedMissions = completedMap,
				unlockedTitles = titlesMap,
				unlockedCosmetics = cosmeticsMap,
				trackedMissionId = "",
			}
			local sp = ensureStoryProgress(liveData)
			pushStorySync(pl, sp, nil, nil)
			return true, StoryService.getStateForTest(pl)
		elseif action == "clearStoryCustomerCooldown" then
			lastStoryCustomerQueuedAt[pl] = nil
			return true, nil
		elseif action == "triggerStoryAction" then
			if typeof(arg1) == "table" then
				lastActionAt[pl] = nil
				handleStoryRemote(pl, arg1.action, arg1.arg)
				return true, StoryService.getStateForTest(pl)
			end
			return false, "arg1 harus tabel"
		end
		return false, "unknown action: " .. tostring(action)
	end
	bf.Parent = ServerScriptService
end

function StoryService.init(remotes: Folder)
	remotesFolder = remotes
	if initialized then
		return
	end
	initialized = true

	local okGraph, graphErrs = StoryConfig.validateGraph()
	if not okGraph then
		warn("[StoryService] Peringatan validateGraph: " .. table.concat(graphErrs, " | "))
	end

	OpeningService.onCompleted(function(player: Player, plotIndex: number)
		StoryService.onOpeningCompleted(player, plotIndex)
	end)

	QuestService.onStoryHook(function(player: Player, eventName: string, payload: { [string]: any }?)
		onGameplayEvent(player, eventName, payload)
	end)

	local remoteName = (RemotesContract.ClientToServer :: any).RequestStoryAction or "RequestStoryAction"
	local actionRemote = remotes:FindFirstChild(remoteName)
	if actionRemote and actionRemote:IsA("RemoteEvent") then
		actionRemote.OnServerEvent:Connect(handleStoryRemote)
	end

	installStudioBridge()
end

return StoryService
end)()

-- ============================================================================
-- 3. MESIN ASSERTION ZERO-TOLERANCE
-- ============================================================================
local passed = 0
local failed = 0
local failures: { string } = {}

local function check(cond: boolean, label: string, detail: string?)
	if cond then
		passed += 1
	else
		failed += 1
		local msg = if detail and detail ~= "" then (label .. " :: " .. detail) else label
		table.insert(failures, msg)
	end
end

local function checkEq(actual: any, expected: any, label: string)
	if actual == expected then
		passed += 1
	else
		failed += 1
		table.insert(failures, string.format("%s :: got=%s expected=%s", label, tostring(actual), tostring(expected)))
	end
end

local function countTrue(t: { [string]: boolean }?): number
	local n = 0
	if typeof(t) == "table" then
		for _, v in pairs(t) do
			if v == true then
				n += 1
			end
		end
	end
	return n
end

local function scanStringStrict(str: string, ctx: string)
	check(string.find(str, "—", 1, true) == nil, ctx .. " bebas em-dash", str)
	check(string.find(string.upper(str), "TAMAT", 1, true) == nil, ctx .. " bebas kata Tamat", str)
	check(string.find(str, "Tips:", 1, true) == nil, ctx .. " bebas Tips:", str)
	check(string.find(str, "klik Tolak", 1, true) == nil, ctx .. " bebas klik Tolak", str)
	check(string.find(str, "menu Misi", 1, true) == nil, ctx .. " bebas menu Misi", str)
	check(string.match(str, "%d+%%") == nil, ctx .. " bebas angka persen RNG", str)
end

-- ============================================================================
-- BAGIAN 1: VALIDASI GRAF & KONTEN KETAT (StoryConfig + ManualBookConfig + Dummy Bab 4)
-- ============================================================================
local StoryConfig = __MODS.StoryConfig
local DataTemplate = __MODS.DataTemplate

local graphOk, graphErrs, graphSummary = StoryConfig.validateGraph()
check(graphOk == true, "StoryConfig.validateGraph() ok == true", table.concat(graphErrs, "; "))
checkEq(#graphErrs, 0, "StoryConfig.validateGraph() 0 errors")
checkEq(graphSummary.chapterCount, 3, "Tepat 3 bab playable di Musim 1")
checkEq(graphSummary.missionCount, 11, "Tepat 11 misi di Musim 1")
checkEq(graphSummary.reachableCount, 11, "Seluruh 11 misi reachable dari Prolog")
checkEq(StoryConfig.SEASON_CLIFFHANGER_LABEL, "Akhir Musim 1 - Bersambung ke Bab 4", "Label cliffhanger exact")

-- Cek seluruh 3 bab playable & 0 stub coming_soon
local expectedChapterCounts = { [1] = 4, [2] = 4, [3] = 3 }
for idx, ch in ipairs(StoryConfig.Chapters) do
	checkEq(ch.chapter, idx, "Chapter number berurutan #" .. tostring(idx))
	checkEq(ch.status, "playable", "Bab " .. tostring(idx) .. " berstatus playable (0 coming_soon)")
	check((ch :: any).outlineMissions == nil, "Bab " .. tostring(idx) .. " tidak memakai outlineMissions coming_soon")
	checkEq(#ch.missionIds, expectedChapterCounts[idx], "Jumlah misi Bab " .. tostring(idx))
	scanStringStrict(ch.title, "Chapter " .. tostring(idx) .. " title")
	scanStringStrict(ch.subtitle, "Chapter " .. tostring(idx) .. " subtitle")
	scanStringStrict(ch.synopsis, "Chapter " .. tostring(idx) .. " synopsis")
end

-- Cek Prolog & seluruh 6 QuestNPCs
checkEq(#StoryConfig.NpcOrder, 6, "Tepat 6 QuestNPCs kanonis")
for _, shot in ipairs(StoryConfig.Prolog.shots) do
	check(#shot.speaker >= 3 and #shot.caption >= 8, "Prolog shot " .. shot.id .. " lengkap")
	scanStringStrict(shot.caption, "Prolog " .. shot.id)
end
scanStringStrict(StoryConfig.Prolog.afterPrologueToast, "Prolog afterPrologueToast")

for _, npcId in ipairs(StoryConfig.NpcOrder) do
	local npc = StoryConfig.getNpc(npcId)
	check(npc ~= nil, "NPC terdaftar: " .. npcId)
	if npc then
		for _, field in ipairs({ "idleBeforeBab1", "idleDuringBab1", "idleAfterBab1", "idleAfterBab2", "idleAfterSeason1" }) do
			local txt = (npc :: any)[field]
			check(typeof(txt) == "string" and #txt >= 12, npcId .. "." .. field .. " non-kosong")
			if typeof(txt) == "string" then
				scanStringStrict(txt, npcId .. "." .. field)
			end
		end
	end
end

-- Cek seluruh 11 misi secara menyeluruh (ID unik, NPC valid, whitelist step, dialog >= 8 char, 0 hadiah ekonomi, 1 cliffhanger)
local ALLOWED_STEP_KINDS = { talk_npc = true, serve_customers = true, reject_fraud = true }
local BANNED_REWARD_KEYS = { "cash", "reputation", "rep", "xp", "money", "coins", "deposit", "commission", "cashReward", "repReward" }
local seenIds: { [string]: boolean } = {}
local cliffhangerIds: { string } = {}

for idx, m in ipairs(StoryConfig.Missions) do
	check(not seenIds[m.id], "ID misi unik: " .. m.id)
	seenIds[m.id] = true
	check(StoryConfig.Npcs[m.giverNpcId] ~= nil, m.id .. " giverNpcId valid di QuestNPCs")
	check(#m.introDialogue >= 1, m.id .. " punya introDialogue")
	scanStringStrict(m.title, m.id .. ".title")
	scanStringStrict(m.subtitle, m.id .. ".subtitle")
	scanStringStrict(m.completeBannerTitle, m.id .. ".completeBannerTitle")
	scanStringStrict(m.completeBannerSub, m.id .. ".completeBannerSub")

	for li, line in ipairs(m.introDialogue) do
		check(typeof(line.speaker) == "string" and #line.speaker >= 2, m.id .. " intro[" .. tostring(li) .. "].speaker")
		check(typeof(line.text) == "string" and #line.text >= 8, m.id .. " intro[" .. tostring(li) .. "].text >= 8")
		scanStringStrict(line.text, m.id .. ".intro[" .. tostring(li) .. "]")
	end

	for si, st in ipairs(m.steps) do
		check(ALLOWED_STEP_KINDS[st.kind] == true, m.id .. " step[" .. tostring(si) .. "] kind whitelist", tostring(st.kind))
		scanStringStrict(st.objectiveText, m.id .. ".step[" .. tostring(si) .. "].objective")
		scanStringStrict(st.shortObjective, m.id .. ".step[" .. tostring(si) .. "].shortObjective")
		if st.kind == "talk_npc" then
			check(st.targetNpcId ~= nil and StoryConfig.Npcs[st.targetNpcId] ~= nil, m.id .. " step[" .. tostring(si) .. "] targetNpcId valid")
			check(st.dialogue ~= nil and #st.dialogue >= 1, m.id .. " step[" .. tostring(si) .. "] talk_npc punya dialog")
			if st.dialogue then
				for di, dline in ipairs(st.dialogue) do
					check(#dline.speaker >= 2 and #dline.text >= 8, m.id .. " step[" .. tostring(si) .. "].dialogue[" .. tostring(di) .. "]")
					scanStringStrict(dline.text, m.id .. ".step[" .. tostring(si) .. "].dlg[" .. tostring(di) .. "]")
				end
			end
		elseif st.kind == "serve_customers" then
			check(typeof(st.targetCount) == "number" and (st.targetCount :: number) >= 1 and (st.targetCount :: number) <= 5, m.id .. " serve_customers wajar tanpa grind")
		elseif st.kind == "reject_fraud" then
			check(st.storyCustomer ~= nil and st.storyCustomer.archetypeId == "penipu_kasbon" and #st.storyCustomer.displayName >= 3, m.id .. " reject_fraud storyCustomer lengkap")
			if st.storyCustomer then
				scanStringStrict(st.storyCustomer.greeting, m.id .. ".storyCustomer.greeting")
			end
		end
	end

	if m.completeDialogue then
		for ci, cline in ipairs(m.completeDialogue) do
			check(#cline.speaker >= 2 and #cline.text >= 8, m.id .. " completeDialogue[" .. tostring(ci) .. "]")
			scanStringStrict(cline.text, m.id .. ".completeDialogue[" .. tostring(ci) .. "]")
		end
	end

	-- Nol hadiah ekonomi/reputasi/XP
	local rewAny: any = m.reward
	for _, bannedKey in ipairs(BANNED_REWARD_KEYS) do
		check(rewAny[bannedKey] == nil, m.id .. " reward bebas field ekonomi '" .. bannedKey .. "'")
	end
	scanStringStrict(m.reward.loreTitle, m.id .. ".reward.loreTitle")
	scanStringStrict(m.reward.loreBody, m.id .. ".reward.loreBody")
	if m.reward.milestoneHintText then
		scanStringStrict(m.reward.milestoneHintText, m.id .. ".reward.milestoneHintText")
	end

	if m.isSeasonCliffhanger == true then
		table.insert(cliffhangerIds, m.id)
	end
	if idx == #StoryConfig.Missions then
		check(m.isSeasonCliffhanger == true and m.chapter == 3, "Misi terakhir Bab 3 bertanda isSeasonCliffhanger")
	end
end
checkEq(#cliffhangerIds, 1, "Tepat 1 misi isSeasonCliffhanger di Musim 1")
checkEq(cliffhangerIds[1], "b3_m3_amplop_seberang_jalan", "Cliffhanger tepat di Misi 3.3")

-- Cek CastRegistry, Relationships, ConflictSeeds
local castCount = 0
for _ in pairs(StoryConfig.CastRegistry) do
	castCount += 1
end
check(castCount >= 11, "CastRegistry >= 11 tokoh", tostring(castCount))
check(#StoryConfig.Relationships >= 6, "Relationships >= 6 relasi", tostring(#StoryConfig.Relationships))
for ri, edge in ipairs(StoryConfig.Relationships) do
	check(StoryConfig.CastRegistry[edge.fromId] ~= nil and StoryConfig.CastRegistry[edge.toId] ~= nil, "Relationship #" .. tostring(ri) .. " valid di CastRegistry")
	scanStringStrict(edge.notes, "Relationship #" .. tostring(ri))
end
check(#StoryConfig.ConflictSeeds >= 4, "ConflictSeeds >= 4 benih", tostring(#StoryConfig.ConflictSeeds))
local activeBab4Hooks = 0
for ci, seed in ipairs(StoryConfig.ConflictSeeds) do
	check(StoryConfig.MissionById[seed.plantedInMissionId] ~= nil, "ConflictSeed #" .. tostring(ci) .. " plantedInMissionId valid")
	scanStringStrict(seed.summary, "ConflictSeed #" .. tostring(ci) .. ".summary")
	scanStringStrict(seed.bab4Hook, "ConflictSeed #" .. tostring(ci) .. ".bab4Hook")
	if seed.payoffStatus == "active_cliffhanger_bab4" then
		activeBab4Hooks += 1
	end
end
check(activeBab4Hooks >= 3, "ConflictSeeds memiliki >= 3 benih aktif menuju Bab 4", tostring(activeBab4Hooks))

-- Cek LIVE ManualBookConfig.luau dari disk
check(#ManualBookConfig.Sections >= 5, "ManualBookConfig.Sections >= 5 bab (live require)")
local manualInsertCount = 0
local hasRightBezelDirection = false
for _, sec in ipairs(ManualBookConfig.Sections) do
	if sec.isInsert == true then
		manualInsertCount += 1
	end
	scanStringStrict(sec.tabLabel, "ManualBook." .. sec.id .. ".tabLabel")
	scanStringStrict(sec.chapterTitle, "ManualBook." .. sec.id .. ".chapterTitle")
	check(#sec.spread.leftEntries >= 1 and #sec.spread.rightEntries >= 1, "ManualBook." .. sec.id .. " 2 halaman terisi")
	check(sec.spread.leftMarginNote ~= nil and sec.spread.rightMarginNote ~= nil, "ManualBook." .. sec.id .. " punya coretan pinggir Paman")
	for _, list in ipairs({ sec.spread.leftEntries, sec.spread.rightEntries }) do
		for _, ent in ipairs(list) do
			scanStringStrict(ent.heading, "ManualBook." .. sec.id .. ".heading")
			scanStringStrict(ent.body, "ManualBook." .. sec.id .. ".body")
			check(string.find(ent.body, "bawah meja", 1, true) == nil, "ManualBook bebas arah salah 'bawah meja'")
			if string.find(ent.body, "kanan-bawah bingkai monitor", 1, true) ~= nil then
				hasRightBezelDirection = true
			end
		end
	end
end
check(manualInsertCount >= 1, "ManualBookConfig mendukung sisipan kertas isInsert == true")
check(hasRightBezelDirection, "ManualBookConfig memuat arah akurat kanan-bawah bingkai monitor")

-- Uji Injeksi Dummy Bab 4 ke CHAPTER_MODULES (buktikan tidak hardcode 3 bab!)
local b4Ok, b4Errs, b4Sum = StoryConfigWithDummyBab4.validateGraph()
check(b4Ok == true and #b4Errs == 0, "Injeksi Dummy Bab 4 lulus validateGraph()", table.concat(b4Errs, "; "))
checkEq(b4Sum.chapterCount, 4, "Dummy Bab 4 menghasilkan 4 bab")
checkEq(b4Sum.missionCount, 13, "Dummy Bab 4 menghasilkan 13 misi")
checkEq(b4Sum.reachableCount, 13, "Seluruh 13 misi Bab 1-4 reachable tanpa jalan buntu")
local finishedSeason1Map: { [string]: boolean } = {}
for _, m in ipairs(StoryConfig.Missions) do
	finishedSeason1Map[m.id] = true
end
checkEq(StoryConfigWithDummyBab4.computeCurrentChapter(finishedSeason1Map, ""), 4, "Pemain selesai Bab 3 otomatis naik ke Bab 4 saat Bab 4 ditambahkan")
local availBab4 = StoryConfigWithDummyBab4.getAvailableMissionIds(true, "", finishedSeason1Map)
checkEq(#availBab4, 1, "Tepat 1 misi pembuka Bab 4 tersedia")
checkEq(availBab4[1], "b4_m1_gerbang_ruko_rk02", "Misi 4.1 langsung terbuka dari b3_m3")

-- ============================================================================
-- BAGIAN 2: SIMULASI PENUH STATE MACHINE StoryService + KEAMANAN + PERSISTENSI
-- ============================================================================
local remotesFolder = makeNode("Folder", "Remotes")
local reqStoryRemote = makeNode("RemoteEvent", "RequestStoryAction")
reqStoryRemote.Parent = remotesFolder
local syncStoryRemote = makeNode("RemoteEvent", "StorySync")
syncStoryRemote.Parent = remotesFolder
remotesFolder.Parent = fakeServices.ReplicatedStorage

StoryService.init(remotesFolder)
checkEq(#capturedWarnings, 0, "StoryService.init 0 warning", table.concat(capturedWarnings, " | "))

local function createFakePlayer(name: string, userId: number): any
	local pl = makeNode("Player", name)
	pl.UserId = userId
	pl.Parent = fakeServices.Players
	local char = makeNode("Model", name)
	local hrp = makeNode("Part", "HumanoidRootPart")
	hrp.Position = Vector3.new(0, 3.2, 0)
	hrp.Parent = char
	local hum = makeNode("Humanoid", "Humanoid")
	hum.Health = 100
	hum.Parent = char
	pl.Character = char
	return pl
end

local function movePlayerNearNpc(pl: any, npcId: string)
	local npc = StoryConfig.getNpc(npcId)
	assert(npc ~= nil, "missing npc " .. npcId)
	local hrp = pl.Character:FindFirstChild("HumanoidRootPart")
	hrp.Position = npc.worldPos + Vector3.new(4.0, 2.5, 0)
end

local function fireStory(pl: any, action: string, arg: any?, skipCooldown: boolean?)
	if skipCooldown ~= false then
		advanceClock(0.50)
	end
	reqStoryRemote:_fireServerForTest(pl, action, arg)
end

local function lastSyncPayload(): any
	local pkts = syncStoryRemote._clientPackets
	return if #pkts > 0 then pkts[#pkts].payload else nil
end

local function verifyLeaveRejoinRoundTrip(pl: any, label: string, expectedChapter: number, expectedActive: string, expectedStep: number, expectedProg: number, expectedCompleted: number)
	local okSave = __MODS.DataService.savePlayer(pl, false)
	check(okSave == true, label .. ": savePlayer berhasil")
	local rtOk, rtData, rtErr = __MODS.DataService.simulateRoundTripForTest(pl)
	check(rtOk == true and rtData ~= nil, label .. ": simulateRoundTripForTest", tostring(rtErr))
	if rtData then
		-- Simulasikan pemain keluar lalu masuk server baru dengan data hasil DataTemplate.reconcile
		spyState.playerDataByPlayer[pl] = rtData
		StoryService.initPlayer(pl)
		local reloaded = StoryService.getStateForTest(pl)
		check(reloaded ~= nil, label .. ": getStateForTest pasca-rejoin non-nil")
		if reloaded then
			checkEq(reloaded.chapter, expectedChapter, label .. ": chapter utuh pasca-rejoin")
			checkEq(reloaded.activeMissionId, expectedActive, label .. ": activeMissionId utuh pasca-rejoin")
			checkEq(reloaded.activeStepIndex, expectedStep, label .. ": activeStepIndex utuh pasca-rejoin")
			checkEq(reloaded.stepProgress, expectedProg, label .. ": stepProgress utuh pasca-rejoin")
			checkEq(countTrue(reloaded.completedMissions), expectedCompleted, label .. ": completedCount utuh pasca-rejoin")
		end
	end
end

-- Buat pemain BARU (mulai dari kedatangan / OpeningStep == 1)
local pl = createFakePlayer("PemainBaruQA", 1001)
table.insert(fakePlayersList, pl)
local freshData = DataTemplate.createDefault()
spyState.playerDataByPlayer[pl] = freshData
spyState.plotByPlayer[pl] = 1
spyState.openingStepByPlot[1] = 1

local startCash = freshData.cash
local startRep = freshData.reputation

StoryService.initPlayer(pl)
local st0 = StoryService.getStateForTest(pl)
checkEq(st0.introSeen, false, "Pemain baru introSeen == false")
checkEq(st0.prologueDone, false, "Pemain baru prologueDone == false")
checkEq(st0.chapter, 1, "Pemain baru mulai di Bab 1")
local pktIntro = lastSyncPayload()
check(pktIntro ~= nil and pktIntro.event ~= nil and pktIntro.event.kind == "play_intro", "Pemain baru menerima event play_intro")

-- Uji keamanan: jarak jauh (>16 stud), rate limit, dan input korup/malicious
local savesBeforeFuzz = spyState.saveCount
fireStory(pl, "interact_npc", "quest_bu_tini") -- posisi pemain di (0,3.2,0), Bu Tini di (52,0.28,19.2) > 16 stud!
fireStory(pl, "interact_npc", "quest_palsu_999")
fireStory(pl, "interact_npc", string.rep("A", 120))
fireStory(pl, "interact_npc", string.char(255, 254) .. "badutf8")
fireStory(pl, "complete_mission_hack", "b1_m1_kopi_bu_tini")
fireStory(pl, "track_mission", 0 / 0)
fireStory(pl, 12345 :: any, nil)
local stAfterFuzz = StoryService.getStateForTest(pl)
checkEq(stAfterFuzz.activeMissionId, "", "Fuzz & jarak jauh tidak pernah memulai misi")
checkEq(spyState.saveCount, savesBeforeFuzz, "Fuzz tidak memicu penyimpanan tak sah")

-- Uji rate-limit ketat (< 0.35 detik diblok)
movePlayerNearNpc(pl, "quest_bu_tini")
local pktsBeforeRate = #syncStoryRemote._clientPackets
fireStory(pl, "interact_npc", "quest_bu_tini", true) -- valid (menjawab idleBeforeBab1)
local pktsAfterFirst = #syncStoryRemote._clientPackets
checkEq(pktsAfterFirst, pktsBeforeRate + 1, "Panggilan pertama dalam batas cooldown diproses")
fireStory(pl, "interact_npc", "quest_bu_tini", false) -- 0 detik berlalu -> wajib diblok rate limit!
checkEq(#syncStoryRemote._clientPackets, pktsAfterFirst, "Panggilan cepat < 0.35 dtk diblok rate limiter")

-- Selesaikan intro sinematik -> savePlayer dipanggil, prologueDone tetap false
local savesBeforeIntro = spyState.saveCount
fireStory(pl, "finish_intro")
checkEq(StoryService.getStateForTest(pl).introSeen, true, "finish_intro menandai introSeen == true")
checkEq(StoryService.getStateForTest(pl).prologueDone, false, "finish_intro tidak melompati pembuka Bu Sari")
check(spyState.saveCount > savesBeforeIntro, "finish_intro memanggil DataService.savePlayer")

-- Uji regresi Bug #2: Bu Sari selesai (totalCustomersServed = 1) tepat sebelum OpeningService.onCompleted
spyState.playerDataByPlayer[pl].totalCustomersServed = 1
spyState.openingStepByPlot[1] = 0
local savesBeforeProlog = spyState.saveCount
spyState.openingCompletedCb(pl, 1)
local stProlog = StoryService.getStateForTest(pl)
local pktProlog = lastSyncPayload()
checkEq(stProlog.prologueDone, true, "onOpeningCompleted menandai prologueDone == true")
check(pktProlog ~= nil and pktProlog.event ~= nil and pktProlog.event.kind == "prologue_completed", "onOpeningCompleted mengirim event prologue_completed")
checkEq(stProlog.availableMissionIds[1], "b1_m1_kopi_bu_tini", "Bab 1 Misi 1.1 langsung terbuka pasca-Prolog")
check(spyState.saveCount > savesBeforeProlog, "Selesai Prolog memanggil DataService.savePlayer")

-- Uji mulai -> jeda (abandon_mission) -> mulai ulang pada Misi 1.1
movePlayerNearNpc(pl, "quest_bu_tini")
fireStory(pl, "interact_npc", "quest_bu_tini")
checkEq(StoryService.getStateForTest(pl).activeMissionId, "b1_m1_kopi_bu_tini", "Misi 1.1 berhasil dimulai")
local clearQueueBefore = spyState.clearedStoryQueues
fireStory(pl, "abandon_mission")
checkEq(StoryService.getStateForTest(pl).activeMissionId, "", "abandon_mission menjeda misi aktif bersih")
check(spyState.clearedStoryQueues > clearQueueBefore, "abandon_mission membersihkan antrean story customer")

-- Jalankan SELURUH 11 MISI secara deterministik (Bab 1 -> Bab 2 -> Bab 3 Cliffhanger) dengan 4 uji keluar-masuk server!
local expectedFraudNames: { [string]: string } = {
	b1_m3_jejak_kasbon = "Bang Modusan",
	b2_m3_struk_editan = "Mas Sliwer",
	b3_m2_sidang_warga = "Bang Gertak",
}
local seenQueuedFrauds: { [string]: boolean } = {}
local completedSoFar = 0

for _, mission in ipairs(StoryConfig.Missions) do
	-- Pastikan cooldown story customer cukup antara misi berbeda
	advanceClock(95.0)
	local savesBeforeStart = spyState.saveCount
	movePlayerNearNpc(pl, mission.giverNpcId)
	fireStory(pl, "interact_npc", mission.giverNpcId)

	local stStart = StoryService.getStateForTest(pl)
	checkEq(stStart.activeMissionId, mission.id, "Mulai misi " .. mission.code .. " (" .. mission.id .. ")")
	checkEq(stStart.activeStepIndex, 1, mission.code .. " mulai di step 1")
	checkEq(stStart.chapter, mission.chapter, mission.code .. " chapter sesuai")
	check(spyState.saveCount > savesBeforeStart, mission.code .. " start memanggil savePlayer")

	for sIdx, step in ipairs(mission.steps) do
		-- Checkpoint keluar-masuk server #2: tepat di tengah Bab 2 (Misi 2.3 Step 2 sebelum Mas Sliwer ditolak)
		if mission.id == "b2_m3_struk_editan" and sIdx == 2 then
			advanceClock(35.0)
			local qBeforeRejoin = #spyState.queuedStoryCustomers
			verifyLeaveRejoinRoundTrip(pl, "MidBab2_Rejoin", 2, "b2_m3_struk_editan", 2, 0, completedSoFar)
			check(#spyState.queuedStoryCustomers > qBeforeRejoin, "MidBab2_Rejoin mengantrekan ulang Mas Sliwer otomatis")
		end

		if step.kind == "talk_npc" then
			assert(step.targetNpcId ~= nil)
			movePlayerNearNpc(pl, step.targetNpcId)
			fireStory(pl, "interact_npc", step.targetNpcId)
		elseif step.kind == "serve_customers" then
			local target = step.targetCount or 1
			for c = 1, target do
				spyState.storyHookCb(pl, "transaction_completed", { counterIndex = 1 })
				-- Checkpoint keluar-masuk server #1: di tengah Bab 1 Misi 1.2 (1/2 warga terlayani)
				if mission.id == "b1_m2_kabar_dermaga" and c == 1 then
					verifyLeaveRejoinRoundTrip(pl, "MidBab1_Rejoin", 1, "b1_m2_kabar_dermaga", 1, 1, completedSoFar)
				end
				-- Checkpoint keluar-masuk server #3: di tengah Bab 3 Misi 3.2 Step 2 (1/2 warga terlayani)
				if mission.id == "b3_m2_sidang_warga" and c == 1 then
					verifyLeaveRejoinRoundTrip(pl, "MidBab3_Rejoin", 3, "b3_m2_sidang_warga", 2, 1, completedSoFar)
				end
			end
		elseif step.kind == "reject_fraud" then
			-- Pastikan pelanggan cerita yang tepat sudah diantrekan ke CustomerService
			local lastQ = spyState.queuedStoryCustomers[#spyState.queuedStoryCustomers]
			local expectedName = expectedFraudNames[mission.id]
			check(lastQ ~= nil and lastQ.opts.displayName == expectedName, mission.code .. " mengantrekan " .. tostring(expectedName))
			if lastQ and lastQ.opts.displayName then
				seenQueuedFrauds[lastQ.opts.displayName] = true
			end
			local target = step.targetCount or 1
			for _ = 1, target do
				spyState.storyHookCb(pl, "fraud_rejected", { archetypeId = "penipu_kasbon" })
			end
		end
	end

	completedSoFar += 1
	local stDone = StoryService.getStateForTest(pl)
	check(stDone.completedMissions[mission.id] == true, "Misi " .. mission.code .. " selesai tuntas")
	checkEq(stDone.activeMissionId, "", "Misi " .. mission.code .. " membersihkan activeMissionId")
	if mission.reward.titleId then
		check(stDone.unlockedTitles[mission.reward.titleId] == true, mission.code .. " membuka gelar " .. mission.reward.titleId)
	end
	if mission.reward.cosmeticId then
		check(stDone.unlockedCosmetics[mission.reward.cosmeticId] == true, mission.code .. " membuka kosmetik " .. mission.reward.cosmeticId)
	end
	-- Nol inflasi uang & reputasi
	local curData = spyState.playerDataByPlayer[pl]
	checkEq(curData.cash, startCash, mission.code .. " 0 mutasi kas")
	checkEq(curData.reputation, startRep, mission.code .. " 0 mutasi reputasi")
end

-- Verifikasi status akhir Musim 1 (11 misi, 6 gelar, 7 kosmetik, 3 penipu cerita, season1Complete == true)
local stFinal = StoryService.getStateForTest(pl)
checkEq(countTrue(stFinal.completedMissions), 11, "11/11 misi Musim 1 selesai")
checkEq(countTrue(stFinal.unlockedTitles), 6, "6/6 gelar cerita terbuka")
checkEq(countTrue(stFinal.unlockedCosmetics), 7, "7/7 kosmetik 3D lokal terbuka")
checkEq(stFinal.bab1Complete, true, "bab1Complete == true")
checkEq(stFinal.bab2Complete, true, "bab2Complete == true")
checkEq(stFinal.bab3Complete, true, "bab3Complete == true")
checkEq(stFinal.season1Complete, true, "season1Complete == true")
checkEq(#stFinal.availableMissionIds, 0, "0 misi tersisa setelah cliffhanger Musim 1")
check(seenQueuedFrauds["Bang Modusan"] and seenQueuedFrauds["Mas Sliwer"] and seenQueuedFrauds["Bang Gertak"], "Ketiga oknum cerita (Bang Modusan, Mas Sliwer, Bang Gertak) terantrekan")
checkEq(StoryConfig.getBestUnlockedTitleLabel(stFinal.unlockedTitles), "Gelar: Pemegang Kunci RK-02", "Gelar tertinggi Pemegang Kunci RK-02")

-- Checkpoint keluar-masuk server #4: pasca-cliffhanger Bab 3
verifyLeaveRejoinRoundTrip(pl, "PostCliffhanger_Rejoin", 3, "", 0, 0, 11)
local stPostRejoin = StoryService.getStateForTest(pl)
checkEq(stPostRejoin.season1Complete, true, "PostCliffhanger_Rejoin menjaga season1Complete == true")
checkEq(countTrue(stPostRejoin.unlockedTitles), 6, "PostCliffhanger_Rejoin menjaga 6/6 gelar")
checkEq(countTrue(stPostRejoin.unlockedCosmetics), 7, "PostCliffhanger_Rejoin menjaga 7/7 kosmetik")

-- ============================================================================
-- BAGIAN 3: UJI DataTemplate.reconcile & sanitizeStoryProgress (MIGRASI + KORUP)
-- ============================================================================
-- (a) Pemain baru tetap di kedatangan
local recFresh = DataTemplate.reconcile({})
checkEq(recFresh.storyProgress.prologueDone, false, "DataTemplate pemain baru: prologueDone == false")
checkEq(recFresh.storyProgress.introSeen, false, "DataTemplate pemain baru: introSeen == false")
checkEq(recFresh.storyProgress.chapter, 1, "DataTemplate pemain baru: chapter == 1")

-- (b) Veteran v2 tanpa storyProgress -> lossless + auto-skip prolog
local recVet = DataTemplate.reconcile({
	schemaVersion = 2,
	loketName = "Loket Veteran RW 02",
	cash = 125000,
	reputation = 34,
	tutorialsCompleted = 5,
	totalCustomersServed = 12,
})
checkEq(recVet.storyProgress.prologueDone, true, "Veteran v2: prologueDone == true")
checkEq(recVet.storyProgress.introSeen, true, "Veteran v2: introSeen == true")
checkEq(recVet.cash, 125000, "Veteran v2: cash lossless")
checkEq(recVet.reputation, 34, "Veteran v2: reputation lossless")
checkEq(recVet.loketName, "Loket Veteran RW 02", "Veteran v2: loketName lossless")

-- (c) Save lama pasca-Bab 1 (chapter=1, b1_m1..b1_m4=true) -> otomatis naik ke Bab 2 tanpa reset!
local plLegacyBab1 = createFakePlayer("PemainPascaBab1", 1002)
spyState.playerDataByPlayer[plLegacyBab1] = DataTemplate.reconcile({
	totalCustomersServed = 14,
	storyProgress = {
		introSeen = true,
		prologueDone = true,
		chapter = 1,
		completedMissions = {
			b1_m1_kopi_bu_tini = true,
			b1_m2_kabar_dermaga = true,
			b1_m3_jejak_kasbon = true,
			b1_m4_rapat_balai_rt = true,
		},
		unlockedTitles = { penerus_kios_paman = true, loket_andalan_rw02 = true },
		unlockedCosmetics = { cangkir_bu_tini = true, stiker_anti_kasbon = true, piagam_rw02 = true },
	},
})
spyState.plotByPlayer[plLegacyBab1] = 2
spyState.openingStepByPlot[2] = 0
StoryService.initPlayer(plLegacyBab1)
local stLeg = StoryService.getStateForTest(plLegacyBab1)
checkEq(stLeg.chapter, 2, "Save lama pasca-Bab 1 otomatis promosi ke Bab 2")
checkEq(stLeg.availableMissionIds[1], "b2_m1_arsip_bank", "Save lama pasca-Bab 1 langsung membuka Misi 2.1")
checkEq(countTrue(stLeg.completedMissions), 4, "Save lama pasca-Bab 1 menjaga 4 misi Bab 1 utuh")

-- (d) Payload korup / malicious (chapter=999, activeStepIndex=-5, stepProgress=-999, 100 entri completedMissions palsu, NaN, bad UTF-8)
local fake100: { [any]: any } = {}
for i = 1, 100 do
	fake100["misi_palsu_" .. tostring(i)] = true
end
fake100["bad_val"] = "bukan_bool"
local badUtf8Key = string.char(255, 254) .. "bad_utf8"
fake100[badUtf8Key] = true

local recCorrupt = DataTemplate.reconcile({
	storyProgress = {
		introSeen = "not_bool",
		prologueDone = true,
		chapter = 999,
		activeMissionId = "b1_m1_kopi_bu_tini",
		activeStepIndex = -5,
		stepProgress = -999,
		completedMissions = fake100,
		unlockedTitles = fake100,
		unlockedCosmetics = fake100,
		trackedMissionId = string.rep("Z", 300),
	},
})
local csp = recCorrupt.storyProgress
check(csp.chapter >= 1 and csp.chapter <= 16, "Korup: chapter tersanitasi <= 16", tostring(csp.chapter))
check(csp.activeStepIndex >= 1 and csp.activeStepIndex <= 32, "Korup: activeStepIndex negatif diklem >= 1", tostring(csp.activeStepIndex))
checkEq(csp.stepProgress, 0, "Korup: stepProgress negatif diklem 0")
check(countTrue(csp.completedMissions) <= 48, "Korup: completedMissions dibatasi <= 48 entri", tostring(countTrue(csp.completedMissions)))
check(countTrue(csp.unlockedTitles) <= 32, "Korup: unlockedTitles dibatasi <= 32 entri", tostring(countTrue(csp.unlockedTitles)))
check(countTrue(csp.unlockedCosmetics) <= 32, "Korup: unlockedCosmetics dibatasi <= 32 entri", tostring(countTrue(csp.unlockedCosmetics)))
check(csp.completedMissions["bad_val"] == nil, "Korup: nilai non-boolean dibuang")
check(csp.completedMissions[badUtf8Key] == nil, "Korup: key UTF-8 rusak dibuang")
check(#csp.trackedMissionId <= 64, "Korup: trackedMissionId dipotong <= 64 byte")

-- Pastikan StoryService.initPlayer tidak crash saat memuat save korup (dan otomatis mereset activeMissionId palsu/terkunci)
local plCorrupt = createFakePlayer("PemainKorupQA", 1003)
recCorrupt.storyProgress.activeMissionId = "misi_tidak_ada_999"
spyState.playerDataByPlayer[plCorrupt] = recCorrupt
spyState.plotByPlayer[plCorrupt] = 3
spyState.openingStepByPlot[3] = 0
local okCorruptInit = pcall(function()
	StoryService.initPlayer(plCorrupt)
end)
check(okCorruptInit == true, "StoryService.initPlayer aman tanpa crash pada save korup")
checkEq(StoryService.getStateForTest(plCorrupt).activeMissionId, "", "Save korup activeMissionId palsu dibersihkan bersih")
checkEq(#capturedWarnings, 0, "0 warning selama seluruh suite uji ketat", table.concat(capturedWarnings, " | "))

-- ============================================================================
-- LAPORAN AKHIR (ZERO TOLERANCE: EXIT NON-ZERO BILA failed > 0)
-- ============================================================================
if failed > 0 then
	print(string.format("UJI_CERITA_KETAT_FAILED: %d PASSED, %d FAILED", passed, failed))
	for i, err in ipairs(failures) do
		print(string.format("  [%d] %s", i, err))
	end
	error(string.format("Uji cerita ketat gagal (%d/%d assertion gagal)", failed, passed + failed))
end

print(string.format(
	"UJI_CERITA_KETAT_PASS: %d PASSED, 0 FAILED (Bab 1-3 11/11 misi + Dummy Bab 4 + ManualBookConfig live + 4x leave/rejoin + sanitasi korup | saveCalls=%d)",
	passed,
	spyState.saveCount
))
