--!strict
-- tools/beban/d1_new_player_video1_setup.luau
-- Setup Server untuk diegetik-1 (a): Uji Pemain Baru Tanpa Manual (Bu Sari) + Rekam Ulang Video 1
-- (`docs/bukti-lanjutan/ppob-transaksi-penuh-boot-sampai-struk.mp4`).
-- Kondisi: totalCustomersServed == 0, LearnMasteredJson semua false, pc_level == 1 ("NusaPC • Level 1" tanpa detik!),
-- PC OFF, Printer OFF, Saldo Deposit Rp250.000, Bu Sari membawa berkas fisik 3D kertas_rapi di meja Counter_1,
-- dan nominal tagihan pra-inquiry disamarkan (totalBill == 0, paidAmount == 0).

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
assert(player, "[d1_new_player_video1_setup] Tidak ada Player aktif!")
if not player.Character then
	player.CharacterAdded:Wait()
end

local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
local ppobBridge = ServerScriptService:WaitForChild("_StudioPPOBServerBridge", 8) :: BindableFunction
assert(bridge and bridge:IsA("BindableFunction"), "_StudioTestBridge hilang")
assert(ppobBridge and ppobBridge:IsA("BindableFunction"), "_StudioPPOBServerBridge hilang")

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

-- 2. Reset ke kondisi Pemain Baru (totalCustomersServed == 0, semua langkah learning-by-doing belum dikuasai, PC Level 1)
bridge:Invoke("resetM4StateForQA", player, {
	loketName = "Loket Mandiri Jaya",
	cash = 50000,
	reputation = 15,
	tutorialsCompleted = 0,
	totalCustomersServed = 0,
	prologueDone = true,
	resetLearning = true,
	masterAllLearning = false,
	pauseSpawnSec = 300,
})
if (player:GetAttribute("OpeningStep") or 0) ~= 0 then
	bridge:Invoke("reassignPlot", player, 2)
	bridge:Invoke("reassignPlot", player, 1)
end

bridge:Invoke("setUpgrade", player, "pc_level", 1)
bridge:Invoke("setUpgrade", player, "printer_level", 1)
bridge:Invoke("clearActiveEvent", player)
bridge:Invoke("setClockTime", player, 9.25, 2)
bridge:Invoke("setDrawerStock", player, {
	["1000"] = 15,
	["2000"] = 15,
	["5000"] = 15,
	["10000"] = 15,
	["20000"] = 12,
	["50000"] = 5,
	["100000"] = 3,
})
bridge:Invoke("clearCustomers", player, 300)

ppobBridge:Invoke("resetLearning", false)
ppobBridge:Invoke("setOverrides", {
	bootDurationSec = 1.8,
	payDurationSec = 0.9,
})
ppobBridge:Invoke("setDeposit", 250000)
ppobBridge:Invoke("setKasSetor", 0)
ppobBridge:Invoke("resetNewDay")

-- 3. Spawn pelanggan pertama Bu Sari membawa kertas_rapi di meja Counter_1
local okCust, custPayload = bridge:Invoke("spawnTestCustomer", player, {
	archetypeId = "ibu_token",
	displayName = "Bu Sari",
	serviceId = "token_listrik",
	mediaType = "kertas_rapi",
	billCount = 1,
	unitAmount = 20000,
	paidAmount = 50000,
	counterIndex = 1,
	immediate = true,
	replaceCounter = true,
	pauseAutoSpawnSec = 300,
	overchangeTrait = "jujur",
	underchangeTrait = "santai",
})
check(okCust == true and typeof(custPayload) == "table", "spawnTestCustomer Bu Sari gagal: " .. tostring(custPayload))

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
task.wait(0.35)

local st = bridge:Invoke("getState", player)
local _, ppobSt = ppobBridge:Invoke("getState", 1)
local maskedOrd = if typeof(custPayload) == "table" and typeof(custPayload.order) == "table" then custPayload.order else {}
local nominalMasked = (tonumber(maskedOrd.totalBill) == 0) and (tonumber(maskedOrd.paidAmount) == 0)
check(nominalMasked, "Nominal pra-inquiry belum tersamar 0")

return HttpService:JSONEncode({
	ok = #issues == 0,
	issues = issues,
	totalCustomersServed = st.totalCustomersServed,
	openingStep = player:GetAttribute("OpeningStep") or 0,
	learnMasteredJson = player:GetAttribute("LearnMasteredJson"),
	learnForgivenJson = player:GetAttribute("LearnForgivenJson"),
	nominalMaskedBeforeInquiry = nominalMasked,
	ppob = ppobSt,
	customer = custPayload,
	before = {
		cash = st.cash,
		depositBalance = st.depositBalance,
		kasSetor = st.kasSetor,
		reputation = st.reputation,
	},
})
