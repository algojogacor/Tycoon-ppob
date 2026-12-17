--!strict
-- tools/m4_qa/m4_server_stress_verify.luau
-- Milestone 4 Automated Server-Side Verification & 6-Plot Stress Test (jalankan di Studio Server context saat Play mode):
-- 1. Audit Guardrail: 0 stray script, Workspace.StreamingEnabled == true, 6 Plot Persistent,
--    25 Remotes (18 C2S + 7 S2C), MonetizationConfig 10/10 id == 0 & harga draft utuh,
--    0 merek dunia nyata / IP Akhir Pekan Studio, 0 pemanggilan MarketplaceService di Client, single ProcessReceipt router.
-- 2. Uji MonetizationService:
--    - "draft:<itemKey>" via RequestBuyUpgrade & triggerDraftPrompt memicu toast draft Bahasa Indonesia tanpa error,
--      tidak pernah memanggil Marketplace ID 0, tidak memberikan grant gratis, dan tercatat di AnalyticsService.
--    - ProcessReceipt idempoten: PurchaseId sama dipanggil 2x -> panggilan ke-1 grant cash/boost/VIP + PurchaseGranted,
--      panggilan ke-2 0 grant tambahan + PurchaseGranted; plus spawn_vip_customer saat antrean penuh return
--      NotProcessedYet tanpa mencatat PurchaseId (lalu berhasil saat di-retry setelah antrean lega).
--    - Seluruh 5 GamePass perks terbukti nyata: x2_komisi (2x komisi), auto_collect (sapu baki -> saldo kas),
--      vip_loket (IsVIPLoket + 2x bobot VIP), extra_employee (kapasitas 3 kasir R15 termasuk Counter_1),
--      fast_process_2x (durasi PC & Printer 0.5x).
-- 3. Uji seluruh 4 event EventService (awal_bulan, tanggal_tua, mati_lampu_massal, jumat_berkah) +
--    AnalyticsService ring buffer terisi event lifecycle/onboarding, transaksi/economy, & klik draft.
-- 4. 6-Plot Simultaneous Stress Test: aktifkan seluruh 6 plot (Plot_1 pemain + Plot_2..Plot_6 sintetis)
--    lengkap dengan antrean pelanggan R15, kasir R15, & gangguan aktif; jalankan burst simultan dan buktikan
--    transaksi selesai di banyak plot dengan 0 error; lalu teardownAllSyntheticPlotsForTest() dan tegaskan
--    Plot_2..Plot_6 bersih (OwnerUserId == 0, 0 customer & 0 employee tersisa).
-- 5. Regresi Adversarial Security Fuzzing 18 Remote (0 error server & 0 mutasi state ilegal).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local issues: { string } = {}
local function check(cond: boolean, msg: string)
	if not cond then
		table.insert(issues, "FAIL: " .. msg)
	end
end

-- Tunggu hingga 8 detik untuk pemain solo Playtest + Character + _StudioTestBridge
local tStart = os.clock()
local player = Players:GetPlayers()[1]
while not player and os.clock() - tStart < 8 do
	task.wait(0.2)
	player = Players:GetPlayers()[1]
end
assert(player, "[m4_server_stress_verify] Tidak ada Player aktif di Play mode!")
if not player.Character then
	player.CharacterAdded:Wait()
end

local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8)
assert(bridge and bridge:IsA("BindableFunction"), "[m4_server_stress_verify] ServerScriptService._StudioTestBridge tidak ditemukan!")
local qaRemote = ReplicatedStorage:WaitForChild("_StudioQARemote", 5)
check(qaRemote ~= nil and qaRemote:IsA("RemoteFunction"), "ReplicatedStorage._StudioQARemote missing in Studio")
task.wait(0.6)

-- =============================================================================
-- 1) AUDIT GUARDRAIL: 0 STRAY SCRIPT, STREAMING, 6 PLOTS, 25 REMOTES, MONET ID==0, 0 BRANDS
-- =============================================================================
check(Workspace.StreamingEnabled == true, "Workspace.StreamingEnabled must be true")

local liveChars: { [Model]: boolean } = {}
for _, pl in ipairs(Players:GetPlayers()) do
	if pl.Character then
		liveChars[pl.Character] = true
	end
end
local function isInsideLiveChar(inst: Instance): boolean
	for ch in pairs(liveChars) do
		if inst:IsDescendantOf(ch) then
			return true
		end
	end
	return false
end

local assets = ReplicatedStorage:FindFirstChild("Assets")
for _, root in ipairs({ Workspace, ServerStorage, assets }) do
	if root then
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("LuaSourceContainer") and not isInsideLiveChar(d) then
				check(false, "Stray script: " .. d:GetFullName())
			end
		end
	end
end

local plotsFolder = Workspace:FindFirstChild("Plots")
check(plotsFolder ~= nil, "Workspace.Plots missing")
for i = 1, 6 do
	local p = plotsFolder and plotsFolder:FindFirstChild("Plot_" .. tostring(i))
	check(
		p ~= nil and p:IsA("Model") and p.ModelStreamingMode == Enum.ModelStreamingMode.Persistent,
		"Plot_" .. tostring(i) .. " missing or not Persistent"
	)
end

-- Audit seluruh 25 RemoteEvent (18 ClientToServer + 7 ServerToClient)
local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
check(remotesFolder ~= nil, "ReplicatedStorage.Remotes missing")
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local c2sCount = 0
local s2cCount = 0
for _, rName in pairs(RemotesContract.ClientToServer) do
	c2sCount += 1
	local r = remotesFolder and remotesFolder:FindFirstChild(rName)
	check(r ~= nil and r:IsA("RemoteEvent"), "Missing ClientToServer RemoteEvent: " .. rName)
end
for _, rName in pairs(RemotesContract.ServerToClient) do
	s2cCount += 1
	local r = remotesFolder and remotesFolder:FindFirstChild(rName)
	check(r ~= nil and r:IsA("RemoteEvent"), "Missing ServerToClient RemoteEvent: " .. rName)
end
check(c2sCount == 18, "Expected 18 ClientToServer remotes, got " .. tostring(c2sCount))
check(s2cCount == 7, "Expected 7 ServerToClient remotes, got " .. tostring(s2cCount))

-- Audit MonetizationConfig: seluruh 10 item wajib id == 0 & harga draft utuh
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local EXPECTED_DRAFT_PRICES: { [string]: number } = {
	x2_komisi = 199,
	auto_collect = 149,
	vip_loket = 399,
	extra_employee = 249,
	fast_process_2x = 149,
	cash_pack_small = 49,
	cash_pack_med = 99,
	cash_pack_large = 199,
	boost_komisi_30m = 49,
	spawn_vip_customer = 79,
}
local monetItemsChecked = 0
for gpKey, gp in pairs(MonetizationConfig.GamePasses) do
	monetItemsChecked += 1
	check(gp.id == 0, "MonetizationConfig.GamePasses." .. tostring(gpKey) .. " id ~= 0: " .. tostring(gp.id))
	check(
		gp.draftPriceRobux == EXPECTED_DRAFT_PRICES[gpKey],
		"MonetizationConfig.GamePasses." .. tostring(gpKey) .. " draftPriceRobux mutated!"
	)
end
for dpKey, dp in pairs(MonetizationConfig.DeveloperProducts) do
	monetItemsChecked += 1
	check(dp.id == 0, "MonetizationConfig.DeveloperProducts." .. tostring(dpKey) .. " id ~= 0: " .. tostring(dp.id))
	check(
		dp.draftPriceRobux == EXPECTED_DRAFT_PRICES[dpKey],
		"MonetizationConfig.DeveloperProducts." .. tostring(dpKey) .. " draftPriceRobux mutated!"
	)
end
check(monetItemsChecked == 10, "Expected 10 MonetizationConfig draft items, got " .. tostring(monetItemsChecked))

-- Audit 0 merek dunia nyata / IP Akhir Pekan Studio + single ProcessReceipt router + 0 MarketplaceService di client
local FORBIDDEN_BRAND_TOKENS = {
	"alfamart",
	"indomaret",
	"gopay",
	"shopeepay",
	"linkaja",
	"telkomsel",
	"indosat",
	"pertamina",
	"tokopedia",
	"bukalapak",
	"akhir pekan studio",
	"warnet life",
	"bakso simulator",
	"bocil kematian",
}

local function containsForbiddenBrand(rawText: string): string?
	local low = string.lower(rawText)
	for _, tok in ipairs(FORBIDDEN_BRAND_TOKENS) do
		if string.find(low, tok, 1, true) ~= nil then
			return tok
		end
	end
	return nil
end

for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("TextLabel") or d:IsA("TextButton") then
		local hit = containsForbiddenBrand(d.Text)
		if hit then
			check(false, string.format("Forbidden brand '%s' in Workspace UI %s", hit, d:GetFullName()))
		end
	elseif d:IsA("ProximityPrompt") then
		local hit = containsForbiddenBrand(d.ActionText .. " " .. d.ObjectText)
		if hit then
			check(false, string.format("Forbidden brand '%s' in ProximityPrompt %s", hit, d:GetFullName()))
		end
	end
end

local clientRoot = StarterPlayer:FindFirstChild("StarterPlayerScripts")
local serverRoot = ServerScriptService:FindFirstChild("Server")
local processReceiptAssignCount = 0

for _, codeRoot in ipairs({ ReplicatedStorage:FindFirstChild("Shared"), serverRoot, clientRoot }) do
	if codeRoot then
		local list = codeRoot:GetDescendants()
		table.insert(list, codeRoot)
		for _, inst in ipairs(list) do
			if inst:IsA("LuaSourceContainer") then
				local okSrc, srcText = pcall(function()
					return (inst :: any).Source
				end)
				if okSrc and typeof(srcText) == "string" then
					local hit = containsForbiddenBrand(srcText)
					if hit then
						check(false, string.format("Forbidden brand/IP '%s' in script %s", hit, inst:GetFullName()))
					end
					if codeRoot == serverRoot and string.find(srcText, "MarketplaceService.ProcessReceipt =", 1, true) ~= nil then
						processReceiptAssignCount += 1
					end
					if codeRoot == clientRoot and string.find(srcText, "GetService(\"MarketplaceService\")", 1, true) ~= nil then
						check(false, "Client script must not call MarketplaceService directly: " .. inst:GetFullName())
					end
				end
			end
		end
	end
end
check(processReceiptAssignCount == 1, "Expected exactly 1 MarketplaceService.ProcessReceipt assignment, got " .. tostring(processReceiptAssignCount))

-- =============================================================================
-- 2) UJI MonetizationService: DRAFT GUARD, IDEMPOTENT ProcessReceipt, & 5 GAMEPASS PERKS
-- =============================================================================
local okReset0 = bridge:Invoke("resetM4StateForQA", player, { cash = 50000, reputation = 25 })
check(okReset0 == true, "Initial resetM4StateForQA failed")
bridge:Invoke("clearAnalyticsEvents", player)

-- 2A. Draft "draft:<itemKey>" Guard (via RequestBuyUpgrade remote & triggerDraftPrompt)
local draftTestKeys = {
	"x2_komisi",
	"auto_collect",
	"vip_loket",
	"extra_employee",
	"fast_process_2x",
	"cash_pack_small",
	"cash_pack_med",
	"cash_pack_large",
	"boost_komisi_30m",
	"spawn_vip_customer",
}
for idx, itemKey in ipairs(draftTestKeys) do
	local viaRemote = (idx % 2 == 1)
	local okDraft, draftInfo = bridge:Invoke("triggerDraftPrompt", player, "draft:" .. itemKey, viaRemote)
	check(okDraft == true, string.format("Draft prompt failed for %s (viaRemote=%s): %s", itemKey, tostring(viaRemote), tostring(draftInfo)))
	if not viaRemote then
		check(
			typeof(draftInfo) == "string" and string.find(draftInfo, "ID = 0", 1, true) ~= nil,
			"Draft toast message missing 'ID = 0' for " .. itemKey
		)
	end
end
local stAfterDraft = bridge:Invoke("getState", player)
check(stAfterDraft.cash == 50000, "Draft clicks must NOT grant free cash! Got " .. tostring(stAfterDraft.cash))
check(next(stAfterDraft.ownedPasses) == nil, "Draft clicks must NOT unlock GamePasses!")

-- Invalid draft key must be cleanly rejected without error
local okBadDraft = bridge:Invoke("triggerDraftPrompt", player, "draft:item_palsu_999", false)
check(okBadDraft == false, "Unknown draft item key must return false")

-- 2B. Idempotent ProcessReceipt:
-- (i) Cash Pack (cash_pack_small = +Rp50.000): PurchaseId sama dipanggil 2x
local okRcptCash1, rcptCash1 = bridge:Invoke("simulateProcessReceipt", player, "cash_pack_small", "m4_rcpt_cash_001")
local okRcptCash2, rcptCash2 = bridge:Invoke("simulateProcessReceipt", player, "cash_pack_small", "m4_rcpt_cash_001")
check(
	okRcptCash1 == true
		and typeof(rcptCash1) == "table"
		and rcptCash1.decision == "PurchaseGranted"
		and rcptCash1.cash == 100000
		and rcptCash1.purchaseIdRecorded == true,
	"ProcessReceipt 1st call cash_pack_small failed: " .. tostring(rcptCash1 and rcptCash1.cash)
)
check(
	okRcptCash2 == true
		and typeof(rcptCash2) == "table"
		and rcptCash2.decision == "PurchaseGranted"
		and rcptCash2.cash == 100000
		and rcptCash2.processedReceiptsCount == 1,
	"ProcessReceipt 2nd duplicate call cash_pack_small was NOT idempotent! cash=" .. tostring(rcptCash2 and rcptCash2.cash)
)

-- (ii) Boost Komisi 30m (boost_komisi_30m = +1800 dtk): PurchaseId sama dipanggil 2x
local okRcptBoost1, rcptBoost1 = bridge:Invoke("simulateProcessReceipt", player, "boost_komisi_30m", "m4_rcpt_boost_001")
local okRcptBoost2, rcptBoost2 = bridge:Invoke("simulateProcessReceipt", player, "boost_komisi_30m", "m4_rcpt_boost_001")
check(
	okRcptBoost1 == true
		and typeof(rcptBoost1) == "table"
		and rcptBoost1.decision == "PurchaseGranted"
		and rcptBoost1.boostRemainingSec >= 1795
		and rcptBoost1.boostRemainingSec <= 1800,
	"ProcessReceipt 1st call boost_komisi_30m failed: rem=" .. tostring(rcptBoost1 and rcptBoost1.boostRemainingSec)
)
check(
	okRcptBoost2 == true
		and typeof(rcptBoost2) == "table"
		and rcptBoost2.decision == "PurchaseGranted"
		and rcptBoost2.boostRemainingSec <= 1800
		and rcptBoost2.processedReceiptsCount == 2,
	"ProcessReceipt 2nd duplicate call boost_komisi_30m stacked extra duration! rem=" .. tostring(rcptBoost2 and rcptBoost2.boostRemainingSec)
)
bridge:Invoke("setBoostRemaining", player, 0)

-- (iii) spawn_vip_customer saat antrean penuh -> NotProcessedYet TANPA catat PurchaseId, lalu retry sukses + idempoten!
bridge:Invoke("clearCustomers", player, 120)
for fillIdx = 1, 13 do
	bridge:Invoke("spawnTestCustomer", player, {
		archetypeId = "ibu_token",
		immediate = (fillIdx == 1),
		replaceCounter = false,
		pauseAutoSpawnSec = 120,
	})
end
local okVipFull, rcptVipFull = bridge:Invoke("simulateProcessReceipt", player, "spawn_vip_customer", "m4_rcpt_vip_001")
check(
	okVipFull == false
		and typeof(rcptVipFull) == "table"
		and rcptVipFull.decision == "NotProcessedYet"
		and rcptVipFull.purchaseIdRecorded == false
		and rcptVipFull.processedReceiptsCount == 2,
	"spawn_vip_customer when queue full MUST return NotProcessedYet without recording PurchaseId!"
)

-- Kosongkan antrean lalu retry PurchaseId yang sama -> wajib PurchaseGranted & panggilan ke-2 tidak spawn VIP ganda
bridge:Invoke("clearCustomers", player, 120)
local okVipRetry1, rcptVipRetry1 = bridge:Invoke("simulateProcessReceipt", player, "spawn_vip_customer", "m4_rcpt_vip_001")
local stAfterVip1 = bridge:Invoke("getState", player)
local okVipRetry2, rcptVipRetry2 = bridge:Invoke("simulateProcessReceipt", player, "spawn_vip_customer", "m4_rcpt_vip_001")
local stAfterVip2 = bridge:Invoke("getState", player)
check(
	okVipRetry1 == true
		and typeof(rcptVipRetry1) == "table"
		and rcptVipRetry1.decision == "PurchaseGranted"
		and rcptVipRetry1.purchaseIdRecorded == true
		and stAfterVip1.counterCustomers["1"] ~= nil
		and stAfterVip1.counterCustomers["1"].isVIP == true,
	"spawn_vip_customer retry after queue cleared failed to grant VIP!"
)
check(
	okVipRetry2 == true
		and typeof(rcptVipRetry2) == "table"
		and rcptVipRetry2.decision == "PurchaseGranted"
		and stAfterVip2.queueCount == 0,
	"spawn_vip_customer duplicate PurchaseId spawned a second VIP customer!"
)
bridge:Invoke("clearCustomers", player, 120)

-- 2C. Uji semua 5 GamePass Perks (x2_komisi, auto_collect, vip_loket, extra_employee, fast_process_2x)
bridge:Invoke("resetM4StateForQA", player, { cash = 50000, reputation = 25 })

-- Perk 1: x2_komisi (menggandakan komisi 2x)
local _, payBase = bridge:Invoke("evaluateOrderPayoutForTest", player, "token_listrik", false)
bridge:Invoke("setDraftPass", player, "x2_komisi", true)
local _, payX2 = bridge:Invoke("evaluateOrderPayoutForTest", player, "token_listrik", false)
check(
	typeof(payBase) == "table" and typeof(payX2) == "table" and payX2.commission == payBase.commission * 2,
	string.format("GamePass x2_komisi failed: base=%s x2=%s", tostring(payBase and payBase.commission), tostring(payX2 and payX2.commission))
)
bridge:Invoke("setDraftPass", player, "x2_komisi", false)

-- Perk 2: auto_collect (otomatis menyapu uang baki kasir ke saldo kas)
bridge:Invoke("setUpgrade", player, "plot_expand", 1)
bridge:Invoke("setUpgrade", player, "counter_unlock", 2)
bridge:Invoke("setUpgrade", player, "hire_kasir", 1)
bridge:Invoke("addTrayCash", player, 2, 45000)
local trayBeforeAuto = bridge:Invoke("getTrayCash", player)
local cashBeforeAuto = (bridge:Invoke("getState", player)).cash
bridge:Invoke("setDraftPass", player, "auto_collect", true)
local trayAfterAuto = bridge:Invoke("getTrayCash", player)
local cashAfterAuto = (bridge:Invoke("getState", player)).cash
check(
	trayBeforeAuto == 45000 and trayAfterAuto == 0 and cashAfterAuto == cashBeforeAuto + 45000,
	string.format("GamePass auto_collect failed: tray %s->%s, cash %s->%s", tostring(trayBeforeAuto), tostring(trayAfterAuto), tostring(cashBeforeAuto), tostring(cashAfterAuto))
)
bridge:Invoke("setDraftPass", player, "auto_collect", false)

-- Perk 3: vip_loket (atribut IsVIPLoket == true & bobot vip_juragan naik 2x)
local stBeforeVipPass = bridge:Invoke("getState", player)
bridge:Invoke("setDraftPass", player, "vip_loket", true)
local stAfterVipPass = bridge:Invoke("getState", player)
check(
	stBeforeVipPass.isVipLoket == false
		and stAfterVipPass.isVipLoket == true
		and stBeforeVipPass.vipArchetypeWeight > 0
		and stAfterVipPass.vipArchetypeWeight == stBeforeVipPass.vipArchetypeWeight * 2,
	string.format(
		"GamePass vip_loket failed: attr=%s weight %s->%s",
		tostring(stAfterVipPass.isVipLoket),
		tostring(stBeforeVipPass.vipArchetypeWeight),
		tostring(stAfterVipPass.vipArchetypeWeight)
	)
)
bridge:Invoke("setDraftPass", player, "vip_loket", false)

-- Perk 4: extra_employee (+1 slot kasir R15 otomatis hingga 3 kasir termasuk Counter_1)
bridge:Invoke("setUpgrade", player, "plot_expand", 2)
bridge:Invoke("setUpgrade", player, "counter_unlock", 3)
bridge:Invoke("setUpgrade", player, "hire_kasir", 2)
local stBeforeExtraEmp = bridge:Invoke("getState", player)
bridge:Invoke("setDraftPass", player, "extra_employee", true)
local stAfterExtraEmp = bridge:Invoke("getState", player)
local plot1Model = plotsFolder and plotsFolder:FindFirstChild("Plot_1")
check(
	stBeforeExtraEmp.effectiveEmployeeCap == 2
		and stBeforeExtraEmp.effectiveEmployeeCount == 2
		and stAfterExtraEmp.effectiveEmployeeCap == 3
		and stAfterExtraEmp.effectiveEmployeeCount == 3
		and plot1Model ~= nil
		and plot1Model:GetAttribute("ActiveEmployeeCount") == 3,
	"GamePass extra_employee failed to raise active R15 employees from 2 to 3!"
)
bridge:Invoke("setDraftPass", player, "extra_employee", false)

-- Perk 5: fast_process_2x (durasi PC & Printer 0.5x lebih cepat)
local stBeforeFast = bridge:Invoke("getState", player)
bridge:Invoke("setDraftPass", player, "fast_process_2x", true)
local stAfterFast = bridge:Invoke("getState", player)
check(
	math.abs(stAfterFast.pcProcessSec - stBeforeFast.pcProcessSec * 0.5) < 1e-4
		and math.abs(stAfterFast.printProcessSec - stBeforeFast.printProcessSec * 0.5) < 1e-4,
	string.format(
		"GamePass fast_process_2x failed: pc %s->%s, print %s->%s",
		tostring(stBeforeFast.pcProcessSec),
		tostring(stAfterFast.pcProcessSec),
		tostring(stBeforeFast.printProcessSec),
		tostring(stAfterFast.printProcessSec)
	)
)
bridge:Invoke("setDraftPass", player, "fast_process_2x", false)

-- =============================================================================
-- 3) UJI SEMUA 4 EVENT EventService & AnalyticsService RING BUFFER
-- =============================================================================
local EXPECTED_EVENTS: { { id: string, name: string, traffic: number, ewallet: number, disrupt: number, tip: number } } = {
	{ id = "awal_bulan", name = "Awal Bulan", traffic = 1.35, ewallet = 1.50, disrupt = 1.0, tip = 1.25 },
	{ id = "tanggal_tua", name = "Tanggal Tua", traffic = 1.15, ewallet = 0.75, disrupt = 1.0, tip = 0.85 },
	{ id = "mati_lampu_massal", name = "Mati Lampu Massal", traffic = 1.20, ewallet = 1.10, disrupt = 1.85, tip = 1.35 },
	{ id = "jumat_berkah", name = "Jumat Berkah", traffic = 1.25, ewallet = 1.30, disrupt = 0.65, tip = 1.40 },
}

local tipTanggalTua = 0
local tipJumatBerkah = 0

for _, spec in ipairs(EXPECTED_EVENTS) do
	local okEv, evPayload = bridge:Invoke("setActiveEvent", player, spec.id, 180)
	check(okEv == true and typeof(evPayload) == "table", "setActiveEvent failed for " .. spec.id)
	if typeof(evPayload) == "table" then
		check(
			evPayload.id == spec.id
				and evPayload.displayName == spec.name
				and math.abs(evPayload.billTrafficMult - spec.traffic) < 1e-4
				and math.abs(evPayload.ewalletMult - spec.ewallet) < 1e-4
				and math.abs(evPayload.disruptionRateMult - spec.disrupt) < 1e-4
				and math.abs(evPayload.tipMult - spec.tip) < 1e-4,
			"Event multiplier mismatch for " .. spec.id
		)
	end
	check(
		Workspace:GetAttribute("ActiveSeasonalEvent") == spec.id,
		"Workspace ActiveSeasonalEvent attribute mismatch for " .. spec.id
	)

	if spec.id == "tanggal_tua" then
		local _, payTT = bridge:Invoke("evaluateOrderPayoutForTest", player, "token_listrik", false)
		tipTanggalTua = if typeof(payTT) == "table" then payTT.tip else 0
	elseif spec.id == "jumat_berkah" then
		local _, payJB = bridge:Invoke("evaluateOrderPayoutForTest", player, "token_listrik", false)
		tipJumatBerkah = if typeof(payJB) == "table" then payJB.tip else 0
	end
end
check(
	tipJumatBerkah > tipTanggalTua and tipTanggalTua > 0,
	string.format("Event tipMult did not scale payout tip: jumat_berkah=%d vs tanggal_tua=%d", tipJumatBerkah, tipTanggalTua)
)

local okClearEv = bridge:Invoke("clearActiveEvent", player)
local curEvAfterClear, multsAfterClear = bridge:Invoke("getActiveEvent", player)
check(
	okClearEv == true
		and curEvAfterClear == nil
		and Workspace:GetAttribute("ActiveSeasonalEvent") == ""
		and typeof(multsAfterClear) == "table"
		and multsAfterClear.tipMult == 1.0
		and multsAfterClear.disruptionRateMult == 1.0,
	"clearActiveEvent did not restore default 1.0 multipliers!"
)

-- Beli 1 upgrade nyata via RequestBuyUpgrade & trigger 1 klik draft + 1 receipt agar AnalyticsService merekam seluruh kategori
bridge:Invoke("resetM4StateForQA", player, { cash = 80000, reputation = 25 })
local EconomyService = require(ServerScriptService.Server.EconomyService)
EconomyService.buyUpgrade(player, "sign_level")
bridge:Invoke("triggerDraftPrompt", player, "draft:vip_loket", false)
bridge:Invoke("simulateProcessReceipt", player, "cash_pack_med", "m4_rcpt_analytics_check")

local analyticsList = bridge:Invoke("getAnalyticsEvents", player)
check(typeof(analyticsList) == "table" and #analyticsList >= 5 and #analyticsList <= 200, "AnalyticsService ring buffer empty or out of bounds")
local hasLifecycleOrEvent = false
local hasEconomyEvent = false
local hasDraftEvent = false
if typeof(analyticsList) == "table" then
	for _, rec in ipairs(analyticsList) do
		if rec.category == "onboarding" or rec.eventName == "seasonal_event_started" or rec.eventName == "seasonal_event_ended" then
			hasLifecycleOrEvent = true
		end
		if rec.category == "economy" then
			hasEconomyEvent = true
			check((rec.amount or 0) > 0 and (rec.endingBalance or -1) >= 0, "Economy analytics event must have amount > 0 & endingBalance >= 0")
		end
		if rec.eventName == "monetization_draft_clicked" then
			hasDraftEvent = true
		end
	end
end
check(hasLifecycleOrEvent, "AnalyticsService ring buffer missing lifecycle/onboarding/seasonal event")
check(hasEconomyEvent, "AnalyticsService ring buffer missing economy source/sink event")
check(hasDraftEvent, "AnalyticsService ring buffer missing monetization_draft_clicked event")

-- =============================================================================
-- 4) 6-PLOT SIMULTANEOUS STRESS TEST (Plot_1 Pemain + Plot_2..Plot_6 Sintetis)
-- =============================================================================
bridge:Invoke("resetM4StateForQA", player, { cash = 150000, reputation = 30 })
bridge:Invoke("setUpgrade", player, "plot_expand", 2)
bridge:Invoke("setUpgrade", player, "counter_unlock", 3)
bridge:Invoke("setUpgrade", player, "hire_kasir", 2)
bridge:Invoke("setUpgrade", player, "pc_level", 5)
bridge:Invoke("setUpgrade", player, "printer_level", 5)
bridge:Invoke("setUpgrade", player, "seating_level", 2)
bridge:Invoke("setUpgrade", player, "qris_unlock", 1)
bridge:Invoke("setActiveEvent", player, "awal_bulan", 180)

-- Tempatkan pelanggan langsung di Counter_2 & Counter_3 Plot_1 agar kedua kasir R15 Plot_1 juga memproses simultan
bridge:Invoke("clearCustomers", player, 8)
for _, cIdx in ipairs({ 2, 3, 1 }) do
	bridge:Invoke("spawnTestCustomer", player, {
		archetypeId = "ibu_token",
		counterIndex = cIdx,
		immediate = true,
		replaceCounter = true,
		pauseAutoSpawnSec = 8,
	})
end
bridge:Invoke("spawnTestCustomer", player, {
	archetypeId = "karyawan_qris",
	immediate = false,
	replaceCounter = false,
	pauseAutoSpawnSec = 8,
})

-- Aktifkan Plot_2..Plot_6 sintetis lengkap antrean R15, kasir R15, & gangguan aktif
local okAct6, act6Info = bridge:Invoke("activateSyntheticPlots", player, {
	initialCustomers = 4,
	extraEmployee = true,
	autoCollect = true,
	fastEquip = true,
	withDisruptions = true,
	pauseAutoSpawnSec = 4.0,
})
check(
	okAct6 == true and typeof(act6Info) == "table" and act6Info.activatedCount == 5,
	"activateSyntheticPlots failed to activate all 5 vacant plots (Plot_2..Plot_6)"
)

local okBefore6, before6 = bridge:Invoke("getSixPlotsStatus", player)
check(
	okBefore6 == true and typeof(before6) == "table" and before6.activePlotCount == 6,
	"Expected 6/6 plots active simultaneously, got " .. tostring(before6 and before6.activePlotCount)
)

local preEarnByPlot: { [number]: number } = {}
local preRepByPlot: { [number]: number } = {}
local preDisruptTotal = 0
if typeof(before6) == "table" and typeof(before6.plots) == "table" then
	for idx = 1, 6 do
		local pInfo = before6.plots[tostring(idx)]
		check(pInfo ~= nil and pInfo.ownerUserId ~= 0, "Plot_" .. tostring(idx) .. " OwnerUserId == 0 during 6-plot stress")
		if pInfo then
			preEarnByPlot[idx] = (pInfo.lifetimeCommission or 0) + (pInfo.trayCash or 0)
			preRepByPlot[idx] = pInfo.reputation or 0
			preDisruptTotal += (pInfo.disruptionCount or 0)
			check(pInfo.totalCustomers >= 3, "Plot_" .. tostring(idx) .. " has < 3 customers at stress start")
			check(pInfo.activeEmployees >= 2, "Plot_" .. tostring(idx) .. " has < 2 active R15 cashiers at stress start")
		end
	end
end
check(preDisruptTotal >= 2, "Expected active disruptions during 6-plot stress test, got " .. tostring(preDisruptTotal))

-- Jalankan burst simultan (~3.8s minimum s.d. maks 6.4s untuk siklus penuh PC + DotMatrix Print di banyak plot)
local burstStart = os.clock()
local completedPlotCount = 0
local after6: any = nil
while os.clock() - burstStart < 6.4 do
	task.wait(0.45)
	if os.clock() - burstStart >= 3.6 then
		local _, snap6 = bridge:Invoke("getSixPlotsStatus", player)
		after6 = snap6
		completedPlotCount = 0
		if typeof(snap6) == "table" and typeof(snap6.plots) == "table" then
			for idx = 1, 6 do
				local pInfo = snap6.plots[tostring(idx)]
				if pInfo then
					local nowEarn = (pInfo.lifetimeCommission or 0) + (pInfo.trayCash or 0)
					if nowEarn > (preEarnByPlot[idx] or 0) and (pInfo.reputation or 0) > (preRepByPlot[idx] or 0) then
						completedPlotCount += 1
					end
				end
			end
		end
		if completedPlotCount >= 5 then
			break
		end
	end
end
local burstElapsed = os.clock() - burstStart
check(
	completedPlotCount >= 4,
	string.format("6-Plot Stress burst completed transactions on only %d/6 plots after %.2fs", completedPlotCount, burstElapsed)
)

-- Teardown seluruh plot sintetis & verifikasi Plot_2..Plot_6 100% bersih
local okTear6, tear6Info = bridge:Invoke("teardownSyntheticPlots", player)
check(
	okTear6 == true and typeof(tear6Info) == "table" and tear6Info.cleanedCount == 5,
	"teardownSyntheticPlots did not clean all 5 synthetic plots: " .. tostring(tear6Info and tear6Info.cleanedCount)
)
local okClean6, clean6 = bridge:Invoke("getSixPlotsStatus", player)
check(okClean6 == true and typeof(clean6) == "table" and clean6.activePlotCount == 1, "Post-teardown activePlotCount ~= 1")
if typeof(clean6) == "table" and typeof(clean6.plots) == "table" then
	local p1 = clean6.plots["1"]
	check(p1 ~= nil and p1.ownerUserId == player.UserId, "Plot_1 human owner lost after synthetic teardown!")
	for idx = 2, 6 do
		local pSynth = clean6.plots[tostring(idx)]
		check(
			pSynth ~= nil
				and pSynth.ownerUserId == 0
				and pSynth.isSynthetic == false
				and pSynth.totalCustomers == 0
				and pSynth.activeEmployees == 0
				and pSynth.counterAttrEmployees == 0
				and pSynth.disruptionCount == 0,
			string.format(
				"Plot_%d not clean after teardown: owner=%s cust=%s emp=%s disrupt=%s",
				idx,
				tostring(pSynth and pSynth.ownerUserId),
				tostring(pSynth and pSynth.totalCustomers),
				tostring(pSynth and pSynth.activeEmployees),
				tostring(pSynth and pSynth.disruptionCount)
			)
		)
	end
end
bridge:Invoke("clearActiveEvent", player)

-- =============================================================================
-- 5) REGRESI FUZZING 18 REMOTE (0 ERROR SERVER & 0 MUTASI STATE ILEGAL)
-- =============================================================================
local okFuzz, fuzzReport = bridge:Invoke("fuzzAll18Remotes", player)
check(okFuzz == true and typeof(fuzzReport) == "table", "18-Remote Adversarial Security Fuzzing failed!")
local fuzzCalls = 0
if typeof(fuzzReport) == "table" then
	fuzzCalls = tonumber(fuzzReport.totalInvocations) or 0
	check(fuzzReport.remotesTested == 18, "Expected 18 remotes fuzzed, got " .. tostring(fuzzReport.remotesTested))
	if typeof(fuzzReport.errors) == "table" and #fuzzReport.errors > 0 then
		for _, eMsg in ipairs(fuzzReport.errors) do
			check(false, "Fuzz server error: " .. tostring(eMsg))
		end
	end
	if typeof(fuzzReport.mutations) == "table" and #fuzzReport.mutations > 0 then
		for _, mMsg in ipairs(fuzzReport.mutations) do
			check(false, "Fuzz illegal state mutation: " .. tostring(mMsg))
		end
	end
end

-- =============================================================================
-- 6) PULIHKAN BASELINE BERSIH DI PLOT_1 UNTUK m4_client_bounds_verify.luau
-- =============================================================================
bridge:Invoke("resetM4StateForQA", player, { cash = 120000, reputation = 35 })
local plot1 = plotsFolder and plotsFolder:FindFirstChild("Plot_1")
local c1 = plot1 and plot1:FindFirstChild("Counters") and plot1.Counters:FindFirstChild("Counter_1")
if c1 and player.Character then
	local empSpot = c1:FindFirstChild("EmployeeSpot") :: BasePart?
	local custSpot = c1:FindFirstChild("CustomerSpot") :: BasePart?
	if empSpot and custSpot then
		local standPos = empSpot.Position + Vector3.new(0, 3.0, 0)
		local lookPos = Vector3.new(custSpot.Position.X, standPos.Y, custSpot.Position.Z)
		player.Character:PivotTo(CFrame.lookAt(standPos, lookPos))
	end
end

local summary = string.format(
	"M4_SERVER_STRESS_VERIFY SUMMARY: Issues=%d | Remotes=%dC2S+%dS2C | MonetDraft=%d/10(id=0) | IdempotentReceipts=OK(Cash+Boost+VIPFullRetry) | Passes=5/5 | Events=4/4 | AnalyticsBuf=%d | Stress6Plots=%d/6Completed(%.2fs)+CleanTeardown | Fuzz=18Remotes(%dCalls,0Err,0Mut)",
	#issues,
	c2sCount,
	s2cCount,
	monetItemsChecked,
	if typeof(analyticsList) == "table" then #analyticsList else 0,
	completedPlotCount,
	burstElapsed,
	fuzzCalls
)
if #issues > 0 then
	return summary .. "\n" .. table.concat(issues, "\n")
end
return summary .. "\nVERDICT: ALL M4 SERVER & 6-PLOT STRESS VERIFICATION CHECKS PASSED!"
