# 02 — Gameplay Workflow & State Machine Lengkap

Dokumen ini mendefinisikan secara presisi setiap langkah alur bermain (*core workflow*), interaksi di PC/mobile, sistem kembalian & tukar uang, pencetakan *dot matrix*, serta penanganan gangguan (*PC lemot*, *printer macet*, keluh kesah).

---

## 1. Diagram State Pelanggan & Transaksi

```text
[SPAWNING]
   │  (jalan menuju slot antrean/kursi)
   ▼
[QUEUING_STANDING / QUEUING_SEATED]  ──(kesabaran == 0)──► [LEAVING_ANGRY] (-Reputasi)
   │  (slot counter kosong)
   ▼
[APPROACHING_COUNTER]
   │  (tiba di CustomerSpot)
   ▼
[WAITING_INPUT]  ◄──(pemain buka PC di Counter)
   │  (RequestVerifyIdpel sukses + cek jumlah tagihan)
   ▼
[PROCESSING_PC]  ──(PC lemot / koneksi putus)──► [PC_STALLED] ──(Refresh/Upgrade)──┐
   │  ◄──────────────────────────────────────────────────────────────────────────┘
   │  (data tagihan tampil, total harga dihitung server)
   ▼
[AWAITING_PAYMENT]
   ├──(Metode = TUNAI)──► [CASH_HANDLING] (pemain pilih pecahan kembalian / "Uang Pas")
   └──(Metode = QRIS)───► [QRIS_CONFIRM]  (scan/konfirmasi cepat, tanpa kembalian)
   │
   ▼
[READY_TO_PRINT]
   │  (RequestPrintReceipt)
   ▼
[PRINTING_RECEIPT] ──(Paper Jam)──► [PRINTER_JAMMED] ──(Tarik Kertas/Tap)──┐
   │  ◄───────────────────────────────────────────────────────────────────┘
   │  (animasi & suara dot matrix selesai)
   ▼
[READY_HANDOVER]
   │  (RequestHandoverReceipt -> serahkan struk + kembalian ke pelanggan)
   ▼
[COMPLETED] (+Komisi, +Tip, +Reputasi, +QuestProgress, dialog terima kasih)
   │
   ▼
[LEAVING_HAPPY]
```

> **Prinsip Kecepatan Mobile:** Total alur 1 transaksi di awal game harus terasa memuaskan dan selesai dalam **6–10 detik** aktif (bukan 45 detik mengetik manual). Semakin tinggi *upgrade* PC/Printer/QRIS, semakin ringkas langkahnya (bisa 2–4 detik per pelanggan).

---

## 2. Detail Setiap Tahap Alur Kerja

### Tahap 1: Kedatangan & Antrean (`QUEUING`)
- Pelanggan datang dari `SpawnPoint` menuju `Counter_1` (atau `Counter_2`/`Counter_3` jika terbuka).
- Jika semua *counter* penuh, pelanggan masuk barisan antrean:
  - **Tanpa Upgrade Kursi (`seating_level == 0`):** Pelanggan berdiri di `QueueNode_01..N`. Penurunan kesabaran (`patienceDrain`) = **100%**.
  - **Dengan Upgrade Kursi (`seating_level >= 1`):** Pelanggan duduk di `SeatNode_01..M`. Penurunan kesabaran lebih lambat (**75% / 60% / 45%** tergantung level kursi), ditambah kapasitas antrean meningkat.
- **Efek AC / Suhu Ruangan:**
  - `ac_level == 0` (panas): pelanggan mengeluh kepanasan (*"Gerahnya ya, Mbak..."*), penalti drain kesabaran **+15%**.
  - `ac_level == 1` (kipas angin): netral (**0%**).
  - `ac_level == 2` (AC split): sejuk (**-15% drain**, +tip kecil).
  - `ac_level == 3` (AC ganda): sangat nyaman (**-25% drain**, +tip lebih besar).

### Tahap 2: Penyerahan IDPEL & Multi-Tagihan (`WAITING_INPUT` -> `PROCESSING_PC`)
- Di atas kepala pelanggan dan di panel PC saat dilayani, tampil **Kartu Permintaan Pelanggan**, contoh:
  - **Nama / Archetype:** *Bu Sari (Buru-buru)*
  - **Layanan:** `Tagihan PLN`
  - **IDPEL:** `5210 8842 1903` (12 digit generik acak)
  - **Jumlah Tagihan:** `3 Bulan` (multi-tagihan!)
  - **Nominal per bulan:** `Rp85.000` (Total Tagihan: `Rp255.000`)
  - **Komisi yang diterima:** `Rp2.500 × 3 = Rp7.500`
- **Cara Input IDPEL (Ramah Mobile & Tetap Autentik):**
  - Mode **Standar (Default, HP-friendly):** IDPEL terlihat di sticky note/balon bicara sebelah kanan layar PC. Pemain memasukkan **3–4 digit terakhir** lewat *numpad* besar di layar PC (atau tap cepat tombol **Salin IDPEL** di level awal untuk tutorial, sedangkan input manual cepat 3–4 digit memberi **Bonus Ketepatan +Rp500 s.d. +Rp1.000**!).
  - **Multi-Tagihan (`billCount = 1..3`, bisa hingga `4` di Cabang Pasar/VIP):** Pemain mengatur stepper `Jumlah Bulan/Item: [-] [ 3 ] [+]` sesuai permintaan pelanggan.
    - Jika `billCount` cocok dengan permintaan -> *Perfect Match* (bonus tip + reputasi).
    - Jika kurang/salah -> peringatan ringan di layar PC (*"Tagihannya 3 bulan lho, Bang!"*) sehingga pemain tinggal koreksi cepat tanpa harus mengulang dari nol.
- **Loading PC & Timing Bonus:**
  - Setelah tekan **`CEK & PROSES`**, muncul progress bar *loading* singkat (dipengaruhi `pc_level` dan status koneksi).
  - Khusus pelanggan **VIP** atau tagihan **multi-bill ≥3**, muncul *mini timing zone* opsional (area hijau pada bar proses): tepat di zona hijau = **"Proses Ngebut!"** (+25% bonus tip). Transaksi biasa tidak wajib *timing bar* agar tidak melelahkan di menit ke-20.

### Tahap 3: Pembayaran — Tunai, Kembalian Terbatas & QRIS (`AWAITING_PAYMENT`)

#### A. Mode Tunai (Aktif Sejak Awal)
- Pelanggan menyerahkan uang pecahan realistis (selalu `>= totalTagihan`). Contoh:
  - Total tagihan Rp27.500 → pelanggan bayar `Rp50.000` → kembalian wajib **`Rp22.500`** (atau pembulatan sistem Rp500/Rp1.000 terdekat yang transparan—lihat Aturan Pecahan di `04_ECONOMY_AND_PROGRESSION.md`).
  - *Rekomendasi desain:* Untuk kenyamanan aritmatika cepat di HP, gunakan nominal kelipatan **Rp1.000** (atau kelipatan Rp5.000 untuk token/pulsa dan Rp1.000 untuk tagihan) agar kembalian cocok dengan pecahan Rupiah kertas/koin nyata (`1k, 2k, 5k, 10k, 20k, 50k, 100k`).
- **Baki Laci Kas (`drawerStock`):**
  - Setiap pemain memiliki stok terbatas per pecahan (`1000`, `2000`, `5000`, `10000`, `20000`, `50000`, `100000`).
  - Saat pelanggan membayar dengan Rp100.000, stok `100000` pemain **bertambah +1** (inilah modal buat ditukar nanti!).
  - Saat pemain memberi kembalian dari baki (tap pecahan `20k`, `5k`, dst.), stok pecahan terkait **berkurang** sesuai jumlah yang diserahkan.
  - Tombol bantu **"Saran Kembalian"** muncul setelah pemain memiliki `cash_drawer_cap >= 2` (atau otomatis menyorot pecahan yang tersedia) agar *mobile* tetap cepat.
  - **Validasi Server:** Server mengecek apakah stok pecahan yang dipilih mencukupi DAN apakah total sama persis dengan `paidAmount - totalBill`.
- **Alur Tukar Uang (Jika Kembalian Menipis):**
  - Jika jumlah pecahan kecil (`1k..20k`) turun di bawah ambang peringatan (misal <30% kapasitas atau tidak mampu mengembalikan tagihan aktif), muncul banner kuning/merah halus di HUD: **`Kembalian tipis! Tukar uang dulu`**.
  - Pemain dapat berjalan keluar loket ke titik penukaran terdekat (atau membuka pintasan peta/penanda arah):
    1. **Tukang Parkir** (paling dekat): tukar pecahan besar (`20k/50k/100k`) ke `1k/2k/5k`. Cepat, tapi stok terbatas & *cooldown* singkat.
    2. **Minimarket Warga** (seberang jalan): tukar `50k/100k` ke `5k/10k/20k`. Kapasitas sedang, *fee* kecil (Rp0–Rp1.000 opsional di mode sibuk atau syarat beli air minum lucu!).
    3. **SPBU Umum** (ujung jalan): kapasitas besar (`5k/10k/20k/50k`), waktu tempuh sedikit lebih jauh.
    4. **Pos Penukaran / Bank Lokal** (buka di mid-game / cabang 2): kapasitas sangat besar + bisa memecah banyak lembar sekaligus (tombol *"Tukar Semua Pecahan 100k"*).
  - **Mekanik Anti-Buntu (Zero Soft-Lock):** Jika saat di *counter* stok kembalian benar-benar tidak bisa membentuk kembalian tepat, muncul 2 opsi penyelamat:
    - Tombol **`Minta Uang Pas`** (pelanggan bisa setuju jika mood bagus; kalau buru-buru mungkin pergi atau tip jadi 0, tetapi tidak membuat game *freeze*).
    - Tombol **`Tunda & Tukar Uang`** (pelanggan menunggu dengan tanda *hold* selama timer masih ada sambil pemain lari ke Tukang Parkir/Minimarket!).

#### B. Mode QRIS (Upgrade `qris_unlock`)
- Setelah pemain membeli *upgrade* **QRIS**, persentase pelanggan yang memilih bayar via QRIS meningkat bertahap (misal 40% di kampung, 60–70% di cabang ruko/kota).
- Alur QRIS: muncul kode QR generik bergaya lokal di meja (`QRISAnchor`) → pelanggan *scan* → bunyi *"Beep!"* / *"Pembayaran diterima!"* → pemain cukup tekan **`KONFIRMASI`** (tidak mengurangi stok kembalian fisik!).
- Sangat terasa sebagai lompatan kenyamanan yang sepadan dengan harga *upgrade*-nya.

### Tahap 4: Cetak Struk Printer Dot Matrix (`PRINTING_RECEIPT`)
- Setiap transaksi yang sudah dibayar harus melewati pencetakan struk di **printer *dot matrix* 9-pin klasik** (inspirasi bentuk: bodi abu-abu krem/hitam klasik dengan kertas traktor-feed berlubang samping).
- Saat pemain menekan **`CETAK STRUK`**:
  - Terdengar audio *dot matrix* khas (`sfx_dotmatrix_print`) sesuai durasi cetak (`printerSpeed`).
  - Animasi visual kertas struk keluar sedikit demi sedikit pada model printer 3D (`PrinterAnchor`) dan pratinjau struk muncul singkat di layar (memuat nama loket generik, IDPEL, jumlah tagihan, total, metode bayar, dan *"TERIMA KASIH"*).
  - Transaksi multi-tagihan (misal 3 bulan PLN) mencetak lebih panjang/cepat berurutan.
- **Gangguan Printer (`PRINTER_JAMMED`):**
  - Peluang *paper jam* berkurang tajam seiring level printer (`printer_level` 1 → 5: misal `12%` → `8%` → `5%` → `2%` → `0.5%`).
  - Saat macet, bunyi *"krek-krek-beeep!"*, indikator LED merah berkedip, muncul prompt tap cepat **`TARIK KERTAS / BERSIHKAN`** (2–3 tap atau *hold* 1,5 detik).
  - Tidak terjadi pada 5 transaksi tutorial pertama agar *onboarding* mulus.

### Tahap 5: Serah Terima Struk (`READY_HANDOVER` -> `COMPLETED`)
- Tekan tombol **`SERAHKAN`** (atau tap pelanggan).
- Struk fisik kecil meluncur ke pelanggan (efek *tween* ringan), terdengar `sfx_cash_register` / `sfx_coin`, angka melayang **`+Rp7.500`** & **`+Tip Rp1.500`** (warna hijau/emas).
- Pelanggan memberikan reaksi dialog singkat khas Indonesia sesuai kepuasan, lalu berjalan menuju `ExitPoint`.

---

## 3. Sistem Kerusakan, Lemot & Gangguan Operasional
Semua gangguan dijamin **tidak aktif pada 5 transaksi pertama** dan punya *cooldown* agar tidak menumpuk di satu waktu (*max 1 active hardware fault per counter*).

| Jenis Gangguan | Pemicu | Gejala & Visual | Cara Mengatasi | Mitigasi Upgrade |
|---|---|---|---|---|
| **PC Lemot / Freeze** | Pemakaian beruntun + `pc_level` rendah | Progress bar melambat 2x–3x, kipas berisik, layar "Memuat... Mohon Tunggu" | Tap tombol **`REFRESH / END TASK`** (1,5 detik) | `pc_level` 1 → 5 |
| **Koneksi Putus / Sinyal Hilang** | Event acak ringan di area kampung | Ikon sinyal merah di PC, status "Server Timeout" | Restart `RouterAnchor` di rak dinding atau tap **`RECONNECT`** | `wifi_router` 1 → 3 |
| **Printer Paper Jam** | Pemakaian beruntun + `printer_level` rendah | LED merah kedip, suara macet, struk berhenti di tengah | Tap **`BERESKAN KERTAS`** (3 tap cepat) | `printer_level` 1 → 5 |
| **Kembalian Habis** | Terlalu banyak bayar pecahan besar | Baki pecahan kosong/merah | Tukar uang di luar loket atau *Minta Uang Pas* | `cash_drawer_cap` + `qris_unlock` |
| **Ruangan Panas** | `ac_level == 0` saat antrean ramai | Emote keringat NPC, dialog gerah | Upgrade kipas angin → AC split | `ac_level` 1 → 3 |

---

## 4. Archetype Pelanggan & Dialog Lokal Indonesia
Data lengkap berada di modul konfigurasi; berikut contoh karakter untuk menghidupkan suasana:

| Archetype | Karakteristik | Contoh Dialog Datang | Contoh Keluhan / Puas |
|---|---|---|---|
| **Ibu Token Darurat** | Kesabaran pendek, tip tinggi kalau cepat | *"Bang cepetan dong, meteran di rumah udah bunyi tit-tit-tit!"* | Puas: *"Alhamdulillah keburu sebelum gelap!"* / Kesal: *"Aduh keburu mati lampu nih!"* |
| **Bapak Tagihan Numpuk** | Multi-tagihan 2–3 bulan (PLN/PDAM/BPJS) | *"Sekalian bayar air sama listrik dua bulan ya, ini IDPEL-nya."* | Puas: *"Sip, struknya rapi buat laporan istri."* |
| **Bocil Top-Up** | Nominal kecil (pulsa/e-wallet), sering bayar uang lecek/receh atau pecahan 50k | *"Om, top up dua puluh ribu buat beli skin ya!"* | Puas: *"Mantap om, makasih!"* |
| **Karyawan Buru-buru** | Suka QRIS kalau sudah terbuka, sangat menghargai kecepatan | *"Bisa QRIS kan? Lagi ngejar jam kantor nih."* | Kesal: *"Lama banget nih antreannya, PC-nya lemot ya?"* |
| **Nenek Santai** | Kesabaran panjang, kadang lupa IDPEL (tampil agak lambat / perlu dibaca ulang) | *"Nak, tolong cek tagihan jaminan kesehatan nenek bulan ini ya."* | Puas: *"Makasih banyak ya nak, berkah selalu."* |
| **Pelanggan VIP (Juragan Proyek / RT)** | Langka (3–5% atau dipicu DevProduct). Multi-tagihan 3–4, komisi ×3, tip besar! | *"Ini bayar tagihan ruko sama kontrakan sekalian, totalnya gede!"* | Puas: *"Mantap pelayanannya! Nih buat ngopi."* |
