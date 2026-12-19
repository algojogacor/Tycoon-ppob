--!strict
-- CustomerService.luau
-- State machine antrean pelanggan 100% DATA-ONLY di server (nol Humanoid, nol PathfindingService).
-- Milestone 2: Mendukung seluruh 7 layanan PPOB, demand surge WorldCycleService, restMode (ISTIRAHAT),
-- kursi tunggu SeatNode_01..08 (kirim seatNodeName), multi-counter 1..3, QRIS, Tunda & Tukar (POSTPONE),
-- serta archetype M2 termasuk mahasiswa_skripsi, pedagang_pasar, vip_juragan, dan penipu_kasbon.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local Neighbourhood = require(ReplicatedStorage.Shared.Config.Neighbourhood)
local OpeningConfig = require(ReplicatedStorage.Shared.Config.OpeningConfig)
local IdpelFormat = require(ReplicatedStorage.Shared.IdpelFormat)
local PPOBConfig = require(ReplicatedStorage.Shared.Config.PPOBConfig)
local Route = require(ReplicatedStorage.Shared.CustomerRoute)
local Opening = require(script.Parent.OpeningService)
local Invitations = require(script.Parent.InvitationService)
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

export type OverchangeTrait = "jujur" | "aji_mumpung"
export type UnderchangeTrait = "santai" | "kecewa" | "tegas"
export type CustomerMediaType = Types.CustomerMediaType
export type CustomerReactionCode =
	"admin_complain"
	| "admin_walkout"
	| "wrong_idpel_reject"
	| "overchange_honest"
	| "overchange_keep"
	| "underchange_chill"
	| "underchange_annoyed"
	| "underchange_demand"
	| "cashier_tired"
	| "clarify_idpel"

export type PPOBCustomerMeta = {
	mediaType: CustomerMediaType,
	productId: string,
	productNaturalLabel: string,
	writtenName: string?,
	ambiguousIndex: number?,
	ambiguousPair: string?,
	clarified: boolean,
	spokenIntro: string?,
	clarifyLine: string,
	transferBankCode: string?,
	transferCity: string?,
	transferNote: string?,
	transferAmount: number?,
	paperSeed: number,
	bankId: string?,
	bankName: string?,
	cityName: string?,
	transferBerita: string?,
	senderKtp: string?,
	senderJob: string?,
	senderPhone: string?,
	senderAddress: string?,
	bpjsVaNumber: string?,
	prefersVa: boolean?,
	operatorName: string?,
	spokenOperatorName: string?,
	operatorMismatch: boolean?,
}

export type PlotCustomerRuntime = {
	spawnedAt: number?,
	invitedFrom: string?,
	invitedOrigin: Vector3?,
	approachPoints: { Vector3 }?,
	appearanceSeed: number?,
	specialId: string?,
	happyLine: string?,
	angryLine: string?,
	missionId: string?,
	overchangeTrait: OverchangeTrait,
	underchangeTrait: UnderchangeTrait,
	adminFeeProtested: boolean,
	ppobMeta: PPOBCustomerMeta?,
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
	isSpawning: boolean,
	clearEpoch: number,
	nextTiredQuipAt: number,
	wasRollingDoorClosed: boolean,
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
type StoryCustomerRequest = {
	archetypeId: string,
	displayName: string?,
	greeting: string?,
	missionId: string?,
}
local pendingStoryCustomers: { [number]: StoryCustomerRequest } = {}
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

local FICTIONAL_BANKS: { { id: string, name: string } } = {
	{ id = "bkh", name = "Bank Kampung Harapan (BKH)" },
	{ id = "bnu", name = "Bank Nusantara (BNU)" },
	{ id = "bws", name = "Bank Warga Sejahtera (BWS)" },
	{ id = "bsm", name = "Bank Sawah Makmur (BSM)" },
}

local FICTIONAL_CITIES: { string } = {
	"Kota Tasikmalaya",
	"Kab. Bogor",
	"Kota Bandung",
	"Kab. Cirebon",
	"Kab. Garut",
	"Kota Surakarta",
}

local TRANSFER_NOTES: { string } = {
	"BAYAR DAGANGAN",
	"KIRIM KELUARGA",
	"SETOR GROSIR",
	"UANG KULIAH ANAK",
	"BELANJA WARUNG",
	"CICILAN MOTOR",
}

local SENDER_JOBS: { string } = {
	"Wiraswasta",
	"Pedagang Pasar",
	"Karyawan Swasta",
	"Ibu Rumah Tangga",
	"Perangkat Desa",
}

local TIRED_CASHIER_QUIPS: { string } = {
	"Kasirnya ngantuk berat tuh, matanya udah lima watt...",
	"Mas/Mbak kasir ngantuk ya? Tidur dulu gih biar nggak salah ketik!",
	"Aduh kasirnya nguap terus, semoga kembalian saya nggak salah hitung...",
	"Begadang jaga loket ya? Hati-hati salah pencet nomor pelanggan lho!",
}

local function formatRupiahShort(amount: number): string
	local absVal = math.max(0, math.floor(math.abs(amount) + 0.5))
	local s = tostring(absVal)
	local rev = string.reverse(s)
	local grouped = string.gsub(rev, "(%d%d%d)", "%1.")
	local clean = string.reverse(grouped)
	if string.sub(clean, 1, 1) == "." then
		clean = string.sub(clean, 2)
	end
	return "Rp" .. clean
end

local function isPlotRollingDoorClosed(plotIndex: number): boolean
	local plot = PlotService.getPlotModel(plotIndex)
	return plot ~= nil and plot:GetAttribute("RollingDoorClosed") == true
end

local function isPlotEntryBlocked(plotIndex: number): boolean
	return PlotService.isRestMode(plotIndex) or isPlotRollingDoorClosed(plotIndex)
end

local function resolveOwnerTiredLevel(owner: any, playerData: Types.PlayerData?): number
	if typeof(owner) == "Instance" and owner:IsA("Player") then
		local attrLv = tonumber(owner:GetAttribute("TiredLevel"))
		if attrLv and attrLv > 0 then
			return math.floor(attrLv)
		end
	end
	if playerData then
		local pdAny: any = playerData
		if typeof(pdAny.nightState) == "table" then
			local nsLv = tonumber(pdAny.nightState.tiredLevel)
			if nsLv and nsLv > 0 then
				return math.floor(nsLv)
			end
		end
		local directLv = tonumber(pdAny.tiredLevel)
		if directLv and directLv > 0 then
			return math.floor(directLv)
		end
	end
	return 0
end

local function rollCustomerTraits(arch: any, isFirst: boolean): (OverchangeTrait, UnderchangeTrait)
	if isFirst then
		return "jujur", "santai"
	end
	local isFraud = arch and (arch.isFraud == true or arch.id == "penipu_kasbon")
	local isVip = arch and (arch.isVIP == true or arch.id == "vip_juragan")

	local overTrait: OverchangeTrait
	if isFraud then
		overTrait = "aji_mumpung"
	else
		-- Peluang adil sesuai spek Fase 3: ~60% jujur mengembalikan vs ~40% aji mumpung bawa pergi
		overTrait = if rng:NextNumber() < 0.60 then "jujur" else "aji_mumpung"
	end

	local underTrait: UnderchangeTrait
	if isVip then
		underTrait = if rng:NextNumber() < 0.55 then "tegas" else "kecewa"
	else
		-- Peluang adil sesuai spek Fase 3: ~35% santai, ~35% kecewa (-2..-4 Rep), ~30% tegas menagih di tempat
		local r = rng:NextNumber()
		if r < 0.35 then
			underTrait = "santai"
		elseif r < 0.70 then
			underTrait = "kecewa"
		else
			underTrait = "tegas"
		end
	end
	return overTrait, underTrait
end

local function mapServiceToPPOBProductId(serviceId: string, _seedNum: number): string
	local low = string.lower(tostring(serviceId))
	return PPOBConfig.resolveProductId(low) or low
end

local VALID_MEDIA_TYPES: { [string]: boolean } = {
	kertas_rapi = true,
	kertas_coretan = true,
	struk_lecek = true,
	kartu_resmi = true,
	lisan = true,
}

local AMBIGUOUS_DIGIT_PAIRS: { [string]: string } = {
	["1"] = "7",
	["7"] = "1",
	["0"] = "6",
	["6"] = "0",
	["3"] = "8",
	["8"] = "3",
}

local function formatGroupedDigits(rawIdpel: string): string
	local clean = string.gsub(tostring(rawIdpel or ""), "%D", "")
	if #clean <= 4 then
		return clean
	end
	local parts: { string } = {}
	local idx = 1
	while idx <= #clean do
		table.insert(parts, string.sub(clean, idx, math.min(#clean, idx + 3)))
		idx += 4
	end
	return table.concat(parts, " ")
end

local function pickAmbiguousDigitForCoretan(
	order: Types.TransactionOrder,
	seedNum: number,
	allowMutateIdpel: boolean
): (number?, string?)
	local clean = string.gsub(tostring(order.idpel or ""), "%D", "")
	if #clean < 5 then
		return nil, nil
	end
	-- Utamakan pasangan klasik tulisan tangan '1' <-> '7' pada bagian ekor setelah 3 digit prefix
	local startPos = math.min(4, #clean)
	for pos = startPos, #clean do
		local ch = string.sub(clean, pos, pos)
		if ch == "1" or ch == "7" then
			return pos, AMBIGUOUS_DIGIT_PAIRS[ch]
		end
	end
	for pos = startPos, #clean do
		local ch = string.sub(clean, pos, pos)
		local pair = AMBIGUOUS_DIGIT_PAIRS[ch]
		if pair then
			return pos, pair
		end
	end
	if allowMutateIdpel then
		local injectPos = math.min(#clean, 5 + (seedNum % math.max(1, #clean - 4)))
		local injectChar = if (seedNum % 2) == 0 then "1" else "7"
		local updated = string.sub(clean, 1, injectPos - 1) .. injectChar .. string.sub(clean, injectPos + 1)
		order.idpel = updated
		return injectPos, AMBIGUOUS_DIGIT_PAIRS[injectChar]
	end
	return nil, nil
end

local function chooseCustomerMediaType(
	prodId: string,
	servedCount: number,
	isFirst: boolean,
	seedNum: number,
	seqNum: number,
	forcedMedia: any
): CustomerMediaType
	if typeof(forcedMedia) == "string" and VALID_MEDIA_TYPES[forcedMedia] then
		return forcedMedia :: CustomerMediaType
	end
	if isFirst or servedCount < 1 then
		return "kertas_rapi"
	end
	if servedCount < 2 then
		local isMonthlyBill = prodId == "pln_postpaid" or prodId == "pdam_kota" or prodId == "pdam_kab"
		local hasOfficialCard = prodId == "pln_prepaid"
			or prodId == "pln_postpaid"
			or prodId == "bpjs"
			or prodId == "pdam_kota"
			or prodId == "pdam_kab"
		if isMonthlyBill and (seqNum % 2) == 1 then
			return "struk_lecek"
		elseif hasOfficialCard and (seqNum % 2) == 0 then
			return "kartu_resmi"
		end
		return "kertas_rapi"
	end

	local mix = seedNum + seqNum * 7
	if prodId == "transfer_bank" then
		return if (mix % 3) == 0 then "kertas_coretan" else "kertas_rapi"
	elseif prodId == "pulsa" or prodId == "topup_ewallet" then
		local pool: { CustomerMediaType } = { "lisan", "kertas_rapi", "kertas_coretan" }
		return pool[(mix % #pool) + 1]
	elseif prodId == "pln_postpaid" or prodId == "pdam_kota" or prodId == "pdam_kab" then
		-- Tagihan bulanan: warga sering membawa struk bulan lalu (40%) seperti di loket asli
		local pool: { CustomerMediaType } = { "struk_lecek", "struk_lecek", "kartu_resmi", "kertas_rapi", "kertas_coretan" }
		return pool[(mix % #pool) + 1]
	elseif prodId == "wifi" or prodId == "cicilan" or prodId == "pbb" then
		local pool: { CustomerMediaType } = { "kertas_rapi", "kertas_coretan", "struk_lecek", "lisan" }
		return pool[(mix % #pool) + 1]
	else
		local pool: { CustomerMediaType } = { "kertas_rapi", "kertas_coretan", "struk_lecek", "kartu_resmi", "lisan" }
		return pool[(mix % #pool) + 1]
	end
end

local function buildPPOBCustomerMeta(
	order: Types.TransactionOrder,
	displayName: string,
	playerData: Types.PlayerData?,
	seedNum: number,
	seqNum: number,
	isFirst: boolean,
	opts: { [string]: any }?
): PPOBCustomerMeta
	local prodId = mapServiceToPPOBProductId(tostring(order.serviceId), seedNum)
	local servedCount = if playerData
		then math.max(tonumber(playerData.totalCustomersServed) or 0, tonumber(playerData.tutorialsCompleted) or 0)
		else 0
	local forcedMedia = if opts then opts.mediaType else nil
	local forceAmbiguous = opts ~= nil and opts.forceAmbiguous == true
	local allowMutateIdpel = false -- Nomor warga bersifat persisten per warga/layanan (tidak pernah dimutasi coretan)
	local mediaType = chooseCustomerMediaType(prodId, servedCount, isFirst, seedNum, seqNum, forcedMedia)
	local paperSeed = ((seedNum * 31 + seqNum * 997) % 100000) + 1

	local bankCode: string? = nil
	local bankIdLow: string? = nil
	local bankNameFull: string? = nil
	local city: string? = nil
	local note: string? = nil
	local job: string? = nil
	local ktp: string? = nil
	local phone: string? = nil
	local addr: string? = nil
	local transferAmount: number? = nil

	if prodId == "transfer_bank" then
		local bank = FICTIONAL_BANKS[((seedNum + seqNum) % #FICTIONAL_BANKS) + 1]
		bankIdLow = bank.id
		bankCode = string.upper(bank.id)
		bankNameFull = bank.name
		city = FICTIONAL_CITIES[((seedNum // 3 + seqNum) % #FICTIONAL_CITIES) + 1]
		note = TRANSFER_NOTES[((seedNum // 7 + seqNum) % #TRANSFER_NOTES) + 1]
		job = SENDER_JOBS[((seedNum // 11 + seqNum) % #SENDER_JOBS) + 1]
		local ktpTail = string.format("%010d", (seedNum * 7919 + seqNum * 104729) % 10000000000)
		local hpTail = string.format("%08d", (seedNum * 3571 + seqNum * 65537) % 100000000)
		ktp = "320782" .. ktpTail
		phone = "0852" .. hpTail
		addr = string.format("Kp. Harapan RT %02d/RW 02", ((seqNum % 6) + 1))
		transferAmount = math.max(1000, math.floor(order.unitAmount * math.max(1, order.billCount)))
	end

	local ambiguousIndex: number? = nil
	local ambiguousPair: string? = nil
	local isFraudOrder = (order :: any).isFraud == true or (opts ~= nil and opts.isFraud == true)
	if mediaType == "kertas_coretan" and not isFraudOrder and (servedCount >= 2 or forceAmbiguous) then
		ambiguousIndex, ambiguousPair = pickAmbiguousDigitForCoretan(order, seedNum + seqNum, allowMutateIdpel)
	end

	local cleanDigits = string.gsub(tostring(order.idpel or ""), "%D", "")
	local groupedDigits = IdpelFormat.formatForDisplay(prodId, cleanDigits)
	local productNaturalLabel = PPOBConfig.getNaturalProductLabel(prodId, bankCode)

	-- Metadata otentik Indonesia per layanan (BPJS VA, Operator Pulsa, Memori Parsial PDAM 4-5 digit akhir)
	local bpjsVaNumber: string? = nil
	local prefersVa: boolean? = nil
	if prodId == "bpjs" and #cleanDigits == 13 then
		if ((seedNum + seqNum) % 10) < 3 or (opts ~= nil and opts.prefersVa == true) then
			bpjsVaNumber = IdpelFormat.toBpjsVirtualAccount(cleanDigits)
			prefersVa = true
		end
	end

	local operatorName: string? = nil
	local spokenOperatorName: string? = nil
	local operatorMismatch: boolean? = nil
	if prodId == "pulsa" then
		local op = IdpelFormat.getOperatorByMobile(cleanDigits)
		if op then
			operatorName = op.name
			if not isFraudOrder and servedCount >= 2 and ((seedNum * 7 + seqNum * 13) % 100) < 14 then
				local wrongOp = IdpelFormat.getDifferentOperator(op.id, seedNum + seqNum)
				spokenOperatorName = wrongOp.name
				operatorMismatch = true
			end
		end
	end

	local isPdamPartialMemory = (prodId == "pdam_kota" or prodId == "pdam_kab")
		and (mediaType == "struk_lecek" or mediaType == "kartu_resmi")
		and ((seedNum + seqNum) % 2 == 0)

	local writtenName: string? = nil
	if mediaType == "struk_lecek" or mediaType == "kartu_resmi" or isFirst or servedCount < 2 then
		writtenName = displayName
	elseif mediaType == "kertas_rapi" then
		if ((seedNum * 13 + seqNum * 29) % 100) < 65 then
			writtenName = displayName
		end
	elseif mediaType == "kertas_coretan" then
		if ((seedNum * 17 + seqNum * 37) % 100) < 30 then
			writtenName = displayName
		end
	end

	local spokenIntro: string? = nil
	if mediaType == "lisan" then
		if prodId == "pulsa" and (spokenOperatorName or operatorName) then
			local sayOp = spokenOperatorName or operatorName or ""
			spokenIntro = string.format("Tolong pulsa %s ya, nomornya %s.", sayOp, groupedDigits)
		elseif prodId == "bpjs" and prefersVa and bpjsVaNumber then
			spokenIntro = string.format("Bayar BPJS lewat VA ya, nomornya %s.", IdpelFormat.formatForDisplay("bpjs", bpjsVaNumber))
		else
			local templates = {
				string.format("Tolong %s ya, nomornya %s.", productNaturalLabel, groupedDigits),
				string.format("Misi, mau bayar %s, catat nomornya ya: %s.", productNaturalLabel, groupedDigits),
				string.format("Mas/Mbak, %s nomor %s ya, saya hafal di luar kepala.", productNaturalLabel, groupedDigits),
			}
			spokenIntro = templates[((seedNum + seqNum) % #templates) + 1]
		end
	elseif isPdamPartialMemory and #cleanDigits >= 5 then
		local tailLen = if (seedNum % 2) == 0 then 4 else 5
		local tail = string.sub(cleanDigits, #cleanDigits - tailLen + 1, #cleanDigits)
		local docName = if mediaType == "kartu_resmi" then "kartu" else "struk bulan lalu"
		spokenIntro = string.format("Bayar %s ya, yang belakangnya %s. Lengkapnya ada di %s ini.", productNaturalLabel, tail, docName)
	end

	local clarifyLine: string
	if ambiguousIndex ~= nil then
		local realChar = string.sub(cleanDigits, ambiguousIndex, ambiguousIndex)
		clarifyLine = string.format(
			"Maaf coretan saya buru-buru ya, urutan ke-%d itu angka %s. Lengkapnya %s atas nama %s.",
			ambiguousIndex,
			realChar,
			groupedDigits,
			displayName
		)
	elseif operatorMismatch and operatorName and spokenOperatorName then
		clarifyLine = string.format(
			"Eh maaf Mas/Mbak, ternyata nomor %s itu kartu %s ya, bukan %s! Prosesin ke %s aja.",
			groupedDigits,
			operatorName,
			spokenOperatorName,
			operatorName
		)
	elseif prodId == "bpjs" and prefersVa and bpjsVaNumber then
		clarifyLine = string.format(
			"Kartu BPJS saya %s, kalau lewat VA %s atas nama %s ya.",
			groupedDigits,
			IdpelFormat.formatForDisplay("bpjs", bpjsVaNumber),
			displayName
		)
	elseif mediaType == "lisan" then
		clarifyLine = string.format(
			"Saya sebut ulang pelan-pelan ya: %s buat %s, atas nama %s.",
			groupedDigits,
			productNaturalLabel,
			displayName
		)
	elseif prodId == "transfer_bank" and bankCode and transferAmount then
		clarifyLine = string.format(
			"Kirim ke %s rekening %s sebesar %s, atas nama %s ya.",
			bankCode,
			groupedDigits,
			formatRupiahShort(transferAmount),
			displayName
		)
	else
		clarifyLine = string.format(
			"Nomornya %s buat %s ya, atas nama %s.",
			groupedDigits,
			productNaturalLabel,
			displayName
		)
	end

	return {
		mediaType = mediaType,
		productId = prodId,
		productNaturalLabel = productNaturalLabel,
		writtenName = writtenName,
		ambiguousIndex = ambiguousIndex,
		ambiguousPair = ambiguousPair,
		clarified = false,
		spokenIntro = spokenIntro,
		clarifyLine = clarifyLine,
		transferBankCode = bankCode,
		transferCity = city,
		transferNote = note,
		transferAmount = transferAmount,
		paperSeed = paperSeed,
		bankId = bankIdLow,
		bankName = bankNameFull,
		cityName = city,
		transferBerita = note,
		senderKtp = ktp,
		senderJob = job,
		senderPhone = phone,
		senderAddress = addr,
		bpjsVaNumber = bpjsVaNumber,
		prefersVa = prefersVa,
		operatorName = operatorName,
		spokenOperatorName = spokenOperatorName,
		operatorMismatch = operatorMismatch,
	}
end

local function serializeRecord(plotIndex: number, rt: PlotCustomerRuntime): { [string]: any }
	local rec = rt.record
	local isTransferOrder = (rt.ppobMeta ~= nil and rt.ppobMeta.productId == "transfer_bank")
		or rec.order.serviceId == "transfer_bank"
		or rec.order.serviceId == "paket_cod"
	local hidePreInquiryAmounts = (
		rec.state == "WAITING_INPUT"
		or rec.state == "APPROACHING_COUNTER"
		or rec.state == "QUEUING_SEATED"
		or rec.state == "QUEUING_STANDING"
		or rec.state == "SPAWNING"
	) and (not rec.idpelVerified) and (not isTransferOrder)

	local notesCopy: { [string]: number } = {}
	if not hidePreInquiryAmounts then
		for k, v in pairs(rt.tenderedNotes) do
			notesCopy[k] = v
		end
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
			unitAmount = if hidePreInquiryAmounts then 0 else rec.order.unitAmount,
			totalBill = if hidePreInquiryAmounts then 0 else rec.order.totalBill,
			baseCommission = rec.order.baseCommission,
			paymentMethod = rec.order.paymentMethod,
			preferredMethod = if rt.prefersQris then "QRIS" else "CASH",
			paidAmount = if hidePreInquiryAmounts then 0 else rec.order.paidAmount,
			expectedChange = if hidePreInquiryAmounts then 0 else rec.order.expectedChange,
			tenderedNotes = notesCopy,
			isVIP = rec.order.isVIP,
			isFraud = rt.isFraud,
			permenFallbackUsed = rt.permenUsed > 0,
			permenCount = rt.permenUsed,
			tokenCode = (rec.order :: any).tokenCode,
			nominalPokok = if hidePreInquiryAmounts then 0 else (rec.order.nominalPokok or 0),
			loketAdmin = if hidePreInquiryAmounts then 0 else (rec.order.loketAdmin or 0),
		},
		idpelVerified = rec.idpelVerified,
		billCountMatched = rec.billCountMatched,
		timingBonusApplied = rec.timingBonusApplied,
		createdAt = rec.createdAt,
		spawnedAt = rt.spawnedAt,
		invitedFrom = rt.invitedFrom,
		invitedOrigin = rt.invitedOrigin,
		approachPoints = rt.approachPoints,
		appearanceSeed = rt.appearanceSeed,
		specialId = rt.specialId,
		happyLine = rt.happyLine,
		angryLine = rt.angryLine,
		missionId = rt.missionId,
		adminFeeProtested = rt.adminFeeProtested,
		ppobMeta = if rt.ppobMeta then table.clone(rt.ppobMeta) else nil,
		serverTime = os.clock(),
	}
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
			w = math.floor(w * 2.0 + 0.5)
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

local function getOrAssignWargaIdpel(
	playerData: Types.PlayerData?,
	wargaName: string,
	serviceId: string,
	plotIndex: number?
): string
	local prodId = IdpelFormat.canonicalProductId(serviceId)
	local wKey = string.lower(string.match(tostring(wargaName or "warga"), "^%s*(.-)%s*$") or "warga")
	if wKey == "" then
		wKey = "warga"
	end
	local gangIdx = if typeof(plotIndex) == "number" and plotIndex >= 1 and plotIndex <= 6 then math.floor(plotIndex) else 1

	if playerData then
		local anyData: any = playerData
		if typeof(anyData.wargaIdpels) ~= "table" then
			anyData.wargaIdpels = {}
		end
		local map = anyData.wargaIdpels
		local existingWarga = map[wKey]
		if typeof(existingWarga) == "table" and typeof(existingWarga[prodId]) == "string" then
			local okValid = IdpelFormat.validateInput(prodId, existingWarga[prodId])
			if okValid then
				return existingWarga[prodId]
			end
		end
		local fresh = IdpelFormat.generatePersistentIdpel(wargaName, prodId, gangIdx)
		if typeof(existingWarga) ~= "table" then
			local count = 0
			for _ in pairs(map) do
				count += 1
			end
			if count < 64 then
				existingWarga = {}
				map[wKey] = existingWarga
			end
		end
		if typeof(existingWarga) == "table" then
			existingWarga[prodId] = fresh
		end
		return fresh
	end

	return IdpelFormat.generatePersistentIdpel(wargaName, prodId, gangIdx)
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
			string.format("Loket %d (Dilayani Kasir)", counterIndex),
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
		elseif isPlotRollingDoorClosed(qState.plotIndex) then
			PlotService.setCounterPromptStatus(
				qState.plotIndex,
				counterIndex,
				false,
				"Rolling Door Tertutup",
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
			string.format("%s - %s", rt.record.displayName, svcLabel)
		)
	else
		PlotService.setCounterPromptStatus(qState.plotIndex, counterIndex, false, rt.record.displayName .. " sedang berjalan...")
	end
end

local function setPlotSeatNpcOccupant(plotIndex: number, seatIndex: number, customerId: string?)
	local plot = PlotService.getPlotModel(plotIndex)
	local seatPart = getSeatNodePart(plot, seatIndex)
	if seatPart then
		seatPart:SetAttribute("NpcOccupantId", customerId)
	end
end

local function clearAllPlotSeatNpcOccupants(plotIndex: number)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end
	local seatFolder = plot:FindFirstChild("SeatNodes")
	if not seatFolder then
		return
	end
	for _, ch in ipairs(seatFolder:GetChildren()) do
		if ch:IsA("BasePart") then
			ch:SetAttribute("NpcOccupantId", nil)
		end
	end
end

local function releaseCustomerSeat(qState: PlotQueueState, rt: PlotCustomerRuntime)
	if rt.seatIndex then
		if qState.seatOccupant[rt.seatIndex] == rt.record.id then
			qState.seatOccupant[rt.seatIndex] = nil
		end
		setPlotSeatNpcOccupant(qState.plotIndex, rt.seatIndex, nil)
	end
	rt.seatIndex = nil
	rt.seatNodeName = nil
end

local function findFreeSeatIndex(qState: PlotQueueState, availableSeats: { BasePart }): number?
	for sIdx = 1, #availableSeats do
		local seatPart = availableSeats[sIdx]
		if qState.seatOccupant[sIdx] == nil and (not seatPart or seatPart:GetAttribute("PlayerOccupantId") == nil) then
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

		-- Jika sudah duduk pada kursi valid & tidak sedang diduduki pemain, pertahankan kursinya
		local curSeatPart = if qRt.seatIndex then availableSeats[qRt.seatIndex] else nil
		if
			qRt.seatIndex
			and qRt.seatIndex <= seatCount
			and qState.seatOccupant[qRt.seatIndex] == queuedId
			and (not curSeatPart or curSeatPart:GetAttribute("PlayerOccupantId") == nil)
		then
			qRt.record.nodeType = "seat"
			qRt.record.nodeIndex = qRt.seatIndex
			qRt.record.state = "QUEUING_SEATED"
			qRt.seatNodeName = string.format("SeatNode_%02d", qRt.seatIndex)
			setPlotSeatNpcOccupant(qState.plotIndex, qRt.seatIndex, queuedId)
			continue
		end

		-- Jika kursi lama tidak valid, bebaskan
		if qRt.seatIndex then
			releaseCustomerSeat(qState, qRt)
		end

		-- Coba dudukkan di kursi kosong yang tersedia (barisan belakang / menunggu)
		local freeSeat = if seatCount > 0 then findFreeSeatIndex(qState, availableSeats) else nil
		if freeSeat then
			qState.seatOccupant[freeSeat] = queuedId
			qRt.seatIndex = freeSeat
			qRt.seatNodeName = string.format("SeatNode_%02d", freeSeat)
			qRt.record.nodeType = "seat"
			qRt.record.nodeIndex = freeSeat
			qRt.record.state = "QUEUING_SEATED"
			setPlotSeatNpcOccupant(qState.plotIndex, freeSeat, queuedId)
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
	if isPlotRollingDoorClosed(qState.plotIndex) then
		for cIdx = 1, MAX_COUNTERS do
			if PlotService.isCounterUnlocked(playerData.upgrades, cIdx) then
				updateCounterPrompt(qState, cIdx)
			end
		end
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
		-- A queued customer may still be walking from the gate when the till opens.
		rt.arriveAt = math.max(os.clock(), rt.arriveAt or 0) + computeWalkDurationFromPos(fromPos, toSpot, extraStuds)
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

local function pickDistinctAppearanceSeed(qState: PlotQueueState): number
	local usedSkins: { [number]: boolean } = {}
	local usedFaces: { [number]: boolean } = {}
	for _, other in pairs(qState.customers) do
		local s = other.appearanceSeed
		if typeof(s) == "number" then
			usedSkins[s % 8] = true
			usedFaces[(s // 5) % 216] = true
		end
	end
	for attempt = 0, 19 do
		local candidate = (qState.seq * 7919)
			+ (qState.plotIndex * 104729)
			+ (attempt * 1543)
			+ rng:NextInteger(1, 787)
		if (not usedFaces[(candidate // 5) % 216]) and (attempt >= 8 or not usedSkins[candidate % 8]) then
			return candidate
		end
	end
	return qState.seq * 7919 + rng:NextInteger(1, 99991)
end

local function pickSpecialCreatorEasterEgg(qState: PlotQueueState): Neighbourhood.SpecialCreatorSpec?
	local activeSpecial: { [string]: boolean } = {}
	for _, other in pairs(qState.customers) do
		if other.specialId then
			activeSpecial[other.specialId] = true
		end
	end
	local available: { Neighbourhood.SpecialCreatorSpec } = {}
	for _, id in ipairs(Neighbourhood.SpecialCustomerOrder) do
		if not activeSpecial[id] then
			local spec = Neighbourhood.SpecialCustomers[id]
			if spec then
				table.insert(available, spec)
			end
		end
	end
	if #available == 0 then
		return nil
	end
	return available[rng:NextInteger(1, #available)]
end

local function retargetCourtyardTail(plot: Model, pts: { Vector3 }, destPos: Vector3, customerId: string): { Vector3 }
	if #pts < 2 or (pts[#pts] - destPos).Magnitude <= 0.05 then
		return pts
	end
	local gatePos = Route.gate(plot)
	local bestIdx = #pts
	local bestDist = math.huge
	for i = 1, #pts do
		local d = (pts[i] - gatePos).Magnitude
		if d < bestDist then
			bestDist = d
			bestIdx = i
		end
	end
	local out: { Vector3 } = {}
	for i = 1, math.max(1, bestIdx - 1) do
		table.insert(out, pts[i])
	end
	for _, p in ipairs(Route.journey(plot, destPos, customerId, false, 0)) do
		if #out == 0 or (p - out[#out]).Magnitude > 0.05 then
			table.insert(out, p)
		end
	end
	return out
end

local function previewSpawnDestinationPart(qState: PlotQueueState, plot: Model, playerData: Types.PlayerData, freeCounter: number?): BasePart?
	if freeCounter then
		return getCustomerSpot(qState.plotIndex, freeCounter)
	end
	local seatingLevel = tonumber((playerData.upgrades :: any).seating_level) or 0
	local availableSeats = PlotService.getAvailableSeatNodes(qState.plotIndex, seatingLevel)
	local freeSeat = if #availableSeats > 0 then findFreeSeatIndex(qState, availableSeats) else nil
	if freeSeat then
		return availableSeats[freeSeat]
	end
	local standIdx = 1
	for _, qId in ipairs(qState.queueOrder) do
		local other = qState.customers[qId]
		if other and other.record.nodeType ~= "seat" then
			standIdx += 1
		end
	end
	return getQueueNodePart(plot, standIdx)
end

local function spawnCustomerForPlot(qState: PlotQueueState)
	-- Mode ISTIRAHAT, Rolling Door tertutup, atau sedang menghitung pathfinding spawn sebelumnya: lewati!
	if qState.isSpawning or isPlotEntryBlocked(qState.plotIndex) then
		return
	end

	local playerData = EconomyService.getPlayerData(qState.owner)
	if not playerData then
		return
	end

	local opening = Opening.step(qState.plotIndex)
	if opening > 0 and opening < 4 then return end
	local freeCounter = findFirstFreeCounter(qState, playerData)
	local maxQueue = getMaxQueueCapacity(qState.plotIndex, playerData)
	if not freeCounter and #qState.queueOrder >= maxQueue then
		return
	end

	qState.seq += 1
	qState.spawnedCount += 1
	local isFirst = qState.spawnedCount == 1 or opening == 4

	-- Cek apakah ada 1 pelanggan cerita (mis. Misi 1.3 Bang Modusan) yang menggantikan slot reguler ini
	local storyReq: StoryCustomerRequest? = nil
	if not isFirst and opening == 0 and pendingStoryCustomers[qState.plotIndex] ~= nil then
		storyReq = pendingStoryCustomers[qState.plotIndex]
		pendingStoryCustomers[qState.plotIndex] = nil
	end

	local arch: any
	if isFirst then
		arch = CustomersConfig.Archetypes.ibu_token
	elseif storyReq then
		local cfgArchs = (CustomersConfig :: any).Archetypes
		arch = (cfgArchs and cfgArchs[storyReq.archetypeId])
			or FALLBACK_M2_ARCHETYPES[storyReq.archetypeId]
			or pickArchetype(playerData, qState.owner)
	else
		arch = pickArchetype(playerData, qState.owner)
	end

	local names = if typeof(arch.displayNames) == "table" and #arch.displayNames > 0 then arch.displayNames else { "Warga Kampung" }
	local greetings = if typeof(arch.greetings) == "table" and #arch.greetings > 0 then arch.greetings else { "Halo Bang, mau transaksi PPOB!" }
	local displayName = names[rng:NextInteger(1, #names)]
	local greeting = greetings[rng:NextInteger(1, #greetings)]
	local happyLine: string? = nil
	local angryLine: string? = nil
	local specialId: string? = nil
	local missionId: string? = if storyReq then storyReq.missionId else nil

	local guest = if opening == 0 and not storyReq and not arch.isFraud and arch.id ~= "penipu_kasbon"
		then Invitations.take(qState.plotIndex) else nil
	if opening == 4 then
		displayName, greeting = OpeningConfig.visitor, OpeningConfig.greeting
	elseif storyReq then
		if typeof(storyReq.displayName) == "string" and storyReq.displayName ~= "" then
			displayName = storyReq.displayName
		end
		if typeof(storyReq.greeting) == "string" and storyReq.greeting ~= "" then
			greeting = storyReq.greeting
		end
	elseif guest then
		displayName, greeting = guest.name, "Saya yang tadi diajak mampir. Boleh dibantu, ya?"
	else
		-- Easter egg pelanggan spesial langka (kosmetik + dialog saja; aturan order & ekonomi 100% arketipe dasar!)
		local canRollEasterEgg = (not isFirst)
			and opening == 0
			and (playerData.tutorialsCompleted or 0) >= 2
			and (not arch.isFraud)
			and arch.id ~= "penipu_kasbon"
			and (not arch.isVIP)
			and arch.id ~= "vip_juragan"
		if canRollEasterEgg and rng:NextNumber() < Neighbourhood.SpecialCustomerChance then
			local specialSpec = pickSpecialCreatorEasterEgg(qState)
			if specialSpec then
				specialId = specialSpec.id
				displayName = specialSpec.names[rng:NextInteger(1, #specialSpec.names)]
				greeting = specialSpec.greetings[rng:NextInteger(1, #specialSpec.greetings)]
				happyLine = specialSpec.happyLines[rng:NextInteger(1, #specialSpec.happyLines)]
				angryLine = specialSpec.angryLines[rng:NextInteger(1, #specialSpec.angryLines)]
			end
		end

		if not specialId then
			local inUse = {}
			for _, other in qState.customers do
				inUse[other.record.displayName] = true
			end
			if inUse[displayName] then
				for _, candidate in names do
					if not inUse[candidate] then
						displayName = candidate
						break
					end
				end
			end
		end
	end

	local order, tenderedNotes, supportsQris, prefersQris = generateOrder(playerData, arch, isFirst)
	order.idpel = getOrAssignWargaIdpel(playerData, displayName, tostring(order.serviceId), qState.plotIndex)

	local acLv = tonumber((playerData.upgrades :: any).ac_level) or 0
	local acCfg = (UpgradesConfig :: any).ac_level
	local acTier = acCfg and acCfg.tiers and (acCfg.tiers[acLv] or acCfg.tiers[0])
	local pMin = tonumber(arch.patienceMin) or 58
	local pMax = tonumber(arch.patienceMax) or 78
	local rawBasePatience = rng:NextInteger(pMin, math.max(pMin, pMax))
	local nightSt = EconomyService.getNightState(qState.owner)
	local playerDay = math.max(1, (tonumber(nightSt.totalNightsSlept) or 0) + 1)
	local servedTotal = math.max(tonumber(playerData.totalCustomersServed) or 0, tonumber(playerData.tutorialsCompleted) or 0)
	local adaptiveSkill = EconomyService.getAdaptiveSkill(qState.owner)
	local isComplexOrder = (order.billCount > 1) or (order.serviceId == "transfer_bank") or (order.serviceId == "paket_cod")
	local patienceMax = CustomersConfig.computeAdaptivePatience({
		basePatience = rawBasePatience,
		dayIndex = playerDay,
		totalServed = servedTotal,
		adaptiveSkill = adaptiveSkill,
		isFirst = isFirst or (servedTotal == 0),
		isComplexOrder = isComplexOrder,
	})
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
	local appearanceSeed = pickDistinctAppearanceSeed(qState)
	local overTrait, underTrait = rollCustomerTraits(arch, isFirst)
	local ppobMeta = buildPPOBCustomerMeta(order, displayName, playerData, appearanceSeed, qState.seq, isFirst, if isFraud then { isFraud = true } else nil)
	local rt: PlotCustomerRuntime = {
		spawnedAt = workspace:GetServerTimeNow(),
		invitedFrom = if guest then guest.source else nil,
		invitedOrigin = if guest then guest.origin else nil,
		approachPoints = nil,
		appearanceSeed = appearanceSeed,
		specialId = specialId,
		happyLine = happyLine,
		angryLine = angryLine,
		missionId = missionId,
		overchangeTrait = overTrait,
		underchangeTrait = underTrait,
		adminFeeProtested = false,
		ppobMeta = ppobMeta,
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

	-- Hitung jalur kontinu dari lokasi percakapan SEBELUM mengikat slot meja/kursi/antrean,
	-- karena PathfindingService:ComputeAsync dapat yield.
	local computedApproachPts: { Vector3 }? = nil
	if guest and guest.origin and plot then
		local previewDest = previewSpawnDestinationPart(qState, plot, playerData, freeCounter)
		if previewDest then
			local spawnEpoch = qState.clearEpoch
			qState.isSpawning = true
			local okPath, rawPts = pcall(Route.fromConversation, plot, guest.origin, previewDest.Position, customerId, 0)
			qState.isSpawning = false

			if plotQueues[qState.plotIndex] ~= qState or qState.clearEpoch ~= spawnEpoch or isPlotEntryBlocked(qState.plotIndex) then
				Invitations.release(guest.source)
				return
			end
			local refreshedData = EconomyService.getPlayerData(qState.owner)
			if not refreshedData then
				Invitations.release(guest.source)
				return
			end
			playerData = refreshedData
			freeCounter = findFirstFreeCounter(qState, playerData)
			maxQueue = getMaxQueueCapacity(qState.plotIndex, playerData)
			if not freeCounter and #qState.queueOrder >= maxQueue then
				Invitations.release(guest.source)
				return
			end
			now = os.clock()
			record.createdAt = now
			rt.spawnedAt = workspace:GetServerTimeNow()
			rt.lastPatienceBroadcastAt = now
			if okPath and typeof(rawPts) == "table" and #rawPts >= 2 then
				computedApproachPts = rawPts
			end
		end
	end

	qState.customers[customerId] = rt

	local destinationPart: BasePart? = nil
	if freeCounter then
		qState.counterCustomerId[freeCounter] = customerId
		record.nodeType = "counter"
		record.nodeIndex = freeCounter
		record.counterIndex = freeCounter
		record.state = "APPROACHING_COUNTER"
		local spot = getCustomerSpot(qState.plotIndex, freeCounter)
		destinationPart = spot
		rt.arriveAt = now + Route.arrival(plot, spot, customerId)
		updateCounterPrompt(qState, freeCounter)
	else
		table.insert(qState.queueOrder, customerId)
		local seatingLevel = tonumber((playerData.upgrades :: any).seating_level) or 0
		local availableSeats = PlotService.getAvailableSeatNodes(qState.plotIndex, seatingLevel)
		local freeSeat = if #availableSeats > 0 then findFreeSeatIndex(qState, availableSeats) else nil

		if freeSeat then
			qState.seatOccupant[freeSeat] = customerId
			rt.seatIndex = freeSeat
			rt.seatNodeName = string.format("SeatNode_%02d", freeSeat)
			record.nodeType = "seat"
			record.nodeIndex = freeSeat
			record.state = "QUEUING_SEATED"
			destinationPart = availableSeats[freeSeat]
			setPlotSeatNpcOccupant(qState.plotIndex, freeSeat, customerId)
			rt.arriveAt = now + Route.arrival(plot, availableSeats[freeSeat], customerId)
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
			destinationPart = qPart
			rt.arriveAt = now + Route.arrival(plot, qPart, customerId)
		end
	end

	if computedApproachPts and plot and destinationPart then
		local finalPts = retargetCourtyardTail(plot, computedApproachPts, destinationPart.Position, customerId)
		rt.approachPoints = finalPts
		rt.arriveAt = now + Route.pathDuration(finalPts)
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
			string.format("Tamu langganan besar %s mampir ke loket! Layani yang sigap ya.", displayName)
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
	if newState == "LEAVING_ANGRY" and rt.record.counterIndex ~= nil then
		CustomerService.rejectCounterCustomer(plotIndex, rt.record.counterIndex, customerId, false)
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
	Opening.complete(plotIndex)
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

function CustomerService.getPlotQueueBreakdown(plotIndex: number): {
	queueCount: number,
	activeCount: number,
	countersSummary: string,
	statesSummary: string,
}
	local qState = plotQueues[plotIndex]
	if not qState then
		return {
			queueCount = 0,
			activeCount = 0,
			countersSummary = "K1:Kosong",
			statesSummary = "Kosong",
		}
	end

	local counterParts: { string } = {}
	for cIdx = 1, 3 do
		local cRec = CustomerService.getCounterCustomer(plotIndex, cIdx)
		if cRec then
			table.insert(
				counterParts,
				string.format("K%d:%s/%s", cIdx, tostring(cRec.state or "?"), tostring(cRec.serviceId or "?"))
			)
		elseif cIdx == 1 then
			table.insert(counterParts, "K1:Kosong")
		end
	end

	local activeCount = 0
	local byState: { [string]: number } = {}
	for _, rt in pairs(qState.customers) do
		activeCount += 1
		local st = tostring(rt.record.state or "UNKNOWN")
		byState[st] = (byState[st] or 0) + 1
	end

	local stateKeys: { string } = {}
	for st in pairs(byState) do
		table.insert(stateKeys, st)
	end
	table.sort(stateKeys)

	local stateParts: { string } = {}
	for _, st in ipairs(stateKeys) do
		table.insert(stateParts, string.format("%s:%d", st, byState[st]))
	end

	return {
		queueCount = #qState.queueOrder,
		activeCount = activeCount,
		countersSummary = table.concat(counterParts, ", "),
		statesSummary = if #stateParts > 0 then table.concat(stateParts, ", ") else "Kosong",
	}
end

function CustomerService.clearPlotCustomers(plotIndex: number, pauseSpawnSec: number?)
	pendingStoryCustomers[plotIndex] = nil
	clearAllPlotSeatNpcOccupants(plotIndex)
	local qState = plotQueues[plotIndex]
	if not qState then
		return
	end
	qState.clearEpoch += 1
	for cId, rt in pairs(qState.customers) do
		Invitations.release(rt.invitedFrom)
		fireAll("CustomerRemoved", { plotIndex = plotIndex, id = cId })
	end
	table.clear(qState.customers)
	table.clear(qState.queueOrder)
	table.clear(qState.seatOccupant)
	table.clear(qState.counterCustomerId)
	clearAllPlotSeatNpcOccupants(plotIndex)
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
	qState.clearEpoch += 1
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
	clearAllPlotSeatNpcOccupants(plotIndex)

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
	specialId: string?,
	displayName: string?,
	greeting: string?,
	appearanceSeed: number?,
	invitedFrom: string?,
	invitedOrigin: Vector3?,
	missionId: string?,
	overchangeTrait: OverchangeTrait?,
	underchangeTrait: UnderchangeTrait?,
	mediaType: CustomerMediaType?,
	forceAmbiguous: boolean?,
	idpel: string?,
	dayIndex: number?,
	totalServed: number?,
	adaptiveSkill: number?,
	isFirst: boolean?,
}

function CustomerService.isPlotRollingDoorClosed(plotIndex: number): boolean
	return isPlotRollingDoorClosed(plotIndex)
end

function CustomerService.isPlotEntryBlocked(plotIndex: number): boolean
	return isPlotEntryBlocked(plotIndex)
end

function CustomerService.getOwnerTiredLevel(plotIndex: number): number
	local qState = plotQueues[plotIndex]
	if not qState then
		return 0
	end
	local pd = EconomyService.getPlayerData(qState.owner)
	return resolveOwnerTiredLevel(qState.owner, pd)
end

local function resolvePlotCustomerRuntime(
	plotIndex: number,
	customerIdOrCounter: string | number
): (PlotQueueState?, PlotCustomerRuntime?, number?)
	local qState = plotQueues[plotIndex]
	if not qState then
		return nil, nil, nil
	end
	if typeof(customerIdOrCounter) == "number" then
		local cIdx = math.floor(customerIdOrCounter)
		local cId = qState.counterCustomerId[cIdx]
		local rt = if cId then qState.customers[cId] else nil
		return qState, rt, cIdx
	elseif typeof(customerIdOrCounter) == "string" then
		local rt = qState.customers[customerIdOrCounter]
		return qState, rt, if rt then rt.record.counterIndex else nil
	end
	return qState, nil, nil
end

function CustomerService.getCustomerTraits(
	plotIndex: number,
	customerIdOrCounter: string | number
): {
	customerId: string,
	overchangeTrait: OverchangeTrait,
	underchangeTrait: UnderchangeTrait,
	adminFeeProtested: boolean,
}?
	local _, rt = resolvePlotCustomerRuntime(plotIndex, customerIdOrCounter)
	if not rt then
		return nil
	end
	return {
		customerId = rt.record.id,
		overchangeTrait = rt.overchangeTrait,
		underchangeTrait = rt.underchangeTrait,
		adminFeeProtested = rt.adminFeeProtested,
	}
end

function CustomerService.emitCustomerReaction(
	plotIndex: number,
	customerIdOrCounter: string | number,
	reaction: CustomerReactionCode | string,
	message: string,
	extra: { [string]: any }?
): boolean
	local qState, rt, cIdx = resolvePlotCustomerRuntime(plotIndex, customerIdOrCounter)
	local custId: string? = if rt then rt.record.id elseif typeof(customerIdOrCounter) == "string" then customerIdOrCounter else nil
	if not qState or not custId or custId == "" then
		return false
	end
	local payload: { [string]: any } = {
		customerId = custId,
		reaction = reaction,
		message = message,
	}
	if typeof(extra) == "table" then
		for k, v in pairs(extra) do
			if payload[k] == nil then
				payload[k] = v
			end
		end
	end
	fireFX(nil, "customer_reaction", plotIndex, cIdx or 1, payload)
	return true
end

function CustomerService.clearCustomerReaction(plotIndex: number, customerIdOrCounter: string | number): boolean
	local qState, rt, cIdx = resolvePlotCustomerRuntime(plotIndex, customerIdOrCounter)
	local custId: string? = if rt then rt.record.id elseif typeof(customerIdOrCounter) == "string" then customerIdOrCounter else nil
	if not qState or not custId or custId == "" then
		return false
	end
	fireFX(nil, "customer_reaction_clear", plotIndex, cIdx or 1, {
		customerId = custId,
	})
	return true
end

function CustomerService.updateOrderTotalWithAdmin(
	plotIndex: number,
	counterIndex: number,
	nominalPokok: number,
	loketAdmin: number
): boolean
	local qState, rt = resolvePlotCustomerRuntime(plotIndex, counterIndex)
	if not qState or not rt then
		return false
	end
	local playerData = EconomyService.getPlayerData(qState.owner)
	local cleanPokok = math.max(0, math.floor(nominalPokok))
	local cleanAdmin = math.max(0, math.floor(loketAdmin))
	local newTotal = math.max(0, cleanPokok + cleanAdmin)
	rt.record.order.nominalPokok = cleanPokok
	rt.record.order.loketAdmin = cleanAdmin
	rt.record.order.totalBill = newTotal
	if tostring(rt.record.order.paymentMethod):lower() == "qris" then
		rt.record.order.paidAmount = newTotal
		rt.record.order.expectedChange = 0
		rt.tenderedNotes = {}
	elseif playerData then
		local arch = (CustomersConfig :: any).Archetypes[rt.record.archetypeId]
			or FALLBACK_M2_ARCHETYPES[rt.record.archetypeId]
			or (CustomersConfig :: any).Archetypes.ibu_token
		local allowShort = (playerData.tutorialsCompleted or 0) >= 2
		local paidAmt, expChange, notes = choosePaymentForOrder(newTotal, playerData, arch, allowShort)
		rt.record.order.paidAmount = paidAmt
		rt.record.order.expectedChange = expChange
		rt.tenderedNotes = notes
		rt.origCashPaid = paidAmt
		rt.origCashChange = expChange
		rt.origTenderedNotes = table.clone(notes)
	end
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
	return true
end

function CustomerService.walkoutCounterCustomer(
	plotIndex: number,
	counterIndex: number,
	customLine: string?,
	penalizeRep: boolean?
): (boolean, string?)
	local qState, rt = resolvePlotCustomerRuntime(plotIndex, counterIndex)
	if not qState or not rt then
		return false, "Tidak ada pelanggan di meja tersebut."
	end
	local cId = rt.record.id
	local line = if typeof(customLine) == "string" and customLine ~= ""
		then customLine
		else "Busyet biaya adminnya kemahalan! Saya bayar di tempat lain aja deh!"
	rt.angryLine = line

	CustomerService.emitCustomerReaction(plotIndex, cId, "admin_walkout", line, {
		repLoss = if penalizeRep == true then 1 else 0,
	})

	if qState.counterCustomerId[counterIndex] == cId then
		qState.counterCustomerId[counterIndex] = nil
	end
	local leaveDur = computeExitLeaveDuration(qState, rt)
	releaseCustomerSeat(qState, rt)

	rt.record.state = "LEAVING_ANGRY"
	rt.record.nodeType = "none"
	rt.record.counterIndex = nil
	rt.removeAt = os.clock() + leaveDur

	DisruptionService.clearCounterDisruptions(plotIndex, counterIndex)
	for _, cb in ipairs(counterAbortedListeners) do
		task.spawn(cb, plotIndex, counterIndex, cId)
	end

	if penalizeRep == true and not rt.isFraud then
		EconomyService.penalizeAngryLeave(qState.owner)
		EconomyService.syncState(qState.owner, plotIndex)
	end

	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
	if #qState.queueOrder == 0 and not isPlotEntryBlocked(plotIndex) then
		qState.nextSpawnAt = math.min(qState.nextSpawnAt, os.clock() + 1.8)
	end
	promoteNextInQueue(qState)
	return true, line
end

function CustomerService.evaluateAdminFeeReaction(
	plotIndex: number,
	counterIndex: number,
	feeTier: string,
	loketAdmin: number?,
	_baseAdmin: number?,
	autoApplyWalkout: boolean?
): {
	outcome: "ok" | "protest" | "walkout",
	reaction: CustomerReactionCode?,
	message: string?,
	tipMult: number,
	repDelta: number,
	repAlreadyApplied: boolean,
	walkedOut: boolean,
}
	local qState, rt = resolvePlotCustomerRuntime(plotIndex, counterIndex)
	if not qState or not rt then
		return {
			outcome = "ok",
			reaction = nil,
			message = nil,
			tipMult = 1.0,
			repDelta = 0,
			repAlreadyApplied = false,
			walkedOut = false,
		}
	end
	local playerData = EconomyService.getPlayerData(qState.owner)
	local isTutorial = playerData ~= nil and (playerData.tutorialsCompleted or 0) == 0
	local tier = string.lower(tostring(feeTier or "wajar"))
	local feeStr = if typeof(loketAdmin) == "number" and loketAdmin > 0 then formatRupiahShort(loketAdmin) else "segini"

	if not isTutorial and (tier == "kemahalan" or tier == "overpriced" or tier == "too_high") then
		if rng:NextNumber() < 0.55 then
			local msg = string.format("Busyet admin %s kemahalan Bang! Saya bayar di tempat lain aja!", feeStr)
			local applied = false
			if autoApplyWalkout ~= false then
				CustomerService.walkoutCounterCustomer(plotIndex, counterIndex, msg, true)
				applied = true
			else
				CustomerService.emitCustomerReaction(plotIndex, rt.record.id, "admin_walkout", msg, { repLoss = 1 })
			end
			return {
				outcome = "walkout",
				reaction = "admin_walkout",
				message = msg,
				tipMult = 0,
				repDelta = -1,
				repAlreadyApplied = applied,
				walkedOut = true,
			}
		else
			local msg = string.format("Admin %s mahal amat ya... terpaksa deh lagi butuh cepat.", feeStr)
			rt.adminFeeProtested = true
			rt.archetypeTipMult = 0
			CustomerService.emitCustomerReaction(plotIndex, rt.record.id, "admin_complain", msg)
			return {
				outcome = "protest",
				reaction = "admin_complain",
				message = msg,
				tipMult = 0,
				repDelta = 0,
				repAlreadyApplied = false,
				walkedOut = false,
			}
		end
	elseif not isTutorial and (tier == "agak_mahal" or tier == "mahal" or tier == "high") then
		if rng:NextNumber() < 0.25 then
			local msg = string.format("Waduh, biaya admin %s lumayan mahal ya di sini...", feeStr)
			rt.adminFeeProtested = true
			rt.archetypeTipMult = 0
			CustomerService.emitCustomerReaction(plotIndex, rt.record.id, "admin_complain", msg)
			return {
				outcome = "protest",
				reaction = "admin_complain",
				message = msg,
				tipMult = 0,
				repDelta = 0,
				repAlreadyApplied = false,
				walkedOut = false,
			}
		end
	end

	return {
		outcome = "ok",
		reaction = nil,
		message = nil,
		tipMult = if rt.adminFeeProtested then 0 else rt.archetypeTipMult,
		repDelta = 0,
		repAlreadyApplied = false,
		walkedOut = false,
	}
end

function CustomerService.notifyWrongIdpelTarget(
	plotIndex: number,
	counterIndex: number,
	wrongTargetName: string?
): { customerId: string, message: string, patienceLeft: number }?
	local qState, rt = resolvePlotCustomerRuntime(plotIndex, counterIndex)
	if not qState or not rt then
		return nil
	end
	local otherName = if typeof(wrongTargetName) == "string" and wrongTargetName ~= ""
		then wrongTargetName
		else "orang lain"
	local msg = string.format(
		"Lho Mas/Mbak, kok struknya atas nama %s?! Nomor saya kan %s!",
		otherName,
		tostring(rt.record.order.idpel)
	)
	rt.record.patience = math.max(8, rt.record.patience - 10)
	CustomerService.emitCustomerReaction(plotIndex, rt.record.id, "wrong_idpel_reject", msg)
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
	return {
		customerId = rt.record.id,
		message = msg,
		patienceLeft = rt.record.patience,
	}
end

function CustomerService.evaluateChangeReaction(
	plotIndex: number,
	counterIndex: number,
	expectedChange: number,
	givenChange: number,
	opts: { autoEmitBubble: boolean?, updateRemainingChangeOnDemand: boolean? }?
): {
	outcome: "exact" | "overchange_honest" | "overchange_keep" | "underchange_chill" | "underchange_annoyed" | "underchange_demand",
	reaction: CustomerReactionCode?,
	trait: string,
	diff: number,
	shortfall: number,
	excess: number,
	returnedExcess: number,
	lostExcess: number,
	repDelta: number,
	holdDrawerOpen: boolean,
	remainingChange: number,
	message: string,
}
	local _, rt = resolvePlotCustomerRuntime(plotIndex, counterIndex)
	local overTrait: OverchangeTrait = if rt then rt.overchangeTrait else "jujur"
	local underTrait: UnderchangeTrait = if rt then rt.underchangeTrait else "santai"
	local autoEmit = (opts == nil) or (opts.autoEmitBubble ~= false)
	local expVal = math.max(0, math.floor(expectedChange + 0.5))
	local givVal = math.max(0, math.floor(givenChange + 0.5))

	if givVal == expVal then
		if autoEmit and rt then
			CustomerService.clearCustomerReaction(plotIndex, rt.record.id)
		end
		return {
			outcome = "exact",
			reaction = nil,
			trait = overTrait,
			diff = 0,
			shortfall = 0,
			excess = 0,
			returnedExcess = 0,
			lostExcess = 0,
			repDelta = 0,
			holdDrawerOpen = false,
			remainingChange = 0,
			message = "",
		}
	elseif givVal > expVal then
		local excess = givVal - expVal
		if overTrait == "jujur" then
			local msg = string.format(
				"Eh Mas/Mbak, kembaliannya kelebihan %s! Ini saya balikin selisihnya ya.",
				formatRupiahShort(excess)
			)
			if autoEmit and rt then
				CustomerService.emitCustomerReaction(plotIndex, rt.record.id, "overchange_honest", msg, {
					diff = excess,
				})
			end
			return {
				outcome = "overchange_honest",
				reaction = "overchange_honest",
				trait = "jujur",
				diff = excess,
				shortfall = 0,
				excess = excess,
				returnedExcess = excess,
				lostExcess = 0,
				repDelta = 0,
				holdDrawerOpen = false,
				remainingChange = 0,
				message = msg,
			}
		else
			local msg = "Makasih banyak ya! Pas banget rezeki hari ini, permisi~"
			if autoEmit and rt then
				CustomerService.emitCustomerReaction(plotIndex, rt.record.id, "overchange_keep", msg, {
					diff = excess,
				})
			end
			return {
				outcome = "overchange_keep",
				reaction = "overchange_keep",
				trait = "aji_mumpung",
				diff = excess,
				shortfall = 0,
				excess = excess,
				returnedExcess = 0,
				lostExcess = excess,
				repDelta = 0,
				holdDrawerOpen = false,
				remainingChange = 0,
				message = msg,
			}
		end
	else
		local shortfall = expVal - givVal
		if shortfall > 5000 or underTrait == "tegas" then
			local msg = string.format(
				"Masih kurang %s lagi nih, pas-in dulu dong kembaliannya!",
				formatRupiahShort(shortfall)
			)
			if rt and ((opts == nil) or (opts.updateRemainingChangeOnDemand ~= false)) and givVal > 0 then
				rt.record.order.expectedChange = shortfall
				fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
			end
			if autoEmit and rt then
				CustomerService.emitCustomerReaction(plotIndex, rt.record.id, "underchange_demand", msg, {
					diff = -shortfall,
					remainingChange = shortfall,
				})
			end
			return {
				outcome = "underchange_demand",
				reaction = "underchange_demand",
				trait = underTrait,
				diff = -shortfall,
				shortfall = shortfall,
				excess = 0,
				returnedExcess = 0,
				lostExcess = 0,
				repDelta = 0,
				holdDrawerOpen = true,
				remainingChange = shortfall,
				message = msg,
			}
		elseif shortfall <= 2000 and underTrait == "santai" then
			local msg = string.format("Kurang %s doang nggak apa-apa deh, santai aja.", formatRupiahShort(shortfall))
			if autoEmit and rt then
				CustomerService.emitCustomerReaction(plotIndex, rt.record.id, "underchange_chill", msg, {
					diff = -shortfall,
				})
			end
			return {
				outcome = "underchange_chill",
				reaction = "underchange_chill",
				trait = "santai",
				diff = -shortfall,
				shortfall = shortfall,
				excess = 0,
				returnedExcess = 0,
				lostExcess = 0,
				repDelta = 0,
				holdDrawerOpen = false,
				remainingChange = 0,
				message = msg,
			}
		else
			local repLoss = if shortfall >= 4000 then 4 elseif shortfall >= 2500 then 3 else 2
			local msg = string.format(
				"Hitung kembalian kok kurang %s sih! Lain kali yang teliti ya.",
				formatRupiahShort(shortfall)
			)
			if rt then
				rt.archetypeTipMult = 0
			end
			if autoEmit and rt then
				CustomerService.emitCustomerReaction(plotIndex, rt.record.id, "underchange_annoyed", msg, {
					diff = -shortfall,
					repLoss = repLoss,
				})
			end
			return {
				outcome = "underchange_annoyed",
				reaction = "underchange_annoyed",
				trait = underTrait,
				diff = -shortfall,
				shortfall = shortfall,
				excess = 0,
				returnedExcess = 0,
				lostExcess = 0,
				repDelta = -repLoss,
				holdDrawerOpen = false,
				remainingChange = 0,
				message = msg,
			}
		end
	end
end

function CustomerService.clarifyCounterCustomerIdpel(
	plotIndex: number,
	counterIndex: number
): (boolean, { customerId: string, clarifyLine: string, cleanIdpel: string, mediaType: string }?)
	local qState, rt = resolvePlotCustomerRuntime(plotIndex, counterIndex)
	if not qState or not rt then
		return false, nil
	end
	local rec = rt.record
	local cleanDigits = string.gsub(tostring(rec.order.idpel or ""), "%D", "")
	local meta = rt.ppobMeta
	if not meta then
		meta = buildPPOBCustomerMeta(rec.order, rec.displayName, EconomyService.getPlayerData(qState.owner), rt.appearanceSeed or 1, 1, false, nil)
		rt.ppobMeta = meta
	end
	meta.clarified = true
	local clarifyLine = meta.clarifyLine
	CustomerService.emitCustomerReaction(plotIndex, rec.id, "clarify_idpel", clarifyLine, {
		mediaType = meta.mediaType,
	})
	fireAll("CustomerUpdated", serializeRecord(plotIndex, rt))
	return true, {
		customerId = rec.id,
		clarifyLine = clarifyLine,
		cleanIdpel = cleanDigits,
		mediaType = meta.mediaType,
	}
end

function CustomerService.queueStoryCustomer(plotIndex: number, opts: StoryCustomerRequest): boolean
	local qState = plotQueues[plotIndex]
	if not qState or typeof(opts) ~= "table" or typeof(opts.archetypeId) ~= "string" or opts.archetypeId == "" then
		return false
	end
	local cfgArchs = (CustomersConfig :: any).Archetypes
	local arch = (cfgArchs and cfgArchs[opts.archetypeId]) or FALLBACK_M2_ARCHETYPES[opts.archetypeId]
	if not arch then
		return false
	end
	pendingStoryCustomers[plotIndex] = {
		archetypeId = opts.archetypeId,
		displayName = if typeof(opts.displayName) == "string" and opts.displayName ~= "" then opts.displayName else nil,
		greeting = if typeof(opts.greeting) == "string" and opts.greeting ~= "" then opts.greeting else nil,
		missionId = if typeof(opts.missionId) == "string" and opts.missionId ~= "" then opts.missionId else nil,
	}
	return true
end

function CustomerService.clearStoryCustomerQueue(plotIndex: number)
	pendingStoryCustomers[plotIndex] = nil
end

CustomerService.spawnStoryCustomer = CustomerService.queueStoryCustomer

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
		idpel = if typeof(opts.idpel) == "string" and opts.idpel ~= ""
			then opts.idpel
			else generateIdpel(chosenSvc.idpelPrefix, chosenSvc.idpelLength),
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
	local happyLine: string? = nil
	local angryLine: string? = nil
	local specialSpec = Neighbourhood.getSpecialCustomer(opts.specialId)
	if specialSpec then
		displayName = specialSpec.names[((qState.seq - 1) % #specialSpec.names) + 1]
		greeting = specialSpec.greetings[((qState.seq - 1) % #specialSpec.greetings) + 1]
		happyLine = specialSpec.happyLines[((qState.seq - 1) % #specialSpec.happyLines) + 1]
		angryLine = specialSpec.angryLines[((qState.seq - 1) % #specialSpec.angryLines) + 1]
	end
	if typeof(opts.displayName) == "string" and opts.displayName ~= "" then
		displayName = opts.displayName
	end
	if typeof(opts.greeting) == "string" and opts.greeting ~= "" then
		greeting = opts.greeting
	end
	if not (typeof(opts.idpel) == "string" and opts.idpel ~= "") then
		order.idpel = getOrAssignWargaIdpel(playerData, displayName, tostring(order.serviceId), qState.plotIndex)
	end

	local acLv = tonumber((playerData.upgrades :: any).ac_level) or 0
	local acCfg = (UpgradesConfig :: any).ac_level
	local acTier = acCfg and acCfg.tiers and (acCfg.tiers[acLv] or acCfg.tiers[0])
	local pMinTest = tonumber(arch.patienceMin) or 58
	local pMaxTest = tonumber(arch.patienceMax) or 78
	local rawTestPatience = rng:NextInteger(pMinTest, math.max(pMinTest, pMaxTest))
	local nightStTest = EconomyService.getNightState(qState.owner)
	local testDay = if typeof(opts.dayIndex) == "number"
		then math.max(1, math.floor(opts.dayIndex))
		else math.max(1, (tonumber(nightStTest.totalNightsSlept) or 0) + 1)
	local testServed = if typeof(opts.totalServed) == "number"
		then math.max(0, math.floor(opts.totalServed))
		else math.max(tonumber(playerData.totalCustomersServed) or 0, tonumber(playerData.tutorialsCompleted) or 0)
	local testSkill = if typeof(opts.adaptiveSkill) == "number"
		then opts.adaptiveSkill
		else EconomyService.getAdaptiveSkill(qState.owner)
	local testComplex = (order.billCount > 1) or (order.serviceId == "transfer_bank") or (order.serviceId == "paket_cod")
	local patienceMax = CustomersConfig.computeAdaptivePatience({
		basePatience = rawTestPatience,
		dayIndex = testDay,
		totalServed = testServed,
		adaptiveSkill = testSkill,
		isFirst = opts.isFirst == true,
		isComplexOrder = testComplex,
	})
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

	local testAppearanceSeed = if typeof(opts.appearanceSeed) == "number"
		then math.abs(math.floor(opts.appearanceSeed))
		else pickDistinctAppearanceSeed(qState)
	local defOverTrait, defUnderTrait = rollCustomerTraits(arch, false)
	local testOverTrait: OverchangeTrait = if opts.overchangeTrait == "jujur" or opts.overchangeTrait == "aji_mumpung"
		then opts.overchangeTrait
		else defOverTrait
	local testUnderTrait: UnderchangeTrait = if opts.underchangeTrait == "santai"
			or opts.underchangeTrait == "kecewa"
			or opts.underchangeTrait == "tegas"
		then opts.underchangeTrait
		else defUnderTrait
	local testPpobMeta = buildPPOBCustomerMeta(order, displayName, playerData, testAppearanceSeed, qState.seq, false, opts :: any)
	local rt: PlotCustomerRuntime = {
		spawnedAt = if opts.immediate == true then nil else workspace:GetServerTimeNow(),
		invitedFrom = if typeof(opts.invitedFrom) == "string" and opts.invitedFrom ~= "" then opts.invitedFrom else nil,
		invitedOrigin = if typeof(opts.invitedOrigin) == "Vector3" then opts.invitedOrigin else nil,
		approachPoints = nil,
		appearanceSeed = testAppearanceSeed,
		specialId = if specialSpec then specialSpec.id else nil,
		happyLine = happyLine,
		angryLine = angryLine,
		missionId = if typeof(opts.missionId) == "string" and opts.missionId ~= "" then opts.missionId else nil,
		overchangeTrait = testOverTrait,
		underchangeTrait = testUnderTrait,
		adminFeeProtested = false,
		ppobMeta = testPpobMeta,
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
			rt.arriveAt = now + Route.arrival(plot, spot, customerId)
		end
		updateCounterPrompt(qState, targetCounter)
	else
		table.insert(qState.queueOrder, customerId)
		local seatingLevel = tonumber((playerData.upgrades :: any).seating_level) or 0
		local availableSeats = PlotService.getAvailableSeatNodes(qState.plotIndex, seatingLevel)
		local freeSeat = if #availableSeats > 0 then findFreeSeatIndex(qState, availableSeats) else nil
		if freeSeat then
			qState.seatOccupant[freeSeat] = customerId
			rt.seatIndex = freeSeat
			rt.seatNodeName = string.format("SeatNode_%02d", freeSeat)
			record.nodeType = "seat"
			record.nodeIndex = freeSeat
			record.state = "QUEUING_SEATED"
			setPlotSeatNpcOccupant(qState.plotIndex, freeSeat, customerId)
			rt.arriveAt = if opts.immediate == true then nil else now + Route.arrival(plot, availableSeats[freeSeat], customerId)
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
			rt.arriveAt = if opts.immediate == true then nil else now + Route.arrival(plot, getQueueNodePart(plot, record.nodeIndex), customerId)
		end
	end

	if rt.invitedOrigin and plot and opts.immediate ~= true then
		local tgtPart: BasePart? = nil
		if record.nodeType == "counter" and record.counterIndex then
			tgtPart = getCustomerSpot(qState.plotIndex, record.counterIndex)
		elseif record.nodeType == "seat" and rt.seatIndex then
			local seatingLevel = tonumber((playerData.upgrades :: any).seating_level) or 0
			local availableSeats = PlotService.getAvailableSeatNodes(qState.plotIndex, seatingLevel)
			tgtPart = availableSeats[rt.seatIndex]
		elseif record.nodeType == "queue" and record.nodeIndex > 0 then
			tgtPart = getQueueNodePart(plot, record.nodeIndex)
		end
		if tgtPart then
			local spawnEpoch = qState.clearEpoch
			qState.isSpawning = true
			local okPath, pts = pcall(Route.fromConversation, plot, rt.invitedOrigin, tgtPart.Position, customerId, 0)
			qState.isSpawning = false
			if plotQueues[plotIndex] ~= qState or qState.clearEpoch ~= spawnEpoch or qState.customers[customerId] ~= rt then
				return nil, "Plot berubah saat menghitung jalur undangan."
			end
			local freshNow = os.clock()
			record.createdAt = freshNow
			rt.lastPatienceBroadcastAt = freshNow
			if okPath and typeof(pts) == "table" and #pts >= 2 then
				rt.approachPoints = pts
				rt.arriveAt = freshNow + Route.pathDuration(pts)
			end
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
		string.format("Tamu langganan besar %s datang ke loketmu! Layani dengan ramah ya.", tostring(payload.displayName))
	)
	return true, tostring(payload.id)
end

function CustomerService.registerPlot(plotIndex: number, owner: any)
	local isSynth = isSyntheticOwner(owner)
	if not isSynth and isRealPlayer(owner) then Opening.register(plotIndex, owner) end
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
		isSpawning = false,
		clearEpoch = 0,
		nextTiredQuipAt = 0,
		wasRollingDoorClosed = isPlotRollingDoorClosed(plotIndex),
		hasOwnerEnteredLoket = isSynth,
		hasCompletedSessionTx = isSynth,
	}
	-- Pastikan DisruptionService juga aktif untuk plot ini (idempoten)
	DisruptionService.registerPlot(plotIndex, owner)
end

function CustomerService.unregisterPlot(plotIndex: number)
	pendingStoryCustomers[plotIndex] = nil
	clearAllPlotSeatNpcOccupants(plotIndex)
	Invitations.clear(plotIndex)
	Opening.remove(plotIndex)
	local qState = plotQueues[plotIndex]
	if not qState then
		return
	end
	qState.clearEpoch += 1
	qState.isSpawning = false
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

local function computePlotTrafficWindow(
	qState: PlotQueueState,
	playerData: Types.PlayerData,
	opening: number,
	graceActive: boolean
): (number, number, number)
	local signLv = tonumber((playerData.upgrades :: any).sign_level) or 0
	local counters = #getUnlockedCounterList(playerData)
	local score = playerData.reputation + signLv * 4 + (counters - 1) * 10
	local tier = OpeningConfig.traffic[1]
	for _, candidate in OpeningConfig.traffic do
		if score >= candidate.score then
			tier = candidate
		end
	end
	local limit = if opening == 4 then 1 elseif graceActive then 2 else tier.capacity
	local busy = #qState.queueOrder
	for _, id in pairs(qState.counterCustomerId) do
		if id then
			busy += 1
		end
	end
	local signCfg = (UpgradesConfig :: any).sign_level
	local signTier = signCfg and signCfg.tiers and (signCfg.tiers[signLv] or signCfg.tiers[0])
	local signMult = (signTier and signTier.spawnMult) or 1.0
	local worldMult = WorldCycleService.getSpawnRateMultiplier()
	local eventTrafficMult = EventService.getBillTrafficMult()
	local counterBonus = 1 + (counters - 1) * 0.25
	local totalSpawnMult = signMult * worldMult * counterBonus * eventTrafficMult
	local baseInt = CustomersConfig.BaseSpawnIntervalSec or 5.2
	local minInt = math.max(
		1.35,
		(CustomersConfig.MinSpawnIntervalSec or 3.5) / math.max(1, counterBonus * math.max(1, eventTrafficMult))
	)
	local interval = math.max(minInt, baseInt / math.max(0.2, totalSpawnMult))
	local regularInterval = math.max(interval, tier.interval)
	return limit, busy, regularInterval
end

local function tryFulfillInvitationNow(plotIndex: number)
	local qState = plotQueues[plotIndex]
	if not qState or qState.isSpawning or isPlotEntryBlocked(plotIndex) then
		return
	end
	local opening = Opening.step(plotIndex)
	if opening ~= 0 or Invitations.peek(plotIndex) == nil then
		return
	end
	local playerData = EconomyService.getPlayerData(qState.owner)
	if not playerData then
		return
	end
	local now = os.clock()
	local graceActive = isInitialGraceActive(qState)
	local limit, busy, regularInterval = computePlotTrafficWindow(qState, playerData, opening, graceActive)
	if busy >= limit then
		return
	end
	-- Majukan jadwal spawn & slotBusyUntil SEBELUM spawnCustomerForPlot (ComputeAsync dapat yield)
	local baseSlotTime = math.max(qState.nextSpawnAt, now)
	qState.nextSpawnAt = baseSlotTime + regularInterval
	Invitations.markSlotBusyUntil(plotIndex, qState.nextSpawnAt - 0.5)
	spawnCustomerForPlot(qState)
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
	local rollingClosed = isPlotRollingDoorClosed(qState.plotIndex)
	local isEntryBlocked = isClosed or rollingClosed

	if rollingClosed ~= qState.wasRollingDoorClosed then
		qState.wasRollingDoorClosed = rollingClosed
		if not rollingClosed and not isClosed then
			promoteNextInQueue(qState)
		else
			for cIdx = 1, MAX_COUNTERS do
				if PlotService.isCounterUnlocked(playerData.upgrades, cIdx) then
					updateCounterPrompt(qState, cIdx)
				end
			end
		end
	end

	-- 1. Cek spawn pelanggan baru (berhenti otomatis saat mode TUTUP/ISTIRAHAT, Rolling Door tertutup, atau sedang pathfinding!)
	local opening = Opening.step(qState.plotIndex)
	if not isEntryBlocked and not qState.isSpawning and (opening == 0 or opening == 4) and now >= qState.nextSpawnAt then
		local limit, busy, regularInterval = computePlotTrafficWindow(qState, playerData, opening, graceActive)
		qState.nextSpawnAt = now + (if busy >= limit then 1 else regularInterval)
		if busy < limit then
			spawnCustomerForPlot(qState)
			if plotQueues[qState.plotIndex] ~= qState then
				return
			end
			now = os.clock()
		end
	end

	local tiredLevel = resolveOwnerTiredLevel(qState.owner, playerData)
	if tiredLevel > 0 and not isClosed and now >= qState.nextTiredQuipAt then
		local quipTargetId: string? = nil
		for cIdx = 1, MAX_COUNTERS do
			local cId = qState.counterCustomerId[cIdx]
			local rt = if cId then qState.customers[cId] else nil
			if rt and rt.record.state ~= "APPROACHING_COUNTER" and rt.record.state ~= "LEAVING_HAPPY" and rt.record.state ~= "LEAVING_ANGRY" then
				quipTargetId = cId
				break
			end
		end
		if not quipTargetId and #qState.queueOrder > 0 then
			local firstQ = qState.queueOrder[1]
			local qRt = qState.customers[firstQ]
			if qRt and (not qRt.arriveAt or now >= qRt.arriveAt) then
				quipTargetId = firstQ
			end
		end
		if quipTargetId then
			qState.nextTiredQuipAt = now + 16.5
			local quip = TIRED_CASHIER_QUIPS[((qState.seq + math.floor(now)) % #TIRED_CASHIER_QUIPS) + 1]
			CustomerService.emitCustomerReaction(qState.plotIndex, quipTargetId, "cashier_tired", quip)
		end
	end

	local acLvLive = tonumber((playerData.upgrades :: any).ac_level) or 0
	local acCfgLive = (UpgradesConfig :: any).ac_level
	local acTierLive = acCfgLive and acCfgLive.tiers and (acCfgLive.tiers[acLvLive] or acCfgLive.tiers[0])
	local acDrainMult = (acTierLive and acTierLive.patienceDrainMult) or 1.0

	local seatingLv = tonumber((playerData.upgrades :: any).seating_level) or 0
	local seatCfg = (UpgradesConfig :: any).seating_level
	local seatTier = seatCfg and seatCfg.tiers and (seatCfg.tiers[seatingLv] or seatCfg.tiers[0])
	local seatedDrainMult = (seatTier and seatTier.seatedDrainMult) or 0.62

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

		local effectiveDrain = 0
		if graceActive then
			rec.patience = rec.patienceMax
		elseif not isClosed and not isPostponed and (not rt.arriveAt or now >= rt.arriveAt) then
			local isBehindCounter = false
			if rec.state == "WAITING_INPUT" and rec.counterIndex ~= nil and isRealPlayer(qState.owner) then
				isBehindCounter = PlotService.isPlayerBehindOwnCounter(qState.owner, rec.counterIndex)
			end
			effectiveDrain = CustomersConfig.computeEffectiveDrainRate({
				state = rec.state,
				acDrainMult = acDrainMult,
				seatedDrainMult = seatedDrainMult,
				isPlayerBehindCounter = isBehindCounter,
				tiredLevel = tiredLevel,
			})
		end
		rec.drainRatePerSec = if effectiveDrain > 0 then effectiveDrain else acDrainMult

		if effectiveDrain > 0 then
			rec.patience = math.max(0, rec.patience - (effectiveDrain * dt))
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
					EconomyService.recordAdaptiveOutcome(qState.owner, "failure")
					fireFX(qState.owner, "customer_angry", qState.plotIndex, oldCounterIdx or 1, {
						customerId = cId,
						displayName = rec.displayName,
					})
					EconomyService.sendToast(
						qState.owner,
						"warn",
						string.format("%s kesal kelamaan mengantre dan memilih pulang!", rec.displayName)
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
		Invitations.release(qState.customers[cId].invitedFrom)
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

	Invitations.onAccepted(tryFulfillInvitationNow)
	Invitations.init(remotes.RequestInvite :: RemoteEvent, remotes.InvitationAnswer :: RemoteEvent)
	Opening.init(remotes:WaitForChild(RemotesContract.ClientToServer.RequestOpeningStep) :: RemoteEvent, function(index)
		local state = plotQueues[index]
		if state then state.nextSpawnAt = os.clock() end
	end)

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

			for plotIndex = 1, 6 do
				local qState = plotQueues[plotIndex]
				if qState then
					stepPlot(qState, os.clock(), dt)
				end
			end
		end
	end)
end

return CustomerService
