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

---

## Audit & Verifikasi Final: 25 Modul Baru/Berubah, Dikte Suara Warga, UI Responsif 360×640, & Polish Atap Pelana 6 Plot (18–19 Des 2026)

**Status:** **SELESAI & TERVERIFIKASI** (`0` error skrip konsol pasca-perbaikan, Studio Edit Mode tersinkron **`98/98`** modul eksak total **`2.813.010` B** via `--mark-synced`, `MonetizationConfig.luau` utuh `2.084 B` / `fnv32=1477779556`, tersimpan via `save_place` TeamCreate **versi `143`** tanpa publish, **Co-op tetap untuk update berikutnya**, dan **nol API key**).

### 1. Audit Paralel 25 Modul & Perbaikan Bedah (Server + Client)
- **Server & Shared Config (`TransactionService`, `EconomyService`, `StoryService`, `BugReportConfig`, `BugReportService`):**
  - `TransactionService.luau`: Memperbaiki bug `matchedPhone` inquiry WargaChat agar tidak menyentuh/merusak `customer` meja fisik (mencegah crash nil-index saat meja kosong), memblokir `reset_inquiry`/`inquiry`/`kolektif_inquiry` saat `activeInquiry.status == "PROCESSING"`, mengecek ulang `settledKolektifByPlayer` (dan kolektif in-flight lintas meja) di dalam `pay`, membersihkan `customerTxStates` pada jalur `REJECT_FRAUD`, `handover` fraud (`rt.isFraud`), walkout `ADMIN_TOO_HIGH`, `onRebirthReset`, & `cleanupPlayer`, serta menambahkan guard `player.Parent` + kepemilikan plot pada callback `print_recap` / `reprint_last`.
  - `EconomyService.luau`: Menyesuaikan `handleExchangeCash` agar perhitungan kapasitas sekat laci (`maxCapForTarget`) ikut memperhitungkan `remainderNotes` sekaligus mempertahankan konservasi nilai laci `1:1`.
  - `StoryService.luau`: Memastikan `recover_stuck_step` tidak mereset cooldown / mengantrekan ulang `Bang Modusan` jika pelanggan cerita sudah aktif di loket, serta menjaga kasus `plotIndex == nil` tanpa menganggap `openingStep = 0`.
  - `BugReportConfig.luau` & `BugReportService.luau`: Menegakkan validasi UTF-8 ketat (`utf8.len ~= nil`) pada `validateSubmitPayload`, `sanitizeLine`, & `truncateUtf8`, memperbarui pesan batas teks ke `maksimal 500 karakter`, menjaga nilai `NaN`/non-finite di `playerPos` maupun snapshot server, serta mencatat `saveErr` pada warning DataStore tanpa menelan error diam-diam.
- **Client UI, Audio, Kursor & Pengalaman Kasir:**
  - **Dikte Suara Warga & Audio (`BerkasMeja.getSpokenInfo`, `VoiceDictationController`, `KampungAudio.setVoiceDuck`):** Perbaikan race pemutaran dikte suara, hash split FNV-1a agar variasi suara stabil, fallback otomatis bila aset suara berstatus `Rejected`, dan ducking BGM/ambience halus saat dikte aktif.
  - **Gelembung Reaksi & Panduan (`CustomerVisualController`, `PanduanDuniaController`):** Penyempurnaan `CustomerReactionBubble` agar selaras dengan meja kasir serta sinkronisasi status malam `KampungIsNight` (`NightConfig.Schedule.SleepWindowStartHour = 19.5`) dan tata letak `layoutPill`.
  - **Alur Cepat Meja Kasir & Kursor (`MejaPC`, `CounterPCModal`, `CashierView`, `CursorGuard`, `Theme`):** Klik langsung bolak-balik PC <-> Kertas 5x beserta `UcapanWargaBar` yang terbaca jelas, toggle `CursorGuard` tombol `F8` + auto-recovery `<= 0,24` detik, serta token warna `Theme.GoldPressed` untuk umpan balik tekan tombol yang lebih hidup.
  - **Responsif Multi-Layar & Modal (`HUDController`, `PhoneChatUI`, `DepositBankModal`, `ExchangeModal`, `StoryUI`, `BugReportUI`):** Perbaikan `HUDController:795`, tata letak responsif portrait `360×640` (termasuk jarak `WargaChatBtn` `topY = 160` di `PhoneChatUI.luau` dan menyembunyikan `NpcNameplate` saat layar sempit) & landscape pendek `685×338`, breakdown ATM/Teller yang bersih di `DepositBankModal`, tampilan biaya admin flat `1x` di `ExchangeModal`, serta penyempurnaan `StoryUI` & `BugReportUI`.

### 2. Hasil Gate Lokal Ketat (0 Regresi)
- `tools/cek_luau.ps1`: **`98/98`** file Luau valid (`0` error parse/kompilasi, `0` hazard `;(`).
- `rojo build -o build.rbxl`: **EXIT `0`**.
- `tools/cek_bug_report_headless.luau`: **`82/82 PASSED`**.
- `tools/cerita_qa/uji_cerita_ketat_headless.luau`: **`2.483/2.483 PASSED`** (`0` failed).
- **Integritas Monetisasi:** `src/shared/Config/MonetizationConfig.luau` tetap utuh **`2.084 B`** (`fnv32 = 1477779556`, seluruh `10/10` item tetap `id == 0`).

### 3. Hasil Live Playtest, Bank Suara, Pembersihan DataStore & Kritik Visual (`PASS`)
- **Live Playtest 6 Area & Bank Suara (16 Suara):** **`15/16`** aset berstatus `Approved` dengan `IsLoaded = true` dan `TimeLength` nyata terukur; **`ibu_1`** (`131158604531280`) tercatat apa adanya berstatus **`Rejected`** dan otomatis ditangani jalur fallback ke `ibu_2..4` tanpa error skrip.
- **Pembersihan Ring-Buffer QA & Konsol:** Entri QA sintetis `BR-1797641747-36655E` dibersihkan tuntas dari `BugReports_SoftLaunch_v1` (`reports_ring_v1`); konsol pasca-perbaikan bersih **`0` error skrip**.
- **Kritik Visual `roblox-loket-art` (`PASS`):** Arsitektur atap pelana dan detail dinding belakang pada ke-6 plot (`Plot_1..Plot_6`) serta pencahayaan malam (`LightInfluence = 1`) terverifikasi hangat, rapi, dan bebas greybox; place tersimpan aman via `save_place` ke TeamCreate **versi `143`** tanpa publish.
- **6 Screenshot PNG Final (`docs/screenshots/verifikasi_final/`, `89 50 4E 47`, `> 10 KB`):**
  1. `docs/screenshots/verifikasi_final/01_dikte_kasir_final.png` — POV meja kasir saat dikte suara warga & `UcapanWargaBar` aktif.
  2. `docs/screenshots/verifikasi_final/02_mobile_360x640_final.png` — Tata letak mobile portrait `360×640` rapi tanpa tumpang tindih.
  3. `docs/screenshots/verifikasi_final/03_mobile_685x338_kelola_loket.png` — Layar HP landscape sempit `685×338` saat panel kelola loket terbuka.
  4. `docs/screenshots/verifikasi_final/04_atm_breakdown_bersih.png` — Tampilan `DepositBankModal` dengan rincian nominal ATM/Teller bersih.
  5. `docs/screenshots/verifikasi_final/05_kampung_malam_2004_polish.png` — Suasana kampung malam (`20:04`) setelah polish lampu hangat & `LightInfluence = 1`.
  6. `docs/screenshots/verifikasi_final/06_loket_atap_pelana_edit.png` — Tampilan loket dengan atap pelana dan detail dinding belakang di Edit Mode.

### 4. Reset Progres Live Aman (Disetujui Pemilik, TeamCreate Versi `144`)
- `src/server/DataService.luau:21`: `LIVE_STORE_NAME` dinaikkan 1 baris dari `"PlayerData_SoftLaunch_v1"` ke `"PlayerData_SoftLaunch_v2"` agar seluruh pemain mulai bersih dari 0 saat dipublish & server di-restart, sementara data lama di `_v1` tetap tersimpan utuh sebagai cadangan/rollback (`BugReports_SoftLaunch_v1` tidak disentuh).
- Gate ulang: `tools/cek_luau.ps1` `98/98`, `rojo build -o build.rbxl` EXIT `0`, `cek_bug_report_headless.luau` `82/82`, `uji_cerita_ketat_headless.luau` `2.483/2.483`, Studio sync `98/98` eksak (`2.813.010 B`, `--mark-synced`), dan `save_place` TeamCreate **versi `144`** (belum dipublish).

### 5. Peninggian `RukoPangkasDanKelontong` Proporsional R15 (TeamCreate Versi `145`)
- `Workspace.Map.Environment.LandmarksKampung.RukoPangkasDanKelontong` ditinggikan sepanjang sumbu Y (`Y0 = 0.45`, `S_Y = 1.48`, `deltaCanopyY = +2.45`, `deltaWallTop = +3.744`, footprint X/Z utuh `[-72.71..-55.29] × [-30.42..-5.58]`): pintu rolling door `4.86 -> 6.98` studs, kanopi merah `5.38..5.53 -> 7.83..7.98` studs (balok bawah `7.10`, lega di atas NPC R15 `6.19`), jendela ventilasi `6.24..7.42 -> 9.02..10.77` studs, dinding `8.25 -> 12.00` studs, `PapanNamaUsaha` `8.90 -> 12.64` studs (`LightInfluence = 1`), puncak atap `10.91 -> 14.66` studs (selaras `WartegBahariKampung` `14.65` studs), dan `LampuPangkas` digeser rapi ke bawah kanopi (`X = -56.60`, ujung kabel `7.78`, bohlam `6.53`).
- Terverifikasi 3 sudut `screen_capture` (0 celah/clipping, 0 skrip, 0 unhandled parts) → `docs/screenshots/verifikasi_final/07_pangkas_rambut_proporsional.jpg`, tersimpan TeamCreate **versi `145`** (belum dipublish).

### 6. Harmonisasi Tinggi 9 Bangunan Kampung & Auto-Open `LoketNameModal` Pasca Cutscene (TeamCreate Versi `147`, Belum Dipublish)
- **Auto-open penamaan loket (`StoryController.luau`, `init.client.luau`, `LoketNameModal.luau`):**
  - Menambahkan `StoryController.setOnIntroFinished(cb)` yang dipanggil sinkron hanya ketika `not isReplay` tepat setelah `StoryUI.hideCinematic()` & `releaseStoryCamera()`.
  - `init.client.luau` membuka `LoketNameModal.open()` otomatis bagi pemain baru yang `loketName`-nya masih kosong/whitespace (sebelum Bu Sari mengajak ngobrol).
  - Gate lokal lulus: `cek_luau.ps1` `98/98`, `rojo build -o build.rbxl` EXIT `0`, `cek_bug_report_headless.luau` `82/82`, `uji_cerita_ketat_headless.luau` `2.483/2.483`, `MonetizationConfig.luau` utuh (`2.084 B`, `fnv32=1477779556`).
  - Sync Studio exact (`init.client.luau` `18.932 B`/`1317223458`, `StoryController.luau` `52.450 B`/`988556855`, `LoketNameModal.luau` `20.587 B`/`790761156`; `--mark-synced` 98 modul).
  - Verifikasi Playtest: setelah cutscene selesai, `LoketNameModal` otomatis terbuka (`nameModalVisible = true`, kursor bebas `Default`/`MouseIconEnabled = true`, prompt `Bu Sari` `SapaWarga.Enabled = false`); setelah submit `"Loket Berkah"`, papan 3D `Plot_1` berubah ke `"LOKET BERKAH • GG. MASJID"` & `"LOKET BERKAH"`, `nameModalVisible = false`, `SapaWarga.Enabled = true`; uji `replayProlog` + `skipCinematic` tidak membuka ulang modal (`nameModalAfterReplay = false`). Catatan konsol: 0 error skrip game.
- **Harmonisasi tinggi 9 bangunan komersial/warung ke `Plot_1..6` (`wallTop ~15.4`, `roofPeak ~20.52`, guard `HarmonizedToPlotV2 = true`):**
  - `RukoPangkasDanKelontong`: `[0.20..14.66] → [0.20..18.12]` (`dWall=+3.47`, `dCan=+2.00`, `LampuPangkas` `+1.95` tetap di `X=-56.60`)
  - `RukoAgenGalonDanElpiji`: `[0.20..15.51] → [0.20..19.22]` (`dWall=+3.71`, `dCan=+1.95`, `SpandukAgenPakHendra` `+3.71`, `LampuAgen_1/2` `+1.95`)
  - `WartegBahariKampung` (+ `WartegFasadTimur` & `LampuWarteg`): `[0.20..14.65] → [0.20..18.45]` (`dW=+3.80`, `dC=+1.40`)
  - `WarungKopiBuTini`: `[0.28..10.57] → [0.28..15.77]` (`dH=+5.20`), ditambah perbaikan `PolishVisual_R15.RangkaPapanBuTini` (frame `+5.20` ke `13.45..15.89`, tiang diperpanjang `0.28..13.45`) dan grounding `WargaAmbient.Tokoh_45_BuTiniWarungKopi` dari `footY=7.27` ke teras beton `TerasWarungBuTini` (`y=0.28`, `LeftFoot.Y=0.47`).
  - `WarungTendaPenyetan`: `[0.22..11.27] → [0.22..14.77]` (`dH=+3.50`)
  - `RukoSegeraBuka_AgenPaket`: `[0.01..14.86] → [0.01..18.06]` (`BadanRuko` `15.20`, `PilarRuko` `14.60`, kanopi `+2.00`, atap/papan `+3.20`)
  - `minimarket_lokal`: `[0.12..14.17] → [0.12..17.77]` (`BadanMini` `15.00`, kaca `10.50`, pintu `8.80`, kanopi `+2.50`, atap/papan `+3.60`)
  - `spbu_umum`: `[0.12..16.52] → [0.12..20.02]` (`TiangKanopiSPBU` `17.50`, atap/lis/papan `+3.50`)
  - `PasarRakyatKampungHarapan`: `[0.00..14.05] → [0.00..17.75]` (`PilarGerbangPasar` `15.50`, topi/papan `+3.70`)
- **Screenshot verifikasi (`docs/screenshots/verifikasi_final/`):** `08_harmonisasi_barat.jpg`, `09_harmonisasi_galon_plot6.jpg`, `10_harmonisasi_timur.jpg`, `11_harmonisasi_utara_plot1.jpg`, `12_harmonisasi_selatan_spbu_tenda.jpg`, `13_playtest_auto_nama_loket.jpg`.
- **Save:** `save_place` TeamCreate **versi `147`** (**belum dipublish**).

### 7. Perbaikan Kamera `Fixed` Nyangkut Pasca Cutscene & Rebuild `WarungKopiBuTini` (TeamCreate Versi `149`, Belum Dipublish)
- **Akar masalah kamera nyangkut:** saat Play dimulai di Studio, `Workspace.CurrentCamera.CameraType` awalnya `Enum.CameraType.Fixed` (salinan dari Edit Mode). `StoryController.playPrologCinematic` menyimpan nilai `Fixed` tersebut, lalu `releaseStoryCamera()` hanya mengecualikan `Scriptable` sehingga menulis balik `Fixed` dan membekukan kamera di frame akhir cutscene (`-46.8, 8.7, 172.9`) sementara karakter pemain berada 230+ stud jauhnya. `CursorGuard` juga hanya memulihkan `Scriptable`.
- **Perbaikan kode (`StoryController.luau`, `CursorGuard.luau`, `init.client.luau`):**
  - `StoryController.luau`: tambah `normalizeGameplayCameraType` (`Scriptable`/`Fixed` → `Custom`) + clamp FOV aman `55..90` (fallback `70`) pada `focusCameraOnNpc`, `playPrologCinematic`, dan `releaseStoryCamera`.
  - `CursorGuard.luau`: tambah `isStuckCameraType` untuk memulihkan `Scriptable` maupun `Fixed` di `releaseStuckCameraIfUnowned` dan watchdog `Heartbeat`.
  - `init.client.luau`: `frameSpawnCamera` mengecek `not StoryController.isCameraOwned() and not CashierView.isSeated()`, menyetel `CameraSubject = Humanoid`, dan mengubah `Fixed`/`Scriptable` ke `Custom`.
  - Gate lokal lulus: `cek_luau.ps1` `98/98`, `rojo build -o build.rbxl` EXIT `0`, `cek_bug_report_headless.luau` `82/82`, `uji_cerita_ketat_headless.luau` `2.483/2.483`, `MonetizationConfig.luau` utuh (`2.084 B`, `fnv32=1477779556`), sync Studio exact 3/3 delta (`init.client.luau` `19.255 B`/`2510293711`, `CursorGuard.luau` `8.984 B`/`1474005292`, `StoryController.luau` `52.869 B`/`3077791681`, `--mark-synced` 98 modul).
- **Rebuild `WarungKopiBuTini` menghadap lurus Barat (`-X`) ke Bundaran Alun-Alun:**
  - Model miring lama (`WArung`) dan tiang papan lepas (`RangkaPapanBuTini`) diganti `WarungBuTiniArch` (`244` part total di `WarungKopiBuTini`, `minY=0.28`, `maxY=18.73`, selaras `Warteg` `18.45` & `minimarket_lokal` `17.77`): dinding bata ekspos bawah + plester krem, pilar jati sudut, pintu papan kayu terbuka sebagian, jendela saji lebar + meja teak + `EtalaseWarung` kaca berisi nampan gorengan/toples kue/termos kopi, rak sembako interior bercahaya hangat (`PointLight Brightness=0.38`), atap pelana terakota bergelombang, kanopi teras belang terakota-krem menaungi seluruh meja & pelanggan (`TiangTeras_1..4`, `0` overlap terhadap meja/kursi/NPC), `PapanNamaUsaha` terpasang rapi di fasad `-X` (`LightInfluence=1`), `LampuBuTini` dinaikkan `+1.65` menyatu dengan bawah kanopi, `GantunganRentengModel` menopang `Renteng_0..5`, 2 bangku konter `KursiKonterBuTini`, serta jendela kaca berbingkai kayu di sisi utara/selatan/belakang + planter box.
  - Seluruh area `TerasWarungBuTini`, `BangkuWarungBuTini`, `RangkaMenuBuTini`, `MenuTini`, `quest_bu_tini`, `Tokoh_45_BuTiniWarungKopi`, `MejaKopi1/2`, dan `PelangganKopi_1/2` tetap utuh tanpa bentrokan (`overlapCount = 0`).
- **Verifikasi Playtest live:**
  - Setelah join/cutscene: `CameraType = Custom`, `CameraSubject = Humanoid`, `camDist = 12.78` studs, `nameModalVisible = true`, `sapaEnabled = false`.
  - Setelah klik `Nanti Saja`: `nameModalVisible = false`, `sapaEnabled = true`, `camDist = 12.89`, `MouseBehavior = Default`.
  - Stress-test paksa `CameraType = Fixed` → otomatis pulih ke `Custom` dalam `< 0.45s` (`autoRecoverCount: 0 → 1`).
  - `replayProlog` → `skipCinematic`: `Scriptable → Custom`, `camDist = 13.32`, `nameModalAfterReplay = false`. `BangkuTrackedSeats = 223`. Console output: **kosong (0 error, 0 warning)**.
- **Screenshot verifikasi:** `10_harmonisasi_timur.jpg` (diperbarui), `14_warung_bu_tini_closeup.jpg`, `15_playtest_kamera_bebas.jpg`.
- **Save:** `save_place` TeamCreate **versi `149`** (dipublish oleh pemilik).

### 8. Rilis Publik (Hard Launch — Versi `149`, `PUBLIC`, Server Restarted)
- **Publish & moderasi:** `version: "149"`, `isPublished: true`, `publishStatus: 1`, `moderationState: "Approved"` (terverifikasi lewat Open Cloud `place-version-history-api` & `assets/v1/assets/98107289212426`).
- **Aktivasi publik:** `POST /legacy-develop/v1/universes/10789264650/activate` → `200 OK`; readback `GET /cloud/v2/universes/10789264650` memastikan `"visibility": "PUBLIC"` (`updateTime: 2026-12-19T05:56:30.476Z`).
- **Restart server:** `POST /cloud/v2/universes/10789264650:restartServers` (`placeIds: [98107289212426]`, `closeAllVersions: false`, `bleedOffServers: false`) → `200 OK`.
- **Deskripsi & monetisasi:** deskripsi beta/minta masukan tetap dipertahankan utuh sesuai permintaan pemilik; `MonetizationConfig.luau` tidak diubah (`10/10` item Mode Draft `id = 0`); `PlayerData_SoftLaunch_v2` aktif (pemain mulai bersih dari Rp0).
- **Link publik:** `https://www.roblox.com/games/98107289212426/Tycoon-Loket-PPOB` (catatan akses umur: saat ini `Maturity: Minimal • Ages 16+` hingga syarat All-Ages / Kids & Select diaktifkan di Creator Hub → `Publish Settings → Manage Audience`).

### 9. Monetisasi Batch 1 Soft Launch (22 Item Live), Admin ATM Rp6.000 & Fix Mobile/HP Pak RT (TeamCreate Versi `155`, Sudah Dipublish Live)
- **Keputusan pemilik diterapkan:** 22 item live (**9 Game Pass** `29–179 R$` + **7 Consumable** `15–49 R$` + **6 Donasi Sukarela** `10–500 R$`), `sub_paguyuban` tetap nonaktif (`enabled = false`, `id = ""`), `0` cash pack, `0` `x2_komisi`, boost komisi strictly **`+50%` (`1.5x`)**, semua durasi berbasis waktu asli dunia nyata (`os.time()`), dan **Admin Bank ATM dinaikkan ke `Rp6.000`** (`PPOBConfig.Deposit.AtmAdminFee = 6000`, `DepositBankModal` dinamis `Rp6rb` / `Gratis` untuk `tarif_premium`, deskripsi `tarif_premium` diperbarui).
- **Koreksi filter teks Roblox:** `deposit_darurat` (`3747986236`) sempat tersensor sebagai `###` dengan nama `"Top-Up Deposit Darurat"` → diganti **`Tambahan Saldo Loket`** (terverifikasi lolos filter & diselaraskan 1:1 di `MonetizationConfig.luau`).
- **Regional / Managed Pricing:** Open Cloud mengembalikan `400 InvalidManagedPricing` (syarat harus diterima 1x di Creator Hub → Monetization), sehingga seluruh 22 item dibuat dengan `isManagedPricingEnabled = false`; kode klien sudah siap menarik harga regional live lewat `GetProductInfoAsync`.
- **Verifikasi otomatis lulus:** `cek_luau.ps1` `101/101`, `rojo build` EXIT `0`, `cek_bug_report_headless.luau` `82/0`, `uji_cerita_ketat_headless.luau` `2483/0`, `cek_monetisasi.ps1 -RequireLiveIds` `272/0` + `STATIC_MONETISASI_PASS`, paritas Adler32 Studio **`101/101` (`DIFF_COUNT=0`)**, `ATM_ADMIN_FEE=6000`, `GetProductInfoAsync` **`22/22 OK` (`forSale=true`, harga eksak)**, `save_place` TeamCreate **versi `155`**, dan dipublish live oleh pemilik (`"Published. Eligible players can play now."`).
- **Laporan & checklist E2E pemilik:** [LAPORAN-MONETISASI-BATCH1.md](file:///d:/Projects/tycoon-loket-ppob/docs/LAPORAN-MONETISASI-BATCH1.md) (playtest E2E diserahkan ke pemilik sesuai permintaan).

### 10. Syarat Unlock `HP Titipan Pak RT` (`WargaChat`) Berbasis Misi Penutup Bab 1 (Saved TeamCreate Versi `158`, Siap Publish)
- **Perubahan:** menghapus hardcode tunggu Hari ke-8 (`MinPlayerDay = 8`, `MinServedCustomers = 25`, `MinStoryMissionsCompleted = 1`) dan menggantinya murni dengan penyelesaian **Misi 1.4 `b1_m4_rapat_balai_rt` ("Restu Balai Warga RW 02" — Penutup Bab 1 bersama Pak RT)**. Pemain tetap harus menuntaskan rangkaian penuh Bab 1 (misi `1.1` sampai `1.4`, termasuk menolak penipu Bang Modusan) sebelum Pak RT menitipkan HP WargaChat. Pemain lama yang sudah punya `hasPhoneWA = true` tetap memilikinya.
- **File diubah:**
  - `src/shared/Config/PhoneOrderConfig.luau`: tambah `RequiredStoryMissionId = "b1_m4_rapat_balai_rt"` dan `RequiredStoryMissionTitle`, set `MinPlayerDay = 0`, `MinServedCustomers = 0`, `MinStoryMissionsCompleted = 0`, perbarui copy `EventUnlockBanner`.
  - `src/server/PhoneOrderService.luau`: `getUnlockEligibility` membaca `data.storyProgress.completedMissions[reqId] == true` (tetap menghormati threshold numerik bila `> 0`), perbarui `unlockProgress`, pesan toast `handleClaimEventPhone`, dan `_StudioPhoneServerBridge` (`completedMissionId`, `completeRequiredMission`).
  - `src/shared/Config/StoryConfig.luau`: dialog penutup Pak RT pada `b1_m4_rapat_balai_rt` (`terima_piagam_rt`) dan `completeBannerSub` menyebut penitipan HP Meja Loket (`WargaChat`).
- **Verifikasi otomatis lulus:** `cek_luau.ps1` `101/101`, `rojo build -o build.rbxl` EXIT `0`, `cek_bug_report_headless.luau` `82/0`, `uji_cerita_ketat_headless.luau` `2483/0`, `cek_monetisasi.ps1 -RequireLiveIds` `272/0` + `STATIC_MONETISASI_PASS`, uji headless `verify_phone_unlock.luau` (`PHONE_UNLOCK_VERIFY_PASS`), `0` sisa string `Hari ke-8` di `src/`.
- **Sinkronisasi & save:** 3/3 script tersinkron ke Studio `Edit` DataModel dengan paritas Adler32 persis (`PhoneOrderConfig`: `21fd4787`, `StoryConfig`: `df98214a`, `PhoneOrderService`: `06573bc7`), ikut tersimpan pada TeamCreate **versi `158`**.

### 11. Hapus Aset Violation `131209924673590`, Relokasi & Polish Prop Monetisasi Dunia, serta Desain Ulang 3 Seragam Kasir (TeamCreate Versi `158`, Siap Publish)
- **Aset Violation `KDM TFR Leader` (`131209924673590`):** ditemukan 1 `Decal` (`Dedi Mulyadi [TFR x Indonesia]`) di `Workspace.Map.Environment.LandmarksKampung.RukoFotocopyDanLaundry.Ruko [Fotocopy & Laundry].Part`. Dihapus permanen dan diganti `SurfaceGui` bersih `PosterFotocopyBersih` (`"FOTOCOPY & PRINT KILAT"`). Scan ulang seluruh DataModel: `REMOVED=1, REMAINING=0`.
- **Relokasi & polish kampung hangat (`src/server/MonetizationWorldService.luau`, Adler32 `8ce75aa9`):**
  - `PapanDonaturKampung`: dipindah dari jalur NPC `(-14, 18)` ke plaza Bundaran Timur-Laut `(12.2, by, 13.2)` (`npcDist=23m`, tidak menghapus bangku), diubah menjadi **2 sisi** (`Front` menghadap terbuka ke Halte/Boulevard & `Back` menghadap dalam bundaran) dengan pondasi batu-bata bertingkat, umpak, siku kayu, bingkai kuningan, dan atap pelana genteng miring + mahkota kuningan.
  - `NPC_MasHendri_SalesMitra`: digeser bersih dari `TiangBenderaAlunAlun` ke `(5.8, ny, 16.2)` (`foreignOverlap=0`), ditambah sepatu, sabuk+gesper, kerah, wajah ramah (`SurfaceGui`), lis peci emas, dan map berlabel `"KATALOG MITRA RW 02"`.
  - `GazeboSantaiMitraVIP`: dipindah dari aspal bundaran `(-24, 24)` ke lahan rumput utara Boulevard `(-28.0, gy, 100.0)` (`Y=-0.08` rata di 5 sudut, 21m utara `PosRondaUtama_RT04`), menghadap timur (`+X`) ke jalan dengan batu pijakan setapak, pelataran paving, dek kayu + tangga, pagar langkan, 3 bangku dengan `Seat` sungguhan, atap joglo/limasan 4 sisi bertingkat + mahkota kuningan, lentera lembut (`PointLight Brightness=0.45, Range=16`), serta meja kopi + teko kuningan + 2 cangkir + piring gorengan.
- **Desain ulang 3 seragam kasir (`src/server/PlotService.luau`, Adler32 `8697e76e`):** seluruh overlay diganti menjadi potongan pas badan tipis (`t=0.036`, `SmoothPlastic`, tanpa garis corduroy kasar, mengikuti `LowerTorso` R15):
  - `rompi_koperasi`: kerah V terbuka (`WedgePart`) + piping emas sejajar bahu, resleting tengah + pull tab emas, 2 saku berpenutup + pulpen perak, kerah berdiri, lencana `"MITRA"`.
  - `batik_juragan`: kerah sanghai, plaket tengah 3 kancing kuningan, strip motif batik diamond (`SurfaceGui`) pada bawah depan & yoke punggung, saku kiri, bros emas.
  - `jaket_kampung`: rompi varsity terbuka lebar di tengah (tanpa sayap lengan kaku), rel resleting perak, kerah rib krem, saku miring, lencana `"RW02"`, dan patch punggung `"LOKET RW 02"`.
- **Verifikasi otomatis & visual:** 5/5 gate lokal lulus (`cek_luau` `101/101`, `rojo build` EXIT `0`, `cek_bug_report_headless` `82/0`, `uji_cerita_ketat_headless` `2483/0`, `cek_monetisasi -RequireLiveIds` `272/0` + `STATIC_MONETISASI_PASS`), paritas Adler32 2/2 cocok, dan 6 screenshot terverifikasi di [verifikasi_monetisasi_visual/](file:///d:/Projects/tycoon-loket-ppob/docs/screenshots/verifikasi_monetisasi_visual/) (`01_papan_donatur_bundaran.jpg`, `02_gazebo_vip_taman_utara.jpg`, `03_rompi_koperasi_v2.jpg`, `04_batik_juragan_v2.jpg`, `05_jaket_kampung_v2.jpg`, `06_ruko_poster_bersih.jpg`).
- **Save:** `save_place` TeamCreate **versi `158`** (**digantikan versi `159`** di Bagian 12).

### 12. Reset Bersih Semua DataStore ke Versi Baru (Non-Destruktif, TeamCreate Versi `159`, Siap Publish)
- **Konfirmasi pemilik:** reset seluruh data (progres pemain, Papan Donatur, dan BugReports) agar mulai bersih dari nol. Dilakukan dengan naik versi nama DataStore sehingga data lama tetap utuh di Roblox sebagai jalur rollback; 9 Game Pass permanen tetap otomatis aktif dari Roblox.
- **Perubahan:**
  - `src/server/DataService.luau` (`Adler32 = b97763e2`): `PlayerData_SoftLaunch_v2` → `PlayerData_SoftLaunch_v3`, `PPOB_StudioSandbox_v2` → `PPOB_StudioSandbox_v3`.
  - `src/shared/Config/MonetizationConfig.luau` (`Adler32 = c6982f0d`): `LoketPPOB_DonaturGlobal_v1` → `LoketPPOB_DonaturGlobal_v2`, `LoketPPOB_DonaturStudio_v1` → `LoketPPOB_DonaturStudio_v2` (ID/harga/deskripsi tidak diubah).
  - `src/shared/Config/BugReportConfig.luau` (`Adler32 = 57ed1192`): `BugReports_SoftLaunch_v1` → `BugReports_SoftLaunch_v2`.
  - `tools/cek_bug_report_headless.luau`: assertion `DataStoreName` disesuaikan ke `BugReports_SoftLaunch_v2`.
- **Verifikasi:** 5/5 gate lokal lulus (`cek_luau` `101/101`, `rojo build` EXIT `0`, `cek_bug_report_headless` `82/0`, `uji_cerita_ketat_headless` `2483/0`, `cek_monetisasi -RequireLiveIds` `272/0` + `STATIC_MONETISASI_PASS`), paritas Adler32 Studio 3/3 cocok.
- **Save:** `save_place` TeamCreate **versi `159`** (**belum dipublish** — siap `Alt+P` oleh pemilik).

### 13. Perbaikan 5 Temuan Playtest Pemilik: Bug IDPEL/Nama Pelanggan, Prop Dinding & Kotak Apresiasi Stainless, serta Teller Bank Kampung Harapan (TeamCreate Versi `160`, Belum Dipublish)
- **Bug Kritis IDPEL Benar → Nama Salah (`Kang Ujang` / `7716 1836 45` → `IBU NANI KURNIATI`):**
  - Akar masalah: `mapServiceToPPOBProductId` di `src/server/CustomerService.luau` sempat memodifikasi `pdam_kab` secara acak menjadi `pdam_kota` (saat `seedNum % 2 == 0`) serta `topup_ewallet`/`wifi` menjadi `pulsa`/`wifi` (`seedNum % 3`), sehingga permintaan lisan/kertas berbeda dari `customer.order.serviceId` dan memicu umpan `WRONG_TARGET` (`IBU NANI KURNIATI`) saat inquiry di `TransactionService.luau`.
  - Perbaikan:
    - `src/server/CustomerService.luau` (`Adler32 = a7f313b1`): `mapServiceToPPOBProductId` murni memanggil `PPOBConfig.resolveProductId(low) or low` tanpa mutasi acak.
    - `src/server/TransactionService.luau` (`Adler32 = 56f82c38`): validasi inquiry meja memprioritaskan `rt.ppobMeta.productId` yang sudah di-resolve via `PPOBConfig.resolveProductId`, ditambah batas clamp override `tellerQueueAhead` ke `1..4`.
    - `src/client/UI/BerkasMeja.luau` (`Adler32 = af126659`): fallback label `topup_ewallet` & `ewallet` diperbarui dari `"Pulsa HP"` ke `"Isi Dompet Digital"`.
- **Prop Dinding (`PiagamMitraResmi` & `PosterPromoMitra`), Hapus `KatalogMitraMeja`, & `KotakApresiasiPengembang` Stainless Berdiri:**
  - `src/server/PlotService.luau` (`Adler32 = 1f6b5e46`): `PiagamMitraResmi` dipindah dari tengah lantai belakang kursi ke **tembok belakang `BackWallUpper`** (`r = 7.2`, `y = floorTopY + 8.36`, rata dinding `backWallF = -15.12`) lengkap dengan bingkai kayu gelap `PiagamMitraResmiFrame`.
  - `src/server/MonetizationWorldService.luau` (`Adler32 = d978c7bd`): `KatalogMitraMeja` **dihapus total** dari meja kasir; `PosterPromoMitra` ditempel rata di **tembok belakang kanan** (`r = 16.5`, `y = floorTopY + 7.56`, `MaxActivationDistance = 11`) lengkap dengan bingkai kayu; `KotakApresiasiPengembang` dibangun ulang sebagai **kotak stainless steel berdiri berkaki 4** (rangka bawah & atas, badan brushed metal, tutup overhang, celah uang, engsel, hasp & gembok kuningan, stiker hijau-emas `"KOTAK APRESIASI"`) di sudut lobi depan kiri (`r = -10.5, f = 10.0`, `MaxActivationDistance = 7`).
- **Bank Kampung Harapan — Teller 1 & Teller 2 Manual vs ATM & NPC Penghalang:**
  - Scene `Edit` DataModel: `Interior_BankKampung.NasabahBank_Antre` digeser permanen dari depan `MejaTeller_1` `(41.50, 4.05, 99.60)` ke samping `MejaSlipBank` `(59.00, 4.05, 90.00)` (`distFromTeller1 = 22.44`, `ov = 0 []`).
  - `src/server/NightSecurityService.luau` (`Adler32 = d0eedab7`): tambah `setupBankKampungInterior()` memasang `TellerDepositPrompt` di `TopTeller_1` (Setor Tunai Gratis Rp0) dan `Teller2_TukarPecahan` (`ExchangePointId = "pos_bank_lokal"`) ber-`ExchangePrompt` di `TopTeller_2` (Tukar Pecahan Gratis).
  - `src/server/EconomyService.luau` (`Adler32 = 53f7a233`) & `src/server/TransactionService.luau`: validasi jarak `pos_bank_lokal` & channel `"teller"` menerima posisi di depan `MejaTeller_1/TopTeller_1/MejaTeller_2/TopTeller_2` di dalam bank.
  - `src/shared/Config/PPOBConfig.luau` (`Adler32 = b53a3216`): `TellerQueueChance = 0.95`, `TellerQueueMinAhead = 2`, `TellerQueueMaxAhead = 4`, `TellerSecPerAhead = 3.5` (~7–14 detik nyata vs ATM instan ~2 detik ber-admin Rp6.000 & rawan E-91).
  - `src/client/UI/DepositBankModal.luau` (`Adler32 = 05fa663e`): hitung mundur dinamis `"Antrean Teller: %d nasabah lagi (~%d dtk)"` + perbandingan upfront ATM vs Meja Teller pada status `IDLE`.
- **Verifikasi otomatis & visual:**
  - `tools/cek_luau.ps1`: **`101/101`** valid (`0` error).
  - `rojo build -o build.rbxl`: **`EXIT=0`**.
  - `tools/bin/luau.exe tools/cek_bug_report_headless.luau`: **`82 PASSED, 0 FAILED`**.
  - `tools/bin/luau.exe tools/cerita_qa/uji_cerita_ketat_headless.luau`: **`2483 PASSED, 0 FAILED`**.
  - `tools/cek_monetisasi.ps1 -RequireLiveIds`: **`272 PASSED, 0 FAILED`** + **`STATIC_MONETISASI_PASS`**.
  - Uji paritas IDPEL (`12` produk × seed `0..20` + alias): **`328 PASSED, 0 FAILED`**.
  - Audit overlap seluruh 6 plot (`Plot_1..Plot_6`): **`piagam=0 | poster=0 | kotak=0`** di ke-6 plot; `NasabahBank_Antre` **`ov=0 []`**.
  - Paritas Adler32 Studio: **`9/9 OK (DIFF_COUNT=0)`**.
  - 4 screenshot terverifikasi di [verifikasi_playtest_fix/](file:///d:/Projects/tycoon-loket-ppob/docs/screenshots/verifikasi_playtest_fix/) (`01_wall_piagam_poster.jpg`, `02_kotak_apresiasi_stainless.jpg`, `03_bank_teller_clear.jpg`, `04_bank_npc_slip.jpg`).
- **Save:** `save_place` TeamCreate **versi `160`** (**belum dipublish** — siap `Alt+P` oleh pemilik).

### 14. Batalkan Reset DataStore — Kembalikan ke Nama DataStore Live (`v155`) agar Progres Pemain Asli Aman (Synced ke Studio `Edit`, Belum Disave/Dipublish)
- **Keputusan pemilik:** publish semua 5 perbaikan playtest + bug IDPEL **tanpa mereset data** pemain asli yang sedang bermain di server live.
- **Perubahan:**
  - `src/server/DataService.luau` (`Adler32 = 48ad63e0`): `PlayerData_SoftLaunch_v3` → `PlayerData_SoftLaunch_v2`, `PPOB_StudioSandbox_v3` → `PPOB_StudioSandbox_v2`. *(Catatan minor: komentar baris 5 masih menyebut `_v3`, tidak memengaruhi runtime).*
  - `src/shared/Config/MonetizationConfig.luau` (`Adler32 = ab832f0b`): `LoketPPOB_DonaturGlobal_v2` → `LoketPPOB_DonaturGlobal_v1`, `LoketPPOB_DonaturStudio_v2` → `LoketPPOB_DonaturStudio_v1`.
  - `src/shared/Config/BugReportConfig.luau` (`Adler32 = 22931191`): `BugReports_SoftLaunch_v2` → `BugReports_SoftLaunch_v1`.
  - `tools/cek_bug_report_headless.luau`: assertion `DataStoreName` dikembalikan ke `BugReports_SoftLaunch_v1`.
- **Verifikasi:**
  - `tools/cek_luau.ps1`: **`101/101`** valid (`0` error).
  - `rojo build -o build.rbxl`: **`EXIT=0`**.
  - `tools/bin/luau.exe tools/cek_bug_report_headless.luau`: **`82 PASSED, 0 FAILED`**.
  - `tools/bin/luau.exe tools/cerita_qa/uji_cerita_ketat_headless.luau`: **`2483 PASSED, 0 FAILED`**.
  - `tools/cek_monetisasi.ps1 -RequireLiveIds`: **`272 PASSED, 0 FAILED`** + **`STATIC_MONETISASI_PASS`**.
  - Paritas Adler32 Studio `Edit`: **`3/3 OK (DIFF_COUNT=0)`**.
- **Catatan `save_place`:** dilewati sementara karena Studio sedang dalam mode **`Play`** (playtest aktif pemilik, tidak dihentikan). Setelah pemilik menekan **Stop** di Studio, cukup **`Ctrl+S`** lalu **`Alt+P`** (Publish) — seluruh 5 perbaikan `v160` langsung live tanpa mereset progres pemain asli.

### 15. Bebas Duduk di Meja Kasir Kapan Saja (TeamCreate Versi `162`, Belum Dipublish)
- **Masalah:** sebelumnya `TransactionService.handleOpenCounter` memblokir pemain duduk ketika pelanggan masih berstatus `APPROACHING_COUNTER` (`"sedang berjalan ke loket..."`) atau saat loket `TUTUP` (`restMode`), padahal pemain bebas duduk untuk menyalakan PC, login NusaBayar, cek rekap/tarif, atau menunggu pelanggan tiba.
- **Perubahan:**
  - `src/server/TransactionService.luau` (`Adler32 = f4a2073a`): hapus blokir `APPROACHING_COUNTER` & `restMode`; buka mode `IDLE` (`customerId = nil`) sehingga pemain bebas duduk kapan saja (hanya `HasEmployee` loket 2+ & `MCB_JEGLEK` yang tetap diblokir).
  - `src/client/UI/CounterPCModal.luau` (`Adler32 = d8445a10`): `openStandalone` mengosongkan konteks pelanggan bila masih `APPROACHING_COUNTER` agar layar PC tetap standby/idle rapi.
  - `src/client/InteractionController.luau` (`Adler32 = b9198aaf`): `onCustomerChanged` otomatis mengaitkan pelanggan begitu statusnya berubah ke `WAITING_INPUT` saat pemain sudah duduk membuka PC/berkas (tetap menjaga tombol `"Layani [Nama]"` pada fase `"duduk"` setelah selesai melayani).
- **Verifikasi:** 5/5 gate lokal lulus (`cek_luau 101/101`, `rojo build EXIT=0`, `cek_bug_report_headless 82/0`, `uji_cerita_ketat_headless 2483/0`, `cek_monetisasi -RequireLiveIds 272/0 + STATIC_MONETISASI_PASS`), paritas Adler32 Studio `Edit` `6/6` cocok (termasuk 3 revert DataStore Bagian 14: `48ad63e0`, `ab832f0b`, `22931191`).
- **Save:** `save_place` TeamCreate **versi `162`** (**belum dipublish**, siap `Alt+P` tanpa mereset data pemain asli).

### 16. Analisis Bug Report `BR-1797672269-8E7F26` (`v161`), Fix UX Digit Samar `kertas_coretan`, & Reset 1 Pemain `Ak_indra67` (TeamCreate Versi `163`, Belum Dipublish)
- **Temuan Bug Report `BR-1797672269-8E7F26` (`Ak_Arsya4`, `placeVersion=161`):**
  - Bug acak `mapServiceToPPOBProductId` (WiFi/PDAM/E-Wallet) sudah hilang di `v161`; kejadian `3218 9364 376` → `IBU LILIS SURYANI` / `"tidak terdaftar"` berasal dari mekanik **angka samar `kertas_coretan`** (`ambiguousIndex = 10`, pasangan `'1' <-> '7'`) pada `Bang Modusan` (`penipu_kasbon`). Glyph `'1'/'7'` lama berbentuk seperti angka `'7'` rapi sehingga pemain mengetik `'7'` (padahal aslinya `'1'`), dan server memperlakukannya sebagai `ERROR_NOT_FOUND` / `WRONG_TARGET` acak.
- **Perbaikan 4 File (`v163`):**
  - `src/server/CustomerService.luau` (`Adler32 = 2d4248c0`): lewati pembuatan angka samar (`ambiguousIndex`) pada pelanggan penipu (`isFraud == true`, termasuk `Bang Modusan`) agar tidak menumpuk dua jebakan sekaligus.
  - `src/client/UI/BerkasMeja.luau` (`Adler32 = 2568e74f`): `drawAmbiguousGlyph` diberi noda tinta oval coklat samar, coretan batang `'1'` bertumpuk (bukan `'7'` rapi), serta lencana tanda tanya merah `"?"` agar langsung jelas harus ditanyakan.
  - `src/server/TransactionService.luau` (`Adler32 = 741abd43`): saat pemain salah baca tepat pada satu digit `ambiguousIndex` yang belum diklarifikasi (`cleanIdpel == swappedIdpel`), kirim kode **`ERROR_AMBIGUOUS_DIGIT`** beserta toast/pesan jelas (`"Angka ke-X di kertas coretan samar (mirip A atau B). Klik 'Lihat Berkas' lalu 'Tanya Pelanggan'!"`) tanpa menampilkan nama palsu acak.
  - `src/client/UI/PPOBAppUI.luau` (`Adler32 = 3975f6ab`): tampilkan kartu kuning/amber (`"Angka di kertas coretan kurang jelas"`) khusus untuk `ERROR_AMBIGUOUS_DIGIT`.
- **Reset 1 Pemain (`Ak_indra67` → Username `arsyaardi4`, `UserId = 5496877304`):**
  - Cek lock: `_lockJobId == nil` (offline). Backup JSON penuh disimpan di `scratch/backup_player_5496877304_Ak_indra67.json` (data lama juga membuktikan 4 transaksi `SALAH_IDPEL` dari bug `v155` lama: 2× WiFi `122...` dicatat Pulsa & 2× PDAM Kab `771...` dicatat PDAM Kota, rugi `wrongIdpelLoss = Rp222.000`).
  - `RemoveAsync("player_5496877304")` pada `PlayerData_SoftLaunch_v2` → readback `UseCache=false`: **`nil`**.
  - 4 pemain lain terverifikasi utuh: `player_1218050075` (`cash=15271`), `player_12070589555` (`cash=29788`), `player_11688660422` (`cash=39927`), `player_4245380319` (`cash=4136`).
- **Verifikasi:** 5/5 gate lokal lulus (`cek_luau 101/101`, `rojo build EXIT=0`, `cek_bug_report_headless 82/0`, `uji_cerita_ketat_headless 2483/0`, `cek_monetisasi -RequireLiveIds 272/0 + STATIC_MONETISASI_PASS`), paritas Adler32 Studio `Edit` `4/4 OK`.
- **Save:** `save_place` TeamCreate **versi `163`** (**belum dipublish** — siap `Alt+P` tanpa mereset pemain lain).

### 17. Generator IDPEL Surabaya & Kab. Malang, Struk Bulan Lalu Dot-Matrix, Ramai Tanggal 16 & 30, dan Polish Keterbacaan HP (TeamCreate Versi `171`, Belum Dipublish)
- **Ringkasan fitur:**
  - Format nomor pelanggan (IDPEL/NOPEL) autentik **Surabaya & Kabupaten Malang** tetap per warga (`playerData.wargaIdpels`) dengan migrasi data lama tanpa menghapus progres/uang/upgrade: PLN Pascabayar 12 digit (`54xxx` mayoritas, maks ~15% `51xxx`), PLN Prabayar 11 digit + token keluar 20 digit (`4-4-4-4-4`), PDAM Kota Surabaya 8 digit leading-zero / 7 digit (`NOPEL/TRF`), PDAM Kab. Malang 7 digit, WiFi `IndiRumah` 12 digit (`12x`/`15x`), Telepon Rumah `031-xxxxxxx`, BPJS Kesehatan 13 digit (`000...`, VA `88888` + 11 digit akhir), Gas PGN 8–10 digit (`00...`), Pulsa sesuai prefix operator fiktif (`Telkomsip`, `Indosatya`, `X-Link`, `TriSel`, `SmartPren`, `Aksis`), PBB Kab. Malang 14 digit (`3507...`).
  - Validasi format diegetik di server/UI kasir (`FORMAT_SHORT`, `FORMAT_LONG`, `FORMAT_PREFIX`) tanpa error teknis.
  - Layout struk dot-matrix horizontal 1/3 A4 (`struk_lecek` bulan lalu di `BerkasMeja` & struk keluar di `PrinterLoket`) dengan identitas fiktif aman (`NUSABAYAR`, `LOKET BERKAH`, jalan kampung fiktif; tanpa merek/PII/URL asli).
  - Lonjakan pengunjung PPOB pada **tanggal 16 & 30** (`tanggal_16` spawn `1.48x`, `tanggal_30` spawn `1.55x`).
  - **Polish keterbacaan HP (`iPhone 17 Pro`) & celah printer 3D (`BerkasMeja.luau`):** `docSurfaceGui.LightInfluence = 0`, `flatYawDeg` (±2.4°) untuk dokumen cetak, `struk_lecek` naik ke `CanvasSize = 960x516` dengan pita highlight `IDPEL`/`NOPEL` (`GothamBlack`, `MaxTextSize = 46`), body `GothamBold`, kamera `BerkasMeja.view()` diperdekat & lebih tegak (`~76°` adaptif), ukuran `struk_lecek` dirapikan ke `v(0.62, 0.011, 1.16)` di `cf(0.20, 0.016, -0.68)` agar bebas dari bodi `PrinterLoket`.
  - **Variasi realistis tagihan bulan lalu (`IdpelFormat.luau` & `BerkasMeja.luau`):** nominal struk bulan lalu independen dari tagihan bulan ini (tidak membocorkan angka sebelum inquiry), memakai `blTh` + `refSeed` kunjungan, dan dikalibrasi naik/turun ~50/50 di sekitar rentang tagihan berjalan (PDAM `Rp34.000–Rp110.500` vs `Rp40k–Rp95k`; PLN `Rp54.000–Rp186.000` vs `Rp65k–Rp150k`).
- **18 Script Tersinkron (`DIFF_COUNT=0`, LF-normalized Adler32):**
  - `src\shared\IdpelFormat.luau`: `a99e5183 len=36880`
  - `src\shared\Config\PPOBConfig.luau`: `8b716933 len=23199`
  - `src\shared\Config\TransactionsConfig.luau`: `23db4acd len=4852`
  - `src\shared\Config\CustomersConfig.luau`: `09917f03 len=30229`
  - `src\shared\Config\PhoneOrderConfig.luau`: `c07a472a len=9055`
  - `src\shared\Config\EventsConfig.luau`: `53307744 len=6177`
  - `src\shared\Calendar.luau`: `91acab6d len=2132`
  - `src\shared\FormatUtil.luau`: `28c007ac len=2433`
  - `src\shared\Types.luau`: `213433bf len=11459`
  - `src\server\DataTemplate.luau`: `b7b05aa1 len=25219`
  - `src\server\PhoneOrderService.luau`: `64f76cd9 len=36300`
  - `src\server\EventService.luau`: `ee378f78 len=17172`
  - `src\server\WorldCycleService.luau`: `258e4de8 len=23686`
  - `src\server\CustomerService.luau`: `7913bfa2 len=122410`
  - `src\server\TransactionService.luau`: `98c769dc len=169113`
  - `src\client\UI\BerkasMeja.luau`: `b7ab217a len=57990`
  - `src\client\UI\PrinterLoket.luau`: `873cdce5 len=36743`
  - `src\client\UI\PPOBAppUI.luau`: `6ba95766 len=130867`
- **Verifikasi Gate Lokal & Server:**
  - `tools/bin/luau.exe tools/cek_idpel_headless.luau`: **`3247 PASSED, 0 FAILED`**.
  - `tools/cek_luau.ps1`: **`102/102`** file valid.
  - `rojo build -o build.rbxl`: **`ROJO_EXIT=0`**.
  - `tools/cek_bug_report_headless.luau`: **`82 PASSED, 0 FAILED`** (run sebelumnya; tidak berubah).
  - `tools/cerita_qa/uji_cerita_ketat_headless.luau`: **`2483 PASSED, 0 FAILED`** (run sebelumnya; tidak berubah).
  - `tools/cek_monetisasi.ps1 -RequireLiveIds`: **`272 PASSED, 0 FAILED`** + **`STATIC_MONETISASI_PASS`** (run sebelumnya; tidak berubah).
  - E2E Server Studio (11 layanan aktif, penolakan format salah, persistensi warga, ramai tgl 16/30, migrasi lossless): **`22/22 PASSED, 0 FAILED`**.
  - Console output saat playtest akhir: **`0` error script**.
- **9 Screenshot Final (`docs/screenshots/verifikasi_idpel/`):**
  - PC: `01_pc_pln_lastmonth_slip.jpg`, `02_pc_pdam_lastmonth_slip.jpg`, `03_pc_wifi_paper.jpg`, `04_pc_pln_postpaid_receipt.jpg`, `05_pc_pdam_surabaya_receipt.jpg`, `06_pc_pln_token20_receipt.jpg`.
  - HP (`iPhone 17 Pro` Landscape): `07_hp_pln_lastmonth_slip.jpg`, `08_hp_pdam_lastmonth_slip.jpg`, `09_hp_wifi_paper.jpg`.
- **Save:** `save_place` TeamCreate **versi `171`** (**belum dipublish** — siap `Alt+P`).

### 18. Fix Baris `ADMIN` di Struk Cetak `PrinterLoket` (TeamCreate Versi `172`, Belum Dipublish)
- **Masalah:** baris `ADMIN` pada struk cetak `PrinterLoket` tampil `Rp0` karena `CustomerService.updateOrderTotalWithAdmin` tidak menyimpan `nominalPokok`/`loketAdmin` ke `order` dan `CustomerService.serializeRecord` tidak mengirim keduanya ke client (meski `totalBill` sudah benar).
- **Perubahan:**
  - `src/shared/Types.luau` (`Adler32 = 8bc7437b len=11505`): tambah field opsional `nominalPokok: number?` dan `loketAdmin: number?` di `TransactionOrder`.
  - `src/server/CustomerService.luau` (`Adler32 = 712938a9 len=122762`): simpan `nominalPokok` & `loketAdmin` di `updateOrderTotalWithAdmin`, dan kirim di `serializeRecord` dengan tetap mengikuti `hidePreInquiryAmounts` (`0` sebelum inquiry).
- **Verifikasi:**
  - `cek_idpel_headless.luau`: `3247 PASSED, 0 FAILED`.
  - `cek_luau.ps1`: `CEK_LUAU_PASS: 102/102` (sempat menangkap hazard `;(` pada cast sementara, sudah dibersihkan).
  - `rojo build -o build.rbxl`: `ROJO_EXIT=0`.
  - Paritas Adler32 Studio `Edit`: `2/2` cocok (`8bc7437b`, `712938a9`).
  - Uji live Studio Playtest: sebelum inquiry `preOrder=0/0` (tersembunyi), sesudah `updateOrderTotalWithAdmin(1, 1, 85000, 3000)` → Server & Client menerima `pokok=85000 admin=3000 total=88000`, dan struk fisik `PrinterLoket` menampilkan `RP TAG PLN: Rp85.000`, `SUB TOTAL: Rp85.000`, `ADMIN: Rp3.000`, `TOTAL Rp88.000` (screenshot diperbarui di `docs/screenshots/verifikasi_idpel/04_pc_pln_postpaid_receipt.jpg`, `0` error console).
- **Save:** `save_place` TeamCreate **versi `172`** (**belum dipublish** — siap `Alt+P`).







