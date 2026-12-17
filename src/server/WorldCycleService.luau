--!strict
-- WorldCycleService.luau
-- Siklus siang-sore-malam kampung Indonesia 12 menit sinkron server (Lighting.ClockTime + lampu jalan/halaman),
-- serta rotasi harian "Info Warga Hari Ini" (demand surge layanan PPOB & bonus komisi harian).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)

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

-- 12 menit nyata = 24 jam in-game (1 jam in-game = 30 detik nyata)
local CYCLE_DURATION_SEC = 720
local HOURS_PER_REAL_SEC = 24 / CYCLE_DURATION_SEC
local START_CLOCK_TIME = 9.4 -- Pagi hangat kampung (sinkron Stage 0)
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
		headline = "Senin: Token Listrik rame! (+20% Komisi)",
		description = "Banyak warga kehabisan token pagi-pagi. Peluang Token Listrik & bonus komisi +20%!",
		commissionMult = 1.20,
		spawnMult = 1.18,
		serviceWeightMult = 2.4,
	},
	{
		dayName = "Selasa",
		primaryId = "pulsa",
		aliasId = "pulsa",
		title = "Selasa Kuota Tipis",
		headline = "Selasa: Pulsa & Paket Data ngebut! (+15% Komisi)",
		description = "Bocil & mahasiswa borong paket data. Permintaan Pulsa melonjak +15% komisi!",
		commissionMult = 1.15,
		spawnMult = 1.15,
		serviceWeightMult = 2.3,
	},
	{
		dayName = "Rabu",
		primaryId = "pdam",
		aliasId = "pdam",
		title = "Rabu Tagihan Air",
		headline = "Rabu: Tagihan PDAM membludak! (+20% Komisi)",
		description = "Warga serempak bayar rekening air kampung. Komisi PDAM naik +20%!",
		commissionMult = 1.20,
		spawnMult = 1.15,
		serviceWeightMult = 2.5,
	},
	{
		dayName = "Kamis",
		primaryId = "tagihan_pln",
		aliasId = "pln_postpaid",
		title = "Kamis Tanggal Tua PLN",
		headline = "Kamis: Tagihan PLN multi-bulan! (+20% Komisi)",
		description = "Bapak-bapak & juragan bayar tagihan listrik bulanan. Komisi PLN +20%!",
		commissionMult = 1.20,
		spawnMult = 1.18,
		serviceWeightMult = 2.4,
	},
	{
		dayName = "Jumat",
		primaryId = "bpjs",
		aliasId = "bpjs",
		title = "Jumat Sehat Warga",
		headline = "Jumat: Layanan BPJS ramai lancar! (+25% Komisi)",
		description = "Warga antre bayar iuran kesehatan keluarga. Komisi BPJS naik +25%!",
		commissionMult = 1.25,
		spawnMult = 1.15,
		serviceWeightMult = 2.5,
	},
	{
		dayName = "Sabtu",
		primaryId = "topup_ewallet",
		aliasId = "ewallet",
		title = "Akhir Pekan e-Wallet",
		headline = "Sabtu: Top-Up Dompet Digital rame! (+20% Komisi)",
		description = "Warga siap malam mingguan & belanja online. Layanan e-Wallet banjir +20% komisi!",
		commissionMult = 1.20,
		spawnMult = 1.24,
		serviceWeightMult = 2.5,
	},
	{
		dayName = "Minggu",
		primaryId = "transfer_bank",
		aliasId = "paket_cod",
		title = "Minggu Belanja & COD",
		headline = "Minggu: Transfer & Paket COD ramai! (+25% Komisi)",
		description = "Pedagang pasar & warga setor transaksi pekanan. Komisi Transfer/COD +25%!",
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
local currentDayIndex = 1
local lampsActive: boolean? = nil
local lastBroadcastClock = 0
local lastPhaseName = ""

local cachedLampLights: { LampLightRecord } = {}
local cachedLampBulbs: { LampBulbRecord } = {}
local cycleListeners: { (CycleSyncMetadata) -> () } = {}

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
	local resolvedService = resolveCanonicalServiceId(tpl.primaryId, tpl.aliasId)
	local svcCfg = TransactionsConfig.Services[resolvedService]
	local svcDisplay = if svcCfg then svcCfg.displayName else resolvedService
	local serviceIds: { string } = { resolvedService }
	if tpl.aliasId ~= resolvedService then
		table.insert(serviceIds, tpl.aliasId)
	end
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
		spawnMult = tpl.spawnMult,
		spawnMultiplier = tpl.spawnMult,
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
	Workspace:SetAttribute("KampungIsNight", night)
end

local function notifyListeners()
	local meta = WorldCycleService.getSyncMetadata()
	for _, cb in ipairs(cycleListeners) do
		task.spawn(cb, meta)
	end
end

function WorldCycleService.getClockTime(): number
	return currentClockTime
end

function WorldCycleService.getDayIndex(): number
	return currentDayIndex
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

function WorldCycleService.setClockTimeForTest(clockTime: number, dayIndex: number?)
	if typeof(clockTime) == "number" and clockTime == clockTime then
		currentClockTime = clockTime % 24
	end
	if typeof(dayIndex) == "number" and dayIndex >= 1 then
		currentDayIndex = math.floor(dayIndex)
	end
	applyLightingAndAttributes()
	notifyListeners()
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

			local prevHour = currentClockTime
			currentClockTime += dt * HOURS_PER_REAL_SEC

			local dayRolled = false
			if currentClockTime >= 24 then
				currentClockTime = currentClockTime % 24
				currentDayIndex += 1
				dayRolled = true
			elseif prevHour > currentClockTime then
				currentDayIndex += 1
				dayRolled = true
			end

			applyLightingAndAttributes()

			local phaseNow = getPhaseNameForHour(currentClockTime)
			local phaseChanged = phaseNow ~= lastPhaseName
			if phaseChanged then
				lastPhaseName = phaseNow
			end

			if dayRolled or phaseChanged or (now - lastBroadcastClock >= BROADCAST_INTERVAL_SEC) then
				lastBroadcastClock = now
				notifyListeners()
			end
		end
	end)
end

return WorldCycleService
