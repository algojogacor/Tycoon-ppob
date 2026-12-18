-- tools/cerita_qa/06_misi2_finish_and_misi3_stage_server.luau (Server)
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

-- Lapor Pak Darto -> Misi 1.2 Selesai!
goNpc("quest_pak_darto", Vector3.new(-5.5, 3.2, 1.5))
local _, stM2Done = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_darto" })
local afterM2Game = testBridge:Invoke("getState", pl)

-- Mulai Misi 1.3 di Mbak Rani (Bank)
goNpc("quest_mbak_rani", Vector3.new(0, 3.2, -5.5))
local _, stM3Start = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_mbak_rani" })

-- Konfirmasi ke Pak Guru (SD Negeri 01) -> masuk Step 2 (antrekan Bang Modusan mengganti kedatangan reguler!)
goNpc("quest_pak_guru", Vector3.new(6.0, 3.2, 0))
storyBridge:Invoke("clearStoryCustomerCooldown")
local _, stM3Step2 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_guru" })

return HttpService:JSONEncode({
	m2Completed = stM2Done.completedMissions.b1_m2_kabar_dermaga == true,
	m2TitleUnlocked = stM2Done.unlockedTitles.penerus_kios_paman == true,
	m2CashDelta = afterM2Game.cash - beforeGame.cash,
	m2RepDelta = afterM2Game.reputation - beforeGame.reputation,
	m3Started = stM3Start.activeMissionId == "b1_m3_jejak_kasbon",
	m3StepIndex = stM3Step2.activeStepIndex,
})
