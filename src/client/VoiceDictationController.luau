--!strict
-- VoiceDictationController.luau
-- Memutar dikte suara pelanggan asli Indonesia (id-ID / jv-ID) dari VoiceBank berbasis sprite-sheet.
-- Setiap pelanggan dipetakan deterministik ke salah satu dari banyak suara di kelompoknya
-- (bapak / mas / ibu / mbak) sehingga antar pelanggan terdengar berbeda dan alami.
-- Menggunakan TimePosition + Pause() presisi tinggi -> 0 jeda muat ulang antar angka & 0 bocor suara!

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local VoiceBank = require(ReplicatedStorage.Shared.Config.VoiceBank)
local ClientState = require(script.Parent.ClientState)
local KampungAudio = require(script.Parent.KampungAudio)

local VoiceDictationController = {}

local voiceGroup: SoundGroup? = nil
local sheetSounds: { [number]: Sound } = {}
local failedAssets: { [number]: boolean } = {}
local activeSound: Sound? = nil
local playbackToken = 0
local isSpeaking = false
local lastAutoDictatedCustomerId = ""

local BAPAK_TITLES = {
	"pak ", "bpk", "ustadz", "haji ", "om ", "koh ", "juragan", "bos ",
}
local BAPAK_NAMES = {
	"darto", "hendra", "hendrawan", "haryo", "somad", "maman", "kosim", "dadan", "surya",
	"budi", "joko", "agus", "hadi", "slamet", "supri", "bambang", "yanto",
}

local IBU_TITLES = {
	"bu ", "ibu ", "hajah", "tante ", "umi ", "mamih", "nenek", "mbah ", "yu ",
}
local IBU_NAMES = {
	"sari", "ratna", "tini", "ruqoyah", "enok", "yanti", "nining", "wati", "siti",
	"sumi", "arni", "endang", "aminah", "yati", "darmi", "parmi", "kartika",
}

local MBAK_TITLES = {
	"mbak ", "mba ", "neng ", "teh ", "mahasiswi",
}
local MBAK_NAMES = {
	"rani", "sinta", "dewi", "ayu", "putri", "nadia", "lia", "dina", "mila",
	"wulan", "intan", "fitri", "rina", "maya", "lestari", "nur", "indah", "ani", "ida", "nisa",
}

local MAS_TITLES = {
	"mas ", "bang ", "kang ", "abg", "ojol", "kurir", "oknum",
}
local MAS_NAMES = {
	"rafi", "bima", "joni", "sliwer", "modusan", "ngeles", "tipu", "pushrank", "streamer",
	"dimas", "bagas", "fajar", "gilang", "rizky", "andi", "rudi", "eko", "tomas", "dedi", "ivan", "kurnia",
	"dika", "raka", "ujang",
}

local ARCHETYPE_ORDER = { "bapak", "ibu", "mas", "mbak" }

local function buildTokenSet(lists: { { string } }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, list in ipairs(lists) do
		for _, raw in ipairs(list) do
			local tok = string.match(raw, "%a+")
			if tok then
				set[tok] = true
			end
		end
	end
	return set
end

local TITLE_SETS = {
	{ arch = "bapak", tokens = buildTokenSet({ BAPAK_TITLES }) },
	{ arch = "ibu", tokens = buildTokenSet({ IBU_TITLES }) },
	{ arch = "mbak", tokens = buildTokenSet({ MBAK_TITLES }) },
	{ arch = "mas", tokens = buildTokenSet({ MAS_TITLES }) },
}

local NAME_SETS = {
	{ arch = "bapak", tokens = buildTokenSet({ BAPAK_NAMES }) },
	{ arch = "ibu", tokens = buildTokenSet({ IBU_NAMES }) },
	{ arch = "mbak", tokens = buildTokenSet({ MBAK_NAMES }) },
	{ arch = "mas", tokens = buildTokenSet({ MAS_NAMES }) },
}

local function hashStr(s: string): number
	local h = 2166136261
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		local lo = (h % 65536) * 0x0193
		local hi = (math.floor(h / 65536) * 0x0193) % 65536
		local shift24 = (h % 256) * 16777216
		h = (lo + hi * 65536 + shift24) % 4294967296
	end
	return math.abs(math.floor(h))
end

local function ensureSoundGroup(): SoundGroup
	if voiceGroup and voiceGroup.Parent then
		return voiceGroup
	end
	local existing = SoundService:FindFirstChild("VoiceDictationGroup")
	if existing and existing:IsA("SoundGroup") then
		voiceGroup = existing
		return existing
	end
	local sg = Instance.new("SoundGroup")
	sg.Name = "VoiceDictationGroup"
	sg.Volume = 1.0
	sg.Parent = SoundService
	voiceGroup = sg
	return sg
end

local function isAssetKnownFailed(assetId: number): boolean
	if assetId <= 0 or failedAssets[assetId] then
		return true
	end
	local cached = sheetSounds[assetId]
	if cached and cached.IsLoaded then
		return false
	end
	local ok, status = pcall(function()
		return ContentProvider:GetAssetFetchStatus("rbxassetid://" .. tostring(assetId))
	end)
	if ok and status == Enum.AssetFetchStatus.Failure then
		failedAssets[assetId] = true
		return true
	end
	return false
end

local function getSheetSound(assetId: number): Sound
	local cached = sheetSounds[assetId]
	if cached and cached.Parent then
		return cached
	end
	local sg = ensureSoundGroup()
	local snd = Instance.new("Sound")
	snd.Name = "VoiceSheet_" .. tostring(assetId)
	snd.SoundId = "rbxassetid://" .. tostring(assetId)
	snd.Volume = 0.96
	snd.SoundGroup = sg
	snd.Parent = sg
	sheetSounds[assetId] = snd
	task.spawn(function()
		local ok = pcall(function()
			ContentProvider:PreloadAsync({ snd }, function(_contentId, status)
				if status == Enum.AssetFetchStatus.Failure then
					failedAssets[assetId] = true
				end
			end)
		end)
		if ok and not snd.IsLoaded then
			task.wait(0.05)
		end
		if not ok or not snd.IsLoaded then
			failedAssets[assetId] = true
		end
	end)
	return snd
end

local function ensureSheetLoaded(assetId: number, myToken: number?): Sound?
	if isAssetKnownFailed(assetId) then
		return nil
	end
	local snd = getSheetSound(assetId)
	if snd.IsLoaded then
		return snd
	end
	local ws = os.clock()
	while not snd.IsLoaded and (os.clock() - ws) < 3.0 do
		if myToken ~= nil and myToken ~= playbackToken then
			return nil
		end
		if isAssetKnownFailed(assetId) then
			return nil
		end
		task.wait(0.03)
	end
	if myToken ~= nil and myToken ~= playbackToken then
		return nil
	end
	if not snd.IsLoaded then
		failedAssets[assetId] = true
		return nil
	end
	return snd
end

local function isAudioMuted(): boolean
	local st = ClientState.getState()
	if st and st.settings and st.settings.sfxMuted == true then
		return true
	end
	return Players.LocalPlayer:GetAttribute("VoiceDictationMuted") == true
end

function VoiceDictationController.getVoiceCount(): number
	local n = 0
	for _, v in pairs(VoiceBank.Voices :: any) do
		if typeof(v) == "table" and (tonumber(v.sheetAssetId) or 0) > 0 then
			n += 1
		end
	end
	return n
end

function VoiceDictationController.isVoiceAvailable(): boolean
	if isAudioMuted() then
		return false
	end
	return VoiceDictationController.getVoiceCount() > 0
end

function VoiceDictationController.pickArchetype(customerName: string): string
	local low = string.lower(customerName or "")
	local words: { string } = {}
	for w in string.gmatch(low, "%a+") do
		table.insert(words, w)
	end
	for _, group in ipairs(TITLE_SETS) do
		for _, w in ipairs(words) do
			if group.tokens[w] then
				return group.arch
			end
		end
	end
	for _, group in ipairs(NAME_SETS) do
		for _, w in ipairs(words) do
			if group.tokens[w] then
				return group.arch
			end
		end
	end
	return ARCHETYPE_ORDER[(hashStr(low) % #ARCHETYPE_ORDER) + 1]
end

-- Pilih suara spesifik dalam kelompok (bapak/ibu/mas/mbak) berdasarkan ID pelanggan agar tiap warga berbeda suara.
function VoiceDictationController.pickVoiceKey(customerId: string, customerName: string): string?
	local arch = VoiceDictationController.pickArchetype(customerName)
	local groups = VoiceBank.Groups :: any
	local voices = VoiceBank.Voices :: any
	local function validKeys(list: { string }?): { string }
		local out: { string } = {}
		if typeof(list) == "table" then
			for _, k in ipairs(list) do
				local entry = voices[k]
				local aid = if typeof(entry) == "table" then (tonumber(entry.sheetAssetId) or 0) else 0
				if aid > 0 and not isAssetKnownFailed(aid) then
					table.insert(out, k)
				end
			end
		end
		return out
	end

	local pool = validKeys(groups[arch])
	if #pool == 0 then
		-- Fallback sesama gender terlebih dulu
		local fbArch = if arch == "ibu" then "mbak" elseif arch == "mbak" then "ibu" elseif arch == "bapak" then "mas" else "bapak"
		pool = validKeys(groups[fbArch])
	end
	if #pool == 0 then
		for _, a in ipairs(ARCHETYPE_ORDER) do
			for _, k in ipairs(validKeys(groups[a])) do
				table.insert(pool, k)
			end
		end
	end
	if #pool == 0 then
		return nil
	end
	local seedKey = if customerId ~= "" then customerId else customerName
	return pool[(hashStr(seedKey) % #pool) + 1]
end

function VoiceDictationController.splitDigitGroups(rawDigits: string): { string }
	local clean = string.gsub(rawDigits or "", "%D", "")
	local len = #clean
	if len == 0 then
		return {}
	end
	local groups: { string } = {}
	local idx = 1
	while idx <= len do
		local rem = len - idx + 1
		local take = if rem == 3 then 3 elseif rem < 4 then rem else 4
		table.insert(groups, string.sub(clean, idx, idx + take - 1))
		idx += take
	end
	return groups
end

local function setAmbienceDuck(ducked: boolean)
	KampungAudio.setVoiceDuck(ducked)
end

local function playSheetClip(snd: Sound, startSec: number, durSec: number, myToken: number, rate: number): boolean
	if myToken ~= playbackToken or isAudioMuted() then
		return false
	end
	if not snd.IsLoaded then
		local ws = os.clock()
		while not snd.IsLoaded and (os.clock() - ws) < 3.0 do
			if myToken ~= playbackToken or isAudioMuted() then
				return false
			end
			task.wait(0.03)
		end
	end
	if myToken ~= playbackToken or not snd.IsLoaded or isAudioMuted() then
		return false
	end

	local endPos = startSec + durSec
	local maxWall = math.clamp((durSec / math.max(0.6, rate)) + 0.14, 0.18, 5.5)
	snd.PlaybackSpeed = rate
	snd.TimePosition = math.max(0, startSec)
	activeSound = snd
	local ok = pcall(function()
		snd:Play()
	end)
	if not ok then
		return false
	end

	local startedAt = os.clock()
	while myToken == playbackToken and not isAudioMuted() do
		if snd.TimePosition >= endPos - 0.01 then
			break
		end
		if (os.clock() - startedAt) >= maxWall then
			break
		end
		task.wait(0.015)
	end
	if myToken == playbackToken then
		pcall(function()
			snd:Pause()
		end)
		if activeSound == snd then
			activeSound = nil
		end
	end
	return myToken == playbackToken and not isAudioMuted()
end

function VoiceDictationController.stop()
	playbackToken += 1
	if activeSound then
		pcall(function()
			activeSound:Pause()
		end)
		activeSound = nil
	end
	if isSpeaking then
		isSpeaking = false
		setAmbienceDuck(false)
	end
end

function VoiceDictationController.resetAutoDictation()
	lastAutoDictatedCustomerId = ""
end

function VoiceDictationController.isSpeaking(): boolean
	return isSpeaking
end

local function hasAllDigitClips(clips: any, digitsOnly: string): boolean
	if typeof(clips) ~= "table" then
		return false
	end
	for i = 1, #digitsOnly do
		local d = string.sub(digitsOnly, i, i)
		if not clips[d] then
			return false
		end
	end
	return true
end

function VoiceDictationController.preloadVoiceForCustomer(customerId: string, customerName: string)
	local vk = VoiceDictationController.pickVoiceKey(customerId, customerName)
	if not vk then
		return
	end
	local pack = (VoiceBank.Voices :: any)[vk]
	local aid = if pack then (tonumber(pack.sheetAssetId) or 0) else 0
	if aid <= 0 then
		return
	end
	local snd = getSheetSound(aid)
	-- Jika sheet terpilih gagal dimuat (mis. ditolak moderasi), segera siapkan fallback dari kelompok yang sama.
	task.spawn(function()
		if not ensureSheetLoaded(aid, nil) then
			local fbVk = VoiceDictationController.pickVoiceKey(customerId, customerName)
			if fbVk and fbVk ~= vk then
				local fbPack = (VoiceBank.Voices :: any)[fbVk]
				local fbAid = if fbPack then (tonumber(fbPack.sheetAssetId) or 0) else 0
				if fbAid > 0 then
					getSheetSound(fbAid)
				end
			end
		elseif snd and not snd.IsLoaded then
			failedAssets[aid] = true
		end
	end)
end

function VoiceDictationController.playDictation(
	customerId: string,
	customerName: string,
	rawIdpel: string,
	isRepeat: boolean
): boolean
	if not isRepeat and customerId ~= "" and customerId == lastAutoDictatedCustomerId then
		return false
	end
	local digitsOnly = string.gsub(rawIdpel or "", "%D", "")
	if digitsOnly == "" or isAudioMuted() then
		return false
	end

	local vk = VoiceDictationController.pickVoiceKey(customerId, customerName)
	if not vk then
		return false
	end
	local pack = (VoiceBank.Voices :: any)[vk]
	if not pack or (tonumber(pack.sheetAssetId) or 0) <= 0 then
		return false
	end
	local clips = pack.clips
	if not hasAllDigitClips(clips, digitsOnly) then
		return false
	end

	if not isRepeat then
		lastAutoDictatedCustomerId = customerId
	end

	VoiceDictationController.stop()
	local myToken = playbackToken
	local seed = hashStr(if customerId ~= "" then customerId else customerName)
	if isRepeat then
		seed += math.floor(os.clock() * 10)
	end

	local introSlots = if isRepeat then { "repeat_1", "repeat_2" } else { "intro_1", "intro_2", "intro_3" }
	local introSlot = introSlots[(seed % #introSlots) + 1]
	local groups = VoiceDictationController.splitDigitGroups(digitsOnly)
	local rate = if isRepeat then 0.94 else 1.0

	isSpeaking = true
	setAmbienceDuck(true)

	task.spawn(function()
		local activeVk: string? = vk
		local activePack = pack
		local activeClips = clips
		local activeSnd: Sound? = nil

		for _attempt = 1, 4 do
			if myToken ~= playbackToken or isAudioMuted() or not activeVk or not activePack then
				break
			end
			local aid = tonumber(activePack.sheetAssetId) or 0
			local loaded = ensureSheetLoaded(aid, myToken)
			if loaded then
				activeSnd = loaded
				break
			end
			if myToken ~= playbackToken or isAudioMuted() then
				break
			end
			failedAssets[aid] = true
			local nextVk = VoiceDictationController.pickVoiceKey(customerId, customerName)
			if not nextVk or nextVk == activeVk then
				break
			end
			local nextPack = (VoiceBank.Voices :: any)[nextVk]
			if not nextPack or not hasAllDigitClips(nextPack.clips, digitsOnly) then
				break
			end
			activeVk = nextVk
			activePack = nextPack
			activeClips = nextPack.clips
		end

		if not activeSnd or myToken ~= playbackToken or isAudioMuted() then
			if myToken == playbackToken then
				isSpeaking = false
				setAmbienceDuck(false)
			end
			return
		end

		local introClip = activeClips[introSlot]
		if introClip then
			if not playSheetClip(activeSnd, introClip.s, introClip.d, myToken, 1.0) then
				if myToken == playbackToken then
					isSpeaking = false
					setAmbienceDuck(false)
				end
				return
			end
			task.wait(0.22)
		end

		for gIdx, grp in ipairs(groups) do
			if myToken ~= playbackToken then
				return
			end
			for cIdx = 1, #grp do
				if myToken ~= playbackToken then
					return
				end
				local d = string.sub(grp, cIdx, cIdx)
				local dc = activeClips[d]
				if dc then
					if not playSheetClip(activeSnd, dc.s, dc.d, myToken, rate) then
						if myToken == playbackToken then
							isSpeaking = false
							setAmbienceDuck(false)
						end
						return
					end
					if cIdx < #grp then
						task.wait(if isRepeat then 0.08 else 0.04)
					end
				end
			end
			if gIdx < #groups then
				task.wait(if isRepeat then 0.46 else 0.34)
			end
		end

		if myToken == playbackToken then
			isSpeaking = false
			setAmbienceDuck(false)
		end
	end)

	return true
end

function VoiceDictationController.playShortCue(customerId: string, customerName: string, kind: "greet" | "thanks")
	if isSpeaking or isAudioMuted() then
		return
	end
	local vk = VoiceDictationController.pickVoiceKey(customerId, customerName)
	if not vk then
		return
	end
	local pack = (VoiceBank.Voices :: any)[vk]
	if not pack or (tonumber(pack.sheetAssetId) or 0) <= 0 then
		return
	end
	local slotPrefix = if kind == "greet" then "greet_" else "thanks_"
	local slot = slotPrefix .. tostring((hashStr(customerId .. tostring(math.floor(os.clock()))) % 2) + 1)
	local clip = pack.clips[slot]
	if not clip then
		return
	end
	local myToken = playbackToken
	task.spawn(function()
		local aid = tonumber(pack.sheetAssetId) or 0
		local activeSnd = ensureSheetLoaded(aid, myToken)
		local activeClip = clip
		if not activeSnd and myToken == playbackToken and not isAudioMuted() then
			failedAssets[aid] = true
			local fbVk = VoiceDictationController.pickVoiceKey(customerId, customerName)
			if fbVk and fbVk ~= vk then
				local fbPack = (VoiceBank.Voices :: any)[fbVk]
				if fbPack and (tonumber(fbPack.sheetAssetId) or 0) > 0 and fbPack.clips and fbPack.clips[slot] then
					activeSnd = ensureSheetLoaded(tonumber(fbPack.sheetAssetId) :: number, myToken)
					activeClip = fbPack.clips[slot]
				end
			end
		end
		if activeSnd and activeClip and myToken == playbackToken and not isAudioMuted() then
			playSheetClip(activeSnd, activeClip.s, activeClip.d, myToken, 1.0)
		end
	end)
end

return VoiceDictationController
