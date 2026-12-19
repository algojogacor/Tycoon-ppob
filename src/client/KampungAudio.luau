--!strict
-- Ambience 2D. Muat per peran ketika dibutuhkan, maksimal lima AudioPlayer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local bank = require(ReplicatedStorage.Shared.Config.AmbienceBank)
local audio = require(script.Parent.AudioController)

local KampungAudio = {}
local rng = Random.new()
local previousHour: number? = nil
local folder = Instance.new("Folder")
local voiceDuckFader = Instance.new("AudioFader")
local output = Instance.new("AudioDeviceOutput")
local players: { [string]: AudioPlayer } = {}
local targets: { [string]: number } = {}
local indices: { [string]: number } = {}
local nextRooster, nextMotor = 0, 0
local adzanStartedAt: number? = nil
local adzanFading = false
local adzanFadeTween: Tween? = nil
local voiceDuckTween: Tween? = nil
local voiceDucked: boolean? = nil
local ADZAN_MAX_REAL_SEC = 26.0 -- ~13 menit game pada 2.0 dtk/menit (18:00-18:13 WIB)
local ADZAN_FADE_SEC = 2.5

local function connect(source: Instance, target: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = source
end

local function voice(name: string): AudioPlayer
	local existing = players[name]
	if existing then
		return existing
	end
	local p = Instance.new("AudioPlayer")
	p.Name = name
	p.Looping = bank[name].looped
	p.Volume = 0
	p.Parent = folder
	if name == "Adzan" then
		-- Hilangkan frekuensi tajam seperti terdengar dari ujung gang.
		local eq = Instance.new("AudioEqualizer")
		eq.HighGain = -9
		eq.LowGain = -4
		eq.Parent = p
		connect(p, eq)
		connect(eq, voiceDuckFader)
	else
		connect(p, voiceDuckFader)
	end
	players[name] = p
	return p
end

local function start(name: string, gain: number)
	local cue = bank[name]
	local p = voice(name)
	local index = (indices[name] or 0) % #cue.clips + 1
	indices[name] = index
	p.Asset = cue.clips[index].id
	p.Volume = cue.volume * gain
	p.TimePosition = 0
	p:Play()
end

local function loop(name: string, gain: number)
	local p = players[name]
	if gain > 0 and (not p or not p.IsPlaying) then
		start(name, 0)
		p = players[name]
	end
	if not p then
		return
	end
	local volume = bank[name].volume * gain
	if targets[name] ~= volume then
		targets[name] = volume
		TweenService:Create(p, TweenInfo.new(0.8), { Volume = volume }):Play()
		if gain == 0 then
			local player = p
			task.delay(0.85, function()
				if targets[name] == 0 then
					player:Stop()
				end
			end)
		end
	end
end

local function mute()
	if Players.LocalPlayer:GetAttribute("KampungAmbienceMuted") then
		if adzanFadeTween then
			adzanFadeTween:Cancel()
			adzanFadeTween = nil
		end
		for _, player in players do
			player:Stop()
		end
		adzanStartedAt = nil
		adzanFading = false
		table.clear(targets)
		audio.setPrayerActive(false)
	end
end

function KampungAudio.setVoiceDuck(ducked: boolean)
	if voiceDucked == ducked then
		return
	end
	voiceDucked = ducked
	if voiceDuckTween then
		voiceDuckTween:Cancel()
		voiceDuckTween = nil
	end
	local targetVol = if ducked then 0.42 else 1.0
	local dur = if ducked then 0.14 else 0.28
	local tw = TweenService:Create(voiceDuckFader, TweenInfo.new(dur), { Volume = targetVol })
	voiceDuckTween = tw
	tw:Play()
end

function KampungAudio.init()
	folder.Name = "SuasanaKampung"
	voiceDuckFader.Name = "VoiceDuckFader"
	if voiceDucked == nil then
		voiceDuckFader.Volume = 1
	end
	voiceDuckFader.Parent = folder
	output.Parent = folder
	connect(voiceDuckFader, output)
	folder.Parent = SoundService
	nextRooster = os.clock() + rng:NextNumber(3, 6)
	nextMotor = os.clock() + rng:NextNumber(15, 25)
	Players.LocalPlayer:GetAttributeChangedSignal("KampungAmbienceMuted"):Connect(mute)
end

function KampungAudio.step(hour: number, rain: number, sheltered: boolean)
	local last = previousHour
	previousHour = hour
	if Players.LocalPlayer:GetAttribute("KampungAmbienceMuted") then
		return
	end
	local now = os.clock()
	-- Satu adzan Magrib per siklus (~26 detik nyata / ~13 menit game pada 2.0 dtk/menit, dengan fade-out halus).
	if last and last < 18 and hour >= 18 and hour - last < 0.25 then
		if adzanFadeTween then
			adzanFadeTween:Cancel()
			adzanFadeTween = nil
		end
		start("Adzan", 1)
		adzanStartedAt = now
		adzanFading = false
	end
	local adzan = players.Adzan
	if adzan and adzanStartedAt then
		local elapsed = now - adzanStartedAt
		if elapsed >= ADZAN_MAX_REAL_SEC - ADZAN_FADE_SEC and not adzanFading then
			adzanFading = true
			local fadeRef = adzan
			if adzanFadeTween then
				adzanFadeTween:Cancel()
			end
			local tw = TweenService:Create(fadeRef, TweenInfo.new(ADZAN_FADE_SEC), { Volume = 0 })
			adzanFadeTween = tw
			tw:Play()
			task.delay(ADZAN_FADE_SEC + 0.05, function()
				if adzanFading then
					fadeRef:Stop()
					adzanStartedAt = nil
					adzanFading = false
				end
			end)
		elseif elapsed >= ADZAN_MAX_REAL_SEC + 0.5 then
			adzan:Stop()
			adzanStartedAt = nil
			adzanFading = false
		end
	end
	-- Saat melompat jauh keluar rentang Magrib, hentikan adzan agar tidak terbawa ke jam lain.
	if adzan and adzan.IsPlaying and (hour < 17.9 or hour >= 18.6) then
		adzan:Stop()
		adzanStartedAt = nil
		adzanFading = false
	end
	local calling = adzan ~= nil and adzan.IsPlaying and adzan.IsReady and not adzanFading
	audio.setPrayerActive(calling)
	local gain = if sheltered then 0.45 else 1
	local roosterGain = if sheltered then 0.60 else 1
	loop("Hujan", gain * math.round(rain * 10) / 10)
	local night = hour >= 18.25 or hour < 5.6
	loop("Jangkrik", if night then gain * (if calling then 0.25 elseif rain > 0 then 0.35 else 1) else 0)
	-- Bila baru memasuki jendela pagi dari malam/subuh, jadwalkan ayam berkokok segera.
	if last and (last < 5 or last >= 9.5) and hour >= 5 and hour < 9.5 then
		nextRooster = math.min(nextRooster, now + rng:NextNumber(2.5, 5.5))
	end
	if now >= nextRooster and hour >= 5.0 and hour < 9.5 and not calling then
		start("Ayam", roosterGain * rng:NextNumber(0.85, 1.0))
		nextRooster = now + rng:NextNumber(26, 48)
	elseif now >= nextMotor and hour >= 6 and hour < 22 and not calling then
		start("Motor", gain * rng:NextNumber(0.65, 1))
		nextMotor = now + rng:NextNumber(41, 78)
	end
end

return KampungAudio
