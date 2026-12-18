--!strict
local OpeningConfig = {
	visitor = "Bu Sari",
	greeting = "Nah, spanduk kios Pak Hendra berkibar lagi! Beli token di sini ya, Nak.",
	steps = {
		{hint = "Ajak Bu Sari di mulut gang", label = "BU SARI", verb = "Ajak mampir", object = "Bu Sari",
			reply = "Wah, kamu keponakannya Pak Hendra ya? Pasang spanduk dulu biar warga tahu kiosnya buka lagi!"},
		{hint = "Pasang spanduk di teras", label = "TERAS LOKET", verb = "Pasang spanduk", object = "Teras loketmu",
			reply = "Spanduk terpasang! Kenalan dulu sama Pak Darto di ujung teras."},
		{hint = "Sapa Pak Darto di teras", label = "PAK DARTO", verb = "Kenalan", object = "Pak Darto • Tetangga",
			reply = "Pak Darto bilang, “Nanti saya kabari warga. Habis layani Bu Sari, mampir Warung Bu Tini ya!”"},
		{hint = "Layani Bu Sari di meja kasir", label = "MEJA KASIR"},
	},
	-- Batas pengunjung bersamaan dan jeda minimum antar kedatangan.
	traffic = {
		{score = 0, capacity = 2, interval = 17},
		{score = 5, capacity = 3, interval = 12},
		{score = 15, capacity = 4, interval = 9},
		{score = 35, capacity = 6, interval = 7},
		{score = 75, capacity = 9, interval = 5},
		{score = 150, capacity = 15, interval = 0},
	},
}
return table.freeze(OpeningConfig)
