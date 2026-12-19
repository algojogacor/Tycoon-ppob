--!strict
-- PanduanDuniaController.luau
-- Tutorial learning-by-doing diegetik lewat ucapan singkat warga di dunia (Bu Sari, pelanggan meja, Pak Darto, Bu Tini):
-- 1. Mengajari tepat 1 langkah pada 1 waktu hanya saat situasi itu pertama kali dihadapi pemain.
-- 2. Mendengarkan langsung `PPOBStateSync` (`counters[cIdx].pcState`, `printerPowerOn`, `activeInquiry`, `depositBalance`)
--    agar transisi `pc_power -> BOOTING (tahan tenang) -> app_login -> read_media -> inquiry_check -> cash_change -> printer_power`
--    berjalan 100% akurat mengikuti status perangkat fisik di meja kasir.
-- 3. Langsung lenyap begitu `LearnMasteredJson` / `learningState.mastered` menandai langkah tersebut sudah dikuasai.
-- 4. Mengingatkan halus satu kali saja apabila pemain baru diam bingung > 12 detik pada langkah yang belum dikuasai.
-- 5. Nol layar tutorial panjang, nol istilah developer, nol pemblokiran klik (`Active = false`).

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local NightConfig = require(ReplicatedStorage.Shared.Config.NightConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local ClientState = require(script.Parent.ClientState)
local BukuManualUI = require(script.Parent.UI.BukuManualUI)
local HUDController = require(script.Parent.UI.HUDController)
local StoryUI = require(script.Parent.UI.StoryUI)
local Theme = require(script.Parent.UI.Theme)

local PanduanDuniaController = {}

local C = Theme.Colors
local F = Theme.Fonts
local player = Players.LocalPlayer

local INITIAL_SHOW_SEC = 7.5
local IDLE_REMIND_AFTER_SEC = 12.5
local REMIND_SHOW_SEC = 6.5

type CachedCounterTerm = {
	pcState: string,
	printerPowerOn: boolean,
	hasActiveInquiry: boolean,
}

type CandidateCue = {
	key: string,
	speaker: string,
	line: string,
	idleReminder: string,
}

local started = false
local cueGui: ScreenGui? = nil
local pillFrame: Frame? = nil
local speakerBadge: TextLabel? = nil
local cueBodyLbl: TextLabel? = nil

local cachedCounters: { [string]: CachedCounterTerm } = {}
local cachedDepositBalance: number? = nil

local activeKey: string? = nil
local keyEnteredAt = 0
local initialHideAt = 0
local remindShownForKey: { [string]: boolean } = {}
local remindHideAt = 0

local function readMasteredMap(): { [string]: boolean }
	local out: { [string]: boolean } = {}

	local rawAttr = player:GetAttribute("LearnMasteredJson")
	if typeof(rawAttr) == "string" and rawAttr ~= "" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(rawAttr)
		end)
		if ok and typeof(decoded) == "table" then
			for k, v in pairs(decoded) do
				if typeof(k) == "string" and v == true then
					out[k] = true
				end
			end
		end
	end

	local stAny: any = ClientState.getState()
	if typeof(stAny) == "table" and typeof(stAny.learningState) == "table" then
		local m = stAny.learningState.mastered
		if typeof(m) == "table" then
			for k, v in pairs(m) do
				if typeof(k) == "string" and v == true then
					out[k] = true
				end
			end
		end
	end

	-- Pemain lama yang sudah pernah menuntaskan banyak pelanggan tidak diganggu ulang dengan arahan dasar meja
	local served = if typeof(stAny) == "table" then (tonumber(stAny.totalCustomersServed) or 0) else 0
	if served >= 2 then
		out.pc_power = true
		out.app_login = true
		out.read_media = true
		out.inquiry_check = true
		out.cash_change = true
		out.printer_power = true
	end

	return out
end

local function layoutPill()
	if not cueGui or not pillFrame or not cueBodyLbl then
		return
	end
	local sz = cueGui.AbsoluteSize
	if sz.X <= 0 or sz.Y <= 0 then
		local cam = Workspace.CurrentCamera
		sz = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end
	local compact = sz.X < 940 or sz.Y < 500
	local pillH = if compact then 50 else 56
	local leftSafe = if compact then 118 else 124
	local topRightSafe = 204 -- DeskSwitchBtn (106) + BerdiriBtn (76) + padding
	local availTop = sz.X - leftSafe - topRightSafe

	local posY = if compact then 6 else 12
	local maxW: number
	local rightSafe: number
	if compact and availTop < 260 then
		posY = 54
		rightSafe = 12
		maxW = math.clamp(sz.X - leftSafe - rightSafe, 220, 430)
	else
		rightSafe = topRightSafe
		local targetMax = if compact then 430 else 540
		maxW = math.clamp(sz.X - leftSafe - rightSafe, 240, targetMax)
	end

	local halfW = maxW * 0.5
	local minCx = leftSafe + halfW
	local maxCx = math.max(minCx, sz.X - rightSafe - halfW)
	local cx = math.clamp(sz.X * 0.5, minCx, maxCx)

	pillFrame.AnchorPoint = Vector2.new(0.5, 0)
	pillFrame.Position = UDim2.new(0, math.round(cx), 0, posY)
	pillFrame.Size = UDim2.fromOffset(maxW, pillH)
	cueBodyLbl.TextSize = if compact then 14 else 15
end

local function ensureGui()
	if cueGui and pillFrame then
		return
	end
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local sg = Instance.new("ScreenGui")
	sg.Name = "PPOB_PanduanDuniaGui"
	sg.ResetOnSpawn = false
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	-- Di atas CashierView (42), di bawah BukuManualUI (58)
	sg.DisplayOrder = 52
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Parent = pg
	cueGui = sg
	sg:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutPill)

	local pill = Instance.new("Frame")
	pill.Name = "PanduanUcapanWarga"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 8)
	pill.Size = UDim2.fromOffset(520, 52)
	pill.BackgroundColor3 = C.ReceiptPaper
	pill.BackgroundTransparency = 0.04
	pill.BorderSizePixel = 0
	pill.ClipsDescendants = true
	pill.Active = false
	pill.Visible = false
	pill.Parent = sg
	Theme.addCorner(pill, 11)
	Theme.addStroke(pill, C.PrimaryDark, 1.8)
	Theme.shadow(pill, 3, 7, 0.35)
	pillFrame = pill

	local spk = Instance.new("TextLabel")
	spk.Name = "Speaker"
	spk.BackgroundTransparency = 1
	spk.Position = UDim2.fromOffset(12, 4)
	spk.Size = UDim2.new(1, -24, 0, 16)
	spk.Font = F.Heading
	spk.TextSize = 13
	spk.TextColor3 = C.Primary
	spk.TextXAlignment = Enum.TextXAlignment.Left
	spk.AutoLocalize = false
	spk.RichText = false
	spk.Text = ""
	spk.Parent = pill
	speakerBadge = spk

	local body = Instance.new("TextLabel")
	body.Name = "UcapanText"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(12, 20)
	body.Size = UDim2.new(1, -24, 1, -24)
	body.Font = F.SemiBold
	body.TextSize = 14
	body.TextColor3 = C.TextMain
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextWrapped = true
	body.TextTruncate = Enum.TextTruncate.AtEnd
	body.AutoLocalize = false
	body.RichText = false
	body.Text = ""
	body.Parent = pill
	cueBodyLbl = body
	layoutPill()
end

local function hideCue()
	if pillFrame then
		pillFrame.Visible = false
	end
end

local function showCueText(speaker: string, text: string)
	ensureGui()
	layoutPill()
	if speakerBadge then
		speakerBadge.Text = speaker
	end
	if cueBodyLbl then
		cueBodyLbl.Text = text
	end
	if pillFrame then
		pillFrame.Visible = true
	end
end

local function resolveActiveCounterCustomer(): (any?, number)
	for cIdx = 1, 3 do
		local cust = ClientState.getMyCounterCustomer(cIdx)
		if cust then
			return cust, cIdx
		end
	end
	return nil, 1
end

local function readPcStateOnCounter(cIdx: number): (string, boolean, boolean)
	local entry = cachedCounters[tostring(cIdx)]
	if entry then
		return entry.pcState, entry.printerPowerOn, entry.hasActiveInquiry
	end
	return "", false, false
end

local function evaluateCandidate(mastered: { [string]: boolean }): CandidateCue?
	-- Jangan tumpuk ucapan panduan saat adegan prolog, dialog cerita warga, atau buku catatan sedang dibuka
	if
		player:GetAttribute("StoryCinematicActive") == true
		or StoryUI.isCinematicVisible()
		or StoryUI.isDialogueOpen()
		or BukuManualUI.isOpen()
	then
		return nil
	end

	local inCashier = player:GetAttribute("KasirTahap") ~= nil
	local cust, cIdx = resolveActiveCounterCustomer()
	local custName = if cust and typeof(cust.displayName) == "string" and cust.displayName ~= ""
		then cust.displayName
		else "Bu Sari"
	local pcState, printerOn, hasActiveInquiry = readPcStateOnCounter(cIdx)

	-- 1. Sedang duduk di meja kasir melayani pelanggan
	if inCashier and cust then
		local cState = tostring(cust.state or "")
		local meta = (cust :: any).ppobMeta

		if cState == "WAITING_INPUT" then
			-- Tahan cue selama komputer sedang proses menyala (BOOTING) agar warga tidak menyuruh ketik di layar gelap
			if pcState == "BOOTING" then
				return nil
			end

			if not mastered.pc_power and (pcState == "OFF" or pcState == "") then
				return {
					key = "pc_power",
					speaker = string.upper(custName),
					line = "“Layar komputernya masih mati itu, Nak. Pencet tombol bulat di kanan-bawah bingkai monitor dulu ya.”",
					idleReminder = "“Tombol daya bulat ada di sudut kanan-bawah bingkai monitor. Kalau bingung, buka Buku Catatan Paman di kiri meja ya.”",
				}
			end

			if not mastered.app_login and (pcState == "DESKTOP" or pcState == "APP_LOGIN") then
				return {
					key = "app_login",
					speaker = string.upper(custName),
					line = "“Buka NusaBayar di layar, terus ketik huruf pengaman yang tertulis di kotaknya ya.”",
					idleReminder = "“Ketik huruf pengaman persis seperti gambar di layar komputer supaya aplikasinya terbuka.”",
				}
			end

			if pcState ~= "APP_MAIN" then
				return nil
			end

			if
				typeof(meta) == "table"
				and (meta.ambiguousIndex ~= nil or meta.mediaType == "lisan")
				and meta.clarified ~= true
				and not mastered.ambiguous_ask
			then
				return {
					key = "ambiguous_ask",
					speaker = string.upper(custName),
					line = "“Kalau tulisan angka atau ucapan saya barusan kurang jelas, tanya ke saya aja ya, Nak, jangan ditebak!”",
					idleReminder = "“Sentuh berkas di meja lalu tanya pelanggan supaya angkanya disebutkan jelas.”",
				}
			end

			if not mastered.read_media and not hasActiveInquiry then
				local isSpoken = typeof(meta) == "table" and meta.mediaType == "lisan"
				return {
					key = "read_media",
					speaker = string.upper(custName),
					line = if isSpoken
						then "“Masukkan nomor pelanggan yang barusan saya sebut ke komputer, lalu cek tagihannya ya.”"
						else "“Lihat nomor di berkas yang saya taruh di meja kiri itu, Nak, lalu ketik angkanya di layar komputer.”",
					idleReminder = "“Klik berkas pelanggan di meja kiri untuk membaca nomornya dari dekat, lalu ketik di NusaBayar.”",
				}
			end

			if not mastered.inquiry_check and (hasActiveInquiry or mastered.read_media) then
				return {
					key = "inquiry_check",
					speaker = string.upper(custName),
					line = "“Pastikan nama yang muncul di layar cocok sama nama saya dulu, baru tekan tombol Bayar ya.”",
					idleReminder = "“Ingat pesan Post-it Paman di bawah monitor: cocokkan nama pelanggan dulu baru tekan Bayar.”",
				}
			end
		elseif (cState == "CASH_HANDLING" or cState == "AWAITING_PAYMENT") and not mastered.cash_change then
			return {
				key = "cash_change",
				speaker = string.upper(custName),
				line = "“Ini uang tunainya ya, Nak. Hitung selisihnya lalu ambil pecahan kembalian yang pas dari laci.”",
				idleReminder = "“Ambil lembaran dari kotak laci tunai sampai pas dengan selisih uang pelanggan.”",
			}
		elseif (cState == "READY_TO_PRINT" or cState == "READY_HANDOVER") and not mastered.printer_power then
			return {
				key = "printer_power",
				speaker = string.upper(custName),
				line = if not printerOn
					then "“Nyalakan dulu saklar lampu hijau di printer kanan meja, baru cetak dan serahkan kertas struknya ya.”"
					else "“Tinggal cetak kertas struknya di printer kanan meja lalu serahkan ke tangan saya ya, Nak.”",
				idleReminder = "“Pastikan lampu saklar printer menyala hijau, cetak struknya, lalu serahkan ke pelanggan.”",
			}
		end
	end

	-- 2. Di luar kursi kasir (dan tidak sedang ada modal besar lain)
	local openingStep = tonumber(player:GetAttribute("OpeningStep")) or 0
	if not inCashier and openingStep == 0 and not HUDController.isAnyModalOpen() then
		local stAny: any = ClientState.getState()
		local depositBal = if cachedDepositBalance ~= nil
			then cachedDepositBalance
			elseif typeof(stAny) == "table" then tonumber(stAny.depositBalance)
			else nil
		if depositBal ~= nil and depositBal < 30000 and not mastered.low_deposit then
			return {
				key = "low_deposit",
				speaker = "PAK DARTO • TETANGGA",
				line = "“Saldo deposit komputer loketmu mulai tipis tuh, Nak. Mampir isi deposit ke Mbak Rani di Bank Kampung Harapan ya.”",
				idleReminder = "“Bawa uang kas ke Bank Kampung Harapan di dekat Alun-Alun buat mengisi ulang saldo deposit loket.”",
			}
		end

		if
			player:GetAttribute("HasPhoneWA") == true
			and (tonumber(player:GetAttribute("PhoneUnreadCount")) or 0) > 0
			and not mastered.phone_order
		then
			return {
				key = "phone_order",
				speaker = "BU TINI • WARUNG KOPI",
				line = "“HP meja loketmu bunyi ada titipan warga tuh! Buka WargaChat, proses di komputer, cetak struk, lalu kirim fotonya ya.”",
				idleReminder = "“Penjelasan cara memproses titipan WargaChat juga tertulis di lembar sisipan belakang Buku Catatan Paman.”",
			}
		end

		local clock = Lighting.ClockTime
		local sleepStartHour = NightConfig.Schedule.SleepWindowStartHour or 19.5
		local isLateNight = clock >= sleepStartHour or clock < 4.5
		if isLateNight and not mastered.night_door then
			return {
				key = "night_door",
				speaker = "PAK DARTO • RONDA MALAM",
				line = "“Sudah larut malam, Nak. Kalau mau tidur, balik papan ke Istirahat dan kunci rapat semua tirai besi rolling door ya.”",
				idleReminder = "“Saklar rolling door ada di dinding serambi. Pastikan ketiga sisi pintu besi tertutup sebelum tidur.”",
			}
		end
	end

	return nil
end

local function stepCueLoop()
	local now = os.clock()
	local mastered = readMasteredMap()
	local cand = evaluateCandidate(mastered)

	if not cand then
		activeKey = nil
		hideCue()
		return
	end

	if activeKey ~= cand.key then
		activeKey = cand.key
		keyEnteredAt = now
		initialHideAt = now + INITIAL_SHOW_SEC
		remindHideAt = 0
		showCueText(cand.speaker, cand.line)
		return
	end

	if now <= initialHideAt then
		showCueText(cand.speaker, cand.line)
	elseif not remindShownForKey[cand.key] and (now - keyEnteredAt) >= IDLE_REMIND_AFTER_SEC then
		remindShownForKey[cand.key] = true
		remindHideAt = now + REMIND_SHOW_SEC
		showCueText(cand.speaker, cand.idleReminder)
	elseif remindHideAt > 0 and now <= remindHideAt then
		showCueText(cand.speaker, cand.idleReminder)
	else
		hideCue()
	end
end

local function onPPOBStateSync(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.depositBalance) == "number" then
		cachedDepositBalance = payload.depositBalance
	end
	if typeof(payload.counters) == "table" then
		for k, rawTerm in pairs(payload.counters) do
			if typeof(rawTerm) == "table" then
				cachedCounters[tostring(k)] = {
					pcState = if typeof(rawTerm.pcState) == "string" then rawTerm.pcState else "OFF",
					printerPowerOn = rawTerm.printerPowerOn == true,
					hasActiveInquiry = typeof(rawTerm.activeInquiry) == "table",
				}
			end
		end
	elseif typeof(payload.pcPowerState) == "string" then
		cachedCounters["1"] = {
			pcState = payload.pcPowerState,
			printerPowerOn = payload.printerPowerOn == true,
			hasActiveInquiry = false,
		}
	end
	stepCueLoop()
end

function PanduanDuniaController.getDebugState(): { [string]: any }
	return {
		activeKey = activeKey or "",
		visible = pillFrame ~= nil and pillFrame.Visible,
		mastered = readMasteredMap(),
		counters = cachedCounters,
		depositBalance = cachedDepositBalance,
	}
end

function PanduanDuniaController.init(_mainGui: ScreenGui?)
	if started then
		return
	end
	started = true
	ensureGui()

	local remotes = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 10)
	if remotes then
		local syncName = (RemotesContract.ServerToClient :: any).PPOBStateSync or "PPOBStateSync"
		local syncRemote = remotes:FindFirstChild(syncName)
		if syncRemote and syncRemote:IsA("RemoteEvent") then
			syncRemote.OnClientEvent:Connect(onPPOBStateSync)
		end
	end

	player:GetAttributeChangedSignal("LearnMasteredJson"):Connect(stepCueLoop)
	player:GetAttributeChangedSignal("KasirTahap"):Connect(stepCueLoop)
	player:GetAttributeChangedSignal("OpeningStep"):Connect(stepCueLoop)
	player:GetAttributeChangedSignal("StoryCinematicActive"):Connect(stepCueLoop)

	-- Minta snapshot PPOBStateSync awal dari TransactionService
	task.defer(function()
		local ppobActionName = (RemotesContract.ClientToServer :: any).RequestPPOBAction or "RequestPPOBAction"
		ClientState.fireServer(ppobActionName, { action = "sync" })
	end)

	task.spawn(function()
		while player.Parent do
			task.wait(0.35)
			stepCueLoop()
		end
	end)
end

return PanduanDuniaController
