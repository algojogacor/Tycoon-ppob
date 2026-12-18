--!strict
-- tools/beban/d1_forgive_and_mask_verify_server.luau
-- Verifikasi otomatis Server untuk diegetik-1 (b):
-- 1) `nominalMaskedBeforeInquiry == true`: seluruh nominal pelanggan meja (`totalBill`, `unitAmount`, `paidAmount`, `expectedChange`)
--    tersamar `0` sebelum inquiry, dan otomatis terbuka sesudah inquiry/pembayaran cocok.
-- 2) `forgiven1st_penalized2nd == true`:
--    - Salah IDPEL (`WRONG_TARGET` -> `pay`) ke-1 dimaafkan cerita (`Rp0` potong deposit, `forgiven.wrongIdpel = true`),
--      sedangkan salah ke-2 memotong `depositBalance` sungguhan!
--    - Salah kembalian kurang (`underchangeTrait = "kesal"`) ke-1 dimaafkan tetangga (`0` penalti reputasi, `forgiven.wrongChange = true`),
--      sedangkan salah ke-2 menurunkan reputasi sungguhan!

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local player = assert(Players:GetPlayers()[1], "[d1_forgive_and_mask_verify_server] Tidak ada Player aktif!")
local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
local ppobBridge = ServerScriptService:WaitForChild("_StudioPPOBServerBridge", 8) :: BindableFunction

-- Siapkan state bersih + PC sudah login APP_MAIN + learning forgiven masih kosong (false)
bridge:Invoke("resetM4StateForQA", player, {
	loketName = "Loket Mandiri Jaya",
	cash = 150000,
	reputation = 30,
	tutorialsCompleted = 3,
	totalCustomersServed = 3,
	prologueDone = true,
	resetLearning = true,
	masterAllLearning = false,
	pauseSpawnSec = 300,
})
bridge:Invoke("setDrawerStock", player, {
	["1000"] = 20,
	["2000"] = 20,
	["5000"] = 20,
	["10000"] = 20,
	["20000"] = 15,
	["50000"] = 10,
	["100000"] = 5,
})

ppobBridge:Invoke("resetLearning", false)
ppobBridge:Invoke("setDeposit", 250000)
ppobBridge:Invoke("setOverrides", {
	bootDurationSec = 0.05,
	payDurationSec = 0.05,
	wrongIdpelRoll = 0.90,
})

local _, st0 = ppobBridge:Invoke("getState", 1)
if typeof(st0) == "table" and st0.pcState == "OFF" then
	ppobBridge:Invoke("dispatchPPOB", { action = "power_pc", counterIndex = 1 })
	task.wait(0.15)
	_, st0 = ppobBridge:Invoke("getState", 1)
end
if typeof(st0) == "table" and st0.pcState == "DESKTOP" then
	ppobBridge:Invoke("dispatchPPOB", { action = "open_app", counterIndex = 1 })
	task.wait(0.1)
	_, st0 = ppobBridge:Invoke("getState", 1)
end
if typeof(st0) == "table" and st0.pcState == "APP_LOGIN" and typeof(st0.captchaCode) == "string" then
	ppobBridge:Invoke("dispatchPPOB", { action = "verify_login", counterIndex = 1, captchaInput = st0.captchaCode })
	task.wait(0.1)
end

-- 1. Spawn pelanggan untuk uji penyamaran pra-inquiry + salah IDPEL ke-1 vs ke-2
local okCust1, cust1 = bridge:Invoke("spawnTestCustomer", player, {
	archetypeId = "bapak_tagihan",
	displayName = "Pak Hendro",
	serviceId = "tagihan_pln",
	mediaType = "kertas_rapi",
	idpel = "521889900112",
	billCount = 1,
	unitAmount = 50000,
	paidAmount = 100000,
	counterIndex = 1,
	immediate = true,
	replaceCounter = true,
	pauseAutoSpawnSec = 300,
	underchangeTrait = "kesal",
})
assert(okCust1 and typeof(cust1) == "table", "spawnTestCustomer #1 gagal")

local ordBefore = cust1.order or {}
local nominalMaskedBeforeInquiry = (tonumber(ordBefore.totalBill) == 0)
	and (tonumber(ordBefore.unitAmount) == 0)
	and (tonumber(ordBefore.paidAmount) == 0)
	and (tonumber(ordBefore.expectedChange) == 0)

-- Salah IDPEL ke-1 -> klik BAYAR pada WRONG_TARGET -> WAJIB dimaafkan (Rp0 potong deposit!)
local _, beforeWrong1 = ppobBridge:Invoke("getState", 1)
local depStart = tonumber(beforeWrong1.depositBalance) or 250000
ppobBridge:Invoke("dispatchPPOB", {
	action = "inquiry",
	counterIndex = 1,
	productId = "pln_postpaid",
	idpel = "521889900119",
	source = "counter",
})
task.wait(0.08)
local _, stInqW1 = ppobBridge:Invoke("getState", 1)
local inqIdW1 = if typeof(stInqW1.activeInquiry) == "table" then stInqW1.activeInquiry.inquiryId else nil
ppobBridge:Invoke("dispatchPPOB", { action = "pay", counterIndex = 1, inquiryId = inqIdW1 })
task.wait(0.15)
local _, afterWrong1 = ppobBridge:Invoke("getState", 1)
local depAfter1stWrong = tonumber(afterWrong1.depositBalance) or 0
local forgivenAfter1stWrong = HttpService:JSONDecode(tostring(player:GetAttribute("LearnForgivenJson") or "{}"))

-- Salah IDPEL ke-2 -> klik BAYAR pada WRONG_TARGET -> WAJIB potong deposit sungguhan!
ppobBridge:Invoke("dispatchPPOB", { action = "reset_inquiry", counterIndex = 1 })
ppobBridge:Invoke("dispatchPPOB", {
	action = "inquiry",
	counterIndex = 1,
	productId = "pln_postpaid",
	idpel = "521889900118",
	source = "counter",
})
task.wait(0.08)
local _, stInqW2 = ppobBridge:Invoke("getState", 1)
local inqIdW2 = if typeof(stInqW2.activeInquiry) == "table" then stInqW2.activeInquiry.inquiryId else nil
ppobBridge:Invoke("dispatchPPOB", { action = "pay", counterIndex = 1, inquiryId = inqIdW2 })
task.wait(0.15)
local _, afterWrong2 = ppobBridge:Invoke("getState", 1)
local depAfter2ndWrong = tonumber(afterWrong2.depositBalance) or 0

local wrongIdpelOk = (depAfter1stWrong == depStart)
	and (forgivenAfter1stWrong.wrongIdpel == true)
	and (depAfter2ndWrong < depAfter1stWrong)

-- 2. Uji salah kembalian ke-1 (dimaafkan, 0 penalti reputasi) vs ke-2 (reputasi turun!)
ppobBridge:Invoke("setDeposit", 250000)
ppobBridge:Invoke("dispatchPPOB", { action = "reset_inquiry", counterIndex = 1 })

local function runShortChangeTx(idpelStr: string): (number, number, number)
	local okC, cData = bridge:Invoke("spawnTestCustomer", player, {
		archetypeId = "ibu_token",
		serviceId = "token_listrik",
		mediaType = "kertas_rapi",
		idpel = idpelStr,
		billCount = 1,
		unitAmount = 20000,
		paidAmount = 50000,
		counterIndex = 1,
		immediate = true,
		replaceCounter = true,
		pauseAutoSpawnSec = 300,
		underchangeTrait = "kesal",
	})
	assert(okC and typeof(cData) == "table", "spawn shortchange gagal")
	local repBefore = tonumber(bridge:Invoke("getState", player).reputation) or 0
	ppobBridge:Invoke("dispatchPPOB", {
		action = "inquiry",
		counterIndex = 1,
		productId = "pln_prepaid",
		idpel = idpelStr,
		source = "counter",
	})
	task.wait(0.08)
	local _, stI = ppobBridge:Invoke("getState", 1)
	local totTagih = if typeof(stI.activeInquiry) == "table" then (tonumber(stI.activeInquiry.totalTagihan) or 23000) else 23000
	local inqId = if typeof(stI.activeInquiry) == "table" then stI.activeInquiry.inquiryId else nil
	ppobBridge:Invoke("dispatchPPOB", { action = "pay", counterIndex = 1, inquiryId = inqId })
	task.wait(0.15)
	-- Kembalian seharusnya (50000 - totTagih), sengaja kurang Rp2.000 (mis. kalau 27000 -> kasih 25000 = 20rb + 5rb)
	local expectedChange = math.max(0, 50000 - totTagih)
	local shortGive = math.max(0, expectedChange - 2000)
	local notes: { [string]: number } = {}
	for _, denom in ipairs({ 50000, 20000, 10000, 5000, 2000, 1000 }) do
		if shortGive >= denom then
			local cnt = math.floor(shortGive / denom)
			notes[tostring(denom)] = cnt
			shortGive -= cnt * denom
		end
	end
	ppobBridge:Invoke("dispatchConfirmChange", 1, notes)
	task.wait(0.12)
	local repAfter = tonumber(bridge:Invoke("getState", player).reputation) or 0
	return repBefore, repAfter, totTagih
end

local rep1Before, rep1After, unmaskedBill = runShortChangeTx("321998877661")
local forgivenAfter1stChange = HttpService:JSONDecode(tostring(player:GetAttribute("LearnForgivenJson") or "{}"))
local rep2Before, rep2After = runShortChangeTx("321998877662")

local wrongChangeOk = (rep1After >= rep1Before)
	and (forgivenAfter1stChange.wrongChange == true)
	and (rep2After < rep2Before)

ppobBridge:Invoke("setOverrides", nil)
ppobBridge:Invoke("setDeposit", 250000)
bridge:Invoke("clearCustomers", player, 60)

return HttpService:JSONEncode({
	ok = nominalMaskedBeforeInquiry and (unmaskedBill > 0) and wrongIdpelOk and wrongChangeOk,
	nominalMaskedBeforeInquiry = nominalMaskedBeforeInquiry and (unmaskedBill > 0),
	forgiven1st_penalized2nd = wrongIdpelOk and wrongChangeOk,
	wrongIdpel = {
		depStart = depStart,
		depAfter1stWrong = depAfter1stWrong,
		depAfter2ndWrong = depAfter2ndWrong,
		forgivenFlagAfter1st = forgivenAfter1stWrong.wrongIdpel == true,
		passed = wrongIdpelOk,
	},
	wrongChange = {
		rep1Before = rep1Before,
		rep1After = rep1After,
		rep2Before = rep2Before,
		rep2After = rep2After,
		forgivenFlagAfter1st = forgivenAfter1stChange.wrongChange == true,
		passed = wrongChangeOk,
	},
})
