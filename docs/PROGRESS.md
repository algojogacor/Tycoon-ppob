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
