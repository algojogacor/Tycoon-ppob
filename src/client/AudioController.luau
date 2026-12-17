--!strict
-- AudioController.luau
-- Pengelola audio M2 dengan hirarki SoundGroup (Master -> BGM / SFX / UI),
-- rotasi 3-take anti-repeat dari SoundBank.luau, auto-ducking bgm_loket_chill saat SFX penting berbunyi,
-- dan playback 2D flat di SoundService agar UI/SFX tidak ikut panning kamera (roblox-audio).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local SoundBank = require(ReplicatedStorage.Shared.Config.SoundBank)

local AudioController = {}

local BGM_BASE_GROUP_VOLUME = 1.0
local BGM_DUCKED_GROUP_VOLUME = 0.34
local DUCK_FADE_IN_SEC = 0.14
local DUCK_FADE_OUT_SEC = 0.45

-- Peta alias aman agar seluruh pemanggil lama & baru M2 tetap cocok ke SoundBank
local KEY_ALIASES: { [string]: string } = {
	printer_dotmatrix = "sfx_dotmatrix_print",
	cash_register = "sfx_cash_drawer",
	ui_alert = "sfx_printer_jam",
	qris_beep = "sfx_qris_beep",
	paper_tear = "sfx_paper_tear",
	coin_reward = "sfx_coin_reward",
	upgrade_buy = "sfx_upgrade_buy",
	vip_spawn = "sfx_vip_spawn",
	customer_angry = "sfx_customer_angry",
	pc_lag = "sfx_pc_lag",
	pc_ding = "sfx_pc_ding",
	ui_click = "sfx_ui_click",
	seasonal_event = "sfx_vip_spawn",
	boost_start = "sfx_upgrade_buy",
}

-- Role yang otomatis men-duck bgm_loket_chill saat berbunyi
local AUTO_DUCK_ROLES: { [string]: boolean } = {
	sfx_dotmatrix_print = true,
	sfx_cash_drawer = true,
	sfx_printer_jam = true,
	sfx_pc_lag = true,
	sfx_upgrade_buy = true,
	sfx_vip_spawn = true,
	sfx_customer_angry = true,
}

type RolePool = {
	spec: SoundBank.SoundRoleSpec,
	sounds: { Sound },
	lengths: { number },
	lastIndex: number,
	activeLoopedSound: Sound?,
}

local rng = Random.new()
local sfxMuted = false
local musicMuted = false
local initialized = false

local soundFolder: Folder? = nil
local masterGroup: SoundGroup? = nil
local bgmGroup: SoundGroup? = nil
local sfxGroup: SoundGroup? = nil
local uiGroup: SoundGroup? = nil

local rolePools: { [string]: RolePool } = {}
local activeDuckKeys: { [string]: number } = {}
local duckReleaseSeq = 0
local bgmDuckTween: Tween? = nil
local isBgmDucked = false

local function isPlayableId(assetId: string): boolean
	return assetId ~= "" and assetId ~= "rbxassetid://0"
end

local function ensureSoundGroup(parent: Instance, name: string): SoundGroup
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local grp = Instance.new("SoundGroup")
	grp.Name = name
	grp.Volume = 1.0
	grp.Parent = parent
	return grp
end

local function resolveTargetGroup(groupName: string): SoundGroup?
	if groupName == "Music" or groupName == "Ambience" then
		return bgmGroup
	elseif groupName == "UI" then
		return uiGroup
	end
	return sfxGroup
end

local function resolveRoleKey(key: string): string
	if rolePools[key] then
		return key
	end
	local aliased = KEY_ALIASES[key]
	if aliased and rolePools[aliased] then
		return aliased
	end
	return key
end

local function countActiveDucks(): number
	local n = 0
	for _ in pairs(activeDuckKeys) do
		n += 1
	end
	return n
end

local function updateBgmDuckVolume()
	if not bgmGroup then
		return
	end
	local shouldDuck = (not musicMuted) and (countActiveDucks() > 0)
	local targetVol = if musicMuted
		then 0
		elseif shouldDuck then BGM_DUCKED_GROUP_VOLUME
		else BGM_BASE_GROUP_VOLUME

	if shouldDuck == isBgmDucked and not musicMuted then
		return
	end
	isBgmDucked = shouldDuck

	if bgmDuckTween then
		bgmDuckTween:Cancel()
		bgmDuckTween = nil
	end
	local duration = if musicMuted then 0.12 elseif shouldDuck then DUCK_FADE_IN_SEC else DUCK_FADE_OUT_SEC
	local tw = TweenService:Create(
		bgmGroup,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Volume = targetVol }
	)
	bgmDuckTween = tw
	tw:Play()
end

local function beginDuck(tokenKey: string, autoReleaseSec: number?)
	duckReleaseSeq += 1
	local mySeq = duckReleaseSeq
	activeDuckKeys[tokenKey] = mySeq
	updateBgmDuckVolume()

	if autoReleaseSec and autoReleaseSec > 0 then
		task.delay(autoReleaseSec, function()
			if activeDuckKeys[tokenKey] == mySeq then
				activeDuckKeys[tokenKey] = nil
				updateBgmDuckVolume()
			end
		end)
	end
end

local function endDuck(tokenKey: string)
	if activeDuckKeys[tokenKey] ~= nil then
		activeDuckKeys[tokenKey] = nil
		updateBgmDuckVolume()
	end
end

local function pickTakeIndex(pool: RolePool): number
	local count = #pool.sounds
	if count <= 1 then
		return 1
	end
	-- Anti-repeat 3-take rotation: jangan pernah pilih indeks yang sama berturut-turut
	local choice = rng:NextInteger(1, count)
	if choice == pool.lastIndex then
		choice = (choice % count) + 1
		if count > 2 and rng:NextNumber() < 0.5 then
			choice = (choice % count) + 1
		end
	end
	pool.lastIndex = choice
	return choice
end

local function startSoftBgmLoop()
	local pool = rolePools.bgm_loket_chill
	if not pool or #pool.sounds == 0 or musicMuted then
		return
	end
	if pool.activeLoopedSound and pool.activeLoopedSound.IsPlaying then
		return
	end
	local idx = pickTakeIndex(pool)
	local snd = pool.sounds[idx]
	if snd then
		snd.Looped = true
		snd.Volume = math.clamp(pool.spec.volume, 0.05, 0.24)
		snd.TimePosition = 0
		snd:Play()
		pool.activeLoopedSound = snd
	end
end

local function stopBgmLoop()
	local pool = rolePools.bgm_loket_chill
	if not pool then
		return
	end
	for _, snd in ipairs(pool.sounds) do
		if snd.IsPlaying then
			snd:Stop()
		end
	end
	pool.activeLoopedSound = nil
end

function AudioController.init()
	if initialized then
		return
	end
	initialized = true

	-- 1. Bangun hirarki SoundGroup: Master -> BGM, SFX, UI
	local master = ensureSoundGroup(SoundService, "Master")
	master.Volume = 1.0
	masterGroup = master

	local bgm = ensureSoundGroup(master, "BGM")
	bgm.Volume = BGM_BASE_GROUP_VOLUME
	bgmGroup = bgm

	local sfx = ensureSoundGroup(master, "SFX")
	sfx.Volume = 1.0
	sfxGroup = sfx

	local ui = ensureSoundGroup(master, "UI")
	ui.Volume = 1.0
	uiGroup = ui

	-- 2. Folder suara 2D datar langsung di SoundService (tanpa panning kamera!)
	local existing = SoundService:FindFirstChild("PPOB_Audio")
	if existing and existing:IsA("Folder") then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "PPOB_Audio"
	folder.Parent = SoundService
	soundFolder = folder

	-- 3. Registrasi seluruh 14 role x 3 take terverifikasi dari SoundBank.luau
	for roleKey, spec in pairs(SoundBank) do
		local targetGrp = resolveTargetGroup(spec.group)
		local pool: RolePool = {
			spec = spec,
			sounds = {},
			lengths = {},
			lastIndex = 0,
			activeLoopedSound = nil,
		}

		local takes = spec.takes
		if typeof(takes) == "table" and #takes > 0 then
			for idx, take in ipairs(takes) do
				if typeof(take.id) == "string" and isPlayableId(take.id) then
					local snd = Instance.new("Sound")
					snd.Name = string.format("%s_t%d", roleKey, idx)
					snd.SoundId = take.id
					snd.Volume = math.clamp(spec.volume, 0, 1)
					snd.Looped = spec.looped == true
					snd.PlaybackSpeed = math.clamp(spec.pitch or 1.0, 0.5, 2.0)
					snd.SoundGroup = targetGrp
					snd.Parent = folder
					table.insert(pool.sounds, snd)
					table.insert(pool.lengths, tonumber(take.length) or spec.length or 1.0)
				end
			end
		elseif isPlayableId(spec.id) then
			local snd = Instance.new("Sound")
			snd.Name = roleKey .. "_t1"
			snd.SoundId = spec.id
			snd.Volume = math.clamp(spec.volume, 0, 1)
			snd.Looped = spec.looped == true
			snd.PlaybackSpeed = math.clamp(spec.pitch or 1.0, 0.5, 2.0)
			snd.SoundGroup = targetGrp
			snd.Parent = folder
			table.insert(pool.sounds, snd)
			table.insert(pool.lengths, spec.length or 1.0)
		end

		rolePools[roleKey] = pool
	end

	-- 4. Mulai loop lembut bgm_loket_chill
	startSoftBgmLoop()
end

function AudioController.applySettings(settings: { sfxMuted: boolean, musicMuted: boolean })
	sfxMuted = settings.sfxMuted == true
	musicMuted = settings.musicMuted == true

	if sfxGroup then
		sfxGroup.Volume = if sfxMuted then 0 else 1.0
	end
	if uiGroup then
		uiGroup.Volume = if sfxMuted then 0 else 1.0
	end

	if musicMuted then
		table.clear(activeDuckKeys)
		stopBgmLoop()
		updateBgmDuckVolume()
	else
		isBgmDucked = false
		if bgmGroup then
			bgmGroup.Volume = BGM_BASE_GROUP_VOLUME
		end
		startSoftBgmLoop()
	end
end

function AudioController.play(key: string)
	local roleKey = resolveRoleKey(key)
	local pool = rolePools[roleKey]
	if not pool or #pool.sounds == 0 then
		return
	end

	if roleKey == "bgm_loket_chill" or pool.spec.group == "Music" or pool.spec.group == "Ambience" then
		if not musicMuted then
			startSoftBgmLoop()
		end
		return
	end

	if sfxMuted then
		return
	end

	local shouldDuck = pool.spec.ducks == true or AUTO_DUCK_ROLES[roleKey] == true

	if pool.spec.looped then
		if pool.activeLoopedSound and pool.activeLoopedSound.IsPlaying then
			if shouldDuck then
				beginDuck("loop_" .. roleKey, 12.0)
			end
			return
		end
		local idx = pickTakeIndex(pool)
		local snd = pool.sounds[idx]
		if snd then
			snd.Looped = true
			snd.Volume = math.clamp(pool.spec.volume, 0, 1)
			snd.PlaybackSpeed = math.clamp(pool.spec.pitch or 1.0, 0.5, 2.0)
			snd.TimePosition = 0
			snd:Play()
			pool.activeLoopedSound = snd
			if shouldDuck then
				beginDuck("loop_" .. roleKey, 12.0)
			end
		end
		return
	end

	local idx = pickTakeIndex(pool)
	local snd = pool.sounds[idx]
	if not snd then
		return
	end

	local basePitch = pool.spec.pitch or 1.0
	local vary = pool.spec.vary or 0.0
	local jitter = if vary > 0 then rng:NextNumber(-vary, vary) else 0
	snd.Volume = math.clamp(pool.spec.volume, 0, 1)
	snd.PlaybackSpeed = math.clamp(basePitch * (1 + jitter), 0.75, 1.35)
	snd.TimePosition = 0
	snd:Play()

	if shouldDuck then
		local takeLen = pool.lengths[idx] or pool.spec.length or 1.0
		beginDuck("oneshot_" .. roleKey, math.clamp(takeLen, 0.45, 2.4))
	end
end

function AudioController.stop(key: string)
	local roleKey = resolveRoleKey(key)
	local pool = rolePools[roleKey]
	if not pool then
		return
	end

	for _, snd in ipairs(pool.sounds) do
		if snd.IsPlaying then
			snd:Stop()
		end
	end
	pool.activeLoopedSound = nil
	endDuck("loop_" .. roleKey)
end

function AudioController.isSfxMuted(): boolean
	return sfxMuted
end

function AudioController.isMusicMuted(): boolean
	return musicMuted
end

return AudioController
