# Tycoon Loket PPOB · Polesan kasir dan kampung

**18 Desember 2026 · Roblox Studio · Plot 1 · Pengujian solo**

Cara tercepat menilai hasilnya adalah menonton [transaksi desktop selama 30 detik](bukti-poles/kasir-desktop.mp4), lalu [transaksi dengan sentuhan di simulator HP selama 25 detik](bukti-poles/kasir-hp.mp4). Di kedua sesi, pemain masih berdiri saat tombol **Layani** muncul. Setelah duduk, pemain memeriksa pesanan di monitor, menghitung kembalian dari laci dan menyerahkan struk yang keluar dari printer. Pemain tetap duduk saat pelanggan pergi.

**Berkas untuk dimainkan** adalah [Loket-PPOB-Poles-20261218.rbxl](../Loket-PPOB-Poles-20261218.rbxl). Buka berkas ini di Roblox Studio dan tekan Play. Peta, lapak yang diperbaiki dan kode ada di dalamnya. Berkas `build.rbxl` hasil Rojo hanya memuat hierarki kode. Salinan lengkap tersimpan lokal dan diabaikan Git sesuai aturan proyek.

- **Dua sesi transaksi utama** mencatat 0 error dan 0 peringatan di klien serta server. Uji HP memakai simulator Studio dengan input sentuh. Belum ada data dari HP fisik.
- **Yang tetap** mencakup logika server transaksi, stok awal, harga upgrade, komisi, tip, bonus input manual dan konfigurasi monetisasi. Perubahan ritme kedatangan dan jadwal event dapat memengaruhi pendapatan per menit. Belum ada uji keseimbangan jangka panjang.
- **Batas pekerjaan** tetap dipatuhi. Tidak ada publikasi, pembuatan Game Pass, implementasi co-op atau pembelian sungguhan. Sesi uji memakai data sementara di Studio.
- [Daftar asal aset](ASET-POLES.md) memisahkan karya baru, aset lama, tekstur bawaan dan tujuh rekaman Creator Store berikut judul, pembuat dan ID.

![Alur kasir di desktop dan simulator HP](bukti-poles/alur-kasir.jpg)

## Pengalaman melayani pelanggan

**Masuk dan keluar.** Berjalan melewati kasir hanya menampilkan interaksi dan menyiapkan perangkat lokal. Kamera baru mengikuti meja saat pemain meminta layanan dan server mengembalikan pelanggan yang cocok. Kamera menyimpan posisi, fokus serta sudut pandang semula. Tombol **Keluar** tersedia sepanjang sesi. Tombol Q atau B di gamepad juga ditangani saat fokus input mengizinkan. Karakter yang berdiri, mati, berganti, menjauh atau kehilangan meja akan melepaskan kamera. Kamera kembali ke mode `Custom`.

**Monitor.** PC punya dudukan, engsel, bingkai dan lampu status. Layar interaktif melekat pada monitor 3D. Nota pesanan menampilkan layanan, harga, jumlah, komisi, dan empat digit terakhir dengan latar kuning. Pemain bisa memakai papan angka, mengetik, menyalin ID atau mengoreksi jumlah. Pilihan ketik manual tetap menggunakan aturan bonus server. Ada tampilan proses, perbaikan PC dan peringatan kasbon.

**Laci.** Kamera turun ke sekat berisi tujuh pecahan dari Rp1.000 sampai Rp100.000. Uang ilustrasi punya warna dan angka tersendiri. Slot kosong bertanda **Habis**. Mengetuk lembar mengangkatnya ke baki dan mengurangi sisa yang ditampilkan. Pemain bisa mengembalikan selembar, mengulang pilihan, meminta uang pas atau menunda untuk tukar uang. Saran pecahan tetap mengikuti level upgrade. Permen ada di sekat kanan dan mengikuti batas kekurangan Rp2.000. Saat menyerahkan uang, beberapa lembar bergerak ke arah pelanggan. Pilihan lokal tidak menulis saldo atau stok server.

**Printer.** Pemain menekan **Cetak** pada printer. Rol mengeluarkan kertas bertepi lubang, berisi nama, layanan, ID tersamarkan, jumlah dan rincian bayar. Tombol berubah menjadi **Serahkan** setelah server siap. Kamera kembali ke posisi duduk setelah penyerahan. Pelanggan berikutnya dapat maju, lalu pemain memilih **Layani** lagi untuk mulai.

**Gerak dan kelanjutan.** Perpindahan kamera memakai percepatan dan perlambatan selama sekitar 0,33–0,46 detik per gerakan. Opsi [minim gerak](bukti-poles/hp-minim-gerak.jpg) dan pengaturan Reduced Motion Roblox memotong gerakan kamera. [Pengaturan](bukti-poles/hp-atur.jpg) juga memisahkan suara dan efek visual. Keluar menyimpan draf lokal untuk pelanggan aktif yang sama. Waktu kesabaran server tetap berjalan sesuai aturan sesi.

### Tangkapan tiap tahap

| Tahap | Desktop | Simulator HP |
| --- | --- | --- |
| 1. Berdiri di area kasir | [Layani](bukti-poles/kasir-desktop-01-layani.jpg) | [Layani](bukti-poles/kasir-hp-01-layani.jpg) |
| 2. Pandangan duduk | [Pelanggan dan meja](bukti-poles/kasir-desktop-02-duduk.jpg) | [Pelanggan dan meja](bukti-poles/kasir-hp-02-duduk.jpg) |
| 3. Komputer | [Monitor](bukti-poles/kasir-desktop-03-monitor.jpg) | [Monitor](bukti-poles/kasir-hp-03-monitor.jpg) |
| 4. Input manual | [3844](bukti-poles/kasir-desktop-04-id.jpg) | [9737](bukti-poles/kasir-hp-04-id.jpg) |
| 5. Pembayaran | [Laci terbuka](bukti-poles/kasir-desktop-05-laci.jpg) | [Laci terbuka](bukti-poles/kasir-hp-05-laci.jpg) |
| 6. Kembalian | [Baki Rp30.000](bukti-poles/kasir-desktop-06-baki.jpg) | [Baki Rp30.000](bukti-poles/kasir-hp-06-baki.jpg) |
| 7. Cetak | [Printer](bukti-poles/kasir-desktop-07-printer.jpg) | [Printer](bukti-poles/kasir-hp-07-printer.jpg) |
| 8. Serahkan | [Struk keluar](bukti-poles/kasir-desktop-08-struk.jpg) | [Struk keluar](bukti-poles/kasir-hp-08-struk.jpg) |
| 9. Kembali duduk | [Pelanggan beranjak](bukti-poles/kasir-desktop-09-pulang.jpg) | [Pelanggan beranjak](bukti-poles/kasir-hp-09-pulang.jpg) |

### Hasil transaksi dan pengecekan tambahan

Bu Sari membeli satu token Rp20.000 dan membayar Rp50.000. Pemain memilih satu lembar Rp20.000 dan satu Rp10.000. Saldo bertambah setelah struk diserahkan. Tip yang dihitung server membuat hasil dua sesi berbeda.

| Sesi | Saldo bertambah | Reputasi | Durasi pemantauan | Error dan peringatan klien / server |
| --- | ---: | ---: | ---: | --- |
| [Desktop](bukti-poles/kasir-desktop.json) | Rp4.839 | +3 | 88 detik | [0 dan 0 di keduanya](bukti-poles/output-desktop.json) |
| [Simulator HP](bukti-poles/kasir-hp.json) | Rp4.860 | +3 | 97 detik | [0 dan 0 di keduanya](bukti-poles/output-hp.json) |
| [QRIS dalam sesi uji](bukti-poles/qris.json) | Rp4.362 | +3 | 457 detik untuk sesi lanjutan | [0 dan 0 di keduanya](bukti-poles/output-lanjutan.json) |

Kedua rekaman utama memakai input lewat mouse atau ketukan di Studio. Alat uji memindahkan avatar antartujuan pembuka dan mengarahkan kamera sebelum perekaman. Langkah melayani dilakukan lewat kontrol permainan. Klip dimulai di belakang meja. [Klip terpisah](bukti-poles/pulang.mp4) mengikuti Bu Sari hingga keluar melalui gapura.

- **Bangun dan duduk lagi.** Bandingkan [baki sebelum keluar](bukti-poles/sebelum-keluar.jpg) dan [sesudah kembali](bukti-poles/lanjut-laci.jpg). Rp20.000 masih terpilih. [Draf PC](bukti-poles/hp-lanjut-id.jpg) juga memulihkan dua digit 59 dan jumlah 2. [Output uji keluar](bukti-poles/uji-keluar.json) mencatat 0 error dan 0 peringatan.
- **QRIS.** Upgrade dibuka hanya di profil uji. [Layar pemindaian](bukti-poles/scan-qris.jpg) menuju [struk QRIS](bukti-poles/struk-qris.jpg). Ketujuh stok pecahan sama sebelum dan sesudah. Pola QR hanya ilustrasi.
- **Sisi meja.** Percobaan awal dengan skrip lama `05b_client_tx_test.luau` sempat melanjutkan transaksi setelah avatar dipindah selama 0,35 detik. Posisi yang dilihat server saat itu belum tercatat. Saat diulang dengan posisi depan meja terkonfirmasi di server, [permintaan ditolak](bukti-poles/depan-meja.json) dan status tetap `WAITING_INPUT`. Pengujian ini belum menutup kemungkinan masalah waktu replikasi.
- **Data Studio.** Pada sesi awal ada peringatan API penyimpanan yang tidak tersedia dan kendali kamera alat uji. Play Studio sekarang memakai data sementara di memori secara default. Atribut `StudioUseSandbox` bernilai `true` pada modul `DataService` mengaktifkan kembali jalur sandbox. Sesi bukti memisahkan kamera uji dari kamera kasir. Penyimpanan pemain di server produksi tidak diubah atau diuji.

### Keterbacaan dan sentuhan

Studio menyimulasikan Samsung Galaxy A16 lanskap dengan area pandang 685 × 338 dan area aman HUD 685 × 280. [Pengukur kasir](../tools/polish/ukur_kasir.luau) memproyeksikan sudut tombol pada permukaan 3D ke layar saat kamera sudah berhenti. Nilai berikut berupa piksel di area pandang simulasi.

| Kontrol | Ukuran yang terukur |
| --- | ---: |
| Tombol terkecil di PC | 51 × 52 |
| Angka di PC | 54 × 55 |
| Sekat uang terkecil | 59 × 147 |
| Permen | 78 × 147 |
| QRIS | 118 × 48 |
| Serahkan kembalian | 191 × 56 |
| Tombol utama printer | 133 × 68 |

[Data kasir HP](bukti-poles/kasir-hp.json) mencatat 16 kontrol PC, 15 kontrol laci dan satu tombol printer. [HUD, Toko, Misi dan Rebirth](bukti-poles/antarmuka.json) serta [bank](bukti-poles/ukuran-bank.json) mencapai sedikitnya 44 × 44 pada tampilan yang diperiksa. Pemeriksaan tersebut tidak mendeteksi teks terpotong atau tombol melampaui batas. [Tampilan bank](bukti-poles/hp-bank.jpg) diperiksa terpisah. Nilai `false` untuk `openCounterPC` dan `openPayment` berasal dari alat lama yang mencoba membuka panel datar. Alur perangkat 3D diuji melalui Layani dan dicatat terpisah di data kasir.

## Kampung, pembuka dan pelanggan

![Perbandingan interior, pembuka dan kalender](bukti-poles/banding-loket.jpg)

**Loket baru.** Pada [detik ke-69,92](bukti-poles/pembuka.json) masih ada nol pelanggan dan petunjuk mengajak Bu Sari di mulut gang. Folder warga berisi 57 entri, termasuk objek pendukung. Warga ambient tetap beraktivitas. Pemain [menyapa Bu Sari](bukti-poles/bicara-sari.jpg), [memasang spanduk](bukti-poles/pasang-spanduk.jpg), lalu [berkenalan dengan Pak Darto](bukti-poles/temui-darto.jpg). [Petunjuk di HP](bukti-poles/hp-pembuka.jpg) menunjukkan tujuan. Bu Sari dijamin datang agar penolakan acak tidak mengunci tutorial. Satu transaksi menyelesaikan pembuka. Pemain yang sudah punya catatan pelanggan, tutorial selesai atau rebirth melewatinya.

**Pertumbuhan.** Skor kedatangan memakai reputasi ditambah 4 kali level papan dan 10 kali jumlah kasir tambahan yang terbuka. Batas ini bekerja bersama kapasitas antrean, jam, event dan kecepatan lama. Pada langkah terakhir tutorial, hanya Bu Sari yang datang. Selama masa tenggang awal, batasnya dua. Saat meja kosong, mekanisme lama dapat mempercepat penjadwalan menjadi sekitar dua detik, ditambah waktu berjalan.

| Skor minimum | Batas pelanggan aktif | Jeda minimum tambahan |
| ---: | ---: | ---: |
| 0 | 2 | 17 detik |
| 5 | 3 | 12 detik |
| 15 | 4 | 9 detik |
| 35 | 6 | 7 detik |
| 75 | 9 | 5 detik |
| 150 | 15 | Mengikuti interval dasar |

**Percakapan.** Sistem mencari karakter dengan Humanoid saat peta dimuat dan saat objek baru masuk jangkauan streaming. Di mode Edit terhitung 108 Humanoid di peta. Saat mendekat, satu tombol **Sapa** muncul untuk karakter terdekat dalam radius delapan stud. Warga kampung dapat diajak mampir. [Pegawai yang bertugas](bukti-poles/sapa-pegawai.jpg) dan orang yang sudah menjadi pelanggan bisa diajak bicara tanpa masuk antrean dua kali. Tokoh pembuka punya interaksi khusus saat menjadi tujuan misi.

- Peluang awal menerima ajakan 45%. Setiap poin reputasi menambah 0,2 poin persentase sampai +22, tiap level papan menambah 3 sampai +9. Peluang maksimum 76%.
- Ada jeda 90 detik per warga di plot yang sama. Satu janji dapat menunggu per plot. Ajakan yang diterima mengisi giliran pelanggan reguler yang cocok setelah pembuka. Tidak ada bayaran tambahan untuk melakukan ajakan.
- [Percakapan di halte](bukti-poles/hp-ngobrol.jpg) bisa [diterima](bukti-poles/hp-respons.jpg). [Penumpang yang sama datang berikutnya](bukti-poles/hp-berikutnya.jpg). Pada uji lain, [ia menolak karena dompetnya tertinggal](bukti-poles/obrolan-halte.jpg).

**Warga yang tampak kembar.** Salah satu warga ambient, `Warga_14`, memakai kemeja merah dengan ID 8564276614 yang juga dipakai Bu Sari. Varian warga tersebut sekarang hijau kebiruan. Ada 12 pilihan warna, variasi detail pakaian dan pemilihan nama yang menghindari nama aktif bila masih ada alternatif. Saat warga yang diundang datang ke loket, model asalnya disembunyikan secara lokal sampai penampilannya sebagai pelanggan berakhir. Nama dan wajah masih dapat berulang pada kombinasi lain.

**Gerak dan jalur.** [Klip sebelum](bukti-poles/sebelum-jalan.mp4) memperlihatkan pejalan dan pelanggan di sekitar trotoar serta teras. [Klip sesudah](bukti-poles/sesudah-jalan.mp4) menunjukkan langkah R15 dan perjalanan melalui gapura Gang Masjid menuju loket. [Perjalanan pulang](bukti-poles/pulang.mp4) mengikuti pelanggan setelah menerima struk. Kamera uji mengikuti tokoh di klip jalur. Dalam permainan, kamera pemain tetap di meja setelah menyerahkan struk.

Gerak R15 prosedural memakai jarak yang ditempuh untuk mengatur ayunan kaki dan tangan, perpindahan berat badan serta transisi berhenti. Dekat kamera, pemeriksaan permukaan mengoreksi tinggi telapak. Rig jauh diperbarui lebih jarang. Pelanggan memakai rute dari ujung gang melalui gapura ke antrean atau loket dan jalan keluar. Server memperhitungkan waktu tempuh sebelum mengurangi kesabaran antrean.

| Pemeriksaan | Hasil | Batas kesimpulan |
| --- | --- | --- |
| [Geometri jalur](bukti-poles/jalur.txt) | 360 rute lulus. Jarak terbesar dari sumbu gapura 1,930 stud. Perjalanan ke kasir 1 sekitar 6,41–9,71 detik. | Enam plot × enam tujuan × lima variasi × dua arah. Pemeriksaan titik jalur, tanpa simulasi tabrakan dinamis. |
| [Pelari bundaran setelah koreksi](bukti-poles/langkah-jogger.json) | 96 sampel. Rentang kaki 2,40 dan tangan 2,11 stud. Selip terukur 1,79% pada 23 pasangan pijakan. | [Percobaan awal](bukti-poles/langkah.json) sempat menembus tanah hingga 0,226 stud. Setelah kalibrasi rig, nol sampel lebih rendah dari −0,05 stud. |
| [Pegawai meja 2 setelah ekspansi](bukti-poles/pegawai-ekspansi.json) | 121 sampel selama 5,03 detik. Rentang kaki 2,01 dan tangan 2,16 stud. Selip terukur 1,80% pada sembilan pasangan pijakan. | Ekspansi, meja dan pegawai diaktifkan dalam profil uji. [Uji awal tanpa ekspansi](bukti-poles/langkah-pegawai.json) dan [pose diam](bukti-poles/pegawai-diam.json) disimpan terpisah. |

Pengukuran selip membandingkan pergeseran horizontal telapak dengan jarak gerak karakter, hanya ketika kaki relatif datar dan arah stabil. Angkanya tidak mewakili semua rig, belokan, tangga atau permukaan miring.

## Kalender, cuaca dan pasar

![Perbandingan bundaran, cahaya, hujan dan pasar](bukti-poles/banding-kampung.jpg)

**Waktu.** Kalender menandai **Jumat, 18 Desember 2026** pada saat uji. Tanggal mengikuti WIB dan berganti pada tengah malam WIB. Jam dinding dan jam menara memakai siklus permainan 24 jam dalam 12 menit nyata. Hari untuk jadwal mingguan mengikuti WIB. Gajian boleh muncul tanggal 1–5, tanggal tua mulai 25 sampai akhir bulan, Jumat Berkah hanya hari Jumat. Slot event yang tidak sesuai menjadi waktu tenang. [Uji kalender](bukti-poles/kalender.json) mencakup 31 hari Desember, pergantian tahun WIB dan tahun kabisat. Angka pengali event tetap memakai konfigurasi proyek.

**Lingkungan.** Kabut pagi, sinar sore, cahaya jendela dan lampu jalan berganti mengikuti jam. Saat hujan ada suara, payung yang membuka dan jejak cahaya di permukaan jalan. Detail bergerak meliputi kipas, kain jemuran, rentengan kopi, uap warung, percikan air, daun dan Oyen yang tidur serta berganti tempat. Interior mendapat pola nat, ornamen lantai, poster layanan dan penanda RW. Tiang mendapat selebaran. Latar suara memakai ayam, motor lewat, jangkrik, hujan dan azan samar saat magrib.

**Pasar yang terlihat hancur.** Tenda dan interior dibangun dalam bagian terpisah. Beberapa tenda berbeda arah sekitar 90° dari meja dan isinya. Posisi pedagang, lampu dan papan harga ikut meleset. Perbaikan menata ulang delapan lapak, tujuh karakter dan gerobak mi ayam, menyisakan lorong tengah selebar delapan stud. Ada 18 bagian penyangga dan penggantung, enam lipatan kerudung serta ukuran huruf baru pada 12 papan. [Skrip perbaikan](../tools/polish/repair_market.luau) memeriksa 623 bagian dengan daftar temuan akhir kosong. Lihat [lapak buah](bukti-poles/buah-pasar.jpg) dan [kios sembako](bukti-poles/sembako-pasar.jpg). Perbaikan sudah ada dalam salinan lokal.

### Foto pembanding

Pose kamera dan sudut pandang untuk pasangan lingkungan dipertahankan. Ukuran area pandang desktop berubah dari 1914 × 810 menjadi 1441 × 812 selama pengerjaan. Sisi kiri dan kanan beberapa bingkai terpotong berbeda. Waktu, cuaca dan kamera diatur untuk pembandingan. Posisi warga, nama, event dan status tutorial dapat berbeda. Pada versi awal, foto malam menunjukkan kondisi sebelum efek hujan baru tersedia.

| Sudut | Sebelum | Sesudah |
| --- | --- | --- |
| Interior loket | [Awal](bukti-poles/sebelum-interior.jpg) | [Pola lantai, poster dan jam](bukti-poles/sesudah-interior.jpg) |
| Bundaran pagi | [Awal](bukti-poles/sebelum-bundaran.jpg) | [Kabut tipis](bukti-poles/sesudah-bundaran.jpg) |
| Jalan kampung saat senja | [Awal](bukti-poles/sebelum-senja.jpg) | [Cahaya hangat](bukti-poles/sesudah-senja.jpg) |
| Jalan malam | [Awal](bukti-poles/sebelum-malam.jpg) | [Hujan dan kilau jalan](bukti-poles/sesudah-malam.jpg) |
| Kalender dinding | [Awal](bukti-poles/sebelum-kalender.jpg) | [Tanggal WIB](bukti-poles/sesudah-kalender.jpg) |
| Menit pertama | [Awal](bukti-poles/sebelum-awal.jpg) | [Loket sepi](bukti-poles/sesudah-awal.jpg) |
| Arah quest pertama | [Awal](bukti-poles/sebelum-quest.jpg) | [Petunjuk Bu Sari](bukti-poles/sesudah-quest.jpg) |
| Fasad loket | [Awal](bukti-poles/sebelum-depan.jpg) | [Sesudah](bukti-poles/sesudah-depan.jpg) |
| Pasar dari gerbang | [Awal](bukti-poles/sebelum-pasar.jpg) | [Lapak ditata ulang](bukti-poles/sesudah-pasar.jpg) |
| HP pagi | [Awal](bukti-poles/sebelum-hp.jpg) | [Sesudah](bukti-poles/sesudah-hp.jpg) · [Ulang](bukti-poles/ulang-hp.jpg) |
| HP malam | [Awal](bukti-poles/sebelum-hp-malam.jpg) | [Sesudah](bukti-poles/sesudah-hp-malam.jpg) · [Ulang](bukti-poles/ulang-hp-malam.jpg) |

## Lima belas keputusan yang menambah nilai bermain

| Tambahan yang diterapkan | Manfaat buat pemain |
| --- | --- |
| 1. Petunjuk tujuan dan jarak ke langkah pembuka | Pemain baru bisa menemukan gang yang tepat tanpa hafal peta. |
| 2. Pelanggan pertama pasti menerima dan pemain lama bisa melewati pembuka | Orang baru bisa belajar tanpa bergantung pada keberuntungan. Pemain lama tidak perlu mengulang. |
| 3. Hanya satu tombol Sapa untuk warga terdekat | Kerumunan pasar tidak menumpuk tombol di atas dagangan dan wajah. |
| 4. Dialog sesuai pekerjaan serta sapaan cadangan saat malam atau hujan | Percakapan memberi petunjuk tempat tukar uang dan layanan yang dibutuhkan warga. |
| 5. Peluang ajakan mengikuti reputasi dan papan loket | Upgrade yang sudah ada terasa pengaruhnya saat mengobrol. |
| 6. Jeda ajakan dan satu janji per plot | Mengulang ketukan pada satu orang tidak membanjiri antrean. |
| 7. Nama undangan dibawa ke meja dan model asal disembunyikan | Pemain dapat mengenali hasil percakapannya tanpa bertemu dua salinan orang yang sama di dekat loket. |
| 8. Kesabaran antrean mulai dihitung setelah perjalanan | Loket yang lebih jauh dari gapura tidak menghabiskan waktu tunggu selama pelanggan berjalan. |
| 9. Label nama dan layanan menyesuaikan posisi di layar | Pemain bisa melihat siapa yang menunggu sambil tetap melihat meja. |
| 10. Ikon geometris, respons tekan dan saldo yang menghitung naik atau turun | Tombol memberi umpan balik segera dan hasil transaksi lebih mudah diikuti. |
| 11. Empat digit ID disorot dan bagian tengah tersamarkan di struk | Mata bisa langsung mencari angka yang harus dimasukkan lalu memeriksa transaksi. |
| 12. Baki menghitung sisa, punya mode ambil dan kembalikan satu lembar | Satu ketukan keliru dapat dikoreksi tanpa mengulang seluruh kembalian. |
| 13. Peringatan kasbon dan tombol tolak tetap tersedia saat PC sibuk | Pemain tetap bisa merespons permintaan yang merugikan. |
| 14. Draf mengikuti pelanggan dan gerak kamera bisa dimatikan | Pemain boleh bangun di tengah hitungan dan mengurangi gerak berulang saat melayani banyak orang. |
| 15. Jam menara berjalan dan musik mengecil saat azan magrib | Waktu kampung juga terbaca dari luar loket dan suara penting tidak saling menutupi. |

## Performa dan pengaturan

[Pengukuran mentah](bukti-poles/performa.json) memakai [pengukur waktu frame](../tools/polish/ukur_frame.luau), kamera tetap menghadap plot, sudut pandang 57°, pemanasan 2,5 detik, lalu sampel `PreRender` sekitar 10 detik. Studio memakai profil Samsung Galaxy A16, sentuhan, 685 × 338, kualitas Level10 dan `StreamingEnabled` aktif. P95 berarti 95% frame selesai dalam waktu itu atau lebih cepat.

| Kondisi | FPS sebelum | FPS sesudah | FPS uji ulang | P95 sebelum | P95 sesudah | P95 uji ulang |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Pagi | 23,53 | 55,63 | 60,10 | 63,76 ms | 28,74 ms | 18,50 ms |
| Malam | 27,43 | 59,79 | 60,10 | 50,93 ms | 18,87 ms | 18,12 ms |

**Kesimpulan terbatas pada Studio.** Dalam sampel ini FPS lebih tinggi sesudah perubahan. Beban PC, ukuran jendela Studio, jumlah objek, pelanggan, event dan cuaca tidak identik antarsesi. Simulator memakai CPU dan GPU komputer. Selisih tersebut belum dapat dikaitkan seluruhnya dengan optimasi. Belum ada pengujian panas, baterai, memori jangka panjang, enam plot ramai bersamaan atau FPS HP kelas menengah fisik.

- [Pengamatan hujan malam](bukti-poles/cuaca-hp.json) mencatat sembilan petak hujan aktif, estimasi 153 partikel, 96 jendela menyala, tiga lampu sorot aktif, dua payung, delapan bidang jalan basah dan 21 gurat cahaya. Lima pemutar audio terdeteksi siap. Hujan dan jangkrik sedang berbunyi.
- [Pengamatan saat dimatikan](bukti-poles/cuaca-mati.json) menunjukkan efek cuaca mati dan kelima pemutar tidak bermain. Pengaturan kampung dan kamera berlaku per sesi. Musik dan efek kasir tetap memakai pengaturan dari proyek.
- [Pemeriksaan terpisah](../tools/polish/verify_kampung.mjs) menghitung dua periode hujan dengan total sekitar 103 detik dalam satu siklus 720 detik. Batas estimasi partikel sekitar 153 pada profil hemat dan 288 pada profil penuh. Simulasi ini hanya menghitung jadwal dan jumlah partikel.

## Catatan integrasi dan pengujian ulang

Tiga subagen membagi pekerjaan pada antarmuka, gerak dan rute NPC, serta suasana dan cuaca. Integrasi akhir meliputi kamera kasir, alur antartahap, pembuka, interaksi warga, perbaikan pasar, penyesuaian temuan audit dan pengujian gabungan di Studio. Hasil [pencocokan sumber Studio](bukti-poles/sinkron.json) dan [pemeriksaan isi salinan lokal](bukti-poles/salinan-lokal.json) mencakup seluruh 45 skrip yang baru atau berubah. Salinan berisi 53.359 instance dan penanda perbaikan pasar. Pemeriksaan berkas membaca isi biner dan membandingkan teks sumber setelah menyeragamkan akhir baris. Playtest dijalankan di proyek Studio sumber sebelum salinan diunduh.

### Titik masuk kode

| Kelompok | Berkas utama |
| --- | --- |
| Kamera, pose, input dan pemulihan | [CashierView](../src/client/CashierView.luau), [InteractionController](../src/client/InteractionController.luau), [ClientState](../src/client/ClientState.luau) |
| Meja dan perangkat | [MejaPC](../src/client/UI/MejaPC.luau), [CounterPCModal](../src/client/UI/CounterPCModal.luau), [LaciTunai](../src/client/UI/LaciTunai.luau), [PaymentModal](../src/client/UI/PaymentModal.luau), [PrinterLoket](../src/client/UI/PrinterLoket.luau), [ReceiptModal](../src/client/UI/ReceiptModal.luau) |
| HUD dan menu | [HUDController](../src/client/UI/HUDController.luau), [Theme](../src/client/UI/Theme.luau), [LoketIcons](../src/client/UI/LoketIcons.luau), [Toko](../src/client/UI/ShopModal.luau), [Misi](../src/client/UI/QuestModal.luau), [Bank](../src/client/UI/ExchangeModal.luau), [Nama loket](../src/client/UI/LoketNameModal.luau), [Rebirth](../src/client/UI/RebirthModal.luau) |
| Pembuka dan ajakan | [OpeningService](../src/server/OpeningService.luau), [OpeningConfig](../src/shared/Config/OpeningConfig.luau), [OpeningController](../src/client/OpeningController.luau), [InvitationService](../src/server/InvitationService.luau), [NeighbourController](../src/client/NeighbourController.luau), [Dialog](../src/shared/Config/Neighbourhood.luau), [SapaWarga](../src/client/UI/SapaWarga.luau) |
| Pelanggan dan gerak | [CustomerService](../src/server/CustomerService.luau), [CustomerRoute](../src/shared/CustomerRoute.luau), [CustomerVisualController](../src/client/CustomerVisualController.luau), [NpcStride](../src/client/NpcStride.luau), [WargaOutfit](../src/client/WargaOutfit.luau), [Payung](../src/client/Payung.luau) |
| Jam, tanggal dan event | [Calendar](../src/shared/Calendar.luau), [LoketCalendar](../src/client/LoketCalendar.luau), [WorldCycleService](../src/server/WorldCycleService.luau), [EventService](../src/server/EventService.luau) |
| Detail visual dan audio | [InteriorLoket](../src/client/InteriorLoket.luau), [KampungController](../src/client/KampungController.luau), [KampungWeather](../src/client/KampungWeather.luau), [Oyen](../src/client/KampungKitten.luau), [KampungAudio](../src/client/KampungAudio.luau), [AmbienceBank](../src/shared/Config/AmbienceBank.luau), [AudioController](../src/client/AudioController.luau) |
| Penghubung dan data Studio | [Klien](../src/client/init.client.luau), [Server](../src/server/init.server.luau), [RemotesContract](../src/shared/RemotesContract.luau), [DataService](../src/server/DataService.luau) |

### Cara mengulangi pengujian

1. Buka salinan lengkap. Gunakan Play solo dengan data sementara. Pastikan plot belum menerima pelanggan sebelum pembuka diselesaikan. Ikuti petunjuk Bu Sari, spanduk dan Pak Darto.
2. Berjalan melewati area kasir. Pastikan kamera tetap bebas. Setelah Bu Sari tiba, pilih **Layani**. Isi dua digit, keluar, duduk lagi dan selesaikan empat digit sesuai monitor.
3. Ambil satu lembar dari laci, keluar dan masuk lagi sebelum pelanggan pergi. Pastikan baki tetap sama. Lengkapi kembalian, pilih **Serahkan**, **Cetak**, lalu **Serahkan** pada printer. Periksa saldo, stok dan pelanggan berikutnya. Keluar lagi untuk memeriksa kamera normal.
4. Ulangi dengan simulasi sentuh dan gerakan kamera dimatikan. Periksa Output klien dan server. Gunakan [ukur kasir](../tools/polish/ukur_kasir.luau), [ukur menu](../tools/polish/measure_mobile.luau) dan [pemeriksa kampung](../tools/polish/probe_kampung.luau) di konteks klien. Jalankan pengukuran FPS di sesi tersendiri karena alatnya mengikat kamera.
5. Untuk geometri dan tanggal gunakan [uji jalur](../tools/polish/verify_customer_routes.luau) serta [uji kalender](../tools/polish/cek_kalender.luau). Untuk gerak gunakan [pengukur R15](../tools/polish/measure_r15_walk.luau) saat karakter berada dekat kamera. [Skrip pasar](../tools/polish/repair_market.luau) khusus untuk peta lama di mode Edit.

### Kritik setelah melihat hasil

| No. | Kekurangan yang tersisa | Dampak |
| ---: | --- | --- |
| 1 | Posisi duduk memakai `Humanoid.Sit` dan bantalan lokal. | Pose yang dilihat pemain lain belum diuji dengan kursi server atau dua klien. |
| 2 | Tidak ada tangan kasir orang pertama. | Uang dan struk bergerak sendiri saat diserahkan. Perpindahan terakhir masih terasa seperti animasi objek. |
| 3 | Cuplikan baki hanya memperlihatkan sampai tujuh lembar. | Untuk jumlah besar pemain mengandalkan penghitung, sulit menghitung ulang lewat gambar saja. |
| 4 | Sapaan dan sebagian teks pesanan kecil di layar HP. | Angka dan tombol utama lebih mudah dibaca daripada penjelasan. Hasil lanskap belum menjamin kenyamanan layar potret. |
| 5 | Posisi kamera di depan PC sangat lurus dan mendekati monitor. | Bingkai PC terlihat, tetapi sebagian konteks meja dan pelanggan hilang selama mengetik. |
| 6 | Pilihan keluar tidak menghentikan waktu server. | Draf berguna selama pelanggan yang sama masih aktif. Pelanggan yang pergi atau sesi yang terputus tidak memulihkan transaksi itu. |
| 7 | Perangkat interaktif disiapkan setempat saat mendekati loket. | Dari jauh atau dari sudut pemain lain, model lama bisa terlihat berbeda. |
| 8 | Bukti utama mencakup tunai normal dan satu uji QRIS. | Permen darurat, kasbon, printer macet, semua kombinasi upgrade, koneksi lambat dan navigasi gamepad belum punya rekaman transaksi penuh masing-masing. |
| 9 | Bentuk wajah dan sebagian pakaian masih dipakai ulang. | Dua orang dapat tampak mirip. Sebagian tokoh memakai nama profesi atau sapaan cadangan. |
| 10 | Warga yang diajak memasuki jalur dari ujung gang. | Perjalanan dari lokasi percakapan sampai ujung gang tidak kontinu. Jalur belum menghindari rintangan dinamis secara penuh. |
| 11 | Sampel pijakan datar pegawai hanya sembilan pasang. | Belum cukup untuk menyatakan semua langkah, terutama di belokan dan ambang pintu, bebas selip. |
| 12 | Jadwal hujan berulang dan kilau jalan berupa efek permukaan. | Dalam sesi panjang pola dapat dikenali. Jalan tidak memantulkan bentuk tiap orang dan bangunan. |
| 13 | Pengaturan cuaca, suara kampung dan kamera bersifat lokal per sesi. | Pemain yang kembali mungkin harus mengatur ulang preferensinya. |
| 14 | Pengukuran memakai simulator dan satu plot aktif. | FPS di HP fisik, kenyamanan audio dari speaker kecil, kepadatan enam plot dan keandalan penyimpanan produksi belum terbukti. |

## Pemeriksaan berkas akhir

- Build Rojo dan pemeriksaan spasi Git lulus. Pemeriksaan kompilasi Luau mencakup 69 skrip sumber dan delapan skrip pengujian atau perbaikan di folder poles. Kompilasi tidak menggantikan pengujian alur permainan.
- Lima video MP4 berhasil didekode sampai selesai dengan waktu frame asli. Ada 65 gambar JPEG, termasuk lembar perbandingan, serta 22 berkas JSON dan satu catatan jalur. Semua 190 rujukan berkas lokal dalam laporan dan inventaris aset ditemukan.
- Sidik SHA-256 salinan peta cocok dengan hasil pemeriksaan biner. Studio dikembalikan ke mode Edit. Tidak ada publikasi.
