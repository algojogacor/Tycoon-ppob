--!strict
-- EventsConfig.luau
-- Sistem event musiman berbasis konfigurasi yang bisa dinyalakan/dimatikan.

local EventsConfig = {
	-- Isi dengan key event untuk override manual (nil = tidak ada event aktif)
	ManualOverrideEventId = nil :: string?,

	Events = {
		ramadan = {
			id = "ramadan",
			displayName = "Semarak Ramadan",
			enabled = false,
			commissionMult = 1.15,
			tipMult = 1.2,
			spawnMult = 1.15,
			decorationTag = "event_ramadan",
			greetingNote = "Selamat menunaikan ibadah puasa!",
		},
		lebaran = {
			id = "lebaran",
			displayName = "Pekan Lebaran & Tukar Uang",
			enabled = false,
			commissionMult = 1.25,
			tipMult = 1.3,
			spawnMult = 1.25,
			decorationTag = "event_lebaran",
			greetingNote = "Mohon maaf lahir & batin! Tukar pecahan baru yuk!",
		},
		kemerdekaan_17an = {
			id = "kemerdekaan_17an",
			displayName = "Gebyar 17 Agustus",
			enabled = false,
			commissionMult = 1.17,
			tipMult = 1.17,
			spawnMult = 1.2,
			decorationTag = "event_17an",
			greetingNote = "Merdeka! Semangat layani warga!",
		},
		natal_tahun_baru = {
			id = "natal_tahun_baru",
			displayName = "Libur Akhir Tahun",
			enabled = false,
			commissionMult = 1.2,
			tipMult = 1.2,
			spawnMult = 1.2,
			decorationTag = "event_akhir_tahun",
			greetingNote = "Top-up liburan lancar di loket kita!",
		},
	},
}

return EventsConfig
