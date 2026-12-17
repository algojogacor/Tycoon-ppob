# AGENT_INSTRUCTIONS — Panduan Keras untuk Antigravity

Dokumen ini adalah kontrak kerja wajib bagi AI coding agent yang membangun **Tycoon Loket PPOB**. Patuhi seluruh poin di bawah sebelum menulis atau mengubah kode.

---

## 1. Batasan Mutlak (Hard Guardrails)
1. **Dilarang Publish:** Jangan pernah menjalankan publikasi ke Roblox atau mengubah status visibilitas experience tanpa persetujuan eksplisit Arya.
2. **Dilarang Ubah Harga Monetisasi:** Seluruh angka harga Game Pass / Developer Product di `MonetizationConfig.luau` berstatus **DRAFT**. Jangan ubah angka harga dan jangan membuat ID produk fiktif seolah aktif (biarkan `0` sampai Arya mengisi ID Creator Dashboard).
3. **Dilarang Merek/Logo Perusahaan Asli:**
   - Diperbolehkan menggunakan istilah umum layanan & standar pembayaran Indonesia: *token listrik*, *tagihan PLN*, *PDAM*, *BPJS*, *pulsa*, *paket data*, *transfer bank*, *e-wallet*, *QRIS*, *komisi*.
   - **Dilarang** memakai nama merek dagang, logo, atau identitas visual perusahaan swasta (misal: merek printer tertentu, jaringan minimarket asli, nama operator seluler asli, nama bank swasta, atau merek e-wallet asli).
   - Gunakan nama generik/lokal buatan: `Printer Dot Matrix 9-Pin`, `Minimarket Warga`, `SPBU Umum`, `Tukang Parkir`, `Pos Penukaran`, `Dompet Digital`, `Bank Nusantara`.
4. **Bahasa In-Game:** Semua teks UI, dialog NPC, notifikasi, nama *upgrade*, *quest*, dan toast wajib memakai **Bahasa Indonesia santai** yang natural (bukan terjemahan kaku dari bahasa Inggris).
5. **Anti AI-Slop (Visual vs Kode):**
   - AI agent **TIDAK BOLEH** membangun bangunan, meja, printer, AC, atau lingkungan 3D kompleks secara prosedural dengan `Instance.new("Part")` kotak-kotak abu-abu sebagai pengganti aset final.
   - AI agent **HARUS** mengikat logika `.luau` ke struktur *anchor*/*prefab* yang sudah didefinisikan di `docs/03_MAP_AND_STUDIO_CONTRACT.md`.
   - Untuk mode *greybox/testing* sebelum aset 3D lengkap tersedia di Studio, diperbolehkan membuat *fallback* **penanda minimal yang bersih & terisolasi** dalam satu modul `DevFallbackBuilder.luau` yang otomatis **nonaktif** (`ENABLE_DEV_FALLBACK = false` secara default di produksi) begitu model asli ditemukan di `Workspace` atau `ReplicatedStorage.Assets`.

---

## 2. Aturan Eksekusi Bertahap (Milestone Discipline)
- Kerjakan **satu Milestone per siklus** (mulai dari Milestone 1 di `docs/08_MILESTONES_AND_TEST_PLAN.md`).
- Jangan melompat ke fitur Milestone 3/4 (seperti event musiman, kode redeem, atau monetisasi aktif) sebelum Milestone 1 bebas *error* di Output Roblox Studio dan lolos *Definition of Done*.
- Setelah setiap Milestone, berikan laporan ringkas berisi:
  1. Daftar file `.luau` yang dibuat/diubah.
  2. Cara pengujian manual di Roblox Studio (1–2 pemain & emulator HP).
  3. Potensi *edge case* atau ketergantungan aset Studio yang masih perlu disiapkan manusia.

---

## 3. Standar Teknis Luau & Rojo
1. **Strict Typing:** Mulai file modul baru dengan `--!strict` bila memungkinkan, dan gunakan definisi tipe terpusat dari `ReplicatedStorage.Shared.Types`.
2. **Data-Driven:** Tidak boleh melakukan *hardcode* daftar layanan, nominal tagihan, harga *upgrade*, stok pecahan, teks *quest*, atau kode *redeem* di dalam *script* logika. Semua dibaca dari `src/shared/Config/*.luau`.
3. **Server-Authoritative Security:**
   - Server (`ServerScriptService.Server`) adalah satu-satunya sumber kebenaran untuk: saldo Rupiah (`cash`), stok uang pecahan kembalian (`drawerStock`), reputasi, daftar *upgrade*, status *Rebirth*, *quest*, kode *redeem*, dan kepemilikan *pass/product*.
   - Client **HANYA** mengirim niat aksi (`Request...`), bukan nilai hadiah, komisi, harga, atau jumlah uang yang harus ditambahkan.
   - Terapkan validasi **tipe data**, **state aktif transaksi**, **jarak/kepemilikan plot**, serta **rate limit (cooldown)** pada setiap `RemoteEvent` / `RemoteFunction`.
4. **DataStore Safety:**
   - Gunakan *session locking* (direkomendasikan library `ProfileStore` / `ProfileService`, atau implementasi lock dengan `UpdateAsync` + retry *exponential backoff* + `BindToClose`).
   - Wajib memiliki `SCHEMA_VERSION` dan fungsi migrasi untuk setiap perubahan struktur `PlayerData`.
5. **Performa 6 Pemain (Mobile-First):**
   - **Dilarang** memasang `Humanoid` penuh + `PathfindingService` untuk puluhan NPC antrean di *server*.
   - Server hanya menyimpan *state* antrean (ID, posisi node, timer kesabaran, transaksi) dan melakukan *broadcast* perubahan *state* secara ringan.
   - Client yang melakukan rendering *rig* NPC dari *object pool* dan menggerakkan mereka antar `QueueNode` memakai `TweenService` / interpolasi ringan.
6. **UI Responsif:**
   - Seluruh UI menggunakan `Scale` + `UIAspectRatioConstraint` / `UISizeConstraint` / `UIScale` / `UIListLayout` / `UIGridLayout`.
   - Tidak boleh memakai posisi pixel tetap (`Offset`) untuk tata letak utama.
   - Ukuran area sentuh tombol minimal setara **44x44 pt** untuk kenyamanan jempol di layar HP.
7. **Manajemen Koneksi & Memori:**
   - Bersihkan seluruh koneksi `RBXScriptConnection`, `Tween`, dan referensi pemain/NPC saat pemain keluar (`PlayerRemoving`) atau objek dihapus (gunakan pola `Maid`/`Trove`/`Janitor`).
   - Hindari `while true do` tanpa `task.wait()` dan hindari polling ketat di `Heartbeat` jika bisa memakai *event* atau *tick* interval terukur (misal `0.25s` untuk timer antrean).
8. **Zero Output Errors:** Tidak boleh ada `error`, `infinite yield possible`, atau *warning* berulang pada *Output* Roblox Studio selama sesi 10 menit.

---

## 4. Konvensi Penamaan & Struktur Kode
- **PascalCase:** Nama modul, layanan (`EconomyService`, `CustomerService`, `PrinterService`), tipe, folder.
- **camelCase:** Variabel lokal, fungsi pembantu, kunci field JSON/Lua data.
- **UPPER_SNAKE_CASE:** Konstanta global (`MAX_QUEUE_SLOTS`, `SCHEMA_VERSION`).
- **Satu tanggung jawab per modul:** Jangan menggabungkan UI, DataStore, dan logika antrean dalam satu file raksasa. Target ukuran modul ideal: 100–400 baris.
