# Laporan Implementasi Monetisasi Batch 1 Soft Launch — Tycoon Loket PPOB

- **Status rilis:** `READY TO PUBLISH` (**belum dipublish ke pemain** — tersimpan di TeamCreate **versi `155`**; live publik saat ini masih `v149`)
- **Experience:** `Tycoon Loket PPOB` — `placeId = 98107289212426`, `universeId = 10789264650`
- **Cakupan Batch 1:** **22 item live** (**9 Game Pass** + **13 Developer Product**: 7 consumable & 6 donasi sukarela), **100% `IsForSale = true`**, plus **Admin ATM Bank dinaikkan ke Rp6.000** dan perbaikan mobile kasir & gate `HP Titipan Pak RT`.
- **Langganan (`sub_paguyuban`):** kode sudah disiapkan dan terhubung (`enabled = false`, `id = ""`), belum dibuat di Roblox sesuai keputusan pemilik.

---

## 1. Kepatuhan Keputusan Pemilik & Anti-P2W

| Prinsip | Status | Detail Implementasi |
| :--- | :---: | :--- |
| Rentang harga pasar Indonesia (`10–179 R$` + donasi s/d `500 R$`) | ✅ | 9 Pass `29–179 R$`, 7 Consumable `15–49 R$`, 6 Donasi `10–500 R$`. |
| Tidak ada `x2_komisi` permanen | ✅ | Diganti `tarif_premium` (*Sertifikat Mitra Resmi*: batas tarif wajar `+Rp1.000` & bebas admin ATM `Rp6.000`). `EconomyService.getPassCommissionMultiplier` selalu mengembalikan `1.0`. |
| Tidak ada paket uang tunai (`cash_pack_*`) | ✅ | Seluruh referensi `cash_pack_*` dihapus dari config dan UI; hanya tersisa `deposit_darurat` (`+Rp150.000` Saldo Deposit PPOB, bukan uang kas upgrade). |
| Boost komisi strictly `+50%` (`1.5x`) | ✅ | `EconomyService.getActiveBoostMultiplier` mengembalikan `1.5`, bukan `2.0`. |
| Semua durasi berbasis **waktu asli dunia nyata (`os.time()`)** | ✅ | `kopi_lembur` (`900s` = 15 menit asli), `boost_komisi_30m` (`1800s` = 30 menit asli), `boost_komisi_60m` (`3600s` = 1 jam asli), `traktir_kampung_event` (`600s` = 10 menit asli). Tetap berjalan walau pindah server dan tertulis eksplisit *"menit asli"* / *"1 jam asli"*. |
| 6 donasi aktif sejak hari pertama (0 keuntungan gameplay) | ✅ | `isDonation = true`, `gameplayAdvantage = false`, disclaimer sukarela jelas, masuk Papan Donatur Kampung (`OrderedDataStore`), gelar donatur, dan ucapan terima kasih NPC. |
| Tidak ada bahasa developer di UI pemain | ✅ | Scan statis `src/` bersih (`0` `"draft"`, `"uji coba"`, `"BUY NOW!!!"`, `"PENDING_ARYA"`). |
| 5 bug audit monetisasi diperbaiki | ✅ | (1) Cash pack dihapus tuntas, (2) Celah free-trial Game Pass ditutup via `GetPassOwnershipAsync` (`.Owned` vs `.Active`), (3) Harga live regional + sembunyikan/matikan tombol bila `IsForSale == false`, (4) Persistensi `data.monetization` + idempoten `ProcessReceipt` (ring buffer 80 `PurchaseId` + rollback atomik), (5) Funnel analitik `MonetizationFunnel` (steps 1–4 + pembatalan). |
| Admin Bank ATM dinaikkan ke **Rp6.000** | ✅ | `PPOBConfig.Deposit.AtmAdminFee = 6000`, fallback `EconomyService` & `DepositBankModal` = `6000`, label tab ATM dinamis (`Rp6rb` / `Gratis` saat punya `tarif_premium`), deskripsi `tarif_premium` di Roblox & config diperbarui ke `Rp6.000`. |

> **Catatan Penamaan Produk (`deposit_darurat` / `3747986236`):**
> Filter teks Roblox menyensor nama `"Top-Up Deposit Darurat"` (dan juga `"Isi Ulang Deposit PPOB"`) menjadi `######################` saat dibuat lewat Open Cloud. Produk `3747986236` sudah diperbarui menjadi **`Tambahan Saldo Loket`** (terverifikasi lolos filter tanpa `###`), dan `displayName` di [MonetizationConfig.luau](file:///d:/Projects/tycoon-loket-ppob/src/shared/Config/MonetizationConfig.luau) sudah disamakan 1:1 agar nama di katalog game persis sama dengan jendela checkout Roblox.

---

## 2. Katalog Lengkap 22 Item Live Batch 1

### A. Game Pass Permanen — Inti (6 Item)

| Key | Nama Diegetik | ID Roblox | Harga | Efek Gameplay Persis | Kenapa Pemain Beli | Kenapa F2P Tetap Adil |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `starter_juragan` | Paket Modal Awal Juragan | `2132601322` | `29 R$` | 1x klaim permanen (hanya saat `Owned == true`): Rompi Koperasi, Bingkai Papan Nama Emas, 2x Kopi Lembur (15 menit asli), 1x Kupon Bank, Deposit `+Rp50.000`. | Paket pembuka murah & langsung terasa visual + modal operasional hari pertama. | Pemain gratis tetap dapat modal awal cukup & seluruh konten bisa dibuka normal. |
| `rolling_auto` | Motor Rolling Door Otomatis | `2128891500` | `49 R$` | Otomatis menutup rolling door saat malam/tidur (`0%` risiko kemalingan) & membuka saat pagi. | Bebas rasa takut lupa mengunci loket saat sibuk atau buru-buru tidur. | Pemain gratis tetap bisa tutup manual dengan 1 klik gratis. |
| `auto_collect` | Setoran Baki Otomatis | `2129027517` | `69 R$` | Komisi dari baki pegawai kasir langsung masuk saldo kas tanpa dipungut manual; pegawai tidak berhenti karena baki penuh. | Sangat nyaman begitu mulai punya 1–2 pegawai kasir. | Pungut baki manual gratis & langsung bisa dinikmati. |
| `fast_process_2x` | Perangkat Loket Seri Kilat | `2130291456` | `89 R$` | Booting PC, cek tagihan, dan cetak struk `2x` lebih cepat + aksen neon Seri Kilat di meja kasir. | Mengurangi waktu tunggu di jam sibuk saat antrean panjang. | Upgrade PC/Printer dengan uang game tetap membuat loket ngebut tanpa Robux. |
| `tarif_premium` | Sertifikat Mitra Resmi | `2132811258` | `99 R$` | Piagam resmi di dinding loket: batas tarif admin wajar `+Rp1.000` tanpa keluhan & bebas biaya admin ATM **`Rp6.000` (`Rp0`)**. | Sangat terasa sejak Admin ATM naik jadi Rp6.000; hemat di setiap setor cepat via ATM. | Meja Teller Bank tetap `Rp0` (gratis selamanya) untuk pemain F2P. |
| `vip_loket` | Loket Mitra Utama VIP | `2129099419` | `179 R$` | Karpet merah berbingkai emas, `+20%` kapasitas laci kas, `+5%` peluang Tamu VIP Juragan, akses Gazebo Santai Mitra. | Prestise visual & kenyamanan mengelola antrean besar. | Tamu VIP & laci besar tetap bisa didapat lewat progres normal & upgrade. |

### B. Game Pass Permanen — Kosmetik (3 Item)

| Key | Nama Diegetik | ID Roblox | Harga | Efek Persis | Kenapa Pemain Beli | Kenapa F2P Tetap Adil |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `cos_rolling_colors` | Katalog Cat Rolling Door | `2129877487` | `29 R$` | Buka 6 pilihan warna cat rolling door (Krim Klasik + 5 warna baru). | Personalisasi fasad ruko di depan warga kampung. | 0 bonus gameplay. |
| `cos_seragam_pack` | Lemari Seragam Kasir | `2130225447` | `29 R$` | Buka 3 gaya seragam kasir (Rompi Koperasi, Batik Juragan, Jaket Kampung). | Tampilan kasir makin rapi & berbeda. | 0 bonus gameplay. |
| `cos_papan_neon` | Papan Nama Neon Pilihan | `2129563456` | `39 R$` | Buka bingkai lampu papan nama loket (Bingkai Emas, Neon Zamrud, Neon Biru Langit). | Papan nama loket menonjol saat sore & malam hari. | 0 bonus gameplay. |

### C. Developer Product — Consumable (7 Item)

| Key | Nama Diegetik | ID Roblox | Harga | Durasi / Isi | Kenapa Pemain Beli | Kenapa F2P Tetap Adil |
| :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| `kopi_lembur` | Kopi Tubruk Lembur | `3747986224` | `15 R$` | **15 menit asli** (`900s`): hapus status ngantuk & `WalkSpeed = 19.2`, kebal subuh selama aktif. | Solusi cepat saat masih asyik melayani di malam hari. | Tidur di kasur gratis & langsung memulihkan stamina. |
| `kupon_bank_3x` | Kupon Jalur Cepat Bank (3x) | `3747986232` | `19 R$` | `+3` kupon permanen: langsung setor Teller tanpa antre (`0.45s`) atau lewati gangguan ATM E-91. | Menyelamatkan waktu ketika deposit tipis di jam ramai. | Antrean Teller normal hanya sebentar dan selalu gratis. |
| `deposit_darurat` | Tambahan Saldo Loket | `3747986236` | `25 R$` | `+Rp150.000` langsung ke **Saldo Deposit PPOB** (bukan uang kas upgrade). | Mengatasi deposit habis mendadak tanpa melompati progres upgrade. | Deposit bisa diisi ulang normal lewat setor tunai ke Bank. |
| `boost_komisi_30m` | Spanduk Promo +50% (30 Menit Asli) | `3747986334` | `29 R$` | **30 menit asli** (`1800s`), komisi **`+50%` (`1.5x`)**, menumpuk & lintas server. | Cocok untuk sesi main santai 30 menit pas pulang sekolah/kerja. | Tidak permanen dan bukan `2x`, tidak merusak keseimbangan F2P. |
| `boost_komisi_60m` | Spanduk Promo +50% (1 Jam Asli) | `3747986344` | `49 R$` | **1 jam asli** (`3600s`), komisi **`+50%` (`1.5x`)**, menumpuk & lintas server. | Pilihan lebih hemat per menit untuk sesi main panjang. | Sama seperti di atas. |
| `traktir_kampung_event` | Selamatan Berkah Kampung | `3747986350` | `29 R$` | **10 menit asli** (`600s`): Jumat Berkah se-server (`tipMult 1.4x`, gangguan jarang) + namamu diumumkan. | Momen sosial traktir satu server kampung! | Menguntungkan seluruh pemain gratis di server yang sama. |
| `spawn_vip_customer` | Undangan Juragan Ruko | `3747986422` | `35 R$` | `1` Tamu VIP Juragan langsung menuju loket (atau tersimpan jadi kupon undangan bila antrean penuh). | Aksi seru instan untuk memicu transaksi bernilai besar. | Tamu VIP tetap muncul secara alami seiring reputasi naik. |

### D. Developer Product — Donasi Sukarela (6 Item, 0 Efek Gameplay)

| Key | Nama Diegetik | ID Roblox | Harga | Gelar Donatur Kumulatif |
| :--- | :--- | :---: | :---: | :--- |
| `donasi_gorengan` | Traktir Gorengan | `3747986431` | `10 R$` | Sahabat Loket |
| `donasi_esteh` | Traktir Es Teh Manis | `3747986438` | `25 R$` | Teman Ngopi |
| `donasi_kopisusu` | Traktir Kopi Susu | `3747986537` | `50 R$` | Pendukung Kampung |
| `donasi_nasipadang` | Traktir Nasi Padang | `3747986545` | `100 R$` | Dermawan Gang |
| `donasi_tumpeng` | Traktir Tumpeng Kampung | `3747986551` | `250 R$` | Juragan Dermawan |
| `donasi_kehormatan` | Donatur Kehormatan Kampung | `3747986641` | `500 R$` | Sesepuh Donatur |

---

## 3. Hasil Verifikasi Otomatis

| Pemeriksaan | Hasil |
| :--- | :--- |
| `tools\cek_luau.ps1` | **PASS** — `101/101` file Luau valid (0 error parse/kompilasi, 0 hazard `;(`) |
| `rojo build -o build.rbxl` | **PASS** — `EXIT=0` |
| `tools\bin\luau.exe tools\cek_bug_report_headless.luau` | **PASS** — `82 PASSED, 0 FAILED` |
| `tools\bin\luau.exe tools\cerita_qa\uji_cerita_ketat_headless.luau` | **PASS** — `2483 PASSED, 0 FAILED` |
| `tools\cek_monetisasi.ps1 -RequireLiveIds` | **PASS** — `272 PASSED, 0 FAILED (requireLiveIds=true)` + `STATIC_MONETISASI_PASS: 0 sisa referensi terlarang di src/` |
| Open Cloud GET `game-passes/creator` | **PASS** — `9/9` `isForSale=true`, harga eksak |
| Open Cloud GET `developer-products/creator` | **PASS** — `13/13` `isForSale=true`, harga eksak, 0 nama tersensor (`###`) |
| Paritas Studio Edit Mode (Adler32) | **PASS** — `101/101` modul identik (`DIFF_COUNT=0`, termasuk `TransactionService` `165811 B / a4294834`) |
| Probe Edit Mode `PPOBConfig.Deposit.AtmAdminFee` | **PASS** — `ATM_ADMIN_FEE=6000` |
| Probe Edit Mode `MarketplaceService:GetProductInfoAsync` | **PASS** — `22/22 OK`, `forSale=true`, seluruh harga cocok 1:1, `SUB_ENABLED=false` |
| `save_place` ke TeamCreate | **PASS** — tersimpan **versi `155`** (**belum dipublish**) |

> *Playtest E2E di Studio dilewati sesuai permintaan pemilik game; daftar cek lengkap ada di Bagian 5 di bawah.*

---

## 4. Langkah Creator Hub (Regional Pricing & Cara Membaca Analitik)

### A. Aktifkan Regional / Managed Pricing (1 Klik)
Saat membuat item via Open Cloud, parameter `isManagedPricingEnabled: "true"` ditolak dengan `400 InvalidManagedPricing ("Managed pricing must be accepted before it can be enabled.")`. Karena itu seluruh 22 item dibuat dengan harga dasar eksak dan `isManagedPricingEnabled: false`.
1. Buka **Creator Hub** → pilih `Tycoon Loket PPOB` → **Monetization → Managed Pricing / Regional Pricing**.
2. Setujui syarat & aktifkan **Regional Pricing** (berlaku otomatis untuk Game Pass dan opt-in untuk Developer Product).
3. Tidak perlu mengubah kode game lagi: `MonetizationController` & `MonetizationService` sudah mengambil harga regional live pemain lewat `MarketplaceService:GetProductInfoAsync`.

### B. Cara Membaca Data Analitik
Buka **Creator Hub → Analytics**:
1. **Funnels → `MonetizationFunnel`**:
   - Step `1`: `OfferViewed` (pemain membuka Katalog Mitra dari prop/tab mana)
   - Step `2`: `OfferClicked` (klik kartu item untuk melihat konfirmasi)
   - Step `3`: `PromptOpened` (jendela checkout Roblox terbuka)
   - Step `4`: `Purchased` (transaksi berhasil & tersimpan di server)
   - Drop terbesar antara Step 1→2 menunjukkan penawaran kurang menarik; drop antara Step 3→4 menunjukkan harga dirasa kemahalan.
2. **Custom Events**:
   - `monetization_offer_viewed`, `monetization_offer_clicked`, `monetization_prompt_opened`, `monetization_purchased`, `monetization_prompt_cancelled` (lengkap dengan `itemKey`, `category`, `surface`).
3. **Economy**:
   - `BankDepositAdminFee` (sink `Rp6.000` dari setor ATM non-`tarif_premium`) dan `Deposit` (`BankDeposit`, `StarterBundle`, `DevProduct_DepositDarurat`).

---

## 5. Checklist Playtest E2E untuk Pemilik Game (PC & HP)

Setelah menekan **`Alt+P` (`File → Publish to Roblox`)** (dan disarankan restart server lama `v149` karena ada remote & schema save baru), cek poin berikut:

### 1. Admin Bank ATM Rp6.000, Teller & Kupon Bank
- [ ] Buka **Mesin ATM Bank Kampung Harapan** tanpa `tarif_premium`: tab tertulis **`Mesin ATM (Admin Rp6rb)`** dan rincian menyebut potongan `Rp6.000` (mis. setor `Rp50.000` → uang tunai berkurang `Rp50.000`, deposit naik `Rp44.000`).
- [ ] Buka **Meja Teller**: admin bank `Rp0` (gratis), deposit bertambah penuh sesuai nominal setor.
- [ ] Jika sudah punya **Sertifikat Mitra Resmi (`tarif_premium`)**: tab ATM berubah jadi **`Mesin ATM (Gratis)`** dan potongan ATM = `Rp0`.
- [ ] Jika punya **Kupon Jalur Cepat Bank**: tombol **`Pakai Kupon Cepat (Sisa X)`** muncul, menyetor instan (`~0.45s`) tanpa antre Teller maupun saat ATM gangguan `E-91`.

### 2. Katalog Mitra 5 Tab, Prop 3D Diegetik & Tampilan HP
- [ ] Interaksi ke semua titik diegetik membuka tab yang sesuai: **Mas Hendri** (Alun-Alun), **Papan Donatur Kampung**, **Gazebo Santai Mitra VIP**, **Kotak Apresiasi** (kiri meja kasir), **Katalog Mitra Meja**, **Poster Promo Dinding**, tab **Katalog Mitra** di Toko, dan tombol **Catatan Mitra & Milikku** di Buku Manual.
- [ ] Buka di **HP (portrait & landscape)**: semua 5 tab bisa digeser, teks harga **`R$ XX`** terbaca jelas & kontras, tombol sentuh nyaman (`>= 44px`), tidak ada teks terpotong atau tumpang tindih.
- [ ] Klik salah satu item → panel konfirmasi pra-beli menampilkan nama item, efek, durasi **waktu asli** (bila berdurasi) atau disclaimer donasi sukarela, dan harga `R$` sebelum checkout Roblox muncul.
- [ ] Pastikan nama produk `deposit_darurat` tampil **`Tambahan Saldo Loket`** (bukan `####`).

### 3. Pembelian Nyata, Anti Double-Buy & Timer Waktu Asli
- [ ] Coba beli 1 item murah (mis. **Paket Modal Awal Juragan** `29 R$`): pastikan langsung aktif (`+Rp50.000` deposit, `+2` kopi, `+1` kupon, Rompi Koperasi, Bingkai Emas), badge berubah **`DIMILIKI`**, tombol tidak bisa dibeli ulang.
- [ ] Keluar lalu masuk kembali ke server berbeda: Game Pass permanen tetap aktif, hadiah Starter Bundle **tidak** diberikan dua kali.
- [ ] Uji **Kopi Tubruk Lembur** (`15 R$`): status ngantuk hilang, jalan lebih gesit, hitung mundur `Kopi Lembur MM:SS` tampil di HUD dan **tetap berkurang sesuai waktu asli** saat keluar-masuk server.
- [ ] Uji **Spanduk Promo +50%**: HUD menampilkan `Promo +50% MM:SS`, komisi bertambah `+50%` (bukan `2x`), dan sisa waktu tetap tersimpan saat pindah server.
- [ ] Uji **Tambahan Saldo Loket** (`25 R$`): **Saldo Deposit** bertambah `+Rp150.000`, **uang tunai upgrade** tetap `Rp0` berubah.

### 4. Donasi 6 Tingkat & Papan Donatur
- [ ] Cek tab **Apresiasi**: 6 tingkat (`10–500 R$`) menampilkan disclaimer sukarela & `0` efek gameplay.
- [ ] Jika mencoba 1 donasi (mis. **Traktir Gorengan** `10 R$`): tidak menambah uang/deposit/buff, memunculkan ucapan terima kasih NPC, gelar donatur tampil di tab **Milikku**, dan nama masuk **Papan Donatur Kampung**.

### 5. Perbaikan Mobile Kasir & Gate `HP Titipan Pak RT`
- [ ] Di **HP**, masuk mode kasir: deretan tombol kanan (`Keluar` → `Buku Catatan` → `Lihat Berkas` → `WargaChat`) tersusun rapi tanpa bertumpuk.
- [ ] Saat warga mendikte nomor / klik *"Tanya ulang dengan jelas"*: kartu **`UcapanWargaBar`** muncul di **bawah layar**, suara Indonesia terdengar, dan tombol **`Ulangi` / `Tutup`** mudah diklik.
- [ ] Dengan akun baru di **Hari 1**: `HP Titipan Pak RT` **tidak** otomatis terbuka (terkunci sampai syarat progres terpenuhi).

### 6. Stabilitas Konsol
- [ ] Buka Developer Console (`F9` di PC atau `/console` di chat): tidak ada error merah baru terkait `MonetizationService`, `MonetizationWorldService`, `KatalogMitraModal`, atau `DepositBankModal`.

---

## 6. Rekomendasi Top 3 Item Promosi Awal & Risiko Tersisa

### Top 3 Item untuk Dipromosikan Duluan Saat Soft Launch
1. **`Paket Modal Awal Juragan` (`29 R$`)** — paling ramah kantong & cocok untuk pembelian pertama (langsung terasa kosmetik + modal deposit + kopi + kupon).
2. **`Motor Rolling Door Otomatis` (`49 R$`)** — menghapus titik gesekan nyata pemain baru (lupa mengunci rolling door saat malam/tidur).
3. **`Sertifikat Mitra Resmi` (`99 R$`) / `Spanduk Promo +50% 30 Menit Asli` (`29 R$`)** — relevan langsung setelah **Admin ATM naik ke `Rp6.000`** (`tarif_premium` membuat ATM gratis selamanya), sementara Promo `+50%` 30 menit asli cocok untuk pembelian berulang tiap sesi.

### Risiko Tersisa
- **Checkout Robux nyata & screenshot HP live** belum diuji oleh agent karena playtest E2E diserahkan ke pemilik sesuai permintaan; wajib dicek memakai Checklist Bagian 5 tepat setelah publish.
- **Regional / Managed Pricing** saat ini masih `false` pada ke-22 item hingga diaktifkan 1-klik di Creator Hub.
- **Server `v149` yang sedang aktif** tidak otomatis memuat remote baru (`RequestMonetizationAction`, `MonetizationSync`) & schema `data.monetization` sampai di-restart setelah publish.
