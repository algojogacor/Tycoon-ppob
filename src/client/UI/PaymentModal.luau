--!strict
-- Laci lokal. Semua permintaan transaksi tetap divalidasi layanan kasir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local DenominationsConfig = require(Shared.Config.DenominationsConfig)
local RemotesContract = require(Shared.RemotesContract)
local Remotes = RemotesContract.ClientToServer
local Audio = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Tangan = require(script.Parent.Parent.TanganKasir)
local Laci = require(script.Parent.LaciTunai)

local PaymentModal = {}
type Notes = {[string]:number}
local selectedNotes: Notes = {}
local remembered: {[string]: Notes} = {}
local demandModeByCustomer: {[string]: boolean} = {}
local drawer: Laci.Drawer?
local customer: ClientState.ClientCustomer?
local counter = 1
local subtract, qr, visible = false,false,false
local closed: (() -> ())?
local toast: ((string) -> ())?
local initialized = false
local pendingMethodUntil = 0

function PaymentModal.onClosed(cb: () -> ()) closed = cb end
function PaymentModal.onInfoToast(cb: (string) -> ()) toast = cb end
local function info(message: string)
	if toast then toast(message) end
end

local function computeSelectedTotal(): number
	local total = 0
	for _, val in ipairs(DenominationsConfig.Values) do
		local key = tostring(val)
		total += (selectedNotes[key] or 0) * val
	end
	return total
end

local function computeGreedyDrawerShortfall(stock: { [string]: number }, target: number): number
	if target <= 0 then
		return 0
	end
	local rem = target
	local sorted = { 100000, 50000, 20000, 10000, 5000, 2000, 1000 }
	for _, val in ipairs(sorted) do
		if rem <= 0 then
			break
		end
		local avail = stock[tostring(val)] or 0
		if avail > 0 and val <= rem then
			local take = math.min(avail, math.floor(rem / val))
			rem -= take * val
		end
	end
	return rem
end

local function suggestExactNotes(stock: { [string]: number }, target: number): { [string]: number }?
	if target <= 0 then
		return {}
	end
	local sorted = table.clone(DenominationsConfig.Values)
	table.sort(sorted, function(a, b)
		return a > b
	end)
	local rem = target
	local plan: { [string]: number } = {}
	for _, val in ipairs(sorted) do
		if rem <= 0 then
			break
		end
		local key = tostring(val)
		local avail = stock[key] or 0
		if avail > 0 and val <= rem then
			local take = math.min(avail, math.floor(rem / val))
			if take > 0 then
				plan[key] = take
				rem -= take * val
			end
		end
	end
	if rem == 0 then
		return plan
	end
	return nil
end

local function suggestUnlocked(): boolean
	return math.max(ClientState.getUpgradeLevel("drawer_level"),ClientState.getUpgradeLevel("cash_drawer_cap")) >= 2
end

local function candyAmount(stock: Notes, change: number): number
	local limit = DenominationsConfig.PermenFallback.MaxShortfallRupiah
	local short = computeGreedyDrawerShortfall(stock,change)
	if short == 0 and change <= limit then return change end
	if short > 0 and short <= limit then return short end
	return 0
end

local function refresh()
	local c, ui = customer, drawer
	if not c or not ui or not visible then return end
	local st = ClientState.getState()
	local stock = st.drawerStock or {}
	local order = c.order
	local change = order.expectedChange
	ui.update({
		bill = order.totalBill, paid = order.paidAmount, change = change, picked = computeSelectedTotal(),
		stock = stock, notes = selectedNotes, minus = subtract, qr = qr, scanning = c.state == "QRIS_CONFIRM",
		unlocked = ClientState.getUpgradeLevel("qris_unlock") >= 1, preferred = c.prefersQris == true,
		name = if st.loketName and st.loketName ~= "" then st.loketName else "Loket PPOB",
		exact = change > 0 and not c.askedExactCash and not demandModeByCustomer[c.id],
		later = change > 0 and not c.postponedOnce and not demandModeByCustomer[c.id],
		candy = candyAmount(stock,change), suggest = change > 0 and suggestUnlocked(),
		demandMode = demandModeByCustomer[c.id] == true,
	})
end

local function act(action: string, key: string?)
	local c, ui = customer, drawer
	if not visible or not ui or not c or os.clock()<pendingMethodUntil then return end
	local stock = ClientState.getState().drawerStock or {}
	local change = c.order.expectedChange
	if action == "cash" then
		pendingMethodUntil = os.clock()+.35
		ClientState.requestSelectPayment(counter,"CASH")
	elseif action == "qr" then
		if ClientState.getUpgradeLevel("qris_unlock") < 1 then
			info("Loket belum memasang papan kode QRIS.")
			return
		end
		if c.state == "QRIS_CONFIRM" then return end
		pendingMethodUntil = os.clock()+.35
		Audio.play("sfx_qris_beep")
		ClientState.requestSelectPayment(counter,"QRIS")
	elseif qr then return
	elseif action == "note" and key then
		local n = selectedNotes[key] or 0
		if subtract then
			if n <= 0 then info("Belum ada lembar ini di baki.") return end
			selectedNotes[key] = if n > 1 then n-1 else nil
		else
			if n >= (stock[key] or 0) then info("Pecahan ini habis. Coba pecahan lain.") return end
			selectedNotes[key] = n+1
		end
		Audio.play("sfx_numpad_beep")
		ui.pick(key,subtract)
		if not subtract and change > 0 and computeSelectedTotal() == change then
			local noteCount = 0
			for _, cnt in selectedNotes do noteCount += cnt end
			if noteCount >= 2 then
				local targetCustId = c.id
				task.delay(0.36, function()
					if visible and drawer == ui and customer and customer.id == targetCustId and not Tangan.isBusyHandover() then
						ui.count()
					end
				end)
			end
		end
	elseif action == "exact" and change > 0 and not c.askedExactCash then
		ClientState.requestAskExactCash(counter,"ASK_EXACT")
	elseif action == "later" and change > 0 and not c.postponedOnce then
		ClientState.requestAskExactCash(counter,"POSTPONE")
	elseif action == "candy" and candyAmount(stock,change)>0 then
		ui.hand(true, c.id)
		ClientState.requestAskExactCash(counter,"PERMEN_DARURAT")
	elseif action == "suggest" and suggestUnlocked() then
		local plan = suggestExactNotes(stock,change)
		if plan then
			table.clear(selectedNotes)
			for k,n in plan do selectedNotes[k]=n end
			subtract = false
			refresh()
			ui.count()
			return
		else
			info("Pecahan di laci kurang pas. Bisa minta uang pas atau tukar receh dulu.")
		end
	elseif action == "reset" then
		table.clear(selectedNotes)
		subtract = false
	elseif action == "minus" then
		subtract = not subtract
		info(if subtract then "Mode taruh balik uang ke sekat laci." else "Mode ambil uang dari sekat laci.")
	elseif action == "confirm" then
		local payload: Notes = {}
		for k,n in selectedNotes do if n>0 then payload[k]=n end end
		local pickedTotal = computeSelectedTotal()
		pendingMethodUntil = os.clock() + 0.35
		if pickedTotal > 0 then ui.hand(false, c.id) end
		ClientState.fireServer(Remotes.RequestConfirmChange, counter, payload)
	end
	refresh()
end

function PaymentModal.unmount()
	visible = false
	if drawer then drawer.destroy() drawer = nil end
end

function PaymentModal.mount(base: CFrame, folder: Folder)
	PaymentModal.unmount()
	drawer = Laci.new(base, folder, act)
end

function PaymentModal.open(index: number, c: ClientState.ClientCustomer)
	if not drawer then return end
	local fresh = not visible or not customer or customer.id ~= c.id
	if fresh then
		pendingMethodUntil=0
		subtract = false
		selectedNotes = remembered[c.id] or {}
		remembered[c.id] = selectedNotes
	end
	counter, customer = index, c
	Tangan.setCustomer(c.id, index)
	qr = c.state=="QRIS_CONFIRM" or string.lower(tostring(c.order.paymentMethod))=="qris"
	visible = true
	if fresh then
		Audio.play(if qr then "sfx_qris_beep" else "sfx_cash_drawer")
		drawer.show(true)
	end
	refresh()
end

function PaymentModal.close()
	if not visible then return end
	visible = false
	if drawer then drawer.show(false) end
end

function PaymentModal.isVisible(): boolean return visible end
function PaymentModal.setQrisView(enabled: boolean)
	qr = enabled
	refresh()
end

function PaymentModal.init(_parentGui: ScreenGui)
	if initialized then return end
	initialized = true
	ClientState.onStateChanged(refresh)
	ClientState.onCustomerChanged(function(kind,c,removed)
		if kind=="removed" and removed then
			remembered[removed.id]=nil
			demandModeByCustomer[removed.id]=nil
		end
		if c and customer and c.id == customer.id then
			customer = c
			if c.state=="READY_TO_PRINT" then
				remembered[c.id]=nil
				demandModeByCustomer[c.id]=nil
			end
			if c.askedExactCash and c.order.expectedChange==0 and not qr then table.clear(selectedNotes) end
			refresh()
		end
	end)
	ClientState.onFX(function(event)
		if event.plotIndex ~= ClientState.getMyPlotIndex() then return end
		local payload = if typeof(event.payload) == "table" then event.payload else {}
		local isDemand = event.kind == "change_shortfall_demand"
			or (event.kind == "customer_reaction" and payload.reaction == "underchange_demand")
		if isDemand and customer and (payload.customerId == nil or payload.customerId == customer.id) then
			table.clear(selectedNotes)
			subtract = false
			demandModeByCustomer[customer.id] = true
			local rem = tonumber(payload.remainingChange)
			if rem and rem >= 0 and customer.order then
				customer.order.expectedChange = math.floor(rem)
			end
			Audio.play("sfx_printer_jam")
			refresh()
		end
	end)
	task.spawn(function()
		local remoteName = (RemotesContract.ServerToClient :: any).PPOBStateSync or "PPOBStateSync"
		local rem = ClientState.getRemote(remoteName)
		if not rem then
			local folder = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 10)
			local found = folder and folder:WaitForChild(remoteName, 10)
			if found and found:IsA("RemoteEvent") then
				rem = found
			end
		end
		if rem then
			rem.OnClientEvent:Connect(function(payload: any)
				if typeof(payload) ~= "table" or typeof(payload.counters) ~= "table" or not customer then
					return
				end
				local cData = payload.counters[tostring(counter)] or payload.counters[counter]
				if typeof(cData) == "table" and typeof(cData.changeDemandRemaining) == "number" then
					if cData.changeDemandRemaining > 0 then
						demandModeByCustomer[customer.id] = true
						if customer.order and customer.order.expectedChange ~= math.floor(cData.changeDemandRemaining) then
							customer.order.expectedChange = math.floor(cData.changeDemandRemaining)
						end
						refresh()
					elseif demandModeByCustomer[customer.id] then
						demandModeByCustomer[customer.id] = nil
						refresh()
					end
				end
			end)
		end
	end)
end
return PaymentModal
