--!strict
-- tools/m2_qa/m2_server_verify.luau
-- Milestone 2 Automated Server-Side Playtest Verification (jalankan di Studio Server context saat Play mode):
-- 1. Mengaudit kontrak dunia Stage 0 + M2 (0 stray script, 4 ExchangePoints, 6 QuestNPCs, 6 Plots Persistent,
--    seluruh ReplicatedStorage.Assets termasuk kucing_tidur/qris_standee/kasir_npc_default, 14 SoundBank roles, 19 Remotes).
-- 2. Menguji _StudioTestBridge: getPlot, reassignPlot (Plot_1 -> Plot_4 -> Plot_1), getState.
-- 3. Menguji WorldCycleService (ClockTime malam 19.5 -> lampu kampung menyala + surge Jumat/BPJS; pagi 9.5 -> lampu padam + surge Senin/Token).
-- 4. Menguji RestMode (BUKA <-> ISTIRAHAT) beserta atribut 3D StatusPlaque.
-- 5. Menguji ke-4 gangguan fisik di sisi Server (PC_STALLED, PRINTER_JAMMED + 3D KucingTidurDisruption, ROUTER_DOWN + RouterPrompt, MCB_JEGLEK + MCBPrompt) + clearDisruptions.
-- 6. Menyiapkan state awal bersih & deterministik di Plot_1 untuk dieksekusi oleh m2_client_verify.luau.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local issues: { string } = {}
local function check(cond: boolean, msg: string)
	if not cond then
		table.insert(issues, "FAIL: " .. msg)
	end
end

-- Tunggu hingga 8 detik untuk pemain solo Playtest + Character + _StudioTestBridge
local tStart = os.clock()
local player = Players:GetPlayers()[1]
while not player and os.clock() - tStart < 8 do
	task.wait(0.2)
	player = Players:GetPlayers()[1]
end
assert(player, "[m2_server_verify] Tidak ada Player aktif di Play mode!")
if not player.Character then
	player.CharacterAdded:Wait()
end

local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8)
assert(bridge and bridge:IsA("BindableFunction"), "[m2_server_verify] ServerScriptService._StudioTestBridge tidak ditemukan!")
local qaRemote = ReplicatedStorage:WaitForChild("_StudioQARemote", 5)
check(qaRemote ~= nil and qaRemote:IsA("RemoteFunction"), "ReplicatedStorage._StudioQARemote missing in Studio")
task.wait(0.8)

-- 1) Audit 0 stray script di Workspace, ServerStorage, ReplicatedStorage.Assets (kecuali karakter pemain aktif)
local liveChars: { [Model]: boolean } = {}
for _, pl in ipairs(Players:GetPlayers()) do
	if pl.Character then
		liveChars[pl.Character] = true
	end
end
local function isInsideLiveChar(inst: Instance): boolean
	for ch in pairs(liveChars) do
		if inst:IsDescendantOf(ch) then
			return true
		end
	end
	return false
end

local assets = ReplicatedStorage:FindFirstChild("Assets")
for _, root in ipairs({ Workspace, ServerStorage, assets }) do
	if root then
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("LuaSourceContainer") and not isInsideLiveChar(d) then
				check(false, "Stray script: " .. d:GetFullName())
			end
		end
	end
end

-- 2) Audit RemotesContract lengkap (seluruh ClientToServer + ServerToClient di ReplicatedStorage.Remotes)
local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
check(remotesFolder ~= nil, "ReplicatedStorage.Remotes missing")
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local expectedRemotes: { string } = {}
for _, rName in pairs(RemotesContract.ClientToServer) do
	table.insert(expectedRemotes, rName)
end
for _, rName in pairs(RemotesContract.ServerToClient) do
	table.insert(expectedRemotes, rName)
end
local remoteCount = 0
if remotesFolder then
	for _, rName in ipairs(expectedRemotes) do
		local r = remotesFolder:FindFirstChild(rName)
		if r and r:IsA("RemoteEvent") then
			remoteCount += 1
		else
			check(false, "Missing RemoteEvent: " .. rName)
		end
	end
end

-- 3) Audit 4 ExchangePoints, 6 QuestNPCs, 6 Plots, Assets, & 14 SoundBank roles
local mapFolder = Workspace:FindFirstChild("Map")
local exFolder = mapFolder and mapFolder:FindFirstChild("ExchangePoints")
check(exFolder ~= nil, "Workspace.Map.ExchangePoints missing")
for _, exId in ipairs({ "tukang_parkir", "minimarket_lokal", "spbu_umum", "pos_bank_lokal" }) do
	local m = exFolder and exFolder:FindFirstChild(exId)
	check(m ~= nil, "Missing ExchangePoint: " .. exId)
	if m then
		check(m:FindFirstChild("NPCAnchor") ~= nil, exId .. " missing NPCAnchor")
		local pp = m:FindFirstChild("PromptPart")
		local pr = pp and pp:FindFirstChild("ExchangePrompt")
		check(pr ~= nil and pr:IsA("ProximityPrompt") and pr.ClickablePrompt == false, exId .. " invalid ExchangePrompt")
		check(m:FindFirstChild("HumanoidRootPart", true) ~= nil, exId .. " missing R15 attendant")
	end
end

local plotsFolder = Workspace:FindFirstChild("Plots")
check(plotsFolder ~= nil, "Workspace.Plots missing")
for i = 1, 6 do
	local p = plotsFolder and plotsFolder:FindFirstChild("Plot_" .. i)
	check(
		p ~= nil and p:IsA("Model") and p.ModelStreamingMode == Enum.ModelStreamingMode.Persistent,
		"Plot_" .. i .. " missing or not Persistent"
	)
	if p then
		local sn = p:FindFirstChild("SeatNodes")
		for s = 1, 8 do
			check(
				sn ~= nil and sn:FindFirstChild(string.format("SeatNode_%02d", s)) ~= nil,
				string.format("Plot_%d missing SeatNode_%02d", i, s)
			)
		end
		check(p:FindFirstChild("RouterAnchor") ~= nil, "Plot_" .. i .. " missing RouterAnchor")
		check(p:FindFirstChild("MCBAnchor") ~= nil, "Plot_" .. i .. " missing MCBAnchor")
		check(p:FindFirstChild("StatusSignAnchor") ~= nil, "Plot_" .. i .. " missing StatusSignAnchor")
	end
end

check(assets ~= nil, "ReplicatedStorage.Assets missing")
if assets then
	local expectedAssets = {
		Computers = { "pc_1", "pc_2", "pc_3", "pc_4", "pc_5" },
		Printers = { "printer_1", "printer_2", "printer_3", "printer_4", "printer_5" },
		Signs = { "sign_0", "sign_1", "sign_2", "sign_3", "sign_4" },
		Seating = { "seating_1", "seating_2", "seating_3" },
		AC = { "ac_1", "ac_2", "ac_3" },
		Misc = { "qris_standee", "cash_stack_small", "cash_stack_big", "router_box", "kucing_tidur", "receipt_paper" },
		Customers = {
			"ibu_token", "bapak_tagihan", "bocil_topup", "karyawan_qris", "nenek_santai",
			"vip_juragan", "penipu_kasbon", "mahasiswa_skripsi", "pedagang_pasar",
		},
		Employees = { "kasir_npc_default" },
	}
	for cat, names in pairs(expectedAssets) do
		local f = assets:FindFirstChild(cat)
		check(f ~= nil, "Assets missing category: " .. cat)
		if f then
			for _, nm in ipairs(names) do
				local m = f:FindFirstChild(nm)
				check(m ~= nil, "Assets." .. cat .. " missing " .. nm)
				if m and cat == "Printers" then
					check(m:FindFirstChild("PaperExit", true) ~= nil, "Printer " .. nm .. " missing PaperExit")
				elseif m and (cat == "Customers" or cat == "Employees") then
					check(m:FindFirstChild("HumanoidRootPart") ~= nil, cat .. "." .. nm .. " not R15")
				end
			end
		end
	end
end

local sbMod = ReplicatedStorage:FindFirstChild("Shared")
	and ReplicatedStorage.Shared:FindFirstChild("Config")
	and ReplicatedStorage.Shared.Config:FindFirstChild("SoundBank")
check(sbMod ~= nil and sbMod:IsA("ModuleScript"), "SoundBank ModuleScript missing")
local sbCount = 0
if sbMod and sbMod:IsA("ModuleScript") then
	local okSb, bank = pcall(require, sbMod)
	check(okSb and typeof(bank) == "table", "SoundBank require failed")
	if okSb and typeof(bank) == "table" then
		for k, v in pairs(bank) do
			sbCount += 1
			check(
				typeof(v.id) == "string" and v.id ~= "rbxassetid://0" and string.sub(v.id, 1, 13) == "rbxassetid://",
				"SoundBank invalid id for " .. tostring(k)
			)
		end
		check(sbCount == 14, "SoundBank role count ~= 14: " .. tostring(sbCount))
	end
end

-- 4) Uji _StudioTestBridge: getPlot & reassignPlot (Plot_1 -> Plot_4 -> Plot_1)
local initPlot = bridge:Invoke("getPlot", player)
check(initPlot == 1, "Expected initial plot == 1, got " .. tostring(initPlot))

local okP4, msgP4 = bridge:Invoke("reassignPlot", player, 4)
check(okP4 == true, "reassignPlot(4) failed: " .. tostring(msgP4))
local p4Model = plotsFolder and plotsFolder:FindFirstChild("Plot_4")
check(p4Model ~= nil and p4Model:GetAttribute("OwnerUserId") == player.UserId, "Plot_4 OwnerUserId mismatch after reassign")
if p4Model then
	local p4c1 = p4Model:FindFirstChild("Counters") and p4Model.Counters:FindFirstChild("Counter_1")
	check(p4c1 ~= nil and p4c1.PCAnchor:FindFirstChild("ActivePC") ~= nil, "Plot_4 Counter_1 ActivePC missing")
	check(p4c1 ~= nil and p4c1.PrinterAnchor:FindFirstChild("ActivePrinter") ~= nil, "Plot_4 Counter_1 ActivePrinter missing")
end

local okP1, msgP1 = bridge:Invoke("reassignPlot", player, 1)
check(okP1 == true, "reassignPlot(1) failed: " .. tostring(msgP1))
local plot1 = plotsFolder and plotsFolder:FindFirstChild("Plot_1") :: Model
check(plot1 ~= nil and plot1:GetAttribute("OwnerUserId") == player.UserId, "Plot_1 OwnerUserId mismatch after restore")

-- 5) Uji (f) WorldCycleService: ClockTime malam (19.5, Jumat=5) & pagi (9.5, Senin=1)
local okNight, metaNight = bridge:Invoke("setClockTime", 19.5, 5)
check(okNight == true, "setClockTime(19.5, 5) failed")
check(math.abs(Lighting.ClockTime - 19.5) < 0.25, "Lighting.ClockTime ~= 19.5: " .. tostring(Lighting.ClockTime))
check(Workspace:GetAttribute("KampungIsNight") == true, "KampungIsNight should be true at 19.5")
check(
	typeof(metaNight) == "table" and metaNight.surgeInfo and metaNight.surgeInfo.dayName == "Jumat",
	"Expected Jumat surgeInfo at dayIndex=5"
)

local enabledMapLightsNight = 0
if mapFolder then
	for _, d in ipairs(mapFolder:GetDescendants()) do
		if d:IsA("Light") and d.Enabled then
			enabledMapLightsNight += 1
		end
	end
end
check(enabledMapLightsNight >= 8, "Expected kampung street/yard lights ON at night, count=" .. tostring(enabledMapLightsNight))

local okMorning, metaMorning = bridge:Invoke("setClockTime", 9.5, 1)
check(okMorning == true, "setClockTime(9.5, 1) failed")
check(math.abs(Lighting.ClockTime - 9.5) < 0.25, "Lighting.ClockTime ~= 9.5: " .. tostring(Lighting.ClockTime))
check(Workspace:GetAttribute("KampungIsNight") == false, "KampungIsNight should be false at 9.5")
check(
	typeof(metaMorning) == "table" and metaMorning.surgeInfo and metaMorning.surgeInfo.dayName == "Senin",
	"Expected Senin surgeInfo at dayIndex=1"
)

-- 6) Uji RestMode (BUKA <-> ISTIRAHAT) & 3D StatusPlaque
local okRestOn, isRestOn = bridge:Invoke("setRestMode", player, true)
check(okRestOn == true and isRestOn == true, "setRestMode(true) failed")
check(plot1:GetAttribute("RestMode") == true, "Plot_1 RestMode attr ~= true")
local statusPlaque = plot1:FindFirstChild("StatusSignAnchor")
	and plot1.StatusSignAnchor:FindFirstChild("Stage0_StatusSignVisual")
	and plot1.StatusSignAnchor.Stage0_StatusSignVisual:FindFirstChild("StatusPlaque")
if statusPlaque then
	check(statusPlaque:GetAttribute("StatusMode") == "ISTIRAHAT", "StatusPlaque StatusMode ~= ISTIRAHAT")
end

local okRestOff, isRestOff = bridge:Invoke("setRestMode", player, false)
check(okRestOff == true and isRestOff == false, "setRestMode(false) failed")
check(plot1:GetAttribute("RestMode") == false, "Plot_1 RestMode attr ~= false")
if statusPlaque then
	check(statusPlaque:GetAttribute("StatusMode") == "BUKA", "StatusPlaque StatusMode ~= BUKA")
end

-- 7) Uji (d) 4 Gangguan Fisik di Server (PC_STALLED, PRINTER_JAMMED + kucing_tidur, ROUTER_DOWN, MCB_JEGLEK)
bridge:Invoke("setTutorialsCompleted", player, 3)
bridge:Invoke("clearDisruptions", player)

local c1 = plot1:FindFirstChild("Counters") and plot1.Counters:FindFirstChild("Counter_1")
local pcAnchor = c1 and c1:FindFirstChild("PCAnchor")
local printerAnchor = c1 and c1:FindFirstChild("PrinterAnchor")
local routerAnchor = plot1:FindFirstChild("RouterAnchor")
local mcbAnchor = plot1:FindFirstChild("MCBAnchor")

local okPcDis = bridge:Invoke("triggerDisruption", player, "PC_STALLED", 1)
local activePc = pcAnchor and pcAnchor:FindFirstChild("ActivePC")
check(okPcDis == true and activePc ~= nil and activePc:GetAttribute("PCStalled") == true, "PC_STALLED server visual failed")

local okPrDis, disMapAfterPr = bridge:Invoke("triggerDisruption", player, "PRINTER_JAMMED", 1)
local catModel = printerAnchor and printerAnchor:FindFirstChild("KucingTidurDisruption")
local activePrinter = printerAnchor and printerAnchor:FindFirstChild("ActivePrinter")
check(okPrDis == true and catModel ~= nil, "PRINTER_JAMMED KucingTidurDisruption 3D cameo missing")
check(activePrinter ~= nil and activePrinter:GetAttribute("PrinterStatus") == "jammed", "ActivePrinter status ~= jammed")
check(
	typeof(disMapAfterPr) == "table"
		and disMapAfterPr.PRINTER_JAMMED ~= nil
		and disMapAfterPr.PRINTER_JAMMED.hasCatCameo == true,
	"PRINTER_JAMMED metadata hasCatCameo ~= true"
)

local okRtDis = bridge:Invoke("triggerDisruption", player, "ROUTER_DOWN", 1)
local routerPrompt = routerAnchor and routerAnchor:FindFirstChild("RouterPrompt") :: ProximityPrompt?
check(
	okRtDis == true and plot1:GetAttribute("RouterDown") == true and routerPrompt ~= nil and routerPrompt.Enabled == true,
	"ROUTER_DOWN server visual/prompt failed"
)

local okMcbDis = bridge:Invoke("triggerDisruption", player, "MCB_JEGLEK", 1)
local mcbPrompt = mcbAnchor and mcbAnchor:FindFirstChild("MCBPrompt") :: ProximityPrompt?
check(
	okMcbDis == true and plot1:GetAttribute("MCBTripped") == true and mcbPrompt ~= nil and mcbPrompt.Enabled == true,
	"MCB_JEGLEK server visual/prompt failed"
)

local okClearDis = bridge:Invoke("clearDisruptions", player)
check(okClearDis == true, "clearDisruptions failed")
check(printerAnchor and printerAnchor:FindFirstChild("KucingTidurDisruption") == nil, "KucingTidurDisruption not cleaned up")
check(plot1:GetAttribute("RouterDown") == false, "RouterDown not cleared")
check(plot1:GetAttribute("MCBTripped") == false, "MCBTripped not cleared")
check(mcbPrompt ~= nil and mcbPrompt.Enabled == false, "MCBPrompt still enabled after clear")
check(routerPrompt ~= nil and routerPrompt.Enabled == false, "RouterPrompt still enabled after clear")

-- 8) Siapkan baseline state bersih di Plot_1 untuk m2_client_verify.luau
local starterUpgrades: { { any } } = {
	{ "hire_kasir", 0 },
	{ "counter_unlock", 1 },
	{ "plot_expand", 0 },
	{ "sign_level", 0 },
	{ "pc_level", 1 },
	{ "printer_level", 1 },
	{ "ac_level", 0 },
	{ "seating_level", 0 },
	{ "drawer_level", 1 },
	{ "qris_unlock", 0 },
	{ "router_backup", 0 },
	{ "stabilizer_listrik", 0 },
}
for _, pair in ipairs(starterUpgrades) do
	local okU, resU = bridge:Invoke("setUpgrade", player, pair[1], pair[2])
	check(okU == true, "Baseline setUpgrade(" .. tostring(pair[1]) .. ") failed: " .. tostring(resU))
end

bridge:Invoke("setCash", player, 15000000)
bridge:Invoke("setRep", player, 30)
bridge:Invoke("setTutorialsCompleted", player, 3)
bridge:Invoke("setDrawerStock", player, {
	["1000"] = 15,
	["2000"] = 10,
	["5000"] = 8,
	["10000"] = 5,
	["20000"] = 2,
	["50000"] = 0,
	["100000"] = 0,
})
bridge:Invoke("clearCustomers", player, 90)

-- Tempatkan karakter di belakang Counter_1.EmployeeSpot menghadap CustomerSpot
if c1 and player.Character then
	local empSpot = c1:FindFirstChild("EmployeeSpot") :: BasePart?
	local custSpot = c1:FindFirstChild("CustomerSpot") :: BasePart?
	if empSpot and custSpot then
		local standPos = empSpot.Position + Vector3.new(0, 3.0, 0)
		local lookPos = Vector3.new(custSpot.Position.X, standPos.Y, custSpot.Position.Z)
		player.Character:PivotTo(CFrame.lookAt(standPos, lookPos))
	end
end

local st = bridge:Invoke("getState", player)
check(typeof(st) == "table" and st.cash == 15000000 and st.reputation == 30, "Baseline getState mismatch")

local header = string.format(
	"M2_SERVER_VERIFY SUMMARY: Issues=%d | Remotes=%d/%d | SoundBank=%d/14 | NightLights=%d | PlotReassign=1->4->1 OK | 4Disruptions+Cat3D=OK",
	#issues,
	remoteCount,
	#expectedRemotes,
	sbCount,
	enabledMapLightsNight
)
if #issues > 0 then
	return header .. "\n" .. table.concat(issues, "\n")
end
return header .. "\nVERDICT: ALL M2 SERVER VERIFICATION CHECKS PASSED!"
