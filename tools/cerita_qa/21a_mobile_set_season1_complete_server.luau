-- tools/cerita_qa/21a_mobile_set_season1_complete_server.luau (Server)
-- Saat sesi Play baru dimulai pada Device Simulator Galaxy A16 (685x338), set profil pemain ke state
-- pasca-Misi 3.3 (11/11 misi selesai, 6 gelar, 7 kosmetik, OpeningStep = 0) agar HUD pelacak kanan-atas
-- dan 4-tab Catatan Cerita ("Akhir Musim 1 - Bersambung ke Bab 4") teruji utuh pada layar HP.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local pl = Players:GetPlayers()[1]
assert(pl, "Tidak ada player aktif")

local storyBridge = ServerScriptService:WaitForChild("_StudioStoryServerBridge", 10) :: BindableFunction
local testBridge = ServerScriptService:WaitForChild("_StudioTestBridge", 10) :: BindableFunction

testBridge:Invoke("holdClockTime", 10.0)
testBridge:Invoke("setTutorialsCompleted", pl, 5)
pl:SetAttribute("OpeningStep", 0)
pl:SetAttribute("OpeningHint", nil)
pl:SetAttribute("OpeningTarget", nil)
local ok, st = storyBridge:Invoke("completeSeason1ForTest")

return HttpService:JSONEncode({
	ok = ok,
	openingStep = pl:GetAttribute("OpeningStep"),
	chapter = st and st.chapter,
	season1Complete = st and st.season1Complete,
})
