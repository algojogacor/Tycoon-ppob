-- tools/stage0_polish/05b_client_tx_test.luau
-- Runs in Studio Client context during Play mode.
-- Executes a FULL end-to-end PPOB transaction on the player's currently assigned plot (Plot_1 or Plot_4):
--   1. Syncs state & names loket "Loket Harapan Jaya" if unnamed
--   2. Adversarial check: rejects outside-counter RequestVerifyIdpel from CustomerSpot front side
--   3. Moves behind Counter_1 EmployeeSpot -> verifies IDPEL -> waits PC -> exact cash change ->
--      Dot Matrix print + 3D receipt check -> handover -> proves +Cash & +Reputation delta!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
assert(player, "Must run in Client context!")
local remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
assert(remotes, "ReplicatedStorage.Remotes missing!")

local function getRemote(name: string): RemoteEvent
	local r = remotes:WaitForChild(name, 5)
	assert(r and r:IsA("RemoteEvent"), "Missing RemoteEvent: " .. name)
	return r
end

local reqSync = getRemote("RequestSyncState")
local reqName = getRemote("RequestSetLoketName")
local reqVerify = getRemote("RequestVerifyIdpel")
local reqChange = getRemote("RequestConfirmChange")
local reqPrint = getRemote("RequestPrintReceipt")
local reqHandover = getRemote("RequestHandoverReceipt")
local evState = getRemote("StateSync")
local evSpawn = getRemote("CustomerSpawned")
local evUpdate = getRemote("CustomerUpdated")
local evRemoved = getRemote("CustomerRemoved")
local evToast = getRemote("NotificationToast")

local latestState: any = nil
local customersById: { [string]: any } = {}
local lastToastMsg = ""
local conns = {}

local function cleanup()
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
end

table.insert(conns, evState.OnClientEvent:Connect(function(st)
	latestState = st
end))
table.insert(conns, evSpawn.OnClientEvent:Connect(function(data)
	if typeof(data) == "table" and data.id then
		customersById[data.id] = data
	end
end))
table.insert(conns, evUpdate.OnClientEvent:Connect(function(data)
	if typeof(data) == "table" and data.id then
		customersById[data.id] = data
	end
end))
table.insert(conns, evRemoved.OnClientEvent:Connect(function(idOrData)
	if typeof(idOrData) == "string" then
		customersById[idOrData] = nil
	elseif typeof(idOrData) == "table" and idOrData.id then
		customersById[idOrData.id] = nil
	end
end))
table.insert(conns, evToast.OnClientEvent:Connect(function(_, msg)
	lastToastMsg = tostring(msg or "")
end))

local okRun, resMsg = pcall(function()
	-- 1) Request state & wait up to 5s
	reqSync:FireServer()
	local t0 = os.clock()
	while (not latestState or not latestState.plotIndex) and os.clock() - t0 < 5 do
		task.wait(0.15)
	end
	assert(latestState and latestState.plotIndex, "No StateSync/plotIndex received!")

	local plotIdx = latestState.plotIndex
	local plot = Workspace.Plots:FindFirstChild("Plot_" .. tostring(plotIdx)) :: Model
	assert(plot, "Plot_" .. tostring(plotIdx) .. " missing!")

	-- 2) Set custom loket name if empty
	if not latestState.loketName or latestState.loketName == "" then
		reqName:FireServer("Loket Harapan Jaya")
		local tn = os.clock()
		while (latestState.loketName == nil or latestState.loketName == "") and os.clock() - tn < 5 do
			task.wait(0.15)
		end
	end

	local c1 = plot.Counters:FindFirstChild("Counter_1")
	local empSpot = c1:FindFirstChild("EmployeeSpot") :: BasePart
	local custSpot = c1:FindFirstChild("CustomerSpot") :: BasePart
	local char = player.Character or player.CharacterAdded:Wait()
	local hrp = char:WaitForChild("HumanoidRootPart", 5) :: BasePart
	assert(empSpot and custSpot and hrp, "Missing spots or HRP!")

	-- Helper to find current Counter_1 customer on our plot
	local function findCounter1Customer(): any?
		for _, c in pairs(customersById) do
			if c.plotIndex == plotIdx and c.counterIndex == 1 then
				return c
			end
		end
		return nil
	end

	-- Wait up to 12s for a customer to arrive at Counter_1 in WAITING_INPUT
	local tw = os.clock()
	local cust = findCounter1Customer()
	while (not cust or cust.state ~= "WAITING_INPUT") and os.clock() - tw < 12 do
		task.wait(0.2)
		cust = findCounter1Customer()
	end
	assert(cust and cust.state == "WAITING_INPUT", "No WAITING_INPUT customer on Plot_" .. plotIdx .. " (got: " .. tostring(cust and cust.state) .. ")")

	local idpel = tostring(cust.order.idpel)
	local last4 = string.sub(idpel, math.max(1, #idpel - 3), #idpel)
	local billCount = cust.order.billCount

	-- 3) Adversarial outside-counter check: stand in FRONT at CustomerSpot, fire VerifyIdpel -> MUST NOT advance!
	local frontPos = custSpot.Position + Vector3.new(0, 3.0, 0)
	char:PivotTo(CFrame.lookAt(frontPos, empSpot.Position + Vector3.new(0, 3.0, 0)))
	task.wait(0.35)
	reqVerify:FireServer(1, last4, billCount, false)
	task.wait(0.55)
	local afterSpoof = customersById[cust.id]
	assert(afterSpoof and afterSpoof.state == "WAITING_INPUT", "SECURITY FAIL: Outside-counter spoof was accepted!")

	-- 4) Move cleanly behind Counter_1 EmployeeSpot facing CustomerSpot
	local cashBefore = latestState.cash
	local repBefore = latestState.reputation
	local behindPos = empSpot.Position + Vector3.new(0, 3.0, 0)
	char:PivotTo(CFrame.lookAt(behindPos, custSpot.Position + Vector3.new(0, 3.0, 0)))
	task.wait(0.45)

	-- Verify IDPEL
	reqVerify:FireServer(1, last4, billCount, false)
	local tp = os.clock()
	while customersById[cust.id] and customersById[cust.id].state ~= "CASH_HANDLING" and os.clock() - tp < 8 do
		task.wait(0.15)
	end
	assert(customersById[cust.id] and customersById[cust.id].state == "CASH_HANDLING", "Did not reach CASH_HANDLING (state=" .. tostring(customersById[cust.id] and customersById[cust.id].state) .. ", toast=" .. lastToastMsg .. ")")

	-- Compute exact greedy change from cashDrawer
	local expectedChange = cust.order.expectedChange or 0
	local selectedNotes: { [string]: number } = {}
	local rem = expectedChange
	local denoms = { 100000, 50000, 20000, 10000, 5000, 2000, 1000 }
	local drawer = latestState.drawerStock or latestState.cashDrawer or {}
	for _, d in ipairs(denoms) do
		local k = tostring(d)
		local avail = tonumber(drawer[k]) or 0
		if rem >= d and avail > 0 then
			local take = math.min(avail, math.floor(rem / d))
			if take > 0 then
				selectedNotes[k] = take
				rem -= take * d
			end
		end
	end
	assert(rem == 0, "Could not make exact change for " .. tostring(expectedChange))

	reqChange:FireServer(1, selectedNotes)
	local tc = os.clock()
	while customersById[cust.id] and customersById[cust.id].state ~= "READY_TO_PRINT" and os.clock() - tc < 5 do
		task.wait(0.15)
	end
	assert(customersById[cust.id] and customersById[cust.id].state == "READY_TO_PRINT", "Did not reach READY_TO_PRINT (toast=" .. lastToastMsg .. ")")

	-- Print Receipt & verify 3D extruded receipt appears on ActivePrinter!
	reqPrint:FireServer(1)
	local sawReceipt = false
	local tpr = os.clock()
	local printerAnchor = c1:FindFirstChild("PrinterAnchor")
	local receiptName = "ActiveReceipt_" .. tostring(plotIdx) .. "_1"
	while customersById[cust.id] and customersById[cust.id].state ~= "READY_HANDOVER" and os.clock() - tpr < 8 do
		if printerAnchor and printerAnchor:FindFirstChild(receiptName, true) then
			sawReceipt = true
		end
		task.wait(0.15)
	end
	if printerAnchor and printerAnchor:FindFirstChild(receiptName, true) then
		sawReceipt = true
	end
	assert(customersById[cust.id] and customersById[cust.id].state == "READY_HANDOVER", "Did not reach READY_HANDOVER")

	-- Handover Receipt & verify cash + reputation increase
	reqHandover:FireServer(1)
	local th = os.clock()
	while (latestState.cash <= cashBefore or latestState.reputation <= repBefore) and os.clock() - th < 6 do
		task.wait(0.15)
	end
	assert(latestState.cash > cashBefore and latestState.reputation > repBefore, "Cash/Reputation did not increase after handover!")

	return string.format(
		"PASS Plot_%d (%s): loketName=%q, spoofRejected=true, 3DReceipt=%s, cash +%d (now %d), rep +%d (now %d)",
		plotIdx,
		tostring(plot:GetAttribute("GangName")),
		tostring(latestState.loketName),
		tostring(sawReceipt),
		latestState.cash - cashBefore,
		latestState.cash,
		latestState.reputation - repBefore,
		latestState.reputation
	)
end)

cleanup()
if not okRun then
	return "FAIL: " .. tostring(resMsg)
end
return tostring(resMsg)
