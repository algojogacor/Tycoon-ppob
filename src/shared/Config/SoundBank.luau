--!strict
-- src/shared/Config/SoundBank.luau
-- Bank audio terverifikasi live di Roblox Studio (roblox-sfx gate: IsLoaded == true & TimeLength terukur).
-- 100% aset Creator Store gratis (mayoritas Roblox / ProSoundEffects / APMOfficial / DistrokidOfficial).
-- Semua role menyimpan 3 take terverifikasi untuk rotasi tanpa repetisi (plus id primary untuk kompatibilitas).

export type SoundTake = {
	id: string,
	length: number,
	name: string,
	creator: string,
}

export type SoundRoleSpec = {
	id: string,
	length: number,
	volume: number,
	looped: boolean,
	pitch: number,
	vary: number,
	group: "UI" | "SFX" | "Music" | "Ambience" | "Voice",
	ducks: boolean,
	credit: string,
	takes: { SoundTake },
}

local SoundBank: { [string]: SoundRoleSpec } = {
	sfx_ui_click = {
		id = "rbxassetid://15675032796",
		length = 0.133,
		volume = 0.45,
		looped = false,
		pitch = 1.0,
		vary = 0.06,
		group = "UI",
		ducks = false,
		credit = "Roblox",
		takes = {
			{ id = "rbxassetid://15675032796", length = 0.133, name = "Roblox_UI_Small_Click", creator = "Roblox" },
			{ id = "rbxassetid://15675059323", length = 0.371, name = "Roblox_UI_Bright_Click", creator = "Roblox" },
			{ id = "rbxassetid://12221967", length = 0.293, name = "button.wav", creator = "Roblox" },
		},
	},

	sfx_numpad_beep = {
		id = "rbxassetid://9113745088",
		length = 0.371,
		volume = 0.40,
		looped = false,
		pitch = 1.0,
		vary = 0.05,
		group = "UI",
		ducks = false,
		credit = "ProSoundEffects",
		takes = {
			{ id = "rbxassetid://9113745088", length = 0.371, name = "Cell Phone Button Presses 10 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9113745097", length = 0.385, name = "Cell Phone Button Presses 11 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9113745498", length = 0.328, name = "Cell Phone Button Presses 18 (SFX)", creator = "ProSoundEffects" },
		},
	},

	sfx_pc_ding = {
		id = "rbxassetid://9126073001",
		length = 1.163,
		volume = 0.50,
		looped = false,
		pitch = 1.0,
		vary = 0.04,
		group = "SFX",
		ducks = false,
		credit = "ProSoundEffects",
		takes = {
			{ id = "rbxassetid://9126073001", length = 1.163, name = "Synth Sparkle Tone High Pitch Bell Tone Ding (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9126073026", length = 1.163, name = "Synth Sparkle Tone High Pitch Bell Tone Ding (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9119802003", length = 1.360, name = "Synth Chime Single Synth Tone 1 (SFX)", creator = "ProSoundEffects" },
		},
	},

	sfx_pc_lag = {
		id = "rbxassetid://9120424270",
		length = 0.709,
		volume = 0.45,
		looped = false,
		pitch = 1.0,
		vary = 0.06,
		group = "SFX",
		ducks = false,
		credit = "ProSoundEffects",
		takes = {
			{ id = "rbxassetid://9120424270", length = 0.709, name = "Video Static Distortion Short Bursts Rizzy 3 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9120425434", length = 1.397, name = "Video Static Distortion Short Bursts Rizzy 3 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9119901727", length = 0.885, name = "Synth Zap High Pitch Video Breakup Glitch 1 (SFX)", creator = "ProSoundEffects" },
		},
	},

	sfx_qris_beep = {
		id = "rbxassetid://9118776841",
		length = 0.692,
		volume = 0.50,
		looped = false,
		pitch = 1.0,
		vary = 0.04,
		group = "SFX",
		ducks = false,
		credit = "ProSoundEffects",
		takes = {
			{ id = "rbxassetid://9118776841", length = 0.692, name = "Scanner Beeps 1 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9118776981", length = 0.607, name = "Scanner Beeps 2 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9113399918", length = 0.557, name = "Beeps Simple Multiple Variations 4 (SFX)", creator = "ProSoundEffects" },
		},
	},

	sfx_cash_drawer = {
		id = "rbxassetid://9113728625",
		length = 1.114,
		volume = 0.55,
		looped = false,
		pitch = 1.0,
		vary = 0.05,
		group = "SFX",
		ducks = false,
		credit = "ProSoundEffects",
		takes = {
			{ id = "rbxassetid://9113728625", length = 1.114, name = "Cash Register 1 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9113728756", length = 1.079, name = "Cash Register 5 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9113728042", length = 2.112, name = "Cash Register 1 (SFX)", creator = "ProSoundEffects" },
		},
	},

	sfx_dotmatrix_print = {
		id = "rbxassetid://9125699350",
		length = 4.096,
		volume = 0.48,
		looped = true,
		pitch = 1.0,
		vary = 0.0,
		group = "SFX",
		ducks = false,
		credit = "ProSoundEffects",
		takes = {
			{ id = "rbxassetid://9125699350", length = 4.096, name = "Motor Sounds Computer Printer Whirring Burst (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9125699374", length = 4.864, name = "Motor Sounds Computer Printer Whirring Burst (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9125699408", length = 3.563, name = "Motor Sounds Computer Printer Whirring Burst (SFX)", creator = "ProSoundEffects" },
		},
	},

	sfx_paper_tear = {
		id = "rbxassetid://9125724621",
		length = 1.031,
		volume = 0.50,
		looped = false,
		pitch = 1.0,
		vary = 0.06,
		group = "SFX",
		ducks = false,
		credit = "ProSoundEffects",
		takes = {
			{ id = "rbxassetid://9125724621", length = 1.031, name = "Paper Tear Fast Harsh Rip Rustling Movement (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9119953256", length = 1.333, name = "Tear Plain Paper Towel Extreme Cu 1 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9119956021", length = 1.088, name = "Tear Plain Paper Towel Extreme Cu 4 (SFX)", creator = "ProSoundEffects" },
		},
	},

	sfx_printer_jam = {
		id = "rbxassetid://9118046636",
		length = 0.631,
		volume = 0.50,
		looped = false,
		pitch = 1.0,
		vary = 0.06,
		group = "SFX",
		ducks = false,
		credit = "ProSoundEffects",
		takes = {
			{ id = "rbxassetid://9118046636", length = 0.631, name = "Ratchet Wrench Gear Winding 5 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9118939571", length = 1.130, name = "Servo Motor 12 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9118941667", length = 0.515, name = "Servo Motor 1 (SFX)", creator = "ProSoundEffects" },
		},
	},

	sfx_coin_reward = {
		id = "rbxassetid://9113849445",
		length = 1.797,
		volume = 0.58,
		looped = false,
		pitch = 1.0,
		vary = 0.05,
		group = "SFX",
		ducks = false,
		credit = "ProSoundEffects / Roblox",
		takes = {
			{ id = "rbxassetid://9113849445", length = 1.797, name = "Coins Or Keys Jingle 5 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9113849492", length = 1.245, name = "Coins Or Keys Jingle 6 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://127645268874265", length = 1.661, name = "CoinTransfer_01", creator = "Roblox" },
		},
	},

	sfx_upgrade_buy = {
		id = "rbxassetid://1844692556",
		length = 2.168,
		volume = 0.58,
		looped = false,
		pitch = 1.0,
		vary = 0.0,
		group = "SFX",
		ducks = true,
		credit = "APMOfficial",
		takes = {
			{ id = "rbxassetid://1844692556", length = 2.168, name = "Game Show", creator = "APMOfficial" },
			{ id = "rbxassetid://1844584757", length = 2.926, name = "Skyline March", creator = "APMOfficial" },
			{ id = "rbxassetid://341542294", length = 1.856, name = "Level Up", creator = "D4rkly" },
		},
	},

	sfx_vip_spawn = {
		id = "rbxassetid://1840084286",
		length = 2.848,
		volume = 0.55,
		looped = false,
		pitch = 1.0,
		vary = 0.0,
		group = "SFX",
		ducks = true,
		credit = "APMOfficial / ProSoundEffects",
		takes = {
			{ id = "rbxassetid://1840084286", length = 2.848, name = "Musical Doorbell (d)", creator = "APMOfficial" },
			{ id = "rbxassetid://9119642861", length = 3.253, name = "Store Entry Bell 4 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://9114058992", length = 3.296, name = "Desk Bell Rings 7 (SFX)", creator = "ProSoundEffects" },
		},
	},

	sfx_customer_angry = {
		id = "rbxassetid://9114130739",
		length = 2.304,
		volume = 0.45,
		looped = false,
		pitch = 1.0,
		vary = 0.05,
		group = "SFX",
		ducks = false,
		credit = "ProSoundEffects",
		takes = {
			{ id = "rbxassetid://9114130739", length = 2.304, name = "Door Buzzer 2 (SFX)", creator = "ProSoundEffects" },
			{ id = "rbxassetid://72577143736585", length = 1.250, name = "Buzzer WRONG", creator = "killerguest7964" },
			{ id = "rbxassetid://79770034253121", length = 2.090, name = "Buzzer Wrong Answer - Sound Effect (HD)", creator = "Manti10134" },
		},
	},

	bgm_loket_chill = {
		id = "rbxassetid://90139276217402",
		length = 160.96,
		volume = 0.22,
		looped = true,
		pitch = 1.0,
		vary = 0.0,
		group = "Music",
		ducks = false,
		credit = "DistrokidOfficial / APMOfficial",
		takes = {
			{ id = "rbxassetid://90139276217402", length = 160.96, name = "Coffee and Strings Acoustic Folk Instrumental", creator = "DistrokidOfficial" },
			{ id = "rbxassetid://9046862941", length = 134.16, name = "Sunset Chill (Bed Version)", creator = "APMOfficial" },
			{ id = "rbxassetid://1842613783", length = 163.93, name = "Castaway - Underscore", creator = "APMOfficial" },
		},
	},
}

return SoundBank
