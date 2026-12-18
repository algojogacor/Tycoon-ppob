-- tools/cerita_qa/22_verify_buku_manual_and_panduan_client.luau (Client)
-- Memverifikasi Buku Catatan Kios Paman Hendra (BukuManualUI):
-- - 2 halaman terbuka + jahitan tengah + bab sisipan klip (`isInsert == true`)
-- - Font tulisan tangan asli: PermanentMarker (lakban sampul), PatrickHand (isi catatan), IndieFlower (coretan Paman)
-- - 5 elemen write-by-code: DoublePenUnderline, AsymmetricPenOval, CrossedOutWord (coretan salah tulis), HandDrawnArrow, CoffeeMugStain
-- - PanduanDuniaController (learning-by-doing 1 langkah pada 1 waktu)

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ManualBookConfig = require(ReplicatedStorage.Shared.Config.ManualBookConfig)
local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local clientBridge = pg:WaitForChild("_StudioClientBridge", 10) :: BindableFunction

-- 1. Buka bab sisipan klip dulu untuk memverifikasi isInsert == true & PaperclipInsertBadge aktif
local okInsert, secInsert = clientBridge:Invoke("openManual", "sisipan_wargachat")
task.wait(0.25)
local manualGui = pg:FindFirstChild("PPOB_BukuManualGui") :: ScreenGui?
local cover = manualGui and manualGui:FindFirstChild("BukuManualCover")
local spread = cover and cover:FindFirstChild("OpenSpreadArea")
local clipBadge = spread and spread:FindFirstChild("PaperclipInsertBadge") :: GuiObject?
local insertClipVisible = clipBadge ~= nil and clipBadge.Visible

-- 2. Pindah ke Bab 1 ("meja_pc") agar hamparan 2 halaman krem + coretan pulpen & elemen write-by-code siap dipotret
local okMain, secMain = clientBridge:Invoke("openManual", "meja_pc")
task.wait(0.3)

local tape = cover and cover:FindFirstChild("MaskingTapeLabel")
local tapeTxt = tape and tape:FindFirstChild("MarkerTitle") :: TextLabel?
local leftPage = spread and spread:FindFirstChild("LeftPage")
local rightPage = spread and spread:FindFirstChild("RightPage")
local spine = spread and spread:FindFirstChild("CenterSpine")
local leftNote = leftPage and leftPage:FindFirstChild("PamanMarginNote", true)
local rightNote = rightPage and rightPage:FindFirstChild("PamanMarginNote", true)
local hwText = leftNote and leftNote:FindFirstChild("HandwritingText") :: TextLabel?
local bodyLbl = leftPage and leftPage:FindFirstChild("Body", true) :: TextLabel?

local hasDoubleUnderline = spread ~= nil and spread:FindFirstChild("DoublePenUnderline", true) ~= nil
local hasPenOval = spread ~= nil and spread:FindFirstChild("AsymmetricPenOval", true) ~= nil
local hasCrossedOut = spread ~= nil and spread:FindFirstChild("CrossedOutWord", true) ~= nil
local hasHandArrow = spread ~= nil and spread:FindFirstChild("HandDrawnArrow", true) ~= nil
local coffeeLeft = leftPage and leftPage:FindFirstChild("CoffeeMugStain") :: GuiObject?
local hasCoffeeStain = coffeeLeft ~= nil and coffeeLeft.Visible

local uiSt = clientBridge:Invoke("getUIState")

return HttpService:JSONEncode({
	sectionCount = #ManualBookConfig.Sections,
	openInsertOk = okInsert == true and secInsert == "sisipan_wargachat",
	insertClipVisible = insertClipVisible,
	openMainOk = okMain == true and secMain == "meja_pc",
	twoPageSpreadMounted = leftPage ~= nil and rightPage ~= nil and spine ~= nil,
	hasPamanMarginNotes = leftNote ~= nil and rightNote ~= nil,
	fonts = {
		tapeMarker = if tapeTxt then tapeTxt.Font.Name else "nil",
		pageBody = if bodyLbl then bodyLbl.Font.Name else "nil",
		pamanNote = if hwText then hwText.Font.Name else "nil",
	},
	writeByCode = {
		maskingTape = tape ~= nil,
		doublePenUnderline = hasDoubleUnderline,
		asymmetricPenOval = hasPenOval,
		crossedOutCorrection = hasCrossedOut,
		handDrawnArrow = hasHandArrow,
		coffeeMugStain = hasCoffeeStain,
	},
	displayOrder = if manualGui then manualGui.DisplayOrder else 0,
	panduanDunia = if typeof(uiSt) == "table" then uiSt.panduanDunia else nil,
})
