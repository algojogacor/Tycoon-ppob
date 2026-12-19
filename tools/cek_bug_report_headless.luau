--!strict
-- cek_bug_report_headless.luau
-- Uji ketat headless (tanpa Roblox Studio) untuk BugReportConfig:
-- validasi payload, batas 200 karakter, 5 kategori, breadcrumb 5-8 aksi 5 menit + anotasi reject,
-- dual-log 5 error/warning unik 5 menit, ring-buffer UpdateAsync 80 laporan, dan otorisasi CreatorId.

local BugReportConfig = require("../src/shared/Config/BugReportConfig")

local passed = 0
local failed = 0

local function check(cond: boolean, label: string)
	if cond then
		passed += 1
	else
		failed += 1
		print("FAIL: " .. label)
	end
end

-- 1. Konstanta & 10 Kategori wajib
check(BugReportConfig.DataStoreName == "BugReports_SoftLaunch_v1", "DataStoreName sesuai kontrak")
check(BugReportConfig.MaxReports >= 50 and BugReportConfig.MaxReports <= 100, "MaxReports di rentang 50-100")
check(BugReportConfig.CooldownSec == 60, "Cooldown 60 detik")
check(BugReportConfig.MaxMessageLength == 500, "Batas teks 500 karakter")
check(BugReportConfig.LogWindowSec == 300, "Jendela dual-log 5 menit (300 detik)")
check(BugReportConfig.MaxLogEntries == 5, "Maks 5 entri log per sisi")
check(BugReportConfig.BreadcrumbWindowSec == 300, "Jendela breadcrumb 5 menit (300 detik)")
check(BugReportConfig.MaxBreadcrumbs == 8, "Maks 8 breadcrumb")

local expectedCats = {
	"Antrean/NPC",
	"PC/IDPEL/Printer",
	"Uang/Kembalian",
	"Tampilan HP",
	"Cerita/Quest",
	"Progres/Simpan Data",
	"Kontrol/Kamera",
	"Suara",
	"Saran/Ide",
	"Lainnya",
}
check(#BugReportConfig.Categories == 10, "Tepat 10 kategori cepat")
for i, cat in ipairs(expectedCats) do
	check(BugReportConfig.Categories[i] == cat, "Kategori #" .. tostring(i) .. " = " .. cat)
	check(BugReportConfig.isValidCategory(cat), "isValidCategory true: " .. cat)
end
check(not BugReportConfig.isValidCategory("Hack"), "Tolak kategori tidak dikenal")
check(not BugReportConfig.isValidCategory(123), "Tolak kategori non-string")
check(not BugReportConfig.isValidCategory(nil), "Tolak kategori nil")

-- 2. Validasi payload ketat
do
	local ok, _, res = BugReportConfig.validateSubmitPayload({
		category = "PC/IDPEL/Printer",
		message = "  Printer tidak mau keluar struk setelah bayar   ",
		device = "Mobile",
		clientLogs = { "[15s lalu][ERR] nil index", "[40s lalu][WRN] slow frame" },
	})
	check(ok == true and res ~= nil, "Payload valid diterima")
	if res then
		check(res.category == "PC/IDPEL/Printer", "Kategori tersimpan bersih")
		check(res.message == "Printer tidak mau keluar struk setelah bayar", "Spasi berlebih dirapikan")
		check(res.device == "Mobile", "Device Mobile dipertahankan")
		check(#res.clientLogs == 2, "ClientLogs 2 item dipertahankan")
	end
end

do
	local ok500, _, res500 = BugReportConfig.validateSubmitPayload({
		category = "Cerita/Quest",
		message = string.rep("a", 500),
		device = "PC",
	})
	check(ok500 == true and res500 ~= nil and #res500.message == 500, "Tepat 500 karakter diterima")

	local ok501 = BugReportConfig.validateSubmitPayload({
		category = "Lainnya",
		message = string.rep("a", 501),
		device = "PC",
	})
	check(not ok501, "501 karakter ditolak")

	local okShort = BugReportConfig.validateSubmitPayload({
		category = "Antrean/NPC",
		message = "ab",
	})
	check(not okShort, "2 karakter ditolak (< MinMessageLength)")

	local okSpaces = BugReportConfig.validateSubmitPayload({
		category = "Antrean/NPC",
		message = "     \n\t  ",
	})
	check(not okSpaces, "Hanya spasi/kontrol ditolak")

	local okNonTable = BugReportConfig.validateSubmitPayload("hack")
	check(not okNonTable, "Payload non-table ditolak")

	local okNumMsg = BugReportConfig.validateSubmitPayload({
		category = "Uang/Kembalian",
		message = 99999,
	})
	check(not okNumMsg, "Message non-string ditolak")

	local okBadDev, _, resDev = BugReportConfig.validateSubmitPayload({
		category = "Tampilan HP",
		message = "Tombol agak kecil di layar",
		device = "<script>alert(1)</script>",
		clientLogs = { "e1", "e2", "e3", "e4", "e5", "e6", "e7" },
	})
	check(okBadDev == true and resDev ~= nil, "Device tak dikenal disanitasi aman")
	if resDev then
		check(resDev.device == "Lainnya", "Device tak dikenal menjadi Lainnya")
		check(#resDev.clientLogs == 5, "ClientLogs dipotong maks 5 item")
	end
end

-- 3. Dual Log (maks 5 unik dalam 5 menit + dedup count + waktu relatif)
do
	local buf: { BugReportConfig.LogEntry } = {}
	-- Error lama (> 5 menit) harus gugur
	buf = BugReportConfig.pushLogEntry(buf, "ERR", "Error sangat lama", 100)
	-- 6 log baru dalam jendela t=500..600 (1 duplikat berulang 3x)
	buf = BugReportConfig.pushLogEntry(buf, "WRN", "Peringatan #1", 510)
	buf = BugReportConfig.pushLogEntry(buf, "ERR", "Loop error spam", 520)
	buf = BugReportConfig.pushLogEntry(buf, "ERR", "Loop error spam", 535)
	buf = BugReportConfig.pushLogEntry(buf, "ERR", "Loop error spam", 550)
	buf = BugReportConfig.pushLogEntry(buf, "WRN", "Peringatan #2", 560)
	buf = BugReportConfig.pushLogEntry(buf, "ERR", "Error #3", 570)
	buf = BugReportConfig.pushLogEntry(buf, "ERR", "Error #4", 580)
	buf = BugReportConfig.pushLogEntry(buf, "WRN", "Peringatan #5", 585)

	local extracted = BugReportConfig.extractRecentLogs(buf, 600)
	check(#extracted == 5, "Log dibatasi tepat 5 entri unik terbaru")
	check(string.find(extracted[1], "[15s lalu][WRN] Peringatan #5", 1, true) ~= nil, "Entri terbaru format 15s lalu + WRN")
	check(string.find(extracted[5], "(x3) Loop error spam", 1, true) ~= nil, "Duplikat error digabung menjadi (x3)")
	for _, line in ipairs(extracted) do
		check(string.find(line, "Error sangat lama", 1, true) == nil, "Error >5 menit tidak ikut terbawa")
	end
end

-- 4. Breadcrumb Jejak Aksi (maks 8 aksi dalam 5 menit + anotasi penolakan server)
do
	local crumbs: { BugReportConfig.BreadcrumbEntry } = {}
	-- Aksi lama > 5 menit
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Aksi Sangat Lama", 100)
	-- 9 aksi baru dalam jendela 5 menit (seharusnya hanya 8 terbaru yang bertahan)
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Nyalakan PC", 500)
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Submit Captcha", 515)
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Mulai Transaksi", 530)
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Input IDPEL", 580)
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Pilih Bayar (CASH)", 584)
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Request Print", 588)
	crumbs = BugReportConfig.annotateLatestBreadcrumb(crumbs, "Rejected: Printer masih sibuk", 589, 2.5)
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Tukar Receh", 595)
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Serah Kembalian", 597)
	crumbs = BugReportConfig.pushBreadcrumb(crumbs, "Serah Struk", 599)

	local lines = BugReportConfig.extractRecentBreadcrumbs(crumbs, 600)
	check(#lines == 8, "Breadcrumb dibatasi maks 8 aksi terakhir (got " .. tostring(#lines) .. ")")
	check(string.find(lines[1], "Submit Captcha", 1, true) ~= nil, "Aksi terlama #9 tergeser, tinggal 8 terbaru")
	check(string.find(lines[3], "[-20s] Input IDPEL", 1, true) ~= nil, "Format [-20s] Input IDPEL sesuai")
	check(
		string.find(lines[5], "[-12s] Request Print -> Rejected: Printer masih sibuk", 1, true) ~= nil,
		"Anotasi penolakan menempel pada breadcrumb aksi terkait"
	)
	check(string.find(lines[6], "[-5s] Tukar Receh", 1, true) ~= nil, "Format [-5s] Tukar Receh sesuai")
	check(string.find(lines[8], "[-1s] Serah Struk", 1, true) ~= nil, "Aksi terbaru berada di ujung kronologis")
end

-- 5. Ring-Buffer DataStore UpdateAsync (antar-server tidak menimpa + hapus item)
do
	local store: any = nil
	for i = 1, 85 do
		store = BugReportConfig.appendToRingBuffer(store, {
			id = "BR-" .. tostring(i),
			message = "Laporan ke-" .. tostring(i),
		}, BugReportConfig.MaxReports)
	end
	check(#store == 80, "Ring-buffer mempertahankan tepat 80 laporan terbaru")
	check(store[1].id == "BR-85", "Indeks 1 adalah laporan paling baru (BR-85)")
	check(store[80].id == "BR-6", "Laporan paling lama BR-1..BR-5 tergeser rapi")

	-- Simulasi retry UpdateAsync dengan ID sama tidak menduplikasi
	store = BugReportConfig.appendToRingBuffer(store, {
		id = "BR-85",
		message = "Laporan ke-85",
	}, BugReportConfig.MaxReports)
	check(#store == 80 and store[1].id == "BR-85" and store[2].id == "BR-84", "Retry UpdateAsync tidak menduplikasi ID")

	-- Hapus 1 item
	local afterDel, removed = BugReportConfig.removeFromRingBuffer(store, "BR-84")
	check(removed == true and #afterDel == 79, "Hapus BR-84 berhasil (sisa 79)")
	check(afterDel[1].id == "BR-85" and afterDel[2].id == "BR-83", "Urutan laporan lain tetap utuh")

	local afterMissing, removedMissing = BugReportConfig.removeFromRingBuffer(afterDel, "BR-TIDAK-ADA")
	check(removedMissing == false and #afterMissing == 79, "Hapus ID tidak ada mengembalikan removed=false")
end

-- 6. Otorisasi Creator ketat (HANYA game.CreatorId atau Studio)
check(BugReportConfig.isCreatorUser(123456, 123456, false) == true, "Live: CreatorId cocok diizinkan")
check(BugReportConfig.isCreatorUser(999999, 123456, false) == false, "Live: pemain biasa DITOLAK")
check(BugReportConfig.isCreatorUser(0, 0, false) == false, "Live: CreatorId=0 & UserId=0 tetap DITOLAK")
check(BugReportConfig.isCreatorUser(-1, -1, false) == false, "Live: ID negatif DITOLAK")
check(BugReportConfig.isCreatorUser(999999, 0, true) == true, "Studio: aktif untuk testing pengembang")

-- 7. Regresi UTF-8 tidak valid & pesan error batas 500 karakter (bukan 200)
do
	local badUtf8 = "Printer " .. string.char(0xFF, 0xFE, 0x80) .. " error"

	-- truncateUtf8 & sanitizeLine aman terhadap byte UTF-8 rusak maupun potong multi-byte
	check(BugReportConfig.truncateUtf8(badUtf8, 20) == "", "truncateUtf8 mengembalikan string kosong untuk UTF-8 rusak")
	check(BugReportConfig.truncateUtf8("éééé", 2) == "éé", "truncateUtf8 memotong di batas karakter multi-byte UTF-8")
	check(BugReportConfig.sanitizeLine(badUtf8) == nil, "sanitizeLine menolak sequence UTF-8 tidak valid")
	check(BugReportConfig.sanitizeLine("  Baris log normal  ") == "Baris log normal", "sanitizeLine mempertahankan teks valid")

	local longMultiByte = string.rep("é", 1005) -- 2010 byte (> 2000 byte raw cap)
	local cleanLong = BugReportConfig.sanitizeLine(longMultiByte, 40)
	check(cleanLong ~= nil and utf8.len(cleanLong :: string) == 40, "sanitizeLine memotong >2000 byte di batas UTF-8 dengan bersih")

	-- validateSubmitPayload menolak message dengan UTF-8 tidak valid
	local okBadMsg, errBadMsg, resBadMsg = BugReportConfig.validateSubmitPayload({
		category = "PC/IDPEL/Printer",
		message = badUtf8,
		device = "PC",
	})
	check(okBadMsg == false and typeof(errBadMsg) == "string" and resBadMsg == nil, "validateSubmitPayload menolak message UTF-8 rusak")

	-- validateSubmitPayload membuang entri clientLogs UTF-8 rusak tanpa menggagalkan laporan valid
	local okMixedLogs, _, resMixedLogs = BugReportConfig.validateSubmitPayload({
		category = "Tampilan HP",
		message = "Teks valid dengan log campuran",
		device = "Mobile",
		clientLogs = {
			badUtf8,
			"[10s lalu][ERR] error valid",
			string.char(0xC3, 0x28),
		},
	})
	check(okMixedLogs == true and resMixedLogs ~= nil, "validateSubmitPayload menerima laporan saat clientLogs disanitasi")
	if resMixedLogs then
		check(#resMixedLogs.clientLogs == 1 and resMixedLogs.clientLogs[1] == "[10s lalu][ERR] error valid", "Entri clientLogs UTF-8 rusak dibuang bersih")
	end

	-- Pesan error batas > 500 karakter dan > MaxRawMessageBytes wajib menyebut "500" (bukan "200")
	local ok501, err501 = BugReportConfig.validateSubmitPayload({
		category = "Lainnya",
		message = string.rep("a", 501),
		device = "PC",
	})
	check(
		ok501 == false
			and typeof(err501) == "string"
			and string.find(err501 :: string, "500", 1, true) ~= nil
			and string.find(err501 :: string, "200", 1, true) == nil,
		"Pesan penolakan >500 karakter menyebut 500 (bukan 200)"
	)

	local okRawCap, errRawCap = BugReportConfig.validateSubmitPayload({
		category = "Lainnya",
		message = string.rep("é", 1001), -- 2002 byte (> MaxRawMessageBytes = 2000)
		device = "PC",
	})
	check(
		okRawCap == false
			and typeof(errRawCap) == "string"
			and string.find(errRawCap :: string, "500", 1, true) ~= nil
			and string.find(errRawCap :: string, "200", 1, true) == nil,
		"Pesan penolakan >MaxRawMessageBytes menyebut 500 (bukan 200)"
	)
end

print(string.format("BUG_REPORT_HEADLESS_RESULT: %d PASSED, %d FAILED", passed, failed))
if failed > 0 then
	error("cek_bug_report_headless gagal!")
end
