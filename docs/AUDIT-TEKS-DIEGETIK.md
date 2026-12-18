# Audit Pembersihan Bahasa Developer dan UI Diegetik (`AUDIT-TEKS-DIEGETIK.md`)

Dokumen ini menggabungkan catatan audit teks dari seluruh 7 jalur pengerjaan (`ppob`, `laptop`, `tangan`, `cerita`, `visual`, `malam`, `studio`) pada 92 modul `src/`.

Prinsip uji yang dipakai untuk setiap kalimat di layar pemain: **"Apakah kasir loket asli di dunia nyata akan melihat atau mendengar tulisan ini?"**

Ringkasan hasil audit lintas 92 modul `src/`:
- **0** persentase peluang RNG (`%`) pada antarmuka, toast, maupun popup 3D pemain.
- **0** istilah mekanik atau developer (`auto-copy`, `salin otomatis`, `studs`, `dtk`, `(-1 Reputasi)`, `(Rp0 rugi)`, `Komisi x3`, `MODE DRAFT (ID=0)`, `NPC`, `bank fiktif`, `Tips:`, `klik Tolak Penipu`, `Rebirth`, `Customerpedia`, `Streak`).
- **Indikator level perangkat tetap ditampilkan** (`NusaPC • Level 1..5`, `NusaPrint LX • Level 1..5`, dan `Level X/Y` di Toko Perlengkapan) sesuai arahan user agar pemain tetap tahu tingkat peralatan yang dipakai dan dibeli.
- **0** karakter tanda pisah panjang (em-dash) pada seluruh string UI baru dan revisi.
- Seluruh konfigurasi bersama (`MonetizationConfig.luau`) tetap utuh 100% (`2.084 B`, `10/10` item `id == 0`).

---

## 1. Jalur Server PPOB, Transaksi, Ekonomi, dan Pelanggan (`ppob`)

Cakupan: `PPOBConfig.luau`, `Types.luau`, `DataTemplate.luau`, `CustomerService.luau`, `EconomyService.luau`, `TransactionService.luau`, dan deskripsi pendingin/kursi `UpgradesConfig.luau`.

| File | Teks Lama | Dihapus / Diganti Menjadi | Alasan |
| --- | --- | --- | --- |
| `PPOBConfig.luau` | `"PC Rakitan Lama (HDD)"` s.d. `"Workstation NVMe Ultra"` dan `"Boot instan NVMe..."` | `"PC Level 1 - Komputer Rakitan"` s.d. `"PC Level 5 - Komputer Kasir Utama"` dan `"Menyiapkan layar kerja..."` / `"Siap digunakan..."` | Mempertahankan label `PC Level 1..5` sesuai arahan user tanpa membocorkan durasi booting detik atau jargon teknis. |
| `PPOBConfig.luau` | `"Eh sebentar, itu bukan nama saya! Salah ketik IDPEL tuh!"` | `"Eh sebentar, itu bukan nama saya! Nomornya salah ketik tuh!"` | Warga kampung sehari-hari menyebut "nomor", bukan singkatan sistem `IDPEL`. |
| `CustomerService.luau` | `"Loket %d (Kasir NPC Aktif)"` | `"Loket %d (Dilayani Kasir)"` | Menghapus istilah developer `NPC` dari label `ProximityPrompt` meja kasir. |
| `CustomerService.luau` | `"%s (em-dash) %s"` (label prompt pelanggan meja) | `"%s - %s"` | Menghapus tanda pisah panjang sesuai aturan gaya penulisan. |
| `CustomerService.luau` | `"Pelanggan VIP %s datang! Komisi x3 & tip besar menanti!"` dan `"★ Pelanggan VIP %s datang ke loketmu! Komisi x3 & tip x2.5 menanti!"` | `"Tamu langganan besar %s mampir ke loket! Layani yang sigap ya."` dan `"Tamu langganan besar %s datang ke loketmu! Layani dengan ramah ya."` | Menghapus bocoran pengali mekanik `Komisi x3` / `x2.5`, ikon tempelan, dan istilah game `VIP`. |
| `CustomerService.luau` | `"%s kesal kelamaan menunggu dan pergi! (-1 Reputasi)"` | `"%s kesal kelamaan mengantre dan memilih pulang!"` | Kasir dunia nyata melihat pelanggan pulang kesal, bukan angka stat `(-1 Reputasi)`. |
| `EconomyService.luau` | `"REBIRTH Lv.%d BERHASIL! Gelar baru: %s (Multiplier %.2fx Komisi Permanen)!"` | `"Buka cabang baru berhasil! Gelar barumu di kampung: %s."` | Menghapus jargon game `REBIRTH Lv.%d` dan `Multiplier %.2fx`. |
| `EconomyService.luau` | `"Terlalu jauh dari %s! Jalan mendekat ke petugasnya dulu (maks %d studs)."` | `"Terlalu jauh dari %s! Jalan mendekat ke petugasnya dulu ya."` | Menghapus satuan jarak engine Roblox `studs`. |
| `EconomyService.luau` | `"%s baru melayani penukaran setelah perluasan loket Lv.%d!"` | `"%s baru melayani penukaran uang setelah bangunan loketmu diperluas!"` | Menghapus notasi level mekanik `Lv.%d`. |
| `EconomyService.luau` | `"Petugas %s sedang menghitung uang, tunggu %d dtk ya!"` | `"Petugas %s masih menghitung uang, tunggu sebentar ya!"` | Menghapus hitung mundur cooldown teknis `%d dtk`. |
| `EconomyService.luau` | `"Sekat pecahan %s di laci penuh (maks %d lembar, upgrade Laci Kas untuk perbesar!)."` | `"Sekat pecahan %s di laci penuh (maksimal %d lembar, beli laci kas yang lebih besar di toko!)."` | Mengganti istilah `upgrade` dengan tindakan membeli laci kas di toko perlengkapan. |
| `EconomyService.luau` | `"%s sudah mencapai level maksimal!"` dan `"Berhasil upgrade %s ke %s!"` | `"%s sudah memakai perlengkapan terbaik!"` dan `"Perlengkapan diperbarui: %s Level %d (%s)!"` | Bahasa Indonesia alami sambil tetap menampilkan `Level %d` perangkat sesuai arahan user. |
| `EconomyService.luau` | `"Tunggu %d detik lagi untuk ketik nama baru, atau pilih nama preset instan!"` | `"Tunggu sebentar sebelum mengganti tulisan papan nama lagi, atau pilih nama siap pakai!"` | Menghapus timer cooldown dan istilah UI `preset`. |
| `EconomyService.luau` | `"Filter teks sedang sibuk... pilih nama preset ya!"` dan `"Nama loket tersebut disensor sistem... pilih preset!"` | `"Pengecekan nama sedang sibuk. Coba sebentar lagi atau pilih nama siap pakai ya!"` dan `"Nama loket tersebut belum bisa dipasang di papan. Yuk pakai nama lain yang sopan!"` | Menghapus istilah backend (`Filter teks`, `disensor sistem`, `preset`). |
| `EconomyService.luau` | `"Biaya admin %s diatur ke %s (%s, untung %s/tx)."` | `"Biaya admin %s dipasang %s (untung bersih %s per lembar)."` | Menghapus singkatan teknis `/tx` dan label kurva internal. |
| `TransactionService.luau` | `"Nyalakan PC dan login NusaBayar PPOB (isi captcha) dulu!"` | `"Nyalakan komputer dan masuk ke portal NusaBayar dulu ya."` | Menghapus instruksi mekanik `(isi captcha)`. |
| `TransactionService.luau` | `"IDPEL wajib diketik manual tanpa salin otomatis!"`, `"Format IDPEL tidak valid."`, `"IDPEL tidak cocok!..."` | `"Nomor pelanggan perlu diketik langsung sesuai berkas warga."`, `"Nomor pelanggan belum sesuai."`, `"Nomor pelanggan belum cocok! Periksa lagi catatannya."` | Menghapus aturan desain developer (`manual tanpa salin otomatis`) dan singkatan `IDPEL`. |
| `TransactionService.luau` | `"Router sedang gangguan (em-dash) proses PC jadi 2x lebih lambat!"` | `"Jaringan internet tersendat, komputer memproses lebih lambat!"` | Menghapus tanda pisah panjang dan angka pengali mekanik `2x`. |
| `TransactionService.luau` | `"Buka upgrade Standee QRIS dulu di Toko!"` | `"Pasang papan kode QRIS dulu lewat Toko Perlengkapan!"` | Mengganti istilah `Buka upgrade` menjadi pemasangan papan QRIS. |
| `TransactionService.luau` | `"Pembayaran QRIS diterima! 0 uang kembalian, langsung cetak struk!"` | `"Pembayaran QRIS masuk! Tinggal cetak struknya."` | Kalimat lebih luwes tanpa frasa kaku `0 uang kembalian`. |
| `TransactionService.luau` | `"%s kesal kembalian kurang %s! (%d Reputasi)"` | `"%s menggerutu karena kembaliannya kurang %s."` | Menghapus bocoran penalti `(%d Reputasi)`. |
| `TransactionService.luau` | `"Tunggu %d dtk lagi untuk Proses Ngebut!"` dan `"Proses Ngebut! +25% lebih cepat & bonus tip!"` | `"Tarik napas sebentar sebelum mempercepat proses lagi ya!"` dan `"Tangan kasir makin cekatan! Tagihan selesai lebih cepat."` | Menghapus timer `dtk`, persentase `+25%`, dan istilah `bonus tip`. |
| `TransactionService.luau` | `"Jeli banget! Modus penipu kasbon berhasil ditolak (+%d Reputasi)!"` | `"Jeli banget! Modus minta kasbon berhasil kamu tolak."` | Menghapus angka stat `(+%d Reputasi)`. |
| `TransactionService.luau` | `"%s nggak punya uang pas! Coba Permen Darurat (<=Rp2.000) atau Tunda & Tukar!"` dan `"Kekurangan kembalian (%s) terlalu besar untuk Permen Darurat (maks Rp2.000)! Klik 'Tunda & Tukar'!"` | `"%s tidak bawa uang pas! Bisa tawarkan permen kembalian kecil atau minta tunggu sebentar."` dan `"Selisih kembalian %s terlalu banyak kalau diganti permen! Minta pelanggan tunggu sebentar lalu tukar uang receh dulu."` | Menghapus operator pemrograman `<=` dan perintah klik nama tombol UI. |
| `TransactionService.luau` | `"%s bersedia menunggu %d detik! Buruan tukar uang..."` | `"%s bersedia menunggu sebentar! Segera tukar uang pecahan di Tukang Parkir, Minimarket, SPBU, atau Bank."` | Menghapus angka durasi freeze timer `%d detik`. |
| `TransactionService.luau` | `"Nyalakan printer dulu! Tekan tombol Power Printer (ON/OFF)."` | `"Printernya masih mati! Tekan saklar daya di badan printer dulu."` | Menunjuk langsung ke saklar fisik printer di meja. |
| `TransactionService.luau` | `"Aduh ketipu modus kasbon! Rugi %s & -2 Reputasi. Lain kali klik 'Tolak Penipu'!"` | `"Waduh, kena tipu orang minta kasbon! Kas berkurang %s, lain kali langsung tolak ya."` | Menghapus `-2 Reputasi` dan instruksi klik tombol UI. |
| `TransactionService.luau` | `"+%s (%s) \| +%d Reputasi"` (dengan rincian `"IDPEL Rp..."`) | `"Transaksi selesai! Masuk +%s (termasuk uang tip %s)."` / `"Transaksi selesai! Masuk +%s ke kas loket."` | Menghapus format log HUD stat dan label bonus `IDPEL`. |
| `TransactionService.luau` | `"Kode captcha kedaluwarsa..."` dan `"Kode verifikasi salah! Coba ketik ulang atau tekan Refresh."` | `"Kode keamanan sudah berganti, silakan ketik angka yang baru."` dan `"Angka keamanan belum tepat! Ketik ulang atau muat angka baru."` | Menghapus istilah teknis `captcha` dan `Refresh`. |
| `TransactionService.luau` | `"Pilih bank tujuan fiktif yang valid (BKH/BNU/BWS/BSM)."` | `"Pilih bank tujuan yang tersedia (BKH, BNU, BWS, atau BSM)."` | Menghapus kata `fiktif` yang memecah imersi dunia. |
| `TransactionService.luau` | `"Pelanggan batal & pergi karena biaya admin kemahalan (-1 Rep)!"` dan `"...mengeluh biaya admin agak mahal (Tip Rp0)."` | `"Pelanggan batal dan memilih pindah ke loket lain karena biaya admin terlalu mahal."` dan `"...mengeluh biaya admin di sini agak mahal."` | Menghapus bocoran penalti mekanik `(-1 Rep)` dan `(Tip Rp0)`. |
| `TransactionService.luau` | `"INQUIRY GAGAL: Nomor pelanggan tidak terdaftar! (Rp0 rugi)"` | `"Nomor pelanggan tidak terdaftar pada layanan tersebut. Periksa kembali angkanya."` | Menghapus keterangan aturan developer `(Rp0 rugi)`. |
| `TransactionService.luau` | `"SALAH IDPEL! Saldo deposit %s hangus membayar tagihan %s! Klik RESET & cek Nama Pelanggan sebelum BAYAR."` | `"Salah nomor tujuan! Saldo deposit %s terpotong untuk tagihan atas nama %s. Pastikan nama di layar cocok sebelum membayar."` | Bahasa sistem portal pembayaran nyata tanpa teriakan sistem dan perintah tombol. |
| `TransactionService.luau` | `"ATM GANGGUAN %s (%d dtk)! Uangmu aman (em-dash) silakan setor..."` | `"Mesin ATM sedang gangguan (%s). Uangmu aman, silakan setor lewat Teller di dalam bank."` | Menghapus timer cooldown `(%d dtk)` dan tanda pisah panjang. |
| `TransactionService.luau` | `"Antre %d nasabah di Teller Bank Kampung (~%d dtk)..."` dan `"Setor tunai Teller berhasil! Saldo deposit +%s (0 admin)."` | `"Menunggu antrean %d warga di depan meja Teller Bank Kampung..."` dan `"Setor tunai di Teller berhasil! Saldo deposit bertambah %s tanpa potongan."` | Menghapus estimasi timer `(~%d dtk)` dan singkatan `(0 admin)`. |
| `TransactionService.luau` | `"Loket DITUTUP sementara. Antrean berhenti & pelanggan pulang tertib tanpa penalti."` | `"Loket ditutup sementara. Warga yang mengantre pamit pulang dengan tertib."` | Menghapus istilah mekanik `tanpa penalti`. |
| `UpgradesConfig.luau` | Deskripsi `ac_level` dan `seating_level` berisi `"bonus uang tip +5%"`, `"Kesabaran awet 25% & tip +25%"`, `"lebih sabar 40%"`, `"awet 55%!"` | Diganti deskripsi diegetik suasana nyaman (`"Angin sepoi membuat pelanggan lebih betah menunggu."`, `"Ruangan terasa adem, warga jauh lebih sabar mengantre."`, `"Pasang 8 sofa tunggu empuk agar warga betah menunggu giliran."`) | Menyelaraskan teks konfigurasi dengan revisi Kesabaran Adaptif tanpa membocorkan persentase ke pemain. |

---

## 2. Jalur Layar Komputer `NusaOS 11` dan Browser `NusaBayar` (`laptop`)

Cakupan: `PPOBAppUI.luau`, `CounterPCModal.luau`, `NusaDesktopArt.luau`.

### A. Penghapusan Elemen Non-Diegetik dari Layar Komputer

| Layar / Komponen | Elemen / Teks Lama | Tindakan Baru | Alasan |
| --- | --- | --- | --- |
| `PPOBAppUI` / Portal Utama (`CatatanPelanggan`) | Sidebar kiri otomatis `MEJA KASIR #01`, `IDPEL (MANUAL)`, `Nominal: Rp...`, `Mode Siaga`, `Belum Ada Pelanggan`, `SwitchOrderSourceBtn` | **Dihapus total** dari layar PC; portal web `NusaBayar` diperlebar penuh `1110 x 466 px` | Komputer kasir nyata tidak pernah tahu otomatis siapa warga di depan loket atau berapa tagihannya sebelum dicek. Pelanggan tatap muka kini menyerahkan berkas 3D di meja (`BerkasMeja.luau`). |
| `PPOBAppUI` / Portal Utama (`LayarHPLirikan`) | Digabung ke sidebar meja (`Ketik manual, BAYAR, cetak & foto`) | Dipisah menjadi kartu lirikan bodi ponsel `WargaChat` di pojok kiri bawah (`LayarHPLirikan`) yang **hanya muncul saat ada order ponsel aktif** | Meniru gerakan kasir melirik layar HP operasional di samping monitor tanpa mencampur urusan pelanggan meja dan tetap tanpa salin otomatis. |
| `PPOBAppUI` / Desktop (`KartuAntreanDesktop`) | Kartu mengambang `PELANGGAN MEJA #01` / `Buka NusaBayar untuk melayani` + bocoran nominal tagihan | **Dihapus total** dari Desktop `NusaOS 11` | Wallpaper OS nyata tidak memunculkan nama dan tagihan warga yang berdiri di depan meja. |
| `PPOBAppUI` / Desktop & Start Menu (`OpenPanduanDesktopBtn`, `StartApp_Panduan`, `PanePanduanLoket`) | Ikon desktop `Panduan Loket`, pintasan Start `Panduan Kasir Loket`, dan jendela 4 kartu tutorial (`1. Alur Transaksi Kasir`, `(Rp0 rugi)`, `100% aman dari maling`) | **Dihapus total** dari PC (tersisa 5 ikon aplikasi operasional murni) | Panduan kerja dipindahkan 100% ke objek fisik buku catatan Paman Hendra di atas meja (`BukuPanduanLoket` / `BukuManualUI`). |

### B. Perubahan String Layar Monitor (`CounterPCModal`, `NusaDesktopArt`, `PPOBAppUI`)

| File / Komponen | Teks Lama | Dihapus / Diganti Menjadi | Alasan |
| --- | --- | --- | --- |
| `CounterPCModal.luau` (`OffStatus`, `OffSubStatus`) | `MONITOR LOKET MATI` dan `Duduk di meja kasir dan tekan tombol Power untuk menyalakan NusaOS 11` | `Tidak Ada Sinyal` dan `Komputer dalam keadaan mati` | Pesan OSD monitor sungguhan tanpa instruksi tutorial cara duduk. |
| `CounterPCModal.luau` (`Status` lockscreen) | `PC Macet (em-dash) Butuh Perbaikan`, `NusaBayar PPOB (em-dash) Siap Melayani`, `NusaOS 11 Desktop (em-dash) Siaga`, `NusaOS 11 (em-dash) Sedang Booting...` | `Komputer Tidak Merespons`, `NusaBayar PPOB Aktif`, `NusaOS 11 Terkunci`, `Memulai NusaOS 11...` | Menghapus tanda pisah panjang dan istilah developer `Siaga` / `Butuh Perbaikan`. |
| `NusaDesktopArt.luau` (`DesktopWatermarkCaption`) | `NusaOS 11 • Edisi Loket` | `NusaOS 11` | Watermark OS lebih ringkas tanpa label edisi game. |
| `PPOBAppUI.luau` (Layar Mati) | `Mode Hemat Daya • Meja Kasir`, `Komputer Kasir Sedang Mati`, `Tekan tombol Power di dagu monitor...`, `Nyalakan Laptop` | `Tidak Ada Sinyal Input`, `Komputer Mati`, `Tekan tombol daya untuk menyalakan perangkat`, `Nyalakan Komputer` | Konsisten dengan komputer meja loket tanpa petunjuk antarmuka 3D/2D. |
| `PPOBAppUI.luau` (`SpekBIOS`, `InfoUpgradeFoot`) | `PC Lv.1 (em-dash) Rakitan Lama (HDD) • Boot 3.2 dtk` s.d. `PC Lv.5... Boot 0.6 dtk` + `Tips: Upgrade PC di Toko untuk mempercepat booting harian...` | `NusaPC • Level 1 (Rakitan HDD)` s.d. `NusaPC • Level 5 (Workstation NVMe)` + `Hak Cipta Sistem Nusantara` | Mempertahankan indikator `NusaPC • Level 1..5` sesuai arahan user sambil menghapus durasi detik booting dan tips belanja toko in-game. |
| `PPOBAppUI.luau` (Desktop & Taskbar) | `Loket istirahat (em-dash) antrean warga dijeda`, `PC Kasir Lv.1 (em-dash) Normal`, `Router Wi-Fi (em-dash) Online`, `Printer (em-dash) OFF`, `Meja #%02d • PC Lv.%d`, `Matikan Laptop` | `Papan depan: Istirahat sementara`, `NusaPC • Level 1: Normal`, `Jaringan Wi-Fi: Terhubung`, `Printer: Mati`, `NusaPC • Level %d • NusaOS 11`, `Matikan Komputer` | Menghapus istilah `antrean warga dijeda`, nomor slot `Meja #01`, dan tanda pisah panjang sambil menjaga indikator `NusaPC • Level X`. |
| `PPOBAppUI.luau` (Utilitas Printer) | `Printer Dot-Matrix (em-dash) OFF (Mati)`, `Catatan : Printer wajib ON sebelum mencetak struk warga atau rekap harian.` | `Printer Pita NusaPrint LX: Mati`, `Perangkat : NusaPrint LX • Level %d`, `Sambungan : Kabel USB Meja Kasir Terhubung` | Bahasa driver printer nyata sambil tetap menampilkan `Level %d`. |
| `PPOBAppUI.luau` (Halaman Login Web) | `Sesi login aktif 1 hari`, `IDPEL wajib ketik manual`, `Ketik 4 angka pixel di atas`, `Ngantuk: Captcha 5 digit tampak kabur`, `Ketik lewat keyboard atau numpad kanan` | `Layanan tagihan resmi terpadu`, `Bukti bayar tercetak seketika`, `Masukkan kode keamanan di atas lalu klik Masuk`, `Verifikasi tambahan aktif, ketik kode di atas`, `Jaga kerahasiaan kode akses akun loket Anda` | Portal web perusahaan PPOB asli tidak menyebut `angka pixel`, status `Ngantuk`, atau petunjuk keyboard/numpad. |
| `PPOBAppUI.luau` (Papan Angka & Input Transaksi) | `Numpad • Captcha` / `Numpad • IDPEL`, `Ketik IDPEL...`, `Siap menerima input IDPEL manual`, `Tips Loket Asli: Ketik manual angka IDPEL dari nota kiri` | `Papan Angka`, `Nomor Pelanggan / Rekening`, `Belum ada data tagihan aktif`, `Pilih layanan pembayaran pada menu di atas. Pastikan nomor tujuan sudah sesuai sebelum menekan OK.` | Menghapus jargon `Numpad`, `IDPEL manual`, `Tips Loket Asli`, dan rujukan `nota kiri`. |
| `PPOBAppUI.luau` (Status Inquiry & Error) | `CEK NAMA PELANGGAN SEBELUM KLIK BAYAR`, `STATUS: SUKSES (em-dash) Lanjut Kembalian`, `Nomor pelanggan tidak terdaftar (Rp0 terpotong)`, `SALAH IDPEL: Deposit terpotong membayar tagihan orang lain` | `Data Tagihan Pelanggan Ditemukan`, `PEMBAYARAN BERHASIL: Bukti transaksi siap dicetak`, `Nomor pelanggan tidak terdaftar pada pusat data.`, `Pembayaran tercatat pada nomor tujuan tersebut.` | Pengingat cek nama dipindahkan ke Post-it fisik Paman Hendra di bezel monitor; portal hanya menampilkan status transaksi wajar. |
| `PPOBAppUI.luau` (Konfirmasi Bayar, Transfer, Gangguan) | `Konfirmasi (em-dash) Lakukan Pembayaran?` + `(Non-Refundable)`, `Transfer Bank (em-dash) Tujuan & Nominal`, `Klik Perbaiki PC Macet...` | `Konfirmasi Pembayaran Tagihan` + `Transaksi yang telah diproses tidak dapat dibatalkan.`, `Formulir Pengiriman Uang Antarbank`, `Sistem Tidak Merespons` + `Pulihkan Sistem` | Bahasa aplikasi web dan pemulihan sistem nyata. |
| `PPOBAppUI.luau` (Tab Tarif Admin & Laporan) | `Murah (0% protes)` / `Wajar (0% protes)` / `Agak Mahal (~25%)` / `Kemahalan (~55%)`, `Rugi Salah Ketik/Uang`, `Salah IDPEL: 0x` | `Tarif Hemat` / `Tarif Standar` / `Tarif Tinggi` / `Batas Atas`, `Selisih & Koreksi Kas`, `Koreksi Nomor: 0 transaksi` | Menghapus 100% bocoran persentase peluang RNG protes pelanggan dan istilah kesalahan pemain. |

---

## 3. Jalur Perangkat Meja Kasir 3D (`tangan`)

Cakupan: `CashierView.luau`, `TanganKasir.luau`, `MejaPC.luau`, `BerkasMeja.luau`, `LaciTunai.luau`, `PaymentModal.luau`, `PrinterLoket.luau`, `ReceiptModal.luau`, `PrinterFXController.luau`.

| File | Teks Lama | Dihapus / Diganti Menjadi | Alasan |
| --- | --- | --- | --- |
| `MejaPC.luau` | `"ON"` / `"BOOT"` / `"DAYA"` (tombol Power dagu monitor) | `"HIDUP"` / `"NYALA"` / `"MATI"` | Bahasa perangkat sehari-hari kasir Indonesia tanpa jargon `"BOOT"`. |
| `MejaPC.luau` | *(belum ada catatan fisik di bingkai monitor)* | Ditambahkan Post-it kuning fisik di dagu kiri monitor: `"Cocokin NAMA dulu baru Bayar! -Hendra"` | Menggantikan banner instruksi developer di layar web dengan pengingat dunia nyata tulisan tangan Paman Hendra. |
| `CashierView.luau` | `"Printer ON"` / `"Printer OFF"` pada `DeskSwitchBtn`; `"Layani  •  <Nama>"` | `"Ke Printer"` / `"Ke Layar PC"`; `"Layani <Nama>"` | Menyebut tujuan arah pandang meja, bukan bocoran state boolean perangkat. |
| `LaciTunai.luau` | `"Saran\nLv. 2"`, `"QRIS\nTerkunci"`, `"QRIS  +"`, `"Ambil\n+1"`, `"Taruh\n-1"`, `"Permen\n<=2rb"` | `"Hitung\nSendiri"` / `"Bantu\nHitung"`, `"Belum Ada\nQRIS"` / `"QRIS"`, `"Ambil\nUang"` / `"Taruh\nBalik"`, `"Permen\nKembalian"` | Menghapus istilah level upgrade (`Lv. 2`), status terkunci, notasi counter `+1/-1`, dan rumus batas `<=2rb` dari laci fisik. |
| `PaymentModal.luau` | `"Buka Pembayaran QRIS di Toko dulu, ya."`, `"Ketuk pecahan untuk mengembalikan selembar."` | `"Loket belum memasang papan kode QRIS."`, `"Mode taruh balik uang ke sekat laci."` / `"Mode ambil uang dari sekat laci."` | Menghilangkan rujukan menu `"Toko"` dan instruksi tutorial mekanis. |
| `PrinterLoket.luau` | `"PRINTER OFF"`, `"DOT 09 • ON"`, `"DAYA: OFF/ON"`, `"Status : TERVERIFIKASI"`, `"PESANAN WARGACHAT • LUNAS"` | `"MESIN MATI"`, `"MESIN HIDUP"`, `"SAKLAR: MATI/HIDUP"`, `"Catatan : Sesuai Kas"`, `"BUKTI BAYAR PESANAN CHAT"` | Layar LCD kecil mesin cetak dan lembaran arsip memakai bahasa Indonesia yang wajar. |
| `ReceiptModal.luau` | `"Nyalakan printer dulu! Tekan saklar Daya di kiri printer."`, `"Belum ada pesanan WargaChat yang siap dicetak."` | `"Mesin cetak masih mati. Hidupkan saklar di kiri printer dulu."`, `"Belum ada struk pesanan chat yang perlu dicetak."` | Bahasa pengingat kasir yang lebih natural. |
| `PrinterFXController.luau` | `"★ STRUK EMAS BARU! (+1% Komisi)"` | `"★ KERTAS EMAS LANGKA!"` | Membersihkan persentase bonus mekanik (`+1% Komisi`) dari popup 3D printer (temuan audit silang 92 modul). |

---

## 4. Jalur Cerita Utama, Pembuka, Event, dan HP WargaChat (`cerita`)

Cakupan: `StoryConfig.luau`, `StoryService.luau`, `StoryController.luau`, `StoryUI.luau`, `OpeningService.luau`, `PhoneOrderConfig.luau`, `PhoneOrderService.luau`, `EventService.luau`, ditambah modul baru `ManualBookConfig.luau`, `BukuManualUI.luau`, `PanduanDuniaController.luau`.

| File | Teks Lama | Dihapus / Diganti Menjadi | Alasan |
| --- | --- | --- | --- |
| `StoryConfig.luau` | `"Tips: Cek menu Misi bila hadiah Struk Pertama sudah bisa diklaim."` dan `"Tips: Jika modal cukup, upgrade Spanduk di Toko juga membuka hadiah Misi Warga."` | `"Buku catatan lama Paman Hendra dan cangkir kopi Bu Tini kini tersimpan di meja loketmu."` dan `"Kabar loketmu sudah menyebar sampai pasar dan dermaga timur sungai."` | Menghapus awalan `"Tips:"` dan rujukan meta menu game. |
| `StoryConfig.luau` & `StoryService.luau` | `"...langsung klik Tolak Penipu!"` dan `"Jaga loketmu (pastikan BUKA) & klik 'Tolak Penipu' saat Bang Modusan / Mas Sliwer / Bang Gertak datang"` | `"...langsung tolak tegas di meja kasir!"` dan `"Jaga loketmu dalam keadaan BUKA dan tolak tegas ... saat dia datang"` | Tokoh dunia nyata tidak menyebut perintah klik tombol UI. |
| `StoryConfig.luau` | Ucapan lisan warga menyebut `"masuk Bab 2!"`, `"memulai Bab 3!"`, `"di Bab 4 nanti!"` | `"kapan pun kamu sempat menengok berkas itu!"`, `"untuk melihat potongan kertas itu!"`, `"saat terpal ruko itu dibuka pekan depan!"` | Menjaga dialog lisan warga tetap in-character (judul struktur `Akhir Musim 1 - Bersambung ke Bab 4` tetap di header `Catatan Cerita` dan banner akhir musim). |
| `StoryController.luau` | Badge kanan pill pelacak `"Log"` | Dihapus (`""`) | Menghapus singkatan teknis bahasa Inggris `"Log"` dari HUD. |
| `StoryUI.luau` | `"Terkunci (em-dash) selesaikan misi sebelumnya dulu."` dan `"SIAP DIAMBIL (em-dash) DATANGI ..."` | `"Terkunci: selesaikan misi sebelumnya dulu."` dan `"SIAP DIAMBIL • DATANGI ..."` | Menghapus tanda pisah panjang. |
| `OpeningService.luau` | `"Transaksi pertama beres! Bu Sari bakal cerita ke tetangga."` dan `"Buka loket dulu lewat menu Kelola, ya."` | `"Struk listrik Bu Sari beres! Beliau pamit sambil senyum mau cerita ke tetangga."` dan `"Balik papan tanda loket ke BUKA dulu sebelum menyapa warga, ya."` | Menghapus istilah kaku dan rujukan `"menu Kelola"`, diganti tindakan fisik membalik papan loket. |
| `PhoneOrderConfig.luau` & `PhoneOrderService.luau` | `"HADIAH EVENT KAMPUNG!"`, `"Klaim HP Operasional Loket gratis selama event berlangsung!"`, `"(pastikan printer ON)"` | `"TITIPAN PENGURUS WARGA"`, `"Ambil HP Meja Loket (WargaChat) titipan warga selagi kampung sedang ramai!"`, `"Nyalakan saklar printer lalu cetak kertas struknya dulu..."` | Menghapus jargon liveops `"HADIAH EVENT"` / `"Klaim gratis"` dan istilah Inggris `"printer ON"`. |
| `EventService.luau` | `"Event Musiman '%s' selesai..."`, `"Event Kampung: %s (em-dash) %s"`, `"Event %s aktif (em-dash) Klaim HP WargaChat gratis!"` | `"Keramaian %s mulai reda. Suasana jalan kampung kembali seperti biasa."`, `"Kabar Kampung - %s: %s"`, `"Kampung sedang ramai (%s): ambil HP Loket WargaChat!"` | Menghapus jargon `"Event Musiman"` dan seluruh tanda pisah panjang. |

---

## 5. Jalur HUD dan Modal 2D (`visual`)

Cakupan: `HUDController.luau`, `PhoneChatUI.luau`, `DepositBankModal.luau`, `ShopModal.luau`, `QuestModal.luau`, `ExchangeModal.luau`, `RebirthModal.luau`, `LoketNameModal.luau`, `SapaWarga.luau`.

| File | Teks Lama | Dihapus / Diganti Menjadi | Alasan |
| --- | --- | --- | --- |
| `HUDController.luau` | `"Rebirth Lv.%d"`, `"Ngantuk (em-dash) Tidur"`, `"Komisi 2x"`, `"Warga %d • x%.2f"`, `"Reputasi %d • x%.2f"`, `"Ketik ID pelanggan, lalu proses."` | `"Buka Cabang (%dx)"`, `"Ngantuk, Tidur"` / `"Mata Berat, Istirahat Dulu"`, `"Ramai Pelanggan"`, `"Nama Baik %d"`, `"Cek berkas warga di meja lalu proses."` + filter `cleanHudCopy` | Menghapus istilah `Rebirth`, multiplier `x1.75`, `Komisi 2x`, serta menyaring sisa `%` / `(-1 Reputasi)` / em-dash sebelum tampil di HUD. |
| `PhoneChatUI.luau` | `"KETIK DI PC"`, `"KETIK MANUAL"`, `"Ketik manual IDPEL di PC NusaBayar (tanpa salin otomatis)"`, `"HP Hadiah Event!"` / `"Ketuk untuk klaim"` | `"DIPROSES"`, `"BELUM DIBAYAR"`, `"Bayarkan nomor tagihan warga ini lewat komputer loket."`, `"HP Titipan Pak RT"` / `"Ambil di meja"` | Menghapus penjelasan desain game `(tanpa salin otomatis)` dan jargon `Hadiah Event`. |
| `DepositBankModal.luau` | `"Cepat (~2 dtk) • Risiko gangguan jaringan/kaset E-91 (~35%)"`, `"Pasti berhasil 100% (1:1 gratis admin) • Antrean (~4-12 dtk)"`, `"50% Kas"`, `"ATM GANGGUAN E-91 (em-dash) Sisa %d dtk (Rp0 hilang)"`, `"Ingat: kesabaran pelanggan di loket tetap berjalan!"` | `"Mesin setor tunai buka terus. Rapikan lembaran uang sebelum dimasukkan."`, `"Setoran mitra loket bebas potongan biaya. Mengikuti antrean nasabah di ruangan."`, `"Separuh Kas"`, `"MESIN ATM SEDANG GANGGUAN (E-91)"`, `"Nomor Antrean: masih ada %d nasabah di depanmu"` | Menghapus bocoran peluang RNG `~35%`, jaminan `100%`, timer detik, emoji, dan peringatan mekanik kesabaran. |
| `ShopModal.luau` | Tab `"Fasilitas"`, `"Karyawan"`, `"Sultan (Draft)"`; badge `"Lv.%d/%d"`; deskripsi `"+20% pelanggan"`, `"proses 3.2 dtk"`, `"Kasir R15 otomatis"`, `"MODE DRAFT (ID=0)"`, `"GAME PASS"`, `"Harga Draft: R$ %d"` | Tab `"Ruang Loket"`, `"Pegawai"`, `"Paket Juragan"`; badge `"Level %d/%d"` (tetap tampil sesuai arahan user); `DIEGETIC_TIER_DESCRIPTIONS` bebas `%`/`dtk`; `"UJI COBA GRATIS"`, `"LANGGANAN MITRA"`, `"PAKET USAHA"`, `"Rencana R$ %d"` | Menghapus label internal Roblox dan rumus stat sambil mempertahankan indikator `Level X/Y` perangkat dan menjaga `MonetizationConfig.luau` utuh. |
| `QuestModal.luau` | Tab `"Misi"`, `"Hadiah 7 Hari"`, `"Koleksi struk"`, `"Kode Promo"`; `"Reset Harian • UTC"`, `"STREAK HADIAH 7 HARI"`, `"Boost 2x"`, `"+10 Reputasi"`, `"Struk Emas: %d/%d (+%d%%)"`, `"Memeriksa kode di server..."` | Tab `"Titipan Tugas"`, `"Absen 7 Hari"`, `"Buku Warga"`, `"Kupon Kampung"`; `"Berganti setiap pagi"`, `"ABSEN BUKA LOKET 7 HARI"`, `"Loket Ramai"`, `"+10 Nama Baik"`, `"Struk Emas: %d / %d Warga"`, `"Mencocokkan kupon di buku catatan..."` | Membumikan istilah retensi game ke buku harian penjaga loket tanpa menyebut `server`, `UTC`, `Streak`, atau persentase bonus. |
| `ExchangeModal.luau` | `"Biaya Admin: GRATIS (Rp0) • Jeda: %d dtk"`, `"butuh Perluasan Bangunan Lv.%d"`, `"server akan memecah otomatis"`, `"TERKUNCI (BUTUH EKSPANSI)"` | `"Potongan Jasa: Tanpa Potongan"`, `"baru melayani penukaran besar setelah ruko loketmu diperluas"`, `"penukaran akan memakai uang tunai di tanganmu"`, `"PERLUAS RUKO DULU"` | Menghapus timer cooldown, `Lv.%d`, dan kata `server`. |
| `RebirthModal.luau` | `"NAIK LEVEL USAHA (REBIRTH)"`, `"Lv.%d"`, `"Komisi x%.2f (+%d%% Struk Emas)"`, `"%s / %s (%d%%)"`, `"YANG DI-RESET"`, `"REBIRTH SEKARANG"` | `"BUKA CABANG BARU"`, `"Usaha Awal"` / `"Cabang ke-%d"`, `"Hasil Usaha x%.2f (Struk Emas Aktif)"`, `"%s dari %s"`, `"DITINGGAL DI LOKET LAMA"` / `"TETAP DIBAWA KE CABANG BARU"` | Mengubah layar prestige ke narasi pembukaan cabang usaha. |
| `LoketNameModal.luau` & `SapaWarga.luau` | `"tampil di papan 3D depan kavling"`, `"Belum ada balasan server"`, `"Menunggu…"` | `"langsung dipasang pada spanduk depan loketmu"`, `"Pemasangan spanduk tertunda, silakan tekan simpan sekali lagi."`, `"Mari..."` | Menghapus istilah developer `papan 3D` dan `server`. |

---

## 6. Jalur Sistem Malam, Rolling Door, Kasur, dan ATM (`malam`)

Cakupan: `NightConfig.luau`, `NightSecurityService.luau`, `NightSecurityController.luau`, `WorldCycleService.luau`.

| File | Teks Lama | Dihapus / Diganti Menjadi | Alasan |
| --- | --- | --- | --- |
| `NightConfig.luau` | `"Kamu ngantuk karena belum tidur! Gerak lambat & captcha makin kabur"` dan `"Ngantuk (em-dash) Tidur dulu!"` | `"Matamu berat karena belum tidur semalaman. Badan terasa lesu dan pandangan mulai kabur."` dan `"Ngantuk - Istirahat dulu"` | Mengganti penjelasan stat mekanik dan emoji dengan keluhan fisik alami orang begadang. |
| `NightConfig.luau` & `NightSecurityController.luau` | Popup peringatan pintu terbuka (`"Rolling Door Masih Terbuka!"`, `"peluang 45% kehilangan 15%-25% kas/laci"`, `"0% kemalingan"`, tombol `"Tutup Pintu Dulu"` / `"Tetap Tidur (45% Maling)"`) | **Dihapus total**, diganti dialog konfirmasi 100% netral anti-salah-pencet (`"Istirahat Malam"` / `"Mau tidur sampai besok pagi?"`, tombol `"Tetap Bangun"` dan `"Tidur Sekarang"`, identik baik pintu terbuka maupun tertutup) | Arahan langsung user: tidak boleh membocorkan/mengingatkan rolling door sebelum tidur dan tidak boleh menampilkan `%` RNG. |
| `NightConfig.luau` & `NightSecurityController.luau` | `"Untung semalam aman, tapi lain kali tutup rolling door sebelum tidur ya!"` | Panel dialog bawah `MorningReliefDialog` ucapan lega karakter sendiri (4 variasi acak `OpenDoorLuckyLines`, contoh: `"Huff... baru sadar semalam rolling door lupa ditutup! Alhamdulillah uang di laci masih aman semua, besok jangan sampai lupa lagi."` + tombol `"Syukurlah..."`) | Konsekuensi lupa tutup rolling door yang aman dialami secara alami saat bangun pagi. |
| `NightConfig.luau` & `NightSecurityController.luau` | `"Tidur nyenyak! Rolling door terkunci aman, tenaga pulih 100%."`, `"Stamina pulih 100%!"`, `"Rolling door masih terbuka..."` di layar fade tidur, `"100% aman dari maling"` | `"Tidur semalam nyenyak. Pintu loket aman terkunci dan badan sudah segar lagi."`, `"Badan sudah segar. Siap menyalakan komputer dan buka loket."`, `"Malam mulai larut di Kampung Harapan..."`, `"Pastikan semua rolling door tertutup rapat sebelum istirahat malam."` | Menghapus bocoran pintu terbuka di layar fade, stat `Stamina 100%`, dan klaim persentase `100% aman`. |
| `NightSecurityService.luau` & `NightSecurityController.luau` | `"PERBAIKAN OTOMATIS: %d DTK • UANG AMAN"`, `"Rolling door ditutup! Pelanggan tidak masuk..."`, `"(-Rp...)"` | `"UANG AMAN • KE TELLER"`, `"Rolling door sudah ditutup dan digembok rapat."`, `"Uang berkurang %s."` | Layar ATM asli tidak menampilkan cooldown detik game; menghapus bocoran aturan spawn NPC. |
| `WorldCycleService.luau` | `"Senin: Token Listrik rame! (+20% Komisi)"` s.d. Minggu (`+15%`, `+20%`, `+25% Komisi`) | Kabar kampung harian alami (contoh: `"Senin: Banyak rumah kehabisan token listrik pagi ini"`) | Menghapus seluruh bocoran persentase bonus komisi dari ticker harian. |

---

## 7. Jalur Integrasi Inti (`studio`)

Cakupan: `RemotesContract.luau`, `init.server.luau`, `init.client.luau`, `InteractionController.luau`.

| File & Lokasi | Teks | Status Audit | Alasan |
| --- | --- | --- | --- |
| `init.server.luau:186` | `"Selamat datang lagi! Loketmu siap dibuka."` | Dipertahankan | Sapaan wajar dunia loket tanpa `%`, tanpa jargon developer, tanpa em-dash. |
| `InteractionController.luau:135, 179` | `"▼ LOKET KAMU"` / `"▼ <NAMA LOKET> • <GANG> (<N>m)"` | Dipertahankan | Penanda arah fisik menuju ruko sendiri saat berada jauh di kampung (`>= 34` stud). |
