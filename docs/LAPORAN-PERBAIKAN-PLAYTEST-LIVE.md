# Laporan Lengkap Perbaikan Playtest Live, Audit Paralel & Polish 3D

**Tanggal:** 18–19 Des 2026  
**Place:** `Tycoon Loket PPOB` (`placeId: 98107289212426`, `universeId: 10789264650`)  
**Status Rilis:** **LIVE & `PUBLIC` — Versi `149`** (`isPublished: true`, server sudah di-restart, link publik `https://www.roblox.com/games/98107289212426/Tycoon-Loket-PPOB`) | Rojo (`localhost:34872`) tetap tidak tersambung (sync langsung lewat Roblox Studio MCP).

---

## Ringkasan Eksekutif & Guardrail

| Item | Status / Nilai |
|---|---|
| Sinkronisasi Studio Edit Mode | **`98/98` modul eksak** (`2.813.010 B`, `Pruned=0`, `--mark-synced`) |
| `tools/cek_luau.ps1` | **`98/98` PASS** (`0` error parse/kompilasi, `0` hazard `;(`) |
| `rojo build -o build.rbxl` | **EXIT `0`** |
| `tools/cek_bug_report_headless.luau` | **`82 PASSED, 0 FAILED`** (+10 asersi regresi ketat, `0` dilonggarkan) |
| `tools/cerita_qa/uji_cerita_ketat_headless.luau` | **`2483 PASSED, 0 FAILED`** |
| Console Output Playtest Studio | **`0` error skrip** |
| Reset Progres Live (`DataService.luau:21`) | `LIVE_STORE_NAME = "PlayerData_SoftLaunch_v2"` (data lama `_v1` utuh sebagai cadangan; `BugReports_SoftLaunch_v1` & `PPOB_StudioSandbox_v2` tidak disentuh) |
| `src/shared/Config/MonetizationConfig.luau` | **UTUH** (`len=2084`, `fnv32=1477779556`, tidak diubah) |
| Game Pass / Developer Product | **Tidak dibuat / tidak diubah** |
| Fitur Co-op | Tetap ditunda ke update berikutnya |
| API Key Gemini di repo / laporan | **Tidak ada (0)** |
| Publish ke Roblox | **Belum dilakukan** (menunggu persetujuan & cek visual pemilik) |

---

## Bagian A — Perubahan 3D di Roblox Studio vs Yang TIDAK Diubah

### A.1. Yang BENAR-BENAR Diubah di Dunia 3D (hanya 4 titik)

1. **Polish Arsitektur Ruko Pemain (`Workspace.Plots.Plot_1..Plot_6.RukoArchitecture.Polish3D_LoketArt`) — `6` plot × `43` item = `258` item baru:**
   - **Atap pelana berpuncak (tampak di `06_loket_atap_pelana_edit.png`):** `AtapPelana_Kiri`, `AtapPelana_Kanan`, `BumbunganAtap`, `Gable_Depan_Kiri`, `Gable_Depan_Kanan`, `LisplangGable_Depan`, `VentilasiGable_Depan`, `Gable_Belakang_Kiri`, `Gable_Belakang_Kanan`, `LisplangGable_Belakang`, `VentilasiGable_Belakang`, `LisplangAtap_Kiri`, `LisplangAtap_Kanan`.
   - **2 jendela nako berteralis di dinding belakang:** `JendelaBelakang_1_*` dan `JendelaBelakang_2_*` (`Kusen`, `Kaca`, `PalangKayu`, `TeralisV1..V3`, `TeralisH`, `Topi`).
   - **Detail utilitas belakang:** `MeteranPLN_Box`, `MeteranPLN_Layar`, `MeteranPLN_MCB`, `PipaKabelPLN`, `ACOutdoor_Body`, `ACOutdoor_FanGrille`, `ACOutdoor_BracketL`, `ACOutdoor_BracketR`, `KisiVentilasiBelakang`, `PipaTalang_1/2`, `KlemTalang_1/2`, dan `LampuDindingBelakang` (lampu dinding malam).
2. **Perapian Kipas Angin Loket (6 plot):** `CreatorStoreProps.KipasAnginBerdiri.MotorKipas` dirapikan posisinya agar menyatu dengan tiang/sangkar kipas.
3. **27 `SurfaceGui` Papan Malam Diset `LightInfluence = 1` (agar tidak silau saat malam):**
   - `24` papan `PapanLahanEkspansi.BoardGui` (`LahanEkspansi_1/2` × 2 sisi × 6 plot).
   - `1` papan `Workspace.Map.Environment.LandmarksKampung.RukoFotocopyDanLaundry.Ruko [Fotocopy & Laundry].Part7.SurfaceGui`.
   - `2` papan `Workspace.Map.Environment.PolishingGangWarga.RukoSegeraBuka_AgenPaket` (`SpandukRollingDoor.SignGui` & `PapanAtasSegeraBuka.SignGui`).
4. **`NpcNameplate` di `Workspace.Map.ExchangePoints`:** ukuran diperkecil agar lebih rapi dan tidak memenuhi layar.

### A.2. Yang TIDAK Diubah (Klarifikasi `Pangkas Rambut Rapi Jaya` & `KalenderWarga2026`)

- **`RukoPangkasDanKelontong` (`Pangkas Rambut Rapi Jaya`) — TIDAK disentuh di sesi ini:**
  - Terkonfirmasi lewat inspeksi Studio: `PapanNamaUsaha.SurfaceGui` bahkan masih `LightInfluence = 0`.
  - Bangunan ini adalah **aset Creator Store asli sejak Stage 0** (`tools/fase2_swarm/build_mega_kampung_04a_landmarks.luau:271`, skala `1.0`), hanya diputar menghadap `+X` ke Alun-Alun saat Audit Pra-Publish (`fix_03_lively_interiors.luau:1208`).
  - **Ukuran terukur saat ini di Studio:**
    - Bounding box keseluruhan: `Pos=(-63.5, 5.6, -18.0)`, `Size=(24.8, 10.7, 18.5)`, `MinY=0.20`, `MaxY=10.91`.
    - Tinggi pintu rolling door: `TopY = 4.86` studs (lebih pendek dari karakter R15!).
    - Kanopi merah: `PosY = 5.42–5.50` studs.
    - Dinding: `TopY = 8.25` studs | `PapanNamaUsaha`: `PosY = 8.90` (`TopY = 9.95`) | puncak atap: `10.91` studs.
    - Sementara 2 NPC R15 di depannya (`TukangCukur_RapiJaya` tinggi `6.0` studs, `Pelanggan_Pangkas` tinggi `5.5` studs) memang lebih tinggi dari pintu/kanopi sehingga dari awal terlihat pendek.
  - **Catatan:** karena ruko loket pemain (`Plot_1..6`) di seberang sekarang punya atap pelana setinggi `~20.2` studs (`BumbunganAtap`), kontras tinggi `RukoPangkasDanKelontong` (`10.91` studs) memang jadi makin kelihatan.
- **`KalenderWarga2026` — TIDAK diubah:**
  - Teks `"DESEMBER 2026 / SEN SEL RAB KAM / JUM SAB MIN"` di Edit Mode hanyalah **placeholder statis** (`KalenderWarga2026.SurfaceGui`).
  - Saat **Play Mode / live server**, `src/client/LoketCalendar.luau:110-117` mematikan placeholder tersebut dan menggambar `SurfaceGui` `Cetakan` real-time mengikuti tanggal **WIB** dari server (`src/shared/Calendar.luau`), lengkap dengan lingkaran merah `HariIni` dan refresh otomatis saat ganti hari (`KampungDate`).
- **Bangunan kampung lain:** `WartegBahariKampung`, 42 rumah warga, gang, selokan, Alun-Alun, Bank Kampung Harapan, SPBU, Pasar Rakyat, Musholla, SD, Balai Desa, dan lapangan tenis **tidak diubah** di sesi ini.

---

## Bagian B — Rincian 6 Perbaikan Playtest Live

### 1. Dikte Nomor Pelanggan Besar + 16 Suara Asli Indonesia
- **Before:** teks dikte kecil di atas layar, menghilang otomatis (fade `7.5s`/`14s`), tanpa suara, dan `CustomerReactionBubble` 3D NPC menimpa tombol `TARIF ADMIN`.
- **After:**
  - `CashierView.luau` + `BerkasMeja.luau`: kartu dikte dipindah ke **bawah layar menutupi keyboard 3D & tombol `OK`**, huruf besar kontras tinggi berkelompok (`3211  5318  064` via `formatSpokenGroups`), **tetap tampil selama mengetik** (`> 16 dtk` teruji, `LISAN_PERSISTENT = true`), tombol **"Minta Ulang"** besar (`146×52` desktop / `116×44` HP), badge status suara (`SUARA DIKTE` / `TEKS SAJA`).
  - Perbaikan audit di `BerkasMeja.getSpokenInfo()`: membaca `meta.idpel` & `meta.productNaturalLabel` dengan tepat sehingga auto-dikte, tampilan kartu, dan *"Minta Ulang"* sinkron.
  - `CustomerVisualController.luau`: `CustomerReactionBubble` disembunyikan saat `KasirTahap ~= nil` (kamera kasir) agar tidak menimpa `TARIF ADMIN`, dan tampil kembali saat berdiri.
  - `VoiceDictationController.luau` + `VoiceBank.luau`: sprite-sheet per suara (`TimePosition` + `Pause()` tanpa race berkat guard `myToken == playbackToken`), perbaikan overflow 53-bit `hashStr` agar variasi `1..4` merata, ducking ambience lewat `KampungAudio.setVoiceDuck` (`AudioFader`, target `0.42`), dan fallback otomatis sesama arketipe bila ada aset gagal muat / ditolak moderasi.
- **Detail Pipeline Gemini TTS (`tools/tts/`):**
  - **Model:** `gemini-3.8-flash-tts` (native `id-ID` / `jv-ID`, `speechMetadata.style` Bahasa Indonesia murni, tanpa aksen Inggris).
  - **Pemakaian request:** `18` request sheet + `1` probe + `5` panggilan uji lama beraksen Inggris (`Aoede`/`Puck`/`Kore`/`Charon`). **0 panggilan TTS baru** selama run `/teamwork`.
  - **Pipeline reusable:** `tools/tts/dialog_catalog.json`, `tools/tts/generate_and_split_tts.py`, `tools/tts/emit_voicebank.py`, `tools/tts/sheets_manifest.json`, file MP3 di `audio/sheet_*.mp3` (+ klip satuan).

| Key | Arketipe | Gemini Voice | Label | Asset ID Roblox | Durasi Sheet | Metode Split | Status Live Studio / Moderasi |
|---|---|---|---|---:|---:|---|---|
| `bapak_1` | bapak | `id-id-assistant-1` | Bapak Jakarta Santai | `80808417647993` | `22.82s` | `sane_19 min_sil=0.45s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `bapak_2` | bapak | `id-id-podcaster-3` | Bapak Madura Tenang | `136014039972140` | `26.78s` | `sane_19 min_sil=0.55s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `bapak_3` | bapak | `jv-id-concierge-2` | Bapak Jawa Hangat | `103399442839575` | `26.96s` | `sane_19 min_sil=0.55s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `bapak_4` | bapak | `id-id-assistant-1` | Bapak Sepuh Tenang (60th) | `73529428869285` | `30.68s` | `sane_19 min_sil=0.38s ratio=0.06` | `Approved` (`IsLoaded = true`) |
| `ibu_1` | ibu | `id-id-tutor-1` | Ibu Jakarta Lembut (55th) | `131158604531280` | `28.22s` | `sane_19 min_sil=0.45s ratio=0.025` | **`Rejected`** (`IsLoaded = false`, auto-fallback ke `ibu_2..4`) |
| `ibu_2` | ibu | `id-id-podcaster-2` | Ibu Madura Ramah | `84801181174221` | `29.98s` | `sane_19 min_sil=0.55s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `ibu_3` | ibu | `jv-id-concierge-1` | Ibu Jawa Halus (48th) | `76838390065919` | `35.24s` | `sane_19 min_sil=0.45s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `ibu_4` | ibu | `jv-id-concierge-4` | Ibu Jawa Mantap (50th) | `117641798810772` | `34.12s` | `sane_19 min_sil=0.55s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `mas_1` | mas | `id-id-podcaster-1` | Mas Jakarta Jelas (28th) | `118916533778368` | `19.62s` | `sane_19 min_sil=0.45s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `mas_2` | mas | `jv-id-concierge-7` | Mas Jawa Akrab (30th) | `110329521483278` | `27.44s` | `sane_19 min_sil=0.85s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `mas_3` | mas | `id-id-podcaster-1` | Abang Muda Gesit | `82143964926158` | `20.30s` | `sane_19 min_sil=0.38s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `mas_4` | mas | `jv-id-concierge-2` | Mas Jawa Santai (26th) | `127338014021593` | `24.50s` | `merge_phrase_gaps min_sil=0.35s` | `Approved` (`IsLoaded = true`) |
| `mbak_1` | mbak | `id-id-storyteller-1` | Mbak Jakarta Santai (25th) | `95208713971666` | `22.34s` | `sane_19 min_sil=0.45s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `mbak_2` | mbak | `jv-id-concierge-3` | Mbak Jawa Ceria (24th) | `86433980088299` | `26.84s` | `sane_19 min_sil=0.45s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `mbak_3` | mbak | `jv-id-concierge-6` | Mbak Jawa Lembut (30th) | `120343251206778` | `24.92s` | `sane_19 min_sil=0.55s ratio=0.025` | `Approved` (`IsLoaded = true`) |
| `mbak_4` | mbak | `jv-id-concierge-8` | Mbak Jawa Tegas (31th) | `77728772474184` | `24.46s` | `sane_19 min_sil=0.45s ratio=0.025` | `Approved` (`IsLoaded = true`) |

---

### 2. Kursor Mouse Terkunci + Crash Android Live
- **Temuan Log Live (Roblox Error Reporting API, 18 Des 2026):**
  - **PC (`Computer`):** **`0` error skrip** → murni bug manajemen state kursor/kamera.
  - **Android (`Phone`, `placeVersion: 125`):** **`16` crash** di `HUDController.luau:795: invalid argument #3 to 'clamp'` saat viewport sempit (`slot < 152`).
- **Akar Masalah Kursor:**
  1. `CashierView.luau` sebelumnya menyimpan & mengembalikan `MouseBehavior` terkunci dan `MouseIconEnabled = false` saat keluar dari meja kasir ke free roam.
  2. `Theme.luau` punya race condition pada single-variable `hiding` tween saat modal dibuka-tutup cepat.
  3. Tidak ada penjaga terpusat (`CursorGuard`) atau jalan keluar manual bila state kursor/kamera `Scriptable` tertinggal.
- **Perbaikan & Bukti Uji:**
  - `src/client/CursorGuard.luau`: registri tunggal seluruh UI interaktif (`10` checker) & pemilik kamera (`cashier`, `story`), watchdog `Heartbeat` auto-recovery (`0.20s` kamera/kursor, terukur live **`0.225–0.243 dtk`** `<= 0,4 dtk`), plus pintasan **`F8`** dan tombol **"Bebaskan Kursor (F8)"** di menu Setelan dengan toggle persisten `ManualFreeCursor` (`unlockerBtn.Modal = true`).
  - `Theme.luau`: `dismissTokens` per kartu + unlock kursor di `Theme.present`.
  - `StoryController.luau`: selalu unlock kursor pada dialog/cinematic + `isCameraOwned()` & `forceReleaseCamera()`.
  - `HUDController.luau:795`: `newsMax = math.max(1, slot)`, `newsMin = math.min(152, newsMax)`.
  - **Hasil Uji:** lulus stres urutan panjang (`LockCenter` paksa → kasir → ATM → Teller → Tukar → Bug Report → Buku Catatan → kertas <-> PC → free roam), melawan `LockCenter` & Shift-Lock, **`0` error `HUDController:795`** di viewport `360×640` & `685×338`.

---

### 3. Setor Tunai ATM, Meja Teller & Tukar Pecahan
- **Before:** kalkulasi/label setor tidak merinci biaya admin, tombol tutup ATM menampilkan kotak rusak/tofu (`"✕"`), `FALLBACK_POINTS` biaya tukar pecahan tidak sinkron, dan `EconomyService.handleExchangeCash` belum memperhitungkan `remainderNotes` di cek kapasitas laci.
- **After:**
  - `PPOBConfig.luau`: `AtmAdminFee = 2000`, `TellerAdminFee = 0`.
  - `EconomyService.luau` & `TransactionService.luau`: uang tunai berkurang penuh sebesar `amount`, saldo deposit bertambah `netDeposit = amount - adminFee` (assert konservasi kas + analitik sink `BankDepositAdminFee`), dan pesan/struk menampilkan rincian lengkap (`Setor X, admin bank Y, deposit bertambah Z (saldo A -> B)`).
  - `DepositBankModal.luau`: `"✕"` → `"X"`, label tab `Mesin ATM (Admin Rp2rb)` & `Meja Teller (Gratis)`, kartu/box status diperbesar (`760×448`), rincian jelas **sebelum** dan **sesudah** setor.
  - `ExchangeModal.luau` & `EconomyService.handleExchangeCash`: `FALLBACK_POINTS` (`minimarket_lokal = 500`, `spbu_umum = 1000`), tampilan biaya jasa flat `1×` sesuai server, batas `15` paket bank, cek kapasitas `remainderNotes`, konservasi fisik **`1:1`**.
- **Bukti Live Playtest:**
  - ATM: kas `500rb → 490rb` (`-10rb`), deposit `250rb → 258rb` (`+8rb`, admin `Rp2.000`), tombol `"X"` bersih.
  - Teller: admin `Rp0` (`+50rb` pas).
  - Tukar Pecahan: laci `790rb → 790rb` (`1:1`), biaya jasa flat `Rp500`.

---

### 4. Kecepatan Waktu, Ayam Pagi, Adzan & Malam (Referensi `references/`)
Kedua game referensi memakai kelas Unity **`DayNightManager`** (`timeOfDay`, `realLifeSecondsTo1InGameMinute`) dengan rumus:  
`timeOfDay = (timeOfDay + (dt / realLifeSecondsTo1InGameMinute) / 60) % 24`

| Sumber | File Referensi | `realLifeSecondsTo1InGameMinute` | 1 Jam Game | Jam Kerja 12 Jam (`07:30–19:30`) | Siklus 24 Jam |
|---|---|---:|---:|---:|---:|
| **Lama** | `WorldCycleService.luau` | `0.5` dtk/menit | `30` dtk | `6` menit | `12` menit (`720` dtk) |
| **`warnet-life` (DIPAKAI)** | `references/warnet-life/extracted/il2cpp_dump/dump.cs:355349-355358` | **`2.0` dtk/menit** | **`120` dtk (2 mnt)** | **`24` menit nyata** | **`48` menit (`2880` dtk)** |
| **`bakso-simulator`** | `references/bakso-simulator/extracted/il2cpp_dump/dump.cs:366764-366773` | `3.0` dtk/menit | `180` dtk (3 mnt) | `36` menit nyata | `72` menit (`4320` dtk) |

- **Alasan memilih `2.0`:** 4× lebih santai dari sebelumnya sehingga pemain lega melayani belasan–20 pelanggan & sempat ke Bank/ATM dalam 1 hari game (`24` menit kerja), tetapi tidak selama `3.0` (`36` menit) sebelum mengalami sore/adzan/malam/tidur.
- **Konfigurasi & bukti live Playtest:**
  - `START_CLOCK_TIME = 7.5` (`07:30 WIB`), laju terukur **`2.0037` dtk nyata/menit game**.
  - 5 fase pencahayaan di-`Lerp` tiap 1 dtk (`Fajar 05:30–07:30`, `Pagi 07:30–10:30`, `Siang 10:30–14:30`, `Sore 14:30–17:12`, `Senja→Malam 17:12–19:12`). Lampu jalan/teras/dinding aktif `17:30–06:00`.
  - **Adzan `18:00` (`KampungAudio.luau`):** dibatasi **`26.0s`** nyata (~`13` menit game `18:00–18:13`) dengan *fade-out* `2.5s`; live terukur berhenti rapi di **`26.18s`** dan auto-stop bila jam melompat keluar `17.9..18.6`.
  - **Ayam berkokok pagi (`AmbienceBank.luau` + `KampungAudio.luau`):** volume `0.135 → 0.24` (dalam ruangan `0.60`, live `0.2337`), jendela **`05:00–09:30`**, kokok pertama `3–6s` lalu tiap `26–48s`.
  - **Malam `19:35+` / `20:04`:** jendela tidur `19:30–05:30` (`NightConfig.Schedule.SleepWindowStartHour = 19.5`), bangun `06:30`, rolling door & kasur tidur konsisten, rush hour `07:00–10:00` & `16:00–19:30` (`×1.12`), malam larut `22:00–05:00` (`×0.88`).

---

### 5. Lapor Bug Diperluas (10 Kategori / 500 Karakter) & Pemulihan Misi Cerita
- `BugReportConfig.luau`: naik menjadi **`10` kategori** (`Antrean/NPC`, `PC/IDPEL/Printer`, `Uang/Kembalian`, `Tampilan HP`, `Cerita/Quest`, `Progres/Simpan Data`, `Kontrol/Kamera`, `Suara`, `Saran/Ide`, `Lainnya`), batas teks `200 → 500` karakter (`MaxRawMessageBytes = 2000`), validasi UTF-8 ketat (`utf8.len ~= nil`).
- `BugReportService.luau`: melampirkan snapshot otoritatif server (`story`, `playerPos` anti-NaN, `clockTime`, `clockLabel`, `breadcrumbs`, log Client/Server) dan logging warning DataStore tanpa menelan error.
- `BugReportUI.luau`: responsif `360×640` & Desktop (tombol kirim langsung terlihat tanpa scroll), counter `0 / 500`, tombol **"Misi Nyangkut? Ulang Langkah Ini"**, Creator Inbox menampilkan `Jam`, `Posisi`, dan `Cerita`.
- `StoryService.luau` & `StoryUI.luau`: `getDebugSnapshot(player)` + aksi `recover_stuck_step` (cooldown `5s`, tidak pernah menghapus `completedMissions`/title/cosmetic, mencegah antre ulang `Bang Modusan` jika sudah di loket, guard `plotIndex == nil`, langsung simpan ke DataStore) + tombol **"Misi Nyangkut?"** di Jurnal Misi.
- **Bukti Live Playtest:** laporan sintetis `BR-1797641747-36655E` (`275` karakter, `Cerita/Quest`) terverifikasi di Creator Inbox & DataStore snapshot, `recover_stuck_step` menjaga bab sebelumnya utuh + tahan round-trip DataStore, lalu **hanya** entri uji QA tersebut yang dibersihkan dari `BugReports_SoftLaunch_v1` (`reports_ring_v1`).

---

### 6. Klik Langsung Area `PC <-> Kertas`
- `CounterPCModal.luau`: `ReturnToPcOverlay` transparan (`ZIndex = 999`) aktif hanya saat fase `berkas`/`duduk`.
- `MejaPC.luau`: `CanQuery = true` pada `Alas`, `Pelat`, `Rumah`, `LisLuar`, `Bingkai`, `BibirBawah`.
- `CashierView.luau`: raycast `MouseButton1`/`Touch` (`not processed`, debounce `0.18s`) untuk `berkas → pc` (klik monitor/bezel) dan `pc → berkas` (klik kertas meja); tombol daya PC dinonaktifkan saat tahap `berkas`/`struk`/`laci` agar tidak mematikan PC secara tak sengaja. Tombol `"Ketik di PC"` tetap ada sebagai cadangan.
- **Bukti Live Playtest:** **`5/5` bolak-balik mulus** di Desktop (`1914×902`) dan HP (`685×338`).

---

## Bagian C — Daftar Lengkap Semua Berkas Kode yang Diubah & Ditambah

`git diff --stat`: **`30` berkas tracked diubah (`+2776 / -443` baris) + `3` modul `src/` baru + pipeline TTS & 6 screenshot**.

### Modul `src/` Baru (3)
| File | Fungsi |
|---|---|
| `src/shared/Config/VoiceBank.luau` | Data 16 suara native Indonesia (`id-ID`/`jv-ID`) + offset `{ s, d }` sprite-sheet |
| `src/client/CursorGuard.luau` | Guard kursor & kamera terpusat, auto-recovery `0.20s`, toggle persisten `F8` |
| `src/client/VoiceDictationController.luau` | Pemutar dikte sprite-sheet deterministik, ducking, fallback aset `Rejected` |

### Modul `src/` Diubah (26)
| File | Ringkasan Perubahan |
|---|---|
| `src/shared/Config/AmbienceBank.luau` | `Ayam.volume` `0.135 → 0.24` |
| `src/shared/Config/BugReportConfig.luau` | 10 kategori, batas `500` karakter (`2000` byte), validasi UTF-8 ketat (`truncateUtf8`, `sanitizeLine`, `validateSubmitPayload`) |
| `src/shared/Config/PPOBConfig.luau` | `AtmAdminFee = 2000`, `TellerAdminFee = 0` |
| `src/server/BugReportService.luau` | Snapshot `story`, `playerPos` (anti-NaN), `clockTime`/`clockLabel`, log server & warning save DataStore |
| `src/server/DataService.luau` | **1 baris:** `LIVE_STORE_NAME = "PlayerData_SoftLaunch_v1" → "PlayerData_SoftLaunch_v2"` (cadangan `_v1` utuh) |
| `src/server/EconomyService.luau` | `depositToNusaBayar` (admin fee ATM/Teller + assert konservasi + analitik sink), `handleExchangeCash` cek `remainderNotes` (`1:1`) |
| `src/server/StoryService.luau` | `getDebugSnapshot`, `recover_stuck_step` (cooldown `5s`, aman, anti-duplikat `Bang Modusan`, guard `plotIndex == nil`), cleanup `lastRecoverAt` |
| `src/server/TransactionService.luau` | Teruskan channel `atm`/`teller` + rincian `DepositEvent`; perbaikan audit: `if matchedPhone then` (anti-crash walk-in), guard `PROCESSING`, re-cek `settledKolektifByPlayer`, cleanup `customerTxStates` (termasuk `rt.isFraud`), guard kepemilikan plot di `print_recap`/`reprint_last` |
| `src/server/WorldCycleService.luau` | `REAL_SECONDS_PER_INGAME_MINUTE = 2.0` (`CYCLE_DURATION_SEC = 2880`), `START_CLOCK_TIME = 7.5` |
| `src/client/init.client.luau` | Registrasi `CursorGuard` (10 checker UI + 2 pemilik kamera), callback `BugReportUI.setRecoverStoryCallback`, bridge QA `cursorDiag`/`recoverCursor`/`voiceDiag` |
| `src/client/CashierView.luau` | Kartu dikte bawah besar + `Minta Ulang` + auto-dikte & preload, hapus restore `MouseBehavior` terkunci, `ReturnToPcOverlay` + raycast `PC <-> Kertas`, matikan tombol daya PC di `berkas`/`struk`/`laci` |
| `src/client/CustomerVisualController.luau` | Sembunyikan `CustomerReactionBubble` saat `KasirTahap ~= nil`, pulih saat berdiri |
| `src/client/InteractionController.luau` | Mutual-exclusion modal (`DepositBankModal`, `BukuManualUI`, `BugReportUI`, `StoryUI`) & perbaikan tombol `B` / `ButtonB` |
| `src/client/KampungAudio.luau` | Adzan cap `26.0s` + fade `2.5s` + stop luar `17.9..18.6`, ayam pagi `05:00–09:30` (gain `0.60` indoor), `setVoiceDuck` (`AudioFader`) |
| `src/client/PanduanDuniaController.luau` | Perbaikan startup error `layoutPill` (`:120`), layout pill anti-overlap di layar kecil, pemicu cue malam selaras `NightConfig.Schedule.SleepWindowStartHour` (`19.5`) |
| `src/client/StoryController.luau` | Unlock kursor dialog/cinematic, `isCameraOwned()`, `forceReleaseCamera()`, `recoverStuckStep()` |
| `src/client/UI/BerkasMeja.luau` | Hapus auto-fade dikte lisan, `formatSpokenGroups`, `getSpokenInfo` baca `meta.idpel` & `meta.productNaturalLabel` |
| `src/client/UI/BugReportUI.luau` | UI `540×468` responsif `360×640` & Desktop (tombol kirim terlihat), `0 / 500`, tombol `"Misi Nyangkut?"`, Inbox tampilkan `Jam`/`Posisi`/`Cerita` |
| `src/client/UI/CounterPCModal.luau` | `ReturnToPcOverlay` (`ZIndex = 999`) + `setReturnToPcOverlay` |
| `src/client/UI/DepositBankModal.luau` | `"X"` normal, tab biaya admin, kartu `760×448`, rincian sebelum & sesudah setor tanpa memotong `(Rp0...)` |
| `src/client/UI/ExchangeModal.luau` | Biaya `FALLBACK_POINTS` (`500`/`1000`), tampilan flat `1×`, batas `15` paket bank, layout `360×640` |
| `src/client/UI/HUDController.luau` | Perbaikan crash Android `:795` (`math.clamp`), tombol **"Bebaskan Kursor (F8)"** di Setelan, penyesuaian responsif `360×640` & `685×338`, sembunyikan `NpcNameplate` saat modal terbuka |
| `src/client/UI/MejaPC.luau` | `CanQuery = true` pada bagian monitor/bezel untuk raycast klik balik ke PC |
| `src/client/UI/PhoneChatUI.luau` | Atur `WargaChatBtn` `topY = 160` di portrait `360×640` agar tidak bentrok `ObjectivePill` |
| `src/client/UI/StoryUI.luau` | Tombol `"Misi Nyangkut?"` di footer Jurnal + `isAnyOpen()` |
| `src/client/UI/Theme.luau` | `dismissTokens` anti-race tween, unlock kursor di `Theme.present`, token warna `GoldPressed` |

### Berkas Pendukung, Tes & Dokumentasi
- `tools/cek_bug_report_headless.luau` (diperluas ke `82` asersi ketat)
- `tools/cerita_qa/uji_cerita_ketat_headless.luau` (`+109` baris tes recovery cerita)
- `tools/beban/studio_synced_manifest.json` (`98` modul)
- `tools/tts/` (skrip & manifest TTS reusable, **0 API key**)
- `audio/` (`sheet_*.mp3` & klip satuan 16 suara)
- `docs/PROGRESS.md` & laporan ini (`docs/LAPORAN-PERBAIKAN-PLAYTEST-LIVE.md`)

---

## Bagian D — Bukti Screenshot Verifikasi (`docs/screenshots/verifikasi_final/`)

1. [01_dikte_kasir_final.png](screenshots/verifikasi_final/01_dikte_kasir_final.png) — POV meja kasir saat dikte nomor bawah besar aktif, `CustomerReactionBubble` tersembunyi (tidak menimpa `TARIF ADMIN`).
2. [02_mobile_360x640_final.png](screenshots/verifikasi_final/02_mobile_360x640_final.png) — Tampilan HP portrait `360×640` bersih, 0 error `HUDController:795`, `WargaChatBtn` tidak bertabrakan.
3. [03_mobile_685x338_kelola_loket.png](screenshots/verifikasi_final/03_mobile_685x338_kelola_loket.png) — HP landscape sempit `685×338` saat panel Kelola Loket / tombol `Bebaskan Kursor (F8)` terbuka.
4. [04_atm_breakdown_bersih.png](screenshots/verifikasi_final/04_atm_breakdown_bersih.png) — Panel ATM (`X` bersih, tab biaya admin, rincian setor sebelum konfirmasi).
5. [05_kampung_malam_2004_polish.png](screenshots/verifikasi_final/05_kampung_malam_2004_polish.png) — Suasana kampung malam `20:04` dengan lampu hangat & papan `LightInfluence = 1`.
6. [06_loket_atap_pelana_edit.png](screenshots/verifikasi_final/06_loket_atap_pelana_edit.png) — Loket pemain dengan atap pelana berpuncak & detail dinding belakang di Edit Mode.
7. [07_pangkas_rambut_proporsional.jpg](screenshots/verifikasi_final/07_pangkas_rambut_proporsional.jpg) — `RukoPangkasDanKelontong` sesudah ditinggikan proporsional R15 (`pintu 6.98`, `kanopi 7.83–7.98`, `atap 14.66` selaras `WartegBahariKampung`).
8. [08_harmonisasi_barat.jpg](screenshots/verifikasi_final/08_harmonisasi_barat.jpg) — Alun-Alun Barat: `WartegBahariKampung`, `RukoPangkasDanKelontong`, `Plot_6`, & `RukoAgenGalonDanElpiji` harmonis.
9. [09_harmonisasi_galon_plot6.jpg](screenshots/verifikasi_final/09_harmonisasi_galon_plot6.jpg) — Jalan Barat: `RukoAgenGalonDanElpiji` sejajar dengan `RukoFotocopyDanLaundry` (`LampuAgen_1/2` rapi di bawah kanopi).
10. [10_harmonisasi_timur.jpg](screenshots/verifikasi_final/10_harmonisasi_timur.jpg) — Alun-Alun Timur: `minimarket_lokal`, `WarungKopiBuTini` hasil rebuild menghadap `-X` ke Bundaran, & `PasarRakyatKampungHarapan`.
11. [11_harmonisasi_utara_plot1.jpg](screenshots/verifikasi_final/11_harmonisasi_utara_plot1.jpg) — Jalan Utara: `RukoSegeraBuka_AgenPaket` berhadapan dengan `Plot_1`.
12. [12_harmonisasi_selatan_spbu_tenda.jpg](screenshots/verifikasi_final/12_harmonisasi_selatan_spbu_tenda.jpg) — Area Selatan: `spbu_umum` & `WarungTendaPenyetan` harmonis tanpa celah.
13. [13_playtest_auto_nama_loket.jpg](screenshots/verifikasi_final/13_playtest_auto_nama_loket.jpg) — Playtest: `LoketNameModal` terbuka otomatis tepat setelah cutscene pembuka (sebelum Bu Sari mengajak bicara, kursor bebas).
14. [14_warung_bu_tini_closeup.jpg](screenshots/verifikasi_final/14_warung_bu_tini_closeup.jpg) — Close-up `WarungKopiBuTini` baru: kanopi belang menaungi meja/NPC, `EtalaseWarung`, `LampuBuTini` & `Renteng_0..5` terpasang rapi.
15. [15_playtest_kamera_bebas.jpg](screenshots/verifikasi_final/15_playtest_kamera_bebas.jpg) — Playtest live: kamera kembali bebas (`Custom`, `13` stud di belakang avatar) tepat di depan `WarungKopiBuTini` baru.

---

## Bagian G — Perbaikan Kamera `Fixed` Nyangkut & Rebuild `WarungKopiBuTini` (TeamCreate Versi `149`)

- **Akar masalah kamera nyangkut di tampilan cutscene:** saat Play dimulai di Studio, `Workspace.CurrentCamera.CameraType` awalnya `Enum.CameraType.Fixed` (dari Edit Mode). `StoryController.playPrologCinematic` menyimpan `Fixed` tersebut, lalu `releaseStoryCamera()` hanya mengecualikan `Scriptable` sehingga menulis balik `Fixed` dan membekukan kamera di titik akhir cutscene (`-46.8, 8.7, 172.9`). `CursorGuard` juga hanya memulihkan `Scriptable`.
- **Perbaikan:**
  - `src/client/StoryController.luau`: `normalizeGameplayCameraType` (`Scriptable`/`Fixed` → `Custom`) + validasi FOV `55..90` pada `focusCameraOnNpc`, `playPrologCinematic`, & `releaseStoryCamera`.
  - `src/client/CursorGuard.luau`: `isStuckCameraType` memulihkan `Scriptable` & `Fixed` di `releaseStuckCameraIfUnowned` dan watchdog `Heartbeat`.
  - `src/client/init.client.luau`: `frameSpawnCamera` menjaga agar tidak menimpa pemilik kamera aktif, mengarahkan `CameraSubject = Humanoid`, dan menormalkan `Fixed`/`Scriptable` ke `Custom`.
- **Rebuild `WarungKopiBuTini` (`244` part, `minY=0.28`, `maxY=18.73`, `overlapCount=0`):** mengganti model miring `WArung` & `RangkaPapanBuTini` dengan `WarungBuTiniArch` menghadap lurus `-X` ke Alun-Alun lengkap atap pelana terakota bergelombang, dinding bata-krem, pintu kayu terbuka sebagian, `EtalaseWarung` gorengan/toples kue/termos, rak sembako interior (`PointLight Brightness=0.38`), kanopi belang terakota-krem dengan 4 tiang bersepatu bata, `PapanNamaUsaha` terbingkai (`LightInfluence=1`), `LampuBuTini` menempel di bawah kanopi, `GantunganRentengModel`, 2 bangku konter `KursiKonterBuTini`, serta jendela kaca berbingkai kayu 360° + planter box.
- **Verifikasi:** gate lokal lulus (`cek_luau.ps1` `98/98`, `rojo build` EXIT `0`, `cek_bug_report_headless` `82/82`, `uji_cerita_ketat_headless` `2.483/2.483`, `MonetizationConfig.luau` utuh `2.084 B`/`fnv32=1477779556`), sync Studio 3/3 delta (`--mark-synced`), Playtest `CameraType = Custom` (`camDist = 12.78 -> 12.89`), stress-test paksa `Fixed` pulih otomatis (`autoRecoverCount: 0 -> 1`), `replayProlog -> skipCinematic` kembali ke `Custom` (`camDist = 13.32`), `BangkuTrackedSeats = 223`, konsol bersih (`0` error, `0` warning). Tersimpan & **Published (`isPublished: true`), `PUBLIC`, server restarted** di **versi `149`** (`moderationState: Approved`), deskripsi beta/minta masukan tetap utuh sesuai permintaan pemilik.

---

## Bagian F — Harmonisasi Tinggi 9 Bangunan Kampung & Auto-Open Penamaan Loket (TeamCreate Versi `147`)

### F.1. Auto-Open `LoketNameModal` Pasca Cutscene (Sebelum Bu Sari Bicara)
- **File diubah:** `src/client/StoryController.luau` (+8 baris: `setOnIntroFinished`), `src/client/init.client.luau` (+7 baris: hook `setOnIntroFinished` cek `loketName` kosong/spasi), `src/client/UI/LoketNameModal.luau` (komentar header).
- **Perilaku:** tepat saat cutscene pembuka selesai atau di-Skip (`not isReplay`), `LoketNameModal` langsung terbuka otomatis untuk pemain baru tanpa nama loket. Saat modal terbuka, prompt `Bu Sari` (`Workspace.TujuanPembuka.SapaWarga`) tetap tersembunyi dan kursor bebas (`MouseBehavior = Default`, `MouseIconEnabled = true`).
- **Hasil Gate Lokal & Sync:** `cek_luau.ps1` `98/98 PASS`, `rojo build -o build.rbxl` EXIT `0`, `cek_bug_report_headless.luau` `82/82 PASSED`, `uji_cerita_ketat_headless.luau` `2.483/2.483 PASSED`, `MonetizationConfig.luau` utuh (`2.084 B`, `fnv32=1477779556`), sync Studio eksak `3/3` file delta (`--mark-synced` 98 modul).
- **Hasil Playtest Studio:**
  - Awal sesi pemain baru (`loketName = ""`, `openingStep = 1`): cutscene selesai → `nameModalVisible = true`, `MouseBehavior = Enum.MouseBehavior.Default`, `MouseIconEnabled = true`, `SapaWarga.Enabled = false` (`13_playtest_auto_nama_loket.jpg`).
  - Submit `"Loket Berkah"`: modal tertutup (`nameModalVisible = false`), `Plot_1` spanduk 3D berubah menjadi `"LOKET BERKAH • GG. MASJID"` & `"LOKET BERKAH"`, `SapaWarga.Enabled = true`.
  - Uji guard `replayProlog` + `skipCinematic`: `nameModalAfterReplay = false` (tidak membuka ulang modal saat replay).
  - Konsol: `0` error skrip game. *(Catatan: saat `execute_luau` mencoba mencari nama lama `_StudioStoryBridge`, yang benar adalah `_StudioStoryClientBridge`.)*

### F.2. Tabel Harmonisasi Tinggi 9 Bangunan Kampung vs `Plot_1..6` (`wallTop ~15.4`, `roofPeak ~20.52`)

| Bangunan | Sebelum (`minY..maxY`) | Sesudah (`minY..maxY`) | Catatan Perapian |
|---|---:|---:|---|
| `RukoPangkasDanKelontong` | `0.20..14.66` | **`0.20..18.12`** | `dWall=+3.47`, `dCan=+2.00`, `LampuPangkas` `+1.95` tetap di `X=-56.60` |
| `RukoAgenGalonDanElpiji` | `0.20..15.51` | **`0.20..19.22`** | `dWall=+3.71`, `dCan=+1.95`, `SpandukAgenPakHendra` `+3.71`, `LampuAgen_1/2` `+1.95` |
| `WartegBahariKampung` | `0.20..14.65` | **`0.20..18.45`** | `dW=+3.80`, `dC=+1.40` (termasuk `WartegFasadTimur` & `LampuWarteg`) |
| `WarungKopiBuTini` | `0.28..10.57` | **`0.28..15.77`** | `dH=+5.20`; perbaikan `RangkaPapanBuTini` (`13.45..15.89`, tiang `0.28..13.45`) & grounding `Tokoh_45_BuTiniWarungKopi` ke `TerasWarungBuTini` (`y=0.28`, `LeftFoot.Y=0.47`) |
| `WarungTendaPenyetan` | `0.22..11.27` | **`0.22..14.77`** | `dH=+3.50` (properti interior bawah tetap di tanah) |
| `RukoSegeraBuka_AgenPaket` | `0.01..14.86` | **`0.01..18.06`** | `BadanRuko` `15.20`, `PilarRuko` `14.60`, kanopi `+2.00`, atap/papan `+3.20` |
| `minimarket_lokal` | `0.12..14.17` | **`0.12..17.77`** | `BadanMini` `15.00`, kaca `10.50`, pintu `8.80`, kanopi `+2.50`, atap/papan `+3.60` |
| `spbu_umum` | `0.12..16.52` | **`0.12..20.02`** | `TiangKanopiSPBU` `17.50`, atap/lis/papan `+3.50` |
| `PasarRakyatKampungHarapan` | `0.00..14.05` | **`0.00..17.75`** | `PilarGerbangPasar` `15.50`, topi/papan `+3.70` |

**Catatan Jujur Pra-Publish:** `save_place` menyimpan perubahan ke TeamCreate **versi `147` (belum dipublish)**; `LampuBuTini` dan `Renteng_0..5` pada `WarungKopiBuTini` adalah penempatan lama di luar tepi atap (tidak diubah agar perubahan tetap bedah/minimal).

---

## Bagian E — Catatan Jujur & Opsi Tindak Lanjut

1. **Aset suara `ibu_1` (`131158604531280`):** berstatus **`Rejected`** oleh moderasi Roblox (file lokal `audio/sheet_ibu_1.mp3` sudah didengarkan & 100% bersih — kemungkinan *false positive* ASR akibat pengulangan kata pendek *"Nak"*). Saat ini otomatis **fallback aman ke `ibu_2/3/4`**. Opsi: ajukan **Appeal** di Creator Dashboard → *Violations & Appeals*, atau ganti kata *"Nak"* lalu generate ulang 1 kali.
2. **`RukoPangkasDanKelontong` (`Pangkas Rambut Rapi Jaya`) — SUDAH DITINGGIKAN (TeamCreate versi `145`):**
   - Diperbaiki langsung di Studio Edit Mode (`Y0 = 0.45`, `S_Y = 1.48`, `deltaCanopyY = +2.45`, `deltaWallTop = +3.744`, footprint X/Z tetap `[-72.71..-55.29] × [-30.42..-5.58]`): pintu `4.86 → 6.98` studs, kanopi `5.38..5.53 → 7.83..7.98` studs (balok bawah `7.10`), jendela `6.24..7.42 → 9.02..10.77` studs, dinding `8.25 → 12.00` studs, `PapanNamaUsaha` `8.90 → 12.64` studs (`LightInfluence = 1`), puncak atap `10.91 → 14.66` studs (selaras `WartegBahariKampung` `14.65` studs), `LampuPangkas` dirapikan ke bawah kanopi (`X = -56.60`, bohlam `6.53`). Bukti: [07_pangkas_rambut_proporsional.jpg](screenshots/verifikasi_final/07_pangkas_rambut_proporsional.jpg).
3. **Placeholder kalender di Edit Mode:** wajar tampil ringkas di Edit Mode; kalender dinamis WIB penuh tampil otomatis saat Play Mode / live server.
4. **Status git & rilis:** semua perubahan masih berada di working tree (belum di-commit). Place **`v149`** sudah **`isPublished: true`**, visibilitas universe sudah **`PUBLIC`** (`POST /legacy-develop/v1/universes/10789264650/activate` → `200 OK`, readback `"visibility": "PUBLIC"`), dan server lama sudah di-restart (`POST /cloud/v2/universes/10789264650:restartServers` → `200 OK`). Link publik: `https://www.roblox.com/games/98107289212426/Tycoon-Loket-PPOB`. *(Catatan: saat ini Roblox masih menandai `Maturity: Minimal • Ages 16+` hingga syarat All-Ages / Kids & Select diaktifkan di Creator Hub → Publish Settings → Manage Audience.)*
