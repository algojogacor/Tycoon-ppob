-- tools/cerita_qa/12_keepsake_showcase_server.luau (Server)
-- Bersihkan gangguan listrik & antrean sesaat di siang cerah agar foto kenang-kenangan 3D di loket tajam dan tidak tertutup punggung pelanggan.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local pl = Players:GetPlayers()[1]
assert(pl, "Tidak ada player aktif")
local testBridge = ServerScriptService:WaitForChild("_StudioTestBridge", 10) :: BindableFunction

testBridge:Invoke("setClockTime", 10.5)
testBridge:Invoke("clearDisruptions", pl)
testBridge:Invoke("clearCustomers", pl, 12)
task.wait(0.3)

return HttpService:JSONEncode({
	clockSet = 10.5,
	disruptionsCleared = true,
	customersCleared = true,
})
