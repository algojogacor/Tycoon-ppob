-- tools/cerita_qa/03_misi1_stage_bu_tini_server.luau (Server)
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players:GetPlayers()[1]
local storyBridge = ServerScriptService:WaitForChild("_StudioStoryServerBridge", 10) :: BindableFunction
local testBridge = ServerScriptService:WaitForChild("_StudioTestBridge", 10) :: BindableFunction

local npc = StoryConfig.getNpc("quest_bu_tini")
assert(npc, "quest_bu_tini missing")

pcall(function() pl:RequestStreamAroundAsync(npc.worldPos) end)
task.wait(0.5)
local char = pl.Character
if char then
	char:PivotTo(CFrame.lookAt(npc.worldPos + Vector3.new(-5.5, 3.2, 4.5), npc.worldPos + Vector3.new(0, 3.2, 0)))
end
task.wait(0.4)

local beforeGame = testBridge:Invoke("getState", pl)
local _, st = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_bu_tini" })
local afterGame = testBridge:Invoke("getState", pl)

return HttpService:JSONEncode({
	activeMissionId = st.activeMissionId,
	activeStepIndex = st.activeStepIndex,
	cashDelta = afterGame.cash - beforeGame.cash,
	repDelta = afterGame.reputation - beforeGame.reputation,
})
