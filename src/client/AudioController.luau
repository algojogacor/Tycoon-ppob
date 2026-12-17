--!strict
-- AudioController.luau
-- Pengelola SFX & BGM terpusat sesuai docs/06_UI_UX_AND_AUDIO.md.
-- Placeholder "rbxassetid://0" dilewati dengan aman agar 0 warning/error di Output Studio
-- sampai aset audio kustom diunggah Arya.

local SoundService = game:GetService("SoundService")

local AudioController = {}

-- Isi dengan rbxassetid://<ID> aset suara bebas hak cipta yang dipilih di Creator Store
local SOUND_IDS: { [string]: { id: string, volume: number, looped: boolean? } } = {
	sfx_ui_click = { id = "rbxassetid://0", volume = 0.45 },
	sfx_numpad_beep = { id = "rbxassetid://0", volume = 0.4 },
	sfx_pc_ding = { id = "rbxassetid://0", volume = 0.5 },
	sfx_cash_drawer = { id = "rbxassetid://0", volume = 0.55 },
	sfx_dotmatrix_print = { id = "rbxassetid://0", volume = 0.5, looped = true },
	sfx_paper_tear = { id = "rbxassetid://0", volume = 0.5 },
	sfx_coin_reward = { id = "rbxassetid://0", volume = 0.6 },
	sfx_upgrade_buy = { id = "rbxassetid://0", volume = 0.6 },
	sfx_customer_angry = { id = "rbxassetid://0", volume = 0.45 },
	bgm_loket_chill = { id = "rbxassetid://0", volume = 0.22, looped = true },
}

local sfxMuted = false
local musicMuted = false
local soundFolder: Folder? = nil
local soundInstances: { [string]: Sound } = {}

local function isPlayableId(assetId: string): boolean
	return assetId ~= "" and assetId ~= "rbxassetid://0"
end

function AudioController.init()
	local existing = SoundService:FindFirstChild("PPOB_Audio")
	if existing and existing:IsA("Folder") then
		soundFolder = existing
	else
		local folder = Instance.new("Folder")
		folder.Name = "PPOB_Audio"
		folder.Parent = SoundService
		soundFolder = folder
	end

	for key, cfg in pairs(SOUND_IDS) do
		if isPlayableId(cfg.id) then
			local snd = Instance.new("Sound")
			snd.Name = key
			snd.SoundId = cfg.id
			snd.Volume = cfg.volume
			snd.Looped = cfg.looped == true
			snd.Parent = soundFolder
			soundInstances[key] = snd
		end
	end
end

function AudioController.applySettings(settings: { sfxMuted: boolean, musicMuted: boolean })
	sfxMuted = settings.sfxMuted == true
	musicMuted = settings.musicMuted == true

	local bgm = soundInstances.bgm_loket_chill
	if bgm then
		if musicMuted then
			bgm:Stop()
		elseif not bgm.IsPlaying then
			bgm:Play()
		end
	end
end

function AudioController.play(key: string)
	if sfxMuted then
		return
	end
	local snd = soundInstances[key]
	if not snd then
		return
	end
	if snd.Looped then
		if not snd.IsPlaying then
			snd:Play()
		end
	else
		snd.TimePosition = 0
		snd:Play()
	end
end

function AudioController.stop(key: string)
	local snd = soundInstances[key]
	if snd and snd.IsPlaying then
		snd:Stop()
	end
end

return AudioController
