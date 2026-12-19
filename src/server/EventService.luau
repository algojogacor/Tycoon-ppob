--!strict
-- EventService.luau
-- Scheduler otomatis & pengelola event musiman kampung Indonesia berbasis EventsConfig.luau
-- (`awal_bulan`, `tanggal_tua`, `mati_lampu_massal`, `jumat_berkah` + event hari besar),
-- single-threaded aman dengan jeda tenang, toast mulai/selesai, log AnalyticsService, dan API QA Studio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local EventsConfig = require(ReplicatedStorage.Shared.Config.EventsConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local AnalyticsService = require(script.Parent.AnalyticsService)

local EventService = {}
local Calendar = require(ReplicatedStorage.Shared.Calendar)

type NormalizedEventDef = {
	id: string,
	displayName: string,
	description: string,
	durationSec: number,
	billTrafficMult: number,
	ewalletMult: number,
	disruptionRateMult: number,
	tipMult: number,
	commissionMult: number,
	enabled: boolean,
	inRotation: boolean,
}

type ActiveRuntimeEvent = {
	def: NormalizedEventDef,
	startedAtClock: number,
	endsAtClock: number,
	isTestOverride: boolean,
}

local FALLBACK_KAMPUNG_EVENTS: { [string]: NormalizedEventDef } = {
	awal_bulan = {
		id = "awal_bulan",
		displayName = "Awal Bulan",
		description = "Warga baru gajian! Bayar tagihan rutin & top-up dompet digital ramai, tip makin royal!",
		durationSec = 180,
		billTrafficMult = 1.35,
		ewalletMult = 1.50,
		disruptionRateMult = 1.0,
		tipMult = 1.25,
		commissionMult = 1.0,
		enabled = true,
		inRotation = true,
	},
	ramai_tanggal_16 = {
		id = "ramai_tanggal_16",
		displayName = "Ramai Tanggal 16",
		description = "Awal jatuh tempo PDAM (16-30) & jelang batas PLN! Warga ramai bayar tagihan air & listrik.",
		durationSec = 240,
		billTrafficMult = 1.50,
		ewalletMult = 1.15,
		disruptionRateMult = 1.0,
		tipMult = 1.20,
		commissionMult = 1.10,
		enabled = true,
		inRotation = true,
	},
	ramai_tanggal_30 = {
		id = "ramai_tanggal_30",
		displayName = "Ramai Tanggal 30",
		description = "Batas akhir jatuh tempo PDAM & tutup bulan! Warga berbondong-bondong bayar sebelum kena denda.",
		durationSec = 240,
		billTrafficMult = 1.60,
		ewalletMult = 1.10,
		disruptionRateMult = 1.0,
		tipMult = 1.25,
		commissionMult = 1.15,
		enabled = true,
		inRotation = true,
	},
	tanggal_tua = {
		id = "tanggal_tua",
		displayName = "Tanggal Tua",
		description = "Dompet warga menipis! Ramai beli token listrik & pulsa eceran, uang tip lebih hemat.",
		durationSec = 150,
		billTrafficMult = 1.15,
		ewalletMult = 0.75,
		disruptionRateMult = 1.0,
		tipMult = 0.85,
		commissionMult = 1.0,
		enabled = true,
		inRotation = true,
	},
	mati_lampu_massal = {
		id = "mati_lampu_massal",
		displayName = "Mati Lampu Massal",
		description = "Tegangan gardu kampung naik-turun! Risiko gangguan listrik naik, warga beri tip ekstra!",
		durationSec = 150,
		billTrafficMult = 1.20,
		ewalletMult = 1.10,
		disruptionRateMult = 1.85,
		tipMult = 1.35,
		commissionMult = 1.0,
		enabled = true,
		inRotation = true,
	},
	jumat_berkah = {
		id = "jumat_berkah",
		displayName = "Jumat Berkah",
		description = "Suasana kampung adem & penuh berkah! Alat jarang rewel dan warga royal memberi tip!",
		durationSec = 180,
		billTrafficMult = 1.25,
		ewalletMult = 1.30,
		disruptionRateMult = 0.65,
		tipMult = 1.40,
		commissionMult = 1.0,
		enabled = true,
		inRotation = true,
	},
}

local DEFAULT_ROTATION_ORDER: { string } = {
	"awal_bulan",
	"ramai_tanggal_16",
	"tanggal_tua",
	"ramai_tanggal_30",
	"mati_lampu_massal",
	"jumat_berkah",
}

local STEP_TICK_SEC = 1.0

local initialized = false
local remotesFolder: Folder? = nil
local catalogById: { [string]: NormalizedEventDef } = {}
local rotationOrder: { string } = {}
local rotationCursor = 0

local activeRuntime: ActiveRuntimeEvent? = nil
local nextScheduledStartAt = 0
local eventChangedListeners: { (Types.ActiveSeasonalEvent?) -> () } = {}

local function isFinitePositive(v: any): boolean
	return typeof(v) == "number" and v == v and v > 0 and v ~= math.huge
end

local function readInitialQuietSec(): number
	local cfgAny: any = EventsConfig
	if isFinitePositive(cfgAny.InitialQuietDelaySec) then
		return math.max(15, math.floor(cfgAny.InitialQuietDelaySec))
	end
	return 75
end

local function readQuietCooldownSec(): number
	local cfgAny: any = EventsConfig
	if isFinitePositive(cfgAny.QuietCooldownSec) then
		return math.max(15, math.floor(cfgAny.QuietCooldownSec))
	end
	return 95
end

local function readDefaultDurationSec(): number
	local cfgAny: any = EventsConfig
	if isFinitePositive(cfgAny.DefaultDurationSec) then
		return math.max(20, math.floor(cfgAny.DefaultDurationSec))
	end
	return 165
end

local function normalizeEventEntry(id: string, raw: any, fallback: NormalizedEventDef?): NormalizedEventDef
	local defaultDur = if fallback then fallback.durationSec else readDefaultDurationSec()
	local displayName = if typeof(raw.displayName) == "string" and raw.displayName ~= ""
		then raw.displayName
		elseif fallback then fallback.displayName
		else id
	local description = if typeof(raw.description) == "string" and raw.description ~= ""
		then raw.description
		elseif typeof(raw.greetingNote) == "string" and raw.greetingNote ~= "" then raw.greetingNote
		elseif fallback then fallback.description
		else displayName
	local billTrafficMult: number = if isFinitePositive(raw.billTrafficMult)
		then raw.billTrafficMult :: number
		elseif isFinitePositive(raw.spawnMult) then raw.spawnMult :: number
		elseif fallback then fallback.billTrafficMult
		else 1.0
	local ewalletMult: number = if isFinitePositive(raw.ewalletMult)
		then raw.ewalletMult :: number
		elseif isFinitePositive(raw.spawnMult) then raw.spawnMult :: number
		elseif fallback then fallback.ewalletMult
		else 1.0
	local disruptionRateMult: number = if isFinitePositive(raw.disruptionRateMult)
		then raw.disruptionRateMult :: number
		elseif fallback then fallback.disruptionRateMult
		else 1.0
	local tipMult: number = if isFinitePositive(raw.tipMult)
		then raw.tipMult :: number
		elseif fallback then fallback.tipMult
		else 1.0
	local commissionMult: number = if isFinitePositive(raw.commissionMult)
		then raw.commissionMult :: number
		elseif fallback then fallback.commissionMult
		else 1.0
	local durationSec = if isFinitePositive(raw.durationSec)
		then math.max(5, math.floor(raw.durationSec))
		else defaultDur
	local enabled = if typeof(raw.enabled) == "boolean"
		then raw.enabled
		elseif fallback then fallback.enabled
		else true
	local inRotation = if typeof(raw.inRotation) == "boolean"
		then raw.inRotation
		elseif fallback then fallback.inRotation
		else false

	return {
		id = id,
		displayName = displayName,
		description = description,
		durationSec = durationSec,
		billTrafficMult = billTrafficMult,
		ewalletMult = ewalletMult,
		disruptionRateMult = disruptionRateMult,
		tipMult = tipMult,
		commissionMult = commissionMult,
		enabled = enabled,
		inRotation = inRotation,
	}
end

local function rebuildCatalogFromConfig()
	table.clear(catalogById)
	table.clear(rotationOrder)

	for id, fb in pairs(FALLBACK_KAMPUNG_EVENTS) do
		catalogById[id] = table.clone(fb)
	end

	local cfgAny: any = EventsConfig
	if typeof(cfgAny) == "table" and typeof(cfgAny.Events) == "table" then
		for rawKey, rawEntry in pairs(cfgAny.Events) do
			if typeof(rawKey) == "string" and typeof(rawEntry) == "table" then
				local id = if typeof(rawEntry.id) == "string" and rawEntry.id ~= "" then rawEntry.id else rawKey
				catalogById[id] = normalizeEventEntry(id, rawEntry, FALLBACK_KAMPUNG_EVENTS[id])
			end
		end
	end

	local configuredOrder = if typeof(cfgAny) == "table" and typeof(cfgAny.RotationOrder) == "table"
		then cfgAny.RotationOrder
		else DEFAULT_ROTATION_ORDER
	local seen: { [string]: boolean } = {}
	for _, id in ipairs(configuredOrder) do
		if typeof(id) == "string" and catalogById[id] and catalogById[id].enabled and not seen[id] then
			seen[id] = true
			table.insert(rotationOrder, id)
		end
	end
	if #rotationOrder == 0 then
		for _, id in ipairs(DEFAULT_ROTATION_ORDER) do
			if catalogById[id] and not seen[id] then
				seen[id] = true
				table.insert(rotationOrder, id)
			end
		end
	end
end

rebuildCatalogFromConfig()

local function resolveRemotesFolder(): Folder?
	if remotesFolder and remotesFolder.Parent then
		return remotesFolder
	end
	local found = ReplicatedStorage:FindFirstChild(RemotesContract.FolderName)
	if found and found:IsA("Folder") then
		remotesFolder = found
		return found
	end
	return nil
end

local function broadcastToast(level: "info" | "warn" | "success", text: string)
	local folder = resolveRemotesFolder()
	if not folder then
		return
	end
	local toastRemote = folder:FindFirstChild(RemotesContract.ServerToClient.NotificationToast)
	if not toastRemote or not toastRemote:IsA("RemoteEvent") then
		return
	end
	for _, pl in ipairs(Players:GetPlayers()) do
		toastRemote:FireClient(pl, {
			level = level,
			text = text,
		})
	end
end

local function buildPayloadFromRuntime(rt: ActiveRuntimeEvent?): Types.ActiveSeasonalEvent?
	if not rt then
		return nil
	end
	local rem = math.max(0, math.ceil(rt.endsAtClock - os.clock()))
	return {
		id = rt.def.id,
		displayName = rt.def.displayName,
		description = rt.def.description,
		remainingSec = rem,
		billTrafficMult = rt.def.billTrafficMult,
		ewalletMult = rt.def.ewalletMult,
		disruptionRateMult = rt.def.disruptionRateMult,
		tipMult = rt.def.tipMult,
	}
end

local function fireEventChanged(payload: Types.ActiveSeasonalEvent?)
	Workspace:SetAttribute("ActiveSeasonalEvent", if payload then payload.id else "")
	for _, cb in ipairs(eventChangedListeners) do
		local ok, err = pcall(cb, payload)
		if not ok then
			warn("[EventService] onEventChanged callback error: " .. tostring(err))
		end
	end
end

local function endCurrentEventInternal(sendNotice: boolean)
	local current = activeRuntime
	if not current then
		return
	end
	activeRuntime = nil
	nextScheduledStartAt = os.clock() + readQuietCooldownSec()

	AnalyticsService.logCustom(nil, "seasonal_event_ended", 0, {
		eventId = current.def.id,
		displayName = current.def.displayName,
	})

	if sendNotice then
		broadcastToast(
			"info",
			string.format("Keramaian %s mulai reda. Suasana jalan kampung kembali seperti biasa.", current.def.displayName)
		)
	end

	fireEventChanged(nil)
end

local function startEventInternal(def: NormalizedEventDef, durationOverrideSec: number?, isTestOverride: boolean): Types.ActiveSeasonalEvent
	local dur = if isFinitePositive(durationOverrideSec)
		then math.max(1, math.floor(durationOverrideSec :: number))
		else def.durationSec
	local now = os.clock()

	activeRuntime = {
		def = def,
		startedAtClock = now,
		endsAtClock = now + dur,
		isTestOverride = isTestOverride,
	}
	nextScheduledStartAt = now + dur + readQuietCooldownSec()

	AnalyticsService.logCustom(nil, "seasonal_event_started", dur, {
		eventId = def.id,
		displayName = def.displayName,
		isTest = isTestOverride,
	})

	broadcastToast(
		"info",
		string.format("Kabar Kampung - %s: %s", def.displayName, def.description)
	)

	local payload = buildPayloadFromRuntime(activeRuntime) :: Types.ActiveSeasonalEvent
	fireEventChanged(payload)
	return payload
end

function EventService.getEventDefinition(eventId: string): NormalizedEventDef?
	if typeof(eventId) ~= "string" then
		return nil
	end
	local key = string.lower(string.match(eventId, "^%s*(.-)%s*$") or "")
	local def = catalogById[key]
	if def then
		return table.clone(def)
	end
	return nil
end

function EventService.getActiveEvent(): Types.ActiveSeasonalEvent?
	local rt = activeRuntime
	if not rt then
		return nil
	end
	if os.clock() >= rt.endsAtClock then
		endCurrentEventInternal(true)
		return nil
	end
	return buildPayloadFromRuntime(activeRuntime)
end

function EventService.getBillTrafficMult(): number
	local ev = EventService.getActiveEvent()
	return if ev then ev.billTrafficMult else 1.0
end

function EventService.getEwalletMult(): number
	local ev = EventService.getActiveEvent()
	return if ev then ev.ewalletMult else 1.0
end

function EventService.getDisruptionRateMult(): number
	local ev = EventService.getActiveEvent()
	return if ev then ev.disruptionRateMult else 1.0
end

function EventService.getTipMult(): number
	local ev = EventService.getActiveEvent()
	return if ev then ev.tipMult else 1.0
end

function EventService.getCommissionMult(): number
	local rt = activeRuntime
	if rt and os.clock() < rt.endsAtClock then
		return rt.def.commissionMult
	end
	return 1.0
end

function EventService.onEventChanged(cb: (Types.ActiveSeasonalEvent?) -> ())
	if typeof(cb) == "function" then
		table.insert(eventChangedListeners, cb)
	end
end

-- Kait Hadiah Event Kampung (Item 9): HP Operasional Loket (WargaChat) dapat diklaim selama ada event aktif.
function EventService.isPhoneRewardClaimable(): boolean
	return EventService.getActiveEvent() ~= nil
end

function EventService.getActiveEventBannerNote(): string
	local ev = EventService.getActiveEvent()
	if not ev then
		return ""
	end
	return string.format("Kampung sedang ramai (%s): peluang tip & antrean warga meningkat!", ev.displayName)
end

function EventService.startServerBlessingEvent(sponsorName: string, durationRealSec: number?): Types.ActiveSeasonalEvent
	local def = catalogById["jumat_berkah"] or FALLBACK_KAMPUNG_EVENTS.jumat_berkah
	local dur = if isFinitePositive(durationRealSec) then math.max(60, math.floor(durationRealSec :: number)) else 600
	local safeSponsor = if typeof(sponsorName) == "string" and sponsorName ~= ""
		then string.sub(sponsorName, 1, 32)
		else "Warga Dermawan"
	local customDef: NormalizedEventDef = {
		id = def.id,
		displayName = "Selamatan Berkah (" .. safeSponsor .. ")",
		description = string.format(
			"Syukuran dari %s! Tip warga lebih ramah & alat jarang gangguan selama %d menit waktu asli.",
			safeSponsor,
			math.floor(dur / 60)
		),
		durationSec = dur,
		billTrafficMult = 1.25,
		ewalletMult = 1.30,
		disruptionRateMult = 0.55,
		tipMult = 1.40,
		commissionMult = 1.0,
		enabled = true,
		inRotation = false,
	}
	if activeRuntime then
		if activeRuntime.def.id == "jumat_berkah" and os.clock() < activeRuntime.endsAtClock then
			local remain = math.max(0, activeRuntime.endsAtClock - os.clock())
			return startEventInternal(customDef, remain + dur, true)
		end
		activeRuntime = nil
	end
	return startEventInternal(customDef, dur, true)
end

function EventService.setActiveEventForTest(eventId: string, durationSec: number?): (boolean, Types.ActiveSeasonalEvent?)
	if not RunService:IsStudio() then
		return false, nil
	end
	if typeof(eventId) ~= "string" then
		return false, nil
	end
	local key = string.lower(string.match(eventId, "^%s*(.-)%s*$") or "")
	local def = catalogById[key]
	if not def then
		return false, nil
	end

	if activeRuntime then
		activeRuntime = nil
	end
	local dur: number = if isFinitePositive(durationSec) then durationSec :: number else def.durationSec
	local payload = startEventInternal(def, dur, true)
	return true, payload
end

function EventService.clearActiveEventForTest(): boolean
	if not RunService:IsStudio() then
		return false
	end
	if activeRuntime then
		endCurrentEventInternal(true)
	else
		nextScheduledStartAt = os.clock() + readQuietCooldownSec()
		fireEventChanged(nil)
	end
	return true
end

function EventService.init(remotes: Folder?)
	if remotes then
		remotesFolder = remotes
	end
	if initialized then
		return
	end
	initialized = true

	AnalyticsService.init()
	rebuildCatalogFromConfig()
	Workspace:SetAttribute("ActiveSeasonalEvent", "")
	nextScheduledStartAt = os.clock() + readInitialQuietSec()

	local manualId = EventsConfig.ManualOverrideEventId
	if typeof(manualId) == "string" and manualId ~= "" then
		local overrideDef = catalogById[string.lower(manualId)]
		if overrideDef and Calendar.eligible(overrideDef.id, Calendar.at(DateTime.now().UnixTimestamp)) then
			startEventInternal(overrideDef, overrideDef.durationSec, false)
		end
	end

	-- Single-threaded loop scheduler event musiman kampung otomatis dengan jeda tenang
	task.spawn(function()
		while true do
			task.wait(STEP_TICK_SEC)
			local now = os.clock()
			local date = Calendar.at(DateTime.now().UnixTimestamp)
			local current = activeRuntime
			if current then
				if now >= current.endsAtClock or (not current.isTestOverride and not Calendar.eligible(current.def.id, date)) then
					endCurrentEventInternal(true)
				end
			else
				if #rotationOrder > 0 and now >= nextScheduledStartAt then
					-- Slot yang tidak cocok tanggal tetap jadi masa tenang.
					-- Jangan mengganti semua slot kosong dengan mati listrik.
					rotationCursor = (rotationCursor % #rotationOrder) + 1
					local nextDef = catalogById[rotationOrder[rotationCursor]]
					if nextDef and nextDef.enabled and Calendar.eligible(nextDef.id, date) then
						startEventInternal(nextDef, nextDef.durationSec, false)
					else
						nextScheduledStartAt = now + readQuietCooldownSec()
					end
				end
			end
		end
	end)
end

return EventService
