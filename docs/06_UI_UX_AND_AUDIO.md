# 06 — Desain UI/UX (Mobile-First) & Arahan Audio

## 1. Gaya Visual UI ("DOM-Style Clean, Bukan AI-Slop")
- **Inspirasi Nuansa:** Estetika loket/koperasi Indonesia modern yang rapi, bersih, dan hangat — bukan kotak hitam transparan neon cyberpunk.
- **Palet Warna Disarankan (`Theme.luau`):**
  - *Surface / Panel Utama:* Krem bersih `#F7F4EC` atau putih gading `#FFFFFF` dengan border `#D9D2C5` (radius `12–16px` via `UICorner`).
  - *Primary Action (Brand Loket):* Hijau tosca/emerald segar `#138A63` (hover/press `#0F6E4F`) — terasa akrab, optimistis, dan khas layanan pembayaran Indonesia.
  - *Accent / Highlight Uang:* Kuning/Emas hangat `#E5A000` (komisi, tip, tombol VIP).
  - *Alert / Gangguan (Jam / Kembalian Tipis):* Merah bata `#D64545` & Oranye amber `#E07B28`.
  - *Teks Utama:* Charcoal `#1E242B` (kontras tinggi di layar HP terang!).
  - *Panel Layar PC Loket (Retro PPOB):* Abu-abu monitor klasik `#ECEFF1` dengan *header bar* biru/hijau aplikasi kasir dan *font monospace* (`Enum.Font.Code` / `RobotoMono`) untuk IDPEL & pratinjau struk.
- **Aturan Responsif HP:**
  - `ScreenGui.ResetOnSpawn = false`, `IgnoreGuiInset = false`.
  - Gunakan `UIScale` dinamis berbasis tinggi layar (basis desain 1280×720, clamp skala `0.65` – `1.15`).
  - Area tombol utama selalu jauh dari jempol kiri (*joystick*) dan jempol kanan (*jump*). Saat modal PC/Pembayaran terbuka, sembunyikan tombol tidak relevan sementara.
  - Semua tombol tekan minimal `44×44` satuan layar efektif.

---

## 2. Daftar Layar & Tata Letak

### A. HUD Utama (Selalu Terlihat)
- **Top-Left:** Kartu ringkas **Saldo Komisi (`Rp125.000`)** + **Reputasi (⭐ `24`)** + indikator **Gelar/Rebirth**.
- **Top-Center (Kondisional):** Pita notifikasi ramping hanya muncul saat penting (`Kembalian 5k/10k tipis!`, `Printer Loket 1 Macet!`, `Pelanggan VIP Datang!`).
- **Top-Right:** Tombol kompak **Audio (Mute/Unmute)** + **Settings**.
- **Left/Bottom Dock:** Tombol akses cepat berikon jelas & teks pendek: **`Shop`**, **`Quest`**, **`Rebirth`**, **`Tukar Uang`** (indikator arah panah saat kembalian tipis).
- **World-Space Billboards (Minimalis):**
  - Di atas pelanggan yang antre: ikon kecil jenis layanan + *progress bar* kesabaran (hijau → kuning → merah). Tidak ada paragraf teks menumpuk di layar!

### B. Modal Komputer PPOB (`CounterPCModal`)
Tata letak 2 kolom bersih di lanskap HP:
- **Kiri (Nota Pelanggan):** Avatar/archetype, nama, dialog singkat, jenis layanan, **IDPEL** yang ditebalkan, jumlah tagihan (`3 Bulan`), dan metode bayar (`TUNAI` / `QRIS`).
- **Kanan (Aplikasi Kasir Generik):**
  - Kolom IDPEL + **Numpad besar 3×4** (cukup masukkan 3–4 digit terakhir atau tekan tombol bantu).
  - Stepper jumlah tagihan: **`[-] [ 1 ] [+]`**.
  - Rincian biaya: `Tagihan + Komisi`.
  - Tombol hijau besar: **`CEK & PROSES`** → berubah jadi bar progres loading PC (jika PC lemot, muncul tombol merah **`REFRESH PC`**).

### C. Modal Pembayaran (`PaymentModal`)
- **Mode Tunai:**
  - Header jelas: `Total: Rp125.000` | `Uang Diterima: Rp150.000` | **`Kembalian: Rp25.000`** | `Dipilih: Rp0`.
  - Baris **Baki Uang Pecahan** (visual menyerupai warna kertas Rupiah generik tanpa gambar wajah tokoh asli, dengan angka jelas `1k`, `2k`, `5k`, `10k`, `20k`, `50k` dan badge stok `x8`).
  - Tombol bantu: **`Hapus`**, **`Saran Otomatis`** (terbuka di `cash_drawer_cap >= 2`), **`Minta Uang Pas`** (hanya jika stok kurang), dan **`KONFIRMASI KEMBALIAN`**.
- **Mode QRIS:**
  - Tampilan *standee* QR generik dengan animasi garis *scan* + indikator *"Menunggu konfirmasi scan..."* → tombol **`TERIMA PEMBAYARAN`**.

### D. Modal Struk & Printer Dot Matrix (`ReceiptModal`)
- Pratinjau kertas **continuous form** bergerigi/berlubang samping di tengah layar (font *monospace*):
  - Judul loket pemain (misal `LOKET JAYA BERSAMA`)
  - Layanan, IDPEL disamarkan sebagian (misal `5210****1903`), Periode (`3 Bulan`), Total, Metode Bayar, Tanggal/Waktu.
- Jika *paper jam*: overlay merah **`KERTAS NYANGKUT!`** dengan tombol tap **`TARIK KERTAS (0/3)`**.
- Saat selesai cetak: tombol besar **`SERAHKAN STRUK`**.

### E. Modal Tukar Uang (`ExchangeModal`)
- Menampilkan lokasi aktif (*Tukang Parkir*, *Minimarket Warga*, *SPBU Umum*, *Pos Penukaran*).
- Pilih pecahan yang **diberikan** (misal `1× Rp100.000`) → pilih paket pecahan yang **diterima** (misal `10× Rp5.000 + 5× Rp10.000` atau `preset` satu-tap: **`Paket Receh`**, **`Paket Campur`**).
- Menampilkan kapasitas sisa laci kas sebelum menukar.

### F. Modal Shop, Rebirth, Quest & Daily Reward
- **Shop:** Tab bersih → `Fasilitas` (AC, Kursi, Papan Nama, Ekspansi, Loket) | `Alat` (PC, Printer, Router, Laci Kas, QRIS) | `Karyawan` | `Robux Shop` (Game Pass & Produk). **Tanda label harga Rupiah vs R$ jelas dibedakan warna.**
- **Rebirth:** Grafik perbandingan `Multiplier Saat Ini` vs `Setelah Rebirth`, daftar apa yang di-reset & disimpan, progress bar menuju target saldo.
- **Quest & Kode Redeem:** Tab `Quest Harian`, `Daily Reward 7 Hari`, dan input **`Kode Redeem`**.

---

## 3. Daftar Audio & Efek Suara (SFX / BGM)
Semua sound ID disimpan di satu modul `AudioController.luau` (placeholder `rbxassetid://0` sampai aset suara asli diunggah/dipilih di Creator Store yang bebas hak cipta).

| Key Audio | Deskripsi Nuansa | Momen Putar |
|---|---|---|
| `sfx_ui_click` | Klik lembut tombol UI | Navigasi tab / menu |
| `sfx_numpad_beep` | Bunyi tombol kasir/numpad pendek | Input IDPEL |
| `sfx_pc_ding` | Suara sukses cek tagihan | Tagihan berhasil dimuat |
| `sfx_pc_lag` | Dengung kipas / *error chime* ringan | PC lemot / timeout |
| `sfx_qris_beep` | Bunyi sukses scan non-tunai | Konfirmasi bayar QRIS |
| `sfx_cash_drawer` | Laci kas logam terbuka (`ching-krek`) | Mulai/selesai bayar tunai |
| `sfx_dotmatrix_print` | **Suara ikonik cetak dot matrix 9-pin (`bzz-dzzt-bzz-dzzt`)** | Selama `PRINTING_RECEIPT` |
| `sfx_paper_tear` | Bunyi sobek kertas kontinyu (`sreet!`) | Saat `SERAHKAN STRUK` |
| `sfx_printer_jam` | Bunyi motor tertahan (`krek-beep!`) | Saat `PRINTER_JAMMED` |
| `sfx_coin_reward` | Koin / uang kertas masuk ceria | Komisi + Tip diterima |
| `sfx_upgrade_buy` | Chime naik level hangat | Berhasil beli upgrade |
| `sfx_vip_spawn` | Lonceng pintu spesial (`ting-tong!`) | Pelanggan VIP masuk |
| `sfx_customer_angry` | Gumam kesal ringan / buzz pendek | Pelanggan pergi tanpa dilayani |
| `bgm_loket_chill` | Musik santai akustik/lo-fi nuansa kampung (opsional, loop pelan, default OFF/kecil & ada tombol mute) | Sepanjang sesi |
