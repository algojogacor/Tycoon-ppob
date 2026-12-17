-- tools/stage0_polish/04_audio_probe.luau
-- Stage 0 Audio Proof Gate (roblox-sfx):
-- Loads all 98 Creator Store audio candidates from tools/stage0_sfx_candidates.json into SoundService (Volume = 0),
-- waits up to 4.0s for IsLoaded == true, measures real Sound.TimeLength against each role's duration band,
-- ALWAYS cleans up temporary SoundService.Stage0_SFXProbe before returning, and outputs structured proof lines.

local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local SoundService = game:GetService("SoundService")

local ROLE_BANDS = {
	sfx_ui_click        = { minLen = 0.05, maxLen = 0.8,   takes = 3, volume = 0.45, looped = false, group = "UI" },
	sfx_numpad_beep     = { minLen = 0.05, maxLen = 0.8,   takes = 3, volume = 0.40, looped = false, group = "UI" },
	sfx_pc_ding         = { minLen = 0.15, maxLen = 2.0,   takes = 3, volume = 0.50, looped = false, group = "SFX" },
	sfx_pc_lag          = { minLen = 0.15, maxLen = 2.5,   takes = 3, volume = 0.45, looped = false, group = "SFX" },
	sfx_qris_beep       = { minLen = 0.08, maxLen = 1.5,   takes = 3, volume = 0.50, looped = false, group = "SFX" },
	sfx_cash_drawer     = { minLen = 0.20, maxLen = 2.5,   takes = 3, volume = 0.55, looped = false, group = "SFX" },
	sfx_dotmatrix_print = { minLen = 0.60, maxLen = 6.5,   takes = 3, volume = 0.48, looped = true,  group = "SFX" },
	sfx_paper_tear      = { minLen = 0.15, maxLen = 2.5,   takes = 3, volume = 0.50, looped = false, group = "SFX" },
	sfx_printer_jam     = { minLen = 0.15, maxLen = 2.5,   takes = 3, volume = 0.50, looped = false, group = "SFX" },
	sfx_coin_reward     = { minLen = 0.20, maxLen = 2.8,   takes = 3, volume = 0.58, looped = false, group = "SFX" },
	sfx_upgrade_buy     = { minLen = 0.30, maxLen = 4.0,   takes = 3, volume = 0.58, looped = false, group = "SFX" },
	sfx_vip_spawn       = { minLen = 0.30, maxLen = 4.0,   takes = 3, volume = 0.55, looped = false, group = "SFX" },
	sfx_customer_angry  = { minLen = 0.20, maxLen = 2.8,   takes = 3, volume = 0.45, looped = false, group = "SFX" },
	bgm_loket_chill     = { minLen = 15.0, maxLen = 360.0, takes = 1, volume = 0.22, looped = true,  group = "Music" },
}

local ROLE_ORDER = {
	"sfx_ui_click",
	"sfx_numpad_beep",
	"sfx_pc_ding",
	"sfx_pc_lag",
	"sfx_qris_beep",
	"sfx_cash_drawer",
	"sfx_dotmatrix_print",
	"sfx_paper_tear",
	"sfx_printer_jam",
	"sfx_coin_reward",
	"sfx_upgrade_buy",
	"sfx_vip_spawn",
	"sfx_customer_angry",
	"bgm_loket_chill",
}

local CANDIDATES = {
	sfx_ui_click = {
		{ id = "15675032796", name = "Roblox_UI_Small_Click", creator = "Roblox" },
		{ id = "15675059323", name = "Roblox_UI_Bright_Click", creator = "Roblox" },
		{ id = "12221967", name = "button.wav", creator = "Roblox" },
		{ id = "9119717523", name = "Switch Click On Or Off Toggle Button 2 (SFX)", creator = "ProSoundEffects" },
		{ id = "9119717529", name = "Switch Click On Or Off Toggle Button 1 (SFX)", creator = "ProSoundEffects" },
		{ id = "9120232137", name = "Trackball Mouse Clicking 5 (SFX)", creator = "ProSoundEffects" },
		{ id = "9120232166", name = "Trackball Mouse Clicking 6 (SFX)", creator = "ProSoundEffects" },
	},
	sfx_numpad_beep = {
		{ id = "9113745088", name = "Cell Phone Button Presses 10 (SFX)", creator = "ProSoundEffects" },
		{ id = "9113745097", name = "Cell Phone Button Presses 11 (SFX)", creator = "ProSoundEffects" },
		{ id = "9113745498", name = "Cell Phone Button Presses 18 (SFX)", creator = "ProSoundEffects" },
		{ id = "9119141141", name = "Single Tone Single High Pitch Beep Tones 9 (SFX)", creator = "ProSoundEffects" },
		{ id = "9119143270", name = "Single Tone Single High Pitch Beep Tones 11 (SFX)", creator = "ProSoundEffects" },
		{ id = "9119145426", name = "Single Tone Single High Pitch Beep Tones 12 (SFX)", creator = "ProSoundEffects" },
		{ id = "9125462420", name = "Cordless Phone Single Beeps Various Versions (SFX)", creator = "ProSoundEffects" },
	},
	sfx_pc_ding = {
		{ id = "9126073001", name = "Synth Sparkle Tone High Pitch Bell Tone Ding (SFX)", creator = "ProSoundEffects" },
		{ id = "9126073026", name = "Synth Sparkle Tone High Pitch Bell Tone Ding (SFX)", creator = "ProSoundEffects" },
		{ id = "9119802003", name = "Synth Chime Single Synth Tone 1 (SFX)", creator = "ProSoundEffects" },
		{ id = "9119802009", name = "Synth Chime Single Synth Tone 3 (SFX)", creator = "ProSoundEffects" },
		{ id = "9116163056", name = "Key Dings Metal Clinking 2 (SFX)", creator = "ProSoundEffects" },
		{ id = "9116163687", name = "Key Dings Metal Clinking 11 (SFX)", creator = "ProSoundEffects" },
		{ id = "9116165081", name = "Key Dings Taps 1 (SFX)", creator = "ProSoundEffects" },
	},
	sfx_pc_lag = {
		{ id = "9120424270", name = "Video Static Distortion Short Bursts Rizzy 3 (SFX)", creator = "ProSoundEffects" },
		{ id = "9120425434", name = "Video Static Distortion Short Bursts Rizzy 3 (SFX)", creator = "ProSoundEffects" },
		{ id = "9119901727", name = "Synth Zap High Pitch Video Breakup Glitch 1 (SFX)", creator = "ProSoundEffects" },
		{ id = "9119901748", name = "Synth Zap High Pitch Video Breakup Glitch 2 (SFX)", creator = "ProSoundEffects" },
		{ id = "9113085623", name = "Alarm Buzzer 2 (SFX)", creator = "ProSoundEffects" },
		{ id = "9113085665", name = "Alarm Buzzer 3 (SFX)", creator = "ProSoundEffects" },
		{ id = "9125998943", name = "Static Bursts Of Interference Many Variation (SFX)", creator = "ProSoundEffects" },
	},
	sfx_qris_beep = {
		{ id = "9118776841", name = "Scanner Beeps 1 (SFX)", creator = "ProSoundEffects" },
		{ id = "9118776981", name = "Scanner Beeps 2 (SFX)", creator = "ProSoundEffects" },
		{ id = "9125462433", name = "Cordless Phone Single Beeps Various Versions (SFX)", creator = "ProSoundEffects" },
		{ id = "9125462636", name = "Cordless Phone Single Beeps Various Versions (SFX)", creator = "ProSoundEffects" },
		{ id = "9113399769", name = "Beeps Simple Multiple Variations 2 (SFX)", creator = "ProSoundEffects" },
		{ id = "9113399918", name = "Beeps Simple Multiple Variations 4 (SFX)", creator = "ProSoundEffects" },
		{ id = "131123772063005", name = "Scanner beep", creator = "artlurg431" },
	},
	sfx_cash_drawer = {
		{ id = "9113728625", name = "Cash Register 1 (SFX)", creator = "ProSoundEffects" },
		{ id = "9113728756", name = "Cash Register 5 (SFX)", creator = "ProSoundEffects" },
		{ id = "9113728042", name = "Cash Register 1 (SFX)", creator = "ProSoundEffects" },
		{ id = "9113728049", name = "Cash Register 2 (SFX)", creator = "ProSoundEffects" },
		{ id = "134208887292061", name = "cash-register-kaching-376867", creator = "404cynx" },
		{ id = "1319346243", name = "Money,Coins,Drop In Cash Register", creator = "codes4breakfast" },
		{ id = "76613154906980", name = "cash-register-sound-fx", creator = "MadeInMood" },
	},
	sfx_dotmatrix_print = {
		{ id = "9118130219", name = "Register Receipt Printout 1 (SFX)", creator = "ProSoundEffects" },
		{ id = "9118130272", name = "Register Receipt Printout 2 (SFX)", creator = "ProSoundEffects" },
		{ id = "9118130651", name = "Register Receipt Printout 5 (SFX)", creator = "ProSoundEffects" },
		{ id = "9125699350", name = "Motor Sounds Computer Printer Whirring Burst (SFX)", creator = "ProSoundEffects" },
		{ id = "9125699374", name = "Motor Sounds Computer Printer Whirring Burst (SFX)", creator = "ProSoundEffects" },
		{ id = "9125699408", name = "Motor Sounds Computer Printer Whirring Burst (SFX)", creator = "ProSoundEffects" },
		{ id = "9113881750", name = "Computer Printers 4 (SFX)", creator = "ProSoundEffects" },
	},
	sfx_paper_tear = {
		{ id = "9125724621", name = "Paper Tear Fast Harsh Rip Rustling Movement (SFX)", creator = "ProSoundEffects" },
		{ id = "9119953256", name = "Tear Plain Paper Towel Extreme Cu 1 (SFX)", creator = "ProSoundEffects" },
		{ id = "9119956021", name = "Tear Plain Paper Towel Extreme Cu 4 (SFX)", creator = "ProSoundEffects" },
		{ id = "9125724895", name = "Paper Tear Fast Harsh Rip Rustling Movement (SFX)", creator = "ProSoundEffects" },
		{ id = "9117203060", name = "Paper Bag Rips 7 (SFX)", creator = "ProSoundEffects" },
		{ id = "9117203321", name = "Paper Bag Rips 10 (SFX)", creator = "ProSoundEffects" },
		{ id = "9117233449", name = "Paper Tear Tear Heavy Paper Bag Rustle 4 (SFX)", creator = "ProSoundEffects" },
	},
	sfx_printer_jam = {
		{ id = "9116785204", name = "Metal Ratchet Small Ratchet Clicks 13 (SFX)", creator = "ProSoundEffects" },
		{ id = "9118046636", name = "Ratchet Wrench Gear Winding 5 (SFX)", creator = "ProSoundEffects" },
		{ id = "9118922380", name = "Servo Motor 6 (SFX)", creator = "ProSoundEffects" },
		{ id = "9118939571", name = "Servo Motor 12 (SFX)", creator = "ProSoundEffects" },
		{ id = "9125626478", name = "Lever Mechanism Crank Clicks Big Metal Clunk (SFX)", creator = "ProSoundEffects" },
		{ id = "9125788628", name = "Pump Cycle Machine Mechanical Clunks Air Bur (SFX)", creator = "ProSoundEffects" },
		{ id = "9125788977", name = "Pump Cycle Machine Mechanical Clunks Air Bur (SFX)", creator = "ProSoundEffects" },
	},
	sfx_coin_reward = {
		{ id = "9113849445", name = "Coins Or Keys Jingle 5 (SFX)", creator = "ProSoundEffects" },
		{ id = "9113849492", name = "Coins Or Keys Jingle 6 (SFX)", creator = "ProSoundEffects" },
		{ id = "127645268874265", name = "CoinTransfer_01", creator = "Roblox" },
		{ id = "9113849011", name = "Coins Drop Wood Table Hits Brass Gear 6 (SFX)", creator = "ProSoundEffects" },
		{ id = "9125444505", name = "Coins Drop 3 Inch Medallions Metal Hits To W (SFX)", creator = "ProSoundEffects" },
		{ id = "9125445376", name = "Coins Drop 3 Inch Medallions Metal Hits To W (SFX)", creator = "ProSoundEffects" },
		{ id = "9113849579", name = "Coin Throws 1 (SFX)", creator = "ProSoundEffects" },
	},
	sfx_upgrade_buy = {
		{ id = "1844692556", name = "Game Show", creator = "APMOfficial" },
		{ id = "1841209857", name = "Simple Chimes", creator = "APMOfficial" },
		{ id = "1844584757", name = "Skyline March", creator = "APMOfficial" },
		{ id = "341542294", name = "Level Up", creator = "D4rkly" },
		{ id = "860861713", name = "Level up :o", creator = "Vedden" },
		{ id = "2686079706", name = "level up sound effect", creator = "DreamHac" },
		{ id = "3120909354", name = "Level_up", creator = "thienbao2109" },
	},
	sfx_vip_spawn = {
		{ id = "1840084286", name = "Musical Doorbell (d)", creator = "APMOfficial" },
		{ id = "9119642861", name = "Store Entry Bell 4 (SFX)", creator = "ProSoundEffects" },
		{ id = "9114058992", name = "Desk Bell Rings 7 (SFX)", creator = "ProSoundEffects" },
		{ id = "9114058995", name = "Desk Bell Rings 8 (SFX)", creator = "ProSoundEffects" },
		{ id = "1414945022", name = "Doorbell Chime", creator = "SeeMoreHearts" },
		{ id = "78902850802682", name = "Shop_Bell", creator = "GunNasir" },
		{ id = "86467752044088", name = "Shop open bell", creator = "Shayrma725" },
	},
	sfx_customer_angry = {
		{ id = "9114130739", name = "Door Buzzer 2 (SFX)", creator = "ProSoundEffects" },
		{ id = "72577143736585", name = "Buzzer WRONG", creator = "killerguest7964" },
		{ id = "79770034253121", name = "Buzzer Wrong Answer - Sound Effect (HD)", creator = "Manti10134" },
		{ id = "85047859986879", name = "Wrong Buzzer Sound Effect", creator = "The Xiaowei Clan" },
		{ id = "87193628501201", name = "sad_trombone_slump_02", creator = "temasbo2008f" },
		{ id = "94135799095134", name = "wrong-answer-buzzer", creator = "BogdanMLG123" },
		{ id = "107812976320308", name = "neg-wrongbuzzer", creator = "DanteMaks" },
	},
	bgm_loket_chill = {
		{ id = "1842613783", name = "Castaway - Underscore", creator = "APMOfficial" },
		{ id = "90139276217402", name = "Coffee and Strings Acoustic Folk Instrumental", creator = "DistrokidOfficial" },
		{ id = "135637544251129", name = "Late Morning Indie Folk Guitar Instrumental", creator = "DistrokidOfficial" },
		{ id = "139568344220252", name = "Slow Mornings Folk Guitar Instrumental", creator = "DistrokidOfficial" },
		{ id = "9046862941", name = "Sunset Chill (Bed Version)", creator = "APMOfficial" },
		{ id = "9046862672", name = "Birdland (Bed Version)", creator = "APMOfficial" },
		{ id = "9046863235", name = "Mellow Mind (Bed Version)", creator = "APMOfficial" },
	},
}

-- Clean any stale probe folder first
local stale = SoundService:FindFirstChild("Stage0_SFXProbe")
if stale then stale:Destroy() end

local probeFolder = Instance.new("Folder")
probeFolder.Name = "Stage0_SFXProbe"
probeFolder.Parent = SoundService

local entries = {}
local soundList = {}
for _, role in ipairs(ROLE_ORDER) do
	for idx, c in ipairs(CANDIDATES[role]) do
		local s = Instance.new("Sound")
		s.Name = role .. "_" .. idx
		s.SoundId = "rbxassetid://" .. c.id
		s.Volume = 0
		s.Parent = probeFolder
		table.insert(soundList, s)
		table.insert(entries, { role = role, cand = c, sound = s })
	end
end

-- Kick off non-blocking PreloadAsync per role so a single dead asset can NEVER hang >4.0s!
local t0 = os.clock()
for _, role in ipairs(ROLE_ORDER) do
	local roleSounds = {}
	for _, e in ipairs(entries) do
		if e.role == role then
			table.insert(roleSounds, e.sound)
		end
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(roleSounds)
		end)
	end)
end

while os.clock() - t0 < 4.0 do
	local allLoaded = true
	for _, e in ipairs(entries) do
		if not e.sound.IsLoaded or e.sound.TimeLength <= 0 then
			allLoaded = false
			break
		end
	end
	if allLoaded then
		break
	end
	task.wait(0.25)
end

-- Gather measurements BEFORE destroying probeFolder
local reportByRole = {}
local summaryLines = {}
local filledRoles = 0

for _, role in ipairs(ROLE_ORDER) do
	local band = ROLE_BANDS[role]
	local passed = {}
	local details = {}
	for _, e in ipairs(entries) do
		if e.role == role then
			local loaded = e.sound.IsLoaded
			local len = e.sound.TimeLength
			local ok = loaded and (len > 0.05) and (len >= band.minLen) and (len <= band.maxLen)
			table.insert(details, {
				id = e.cand.id,
				name = e.cand.name,
				creator = e.cand.creator,
				loaded = loaded,
				len = math.floor(len * 1000 + 0.5) / 1000,
				ok = ok,
			})
			if ok then
				table.insert(passed, {
					id = e.cand.id,
					name = e.cand.name,
					creator = e.cand.creator,
					len = math.floor(len * 1000 + 0.5) / 1000,
				})
			end
		end
	end
	if #passed > 0 then
		filledRoles += 1
	end
	reportByRole[role] = {
		passedCount = #passed,
		picks = {},
		all = details,
	}
	local pickStrs = {}
	for i = 1, math.min(band.takes, #passed) do
		table.insert(reportByRole[role].picks, passed[i])
		table.insert(pickStrs, string.format("%s(%.2fs,%s)", passed[i].id, passed[i].len, passed[i].creator))
	end
	table.insert(summaryLines, string.format("%-20s | pass=%d/7 | picks=[%s]", role, #passed, table.concat(pickStrs, ", ")))
end

-- ALWAYS destroy all temporary probe instances cleanly!
pcall(function()
	probeFolder:Destroy()
end)

local probeRemains = SoundService:FindFirstChild("Stage0_SFXProbe") ~= nil
return string.format(
	"04_AUDIO_PROBE DONE (elapsed=%.2fs, filled=%d/14, probeRemains=%s):\n%s\nJSON:%s",
	os.clock() - t0,
	filledRoles,
	tostring(probeRemains),
	table.concat(summaryLines, "\n"),
	HttpService:JSONEncode(reportByRole)
)
