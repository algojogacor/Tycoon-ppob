--!strict
-- PhoneOrderConfig.luau
-- Konfigurasi HP Hadiah Event & pesanan jarak jauh warga lewat aplikasi fiktif `WargaChat`.
-- 100% fiktif orisinal Kampung Harapan (0 merek/bank asli); seluruh nominal & batas waktu diatur dari sini.

export type SenderSpec = {
	id: string,
	displayName: string,
	role: string,
	initials: string,
	avatarColor: Color3,
}

export type PhoneProductTemplate = {
	productId: string,
	productLabel: string,
	category: string,
	idpelPrefix: string,
	idpelLength: number,
	nominals: { number },
	minRep: number,
	weight: number,
	requestTemplates: { string },
}

export type TransferBankDef = {
	code: string,
	name: string,
}

local PhoneOrderConfig = {}

PhoneOrderConfig.APP_NAME = "WargaChat"
PhoneOrderConfig.PHONE_ITEM_NAME = "HP Operasional Loket"
PhoneOrderConfig.MAX_INBOX_ORDERS = 3
PhoneOrderConfig.ORDER_INTERVAL_MIN_SEC = 40
PhoneOrderConfig.ORDER_INTERVAL_MAX_SEC = 65
PhoneOrderConfig.FIRST_ORDER_DELAY_SEC = 8
PhoneOrderConfig.ORDER_EXPIRE_SEC = 210
PhoneOrderConfig.ACTION_RATE_LIMIT_SEC = 0.35
PhoneOrderConfig.MAX_HISTORY_MESSAGES = 6

-- Bank fiktif resmi Kampung Harapan (selaras SWARM-REVISI-PPOB.md, 0 nama bank asli)
PhoneOrderConfig.FictionalBanks = {
	{ code = "BKH", name = "Bank Kampung Harapan (BKH)" },
	{ code = "BNU", name = "Bank Nusantara (BNU)" },
	{ code = "BWS", name = "Bank Warga Sejahtera (BWS)" },
	{ code = "BSM", name = "Bank Sawah Makmur (BSM)" },
} :: { TransferBankDef }

PhoneOrderConfig.FictionalCities = {
	"Kota Harapan",
	"Kab. Sawah Indah",
	"Kota Dermaga",
	"Kab. Lembah Hijau",
	"Kota Pasar Baru",
} :: { string }

PhoneOrderConfig.FictionalTransferNotes = {
	"Uang jajan anak",
	"Bayar grosir toko",
	"Kiriman keluarga",
	"Bayar kontrakan",
	"Arisan warga RW",
} :: { string }

-- Kontak warga RW 02 Kampung Harapan
PhoneOrderConfig.Senders = {
	{
		id = "warga_bu_tini",
		displayName = "Bu Tini Warung",
		role = "Warung Kopi Alun-Alun",
		initials = "BT",
		avatarColor = Color3.fromRGB(230, 166, 36),
	},
	{
		id = "warga_pak_darto",
		displayName = "Pak Darto",
		role = "Dermaga Sungai",
		initials = "PD",
		avatarColor = Color3.fromRGB(48, 152, 198),
	},
	{
		id = "warga_bu_sari",
		displayName = "Bu Sari Gang",
		role = "Tetangga Mulut Gang",
		initials = "BS",
		avatarColor = Color3.fromRGB(42, 166, 114),
	},
	{
		id = "warga_pak_guru",
		displayName = "Pak Guru SD 01",
		role = "SD Negeri 01",
		initials = "PG",
		avatarColor = Color3.fromRGB(64, 134, 212),
	},
	{
		id = "warga_mbak_nisa",
		displayName = "Mbak Nisa Jahit",
		role = "Penjahit Gang Melati",
		initials = "MN",
		avatarColor = Color3.fromRGB(196, 108, 148),
	},
	{
		id = "warga_mas_dimas",
		displayName = "Mas Dimas Bengkel",
		role = "Bengkel Motor Gang",
		initials = "MD",
		avatarColor = Color3.fromRGB(214, 118, 48),
	},
	{
		id = "warga_kang_ujang",
		displayName = "Kang Ujang Sayur",
		role = "Pasar Rakyat RW 02",
		initials = "KU",
		avatarColor = Color3.fromRGB(68, 156, 78),
	},
	{
		id = "warga_bu_ratna",
		displayName = "Bu Ratna Posyandu",
		role = "Posyandu Melati RW 02",
		initials = "BR",
		avatarColor = Color3.fromRGB(168, 114, 206),
	},
} :: { SenderSpec }

-- Produk yang dapat dipesan warga lewat WargaChat (memakai ID produk kanonis PPOBConfig)
PhoneOrderConfig.Products = {
	{
		productId = "pln_prepaid",
		productLabel = "PLN Prabayar (Token)",
		category = "Listrik",
		idpelPrefix = "5321",
		idpelLength = 11,
		nominals = { 20000, 50000, 100000 },
		minRep = 0,
		weight = 26,
		requestTemplates = {
			"Mas/Mbak loket, tolong isiin token listrik {nominal} ke nomor meter {idpel} ya. Lagi jaga warung nggak sempat keluar, nanti kalau struk difoto langsung kutransfer!",
			"Halo loket, meteran rumah udah bunyi nih! Tolong proses token PLN {nominal} ke {idpel} dong. Kirim foto struknya di sini ya!",
		},
	},
	{
		productId = "pln_postpaid",
		productLabel = "PLN Pascabayar",
		category = "Listrik",
		idpelPrefix = "5410",
		idpelLength = 12,
		nominals = { 65000, 95000, 135000 },
		minRep = 0,
		weight = 20,
		requestTemplates = {
			"Siang, tolong bayarin tagihan listrik rumah bulan ini ya, IDPEL {idpel} (kisaran {nominal}). Lagi di jalan, nanti foto struknya kirim sini ya!",
			"Permisi loket, minta tolong lunasin PLN pascabayar IDPEL {idpel}. Kalau struk sudah tercetak, fotoin ya langsung aku transfer plus admin!",
		},
	},
	{
		productId = "pulsa",
		productLabel = "Pulsa & Paket Data",
		category = "Pulsa",
		idpelPrefix = "0813",
		idpelLength = 11,
		nominals = { 25000, 50000, 100000 },
		minRep = 0,
		weight = 22,
		requestTemplates = {
			"Tolong isiin pulsa {nominal} ke nomor {idpel} ya! Kuota lagi mepet buat kirim tugas anak. Foto struknya di sini, nanti langsung kutransfer.",
			"Halo, bisa isi pulsa/data {nominal} ke {idpel}? Nggak sempat ke loket soalnya lagi ramai pembeli. Ditunggu foto struknya ya!",
		},
	},
	{
		productId = "pdam_kota",
		productLabel = "PDAM Kota",
		category = "Air",
		idpelPrefix = "3102",
		idpelLength = 10,
		nominals = { 45000, 70000, 110000 },
		minRep = 0,
		weight = 14,
		requestTemplates = {
			"Minta tolong bayarin tagihan PDAM Kota nomor {idpel} dong (sekitar {nominal}). Nanti kirim foto struk di chat ya biar langsung kutransfer!",
		},
	},
	{
		productId = "pdam_kab",
		productLabel = "PDAM Kabupaten",
		category = "Air",
		idpelPrefix = "3208",
		idpelLength = 10,
		nominals = { 40000, 65000, 90000 },
		minRep = 0,
		weight = 10,
		requestTemplates = {
			"Halo loket, tolong bayarin air PDAM Kabupaten nomor {idpel} ya. Kalau sudah sukses & dicetak, kirim foto struknya di sini!",
		},
	},
	{
		productId = "bpjs",
		productLabel = "BPJS Kesehatan",
		category = "Kesehatan",
		idpelPrefix = "00018",
		idpelLength = 13,
		nominals = { 35000, 70000, 105000 },
		minRep = 0,
		weight = 12,
		requestTemplates = {
			"Assalamualaikum, tolong bayarin iuran BPJS Kesehatan nomor {idpel} ya ({nominal}). Kirim foto struknya di sini, langsung kutransfer balik!",
		},
	},
	{
		productId = "wifi",
		productLabel = "Internet & WiFi Rumah",
		category = "Internet",
		idpelPrefix = "1224",
		idpelLength = 11,
		nominals = { 120000, 175000 },
		minRep = 2,
		weight = 12,
		requestTemplates = {
			"Halo loket, WiFi rumah mau jatuh tempo nih! Tolong bayarin nomor pelanggan {idpel} ({nominal}) ya, foto struknya kirim sini biar langsung kutransfer!",
		},
	},
	{
		productId = "transfer_bank",
		productLabel = "Transfer Bank",
		category = "Transfer",
		idpelPrefix = "7701",
		idpelLength = 10,
		nominals = { 100000, 150000, 200000 },
		minRep = 3,
		weight = 12,
		requestTemplates = {
			"Mas/Mbak loket, minta tolong transfer {nominal} ke rek {idpel} ({bank}, tujuan {city}, berita: '{note}'). Kalau struk sudah tercetak, fotoin di sini ya, uang + admin langsung kutransfer!",
		},
	},
} :: { PhoneProductTemplate }

-- Balasan warga setelah menerima foto struk
PhoneOrderConfig.PaidReplyTemplates = {
	"Sip masuk! Terima kasih banyak ya, uang tagihan + biaya admin sebesar {total} sudah kutransfer ke kas loket!",
	"Mantap, struknya jelas banget! Sudah kutransfer balik {total} ya. Sukses terus loketnya!",
	"Alhamdulillah beres tanpa harus keluar rumah! Uang {total} sudah masuk ke kas loket ya, makasih banyak!",
}

-- Balasan warga bila pesanan ditolak sopan oleh pemain
PhoneOrderConfig.DismissReplyTemplates = {
	"Oh lagi padat antrean ya? Nggak apa-apa, nanti aku mampir langsung aja ke loket. Semangat!",
	"Siap, santai aja! Nanti aku kabari lagi pas loket agak lengang ya.",
}

-- Balasan warga bila pesanan kedaluwarsa tanpa diproses (tanpa penalti)
PhoneOrderConfig.ExpireReplyTemplates = {
	"Kayaknya loket lagi sibuk banget ya, nanti sore aku mampir langsung aja deh. Makasih!",
}

-- Teks banner klaim HP saat keramaian kampung sedang berlangsung
PhoneOrderConfig.EventUnlockBanner = {
	title = "TITIPAN PENGURUS WARGA",
	subtitle = "Ambil HP Meja Loket (WargaChat) titipan warga selagi kampung sedang ramai!",
	toastClaimed = "HP Meja Loket sudah menyala! Tetangga yang sibuk kini bisa titip bayar tagihan lewat WargaChat.",
	toastNeedEvent = "HP Meja Loket baru dibagikan pengurus warga saat ada hari keramaian khusus di kampung.",
}

local productById: { [string]: PhoneProductTemplate } = {}
for _, p in ipairs(PhoneOrderConfig.Products) do
	productById[p.productId] = p
end

function PhoneOrderConfig.getProduct(productId: string): PhoneProductTemplate?
	return productById[productId]
end

return PhoneOrderConfig
