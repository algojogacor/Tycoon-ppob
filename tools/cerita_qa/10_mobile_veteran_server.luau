-- tools/cerita_qa/10_mobile_veteran_server.luau (Server)
-- Mengubah pemain aktif di Studio menjadi profil pemain lama (veteran, sudah lewati pembuka)
-- untuk menguji alur veteran di Galaxy A16 (685x338): Prolog selesai, OpeningStep == 0,
-- StoryTrackerBtn langsung aktif tanpa tabrakan HUD, dan Catatan Cerita tampil bersih.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local pl = Players:GetPlayers()[1]
assert(pl, "Tidak ada player aktif")

local storyBridge = ServerScriptService:WaitForChild("_StudioStoryServerBridge", 10) :: BindableFunction
local testBridge = ServerScriptService:WaitForChild("_StudioTestBridge", 10) :: BindableFunction

testBridge:Invoke("setTutorialsCompleted", pl, 5)
pl:SetAttribute("OpeningStep", 0)
pl:SetAttribute("OpeningHint", nil)
pl:SetAttribute("OpeningTarget", nil)
local ok, st = storyBridge:Invoke("resetForTest", true)
return HttpService:JSONEncode({
	ok = ok,
	openingStep = pl:GetAttribute("OpeningStep"),
	introSeen = st and st.introSeen,
	prologueDone = st and st.prologueDone,
	availableCount = if st and st.availableMissionIds then #st.availableMissionIds else 0,
})
