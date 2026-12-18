# Tycoon Loket PPOB · Laporan Pekerjaan Lanjutan

**18 Desember 2026 · Roblox Studio · 92 Modul Luau · Non-Publish**

Dokumen ini melanjutkan [LAPORAN-POLISH.md](LAPORAN-POLISH.md) dan merangkum seluruh pekerjaan lanjutan dari audit peninggalan awal, sepuluh permintaan gelombang pertama, tiga belas butir alur loket PPOB asli, sistem malam dan rolling door tiga sisi, revisi antarmuka diegetik beserta berkas meja 3D dan buku catatan fisik, kesabaran pelanggan adaptif, hingga perbaikan kursor modal.

Seluruh hasil dipisahkan menjadi tiga bagian tegas: **(A) Yang Diminta User**, **(B) Flaw Lain yang Ditemukan dan Diperbaiki Sendiri**, dan **(C) Yang Masih Kurang serta Kritik Jujur**.

### Status Gate Akhir dan Guardrail Proyek

- **Kompilasi 92 modul (`tools/cek_luau.ps1`):** `92/92 PASS` (`0` error parse/kompilasi, `0` hazard `;(`).
- **Build Rojo (`rojo build -o build.rbxl`):** `EXIT 0` (`build.rbxl`, `1.036.833 B`).
- **Sinkronisasi Studio (`92/92` modul):** Studio dalam keadaan bersih di mode `Edit`, Device Simulator `default`, terverifikasi `STUDIO_SPOT_VERIFY_10_10_EXACT` dan `92/92` exact.
- **Uji cerita ketat headless (`tools/cerita_qa/uji_cerita_ketat_headless.luau`):** `2.483 PASSED, 0 FAILED` (`76 ms`, `EXIT 0`) menjalankan kode produksi verbatim Prolog sampai Bab 3 cliffhanger, injeksi dummy Bab 4, `ManualBookConfig` live, 4 titik keluar-masuk server, dan sanitasi data korup.
- **Uji kesabaran adaptif headless (`run_adaptive_patience_headless.luau`):** `17 PASSED, 0 FAILED` (`EXIT 0`).
- **Uji keamanan remote (`fuzzAll18Remotes`):** `27/27` remote `ClientToServer` (`351` panggilan bermasalah: `nil`, `NaN`, `huge`, string panjang, cross-plot, spam) lulus `0` error dan `0` mutasi saldo/deposit/reputasi.
- **Guardrail keras:** `src/shared/Config/MonetizationConfig.luau` **0 diff** (`2.084 B`, `10/10` item tetap `id == 0`), **tidak publish** ke Roblox, tidak membuat Game Pass, tidak mengubah harga monetisasi maupun harga upgrade, dan tidak membangun co-op shift.
- **Dokumen pendamping:** [PETA-CERITA.md](PETA-CERITA.md) (peta lengkap Musim 1 dan fondasi Bab 4+), [AUDIT-TEKS-DIEGETIK.md](AUDIT-TEKS-DIEGETIK.md) (tabel gabungan audit teks dari 7 jalur pengerjaan), serta **78 berkas bukti** (gambar, video MP4, dan JSON metrik) di folder `docs/bukti-lanjutan/`.

---

## Bagian A: Yang Diminta User

### A.1 Gelombang 1: Audit Peninggalan dan Sepuluh Item Utama

#### Audit Peninggalan Awal (`Tangan`, `Warga`, `Bangku`)
- **`Tangan`:** Sebelumnya belum ada rig tangan first-person di kamera kasir; lembaran uang dan kertas struk hanya melayang sendiri saat dipindahkan atau diserahkan.
- **`Warga`:** Ditemukan dua nama/referensi cameo kreator asli pada `Neighbourhood.luau` dan `WargaOutfit.luau` (dibersihkan total, detail di Bagian B), wajah warga ambient masih seragam, dan warga yang diajak dari halte masih sempat lenyap sejenak sebelum muncul di jalur loket.
- **`Bangku`:** Dari audit seluruh peta ditemukan 16 `Seat` lama tidak konsisten, `KursiKasir` meleset 5,2 stud di 6 plot, Musholla belum punya bangku, dan beberapa kursi teras terlalu mepet meja.

#### 1. Tangan Kasir First-Person R15 Asli
- Diimplementasikan melalui `src/client/TanganKasir.luau` dan `src/client/CashierView.luau` dengan lengan kanan-kiri R15 mengikuti warna kulit dan baju avatar pemain (otomatis tersembunyi di `ReducedMotion` atau saat keluar dari kasir), dikendalikan lewat kinematika `Root.Transform` kamera-relatif agar pangkal bahu tidak buntung di tengah layar dan `KursiKasir` disembunyikan lokal selama mode FP.
- **Bukti:** Video [tangan-transaksi-penuh.mp4](bukti-lanjutan/tangan-transaksi-penuh.mp4) (`29,43 MB`), foto desktop [tangan-desktop-00-laci-idle.jpg](bukti-lanjutan/tangan-desktop-00-laci-idle.jpg), [tangan-desktop-01-ambil.jpg](bukti-lanjutan/tangan-desktop-01-ambil.jpg), [tangan-desktop-05-duduk.jpg](bukti-lanjutan/tangan-desktop-05-duduk.jpg), serta foto simulator HP Galaxy A16 [tangan-hp-01-ambil.jpg](bukti-lanjutan/tangan-hp-01-ambil.jpg).

#### 2. Serah-Terima Uang dan Struk Tangan-ke-Tangan Tanpa Melayang
- Pengambilan uang dari sekat laci, penyusunan di baki hitung, penyerahan kipas uang kembalian, hingga penyobekan dan penyerahan struk dari printer 9-pin ke tangan pelanggan R15 dijalankan beruntun tanpa part melayang bebas (`TanganKasir.luau`, `LaciTunai.luau`, `PrinterLoket.luau`).
- **Bukti:** [tangan-desktop-03-serah-uang.jpg](bukti-lanjutan/tangan-desktop-03-serah-uang.jpg), [tangan-desktop-04-serah-struk.jpg](bukti-lanjutan/tangan-desktop-04-serah-struk.jpg), [tangan-hp-03-serah-uang.jpg](bukti-lanjutan/tangan-hp-03-serah-uang.jpg), [tangan-hp-04-serah-struk.jpg](bukti-lanjutan/tangan-hp-04-serah-struk.jpg), dan rekaman utuh [tangan-transaksi-penuh.mp4](bukti-lanjutan/tangan-transaksi-penuh.mp4).

#### 3. Pembesaran Teks dan Target Sentuh di HP
- Seluruh panel 2D (`Theme.luau`, `HUDController.luau`, `ShopModal.luau`, `QuestModal.luau`, `RebirthModal.luau`, `ExchangeModal.luau`, `DepositBankModal.luau`, `StoryUI.luau`, `BukuManualUI.luau`, `NightSecurityController.luau`) ditingkatkan ke batas keterbacaan HP lanskap `685 x 338` (`>= 14 px` teks isi, `>= 12 px` label sekunder, tombol sentuh `>= 44 x 44 px`), didukung skrip pengukur proyeksi `tools/polish/ukur_teks_hp.luau`.
- **Bukti:** [buku-manual-04-hp-a16.jpg](bukti-lanjutan/buku-manual-04-hp-a16.jpg), [cerita_06_catatan_cerita_hp.jpg](bukti-lanjutan/cerita_06_catatan_cerita_hp.jpg), [cerita_08_hud_pelacak_hp.jpg](bukti-lanjutan/cerita_08_hud_pelacak_hp.jpg), [bangku-10-hp-tombol-berdiri.jpg](bukti-lanjutan/bangku-10-hp-tombol-berdiri.jpg), dan [malam_05_ngantuk_dan_konfirmasi_hp.jpg](bukti-lanjutan/malam_05_ngantuk_dan_konfirmasi_hp.jpg). *(Catatan jujur soal keterbacaan layar 3D `PPOB_Monitor` di HP kecil dan belum dijalankannya ulang pasangan foto `visual-1` dibahas di Bagian C.)*

#### 4. Kursi dan Bangku Bisa Diduduki di Seluruh Peta
- Dibangun sistem kursi terpadu server-authoritative (`src/shared/Config/Seats.luau`, `src/server/SeatService.luau`, `src/client/BangkuController.luau`) mencakup **231 `KampungSeat`** pada 9 kategori lokasi (`cashier=18`, `waiting=24`, `ronda=4`, `park=42`, `warung=20`, `halte=1`, `musholla=4`, `terrace=65`, `interior=53`) sambil menonaktifkan 16/16 `Seat` lama.
- Semua dudukan terverifikasi memakai `SeatWeld` server (`Seat.Occupant == Humanoid`, `Humanoid.Sit == true`, `lookDotWithSeat == 1`), bebas tabrakan kaki meja/galon/NPC (`legIntersections == []`, eksklusi NPC `minDistInteriorNpcXZ = 2,595` stud), anti-bentrok kursi tunggu dengan pelanggan, serta tombol sentuh `Berdiri` `138 x 46 px` ramah jempol di Galaxy A16.
- **Bukti:** Video [bangku-duduk-berdiri.mp4](bukti-lanjutan/bangku-duduk-berdiri.mp4) (`48,69 MB`, 6/6 koreografi lulus) dan 12 foto lokasi: [bangku-01-kasir-luar.jpg](bukti-lanjutan/bangku-01-kasir-luar.jpg), [bangku-02-pos-ronda.jpg](bukti-lanjutan/bangku-02-pos-ronda.jpg), [bangku-03-taman-bundaran.jpg](bukti-lanjutan/bangku-03-taman-bundaran.jpg), [bangku-04-warung-bu-tini.jpg](bukti-lanjutan/bangku-04-warung-bu-tini.jpg), [bangku-05-halte-angkot.jpg](bukti-lanjutan/bangku-05-halte-angkot.jpg), [bangku-06-bangku-musholla.jpg](bukti-lanjutan/bangku-06-bangku-musholla.jpg), [bangku-07-kursi-tunggu-loket.jpg](bukti-lanjutan/bangku-07-kursi-tunggu-loket.jpg), [bangku-08-teras-rumah.jpg](bukti-lanjutan/bangku-08-teras-rumah.jpg), [bangku-09-hp-prompt-duduk.jpg](bukti-lanjutan/bangku-09-hp-prompt-duduk.jpg), [bangku-10-hp-tombol-berdiri.jpg](bukti-lanjutan/bangku-10-hp-tombol-berdiri.jpg), [bangku-11-taman-jalan-jogging.jpg](bukti-lanjutan/bangku-11-taman-jalan-jogging.jpg), [bangku-12-warteg-balaidesa.jpg](bukti-lanjutan/bangku-12-warteg-balaidesa.jpg).

#### 5. Baki Kembalian Lebih dari 7 Lembar (Uji 15 Lembar)
- `LaciTunai.luau` diperbarui dengan tata letak tumpukan bertingkat dan lencana penghitung yang rapi agar pengambilan lebih dari 7 lembar (diuji hingga **15 lembar** pecahan campuran) tidak tumpah keluar baki atau menutupi tombol aksi.
- **Bukti:** [tangan-desktop-02-baki-hitung.jpg](bukti-lanjutan/tangan-desktop-02-baki-hitung.jpg) dan [tangan-hp-02-baki-hitung.jpg](bukti-lanjutan/tangan-hp-02-baki-hitung.jpg).

#### 6. Wajah NPC Beragam dan Easter Egg Kreator Orisinal
- `src/shared/WargaOutfit.luau` dan `src/client/CustomerVisualController.luau` diperluas dengan variasi wajah, ekspresi, kacamata, jilbab/peci, dan palet busana kampung tanpa menyalin wajah atau nama kreator nyata; cameo kreator diubah menjadi tokoh fiktif orisinal kampung (`Bang Kucing`, `Mas Kopi`, dll.) dengan 0 nama dan 0 aset kreator asli (terverifikasi lewat scan literal seluruh 92 modul).

#### 7. Warga yang Diajak Berjalan Kontinu ke Loket
- Di `src/server/CustomerService.luau` dan `src/client/CustomerVisualController.luau`, ajakan warga dari lokasi percakapan (seperti halte atau pinggir jalan) meneruskan koordinat titik obrolan dan profil pakaian/wajah warga tersebut agar berjalan kaki langsung menuju loket tanpa menghilang lalu muncul mendadak di gapura. *(Status bukti visual `warga-1` dijelaskan jujur di Bagian C.)*

#### 8. Pantulan Jalan Basah Ringan untuk HP
- Di `src/client/KampungWeather.luau`, efek hujan malam dan jalan basah memakai lapisan pantulan selektif dan hemat partikel (tanpa `ScreenSpaceReflections` berat dan tanpa partikel meluber), serta di `src/client/Payung.luau` payung warga memakai part `Anchored` yang digerakkan lewat `BulkMoveTo` agar tidak membebani solver fisika saat hujan deras.
- **Bukti:** Foto suasana hujan malam 6 plot [beban-6plot-final-desktop.jpg](bukti-lanjutan/beban-6plot-final-desktop.jpg) dan [beban-6plot-final-hp.jpg](bukti-lanjutan/beban-6plot-final-hp.jpg).

#### 9. Uji Beban 6 Plot Aktif Hujan Malam dan Batas Jujurnya
- Pengukuran sebelum dan sesudah optimasi dijalankan pada Desktop (`1914 x 810`) dan Simulator HP `Samsung Galaxy A16` (`685 x 338`) dengan 6 plot aktif sekaligus (15 kasir pegawai + antrean warga penuh + hujan malam jam `20:35` + event `awal_bulan`).

| Skenario (6 Plot Hujan Malam `20:35`) | Sebelum (`beban-6plot-baseline.json`) | Sesudah (`beban-6plot-final.json`) | Perubahan |
| --- | --- | --- | --- |
| Desktop (`1914 x 810`) | `33,35 FPS` (avg `30,05 ms`, P95 `45,60 ms`, fisika `3,63 ms`) | `45,58 FPS` (avg `21,95 ms`, P95 `27,42 ms`, fisika `1,99 ms`) | **`+36,7%` FPS**, P95 turun `39,9%` |
| HP Galaxy A16 (`685 x 338`) | `38,67 FPS` (avg `25,87 ms`, P95 `39,82 ms`, fisika `3,49 ms`) | `58,62 FPS` (avg `17,06 ms`, P95 `20,43 ms`, fisika `1,59 ms`) | **`+51,6%` FPS**, P95 turun `48,7%` |
| Baseline 1 Plot Pagi (Desktop / HP) | `49,73 FPS` / `55,17 FPS` | `48,91 FPS` / `60,10 FPS` | Stabil di batas 60 FPS simulator |

- **Bukti:** [beban-6plot-baseline.json](bukti-lanjutan/beban-6plot-baseline.json), [beban-6plot-final.json](bukti-lanjutan/beban-6plot-final.json), [beban-6plot-panorama.jpg](bukti-lanjutan/beban-6plot-panorama.jpg), [beban-6plot-desktop.jpg](bukti-lanjutan/beban-6plot-desktop.jpg), [beban-6plot-hp.jpg](bukti-lanjutan/beban-6plot-hp.jpg), [beban-6plot-final-desktop.jpg](bukti-lanjutan/beban-6plot-final-desktop.jpg), dan [beban-6plot-final-hp.jpg](bukti-lanjutan/beban-6plot-final-hp.jpg).

#### 10. Cerita Utama Model GTA (Musim 1 Penuh: Prolog, Bab 1, Bab 2, Bab 3 + Fondasi Bab 4+)
- Diperluas menjadi **Musim 1 penuh 100% dapat dimainkan** tanpa stub `coming_soon`: Prolog kedatangan di kampung -> **Bab 1** (4 misi: Bu Tini, Pak Darto, Pak Guru vs `Bang Modusan`, Pak RT) -> **Bab 2** (4 misi: Mbak Rani, Ustadz Hasyim, Bu Tini vs `Mas Sliwer`, Pak Darto) -> **Bab 3** (3 misi: Pak Guru, Pak RT vs `Bang Gertak`, Mbak Rani & `Amplop Seberang Jalan`).
- Berakhir menggantung secara sengaja (**`"Akhir Musim 1 - Bersambung ke Bab 4"`**, 0 kata `"Tamat"`) dengan misteri **`Kunci Kuningan RK-02`** dan ancaman perang tarif admin Rp0 `Pak Surya`.
- Arsitektur cerita dibuat modular (`CHAPTER_MODULES`, `CastRegistry` 11 tokoh, `Relationships` 6 relasi, `ConflictSeeds` 4 benih konflik, dan `StoryConfig.validateGraph()`), lengkap dengan checkpoint save instan dan 0 hadiah uang/reputasi/XP (hanya gelar, arsip kenangan, dan kosmetik meja).
- **Rujukan Peta Cerita Lengkap:** Lihat [PETA-CERITA.md](PETA-CERITA.md) untuk sinopsis lengkap tiap misi, hubungan antartokoh, benih konflik ke Bab 4, dan panduan menambah Bab 4+.
- **Bukti:** Uji ketat headless `tools/cerita_qa/uji_cerita_ketat_headless.luau` (**`2.483 PASSED, 0 FAILED`** dalam `76 ms`, mencakup seluruh 11 misi, injeksi dummy Bab 4, dan 4 titik keluar-masuk server), serta bukti playtest Studio Prolog & Bab 1: video [cerita_bab1_playthrough.mp4](bukti-lanjutan/cerita_bab1_playthrough.mp4) (`45,18 MB`) dan foto [cerita_01_prolog_pembuka.jpg](bukti-lanjutan/cerita_01_prolog_pembuka.jpg), [cerita_02_misi1_bu_tini.jpg](bukti-lanjutan/cerita_02_misi1_bu_tini.jpg), [cerita_03_misi2_pak_darto.jpg](bukti-lanjutan/cerita_03_misi2_pak_darto.jpg), [cerita_04_misi3_pak_guru_kasbon.jpg](bukti-lanjutan/cerita_04_misi3_pak_guru_kasbon.jpg), [cerita_05_bab1_finale_pak_rt.jpg](bukti-lanjutan/cerita_05_bab1_finale_pak_rt.jpg), [cerita_05_misi4_finale_piagam.jpg](bukti-lanjutan/cerita_05_misi4_finale_piagam.jpg), [cerita_06_catatan_cerita_hp.jpg](bukti-lanjutan/cerita_06_catatan_cerita_hp.jpg), [cerita_07_kenangan_loket.jpg](bukti-lanjutan/cerita_07_kenangan_loket.jpg), [cerita_08_hud_pelacak_hp.jpg](bukti-lanjutan/cerita_08_hud_pelacak_hp.jpg).

---

### A.2 Gelombang 2: Alur Loket PPOB Asli (13 Butir) dan `NusaOS 11`

Seluruh 13 butir alur kerja loket PPOB asli (mengacu pada ritme kerja video referensi tanpa menyalin satu pun merek/bank asli) dibangun di atas **`NusaOS 11`** (`NusaDesktopArt.luau`), browser **`NusaBayar PPOB`** (`PPOBAppUI.luau`), **`WargaChat`** (`PhoneOrderService.luau`, `PhoneChatUI.luau`), dan 4 bank lokal fiktif (`BKH`, `BNU`, `BWS`, `BSM`):

1. **Power PC fisik & booting sesuai level:** Tombol fisik `TombolDayaPC` (`MATI` / `NYALA` / `HIDUP`) di dagu kanan monitor `MejaPC.luau`, keyboard chiclet horizontal + mouse, durasi boot server mengikuti `pc_level 1..5`, layar menampilkan `NusaPC • Level 1..5`.
2. **Desktop `NusaOS 11` + Start Menu + Taskbar:** 5 ikon operasional murni (`NusaBayar Browser`, `Rekap & Pembukuan`, `Tarif Admin`, `Utilitas Printer`, `Kolektif Warga`), menu `Mulai`, widget status perangkat & saldo deposit.
3. **Login Captcha piksel 5x7:** 4 digit saat segar, 5 digit + gangguan visual saat `TiredLevel > 0`, diverifikasi server.
4. **Input nomor pelanggan 100% manual & dropdown 12 produk:** Nol fitur salin otomatis, papan angka kanan, dropdown lebar `838 px` rata kiri berikon vektor, termasuk formulir Transfer Antarbank 4 bank fiktif.
5. **Inquiry & potong `depositBalance`:** Saldo deposit awal `Rp250.000`; tombol `BAYAR` (dengan dialog konfirmasi) memotong `nominalPokok + baseAdmin` dari `depositBalance`; saat serah-terima selesai, pengembalian modal masuk `kasSetor` dan margin jasa masuk `cash`.
6. **Laci tunai kembalian fleksibel:** Mendukung kembalian pas, kelebihan kembalian (sebagian warga jujur mengembalikan, sebagian membawa pergi), serta kekurangan kembalian (reaksi santai, kecewa, atau tegas menahan laci).
7. **Saklar Power Printer fisik (`SAKLAR: MATI/HIDUP`) & cetak lengkap:** Wajib dinyalakan sebelum mencetak struk warga, Rekap Harian, Kolektif RT, atau Cetak Ulang.
8. **Setor tunai ATM vs Teller Bank Kampung Harapan:** `ATM_BankKampung` cepat tetapi berisiko `GANGGUAN E-91` 45 detik (uang aman Rp0 hilang); Teller `pos_bank_lokal` bebas potongan dengan antrean nasabah nyata.
9. **Atur tarif biaya admin per produk:** Bisa diatur pada tab `TARIF ADMIN` saat PC menyala; batas harga terlalu tinggi memicu warga protes atau batal tanpa membocorkan persentase RNG ke UI.
10. **HP `WargaChat`:** Warga menitip bayar lewat chat -> kasir melirik layar HP kecil di pojok PC -> ketik manual di PC -> bayar -> cetak struk kertas -> `Foto & Kirim Struk` -> uang pengganti dan jasa masuk.
11. **Salah ketik nomor tujuan (`ERROR_NOT_FOUND` vs `WRONG_TARGET`):** Nomor tidak terdaftar ditolak aman sebelum bayar; nomor milik warga lain menampilkan nama pemilik berbeda saat inquiry, dan bila tetap dibayar saldo deposit terpotong untuk orang salah.
12. **Tidur di `KasurLoket`, Rolling Door, kemalingan malam, dan status Ngantuk:** Kasur istirahat di dalam loket, saklar rolling door, risiko kemalingan malam bila pintu lupa dikunci, efek ngantuk (jalan melambat `16 -> 11,2`, kesabaran pelanggan lebih cepat turun, captcha 5 digit), serta checkpoint save instan saat tidur ganti hari.
13. **Pembersihan merek & audit remote penuh:** 0 merek/bank nyata di seluruh 92 modul dan 27/27 remote lulus fuzzing 351 panggilan.

- **Bukti:**
  - Video 1 (rekaman ulang pemain baru tanpa manual): [ppob-transaksi-penuh-boot-sampai-struk.mp4](bukti-lanjutan/ppob-transaksi-penuh-boot-sampai-struk.mp4) (`30,04 dtk`, `32,43 MB`).
  - Video 2 (setor deposit ATM gangguan E-91 pindah ke Teller antre nyata): [ppob-deposit-atm-error-ke-teller.mp4](bukti-lanjutan/ppob-deposit-atm-error-ke-teller.mp4) (`45,89 MB`).
  - Foto layar `NusaOS 11` dan `NusaBayar` (Desktop & Galaxy A16): [laptop-01-desktop-os.jpg](bukti-lanjutan/laptop-01-desktop-os.jpg), [laptop-02-start-menu.jpg](bukti-lanjutan/laptop-02-start-menu.jpg), [laptop-03-login-captcha.jpg](bukti-lanjutan/laptop-03-login-captcha.jpg), [laptop-04-inquiry-numpad.jpg](bukti-lanjutan/laptop-04-inquiry-numpad.jpg), [laptop-05-dropdown-produk.jpg](bukti-lanjutan/laptop-05-dropdown-produk.jpg), [laptop-06-rekap-harian.jpg](bukti-lanjutan/laptop-06-rekap-harian.jpg), [laptop-07-tarif-admin.jpg](bukti-lanjutan/laptop-07-tarif-admin.jpg), [laptop-08-hp-a16-desktop.jpg](bukti-lanjutan/laptop-08-hp-a16-desktop.jpg), [laptop-09-hp-a16-inquiry.jpg](bukti-lanjutan/laptop-09-hp-a16-inquiry.jpg), [laptop-10-hp-a16-dropdown.jpg](bukti-lanjutan/laptop-10-hp-a16-dropdown.jpg).
  - Foto fitur PPOB & WargaChat: [ppob-atur-biaya-admin.jpg](bukti-lanjutan/ppob-atur-biaya-admin.jpg), [ppob-rekap-harian.jpg](bukti-lanjutan/ppob-rekap-harian.jpg), [ppob-salah-idpel-wrong-target.jpg](bukti-lanjutan/ppob-salah-idpel-wrong-target.jpg), [wargachat-01-inbox.jpg](bukti-lanjutan/wargachat-01-inbox.jpg), [wargachat-02-foto-struk.jpg](bukti-lanjutan/wargachat-02-foto-struk.jpg).
  - Foto ATM Bank Kampung Harapan: [malam_04a_atm_siap_setor.jpg](bukti-lanjutan/malam_04a_atm_siap_setor.jpg) dan [malam_04b_atm_gangguan_e91.jpg](bukti-lanjutan/malam_04b_atm_gangguan_e91.jpg).

---

### A.3 Revisi Lanjutan: Rolling Door 3-Sisi, Tidur Netral, Diegetik Berkas 3D, Buku Catatan Tulis Tangan, DDA, dan Fix Kursor Modal

1. **Rolling Door 3-Sisi + Transom Plafon & Ekspansi 6 Plot:**
   - Menutup bukaan depan dan kedua serambi samping (`BayDepanUtama`, `BaySampingKiri`, `BaySampingKanan`) tanpa celah langit (`ceilGap = -0,02`) di ke-6 plot radial (`Plot_1..Plot_6`), adaptif saat `ExpansionWing_1/2` dibuka (`tier0CollideOk = true`, `tier1Ok = true`, `tier2Ok = true`).
   - **Bukti:** [malam_01_rolling_door_terbuka.jpg](bukti-lanjutan/malam_01_rolling_door_terbuka.jpg), [malam_02_rolling_door_tertutup_malam.jpg](bukti-lanjutan/malam_02_rolling_door_tertutup_malam.jpg), [malam_02b_rolling_door_samping_kiri.jpg](bukti-lanjutan/malam_02b_rolling_door_samping_kiri.jpg), [malam_02c_rolling_door_samping_kanan.jpg](bukti-lanjutan/malam_02c_rolling_door_samping_kanan.jpg), dan [malam_03a_kasur_interior.jpg](bukti-lanjutan/malam_03a_kasur_interior.jpg).

2. **Konfirmasi Tidur 100% Netral & 3 Hasil Pagi Alami (Termasuk Dialog Bersyukur):**
   - Menghapus total popup peringatan *"Rolling Door Masih Terbuka!"*; saat menekan kasur muncul konfirmasi netral anti-salah-pencet (`"Mau tidur sampai besok pagi?"`, tombol `Tetap Bangun` / `Tidur Sekarang`) yang identik baik pintu terbuka maupun tertutup. Bila pintu lupa dikunci, pintu dibiarkan terbuka sampai pagi dengan 3 kemungkinan server: `safe` (pintu terkunci), `burglary` (pintu terbuka dan kemalingan), atau `open_door_lucky` (pintu terbuka tetapi aman, memunculkan dialog lega karakter `MorningReliefDialog` dengan 4 variasi kalimat manusiawi).
   - **Bukti:** [malam_03b_bangun_bersyukur_pintu_terbuka.jpg](bukti-lanjutan/malam_03b_bangun_bersyukur_pintu_terbuka.jpg) (`reliefAudit`: `inBounds=true`, `smallBtns=[]`, `badStrings=[]`, `minTextPx=14`; mekanik `safe` / `burglary` / `open_door_lucky` terverifikasi di live Server VM pada `diegetik-1`). *(File lama `malam_03b_peringatan_tidur.jpg` sengaja dibiarkan di folder sebagai arsip pra-revisi dan tidak dipakai sebagai perilaku akhir.)*

3. **Pembersihan Total Bahasa Developer & UI Diegetik:**
   - Seluruh tabel perubahan teks pada 92 modul dirangkum lengkap di [AUDIT-TEKS-DIEGETIK.md](AUDIT-TEKS-DIEGETIK.md) (`badStringsCount == 0` pada seluruh audit monitor `diegetik-1`).

4. **Hapus Sidebar Meja PC, 5 Variasi Berkas 3D di Meja, Penyamaran Nominal Pra-Inquiry, & Post-it Paman Hendra:**
   - Sidebar otomatis catatan pelanggan meja dihapus total dari `PPOBAppUI.luau` (`counterSidebarExists == false`, lebar portal penuh `0..1110 px`).
   - Objek 3D `BerkasMeja.luau` menampilkan 5 gaya pelanggan nyata (`kertas_rapi`, `kertas_coretan` dengan digit ambigu `1`/`7` atau `0`/`6` plus tombol `Tanya Pelanggan` yang melingkari angka dengan pulpen biru tanpa menarik kamera keluar dari tampilan berkas, `struk_lecek` bulan lalu, `kartu_resmi` tanpa merek asli, dan ucapan `lisan` dengan tombol `Minta Ulang`).
   - Nominal tagihan disamarkan (`totalBill == 0`, `paidAmount == 0`) di `CustomerService.serializeRecord` sebelum inquiry (kecuali `transfer_bank`), dan Post-it kuning fisik `"Cocokin (NAMA) dulu baru Bayar! -Hendra"` dipasang di dagu kiri monitor (`MejaPC.luau`).
   - **Bukti:** [berkas-01-kertas-rapi.jpg](bukti-lanjutan/berkas-01-kertas-rapi.jpg), [berkas-02a-kertas-coretan-sebelum.jpg](bukti-lanjutan/berkas-02a-kertas-coretan-sebelum.jpg), [berkas-02-kertas-coretan-ambigu.jpg](bukti-lanjutan/berkas-02-kertas-coretan-ambigu.jpg), [berkas-03-struk-lecek.jpg](bukti-lanjutan/berkas-03-struk-lecek.jpg), [berkas-04-kartu-resmi.jpg](bukti-lanjutan/berkas-04-kartu-resmi.jpg), dan [berkas-05-ucapan-lisan.jpg](bukti-lanjutan/berkas-05-ucapan-lisan.jpg).

5. **Buku Manual Fisik 3D (`BukuPanduanLoket`) Tulisan Tangan *Write-by-Code* & Sisipan Klip:**
   - `BukuPanduanLoket` di sudut kiri meja bisa dibuka baik saat berdiri (`ProximityPrompt` `[G]`) maupun saat duduk di kursi kasir (`ManualBookConfig.luau` + `BukuManualUI.luau`), memakai font tulisan tangan (`PermanentMarker`, `PatrickHand`, `IndieFlower`, `Code`) beserta 5 elemen *write-by-code* (garis bawah ganda miring, oval asimetris, coretan dua garis salah tulis, panah margin, dan noda cangkir kopi) serta bab lembar sisipan klip biru (`isInsert = true`).
   - **Bukti:** [buku-manual-01-meja-3d.jpg](bukti-lanjutan/buku-manual-01-meja-3d.jpg), [buku-manual-02-coretan-hendra.jpg](bukti-lanjutan/buku-manual-02-coretan-hendra.jpg), [buku-manual-03-sisipan-hp.jpg](bukti-lanjutan/buku-manual-03-sisipan-hp.jpg), dan [buku-manual-04-hp-a16.jpg](bukti-lanjutan/buku-manual-04-hp-a16.jpg).

6. **Tutorial *Learning-by-Doing* dan Pengampunan Kesalahan Pertama:**
   - `PanduanDuniaController.luau` menampilkan 1 ucapan singkat dari warga dunia pada satu waktu yang hilang permanen begitu dikuasai di `LearnMasteredJson` (terverifikasi 6/6 langkah dasar berubah `false -> true` pada transaksi perdana Bu Sari di [ppob-transaksi-penuh-boot-sampai-struk.mp4](bukti-lanjutan/ppob-transaksi-penuh-boot-sampai-struk.mp4)).
   - Kesalahan pertama untuk salah nomor tujuan (`wrongIdpel`) dan salah kembalian (`wrongChange`) dimaafkan server (`Rp0` rugi), sedangkan kesalahan kedua dan seterusnya memotong saldo/laci sungguhan (`depStart Rp250.000 -> salah ke-1 Rp250.000 -> salah ke-2 Rp183.000`; `wrongChangeLoss Rp0 -> Rp24.000`).

7. **Kesabaran Pelanggan Adaptif Fleksibel (DDA):**
   - Diimplementasikan 100% server-authoritative di `CustomersConfig.luau`, `UpgradesConfig.luau`, `DataTemplate.luau`, `EconomyService.luau`, `CustomerService.luau`, dan `TransactionService.luau` tanpa membocorkan angka `%` maupun `adaptiveSkill` ke klien (`0` referensi di `src/client/`).
   - Pelanggan pertama ekstra sabar (`240` detik), progresi hari & jam terbang turun halus dari pemula (`~1,85x`) menuju mahir dengan batas bawah aman (`46` detik reguler, `54` detik multi-tagihan / `transfer_bank`, batas atas `240` detik), skor performa `adaptiveSkill` di `[-1,0 .. +1,0]` melonggar hingga `+42%` atau mengetat hingga `-26%`, perlindungan saat aktif dilayani (`0,60x` di meja, `0,25x` saat cetak/serah-terima), serta kursi tunggu (`0,62x..0,42x`) dan pendingin ruangan (`1,00x..0,62x`) memperlambat pengurasan tanpa mengubah harga upgrade.
   - **Bukti:** Re-run independen `tools\bin\luau.exe` (`17 PASSED, 0 FAILED`).

8. **Perbaikan Kursor Terkunci First Person / Shift-Lock (`Modal = true`):**
   - Menambahkan pengelolaan pasangan `Modal = true` saat buka dan `Modal = false` saat tutup di `Theme.luau` (mencakup seluruh modal yang memakai `Theme.present`/`Theme.dismiss`), `SapaWarga.luau`, `PhoneChatUI.luau`, `BukuManualUI.luau`, `StoryUI.luau`, dan `NightSecurityController.luau`, sehingga pemain dalam mode First Person atau Shift-Lock tetap bisa menggerakkan kursor dan mengklik tombol modal.

---

## Bagian B: Flaw Lain yang Ditemukan dan Diperbaiki Sendiri

Di luar daftar permintaan awal, audit kode dan inspeksi visual selama pengerjaan menangkap dan memperbaiki 14 celah nyata berikut:

1. **Sanitasi Cameo Kreator Asli (`Neighbourhood.luau`, `WargaOutfit.luau`):** Ditemukan nama dan padanan atribut yang masih merujuk kreator asli pada data warga lama; seluruhnya dibersihkan dan diganti tokoh fiktif kampung agar bebas merek/identitas asli.
2. **`KursiKasir` Meleset 5,2 Stud, Musholla Tanpa Bangku, dan `KursiTeras` Mepet Meja (`SeatService.luau`):** Aset bawaan `KursiKasir` di 6 plot bergeser 5,2 stud dari posisi kerja (disejajarkan otomatis saat server start ke `<= 0,14` stud), `KompleksMushollaAgung` belum memiliki bangku (ditambahkan 2 bangku serambi jati + rak sandal, 4 slot duduk), dan `KursiTeras` dimundurkan `0,46` stud agar lutut pemain tidak menembus meja.
3. **Lima Cacat Geometri Duduk di Seluruh Peta (`SeatService.luau`):** Memperbaiki arah dan tinggi raycast bangku taman `Meshes/BENH`, posisi duduk bibir luar panggung Pos Ronda agar kaki tidak masuk lantai, eksklusi NPC/tas di Halte Angkot, filter ruang kaki depan `GetPartBoundsInBox` bebas galon/meja di Warung/Warteg/Balai Desa, serta validasi sudut pandang `lookDot`.
4. **Lonjakan Beban Fisika Payung & Hujan Malam pada 6 Plot (`Payung.luau`, `KampungWeather.luau`):** Payung NPC sebelumnya menguras solver fisika klien saat 6 plot aktif hujan malam (`3,49-3,63 ms/frame`); diubah ke part `Anchored` + `BulkMoveTo` dan throttle partikel hujan sehingga FPS 6-plot hujan malam Galaxy A16 naik dari `38,67` ke **`58,62 FPS`** (`+51,6%`).
5. **Race Condition `PathfindingService:ComputeAsync` (`CustomerService.luau`):** Audit silang menemukan jalur yielding `ComputeAsync` dapat menulis tujuan ke pelanggan yang sudah dibatalkan/berubah status; ditambahkan penjaga token/status setelah yield.
6. **Jebakan Kamera Dialog dan Error `Theme.addStroke` (`StoryUI.luau`, `StoryService.luau`):** Ditemukan bug kamera dialog yang tertinggal terkunci saat modal tengah dibuka serta urutan flag `prologueDone` pada `onOpeningCompleted`; keduanya diperbaiki dan masuk uji regresi `uji_cerita_ketat_headless.luau`.
7. **Dua Bug Integrasi Jembatan `WargaChat` ke `NusaBayar` (`PPOBAppUI.luau`, `TransactionService.luau`):** Ditemukan ketidakcocokan field payload `PhoneOrderSync` (`ps.orders` vs `ps.activeOrders` / `requestText`) dan nama method `getActiveOrder` vs `getSelectedOrder` sebelum playtest `ppob-1`; keduanya ditambal sehingga alur `WargaChat` lulus 100%.
8. **Hitbox Tak Terlihat `ActivePC.MeshPart` Memblokir Klik Layar Monitor & Keyboard Terputar 90 Derajat (`CashierView.luau`, `MejaPC.luau`):** `PCAnchor.ActivePC.MeshPart` (`CanCollide=true, CanQuery=true`) menutupi 60% tengah monitor `LayarKasir` saat disentuh/diklik, dan `PelatKeyboard` sempat terputar menyamping; keduanya diperbaiki.
9. **`ProximityPrompt.ClickablePrompt = false` di Simulator HP Touch-Only (`BangkuController.luau`, `NightSecurityController.luau`):** Tombol prompt sentuh tidak muncul di layar HP karena `ClickablePrompt` terkunci `false`; diubah adaptif (`true` di Touch, `false` di Desktop).
10. **Celah Samping Rolling Door & Plakat Gepeng + LED Slot ATM (`NightSecurityService.luau`, `NightSecurityController.luau`):** Rolling door awal hanya menutup fasad depan (menyisakan celah kiri-kanan) lalu diperluas ke 3-sisi + transom plafon; stensil plakat gepeng diperbaiki ke rasio 1:1 dan LED slot uang `ATM_BankKampung` ikut berubah merah saat `GANGGUAN E-91`.
11. **Checkpoint Save Instan Saat Tidur Ganti Hari (`NightSecurityService.luau`):** Ditambahkan pemanggilan `DataService.savePlayer` setiap kali pemain bangun pagi agar progres hari dan kondisi keuangan tidak hilang bila server tutup sebelum siklus auto-save 75 detik.
12. **Dua Bug Integrasi `PanduanDuniaController.luau` dan Arah Fisik `ManualBookConfig.luau`:** Audit silang 92 modul menemukan `PanduanDuniaController` membaca field/atribut yang tidak pernah ditulis server (`pcState` selalu `""`, `printerOn` selalu `false`) sehingga petunjuk `app_login` terlewat dan Bu Sari menyuruh mengetik saat PC masih booting, serta petunjuk teks menunjuk ke "kotak PC bawah meja" alih-alih kanan-bawah bingkai monitor (`MejaPC.luau:441`). Keduanya diperbaiki sebelum perekaman Video 1.
13. **False-Positive `ModalUnlocker` (`TextButton` `0x0`) dan Popup 3D `PrinterFXController` (`Theme.luau`, `PrinterFXController.luau`):** Helper `ModalUnlocker` sempat dibuat sebagai `TextButton 0x0` (memicu temuan tombol kecil & `TextSize = 8` pada skrip audit HP) sehingga diganti fallback `ImageButton` hanya bila kartu tidak memiliki tombol terlihat; popup `"★ STRUK EMAS BARU! (+1% Komisi)"` dibersihkan menjadi `"★ KERTAS EMAS LANGKA!"`.
14. **Penalti Awal `ac_level = 0` Terlalu Berat (`UpgradesConfig.luau`) & Gate Kompilasi Lokal (`tools/cek_luau.ps1`):** `ac_level = 0` sebelumnya memberi drain `1,15x` yang terlalu menekan pemain baru sehingga diturunkan ke normal `1,00x`, dan dibuat skrip gate kompilasi lokal `tools/cek_luau.ps1` setelah menangkap kesalahan anotasi tipe tuple opsional di `TanganKasir.luau` sebelum masuk Studio.

---

## Bagian C: Yang Masih Kurang dan Kritik Jujur

Bagian ini mencatat secara transparan apa saja yang belum sempurna, mana pengujian yang dialihkan ke verifikasi kode, dan kekurangan visual yang masih terlihat langsung dari inspeksi bukti.

### 1. Pengujian yang Dialihkan ke Verifikasi Ketat *By Code* (Arahan Hemat Token)
Atas permintaan user untuk menghentikan sisa playtest Studio demi menghemat token, beberapa verifikasi akhir dilakukan melalui audit kode statis dan eksekusi *headless* (`luau.exe`), bukan lewat rekaman ulang di Roblox Studio:
- **Cerita Musim 1 Penuh (`cerita-3`):** Playtest Studio dengan video & foto lengkap sudah mencakup Prolog dan seluruh Bab 1 (4 misi, `cerita_01..08.jpg` dan `cerita_bab1_playthrough.mp4`). Playtest Studio `cerita-3` dihentikan di tengah Bab 1 Misi 1.3; kelanjutan penuh Bab 2 (4 misi), Bab 3 (3 misi sampai cliffhanger `RK-02`), injeksi Bab 4, dan round-trip save 4 titik dibuktikan melalui **2.483 assertion ketat *headless*** (`tools/cerita_qa/uji_cerita_ketat_headless.luau`, `0 FAILED`).
- **Wajah NPC & Video Jalan Kontinu (`warga-1`):** Kode variasi wajah/pakaian, pembersihan cameo, dan jalur jalan kaki kontinu warga dari titik ajakan sudah diaudit di `src/` dan lulus kompilasi `92/92`, tetapi belum memiliki rekaman video baru di `docs/bukti-lanjutan/`.
- **Pasangan Foto Sebelum/Sesudah Teks HP (`visual-1`) & Tangan Akhir (`tangan-3`):** Pengukuran HP sudah terekam pada `malam-1`, `bangku-3`, dan `diegetik-1` (`buku-manual-04-hp-a16.jpg`, `laptop-08..10`), namun paket perbandingan foto sebelum vs sesudah `visual-1` tidak dijalankan ulang di Studio.
- **Kesabaran Adaptif (DDA) & Fix Kursor `Modal = true`:** Keduanya sudah terverifikasi lewat audit diff, `cek_luau.ps1` `92/92`, `rojo build`, dan `17/17` uji headless DDA (`run_adaptive_patience_headless.luau`), tetapi belum diuji ulang secara visual dengan mouse First Person / Shift-Lock langsung di Play mode Studio setelah sinkronisasi `dda-sync-7`.

### 2. Batas Lingkungan Pengujian Studio
- **Simulator HP Studio bukan perangkat fisik:** Pengujian HP `Samsung Galaxy A16` (`685 x 338`) hanya meniru resolusi, rasio layar, dan input sentuh. Perilaku CPU/GPU, panas perangkat (thermal throttling), penggunaan RAM ponsel kelas bawah, dan konsumsi baterai belum pernah diukur di HP Android sungguhan.
- **Uji 1 klien lokal bukan uji jaringan multi-pemain nyata:** Baik uji beban 6 plot (`Plot_2..6` digerakkan secara sintetis di server lokal) maupun verifikasi `SeatWeld` 231 kursi berjalan pada satu proses Studio solo. Latensi jaringan, replikasi animasi duduk antarpemain nyata, dan persaingan antar-6 klien di server publik belum teruji.

### 3. Kekurangan Visual dan UI Minor yang Masih Terlihat di Screenshot
Dari inspeksi langsung atas seluruh tangkapan layar di `docs/bukti-lanjutan/`, masih ada beberapa detail kecil yang layak dibenahi pada putaran polish berikutnya:
- **Layar HP `685 x 338` pada meja kasir (`laptop-08..10-hp-a16-*.jpg`):** Tombol 2D `Buku Catatan` dan `Lihat Berkas` di sudut kiri atas sedikit menindih tepi kiri ikon `NusaBayar Browser`, kolom ketik nomor pelanggan, serta tab `Semua` pada dropdown; pita ucapan lisan warga di atas juga sempat menyentuh bibir atas jendela monitor. Selain itu, proyeksi `SurfaceGui` monitor 3D (`1110 x 548`) dari jarak `3,28` stud pada layar kecil menghasilkan ukuran efektif teks `10,0-13,2 px` dan tuts numpad `~32 x 32 px` (di bawah standar sentuh 2D `44 x 44 px`).
- **Tumpukan pita notifikasi sesaat di desktop (`laptop-04-inquiry-numpad.jpg`):** Ketika toast sistem (mis. *"Berhasil masuk portal NusaBayar"*), pita ucapan panduan warga, dan bar ucapan pelanggan aktif bersamaan, ketiganya sempat bertumpuk tipis di bagian atas tengah layar.
- **`TextFits = false` tipis (~1-2 px) pada 2 layar PC:** Audit `c02_audit_monitor_ui.luau` mencatat 1 label di `laptop-03-login-captcha.jpg` (`InfoCaptchaStatus`) dan 12 pil kanan `AdminRowBadge` di `laptop-05-dropdown-produk.jpg` sedikit mepet tepi kanan kotaknya (secara visual masih terbaca, perlu tambah padding lebar ~10-16 px).
- **Area gulir awal `BukuManualUI` (`buku-manual-02-coretan-hendra.jpg`, `buku-manual-03-sisipan-hp.jpg`):** Sebelum digulir ke bawah, oval merah `"CEK NAMA!"` dan `"FOTO STRUK"` di dasar halaman sedikit terpotong batas bawah kotak gulir.
- **Ukuran huruf stensil rolling door jarak jauh (`malam_02_rolling_door_tertutup_malam.jpg`):** Setelah aspek rasio plakat diperbaiki ke 1:1 agar tidak gepeng, huruf `"ROLLING DOOR TERKUNCI • LOKET TUTUP"` terlihat cukup kecil bila dipandang dari jarak ~20 stud di seberang jalan.
- **Skrip uji otomatis `tools/beban/d1_forgive_and_mask_verify_server.luau`:** Skrip uji ini masih menyimpan 2 kekeliruan internal pada sub-uji `wrongChange` (`underchangeTrait = "kesal"` bukan enum valid `"kecewa"`, dan asumsi `paidAmount == 50000`), sementara mekanik server aslinya sendiri sudah terbukti benar pada uji lanjutan.
- **Pemeliharaan uji headless cerita (`tools/cerita_qa/uji_cerita_ketat_headless.luau`):** Karena menyematkan salinan kode produksi agar berjalan di `luau.exe` tanpa engine Roblox, setiap perubahan pada `StoryConfig`, `StoryService`, atau `DataTemplate` di masa depan wajib diikuti pemanggilan `python tools/cerita_qa/refresh_uji_cerita_headless.py` sebelum menjalankan ulang skrip uji.
