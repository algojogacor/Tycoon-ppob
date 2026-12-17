# 05 — Arsitektur Teknis (Rojo, Luau, Keamanan & DataStore)

## 1. Struktur Folder Proyek Rojo (`src/`)
```text
src/
├── shared/
│   ├── Types.luau                   # Tipe Luau terpusat
│   ├── RemotesContract.luau         # Daftar nama RemoteEvent/RemoteFunction
│   ├── FormatUtil.luau              # Format "Rp125.000", timer mm:ss, angka ringkas
│   └── Config/
│       ├── TransactionsConfig.luau  # Layanan PPOB, nominal, komisi, multi-bill
│       ├── DenominationsConfig.luau # Pecahan Rupiah, starter float, lokasi tukar uang
│       ├── UpgradesConfig.luau      # Semua upgrade & tier + referensi asset
│       ├── CustomersConfig.luau     # Archetype pelanggan, dialog, kesabaran, VIP
│       ├── QuestsConfig.luau        # Pool quest harian & daily reward 7 hari
│       ├── EventsConfig.luau        # Event musiman (Ramadan, Lebaran, 17an, Natal)
│       ├── RedeemCodesConfig.luau   # Kode promo/redeem berbasis config
│       └── MonetizationConfig.luau  # Game Pass & Developer Product (ID draft = 0)
├── server/
│   ├── init.server.luau             # Bootstrap terurut & BindToClose
│   ├── DataTemplate.luau            # Schema v1 PlayerData & fungsi migrasi
│   ├── DataService.luau             # ProfileStore / UpdateAsync session locking
│   ├── PlotService.luau             # Alokasi 6 plot, pemasangan prefab upgrade
│   ├── EconomyService.luau          # Komisi, tip, drawerStock, tukar uang, rebirth, offline
│   ├── CustomerService.luau         # State machine antrean (data-only), timer, archetype, VIP
│   ├── TransactionService.luau      # IDPEL, multi-bill, tunai/QRIS, cetak, handover, faults
│   ├── EmployeeService.luau         # Auto-serve NPC & tumpukan kas CashTray
│   ├── QuestService.luau            # Daily reward streak & quest progress
│   ├── EventService.luau            # Status event musiman & kode redeem
│   ├── MonetizationService.luau     # MarketplaceService ProcessReceipt & pass checks
│   ├── AnalyticsService.luau        # Wrapper analytics hook (funnel & error)
│   └── DevFallbackBuilder.luau      # Nonaktif di produksi; placeholder greybox dev saja
└── client/
    ├── init.client.luau             # Bootstrap client & sinkronisasi awal
    ├── ClientState.luau             # Cache state lokal dari StateSync
    ├── CustomerVisualController.luau # Object pool NPC & TweenService antar QueueNode/SeatNode
    ├── PrinterFXController.luau     # Animasi kertas keluar dot matrix, LED jam, audio lokal
    ├── AudioController.luau         # SFX & BGM toggle (mute simpan ke settings)
    ├── InteractionController.luau   # Hook ProximityPrompt, CollectPad, ExchangePoint
    └── UI/
        ├── Theme.luau               # Warna, font, UIScale mobile-first
        ├── HUDController.luau       # Rupiah, reputasi, alert, tombol menu
        ├── CounterPCModal.luau      # IDPEL, multi-bill stepper, PC loading, faults
        ├── PaymentModal.luau        # Baki pecahan kembalian / QRIS scanner panel
        ├── ReceiptModal.luau        # Pratinjau struk dot matrix & tombol serahkan
        ├── ExchangeModal.luau       # Tukar uang pecahan di NPC sekitar
        ├── ShopModal.luau           # Tab Upgrade, Karyawan, Game Pass, Produk
        ├── RebirthModal.luau        # Info multiplier, syarat, tombol rebirth
        └── QuestModal.luau          # Quest harian, daily reward, kode redeem
```

---

## 2. Arsitektur NPC Ringan (Wajib untuk FPS Stabil 6 Pemain)
Dengan 6 pemain × hingga 12 pelanggan/plot = **72 NPC simultan**. Memasang `Humanoid` + `PathfindingService` di Server akan menghancurkan FPS HP.
- **Server (`CustomerService`):** Tidak membuat `Model` karakter fisik sama sekali. Server hanya menyimpan tabel Lua per plot (`id, archetype, nodeType, nodeIndex, state, patience, patienceMax, serviceRequest`). Broadcast hanya dikirim saat terjadi perubahan *state* (spawn, pindah node, masuk counter, selesai, pergi) + sinkronisasi ringan *patience* tiap **1 detik** (atau dikirim sebagai `serverTimestamp` + `drainRate` sehingga client bisa menghitung bar secara mulus lokal tanpa spam jaringan!).
- **Client (`CustomerVisualController`):** Mengambil *rig* NPC dari *pool* lokal di `ReplicatedStorage.Assets.CustomerRigs`, menginterpolasi posisi antar `QueueNode` / `SeatNode` / `CustomerSpot` menggunakan `TweenService` atau `Linear`, serta memutar animasi *idle/walk/sit* sederhana tanpa simulasi fisika mahal.
- Jarak render penuh dapat di-throttle untuk *plot* pemain lain yang jauh agar HP *entry-level* tetap stabil.

---

## 3. Kontrak `RemoteEvent` & Validasi Server
Semua remote dibuat satu kali di `ReplicatedStorage.Remotes` oleh `init.server.luau` dari `RemotesContract.luau`.

### Client → Server (Wajib Validasi Ketat)
| Remote | Argumen | Validasi Server | Rate Limit |
|---|---|---|---|
| `RequestStartTransaction` | `counterIndex: number` | Pemilik plot, counter aktif, ada pelanggan `WAITING_INPUT` | 0.25s |
| `RequestVerifyIdpel` | `counterIndex, digitsInput: string, billCount: number` | Cocokkan format string, cek state, hitung `exactMatch` di server | 0.25s |
| `RequestSelectPayment` | `counterIndex, method: "cash" \| "qris"` | Jika `qris`, cek `qris_unlock == 1` & pelanggan mendukung | 0.25s |
| `RequestConfirmChange` | `counterIndex, selectedNotes: {[string]: number}` | Pastikan `drawerStock >= selectedNotes`, total == `paid - billTotal` | 0.25s |
| `RequestAskExactCash` | `counterIndex` | Cek state `CASH_HANDLING` & stok memang kurang (anti-exploit) | 0.5s |
| `RequestPrintReceipt` | `counterIndex` | Cek state `READY_TO_PRINT`, tidak sedang `PRINTER_JAMMED` | 0.25s |
| `RequestHandoverReceipt` | `counterIndex` | Cek state `READY_HANDOVER`, hitung reward 100% di server | 0.25s |
| `RequestFixMachine` | `counterIndex, target: "pc" \| "printer" \| "router"` | Cek jarak ke plot/counter & gangguan benar-benar aktif | 0.15s |
| `RequestExchangeCash` | `pointId, giveDenom: number, count: number, receiveDenom: number` | Cek jarak ke `ExchangePoint`, cooldown point, `drawerStock[giveDenom] >= count`, kapasitas muat | 0.5s |
| `RequestBuyUpgrade` | `upgradeId: string` | Cek `cash >= nextTier.cost`, prasyarat terpenuhi, max level belum tercapai | 0.3s |
| `RequestCollectTray` | `counterIndex: number` | Cek `trayAmount > 0`, pindahkan atomik ke `cash` | 0.3s |
| `RequestRebirth` | `()` | Cek `cash >= rebirthCost(rebirthCount + 1)` | 1.0s |
| `RequestClaimDailyReward` | `()` | Cek timestamp UTC `os.time()` (selisih >= 20 jam) | 1.0s |
| `RequestClaimQuest` | `questId: string` | Cek `progress >= target` & belum diklaim | 0.5s |
| `RequestRedeemCode` | `code: string` | Normalisasi uppercase, trim, cek config & belum dipakai | 1.0s |
| `RequestUpdateSettings` | `key: string, value: boolean` | Allowlist key (`musicMuted`, `sfxMuted`, `lowGraphics`) | 0.5s |

### Server → Client
- `StateSync`: Snapshot lengkap (saat join) atau delta `{ cash, drawerStock, reputation, upgrades, quests, settings, activeEvent, ... }`.
- `CustomerSpawned` / `CustomerUpdated` / `CustomerRemoved`: Sinkronisasi state antrean per `plotIndex`.
- `FXTrigger`: `{ kind = "cash_pop" | "dotmatrix_start" | "paper_jam" | "handover", plotIndex, counterIndex, payload }`.
- `NotificationToast`: `{ level = "info" | "warn" | "error" | "success", text = "..." }`.
- `PromptMonetization`: `{ productKey = "...", context = "..." }` (hanya di momen relevan, tidak spam).

---

## 4. Strategi DataStore & Keamanan Transaksi Robux
1. **Session Locking:** Rekomendasi utama gunakan `ProfileStore` (penerus `ProfileService`) atau `UpdateAsync` lock berbasis `game.JobId` + `lockTimestamp` (timeout 180 detik).
2. **Idempotency `ProcessReceipt`:** Simpan daftar `processedReceiptIds` (ring buffer 50–100 ID terakhir) di `PlayerData` agar pemain tidak pernah mendapat duplikat paket Rupiah atau kehilangan pembelian saat *server crash*.
3. **Auto-Save:** Tiap 60–90 detik + `PlayerRemoving` + `game:BindToClose()` dengan batas timeout aman (25–28 detik).
4. **Mode Studio Aman:** Jika `RunService:IsStudio()` dan API DataStore mati, fallback ke penyimpanan in-memory sementara dengan pesan `[DEV] DataStore mock aktif` tanpa menyebabkan *error* merah.
