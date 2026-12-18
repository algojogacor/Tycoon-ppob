-- tools/cerita_qa/15b_bab2_m1_arsip_server.luau (Server)
-- Jalankan Bab 2 Misi 2.1 (b2_m1_arsip_bank): Mbak Rani (Bank) -> Ustadz Hasyim (Musholla) -> Mbak Rani (Map Arsip Hijau Bank)
-- Biarkan dialog penutup Mbak Rani terbuka untuk cerita_06_bab2_investigasi_mutasi.jpg.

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

-- Mulai Misi 2.1 di Mbak Rani
goNpc("quest_mbak_rani", Vector3.new(0, 3.2, -5.8))
local _, stStart = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_mbak_rani" })

-- Step 1: Tanya Ustadz Hasyim
goNpc("quest_ustadz_hasyim", Vector3.new(6.0, 3.2, 0))
local _, stStep2 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_ustadz_hasyim" })

-- Step 2: Kembali ke Mbak Rani -> Misi 2.1 selesai & Map Arsip Hijau terbuka!
goNpc("quest_mbak_rani", Vector3.new(0, 3.2, -5.8))
local _, stDone = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_mbak_rani" })
local afterGame = testBridge:Invoke("getState", pl)

return HttpService:JSONEncode({
	m21Started = stStart.activeMissionId == "b2_m1_arsip_bank",
	step2Reached = stStep2.activeStepIndex == 2,
	m21Completed = stDone.completedMissions.b2_m1_arsip_bank == true,
	mapArsipUnlocked = stDone.unlockedCosmetics.map_arsip_bank == true,
	chapter = stDone.chapter,
	nextAvailable = stDone.availableMissionIds,
	cashDelta = afterGame.cash - beforeGame.cash,
	repDelta = afterGame.reputation - beforeGame.reputation,
})
