-- tools/cerita_qa/18a_move_client_ustadz_hasyim.luau (Client)
-- Tutup dialog sebelumnya, lalu pindahkan karakter klien ke depan Ustadz Hasyim di Musholla Agung Al-Ikhlas
-- agar dialog bukti nama baik Paman Hendra pada Misi 3.1 tetap terbuka saat dipotret (cerita_07).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local storyBridge = pg:WaitForChild("_StudioStoryClientBridge", 10) :: BindableFunction

storyBridge:Invoke("advanceDialogue")
task.wait(0.25)

local ustadz = StoryConfig.getNpc("quest_ustadz_hasyim")
assert(ustadz, "missing quest_ustadz_hasyim")
if pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(ustadz.worldPos + Vector3.new(6.0, 3.2, 0), ustadz.worldPos + Vector3.new(0, 3.2, 0)))
end
task.wait(0.45)
return HttpService:JSONEncode({ movedClientNearUstadzHasyim = true })
