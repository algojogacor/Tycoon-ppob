-- tools/cerita_qa/08a_move_client_pak_rt.luau (Client)
-- Selaraskan posisi karakter klien ke depan Pak RT (Balai Desa) sebelum trigger finale Misi 1.4
-- agar loop 4 Hz StoryController melihat jarak <= 18 stud dan menjaga kartu dialog finale tetap terbuka.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players.LocalPlayer
local npc = StoryConfig.getNpc("quest_pak_rt")
assert(npc, "quest_pak_rt missing")

if pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(npc.worldPos + Vector3.new(6.0, 3.2, 0), npc.worldPos + Vector3.new(0, 3.2, 0)))
end
task.wait(0.45)

return HttpService:JSONEncode({
	movedTo = "quest_pak_rt",
	pos = if pl.Character then tostring(pl.Character:GetPivot().Position) else "nil",
})
