--!strict
-- tools/beban/beban_baseline_setup.luau
-- Jalankan di konteks Server saat Play mode sebelum beban_client_measure.luau
-- untuk menyiapkan kondisi pembanding 1 plot aktif (Plot_1 saja, pagi cerah 9.5, tanpa hujan/event).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local t0 = os.clock()
local player = Players:GetPlayers()[1]
while not player and os.clock() - t0 < 8 do
	task.wait(0.2)
	player = Players:GetPlayers()[1]
end
assert(player, "[beban_baseline_setup] Tidak ada Player aktif!")
if not player.Character then
	player.CharacterAdded:Wait()
end

local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
assert(bridge and bridge:IsA("BindableFunction"), "[beban_baseline_setup] _StudioTestBridge tidak ditemukan!")

bridge:Invoke("resetM4StateForQA", player, {
	loketName = "Loket Mandiri Jaya",
	cash = 100000,
	reputation = 25,
	tutorialsCompleted = 5,
	pauseSpawnSec = 60,
})
if (player:GetAttribute("OpeningStep") or 0) ~= 0 then
	bridge:Invoke("reassignPlot", player, 2)
	bridge:Invoke("reassignPlot", player, 1)
end
pcall(function()
	bridge:Invoke("holdClockTime", player, false)
end)
bridge:Invoke("clearActiveEvent", player)
bridge:Invoke("setClockTime", player, 9.5, 2)
-- Satu pelanggan di Counter_1 agar Plot_1 hidup realistis sebagai baseline 1-plot
bridge:Invoke("spawnTestCustomer", player, {
	archetypeId = "ibu_token",
	counterIndex = 1,
	immediate = true,
	replaceCounter = true,
	pauseAutoSpawnSec = 60,
})
task.wait(0.5)
pcall(function()
	player:RequestStreamAroundAsync(Vector3.new(-66, 6, 188))
end)

local _, st = bridge:Invoke("getSixPlotsStatus", player)
return HttpService:JSONEncode({
	ok = true,
	mode = "baseline_1plot_pagi",
	clockTime = Workspace:GetAttribute("KampungClockTime"),
	activePlotCount = if typeof(st) == "table" then st.activePlotCount else 0,
	totalCustomersAll = if typeof(st) == "table" then st.totalCustomersAll else 0,
	totalEmployeesAll = if typeof(st) == "table" then st.totalEmployeesAll else 0,
})
