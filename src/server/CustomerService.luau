--!strict
-- CustomerService.luau
-- State machine antrean pelanggan 100% DATA-ONLY di server (nol Humanoid, nol PathfindingService).
-- Mengirim CustomerSpawned / CustomerUpdated / CustomerRemoved ringan ke client untuk dirender via object pool.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local PlotService = require(script.Parent.PlotService)
local EconomyService = require(script.Parent.EconomyService)

local CustomerService = {}

type PlotCustomerRuntime = {
	record: Types.CustomerRecord,
	archetypeTipMult: number,
	usedManualIdpel: boolean,
	arriveAt: number?,
	removeAt: number?,
	lastPatienceBroadcastAt: number,
}

type PlotQueueState = {
	plotIndex: number,
	owner: Player,
	customers: { [string]: PlotCustomerRuntime },
	queueOrder: { string },
	counterCustomerId: { [number]: string? },
	nextSpawnAt: number,
	seq: number,
	spawnedCount: number,
}

local plotQueues: { [number]: PlotQueueState } = {}
local remotesFolder: Folder? = nil
local rng = Random.new()

local function fireAll(remoteName: string, payload: any)
	if not remotesFolder then
		return
	end
	local remote = remotesFolder:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireAllClients(payload)
	end
end

local function fireOne(player: Player, remoteName: string, payload: any)
	if not remotesFolder then
		return
	end
	local remote = remotesFolder:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireClient(player, payload)
	end
end

local function serializeRecord(plotIndex: number, rec: Types.CustomerRecord): { [string]: any }
	return {
		plotIndex = plotIndex,
		id = rec.id,
		archetypeId = rec.archetypeId,
		displayName = rec.displayName,
		greeting = rec.greeting,
		state = rec.state,
		nodeType = rec.nodeType,
		nodeIndex = rec.nodeIndex,
		counterIndex = rec.counterIndex,
		patience = rec.patience,
		patienceMax = rec.patienceMax,
		drainRatePerSec = rec.drainRatePerSec,
		order = {
			serviceId = rec.order.serviceId,
			idpel = rec.order.idpel,
			billCount = rec.order.billCount,
			unitAmount = rec.order.unitAmount,
			totalBill = rec.order.totalBill,
			baseCommission = rec.order.baseCommission,
			paymentMethod = rec.order.paymentMethod,
			paidAmount = rec.order.paidAmount,
			expectedChange = rec.order.expectedChange,
			isVIP = rec.order.isVIP,
		},
		idpelVerified = rec.idpelVerified,
		billCountMatched = rec.billCountMatched,
		createdAt = rec.createdAt,
		serverTime = os.clock(),
	}
end

local function computeWalkSeconds(plot: Model?, fromName: string, toPart: BasePart?): number
	if not plot or not toPart then
		return 2.0
	end
	local fromPart = plot:FindFirstChild(fromName)
	if fromPart and fromPart:IsA("BasePart") then
		local dist = (toPart.Position - fromPart.Position).Magnitude
		return math.clamp(dist / CustomersConfig.WalkSpeedStudsPerSec, 0.8, 3.2)
	end
	return 2.0
end

local function getCustomerSpot(plot: Model?, counterIndex: number): BasePart?
	if not plot then
		return nil
	end
	local counters = plot:FindFirstChild("Counters")
	if not counters then
		return nil
	end
	local cFolder = counters:FindFirstChild("Counter_" .. tostring(counterIndex))
	if not cFolder then
		return nil
	end
	local spot = cFolder:FindFirstChild("CustomerSpot")
	if spot and spot:IsA("BasePart") then
		return spot
	end
	return nil
end

local function getQueueNodePart(plot: Model?, nodeIndex: number): BasePart?
	if not plot then
		return nil
	end
	local qFolder = plot:FindFirstChild("QueueNodes")
	if not qFolder then
		return nil
	end
	local part = qFolder:FindFirstChild(string.format("QueueNode_%02d", nodeIndex))
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

local function pickArchetype(): CustomersConfig.ArchetypeConfig
	local totalWeight = 0
	for _, id in ipairs(CustomersConfig.ArchetypeOrder) do
		totalWeight += CustomersConfig.Archetypes[id].weight
	end
	local roll = rng:NextNumber(0, totalWeight)
	local acc = 0
	for _, id in ipairs(CustomersConfig.ArchetypeOrder) do
		local arch = CustomersConfig.Archetypes[id]
		acc += arch.weight
		if roll <= acc then
			return arch
		end
	end
	return CustomersConfig.Archetypes.ibu_token
end

local function generateIdpel(prefix: string, totalLength: number): string
	local chars = { prefix }
	local remaining = math.max(4, totalLength - #prefix)
	for _ = 1, remaining do
		table.insert(chars, tostring(rng:NextInteger(0, 9)))
	end
	return table.concat(chars, "")
end

local function chooseRealisticPayment(totalBill: number, drawerStock: Types.DrawerStock): (number, number)
	-- Daftar kandidat nominal pembayaran realistis (>= totalBill)
	local candidates: { number } = {}
	local function addCandidate(val: number)
		if val >= totalBill then
			for _, existing in ipairs(candidates) do
				if existing == val then
					return
				end
			end
			table.insert(candidates, val)
		end
	end

	-- Kandidat wajar: pembulatan 10k, 20k, 50k, 100k ke atas
	local ceil10 = math.ceil(totalBill / 10000) * 10000
	local ceil20 = math.ceil(totalBill / 20000) * 20000
	local ceil50 = math.ceil(totalBill / 50000) * 50000
	local ceil100 = math.ceil(totalBill / 100000) * 100000

	addCandidate(ceil50)
	addCandidate(ceil100)
	addCandidate(ceil20)
	addCandidate(ceil10)
	if totalBill + 10000 <= ceil50 then
		addCandidate(totalBill + 10000)
	end
	if totalBill + 5000 <= ceil50 then
		addCandidate(totalBill + 5000)
	end

	-- Acak kandidat yang punya kembalian > 0 dan valid terhadap drawerStock saat ini (anti-softlock M1)
	local validWithChange: { number } = {}
	for _, paid in ipairs(candidates) do
		local change = paid - totalBill
		if change > 0 and change <= 95000 and EconomyService.canMakeChange(drawerStock, change) then
			table.insert(validWithChange, paid)
		end
	end

	if #validWithChange > 0 then
		local picked = validWithChange[rng:NextInteger(1, #validWithChange)]
		return picked, picked - totalBill
	end

	-- Fallback M1 jika uang receh sedang tipis: pelanggan membawa uang pas
	return totalBill, 0
end

local function pickUnlockedM1Service(
	playerData: Types.PlayerData,
	arch: CustomersConfig.ArchetypeConfig
): TransactionsConfig.ServiceConfig
	local allowed: { TransactionsConfig.ServiceConfig } = {}
	local allowedMap: { [string]: TransactionsConfig.ServiceConfig } = {}

	for _, svcId in ipairs(CustomersConfig.Milestone1Services) do
		local svc = TransactionsConfig.Services[svcId]
		if svc and svc.enabled and playerData.reputation >= svc.minReputation and playerData.upgrades.plot_expand >= svc.minPlotExpand then
			table.insert(allowed, svc)
			allowedMap[svcId] = svc
		end
	end

	-- Prioritaskan layanan favorit archetype bila sudah terbuka
	for _, prefId in ipairs(arch.preferredServices) do
		if allowedMap[prefId] and rng:NextNumber() < 0.72 then
			return allowedMap[prefId]
		end
	end

	return allowed[rng:NextInteger(1, #allowed)]
end

local function generateOrder(
	playerData: Types.PlayerData,
	arch: CustomersConfig.ArchetypeConfig,
	isFirstCustomer: boolean
): Types.TransactionOrder
	-- Pelanggan pertama dibuat jelas, ramah HP, kembalian bulat, dan cepat memicu upgrade pertama (<30-45 dtk)
	if isFirstCustomer then
		local svc = TransactionsConfig.Services.token_listrik
		local unitAmount = 20000
		local billCount = 1
		local totalBill = unitAmount * billCount
		local paidAmount = 50000
		local expectedChange = 30000
		if not EconomyService.canMakeChange(playerData.drawerStock, expectedChange) then
			paidAmount = totalBill
			expectedChange = 0
		end
		return {
			serviceId = "token_listrik",
			idpel = generateIdpel(svc.idpelPrefix, svc.idpelLength),
			billCount = billCount,
			unitAmount = unitAmount,
			totalBill = totalBill,
			baseCommission = svc.commissionPerUnit * billCount,
			paymentMethod = "cash",
			paidAmount = paidAmount,
			expectedChange = expectedChange,
			isVIP = false,
		}
	end

	local svc = pickUnlockedM1Service(playerData, arch)
	local unitAmount = svc.unitAmounts[rng:NextInteger(1, #svc.unitAmounts)]

	local billCount = svc.minBills
	if svc.maxBills > svc.minBills and rng:NextNumber() < arch.multiBillChance then
		billCount = rng:NextInteger(svc.minBills + 1, svc.maxBills)
	end

	local totalBill = unitAmount * billCount
	local paidAmount, expectedChange = chooseRealisticPayment(totalBill, playerData.drawerStock)

	return {
		serviceId = svc.id :: Types.ServiceId,
		idpel = generateIdpel(svc.idpelPrefix, svc.idpelLength),
		billCount = billCount,
		unitAmount = unitAmount,
		totalBill = totalBill,
		baseCommission = svc.commissionPerUnit * billCount,
		paymentMethod = "cash",
		paidAmount = paidAmount,
		expectedChange = expectedChange,
		isVIP = false,
	}
end

local function updateCounterPrompt(qState: PlotQueueState, counterIndex: number)
	local cId = qState.counterCustomerId[counterIndex]
	if not cId then
		PlotService.setCounterPromptStatus(qState.plotIndex, counterIndex, false, "Loket 1 (Menunggu pelanggan...)")
		return
	end
	local rt = qState.customers[cId]
	if not rt then
		PlotService.setCounterPromptStatus(qState.plotIndex, counterIndex, false, "Loket 1")
		return
	end
	local st = rt.record.state
	local svc = TransactionsConfig.Services[rt.record.order.serviceId]
	local svcLabel = if svc then svc.shortLabel else "PPOB"
	if st == "WAITING_INPUT" or st == "CASH_HANDLING" or st == "READY_TO_PRINT" or st == "READY_HANDOVER" then
		PlotService.setCounterPromptStatus(
			qState.plotIndex,
			counterIndex,
			true,
			string.format("%s — %s", rt.record.displayName, svcLabel)
		)
	else
		PlotService.setCounterPromptStatus(qState.plotIndex, counterIndex, false, rt.record.displayName .. " sedang berjalan...")
	end
end

local function promoteNextInQueue(qState: PlotQueueState)
	if qState.counterCustomerId[1] ~= nil then
		return
	end
	if #qState.queueOrder == 0 then
		updateCounterPrompt(qState, 1)
		return
	end

	local nextId = table.remove(qState.queueOrder, 1) :: string
	local rt = qState.customers[nextId]
	if not rt then
		promoteNextInQueue(qState)
		return
	end

	qState.counterCustomerId[1] = nextId
	rt.record.nodeType = "counter"
	rt.record.nodeIndex = 1
	rt.record.counterIndex = 1
	rt.record.state = "APPROACHING_COUNTER"
	rt.arriveAt = os.clock() + 1.15
	fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, rt.record))

	-- Geser maju seluruh sisa antrean
	for idx, queuedId in ipairs(qState.queueOrder) do
		local qRt = qState.customers[queuedId]
		if qRt then
			qRt.record.nodeType = "queue"
			qRt.record.nodeIndex = idx
			fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, qRt.record))
		end
	end
	updateCounterPrompt(qState, 1)
end

local function spawnCustomerForPlot(qState: PlotQueueState)
	local playerData = EconomyService.getPlayerData(qState.owner)
	if not playerData then
		return
	end

	local hasFreeCounter = qState.counterCustomerId[1] == nil
	if not hasFreeCounter and #qState.queueOrder >= CustomersConfig.MaxStandingQueue then
		return
	end

	qState.seq += 1
	qState.spawnedCount += 1
	local isFirst = qState.spawnedCount == 1
	local arch = if isFirst then CustomersConfig.Archetypes.ibu_token else pickArchetype()
	local displayName = arch.displayNames[rng:NextInteger(1, #arch.displayNames)]
	local greeting = arch.greetings[rng:NextInteger(1, #arch.greetings)]
	local order = generateOrder(playerData, arch, isFirst)

	local acTier = UpgradesConfig.ac_level.tiers[playerData.upgrades.ac_level] or UpgradesConfig.ac_level.tiers[0]
	local patienceMax = if isFirst then 110 else rng:NextInteger(arch.patienceMin, arch.patienceMax)
	local drainRate = (acTier.patienceDrainMult or 1.0)

	local customerId = string.format("p%d_c%d", qState.plotIndex, qState.seq)
	local now = os.clock()
	local plot = PlotService.getPlotModel(qState.plotIndex)

	local record: Types.CustomerRecord = {
		id = customerId,
		archetypeId = arch.id,
		displayName = displayName,
		greeting = greeting,
		state = "SPAWNING",
		nodeType = "none",
		nodeIndex = 0,
		counterIndex = nil,
		patience = patienceMax,
		patienceMax = patienceMax,
		drainRatePerSec = drainRate,
		order = order,
		idpelVerified = false,
		billCountMatched = false,
		timingBonusApplied = false,
		createdAt = now,
	}

	local rt: PlotCustomerRuntime = {
		record = record,
		archetypeTipMult = arch.tipMultiplier,
		usedManualIdpel = false,
		arriveAt = nil,
		removeAt = nil,
		lastPatienceBroadcastAt = now,
	}

	qState.customers[customerId] = rt

	if hasFreeCounter then
		qState.counterCustomerId[1] = customerId
		record.nodeType = "counter"
		record.nodeIndex = 1
		record.counterIndex = 1
		record.state = "APPROACHING_COUNTER"
		local spot = getCustomerSpot(plot, 1)
		rt.arriveAt = now + computeWalkSeconds(plot, "SpawnPoint", spot)
	else
		table.insert(qState.queueOrder, customerId)
		local qIdx = #qState.queueOrder
		record.nodeType = "queue"
		record.nodeIndex = qIdx
		record.state = "QUEUING_STANDING"
		local qPart = getQueueNodePart(plot, qIdx)
		rt.arriveAt = now + computeWalkSeconds(plot, "SpawnPoint", qPart)
	end

	fireAll("CustomerSpawned", serializeRecord(qState.plotIndex, record))
	updateCounterPrompt(qState, 1)
end

function CustomerService.getCounterCustomer(plotIndex: number, counterIndex: number): (Types.CustomerRecord?, PlotCustomerRuntime?)
	local qState = plotQueues[plotIndex]
	if not qState then
		return nil, nil
	end
	local cId = qState.counterCustomerId[counterIndex]
	if not cId then
		return nil, nil
	end
	local rt = qState.customers[cId]
	if not rt then
		return nil, nil
	end
	return rt.record, rt
end

function CustomerService.setCustomerState(plotIndex: number, customerId: string, newState: Types.CustomerState)
	local qState = plotQueues[plotIndex]
	if not qState then
		return
	end
	local rt = qState.customers[customerId]
	if not rt then
		return
	end
	rt.record.state = newState
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt.record))
	if rt.record.counterIndex then
		updateCounterPrompt(qState, rt.record.counterIndex)
	end
end

function CustomerService.completeCounterCustomer(plotIndex: number, counterIndex: number, customerId: string)
	local qState = plotQueues[plotIndex]
	if not qState then
		return
	end
	local rt = qState.customers[customerId]
	if not rt then
		return
	end

	if qState.counterCustomerId[counterIndex] == customerId then
		qState.counterCustomerId[counterIndex] = nil
	end

	rt.record.state = "LEAVING_HAPPY"
	rt.record.nodeType = "none"
	rt.record.counterIndex = nil
	rt.removeAt = os.clock() + 2.4
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt.record))

	-- Jika belum ada pelanggan berikutnya, percepat jadwal spawn agar ritme selalu segar
	if #qState.queueOrder == 0 then
		qState.nextSpawnAt = math.min(qState.nextSpawnAt, os.clock() + 2.0)
	end
	promoteNextInQueue(qState)
end

function CustomerService.registerPlot(plotIndex: number, owner: Player)
	plotQueues[plotIndex] = {
		plotIndex = plotIndex,
		owner = owner,
		customers = {},
		queueOrder = {},
		counterCustomerId = {},
		nextSpawnAt = os.clock() + CustomersConfig.FirstSpawnDelaySec,
		seq = 0,
		spawnedCount = 0,
	}
end

function CustomerService.unregisterPlot(plotIndex: number)
	local qState = plotQueues[plotIndex]
	if not qState then
		return
	end
	for cId in pairs(qState.customers) do
		fireAll("CustomerRemoved", { plotIndex = plotIndex, id = cId })
	end
	plotQueues[plotIndex] = nil
end

function CustomerService.sendSnapshotToPlayer(player: Player)
	for plotIndex, qState in pairs(plotQueues) do
		for _, rt in pairs(qState.customers) do
			fireOne(player, "CustomerSpawned", serializeRecord(plotIndex, rt.record))
		end
	end
end

local function stepPlot(qState: PlotQueueState, now: number, dt: number)
	local playerData = EconomyService.getPlayerData(qState.owner)
	if not playerData then
		return
	end

	-- 1. Cek spawn pelanggan baru
	if now >= qState.nextSpawnAt then
		spawnCustomerForPlot(qState)
		local signTier = UpgradesConfig.sign_level.tiers[playerData.upgrades.sign_level] or UpgradesConfig.sign_level.tiers[0]
		local spawnMult = signTier.spawnMult or 1.0
		local interval = math.max(CustomersConfig.MinSpawnIntervalSec, CustomersConfig.BaseSpawnIntervalSec / spawnMult)
		qState.nextSpawnAt = now + interval
	end

	-- 2. Update seluruh pelanggan di plot
	local toRemove: { string } = {}
	for cId, rt in pairs(qState.customers) do
		local rec = rt.record
		if rt.removeAt and now >= rt.removeAt then
			table.insert(toRemove, cId)
			continue
		end

		if rec.state == "APPROACHING_COUNTER" and rt.arriveAt and now >= rt.arriveAt then
			rt.arriveAt = nil
			rec.state = "WAITING_INPUT"
			fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, rec))
			if rec.counterIndex then
				updateCounterPrompt(qState, rec.counterIndex)
			end
		end

		-- Drain kesabaran hanya saat antre atau menunggu input (jeda saat proses PC/cetak!)
		local drainFactor = 0
		if rec.state == "QUEUING_STANDING" or rec.state == "WAITING_INPUT" then
			drainFactor = 1.0
		elseif rec.state == "CASH_HANDLING" then
			drainFactor = 0.35
		end

		if drainFactor > 0 then
			rec.patience = math.max(0, rec.patience - (rec.drainRatePerSec * drainFactor * dt))
			if rec.patience <= 0 then
				-- Pelanggan kesal & pergi!
				if rec.counterIndex and qState.counterCustomerId[rec.counterIndex] == cId then
					qState.counterCustomerId[rec.counterIndex] = nil
				else
					local idx = table.find(qState.queueOrder, cId)
					if idx then
						table.remove(qState.queueOrder, idx)
						for qIdx, remId in ipairs(qState.queueOrder) do
							local qRt = qState.customers[remId]
							if qRt then
								qRt.record.nodeIndex = qIdx
								fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, qRt.record))
							end
						end
					end
				end

				rec.state = "LEAVING_ANGRY"
				rec.nodeType = "none"
				rec.counterIndex = nil
				rt.removeAt = now + 2.4

				EconomyService.penalizeAngryLeave(qState.owner)
				EconomyService.syncState(qState.owner, qState.plotIndex)
				EconomyService.sendToast(
					qState.owner,
					"warn",
					string.format("%s kesal kelamaan menunggu dan pergi! (-1 Reputasi)", rec.displayName)
				)
				fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, rec))
				promoteNextInQueue(qState)
			elseif now - rt.lastPatienceBroadcastAt >= 1.5 then
				rt.lastPatienceBroadcastAt = now
				fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, rec))
			end
		end
	end

	for _, cId in ipairs(toRemove) do
		qState.customers[cId] = nil
		fireAll("CustomerRemoved", { plotIndex = qState.plotIndex, id = cId })
	end
end

function CustomerService.init(remotes: Folder)
	remotesFolder = remotes

	task.spawn(function()
		local lastTime = os.clock()
		while true do
			task.wait(CustomersConfig.PatienceTickSec)
			local now = os.clock()
			local dt = math.min(now - lastTime, 1.0)
			lastTime = now

			for _, qState in pairs(plotQueues) do
				stepPlot(qState, now, dt)
			end
		end
	end)
end

return CustomerService
