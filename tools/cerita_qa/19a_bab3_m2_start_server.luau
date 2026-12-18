-- tools/cerita_qa/19a_bab3_m2_start_server.luau (Server)
-- Mulai Bab 3 Misi 3.2 (b3_m2_sidang_warga) di Ustadz Hasyim -> masuk Step 1 (tolak Bang Gertak) diikuti Step 2 (layani 2 warga).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players:GetPlayers()[1]
local storyBridge = ServerScriptService:WaitForChild("_StudioStoryServerBridge", 10) :: BindableFunction

storyBridge:Invoke("clearStoryCustomerCooldown")
local ustadz = StoryConfig.getNpc("quest_ustadz_hasyim")
assert(ustadz, "missing quest_ustadz_hasyim")
pcall(function() pl:RequestStreamAroundAsync(ustadz.worldPos) end)
task.wait(0.35)
if pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(ustadz.worldPos + Vector3.new(6.0, 3.2, 0), ustadz.worldPos + Vector3.new(0, 3.2, 0)))
end
task.wait(0.3)

local _, stStart = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_ustadz_hasyim" })
return HttpService:JSONEncode({
	m32Started = stStart.activeMissionId == "b3_m2_sidang_warga",
	activeStepIndex = stStart.activeStepIndex,
	chapter = stStart.chapter,
})
