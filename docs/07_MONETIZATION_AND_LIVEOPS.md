# 07 — Monetisasi, Event Musiman, Live-Ops & Roadmap

> **PERINGATAN KERAS:** Seluruh harga di bawah adalah **DRAFT acuan desain**. Harga final di Creator Dashboard diputuskan oleh **Arya**. AI agent **TIDAK BOLEH** mengubah harga atau mengaktifkan ID produk tanpa persetujuan Arya.

---

## 1. Prinsip Monetisasi Adil (Anti Pay-to-Win)
- Pemain gratis (F2P) bisa membuka seluruh layanan, cabang v1, karyawan NPC otomatis, QRIS, serta mencapai *Rebirth* berulang kali.
- Pembelian Robux hanya mempercepat laju, memberi otomatisasi ekstra, kenyamanan, atau tampilan bergaya.
- **Anti-Spam Prompt:** Prompt pembelian Robux hanya boleh muncul ketika pemain membuka tab Robux di Shop atau menekan tombol pintasan kontekstual yang jelas (maksimal 1x per sesi jika ada penawaran non-intrusif, tanpa pop-up paksa saat sedang melayani pelanggan!).

---

## 2. Daftar Game Pass (Sekali Beli — Draft Harga Arya)

| Key Config | Nama In-Game | Draft Harga | Fungsi & Aturan Teknis |
|---|---|---:|---|
| `x2_komisi` | **2x Komisi** | 199 R$ | Menggandakan `finalCommission` dari semua transaksi (termasuk karyawan NPC). |
| `auto_collect` | **Auto-Collect** | 149 R$ | **Mekanik Jelas:** Uang hasil kerja **karyawan NPC** & bonus *overflow* normalnya menumpuk secara fisik di **`CashTrayAnchor`** (diambil lewat `CollectPad` / tekan `E`). Dengan pass ini, tumpukan kas otomatis berpindah ke saldo `cash` pemain tiap 3 detik dengan FX ringan! |
| `vip_loket` | **VIP Loket** | 399 R$ | Tampilan kosmetik papan/kursi loket eksklusif emas, gelar *Loket VIP*, +15% kecepatan antrean VIP, bonus +20% kapasitas laci kembalian. |
| `extra_employee` | **Karyawan Ekstra** | 249 R$ | Membuka **+1 slot karyawan NPC** ekstra di atas batas standar F2P (bahkan sebelum memenuhi syarat ruang penuh di *Counter* tambahan). |
| `fast_process_2x` | **Proses Kilat 2x** | 149 R$ | Memangkas waktu loading PC dan durasi cetak printer *dot matrix* hingga 50% (stacking dengan level *upgrade* alat). |

*(Catatan opsional untuk pertimbangan Arya saat launch: di pasar Roblox Indonesia, *entry pass* kecil di kisaran 19–49 R$ seperti Starter Kosmetik "Kucing Kasir" atau "Stiker Spanduk Lucu" sering membantu konversi pembeli Robux pertama. Tidak dimasukkan ke v1 sebelum disetujui Arya.)*

---

## 3. Daftar Developer Product (Berulang — Draft Harga Arya)

| Key Config | Nama In-Game | Draft Harga | Fungsi |
|---|---|---:|---|
| `cash_pack_small` | **Paket Rupiah Kecil** | 49 R$ | Tambah modal/komisi instan (skala wajar dengan `rebirthMultiplier`, misal `Rp75.000 * mult`). |
| `cash_pack_med` | **Paket Rupiah Sedang** | 99 R$ | Tambah `Rp200.000 * mult`. |
| `cash_pack_large` | **Paket Rupiah Besar** | 199 R$ | Tambah `Rp500.000 * mult`. |
| `boost_komisi_30m` | **Boost Komisi 30 Menit** | 49 R$ | Multiplier `2x` sementara selama 1.800 detik (timer disimpan di `PlayerData` agar aman jika keluar sebentar). |
| `spawn_vip_customer` | **Panggil Pelanggan VIP** | 79 R$ | Langsung memunculkan 1 pelanggan VIP ke antrean loket pemain (server check: jika antrean penuh, diberi antrean prioritas berikutnya). |

---

## 4. Sistem Live-Ops & Pertumbuhan

### A. Event Musiman Konfigurabel (`EventsConfig.luau`)
Semua *event* diatur sebagai *toggle* data (bisa dinyalakan/dimatikan berdasarkan jadwal UTC atau *override flag*):
- **`ramadan`:** Pelanggan sore lebih ramai (*ngabuburit*), bonus tip menjelang maghrib, dekorasi lampu gantung/spanduk ucapan, *quest* bertema Ramadan.
- **`lebaran`:** Lonjakan permintaan **tukar uang pecahan baru** & **transfer**, komisi `1,25x`, hadiah login spesial.
- **`kemerdekaan_17an`:** Dekorasi umbul-umbul merah putih, *event* transaksi 17x berhadiah *badge*/bonus Rupiah.
- **`natal_tahun_baru`:** Lonjakan paket data & token liburan, dekorasi hangat akhir tahun.

### B. Kode Redeem (`RedeemCodesConfig.luau`)
Contoh struktur:
- `LOKETBARU` → Rp10.000 + isi ulang pecahan kecil (bisa dinonaktifkan/diedit Arya di config).
- `JURAGAN2026` → Boost komisi 10 menit.

### C. Badge Roblox (Disiapkan sejak v1)
1. **Struk Pertama!** — Selesaikan 1 transaksi pertama.
2. **Bebas Receh** — Lakukan penukaran uang pertama kali.
3. **Go Digital!** — Aktifkan pembayaran QRIS.
4. **Cabang Ruko** — Buka ekspansi `plot_expand = 2`.
5. **Juragan Kampung** — Capai *Rebirth* pertama.
6. **Layanin Sultan** — Berhasil layani 1 pelanggan VIP.

### D. Analytics Hook (`AnalyticsService.luau`)
Gunakan *wrapper* terpusat (siap disambungkan ke `AnalyticsService` bawaan Roblox atau log pengujian Studio) untuk merekam event kunci:
- `onboarding_first_customer_served` (catatan `elapsedSeconds`)
- `onboarding_first_upgrade_bought` (`upgradeId`, `elapsedSeconds`)
- `economy_cash_stockout` (saat kembalian tidak cukup)
- `economy_exchange_completed` (`pointId`, `amount`)
- `fault_triggered` (`kind`: `pc_lag`, `printer_jam`, `router_down`)
- `progression_rebirth` (`rebirthCount`, `sessionMinutes`)
- `monetization_shop_opened` / `monetization_prompt_triggered` (`productKey`, `context`)
- `perf_client_heartbeat_sample` (sample FPS rata-rata tiap 2 menit di client → statistik QA)

### E. Roadmap Update Pasca-v1
1. **Cabang Kota Baru:** Dunia/tema *sub-place* (Pusat Kota, Terminal, Perkampungan Pantai).
2. **Layanan Baru:** Cukup tambah baris di `TransactionsConfig.luau` (`tiket_kereta`, `asuransi`, `gadai`, `cicilan_motor`).
3. **Karyawan Langka Koleksi:** Sistem rekrutmen staf dengan sifat unik (Cepat Cetak, Ramah Tip, Jago IT Anti-Lag).
4. **Kompetisi Mingguan Antar-Loket:** Papan peringkat mingguan komisi/reputasi tertinggi di *server* & *global OrderedDataStore*.
