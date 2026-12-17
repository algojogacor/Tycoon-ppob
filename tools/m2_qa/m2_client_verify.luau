--!strict
-- tools/m2_qa/m2_client_verify.luau
-- Milestone 2 End-to-End Live Client Verification (jalankan di Studio Client context saat Play mode):
-- Menguji seluruh alur M2 secara live melalui RemoteEvent asli + UI PlayerGui + model 3D:
--   (a) Seluruh 12 upgrade: 4 uji prasyarat gagal sebelum syarat terpenuhi, lalu beli berurutan hingga MAKS
--       beserta verifikasi swap 3D (pc_5, printer_5, sign_4, ac_3, seating_3, qris_standee, router_box,
--       plot_expand Lv.1-2 + Counter_2..3) dan buka/tutup ShopModal 4 tab.
--   (b) drawerStock terbatas nyata, pembayaran QRIS, Permen Darurat (kekurangan <= Rp2.000),
--       RequestAskExactCash "SPEED_BOOST" ("Proses Ngebut!"), penipu_kasbon ("REJECT_FRAUD"), RestMode (BUKA <-> ISTIRAHAT).
--   (c) RequestExchangeCash di ExchangePoint kampung (ditolak saat > 22 studs, berhasil 1:1 saat <= 22 studs + ExchangeModal).
--   (d) Seluruh 4 gangguan fisik (PC_STALLED, PRINTER_JAMMED + 3D kucing_tidur, ROUTER_DOWN, MCB_JEGLEK)
--       diperbaiki live via RequestFixMachine (3x tap PC/Printer, 1x tap Router/MCB).
--   (e) Kasir R15 otomatis EmployeeService (KasirNPC_P1_C2 & KasirNPC_P1_C3) di Counter_2 & Counter_3
--       melayani pelanggan -> CashTray + CashStackVisual terisi -> RequestCollectTray masuk ke kas pemain.
--   (f) WorldCycleService ClockTime & ticker "Info Warga Hari Ini" surge di StateSync.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
assert(player, "[m2_client_verify] Wajib dijalankan di Client context!")

local remotes = ReplicatedStorage:WaitForChild("Remotes", 5)
assert(remotes, "[m2_client_verify] ReplicatedStorage.Remotes tidak ditemukan!")
local qaRemote = ReplicatedStorage:WaitForChild("_StudioQARemote", 5) :: RemoteFunction
assert(qaRemote and qaRemote:IsA("RemoteFunction"), "[m2_client_verify] ReplicatedStorage._StudioQARemote tidak ditemukan!")
local playerGui = player:WaitForChild("PlayerGui", 5)
local clientBridge = playerGui:WaitForChild("_StudioClientBridge", 5) :: BindableFunction
assert(clientBridge and clientBridge:IsA("BindableFunction"), "[m2_client_verify] PlayerGui._StudioClientBridge tidak ditemukan!")

local function getRemote(name: string): RemoteEvent
	local r = remotes:WaitForChild(name, 5)
	assert(r and r:IsA("RemoteEvent"), "Missing RemoteEvent: " .. name)
	return r
end

local reqSync = getRemote("RequestSyncState")
local reqVerify = getRemote("RequestVerifyIdpel")
local reqSelectPay = getRemote("RequestSelectPayment")
local reqChange = getRemote("RequestConfirmChange")
local reqAskExact = getRemote("RequestAskExactCash")
local reqPrint = getRemote("RequestPrintReceipt")
local reqHandover = getRemote("RequestHandoverReceipt")
local reqFix = getRemote("RequestFixMachine")
local reqExchange = getRemote("RequestExchangeCash")
local reqCollectTray = getRemote("RequestCollectTray")
local reqBuyUpgrade = getRemote("RequestBuyUpgrade")

local evState = getRemote("StateSync")
local evSpawn = getRemote("CustomerSpawned")
local evUpdate = getRemote("CustomerUpdated")
local evRemoved = getRemote("CustomerRemoved")
local evToast = getRemote("NotificationToast")

local latestState: any = nil
local customersById: { [string]: any } = {}
local lastToastLevel = ""
local lastToastText = ""
local toastSeq = 0
local conns: { RBXScriptConnection } = {}

local function cleanup()
	for _, c in ipairs(conns) do
		c:Disconnect()
	end
end

table.insert(conns, evState.OnClientEvent:Connect(function(st)
	latestState = st
end))
table.insert(conns, evSpawn.OnClientEvent:Connect(function(data)
	if typeof(data) == "table" and data.id then
		customersById[data.id] = data
	end
end))
table.insert(conns, evUpdate.OnClientEvent:Connect(function(data)
	if typeof(data) == "table" and data.id then
		customersById[data.id] = data
	end
end))
table.insert(conns, evRemoved.OnClientEvent:Connect(function(idOrData)
	if typeof(idOrData) == "string" then
		customersById[idOrData] = nil
	elseif typeof(idOrData) == "table" and idOrData.id then
		customersById[idOrData.id] = nil
	end
end))
table.insert(conns, evToast.OnClientEvent:Connect(function(payload, msgFallback)
	toastSeq += 1
	if typeof(payload) == "table" then
		lastToastLevel = tostring(payload.level or "")
		lastToastText = tostring(payload.text or "")
	else
		lastToastLevel = tostring(payload or "")
		lastToastText = tostring(msgFallback or "")
	end
end))

local function sumDrawerRupiah(stock: { [string]: any }): number
	local sum = 0
	for _, denom in ipairs({ 1000, 2000, 5000, 10000, 20000, 50000, 100000 }) do
		sum += denom * (tonumber(stock[tostring(denom)]) or 0)
	end
	return sum
end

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
	-- 0) Pastikan baseline starter bersih (aman dijalankan berulang kali)
	local starterUpgrades: { { any } } = {
		{ "hire_kasir", 0 },
		{ "counter_unlock", 1 },
		{ "plot_expand", 0 },
		{ "sign_level", 0 },
		{ "pc_level", 1 },
		{ "printer_level", 1 },
		{ "ac_level", 0 },
		{ "seating_level", 0 },
		{ "drawer_level", 1 },
		{ "qris_unlock", 0 },
		{ "router_backup", 0 },
		{ "stabilizer_listrik", 0 },
	}
	for _, pair in ipairs(starterUpgrades) do
		qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
	end
	qaRemote:InvokeServer("clearDisruptions")
	qaRemote:InvokeServer("setRestMode", false)
	qaRemote:InvokeServer("setTutorialsCompleted", 3)
	qaRemote:InvokeServer("setCash", 15000000)
	qaRemote:InvokeServer("setRep", 30)
	qaRemote:InvokeServer("setDrawerStock", {
		["1000"] = 15,
		["2000"] = 10,
		["5000"] = 8,
		["10000"] = 5,
		["20000"] = 2,
		["50000"] = 0,
		["100000"] = 0,
	})
	qaRemote:InvokeServer("clearCustomers", 120)

	reqSync:FireServer()
	assert(
		waitCond(5.0, function()
			return latestState ~= nil and latestState.plotIndex == 1 and latestState.cash == 15000000
		end),
		"Gagal menerima baseline StateSync Plot_1!"
	)

	local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
	assert(plot, "Workspace.Plots.Plot_1 tidak ditemukan!")
	local c1 = plot.Counters:FindFirstChild("Counter_1")
	local c2 = plot.Counters:FindFirstChild("Counter_2")
	local c3 = plot.Counters:FindFirstChild("Counter_3")
	local empSpot1 = c1:FindFirstChild("EmployeeSpot") :: BasePart
	local custSpot1 = c1:FindFirstChild("CustomerSpot") :: BasePart
	local char = player.Character or player.CharacterAdded:Wait()
	local hrp = char:WaitForChild("HumanoidRootPart", 5) :: BasePart
	assert(empSpot1 and custSpot1 and hrp, "Anchor Counter_1 atau HRP tidak ditemukan!")

	local function standBehindCounter1()
		local standPos = empSpot1.Position + Vector3.new(0, 3.0, 0)
		local lookPos = Vector3.new(custSpot1.Position.X, standPos.Y, custSpot1.Position.Z)
		pcall(function()
			player:RequestStreamAroundAsync(standPos)
		end)
		char:PivotTo(CFrame.lookAt(standPos, lookPos))
		task.wait(0.85)
	end

	-- 1) Submit nama loket kustom & tutup modal nama
	clientBridge:Invoke("submitLoketName", "Loket Mandiri Jaya")
	assert(
		waitCond(4.0, function()
			return latestState.loketName == "Loket Mandiri Jaya"
		end),
		"Gagal menyimpan nama loket 'Loket Mandiri Jaya'!"
	)
	clientBridge:Invoke("closeAllModals")

	-- =========================================================================
	-- (a) UJI 12 UPGRADE: 4 PRASYARAT GAGAL + BELI URUT MAKS + SWAP 3D + 4 TAB
	-- =========================================================================
	for _, tabId in ipairs({ "peralatan", "kenyamanan", "karyawan", "vip" }) do
		local okTab = clientBridge:Invoke("openShop", tabId)
		assert(okTab == true, "Gagal membuka ShopModal tab: " .. tabId)
		task.wait(0.05)
	end
	clientBridge:Invoke("closeShop")

	local lastBuyAt = 0
	local function throttleBuy()
		local waitRem = 0.33 - (os.clock() - lastBuyAt)
		if waitRem > 0 then
			task.wait(waitRem)
		end
		lastBuyAt = os.clock()
	end

	local function expectUpgradeRejected(upgradeId: string, expectedStayLv: number, label: string)
		throttleBuy()
		local prevSeq = toastSeq
		reqBuyUpgrade:FireServer(upgradeId)
		assert(
			waitCond(1.2, function()
				return toastSeq > prevSeq
			end),
			"Tidak ada respons toast penolakan untuk " .. label
		)
		assert(lastToastLevel == "error", "Prasyarat " .. label .. " seharusnya error, dapat: " .. lastToastLevel .. " (" .. lastToastText .. ")")
		assert(
			tonumber(latestState.upgrades[upgradeId]) == expectedStayLv,
			string.format("Prasyarat %s bocor! %s naik ke %s", label, upgradeId, tostring(latestState.upgrades[upgradeId]))
		)
	end

	local function buyUpgradeLive(upgradeId: string, expectedLv: number)
		throttleBuy()
		reqBuyUpgrade:FireServer(upgradeId)
		local okBought = waitCond(0.55, function()
			return tonumber(latestState.upgrades[upgradeId]) == expectedLv
		end)
		if not okBought then
			-- Retry sekali jika kebetulan berimpitan frame jitter
			throttleBuy()
			reqBuyUpgrade:FireServer(upgradeId)
			okBought = waitCond(1.0, function()
				return tonumber(latestState.upgrades[upgradeId]) == expectedLv
			end)
		end
		assert(
			okBought,
			string.format(
				"Gagal beli %s -> Lv.%d (sekarang=%s, toast=%s)",
				upgradeId,
				expectedLv,
				tostring(latestState.upgrades[upgradeId]),
				lastToastText
			)
		)
	end

	-- 4 Cek Prasyarat Gagal Sebelum Syarat Terpenuhi!
	expectUpgradeRejected("counter_unlock", 1, "counter_unlock Lv.2 tanpa plot_expand>=1")
	expectUpgradeRejected("hire_kasir", 0, "hire_kasir Lv.1 tanpa counter_unlock>=2")

	buyUpgradeLive("plot_expand", 1)
	buyUpgradeLive("counter_unlock", 2)
	expectUpgradeRejected("counter_unlock", 2, "counter_unlock Lv.3 tanpa plot_expand>=2")

	buyUpgradeLive("hire_kasir", 1)
	expectUpgradeRejected("hire_kasir", 1, "hire_kasir Lv.2 tanpa counter_unlock>=3")

	-- Lanjutkan beli seluruh sisa upgrade secara berurutan hingga MAKS!
	buyUpgradeLive("plot_expand", 2)
	buyUpgradeLive("counter_unlock", 3)
	buyUpgradeLive("hire_kasir", 2)

	for lv = 1, 4 do
		buyUpgradeLive("sign_level", lv)
	end
	for lv = 2, 5 do
		buyUpgradeLive("pc_level", lv)
	end
	for lv = 2, 5 do
		buyUpgradeLive("printer_level", lv)
	end
	for lv = 1, 3 do
		buyUpgradeLive("ac_level", lv)
	end
	for lv = 1, 3 do
		buyUpgradeLive("seating_level", lv)
	end
	for lv = 2, 3 do
		buyUpgradeLive("drawer_level", lv)
	end
	buyUpgradeLive("qris_unlock", 1)
	buyUpgradeLive("router_backup", 1)
	buyUpgradeLive("stabilizer_listrik", 1)

	-- Verifikasi seluruh swap 3D di Plot_1!
	local vm = plot:FindFirstChild("VisualMounts")
	local activeSign = vm and vm.Sign:FindFirstChild("ActiveSign")
	assert(activeSign ~= nil, "3D ActiveSign (sign_4) tidak terpasang!")
	local foundSignText = false
	for _, d in ipairs(activeSign:GetDescendants()) do
		if d:IsA("TextLabel") and string.find(string.upper(d.Text), "MANDIRI JAYA") then
			foundSignText = true
			break
		end
	end
	assert(foundSignText, "Nama 'LOKET MANDIRI JAYA' tidak dipertahankan pada swap sign_4!")
	assert(vm.AC:FindFirstChild("ActiveAC_1") ~= nil and vm.AC:FindFirstChild("ActiveAC_2") ~= nil, "ActiveAC_1/2 (ac_3) tidak terpasang!")
	assert(vm.Seating:FindFirstChild("ActiveSeating") ~= nil, "ActiveSeating (seating_3) tidak terpasang!")
	assert(plot.RouterAnchor:FindFirstChild("ActiveRouter") ~= nil, "ActiveRouter (router_box) tidak terpasang!")

	for cIdx, cf in ipairs({ c1, c2, c3 }) do
		local pcM = cf.PCAnchor:FindFirstChild("ActivePC")
		local prM = cf.PrinterAnchor:FindFirstChild("ActivePrinter")
		local qrM = cf.QRISAnchor:FindFirstChild("ActiveQRIS")
		assert(pcM ~= nil, "Counter_" .. cIdx .. " ActivePC (pc_5) tidak terpasang!")
		assert(prM ~= nil and prM:FindFirstChild("PaperExit", true) ~= nil, "Counter_" .. cIdx .. " ActivePrinter (printer_5) tidak terpasang!")
		assert(qrM ~= nil, "Counter_" .. cIdx .. " ActiveQRIS (qris_standee) tidak terpasang!")
	end

	-- Pastikan pool NPC R15 kasir otomatis muncul di Counter_2 & Counter_3
	local npcPool = Workspace:WaitForChild("ClientCustomerPool", 4)
	assert(
		npcPool ~= nil
			and waitCond(3.0, function()
				return npcPool:FindFirstChild("KasirNPC_P1_C2") ~= nil and npcPool:FindFirstChild("KasirNPC_P1_C3") ~= nil
			end),
		"R15 KasirNPC_P1_C2 / KasirNPC_P1_C3 tidak muncul di Workspace.ClientCustomerPool!"
	)

	-- =========================================================================
	-- (e-start) MULAI LAYANAN OTOMATIS KASIR R15 DI COUNTER_2 & COUNTER_3 PARALEL
	-- =========================================================================
	local okEmpC2 = qaRemote:InvokeServer("spawnTestCustomer", {
		archetypeId = "bapak_tagihan",
		serviceId = "pln_postpaid",
		counterIndex = 2,
		immediate = true,
		pauseAutoSpawnSec = 120,
	})
	local okEmpC3 = qaRemote:InvokeServer("spawnTestCustomer", {
		archetypeId = "vip_juragan",
		serviceId = "pdam",
		counterIndex = 3,
		immediate = true,
		pauseAutoSpawnSec = 120,
	})
	assert(okEmpC2 == true and okEmpC3 == true, "Gagal spawn pelanggan uji untuk Kasir R15 Counter_2/3!")

	-- =========================================================================
	-- (c) UJI RequestExchangeCash (GAGAL SAAT > 22 STUDS, LULUS 1:1 SAAT DEKAT)
	-- =========================================================================
	standBehindCounter1()
	local onesBeforeFar = tonumber(latestState.drawerStock["1000"]) or 0
	local prevSeqEx = toastSeq
	reqExchange:FireServer("tukang_parkir", 1000, 1)
	assert(
		waitCond(1.2, function()
			return toastSeq > prevSeqEx
		end),
		"Tidak ada toast penolakan saat RequestExchangeCash dari jarak > 22 studs!"
	)
	assert(lastToastLevel == "error", "RequestExchangeCash jarak jauh seharusnya ditolak error!")
	assert((tonumber(latestState.drawerStock["1000"]) or 0) == onesBeforeFar, "drawerStock berubah padahal > 22 studs!")

	local exPoint = Workspace.Map.ExchangePoints:FindFirstChild("tukang_parkir")
	local exPart = exPoint and (exPoint:FindFirstChild("PromptPart") or exPoint:FindFirstChild("NPCAnchor")) :: BasePart
	assert(exPart, "ExchangePoints.tukang_parkir PromptPart tidak ditemukan!")
	pcall(function()
		player:RequestStreamAroundAsync(exPart.Position)
	end)
	char:PivotTo(CFrame.lookAt(exPart.Position + Vector3.new(0, 3.0, 3.2), exPart.Position + Vector3.new(0, 3.0, 0)))
	task.wait(1.2)

	-- Pastikan ExchangeModal bisa dibuka (auto-open jarak <=6.5 atau via bridge)
	if not clientBridge:Invoke("getUIState").exchangeVisible then
		clientBridge:Invoke("openExchange", "tukang_parkir")
	end
	assert(clientBridge:Invoke("getUIState").exchangeVisible == true, "ExchangeModal gagal terbuka di tukang_parkir!")

	local sumBeforeEx = sumDrawerRupiah(latestState.drawerStock)
	local onesBeforeNear = tonumber(latestState.drawerStock["1000"]) or 0
	reqExchange:FireServer("tukang_parkir", 1000, 1)
	assert(
		waitCond(2.0, function()
			return (tonumber(latestState.drawerStock["1000"]) or 0) == onesBeforeNear + 10
		end),
		"RequestExchangeCash dekat tukang_parkir gagal menambah +10 lembar Rp1.000 (toast=" .. lastToastText .. ")"
	)
	assert(sumDrawerRupiah(latestState.drawerStock) == sumBeforeEx, "Total nilai Rupiah laci tidak kekal 1:1 di tukang_parkir!")
	clientBridge:Invoke("closeExchange")

	-- Kembali ke belakang Counter_1
	standBehindCounter1()
	clientBridge:Invoke("closeAllModals")

	-- =========================================================================
	-- (b) UJI GAMEPLAY KASIR M2: PENIPU KASBON, SPEED_BOOST, PERMEN DARURAT, QRIS, RESTMODE
	-- =========================================================================
	local lastAskAt = 0
	local function fireAskExactSafe(cIdx: number, action: string)
		local rem = 0.42 - (os.clock() - lastAskAt)
		if rem > 0 then
			task.wait(rem)
		end
		lastAskAt = os.clock()
		reqAskExact:FireServer(cIdx, action)
	end

	-- (b.1) Tolak Penipu Kasbon (REJECT_FRAUD -> +3 Reputasi)
	local repBeforeFraud = latestState.reputation
	local okFraud, fraudCust = qaRemote:InvokeServer("spawnTestCustomer", {
		archetypeId = "penipu_kasbon",
		serviceId = "pulsa",
		counterIndex = 1,
		immediate = true,
		pauseAutoSpawnSec = 120,
	})
	assert(okFraud == true and typeof(fraudCust) == "table", "Gagal spawn penipu_kasbon!")
	fireAskExactSafe(1, "REJECT_FRAUD")
	assert(
		waitCond(2.0, function()
			return latestState.reputation >= repBeforeFraud + 2
		end),
		"REJECT_FRAUD tidak memberikan bonus reputasi (toast=" .. lastToastText .. ")"
	)

	-- (b.2) Stok Laci Terbatas + Proses Ngebut (SPEED_BOOST) + Permen Darurat (shortfall Rp1.000 <= Rp2.000)
	-- Set pc_level sementara ke 2 (processSec=2.4s) agar jendela PROCESSING_PC cukup lebar untuk uji SPEED_BOOST deterministik, lalu kembalikan ke 5!
	qaRemote:InvokeServer("setUpgrade", "pc_level", 2)
	qaRemote:InvokeServer("setDrawerStock", {
		["1000"] = 0,
		["2000"] = 0,
		["5000"] = 1,
		["10000"] = 0,
		["20000"] = 0,
		["50000"] = 1,
		["100000"] = 0,
	})
	reqSync:FireServer()
	task.wait(0.2)

	local okPermenCust, permenCust = qaRemote:InvokeServer("spawnTestCustomer", {
		archetypeId = "ibu_token",
		serviceId = "pulsa",
		unitAmount = 14000,
		billCount = 1,
		paidAmount = 20000, -- Tagihan 14.000, bayar 20.000 -> kembalian 6.000 (laci cuma punya 1x 5.000 -> kurang Rp1.000!)
		paymentMethod = "cash",
		counterIndex = 1,
		immediate = true,
		pauseAutoSpawnSec = 120,
	})
	assert(okPermenCust == true and typeof(permenCust) == "table", "Gagal spawn pelanggan uji Permen Darurat!")
	local pId = permenCust.id
	local pIdpel = tostring(permenCust.order.idpel)
	local pLast4 = string.sub(pIdpel, math.max(1, #pIdpel - 3), #pIdpel)

	reqVerify:FireServer(1, pLast4, 1, false)
	assert(
		waitCond(1.5, function()
			return customersById[pId] ~= nil and customersById[pId].state == "PROCESSING_PC"
		end),
		"Pelanggan tidak masuk PROCESSING_PC!"
	)

	-- Klik Proses Ngebut (SPEED_BOOST) saat PROCESSING_PC!
	fireAskExactSafe(1, "SPEED_BOOST")
	assert(
		waitCond(3.0, function()
			return customersById[pId] ~= nil and customersById[pId].state == "CASH_HANDLING"
		end),
		"Pelanggan tidak mencapai CASH_HANDLING setelah SPEED_BOOST!"
	)
	assert(customersById[pId].timingBonusApplied == true, "SPEED_BOOST timingBonusApplied tidak tercatat!")
	qaRemote:InvokeServer("setUpgrade", "pc_level", 5)

	-- Buktikan stok laci benar-benar terbatas: paksa kirim {5000=1, 1000=1} saat stok 1000 == 0 -> WAJIB DITOLAK!
	local prevSeqStock = toastSeq
	reqChange:FireServer(1, { ["5000"] = 1, ["1000"] = 1 })
	assert(
		waitCond(1.2, function()
			return toastSeq > prevSeqStock
		end),
		"Tidak ada penolakan saat memilih pecahan Rp1.000 yang stoknya 0!"
	)
	assert(lastToastLevel == "error" and customersById[pId].state == "CASH_HANDLING", "Stok laci kosong tidak ditolak server!")

	-- Sekarang gunakan PERMEN_DARURAT untuk menutup kekurangan Rp1.000 (2 butir permen)!
	local permenUsedBefore = tonumber(latestState.permenUsedCount) or 0
	local cashBeforePermenTx = latestState.cash
	fireAskExactSafe(1, "PERMEN_DARURAT")
	assert(
		waitCond(1.5, function()
			return customersById[pId] ~= nil and customersById[pId].state == "READY_TO_PRINT"
		end),
		"PERMEN_DARURAT gagal memajukan state ke READY_TO_PRINT (toast=" .. lastToastText .. ")"
	)
	assert((tonumber(latestState.drawerStock["5000"]) or 0) == 0, "Lembar Rp5.000 tidak terpakai saat Permen Darurat!")
	assert((tonumber(latestState.drawerStock["20000"]) or 0) == 1, "Uang Rp20.000 pelanggan tidak masuk ke drawerStock!")

	reqPrint:FireServer(1)
	assert(
		waitCond(2.5, function()
			return customersById[pId] ~= nil and customersById[pId].state == "READY_HANDOVER"
		end),
		"Gagal menyelesaikan cetak struk setelah Permen Darurat!"
	)
	task.wait(0.28)
	reqHandover:FireServer(1)
	assert(
		waitCond(2.0, function()
			return latestState.cash > cashBeforePermenTx and (tonumber(latestState.permenUsedCount) or 0) >= permenUsedBefore + 2
		end),
		"Handover Permen Darurat tidak menambah kas / permenUsedCount!"
	)

	-- (b.3) Transaksi Pembayaran QRIS Penuh (0 uang kembalian laci terpakai!)
	local drawerBeforeQris = sumDrawerRupiah(latestState.drawerStock)
	local cashBeforeQris = latestState.cash
	local okQrisCust, qrisCust = qaRemote:InvokeServer("spawnTestCustomer", {
		archetypeId = "karyawan_qris",
		serviceId = "ewallet",
		paymentMethod = "qris",
		counterIndex = 1,
		immediate = true,
		pauseAutoSpawnSec = 120,
	})
	assert(okQrisCust == true and typeof(qrisCust) == "table", "Gagal spawn karyawan_qris!")
	local qId = qrisCust.id
	local qIdpel = tostring(qrisCust.order.idpel)
	local qLast4 = string.sub(qIdpel, math.max(1, #qIdpel - 3), #qIdpel)

	task.wait(0.28)
	reqVerify:FireServer(1, qLast4, qrisCust.order.billCount, true)
	assert(
		waitCond(2.5, function()
			return customersById[qId] ~= nil and customersById[qId].state == "CASH_HANDLING"
		end),
		"Transaksi QRIS tidak mencapai CASH_HANDLING!"
	)
	reqSelectPay:FireServer(1, "QRIS")
	assert(
		waitCond(1.8, function()
			local st = customersById[qId] and customersById[qId].state
			return st == "QRIS_CONFIRM" or st == "READY_TO_PRINT"
		end),
		"RequestSelectPayment('QRIS') gagal masuk QRIS_CONFIRM!"
	)
	if customersById[qId] and customersById[qId].state == "QRIS_CONFIRM" then
		task.wait(0.28)
		reqChange:FireServer(1, {})
	end
	assert(
		waitCond(2.0, function()
			return customersById[qId] ~= nil and customersById[qId].state == "READY_TO_PRINT"
		end),
		"Konfirmasi QRIS tidak masuk READY_TO_PRINT!"
	)
	task.wait(0.28)
	reqPrint:FireServer(1)
	assert(
		waitCond(2.5, function()
			return customersById[qId] ~= nil and customersById[qId].state == "READY_HANDOVER"
		end),
		"Cetak struk QRIS tidak masuk READY_HANDOVER!"
	)
	task.wait(0.28)
	reqHandover:FireServer(1)
	assert(
		waitCond(2.0, function()
			return latestState.cash > cashBeforeQris
		end),
		"Handover QRIS tidak menambah kas pemain!"
	)
	assert(sumDrawerRupiah(latestState.drawerStock) == drawerBeforeQris, "Pembayaran QRIS tidak boleh mengubah stok uang kertas di laci!")

	-- (b.4) RestMode (BUKA <-> ISTIRAHAT) tersinkron ke StateSync Client
	qaRemote:InvokeServer("setRestMode", true)
	assert(
		waitCond(1.5, function()
			return latestState.restMode == true
		end),
		"StateSync.restMode tidak berubah ke true (ISTIRAHAT)!"
	)
	qaRemote:InvokeServer("setRestMode", false)
	assert(
		waitCond(1.5, function()
			return latestState.restMode == false
		end),
		"StateSync.restMode tidak kembali ke false (BUKA)!"
	)

	-- =========================================================================
	-- (e-finish) VERIFIKASI KASIR R15 OTOMATIS SELESAI MELAYANI & COLLECT TRAY
	-- =========================================================================
	assert(
		waitCond(6.0, function()
			return (tonumber(latestState.employeeTrayCash) or 0) > 0
				and c2.CashTrayAnchor:FindFirstChild("CashStackVisual") ~= nil
				and c3.CashTrayAnchor:FindFirstChild("CashStackVisual") ~= nil
		end),
		"Kasir R15 Counter_2 & Counter_3 belum mengisi CashTray / CashStackVisual! tray=" .. tostring(latestState.employeeTrayCash)
	)
	local trayBeforeCollect = tonumber(latestState.employeeTrayCash) or 0
	local cashBeforeCollect = latestState.cash
	assert(c2.CollectPad.CollectPrompt.Enabled == true, "Counter_2 CollectPrompt seharusnya aktif saat nampan berisi uang!")

	reqCollectTray:FireServer(0)
	assert(
		waitCond(2.0, function()
			return (tonumber(latestState.employeeTrayCash) or 0) == 0 and latestState.cash >= cashBeforeCollect + trayBeforeCollect
		end),
		"RequestCollectTray gagal memindahkan komisi kasir ke saldo pemain!"
	)
	assert(c2.CashTrayAnchor:FindFirstChild("CashStackVisual") == nil, "CashStackVisual Counter_2 masih tertinggal setelah diambil!")

	-- =========================================================================
	-- (d) UJI LIVE RequestFixMachine UNTUK KE-4 GANGGUAN FISIK
	-- =========================================================================
	standBehindCounter1()

	local function triggerAndFixLive(kind: string, taps: number, extraCheck: (() -> ())?)
		local okTrig = qaRemote:InvokeServer("triggerDisruption", kind, 1)
		assert(okTrig == true, "Gagal memicu gangguan " .. kind)
		assert(
			waitCond(1.5, function()
				return latestState.disruptions ~= nil and latestState.disruptions[kind] ~= nil
			end),
			"StateSync.disruptions tidak memuat " .. kind
		)
		if extraCheck then
			extraCheck()
		end
		for _ = 1, taps do
			task.wait(0.18)
			reqFix:FireServer(kind, 1)
		end
		assert(
			waitCond(1.8, function()
				return latestState.disruptions == nil or latestState.disruptions[kind] == nil
			end),
			"RequestFixMachine gagal menyelesaikan gangguan " .. kind .. " setelah " .. tostring(taps) .. " tap!"
		)
	end

	triggerAndFixLive("PC_STALLED", 3)
	triggerAndFixLive("PRINTER_JAMMED", 3, function()
		assert(
			c1.PrinterAnchor:FindFirstChild("KucingTidurDisruption") ~= nil,
			"Model 3D kucing_tidur tidak muncul di atas ActivePrinter saat PRINTER_JAMMED!"
		)
	end)
	assert(c1.PrinterAnchor:FindFirstChild("KucingTidurDisruption") == nil, "kucing_tidur belum hilang setelah PRINTER_JAMMED diperbaiki!")
	triggerAndFixLive("ROUTER_DOWN", 1)
	triggerAndFixLive("MCB_JEGLEK", 1, function()
		assert(plot:GetAttribute("MCBTripped") == true, "Atribut MCBTripped tidak aktif saat MCB_JEGLEK!")
	end)
	assert(plot:GetAttribute("MCBTripped") == false, "Atribut MCBTripped belum pulih setelah RequestFixMachine!")

	-- =========================================================================
	-- (f) UJI WorldCycleService & "Info Warga Hari Ini" DI StateSync CLIENT
	-- =========================================================================
	qaRemote:InvokeServer("setClockTime", 16.5, 6)
	assert(
		waitCond(1.5, function()
			return latestState.surgeInfo ~= nil
				and latestState.surgeInfo.dayName == "Sabtu"
				and string.find(tostring(latestState.dayTimeLabel), "16:") ~= nil
		end),
		"StateSync tidak memperbarui jam sore 16:30 / Info Warga Hari Ini (Sabtu)!"
	)

	-- Kembalikan jam pagi cerah & laci sehat
	qaRemote:InvokeServer("setClockTime", 9.6, 1)
	qaRemote:InvokeServer("setDrawerStock", {
		["1000"] = 20,
		["2000"] = 15,
		["5000"] = 12,
		["10000"] = 8,
		["20000"] = 5,
		["50000"] = 2,
		["100000"] = 0,
	})
	clientBridge:Invoke("closeAllModals")

	return string.format(
		"M2_CLIENT_VERIFY PASS: 12Upgrades+4PrereqReject+3DSwaps=OK | Shop4Tab=OK | Exchange(>22m reject & <=6m 1:1)=OK | FraudReject(+3Rep)=OK | SpeedBoost+PermenDarurat=OK | QRIS(0-change)=OK | RestMode=OK | R15KasirAutoServe+CollectTray(+Rp%d)=OK | 4DisruptionsFix(Cat+MCB+Router+PC)=OK | WorldCycleSurge=OK",
		trayBeforeCollect
	)
end)

cleanup()
if not okRun then
	return "M2_CLIENT_VERIFY FAIL: " .. tostring(resMsg)
end
return tostring(resMsg)
