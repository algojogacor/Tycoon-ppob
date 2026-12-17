--!strict
-- MonetizationConfig.luau
-- PERINGATAN: Semua ID bernilai 0 dan draftPriceRobux HANYA referensi desain.
-- Jangan ubah harga atau isi ID tanpa persetujuan eksplisit dari Arya.

local MonetizationConfig = {
	GamePasses = {
		x2_komisi = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "2x Komisi",
			draftPriceRobux = 199,
			description = "Gandakan komisi transaksi selamanya.",
		},
		auto_collect = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "Auto-Collect",
			draftPriceRobux = 149,
			description = "Ambil otomatis uang kas dari baki karyawan NPC.",
		},
		vip_loket = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "VIP Loket",
			draftPriceRobux = 399,
			description = "Tampilan eksklusif VIP, +20% laci kas, bonus peluang VIP.",
		},
		extra_employee = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "Karyawan Ekstra",
			draftPriceRobux = 249,
			description = "+1 slot karyawan NPC otomatis di atas batas standar.",
		},
		fast_process_2x = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "Proses Kilat 2x",
			draftPriceRobux = 149,
			description = "Percepat waktu loading PC dan cetak printer 2x lipat.",
		},
	},

	DeveloperProducts = {
		cash_pack_small = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "Paket Rupiah Kecil",
			draftPriceRobux = 49,
			baseCashReward = 75000,
		},
		cash_pack_med = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "Paket Rupiah Sedang",
			draftPriceRobux = 99,
			baseCashReward = 200000,
		},
		cash_pack_large = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "Paket Rupiah Besar",
			draftPriceRobux = 199,
			baseCashReward = 500000,
		},
		boost_komisi_30m = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "Boost Komisi 30 Menit",
			draftPriceRobux = 49,
			durationSeconds = 1800,
		},
		spawn_vip_customer = {
			id = 0, -- PENDING_ARYA_CREATOR_DASHBOARD
			displayName = "Panggil Pelanggan VIP",
			draftPriceRobux = 79,
		},
	},
}

return MonetizationConfig
