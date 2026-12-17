# Daftar Aset Creator Store & Hasil Audit Keamanan Script (`ASSET-LIST.md`)

Seluruh aset 3D pada proyek **Tycoon Loket PPOB** diambil dari **Roblox Creator Store** (gratis, tanpa merek dagang dunia nyata), di-stage terlebih dahulu di `ServerStorage`, lalu diaudit secara otomatis dan visual sebelum dipasang ke peta kampung.

## Aturan Audit yang Diterapkan
1. **Zero Script Policy:** Semua `Script`, `LocalScript`, dan `ModuleScript` bawaan aset langsung di-`Disabled = true` lalu dihapus permanen (`:Destroy()`). Hasil verifikasi akhir: **`0` script tersisa** di seluruh aset dekorasi, bangunan, dan properti.
2. **Sanitasi Interaksi, Lampu & Audio Bawaan:** Semua `Sound`, `ProximityPrompt`, dan `ClickDetector` bawaan aset dihapus; semua `Seat`/`VehicleSeat` dekoratif di-`Disabled = true`; `Brightness` lampu bawaan dibatasi `<=0,45` agar ruangan tidak *overexposed*; semua `BasePart` di-`Anchored = true`.
3. **Penolakan Aset Berat / Berketergantungan Script / Tidak Sesuai Tema:**
   - 4 aset `ProceduralModel` (`91601145589226`, `90578348237149`, `116873106188757`, `112942937424128`) **ditolak & dihapus** karena berubah menjadi placeholder merah `"OOF!"` saat `ModuleScript` generatornya dihapus.
   - `🕌 Andra's Mosque` (`91011154184987`, `2.963 part`, `278 lampu`) **ditolak & dihapus** karena terlalu berat untuk HP; digantikan `Masjid` kampung (`88882367554012`, `531 part`).
   - Pohon pinus konifer (`3256343670`) **ditolak & dihapus** karena tidak sesuai iklim kampung tropis Indonesia.
   - Decal merek pada `Office Printer` (`12778926198`) dihapus bersih.

---

## A. Aset Fase 1 (Loket, Properti Kasir, Ruko, Warung, Pos Ronda, Gapura, Pohon)

| Kategori | Nama Aset Asli | Asset ID | Kreator | Status Kreator | Hasil Audit Script & Sanitasi |
|---|---|---|---|---|---|
| Bangunan Ruko Fotocopy & Laundry | `🇮🇩 Indonesian Ruko [Fotocopy & Laundry]` | `107859743260003` | `PaumouUwU` | Komunitas Lokal | **Dihapus 4 `Script`** (`E to Open Door1/2` + `Sound Script`), 2 `ProximityPrompt`, 2 `Sound` → **Bersih (0 script)** |
| Bangunan Deret Ruko Kampung | `ruko kecil (small shophouse)` | `17869163191` | `fathingamer9554` | Komunitas Lokal | 0 script bawaan → **Bersih (0 script)** |
| Bangunan Warung Warga | `Warung Makan [FREE]` | `16403279361` | `xzyerZack` | Komunitas Lokal | 0 script bawaan; 4 `Seat` di-disable → **Bersih (0 script)** |
| Pos Ronda Kampung + Kentongan | `🌠 [New!] Pos Ronda Indonesia` | `113590787239421` | `vanwe001` | Komunitas Lokal | **Dihapus 1 `Script` mencurigakan** (`Model.Protocol`) → **Bersih (0 script)** |
| Gapura Masuk & Keluar Kampung | `Gapura V2` | `7830668467` | `AESRT0S` | Komunitas Lokal | 0 script bawaan → **Bersih (0 script)** |
| Meja Kasir L-Shape Utama | `Cashier` | `11163964394` | `nikitasokolov2004` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Meja Kasir & Etalase Sayap | `Store Counter` | `10594154868` | `1_DZN` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Rak Warung / Jajanan | `Store Shelf w/ Food` | `10463197885` | `imliamob` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Rak Display Dalam Loket | `ShopInterior_Shelf_01` | `12342086399` | `lovegirl8560` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Kursi Plastik Merah (Kursi Bakso) | `red plastic chair` | `4982919064` | `quangminhball` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Kursi Plastik Biru (Kursi Bakso) | `plastic chair` | `4791341837` | `quangminhball` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Bangku Taman Bundaran & Lapangan | `Park Bench (Mesh)` | `4141588213` | `bearduckmonkey` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Pohon Beringin / Rindang Kampung | `Tree` | `580221169` | `SheriffTaco` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Pohon Tepi Jalan & Gang | `Tree` | `5270063257` | `Szints` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Semak Bunga Taman | `FlowerBush` | `9639782964` | `EmeraldKingExtabyte` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Pot Tanaman Hias | `Fiddle-leaf fig potted plant` | `11900728265` | `harht` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Pot Tanaman Kecil | `Potted Plant` | `9555769312` | `SRTSpecialAcademy` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Motor Parkir Warga (8 Warna Skuter) | `Low Poly Scooter Bundle Pack (Prop)` | `11668029649` | `Mustrive` | Verified | 0 script bawaan (diekstrak per unit 93 part) → **Bersih (0 script)** |
| Tiang Listrik & Lampu Jalan | `Electrical Pole with automatic street light` | `14376291038` | `Bowser16750` | Verified | **Dihapus 2 `Script`** (`StreetLight...Script`) → **Bersih (0 script)** |
| Printer Kasir 9-Pin Dot Matrix | `A Really Old Printer` | `484673127` | `ElderSquirrelsSkyrim` | Verified | 0 script bawaan (+ `PaperExit` & struk 3D) → **Bersih (0 script)** |
| Mesin Fotokopi Sudut Loket | `Office Printer` | `12778926198` | `ryancawford` | Verified | 0 script bawaan; decal merek dihapus → **Bersih (0 script)** |
| Komputer Kasir Tabung CRT (Lv 1) | `Old Computer` | `5577580697` | `divvilite` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Komputer Kasir Upgrade (Lv 2) | `Computer (MESH)` | `2560464249` | `caIicokritter` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Kipas Angin Berdiri | `18"Thermoloth Stand Fans` | `86456062972543` | `wwwgoogboy` | Verified | **Dihapus 26 `Script`**, 12 `Sound`, 9 `ClickDetector` → **Bersih (0 script)** |
| Dispenser Air + Galon | `Galon` | `104984937314169` | `fendicubek` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Jam Dinding Loket | `Wall Clock` | `14017166278` | `EdwardDane` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Kardus Arsip & Stok Kertas | `Cardboard Box Set` | `16040697244` | `Guy_Awe` | Verified | 0 script bawaan → **Bersih (0 script)** |
| Tempat Sampah | `Park Trash Can` | `9523877223` | `Disruptive Industries` | Verified | 0 script bawaan → **Bersih (0 script)** |

---

## B. Aset Tambahan Fase 2 (Peta Kampung Utuh `>380×380` Studs)

| Kategori | Nama Aset Asli | Asset ID | Kreator | Status Kreator | Hasil Audit Script & Sanitasi |
|---|---|---|---|---|---|
| Kit 22 Properti Rumah & Warung Indonesia (Gerobak Bakso, Bangku Kayu, Kursi/Meja Rotan, Kompor LPG 3kg, TV Tabung, Gentong/Kendi, Petromaks, Jam Bandul, Radio) | `Indonesian House Props Kit - Rumah Indonesia` | `89268533487636` | `Indilab_Project` | Komunitas Lokal | 0 script bawaan; 2 `Seat` di-disable → **Bersih (0 script)** |
| Rumah Warga Tipe 1 (Atap Genteng Limasan + Pagar Halaman) | `Rumah Kampung Simple Indonesia` | `18239791051` | `KevanoAdyaPradipta` | Komunitas Lokal | **Dihapus 6 `Script`** (`ToiletScript`, `Fan.Script`, pintu), 4 `Sound`, 5 prompt, 1 `Seat` → **Bersih (0 script)** |
| Rumah Warga Tipe 2 (Atap Pelana Kampung) | `Rumah Warga Indonesia` | `136435046146850` | `coolofcial1` | Komunitas Lokal | **Dihapus 6 script** (`Pintu.Tekan.Script`, `TexturePack`, `CoreTextureSystem`, `LocalScript`, `ModuleScript`) → **Bersih (0 script)** |
| Rumah Warga Tipe 3 (Rumah Teras Kanopi) | `rumah warga indonesia` | `17176138331` | `AZKA99_2014` | Komunitas Lokal | **Dihapus 3 `Script`** (`Bed...Script`, `Toilet.Handle.Script`), 1 `Sound`, 4 `Seat` → **Bersih (0 script)** |
| Musholla / Masjid Kampung (Kubah, Menara & Tempat Wudhu) | `Masjid` | `88882367554012` | `greyceluser` | Komunitas Lokal | **Dihapus 6 script** (`2 Script LightConfig`, `4 ModuleScript`), lampu dibatasi `<=0,45` → **Bersih (0 script)** |
| Gerobak Bakso Keliling | `Gerobak Bakso` | `11770070554` | `PenjagaPos_PJL` | Komunitas Lokal | 0 script bawaan → **Bersih (0 script)** |
| Pohon Pisang Kebun & Tepi Sawah | `Pokok Pishang` | `16341178158` | `Ilunairis` | Verified | 0 script bawaan (`9 MeshPart`) → **Bersih (0 script)** |
| Jembatan Sungai Kampung | `Bridge` | `13586710042` | `• Tice's Tropics •` | Verified | 0 script bawaan (`1 MeshPart`) → **Bersih (0 script)** |
| Rumah Warga Tipe 4 (Varian Perumahan Kuning-Putih) | `Rumah Perumahan Indonesia` | `135278502488779` | `coolofcial1` | Komunitas Lokal | **Dihapus 6 script** (`Pintu`, `TexturePack`, `CoreTextureSystem`) → **Bersih (0 script)** |
| Rumah Warga Tipe 5 (Varian Halaman Luas) | `Rumah Indonesia` | `128917428995999` | `vanwe001` | Komunitas Lokal | **Dihapus 7 script** (termasuk `Model.Protocol`, `ToiletScript`, `Fan.Script`) → **Bersih (0 script)** |
| Warteg Kampung | `Warteg Indonesia` | `98140462531592` | `coolofcial1` | Komunitas Lokal | **Dihapus 5 script**; 7 `Seat` di-disable; plang `"Tutup"` diubah menjadi `"BUKA"` → **Bersih (0 script)** |
| Warung Tenda Penyetan / Pecel Lele | `Warung Penyetan Tent` | `132990859323500` | `CodefxRuneb1294` | Komunitas Lokal | **Dihapus 2 script** → **Bersih (0 script)** |
| Gerobak Mie Ayam Kampung | `Gerobak Mie Ayam` | `81161007955441` | `coolofcial1` | Komunitas Lokal | **Dihapus 5 script** → **Bersih (0 script)** |
| Gerobak Jajanan / Gorengan | `Gerobak Makanan` | `86486567883666` | `coolofcial1` | Komunitas Lokal | **Dihapus 5 script** → **Bersih (0 script)** |
| Pohon Kelapa Tropis | `Palm Tree` | `1436325105` | `LegendaryFrosts` | Verified | 0 script bawaan (`3 MeshPart`) → **Bersih (0 script)** |
| Rumpun Bambu Tepi Kali & Kebun | `Bamboo Clump` | `102770661612910` | `AlexanderRavioli` | Verified | 0 script bawaan (`12 MeshPart`) → **Bersih (0 script)** |
| Sepeda Keranjang Warga | `Bicycle w/ Basket` | `5575217438` | `The7evenSins` | Verified | 0 script bawaan (`1 MeshPart`) → **Bersih (0 script)** |
| Kucing Kampung Tidur di Teras | `Sleeping Cats` | `15854291420` | `Samson2955` | Verified | 0 script bawaan (`1 MeshPart`) → **Bersih (0 script)** |
| Angkot Parkir Tepi Jalan Utama | `Indonesian Angkot Pack` | `15191461976` | `JEMUELLLOYDDALIUAG` | Komunitas | 0 script bawaan; nama merek mobil dihapus (`AngkotKampung`), `VehicleSeat` di-disable → **Bersih (0 script, 0 merek)** |
| Tiang Putar Pangkas Rambut | `Barber Pole` | `1466862217` | `AuntyServin` | Verified | **Dihapus 1 `Script`** (`SpinScript`) → **Bersih (0 script)** |

---

## C. Aset Tambahan Fase 2 Mega-Kampung (`760×760` Multi-Distrik + `1.160×1.160` Cakrawala)

| Kategori | Nama Aset Asli | Asset ID | Kreator | Status Kreator | Hasil Audit Script & Sanitasi |
|---|---|---|---|---|---|
| Gazebo Kayu Taman Olahraga & Taman Bacaan | `Wooden Gazebo / Pondok` | `8410317693` | `nae_lina` | Komunitas Asia Tenggara | 0 script bawaan (`9 BasePart`, `13×14×14` studs); `Anchored = true` → **Bersih (0 script)** |
| Kios Pasar Tradisional Rakyat (Low-Poly) | `Low Poly Market Stall` | `112639145977312` | `ub_bey07` | Verified | 0 script bawaan (`10 BasePart`, `17×10×24` studs); `Anchored = true` → **Bersih (0 script)** |
| Kios Pasar Rakyat Utama | `Market Stall Simple` | `137604415182055` | `xd_Anonymous909` | Verified | 0 script bawaan (`50 BasePart`, `23×14×28` studs); `Anchored = true` → **Bersih (0 script)** |
| Pancuran Air Minum Taman & Olahraga | `Water Fountain` | `10594180383` | `1_DZN` | Verified | 0 script bawaan (`11 BasePart`, `2×5×2` studs); `Anchored = true` → **Bersih (0 script)** |



---

## D. Stage 0 — Aset Audio Terverifikasi Studio (`src/shared/Config/SoundBank.luau`)

Seluruh 14 role SFX & BGM di bawah telah melalui gerbang pembuktian `roblox-sfx` langsung di Roblox Studio (`IsLoaded == true`, `TimeLength` terukur nyata dalam rentang role, `0` error load, dan folder probe sementara dihapus sebelum penyimpanan).

| Role | Primary Asset ID | Durasi Terukur | Nama Aset | Kreator | Take Cadangan Terverifikasi |
|---|---|---|---|---|---|
| `sfx_ui_click` | `15675032796` | `0.133s` | `Roblox_UI_Small_Click` | `Roblox` | `15675059323` (`0.371s`), `12221967` (`0.293s`) |
| `sfx_numpad_beep` | `9113745088` | `0.371s` | `Cell Phone Button Presses 10 (SFX)` | `ProSoundEffects` | `9113745097` (`0.385s`), `9113745498` (`0.328s`) |
| `sfx_pc_ding` | `9126073001` | `1.163s` | `Synth Sparkle Tone High Pitch Bell Tone Ding (SFX)` | `ProSoundEffects` | `9126073026` (`1.163s`), `9119802003` (`1.360s`) |
| `sfx_pc_lag` | `9120424270` | `0.709s` | `Video Static Distortion Short Bursts Rizzy 3 (SFX)` | `ProSoundEffects` | `9120425434` (`1.397s`), `9119901727` (`0.885s`) |
| `sfx_qris_beep` | `9118776841` | `0.692s` | `Scanner Beeps 1 (SFX)` | `ProSoundEffects` | `9118776981` (`0.607s`), `9113399918` (`0.557s`) |
| `sfx_cash_drawer` | `9113728625` | `1.114s` | `Cash Register 1 (SFX)` | `ProSoundEffects` | `9113728756` (`1.079s`), `9113728042` (`2.112s`) |
| `sfx_dotmatrix_print` | `9125699350` | `4.096s` | `Motor Sounds Computer Printer Whirring Burst (SFX)` | `ProSoundEffects` | `9125699374` (`4.864s`), `9125699408` (`3.563s`) |
| `sfx_paper_tear` | `9125724621` | `1.031s` | `Paper Tear Fast Harsh Rip Rustling Movement (SFX)` | `ProSoundEffects` | `9119953256` (`1.333s`), `9119956021` (`1.088s`) |
| `sfx_printer_jam` | `9118046636` | `0.631s` | `Ratchet Wrench Gear Winding 5 (SFX)` | `ProSoundEffects` | `9118939571` (`1.130s`), `9118941667` (`0.515s`) |
| `sfx_coin_reward` | `9113849445` | `1.797s` | `Coins Or Keys Jingle 5 (SFX)` | `ProSoundEffects` | `9113849492` (`1.245s`), `127645268874265` (`1.661s`, `Roblox`) |
| `sfx_upgrade_buy` | `1844692556` | `2.168s` | `Game Show` | `APMOfficial` | `1844584757` (`2.926s`), `341542294` (`1.856s`) |
| `sfx_vip_spawn` | `1840084286` | `2.848s` | `Musical Doorbell (d)` | `APMOfficial` | `9119642861` (`3.253s`), `9114058992` (`3.296s`) |
| `sfx_customer_angry` | `9114130739` | `2.304s` | `Door Buzzer 2 (SFX)` | `ProSoundEffects` | `72577143736585` (`1.250s`), `79770034253121` (`2.090s`) |
| `bgm_loket_chill` | `90139276217402` | `160.96s` | `Coffee and Strings Acoustic Folk Instrumental` | `DistrokidOfficial` | `9046862941` (`134.16s`), `1842613783` (`163.93s`, `APMOfficial`) |

## E. Stage 0 — Prefab Internal & Rig R15 Baru (`ReplicatedStorage.Assets`, 0 Script)

Seluruh prefab berikut dibangun secara modular (bebas merek dagang, `0` script, `CanCollide=false`/`CanQuery=false` pada properti kecil, rig NPC 100% R15 `EvaluateStateMachine=false`):
- `Computers/`: `pc_1..5` (mempertahankan `pc_level_1..2`)
- `Printers/`: `printer_1..5` (mempertahankan `printer_level_1`; seluruhnya memiliki `Attachment` `PaperExit` & `StatusLED`)
- `Signs/`: `sign_0..4` (mempertahankan `sign_level_0..1`; seluruhnya memiliki `SignRole="title"` & `"subtitle"`, `AutoLocalize=false`)
- `Seating/`: `seating_1` (4 kursi plastik), `seating_2` (6 bangku tunggu besi), `seating_3` (8 sofa tunggu empuk)
- `AC/`: `ac_1` (kipas berdiri), `ac_2` (AC split 1 PK), `ac_3` (AC split ganda + air purifier)
- `Misc/`: `qris_standee`, `cash_stack_small`, `cash_stack_big`, `router_box`, `kucing_tidur` (klon bersih `Sleeping Cats` `15854291420` 0-script), `receipt_paper`
- `Customers/`: 9 rig R15 lengkap (`ibu_token`, `bapak_tagihan`, `bocil_topup`, `karyawan_qris`, `nenek_santai`, `vip_juragan`, `penipu_kasbon`, `mahasiswa_skripsi`, `pedagang_pasar`)
- `Employees/`: `kasir_npc_default` (R15 berseragam kasir loket hijau-krem + kartu ID)
- `Workspace.Map.ExchangePoints/`: `tukang_parkir`, `minimarket_lokal`, `spbu_umum` (*Pos BBM Umum & Tukar Pecahan* merah-krem generik), `pos_bank_lokal`
- `Workspace.Map.QuestNPCs/`: 6 rig R15 Story Quest Givers (`quest_bu_tini`, `quest_mbak_rani`, `quest_pak_rt`, `quest_pak_guru`, `quest_ustadz_hasyim`, `quest_pak_darto`)
