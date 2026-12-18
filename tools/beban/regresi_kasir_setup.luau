--!strict
-- tools/beban/regresi_kasir_setup.luau
-- Jalankan di konteks Server saat Play mode untuk uji regresi alur kasir akhir:
-- 1. Cek guardrail keras (0 stray scripts, StreamingEnabled, MonetizationConfig 10/10 id=0, 23 C2S + 9 S2C remotes).
-- 2. Jalankan fuzzAll18Remotes (mencakup seluruh 23/23 ClientToServer remotes, 0 error & 0 mutasi ilegal).
-- 3. Siapkan Plot_1 deterministik: pelanggan Bu Sari di Counter_1 (token Rp20.000, bayar Rp50.000, kembali Rp30.000),
--    stok laci rapi, dan tempatkan avatar di belakang Counter_1 berdiri (untuk cek berjalan lewat meja tetap bebas).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local t0 = os.clock()
local player = Players:GetPlayers()[1]
while not player and os.clock() - t0 < 8 do
	task.wait(0.2)
	player = Players:GetPlayers()[1]
end
assert(player, "[regresi_kasir_setup] Tidak ada Player aktif!")
if not player.Character then
	player.CharacterAdded:Wait()
end

local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
assert(bridge and bridge:IsA("BindableFunction"), "[regresi_kasir_setup] _StudioTestBridge tidak ditemukan!")

local issues: { string } = {}
local function check(cond: boolean, msg: string)
	if not cond then
		table.insert(issues, msg)
	end
end

-- 1. Guardrail: StreamingEnabled, 0 stray script, RemotesContract, MonetizationConfig 10/10 id==0
check(Workspace.StreamingEnabled == true, "StreamingEnabled ~= true")
local liveChar = player.Character
for _, root in ipairs({ Workspace, ServerStorage, ReplicatedStorage:FindFirstChild("Assets") }) do
	if root then
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("LuaSourceContainer") and (not liveChar or not d:IsDescendantOf(liveChar)) then
				check(false, "Stray script: " .. d:GetFullName())
			end
		end
	end
end

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
local c2sCount, s2cCount = 0, 0
for _, nm in pairs(RemotesContract.ClientToServer) do
	c2sCount += 1
	check(remotesFolder ~= nil and remotesFolder:FindFirstChild(nm) ~= nil, "Missing C2S remote: " .. nm)
end
for _, nm in pairs(RemotesContract.ServerToClient) do
	s2cCount += 1
	check(remotesFolder ~= nil and remotesFolder:FindFirstChild(nm) ~= nil, "Missing S2C remote: " .. nm)
end

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local monetCount = 0
for k, gp in pairs(MonetizationConfig.GamePasses) do
	monetCount += 1
	check(gp.id == 0, "GamePass " .. k .. " id ~= 0")
end
for k, dp in pairs(MonetizationConfig.DeveloperProducts) do
	monetCount += 1
	check(dp.id == 0, "DevProduct " .. k .. " id ~= 0")
end
check(monetCount == 10, "MonetizationConfig count ~= 10: " .. tostring(monetCount))

-- 2. Adversarial Security Fuzzing seluruh 23/23 ClientToServer remotes
local okFuzz, fuzzRep = bridge:Invoke("fuzzAll18Remotes", player)
check(okFuzz == true and typeof(fuzzRep) == "table" and fuzzRep.passed == true, "fuzzAll18Remotes gagal: " .. HttpService:JSONEncode(fuzzRep))
if typeof(fuzzRep) == "table" then
	check(fuzzRep.remotesTested == c2sCount, string.format("remotesTested=%s vs c2sCount=%d", tostring(fuzzRep.remotesTested), c2sCount))
end

-- 3. Reset bersih Plot_1 + keluar mode pembuka + spawn pelanggan deterministik (token 20rb, bayar 50rb, kembali 30rb)
bridge:Invoke("resetM4StateForQA", player, {
	loketName = "Loket Mandiri Jaya",
	cash = 50000,
	reputation = 15,
	tutorialsCompleted = 5,
	pauseSpawnSec = 180,
})
if (player:GetAttribute("OpeningStep") or 0) ~= 0 then
	bridge:Invoke("reassignPlot", player, 2)
	bridge:Invoke("reassignPlot", player, 1)
end
bridge:Invoke("clearActiveEvent", player)
bridge:Invoke("setClockTime", player, 9.5, 2)
bridge:Invoke("setDrawerStock", player, {
	["1000"] = 10,
	["2000"] = 10,
	["5000"] = 10,
	["10000"] = 10,
	["20000"] = 10,
	["50000"] = 4,
	["100000"] = 2,
})
bridge:Invoke("clearCustomers", player, 180)

local okCust, custPayload = bridge:Invoke("spawnTestCustomer", player, {
	archetypeId = "ibu_token",
	serviceId = "token_listrik",
	billCount = 1,
	unitAmount = 20000,
	paidAmount = 50000,
	counterIndex = 1,
	immediate = true,
	replaceCounter = true,
	pauseAutoSpawnSec = 180,
})
check(okCust == true and typeof(custPayload) == "table", "spawnTestCustomer gagal: " .. tostring(custPayload))

-- Posisikan avatar berdiri di belakang meja Counter_1 (tidak duduk) agar tombol Layani muncul & kamera tetap bebas
local plot1 = Workspace:FindFirstChild("Plots") and Workspace.Plots:FindFirstChild("Plot_1")
local c1 = plot1 and plot1:FindFirstChild("Counters") and plot1.Counters:FindFirstChild("Counter_1")
local empSpot = c1 and c1:FindFirstChild("EmployeeSpot") :: BasePart?
local custSpot = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?
if empSpot and custSpot and player.Character then
	local standPos = empSpot.Position + Vector3.new(0, 3.0, 0)
	local lookPos = Vector3.new(custSpot.Position.X, standPos.Y, custSpot.Position.Z)
	player.Character:PivotTo(CFrame.lookAt(standPos, lookPos))
end
pcall(function()
	if empSpot then
		player:RequestStreamAroundAsync(empSpot.Position)
	end
end)
task.wait(0.4)

local st = bridge:Invoke("getState", player)
return HttpService:JSONEncode({
	ok = #issues == 0,
	issues = issues,
	remotes = { c2s = c2sCount, s2c = s2cCount },
	monetizationItems = monetCount,
	fuzz = fuzzRep,
	beforeTx = {
		cash = st.cash,
		reputation = st.reputation,
		drawerStock = st.drawerStock,
		counter1 = st.counterCustomers and st.counterCustomers["1"] or nil,
	},
})
