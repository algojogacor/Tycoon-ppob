--!strict
-- tools/beban/beban_6plot_server_probe.luau
-- Jalankan di konteks Server saat 6 plot aktif (setelah beban_6plot_setup.luau).
-- Mengukur Heartbeat server (Hz, P50/P95/P99/max ms), throughput transaksi lintas 6 plot,
-- memori Lua server (gcinfo), dan jumlah instance server TANPA scan berat di dalam jendela sampel.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local player = Players:GetPlayers()[1]
assert(player, "[beban_6plot_server_probe] Tidak ada Player aktif")
local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
assert(bridge and bridge:IsA("BindableFunction"), "[beban_6plot_server_probe] _StudioTestBridge tidak ditemukan")

local _, before6 = bridge:Invoke("getSixPlotsStatus", player)
local preEarn: { [string]: number } = {}
if typeof(before6) == "table" and typeof(before6.plots) == "table" then
	for k, pInfo in pairs(before6.plots) do
		preEarn[k] = (pInfo.lifetimeCommission or 0) + (pInfo.trayCash or 0)
	end
end

local heapBeforeMb = gcinfo() / 1024
task.wait(1.0) -- pemanasan singkat

local hbMs: { number } = {}
local sampleSec = 10.0
local tStart = os.clock()
repeat
	local dt = RunService.Heartbeat:Wait()
	table.insert(hbMs, dt * 1000)
until os.clock() - tStart >= sampleSec
local elapsed = os.clock() - tStart
local heapAfterMb = gcinfo() / 1024

local function summarize(arr: { number })
	local copy = table.clone(arr)
	table.sort(copy)
	local n = #copy
	local function pct(f: number): number
		if n == 0 then return 0 end
		return math.round(copy[math.max(1, math.ceil(f * n))] * 100) / 100
	end
	local sum = 0
	for _, v in ipairs(copy) do sum += v end
	return {
		n = n,
		avg = if n > 0 then math.round((sum / n) * 100) / 100 else 0,
		median = pct(0.5),
		p95 = pct(0.95),
		p99 = pct(0.99),
		max = pct(1.0),
	}
end

-- Baca status & instance HANYA setelah jendela sampel selesai agar tidak mengotori P95/P99
local _, after6 = bridge:Invoke("getSixPlotsStatus", player)
local plotsWithTxDelta = 0
local totalEarnDelta = 0
if typeof(after6) == "table" and typeof(after6.plots) == "table" then
	for k, pInfo in pairs(after6.plots) do
		local nowEarn = (pInfo.lifetimeCommission or 0) + (pInfo.trayCash or 0)
		local delta = nowEarn - (preEarn[k] or 0)
		if delta > 0 then
			plotsWithTxDelta += 1
			totalEarnDelta += delta
		end
	end
end

local totalInst = 0
local baseParts = 0
local humanoids = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	totalInst += 1
	if d:IsA("BasePart") then
		baseParts += 1
	elseif d:IsA("Humanoid") then
		humanoids += 1
	end
end

local okMem, totalMemMb = pcall(function()
	return Stats:GetTotalMemoryUsageMb()
end)

return HttpService:JSONEncode({
	context = "Server",
	seconds = math.round(elapsed * 100) / 100,
	heartbeatHz = math.round((#hbMs / elapsed) * 100) / 100,
	heartbeatMs = summarize(hbMs),
	activePlotCount = if typeof(after6) == "table" then after6.activePlotCount else 0,
	totalCustomersAll = if typeof(after6) == "table" then after6.totalCustomersAll else 0,
	totalEmployeesAll = if typeof(after6) == "table" then after6.totalEmployeesAll else 0,
	plotsWithCompletedTx = plotsWithTxDelta,
	totalEarnDeltaRp = totalEarnDelta,
	serverLuaHeapBeforeMb = math.round(heapBeforeMb * 100) / 100,
	serverLuaHeapAfterMb = math.round(heapAfterMb * 100) / 100,
	studioProcessTotalMemMb = if okMem then math.round((totalMemMb :: number) * 100) / 100 else -1,
	workspaceDescendants = totalInst,
	workspaceBaseParts = baseParts,
	workspaceHumanoids = humanoids,
	streamingEnabled = Workspace.StreamingEnabled,
	clockTime = Workspace:GetAttribute("KampungClockTime"),
	note = "Studio Solo menjalankan Server+Client+Editor dalam 1 proses PC; tick server Studio ~20 Hz (bukan 60 Hz server live) dan Plot_2..6 adalah pemilik sintetis.",
})
