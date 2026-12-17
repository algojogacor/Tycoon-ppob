# Revisi v1.1 — Update Keputusan (17 Des 2026 malam)

Dokumen ini memperbarui analisis v1.1 agent analis berdasarkan playtest
Milestone 1 dan keputusan Arya. Bila bertentangan, dokumen ini yang menang.

## Keputusan yang berubah
1. **Co-op shift BUKAN fitur rilis pertama.** Co-op adalah update setelah MVP.
   Rilis bertahap: MVP core loop + visual niat, lalu co-op, lalu
   Customerpedia/event/quest. Pemain harus punya alasan menunggu update.
2. **Asset-first, bukan kotak kode.** Bangunan/properti dari aset jadi
   Creator Store terkurasi (audit script, Disable Scripts, utamakan kreator
   terverifikasi). DevFallbackBuilder kotak-kotak hanya greybox sementara,
   bukan hasil akhir. Tujuan awal pivot: desain peta.
3. **NPC karakter Roblox beneran.** Rig R15 dari Rig Builder +
   HumanoidDescription (pakaian, wajah, hijab/peci/topi). Dilarang NPC
   balok Part polos. Label kebutuhan kecil, MaxDistance, tidak bertumpuk.
4. **Skala lega.** Loket M1 kekecilan. Kavling/interior minimal 1,8x,
   kamera tidak mentok dinding, antrean berjarak minimal 4 studs.
5. **Spawn bundaran tengah kampung** menghadap loket sendiri (Grow a Garden),
   jalan singkat sambil melihat loket tetangga. Tidak spawn terkunci di loket.

## Bug M1 yang wajib diperbaiki
- Input IDPEL menerima keyboard fisik termasuk numpad laptop.
- Melayani hanya dari belakang meja kasir loket sendiri; cek posisi/jarak
  divalidasi server. Di luar loket tidak bisa melayani.
- Label NPC kecil satu baris, tidak menutup layar.

## Yang tetap dari v1.1
FTUE pelanggan darurat <20 detik, drawer taktil satu panel <=38%,
kembalian taktil + permen darurat, gangguan fisik (gebrak monitor, printer
macet, MCB jeglek, penipu), karyawan bergaji, rebirth simpan QoL,
Customerpedia + Struk Emas, harga lokal 39-249 R$, regional pricing
tidak penting, judul SEO lokal, peta kompak, director pacing krisis,
tanda ISTIRAHAT untuk solo.

## Urutan baru
1. Pivot peta asset-first: 1 loket contoh niat + bundaran spawn + NPC R15.
2. Nilai visual; bila lolos, gandakan ke 6 kavling.
3. MVP: core loop enak, DataStore, monetisasi dasar, thumbnail/icon.
4. Update 1: co-op shift. Update 2: Customerpedia/event/quest.
