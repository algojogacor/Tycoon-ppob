-- tools/cerita_qa/02_client_finish_prolog.luau (Client)
-- Memverifikasi prolog sinematik aktif -> skip -> selesaikan 4 langkah Opening (Bu Sari, Spanduk, Pak Darto, transaksi nyata Bu Sari)
-- -> verifikasi StoryPrologueDone == true & blip [BT] muncul!

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local reqSync = remotes:WaitForChild("RequestSyncState") :: RemoteEvent
local reqOpen = remotes:WaitForChild("RequestOpeningStep") :: RemoteEvent
local reqVerify = remotes:WaitForChild("RequestVerifyIdpel") :: RemoteEvent
local reqConfirmChange = remotes:WaitForChild("RequestConfirmChange") :: RemoteEvent
local reqPrint = remotes:WaitForChild("RequestPrintReceipt") :: RemoteEvent
local reqHandover = remotes:WaitForChild("RequestHandoverReceipt") :: RemoteEvent
local storyBridge = pg:WaitForChild("_StudioStoryClientBridge", 10) :: BindableFunction
local clientBridge = pg:FindFirstChild("_StudioClientBridge") :: BindableFunction?

local latestDrawer: { [string]: number } = {}
local latestPlotIndex: number? = nil
local counter1Cust: any = nil

local conns: { RBXScriptConnection } = {}
table.insert(conns, (remotes:WaitForChild("StateSync") :: RemoteEvent).OnClientEvent:Connect(function(st)
	if typeof(st) == "table" then
		if typeof(st.drawerStock) == "table" then
			latestDrawer = st.drawerStock
		end
		if typeof(st.plotIndex) == "number" then
			latestPlotIndex = st.plotIndex
		end
	end
end))
local function trackCust(c)
	if typeof(c) == "table" and c.counterIndex == 1 and c.nodeType == "counter" then
		if latestPlotIndex == nil or c.plotIndex == latestPlotIndex then
			counter1Cust = c
		end
	end
end
table.insert(conns, (remotes:WaitForChild("CustomerSpawned") :: RemoteEvent).OnClientEvent:Connect(trackCust))
table.insert(conns, (remotes:WaitForChild("CustomerUpdated") :: RemoteEvent).OnClientEvent:Connect(trackCust))
table.insert(conns, (remotes:WaitForChild("CustomerRemoved") :: RemoteEvent).OnClientEvent:Connect(function(rem)
	if typeof(rem) == "table" and counter1Cust and rem.id == counter1Cust.id then
		counter1Cust = nil
	end
end))
reqSync:FireServer()

local function cleanup()
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
end

local function waitFor(pred: () -> boolean, timeoutSec: number): boolean
	local deadline = os.clock() + timeoutSec
	while os.clock() < deadline do
		if pred() then
			return true
		end
		task.wait(0.1)
	end
	return pred()
end

local function moveTo(pos: Vector3, lookTarget: Vector3?)
	local char = pl.Character
	if not char then return end
	if lookTarget then
		char:PivotTo(CFrame.lookAt(pos, Vector3.new(lookTarget.X, pos.Y, lookTarget.Z)))
	else
		char:PivotTo(CFrame.new(pos))
	end
	task.wait(0.45)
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

-- 1. Cek prolog sinematik lalu skip
local preState = storyBridge:Invoke("getState")
local cineWasVisible = preState.cinematicVisible == true
if cineWasVisible then
	storyBridge:Invoke("skipCinematic")
	waitFor(function()
		return not storyBridge:Invoke("getState").cinematicVisible
	end, 3)
end
task.wait(0.3)
local camAfterSkip = if Workspace.CurrentCamera then Workspace.CurrentCamera.CameraType.Name else "nil"
local introSeenAfterSkip = waitFor(function()
	return pl:GetAttribute("StoryIntroSeen") == true
end, 4)

-- 2. Selesaikan Opening steps 1 -> 2 -> 3 via RequestOpeningStep
for expected = 1, 3 do
	if (tonumber(pl:GetAttribute("OpeningStep")) or 0) == expected then
		local tgt = pl:GetAttribute("OpeningTarget")
		if typeof(tgt) == "Vector3" then
			moveTo(tgt + Vector3.new(0, 0.5, 0))
		end
		reqOpen:FireServer(expected)
		waitFor(function()
			return (tonumber(pl:GetAttribute("OpeningStep")) or 0) > expected
		end, 4)
	end
end

-- 3. Pindah ke belakang Counter_1 dan layani Bu Sari nyata
waitFor(function() return latestPlotIndex ~= nil end, 4)
local plot = Workspace:WaitForChild("Plots"):FindFirstChild("Plot_" .. tostring(latestPlotIndex or 1))
local emp = plot and plot:FindFirstChild("Counters") and (plot :: any).Counters.Counter_1.EmployeeSpot :: BasePart
local custSpot = plot and plot:FindFirstChild("Counters") and (plot :: any).Counters.Counter_1.CustomerSpot :: BasePart
if emp and custSpot then
	moveTo(emp.Position + Vector3.new(0, 3.0, 0), custSpot.Position)
end

local gotBuSari = waitFor(function()
	return counter1Cust ~= nil and counter1Cust.state == "WAITING_INPUT"
end, 30)

local txCompleted = false
if gotBuSari and counter1Cust then
	local ord = counter1Cust.order
	local tail4 = string.sub(tostring(ord.idpel), -4)
	reqVerify:FireServer(1, tail4, ord.billCount or 1, false)
	if waitFor(function() return counter1Cust ~= nil and (counter1Cust.state == "CASH_HANDLING" or counter1Cust.state == "AWAITING_PAYMENT") end, 10) then
		reqSync:FireServer()
		task.wait(0.2)
		local notes = greedyNotes(latestDrawer, counter1Cust.order.expectedChange or 0)
		reqConfirmChange:FireServer(1, notes)
		if waitFor(function() return counter1Cust ~= nil and counter1Cust.state == "READY_TO_PRINT" end, 6) then
			reqPrint:FireServer(1)
			if waitFor(function() return counter1Cust ~= nil and counter1Cust.state == "READY_HANDOVER" end, 10) then
				reqHandover:FireServer(1)
				txCompleted = waitFor(function()
					return pl:GetAttribute("OpeningStep") == 0 and pl:GetAttribute("StoryPrologueDone") == true
				end, 6)
			end
		end
	end
end

if clientBridge then
	clientBridge:Invoke("closeAllModals")
end
task.wait(0.4)
local postState = storyBridge:Invoke("getState")
cleanup()

return HttpService:JSONEncode({
	cineWasVisible = cineWasVisible,
	camAfterSkip = camAfterSkip,
	introSeenAfterSkip = introSeenAfterSkip,
	gotBuSari = gotBuSari,
	txCompleted = txCompleted,
	openingStepAfter = pl:GetAttribute("OpeningStep"),
	prologueDone = postState.storyState.prologueDone,
	availableMissions = postState.storyState.availableMissionIds,
	blipCount = postState.blipCount,
})
