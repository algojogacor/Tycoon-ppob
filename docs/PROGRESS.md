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


