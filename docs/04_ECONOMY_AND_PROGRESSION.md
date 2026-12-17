# 04 — Ekonomi, Keseimbangan & Kurva Progresi

Dokumen ini mengunci formula ekonomi agar **autentik khas PPOB Indonesia**, **bebas *soft-lock***, dan memenuhi target *pacing*: *upgrade* pertama **<30 detik**, *milestone* awal tiap **15–60 detik**, dan *Rebirth* pertama tercapai dalam **1 sesi bermain wajar (~18–25 menit)**.

---

## 1. Pemisahan Dua Jenis Uang (Kunci Autentisitas PPOB)
Di dunia nyata, nominal tagihan listrik Rp100.000 **bukan** keuntungan penjaga loket. Maka game memisahkan secara bersih:
1. **`cash` (Saldo Komisi / Untung Bersih):** Uang hasil komisi transaksi + tip pelanggan + *quest* + *daily reward*. Ini adalah mata uang utama untuk membeli seluruh *upgrade*, cabang, dan *Rebirth*.
2. **`drawerStock` (Modal Uang Fisik Kembalian per Pecahan):** Berisi jumlah lembar/koin untuk pecahan `1k`, `2k`, `5k`, `10k`, `20k`, `50k`, `100k`. Uang ini **berputar** saat menerima bayaran tunai dan memberi kembalian—bukan sumber kerugian permanen, dan ditukar 1:1 (atau biaya layanan kecil maksimal Rp500–Rp1.000 jika ingin nuansa ekstra) di titik tukar uang.

> **Alasan Desain:** Pemain merasakan serunya mengurus uang kembalian asli Rp50.000/Rp100.000 sambil angka keuntungan komisi tetap masuk akal dan laju *tycoon* terasa ngebut.

---

## 2. Daftar Layanan & Komisi (Multi-Bill Ready)
Seluruh nominal tagihan dibuat dalam kelipatan **Rp1.000** agar hitungan kembalian cepat dan nyaman di layar HP.

| ServiceId | Nama Layanan In-Game | Nominal / Unit (Rp) | Komisi / Unit (Rp) | Max Tagihan/Kunjungan | Unlock Syarat |
|---|---|---:|---:|---:|---|
| `pulsa` | Pulsa & Paket Data | 10.000 – 50.000 | 2.500 | 2 | Awal |
| `token_listrik` | Token Listrik | 20.000 – 100.000 | 3.000 | 2 | Awal |
| `tagihan_pln` | Tagihan PLN | 65.000 – 150.000 | 3.500 | 3 | Awal (Reputasi ≥ 5) |
| `pdam` | Air Bersih (PDAM) | 40.000 – 95.000 | 3.500 | 3 | Reputasi ≥ 10 |
| `bpjs` | Jaminan Kesehatan (BPJS) | 35.000 – 100.000 | 4.000 | 4 | Reputasi ≥ 20 |
| `transfer_bank` | Transfer Antar-Bank | 50.000 – 250.000 | 5.000 | 2 | `plot_expand >= 1` |
| `topup_ewallet` | Top-Up Dompet Digital | 20.000 – 100.000 | 3.000 | 3 | `plot_expand >= 1` |

*(Layanan pasca-v1 yang sudah disiapkan tempatnya di config: `tiket_kereta`, `asuransi`, `gadai`.)*

### Formula Payout Akhir Transaksi (Server-Authoritative)
```lua
baseCommission = service.commissionPerUnit * billCount
branchMultiplier = currentBranch.commissionMult       -- 1.0 (Kampung), 1.45 (Ruko/Pasar)
rebirthMultiplier = 1 + (rebirthCount * 0.75)         -- +75% permanen per Rebirth
passMultiplier = (has2xKomisi and 2 or 1) * (hasActiveBoost and 2 or 1)
eventMultiplier = activeEvent.commissionMult or 1.0

finalCommission = math.floor(baseCommission * branchMultiplier * rebirthMultiplier * passMultiplier * eventMultiplier)

-- Bonus Tip (didasarkan pada sisa kesabaran, AC, ketepatan IDPEL/multi-bill, timing bonus)
tip = math.floor(baseCommission * satisfactionFactor * (isVIP and 2.5 or 1.0) * rebirthMultiplier)
```
*(Seluruh hasil **VIP** mendapat tambahan `vipCommissionMult = 3.0` di atas `baseCommission`.)*

---

## 3. Stok Awal Pecahan Kembalian (`drawerStock`) & Titik Tukar Uang

### Starter Float (Modal Kembalian Awal)
Diberikan gratis saat pemain baru mulai / selesai *Rebirth*:
- `Rp1.000`: 10 lembar (`Rp10.000`)
- `Rp2.000`: 10 lembar (`Rp20.000`)
- `Rp5.000`: 8 lembar (`Rp40.000`)
- `Rp10.000`: 5 lembar (`Rp50.000`)
- `Rp20.000`: 2 lembar (`Rp40.000`)
- `Rp50.000`: 0 lembar
- `Rp100.000`: 0 lembar
- **Total nilai modal awal: Rp160.000** (cukup untuk ~10–15 transaksi awal sebelum perlu menukar pecahan besar pertama!).

### Lokasi Tukar Uang (`ExchangePoints`)
| ID | Nama Lokasi | Pecahan yang Bisa Diterima | Batas Tukar/Kunjungan | Fee | Cooldown |
|---|---|---|---:|---:|---:|
| `tukang_parkir` | Tukang Parkir | `1k, 2k, 5k` | Rp50.000 | Rp0 | 15 detik |
| `minimarket_lokal` | Minimarket Warga | `5k, 10k, 20k` | Rp200.000 | Rp0 | 10 detik |
| `spbu_umum` | SPBU Umum | `5k, 10k, 20k, 50k` | Rp500.000 | Rp0 | 5 detik |
| `pos_bank_lokal` | Pos Penukaran | `1k, 2k, 5k, 10k, 20k, 50k` | Rp1.500.000 | Rp0 | 3 detik |

*(Catatan: Untuk menjaga sensasi realistis namun bebas rasa kesal, menukar uang tidak dikenakan potongan besar; friksi utamanya adalah jarak tempuh & kapasitas pecahan. Upgrade `cash_drawer_cap` menambah kapasitas maksimum tiap pecahan agar pemain tidak bolak-balik terlalu sering.)*

---

## 4. Kurva Biaya Upgrade & Pacing Target (Run 1 Tanpa Robux)

| Urutan Beli Wajar | Upgrade | Efek Utama | Biaya (Rp) | Target Waktu Sejak Mulai |
|---:|---|---|---:|---|
| 1 | `sign_level` 1 (Spanduk Terpal Baru) | +20% *spawn rate*, papan nama rapi | **4.000** | **~15–25 detik** (1–2 pelanggan) |
| 2 | `pc_level` 2 (RAM Tambahan) | Proses PC -20%, peluang *lag* turun | **10.000** | ~45–60 detik |
| 3 | `ac_level` 1 (Kipas Angin Berdiri) | Hilangkan penalti panas (+15% sabar) | **20.000** | ~1,5 menit |
| 4 | `printer_level` 2 (Dot Matrix Terawat) | Cetak -25%, *paper jam* 12% → 8% | **35.000** | ~2,5 menit |
| 5 | `seating_level` 1 (Kursi Plastik 4 Seat) | Kapasitas antre +4, kesabaran awet 25% | **55.000** | ~3,5 menit |
| 6 | `cash_drawer_cap` 2 (Laci Kas Sekat) | Kapasitas pecahan +50%, aktifkan saran kembalian | **80.000** | ~5 menit |
| 7 | `qris_unlock` 1 (QRIS Loket) | 40% pelanggan bayar non-tunai! | **140.000** | ~7 menit |
| 8 | `plot_expand` 1 (Etalase Kaca) | Buka layanan Transfer & E-Wallet + Cabang Ruko visual | **220.000** | ~9–10 menit |
| 9 | `counter_unlock` 2 (Loket ke-2) | Aktifkan *Counter_2* | **300.000** | ~12 menit |
| 10 | `employee_count` 1 (Karyawan NPC #1) | *Auto-serve* di Counter_2 / bantu Counter_1 | **380.000** | ~14 menit |
| 11 | `employee_speed` 2..4 / `pc_level` 3..5 / `printer_level` 3..5 | Percepat alur drastis | 120k – 850k | 14–19 menit |
| 12 | `plot_expand` 2 (Ruko Modern) | Multiplier cabang **1,45x**, lebih banyak VIP/multi-bill | **650.000** | ~17 menit |
| 13 | **REBIRTH 1** | Multiplier permanen **1,75x** + Gelar *Juragan Kampung* | **1.000.000** (saldo) | **~18–25 menit** |

### Formula Biaya & Rebirth Lanjutan
- Untuk *upgrade* berlevel `n`: mengikuti tabel eksplisit di `UpgradesConfig.luau` agar desainer mudah melakukan *tuning* tanpa efek samping rumus eksponensial liar.
- **Rebirth `n` (1-indexed):**
  - `rebirthCost(n) = math.floor(1_000_000 * (2.25 ^ (n - 1)))`
  - Rebirth 1 = `Rp1.000.000` (reward: `1,75x` komisi permanen, gelar *Juragan Kampung*).
  - Rebirth 2 = `Rp2.250.000` (reward: `2,50x` komisi permanen, gelar *Juragan Kecamatan*).
  - Rebirth 3 = `Rp5.062.500` (reward: `3,25x` komisi permanen, gelar *Juragan Kota*).
  - Rebirth 5+ = *bonus tambahan* `+0,5x` ekstra di kelipatan 5, gelar *Juragan Nasional*.
- **Yang Di-reset saat Rebirth:** `cash`, `drawerStock` (dikembalikan ke starter float + bonus `+50%` jika rebirth ≥ 2), semua level *upgrade* (kecuali *badge*, `dailyStreak`, `redeemedCodes`, `ownedPasses`, kosmetik, `reputationTotal`, dan `rebirthCount`).
- **Offline Earnings:** Dihitung saat login ulang (jika `employee_count >= 1` dan pemain *offline* ≥ 5 menit, dibatasi maksimal **4 jam** offline cap): `offlineIncome = employees * baseRatePerMin * offlineMinutes * 0.25 * rebirthMult`. Klaim lewat popup sambutan agar terasa memuaskan.

---

## 5. Daily Reward Streak & Quest Harian
- **Daily Reward (7-hari berulang):**
  - Hari 1: Rp15.000
  - Hari 2: Rp30.000 + Isi ulang baki pecahan
  - Hari 3: Rp60.000
  - Hari 4: Boost Komisi 2x (10 menit)
  - Hari 5: Rp120.000
  - Hari 6: 1x Panggilan Pelanggan VIP gratis
  - Hari 7: Rp250.000 + Gelar Kosmetik sementara / Bonus *Badge*
- **Quest Harian (3 misi acak/hari dari pool):**
  - Layani `15 / 30` pelanggan.
  - Selesaikan `5` transaksi multi-tagihan (`billCount >= 2`).
  - Lakukan `2` kali tukar uang kembalian.
  - Bereskan gangguan PC/printer sebanyak `2` kali.
  - Layani `1` pelanggan VIP.
  - Reward: Rp15.000 – Rp75.000 (diskalakan dengan `rebirthMultiplier`).
