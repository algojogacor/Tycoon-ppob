--!strict
-- ClientState.luau
-- Cache read-only sisi client yang disinkronkan dari Server via StateSync & event pelanggan (M1 + M2).
-- Menyediakan normalisasi state M2 defensif + helper remote client-to-server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local ClientState = {}

export type SurgeInfo = {
	serviceId: string?,
	serviceName: string?,
	dayName: string?,
	title: string?,
	headline: string?,
	label: string?,
	description: string?,
	multiplier: number?,
	commissionMult: number?,
	commissionMultiplier: number?,
	spawnMult: number?,
}

export type ActiveDisruption = {
	kind: string,
	counterIndex: number,
	label: string,
	actionHint: string?,
	tapsDone: number?,
	tapsRequired: number?,
	remainingSec: number?,
	raw: any,
}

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
	m1EnabledUpgrades: { [string]: boolean }?,
	m2EnabledUpgrades: { [string]: boolean }?,
	-- Milestone 2 dynamic operational fields
	dayTimeLabel: string?,
	surgeInfo: SurgeInfo | string | nil,
	disruptions: { [any]: any }?,
	employeeTrayCash: number?,
	pendingTrayCash: { [string]: number }?,
	restMode: boolean?,
	speedBoostCooldownUntil: number?,
	permenUsedCount: number?,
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
	seatNodeName: string?,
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
		tenderedNotes: { [string]: number }?,
		preferredMethod: string?,
	},
	idpelVerified: boolean,
	billCountMatched: boolean,
	timingBonusApplied: boolean?,
	speedBoostUsed: boolean?,
	isFraud: boolean?,
	fraudSuspected: boolean?,
	fraudHint: string?,
	isPostponed: boolean?,
	postponed: boolean?,
	postponedUntil: number?,
	postponedOnce: boolean?,
	askedExactCash: boolean?,
	supportsQris: boolean?,
	prefersQris: boolean?,
	createdAt: number,
	serverTime: number,
	receivedAt: number,
}

local UPGRADE_ALIASES: { [string]: string } = {
	drawer_level = "cash_drawer_cap",
	cash_drawer_cap = "drawer_level",
	hire_kasir = "employee_count",
	employee_count = "hire_kasir",
}

local DISRUPTION_LABELS: { [string]: string } = {
	PC_STALLED = "PC Loket Lemot / Macet",
	PRINTER_JAMMED = "Printer Dot Matrix Macet",
	ROUTER_DOWN = "Router Wi-Fi Putus",
	MCB_JEGLEK = "Listrik MCB Jeglek",
}

local DISRUPTION_PRIORITY: { [string]: number } = {
	MCB_JEGLEK = 1,
	ROUTER_DOWN = 2,
	PRINTER_JAMMED = 3,
	PC_STALLED = 4,
}

local DEFAULT_UPGRADES: { [string]: number } = {
	pc_level = 1,
	printer_level = 1,
	seating_level = 0,
	ac_level = 0,
	sign_level = 0,
	qris_unlock = 0,
	plot_expand = 0,
	counter_unlock = 1,
	employee_count = 0,
	hire_kasir = 0,
	employee_speed = 1,
	cash_drawer_cap = 1,
	drawer_level = 1,
	wifi_router = 1,
	router_backup = 0,
	stabilizer_listrik = 0,
}

local currentState: SyncedState = {
	cash = 0,
	lifetimeCommission = 0,
	reputation = 0,
	rebirthCount = 0,
	tutorialsCompleted = 0,
	drawerStock = {},
	upgrades = table.clone(DEFAULT_UPGRADES),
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
	m2EnabledUpgrades = nil,
	dayTimeLabel = "08:00 • Pagi Cerah",
	surgeInfo = nil,
	disruptions = {},
	employeeTrayCash = 0,
	pendingTrayCash = nil,
	restMode = false,
	speedBoostCooldownUntil = 0,
	permenUsedCount = 0,
}

local customersById: { [string]: ClientCustomer } = {}
local remotesFolder: Folder? = nil
local serverClockOffset: number? = nil

local stateListeners: { (SyncedState) -> () } = {}
local customerListeners: { (string, ClientCustomer?, { plotIndex: number, id: string }?) -> () } = {}
local fxListeners: { ({ [string]: any }) -> () } = {}
local toastListeners: { ({ level: string, text: string }) -> () } = {}
local monetizationListeners: { ({ [string]: any }) -> () } = {}

local function normalizeStatePayload(payload: any): SyncedState
	local mergedUpgrades: { [string]: number } = table.clone(DEFAULT_UPGRADES)
	if typeof(payload.upgrades) == "table" then
		for k, v in pairs(payload.upgrades) do
			if typeof(k) == "string" and typeof(v) == "number" then
				mergedUpgrades[k] = v
			end
		end
	end

	local rawSettings = if typeof(payload.settings) == "table" then payload.settings else {}
	local normalized: SyncedState = {
		cash = if typeof(payload.cash) == "number" then payload.cash else 0,
		lifetimeCommission = if typeof(payload.lifetimeCommission) == "number" then payload.lifetimeCommission else 0,
		reputation = if typeof(payload.reputation) == "number" then payload.reputation else 0,
		rebirthCount = if typeof(payload.rebirthCount) == "number" then payload.rebirthCount else 0,
		tutorialsCompleted = if typeof(payload.tutorialsCompleted) == "number" then payload.tutorialsCompleted else 0,
		drawerStock = if typeof(payload.drawerStock) == "table" then payload.drawerStock else {},
		upgrades = mergedUpgrades,
		settings = {
			musicMuted = rawSettings.musicMuted == true,
			sfxMuted = rawSettings.sfxMuted == true,
			lowGraphics = rawSettings.lowGraphics == true,
		},
		plotIndex = if typeof(payload.plotIndex) == "number" then payload.plotIndex else nil,
		loketName = if typeof(payload.loketName) == "string" then payload.loketName else "",
		gangName = if typeof(payload.gangName) == "string" then payload.gangName else nil,
		m1EnabledUpgrades = if typeof(payload.m1EnabledUpgrades) == "table"
			then payload.m1EnabledUpgrades
			else currentState.m1EnabledUpgrades,
		m2EnabledUpgrades = if typeof(payload.m2EnabledUpgrades) == "table" then payload.m2EnabledUpgrades else nil,
		dayTimeLabel = if typeof(payload.dayTimeLabel) == "string" and payload.dayTimeLabel ~= ""
			then payload.dayTimeLabel
			else (currentState.dayTimeLabel or "08:00 • Pagi Cerah"),
		surgeInfo = payload.surgeInfo,
		disruptions = if typeof(payload.disruptions) == "table" then payload.disruptions else {},
		employeeTrayCash = if typeof(payload.employeeTrayCash) == "number" then payload.employeeTrayCash else 0,
		pendingTrayCash = if typeof(payload.pendingTrayCash) == "table" then payload.pendingTrayCash else nil,
		restMode = payload.restMode == true,
		speedBoostCooldownUntil = if typeof(payload.speedBoostCooldownUntil) == "number"
			then payload.speedBoostCooldownUntil
			else 0,
		permenUsedCount = if typeof(payload.permenUsedCount) == "number" then payload.permenUsedCount else 0,
	}

	return normalized
end

function ClientState.getState(): SyncedState
	return currentState
end

function ClientState.getMyPlotIndex(): number?
	return currentState.plotIndex
end

function ClientState.getUpgradeLevel(upgradeId: string): number
	local upgrades = currentState.upgrades
	if not upgrades then
		return 0
	end
	if upgradeId == "router_backup" then
		local directRouter = upgrades.router_backup
		local legacyWifi = upgrades.wifi_router
		local fromLegacy = if typeof(legacyWifi) == "number" then math.max(0, legacyWifi - 1) else 0
		if typeof(directRouter) == "number" then
			return math.max(directRouter, fromLegacy)
		end
		return fromLegacy
	elseif upgradeId == "wifi_router" then
		local directWifi = upgrades.wifi_router
		local routerBackup = upgrades.router_backup
		local fromBackup = if typeof(routerBackup) == "number" then (1 + routerBackup) else 1
		if typeof(directWifi) == "number" then
			return math.max(directWifi, fromBackup)
		end
		return fromBackup
	end
	local direct = upgrades[upgradeId]
	if typeof(direct) == "number" then
		-- Jika ada alias (mis. hire_kasir <-> employee_count), pilih yang lebih tinggi bila salah satunya > 0
		local aliasKey = UPGRADE_ALIASES[upgradeId]
		if aliasKey then
			local aliasVal = upgrades[aliasKey]
			if typeof(aliasVal) == "number" and aliasVal > direct then
				return aliasVal
			end
		end
		return direct
	end
	local aliasKey = UPGRADE_ALIASES[upgradeId]
	if aliasKey and typeof(upgrades[aliasKey]) == "number" then
		return upgrades[aliasKey]
	end
	return 0
end

function ClientState.getEmployeeTrayCash(): number
	local direct = currentState.employeeTrayCash
	if typeof(direct) == "number" and direct > 0 then
		return math.floor(direct)
	end
	local pending = currentState.pendingTrayCash
	if typeof(pending) == "table" then
		local sum = 0
		for _, v in pairs(pending) do
			if typeof(v) == "number" and v > 0 then
				sum += v
			end
		end
		return math.floor(sum)
	end
	return 0
end

function ClientState.getSpeedBoostCooldownRemaining(): number
	local untilVal = currentState.speedBoostCooldownUntil or 0
	if untilVal <= 0 then
		return 0
	end
	if untilVal > 1_600_000_000 then
		return math.max(0, untilVal - os.time())
	end
	if serverClockOffset ~= nil then
		local estServerNow = os.clock() + serverClockOffset
		return math.max(0, untilVal - estServerNow)
	end
	if untilVal < 120 then
		return math.max(0, untilVal)
	end
	return math.max(0, untilVal - os.clock())
end

function ClientState.getSurgeTickerText(): string
	local info = currentState.surgeInfo
	if typeof(info) == "string" and info ~= "" then
		return info
	end
	if typeof(info) == "table" then
		local tbl = info :: SurgeInfo
		if typeof(tbl.headline) == "string" and tbl.headline ~= "" then
			return tbl.headline
		end
		if typeof(tbl.label) == "string" and tbl.label ~= "" then
			return tbl.label
		end
		if typeof(tbl.title) == "string" and tbl.title ~= "" then
			return "Info Warga: " .. tbl.title
		end
		local svcName = tbl.serviceName or tbl.serviceId
		if typeof(svcName) == "string" and svcName ~= "" then
			local mult = tbl.commissionMult or tbl.commissionMultiplier or tbl.multiplier or 1
			if mult > 1.01 then
				local pct = math.floor((mult - 1) * 100 + 0.5)
				return string.format("Info Warga: %s lagi rame (+%d%%)!", svcName, pct)
			end
			return "Info Warga: " .. svcName .. " lagi banyak dicari!"
		end
	end
	return "Info Warga: Suasana kampung ramai lancar"
end

function ClientState.getActiveDisruptions(): { ActiveDisruption }
	local out: { ActiveDisruption } = {}
	local rawMap = currentState.disruptions
	if typeof(rawMap) ~= "table" then
		return out
	end

	local seenKey: { [string]: boolean } = {}
	local function pushEntry(kind: string, counterIdx: number, remSec: number?, rawItem: any)
		local upperKind = string.upper(kind)
		local dedup = upperKind .. "_" .. tostring(counterIdx)
		if seenKey[dedup] then
			return
		end
		seenKey[dedup] = true
		local label = DISRUPTION_LABELS[upperKind] or upperKind
		if typeof(rawItem) == "table" and typeof(rawItem.label) == "string" and rawItem.label ~= "" then
			label = rawItem.label
		elseif typeof(rawItem) == "table" and typeof(rawItem.displayName) == "string" and rawItem.displayName ~= "" then
			label = rawItem.displayName
		end
		local actionHint: string? = nil
		local tapsDone: number? = nil
		local tapsRequired: number? = nil
		if typeof(rawItem) == "table" then
			if typeof(rawItem.actionHint) == "string" and rawItem.actionHint ~= "" then
				actionHint = rawItem.actionHint
			end
			tapsDone = tonumber(rawItem.tapsDone)
			tapsRequired = tonumber(rawItem.tapsRequired) or tonumber(rawItem.clicksRequired)
		end
		table.insert(out, {
			kind = upperKind,
			counterIndex = counterIdx,
			label = label,
			actionHint = actionHint,
			tapsDone = tapsDone,
			tapsRequired = tapsRequired,
			remainingSec = remSec,
			raw = rawItem,
		})
	end

	for k, v in pairs(rawMap) do
		if typeof(k) == "number" and typeof(v) == "table" then
			-- Bentuk array: { { kind = "PC_STALLED", counterIndex = 1, active = true }, ... }
			local isActive = (v.active ~= false) and (v.isActive ~= false)
			local kindStr = if typeof(v.kind) == "string"
				then v.kind
				elseif typeof(v.type) == "string" then v.type
				else nil
			if isActive and kindStr and kindStr ~= "" then
				local cIdx = tonumber(v.counterIndex) or 1
				local rem = tonumber(v.remainingSec)
				pushEntry(kindStr, cIdx, rem, v)
			end
		elseif typeof(k) == "string" then
			if v == true then
				-- Bentuk map boolean: { ROUTER_DOWN = true }
				pushEntry(k, 1, nil, v)
			elseif typeof(v) == "table" then
				local isActive = (v.active ~= false) and (v.isActive ~= false)
				if isActive then
					local kindStr = if typeof(v.kind) == "string" and v.kind ~= "" then v.kind else k
					local cIdx = tonumber(v.counterIndex) or 1
					local rem = tonumber(v.remainingSec)
					pushEntry(kindStr, cIdx, rem, v)
				end
			end
		end
	end

	table.sort(out, function(a, b)
		local pa = DISRUPTION_PRIORITY[a.kind] or 99
		local pb = DISRUPTION_PRIORITY[b.kind] or 99
		if pa ~= pb then
			return pa < pb
		end
		return a.counterIndex < b.counterIndex
	end)

	return out
end

function ClientState.hasActiveDisruption(kind: string, counterIndex: number?): boolean
	local targetKind = string.upper(kind)
	for _, item in ipairs(ClientState.getActiveDisruptions()) do
		if item.kind == targetKind then
			if counterIndex == nil or item.counterIndex == counterIndex or targetKind == "ROUTER_DOWN" or targetKind == "MCB_JEGLEK" then
				return true
			end
		end
	end
	return false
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

-- === Dedicated M2 Client-to-Server Remote Helpers ===

function ClientState.requestSelectPayment(counterIndex: number, method: string)
	ClientState.fireServer(RemotesContract.ClientToServer.RequestSelectPayment, counterIndex, method)
end

function ClientState.requestAskExactCash(counterIndex: number, action: string)
	ClientState.fireServer(RemotesContract.ClientToServer.RequestAskExactCash, counterIndex, action)
end

function ClientState.requestFixMachine(kind: string, counterIndex: number?)
	ClientState.fireServer(RemotesContract.ClientToServer.RequestFixMachine, kind, counterIndex or 1)
end

function ClientState.requestExchangeCash(pointId: string, desiredDenom: number, batchCount: number, giveNotes: { [string]: number }?)
	if giveNotes ~= nil then
		ClientState.fireServer(RemotesContract.ClientToServer.RequestExchangeCash, pointId, desiredDenom, batchCount, giveNotes)
	else
		ClientState.fireServer(RemotesContract.ClientToServer.RequestExchangeCash, pointId, desiredDenom, batchCount)
	end
end

function ClientState.requestCollectTray(counterIndex: number?)
	if counterIndex ~= nil then
		ClientState.fireServer(RemotesContract.ClientToServer.RequestCollectTray, counterIndex)
	else
		ClientState.fireServer(RemotesContract.ClientToServer.RequestCollectTray)
	end
end

function ClientState.requestBuyUpgrade(upgradeId: string)
	ClientState.fireServer(RemotesContract.ClientToServer.RequestBuyUpgrade, upgradeId)
end

-- === Subscriptions ===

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

function ClientState.onMonetizationPrompt(cb: ({ [string]: any }) -> ())
	table.insert(monetizationListeners, cb)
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
		stateSync.OnClientEvent:Connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			currentState = normalizeStatePayload(payload)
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
			if typeof(payload.serverTime) == "number" then
				serverClockOffset = payload.serverTime - payload.receivedAt
			end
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
			if typeof(payload.serverTime) == "number" then
				serverClockOffset = payload.serverTime - payload.receivedAt
			end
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

	local monetRemote = ClientState.getRemote(RemotesContract.ServerToClient.PromptMonetization)
	if monetRemote then
		monetRemote.OnClientEvent:Connect(function(packet: any)
			local data = if typeof(packet) == "table" then packet else { key = tostring(packet) }
			for _, cb in ipairs(monetizationListeners) do
				cb(data)
			end
		end)
	end

	return true
end

function ClientState.requestInitialSync()
	ClientState.fireServer(RemotesContract.ClientToServer.RequestSyncState)
end

return ClientState
