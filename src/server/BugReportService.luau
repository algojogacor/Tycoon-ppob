--!strict
-- BugReportService.luau
-- Layanan server-authoritative untuk "Lapor Bug / Feedback" in-game & "Inbox Creator".
-- Fitur lengkap:
-- 1. Validasi ketat payload RemoteEvent (typeof string, whitelist 5 kategori, maks 200 karakter, cooldown 60 detik/pemain).
-- 2. Server State Snapshot akurat langsung dari service server (uang, stok receh detail, upgrade aktif,
--    status PC/printer busy/rusak/idle, serta jumlah & state NPC di antrean loket pemain).
-- 3. Breadcrumb Jejak Aksi (maks 8 aksi terakhir dalam 5 menit) via observer pasif RemoteEvent + annotasi toast penolakan.
-- 4. Dual Log (maks 5 error/warning unik Client + maks 5 error/warning unik Server dalam 5 menit via LogService.MessageOut).
-- 5. TextService filter & DataStore UpdateAsync ring-buffer (80 laporan) dibungkus pcall + fallback aman saat Studio,
--    disertai ringkasan ke Server Output (F9).
-- 6. Otorisasi Inbox Creator ("list" & "delete") ketat di server HANYA untuk game.CreatorId (atau aktif di Studio).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local BugReportConfig = require(ReplicatedStorage.Shared.Config.BugReportConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local PlotService = require(script.Parent.PlotService)
local EconomyService = require(script.Parent.EconomyService)
local CustomerService = require(script.Parent.CustomerService)
local TransactionService = require(script.Parent.TransactionService)
local NightSecurityService = require(script.Parent.NightSecurityService)

local BugReportService = {}

local remotesFolder: Folder? = nil
local bugReportSyncRemote: RemoteEvent? = nil
local bugDataStore: DataStore? = nil
local dataStoreChecked = false
local initialized = false

local lastSubmitAt: { [Player]: number } = {}
local lastCreatorActionAt: { [Player]: number } = {}
local submitInFlight: { [Player]: boolean } = {}
local playerBreadcrumbs: { [Player]: { BugReportConfig.BreadcrumbEntry } } = {}
local serverLogBuffer: { BugReportConfig.LogEntry } = {}
local studioMemoryBuffer: { any } = {}
local reportSeq = 0

local DENOM_SHORT_ORDER: { { key: string, tag: string, value: number } } = {
	{ key = "1000", tag = "1k", value = 1000 },
	{ key = "2000", tag = "2k", value = 2000 },
	{ key = "5000", tag = "5k", value = 5000 },
	{ key = "10000", tag = "10k", value = 10000 },
	{ key = "20000", tag = "20k", value = 20000 },
	{ key = "50000", tag = "50k", value = 50000 },
	{ key = "100000", tag = "100k", value = 100000 },
}

local UPGRADE_SHORT_NAMES: { { key: string, tag: string } } = {
	{ key = "pc_level", tag = "PC" },
	{ key = "printer_level", tag = "Prn" },
	{ key = "drawer_level", tag = "Laci" },
	{ key = "counter_unlock", tag = "Meja" },
	{ key = "qris_unlock", tag = "QRIS" },
	{ key = "hire_kasir", tag = "Kasir" },
	{ key = "ac_level", tag = "AC" },
	{ key = "seating_level", tag = "Kursi" },
	{ key = "sign_level", tag = "Plang" },
	{ key = "plot_expand", tag = "Ruko" },
	{ key = "router_backup", tag = "Router" },
	{ key = "stabilizer_listrik", tag = "Stab" },
}

local PPOB_ACTION_LABELS: { [string]: string } = {
	power_on = "Nyalakan PC",
	power_off = "Matikan PC",
	open_app = "Buka Aplikasi PPOB",
	captcha_refresh = "Refresh Captcha",
	captcha_submit = "Submit Captcha",
	inquiry = "Inquiry IDPEL",
	pay = "Bayar PPOB",
	printer_power = "Toggle Printer",
	print_recap = "Cetak Rekap",
	print_phone_receipt = "Cetak Struk HP",
	set_admin_fee = "Atur Biaya Admin",
	kolektif_pay = "Bayar Kolektif",
	clarify_idpel = "Tanya Ulang IDPEL",
}

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function isFiniteNumber(v: any): boolean
	return typeof(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function isCreatorAuthorized(player: Player): boolean
	return BugReportConfig.isCreatorUser(player.UserId, game.CreatorId, RunService:IsStudio())
end

local function recordBreadcrumbInternal(player: Player, label: string, outcome: string?)
	if not isRealPlayer(player) then
		return
	end
	local buf = playerBreadcrumbs[player] or {}
	playerBreadcrumbs[player] = BugReportConfig.pushBreadcrumb(buf, label, os.clock(), outcome)
end

local function annotateBreadcrumbFromToast(player: Player, level: string, text: string)
	if not isRealPlayer(player) then
		return
	end
	if level ~= "warn" and level ~= "error" then
		return
	end
	local buf = playerBreadcrumbs[player] or {}
	local prefix = if level == "error" then "Rejected: " else "Warn: "
	local clean = BugReportConfig.sanitizeLine(text, 54)
	if not clean then
		return
	end
	playerBreadcrumbs[player] = BugReportConfig.annotateLatestBreadcrumb(buf, prefix .. clean, os.clock(), 2.5)
end

local function describeRemoteAction(remoteName: string, arg1: any, arg2: any): string?
	local C2S = RemotesContract.ClientToServer
	if remoteName == C2S.RequestPPOBAction then
		local act = if typeof(arg1) == "table" and typeof(arg1.action) == "string" then arg1.action else ""
		return PPOB_ACTION_LABELS[act] or (if act ~= "" then ("PC: " .. act) else "Aksi PC PPOB")
	elseif remoteName == C2S.RequestStartTransaction then
		return "Mulai Transaksi"
	elseif remoteName == C2S.RequestVerifyIdpel then
		return "Input IDPEL"
	elseif remoteName == C2S.RequestSelectPayment then
		local method = if typeof(arg2) == "string" then arg2 elseif typeof(arg1) == "string" then arg1 else ""
		return if method ~= "" then ("Pilih Bayar (" .. method .. ")") else "Pilih Bayar"
	elseif remoteName == C2S.RequestConfirmChange then
		return "Serah Kembalian"
	elseif remoteName == C2S.RequestAskExactCash then
		return "Minta Uang Pas"
	elseif remoteName == C2S.RequestPrintReceipt then
		return "Request Print"
	elseif remoteName == C2S.RequestHandoverReceipt then
		return "Serah Struk"
	elseif remoteName == C2S.RequestFixMachine then
		local kind = if typeof(arg1) == "string" then arg1 else "Mesin"
		return "Perbaiki " .. kind
	elseif remoteName == C2S.RequestExchangeCash then
		return "Tukar Receh"
	elseif remoteName == C2S.RequestBuyUpgrade then
		local upg = if typeof(arg1) == "string" then arg1 else ""
		return if upg ~= "" then ("Beli Upgrade " .. upg) else "Beli Upgrade"
	elseif remoteName == C2S.RequestCollectTray then
		return "Ambil Nampan Kas"
	elseif remoteName == C2S.RequestToggleLoketOpen then
		return "Tutup/Buka Loket"
	elseif remoteName == C2S.RequestDepositAction then
		local act = if typeof(arg1) == "table" and typeof(arg1.action) == "string" then arg1.action else "deposit"
		return "Deposit: " .. act
	elseif remoteName == C2S.RequestNightAction then
		local act = if typeof(arg1) == "table" and typeof(arg1.action) == "string" then arg1.action else "malam"
		return "Malam: " .. act
	elseif remoteName == C2S.RequestPhoneAction then
		local act = if typeof(arg1) == "table" and typeof(arg1.action) == "string" then arg1.action else "hp"
		return "HP WargaChat: " .. act
	elseif remoteName == C2S.RequestSeatAction then
		local act = if typeof(arg1) == "string" then arg1 else "kursi"
		return "Kursi: " .. act
	elseif remoteName == C2S.RequestInvite then
		return "Ajak Warga ke Loket"
	elseif remoteName == C2S.RequestStoryAction then
		local act = if typeof(arg1) == "string" then arg1 else "cerita"
		return "Cerita: " .. act
	end
	return nil
end

local function attachPassiveBreadcrumbObservers(folder: Folder)
	local C2S = RemotesContract.ClientToServer
	local watched: { string } = {
		C2S.RequestPPOBAction,
		C2S.RequestStartTransaction,
		C2S.RequestVerifyIdpel,
		C2S.RequestSelectPayment,
		C2S.RequestConfirmChange,
		C2S.RequestAskExactCash,
		C2S.RequestPrintReceipt,
		C2S.RequestHandoverReceipt,
		C2S.RequestFixMachine,
		C2S.RequestExchangeCash,
		C2S.RequestBuyUpgrade,
		C2S.RequestCollectTray,
		C2S.RequestToggleLoketOpen,
		C2S.RequestDepositAction,
		C2S.RequestNightAction,
		C2S.RequestPhoneAction,
		C2S.RequestSeatAction,
		C2S.RequestInvite,
		C2S.RequestStoryAction,
	}

	for _, rName in ipairs(watched) do
		local remote = folder:FindFirstChild(rName)
		if remote and remote:IsA("RemoteEvent") then
			remote.OnServerEvent:Connect(function(player: Player, arg1: any, arg2: any)
				local label = describeRemoteAction(rName, arg1, arg2)
				if label then
					recordBreadcrumbInternal(player, label, nil)
				end
			end)
		end
	end
end

local function ensureDataStore(): DataStore?
	if dataStoreChecked then
		return bugDataStore
	end
	dataStoreChecked = true
	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(BugReportConfig.DataStoreName)
	end)
	if ok and storeOrErr then
		bugDataStore = storeOrErr :: DataStore
	else
		bugDataStore = nil
		if RunService:IsStudio() then
			print("[BUGREPORT] DataStore Studio fallback aktif (memori lokal).")
		else
			warn("[BUGREPORT] Gagal inisialisasi DataStore: " .. tostring(storeOrErr))
		end
	end
	return bugDataStore
end

local function sendSync(player: Player, payload: { [string]: any })
	local remote = bugReportSyncRemote
	if remote and player.Parent then
		remote:FireClient(player, payload)
	end
end

local function generateReportId(): string
	reportSeq += 1
	local okGuid, guid = pcall(function()
		return HttpService:GenerateGUID(false)
	end)
	local suffix = if okGuid and typeof(guid) == "string"
		then string.sub(string.gsub(guid, "-", ""), 1, 6)
		else tostring(reportSeq)
	return string.format("BR-%d-%s", os.time(), string.upper(suffix))
end

local function summarizeDrawerStock(drawerStock: any): (number, number, string)
	local totalValue = 0
	local totalNotes = 0
	local parts: { string } = {}
	if typeof(drawerStock) == "table" then
		for _, info in ipairs(DENOM_SHORT_ORDER) do
			local raw = drawerStock[info.key] or drawerStock[info.value]
			local rawNum = tonumber(raw)
			local cnt = if isFiniteNumber(rawNum) then math.max(0, math.floor(rawNum :: number)) else 0
			totalValue += info.value * cnt
			totalNotes += cnt
			table.insert(parts, string.format("%s:%d", info.tag, cnt))
		end
	end
	local detail = if #parts > 0 then table.concat(parts, " ") else "kosong"
	return totalValue, totalNotes, detail
end

local function summarizeUpgrades(upgrades: any): string
	if typeof(upgrades) ~= "table" then
		return "Awal (Lv0)"
	end
	local parts: { string } = {}
	for _, info in ipairs(UPGRADE_SHORT_NAMES) do
		local rawLv = tonumber(upgrades[info.key])
		local lv = if isFiniteNumber(rawLv) then math.floor(rawLv :: number) else 0
		if lv > 0 then
			table.insert(parts, string.format("%s:%d", info.tag, lv))
		end
	end
	return if #parts > 0 then table.concat(parts, " ") else "Awal (Lv0)"
end

local function buildAuthoritativeSnapshot(
	player: Player,
	device: string,
	clientLogs: { string }
): { [string]: any }
	local now = os.clock()
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	local data = EconomyService.getPlayerData(player)
	local diag = TransactionService.getDiagnosticSnapshot(player)

	local cash = if data and isFiniteNumber(data.cash) then math.floor(data.cash) else 0
	local rawDeposit = EconomyService.getDepositBalance(player)
	local deposit = if isFiniteNumber(rawDeposit) then math.floor(rawDeposit) else 0
	local reputation = if data and isFiniteNumber(data.reputation) then math.floor(data.reputation) else 0
	local drawerTotal, drawerNotes, drawerDetail = summarizeDrawerStock(if data then data.drawerStock else nil)
	local upgradesSummary = summarizeUpgrades(if data then data.upgrades else nil)
	local restMode = if plotIndex then PlotService.isRestMode(plotIndex) else false
	local rollingClosed = if plotIndex then NightSecurityService.isRollingDoorClosed(plotIndex) else false
	local tiredLevel = NightSecurityService.getTiredLevel(player)

	local npcInfo = if plotIndex
		then CustomerService.getPlotQueueBreakdown(plotIndex)
		else {
			queueCount = 0,
			activeCount = 0,
			countersSummary = "Tanpa Plot",
			statesSummary = "Kosong",
		}

	local disruptions = diag.activeDisruptions
	local disruptionText = if #disruptions > 0 then table.concat(disruptions, ", ") else "Normal"
	local pcStatusStr = diag.pcState .. (if diag.pcBusy then "/BUSY" else "/IDLE")
	local prnStatusStr = (if diag.printerPowerOn then "ON" else "OFF") .. (if diag.printerBusy then "/BUSY" else "/IDLE")

	local breadcrumbs = BugReportConfig.extractRecentBreadcrumbs(playerBreadcrumbs[player] or {}, now)
	local serverLogs = BugReportConfig.extractRecentLogs(serverLogBuffer, now)

	-- Posisi pemain & jam in-game untuk reproduksi bug cerita/kamera
	local posLabel = "-"
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		local p = hrp.Position
		if isFiniteNumber(p.X) and isFiniteNumber(p.Y) and isFiniteNumber(p.Z) then
			posLabel = string.format("%.1f, %.1f, %.1f", p.X, p.Y, p.Z)
		end
	end
	local rawClock = if isFiniteNumber(Lighting.ClockTime) then Lighting.ClockTime else 0
	local clockH = math.floor(rawClock) % 24
	local clockM = math.floor((rawClock - math.floor(rawClock)) * 60 + 0.0001) % 60
	local clockLabel = string.format("%02d:%02d WIB", clockH, clockM)

	local storySnap: { [string]: any } = { chapter = 1, activeMissionId = "", activeStepIndex = 0, objectiveText = "-" }
	local storyMod = script.Parent:FindFirstChild("StoryService")
	if storyMod and storyMod:IsA("ModuleScript") then
		local okSt, sSvc = pcall(require, storyMod)
		if okSt and typeof(sSvc) == "table" and typeof(sSvc.getDebugSnapshot) == "function" then
			local okSnap, resSnap = pcall(sSvc.getDebugSnapshot, player)
			if okSnap and typeof(resSnap) == "table" then
				storySnap = resSnap
			end
		end
	end

	return {
		device = device,
		placeVersion = game.PlaceVersion,
		plotIndex = plotIndex or 0,
		restMode = restMode,
		rollingDoorClosed = rollingClosed,
		tiredLevel = tiredLevel,
		cash = cash,
		deposit = deposit,
		drawerTotal = drawerTotal,
		drawerNotes = drawerNotes,
		drawerDetail = drawerDetail,
		upgrades = upgradesSummary,
		reputation = reputation,
		pcState = pcStatusStr,
		pcBusy = diag.pcBusy,
		printerState = prnStatusStr,
		printerPowerOn = diag.printerPowerOn,
		printerBusy = diag.printerBusy,
		disruptions = disruptionText,
		activeInquiryProduct = diag.activeInquiryProduct,
		queueCount = npcInfo.queueCount,
		activeCustomers = npcInfo.activeCount,
		countersSummary = npcInfo.countersSummary,
		npcStatesSummary = npcInfo.statesSummary,
		playerPos = posLabel,
		clockTime = math.floor(rawClock * 100) / 100,
		clockLabel = clockLabel,
		story = storySnap,
		breadcrumbs = breadcrumbs,
		clientLogs = clientLogs,
		serverLogs = serverLogs,
	}
end

local function filterPlayerText(player: Player, cleanText: string): (boolean, string?)
	local okFilter, filteredOrErr = pcall(function()
		local res = TextService:FilterStringAsync(cleanText, player.UserId, Enum.TextFilterContext.PublicChat)
		return res:GetNonChatStringForBroadcastAsync()
	end)
	if okFilter and typeof(filteredOrErr) == "string" and #filteredOrErr > 0 then
		return true, filteredOrErr
	end

	if RunService:IsStudio() then
		return true, cleanText
	end

	warn("[BUGREPORT] TextService filter gagal di server live: " .. tostring(filteredOrErr))
	return false, nil
end

local function saveReportToRingBuffer(entry: { [string]: any }): (boolean, string, string?)
	local store = ensureDataStore()
	if store then
		local okUpdate, resOrErr = pcall(function()
			return store:UpdateAsync(BugReportConfig.DataStoreKey, function(existing: any)
				return BugReportConfig.appendToRingBuffer(existing, entry, BugReportConfig.MaxReports)
			end)
		end)
		if okUpdate then
			return true, "datastore", nil
		end
		if RunService:IsStudio() then
			studioMemoryBuffer = BugReportConfig.appendToRingBuffer(studioMemoryBuffer, entry, BugReportConfig.MaxReports)
			return true, "studio_memory", nil
		end
		return false, "datastore_error", tostring(resOrErr)
	end

	if RunService:IsStudio() then
		studioMemoryBuffer = BugReportConfig.appendToRingBuffer(studioMemoryBuffer, entry, BugReportConfig.MaxReports)
		return true, "studio_memory", nil
	end
	return false, "datastore_unavailable", "DataStore tidak tersedia"
end

local function loadReportsFromStore(): (boolean, { any }, string, string?)
	local store = ensureDataStore()
	if store then
		local okGet, rawOrErr = pcall(function()
			return store:GetAsync(BugReportConfig.DataStoreKey)
		end)
		if okGet then
			local list = if typeof(rawOrErr) == "table" then rawOrErr else {}
			return true, list, "datastore", nil
		end
		if RunService:IsStudio() then
			return true, table.clone(studioMemoryBuffer), "studio_memory", nil
		end
		return false, {}, "datastore_error", tostring(rawOrErr)
	end

	if RunService:IsStudio() then
		return true, table.clone(studioMemoryBuffer), "studio_memory", nil
	end
	return false, {}, "datastore_unavailable", "DataStore tidak tersedia"
end

local function deleteReportFromStore(reportId: string): (boolean, boolean, { any }, string, string?)
	local store = ensureDataStore()
	if store then
		local removedFlag = false
		local okUpdate, updatedOrErr = pcall(function()
			return store:UpdateAsync(BugReportConfig.DataStoreKey, function(existing: any)
				local nextList, didRemove = BugReportConfig.removeFromRingBuffer(existing, reportId)
				removedFlag = didRemove
				return nextList
			end)
		end)
		if okUpdate then
			local list = if typeof(updatedOrErr) == "table" then updatedOrErr else {}
			return true, removedFlag, list, "datastore", nil
		end
		if RunService:IsStudio() then
			local nextList, didRemove = BugReportConfig.removeFromRingBuffer(studioMemoryBuffer, reportId)
			studioMemoryBuffer = nextList
			return true, didRemove, table.clone(studioMemoryBuffer), "studio_memory", nil
		end
		return false, false, {}, "datastore_error", tostring(updatedOrErr)
	end

	if RunService:IsStudio() then
		local nextList, didRemove = BugReportConfig.removeFromRingBuffer(studioMemoryBuffer, reportId)
		studioMemoryBuffer = nextList
		return true, didRemove, table.clone(studioMemoryBuffer), "studio_memory", nil
	end
	return false, false, {}, "datastore_unavailable", "DataStore tidak tersedia"
end

local function logReportToServerOutput(entry: { [string]: any }, storageMode: string)
	local snap = entry.snapshot or {}
	local crumbs = if typeof(snap.breadcrumbs) == "table" then snap.breadcrumbs else {}
	local cLogs = if typeof(snap.clientLogs) == "table" then snap.clientLogs else {}
	local sLogs = if typeof(snap.serverLogs) == "table" then snap.serverLogs else {}
	local st = if typeof(snap.story) == "table" then snap.story else {}
	print(
		string.format(
			"[BUG_REPORT][%s][%s] %s (@%s #%d) | Cat=%s | Dev=%s v%d | Jam=%s Pos=(%s) | Story=Bab%s %s#%s(%s/%s npc=%s done=%s) | Plot=%d(%s) | Kas=%s Laci=%s[%s] Dep=%s | Upg=[%s] | PC=%s Prn=%s Gangguan=%s Inq=%s | NPC=%d/%d (%s | %s) | Msg=%q | Crumb(%d)=%s | ClientLog(%d)=%s | ServerLog(%d)=%s",
			tostring(entry.id),
			storageMode,
			tostring(entry.reporterDisplayName),
			tostring(entry.reporterName),
			tonumber(entry.reporterUserId) or 0,
			tostring(entry.category),
			tostring(snap.device or "?"),
			tonumber(snap.placeVersion) or 0,
			tostring(snap.clockLabel or "-"),
			tostring(snap.playerPos or "-"),
			tostring(st.chapter or "?"),
			tostring(if st.activeMissionId and st.activeMissionId ~= "" then st.activeMissionId else "none"),
			tostring(st.activeStepIndex or 0),
			tostring(st.stepProgress or 0),
			tostring(st.targetCount or 0),
			tostring(st.targetNpcId or "-"),
			tostring(st.completedCount or 0),
			tonumber(snap.plotIndex) or 0,
			if snap.restMode then "TUTUP" else "BUKA",
			FormatUtil.formatRupiah(tonumber(snap.cash) or 0),
			FormatUtil.formatRupiah(tonumber(snap.drawerTotal) or 0),
			tostring(snap.drawerDetail or "-"),
			FormatUtil.formatRupiah(tonumber(snap.deposit) or 0),
			tostring(snap.upgrades or "-"),
			tostring(snap.pcState or "?"),
			tostring(snap.printerState or "?"),
			tostring(snap.disruptions or "Normal"),
			tostring(snap.activeInquiryProduct or "-"),
			tonumber(snap.queueCount) or 0,
			tonumber(snap.activeCustomers) or 0,
			tostring(snap.countersSummary or "-"),
			tostring(snap.npcStatesSummary or "-"),
			tostring(entry.message or ""),
			#crumbs,
			if #crumbs > 0 then table.concat(crumbs, " > ") else "-",
			#cLogs,
			if #cLogs > 0 then table.concat(cLogs, " || ") else "-",
			#sLogs,
			if #sLogs > 0 then table.concat(sLogs, " || ") else "-"
		)
	)
end

local function handleSubmit(player: Player, payload: { [string]: any })
	local now = os.clock()
	local prevAt = lastSubmitAt[player]
	if prevAt and (now - prevAt) < BugReportConfig.CooldownSec then
		local waitSec = math.max(1, math.ceil(BugReportConfig.CooldownSec - (now - prevAt)))
		sendSync(player, {
			action = "submit_result",
			ok = false,
			cooldownRemaining = waitSec,
			message = string.format("Tunggu %d detik lagi sebelum kirim laporan baru.", waitSec),
		})
		return
	end

	if submitInFlight[player] then
		sendSync(player, {
			action = "submit_result",
			ok = false,
			message = "Laporan sebelumnya sedang dikirim, tunggu sebentar.",
		})
		return
	end

	local valid, errMsg, validated = BugReportConfig.validateSubmitPayload(payload)
	if not valid or not validated then
		sendSync(player, {
			action = "submit_result",
			ok = false,
			message = errMsg or "Format laporan tidak valid.",
		})
		return
	end

	submitInFlight[player] = true
	local okFilter, filteredMsg = filterPlayerText(player, validated.message)
	if not okFilter or not filteredMsg then
		submitInFlight[player] = nil
		sendSync(player, {
			action = "submit_result",
			ok = false,
			message = "Filter teks sedang sibuk. Coba kirim sebentar lagi.",
		})
		return
	end

	if not player.Parent then
		submitInFlight[player] = nil
		return
	end

	local snapshot = buildAuthoritativeSnapshot(player, validated.device, validated.clientLogs)
	local reportId = generateReportId()
	local entry = {
		id = reportId,
		createdAt = os.time(),
		reporterUserId = player.UserId,
		reporterName = player.Name,
		reporterDisplayName = player.DisplayName,
		category = validated.category,
		message = filteredMsg,
		snapshot = snapshot,
	}

	local savedOk, storageMode, saveErr = saveReportToRingBuffer(entry)
	logReportToServerOutput(entry, storageMode)

	submitInFlight[player] = nil
	lastSubmitAt[player] = os.clock()

	if savedOk then
		sendSync(player, {
			action = "submit_result",
			ok = true,
			reportId = reportId,
			cooldownRemaining = BugReportConfig.CooldownSec,
			storageMode = storageMode,
			message = "Makasih! Laporanmu sudah masuk ke catatan pengembang.",
		})
		EconomyService.sendToast(player, "info", "Laporan terkirim. Makasih bantuannya!")
	else
		warn("[BUGREPORT] UpdateAsync gagal menyimpan laporan ke DataStore: " .. tostring(saveErr or storageMode))
		sendSync(player, {
			action = "submit_result",
			ok = true,
			reportId = reportId,
			cooldownRemaining = BugReportConfig.CooldownSec,
			storageMode = "server_log_only",
			message = "Laporan tercatat di log server (penyimpanan awan sedang sibuk).",
		})
	end
end

local function handleCreatorList(player: Player)
	if not isCreatorAuthorized(player) then
		warn("[BUGREPORT] Akses Inbox ditolak untuk non-creator")
		sendSync(player, {
			action = "inbox_list",
			ok = false,
			message = "Akses ditolak.",
		})
		return
	end

	local now = os.clock()
	local prev = lastCreatorActionAt[player]
	if prev and (now - prev) < BugReportConfig.CreatorActionCooldownSec then
		return
	end
	lastCreatorActionAt[player] = now

	local ok, reports, storageMode, err = loadReportsFromStore()
	if not ok then
		warn("[BUGREPORT] Gagal memuat daftar laporan dari DataStore: " .. tostring(err))
	end
	sendSync(player, {
		action = "inbox_list",
		ok = ok,
		reports = reports,
		storageMode = storageMode,
		maxReports = BugReportConfig.MaxReports,
		message = if ok then nil else ("Gagal memuat laporan: " .. tostring(err)),
	})
end

local function handleCreatorDelete(player: Player, payload: { [string]: any })
	if not isCreatorAuthorized(player) then
		warn("[BUGREPORT] Akses Hapus Inbox ditolak untuk non-creator")
		sendSync(player, {
			action = "delete_result",
			ok = false,
			message = "Akses ditolak.",
		})
		return
	end

	local reportId = payload.reportId
	if typeof(reportId) ~= "string" or #reportId < 3 or #reportId > 64 then
		sendSync(player, {
			action = "delete_result",
			ok = false,
			message = "ID laporan tidak valid.",
		})
		return
	end

	local now = os.clock()
	local prev = lastCreatorActionAt[player]
	if prev and (now - prev) < 0.5 then
		return
	end
	lastCreatorActionAt[player] = now

	local ok, removed, reports, storageMode, err = deleteReportFromStore(reportId)
	if not ok then
		warn("[BUGREPORT] Gagal menghapus laporan di DataStore: " .. tostring(err))
	elseif removed then
		print(string.format("[BUG_REPORT][DELETE] Creator %s menghapus laporan %s (%s)", player.Name, reportId, storageMode))
	end
	sendSync(player, {
		action = "delete_result",
		ok = ok,
		removed = removed,
		reportId = reportId,
		reports = reports,
		storageMode = storageMode,
		maxReports = BugReportConfig.MaxReports,
		message = if not ok
			then ("Gagal menghapus laporan: " .. tostring(err))
			elseif removed then "Laporan dihapus."
			else "Laporan sudah tidak ada di daftar.",
	})
end

local function handleRemoteEvent(player: Player, payload: any)
	if not isRealPlayer(player) then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end
	local action = payload.action
	if typeof(action) ~= "string" then
		return
	end

	if action == "submit" then
		handleSubmit(player, payload)
	elseif action == "list" then
		handleCreatorList(player)
	elseif action == "delete" then
		handleCreatorDelete(player, payload)
	end
end

-- API opsional agar service lain bisa mencatat breadcrumb tambahan bila perlu.
function BugReportService.recordBreadcrumb(player: Player, label: string, outcome: string?)
	recordBreadcrumbInternal(player, label, outcome)
end

function BugReportService.init(folder: Folder)
	if initialized then
		return
	end
	initialized = true
	remotesFolder = folder

	-- Dual Log sisi Server: tangkap maks 5 error/warning unik dalam 5 menit terakhir
	LogService.MessageOut:Connect(function(message: string, messageType: Enum.MessageType)
		if messageType == Enum.MessageType.MessageError then
			serverLogBuffer = BugReportConfig.pushLogEntry(serverLogBuffer, "ERR", message, os.clock())
		elseif messageType == Enum.MessageType.MessageWarning then
			if not string.find(message, "[BUGREPORT]", 1, true) and not string.find(message, "[BugReportService]", 1, true) then
				serverLogBuffer = BugReportConfig.pushLogEntry(serverLogBuffer, "WRN", message, os.clock())
			end
		end
	end)

	-- Pasang observer pasif breadcrumb & toast penolakan (read-only, tanpa mengubah logika gameplay!)
	attachPassiveBreadcrumbObservers(folder)
	EconomyService.onToastSent(annotateBreadcrumbFromToast)

	local sync = folder:FindFirstChild(RemotesContract.ServerToClient.BugReportSync)
	if sync and sync:IsA("RemoteEvent") then
		bugReportSyncRemote = sync
	end

	local req = folder:FindFirstChild(RemotesContract.ClientToServer.RequestBugReportAction)
	if req and req:IsA("RemoteEvent") then
		req.OnServerEvent:Connect(handleRemoteEvent)
	end
end

function BugReportService.cleanupPlayer(player: Player)
	lastSubmitAt[player] = nil
	lastCreatorActionAt[player] = nil
	submitInFlight[player] = nil
	playerBreadcrumbs[player] = nil
end

function BugReportService.dispatchForTest(player: Player, resetCooldown: boolean?, ...: any): (boolean, any)
	if resetCooldown then
		lastSubmitAt[player] = nil
		lastCreatorActionAt[player] = nil
		submitInFlight[player] = nil
	end
	local args = table.pack(...)
	local ok, err = pcall(function()
		handleRemoteEvent(player, args[1])
	end)
	return ok, err
end

return BugReportService
