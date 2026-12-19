--!strict
-- BugReportUI.luau
-- Antarmuka "Lapor Bug / Masukan" ramah HP + panel "Inbox Creator" (hanya tampil bagi game.CreatorId / Studio,
-- dan tetap divalidasi ketat di server pada setiap permintaan list/delete).
-- Dilengkapi:
-- 1. Tombol sudut non-intrusif di luar area Thumbstick, Jump, dan UI loket.
-- 2. Kolektor otomatis maks 5 error/warning unik Client dalam 5 menit terakhir via LogService.MessageOut.
-- 3. Panel Inbox Creator responsif (PC & HP) yang menampilkan pesan, state loket server,
--    jejak aksi (breadcrumb 5-8 aksi), log error/warning Client, dan log error/warning Server.

local GuiService = game:GetService("GuiService")
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BugReportConfig = require(ReplicatedStorage.Shared.Config.BugReportConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local AudioController = require(script.Parent.Parent.AudioController)
local HUDController = require(script.Parent.HUDController)
local Theme = require(script.Parent.Theme)

local BugReportUI = {}

local C = Theme.Colors
local F = Theme.Fonts
local player = Players.LocalPlayer

local screenGui: ScreenGui? = nil
local cornerDock: Frame? = nil
local laporBtn: TextButton? = nil
local inboxBtn: TextButton? = nil
local backdropBtn: ImageButton? = nil

-- Modal Lapor Pemain
local reportCard: Frame? = nil
local reportInput: TextBox? = nil
local charCountLbl: TextLabel? = nil
local statusLbl: TextLabel? = nil
local submitBtn: TextButton? = nil
local categoryButtons: { [string]: TextButton } = {}

-- Modal Inbox Creator
local inboxCard: Frame? = nil
local inboxTitleLbl: TextLabel? = nil
local inboxStorageLbl: TextLabel? = nil
local inboxStatusLbl: TextLabel? = nil
local inboxListScroll: ScrollingFrame? = nil
local filterButtons: { [string]: TextButton } = {}

local requestRemote: RemoteEvent? = nil
local initialized = false
local isCreatorClient = false
local activeModal: "none" | "report" | "inbox" = "none"
local selectedCategory: string = BugReportConfig.Categories[1]
local activeInboxFilter: string = "Semua"
local submitPending = false
local cooldownUntil = 0
local inboxLoading = false
local cachedReports: { any } = {}
local cachedStorageMode = "datastore"
local cachedMaxReports = BugReportConfig.MaxReports
local pendingDeleteConfirmId: string? = nil
local pendingDeleteConfirmAt = 0
local recoverStoryCallback: (() -> ())? = nil

local clientLogBuffer: { BugReportConfig.LogEntry } = {}

local function detectDeviceLabel(): string
	local touch = UserInputService.TouchEnabled
	local keyboard = UserInputService.KeyboardEnabled
	local gamepad = UserInputService.GamepadEnabled
	if touch and not keyboard then
		local gui = screenGui
		if gui and gui.AbsoluteSize.X >= 1000 and gui.AbsoluteSize.Y >= 680 then
			return "Tablet"
		end
		return "Mobile"
	elseif gamepad and not keyboard then
		return "Gamepad"
	elseif keyboard then
		return "PC"
	elseif touch then
		return "Mobile"
	end
	return "Lainnya"
end

local function formatTimestamp(unixSec: any): string
	local ts = tonumber(unixSec)
	if not ts or ts <= 0 then
		return "-"
	end
	local now = os.time()
	local diff = math.max(0, now - math.floor(ts))
	local rel: string
	if diff < 60 then
		rel = string.format("%ds lalu", diff)
	elseif diff < 3600 then
		rel = string.format("%dm lalu", math.floor(diff / 60))
	elseif diff < 86400 then
		rel = string.format("%d jam lalu", math.floor(diff / 3600))
	else
		rel = string.format("%d hari lalu", math.floor(diff / 86400))
	end
	local dt = os.date("*t", math.floor(ts))
	if typeof(dt) == "table" then
		return string.format("%02d/%02d %02d:%02d (%s)", dt.day, dt.month, dt.hour, dt.min, rel)
	end
	return rel
end

local function formatShortRp(n: any): string
	local val = tonumber(n) or 0
	if val >= 1000000 then
		return FormatUtil.formatShortRupiah(val)
	end
	return FormatUtil.formatRupiah(val)
end

local function setStatus(lbl: TextLabel?, text: string, tone: "muted" | "ok" | "warn" | "error")
	if not lbl then
		return
	end
	lbl.Text = text
	if tone == "ok" then
		lbl.TextColor3 = C.Primary
	elseif tone == "warn" then
		lbl.TextColor3 = C.Warn
	elseif tone == "error" then
		lbl.TextColor3 = C.Danger
	else
		lbl.TextColor3 = C.TextMuted
	end
end

local function makeTextLabel(
	parent: Instance,
	name: string,
	text: string,
	font: Enum.Font,
	size: number,
	color: Color3
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.Font = font
	lbl.TextSize = size
	lbl.TextColor3 = color
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.RichText = false
	lbl.AutoLocalize = false
	lbl.Parent = parent
	return lbl
end

local function refreshCategoryChips()
	for cat, btn in pairs(categoryButtons) do
		local selected = (cat == selectedCategory)
		btn.BackgroundColor3 = if selected then C.Primary else C.SurfaceWhite
		btn.TextColor3 = if selected then C.TextInverse else C.TextMain
		local st = btn:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = if selected then C.PrimaryDark else C.BorderStrong
			st.Thickness = if selected then 2 else 1.3
		end
	end
end

local function refreshSubmitButtonState()
	local btn = submitBtn
	if not btn then
		return
	end
	local now = os.clock()
	local rem = math.ceil(cooldownUntil - now)
	if submitPending then
		btn.Text = "Mengirim..."
		btn.BackgroundColor3 = C.SurfaceSubtle
		btn.TextColor3 = C.TextMuted
		btn.Active = false
	elseif rem > 0 then
		btn.Text = string.format("Tunggu %d dtk", rem)
		btn.BackgroundColor3 = C.SurfaceSubtle
		btn.TextColor3 = C.TextMuted
		btn.Active = false
	else
		btn.Text = "Kirim Laporan"
		btn.BackgroundColor3 = C.Primary
		btn.TextColor3 = C.TextInverse
		btn.Active = true
	end
end

local function updateCharCounter()
	local box = reportInput
	local lbl = charCountLbl
	if not box or not lbl then
		return
	end
	local raw = box.Text
	local charLen = BugReportConfig.utf8LenSafe(raw)
	if charLen > BugReportConfig.MaxMessageLength then
		local clipped = BugReportConfig.truncateUtf8(raw, BugReportConfig.MaxMessageLength)
		box.Text = clipped
		charLen = BugReportConfig.utf8LenSafe(clipped)
	end
	lbl.Text = string.format("%d / %d", charLen, BugReportConfig.MaxMessageLength)
	if charLen >= BugReportConfig.MaxMessageLength then
		lbl.TextColor3 = C.Danger
	elseif charLen >= BugReportConfig.MaxMessageLength - 25 then
		lbl.TextColor3 = C.Warn
	else
		lbl.TextColor3 = C.TextMuted
	end
end

local function isCompactDockScreen(): boolean
	local gui = screenGui
	if not gui then
		return false
	end
	local s = gui.AbsoluteSize
	if s.X <= 0 or s.Y <= 0 then
		return false
	end
	return s.X <= 760 or s.Y <= 420
end

local function isMainHudCenterModalOpen(): boolean
	local pg = player:FindFirstChild("PlayerGui")
	local mainHud = if pg then pg:FindFirstChild("PPOB_MainHUD") else nil
	local root = if mainHud then mainHud:FindFirstChild("HUDRoot") else nil
	if not root then
		return false
	end
	local shade = root:FindFirstChild("LatarMenu")
	if shade and shade:IsA("GuiObject") and shade.Visible then
		return true
	end
	local journalBackdrop = root:FindFirstChild("StoryJournalBackdrop")
	if journalBackdrop and journalBackdrop:IsA("GuiObject") and journalBackdrop.Visible then
		return true
	end
	for _, modalName in ipairs({
		"ShopModal",
		"ExchangeModal",
		"DepositBankModal",
		"LoketNameModal",
		"QuestModal",
		"RebirthModal",
		"Pengaturan",
		"StoryJournalModal",
		"BukuManualModal",
	}) do
		local m = root:FindFirstChild(modalName)
		if m and m:IsA("GuiObject") and m.Visible then
			return true
		end
	end
	return false
end

local function refreshCornerDockVisibility()
	local dock = cornerDock
	if not dock then
		return
	end
	local cinematic = player:GetAttribute("StoryCinematicActive") == true
	local inCashier = player:GetAttribute("KasirTahap") ~= nil
	local compactModal = isCompactDockScreen() and (isMainHudCenterModalOpen() or HUDController.isAnyModalOpen())
	dock.Visible = (not cinematic) and (not inCashier) and (not compactModal) and (activeModal == "none")
end

local function updateResponsiveLayout()
	local gui = screenGui
	local dock = cornerDock
	if not gui or not dock then
		return
	end
	local w = gui.AbsoluteSize.X
	local h = gui.AbsoluteSize.Y
	if w < 240 or h < 140 then
		return
	end

	local compact = (w < 970) or (h < 510) or UserInputService.TouchEnabled

	-- Penempatan sudut non-intrusif:
	-- Desktop: pojok kanan bawah (bebas dari Jam/Atur, Toko/Misi tengah, dan kasir).
	-- Mobile/Compact: tepi kanan antara WargaChatBtn (Y=110..154) dan tombol Jump Touch (Y~228..318).
	local btnH = if compact then 44 else 38
	local laporW = if compact then 66 else 92
	local inboxW = if compact then 66 else 84

	if laporBtn then
		laporBtn.Size = UDim2.fromOffset(laporW, btnH)
		laporBtn.Text = if compact then "Lapor" else "Lapor Bug"
		laporBtn.TextSize = 14
	end
	if inboxBtn then
		inboxBtn.Size = UDim2.fromOffset(inboxW, btnH)
		inboxBtn.TextSize = 14
	end

	local dockW = laporW + (if isCreatorClient and inboxBtn then inboxW + 6 else 0)
	dock.Size = UDim2.fromOffset(dockW, btnH)
	if compact then
		local minY = 114
		local pg = player:FindFirstChild("PlayerGui")
		local mainHud = if pg then pg:FindFirstChild("PPOB_MainHUD") else nil
		local hudRoot = if mainHud then mainHud:FindFirstChild("HUDRoot") else nil
		if w < 500 and hudRoot then
			local maxHudBottom = 0
			local papan = hudRoot:FindFirstChild("PapanLoket")
			local guiTopY = gui.AbsolutePosition.Y
			for _, targetName in ipairs({
				"ObjectivePill",
				"SeasonalEventText",
				"FixDisruptionBtn",
				"CollectTrayBtn",
				"WargaChatBtn",
				"StoryTrackerBtn",
			}) do
				local node = hudRoot:FindFirstChild(targetName)
					or (if papan then papan:FindFirstChild(targetName) else nil)
				if node and node:IsA("GuiObject") and node.Visible and node.AbsoluteSize.Y > 0 and node.AbsoluteSize.X > 0 then
					local botY = node.AbsolutePosition.Y + node.AbsoluteSize.Y - guiTopY
					if botY > maxHudBottom then
						maxHudBottom = botY
					end
				end
			end
			if maxHudBottom > 0 then
				minY = math.max(minY, math.ceil(maxHudBottom) + 8)
			end
			local safeY = math.clamp(minY, minY, math.max(minY, h - 170))
			dock.AnchorPoint = Vector2.new(1, 0)
			dock.Position = UDim2.new(1, -4, 0, safeY)
		else
			local wargaBtn = if hudRoot then hudRoot:FindFirstChild("WargaChatBtn") else nil
			if wargaBtn and wargaBtn:IsA("GuiObject") and wargaBtn.Visible and wargaBtn.AbsoluteSize.Y > 0 then
				local wTop = wargaBtn.AbsolutePosition.Y - gui.AbsolutePosition.Y
				local wBot = wTop + wargaBtn.AbsoluteSize.Y
				if wTop >= 90 then
					minY = math.max(minY, math.ceil(wBot) + 4)
				end
			end
			local safeY = math.clamp(158, minY, math.max(minY, h - 148))
			dock.AnchorPoint = Vector2.new(1, 0)
			dock.Position = UDim2.new(1, -4, 0, safeY)
		end
	else
		dock.AnchorPoint = Vector2.new(1, 1)
		dock.Position = UDim2.new(1, -14, 1, -14)
	end

	if reportCard then
		local cardW = math.clamp(w - 20, 300, if compact then 500 else 540)
		local maxReportH = if compact then 326 elseif h >= 620 then 536 else 472
		local cardH = math.clamp(h - 14, 260, maxReportH)
		reportCard.Size = UDim2.fromOffset(cardW, cardH)
	end

	if inboxCard then
		local cardW = math.clamp(w - 14, 304, if compact then 650 else 760)
		local cardH = math.clamp(h - 10, 268, if compact then 328 else 530)
		inboxCard.Size = UDim2.fromOffset(cardW, cardH)
	end
	refreshCornerDockVisibility()
end

local function refreshInboxFilterButtons()
	for filterName, btn in pairs(filterButtons) do
		local selected = (filterName == activeInboxFilter)
		btn.BackgroundColor3 = if selected then C.PrimaryDark else C.SurfaceWhite
		btn.TextColor3 = if selected then C.TextInverse else C.TextMain
		local st = btn:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = if selected then C.PrimaryDark else C.Border
		end
	end
end

local function sendRemote(payload: { [string]: any })
	local remote = requestRemote
	if not remote then
		local folder = ReplicatedStorage:FindFirstChild(RemotesContract.FolderName)
		local found = if folder then folder:FindFirstChild(RemotesContract.ClientToServer.RequestBugReportAction) else nil
		if found and found:IsA("RemoteEvent") then
			requestRemote = found
			remote = found
		end
	end
	if remote then
		remote:FireServer(payload)
	end
end

local function requestInboxList()
	if not isCreatorClient then
		return
	end
	inboxLoading = true
	setStatus(inboxStatusLbl, "Memuat laporan terbaru dari server...", "muted")
	sendRemote({ action = "list" })
end

local function addSectionBlock(
	parent: Instance,
	name: string,
	title: string,
	bodyText: string,
	bgColor: Color3,
	titleColor: Color3,
	bodyColor: Color3,
	bodyFont: Enum.Font,
	bodySize: number,
	order: number
)
	local box = Instance.new("Frame")
	box.Name = name
	box.Size = UDim2.new(1, 0, 0, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundColor3 = bgColor
	box.BorderSizePixel = 0
	box.LayoutOrder = order
	box.Parent = parent
	Theme.addCorner(box, 7)
	Theme.addPadding(box, 6, 6, 8, 8)

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = box

	local tLbl = makeTextLabel(box, "SectionTitle", title, F.Heading, 12, titleColor)
	tLbl.Size = UDim2.new(1, 0, 0, 16)
	tLbl.LayoutOrder = 1

	local bLbl = makeTextLabel(box, "SectionBody", bodyText, bodyFont, bodySize, bodyColor)
	bLbl.Size = UDim2.new(1, 0, 0, 0)
	bLbl.AutomaticSize = Enum.AutomaticSize.Y
	bLbl.TextWrapped = true
	bLbl.TextYAlignment = Enum.TextYAlignment.Top
	bLbl.LayoutOrder = 2
end

local function renderInboxCards()
	local scroll = inboxListScroll
	if not scroll then
		return
	end
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	local totalCount = #cachedReports
	if inboxTitleLbl then
		inboxTitleLbl.Text = string.format("Inbox (%d/%d)", totalCount, cachedMaxReports)
	end
	if inboxBtn then
		inboxBtn.Text = if totalCount > 0 then string.format("Inbox %d", totalCount) else "Inbox"
	end
	if inboxStorageLbl then
		if cachedStorageMode == "studio_memory" then
			inboxStorageLbl.Text = "Studio"
			inboxStorageLbl.BackgroundColor3 = C.WarnSoft
			inboxStorageLbl.TextColor3 = C.Warn
		else
			inboxStorageLbl.Text = "Cloud"
			inboxStorageLbl.BackgroundColor3 = C.PrimarySoft
			inboxStorageLbl.TextColor3 = C.PrimaryDark
		end
	end

	local visibleCount = 0
	for idx, rawItem in ipairs(cachedReports) do
		if typeof(rawItem) == "table" then
			local cat = tostring(rawItem.category or "Lainnya")
			if activeInboxFilter == "Semua" or cat == activeInboxFilter then
				visibleCount += 1
				local reportId = tostring(rawItem.id or ("item_" .. tostring(idx)))
				local dispName = tostring(rawItem.reporterDisplayName or rawItem.reporterName or "Pemain")
				local userName = tostring(rawItem.reporterName or "?")
				local userId = tonumber(rawItem.reporterUserId) or 0
				local msgText = tostring(rawItem.message or "")
				local snap = if typeof(rawItem.snapshot) == "table" then rawItem.snapshot else {}

				local card = Instance.new("Frame")
				card.Name = "ReportCard_" .. tostring(idx)
				card.Size = UDim2.new(1, 0, 0, 0)
				card.AutomaticSize = Enum.AutomaticSize.Y
				card.BackgroundColor3 = C.SurfaceWhite
				card.BorderSizePixel = 0
				card.LayoutOrder = idx
				card.Parent = scroll
				Theme.addCorner(card, 10)
				Theme.addStroke(card, C.Border, 1.3)
				Theme.addPadding(card, 8, 8, 10, 10)

				local cardLayout = Instance.new("UIListLayout")
				cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
				cardLayout.Padding = UDim.new(0, 6)
				cardLayout.Parent = card

				-- Baris atas: Kategori + Pelapor + Waktu + Tombol Hapus
				local topRow = Instance.new("Frame")
				topRow.Name = "TopRow"
				topRow.Size = UDim2.new(1, 0, 0, 46)
				topRow.BackgroundTransparency = 1
				topRow.LayoutOrder = 1
				topRow.Parent = card

				local catChip = makeTextLabel(topRow, "CategoryChip", cat, F.Heading, 12, C.TextInverse)
				catChip.BackgroundColor3 = if cat == "Saran/Ide" then C.Primary else C.Warn
				catChip.BackgroundTransparency = 0
				catChip.TextXAlignment = Enum.TextXAlignment.Center
				catChip.AutomaticSize = Enum.AutomaticSize.X
				catChip.Size = UDim2.fromOffset(0, 22)
				catChip.Position = UDim2.fromOffset(0, 0)
				Theme.addCorner(catChip, 6)
				Theme.addPadding(catChip, 0, 0, 8, 8)

				local metaLbl = makeTextLabel(
					topRow,
					"MetaLabel",
					string.format("%s (@%s, #%d) | %s", dispName, userName, userId, formatTimestamp(rawItem.createdAt)),
					F.Body,
					12,
					C.TextMuted
				)
				metaLbl.Size = UDim2.new(1, -86, 0, 18)
				metaLbl.Position = UDim2.fromOffset(0, 24)
				metaLbl.TextTruncate = Enum.TextTruncate.AtEnd

				local delBtn = Theme.createButton({
					Name = "DeleteBtn",
					Text = "Hapus",
					Size = UDim2.fromOffset(78, 44),
					Position = UDim2.new(1, 0, 0, 0),
					AnchorPoint = Vector2.new(1, 0),
					BgColor = C.DangerSoft,
					TextColor = C.Danger,
					Font = F.Heading,
					TextSize = 13,
					Radius = 7,
					Parent = topRow,
				})
				delBtn.AutoLocalize = false
				Theme.addStroke(delBtn, C.Danger, 1.2)
				delBtn.Activated:Connect(function()
					AudioController.play("sfx_ui_click")
					local now = os.clock()
					if pendingDeleteConfirmId == reportId and (now - pendingDeleteConfirmAt) <= 3.5 then
						pendingDeleteConfirmId = nil
						delBtn.Text = "..."
						delBtn.Active = false
						setStatus(inboxStatusLbl, "Menghapus laporan " .. reportId .. "...", "muted")
						sendRemote({ action = "delete", reportId = reportId })
					else
						pendingDeleteConfirmId = reportId
						pendingDeleteConfirmAt = now
						delBtn.Text = "Yakin?"
						delBtn.BackgroundColor3 = C.Danger
						delBtn.TextColor3 = C.TextInverse
						task.delay(3.5, function()
							if pendingDeleteConfirmId == reportId and delBtn.Parent then
								pendingDeleteConfirmId = nil
								delBtn.Text = "Hapus"
								delBtn.BackgroundColor3 = C.DangerSoft
								delBtn.TextColor3 = C.Danger
							end
						end)
					end
				end)

				-- Pesan laporan pemain
				local msgLbl = makeTextLabel(card, "MessageText", msgText, F.SemiBold, 15, C.TextMain)
				msgLbl.Size = UDim2.new(1, 0, 0, 0)
				msgLbl.AutomaticSize = Enum.AutomaticSize.Y
				msgLbl.TextWrapped = true
				msgLbl.TextYAlignment = Enum.TextYAlignment.Top
				msgLbl.LayoutOrder = 2

				-- 1. Server State Snapshot (Info Dasar + Uang/Receh + Upgrade + PC/Printer + Antrean NPC)
				local stateLines: { string } = {
					string.format(
						"Perangkat: %s | v%d | Plot #%d (%s) | Rolling: %s | Ngantuk: %d",
						tostring(snap.device or "?"),
						tonumber(snap.placeVersion) or 0,
						tonumber(snap.plotIndex) or 0,
						if snap.restMode then "TUTUP" else "BUKA",
						if snap.rollingDoorClosed then "Tutup" else "Buka",
						tonumber(snap.tiredLevel) or 0
					),
					string.format(
						"Kas: %s | Deposit: %s | Rep: %d | Receh: %s (%d lbr)",
						formatShortRp(snap.cash),
						formatShortRp(snap.deposit),
						tonumber(snap.reputation) or 0,
						formatShortRp(snap.drawerTotal),
						tonumber(snap.drawerNotes) or 0
					),
					"Stok Receh: " .. tostring(snap.drawerDetail or "-"),
					"Upgrade: " .. tostring(snap.upgrades or "-"),
					string.format(
						"PC: %s | Printer: %s | Gangguan: %s | Inquiry: %s",
						tostring(snap.pcState or "?"),
						tostring(snap.printerState or (if snap.printerPowerOn then "ON" else "OFF")),
						tostring(snap.disruptions or "Normal"),
						tostring(snap.activeInquiryProduct or "-")
					),
					string.format(
						"Antrean: %d (Aktif %d) | %s | State NPC: %s",
						tonumber(snap.queueCount) or 0,
						tonumber(snap.activeCustomers) or 0,
						tostring(snap.countersSummary or snap.counter1State or "Kosong"),
						tostring(snap.npcStatesSummary or "-")
					),
					string.format(
						"Jam: %s | Posisi: (%s)",
						tostring(snap.clockLabel or "-"),
						tostring(snap.playerPos or "-")
					),
				}
				if typeof(snap.story) == "table" then
					local st = snap.story
					table.insert(
						stateLines,
						string.format(
							"Cerita: Bab %s | Misi: %s | Langkah #%s (%s/%s) | NPC: %s | Selesai: %s | Prolog: %s",
							tostring(st.chapter or "?"),
							tostring(if st.activeMissionId and st.activeMissionId ~= "" then (tostring(st.activeMissionTitle or st.activeMissionId) .. " [" .. st.activeMissionId .. "]") else "Tidak ada"),
							tostring(st.activeStepIndex or 0),
							tostring(st.stepProgress or 0),
							tostring(st.targetCount or 0),
							tostring(st.targetNpcId or "-"),
							tostring(st.completedCount or 0),
							if st.prologueDone then "Ya" else "Belum"
						)
					)
				end
				addSectionBlock(
					card,
					"ServerSnapshotBox",
					"STATE LOKET (SERVER)",
					table.concat(stateLines, "\n"),
					C.SurfaceSubtle,
					C.PrimaryDark,
					C.TextMain,
					F.Regular,
					13,
					3
				)

				-- 2. Breadcrumb Jejak Aksi (5-8 aksi terakhir dalam 5 menit)
				local crumbs = if typeof(snap.breadcrumbs) == "table" then snap.breadcrumbs else {}
				local crumbBody = if #crumbs > 0
					then table.concat(crumbs, "\n")
					else "Belum ada aksi loket tercatat dalam 5 menit terakhir."
				addSectionBlock(
					card,
					"BreadcrumbsBox",
					string.format("JEJAK AKSI PEMAIN (%d aksi / 5 mnt)", #crumbs),
					crumbBody,
					C.PrimarySoft,
					C.PrimaryDark,
					C.TextMain,
					F.Mono,
					12,
					4
				)

				-- 3. Dual Log: Client + Server (masing-masing maks 5 error/warning unik dalam 5 menit)
				local cLogs = if typeof(snap.clientLogs) == "table"
					then snap.clientLogs
					elseif typeof(snap.clientErrors) == "table" then snap.clientErrors
					else {}
				local sLogs = if typeof(snap.serverLogs) == "table" then snap.serverLogs else {}

				if #cLogs > 0 then
					addSectionBlock(
						card,
						"ClientLogsBox",
						string.format("LOG CLIENT (%d entri / 5 mnt)", #cLogs),
						table.concat(cLogs, "\n"),
						C.DangerSoft,
						C.Danger,
						C.Danger,
						F.Mono,
						12,
						5
					)
				end

				if #sLogs > 0 then
					addSectionBlock(
						card,
						"ServerLogsBox",
						string.format("LOG SERVER (%d entri / 5 mnt)", #sLogs),
						table.concat(sLogs, "\n"),
						C.WarnSoft,
						C.Warn,
						C.TextMain,
						F.Mono,
						12,
						6
					)
				end

				if #cLogs == 0 and #sLogs == 0 then
					local cleanLogLbl = makeTextLabel(
						card,
						"NoErrorHint",
						"Log Error/Warning (5 mnt): Client bersih, Server bersih (kemungkinan silent bug / masukan).",
						F.Regular,
						12,
						C.TextMuted
					)
					cleanLogLbl.Size = UDim2.new(1, 0, 0, 0)
					cleanLogLbl.AutomaticSize = Enum.AutomaticSize.Y
					cleanLogLbl.TextWrapped = true
					cleanLogLbl.LayoutOrder = 5
				end
			end
		end
	end

	if visibleCount == 0 then
		local emptyLbl = makeTextLabel(
			scroll,
			"EmptyState",
			if inboxLoading
				then "Memuat laporan dari server..."
				elseif totalCount == 0 then "Belum ada laporan masuk. Tekan Refresh untuk mengecek ulang."
				else "Tidak ada laporan pada kategori " .. activeInboxFilter .. ".",
			F.Body,
			15,
			C.TextMuted
		)
		emptyLbl.Size = UDim2.new(1, 0, 0, 64)
		emptyLbl.TextXAlignment = Enum.TextXAlignment.Center
		emptyLbl.TextWrapped = true
	end
end

local function setActiveModal(mode: "none" | "report" | "inbox")
	activeModal = mode
	local open = (mode ~= "none")

	if open then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		HUDController.closeConflictingModals("bug_report")
	end

	if backdropBtn then
		backdropBtn.Visible = open
		backdropBtn.Modal = open
	end
	if reportCard then
		reportCard.Visible = (mode == "report")
	end
	if inboxCard then
		inboxCard.Visible = (mode == "inbox")
	end

	HUDController.setBugReportModalOpen(open)

	if mode == "report" then
		refreshCategoryChips()
		updateCharCounter()
		refreshSubmitButtonState()
	elseif mode == "inbox" then
		refreshInboxFilterButtons()
		renderInboxCards()
		requestInboxList()
	end

	if not open then
		GuiService.SelectedObject = nil
	end
	refreshCornerDockVisibility()
end

local function handleServerSync(payload: any)
	if typeof(payload) ~= "table" or typeof(payload.action) ~= "string" then
		return
	end
	local action = payload.action
	if action == "submit_result" then
		submitPending = false
		local cd = tonumber(payload.cooldownRemaining)
		if cd and cd > 0 then
			cooldownUntil = os.clock() + cd
		end
		if payload.ok == true then
			AudioController.play("quest_claim")
			if reportInput then
				reportInput.Text = ""
				updateCharCounter()
			end
			setStatus(statusLbl, tostring(payload.message or "Laporan terkirim!"), "ok")
			if isCreatorClient and activeModal == "inbox" then
				requestInboxList()
			end
		else
			setStatus(statusLbl, tostring(payload.message or "Gagal mengirim laporan."), "error")
		end
		refreshSubmitButtonState()
	elseif action == "inbox_list" then
		inboxLoading = false
		if payload.ok == true then
			cachedReports = if typeof(payload.reports) == "table" then payload.reports else {}
			cachedStorageMode = tostring(payload.storageMode or "datastore")
			cachedMaxReports = tonumber(payload.maxReports) or BugReportConfig.MaxReports
			setStatus(
				inboxStatusLbl,
				string.format("Diperbarui %s (%d laporan)", os.date("%H:%M:%S") :: string, #cachedReports),
				"muted"
			)
			renderInboxCards()
		else
			setStatus(inboxStatusLbl, tostring(payload.message or "Gagal memuat laporan."), "error")
		end
	elseif action == "delete_result" then
		if payload.ok == true then
			cachedReports = if typeof(payload.reports) == "table" then payload.reports else cachedReports
			cachedStorageMode = tostring(payload.storageMode or cachedStorageMode)
			setStatus(inboxStatusLbl, tostring(payload.message or "Laporan dihapus."), "ok")
			renderInboxCards()
		else
			setStatus(inboxStatusLbl, tostring(payload.message or "Gagal menghapus laporan."), "error")
		end
	end
end

local function submitReport()
	if submitPending then
		return
	end
	local now = os.clock()
	if cooldownUntil > now then
		local rem = math.max(1, math.ceil(cooldownUntil - now))
		setStatus(statusLbl, string.format("Tunggu %d detik lagi sebelum kirim laporan baru.", rem), "warn")
		refreshSubmitButtonState()
		return
	end

	local rawText = if reportInput then reportInput.Text else ""
	local recentLogs = BugReportConfig.extractRecentLogs(clientLogBuffer, now)
	local payload = {
		action = "submit",
		category = selectedCategory,
		message = rawText,
		device = detectDeviceLabel(),
		clientLogs = recentLogs,
	}

	local valid, errMsg = BugReportConfig.validateSubmitPayload(payload)
	if not valid then
		setStatus(statusLbl, errMsg or "Lengkapi laporan dulu.", "error")
		return
	end

	submitPending = true
	refreshSubmitButtonState()
	setStatus(statusLbl, "Mengirim laporan dan snapshot loket...", "muted")
	sendRemote(payload)
end

local function buildReportModal(parent: Instance)
	local card = Instance.new("Frame")
	card.Name = "ReportBugModal"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(540, 468)
	card.BackgroundColor3 = C.Surface
	card.BorderSizePixel = 0
	card.Visible = false
	card.ZIndex = 20
	card.Parent = parent
	Theme.addCorner(card, 14)
	Theme.addStroke(card, C.PrimaryDark, 2)
	Theme.shadow(card, 6, 8, 0.42)
	reportCard = card

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = C.PrimaryDark
	header.BorderSizePixel = 0
	header.ZIndex = 21
	header.Parent = card
	Theme.addCorner(header, 12)

	local headerTitle = makeTextLabel(header, "Title", "Lapor Bug & Masukan", F.Heading, 18, C.TextInverse)
	headerTitle.Size = UDim2.new(1, -60, 1, 0)
	headerTitle.Position = UDim2.fromOffset(14, 0)
	headerTitle.ZIndex = 22

	local closeBtn = Theme.createButton({
		Name = "CloseReportBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -4, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = C.Danger,
		TextColor = C.TextInverse,
		Font = F.Heading,
		TextSize = 18,
		Radius = 10,
		Parent = header,
	})
	closeBtn.ZIndex = 22
	closeBtn.AutoLocalize = false
	closeBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		BugReportUI.close()
	end)

	local body = Instance.new("ScrollingFrame")
	body.Name = "BodyScroll"
	body.Position = UDim2.fromOffset(0, 50)
	body.Size = UDim2.new(1, 0, 1, -50)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.CanvasSize = UDim2.fromOffset(0, 0)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollBarThickness = 5
	body.ScrollBarImageColor3 = C.Primary
	body.ZIndex = 21
	body.Parent = card
	Theme.addPadding(body, 6, 10, 14, 14)

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Padding = UDim.new(0, 6)
	bodyLayout.Parent = body

	local catLabel = makeTextLabel(body, "CatLabel", "Pilih Kategori", F.Heading, 14, C.TextMain)
	catLabel.Size = UDim2.new(1, 0, 0, 18)
	catLabel.LayoutOrder = 1

	local chipWrap = Instance.new("Frame")
	chipWrap.Name = "CategoryChips"
	chipWrap.Size = UDim2.new(1, 0, 0, 0)
	chipWrap.AutomaticSize = Enum.AutomaticSize.Y
	chipWrap.BackgroundTransparency = 1
	chipWrap.LayoutOrder = 2
	chipWrap.Parent = body

	local chipGrid = Instance.new("UIListLayout")
	chipGrid.FillDirection = Enum.FillDirection.Horizontal
	chipGrid.Wraps = true
	chipGrid.SortOrder = Enum.SortOrder.LayoutOrder
	chipGrid.Padding = UDim.new(0, 6)
	chipGrid.Parent = chipWrap

	for idx, cat in ipairs(BugReportConfig.Categories) do
		local chip = Instance.new("TextButton")
		chip.Name = "Cat_" .. tostring(idx)
		chip.Text = cat
		chip.Font = F.SemiBold
		chip.TextSize = 14
		chip.AutoLocalize = false
		chip.RichText = false
		chip.AutomaticSize = Enum.AutomaticSize.X
		chip.Size = UDim2.fromOffset(0, 44)
		chip.BackgroundColor3 = C.SurfaceWhite
		chip.TextColor3 = C.TextMain
		chip.BorderSizePixel = 0
		chip.LayoutOrder = idx
		chip.Parent = chipWrap
		Theme.addCorner(chip, 8)
		Theme.addStroke(chip, C.BorderStrong, 1.3)
		Theme.addPadding(chip, 0, 0, 10, 10)
		chip.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			selectedCategory = cat
			refreshCategoryChips()
		end)
		categoryButtons[cat] = chip
	end

	local inputHeader = Instance.new("Frame")
	inputHeader.Name = "InputHeader"
	inputHeader.Size = UDim2.new(1, 0, 0, 18)
	inputHeader.BackgroundTransparency = 1
	inputHeader.LayoutOrder = 3
	inputHeader.Parent = body

	local descLbl = makeTextLabel(inputHeader, "DescLabel", "Ceritakan kendala atau saranmu", F.Heading, 14, C.TextMain)
	descLbl.Size = UDim2.new(1, -76, 1, 0)

	local countLbl = makeTextLabel(inputHeader, "CharCount", string.format("0 / %d", BugReportConfig.MaxMessageLength), F.SemiBold, 13, C.TextMuted)
	countLbl.Size = UDim2.fromOffset(72, 18)
	countLbl.Position = UDim2.new(1, 0, 0, 0)
	countLbl.AnchorPoint = Vector2.new(1, 0)
	countLbl.TextXAlignment = Enum.TextXAlignment.Right
	charCountLbl = countLbl

	local boxWrap = Instance.new("Frame")
	boxWrap.Name = "InputWrap"
	boxWrap.Size = UDim2.new(1, 0, 0, 82)
	boxWrap.BackgroundColor3 = C.SurfaceWhite
	boxWrap.BorderSizePixel = 0
	boxWrap.LayoutOrder = 4
	boxWrap.Parent = body
	Theme.addCorner(boxWrap, 9)
	Theme.addStroke(boxWrap, C.BorderStrong, 1.5)
	Theme.addPadding(boxWrap, 8, 8, 10, 10)

	local box = Instance.new("TextBox")
	box.Name = "ReportTextBox"
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundTransparency = 1
	box.Font = F.Body
	box.TextSize = 15
	box.TextColor3 = C.TextMain
	box.PlaceholderText = "Contoh: Misi cerita macet, NPC tidak muncul, kursor terkunci, atau saran fitur..."
	box.PlaceholderColor3 = C.TextMuted
	box.Text = ""
	box.MultiLine = true
	box.TextWrapped = true
	box.ClearTextOnFocus = false
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.RichText = false
	box.AutoLocalize = false
	box.Parent = boxWrap
	box:GetPropertyChangedSignal("Text"):Connect(updateCharCounter)
	reportInput = box

	local autoNote = makeTextLabel(
		body,
		"AutoSnapshotNote",
		"Info perangkat, posisi, jam game, progres cerita, kondisi loket, jejak aksi terakhir, dan log error otomatis dilampirkan.",
		F.Regular,
		13,
		C.TextMuted
	)
	autoNote.Size = UDim2.new(1, 0, 0, 0)
	autoNote.AutomaticSize = Enum.AutomaticSize.Y
	autoNote.TextWrapped = true
	autoNote.LayoutOrder = 5

	local recoverRow = Theme.createButton({
		Name = "RecoverStuckQuestBtn",
		Text = "Misi Nyangkut? Ulang Langkah Ini",
		Size = UDim2.new(1, 0, 0, 44),
		BgColor = C.GoldSoft,
		TextColor = C.TextMain,
		Font = F.Heading,
		TextSize = 14,
		Radius = 9,
		LayoutOrder = 6,
		Parent = body,
	})
	recoverRow.AutoLocalize = false
	Theme.addStroke(recoverRow, C.GoldPressed, 1.5)
	recoverRow.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		if recoverStoryCallback then
			BugReportUI.close()
			recoverStoryCallback()
		else
			setStatus(statusLbl, "Pemulihan misi belum siap. Coba sebentar lagi.", "warn")
		end
	end)

	local stLbl = makeTextLabel(body, "StatusText", "", F.SemiBold, 14, C.TextMuted)
	stLbl.Size = UDim2.new(1, 0, 0, 0)
	stLbl.AutomaticSize = Enum.AutomaticSize.Y
	stLbl.TextWrapped = true
	stLbl.LayoutOrder = 7
	statusLbl = stLbl

	local sendBtn = Theme.createButton({
		Name = "SubmitReportBtn",
		Text = "Kirim Laporan",
		Size = UDim2.new(1, 0, 0, 44),
		BgColor = C.Primary,
		TextColor = C.TextInverse,
		Font = F.Heading,
		TextSize = 16,
		Radius = 10,
		LayoutOrder = 8,
		Parent = body,
	})
	sendBtn.AutoLocalize = false
	sendBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		submitReport()
	end)
	submitBtn = sendBtn
end

local function buildInboxModal(parent: Instance)
	local card = Instance.new("Frame")
	card.Name = "CreatorInboxModal"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(740, 500)
	card.BackgroundColor3 = C.Surface
	card.BorderSizePixel = 0
	card.Visible = false
	card.ZIndex = 20
	card.Parent = parent
	Theme.addCorner(card, 14)
	Theme.addStroke(card, C.PrimaryDark, 2)
	Theme.shadow(card, 6, 8, 0.45)
	inboxCard = card

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 50)
	header.BackgroundColor3 = C.PrimaryDark
	header.BorderSizePixel = 0
	header.ZIndex = 21
	header.Parent = card
	Theme.addCorner(header, 12)

	local title = makeTextLabel(header, "InboxTitle", "Inbox (0/80)", F.Heading, 16, C.TextInverse)
	title.Size = UDim2.new(1, -216, 1, 0)
	title.Position = UDim2.fromOffset(12, 0)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.ZIndex = 22
	inboxTitleLbl = title

	local storageBadge = makeTextLabel(header, "StorageBadge", "Cloud", F.Heading, 12, C.PrimaryDark)
	storageBadge.BackgroundColor3 = C.PrimarySoft
	storageBadge.BackgroundTransparency = 0
	storageBadge.TextXAlignment = Enum.TextXAlignment.Center
	storageBadge.Size = UDim2.fromOffset(60, 26)
	storageBadge.AnchorPoint = Vector2.new(1, 0.5)
	storageBadge.Position = UDim2.new(1, -142, 0.5, 0)
	storageBadge.ZIndex = 22
	Theme.addCorner(storageBadge, 6)
	inboxStorageLbl = storageBadge

	local refreshBtn = Theme.createButton({
		Name = "RefreshInboxBtn",
		Text = "Refresh",
		Size = UDim2.fromOffset(80, 44),
		Position = UDim2.new(1, -54, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = C.Gold,
		TextColor = C.TextMain,
		Font = F.Heading,
		TextSize = 14,
		Radius = 8,
		Parent = header,
	})
	refreshBtn.ZIndex = 22
	refreshBtn.AutoLocalize = false
	refreshBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		requestInboxList()
	end)

	local closeBtn = Theme.createButton({
		Name = "CloseInboxBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -4, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = C.Danger,
		TextColor = C.TextInverse,
		Font = F.Heading,
		TextSize = 18,
		Radius = 10,
		Parent = header,
	})
	closeBtn.ZIndex = 22
	closeBtn.AutoLocalize = false
	closeBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		BugReportUI.close()
	end)

	local filterBar = Instance.new("ScrollingFrame")
	filterBar.Name = "FilterBar"
	filterBar.Position = UDim2.fromOffset(10, 54)
	filterBar.Size = UDim2.new(1, -20, 0, 48)
	filterBar.BackgroundTransparency = 1
	filterBar.BorderSizePixel = 0
	filterBar.CanvasSize = UDim2.fromOffset(0, 0)
	filterBar.AutomaticCanvasSize = Enum.AutomaticSize.X
	filterBar.ScrollingDirection = Enum.ScrollingDirection.X
	filterBar.ScrollBarThickness = 2
	filterBar.ZIndex = 21
	filterBar.Parent = card

	local fLayout = Instance.new("UIListLayout")
	fLayout.FillDirection = Enum.FillDirection.Horizontal
	fLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	fLayout.SortOrder = Enum.SortOrder.LayoutOrder
	fLayout.Padding = UDim.new(0, 6)
	fLayout.Parent = filterBar

	local filters: { string } = { "Semua" }
	for _, cat in ipairs(BugReportConfig.Categories) do
		table.insert(filters, cat)
	end
	for idx, filterName in ipairs(filters) do
		local fBtn = Instance.new("TextButton")
		fBtn.Name = "Filter_" .. tostring(idx)
		fBtn.Text = filterName
		fBtn.Font = F.SemiBold
		fBtn.TextSize = 13
		fBtn.AutoLocalize = false
		fBtn.RichText = false
		fBtn.AutomaticSize = Enum.AutomaticSize.X
		fBtn.Size = UDim2.fromOffset(0, 44)
		fBtn.BackgroundColor3 = C.SurfaceWhite
		fBtn.TextColor3 = C.TextMain
		fBtn.BorderSizePixel = 0
		fBtn.LayoutOrder = idx
		fBtn.Parent = filterBar
		Theme.addCorner(fBtn, 7)
		Theme.addStroke(fBtn, C.Border, 1.2)
		Theme.addPadding(fBtn, 0, 0, 10, 10)
		fBtn.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			activeInboxFilter = filterName
			refreshInboxFilterButtons()
			renderInboxCards()
		end)
		filterButtons[filterName] = fBtn
	end

	local stLbl = makeTextLabel(card, "InboxStatus", "", F.Body, 13, C.TextMuted)
	stLbl.Position = UDim2.fromOffset(12, 104)
	stLbl.Size = UDim2.new(1, -24, 0, 18)
	stLbl.ZIndex = 21
	inboxStatusLbl = stLbl

	local list = Instance.new("ScrollingFrame")
	list.Name = "ReportsScroll"
	list.Position = UDim2.fromOffset(10, 124)
	list.Size = UDim2.new(1, -20, 1, -132)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = C.Primary
	list.ZIndex = 21
	list.Parent = card
	Theme.addPadding(list, 2, 10, 2, 6)
	inboxListScroll = list

	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 8)
	listLayout.Parent = list
end

function BugReportUI.setRecoverStoryCallback(cb: () -> ())
	recoverStoryCallback = cb
end

function BugReportUI.isOpen(): boolean
	return activeModal ~= "none"
end

function BugReportUI.openReport()
	if not initialized then
		return
	end
	setStatus(statusLbl, "", "muted")
	setActiveModal("report")
end

function BugReportUI.openInbox()
	if not initialized or not isCreatorClient then
		return
	end
	setActiveModal("inbox")
end

function BugReportUI.close()
	if not initialized then
		return
	end
	setActiveModal("none")
end

function BugReportUI.init()
	if initialized then
		return
	end
	initialized = true
	isCreatorClient = BugReportConfig.isCreatorUser(player.UserId, game.CreatorId, RunService:IsStudio())

	-- Tangkap error & warning client terbaru secara pasif (rentang 5 menit, maks 5 unik terbaru)
	LogService.MessageOut:Connect(function(message: string, messageType: Enum.MessageType)
		if messageType == Enum.MessageType.MessageError then
			clientLogBuffer = BugReportConfig.pushLogEntry(clientLogBuffer, "ERR", message, os.clock())
		elseif messageType == Enum.MessageType.MessageWarning then
			clientLogBuffer = BugReportConfig.pushLogEntry(clientLogBuffer, "WRN", message, os.clock())
		end
	end)

	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local existing = playerGui:FindFirstChild("PPOB_BugReportGui")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "PPOB_BugReportGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 46 -- di atas CashierView (42), di bawah BukuManualUI (58)
	gui.Parent = playerGui
	screenGui = gui

	local backdrop = Instance.new("ImageButton")
	backdrop.Name = "ModalBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = C.OverlayBackdrop
	backdrop.BackgroundTransparency = 0.45
	backdrop.Image = ""
	backdrop.AutoButtonColor = false
	backdrop.Visible = false
	backdrop.Modal = false
	backdrop.ZIndex = 15
	backdrop.Parent = gui
	backdrop.Activated:Connect(function()
		BugReportUI.close()
	end)
	backdropBtn = backdrop

	local dock = Instance.new("Frame")
	dock.Name = "BugReportCornerDock"
	dock.BackgroundTransparency = 1
	dock.ZIndex = 10
	dock.Parent = gui
	cornerDock = dock

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.FillDirection = Enum.FillDirection.Horizontal
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	dockLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dockLayout.Padding = UDim.new(0, 6)
	dockLayout.Parent = dock

	if isCreatorClient then
		local ib = Theme.createButton({
			Name = "CreatorInboxBtn",
			Text = "Inbox",
			Size = UDim2.fromOffset(80, 38),
			BgColor = C.Gold,
			TextColor = C.TextMain,
			Font = F.Heading,
			TextSize = 14,
			Radius = 9,
			LayoutOrder = 1,
			Parent = dock,
		})
		ib.BackgroundTransparency = 0.06
		ib.AutoLocalize = false
		Theme.addStroke(ib, C.TextMain, 1.4)
		ib.Activated:Connect(function()
			AudioController.play("sfx_ui_click")
			BugReportUI.openInbox()
		end)
		inboxBtn = ib
	end

	local lb = Theme.createButton({
		Name = "LaporBugBtn",
		Text = "Lapor Bug",
		Size = UDim2.fromOffset(90, 38),
		BgColor = C.SurfaceWhite,
		TextColor = C.PrimaryDark,
		Font = F.Heading,
		TextSize = 14,
		Radius = 9,
		LayoutOrder = 2,
		Parent = dock,
	})
	lb.BackgroundTransparency = 0.08
	lb.AutoLocalize = false
	Theme.addStroke(lb, C.PrimaryDark, 1.4)
	lb.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		BugReportUI.openReport()
	end)
	laporBtn = lb

	buildReportModal(gui)
	if isCreatorClient then
		buildInboxModal(gui)
	end

	HUDController.registerExternalModal("bug_report", BugReportUI.isOpen, BugReportUI.close)

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateResponsiveLayout)
	player:GetAttributeChangedSignal("StoryCinematicActive"):Connect(refreshCornerDockVisibility)
	player:GetAttributeChangedSignal("KasirTahap"):Connect(refreshCornerDockVisibility)

	local watchedHudNodes: { [Instance]: boolean } = {}
	local function watchMainHudChild(child: Instance)
		if watchedHudNodes[child] then
			return
		end
		if child:IsA("GuiObject") and (
			child.Name == "ObjectivePill"
			or child.Name == "SeasonalEventText"
			or child.Name == "FixDisruptionBtn"
			or child.Name == "CollectTrayBtn"
			or child.Name == "WargaChatBtn"
			or child.Name == "StoryTrackerBtn"
		) then
			watchedHudNodes[child] = true
			child:GetPropertyChangedSignal("Visible"):Connect(updateResponsiveLayout)
			child:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateResponsiveLayout)
			child:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateResponsiveLayout)
		elseif child:IsA("GuiObject") and (
			child.Name == "LatarMenu"
			or child.Name == "StoryJournalBackdrop"
			or child.Name == "StoryJournalModal"
			or child.Name == "ShopModal"
			or child.Name == "ExchangeModal"
			or child.Name == "DepositBankModal"
			or child.Name == "LoketNameModal"
			or child.Name == "QuestModal"
			or child.Name == "RebirthModal"
			or child.Name == "Pengaturan"
			or child.Name == "BukuManualModal"
		) then
			watchedHudNodes[child] = true
			child:GetPropertyChangedSignal("Visible"):Connect(refreshCornerDockVisibility)
		end
	end
	local function bindSurfaceWatchers(surface: Instance)
		if watchedHudNodes[surface] then
			return
		end
		watchedHudNodes[surface] = true
		for _, ch in ipairs(surface:GetChildren()) do
			watchMainHudChild(ch)
		end
		surface.ChildAdded:Connect(watchMainHudChild)
	end
	local function bindMainHudWatchers(mainHud: Instance?)
		if not mainHud then
			return
		end
		local root = mainHud:FindFirstChild("HUDRoot")
		if not root then
			return
		end
		for _, ch in ipairs(root:GetChildren()) do
			if ch.Name == "PapanLoket" then
				bindSurfaceWatchers(ch)
			else
				watchMainHudChild(ch)
			end
		end
		root.ChildAdded:Connect(function(ch: Instance)
			if ch.Name == "PapanLoket" then
				bindSurfaceWatchers(ch)
				updateResponsiveLayout()
			else
				watchMainHudChild(ch)
			end
		end)
	end
	bindMainHudWatchers(playerGui:FindFirstChild("PPOB_MainHUD"))
	playerGui.ChildAdded:Connect(function(ch: Instance)
		if ch.Name == "PPOB_MainHUD" then
			task.defer(function()
				bindMainHudWatchers(ch)
				updateResponsiveLayout()
			end)
		end
	end)

	updateResponsiveLayout()
	refreshCornerDockVisibility()

	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 10)
		if not remotes then
			return
		end
		local req = remotes:WaitForChild(RemotesContract.ClientToServer.RequestBugReportAction, 10)
		if req and req:IsA("RemoteEvent") then
			requestRemote = req
		end
		local sync = remotes:WaitForChild(RemotesContract.ServerToClient.BugReportSync, 10)
		if sync and sync:IsA("RemoteEvent") then
			sync.OnClientEvent:Connect(handleServerSync)
		end
	end)

	task.spawn(function()
		while gui.Parent do
			task.wait(1)
			if activeModal == "report" and cooldownUntil > os.clock() then
				refreshSubmitButtonState()
			elseif activeModal == "report" and submitBtn and not submitPending and not submitBtn.Active then
				refreshSubmitButtonState()
			end
		end
	end)
end

return BugReportUI
