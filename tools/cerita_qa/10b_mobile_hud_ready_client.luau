-- tools/cerita_qa/10b_mobile_hud_ready_client.luau (Client)
-- Pastikan modal/dialog tertutup di layar Galaxy A16 (685x338) dan verifikasi StoryTrackerBtn
-- menampilkan status Akhir Musim 1 / Bersambung ke Bab 4 tanpa tabrakan HUD.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local storyBridge = pg:WaitForChild("_StudioStoryClientBridge", 10) :: BindableFunction

local pre = storyBridge:Invoke("getState")
if pre.cinematicVisible then
	storyBridge:Invoke("skipCinematic")
	task.wait(0.35)
end
if pre.dialogueOpen then
	storyBridge:Invoke("advanceDialogue")
	task.wait(0.35)
end
if pre.journalOpen then
	storyBridge:Invoke("closeJournal")
	task.wait(0.25)
end
task.wait(0.35)

local hud = pg:FindFirstChild("PPOB_MainHUD")
local root = hud and hud:FindFirstChild("HUDRoot")
local tracker = root and root:FindFirstChild("StoryTrackerBtn") :: GuiObject?
local tTag = tracker and tracker:FindFirstChild("StoryTag") :: TextLabel?
local tGoal = tracker and tracker:FindFirstChild("StoryGoal") :: TextLabel?
local post = storyBridge:Invoke("getState")

return HttpService:JSONEncode({
	cinematicVisible = post.cinematicVisible,
	prologueDone = post.storyState.prologueDone,
	season1Complete = post.storyState.season1Complete,
	trackerVisible = tracker ~= nil and tracker.Visible,
	trackerTag = if tTag then tTag.Text else "",
	trackerGoal = if tGoal then tGoal.Text else "",
	blipCount = post.blipCount,
})
