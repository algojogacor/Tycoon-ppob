--!strict
-- ManualBookConfig.luau
-- Isi Buku Catatan & Panduan Fisik Kios Paman Hendra yang tergeletak di sudut meja kasir.
-- Dirancang modular per bab + mendukung lembar kertas sisipan (`isInsert = true`) untuk fitur atau layanan baru
-- di update mendatang tanpa merombak kode UI.
-- Memuat data coretan tangan nyata (kata salah tulis yang dicoret pulpen + koreksi, kata penting dilingkari oval pulpen,
-- jejak tipis cangkir kopi Bu Tini, serta catatan pinggir pulpen biru & spidol merah Paman Hendra).
-- Seluruh teks ditulis dalam bahasa kasir loket sehari-hari (0 istilah developer, 0 angka RNG %, 0 em-dash).

export type StrikeCorrection = {
	prefix: string,
	wrongText: string,
	rightText: string,
	ink: "blue" | "red",
}

export type MarginNote = {
	ink: "blue" | "red",
	author: string,
	circledStamp: string?,
	text: string,
}

export type BookEntry = {
	heading: string,
	body: string,
	circledKeyword: string?,
	correction: StrikeCorrection?,
}

export type BookSpread = {
	id: string,
	leftTitle: string,
	leftSubtitle: string,
	leftCoffeeStain: ("bottom_left" | "top_right")?,
	leftEntries: { BookEntry },
	leftMarginNote: MarginNote?,
	rightTitle: string,
	rightSubtitle: string,
	rightCoffeeStain: ("bottom_right" | "top_right")?,
	rightEntries: { BookEntry },
	rightMarginNote: MarginNote?,
}

export type ManualSection = {
	id: string,
	tabLabel: string,
	chapterTitle: string,
	isInsert: boolean?,
	insertLabel: string?,
	spread: BookSpread,
}

local ManualBookConfig = {}

ManualBookConfig.BOOK_TAPE_LABEL = "BUKU CATATAN LOKET - HENDRA"
ManualBookConfig.BOOK_TITLE = "BUKU CATATAN KIOS PAMAN HENDRA"
ManualBookConfig.BOOK_SUBTITLE = "Pegangan Harian Jaga Loket Mulut Gang RW 02"

local SECTIONS: { ManualSection } = {
	{
		id = "meja_pc",
		tabLabel = "1. Meja & PC",
		chapterTitle = "Bab 1 - Komputer, Berkas Warga, & Printer",
		isInsert = false,
		spread = {
			id = "spread_meja_pc",
			leftTitle = "Menyalakan Komputer & Printer",
			leftSubtitle = "Urutan buka meja setiap pagi",
			leftCoffeeStain = "bottom_left",
			leftEntries = {
				{
					heading = "1. Tombol Daya di Bingkai Monitor",
					body = "Kalau layar komputer masih gelap saat baru duduk, tekan tombol bulat di sudut kanan-bawah bingkai monitor sampai layarnya menyala.",
				},
				{
					heading = "2. Masuk Aplikasi NusaBayar",
					body = "Begitu meja kerja muncul di layar, buka NusaBayar lalu ketik huruf pengaman yang tertera di kotak masuk supaya sambungan loket terbuka.",
				},
				{
					heading = "3. Saklar Hijau Printer 9-Pin",
					body = "Sebelum mencetak bukti bayar, pastikan saklar lampu hijau pada printer di sisi kanan meja menyala. Kalau kucing kampung tidur di atasnya, elus pelan biar pindah dulu.",
					correction = {
						prefix = "Urutan pagi:",
						wrongText = "cetak dulu",
						rightText = "nyalain saklar printer dulu!",
						ink = "blue",
					},
				},
			},
			leftMarginNote = {
				ink = "blue",
				author = "Coretan Paman Hendra",
				circledStamp = "CEK MCB!",
				text = "Kalau listrik tiba-tiba mati pas hujan, tengok kotak meteran MCB di dinding belakang kasir. Naikkan tuasnya dulu baru nyalakan komputer lagi.",
			},
			rightTitle = "Membaca Berkas & Cek Nama",
			rightSubtitle = "Jangan asal tekan Bayar!",
			rightCoffeeStain = "bottom_right",
			rightEntries = {
				{
					heading = "Lima Gaya Warga Bawa Nomor",
					body = "Tetangga sini beda-beda kebiasaannya: ada yang bawa sobekan kertas rapi, kertas coretan buru-buru, struk kusut bulan kemarin, kartu resmi listrik/BPJS/PDAM, atau cuma sebut nomor secara lisan.",
				},
				{
					heading = "Sentuh Berkas & Tanya Kalau Ragu",
					body = "Sentuh berkas di atas meja buat melihat tulisannya dari dekat. Kalau angka 1 mirip angka 7, atau suara warga tadi kelewat cepat, tanya langsung orangnya biar disebutkan ulang.",
					correction = {
						prefix = "Kalau tulisan kabur:",
						wrongText = "tebak aja",
						rightText = "tanya langsung warga!",
						ink = "red",
					},
				},
				{
					heading = "Wajib Cocokkan Nama Pelanggan",
					body = "Tagihan asli baru muncul sesudah nomor dicek di komputer. Cocokkan nama di layar dengan orang di depan meja sebelum menekan tombol Bayar.",
					circledKeyword = "CEK NAMA!",
				},
			},
			rightMarginNote = {
				ink = "red",
				author = "Peringatan Tinta Merah Paman",
				circledStamp = "JANGAN SALAH!",
				text = "Sekali salah lunasin tagihan milik orang lain, uang deposit loket kita tidak bisa ditarik balik. Selalu baca NAMA dulu!",
			},
		},
	},
	{
		id = "uang_laci",
		tabLabel = "2. Uang & Laci",
		chapterTitle = "Bab 2 - Hitung Tunai, Kembalian, & Tukar Receh",
		isInsert = false,
		spread = {
			id = "spread_uang_laci",
			leftTitle = "Menerima Uang & Kembalian",
			leftSubtitle = "Ketelitian tangan kasir",
			leftEntries = {
				{
					heading = "Hitung Selisih Tunai Warga",
					body = "Sesudah tagihan dan jasa admin loket tampil, perhatikan uang lembaran yang diserahkan pelanggan. Ambil pecahan kembalian dari kotak laci sampai jumlahnya pas.",
					circledKeyword = "HITUNG PAS",
				},
				{
					heading = "Saat Receh Seribuan Habis",
					body = "Kalau laci sedang kehabisan uang kecil, tanyakan sopan apakah pelanggan membawa uang pas, atau tawarkan permen stoples bila kurangnya hanya seribu-dua ribu rupiah.",
				},
				{
					heading = "Serah Terima Kertas Struk",
					body = "Urusan belum tuntas sebelum kertas struk selesai tercetak dan diserahkan ke tangan pelanggan. Warga kampung paling tenang kalau memegang bukti kertas.",
				},
			},
			leftMarginNote = {
				ink = "blue",
				author = "Coretan Paman Hendra",
				text = "Hitung kembalian jangan sambil melamun. Kembalian kurang bikin tetangga kecewa, kembalian kelebihan bikin kas kita tekor sendiri.",
			},
			rightTitle = "Tempat Tukar Pecahan Kecil",
			rightSubtitle = "Empat langganan tukar receh di RW 02",
			rightCoffeeStain = "top_right",
			rightEntries = {
				{
					heading = "Bang Joni (Parkir Alun-Alun)",
					body = "Paling dekat dari mulut gang dan bebas uang jasa. Cocok buat memecah uang ke seribuan, dua ribuan, dan lima ribuan.",
				},
				{
					heading = "Teras Bank & Minimarket Warga",
					body = "Mbak Rani di teras Bank Kampung Harapan serta kasir Minimarket deret ruko siap menukar lembaran besar ke pecahan sepuluh ribuan atau dua puluh ribuan.",
				},
				{
					heading = "Pos BBM Jalan Utama",
					body = "Kalau butuh tukar pecahan menengah agak banyak sekaligus, mampir saja ke petugas Pos BBM.",
					correction = {
						prefix = "Tukar receh:",
						wrongText = "tunggu kosong",
						rightText = "siapkan pagi-pagi!",
						ink = "blue",
					},
				},
			},
			rightMarginNote = {
				ink = "blue",
				author = "Coretan Paman Hendra",
				circledStamp = "PAGI HARI",
				text = "Biasakan intip isi laci tiap pagi sebelum antrean ramai. Jangan tunggu semua sekat receh kosong melompong baru lari keluar kios!",
			},
		},
	},
	{
		id = "deposit_tarif",
		tabLabel = "3. Deposit & Tarif",
		chapterTitle = "Bab 3 - Saldo Deposit Pusat & Jasa Admin Loket",
		isInsert = false,
		spread = {
			id = "spread_deposit_tarif",
			leftTitle = "Isi Ulang Saldo Deposit",
			leftSubtitle = "Bahan bakar utama komputer loket",
			leftCoffeeStain = "bottom_left",
			leftEntries = {
				{
					heading = "Kenapa Saldo Deposit Berkurang?",
					body = "Setiap kali komputer melunasi tagihan atau pulsa warga, saldo deposit kita di pusat terpotong sebesar tagihan pokok ditambah potongan pusat, sementara uang tunai warga masuk ke kas loket.",
					circledKeyword = "SALDO PUSAT",
				},
				{
					heading = "Lewat Meja Teller Mbak Rani",
					body = "Setor uang kas lewat meja Teller di dalam Bank Kampung Harapan selama jam kerja. Pelayanannya tenang, rapi, dan langsung masuk penuh.",
				},
				{
					heading = "Lewat Mesin ATM Samping Bank",
					body = "Mesin ATM tetap bisa dipakai saat malam atau ketika bank sedang ramai antrean, walau sesekali mesin tua suka gangguan sambungan dan minta diulang.",
					correction = {
						prefix = "Setor besar:",
						wrongText = "lewat ATM malam",
						rightText = "utamakan Teller siang!",
						ink = "red",
					},
				},
			},
			leftMarginNote = {
				ink = "red",
				author = "Peringatan Tinta Merah Paman",
				circledStamp = "CADANGAN!",
				text = "Kalau saldo deposit tipis di bawah tagihan pelanggan, tombol Bayar di komputer bakal terkunci. Sisihkan kas buat isi deposit!",
			},
			rightTitle = "Menentukan Jasa Admin Loket",
			rightSubtitle = "Menjaga untung sekaligus hati tetangga",
			rightEntries = {
				{
					heading = "Atur Lewat Menu Tarif NusaBayar",
					body = "Kita bebas mengatur besaran biaya jasa loket untuk tiap jenis layanan, mulai dari listrik, air PDAM, BPJS, pulsa, sampai kiriman transfer bank.",
				},
				{
					heading = "Tarif Bersahabat vs Tarif Tinggi",
					body = "Biaya admin yang ringan membuat warga senang dan rajin merekomendasikan kios kita. Kalau pasang tarif kelewat mahal padahal kios belum dikenal luas, sebagian warga bakal menggerutu atau batal bayar.",
					correction = {
						prefix = "Prinsip Paman:",
						wrongText = "mahal cepat kaya",
						rightText = "wajar asal langganan awet!",
						ink = "blue",
					},
				},
			},
			rightMarginNote = {
				ink = "blue",
				author = "Coretan Paman Hendra",
				text = "Untung seribu-dua ribu perak tapi antrean jalan terus dari pagi sampai sore itu jauh lebih berkah daripada mencekik tetangga sendiri.",
			},
		},
	},
	{
		id = "jaga_malam",
		tabLabel = "4. Jaga & Malam",
		chapterTitle = "Bab 4 - Oknum Penipu, Lelah Malam, & Kunci Ruko",
		isInsert = false,
		spread = {
			id = "spread_jaga_malam",
			leftTitle = "Menolak Oknum Kasbon & Tipuan",
			leftSubtitle = "Jaga kas kios tetap sehat",
			leftEntries = {
				{
					heading = "Pencatut Nama Pengurus RT",
					body = "Pak RT maupun pengurus Balai Desa tidak pernah menyuruh siapa pun meminta kasbon pulsa atau talangan tagihan. Kalau ada yang berbisik bawa-bawa nama RT, tolak tegas di tempat.",
					circledKeyword = "TOLAK KASBON!",
				},
				{
					heading = "Gambar Bukti Bayar Tempelan",
					body = "Waspadai orang asing yang terburu-buru memamerkan layar bukti transfer meragukan tanpa mau menunggu cek komputer. Jangan pernah cetak struk sebelum pembayaran sah.",
				},
			},
			leftMarginNote = {
				ink = "red",
				author = "Peringatan Tinta Merah Paman",
				circledStamp = "TEGAS!",
				text = "Paman dulu pernah kecolongan karena nggak enakan. Kamu harus lebih tegas: untuk urusan kasbon tidak jelas, jawab TIDAK!",
			},
			rightTitle = "Istirahat Malam & Rolling Door",
			rightSubtitle = "Jangan paksa mata kalau sudah berat",
			rightCoffeeStain = "bottom_right",
			rightEntries = {
				{
					heading = "Bahaya Jaga Loket Sambil Ngantuk",
					body = "Begitu larut malam, badan yang kelelahan membuat langkah melambat dan mata mudah salah melihat angka meteran pelanggan.",
				},
				{
					heading = "Balik Papan & Kunci Tiga Sisi Ruko",
					body = "Sebelum meninggalkan kios untuk tidur, balik papan depan ke tanda ISTIRAHAT, lalu tekan saklar pintu besi agar tirai rolling door depan, samping kiri, dan samping kanan turun terkunci rapat.",
					correction = {
						prefix = "Kunci pintu besi:",
						wrongText = "depan saja",
						rightText = "depan, kiri, & kanan!",
						ink = "red",
					},
					circledKeyword = "3 SISI RAPAT",
				},
			},
			rightMarginNote = {
				ink = "blue",
				author = "Coretan Paman Hendra",
				text = "Ruko pojok kita terbuka tiga sisi! Pastikan gembok tirai besi sudah rapat semua sebelum tidur supaya uang laci aman dari tangan jahil.",
			},
		},
	},
	{
		id = "sisipan_wargachat",
		tabLabel = "Sisipan: HP",
		chapterTitle = "Lembar Sisipan Baru - Pesanan WargaChat & Transfer Bank",
		isInsert = true,
		insertLabel = "KERTAS SISIPAN KLIP",
		spread = {
			id = "spread_sisipan_hp",
			leftTitle = "Titipan Tagihan Lewat WargaChat",
			leftSubtitle = "Khusus bila HP Meja Loket sudah aktif",
			leftEntries = {
				{
					heading = "1. Baca Pesan Masuk di HP",
					body = "Tetangga yang sibuk menjaga warung atau bengkel kadang menitip bayar listrik, air, atau pulsa lewat pesan WargaChat. Pilih pesannya agar layar HP kecil ikut terbuka di pojok saat kamu menghadap komputer.",
				},
				{
					heading = "2. Ketik Manual & Cetak Kertasnya",
					body = "Lirik nomor pelanggan pada layar HP kecil itu, ketik di komputer NusaBayar, lunasi memakai deposit, lalu cetak kertas struk fisiknya di printer.",
					correction = {
						prefix = "Bukti ke warga:",
						wrongText = "ketik pesan saja",
						rightText = "wajib foto struk tercetak!",
						ink = "blue",
					},
				},
				{
					heading = "3. Foto Struk Supaya Ditransfer",
					body = "Begitu kertas struk keluar, gunakan tombol foto struk ke WargaChat. Warga langsung mengirim uang pokok beserta jasa admin ke kas loketmu.",
					circledKeyword = "FOTO STRUK",
				},
			},
			leftMarginNote = {
				ink = "blue",
				author = "Catatan Tambahan",
				text = "Kalau antrean depan meja sedang penuh sesak, tidak apa-apa menolak sopan pesanan HP daripada warga menunggu kelamaan.",
			},
			rightTitle = "Kiriman Transfer Antar-Bank",
			rightSubtitle = "Empat bank jaringan Kampung Harapan",
			rightEntries = {
				{
					heading = "Data Lengkap Titipan Transfer",
					body = "Berbeda dari tagihan listrik yang angkanya baru ketahuan sesudah dicek, pelanggan transfer bank sudah menyebutkan bank tujuan, kota, nomor rekening, nominal kiriman, serta berita singkat sejak awal.",
				},
				{
					heading = "Periksa Nama Penerima Rekening",
					body = "Pilih kode bank tujuan yang sesuai (BKH, BNU, BWS, atau BSM), isi nominal serta berita kiriman, lalu tetap cocokkan nama pemilik rekening sebelum menekan tombol kirim.",
				},
			},
			rightMarginNote = {
				ink = "blue",
				author = "Catatan Tambahan",
				circledStamp = "KLIP LONGGAR",
				text = "Klip halaman belakang ini sengaja disiapkan longgar supaya kalau besok ada layanan baru lagi, tinggal selipkan lembar panduan berikutnya di sini.",
			},
		},
	},
}

local SECTION_BY_ID: { [string]: ManualSection } = {}
for _, sec in ipairs(SECTIONS) do
	SECTION_BY_ID[sec.id] = sec
end

ManualBookConfig.Sections = SECTIONS
ManualBookConfig.SectionById = SECTION_BY_ID

function ManualBookConfig.getSection(sectionId: string?): ManualSection
	if typeof(sectionId) == "string" and SECTION_BY_ID[sectionId] then
		return SECTION_BY_ID[sectionId]
	end
	return SECTIONS[1]
end

return table.freeze(ManualBookConfig)
