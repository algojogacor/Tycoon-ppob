-- tools/cerita_qa/11_mobile_open_journal_client.luau (Client)
-- Pastikan prolog sinematik tidak aktif pada profil veteran, lalu buka Catatan Cerita (tab Bab 1).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local storyBridge = pg:WaitForChild("_StudioStoryClientBridge", 10) :: BindableFunction

local pre = storyBridge:Invoke("getState")
if pre.cinematicVisible then
	storyBridge:Invoke("skipCinematic")
	task.wait(0.4)
end

local opened = storyBridge:Invoke("openJournal", "bab1")
task.wait(0.35)
local post = storyBridge:Invoke("getState")
return HttpService:JSONEncode({
	opened = opened == true,
	journalOpen = post.journalOpen == true,
	prologueDone = post.storyState.prologueDone == true,
	blipCount = post.blipCount,
})
