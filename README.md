# Tycoon Loket PPOB — Paket Spesifikasi Lengkap v1.0

**Pemilik Proyek:** Arya  
**Target Eksekusi:** AI Coding Agent (Antigravity) + Roblox Studio + Rojo (`.luau`)  
**Bahasa In-Game:** Bahasa Indonesia santai, autentik, istilah PPOB asli  
**Status:** Siap digunakan untuk eksekusi **Milestone 1**

---

## Tujuan Paket Ini
Repositori/arsip ini berisi seluruh spesifikasi desain game, tata letak peta & kontrak Studio, formula ekonomi, arsitektur Rojo/Luau, desain UI/UX & audio, strategi monetisasi, rencana eksekusi bertahap (Milestone 1–4), serta template tipe & konfigurasi `.luau` agar AI coding agent dapat memahami proyek secara utuh tanpa menebak-nebak.

## Urutan Baca Wajib untuk AI Agent
1. **`AGENT_INSTRUCTIONS.md`** — Aturan keras, batasan proyek, standar kode Luau, dan disiplin Milestone.
2. **`docs/01_PRD.md`** — Visi produk, target audiens, kriteria lulus playtest v1, dan batasan merek.
3. **`docs/02_GAMEPLAY_WORKFLOW.md`** — Alur transaksi lengkap (*state machine*): antrean, IDPEL, multi-tagihan, tunai/kembalian terbatas, tukar uang, QRIS, printer *dot matrix*, serah terima, serta gangguan (PC lemot, printer macet, keluh kesah).
4. **`docs/03_MAP_AND_STUDIO_CONTRACT.md`** — Tata letak dunia (6 *plot* pemain + area tukar uang) serta kontrak nama `Model`/`Part`/`Attachment`/`Attribute` di Roblox Studio.
5. **`docs/04_ECONOMY_AND_PROGRESSION.md`** — Matematika ekonomi, pemisahan modal kembalian vs komisi, kurva biaya *upgrade*, *anti-softlock*, cabang baru, dan *Rebirth*.
6. **`docs/05_TECHNICAL_ARCHITECTURE.md`** — Struktur folder Rojo, pemisahan *Server*/*Client*, optimasi NPC ringan, *DataStore* (*session locking*), kontrak `RemoteEvent`/`RemoteFunction`, dan keamanan server.
7. **`docs/06_UI_UX_AND_AUDIO.md`** — Desain HUD bergaya DOM responsif (*mobile-first*), layar interaksi PC/Kembalian/QRIS/Printer/Tukar Uang, arah warna & tipografi, serta daftar SFX/BGM.
8. **`docs/07_MONETIZATION_AND_LIVEOPS.md`** — Game Pass, Developer Product (*draft* harga menunggu keputusan Arya), mekanik *Auto-Collect*, *event* musiman, kode *redeem*, *badge*, *analytics*, dan *roadmap*.
9. **`docs/08_MILESTONES_AND_TEST_PLAN.md`** — Pembagian tugas Milestone 1–4, *Definition of Done*, dan daftar uji *playtest* 6 pemain.

## Struktur Arsip
```text
TycoonLoketPPOB_Specs_v1/
├── README.md
├── AGENT_INSTRUCTIONS.md
├── default.project.json          # Konfigurasi Rojo 7 (mengarah ke src/)
├── docs/
│   ├── 01_PRD.md
│   ├── 02_GAMEPLAY_WORKFLOW.md
│   ├── 03_MAP_AND_STUDIO_CONTRACT.md
│   ├── 04_ECONOMY_AND_PROGRESSION.md
│   ├── 05_TECHNICAL_ARCHITECTURE.md
│   ├── 06_UI_UX_AND_AUDIO.md
│   ├── 07_MONETIZATION_AND_LIVEOPS.md
│   └── 08_MILESTONES_AND_TEST_PLAN.md
└── templates/
    └── src/
        ├── shared/
        │   ├── Types.luau
        │   ├── RemotesContract.luau
        │   └── Config/
        │       ├── TransactionsConfig.luau
        │       ├── DenominationsConfig.luau
        │       ├── UpgradesConfig.luau
        │       ├── MonetizationConfig.luau
        │       └── EventsConfig.luau
        ├── server/
        │   └── DataTemplate.luau
        └── client/
            └── README.md
```

## Cara Memulai dengan Rojo
1. Ekstrak arsip ini ke folder proyek Git lokal.
2. Salin isi `templates/src/` ke folder `src/` pada root proyek (karena `default.project.json` memetakan `src/shared`, `src/server`, dan `src/client`).
3. Jalankan `rojo serve default.project.json` lalu hubungkan plugin Rojo di Roblox Studio.
4. Pastikan aset 3D (`Workspace.Plots`, `Workspace.ExchangePoints`, `ReplicatedStorage.Assets`) mengikuti penamaan pada `docs/03_MAP_AND_STUDIO_CONTRACT.md`.
5. Instruksikan AI agent untuk mengerjakan **Milestone 1 saja** terlebih dahulu sampai lolos seluruh uji di `docs/08_MILESTONES_AND_TEST_PLAN.md`.

## Catatan Kritis
- **Jangan publish** game ke Roblox tanpa persetujuan eksplisit dari Arya.
- **Jangan mengubah harga** Game Pass maupun Developer Product tanpa persetujuan eksplisit dari Arya.
- **Jangan menampilkan merek/logo perusahaan swasta asli** di dalam game.
