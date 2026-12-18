-- tools/cerita_qa/20_bab3_m3_cliffhanger_server.luau (Server)
-- 1. Selesaikan Misi 3.2 Step 3 di Pak RT (nama baik Paman Hendra pulih resmi di RW 02, gelar kebanggaan_kampung_harapan).
-- 2. Jalankan Misi 3.3 Finale Musim 1 / Cliffhanger (b3_m3_amplop_seberang_jalan):
--    Bu Tini (surat Paman + amplop tanpa perangko kunci RK-02) -> Mbak Rani (kartu tantangan admin Rp0 Pak Surya 'S.')
--    -> Pak RT (Akhir Musim 1 - Bersambung ke Bab 4 + Kotak Kunci RK-02).
-- 3. UJI PERSISTENSI KELUAR-MASUK SERVER PASCA-CLIFFHANGER BAB 3 (testLeaveRejoinRoundTrip):
--    memastikan 11/11 misi, 6/6 gelar, 7/7 kosmetik, dan season1Complete == true bertahan utuh tanpa reset!

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players:GetPlayers()[1]
local storyBridge = ServerScriptService:WaitForChild("_StudioStoryServerBridge", 10) :: BindableFunction
local testBridge = ServerScriptService:WaitForChild("_StudioTestBridge", 10) :: BindableFunction

local function goNpc(npcId: string, offset: Vector3)
	local npc = StoryConfig.getNpc(npcId)
	assert(npc, "missing npc " .. npcId)
	pcall(function() pl:RequestStreamAroundAsync(npc.worldPos) end)
	task.wait(0.4)
	if pl.Character then
		pl.Character:PivotTo(CFrame.lookAt(npc.worldPos + offset, npc.worldPos + Vector3.new(0, 3.2, 0)))
	end
	task.wait(0.3)
end

local beforeGame = testBridge:Invoke("getState", pl)

-- Selesaikan Misi 3.2 Step 3 di Pak RT
goNpc("quest_pak_rt", Vector3.new(6.0, 3.2, 0))
local _, stM32Done = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_rt" })

-- Mulai Misi 3.3 (Cliffhanger Akhir Musim 1) di Bu Tini
goNpc("quest_bu_tini", Vector3.new(0, 3.2, -5.8))
local _, stM33Start = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_bu_tini" })

-- Step 1: Periksakan Kunci Kuningan RK-02 & kartu 'S.' ke Mbak Rani
goNpc("quest_mbak_rani", Vector3.new(0, 3.2, -5.8))
local _, stM33Step2 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_mbak_rani" })

-- Step 2: Serahkan laporan ke Pak RT -> Akhir Musim 1 - Bersambung ke Bab 4!
goNpc("quest_pak_rt", Vector3.new(6.0, 3.2, 0))
local _, stCliffhanger = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_rt" })
local afterGame = testBridge:Invoke("getState", pl)

-- Simulasi keluar-masuk server pasca-cliffhanger Bab 3!
local rtOk, rtReport = storyBridge:Invoke("testLeaveRejoinRoundTrip")

return HttpService:JSONEncode({
	m32Completed = stM32Done.completedMissions.b3_m2_sidang_warga == true,
	titleKebanggaan = stM32Done.unlockedTitles.kebanggaan_kampung_harapan == true,
	m33Started = stM33Start.activeMissionId == "b3_m3_amplop_seberang_jalan",
	m33Step2Reached = stM33Step2.activeStepIndex == 2,
	m33Completed = stCliffhanger.completedMissions.b3_m3_amplop_seberang_jalan == true,
	bab3Complete = stCliffhanger.bab3Complete == true,
	season1Complete = stCliffhanger.season1Complete == true,
	titleKunciRK02 = stCliffhanger.unlockedTitles.pemegang_kunci_rk02 == true,
	kotakKunciRK02 = stCliffhanger.unlockedCosmetics.kotak_kunci_rk02 == true,
	cashDelta = afterGame.cash - beforeGame.cash,
	repDelta = afterGame.reputation - beforeGame.reputation,
	postBab3RoundTripOk = rtOk,
	postBab3RoundTrip = rtReport,
})
