--!strict
-- tools/m3_qa/m3_client_verify.luau
-- Milestone 3 + v1.1 Retention End-to-End Live Client Verification (jalankan di Studio Client context saat Play mode):
-- 1. Verifikasi HUD badges M3 (MisiWargaBtn + QuestClaimableDot, RebirthMenuBtn + RebirthReadyDot, OfflineEarningsBanner).
-- 2. Verifikasi QuestModal 4 tab (misi, harian, warga Customerpedia + Struk Emas, kode) + mutual exclusion LeftDock.
-- 3. Klaim live via RemoteEvent asli: RequestClaimQuest (Misi Warga + Misi Harian), RequestClaimDailyReward (Hari 1),
--    dan RequestRedeemCode ("  kampungamanah  ") memengaruhi StateSync & UI live.
-- 4. Verifikasi visual R15 VIP Juragan di Workspace.ClientCustomerPool (VIPJuraganHighlight Warm Gold + VIPGoldAccent + tag ★ VIP).
-- 5. Verifikasi RebirthModal (kolom YANG DI-RESET vs ✓ YANG DISIMPAN (QoL AMAN!)) + jalankan RequestRebirth live
--    (auto-close modal, QoL qris_unlock & drawer_level aman, kasir NPC non-QoL bersih dari pool).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
assert(player, "[m3_client_verify] Wajib dijalankan di Client context!")

local remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
assert(remotes, "[m3_client_verify] ReplicatedStorage.Remotes tidak ditemukan!")
local qaRemote = ReplicatedStorage:WaitForChild("_StudioQARemote", 5) :: RemoteFunction
assert(qaRemote and qaRemote:IsA("RemoteFunction"), "[m3_client_verify] ReplicatedStorage._StudioQARemote tidak ditemukan!")
local playerGui = player:WaitForChild("PlayerGui", 5)
local clientBridge = playerGui:WaitForChild("_StudioClientBridge", 5) :: BindableFunction
assert(clientBridge and clientBridge:IsA("BindableFunction"), "[m3_client_verify] PlayerGui._StudioClientBridge tidak ditemukan!")

local function getRemote(name: string): RemoteEvent
	local r = remotes:WaitForChild(name, 5)
	assert(r and r:IsA("RemoteEvent"), "Missing RemoteEvent: " .. name)
	return r
end

local reqSync = getRemote("RequestSyncState")
local reqClaimDaily = getRemote("RequestClaimDailyReward")
local reqClaimQuest = getRemote("RequestClaimQuest")
local reqRedeemCode = getRemote("RequestRedeemCode")
local reqRebirth = getRemote("RequestRebirth")
local reqBuyUpgrade = getRemote("RequestBuyUpgrade")

local evState = getRemote("StateSync")
local evToast = getRemote("NotificationToast")

local latestState: any = nil
local lastToastText = ""
local conns: { RBXScriptConnection } = {}

local function cleanup()
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
end

table.insert(conns, evState.OnClientEvent:Connect(function(st)
	latestState = st
end))
table.insert(conns, evToast.OnClientEvent:Connect(function(payload, fallbackMsg)
	if typeof(payload) == "table" then
		lastToastText = tostring(payload.text or "")
	else
		lastToastText = tostring(fallbackMsg or payload or "")
	end
end))

local function waitCond(timeoutSec: number, pred: () -> boolean): boolean
	local t0 = os.clock()
	while os.clock() - t0 < timeoutSec do
		if pred() then
			return true
		end
		task.wait(0.06)
	end
	return pred()
end

local okRun, resMsg = pcall(function()
	-- 0) Siapkan state bersih M3 di Plot_1
	clientBridge:Invoke("closeAllModals")
	qaRemote:InvokeServer("resetM3StateForQA", {
		loketName = "Loket Mandiri Jaya",
		cash = 50000,
		reputation = 25,
	})
	reqSync:FireServer()
	assert(
		waitCond(4.0, function()
			return latestState ~= nil
				and latestState.plotIndex == 1
				and latestState.cash == 50000
				and latestState.canClaimDaily == true
		end),
		"Gagal menerima StateSync awal M3 di Plot_1!"
	)

	local mainHud = playerGui:WaitForChild("PPOB_MainHUD", 5) :: ScreenGui
	assert(mainHud, "PlayerGui.PPOB_MainHUD tidak ditemukan!")
	local hudRoot = mainHud:WaitForChild("HUDRoot", 5) :: Frame
	assert(hudRoot, "HUDRoot tidak ditemukan!")

	-- =========================================================================
	-- 1) VERIFIKASI HUD BADGES M3 & OFFLINE EARNINGS BANNER
	-- =========================================================================
	local leftDock = hudRoot:FindFirstChild("LeftDock") :: Frame?
	local misiBtn = leftDock and leftDock:FindFirstChild("MisiWargaBtn") :: TextButton?
	local questDot = misiBtn and misiBtn:FindFirstChild("QuestClaimableDot") :: Frame?
	local rebirthBtn = leftDock and leftDock:FindFirstChild("RebirthMenuBtn") :: TextButton?
	local rebirthDot = rebirthBtn and rebirthBtn:FindFirstChild("RebirthReadyDot") :: Frame?
	local offlineBanner = hudRoot:FindFirstChild("OfflineEarningsBanner") :: Frame?
	local offlineSub = offlineBanner and offlineBanner:FindFirstChild("OfflineSubText") :: TextLabel?

	assert(leftDock and misiBtn and questDot, "MisiWargaBtn / QuestClaimableDot tidak ditemukan di LeftDock!")
	assert(rebirthBtn and rebirthDot, "RebirthMenuBtn / RebirthReadyDot tidak ditemukan di LeftDock!")
	assert(offlineBanner and offlineSub, "OfflineEarningsBanner / OfflineSubText tidak ditemukan di HUDRoot!")

	assert(leftDock.Visible == true, "LeftDock seharusnya tampil saat tidak ada modal terbuka!")
	assert(questDot.Visible == true, "QuestClaimableDot seharusnya menyala saat hadiah harian siap diklaim!")
	assert(rebirthDot.Visible == false, "RebirthReadyDot seharusnya mati saat cash Rp50.000 < Rp1.000.000!")

	-- Picu Offline Earnings live (2 jam dengan 1 kasir) -> OfflineEarningsBanner wajib tampil otomatis
	qaRemote:InvokeServer("setUpgrade", "plot_expand", 1)
	qaRemote:InvokeServer("setUpgrade", "counter_unlock", 2)
	qaRemote:InvokeServer("setUpgrade", "hire_kasir", 1)
	local okSimOff, offRes = qaRemote:InvokeServer("simulateOfflineEarnings", 7200)
	assert(okSimOff == true and typeof(offRes) == "table" and offRes.amount > 0, "Gagal simulasi Offline Earnings!")
	assert(
		waitCond(2.5, function()
			return offlineBanner.Visible == true and string.find(offlineSub.Text, "Kasirmu setor", 1, true) ~= nil
		end),
		"OfflineEarningsBanner tidak tampil otomatis setelah menerima offlineEarningsInfo > 0!"
	)

	-- =========================================================================
	-- 2) VERIFIKASI QuestModal 4 TAB & KLAIM LIVE (MISI, HARIAN, WARGA, KODE)
	-- =========================================================================
	local questModal = hudRoot:FindFirstChild("QuestModal") :: Frame?
	assert(questModal ~= nil, "Frame QuestModal tidak ditemukan di HUDRoot!")
	local questTabBar = questModal:FindFirstChild("QuestTabBar") :: Frame?
	local questContent = questModal:FindFirstChild("QuestContentHost") :: Frame?
	assert(questTabBar and questContent, "QuestTabBar / QuestContentHost tidak ditemukan!")

	for _, tabId in ipairs({ "misi", "harian", "warga", "kode" }) do
		assert(questTabBar:FindFirstChild("QuestTab_" .. tabId) ~= nil, "Tombol tab hilang: QuestTab_" .. tabId)
	end

	-- (a) Tab 1: "misi" (Misi Harian & Warga) + klaim live Misi Warga & Misi Harian
	local okOpenMisi, activeTab1 = clientBridge:Invoke("openQuest", "misi")
	assert(okOpenMisi == true and activeTab1 == "misi" and questModal.Visible == true, "Gagal membuka QuestModal tab 'misi'!")
	assert(leftDock.Visible == false, "LeftDock wajib sembunyi saat QuestModal terbuka!")
	assert(
		questContent:FindFirstChild("QuestCard_story_struk_pertama", true) ~= nil,
		"Kartu Misi Warga 'QuestCard_story_struk_pertama' tidak dirender di tab misi!"
	)

	local cashBeforeStory = latestState.cash
	reqClaimQuest:FireServer("story_struk_pertama")
	assert(
		waitCond(2.5, function()
			return latestState.storyQuestsClaimed ~= nil
				and latestState.storyQuestsClaimed.story_struk_pertama == true
				and latestState.cash >= cashBeforeStory + 10000
		end),
		"RequestClaimQuest('story_struk_pertama') gagal membarui StateSync (toast=" .. lastToastText .. ")"
	)

	-- Majukan & klaim 1 Misi Harian live
	local okProgQ, dailyQuestId = qaRemote:InvokeServer("setDailyQuestProgress", 1)
	assert(okProgQ == true and typeof(dailyQuestId) == "string", "Gagal menyiapkan progres Misi Harian #1!")
	task.wait(0.55) -- hormati rate-limit ClaimQuest 0.5s
	local cashBeforeDq = latestState.cash
	reqClaimQuest:FireServer(dailyQuestId)
	assert(
		waitCond(2.5, function()
			if latestState.cash <= cashBeforeDq then
				return false
			end
			for _, q in ipairs(latestState.dailyQuests or {}) do
				if q.questId == dailyQuestId and q.claimed == true then
					return true
				end
			end
			return false
		end),
		"RequestClaimQuest(dailyQuest) gagal mengklaim misi harian live!"
	)

	-- (b) Tab 2: "harian" (Hadiah 7 Hari) + klaim live Hari 1
	local okOpenHarian, activeTab2 = clientBridge:Invoke("openQuest", "harian")
	assert(okOpenHarian == true and activeTab2 == "harian", "Gagal pindah ke QuestModal tab 'harian'!")
	assert(questContent:FindFirstChild("DailyBanner") ~= nil, "DailyBanner tidak ditemukan di tab harian!")
	for d = 1, 7 do
		assert(
			questContent:FindFirstChild("DailyCard_Day" .. tostring(d), true) ~= nil,
			"Kartu Hadiah 7 Hari hilang: DailyCard_Day" .. tostring(d)
		)
	end
	local claimDailyBtn = questContent:FindFirstChild("ClaimDailyRewardBtn", true) :: TextButton?
	assert(claimDailyBtn ~= nil and claimDailyBtn.Active == true, "ClaimDailyRewardBtn belum aktif sebelum klaim!")

	local cashBeforeDaily = latestState.cash
	reqClaimDaily:FireServer()
	assert(
		waitCond(2.5, function()
			return latestState.dailyStreak == 1
				and latestState.canClaimDaily == false
				and latestState.cash == cashBeforeDaily + 15000
		end),
		"RequestClaimDailyReward gagal mengklaim Hari 1 live!"
	)
	task.wait(0.1)
	local claimDailyBtnAfter = questContent:FindFirstChild("ClaimDailyRewardBtn", true) :: TextButton?
	assert(
		claimDailyBtnAfter ~= nil and claimDailyBtnAfter.Active == false and claimDailyBtnAfter.Text == "SUDAH DIKLAIM",
		"Tombol ClaimDailyRewardBtn tidak berubah ke status SUDAH DIKLAIM!"
	)

	-- (c) Tab 3: "warga" (Customerpedia & Struk Emas)
	qaRemote:InvokeServer("unlockGoldenReceipt", "vip_juragan")
	qaRemote:InvokeServer("unlockGoldenReceipt", "ibu_token")
	assert(
		waitCond(2.0, function()
			return latestState.goldenReceiptCount == 2 and math.abs((latestState.goldenReceiptBonusMult or 1) - 1.02) < 1e-5
		end),
		"StateSync goldenReceiptCount/goldenReceiptBonusMult belum naik ke 2 (+2%)!"
	)

	local okOpenWarga, activeTab3 = clientBridge:Invoke("openQuest", "warga")
	assert(okOpenWarga == true and activeTab3 == "warga", "Gagal pindah ke QuestModal tab 'warga'!")
	assert(questContent:FindFirstChild("GoldenReceiptBanner") ~= nil, "GoldenReceiptBanner tidak ditemukan di tab warga!")
	local vipCard = questContent:FindFirstChild("WargaCard_vip_juragan", true)
	local ibuCard = questContent:FindFirstChild("WargaCard_ibu_token", true)
	assert(vipCard ~= nil and ibuCard ~= nil, "Kartu WargaCard_vip_juragan / WargaCard_ibu_token tidak dirender!")
	local vipBadge = vipCard:FindFirstChild("GoldenBadge") :: TextLabel?
	local ibuBadge = ibuCard:FindFirstChild("GoldenBadge") :: TextLabel?
	assert(
		vipBadge ~= nil and vipBadge.Text == "★ STRUK EMAS" and ibuBadge ~= nil and ibuBadge.Text == "★ STRUK EMAS",
		"Badge '★ STRUK EMAS' tidak menyala pada kartu warga yang memiliki Struk Emas!"
	)
	local headerGoldenLbl = questModal:FindFirstChild("HeaderGoldenLabel", true) :: TextLabel?
	assert(
		headerGoldenLbl ~= nil and string.find(headerGoldenLbl.Text, "2/9 (+2%)", 1, true) ~= nil,
		"HeaderGoldenLabel tidak menampilkan 2/9 (+2%)!"
	)

	-- (d) Tab 4: "kode" (Kode Promo) + redeem live "  kampungamanah  "
	local okOpenKode, activeTab4 = clientBridge:Invoke("openQuest", "kode")
	assert(okOpenKode == true and activeTab4 == "kode", "Gagal pindah ke QuestModal tab 'kode'!")
	assert(questContent:FindFirstChild("PromoInputCard", true) ~= nil, "PromoInputCard tidak ditemukan!")
	assert(questContent:FindFirstChild("PromoCodeInput", true) ~= nil, "PromoCodeInput TextBox tidak ditemukan!")
	assert(questContent:FindFirstChild("RedeemCodeBtn", true) ~= nil, "RedeemCodeBtn tidak ditemukan!")

	local cashBeforeCode = latestState.cash
	local repBeforeCode = latestState.reputation
	reqRedeemCode:FireServer("  kampungamanah  ")
	assert(
		waitCond(2.5, function()
			return latestState.redeemedCodes ~= nil
				and latestState.redeemedCodes.KAMPUNGAMANAH == true
				and latestState.cash == cashBeforeCode + 25000
				and latestState.reputation == repBeforeCode + 5
		end),
		"RequestRedeemCode('  kampungamanah  ') gagal menambah +Rp25.000 & +5 Reputasi!"
	)
	task.wait(0.1)
	local promoBtnAfter = questContent:FindFirstChild("PromoActionBtn_KAMPUNGAMANAH", true) :: TextButton?
	assert(
		promoBtnAfter ~= nil and promoBtnAfter.Text == "✓ SUDAH DITUKAR",
		"Status baris PromoActionBtn_KAMPUNGAMANAH tidak berubah menjadi ✓ SUDAH DITUKAR!"
	)

	clientBridge:Invoke("closeQuest")
	assert(questModal.Visible == false and leftDock.Visible == true, "LeftDock tidak muncul kembali setelah closeQuest!")

	-- =========================================================================
	-- 3) VERIFIKASI R15 VIP JURAGAN HIGHLIGHT & TAG DI ClientCustomerPool
	-- =========================================================================
	qaRemote:InvokeServer("clearCustomers", 90)
	local okVipSpawn, vipPayload = qaRemote:InvokeServer("spawnVIP", 1)
	assert(okVipSpawn == true and typeof(vipPayload) == "table", "Gagal spawnVIP di Counter_1!")
	local npcPool = Workspace:WaitForChild("ClientCustomerPool", 5)
	assert(npcPool ~= nil, "Workspace.ClientCustomerPool tidak ditemukan!")

	local vipRigName = "NPC_" .. tostring(vipPayload.id)
	assert(
		waitCond(3.0, function()
			return npcPool:FindFirstChild(vipRigName) ~= nil
		end),
		"Rig R15 VIP " .. vipRigName .. " tidak muncul di Workspace.ClientCustomerPool!"
	)
	local vipRig = npcPool:FindFirstChild(vipRigName) :: Model
	local vipHl = vipRig:FindFirstChild("VIPJuraganHighlight") :: Highlight?
	local vipPin = vipRig:FindFirstChild("VIPGoldAccent") :: BasePart?
	local vipOverhead = vipRig:FindFirstChild("CustomerOverhead", true) :: BillboardGui?
	local vipBadgeLbl = vipOverhead and vipOverhead:FindFirstChild("ServiceBadge", true) :: TextLabel?

	assert(
		vipHl ~= nil and vipHl:IsA("Highlight") and vipHl.DepthMode == Enum.HighlightDepthMode.Occluded,
		"VIPJuraganHighlight Warm Gold (Occluded) tidak terpasang pada rig R15 VIP!"
	)
	assert(vipPin ~= nil, "Bros emas VIPGoldAccent tidak terpasang pada torso R15 VIP!")
	assert(
		vipBadgeLbl ~= nil and vipBadgeLbl.Text == "★ VIP",
		"Tag overhead R15 VIP tidak menampilkan '★ VIP' (dapat: " .. tostring(vipBadgeLbl and vipBadgeLbl.Text) .. ")!"
	)

	-- Pastikan juga KasirNPC_P1_C2 aktif sebelum Rebirth agar kita bisa buktikan despawn bersih saat Rebirth
	assert(
		waitCond(2.5, function()
			return npcPool:FindFirstChild("KasirNPC_P1_C2") ~= nil
		end),
		"KasirNPC_P1_C2 belum muncul sebelum uji Rebirth!"
	)

	-- =========================================================================
	-- 4) VERIFIKASI RebirthModal (RESET vs QoL AMAN) & JALANKAN REBIRTH LIVE
	-- =========================================================================
	qaRemote:InvokeServer("setUpgrade", "qris_unlock", 1)
	qaRemote:InvokeServer("setUpgrade", "drawer_level", 2)
	qaRemote:InvokeServer("setUpgrade", "sign_level", 2)
	qaRemote:InvokeServer("setCash", 450000) -- di bawah Rp1.000.000 -> tombol wajib nonaktif
	assert(
		waitCond(2.0, function()
			return latestState.cash == 450000 and latestState.upgrades.qris_unlock == 1
		end),
		"StateSync pra-Rebirth Rp450.000 belum sinkron!"
	)

	local rebirthModal = hudRoot:FindFirstChild("RebirthModal") :: Frame?
	assert(rebirthModal ~= nil, "Frame RebirthModal tidak ditemukan di HUDRoot!")

	local okOpenReb = clientBridge:Invoke("openRebirth")
	assert(okOpenReb == true and rebirthModal.Visible == true, "Gagal membuka RebirthModal!")
	assert(leftDock.Visible == false, "LeftDock wajib sembunyi saat RebirthModal terbuka!")

	local resetCol = rebirthModal:FindFirstChild("ResetColumn", true) :: Frame?
	local keptCol = rebirthModal:FindFirstChild("KeptColumn", true) :: Frame?
	local curLvTitle = rebirthModal:FindFirstChild("CurrentLevelTitle", true) :: TextLabel?
	local nextLvTitle = rebirthModal:FindFirstChild("NextLevelTitle", true) :: TextLabel?
	local confirmRebBtn = rebirthModal:FindFirstChild("ConfirmRebirthBtn", true) :: TextButton?

	assert(resetCol ~= nil and resetCol.Visible == true, "Kolom YANG DI-RESET tidak ditemukan di RebirthModal!")
	assert(keptCol ~= nil and keptCol.Visible == true, "Kolom YANG DISIMPAN (QoL AMAN!) tidak ditemukan di RebirthModal!")
	assert(
		curLvTitle ~= nil and string.find(curLvTitle.Text, "Juragan Pemula", 1, true) ~= nil,
		"CurrentLevelTitle tidak menampilkan Juragan Pemula!"
	)
	assert(
		nextLvTitle ~= nil and string.find(nextLvTitle.Text, "Juragan Kampung", 1, true) ~= nil,
		"NextLevelTitle tidak menampilkan Juragan Kampung!"
	)
	assert(
		confirmRebBtn ~= nil and confirmRebBtn.Active == false,
		"ConfirmRebirthBtn seharusnya nonaktif saat saldo Rp450.000 < Rp1.000.000!"
	)

	-- Naikkan saldo ke Rp1.250.000 -> RebirthReadyDot & ConfirmRebirthBtn wajib aktif!
	qaRemote:InvokeServer("setCash", 1250000)
	assert(
		waitCond(2.0, function()
			return latestState.cash == 1250000 and confirmRebBtn.Active == true and rebirthDot.Visible == true
		end),
		"ConfirmRebirthBtn / RebirthReadyDot tidak aktif saat saldo mencapai Rp1.250.000!"
	)

	-- Jalankan RequestRebirth LIVE dari Client!
	reqRebirth:FireServer()
	assert(
		waitCond(3.0, function()
			return latestState.rebirthCount == 1
				and latestState.rebirthTitle == "Juragan Kampung"
				and math.abs((latestState.rebirthMultiplier or 0) - 1.75) < 1e-5
				and latestState.cash == 0
		end),
		"RequestRebirth live gagal menaikkan rebirthCount ke 1 (Juragan Kampung, 1.75x)!"
	)

	-- Verifikasi modal tertutup otomatis, QoL tetap tersimpan di StateSync, HUD terbarui, & rig pool bersih
	assert(
		waitCond(1.5, function()
			return rebirthModal.Visible == false and leftDock.Visible == true
		end),
		"RebirthModal tidak auto-close setelah Rebirth berhasil!"
	)
	assert(
		latestState.upgrades.qris_unlock == 1 and latestState.upgrades.drawer_level == 2,
		"StateSync client kehilangan QoL qris_unlock / drawer_level setelah Rebirth!"
	)
	assert(
		latestState.upgrades.sign_level == 0 and latestState.upgrades.hire_kasir == 0,
		"Upgrade non-QoL di StateSync client tidak ter-reset ke awal!"
	)
	assert(
		string.find(rebirthBtn.Text, "Lv.1 Kampung", 1, true) ~= nil,
		"RebirthMenuBtn tidak memperbarui teks badge ke 'Lv.1 Kampung' (dapat: " .. tostring(rebirthBtn.Text) .. ")!"
	)
	assert(
		waitCond(2.0, function()
			return npcPool:FindFirstChild("KasirNPC_P1_C2") == nil and npcPool:FindFirstChild(vipRigName) == nil
		end),
		"CustomerVisualController tidak membersihkan antrean / KasirNPC_P1_C2 setelah Rebirth!"
	)

	-- =========================================================================
	-- 5) SMOKE CHECK PENGIRIMAN ARGUMEN SAMPAH LIVE DARI CLIENT -> SERVER
	-- =========================================================================
	local snapReb = latestState.rebirthCount
	local snapQris = latestState.upgrades.qris_unlock
	reqBuyUpgrade:FireServer(0 / 0)
	reqClaimQuest:FireServer({ nested = { 1 } })
	reqRedeemCode:FireServer(-999999)
	reqRebirth:FireServer("hack", 999)
	task.wait(0.35)
	reqSync:FireServer()
	assert(
		waitCond(2.0, function()
			return latestState.rebirthCount == snapReb and latestState.upgrades.qris_unlock == snapQris
		end),
		"State client rusak setelah smoke fuzz FireServer!"
	)

	return "M3_CLIENT_VERIFY PASS: HUDBadges+OfflineBanner=OK | QuestModal4Tab(Misi+Daily7Hari+CustomerpediaStrukEmas+KodePromo)=OK | VIPJuraganR15Highlight+Tag=OK | RebirthModalQoL+LiveRebirth(Lv.1 Juragan Kampung 1.75x)=OK | ClientFuzzSmoke=OK"
end)

cleanup()
if not okRun then
	return "M3_CLIENT_VERIFY FAIL: " .. tostring(resMsg)
end
return tostring(resMsg)
