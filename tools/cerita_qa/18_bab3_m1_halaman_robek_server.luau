-- tools/cerita_qa/18_bab3_m1_halaman_robek_server.luau (Server)
-- Jalankan Bab 3 Misi 3.1 (b3_m1_halaman_robek): Pak Darto -> Mbak Rani -> Ustadz Hasyim (Plakat Kios Jujur Paman Hendra).
-- Dialog penutup Ustadz Hasyim dibiarkan terbuka untuk cerita_07_bab3_nama_baik_paman.jpg.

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

-- Mulai Misi 3.1 di Pak Darto (Dermaga Sungai)
goNpc("quest_pak_darto", Vector3.new(-6.0, 3.2, 0))
local _, stStart = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_darto" })

-- Step 1: Verifikasi ke Mbak Rani (Bank Kampung Harapan)
goNpc("quest_mbak_rani", Vector3.new(0, 3.2, -5.8))
local _, stStep2 = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_mbak_rani" })

-- Step 2: Saksi Ustadz Hasyim (Musholla Al-Ikhlas) -> Misi 3.1 selesai!
goNpc("quest_ustadz_hasyim", Vector3.new(6.0, 3.2, 0))
local _, stDone = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_ustadz_hasyim" })
local afterGame = testBridge:Invoke("getState", pl)

return HttpService:JSONEncode({
	m31Started = stStart.activeMissionId == "b3_m1_halaman_robek",
	step2Reached = stStep2.activeStepIndex == 2,
	m31Completed = stDone.completedMissions.b3_m1_halaman_robek == true,
	plakatUnlocked = stDone.unlockedCosmetics.plakat_nama_baik_paman == true,
	nextAvailable = stDone.availableMissionIds,
	cashDelta = afterGame.cash - beforeGame.cash,
	repDelta = afterGame.reputation - beforeGame.reputation,
})
