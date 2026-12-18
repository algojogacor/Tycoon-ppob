-- Studio, server. Tanggal di tesis uji dinyatakan dalam waktu UTC.
local Calendar = require(game.ReplicatedStorage.Shared.Calendar)
local function date(y,m,d,h,n)
	return Calendar.at(DateTime.fromUniversalTime(y,m,d,h,n,0).UnixTimestamp)
end
local leap=date(2024,2,29,1,0)
assert(leap.count==29 and leap.first==4 and leap.weekday==4)
assert(date(2026,2,1,0,0).count==28)
assert(date(2026,12,31,16,59).key=="2026-12-31")
assert(date(2026,12,31,17,0).key=="2027-01-01")
local fri=date(2026,12,18,0,0)
assert(Calendar.eligible("jumat_berkah",fri) and not Calendar.eligible("jumat_berkah",date(2026,12,19,0,0)))
for d=1,31 do
	local t=date(2026,12,d,0,0)
	assert(Calendar.eligible("awal_bulan",t)==(d<=5))
	assert(Calendar.eligible("tanggal_tua",t)==(d>=25))
end
return game.HttpService:JSONEncode({wib=Calendar.at(DateTime.now().UnixTimestamp),daysChecked=31,leap=true,newYearWIB=true,friday=true})
