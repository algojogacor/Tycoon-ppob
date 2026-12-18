# Laporan Hardening Pra-Soft-Launch — Tycoon Loket PPOB

Dokumen ini merangkum seluruh pekerjaan **hardening pra-soft-launch** (tanpa menambah fitur besar baru, tanpa publish, tanpa membuat Game Pass/Developer Product sungguhan, `MonetizationConfig.luau` tetap draft `id = 0`, dan Co-op Shift tetap dijadwalkan sebagai update pasca-MVP).

---

## 1. Jeda Rahmat Kesabaran Pelanggan Pertama

**Masalah sebelumnya:** Pada audit pra-publish sebelumnya, pelanggan gelombang pertama sudah mulai kehilangan kesabaran saat pemain baru masih berjalan keliling kampung atau belum sempat masuk ke loketnya.

**Solusi terverifikasi:**
- Timer kesabaran pelanggan pertama **tidak berjalan penuh** sebelum pemain pertama kali masuk ke area kerja kasir loketnya (`hasOwnerEnteredLoket`) atau menyelesaikan transaksi pertamanya.
- `CustomerService` menyediakan `getPlotGraceStatusForTest` untuk memverifikasi status jeda rahmat secara langsung di server.

**Hasil Playtest 1 (`Plot_1` — Gg. Masjid):**
- Pemain di-reset (`tutorialsCompleted = 0`, `reputation = 5`, `loketName = ""`) dengan seluruh 6 plot diaktifkan sekaligus.
- Pemain melakukan free-roam keliling kampung selama **126,5 detik (> 2 menit)** melintasi Bundaran Alun-Alun, Warung Bu Tini, Bank, Minimarket, SPBU, Sekolah, Balai RT, Jembatan Utara/Selatan, dan Sawah (melewati 437 pengecekan quest prompt dan 14 exchange prompt) tanpa memasuki `LantaiKeramikUtama` / `CashierZone` `Plot_1`.
- **Hasil Server:** `reputation = 5` (**0 reputasi hilang**), `hasOwnerEnteredLoket = false`, `graceActive = true`.
- Begitu pemain mengonfirmasi nama `"Loket Berkah Warga"`, memasuki `CashierZone`, dan menuntaskan Transaksi #1 (`tail4 = "2033"`, `billCount = 2`): `hasOwnerEnteredLoket = true`, `graceActive = false`, `cash = 8322`, `reputation = 8`, `tutorialsCompleted = 1`.
- Bukti gambar: [01_grace_2menit_roam.png](file:///d:/Projects/tycoon-loket-ppob/docs/screenshots/hardening/01_grace_2menit_roam.png)

---

## 2. Fitur Tutup/Buka Loket & Mode AFK

**Perilaku server-authoritative (`RequestToggleLoketOpen`):**
- Pemain dapat menutup atau membuka kembali loketnya kapan saja lewat tombol **`TUTUP LOKET` / `BUKA LOKET`** di HUD kiri (nyaman di desktop maupun sentuh HP).
- Saat **TUTUP**:
  - Papan status 3D di depan kasir berubah menjadi merah tegas **`TUTUP / SEDANG TUTUP`** dan lencana HUD berubah menjadi **`■ TUTUP`**.
  - Seluruh pelanggan yang sedang antre maupun menunggu dipulangkan dengan tenang (`LEAVING_HAPPY`) **tanpa penalti reputasi**, spawn pelanggan baru dihentikan, gangguan baru ditahan, dan gaji berjalan aman.
- Saat **BUKA** kembali:
  - Papan status 3D berubah hijau **`BUKA / MELAYANI PPOB`**, lencana HUD **`● BUKA`**, dan warga kembali berdatangan.
- **Transient pada Simpan/Muat:** Field `restMode` otomatis kembali `false` saat snapshot DataStore disimpan/dimuat ulang (`roundTripped.restMode = false`) agar pemain yang login di sesi baru tidak terjebak loket tertutup secara tidak sengaja.

**Hasil Playtest (`Plot_1` & `Plot_4`):**
- Uji Tutup saat 8 pelanggan aktif (`countBefore = 8`) pada `Plot_1`: `isRestMode = true`, `statusSignMode = "TUTUP"`, `repBefore = 7 == repAfterClose = 7` (**0 penalti**).
- Uji AFK **20,5 detik** dalam kondisi Tutup: `activeCustomerCount = 0`, `disruptionsCount = 0`, `cashBefore = 8322 == cashAfter = 8322`, `repBefore = 7 == repAfter = 7`.
- Uji Buka kembali: `isRestMode = false`, `statusSignMode = "BUKA"`, `activeCustomerCount = 2`, `queueCount = 1`.
- Bukti gambar: [02_loket_tutup_sign_dan_hud.png](file:///d:/Projects/tycoon-loket-ppob/docs/screenshots/hardening/02_loket_tutup_sign_dan_hud.png) dan [03_loket_buka_dan_antre.png](file:///d:/Projects/tycoon-loket-ppob/docs/screenshots/hardening/03_loket_buka_dan_antre.png)

---

## 3. Hardening Mandiri (UI, DataStore, Keamanan Remote, NPC, Dunia & Performa)

1. **Sinkronisasi Kode Studio 45/45 Exact:**
   - Gate `sync_verify_all.luau` di mode Edit: **`45/45 modules exact (total 1207498 bytes) | Pruned=0 (none)`**.
2. **Penutupan Modal, Kontrol Sentuh & Drawer HP (`Client`):**
   - Diuji buka-tutup seluruh modal utama: `ShopModal` (`CloseShopBtn`), `QuestModal` (`CloseQuestBtn`), `RebirthModal` (`CloseRebirthBtn`), `CounterPCDrawer` (`ClosePCBtn`, rasio tinggi layar **`0,33`** / 33%), `PaymentDrawer` (`ClosePaymentBtn`, rasio tinggi **`0,33`** / 33%), `ReceiptDrawer` (`CloseReceiptBtn`), `LoketNameModal` (`CloseLoketNameBtn`), dan `ExchangeModal` (`CloseExchangeBtn`).
   - `ExchangeModal` diuji berada di dekat `tukang_parkir` (`[43, 4, 32]`): terbuka normal, menutup lewat tombol/bridge, dan otomatis tertutup saat menjauh melampaui `EXCHANGE_MAX_STAY_DIST` (**22 studs**).
   - Setiap penutupan meninggalkan `anyModalOpen == false`, `GuiService.SelectedObject == nil`, dan `GuiService.TouchControlsEnabled == true`.
   - Bukti gambar Shop UI & HUD: [04_mobile_hud_dan_shop.png](file:///d:/Projects/tycoon-loket-ppob/docs/screenshots/hardening/04_mobile_hud_dan_shop.png)
3. **Persistensi DataStore & Migrasi Skema v1 -> v2 (`Server`):**
   - `simulateDataRoundTrip`: `roundTripOk = true`, `v1MigrationOk = true`, `saveOk = true`, menggunakan sandbox mock `InMemoryMock_v2` saat Studio API dinonaktifkan, dan menjaga `restMode` tetap transient (`false`).
4. **Fuzzing Keamanan Remote & Anti-Exploit (`Server`):**
   - `fuzzAll18Remotes`: menguji **19 remote** dengan **247 pemanggilan** input acak/malformed/duplikat -> `passed = true`, `errors = []`, `mutations = []`.
5. **Isolasi Multiplayer 6 Plot (`Plot_1..Plot_6`):**
   - Saat 6 plot aktif simultan di Playtest 1, transaksi di plot lain tidak membocorkan UI/notif/saldo ke pemilik `Plot_1`.
6. **Hardening Dunia, NPC & Performa Mobile (`fix_06_world_and_npc_hardening.luau`):**
   - `StreamingEnabled = true`, **`0` stray scripts** di aset dekorasi dunia, **`6` plot** dirapikan titik antrean (`minQueuePairDist = 4,105` stud, `minQueueVehicleDist = 5,06` stud) dan orientasi kursi (`plotsSeatOriented = 6`, `seatingPartsNoCollide = 24`), `bridgeWaypointsFixed = 6`, `buTiniGrounded = true`, `warga01Grounded = true`, `wargaPartsDisabled = 108`, `npcAssetPartsUpdated = 219`, relokasi kabel/tiang/brosur (`pole43MovedDy = -2,6`, `pole43CablesRebuilt = 12`, `pole43BrosurMoved = 1`), `ac3PurifierPartsFixed = 2`, `nameplatesScaled = 10`.
   - Crowd throttle aktif otomatis di keramaian (`crowdThrottleActive = true`, `farThrottledCount = 64–72`).

---

## 4. Playtest Live 2 Plot & Bukti Media (`0` Error Output)

- **Plot #1 (`Plot_1` — Gg. Masjid, `"Loket Berkah Warga"`):** Roam 126,5 detik -> masuk kasir -> Transaksi #1 penuh -> Tutup Loket -> AFK 20,5 detik -> Buka kembali -> uji seluruh modal & Shop -> persistence & fuzz test -> teardown bersih.
- **Plot #2 (`Plot_4` — Gg. Mawar, `"Loket Mawar Indah"`):** Video Playtest satu kali rekam (`< 50 MB`) dan screenshot transaksi:
  - Video MP4 (`41,29 MB` / `43.300.108` byte): [hardening_playtest_tutup_buka_dan_transaksi.mp4](file:///d:/Projects/tycoon-loket-ppob/docs/videos/hardening_playtest_tutup_buka_dan_transaksi.mp4)
  - Screenshot transaksi Plot_4 (`1914x810`): [05_plot4_transaksi.png](file:///d:/Projects/tycoon-loket-ppob/docs/screenshots/hardening/05_plot4_transaksi.png)
  - Rangkaian terverifikasi di video: Fasad `Plot_4` hijau `BUKA` -> `TUTUP` (plang merah + pelanggan pergi tenang) -> `BUKA` -> warga `Ibu` & `Pak Agus` datang -> pemain berjalan ke balik `Counter_1` -> `CounterPCDrawer` (`tail4 = "0642"`) -> `PaymentDrawer` (`Rp10.000`) -> `ReceiptDrawer` + ekstrusi struk 3D -> serah terima (`cashAfter = 5338`, `repAfter = 3`, `totalServedAfter = 1`).
- **Console Output Playtest 1 & 2:** **`0` error skrip game, `0` warning skrip game, `0` infinite yield** (hanya log standar Studio DataStore mock, `AnalyticsService`, dan auto-reset kamera MCP).
- **Build Gate Rojo:** `rojo build -o build.rbxl` lulus bersih (`exit code 0`), dan `src/shared/Config/MonetizationConfig.luau` tidak tersentuh sama sekali (`git diff` kosong).

---

## 5. Kritik Diri Sendiri (Jujur: Diperbaiki Sekarang vs Ditunda ke Update Berikutnya)

### Sudah Diperbaiki Sekarang (Wajib Pra-Soft-Launch)
1. **Kehilangan Reputasi Sebelum Masuk Loket:** Sebelumnya pemula yang jalan-jalan melihat kampung langsung terkena penalti saat pelanggan pertama habis sabar; sekarang ada jeda rahmat penuh hingga pemain memasuki loketnya.
2. **Tidak Ada Cara Aman untuk AFK / Keliling Kampung Setelah Mulai Melayani:** Fitur `Tutup/Buka Loket` server-authoritative menyelesaikan masalah penalti reputasi saat pemain mengeksplorasi kampung, berbelanja, atau AFK.
3. **Resiko Softlock Modal & Sentuh HP:** Semua modal kini dipastikan bisa ditutup dengan benar, mengembalikan `TouchControlsEnabled = true`, serta `ExchangeModal` otomatis menutup saat menjauh melebihi radius validasi server (`22` stud).
4. **Kepadatan & Fisika NPC di Jembatan/Gang:** Jalur antrean, jembatan, kursi bebas tabrakan, dan `StreamingEnabled` + `crowdThrottle` menjaga stabilitas FPS HP kelas menengah.

### Sengaja Ditunda ke Update Pasca-Soft-Launch (Beserta Alasannya)
1. **Co-op Shift & Interaksi Antar Pemain di Satu Loket:** Sesuai guardrail pemilik, fitur co-op shift sengaja ditunda setelah MVP soft-launch agar rilis perdana fokus pada kestabilan loop tunggal multiplayer 6 kavling dan tidak menambah kompleksitas sinkronisasi kepemilikan di awal.
2. **Pengisian Game Pass / Developer Product Sungguhan (`MonetizationConfig.luau` id = 0):** Ditunda sampai pemilik membuat asset Game Pass / Developer Product resmi di Creator Dashboard saat siap publish (aturan ketat proyek: dilarang publish/buat produk monetisasi oleh agent).
3. **Uji Device Fisik Roblox Live Server & Latency Jaringan Nyata:** Di Studio, `DataStoreService` otomatis berjalan dengan `InMemoryMock_v2` karena API live DataStore dimatikan oleh Studio; verifikasi write/read DataStore cloud sesungguhnya dan stress-test 6 pemain sungguhan perlu diuji di Private Server setelah pemilik publish soft-launch.
4. **Polesan Imersi Sekunder (Animasi Mikro Ekspresi Warga, Variasi Audio Suara Kampung Lebih Kaya, dan Event Musiman Tambahan):** Tidak menghalangi gameplay inti maupun menyebabkan player drop-off di menit 0–10, sehingga tepat dijadikan konten pembaruan berkala pasca-soft-launch.
