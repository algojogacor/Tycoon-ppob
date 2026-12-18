"""Generate tools/cerita_qa/uji_cerita_ketat_headless.luau from live src/ modules.

Embeds the exact verbatim production source of:
  - src/shared/Config/DenominationsConfig.luau
  - src/shared/Config/PPOBConfig.luau
  - src/shared/Config/UpgradesConfig.luau
  - src/shared/Config/StoryConfig.luau
  - src/server/DataTemplate.luau
  - src/server/StoryService.luau
and dynamically `require("../../src/shared/Config/ManualBookConfig")` live from disk,
so `tools\\bin\\luau.exe tools\\cerita_qa\\uji_cerita_ketat_headless.luau` runs in < 0.2s
with zero external dependencies and non-zero exit code on ANY failure.
Re-run this generator whenever Bab 4+ or StoryConfig/StoryService/DataTemplate changes.
"""

from pathlib import Path

REPO = Path(r"d:\Projects\tycoon-loket-ppob")
OUT = REPO / "tools/cerita_qa/uji_cerita_ketat_headless.luau"


def read_luau(rel: str) -> str:
    txt = (REPO / rel).read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    # Strip `--!strict` from embedded chunks so top-level harness controls strictness cleanly
    lines = txt.splitlines()
    if lines and lines[0].strip() == "--!strict":
        lines[0] = "-- (embedded verbatim from " + rel + ")"
    return "\n".join(lines)


denom_src = read_luau("src/shared/Config/DenominationsConfig.luau")
ppob_src = read_luau("src/shared/Config/PPOBConfig.luau")
upg_src = read_luau("src/shared/Config/UpgradesConfig.luau")
story_cfg_src = read_luau("src/shared/Config/StoryConfig.luau")
data_tpl_src = read_luau("src/server/DataTemplate.luau")
story_svc_src = read_luau("src/server/StoryService.luau")

# Build a Bab 4 modular injection variant by appending a dummy Bab4 to StoryConfig's CHAPTER_MODULES
# WITHOUT hardcoding StoryConfig internals — proves modular Bab 4+ plug-in directly!
assert "local CHAPTER_MODULES: { ChapterModule } = {\n\tBab1,\n\tBab2,\n\tBab3,\n}" in story_cfg_src
bab4_injection = """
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
}"""

story_cfg_bab4_src = story_cfg_src.replace(
    "local CHAPTER_MODULES: { ChapterModule } = {\n\tBab1,\n\tBab2,\n\tBab3,\n}",
    bab4_injection,
    1,
)

# For DataTemplate & StoryService embedded blocks, route `require(...)` to our module registry
def rewrite_requires(code: str) -> str:
    return (
        code.replace("require(ReplicatedStorage.Shared.Config.DenominationsConfig)", "__MODS.DenominationsConfig")
        .replace("require(ReplicatedStorage.Shared.Config.PPOBConfig)", "__MODS.PPOBConfig")
        .replace("require(ReplicatedStorage.Shared.Config.UpgradesConfig)", "__MODS.UpgradesConfig")
        .replace("require(ReplicatedStorage.Shared.Config.StoryConfig)", "__MODS.StoryConfig")
        .replace("require(ReplicatedStorage.Shared.Types)", "__MODS.Types")
        .replace("require(ReplicatedStorage.Shared.RemotesContract)", "__MODS.RemotesContract")
        .replace("require(script.Parent.DataTemplate)", "__MODS.DataTemplate")
        .replace("require(script.Parent.DataService)", "__MODS.DataService")
        .replace("require(script.Parent.EconomyService)", "__MODS.EconomyService")
        .replace("require(script.Parent.PlotService)", "__MODS.PlotService")
        .replace("require(script.Parent.OpeningService)", "__MODS.OpeningService")
        .replace("require(script.Parent.QuestService)", "__MODS.QuestService")
        .replace("require(script.Parent.CustomerService)", "__MODS.CustomerService")
        .replace("require(script.Parent.AnalyticsService)", "__MODS.AnalyticsService")
    )


data_tpl_patched = rewrite_requires(data_tpl_src)
story_svc_patched = rewrite_requires(story_svc_src)

HARNESS_HEAD = """-- tools/cerita_qa/uji_cerita_ketat_headless.luau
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
""" + denom_src + """
end)()

__MODS.PPOBConfig = (function()
""" + ppob_src + """
end)()

__MODS.UpgradesConfig = (function()
""" + upg_src + """
end)()

__MODS.StoryConfig = (function()
""" + story_cfg_src + """
end)()

local StoryConfigWithDummyBab4 = (function()
""" + story_cfg_bab4_src + """
end)()

__MODS.DataTemplate = (function()
""" + data_tpl_patched + """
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
""" + story_svc_patched + """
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
"""

OUT.write_text(HARNESS_HEAD, encoding="utf-8", newline="\n")
print(f"Generated {OUT} ({OUT.stat().st_size} bytes)")
