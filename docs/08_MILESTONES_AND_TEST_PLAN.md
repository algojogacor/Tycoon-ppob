# 08 — Rencana Eksekusi Bertahap (Milestone 1–4) & Test Plan

AI agent **WAJIB** menyelesaikan satu milestone penuh dan memastikan nol *error* di Output sebelum berpindah ke milestone berikutnya.

---

## Milestone 1 — Fondasi Antrean, Transaksi Dasar & Cetak Struk
**Tujuan:** Pemain baru bisa langsung masuk, melayani pelanggan PPOB dari datang sampai terima komisi dalam <60 detik.

**Lingkup Tugas:**
1. Setup struktur `src/shared`, `src/server`, `src/client` dari `templates/` + `RemotesContract.luau`.
2. `PlotService`: alokasi `Plot_1..Plot_6`, spawn pemain di `OwnerSpawn`. (Sertakan `DevFallbackBuilder` terisolasi untuk uji greybox bila model Studio belum selesai, default nonaktif di produksi.)
3. `CustomerService` (data-only di Server) + `CustomerVisualController` (pool rig + Tween di Client): antrean berdiri, timer kesabaran, *archetype* dasar (`pulsa`, `token_listrik`, `tagihan_pln`).
4. `TransactionService` + UI PC/Payment/Receipt (`CounterPCModal`, `PaymentModal`, `ReceiptModal`):
   - Input IDPEL (3–4 digit terakhir) + stepper multi-tagihan (`billCount`).
   - Pembayaran tunai + hitung & validasi kembalian dasar.
   - Animasi/audio cetak struk *dot matrix* 9-pin + tombol serahkan.
5. `EconomyService` (dasar) + `HUDController`: saldo Rupiah, reputasi, toast notifikasi, 1–2 upgrade pertama (`sign_level`, `pc_level`) untuk menguji alur <30 detik.

**Definition of Done (M1):**
- [ ] Masuk game → pelanggan pertama muncul <5 detik, tujuan jelas <10 detik.
- [ ] Transaksi pertama (termasuk cetak struk dot matrix) selesai <60 detik.
- [ ] Upgrade pertama terbeli <30–45 detik.
- [ ] Validasi IDPEL, multi-tagihan, dan kembalian 100% dicek server.
- [ ] Nol `error` dan `infinite yield` di Output.

---

## Milestone 2 — Kembalian Terbatas, Tukar Uang, Gangguan & Upgrade Lengkap
**Tujuan:** Semua keunikan simulasi PPOB aktif dan terasa hidup.

**Lingkup Tugas:**
1. `drawerStock` terbatas per pecahan + peringatan kembalian tipis + opsi penyelamat *Minta Uang Pas* & *Tunda & Tukar*.
2. Titik tukar uang (`tukang_parkir`, `minimarket_lokal`, `spbu_umum`, `pos_bank_lokal`) + `ExchangeModal`.
3. Upgrade `qris_unlock` (alur scan non-tunai bebas kembalian).
4. Gangguan operasional: PC lemot (`PC_STALLED`), printer *dot matrix* macet (`PRINTER_JAMMED`), koneksi putus (`RouterAnchor`), beserta aksi perbaikannya (nonaktif pada 5 transaksi tutorial pertama).
5. Seluruh *upgrade* (`seating_level`, `ac_level`, `sign_level`, `plot_expand`, `counter_unlock`, `cash_drawer_cap`, `wifi_router`, `employee_count`, `employee_speed`).
6. `EmployeeService`: karyawan NPC otomatis melayani di counter + menumpuk kas fisik di `CashTrayAnchor` (ambil via `CollectPad`).
7. `ShopModal` rapi (tab Fasilitas, Alat, Karyawan).

**Definition of Done (M2):**
- [ ] Kembalian tidak bisa *soft-lock* walau semua pecahan habis.
- [ ] Tukar uang mengurangi pecahan besar & menambah pecahan kecil secara akurat di server.
- [ ] QRIS berhasil mempercepat transaksi tanpa menguras laci kembalian.
- [ ] Karyawan NPC bekerja otomatis dan uang menumpuk di `CashTrayAnchor`.
- [ ] Semua prefab Studio terpasang/terganti rapi ketika *upgrade* dibeli (atau fallback aman bila belum tersedia).

---

## Milestone 3 — DataStore Aman, Rebirth, Quest Harian, VIP & Offline Earnings
**Tujuan:** Retensi dan progresi jangka panjang berjalan aman anti-kehilangan data.

**Lingkup Tugas:**
1. `DataService` (*session locking*, `SCHEMA_VERSION`, migrasi, *auto-save*, `PlayerRemoving`, `BindToClose`, mock aman di Studio).
2. Sistem **Rebirth** (`RebirthModal`, reset sesuai kontrak, multiplier permanen, gelar bertingkat).
3. **Offline Earnings** saat login ulang (cap 4 jam, aktif jika punya karyawan NPC).
4. **Pelanggan VIP langka** (spawn langka, visual khusus, tip & komisi ×3).
5. **Quest Harian**, **Daily Reward Streak 7 hari**, dan **Kode Redeem** (`QuestModal`).
6. Leaderboard komisi/rebirth dalam server (`leaderstats` ringan) & *badge hook*.

**Definition of Done (M3):**
- [ ] Keluar & masuk ulang mempertahankan saldo, pecahan, *upgrade*, *rebirth*, *streak*, *quest*, dan kode terpakai.
- [ ] Simulasi *Rebirth 1* dapat dilakukan dan *run 2* jelas terasa jauh lebih cepat.
- [ ] VIP muncul langka & memberikan komisi benar.
- [ ] Eksploitasi kirim nominal palsu lewat *remote* ditolak server.

---

## Milestone 4 — Monetisasi, Event Config, Analytics & Playtest Polish
**Tujuan:** Siap *playtest* penuh 6 pemain menuju *soft-launch*.

**Lingkup Tugas:**
1. `MonetizationService`: `ProcessReceipt` idempoten (ring buffer receipt ID), cek kepemilikan Game Pass (`x2_komisi`, `auto_collect`, `vip_loket`, `extra_employee`, `fast_process_2x`), dan Developer Product (`cash_pack_*`, `boost_komisi_30m`, `spawn_vip_customer`). *(ID tetap 0/draft sampai Arya mengisinya!)*
2. `EventService` dari `EventsConfig.luau` (Ramadan, Lebaran, 17an, Natal).
3. `AnalyticsService` hook di seluruh *funnel* utama.
4. `AudioController` lengkap + *mute toggle* musik latar & SFX tersimpan di `PlayerData.settings`.
5. Audit UI mobile di emulator **iPhone SE / Android kecil** & **tablet/PC**.
6. Uji beban **6 pemain lokal** selama **10 menit** di Roblox Studio (*Start Server + 6 Players*).

**Checklist Lulus Playtest Final v1:**
- [ ] Tujuan dipahami <10 detik, *reward* pertama <60 detik, *upgrade* pertama <30 detik.
- [ ] 10 menit main di 6-pemain tanpa satu pun *error* di Output.
- [ ] FPS stabil (target ≥30 FPS di profil HP menengah-rendah; memori klien tidak bocor setelah 10 menit).
- [ ] Tidak ada tombol saling tindih atau terpotong di layar HP 16:9 / 19.5:9.
- [ ] Screenshot arena, loket, papan nama Bahasa Indonesia, pencahayaan, dan UI lulus uji visual **"Anti AI-Slop"**.
- [ ] Semua harga & status *publish* tetap menunggu persetujuan tertulis Arya.
