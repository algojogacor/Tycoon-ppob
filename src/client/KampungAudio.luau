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
local output = Instance.new("AudioDeviceOutput")
local players: { [string]: AudioPlayer } = {}
local targets: { [string]: number } = {}
local indices: { [string]: number } = {}
local nextRooster, nextMotor = 0, 0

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
		connect(eq, output)
	else
		connect(p, output)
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
		for _, player in players do
			player:Stop()
		end
		table.clear(targets)
		audio.setPrayerActive(false)
	end
end

function KampungAudio.init()
	folder.Name = "SuasanaKampung"
	output.Parent = folder
	folder.Parent = SoundService
	nextRooster = os.clock() + 4
	nextMotor = os.clock() + rng:NextNumber(15, 25)
	Players.LocalPlayer:GetAttributeChangedSignal("KampungAmbienceMuted"):Connect(mute)
end

function KampungAudio.step(hour: number, rain: number, sheltered: boolean)
	local last = previousHour
	previousHour = hour
	if Players.LocalPlayer:GetAttribute("KampungAmbienceMuted") then
		return
	end
	-- Satu adzan Magrib utuh per siklus. Tidak diulang bila masuk di tengah malam.
	if last and last < 18 and hour >= 18 and hour - last < 0.25 then
		start("Adzan", 1)
	end
	local adzan = players.Adzan
	local calling = adzan ~= nil and adzan.IsPlaying and adzan.IsReady
	audio.setPrayerActive(calling)
	local gain = if sheltered then 0.45 else 1
	loop("Hujan", gain * math.round(rain * 10) / 10)
	local night = hour >= 18.25 or hour < 5.6
	loop("Jangkrik", if night then gain * (if calling then 0.25 elseif rain > 0 then 0.35 else 1) else 0)
	local now = os.clock()
	if now >= nextRooster and hour >= 5 and hour < 10 and not calling then
		start("Ayam", gain * rng:NextNumber(0.8, 1))
		nextRooster = now + rng:NextNumber(36, 63)
	elseif now >= nextMotor and hour >= 6 and hour < 22 and not calling then
		start("Motor", gain * rng:NextNumber(0.65, 1))
		nextMotor = now + rng:NextNumber(41, 78)
	end
end

return KampungAudio
