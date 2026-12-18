--!strict
-- Creator Store, gratis. Durasi diukur di Studio pada 18 Des 2026 (IsLoaded + TimeLength).
-- Satu rekaman untuk setiap lapisan panjang. Suara yang sering berulang bergantian.

export type Clip = { id: string, seconds: number, creator: string, name: string }
export type Cue = { volume: number, looped: boolean, clips: { Clip } }

local bank: { [string]: Cue } = {
	Hujan = {
		volume = 0.235,
		looped = true,
		clips = {
			{ id = "rbxassetid://5911952995", seconds = 29.8, creator = "F_ergy", name = "Rain-Seamless Loop" },
		},
	},
	Jangkrik = {
		volume = 0.105,
		looped = true,
		clips = {
			{ id = "rbxassetid://9112764573", seconds = 64, creator = "ProSoundEffects", name = "Crickets Night 3" },
		},
	},
	Ayam = {
		volume = 0.135,
		looped = false,
		clips = {
			{ id = "rbxassetid://118653062220935", seconds = 3.84, creator = "awolfem", name = "rooster_crowing" },
			{ id = "rbxassetid://127280157132588", seconds = 6.64, creator = "Marker303a", name = "Rooster crows" },
		},
	},
	Motor = {
		volume = 0.11,
		looped = false,
		clips = {
			{ id = "rbxassetid://9114818466", seconds = 13.47, creator = "ProSoundEffects", name = "Scooter Accelerating Pass By 1" },
			{ id = "rbxassetid://9125350170", seconds = 17, creator = "ProSoundEffects", name = "2 Stroke Enduro Motorcycle Pass By" },
		},
	},
	Adzan = {
		volume = 0.095,
		looped = false,
		clips = {
			{ id = "rbxassetid://1836685881", seconds = 64.73, creator = "APMOfficial", name = "Adhan- Asian" },
		},
	},
}

return bank
