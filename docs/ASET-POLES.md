# Aset polesan Tycoon Loket PPOB

Di sini, **buatan sendiri** berarti gambar, model, gerak, atau tata letak yang dibuat khusus lewat kode proyek. **Pakai ulang** berarti objek atau rekaman yang sudah ada sebelum polesan ini. Sebagian objek lama berasal dari Creator Store. [Inventaris lama](ASSET-LIST.md) mencatat riwayat impornya.

Sebagian besar detail baru muncul di sisi pemain saat game berjalan. Perbaikan pasar digarap langsung di peta. Kalau membuka salinan peta lama, ikuti [cara menerapkan ulang perbaikan pasar](#cara-menerapkan-ulang-perbaikan-pasar).

## HUD, pembuka, dan warga

| Bagian | Buatan sendiri | Pakai ulang |
| --- | --- | --- |
| [HUD](../src/client/UI/HUDController.luau) dan [tema](../src/client/UI/Theme.luau) | Palet kertas struk, hijau papan pembayaran, kuning spanduk, gerak tombol dan panel, penghitung saldo, serta [11 ikon dari bentuk geometris](../src/client/UI/LoketIcons.luau). | Font Roblox dan bunyi tombol dari [SoundBank](../src/shared/Config/SoundBank.luau). |
| [Pembuka](../src/client/OpeningController.luau) dan [sapaan](../src/client/UI/SapaWarga.luau) | Dialog, ajakan jadi pelanggan pertama, kenalan dengan tetangga, pasang spanduk, dan aturan kedatangan bertahap. | Tokoh memakai koleksi `ReplicatedStorage.Assets.Customers`, termasuk `ibu_token` untuk Bu Sari dan `warga_ronda` untuk Pak Darto. |
| [Rute pelanggan](../src/shared/CustomerRoute.luau) dan [label nama](../src/client/CustomerVisualController.luau) | Jalur masuk dan pulang dengan enam titik di ujung kampung, belokan, serta penataan nama dan layanan. | Jalan, gapura, plot, dan titik antre yang sudah ada. Rute ini tidak menyimulasikan alamat rumah setiap warga. |
| [Gerak R15](../src/client/NpcStride.luau) | Kaki dan tangan mengayun mengikuti jarak tempuh, badan ikut bergoyang, tinggi pijakan diperiksa di sekitar kaki. Gerak dihitung saat bermain tanpa unggahan klip jalan baru. | Rig proyek beserta sendi `Motor6D` atau `AnimationConstraint`. Data gerak duduk dan olahraga lama tetap dipakai. |
| [Pakaian](../src/client/WargaOutfit.luau) dan [payung](../src/client/Payung.luau) | Warna baju, saku, tepi tenun, bros, manset, dan payung empat pilihan warna dengan gagang, lis, delapan lekuk tepi serta gerak membuka. | Pakaian, batik, dan aksesori yang sudah menempel pada sebagian karakter. |

## Di meja kasir

[Kamera kasir](../src/client/CashierView.luau) memakai titik acuan meja lama. Saat mendekati loket sendiri, pemain melihat perangkat yang sama ketika berdiri dan saat duduk. Model PC dan printer lama disembunyikan secara lokal selama perangkat interaktif terpasang. Kamera dan pose baru berubah setelah pemain memilih Layani.

| Perangkat | Detail buatan sendiri |
| --- | --- |
| [PC](../src/client/UI/MejaPC.luau) | Monitor, penyangga aluminium, engsel, lampu status dan [layar pemeriksaan pesanan](../src/client/UI/CounterPCModal.luau) yang bisa disentuh. |
| [Laci uang](../src/client/UI/LaciTunai.luau) | Bingkai kayu, rel, aksen kuningan, tujuh pecahan uang fiktif bergambar gunung, matahari, rumah dan sawah, serta permen. Pola QR di [tahap bayar](../src/client/UI/PaymentModal.luau) hanya untuk simulasi, tanpa tautan pembayaran. |
| [Printer](../src/client/UI/PrinterLoket.luau) | Rol, LCD, tombol, ikon, kertas berlubang di tepi, dan gerak menyerahkan [struk](../src/client/UI/ReceiptModal.luau). Struk menampilkan layanan, nomor pelanggan tersamarkan, nominal, serta kembalian atau pembayaran QRIS. |

Nilai pecahan mengikuti [konfigurasi uang proyek](../src/shared/Config/DenominationsConfig.luau). Efek printer memakai [pengendali efek lama](../src/client/PrinterFXController.luau) dan rekaman di SoundBank. Contoh perangkat dalam inventaris lama adalah *Old Computer* karya divvilite (`5577580697`) dan *A Really Old Printer* karya ElderSquirrelsSkyrim (`484673127`).

## Waktu, cuaca, dan detail kampung

- [Interior loket](../src/client/InteriorLoket.luau) menambahkan nat keramik, ornamen wajik, gambar layanan dan cap RW 02 ke lantai serta papan poster yang sudah ada.
- [Kalender dan jam](../src/client/LoketCalendar.luau) memakai dudukan lama dengan desain kertas, lingkaran tanggal hari ini, jarum jam dan spanduk “Baru buka” buatan sendiri. [Tanggal WIB](../src/shared/Calendar.luau) menentukan kapan event bisa muncul. Gajian masuk rentang tanggal 1–5 dan tanggal tua mulai tanggal 25. Jam dinding dan jam menara mengikuti [siklus kampung](../src/server/WorldCycleService.luau).
- [Detail kampung](../src/client/KampungController.luau) memakai kipas, jemuran, rentengan kopi, pohon dan kolam lama. Tambahan khususnya meliputi gerak baling-baling, kain dan saset, daun beterbangan, selebaran di tiang, uap warung dan percikan air mancur. Asap dan percikan memakai tekstur bawaan Roblox `smoke_main.dds` dan `sparkles_main.dds`.
- [Cuaca dan cahaya](../src/client/KampungWeather.luau) menambahkan kabut pagi, warna senja serta pencahayaan malam pada jendela dan tiang lampu lama. Saat hujan, perubahan kilap permukaan dan gurat cahaya memberi kesan aspal basah. Pantulan ini tidak menggambar ulang objek di sekitar jalan.
- [Oyen](../src/client/KampungKitten.luau) dibuat dari bagian-bagian kecil dengan kalung hijau, gerak napas, kedutan dan dua tempat rebahan. Oyen menggantikan tampilan `Prop_KucingTidurMiaw` di dekat bundaran secara lokal. Model *Sleeping Cats* karya Samson2955 (`15854291420`) di teras lain tetap aset lama.

## Tujuh rekaman tambahan dari Creator Store

[AmbienceBank](../src/shared/Config/AmbienceBank.luau) menyimpan ID, judul, pembuat, durasi dan volume. [KampungAudio](../src/client/KampungAudio.luau) mengatur pemutaran sesuai cuaca dan jam kampung, termasuk mengecilkan musik saat azan magrib. Rekaman dibuat oleh kreator berikut.

| Suara | Judul dan ID | Kreator |
| --- | --- | --- |
| Hujan | [Rain-Seamless Loop · 5911952995](https://create.roblox.com/store/asset/5911952995) | F_ergy |
| Jangkrik | [Crickets Night 3 · 9112764573](https://create.roblox.com/store/asset/9112764573) | ProSoundEffects |
| Ayam | [rooster_crowing · 118653062220935](https://create.roblox.com/store/asset/118653062220935) | awolfem |
| Ayam | [Rooster crows · 127280157132588](https://create.roblox.com/store/asset/127280157132588) | Marker303a |
| Motor | [Scooter Accelerating Pass By 1 · 9114818466](https://create.roblox.com/store/asset/9114818466) | ProSoundEffects |
| Motor | [2 Stroke Enduro Motorcycle Pass By · 9125350170](https://create.roblox.com/store/asset/9125350170) | ProSoundEffects |
| Azan | [Adhan- Asian · 1836685881](https://create.roblox.com/store/asset/1836685881) | APMOfficial |

Pengaturan suara kampung dan efek visual bisa dimatikan terpisah selama sesi bermain. Pengecekan di Studio mencatat pemuatan dan durasi klip. Kualitas campuran suara di speaker HP dan izin pemakaian di tempat lain belum diverifikasi.

## Pasar Rakyat Kampung Harapan

[Peta awal](../tools/fase2_swarm/build_mega_kampung_04a_landmarks.luau) sudah punya empat lapak bergaris untuk sayur, buah, ikan dan bumbu. Tiga tenda *Low Poly Market Stall* karya ub_bey07 (`112639145977312`), satu *Market Stall Simple* karya xd_Anonymous909 (`137604415182055`) dan *Gerobak Mie Ayam* karya coolofcial1 (`81161007955441`) juga berasal dari impor lama. [Isi kios dan orang-orangnya](../tools/prepublish_audit/fix_03_lively_interiors.luau) dibuat terpisah dari tenda.

[Perbaikan pasar](../tools/polish/repair_market.luau) menyelaraskan arah tenda dan kios, meja, peti, tong, keranjang, papan harga, lampu serta tujuh karakter. Gerobak ikut digeser agar jalur dari gerbang selebar delapan stud tetap terbuka. Detail baru meliputi 18 bagian penyangga dan penggantung, enam lipatan kerudung pada dua karakter, serta penyesuaian ukuran huruf di 12 papan.

Lihat [pasar sebelum](bukti-poles/sebelum-pasar.jpg), [pasar sesudah](bukti-poles/sesudah-pasar.jpg), [lapak buah](bukti-poles/buah-pasar.jpg) dan [kios sembako](bukti-poles/sembako-pasar.jpg).

### Cara menerapkan ulang perbaikan pasar

1. Buka **salinan lokal peta kampung lengkap** di Roblox Studio. Hentikan Play agar Studio masuk mode Edit. Skrip ini mengubah objek peta dan tidak ikut dijalankan saat Rojo menyinkronkan kode game.
2. Di bawah `Workspace.Map.Environment`, pastikan ada `LandmarksKampung.PasarRakyatKampungHarapan`, `LandmarksKampung.GerobakMieAyamKampung` dan `HidupkanBangunan.Interior_PasarRakyat`. Periksa posisi `PlazaPasarRakyat` di dalam model pasar. Nilainya harus `(115, 0.15, 102)`.
3. Salin seluruh isi [repair_market.luau](../tools/polish/repair_market.luau) ke **Command Bar** Studio. Agar hasilnya muncul di Output, ganti baris terakhir di Command Bar dengan baris di bawah ini, lalu jalankan skrip satu kali. Jangan jalankan ulang pembuat peta atau interior lama karena bisa mengubah susunan yang mau diperbaiki.

   ```luau
   print(game:GetService("HttpService"):JSONEncode({ bagian = total, pengikat = #additions, periksa = issues }))
   ```

4. Periksa hasil JSON di Output. `bagian` menghitung bagian yang diperiksa, `pengikat` seharusnya 18 dan `periksa` seharusnya kosong.
5. Lihat dari gerbang, coba jalan di tengah lorong saat Play, lalu cek posisi penjual, pembeli, papan harga dan barang di bawah tenda. Hentikan Play dan simpan salinan lokal setelah hasilnya sesuai. Jika skrip berhenti atau ada temuan, cek nama objek dan tata letak di salinan tadi sebelum menyimpan.

Pada peta yang sama, skrip memakai atribut `PasarCFrameAsal` dan `PasarUkuranAsal` serta memakai kembali folder `PengikatPasar`. Menjalankannya lagi bisa menimpa penyesuaian posisi manual yang dibuat setelah perbaikan pertama.
