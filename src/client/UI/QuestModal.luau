--!strict
-- QuestModal.luau
-- Modal Buku Warga & Tugas Kampung ramah HP lanskap (848x436 <= 860x448, ZIndex = 21) dengan 4 Tab:
--   1. Titipan Tugas (Tugas harian & catatan usaha warga kampung)
--   2. Absen 7 Hari (Grid Hari 1..7 + tombol ambil uang saku harian)
--   3. Buku Warga (Arsip kenangan warga kampung & kumpulan Struk Emas)
--   4. Kupon Kampung (Kotak kode kupon warga + daftar kupon)
-- Pure Frame ringan (NO CanvasGroup, NO RichText), VerticalAlignment = Top pada seluruh ScrollingFrame.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local AudioController = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Theme)

local QuestModal = {}

export type TabId = "misi" | "harian" | "warga" | "kode"

type TabSpec = {
	id: TabId,
	label: string,
}

type DailyRewardSpec = {
	day: number,
	headline: string,
	detail: string,
}

type StoryFallbackSpec = {
	questId: string,
	title: string,
	description: string,
	target: number,
	rewardCash: number,
	rewardRep: number,
	getProgress: (ClientState.SyncedState) -> number,
}

type PromoCodeSpec = {
	code: string,
	rewardText: string,
}

type ArchetypeMeta = {
	monogram: string,
	color: Color3,
	lore: string,
	goldenTitle: string,
}

local TABS: { TabSpec } = {
	{ id = "misi", label = "Titipan Tugas" },
	{ id = "harian", label = "Absen 7 Hari" },
	{ id = "warga", label = "Buku Warga" },
	{ id = "kode", label = "Kupon Kampung" },
}

local TAB_ALIASES: { [string]: TabId } = {
	misi = "misi",
	quests = "misi",
	quest = "misi",
	harian = "harian",
	daily = "harian",
	streak = "harian",
	warga = "warga",
	customerpedia = "warga",
	struk = "warga",
	golden = "warga",
	kode = "kode",
	promo = "kode",
	redeem = "kode",
	code = "kode",
}

local FALLBACK_DAILY_REWARDS: { DailyRewardSpec } = {
	{ day = 1, headline = "Rp15.000", detail = "Modal komisi awal" },
	{ day = 2, headline = "Rp30.000", detail = "Tambah receh laci kasir" },
	{ day = 3, headline = "Rp60.000", detail = "Uang saku kasir rajin" },
	{ day = 4, headline = "Loket Ramai", detail = "Komisi ganda 10 menit" },
	{ day = 5, headline = "Rp120.000", detail = "Tambahan modal usaha" },
	{ day = 6, headline = "Tamu Juragan", detail = "Undangan pemilik ruko besar" },
	{ day = 7, headline = "Rp250.000", detail = "+10 Nama Baik Kampung" },
}

local FALLBACK_PROMO_CODES: { PromoCodeSpec } = {
	{ code = "LOKETBARU", rewardText = "+Rp15.000 dan isi ulang receh laci" },
	{ code = "JURAGAN2026", rewardText = "Suasana loket ramai komisi ganda 10 menit" },
	{ code = "KAMPUNGAMANAH", rewardText = "+Rp25.000 dan +5 Nama Baik Kampung" },
	{ code = "STRUKEMAS", rewardText = "+Rp10.000 dan +3 Nama Baik Kampung" },
}

local FALLBACK_STORY_MILESTONES: { StoryFallbackSpec } = {
	{
		questId = "story_struk_pertama",
		title = "Struk Pertama Loket Kampung",
		description = "Layani warga pertamamu sampai serah terima struk.",
		target = 1,
		rewardCash = 10000,
		rewardRep = 3,
		getProgress = function(st: ClientState.SyncedState): number
			return math.max(st.totalCustomersServed or 0, st.tutorialsCompleted or 0)
		end,
	},
	{
		questId = "story_pasang_spanduk",
		title = "Spanduk Baru di Mulut Gang",
		description = "Pasang Spanduk Terpal Baru di depan teras loket.",
		target = 1,
		rewardCash = 15000,
		rewardRep = 5,
		getProgress = function(_st: ClientState.SyncedState): number
			return ClientState.getUpgradeLevel("sign_level")
		end,
	},
	{
		questId = "story_go_qris",
		title = "Loket Terima Bayar QRIS",
		description = "Pasang papan kode QRIS di meja kasir lewat Toko Loket.",
		target = 1,
		rewardCash = 40000,
		rewardRep = 8,
		getProgress = function(_st: ClientState.SyncedState): number
			return ClientState.getUpgradeLevel("qris_unlock")
		end,
	},
	{
		questId = "story_rekut_kasir",
		title = "Punya Pegawai Kasir Sendiri",
		description = "Pekerjakan pegawai kasir pertama untuk menjaga meja kedua.",
		target = 1,
		rewardCash = 75000,
		rewardRep = 12,
		getProgress = function(_st: ClientState.SyncedState): number
			return math.max(ClientState.getUpgradeLevel("hire_kasir"), ClientState.getUpgradeLevel("employee_count"))
		end,
	},
	{
		questId = "story_koleksi_5_warga",
		title = "Akrab dengan Warga Sekampung",
		description = "Catat lima langganan warga berbeda di Buku Warga.",
		target = 5,
		rewardCash = 50000,
		rewardRep = 10,
		getProgress = function(st: ClientState.SyncedState): number
			local count = 0
			for _, entry in pairs(st.customerpedia) do
				if entry.unlocked or entry.servedCount > 0 then
					count += 1
				end
			end
			return count
		end,
	},
}

local ARCHETYPE_VISUAL_META: { [string]: ArchetypeMeta } = {
	ibu_token = {
		monogram = "IT",
		color = Color3.fromRGB(24, 146, 102),
		lore = "Selalu datang tergesa saat meteran listrik rumah mulai bunyi tit-tit-tit di tengah masak nasi.",
		goldenTitle = "Struk Emas Anti Mati Lampu",
	},
	bapak_tagihan = {
		monogram = "BT",
		color = Color3.fromRGB(48, 108, 166),
		lore = "Suka membawa catatan rapi untuk bayar listrik, PDAM, dan BPJS keluarga sekaligus tiap awal bulan.",
		goldenTitle = "Struk Emas Bapak Tertib",
	},
	bocil_topup = {
		monogram = "BP",
		color = Color3.fromRGB(56, 152, 204),
		lore = "Pecah celengan demi kuota mabar bareng teman satu gang. Selalu senang kalau prosesnya ngebut.",
		goldenTitle = "Struk Emas Pejuang Mabar",
	},
	karyawan_qris = {
		monogram = "QR",
		color = Color3.fromRGB(28, 134, 142),
		lore = "Singgah sebentar sebelum jam masuk kantor. Penggemar berat QRIS tanpa ribet tunggu kembalian.",
		goldenTitle = "Struk Emas Kilat Kantor",
	},
	nenek_santai = {
		monogram = "NS",
		color = Color3.fromRGB(138, 104, 168),
		lore = "Warga paling sabar di kampung. Selalu mendoakan loket lancar rezeki dan menyimpan struk rapi.",
		goldenTitle = "Struk Emas Doa Nenek",
	},
	mahasiswa_skripsi = {
		monogram = "MS",
		color = Color3.fromRGB(214, 132, 34),
		lore = "Anak kosan pejuang revisi bab empat. Butuh kuota & listrik kosan kilat, tapi royal kasih tip!",
		goldenTitle = "Struk Emas Lulus Cumlaude",
	},
	pedagang_pasar = {
		monogram = "PP",
		color = Color3.fromRGB(186, 98, 58),
		lore = "Andalan kulakan Pasar Rakyat. Nominal setorannya besar dengan segepok uang hasil dagang pagi.",
		goldenTitle = "Struk Emas Juragan Pasar",
	},
	penipu_kasbon = {
		monogram = "PK",
		color = Color3.fromRGB(198, 66, 66),
		lore = "Sering pura-pura dompet tertinggal atau menyodorkan uang meragukan. Tolak tegas demi menjaga kas loket.",
		goldenTitle = "Struk Emas Kasir Jeli",
	},
	vip_juragan = {
		monogram = "JR",
		color = Color3.fromRGB(214, 148, 14),
		lore = "Pemilik deretan kontrakan dan gudang sembako sekecamatan. Sekali mampir langsung membawa tumpukan tagihan usaha.",
		goldenTitle = "Struk Emas Tamu Kehormatan",
	},
}

local cachedQuestsConfig: any = nil
local cachedRedeemConfig: any = nil

local cardFrame: Frame? = nil
local headerGoldenLabel: TextLabel? = nil
local contentHost: Frame? = nil
local tabButtons: { [TabId]: TextButton } = {}
local tabDots: { [TabId]: Frame } = {}

-- Dynamic references for Tab 2 live countdown & Tab 4 status
local dailyCountdownLabel: TextLabel? = nil
local dailyClaimBtnRef: TextButton? = nil
local promoInputRef: TextBox? = nil
local promoStatusLabel: TextLabel? = nil
local promoFeedbackText = "Tulis kode kupon kampung atau ketuk salah satu kupon di bawah."
local promoFeedbackColor: Color3 = Theme.Colors.TextMuted

local function humanizeQuestText(raw: string): string
	local s = string.gsub(raw, "—", "-")
	s = string.gsub(s, "–", "-")
	s = string.gsub(s, "%s*%(Papan Nama Lv%.1%)", " (Papan Nama Level 1)")
	s = string.gsub(s, "Lv%.(%d+)", "Level %1")
	s = string.gsub(s, "Kasir R15", "pegawai kasir")
	s = string.gsub(s, "%s*%(Customerpedia%)", "")
	s = string.gsub(s, "Customerpedia", "Buku Warga")
	s = string.gsub(s, "%(2%+ tagihan sekaligus%)", "beberapa tagihan sekaligus")
	s = string.gsub(s, "Boost Komisi 2x", "Loket Ramai")
	s = string.gsub(s, "Boost 2x", "Loket Ramai")
	s = string.gsub(s, "Komisi 2x", "Komisi Ganda")
	s = string.gsub(s, "1x Panggilan Juragan VIP", "Undangan pemilik ruko besar")
	s = string.gsub(s, "Panggilan Juragan VIP", "Undangan pemilik ruko besar")
	s = string.gsub(s, "1x Panggilan VIP", "Undangan pemilik ruko besar")
	s = string.gsub(s, "VIP Juragan", "Juragan Ruko")
	s = string.gsub(s, "%s*%(Tamu VIP%)", "")
	s = string.gsub(s, "Tamu VIP", "Tamu Juragan")
	s = string.gsub(s, "Beli upgrade ", "Pasang ")
	s = string.gsub(s, "Upgrade ", "Pasang ")
	s = string.gsub(s, "upgrade ", "perlengkapan ")
	s = string.gsub(s, "Reputasi", "Nama Baik")
	s = string.gsub(s, "(%+%d+)%s*Rep", "%1 Nama Baik")
	s = string.gsub(s, "%s*%+?%-?%d+%%", "")
	s = string.gsub(s, "%s%s+", " ")
	return (string.match(s, "^%s*(.-)%s*$") or s)
end

local activeTab: TabId = "misi"
local isOpen = false
local isDirty = true
local lastQuestSignature = ""
local lastPromoSubmitAt = 0
local preservedPromoText = ""

local function computeQuestSignature(tabId: TabId, state: ClientState.SyncedState): string
	local parts: { string } = {
		tabId,
		tostring(state.goldenReceiptCount or 0),
		tostring(state.dailyStreak or 0),
		tostring(state.canClaimDaily == true),
		tostring(state.questDayKey or ""),
		tostring(state.totalCustomersServed or 0),
		tostring(state.tutorialsCompleted or 0),
		tostring(ClientState.getUpgradeLevel("sign_level")),
		tostring(ClientState.getUpgradeLevel("qris_unlock")),
		tostring(ClientState.getUpgradeLevel("hire_kasir")),
		tostring(ClientState.getUpgradeLevel("employee_count")),
	}
	for _, q in ipairs(state.dailyQuests) do
		table.insert(parts, string.format("dq:%s:%d/%d:%s", q.questId, q.progress, q.target, tostring(q.claimed)))
	end
	if state.storyQuests then
		for _, q in ipairs(state.storyQuests) do
			table.insert(parts, string.format("sq:%s:%d/%d:%s", q.questId, q.progress, q.target, tostring(q.claimed)))
		end
	end
	if state.storyQuestsClaimed then
		local scKeys: { string } = {}
		for k, v in pairs(state.storyQuestsClaimed) do
			if v == true then
				table.insert(scKeys, k)
			end
		end
		table.sort(scKeys)
		for _, k in ipairs(scKeys) do
			table.insert(parts, "sc:" .. k)
		end
	end
	if state.redeemedCodes then
		local rcKeys: { string } = {}
		for k, v in pairs(state.redeemedCodes) do
			if v == true then
				table.insert(rcKeys, k)
			end
		end
		table.sort(rcKeys)
		for _, k in ipairs(rcKeys) do
			table.insert(parts, "rc:" .. k)
		end
	end
	if state.customerpedia then
		local pedKeys: { string } = {}
		for k in pairs(state.customerpedia) do
			table.insert(pedKeys, k)
		end
		table.sort(pedKeys)
		for _, k in ipairs(pedKeys) do
			local e = state.customerpedia[k]
			table.insert(
				parts,
				string.format("cp:%s:%d:%s:%s", k, e.servedCount, tostring(e.unlocked), tostring(e.goldenUnlocked))
			)
		end
	end
	return table.concat(parts, "|")
end

local onOpenedCallback: (() -> ())? = nil
local onClosedCallback: (() -> ())? = nil

local function loadOptionalConfig(moduleName: string): any
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local cfgFolder = if sharedFolder then sharedFolder:FindFirstChild("Config") else nil
	local mod = if cfgFolder then cfgFolder:FindFirstChild(moduleName) else nil
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and typeof(res) == "table" then
			return res
		end
	end
	return nil
end

local function getQuestsConfig(): any
	if cachedQuestsConfig == nil then
		cachedQuestsConfig = loadOptionalConfig("QuestsConfig")
	end
	return cachedQuestsConfig
end

local function getRedeemCodesConfig(): any
	if cachedRedeemConfig == nil then
		cachedRedeemConfig = loadOptionalConfig("RedeemCodesConfig")
	end
	return cachedRedeemConfig
end

local function formatCooldownHMS(seconds: number): string
	local clamped = math.max(0, math.floor(seconds))
	local hours = math.floor(clamped / 3600)
	local mins = math.floor((clamped % 3600) / 60)
	local secs = clamped % 60
	if hours > 0 then
		return string.format("%dj %02dm %02dd", hours, mins, secs)
	end
	return string.format("%02dm %02dd", mins, secs)
end

local function resolveDailyRewardSpecs(): { DailyRewardSpec }
	local cfg = getQuestsConfig()
	local rawList = if typeof(cfg) == "table" then cfg.DailyRewards else nil
	if typeof(rawList) ~= "table" or #rawList == 0 then
		return FALLBACK_DAILY_REWARDS
	end

	local out: { DailyRewardSpec } = {}
	for i = 1, 7 do
		local item = rawList[i]
		local fb = FALLBACK_DAILY_REWARDS[i]
		if typeof(item) == "table" then
			local cashVal = tonumber(item.cash) or tonumber(item.rewardCash) or 0
			local repVal = tonumber(item.reputation) or tonumber(item.rewardRep) or 0
			local boostSec = tonumber(item.boostSec) or tonumber(item.boostSeconds) or 0
			local vipCall = item.spawnVIP == true or item.spawnVip == true or item.vipCall == true or item.freeVip == true
			local refillDrawer = item.refillSmallNotes == true or item.refillDrawer == true or item.refillChange == true

			local headline = ""
			if typeof(item.headline) == "string" and item.headline ~= "" then
				headline = humanizeQuestText(item.headline)
			elseif cashVal > 0 then
				headline = FormatUtil.formatRupiah(cashVal)
			elseif boostSec > 0 then
				headline = "Loket Ramai"
			elseif vipCall then
				headline = "Tamu Juragan"
			elseif typeof(item.label) == "string" and item.label ~= "" then
				headline = humanizeQuestText(item.label)
			elseif fb then
				headline = fb.headline
			else
				headline = "Hari " .. tostring(i)
			end

			local detail = ""
			if typeof(item.detail) == "string" and item.detail ~= "" then
				detail = humanizeQuestText(item.detail)
			elseif typeof(item.description) == "string" and item.description ~= "" then
				detail = humanizeQuestText(item.description)
			elseif typeof(item.label) == "string" and item.label ~= "" and item.label ~= headline then
				detail = humanizeQuestText(item.label)
			else
				local bits: { string } = {}
				if refillDrawer then
					table.insert(bits, "Tambah receh laci")
				end
				if boostSec > 0 then
					table.insert(bits, string.format("Komisi ganda (%d mnt)", math.max(1, math.floor(boostSec / 60))))
				end
				if vipCall then
					table.insert(bits, "Undangan pemilik ruko besar")
				end
				if repVal > 0 then
					table.insert(bits, string.format("+%d Nama Baik", repVal))
				end
				detail = if #bits > 0 then table.concat(bits, " ") elseif fb then fb.detail else "Uang saku harian loket"
			end

			table.insert(out, {
				day = i,
				headline = headline,
				detail = detail,
			})
		elseif fb then
			table.insert(out, fb)
		end
	end
	return out
end

local function resolvePromoCodeSpecs(): { PromoCodeSpec }
	local cfg = getRedeemCodesConfig()
	if typeof(cfg) ~= "table" then
		return FALLBACK_PROMO_CODES
	end

	local rawMap = if typeof(cfg.Codes) == "table" then cfg.Codes else cfg
	local list: { PromoCodeSpec } = {}
	local seen: { [string]: boolean } = {}

	local function pushCode(codeKey: string, entry: any)
		if typeof(entry) ~= "table" then
			return
		end
		if entry.active == false then
			return
		end
		local upper = string.upper(codeKey)
		if seen[upper] then
			return
		end
		seen[upper] = true

		local desc = ""
		if typeof(entry.description) == "string" and entry.description ~= "" then
			desc = humanizeQuestText(entry.description)
		elseif typeof(entry.label) == "string" and entry.label ~= "" then
			desc = humanizeQuestText(entry.label)
		else
			local parts: { string } = {}
			local cashVal = tonumber(entry.cash) or tonumber(entry.rewardCash) or 0
			local repVal = tonumber(entry.reputation) or tonumber(entry.rewardRep) or 0
			local boostSec = tonumber(entry.boostSec) or tonumber(entry.boostSeconds) or 0
			if cashVal > 0 then
				table.insert(parts, "+" .. FormatUtil.formatRupiah(cashVal))
			end
			if entry.refillDrawer == true or entry.refillChange == true then
				table.insert(parts, "Tambah receh laci")
			end
			if boostSec > 0 then
				table.insert(parts, string.format("Komisi ganda (%d mnt)", math.max(1, math.floor(boostSec / 60))))
			end
			if repVal > 0 then
				table.insert(parts, string.format("+%d Nama Baik", repVal))
			end
			desc = if #parts > 0 then table.concat(parts, " • ") else "Bingkisan warga kampung"
		end

		table.insert(list, {
			code = upper,
			rewardText = desc,
		})
	end

	if typeof(cfg.Order) == "table" then
		for _, key in ipairs(cfg.Order) do
			if typeof(key) == "string" and rawMap[key] ~= nil then
				pushCode(key, rawMap[key])
			end
		end
	end
	for key, entry in pairs(rawMap) do
		if typeof(key) == "string" and key ~= "Order" and key ~= "Codes" then
			pushCode(key, entry)
		end
	end

	if #list == 0 then
		return FALLBACK_PROMO_CODES
	end
	return list
end

local function collectDailyAndStoryQuests(
	state: ClientState.SyncedState
): ({ ClientState.QuestEntry }, { ClientState.QuestEntry })
	local dailyList: { ClientState.QuestEntry } = {}
	local storyList: { ClientState.QuestEntry } = {}
	local seenStory: { [string]: boolean } = {}

	for _, q in ipairs(state.dailyQuests) do
		if q.kind == "story" or string.sub(q.questId, 1, 6) == "story_" then
			seenStory[q.questId] = true
			table.insert(storyList, q)
		else
			table.insert(dailyList, q)
		end
	end

	if state.storyQuests then
		for _, q in ipairs(state.storyQuests) do
			if not seenStory[q.questId] then
				seenStory[q.questId] = true
				table.insert(storyList, q)
			end
		end
	end

	-- Lengkapi Misi Warga Kampung dari QuestsConfig.StoryMilestones atau fallback bila server belum mengirimkannya di array
	local cfg = getQuestsConfig()
	local cfgStories = if typeof(cfg) == "table" and typeof(cfg.StoryMilestones) == "table"
		then cfg.StoryMilestones
		else nil
	local claimedMap = state.storyQuestsClaimed or {}

	if cfgStories then
		for idx, item in ipairs(cfgStories) do
			if typeof(item) == "table" then
				local qId = if typeof(item.id) == "string" and item.id ~= ""
					then item.id
					elseif typeof(item.questId) == "string" and item.questId ~= "" then item.questId
					else ("story_" .. tostring(idx))
				if not seenStory[qId] then
					seenStory[qId] = true
					local progVal = 0
					for _, fb in ipairs(FALLBACK_STORY_MILESTONES) do
						if fb.questId == qId then
							progVal = fb.getProgress(state)
							break
						end
					end
					if claimedMap[qId] == true then
						progVal = math.max(progVal, math.floor(tonumber(item.target) or 1))
					end
					table.insert(storyList, {
						questId = qId,
						title = tostring(item.title or item.label or qId),
						description = tostring(item.description or item.desc or ""),
						kind = "story",
						progress = progVal,
						target = math.max(1, math.floor(tonumber(item.target) or 1)),
						rewardCash = math.max(0, math.floor(tonumber(item.rewardCash) or 0)),
						rewardRep = math.max(
							0,
							math.floor(tonumber(item.rewardRep) or tonumber(item.rewardReputation) or 0)
						),
						claimed = claimedMap[qId] == true,
					})
				end
			end
		end
	elseif #storyList == 0 then
		for _, fb in ipairs(FALLBACK_STORY_MILESTONES) do
			if not seenStory[fb.questId] then
				seenStory[fb.questId] = true
				local isClaimed = claimedMap[fb.questId] == true
				local progVal = fb.getProgress(state)
				if isClaimed then
					progVal = math.max(progVal, fb.target)
				end
				table.insert(storyList, {
					questId = fb.questId,
					title = fb.title,
					description = fb.description,
					kind = "story",
					progress = progVal,
					target = fb.target,
					rewardCash = fb.rewardCash,
					rewardRep = fb.rewardRep,
					claimed = isClaimed,
				})
			end
		end
	end

	return dailyList, storyList
end

local function getTotalArchetypeCount(): number
	local count = 0
	for _ in pairs(CustomersConfig.Archetypes) do
		count += 1
	end
	return math.max(1, count)
end

local function clearContentHost()
	dailyCountdownLabel = nil
	dailyClaimBtnRef = nil
	promoInputRef = nil
	promoStatusLabel = nil

	if not contentHost then
		return
	end
	for _, child in ipairs(contentHost:GetChildren()) do
		child:Destroy()
	end
end

local function createVerticalScroll(parent: Instance, size: UDim2, position: UDim2, paddingPx: number): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "TabScroll"
	scroll.Size = size
	scroll.Position = position
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Theme.Colors.BorderStrong
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.Parent = parent
	Theme.addPadding(scroll, 2, 10, 2, 6)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Padding = UDim.new(0, paddingPx)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	return scroll
end

local function buildQuestCard(parent: Instance, q: ClientState.QuestEntry, layoutOrder: number)
	local isClaimed = q.claimed == true
	local isReady = (not isClaimed) and (q.progress >= q.target)
	local ratio = math.clamp(q.progress / math.max(1, q.target), 0, 1)

	local card = Instance.new("Frame")
	card.Name = "QuestCard_" .. q.questId
	card.Size = UDim2.new(1, 0, 0, 98)
	card.BackgroundColor3 = if isClaimed
		then Theme.Colors.PrimarySoft
		elseif isReady then Theme.Colors.GoldSoft
		else Theme.Colors.SurfaceWhite
	card.BorderSizePixel = 0
	card.LayoutOrder = layoutOrder
	card.Parent = parent
	Theme.addCorner(card, 11)
	local strokeCol = if isReady
		then Theme.Colors.Primary
		elseif isClaimed then Theme.Colors.Primary
		else Theme.Colors.Border
	Theme.addStroke(card, strokeCol, if isReady then 2 else 1.3)
	Theme.addPadding(card, 8, 8, 12, 12)

	-- Deskripsi bisa membungkus dua baris tanpa menimpa progres.
	local leftCol = Instance.new("Frame")
	leftCol.Size = UDim2.new(1, -146, 1, 0)
	leftCol.BackgroundTransparency = 1
	leftCol.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, 0, 0, 21)
	titleLbl.BackgroundTransparency = 1
	titleLbl.AutoLocalize = false
	titleLbl.RichText = false
	titleLbl.Text = humanizeQuestText(q.title)
	titleLbl.TextColor3 = Theme.Colors.TextMain
	titleLbl.Font = Theme.Fonts.Heading
	titleLbl.TextSize = 15
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = leftCol

	local rewardBits: { string } = {}
	if q.rewardCash > 0 then
		table.insert(rewardBits, FormatUtil.formatRupiah(q.rewardCash))
	end
	if q.rewardRep > 0 then
		table.insert(rewardBits, string.format("+%d Nama Baik", q.rewardRep))
	end
	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "QuestDescription"
	subLbl.Size = UDim2.new(1, 0, 0, 38)
	subLbl.Position = UDim2.new(0, 0, 0, 22)
	subLbl.BackgroundTransparency = 1
	subLbl.AutoLocalize = false
	subLbl.RichText = false
	subLbl.Text = humanizeQuestText(q.description)
	subLbl.TextColor3 = if isReady then Theme.Colors.GoldText else Theme.Colors.TextMuted
	subLbl.Font = Theme.Fonts.SemiBold
	subLbl.TextSize = 14
	subLbl.TextWrapped = true
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.Parent = leftCol

	local barTrack = Instance.new("Frame")
	barTrack.Name = "ProgressTrack"
	barTrack.Size = UDim2.new(1, -72, 0, 11)
	barTrack.Position = UDim2.new(0, 0, 1, -13)
	barTrack.BackgroundColor3 = Theme.Colors.SurfaceSubtle
	barTrack.BorderSizePixel = 0
	barTrack.Parent = leftCol
	Theme.addCorner(barTrack, 5)

	local barFill = Instance.new("Frame")
	barFill.Name = "ProgressFill"
	barFill.Size = UDim2.fromScale(ratio, 1)
	barFill.BackgroundColor3 = if isReady or isClaimed then Theme.Colors.Primary else Theme.Colors.Gold
	barFill.BorderSizePixel = 0
	barFill.Parent = barTrack
	Theme.addCorner(barFill, 5)

	local progLbl = Instance.new("TextLabel")
	progLbl.Size = UDim2.fromOffset(66, 18)
	progLbl.Position = UDim2.new(1, 0, 1, -17)
	progLbl.AnchorPoint = Vector2.new(1, 0)
	progLbl.BackgroundTransparency = 1
	progLbl.AutoLocalize = false
	progLbl.RichText = false
	progLbl.Text = string.format("%d/%d", math.min(q.progress, q.target), q.target)
	progLbl.TextColor3 = Theme.Colors.TextMain
	progLbl.Font = Theme.Fonts.Heading
	progLbl.TextSize = 13
	progLbl.TextXAlignment = Enum.TextXAlignment.Right
	progLbl.Parent = leftCol

	-- Nilai hadiah tetap terlihat di atas tombol klaim pada layar HP.
	local reward = Instance.new("TextLabel")
	reward.Name = "QuestReward"
	reward.Size = UDim2.fromOffset(136, 20)
	reward.Position = UDim2.new(1, 0, 0, 1)
	reward.AnchorPoint = Vector2.new(1, 0)
	reward.BackgroundTransparency = 1
	reward.AutoLocalize = false
	reward.Text = if #rewardBits > 0 then table.concat(rewardBits, " • ") else "Hadiah kampung"
	reward.TextColor3 = Theme.Colors.GoldText
	reward.Font = Theme.Fonts.Heading
	reward.TextSize = 13
	reward.TextTruncate = Enum.TextTruncate.AtEnd
	reward.TextXAlignment = Enum.TextXAlignment.Right
	reward.Parent = card

	local btnText: string
	local btnBg: Color3
	local btnTxtCol: Color3
	if isClaimed then
		btnText = "SELESAI"
		btnBg = Theme.Colors.SurfaceWhite
		btnTxtCol = Theme.Colors.PrimaryDark
	elseif isReady then
		btnText = "AMBIL"
		btnBg = Theme.Colors.Primary
		btnTxtCol = Theme.Colors.TextInverse
	else
		btnText = string.format("%d / %d", math.min(q.progress, q.target), q.target)
		btnBg = Theme.Colors.SurfaceSubtle
		btnTxtCol = Theme.Colors.TextMuted
	end

	local claimBtn = Theme.createButton({
		Name = "ClaimQuestBtn_" .. q.questId,
		Text = btnText,
		Size = UDim2.fromOffset(132, 44),
		Position = UDim2.new(1, 0, 1, -3),
		AnchorPoint = Vector2.new(1, 1),
		BgColor = btnBg,
		TextColor = btnTxtCol,
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Radius = 9,
		Parent = card,
	})
	claimBtn.AutoLocalize = false
	claimBtn.RichText = false
	claimBtn.Active = isReady
	if isClaimed then
		Theme.addStroke(claimBtn, Theme.Colors.Primary, 1.3)
	end
	claimBtn.Activated:Connect(function()
		if not isReady then
			return
		end
		ClientState.requestClaimQuest(q.questId)
	end)
end

local function buildSectionTitle(parent: Instance, text: string, subText: string, layoutOrder: number)
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 26)
	header.BackgroundTransparency = 1
	header.LayoutOrder = layoutOrder
	header.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.48, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.AutoLocalize = false
	lbl.RichText = false
	lbl.Text = text
	lbl.TextColor3 = Theme.Colors.PrimaryDark
	lbl.Font = Theme.Fonts.Heading
	lbl.TextSize = 14
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = header

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(0.52, 0, 1, 0)
	sub.Position = UDim2.new(0.48, 0, 0, 0)
	sub.BackgroundTransparency = 1
	sub.AutoLocalize = false
	sub.RichText = false
	sub.Text = subText
	sub.TextColor3 = Theme.Colors.TextMuted
	sub.Font = Theme.Fonts.SemiBold
	sub.TextSize = 13
	sub.TextTruncate = Enum.TextTruncate.AtEnd
	sub.TextXAlignment = Enum.TextXAlignment.Right
	sub.Parent = header
end

local function renderMisiTab(state: ClientState.SyncedState)
	if not contentHost then
		return
	end
	local scroll = createVerticalScroll(contentHost, UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), 8)
	local dailyList, storyList = collectDailyAndStoryQuests(state)
	local order = 0
	local opening = Players.LocalPlayer:GetAttribute("OpeningStep")
	local hint = Players.LocalPlayer:GetAttribute("OpeningHint")
	if typeof(opening) == "number" and opening > 0 and typeof(hint) == "string" then
		local guide = Instance.new("TextLabel")
		guide.Name = "PembeliPertama"
		guide.Size = UDim2.new(1, 0, 0, 44)
		guide.BackgroundColor3 = Theme.Colors.Gold
		guide.TextColor3 = Theme.Colors.TextMain
		guide.Font = Theme.Fonts.Heading
		guide.TextSize = 15
		guide.TextWrapped = true
		guide.Text = string.format("BUKA LOKET   %d/4    /    %s", opening, hint)
		guide.Parent = scroll
		Theme.addCorner(guide, 8)
	end

	order += 1
	buildSectionTitle(scroll, "TUGAS LOKET HARI INI", "Berganti setiap pagi", order)

	if #dailyList == 0 then
		order += 1
		local emptyBox = Instance.new("Frame")
		emptyBox.Size = UDim2.new(1, 0, 0, 56)
		emptyBox.BackgroundColor3 = Theme.Colors.SurfaceWhite
		emptyBox.BorderSizePixel = 0
		emptyBox.LayoutOrder = order
		emptyBox.Parent = scroll
		Theme.addCorner(emptyBox, 10)
		Theme.addStroke(emptyBox, Theme.Colors.Border, 1.2)

		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1, -24, 1, 0)
		emptyLbl.Position = UDim2.new(0, 12, 0, 0)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.AutoLocalize = false
		emptyLbl.RichText = false
		emptyLbl.Text = "Belum ada catatan tugas baru. Buka loket dan layani warga dulu ya."
		emptyLbl.TextColor3 = Theme.Colors.TextMuted
		emptyLbl.Font = Theme.Fonts.SemiBold
		emptyLbl.TextSize = 14
		emptyLbl.TextWrapped = true
		emptyLbl.TextXAlignment = Enum.TextXAlignment.Left
		emptyLbl.Parent = emptyBox
	else
		for _, q in ipairs(dailyList) do
			order += 1
			buildQuestCard(scroll, q, order)
		end
	end

	order += 1
	buildSectionTitle(scroll, "CATATAN USAHA KAMPUNG", "Tanda mata warga untuk perkembangan loketmu", order)
	for _, q in ipairs(storyList) do
		order += 1
		buildQuestCard(scroll, q, order)
	end
end

local function renderHarianTab(state: ClientState.SyncedState)
	if not contentHost then
		return
	end

	local streak = ClientState.getDailyStreak()
	local canClaim = ClientState.canClaimDaily()
	local cooldownSec = ClientState.getDailyCooldownRemainingSec()
	local activeDay = if canClaim then ((streak % 7) + 1) else (if streak == 0 then 1 else (((streak - 1) % 7) + 1))
	local claimedDaysInCycle = if canClaim then (streak % 7) else (if streak == 0 then 0 else (((streak - 1) % 7) + 1))

	-- Top CTA Banner (64px)
	local banner = Instance.new("Frame")
	banner.Name = "DailyBanner"
	banner.Size = UDim2.new(1, 0, 0, 64)
	banner.BackgroundColor3 = if canClaim then Theme.Colors.GoldSoft else Theme.Colors.SurfaceWhite
	banner.BorderSizePixel = 0
	banner.Parent = contentHost
	Theme.addCorner(banner, 12)
	Theme.addStroke(banner, if canClaim then Theme.Colors.Gold else Theme.Colors.Border, 1.8)
	Theme.addPadding(banner, 8, 8, 14, 12)

	local bTitle = Instance.new("TextLabel")
	bTitle.Size = UDim2.new(1, -246, 0, 23)
	bTitle.BackgroundTransparency = 1
	bTitle.AutoLocalize = false
	bTitle.RichText = false
	bTitle.Text = string.format("ABSEN BUKA LOKET 7 HARI  •  HARI KE-%d", math.max(1, activeDay))
	bTitle.TextColor3 = Theme.Colors.TextMain
	bTitle.Font = Theme.Fonts.Heading
	bTitle.TextSize = 15
	bTitle.TextTruncate = Enum.TextTruncate.AtEnd
	bTitle.TextXAlignment = Enum.TextXAlignment.Left
	bTitle.Parent = banner

	local bSub = Instance.new("TextLabel")
	bSub.Name = "DailyCooldownLabel"
	bSub.Size = UDim2.new(1, -246, 0, 20)
	bSub.Position = UDim2.new(0, 0, 0, 25)
	bSub.BackgroundTransparency = 1
	bSub.AutoLocalize = false
	bSub.RichText = false
	bSub.Text = if canClaim
		then string.format("Uang saku hari ke-%d sudah siap diambil.", activeDay)
		elseif cooldownSec > 0 then ("Sudah diambil hari ini. Buka lagi dalam " .. formatCooldownHMS(cooldownSec))
		else "Buka loket lagi besok untuk melanjutkan absen harianmu."
	bSub.TextColor3 = if canClaim then Theme.Colors.PrimaryDark else Theme.Colors.TextMuted
	bSub.Font = Theme.Fonts.SemiBold
	bSub.TextSize = 13
	bSub.TextTruncate = Enum.TextTruncate.AtEnd
	bSub.TextXAlignment = Enum.TextXAlignment.Left
	bSub.Parent = banner
	dailyCountdownLabel = bSub

	local claimBtn = Theme.createButton({
		Name = "ClaimDailyRewardBtn",
		Text = if canClaim then "AMBIL HADIAH HARI INI" else "SUDAH DIAMBIL",
		Size = UDim2.fromOffset(230, 44),
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = if canClaim then Theme.Colors.Primary else Theme.Colors.SurfaceSubtle,
		TextColor = if canClaim then Theme.Colors.TextInverse else Theme.Colors.TextMuted,
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Radius = 10,
		Parent = banner,
	})
	claimBtn.AutoLocalize = false
	claimBtn.RichText = false
	claimBtn.Active = canClaim
	claimBtn.Activated:Connect(function()
		if not ClientState.canClaimDaily() then
			return
		end
		ClientState.requestClaimDailyReward()
	end)
	dailyClaimBtnRef = claimBtn

	-- Grid 7 Kartu Hadiah Harian (ScrollingFrame VerticalAlignment = Top)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "DailyRewardsScroll"
	scroll.Size = UDim2.new(1, 0, 1, -72)
	scroll.Position = UDim2.new(0, 0, 0, 72)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Theme.Colors.BorderStrong
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.Parent = contentHost
	Theme.addPadding(scroll, 2, 10, 2, 6)

	Theme.catalog(scroll, 192, 152, 3)

	local rewards = resolveDailyRewardSpecs()
	for idx, spec in ipairs(rewards) do
		local dayNum = spec.day
		local isReadyToday = canClaim and dayNum == activeDay
		local isClaimedDay = dayNum <= claimedDaysInCycle
		local isDay7 = dayNum == 7

		local cardBg = if isReadyToday
			then Theme.Colors.GoldSoft
			elseif isClaimedDay then Theme.Colors.PrimarySoft
			elseif isDay7 then Color3.fromRGB(255, 250, 236)
			else Theme.Colors.SurfaceWhite
		local cardStroke = if isReadyToday
			then Theme.Colors.Gold
			elseif isClaimedDay then Theme.Colors.Primary
			elseif isDay7 then Theme.Colors.Gold
			else Theme.Colors.Border

		local dayCard = Instance.new("Frame")
		dayCard.Name = "DailyCard_Day" .. tostring(dayNum)
		dayCard.BackgroundColor3 = cardBg
		dayCard.BorderSizePixel = 0
		dayCard.LayoutOrder = idx
		dayCard.Parent = scroll
		Theme.addCorner(dayCard, 11)
		Theme.addStroke(dayCard, cardStroke, if isReadyToday then 2.2 else 1.4)
		Theme.addPadding(dayCard, 8, 8, 9, 9)

		local dayTag = Instance.new("TextLabel")
		dayTag.Size = UDim2.new(1, 0, 0, 22)
		dayTag.BackgroundColor3 = if isReadyToday or isDay7
			then Theme.Colors.Gold
			elseif isClaimedDay then Theme.Colors.Primary
			else Theme.Colors.SurfaceSubtle
		dayTag.AutoLocalize = false
		dayTag.RichText = false
		dayTag.Text = if isDay7 then "HARI 7 (SPESIAL)" else ("HARI " .. tostring(dayNum))
		dayTag.TextColor3 = if isClaimedDay and not isDay7 then Theme.Colors.TextInverse else Theme.Colors.TextMain
		dayTag.Font = Theme.Fonts.Heading
		dayTag.TextSize = 13
		dayTag.Parent = dayCard
		Theme.addCorner(dayTag, 6)

		local headLbl = Instance.new("TextLabel")
		headLbl.Size = UDim2.new(1, 0, 0, 24)
		headLbl.Position = UDim2.new(0, 0, 0, 26)
		headLbl.BackgroundTransparency = 1
		headLbl.AutoLocalize = false
		headLbl.RichText = false
		headLbl.Text = spec.headline
		headLbl.TextColor3 = Theme.Colors.PrimaryDark
		headLbl.Font = Theme.Fonts.Heading
		headLbl.TextSize = 16
		headLbl.TextTruncate = Enum.TextTruncate.AtEnd
		headLbl.Parent = dayCard

		local detLbl = Instance.new("TextLabel")
		detLbl.Size = UDim2.new(1, 0, 0, 36)
		detLbl.Position = UDim2.new(0, 0, 0, 50)
		detLbl.BackgroundTransparency = 1
		detLbl.AutoLocalize = false
		detLbl.RichText = false
		detLbl.Text = spec.detail
		detLbl.TextColor3 = Theme.Colors.TextMuted
		detLbl.Font = Theme.Fonts.SemiBold
		detLbl.TextSize = 13
		detLbl.TextWrapped = true
		detLbl.Parent = dayCard

		local statusText: string
		local statusBg: Color3
		local statusCol: Color3
		if isReadyToday then
			statusText = "SIAP DIAMBIL"
			statusBg = Theme.Colors.Primary
			statusCol = Theme.Colors.TextInverse
		elseif isClaimedDay then
			statusText = "SUDAH DIAMBIL"
			statusBg = Theme.Colors.SurfaceWhite
			statusCol = Theme.Colors.PrimaryDark
		else
			statusText = "MENUNGGU HARI"
			statusBg = Theme.Colors.SurfaceSubtle
			statusCol = Theme.Colors.TextMuted
		end

		local chipBtn = Theme.createButton({
			Name = "DayStatus_" .. tostring(dayNum),
			Text = statusText,
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.new(0, 0, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BgColor = statusBg,
			TextColor = statusCol,
			Font = Theme.Fonts.Heading,
			TextSize = 14,
			Radius = 6,
			Parent = dayCard,
		})
		chipBtn.AutoLocalize = false
		chipBtn.RichText = false
		chipBtn.Active = isReadyToday
		chipBtn.Activated:Connect(function()
			if isReadyToday and ClientState.canClaimDaily() then
				ClientState.requestClaimDailyReward()
			end
		end)
	end
end

local function renderWargaTab(state: ClientState.SyncedState)
	if not contentHost then
		return
	end

	local totalArch = getTotalArchetypeCount()
	local goldCount = ClientState.getGoldenReceiptCount()

	-- Banner Koleksi Struk Emas
	local banner = Instance.new("Frame")
	banner.Name = "GoldenReceiptBanner"
	banner.Size = UDim2.new(1, 0, 0, 58)
	banner.BackgroundColor3 = Theme.Colors.GoldSoft
	banner.BorderSizePixel = 0
	banner.Parent = contentHost
	Theme.addCorner(banner, 12)
	Theme.addStroke(banner, Theme.Colors.Gold, 1.8)
	Theme.addPadding(banner, 6, 6, 14, 12)

	local bTitle = Instance.new("TextLabel")
	bTitle.Size = UDim2.new(1, -206, 0, 22)
	bTitle.BackgroundTransparency = 1
	bTitle.AutoLocalize = false
	bTitle.RichText = false
	bTitle.Text = string.format("ARSIP STRUK EMAS: %d / %d WARGA", goldCount, totalArch)
	bTitle.TextColor3 = Theme.Colors.TextMain
	bTitle.Font = Theme.Fonts.Heading
	bTitle.TextSize = 15
	bTitle.TextTruncate = Enum.TextTruncate.AtEnd
	bTitle.TextXAlignment = Enum.TextXAlignment.Left
	bTitle.Parent = banner

	local bSub = Instance.new("TextLabel")
	bSub.Size = UDim2.new(1, -206, 0, 20)
	bSub.Position = UDim2.new(0, 0, 0, 23)
	bSub.BackgroundTransparency = 1
	bSub.AutoLocalize = false
	bSub.RichText = false
	bSub.Text = "Layani tagihan warga dengan teliti untuk menyimpan kenangan Struk Emas."
	bSub.TextColor3 = Theme.Colors.GoldText
	bSub.Font = Theme.Fonts.SemiBold
	bSub.TextSize = 13
	bSub.TextTruncate = Enum.TextTruncate.AtEnd
	bSub.TextXAlignment = Enum.TextXAlignment.Left
	bSub.Parent = banner

	local bonusPill = Instance.new("Frame")
	bonusPill.Size = UDim2.fromOffset(194, 38)
	bonusPill.Position = UDim2.new(1, 0, 0.5, 0)
	bonusPill.AnchorPoint = Vector2.new(1, 0.5)
	bonusPill.BackgroundColor3 = Theme.Colors.Gold
	bonusPill.BorderSizePixel = 0
	bonusPill.Parent = banner
	Theme.addCorner(bonusPill, 9)

	local bonusLbl = Instance.new("TextLabel")
	bonusLbl.Size = UDim2.fromScale(1, 1)
	bonusLbl.BackgroundTransparency = 1
	bonusLbl.AutoLocalize = false
	bonusLbl.RichText = false
	bonusLbl.Text = if goldCount > 0 then string.format("%d ARSIP TERSIMPAN", goldCount) else "BELUM ADA ARSIP"
	bonusLbl.TextColor3 = Theme.Colors.TextMain
	bonusLbl.Font = Theme.Fonts.Heading
	bonusLbl.TextSize = 13
	bonusLbl.Parent = bonusPill

	-- Grid 2 Kolom Buku Warga (1 kolom lebar penuh di HP lanskap)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "CustomerpediaScroll"
	scroll.Size = UDim2.new(1, 0, 1, -64)
	scroll.Position = UDim2.new(0, 0, 0, 64)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Theme.Colors.BorderStrong
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.Parent = contentHost
	Theme.addPadding(scroll, 2, 10, 2, 6)

	Theme.catalog(scroll, 338, 138, 2)

	local orderedIds: { string } = {}
	local seenArch: { [string]: boolean } = {}
	if typeof(CustomersConfig.ArchetypeOrder) == "table" then
		for _, id in ipairs(CustomersConfig.ArchetypeOrder) do
			if CustomersConfig.Archetypes[id] and not seenArch[id] then
				seenArch[id] = true
				table.insert(orderedIds, id)
			end
		end
	end
	for id in pairs(CustomersConfig.Archetypes) do
		if not seenArch[id] then
			seenArch[id] = true
			table.insert(orderedIds, id)
		end
	end

	for idx, archId in ipairs(orderedIds) do
		local arch: any = CustomersConfig.Archetypes[archId]
		if typeof(arch) ~= "table" then
			continue
		end
		local pedEntry = ClientState.getCustomerpediaEntry(archId)
		local isGolden = pedEntry.goldenUnlocked == true or state.goldenReceipts[archId] == true
		local isMet = pedEntry.unlocked == true or pedEntry.servedCount > 0 or isGolden
		local visMeta = ARCHETYPE_VISUAL_META[archId]
			or {
				monogram = string.upper(string.sub(archId, 1, 2)),
				color = Theme.Colors.Primary,
				lore = "Warga kampung ramah yang sering mampir bayar tagihan di loketmu.",
				goldenTitle = "Struk Emas Warga",
			}

		local rawLore = if archId == "vip_juragan"
			then visMeta.lore
			elseif typeof(arch.lore) == "string" and arch.lore ~= "" then arch.lore
			elseif typeof(arch.customerpediaBio) == "string" and arch.customerpediaBio ~= "" then arch.customerpediaBio
			elseif typeof(arch.bio) == "string" and arch.bio ~= "" then arch.bio
			else visMeta.lore
		local loreText = humanizeQuestText(rawLore)
		local goldTitle = humanizeQuestText(
			if typeof(arch.goldenReceiptTitle) == "string" and arch.goldenReceiptTitle ~= ""
				then arch.goldenReceiptTitle
				else visMeta.goldenTitle
		)

		local card = Instance.new("Frame")
		card.Name = "WargaCard_" .. archId
		card.BackgroundColor3 = if isGolden
			then Theme.Colors.GoldSoft
			elseif isMet then Theme.Colors.SurfaceWhite
			else Theme.Colors.SurfaceSubtle
		card.BorderSizePixel = 0
		card.LayoutOrder = idx
		card.Parent = scroll
		Theme.addCorner(card, 12)
		Theme.addStroke(
			card,
			if isGolden then Theme.Colors.Gold elseif isMet then Theme.Colors.Border else Theme.Colors.BorderStrong,
			if isGolden then 2.2 else 1.3
		)
		Theme.addPadding(card, 8, 8, 10, 10)

		local iconColor = if typeof(arch.accentColor) == "Color3" then arch.accentColor :: Color3 else visMeta.color

		-- Ikon / Warna khas archetype di kiri atas
		local iconBox = Instance.new("Frame")
		iconBox.Name = "ArchetypeIcon"
		iconBox.Size = UDim2.fromOffset(38, 38)
		iconBox.BackgroundColor3 = if isMet then iconColor:Lerp(Theme.Colors.TextMain, 0.52) else Theme.Colors.TextMuted
		iconBox.BorderSizePixel = 0
		iconBox.Parent = card
		Theme.addCorner(iconBox, 9)
		if isGolden then
			Theme.addStroke(iconBox, Theme.Colors.Gold, 2)
		end

		local monoLbl = Instance.new("TextLabel")
		monoLbl.Size = UDim2.fromScale(1, 1)
		monoLbl.BackgroundTransparency = 1
		monoLbl.AutoLocalize = false
		monoLbl.RichText = false
		monoLbl.Text = visMeta.monogram
		monoLbl.TextColor3 = Theme.Colors.TextInverse
		monoLbl.Font = Theme.Fonts.Heading
		monoLbl.TextSize = 15
		monoLbl.Parent = iconBox

		-- Nama archetype + badge STRUK EMAS
		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -164, 0, 20)
		titleLbl.Position = UDim2.new(0, 46, 0, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.AutoLocalize = false
		titleLbl.RichText = false
		titleLbl.Text = humanizeQuestText(tostring(arch.roleLabel or archId))
		titleLbl.TextColor3 = Theme.Colors.TextMain
		titleLbl.Font = Theme.Fonts.Heading
		titleLbl.TextSize = 15
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.Parent = card

		local badgeLbl = Instance.new("TextLabel")
		badgeLbl.Name = "GoldenBadge"
		badgeLbl.Size = UDim2.fromOffset(112, 22)
		badgeLbl.Position = UDim2.new(1, 0, 0, 0)
		badgeLbl.AnchorPoint = Vector2.new(1, 0)
		badgeLbl.AutoLocalize = false
		badgeLbl.RichText = false
		badgeLbl.Font = Theme.Fonts.Heading
		badgeLbl.TextSize = 12
		if isGolden then
			badgeLbl.BackgroundColor3 = Theme.Colors.Gold
			badgeLbl.TextColor3 = Theme.Colors.TextMain
			badgeLbl.Text = "STRUK EMAS"
		elseif isMet then
			badgeLbl.BackgroundColor3 = Theme.Colors.PrimarySoft
			badgeLbl.TextColor3 = Theme.Colors.PrimaryDark
			badgeLbl.Text = "TERDATA"
		else
			badgeLbl.BackgroundColor3 = Theme.Colors.SurfaceWhite
			badgeLbl.TextColor3 = Theme.Colors.TextMuted
			badgeLbl.Text = "BELUM HADIR"
		end
		badgeLbl.Parent = card
		Theme.addCorner(badgeLbl, 6)

		-- Contoh nama warga kampung
		local sampleNames = if typeof(arch.displayNames) == "table" and #arch.displayNames > 0
			then table.concat(arch.displayNames, ", ")
			else ""
		local subNameLbl = Instance.new("TextLabel")
		subNameLbl.Size = UDim2.new(1, -46, 0, 18)
		subNameLbl.Position = UDim2.new(0, 46, 0, 21)
		subNameLbl.BackgroundTransparency = 1
		subNameLbl.AutoLocalize = false
		subNameLbl.RichText = false
		subNameLbl.Text = if sampleNames ~= "" then ("Warga: " .. sampleNames) else "Warga Kampung"
		subNameLbl.TextColor3 = Theme.Colors.TextMuted
		subNameLbl.Font = Theme.Fonts.SemiBold
		subNameLbl.TextSize = 13
		subNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		subNameLbl.TextXAlignment = Enum.TextXAlignment.Left
		subNameLbl.Parent = card

		-- Lore kampung
		local loreLbl = Instance.new("TextLabel")
		loreLbl.Size = UDim2.new(1, 0, 0, 54)
		loreLbl.Position = UDim2.new(0, 0, 0, 43)
		loreLbl.BackgroundTransparency = 1
		loreLbl.AutoLocalize = false
		loreLbl.RichText = false
		loreLbl.Text = loreText
		loreLbl.TextColor3 = if isMet then Theme.Colors.TextMain else Theme.Colors.TextMuted
		loreLbl.Font = Theme.Fonts.Body
		loreLbl.TextSize = 14
		loreLbl.TextWrapped = true
		loreLbl.TextTruncate = Enum.TextTruncate.AtEnd
		loreLbl.TextXAlignment = Enum.TextXAlignment.Left
		loreLbl.TextYAlignment = Enum.TextYAlignment.Top
		loreLbl.Parent = card

		-- Kaki kartu: jumlah dilayani + gelar Struk Emas
		local footRow = Instance.new("Frame")
		footRow.Size = UDim2.new(1, 0, 0, 20)
		footRow.Position = UDim2.new(0, 0, 1, 0)
		footRow.AnchorPoint = Vector2.new(0, 1)
		footRow.BackgroundTransparency = 1
		footRow.Parent = card

		local servedLbl = Instance.new("TextLabel")
		servedLbl.Size = UDim2.new(0.42, 0, 1, 0)
		servedLbl.BackgroundTransparency = 1
		servedLbl.AutoLocalize = false
		servedLbl.RichText = false
		servedLbl.Text = string.format("Dilayani: %dx", pedEntry.servedCount)
		servedLbl.TextColor3 = Theme.Colors.PrimaryDark
		servedLbl.Font = Theme.Fonts.Heading
		servedLbl.TextSize = 13
		servedLbl.TextXAlignment = Enum.TextXAlignment.Left
		servedLbl.Parent = footRow

		local tipRightLbl = Instance.new("TextLabel")
		tipRightLbl.Size = UDim2.new(0.58, 0, 1, 0)
		tipRightLbl.Position = UDim2.new(0.42, 0, 0, 0)
		tipRightLbl.BackgroundTransparency = 1
		tipRightLbl.AutoLocalize = false
		tipRightLbl.RichText = false
		tipRightLbl.Text = if isGolden
			then goldTitle
			elseif arch.isVIP then "Langganan Ruko Besar"
			else "Layani rapi untuk Struk Emas"
		tipRightLbl.TextColor3 = if isGolden then Theme.Colors.GoldText else Theme.Colors.TextMuted
		tipRightLbl.Font = Theme.Fonts.SemiBold
		tipRightLbl.TextSize = 12
		tipRightLbl.TextTruncate = Enum.TextTruncate.AtEnd
		tipRightLbl.TextXAlignment = Enum.TextXAlignment.Right
		tipRightLbl.Parent = footRow
	end
end

local function submitPromoCode(rawText: string, fromButton: boolean?)
	local now = os.clock()
	if now - lastPromoSubmitAt < 0.25 then
		return
	end
	lastPromoSubmitAt = now

	local stripped = string.gsub(rawText, "[%c]", "")
	local trimmed = string.match(stripped, "^%s*(.-)%s*$") or ""
	local upperCode = string.upper(trimmed)

	if #upperCode < 3 then
		promoFeedbackText = "Tulis paling sedikit 3 huruf atau angka kupon ya."
		promoFeedbackColor = Theme.Colors.Danger
		if promoStatusLabel then
			promoStatusLabel.Text = promoFeedbackText
			promoStatusLabel.TextColor3 = promoFeedbackColor
		end
		return
	end

	local redeemed = ClientState.getRedeemedCodes()
	if redeemed[upperCode] == true then
		promoFeedbackText = string.format("Kupon %s sudah pernah kamu pakai sebelumnya.", upperCode)
		promoFeedbackColor = Theme.Colors.Warn
		if promoStatusLabel then
			promoStatusLabel.Text = promoFeedbackText
			promoStatusLabel.TextColor3 = promoFeedbackColor
		end
		return
	end

	if not fromButton then
		AudioController.play("sfx_ui_click")
	end
	promoFeedbackText = string.format("Mencocokkan kupon %s di buku catatan...", upperCode)
	promoFeedbackColor = Theme.Colors.PrimaryDark
	if promoStatusLabel then
		promoStatusLabel.Text = promoFeedbackText
		promoStatusLabel.TextColor3 = promoFeedbackColor
	end
	ClientState.requestRedeemCode(upperCode)
end

local function renderKodeTab(state: ClientState.SyncedState)
	if not contentHost then
		return
	end

	local scroll = createVerticalScroll(contentHost, UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), 10)

	-- Kartu Input Kode Promo
	local inputCard = Instance.new("Frame")
	inputCard.Name = "PromoInputCard"
	inputCard.Size = UDim2.new(1, 0, 0, 134)
	inputCard.BackgroundColor3 = Theme.Colors.SurfaceWhite
	inputCard.BorderSizePixel = 0
	inputCard.LayoutOrder = 1
	inputCard.Parent = scroll
	Theme.addCorner(inputCard, 12)
	Theme.addStroke(inputCard, Theme.Colors.Primary, 1.6)
	Theme.addPadding(inputCard, 12, 10, 14, 14)

	local hLbl = Instance.new("TextLabel")
	hLbl.Size = UDim2.new(1, 0, 0, 21)
	hLbl.BackgroundTransparency = 1
	hLbl.AutoLocalize = false
	hLbl.RichText = false
	hLbl.Text = "TUKAR KUPON WARGA KAMPUNG"
	hLbl.TextColor3 = Theme.Colors.TextMain
	hLbl.Font = Theme.Fonts.Heading
	hLbl.TextSize = 16
	hLbl.TextXAlignment = Enum.TextXAlignment.Left
	hLbl.Parent = inputCard

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.new(1, 0, 0, 20)
	subLbl.Position = UDim2.new(0, 0, 0, 23)
	subLbl.BackgroundTransparency = 1
	subLbl.AutoLocalize = false
	subLbl.RichText = false
	subLbl.Text = "Masukkan tulisan kupon warga untuk tambahan modal kas atau uang receh laci."
	subLbl.TextColor3 = Theme.Colors.TextMuted
	subLbl.Font = Theme.Fonts.Body
	subLbl.TextSize = 13
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.Parent = inputCard

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 44)
	row.Position = UDim2.new(0, 0, 0, 47)
	row.BackgroundTransparency = 1
	row.Parent = inputCard

	local boxWrap = Instance.new("Frame")
	boxWrap.Name = "PromoTextBoxWrap"
	boxWrap.Size = UDim2.new(1, -172, 1, 0)
	boxWrap.BackgroundColor3 = Theme.Colors.Surface
	boxWrap.BorderSizePixel = 0
	boxWrap.Parent = row
	Theme.addCorner(boxWrap, 10)
	Theme.addStroke(boxWrap, Theme.Colors.BorderStrong, 1.5)

	local textBox = Instance.new("TextBox")
	textBox.Name = "PromoCodeInput"
	textBox.Size = UDim2.new(1, -20, 1, 0)
	textBox.Position = UDim2.new(0, 10, 0, 0)
	textBox.BackgroundTransparency = 1
	textBox.Text = preservedPromoText
	textBox.PlaceholderText = "Tulis kupon (contoh: LOKETBARU)..."
	textBox.PlaceholderColor3 = Theme.Colors.TextMuted
	textBox.TextColor3 = Theme.Colors.TextMain
	textBox.Font = Theme.Fonts.Mono
	textBox.TextSize = 16
	textBox.TextXAlignment = Enum.TextXAlignment.Left
	textBox.ClearTextOnFocus = false
	textBox.AutoLocalize = false
	textBox.RichText = false
	textBox.ClipsDescendants = true
	textBox.Parent = boxWrap
	promoInputRef = textBox

	local sanitizing = false
	textBox:GetPropertyChangedSignal("Text"):Connect(function()
		if sanitizing then
			return
		end
		local cleaned = string.upper(string.gsub(textBox.Text, "[^%w_%-]", ""))
		if #cleaned > 24 then
			cleaned = string.sub(cleaned, 1, 24)
		end
		if cleaned ~= textBox.Text then
			sanitizing = true
			textBox.Text = cleaned
			sanitizing = false
		end
		preservedPromoText = textBox.Text
	end)

	textBox.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			submitPromoCode(textBox.Text)
		end
	end)
	textBox.ReturnPressedFromOnScreenKeyboard:Connect(function()
		submitPromoCode(textBox.Text)
	end)

	local redeemBtn = Theme.createButton({
		Name = "RedeemCodeBtn",
		Text = "PAKAI KUPON",
		Size = UDim2.fromOffset(160, 44),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Radius = 10,
		Parent = row,
	})
	redeemBtn.AutoLocalize = false
	redeemBtn.RichText = false
	redeemBtn.Activated:Connect(function()
		submitPromoCode(textBox.Text, true)
	end)

	local stLbl = Instance.new("TextLabel")
	stLbl.Name = "PromoStatusLabel"
	stLbl.Size = UDim2.new(1, 0, 0, 20)
	stLbl.Position = UDim2.new(0, 0, 1, -20)
	stLbl.BackgroundTransparency = 1
	stLbl.AutoLocalize = false
	stLbl.RichText = false
	stLbl.Text = promoFeedbackText
	stLbl.TextColor3 = promoFeedbackColor
	stLbl.Font = Theme.Fonts.SemiBold
	stLbl.TextSize = 13
	stLbl.TextTruncate = Enum.TextTruncate.AtEnd
	stLbl.TextXAlignment = Enum.TextXAlignment.Left
	stLbl.Parent = inputCard
	promoStatusLabel = stLbl

	-- Daftar Kupon & Status Klaim
	buildSectionTitle(scroll, "DAFTAR KUPON KAMPUNG", "Ketuk 'ISI KUPON' lalu tekan pakai", 2)

	local redeemed = state.redeemedCodes or {}
	local promoList = resolvePromoCodeSpecs()
	for idx, spec in ipairs(promoList) do
		local isUsed = redeemed[spec.code] == true

		local itemCard = Instance.new("Frame")
		itemCard.Name = "PromoRow_" .. spec.code
		itemCard.Size = UDim2.new(1, 0, 0, 66)
		itemCard.BackgroundColor3 = if isUsed then Theme.Colors.PrimarySoft else Theme.Colors.SurfaceWhite
		itemCard.BorderSizePixel = 0
		itemCard.LayoutOrder = 2 + idx
		itemCard.Parent = scroll
		Theme.addCorner(itemCard, 10)
		Theme.addStroke(itemCard, if isUsed then Theme.Colors.Primary else Theme.Colors.Border, 1.3)
		Theme.addPadding(itemCard, 6, 6, 12, 10)

		local codeBadge = Instance.new("TextLabel")
		codeBadge.Size = UDim2.fromOffset(152, 34)
		codeBadge.Position = UDim2.new(0, 0, 0.5, 0)
		codeBadge.AnchorPoint = Vector2.new(0, 0.5)
		codeBadge.BackgroundColor3 = if isUsed then Theme.Colors.SurfaceWhite else Theme.Colors.GoldSoft
		codeBadge.AutoLocalize = false
		codeBadge.RichText = false
		codeBadge.Text = spec.code
		codeBadge.TextColor3 = if isUsed then Theme.Colors.PrimaryDark else Theme.Colors.GoldText
		codeBadge.Font = Theme.Fonts.Mono
		codeBadge.TextSize = 14
		codeBadge.Parent = itemCard
		Theme.addCorner(codeBadge, 7)

		local rewLbl = Instance.new("TextLabel")
		rewLbl.Size = UDim2.new(1, -310, 1, 0)
		rewLbl.Position = UDim2.new(0, 162, 0, 0)
		rewLbl.BackgroundTransparency = 1
		rewLbl.AutoLocalize = false
		rewLbl.RichText = false
		rewLbl.Text = spec.rewardText
		rewLbl.TextColor3 = Theme.Colors.TextMain
		rewLbl.Font = Theme.Fonts.SemiBold
		rewLbl.TextSize = 14
		rewLbl.TextWrapped = true
		rewLbl.TextTruncate = Enum.TextTruncate.AtEnd
		rewLbl.TextXAlignment = Enum.TextXAlignment.Left
		rewLbl.Parent = itemCard

		local fillBtn = Theme.createButton({
			Name = "PromoActionBtn_" .. spec.code,
			Text = if isUsed then "SUDAH DIPAKAI" else "ISI KUPON",
			Size = UDim2.fromOffset(138, 44),
			Position = UDim2.new(1, 0, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BgColor = if isUsed then Theme.Colors.SurfaceWhite else Theme.Colors.Gold,
			TextColor = if isUsed then Theme.Colors.PrimaryDark else Theme.Colors.TextMain,
			Font = Theme.Fonts.Heading,
			TextSize = 14,
			Radius = 8,
			Parent = itemCard,
		})
		fillBtn.AutoLocalize = false
		fillBtn.RichText = false
		fillBtn.Active = not isUsed
		fillBtn.Activated:Connect(function()
			if isUsed then
				return
			end
			preservedPromoText = spec.code
			if promoInputRef then
				promoInputRef.Text = spec.code
			end
			promoFeedbackText = string.format("Kupon %s sudah tertulis. Tekan 'PAKAI KUPON' di atas.", spec.code)
			promoFeedbackColor = Theme.Colors.PrimaryDark
			if promoStatusLabel then
				promoStatusLabel.Text = promoFeedbackText
				promoStatusLabel.TextColor3 = promoFeedbackColor
			end
		end)
	end
end

local function refreshView()
	local state = ClientState.getState()
	local totalArch = getTotalArchetypeCount()
	local goldCount = ClientState.getGoldenReceiptCount()

	if headerGoldenLabel then
		headerGoldenLabel.Text = string.format("Struk Emas: %d / %d Warga", goldCount, totalArch)
	end

	local hasQuestReady = ClientState.hasAnyClaimableQuest()
	local dailyList, storyList = collectDailyAndStoryQuests(state)
	if not hasQuestReady then
		for _, q in ipairs(dailyList) do
			if not q.claimed and q.progress >= q.target then
				hasQuestReady = true
				break
			end
		end
	end
	if not hasQuestReady then
		for _, q in ipairs(storyList) do
			if not q.claimed and q.progress >= q.target then
				hasQuestReady = true
				break
			end
		end
	end
	local hasDailyReady = ClientState.canClaimDaily()

	for _, spec in ipairs(TABS) do
		local btn = tabButtons[spec.id]
		if btn then
			local isActive = (spec.id == activeTab)
			btn.BackgroundColor3 = if isActive then Theme.Colors.Primary else Theme.Colors.SurfaceWhite
			btn.TextColor3 = if isActive then Theme.Colors.TextInverse else Theme.Colors.TextMain
		end
		local dot = tabDots[spec.id]
		if dot then
			if spec.id == "misi" then
				dot.Visible = hasQuestReady
			elseif spec.id == "harian" then
				dot.Visible = hasDailyReady
			else
				dot.Visible = false
			end
		end
	end

	-- Jika kode yang sedang diketik sudah berhasil ditukar, bersihkan draft input
	if activeTab == "kode" and preservedPromoText ~= "" and state.redeemedCodes[preservedPromoText] == true then
		preservedPromoText = ""
	end

	-- Jangan rebuild tab Kode saat pemain sedang mengetik di TextBox agar fokus keyboard tidak putus
	if activeTab == "kode" and promoInputRef and promoInputRef:IsFocused() then
		return
	end

	clearContentHost()
	if activeTab == "misi" then
		renderMisiTab(state)
	elseif activeTab == "harian" then
		renderHarianTab(state)
	elseif activeTab == "warga" then
		renderWargaTab(state)
	else
		renderKodeTab(state)
	end
	lastQuestSignature = computeQuestSignature(activeTab, state)
	isDirty = false
end

function QuestModal.onOpened(cb: () -> ())
	onOpenedCallback = cb
end

function QuestModal.onClosed(cb: () -> ())
	onClosedCallback = cb
end

function QuestModal.isVisible(): boolean
	return isOpen and cardFrame ~= nil and cardFrame.Visible
end

function QuestModal.getActiveTab(): TabId
	return activeTab
end

function QuestModal.open(defaultTab: string?)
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

	refreshView()

	Theme.present(cardFrame)
	if onOpenedCallback then
		onOpenedCallback()
	end
end

function QuestModal.close()
	if not cardFrame then
		return
	end
	local wasOpen = isOpen
	isOpen = false

	if promoInputRef and promoInputRef:IsFocused() then
		promoInputRef:ReleaseFocus()
	end

	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(cardFrame) then
		GuiService.SelectedObject = nil
	end

	Theme.dismiss(cardFrame)
	if wasOpen and onClosedCallback then
		onClosedCallback()
	end
end

function QuestModal.toggle()
	if QuestModal.isVisible() then
		QuestModal.close()
	else
		QuestModal.open()
	end
end

function QuestModal.init(parentGui: ScreenGui)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	-- Panel 848x436 (<= 860x448, ramah iPhone SE 568x320 sampai 1080p, ZIndex = 21)
	local card = Instance.new("Frame")
	card.Name = "QuestModal"
	card.Size = UDim2.fromOffset(848, 436)
	card.Position = UDim2.fromScale(0.5, 0.54)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Theme.Colors.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.SelectionGroup = true
	card.Visible = false
	card.ZIndex = 21
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.Primary, 2)
	Theme.attachModalScale(card, { baseWidth = 848, baseHeight = 436, posScaleY = 0.54 })
	cardFrame = card

	-- Header hijau loket + aksen emas hangat
	local header = Instance.new("Frame")
	header.Name = "QuestHeader"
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
	hTitle.Name = "HeaderTitle"
	hTitle.Size = UDim2.new(1, -322, 1, 0)
	hTitle.Position = UDim2.new(0, 16, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.AutoLocalize = false
	hTitle.RichText = false
	hTitle.Text = "BUKU WARGA"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 17
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local goldenPill = Instance.new("Frame")
	goldenPill.Name = "HeaderGoldenPill"
	goldenPill.Size = UDim2.fromOffset(230, 32)
	goldenPill.Position = UDim2.new(1, -64, 0.5, -1)
	goldenPill.AnchorPoint = Vector2.new(1, 0.5)
	goldenPill.BackgroundColor3 = Theme.Colors.GoldSoft
	goldenPill.BorderSizePixel = 0
	goldenPill.Parent = header
	Theme.addCorner(goldenPill, 8)
	Theme.addPadding(goldenPill, 0, 0, 10, 10)

	local goldenLbl = Instance.new("TextLabel")
	goldenLbl.Name = "HeaderGoldenLabel"
	goldenLbl.Size = UDim2.fromScale(1, 1)
	goldenLbl.BackgroundTransparency = 1
	goldenLbl.AutoLocalize = false
	goldenLbl.RichText = false
	goldenLbl.Text = "Struk Emas: 0 / 9 Warga"
	goldenLbl.TextColor3 = Theme.Colors.GoldText
	goldenLbl.Font = Theme.Fonts.Heading
	goldenLbl.TextSize = 13
	goldenLbl.TextTruncate = Enum.TextTruncate.AtEnd
	goldenLbl.Parent = goldenPill
	headerGoldenLabel = goldenLbl

	local closeBtn = Theme.createButton({
		Name = "CloseQuestBtn",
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
		QuestModal.close()
	end)

	-- Baris 4 Tab
	local tabBar = Instance.new("Frame")
	tabBar.Name = "QuestTabBar"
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
			Name = "QuestTab_" .. spec.id,
			Text = spec.label,
			Size = UDim2.new(0.25, -6, 1, 0),
			BgColor = Theme.Colors.SurfaceWhite,
			TextColor = Theme.Colors.TextMain,
			Font = Theme.Fonts.Heading,
			TextSize = 14,
			Radius = 9,
			LayoutOrder = idx,
			Parent = tabBar,
		})
		tBtn.AutoLocalize = false
		tBtn.RichText = false
		tBtn.TextTruncate = Enum.TextTruncate.AtEnd
		Theme.addStroke(tBtn, Theme.Colors.Border, 1.4)

		local dot = Instance.new("Frame")
		dot.Name = "TabClaimDot"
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
				refreshView()
			end
		end)

		tabButtons[spec.id] = tBtn
		tabDots[spec.id] = dot
	end

	-- Area konten tab (Y = 104..424)
	local host = Instance.new("Frame")
	host.Name = "QuestContentHost"
	host.Size = UDim2.new(1, -28, 1, -122)
	host.Position = UDim2.new(0, 14, 0, 110)
	host.BackgroundTransparency = 1
	host.Parent = card
	contentHost = host

	-- Refresh otomatis saat StateSync tiba sementara modal terbuka (skip saat tersembunyi / state sama)
	ClientState.onStateChanged(function(st)
		if not QuestModal.isVisible() then
			isDirty = true
			return
		end
		local sig = computeQuestSignature(activeTab, st)
		if isDirty or sig ~= lastQuestSignature then
			refreshView()
		end
	end)

	-- Perbarui feedback inline Tab Kupon saat toast datang
	ClientState.onToast(function(toast)
		if isOpen and activeTab == "kode" then
			promoFeedbackText = humanizeQuestText(toast.text)
			if toast.level == "error" then
				promoFeedbackColor = Theme.Colors.Danger
			elseif toast.level == "warn" then
				promoFeedbackColor = Theme.Colors.Warn
			else
				promoFeedbackColor = Theme.Colors.PrimaryDark
			end
			if promoStatusLabel then
				promoStatusLabel.Text = promoFeedbackText
				promoStatusLabel.TextColor3 = promoFeedbackColor
			end
		end
	end)

	-- Timer 1 detik ringan untuk countdown Hadiah 7 Hari saat Tab Harian aktif
	task.spawn(function()
		while card.Parent do
			if isOpen and activeTab == "harian" and dailyCountdownLabel then
				local canClaim = ClientState.canClaimDaily()
				local rem = ClientState.getDailyCooldownRemainingSec()
				if canClaim then
					dailyCountdownLabel.Text = "Uang saku hari ini sudah siap diambil."
					dailyCountdownLabel.TextColor3 = Theme.Colors.PrimaryDark
					if dailyClaimBtnRef and not dailyClaimBtnRef.Active then
						refreshView()
					end
				elseif rem > 0 then
					dailyCountdownLabel.Text = "Sudah diambil hari ini. Buka lagi dalam " .. formatCooldownHMS(rem)
					dailyCountdownLabel.TextColor3 = Theme.Colors.TextMuted
				end
			end
			task.wait(1)
		end
	end)
end

return QuestModal
