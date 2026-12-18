-- tools/cerita_qa/07_misi3_reject_kasbon_client.luau (Client)
-- Kembali ke loket, layani bila ada pelanggan biasa yang keburu antre di Counter_1,
-- tunggu Bang Modusan (penipu_kasbon pengganti kedatangan reguler) tiba di Counter_1,
-- lalu tolak lewat RequestAskExactCash(1, "REJECT_FRAUD") -> verifikasi Misi 1.3 selesai & StikerAntiKasbon terpasang!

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

waitFor(function() return latestPlotIndex ~= nil end, 4)
local plot = Workspace:WaitForChild("Plots"):FindFirstChild("Plot_" .. tostring(latestPlotIndex or 1))
local emp = plot and (plot :: any).Counters.Counter_1.EmployeeSpot :: BasePart
local custSpot = plot and (plot :: any).Counters.Counter_1.CustomerSpot :: BasePart
if emp and custSpot and pl.Character then
	pl.Character:PivotTo(CFrame.lookAt(emp.Position + Vector3.new(0, 3.0, 0), Vector3.new(custSpot.Position.X, emp.Position.Y + 3.0, custSpot.Position.Z)))
end

local foundFraud = false
local fraudName = ""
local regularCleared = 0
local deadline = os.clock() + 50

while os.clock() < deadline do
	local ready = waitFor(function()
		return counter1Cust ~= nil and counter1Cust.state == "WAITING_INPUT"
	end, math.max(1, deadline - os.clock()))
	if not ready or not counter1Cust then
		break
	end
	local cur = counter1Cust
	if cur.isFraud == true then
		foundFraud = true
		fraudName = tostring(cur.displayName or "")
		break
	end
	-- Layani pelanggan biasa yang kebetulan duluan di depan loket agar slot berikutnya (Bang Modusan) segera maju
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
				waitFor(function() return counter1Cust == nil or counter1Cust.id ~= cur.id end, 6)
				regularCleared += 1
			end
		end
	end
	task.wait(0.3)
end

local m3Done = false
if foundFraud then
	reqAskExact:FireServer(1, "REJECT_FRAUD")
	m3Done = waitFor(function()
		local st = storyBridge:Invoke("getState")
		return st.storyState.completedMissions.b1_m3_jejak_kasbon == true
	end, 6)
end

if clientBridge then clientBridge:Invoke("closeAllModals") end
task.wait(0.4)
local postState = storyBridge:Invoke("getState")
local keepsake = plot and plot:FindFirstChild("KenangKenanganCerita")
local hasStiker = keepsake ~= nil and keepsake:FindFirstChild("StikerAntiKasbon") ~= nil

for _, c in ipairs(conns) do c:Disconnect() end

return HttpService:JSONEncode({
	foundFraud = foundFraud,
	fraudDisplayName = fraudName,
	regularClearedBeforeFraud = regularCleared,
	m3Completed = m3Done,
	stikerMounted = hasStiker,
	nextAvailable = postState.storyState.availableMissionIds,
})
