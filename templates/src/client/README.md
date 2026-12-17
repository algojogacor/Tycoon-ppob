# Panduan Folder `src/client`

Folder ini akan diisi AI agent pada **Milestone 1–4**:
- `init.client.luau` — bootstrap controller UI, audio, visual NPC, interaksi
- `ClientState.luau` — cache read-only state dari `StateSync`
- `CustomerVisualController.luau` — pool rig NPC + animasi `TweenService` (hindari `Humanoid` server!)
- `PrinterFXController.luau` — animasi kertas `receipt_paper` keluar dari `PrinterAnchor.PaperExit`
- `AudioController.luau` — SFX klik, numpad, *dot matrix*, koin, QRIS, + tombol mute BGM
- `InteractionController.luau` — koneksi `ProximityPrompt` loket, `CollectPad`, `RouterAnchor`, & `ExchangePoints`
- `UI/` — komponen DOM-style responsif berbasis `Scale` + `UIScale` (`Theme`, `HUDController`, `CounterPCModal`, `PaymentModal`, `ReceiptModal`, `ExchangeModal`, `ShopModal`, `RebirthModal`, `QuestModal`).
