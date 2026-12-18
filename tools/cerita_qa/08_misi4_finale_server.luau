-- tools/cerita_qa/08_misi4_finale_server.luau (Server)
-- Jalankan Finale Bab 1 (Misi 1.4): Pak RT (Balai Desa) -> Ustadz Hasyim (Musholla) -> Pak RT (Serah Terima Piagam RW 02 & buka Bab 2)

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
	task.wait(0.45)
	if pl.Character then
		pl.Character:PivotTo(CFrame.lookAt(npc.worldPos + offset, npc.worldPos + Vector3.new(0, 3.2, 0)))
	end
	task.wait(0.35)
end

local beforeGame = testBridge:Invoke("getState", pl)

-- Mulai Misi 1.4 di Pak RT (Balai Desa)
goNpc("quest_pak_rt", Vector3.new(6.0, 3.2, 0))
local _, stStart = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_rt" })

-- Step 1: Ustadz Hasyim (Musholla Agung Al-Ikhlas)
goNpc("quest_ustadz_hasyim", Vector3.new(6.0, 3.2, 0))
local _, stStep2 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_ustadz_hasyim" })

-- Step 2: Kembali ke Pak RT -> Bab 1 Selesai, Bab 2 langsung terbuka!
goNpc("quest_pak_rt", Vector3.new(6.0, 3.2, 0))
local _, stFinale = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_rt" })
local afterGame = testBridge:Invoke("getState", pl)

return HttpService:JSONEncode({
	m4Started = stStart.activeMissionId == "b1_m4_rapat_balai_rt",
	step2Reached = stStep2.activeStepIndex == 2,
	m4Completed = stFinale.completedMissions.b1_m4_rapat_balai_rt == true,
	bab1Complete = stFinale.bab1Complete == true,
	chapterAfterBab1 = stFinale.chapter,
	nextAvailable = stFinale.availableMissionIds,
	titleUnlocked = stFinale.unlockedTitles.loket_andalan_rw02 == true,
	piagamUnlocked = stFinale.unlockedCosmetics.piagam_rw02 == true,
	m4CashDelta = afterGame.cash - beforeGame.cash,
	m4RepDelta = afterGame.reputation - beforeGame.reputation,
})
