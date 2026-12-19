--!strict
-- BugReportConfig.luau
-- Kontrak bersama, validasi payload ketat, ring-buffer laporan, breadcrumb aksi 5 menit (5-8 aksi),
-- dan dual-log error/warning unik 5 menit (maks 5 client + maks 5 server) untuk sistem Lapor Bug + Inbox Creator.
-- Murni tanpa ketergantungan service Roblox agar mudah diuji ketat secara headless.

local BugReportConfig = {}

BugReportConfig.DataStoreName = "BugReports_SoftLaunch_v1"
BugReportConfig.DataStoreKey = "reports_ring_v1"

BugReportConfig.MaxReports = 80 -- rentang aman 50-100 laporan terbaru (ring-buffer)
BugReportConfig.MinMessageLength = 3
BugReportConfig.MaxMessageLength = 500
BugReportConfig.MaxRawMessageBytes = 2000
BugReportConfig.CooldownSec = 60 -- cooldown ketat 60 detik per pemain
BugReportConfig.CreatorActionCooldownSec = 1.5

-- Dual Log (Client & Server): maks 5 error/warning unik dalam 5 menit terakhir
BugReportConfig.LogWindowSec = 300 -- 5 menit
BugReportConfig.MaxLogEntries = 5
BugReportConfig.MaxLogLineLength = 170

-- Breadcrumb Jejak Aksi: maks 8 aksi terakhir dalam 5 menit terakhir
BugReportConfig.BreadcrumbWindowSec = 300 -- 5 menit
BugReportConfig.MaxBreadcrumbs = 8
BugReportConfig.MaxBreadcrumbLength = 120

BugReportConfig.Categories = table.freeze({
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
})

local categoryLookup: { [string]: boolean } = {}
for _, cat in ipairs(BugReportConfig.Categories) do
	categoryLookup[cat] = true
end

local deviceLookup: { [string]: string } = {
	mobile = "Mobile",
	pc = "PC",
	tablet = "Tablet",
	gamepad = "Gamepad",
	lainnya = "Lainnya",
}

export type LogEntry = {
	level: "ERR" | "WRN",
	msg: string,
	at: number,
	count: number,
}

export type BreadcrumbEntry = {
	label: string,
	outcome: string?,
	at: number,
}

export type ValidatedSubmit = {
	category: string,
	message: string,
	device: string,
	clientLogs: { string },
}

function BugReportConfig.isValidCategory(raw: any): boolean
	return typeof(raw) == "string" and categoryLookup[raw] == true
end

function BugReportConfig.sanitizeDevice(raw: any): string
	if typeof(raw) ~= "string" then
		return "Lainnya"
	end
	local lower = string.lower(string.gsub(raw, "^%s*(.-)%s*$", "%1"))
	return deviceLookup[lower] or "Lainnya"
end

function BugReportConfig.utf8LenSafe(text: string): number
	local ok, count = pcall(utf8.len, text)
	if ok and typeof(count) == "number" then
		return count
	end
	return #text
end

function BugReportConfig.trimAndCollapse(text: string): string
	local cleaned = string.gsub(text, "[%c]", " ")
	cleaned = string.gsub(cleaned, "%s+", " ")
	cleaned = string.gsub(cleaned, "^%s+", "")
	cleaned = string.gsub(cleaned, "%s+$", "")
	return cleaned
end

function BugReportConfig.truncateUtf8(text: string, maxChars: number): string
	if maxChars <= 0 or text == "" then
		return ""
	end
	local okLen, len = pcall(utf8.len, text)
	if not okLen or typeof(len) ~= "number" then
		return ""
	end
	if len <= maxChars then
		return text
	end
	local okOff, bytePos = pcall(utf8.offset, text, maxChars + 1)
	if okOff and typeof(bytePos) == "number" and bytePos > 1 then
		return string.sub(text, 1, bytePos - 1)
	end
	return ""
end

function BugReportConfig.sanitizeLine(raw: any, maxChars: number?): string?
	if typeof(raw) ~= "string" then
		return nil
	end
	local limit = maxChars or BugReportConfig.MaxLogLineLength
	if #raw > 2000 then
		local cut = 2000
		local nextByte = string.byte(raw, cut + 1)
		if nextByte and nextByte >= 128 and nextByte < 192 then
			while cut > 0 do
				local b = string.byte(raw, cut)
				if b >= 128 and b < 192 then
					cut -= 1
				else
					if b >= 192 then
						cut -= 1
					end
					break
				end
			end
		end
		raw = string.sub(raw, 1, cut)
	end
	local okUtf8, charLen = pcall(utf8.len, raw)
	if not okUtf8 or typeof(charLen) ~= "number" then
		return nil
	end
	local clean = BugReportConfig.trimAndCollapse(raw)
	if clean == "" then
		return nil
	end
	local okClean, cleanLen = pcall(utf8.len, clean)
	if not okClean or typeof(cleanLen) ~= "number" then
		return nil
	end
	return BugReportConfig.truncateUtf8(clean, limit)
end

function BugReportConfig.formatRelativeAgo(ageSec: number): string
	local age = math.max(0, math.floor(ageSec))
	if age < 60 then
		return string.format("%ds lalu", age)
	end
	local mins = math.floor(age / 60)
	local rem = age % 60
	if rem == 0 then
		return string.format("%dm lalu", mins)
	end
	return string.format("%dm%ds lalu", mins, rem)
end

function BugReportConfig.formatBreadcrumbDelta(ageSec: number): string
	local age = math.max(0, math.floor(ageSec))
	if age < 60 then
		return string.format("-%ds", age)
	end
	local mins = math.floor(age / 60)
	local rem = age % 60
	if rem == 0 then
		return string.format("-%dm", mins)
	end
	return string.format("-%dm%ds", mins, rem)
end

-- Tambahkan error/warning ke ring-buffer 5 menit (maks 5 entri unik terbaru; duplikat menaikkan count).
function BugReportConfig.pushLogEntry(
	buffer: { LogEntry },
	level: "ERR" | "WRN",
	rawMsg: any,
	nowSec: number
): { LogEntry }
	local clean = BugReportConfig.sanitizeLine(rawMsg, BugReportConfig.MaxLogLineLength)
	local cutoff = nowSec - BugReportConfig.LogWindowSec
	local nextList: { LogEntry } = {}
	local prevCount = 0

	for _, item in ipairs(buffer) do
		if typeof(item) == "table" and typeof(item.msg) == "string" and typeof(item.at) == "number" then
			if item.at >= cutoff and item.at <= nowSec + 5 then
				if clean and item.msg == clean and item.level == level then
					prevCount += math.max(1, math.floor(tonumber(item.count) or 1))
				else
					table.insert(nextList, {
						level = if item.level == "WRN" then "WRN" else "ERR",
						msg = item.msg,
						at = item.at,
						count = math.max(1, math.floor(tonumber(item.count) or 1)),
					})
				end
			end
		end
	end

	if clean then
		table.insert(nextList, 1, {
			level = if level == "WRN" then "WRN" else "ERR",
			msg = clean,
			at = nowSec,
			count = prevCount + 1,
		})
	end

	while #nextList > BugReportConfig.MaxLogEntries do
		table.remove(nextList)
	end

	return nextList
end

-- Ekstrak maks 5 error/warning unik terbaru dalam 5 menit terakhir dengan label waktu relatif.
function BugReportConfig.extractRecentLogs(buffer: { LogEntry }, nowSec: number): { string }
	local cutoff = nowSec - BugReportConfig.LogWindowSec
	local out: { string } = {}
	for _, item in ipairs(buffer) do
		if typeof(item) == "table" and typeof(item.msg) == "string" and typeof(item.at) == "number" then
			if item.at >= cutoff and item.at <= nowSec + 5 then
				local lvl = if item.level == "WRN" then "WRN" else "ERR"
				local cnt = math.max(1, math.floor(tonumber(item.count) or 1))
				local repeatTag = if cnt > 1 then string.format("(x%d) ", cnt) else ""
				local formatted = BugReportConfig.truncateUtf8(
					string.format("[%s][%s] %s%s", BugReportConfig.formatRelativeAgo(nowSec - item.at), lvl, repeatTag, item.msg),
					BugReportConfig.MaxLogLineLength
				)
				table.insert(out, formatted)
				if #out >= BugReportConfig.MaxLogEntries then
					break
				end
			end
		end
	end
	return out
end

-- Catat jejak aksi pemain (breadcrumb) dalam jendela 5 menit terakhir (maks 8 aksi terbaru, urutan kronologis).
function BugReportConfig.pushBreadcrumb(
	buffer: { BreadcrumbEntry },
	rawLabel: any,
	nowSec: number,
	rawOutcome: any?
): { BreadcrumbEntry }
	local label = BugReportConfig.sanitizeLine(rawLabel, 64)
	local outcome = if rawOutcome ~= nil then BugReportConfig.sanitizeLine(rawOutcome, 64) else nil
	local cutoff = nowSec - BugReportConfig.BreadcrumbWindowSec
	local nextList: { BreadcrumbEntry } = {}

	for _, item in ipairs(buffer) do
		if typeof(item) == "table" and typeof(item.label) == "string" and typeof(item.at) == "number" then
			if item.at >= cutoff and item.at <= nowSec + 5 then
				table.insert(nextList, {
					label = item.label,
					outcome = if typeof(item.outcome) == "string" then item.outcome else nil,
					at = item.at,
				})
			end
		end
	end

	if label then
		table.insert(nextList, {
			label = label,
			outcome = outcome,
			at = nowSec,
		})
	end

	while #nextList > BugReportConfig.MaxBreadcrumbs do
		table.remove(nextList, 1)
	end

	return nextList
end

-- Tempelkan hasil penolakan/peringatan server ke breadcrumb aksi terakhir jika masih dalam rentang <= maxGapSec.
function BugReportConfig.annotateLatestBreadcrumb(
	buffer: { BreadcrumbEntry },
	rawOutcome: any,
	nowSec: number,
	maxGapSec: number?
): { BreadcrumbEntry }
	local outcome = BugReportConfig.sanitizeLine(rawOutcome, 68)
	if not outcome then
		return buffer
	end
	local gap = maxGapSec or 2.5
	local count = #buffer
	if count > 0 then
		local latest = buffer[count]
		if typeof(latest) == "table" and typeof(latest.at) == "number" and (nowSec - latest.at) <= gap and latest.outcome == nil then
			local cloned: { BreadcrumbEntry } = {}
			for i = 1, count do
				local entry = buffer[i]
				table.insert(cloned, {
					label = entry.label,
					outcome = if i == count then outcome else entry.outcome,
					at = entry.at,
				})
			end
			return cloned
		end
	end
	return BugReportConfig.pushBreadcrumb(buffer, "Notif", nowSec, outcome)
end

-- Ekstrak maks 8 breadcrumb dalam 5 menit terakhir (kronologis: terlama -> terbaru, mis. "[-20s] Input IDPEL").
function BugReportConfig.extractRecentBreadcrumbs(buffer: { BreadcrumbEntry }, nowSec: number): { string }
	local cutoff = nowSec - BugReportConfig.BreadcrumbWindowSec
	local out: { string } = {}
	for _, item in ipairs(buffer) do
		if typeof(item) == "table" and typeof(item.label) == "string" and typeof(item.at) == "number" then
			if item.at >= cutoff and item.at <= nowSec + 5 then
				local delta = BugReportConfig.formatBreadcrumbDelta(nowSec - item.at)
				local line = if typeof(item.outcome) == "string" and item.outcome ~= ""
					then string.format("[%s] %s -> %s", delta, item.label, item.outcome)
					else string.format("[%s] %s", delta, item.label)
				table.insert(out, BugReportConfig.truncateUtf8(line, BugReportConfig.MaxBreadcrumbLength))
			end
		end
	end
	while #out > BugReportConfig.MaxBreadcrumbs do
		table.remove(out, 1)
	end
	return out
end

-- Validasi ketat payload submit dari RemoteEvent client.
function BugReportConfig.validateSubmitPayload(payload: any): (boolean, string?, ValidatedSubmit?)
	if typeof(payload) ~= "table" then
		return false, "Format laporan tidak valid.", nil
	end

	local rawCategory = payload.category
	if not BugReportConfig.isValidCategory(rawCategory) then
		return false, "Pilih kategori laporan yang tersedia dulu.", nil
	end

	local rawMessage = payload.message
	if typeof(rawMessage) ~= "string" then
		return false, "Isi laporan harus berupa teks.", nil
	end
	if #rawMessage > BugReportConfig.MaxRawMessageBytes then
		return false, string.format("Laporan terlalu panjang (maksimal %d karakter).", BugReportConfig.MaxMessageLength), nil
	end
	local okRawUtf8, rawCharLen = pcall(utf8.len, rawMessage)
	if not okRawUtf8 or typeof(rawCharLen) ~= "number" then
		return false, "Teks laporan mengandung karakter tidak didukung.", nil
	end

	local cleanMsg = BugReportConfig.trimAndCollapse(rawMessage)
	local okCleanUtf8, charCount = pcall(utf8.len, cleanMsg)
	if not okCleanUtf8 or typeof(charCount) ~= "number" then
		return false, "Teks laporan mengandung karakter tidak didukung.", nil
	end
	if charCount < BugReportConfig.MinMessageLength then
		return false, "Tulis laporan minimal 3 karakter agar mudah dicek.", nil
	end
	if charCount > BugReportConfig.MaxMessageLength then
		return false, string.format("Laporan maksimal %d karakter.", BugReportConfig.MaxMessageLength), nil
	end

	local device = BugReportConfig.sanitizeDevice(payload.device)
	local clientLogs: { string } = {}
	local rawLogs = if typeof(payload.clientLogs) == "table" then payload.clientLogs else payload.clientErrors
	if typeof(rawLogs) == "table" then
		for i = 1, BugReportConfig.MaxLogEntries do
			local line = BugReportConfig.sanitizeLine(rawLogs[i], BugReportConfig.MaxLogLineLength)
			if line then
				table.insert(clientLogs, line)
			end
		end
	end

	return true, nil, {
		category = rawCategory :: string,
		message = cleanMsg,
		device = device,
		clientLogs = clientLogs,
	}
end

-- Cek otorisasi Creator secara ketat (HANYA game.CreatorId atau aktif saat Studio).
function BugReportConfig.isCreatorUser(userId: any, creatorId: any, isStudio: boolean): boolean
	if isStudio == true then
		return true
	end
	if typeof(creatorId) ~= "number" or creatorId <= 0 then
		return false
	end
	if typeof(userId) ~= "number" or userId <= 0 then
		return false
	end
	return userId == creatorId
end

-- Fungsi murni non-yielding untuk DataStore:UpdateAsync (ring-buffer terbaru di indeks 1).
function BugReportConfig.appendToRingBuffer(existing: any, entry: any, maxItems: number?): { any }
	local cap = if typeof(maxItems) == "number" and maxItems >= 1
		then math.floor(maxItems)
		else BugReportConfig.MaxReports
	local result: { any } = {}
	local entryId = if typeof(entry) == "table" and typeof(entry.id) == "string" then entry.id else nil

	if typeof(entry) == "table" then
		table.insert(result, entry)
	end

	if typeof(existing) == "table" then
		for _, item in ipairs(existing) do
			if #result >= cap then
				break
			end
			if typeof(item) == "table" and typeof(item.id) == "string" then
				if not entryId or item.id ~= entryId then
					table.insert(result, item)
				end
			end
		end
	end

	return result
end

-- Fungsi murni non-yielding untuk menghapus 1 laporan berdasarkan id saat UpdateAsync.
function BugReportConfig.removeFromRingBuffer(existing: any, reportId: string): ({ any }, boolean)
	local result: { any } = {}
	local removed = false
	if typeof(existing) == "table" then
		for _, item in ipairs(existing) do
			if typeof(item) == "table" and typeof(item.id) == "string" then
				if item.id == reportId and not removed then
					removed = true
				else
					table.insert(result, item)
				end
			end
		end
	end
	return result, removed
end

return table.freeze(BugReportConfig)
