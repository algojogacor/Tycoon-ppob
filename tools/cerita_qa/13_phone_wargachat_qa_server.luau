-- tools/cerita_qa/13_phone_wargachat_qa_server.luau (Server)
-- Uji end-to-end server Item 9 (WargaChat / HP Hadiah Event):
-- 1. Cek penolakan klaim saat tidak ada event & fuzzing payload ilegal (0 mutasi kas/hasPhoneWA).
-- 2. Aktifkan Event Kampung -> klaim HP -> verifikasi HasPhoneWA == true.
-- 3. Spawn 1 pesanan warga (pln_prepaid) -> select -> markPaid -> tolak send_receipt_photo sebelum printed ->
--    markPrinted -> send_receipt_photo -> verifikasi kas naik tepat sebesar totalCustomerPay & status COMPLETED!

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local pl = Players:GetPlayers()[1]
assert(pl, "Tidak ada player aktif")

local phoneBridge = ServerScriptService:WaitForChild("_StudioPhoneServerBridge", 10) :: BindableFunction
local testBridge = ServerScriptService:WaitForChild("_StudioTestBridge", 10) :: BindableFunction

-- 1. Bersihkan event -> pastikan klaim ditolak & fuzzing ditolak
testBridge:Invoke("clearActiveEvent")
local beforeGame = testBridge:Invoke("getState", pl)
phoneBridge:Invoke("triggerAction", { action = "claim_event_phone" })
phoneBridge:Invoke("triggerAction", { action = "send_receipt_photo", orderId = "palsu_999" })
phoneBridge:Invoke("triggerAction", { action = string.rep("X", 200), orderId = 0 / 0 })
local _, afterRejectState = phoneBridge:Invoke("getState")
local afterRejectGame = testBridge:Invoke("getState", pl)
local claimBlockedWithoutEvent = (afterRejectState.hasPhoneWA == false) and (afterRejectGame.cash == beforeGame.cash)

-- 2. Aktifkan Event Kampung (`awal_bulan`) -> klaim HP Hadiah Event!
testBridge:Invoke("setActiveEvent", "awal_bulan", 120)
phoneBridge:Invoke("triggerAction", { action = "claim_event_phone" })
local _, afterClaim = phoneBridge:Invoke("getState")

-- 3. Spawn order pln_prepaid -> select -> coba kirim foto sebelum bayar/cetak (wajib ditolak) ->
--    markPaid -> coba kirim foto sebelum cetak (wajib ditolak) -> markPrinted -> kirim foto -> kas naik exact!
local okSpawn, spawned = phoneBridge:Invoke("spawnOrder", "pln_prepaid")
assert(okSpawn and spawned, "Gagal spawn order WargaChat")
local ordId = spawned.orderId
local nominal = spawned.nominalPokok
local baseAdmin = 2000
local loketAdmin = 5000
local totalPay = nominal + loketAdmin

phoneBridge:Invoke("triggerAction", { action = "select_order", orderId = ordId })
local cashBeforePhoto = testBridge:Invoke("getState", pl).cash
phoneBridge:Invoke("triggerAction", { action = "send_receipt_photo", orderId = ordId })
local rejectedBeforePay = testBridge:Invoke("getState", pl).cash == cashBeforePhoto

phoneBridge:Invoke("markPaid", ordId, {
	nominalPokok = nominal,
	baseAdmin = baseAdmin,
	loketAdmin = loketAdmin,
	totalCustomerPay = totalPay,
	receiptRef = "NB-QA001",
})
phoneBridge:Invoke("triggerAction", { action = "send_receipt_photo", orderId = ordId })
local rejectedBeforePrint = testBridge:Invoke("getState", pl).cash == cashBeforePhoto

phoneBridge:Invoke("markPrinted", ordId)
phoneBridge:Invoke("triggerAction", { action = "send_receipt_photo", orderId = ordId })
local cashAfterPhoto = testBridge:Invoke("getState", pl).cash
local _, finalPhoneState = phoneBridge:Invoke("getState")

-- Spawn 1 order aktif lagi agar screenshot WargaChat memperlihatkan pesan masuk + riwayat selesai
phoneBridge:Invoke("spawnOrder", "transfer_bank")

return HttpService:JSONEncode({
	claimBlockedWithoutEvent = claimBlockedWithoutEvent,
	phoneUnlockedDuringEvent = afterClaim.hasPhoneWA == true,
	rejectedBeforePay = rejectedBeforePay,
	rejectedBeforePrint = rejectedBeforePrint,
	expectedCashDelta = totalPay,
	actualCashDelta = cashAfterPhoto - cashBeforePhoto,
	cashDeltaExact = (cashAfterPhoto - cashBeforePhoto) == totalPay,
	historyCount = #finalPhoneState.history,
	completedStatus = if finalPhoneState.history[1] then finalPhoneState.history[1].status else "",
})
