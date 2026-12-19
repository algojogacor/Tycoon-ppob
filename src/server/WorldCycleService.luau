--!strict
-- WorldCycleService.luau
-- Siklus siang-sore-malam kampung Indonesia 12 menit sinkron server (Lighting.ClockTime + lampu jalan/halaman),
-- serta rotasi harian "Info Warga Hari Ini" (demand surge layanan PPOB & bonus komisi harian).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)
local Calendar = require(ReplicatedStorage.Shared.Calendar)

local WorldCycleService = {}

export type SurgeInfo = {
	dayIndex: number,
	dayName: string,
	serviceId: string,
	serviceAlias: string,
	serviceName: string,
	serviceIds: { string },
	boostedService: string,
	title: string,
	headline: string,
	description: string,
	commissionMult: number,
	commissionMultiplier: number,
	multiplier: number,
	spawnMult: number,
	spawnMultiplier: number,
	serviceWeightMult: number,
	active: boolean,
}

export type CycleSyncMetadata = {
	dayTimeLabel: string,
	clockTime: number,
	dayIndex: number,
	dayName: string,
	phaseName: string,
	isNight: boolean,
	surgeInfo: SurgeInfo,
}

-- Rumus waktu selaras referensi `warnet-life` (realLifeSecondsTo1InGameMinute = 2.0):
--   timeOfDay = (timeOfDay + (dt / 2.0) / 60) % 24
-- Perbandingan:
--   - Lama: 0.5 dtk nyata/menit game (720 dtk = 24 jam, 1 jam = 30 dtk) -> terlalu cepat.
--   - bakso-simulator: 3.0 dtk nyata/menit game (4.320 dtk = 24 jam, 1 jam = 180 dtk).
--   - warnet-life (dipakai): 2.0 dtk nyata/menit game (2.880 dtk = 24 jam, 1 jam = 120 dtk = 2 mnt).
-- Jam kerja 07:30-19:30 WIB = 24 menit nyata sehingga nyaman melayani belasan pelanggan bertahap.
local REAL_SECONDS_PER_INGAME_MINUTE = 2.0
local CYCLE_DURATION_SEC = REAL_SECONDS_PER_INGAME_MINUTE * 1440 -- 2880 detik (48 menit nyata / 24 jam game)
local HOURS_PER_REAL_SEC = 24 / CYCLE_DURATION_SEC
local START_CLOCK_TIME = 7.5 -- 07:30 pagi hangat kampung (sinkron Stage 0 & ayam berkokok)
local DAWN_TIRED_HOUR = 5.5 -- 05:30 subuh: batas evaluasi begadang/ngantuk
local MORNING_WAKE_HOUR = 6.5 -- 06:30 pagi: jam bangun setelah tidur
local STEP_INTERVAL_SEC = 1.0
local BROADCAST_INTERVAL_SEC = 15.0

-- Pemetaan alias ID layanan agar kompatibel dengan kontrak M1 & M2 sekaligus
local SERVICE_ALIASES: { [string]: string } = {
	token_listrik = "pln_token",
	pln_token = "token_listrik",
	tagihan_pln = "pln_postpaid",
	pln_postpaid = "tagihan_pln",
	topup_ewallet = "ewallet",
	ewallet = "topup_ewallet",
	transfer_bank = "paket_cod",
	paket_cod = "transfer_bank",
}

local function resolveCanonicalServiceId(preferred: string, fallback: string): string
	if TransactionsConfig.Services[preferred] then
		return preferred
	end
	if TransactionsConfig.Services[fallback] then
		return fallback
	end
	return preferred
end

type DailySurgeTemplate = {
	dayName: string,
	primaryId: string,
	aliasId: string,
	title: string,
	headline: string,
	description: string,
	commissionMult: number,
	spawnMult: number,
	serviceWeightMult: number,
}

local DAILY_SURGES: { DailySurgeTemplate } = {
	{
		dayName = "Senin",
		primaryId = "token_listrik",
		aliasId = "pln_token",
		title = "Senin Meteran Bunyi",
		headline = "Senin: Banyak rumah kehabisan token listrik pagi ini",
		description = "Bunyi meteran bersahutan di gang sejak subuh. Warga ramai cari isi ulang token listrik.",
		commissionMult = 1.20,
		spawnMult = 1.18,
		serviceWeightMult = 2.4,
	},
	{
		dayName = "Selasa",
		primaryId = "pulsa",
		aliasId = "pulsa",
		title = "Selasa Kuota Tipis",
		headline = "Selasa: Anak sekolah dan warga ramai isi pulsa",
		description = "Banyak kuota habis buat tugas dan kabaran keluarga. Pembeli pulsa dan paket data lagi ramai.",
		commissionMult = 1.15,
		spawnMult = 1.15,
		serviceWeightMult = 2.3,
	},
	{
		dayName = "Rabu",
		primaryId = "pdam",
		aliasId = "pdam",
		title = "Rabu Tagihan Air",
		headline = "Rabu: Jadwal warga kampung bayar tagihan air",
		description = "Ibu-ibu sekitar gang serempak melunasi rekening air sebelum jatuh tempo.",
		commissionMult = 1.20,
		spawnMult = 1.15,
		serviceWeightMult = 2.5,
	},
	{
		dayName = "Kamis",
		primaryId = "tagihan_pln",
		aliasId = "pln_postpaid",
		title = "Kamis Tagihan Listrik",
		headline = "Kamis: Giliran pelunasan rekening listrik bulanan",
		description = "Bapak-bapak dan pemilik warung mampir melunasi tagihan listrik bulanan.",
		commissionMult = 1.20,
		spawnMult = 1.18,
		serviceWeightMult = 2.4,
	},
	{
		dayName = "Jumat",
		primaryId = "bpjs",
		aliasId = "bpjs",
		title = "Jumat Iuran Kesehatan",
		headline = "Jumat: Warga ramai setor iuran kesehatan keluarga",
		description = "Habis dari pasar dan masjid, banyak warga sekalian bereskan iuran kesehatan bulanan.",
		commissionMult = 1.25,
		spawnMult = 1.15,
		serviceWeightMult = 2.5,
	},
	{
		dayName = "Sabtu",
		primaryId = "topup_ewallet",
		aliasId = "ewallet",
		title = "Akhir Pekan Dompet Digital",
		headline = "Sabtu: Isi saldo dompet digital lagi laris",
		description = "Warga siap belanja akhir pekan dan pesan makan malam bareng keluarga.",
		commissionMult = 1.20,
		spawnMult = 1.24,
		serviceWeightMult = 2.5,
	},
	{
		dayName = "Minggu",
		primaryId = "transfer_bank",
		aliasId = "paket_cod",
		title = "Minggu Setoran & Kiriman",
		headline = "Minggu: Pedagang pasar ramai kirim uang setoran",
		description = "Pedagang dan perantau mampir kirim uang belanja serta setoran mingguan ke kampung.",
		commissionMult = 1.25,
		spawnMult = 1.22,
		serviceWeightMult = 2.4,
	},
}

type LampLightRecord = {
	light: Light,
	origBrightness: number,
}

type LampBulbRecord = {
	part: BasePart,
	origColor: Color3,
	origMaterial: Enum.Material,
}

type LightingPreset = {
	brightness: number,
	outdoorAmbient: Color3,
	ambient: Color3,
	colorShiftTop: Color3,
	atmoColor: Color3,
	atmoDecay: Color3,
	atmoHaze: number,
}

local PRESET_DAWN: LightingPreset = {
	brightness = 1.85,
	outdoorAmbient = Color3.fromRGB(134, 128, 126),
	ambient = Color3.fromRGB(102, 96, 98),
	colorShiftTop = Color3.fromRGB(36, 22, 12),
	atmoColor = Color3.fromRGB(232, 206, 182),
	atmoDecay = Color3.fromRGB(184, 152, 134),
	atmoHaze = 0.42,
}

local PRESET_MORNING: LightingPreset = {
	brightness = 2.2,
	outdoorAmbient = Color3.fromRGB(146, 148, 138),
	ambient = Color3.fromRGB(114, 110, 102),
	colorShiftTop = Color3.fromRGB(16, 13, 8),
	atmoColor = Color3.fromRGB(224, 214, 194),
	atmoDecay = Color3.fromRGB(186, 174, 152),
	atmoHaze = 0.32,
}

local PRESET_NOON: LightingPreset = {
	brightness = 2.4,
	outdoorAmbient = Color3.fromRGB(154, 154, 144),
	ambient = Color3.fromRGB(122, 118, 110),
	colorShiftTop = Color3.fromRGB(14, 14, 10),
	atmoColor = Color3.fromRGB(228, 224, 210),
	atmoDecay = Color3.fromRGB(190, 184, 168),
	atmoHaze = 0.28,
}

local PRESET_AFTERNOON: LightingPreset = {
	brightness = 2.0,
	outdoorAmbient = Color3.fromRGB(154, 132, 112),
	ambient = Color3.fromRGB(118, 102, 88),
	colorShiftTop = Color3.fromRGB(48, 26, 10),
	atmoColor = Color3.fromRGB(240, 198, 154),
	atmoDecay = Color3.fromRGB(192, 144, 112),
	atmoHaze = 0.44,
}

local PRESET_NIGHT: LightingPreset = {
	brightness = 1.25,
	outdoorAmbient = Color3.fromRGB(76, 84, 110),
	ambient = Color3.fromRGB(70, 74, 92),
	colorShiftTop = Color3.fromRGB(8, 12, 24),
	atmoColor = Color3.fromRGB(92, 104, 138),
	atmoDecay = Color3.fromRGB(56, 64, 92),
	atmoHaze = 0.48,
}

local initialized = false
local currentClockTime = START_CLOCK_TIME
local today = Calendar.at(DateTime.now().UnixTimestamp)
local dateDayOverrideForTest: number? = nil
local currentDayIndex = today.weekday

local function getEffectiveDate()
	if dateDayOverrideForTest ~= nil then
		return {
			year = today.year,
			month = today.month,
			day = dateDayOverrideForTest,
			weekday = today.weekday,
			first = today.first,
			count = today.count,
			key = string.format("%04d-%02d-%02d", today.year, today.month, dateDayOverrideForTest),
		}
	end
	return today
end
local cycleDayCount = 1
local lampsActive: boolean? = nil
local lastBroadcastClock = 0
local lastPhaseName = ""

local cachedLampLights: { LampLightRecord } = {}
local cachedLampBulbs: { LampBulbRecord } = {}
local cycleListeners: { (CycleSyncMetadata) -> () } = {}
local dawnListeners: { (number, number, number) -> () } = {}

local function lerpNumber(a: number, b: number, t: number): number
	return a + (b - a) * math.clamp(t, 0, 1)
end

local function blendPresets(a: LightingPreset, b: LightingPreset, alpha: number): LightingPreset
	local t = math.clamp(alpha, 0, 1)
	return {
		brightness = lerpNumber(a.brightness, b.brightness, t),
		outdoorAmbient = a.outdoorAmbient:Lerp(b.outdoorAmbient, t),
		ambient = a.ambient:Lerp(b.ambient, t),
		colorShiftTop = a.colorShiftTop:Lerp(b.colorShiftTop, t),
		atmoColor = a.atmoColor:Lerp(b.atmoColor, t),
		atmoDecay = a.atmoDecay:Lerp(b.atmoDecay, t),
		atmoHaze = lerpNumber(a.atmoHaze, b.atmoHaze, t),
	}
end

local function evaluateLightingPreset(clockTime: number): LightingPreset
	local h = clockTime % 24
	if h >= 5.5 and h < 7.5 then
		return blendPresets(PRESET_NIGHT, PRESET_DAWN, (h - 5.5) / 2.0)
	elseif h >= 7.5 and h < 10.5 then
		return blendPresets(PRESET_DAWN, PRESET_MORNING, (h - 7.5) / 3.0)
	elseif h >= 10.5 and h < 14.5 then
		return blendPresets(PRESET_MORNING, PRESET_NOON, (h - 10.5) / 4.0)
	elseif h >= 14.5 and h < 17.2 then
		return blendPresets(PRESET_NOON, PRESET_AFTERNOON, (h - 14.5) / 2.7)
	elseif h >= 17.2 and h < 19.2 then
		return blendPresets(PRESET_AFTERNOON, PRESET_NIGHT, (h - 17.2) / 2.0)
	else
		return PRESET_NIGHT
	end
end

local function getPhaseNameForHour(clockTime: number): string
	local h = clockTime % 24
	if h >= 5.5 and h < 11.0 then
		return "Pagi"
	elseif h >= 11.0 and h < 15.0 then
		return "Siang"
	elseif h >= 15.0 and h < 18.0 then
		return "Sore"
	end
	return "Malam"
end

local function isNightHour(clockTime: number): boolean
	local h = clockTime % 24
	return h >= 17.5 or h < 6.0
end

local function formatClockHHMM(clockTime: number): string
	local h = clockTime % 24
	local hours = math.floor(h)
	local mins = math.floor((h - hours) * 60)
	return string.format("%02d:%02d", hours, mins)
end

local function isStreetOrYardLampName(name: string): boolean
	local low = string.lower(name)
	return string.find(low, "lampu", 1, true) ~= nil
		or string.find(low, "lamp", 1, true) ~= nil
		or string.find(low, "yardglow", 1, true) ~= nil
		or string.find(low, "lantern", 1, true) ~= nil
end

local function scanKampungStreetLamps()
	table.clear(cachedLampLights)
	table.clear(cachedLampBulbs)

	local mapFolder = Workspace:FindFirstChild("Map")
	if not mapFolder then
		return
	end
	local envFolder = mapFolder:FindFirstChild("Environment") or mapFolder
	local plotsFolder = Workspace:FindFirstChild("Plots")

	for _, desc in ipairs(envFolder:GetDescendants()) do
		if plotsFolder and desc:IsDescendantOf(plotsFolder) then
			continue
		end

		if desc:IsA("Light") then
			local parentName = if desc.Parent then desc.Parent.Name else ""
			local grandName = if desc.Parent and desc.Parent.Parent then desc.Parent.Parent.Name else ""
			if isStreetOrYardLampName(desc.Name) or isStreetOrYardLampName(parentName) or isStreetOrYardLampName(grandName) then
				local origB = desc:GetAttribute("OrigLampBrightness")
				if typeof(origB) ~= "number" then
					origB = math.max(0.45, desc.Brightness)
					desc:SetAttribute("OrigLampBrightness", origB)
				end
				table.insert(cachedLampLights, {
					light = desc,
					origBrightness = origB :: number,
				})
			end
		elseif desc:IsA("BasePart") then
			if desc.Name == "KacaLampu" or desc.Name == "KapLampuTenis" or desc.Name == "StreetLampBulb" then
				table.insert(cachedLampBulbs, {
					part = desc,
					origColor = desc.Color,
					origMaterial = desc.Material,
				})
			end
		end
	end
end

local function applyStreetLampsState(turnOn: boolean)
	if lampsActive == turnOn then
		return
	end
	lampsActive = turnOn

	for _, rec in ipairs(cachedLampLights) do
		if rec.light.Parent then
			rec.light.Enabled = turnOn
			if turnOn then
				rec.light.Brightness = math.max(rec.origBrightness, 0.72)
			end
		end
	end

	for _, bulb in ipairs(cachedLampBulbs) do
		if bulb.part.Parent then
			if turnOn then
				bulb.part.Material = Enum.Material.Neon
				bulb.part.Color = Color3.fromRGB(255, 214, 134)
			else
				bulb.part.Material = Enum.Material.SmoothPlastic
				bulb.part.Color = Color3.fromRGB(224, 216, 198)
			end
		end
	end
end

local function buildSurgeInfo(dayIdx: number): SurgeInfo
	local slot = ((dayIdx - 1) % #DAILY_SURGES) + 1
	local tpl = DAILY_SURGES[slot]
	local peakKind = Calendar.getPpobPeakKind(getEffectiveDate())
	if peakKind == "tanggal_16" then
		local primarySvc = resolveCanonicalServiceId("pdam", "pdam_kota")
		local svcCfg = TransactionsConfig.Services[primarySvc]
		local svcDisplay = if svcCfg then svcCfg.displayName else "PDAM Kota Surabaya"
		return {
			dayIndex = dayIdx,
			dayName = tpl.dayName,
			serviceId = primarySvc,
			serviceAlias = "pdam_kota",
			serviceName = svcDisplay,
			serviceIds = { "pdam", "pdam_kota", "pdam_kab", "tagihan_pln", "pln_postpaid", "wifi" },
			boostedService = primarySvc,
			title = "Ramai Tanggal 16: Jatuh Tempo Tagihan",
			headline = "Tgl 16: Awal jatuh tempo PDAM (16-30) & jelang batas PLN! Loket padat tagihan.",
			description = "Warga membawa struk bulan lalu untuk melunasi air PDAM Surabaya, listrik pascabayar, dan WiFi.",
			commissionMult = 1.15,
			commissionMultiplier = 1.15,
			multiplier = 1.15,
			spawnMult = 1.48,
			spawnMultiplier = 1.48,
			serviceWeightMult = 2.6,
			active = true,
		}
	elseif peakKind == "tanggal_30" then
		local primarySvc = resolveCanonicalServiceId("pdam", "pdam_kota")
		local svcCfg = TransactionsConfig.Services[primarySvc]
		local svcDisplay = if svcCfg then svcCfg.displayName else "PDAM Kota Surabaya"
		return {
			dayIndex = dayIdx,
			dayName = tpl.dayName,
			serviceId = primarySvc,
			serviceAlias = "pdam_kota",
			serviceName = svcDisplay,
			serviceIds = { "pdam", "pdam_kota", "pdam_kab", "tagihan_pln", "pln_postpaid", "bpjs", "cicilan" },
			boostedService = primarySvc,
			title = "Ramai Tanggal 30: Batas Akhir Bayar",
			headline = "Tgl 30: Batas akhir jatuh tempo PDAM & tutup bulan! Warga ramai melunasi tagihan.",
			description = "Hari terakhir sebelum denda jatuh tempo. Antrean tagihan air, listrik, BPJS, dan angsuran memuncak.",
			commissionMult = 1.20,
			commissionMultiplier = 1.20,
			multiplier = 1.20,
			spawnMult = 1.55,
			spawnMultiplier = 1.55,
			serviceWeightMult = 2.8,
			active = true,
		}
	end

	local resolvedService = resolveCanonicalServiceId(tpl.primaryId, tpl.aliasId)
	local svcCfg = TransactionsConfig.Services[resolvedService]
	local svcDisplay = if svcCfg then svcCfg.displayName else resolvedService
	local serviceIds: { string } = { resolvedService }
	if tpl.aliasId ~= resolvedService then
		table.insert(serviceIds, tpl.aliasId)
	end
	local finalSpawnMult = if peakKind == "window_jatuh_tempo" then math.max(tpl.spawnMult, 1.22) else tpl.spawnMult
	return {
		dayIndex = dayIdx,
		dayName = tpl.dayName,
		serviceId = resolvedService,
		serviceAlias = tpl.aliasId,
		serviceName = svcDisplay,
		serviceIds = serviceIds,
		boostedService = resolvedService,
		title = tpl.title,
		headline = tpl.headline,
		description = tpl.description,
		commissionMult = tpl.commissionMult,
		commissionMultiplier = tpl.commissionMult,
		multiplier = tpl.commissionMult,
		spawnMult = finalSpawnMult,
		spawnMultiplier = finalSpawnMult,
		serviceWeightMult = tpl.serviceWeightMult,
		active = true,
	}
end

local function applyLightingAndAttributes()
	local preset = evaluateLightingPreset(currentClockTime)
	Lighting.ClockTime = currentClockTime
	Lighting.Brightness = preset.brightness
	Lighting.OutdoorAmbient = preset.outdoorAmbient
	Lighting.Ambient = preset.ambient
	Lighting.ColorShift_Top = preset.colorShiftTop

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Color = preset.atmoColor
		atmo.Decay = preset.atmoDecay
		atmo.Haze = preset.atmoHaze
	end

	local night = isNightHour(currentClockTime)
	applyStreetLampsState(night)

	local label = WorldCycleService.getDayTimeLabel()
	Workspace:SetAttribute("KampungClockTime", math.floor(currentClockTime * 100) / 100)
	Workspace:SetAttribute("DayTimeLabel", label)
	Workspace:SetAttribute("KampungDayIndex", currentDayIndex)
	Workspace:SetAttribute("KampungCycleDay", cycleDayCount)
	local effDate = getEffectiveDate()
	local peakKind = Calendar.getPpobPeakKind(effDate)
	Workspace:SetAttribute("KampungDate", effDate.key)
	Workspace:SetAttribute("KampungPpobPeak", peakKind or "")
	Workspace:SetAttribute("KampungIsNight", night)
end

local function notifyListeners()
	local meta = WorldCycleService.getSyncMetadata()
	for _, cb in ipairs(cycleListeners) do
		task.spawn(cb, meta)
	end
end

local function notifyDawnCrossed()
	for _, cb in ipairs(dawnListeners) do
		task.spawn(cb, cycleDayCount, currentDayIndex, currentClockTime)
	end
end

local function hasCrossedHour(prevHour: number, nextHour: number, thresholdHour: number): boolean
	local a = prevHour % 24
	local b = nextHour % 24
	if b >= a then
		return a < thresholdHour and b >= thresholdHour
	end
	-- Melewati tengah malam (mis. 23:55 -> 00:05 atau loncatan melewati 00:00)
	return a < thresholdHour or b >= thresholdHour
end

function WorldCycleService.getClockTime(): number
	return currentClockTime
end

function WorldCycleService.getDayIndex(): number
	return currentDayIndex
end

function WorldCycleService.getCycleDayCount(): number
	return cycleDayCount
end

function WorldCycleService.getPhaseName(): string
	return getPhaseNameForHour(currentClockTime)
end

function WorldCycleService.isNight(): boolean
	return isNightHour(currentClockTime)
end

function WorldCycleService.getCurrentSurge(): SurgeInfo
	return buildSurgeInfo(currentDayIndex)
end

function WorldCycleService.getDayTimeLabel(): string
	local surge = buildSurgeInfo(currentDayIndex)
	local phase = getPhaseNameForHour(currentClockTime)
	return string.format("%s • %s (%s)", surge.dayName, formatClockHHMM(currentClockTime), phase)
end

local function doesServiceMatchSurge(serviceId: string, surge: SurgeInfo): boolean
	if serviceId == surge.serviceId or serviceId == surge.serviceAlias then
		return true
	end
	local alias = SERVICE_ALIASES[serviceId]
	if alias and (alias == surge.serviceId or alias == surge.serviceAlias) then
		return true
	end
	if typeof(surge.serviceIds) == "table" then
		for _, id in ipairs(surge.serviceIds) do
			if id == serviceId or (alias ~= nil and id == alias) then
				return true
			end
		end
	end
	return false
end

function WorldCycleService.getServiceWeightMultiplier(serviceId: string): number
	local surge = buildSurgeInfo(currentDayIndex)
	if doesServiceMatchSurge(serviceId, surge) then
		return surge.serviceWeightMult
	end
	return 1.0
end

function WorldCycleService.getServiceCommissionMultiplier(serviceId: string): number
	local surge = buildSurgeInfo(currentDayIndex)
	if doesServiceMatchSurge(serviceId, surge) then
		return surge.commissionMult
	end
	return 1.0
end

function WorldCycleService.getSpawnRateMultiplier(): number
	local surge = buildSurgeInfo(currentDayIndex)
	local h = currentClockTime % 24
	local rushMult = 1.0
	if (h >= 7.0 and h <= 10.0) or (h >= 16.0 and h <= 19.5) then
		rushMult = 1.12
	elseif h >= 22.0 or h < 5.0 then
		rushMult = 0.88
	end
	return surge.spawnMult * rushMult
end

function WorldCycleService.getSyncMetadata(): CycleSyncMetadata
	return {
		dayTimeLabel = WorldCycleService.getDayTimeLabel(),
		clockTime = math.floor(currentClockTime * 100) / 100,
		dayIndex = currentDayIndex,
		dayName = buildSurgeInfo(currentDayIndex).dayName,
		phaseName = getPhaseNameForHour(currentClockTime),
		isNight = isNightHour(currentClockTime),
		surgeInfo = buildSurgeInfo(currentDayIndex),
	}
end

function WorldCycleService.onCycleChanged(callback: (CycleSyncMetadata) -> ())
	table.insert(cycleListeners, callback)
end

-- Dipicu setiap kali jam dunia melewati subuh (05:30) secara alami (untuk evaluasi begadang/ngantuk).
function WorldCycleService.onDawnCrossed(callback: (number, number, number) -> ())
	table.insert(dawnListeners, callback)
end

-- Memajukan jam dunia ke pagi hari baru (06:30) saat tidur solo tanpa memicu penalti begadang.
function WorldCycleService.advanceToMorning(targetHour: number?): (number, number)
	local wakeHour = if typeof(targetHour) == "number" and targetHour == targetHour
		then (targetHour % 24)
		else MORNING_WAKE_HOUR
	currentClockTime = wakeHour
	cycleDayCount += 1
	currentDayIndex += 1
	lastPhaseName = getPhaseNameForHour(currentClockTime)
	lastBroadcastClock = os.clock()
	applyLightingAndAttributes()
	notifyListeners()
	return cycleDayCount, currentDayIndex
end

function WorldCycleService.setDateOverrideForTest(dayOfMonth: number?)
	if not game:GetService("RunService"):IsStudio() then
		return
	end
	if dayOfMonth == nil then
		dateDayOverrideForTest = nil
	else
		dateDayOverrideForTest = math.clamp(math.floor(dayOfMonth), 1, 31)
	end
	applyLightingAndAttributes()
	notifyListeners()
end

function WorldCycleService.setClockTimeForTest(clockTime: number, dayIndex: number?, triggerDawnCheck: boolean?)
	local prevClock = currentClockTime
	if typeof(clockTime) == "number" and clockTime == clockTime then
		currentClockTime = clockTime % 24
	end
	if typeof(dayIndex) == "number" and dayIndex >= 1 then
		currentDayIndex = math.floor(dayIndex)
	end
	local dawnCrossed = triggerDawnCheck == true and hasCrossedHour(prevClock, currentClockTime, DAWN_TIRED_HOUR)
	if dawnCrossed then
		cycleDayCount += 1
		if typeof(dayIndex) ~= "number" then
			currentDayIndex += 1
		end
	end
	lastPhaseName = getPhaseNameForHour(currentClockTime)
	applyLightingAndAttributes()
	notifyListeners()
	if dawnCrossed then
		notifyDawnCrossed()
	end
end

-- Helper QA deterministik untuk menyimulasikan jam melewati 05:30 subuh (memicu evaluasi ngantuk).
function WorldCycleService.simulateDawnCrossingForTest(): (number, number)
	currentClockTime = DAWN_TIRED_HOUR + 0.05
	cycleDayCount += 1
	currentDayIndex += 1
	lastPhaseName = getPhaseNameForHour(currentClockTime)
	applyLightingAndAttributes()
	notifyListeners()
	notifyDawnCrossed()
	return cycleDayCount, currentDayIndex
end

function WorldCycleService.init(_remotes: Folder?)
	if initialized then
		return
	end
	initialized = true

	scanKampungStreetLamps()
	lastPhaseName = getPhaseNameForHour(currentClockTime)
	lastBroadcastClock = os.clock()
	applyLightingAndAttributes()

	task.spawn(function()
		local lastTick = os.clock()
		while true do
			task.wait(STEP_INTERVAL_SEC)
			local now = os.clock()
			local dt = math.clamp(now - lastTick, 0, 5.0)
			lastTick = now

			local prevClock = currentClockTime
			currentClockTime = (currentClockTime + dt * HOURS_PER_REAL_SEC) % 24
			local dawnCrossed = hasCrossedHour(prevClock, currentClockTime, DAWN_TIRED_HOUR)
			local date = Calendar.at(DateTime.now().UnixTimestamp)
			local dayRolled = date.key ~= today.key
			if dayRolled then
				today = date
			end
			if dawnCrossed then
				cycleDayCount += 1
				currentDayIndex += 1
			elseif dayRolled then
				currentDayIndex = date.weekday
			end

			applyLightingAndAttributes()

			local phaseNow = getPhaseNameForHour(currentClockTime)
			local phaseChanged = phaseNow ~= lastPhaseName
			if phaseChanged then
				lastPhaseName = phaseNow
			end

			if dawnCrossed or dayRolled or phaseChanged or (now - lastBroadcastClock >= BROADCAST_INTERVAL_SEC) then
				lastBroadcastClock = now
				notifyListeners()
			end
			if dawnCrossed then
				notifyDawnCrossed()
			end
		end
	end)
end

return WorldCycleService
