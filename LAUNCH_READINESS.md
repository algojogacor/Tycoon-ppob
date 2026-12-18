# Launch Readiness: Tycoon Loket PPOB (Soft-Launch MVP)

**Tanggal:** 18 Desember 2026  
**Target Place:** `Tycoon Loket PPOB` (`placeId: 98107289212426`, `universeId: 10789264650`)  
**Status Publikasi:** Belum dipublish (Studio tetap di mode `Edit`, menunggu pemilik menekan Publish).  
**Status Feature Freeze:** Aktif penuh untuk gameplay utama, ekonomi, aset 3D, cerita Musim 1, dan harga monetisasi. Hanya perbaikan audit Critical/High, sistem Lapor Bug + Inbox Creator, Funnel Analytics 5 langkah, dan Production Cutover yang diterapkan.

---

## 1. Status Gate Terverifikasi

| Pemeriksaan | Hasil | Bukti / Catatan |
| :--- | :--- | :--- |
| Kompilasi seluruh skrip (`tools/cek_luau.ps1`) | **95/95 PASS** | `0` error parse/kompilasi, `0` hazard `;(`. |
| Build Rojo (`rojo build -o build.rbxl`) | **EXIT 0** | Proyek `TycoonLoketPPOB` terkompilasi bersih ke `build.rbxl`. |
| Sinkronisasi Studio via Rojo 7.8.0 (Edit mode) | **95/95 EXACT** | `SYNC_VERIFY_PASS: 95/95 modules exact (total 2.694.715 bytes) | Pruned=0`. Studio tetap di mode `Edit`. |
| Uji headless Lapor Bug & Inbox (`tools/cek_bug_report_headless.luau`) | **62 PASSED, 0 FAILED** | Validasi payload, batas 200 karakter, 5 kategori, breadcrumb 5-8 aksi + anotasi reject, dual log 5+5 entri 5 menit, ring-buffer 80 laporan `UpdateAsync`, dan otorisasi `game.CreatorId`. |
| Uji ketat cerita Musim 1 (`tools/cerita_qa/uji_cerita_ketat_headless.luau`) | **2.483 PASSED, 0 FAILED** | Prolog sampai Bab 3 cliffhanger (11/11 misi), fondasi Bab 4, buku manual, 4x keluar-masuk server, dan sanitasi data korup. |
| Uji kesabaran pelanggan adaptif (`run_adaptive_patience_headless.luau`) | **17 PASSED, 0 FAILED** | Kurva pemula mudah, adaptif naik/turun sesuai performa kasir, dan efek upgrade kursi/AC. |
| Guardrail Monetisasi (`src/shared/Config/MonetizationConfig.luau`) | **TIDAK TERSENTUH** | `2.084 B`, `fnv32=1477779556`, `10/10` item tetap `id = 0` bertanda `PENDING_ARYA_CREATOR_DASHBOARD`. |

---

## 2. Ringkasan Fix Audit (`[critic]`) & Production Cutover

### 2.1 Temuan Critical & High yang Sudah Diperbaiki

1. **Keamanan `ProcessReceipt` (`monetize`, Critical, [MonetizationService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/MonetizationService.luau)):**
   - Menambahkan kunci in-flight per `PurchaseId` (`receiptsInFlight`) sehingga panggilan `ProcessReceipt` duplikat yang datang saat `DataService.savePlayer` sedang yield **tidak bisa** mengembalikan `PurchaseGranted` sebelum penyimpanan benar-benar sukses (mencegah risiko double-grant atau kehilangan grant saat rollback).
   - Membungkus `MarketplaceService.ProcessReceipt` dengan `pcall` agar error tak terduga selalu mengembalikan `Enum.ProductPurchaseDecision.NotProcessedYet` + `warn("[MONETIZE] ProcessReceipt runtime gagal")`.
   - Memastikan hanya ada **1 assignment** `MarketplaceService.ProcessReceipt` di seluruh proyek.
2. **Isolasi DataStore Produksi & `BindToClose` (`ds_util`, High, [DataService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/DataService.luau)):**
   - Memisahkan DataStore produksi ke scope bersih **`PlayerData_SoftLaunch_v1`** (sementara Studio tetap terisolasi di `PPOB_StudioSandbox_v2` / mock lokal) agar data tes Studio tidak pernah terbawa ke pemain live.
   - Memperpanjang batas tunggu in-flight `savePlayer` dari 1 detik menjadi 5 detik (mencegah auto-save menimpa save yang sedang berjalan) dan menambahkan peringatan statis jika `BindToClose` menemui error atau timeout.
3. **Kebocoran Koneksi Event NPC pada StreamingEnabled (`perf_table`, High, [CustomerVisualController.luau](file:///d:/Projects/tycoon-loket-ppob/src/client/CustomerVisualController.luau)):**
   - Memperbaiki leak pada `watchGreeting(rig)` yang sebelumnya terus menumpuk koneksi `SedangDisapa` tanpa diputus ketika NPC keluar/masuk streaming. Sekarang dikelola per-rig lewat `greetingConnsByRig` dan otomatis diputus + dibersihkan di `WargaAmbient.ChildRemoved`, `CollectionService:GetInstanceRemovedSignal("WargaPembuka")`, dan `clearAmbientState()`.
4. **Validasi RemoteEvent & Debounce (`RemoteEvents`, Audit Penuh 28/28 Remote):**
   - Seluruh 28 remote `ClientToServer` terverifikasi memiliki debounce/rate-limit dan validasi argumen server-side (transaksi uang/kembalian di `EconomyService.applyFlexibleCashChange`, IDPEL di `TransactionService.handleVerifyIdpel` & `handlePPOBAction`, tukar receh dengan konservasi 1:1, hingga aksi loket/malam/kursi/cerita).
5. **Standarisasi `warn("[TAG] Pesan statis")` (Creator Hub Error Report):**
   - Seluruh `warn()` pada jalur `pcall()` penting di [DataService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/DataService.luau), [MonetizationService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/MonetizationService.luau), [BugReportService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/BugReportService.luau), dan [AnalyticsService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/AnalyticsService.luau) sudah memakai tag statis `[DATASTORE]`, `[MONETIZE]`, `[BUGREPORT]`, `[ANALYTICS]` tanpa UserId/timestamp di awal kalimat agar terkelompok rapi di Creator Hub Error Report.
6. **Production Cutover & Penguncian Jalur Debug/Testing:**
   - `_StudioTestBridge` dan `_StudioQARemote` (termasuk aksi `setCash` / QA) **tidak pernah dibuat** di server live (`if RunService:IsStudio() then`), dan sekarang dikunci ganda agar di Studio pun hanya menerima `game.CreatorId` (atau akun tes lokal Studio `UserId <= 0`).
   - `DevFallbackBuilder` terverifikasi nonaktif (`ENABLE_DEV_FALLBACK = false`, `ENABLE_IN_STUDIO_WHEN_MISSING = false`).

### 2.2 Telemetri Funnel Onboarding Awal (`AnalyticsService`)

Semua panggilan `Roblox AnalyticsService` di [AnalyticsService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/AnalyticsService.luau) dibungkus `pcall` (dengan `warn("[ANALYTICS] ...")` saat gagal) dan **otomatis di-skip saat `RunService:IsStudio()`** (buffer memori QA lokal tetap aktif untuk tes Studio).

Urutan 5 langkah funnel onboarding utama sudah tersambung persis berurutan (tanpa loncat langkah):

| Step | Nama Event | Lokasi Pemanggilan Server |
| :--- | :--- | :--- |
| **1** | `JoinServer` | [init.server.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/init.server.luau) (`onPlayerAdded` setelah profil dimuat) |
| **2** | `KlaimLoket` | [PlotService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/PlotService.luau) (`assignPlot`) |
| **3** | `InputIdpelPertama` | [TransactionService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/TransactionService.luau) (inquiry PPOB valid / verifikasi IDPEL pertama) |
| **4** | `CetakDanSerahkanStruk` | [TransactionService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/TransactionService.luau) (`handleHandoverReceipt` saat struk diterima pelanggan) |
| **5** | `BeliUpgradePertama` | [EconomyService.luau](file:///d:/Projects/tycoon-loket-ppob/src/server/EconomyService.luau) (`buyUpgrade`) |

*(Milestone lanjutan pasca-onboarding digeser rapi ke Step 6 `FirstCashExchange`, Step 7 `FirstQRISUnlocked`, Step 8 `FirstKasirHired`, dan Step 9 `FirstRebirth` agar tidak mengacaukan rasio drop-off Step 1-5.)*

### 2.3 Backlog Minor (Dicatat, Tidak Diutak-atik Selama Feature Freeze)

- Selisih nominal reward draft antara `MonetizationService.CASH_PACK_REWARDS` (`50.000 / 200.000 / 650.000`) dan `MonetizationConfig.baseCashReward` (`75.000 / 200.000 / 500.000`): saat ini belum aktif karena seluruh `id = 0`. Samakan satu sumber nilai sebelum mengaktifkan Developer Products sungguhan.
- Co-op Shift, cerita Bab 4+ (lanjutan Kunci Kuningan `RK-02`), dan polesan ukuran teks 3D `PPOB_Monitor` di layar HP kecil tetap menjadi agenda update pasca-soft-launch.

---

## 3. Panduan Fitur "Lapor Bug / Feedback" & "Inbox Creator"

### 3.1 Cara Pakai Pemain (PC & HP)

1. **Letak Tombol Sudut Non-Intrusif:**
   - **PC:** pojok kanan bawah (`Lapor Bug`), tidak menutupi HUD jam/Atur, dock bawah tengah, maupun UI PC/printer.
   - **HP / Sentuh:** tepi kanan (`Lapor`), di bawah tombol `WargaChat` dan di atas tombol Jump Roblox (`44 px` target sentuh, tidak menghalangi Thumbstick kiri maupun area kasir).
2. **Kirim Laporan:**
   - Ketuk **`Lapor`**, pilih 1 dari **5 kategori cepat** (`Antrean/NPC`, `PC/IDPEL/Printer`, `Uang/Kembalian`, `Tampilan HP`, `Saran/Ide`), ketik keluhan singkat (**maks 200 karakter**), lalu tekan **`Kirim Laporan`** (cooldown **60 detik** per pemain).
3. **Auto-Snapshot Otomatis (Tanpa Screenshot):**
   - **Info Dasar:** Perangkat (`Mobile`/`PC`/`Tablet`/`Gamepad`) dan `game.PlaceVersion`.
   - **State Loket Server:** Plot, status `BUKA`/`TUTUP`, rolling door, ngantuk, kas, deposit, reputasi, rincian stok receh `1k..100k`, daftar upgrade aktif, status PC & printer (`BUSY`/`IDLE` + gangguan aktif), serta jumlah dan status semua NPC antrean.
   - **Breadcrumb Jejak Aksi (5-8 aksi / 5 menit):** urutan aksi terakhir pemain lengkap dengan waktu relatif dan alasan penolakan server (contoh: `[-12s] Request Print -> Rejected: Printer dot matrix lagi macet`) untuk menangkap silent bug / logic stuck.
   - **Dual Log (5 menit):** maks 5 error/warning unik Client + maks 5 error/warning unik Server dari `LogService.MessageOut`.

### 3.2 Cara Membuka & Menggunakan Inbox Creator (PC & HP)

1. **Akses Khusus Creator:**
   - Tombol **`Inbox`** (warna kuning emas di sebelah tombol `Lapor`) hanya muncul jika akun login adalah pemilik game (`player.UserId == game.CreatorId`) atau saat tes di **Roblox Studio**.
   - Validasi sesungguhnya dijalankan ketat di server (`BugReportService.luau`): pemain non-creator yang mencoba memanggil remote `list` atau `delete` langsung ditolak server.
2. **Membaca, Memfilter & Menghapus Laporan:**
   - Ketuk **`Inbox`** (bisa dipakai di PC maupun HP).
   - Gunakan chip filter kategori di bagian atas (`Semua` atau 5 kategori) dan ketuk **`Refresh`** untuk menarik laporan terbaru lintas server dari DataStore **`BugReports_SoftLaunch_v1`** (ring-buffer `UpdateAsync`, menyimpan **80 laporan terbaru** tanpa saling timpa).
   - Setiap kartu menampilkan **Pesan Pemain**, **State Loket (Server)**, **Jejak Aksi Pemain**, serta **Log Client & Log Server**.
   - Untuk menandai selesai/menghapus laporan, ketuk **`Hapus`** lalu konfirmasi **`Yakin?`** dalam 3,5 detik.
3. **Pantauan Server Output (`F9`):**
   - Setiap laporan masuk juga langsung dicetak ringkasannya ke Console Server (`F9` -> tab Server) dengan awalan `[BUG_REPORT]`.

---

## 4. Daftar ID Monetisasi Placeholder (`id = 0`) yang Perlu Diisi Nanti

Semua entri berada di [MonetizationConfig.luau](file:///d:/Projects/tycoon-loket-ppob/src/shared/Config/MonetizationConfig.luau) dan sudah bertanda `-- PENDING_ARYA_CREATOR_DASHBOARD`. Selama bernilai `0`, sistem aman di mode Draft (tidak pernah memanggil prompt beli Roblox).

### Game Passes (`MonetizationConfig.GamePasses`)

| Key di Kode | Nama Tampilan | Referensi Harga Draft | Baris di `MonetizationConfig.luau` | Status ID |
| :--- | :--- | :--- | :--- | :--- |
| `x2_komisi` | 2x Komisi | 199 Robux | Baris 9 | `id = 0` (Placeholder) |
| `auto_collect` | Auto-Collect | 149 Robux | Baris 15 | `id = 0` (Placeholder) |
| `vip_loket` | VIP Loket | 399 Robux | Baris 21 | `id = 0` (Placeholder) |
| `extra_employee` | Karyawan Ekstra | 249 Robux | Baris 27 | `id = 0` (Placeholder) |
| `fast_process_2x` | Proses Kilat 2x | 149 Robux | Baris 33 | `id = 0` (Placeholder) |

### Developer Products (`MonetizationConfig.DeveloperProducts`)

| Key di Kode | Nama Tampilan | Referensi Harga Draft | Baris di `MonetizationConfig.luau` | Status ID |
| :--- | :--- | :--- | :--- | :--- |
| `cash_pack_small` | Paket Rupiah Kecil | 49 Robux | Baris 42 | `id = 0` (Placeholder) |
| `cash_pack_med` | Paket Rupiah Sedang | 99 Robux | Baris 48 | `id = 0` (Placeholder) |
| `cash_pack_large` | Paket Rupiah Besar | 199 Robux | Baris 54 | `id = 0` (Placeholder) |
| `boost_komisi_30m` | Boost Komisi 30 Menit | 49 Robux | Baris 60 | `id = 0` (Placeholder) |
| `spawn_vip_customer` | Panggil Pelanggan VIP | 79 Robux | Baris 66 | `id = 0` (Placeholder) |

---

## 5. Checklist Klik-per-Klik: Studio & Creator Hub Sampai Siap Public

### Tahap A: Di Roblox Studio (Saat Ini Sudah Sync `95/95` di Mode `Edit`)

1. Pastikan tidak ada jendela Roblox Studio lama lain yang terbuka pada place yang sama (mencegah menimpa versi baru).
2. Klik **Home -> Game Settings -> Security**:
   - Centang **Enable Studio Access to API Services** (jika ingin tes tulis/baca DataStore dari Studio).
   - Pastikan **Allow Third Party Sales** tetap **OFF** (tidak dibutuhkan).
   - Klik **Save**.
3. Klik **Home -> Game Settings -> Avatar**:
   - Pastikan **Avatar Type** disetel ke **R15** (wajib untuk tangan kasir FP & animasi duduk).
   - Klik **Save**.
4. Klik **File -> Save to Roblox** (`Ctrl+S`) terlebih dahulu untuk menyimpan salinan versi edit.
5. Klik **File -> Publish to Roblox** (`Alt+P`) agar kode `95/95` terbaru benar-benar menjadi versi aktif untuk server baru. *(Ingat: Save saja belum menayangkan update ke server live, hanya Publish yang mengaktifkan versi baru.)*

### Tahap B: Di Creator Hub (Tahap Soft-Launch Tertutup dengan Teman)

1. Buka [Creator Hub](https://create.roblox.com/) -> pilih Experience **Tycoon Loket PPOB** (`universeId: 10789264650`).
2. Buka **Audience -> Access Settings** (atau **Configure Experience -> Permissions**):
   - Setel dulu ke **Friends** (atau **Private** + tambahkan tester) selama tahap soft-launch awal.
3. Buka **Configurations -> Server Management**:
   - Jika ada server lama yang masih jalan, klik **Restart Servers** agar semua pemain masuk ke `PlaceVersion` terbaru.
4. **Smoke Test Live Server (2 Menit):**
   - Masuk ke server live bersama minimal 1 akun teman (non-creator).
   - Verifikasi teman **tidak melihat** tombol `Inbox`, lalu minta teman mengirim 1 laporan uji lewat tombol **`Lapor`**.
   - Di akun kamu (`game.CreatorId`), buka **`Inbox`**, tekan **`Refresh`**, pastikan muncul lencana **`Cloud`**, snapshot loket + breadcrumb + dual log terbaca jelas di PC maupun HP, lalu uji **`Hapus` -> `Yakin?`**.
   - Cek **Creator Hub -> Monitoring -> Analytics -> Funnels -> Onboarding** (klik **View Events** untuk melihat event `JoinServer` -> `BeliUpgradePertama` masuk real-time; grafik penuh tampil dalam ~24 jam).
   - Cek **Creator Hub -> Monitoring -> Error Report**: pastikan tidak ada lonjakan error baru dan warning terkelompok rapi berdasarkan tag `[DATASTORE]`, `[MONETIZE]`, `[BUGREPORT]`, `[ANALYTICS]`.

### Tahap C: Persiapan Buka Public (Setelah Tes Teman Stabil)

1. Di Creator Hub buka **Audience -> Maturity & Compliance (Content Ratings)**:
   - Isi lengkap kuesioner **Content Ratings** dengan jujur agar game mendapat rating resmi dan bisa dimainkan semua umur yang sesuai (tanpa kuesioner, pengalaman bisa dibatasi hanya 16+ / *Content May Vary*).
2. Siapkan ikon, thumbnail (min 3 gambar loket + gameplay kasir + suasana kampung), dan deskripsi Bahasa Indonesia yang jelas di **Store / Places -> Icon & Thumbnails**.
3. Jika sudah siap mengaktifkan monetisasi:
   - Buat Game Pass & Developer Product di **Monetization -> Passes / Developer Products**, salin ID angkanya ke `MonetizationConfig.luau`, samakan nominal `CASH_PACK_REWARDS` dengan `baseCashReward`, sync via Rojo, Publish, lalu uji 1 transaksi tes.
4. Buka **Audience -> Access Settings -> Playability -> Public**, simpan, lalu pantau **Inbox Creator**, **Analytics Onboarding Funnel**, dan **Error Report** selama 72 jam pertama.

---

## 6. Tautan Dokumen Pendukung

- [LAPORAN-LANJUTAN.md](file:///d:/Projects/tycoon-loket-ppob/docs/LAPORAN-LANJUTAN.md): rangkuman seluruh fitur lanjutan, 78 bukti foto/video, dan kritik jujur.
- [HARDENING-PRA-SOFTLAUNCH.md](file:///d:/Projects/tycoon-loket-ppob/docs/HARDENING-PRA-SOFTLAUNCH.md): hasil uji jeda rahmat, tutup/buka loket, fuzzing remote, dan migrasi DataStore.
- [PETA-CERITA.md](file:///d:/Projects/tycoon-loket-ppob/docs/PETA-CERITA.md): peta lengkap Prolog + Bab 1-3 Musim 1, hadiah kosmetik 3D, dan cliffhanger Bab 4.
- [AUDIT-TEKS-DIEGETIK.md](file:///d:/Projects/tycoon-loket-ppob/docs/AUDIT-TEKS-DIEGETIK.md): daftar audit penghapusan teks teknis UI.
- [PROGRESS.md](file:///d:/Projects/tycoon-loket-ppob/docs/PROGRESS.md): catatan progres pengembangan proyek.
