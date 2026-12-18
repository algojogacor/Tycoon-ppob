--!strict
-- tools/beban/beban_teardown.luau
-- Jalankan di konteks Server setelah uji beban 6 plot selesai.
-- Membersihkan seluruh 5 plot sintetis (Plot_2..Plot_6), mematikan event musiman,
-- memulihkan jam pagi cerah (9.5), dan memverifikasi Plot_2..6 100% bersih.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local player = Players:GetPlayers()[1]
assert(player, "[beban_teardown] Tidak ada Player aktif")
local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
assert(bridge and bridge:IsA("BindableFunction"), "[beban_teardown] _StudioTestBridge tidak ditemukan")

local okTear, tearInfo = bridge:Invoke("teardownSyntheticPlots", player)
assert(okTear == true, "[beban_teardown] teardownSyntheticPlots gagal: " .. tostring(tearInfo))

pcall(function()
	bridge:Invoke("holdClockTime", player, false)
end)
bridge:Invoke("clearActiveEvent", player)
bridge:Invoke("setClockTime", player, 9.5, 2)
task.wait(0.4)

local okStatus, status = bridge:Invoke("getSixPlotsStatus", player)
assert(okStatus == true and typeof(status) == "table", "[beban_teardown] getSixPlotsStatus gagal")

local leftovers: { string } = {}
if status.activePlotCount ~= 1 then
	table.insert(leftovers, "activePlotCount=" .. tostring(status.activePlotCount))
end
for idx = 2, 6 do
	local p = status.plots[tostring(idx)]
	if not p or p.ownerUserId ~= 0 or p.isSynthetic == true or p.totalCustomers ~= 0 or p.activeEmployees ~= 0 or p.disruptionCount ~= 0 then
		table.insert(leftovers, string.format("Plot_%d(owner=%s,cust=%s,emp=%s,dis=%s)", idx, tostring(p and p.ownerUserId), tostring(p and p.totalCustomers), tostring(p and p.activeEmployees), tostring(p and p.disruptionCount)))
	end
end

if #leftovers > 0 then
	error("BEBAN_TEARDOWN_FAILED: " .. table.concat(leftovers, "; "))
end

return HttpService:JSONEncode({
	ok = true,
	cleanedCount = if typeof(tearInfo) == "table" then tearInfo.cleanedCount else 0,
	activePlotCount = status.activePlotCount,
	clockTime = Workspace:GetAttribute("KampungClockTime"),
	activeEvent = Workspace:GetAttribute("ActiveSeasonalEvent"),
	leftovers = leftovers,
})
