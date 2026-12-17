--!strict
-- CustomersConfig.luau
-- Konfigurasi archetype pelanggan lokal Indonesia, dialog, kesabaran, dan parameter antrean M1.

export type ArchetypeConfig = {
	id: string,
	rigName: string,
	displayNames: { string },
	roleLabel: string,
	preferredServices: { string },
	patienceMin: number,
	patienceMax: number,
	tipMultiplier: number,
	multiBillChance: number,
	weight: number,
	greetings: { string },
	happyLines: { string },
	angryLines: { string },
}

local CustomersConfig = {
	-- Parameter antrean dasar (Pivot v1.1: antrean R15 berjarak >=4.7 studs di Counter_1)
	FirstSpawnDelaySec = 1.0,
	BaseSpawnIntervalSec = 5.2,
	MinSpawnIntervalSec = 3.5,
	MaxStandingQueue = 6,
	WalkSpeedStudsPerSec = 10.5,
	PatienceTickSec = 0.25,

	-- Layanan aktif di Milestone 1 (sesuai docs/08_MILESTONES_AND_TEST_PLAN.md)
	Milestone1Services = {
		"pulsa",
		"token_listrik",
		"tagihan_pln",
	},

	Archetypes = {
		ibu_token = {
			id = "ibu_token",
			rigName = "ibu_token",
			displayNames = { "Bu Sari", "Bu Ratna", "Bu Wati", "Bu Endang" },
			roleLabel = "Ibu Token Darurat",
			preferredServices = { "token_listrik", "tagihan_pln", "pulsa" },
			patienceMin = 58,
			patienceMax = 72,
			tipMultiplier = 1.25,
			multiBillChance = 0.35,
			weight = 30,
			greetings = {
				"Bang cepetan dong, meteran di rumah udah bunyi tit-tit-tit!",
				"Mas, beli token listrik ya, kulkas udah mau mati nih!",
				"Tolong prosesin listrik dulu ya Bang, lagi masak nasi soalnya.",
			},
			happyLines = {
				"Alhamdulillah keburu sebelum gelap! Makasih ya Bang!",
				"Mantap cepat banget, langsung kumasukin kodenya nih.",
				"Makasih ya Mas, berkah selalu loketnya!",
			},
			angryLines = {
				"Aduh keburu mati lampu nih! Pindah loket sebelah aja deh!",
				"Lama banget ya, meteran udah bunyi terus!",
			},
		},

		bapak_tagihan = {
			id = "bapak_tagihan",
			rigName = "bapak_tagihan",
			displayNames = { "Pak Hendra", "Pak Budi", "Pak Slamet", "Pak Agus" },
			roleLabel = "Bapak Tagihan Numpuk",
			preferredServices = { "tagihan_pln", "token_listrik", "pulsa" },
			patienceMin = 68,
			patienceMax = 84,
			tipMultiplier = 1.15,
			multiBillChance = 0.75,
			weight = 25,
			greetings = {
				"Sekalian bayar listrik ya Mas, ini IDPEL-nya udah kucatat.",
				"Bang, tolong cek tagihan rumah sekalian beberapa bulan ya.",
				"Mas, bayar listrik sama token ya, struknya jangan lupa dicetak.",
			},
			happyLines = {
				"Sip, struknya rapi buat laporan istri di rumah.",
				"Nah gini baru enak, jelas tercetak semua. Makasih Mas!",
				"Mantap, bulan depan bayar di sini lagi deh.",
			},
			angryLines = {
				"Wah kelamaan nunggu nih, nanti sore aja deh baliknya.",
				"Antreannya nggak gerak-gerak, lain kali aja ya Mas.",
			},
		},

		bocil_topup = {
			id = "bocil_topup",
			rigName = "bocil_topup",
			displayNames = { "Dika", "Rafi", "Bima", "Gilang" },
			roleLabel = "Bocil Pulsa & Kuota",
			preferredServices = { "pulsa", "token_listrik" },
			patienceMin = 62,
			patienceMax = 76,
			tipMultiplier = 1.0,
			multiBillChance = 0.25,
			weight = 22,
			greetings = {
				"Om, isi pulsa sama paket data dong, bentar lagi mabar!",
				"Bang, beli pulsa ya! Ini nomornya udah kutulis.",
				"Om, pulsa dong buat beli kuota malam!",
			},
			happyLines = {
				"Mantap Om, langsung masuk! Makasih ya!",
				"Asik udah masuk, gas mabar! Makasih Bang!",
				"Makasih Om, besok jajan pulsa sini lagi!",
			},
			angryLines = {
				"Yah keburu ditinggal temen mabar, gajadi deh Om!",
				"Lama banget Bang, beli di depan aja ah.",
			},
		},

		karyawan_qris = {
			id = "karyawan_qris",
			rigName = "karyawan_qris",
			displayNames = { "Mas Dimas", "Mbak Nadia", "Mas Fajar", "Mbak Rina" },
			roleLabel = "Karyawan Buru-buru",
			preferredServices = { "pulsa", "token_listrik", "tagihan_pln" },
			patienceMin = 52,
			patienceMax = 66,
			tipMultiplier = 1.3,
			multiBillChance = 0.4,
			weight = 15,
			greetings = {
				"Bang, tolong cepet ya, lagi ngejar jam masuk kantor nih.",
				"Mas, prosesin bentar ya, istirahat makan siang mau habis.",
				"Tolong isi cepat ya Bang, habis ini langsung rapat.",
			},
			happyLines = {
				"Wih ngebut banget pelayanannya, makasih ya!",
				"Keren, rapi dan cepat! Nih buat ngopi ya Bang.",
				"Makasih banyak Mas, nggak telat deh!",
			},
			angryLines = {
				"Aduh udah mepet jam kantor, cabut dulu deh!",
				"Lama banget nih antreannya, lain kali aja ya.",
			},
		},

		nenek_santai = {
			id = "nenek_santai",
			rigName = "nenek_santai",
			displayNames = { "Nenek Sumi", "Mbah Yati", "Ibu Hajah Aminah" },
			roleLabel = "Nenek Santai",
			preferredServices = { "token_listrik", "tagihan_pln", "pulsa" },
			patienceMin = 88,
			patienceMax = 108,
			tipMultiplier = 1.1,
			multiBillChance = 0.3,
			weight = 12,
			greetings = {
				"Nak, tolong cekin listrik nenek ya, pelan-pelan aja nggak apa-apa.",
				"Mas, nenek mau beli token listrik buat di rumah ya.",
				"Tolong bantu bayarin tagihan nenek ya Nak, ini catatannya.",
			},
			happyLines = {
				"Makasih banyak ya Nak, sehat dan lancar terus rezekinya.",
				"Alhamdulillah, ramah sekali pelayanannya. Makasih Nak.",
				"Struknya nenek simpan ya Nak, terima kasih banyak.",
			},
			angryLines = {
				"Aduh kaki nenek udah pegal berdiri, pulang dulu ya Nak.",
			},
		},
	} :: { [string]: ArchetypeConfig },

	ArchetypeOrder = {
		"ibu_token",
		"bapak_tagihan",
		"bocil_topup",
		"karyawan_qris",
		"nenek_santai",
	},
}

return CustomersConfig
