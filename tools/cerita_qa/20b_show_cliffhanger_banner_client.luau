-- tools/cerita_qa/20b_show_cliffhanger_banner_client.luau (Client)
-- Selesaikan dialog penutup Pak RT agar stempel emas non-blocking "AKHIR MUSIM 1 • BERSAMBUNG KE BAB 4"
-- serta pill pelacak "AKHIR MUSIM 1 / Bersambung ke Bab 4" tampil serentak di atas Balai Desa untuk cerita_08.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local storyBridge = pg:WaitForChild("_StudioStoryClientBridge", 10) :: BindableFunction

storyBridge:Invoke("advanceDialogue")
task.wait(0.45)

local hud = pg:WaitForChild("PPOB_MainHUD")
local root = hud:WaitForChild("HUDRoot")
local banner = root:FindFirstChild("StoryMissionBanner") :: Frame?
local bTitle = banner and banner:FindFirstChild("BannerTitle") :: TextLabel?
local tracker = root:FindFirstChild("StoryTrackerBtn") :: GuiObject?
local tTag = tracker and tracker:FindFirstChild("StoryTag") :: TextLabel?
local tGoal = tracker and tracker:FindFirstChild("StoryGoal") :: TextLabel?

return HttpService:JSONEncode({
	bannerVisible = banner ~= nil and banner.Visible,
	bannerTitle = if bTitle then bTitle.Text else "",
	trackerVisible = tracker ~= nil and tracker.Visible,
	trackerTag = if tTag then tTag.Text else "",
	trackerGoal = if tGoal then tGoal.Text else "",
})
