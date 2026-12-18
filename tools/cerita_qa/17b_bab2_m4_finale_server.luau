-- tools/cerita_qa/17b_bab2_m4_finale_server.luau (Server)
-- Jalankan Finale Bab 2 (b2_m4_gembok_ruko): Pak RT (Balai Desa) -> Pak Guru (Arsip Sengketa Pak Surya) -> Pak RT (buka Bab 3!)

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

-- Mulai Misi 2.4 di Pak RT
goNpc("quest_pak_rt", Vector3.new(6.0, 3.2, 0))
local _, stStart = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_rt" })

-- Step 1: Cek arsip tahun lalu di Pak Guru
goNpc("quest_pak_guru", Vector3.new(6.0, 3.2, 0))
local _, stStep2 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_guru" })

-- Step 2: Lapor ke Pak RT -> Bab 2 Selesai, Bab 3 terbuka!
goNpc("quest_pak_rt", Vector3.new(6.0, 3.2, 0))
local _, stFinale = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_rt" })
local afterGame = testBridge:Invoke("getState", pl)

return HttpService:JSONEncode({
	m24Started = stStart.activeMissionId == "b2_m4_gembok_ruko",
	step2Reached = stStep2.activeStepIndex == 2,
	m24Completed = stFinale.completedMissions.b2_m4_gembok_ruko == true,
	bab2Complete = stFinale.bab2Complete == true,
	chapterAfterBab2 = stFinale.chapter,
	titlePenjagaAmanah = stFinale.unlockedTitles.penjaga_amanah_kampung == true,
	nextAvailable = stFinale.availableMissionIds,
	cashDelta = afterGame.cash - beforeGame.cash,
	repDelta = afterGame.reputation - beforeGame.reputation,
})
