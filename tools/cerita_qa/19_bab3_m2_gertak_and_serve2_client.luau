-- tools/cerita_qa/19_bab3_m2_gertak_and_serve2_client.luau (Client)
-- Bab 3 Misi 3.2 (b3_m2_sidang_warga):
-- 1. Jaga Counter_1, tolak Bang Gertak (Step 1 reject_fraud -> naik ke Step 2).
-- 2. Layani 2 warga nyata berikutnya di depan antrean sampai serah terima struk (Step 2 serve_customers -> naik ke Step 3 Pak RT).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local reqSync = remotes:WaitForChild("RequestSyncState") :: RemoteEvent
local reqAskExact = remotes:WaitForChild("RequestAskExactCash") :: RemoteEvent
local reqVerify = remotes:WaitForChild("RequestVerifyIdpel") :: RemoteEvent
local reqFixMachine = remotes:WaitForChild("RequestFixMachine") :: RemoteEvent
local reqConfirmChange = remotes:WaitForChild("RequestConfirmChange") :: RemoteEvent
local reqPrint = remotes:WaitForChild("RequestPrintReceipt") :: RemoteEvent
local reqHandover = remotes:WaitForChild("RequestHandoverReceipt") :: RemoteEvent
local storyBridge = pg:WaitForChild("_StudioStoryClientBridge", 10) :: BindableFunction
local clientBridge = pg:FindFirstChild("_StudioClientBridge") :: BindableFunction?

storyBridge:Invoke("advanceDialogue")
task.wait(0.2)

local latestDrawer: { [string]: number } = {}
local latestPlotIndex: number? = nil
local counter1Cust: any = nil
local conns: { RBXScriptConnection } = {}
table.insert(conns, (remotes:WaitForChild("StateSync") :: RemoteEvent).OnClientEvent:Connect(function(st)
	if typeof(st) == "table" then
		if typeof(st.drawerStock) == "table" then latestDrawer = st.drawerStock end
		if typeof(st.plotIndex) == "number" then latestPlotIndex = st.plotIndex end
	end
end))
local function track(c)
	if typeof(c) == "table" and c.counterIndex == 1 and c.nodeType == "counter" then
		if latestPlotIndex == nil or c.plotIndex == latestPlotIndex then
			counter1Cust = c
		end
	end
end
table.insert(conns, (remotes:WaitForChild("CustomerSpawned") :: RemoteEvent).OnClientEvent:Connect(track))
table.insert(conns, (remotes:WaitForChild("CustomerUpdated") :: RemoteEvent).OnClientEvent:Connect(track))
table.insert(conns, (remotes:WaitForChild("CustomerRemoved") :: RemoteEvent).OnClientEvent:Connect(function(rem)
	if typeof(rem) == "table" and counter1Cust and rem.id == counter1Cust.id then counter1Cust = nil end
end))
reqSync:FireServer()

local function waitFor(pred: () -> boolean, timeoutSec: number): boolean
	local deadline = os.clock() + timeoutSec
	while os.clock() < deadline do
		if pred() then return true end
		task.wait(0.1)
	end
	return pred()
end

local function greedyNotes(stock: { [string]: number }, change: number): { [string]: number }
	local out: { [string]: number } = {}
	local rem = math.max(0, math.floor(change))
	for _, denom in ipairs({ 100000, 50000, 20000, 10000, 5000, 2000, 1000 }) do
		local k = tostring(denom)
		local avail = tonumber(stock[k]) or 0
		if avail > 0 and denom <= rem then
			local take = math.min(avail, math.floor(rem / denom))
			if take > 0 then
				out[k] = take
				rem -= take * denom
			end
		end
	end
	return out
end

local function serveCurrentRegularCustomer(cur: any): boolean
	local tail4 = string.sub(tostring(cur.order.idpel), -4)
	reqVerify:FireServer(1, tail4, cur.order.billCount or 1, false)
	waitFor(function()
		if counter1Cust and counter1Cust.state == "PC_STALLED" then
			reqFixMachine:FireServer("PC_STALLED", 1)
		end
		return counter1Cust ~= nil and (counter1Cust.state == "CASH_HANDLING" or counter1Cust.state == "AWAITING_PAYMENT")
	end, 10)
	if counter1Cust and (counter1Cust.state == "CASH_HANDLING" or counter1Cust.state == "AWAITING_PAYMENT") then
		reqSync:FireServer()
		task.wait(0.2)
		local notes = greedyNotes(latestDrawer, counter1Cust.order.expectedChange or 0)
		reqConfirmChange:FireServer(1, notes)
		if waitFor(function() return counter1Cust ~= nil and counter1Cust.state == "READY_TO_PRINT" end, 6) then
			reqPrint:FireServer(1)
			waitFor(function()
				if counter1Cust and counter1Cust.state == "PRINTER_JAMMED" then
					reqFixMachine:FireServer("PRINTER_JAMMED", 1)
				end
				return counter1Cust ~= nil and counter1Cust.state == "READY_HANDOVER"
			end, 10)
			if counter1Cust and counter1Cust.state == "READY_HANDOVER" then
				reqHandover:FireServer(1)
				return waitFor(function()
					return counter1Cust == nil or counter1Cust.id ~= cur.id or counter1Cust.state == "LEAVING_HAPPY"
				end, 6)
			end
		end
	end
	return false
end

waitFor(function() return latestPlotIndex ~= nil end, 4)
local plot = Workspace:WaitForChild("Plots"):FindFirstChild("Plot_" .. tostring(latestPlotIndex or 1))
local emp = plot and (plot :: any).Counters.Counter_1.EmployeeSpot :: BasePart
local custSpot = plot and (plot :: any).Counters.Counter_1.CustomerSpot :: BasePart
if emp and custSpot and pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(emp.Position + Vector3.new(0, 3.0, 0), Vector3.new(custSpot.Position.X, emp.Position.Y + 3.0, custSpot.Position.Z)))
end

local gertakRejected = false
local gertakName = ""
local step2Served = 0
local deadline = os.clock() + 85

while os.clock() < deadline do
	local stepIdx = tonumber(pl:GetAttribute("StoryStepIndex")) or 0
	if stepIdx >= 3 then
		break
	end
	local ready = waitFor(function()
		return counter1Cust ~= nil and counter1Cust.state == "WAITING_INPUT"
	end, math.max(1, math.min(28, deadline - os.clock())))
	if not ready or not counter1Cust then
		break
	end
	local cur = counter1Cust
	if cur.isFraud == true then
		gertakName = tostring(cur.displayName or "")
		reqAskExact:FireServer(1, "REJECT_FRAUD")
		waitFor(function()
			return counter1Cust == nil or counter1Cust.id ~= cur.id
		end, 6)
		if (tonumber(pl:GetAttribute("StoryStepIndex")) or 0) >= 2 then
			gertakRejected = true
		end
	else
		local wasStep2 = (tonumber(pl:GetAttribute("StoryStepIndex")) or 0) == 2
		if serveCurrentRegularCustomer(cur) and wasStep2 then
			step2Served += 1
		end
	end
	task.wait(0.35)
end

if clientBridge then clientBridge:Invoke("closeAllModals") end
for _, c in ipairs(conns) do c:Disconnect() end

return HttpService:JSONEncode({
	gertakRejected = gertakRejected,
	gertakName = gertakName,
	step2Served = step2Served,
	stepIndexAfter = pl:GetAttribute("StoryStepIndex"),
	stepProgressAfter = pl:GetAttribute("StoryStepProgress"),
})
