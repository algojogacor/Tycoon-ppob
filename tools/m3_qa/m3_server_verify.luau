--!strict
-- tools/m3_qa/m3_server_verify.luau
-- Milestone 3 + v1.1 Retention Automated Server-Side Playtest Verification (jalankan di Studio Server context saat Play mode):
-- 1. Audit guardrail dunia & proyek: 0 stray script, Workspace.StreamingEnabled == true, 6 Plots Persistent,
--    25 Remotes lengkap, 0 merek dunia nyata / IP Akhir Pekan Studio, MonetizationConfig semua id == 0.
-- 2. Test DataService: session lock JobId & Studio Store Guard aktif tanpa error merah, round-trip simulateDataRoundTrip,
--    dan migrasi lossless SCHEMA_VERSION 1 -> 2 (reconcile menambah field M3 tanpa menghilangkan cash/upgrades/loketName + sanitasi NaN/negatif).
-- 3. Test Offline Earnings: hire_kasir == 0 -> 0; hire_kasir >= 1 & 2 menit (< 5m) -> 0; hire_kasir >= 1 & 10 jam ->
--    ter-cap tepat 4 jam (240 menit / 14400 dtk) dan dikalikan rebirthMultiplier.
-- 4. Test VIP Sultan (vip_juragan): spawn via test bridge -> atribut isVIP == true & perhitungan komisi 3x / tip 2.5x.
-- 5. Test Daily Streak 7 Hari (klaim Hari 1 + tolak double-claim < 20 jam), Quest Harian & Misi Warga,
--    Redeem Code ("  loketbaru  " -> trim+uppercase sukses, klaim kedua ditolak), Customerpedia (servedCount naik)
--    & Struk Emas (goldenReceiptBonusMult naik +1% per Struk Emas unik).
-- 6. Test Rebirth Simpan QoL: cash < 1.000.000 ditolak; cash >= 1.000.000 -> Rebirth 1 (rebirthCount == 1,
--    rebirthMultiplier == 1.75, gelar Juragan Kampung), qris_unlock + drawer_level/cash_drawer_cap + loketName +
--    customerpedia + goldenReceipts TETAP TERSIMPAN, cash == 0 & upgrade non-QoL + visual 3D plot reset bersih,
--    dan buktikan Run 2 payout lebih tinggi 1.75x.
-- 7. 18-Remote Adversarial Security Fuzzing: kirim input berbahaya (nil, NaN, math.huge, -999999, "hack", {nested={1}}, 999)
--    ke SELURUH ke-18 remote ClientToServer -> wajib 0 error server & 0 mutasi state ilegal!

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
assert(player, "[m3_server_verify] Tidak ada Player aktif di Play mode!")
if not player.Character then
	player.CharacterAdded:Wait()
end

local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8)
assert(bridge and bridge:IsA("BindableFunction"), "[m3_server_verify] ServerScriptService._StudioTestBridge tidak ditemukan!")
local qaRemote = ReplicatedStorage:WaitForChild("_StudioQARemote", 5)
check(qaRemote ~= nil and qaRemote:IsA("RemoteFunction"), "ReplicatedStorage._StudioQARemote missing in Studio")
task.wait(0.8)

-- =============================================================================
-- 1) AUDIT GUARDRAIL: 0 STRAY SCRIPT, STREAMING, 0 MEREK ASLI/IP, MONETIZATION ID==0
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

-- Audit MonetizationConfig: seluruh GamePasses & DeveloperProducts wajib id == 0
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local monetItemsChecked = 0
for gpKey, gp in pairs(MonetizationConfig.GamePasses) do
	monetItemsChecked += 1
	check(gp.id == 0, "MonetizationConfig.GamePasses." .. tostring(gpKey) .. " id ~= 0: " .. tostring(gp.id))
end
for dpKey, dp in pairs(MonetizationConfig.DeveloperProducts) do
	monetItemsChecked += 1
	check(dp.id == 0, "MonetizationConfig.DeveloperProducts." .. tostring(dpKey) .. " id ~= 0: " .. tostring(dp.id))
end
check(monetItemsChecked == 10, "Expected 10 MonetizationConfig draft items, got " .. tostring(monetItemsChecked))

-- Audit 0 merek dunia nyata / IP Akhir Pekan Studio pada teks dunia & sumber modul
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
for _, codeRoot in ipairs({ ReplicatedStorage:FindFirstChild("Shared"), ServerScriptService:FindFirstChild("Server"), clientRoot }) do
	if codeRoot then
		for _, inst in ipairs(codeRoot:GetDescendants()) do
			if inst:IsA("LuaSourceContainer") then
				local okSrc, srcText = pcall(function()
					return (inst :: any).Source
				end)
				if okSrc and typeof(srcText) == "string" then
					local hit = containsForbiddenBrand(srcText)
					if hit then
						check(false, string.format("Forbidden brand/IP '%s' in script %s", hit, inst:GetFullName()))
					end
				end
			end
		end
	end
end

-- =============================================================================
-- 2) TEST DataService: STUDIO STORE GUARD, SESSION LOCK, ROUND-TRIP & MIGRASI V1->V2
-- =============================================================================
local okReset0 = bridge:Invoke("resetM3StateForQA", player, { cash = 245000, reputation = 37 })
check(okReset0 == true, "Initial resetM3StateForQA failed")

local leaderstats = player:FindFirstChild("leaderstats")
check(
	leaderstats ~= nil
		and leaderstats:FindFirstChild("Komisi") ~= nil
		and leaderstats:FindFirstChild("Rebirth") ~= nil,
	"Player.leaderstats (Komisi & Rebirth) missing"
)

bridge:Invoke("setUpgrade", player, "qris_unlock", 1)
bridge:Invoke("setUpgrade", player, "sign_level", 2)
local okPreCode = bridge:Invoke("redeemCode", player, "STRUKEMAS")
check(okPreCode == true, "Pre-roundtrip redeemCode STRUKEMAS failed")
local okPreGold = bridge:Invoke("unlockGoldenReceipt", player, "ibu_token")
check(okPreGold == true, "Pre-roundtrip unlockGoldenReceipt(ibu_token) failed")

local okRt, rtInfo = bridge:Invoke("simulateDataRoundTrip", player)
check(okRt == true and typeof(rtInfo) == "table", "simulateDataRoundTrip failed: " .. tostring(rtInfo))
if typeof(rtInfo) == "table" then
	check(
		rtInfo.storeName == "PPOB_StudioSandbox_v2" or rtInfo.storeName == "InMemoryMock_v2",
		"Studio Store Guard violated! Got live store name: " .. tostring(rtInfo.storeName)
	)
	check(
		typeof(rtInfo.serverJobId) == "string" and #rtInfo.serverJobId > 0,
		"DataService session lock serverJobId empty"
	)
	local rtData = rtInfo.roundTripped
	check(typeof(rtData) == "table" and rtData.schemaVersion == 2, "Round-trip schemaVersion ~= 2")
	if typeof(rtData) == "table" then
		check(rtData.cash == 255000, "Round-trip cash mismatch: " .. tostring(rtData.cash))
		check(rtData.reputation == 40, "Round-trip reputation mismatch: " .. tostring(rtData.reputation))
		check(rtData.loketName == "Loket Mandiri Jaya", "Round-trip loketName mismatch")
		check(
			rtData.upgrades and rtData.upgrades.qris_unlock == 1 and rtData.upgrades.sign_level == 2,
			"Round-trip upgrades lost"
		)
		check(
			rtData.redeemedCodes and rtData.redeemedCodes.STRUKEMAS == true,
			"Round-trip redeemedCodes.STRUKEMAS lost"
		)
		check(
			rtData.goldenReceipts and rtData.goldenReceipts.ibu_token == true and rtData.goldenReceiptCount == 1,
			"Round-trip goldenReceipts lost"
		)
	end

	-- Verifikasi migrasi lossless SCHEMA_VERSION 1 -> 2 + sanitasi NaN/negatif
	check(rtInfo.v1MigrationOk == true, "DataTemplate.reconcile SCHEMA_VERSION 1->2 migration check failed")
	local v1Mig = rtInfo.v1Migrated
	if typeof(v1Mig) == "table" then
		check(v1Mig.schemaVersion == 2, "v1->v2 schemaVersion ~= 2")
		check(v1Mig.loketName == "Loket Pusaka V1", "v1->v2 lost loketName")
		check(v1Mig.cash == 543210, "v1->v2 lost cash")
		check(v1Mig.upgrades and v1Mig.upgrades.drawer_level == 2, "v1->v2 legacy cash_drawer_cap->drawer_level failed")
		check(v1Mig.upgrades and v1Mig.upgrades.hire_kasir == 1, "v1->v2 legacy employee_count->hire_kasir failed")
		check(v1Mig.upgrades and v1Mig.upgrades.qris_unlock == 1, "v1->v2 lost qris_unlock")
		check(v1Mig.permenUsedCount == 0 and v1Mig.boostExpiresAt == 0, "v1->v2 negative/NaN sanitization failed")
	end
end

-- =============================================================================
-- 3) TEST OFFLINE EARNINGS (0 KASIR, <5 MENIT, CAP 4 JAM = 14.400 DTK, REBIRTH MULT)
-- =============================================================================
bridge:Invoke("resetM3StateForQA", player, { cash = 10000, reputation = 20 })

-- (a) hire_kasir == 0 -> wajib 0 meskipun 10 jam offline
local okOff0, offInfo0 = bridge:Invoke("simulateOfflineEarnings", player, 36000)
check(
	okOff0 == true and typeof(offInfo0) == "table" and offInfo0.amount == 0 and offInfo0.cappedSeconds == 0,
	"Offline earnings with hire_kasir==0 must be 0"
)

-- Aktifkan 1 kasir pegawai (hire_kasir = 1, plot_expand = 0 sementara via setUpgrade? gunakan prasyarat resmi plot_expand=1, counter_unlock=2, hire_kasir=1)
bridge:Invoke("setUpgrade", player, "plot_expand", 1)
bridge:Invoke("setUpgrade", player, "counter_unlock", 2)
bridge:Invoke("setUpgrade", player, "hire_kasir", 1)

-- (b) hire_kasir >= 1 & 2 menit (120 dtk < 300 dtk) -> wajib 0
local okOff2m, offInfo2m = bridge:Invoke("simulateOfflineEarnings", player, 120)
check(
	okOff2m == true and typeof(offInfo2m) == "table" and offInfo2m.amount == 0 and offInfo2m.cappedSeconds == 0,
	"Offline earnings for 2 minutes (< 5m) must be 0"
)

-- (c) hire_kasir >= 1 & 10 jam (36000 dtk) -> ter-cap tepat 4 jam (240 menit / 14400 dtk)
local okOff4hDry, offInfo4h = bridge:Invoke("simulateOfflineEarnings", player, 14400, true)
local okOff10h, offInfo10h = bridge:Invoke("simulateOfflineEarnings", player, 36000)
check(
	okOff4hDry == true
		and okOff10h == true
		and typeof(offInfo4h) == "table"
		and typeof(offInfo10h) == "table"
		and offInfo10h.cappedSeconds == 14400
		and offInfo10h.amount > 0
		and offInfo10h.amount == offInfo4h.amount,
	string.format(
		"Offline earnings 10h cap mismatch: cappedSec=%s amt10h=%s amt4h=%s",
		tostring(offInfo10h and offInfo10h.cappedSeconds),
		tostring(offInfo10h and offInfo10h.amount),
		tostring(offInfo4h and offInfo4h.amount)
	)
)

-- (d) Dikalikan rebirthMultiplier (Rebirth 1 -> 1.75x)
bridge:Invoke("setRebirthCount", player, 1)
local okOffReb, offInfoReb1 = bridge:Invoke("simulateOfflineEarnings", player, 36000, true)
if okOffReb and typeof(offInfoReb1) == "table" and typeof(offInfo4h) == "table" then
	local expectedScaled = math.floor(offInfo4h.amount * 1.75)
	check(
		offInfoReb1.cappedSeconds == 14400
			and math.abs(offInfoReb1.rebirthMultiplier - 1.75) < 1e-6
			and math.abs(offInfoReb1.amount - expectedScaled) <= 2,
		string.format(
			"Offline earnings rebirthMultiplier scaling mismatch: got %s expected ~%d",
			tostring(offInfoReb1.amount),
			expectedScaled
		)
	)
else
	check(false, "Offline earnings rebirth dry-run failed")
end

-- =============================================================================
-- 4) TEST VIP SULTAN (vip_juragan): SPAWN BRIDGE, isVIP == true, KOMISI 3x & TIP 2.5x
-- =============================================================================
bridge:Invoke("resetM3StateForQA", player, { cash = 50000, reputation = 25 })

local okVipSpawn, vipPayload = bridge:Invoke("spawnVIP", player, 1)
check(okVipSpawn == true and typeof(vipPayload) == "table", "spawnVIP(1) failed: " .. tostring(vipPayload))
if typeof(vipPayload) == "table" then
	local isVipFlag = (vipPayload.isVIP == true) or (typeof(vipPayload.order) == "table" and vipPayload.order.isVIP == true)
	check(vipPayload.archetypeId == "vip_juragan" and isVipFlag, "spawnVIP payload missing archetypeId=vip_juragan or isVIP=true")
end
local stVip = bridge:Invoke("getState", player)
check(
	typeof(stVip) == "table"
		and stVip.counterCustomers
		and stVip.counterCustomers["1"]
		and stVip.counterCustomers["1"].isVIP == true,
	"Counter_1 live customer record missing isVIP == true"
)

-- Uji juga spawnVIP alami tanpa argumen counterIndex saat counter kosong
bridge:Invoke("clearCustomers", player, 90)
local okVipAuto, vipAutoInfo = bridge:Invoke("spawnVIP", player)
check(
	okVipAuto == true and typeof(vipAutoInfo) == "table" and vipAutoInfo.isVIP == true,
	"CustomerService.spawnVIPCustomer() failed"
)
bridge:Invoke("clearCustomers", player, 90)

local okStdPay, stdPay = bridge:Invoke("evaluateOrderPayoutForTest", player, "token_listrik", false)
local okVipPay, vipPay = bridge:Invoke("evaluateOrderPayoutForTest", player, "token_listrik", true)
check(okStdPay == true and okVipPay == true, "evaluateOrderPayoutForTest failed")
if typeof(stdPay) == "table" and typeof(vipPay) == "table" then
	check(
		vipPay.vipCommMult == 3.0 and vipPay.commission == stdPay.commission * 3,
		string.format("VIP commission ~= 3x: std=%s vip=%s", tostring(stdPay.commission), tostring(vipPay.commission))
	)
	local expectedVipTip = math.floor(stdPay.tip * 3.0 * 2.5)
	check(
		vipPay.vipTipMult == 2.5 and math.abs(vipPay.tip - expectedVipTip) <= 3,
		string.format("VIP tip ~= 3x*2.5x: stdTip=%s vipTip=%s expected~=%d", tostring(stdPay.tip), tostring(vipPay.tip), expectedVipTip)
	)
end

-- =============================================================================
-- 5) TEST DAILY STREAK 7 HARI, QUEST HARIAN & WARGA, REDEEM CODE, CUSTOMERPEDIA & STRUK EMAS
-- =============================================================================
bridge:Invoke("resetM3StateForQA", player, { cash = 0, reputation = 10 })

-- (a) Daily Streak 7 Hari: klaim Hari 1 sukses (+Rp15.000) & tolak double-claim < 20 jam
local okDaily1, dailyRes1 = bridge:Invoke("claimDaily", player)
local stAfterD1 = bridge:Invoke("getState", player)
check(
	okDaily1 == true
		and typeof(dailyRes1) == "table"
		and stAfterD1.dailyStreak == 1
		and stAfterD1.cash == 15000
		and stAfterD1.canClaimDaily == false
		and stAfterD1.dailyCooldownRemainingSec >= 71900,
	"Daily Streak Day 1 claim failed"
)

local okDailyDup = bridge:Invoke("claimDaily", player)
local stAfterDup = bridge:Invoke("getState", player)
check(
	okDailyDup == false and stAfterDup.dailyStreak == 1 and stAfterDup.cash == 15000,
	"Daily Streak double-claim (< 20h) was NOT rejected!"
)

-- (b) Redeem Code: "  loketbaru  " -> trim + uppercase sukses (+Rp15.000 + receh), klaim ke-2 ditolak
local onesBeforeRedeem = tonumber(stAfterDup.drawerStock["1000"]) or 0
local okRedeem1 = bridge:Invoke("redeemCode", player, "  loketbaru  ")
local stAfterRedeem1 = bridge:Invoke("getState", player)
check(
	okRedeem1 == true
		and stAfterRedeem1.cash == 30000
		and stAfterRedeem1.redeemedCodes.LOKETBARU == true
		and (tonumber(stAfterRedeem1.drawerStock["1000"]) or 0) > onesBeforeRedeem,
	"RedeemCode('  loketbaru  ') trim+uppercase failed"
)

local okRedeemDup = bridge:Invoke("redeemCode", player, "LOKETBARU")
local stAfterRedeemDup = bridge:Invoke("getState", player)
check(
	okRedeemDup == false and stAfterRedeemDup.cash == 30000,
	"Duplicate RedeemCode('LOKETBARU') was NOT rejected!"
)

-- (c) Customerpedia (servedCount naik) & Struk Emas (+1% per Struk Emas unik)
bridge:Invoke("recordTestTransaction", player, {
	archetypeId = "ibu_token",
	serviceId = "token_listrik",
	billCount = 2,
	paymentMethod = "cash",
	isVIP = false,
	usedManualIdpel = false,
})
bridge:Invoke("recordTestTransaction", player, {
	archetypeId = "ibu_token",
	serviceId = "token_listrik",
	billCount = 1,
	paymentMethod = "cash",
	isVIP = false,
	usedManualIdpel = false,
})
-- Melayani VIP pertama kali wajib otomatis membuka Struk Emas vip_juragan (+1%)
bridge:Invoke("recordTestTransaction", player, {
	archetypeId = "vip_juragan",
	serviceId = "transfer_bank",
	billCount = 1,
	paymentMethod = "qris",
	isVIP = true,
	usedManualIdpel = true,
})
-- Buka Struk Emas ke-2 via test bridge (+2% total)
local okGold2, goldInfo2 = bridge:Invoke("unlockGoldenReceipt", player, "nenek_santai")
local okGold2Dup = bridge:Invoke("unlockGoldenReceipt", player, "nenek_santai")
local stPedia = bridge:Invoke("getState", player)

check(
	stPedia.customerpedia
		and stPedia.customerpedia.ibu_token
		and stPedia.customerpedia.ibu_token.unlocked == true
		and stPedia.customerpedia.ibu_token.servedCount == 2,
	"Customerpedia ibu_token servedCount did not increment to 2"
)
check(
	okGold2 == true
		and okGold2Dup == false
		and typeof(goldInfo2) == "table"
		and stPedia.goldenReceipts.vip_juragan == true
		and stPedia.goldenReceipts.nenek_santai == true
		and stPedia.goldenReceiptCount == 2
		and math.abs(stPedia.goldenReceiptBonusMult - 1.02) < 1e-6,
	string.format(
		"Struk Emas bonus mismatch: count=%s mult=%s",
		tostring(stPedia.goldenReceiptCount),
		tostring(stPedia.goldenReceiptBonusMult)
	)
)

-- (d) Quest Harian & Misi Warga Kampung
local cashBeforeQuests = stPedia.cash
local okStoryClaim = bridge:Invoke("claimQuest", player, "story_struk_pertama")
local okStoryDup = bridge:Invoke("claimQuest", player, "story_struk_pertama")
check(okStoryClaim == true and okStoryDup == false, "StoryMilestone story_struk_pertama claim/anti-dup failed")

local firstDailyId: string? = nil
for _, q in ipairs(stPedia.dailyQuests) do
	if q.isStory ~= true and q.category ~= "story" then
		firstDailyId = q.questId
		break
	end
end
check(firstDailyId ~= nil, "No active daily quest generated for UTC day")
if firstDailyId then
	bridge:Invoke("setDailyQuestProgress", player, firstDailyId)
	local okDqClaim = bridge:Invoke("claimQuest", player, firstDailyId)
	local okDqDup = bridge:Invoke("claimQuest", player, firstDailyId)
	check(okDqClaim == true and okDqDup == false, "DailyQuest claim/anti-dup failed for " .. firstDailyId)
end
local stAfterQuests = bridge:Invoke("getState", player)
check(stAfterQuests.cash > cashBeforeQuests + 10000, "Cash did not increase after claiming Story + Daily quests")

-- =============================================================================
-- 6) TEST REBIRTH SIMPAN QoL & PEMBUKTIAN RUN 2 PAYOUT 1.75x
-- =============================================================================
-- Ukur payout Run 1 pada level alat dasar (rebirthCount = 0, plot_expand = 0, ac_level = 0, goldenReceiptCount = 2)
local _, run1Pay = bridge:Invoke("evaluateOrderPayoutForTest", player, "token_listrik", false)

-- Pasang upgrade QoL (qris_unlock=1, drawer_level=3) DAN upgrade non-QoL penuh di Plot_1
local fullPreRebirthUpgrades: { { any } } = {
	{ "qris_unlock", 1 },
	{ "drawer_level", 3 },
	{ "plot_expand", 2 },
	{ "counter_unlock", 3 },
	{ "hire_kasir", 2 },
	{ "sign_level", 4 },
	{ "pc_level", 5 },
	{ "printer_level", 5 },
	{ "ac_level", 3 },
	{ "seating_level", 3 },
	{ "router_backup", 1 },
	{ "stabilizer_listrik", 1 },
}
for _, pair in ipairs(fullPreRebirthUpgrades) do
	bridge:Invoke("setUpgrade", player, pair[1], pair[2])
end

local plot1 = plotsFolder and plotsFolder:FindFirstChild("Plot_1") :: Model
local c1 = plot1 and plot1:FindFirstChild("Counters") and plot1.Counters:FindFirstChild("Counter_1")
check(
	plot1 ~= nil
		and plot1.RouterAnchor:FindFirstChild("ActiveRouter") ~= nil
		and plot1.VisualMounts.AC:FindFirstChild("ActiveAC_1") ~= nil
		and plot1.VisualMounts.Seating:FindFirstChild("ActiveSeating") ~= nil
		and c1 ~= nil
		and c1.QRISAnchor:FindFirstChild("ActiveQRIS") ~= nil,
	"Pre-Rebirth 3D upgrades failed to mount on Plot_1"
)

-- (a) Saat cash < 1.000.000 -> wajib DITOLAK
bridge:Invoke("setCash", player, 999999)
local okRebLow = bridge:Invoke("triggerRebirth", player)
local stRebLow = bridge:Invoke("getState", player)
check(
	okRebLow == false and stRebLow.rebirthCount == 0 and stRebLow.cash == 999999,
	"Rebirth with cash < 1,000,000 must be rejected!"
)

-- (b) Saat cash >= 1.000.000 -> Rebirth 1 BERHASIL
bridge:Invoke("setCash", player, 1250000)
local okReb1, rebInfo1 = bridge:Invoke("triggerRebirth", player)
local stReb1 = bridge:Invoke("getState", player)
check(okReb1 == true and typeof(rebInfo1) == "table", "Rebirth 1 at Rp1.250.000 failed: " .. tostring(rebInfo1))

check(stReb1.rebirthCount == 1, "Post-Rebirth rebirthCount ~= 1: " .. tostring(stReb1.rebirthCount))
check(math.abs(stReb1.rebirthMultiplier - 1.75) < 1e-6, "Post-Rebirth rebirthMultiplier ~= 1.75")
check(stReb1.rebirthTitle == "Juragan Kampung", "Post-Rebirth title ~= Juragan Kampung: " .. tostring(stReb1.rebirthTitle))
check(stReb1.nextRebirthCost == 2250000, "Post-Rebirth nextRebirthCost ~= 2250000")
check(stReb1.cash == 0, "Post-Rebirth cash ~= 0: " .. tostring(stReb1.cash))

-- Verifikasi QoL TETAP TERSIMPAN
check(stReb1.upgrades.qris_unlock == 1, "QoL qris_unlock was NOT preserved across Rebirth!")
check(
	stReb1.upgrades.drawer_level == 3 and stReb1.upgrades.cash_drawer_cap == 3,
	"QoL drawer_level/cash_drawer_cap was NOT preserved across Rebirth!"
)
check(stReb1.loketName == "Loket Mandiri Jaya", "QoL loketName was NOT preserved across Rebirth!")
check(
	stReb1.customerpedia and stReb1.customerpedia.ibu_token and stReb1.customerpedia.ibu_token.servedCount == 2,
	"QoL customerpedia was NOT preserved across Rebirth!"
)
check(
	stReb1.goldenReceipts
		and stReb1.goldenReceipts.vip_juragan == true
		and stReb1.goldenReceipts.nenek_santai == true
		and stReb1.goldenReceiptCount == 2,
	"QoL goldenReceipts were NOT preserved across Rebirth!"
)
check(
	stReb1.dailyStreak == 1 and stReb1.redeemedCodes.LOKETBARU == true,
	"QoL dailyStreak / redeemedCodes were NOT preserved across Rebirth!"
)

-- Verifikasi upgrade non-QoL RESET ke awal
check(
	stReb1.upgrades.sign_level == 0
		and stReb1.upgrades.plot_expand == 0
		and stReb1.upgrades.counter_unlock == 1
		and stReb1.upgrades.hire_kasir == 0
		and stReb1.upgrades.employee_count == 0
		and stReb1.upgrades.pc_level == 1
		and stReb1.upgrades.printer_level == 1
		and stReb1.upgrades.ac_level == 0
		and stReb1.upgrades.seating_level == 0
		and stReb1.upgrades.router_backup == 0
		and stReb1.upgrades.stabilizer_listrik == 0,
	"Non-QoL upgrades did not reset cleanly on Rebirth!"
)

-- Verifikasi visual 3D Plot_1 ter-reset bersih namun Standee QRIS 3D tetap terpasang!
if plot1 and c1 then
	check(c1.QRISAnchor:FindFirstChild("ActiveQRIS") ~= nil, "3D ActiveQRIS should remain mounted after QoL Rebirth!")
	check(plot1.RouterAnchor:FindFirstChild("ActiveRouter") == nil, "3D ActiveRouter was not removed on Rebirth!")
	check(plot1.VisualMounts.AC:FindFirstChild("ActiveAC_1") == nil, "3D ActiveAC_1 was not removed on Rebirth!")
	check(plot1.VisualMounts.Seating:FindFirstChild("ActiveSeating") == nil, "3D ActiveSeating was not removed on Rebirth!")
	check(plot1:GetAttribute("ActiveEmployeeCount") == 0, "Plot_1 ActiveEmployeeCount ~= 0 after Rebirth!")
end

-- Buktikan Run 2 payout lebih tinggi tepat 1.75x dibanding Run 1 pada alat dasar yang identik!
local _, run2Pay = bridge:Invoke("evaluateOrderPayoutForTest", player, "token_listrik", false)
if typeof(run1Pay) == "table" and typeof(run2Pay) == "table" then
	local expectedRun2Comm = math.floor(run1Pay.commission * 1.75)
	check(
		math.abs(run2Pay.commission - expectedRun2Comm) <= 2 and run2Pay.totalCashEarned > run1Pay.totalCashEarned,
		string.format(
			"Run 2 payout ~= 1.75x Run 1: run1Comm=%s run2Comm=%s expected~=%d",
			tostring(run1Pay.commission),
			tostring(run2Pay.commission),
			expectedRun2Comm
		)
	)
else
	check(false, "Run 1 vs Run 2 payout comparison failed")
end

-- =============================================================================
-- 7) 18-REMOTE ADVERSARIAL SECURITY FUZZING (0 ERROR SERVER & 0 MUTASI ILEGAL)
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
-- 8) SIAPKAN BASELINE BERSIH DI PLOT_1 UNTUK m3_client_verify.luau
-- =============================================================================
bridge:Invoke("resetM3StateForQA", player, { cash = 50000, reputation = 25 })
if c1 and player.Character then
	local empSpot = c1:FindFirstChild("EmployeeSpot") :: BasePart?
	local custSpot = c1:FindFirstChild("CustomerSpot") :: BasePart?
	if empSpot and custSpot then
		local standPos = empSpot.Position + Vector3.new(0, 3.0, 0)
		local lookPos = Vector3.new(custSpot.Position.X, standPos.Y, custSpot.Position.Z)
		player.Character:PivotTo(CFrame.lookAt(standPos, lookPos))
	end
end

local header = string.format(
	"M3_SERVER_VERIFY SUMMARY: Issues=%d | Remotes=%dC2S+%dS2C | MonetDraft=%d/10(id=0) | DataStoreGuard=%s | OfflineCap=14400s | VIP=3x/2.5x | RebirthQoL=1.75x | Fuzz=18Remotes(%dCalls,0Err,0Mut)",
	#issues,
	c2sCount,
	s2cCount,
	monetItemsChecked,
	tostring(rtInfo and rtInfo.storeName),
	fuzzCalls
)
if #issues > 0 then
	return header .. "\n" .. table.concat(issues, "\n")
end
return header .. "\nVERDICT: ALL M3 SERVER VERIFICATION CHECKS PASSED!"
