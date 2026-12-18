--!strict
-- Identitas diambil dari aset kampung. Dialog dan peluang tidak memuat nominal transaksi.
local Neighbourhood = {}

export type SpecialCreatorSpec = {
	id: string,
	roleLabel: string,
	names: { string },
	greetings: { string },
	happyLines: { string },
	angryLines: { string },
}

local names = {"Wulan","Pak Haris","Mas Yoga","Bu Yati","Bu Mala","Mas Rian","Tika","Bu Dewi","Pak Harto","Bu Eni",
	"Mas Iwan","Mbak Nia","Mas Surya","Bu Ratih","Bu Elin","Pak Surya","Pak Wawan","Bu Ira","Pak Ronal","Mbak Sinta",
	"Agung","Dita","Mira","Teguh","Fitri","Bimo","Pak Hadi","Mas Rangga","Kang Reza","Mas Bayu","Bu Ningsih","Bu Marni",
	"Pak Rahmat","Mas Wahyu","Kang Dadang","Pak Yono","Pak Arif","Bu Lestari","Pak Sekdes","Bu Kader","Pak Ridwan",
	"Ustaz Farhan","Mas Aldi","Bang Togar","Bu Tini","Mbak Rani","Pak Slamet","Bang Fikri","Pak Darto","Mang Ujang",
	"Pak Karso","Pak Juri","Bang Bintang","Mas Meong"}
local marketNames = {
	Pedagang_Sayur="Bu Rini", Pedagang_Buah="Bu Sari • Kios buah", Pedagang_Kerupuk="Bu Ani",
	Pedagang_Sembako="Pak Haji", PenjualLapak_Buah="Pak Asep", PenjualLapak_Sayur="Mas Nanang",
	Pembeli_Pasar1="Bu Euis", TellerBank_1="Mbak Lilis", TellerBank_2="Mas Bagas",
	Attendant_BankLokal="Pak Budi", Attendant_Minimarket="Mbak Ayu", Attendant_SPBU="Mas Putra",
	Attendant_TukangParkir="Pak Narto", NasabahBank_Antre="Bu Ida", NasabahBank_Duduk="Pak Jaja",
	quest_pak_darto="Pak Darto",quest_bu_tini="Bu Tini",quest_mbak_rani="Mbak Rani",
	quest_pak_guru="Pak Guru",quest_pak_rt="Pak RT",quest_ustadz_hasyim="Ustaz Hasyim",
	Cameo_53_BangBrandoHeadsetMerah="Bang Bintang",
	Cameo_54_BangMiawHeadsetOranye="Mas Meong",
}
local roles = {
	{"Pasar","Pasar lagi ramai. Kalau habis beres lapak, saya sering beli pulsa."},
	{"Pedagang","Uang receh laris buat kembalian. Di loketmu bisa bayar tagihan juga?"},
	{"Penyetan","Sambalnya baru diulek, nih. Mampir makan habis jaga loket, ya."},
	{"Kopi","Lagi ngopi dulu. Katanya ada loket baru di gang sebelah?"},
	{"Warteg","Sebentar lagi jam makan. Sudah siap uang kecil buat kembalian?"},
	{"Petani","Baru dari sawah. Paling enak bayar tagihan yang dekat rumah."},
	{"Jogger","Satu putaran lagi! Kalau lewat gangmu, cari spanduk apa?"},
	{"Atlet","Lagi istirahat minum. Kamu yang buka loket baru itu, ya?"},
	{"Ronda","Kalau loketnya tutup, jangan lupa balik papan di depan."},
	{"Bank","Sebelum cetak struk, cek lagi jumlah tagihannya, ya."},
	{"Attendant","Kalau uang kecil habis, mampir lagi ke tempat tukar."},
	{"Siswa","Aku mau cerita ke Ibu kalau sekarang bisa beli pulsa di sini."},
	{"Posyandu","Kalau bisa bayar iuran dekat sini, ibu-ibu pasti senang."},
	{"Guru","Biasanya saya bayar tagihan sepulang mengajar."},
	{"TukangCukur","Duduk dulu, Mas. Tadi ada yang tanya tempat beli token."},
	{"Halte","Masih nunggu angkot. Loketmu jauh dari sini?"},
	{"Laundry","Mesin cuci nyala terus. Senang kalau bisa beli token dekat sini."},
	{"Fikri","Habis jualan bakso biasanya saya sekalian isi pulsa."},
	{"Cameo_53","Habis latihan mabar di alun-alun, nih. Di loketmu bisa isi kuota juga?"},
	{"Cameo_54","Kucing oranye ini betah tidur di bundaran. Nanti saya mampir beli token, ya."},
}
local greetings = {
	"Katanya ada loket baru di gang dekat sini. Kamu yang jaga?",
	"Tadi saya lihat papan loket dari seberang. Sudah buka?",
	"Kalau bisa bayar di kampung sendiri, nggak perlu jauh-jauh ke kota.",
	"Pas sekali ketemu kamu. Saya lagi cari tempat bayar tagihan.",
}
Neighbourhood.yes = {
	"Boleh! Kebetulan ada yang perlu dibayar, saya langsung jalan ke loketmu, ya.",
	"Pas sekali, tagihan rumah belum dibayar. Saya jalan ke loketmu sekarang!",
	"Oke, urusan di sini sudah beres. Tunggu di loket ya, saya langsung menyusul!",
}
Neighbourhood.no = {
	"Baru kemarin lunas. Lain kali saya mampir, ya.",
	"Dompet ketinggalan di rumah. Nanti saja, ya.",
	"Belum perlu hari ini. Kalau tetangga tanya, saya kasih tahu.",
}

-- Easter egg pelanggan spesial langka terinspirasi tipe kreator Indonesia.
-- Murni kosmetik & dialog parodi orisinal (0 nama/logo/aset kreator nyata, 0 perubahan ekonomi).
Neighbourhood.SpecialCustomerChance = 0.045
Neighbourhood.SpecialCustomerOrder = {
	"kreator_kuliner",
	"kreator_streamer",
	"kreator_eksperimen",
	"kreator_gadget",
}
Neighbourhood.SpecialCustomers = {
	kreator_kuliner = {
		id = "kreator_kuliner",
		roleLabel = "Vlogger Kuliner Kampung",
		names = { "Mas Kunyah (Vlog Jajan)", "Mbak Laper (Kulineran)" },
		greetings = {
			"Halo Bang! Habis ngulas bakso lima mangkok di lapangan, mau isi kuota buat unggah video!",
			"Permisi Kak, lagi syuting wisata kuliner kampung nih, sekalian bayar paket bumbu sama pulsa ya!",
		},
		happyLines = {
			"Mantap cepet banget! Loketnya masuk rekomendasi wajib mampir nih, makasih Bang!",
			"Sip struknya beres! Lanjut icip-icip penyetan ujung gang dulu ya!",
		},
		angryLines = {
			"Waduh keburu dingin gorengan ulasanku Bang, lain kali mampir lagi ya!",
		},
	},
	kreator_streamer = {
		id = "kreator_streamer",
		roleLabel = "Streamer Mabar Kosan",
		names = { "Bang Tamat (Live Mabar)", "Kak PushRank (Streamer)" },
		greetings = {
			"Bang tolong kilat beli token listrik sama kuota! Lagi siaran langsung tamatin game takut mati lampu!",
			"Mas, isi dompet digital sama listrik kamar kos ya, penonton di obrolan udah rame nungguin nih!",
		},
		happyLines = {
			"Gokil ngebut banget Bang! Aman lanjut siaran sampai tamat malam ini, makasih banyak!",
			"Mantap jiwa pelayanannya, dapat salam dari penonton satu kampung Bang!",
		},
		angryLines = {
			"Yah kelamaan Bang, penontonku keburu bubar nih, cari konter depan dulu!",
		},
	},
	kreator_eksperimen = {
		id = "kreator_eksperimen",
		roleLabel = "Kreator Konten Tantangan",
		names = { "Mas Heboh (Konten Tantangan)", "Bang UjiCoba (Vlog Seru)" },
		greetings = {
			"Halo Mas! Hari ini bikin tantangan bayarin tagihan warga paling pagi di RW 02, prosesin cepat ya!",
			"Permisi Bang, lagi rekam eksperimen keliling kampung serba tepat waktu, bantu proses tagihan ini ya!",
		},
		happyLines = {
			"Wah rekor pelayanan tercepat hari ini! Makasih Mas, ramai terus loketnya!",
			"Seru banget, pas banget buat penutup rekaman hari ini. Makasih banyak Bang!",
		},
		angryLines = {
			"Aduh memori kameraku keburu penuh nunggu antre Mas, nanti balik lagi deh!",
		},
	},
	kreator_gadget = {
		id = "kreator_gadget",
		roleLabel = "Pengulas Gawai & Tekno",
		names = { "Koh Tekno (Ulas Gawai)", "Mas Spek (Review HP)" },
		greetings = {
			"Siang Bang, lagi uji sinyal sama kamera HP baru keliling kampung nih, sekalian isi paket data ya.",
			"Halo Mas, wah printer dot-matrix loketnya klasik tapi bandel banget! Sekalian bayar transaksi ini ya.",
		},
		happyLines = {
			"Transaksinya mulus tanpa jeda, nilai sembilan koma lima buat loket ini! Makasih Bang!",
			"Struknya tercetak tajam banget, cocok masuk foto sampel ulasan. Makasih ya Mas!",
		},
		angryLines = {
			"Wah antreannya lagi padat ya Bang, saya lanjut uji baterai di alun-alun dulu deh.",
		},
	},
} :: { [string]: SpecialCreatorSpec }

function Neighbourhood.getSpecialCustomer(specialId: string?): SpecialCreatorSpec?
	if typeof(specialId) ~= "string" or specialId == "" then
		return nil
	end
	return Neighbourhood.SpecialCustomers[specialId]
end

function Neighbourhood.describe(model: Model, hour: number, rain: boolean): (string,string)
	local raw = model.Name
	local n = tonumber(raw:match("^[^_]+_(%d+)_")) or 0
	local attrName = model:GetAttribute("DisplayName")
	local name: string? = marketNames[raw]
		or (if typeof(attrName) == "string" and attrName ~= "" then attrName else nil)
		or names[n]
	if not name then
		local short = raw:gsub("^Attendant_", "Petugas "):gsub("_.*$", ""):gsub("(%l)(%u)", "%1 %2")
		name = if raw=="Tetangga_warga_ronda" then "Pak Darto" else short
	end
	local resolvedName = name :: string
	-- Sanitasi ekstra bila atribut lama pada peta masih menyimpan nama cameo lama.
	if resolvedName:find("Brando", 1, true) then
		resolvedName = "Bang Bintang"
	elseif resolvedName:find("Miaw", 1, true) then
		resolvedName = "Mas Meong"
	end
	local chat = model:GetAttribute("ChatLines")
	if typeof(chat)=="string" then return resolvedName, chat:match("^[^|]+") or greetings[1] end
	for _,role in roles do
		if raw:find(role[1],1,true) then return resolvedName, role[2] end
	end
	if rain then return resolvedName,"Jalannya licin. Kalau ke loket, bisa berteduh di teras, kan?" end
	if hour > 18 or hour < 5 then return resolvedName,"Masih buka malam begini? Enak kalau mendadak kehabisan token." end
	return resolvedName,greetings[n % #greetings + 1]
end
return Neighbourhood
