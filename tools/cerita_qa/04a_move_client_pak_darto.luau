-- tools/cerita_qa/04a_move_client_pak_darto.luau (Client)
-- Selaraskan posisi karakter klien ke depan Dermaga Pak Darto agar kartu dialog Misi 1.2 tetap terbuka.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players.LocalPlayer
local npc = StoryConfig.getNpc("quest_pak_darto")
assert(npc, "quest_pak_darto missing")

if pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(npc.worldPos + Vector3.new(-5.5, 3.2, 1.5), npc.worldPos + Vector3.new(0, 3.2, 0)))
end
task.wait(0.45)

return HttpService:JSONEncode({
	movedTo = "quest_pak_darto",
	pos = if pl.Character then tostring(pl.Character:GetPivot().Position) else "nil",
})
