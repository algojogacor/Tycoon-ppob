-- tools/cerita_qa/21_mobile_open_cliffhanger_journal_client.luau (Client)
-- Pada ukuran layar Galaxy A16 (685x338), buka Catatan Cerita langsung pada tab "bab3" untuk memotret
-- 4 tab playable (Bab 1, Bab 2, Bab 3, Kenangan) serta status "Akhir Musim 1 - Bersambung ke Bab 4" (bukan "Tamat").

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local storyBridge = pg:WaitForChild("_StudioStoryClientBridge", 10) :: BindableFunction

local pre = storyBridge:Invoke("getState")
if pre.cinematicVisible then
	storyBridge:Invoke("skipCinematic")
	task.wait(0.3)
end
if pre.dialogueOpen then
	storyBridge:Invoke("advanceDialogue")
	task.wait(0.3)
end

local opened = storyBridge:Invoke("openJournal", "bab3")
task.wait(0.35)

local hud = pg:WaitForChild("PPOB_MainHUD")
local root = hud:WaitForChild("HUDRoot")
local modal = root:FindFirstChild("StoryJournalModal")
local summaryText = ""
local hasAbsoluteTamat = false
if modal then
	for _, d in ipairs(modal:GetDescendants()) do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
			if d.Name == "Title" and d.Parent and string.find(d.Parent.Name, "ChapterSummary") then
				summaryText = d.Text
			end
			if string.find(string.upper(d.Text), "TAMAT") ~= nil then
				hasAbsoluteTamat = true
			end
		end
	end
end

local post = storyBridge:Invoke("getState")
return HttpService:JSONEncode({
	opened = opened == true,
	journalOpen = post.journalOpen == true,
	season1Complete = post.storyState.season1Complete == true,
	summaryText = summaryText,
	hasAbsoluteTamat = hasAbsoluteTamat,
})
