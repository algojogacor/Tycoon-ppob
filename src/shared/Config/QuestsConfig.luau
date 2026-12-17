--!strict
-- QuestsConfig.luau
-- Konfigurasi retensi Milestone 3 + v1.1 untuk Tycoon Loket PPOB:
-- 1. DailyRewards (Streak 7 Hari berulang dengan cooldown 20 jam)
-- 2. DailyQuestPool (6 misi harian -> dipilih 3 misi per UTC day key secara deterministik)
-- 3. StoryMilestones ("Misi Warga Kampung" satu-kali untuk memandu progresi pemain)
-- 4. Parameter Struk Emas & Customerpedia (+1% komisi permanen per Struk Emas unik, maks +25%)

export type DailyRewardDef = {
	day: number,
	title: string,
	headline: string,
	detail: string,
	label: string,
	description: string,
	cash: number,
	rewardCash: number,
	reputation: number,
	rewardRep: number,
	refillSmallNotes: boolean,
	smallNotes: { [string]: number }?,
	boostSec: number,
	spawnVIP: boolean,
	fallbackVipCash: number,
}

export type DailyQuestDef = {
	id: string,
	questId: string,
	kind: "serve_customers" | "multi_bill" | "exchange_cash" | "fix_disruption" | "serve_vip" | "qris_or_fraud",
	category: "daily",
	isStory: boolean,
	title: string,
	description: string,
	target: number,
	rewardCash: number,
	rewardRep: number,
	scaleWithRebirth: boolean,
}

export type StoryMilestoneDef = {
	id: string,
	questId: string,
	kind: "story_serve_first" | "story_sign_upgrade" | "story_qris_unlock" | "story_hire_kasir" | "story_customerpedia_5",
	category: "story",
	isStory: boolean,
	title: string,
	description: string,
	target: number,
	rewardCash: number,
	rewardRep: number,
}

local SMALL_NOTES_REFILL: { [string]: number } = {
	["1000"] = 10,
	["2000"] = 8,
	["5000"] = 4,
}

local DAILY_REWARDS: { DailyRewardDef } = {
	{
		day = 1,
		title = "Hari 1",
		headline = "Rp15.000",
		detail = "Modal komisi awal",
		label = "Rp15.000",
		description = "Modal komisi segar Rp15.000 untuk loketmu!",
		cash = 15000,
		rewardCash = 15000,
		reputation = 0,
		rewardRep = 0,
		refillSmallNotes = false,
		smallNotes = nil,
		boostSec = 0,
		spawnVIP = false,
		fallbackVipCash = 0,
	},
	{
		day = 2,
		title = "Hari 2",
		headline = "Rp30.000",
		detail = "+ Isi ulang baki receh",
		label = "Rp30.000 + Receh",
		description = "Rp30.000 + isi ulang baki pecahan kecil (1k, 2k, 5k)!",
		cash = 30000,
		rewardCash = 30000,
		reputation = 0,
		rewardRep = 0,
		refillSmallNotes = true,
		smallNotes = SMALL_NOTES_REFILL,
		boostSec = 0,
		spawnVIP = false,
		fallbackVipCash = 0,
	},
	{
		day = 3,
		title = "Hari 3",
		headline = "Rp60.000",
		detail = "Bonus kasir rajin",
		label = "Rp60.000",
		description = "Suntikan komisi Rp60.000 siap upgrade alat loket!",
		cash = 60000,
		rewardCash = 60000,
		reputation = 0,
		rewardRep = 0,
		refillSmallNotes = false,
		smallNotes = nil,
		boostSec = 0,
		spawnVIP = false,
		fallbackVipCash = 0,
	},
	{
		day = 4,
		title = "Hari 4",
		headline = "Boost 2x",
		detail = "Komisi 2x (10 Menit)",
		label = "Boost Komisi 2x (10m)",
		description = "Boost Komisi 2x selama 10 menit penuh!",
		cash = 0,
		rewardCash = 0,
		reputation = 0,
		rewardRep = 0,
		refillSmallNotes = false,
		smallNotes = nil,
		boostSec = 600,
		spawnVIP = false,
		fallbackVipCash = 0,
	},
	{
		day = 5,
		title = "Hari 5",
		headline = "Rp120.000",
		detail = "Bonus usaha lancar",
		label = "Rp120.000",
		description = "Bonus komisi Rp120.000 buat ekspansi usaha!",
		cash = 120000,
		rewardCash = 120000,
		reputation = 0,
		rewardRep = 0,
		refillSmallNotes = false,
		smallNotes = nil,
		boostSec = 0,
		spawnVIP = false,
		fallbackVipCash = 0,
	},
	{
		day = 6,
		title = "Hari 6",
		headline = "Tamu VIP",
		detail = "1x Panggilan Juragan VIP",
		label = "1x Panggilan VIP",
		description = "Panggil 1 Pelanggan VIP Juragan langsung ke loketmu!",
		cash = 0,
		rewardCash = 0,
		reputation = 2,
		rewardRep = 2,
		refillSmallNotes = false,
		smallNotes = nil,
		boostSec = 0,
		spawnVIP = true,
		fallbackVipCash = 45000,
	},
	{
		day = 7,
		title = "Hari 7",
		headline = "Rp250.000",
		detail = "+10 Reputasi Kampung",
		label = "Rp250.000 + 10 Rep",
		description = "Hadiah Puncak: Rp250.000 + +10 Reputasi Kampung!",
		cash = 250000,
		rewardCash = 250000,
		reputation = 10,
		rewardRep = 10,
		refillSmallNotes = false,
		smallNotes = nil,
		boostSec = 0,
		spawnVIP = false,
		fallbackVipCash = 0,
	},
}

local DAILY_QUEST_POOL: { DailyQuestDef } = {
	{
		id = "serve_customers",
		questId = "serve_customers",
		kind = "serve_customers",
		category = "daily",
		isStory = false,
		title = "Loket Ramai Warga",
		description = "Layani 15 pelanggan warga sampai serah terima struk.",
		target = 15,
		rewardCash = 30000,
		rewardRep = 3,
		scaleWithRebirth = true,
	},
	{
		id = "multi_bill",
		questId = "multi_bill",
		kind = "multi_bill",
		category = "daily",
		isStory = false,
		title = "Borongan Tagihan Bulanan",
		description = "Selesaikan 5 transaksi multi-tagihan (2+ tagihan sekaligus).",
		target = 5,
		rewardCash = 35000,
		rewardRep = 3,
		scaleWithRebirth = true,
	},
	{
		id = "exchange_cash",
		questId = "exchange_cash",
		kind = "exchange_cash",
		category = "daily",
		isStory = false,
		title = "Sedia Receh Sebelum Ramai",
		description = "Lakukan 2 kali tukar uang kembalian di titik penukaran kampung.",
		target = 2,
		rewardCash = 25000,
		rewardRep = 2,
		scaleWithRebirth = true,
	},
	{
		id = "fix_disruption",
		questId = "fix_disruption",
		kind = "fix_disruption",
		category = "daily",
		isStory = false,
		title = "Teknisi Loket Cekatan",
		description = "Perbaiki gangguan PC, printer, router, atau MCB sebanyak 2 kali.",
		target = 2,
		rewardCash = 25000,
		rewardRep = 3,
		scaleWithRebirth = true,
	},
	{
		id = "serve_vip",
		questId = "serve_vip",
		kind = "serve_vip",
		category = "daily",
		isStory = false,
		title = "Tamu Kehormatan Ruko",
		description = "Layani 1 pelanggan VIP Juragan sampai tuntas.",
		target = 1,
		rewardCash = 55000,
		rewardRep = 5,
		scaleWithRebirth = true,
	},
	{
		id = "qris_or_fraud",
		questId = "qris_or_fraud",
		kind = "qris_or_fraud",
		category = "daily",
		isStory = false,
		title = "Kasir Cerdas & Waspada",
		description = "Terima pembayaran QRIS atau tolak penipu kasbon sebanyak 3 kali.",
		target = 3,
		rewardCash = 35000,
		rewardRep = 4,
		scaleWithRebirth = true,
	},
}

local STORY_MILESTONES: { StoryMilestoneDef } = {
	{
		id = "story_struk_pertama",
		questId = "story_struk_pertama",
		kind = "story_serve_first",
		category = "story",
		isStory = true,
		title = "Warga Pertama Terlayani",
		description = "Cetak dan serahkan struk PPOB pertamamu ke warga kampung.",
		target = 1,
		rewardCash = 10000,
		rewardRep = 2,
	},
	{
		id = "story_pasang_spanduk",
		questId = "story_pasang_spanduk",
		kind = "story_sign_upgrade",
		category = "story",
		isStory = true,
		title = "Spanduk Baru di Mulut Gang",
		description = "Beli upgrade Spanduk Terpal Baru (Papan Nama Lv.1) di Toko.",
		target = 1,
		rewardCash = 15000,
		rewardRep = 3,
	},
	{
		id = "story_go_qris",
		questId = "story_go_qris",
		kind = "story_qris_unlock",
		category = "story",
		isStory = true,
		title = "Loket Go Digital (QRIS)",
		description = "Aktifkan Standee QRIS di Toko Peralatan agar bebas pusing receh.",
		target = 1,
		rewardCash = 45000,
		rewardRep = 5,
	},
	{
		id = "story_rekut_kasir",
		questId = "story_rekut_kasir",
		kind = "story_hire_kasir",
		category = "story",
		isStory = true,
		title = "Rekrut Staf Kasir Pertama",
		description = "Rekrut Kasir Pegawai #1 untuk membantu melayani Loket 2.",
		target = 1,
		rewardCash = 90000,
		rewardRep = 8,
	},
	{
		id = "story_koleksi_5_warga",
		questId = "story_koleksi_5_warga",
		kind = "story_customerpedia_5",
		category = "story",
		isStory = true,
		title = "Sahabat Warga Kampung",
		description = "Buka 5 profil warga berbeda di Buku Warga (Customerpedia).",
		target = 5,
		rewardCash = 65000,
		rewardRep = 6,
	},
}

local DAILY_POOL_BY_ID: { [string]: DailyQuestDef } = {}
for _, def in ipairs(DAILY_QUEST_POOL) do
	DAILY_POOL_BY_ID[def.id] = def
end

local STORY_BY_ID: { [string]: StoryMilestoneDef } = {}
for _, def in ipairs(STORY_MILESTONES) do
	STORY_BY_ID[def.id] = def
end

local QuestsConfig = {
	DailyCooldownSec = 20 * 3600, -- 20 jam cooldown berbasis os.time()
	DailyQuestCount = 3,

	GoldenReceiptBonusPerUnlock = 0.01, -- +1% komisi permanen per Struk Emas unik
	GoldenReceiptMaxBonus = 0.25, -- maksimal +25%
	GoldenReceiptManualGuaranteeEvery = 5, -- dijamin terbuka tiap kelipatan 5 IDPEL manual
	GoldenReceiptManualChance = 0.15, -- peluang 15% saat IDPEL manual akurasi penuh

	SmallNotesRefill = SMALL_NOTES_REFILL,
	DailyRewards = DAILY_REWARDS,
	DailyQuestPool = DAILY_QUEST_POOL,
	DailyQuestById = DAILY_POOL_BY_ID,
	StoryMilestones = STORY_MILESTONES,
	StoryMilestoneById = STORY_BY_ID,
}

function QuestsConfig.getUtcDayKey(timestamp: number?): string
	local ts = if typeof(timestamp) == "number" and timestamp == timestamp and timestamp >= 0
		then math.floor(timestamp)
		else os.time()
	return os.date("!%Y-%m-%d", ts)
end

function QuestsConfig.getDailyReward(dayIndex: number): DailyRewardDef
	local clean = if typeof(dayIndex) == "number" and dayIndex == dayIndex then math.floor(dayIndex) else 1
	local wrapped = ((clean - 1) % #DAILY_REWARDS) + 1
	return DAILY_REWARDS[wrapped]
end

-- Memilih 3 misi harian unik secara deterministik dari DailyQuestPool berdasarkan UTC dayKey.
function QuestsConfig.pickDailyQuestsForDay(dayKey: string): { DailyQuestDef }
	local cleanKey = if typeof(dayKey) == "string" and dayKey ~= "" then dayKey else QuestsConfig.getUtcDayKey()
	local hash = 2166136261
	for i = 1, #cleanKey do
		local b = string.byte(cleanKey, i) or 0
		hash = bit32.bxor(hash, b)
		hash = (hash * 16777619) % 4294967296
	end

	local indices: { number } = {}
	for i = 1, #DAILY_QUEST_POOL do
		indices[i] = i
	end

	-- Fisher-Yates deterministik berbasis LCG sederhana dari hash tanggal UTC
	local state = if hash > 0 then hash else 123456789
	for i = #indices, 2, -1 do
		state = (state * 1664525 + 1013904223) % 4294967296
		local j = (state % i) + 1
		local tmp = indices[i]
		indices[i] = indices[j]
		indices[j] = tmp
	end

	local picked: { DailyQuestDef } = {}
	local count = math.min(QuestsConfig.DailyQuestCount, #indices)
	for i = 1, count do
		table.insert(picked, DAILY_QUEST_POOL[indices[i]])
	end
	return picked
end

return QuestsConfig
