--!strict
-- tools/beban/d1_stage_berkas_media_server.luau
-- Men-spawn pelanggan di Counter_1 dengan variasi media berkas fisik/lisan sesuai `Workspace:GetAttribute("_D1MediaStage")`:
--   "kertas_rapi" | "kertas_coretan" | "struk_lecek" | "kartu_resmi" | "lisan"
-- Sekaligus memverifikasi penyamaran nominal pra-inquiry (`totalBill == 0`, `paidAmount == 0`).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local player = assert(Players:GetPlayers()[1], "[d1_stage_berkas_media_server] Tidak ada Player aktif!")
local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
local ppobBridge = ServerScriptService:WaitForChild("_StudioPPOBServerBridge", 8) :: BindableFunction

local stage = tostring(Workspace:GetAttribute("_D1MediaStage") or "kertas_rapi")

-- Pastikan untuk kertas_coretan pemain sudah pernah melayani >= 2 warga agar angka ambigu 1/7 atau 0/6 aktif!
local stCur = bridge:Invoke("getState", player)
if stage == "kertas_coretan" and (tonumber(stCur.totalCustomersServed) or 0) < 3 then
	bridge:Invoke("resetM4StateForQA", player, {
		loketName = "Loket Mandiri Jaya",
		cash = 120000,
		reputation = 25,
		tutorialsCompleted = 4,
		totalCustomersServed = 4,
		prologueDone = true,
		pauseSpawnSec = 300,
	})
	ppobBridge:Invoke("setDeposit", 250000)
end

-- Pastikan PC sudah di APP_MAIN supaya bolak-balik phase "berkas" <-> "pc" dapat diuji langsung
local _, ppobSt = ppobBridge:Invoke("getState", 1)
if typeof(ppobSt) == "table" and ppobSt.pcState == "OFF" then
	ppobBridge:Invoke("setOverrides", { bootDurationSec = 0.2, payDurationSec = 0.4 })
	ppobBridge:Invoke("dispatchPPOB", { action = "power_pc", counterIndex = 1 })
	task.wait(0.3)
	_, ppobSt = ppobBridge:Invoke("getState", 1)
end
if typeof(ppobSt) == "table" and ppobSt.pcState == "DESKTOP" then
	ppobBridge:Invoke("dispatchPPOB", { action = "open_app", counterIndex = 1 })
	task.wait(0.15)
	_, ppobSt = ppobBridge:Invoke("getState", 1)
end
if typeof(ppobSt) == "table" and ppobSt.pcState == "APP_LOGIN" and typeof(ppobSt.captchaCode) == "string" then
	ppobBridge:Invoke("dispatchPPOB", { action = "verify_login", counterIndex = 1, captchaInput = ppobSt.captchaCode })
	task.wait(0.15)
end
ppobBridge:Invoke("dispatchPPOB", { action = "reset_inquiry", counterIndex = 1 })

local PRESETS: { [string]: { [string]: any } } = {
	kertas_rapi = {
		archetypeId = "ibu_token",
		displayName = "Bu Ratna",
		serviceId = "token_listrik",
		mediaType = "kertas_rapi",
		unitAmount = 50000,
		paidAmount = 100000,
	},
	kertas_coretan = {
		archetypeId = "bapak_tagihan",
		displayName = "Pak Maman",
		serviceId = "tagihan_pln",
		mediaType = "kertas_coretan",
		forceAmbiguous = true,
		idpel = "521734172461",
		unitAmount = 75000,
		paidAmount = 100000,
	},
	struk_lecek = {
		archetypeId = "pedagang_pasar",
		displayName = "Bu Tini",
		serviceId = "pdam",
		mediaType = "struk_lecek",
		unitAmount = 45000,
		paidAmount = 50000,
	},
	kartu_resmi = {
		archetypeId = "nenek_santai",
		displayName = "Mbah Marijan",
		serviceId = "bpjs",
		mediaType = "kartu_resmi",
		unitAmount = 35000,
		paidAmount = 50000,
	},
	lisan = {
		archetypeId = "mahasiswa_skripsi",
		displayName = "Mas Riko",
		serviceId = "pulsa",
		mediaType = "lisan",
		unitAmount = 25000,
		paidAmount = 50000,
	},
}

local cfg = PRESETS[stage] or PRESETS.kertas_rapi
local okCust, cust = bridge:Invoke("spawnTestCustomer", player, {
	archetypeId = cfg.archetypeId,
	displayName = cfg.displayName,
	serviceId = cfg.serviceId,
	mediaType = cfg.mediaType,
	forceAmbiguous = cfg.forceAmbiguous,
	idpel = cfg.idpel,
	billCount = 1,
	unitAmount = cfg.unitAmount,
	paidAmount = cfg.paidAmount,
	counterIndex = 1,
	immediate = true,
	replaceCounter = true,
	pauseAutoSpawnSec = 300,
})
assert(okCust == true and typeof(cust) == "table", "Gagal spawn media stage: " .. stage)
task.wait(0.25)

local ord = if typeof(cust.order) == "table" then cust.order else {}
local meta = if typeof(cust.ppobMeta) == "table" then cust.ppobMeta else {}
local masked = (tonumber(ord.totalBill) == 0)
	and (tonumber(ord.unitAmount) == 0)
	and (tonumber(ord.paidAmount) == 0)
	and (tonumber(ord.expectedChange) == 0)
	and (meta.transferAmount == nil)

return HttpService:JSONEncode({
	ok = true,
	stage = stage,
	customerId = cust.id,
	displayName = cust.displayName,
	idpel = ord.idpel,
	ppobMeta = meta,
	nominalMaskedBeforeInquiry = masked,
})
