-- tools/cerita_qa/15a_move_client_mbak_rani.luau (Client)
-- Tutup dialog penutup Bab 1, lalu pindahkan karakter klien ke depan Mbak Rani di Bank Kampung Harapan
-- agar dialog Bab 2 Misi 2.1 (Arsip Mutasi 14 Resi) tetap terbuka stabil saat dipotret (cerita_06).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local storyBridge = pg:WaitForChild("_StudioStoryClientBridge", 10) :: BindableFunction

storyBridge:Invoke("advanceDialogue")
task.wait(0.25)

local rani = StoryConfig.getNpc("quest_mbak_rani")
assert(rani, "missing quest_mbak_rani")
if pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(rani.worldPos + Vector3.new(0, 3.2, -5.8), rani.worldPos + Vector3.new(0, 3.2, 0)))
end
task.wait(0.45)
return HttpService:JSONEncode({ movedClientNearMbakRani = true })
