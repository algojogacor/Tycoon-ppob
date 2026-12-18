-- tools/cerita_qa/16b_bab2_m2_finish_m3_stage_and_roundtrip_server.luau (Server)
-- 1. Selesaikan Misi 2.2 Step 2 di Bu Tini (gelar kasir_tangan_cepat terbuka).
-- 2. Mulai Misi 2.3 (b2_m3_struk_editan) di Bu Tini -> lanjut Step 1 di Pak Darto (masuk Step 2 reject_fraud Mas Sliwer).
-- 3. UJI PERSISTENSI KELUAR-MASUK SERVER DI TENGAH BAB 2 (testLeaveRejoinRoundTrip):
--    memastikan DataService.savePlayer + JSON round-trip + DataTemplate.reconcile + StoryService.initPlayer
--    mempertahankan chapter == 2, activeMissionId == "b2_m3_struk_editan", activeStepIndex == 2 tanpa reset!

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

-- Selesaikan Misi 2.2 Step 2 di Bu Tini
goNpc("quest_bu_tini", Vector3.new(0, 3.2, -5.8))
local _, stM22Done = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_bu_tini" })

-- Mulai Misi 2.3 di Bu Tini
storyBridge:Invoke("clearStoryCustomerCooldown")
local _, stM23Start = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_bu_tini" })

-- Step 1 Misi 2.3: Tanya Pak Darto di Dermaga Sungai -> masuk Step 2 (tolak Mas Sliwer)
goNpc("quest_pak_darto", Vector3.new(-6.0, 3.2, 0))
local _, stM23Step2 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_darto" })
local afterGame = testBridge:Invoke("getState", pl)

-- Simulasi keluar-masuk server tepat di tengah Bab 2!
storyBridge:Invoke("clearStoryCustomerCooldown")
local rtOk, rtReport = storyBridge:Invoke("testLeaveRejoinRoundTrip")

return HttpService:JSONEncode({
	m22Completed = stM22Done.completedMissions.b2_m2_antrean_sore == true,
	titleKasirCepat = stM22Done.unlockedTitles.kasir_tangan_cepat == true,
	m23Started = stM23Start.activeMissionId == "b2_m3_struk_editan",
	m23Step2Ready = stM23Step2.activeStepIndex == 2,
	talkCashDelta = afterGame.cash - beforeGame.cash,
	talkRepDelta = afterGame.reputation - beforeGame.reputation,
	midBab2RoundTripOk = rtOk,
	midBab2RoundTrip = rtReport,
})
