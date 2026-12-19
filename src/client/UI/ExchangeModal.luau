--!strict
-- ExchangeModal.luau
-- Modal Tukar Uang Pecahan di 4 titik kampung (tukang_parkir, minimarket_lokal, spbu_umum, pos_bank_lokal).
-- Menampilkan stok pecahan yang ditawarkan, biaya admin, jumlah tukar, stok laci pemain live,
-- dan memanggil RequestExchangeCash secara server-authoritative.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local AudioController = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local DepositBankModal = require(script.Parent.DepositBankModal)
local Theme = require(script.Parent.Theme)

local ExchangeModal = {}

type PointSpec = {
	id: string,
	displayName: string,
	attendantName: string?,
	description: string,
	allowedReceive: { number },
	batchNotes: { [string]: number }?,
	maxBatches: number?,
	maxValuePerVisit: number,
	fee: number,
	cooldownSec: number,
	minPlotExpand: number,
	batchValue: number?,
	notesPerBatch: number?,
}

local FALLBACK_POINTS: { [string]: PointSpec } = {
	tukang_parkir = {
		id = "tukang_parkir",
		displayName = "Tukang Parkir (Bang Joni)",
		description = "Dekat Alun-Alun! Cocok buat tukar receh 1k, 2k, 5k cepat.",
		allowedReceive = { 1000, 2000, 5000 },
		maxValuePerVisit = 50000,
		fee = 0,
		cooldownSec = 15,
		minPlotExpand = 0,
	},
	minimarket_lokal = {
		id = "minimarket_lokal",
		displayName = "Minimarket Warga (Mbak Sinta)",
		description = "Seberang bundaran. Pas buat pecah Rp50k / Rp100k ke 5k, 10k, 20k.",
		allowedReceive = { 5000, 10000, 20000 },
		maxValuePerVisit = 200000,
		fee = 500,
		cooldownSec = 10,
		minPlotExpand = 0,
	},
	spbu_umum = {
		id = "spbu_umum",
		displayName = "Pos BBM Umum (Mas Hendra)",
		description = "Jalan utama. Stok pecahan besar untuk loket ramai.",
		allowedReceive = { 5000, 10000, 20000, 50000 },
		maxValuePerVisit = 500000,
		fee = 1000,
		cooldownSec = 5,
		minPlotExpand = 0,
	},
	pos_bank_lokal = {
		id = "pos_bank_lokal",
		displayName = "Bank Kampung Harapan (Mas Bima)",
		description = "Pecahan lengkap & kapasitas besar untuk ruko cabang.",
		allowedReceive = { 1000, 2000, 5000, 10000, 20000, 50000 },
		maxValuePerVisit = 1500000,
		fee = 0,
		cooldownSec = 3,
		minPlotExpand = 1,
	},
}

local cardFrame: Frame? = nil
local headerTitleLabel: TextLabel? = nil
local headerSubLabel: TextLabel? = nil
local metaInfoLabel: TextLabel? = nil
local drawerSummaryRow: Frame? = nil
local denomGridHolder: Frame? = nil
local batchValueLabel: TextLabel? = nil
local previewSummaryLabel: TextLabel? = nil
local lockBanner: Frame? = nil
local lockBannerLabel: TextLabel? = nil
local confirmBtn: TextButton? = nil
local switchDepositBtn: TextButton? = nil

local activePointId: string? = nil
local selectedDenom: number = 5000
local selectedBatch: number = 1
local isOpen = false
local isDirty = true
local lastExchangeSignature = ""

local function computeExchangeSignature(pointId: string, state: ClientState.SyncedState): string
	local parts: { string } = {
		pointId,
		tostring(selectedDenom),
		tostring(selectedBatch),
		tostring(math.floor(state.cash or 0)),
		tostring(ClientState.getUpgradeLevel("plot_expand")),
	}
	local stock = state.drawerStock or {}
	for _, val in ipairs(DenominationsConfig.Values) do
		local key = tostring(val)
		table.insert(parts, key .. "=" .. tostring(stock[key] or 0))
	end
	return table.concat(parts, "|")
end

local onOpenedCallback: (() -> ())? = nil
local onClosedCallback: (() -> ())? = nil

function ExchangeModal.onOpened(cb: () -> ())
	onOpenedCallback = cb
end

function ExchangeModal.onClosed(cb: () -> ())
	onClosedCallback = cb
end

function ExchangeModal.isVisible(): boolean
	return isOpen and cardFrame ~= nil and cardFrame.Visible
end

function ExchangeModal.getActivePointId(): string?
	return activePointId
end

local function resolvePointSpec(pointId: string): PointSpec
	local cfgPoints = (DenominationsConfig :: any).ExchangePoints
	local raw = if typeof(cfgPoints) == "table" then cfgPoints[pointId] else nil
	local fb = FALLBACK_POINTS[pointId] or FALLBACK_POINTS.tukang_parkir

	if typeof(raw) ~= "table" then
		return fb
	end

	local allowed: { number } = fb.allowedReceive
	if typeof(raw.allowedReceive) == "table" and #raw.allowedReceive > 0 then
		allowed = raw.allowedReceive
	elseif typeof(raw.targetDenominations) == "table" and #raw.targetDenominations > 0 then
		allowed = raw.targetDenominations
	elseif typeof(raw.targetDenoms) == "table" and #raw.targetDenoms > 0 then
		allowed = raw.targetDenoms
	elseif typeof(raw.offeredDenoms) == "table" and #raw.offeredDenoms > 0 then
		allowed = raw.offeredDenoms
	end

	local feeVal = tonumber(raw.adminFee) or tonumber(raw.fee) or fb.fee
	local displayTitle = if typeof(raw.displayName) == "string" and raw.displayName ~= ""
		then raw.displayName
		else fb.displayName
	local attendant = if typeof(raw.attendantName) == "string" and raw.attendantName ~= "" then raw.attendantName else nil
	if attendant and not string.find(displayTitle, attendant, 1, true) then
		displayTitle = string.format("%s (%s)", displayTitle, attendant)
	end

	return {
		id = pointId,
		displayName = displayTitle,
		attendantName = attendant,
		description = if typeof(raw.description) == "string" and raw.description ~= ""
			then raw.description
			else fb.description,
		allowedReceive = allowed,
		batchNotes = if typeof(raw.batchNotes) == "table" then raw.batchNotes else nil,
		maxBatches = tonumber(raw.maxBatches) or tonumber(raw.stockBatchesPerVisit),
		maxValuePerVisit = tonumber(raw.maxValuePerVisit) or fb.maxValuePerVisit,
		fee = feeVal,
		cooldownSec = tonumber(raw.cooldownSec) or fb.cooldownSec,
		minPlotExpand = tonumber(raw.minPlotExpand) or fb.minPlotExpand,
		batchValue = tonumber(raw.defaultBatchValue) or tonumber(raw.batchValue) or tonumber(raw.unitBatchValue),
		notesPerBatch = tonumber(raw.notesPerBatch) or tonumber(raw.stockBatchNotes),
	}
end

-- Hitung nilai 1 paket tukar per pecahan sinkron dengan DenominationsConfig.ExchangePoints.batchNotes
local function computeBatchNotesAndValue(point: PointSpec, denom: number): (number, number)
	if point.batchNotes then
		local mapped = tonumber(point.batchNotes[tostring(denom)])
		if mapped and mapped >= 1 then
			local notes = math.floor(mapped)
			return notes, notes * denom
		end
	end
	if point.notesPerBatch and point.notesPerBatch >= 1 then
		local notes = math.floor(point.notesPerBatch)
		return notes, notes * denom
	end
	if point.batchValue and point.batchValue >= denom then
		local notes = math.max(1, math.floor(point.batchValue / denom))
		return notes, notes * denom
	end
	-- Standar paket nyaman: kelipatan Rp10k/Rp20k/Rp50k/Rp100k tergantung pecahan
	local defaultNotes = if denom <= 2000
		then 10
		elseif denom == 5000 then 4
		elseif denom == 10000 then 5
		elseif denom == 20000 then 5
		else 2
	return defaultNotes, defaultNotes * denom
end

local function computeMaxBatches(point: PointSpec, denom: number): number
	local _, valuePerBatch = computeBatchNotesAndValue(point, denom)
	local maxBatchesByLimit = math.max(1, math.floor(point.maxValuePerVisit / math.max(1000, valuePerBatch)))
	local cfgCap = if point.maxBatches and point.maxBatches >= 1 then math.floor(point.maxBatches) else maxBatchesByLimit
	return math.max(1, math.min(maxBatchesByLimit, cfgCap))
end

local function cleanExchangeCopy(raw: string): string
	local s = string.gsub(raw, "—", "-")
	s = string.gsub(s, "–", "-")
	return s
end

local function computeAvailableLargerValue(stock: { [string]: number }, targetDenom: number): number
	local sum = 0
	for _, val in ipairs(DenominationsConfig.Values) do
		if val > targetDenom then
			local count = stock[tostring(val)] or 0
			sum += count * val
		end
	end
	return sum
end

local function refreshUI()
	if not activePointId then
		return
	end
	local point = resolvePointSpec(activePointId)
	local state = ClientState.getState()
	local stock = state.drawerStock or {}
	local plotExpand = ClientState.getUpgradeLevel("plot_expand")
	local isLocked = plotExpand < point.minPlotExpand

	-- Pastikan selectedDenom valid untuk titik ini
	local foundDenom = false
	for _, d in ipairs(point.allowedReceive) do
		if d == selectedDenom then
			foundDenom = true
			break
		end
	end
	if not foundDenom then
		selectedDenom = point.allowedReceive[1] or 5000
	end

	local isNarrow = cardFrame ~= nil and cardFrame.Size.X.Offset < 480
	local isBankPoint = (activePointId == "pos_bank_lokal")
	if switchDepositBtn then
		switchDepositBtn.Visible = isBankPoint
		if isNarrow then
			switchDepositBtn.Size = UDim2.fromOffset(112, 40)
			switchDepositBtn.Text = "Setor Bank"
			switchDepositBtn.Position = UDim2.new(1, -58, 0.5, 0)
		else
			switchDepositBtn.Size = UDim2.fromOffset(146, 44)
			switchDepositBtn.Text = "Setor Deposit"
			switchDepositBtn.Position = UDim2.new(1, -60, 0.5, 0)
		end
	end
	local headerRightReserve = if isBankPoint then (if isNarrow then -178 else -222) else -72
	if headerTitleLabel then
		headerTitleLabel.Size = UDim2.new(1, headerRightReserve, 0, 23)
		headerTitleLabel.Text = "TUKAR PECAHAN - " .. string.upper(cleanExchangeCopy(point.displayName))
	end
	if headerSubLabel then
		headerSubLabel.Size = UDim2.new(1, headerRightReserve, 0, 19)
		headerSubLabel.Text = cleanExchangeCopy(point.description)
	end
	if metaInfoLabel then
		local feeStr = if point.fee > 0 then FormatUtil.formatRupiah(point.fee) else "Tanpa Potongan"
		metaInfoLabel.Text = string.format(
			"Potongan Jasa: %s   •   Batas Sekali Tukar: %s",
			feeStr,
			FormatUtil.formatRupiah(point.maxValuePerVisit)
		)
	end

	-- 1. Refresh ringkasan laci kas pemain saat ini
	if drawerSummaryRow then
		for _, ch in ipairs(drawerSummaryRow:GetChildren()) do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
		for idx, val in ipairs(DenominationsConfig.Values) do
			local key = tostring(val)
			local qty = stock[key] or 0
			local chip = Instance.new("Frame")
			chip.Name = "StockChip_" .. key
			chip.Size = if isNarrow then UDim2.fromOffset(72, 28) else UDim2.fromOffset(96, 30)
			chip.BackgroundColor3 = if qty <= 2 and val <= 10000 then Theme.Colors.DangerSoft else Theme.Colors.SurfaceWhite
			chip.BorderSizePixel = 0
			chip.LayoutOrder = idx
			chip.Parent = drawerSummaryRow
			Theme.addCorner(chip, 7)
			Theme.addStroke(chip, if qty <= 2 and val <= 10000 then Theme.Colors.Danger else Theme.Colors.Border, 1.2)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.AutoLocalize = false
			lbl.Text = string.format("%s: %d", DenominationsConfig.Labels[key] or key, qty)
			lbl.TextColor3 = if qty <= 2 and val <= 10000 then Theme.Colors.Danger else Theme.Colors.TextMain
			lbl.Font = Theme.Fonts.Heading
			lbl.TextSize = 13
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Parent = chip
			Theme.addPadding(lbl, 0, 0, 4, 4)
		end
	end

	-- 2. Refresh pilihan pecahan yang ditawarkan titik tukar ini
	local notesPerBatch, valuePerBatch = computeBatchNotesAndValue(point, selectedDenom)
	local maxBatches = computeMaxBatches(point, selectedDenom)
	selectedBatch = math.clamp(selectedBatch, 1, maxBatches)

	if denomGridHolder then
		for _, ch in ipairs(denomGridHolder:GetChildren()) do
			if ch:IsA("TextButton") then
				ch:Destroy()
			end
		end

		local countDenoms = #point.allowedReceive
		local grid = denomGridHolder:FindFirstChildOfClass("UIGridLayout")
		if grid then
			local cols = if isNarrow
				then (if countDenoms <= 2 then math.max(1, countDenoms) elseif countDenoms == 4 then 2 else 3)
				else math.clamp(countDenoms, 1, 6)
			local padX = 8
			grid.FillDirectionMaxCells = cols
			grid.CellPadding = UDim2.fromOffset(padX, 8)
			grid.CellSize = UDim2.new(1 / cols, -math.ceil(padX * (cols - 1) / cols) - 1, 0, 96)
		end

		for idx, denomVal in ipairs(point.allowedReceive) do
			local key = tostring(denomVal)
			local isPicked = (denomVal == selectedDenom)
			local noteColor = Theme.DenomColors[key] or Theme.Colors.Primary
			local pNotes, pVal = computeBatchNotesAndValue(point, denomVal)
			local ownQty = stock[key] or 0

			local btn = Instance.new("TextButton")
			btn.Name = "Offer_" .. key
			btn.Size = UDim2.fromOffset(120, 96)
			btn.BackgroundColor3 = noteColor
			btn.Text = ""
			Theme.tactile(btn, true)
			btn.BorderSizePixel = 0
			btn.LayoutOrder = idx
			btn.Parent = denomGridHolder
			Theme.addCorner(btn, 10)
			Theme.addStroke(
				btn,
				if isPicked then Theme.Colors.Gold else Color3.fromRGB(255, 255, 255),
				if isPicked then 3 else 1.4
			)
			Theme.addPadding(btn, 7, 7, 6, 6)

			local shortLbl = Instance.new("TextLabel")
			shortLbl.Size = UDim2.new(1, if isPicked then -32 else 0, 0, 24)
			shortLbl.BackgroundTransparency = 1
			shortLbl.Text = DenominationsConfig.Labels[key] or key
			shortLbl.TextColor3 = Theme.Colors.TextInverse
			shortLbl.Font = Theme.Fonts.Heading
			shortLbl.TextSize = if isNarrow then 16 elseif countDenoms > 4 then 17 else 20
			shortLbl.TextTruncate = Enum.TextTruncate.AtEnd
			shortLbl.TextXAlignment = Enum.TextXAlignment.Left
			shortLbl.Parent = btn

			if isPicked then
				local checkTag = Instance.new("TextLabel")
				checkTag.Size = UDim2.fromOffset(28, 20)
				checkTag.Position = UDim2.new(1, 0, 0, 0)
				checkTag.AnchorPoint = Vector2.new(1, 0)
				checkTag.BackgroundColor3 = Theme.Colors.Gold
				checkTag.Text = "OK"
				checkTag.TextColor3 = Theme.Colors.TextMain
				checkTag.Font = Theme.Fonts.Heading
				checkTag.TextSize = 12
				checkTag.Parent = btn
				Theme.addCorner(checkTag, 5)
			end

			local batchLbl = Instance.new("TextLabel")
			batchLbl.Size = UDim2.new(1, 0, 0, 40)
			batchLbl.Position = UDim2.new(0, 0, 0, 26)
			batchLbl.BackgroundTransparency = 1
			batchLbl.Text = string.format("%d lembar\n%s", pNotes, FormatUtil.formatShortRupiah(pVal))
			batchLbl.TextColor3 = Theme.Colors.TextInverse
			batchLbl.Font = Theme.Fonts.SemiBold
			batchLbl.TextSize = 14
			batchLbl.TextTruncate = Enum.TextTruncate.AtEnd
			batchLbl.TextXAlignment = Enum.TextXAlignment.Left
			batchLbl.Parent = btn

			local ownLbl = Instance.new("TextLabel")
			ownLbl.Size = UDim2.new(1, 0, 0, 20)
			ownLbl.Position = UDim2.new(0, 0, 1, 0)
			ownLbl.AnchorPoint = Vector2.new(0, 1)
			ownLbl.BackgroundTransparency = 1
			ownLbl.Text = "Stok " .. tostring(ownQty)
			ownLbl.TextColor3 = Color3.fromRGB(244, 248, 250)
			ownLbl.Font = Theme.Fonts.Body
			ownLbl.TextSize = 13
			ownLbl.TextXAlignment = Enum.TextXAlignment.Left
			ownLbl.Parent = btn

			btn.Activated:Connect(function()
				AudioController.play("sfx_numpad_beep")
				selectedDenom = denomVal
				refreshUI()
			end)
		end
	end

	-- 3. Ringkasan jumlah tukar & validasi lokal (biaya admin flat 1x per kunjungan sesuai EconomyService)
	local totalNotes = notesPerBatch * selectedBatch
	local totalValue = valuePerBatch * selectedBatch
	local totalFee = point.fee
	local largerAvail = computeAvailableLargerValue(stock, selectedDenom)
	local hasFundsForFee = state.cash >= totalFee

	if batchValueLabel then
		batchValueLabel.Text = tostring(selectedBatch) .. " Paket"
	end

	if previewSummaryLabel then
		local feeInfo = if totalFee > 0
			then ("Potongan Jasa: " .. FormatUtil.formatRupiah(totalFee))
			else "Tanpa potongan jasa"
		previewSummaryLabel.Text = string.format(
			"Terima: %d x %s = %s  |  %s  |  Uang besar di laci: %s",
			totalNotes,
			FormatUtil.formatRupiah(selectedDenom),
			FormatUtil.formatRupiah(totalValue),
			feeInfo,
			FormatUtil.formatRupiah(largerAvail)
		)
	end

	if lockBanner and lockBannerLabel then
		if isLocked then
			lockBanner.Visible = true
			lockBannerLabel.Text = "Tempat ini baru melayani penukaran besar setelah ruko loketmu diperluas."
		elseif not hasFundsForFee then
			lockBanner.Visible = true
			lockBannerLabel.Text = "Uang di kas belum cukup untuk membayar potongan jasa penukaran."
		elseif largerAvail < selectedDenom then
			lockBanner.Visible = true
			lockBannerLabel.Text = string.format(
				"Uang pecahan besar (>%s) di laci kas kosong. Penukaran memakai isi laci kas 1:1 (uang di tangan hanya untuk potongan jasa).",
				FormatUtil.formatRupiah(selectedDenom)
			)
		elseif largerAvail < totalValue then
			lockBanner.Visible = true
			lockBannerLabel.Text = if selectedBatch == 1
				then string.format(
					"Info: Uang besar di laci (%s) kurang dari 1 paket penuh, penukaran akan memecah 1:1 sesuai stok laci yang ada.",
					FormatUtil.formatRupiah(largerAvail)
				)
				else string.format(
					"Stok uang besar di laci (%s) kurang untuk %d paket (%s). Kurangi jumlah paket atau layani pelanggan dulu.",
					FormatUtil.formatRupiah(largerAvail),
					selectedBatch,
					FormatUtil.formatRupiah(totalValue)
				)
		else
			lockBanner.Visible = false
		end
	end

	if confirmBtn then
		local enabled = (not isLocked) and hasFundsForFee
		confirmBtn.Active = enabled
		confirmBtn.BackgroundColor3 = if enabled then Theme.Colors.Primary else Theme.Colors.SurfaceSubtle
		confirmBtn.TextColor3 = if enabled then Theme.Colors.TextInverse else Theme.Colors.TextMuted
		confirmBtn.TextSize = if isNarrow then 14 else 15
		confirmBtn.Text = if isLocked
			then "PERLUAS RUKO DULU"
			else string.format(
				"TUKAR %s JADI %dx %s",
				FormatUtil.formatRupiah(totalValue),
				totalNotes,
				DenominationsConfig.Labels[tostring(selectedDenom)] or tostring(selectedDenom)
			)
	end
	lastExchangeSignature = computeExchangeSignature(activePointId, state)
	isDirty = false
end

function ExchangeModal.open(pointId: string)
	if not cardFrame then
		return
	end
	if DepositBankModal.isVisible() then
		DepositBankModal.close()
	end
	activePointId = pointId
	local point = resolvePointSpec(pointId)
	selectedDenom = point.allowedReceive[1] or 5000
	selectedBatch = 1

	isOpen = true

	refreshUI()

	Theme.present(cardFrame)
	if onOpenedCallback then
		onOpenedCallback()
	end
end

function ExchangeModal.close()
	if not cardFrame then
		return
	end
	local wasOpen = isOpen
	isOpen = false

	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(cardFrame) then
		GuiService.SelectedObject = nil
	end

	Theme.dismiss(cardFrame)
	if wasOpen and onClosedCallback then
		onClosedCallback()
	end
end

function ExchangeModal.init(parentGui: ScreenGui)
	DepositBankModal.init(parentGui)
	DepositBankModal.onBeforeOpen(function()
		if ExchangeModal.isVisible() then
			ExchangeModal.close()
		end
	end)
	DepositBankModal.onSwitchExchange(function()
		ExchangeModal.open("pos_bank_lokal")
	end)
	local root = parentGui:FindFirstChild("HUDRoot") or parentGui

	local card = Instance.new("Frame")
	card.Name = "ExchangeModal"
	card.Size = UDim2.fromOffset(800, 424)
	card.Position = UDim2.fromScale(0.5, 0.54)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Theme.Colors.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.SelectionGroup = true
	card.Visible = false
	card.ZIndex = 22
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, Theme.Colors.Primary, 2)
	Theme.attachModalScale(card, { baseWidth = 800, baseHeight = 424, posScaleY = 0.54 })
	cardFrame = card

	-- Header
	local header = Instance.new("Frame")
	header.Name = "ExchangeHeader"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = Theme.Colors.PCHeader
	header.BorderSizePixel = 0
	header.Parent = card
	Theme.addCorner(header, 14)

	local headerFlat = Instance.new("Frame")
	headerFlat.Size = UDim2.new(1, 0, 0, 14)
	headerFlat.Position = UDim2.new(0, 0, 1, -14)
	headerFlat.BackgroundColor3 = Theme.Colors.PCHeader
	headerFlat.BorderSizePixel = 0
	headerFlat.Parent = header

	local goldStripe = Instance.new("Frame")
	goldStripe.Size = UDim2.new(1, 0, 0, 3)
	goldStripe.Position = UDim2.new(0, 0, 1, -3)
	goldStripe.BackgroundColor3 = Theme.Colors.Gold
	goldStripe.BorderSizePixel = 0
	goldStripe.Parent = header

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(1, -72, 0, 23)
	hTitle.Position = UDim2.new(0, 16, 0, 6)
	hTitle.BackgroundTransparency = 1
	hTitle.AutoLocalize = false
	hTitle.Text = "TUKAR UANG PECAHAN"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 17
	hTitle.TextTruncate = Enum.TextTruncate.AtEnd
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header
	headerTitleLabel = hTitle

	local hSub = Instance.new("TextLabel")
	hSub.Size = UDim2.new(1, -72, 0, 19)
	hSub.Position = UDim2.new(0, 16, 0, 30)
	hSub.BackgroundTransparency = 1
	hSub.AutoLocalize = false
	hSub.Text = "Pecahkan uang besarmu jadi kembalian receh agar transaksi lancar."
	hSub.TextColor3 = Color3.fromRGB(224, 246, 236)
	hSub.Font = Theme.Fonts.Body
	hSub.TextSize = 13
	hSub.TextTruncate = Enum.TextTruncate.AtEnd
	hSub.TextXAlignment = Enum.TextXAlignment.Left
	hSub.Parent = header
	headerSubLabel = hSub

	local depBtn = Theme.createButton({
		Name = "OpenDepositFromBankBtn",
		Text = "Setor Deposit",
		Size = UDim2.fromOffset(146, 44),
		Position = UDim2.new(1, -60, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Radius = 10,
		Parent = header,
	})
	depBtn.Visible = false
	depBtn.Activated:Connect(function()
		AudioController.play("sfx_ui_click")
		ExchangeModal.close()
		DepositBankModal.open("teller")
	end)
	switchDepositBtn = depBtn

	local closeBtn = Theme.createButton({
		Name = "CloseExchangeBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -10, 0.5, -1),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.PrimaryDark,
		TextSize = 16,
		Radius = 8,
		Parent = header,
	})
	closeBtn.Activated:Connect(function()
		ExchangeModal.close()
	end)

	local body = Instance.new("Frame")
	body.Name = "ExchangeBody"
	body.Size = UDim2.new(1, -28, 1, -68)
	body.Position = UDim2.new(0, 14, 0, 62)
	body.BackgroundTransparency = 1
	body.Parent = card
	Theme.scrollBody(body, 384)

	local bodyScroller = card:FindFirstChild("Isi")
	if bodyScroller and bodyScroller:IsA("ScrollingFrame") then
		bodyScroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
		bodyScroller.CanvasSize = UDim2.fromOffset(0, 0)
		Theme.addPadding(bodyScroller, 0, 6, 0, 0)
	end
	body.Size = UDim2.new(1, -12, 0, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.FillDirection = Enum.FillDirection.Vertical
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Padding = UDim.new(0, 6)
	bodyLayout.Parent = body

	-- Meta info bar (admin fee, limit, cooldown)
	local metaLbl = Instance.new("TextLabel")
	metaLbl.Size = UDim2.new(1, 0, 0, 0)
	metaLbl.AutomaticSize = Enum.AutomaticSize.Y
	metaLbl.BackgroundTransparency = 1
	metaLbl.AutoLocalize = false
	metaLbl.Text = "Potongan Jasa: Tanpa Potongan   •   Batas Sekali Tukar: Rp50.000"
	metaLbl.TextColor3 = Theme.Colors.GoldText
	metaLbl.Font = Theme.Fonts.SemiBold
	metaLbl.TextSize = 13
	metaLbl.TextWrapped = true
	metaLbl.TextXAlignment = Enum.TextXAlignment.Left
	metaLbl.LayoutOrder = 1
	metaLbl.Parent = body
	metaInfoLabel = metaLbl

	-- Ringkasan stok laci pemain saat ini
	local stockCap = Instance.new("TextLabel")
	stockCap.Size = UDim2.new(1, 0, 0, 17)
	stockCap.BackgroundTransparency = 1
	stockCap.Text = "STOK LACI KAS KAMU SAAT INI:"
	stockCap.TextColor3 = Theme.Colors.TextMuted
	stockCap.Font = Theme.Fonts.Heading
	stockCap.TextSize = 12
	stockCap.TextXAlignment = Enum.TextXAlignment.Left
	stockCap.LayoutOrder = 2
	stockCap.Parent = body

	local summaryRow = Instance.new("Frame")
	summaryRow.Name = "DrawerStockStrip"
	summaryRow.Size = UDim2.new(1, 0, 0, 0)
	summaryRow.AutomaticSize = Enum.AutomaticSize.Y
	summaryRow.BackgroundTransparency = 1
	summaryRow.LayoutOrder = 3
	summaryRow.Parent = body
	drawerSummaryRow = summaryRow

	local sumLayout = Instance.new("UIListLayout")
	sumLayout.FillDirection = Enum.FillDirection.Horizontal
	sumLayout.Wraps = true
	sumLayout.Padding = UDim.new(0, 6)
	sumLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sumLayout.Parent = summaryRow

	-- 1. Pilih pecahan yang ditawarkan
	local offerCap = Instance.new("TextLabel")
	offerCap.Size = UDim2.new(1, 0, 0, 18)
	offerCap.BackgroundTransparency = 1
	offerCap.Text = "1. PILIH PECAHAN YANG INGIN DITERIMA:"
	offerCap.TextColor3 = Theme.Colors.TextMain
	offerCap.Font = Theme.Fonts.Heading
	offerCap.TextSize = 12
	offerCap.TextXAlignment = Enum.TextXAlignment.Left
	offerCap.LayoutOrder = 4
	offerCap.Parent = body

	local offerGrid = Instance.new("Frame")
	offerGrid.Name = "OfferedDenomsGrid"
	offerGrid.Size = UDim2.new(1, 0, 0, 0)
	offerGrid.AutomaticSize = Enum.AutomaticSize.Y
	offerGrid.BackgroundTransparency = 1
	offerGrid.LayoutOrder = 5
	offerGrid.Parent = body
	denomGridHolder = offerGrid

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.238, 0, 0, 96)
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = offerGrid

	-- 2. Atur jumlah paket tukar
	local batchRow = Instance.new("Frame")
	batchRow.Name = "BatchStepperRow"
	batchRow.Size = UDim2.new(1, 0, 0, 48)
	batchRow.BackgroundColor3 = Theme.Colors.SurfaceWhite
	batchRow.BorderSizePixel = 0
	batchRow.LayoutOrder = 6
	batchRow.Parent = body
	Theme.addCorner(batchRow, 10)
	Theme.addStroke(batchRow, Theme.Colors.Border, 1.4)
	local batchPad = Theme.addPadding(batchRow, 0, 0, 8, 5)

	local batchTitle = Instance.new("TextLabel")
	batchTitle.Size = UDim2.new(0, 102, 1, 0)
	batchTitle.BackgroundTransparency = 1
	batchTitle.Text = "Jumlah paket"
	batchTitle.TextColor3 = Theme.Colors.TextMain
	batchTitle.Font = Theme.Fonts.Heading
	batchTitle.TextSize = 14
	batchTitle.TextXAlignment = Enum.TextXAlignment.Left
	batchTitle.Parent = batchRow

	local minusBtn = Theme.createButton({
		Name = "BatchMinusBtn",
		Text = "−",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(0, 106, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BgColor = Theme.Colors.SurfaceSubtle,
		TextColor = Theme.Colors.TextMain,
		TextSize = 20,
		Radius = 8,
		Parent = batchRow,
	})
	minusBtn.Activated:Connect(function()
		selectedBatch = math.max(1, selectedBatch - 1)
		refreshUI()
	end)

	local batchLbl = Instance.new("TextLabel")
	batchLbl.Size = UDim2.fromOffset(82, 34)
	batchLbl.Position = UDim2.new(0, 152, 0.5, 0)
	batchLbl.AnchorPoint = Vector2.new(0, 0.5)
	batchLbl.BackgroundTransparency = 1
	batchLbl.Text = "1 Paket"
	batchLbl.TextColor3 = Theme.Colors.PrimaryDark
	batchLbl.Font = Theme.Fonts.Heading
	batchLbl.TextSize = 16
	batchLbl.Parent = batchRow
	batchValueLabel = batchLbl

	local plusBtn = Theme.createButton({
		Name = "BatchPlusBtn",
		Text = "+",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(0, 236, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BgColor = Theme.Colors.SurfaceSubtle,
		TextColor = Theme.Colors.TextMain,
		TextSize = 20,
		Radius = 8,
		Parent = batchRow,
	})
	plusBtn.Activated:Connect(function()
		local limit = if activePointId
			then computeMaxBatches(resolvePointSpec(activePointId), selectedDenom)
			else 15
		selectedBatch = math.min(limit, selectedBatch + 1)
		refreshUI()
	end)

	-- Quick preset 1x / 2x / 5x di kanan stepper (di bawah 480px menumpuk rapi ke baris ke-2)
	local presetBatchBtns: { { idx: number, btn: TextButton } } = {}
	for pIdx, mult in ipairs({ 1, 2, 5 }) do
		local qBtn = Theme.createButton({
			Name = "PresetBatch_" .. tostring(mult),
			Text = tostring(mult) .. "×",
			Size = UDim2.fromOffset(50, 44),
			Position = UDim2.new(1, -(3 - pIdx) * 55, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BgColor = Theme.Colors.PrimarySoft,
			TextColor = Theme.Colors.PrimaryDark,
			Font = Theme.Fonts.Heading,
			TextSize = 14,
			Radius = 8,
			Parent = batchRow,
		})
		qBtn.Activated:Connect(function()
			selectedBatch = mult
			refreshUI()
		end)
		table.insert(presetBatchBtns, { idx = pIdx, btn = qBtn })
	end

	-- Preview hasil tukar
	local prevLbl = Instance.new("TextLabel")
	prevLbl.Name = "ExchangePreview"
	prevLbl.Size = UDim2.new(1, 0, 0, 0)
	prevLbl.AutomaticSize = Enum.AutomaticSize.Y
	prevLbl.BackgroundTransparency = 1
	prevLbl.AutoLocalize = false
	prevLbl.Text = "Terima: 4 x Rp5.000 = Rp20.000 | Tanpa potongan jasa"
	prevLbl.TextColor3 = Theme.Colors.PrimaryDark
	prevLbl.Font = Theme.Fonts.SemiBold
	prevLbl.TextSize = 14
	prevLbl.TextWrapped = true
	prevLbl.TextXAlignment = Enum.TextXAlignment.Left
	prevLbl.LayoutOrder = 7
	prevLbl.Parent = body
	previewSummaryLabel = prevLbl

	-- Lock/Warning banner opsional
	local warnFrame = Instance.new("Frame")
	warnFrame.Name = "ExchangeWarnBanner"
	warnFrame.Size = UDim2.new(1, 0, 0, 0)
	warnFrame.AutomaticSize = Enum.AutomaticSize.Y
	warnFrame.BackgroundColor3 = Theme.Colors.WarnSoft
	warnFrame.BorderSizePixel = 0
	warnFrame.Visible = false
	warnFrame.LayoutOrder = 8
	warnFrame.Parent = body
	Theme.addCorner(warnFrame, 7)
	Theme.addStroke(warnFrame, Theme.Colors.Warn, 1)
	Theme.addPadding(warnFrame, 5, 5, 8, 8)
	lockBanner = warnFrame

	local warnLbl = Instance.new("TextLabel")
	warnLbl.Size = UDim2.new(1, 0, 0, 0)
	warnLbl.AutomaticSize = Enum.AutomaticSize.Y
	warnLbl.BackgroundTransparency = 1
	warnLbl.AutoLocalize = false
	warnLbl.Text = ""
	warnLbl.TextColor3 = Theme.Colors.GoldText
	warnLbl.Font = Theme.Fonts.SemiBold
	warnLbl.TextSize = 13
	warnLbl.TextWrapped = true
	warnLbl.TextXAlignment = Enum.TextXAlignment.Left
	warnLbl.Parent = warnFrame
	lockBannerLabel = warnLbl

	-- Tombol bawah
	local bottomRow = Instance.new("Frame")
	bottomRow.Size = UDim2.new(1, 0, 0, 44)
	bottomRow.BackgroundTransparency = 1
	bottomRow.LayoutOrder = 9
	bottomRow.Parent = body

	local cancelBtn = Theme.createButton({
		Name = "CancelExchangeBtn",
		Text = "Tutup",
		Size = UDim2.new(0.24, 0, 1, 0),
		BgColor = Theme.Colors.SurfaceSubtle,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.SemiBold,
		TextSize = 15,
		Radius = 10,
		Parent = bottomRow,
	})
	Theme.addStroke(cancelBtn, Theme.Colors.BorderStrong, 1.2)
	cancelBtn.Activated:Connect(function()
		ExchangeModal.close()
	end)

	local doBtn = Theme.createButton({
		Name = "ConfirmExchangeBtn",
		Text = "TUKAR PECAHAN SEKARANG",
		Size = UDim2.new(0.74, 0, 1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 15,
		Radius = 10,
		Parent = bottomRow,
	})
	doBtn.AutoLocalize = false
	doBtn.TextWrapped = true
	Theme.addPadding(doBtn, 2, 2, 6, 6)
	doBtn.Activated:Connect(function()
		if not doBtn.Active or not activePointId then
			return
		end
		ClientState.requestExchangeCash(activePointId, selectedDenom, selectedBatch)
	end)
	confirmBtn = doBtn

	local function applyExchangeResponsiveLayout()
		local narrow = card.Size.X.Offset < 480
		if narrow then
			batchRow.Size = UDim2.new(1, 0, 0, 98)
			batchPad.PaddingTop = UDim.new(0, 4)
			batchPad.PaddingBottom = UDim.new(0, 4)
			batchPad.PaddingLeft = UDim.new(0, 8)
			batchPad.PaddingRight = UDim.new(0, 8)
			batchTitle.Size = UDim2.new(1, -174, 0, 44)
			batchTitle.Position = UDim2.fromOffset(0, 0)
			plusBtn.AnchorPoint = Vector2.new(1, 0)
			plusBtn.Position = UDim2.new(1, 0, 0, 0)
			batchLbl.AnchorPoint = Vector2.new(1, 0)
			batchLbl.Position = UDim2.new(1, -48, 0, 5)
			batchLbl.Size = UDim2.fromOffset(74, 34)
			minusBtn.AnchorPoint = Vector2.new(1, 0)
			minusBtn.Position = UDim2.new(1, -126, 0, 0)
			for _, rec in ipairs(presetBatchBtns) do
				rec.btn.AnchorPoint = Vector2.new(0, 0)
				rec.btn.Size = UDim2.new(1 / 3, -4, 0, 44)
				rec.btn.Position = UDim2.new((rec.idx - 1) / 3, (rec.idx - 1) * 2, 0, 46)
			end
		else
			batchRow.Size = UDim2.new(1, 0, 0, 48)
			batchPad.PaddingTop = UDim.new(0, 0)
			batchPad.PaddingBottom = UDim.new(0, 0)
			batchPad.PaddingLeft = UDim.new(0, 8)
			batchPad.PaddingRight = UDim.new(0, 5)
			batchTitle.Size = UDim2.new(0, 102, 1, 0)
			batchTitle.Position = UDim2.fromOffset(0, 0)
			minusBtn.AnchorPoint = Vector2.new(0, 0.5)
			minusBtn.Position = UDim2.new(0, 106, 0.5, 0)
			batchLbl.AnchorPoint = Vector2.new(0, 0.5)
			batchLbl.Position = UDim2.new(0, 152, 0.5, 0)
			batchLbl.Size = UDim2.fromOffset(82, 34)
			plusBtn.AnchorPoint = Vector2.new(0, 0.5)
			plusBtn.Position = UDim2.new(0, 236, 0.5, 0)
			for _, rec in ipairs(presetBatchBtns) do
				rec.btn.AnchorPoint = Vector2.new(1, 0.5)
				rec.btn.Size = UDim2.fromOffset(50, 44)
				rec.btn.Position = UDim2.new(1, -(3 - rec.idx) * 55, 0.5, 0)
			end
		end
		if ExchangeModal.isVisible() and activePointId then
			refreshUI()
		end
	end
	applyExchangeResponsiveLayout()
	card:GetPropertyChangedSignal("Size"):Connect(applyExchangeResponsiveLayout)

	ClientState.onStateChanged(function(st)
		if not ExchangeModal.isVisible() or not activePointId then
			isDirty = true
			return
		end
		local sig = computeExchangeSignature(activePointId, st)
		if isDirty or sig ~= lastExchangeSignature then
			refreshUI()
		end
	end)
end

return ExchangeModal
