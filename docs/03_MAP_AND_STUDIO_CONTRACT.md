# 03 — Peta Dunia & Kontrak Aset Roblox Studio

Dokumen ini menjadi jembatan antara **manusia/builder 3D di Roblox Studio** dan **AI coding agent (`.luau`)**. Semua nama objek, hirarki folder, dan `Attribute` di bawah bersifat **kontrak mengikat**.

---

## 1. Gambaran Peta (Map Layout — 1 Lingkungan Kampung/Ruko Hidup)

```text
                [ AREA UTARA: Jalan Raya & Fasilitas Umum ]
  ┌───────────────────┐   ┌──────────────────┐   ┌──────────────────────┐
  │  MINIMARKET WARGA │   │    SPBU UMUM     │   │ POS PENUKARAN / BANK │
  │ (Tukar 5k/10k/20k)│   │ (Kapasitas Besar)│   │  (Unlock Mid-Game)   │
  └───────────────────┘   └──────────────────┘   └──────────────────────┘
=============================================================================
                  Jalan Aspal 2 Lajur (Traffic Ringan / Dekorasi)
                  + Tiang Listrik, Pohon Rindang, Gerobak Lewat
-----------------------------------------------------------------------------
 [Plot_1]   [Plot_2]   [Plot_3]   [Plot_4]   [Plot_5]   [Plot_6]
  Loket      Loket      Loket      Loket      Loket      Loket
   │           │          │          │          │          │
   └───────────┴────┬─────┴──────────┴──────────┴──────────┴──────────┘
              [TUKANG PARKIR] (Pos dekat kavling — pecahan kecil 1k/2k/5k)
```

### Detail Zona Cabang (Branch / Ekspansi)
Untuk **v1**, agar performa 6 pemain di HP tetap ringan dan tidak memecah *server*:
- **Cabang 1 — Kampung / Teras Perumahan (Starter):** Tema dinding cat hijau/krem, atap spandek/genteng, meja kayu, kursi plastik merah/biru, jalanan gang aspal.
- **Cabang 2 — Area Ruko Pasar / Pusat Kecamatan (Upgrade/Expansion Tier):** Di-unlock di dalam *plot* yang diperluas (transformasi bangunan **Zone_1 → Zone_2 → Zone_3**) dengan **multiplier komisi & tipe pelanggan baru** (lebih banyak *multi-bill* dan pelanggan *QRIS*).
- *(Pasca-v1 / Roadmap)*: Cabang kota baru sebagai teleport *Sub-Place* atau dunia *World 2*.

### Arahan Pencahayaan & Nuansa Lokal ("Anti AI-Slop")
- **Lighting:** Waktu default **pagi-sore cerah hangat** (misal `ClockTime = 15.3`, bayangan lembut, `Atmosphere` tipis bernuansa tropis Indonesia, tidak terlalu gelap/neon).
- **Detail Lingkungan Wajib (dibangun di Studio):**
  - Papan nama loket berbahasa Indonesia (misal: *"LOKET BERKAH BERSAMA — TOKEN • PULSA • BPJS • PDAM • TRANSFER"*).
  - Kalender dinding, jam dinding bulat, galon/gelas air di meja, keset kaki, spanduk promo generik, tiang listrik + kabel udara tipis, pot tanaman/motor parkir dekoratif.
  - **Hindari** *baseplate* abu-abu kosong, warna *neon* menyilaukan, dan model kotak polos.

---

## 2. Kontrak Hirarki `Workspace`

```text
Workspace/
├── Map/
│   ├── Environment/             # Bangunan dekor, jalan, pohon, lampu jalan
│   └── ExchangePoints/          # Folder titik tukar uang (WAJIB)
│       ├── tukang_parkir/       # Model
│       │   ├── PromptPart       # BasePart (tempat ProximityPrompt)
│       │   └── NPCAnchor        # BasePart / Attachment
│       ├── minimarket_lokal/
│       │   ├── PromptPart
│       │   └── NPCAnchor
│       ├── spbu_umum/
│       │   ├── PromptPart
│       │   └── NPCAnchor
│       └── pos_bank_lokal/
│           ├── PromptPart
│           └── NPCAnchor
└── Plots/
    ├── Plot_1/                  # Attribute: PlotIndex (number = 1)
    ├── Plot_2/                  # Attribute: PlotIndex (number = 2)
    ├── Plot_3/                  # Attribute: PlotIndex (number = 3)
    ├── Plot_4/                  # Attribute: PlotIndex (number = 4)
    ├── Plot_5/                  # Attribute: PlotIndex (number = 5)
    └── Plot_6/                  # Attribute: PlotIndex (number = 6)
```

---

## 3. Kontrak Isi Setiap `Plot_X`

Setiap `Plot_X` wajib berisi objek-objek penanda (*anchor*) berikut. Script AI **tidak boleh** mengasumsikan posisi koordinat dunia keras (*hardcoded world Vector3*), melainkan membaca `CFrame` dari *anchor* ini:

```text
Plot_1/                          # Attribute: PlotIndex = 1, OwnerUserId = 0
├── OwnerSpawn                   # BasePart (tempat pemain spawn di depan/dalam loket)
├── SpawnPoint                   # BasePart (titik awal NPC muncul dari pinggir jalan)
├── ExitPoint                    # BasePart (titik NPC keluar & despawn)
├── RouterAnchor                 # BasePart (ProximityPrompt restart koneksi)
├── SignSlot                     # BasePart (Attachment/pivot untuk model papan nama)
├── QueueNodes/                  # Folder
│   ├── QueueNode_01 ... 12      # BasePart (posisi berdiri antrean, menghadap ke counter)
├── SeatNodes/                   # Folder
│   ├── SeatNode_01 ... 08       # BasePart (posisi duduk saat upgrade kursi aktif)
├── ACSlots/                     # Folder
│   ├── ACSlot_1                 # BasePart (posisi kipas/AC utama)
│   └── ACSlot_2                 # BasePart (posisi AC ganda level 3)
├── VisualMounts/                # Folder container model dinamis yang dipasang script
│   ├── Building                 # Model bangunan aktif (Zone_1 / Zone_2 / Zone_3)
│   ├── Seating                  # Model kursi tunggu aktif
│   ├── AC                       # Model pendingin aktif
│   └── Sign                     # Model papan nama aktif
└── Counters/                    # Folder
    ├── Counter_1/               # Aktif sejak awal (Attribute: CounterIndex = 1)
    │   ├── CustomerSpot         # BasePart (posisi berhenti pelanggan di depan loket)
    │   ├── EmployeeSpot         # BasePart (posisi berdiri pemain/karyawan NPC)
    │   ├── InteractPart         # BasePart (ProximityPrompt "Layani Pelanggan")
    │   ├── PCAnchor             # BasePart (mount PC level 1..5)
    │   ├── PrinterAnchor        # BasePart (mount Printer Dot Matrix 9-pin level 1..5 + animasi kertas)
    │   ├── QRISAnchor           # BasePart (mount standee QRIS saat qris_unlock == 1)
    │   ├── CashTrayAnchor       # BasePart (tempat tumpukan uang hasil karyawan NPC!)
    │   └── CollectPad           # BasePart (sentuh/injak atau prompt untuk ambil uang CashTray)
    ├── Counter_2/               # Aktif saat counter_unlock >= 2
    └── Counter_3/               # Aktif saat counter_unlock >= 3
```

---

## 4. Kontrak `ReplicatedStorage.Assets` (Prefab Studio)

AI agent akan meng-clone prefab dari sini berdasarkan nama ID di `UpgradesConfig.luau`. Jika prefab dengan level tertentu belum ada di Studio, script wajib memakai *fallback* teraman (tetap tampilkan model level sebelumnya + *log warning* satu kali, jangan *crash*).

```text
ReplicatedStorage/
└── Assets/
    ├── Buildings/
    │   ├── plot_expand_0        # Teras kampung sederhana (meja lipat/kayu + terpal)
    │   ├── plot_expand_1        # Kios etalase kaca aluminium pinggir jalan
    │   └── plot_expand_2        # Ruko modern keramik lengkap area tunggu
    ├── Computers/
    │   ├── pc_1                 # CRT / PC jadul putih kusam
    │   ├── pc_2                 # Monitor LCD kotak + casing standar
    │   ├── pc_3                 # Monitor widescreen bersih
    │   ├── pc_4                 # Dual monitor loket cepat
    │   └── pc_5                 # Workstation pro ultra-rapi
    ├── Printers/
    │   ├── printer_1            # Printer Dot Matrix 9-Pin klasik (bodi kusam + kertas kontinyu)
    │   ├── printer_2            # Dot Matrix 9-Pin terawat (pita baru)
    │   ├── printer_3            # Dot Matrix cepat + rak kertas
    │   ├── printer_4            # Dot Matrix heavy-duty / duplex
    │   └── printer_5            # Printer loket profesional kecepatan tinggi
    ├── Seating/
    │   ├── seating_1            # Kursi plastik warna merah/biru
    │   ├── seating_2            # Bangku panjang besi ruang tunggu
    │   └── seating_3            # Sofa tunggu nyaman berderet
    ├── AC/
    │   ├── ac_1                 # Kipas angin berdiri
    │   ├── ac_2                 # AC Split 1 PK + remote
    │   └── ac_3                 # AC Split ganda + purifier
    ├── Signs/
    │   ├── sign_1               # Spanduk terpal baru
    │   ├── sign_2               # Banner cetak rapi
    │   ├── sign_3               # Neon box menyala hangat
    │   └── sign_4               # Papan LED / signage modern
    ├── Misc/
    │   ├── qris_standee         # Standee meja QR generik
    │   ├── cash_stack_small     # Tumpukan uang kecil di CashTray
    │   ├── cash_stack_big       # Tumpukan uang tebal di CashTray
    │   ├── receipt_paper        # Lembar struk kontinyu animasi keluar printer
    │   └── router_box           # Kotak router Wi-Fi dinding
    ├── CustomerRigs/            # Pool NPC ringan (Anchored/Client-side Tween!)
    │   ├── ibu_token
    │   ├── bapak_tagihan
    │   ├── bocil_topup
    │   ├── karyawan_qris
    │   ├── nenek_santai
    │   └── vip_juragan
    └── EmployeeRigs/
        └── kasir_npc_default
```

### Catatan Khusus Aset `Printer Dot Matrix`
- Referensi desain: bentuk kotak klasik traktor-feed dengan pengatur kertas berlubang di sisi kiri/kanan, penutup plastik transparan di atas pita cetak, dan `Attachment` bernama **`PaperExit`** tempat script mengeluarkan `receipt_paper` saat proses cetak berlangsung.
- **Tanpa logo/teks merek dagang asli** pada tekstur *casing* printer. Gunakan label generik seperti `"DOT-9 CLASSIC"` atau `"LX-PPOB 9P"`.
