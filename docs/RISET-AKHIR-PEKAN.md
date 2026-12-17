# Riset Mendalam Akhir Pekan Studio: Warnet Life & Bakso Simulator
**Acuan Desain Dunia, Loop, dan Adaptasi Multiplayer untuk Tycoon Loket PPOB**

## Metodologi & Bukti Artefak (ADB + REA + Unity Scene Extraction)

Riset ini disusun langsung dari pembongkaran paket APK produksi yang ditarik dari perangkat fisik Android tersambung (`serial: hmory5k7hyw85tv8`, model `25080RABDG / lapis_id`), dikombinasikan dengan verifikasi inventaris paket melalui **REA (`reverse-engineer-anything`)**, pembacaan tabel metadata C# IL2CPP (`global-metadata.dat` v31), serta ekstraksi pohon `GameObject`, koordinat `Transform` 3D, `RenderSettings`, dan `MonoBehaviour` menggunakan `UnityPy 1.25.4`.

| Parameter Artefak | Warnet Life | Bakso Simulator |
|---|---|---|
| Nama Paket | `com.AkhirPekan.WarnetSimulator` | `com.AkhirPekan.BaksoSimulator` |
| Versi Terpasang | `v3.5.4` (`versionCode: 277`) | `v1.9.24` (`versionCode: 188`) |
| Ukuran Paket Ditarik | `222,12 MB` (`base.apk` + `split_UnityDataAssetPack.apk` + `arm64`) | `144,63 MB` (`base.apk` + `arm64`) |
| SHA-256 `base.apk` | `25af1d541f95f6bd0522cbcc6929a1702dd84d14415a15e555d2292a5dbb237b` | `32e08928c8e07052bbea97b8b38da636e8ece16c1b8d4bc2c1f02de6646121bb` |
| REA Evidence ID | `ev_6a22381d7344111a1f2642ebb42a3d88357e0b75635a67ccf579e3f570eb5f7d` | `ev_641cdb3e5943cff0dbb07fae9eb151b9a22b4a36eb034b18ea52fdcc9c909254` |
| Engine & Arsitektur | Unity URP + IL2CPP (`401` kelas C# `Assembly-CSharp`) | Unity URP + IL2CPP (`592` kelas C# `Assembly-CSharp`) |
| Mode Permainan Asli | **Single-player** first-person offline/cloud-save | **Single-player** first-person offline/cloud-save |

Catatan konversi skala ke Roblox untuk seluruh dokumen ini:
- Tinggi karakter manusia di kedua game Unity tersebut adalah `~1,70 - 1,80 meter`, sedangkan tinggi avatar R15 standar Roblox adalah `~5,0 studs` (rasio proporsi visual manusia **`1 meter Unity ≈ 3,0 - 3,57 studs Roblox`**).
- Kedua game referensi adalah game **single-player Unity** (bukan game Roblox). Karena *Tycoon Loket PPOB* berjalan sebagai **multiplayer Roblox 6 pemain dalam satu server**, setiap temuan di bawah langsung dipetakan implikasinya terhadap kebutuhan ruang 6 kavling dan sinkronisasi server.

---

## BAGIAN A: Bedah Lengkap *Warnet Life* (`v3.5.4`)

### 1. Skala Map, Isi Area, Penutup Tepi, dan Kepadatan Dekorasi

#### Ukuran Terukur dari `WarnetScene.unity` (`level1`)
- **Bentang total koordinat 3D (`Full Extents`):** `242,3 m × 139,1 m` (`X = -180,3 .. +62,0 m`, `Z = -43,7 .. +95,3 m`), setara **`~780 × 450 studs`**.
- **Area aktif permainan (`Core 98% / p01..p99`):** `164,7 m × 108,4 m`, setara **`~530 × 350 studs`**.
- **Pembagian distrik bertahap:**
  - **Kota 1 (Area Awal):** sekitar `~95 m × 80 m` (`X = -43 .. +55 m`, `Z = -25 .. +55 m`), setara **`~310 × 260 studs`**. Pemain menghabiskan beberapa jam pertama di blok ini sebelum mampu membuka gerbang ke Kota 2.
  - **Kota 2 (Ekspansi Barat melewati Preman & `Gapura New` di `X = -71,4 m`):** memanjang dari `X = -71 m` sampai `-149 m` (`Z = -26 .. +95 m`), berisi area misteri, kuburan, dan toko mata uang akhir.

#### Isi Area & Tata Ruang
Peta dibangun dengan pola **koridor jalan aspal bercabang dan blok ruko padat**, bukan lapangan terbuka:
1. **Ruko Warnet Pemain (`Warnet Room Parent`):** mulai dari ruang sempit `OldNet` sekitar `8 m × 10 m`, lalu bisa diperluas bertahap (`Warnet Extended 1..3` + `Console Room`) hingga memakan tapak `25,4 m × 45,0 m` dengan ruang operator (`OP Warnet`) di dekat pintu masuk (`Z = 27,5 m`), kotak sekring listrik di dinding (`Wall Fuse Box`), dan router internet.
2. **Blok Niaga Sekitar Warnet:**
   - `Building Si Lambat` (`X = -2,4, Z = 12,7`): agen kurir pengambilan paket belanja online, diletakkan sengaja cuma `~15 meter` di seberang pintu warnet supaya bolak-balik ambil kardus PC terasa dekat tetapi tetap memaksa pemain keluar ruangan.
   - `Electronic Shop` (`X = 5,7, Z = -19,4`), `Paint Store / Toko Cat` (`X = -15,9, Z = 4,9`), `Toko Bekas / Recycle Area` (`X = -30,7, Z = -0,4`), `New Shop / Toko Dekor Baru` (`X = 16,9, Z = -1,1`), `Alien Shop` (`X = -13,6, Z = 18,8`).
   - Bangunan pengisi atmosfer kota Indonesia: `Building IndieGO` (`X = -20,2, Z = 30,4`), `Building Indomaret` (`X = -75,3, Z = 23,6`), `Building Kue Sus`, `Building Kanthor`, `Warnet Rival / Warnet Musang` (`X = 31,0, Z = 8,5`), dan `Rumah Andy` (`X = 31,0, Z = -12,3`).
3. **Ruang Publik & Komunitas:**
   - `Lapangan Basket` (`X = 7,1, Z = -6,9`): tempat mini-game lempar bola basket berhadiah item/mangkok quest.
   - `Taman Kota / Park` (`24,2 m × 21,6 m` di `X = 13,6 .. 37,8`): pepohonan rapat, bangku taman, batu, semak, dan `Wishing Well` (Sumur Harapan tempat melempar barang untuk gacha/rahasia).
   - `Building Police` & `Prison / Penjara` (`X = -41,8, Z = 57,8`): sel penjara lengkap dengan kloset, wastafel, dan NPC napi pemberi quest.
   - `Witch House` (`X = 16,0, Z = -21,1`): bangunan rahasia yang hanya membuka pintunya pada jam `00:00 - 03:00` untuk meracik 4 item di kuali (`Cauldron`).
   - **Kota 2:** `Gapura New`, `Gold Store`, `Gold Investasi Building`, `Graveyard Area` (102 nisan, pagar besi, gubuk tua, pohon kering, makam `Sarah` & `Kuburan Napos`), serta NPC pelukis jalanan.

#### Cara Tepi Map Ditutup (Rahasia Tidak Terlihat Lapang Kosong)
Dari inspeksi scene `level1`, *Warnet Life* **sama sekali tidak memakai Unity Terrain (`Terrains: 0`)** dan tidak membiarkan kamera melihat ujung tanah:
1. **Dinding Ruko & Tembok Bata Pengunci Pandangan (`Building Others` ×15 + `Walll Others` ×9 + `Brick Wall tengah`):** setiap ujung jalan ditutup bangunan fasad atau tembok bata setinggi `2,9 - 4,5 meter`. Jalan dibuat patah (T-junction atau siku) sehingga garis pandang horizontal selalu mentok ke fasad ruko, pagar taman, atau pepohonan.
2. **Tiga Lapis Pengaman Fisik:** `World Collider Border` + 37 node `Warning Borders` (garis barikade peringatan seperti pembatas area terkunci) + 6 zona `On Trigger Teleport Exit` dan `Trigger Teleport Kalo Tembus` yang otomatis memindahkan pemain kembali ke jalan aman bila tersangkut menembus collider.

#### Kepadatan Dekorasi
- Total `9.523` GameObjects, `6.473` Transform 3D, `1.427` MeshRenderers, dan `1.012` BoxColliders.
- Kepadatan rata-rata area aktif: sekitar **`8 - 12` objek 3D per petak `10 × 10 meter`**, terdiri dari 16 titik lampu jalan (`lamppost`), 5 jalur waypoint pejalan kaki (`Pedestrian System`), tong sampah, bangku, batu taman, rumpun semak, serta meja takjil/ketupat musiman di sepanjang trotoar.

---

### 2. Loop Gameplay *Warnet Life*: Menit 0–1, Menit 1–10, dan Jam Pertama

- **Menit 0–1 (Hook Langsung Kerja, Tanpa Teks Panjang):**
  - Pemain langsung berdiri dalam mode first-person di depan ruang warnet awal yang kotor dan remang, hanya punya meja/PC Operator (`PC OP`) dan modal awal (sekitar `Lp 4.000.000 - 10.000.000` tergantung patch).
  - Tugas pertama murni fisik: ambil sapu untuk menyapu tumpukan sampah lantai, duduk di `PC OP`, buka aplikasi belanja `Shoppedialapak`, dan beli 6 komponen rakitan PC Tier 1 termurah (`PC Miskin` `Lp 1.000.000`, `Monitor Bapuk` `Lp 750.000`, `Meja Bekas` `Lp 500.000`, `Kursi Santuy/Bakso` plastik `Lp 400.000`, `Keyboard Bekas` `Lp 300.000`, `Mouse Sekolah` `Lp 200.000`; **total 1 set = `Lp 3.150.000`**).
  - Reward pertama sebelum 60 detik selesai: pemain lari keluar pintu ke kantor kurir `Si Lambat` tepat di seberang jalan, memungut kardus paket satu per satu, menaruh & memutar (`E / R`) meja-kursi-PC di bilik pertama, membalik plang pintu dari `TUTUP` ke `BUKA`, lalu pelanggan pertama masuk.

- **Menit 1–10 (Siklus Billing, Uang Pertama, & Gangguan Pertama):**
  - Saat pelanggan masuk, pemain harus klik `Terima` di aplikasi `Billing.exe` pada `PC OP` (*"Saat pelanggan datang ke warnet, terima billing mereka terlebih dahulu agar mereka bisa gunakan PC"*). Durasi paket di `BillingManager` bertingkat (`60s` pengali `1,0x`, `120s` `1,25x`, `180s` `1,50x`, `240s` `1,75x`).
  - Begitu durasi habis, pelanggan meninggalkan `Lp` dan sering menyisakan sampah di lantai.
  - **Upgrade pertama (menit ke-4 s/d ke-8):** merakit **Set PC ke-2** supaya pemasukan berlipat dua, disusul upgrade kecil di `PC OP` (`Upgrade mouse` / `Upgrade bangku` `Lp 200` / `Upgrade meja` `Lp 500`) agar transisi duduk operator makin cepat, atau beli `Pentungan` pertama di toko untuk menghalau **Bocil** berisik dan pelanggan yang mencoba `CustomerKabur` tanpa bayar.
  - Di fase ini pemain juga mengalami gangguan teknis pertama: **listrik jeglek** (harus jalan ke `Wall Fuse Box` untuk nyalakan saklar) atau **internet putus** (buka tab `IndieGO` dan panggil teknisi `Mas Axel`).

- **Jam Pertama (Otomatisasi Dasar, Keluar Jelajah Kampung, & Misi Cerita):**
  - Begitu punya 4–6 unit PC (mulai campur komponen Tier 2 seperti `PC Kencang` `Lp 8.000.000` dan `Monitor HD` `Lp 5.250.000`, atau pasang sampai **3 monitor di satu meja** demi uang bonus), pemain kewalahan kalau harus terus duduk di `PC OP`.
  - Pemain membeli dan meng-upgrade **Tablet** (`Request.exe / Billing.exe`, `Status Warnet`, `IndieGO Internet`, `Gaji.zip`), sehingga pemain bisa **terima billing sambil jalan-jalan di luar warnet**.
  - Pemain menjebol sekat ruangan pertama (`ANCURIN TEMBOK` / `Warnet Extended`), mengecat dinding dari `Toko Cat`, menyelesaikan quest pembuka karyawan (`Satpam1/2` untuk rekrut Satpam `Mr. Ivan`, `Listrik1/2` untuk teknisi listrik `Mas Oce`, `Emak1/2` untuk `Si Emak` pengusir bocil), dan mulai menjalankan misi `Chapter 1` dari `Pak Majek` (pinjamkan modal usaha bakso, cari mangkok legendaris di sumur harapan & ring basket).

---

### 3. Enam Sistem Utama *Warnet Life*

1. **Ekonomi:**
   - **Pemasukan:** sewa PC per paket durasi (ditentukan total skor komponen meja + kursi + PC + hingga 3 monitor + mouse + keyboard), sewa `Console Room` (TV + Console + Sofa + Controller), bonus dekorasi ruangan, penjualan barang bekas di `Toko Bekas` (`10%` harga asli), mini-game basket, dan hadiah quest.
   - **Pengeluaran & Sink:** belanja rakitan PC/konsol, ekspansi tembok, tagihan/perbaikan internet, gaji karyawan per 5 menit (`Lp 10.000 - 15.000 / 5 menit`), denda polisi bila tertangkap melanggar aturan, serta konversi uang akhir ke mata uang sekunder (`Wp`, `Gold` yang muncul berkala dari investasi/toko emas, `Sp`, dan `Alien Token` yang tersebar di 7 zona peta) untuk membeli set Sultan/Alien/Galaxy.
2. **Karyawan:**
   - Tidak langsung bisa dibeli dengan uang; **harus dibuka lewat mini-quest dua tahap** (buktikan pemain pernah menangani masalah itu sendiri + belikan alat kerjanya):
     - **Satpam (`Mr. Ivan`):** kalahkan `Bomby` sendiri -> belikan `Pentungan` -> berjaga menghalau `Bomby` & pelanggan kabur.
     - **Tukang Listrik (`Mas Oce`):** betulkan kotak sekring sendiri -> belikan `Toolbox` -> mencegah mati lampu.
     - **Pengusir Bocil (`Si Emak`):** usir bocil nakal sendiri -> belikan `Sendal` ("senjata ultimate") -> berpatroli mengusir bocil, tapi punya sifat komedi: **suka ngeloyor keliling kota tiap beberapa menit** sehingga tetap ada celah bocil masuk.
     - **Dukun Lokal (`Shaman`):** disewa untuk menangkal gangguan `Hantu` & `Tuyul` pada malam hari.
     - **Upgrade `Terima Semua Billing` (`PC OP 6` / `Tablet 6`):** menggantikan fungsi kasir manual di fase lanjut.
3. **Quest Warga:**
   - Terbagi menjadi **4 Chapter Cerita Utama** (`Chapter 1-1..10`, `Chapter 2-1..26`, `Chapter 3-1..37`, `Chapter 4-1..18` lengkap dengan cutscene `Timeline` dan *boss fight* komedi melempar sampah/pentungan melawan `Majek`, `Bigfoot`, `Meon`, `Hitap`, `Walikota`), **Quest Pembuka Fitur** (karyawan, akses Kota 2, ruang konsol), serta **Repeatable Quest** (menukar barang tertentu dengan `Wp` atau `Gold`).
4. **Gangguan & Komedi:**
   - **Siang & Umum:** `Bocil` bergerombol di belakang kursi pelanggan lalu berantem satu sama lain sampai pelanggan kabur; `Bomby` masuk dengan sumbu kepala menyala mau meledakkan PC; `CustomerKabur` lari keluar pintu habis main; sampah menumpuk; listrik padam; router internet mati (dikurangi peluangnya lewat upgrade `Router Baru -10%` s/d `Router Fantastik -24%`).
   - **Malam Hari:** `Hantu` menakuti pelanggan sampai lari, dan `Tuyul` (bocil botak malam hari) mengendap-endap mencuri uang pemain kalau tidak segera diusir.
5. **Dekorasi & Kustomisasi:**
   - Cat tembok dan cat lantai (`Paint Store`, 12 tema dari `Grayscale` sampai `Windvillage`), tanaman pot/kaktus, kipas angin & AC, poster dinding, sertifikat kocak (`Pegawai Terbaik PT. Kanthor`, `Sertifikat Tingkat D`), guci, lilin aromaterapi, `Jukebox` dengan kaset lagu (`AudioDisc`), ketupat gantung/meja, sampai lukisan acak dari `Street Painter` / `Magic Painter`.
6. **Progres Visual Usaha:**
   - Sangat kontras dan memuaskan: berawal dari bilik sempit berdinding kusam dengan kursi plastik bakso, meja kayu lapuk, dan monitor tabung `Bapuk`, berkembang menjadi ruangan lebar berlantai mengilap dengan 3 monitor lengkung per meja, lampu RGB, AC dingin, `Jukebox`, ruang khusus PS/Console berlapis sofa, hingga deretan PC Emas, Alien, dan Galaxy dengan satpam berjaga di pintu.

---

## BAGIAN B: Bedah Lengkap *Bakso Simulator* (`v1.9.24`)

### 1. Skala Map, Isi Area, Penutup Tepi, dan Kepadatan Dekorasi

#### Ukuran Terukur dari `BaksoSimulator.unity` (`level1` + `level2..12`)
- **Batas jalan & dunia aktif (`World Border` & `Road Prefab`):** `158,6 m × 148,8 m` (`X = -79,4 .. +79,2 m`, `Z = -29,3 .. +119,5 m`; jaringan `Road Prefab` mencapai `181,2 m × 190,3 m`), setara **`~530 × 500 studs`** area jalan kaki aktif di Roblox.
- **Bentang total termasuk sabuk bangunan latar (`Filler Belakang`):** `291,4 m × 356,5 m` (`X = -178,1 .. +113,3 m`, `Z = -135,6 .. +220,9 m`), setara **`~960 × 1.180 studs`**.
- **Strategi Streaming Multi-Scene (`BuildSettings` 13 Scene):**
  - Untuk menjaga FPS di HP kelas menengah ke bawah, Akhir Pekan Studio memecah kota menjadi 1 scene induk (`BaksoSimulator.unity`) ditambah **11 sub-scene aditif** yang dimuat lewat `ScenePartLoader` saat pemain mendekati zona tersebut: interior `Kantor Walikota` (`level2`), interior `Arcade` (`level3`), detail `Taman Kota & Toko Bahan` (`level4`), detail `Area Sekitar Gerobak, Pasar & Toko Kayu` (`level5`), 6 potongan sudut/sisi kota (`Corner Kanan/Kiri Atas/Bawah` & `Kanan/Kiri Load` di `level6..11`), serta `Easter Egg Shop` (`level12`).

#### Isi Area & Tata Ruang ("Bakso Town")
Kota dirancang sebagai **grid blok jalan kota kecil/kampung urban Indonesia** yang jauh lebih lengkap dari Warnet Life:
1. **Lahan Usaha Bakso & Ruko Ekspansi (`X = -16,4 .. +7,5 m`, `Z = -16,3 .. +6,5 m`):** mulai dari tanah lapang pinggir trotoar tempat menaruh `Gerobak Bakso Tier 1` dan kursi plastik, yang nantinya bisa dibangunkan/dibuka menjadi `Ruko` permanen berpintu *rolling door* (`Garage Door`).
2. **Rumah Pribadi Pemain (`Rumah Player` di `X = -89,6, Z = 11,3`, luas pagar `51,5 m × 44,2 m`):** rumah tinggal utuh berisi 7 ruang (`LivingRoom`, `Bedroom 1`, `Bedroom 2`, `Kitchen`, `Kamar Mandi`, `Gudang`, `Taman`) yang ruangannya dibuka bertahap (`rumahUnlock-Bedroom/Kitchen/Gudang/Garden`) untuk menyimpan stok ekstra, mendekorasi perabot rumah tangga (kasur, kulkas, kompor, kloset jongkok/duduk, sofa), dan **tidur malam hari**.
3. **20+ Ruko, Warung, & Fasilitas Kota:**
   - **Suplai Harian:** `Warung Mak` (`X = -19,2, Z = 3,2`, jual minuman botol/kaleng tepat di dekat lapak), `Toko Bahan / Supermarket` (`X = -21,3, Z = 38,0`, rak daging bakso, mie bihun, sayur, cabai, bawang goreng, kulkas minuman), `Pasar` (`X = -21,1, Z = 18,1`), `Toko Eq Bakso` (`X = 0,5, Z = 18,1`), `Toko Serba Guna` (`X = 20,9, Z = -2,3`).
   - **Progres & Skill:** `Tempat Les` (`X = -34,4, Z = 17,1`, rak buku & CD peningkatan skill Tukang Bakso), `Toko Cat Gerobak` (`X = -52,7, Z = 17,7`), `Toko Cat` (`X = 57,3, Z = 3,7`), `Toko Kayu` (`X = 11,9, Z = 18,1`) + `Pengrajin Kayu` (`X = -18,0, Z = 59,7`), `Toko Bekas` (`X = 58,6, Z = -7,8`).
   - **Gaya Hidup & Hiburan:** `Toko Furniture`, `Toko Dekorasi`, `Toko Luxury` (gedung sudut 2 lantai berkaca), `Toko Langit-Langit`, `Toko Elektronik`, `Toko Tanaman`, `Toko Outdoor`, `Toko Baju`, `Toko Musik`, `Arcade` (buka malam `17:00 - 05:00`, berisi mesin balap, tembak-tembakan, roda keberuntungan), `Witch Store`, `Alien Lab / Scientist` (mesin pencampur resep), `Toko Black Market`, dan `Toko Easter Egg`.
   - **Pemerintahan & Ruang Publik:** `Taman Kota` (`68 m × 34 m` di `Z = 52 .. 85 m`, berisi `Tugu Bebek`, 2 `WC Umum`, 2 `Vending Machine`, bangku piknik, jalan setapak batu, hamparan bunga, dan 5 petak kebun `LandGroup` 3×3 untuk bertani bahan bakso!), `Kantor Walikota`, serta `Kantor Polisi & Penjara`.

#### Cara Tepi Map Ditutup
*Bakso Simulator* menyempurnakan teknik penutupan tepi peta menjadi **3 lapis kedalaman visual**:
1. **Gerbang Barikade Jalan (`Portal_Jalan1` ×6 titik di ujung-ujung jalan raya `X = ±43..54 m`, `Z = -16, +38, +106 m`):** aspal jalan utama tetap digambar lurus menembus batas, tetapi dipalang rambu/portal sehingga mata pemain merasa jalan raya terus nyambung ke kecamatan sebelah, bukan berhenti mendadak jadi rumput.
2. **Sabuk Gedung Latar Berlapis (`Filler Belakang`: ratusan fasad `Filler Two Floor`, `Filler Three Floor`, `Filler Roof 1/2`, dan `Rumah Filler`):** di belakang barisan ruko jalan utama dan di luar `World Border`, disusun 2–3 baris siluet rumah/ruko bertingkat dengan variasi atap dan ketinggian.
3. **Kabut Atmosfer (`RenderSettings.Fog = True`, `Mode = Exp2`, `Density = 0,02`):** memudarkan baris bangunan `Filler` paling belakang secara halus, tetap **`0` Unity Terrain**, ringan di GPU mobile, dan nol celah tanah kosong dari sudut jalan mana pun.

#### Kepadatan Dekorasi
- Sangat padat: `17.859` GameObjects dan `3.327` MeshRenderers di `level1` (+ `~1.100` MeshRenderers tambahan di sub-scene `level2..12`).
- Di dalam satu ruko `Toko Bahan` berukuran `7,5 × 9,9 m` saja terdapat `427` node (puluhan kemasan cabai, bawang goreng ber-LOD, bakso, serta 3 kulkas penuh puluhan kaleng minuman, susu, dan boba yang bisa dipungut fisik satu per satu).
- Di sepanjang jalan tersebar `68` titik `City Poster`, puluhan lampu jalan (`Lamp`), `Bola Batu Bakso` (bollard bulat pembatas trotoar khas kota Indonesia), `Telpon Umum`, `Bulletin Board`, `Pot Tanaman`, dan `Tong Sampah`.

---

### 2. Loop Gameplay *Bakso Simulator*: Menit 0–1, Menit 1–10, dan Jam Pertama

- **Menit 0–1 (Langsung Jualan Tanpa Modal Ribet: `story0-1` s/d `story0-3`):**
  - Pemain disambut sahabat lamanya, si **Tukang Bakso** (mantan korban tipu muslihat `Majek` dari cerita *Warnet Life*), dengan pembagian peran jelas: *"Kamu yang fokus urusin sisi bisnis dan aku yang fokus masak baksonya."*
  - Tidak disuruh belanja jauh dulu: bahan awal sudah disediakan di dekat gerobak (`story0-2`: *"Nah ini ada stok-stok bahan bakso. Tolong dimasukkan ke dalam gerobak ya"*). Pemain memungut bahan, memasukkannya ke `Gerobak Bakso Tier 1`, lalu menaruh meja & kursi plastik pertama di petak tanah (`story0-3`).
  - Pelanggan pertama (`Kismin` / `Reguler`) langsung datang duduk, Tukang Bakso memasak otomatis dengan suara ketukan mangkok & kepulan uap (`Cooking Particles`), pelanggan makan `Bakso Original` (**reward pertama `Lp 30.000` per mangkok**) dan meninggalkan uang.

- **Menit 1–10 (Tur Kampung Terpandu `story0-4..12`, Upsell Minuman, & Upgrade Pertama):**
  - Pemain membuka **Tablet** (`story0-4`) untuk mengenal aplikasi Rating & Profil Pelanggan (tiap tipe pelanggan punya menu favorit, kesabaran tunggu, kecepatan makan, dan budget minuman).
  - Sambil Tukang Bakso terus melayani pembeli di gerobak, pemain diajak jalan kaki pendek mengelilingi blok terdekat:
    - Mampir ke **Warung Mak** di sebelah lapak (`story0-5`) untuk beli minuman murah (`Qamua/Akua` `Lp 3.000`, `Teh Dodol` `Lp 4.000`, `Colang-Caling` `Lp 6.000`) lalu memberikannya ke pelanggan yang sedang antre/duduk agar kesabarannya bertambah dan mereka membayar berkali lipat harga minuman.
    - Belanja stok ulang di **Supermarket / Toko Bahan** (`story0-6`: `Mie` `Lp 15.000`, `Bumbu` `Lp 15.000`, `Sayur` `Lp 17.500`, `Cabe` `Lp 20.000`, `Daging Bakso` `Lp 30.000`, `Gas Elpiji` `Lp 50.000`).
  - **Upgrade pertama (menit ke-3 s/d ke-8):** membeli **kursi & meja plastik tambahan** (`mejaUnlock-1/2`, `Lp 1.000+` / toko perlengkapan `story0-7`) supaya kapasitas duduk naik dari 1–2 orang menjadi 4–6 orang sekaligus, membeli toples **`Kerupuk` & `Pangsit Goreng`** (`story0-11`) untuk ditaruh di atas meja demi bonus bayaran otomatis per pelanggan, serta membeli buku skill pertama di **Tempat Les** (`story0-8`: `Cooking Speed Tier 1` / `Max Rating Tier 1`).

- **Jam Pertama (Siklus Siang–Malam, Bertani di Taman, Menu Viral, & Keamanan Lapak):**
  - Saat jam permainan menyentuh malam, gangguan berganti dari **Lalat** & **Pencuri kursi/gerobak** menjadi **Hantu/Pocong** (yang bisa membuat Tukang Bakso ketakutan lari ke `Tukang Bakso Kabur Ada Pocong Pos`). Pemain pulang ke **`Rumah Player`** untuk menyimpan stok di gudang dan **tidur di kasur** menyambut hari berikutnya (atau begadang setelah upgrade `End Work Hour` & menjelajah `Arcade` malam).
  - Dalam 60 menit pertama pemain sudah: membuka resep baru (`Bakso Bakso` `Lp 45.000`, `Bakso Vegetarian` `Lp 50.000`, `Mie Bakso` `Lp 55.000`, `Bakso Pedas` `Lp 60.000`, `Bakso Tahu` `Lp 85.000`), memanfaatkan berita **`TrendingData` (Menu Lagi Viral)** yang melipatgandakan harga jual menu tertentu, membuka petak kebun `LandGroup` pertama (`Lp 50.000`) di Taman Kota untuk menanam cabai/sawi/bibit bakso sendiri, memasang `Obat Lalat` (`Lp 50.000`), serta menyelesaikan quest `Satpam1/2` untuk menggaji Satpam **`Sasa`** (`Lp 5.000/hari`) agar gerobak tidak dicolong saat pemain pergi belanja atau menjalankan `Story Chapter 1`.

---

### 3. Enam Sistem Utama *Bakso Simulator*

1. **Ekonomi Berlapis & Dinamis:**
   - **11 Resep Menu (`MenuMakananData`):** dari `Bakso Original` (`Lp 30.000`) hingga `Bakso Horror` (`Lp 166.666`), `Bakso Mahal` (`Lp 200.000`), dan `Bakso Sultan` (`Lp 400.000`), masing-masing mengonsumsi kombinasi stok daging, mie, sayur, cabai, bumbu, tahu, micin, serta `Gas Elpiji`.
   - **4 Pengali Margin Pintar:** (a) upsell minuman botol/boba; (b) camilan meja (`Kerupuk` + `Pangsit Goreng`, maksimal 1 per pelanggan); (c) **Berita Viral (`TrendingData`)** ala FoodTube/sosmed yang menaikkan harga menu trending beberapa kali lipat; (d) panen bahan gratis dari kebun taman (`My Plant`) dan belanja paket bundel via `Shoppedialapak` atau kurir `OjekApp / GoBakso`.
   - **Pengeluaran:** restock bahan & gas, buku skill `Tempat Les`, baterai robot (`Lp 50.000`), obat nyamuk/lalat & lilin pengusir hantu, gaji harian karyawan, perluasan `Ruko`, dan pembukaan kamar `Rumah Player`.
2. **Karyawan & Partner (`GajiData` + `Tempat Les`):**
   - **Tukang Bakso (Partner Inti):** tidak digaji harian biasa, melainkan di-upgrade kemampuannya lewat buku & CD di `Tempat Les` (`Cook Speed` 20 tier, `Max Rating` 13 tier, `Walking Speed` 10 tier, `Working Hour` 10 tier) + kapasitas `Gerobak` (40 tier) dan `Gas` (20 tier).
   - **Satpam `Sasa` (`Gaji Lp 5.000`):** direkrut setelah menghajar pencuri & membelikan pentungan; menjaga perabot dan gerobak dari maling.
   - **Musisi Jalanan `Slaf` (`Gaji Lp 3.000`):** mengamen di dekat meja makan untuk **menambah kesabaran tunggu dan rating pelanggan** (kalau tidak dibayar: *"Tanpa uang, suara gitarku jelek"*).
   - **Robot Pelayan Minuman `S.O-Rob` (`Gaji perawatan Lp 2.500`):** mengantar minuman otomatis ke meja pelanggan, tetapi tetap butuh **diisi stok minuman manual** dan **baterai** supaya tidak mati di tengah jam ramai.
3. **Quest Warga:**
   - **5 Babak Cerita (`Story Chapter 0..4`)** dengan investigasi misteri kota (tanya jawab bercabang ke warga, cari jejak kaki/surat, masuk `Kantor Walikota` & `Kantor Polisi`, sampai intrik konspirasi bakso kota), ditambah **12+ Side Quest Spesialis** (`Emak Warung`, `Tukang Kayu`, `Tempat Les`, `Dekor`, `Elektronik`, `Musisi`, `RobotDrink`, `BlackMarket`, `Walikota Bocah / Achievement`, `Hantu Merah`, `Bakso Horror`) dan `Repeatable Quest` harian.
4. **Gangguan & Komedi:**
   - **Maling Perabot (`ThiefNPCScript`):** mengendap mengambil kursi/meja/toples (*"Hehehe... Barang bagus nih!"*).
   - **Maling Gerobak (`ThiefGerobakNPCScript`):** puncak komedi slapstick game ini: maling bisa **mengangkat dan membawa kabur seluruh gerobak bakso keliling jalan kota** (*"Tolong! Gerobaknya dicolong!"*) sementara Tukang Bakso bengong kalau pemain/satpam tidak mengejar!
   - **Kerumunan Lalat (`LalatNPCScript`):** berdengung *NGUUUNG...* di kepala pelanggan dan menjatuhkan rating bintang; diusir dengan tepukan atau otomatis lewat aura `Obat Lalat`.
   - **Bocil Berisik (`BocilGangguSystem`):** teriak *"BANG BAKSO DONG!"* mengganggu ketenangan warung.
   - **Malam Hari (`PocongSystem`, `Hantu`, `Tuyul`):** Pocong muncul menakuti pembeli dan harus dipungut lalu dilempar balik ke halaman Rumah Angker, atau ditangkal otomatis dengan memasang `Lilin Suci / Pengusir Hantu`.
5. **Dekorasi dengan Aturan Anti-Spam:**
   - Aturan desain yang sangat cerdas di `Guidebook`: **dekorasi meja memberi bonus rating hanya jika tipenya berbeda-beda; menumpuk 3 dekorasi bertipe sama di satu meja TIDAK menambah bonus**. Ini mencegah pemain melakukan spam satu item murah demi farming rating, sekaligus mendorong variasi visual meja.
   - Kustomisasi mencakup: 19+ motif `Cat Gerobak`, cat dinding/lantai ruko, hiasan plafon (`Lonceng Bakso`, `Bakso Gantung`), radio musik (`RadioItemAura`), pagar & tanaman hias, baju Tukang Bakso, serta perabotan lengkap `Rumah Player`.
6. **Progres Visual Usaha:**
   - Dari gerobak kayu sederhana (`Tier 1`) dengan 2 bangku plastik merah/biru di tanah pinggir jalan -> `Gerobak Tier 2` & `Tier 3` penuh tumpukan stok daging, mie, tahu, bawang goreng, dan tabung elpiji -> tenda/lahan penuh meja berhias tempat sendok, tisu, kerupuk, radio, pengamen gitar, dan robot minuman -> akhirnya naik kelas menjadi **`Ruko` Bakso permanen** ber-rolling door, berlampu terang, berplafon dekoratif, dengan rumah pribadi 7 kamar yang penuh koleksi trofi.

---

## BAGIAN C: Bedah "Rasa Kampung Indonesia" (Apa yang Bikin Hidup?)

Dari pembedahan objek 3D, tekstur poster, audio, dan dialog di kedua APK, rasa "Indonesia banget" milik Akhir Pekan Studio **bukan datang dari bangunan megah**, melainkan dari **lapisan kekacauan kecil sehari-hari yang akrab di mata orang Indonesia**:

1. **Tempelan Tembok & Tiang yang "Nakal tapi Nyata":** di `Bakso Simulator` ada `68` titik poster jalanan yang didominasi stiker **`Sedot WC`** tertempel miring di tembok gang dan tiang, brosur wifi **`IndieGo`**, selebaran laundry **`Cleanclong`**, dan poster **`Wanted`** buronan kota. Tembok luar ruko juga punya decal **`Tembok Retak`** dan **`Tembok Bolong`**, tidak mulus steril seperti maket arsitek.
2. **Properti Kaki Lima & Rumah Tangga Ikonik:** kursi plastik bakso tanpa sandaran (`Kursi Santuy / Kursi Bakso`), tabung **`Gas Elpiji`** melon di samping gerobak, toples kerupuk & pangsit di meja, tempat sendok plastik & tisu meja, kulkas kaca minuman dingin berisi teh kemasan (`Teh Bulat/Dodol`), air mineral (`Akua/Qamua`), kloset jongkok keramik, meja takjil sore & anyaman ketupat gantung, sampai gerobak kayu dan kaleng cat tumpuk di bengkel `Toko Kayu`.
3. **Ekosistem Usaha Kampung yang Saling Terhubung Secara Fisik:** pemain tidak sekadar buka menu UI abstrak untuk semua hal; kalau beli paket online harus jalan kaki ambil kardus ke ruko kurir, kalau butuh es teh di awal harus lari ke `Warung Mak` sebelah, kalau mau jual barang rongsok harus ke `Toko Bekas`, kalau di taman ada `WC Umum`, `Vending Machine`, dan `Papan Pengumuman Warga` (`Bulletin Board`).
4. **Sosok Sosial Khas Lingkungan RT/RW:** ada **Satpam komplek** duduk jaga di dekat pintu, **Emak-emak bersendal** yang ditakuti bocil SMP bolos, **Teknisi internet** yang suka *mangkal* dulu sebelum dipanggil benerin router, **Tukang listrik** kampung, **Pengamen gitar**, **Ojek online** mangkal di pinggir jalan, sampai **Preman** nongkrong di mulut gang sempit.
5. **Audio Lingkungan & Umpan Balik Komedi:** bunyi ketukan mangkok bakso, dengung lalat `NGUUUNG`, bunyi saklar listrik jeglek (`Power_Out`), petir & hujan (`Rain`, `Thunder`), suara lari panik, sampai jingle radio warung (`Radio_Loop`).
6. **Bahasa Tongkrongan Santai Tanpa Kaku:** semua teks UI dan dialog memakai bahasa lisan sehari-hari (*"Benerin listrik sendiri dulu dong!"*, *"Uang lu ga cukup woi"*, *"Belom waktunya tidur woi"*, *"Jangan lupa gaji saya ya"*), bukan bahasa baku buku teks atau terjemahan mesin.

---

## BAGIAN D: Batas Orisinalitas & Adaptasi Single-Player ke Multiplayer Roblox

### 1. Yang TIDAK Boleh Kita Tiru (Identitas & IP Akhir Pekan Studio + Kepatuhan Roblox)

| Elemen di Warnet Life / Bakso Simulator | Alasan Dilarang Ditiru |
|---|---|
| Mata uang `Lp` (Lukito Points), `Sp` (Supiah), `Wp` | Identitas personal Andy Lukito / Akhir Pekan Studio. Kita wajib pakai **`Rp` (Rupiah)** murni sesuai kontrak ekonomi proyek. |
| Karakter, maskot, & cameo mereka (`Andy Lukito`, `Pak Majek`, `Bomby` manusia kepala bom, `S.O-Rob`, `Slaf`, `Sasa`, `Mas Axel`, `Mas Oce`, `Sarah`, `Aliong`, `Tugu Bebek`, cameo `Windah/Napos` & `MiawAug`) | IP karakter orisinal dan kolaborasi kreator milik Akhir Pekan Studio. Menciptakan tiruan nama/wujudnya akan terlihat menjiplak. |
| Nama parodi merek spesifik mereka (`IndieGO`, `Si Lambat`, `Shoppedialapak`, `Cleanclong`, `GoBakso`, `Teh Dodol`, `Qamua`) | Lelucon merek yang sudah melekat sebagai ciri khas semesta Akhir Pekan Studio. Kita harus punya kamus parodi PPOB sendiri. |
| Mekanik **menonjok/memukul bocil, pelanggan, atau maling pakai pentungan/sendal** | Selain terlalu identik dengan gaya slapstick mereka, kekerasan fisik terhadap karakter anak sekolah (`Bocil SD/SMP`) berisiko melanggar **Roblox Community Standards** (Child Endangerment / Violence) dan merusak rating umur semua kalangan (*All Ages / Kids*). |
| Gedung **Arcade Casino / Slot Machine / Wheel of Fortune taruhan uang** | Melanggar keras kebijakan **Roblox Simulated Gambling** (mesin slot/kasino dilarang keras di pengalaman ramah anak/remaja). |
| **Tidur di kasur untuk skip malam** & **cutscene cerita single-player yang menghapus barang/mengunci jalan** | Di server **multiplayer 6 pemain**, pemain A tidak bisa memaksa pemain B–F melewati malam, dan quest satu pemain tidak boleh menghapus objek atau memblokir jalan umum server. |

### 2. Bagaimana Kita Membangun Versi Orisinal Multiplayer untuk *Tycoon Loket PPOB*

Keunggulan terbesar kita yang **tidak dimiliki** *Warnet Life* maupun *Bakso Simulator* adalah **kehadiran 6 pemain nyata yang membuka usaha berdampingan di satu kampung yang sama**:

1. **Panggung Sosial Bundaran Kampung (6 Kavling Saling Terlihat):**
   - Di game single-player mereka, progres ruko hanya dilihat diri sendiri. Di *Tycoon Loket PPOB*, 6 kavling loket mengelilingi **Bundaran Alun-Alun Kampung**. Saat tetangga sebelah sudah punya papan nama neon menyala, kanopi rapi, AC outdoor berputar, antrean warga R15 ramai, dan bunyi printer dot-matrix *krrr-krrr-tek!* tanpa henti, pemain baru di kavling seberang langsung melihat target aspirasinya secara hidup tanpa perlu tutorial panjang.
2. **Siklus Waktu Kampung Sinkron (Tanpa Tidur Skip Malam):**
   - Ganti mekanik tidur single-player dengan **siklus Pagi -> Siang -> Sore -> Malam Kampung berdurasi ~12–14 menit nyata** yang mengubah *profil kebutuhan warga* dan *atmosfer visual*:
     - **Pagi:** ramai ibu-ibu rumah tangga beli Token Listrik & bayar Air Tirta sebelum masak; pasar & gerobak sayur aktif.
     - **Siang–Sore:** ramai pelajar & pekerja top-up Dompet Digital, pulsa, bayar cicilan/tagihan multi-bulan; gerobak jajanan mangkal di lapangan.
     - **Malam:** lampu jalan, lampu teras loket, dan pos ronda menyala hangat; bapak-bapak ronda beli paket data malam/voucher game, sambil muncul tantangan malam seperti **beban gardu listrik RT naik** (loket tanpa stabilizer/UPS harus cek saklar MCB belakang loket).
3. **Gangguan & Komedi Khas Loket PPOB (Tanpa Gebuk Fisik, 100% Relatable Indonesia):**
   - **Kertas Catatan IDPEL Lecek / Tulisan Ceker Ayam:** warga menyerahkan sobekan kardus/kertas kusut sehingga kasir harus teliti mengetik digit IDPEL di keypad/keyboard fisik.
   - **Bapak-Bapak Ngotot Minta Kasbon ("Catat di Buku Warung Dulu Ya Bos"):** pilihan komedi menolak halus atau kena tunda bayar.
   - **Gangguan Server Pusat / Sinyal Provider Drop:** indikator router loket berkedip merah; pemain harus menekan tombol *Reset Modem / Goyang Antena Penguat Sinyal* di loketnya (atau berkurang drastis frekuensinya setelah upgrade Router Fiber Kampung).
   - **Gardu Listrik RT Jeglek Saat Hujan Sore:** lampu loket redup, komputer kasir mati sementara sampai pemain menyalakan saklar MCB/UPS di dinding loket (atau otomatis aman bila sudah punya Genset/UPS Loket).
   - **Kertas Struk Printer Dot-Matrix Habis / Nyangkut (Paper Jam) & Kucing Kampung Tidur di Atas Printer Hangat:** pemain harus buka tutup printer/usap kucing kampung supaya struk 3D keluar lancar lagi.
   - **Uang Tunai Pecahan Besar ("Bayar Tagihan Rp22.500 Pakai Uang Rp100.000 Pagi-Pagi Buta"):** menguji ketangkasan hitung kembalian kasir dan ketersediaan uang receh di laci kasir (`Exchange Point` warung/bank kampung jadi relevan secara organik!).
4. **Kamus Parodi Kampung PPOB Orisinal Kita (100% Bebas Merek Asli & Bebas Plagiat Akhir Pekan):**
   - Layanan: **Token Setrum Nasional**, **Tagihan Air Tirta Kampung**, **Kuota & Pulsa Nusantara**, **DompetKilat Top-Up**, **KabelNet Rumahan**, **Iuran Sehat Bersama**.
   - Lingkungan sekitar: **Warung Kopi & Sembako Bu Tini**, **Fotocopy, Jilid & Laminating Berkah**, **Pangkas Rambut Madura / Rapi Jaya**, **Ekspedisi Kilat Kampung** (titip paket COD), **Musholla Al-Ikhlas**, **Balai Warga RT 04 / RW 02**, **Pos Ronda Kentongan**, serta tempelan tiang listrik khas: *"Sedot Limbah & Sumur Bor Pak Slamet"*, *"Les Calistung & Sempoa Bu Rini"*, *"Jasa Servis Kompor Gas & Kipas Panggilan"*, *"Kredit Panci & Kasur Busa Mingguan"*.
5. **Arsitektur Performa Multiplayer Mobile (Belajar dari Peringatan 500-Item Bakso Simulator):**
   - Di *Bakso Simulator*, menaruh >500 item fisik di satu sesi single-player saja sudah memunculkan peringatan lag. Di Roblox 6 pemain, **semua perabot loket wajib `Anchored = true` tanpa fisika jatuhan bebas**, **NPC antrean & warga ambient 100% dirender dan dianimasikan di Client (`0` Humanoid server)**, tanpa `SmoothTerrain` berat, `Workspace.StreamingEnabled = true` dengan `ModelStreamingMode = Persistent` hanya untuk 6 model `Plot_1..Plot_6`, sementara rumah warga luar, sawah, sungai, dan perbukitan di-stream keluar-masuk sesuai jarak kamera HP.

---

## BAGIAN E: Daftar Konkret 42 Elemen Wajib Peta Kampung *Tycoon Loket PPOB* (Urut Dampak Terbesar)

Daftar di bawah menerjemahkan temuan terukur dari *Warnet Life* (`~530 × 350 studs`) dan *Bakso Simulator* (`~530 × 500 studs` aktif + sabuk fasad latar) ke dalam rancangan peta multiplayer 6 plot kita (**area kampung aktif minimal `360 × 360 studs` + sabuk penutup cakrawala hingga `560 × 560 studs`**), diurutkan dari dampak visual & gameplay paling krusial:

### Tier 1: Fondasi Skala, Tata Ruang 6 Kavling, & Penutup Cakrawala (Dampak Tertinggi: Menentukan "Ini Dunia Utuh, Bukan Petak Kosong")
1. **Enam Kavling Loket Lega (`44 × 38 studs` per kavling, interior `38 × 26 × 15 studs`) Mengelilingi Bundaran Tengah:** jarak bersih antar-kavling dipisah jalan/gang sehingga kamera third-person Roblox tidak pernah mentok dinding dan semua 6 loket menghadap ke pusat keramaian pemain.
2. **Identitas Visual Berbeda di Tiap Kavling (`Plot_1` s/d `Plot_6`):** bedakan warna atap seng, belang kanopi terpal depan, lis keramik bawah, dan nama plang default (Zamrud, Biru Samudra, Terakota, Kuning Kunyit, Jati Oranye, Ungu Tua) supaya dari Bundaran pemain langsung mengenali loketnya dan loket tetangga dalam sekali lirik.
3. **Bundaran Alun-Alun Spawn Tengah Berpaving Batu (`diameter ~36 studs`):** pohon beringin rindang di planter bata tengah, tiang bendera Merah Putih, bangku taman melingkar, pot tanaman, tempat sampah pilah, kanstin hitam-putih, dan 6 `Zebra Cross` langsung menuju teras tiap plot.
4. **Penutup Tepi Peta 3 Lapis 360 Derajat (Nol Lapang Hijau Polos):** tiru teknik `Bakso Simulator` versi kampung Indonesia: lapis 1: barisan rumah warga, rumpun bambu/pisang, dan pohon ketapang/beringin rapat di radius `175 - 215 studs`; lapis 2: dua cincin perbukitan hijau bertumpuk (`staggered hills`) di radius `245 - 325 studs`; lapis 3: `Atmosphere` tipis hangat (`Density ~0,28 - 0,30`, `Haze ~1,25`) yang membaurkan kaki bukit dengan langit.
5. **Empat Gapura Kampung + Portal Ujung Jalan Raya:** gapura bata/cat merah-putih bertuliskan *"SELAMAT DATANG WARGA RT 04 / RW 02"* di jalan masuk utama, sementara aspal jalan tetap memanjang sedikit melewati gapura lalu berbelok/tertutup pepohonan dan portal rambu supaya dunia terasa berlanjut ke desa sebelah.
6. **Jaringan Jalan Dua Hirarki (Jalan Aspal Utama + 6–7 Gang Paving Sempit):** jalan utama selebar `14 - 18 studs` dengan marka putus-putus putih untuk lingkar loket, bercabang ke **gang warga berpaving blok selebar `7,5 - 8,5 studs`** yang berkelok/memotong blok perumahan supaya eksplorasi kampung punya sudut-sudut kejutan.
7. **Selokan Air Beton di Tepi Jalan + Jembatan Masuk Beton (`JembatanSelokan`) di Tiap Pintu Ruko/Rumah:** detail super khas Indonesia yang memisahkan aspal jalan dari halaman ruko/rumah dan menghilangkan kesan bangunan "nempel langsung di karpet rumput".
8. **Sungai / Kali Kampung Berair Jernih-Kehijauan + 2 Jembatan Kayu/Batu Melengkung:** membelah sisi timur kampung dengan tanggul batu kali, rumpun pohon pisang di bantaran sungai, dan ramp collider halus agar pemain & warga R15 bisa menyeberang mulus ke area sawah.
9. **Petak Sawah Bertingkat + Pematang Tanah + Saung Bambu Petani di Tepi Timur:** 6–8 petak sawah berair hijau zaitun (hindari pantulan langit putih silau) dengan barisan rumpun padi hijau cerah dan gubuk kayu tempat petani berteduh, memberi kontras ruang alami sebelum kaki bukit.

### Tier 2: Landmark Komunitas & Niaga Tetangga (Bikin Kampung Punya Fungsi & Cerita)
10. **Musholla Kampung (`Musholla Al-Ikhlas`):** kubah hijau/keemasan lembut (tanpa lampu neon menyilaukan), serambi lengkung, tempat wudhu keramik, **Bedug & Kentongan kayu** di serambi, rak sandal jamaah, dan papan nama musholla di tepi Gang Masjid.
11. **Warung Kopi & Sembako (`Warung Bu Tini`) di Sudut Dekat Plot:** etalase/rak sembako penuh kemasan, bangku kayu panjang tempat warga ngopi, kompor gas meja, termos air panas, teko blirik, gentong air, rencengan saset gantung, dan titik penukaran uang receh/istirahat sosial.
12. **Pos Ronda Utama RT 04 + Poskamling Gang Barat:** bangunan kayu panggung terbuka beratap limasan dengan **kentongan bambu gantung**, papan `Jadwal Ronda Malam Minggu-Sabtu`, TV tabung kecil jadul, kursi rotan/bangku panjang, dan termos kopi malam.
13. **Ruko Fotocopy, Jilid & Laundry Tetangga:** kanopi spanduk biru-kuning khas tempat fotocopy Indonesia, tumpukan kertas, mesin pres/meja etalase depan, dan motor bebek/matic parkir miring di terasnya.
14. **Deret Ruko Kelontong 24 Jam & Pangkas Rambut Kampung:** pintu *rolling door* besi warna-warni, tiang ulir merah-putih-biru pangkas rambut, rak dagangan, dan bangku tunggu depan teras.
15. **Balai Warga / Pendopo Joglo RT 04 RW 02:** atap limasan bertingkat dengan tiang kayu jati, lantai keramik, bendera Merah Putih, `Papan Pengumuman Warga`, jam dinding bandul, meja rapat pengurus RT, dan tumpukan kursi lipat/plastik.
16. **Lapangan Bulutangkis / Voli Warga Berlapis Cat Hijau-Merah Bata:** garis lapangan putih tegas, net bulutangkis, bangku penonton kayu di pinggir, deretan *umbul-umbul* kain warna-warni, dan pohon peneduh tempat gerobak jajanan mangkal.
17. **18–24 Rumah Warga Beragam (Anti Copy-Paste Identik):** kombinasikan minimal 5–6 arsitektur berbeda (rumah kampung halaman berpagar, rumah atap pelana sederhana, rumah teras kanopi carport, **rumah tingkat 2 berbalkon**, serta **rumah kontrakan petak 3 pintu**) dengan 8 variasi warna cat dinding (krem, kuning gading, hijau muda, salem, biru pucat, bata ekspos) dan warna genteng berbeda.

### Tier 3: Kehidupan Warga R15, Jaringan Kabel, & "Kekacauan Kecil" Khas Indonesia (Pembeda Peta Hidup vs Peta Mati)
18. **Minimal 14–18 Warga Ambient R15 Beraktivitas (100% Client-Animated):** jangan berdiri kaku seperti patung; bagi menjadi warga duduk ngobrol di Pos Ronda, warga ngopi di bangku Warung Bu Tini, pedagang menunggu Gerobak Bakso di tepi lapangan, jamaah di halaman Musholla, serta **4–6 warga berjalan kaki menyusuri gang & jembatan sungai** (termasuk ibu-ibu berdaster/berhijab menenteng tas belanjaan pasar dan bapak berpeci).
19. **Label Warga Ambient Super Bersih (Tanpa Balon Teks Menutup Layar):** warga ambient cukup tanpa label atau tag peran mikro jarak dekat (`<= 12 studs`), sedangkan pelanggan antrean loket memakai pill 1 baris (`MaxDistance = 28`, `AlwaysOnTop = false`) dengan jarak antre `>= 4,5 studs`.
20. **18–22 Tiang Listrik Beton/Besi dengan Kabel Hitam Melengkung (`Sagging Overhead Wires`) & Lampu Jalan Hangat:** bentangkan kabel antar-tiang menyusuri jalan utama dan mulut gang; di malam/sore hari lampu jalan memancarkan cahaya kuning hangat ber-`Range` hemat (`<= 18 studs`, `Brightness <= 0,45` agar tidak membakar layar putih).
21. **Tempelan Brosur & Stiker Tiang/Tembok Kampung (15–25 Titik):** selebaran kecil miring di tiang listrik dan tembok sudut gang (*"Sumur Bor & Sedot Limbah"*, *"Les Privat Calistung"*, *"Servis Kipas & Kompor"*, *"Dicari Kucing Oren Hilang"*): detail murah part yang langsung menghidupkan skala mata pemain seperti `City Poster` di *Bakso Simulator*.
22. **Dua Gerobak Jajanan Keliling (`Gerobak Bakso / Mie Ayam`) + Bangku Plastik Merah-Biru:** satu mangkal di pinggir Lapangan Warga dan satu di dekat deret ruko pasar, lengkap dengan panci kuah, botol kecap-saus, dan warga yang duduk makan.
23. **Jemuran Baju Warna-Warni & Toren Air Oranye di Rumah Warga:** jemuran pakaian di halaman samping/balkon lantai 2 dan **toren air silinder oranye terang** di menara belakang rumah warga: siluet atap kampung Indonesia yang langsung dikenali dari pandangan jauh maupun aerial.
24. **Perabot Teras Rumah Warga yang Bercerita:** kursi & meja rotan kaca di beranda, mesin jahit kaki jadul di teras kontrakan, rak piring, sangkar burung gantung di bawah talang atap, sandal terlepas di keset pintu, dan pot tanaman lidah mertua/kuping gajah.
25. **Motor Parkir Miring di Depan Ruko, Warung, dan Rumah Warga (8–12 Titik):** motor warga terparkir alami (sedikit serong, tidak sejajar militer) di depan loket, fotocopy, warung, dan carport rumah.
26. **Tabung Gas Melon Hijau Muda, Galon Air Biru, & Keranjang Sampah Bambu/Ban Bekas:** tersebar di samping warung, dapur belakang rumah, dan sudut gang warga.
27. **Papan Nama Gang, Plang Ketua RT, & Portal Besi Hitam-Kuning:** plang kecil di mulut gang (*"GG. MASJID"*, *"GG. MAWAR"*, *"GG. MELATI"*, *"TAMU HARAP LAPOR 1x24 JAM"*, *"HATI-HATI BANYAK ANAK KECIL"*) plus portal besi pipa hitam-kuning di mulut gang perumahan.
28. **Bollard Pembatas Trotoar & Kanstin Cat Hitam-Putih:** patok pendek pembatas trotoar bundaran/pertigaan dan batu tepi jalan bercat belang hitam-putih khas jalan kelurahan Indonesia.
29. **Variasi Tekstur Tanah & Transisi Halus (Tanpa Z-Fighting):** aspal jalan utama, paving blok abu-terakota di gang & bundaran, keramik bersih di lantai dalam loket, tanah kebun/pematang di tepi sungai, serta offset tinggi minimal `0,02 studs` di setiap pertemuan bidang agar tidak pernah berkedip (*flicker*) di GPU HP.
30. **Kebun Pekarangan Barat (Pohon Pisang Berbuah, Bedeng Sayur/Singkong, Pagar Bambu):** menutup sisi belakang deret rumah barat sebelum menyatu ke garis pepohonan tepi peta.

### Tier 4: Detail Interior Loket, Progres Visual Usaha, & Audio Atmosfer Kampung (Pengunci Retensi Gameplay)
31. **Minimal 12 Properti Bercerita di Tiap Kavling Loket:** meja kasir kayu/HPL, kursi operator, PC kasir, **printer dot-matrix dengan kertas struk 3D berdiri dua sisi yang terekstrusi naik saat cetak**, kipas angin berdiri/dinding, kalender dinding bulanan Indonesia, poster daftar layanan PPOB, jam dinding, galon dispenser, keset *"SELAMAT DATANG"*, tempat sampah kecil, dan kursi plastik tunggu pelanggan di teras teduh.
32. **Kaca Loket & Bukaan Pelayanan yang Jelas memisahkan Zona Kasir vs Zona Pelanggan:** menegaskan secara visual kenapa aturan validasi server mengharuskan pemilik melayani dari **belakang meja kasir loketnya sendiri**, bukan dari jalanan atau loket orang lain.
33. **Progres Visual Kavling yang Terlihat dari Seberang Bundaran:** saat pemain membeli upgrade (`sign_level`, `pc_level`, `printer_level`, kursi tunggu, pendingin ruangan, perluasan bangunan), perubahannya langsung tampak mencolok dari jalan umum sehingga memicu rasa bangga dan kompetisi sehat antar 6 pemain.
34. **Pencahayaan Pagi/Siang Cerah Hangat + Lampu Teras/Jalan Hangat:** `ClockTime` pagi-siang cerah (`~9,5 - 10,5`), bayangan lembut, `EnvironmentDiffuseScale` & `SpecularScale` seimbang agar permukaan keramik/kaca tidak kusam, dan interior berlampu plafon lembut (`Brightness <= 0,35`, tidak *burn white*).
35. **Titik Tukar Uang Receh / ATM-Bank Kampung Mikro (`ExchangePoint`) yang Menyatu dengan Bangunan Kampung:** bukan kotak melayang, melainkan loket kas/mesin ATM kampung atau meja tukar receh di Warung/Koperasi Balai RT yang punya alasan naratif ada di sana.
36. **Papan Pengumuman Warga / Mading Kampung di Balai RT & Bundaran:** tempat alami untuk menampilkan info update mendatang, tips kasir, atau leaderboard loket terlaris server tanpa merusak imersi dengan popup UI penuh layar.
37. **Rumpun Pohon Peneduh Berlapis Tinggi-Rendah (45–60 Pohon Ringan Low-Poly):** padukan pohon beringin besar di titik fokal (Bundaran, Lapangan, Musholla), pohon ketapang/mangga sedang di halaman rumah, pohon pisang di tepi kali/kebun, dan semak pendek di sudut pagar agar siluet vertikal kampung kaya dan tidak rata.
38. **Kucing Kampung & Ayam Pekarangan Ringan (Opsional Client-Only Ambient):** 2–3 kucing tidur di teras hangat warung/loket atau ayam mematuk di kebun pinggir gang sebagai detail kejutan kecil tanpa beban jaringan server.
39. **Lapisan Suara Lingkungan Spasial Ringan (`AudioPlayer` / `Sound` Berjarak Pendek):** kicau burung pagi & angin daun halus di bundaran/taman, gemericik air sungai saat menyeberang jembatan kayu, radio dangdut/keroncong pelan di Warung Bu Tini, serta bunyi khas *krrr-tek-tek!* printer dot-matrix dan laci uang di dalam loket.
40. **Rambu Arah Kayu di Bundaran Tengah Menunjuk 6 Kavling & Landmark:** papan penunjuk arah bergaya kampung (*"Loket 1-2 Utara"*, *"Musholla & Lapangan"*, *"Sungai & Sawah"*, *"Balai RT"*) agar pemain baru di detik ke-0 langsung paham orientasi peta tanpa tersesat.
41. **Kepatuhan Anggaran Performa Mobile (`StreamingEnabled` + `Persistent` Khusus 6 Plot):** jaga total part dekorasi menggunakan pengulangan mesh identik (*instancing*), matikan `CanCollide` & `CanQuery` pada seluruh daun/rumput/kabel/poster kecil, dan gunakan collider kotak kasar pada jembatan/tangga agar HP RAM rendah tetap mulus.
42. **Ruang Cadangan Terencana untuk Update Pasca-MVP ("Coming Soon" Organik di Dunia):** bangunan tersegel rapi seperti *Koperasi Desa / Kantor Pos Kampung* atau papan *"Segera Buka: Agen Paket Kampung"* yang membuat dunia terasa punya masa depan untuk update berikutnya tanpa membebani skop rilis MVP sekarang.
