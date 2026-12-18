-- tools/cerita_qa/01b_boot_pc_and_printer_server.luau (Server)
-- Membersihkan gangguan acak (MCB/Kucing), memastikan loket BUKA, menyalakan PC Counter_1 sampai APP_MAIN,
-- menyalakan Power Printer ON, serta memastikan stok pecahan kecil di laci tersedia agar transaksi nyata
-- di Prolog, Bab 1, Bab 2, dan Bab 3 berjalan mulus tanpa gagal kembalian.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local pl = Players:GetPlayers()[1]
assert(pl, "Tidak ada player aktif")

local testBridge = ServerScriptService:FindFirstChild("_StudioTestBridge") :: BindableFunction?
local storyBridge = ServerScriptService:FindFirstChild("_StudioStoryServerBridge") :: BindableFunction?
if testBridge then
	testBridge:Invoke("clearDisruptions", pl)
	testBridge:Invoke("setRestMode", pl, false)
	-- Jika uang lembaran besar sudah menumpuk di laci setelah beberapa pelanggan, pastikan pecahan 1k/2k/5k cukup
	-- dengan menukar pecahan setara nilai (tanpa menambah cash pemain sama sekali).
	local gSt = testBridge:Invoke("getState", pl)
	if typeof(gSt) == "table" and typeof(gSt.drawerStock) == "table" then
		local ds = gSt.drawerStock
		local c1k = tonumber(ds["1000"]) or 0
		local c2k = tonumber(ds["2000"]) or 0
		local c5k = tonumber(ds["5000"]) or 0
		if c1k < 6 or c2k < 6 or c5k < 5 then
			testBridge:Invoke("setDrawerStock", pl, {
				["1000"] = math.max(c1k, 12),
				["2000"] = math.max(c2k, 12),
				["5000"] = math.max(c5k, 10),
				["10000"] = math.max(tonumber(ds["10000"]) or 0, 6),
				["20000"] = math.max(tonumber(ds["20000"]) or 0, 3),
				["50000"] = tonumber(ds["50000"]) or 0,
				["100000"] = tonumber(ds["100000"]) or 0,
			})
		end
	end
end
if storyBridge then
	storyBridge:Invoke("clearStoryCustomerCooldown")
end

local ppobBridge = ServerScriptService:FindFirstChild("_StudioPPOBServerBridge") :: BindableFunction?
if not ppobBridge then
	return HttpService:JSONEncode({ skipped = true, reason = "no _StudioPPOBServerBridge" })
end

local function getSt()
	local _, st = ppobBridge:Invoke("getState", 1)
	return st
end

local st = getSt()
if st and (st.pcState == "OFF" or st.pcState == "BSOD" or st.pcState == "BOOTING") then
	if st.pcState == "OFF" then
		ppobBridge:Invoke("dispatchPPOB", { action = "power_pc", counterIndex = 1 })
	end
	local deadline = os.clock() + 5
	while os.clock() < deadline do
		st = getSt()
		if st and st.pcState ~= "BOOTING" and st.pcState ~= "OFF" then
			break
		end
		task.wait(0.15)
	end
end

st = getSt()
if st and st.pcState == "DESKTOP" then
	ppobBridge:Invoke("dispatchPPOB", { action = "open_app", counterIndex = 1 })
	task.wait(0.15)
	st = getSt()
end

if st and st.pcState == "APP_LOGIN" and typeof(st.captchaCode) == "string" and st.captchaCode ~= "" then
	ppobBridge:Invoke("dispatchPPOB", {
		action = "verify_login",
		counterIndex = 1,
		captchaInput = st.captchaCode,
	})
	task.wait(0.15)
end

ppobBridge:Invoke("dispatchPPOB", { action = "toggle_printer", counterIndex = 1, state = true })
task.wait(0.15)
st = getSt()

return HttpService:JSONEncode({
	pcState = if st then st.pcState else "nil",
	printerPowerOn = if st then st.printerPowerOn else false,
})
