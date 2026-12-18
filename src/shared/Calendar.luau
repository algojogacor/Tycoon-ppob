--!strict
-- Kalender bersama server, selalu WIB. Jam operasional tetap pakai KampungClockTime.
local Calendar = {}
local WIB = 7 * 3600
local DAY = 86400
Calendar.months = {"Januari","Februari","Maret","April","Mei","Juni","Juli","Agustus","September","Oktober","November","Desember"}
Calendar.days = {"Senin","Selasa","Rabu","Kamis","Jumat","Sabtu","Minggu"}

function Calendar.at(unix: number)
	local localSeconds = math.floor(unix) + WIB
	local date = DateTime.fromUnixTimestamp(localSeconds):ToUniversalTime()
	local year, month, day = date.Year, date.Month, date.Day
	local nextYear = if month == 12 then year + 1 else year
	local nextMonth = month % 12 + 1
	local first = DateTime.fromUniversalTime(year, month, 1).UnixTimestamp
	local last = DateTime.fromUniversalTime(nextYear, nextMonth, 1).UnixTimestamp
	-- Epoch Kamis. Angka 1 selalu Senin, termasuk saat ganti tahun.
	local weekday = (math.floor(localSeconds / DAY) + 3) % 7 + 1
	return {
		year = year, month = month, day = day, weekday = weekday,
		first = (math.floor(first / DAY) + 3) % 7 + 1,
		count = math.round((last - first) / DAY),
		key = string.format("%04d-%02d-%02d", year, month, day),
	}
end

type ReturnType = typeof(Calendar.at(0))

function Calendar.eligible(id: string, date: ReturnType): boolean
	if id == "awal_bulan" then return date.day <= 5 end
	if id == "tanggal_tua" then return date.day >= 25 end
	if id == "jumat_berkah" then return date.weekday == 5 end
	return true
end

return table.freeze(Calendar)
