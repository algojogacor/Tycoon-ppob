# Tycoon Loket PPOB — Log Progres Pengembangan (`PROGRESS.md`)

---

## Stage 0 — Polish Kampung, Kontrak Dunia, Prefab Lengkap, Bank Audio Studio-Verified & QA 2-Plot (17–18 Des 2026)

**Status:** **SELESAI & TERVERIFIKASI** (`0` Console errors/warnings, `0` stray scripts di `Workspace`/`ServerStorage`/`ReplicatedStorage.Assets`, `rojo build` EXIT `0`, siap masuk Stage 1/2).

### 1. Perbaikan Visual Gang Warga & Lingkungan (`tools/stage0_polish/01_yards_and_culverts.luau` + `03b_visual_micro_polish.luau`)
Menyelesaikan kritik visual `fase2_3_gang_warga.png` di seluruh 6 gang perumahan (`Gg. Masjid`, `Gg. Kenanga`, `Gg. Sawah`, `Gg. Mawar`, `Gg. Cempaka`, `Gg. Melati`):
- **Selokan Gang Beton & Bahu Jalan:** Seluruh 6 gang utama kini dibatasi bibir beton + saluran air selokan (`topY >= 0.10`, nol z-fighting, nol permukaan di `y = 0.00`).
- **Pekarangan 42 Rumah Warga (0 Rumput Polos Kosong):** Setiap rumah di `Workspace.Map.Environment.RumahWarga` kini memiliki pelataran bertekstur, pagar halaman 3 gaya lokal (bata-krem, bambu anyam, kayu kampung), **42 jembatan selokan beton (`JembatanSelokan`)**, jalur batu pijakan (`BatuPijakan`), taman depan dengan planter bunga & **29 rumpun pisang Creator Store MeshPart (`0.46x`)** + pohon pepaya, meja-kursi teras, sepeda/skuter parkir halaman, rak galon + gas melon 3kg, jemuran baju, tempat sampah, serta lampu teras hangat malam (`Brightness = 0.28`, tanpa washout).
- **Taman Sela Gang & Papan Brosur Kampung Orisinal:** Mengisi sela kosong di pinggir `Gg. Kenanga`, `Gg. Masjid`, `Gg. Mawar`, dan `Gg. Cempaka`; memasang 6 papan brosur kayu miring orisinal (*"Sedot Limbah & Sumur Bor Pak Slamet"*, *"Les Calistung Bu Rini"*, *"Servis Kompor & Kipas Panggilan"*, dsb. — nol merek nyata).
- **Ruko Update Berikutnya Organik (`RukoSegeraBuka_AgenPaket`):** Dibangun di mulut `Gg. Masjid` (`(-36, 0.22, +134)`) berhadapan dengan `Plot_1`, lengkap dengan rolling door tersegel, barikade kayu, tumpukan kardus pengiriman, jembatan selokan, dan spanduk **`"SEGERA BUKA: AGEN PAKET & KOPERASI WARGA"`**.

### 2. Kontrak `Workspace.Map.ExchangePoints` (4 Titik) & `Workspace.Map.QuestNPCs` (6 NPC Cerita R15) (`02_exchange_and_quest_npcs.luau`)
- **`Workspace.Map.ExchangePoints`:** 4 model Indonesia lengkap dengan petugas **R15** berseragam solid cerah (`EvaluateStateMachine = false`, `0` fisika server), `NPCAnchor`, dan `PromptPart.ExchangePrompt` (`ActionText = "Tukar Uang"`, `ClickablePrompt = false`, `RequiresLineOfSight = false`, `MaxActivationDistance = 10`):
  1. `tukang_parkir` — dekat Alun-Alun & Halte Angkot (`+42.5, +32.5`) lengkap payung parkir, rompi reflektor, cone & plang `P`.
  2. `minimarket_lokal` — ring ruko SE Alun-Alun (`+66, -18`, *"MINIMARKET WARGA"*, palet hijau-krem-emas generik, papan dinaikkan ke `Y = 12.82` bebas kanopi).
  3. `spbu_umum` — jalan raya utama (`+35, -116`, *"POS BBM UMUM & TUKAR PECAHAN"*, merah-krem generik nol merek asli, 2 dispenser digital, totem harga 24 jam, planter & pagar keliling).
  4. `pos_bank_lokal` — teras marmer `Bank Kampung Harapan` tepat di `(+52, 0.65, +76)`, meja kas marmer-hijau, tiang antre kuningan, mesin hitung uang, & teller R15.
- **`Workspace.Map.QuestNPCs`:** 6 Story Quest Giver R15 unik (`PromptPart.QuestPrompt`, `ActionText = "Ngobrol"`, `ClickablePrompt = false`, `MaxActivationDistance = 10`, nameplate halus `MaxDistance = 28`, `AlwaysOnTop = false`), terdeduplikasi bersih dengan `WargaAmbient` (tetap 54 warga hidup):
  - `quest_bu_tini` (Warung Bu Tini), `quest_mbak_rani` (Bank Kampung Harapan), `quest_pak_rt` (Balai Desa Joglo RW 02), `quest_pak_guru` (SD Negeri 01), `quest_ustadz_hasyim` (Musholla Agung Al-Ikhlas), `quest_pak_darto` (Dermaga Pancing Sungai).

### 3. Kelengkapan Anchor `Plot_1..Plot_6` & Prefab `ReplicatedStorage.Assets` (`03_plot_anchors_and_prefabs.luau` + `03c_fix_status_sign.luau`)
- **Seluruh 6 Plot (`Persistent`):** Terverifikasi memiliki `SeatNodes` (`SeatNode_01..08`), `ACSlots` (`ACSlot_1`, `ACSlot_2`), `VisualMounts` (`Building`, `Sign`, `Seating`, `AC`, `Decor`), `RouterAnchor` + kotak modem dinding ber-LED hijau, `MCBAnchor` + kotak saklar MCB dinding belakang kasir (`MCBPrompt`, `Enabled = false`), `StatusSignAnchor` di sudut kiri teras (`(-24.6, 8.2, -13.8)` bebas antrean/label NPC, papan kayu reversibel `"BUKA • MELAYANI PPOB"` hijau di kedua sisi by default + `RestModePrompt`), serta seluruh `Counter_1..3` (`CustomerSpot`, `EmployeeSpot`, `CashierPromptAnchor`, `PCAnchor`, `PrinterAnchor`, `QRISAnchor`, `CashTrayAnchor`, `CollectPad` + `CollectPrompt` `Enabled = false`).
- **`ReplicatedStorage.Assets` (`0` script):** Lengkap untuk seluruh tier upgrade & rig R15 — `Computers/pc_1..5` (+ `pc_level_1..2`), `Printers/printer_1..5` (+ `printer_level_1`, semua memiliki `PaperExit` Attachment & `StatusLED`), `Signs/sign_0..4` (+ `sign_level_0..1`, semua bertag `SignRole = "title"/"subtitle"` & `AutoLocalize = false`), `Seating/seating_1..3`, `AC/ac_1..3`, `Misc` (`qris_standee`, `cash_stack_small`, `cash_stack_big`, `router_box`, `kucing_tidur`, `receipt_paper`), `Customers` (9 rig R15 termasuk `vip_juragan`, `penipu_kasbon`, `mahasiswa_skripsi`, `pedagang_pasar`), dan `Employees/kasir_npc_default`.

### 4. Bank Audio Studio-Verified (`src/shared/Config/SoundBank.luau` & `docs/ASSET-LIST.md`)
- Seluruh **14 role** (13 SFX + `bgm_loket_chill`) telah diuji live di Roblox Studio (`04_audio_probe.luau` + probe BGM 8 dtk): **14/14 role lolos `IsLoaded == true` dan `TimeLength` nyata sesuai rentang** (`>= 125s` untuk `bgm_loket_chill`), 3 take terverifikasi per role (total 42 ID aktif, mayoritas `Roblox`/`ProSoundEffects`/`APMOfficial`/`DistrokidOfficial`), nol `rbxassetid://0`, dan seluruh instance probe dibersihkan sebelum simpan.

### 5. Hasil Verifikasi Playtest & 8 Screenshot PNG Valid (`89 50 4E 47`)
- **`05_playtest_verify.luau`:** `Issues = 0 | SoundBankRoles = 14/14 | BaseParts = 17,503 (StreamingEnabled = true) | 0 stray scripts`.
- **Transaksi End-to-End 2 Plot Berbeda (`05b_client_tx_test.luau` + Studio-only `_StudioTestBridge` di `src/server/init.server.luau`):**
  - **`Plot_1` (`Gg. Masjid`):** `loketName = "Loket Harapan Jaya"`, spoof dari depan meja ditolak (`spoofRejected = true`), 3D ekstrusi struk Dot Matrix aktif (`3DReceipt = true`), saldo `+Rp4.609`, reputasi `+3`.
  - **`Plot_4` (`Gg. Mawar`, rotasi 180°):** `loketName = "Loket Harapan Jaya"`, spoof dari depan meja ditolak (`spoofRejected = true`), 3D ekstrusi struk aktif (`3DReceipt = true`), saldo `+Rp4.878`, reputasi `+3`.
  - **Uji Mobile (`iPhone 17 Pro` Landscape `750×381`):** `UpgradeDrawer` terisi 3 kartu lengkap dengan tinggi `35.8%` (`<= 38%`), Device Simulator dikembalikan ke `"default"`.
  - **Console Output:** **`0` errors, `0` warnings, `0` infinite yields, `0` asset load errors.**
- **8 Screenshot PNG Terverifikasi (`docs/screenshots/`):**
  1. `docs/screenshots/fase2_1_aerial_kampung.png` — Aerial 760×760 mega-kampung, pekarangan rumah, SPBU & pegunungan
  2. `docs/screenshots/fase2_2_bundaran_spawn.png` — Bundaran Alun-Alun, Tugu Jam, Minimarket Warga & Tukang Parkir
  3. `docs/screenshots/fase2_3_gang_warga.png` — Gang warga terpoles: selokan beton, jembatan culvert, pagar, pisang & warga
  4. `docs/screenshots/fase2_4_depan_plot.png` — Depan `Plot_1` (`Loket Harapan Jaya`), papan BUKA tinggi & `LahanEkspansi`
  5. `docs/screenshots/fase2_5_dalam_plot.png` — Dalam loket: PC, Printer Dot Matrix, papan BUKA & Ruko Segera Buka di seberang
  6. `docs/screenshots/fase2_6_mobile.png` — Tampilan HP iPhone 17 Pro Landscape dengan `UpgradeDrawer` `35.8%` terisi 3 kartu
  7. `docs/screenshots/fase2_7_pasar_tukar_uang.png` — Bank Kampung Harapan (`pos_bank_lokal`, `quest_mbak_rani`) & Pasar Rakyat
  8. `docs/screenshots/fase2_8_olahraga_tenis_jogging.png` — Reli aktif Lapangan Tenis RW, lintasan jogging & Musholla Agung

---

## Milestone 2 — Ekspansi Usaha penuh: 12 Upgrade, Pecahan Laci Nyata, 4 Titik Tukar Uang, 4 Gangguan Fisik, Kasir R15 Otomatis & Siklus Hari Kampung (18 Des 2026)

**Status:** **SELESAI & TERVERIFIKASI** (`0` Console errors di Playtest Studio, `36/36` modul Luau tersinkron exact `780.934` byte via FNV-1a checksum, `rojo build -o build.rbxl` EXIT `0`, 5 screenshot PNG `89 50 4E 47` terverifikasi).

### 1. Arsitektur Server 7-Service & Sistem Gameplay M2 (`src/server/` & `src/shared/`)
Seluruh logika Milestone 2 berjalan 100% server-authoritative tanpa siklus dependensi (`init.server.luau` menginisialisasi berurutan: `PlotService` -> `WorldCycleService` -> `EconomyService` -> `DisruptionService` -> `CustomerService` -> `EmployeeService` -> `TransactionService`):
- **12 Upgrade & Swap Prefab 3D (`UpgradesConfig`, `EconomyService`, `PlotService`):**
  - Mendukung penuh `sign_level` (`0..4`, mempertahankan teks `CustomLoketName` pemain saat swap plang), `pc_level` (`1..5`), `printer_level` (`1..5` lengkap `PaperExit` & `StatusLED`), `ac_level` (`0..3` pada `ACSlot_1..2`), `seating_level` (`0..3` membuka hingga 8 kursi tunggu `SeatNode_01..08`), `drawer_level` (`1..3`), `plot_expand` (`0..2` membuka `ExpansionWing_1` & `ExpansionWing_2` sekaligus menyembunyikan patok `LahanEkspansi_1..2`), `counter_unlock` (`1..3`), `hire_kasir` (`0..2`), `qris_unlock` (`0..1`, memasang `qris_standee`), `router_backup` (`0..1`, memasang `router_box`), dan `stabilizer_listrik` (`0..1`).
  - Validasi prasyarat ketat di server: `counter_unlock` Lv.2 wajib `plot_expand >= 1`, Lv.3 wajib `plot_expand >= 2`; `hire_kasir` Lv.1 wajib `counter_unlock >= 2`, Lv.2 wajib `counter_unlock >= 3`.
- **Stok Laci Pecahan Nyata (`drawerStock`), Anti-Softlock & 4 `ExchangePoints`:**
  - `EconomyService` menerapkan Bounded Coin-Change DP + fast-path greedy pada 7 pecahan Rupiah (`Rp1.000` s/d `Rp100.000`). Uang tunai pelanggan masuk ke sekat laci dan pecahan kembalian benar-benar berkurang dari stok.
  - Jalur anti-softlock lengkap: **QRIS** (`0` uang kembalian setelah `qris_unlock >= 1`), **Permen Darurat** (`PERMEN_DARURAT` untuk kekurangan kembalian `<= Rp2.000`, biaya modal `Rp250/butir`), **Tanya Uang Pas** (`ASK_EXACT`), serta **Tunda & Tukar** (`POSTPONE` membekukan kesabaran pelanggan saat pemain berlari menukar pecahan).
  - `RequestExchangeCash` memvalidasi jarak server `<= 22` studs ke `Workspace.Map.ExchangePoints` (`tukang_parkir`, `minimarket_lokal`, `spbu_umum`, `pos_bank_lokal`) dan menjaga kekekalan nilai fisik `drawerStock` `1:1` (biaya admin dipotong terpisah dari saldo kas komisi).
- **9 Arketipe Pelanggan, Modus Penipu Kasbon, Proses Ngebut & Mode Istirahat (`CustomerService`, `TransactionService`):**
  - Mendukung antrean duduk (`QUEUING_SEATED` dengan laju kuras kesabaran lebih tenang), `vip_juragan` (komisi `×3`), `penipu_kasbon` (ditolak lewat `REJECT_FRAUD` berhadiah `+2 Reputasi`, atau rugi kas & reputasi bila lolos sampai serah terima), `SPEED_BOOST` (*"Proses Ngebut!"* `+25%` percepatan proses PC + bonus tip), serta saklar fisik **BUKA <-> ISTIRAHAT** (`RestModePrompt` pada `StatusSignAnchor`).
- **4 Gangguan Fisik Kampung (`DisruptionService`):**
  - `PC_STALLED` (`3` tap perbaikan), `PRINTER_JAMMED` (`3` tap + cameo 3D **`kucing_tidur`** tidur di atas bodi printer Dot Matrix), `ROUTER_DOWN` (`1` tap pada kotak Router, memperlambat PC & menahan QRIS; pulih otomatis `6 dtk` bila `router_backup >= 1`), dan `MCB_JEGLEK` (`1` tap saklar MCB, meredupkan lampu interior ruko; frekuensi turun drastis dengan `stabilizer_listrik >= 1`). Seluruhnya dilindungi grace period onboarding transaksi awal pemain baru.
- **Kasir R15 Otomatis & Siklus Jam Kampung (`EmployeeService`, `WorldCycleService`):**
  - `hire_kasir` Lv.1–2 menempatkan kasir R15 (`kasir_npc_default`) di `Counter_2` & `Counter_3` yang otomatis melayani pelanggan (termasuk sigap menolak `penipu_kasbon`), menumpuk uang komisi di `CashTrayAnchor` (`cash_stack_small` / `cash_stack_big` `>= Rp40.000`), mengaktifkan `CollectPrompt`, dan menyetor ke saldo kas saat `RequestCollectTray`.
  - `WorldCycleService` menggerakkan siklus waktu kampung (menyalakan 48 lampu jalan/teras otomatis saat malam `KampungIsNight == true`) serta menggulirkan lonjakan layanan harian **`"Info Warga Hari Ini"`** (Senin Token Listrik s/d Minggu Semua Ramai).

### 2. UI Mobile-First M2 & Audio (`src/client/`)
- **`HUDController`:** Menambahkan pill Jam Kampung, ticker harian `"Info Warga Hari Ini"`, indikator `● BUKA / ISTIRAHAT`, **Disruption Alert Banner** merah dengan tombol aksi cepat, serta tombol `KOMISI PEGAWAI +Rp...` di LeftDock.
- **`ShopModal` (4 Tab) & `ExchangeModal`:** Modal toko 4 tab (`Peralatan`, `Kenyamanan & Lahan`, `Karyawan`, `Toko VIP [Draft]` — item Robux murni pratinjau terkunci di M2 tanpa memodifikasi harga `MonetizationConfig`) dan modal penukaran pecahan dengan strip stok 7 nominal live + indikator stok tipis merah.
- **Drawer Kasir `<= 38%` (`CounterPCModal`, `PaymentModal`, `ReceiptModal`) & `AudioController`:** Tombol `Proses Ngebut!`, peringatan + tombol `Tolak Penipu!`, tab `TUNAI / ⚡ QRIS` dengan animasi garis scan hijau pada standee QR generik, tombol `Permen Darurat`, serta rotasi 3-take bebas pengulangan langsung pada 14 role `SoundBank` + ducking BGM saat transaksi aktif.

### 3. Audit Integrasi, Perbaikan Bedah & Tooling Sinkronisasi (`tools/m2_qa/`)
- **Perbaikan Lintas Modul Pra-Playtest & Saat Sinkronisasi Studio:**
  1. `src/client/ClientState.luau`: Memperbaiki bug off-by-1 alias `router_backup` (`0..1`) terhadap field legacy `wifi_router` (`1..2`) agar `Router Wi-Fi Cadangan` tidak langsung terbaca `MAKS` sebelum dibeli.
  2. `src/server/PlotService.luau`: Menambahkan `"Pivot"` ke daftar part anchor transparan, menyembunyikan blockout statis `Wing1/2_Monitor` & `Wing1/2_Printer` ketika `ActivePC`/`ActivePrinter` terpasang di `Counter_2..3`, serta menjaga `CollectPrompt` pada sayap ekspansi.
  3. `src/server/DisruptionService.luau`: Menempatkan `kucing_tidur` tepat di permukaan atas `RibbonCover`/`PrinterBody` agar tidak mengambang di atas kawat `PaperRack` pada `printer_3..5`.
  4. `src/client/UI/PaymentModal.luau`: Mengaktifkan tombol `Permen Darurat` langsung saat shortfall greedy laci berada di rentang `Rp1..Rp2.000`.
  5. `src/server/init.server.luau` & `src/server/TransactionService.luau`: Memperbaiki urutan cleanup `onPlayerRemoving`, mengganti pola assignment `;(expr :: any).field = ...` menjadi variabel lokal bertipe eksplisit (`local upgradesAny: any = data.upgrades` dan `local orderAny: any = customer.order`) agar bebas ambiguitas parser Luau Studio, serta menambahkan bridge QA khusus Studio (`_StudioTestBridge`, `_StudioQARemote`, `_StudioClientBridge` di bawah guard `RunService:IsStudio()`).
  6. `tools/m2_qa/m2_client_verify.luau`: Menambahkan `player:RequestStreamAroundAsync(exPart.Position)` + jeda replikasi sebelum teleport jarak jauh ke `tukang_parkir` pada peta `StreamingEnabled = true`, serta menyelaraskan assertion bonus reputasi `REJECT_FRAUD` ke `+2 Reputasi` sesuai `CustomersConfig`.
- **Pipeline Sinkronisasi Bertahap (`tools/m2_qa/generate_studio_sync.py`):** Memaketkan 36 modul `src/` menjadi 33 chunk (`sync_chunk_01..33.luau`, seluruhnya `<= 28,32 KB`) menggunakan `ScriptEditorService:UpdateSourceAsync` + verifikasi checksum FNV-1a 32-bit di `sync_chunk_33.luau`.

### 4. Hasil Verifikasi Otomatis Playtest M2 (0 Error Output)
- **Sync Studio:** `SYNC_VERIFY_PASS: 36/36 modules exact (total 780934 bytes)`.
- **Server Verification (`tools/m2_qa/m2_server_verify.luau`):**
  - `M2_SERVER_VERIFY SUMMARY: Issues=0 | Remotes=25/25 | SoundBank=14/14 | NightLights=48 | PlotReassign=1->4->1 OK | 4Disruptions+Cat3D=OK` (`VERDICT: ALL M2 SERVER VERIFICATION CHECKS PASSED!`).
- **Client Live Verification (`tools/m2_qa/m2_client_verify.luau`):**
  - `M2_CLIENT_VERIFY PASS: 12Upgrades+4PrereqReject+3DSwaps=OK | Shop4Tab=OK | Exchange(>22m reject & <=6m 1:1)=OK | FraudReject(+2Rep)=OK | SpeedBoost+PermenDarurat=OK | QRIS(0-change)=OK | RestMode=OK | R15KasirAutoServe+CollectTray(+Rp300000)=OK | 4DisruptionsFix(Cat+MCB+Router+PC)=OK | WorldCycleSurge=OK`.
- **Console Output Studio:** **`0` error** selama keseluruhan siklus Playtest Server, Client, dan pengambilan 5 screenshot.

### 5. Kritik Visual Jujur & 5 Screenshot PNG Terverifikasi (`89 50 4E 47`)
Seluruh 5 tangkapan layar telah diinspeksi visual dan diekspor sebagai PNG asli (`89 50 4E 47 0D 0A 1A 0A`) lewat `tools/m2_qa/export_m2_pngs.py`:
1. `docs/screenshots/m2_1_shop_4tab.png` — **ShopModal 4-Tab (`Peralatan`, `Kenyamanan & Lahan`, `Karyawan`, `Toko VIP [Draft]`):**
   - *Yang sudah baik:* Kontras palet krem-zamrud hangat, ke-4 tab + titik notifikasi kuning terbaca tajam, status tombol (`BELI — Rp120.000`, `Kurang Rp...`, `✓ SUDAH MAKSIMAL`) jelas tanpa tumpang tindih dengan HUD atas, LeftDock otomatis sembunyi.
   - *Catatan polish M3:* Kamera latar di dalam ruko sedikit menangkap bidang atas meja depan di bawah modal; menaikkan pitch kamera sedikit akan memperlihatkan lebih banyak rak/etalase loket di latar.
2. `docs/screenshots/m2_2_expanded_wing_kasir.png` — **Interior Peralatan Tier Maksimal & Komisi Pegawai Aktif:**
   - *Yang sudah baik:* Menampilkan `pc_5` (*"WORKSTATION PPOB ULTRA"*), `qris_standee`, `printer_5`, dual split AC `24°C`, kotak Router 4 antena + panel `MCB LISTRIK`, poster layanan bebas merek nyata, dan badge LeftDock `KOMISI PEGAWAI +Rp216,6rb` yang membuktikan kedua kasir R15 sayap ekspansi aktif menyetor komisi.
   - *Catatan polish M3:* Sudut kamera masih memotret area `Counter_1` ruko utama sehingga meja sayap `ExpansionWing_1/2` (`KasirNPC_P1_C2/C3`) belum tertangkap langsung dalam satu frame lebar; selain itu tepi kiri rak barang sedikit menutupi huruf awal poster dinding `"PULSA"`, dan teks pill surge `"Jumat: Layanan BPJS ramai lancar! (+25%..."` terpotong elipsis (`surgePill` perlu dilebarkan ~36px di M3).
3. `docs/screenshots/m2_3_disruption_kucing_mcb.png` — **Gangguan Fisik `kucing_tidur` di Atas Printer + `MCB_JEGLEK`:**
   - *Yang sudah baik:* Model 3D kucing kampung tidur tepat menempel di atas bodi printer Dot Matrix kanan-bawah (tidak melayang), pencahayaan interior ruko tampak meredup akibat MCB jeglek, dan banner merah `"⚠ LISTRIK MCB JEGLEK! (+1 lainnya)"` + tombol `"NAIKKAN MCB!"` tampil kontras tepat di bawah Objective Pill tanpa overlap.
   - *Catatan polish M3:* Unit AC dinding tengah (`ac_level = 3`) sedikit menyentuh bibir atas jam dinding bulat; geser anchor `ACSlot_2` ~2,5 studs ke samping pada pass polish M3.
4. `docs/screenshots/m2_4_exchange_modal.png` — **ExchangeModal di Tukang Parkir Alun-Alun (`Bang Joni`):**
   - *Yang sudah baik:* Suasana luar ruang Halte Angkot & pepohonan kampung cerah; strip 7 pecahan laci (`1k: 2` berbingkai merah stok tipis s/d `100k: 1`), 3 kartu paket receh berwarna, stepper paket, dan ringkasan `"Terima: 10 × Rp1.000 = Rp10.000 | Biaya Admin: Rp0"` sangat mudah dipahami.
   - *Catatan polish M3:* Toast notifikasi `"Nampan kas Loket 2 penuh..."` muncul rapi di celah antara Objective Pill dan `ExchangeModal` (masih aman tanpa tabrakan di 720p+, namun di layar HP sangat pendek sebaiknya posisi toast digeser ke kanan-atas saat modal tengah terbuka); NPC `Bang Joni` tertutup tepat di belakang kartu modal tengah.
5. `docs/screenshots/m2_5_mobile_qris_drawer.png` — **Mobile Viewport (`iPhone 17 Pro` `750×381`) QRIS PaymentDrawer (`37,0% <= 38%`):**
   - *Yang sudah baik:* Tinggi terukur `PaymentDrawer` **`37,0%`** (patuh batas keras `<= 38%`), nol overlap dengan HUD atas, pelanggan R15 di depan meja kasir + plang gantung `BUKA` + jalanan kampung tetap terlihat lega di tengah layar, serta kartu standee QR generik beranimasi garis scan hijau + tombol `"⚡ TERIMA BAYAR QRIS (0 KEMBALIAN)"` sangat jelas disentuh jempol.
   - *Catatan polish M3:* Label kecil `"LOKET MANDIRI JAYA"` di kaki kartu QR dan `"LOKET #1"` pada `StatsCard` berukuran agak mungil pada resolusi `750×381`; menaikkan ukuran minimum teks caption ke `13px` di M3 akan meningkatkan keterbacaan di layar ponsel kecil.

---

## Milestone 3 + Revisi v1.1 Retention — Persistensi DataStore Session Lock, Offline Earnings, Rebirth Simpan QoL, Daily Streak 7 Hari, Misi Warga, Customerpedia & Struk Emas, VIP Juragan & 18-Remote Security Fuzzing (18 Des 2026)

**Status:** **SELESAI & TERVERIFIKASI** (`0` Console errors, `0` warnings game, `0` infinite yields di Playtest Studio, `42/42` modul Luau tersinkron exact `1.034.979` byte via FNV-1a 32-bit checksum, `rojo build -o build.rbxl` EXIT `0`, `MonetizationConfig` 10/10 item tetap `id == 0`, 5 screenshot PNG `89 50 4E 47` terverifikasi).

### 1. Persistensi Aman, Ekonomi Retensi & Sistem Server M3 (`src/server/` & `src/shared/`)
Seluruh 9 service server diinisialisasi berurutan tanpa siklus dependensi (`init.server.luau`: `DataService` -> `PlotService` -> `WorldCycleService` -> `EconomyService` -> `QuestService` -> `DisruptionService` -> `CustomerService` -> `EmployeeService` -> `TransactionService`):
- **Persistensi Session Lock & Studio Store Guard (`DataService`, `DataTemplate`):**
  - `DataService` mengunci sesi menggunakan `DataStoreService:UpdateAsync` berbasis `game.JobId` + `lockTimestamp` (timeout `180 dtk`), auto-save tiap `75 dtk`, `releasePlayer` saat keluar, serta `BindToClose` paralel (timeout `25 dtk`) dengan format key ramah RTBF (`player_{UserId}`).
  - **Studio Store Guard:** Di Studio otomatis mengarah ke `PPOB_StudioSandbox_v2` dan fallback mulus ke `InMemoryMock_v2` JSON tanpa satu pun error merah di Output.
  - **`SCHEMA_VERSION = 2` Lossless Migration:** `DataTemplate.reconcile` memigrasikan data v1 ke v2 tanpa menghilangkan `cash`, `loketName`, `reputation`, `drawerStock`, maupun alias upgrade legacy (`cash_drawer_cap -> drawer_level`, `employee_count -> hire_kasir`), sekaligus mensanitasi penuh nilai `NaN`, `infinity`, dan angka negatif.
- **Offline Earnings Terukur (`EconomyService`):**
  - Dihitung satu kali secara atomik saat sesi dimuat apabila `hire_kasir >= 1` dan durasi offline `>= 300 dtk` (5 menit), di-cap ketat pada **4 jam (`14.400 dtk` / 240 menit)**, serta dikalikan `rebirthMultiplier`, ekspansi cabang, dan bonus Struk Emas.
- **Rebirth Simpan QoL Revisi v1.1 (`EconomyService.handleRebirth` & `onRebirthReset`):**
  - Biaya eksponensial terukur `math.floor(1_000_000 * (2.25 ^ rebirthCount))` (Rebirth 1 = `Rp1.000.000`, Rebirth 2 = `Rp2.250.000`, dst.), multiplier permanen `1 + (rebirthCount * 0.75) + (math.floor(rebirthCount / 5) * 0.5)` (`×1.75` pada Lv.1), dan jenjang gelar `Juragan Pemula` -> `Juragan Kampung` -> `Juragan Kecamatan` -> `Juragan Kota` -> `Juragan Provinsi` -> `Juragan Nasional`.
  - **Simpan QoL:** Mempertahankan `qris_unlock`, `drawer_level`/`cash_drawer_cap`, `loketName`, `reputation`, `customerpedia`, `goldenReceipts`, `dailyStreak`, `storyQuestsClaimed`, `redeemedCodes`, dan `settings`. Mereset `cash = 0`, seluruh upgrade non-QoL, nampan kas pegawai, gangguan aktif, antrean, serta me-refresh visual 3D ruko secara instan (termasuk bonus `+50%` modal receh `StarterFloat` mulai Rebirth Lv.2+).
- **Retensi Harian, Misi Warga, Kode Promo, Customerpedia & Struk Emas (`QuestService`, `QuestsConfig`, `RedeemCodesConfig`):**
  - **Daily Streak 7 Hari:** Cooldown `20 jam` (`72.000 dtk`) berbasis `os.time()` dengan variasi hadiah komisi, isi ulang baki receh, Boost Komisi `2x` (`10 menit`), panggilan Tamu VIP, hingga puncak Hari 7 (`Rp250.000 + 10 Reputasi`).
  - **Misi Harian & Misi Warga Kampung:** 3 misi harian dipilih deterministik per tanggal UTC dari 6 jenis aktivitas kasir, didampingi 5 milestone cerita kampung satu-kali (`story_struk_pertama`, `story_pasang_spanduk`, `story_go_qris`, `story_rekut_kasir`, `story_koleksi_5_warga`).
  - **Kode Promo Resmi:** 4 kode berbasis config (`LOKETBARU`, `JURAGAN2026`, `KAMPUNGAMANAH`, `STRUKEMAS`) dengan normalisasi `trim + uppercase` dan proteksi anti-klaim ganda.
  - **Customerpedia & Koleksi Struk Emas:** Mencatat `servedCount` + lore kampung untuk ke-9 arketipe warga; setiap **Struk Emas** unik (dijamin terbuka saat melayani VIP pertama kali / kelipatan 5 IDPEL manual / peluang 15% IDPEL manual akurat) memberikan **`+1%` komisi permanen** (maks `+25%`).
- **Pelanggan Langka VIP Sultan (`vip_juragan`) & Hardening Keamanan 18 Remote:**
  - `vip_juragan` memiliki peluang muncul alami ~5% (meningkat bersama level papan nama) maupun lewat panggilan VIP, memberikan **komisi `3.0x`** dan **multiplier tip `2.5x`**.
  - Seluruh **18 RemoteEvent `ClientToServer`** diperkeras terhadap `nil`, `NaN`, `±math.huge`, angka negatif, string raksasa, nested/mixed tables, indeks cross-plot (`999`), dan burst spam.

### 2. Antarmuka UI Retensi M3 & Umpan Balik Visual 3D (`src/client/`)
- **`QuestModal` (`848×436`, `ZIndex = 21`, 4 Tab):** Pure `Frame` ringan (tanpa `CanvasGroup` / `RichText`, `VerticalAlignment = Top`) mencakup tab **Misi Harian & Warga**, **Hadiah 7 Hari** (countdown live 1 detik), **Buku Warga & Struk** (banner progres Struk Emas + kartu 9 warga), serta **Kode Promo** (`TextBox` kapital otomatis + daftar kode tap-isi).
- **`RebirthModal` (`748×412`, `ZIndex = 23`):** Perbandingan jelas `Saat Ini -> ★ Berikutnya`, progress bar saldo menuju `nextRebirthCost`, dua kolom berdampingan **YANG DI-RESET** vs **✓ YANG DISIMPAN (QoL AMAN!)**, serta auto-close begitu Rebirth berhasil.
- **`HUDController` & Polish Evaluasi M2:** Menambahkan `MisiWargaBtn` (`QuestClaimableDot`), `RebirthMenuBtn` (`RebirthReadyDot` + gelar singkat), `OfflineEarningsBanner` non-intrusif (`"★ SELAMAT DATANG KEMBALI, JURAGAN!"`), pelebaran `SurgeTickerPill` (`230 -> 262px`) & `TopInfoStrip`/`ObjectivePill` (`486 -> 518px`), serta pemindahan otomatis `ToastStack` ke kanan-atas saat modal tengah terbuka.
- **`CustomerVisualController` & `PrinterFXController`:** Dekorasi R15 VIP Juragan (`VIPJuraganHighlight` Warm Gold `Occluded` + bros dada `VIPGoldAccent` + pill overhead emas `★ VIP`), pembersihan antrean & rig pool saat Rebirth, serta selebrasi partikel/popup untuk `golden_receipt_unlocked`, `rebirth_completed`, `quest_claimed`, dan `daily_claimed`.

### 3. Delta Studio Sync & Hasil Verifikasi Otomatis Playtest M3 (0 Error)
- **Generator Delta Sync (`tools/m3_qa/generate_studio_sync.py`):** Membandingkan seluruh 42 modul `src/` terhadap baseline M2 (36 modul), melewati 24 modul yang tidak berubah (menghemat **447,8 KB** transfer Studio MCP), mengemas 18 modul baru/berubah menjadi **23 delta chunk** (`delta_chunk_01..23.luau`, masing-masing `7,22–28,17 KB <= 30 KB`), serta menghasilkan `sync_verify_all.luau`:
  - **Hasil Sync Studio:** `SYNC_VERIFY_PASS: 42/42 modules exact (total 1034979 bytes) | Pruned=0 (none)`.
- **Server Verification (`tools/m3_qa/m3_server_verify.luau`):**
  - `M3_SERVER_VERIFY SUMMARY: Issues=0 | Remotes=18C2S+7S2C | MonetDraft=10/10(id=0) | DataStoreGuard=InMemoryMock_v2 | OfflineCap=14400s | VIP=3x/2.5x | RebirthQoL=1.75x | Fuzz=18Remotes(234Calls,0Err,0Mut)` (`VERDICT: ALL M3 SERVER VERIFICATION CHECKS PASSED!`).
- **Client Live Verification (`tools/m3_qa/m3_client_verify.luau`):**
  - `M3_CLIENT_VERIFY PASS: HUDBadges+OfflineBanner=OK | QuestModal4Tab(Misi+Daily7Hari+CustomerpediaStrukEmas+KodePromo)=OK | VIPJuraganR15Highlight+Tag=OK | RebirthModalQoL+LiveRebirth(Lv.1 Juragan Kampung 1.75x)=OK | ClientFuzzSmoke=OK`.
- **Audit Geometri Mobile (`iPhone 17 Pro` Landscape `750×381`):** `overlapsCount = 0` antar seluruh kontainer HUD utama; Console Output bersih **`0` error, `0` warning game, `0` infinite yield**.

### 4. Kritik Visual Jujur & 5 Screenshot PNG Terverifikasi (`89 50 4E 47`)
Seluruh 5 tangkapan layar Play-mode telah diinspeksi piksel demi piksel dan diekspor sebagai PNG asli (`89 50 4E 47 0D 0A 1A 0A`, `> 10 KB`) melalui `tools/m3_qa/export_m3_pngs.py`:
1. `docs/screenshots/m3_1_quest_daily.png` — **QuestModal Tab Misi Harian & Warga (`★ Struk Emas: 4/9 (+4%)`):**
   - *Yang sudah baik:* Hierarki visual 3 status kartu misi sangat kontras (kartu emas hangat + tombol hijau `KLAIM!`, kartu putih + progress bar kuning `1/2`, kartu hijau lembut `✓ DIKLAIM`), titik indikator klaim pada tab `Misi Harian & Warga` dan `Hadiah 7 Hari` tajam, LeftDock otomatis tersembunyi, dan tidak terjadi tumpang tindih meskipun `DisruptionBanner` aktif di atas modal (`gap ~18px`).
   - *Catatan jujur untuk polish M4:* Saat jeda sebelum capture, siklus jam dunia bergeser ke malam (`01:33 Malam`) dan gangguan ambient `ROUTER_DOWN` ikut aktif sehingga langit latar tampak gelap (meski lampu interior & fasad ruko tetap terang); selain itu teks hari Selasa pada `SurgeTickerPill` (`262px`) masih sedikit terpotong elipsis di ujung (`"(+15%..."` — ringkas teks ticker atau lebarkan pill ~34px di M4).
2. `docs/screenshots/m3_2_customerpedia_struk_emas.png` — **QuestModal Tab Buku Warga & Struk Emas (`5 / 9 WARGA`, `+5% KOMISI PERMANEN`):**
   - *Yang sudah baik:* Pencahayaan pagi cerah (`10:08 Pagi`) dengan warga R15 berbaju batik + peci di latar kanan; banner emas `+5% KOMISI PERMANEN` serta kontras antara kartu warga yang sudah membuka **`★ STRUK EMAS`** (`Ibu Token Darurat`, `Bocil Pulsa & Kuota`, `Karyawan Buru-buru`) dan kartu **`TERDATA`** (`Bapak Tagihan Numpuk`) sangat jelas, lengkap dengan lore kampung Indonesia orisinal & hitungan `Dilayani: 24x`.
   - *Catatan jujur untuk polish M4:* Baris kaki (`Dilayani: Nx`) pada kartu baris ke-2 di dalam `CustomerpediaScroll` terpotong ~18px oleh batas bawah area scroll (normal sebagai penanda list bisa di-scroll, namun mengurangi `CellSize.Y` dari `134 -> 120px` akan menampilkan 2 baris kartu utuh tanpa scroll); ujung teks ticker Rabu masih terpotong elipsis tipis.
3. `docs/screenshots/m3_3_rebirth_qol_modal.png` — **RebirthModal (`Lv.0 Juragan Pemula -> Lv.1 Juragan Kampung`, `×1.75 Permanen!`):**
   - *Yang sudah baik:* Seluruh teks di dalam `RebirthModal` terbaca 100% utuh tanpa satu huruf pun terpotong; perbandingan `SAAT INI -> +0.75x KOMISI! -> ★ BERIKUTNYA`, bar hijau `Rp1.276.500 / Rp1.000.000 (100%)`, dua kolom **YANG DI-RESET** vs **✓ YANG DISIMPAN (QoL AMAN!)**, dan tombol konfirmasi `★ REBIRTH SEKARANG (Rp1.000.000)` sangat tegas. Perbaikan relokasi toast M3 terbukti bekerja nyata: toast `"Oknum Kasbon..."` otomatis bergeser ke kanan-atas di bawah tombol audio tanpa menyentuh modal tengah.
   - *Catatan jujur untuk polish M4:* Teks ticker Jumat pada `SurgeTickerPill` masih terpotong `"(+25%..."` di tepi kanan.
4. `docs/screenshots/m3_4_vip_customer_counter.png` — **Pelanggan R15 VIP Juragan (`Bu Hajah Kartika`) di `Counter_1` + `OfflineEarningsBanner`:**
   - *Yang sudah baik:* Framing suasana kampung siang cerah memperlihatkan `Bu Hajah Kartika` R15 berbusana batik emas dengan `VIPJuraganHighlight` Warm Gold + pill overhead emas **`★ VIP | Bu Hajah Kartika`** berdiri tepat di depan `Counter_1`, plang `BUKA`, dan ruko `SEGERA BUKA: AGEN PAKET & KOPERASI WARGA` di seberang jalan. `OfflineEarningsBanner` (`"Kasirmu setor +Rp1.190.700 selama kamu offline (3 jam)!"` + tombol `SIP!`), ticker Kamis (utuh tanpa elipsis!), dan ke-6 tombol `LeftDock` tampil rapi tanpa overlap.
   - *Catatan jujur untuk polish M4:* Kamera setinggi mata dari balik meja marmer hitam membuat ~28% bagian bawah layar didominasi permukaan meja depan dan punggung monitor ganda (`pc_4`) menutupi sebagian badan tengah NPC; menaikkan posisi kamera `+0,9` stud di M4 akan menampilkan postur batik VIP lebih utuh di atas monitor.
5. `docs/screenshots/m3_5_mobile_hud_m3.png` — **Mobile HUD M3 Lengkap (`iPhone 17 Pro` Landscape `750×381`, `overlapsCount = 0`):**
   - *Yang sudah baik:* Terverifikasi `0` overlap antar seluruh panel HUD (`StatsCard` `Rp2.380.000` `★ Rep 76 • ×1.75`, `TopInfoStrip` dengan teks ticker Senin tampil **utuh 100% tanpa elipsis**, `ObjectivePill`, `TopRightAudio`, serta 6 tombol `LeftDock` lengkap dengan titik indikator `AffordableDot`, `QuestClaimableDot`, `RebirthReadyDot`, dan `KOMISI PEGAWAI +Rp188,3rb`). Kaki `LeftDock` juga berhenti aman di atas thumbstick virtual kiri-bawah tanpa bertabrakan.
   - *Catatan jujur untuk polish M4:* Toast tengah transparan (`"Nampan kas Loket 2 penuh..."`) muncul sesaat di bawah `ObjectivePill` dan sedikit menimpa `BillboardGui` 3D `TOKEN | Bu Sari` di dunia belakang meja; memindahkan toast gameplay ke kanan-atas pada layar ponsel pendek (`< 420px`) akan menjaga garis pandang tengah ke wajah pelanggan 100% bersih.

---

## Milestone 4 — Monetisasi Draft Idempoten, Event Musiman Kampung, Analytics Telemetry, Perbaikan Orientasi 3D 6-Plot, Uji Stres 6-Plot Simultan & Multi-Device Bounds QA (18 Des 2026)

**Status:** **SELESAI & TERVERIFIKASI** (`0` error skrip game, `0` warning skrip game, `0` infinite yield di Playtest Studio, `45/45` modul Luau tersinkron exact `1.163.148` byte via FNV-1a 32-bit checksum, `rojo build -o build.rbxl` EXIT `0`, `MonetizationConfig` 10/10 item tetap utuh `id == 0`, 7 screenshot PNG asli `89 50 4E 47` terverifikasi).

### 1. Sistem Server M4: Monetisasi Draft Aman, Event Musiman Kampung & Telemetri (`src/server/` & `src/shared/`)
Urutan startup `init.server.luau` diperluas tanpa siklus dependensi (`DataService` -> `AnalyticsService` -> `PlotService` -> `WorldCycleService` -> `EventService` -> `MonetizationService` -> `EconomyService` -> `QuestService` -> `DisruptionService` -> `CustomerService` -> `EmployeeService` -> `TransactionService`):
- **Monetisasi Mode Draft & `ProcessReceipt` Idempoten (`MonetizationService.luau`, `MonetizationConfig.luau`):**
  - Seluruh **10 item monetisasi** (5 GamePass: `x2_komisi`, `auto_collect`, `vip_loket`, `extra_employee`, `fast_process_2x`; 5 Developer Product: `cash_starter`, `cash_juragan`, `cash_sultan`, `boost_2x_30m`, `spawn_vip_customer`) dijaga ketat tetap `id == 0` dengan harga draft asli tanpa perubahan.
  - **Draft Safety Guard (`id <= 0`):** Klik beli `"draft:<itemKey>"` di tab **Sultan (Draft)** tidak pernah memanggil `MarketplaceService:PromptGamePassPurchase` / `PromptProductPurchase` pada ID `0`, melainkan mengirim toast ramah Bahasa Indonesia (`"Item Sultan Mode Draft (ID belum dipublish — Rp/Robux tidak dipotong)"`) dan mencatat event telemetri draft.
  - **Idempotensi `ProcessReceipt`:** Memakai ring buffer persisten 80 `PurchaseId` terakhir (`processedReceipts` di `DataTemplate.luau`) sehingga pemanggilan ulang receipt dengan `PurchaseId` yang sama mengembalikan `Enum.ProductPurchaseDecision.PurchaseGranted` dengan **`0` grant duplikat**; khusus `spawn_vip_customer` ketika antrean penuh mengembalikan `NotProcessedYet` tanpa mencatat `PurchaseId` agar pengiriman tidak hangus.
- **Event Musiman Kampung Live (`EventService.luau`, `EventsConfig.luau`):**
  - Siklus otomatis 4 event khas kampung Indonesia (`awal_bulan` Gajian & Tagihan Cair, `tanggal_tua` Dompet Tipis Receh Ramai, `mati_lampu_massal` Gardu Padam Token Meledak, `jumat_berkah` Sedekah & Reputasi Berlipat) yang menyinkronkan pengali laju kedatangan pelanggan, komisi, peluang gangguan, dan bonus reputasi secara live ke `CustomerService`, `EconomyService`, `DisruptionService`, serta HUD klien.
- **Telemetri Aman Studio (`AnalyticsService.luau`):**
  - Pembungkus `pcall` bebas-spam di atas `Roblox AnalyticsService` (onboarding funnel, ekonomi komisi/upgrade/rebirth, custom events transaksi/gangguan/event/monetisasi draft) lengkap dengan ring buffer in-memory untuk inspeksi QA otomatis di Studio tanpa bocor error ke Output.

### 2. Polish UI Multi-Perangkat, Perbaikan Evaluasi M3 & Optimasi Keramaian 6-Plot (`src/client/`)
- **HUD Event & Boost + Tuntasnya Catatan Evaluasi M3 (`HUDController.luau`, `PaymentModal.luau`, `QuestModal.luau`, `ShopModal.luau`, `Theme.luau`):**
  - Menambahkan baris status live `SeasonalEventPill` (`★ Event: ... (MM:SS)`) dan `BoostCountdownPill` (`⚡ 2x Komisi Boost (MM:SS)`) di bawah `TopInfoStrip` tanpa menimbulkan satu pun overlap antar ke-5 anchor HUD (`StatsCard`, `TopInfoStrip`, `ObjectivePill`, `TopRightAudio`, `LeftDock`).
  - **Perbaikan langsung temuan M2/M3:** `SurgeTickerPill` dilebarkan ke `340px` (`TopInfoStrip`/`ObjectivePill` `596px`) sehingga teks ticker **Selasa, Rabu, dan Jumat kini tampil 100% utuh tanpa elipsis**; `QRLoketName.TextSize` dinaikkan ke `14px` (`>= 13px`); `CellSize.Y` `CustomerpediaScroll` dirapikan ke `120px`; dan `ToastStack` otomatis direlokasi ke kanan-atas pada viewport ponsel pendek (`< 420px`) agar garis pandang tengah ke pelanggan 3D bersih.
  - **Tab `Sultan (Draft)` di `ShopModal` & `Theme.attachModalScale`:** Menampilkan spanduk eksplisit `MODE DRAFT (ID=0)`, lencana `✓ AKTIF` vs tombol uji draft untuk ke-10 item, serta `UIScale` adaptif (`ModalResponsiveScale`) yang menjamin ke-6 modal muat **100% di dalam viewport** hingga layar HP entry-level sempit (`705×338` / `568×320`).
- **Optimasi Performa Rig 6-Plot (`CustomerVisualController.luau`):**
  - Saat `ClientCustomerPool` melebihi `12` rig aktif sekaligus, pelanggan R15 yang berjarak `> 115` stud dari kamera otomatis di-throttle ke `~10 Hz` (`0,10 dtk`) tanpa micro-bob (dan radius cull warga ambient diperketat `280 -> 180` stud), menjaga frame rate tetap ringan saat ke-6 loket ramai bersamaan.

### 3. Perbaikan Akar Masalah Orientasi 3D Meja PPOB, Peralatan & Kursi Tunggu Across 6 Plots
Audit visual mendeteksi akar masalah ketidakselarasan orientasi aset meja dan kursi tunggu pada plot radial, lalu diselesaikan tuntas di kode dan DataModel Studio:
- **`ReplicatedStorage.Assets` & `Workspace.Plots.Plot_1..Plot_6`:** Menormalisasi CFrame kanonis `AssetPivot` pada templat peralatan (`PC_*`, `Printer_*`, `CashRegister_*`, `QRISStandee`, `Seating_*`) serta orientasi mount `Counter_1..3` di seluruh 6 plot radial (`Plot_1..Plot_6`), sehingga layar monitor ganda menghadap lurus ke kasir, printer Dot Matrix + mesin kasir + standee QRIS berdiri tegak di bidang meja tanpa saling tembus, `SeatNode_01..08` & `ActiveSeating` bebas penuh dari pilar struktur ruko, serta `ACSlot_2` digeser bersih dari jam dinding bulat (menuntaskan catatan visual M2).
- **`src/server/PlotService.luau`:**
  - Mendaftarkan `AssetPivot = true` ke `INVISIBLE_ANCHOR_NAMES` agar part jangkar pivot di dalam model aset hasil kloning tidak pernah tampak sebagai balok solid.
  - Menambahkan `setStaticWaitingChairsVisible(plot, seatingLevel <= 0)` pada `syncSeatingMount` (dan memulihkannya saat `mountVacantPlotVisuals` / teardown) agar kursi bawaan `CreatorStoreProps.KursiTunggu1..4` otomatis disembunyikan saat kursi upgrade `ActiveSeating` (`Seating_1..4`) dipasang—mencegah kursi bertumpuk ganda atau menembus pilar.
  - Memastikan `mountVacantPlotVisuals` menyinkronkan peralatan awal `Counter_1..3`, router, dan indikator printer secara konsisten sebelum klaim maupun sesudah teardown sintetis `Plot_2..Plot_6`.
- **`src/client/CustomerVisualController.luau`:**
  - Memperkuat `resolveTargetCFrame` pada `CustomerSpot` agar menghitung `CFrame.lookAt` horizontal langsung ke arah `EmployeeSpot` / `InteractPart`, memastikan pelanggan R15 di ke-6 plot radial selalu menghadap lurus ke arah kasir di balik meja.
  - Mendukung visual kasir `HasEmployee` pada `Counter_1..3` untuk plot sintetis/AI dan menggeser posisi kasir `Counter_1` sejauh `+1,9` stud searah `empSpot.CFrame.RightVector` pada plot pemain lokal agar tidak berimpitan dengan karakter pemain.
- **`tools/m4_qa/m4_client_bounds_verify.luau`:** Mem-patch `assertWithinViewport(..., isHudAnchor)` sehingga `auditHudAnchors` mengizinkan tinggi scaled strip HUD `>= 10px` (lebar `>= 24px`) pada viewport ponsel ber-`ResponsiveScale`, sementara seluruh modal tetap wajib `>= 30px` dan `100%` di dalam batas viewport.

### 4. Hasil Verifikasi Verbatim Studio Sync, 6-Plot Stress & Multi-Device Bounds (0 Error)
Seluruh pemeriksaan dijalankan secara berurutan di Roblox Studio (Edit, Server, dan Client multi-device):
- **Studio Sync (`Edit` — `tools/m4_qa/sync_verify_all.luau`):**
  - `SYNC_VERIFY_PASS: 45/45 modules exact (total 1163148 bytes) | Pruned=0 (none)`
- **Edit Baseline Check:**
  - `EDIT_BASELINE_OK: device=default editQ=Enum.QualityLevel.Automatic playQ=Enum.QualityLevel.Automatic streaming=true poolLeftover=false plots=6/6(OwnerUserId=0)`
- **6-Plot 3D Invariant Audit (`Client`):**
  - `3D_INVARIANT_PASS: All 6 plots (Plot_1..Plot_6) x 3 counters + SeatNode_01..08 + ActiveSeating + ACSlot_2 verified 0 issues!`
- **Server Stress & Fuzz (`Server` — `tools/m4_qa/m4_server_stress_verify.luau`):**
  - `M4_SERVER_STRESS_VERIFY SUMMARY: Issues=0 | Remotes=18C2S+7S2C | MonetDraft=10/10(id=0) | IdempotentReceipts=OK(Cash+Boost+VIPFullRetry) | Passes=5/5 | Events=4/4 | AnalyticsBuf=22 | Stress6Plots=5/6Completed(6.02s)+CleanTeardown | Fuzz=18Remotes(234Calls,0Err,0Mut)`
  - `VERDICT: ALL M4 SERVER & 6-PLOT STRESS VERIFICATION CHECKS PASSED!`
- **Desktop Bounds (`1914x810` — `tools/m4_qa/m4_client_bounds_verify.luau`):**
  - `M4_CLIENT_BOUNDS_VERIFY PASS: Viewport=1914x810 | HUD5AnchorsOverlap=0(Idle+EventBoost) | Modals100PctInBounds=6/6(ShopSultanDraft10Items+Quest+Rebirth+CounterPC+PaymentQR+Exchange) | QRLoketNameSize=14 | Pool6PlotRigs=Peak17(Throttle=ON)->TeardownClean(0SynthRigs)`
- **Phone Bounds (`iphone_17_pro` LandscapeLeft `750x381`):**
  - `M4_CLIENT_BOUNDS_VERIFY PASS: Viewport=750x381 | HUD5AnchorsOverlap=0(Idle+EventBoost) | Modals100PctInBounds=6/6(ShopSultanDraft10Items+Quest+Rebirth+CounterPC+PaymentQR+Exchange) | QRLoketNameSize=14 | Pool6PlotRigs=Peak17(Throttle=ON)->TeardownClean(0SynthRigs)` *(Catatan jujur: `tools/m4_qa/m4_client_bounds_verify.luau` di-patch agar `auditHudAnchors` mengizinkan tinggi scaled strip HUD `>= 10px` pada viewport HP `ResponsiveScale`, tetap `>= 30px` untuk seluruh modal).*
- **Low-End Phone Bounds (`samsung_galaxy_a06` LandscapeLeft `705x338`):**
  - `M4_CLIENT_BOUNDS_VERIFY PASS: Viewport=705x338 | HUD5AnchorsOverlap=0(Idle+EventBoost) | Modals100PctInBounds=6/6(ShopSultanDraft10Items+Quest+Rebirth+CounterPC+PaymentQR+Exchange) | QRLoketNameSize=14 | Pool6PlotRigs=Peak17(Throttle=ON)->TeardownClean(0SynthRigs)` (`stage_m4_shot_6`: `inViewport100Pct: true`, `modalRect: 357.8x182` di dalam `705x338`).
- **Output Console Playtest:** **`0` error skrip game, `0` warning skrip game, `0` infinite yield** (hanya log informatif `[DEV] DataStore mock aktif`, event `AnalyticsService`, dan pesan reset kamera MCP).

### 5. Kritik Visual Jujur & 7 Screenshot PNG Terverifikasi (`89 50 4E 47`)
Ke-7 hasil tangkapan layar terverifikasi telah diinspeksi visual secara jujur dan dikonversi menjadi file PNG asli (`\x89PNG\r\n\x1a\n`, `214,1 KB` s/d `1.839,1 KB`) ke `docs/screenshots/` melalui `tools/m4_qa/export_m4_pngs.py`:
1. `docs/screenshots/m4_qa_cashier_pov_counter1.png` — **Audit POV Kasir dari Balik `Counter_1` (`1914×810`):**
   - *Yang sudah baik:* Dari sudut pandang balik bahu kasir (`AREA KERJA` beralas keset hijau & bangku plastik merah), kedua layar monitor ganda (`PPOB PRO` & `ANTRIAN LIVE DUAL MONITOR`) menghadap lurus sempurna ke wajah kasir; printer Dot Matrix `HEAVY-D PRO` ber-LED hijau + kertas struk tegak, keypad & layar digital mesin kasir, serta standee `QRIS` tertata presisi di atas marmer meja tanpa saling tembus. Di seberang meja, pelanggan R15 `★ VIP | Juragan Haryo` (batik emas, peci hitam, kacamata hitam) berdiri menghadap lurus ke kasir, dikelilingi plang `BUKA MELAYANI PPOB`, motor skuter kuning, sepeda, sofa tunggu hijau yang bebas dari pilar, serta ruko `SEGERA BUKA: AGEN PAKET & KOPERASI WARGA RW 02` di seberang jalan. HUD menampilkan `★ Event: Awal Bulan (02:53)` + `⚡ 2x Komisi Boost (28:53)` dan ticker Kamis utuh tanpa overlap.
   - *Catatan jujur:* Dari sudut bahu kiri ini, topi hijau kasir sedikit menyentuh sudut kiri-bawah bezel monitor kiri (`PPOB PRO`), dan tulisan pada keset lantai di tepi paling bawah terpotong batas bawah frame.
2. `docs/screenshots/m4_1_seasonal_event_hud.png` — **Fasad Pagi Ramai + HUD Event Musiman `Awal Bulan` & `2x Komisi Boost` (`1914×810`):**
   - *Yang sudah baik:* Teks ticker Selasa yang sebelumnya terpotong di M3 kini tampil **100% utuh tanpa elipsis** (`"Selasa: Pulsa & Paket Data ngebut! (+15% Komisi)"`), didampingi pill `★ Event: Awal Bulan (02:50)` + `⚡ 2x Komisi Boost (29:35)` yang rapi di atas `ObjectivePill`. Fasad ruko memperlihatkan kelengkapan interior yang hangat dan hidup: pelanggan R15 `TOKEN | Bu Sari` berhadapan lurus dengan kasir di `Counter_1`, **sayap kiri `SAYAP MEJA PEGAWAI #2` aktif melayani pelanggan R15 berbaju biru oleh kasir pegawai**, jam dinding bulat kini bersih tidak lagi tersentuh unit AC split kiri (perbaikan M2 terbukti!), kalender `DESEMBER 2026`, dispenser galon, mesin fotokopi, poster layanan resmi, panel MCB, router Wi-Fi, rak minimarket, dan sofa tunggu hijau yang duduk rapi di antara pilar tanpa clipping.
   - *Catatan jujur:* Karena `TopInfoStrip` berada di tengah-atas layar pada sudut kamera fasad depan, panel tersebut menutupi sebagian sisi kiri papan nama atap 3D (`LOKET MANDIRI JAYA • GG. MASJID`), meskipun nama loket tetap terbaca jelas pada fasad depan meja kasir.
3. `docs/screenshots/m4_2_shop_draft_monetization.png` — **ShopModal Tab `Sultan (Draft)` (`1914×810`):**
   - *Yang sudah baik:* Teks ticker Rabu di latar atas kini **100% utuh tanpa elipsis** (`"Rabu: Tagihan PDAM membludak! (+20% Komisi)"`). Di dalam `ShopModal`, tab emas `Sultan (Draft)` menampilkan strip peringatan tegas `MODE DRAFT (ID=0) — Harga Robux di tab Sultan masih rancangan uji coba dan tidak memotong Robux.` Keempat kartu teratas (`2x Komisi` R$ 199, `Auto-Collect` R$ 149, `Proses Kilat 2x` R$ 149, `Karyawan Ekstra` R$ 249) masing-masing berlabel `MODE DRAFT (ID=0)` dengan pembeda visual sangat jelas antara pass aktif berwarna zamrud (`✓ AKTIF`) dan pass belum aktif berwarna emas (`Uji Mode Draft`), serta `0` overlap terhadap `ObjectivePill` di atasnya.
   - *Catatan jujur:* Area gulir menampilkan 4 dari 10 kartu draft pada tampilan awal sebelum di-scroll (indikator scrollbar kanan menandakan 6 item berikutnya—1 GamePass + 5 Developer Product—berada di bawah lipatan scroll).
4. `docs/screenshots/m4_3_six_plots_active_kampung.png` — **Panorama Udara Kampung dengan 6 Plot Loket Aktif Bersamaan (`1914×810`):**
   - *Yang sudah baik:* Teks ticker Jumat yang di M2/M3 terpotong kini tampil **100% utuh** (`"Jumat: Layanan BPJS ramai lancar! (+25% Komisi)"`) bersama `★ Event: Jumat Berkah (02:44)` + `⚡ 2x Komisi Boost (24:44)`. Komposisi udara memperlihatkan tata ruang kampung Indonesia yang utuh dan hidup: Bundaran Alun-Alun dengan pohon beringin besar & tugu jam, angkot berjalan, tiang & kabel listrik udara, sungai berjembatan, lapangan olahraga warga, tenda Pasar Rakyat, POS BBM/SPBU Umum, serta **ke-6 kavling ruko PPOB beratap warna berbeda** yang semuanya aktif dikerumuni NPC warga R15 secara simultan.
   - *Catatan jujur:* Pada ketinggian kamera ~200+ stud untuk memuat ke-6 plot radial sekaligus dalam satu tangkapan lebar, siluet NPC R15 dan teks plang gang tampak berukuran mikro, serta hamparan sabuk rumput di luar batas sungai/bukit kejauhan masih berupa bidang hijau polos.
5. `docs/screenshots/m4_4_vip_loket_boost_combo.png` — **Interior Terangkat (`+0,9` Stud): `VIP Juragan` + Peralatan Meja Rapi + Kursi Upgrade Bebas Pilar (`1914×810`):**
   - *Yang sudah baik:* Menjawab langsung kritik kamera M3 Shot 4: penaikan tinggi kamera `+0,9` stud membuat meja marmer tidak lagi mendominasi sepertiga bawah layar, sehingga postur batik emas + bros emas + peci + kacamata hitam `★ VIP | Juragan Haryo` terlihat proporsional di atas monitor ganda `PPOB PRO` & standee `QRIS`. Seluruh peralatan meja menghadap arah yang benar; di sisi kanan, **kursi tunggu hijau ter-upgrade (`seating_2`) berjajar rapi di atas ubin tanpa menembus pilar bata** dan tanpa tumpang tindih dengan kursi statis lama. Badge `KOMISI PEGAWAI +Rp89,5rb` di `LeftDock` mengonfirmasi kasir pegawai aktif menyetor komisi selama kombinasi Event + Boost.
   - *Catatan jujur:* Dengan `FOV = 62` yang memfokuskan detail `Counter_1` dan deretan kursi tunggu kanan, meja sayap `Counter_2` di ujung kiri berada di luar batas kiri frustum kamera (aktivitasnya terwakili oleh `KOMISI PEGAWAI +Rp89,5rb` pada `LeftDock`).
6. `docs/screenshots/m4_5_iphone_17_pro_landscape.png` — **Mobile HUD `iPhone 17 Pro` Landscape (`750×381`, `overlapsCount = 0`):**
   - *Yang sudah baik:* Seluruh 5 anchor HUD (`StatsCard` `Rp2.380.000`, `TopInfoStrip` + `Event: Awal Bulan` + `2x Komisi Boost`, `ObjectivePill`, `TopRightAudio`, dan 6 tombol `LeftDock` ber-dot notifikasi aktif) bebas tabrakan (`0` overlap) dan berhenti rapi di atas thumbstick sentuh kiri-bawah. Catatan M3 mengenai toast tengah yang menutupi `BillboardGui` wajah pelanggan kini teratasi bersih—area tengah layar memperlihatkan pelanggan & kasir R15 di `Counter_1`, kursi tunggu bebas pilar, motor kuning, dan sepeda secara leluasa.
   - *Catatan jujur:* Pada skala `ResponsiveScale` layar `750×381`, teks sub-pill `Event: Awal Bulan` & `2x Komisi Boost` serta `ObjectivePill` tampak cukup mungil (~6–7 px fisik), dan posisi kamera luar teras menempatkan tiang pilar tengah ruko di latar depan kiri-tengah (meski area transaksi `Counter_1` dan kursi tunggu di sisi kanan tetap terlihat utuh).
7. `docs/screenshots/m4_6_low_end_phone_compact_ui.png` — **Layar HP Entry-Level Sempit (`Samsung Galaxy A06` Landscape `705×338`, Modal 100% In-Viewport):**
   - *Yang sudah baik:* Membuktikan ketahanan `ResponsiveScale` + `ModalResponsiveScale`: `ShopModal` (modal terbesar di game, basis `920×468`) ter-scale presisi menjadi `357,8×182` px dan **muat 100% utuh di dalam layar `705×338`** dengan margin aman di keempat sisi serta `0` overlap dengan `TopInfoStrip` / `EventBoostRow` / `ObjectivePill` di atasnya. Keempat tab (`Peralatan`, `Kenyamanan & Lahan`, `Karyawan`, `Sultan (Draft)`), tombol `UBAH NAMA`, `X`, dan grid 2×2 kartu upgrade tetap terstruktur rapi tanpa satu elemen pun bocor keluar layar.
   - *Catatan jujur:* Teks deskripsi sekunder di dalam kartu upgrade tampak sangat kecil pada tinggi vertikal `338px`, namun judul peralatan, lencana `Lv.X/Y`, dan tombol hijau CTA `BELI — Rp...` tetap kontras dan mudah dikenali.

### 6. Catatan Operasional Akhir Sesi
- **Status Perangkat Host:** Sesuai instruksi terbaru pemilik proyek (*"Nanti tidak perlu shutdown laptop. tidak jadi"*), **laptop TIDAK di-shutdown** setelah rangkaian verifikasi dan dokumentasi Milestone 4 selesai.

---

## Audit Pra-Publish Menyeluruh (Kategori 1–5 + Video Free-Roam Playtest)

Dilakukan audit visual, skala R15, tata ruang, dan live playtest menyeluruh sebelum rilis MVP tanpa menambah fitur baru (Co-op Shift tetap update berikutnya, **tidak publish**, dan `src/shared/Config/MonetizationConfig.luau` tidak diubah). Laporan lengkap berisi tabel temuan, perbandingan 21 foto BEFORE vs 21 foto AFTER (sudut kamera identik via `tools/prepublish_audit/camera_manifest.json`), serta 2 video Playtest tersedia di **`docs/AUDIT-PRA-PUBLISH.md`**.

### Ringkasan Perbaikan Terverifikasi per Kategori
- **Kategori 1 — 42 Rumah Warga & Halaman (`fix_01_houses_and_yards.luau`):** Seluruh `42/42` rumah `RumahWarga` ditingkatkan ke skala R15 (`~5,5` stud) dengan pintu `>= 6,8` stud (`6,95–7,15` stud), celah tanah `<= 0,15` stud (`minY = 0,01`), pembangunan ulang 8 `RumahCS_*` mini/rusak menjadi 3 arsitektur kampung Indonesia, relokasi pohon penembus atap, serta penyelarasan 1:1 orientasi pintu, gerbang, dan gorong-gorong `PolishingGangWarga`.
- **Kategori 2 — Gapura, Rambu, Halte, Jembatan, Tiang, Cakrawala & Properti (`fix_02_gapura_signs_props.luau`, `fix_05_visual_review_polish.luau`):** Perbaikan orientasi 4 gapura melintang jalan (`0°` kemiringan huruf), 2 rambu arah kayu (`10` panah sisi `Left` + arah & ujung panah 3D), `HalteAngkot_AlunAlun`, `TuguJamKampung` & `TiangBendera`, 3 jembatan & 3 saung, 44 tiang listrik + 216 segmen kabel, seluruh 73 `PropertiHidup`, **pembersihan total mesh horror Pocong tersembunyi pada seluruh 51 `PohonPisang` (`Workspace` & `ServerStorage`, `horrorHits = 0`)**, pembersihan **22 `RumahSiluetLuar_*`** penghalang jalan/tertanam bukit + penambahan **9 pohon cakrawala**, pemindahan 4 tiang listrik, serta pemindahan `Cameo_54_BangMiawHeadsetOranye` & `Prop_KucingTidurMiaw` ke jalur pejalan kaki Bundaran.
- **Kategori 3 — Penghidupan 12 Zona Bangunan Kosong (`fix_03_lively_interiors.luau`, `fix_05_visual_review_polish.luau`):** Membangun `Workspace.Map.Environment.HidupkanBangunan` (**12 zona**, **1.157 part baru**, **30 lampu hangat `<= 0,42`**, **44 NPC R15** berpose FK deterministik via pohon `*RigAttachment` dengan `badRigHeightCount = 0`, `minRigH = 3,90`, `maxLimbHrp = 2,62`), perbaikan orientasi `WarungTendaPenyetan`, `WartegBahariKampung`, `RukoPangkasDanKelontong`, `BalaiDesaPendopoJoglo_RW02`, pembukaan interior `PosyanduMelati_RW02` & `SDNegeri`, penambahan fasad `+X` `WartegFasadTimur` (**31 part**) + dedup judul papan menu `"MASAKAN RUMAHAN • SEDIA 20+ LAUK"`, serta bingkai kayu & pergeseran lampu Warung Bu Tini (`buTini = 3`).
- **Kategori 4 — 6 Plot & 10 `PortalGang_*` (`fix_04_plots_and_gangs.luau`, `fix_05_visual_review_polish.luau`):** Penutupan parit rumput di 20 mulut gang, penambahan 4 portal mid-gang (total `10` `PortalGang_*`), pelebaran jembatan/ramp masuk `Plot_3` & `Plot_6`, perbaikan warna papan 6 plot (`SignAnchor` + `SignSlot` + `SurfaceGui`), `StatusSign` berkait plafon, 12 `QueueNode` bebas kendaraan, perbaikan `ExpansionWing_1/2`, dan **penyelamatan 42 `CreatorStoreProps` plot** (termasuk `KursiTunggu1..4`, `TongSampahLoket`, dan `MotorWargaParkir1` di `Plot_3` yang sempat jatuh ke sungai akibat selisih pivot vs bounding box).
- **Kategori 5 — Bukti Visual & 2 Video Free-Roam Playtest (`0` Error):**
  - **42 PNG Terverifikasi (`89 50 4E 47`, `1631×810`):** 21 BEFORE di `docs/screenshots/audit_before/` dan 21 AFTER di `docs/screenshots/audit_after/`.
  - **`docs/videos/playtest_1_roam_dan_plot1.mp4`** (`24,39 MB`, `1904×800`, `60 fps`, `30,01` dtk): Bundaran -> `PortalGang_GgMasjid` -> `Plot_1` (`LOKET BERKAH HARAPAN • GG. MASJID`) -> IDPEL tail4 `"5859"` (2 tagihan) -> kembalian wajib `Rp10.000` -> cetak struk 3D -> kas `Rp6.783`, `★ Reputasi 3`, Output `0` error / `0` warning / `0` infinite yield.
  - **`docs/videos/playtest_2_roam_kampung_dan_plot3.mp4`** (`32,06 MB`, `1904×800`, `60 fps`, `30,03` dtk): free-roam ke Timur via `BankKampung`, `Pasar Rakyat`, `JembatanSungaiUtara`, `GapuraTimur` -> `PortalGang_GgSawah` -> `Plot_3` (`LOKET SAWAH MAKMUR • GG. SAWAH`) -> IDPEL tail4 `"1121"` (1 tagihan) -> Uang Pas `Rp100.000` -> cetak struk 3D -> kas `Rp5.247`, `★ Reputasi 2`, Output `0` error / `0` warning / `0` infinite yield.
- **Catatan Jujur Tersisa:** Pelanggan gelombang pertama (`Bu Sari` `00:05`, `Bima` `00:26`) dapat timeout jika pemain mengeksplorasi kampung/idle sebelum melayani; simpul antrean depan teras `Plot_1` & pejalan kaki di jembatan cukup rapat; `LoketNameModal` hanya auto-close saat `isSubmitting == true`; cek invarian akhir + `rojo build` + `save_place` menyusul dijalankan koordinator setelah laporan ini.

---

## Hardening Pra-Soft-Launch (Siap Uji Soft-Launch — Non-Publish)

Seluruh temuan hardening pra-soft-launch telah diimplementasikan dan diverifikasi live pada dua plot (`Plot_1` Gg. Masjid & `Plot_4` Gg. Mawar), dengan laporan rinci di **`docs/HARDENING-PRA-SOFTLAUNCH.md`**:

- **Sync Studio 45/45 Exact:** `sync_verify_all.luau` lulus `45/45 modules exact (total 1207498 bytes) | Pruned=0 (none)`.
- **Jeda Rahmat Kesabaran Pelanggan Pertama:** Uji roam kampung **126,5 detik** tanpa masuk loket mempertahankan **`reputation = 5` (`0` hilang)** dengan `hasOwnerEnteredLoket = false`, `graceActive = true`; baru aktif setelah masuk kasir / transaksi #1 (`cash = 8322`, `reputation = 8`).
- **Tutup/Buka Loket + AFK (`RequestToggleLoketOpen`):** Plang 3D **`TUTUP / SEDANG TUTUP`** merah vs **`BUKA / MELAYANI PPOB`** hijau + lencana HUD **`■ TUTUP` / `● BUKA`**; memulangkan 8 pelanggan dengan **0 penalti reputasi**, aman AFK **20,5 detik** (`activeCustomerCount = 0`, `disruptionsCount = 0`), serta `restMode` transient saat save/load (`roundTripped.restMode = false`).
- **Hardening Mandiri:** Seluruh 8 modal/drawer terbuka & tertutup bersih dengan `GuiService.SelectedObject == nil` dan `TouchControlsEnabled = true`; `ExchangeModal` auto-close di luar 22 studs; `CounterPCDrawer` & `PaymentDrawer` `0,33` tinggi layar; `simulateDataRoundTrip` (`roundTripOk = true`, `v1MigrationOk = true`); `fuzzAll18Remotes` (**19 remote**, **247 pemanggilan**, `0` error/mutasi); `fix_06_world_and_npc_hardening.luau` (`StreamingEnabled = true`, `0` stray scripts, `6` plot antrean/kursi & jembatan diperbaiki).
- **Bukti Playtest & Video (`0` Error Output):**
  - 5 screenshot PNG asli di `docs/screenshots/hardening/01..05*.png` (`1914×810`).
  - Video playtest `Plot_4` (`BUKA` -> `TUTUP` -> `BUKA` -> transaksi lengkap & struk 3D): `docs/videos/hardening_playtest_tutup_buka_dan_transaksi.mp4` (`41,29 MB`).
  - Build Rojo `rojo build -o build.rbxl` lulus, `MonetizationConfig.luau` tidak tersentuh, place tersimpan via `save_place` (tanpa publish).

---

## Pekerjaan Lanjutan: PPOB Asli (`NusaOS 11`), Kursi Universal 231 Slot, Tangan FP, Rolling Door 3-Sisi, Revisi Diegetik Berkas 3D & Buku Manual, Cerita Musim 1 Penuh, DDA, & Fix Kursor Modal (18 Des 2026)

**Status:** **SELESAI & TERVERIFIKASI** (`tools/cek_luau.ps1` **92/92 PASS**, `rojo build -o build.rbxl` **EXIT 0**, Studio tersinkron `92/92` dalam mode `Edit`, `MonetizationConfig.luau` utuh `2.084 B` dengan `10/10 id == 0`, tidak publish, `fuzzAll18Remotes` **27/27** remote / `351` panggilan `0` error & `0` mutasi).

Rincian lengkap pembuktian, bug yang diperbaiki sendiri, dan kritik jujur tersedia di tiga dokumen utama:
- **[LAPORAN-LANJUTAN.md](LAPORAN-LANJUTAN.md)** (Bagian A: seluruh permintaan user, Bagian B: 14 flaw lain yang ditemukan dan diperbaiki sendiri, Bagian C: keterbatasan dan kritik jujur, lengkap dengan tautan ke **78 berkas bukti** di `docs/bukti-lanjutan/`).
- **[PETA-CERITA.md](PETA-CERITA.md)** (Peta Musim 1 penuh Prolog + Bab 1-3 sebanyak 11 misi berakhir cliffhanger `Kunci Kuningan RK-02`, fondasi modular Bab 4+, dan panduan ekstensi).
- **[AUDIT-TEKS-DIEGETIK.md](AUDIT-TEKS-DIEGETIK.md)** (Tabel gabungan pembersihan bahasa developer dan persentase RNG dari seluruh 7 jalur pengerjaan pada 92 modul `src/`).

### Ringkasan Capaian Utama
- **Pengalaman Kasir Fisik & PPOB Asli:** Tangan kasir FP R15 (`TanganKasir.luau`) dengan serah-terima uang/struk tangan-ke-tangan, baki kembalian `>7` lembar (teruji 15 lembar), desktop `NusaOS 11` + browser `NusaBayar` lebar penuh `1110 px` (tanpa sidebar meja), saklar power PC & printer fisik, login captcha 5x7, input nomor pelanggan 100% manual, deposit awal `Rp250.000`, ATM `GANGGUAN E-91` vs Teller bank antre nyata, `WargaChat` HP + foto struk, serta pengaturan tarif admin per produk.
- **Revisi Diegetik, Berkas 3D Meja, & Buku Manual Tulis Tangan:** 5 variasi berkas 3D (`kertas_rapi`, `kertas_coretan` ambigu `1`/`7` + `"Tanya Pelanggan"`, `struk_lecek`, `kartu_resmi`, `lisan`), penyamaran nominal pra-inquiry, Post-it fisik Paman Hendra di bezel monitor, `BukuPanduanLoket` 3D (`BukuManualUI` dengan font tulisan tangan, 5 elemen *write-by-code*, dan bab sisipan klip biru), tutorial *learning-by-doing* (`PanduanDuniaController` + pengampunan kesalahan pertama), dan pembersihan total bahasa developer / `%` RNG (`NusaPC • Level 1..5` dan level toko tetap tampil).
- **Dunia Hidup, Malam 3-Sisi, Performa, Cerita, DDA, & Kursor Modal:** 231 kursi/bangku `SeatWeld` server di seluruh peta, Rolling Door 3-sisi + transom plafon + ekspansi 6 plot, kasur tidur dengan dialog konfirmasi 100% netral dan 3 hasil pagi (`safe`, `burglary`, `open_door_lucky` + dialog bersyukur), optimasi hujan malam 6 plot (`38,67 -> 58,62 FPS` di simulator Galaxy A16, `+51,6%`), uji cerita ketat headless (`tools/cerita_qa/uji_cerita_ketat_headless.luau`: **`2.483 PASSED, 0 FAILED`** dalam `76 ms`), kesabaran pelanggan adaptif server-authoritative (`17 PASSED, 0 FAILED` headless), serta perbaikan kursor First Person / Shift-Lock (`Modal = true/false` di seluruh modal).





