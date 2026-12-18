-- tools/cerita_qa/16a_bab2_m2_start_server.luau (Server)
-- Mulai Bab 2 Misi 2.2 (b2_m2_antrean_sore) di Pak Guru SD Negeri 01 -> masuk Step 1 (serve_customers = 2).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players:GetPlayers()[1]
local storyBridge = ServerScriptService:WaitForChild("_StudioStoryServerBridge", 10) :: BindableFunction

local guru = StoryConfig.getNpc("quest_pak_guru")
assert(guru, "missing quest_pak_guru")
pcall(function() pl:RequestStreamAroundAsync(guru.worldPos) end)
task.wait(0.4)
if pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(guru.worldPos + Vector3.new(6.0, 3.2, 0), guru.worldPos + Vector3.new(0, 3.2, 0)))
end
task.wait(0.3)

local _, stStart = storyBridge:Invoke("triggerStoryAction", { action = "interact_npc", arg = "quest_pak_guru" })
return HttpService:JSONEncode({
	m22Started = stStart.activeMissionId == "b2_m2_antrean_sore",
	activeStepIndex = stStart.activeStepIndex,
	chapter = stStart.chapter,
})
