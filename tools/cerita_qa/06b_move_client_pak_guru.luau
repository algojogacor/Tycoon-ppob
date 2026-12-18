-- tools/cerita_qa/06b_move_client_pak_guru.luau (Client)
-- Selaraskan posisi karakter klien ke depan Pak Guru (SD Negeri 01) agar kartu dialog Misi 1.3 tetap terbuka.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players.LocalPlayer
local npc = StoryConfig.getNpc("quest_pak_guru")
assert(npc, "quest_pak_guru missing")

if pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(npc.worldPos + Vector3.new(6.0, 3.2, 0), npc.worldPos + Vector3.new(0, 3.2, 0)))
end
task.wait(0.45)

return HttpService:JSONEncode({
	movedTo = "quest_pak_guru",
	pos = if pl.Character then tostring(pl.Character:GetPivot().Position) else "nil",
})
