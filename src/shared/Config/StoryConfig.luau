--!strict
-- StoryConfig.luau
-- Konfigurasi cerita utama model GTA untuk Tycoon Loket PPOB (Musim 1 Penuh: Prolog + Bab 1 + Bab 2 + Bab 3):
-- - Prolog ("Kunci Kios Paman"): 3 shot sinematik ringan (bisa dilewati) yang menyambung ke OpeningService.
-- - 6 tokoh QuestNPCs kanonis di Kampung Harapan RW 02 (koordinat tetap untuk blip dunia walau StreamingEnabled).
-- - Struktur modular per bab (Bab1, Bab2, Bab3) sehingga penambahan Bab 4+ di pembaruan berikutnya tidak memerlukan
--   perombakan StoryService / StoryController / StoryUI.
-- - CastRegistry, Relationships, ConflictSeeds, dan StoryConfig.validateGraph() untuk menjaga keutuhan graf cerita.
-- - Akhir Bab 3 menyelesaikan busur Musim 1 (nama baik Paman Hendra pulih) sekaligus menggantung secara jelas
--   (cliffhanger Kunci Kuningan RK-02 & tantangan perang tarif Pak Surya menuju Bab 4).
-- Catatan keras: TIDAK ADA hadiah uang/reputasi baru; semua hadiah murni naratif & kosmetik 3D lokal di loket.

export type DialogueLine = {
	speaker: string,
	role: string,
	text: string,
}

export type PrologShot = {
	id: string,
	duration: number,
	focusKind: "bundaran" | "plot_facade" | "gang_entrance",
	fov: number,
	speaker: string,
	caption: string,
}

export type QuestNpcSpec = {
	id: string,
	displayName: string,
	shortTag: string,
	roleTitle: string,
	landmark: string,
	worldPos: Vector3,
	blipColor: Color3,
	idleBeforeBab1: string,
	idleDuringBab1: string,
	idleAfterBab1: string,
	idleAfterBab2: string,
	idleAfterSeason1: string,
}

export type StoryCustomerSpec = {
	archetypeId: string,
	displayName: string,
	greeting: string,
}

export type MissionStep = {
	id: string,
	kind: "talk_npc" | "serve_customers" | "reject_fraud",
	objectiveText: string,
	shortObjective: string,
	targetNpcId: string?,
	targetCount: number?,
	waypoint: "npc" | "own_plot",
	blipLabel: string?,
	dialogue: { DialogueLine }?,
	storyCustomer: StoryCustomerSpec?,
}

export type NarrativeReward = {
	loreId: string,
	loreTitle: string,
	loreBody: string,
	titleId: string?,
	titleLabel: string?,
	cosmeticId: string?,
	cosmeticLabel: string?,
	milestoneHintId: string?,
	milestoneHintText: string?,
}

export type MissionDef = {
	id: string,
	chapter: number,
	order: number,
	code: string,
	title: string,
	subtitle: string,
	giverNpcId: string,
	blipTag: string,
	blipColor: Color3,
	requiresCompleted: { string },
	introDialogue: { DialogueLine },
	steps: { MissionStep },
	completeDialogue: { DialogueLine }?,
	completeBannerTitle: string,
	completeBannerSub: string,
	isChapterFinale: boolean?,
	isSeasonCliffhanger: boolean?,
	reward: NarrativeReward,
}

export type ChapterModule = {
	chapter: number,
	tabId: string,
	tabLabel: string,
	title: string,
	subtitle: string,
	status: "playable",
	synopsis: string,
	missions: { MissionDef },
}

export type ChapterDef = {
	chapter: number,
	tabId: string,
	tabLabel: string,
	title: string,
	subtitle: string,
	status: "playable",
	synopsis: string,
	missionIds: { string },
}

export type CastEntry = {
	id: string,
	displayName: string,
	presence: "world_npc" | "story_customer" | "offscreen_anchor",
	roleTitle: string,
	affiliation: string,
	bio: string,
	debutChapter: number,
}

export type RelationshipEdge = {
	fromId: string,
	toId: string,
	relation: string,
	notes: string,
}

export type ConflictSeed = {
	id: string,
	plantedInMissionId: string,
	payoffStatus: "resolved_season1" | "active_cliffhanger_bab4",
	summary: string,
	bab4Hook: string,
}

local StoryConfig = {}

StoryConfig.MAX_INTERACT_DISTANCE = 16.0
StoryConfig.ACTION_RATE_LIMIT_SEC = 0.35
StoryConfig.STORY_CUSTOMER_REQUEUE_COOLDOWN_SEC = 28.0
StoryConfig.STORY_CUSTOMER_ABANDON_COOLDOWN_SEC = 90.0

StoryConfig.SEASON_NUMBER = 1
StoryConfig.NEXT_CHAPTER_NUMBER = 4
StoryConfig.SEASON_CLIFFHANGER_LABEL = "Akhir Musim 1 - Bersambung ke Bab 4"
StoryConfig.SEASON_CLIFFHANGER_TRACKER_TAG = "AKHIR MUSIM 1"
StoryConfig.SEASON_CLIFFHANGER_TRACKER_GOAL = "Bersambung ke Bab 4"

-- Adegan pembuka singkat (~13 detik total, 3 shot) yang selalu bisa dilewati sejak detik ke-0.
StoryConfig.Prolog = {
	title = "PROLOG • KUNCI KIOS PAMAN",
	shots = {
		{
			id = "shot_bundaran",
			duration = 4.4,
			focusKind = "bundaran",
			fov = 44,
			speaker = "SURAT PAMAN HENDRA",
			caption = "Kampung Harapan, RW 02. Setahun kios bayar listrik milik Paman tutup, warga jadi repot harus jauh-jauh ke kota.",
		},
		{
			id = "shot_loket",
			duration = 4.5,
			focusKind = "plot_facade",
			fov = 38,
			speaker = "SURAT PAMAN HENDRA",
			caption = "“Kunci kios di mulut gang Paman titip ke kamu. PC tabung sama printer 9-pin-nya masih kuat buat bantu warga.”",
		},
		{
			id = "shot_gang",
			duration = 4.1,
			focusKind = "gang_entrance",
			fov = 40,
			speaker = "HARI PERTAMA",
			caption = "Baru juga buka pintu, Bu Sari sudah celingukan di mulut gang. Yuk samperin dulu, habis itu kamu bebas atur loket!",
		},
	} :: { PrologShot },
	afterPrologueToast = "Prolog beres! Kamu bebas jualan, keliling kampung, atau temui Bu Tini [BT] di Warung Kopi buat mulai Bab 1.",
}

-- 6 tokoh QuestNPCs yang berdiri di Workspace.Map.QuestNPCs (koordinat kanonis Stage 0).
local NPCS: { [string]: QuestNpcSpec } = {
	quest_bu_tini = {
		id = "quest_bu_tini",
		displayName = "Bu Tini",
		shortTag = "BT",
		roleTitle = "Pemilik Warung Kopi",
		landmark = "Warung Kopi Bu Tini",
		worldPos = Vector3.new(52.0, 0.28, 19.2),
		blipColor = Color3.fromRGB(246, 188, 52),
		idleBeforeBab1 = "Eh, keponakannya Pak Hendra ya? Layani dulu pelanggan pertamamu, nanti mampir ngopi sini ya!",
		idleDuringBab1 = "Semangat terus jaga loketnya! Kalau capek, mampir duduk di bangku warung sini aja.",
		idleAfterBab1 = "Kopi hangat selalu siap buat loket andalan RW 02! Eh, Mbak Rani di Bank tadi bilang nemu arsip lama kios Pamanmu lho.",
		idleAfterBab2 = "Lampu kuningan Pamanmu sudah nyala terang di meja loket ya? Kabarnya Pak Darto di Dermaga juga nemu kertas penting!",
		idleAfterSeason1 = "Tiap subuh saya sekarang ikut mengawasi ruko seberang jalan itu. Tenang saja, pelanggan setia warung ini tetap dukung loketmu saat ruko itu buka nanti!",
	},
	quest_mbak_rani = {
		id = "quest_mbak_rani",
		displayName = "Mbak Rani",
		shortTag = "MR",
		roleTitle = "Staf Bank Kampung Harapan",
		landmark = "Bank Kampung Harapan",
		worldPos = Vector3.new(46.2, 0.65, 75.8),
		blipColor = Color3.fromRGB(36, 178, 118),
		idleBeforeBab1 = "Halo! Kalau nanti laci kasirmu kehabisan uang kecil, teras bank ini selalu siap buat tukar receh ya.",
		idleDuringBab1 = "Pelayanan loketmu makin lancar kelihatannya. Jangan lupa cek stok pecahan 1.000 sama 5.000 di laci ya!",
		idleAfterBab1 = "Selamat atas Piagam RW 02! Kebetulan saya baru merapikan arsip setoran tahun lalu, mampir ke Bank kalau siap lanjut ya.",
		idleAfterBab2 = "Nama Pak Surya di berkas izin ruko seberang itu bikin saya waspada. Kalau Pak Darto nemu bukti tambahan, bawa ke saya ya!",
		idleAfterSeason1 = "Kunci RK-02 dan surat tantangan tarif admin Rp0 dari Pak Surya masih saya catat di buku pengawasan bank. Kita hadapi sama-sama saat terpal ruko itu dibuka!",
	},
	quest_pak_darto = {
		id = "quest_pak_darto",
		displayName = "Pak Darto",
		shortTag = "PD",
		roleTitle = "Pemancing Dermaga Sungai",
		landmark = "Dermaga Pancing Sungai",
		worldPos = Vector3.new(240.0, 0.85, 12.2),
		blipColor = Color3.fromRGB(56, 168, 212),
		idleBeforeBab1 = "Ikan sungai pagi ini lumayan tenang. Beresin dulu urusan loket pertamamu, nanti mampir dermaga sini!",
		idleDuringBab1 = "Wah, jalan-jalan sampai pinggir kali juga? Angin sawah di sini memang paling enak buat rehat sebentar.",
		idleAfterBab1 = "Dari seberang sungai aja warga sudah hafal nama loketmu sekarang. Mantap betul penerus Pak Hendra!",
		idleAfterBab2 = "Pas beres-beres kotak umpan tua titipan Pamanmu, saya nemu lipatan kertas buku kas! Sini mampir kalau mau lihat.",
		idleAfterSeason1 = "Biarpun Pak Surya buka ruko besar minggu depan, warga timur sungai nggak bakal lupa siapa yang tulus bantu kampung sejak awal.",
	},
	quest_pak_guru = {
		id = "quest_pak_guru",
		displayName = "Pak Guru",
		shortTag = "PG",
		roleTitle = "Guru SD Negeri 01",
		landmark = "SD Negeri 01",
		worldPos = Vector3.new(-216.0, 0.32, -96.0),
		blipColor = Color3.fromRGB(72, 152, 224),
		idleBeforeBab1 = "Selamat datang di Kampung Harapan, Nak! Nanti kalau ada waktu luang, main-main ke depan SD sini ya.",
		idleDuringBab1 = "Anak-anak sering cerita sekarang orang tuanya nggak perlu jauh-jauh bayar listrik. Kerja bagus!",
		idleAfterBab1 = "Terima kasih sudah teliti melayani warga. Oh iya, nanti mampir ya kalau antrean wali murid sore mulai ramai.",
		idleAfterBab2 = "Arsip sewa ruko lama sudah membuktikan siapa pemilik modal di seberang gang. Tinggal kita bersihkan nama Paman Hendra sampai tuntas!",
		idleAfterSeason1 = "Lega rasanya nama baik Pak Hendra sudah bersih di depan warga. Soal perang tarif ruko RK-02 nanti, warga SD siap jadi saksi kejujuranmu.",
	},
	quest_ustadz_hasyim = {
		id = "quest_ustadz_hasyim",
		displayName = "Ustadz Hasyim",
		shortTag = "UH",
		roleTitle = "Pengurus Musholla Al-Ikhlas",
		landmark = "Musholla Agung Al-Ikhlas",
		worldPos = Vector3.new(-216.5, 0.32, 194.0),
		blipColor = Color3.fromRGB(48, 174, 114),
		idleBeforeBab1 = "Assalamualaikum, Nak. Semoga kios peninggalan Pak Hendra membawa berkah bagi satu kampung.",
		idleDuringBab1 = "Kalau lagi ramai jangan lupa tarik napas. Bisa istirahat sebentar dengan membalik papan loket kalau capek.",
		idleAfterBab1 = "Alhamdulillah, kiosmu jadi tempat warga saling bantu. Ruko tersegel di seberang gang masjid itu belakangan mulai ramai orang ukur-ukur.",
		idleAfterBab2 = "Jamaah sepuh di Musholla siap bersaksi betapa baiknya Pamanmu dulu. Kebenaran pasti menemukan jalannya, Nak.",
		idleAfterSeason1 = "Plakat Kios Jujur sudah terpasang di loketmu. Jangan gentar menghadapi gertakan ruko seberang pekan depan, rezeki yang jujur tidak akan tertukar.",
	},
	quest_pak_rt = {
		id = "quest_pak_rt",
		displayName = "Pak RT",
		shortTag = "RT",
		roleTitle = "Ketua RT • Balai Desa RW 02",
		landmark = "Balai Desa Joglo RW 02",
		worldPos = Vector3.new(-215.5, 0.32, -194.0),
		blipColor = Color3.fromRGB(234, 134, 42),
		idleBeforeBab1 = "Oh, kamu yang pegang kios Pak Hendra! Beresin pembukaan loket dulu ya, nanti kita ngobrol di Balai.",
		idleDuringBab1 = "Warga lagi pada cerita loket di mulut gang sudah hidup lagi. Teruskan ya, nanti saya pantau dari Balai!",
		idleAfterBab1 = "Piagam RW 02 sudah terpajang di loketmu! Kabarnya Mbak Rani di Bank baru menemukan berkas setoran lama, coba tengok ke sana.",
		idleAfterBab2 = "Berkas izin ruko Surya Mandiri masih saya tahan sampai urusan koperasi lama jelas. Temui Pak Darto, katanya ada bukti baru soal Pamanmu!",
		idleAfterSeason1 = "Simpan baik-baik kunci kuningan RK-02 itu di loketmu, Nak. Begitu terpal ruko Pak Surya dibuka pekan depan, satu RW 02 bakal melihat siapa yang benar-benar amanah.",
	},
}

StoryConfig.Npcs = NPCS
StoryConfig.NpcOrder = {
	"quest_bu_tini",
	"quest_mbak_rani",
	"quest_pak_darto",
	"quest_pak_guru",
	"quest_ustadz_hasyim",
	"quest_pak_rt",
}

-- ============================================================================
-- MODUL BAB 1: KABAR DARI MULUT GANG (4 Misi Penuh)
-- ============================================================================
local Bab1: ChapterModule = {
	chapter = 1,
	tabId = "bab1",
	tabLabel = "Bab 1",
	title = "Bab 1: Kabar Dari Mulut Gang",
	subtitle = "4 Misi Warga • Awal Kios Warisan Paman",
	status = "playable",
	synopsis = "Ambil buku catatan Paman Hendra yang halamannya robek separuh di Warung Bu Tini, sebarkan kabar ke Dermaga Sungai, gagalkan modus Bang Modusan, dan raih Piagam Loket Andalan RW 02.",
	missions = {
		{
			id = "b1_m1_kopi_bu_tini",
			chapter = 1,
			order = 1,
			code = "1.1",
			title = "Warung Kopi & Buku Lama",
			subtitle = "Ambil buku catatan Paman Hendra lewat Bu Tini",
			giverNpcId = "quest_bu_tini",
			blipTag = "BT",
			blipColor = Color3.fromRGB(246, 188, 52),
			requiresCompleted = {},
			introDialogue = {
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Akhirnya mampir juga keponakannya Pak Hendra! Pamanmu dulu langganan ngopi pagi di sini sebelum pindah merawat cucunya.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Sebelum berangkat, beliau nitip Buku Catatan Pelanggan Lama buat kamu. Anehnya, halaman paling belakang bukunya ada yang robek separuh.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Biar afdal, kenalan dulu sama Mbak Rani di Bank Kampung Harapan supaya tahu tempat tukar receh kalau laci tipis. Habis itu balik ke sini ambil bukunya ya!",
				},
			},
			steps = {
				{
					id = "temui_mbak_rani",
					kind = "talk_npc",
					objectiveText = "Kenalan dengan Mbak Rani di Bank Kampung Harapan",
					shortObjective = "Temui Mbak Rani di Bank",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Oh, kamu yang meneruskan kios Pak Hendra! Senang kenalan. Warga sekitar sini memang sering bayar tagihan pakai uang lembaran besar.",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Kalau receh di laci kasirmu menipis, kamu bebas tukar pecahan di Bank sini, Tukang Parkir Alun-Alun, Minimarket, atau Pos BBM. Salam buat Bu Tini ya!",
						},
					},
				},
				{
					id = "kembali_bu_tini",
					kind = "talk_npc",
					objectiveText = "Kembali ke Warung Bu Tini untuk mengambil Buku Catatan Paman",
					shortObjective = "Balik ke Bu Tini",
					targetNpcId = "quest_bu_tini",
					waypoint = "npc",
					blipLabel = "BU TINI",
					dialogue = {
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Mantap, sudah akrab sama Mbak Rani! Nih, Buku Catatan Paman Hendra sama cangkir kopi kenang-kenangan buat meja loketmu.",
						},
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Lihat sisa halaman belakang yang robek itu: ada tulisan tangan Paman, 'Waspada yang ngaku suruhan RT minta kasbon pulsa.' Pak Darto di Dermaga Sungai tadi juga nyariin kamu!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 1.1 SELESAI!",
			completeBannerSub = "Buku Catatan Paman & Cangkir Kopi Bu Tini terpajang di loketmu",
			reward = {
				loreId = "lore_buku_paman",
				loreTitle = "Buku Catatan Paman yang Robek",
				loreBody = "Buku tulis bergaris berisi daftar pelanggan lama RW 02. Halaman paling belakangnya robek separuh, menyisakan pesan miring: 'Waspada oknum yang bawa nama Pak RT buat minta kasbon pulsa.'",
				cosmeticId = "cangkir_bu_tini",
				cosmeticLabel = "Cangkir Kopi & Buku Paman di meja loket",
				milestoneHintId = "story_struk_pertama",
				milestoneHintText = "Buku catatan lama Paman Hendra dan cangkir kopi Bu Tini kini tersimpan di meja loketmu.",
			},
		},
		{
			id = "b1_m2_kabar_dermaga",
			chapter = 1,
			order = 2,
			code = "1.2",
			title = "Tebar Kabar Lewat Pak Darto",
			subtitle = "Buktikan loket hidup lagi kepada warga timur sungai",
			giverNpcId = "quest_pak_darto",
			blipTag = "PD",
			blipColor = Color3.fromRGB(56, 168, 212),
			requiresCompleted = { "b1_m1_kopi_bu_tini" },
			introDialogue = {
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Hahaha, kuat juga kamu jalan kaki sampai Dermaga Sungai! Enak kan angin sawah di timur kampung sini?",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Warga seberang sungai masih setengah percaya kios Pak Hendra buka lagi. Tahun lalu sempat ada kabar burung jahat yang nuduh kios Pamanmu tutup gara-gara selisih uang setoran.",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Padahal saya kenal betul Pamanmu orang jujur! Coba layani 2 warga lagi di loketmu sampai struknya beres, lalu kabari saya biar saya sebarin kabar baik ke Pasar!",
				},
			},
			steps = {
				{
					id = "layani_dua_warga",
					kind = "serve_customers",
					objectiveText = "Layani 2 pelanggan sampai serah terima struk di loketmu",
					shortObjective = "Layani 2 warga di loket",
					targetCount = 2,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
				{
					id = "lapor_pak_darto",
					kind = "talk_npc",
					objectiveText = "Kembali lapor ke Pak Darto di Dermaga Sungai",
					shortObjective = "Lapor ke Pak Darto",
					targetNpcId = "quest_pak_darto",
					waypoint = "npc",
					blipLabel = "PAK DARTO",
					dialogue = {
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Nah gitu dong! Suara printer dot-matrix loketmu sampai dipuji ibu-ibu yang barusan lewat jembatan sungai.",
						},
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Tapi hati-hati ya, barusan Mbak Rani dari Bank nitip pesan penting: oknum yang dulu sering ngerecokin Pamanmu kelihatan lagi di sekitar Alun-Alun. Temui Mbak Rani kalau sempat!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 1.2 SELESAI!",
			completeBannerSub = "Kabar loketmu menyebar sampai warga timur sungai",
			reward = {
				loreId = "lore_timur_sungai",
				loreTitle = "Desas-Desus di Dermaga Sungai",
				loreBody = "Pak Darto membantu meyakinkan warga pasar dan sawah bahwa kios mulut gang sudah buka kembali, sekaligus mengungkap bahwa Paman Hendra pernah difitnah soal selisih setoran sebelum tutup.",
				titleId = "penerus_kios_paman",
				titleLabel = "Penerus Kios Paman",
				milestoneHintId = "story_pasang_spanduk",
				milestoneHintText = "Kabar loketmu sudah menyebar sampai pasar dan dermaga timur sungai.",
			},
		},
		{
			id = "b1_m3_jejak_kasbon",
			chapter = 1,
			order = 3,
			code = "1.3",
			title = "Modus Oknum Kasbon",
			subtitle = "Cek ciri oknum ke Pak Guru & tolak modusnya di loket",
			giverNpcId = "quest_mbak_rani",
			blipTag = "MR",
			blipColor = Color3.fromRGB(36, 178, 118),
			requiresCompleted = { "b1_m2_kabar_dermaga" },
			introDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Untung kamu cepat mampir! Tadi saya lihat pria yang dulu sering bikin Pak Hendra pusing. Warga sini menjulukinya Bang Modusan.",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Modusnya selalu sama: mencatut nama pengurus RT dan maksa minta isiin pulsa kasbon duluan saat antrean ramai.",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Coba cek dulu ke Pak Guru di SD Negeri 01 karena beliau menyimpan arsip surat edaran RT asli. Habis itu jaga loketmu, kalau Bang Modusan muncul langsung tolak tegas di meja kasir!",
				},
			},
			steps = {
				{
					id = "cek_pak_guru",
					kind = "talk_npc",
					objectiveText = "Konfirmasi ciri oknum kasbon ke Pak Guru di SD Negeri 01",
					shortObjective = "Tanya Pak Guru di SD",
					targetNpcId = "quest_pak_guru",
					waypoint = "npc",
					blipLabel = "PAK GURU",
					dialogue = {
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Betul, Nak. Pak RT tidak pernah menyuruh siapa pun ambil pulsa atau bayar tagihan pakai kasbon atas nama Balai Desa.",
						},
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Ciri orangnya gampang dikenali: bicaranya mendesak dan suka berbisik bawa-bawa nama RT. Sekarang balik ke loketmu, pastikan papan BUKA, dan tolak tegas kalau dia datang!",
						},
					},
				},
				{
					id = "tolak_bang_modusan",
					kind = "reject_fraud",
					objectiveText = "Jaga loketmu dalam keadaan BUKA dan tolak tegas Bang Modusan saat dia datang",
					shortObjective = "Tolak Bang Modusan",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
					storyCustomer = {
						archetypeId = "penipu_kasbon",
						displayName = "Bang Modusan",
						greeting = "Ssst Bang, aku suruhan Pak RT! Isiin pulsa dulu ya, catat kasbon, nanti sore dibayar!",
					},
				},
			},
			completeDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Kabar Dari Warga",
					text = "Tegas banget! Bang Modusan langsung ngeloyor pergi begitu kamu tolak di depan warga. Pak RT di Balai Desa Joglo sampai ingin ketemu kamu langsung!",
				},
			},
			completeBannerTitle = "MISI 1.3 SELESAI!",
			completeBannerSub = "Stiker 'Dilarang Kasbon' terpasang di meja loket • Pak RT mengundang ke Balai",
			reward = {
				loreId = "lore_anti_kasbon",
				loreTitle = "Gagalnya Gertakan Bang Modusan",
				loreBody = "Berkat konfirmasi Pak Guru dan ketegasan di meja kasir, modus kasbon pencatut nama RT berhasil dipatahkan di hadapan antrean warga.",
				cosmeticId = "stiker_anti_kasbon",
				cosmeticLabel = "Stiker 'Dilarang Kasbon' di meja loket",
			},
		},
		{
			id = "b1_m4_rapat_balai_rt",
			chapter = 1,
			order = 4,
			code = "1.4",
			title = "Restu Balai Warga RW 02",
			subtitle = "Penutup Bab 1 • Antar salam ke Musholla & terima Piagam RW 02",
			giverNpcId = "quest_pak_rt",
			blipTag = "RT",
			blipColor = Color3.fromRGB(234, 134, 42),
			requiresCompleted = { "b1_m3_jejak_kasbon" },
			isChapterFinale = true,
			introDialogue = {
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Silakan masuk, Nak! Saya sudah dengar kabar bagus dari Bu Tini, Pak Darto, Mbak Rani, sampai Pak Guru soal pelayanan loketmu.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Warga senang kios mulut gang hidup lagi, apalagi kamu berani menolak oknum kasbon yang dulu bikin nama kios Pamanmu sempat digosipkan miring.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Pengurus RW sudah menyiapkan Piagam Loket Andalan buatmu. Sebelum saya serahkan, tolong sampaikan salam syukuran ke Ustadz Hasyim di Musholla Al-Ikhlas dulu ya!",
				},
			},
			steps = {
				{
					id = "temui_ustadz_hasyim",
					kind = "talk_npc",
					objectiveText = "Sampaikan salam Pak RT ke Ustadz Hasyim di Musholla Agung Al-Ikhlas",
					shortObjective = "Temui Ustadz Hasyim",
					targetNpcId = "quest_ustadz_hasyim",
					waypoint = "npc",
					blipLabel = "USTADZ HASYIM",
					dialogue = {
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Waalaikumsalam, Nak. Alhamdulillah, salam Pak RT saya terima. Jamaah lansia sekitar Musholla sangat terbantu sejak kiosmu buka kembali.",
						},
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Ngomong-ngomong, semalam lampu ruko tersegel di seberang gang masjid sempat menyala. Ada mobil kota berhenti dan orang-orangnya mengukur plang toko. Kembali ke Balai Desa ya, Pak RT sudah menunggu!",
						},
					},
				},
				{
					id = "terima_piagam_rt",
					kind = "talk_npc",
					objectiveText = "Kembali ke Pak RT di Balai Desa Joglo RW 02 untuk menerima Piagam",
					shortObjective = "Kembali ke Pak RT",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Atas nama warga RW 02 Kampung Harapan, saya serahkan Piagam Loket Andalan untuk kiosmu! Sekalian saya titipkan HP Meja Loket (WargaChat) supaya tetangga yang sibuk bisa titip bayar tagihan dari rumah.",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Oh iya, Mbak Rani di Bank barusan kirim kabar: waktu bongkar gudang arsip tahun lalu, dia menemukan map mutasi lama milik kios Paman Hendra. Temui Mbak Rani di Bank kapan pun kamu sempat menengok berkas itu!",
						},
					},
				},
			},
			completeBannerTitle = "BAB 1 SELESAI!",
			completeBannerSub = "Piagam RW 02 & HP WargaChat terbuka • Bab 2 terbuka di Mbak Rani [MR]",
			reward = {
				loreId = "lore_piagam_rw02",
				loreTitle = "Piagam Loket Andalan RW 02",
				loreBody = "Diserahkan langsung oleh Pak RT di Balai Desa Joglo. Di balik kabar gembira itu, lampu ruko tersegel seberang gang masjid mulai menyala pada malam hari dan Mbak Rani menemukan map arsip lama kios Paman Hendra.",
				titleId = "loket_andalan_rw02",
				titleLabel = "Loket Andalan RW 02",
				cosmeticId = "piagam_rw02",
				cosmeticLabel = "Piagam Apresiasi RW 02 di dinding loket",
				milestoneHintId = "story_go_qris",
				milestoneHintText = "Bab 2 terbuka! Kamu bebas jualan atau temui Mbak Rani [MR] di Bank Kampung Harapan.",
			},
		},
	},
}

-- ============================================================================
-- MODUL BAB 2: BAYANG-BAYANG RUKO SEBERANG (4 Misi Penuh)
-- ============================================================================
local Bab2: ChapterModule = {
	chapter = 2,
	tabId = "bab2",
	tabLabel = "Bab 2",
	title = "Bab 2: Bayang-Bayang Ruko Seberang",
	subtitle = "4 Misi Warga • Misteri Mutasi Lama & Pemilik Modal",
	status = "playable",
	synopsis = "Telusuri map arsip setoran lama bersama Mbak Rani, patahkan selebaran gelap di jam ramai sekolah, gagalkan bukti bayar tempelan Mas Sliwer, dan ungkap sosok Pak Surya di balik ruko tersegel.",
	missions = {
		{
			id = "b2_m1_arsip_bank",
			chapter = 2,
			order = 5,
			code = "2.1",
			title = "Selisih Arsip Setoran",
			subtitle = "Cocokkan daftar 14 resi lama dengan Ustadz Hasyim",
			giverNpcId = "quest_mbak_rani",
			blipTag = "MR",
			blipColor = Color3.fromRGB(36, 178, 118),
			requiresCompleted = { "b1_m4_rapat_balai_rt" },
			introDialogue = {
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Syukurlah kamu datang! Lihat map hijau dari gudang arsip tahun lalu ini: ada 14 resi listrik warga RW 02 yang disetor tunai oleh Pak Hendra sehari sebelum kiosnya tutup.",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Aneh sekali, waktu itu ada orang luar yang menyebar isu di pasar bahwa uang setoran ke-14 pelanggan ini hilang. Padahal di buku besar bank jelas tercatat LUNAS!",
				},
				{
					speaker = "Mbak Rani",
					role = "Staf Bank Kampung Harapan",
					text = "Nama-nama di resi ini kebanyakan warga sepuh sekitar Musholla. Tolong tanyakan ke Ustadz Hasyim di Musholla Al-Ikhlas, lalu kembali ke sini ya!",
				},
			},
			steps = {
				{
					id = "cocokkan_ke_ustadz",
					kind = "talk_npc",
					objectiveText = "Tanyakan daftar 14 warga lansia di resi lama kepada Ustadz Hasyim",
					shortObjective = "Tanya Ustadz Hasyim",
					targetNpcId = "quest_ustadz_hasyim",
					waypoint = "npc",
					blipLabel = "USTADZ HASYIM",
					dialogue = {
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Masyaallah, saya hafal keempat belas nama ini, Nak! Itu para lansia yang tahun lalu kesulitan bayar listrik waktu musim panen gagal.",
						},
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Waktu itu listrik mereka tahu-tahu sudah lunas tanpa ada yang tahu siapa yang membayarkan. Hanya halaman rincian buku kas Pamanmu yang hilang yang bisa menjawabnya. Sampaikan ke Mbak Rani ya!",
						},
					},
				},
				{
					id = "ambil_map_arsip",
					kind = "talk_npc",
					objectiveText = "Kembali ke Mbak Rani di Bank untuk menyimpan salinan Map Arsip",
					shortObjective = "Balik ke Mbak Rani",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Berarti dugaan kita makin kuat: Pamanmu bukan menggelapkan setoran, malah diam-diam menolong warga! Simpan Map Arsip Hijau ini di meja loketmu supaya aman.",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Ngomong-ngomong, barusan Pak Guru dari SD Negeri 01 tampak cemas mencari kamu. Katanya ada selebaran aneh beredar di kalangan wali murid!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 2.1 SELESAI!",
			completeBannerSub = "Map Arsip Hijau Bank tersimpan rapi di meja loketmu",
			reward = {
				loreId = "lore_arsip_mutasi",
				loreTitle = "Empat Belas Resi yang Lunas",
				loreBody = "Arsip resmi Bank Kampung Harapan membuktikan 14 tagihan warga lansia tahun lalu telah dibayar lunas sehari sebelum kios Paman Hendra tutup, membantah isu uang hilang yang sempat beredar.",
				cosmeticId = "map_arsip_bank",
				cosmeticLabel = "Map Arsip Hijau Bank di meja loket",
			},
		},
		{
			id = "b2_m2_antrean_sore",
			chapter = 2,
			order = 6,
			code = "2.2",
			title = "Ujian Jam Sibuk Kampung",
			subtitle = "Patahkan isu selebaran gelap dengan layanan cekatan",
			giverNpcId = "quest_pak_guru",
			blipTag = "PG",
			blipColor = Color3.fromRGB(72, 152, 224),
			requiresCompleted = { "b2_m1_arsip_bank" },
			introDialogue = {
				{
					speaker = "Pak Guru",
					role = "Guru SD Negeri 01",
					text = "Lihat kertas selebaran tanpa nama yang ditempel di pagar sekolah pagi tadi, Nak. Tulisannya menyindir loket kecil mulut gang lambat dan sering salah hitung kembalian.",
				},
				{
					speaker = "Pak Guru",
					role = "Guru SD Negeri 01",
					text = "Di bawahnya tertulis kalimat promosi: 'Tunggu hadirnya Loket Modern Seberang Jalan, cepat dan bebas antre.' Wali murid jadi bertanya-tanya.",
				},
				{
					speaker = "Pak Guru",
					role = "Guru SD Negeri 01",
					text = "Cara terbaik menjawab sindiran begini bukan dengan marah, tapi bukti nyata. Pulanglah ke loketmu, layani 2 pelanggan dengan rapi sampai tuntas, lalu tanya Bu Tini siapa yang menempel selebaran itu!",
				},
			},
			steps = {
				{
					id = "layani_jam_sibuk",
					kind = "serve_customers",
					objectiveText = "Layani 2 pelanggan dengan rapi di loketmu untuk menjawab keraguan warga",
					shortObjective = "Layani 2 warga di loket",
					targetCount = 2,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
				{
					id = "tanya_saksi_bu_tini",
					kind = "talk_npc",
					objectiveText = "Temui Bu Tini di Warung Kopi untuk melacak penyebar selebaran",
					shortObjective = "Tanya Bu Tini",
					targetNpcId = "quest_bu_tini",
					waypoint = "npc",
					blipLabel = "BU TINI",
					dialogue = {
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Wali murid SD barusan lewat warung sambil memuji struk loketmu cepat dan uang kembaliannya pas! Selebaran gelap itu langsung nggak laku.",
						},
						{
							speaker = "Bu Tini",
							role = "Pemilik Warung Kopi",
							text = "Soal siapa yang nyebar, subuh tadi saya lihat pemuda berjaket licin turun dari mobil sedan gelap dekat ruko tersegel. Ngobrol sama saya lagi sebentar ya, gerak-gerik orang itu mencurigakan banget!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 2.2 SELESAI!",
			completeBannerSub = "Gelar 'Kasir Tangan Cepat' diraih • Warga makin percaya pada loketmu",
			reward = {
				loreId = "lore_selebaran_gelap",
				loreTitle = "Selebaran Tanpa Nama di Pagar SD",
				loreBody = "Upaya menjatuhkan reputasi loket mulut gang lewat selebaran gelap gagal total setelah warga merasakan langsung pelayanan kasir yang cepat dan jujur.",
				titleId = "kasir_tangan_cepat",
				titleLabel = "Kasir Tangan Cepat",
			},
		},
		{
			id = "b2_m3_struk_editan",
			chapter = 2,
			order = 7,
			code = "2.3",
			title = "Jebakan Bukti Bayar Palsu",
			subtitle = "Lacak Mas Sliwer lewat Pak Darto & tolak jebakannya",
			giverNpcId = "quest_bu_tini",
			blipTag = "BT",
			blipColor = Color3.fromRGB(246, 188, 52),
			requiresCompleted = { "b2_m2_antrean_sore" },
			introDialogue = {
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Nah, dengar baik-baik: pemuda berjaket licin tadi sempat beli es teh di sini, tapi matanya sibuk memotret kertas struk bekas di keranjang sampah warung!",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Pak Darto yang habis angkat joran dari sungai langsung mengenali wajahnya dari pasar kota. Katanya orang itu spesialis bikin kasir loket tekor.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Cepat tanya Pak Darto di Dermaga Sungai soal modus orang itu, lalu jaga loketmu baik-baik!",
				},
			},
			steps = {
				{
					id = "tanya_ciri_mas_sliwer",
					kind = "talk_npc",
					objectiveText = "Tanyakan modus pemuda berjaket licin kepada Pak Darto di Dermaga Sungai",
					shortObjective = "Temui Pak Darto",
					targetNpcId = "quest_pak_darto",
					waypoint = "npc",
					blipLabel = "PAK DARTO",
					dialogue = {
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Oh, si jaket licin itu julukannya Mas Sliwer! Dia suka pamer gambar bukti bayar tempelan di layar HP sambil pura-pura buru-buru minta struk atau kembalian.",
						},
						{
							speaker = "Pak Darto",
							role = "Pemancing Dermaga Sungai",
							text = "Kalau kasir lengah dan asal cetak, loketmu bisa dituduh tekor dan tidak teliti! Balik ke loketmu sekarang, pastikan BUKA, dan langsung tolak tegas begitu Mas Sliwer beraksi!",
						},
					},
				},
				{
					id = "tolak_mas_sliwer",
					kind = "reject_fraud",
					objectiveText = "Jaga loketmu dalam keadaan BUKA dan tolak tegas Mas Sliwer saat dia datang",
					shortObjective = "Tolak Mas Sliwer",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
					storyCustomer = {
						archetypeId = "penipu_kasbon",
						displayName = "Mas Sliwer",
						greeting = "Mas, ini bukti bayarnya udah masuk kok di layar HP saya, cepetan cetak struknya ya saya buru-buru!",
					},
				},
			},
			completeDialogue = {
				{
					speaker = "Bu Tini",
					role = "Kabar Dari Warung Kopi",
					text = "Haha, Mas Sliwer pucat pasi waktu kamu tolak, lalu lari terbirit-birit masuk ke pintu belakang ruko tersegel! Saya kirimkan Lampu Kerja Kuningan Pamanmu yang baru selesai diservis buat meja loketmu. Pak RT juga memanggilmu ke Balai Desa!",
				},
			},
			completeBannerTitle = "MISI 2.3 SELESAI!",
			completeBannerSub = "Lampu Kerja Kuningan menyala di meja loket • Pak RT menunggu di Balai Desa",
			reward = {
				loreId = "lore_lampu_kuningan",
				loreTitle = "Jejak Lari ke Ruko Tersegel",
				loreBody = "Mas Sliwer gagal menjebak loketmu dengan bukti bayar palsu dan kepergok kabur ke halaman belakang ruko tersegel. Lampu kerja kuningan peninggalan Paman Hendra kini menerangi meja kasirmu.",
				cosmeticId = "lampu_meja_kuningan",
				cosmeticLabel = "Lampu Kerja Kuningan di meja loket",
			},
		},
		{
			id = "b2_m4_gembok_ruko",
			chapter = 2,
			order = 8,
			code = "2.4",
			title = "Saksi di Balik Ruko Tersegel",
			subtitle = "Penutup Bab 2 • Ungkap nama pemohon izin ruko seberang jalan",
			giverNpcId = "quest_pak_rt",
			blipTag = "RT",
			blipColor = Color3.fromRGB(234, 134, 42),
			requiresCompleted = { "b2_m3_struk_editan" },
			isChapterFinale = true,
			introDialogue = {
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Pas sekali kamu tiba, Nak. Siang ini meja Balai Desa kedatangan berkas permohonan buka usaha baru untuk ruko tersegel di seberang gang masjid.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Nama pemohonnya tidak asing di telinga saya, seperti pernah tercatat dalam sengketa sewa kios lama setahun silam.",
				},
				{
					speaker = "Pak RT",
					role = "Ketua RT • Balai Desa RW 02",
					text = "Tolong ambilkan catatan buku tamu RW tahun lalu yang dititip di lemari arsip Pak Guru SD Negeri 01, lalu bawa laporannya ke saya!",
				},
			},
			steps = {
				{
					id = "cek_arsip_pak_guru",
					kind = "talk_npc",
					objectiveText = "Periksa catatan sengketa sewa tahun lalu pada Pak Guru di SD Negeri 01",
					shortObjective = "Temui Pak Guru",
					targetNpcId = "quest_pak_guru",
					waypoint = "npc",
					blipLabel = "PAK GURU",
					dialogue = {
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Ketemu, Nak! Tertulis jelas di sini: setahun lalu seorang pemodal bernama Pak Surya datang menawar paksa kios mulut gang milik Paman Hendra untuk dijadikan cabang usahanya.",
						},
						{
							speaker = "Pak Guru",
							role = "Guru SD Negeri 01",
							text = "Pamanmu menolak karena tidak mau biaya admin warga kampung dinaikkan sesuka hati. Tak lama sesudah penolakan itu, muncul gosip miring soal selisih setoran! Segera laporkan ini ke Pak RT!",
						},
					},
				},
				{
					id = "lapor_finale_bab2",
					kind = "talk_npc",
					objectiveText = "Kembali ke Pak RT di Balai Desa Joglo RW 02 membawa temuan soal Pak Surya",
					shortObjective = "Lapor ke Pak RT",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Pak Surya! Pantas saja di balik terpal ruko seberang itu tadi terlihat papan baru bertuliskan 'Loket & Koperasi Terpadu Surya Mandiri'. Semuanya mulai tersambung sekarang.",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Dan ada kabar mengejutkan satu lagi: Pak Darto baru kirim pesan dari Dermaga Sungai, dia menemukan potongan kertas tua di kotak pancing titipan Pamanmu! Temui Pak Darto di Dermaga Sungai untuk melihat potongan kertas itu!",
						},
					},
				},
			},
			completeBannerTitle = "BAB 2 SELESAI!",
			completeBannerSub = "Gelar 'Penjaga Amanah Kampung' • Bab 3 terbuka di Pak Darto [PD]",
			reward = {
				loreId = "lore_bayang_pak_surya",
				loreTitle = "Sosok di Balik Terpal Ruko",
				loreBody = "Arsip RW mengungkap bahwa Pak Surya, pemodal di balik rencana pembukaan ruko 'Surya Mandiri', pernah ditolak Paman Hendra setahun lalu saat hendak membeli paksa kios mulut gang.",
				titleId = "penjaga_amanah_kampung",
				titleLabel = "Penjaga Amanah Kampung",
				milestoneHintText = "Bab 3 terbuka! Temui Pak Darto [PD] di Dermaga Sungai untuk menyibak potongan buku kas Paman.",
			},
		},
	},
}

-- ============================================================================
-- MODUL BAB 3: NAMA BAIK PAMAN HENDRA (3 Misi Penuh + Cliffhanger ke Bab 4)
-- ============================================================================
local Bab3: ChapterModule = {
	chapter = 3,
	tabId = "bab3",
	tabLabel = "Bab 3",
	title = "Bab 3: Nama Baik Paman Hendra",
	subtitle = "3 Misi Warga • Pemulihan Nama Baik & Tantangan Baru",
	status = "playable",
	synopsis = "Satukan potongan halaman robek buku kas Paman Hendra, hadapi gertakan terakhir di depan antrean warga sebelum pengumuman resmi Balai Desa, dan terima amplop misterius berkunci RK-02 yang membuka jalan ke Bab 4.",
	missions = {
		{
			id = "b3_m1_halaman_robek",
			chapter = 3,
			order = 9,
			code = "3.1",
			title = "Potongan Buku Kas Lama",
			subtitle = "Cocokkan kertas robek dari kotak pancing Paman ke Bank & Musholla",
			giverNpcId = "quest_pak_darto",
			blipTag = "PD",
			blipColor = Color3.fromRGB(56, 168, 212),
			requiresCompleted = { "b2_m4_gembok_ruko" },
			introDialogue = {
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Sini, lihat apa yang saya temukan di dasar kotak kail tua milik Pamanmu! Waktu saya bersihkan karatnya, ada lipatan kertas bergaris yang terbungkus plastik rapat.",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Pinggiran sobekannya persis jodoh sama halaman belakang Buku Catatan Paman yang kamu simpan di meja loket sejak Bab 1!",
				},
				{
					speaker = "Pak Darto",
					role = "Pemancing Dermaga Sungai",
					text = "Di kertas ini ada angka tabungan pribadi Pamanmu dan 14 nomor pelanggan. Cepat bawa ke Mbak Rani di Bank buat dicocokkan sama arsip mutasi resmi!",
				},
			},
			steps = {
				{
					id = "verifikasi_mbak_rani",
					kind = "talk_npc",
					objectiveText = "Cocokkan potongan halaman buku kas Paman pada Mbak Rani di Bank Kampung Harapan",
					shortObjective = "Verifikasi ke Mbak Rani",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Ya ampun... angkanya cocok sampai rupiah terakhir! Tanggal penarikan tabungan pribadi Pak Hendra sama persis dengan jam pelunasan 14 resi listrik lansia itu!",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Pamanmu merobek halamannya sendiri supaya tidak ada warga lansia yang merasa berutang budi, meski beliau malah difitnah tekor oleh pesaingnya. Segera tunjukkan bukti utuh ini ke Ustadz Hasyim!",
						},
					},
				},
				{
					id = "saksi_ustadz_hasyim",
					kind = "talk_npc",
					objectiveText = "Bawa bukti pelunasan tabungan Paman kepada Ustadz Hasyim di Musholla Al-Ikhlas",
					shortObjective = "Temui Ustadz Hasyim",
					targetNpcId = "quest_ustadz_hasyim",
					waypoint = "npc",
					blipLabel = "USTADZ HASYIM",
					dialogue = {
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Alhamdulillah, akhirnya terang benderang! Kebaikan yang disembunyikan rapat-rapat oleh Pamanmu kini berbicara sendiri membela kehormatannya.",
						},
						{
							speaker = "Ustadz Hasyim",
							role = "Pengurus Musholla Al-Ikhlas",
							text = "Warga Musholla sudah mengukir Plakat Kayu 'Kios Jujur Paman Hendra' untuk dinding loketmu. Ngobrol lagi dengan saya begitu siap ya, kita kawal pengumuman resminya ke Balai Desa!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 3.1 SELESAI!",
			completeBannerSub = "Plakat Kayu 'Kios Jujur Paman Hendra' terpasang di dinding loketmu",
			reward = {
				loreId = "lore_halaman_robek_utuh",
				loreTitle = "Rahasia Halaman yang Dirobek",
				loreBody = "Potongan kertas dari kotak pancing Pak Darto menyatu sempurna dengan Buku Catatan Paman: Paman Hendra melunasi tagihan 14 warga lansia memakai tabungannya sendiri dan merobek halamannya agar sedekahnya tidak diketahui orang.",
				cosmeticId = "plakat_nama_baik_paman",
				cosmeticLabel = "Plakat Kayu 'Kios Jujur Paman Hendra' di dinding loket",
			},
		},
		{
			id = "b3_m2_sidang_warga",
			chapter = 3,
			order = 10,
			code = "3.2",
			title = "Pembuktian di Depan Antrean",
			subtitle = "Usir penagih gadungan, layani warga, & pulihkan nama Paman di Balai Desa",
			giverNpcId = "quest_ustadz_hasyim",
			blipTag = "UH",
			blipColor = Color3.fromRGB(48, 174, 114),
			requiresCompleted = { "b3_m1_halaman_robek" },
			introDialogue = {
				{
					speaker = "Ustadz Hasyim",
					role = "Pengurus Musholla Al-Ikhlas",
					text = "Nak, kabar bahwa bukti kejujuran Pamanmu sudah utuh rupanya terdengar sampai ke pihak seberang jalan. Mereka mulai panik sebelum rapat pengumuman di Balai Desa dimulai.",
				},
				{
					speaker = "Ustadz Hasyim",
					role = "Pengurus Musholla Al-Ikhlas",
					text = "Tadi ada pria berbadan besar bernama Bang Gertak berjalan menuju loketmu sambil koar-koar mau menagih 'tunggakan lama' palsu supaya antrean warga bubar.",
				},
				{
					speaker = "Ustadz Hasyim",
					role = "Pengurus Musholla Al-Ikhlas",
					text = "Kembalilah ke loketmu! Tolak gertakannya tanpa ragu, layani 2 warga berikutnya dengan tenang sebagai bukti loketmu tak tergoyahkan, lalu hadiri pengumuman Pak RT di Balai Desa!",
				},
			},
			steps = {
				{
					id = "tolak_bang_gertak",
					kind = "reject_fraud",
					objectiveText = "Jaga loketmu dalam keadaan BUKA dan tolak tegas Bang Gertak saat dia menggertak",
					shortObjective = "Tolak Bang Gertak",
					targetCount = 1,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
					storyCustomer = {
						archetypeId = "penipu_kasbon",
						displayName = "Bang Gertak",
						greeting = "Heh kasir baru! Kios pamanmu ini masih punya tunggakan lama, sini setor pulsa sama kas laci sekarang kalau nggak mau malu!",
					},
				},
				{
					id = "layani_warga_saksi",
					kind = "serve_customers",
					objectiveText = "Layani 2 pelanggan dengan tenang di depan antrean warga setelah Bang Gertak pergi",
					shortObjective = "Layani 2 warga di loket",
					targetCount = 2,
					waypoint = "own_plot",
					blipLabel = "LOKETMU",
				},
				{
					id = "pengumuman_balai_rt",
					kind = "talk_npc",
					objectiveText = "Hadiri pengumuman pemulihan nama baik Paman Hendra pada Pak RT di Balai Desa",
					shortObjective = "Temui Pak RT di Balai",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Di hadapan seluruh pengurus RW 02, saya nyatakan hari ini nama baik Bapak Hendra bersih seratus persen! Warga kampung bertepuk tangan bangga melihat ketegasanmu di loket tadi!",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Eh, tunggu sebentar... Bu Tini barusan menitip pesan lewat kurir desa: ada dua pucuk surat yang baru saja tiba untukmu di Warung Kopi, salah satunya tampak ganjil. Segera temui Bu Tini ya!",
						},
					},
				},
			},
			completeBannerTitle = "MISI 3.2 SELESAI!",
			completeBannerSub = "Nama baik Paman Hendra pulih di RW 02 • Bu Tini memegang surat misterius",
			reward = {
				loreId = "lore_pemulihan_nama_paman",
				loreTitle = "Tepuk Tangan di Balai Desa Joglo",
				loreBody = "Setelah Bang Gertak terusir di hadapan antrean warga, Pak RT secara resmi membersihkan nama baik Paman Hendra di Balai Desa RW 02.",
				titleId = "kebanggaan_kampung_harapan",
				titleLabel = "Kebanggaan Kampung Harapan",
			},
		},
		{
			id = "b3_m3_amplop_seberang_jalan",
			chapter = 3,
			order = 11,
			code = "3.3",
			title = "Surat Tanpa Perangko",
			subtitle = "Akhir Musim 1 • Kunci Kuningan RK-02 & bayang perang tarif Bab 4",
			giverNpcId = "quest_bu_tini",
			blipTag = "BT",
			blipColor = Color3.fromRGB(246, 188, 52),
			requiresCompleted = { "b3_m2_sidang_warga" },
			isChapterFinale = true,
			isSeasonCliffhanger = true,
			introDialogue = {
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Selamat ya, Nak! Ini surat pos resmi dari Pamanmu di kota. Beliau menulis betapa leganya mendengar kabar dari Pak RT, dan mempercayakan masa depan kios sepenuhnya di tanganmu.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Tapi... ada satu amplop cokelat lagi tanpa perangko yang diselipkan seseorang di kolong pintu warung subuh tadi, khusus ditujukan buat 'Kasir Kios Mulut Gang'.",
				},
				{
					speaker = "Bu Tini",
					role = "Pemilik Warung Kopi",
					text = "Isinya berat: sebatang kunci kuningan tua bertuliskan kode RK-02 dan selembar kartu ketikan rapi! Coba bawa ke Mbak Rani di Bank, dia paling hafal kode loker aset kampung!",
				},
			},
			steps = {
				{
					id = "periksa_kunci_ke_rani",
					kind = "talk_npc",
					objectiveText = "Periksakan kunci kuningan RK-02 & kartu tanpa perangko kepada Mbak Rani di Bank",
					shortObjective = "Bawa kunci ke Mbak Rani",
					targetNpcId = "quest_mbak_rani",
					waypoint = "npc",
					blipLabel = "MBAK RANI",
					dialogue = {
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Tunggu dulu... kode RK-02 di kunci kuningan ini adalah nomor kavling lama Ruko Koperasi Warga di seberang gang masjid yang tersegel lima tahun lalu!",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Dan baca isi kartunya: 'Selamat atas tepuk tangan warga RW 02. Nikmati minggu tenangmu. Pekan depan terpal Ruko RK-02 dibuka, Loket Terpadu Surya Mandiri melayani semua tagihan dengan biaya admin Rp0. Mari lihat berapa lama kios kecil Hendra bertahan. Tertanda: S.'",
						},
						{
							speaker = "Mbak Rani",
							role = "Staf Bank Kampung Harapan",
							text = "Ini tantangan perang tarif terbuka dari Pak Surya! Cepat tunjukkan kunci RK-02 dan kartu ini ke Pak RT di Balai Desa!",
						},
					},
				},
				{
					id = "siaga_bab4_pak_rt",
					kind = "talk_npc",
					objectiveText = "Serahkan laporan tantangan Pak Surya & kunci RK-02 kepada Pak RT di Balai Desa",
					shortObjective = "Temui Pak RT di Balai",
					targetNpcId = "quest_pak_rt",
					waypoint = "npc",
					blipLabel = "PAK RT",
					dialogue = {
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Admin Rp0 untuk mematikan usaha warga kecil, lalu memonopoli koperasi kampung... persis cara Pak Surya di kecamatan sebelah! Dan entah bagaimana dia memegang duplikat kunci RK-02.",
						},
						{
							speaker = "Pak RT",
							role = "Ketua RT • Balai Desa RW 02",
							text = "Simpan Kotak Kunci RK-02 dan surat tantangan ini di meja loketmu, Nak. Nama baik Paman Hendra sudah kita menangkan hari ini, tapi badai sesungguhnya baru akan dimulai saat terpal ruko itu dibuka!",
						},
						{
							speaker = "Pak RT",
							role = "Akhir Musim 1 - Bersambung ke Bab 4",
							text = "Teruskan usahamu, perkuat loket dan kepercayaan pelangganmu. Begitu pintu Ruko Surya Mandiri dibuka pekan depan, satu Kampung Harapan berdiri di belakangmu!",
						},
					},
				},
			},
			completeBannerTitle = "AKHIR MUSIM 1 • BERSAMBUNG KE BAB 4",
			completeBannerSub = "Kotak Kunci RK-02 tersimpan di meja loket • Badai Ruko Seberang segera dimulai",
			reward = {
				loreId = "lore_cliffhanger_rk02",
				loreTitle = "Kunci RK-02 & Tantangan Admin Rp0",
				loreBody = "Tepat setelah nama baik Paman Hendra pulih, sepucuk amplop tanpa perangko berisi kunci kuningan RK-02 dan pesan berinisial 'S.' tiba: Pak Surya siap membuka Ruko Surya Mandiri di seberang jalan dengan perang tarif admin Rp0. Kisah berlanjut ke Bab 4!",
				titleId = "pemegang_kunci_rk02",
				titleLabel = "Pemegang Kunci RK-02",
				cosmeticId = "kotak_kunci_rk02",
				cosmeticLabel = "Kotak Kunci RK-02 & Amplop Tantangan di meja loket",
				milestoneHintText = "Akhir Musim 1 - Bersambung ke Bab 4! Kamu bebas terus mengembangkan loket sambil menanti terbukanya Ruko RK-02.",
			},
		},
	},
}

-- ============================================================================
-- PERAKITAN MODULAR BAB (Tambahkan Bab4 di daftar ini pada update berikutnya)
-- ============================================================================
local CHAPTER_MODULES: { ChapterModule } = {
	Bab1,
	Bab2,
	Bab3,
}

local MISSIONS: { MissionDef } = {}
local MISSION_BY_ID: { [string]: MissionDef } = {}
local CHAPTERS: { ChapterDef } = {}
local CHAPTER_BY_NUM: { [number]: ChapterDef } = {}

for _, chMod in ipairs(CHAPTER_MODULES) do
	local mIds: { string } = {}
	for _, m in ipairs(chMod.missions) do
		table.insert(MISSIONS, m)
		MISSION_BY_ID[m.id] = m
		table.insert(mIds, m.id)
	end
	local chDef: ChapterDef = {
		chapter = chMod.chapter,
		tabId = chMod.tabId,
		tabLabel = chMod.tabLabel,
		title = chMod.title,
		subtitle = chMod.subtitle,
		status = chMod.status,
		synopsis = chMod.synopsis,
		missionIds = mIds,
	}
	table.insert(CHAPTERS, chDef)
	CHAPTER_BY_NUM[chDef.chapter] = chDef
end

StoryConfig.ChapterModules = CHAPTER_MODULES
StoryConfig.Chapters = CHAPTERS
StoryConfig.ChapterByNumber = CHAPTER_BY_NUM
StoryConfig.Missions = MISSIONS
StoryConfig.MissionById = MISSION_BY_ID

StoryConfig.Titles = {
	penerus_kios_paman = "Penerus Kios Paman",
	loket_andalan_rw02 = "Loket Andalan RW 02",
	kasir_tangan_cepat = "Kasir Tangan Cepat",
	penjaga_amanah_kampung = "Penjaga Amanah Kampung",
	kebanggaan_kampung_harapan = "Kebanggaan Kampung Harapan",
	pemegang_kunci_rk02 = "Pemegang Kunci RK-02",
}

StoryConfig.TitlePriorityOrder = {
	"pemegang_kunci_rk02",
	"kebanggaan_kampung_harapan",
	"penjaga_amanah_kampung",
	"kasir_tangan_cepat",
	"loket_andalan_rw02",
	"penerus_kios_paman",
}

StoryConfig.Cosmetics = {
	cangkir_bu_tini = "Cangkir Kopi & Buku Paman",
	stiker_anti_kasbon = "Stiker Dilarang Kasbon",
	piagam_rw02 = "Piagam Apresiasi RW 02",
	map_arsip_bank = "Map Arsip Hijau Bank",
	lampu_meja_kuningan = "Lampu Kerja Kuningan",
	plakat_nama_baik_paman = "Plakat Kios Jujur Paman Hendra",
	kotak_kunci_rk02 = "Kotak Kunci Kuningan RK-02",
}

-- ============================================================================
-- FONDASI EKSTENSI BAB 4+: CAST REGISTRY, RELATIONSHIPS, & CONFLICT SEEDS
-- ============================================================================
StoryConfig.CastRegistry = {
	quest_bu_tini = {
		id = "quest_bu_tini",
		displayName = "Bu Tini",
		presence = "world_npc",
		roleTitle = "Pemilik Warung Kopi",
		affiliation = "Warung Kopi Mulut Gang",
		bio = "Sahabat ngopi pagi Paman Hendra yang menyimpan buku catatan lama dan selalu paling cepat menangkap gerak-gerik orang asing di jalan utama.",
		debutChapter = 1,
	},
	quest_mbak_rani = {
		id = "quest_mbak_rani",
		displayName = "Mbak Rani",
		presence = "world_npc",
		roleTitle = "Staf Bank Kampung Harapan",
		affiliation = "Bank Kampung Harapan",
		bio = "Mantan murid SD Pak Guru yang kini mengurus mutasi setoran dan penukaran pecahan kecil loket warga RW 02.",
		debutChapter = 1,
	},
	quest_pak_darto = {
		id = "quest_pak_darto",
		displayName = "Pak Darto",
		presence = "world_npc",
		roleTitle = "Pemancing Dermaga Sungai",
		affiliation = "Warga Timur Sungai & Pasar",
		bio = "Teman memancing Paman Hendra yang menghubungkan kabar loket mulut gang ke warga pasar serta menyimpan kotak pancing tua milik Paman.",
		debutChapter = 1,
	},
	quest_pak_guru = {
		id = "quest_pak_guru",
		displayName = "Pak Guru",
		presence = "world_npc",
		roleTitle = "Guru SD Negeri 01",
		affiliation = "SD Negeri 01 Kampung Harapan",
		bio = "Pendidik senior kampung yang rajin mengarsipkan surat edaran resmi dan buku tamu sengketa RW.",
		debutChapter = 1,
	},
	quest_ustadz_hasyim = {
		id = "quest_ustadz_hasyim",
		displayName = "Ustadz Hasyim",
		presence = "world_npc",
		roleTitle = "Pengurus Musholla Al-Ikhlas",
		affiliation = "Musholla Agung Al-Ikhlas",
		bio = "Tokoh panutan warga dan pelindung jamaah lansia yang menjadi saksi ketulusan diam-diam Paman Hendra.",
		debutChapter = 1,
	},
	quest_pak_rt = {
		id = "quest_pak_rt",
		displayName = "Pak RT",
		presence = "world_npc",
		roleTitle = "Ketua RT • Balai Desa RW 02",
		affiliation = "Balai Desa Joglo RW 02",
		bio = "Pemimpin warga RW 02 yang berhati-hati menimbang izin ruko baru demi melindungi usaha kecil warga kampung.",
		debutChapter = 1,
	},
	paman_hendra = {
		id = "paman_hendra",
		displayName = "Paman Hendra",
		presence = "offscreen_anchor",
		roleTitle = "Pendiri Kios Listrik Mulut Gang",
		affiliation = "Keluarga Pemain",
		bio = "Perintis loket pertama RW 02 yang menalangi tagihan 14 lansia dari tabungannya sendiri sebelum pindah ke kota dan menitipkan kunci kios kepada pemain.",
		debutChapter = 1,
	},
	pak_surya = {
		id = "pak_surya",
		displayName = "Pak Surya ('S.')",
		presence = "offscreen_anchor",
		roleTitle = "Pemodal Loket & Koperasi Surya Mandiri",
		affiliation = "Ruko Tersegel RK-02 Seberang Gang Masjid",
		bio = "Pemodal luar yang pernah ditolak saat menawar paksa kios Paman Hendra, kini bersiap membuka Ruko RK-02 dengan strategi perang tarif admin Rp0 di Bab 4.",
		debutChapter = 2,
	},
	bang_modusan = {
		id = "bang_modusan",
		displayName = "Bang Modusan",
		presence = "story_customer",
		roleTitle = "Oknum Kasbon Pencatut RT",
		affiliation = "Pengganggu Lepas",
		bio = "Penipu receh yang suka membisikkan nama pengurus RT untuk meminta kasbon pulsa di tengah antrean ramai.",
		debutChapter = 1,
	},
	mas_sliwer = {
		id = "mas_sliwer",
		displayName = "Mas Sliwer",
		presence = "story_customer",
		roleTitle = "Pemalsu Tangkapan Bukti Bayar",
		affiliation = "Suruhan Ruko Seberang",
		bio = "Pemuda berjaket licin yang memotret struk bekas untuk menjebak kasir loket dan kepergok kabur ke halaman belakang Ruko RK-02.",
		debutChapter = 2,
	},
	bang_gertak = {
		id = "bang_gertak",
		displayName = "Bang Gertak",
		presence = "story_customer",
		roleTitle = "Penagih Tunggakan Gadungan",
		affiliation = "Suruhan Pak Surya",
		bio = "Penggertak berbadan besar yang dikirim menjelang sidang Balai Desa untuk mengacaukan antrean loket pemain.",
		debutChapter = 3,
	},
} :: { [string]: CastEntry }

StoryConfig.Relationships = {
	{
		fromId = "paman_hendra",
		toId = "quest_bu_tini",
		relation = "sahabat_lama",
		notes = "Menitipkan Buku Catatan Pelanggan Lama di Warung Kopi Bu Tini sebelum pindah ke kota.",
	},
	{
		fromId = "paman_hendra",
		toId = "quest_pak_darto",
		relation = "kawan_pancing",
		notes = "Menitipkan kotak umpan tua yang ternyata menyimpan potongan halaman robek buku kas asli.",
	},
	{
		fromId = "quest_pak_guru",
		toId = "quest_mbak_rani",
		relation = "guru_dan_mantan_murid",
		notes = "Saling mencocokkan arsip buku tamu RW dan mutasi Bank Kampung Harapan.",
	},
	{
		fromId = "pak_surya",
		toId = "paman_hendra",
		relation = "pesaing_lama",
		notes = "Tawaran paksa Pak Surya membeli kios mulut gang tahun lalu ditolak Paman Hendra demi menjaga tarif warga tetap wajar.",
	},
	{
		fromId = "pak_surya",
		toId = "mas_sliwer",
		relation = "pemberi_order_gelap",
		notes = "Mas Sliwer menyebar selebaran gelap di SD dan kabur ke pintu belakang Ruko RK-02 setelah ditolak pemain.",
	},
	{
		fromId = "pak_surya",
		toId = "quest_pak_rt",
		relation = "pemohon_izin_ruko",
		notes = "Mengajukan pembukaan Ruko RK-02 bernama Surya Mandiri sambil mengirim tantangan perang tarif admin Rp0.",
	},
} :: { RelationshipEdge }

StoryConfig.ConflictSeeds = {
	{
		id = "seed_halaman_robek_paman",
		plantedInMissionId = "b1_m1_kopi_bu_tini",
		payoffStatus = "resolved_season1",
		summary = "Halaman belakang Buku Catatan Paman robek separuh dan sempat memicu fitnah selisih uang setoran 14 warga lansia.",
		bab4Hook = "Keteladanan Paman Hendra menjadi modal kepercayaan utama warga RW 02 saat menghadapi promo agresif Pak Surya.",
	},
	{
		id = "seed_ruko_tersegel_rk02",
		plantedInMissionId = "b1_m4_rapat_balai_rt",
		payoffStatus = "active_cliffhanger_bab4",
		summary = "Lampu ruko tersegel seberang gang masjid menyala malam-malam, lalu terungkap milik koperasi lama berkode kavling RK-02 yang diklaim Pak Surya.",
		bab4Hook = "Bab 4 akan membongkar bagaimana Pak Surya memperoleh duplikat kunci RK-02 dan hak sewa koperasi desa lima tahun silam.",
	},
	{
		id = "seed_perang_tarif_admin_nol",
		plantedInMissionId = "b3_m3_amplop_seberang_jalan",
		payoffStatus = "active_cliffhanger_bab4",
		summary = "Surat tanpa perangko berinisial 'S.' menantang loket pemain dengan promo biaya admin Rp0 di Ruko Surya Mandiri pekan depan.",
		bab4Hook = "Bab 4 mempertemukan kualitas layanan tulus & kecepatan loket pemain melawan bakar uang sementara milik Loket Terpadu Surya Mandiri.",
	},
	{
		id = "seed_jaringan_oknum_seberang",
		plantedInMissionId = "b2_m3_struk_editan",
		payoffStatus = "active_cliffhanger_bab4",
		summary = "Mas Sliwer dan Bang Gertak terbukti bukan penipu tunggal, melainkan suruhan yang berlindung di balik halaman Ruko RK-02.",
		bab4Hook = "Bab 4 menghadirkan modus gangguan baru serta pilihan apakah mantan pesuruh lokal akan berbalik menjadi saksi bagi RW 02.",
	},
} :: { ConflictSeed }

-- ============================================================================
-- HELPER KUERI CERITA & VALIDASI GRAF OTOMATIS
-- ============================================================================
function StoryConfig.getNpc(npcId: string): QuestNpcSpec?
	if typeof(npcId) ~= "string" then
		return nil
	end
	return NPCS[npcId]
end

function StoryConfig.getMission(missionId: string): MissionDef?
	if typeof(missionId) ~= "string" then
		return nil
	end
	return MISSION_BY_ID[missionId]
end

function StoryConfig.getStep(missionId: string, stepIndex: number): MissionStep?
	local m = StoryConfig.getMission(missionId)
	if not m then
		return nil
	end
	return m.steps[stepIndex]
end

function StoryConfig.getChapter(chapterNum: number): ChapterDef?
	return CHAPTER_BY_NUM[chapterNum]
end

function StoryConfig.getChapterMissions(chapterNum: number): { MissionDef }
	local out: { MissionDef } = {}
	local ch = CHAPTER_BY_NUM[chapterNum]
	if not ch then
		return out
	end
	for _, mId in ipairs(ch.missionIds) do
		local m = MISSION_BY_ID[mId]
		if m then
			table.insert(out, m)
		end
	end
	return out
end

function StoryConfig.isChapterComplete(chapterNum: number, completedMissions: { [string]: boolean }?): boolean
	if typeof(completedMissions) ~= "table" then
		return false
	end
	local ch = CHAPTER_BY_NUM[chapterNum]
	if not ch or #ch.missionIds == 0 then
		return false
	end
	for _, mId in ipairs(ch.missionIds) do
		if completedMissions[mId] ~= true then
			return false
		end
	end
	return true
end

function StoryConfig.isBab1Complete(completedMissions: { [string]: boolean }?): boolean
	return StoryConfig.isChapterComplete(1, completedMissions)
end

function StoryConfig.isSeason1Complete(completedMissions: { [string]: boolean }?): boolean
	for _, ch in ipairs(CHAPTERS) do
		if not StoryConfig.isChapterComplete(ch.chapter, completedMissions) then
			return false
		end
	end
	return #CHAPTERS > 0
end

-- Menghitung bab aktif pemain secara deterministik dari daftar misi yang sudah selesai
-- (tanpa mereset progres pemain yang sedang di tengah Bab 1, Bab 2, atau Bab 3).
function StoryConfig.computeCurrentChapter(completedMissions: { [string]: boolean }?, activeMissionId: string?): number
	if typeof(activeMissionId) == "string" and activeMissionId ~= "" then
		local activeM = MISSION_BY_ID[activeMissionId]
		if activeM then
			return activeM.chapter
		end
	end
	local done = if typeof(completedMissions) == "table" then completedMissions else {}
	local highestChapter = 1
	for _, ch in ipairs(CHAPTERS) do
		if not StoryConfig.isChapterComplete(ch.chapter, done) then
			return ch.chapter
		end
		highestChapter = ch.chapter
	end
	return highestChapter
end

function StoryConfig.getNpcIdleText(npcId: string, completedMissions: { [string]: boolean }?): string
	local spec = StoryConfig.getNpc(npcId)
	if not spec then
		return ""
	end
	if StoryConfig.isSeason1Complete(completedMissions) then
		return spec.idleAfterSeason1
	elseif StoryConfig.isChapterComplete(2, completedMissions) then
		return spec.idleAfterBab2
	elseif StoryConfig.isChapterComplete(1, completedMissions) then
		return spec.idleAfterBab1
	end
	return spec.idleDuringBab1
end

function StoryConfig.getBestUnlockedTitleLabel(unlockedTitles: { [string]: boolean }?): string
	if typeof(unlockedTitles) == "table" then
		for _, tId in ipairs(StoryConfig.TitlePriorityOrder) do
			if unlockedTitles[tId] == true and StoryConfig.Titles[tId] then
				return "Gelar: " .. StoryConfig.Titles[tId]
			end
		end
	end
	return "Pendatang Baru Kampung"
end

function StoryConfig.getAvailableMissionIds(
	prologueDone: boolean,
	activeMissionId: string,
	completedMissions: { [string]: boolean }?
): { string }
	local out: { string } = {}
	if not prologueDone or activeMissionId ~= "" then
		return out
	end
	local done = completedMissions or {}
	for _, m in ipairs(MISSIONS) do
		if done[m.id] ~= true then
			local ready = true
			for _, reqId in ipairs(m.requiresCompleted) do
				if done[reqId] ~= true then
					ready = false
					break
				end
			end
			if ready then
				table.insert(out, m.id)
			end
		end
	end
	return out
end

-- Pemeriksa konsistensi terprogram untuk seluruh graf cerita (bab, prasyarat DAG, NPC, langkah, reward, cliffhanger).
function StoryConfig.validateGraph(): (boolean, { string }, { [string]: any })
	local errors: { string } = {}
	local seenMissionIds: { [string]: boolean } = {}
	local seenCodes: { [string]: boolean } = {}
	local seenLoreIds: { [string]: boolean } = {}
	local cliffhangerCount = 0

	if #CHAPTERS < 3 then
		table.insert(errors, "Jumlah bab playable kurang dari 3")
	end

	for idx, ch in ipairs(CHAPTERS) do
		if ch.chapter ~= idx then
			table.insert(errors, string.format("Nomor bab tidak berurutan pada indeks %d (dapat %s)", idx, tostring(ch.chapter)))
		end
		if (ch :: any).status ~= "playable" then
			table.insert(errors, string.format("Bab %d bukan status playable", ch.chapter))
		end
		if #ch.missionIds == 0 then
			table.insert(errors, string.format("Bab %d tidak memiliki misi", ch.chapter))
		end
	end

	for idx, m in ipairs(MISSIONS) do
		if seenMissionIds[m.id] then
			table.insert(errors, "Duplikasi mission.id: " .. tostring(m.id))
		end
		seenMissionIds[m.id] = true

		if seenCodes[m.code] then
			table.insert(errors, "Duplikasi mission.code: " .. tostring(m.code))
		end
		seenCodes[m.code] = true

		if m.order ~= idx then
			table.insert(errors, string.format("Urutan order misi %s (%d) tidak sama dengan indeks %d", m.id, m.order, idx))
		end

		if not CHAPTER_BY_NUM[m.chapter] then
			table.insert(errors, string.format("Misi %s merujuk bab tidak valid: %s", m.id, tostring(m.chapter)))
		end

		if not NPCS[m.giverNpcId] then
			table.insert(errors, string.format("Misi %s merujuk giverNpcId tidak dikenal: %s", m.id, tostring(m.giverNpcId)))
		end

		if #m.introDialogue == 0 then
			table.insert(errors, string.format("Misi %s tidak memiliki introDialogue", m.id))
		end

		if #m.steps == 0 then
			table.insert(errors, string.format("Misi %s tidak memiliki langkah (steps)", m.id))
		end

		for sIdx, st in ipairs(m.steps) do
			if st.kind == "talk_npc" then
				if not st.targetNpcId or not NPCS[st.targetNpcId] then
					table.insert(errors, string.format("Misi %s step %d talk_npc memiliki targetNpcId tidak valid", m.id, sIdx))
				end
				if st.waypoint ~= "npc" then
					table.insert(errors, string.format("Misi %s step %d talk_npc wajib waypoint='npc'", m.id, sIdx))
				end
				if not st.dialogue or #st.dialogue == 0 then
					table.insert(errors, string.format("Misi %s step %d talk_npc tidak memiliki dialog", m.id, sIdx))
				end
			elseif st.kind == "serve_customers" then
				if not st.targetCount or st.targetCount < 1 then
					table.insert(errors, string.format("Misi %s step %d serve_customers wajib targetCount >= 1", m.id, sIdx))
				end
				if st.waypoint ~= "own_plot" then
					table.insert(errors, string.format("Misi %s step %d serve_customers wajib waypoint='own_plot'", m.id, sIdx))
				end
			elseif st.kind == "reject_fraud" then
				if not st.storyCustomer or st.storyCustomer.archetypeId == "" or st.storyCustomer.displayName == "" then
					table.insert(errors, string.format("Misi %s step %d reject_fraud wajib punya storyCustomer lengkap", m.id, sIdx))
				end
				if st.waypoint ~= "own_plot" then
					table.insert(errors, string.format("Misi %s step %d reject_fraud wajib waypoint='own_plot'", m.id, sIdx))
				end
			else
				table.insert(errors, string.format("Misi %s step %d memiliki kind tidak dikenal: %s", m.id, sIdx, tostring(st.kind)))
			end
		end

		if not m.reward or m.reward.loreId == "" or m.reward.loreTitle == "" or m.reward.loreBody == "" then
			table.insert(errors, string.format("Misi %s memiliki reward lore tidak lengkap", m.id))
		else
			if seenLoreIds[m.reward.loreId] then
				table.insert(errors, "Duplikasi loreId: " .. m.reward.loreId)
			end
			seenLoreIds[m.reward.loreId] = true
		end

		if m.reward and m.reward.titleId and not StoryConfig.Titles[m.reward.titleId] then
			table.insert(errors, string.format("Misi %s merujuk titleId tidak terdaftar: %s", m.id, m.reward.titleId))
		end
		if m.reward and m.reward.cosmeticId and not StoryConfig.Cosmetics[m.reward.cosmeticId] then
			table.insert(errors, string.format("Misi %s merujuk cosmeticId tidak terdaftar: %s", m.id, m.reward.cosmeticId))
		end

		if m.isSeasonCliffhanger == true then
			cliffhangerCount += 1
		end
	end

	-- Cek prasyarat ada dan bebas siklus / yatim dengan simulasi penyelesaian dari awal sampai akhir
	for _, m in ipairs(MISSIONS) do
		for _, reqId in ipairs(m.requiresCompleted) do
			if not MISSION_BY_ID[reqId] then
				table.insert(errors, string.format("Misi %s bergantung pada prasyarat tidak dikenal: %s", m.id, tostring(reqId)))
			end
		end
	end

	local simDone: { [string]: boolean } = {}
	local simWalkOrder: { string } = {}
	local maxPasses = #MISSIONS + 2
	for _ = 1, maxPasses do
		local avail = StoryConfig.getAvailableMissionIds(true, "", simDone)
		if #avail == 0 then
			break
		end
		for _, nextId in ipairs(avail) do
			simDone[nextId] = true
			table.insert(simWalkOrder, nextId)
		end
	end

	if #simWalkOrder ~= #MISSIONS then
		table.insert(
			errors,
			string.format("Graf prasyarat macet/siklus: hanya %d dari %d misi dapat dicapai dari Prolog", #simWalkOrder, #MISSIONS)
		)
	end

	local lastMission = MISSIONS[#MISSIONS]
	if not lastMission or lastMission.isSeasonCliffhanger ~= true then
		table.insert(errors, "Misi penutup Musim 1 wajib bertanda isSeasonCliffhanger = true")
	end
	if cliffhangerCount ~= 1 then
		table.insert(errors, string.format("Tepat 1 misi wajib bertanda isSeasonCliffhanger, ditemukan %d", cliffhangerCount))
	end

	-- Cek CastRegistry, Relationships, dan ConflictSeeds
	for _, edge in ipairs(StoryConfig.Relationships) do
		if not StoryConfig.CastRegistry[edge.fromId] then
			table.insert(errors, "Relationships.fromId tidak ada di CastRegistry: " .. tostring(edge.fromId))
		end
		if not StoryConfig.CastRegistry[edge.toId] then
			table.insert(errors, "Relationships.toId tidak ada di CastRegistry: " .. tostring(edge.toId))
		end
	end

	local activeHooks = 0
	for _, seed in ipairs(StoryConfig.ConflictSeeds) do
		if not MISSION_BY_ID[seed.plantedInMissionId] then
			table.insert(errors, "ConflictSeed merujuk misi tidak dikenal: " .. tostring(seed.plantedInMissionId))
		end
		if seed.payoffStatus == "active_cliffhanger_bab4" then
			activeHooks += 1
		end
	end
	if activeHooks < 2 then
		table.insert(errors, "ConflictSeeds wajib memiliki minimal 2 benih aktif menuju Bab 4")
	end

	return #errors == 0, errors, {
		chapterCount = #CHAPTERS,
		missionCount = #MISSIONS,
		reachableCount = #simWalkOrder,
		castCount = (function()
			local n = 0
			for _ in pairs(StoryConfig.CastRegistry) do
				n += 1
			end
			return n
		end)(),
		relationshipCount = #StoryConfig.Relationships,
		conflictSeedCount = #StoryConfig.ConflictSeeds,
		seasonCliffhangerLabel = StoryConfig.SEASON_CLIFFHANGER_LABEL,
	}
end

return table.freeze(StoryConfig)
