--!strict
-- PhoneOrderService.luau
-- Server-authoritative service untuk Item 9: HP Hadiah Event Kampung & Pesanan Jarak Jauh `WargaChat`.
-- Alur resmi:
--   1. Pemain memperoleh HP Operasional Loket (`hasPhoneWA = true`) lewat klaim manual HP Titipan Pak RT
--      setelah menyelesaikan misi Penutup Bab 1 `Restu Balai Warga RW 02` (`b1_m4_rapat_balai_rt`).
--   2. Pesanan warga masuk periodik ke kotak masuk `WargaChat` (maks 3 aktif, tanpa spam,
--      otomatis jeda saat loket istirahat / rolling door tertutup / masih OpeningStep > 0).
--   3. Pemain memilih order (`select_order`) atau langsung mengetik manual IDPEL-nya di NusaBayar PC.
--      `TransactionService` memanggil `findOrderForInquiry` -> `markOrderPaid` (setelah deposit terpotong)
--      -> `markOrderPrinted` (setelah struk fisik tercetak di printer ON).
--   4. Pemain memicu `send_receipt_photo` (dari PrinterLoket atau ruang chat WargaChat) ->
--      server memvalidasi `status == "PRINTED"` -> mengkreditkan transfer warga (`nominalPokok + loketAdmin`)
--      melalui satu pintu `EconomyService`/`TransactionService` (0 uang gaib, selisih bersih = loketAdmin - baseAdmin).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local IdpelFormat = require(ReplicatedStorage.Shared.IdpelFormat)
local PhoneOrderConfig = require(ReplicatedStorage.Shared.Config.PhoneOrderConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local AnalyticsService = require(script.Parent.AnalyticsService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local PlotService = require(script.Parent.PlotService)
local QuestService = require(script.Parent.QuestService)

local PhoneOrderService = {}

export type PhoneOrderStatus = "PENDING" | "SELECTED" | "PAID" | "PRINTED" | "COMPLETED" | "DISMISSED" | "EXPIRED"

export type PhoneOrderRecord = {
	orderId: string,
	senderId: string,
	senderName: string,
	senderRole: string,
	senderInitials: string,
	avatarColor: { number },
	productId: string,
	productLabel: string,
	category: string,
	idpel: string,
	nominalPokok: number,
	transferBank: string?,
	transferBankId: string?,
	transferBankCode: string?,
	transferCity: string?,
	transferNote: string?,
	customerName: string,
	requestText: string,
	replyText: string?,
	receiptRef: string?,
	baseAdmin: number?,
	loketAdmin: number?,
	totalCustomerPay: number?,
	status: PhoneOrderStatus,
	createdAt: number,
	expiresAt: number,
	completedAt: number?,
}

export type PayInfo = {
	nominalPokok: number,
	baseAdmin: number,
	loketAdmin: number,
	totalCustomerPay: number,
	receiptRef: string?,
}

type PayoutHandlerFn = (player: Player, order: PhoneOrderRecord) -> (boolean, string?)

type PlayerPhoneRuntime = {
	activeOrders: { PhoneOrderRecord },
	history: { PhoneOrderRecord },
	selectedOrderId: string?,
	nextSpawnAt: number,
	lastActionAt: number,
	lastClaimable: boolean,
	notifiedEligible: boolean,
}

local initialized = false
local remotesFolder: Folder? = nil
local runtimes: { [Player]: PlayerPhoneRuntime } = {}
local payoutHandler: PayoutHandlerFn? = nil
local rng = Random.new()
local orderSeq = 0

local function isSafeShortString(v: any, maxLen: number): boolean
	if typeof(v) ~= "string" then
		return false
	end
	if #v > maxLen then
		return false
	end
	local ok, len = pcall(utf8.len, v)
	return ok and len ~= nil
end

local function colorToArray(c: Color3): { number }
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end

local function hasPhoneOwned(player: Player): boolean
	local ecoAny: any = EconomyService
	if typeof(ecoAny.hasPhoneWA) == "function" then
		local ok, res = pcall(ecoAny.hasPhoneWA, player)
		if ok and typeof(res) == "boolean" then
			return res
		end
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false
	end
	return (data :: any).hasPhoneWA == true
end

local function setPhoneOwned(player: Player, owned: boolean)
	if owned then
		local ecoAny: any = EconomyService
		if typeof(ecoAny.unlockPhoneWA) == "function" then
			pcall(ecoAny.unlockPhoneWA, player)
		end
	end
	local data = EconomyService.getPlayerData(player)
	if data then
		(data :: any).hasPhoneWA = owned
	end
	player:SetAttribute("HasPhoneWA", owned)
end

local function getUnlockEligibility(player: Player): (boolean, boolean, number, number)
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false, false, 1, 0
	end
	local nightSt = EconomyService.getNightState(player)
	local nightsSlept = if typeof(nightSt) == "table" then (tonumber((nightSt :: any).totalNightsSlept) or 0) else 0
	local playerDay = math.max(1, math.floor(nightsSlept) + 1)
	local served = math.max(
		math.floor(tonumber(data.totalCustomersServed) or 0),
		math.floor(tonumber(data.tutorialsCompleted) or 0)
	)
	local storyDone = 0
	local sp = (data :: any).storyProgress
	local cm = if typeof(sp) == "table" and typeof(sp.completedMissions) == "table" then sp.completedMissions else nil
	if cm then
		for _, done in pairs(cm) do
			if done == true then
				storyDone += 1
			end
		end
	end
	local req = PhoneOrderConfig.UnlockRequirements
	local reqId = req.RequiredStoryMissionId
	local requiredMissionDone = if typeof(reqId) == "string" and reqId ~= "" then (cm ~= nil and cm[reqId] == true) else true
	local dayOk = (req.MinPlayerDay <= 0) or (playerDay >= req.MinPlayerDay)
	local servedOk = (req.MinServedCustomers <= 0) or (served >= req.MinServedCustomers)
	local storyCountOk = (req.MinStoryMissionsCompleted <= 0) or (storyDone >= req.MinStoryMissionsCompleted)
	local eventOk = (not req.RequireActiveEvent) or EventService.isPhoneRewardClaimable()
	return requiredMissionDone and dayOk and servedOk and storyCountOk and eventOk, requiredMissionDone, playerDay, storyDone
end

local function getRuntime(player: Player): PlayerPhoneRuntime
	local rt = runtimes[player]
	if not rt then
		rt = {
			activeOrders = {},
			history = {},
			selectedOrderId = nil,
			nextSpawnAt = os.clock() + PhoneOrderConfig.FIRST_ORDER_DELAY_SEC,
			lastActionAt = -100,
			lastClaimable = false,
			notifiedEligible = false,
		}
		runtimes[player] = rt
	end
	return rt
end

local function findActiveOrder(rt: PlayerPhoneRuntime, orderId: string?): (PhoneOrderRecord?, number?)
	if typeof(orderId) ~= "string" or orderId == "" then
		return nil, nil
	end
	for idx, ord in ipairs(rt.activeOrders) do
		if ord.orderId == orderId then
			return ord, idx
		end
	end
	return nil, nil
end

local function getSelectedOrPrimaryOrder(rt: PlayerPhoneRuntime): PhoneOrderRecord?
	if rt.selectedOrderId then
		local ord = findActiveOrder(rt, rt.selectedOrderId)
		if ord then
			return ord
		end
		rt.selectedOrderId = nil
	end
	for _, ord in ipairs(rt.activeOrders) do
		if ord.status == "PRINTED" or ord.status == "PAID" or ord.status == "SELECTED" then
			return ord
		end
	end
	return rt.activeOrders[1]
end

local function syncPlayerAttributes(player: Player, rt: PlayerPhoneRuntime)
	local owned = hasPhoneOwned(player)
	local eligible = (not owned) and (select(1, getUnlockEligibility(player)) == true)
	player:SetAttribute("HasPhoneWA", owned)
	player:SetAttribute("PhoneEventClaimable", eligible)
	local primary = getSelectedOrPrimaryOrder(rt)
	player:SetAttribute("PhoneActiveOrderId", if primary then primary.orderId else "")
	player:SetAttribute("PhoneActiveOrderStatus", if primary then primary.status else "")
	player:SetAttribute("PhoneUnreadCount", #rt.activeOrders)
end

local function serializeOrder(ord: PhoneOrderRecord, now: number): { [string]: any }
	local rem = if ord.status == "PENDING" or ord.status == "SELECTED"
		then math.max(0, math.ceil(ord.expiresAt - now))
		else 0
	return {
		orderId = ord.orderId,
		senderId = ord.senderId,
		senderName = ord.senderName,
		senderRole = ord.senderRole,
		senderInitials = ord.senderInitials,
		avatarColor = ord.avatarColor,
		productId = ord.productId,
		productLabel = ord.productLabel,
		category = ord.category,
		idpel = ord.idpel,
		nominalPokok = ord.nominalPokok,
		transferBank = ord.transferBank,
		transferBankCode = ord.transferBankCode,
		transferCity = ord.transferCity,
		transferNote = ord.transferNote,
		requestText = ord.requestText,
		replyText = ord.replyText,
		receiptRef = ord.receiptRef,
		baseAdmin = ord.baseAdmin,
		loketAdmin = ord.loketAdmin,
		totalCustomerPay = ord.totalCustomerPay,
		status = ord.status,
		remainingSec = rem,
	}
end

local function buildSyncPayload(player: Player, eventKind: string?, eventData: { [string]: any }?): { [string]: any }
	local rt = getRuntime(player)
	local now = os.clock()
	local owned = hasPhoneOwned(player)
	local eligible, requiredMissionDone, playerDay, storyDone = getUnlockEligibility(player)
	local req = PhoneOrderConfig.UnlockRequirements
	local ev = EventService.getActiveEvent()

	local activeList: { { [string]: any } } = {}
	for _, ord in ipairs(rt.activeOrders) do
		table.insert(activeList, serializeOrder(ord, now))
	end
	local histList: { { [string]: any } } = {}
	for _, ord in ipairs(rt.history) do
		table.insert(histList, serializeOrder(ord, now))
	end

	local payload: { [string]: any } = {
		hasPhoneWA = owned,
		eventClaimable = (not owned) and eligible,
		unlockProgress = {
			requiredMissionId = req.RequiredStoryMissionId,
			requiredMissionTitle = req.RequiredStoryMissionTitle,
			requiredMissionDone = requiredMissionDone,
			playerDay = playerDay,
			minDay = req.MinPlayerDay,
			storyDone = storyDone,
			minStory = req.MinStoryMissionsCompleted,
		},
		activeEventName = if ev then ev.displayName else "",
		selectedOrderId = rt.selectedOrderId or "",
		activeOrders = activeList,
		history = histList,
		unreadCount = #rt.activeOrders,
	}
	if eventKind then
		payload.event = {
			kind = eventKind,
			data = eventData,
		}
	end
	return payload
end

local function pushSync(player: Player, eventKind: string?, eventData: { [string]: any }?)
	if not player.Parent then
		return
	end
	local rt = getRuntime(player)
	syncPlayerAttributes(player, rt)
	if not remotesFolder then
		return
	end
	local remoteName = (RemotesContract.ServerToClient :: any).PhoneOrderSync or "PhoneOrderSync"
	local remote = remotesFolder:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireClient(player, buildSyncPayload(player, eventKind, eventData))
	end
end

local function archiveOrder(rt: PlayerPhoneRuntime, idx: number, ord: PhoneOrderRecord)
	table.remove(rt.activeOrders, idx)
	if rt.selectedOrderId == ord.orderId then
		rt.selectedOrderId = nil
	end
	table.insert(rt.history, 1, ord)
	while #rt.history > PhoneOrderConfig.MAX_HISTORY_MESSAGES do
		table.remove(rt.history)
	end
end

local function generateNumericId(prefix: string, totalLen: number): string
	local need = math.max(1, totalLen - #prefix)
	local buf = table.create(need)
	for i = 1, need do
		buf[i] = tostring(rng:NextInteger(0, 9))
	end
	return prefix .. table.concat(buf, "")
end

local function formatTemplate(tpl: string, vars: { [string]: string }): string
	local out = string.gsub(tpl, "{([%w_]+)}", function(key: string)
		return vars[key] or ""
	end)
	return out
end

local function pickProductForPlayer(player: Player): PhoneOrderConfig.PhoneProductTemplate
	local data = EconomyService.getPlayerData(player)
	local rep = if data then (tonumber(data.reputation) or 0) else 0
	local totalW = 0
	local eligible: { PhoneOrderConfig.PhoneProductTemplate } = {}
	for _, p in ipairs(PhoneOrderConfig.Products) do
		if rep >= p.minRep then
			table.insert(eligible, p)
			totalW += p.weight
		end
	end
	if #eligible == 0 then
		return PhoneOrderConfig.Products[1]
	end
	local roll = rng:NextNumber() * totalW
	local acc = 0
	for _, p in ipairs(eligible) do
		acc += p.weight
		if roll <= acc then
			return p
		end
	end
	return eligible[#eligible]
end

local function pickSender(rt: PlayerPhoneRuntime): PhoneOrderConfig.SenderSpec
	local busy: { [string]: boolean } = {}
	for _, ord in ipairs(rt.activeOrders) do
		busy[ord.senderId] = true
	end
	local pool: { PhoneOrderConfig.SenderSpec } = {}
	for _, s in ipairs(PhoneOrderConfig.Senders) do
		if not busy[s.id] then
			table.insert(pool, s)
		end
	end
	if #pool == 0 then
		pool = PhoneOrderConfig.Senders
	end
	return pool[rng:NextInteger(1, #pool)]
end

local function createOrderForPlayer(player: Player, forcedProductId: string?): PhoneOrderRecord?
	local rt = getRuntime(player)
	if #rt.activeOrders >= PhoneOrderConfig.MAX_INBOX_ORDERS then
		return nil
	end
	local prod: PhoneOrderConfig.PhoneProductTemplate? = if typeof(forcedProductId) == "string" and forcedProductId ~= ""
		then PhoneOrderConfig.getProduct(forcedProductId)
		else nil
	if not prod then
		prod = pickProductForPlayer(player)
	end
	local p = prod :: PhoneOrderConfig.PhoneProductTemplate
	local sender = pickSender(rt)
	local nominal = p.nominals[rng:NextInteger(1, #p.nominals)]
	local idpel = IdpelFormat.generatePersistentIdpel(sender.displayName, p.productId, 1)

	local bankName: string? = nil
	local bankCode: string? = nil
	local cityName: string? = nil
	local noteText: string? = nil
	if p.productId == "transfer_bank" then
		local bank = PhoneOrderConfig.FictionalBanks[rng:NextInteger(1, #PhoneOrderConfig.FictionalBanks)]
		bankName = bank.name
		bankCode = bank.code
		cityName = PhoneOrderConfig.FictionalCities[rng:NextInteger(1, #PhoneOrderConfig.FictionalCities)]
		noteText = PhoneOrderConfig.FictionalTransferNotes[rng:NextInteger(1, #PhoneOrderConfig.FictionalTransferNotes)]
	end

	local tpl = p.requestTemplates[rng:NextInteger(1, #p.requestTemplates)]
	local reqText = formatTemplate(tpl, {
		nominal = FormatUtil.formatRupiah(nominal),
		idpel = IdpelFormat.formatForDisplay(p.productId, idpel),
		bank = bankName or "",
		city = cityName or "",
		note = noteText or "",
	})

	orderSeq += 1
	local now = os.clock()
	local rec: PhoneOrderRecord = {
		orderId = string.format("wc_%d_%d", player.UserId, orderSeq),
		senderId = sender.id,
		senderName = sender.displayName,
		senderRole = sender.role,
		senderInitials = sender.initials,
		avatarColor = colorToArray(sender.avatarColor),
		productId = p.productId,
		productLabel = p.productLabel,
		category = p.category,
		idpel = idpel,
		nominalPokok = nominal,
		transferBank = bankName,
		transferBankId = bankCode,
		transferBankCode = bankCode,
		transferCity = cityName,
		transferNote = noteText,
		customerName = sender.displayName,
		requestText = reqText,
		replyText = nil,
		receiptRef = nil,
		baseAdmin = nil,
		loketAdmin = nil,
		totalCustomerPay = nil,
		status = "PENDING",
		createdAt = now,
		expiresAt = now + PhoneOrderConfig.ORDER_EXPIRE_SEC,
		completedAt = nil,
	}
	table.insert(rt.activeOrders, rec)
	return rec
end

local function savePlayerAsync(player: Player)
	task.spawn(function()
		if player.Parent then
			pcall(DataService.savePlayer, player, false)
		end
	end)
end

local function grantPhoneReward(player: Player, source: string): boolean
	if hasPhoneOwned(player) then
		return false
	end
	setPhoneOwned(player, true)
	local rt = getRuntime(player)
	rt.nextSpawnAt = os.clock() + PhoneOrderConfig.FIRST_ORDER_DELAY_SEC
	AnalyticsService.logCustom(player, "phone_wa_unlocked", 1, {
		source = source,
	})
	EconomyService.sendToast(player, "success", PhoneOrderConfig.EventUnlockBanner.toastClaimed)
	pushSync(player, "phone_unlocked", { source = source })
	savePlayerAsync(player)
	return true
end

local function handleClaimEventPhone(player: Player)
	if hasPhoneOwned(player) then
		pushSync(player, nil, nil)
		return
	end
	local eligible, requiredMissionDone = getUnlockEligibility(player)
	if not eligible then
		local req = PhoneOrderConfig.UnlockRequirements
		local msg = if not requiredMissionDone
			then string.format(
				"HP Titipan Pak RT terbuka setelah menyelesaikan misi '%s' bersama Pak RT.",
				req.RequiredStoryMissionTitle
			)
			else PhoneOrderConfig.EventUnlockBanner.toastNeedEvent
		EconomyService.sendToast(player, "warn", msg)
		pushSync(player, nil, nil)
		return
	end
	grantPhoneReward(player, "pak_rt_milestone")
end

local function handleSelectOrder(player: Player, orderId: string?)
	if not hasPhoneOwned(player) then
		return
	end
	local rt = getRuntime(player)
	local ord = findActiveOrder(rt, orderId)
	if not ord then
		return
	end
	if ord.status == "PENDING" then
		-- Kembalikan order lain yang sebelumnya SELECTED (belum dibayar) ke PENDING
		for _, other in ipairs(rt.activeOrders) do
			if other.orderId ~= ord.orderId and other.status == "SELECTED" then
				other.status = "PENDING"
			end
		end
		ord.status = "SELECTED"
	end
	rt.selectedOrderId = ord.orderId
	pushSync(player, "order_selected", {
		orderId = ord.orderId,
		senderName = ord.senderName,
		productLabel = ord.productLabel,
	})
end

local function handleDismissOrder(player: Player, orderId: string?)
	if not hasPhoneOwned(player) then
		return
	end
	local rt = getRuntime(player)
	local ord, idx = findActiveOrder(rt, orderId)
	if not ord or not idx then
		return
	end
	-- Jangan izinkan batal setelah deposit sudah terpotong (PAID/PRINTED) agar pemain tidak kehilangan uang
	if ord.status == "PAID" or ord.status == "PRINTED" then
		EconomyService.sendToast(player, "warn", "Transaksi sudah dibayar dari deposit! Cetak dan kirim foto struknya agar transfer warga masuk.")
		return
	end
	ord.status = "DISMISSED"
	ord.replyText = PhoneOrderConfig.DismissReplyTemplates[rng:NextInteger(1, #PhoneOrderConfig.DismissReplyTemplates)]
	ord.completedAt = os.clock()
	archiveOrder(rt, idx, ord)
	pushSync(player, "order_dismissed", { orderId = ord.orderId })
end

local function creditPhoneOrderToPlayer(player: Player, ord: PhoneOrderRecord): (boolean, string?)
	local totalPay = math.max(0, math.floor(ord.totalCustomerPay or ord.nominalPokok))
	local netAdmin = math.max(0, math.floor((ord.loketAdmin or 0) - (ord.baseAdmin or 0)))

	-- 1. Utamakan callback resmi dari TransactionService/ppob (memperbarui kas + dailyRecap + quest satu pintu)
	if payoutHandler then
		local ok, resOk, errMsg = pcall(payoutHandler, player, ord)
		if ok and resOk == true then
			return true, nil
		end
		if not ok then
			warn("[PhoneOrderService] payoutHandler error: " .. tostring(resOk))
		elseif errMsg then
			return false, errMsg
		end
	end

	-- 2. Helper resmi EconomyService.creditPhoneOrderTransfer(player, totalCustomerPay, commissionNet, productId)
	local ecoAny: any = EconomyService
	if typeof(ecoAny.creditPhoneOrderTransfer) == "function" then
		local ok, resOk, errMsg = pcall(ecoAny.creditPhoneOrderTransfer, player, totalPay, netAdmin, ord.productId)
		if ok and resOk ~= false then
			return true, nil
		end
		if not ok then
			warn("[PhoneOrderService] creditPhoneOrderTransfer error: " .. tostring(resOk))
		elseif typeof(errMsg) == "string" then
			return false, errMsg
		end
	end

	-- 3. Fallback aman: kreditkan kas tepat sejumlah transfer warga (reimbursement pokok + admin yang sudah dibayar via deposit)
	if typeof(ecoAny.addCash) == "function" then
		local ok = pcall(ecoAny.addCash, player, totalPay, "wargachat_transfer")
		if ok then
			return true, nil
		end
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false, "Data pemain tidak tersedia."
	end
	data.cash = math.max(0, math.floor((data.cash or 0) + totalPay))
	data.lifetimeCommission = math.max(0, math.floor((data.lifetimeCommission or 0) + netAdmin))
	if typeof(ecoAny.refreshLeaderstats) == "function" then
		pcall(ecoAny.refreshLeaderstats, player)
	end
	return true, nil
end

local function handleSendReceiptPhoto(player: Player, orderId: string?)
	if not hasPhoneOwned(player) then
		return
	end
	local rt = getRuntime(player)
	local targetId = if typeof(orderId) == "string" and orderId ~= "" then orderId else rt.selectedOrderId
	local ord, idx = findActiveOrder(rt, targetId)
	if not ord or not idx then
		-- Cari satu-satunya order PRINTED bila tombol printer mengirim tanpa orderId spesifik
		for i, candidate in ipairs(rt.activeOrders) do
			if candidate.status == "PRINTED" then
				ord = candidate
				idx = i
				break
			end
		end
	end
	if not ord or not idx then
		EconomyService.sendToast(player, "warn", "Belum ada struk pesanan WargaChat yang siap difoto.")
		return
	end
	if ord.status ~= "PRINTED" then
		if ord.status == "PAID" then
			EconomyService.sendToast(player, "warn", "Nyalakan saklar printer lalu cetak kertas struknya dulu sebelum difoto ke WargaChat!")
		else
			EconomyService.sendToast(player, "warn", "Lunasi dulu titipan warga ini di komputer NusaBayar sebelum mengirim foto struk.")
		end
		return
	end

	local credited, errMsg = creditPhoneOrderToPlayer(player, ord)
	if not credited then
		EconomyService.sendToast(player, "error", errMsg or "Gagal menerima transfer warga.")
		return
	end

	local totalPay = math.max(0, math.floor(ord.totalCustomerPay or ord.nominalPokok))
	local replyTpl = PhoneOrderConfig.PaidReplyTemplates[rng:NextInteger(1, #PhoneOrderConfig.PaidReplyTemplates)]
	ord.status = "COMPLETED"
	ord.replyText = formatTemplate(replyTpl, {
		total = FormatUtil.formatRupiah(totalPay),
	})
	ord.completedAt = os.clock()
	archiveOrder(rt, idx, ord)

	AnalyticsService.logCustom(player, "phone_order_completed", totalPay, {
		productId = ord.productId,
		netAdmin = math.max(0, (ord.loketAdmin or 0) - (ord.baseAdmin or 0)),
	})

	EconomyService.sendToast(
		player,
		"success",
		string.format("Foto struk terkirim ke %s! Transfer %s masuk ke kas loket.", ord.senderName, FormatUtil.formatRupiah(totalPay))
	)
	pushSync(player, "receipt_photo_sent", {
		orderId = ord.orderId,
		senderName = ord.senderName,
		totalCustomerPay = totalPay,
		replyText = ord.replyText,
	})
	savePlayerAsync(player)
end

local function handlePhoneRemote(player: Player, rawPayloadOrAction: any, rawArg: any)
	if not player or not player.Parent then
		return
	end
	local rt = getRuntime(player)
	local now = os.clock()
	if now - rt.lastActionAt < PhoneOrderConfig.ACTION_RATE_LIMIT_SEC then
		return
	end
	rt.lastActionAt = now

	local action: string = ""
	local orderId: string? = nil

	if typeof(rawPayloadOrAction) == "table" then
		local rawAct = (rawPayloadOrAction :: any).action
		local rawId = (rawPayloadOrAction :: any).orderId
		if not isSafeShortString(rawAct, 40) then
			return
		end
		action = rawAct :: string
		if rawId ~= nil then
			if not isSafeShortString(rawId, 64) then
				return
			end
			orderId = rawId :: string
		end
	elseif isSafeShortString(rawPayloadOrAction, 40) then
		action = rawPayloadOrAction :: string
		if rawArg ~= nil then
			if not isSafeShortString(rawArg, 64) then
				return
			end
			orderId = rawArg :: string
		end
	else
		return
	end

	if action == "request_sync" then
		pushSync(player, nil, nil)
	elseif action == "claim_event_phone" then
		handleClaimEventPhone(player)
	elseif action == "select_order" then
		handleSelectOrder(player, orderId)
	elseif action == "dismiss_order" then
		handleDismissOrder(player, orderId)
	elseif action == "send_receipt_photo" then
		handleSendReceiptPhoto(player, orderId)
	end
end

-- ============================================================================
-- API SERVER-TO-SERVER UNTUK `TransactionService` (`ppob`) & `init.server`
-- ============================================================================

function PhoneOrderService.setPayoutHandler(handler: PayoutHandlerFn?)
	payoutHandler = handler
end

-- Dipanggil `TransactionService` saat kasir klik OK / INQUIRY di PC NusaBayar.
-- Mencocokkan order yang dipilih ATAU order inbox mana saja yang idpel + productId-nya pas.
function PhoneOrderService.findOrderForInquiry(player: Player, productId: string, idpel: string): PhoneOrderRecord?
	if not player or not hasPhoneOwned(player) then
		return nil
	end
	if typeof(productId) ~= "string" or typeof(idpel) ~= "string" or idpel == "" then
		return nil
	end
	local cleanIdpel = string.gsub(idpel, "%s+", "")
	local rt = runtimes[player]
	if not rt then
		return nil
	end
	-- Cek selectedOrderId dulu agar prioritas sesuai pilihan pemain
	if rt.selectedOrderId then
		local sel = findActiveOrder(rt, rt.selectedOrderId)
		if sel and (sel.status == "PENDING" or sel.status == "SELECTED")
			and sel.productId == productId and sel.idpel == cleanIdpel then
			return sel
		end
	end
	for _, ord in ipairs(rt.activeOrders) do
		if (ord.status == "PENDING" or ord.status == "SELECTED")
			and ord.productId == productId and ord.idpel == cleanIdpel then
			return ord
		end
	end
	return nil
end

function PhoneOrderService.getSelectedOrder(player: Player): PhoneOrderRecord?
	local rt = runtimes[player]
	if not rt then
		return nil
	end
	return getSelectedOrPrimaryOrder(rt)
end

function PhoneOrderService.getPrintableOrder(player: Player): PhoneOrderRecord?
	local rt = runtimes[player]
	if not rt then
		return nil
	end
	if rt.selectedOrderId then
		local sel = findActiveOrder(rt, rt.selectedOrderId)
		if sel and (sel.status == "PAID" or sel.status == "PRINTED") then
			return sel
		end
	end
	for _, ord in ipairs(rt.activeOrders) do
		if ord.status == "PAID" or ord.status == "PRINTED" then
			return ord
		end
	end
	return nil
end

-- Dipanggil `TransactionService` HANYA setelah depositBalance berhasil dipotong untuk order WargaChat.
function PhoneOrderService.markOrderPaid(player: Player, orderId: string, payInfo: PayInfo): boolean
	if not player or typeof(orderId) ~= "string" or typeof(payInfo) ~= "table" then
		return false
	end
	local rt = runtimes[player]
	if not rt then
		return false
	end
	local ord = findActiveOrder(rt, orderId)
	if not ord or (ord.status ~= "PENDING" and ord.status ~= "SELECTED") then
		return false
	end
	ord.status = "PAID"
	ord.baseAdmin = math.max(0, math.floor(tonumber(payInfo.baseAdmin) or 0))
	ord.loketAdmin = math.max(0, math.floor(tonumber(payInfo.loketAdmin) or 0))
	ord.totalCustomerPay = math.max(ord.nominalPokok, math.floor(tonumber(payInfo.totalCustomerPay) or (ord.nominalPokok + (ord.loketAdmin or 0))))
	ord.receiptRef = if typeof(payInfo.receiptRef) == "string" and payInfo.receiptRef ~= ""
		then payInfo.receiptRef
		else string.format("NB-%06d", rng:NextInteger(100000, 999999))
	rt.selectedOrderId = ord.orderId
	pushSync(player, "order_paid", {
		orderId = ord.orderId,
		senderName = ord.senderName,
		receiptRef = ord.receiptRef,
	})
	return true
end

-- Dipanggil `TransactionService` setelah struk fisik dicetak di printer ON.
function PhoneOrderService.markOrderPrinted(player: Player, orderId: string): boolean
	if not player or typeof(orderId) ~= "string" then
		return false
	end
	local rt = runtimes[player]
	if not rt then
		return false
	end
	local ord = findActiveOrder(rt, orderId)
	if not ord or ord.status ~= "PAID" then
		return false
	end
	ord.status = "PRINTED"
	rt.selectedOrderId = ord.orderId
	pushSync(player, "order_printed", {
		orderId = ord.orderId,
		senderName = ord.senderName,
	})
	return true
end

function PhoneOrderService.initPlayer(player: Player)
	if not player or not player.Parent then
		return
	end
	local rt = getRuntime(player)
	syncPlayerAttributes(player, rt)
	task.defer(function()
		if player.Parent then
			pushSync(player, nil, nil)
		end
	end)
end

function PhoneOrderService.cleanupPlayer(player: Player)
	runtimes[player] = nil
end

function PhoneOrderService.dispatchForTest(player: Player, resetRateLimit: boolean?, ...: any): (boolean, string?)
	if not RunService:IsStudio() then
		return false, "studio only"
	end
	if resetRateLimit == true then
		local rt = runtimes[player]
		if rt then
			rt.lastActionAt = -100
		end
	end
	local packed = table.pack(...)
	local ok, err = pcall(function()
		handlePhoneRemote(player, packed[1], packed[2])
	end)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

local function installStudioBridge()
	if not RunService:IsStudio() then
		return
	end
	local old = ServerScriptService:FindFirstChild("_StudioPhoneServerBridge")
	if old then
		old:Destroy()
	end
	local bf = Instance.new("BindableFunction")
	bf.Name = "_StudioPhoneServerBridge"
	bf.OnInvoke = function(action: string, arg1: any, arg2: any): (any, any)
		local pl = Players:GetPlayers()[1]
		if not pl then
			return false, "tidak ada pemain"
		end
		if action == "getState" then
			return true, buildSyncPayload(pl, nil, nil)
		elseif action == "checkEligibility" then
			local okElig, reqDone, d, st = getUnlockEligibility(pl)
			return okElig, {
				requiredMissionDone = reqDone,
				requiredMissionId = PhoneOrderConfig.UnlockRequirements.RequiredStoryMissionId,
				playerDay = d,
				storyDone = st,
				hasPhoneWA = hasPhoneOwned(pl),
			}
		elseif action == "setTestProgress" and typeof(arg1) == "table" then
			local data = EconomyService.getPlayerData(pl)
			if not data then
				return false, "data belum siap"
			end
			if typeof(arg1.totalNightsSlept) == "number" then
				EconomyService.setNightState(pl, { totalNightsSlept = math.max(0, math.floor(arg1.totalNightsSlept)) })
			end
			if typeof(arg1.totalCustomersServed) == "number" then
				data.totalCustomersServed = math.max(0, math.floor(arg1.totalCustomersServed))
			end
			if typeof(arg1.tutorialsCompleted) == "number" then
				data.tutorialsCompleted = math.max(0, math.floor(arg1.tutorialsCompleted))
			end
			if typeof(arg1.storyDoneCount) == "number" then
				local sp = (data :: any).storyProgress
				if typeof(sp) ~= "table" then
					sp = { completedMissions = {} }
					(data :: any).storyProgress = sp
				end
				local cm: { [string]: boolean } = {}
				for i = 1, math.max(0, math.floor(arg1.storyDoneCount)) do
					cm["studio_test_m_" .. tostring(i)] = true
				end
				sp.completedMissions = cm
			end
			if typeof(arg1.completedMissionId) == "string" and arg1.completedMissionId ~= "" then
				local sp = (data :: any).storyProgress
				if typeof(sp) ~= "table" then
					sp = { completedMissions = {} }
					(data :: any).storyProgress = sp
				end
				if typeof(sp.completedMissions) ~= "table" then
					sp.completedMissions = {}
				end
				sp.completedMissions[arg1.completedMissionId] = true
			end
			if typeof(arg1.completeRequiredMission) == "boolean" then
				local reqId = PhoneOrderConfig.UnlockRequirements.RequiredStoryMissionId
				local sp = (data :: any).storyProgress
				if typeof(sp) ~= "table" then
					sp = { completedMissions = {} }
					(data :: any).storyProgress = sp
				end
				if typeof(sp.completedMissions) ~= "table" then
					sp.completedMissions = {}
				end
				if typeof(reqId) == "string" and reqId ~= "" then
					sp.completedMissions[reqId] = if arg1.completeRequiredMission then true else nil
				end
			end
			if typeof(arg1.hasPhoneWA) == "boolean" then
				setPhoneOwned(pl, arg1.hasPhoneWA)
			end
			local rt = getRuntime(pl)
			if arg1.resetFlags == true then
				rt.lastClaimable = false
				rt.notifiedEligible = false
			end
			syncPlayerAttributes(pl, rt)
			pushSync(pl, nil, nil)
			local okElig, reqDone, d, st = getUnlockEligibility(pl)
			return okElig, {
				requiredMissionDone = reqDone,
				requiredMissionId = PhoneOrderConfig.UnlockRequirements.RequiredStoryMissionId,
				playerDay = d,
				storyDone = st,
				hasPhoneWA = hasPhoneOwned(pl),
				eventClaimable = (not hasPhoneOwned(pl)) and okElig,
			}
		elseif action == "grantPhone" then
			return grantPhoneReward(pl, "studio_test"), buildSyncPayload(pl, nil, nil)
		elseif action == "spawnOrder" then
			if not hasPhoneOwned(pl) then
				setPhoneOwned(pl, true)
			end
			local rec = createOrderForPlayer(pl, if typeof(arg1) == "string" then arg1 else nil)
			if rec then
				pushSync(pl, "order_arrived", { orderId = rec.orderId, senderName = rec.senderName })
				return true, serializeOrder(rec, os.clock())
			end
			return false, "kotak masuk penuh"
		elseif action == "markPaid" and typeof(arg1) == "string" and typeof(arg2) == "table" then
			return PhoneOrderService.markOrderPaid(pl, arg1, arg2 :: any), buildSyncPayload(pl, nil, nil)
		elseif action == "markPrinted" and typeof(arg1) == "string" then
			return PhoneOrderService.markOrderPrinted(pl, arg1), buildSyncPayload(pl, nil, nil)
		elseif action == "triggerAction" then
			local rt = getRuntime(pl)
			rt.lastActionAt = -100
			handlePhoneRemote(pl, arg1, arg2)
			return true, buildSyncPayload(pl, nil, nil)
		end
		return false, "unknown action: " .. tostring(action)
	end
	bf.Parent = ServerScriptService
end

local function canReceiveOrdersNow(player: Player): boolean
	if not hasPhoneOwned(player) then
		return false
	end
	if (tonumber(player:GetAttribute("OpeningStep")) or 0) > 0 then
		return false
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		return false
	end
	if PlotService.isRestMode(plotIndex) then
		return false
	end
	local plotModel = PlotService.getPlotModel(plotIndex)
	if plotModel and plotModel:GetAttribute("RollingDoorClosed") == true then
		return false
	end
	return true
end

function PhoneOrderService.init(remotes: Folder)
	remotesFolder = remotes
	if initialized then
		return
	end
	initialized = true

	local remoteName = (RemotesContract.ClientToServer :: any).RequestPhoneAction or "RequestPhoneAction"
	local actionRemote = remotes:FindFirstChild(remoteName)
	if actionRemote and actionRemote:IsA("RemoteEvent") then
		actionRemote.OnServerEvent:Connect(handlePhoneRemote)
	end

	-- Beri tahu semua pemain online saat Event Kampung mulai/selesai agar tombol klaim HP Event langsung tampil
	EventService.onEventChanged(function(activeEv)
		for _, pl in ipairs(Players:GetPlayers()) do
			if pl.Parent then
				pushSync(pl, if activeEv then "event_started" else "event_ended", nil)
			end
		end
	end)

	-- Perbarui status kelayakan HP Titipan Pak RT tanpa auto-grant diam-diam
	local function refreshClaimableTransition(player: Player)
		if not player.Parent or hasPhoneOwned(player) then
			return
		end
		local rt = getRuntime(player)
		local eligible = select(1, getUnlockEligibility(player)) == true
		if eligible ~= rt.lastClaimable then
			rt.lastClaimable = eligible
			if eligible and not rt.notifiedEligible then
				rt.notifiedEligible = true
				EconomyService.sendToast(player, "info", PhoneOrderConfig.EventUnlockBanner.toastEligible)
			end
			pushSync(player, if eligible then "phone_eligible" else nil, nil)
		end
	end

	QuestService.onStoryHook(function(player: Player, eventName: string)
		if eventName == "transaction_completed" then
			refreshClaimableTransition(player)
		end
	end)

	-- Loop periodik 2 Hz: kelola kadaluwarsa ramah, transisi kelayakan HP Pak RT & antrean pesanan WargaChat baru
	task.spawn(function()
		while true do
			task.wait(2.0)
			local now = os.clock()
			for _, pl in ipairs(Players:GetPlayers()) do
				if not pl.Parent then
					continue
				end
				refreshClaimableTransition(pl)
				local rt = runtimes[pl]
				if not rt then
					continue
				end

				-- 1. Bersihkan order PENDING/SELECTED yang melewati batas waktu (PAID/PRINTED tidak pernah hangus!)
				local expiredAny = false
				for i = #rt.activeOrders, 1, -1 do
					local ord = rt.activeOrders[i]
					if (ord.status == "PENDING" or ord.status == "SELECTED") and now >= ord.expiresAt then
						ord.status = "EXPIRED"
						ord.replyText = PhoneOrderConfig.ExpireReplyTemplates[1]
						ord.completedAt = now
						archiveOrder(rt, i, ord)
						expiredAny = true
					end
				end
				if expiredAny then
					pushSync(pl, "order_expired", nil)
				end

				-- 2. Spawn order baru bila loket buka, punya HP, dan inbox < MAX_INBOX_ORDERS
				if canReceiveOrdersNow(pl) and #rt.activeOrders < PhoneOrderConfig.MAX_INBOX_ORDERS and now >= rt.nextSpawnAt then
					local rec = createOrderForPlayer(pl, nil)
					local interval = rng:NextNumber(PhoneOrderConfig.ORDER_INTERVAL_MIN_SEC, PhoneOrderConfig.ORDER_INTERVAL_MAX_SEC)
					rt.nextSpawnAt = now + interval
					if rec then
						pushSync(pl, "order_arrived", {
							orderId = rec.orderId,
							senderName = rec.senderName,
							productLabel = rec.productLabel,
						})
					end
				end
			end
		end
	end)

	installStudioBridge()
end

return PhoneOrderService
