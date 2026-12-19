--!strict
-- Tampilan lokal printer kasir (Fase 3).
-- Dilengkapi saklar fisik Power Printer (ON/OFF) ber-LED, cetak struk pelanggan,
-- cetak lembaran REKAP HARIAN / KOLEKTIF, CETAK ULANG, dan aksi Foto & Kirim Struk WargaChat.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Customers = require(Shared.Config.CustomersConfig)
local Services = require(Shared.Config.TransactionsConfig)
local Format = require(Shared.FormatUtil)
local IdpelFormat = require(Shared.IdpelFormat)
local ClientState = require(script.Parent.Parent.ClientState)
local Tangan = require(script.Parent.Parent.TanganKasir)

local Printer = {}
type Customer = ClientState.ClientCustomer
export type SpecialMode = "recap" | "reprint" | "phone_order"
export type Device = {
	show: (Customer, string, number?, string) -> (),
	showSpecial: (SpecialMode, string, { [string]: any }, number?) -> (),
	started: (string, number) -> (),
	setPowerOn: (boolean) -> (),
	isPowerOn: () -> boolean,
	setPowerInteractive: (boolean) -> (),
	warnPowerOff: () -> (),
	handOver: (() -> ()) -> (),
	snapPhoto: (() -> ()) -> (),
	view: () -> (CFrame, number, Vector3),
	hide: () -> (),
	press: () -> (),
	pressPower: () -> (),
	destroy: () -> (),
}

local V, CF, A, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local ink, jade, dark = rgb(24, 48, 46), rgb(7, 113, 77), rgb(16, 43, 41)
local shell, paper, gold = rgb(232, 220, 185), rgb(252, 250, 244), rgb(255, 191, 42)
local ledOnCol, ledOffCol, warnCol = rgb(71, 221, 157), rgb(217, 75, 67), rgb(235, 140, 48)
local back, bold, mono = Enum.NormalId.Back, Enum.Font.GothamBlack, Enum.Font.RobotoMono

local function calm(): boolean
	return GuiService.ReducedMotionEnabled or Players.LocalPlayer:GetAttribute("KasirTanpaGerak") == true
end

local function printFace(part: BasePart, w: number, h: number, touch: boolean?, guiName: string?): SurfaceGui
	local ui = Instance.new("SurfaceGui")
	ui.Name = guiName or (if touch then "TombolPrinter" else "Sablon")
	ui.Face = back
	ui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	ui.CanvasSize = Vector2.new(w, h)
	ui.LightInfluence = if touch then 0 else 0.08
	ui.ClipsDescendants = true
	ui.Active = touch == true
	if touch then
		ui.Adornee = part
		ui.ResetOnSpawn = false
		ui.MaxDistance = 30
		ui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	else
		ui.Parent = part
	end
	return ui
end

local function rect(parent: Instance, x: number, y: number, w: number, h: number, color: Color3)
	local f = Instance.new("Frame")
	f.Position, f.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function label(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	text: string,
	color: Color3,
	font: Enum.Font?,
	align: Enum.TextXAlignment?
)
	local l = Instance.new("TextLabel")
	l.Position, l.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	l.BackgroundTransparency = 1
	l.AutoLocalize = false
	l.TextScaled, l.RichText = true, false
	l.Font, l.Text, l.TextColor3 = font or bold, text, color
	if align then
		l.TextXAlignment = align
	end
	l.Parent = parent
	return l
end

local function receipt(sheet: BasePart)
	local ui = printFace(sheet, 600, 640)
	local crop = rect(ui, 0, 0, 600, 640, paper)
	crop.ClipsDescendants = true
	local stripe = rgb(214, 228, 200)
	for _, x in { 7, 579 } do
		for i = 0, 12 do
			local hole = rect(crop, x, 15 + i * 49, 14, 14, rgb(159, 152, 123))
			local edge = Instance.new("UICorner")
			edge.CornerRadius, edge.Parent = UDim.new(0.5, 0), hole
		end
	end

	-- Mode 1: Struk transaksi otentik dot-matrix Surabaya (PLN / PDAM / Token 20 digit / WargaChat / Cetak Ulang)
	local txLayer = rect(crop, 0, 0, 600, 640, paper)
	txLayer.BackgroundTransparency = 1
	local outerBorder = rect(txLayer, 26, 10, 548, 620, rgb(254, 253, 248))
	local obStroke = Instance.new("UIStroke")
	obStroke.Color = rgb(44, 54, 56)
	obStroke.Thickness = 2
	obStroke.Parent = outerBorder

	local function mLabel(
		parent: Instance,
		x: number,
		y: number,
		w: number,
		h: number,
		text: string,
		color: Color3,
		font: Enum.Font?,
		maxSz: number?,
		align: Enum.TextXAlignment?
	): TextLabel
		local l = label(parent, x, y, w, h, text, color, font or mono, align)
		l.TextWrapped = true
		local c = Instance.new("UITextSizeConstraint")
		c.MaxTextSize = maxSz or 18
		c.Parent = l
		return l
	end

	local portalTag = mLabel(outerBorder, 10, 6, 330, 22, "NUSABAYAR/PPOB", rgb(70, 82, 84), mono, 14, Enum.TextXAlignment.Left)
	local stamp = mLabel(outerBorder, 344, 6, 194, 22, "", rgb(156, 54, 24), bold, 14, Enum.TextXAlignment.Right)
	stamp.Visible = false
	local titleLbl = mLabel(outerBorder, 10, 28, 528, 36, "STRUK PEMBAYARAN", ink, bold, 24, Enum.TextXAlignment.Center)
	rect(outerBorder, 10, 66, 528, 2, rgb(44, 54, 56))

	-- Tabel detail 2 kolom monospace meniru layout struk asli PLN & PDAM Kota Surabaya
	local rowL1 = mLabel(outerBorder, 12, 74, 332, 30, "", rgb(12, 24, 26), mono, 21, Enum.TextXAlignment.Left)
	local rowL2 = mLabel(outerBorder, 12, 106, 332, 26, "", ink, mono, 17, Enum.TextXAlignment.Left)
	local rowL3 = mLabel(outerBorder, 12, 134, 332, 26, "", ink, mono, 16, Enum.TextXAlignment.Left)
	local rowL4 = mLabel(outerBorder, 12, 162, 332, 26, "", ink, mono, 16, Enum.TextXAlignment.Left)
	local rowL5 = mLabel(outerBorder, 12, 190, 332, 26, "", rgb(54, 68, 70), mono, 15, Enum.TextXAlignment.Left)
	local rowL6 = mLabel(outerBorder, 12, 218, 332, 26, "", ink, mono, 16, Enum.TextXAlignment.Left)

	local rowR1 = mLabel(outerBorder, 350, 76, 188, 26, "", ink, mono, 16, Enum.TextXAlignment.Left)
	local rowR2 = mLabel(outerBorder, 350, 106, 188, 24, "", rgb(70, 82, 84), mono, 14, Enum.TextXAlignment.Left)
	local rowR3 = mLabel(outerBorder, 350, 130, 188, 26, "", ink, mono, 15, Enum.TextXAlignment.Left)
	local rowR4 = mLabel(outerBorder, 350, 160, 188, 24, "", rgb(70, 82, 84), mono, 14, Enum.TextXAlignment.Left)
	local rowR5 = mLabel(outerBorder, 350, 184, 188, 26, "", ink, mono, 14, Enum.TextXAlignment.Left)
	local rowR6 = mLabel(outerBorder, 350, 216, 188, 26, "", rgb(15, 94, 67), mono, 14, Enum.TextXAlignment.Left)

	local refLine = mLabel(outerBorder, 12, 246, 526, 22, "", rgb(68, 80, 82), mono, 14, Enum.TextXAlignment.Left)
	local validNotice = mLabel(outerBorder, 12, 268, 526, 24, "", rgb(38, 54, 56), bold, 14, Enum.TextXAlignment.Center)

	-- Pita ringkasan biaya (ADMIN + TOTAL BAYAR + TUNAI/QRIS + KEMBALI)
	local sumBand = rect(outerBorder, 10, 296, 528, 76, stripe)
	local adminSub = mLabel(sumBand, 10, 4, 266, 28, "", rgb(38, 78, 68), mono, 17, Enum.TextXAlignment.Left)
	local totalLbl = mLabel(sumBand, 10, 32, 280, 38, "", rgb(12, 24, 26), bold, 26, Enum.TextXAlignment.Left)
	local payLbl = mLabel(sumBand, 294, 8, 224, 28, "", ink, mono, 16, Enum.TextXAlignment.Right)
	local changeLbl = mLabel(sumBand, 294, 38, 224, 28, "", ink, mono, 16, Enum.TextXAlignment.Right)

	-- Kotak STROOM / TOKEN (20 DIGIT) khusus PLN Prabayar
	local tokenBox = rect(outerBorder, 10, 380, 528, 76, rgb(255, 243, 199))
	tokenBox.Visible = false
	local tbStroke = Instance.new("UIStroke")
	tbStroke.Color = rgb(217, 119, 6)
	tbStroke.Thickness = 2
	tbStroke.Parent = tokenBox
	local _tokenTitle = mLabel(tokenBox, 8, 4, 512, 22, "STROOM / TOKEN (20 DIGIT)", rgb(120, 53, 15), bold, 16, Enum.TextXAlignment.Center)
	local tokenVal = mLabel(tokenBox, 8, 26, 512, 42, "", rgb(15, 23, 42), mono, 28, Enum.TextXAlignment.Center)

	-- Footer otentik: TERIMA KASIH, garis titik, TERBILANG, DICETAK DI, VALIDASI
	local footWrap = rect(outerBorder, 0, 392, 548, 212, paper)
	footWrap.BackgroundTransparency = 1
	local footerThanks = mLabel(footWrap, 12, 4, 524, 26, "TERIMA KASIH", ink, bold, 19, Enum.TextXAlignment.Center)
	local footSub = mLabel(footWrap, 12, 28, 524, 22, "Simpan struk ini sebagai arsip pembayaran resmi loket.", rgb(68, 80, 82), mono, 13, Enum.TextXAlignment.Center)
	rect(footWrap, 16, 54, 516, 2, rgb(120, 128, 126))
	local terbilangLbl = mLabel(footWrap, 12, 60, 524, 44, "", ink, mono, 13, Enum.TextXAlignment.Left)
	local printedLbl = mLabel(footWrap, 12, 108, 524, 24, "", rgb(58, 70, 72), mono, 14, Enum.TextXAlignment.Left)
	local validLbl = mLabel(footWrap, 12, 132, 524, 24, "", rgb(58, 70, 72), mono, 14, Enum.TextXAlignment.Left)

	-- Mode 2: Lembaran REKAP HARIAN LOKET / REKAP KOLEKTIF (dot-matrix monospace ala video)
	local recapLayer = rect(crop, 0, 0, 600, 640, paper)
	recapLayer.BackgroundTransparency = 1
	recapLayer.Visible = false
	local rTitle = label(recapLayer, 30, 14, 540, 44, "REKAP HARIAN LOKET", ink)
	local rSub = label(recapLayer, 30, 58, 540, 32, "", rgb(50, 74, 68), mono)
	for i = 0, 24 do
		rect(recapLayer, 36 + i * 21, 98, 12, 3, ink)
		rect(recapLayer, 36 + i * 21, 456, 12, 3, ink)
	end
	local rLines: { TextLabel } = {}
	for i = 1, 7 do
		local ln = label(recapLayer, 34, 108 + (i - 1) * 48, 532, 42, "", ink, mono, Enum.TextXAlignment.Left)
		table.insert(rLines, ln)
	end
	rect(recapLayer, 32, 468, 536, 84, stripe)
	local rGrand = label(recapLayer, 40, 476, 520, 68, "", ink)
	local rFoot = label(recapLayer, 28, 566, 544, 46, "ARSIP PEMBUKUAN LOKET", rgb(48, 72, 66), mono)

	-- Overlay kilatan kamera saat Foto Struk WargaChat
	local flashOverlay = rect(crop, 0, 0, 600, 640, Color3.new(1, 1, 1))
	flashOverlay.BackgroundTransparency = 1
	flashOverlay.ZIndex = 10

	local function loketHeader(): string
		local name = ClientState.getState().loketName
		return if name and name ~= "" then string.upper(name) else "LOKET PPOB KAMPUNG"
	end

	local function populateAuthenticSlip(opts: {
		productId: string,
		prodLabel: string,
		idpel: string,
		customerName: string,
		billCount: number,
		nominalPokok: number,
		loketAdmin: number,
		totalBayar: number,
		tokenStr: string?,
		payText: string,
		changeText: string,
		footThanks: string,
		footNote: string,
		stampText: string?,
		stampColor: Color3?,
		customLoket: string?,
	})
		local dateAttr = workspace:GetAttribute("KampungDate")
		local timeAttr = tostring(workspace:GetAttribute("DayTimeLabel") or "")
		local hhmm = string.match(timeAttr, "(%d%d:%d%d)") or "09:20"
		local rMeta = IdpelFormat.buildReceiptMeta({
			productId = opts.productId,
			idpel = opts.idpel,
			customerName = opts.customerName,
			nominalPokok = opts.nominalPokok,
			loketAdmin = opts.loketAdmin,
			totalBayar = opts.totalBayar,
			loketName = opts.customLoket or loketHeader(),
			dateKey = if typeof(dateAttr) == "string" and dateAttr ~= "" then dateAttr else "2026-12-19",
			timeLabel = hhmm,
			isPrevMonth = false,
		})

		portalTag.Text = rMeta.portalTag
		if opts.stampText and opts.stampText ~= "" then
			stamp.Visible = true
			stamp.Text = opts.stampText
			stamp.TextColor3 = opts.stampColor or rgb(156, 54, 24)
		else
			stamp.Visible = false
		end
		titleLbl.Text = rMeta.title

		if rMeta.isPdam then
			rowL1.Text = string.format("%s : %s / %s", rMeta.idLabel, rMeta.formattedIdpel, rMeta.tarifPdam)
			rowL2.Text = "NAMA      : " .. string.upper(opts.customerName)
			rowL3.Text = "ALAMAT    : " .. rMeta.alamat
			rowL4.Text = "TAGIHAN   : " .. Format.formatRupiah(rMeta.tagihanBlnIni)
			rowL5.Text = "DENDA/ADM : Rp0 / Rp0"
			rowL6.Text = "SUB TOTAL : " .. Format.formatRupiah(rMeta.subTotal)
			rowR1.Text = "BLN/THN : " .. rMeta.blTh
			rowR2.Text = "JATUH TEMPO:"
			rowR3.Text = rMeta.tglJatuhTempo
			rowR4.Text = "STAND METER:"
			rowR5.Text = rMeta.standMeterPdam
			rowR6.Text = "RET: " .. Format.formatRupiah(rMeta.retKebersihan)
		elseif rMeta.isPlnPost or rMeta.isPlnPre then
			rowL1.Text = string.format("%s : %s", rMeta.idLabel, rMeta.formattedIdpel)
			rowL2.Text = "NAMA      : " .. string.upper(opts.customerName)
			rowL3.Text = "TARIF/DAYA: " .. rMeta.tarifDaya
			rowL4.Text = (if rMeta.isPlnPre then "RP TOKEN  : " else "RP TAG PLN: ") .. Format.formatRupiah(rMeta.tagihanBlnIni)
			rowL5.Text = string.format("JUMLAH    : %d %s", math.max(1, opts.billCount), if rMeta.isPlnPre then "TOKEN" else "BULAN")
			rowL6.Text = "SUB TOTAL : " .. Format.formatRupiah(rMeta.subTotal)
			rowR1.Text = "BL/TH   : " .. rMeta.blTh
			if rMeta.isPlnPre then
				rowR2.Text = "JENIS:"
				rowR3.Text = "PRABAYAR / STROOM"
				rowR4.Text = "STATUS:"
				rowR5.Text = "TOKEN TERBIT"
			else
				rowR2.Text = "STAND METER:"
				rowR3.Text = rMeta.standMeterPln
				rowR4.Text = "STATUS:"
				rowR5.Text = "LUNAS"
			end
			rowR6.Text = "CEK: NUSABAYAR"
		else
			rowL1.Text = string.format("%s : %s", rMeta.idLabel, rMeta.formattedIdpel)
			rowL2.Text = "NAMA      : " .. string.upper(opts.customerName)
			rowL3.Text = "LAYANAN   : " .. string.upper(opts.prodLabel)
			rowL4.Text = "TAGIHAN   : " .. Format.formatRupiah(rMeta.tagihanBlnIni)
			rowL5.Text = string.format("JUMLAH    : %d ITEM", math.max(1, opts.billCount))
			rowL6.Text = "SUB TOTAL : " .. Format.formatRupiah(rMeta.subTotal)
			rowR1.Text = "BL/TH   : " .. rMeta.blTh
			rowR2.Text = "PORTAL:"
			rowR3.Text = "NUSABAYAR PPOB"
			rowR4.Text = "STATUS:"
			rowR5.Text = "BERHASIL"
			rowR6.Text = "ASLI"
		end

		refLine.Text = "REF       : " .. rMeta.refCode
		validNotice.Text = rMeta.validityNotice
		adminSub.Text = "ADMIN  : " .. Format.formatRupiah(rMeta.loketAdmin)
		totalLbl.Text = "TOTAL " .. Format.formatRupiah(rMeta.totalBayar)
		payLbl.Text = opts.payText
		changeLbl.Text = opts.changeText

		if opts.tokenStr and opts.tokenStr ~= "" then
			tokenBox.Visible = true
			tokenVal.Text = opts.tokenStr
			footWrap.Position = UDim2.fromOffset(0, 460)
		else
			tokenBox.Visible = false
			footWrap.Position = UDim2.fromOffset(0, 396)
		end

		footerThanks.Text = opts.footThanks
		footSub.Text = opts.footNote
		terbilangLbl.Text = "TERBILANG : " .. rMeta.terbilang
		printedLbl.Text = "DICETAK DI: " .. rMeta.printedAt
		validLbl.Text = "VALIDASI  : " .. rMeta.validationLine
	end

	local function writeCustomer(c: Customer)
		txLayer.Visible = true
		recapLayer.Visible = false
		local o = c.order :: any
		local cfg = Services.Services[Customers.resolveServiceId(o.serviceId)] or Services.Services[o.serviceId]
		local prodLabel = if typeof(o.productName) == "string" and o.productName ~= ""
			then o.productName
			elseif cfg then cfg.shortLabel
			else "PPOB"
		local canonProd = IdpelFormat.canonicalProductId(tostring(o.productId or o.serviceId or ""))
		local totalVal = tonumber(o.totalBill) or 0
		local adminVal = math.max(0, tonumber(o.loketAdmin) or 0)
		local pokokVal = if typeof(o.nominalPokok) == "number" and o.nominalPokok > 0
			then o.nominalPokok
			else math.max(0, totalVal - adminVal)
		local tokenStr = if typeof(o.tokenCode) == "string" and o.tokenCode ~= "" then o.tokenCode else nil
		local qr = string.lower(tostring(o.paymentMethod or "")) == "qris"
		populateAuthenticSlip({
			productId = canonProd,
			prodLabel = prodLabel,
			idpel = tostring(o.idpel or ""),
			customerName = c.displayName,
			billCount = math.max(1, tonumber(o.billCount) or 1),
			nominalPokok = pokokVal,
			loketAdmin = adminVal,
			totalBayar = totalVal,
			tokenStr = tokenStr,
			payText = if qr then "NON-TUNAI (QRIS)" else ("TUNAI " .. Format.formatRupiah(tonumber(o.paidAmount) or 0)),
			changeText = "KEMBALI " .. Format.formatRupiah(if qr then 0 else (tonumber(o.expectedChange) or 0)),
			footThanks = "TERIMA KASIH",
			footNote = "Simpan struk ini sebagai arsip pembayaran resmi loket.",
			customLoket = loketHeader(),
		})
	end

	local function writeSpecial(mode: SpecialMode, data: { [string]: any })
		if mode == "recap" then
			txLayer.Visible = false
			recapLayer.Visible = true
			local recap = if typeof(data.recap) == "table" then data.recap else data
			local kol = if typeof(data.kolektifRecap) == "table" then data.kolektifRecap else data
			local kolItems = if typeof(kol.items) == "table"
				then kol.items
				elseif typeof(kol.kolektifItems) == "table" then kol.kolektifItems
				else nil
			local isKol = (data.mode == "kolektif" or typeof(kol.groupName) == "string" or typeof(kol.kolektifGroupName) == "string")
				and kolItems ~= nil
				and #(kolItems :: { any }) > 0
			rTitle.Text = if isKol then "REKAP KOLEKTIF RT" else "REKAP HARIAN LOKET"
			local subLeft = if typeof(data.loketName) == "string" and data.loketName ~= ""
				then string.upper(data.loketName)
				else loketHeader()
			local dayTag = tostring(
				if isKol then (kol.groupName or kol.kolektifGroupName or "Kolektif RT") else (recap.dayKey or "Hari Ini")
			)
			rSub.Text = string.format("%s - %s", subLeft, dayTag)

			local lines: { string } = {}
			if isKol and kolItems then
				local items = kolItems :: { any }
				for idx = 1, math.min(6, #items) do
					local it = items[idx]
					if typeof(it) == "table" then
						local nm = string.sub(tostring(it.customerName or it.name or ("Warga " .. idx)), 1, 14)
						local tot = Format.formatRupiah(tonumber(it.total or it.totalTagihan or it.amount) or 0)
						table.insert(lines, string.format("%d. %-14s %s", idx, nm, tot))
					end
				end
				if #items > 6 then
					table.insert(lines, string.format("... +%d pelanggan lainnya", #items - 6))
				end
				local grandVal = tonumber(kol.grandTotal or kol.totalTagihan or data.grandTotal) or tonumber(recap.totalNominal) or 0
				rGrand.Text = "GRAND TOTAL " .. Format.formatRupiah(grandVal)
			else
				local txCount = tonumber(recap.txCount) or 0
				local totalNom = tonumber(recap.totalNominal) or 0
				local depCut = tonumber(recap.totalDepositCut) or 0
				local admRev = tonumber(recap.totalAdminRevenue) or 0
				local netProfit = tonumber(recap.totalNetProfit) or 0
				local lossId = tonumber(recap.wrongIdpelLoss) or 0
				local lossCh = tonumber(recap.wrongChangeLoss) or 0
				local totalLoss = lossId + lossCh
				table.insert(lines, string.format("Transaksi   : %d lunas", txCount))
				table.insert(lines, string.format("Total Tagih : %s", Format.formatRupiah(totalNom)))
				table.insert(lines, string.format("Potong Dep  : %s", Format.formatRupiah(depCut)))
				table.insert(lines, string.format("Admin Loket : %s", Format.formatRupiah(admRev)))
				table.insert(lines, string.format("Untung Bersih: %s", Format.formatRupiah(netProfit)))
				if totalLoss > 0 then
					table.insert(lines, string.format("Rugi Salah  : -%s", Format.formatRupiah(totalLoss)))
				else
					table.insert(lines, "Selisih/Rugi: Rp0 (Nihil)")
				end
				table.insert(lines, "Catatan     : Sesuai Kas")
				rGrand.Text = "BERSIH " .. Format.formatRupiah(math.max(0, netProfit - totalLoss))
			end
			for i = 1, #rLines do
				rLines[i].Text = lines[i] or ""
			end
			rFoot.Text = "ARSIP PEMBUKUAN LOKET"
			return
		end

		txLayer.Visible = true
		recapLayer.Visible = false
		local r = if typeof(data.receipt) == "table" then data.receipt else data
		local customLoket = r.loketName or data.loketName
		local rCanonProd = IdpelFormat.canonicalProductId(tostring(r.productId or r.serviceId or ""))
		local totVal = tonumber(r.totalTagihan or r.totalCustomerPay or r.totalBill or r.nominalPokok) or 0
		local admVal = math.max(0, tonumber(r.loketAdmin) or 0)
		local pokokVal = if typeof(r.nominalPokok) == "number" and r.nominalPokok > 0
			then r.nominalPokok
			else math.max(0, totVal - admVal)
		local rTokenStr = if typeof(r.tokenCode) == "string" and r.tokenCode ~= "" then r.tokenCode else nil
		local paidVal = tonumber(r.paidAmount or totVal) or totVal
		local chgVal = tonumber(r.expectedChange or r.change) or 0
		populateAuthenticSlip({
			productId = rCanonProd,
			prodLabel = tostring(r.productLabel or r.productName or r.serviceName or r.productId or "Layanan PPOB"),
			idpel = tostring(r.idpel or r.accountNumber or ""),
			customerName = tostring(r.customerName or r.senderName or r.displayName or "Pelanggan"),
			billCount = math.max(1, tonumber(r.billCount) or 1),
			nominalPokok = pokokVal,
			loketAdmin = admVal,
			totalBayar = totVal,
			tokenStr = rTokenStr,
			payText = if mode == "phone_order" then "WARGACHAT" else ("BAYAR " .. Format.formatRupiah(paidVal)),
			changeText = if mode == "phone_order" then "SIAP FOTO" else ("KEMBALI " .. Format.formatRupiah(chgVal)),
			footThanks = "TERIMA KASIH",
			footNote = if mode == "phone_order" then "Kirim foto bukti struk ini di WargaChat!" else "Salinan resmi NusaBayar PPOB.",
			stampText = if mode == "reprint" then "CETAK ULANG" else "PESANAN CHAT",
			stampColor = if mode == "reprint" then rgb(166, 76, 16) else jade,
			customLoket = if typeof(customLoket) == "string" and customLoket ~= "" then customLoket else loketHeader(),
		})
	end

	return ui, writeCustomer, writeSpecial, flashOverlay
end

function Printer.new(base: CFrame, folder: Folder, press: () -> (), onTogglePower: (() -> ())?): Device
	local machine = Instance.new("Model")
	machine.Name = "PrinterLoket"
	local origin = base * CF(2.65, 0, -1.60)
	local function part(name: string, size: Vector3, frame: CFrame, tint: Color3, mat: Enum.Material?)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, origin * frame, tint
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Material = mat or Enum.Material.SmoothPlastic
		p.CastShadow = false
		p.Parent = machine
		return p
	end

	part("KakiKaret", V(3.19, 0.15, 2.05), CF(0, 0.075, 0), dark)
	local casing = part("RumahPrinter", V(3.46, 0.71, 2.18), CF(0, 0.475, -0.11), shell)
	casing.CastShadow = true
	part("LisAtas", V(3.48, 0.07, 2.2), CF(0, 0.79, -0.11), dark)
	part("Penutup", V(3.42, 0.27, 1.87), CF(0, 0.955, -0.30), shell)
	part("BakKertas", V(3.04, 0.09, 0.87), CF(0, 1.09, -0.25), dark)
	for _, z in { -0.52, 0.065 } do
		local roll = part("RolKaret", V(2.89, 0.26, 0.26), CF(0, 1.16, z), rgb(63, 75, 72))
		roll.Shape = Enum.PartType.Cylinder
	end
	for _, s in { -1, 1 } do
		part("Penjepit", V(0.20, 0.23, 0.76), CF(1.39 * s, 1.2, -0.23), jade)
		for i = 1, 3 do
			part("Gerigi", V(0.13, 0.018, 0.039), CF(1.39 * s, 1.32, -0.47 + i * 0.13), gold)
		end
	end
	for i = 1, 9 do
		part("Ventilasi", V(0.072, 0.012, 0.29), CF(-1.50 + i * 0.119, 1.092, -0.96), dark)
	end

	-- Dasbor depan: kiri atas = LCD status, kiri bawah = saklar fisik Daya (ON/OFF) + LED, kanan = tombol aksi utama.
	local front = CF(0, 0.675, 1.01) * A(math.rad(-46), 0, 0)
	part("Dasbor", V(3.56, 1.32, 0.19), front, dark)
	part("LisKuning", V(3.46, 0.045, 0.012), front * CF(0, 0.605, 0.10), gold)

	local screen = part("LayarPrinter", V(1.48, 0.54, 0.05), front * CF(-0.91, 0.27, 0.12), rgb(28, 64, 57))
	local lcd = printFace(screen, 355, 134)
	local status = label(lcd, 10, 8, 335, 50, "MESIN MATI", rgb(255, 198, 168))
	local price = label(lcd, 10, 62, 335, 56, "Tekan Saklar", paper)
	local track = rect(lcd, 8, 122, 0, 8, gold)

	-- Saklar Daya fisik (kiri bawah dasbor, target sentuh >= 111x44 px di HP Galaxy A16)
	local pwrSocket = front * CF(-0.91, -0.32, 0.13)
	part("DudukanDayaPrinter", V(1.52, 0.60, 0.095), pwrSocket, rgb(6, 24, 24))
	local pwrRestOffset = CF(0, 0, 0.105)
	local powerKey = part("SaklarDayaPrinter", V(1.42, 0.54, 0.13), pwrSocket * pwrRestOffset, rgb(120, 38, 34))
	powerKey.CanQuery = true
	local powerLed = part(
		"LampuDayaPrinter",
		V(0.03, 0.11, 0.11),
		front * CF(-1.58, 0.50, 0.12) * A(0, math.pi / 2, 0),
		ledOffCol,
		Enum.Material.Neon
	)
	powerLed.Shape = Enum.PartType.Cylinder

	local pwrGui = printFace(powerKey, 340, 130, true, "PowerPrinterGui")
	pwrGui.Enabled = true
	pwrGui.Active = false
	powerKey.CanQuery = false
	local pwrBtn = Instance.new("TextButton")
	pwrBtn.Name = "PrinterPowerBtn"
	pwrBtn.Size = UDim2.fromScale(1, 1)
	pwrBtn.AutoButtonColor = false
	pwrBtn.BackgroundColor3 = rgb(120, 38, 34)
	pwrBtn.BorderSizePixel = 0
	pwrBtn.Text = ""
	pwrBtn.AutoLocalize = false
	pwrBtn.Parent = pwrGui
	local pwrStroke = Instance.new("UIStroke")
	pwrStroke.Color = gold
	pwrStroke.Thickness = 4
	pwrStroke.Parent = pwrBtn
	local pwrDot = rect(pwrBtn, 16, 44, 42, 42, ledOffCol)
	local pwrDotCorner = Instance.new("UICorner")
	pwrDotCorner.CornerRadius = UDim.new(0.5, 0)
	pwrDotCorner.Parent = pwrDot
	local pwrLabel = label(pwrBtn, 68, 12, 260, 106, "SAKLAR: MATI", paper)

	-- Tombol aksi utama kanan (CETAK / SERAHKAN / FOTO & KIRIM / SIMPAN)
	local socket = front * CF(0.77, -0.02, 0.135)
	part("DudukanTombol", V(1.79, 1.04, 0.095), socket, rgb(4, 27, 26))
	local key = part("TekanCetak", V(1.70, 0.92, 0.14), socket * CF(0, 0, 0.12), jade)
	key.CanQuery = true

	-- Sablon putih dua warna tetap terlihat dari kursi ketika tombol belum aktif.
	local standby = printFace(key, 400, 210)
	rect(standby, 147, 24, 106, 38, paper)
	rect(standby, 112, 71, 176, 75, paper)
	rect(standby, 247, 83, 25, 16, jade)
	rect(standby, 135, 109, 130, 51, jade)
	rect(standby, 145, 119, 110, 66, gold)
	for y = 133, 163, 15 do
		rect(standby, 159, y, 82, 6, dark)
	end

	local pad = printFace(key, 400, 210, true, "TombolPrinter")
	local button = Instance.new("TextButton")
	button.Name = "ReceiptPrimaryBtn"
	button.Size = UDim2.fromScale(1, 1)
	button.AutoButtonColor = false
	button.BackgroundColor3 = jade
	button.BorderSizePixel = 0
	button.Text = ""
	button.AutoLocalize = false
	button.Parent = pad
	local caption = label(button, 14, 16, 372, 162, "CETAK", paper)
	local rule = rect(button, 14, 186, 372, 8, gold)

	local exit = origin * CF(0, 1.16, -0.21) * A(math.rad(-39), 0, 0)
	local sheet = part("StrukPelanggan", V(2.58, 0.1, 0.021), CF(0, 1, -0.21), paper)
	local surface, writeCustomer, writeSpecial, flashOverlay = receipt(sheet)

	local state, customer, lastText = "", "", ""
	local specialMode: SpecialMode? = nil
	local powerOn = false
	local warnPowerUntil = 0
	local startedAt, seconds, feed = 0, 2, 0
	local fxId, fxStamp, fxTime = "", 0, 0
	local push, pwrPush, passing, flashStamp = -1, -1, -1, -1
	local pending: (() -> ())? = nil

	local function refreshPowerVisual(now: number)
		local warning = (not powerOn) and (now < warnPowerUntil)
		if powerOn then
			powerLed.Color = ledOnCol
			powerKey.Color = jade
			pwrBtn.BackgroundColor3 = jade
			pwrDot.BackgroundColor3 = ledOnCol
			pwrLabel.Text = "SAKLAR: HIDUP"
			pwrLabel.TextColor3 = paper
			pwrStroke.Color = gold
			screen.Color = rgb(28, 64, 57)
		else
			local blink = warning and (not calm()) and (math.sin(now * 16) > 0)
			powerLed.Color = if blink then gold else ledOffCol
			powerKey.Color = if blink then warnCol else rgb(120, 38, 34)
			pwrBtn.BackgroundColor3 = powerKey.Color
			pwrDot.BackgroundColor3 = powerLed.Color
			pwrLabel.Text = if warning then "HIDUPKAN!" else "SAKLAR: MATI"
			pwrLabel.TextColor3 = if blink then dark else paper
			pwrStroke.Color = if blink then paper else gold
			screen.Color = rgb(16, 32, 30)
		end
		if not powerOn and (state == "" or state == "READY_TO_PRINT") then
			status.Text = if warning then "HIDUPKAN!" else "MESIN MATI"
			status.TextColor3 = if warning then gold else rgb(255, 178, 152)
			if state == "" then
				price.Text = "Tekan Saklar"
			end
		elseif powerOn and state == "" then
			status.Text = "MESIN HIDUP"
			status.TextColor3 = rgb(184, 255, 181)
			price.Text = "SIAP CETAK"
		end
		machine:SetAttribute("PrinterPowerOn", powerOn)
	end

	local function paperAt(fraction: number)
		local lines = math.max(5, math.floor(640 * fraction))
		local height = lines * 2.74 / 640
		surface.CanvasSize = Vector2.new(600, lines)
		sheet.Size = V(2.58, height, 0.021)
		sheet.CFrame = exit * CF(0, height / 2, 0)
		sheet.Transparency = 0
		surface.Enabled = true
	end

	local function idle()
		if GuiService.SelectedObject == button then
			GuiService.SelectedObject = nil
		end
		state, customer, lastText, passing, pending = "", "", "", -1, nil
		specialMode = nil
		surface.Enabled, pad.Enabled = false, false
		standby.Enabled = true
		sheet.Transparency = 1
		key.Color = jade
		track.Size = UDim2.fromOffset(0, 8)
		track.Visible = false
		refreshPowerVisual(os.clock())
	end
	idle()
	machine.Parent = folder

	local function applyActionButton(stateName: string, taps: string)
		standby.Enabled = false
		pad.Enabled = true
		pwrGui.Enabled = true
		pwrGui.Active = true
		powerKey.CanQuery = true
		button.Active = stateName ~= "PRINTING_RECEIPT"
		local tint = jade
		local fg = paper
		status.TextColor3 = rgb(184, 255, 181)

		if stateName == "READY_HANDOVER" then
			paperAt(1)
			status.Text, caption.Text = "LUNAS", "SERAHKAN"
			tint, fg = gold, dark
		elseif stateName == "READY_PHOTO" then
			paperAt(1)
			status.Text, caption.Text = "STRUK SIAP", "FOTO &\nKIRIM"
			tint, fg = gold, dark
		elseif stateName == "RECAP_DONE" or stateName == "REPRINT_DONE" then
			paperAt(1)
			status.Text = if stateName == "RECAP_DONE" then "REKAP SIAP" else "SALINAN"
			caption.Text = "SIMPAN &\nKEMBALI"
			tint, fg = gold, dark
		elseif stateName == "PRINTING_RECEIPT" then
			status.Text, caption.Text = "MENCETAK", "TUNGGU"
			tint = rgb(52, 80, 74)
		elseif stateName == "PRINTER_JAMMED" then
			paperAt(0.21)
			sheet.CFrame *= A(0, 0, 0.12)
			status.Text, caption.Text = "MACET" .. taps, "TARIK\nKERTAS"
			status.TextColor3 = rgb(255, 178, 152)
			tint = rgb(185, 56, 34)
		else
			sheet.Transparency, surface.Enabled = 1, false
			if not powerOn then
				status.Text = "MESIN MATI"
				status.TextColor3 = rgb(255, 178, 152)
				caption.Text = "CETAK\n(MATI)"
				tint = rgb(94, 70, 56)
			else
				status.Text, caption.Text = "SIAP", "CETAK"
			end
		end
		track.Visible = stateName == "PRINTING_RECEIPT"
		button.BackgroundColor3, key.Color, caption.TextColor3 = tint, tint, fg
		rule.BackgroundColor3 = if tint == gold then dark else gold
	end

	local function show(c: Customer, incoming: string, hint: number?, taps: string)
		local fresh = state ~= incoming or c.id ~= customer or specialMode ~= nil
		specialMode = nil
		if fresh then
			passing, pending, feed = -1, nil, 0
			state, customer = incoming, c.id
			writeCustomer(c)
			price.Text = Format.formatRupiah(c.order.totalBill)
			startedAt = os.clock()
			seconds = 2
		end
		if state == "PRINTING_RECEIPT" then
			if fxId == c.id then
				startedAt, seconds = fxStamp, fxTime
			elseif hint and hint > 0 then
				seconds = hint
			end
		end
		local token = state .. taps .. tostring(powerOn)
		if token == lastText and not fresh then
			return
		end
		lastText = token
		applyActionButton(state, taps)
	end

	local function showSpecial(mode: SpecialMode, incoming: string, data: { [string]: any }, durationHint: number?)
		local keyId = mode .. ":" .. tostring(data.orderId or data.txId or data.mode or "default")
		local fresh = specialMode ~= mode or state ~= incoming or customer ~= keyId
		specialMode = mode
		writeSpecial(mode, data)
		if fresh then
			passing, pending, feed = -1, nil, 0
			state, customer = incoming, keyId
			if mode == "recap" then
				price.Text = "REKAP LOKET"
			elseif mode == "reprint" then
				price.Text = "CETAK ULANG"
			else
				price.Text = "WARGACHAT"
			end
			startedAt = os.clock()
			seconds = math.max(0.45, durationHint or 1.35)
		end
		lastText = state .. "|" .. keyId .. "|" .. tostring(powerOn)
		applyActionButton(state, "")
	end

	local function handTime()
		if passing < 0 then
			return 0
		end
		if RunService:IsStudio() and typeof(Players.LocalPlayer:GetAttribute("_StudioTanganFreezeU")) == "number" then
			return 1
		end
		local t = math.clamp((os.clock() - passing) / 0.44, 0, 1)
		return t * t * (3 - 2 * t)
	end

	local function view(): (CFrame, number, Vector3)
		local t = if passing >= 0 and not calm() then handTime() else 0
		local cam = workspace.CurrentCamera
		local ratio = if cam then cam.ViewportSize.X / math.max(1, cam.ViewportSize.Y) else 2
		local baseAim = base * V(2.65, 1.66, -1.75)
		local baseEye = base * V(2.65, 5.42, 2.70)
		local baseCF = CFrame.lookAt(baseEye, baseAim)
		local baseFov = math.max(48, math.deg(2 * math.atan(0.41 / math.max(0.46, ratio))))
		if t <= 0 then
			return baseCF, baseFov, baseAim
		end
		local handCF, handFov, handAim = Tangan.getHandoverView(ratio)
		if handCF and handFov and handAim then
			return baseCF:Lerp(handCF, t), baseFov + (handFov - baseFov) * t, baseAim:Lerp(handAim, t)
		end
		local aim = baseAim:Lerp(base * V(-0.02, 0.96, -3.95), t)
		local eye = baseEye:Lerp(base * V(0.24, 2.12, -0.65), t)
		local fallbackFov = if ratio < 1.65 then 65 else 60
		return CFrame.lookAt(eye, aim), baseFov + (fallbackFov - baseFov) * t, aim
	end

	local click = button.Activated:Connect(press)
	local pwrClick = pwrBtn.Activated:Connect(function()
		if not pwrGui.Active or GuiService.MenuIsOpen or Players.LocalPlayer:GetAttribute("KasirTahap") == nil then
			return
		end
		if not calm() then
			pwrPush = os.clock()
			Tangan.pressPrinter(powerKey.CFrame)
		end
		if onTogglePower then
			onTogglePower()
		end
	end)
	local shortcut = Input.InputBegan:Connect(function(input, blocked)
		if state == "" or blocked or Input:GetFocusedTextBox() or GuiService.MenuIsOpen then
			return
		end
		if input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonA then
			press()
		elseif input.KeyCode == Enum.KeyCode.P then
			if onTogglePower then
				if not calm() then
					pwrPush = os.clock()
					Tangan.pressPrinter(powerKey.CFrame)
				end
				onTogglePower()
			end
		end
	end)

	local frame = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if push >= 0 then
			local span = math.clamp((now - push) / 0.16, 0, 1)
			key.CFrame = origin * socket * CF(0, 0, 0.12 - 0.069 * math.sin(span * math.pi))
			if span >= 1 then
				push = -1
			end
		end
		if pwrPush >= 0 then
			local span = math.clamp((now - pwrPush) / 0.16, 0, 1)
			powerKey.CFrame = origin * pwrSocket * CF(0, 0, 0.105 - 0.055 * math.sin(span * math.pi))
			if span >= 1 then
				pwrPush = -1
				powerKey.CFrame = origin * pwrSocket * pwrRestOffset
			end
		end
		if flashStamp >= 0 then
			local span = math.clamp((now - flashStamp) / 0.28, 0, 1)
			flashOverlay.BackgroundTransparency = 0.12 + 0.88 * span
			if span >= 1 then
				flashStamp = -1
				flashOverlay.BackgroundTransparency = 1
			end
		end
		if not powerOn and now < warnPowerUntil then
			refreshPowerVisual(now)
		end
		if state == "PRINTING_RECEIPT" then
			local step = math.clamp(math.floor((now - startedAt) / math.max(0.1, seconds) * 42), 1, 41)
			if step ~= feed then
				feed = step
				paperAt(step / 42)
				track.Size = UDim2.fromOffset(math.floor(339 * step / 42), 8)
			end
		elseif
			passing >= 0
			and now - passing > 1.85
			and not (RunService:IsStudio() and typeof(Players.LocalPlayer:GetAttribute("_StudioTanganFreezeU")) == "number")
		then
			passing = -1
			pending = nil
			paperAt(1)
		end
	end)

	return {
		show = show,
		showSpecial = showSpecial,
		view = view,
		hide = idle,
		started = function(id, duration)
			fxId, fxStamp, fxTime = id, os.clock(), math.max(0.10, duration)
			if customer == id or specialMode == "phone_order" then
				startedAt, seconds = fxStamp, fxTime
			end
		end,
		setPowerOn = function(isOn: boolean)
			local changed = powerOn ~= isOn
			powerOn = isOn
			if isOn then
				warnPowerUntil = 0
			end
			refreshPowerVisual(os.clock())
			if changed and state ~= "" then
				applyActionButton(state, "")
			end
		end,
		isPowerOn = function(): boolean
			return powerOn
		end,
		setPowerInteractive = function(enabled: boolean)
			pwrGui.Enabled = true
			pwrGui.Active = enabled
			pwrBtn.Active = enabled
			powerKey.CanQuery = enabled
		end,
		warnPowerOff = function()
			warnPowerUntil = os.clock() + 1.4
			refreshPowerVisual(os.clock())
		end,
		press = function()
			if not calm() then
				push = os.clock()
				Tangan.pressPrinter(key.CFrame)
			end
		end,
		pressPower = function()
			if not calm() then
				pwrPush = os.clock()
				Tangan.pressPrinter(powerKey.CFrame)
			end
		end,
		handOver = function(done)
			if calm() then
				done()
			else
				local stamp = os.clock()
				passing, pending = stamp, done
				Tangan.handReceipt(sheet, exit * CF(0, 1.37, 0), customer, function()
					local emit = pending
					if passing == stamp and emit then
						passing, pending = -1, nil
						emit()
					end
				end)
			end
		end,
		snapPhoto = function(done)
			if calm() then
				done()
			else
				Tangan.snapReceiptPhoto(sheet.CFrame, function()
					flashStamp = os.clock()
				end, done)
			end
		end,
		destroy = function()
			frame:Disconnect()
			shortcut:Disconnect()
			click:Disconnect()
			pwrClick:Disconnect()
			if GuiService.SelectedObject and (GuiService.SelectedObject:IsDescendantOf(pad) or GuiService.SelectedObject:IsDescendantOf(pwrGui)) then
				GuiService.SelectedObject = nil
			end
			pad:Destroy()
			pwrGui:Destroy()
			machine:Destroy()
		end,
	}
end

return Printer
