--!strict
-- tools/beban/s3_video1_setup.luau
-- Setup Server untuk Video 1 studio-3 (Transaksi penuh FP dari PC OFF -> Boot -> Login Captcha ->
-- Inquiry Manual -> BAYAR -> LaciTunai -> Printer Power ON -> Cetak & Serahkan) + Guardrail + Fuzz 27/27 remote.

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
assert(player, "[s3_video1_setup] Tidak ada Player aktif!")
if not player.Character then
	player.CharacterAdded:Wait()
end

local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
local ppobBridge = ServerScriptService:WaitForChild("_StudioPPOBServerBridge", 8) :: BindableFunction
assert(bridge and bridge:IsA("BindableFunction"), "[s3_video1_setup] _StudioTestBridge hilang")
assert(ppobBridge and ppobBridge:IsA("BindableFunction"), "[s3_video1_setup] _StudioPPOBServerBridge hilang")

local issues: { string } = {}
local function check(cond: boolean, msg: string)
	if not cond then
		table.insert(issues, msg)
	end
end

-- 1. Guardrail keras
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
	check(remotesFolder ~= nil and remotesFolder:FindFirstChild(nm) ~= nil, "Missing C2S: " .. nm)
end
for _, nm in pairs(RemotesContract.ServerToClient) do
	s2cCount += 1
	check(remotesFolder ~= nil and remotesFolder:FindFirstChild(nm) ~= nil, "Missing S2C: " .. nm)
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
check(monetCount == 10, "MonetizationConfig count ~= 10")

-- 2. Adversarial Security Fuzzing 27/27 ClientToServer remotes (termasuk cek depositBalance/kasSetor/hasPhoneWA)
local okFuzz, fuzzRep = bridge:Invoke("fuzzAll18Remotes", player)
check(okFuzz == true and typeof(fuzzRep) == "table" and fuzzRep.passed == true, "fuzzAll18Remotes gagal: " .. HttpService:JSONEncode(fuzzRep))
if typeof(fuzzRep) == "table" then
	check(fuzzRep.remotesTested == c2sCount, string.format("remotesTested=%s vs c2sCount=%d", tostring(fuzzRep.remotesTested), c2sCount))
end

-- 3. Reset bersih Plot_1 + PC OFF + Printer OFF + Saldo Deposit 250rb + pc_level 2 (boot ~2.4s jelas di video)
bridge:Invoke("resetM4StateForQA", player, {
	loketName = "Loket Mandiri Jaya",
	cash = 100000,
	reputation = 20,
	tutorialsCompleted = 6,
	pauseSpawnSec = 240,
})
if (player:GetAttribute("OpeningStep") or 0) ~= 0 then
	bridge:Invoke("reassignPlot", player, 2)
	bridge:Invoke("reassignPlot", player, 1)
end
bridge:Invoke("setUpgrade", player, "pc_level", 2)
bridge:Invoke("setUpgrade", player, "printer_level", 2)
bridge:Invoke("clearActiveEvent", player)
bridge:Invoke("setClockTime", player, 9.5, 2)
bridge:Invoke("setDrawerStock", player, {
	["1000"] = 15,
	["2000"] = 15,
	["5000"] = 15,
	["10000"] = 15,
	["20000"] = 12,
	["50000"] = 5,
	["100000"] = 3,
})
bridge:Invoke("clearCustomers", player, 240)

ppobBridge:Invoke("setOverrides", {
	bootDurationSec = 1.8,
	payDurationSec = 1.0,
})
ppobBridge:Invoke("setDeposit", 250000)
ppobBridge:Invoke("setKasSetor", 120000)
ppobBridge:Invoke("resetNewDay")

local okCust, custPayload = bridge:Invoke("spawnTestCustomer", player, {
	archetypeId = "ibu_token",
	serviceId = "token_listrik",
	billCount = 1,
	unitAmount = 20000,
	paidAmount = 50000,
	counterIndex = 1,
	immediate = true,
	replaceCounter = true,
	pauseAutoSpawnSec = 240,
	overchangeTrait = "jujur",
	underchangeTrait = "santai",
})
check(okCust == true and typeof(custPayload) == "table", "spawnTestCustomer gagal: " .. tostring(custPayload))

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
local _, ppobSt = ppobBridge:Invoke("getState", 1)
return HttpService:JSONEncode({
	ok = #issues == 0,
	issues = issues,
	remotes = { c2s = c2sCount, s2c = s2cCount },
	monetizationItems = monetCount,
	fuzz = fuzzRep,
	ppob = ppobSt,
	customer = custPayload,
	before = {
		cash = st.cash,
		depositBalance = st.depositBalance,
		kasSetor = st.kasSetor,
		reputation = st.reputation,
		drawerStock = st.drawerStock,
	},
})
