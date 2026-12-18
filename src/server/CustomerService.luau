--!strict
-- CustomerService.luau
-- State machine antrean pelanggan 100% DATA-ONLY di server (nol Humanoid, nol PathfindingService).
-- Milestone 2: Mendukung seluruh 7 layanan PPOB, demand surge WorldCycleService, restMode (ISTIRAHAT),
-- kursi tunggu SeatNode_01..08 (kirim seatNodeName), multi-counter 1..3, QRIS, Tunda & Tukar (POSTPONE),
-- serta archetype M2 termasuk mahasiswa_skripsi, pedagang_pasar, vip_juragan, dan penipu_kasbon.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local PlotService = require(script.Parent.PlotService)
local EconomyService = require(script.Parent.EconomyService)
local WorldCycleService = require(script.Parent.WorldCycleService)
local DisruptionService = require(script.Parent.DisruptionService)
local EventService = require(script.Parent.EventService)
local MonetizationService = require(script.Parent.MonetizationService)

local CustomerService = {}

export type PlotCustomerRuntime = {
	record: Types.CustomerRecord,
	archetypeTipMult: number,
	usedManualIdpel: boolean,
	arriveAt: number?,
	removeAt: number?,
	lastPatienceBroadcastAt: number,
	seatNodeName: string?,
	seatIndex: number?,
	tenderedNotes: { [string]: number },
	origCashPaid: number,
	origCashChange: number,
	origTenderedNotes: { [string]: number },
	isFraud: boolean,
	fraudHint: string?,
	fraudKind: string?,
	postponedUntil: number?,
	postponedOnce: boolean,
	askedExactCash: boolean,
	askedExactAccepted: boolean,
	exactCashChance: number,
	supportsQris: boolean,
	prefersQris: boolean,
	permenUsed: number,
	speedBoostUsed: boolean,
}

type PlotQueueState = {
	plotIndex: number,
	owner: any,
	customers: { [string]: PlotCustomerRuntime },
	queueOrder: { string },
	seatOccupant: { [number]: string? },
	counterCustomerId: { [number]: string? },
	nextSpawnAt: number,
	seq: number,
	spawnedCount: number,
	hasOwnerEnteredLoket: boolean,
	hasCompletedSessionTx: boolean,
}

-- Fallback definisi archetype M2 jika CustomersConfig masih versi M1 selama build paralel
local FALLBACK_M2_ARCHETYPES: { [string]: any } = {
	mahasiswa_skripsi = {
		id = "mahasiswa_skripsi",
		rigName = "mahasiswa_skripsi",
		displayNames = { "Raka (Skripsi)", "Salsa (Semester 8)", "Bintang (Anak Kos)", "Lia (Kampus)" },
		roleLabel = "Mahasiswa Skripsi",
		preferredServices = { "pulsa", "topup_ewallet", "ewallet", "token_listrik", "pln_token" },
		patienceMin = 48,
		patienceMax = 62,
		tipMultiplier = 1.35,
		multiBillChance = 0.65,
		exactCashChance = 0.55,
		qrisBias = 0.72,
		weight = 14,
		greetings = {
			"Bang buruan dong, hotspot kosan mati padahal bentar lagi sidang revisi!",
			"Mas tolong isi kuota sama e-wallet cepet ya, deadline bab 4 jam 5!",
		},
		happyLines = {
			"Gokil cepet banget Bang, selamat deh skripsi gue! Makasih!",
			"Mantap Mas, semoga loketnya makin rame!",
		},
		angryLines = {
			"Aduh kelamaan Bang, telat submit nih!",
		},
	},
	pedagang_pasar = {
		id = "pedagang_pasar",
		rigName = "pedagang_pasar",
		displayNames = { "Bu Lastri (Pasar)", "Pak Karto (Sayur)", "Bang Udin (Sembako)", "Bu Ningsih (Warung)" },
		roleLabel = "Pedagang Pasar",
		preferredServices = { "transfer_bank", "paket_cod", "tagihan_pln", "pln_postpaid", "pdam" },
		patienceMin = 66,
		patienceMax = 84,
		tipMultiplier = 1.25,
		multiBillChance = 0.72,
		exactCashChance = 0.68,
		qrisBias = 0.30,
		weight = 14,
		greetings = {
			"Mas, setor transfer barang dagangan sama bayar air kios sekalian ya!",
			"Bang, ini uang pasar agak gede, tolong bantu bayarin tagihan ya.",
		},
		happyLines = {
			"Alhamdulillah beres, makasih ya Mas, laris manis!",
			"Mantap cepet, besok habis dari pasar mampir lagi!",
		},
		angryLines = {
			"Duh lapak di pasar keburu ditinggal nih, nanti aja deh!",
		},
	},
	vip_juragan = {
		id = "vip_juragan",
		rigName = "vip_juragan",
		displayNames = { "Juragan Haji Darman", "Bos Kartono", "Bu RT Sultan", "Pak Lurah Proyek" },
		roleLabel = "Pelanggan VIP",
		preferredServices = { "tagihan_pln", "pln_postpaid", "transfer_bank", "paket_cod", "bpjs", "pdam" },
		patienceMin = 62,
		patienceMax = 78,
		tipMultiplier = 2.5,
		multiBillChance = 0.95,
		exactCashChance = 0.50,
		qrisBias = 0.55,
		isVIP = true,
		weight = 6,
		greetings = {
			"Halo Bos! Ini bayar tagihan ruko sama kontrakan sekalian, totalnya gede!",
			"Tolong proses cepat ya, ini tagihan proyek semua, nanti ada tip kopi!",
		},
		happyLines = {
			"Mantap betul pelayanannya! Nih tip buat ngopi!",
			"Jos! Loket terbaik se-kampung ini mah!",
		},
		angryLines = {
			"Wah lambat sekali, pindah ke kota sebelah aja!",
		},
	},
	penipu_kasbon = {
		id = "penipu_kasbon",
		rigName = "penipu_kasbon",
		displayNames = { "Bang Joni (Ngaku Temen)", "Mas Riko (Bukti Editan)", "Om Dedi (Kasbon)" },
		roleLabel = "Terindikasi Kasbon/Modusan",
		preferredServices = { "pulsa", "topup_ewallet", "ewallet", "transfer_bank", "paket_cod" },
		patienceMin = 52,
		patienceMax = 66,
		tipMultiplier = 0.0,
		multiBillChance = 0.2,
		exactCashChance = 0.0,
		qrisBias = 0.0,
		isFraud = true,
		fraudHint = "Ngaku sudah transfer (bukti editan) & minta kasbon dulu!",
		weight = 8,
		greetings = {
			"Bro, top-up dulu dong, ini bukti transfer udah masuk kok... atau kasbon dulu besok kubayar!",
			"Mas kirim pulsa gede dong, aku kenalan Pak RT nih, nanti sore baru kubayar ya!",
		},
		happyLines = {
			"Hahaha makasih ya, kabur dulu ah!",
		},
		angryLines = {
			"Dih ketahuan! Ya udah deh cari loket lain!",
		},
	},
}

local SERVICE_ID_ALIASES: { [string]: string } = {
	pln_token = "token_listrik",
	token_listrik = "pln_token",
	pln_postpaid = "tagihan_pln",
	tagihan_pln = "pln_postpaid",
	ewallet = "topup_ewallet",
	topup_ewallet = "ewallet",
	paket_cod = "transfer_bank",
	transfer_bank = "paket_cod",
}

local MAX_TOTAL_QUEUE_CAP = 12
local MAX_COUNTERS = 3

local initialized = false
local plotQueues: { [number]: PlotQueueState } = {}
local remotesFolder: Folder? = nil
local counterAbortedListeners: { (number, number, string) -> () } = {}
local rng = Random.new()

local BILL_UTILITY_SERVICES: { [string]: boolean } = {
	token_listrik = true,
	pln_token = true,
	tagihan_pln = true,
	pln_postpaid = true,
	pdam = true,
	bpjs = true,
}

local EWALLET_TRANSFER_SERVICES: { [string]: boolean } = {
	topup_ewallet = true,
	ewallet = true,
	transfer_bank = true,
	paket_cod = true,
}

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function isSyntheticOwner(p: any): boolean
	return typeof(p) == "table" and p.IsSynthetic == true
end

local function fireAll(remoteName: string, payload: any)
	if not remotesFolder then
		return
	end
	local remote = remotesFolder:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireAllClients(payload)
	end
end

local function fireOne(player: any, remoteName: string, payload: any)
	if not isRealPlayer(player) or not remotesFolder then
		return
	end
	local remote = remotesFolder:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireClient(player :: Player, payload)
	end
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

local function resolveServiceConfig(serviceId: string): TransactionsConfig.ServiceConfig?
	local direct = TransactionsConfig.Services[serviceId]
	if direct then
		return direct
	end
	local alias = SERVICE_ID_ALIASES[serviceId]
	if alias then
		return TransactionsConfig.Services[alias]
	end
	return nil
end

local function serializeRecord(plotIndex: number, rt: PlotCustomerRuntime): { [string]: any }
	local rec = rt.record
	local notesCopy: { [string]: number } = {}
	for k, v in pairs(rt.tenderedNotes) do
		notesCopy[k] = v
	end

	local isPostponedNow = rt.postponedUntil ~= nil and os.clock() < (rt.postponedUntil :: number)
	return {
		plotIndex = plotIndex,
		id = rec.id,
		archetypeId = rec.archetypeId,
		displayName = rec.displayName,
		greeting = rec.greeting,
		state = rec.state,
		nodeType = rec.nodeType,
		nodeIndex = rec.nodeIndex,
		seatNodeName = rt.seatNodeName,
		counterIndex = rec.counterIndex,
		patience = rec.patience,
		patienceMax = rec.patienceMax,
		drainRatePerSec = rec.drainRatePerSec,
		isFraud = rt.isFraud,
		fraudSuspected = rt.isFraud,
		fraudHint = rt.fraudHint,
		fraudKind = rt.fraudKind,
		isPostponed = isPostponedNow,
		postponed = isPostponedNow,
		postponedUntil = rt.postponedUntil,
		postponedOnce = rt.postponedOnce,
		askedExactCash = rt.askedExactCash,
		supportsQris = rt.supportsQris,
		prefersQris = rt.prefersQris,
		speedBoostUsed = rt.speedBoostUsed,
		permenUsed = rt.permenUsed,
		tenderedNotes = notesCopy,
		order = {
			serviceId = rec.order.serviceId,
			idpel = rec.order.idpel,
			billCount = rec.order.billCount,
			unitAmount = rec.order.unitAmount,
			totalBill = rec.order.totalBill,
			baseCommission = rec.order.baseCommission,
			paymentMethod = rec.order.paymentMethod,
			preferredMethod = if rt.prefersQris then "QRIS" else "CASH",
			paidAmount = rec.order.paidAmount,
			expectedChange = rec.order.expectedChange,
			tenderedNotes = notesCopy,
			isVIP = rec.order.isVIP,
			isFraud = rt.isFraud,
			permenFallbackUsed = rt.permenUsed > 0,
			permenCount = rt.permenUsed,
		},
		idpelVerified = rec.idpelVerified,
		billCountMatched = rec.billCountMatched,
		timingBonusApplied = rec.timingBonusApplied,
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
		return math.clamp(dist / (CustomersConfig.WalkSpeedStudsPerSec or 10.5), 0.8, 3.4)
	end
	return 2.0
end

local function getCustomerSpot(plotIndex: number, counterIndex: number): BasePart?
	return PlotService.getAnchorPart(plotIndex, "CustomerSpot", counterIndex)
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

local function getSeatNodePart(plot: Model?, seatIndex: number): BasePart?
	if not plot then
		return nil
	end
	local seatFolder = plot:FindFirstChild("SeatNodes")
	if not seatFolder then
		return nil
	end
	local part = seatFolder:FindFirstChild(string.format("SeatNode_%02d", seatIndex))
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

local function isInitialGraceActive(qState: PlotQueueState): boolean
	return (not isSyntheticOwner(qState.owner))
		and (not qState.hasOwnerEnteredLoket)
		and (not qState.hasCompletedSessionTx)
end

local function computeWalkDurationFromPos(fromPos: Vector3?, toPart: BasePart?, extraStuds: number?): number
	if not toPart then
		return 2.0
	end
	local walkSpeed = CustomersConfig.WalkSpeedStudsPerSec or 10.5
	local dist = if fromPos then (toPart.Position - fromPos).Magnitude else 18.0
	return math.clamp((dist + (extraStuds or 0)) / walkSpeed + 0.35, 1.15, 5.2)
end

local function computeExitLeaveDuration(qState: PlotQueueState, rt: PlotCustomerRuntime): number
	local plot = PlotService.getPlotModel(qState.plotIndex)
	local exitPart = if plot then plot:FindFirstChild("ExitPoint") else nil
	local fromPart: BasePart? = nil
	if rt.record.counterIndex then
		fromPart = getCustomerSpot(qState.plotIndex, rt.record.counterIndex)
	elseif rt.seatIndex then
		fromPart = getSeatNodePart(plot, rt.seatIndex)
	elseif rt.record.nodeType == "queue" and rt.record.nodeIndex > 0 then
		fromPart = getQueueNodePart(plot, rt.record.nodeIndex)
	end
	if not fromPart and plot then
		local sp = plot:FindFirstChild("SpawnPoint")
		if sp and sp:IsA("BasePart") then
			fromPart = sp
		end
	end
	local walkSpeed = CustomersConfig.WalkSpeedStudsPerSec or 10.5
	if fromPart and exitPart and exitPart:IsA("BasePart") then
		local exitDist = (exitPart.Position - fromPart.Position).Magnitude
		return math.clamp(exitDist / walkSpeed + 0.45, 2.4, 5.0)
	end
	return 2.6
end

local function getAllArchetypes(): { any }
	local list: { any } = {}
	local seen: { [string]: boolean } = {}
	local cfgArchs = (CustomersConfig :: any).Archetypes
	local cfgOrder = (CustomersConfig :: any).ArchetypeOrder

	if typeof(cfgOrder) == "table" and typeof(cfgArchs) == "table" then
		for _, id in ipairs(cfgOrder) do
			local a = cfgArchs[id]
			if typeof(a) == "table" and not seen[id] then
				seen[id] = true
				table.insert(list, a)
			end
		end
	end
	if typeof(cfgArchs) == "table" then
		for id, a in pairs(cfgArchs) do
			if typeof(a) == "table" and not seen[id] then
				seen[id] = true
				table.insert(list, a)
			end
		end
	end
	-- Tambahkan archetype M2 fallback hanya bila belum ada di CustomersConfig
	for id, fb in pairs(FALLBACK_M2_ARCHETYPES) do
		if not seen[id] then
			seen[id] = true
			table.insert(list, fb)
		end
	end
	return list
end

local function computeArchetypeWeight(playerData: Types.PlayerData, owner: any?, arch: any): number
	local allowSpecial = (playerData.tutorialsCompleted or 0) >= 2
	local signLv = tonumber((playerData.upgrades :: any).sign_level) or 0
	local signCfg = (UpgradesConfig :: any).sign_level
	local signTier = signCfg and signCfg.tiers and signCfg.tiers[signLv]
	local vipBonus = if signTier and typeof(signTier.vipBonus) == "number" then signTier.vipBonus else 0

	local isFraud = arch.isFraud == true or arch.id == "penipu_kasbon"
	local isVip = arch.isVIP == true or arch.id == "vip_juragan"
	local minTut = tonumber(arch.minCompletedTutorials) or (if isFraud or isVip then 2 else 0)
	if (playerData.tutorialsCompleted or 0) < minTut then
		return 0
	end
	if (isFraud or isVip) and not allowSpecial then
		return 0
	end

	local w = tonumber(arch.weight) or 10
	if isVip then
		w += math.floor(vipBonus * 200)
		if owner ~= nil and MonetizationService.hasPass(owner, "vip_loket") then
			w *= 2
		end
	end
	return math.max(0, w)
end

local function pickArchetype(playerData: Types.PlayerData, owner: any?): any
	local candidates: { { arch: any, weight: number } } = {}
	local totalWeight = 0

	for _, arch in ipairs(getAllArchetypes()) do
		local w = computeArchetypeWeight(playerData, owner, arch)
		if w > 0 then
			table.insert(candidates, { arch = arch, weight = w })
			totalWeight += w
		end
	end

	if totalWeight <= 0 or #candidates == 0 then
		return CustomersConfig.Archetypes.ibu_token
	end

	local roll = rng:NextNumber(0, totalWeight)
	local acc = 0
	for _, entry in ipairs(candidates) do
		acc += entry.weight
		if roll <= acc then
			return entry.arch
		end
	end
	return candidates[1].arch
end

function CustomerService.getArchetypeWeightForTest(player: any, archetypeId: string): number
	local playerData = EconomyService.getPlayerData(player)
	if not playerData then
		return 0
	end
	for _, arch in ipairs(getAllArchetypes()) do
		if arch.id == archetypeId then
			return computeArchetypeWeight(playerData, player, arch)
		end
	end
	return 0
end

local function generateIdpel(prefix: string, totalLength: number): string
	local chars = { prefix }
	local remaining = math.max(4, totalLength - #prefix)
	for _ = 1, remaining do
		table.insert(chars, tostring(rng:NextInteger(0, 9)))
	end
	return table.concat(chars, "")
end

local function canMakeChangeSafe(drawerStock: Types.DrawerStock, change: number): boolean
	local econAny = EconomyService :: any
	if typeof(econAny.canMakeExactChange) == "function" then
		return econAny.canMakeExactChange(drawerStock, change) == true
	end
	if typeof(econAny.canMakeChange) == "function" then
		return econAny.canMakeChange(drawerStock, change) == true
	end
	return true
end

local function decomposeNotesSafe(amount: number): { [string]: number }
	local econAny = EconomyService :: any
	if typeof(econAny.decomposeAmountToNotes) == "function" then
		return econAny.decomposeAmountToNotes(amount)
	end
	local notes: { [string]: number } = {}
	local rem = math.max(0, math.floor(amount))
	for _, denom in ipairs({ 100000, 50000, 20000, 10000, 5000, 2000, 1000 }) do
		local cnt = math.floor(rem / denom)
		if cnt > 0 then
			notes[tostring(denom)] = cnt
			rem -= cnt * denom
		end
	end
	return notes
end

local function choosePaymentForOrder(
	totalBill: number,
	playerData: Types.PlayerData,
	arch: any,
	allowRealisticShortage: boolean
): (number, number, { [string]: number })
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
	-- Kadang pelanggan bayar pecahan agak nanggung (selisih Rp1.000-Rp2.000) untuk momen Permen Darurat!
	if allowRealisticShortage and totalBill + 2000 <= ceil100 then
		addCandidate(totalBill + 2000)
	end
	if allowRealisticShortage and totalBill + 1000 <= ceil100 then
		addCandidate(totalBill + 1000)
	end

	if not allowRealisticShortage then
		-- Selama 2 transaksi onboarding pertama: selalu pastikan laci mampu kembalian (bebas hambatan M1!)
		local validWithChange: { number } = {}
		for _, paid in ipairs(candidates) do
			local change = paid - totalBill
			if change > 0 and change <= 95000 and canMakeChangeSafe(playerData.drawerStock, change) then
				table.insert(validWithChange, paid)
			end
		end
		if #validWithChange > 0 then
			local picked = validWithChange[rng:NextInteger(1, #validWithChange)]
			return picked, picked - totalBill, decomposeNotesSafe(picked)
		end
		return totalBill, 0, decomposeNotesSafe(totalBill)
	end

	-- Milestone 2 realistis: pelanggan membawa pecahan Rupiah nyata (10k/20k/50k/100k) walau stok receh menipis!
	-- Tetap beri ~15% peluang pelanggan sudah bawa uang pas alami.
	local archId = if typeof(arch) == "table" then tostring(arch.id or "") else ""
	if archId ~= "pedagang_pasar" and rng:NextNumber() < 0.14 then
		return totalBill, 0, decomposeNotesSafe(totalBill)
	end

	local realistic: { number } = {}
	for _, paid in ipairs(candidates) do
		local change = paid - totalBill
		if change > 0 and change <= 95000 then
			table.insert(realistic, paid)
		end
	end
	if #realistic > 0 then
		local picked = realistic[rng:NextInteger(1, #realistic)]
		return picked, picked - totalBill, decomposeNotesSafe(picked)
	end
	return totalBill, 0, decomposeNotesSafe(totalBill)
end

local function pickUnlockedServiceM2(
	playerData: Types.PlayerData,
	arch: any
): TransactionsConfig.ServiceConfig
	local allowed: { { svc: TransactionsConfig.ServiceConfig, weight: number } } = {}
	local totalWeight = 0

	local prefSet: { [string]: boolean } = {}
	if typeof(arch) == "table" and typeof(arch.preferredServices) == "table" then
		for _, prefId in ipairs(arch.preferredServices) do
			if typeof(prefId) == "string" then
				prefSet[prefId] = true
				local alias = SERVICE_ID_ALIASES[prefId]
				if alias then
					prefSet[alias] = true
				end
			end
		end
	end

	local rep = tonumber(playerData.reputation) or 0
	local plotExpand = tonumber((playerData.upgrades :: any).plot_expand) or 0
	local eventBillMult = EventService.getBillTrafficMult()
	local eventEwalletMult = EventService.getEwalletMult()

	for _, svcId in ipairs(TransactionsConfig.Order) do
		local svc = TransactionsConfig.Services[svcId]
		if svc and svc.enabled and rep >= (svc.minReputation or 0) and plotExpand >= (svc.minPlotExpand or 0) then
			local w = 1.0
			if prefSet[svc.id] then
				w *= 2.5
			end
			w *= WorldCycleService.getServiceWeightMultiplier(svc.id)
			if BILL_UTILITY_SERVICES[svc.id] then
				w *= eventBillMult
			elseif EWALLET_TRANSFER_SERVICES[svc.id] then
				w *= eventEwalletMult
			end
			table.insert(allowed, { svc = svc, weight = w })
			totalWeight += w
		end
	end

	if #allowed == 0 then
		return resolveServiceConfig("token_listrik") or TransactionsConfig.Services.pulsa
	end

	local roll = rng:NextNumber(0, totalWeight)
	local acc = 0
	for _, entry in ipairs(allowed) do
		acc += entry.weight
		if roll <= acc then
			return entry.svc
		end
	end
	return allowed[1].svc
end

local function generateOrder(
	playerData: Types.PlayerData,
	arch: any,
	isFirstCustomer: boolean
): (Types.TransactionOrder, { [string]: number }, boolean, boolean)
	-- Pelanggan pertama dibuat jelas, ramah HP, kembalian bulat, dan cepat memicu upgrade pertama (<30-45 dtk)
	if isFirstCustomer then
		local svc = resolveServiceConfig("token_listrik") or TransactionsConfig.Services.pulsa
		local unitAmount = 20000
		local billCount = 1
		local totalBill = unitAmount * billCount
		local paidAmount = 50000
		local expectedChange = 30000
		if not canMakeChangeSafe(playerData.drawerStock, expectedChange) then
			paidAmount = totalBill
			expectedChange = 0
		end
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
		}, decomposeNotesSafe(paidAmount), false, false
	end

	local svc = pickUnlockedServiceM2(playerData, arch)
	local unitAmount = svc.unitAmounts[rng:NextInteger(1, #svc.unitAmounts)]

	local isVip = arch.isVIP == true or arch.id == "vip_juragan"
	local isFraud = arch.isFraud == true or arch.id == "penipu_kasbon"

	local billCount = svc.minBills
	if isVip and svc.maxBills >= 2 then
		billCount = rng:NextInteger(math.min(2, svc.maxBills), svc.maxBills)
	elseif svc.maxBills > svc.minBills and rng:NextNumber() < (tonumber(arch.multiBillChance) or 0.3) then
		billCount = rng:NextInteger(svc.minBills + 1, svc.maxBills)
	end

	local totalBill = unitAmount * billCount
	local allowShortage = (playerData.tutorialsCompleted or 0) >= 2
	local paidAmount, expectedChange, tenderedNotes = choosePaymentForOrder(totalBill, playerData, arch, allowShortage)

	local qrisUnlocked = (tonumber((playerData.upgrades :: any).qris_unlock) or 0) >= 1
	local supportsQris = qrisUnlocked and not isFraud
	local baseQrisBias = if arch.prefersQris == true then 0.72 elseif typeof(arch.qrisBias) == "number" then arch.qrisBias else 0.42
	local qrisBias = math.clamp(baseQrisBias * math.clamp(EventService.getEwalletMult(), 0.65, 1.6), 0.05, 0.95)
	local prefersQris = supportsQris and (rng:NextNumber() < qrisBias)

	local baseComm = svc.commissionPerUnit * billCount
	if isVip then
		local vipMult = CustomersConfig.VIPCommissionMult or 3.0
		baseComm = math.floor(baseComm * vipMult)
	end

	return {
		serviceId = svc.id :: Types.ServiceId,
		idpel = generateIdpel(svc.idpelPrefix, svc.idpelLength),
		billCount = billCount,
		unitAmount = unitAmount,
		totalBill = totalBill,
		baseCommission = baseComm,
		paymentMethod = "cash", -- tetap masuk CASH_HANDLING; jika prefersQris UI menyorot tombol QRIS cepat!
		paidAmount = paidAmount,
		expectedChange = expectedChange,
		isVIP = isVip,
	}, tenderedNotes, supportsQris, prefersQris
end

local function getUnlockedCounterList(playerData: Types.PlayerData): { number }
	local out: { number } = { 1 }
	if PlotService.isCounterUnlocked(playerData.upgrades, 2) then
		table.insert(out, 2)
	end
	if PlotService.isCounterUnlocked(playerData.upgrades, 3) then
		table.insert(out, 3)
	end
	return out
end

local function updateCounterPrompt(qState: PlotQueueState, counterIndex: number)
	local cId = qState.counterCustomerId[counterIndex]
	local cFolder = PlotService.getCounterFolder(qState.plotIndex, counterIndex)
	local hasEmployee = cFolder ~= nil and cFolder:GetAttribute("HasEmployee") == true

	if hasEmployee and (counterIndex ~= 1 or isSyntheticOwner(qState.owner)) then
		PlotService.setCounterPromptStatus(
			qState.plotIndex,
			counterIndex,
			false,
			string.format("Loket %d (Kasir NPC Aktif)", counterIndex),
			false
		)
		return
	end

	if not cId then
		if PlotService.isRestMode(qState.plotIndex) then
			PlotService.setCounterPromptStatus(
				qState.plotIndex,
				counterIndex,
				false,
				"Loket Sedang Tutup",
				false
			)
		else
			PlotService.setCounterPromptStatus(
				qState.plotIndex,
				counterIndex,
				false,
				string.format("Loket %d (Menunggu pelanggan...)", counterIndex)
			)
		end
		return
	end
	local rt = qState.customers[cId]
	if not rt then
		PlotService.setCounterPromptStatus(qState.plotIndex, counterIndex, false, "Loket " .. tostring(counterIndex))
		return
	end
	local st = rt.record.state
	local svc = resolveServiceConfig(rt.record.order.serviceId)
	local svcLabel = if svc then svc.shortLabel else "PPOB"
	if
		st == "WAITING_INPUT"
		or st == "AWAITING_PAYMENT"
		or st == "CASH_HANDLING"
		or st == "QRIS_CONFIRM"
		or st == "READY_TO_PRINT"
		or st == "READY_HANDOVER"
		or st == "PC_STALLED"
		or st == "PRINTER_JAMMED"
	then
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

local function releaseCustomerSeat(qState: PlotQueueState, rt: PlotCustomerRuntime)
	if rt.seatIndex and qState.seatOccupant[rt.seatIndex] == rt.record.id then
		qState.seatOccupant[rt.seatIndex] = nil
	end
	rt.seatIndex = nil
	rt.seatNodeName = nil
end

local function findFreeSeatIndex(qState: PlotQueueState, seatCount: number): number?
	for sIdx = 1, seatCount do
		if qState.seatOccupant[sIdx] == nil then
			return sIdx
		end
	end
	return nil
end

local function reassignQueueLayout(qState: PlotQueueState)
	local playerData = EconomyService.getPlayerData(qState.owner)
	local seatingLevel = if playerData then (tonumber((playerData.upgrades :: any).seating_level) or 0) else 0
	local availableSeats = PlotService.getAvailableSeatNodes(qState.plotIndex, seatingLevel)
	local seatCount = #availableSeats

	local standingIdx = 0
	for _, queuedId in ipairs(qState.queueOrder) do
		local qRt = qState.customers[queuedId]
		if not qRt then
			continue
		end

		-- Jika sudah duduk pada kursi valid, pertahankan kursinya agar tidak berpindah-pindah
		if qRt.seatIndex and qRt.seatIndex <= seatCount and qState.seatOccupant[qRt.seatIndex] == queuedId then
			qRt.record.nodeType = "seat"
			qRt.record.nodeIndex = qRt.seatIndex
			qRt.record.state = "QUEUING_SEATED"
			qRt.seatNodeName = string.format("SeatNode_%02d", qRt.seatIndex)
			continue
		end

		-- Jika kursi lama tidak valid, bebaskan
		if qRt.seatIndex then
			releaseCustomerSeat(qState, qRt)
		end

		-- Coba dudukkan di kursi kosong yang tersedia (barisan belakang / menunggu)
		local freeSeat = if seatCount > 0 then findFreeSeatIndex(qState, seatCount) else nil
		if freeSeat then
			qState.seatOccupant[freeSeat] = queuedId
			qRt.seatIndex = freeSeat
			qRt.seatNodeName = string.format("SeatNode_%02d", freeSeat)
			qRt.record.nodeType = "seat"
			qRt.record.nodeIndex = freeSeat
			qRt.record.state = "QUEUING_SEATED"
			fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, qRt))
		else
			standingIdx += 1
			local changed = qRt.record.nodeType ~= "queue"
				or qRt.record.nodeIndex ~= standingIdx
				or qRt.record.state ~= "QUEUING_STANDING"
			qRt.record.nodeType = "queue"
			qRt.record.nodeIndex = standingIdx
			qRt.record.state = "QUEUING_STANDING"
			qRt.seatNodeName = nil
			if changed then
				fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, qRt))
			end
		end
	end
end

local function findFirstFreeCounter(qState: PlotQueueState, playerData: Types.PlayerData): number?
	local unlocked = getUnlockedCounterList(playerData)
	if isSyntheticOwner(qState.owner) then
		for _, cIdx in ipairs(unlocked) do
			if qState.counterCustomerId[cIdx] == nil then
				local cFolder = PlotService.getCounterFolder(qState.plotIndex, cIdx)
				if cFolder and cFolder:GetAttribute("HasEmployee") == true then
					return cIdx
				end
			end
		end
	end
	for _, cIdx in ipairs(unlocked) do
		if qState.counterCustomerId[cIdx] == nil then
			return cIdx
		end
	end
	return nil
end

local function promoteNextInQueue(qState: PlotQueueState)
	local playerData = EconomyService.getPlayerData(qState.owner)
	if not playerData then
		return
	end

	local promotedAny = false
	while #qState.queueOrder > 0 do
		local freeCounter = findFirstFreeCounter(qState, playerData)
		if not freeCounter then
			break
		end

		local nextId = table.remove(qState.queueOrder, 1) :: string
		local rt = qState.customers[nextId]
		if not rt then
			continue
		end

		local plot = PlotService.getPlotModel(qState.plotIndex)
		local fromPart: BasePart? = nil
		if rt.record.nodeType == "seat" or rt.seatIndex then
			fromPart = getSeatNodePart(plot, rt.seatIndex or rt.record.nodeIndex)
		elseif rt.record.nodeType == "queue" and rt.record.nodeIndex > 0 then
			fromPart = getQueueNodePart(plot, rt.record.nodeIndex)
		end
		if not fromPart and plot then
			local sp = plot:FindFirstChild("SpawnPoint")
			if sp and sp:IsA("BasePart") then
				fromPart = sp
			end
		end
		local fromPos = if fromPart then fromPart.Position else nil
		local toSpot = getCustomerSpot(qState.plotIndex, freeCounter)
		local extraStuds = if freeCounter >= 2 then 12 else 0

		releaseCustomerSeat(qState, rt)
		qState.counterCustomerId[freeCounter] = nextId
		rt.record.nodeType = "counter"
		rt.record.nodeIndex = freeCounter
		rt.record.counterIndex = freeCounter
		rt.record.state = "APPROACHING_COUNTER"
		rt.arriveAt = os.clock() + computeWalkDurationFromPos(fromPos, toSpot, extraStuds)
		fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, rt))
		updateCounterPrompt(qState, freeCounter)
		promotedAny = true
	end

	if promotedAny then
		reassignQueueLayout(qState)
	else
		for cIdx = 1, MAX_COUNTERS do
			if PlotService.isCounterUnlocked(playerData.upgrades, cIdx) then
				updateCounterPrompt(qState, cIdx)
			end
		end
	end
end

local function getMaxQueueCapacity(plotIndex: number, playerData: Types.PlayerData): number
	local baseStand = CustomersConfig.MaxStandingQueue or 6
	local seatingLevel = tonumber((playerData.upgrades :: any).seating_level) or 0
	local seatNodes = PlotService.getAvailableSeatNodes(plotIndex, seatingLevel)
	return math.min(MAX_TOTAL_QUEUE_CAP, baseStand + #seatNodes)
end

local function spawnCustomerForPlot(qState: PlotQueueState)
	-- Mode ISTIRAHAT: pelanggan baru tidak masuk antrean; yang sudah ada tetap dilayani tuntas!
	if PlotService.isRestMode(qState.plotIndex) then
		return
	end

	local playerData = EconomyService.getPlayerData(qState.owner)
	if not playerData then
		return
	end

	local freeCounter = findFirstFreeCounter(qState, playerData)
	local maxQueue = getMaxQueueCapacity(qState.plotIndex, playerData)
	if not freeCounter and #qState.queueOrder >= maxQueue then
		return
	end

	qState.seq += 1
	qState.spawnedCount += 1
	local isFirst = qState.spawnedCount == 1
	local arch = if isFirst then CustomersConfig.Archetypes.ibu_token else pickArchetype(playerData, qState.owner)

	local names = if typeof(arch.displayNames) == "table" and #arch.displayNames > 0 then arch.displayNames else { "Warga Kampung" }
	local greetings = if typeof(arch.greetings) == "table" and #arch.greetings > 0 then arch.greetings else { "Halo Bang, mau transaksi PPOB!" }
	local displayName = names[rng:NextInteger(1, #names)]
	local greeting = greetings[rng:NextInteger(1, #greetings)]

	local order, tenderedNotes, supportsQris, prefersQris = generateOrder(playerData, arch, isFirst)

	local acLv = tonumber((playerData.upgrades :: any).ac_level) or 0
	local acCfg = (UpgradesConfig :: any).ac_level
	local acTier = acCfg and acCfg.tiers and (acCfg.tiers[acLv] or acCfg.tiers[0])
	local pMin = tonumber(arch.patienceMin) or 58
	local pMax = tonumber(arch.patienceMax) or 78
	local patienceMax = if isFirst then 110 else rng:NextInteger(pMin, math.max(pMin, pMax))
	local drainRate = (acTier and acTier.patienceDrainMult) or 1.0

	local isFraud = (not isFirst) and (arch.isFraud == true or arch.id == "penipu_kasbon")
	local fraudHint = if isFraud then (arch.fraudHint or "Terindikasi kasbon / bukti transfer editan!") else nil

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

	local defaultExactChance = if arch.id == "nenek_santai" then 0.80 elseif arch.id == "karyawan_qris" then 0.55 else 0.70
	local origNotesCopy: { [string]: number } = {}
	for k, v in pairs(tenderedNotes) do
		origNotesCopy[k] = v
	end
	local rawArchTipMult = tonumber(arch.tipMultiplier) or 1.0
	local resolvedArchTipMult = if order.isVIP
		then math.max(rawArchTipMult, CustomersConfig.VIPTipMult or 2.5)
		else rawArchTipMult
	local rt: PlotCustomerRuntime = {
		record = record,
		archetypeTipMult = resolvedArchTipMult,
		usedManualIdpel = false,
		arriveAt = nil,
		removeAt = nil,
		lastPatienceBroadcastAt = now,
		seatNodeName = nil,
		seatIndex = nil,
		tenderedNotes = tenderedNotes,
		origCashPaid = order.paidAmount,
		origCashChange = order.expectedChange,
		origTenderedNotes = origNotesCopy,
		isFraud = isFraud,
		fraudHint = fraudHint,
		fraudKind = if isFraud then (arch.fraudMode or "KASBON_MODUS") else nil,
		postponedUntil = nil,
		postponedOnce = false,
		askedExactCash = false,
		askedExactAccepted = false,
		exactCashChance = tonumber(arch.exactCashAcceptChance or arch.exactCashChance) or defaultExactChance,
		supportsQris = supportsQris,
		prefersQris = prefersQris,
		permenUsed = 0,
		speedBoostUsed = false,
	}

	qState.customers[customerId] = rt

	if freeCounter then
		qState.counterCustomerId[freeCounter] = customerId
		record.nodeType = "counter"
		record.nodeIndex = freeCounter
		record.counterIndex = freeCounter
		record.state = "APPROACHING_COUNTER"
		local spot = getCustomerSpot(qState.plotIndex, freeCounter)
		rt.arriveAt = now + computeWalkSeconds(plot, "SpawnPoint", spot)
		updateCounterPrompt(qState, freeCounter)
	else
		table.insert(qState.queueOrder, customerId)
		local seatingLevel = tonumber((playerData.upgrades :: any).seating_level) or 0
		local availableSeats = PlotService.getAvailableSeatNodes(qState.plotIndex, seatingLevel)
		local freeSeat = if #availableSeats > 0 then findFreeSeatIndex(qState, #availableSeats) else nil

		if freeSeat then
			qState.seatOccupant[freeSeat] = customerId
			rt.seatIndex = freeSeat
			rt.seatNodeName = string.format("SeatNode_%02d", freeSeat)
			record.nodeType = "seat"
			record.nodeIndex = freeSeat
			record.state = "QUEUING_SEATED"
			rt.arriveAt = now + computeWalkSeconds(plot, "SpawnPoint", availableSeats[freeSeat])
		else
			local standIdx = 0
			for _, qId in ipairs(qState.queueOrder) do
				local other = qState.customers[qId]
				if other and other.record.nodeType ~= "seat" then
					standIdx += 1
				end
			end
			record.nodeType = "queue"
			record.nodeIndex = math.max(1, standIdx)
			record.state = "QUEUING_STANDING"
			local qPart = getQueueNodePart(plot, record.nodeIndex)
			rt.arriveAt = now + computeWalkSeconds(plot, "SpawnPoint", qPart)
		end
	end

	fireAll("CustomerSpawned", serializeRecord(qState.plotIndex, rt))

	if order.isVIP then
		fireFX(qState.owner, "vip_spawned", qState.plotIndex, freeCounter or 1, {
			customerId = customerId,
			displayName = displayName,
		})
		EconomyService.sendToast(
			qState.owner,
			"info",
			string.format("Pelanggan VIP %s datang! Komisi ×3 & tip besar menanti!", displayName)
		)
	end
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

function CustomerService.broadcastCustomer(plotIndex: number, customerId: string)
	local qState = plotQueues[plotIndex]
	if not qState then
		return
	end
	local rt = qState.customers[customerId]
	if not rt then
		return
	end
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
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
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
	if rt.record.counterIndex then
		updateCounterPrompt(qState, rt.record.counterIndex)
	end
end

function CustomerService.updateCustomerPayment(
	plotIndex: number,
	counterIndex: number,
	paymentMethod: Types.PaymentMethod,
	paidAmount: number,
	expectedChange: number,
	tenderedNotes: { [string]: number }?
)
	local rec, rt = CustomerService.getCounterCustomer(plotIndex, counterIndex)
	if not rec or not rt then
		return
	end
	rec.order.paymentMethod = paymentMethod
	rec.order.paidAmount = paidAmount
	rec.order.expectedChange = expectedChange
	if tenderedNotes then
		rt.tenderedNotes = tenderedNotes
	else
		rt.tenderedNotes = decomposeNotesSafe(paidAmount)
	end
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
end

function CustomerService.postponeCounterCustomer(
	plotIndex: number,
	counterIndex: number,
	freezeSec: number,
	bonusPatienceSec: number?
): (boolean, number?)
	local rec, rt = CustomerService.getCounterCustomer(plotIndex, counterIndex)
	if not rec or not rt then
		return false, nil
	end
	if rt.postponedOnce then
		return false, nil
	end
	local now = os.clock()
	rt.postponedOnce = true
	rt.postponedUntil = now + freezeSec
	local bonus = bonusPatienceSec or 25
	rec.patience = math.min(rec.patienceMax, rec.patience + bonus)
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
	return true, rt.postponedUntil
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
	local leaveDur = computeExitLeaveDuration(qState, rt)
	releaseCustomerSeat(qState, rt)

	rt.record.state = "LEAVING_HAPPY"
	rt.record.nodeType = "none"
	rt.record.counterIndex = nil
	rt.removeAt = os.clock() + leaveDur
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))

	if #qState.queueOrder == 0 and not PlotService.isRestMode(plotIndex) then
		qState.nextSpawnAt = math.min(qState.nextSpawnAt, os.clock() + 2.0)
	end
	promoteNextInQueue(qState)
end

function CustomerService.rejectCounterCustomer(plotIndex: number, counterIndex: number, customerId: string, _asFraud: boolean)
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
	local leaveDur = computeExitLeaveDuration(qState, rt)
	releaseCustomerSeat(qState, rt)

	rt.record.state = "LEAVING_ANGRY"
	rt.record.nodeType = "none"
	rt.record.counterIndex = nil
	rt.removeAt = os.clock() + leaveDur
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))

	if #qState.queueOrder == 0 and not PlotService.isRestMode(plotIndex) then
		qState.nextSpawnAt = math.min(qState.nextSpawnAt, os.clock() + 1.8)
	end
	promoteNextInQueue(qState)
end

function CustomerService.promoteQueue(plotIndex: number)
	local qState = plotQueues[plotIndex]
	if qState then
		promoteNextInQueue(qState)
	end
end

function CustomerService.onUpgradesChanged(plotIndex: number)
	local qState = plotQueues[plotIndex]
	if not qState then
		return
	end
	promoteNextInQueue(qState)
	reassignQueueLayout(qState)
end

function CustomerService.getQueueCount(plotIndex: number): number
	local qState = plotQueues[plotIndex]
	if not qState then
		return 0
	end
	return #qState.queueOrder
end

function CustomerService.getActiveCustomerCount(plotIndex: number?): number
	local total = 0
	if typeof(plotIndex) == "number" then
		local qState = plotQueues[plotIndex]
		if qState then
			for _ in pairs(qState.customers) do
				total += 1
			end
		end
		return total
	end
	for _, qState in pairs(plotQueues) do
		for _ in pairs(qState.customers) do
			total += 1
		end
	end
	return total
end

function CustomerService.clearPlotCustomers(plotIndex: number, pauseSpawnSec: number?)
	local qState = plotQueues[plotIndex]
	if not qState then
		return
	end
	for cId in pairs(qState.customers) do
		fireAll("CustomerRemoved", { plotIndex = plotIndex, id = cId })
	end
	table.clear(qState.customers)
	table.clear(qState.queueOrder)
	table.clear(qState.seatOccupant)
	table.clear(qState.counterCustomerId)
	if typeof(pauseSpawnSec) == "number" and pauseSpawnSec > 0 then
		qState.nextSpawnAt = os.clock() + pauseSpawnSec
	end
	local playerData = EconomyService.getPlayerData(qState.owner)
	if playerData then
		for cIdx = 1, MAX_COUNTERS do
			if PlotService.isCounterUnlocked(playerData.upgrades, cIdx) then
				updateCounterPrompt(qState, cIdx)
			end
		end
	end
end

function CustomerService.notifyOwnerActiveInLoket(plotIndex: number, completedTx: boolean?)
	local qState = plotQueues[plotIndex]
	if not qState then
		return
	end
	qState.hasOwnerEnteredLoket = true
	if completedTx == true then
		qState.hasCompletedSessionTx = true
	end
end

function CustomerService.getPlotGraceStatusForTest(plotIndex: number): {
	hasOwnerEnteredLoket: boolean,
	hasCompletedSessionTx: boolean,
	graceActive: boolean,
}?
	local qState = plotQueues[plotIndex]
	if not qState then
		return nil
	end
	return {
		hasOwnerEnteredLoket = qState.hasOwnerEnteredLoket,
		hasCompletedSessionTx = qState.hasCompletedSessionTx,
		graceActive = isInitialGraceActive(qState),
	}
end

function CustomerService.onCounterCustomerAborted(cb: (number, number, string) -> ())
	table.insert(counterAbortedListeners, cb)
end

function CustomerService.dismissCustomersOnLoketClosed(plotIndex: number): number
	local qState = plotQueues[plotIndex]
	if not qState then
		return 0
	end
	local now = os.clock()
	local dismissed = 0
	for _, rt in pairs(qState.customers) do
		local rec = rt.record
		if rec.state ~= "LEAVING_HAPPY" and rec.state ~= "LEAVING_ANGRY" then
			local leaveDur = computeExitLeaveDuration(qState, rt)
			releaseCustomerSeat(qState, rt)
			rec.state = "LEAVING_HAPPY"
			rec.nodeType = "none"
			rec.nodeIndex = 0
			rec.counterIndex = nil
			rt.arriveAt = nil
			rt.postponedUntil = nil
			rt.removeAt = now + leaveDur
			fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
			dismissed += 1
		end
	end
	table.clear(qState.queueOrder)
	table.clear(qState.seatOccupant)
	table.clear(qState.counterCustomerId)

	local playerData = EconomyService.getPlayerData(qState.owner)
	if playerData then
		for cIdx = 1, MAX_COUNTERS do
			if PlotService.isCounterUnlocked(playerData.upgrades, cIdx) then
				updateCounterPrompt(qState, cIdx)
			end
		end
	end
	return dismissed
end

export type SpawnTestCustomerOptions = {
	archetypeId: string?,
	serviceId: string?,
	paymentMethod: string?,
	counterIndex: number?,
	paidAmount: number?,
	expectedChange: number?,
	billCount: number?,
	unitAmount: number?,
	isVIP: boolean?,
	immediate: boolean?,
	replaceCounter: boolean?,
	pauseAutoSpawnSec: number?,
}

function CustomerService.spawnTestCustomer(
	plotIndex: number,
	optsOrArch: (SpawnTestCustomerOptions | string)?,
	argServiceId: string?,
	argPaymentMethod: string?,
	argCounterIndex: number?
): ({ [string]: any }?, string?)
	local qState = plotQueues[plotIndex]
	if not qState then
		return nil, "Plot_" .. tostring(plotIndex) .. " belum terdaftar di CustomerService."
	end
	local playerData = EconomyService.getPlayerData(qState.owner)
	if not playerData then
		return nil, "PlayerData pemilik plot tidak ditemukan."
	end

	local opts: SpawnTestCustomerOptions = {}
	if typeof(optsOrArch) == "table" then
		opts = optsOrArch :: SpawnTestCustomerOptions
	else
		opts = {
			archetypeId = if typeof(optsOrArch) == "string" and optsOrArch ~= "" then optsOrArch else nil,
			serviceId = if typeof(argServiceId) == "string" and argServiceId ~= "" then argServiceId else nil,
			paymentMethod = if typeof(argPaymentMethod) == "string" and argPaymentMethod ~= "" then argPaymentMethod else nil,
			counterIndex = if typeof(argCounterIndex) == "number" then argCounterIndex else nil,
		}
	end

	if typeof(opts.pauseAutoSpawnSec) == "number" and opts.pauseAutoSpawnSec > 0 then
		qState.nextSpawnAt = math.max(qState.nextSpawnAt, os.clock() + opts.pauseAutoSpawnSec)
	end

	-- 1. Pilih archetype (mendukung opts.isVIP = true otomatis memakai vip_juragan bila archetypeId tidak disebut)
	local arch: any = nil
	if typeof(opts.archetypeId) == "string" and opts.archetypeId ~= "" then
		local cfgArchs = (CustomersConfig :: any).Archetypes
		arch = (cfgArchs and cfgArchs[opts.archetypeId]) or FALLBACK_M2_ARCHETYPES[opts.archetypeId]
		if not arch then
			return nil, "Archetype tidak dikenali: " .. tostring(opts.archetypeId)
		end
	elseif opts.isVIP == true then
		local cfgArchs = (CustomersConfig :: any).Archetypes
		arch = (cfgArchs and cfgArchs.vip_juragan) or FALLBACK_M2_ARCHETYPES.vip_juragan
	else
		arch = pickArchetype(playerData, qState.owner)
	end

	-- 2. Pilih layanan PPOB
	local svc: TransactionsConfig.ServiceConfig? = nil
	if typeof(opts.serviceId) == "string" and opts.serviceId ~= "" then
		svc = resolveServiceConfig(opts.serviceId)
		if not svc then
			return nil, "ServiceId tidak dikenali: " .. tostring(opts.serviceId)
		end
	else
		svc = pickUnlockedServiceM2(playerData, arch)
	end
	local chosenSvc = svc :: TransactionsConfig.ServiceConfig

	-- 3. Susun TransactionOrder deterministik
	local isVip = (opts.isVIP == true) or (arch.isVIP == true) or (arch.id == "vip_juragan")
	local isFraud = (not isVip) and (arch.isFraud == true or arch.id == "penipu_kasbon")
	local billCount = if typeof(opts.billCount) == "number" and opts.billCount >= 1
		then math.clamp(math.floor(opts.billCount), 1, 10)
		else chosenSvc.minBills
	local unitAmount = if typeof(opts.unitAmount) == "number" and opts.unitAmount >= 1000
		then math.floor(opts.unitAmount)
		else chosenSvc.unitAmounts[1]
	local totalBill = unitAmount * billCount
	local vipCommMult = CustomersConfig.VIPCommissionMult or 3.0
	local baseComm = math.floor(chosenSvc.commissionPerUnit * billCount * (if isVip then vipCommMult else 1.0))

	local rawMethod = if typeof(opts.paymentMethod) == "string" then string.lower(opts.paymentMethod) else "cash"
	local wantQris = (rawMethod == "qris") and not isFraud
	local paymentMethod: Types.PaymentMethod = if wantQris then "qris" else "cash"
	local paidAmount: number
	local expectedChange: number
	local tenderedNotes: { [string]: number }

	if wantQris then
		paidAmount = totalBill
		expectedChange = 0
		tenderedNotes = {}
	elseif typeof(opts.paidAmount) == "number" and opts.paidAmount >= totalBill then
		paidAmount = math.floor(opts.paidAmount)
		expectedChange = paidAmount - totalBill
		tenderedNotes = decomposeNotesSafe(paidAmount)
	elseif typeof(opts.expectedChange) == "number" and opts.expectedChange >= 0 then
		expectedChange = math.floor(opts.expectedChange)
		paidAmount = totalBill + expectedChange
		tenderedNotes = decomposeNotesSafe(paidAmount)
	else
		paidAmount, expectedChange, tenderedNotes = choosePaymentForOrder(totalBill, playerData, arch, true)
	end

	local qrisUnlocked = (tonumber((playerData.upgrades :: any).qris_unlock) or 0) >= 1
	local supportsQris = (qrisUnlocked or wantQris) and not isFraud
	local prefersQris = wantQris or (supportsQris and (arch.prefersQris == true))

	local order: Types.TransactionOrder = {
		serviceId = chosenSvc.id :: Types.ServiceId,
		idpel = generateIdpel(chosenSvc.idpelPrefix, chosenSvc.idpelLength),
		billCount = billCount,
		unitAmount = unitAmount,
		totalBill = totalBill,
		baseCommission = baseComm,
		paymentMethod = paymentMethod,
		paidAmount = paidAmount,
		expectedChange = expectedChange,
		isVIP = isVip,
		isFraud = isFraud,
	}

	qState.seq += 1
	qState.spawnedCount += 1
	local names = if typeof(arch.displayNames) == "table" and #arch.displayNames > 0 then arch.displayNames else { "Warga Kampung" }
	local greetings = if typeof(arch.greetings) == "table" and #arch.greetings > 0 then arch.greetings else { "Halo Bang, mau transaksi PPOB!" }
	local displayName = names[((qState.seq - 1) % #names) + 1]
	local greeting = greetings[((qState.seq - 1) % #greetings) + 1]

	local acLv = tonumber((playerData.upgrades :: any).ac_level) or 0
	local acCfg = (UpgradesConfig :: any).ac_level
	local acTier = acCfg and acCfg.tiers and (acCfg.tiers[acLv] or acCfg.tiers[0])
	local patienceMax = math.max(90, tonumber(arch.patienceMax) or 90)
	local drainRate = (acTier and acTier.patienceDrainMult) or 1.0
	local fraudHint = if isFraud then (arch.fraudHint or "Terindikasi kasbon / bukti transfer editan!") else nil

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

	local origCashPaid = if wantQris then (math.ceil(totalBill / 50000) * 50000) else paidAmount
	local origCashChange = origCashPaid - totalBill
	local origNotesCopy = decomposeNotesSafe(origCashPaid)
	local rawTestTipMult = tonumber(arch.tipMultiplier) or 1.0
	local resolvedTestTipMult = if isVip
		then math.max(rawTestTipMult, CustomersConfig.VIPTipMult or 2.5)
		else rawTestTipMult

	local rt: PlotCustomerRuntime = {
		record = record,
		archetypeTipMult = resolvedTestTipMult,
		usedManualIdpel = false,
		arriveAt = nil,
		removeAt = nil,
		lastPatienceBroadcastAt = now,
		seatNodeName = nil,
		seatIndex = nil,
		tenderedNotes = tenderedNotes,
		origCashPaid = origCashPaid,
		origCashChange = origCashChange,
		origTenderedNotes = origNotesCopy,
		isFraud = isFraud,
		fraudHint = fraudHint,
		fraudKind = if isFraud then (arch.fraudMode or "KASBON_MODUS") else nil,
		postponedUntil = nil,
		postponedOnce = false,
		askedExactCash = false,
		askedExactAccepted = false,
		exactCashChance = tonumber(arch.exactCashAcceptChance or arch.exactCashChance) or 0.75,
		supportsQris = supportsQris,
		prefersQris = prefersQris,
		permenUsed = 0,
		speedBoostUsed = false,
	}

	local targetCounter: number? = nil
	if typeof(opts.counterIndex) == "number" then
		local cIdx = math.floor(opts.counterIndex)
		if cIdx >= 1 and cIdx <= MAX_COUNTERS then
			local existingId = qState.counterCustomerId[cIdx]
			if existingId then
				if opts.replaceCounter == false then
					return nil, "Counter_" .. tostring(cIdx) .. " masih ditempati pelanggan " .. existingId
				end
				local oldRt = qState.customers[existingId]
				if oldRt then
					releaseCustomerSeat(qState, oldRt)
				end
				qState.customers[existingId] = nil
				qState.counterCustomerId[cIdx] = nil
				fireAll("CustomerRemoved", { plotIndex = plotIndex, id = existingId })
			end
			targetCounter = cIdx
		end
	else
		targetCounter = findFirstFreeCounter(qState, playerData)
	end

	qState.customers[customerId] = rt

	if targetCounter then
		qState.counterCustomerId[targetCounter] = customerId
		record.nodeType = "counter"
		record.nodeIndex = targetCounter
		record.counterIndex = targetCounter
		if opts.immediate == true then
			record.state = "WAITING_INPUT"
			rt.arriveAt = nil
		else
			record.state = "APPROACHING_COUNTER"
			local spot = getCustomerSpot(qState.plotIndex, targetCounter)
			rt.arriveAt = now + math.min(0.85, computeWalkSeconds(plot, "SpawnPoint", spot))
		end
		updateCounterPrompt(qState, targetCounter)
	else
		table.insert(qState.queueOrder, customerId)
		local seatingLevel = tonumber((playerData.upgrades :: any).seating_level) or 0
		local availableSeats = PlotService.getAvailableSeatNodes(qState.plotIndex, seatingLevel)
		local freeSeat = if #availableSeats > 0 then findFreeSeatIndex(qState, #availableSeats) else nil
		if freeSeat then
			qState.seatOccupant[freeSeat] = customerId
			rt.seatIndex = freeSeat
			rt.seatNodeName = string.format("SeatNode_%02d", freeSeat)
			record.nodeType = "seat"
			record.nodeIndex = freeSeat
			record.state = "QUEUING_SEATED"
			rt.arriveAt = if opts.immediate == true then nil else (now + 0.85)
		else
			local standIdx = 0
			for _, qId in ipairs(qState.queueOrder) do
				local other = qState.customers[qId]
				if other and other.record.nodeType ~= "seat" then
					standIdx += 1
				end
			end
			record.nodeType = "queue"
			record.nodeIndex = math.max(1, standIdx)
			record.state = "QUEUING_STANDING"
			rt.arriveAt = if opts.immediate == true then nil else (now + 0.85)
		end
	end

	local payload = serializeRecord(qState.plotIndex, rt)
	fireAll("CustomerSpawned", payload)
	if isVip then
		fireFX(qState.owner, "vip_spawned", qState.plotIndex, targetCounter or 1, {
			customerId = customerId,
			displayName = displayName,
		})
	end
	return payload, nil
end

-- Memunculkan 1 pelanggan VIP (`vip_juragan`) ke loket/antrean pemain tanpa menggusur pelanggan yang sedang dilayani.
function CustomerService.spawnVIPCustomer(plotIndex: number): (boolean, string?)
	local qState = plotQueues[plotIndex]
	if not qState then
		return false, "Loket belum aktif."
	end
	if PlotService.isRestMode(plotIndex) then
		return false, "Loket sedang TUTUP! Buka loket dulu untuk memanggil pelanggan VIP."
	end
	local playerData = EconomyService.getPlayerData(qState.owner)
	if not playerData then
		return false, "Data pemain tidak ditemukan."
	end

	local freeCounter = findFirstFreeCounter(qState, playerData)
	local maxQueue = getMaxQueueCapacity(qState.plotIndex, playerData)
	if not freeCounter and #qState.queueOrder >= maxQueue then
		return false, "Antrean loket sedang penuh."
	end

	local payload, err = CustomerService.spawnTestCustomer(plotIndex, {
		archetypeId = "vip_juragan",
		isVIP = true,
		immediate = false,
		replaceCounter = false,
	})
	if not payload then
		return false, err or "Gagal memanggil pelanggan VIP."
	end

	EconomyService.sendToast(
		qState.owner,
		"info",
		string.format("★ Pelanggan VIP %s datang ke loketmu! Komisi ×3 & tip ×2.5 menanti!", tostring(payload.displayName))
	)
	return true, tostring(payload.id)
end

function CustomerService.registerPlot(plotIndex: number, owner: any)
	local isSynth = isSyntheticOwner(owner)
	plotQueues[plotIndex] = {
		plotIndex = plotIndex,
		owner = owner,
		customers = {},
		queueOrder = {},
		seatOccupant = {},
		counterCustomerId = {},
		nextSpawnAt = os.clock() + (CustomersConfig.FirstSpawnDelaySec or 1.0),
		seq = 0,
		spawnedCount = 0,
		hasOwnerEnteredLoket = isSynth,
		hasCompletedSessionTx = isSynth,
	}
	-- Pastikan DisruptionService juga aktif untuk plot ini (idempoten)
	DisruptionService.registerPlot(plotIndex, owner)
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
	DisruptionService.unregisterPlot(plotIndex)
end

function CustomerService.sendSnapshotToPlayer(player: Player)
	for plotIndex, qState in pairs(plotQueues) do
		for _, rt in pairs(qState.customers) do
			fireOne(player, "CustomerSpawned", serializeRecord(plotIndex, rt))
		end
	end
end

local function stepPlot(qState: PlotQueueState, now: number, dt: number)
	local playerData = EconomyService.getPlayerData(qState.owner)
	if not playerData then
		return
	end

	if not qState.hasOwnerEnteredLoket and isRealPlayer(qState.owner) then
		if PlotService.isPlayerInsideOwnLoketBuilding(qState.owner) then
			qState.hasOwnerEnteredLoket = true
		end
	end

	local graceActive = isInitialGraceActive(qState)
	local isClosed = PlotService.isRestMode(qState.plotIndex)

	-- 1. Cek spawn pelanggan baru (berhenti otomatis saat mode TUTUP/ISTIRAHAT!)
	if not isClosed and now >= qState.nextSpawnAt then
		if not (graceActive and CustomerService.getActiveCustomerCount(qState.plotIndex) >= 2) then
			spawnCustomerForPlot(qState)
		end
		local signLv = tonumber((playerData.upgrades :: any).sign_level) or 0
		local signCfg = (UpgradesConfig :: any).sign_level
		local signTier = signCfg and signCfg.tiers and (signCfg.tiers[signLv] or signCfg.tiers[0])
		local signMult = (signTier and signTier.spawnMult) or 1.0
		local worldMult = WorldCycleService.getSpawnRateMultiplier()
		local eventTrafficMult = EventService.getBillTrafficMult()
		local counterBonus = 1 + (#getUnlockedCounterList(playerData) - 1) * 0.25
		local totalSpawnMult = signMult * worldMult * counterBonus * eventTrafficMult
		local baseInt = CustomersConfig.BaseSpawnIntervalSec or 5.2
		local minInt = math.max(1.35, (CustomersConfig.MinSpawnIntervalSec or 3.5) / math.max(1, counterBonus * math.max(1, eventTrafficMult)))
		local interval = math.max(minInt, baseInt / math.max(0.2, totalSpawnMult))
		qState.nextSpawnAt = now + interval
	end

	local seatingLv = tonumber((playerData.upgrades :: any).seating_level) or 0
	local seatCfg = (UpgradesConfig :: any).seating_level
	local seatTier = seatCfg and seatCfg.tiers and (seatCfg.tiers[seatingLv] or seatCfg.tiers[0])
	local seatedDrainMult = (seatTier and seatTier.seatedDrainMult) or 0.75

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
			fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, rt))
			if rec.counterIndex then
				updateCounterPrompt(qState, rec.counterIndex)
			end
		end

		-- Jeda kesabaran jika pelanggan sedang POSTPONE (Tunda & Tukar)
		local isPostponed = rt.postponedUntil ~= nil and now < (rt.postponedUntil :: number)
		if rt.postponedUntil and not isPostponed then
			rt.postponedUntil = nil
			fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, rt))
		end

		local drainFactor = 0
		if graceActive then
			rec.patience = rec.patienceMax
		elseif not isClosed and not isPostponed then
			if rec.state == "QUEUING_STANDING" or rec.state == "WAITING_INPUT" then
				drainFactor = 1.0
			elseif rec.state == "QUEUING_SEATED" then
				drainFactor = seatedDrainMult
			elseif rec.state == "CASH_HANDLING" or rec.state == "AWAITING_PAYMENT" then
				drainFactor = 0.35
			elseif rec.state == "PC_STALLED" or rec.state == "PRINTER_JAMMED" then
				drainFactor = 0.15
			end
		end

		if drainFactor > 0 then
			rec.patience = math.max(0, rec.patience - (rec.drainRatePerSec * drainFactor * dt))
			if rec.patience <= 0 then
				local oldCounterIdx = rec.counterIndex
				local leaveDur = computeExitLeaveDuration(qState, rt)
				if oldCounterIdx and qState.counterCustomerId[oldCounterIdx] == cId then
					qState.counterCustomerId[oldCounterIdx] = nil
				else
					local idx = table.find(qState.queueOrder, cId)
					if idx then
						table.remove(qState.queueOrder, idx)
					end
				end
				releaseCustomerSeat(qState, rt)

				rec.state = "LEAVING_ANGRY"
				rec.nodeType = "none"
				rec.counterIndex = nil
				rt.removeAt = now + leaveDur

				if oldCounterIdx then
					DisruptionService.clearCounterDisruptions(qState.plotIndex, oldCounterIdx)
					for _, cb in ipairs(counterAbortedListeners) do
						task.spawn(cb, qState.plotIndex, oldCounterIdx, cId)
					end
				end

				-- Penipu yang pergi karena kesal tidak mengurangi reputasi pemilik loket!
				if not rt.isFraud then
					EconomyService.penalizeAngryLeave(qState.owner)
					fireFX(qState.owner, "customer_angry", qState.plotIndex, oldCounterIdx or 1, {
						customerId = cId,
						displayName = rec.displayName,
					})
					EconomyService.sendToast(
						qState.owner,
						"warn",
						string.format("%s kesal kelamaan menunggu dan pergi! (-1 Reputasi)", rec.displayName)
					)
				else
					EconomyService.sendToast(
						qState.owner,
						"info",
						string.format("%s (penipu kasbon) batal beraksi dan pergi sendiri!", rec.displayName)
					)
				end

				EconomyService.syncState(qState.owner, qState.plotIndex)
				fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, rt))
				reassignQueueLayout(qState)
				promoteNextInQueue(qState)
			elseif now - rt.lastPatienceBroadcastAt >= 1.5 then
				rt.lastPatienceBroadcastAt = now
				fireAll("CustomerUpdated", serializeRecord(qState.plotIndex, rt))
			end
		end
	end

	for _, cId in ipairs(toRemove) do
		qState.customers[cId] = nil
		fireAll("CustomerRemoved", { plotIndex = qState.plotIndex, id = cId })
	end
end

function CustomerService.init(remotes: Folder)
	if initialized then
		return
	end
	initialized = true
	remotesFolder = remotes

	PlotService.onRestModeChanged(function(_player: Player, plotIndex: number, isRest: boolean)
		local qState = plotQueues[plotIndex]
		if not qState then
			return
		end
		if isRest then
			CustomerService.dismissCustomersOnLoketClosed(plotIndex)
		else
			local playerData = EconomyService.getPlayerData(qState.owner)
			if playerData then
				for cIdx = 1, MAX_COUNTERS do
					if PlotService.isCounterUnlocked(playerData.upgrades, cIdx) then
						updateCounterPrompt(qState, cIdx)
					end
				end
			end
			qState.nextSpawnAt = math.min(qState.nextSpawnAt, os.clock() + 1.5)
		end
	end)

	task.spawn(function()
		local lastTime = os.clock()
		while true do
			task.wait(CustomersConfig.PatienceTickSec or 0.25)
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
