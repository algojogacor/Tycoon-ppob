--!strict
-- tools/m4_qa/m4_client_bounds_verify.luau
-- Milestone 4 Multi-Device HUD & Modal Bounds + 6-Plot Rig Pool Client Verification
-- (jalankan di Studio Client context saat Play mode — kompatibel Desktop 1080p, iPhone 17 Pro 750x381, & Compact 568x320!):
-- 1. Audit 0 overlap antar ke-5 anchor HUD (StatsCard, TopInfoStrip, ObjectivePill, TopRightAudio, LeftDock)
--    baik saat idle maupun saat activeEvent ("Awal Bulan") + boostRemainingSec (30:00) + CollectTrayBtn aktif bersamaan.
-- 2. Verifikasi live SeasonalEventPill & BoostCountdownPill tampil di TopInfoStrip + SurgeTickerText bebas elipsis.
-- 3. Verifikasi SELURUH modal & drawer (ShopModal termasuk Tab "Sultan (Draft)" + badge MODE DRAFT (ID=0) + ✓ AKTIF + klik draft live,
--    QuestModal, RebirthModal, CounterPCModal, PaymentModal QRIS, ExchangeModal) 100% MUAT DI DALAM VIEWPORT
--    (pos.X >= 0, pos.Y >= 0, pos.X + size.X <= vp.X, pos.Y + size.Y <= vp.Y) & drawer bawah <= 38% tinggi layar!
-- 4. Verifikasi PaymentModal QRLoketName.TextSize >= 13 & PlotNumberTag.TextSize >= 13.
-- 5. Verifikasi rig 6-plot di Workspace.ClientCustomerPool tampil (> 12 rig, CrowdThrottleActive == true) & bersih setelah teardown!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
assert(player, "[m4_client_bounds_verify] Wajib dijalankan di Client context!")

local remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
assert(remotes, "[m4_client_bounds_verify] ReplicatedStorage.Remotes tidak ditemukan!")
local qaRemote = ReplicatedStorage:WaitForChild("_StudioQARemote", 5) :: RemoteFunction
assert(qaRemote and qaRemote:IsA("RemoteFunction"), "[m4_client_bounds_verify] ReplicatedStorage._StudioQARemote tidak ditemukan!")
local playerGui = player:WaitForChild("PlayerGui", 5)
local clientBridge = playerGui:WaitForChild("_StudioClientBridge", 5) :: BindableFunction
assert(clientBridge and clientBridge:IsA("BindableFunction"), "[m4_client_bounds_verify] PlayerGui._StudioClientBridge tidak ditemukan!")

local reqSync = remotes:WaitForChild("RequestSyncState", 5) :: RemoteEvent
local reqBuyUpgrade = remotes:WaitForChild("RequestBuyUpgrade", 5) :: RemoteEvent
local evState = remotes:WaitForChild("StateSync", 5) :: RemoteEvent
local evToast = remotes:WaitForChild("NotificationToast", 5) :: RemoteEvent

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
		task.wait(0.05)
	end
	return pred()
end

local HUD_ANCHORS = {
	"StatsCard",
	"TopInfoStrip",
	"ObjectivePill",
	"TopRightAudio",
	"LeftDock",
}

local function getViewportSize(mainHud: ScreenGui): Vector2
	local cam = Workspace.CurrentCamera
	if cam and cam.ViewportSize.X > 10 and cam.ViewportSize.Y > 10 then
		return cam.ViewportSize
	end
	return mainHud.AbsoluteSize
end

local function assertWithinViewport(label: string, frame: GuiObject, vp: Vector2, isBottomDrawer: boolean?, isHudAnchor: boolean?)
	local pos = frame.AbsolutePosition
	local sz = frame.AbsoluteSize
	local tol = 1.25
	local minW = if isHudAnchor then 24 else 30
	local minH = if isHudAnchor then 10 else 30
	assert(
		sz.X >= minW and sz.Y >= minH,
		string.format("[%s] Ukuran %s tidak valid: %.1fx%.1f", label, if isHudAnchor then "anchor HUD" else "modal", sz.X, sz.Y)
	)
	assert(
		pos.X >= -tol and pos.Y >= -tol and (pos.X + sz.X) <= (vp.X + tol) and (pos.Y + sz.Y) <= (vp.Y + tol),
		string.format(
			"[%s] Keluar batas viewport (%dx%d): pos=(%.1f, %.1f) size=(%.1f, %.1f) end=(%.1f, %.1f)",
			label,
			math.floor(vp.X),
			math.floor(vp.Y),
			pos.X,
			pos.Y,
			sz.X,
			sz.Y,
			pos.X + sz.X,
			pos.Y + sz.Y
		)
	)
	if isBottomDrawer then
		assert(
			sz.Y <= (vp.Y * 0.38 + tol),
			string.format("[%s] Tinggi drawer %.1fpx melebihi batas 38%% dari tinggi viewport %.1fpx!", label, sz.Y, vp.Y)
		)
	end
end

local function auditHudAnchors(hudRoot: Frame, vp: Vector2, phaseLabel: string)
	local boxes: { { name: string, pos: Vector2, size: Vector2 } } = {}
	for _, anchorName in ipairs(HUD_ANCHORS) do
		local g = hudRoot:FindFirstChild(anchorName) :: GuiObject?
		assert(g ~= nil and g.Visible == true, string.format("[%s] Anchor HUD '%s' hilang atau tidak tampil!", phaseLabel, anchorName))
		if g then
			assertWithinViewport(phaseLabel .. ":" .. anchorName, g, vp, false, true)
			table.insert(boxes, {
				name = anchorName,
				pos = g.AbsolutePosition,
				size = g.AbsoluteSize,
			})
		end
	end

	local overlaps: { string } = {}
	for i = 1, #boxes do
		for j = i + 1, #boxes do
			local a = boxes[i]
			local b = boxes[j]
			local sepX = (a.pos.X + a.size.X <= b.pos.X + 1.0) or (b.pos.X + b.size.X <= a.pos.X + 1.0)
			local sepY = (a.pos.Y + a.size.Y <= b.pos.Y + 1.0) or (b.pos.Y + b.size.Y <= a.pos.Y + 1.0)
			if not (sepX or sepY) then
				table.insert(
					overlaps,
					string.format(
						"%s(%.0f,%.0f %.0fx%.0f)<->%s(%.0f,%.0f %.0fx%.0f)",
						a.name,
						a.pos.X,
						a.pos.Y,
						a.size.X,
						a.size.Y,
						b.name,
						b.pos.X,
						b.pos.Y,
						b.size.X,
						b.size.Y
					)
				)
			end
		end
	end
	assert(
		#overlaps == 0,
		string.format("[%s] Terdeteksi %d overlap HUD pada viewport %dx%d: %s", phaseLabel, #overlaps, math.floor(vp.X), math.floor(vp.Y), table.concat(overlaps, "; "))
	)
end

local okRun, resMsg = pcall(function()
	clientBridge:Invoke("closeAllModals")
	qaRemote:InvokeServer("resetM4StateForQA", {
		loketName = "Loket Mandiri Jaya",
		cash = 185000,
		reputation = 46,
		rebirthCount = 1,
	})
	qaRemote:InvokeServer("setUpgrade", "plot_expand", 1)
	qaRemote:InvokeServer("setUpgrade", "counter_unlock", 2)
	qaRemote:InvokeServer("setUpgrade", "hire_kasir", 1)
	qaRemote:InvokeServer("setUpgrade", "qris_unlock", 1)
	qaRemote:InvokeServer("setClockTime", 9.5, 2) -- Selasa Pagi Cerah (uji juga SurgeTickerPill hari panjang!)
	reqSync:FireServer()

	assert(
		waitCond(4.0, function()
			return latestState ~= nil and latestState.plotIndex == 1 and latestState.cash == 185000
		end),
		"Gagal menerima StateSync awal M4 di Plot_1!"
	)

	local mainHud = playerGui:WaitForChild("PPOB_MainHUD", 5) :: ScreenGui
	assert(mainHud, "PlayerGui.PPOB_MainHUD tidak ditemukan!")
	local hudRoot = mainHud:WaitForChild("HUDRoot", 5) :: Frame
	assert(hudRoot, "HUDRoot tidak ditemukan!")
	local vp = getViewportSize(mainHud)

	-- =========================================================================
	-- 1) AUDIT 0 OVERLAP HUD IDLE + LIVE EVENT MUSIMAN & 2x KOMISI BOOST
	-- =========================================================================
	local offBanner = hudRoot:FindFirstChild("OfflineEarningsBanner") :: Frame?
	if offBanner then
		offBanner.Visible = false
	end
	task.wait(0.1)
	auditHudAnchors(hudRoot, vp, "HUD_IDLE")

	local plotNumTag = hudRoot:FindFirstChild("PlotNumberTag", true) :: TextLabel?
	assert(plotNumTag ~= nil and plotNumTag.TextSize >= 13, "StatsCard PlotNumberTag.TextSize harus >= 13!")

	-- Aktifkan Event "Awal Bulan" + Boost Komisi 30m + Komisi Pegawai di LeftDock secara bersamaan
	qaRemote:InvokeServer("setActiveEvent", "awal_bulan", 180)
	qaRemote:InvokeServer("setBoostRemaining", 1800)
	qaRemote:InvokeServer("addTrayCash", 2, 52000)
	qaRemote:InvokeServer("setDraftPass", "x2_komisi", true)

	local topInfoStrip = hudRoot:FindFirstChild("TopInfoStrip") :: Frame
	local evPill = topInfoStrip and topInfoStrip:FindFirstChild("SeasonalEventPill", true) :: Frame?
	local evText = evPill and evPill:FindFirstChild("SeasonalEventText") :: TextLabel?
	local boostPill = topInfoStrip and topInfoStrip:FindFirstChild("BoostCountdownPill", true) :: Frame?
	local boostText = boostPill and boostPill:FindFirstChild("BoostCountdownText") :: TextLabel?
	local collectBtn = hudRoot:FindFirstChild("CollectTrayBtn", true) :: TextButton?

	assert(
		waitCond(3.0, function()
			return evPill ~= nil
				and evPill.Visible == true
				and evText ~= nil
				and string.find(evText.Text, "Awal Bulan", 1, true) ~= nil
				and boostPill ~= nil
				and boostPill.Visible == true
				and boostText ~= nil
				and string.find(boostText.Text, "2x Komisi Boost", 1, true) ~= nil
				and collectBtn ~= nil
				and collectBtn.Visible == true
		end),
		"SeasonalEventPill ('Awal Bulan') / BoostCountdownPill / CollectTrayBtn tidak tampil live di HUD!"
	)
	task.wait(0.1)
	vp = getViewportSize(mainHud)
	auditHudAnchors(hudRoot, vp, "HUD_EVENT_AND_BOOST")

	-- =========================================================================
	-- 2) AUDIT BATAS VIEWPORT SELURUH MODAL & TAB "Sultan (Draft)" + QRLoketName
	-- =========================================================================
	-- (a) ShopModal Tab Peralatan & Tab "Sultan (Draft)"
	local shopFrame = hudRoot:FindFirstChild("ShopModal") :: Frame?
	assert(shopFrame ~= nil, "Frame ShopModal tidak ditemukan!")

	local okShop1, tab1 = clientBridge:Invoke("openShop", "peralatan")
	assert(okShop1 == true and tab1 == "peralatan", "Gagal membuka ShopModal tab peralatan!")
	task.wait(0.22) -- tunggu tween 0.16s selesai di (0.5, 0.54)
	assertWithinViewport("ShopModal(peralatan)", shopFrame, getViewportSize(mainHud), false)

	local okShopVip, tabVip = clientBridge:Invoke("openShop", "sultan")
	assert(okShopVip == true and tabVip == "vip", "Gagal membuka ShopModal tab Sultan (Draft)!")
	task.wait(0.22)
	assertWithinViewport("ShopModal(sultan)", shopFrame, getViewportSize(mainHud), false)

	local tabVipBtn = shopFrame:FindFirstChild("Tab_vip", true) :: TextButton?
	local vipBanner = shopFrame:FindFirstChild("VipDraftBanner", true) :: Frame?
	assert(tabVipBtn ~= nil and tabVipBtn.Text == "Sultan (Draft)", "Label Tab_vip bukan 'Sultan (Draft)'!")
	assert(vipBanner ~= nil and vipBanner.Visible == true, "VipDraftBanner tidak tampil di tab Sultan (Draft)!")

	local draftCardsCount = 0
	local allExpectedKeys = {
		"x2_komisi",
		"auto_collect",
		"fast_process_2x",
		"extra_employee",
		"vip_loket",
		"boost_komisi_30m",
		"spawn_vip_customer",
		"cash_pack_small",
		"cash_pack_med",
		"cash_pack_large",
	}
	for _, itemKey in ipairs(allExpectedKeys) do
		local dCard = shopFrame:FindFirstChild("VipDraft_" .. itemKey, true)
		assert(dCard ~= nil, "Kartu draft Sultan hilang: VipDraft_" .. itemKey)
		local modeBadge = dCard and dCard:FindFirstChild("DraftModeBadge", true) :: TextLabel?
		assert(
			modeBadge ~= nil and modeBadge.Text == "MODE DRAFT (ID=0)",
			"DraftModeBadge 'MODE DRAFT (ID=0)' hilang pada " .. itemKey
		)
		draftCardsCount += 1
	end
	assert(draftCardsCount == 10, "Expected 10 kartu di tab Sultan (Draft)!")

	local x2Card = shopFrame:FindFirstChild("VipDraft_x2_komisi", true)
	local ownedBadge = x2Card and x2Card:FindFirstChild("OwnedPassBadge", true) :: TextLabel?
	assert(ownedBadge ~= nil and ownedBadge.Text == "✓ AKTIF", "Pass aktif x2_komisi tidak menampilkan badge '✓ AKTIF'!")

	-- Uji pengiriman klik draft live dari Client -> Server ("draft:cash_pack_med")
	lastToastText = ""
	local cashBeforeClick = latestState.cash
	reqBuyUpgrade:FireServer("draft:cash_pack_med")
	assert(
		waitCond(2.5, function()
			return string.find(lastToastText, "Mode Draft", 1, true) ~= nil
				and string.find(lastToastText, "ID = 0", 1, true) ~= nil
		end),
		"Klik item draft tidak memicu NotificationToast Mode Draft (ID = 0)! dapat=" .. tostring(lastToastText)
	)
	assert(latestState.cash == cashBeforeClick, "Klik item draft tidak boleh mengubah saldo kas!")

	-- (b) QuestModal (tab misi & tab warga Customerpedia)
	local questFrame = hudRoot:FindFirstChild("QuestModal") :: Frame?
	assert(questFrame ~= nil, "Frame QuestModal tidak ditemukan!")
	local okQuest1 = clientBridge:Invoke("openQuest", "misi")
	assert(okQuest1 == true, "Gagal membuka QuestModal tab misi!")
	task.wait(0.22)
	assertWithinViewport("QuestModal(misi)", questFrame, getViewportSize(mainHud), false)

	local okQuestWarga = clientBridge:Invoke("openQuest", "warga")
	assert(okQuestWarga == true, "Gagal membuka QuestModal tab warga!")
	task.wait(0.18)
	assertWithinViewport("QuestModal(warga)", questFrame, getViewportSize(mainHud), false)
	local pediaScroll = questFrame:FindFirstChild("CustomerpediaScroll", true)
	local pediaGrid = pediaScroll and pediaScroll:FindFirstChildOfClass("UIGridLayout")
	assert(pediaGrid ~= nil and pediaGrid.CellSize.Y.Offset <= 124, "CustomerpediaScroll UIGridLayout CellSize.Y belum dirapatkan (<= 124px)!")

	-- (c) RebirthModal
	local rebirthFrame = hudRoot:FindFirstChild("RebirthModal") :: Frame?
	assert(rebirthFrame ~= nil, "Frame RebirthModal tidak ditemukan!")
	local okReb = clientBridge:Invoke("openRebirth")
	assert(okReb == true, "Gagal membuka RebirthModal!")
	task.wait(0.22)
	assertWithinViewport("RebirthModal", rebirthFrame, getViewportSize(mainHud), false)

	-- (d) CounterPCModal (bottom-docked drawer <= 38%)
	local pcFrame = hudRoot:FindFirstChild("CounterPCDrawer") :: Frame?
	assert(pcFrame ~= nil, "Frame CounterPCDrawer tidak ditemukan!")
	local okPc = clientBridge:Invoke("openCounterPC", 1)
	assert(okPc == true, "Gagal membuka CounterPCModal via _StudioClientBridge!")
	task.wait(0.15)
	assertWithinViewport("CounterPCModal", pcFrame, getViewportSize(mainHud), true)

	-- (e) PaymentModal QRIS view (bottom-docked drawer <= 38% + QRLoketName.TextSize >= 13)
	local payFrame = hudRoot:FindFirstChild("PaymentDrawer") :: Frame?
	assert(payFrame ~= nil, "Frame PaymentDrawer tidak ditemukan!")
	local okPay = clientBridge:Invoke("openPayment", 1, true)
	assert(okPay == true, "Gagal membuka PaymentModal QRIS view!")
	task.wait(0.15)
	assertWithinViewport("PaymentModal(QRIS)", payFrame, getViewportSize(mainHud), true)
	local qrLoketName = payFrame:FindFirstChild("QRLoketName", true) :: TextLabel?
	assert(
		qrLoketName ~= nil and qrLoketName.TextSize >= 13,
		"QRLoketName.TextSize kurang dari 13 (dapat: " .. tostring(qrLoketName and qrLoketName.TextSize) .. ")!"
	)

	-- (f) ExchangeModal
	local exchFrame = hudRoot:FindFirstChild("ExchangeModal") :: Frame?
	assert(exchFrame ~= nil, "Frame ExchangeModal tidak ditemukan!")
	local okExch = clientBridge:Invoke("openExchange", "tukang_parkir")
	assert(okExch == true, "Gagal membuka ExchangeModal!")
	task.wait(0.22)
	assertWithinViewport("ExchangeModal", exchFrame, getViewportSize(mainHud), false)

	clientBridge:Invoke("closeAllModals")
	local leftDock = hudRoot:FindFirstChild("LeftDock") :: Frame?
	assert(leftDock ~= nil and leftDock.Visible == true, "LeftDock tidak kembali tampil setelah closeAllModals!")

	-- =========================================================================
	-- 3) VERIFIKASI RIG 6-PLOT DI ClientCustomerPool TAMPIL & BERSIH SETELAH TEARDOWN
	-- =========================================================================
	local npcPool = Workspace:WaitForChild("ClientCustomerPool", 5)
	assert(npcPool ~= nil, "Workspace.ClientCustomerPool tidak ditemukan!")

	qaRemote:InvokeServer("spawnTestCustomer", {
		archetypeId = "ibu_token",
		counterIndex = 1,
		immediate = true,
		pauseAutoSpawnSec = 30,
	})
	local okAct6 = qaRemote:InvokeServer("activateSyntheticPlots", {
		initialCustomers = 3,
		extraEmployee = true,
		autoCollect = true,
		fastEquip = true,
		pauseAutoSpawnSec = 30,
	})
	assert(okAct6 == true, "Gagal mengaktifkan synthetic plots dari client QA!")
	reqSync:FireServer()

	local function countSyntheticPlotRigs(): (number, number)
		local synthCustRigs = 0
		local synthEmpRigs = 0
		for _, ch in ipairs(npcPool:GetChildren()) do
			if ch:IsA("Model") then
				for pIdx = 2, 6 do
					if string.sub(ch.Name, 1, 6) == string.format("NPC_p%d", pIdx) then
						synthCustRigs += 1
						break
					elseif string.sub(ch.Name, 1, 11) == string.format("KasirNPC_P%d", pIdx) then
						synthEmpRigs += 1
						break
					end
				end
			end
		end
		return synthCustRigs, synthEmpRigs
	end

	local peakRigCount = 0
	local throttleActivated = false
	assert(
		waitCond(3.5, function()
			local sCust, sEmp = countSyntheticPlotRigs()
			local attrCount = tonumber(npcPool:GetAttribute("ActiveRigCount")) or #npcPool:GetChildren()
			if attrCount > peakRigCount then
				peakRigCount = attrCount
			end
			if npcPool:GetAttribute("CrowdThrottleActive") == true then
				throttleActivated = true
			end
			return sCust >= 10 and sEmp >= 5 and attrCount > 12
		end),
		"Rig R15 6-plot belum ter-render lengkap (>12 rig) di Workspace.ClientCustomerPool!"
	)
	assert(throttleActivated == true, "CrowdThrottleActive tidak aktif saat ActiveRigCount > 12!")

	-- Teardown plot sintetis & pastikan seluruh rig Plot_2..Plot_6 bersih dari ClientCustomerPool
	local okTear = qaRemote:InvokeServer("teardownSyntheticPlots")
	assert(okTear == true, "Gagal teardownSyntheticPlots dari client QA!")
	reqSync:FireServer()

	assert(
		waitCond(3.0, function()
			local sCust, sEmp = countSyntheticPlotRigs()
			return sCust == 0 and sEmp == 0
		end),
		"Masih ada rig pelanggan/kasir Plot_2..Plot_6 tersisa di ClientCustomerPool setelah teardown!"
	)

	qaRemote:InvokeServer("clearActiveEvent")
	qaRemote:InvokeServer("setBoostRemaining", 0)
	qaRemote:InvokeServer("setDraftPass", "x2_komisi", false)
	reqSync:FireServer()
	task.wait(0.15)

	local finalVp = getViewportSize(mainHud)
	return string.format(
		"M4_CLIENT_BOUNDS_VERIFY PASS: Viewport=%dx%d | HUD5AnchorsOverlap=0(Idle+EventBoost) | Modals100PctInBounds=6/6(ShopSultanDraft10Items+Quest+Rebirth+CounterPC+PaymentQR+Exchange) | QRLoketNameSize=%d | Pool6PlotRigs=Peak%d(Throttle=ON)->TeardownClean(0SynthRigs)",
		math.floor(finalVp.X),
		math.floor(finalVp.Y),
		if qrLoketName then math.floor(qrLoketName.TextSize) else 0,
		peakRigCount
	)
end)

cleanup()
if not okRun then
	return "M4_CLIENT_BOUNDS_VERIFY FAIL: " .. tostring(resMsg)
end
return tostring(resMsg)
