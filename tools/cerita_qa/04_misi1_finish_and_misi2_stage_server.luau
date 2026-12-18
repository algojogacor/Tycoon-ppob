-- tools/cerita_qa/04_misi1_finish_and_misi2_stage_server.luau (Server)
-- Selesaikan Misi 1.1 (Mbak Rani -> Bu Tini), verifikasi 0 uang/rep tambahan + cangkir_bu_tini terbuka.
-- Lalu pindah ke Dermaga Sungai (Pak Darto), uji bebas Jeda/Abandon & mulai ulang Misi 1.2!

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

-- Step 1 Misi 1.1: Mbak Rani
goNpc("quest_mbak_rani", Vector3.new(0, 3.2, -5.5))
local _, st1 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_mbak_rani" })

-- Step 2 Misi 1.1: Kembali Bu Tini -> Misi 1.1 Selesai!
goNpc("quest_bu_tini", Vector3.new(-5.5, 3.2, 4.5))
local _, st2 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_bu_tini" })
local afterM1Game = testBridge:Invoke("getState", pl)

-- Pindah ke Pak Darto di Dermaga Sungai: uji Mulai -> Jeda (Abandon) -> Mulai lagi!
goNpc("quest_pak_darto", Vector3.new(-5.5, 3.2, 1.5))
storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_darto" })
local _, stAbandon = storyBridge:Invoke("triggerStoryAction", { action = "abandon_mission" })
local _, stM2 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_darto" })

return HttpService:JSONEncode({
	step1NextIdx = st1.activeStepIndex,
	m1Completed = st2.completedMissions.b1_m1_kopi_bu_tini == true,
	m1CosmeticUnlocked = st2.unlockedCosmetics.cangkir_bu_tini == true,
	m1CashDelta = afterM1Game.cash - beforeGame.cash,
	m1RepDelta = afterM1Game.reputation - beforeGame.reputation,
	abandonClearedActive = stAbandon.activeMissionId == "",
	m2Started = stM2.activeMissionId == "b1_m2_kabar_dermaga",
	m2StepIndex = stM2.activeStepIndex,
})
