-- tools/cerita_qa/03a_move_client_bu_tini.luau (Client)
-- Selaraskan posisi karakter klien ke depan Warung Bu Tini sebelum dialog Misi 1.1.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players.LocalPlayer
local npc = StoryConfig.getNpc("quest_bu_tini")
assert(npc, "quest_bu_tini missing")

if pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(npc.worldPos + Vector3.new(-5.5, 3.2, 4.5), npc.worldPos + Vector3.new(0, 3.2, 0)))
end
task.wait(0.45)

return HttpService:JSONEncode({
	movedTo = "quest_bu_tini",
	pos = if pl.Character then tostring(pl.Character:GetPivot().Position) else "nil",
})
