--!strict
-- ClientState.luau
-- Cache read-only sisi client yang disinkronkan dari Server via StateSync & event pelanggan.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local ClientState = {}

export type SyncedState = {
	cash: number,
	lifetimeCommission: number,
	reputation: number,
	rebirthCount: number,
	tutorialsCompleted: number,
	drawerStock: { [string]: number },
	upgrades: { [string]: number },
	settings: {
		musicMuted: boolean,
		sfxMuted: boolean,
		lowGraphics: boolean,
	},
	plotIndex: number?,
	loketName: string?,
	gangName: string?,
	m1EnabledUpgrades: { [string]: boolean },
}

export type ClientCustomer = {
	plotIndex: number,
	id: string,
	archetypeId: string,
	displayName: string,
	greeting: string,
	state: string,
	nodeType: string,
	nodeIndex: number,
	counterIndex: number?,
	patience: number,
	patienceMax: number,
	drainRatePerSec: number,
	order: {
		serviceId: string,
		idpel: string,
		billCount: number,
		unitAmount: number,
		totalBill: number,
		baseCommission: number,
		paymentMethod: string,
		paidAmount: number,
		expectedChange: number,
		isVIP: boolean,
	},
	idpelVerified: boolean,
	billCountMatched: boolean,
	createdAt: number,
	serverTime: number,
	receivedAt: number,
}

local currentState: SyncedState = {
	cash = 0,
	lifetimeCommission = 0,
	reputation = 0,
	rebirthCount = 0,
	tutorialsCompleted = 0,
	drawerStock = {},
	upgrades = {
		pc_level = 1,
		printer_level = 1,
		seating_level = 0,
		ac_level = 0,
		sign_level = 0,
		qris_unlock = 0,
		plot_expand = 0,
		counter_unlock = 1,
		employee_count = 0,
		employee_speed = 1,
		cash_drawer_cap = 1,
		wifi_router = 1,
	},
	settings = {
		musicMuted = false,
		sfxMuted = false,
		lowGraphics = false,
	},
	plotIndex = nil,
	loketName = "",
	gangName = nil,
	m1EnabledUpgrades = {
		sign_level = true,
		pc_level = true,
		plot_expand = true,
	},
}

local customersById: { [string]: ClientCustomer } = {}
local remotesFolder: Folder? = nil

local stateListeners: { (SyncedState) -> () } = {}
local customerListeners: { (string, ClientCustomer?, { plotIndex: number, id: string }?) -> () } = {}
local fxListeners: { ({ [string]: any }) -> () } = {}
local toastListeners: { ({ level: string, text: string }) -> () } = {}

function ClientState.getState(): SyncedState
	return currentState
end

function ClientState.getMyPlotIndex(): number?
	return currentState.plotIndex
end

function ClientState.getCustomerById(id: string): ClientCustomer?
	return customersById[id]
end

function ClientState.getAllCustomers(): { [string]: ClientCustomer }
	return customersById
end

function ClientState.getMyCounterCustomer(counterIndex: number): ClientCustomer?
	local myPlot = currentState.plotIndex
	if not myPlot then
		return nil
	end
	for _, cust in pairs(customersById) do
		if cust.plotIndex == myPlot and cust.counterIndex == counterIndex and cust.nodeType == "counter" then
			return cust
		end
	end
	return nil
end

function ClientState.getRemote(name: string): RemoteEvent?
	if not remotesFolder then
		return nil
	end
	local r = remotesFolder:FindFirstChild(name)
	if r and r:IsA("RemoteEvent") then
		return r
	end
	return nil
end

function ClientState.fireServer(remoteName: string, ...: any)
	local remote = ClientState.getRemote(remoteName)
	if remote then
		remote:FireServer(...)
	end
end

function ClientState.onStateChanged(cb: (SyncedState) -> ())
	table.insert(stateListeners, cb)
end

function ClientState.onCustomerChanged(cb: (string, ClientCustomer?, { plotIndex: number, id: string }?) -> ())
	table.insert(customerListeners, cb)
end

function ClientState.onFX(cb: ({ [string]: any }) -> ())
	table.insert(fxListeners, cb)
end

function ClientState.onToast(cb: ({ level: string, text: string }) -> ())
	table.insert(toastListeners, cb)
end

function ClientState.init(): boolean
	local folder = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 10)
	if not folder or not folder:IsA("Folder") then
		warn("[ClientState] ReplicatedStorage.Remotes tidak ditemukan.")
		return false
	end
	remotesFolder = folder

	local stateSync = ClientState.getRemote(RemotesContract.ServerToClient.StateSync)
	if stateSync then
		stateSync.OnClientEvent:Connect(function(payload: SyncedState)
			if typeof(payload) ~= "table" then
				return
			end
			currentState = payload
			for _, cb in ipairs(stateListeners) do
				cb(currentState)
			end
		end)
	end

	local spawned = ClientState.getRemote(RemotesContract.ServerToClient.CustomerSpawned)
	if spawned then
		spawned.OnClientEvent:Connect(function(payload: ClientCustomer)
			if typeof(payload) ~= "table" or not payload.id then
				return
			end
			payload.receivedAt = os.clock()
			local existed = customersById[payload.id] ~= nil
			customersById[payload.id] = payload
			local evtKind = if existed then "updated" else "spawned"
			for _, cb in ipairs(customerListeners) do
				cb(evtKind, payload, nil)
			end
		end)
	end

	local updated = ClientState.getRemote(RemotesContract.ServerToClient.CustomerUpdated)
	if updated then
		updated.OnClientEvent:Connect(function(payload: ClientCustomer)
			if typeof(payload) ~= "table" or not payload.id then
				return
			end
			payload.receivedAt = os.clock()
			local existed = customersById[payload.id] ~= nil
			customersById[payload.id] = payload
			local evtKind = if existed then "updated" else "spawned"
			for _, cb in ipairs(customerListeners) do
				cb(evtKind, payload, nil)
			end
		end)
	end

	local removed = ClientState.getRemote(RemotesContract.ServerToClient.CustomerRemoved)
	if removed then
		removed.OnClientEvent:Connect(function(payload: { plotIndex: number, id: string })
			if typeof(payload) ~= "table" or not payload.id then
				return
			end
			local prev = customersById[payload.id]
			customersById[payload.id] = nil
			for _, cb in ipairs(customerListeners) do
				cb("removed", prev, payload)
			end
		end)
	end

	local fxRemote = ClientState.getRemote(RemotesContract.ServerToClient.FXTrigger)
	if fxRemote then
		fxRemote.OnClientEvent:Connect(function(packet: { [string]: any })
			if typeof(packet) ~= "table" then
				return
			end
			for _, cb in ipairs(fxListeners) do
				cb(packet)
			end
		end)
	end

	local toastRemote = ClientState.getRemote(RemotesContract.ServerToClient.NotificationToast)
	if toastRemote then
		toastRemote.OnClientEvent:Connect(function(toast: { level: string, text: string })
			if typeof(toast) ~= "table" or typeof(toast.text) ~= "string" then
				return
			end
			for _, cb in ipairs(toastListeners) do
				cb(toast)
			end
		end)
	end

	return true
end

function ClientState.requestInitialSync()
	ClientState.fireServer(RemotesContract.ClientToServer.RequestSyncState)
end

return ClientState
