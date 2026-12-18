--!strict
-- EmployeeService.luau
-- Mengelola karyawan kasir R15 otomatis (hire_kasir Lv.1 -> Counter_2, Lv.2 -> Counter_3; tidak menyentuh Counter_1 milik pemain!).
-- Melayani antrean otomatis, memotong gaji periodik secara adil, menumpuk hasil komisi ke CashTray + CashStackVisual
-- (cash_stack_small / cash_stack_big), serta mengaktifkan CollectPad.CollectPrompt & RequestCollectTray.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local PlotService = require(script.Parent.PlotService)
local EconomyService = require(script.Parent.EconomyService)
local CustomerService = require(script.Parent.CustomerService)
local DisruptionService = require(script.Parent.DisruptionService)
local WorldCycleService = require(script.Parent.WorldCycleService)
local EventService = require(script.Parent.EventService)
local MonetizationService = require(script.Parent.MonetizationService)
local AnalyticsService = require(script.Parent.AnalyticsService)

local EmployeeService = {}

export type EmployeeSlotRuntime = {
	counterIndex: number, -- 2, 3, atau 1 (saat extra_employee aktif)
	active: boolean,
	name: string,
	rigName: string,
	state: "IDLE" | "SERVING" | "PAUSED_MCB" | "PAUSED_TRAY_FULL",
	servingCustomerId: string?,
	phase: "NONE" | "PC" | "PRINT" | "FRAUD_CHECK",
	phaseEndAt: number,
	lastWageAt: number,
	lastFullWarnAt: number,
	abandonedSince: number?,
}

type PlotEmployeeState = {
	plotIndex: number,
	owner: any,
	slots: { [number]: EmployeeSlotRuntime },
}

local DEFAULT_CYCLE_SEC = 9.5
local DEFAULT_EFFICIENCY = 0.90
local DEFAULT_WAGE_AMOUNT = 1500
local DEFAULT_WAGE_INTERVAL_SEC = 60
local DEFAULT_MAX_TRAY_CASH = 180000
local TICK_SEC = 0.5
local COLLECT_RATE_LIMIT_SEC = 0.25

local EMPLOYEE_COUNTER_SLOTS: { number } = { 2, 3, 1 }
local DEFAULT_NAMES: { [number]: string } = {
	[1] = "Pak Budi (Kasir Ekstra)",
	[2] = "Mbak Sinta (Kasir 2)",
	[3] = "Mas Reza (Kasir 3)",
}

local initialized = false
local remotesFolder: Folder? = nil
local cachedExternalConfig: any? = nil
local externalConfigChecked = false

local plotStates: { [number]: PlotEmployeeState } = {}
local lastCollectAt: { [any]: number } = {}
local changedListeners: { (any, number) -> () } = {}

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function isSyntheticOwner(p: any): boolean
	return typeof(p) == "table" and p.IsSynthetic == true
end

local function getExternalConfig(): any?
	if externalConfigChecked then
		return cachedExternalConfig
	end
	externalConfigChecked = true
	local configFolder = ReplicatedStorage.Shared:FindFirstChild("Config")
	local mod = configFolder and configFolder:FindFirstChild("EmployeesConfig")
	if mod and mod:IsA("ModuleScript") then
		local ok, loaded = pcall(require, mod)
		if ok and typeof(loaded) == "table" then
			cachedExternalConfig = loaded
		end
	end
	return cachedExternalConfig
end

local function readEmployeeParams(playerData: any, counterIndex: number): {
	cycleSec: number,
	efficiency: number,
	wageAmount: number,
	wageIntervalSec: number,
	maxTrayCash: number,
	rigName: string,
	displayName: string,
}
	local ext = getExternalConfig()
	local slotIndex = counterIndex - 1 -- 1 untuk Counter_2, 2 untuk Counter_3

	local cycleSec = DEFAULT_CYCLE_SEC
	local efficiency = DEFAULT_EFFICIENCY
	local wageAmount = DEFAULT_WAGE_AMOUNT
	local wageIntervalSec = DEFAULT_WAGE_INTERVAL_SEC
	local maxTrayCash = DEFAULT_MAX_TRAY_CASH
	local rigName = "kasir_npc_default"
	local displayName = DEFAULT_NAMES[counterIndex] or ("Kasir Loket " .. tostring(counterIndex))

	if ext then
		if typeof(ext.getServiceDurationSec) == "function" then
			local upgTbl = if typeof(playerData) == "table" then playerData.upgrades else nil
			local dur = ext.getServiceDurationSec(upgTbl)
			if typeof(dur) == "number" and dur > 0 then
				cycleSec = dur
			end
		elseif typeof(ext.BaseServiceSec) == "number" then
			cycleSec = ext.BaseServiceSec
		elseif typeof(ext.ServiceDurationSec) == "number" then
			cycleSec = ext.ServiceDurationSec
		end
		if typeof(ext.CommissionEfficiency) == "number" then
			efficiency = ext.CommissionEfficiency
		elseif typeof(ext.Efficiency) == "number" then
			efficiency = ext.Efficiency
		end
		if typeof(ext.WagePerEmployee) == "number" then
			wageAmount = ext.WagePerEmployee
		elseif typeof(ext.WageAmount) == "number" then
			wageAmount = ext.WageAmount
		end
		if typeof(ext.WageIntervalSec) == "number" then
			wageIntervalSec = ext.WageIntervalSec
		end
		if typeof(ext.MaxTrayCashPerCounter) == "number" then
			maxTrayCash = ext.MaxTrayCashPerCounter
		elseif typeof(ext.MaxCashTray) == "number" then
			maxTrayCash = ext.MaxCashTray
		end

		local roles = ext.Slots or ext.Cashiers or ext.Employees or ext.Roles
		if typeof(roles) == "table" then
			local role = roles[slotIndex] or roles["kasir_" .. tostring(slotIndex)] or roles.kasir_npc_default
			if typeof(role) == "table" then
				if typeof(role.rigName) == "string" and role.rigName ~= "" then
					rigName = role.rigName
				end
				if typeof(role.displayName) == "string" and role.displayName ~= "" then
					displayName = role.displayName
				elseif typeof(role.name) == "string" and role.name ~= "" then
					displayName = role.name
				end
			end
		end
	end

	-- Fallback pengurangan durasi dari pc_level/printer_level bila ext.getServiceDurationSec tidak tersedia
	if not (ext and typeof(ext.getServiceDurationSec) == "function") then
		local upg = if typeof(playerData) == "table" then playerData.upgrades else nil
		if typeof(upg) == "table" then
			local pcLv = tonumber(upg.pc_level) or 1
			local prLv = tonumber(upg.printer_level) or 1
			local equipFactor = math.max(0.65, 1.0 - (pcLv - 1) * 0.04 - (prLv - 1) * 0.04)
			cycleSec = math.max(3.6, cycleSec * equipFactor)
		end
	end

	return {
		cycleSec = cycleSec,
		efficiency = math.clamp(efficiency, 0.5, 1.5),
		wageAmount = math.max(0, math.floor(wageAmount)),
		wageIntervalSec = math.max(20, wageIntervalSec),
		maxTrayCash = math.max(25000, math.floor(maxTrayCash)),
		rigName = rigName,
		displayName = displayName,
	}
end

local function fireFX(player: any?, kind: string, plotIndex: number, counterIndex: number, payload: { [string]: any }?)
	if not remotesFolder then
		return
	end
	if player ~= nil and not isRealPlayer(player) then
		return
	end
	local fxRemote = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.FXTrigger)
	if not fxRemote or not fxRemote:IsA("RemoteEvent") then
		return
	end
	local packet = {
		kind = kind,
		plotIndex = plotIndex,
		counterIndex = counterIndex,
		payload = payload or {},
	}
	if player then
		fxRemote:FireClient(player :: Player, packet)
	else
		fxRemote:FireAllClients(packet)
	end
end

local function notifyChanged(player: any, plotIndex: number)
	if not isRealPlayer(player) then
		return
	end
	for _, cb in ipairs(changedListeners) do
		task.spawn(cb, player, plotIndex)
	end
end

local function getHiredCount(upgrades: any): number
	if typeof(upgrades) ~= "table" then
		return 0
	end
	return math.clamp(
		math.max(tonumber(upgrades.hire_kasir) or 0, tonumber(upgrades.employee_count) or 0),
		0,
		2
	)
end

local function ensurePendingTrayMap(data: any): { [string]: number }
	if typeof(data.pendingTrayCash) ~= "table" then
		data.pendingTrayCash = { ["1"] = 0, ["2"] = 0, ["3"] = 0 }
	end
	return data.pendingTrayCash
end

local function updateCounterEmployeeAttributes(plotIndex: number, slot: EmployeeSlotRuntime)
	local cFolder = PlotService.getCounterFolder(plotIndex, slot.counterIndex)
	if not cFolder then
		return
	end
	cFolder:SetAttribute("HasEmployee", slot.active)
	cFolder:SetAttribute("EmployeeState", if slot.active then slot.state else "INACTIVE")
	cFolder:SetAttribute("EmployeeName", if slot.active then slot.name else "")
	cFolder:SetAttribute("EmployeeRigName", if slot.active then slot.rigName else "")
end

function EmployeeService.onTrayChanged(callback: (Player, number) -> ())
	table.insert(changedListeners, callback)
end

function EmployeeService.getTrayCashByCounter(plotIndex: number): { [string]: number }
	local out: { [string]: number } = { ["1"] = 0, ["2"] = 0, ["3"] = 0 }
	local pState = plotStates[plotIndex]
	if not pState then
		return out
	end
	local data = EconomyService.getPlayerData(pState.owner)
	if not data then
		return out
	end
	local trays = ensurePendingTrayMap(data)
	for cIdx = 1, 3 do
		local key = tostring(cIdx)
		out[key] = math.max(0, math.floor(tonumber(trays[key]) or 0))
	end
	return out
end

function EmployeeService.getTotalTrayCash(plotIndex: number): number
	local byCounter = EmployeeService.getTrayCashByCounter(plotIndex)
	return (byCounter["1"] or 0) + (byCounter["2"] or 0) + (byCounter["3"] or 0)
end

function EmployeeService.getSyncMetadata(plotIndex: number): {
	employeeTrayCash: number,
	pendingTrayCash: { [string]: number },
	activeEmployees: number,
}
	local byCounter = EmployeeService.getTrayCashByCounter(plotIndex)
	local total = (byCounter["1"] or 0) + (byCounter["2"] or 0) + (byCounter["3"] or 0)
	local activeCount = 0
	local pState = plotStates[plotIndex]
	if pState then
		for _, cIdx in ipairs(EMPLOYEE_COUNTER_SLOTS) do
			local slot = pState.slots[cIdx]
			if slot and slot.active then
				activeCount += 1
			end
		end
	end
	return {
		employeeTrayCash = total,
		pendingTrayCash = byCounter,
		activeEmployees = activeCount,
	}
end

function EmployeeService.getActiveEmployeeCount(plotIndex: number?): number
	local total = 0
	if typeof(plotIndex) == "number" then
		local pState = plotStates[plotIndex]
		if pState then
			for _, cIdx in ipairs(EMPLOYEE_COUNTER_SLOTS) do
				local slot = pState.slots[cIdx]
				if slot and slot.active then
					total += 1
				end
			end
		end
		return total
	end
	for _, pState in pairs(plotStates) do
		for _, cIdx in ipairs(EMPLOYEE_COUNTER_SLOTS) do
			local slot = pState.slots[cIdx]
			if slot and slot.active then
				total += 1
			end
		end
	end
	return total
end

function EmployeeService.flushAllTraysDirectToCash(owner: any, plotIndex: number): number
	local data = EconomyService.getPlayerData(owner)
	if not data then
		return 0
	end
	local trays = ensurePendingTrayMap(data)
	local swept = 0
	for cIdx = 1, 3 do
		local key = tostring(cIdx)
		local amt = math.max(0, math.floor(tonumber(trays[key]) or 0))
		if amt > 0 then
			trays[key] = 0
			swept += amt
			PlotService.setCashTrayVisual(plotIndex, cIdx, 0)
		end
	end
	if swept > 0 then
		data.cash += swept
		data.lifetimeCommission += swept
		EconomyService.setPlayerMeta(owner, { employeeTrayCash = 0 })
		EconomyService.refreshLeaderstats(owner)
		notifyChanged(owner, plotIndex)
	end
	return swept
end

function EmployeeService.syncPlotEmployees(plotIndex: number, owner: any)
	local pState = plotStates[plotIndex]
	if not pState then
		EmployeeService.registerPlot(plotIndex, owner)
		pState = plotStates[plotIndex]
	end
	if not pState then
		return
	end

	local data = EconomyService.getPlayerData(owner)
	if not data then
		return
	end

	local hasExtraPass = MonetizationService.hasPass(owner, "extra_employee")
	local hasAutoCollect = MonetizationService.hasPass(owner, "auto_collect")
	if hasAutoCollect then
		EmployeeService.flushAllTraysDirectToCash(owner, plotIndex)
	end

	local desiredActive = EconomyService.getEffectiveEmployeeCount(owner)
	local trays = ensurePendingTrayMap(data)
	local activeCount = 0
	local assignedSoFar = 0

	for _, cIdx in ipairs(EMPLOYEE_COUNTER_SLOTS) do
		local canStaffCounter = PlotService.isCounterUnlocked(data.upgrades, cIdx)
		if cIdx == 1 and not hasExtraPass then
			canStaffCounter = false
		end
		local shouldBeActive = false
		if canStaffCounter and assignedSoFar < desiredActive then
			shouldBeActive = true
			assignedSoFar += 1
		end
		local params = readEmployeeParams(data, cIdx)
		local slot = pState.slots[cIdx]
		if not slot then
			slot = {
				counterIndex = cIdx,
				active = false,
				name = params.displayName,
				rigName = params.rigName,
				state = "IDLE",
				servingCustomerId = nil,
				phase = "NONE",
				phaseEndAt = 0,
				lastWageAt = os.clock(),
				lastFullWarnAt = 0,
				abandonedSince = nil,
			}
			pState.slots[cIdx] = slot
		end

		slot.name = if cIdx == 1 then DEFAULT_NAMES[1] else params.displayName
		slot.rigName = params.rigName

		if shouldBeActive and not slot.active then
			slot.active = true
			slot.state = "IDLE"
			slot.abandonedSince = nil
			slot.lastWageAt = os.clock()
		elseif not shouldBeActive and slot.active then
			if slot.servingCustomerId ~= nil then
				local cust = CustomerService.getCounterCustomer(plotIndex, cIdx)
				if cust and cust.id == slot.servingCustomerId then
					if cust.state == "PROCESSING_PC" then
						CustomerService.setCustomerState(plotIndex, cust.id, "WAITING_INPUT")
					elseif cust.state == "PRINTING_RECEIPT" then
						CustomerService.setCustomerState(plotIndex, cust.id, "READY_TO_PRINT")
					end
				end
				PlotService.setPrinterVisualState(plotIndex, cIdx, "ok")
			end
			slot.active = false
			slot.state = "IDLE"
			slot.servingCustomerId = nil
			slot.phase = "NONE"
			slot.abandonedSince = nil
		end

		if slot.active then
			activeCount += 1
		end
		updateCounterEmployeeAttributes(plotIndex, slot)

		local trayAmt = math.max(0, math.floor(tonumber(trays[tostring(cIdx)]) or 0))
		PlotService.setCashTrayVisual(plotIndex, cIdx, trayAmt)
	end

	local plot = PlotService.getPlotModel(plotIndex)
	if plot then
		plot:SetAttribute("ActiveEmployeeCount", activeCount)
	end

	if activeCount > 0 then
		CustomerService.promoteQueue(plotIndex)
	end
end

local function deductWageSafe(owner: any, amount: number): boolean
	if amount <= 0 then
		return true
	end
	local econAny = EconomyService :: any
	if typeof(econAny.deductEmployeeWage) == "function" then
		local ok, res = pcall(econAny.deductEmployeeWage, owner, amount)
		if ok then
			return res ~= false
		end
	end
	local data = EconomyService.getPlayerData(owner)
	if not data then
		return false
	end
	local paid = math.min(data.cash, amount)
	if paid > 0 then
		data.cash -= paid
	end
	return true
end

local function computeEmployeePayout(owner: any, data: any, order: any, efficiency: number): (number, number)
	local plotExpand = tonumber(data.upgrades and data.upgrades.plot_expand) or 0
	local expandCfg = (UpgradesConfig :: any).plot_expand
	local expandTier = expandCfg and expandCfg.tiers and (expandCfg.tiers[plotExpand] or expandCfg.tiers[0])
	local branchMult = (expandTier and expandTier.commissionMult) or 1.0
	local rebirthMult = EconomyService.getRebirthMultiplier(tonumber(data.rebirthCount) or 0)
	local surgeMult = WorldCycleService.getServiceCommissionMultiplier(order.serviceId)
	local boostMult, _ = EconomyService.getActiveBoostMultiplier(owner)
	local passKomisiMult = EconomyService.getPassCommissionMultiplier(owner)
	local eventCommMult = EventService.getCommissionMult()
	local eventTipMult = EventService.getTipMult()

	local baseComm = tonumber(order.baseCommission) or 2500
	local commission = math.floor(
		baseComm * branchMult * rebirthMult * surgeMult * boostMult * passKomisiMult * eventCommMult * efficiency
	)
	local tip = math.floor(baseComm * 0.14 * rebirthMult * eventTipMult)
	return math.max(1000, commission), math.max(0, tip)
end

local function completeEmployeePayoutForCustomer(
	pState: PlotEmployeeState,
	slot: EmployeeSlotRuntime,
	owner: any,
	data: any,
	params: any,
	trays: { [string]: number },
	trayKey: string,
	currentTray: number,
	autoCollectOwned: boolean,
	customer: any
)
	local plotIndex = pState.plotIndex
	local cIdx = slot.counterIndex
	local commission, tip = computeEmployeePayout(owner, data, customer.order, params.efficiency)
	local totalEarned = commission + tip
	local econAny = EconomyService :: any
	local newTray = 0

	if autoCollectOwned then
		-- Perk auto_collect: setor langsung ke data.cash tanpa tertahan di nampan!
		if currentTray > 0 then
			trays[trayKey] = 0
			totalEarned += currentTray
		end
		data.cash += totalEarned
		data.lifetimeCommission += totalEarned
		EconomyService.setPlayerMeta(owner, { employeeTrayCash = EmployeeService.getTotalTrayCash(plotIndex) })
		EconomyService.refreshLeaderstats(owner)
		PlotService.setCashTrayVisual(plotIndex, cIdx, 0)
		fireFX(owner, "tray_collected", plotIndex, cIdx, {
			amount = totalEarned,
			autoCollected = true,
		})
		AnalyticsService.logEconomy(
			owner,
			"Source",
			"Rupiah",
			math.max(1, totalEarned),
			data.cash,
			"TransactionPayout",
			customer.order.serviceId,
			{ method = "employee_auto_collect", isVIP = customer.order.isVIP == true }
		)
	else
		if typeof(econAny.addEmployeeTrayCash) == "function" then
			econAny.addEmployeeTrayCash(owner, cIdx, totalEarned)
			newTray = math.max(0, math.floor(tonumber(trays[trayKey]) or 0))
		else
			newTray = math.min(params.maxTrayCash, currentTray + totalEarned)
			trays[trayKey] = newTray
		end
		PlotService.setCashTrayVisual(plotIndex, cIdx, newTray)
	end

	data.reputation += 1
	PlotService.setPrinterVisualState(plotIndex, cIdx, "ok")

	AnalyticsService.logCustom(owner, "transaction_completed", totalEarned, {
		serviceId = customer.order.serviceId,
		isEmployee = true,
		autoCollected = autoCollectOwned,
	})

	fireFX(nil, "dotmatrix_done", plotIndex, cIdx, {
		customerId = customer.id,
		isEmployee = true,
	})
	fireFX(nil, "handover", plotIndex, cIdx, {
		customerId = customer.id,
		commission = commission,
		tip = tip,
		manualBonus = 0,
		totalCashEarned = totalEarned,
		reputationGain = 1,
		isEmployee = true,
	})

	CustomerService.completeCounterCustomer(plotIndex, cIdx, customer.id)
	slot.servingCustomerId = nil
	slot.phase = "NONE"
	slot.state = "IDLE"
	slot.abandonedSince = nil
	updateCounterEmployeeAttributes(plotIndex, slot)
	notifyChanged(owner, plotIndex)
end

local function stepSlot(pState: PlotEmployeeState, slot: EmployeeSlotRuntime, now: number)
	if not slot.active then
		return
	end
	local owner = pState.owner
	local data = EconomyService.getPlayerData(owner)
	if not data then
		return
	end

	local plotIndex = pState.plotIndex
	local cIdx = slot.counterIndex
	local params = readEmployeeParams(data, cIdx)
	local trays = ensurePendingTrayMap(data)
	local trayKey = tostring(cIdx)
	local currentTray = math.max(0, math.floor(tonumber(trays[trayKey]) or 0))

	-- 1. Potong gaji periodik secara adil (tidak memotong saat mode ISTIRAHAT)
	if not PlotService.isRestMode(plotIndex) and (now - slot.lastWageAt) >= params.wageIntervalSec then
		slot.lastWageAt = now
		if params.wageAmount > 0 and data.cash >= params.wageAmount then
			deductWageSafe(owner, params.wageAmount)
			notifyChanged(owner, plotIndex)
		end
	end

	-- 2. Jeda jika MCB listrik padam
	if DisruptionService.isDisruptionActive(plotIndex, "MCB_JEGLEK") then
		if slot.state ~= "PAUSED_MCB" then
			slot.state = "PAUSED_MCB"
			updateCounterEmployeeAttributes(plotIndex, slot)
		end
		return
	end

	-- 3. Auto-Collect GamePass (atau pembersihan otomatis nampan penuh pada plot stres sintetis)
	local autoCollectOwned = MonetizationService.hasPass(owner, "auto_collect")
	if autoCollectOwned and currentTray > 0 then
		trays[trayKey] = 0
		data.cash += currentTray
		data.lifetimeCommission += currentTray
		currentTray = 0
		PlotService.setCashTrayVisual(plotIndex, cIdx, 0)
		EconomyService.setPlayerMeta(owner, { employeeTrayCash = EmployeeService.getTotalTrayCash(plotIndex) })
		EconomyService.refreshLeaderstats(owner)
		notifyChanged(owner, plotIndex)
	elseif isSyntheticOwner(owner) and currentTray >= params.maxTrayCash then
		trays[trayKey] = 0
		data.cash += currentTray
		data.lifetimeCommission += currentTray
		currentTray = 0
		PlotService.setCashTrayVisual(plotIndex, cIdx, 0)
	end

	-- 4. Jeda jika nampan kas sudah penuh
	if currentTray >= params.maxTrayCash then
		if slot.state ~= "PAUSED_TRAY_FULL" then
			slot.state = "PAUSED_TRAY_FULL"
			updateCounterEmployeeAttributes(plotIndex, slot)
		end
		if now - slot.lastFullWarnAt >= 45 then
			slot.lastFullWarnAt = now
			EconomyService.sendToast(
				owner,
				"info",
				string.format("Nampan kas Loket %d penuh (%s)! Ambil dulu di CollectPad ya!", cIdx, FormatUtil.formatRupiah(currentTray))
			)
		end
		return
	end

	local customer, rt = CustomerService.getCounterCustomer(plotIndex, cIdx)
	if not customer or not rt then
		slot.servingCustomerId = nil
		slot.phase = "NONE"
		slot.abandonedSince = nil
		if slot.state ~= "IDLE" then
			slot.state = "IDLE"
			updateCounterEmployeeAttributes(plotIndex, slot)
		end
		return
	end

	-- Jika pelanggan baru tiba di counter dalam status WAITING_INPUT -> mulai layani otomatis!
	-- Jika pelanggan terbengkalai di fase manual (>= 15 dtk tanpa pemilik di belakang kasir), kasir mengambil alih.
	if slot.servingCustomerId ~= customer.id then
		if customer.state == "WAITING_INPUT" then
			slot.abandonedSince = nil
		elseif
			customer.state == "CASH_HANDLING"
			or customer.state == "AWAITING_PAYMENT"
			or customer.state == "READY_TO_PRINT"
			or customer.state == "READY_HANDOVER"
		then
			if isRealPlayer(owner) and not PlotService.isPlayerBehindOwnCounter(owner, cIdx) then
				if not slot.abandonedSince then
					slot.abandonedSince = now
				end
				if (now - (slot.abandonedSince :: number)) >= 15.0 then
					slot.abandonedSince = nil
					if customer.state == "READY_HANDOVER" then
						completeEmployeePayoutForCustomer(
							pState,
							slot,
							owner,
							data,
							params,
							trays,
							trayKey,
							currentTray,
							autoCollectOwned,
							customer
						)
						return
					end
					local printDur = math.max(1.2, params.cycleSec * 0.45)
					slot.servingCustomerId = customer.id
					slot.state = "SERVING"
					slot.phase = "PRINT"
					slot.phaseEndAt = now + printDur
					updateCounterEmployeeAttributes(plotIndex, slot)
					CustomerService.setCustomerState(plotIndex, customer.id, "PRINTING_RECEIPT")
					PlotService.setPrinterVisualState(plotIndex, cIdx, "printing")
					fireFX(nil, "dotmatrix_start", plotIndex, cIdx, {
						customerId = customer.id,
						duration = printDur,
						loketName = data.loketName,
						isEmployee = true,
					})
					return
				end
			else
				slot.abandonedSince = nil
			end
			return
		else
			slot.abandonedSince = nil
			return
		end
		slot.servingCustomerId = customer.id
		slot.state = "SERVING"
		updateCounterEmployeeAttributes(plotIndex, slot)

		if rt.isFraud then
			slot.phase = "FRAUD_CHECK"
			slot.phaseEndAt = now + 2.0
			return
		end

		local routerSlow = if DisruptionService.isDisruptionActive(plotIndex, "ROUTER_DOWN") then 1.5 else 1.0
		local pcDur = math.max(1.8, params.cycleSec * 0.55 * routerSlow)
		slot.phase = "PC"
		slot.phaseEndAt = now + pcDur
		customer.idpelVerified = true
		customer.billCountMatched = true
		CustomerService.setCustomerState(plotIndex, customer.id, "PROCESSING_PC")
		return
	end

	-- Jika pemain manusia mengambil alih Counter_1 secara manual saat kasir ekstra sedang melayani, lepas ke pemain
	if cIdx == 1 and not isSyntheticOwner(owner) and slot.servingCustomerId == customer.id then
		if slot.phase == "PC" and customer.state ~= "PROCESSING_PC" then
			slot.servingCustomerId = nil
			slot.phase = "NONE"
			slot.state = "IDLE"
			updateCounterEmployeeAttributes(plotIndex, slot)
			return
		elseif slot.phase == "PRINT" and customer.state ~= "PRINTING_RECEIPT" then
			slot.servingCustomerId = nil
			slot.phase = "NONE"
			slot.state = "IDLE"
			updateCounterEmployeeAttributes(plotIndex, slot)
			return
		end
	end

	if now < slot.phaseEndAt then
		return
	end

	-- Transisi antar fase auto-serve
	if slot.phase == "FRAUD_CHECK" then
		CustomerService.rejectCounterCustomer(plotIndex, cIdx, customer.id, true)
		data.reputation += 1
		slot.servingCustomerId = nil
		slot.phase = "NONE"
		slot.state = "IDLE"
		updateCounterEmployeeAttributes(plotIndex, slot)
		EconomyService.sendToast(
			owner,
			"info",
			string.format("%s sigap menolak penipu kasbon! (+1 Reputasi)", slot.name)
		)
		notifyChanged(owner, plotIndex)
	elseif slot.phase == "PC" then
		local printDur = math.max(1.2, params.cycleSec * 0.45)
		slot.phase = "PRINT"
		slot.phaseEndAt = now + printDur
		CustomerService.setCustomerState(plotIndex, customer.id, "PRINTING_RECEIPT")
		PlotService.setPrinterVisualState(plotIndex, cIdx, "printing")
		fireFX(nil, "dotmatrix_start", plotIndex, cIdx, {
			customerId = customer.id,
			duration = printDur,
			loketName = data.loketName,
			isEmployee = true,
		})
	elseif slot.phase == "PRINT" then
		completeEmployeePayoutForCustomer(
			pState,
			slot,
			owner,
			data,
			params,
			trays,
			trayKey,
			currentTray,
			autoCollectOwned,
			customer
		)
	end
end

function EmployeeService.collectTray(player: Player, counterIndex: any?, fromWorldPrompt: boolean?): (boolean, number, string?)
	local now = os.clock()
	local last = lastCollectAt[player] or 0
	if now - last < COLLECT_RATE_LIMIT_SEC then
		return false, 0, nil
	end
	lastCollectAt[player] = now

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		return false, 0, "Kamu belum memiliki loket."
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false, 0, "Data pemain tidak ditemukan."
	end

	-- Tentukan target counter (spesifik 1..3 atau 0/nil = kumpulkan seluruh nampan kasir di loket sendiri)
	local targetCounters: { number } = {}
	if counterIndex == nil or counterIndex == 0 then
		local insideOk, insideErr = PlotService.isPlayerInsideOwnPlot(player, 52)
		if not insideOk then
			return false, 0, insideErr or "Kembali ke area loketmu dulu untuk mengambil uang kasir!"
		end
		targetCounters = { 1, 2, 3 }
	else
		if typeof(counterIndex) ~= "number" or counterIndex ~= counterIndex or math.floor(counterIndex) ~= counterIndex or counterIndex < 1 or counterIndex > 3 then
			return false, 0, "Nomor loket nampan kas tidak valid."
		end
		if fromWorldPrompt then
			local nearOk, nearErr = PlotService.isPlayerNearPlotAnchor(player, "CollectPad", 14.5, counterIndex)
			if not nearOk then
				return false, 0, nearErr or "Dekati CollectPad Loket " .. tostring(counterIndex) .. " dulu!"
			end
		else
			local insideOk, insideErr = PlotService.isPlayerInsideOwnPlot(player, 52)
			if not insideOk then
				return false, 0, insideErr or "Kembali ke area loketmu dulu untuk mengambil uang kasir!"
			end
		end
		targetCounters = { counterIndex }
	end

	local trays = ensurePendingTrayMap(data)
	local totalCollected = 0
	local primaryCounter = targetCounters[1] or 2
	local econAny = EconomyService :: any

	if typeof(econAny.collectEmployeeTrayCash) == "function" then
		local targetArg: number? = if #targetCounters == 1 then targetCounters[1] else nil
		local collected, collectErr = econAny.collectEmployeeTrayCash(player, targetArg)
		if (collected or 0) <= 0 then
			return false, 0, collectErr or "Belum ada uang komisi kasir di nampan."
		end
		totalCollected = collected
		for _, cIdx in ipairs(targetCounters) do
			PlotService.setCashTrayVisual(plotIndex, cIdx, math.max(0, math.floor(tonumber(trays[tostring(cIdx)]) or 0)))
		end
	else
		for _, cIdx in ipairs(targetCounters) do
			local key = tostring(cIdx)
			local amt = math.max(0, math.floor(tonumber(trays[key]) or 0))
			if amt > 0 then
				trays[key] = 0
				totalCollected += amt
				primaryCounter = cIdx
				PlotService.setCashTrayVisual(plotIndex, cIdx, 0)
			end
		end

		if totalCollected <= 0 then
			return false, 0, "Belum ada uang komisi kasir di nampan."
		end

		-- Transfer atomik ke saldo pemilik loket
		data.cash += totalCollected
		data.lifetimeCommission += totalCollected
	end

	if fromWorldPrompt then
		lastCollectAt[player] = os.clock() + 0.35
	end

	fireFX(player, "tray_collected", plotIndex, primaryCounter, {
		amount = totalCollected,
	})
	EconomyService.sendToast(
		player,
		"success",
		string.format("+%s komisi kasir berhasil diambil ke saldo!", FormatUtil.formatRupiah(totalCollected))
	)
	notifyChanged(player, plotIndex)
	return true, totalCollected, nil
end

local function bindCollectPrompts(plotIndex: number)
	for cIdx = 1, 3 do
		local collectPad = PlotService.getAnchorPart(plotIndex, "CollectPad", cIdx)
		if not collectPad then
			continue
		end
		local prompt = collectPad:FindFirstChild("CollectPrompt") :: ProximityPrompt?
		if not prompt then
			local newPrompt = Instance.new("ProximityPrompt")
			newPrompt.Name = "CollectPrompt"
			newPrompt.ActionText = "Ambil Komisi Kasir"
			newPrompt.ObjectText = "Nampan Kas Karyawan"
			newPrompt.KeyboardKeyCode = Enum.KeyCode.E
			newPrompt.HoldDuration = 0
			newPrompt.MaxActivationDistance = 8.5
			newPrompt.ClickablePrompt = false
			newPrompt.RequiresLineOfSight = false
			newPrompt.Enabled = false
			newPrompt.Parent = collectPad
			prompt = newPrompt
		end

		if prompt and prompt:GetAttribute("EmployeeBound") ~= true then
			prompt:SetAttribute("EmployeeBound", true)
			prompt.ClickablePrompt = false
			prompt.Triggered:Connect(function(triggerPlayer: Player)
				if PlotService.getPlotOwner(plotIndex) ~= triggerPlayer then
					return
				end
				local ok, _, err = EmployeeService.collectTray(triggerPlayer, cIdx, true)
				if not ok and err then
					EconomyService.sendToast(triggerPlayer, "info", err)
				end
			end)
		end
	end
end

function EmployeeService.registerPlot(plotIndex: number, owner: any)
	if plotStates[plotIndex] and plotStates[plotIndex].owner == owner then
		EmployeeService.syncPlotEmployees(plotIndex, owner)
		return
	end
	plotStates[plotIndex] = {
		plotIndex = plotIndex,
		owner = owner,
		slots = {},
	}
	bindCollectPrompts(plotIndex)
	EmployeeService.syncPlotEmployees(plotIndex, owner)
end

function EmployeeService.unregisterPlot(plotIndex: number)
	local pState = plotStates[plotIndex]
	if pState then
		lastCollectAt[pState.owner] = nil
		for _, cIdx in ipairs(EMPLOYEE_COUNTER_SLOTS) do
			local cFolder = PlotService.getCounterFolder(plotIndex, cIdx)
			if cFolder then
				cFolder:SetAttribute("HasEmployee", false)
				cFolder:SetAttribute("EmployeeState", "INACTIVE")
				cFolder:SetAttribute("EmployeeName", "")
				cFolder:SetAttribute("EmployeeRigName", "")
			end
			PlotService.setCashTrayVisual(plotIndex, cIdx, 0)
		end
	end
	local plot = PlotService.getPlotModel(plotIndex)
	if plot then
		plot:SetAttribute("ActiveEmployeeCount", 0)
	end
	plotStates[plotIndex] = nil
end

function EmployeeService.init(remotes: Folder)
	if initialized then
		return
	end
	initialized = true
	remotesFolder = remotes

	for plotIndex = 1, 6 do
		bindCollectPrompts(plotIndex)
	end

	task.spawn(function()
		while true do
			task.wait(TICK_SEC)
			local now = os.clock()
			for _, pState in pairs(plotStates) do
				if not pState.owner.Parent then
					continue
				end
				for _, cIdx in ipairs(EMPLOYEE_COUNTER_SLOTS) do
					local slot = pState.slots[cIdx]
					if slot and slot.active then
						stepSlot(pState, slot, now)
					end
				end
			end
		end
	end)
end

return EmployeeService
