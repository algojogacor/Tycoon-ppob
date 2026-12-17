# 01 — Product Requirements Document (PRD): Tycoon Loket PPOB

- **Pemilik Proyek:** Arya
- **Genre:** Roblox Tycoon / Job Simulator (Tema Lokal Indonesia)
- **Target Pemain per Server:** 6 pemain (6 *plot* kavling loket)
- **Platform Utama:** Mobile (Android/iOS kelas *entry-level* s.d. menengah) + PC/Tablet
- **Bahasa Game:** Bahasa Indonesia santai dan autentik
- **Validasi Pasar:** Tema keseharian lokal Indonesia terbukti diminati (referensi internal brief: *Warung Madura Tycoon* mencapai 1,3 juta *visits* dalam sebulan pada Des 2026).

---

## 1. Visi & Nilai Unik (USP)
**Tycoon Loket PPOB** mensimulasikan pengalaman nyata menjaga loket pembayaran tagihan dan top-up di Indonesia. Berbeda dari tycoon kasir generik yang hanya mengklik tombol lalu uang mengalir otomatis, game ini menghidupkan detail autentik PPOB:
- Pelanggan antre (berdiri lalu bisa di-upgrade ke kursi tunggu & ruang ber-AC).
- Pelanggan menyerahkan **ID Pelanggan (IDPEL)** dan terkadang membayar **multi-tagihan sekaligus** (misal PLN 3 bulan, PDAM 2 bulan).
- Pembayaran awal menggunakan **uang tunai** dengan **stok uang kembalian terbatas**—pemain harus **menukar uang pecahan** ke lokasi sekitar (Minimarket Warga, SPBU Umum, Tukang Parkir) saat receh menipis!
- **QRIS** dibuka sebagai *upgrade* lanjutan untuk mempercepat transaksi dan mengurangi beban kembalian tunai.
- Struk dicetak melalui **printer *dot matrix* 9-pin klasik** (traktor-feed kertas kontinyu, bunyi cetak khas, dan risiko kertas nyangkut/*paper jam* sampai di-upgrade).
- **PC lemot**, gangguan koneksi, kepanasan tanpa AC, dan **keluh kesah lucu** pelanggan menjadi bumbu gameplay dan momen komedi yang mudah direkam (*clippable*) untuk TikTok/Shorts.

---

## 2. Target Audiens
- Pemain Roblox Indonesia usia remaja/dewasa muda maupun anak-anak yang akrab dengan suasana loket listrik, konter pulsa, warung pinggir jalan, dan *roleplay* pekerjaan.
- Mayoritas mengakses lewat ponsel sehingga UI harus lega, teks mudah dibaca, alur interaksi berbasis *tap* cepat (bukan ketikan keyboard panjang), dan performa ringan.

---

## 3. Core Loop Ringkas
1. **Kedatangan & Antrean:** Pelanggan NPC datang dengan kebutuhan transaksi, IDPEL, jumlah tagihan, dan *timer* kesabaran.
2. **Input IDPEL & Cek Tagihan:** Pemain memasukkan/mengonfirmasi IDPEL di komputer loket (interaksi cepat ramah HP) dan memproses jumlah tagihan/bulan yang diminta.
3. **Pembayaran:**
   - Awal: **Tunai** (kelola uang kembalian fisik dari baki pecahan terbatas).
   - Upgrade: **QRIS** (scan non-tunai, bebas kembalian, risiko selisih rendah).
4. **Cetak Struk:** Cetak di **printer *dot matrix* 9-pin** dengan suara & animasi keluarnya kertas kontinyu; tangani *paper jam* atau PC lemot bila terjadi.
5. **Penyerahan & Reward:** Serahkan struk (+ kembalian jika tunai) ke pelanggan. Dapatkan **komisi Rupiah**, **tip** kepuasan, dan **reputasi**.
6. **Ekspansi & Upgrade:** Perkuat PC, printer, kursi tunggu, AC, kapasitas laci kembalian, papan nama, perluasan kavling, QRIS, loket ke-2/3, karyawan NPC otomatis, dan cabang baru.
7. **Rebirth:** Reset progres run untuk memperoleh *multiplier* komisi permanen dan gelar **Juragan Loket** bertingkat.

---

## 4. Sistem Wajib v1
1. **Ekonomi Terkalibrasi:** *Upgrade* pertama <30 detik; *milestone* awal tiap 15–60 detik; kurva biaya naik lebih cepat dari *income* dasar tanpa *soft-lock*.
2. **DataStore Aman:** *Session locking*, *auto-save* berkala, *save* saat `PlayerRemoving` dan `BindToClose`, serta validasi 100% di Server.
3. **Karyawan NPC Otomatis:** Bisa dibeli lewat mata uang game (*upgrade* F2P, bukan *paywall*). Menempatkan hasil kerja di baki kas (`CashTray`) yang dipanen pemain (atau otomatis via *Game Pass Auto-Collect*).
4. **Pelanggan VIP Langka:** Muncul berkala/langka dengan komisi & tip besar serta elemen sosial/kompetitif ringan.
5. **HUD DOM-Style Responsif:** Saldo Rupiah, Reputasi, indikator stok kembalian/status alat, serta tombol Shop, Rebirth, Quest Harian, Tukar Uang (indikator arah/status), dan Settings/Audio.
6. **Quest Harian & Daily Reward Streak:** Misi operasional (jumlah transaksi, multi-tagihan, tukar uang, perbaikan alat, dll.) + bonus login beruntun.
7. **Audio & Musik Latar:** SFX klik komputer, ketikan tombol/numpad, printer *dot matrix* mencetak, koin/laci kasir, notifikasi senang/kesal, plus musik latar opsional (*mute toggle*).
8. **Growth Hooks:** Sistem *event* musiman berbasis config (Ramadan, Lebaran, 17an, Natal), kode *redeem*, *badge*, dan *analytics hook*.

---

## 5. Kriteria Lulus Playtest v1
- Pemain baru paham tujuan **<10 detik** dan menerima *reward* transaksi pertama **<60 detik**.
- *Upgrade* pertama dapat dibeli dalam **<30 detik** permainan aktif.
- Sesi bermain **10 menit** tanpa satupun *error* di Output; FPS stabil di server **6 pemain**.
- *Rebirth* pertama tercapai dalam 1 sesi bermain wajar (~18–25 menit aktif), dan *run* kedua terasa jauh lebih cepat.
- Visual arena/loket/UI terlihat terkurasi: pencahayaan hangat khas Indonesia, papan nama Bahasa Indonesia terbaca, bukan *baseplate* abu-abu kosong.
- Menu *Shop* rapi; *prompt* pembelian Robux hanya muncul pada momen relevan.

---

## 6. Batasan Proyek & Aturan Merek
- **Bahasa Game:** Bahasa Indonesia santai dengan istilah PPOB autentik.
- **Tanpa Merek Dagang Asli:** Jangan menyertakan merek/logo printer, minimarket, operator seluler, bank swasta, atau e-wallet asli. Gunakan penamaan generik/parodi yang aman.
- **Persetujuan Pemilik:** Jangan *publish* ke Roblox dan jangan mengubah harga *Game Pass* / *Developer Product* tanpa persetujuan eksplisit dari Arya.
