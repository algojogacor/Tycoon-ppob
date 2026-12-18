# Peta Cerita Utama Musim 1: Tycoon Loket PPOB

Dokumen ini merinci seluruh alur cerita utama model GTA di **Kampung Harapan RW 02** dari kedatangan pemain (Prolog) hingga akhir menggantung Bab 3 menuju Bab 4 (`Akhir Musim 1 - Bersambung ke Bab 4`), lengkap dengan prasyarat pembuka misi, hadiah naratif dan kosmetik 3D lokal, graf relasi tokoh, serta benih konflik lanjutan.

## 1. Prinsip Desain & Aturan Keras

1. **Bebas Seperti GTA (Tanpa Mengunci Aktivitas)**: Setelah pembuka selesai, pemain bebas memilih kapan mau melayani antrean loket, keliling kampung, duduk santai, atau mendatangi warga bertanda blip 3D (`BT`, `PD`, `MR`, `PG`, `UH`, `RT`). Misi yang sedang aktif dapat dijeda kapan saja lewat tombol **Jeda Misi Aktif** di **Catatan Cerita**.
2. **100% Dapat Dimainkan Tanpa Jalan Buntu**: Seluruh tiga bab Musim 1 (`Bab 1`, `Bab 2`, `Bab 3`, total 11 misi) berstatus `playable` tanpa stub `coming_soon`, tanpa syarat grind jutaan Rupiah, dan hanya memakai 6 `QuestNPCs` nyata di peta serta mekanik server yang sudah teruji (`talk_npc`, `serve_customers`, `reject_fraud`).
3. **Nol Inflasi Ekonomi & Reputasi**: Cerita tidak mencetak uang atau reputasi baru. Seluruh hadiah murni berupa catatan cerita (`lore`), 6 gelar naratif, dan 7 kenang-kenangan fisik 3D lokal yang terpasang langsung di meja maupun dinding belakang loket pemain.
4. **Otoritas Server & Persistensi Tiap Tonggak**: Seluruh aksi cerita divalidasi di `StoryService.luau` (tipe argumen, panjang UTF-8, rate limit, jarak ke NPC maksimal 16 stud). `DataService.savePlayer` dipanggil otomatis setiap selesai prolog, mulai/jeda misi, naik langkah, selesai misi, dan naik bab. Pemain lama maupun pemain yang sedang berada di tengah Bab 1/2/3 selalu melanjutkan tepat dari titik terakhir tanpa reset, sementara pemain baru tetap memulai dari kedatangan (Prolog).

---

## 2. Daftar Lengkap Prolog & 11 Misi Musim 1

### Prolog: Kunci Kios Paman
- **Pemicu**: Otomatis bagi pemain baru pada langkah awal pembuka (`OpeningStep == 1`, `prologueDone == false`). Selalu memiliki tombol **Lewati** sejak detik ke-0.
- **Alur**: 3 bidikan kamera ringan (Bundaran Kampung Harapan, fasad loket mulut gang, kedatangan pelanggan pertama Bu Sari) yang menyambung langsung ke pembuka yang sudah ada (Bu Sari, spanduk loket, Pak Darto, transaksi pertama).
- **Transisi ke Bab 1**: Begitu pembuka tuntas (`OpeningService.onCompleted`), server menandai `prologueDone = true`, menyimpan data pemain, dan memunculkan penanda misi pertama di **Warung Kopi Bu Tini (`[BT]`)**.

### Bab 1: Kabar Dari Mulut Gang (4 Misi)

| Kode & ID | Judul Misi | Pemberi Misi | Prasyarat Unlock | Langkah Gameplay | Hadiah Naratif & Kosmetik Loket |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1.1** `b1_m1_kopi_bu_tini` | Warung Kopi & Buku Lama | Bu Tini (`quest_bu_tini`) | `prologueDone == true` | 1. Bicara dengan Mbak Rani di Bank Kampung Harapan.<br>2. Kembali ke Bu Tini mengambil Buku Catatan Paman yang halaman belakangnya robek separuh. | Lore *Buku Catatan Paman yang Robek* + Kosmetik 3D **Cangkir Kopi & Buku Paman** (`cangkir_bu_tini`) di sisi kanan meja kasir. |
| **1.2** `b1_m2_kabar_dermaga` | Tebar Kabar Lewat Pak Darto | Pak Darto (`quest_pak_darto`) | `b1_m1_kopi_bu_tini` | 1. Layani 2 pelanggan nyata sampai serah terima struk di loket sendiri (`serve_customers = 2`).<br>2. Lapor kembali ke Pak Darto di Dermaga Sungai. | Lore *Desas-Desus di Dermaga Sungai* + Gelar **Penerus Kios Paman** (`penerus_kios_paman`). |
| **1.3** `b1_m3_jejak_kasbon` | Modus Oknum Kasbon | Mbak Rani (`quest_mbak_rani`) | `b1_m2_kabar_dermaga` | 1. Konfirmasi ciri oknum ke Pak Guru di SD Negeri 01.<br>2. Jaga loket dalam posisi BUKA dan klik **Tolak Penipu** saat **Bang Modusan** datang (`reject_fraud = 1`). | Lore *Gagalnya Gertakan Bang Modusan* + Kosmetik 3D **Stiker Dilarang Kasbon** (`stiker_anti_kasbon`) di sisi depan meja kasir. |
| **1.4** `b1_m4_rapat_balai_rt` *(Penutup Bab 1)* | Restu Balai Warga RW 02 | Pak RT (`quest_pak_rt`) | `b1_m3_jejak_kasbon` | 1. Sampaikan salam syukuran ke Ustadz Hasyim di Musholla Agung Al-Ikhlas.<br>2. Kembali ke Pak RT di Balai Desa Joglo RW 02 menerima piagam dan kabar arsip bank lama. | Lore *Piagam Loket Andalan RW 02* + Gelar **Loket Andalan RW 02** (`loket_andalan_rw02`) + Kosmetik 3D **Piagam Apresiasi RW 02** (`piagam_rw02`) di dinding belakang loket. |

### Bab 2: Bayang-Bayang Ruko Seberang (4 Misi)

| Kode & ID | Judul Misi | Pemberi Misi | Prasyarat Unlock | Langkah Gameplay | Hadiah Naratif & Kosmetik Loket |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **2.1** `b2_m1_arsip_bank` | Selisih Arsip Setoran | Mbak Rani (`quest_mbak_rani`) | `b1_m4_rapat_balai_rt` | 1. Cocokkan daftar 14 resi listrik warga lansia tahun lalu kepada Ustadz Hasyim.<br>2. Kembali ke Mbak Rani mengambil salinan map mutasi bank. | Lore *Empat Belas Resi yang Lunas* + Kosmetik 3D **Map Arsip Hijau Bank** (`map_arsip_bank`) di meja loket. |
| **2.2** `b2_m2_antrean_sore` | Ujian Jam Sibuk Kampung | Pak Guru (`quest_pak_guru`) | `b2_m1_arsip_bank` | 1. Layani 2 pelanggan sampai tuntas di loket sendiri untuk mematahkan isu selebaran gelap (`serve_customers = 2`).<br>2. Lacak penyebar selebaran lewat kesaksian Bu Tini di Warung Kopi. | Lore *Selebaran Tanpa Nama di Pagar SD* + Gelar **Kasir Tangan Cepat** (`kasir_tangan_cepat`). |
| **2.3** `b2_m3_struk_editan` | Jebakan Bukti Bayar Palsu | Bu Tini (`quest_bu_tini`) | `b2_m2_antrean_sore` | 1. Tanyakan modus pemuda berjaket licin kepada Pak Darto di Dermaga Sungai.<br>2. Jaga loket dan tolak **Mas Sliwer** yang menyodorkan bukti bayar palsu (`reject_fraud = 1`). | Lore *Jejak Lari ke Ruko Tersegel* + Kosmetik 3D **Lampu Kerja Kuningan** (`lampu_meja_kuningan`) bercahaya hangat di sudut meja kasir. |
| **2.4** `b2_m4_gembok_ruko` *(Penutup Bab 2)* | Saksi di Balik Ruko Tersegel | Pak RT (`quest_pak_rt`) | `b2_m3_struk_editan` | 1. Periksa buku tamu sengketa sewa tahun lalu pada Pak Guru di SD Negeri 01.<br>2. Lapor ke Pak RT di Balai Desa mengungkap sosok **Pak Surya** di balik terpal ruko *Surya Mandiri*. | Lore *Sosok di Balik Terpal Ruko* + Gelar **Penjaga Amanah Kampung** (`penjaga_amanah_kampung`). |

### Bab 3: Nama Baik Paman Hendra (3 Misi + Cliffhanger ke Bab 4)

| Kode & ID | Judul Misi | Pemberi Misi | Prasyarat Unlock | Langkah Gameplay | Hadiah Naratif & Kosmetik Loket |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **3.1** `b3_m1_halaman_robek` | Potongan Buku Kas Lama | Pak Darto (`quest_pak_darto`) | `b2_m4_gembok_ruko` | 1. Bawa potongan kertas robek dari kotak pancing tua Paman kepada Mbak Rani untuk dicocokkan dengan mutasi bank.<br>2. Tunjukkan bukti pelunasan tabungan pribadi Paman kepada Ustadz Hasyim di Musholla. | Lore *Rahasia Halaman yang Dirobek* + Kosmetik 3D **Plakat Kayu Kios Jujur Paman Hendra** (`plakat_nama_baik_paman`) di dinding belakang loket. |
| **3.2** `b3_m2_sidang_warga` | Pembuktian di Depan Antrean | Ustadz Hasyim (`quest_ustadz_hasyim`) | `b3_m1_halaman_robek` | 1. Tolak penagih gadungan **Bang Gertak** di loket sendiri (`reject_fraud = 1`).<br>2. Layani 2 warga berikutnya dengan tenang di depan antrean (`serve_customers = 2`).<br>3. Hadiri pengumuman pemulihan nama baik Paman Hendra oleh Pak RT di Balai Desa. | Lore *Tepuk Tangan di Balai Desa Joglo* + Gelar **Kebanggaan Kampung Harapan** (`kebanggaan_kampung_harapan`). |
| **3.3** `b3_m3_amplop_seberang_jalan` *(Akhir Musim 1 / Cliffhanger)* | Surat Tanpa Perangko | Bu Tini (`quest_bu_tini`) | `b3_m2_sidang_warga` | 1. Terima surat terima kasih Paman Hendra sekaligus amplop tanpa perangko berisi kunci kuningan **`RK-02`**, lalu periksakan ke Mbak Rani di Bank.<br>2. Bawa kunci `RK-02` dan kartu tantangan tarif admin Rp0 berinisial `"S."` ke Pak RT di Balai Desa. | Lore *Kunci RK-02 & Tantangan Admin Rp0* + Gelar **Pemegang Kunci RK-02** (`pemegang_kunci_rk02`) + Kosmetik 3D **Kotak Kunci Kuningan RK-02 & Amplop Tantangan** (`kotak_kunci_rk02`) di meja loket. |

---

## 3. Graf Tokoh & Relasi (`CastRegistry` & `Relationships`)

```mermaid
flowchart TD
    PH["Paman Hendra (Pendiri Kios Lama)"]
    PS["Pak Surya / 'S.' (Pemodal Ruko RK-02)"]
    BT["Bu Tini [BT] - Warung Kopi"]
    PD["Pak Darto [PD] - Dermaga Sungai"]
    MR["Mbak Rani [MR] - Bank Kampung Harapan"]
    PG["Pak Guru [PG] - SD Negeri 01"]
    UH["Ustadz Hasyim [UH] - Musholla Al-Ikhlas"]
    RT["Pak RT [RT] - Balai Desa RW 02"]
    MS["Mas Sliwer & Bang Gertak (Suruhan Seberang)"]

    PH -->|"Titip Buku Catatan"| BT
    PH -->|"Titip Kotak Pancing & Halaman Robek"| PD
    PH -->|"Talangi 14 Resi Lansia"| UH
    PS -->|"Pernah Menawar Paksa Kios"| PH
    PS -->|"Order Selebaran & Gangguan"| MS
    PS -->|"Ajukan Izin Ruko Surya Mandiri + Tantangan Rp0"| RT
    PG -->|"Guru & Arsip Sengketa"| MR
```

- **6 Tokoh Dunia Aktif (`world_npc`)**: `quest_bu_tini`, `quest_mbak_rani`, `quest_pak_darto`, `quest_pak_guru`, `quest_ustadz_hasyim`, `quest_pak_rt`. Masing-masing memiliki dialog sapaan (`idle`) yang berubah mengikuti fase cerita (`idleBeforeBab1`, `idleDuringBab1`, `idleAfterBab1`, `idleAfterBab2`, `idleAfterSeason1`).
- **2 Tokoh Poros Luar Layar (`offscreen_anchor`)**: `paman_hendra` (jangkar emosional Musim 1) dan `pak_surya` (antagonis utama yang bergerak dari balik terpal Ruko `RK-02` menuju konfrontasi terbuka di Bab 4).
- **3 Pelanggan Antagonis Cerita (`story_customer`)**: `bang_modusan` (Bab 1), `mas_sliwer` (Bab 2), dan `bang_gertak` (Bab 3). Ketiganya dijadwalkan lewat `CustomerService.queueStoryCustomer` menggantikan satu kedatangan reguler dengan cooldown anti-farming sehingga tidak bisa dieksploitasi untuk reputasi ekstra.

---

## 4. Benih Konflik & Cliffhanger Menuju Bab 4 (`ConflictSeeds`)

1. **`seed_halaman_robek_paman`** *(Ditanam di Misi 1.1, Tuntas di Bab 3)*: Halaman belakang Buku Catatan Paman yang robek ternyata sengaja disimpan terpisah agar 14 warga lansia yang tagihannya ditalangi Paman tidak merasa berutang. Kebenaran ini memulihkan kehormatan keluarga pemain di RW 02.
2. **`seed_ruko_tersegel_rk02`** *(Ditanam di Misi 1.4, Menggantung ke Bab 4)*: Lampu ruko tersegel seberang gang masjid menyala malam hari pada akhir Bab 1, terungkap sebagai kavling lama koperasi desa berkode **`RK-02`** yang kini dipasangi papan *Loket & Koperasi Terpadu Surya Mandiri*. Bagaimana Pak Surya menguasai duplikat kunci `RK-02` menjadi misteri pembuka Bab 4.
3. **`seed_perang_tarif_admin_nol`** *(Puncak Cliffhanger Misi 3.3 menuju Bab 4)*: Amplop cokelat tanpa perangko dari `"S."` mengumumkan bahwa Ruko `RK-02` segera dibuka dengan promo biaya admin **Rp0** untuk semua tagihan demi mematikan loket kecil warisan Paman Hendra.
4. **`seed_jaringan_oknum_seberang`** *(Ditanam di Misi 2.3, Menggantung ke Bab 4)*: Mas Sliwer yang kabur ke pintu belakang ruko tersegel dan Bang Gertak yang dikirim sebelum rapat Balai Desa menandakan jaringan pesuruh Pak Surya masih beroperasi di sekitar kampung.

Pada antarmuka pemain (`StoryTrackerBtn` dan modal `Catatan Cerita`), status pasca-Misi 3.3 ditampilkan secara konsisten sebagai **`Akhir Musim 1 - Bersambung ke Bab 4`** (tidak pernah ditulis sebagai tamat mutlak).

---

## 5. Arsitektur Ekstensi Modular untuk Bab 4+

- Di dalam `src/shared/Config/StoryConfig.luau`, setiap bab disusun sebagai tabel `ChapterModule` mandiri (`Bab1`, `Bab2`, `Bab3`) yang dirakit lewat daftar `CHAPTER_MODULES`.
- Untuk menambahkan `Bab 4` pada pembaruan berikutnya:
  1. Tambahkan tabel `local Bab4: ChapterModule = { chapter = 4, tabId = "bab4", tabLabel = "Bab 4", ... }` dengan misi pertama mensyaratkan `requiresCompleted = { "b3_m3_amplop_seberang_jalan" }`.
  2. Masukkan `Bab4` ke `CHAPTER_MODULES` dan perbarui `NEXT_CHAPTER_NUMBER = 5`.
  3. `StoryService.luau`, `StoryController.luau`, dan tab bab pada `StoryUI.luau` otomatis membaca bab baru tersebut tanpa perlu merombak kode layanan maupun UI, sementara pemain yang sudah berada di status `Akhir Musim 1 - Bersambung ke Bab 4` otomatis naik ke `chapter = 4` dengan misi `4.1` langsung terbuka.
- Fungsi `StoryConfig.validateGraph()` dijalankan otomatis saat startup `StoryService.init` serta di rangkaian uji Studio `cerita-3` untuk memastikan tidak ada ID ganda, siklus prasyarat, NPC yatim, maupun hadiah kosmetik/gelar yang belum terdaftar.
