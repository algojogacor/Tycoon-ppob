-- tools/cerita_qa/01_server_security_migration.luau (Server)
-- Memverifikasi:
-- 1. StoryConfig.validateGraph() lulus 100% (3 bab playable, 11 misi, 0 stub coming_soon, 1 cliffhanger).
-- 2. Migrasi pemain lama (v2 tanpa storyProgress), pemain baru (mulai di Prolog), pemain di tengah Bab 1,
--    dan pemain pasca-Bab 1 lama (otomatis lanjut ke Bab 2 tanpa reset).
-- 3. Keamanan validasi jarak & fuzzing RequestStoryAction (0 mutasi uang/reputasi).
-- 4. Tahan jam siang cerah (10.0) agar tangkapan layar konsisten.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local pl = Players:GetPlayers()[1]
assert(pl, "Tidak ada player aktif")

local storyBridge = ServerScriptService:WaitForChild("_StudioStoryServerBridge", 10) :: BindableFunction
local testBridge = ServerScriptService:WaitForChild("_StudioTestBridge", 10) :: BindableFunction

testBridge:Invoke("holdClockTime", 10.0)

local graphOk, graphRes = storyBridge:Invoke("validateGraph")
local _, initStory = storyBridge:Invoke("getState")
local initGame = testBridge:Invoke("getState", pl)

-- 1. Uji migrasi lossless pemain lama + pemain baru + tengah bab
local vetOk, vetRes = storyBridge:Invoke("testVeteranMigration")

-- 2. Uji keamanan validasi jarak server: panggil interact_npc dari jauh (>16 stud) & input rusak harus ditolak!
local beforeCash = initGame.cash
local beforeRep = initGame.reputation
storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_bu_tini" })
storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_palsu_999" })
storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = string.rep("A", 200) })
storyBridge:Invoke("triggerStoryAction", { action = "complete_mission_hack", arg = "b1_m1_kopi_bu_tini" })
storyBridge:Invoke("triggerStoryAction", { action = "track_mission", arg = 0 / 0 })

local _, afterFuzzStory = storyBridge:Invoke("getState")
local afterFuzzGame = testBridge:Invoke("getState", pl)

local out = {
	validateGraphOk = graphOk,
	validateGraph = graphRes,
	openingStep = pl:GetAttribute("OpeningStep"),
	initIntroSeen = initStory.introSeen,
	initPrologueDone = initStory.prologueDone,
	veteranMigrationOk = vetOk,
	veteranResult = vetRes,
	farAndFuzzRejected = afterFuzzStory.activeMissionId == ""
		and afterFuzzGame.cash == beforeCash
		and afterFuzzGame.reputation == beforeRep,
	cashUnchanged = afterFuzzGame.cash == beforeCash,
	repUnchanged = afterFuzzGame.reputation == beforeRep,
}
return HttpService:JSONEncode(out)
