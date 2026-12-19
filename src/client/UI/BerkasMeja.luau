--!strict
-- BerkasMeja.luau
-- Menghadirkan dua objek fisik diegetik di meja kasir:
--   1. BukuPanduanLoket ("Buku Catatan Paman Hendra") di sudut kiri-depan meja, bisa dibuka
--      kapan saja saat berdiri (ProximityPrompt) maupun saat duduk (klik langsung / tombol).
--   2. BerkasPelanggan 3D yang ditaruh warga di meja saat mengurus pembayaran:
--      kertas_rapi, kertas_coretan (dengan goresan tinta ambigu 1/7 atau 0/6),
--      struk_lecek bulan lalu (tanpa nominal bulan ini), kartu_resmi (Listrik/BPJS/PDAM),
--      serta varian lisan (ucapan warga yang memudar setelah beberapa detik + Minta Sebut Ulang).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CustomersConfig = require(ReplicatedStorage.Shared.Config.CustomersConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local IdpelFormat = require(ReplicatedStorage.Shared.IdpelFormat)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local TransactionsConfig = require(ReplicatedStorage.Shared.Config.TransactionsConfig)
local Audio = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Tangan = require(script.Parent.Parent.TanganKasir)
local Theme = require(script.Parent.Theme)

local BerkasMeja = {}

export type MediaType = "kertas_rapi" | "kertas_coretan" | "struk_lecek" | "kartu_resmi" | "lisan"

local v = Vector3.new
local cf = CFrame.new
local ang = CFrame.Angles
local hex = Color3.fromHex
local localPlayer = Players.LocalPlayer

local LISAN_PERSISTENT = true -- Dikte lisan tetap tampil selama menunggu input pemain (tidak memudar/hilang sendiri)
local LISAN_FRESH_DURATION = 18
local LISAN_CLARIFIED_DURATION = 99999

local NATURAL_PRODUCT_FALLBACK: { [string]: string } = {
	pln_prepaid = "Token Listrik",
	token_listrik = "Token Listrik",
	pln_token = "Token Listrik",
	pln_postpaid = "Tagihan Listrik",
	tagihan_pln = "Tagihan Listrik",
	pdam_kota = "Air PDAM Surabaya",
	pdam = "Air PDAM Surabaya",
	pdam_kab = "Air PDAM Kab. Malang",
	bpjs = "Iuran BPJS Kesehatan",
	wifi = "WiFi IndiRumah",
	pulsa = "Pulsa HP",
	topup_ewallet = "Isi Dompet Digital",
	ewallet = "Isi Dompet Digital",
	transfer_bank = "Transfer Bank",
	paket_cod = "Transfer Bank",
	kolektif = "Tagihan Kolektif RT",
	cicilan = "Angsuran Motor",
	pbb = "Pajak PBB Kab. Malang",
}

type MountedDeskItems = {
	base: CFrame,
	folder: Folder,
	counterIndex: number,
	bookModel: Model,
	bookCover: Part,
	bookPrompt: ProximityPrompt,
	bookTouchGui: SurfaceGui,
	bookTouchBtn: TextButton,
	docModel: Model,
	docSheet: Part,
	docTouchGui: SurfaceGui,
	docTouchBtn: TextButton,
	docSurfaceGui: SurfaceGui,
	docRoot: Frame,
	creaseLeft: Part,
	creaseRight: Part,
	dogEar: Part,
	conns: { RBXScriptConnection },
	cleanup: () -> (),
}

local mounted: MountedDeskItems? = nil
local seatedMode = false
local currentCustomer: ClientState.ClientCustomer? = nil
local currentMediaType: MediaType = "kertas_rapi"
local clarifiedOverrideByCustomer: { [string]: { clarified: boolean, clarifyLine: string?, cleanIdpel: string?, seq: number, dismissed: boolean } } = {}
local lisanSpokenAtByCustomer: { [string]: { startAt: number, duration: number } } = {}
local clarifySeqCounter = 0
local lastRenderSignature = ""

local onDocClickedCallback: (() -> ())? = nil
local onBookOpenedCallback: (() -> ())? = nil
local onStateUpdatedCallback: (() -> ())? = nil
local initialized = false
local lastAskAt = 0

local function openBukuManualUI(sectionId: string?)
	local uiFolder = script.Parent
	local mod = uiFolder:FindFirstChild("BukuManualUI")
	if mod and mod:IsA("ModuleScript") then
		local ok, buku = pcall(require, mod)
		if ok and typeof(buku) == "table" and typeof((buku :: any).open) == "function" then
			pcall((buku :: any).open, sectionId)
			if onBookOpenedCallback then
				onBookOpenedCallback()
			end
			return
		end
	end
end

function BerkasMeja.openManualBook(sectionId: string?)
	Audio.play("sfx_ui_click")
	if seatedMode and mounted and mounted.bookCover.Parent then
		Tangan.touchDeskItem(mounted.bookCover.CFrame, true)
	end
	openBukuManualUI(sectionId)
end

function BerkasMeja.onDocumentClicked(cb: (() -> ())?)
	onDocClickedCallback = cb
end

function BerkasMeja.onBookOpened(cb: (() -> ())?)
	onBookOpenedCallback = cb
end

function BerkasMeja.onStateUpdated(cb: (() -> ())?)
	onStateUpdatedCallback = cb
end

local function groupDigits(raw: string): { string }
	local clean = string.gsub(raw, "%D", "")
	local chars: { string } = {}
	for i = 1, #clean do
		table.insert(chars, string.sub(clean, i, i))
	end
	return chars
end

local function formatSpacedIdpel(raw: string, productId: string?): string
	if typeof(productId) == "string" and productId ~= "" then
		return IdpelFormat.formatForDisplay(productId, raw)
	end
	return IdpelFormat.formatForDisplay(nil, raw)
end

local function extractMeta(c: ClientState.ClientCustomer): { [string]: any }
	local anyCust = c :: any
	local meta = if typeof(anyCust.ppobMeta) == "table" then anyCust.ppobMeta else {}
	local ov = clarifiedOverrideByCustomer[c.id]

	local rawMedia = tostring(meta.mediaType or "kertas_rapi")
	local media: MediaType = if rawMedia == "kertas_coretan"
			or rawMedia == "struk_lecek"
			or rawMedia == "kartu_resmi"
			or rawMedia == "lisan"
		then (rawMedia :: MediaType)
		else "kertas_rapi"

	local svcId = tostring(meta.productId or CustomersConfig.resolveServiceId(c.order.serviceId) or c.order.serviceId)
	local svcCfg = TransactionsConfig.Services[svcId] or TransactionsConfig.Services[c.order.serviceId]
	local naturalLabel = if typeof(meta.productNaturalLabel) == "string" and meta.productNaturalLabel ~= ""
		then meta.productNaturalLabel
		elseif NATURAL_PRODUCT_FALLBACK[svcId] then NATURAL_PRODUCT_FALLBACK[svcId]
		elseif svcCfg and typeof(svcCfg.displayName) == "string" then svcCfg.displayName
		else "Tagihan Warga"

	local idpel = if ov and typeof(ov.cleanIdpel) == "string" and ov.cleanIdpel ~= ""
		then ov.cleanIdpel
		else tostring(c.order.idpel or "")

	local clarified = (meta.clarified == true) or (ov ~= nil and ov.clarified == true)
	local clarifyLine = if ov and typeof(ov.clarifyLine) == "string" and ov.clarifyLine ~= ""
		then ov.clarifyLine
		elseif typeof(meta.clarifyLine) == "string" and meta.clarifyLine ~= "" then meta.clarifyLine
		else string.format("Nomor saya %s ya, untuk %s.", formatSpacedIdpel(idpel, svcId), naturalLabel)

	local spokenIntro = if typeof(meta.spokenIntro) == "string" and meta.spokenIntro ~= ""
		then meta.spokenIntro
		else string.format("Tolong %s ke nomor %s ya.", string.lower(naturalLabel), formatSpacedIdpel(idpel, svcId))

	local writtenName: string? = nil
	if typeof(meta.writtenName) == "string" and meta.writtenName ~= "" then
		writtenName = meta.writtenName
	elseif media == "struk_lecek" or media == "kartu_resmi" then
		writtenName = c.displayName
	elseif meta.ppobMeta == nil and anyCust.ppobMeta == nil then
		-- Fallback aman bila data ppobMeta belum disisipkan server
		writtenName = c.displayName
	end

	return {
		mediaType = media,
		productId = svcId,
		productNaturalLabel = naturalLabel,
		writtenName = writtenName,
		idpel = idpel,
		ambiguousIndex = if typeof(meta.ambiguousIndex) == "number" then math.floor(meta.ambiguousIndex) else nil,
		ambiguousPair = if typeof(meta.ambiguousPair) == "string" then meta.ambiguousPair else nil,
		clarified = clarified,
		spokenIntro = spokenIntro,
		clarifyLine = clarifyLine,
		transferBankCode = if typeof(meta.transferBankCode) == "string" then meta.transferBankCode else nil,
		transferCity = if typeof(meta.transferCity) == "string" then meta.transferCity else nil,
		transferNote = if typeof(meta.transferNote) == "string" then meta.transferNote else nil,
		transferAmount = if typeof(meta.transferAmount) == "number" then meta.transferAmount else nil,
		paperSeed = tonumber(meta.paperSeed) or 107,
		bpjsVaNumber = if typeof(meta.bpjsVaNumber) == "string" then meta.bpjsVaNumber else nil,
		prefersVa = meta.prefersVa == true,
		operatorName = if typeof(meta.operatorName) == "string" then meta.operatorName else nil,
		spokenOperatorName = if typeof(meta.spokenOperatorName) == "string" then meta.spokenOperatorName else nil,
		operatorMismatch = meta.operatorMismatch == true,
	}
end

-- Elemen write-by-code: garis bawah pulpen ganda miring, lingkaran oval asimetris, dan panah garis tangan.
local function drawDoublePenUnderline(parent: Instance, x: number, y: number, w: number, col: Color3)
	for i, rot in { -1.5, 0.85 } do
		local ln = Instance.new("Frame")
		ln.Position = UDim2.fromOffset(x + (i - 1) * 4, y + (i - 1) * 4)
		ln.Size = UDim2.fromOffset(w - (i - 1) * 12, 2)
		ln.Rotation = rot
		ln.BackgroundColor3 = col
		ln.BorderSizePixel = 0
		ln.Parent = parent
	end
end

local function drawHandOval(parent: Instance, x: number, y: number, w: number, h: number, col: Color3)
	for _, sp in { { dx = 0, dy = 0, dw = 0, dh = 0, rot = -2.4 }, { dx = 2, dy = 1, dw = -3, dh = -2, rot = 1.9 } } do
		local ov = Instance.new("Frame")
		ov.Position = UDim2.fromOffset(x + sp.dx, y + sp.dy)
		ov.Size = UDim2.fromOffset(w + sp.dw, h + sp.dh)
		ov.Rotation = sp.rot
		ov.BackgroundTransparency = 1
		ov.Parent = parent
		local oc = Instance.new("UICorner")
		oc.CornerRadius = UDim.new(0.5, 0)
		oc.Parent = ov
		local os = Instance.new("UIStroke")
		os.Color = col
		os.Thickness = 2
		os.Transparency = 0.14
		os.Parent = ov
	end
end

local function drawHandArrow(parent: Instance, x: number, y: number, len: number, rotDeg: number, col: Color3)
	local holder = Instance.new("Frame")
	holder.Position = UDim2.fromOffset(x, y)
	holder.Size = UDim2.fromOffset(len, 18)
	holder.Rotation = rotDeg
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	local shaft = Instance.new("Frame")
	shaft.Position = UDim2.fromOffset(0, 8)
	shaft.Size = UDim2.fromOffset(len - 4, 3)
	shaft.Rotation = -1.2
	shaft.BackgroundColor3 = col
	shaft.BorderSizePixel = 0
	shaft.Parent = holder

	for _, tipRot in { -32, 28 } do
		local tip = Instance.new("Frame")
		tip.AnchorPoint = Vector2.new(1, 0.5)
		tip.Position = UDim2.fromOffset(len, 9)
		tip.Size = UDim2.fromOffset(12, 3)
		tip.Rotation = tipRot
		tip.BackgroundColor3 = col
		tip.BorderSizePixel = 0
		tip.Parent = holder
	end
end

-- Menggambar satu digit tulisan tangan yang sengaja ambigu (mis. antara '1' dan '7', atau '0' dan '6')
-- memakai garis tinta geometris agar tampak alami seperti coretan pulpen warga yang terburu-buru.
local function drawAmbiguousGlyph(parent: Instance, trueDigit: string, pairDigit: string?, inkCol: Color3)
	local box = Instance.new("Frame")
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundTransparency = 1
	box.Parent = parent

	-- Noda tinta / coretan samar supaya langsung kelihatan beda dan perlu ditanyakan ke pelanggan
	local smudge = Instance.new("Frame")
	smudge.AnchorPoint = Vector2.new(0.5, 0.5)
	smudge.Position = UDim2.fromScale(0.50, 0.52)
	smudge.Size = UDim2.fromScale(0.94, 0.78)
	smudge.BackgroundColor3 = hex("C9AE82")
	smudge.BackgroundTransparency = 0.22
	smudge.BorderSizePixel = 0
	smudge.ZIndex = 1
	smudge.Parent = box
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(1, 0)
	sc.Parent = smudge
	local ss = Instance.new("UIStroke")
	ss.Color = hex("8A6236")
	ss.Thickness = 1.5
	ss.Transparency = 0.35
	ss.Parent = smudge

	local function strokeSeg(cx: number, cy: number, w: number, h: number, rotDeg: number, tr: number?)
		local seg = Instance.new("Frame")
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Position = UDim2.fromScale(cx, cy)
		seg.Size = UDim2.new(w, 0, h, 0)
		seg.Rotation = rotDeg
		seg.BackgroundColor3 = inkCol
		seg.BackgroundTransparency = tr or 0.1
		seg.BorderSizePixel = 0
		seg.ZIndex = 2
		seg.Parent = box
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0.5, 0)
		cr.Parent = seg
	end

	local pair = tostring(pairDigit or "")
	if (trueDigit == "1" or trueDigit == "7") and (pair == "7" or pair == "1" or pair == "") then
		-- Tumpukan batang tegak '1' + garis atas miring samar + coretan silang agar tidak terbaca sebagai '7' rapi
		strokeSeg(0.50, 0.52, 0.15, 0.66, 6, 0.08)
		strokeSeg(0.42, 0.23, 0.46, 0.09, -15, 0.32)
		strokeSeg(0.52, 0.46, 0.52, 0.08, -28, 0.36)
		strokeSeg(0.48, 0.60, 0.44, 0.07, 19, 0.40)
	elseif (trueDigit == "0" or trueDigit == "6") and (pair == "6" or pair == "0" or pair == "") then
		-- Lingkaran bawah dengan ekor atas setengah terbuka (mirip 0 sekaligus 6)
		strokeSeg(0.30, 0.50, 0.12, 0.56, 10)
		strokeSeg(0.50, 0.78, 0.44, 0.11, 0)
		strokeSeg(0.70, 0.60, 0.12, 0.40, -8)
		strokeSeg(0.52, 0.46, 0.40, 0.10, 8)
		strokeSeg(0.52, 0.22, 0.34, 0.09, -22)
	else
		-- Goresan ganda miring umum antara dua angka mirip (mis. 3/8 atau 5/6)
		strokeSeg(0.50, 0.22, 0.48, 0.10, -4)
		strokeSeg(0.50, 0.50, 0.42, 0.10, 6)
		strokeSeg(0.50, 0.78, 0.48, 0.10, -3)
		strokeSeg(0.68, 0.36, 0.12, 0.32, 8)
		strokeSeg(0.68, 0.64, 0.12, 0.32, -8)
		strokeSeg(0.32, 0.52, 0.10, 0.44, 14)
	end

	-- Tanda tanya merah kecil agar pemain langsung sadar angka ini samar dan bisa ditanyakan
	local qLbl = Instance.new("TextLabel")
	qLbl.Name = "AmbiguousMark"
	qLbl.Position = UDim2.fromScale(0.52, -0.10)
	qLbl.Size = UDim2.fromScale(0.55, 0.36)
	qLbl.BackgroundTransparency = 1
	qLbl.AutoLocalize = false
	qLbl.Font = Enum.Font.GothamBlack
	qLbl.TextScaled = true
	qLbl.TextColor3 = hex("B91C1C")
	qLbl.Text = "?"
	qLbl.ZIndex = 4
	qLbl.Parent = box
end

local function renderDigitsRow(
	parent: Instance,
	posY: number,
	heightPx: number,
	idpel: string,
	ambiguousIdx: number?,
	ambiguousPair: string?,
	clarified: boolean,
	inkCol: Color3,
	font: Enum.Font,
	productId: string?
)
	local formatted = IdpelFormat.formatForDisplay(productId, idpel)
	local tokens: { { ch: string, digitIdx: number? } } = {}
	local digitCursor = 0
	for i = 1, #formatted do
		local ch = string.sub(formatted, i, i)
		if string.match(ch, "%d") then
			digitCursor += 1
			table.insert(tokens, { ch = ch, digitIdx = digitCursor })
		else
			table.insert(tokens, { ch = ch, digitIdx = nil })
		end
	end
	local count = #tokens
	if count == 0 then
		return
	end

	local row = Instance.new("Frame")
	row.Name = "DeretNomor"
	row.Position = UDim2.fromOffset(18, posY)
	row.Size = UDim2.fromOffset(364, heightPx)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local sepCount = 0
	for _, tk in ipairs(tokens) do
		if tk.digitIdx == nil then
			sepCount += 1
		end
	end
	local digitCount = count - sepCount
	local sepW = 10
	local availW = 360 - sepCount * sepW
	local cellW = math.clamp(math.floor(availW / math.max(1, digitCount)), 20, 38)
	local totalW = digitCount * cellW + sepCount * sepW
	local curX = math.max(0, math.floor((364 - totalW) * 0.5))

	for _, tk in ipairs(tokens) do
		if tk.digitIdx == nil then
			if tk.ch == "-" then
				local dash = Instance.new("TextLabel")
				dash.Position = UDim2.fromOffset(curX, 0)
				dash.Size = UDim2.fromOffset(sepW, heightPx)
				dash.BackgroundTransparency = 1
				dash.AutoLocalize = false
				dash.Font = font
				dash.TextScaled = true
				dash.TextColor3 = inkCol
				dash.Text = "-"
				dash.Parent = row
			end
			curX += sepW
		else
			local dIdx = tk.digitIdx :: number
			local cell = Instance.new("Frame")
			cell.Position = UDim2.fromOffset(curX, 0)
			cell.Size = UDim2.fromOffset(cellW, heightPx)
			cell.BackgroundTransparency = 1
			cell.Parent = row

			if ambiguousIdx == dIdx and not clarified then
				drawAmbiguousGlyph(cell, tk.ch, ambiguousPair, inkCol)
			else
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromScale(1, 1)
				lbl.BackgroundTransparency = 1
				lbl.AutoLocalize = false
				lbl.Font = font
				lbl.TextScaled = true
				lbl.TextColor3 = if ambiguousIdx == dIdx and clarified then hex("0F4C81") else inkCol
				lbl.Text = tk.ch
				lbl.Parent = cell

				if ambiguousIdx == dIdx and clarified then
					drawHandOval(cell, -3, 2, cellW + 6, heightPx - 4, hex("1B5E9E"))
				end
			end
			curX += cellW
		end
	end
end

local function paintDocumentSurface(m: MountedDeskItems, meta: { [string]: any })
	for _, child in ipairs(m.docRoot:GetChildren()) do
		child:Destroy()
	end

	local media = meta.mediaType :: MediaType
	local seed = tonumber(meta.paperSeed) or 107
	local yawDeg = ((seed % 11) - 5) * 1.4
	local flatYawDeg = ((seed % 7) - 3) * 0.8
	local docBase = m.base * cf(0.16, 0.016, -0.82) * ang(0, math.rad(yawDeg), 0)

	m.creaseLeft.Transparency = 1
	m.creaseRight.Transparency = 1
	m.dogEar.Transparency = 1

	if media == "kartu_resmi" then
		-- Kartu pelanggan resmi berlaminasi (lanskap tebal)
		local cardBase = m.base * cf(0.16, 0.016, -0.82) * ang(0, math.rad(flatYawDeg), 0)
		m.docSheet.Size = v(0.76, 0.022, 1.18)
		m.docSheet.Color = hex("F4F8F7")
		m.docSheet.CFrame = cardBase * ang(0, -math.pi * 0.5, 0)
		m.docSurfaceGui.CanvasSize = Vector2.new(420, 270)
		m.docRoot.BackgroundColor3 = hex("F4F8F7")

		local pid = tostring(meta.productId)
		local headerCol = if string.find(pid, "pln", 1, true)
			then hex("0F5E78")
			elseif string.find(pid, "bpjs", 1, true) then hex("117A4B")
			elseif string.find(pid, "pdam", 1, true) then hex("1762A6")
			else hex("1D5B4F")
		local cardTitle = if string.find(pid, "pln", 1, true)
			then "KARTU PELANGGAN PLN"
			elseif string.find(pid, "bpjs", 1, true) then "KARTU BPJS KESEHATAN"
			elseif pid == "pdam_kota" then "PDAM KOTA SURABAYA"
			elseif pid == "pdam_kab" then "PDAM KAB. MALANG"
			elseif pid == "wifi" then "PELANGGAN INDIRUMAH"
			else "KARTU PELANGGAN RESMI"

		local border = Instance.new("UIStroke")
		border.Color = headerCol
		border.Thickness = 5
		border.Parent = m.docRoot

		local head = Instance.new("Frame")
		head.Size = UDim2.fromOffset(420, 62)
		head.BackgroundColor3 = headerCol
		head.BorderSizePixel = 0
		head.Parent = m.docRoot

		local badge = Instance.new("Frame")
		badge.Position = UDim2.fromOffset(16, 13)
		badge.Size = UDim2.fromOffset(36, 36)
		badge.BackgroundColor3 = hex("F5C84B")
		badge.BorderSizePixel = 0
		badge.Parent = head
		Theme.addCorner(badge, 8)

		local hLbl = Instance.new("TextLabel")
		hLbl.Position = UDim2.fromOffset(64, 8)
		hLbl.Size = UDim2.fromOffset(340, 46)
		hLbl.BackgroundTransparency = 1
		hLbl.AutoLocalize = false
		hLbl.Font = Enum.Font.GothamBlack
		hLbl.TextSize = 23
		hLbl.TextXAlignment = Enum.TextXAlignment.Left
		hLbl.TextColor3 = Color3.new(1, 1, 1)
		hLbl.Text = cardTitle
		hLbl.Parent = head

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(22, 74)
		subLbl.Size = UDim2.fromOffset(376, 28)
		subLbl.BackgroundTransparency = 1
		subLbl.AutoLocalize = false
		subLbl.Font = Enum.Font.GothamBold
		subLbl.TextSize = 20
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.TextColor3 = hex("496368")
		subLbl.Text = "Keperluan: " .. tostring(meta.productNaturalLabel)
		subLbl.Parent = m.docRoot

		local numBox = Instance.new("Frame")
		numBox.Position = UDim2.fromOffset(18, 108)
		numBox.Size = UDim2.fromOffset(384, 76)
		numBox.BackgroundColor3 = hex("E4EFEA")
		numBox.BorderSizePixel = 0
		numBox.Parent = m.docRoot
		Theme.addCorner(numBox, 10)

		local numLbl = Instance.new("TextLabel")
		numLbl.Position = UDim2.fromOffset(12, 8)
		numLbl.Size = UDim2.fromOffset(360, 60)
		numLbl.BackgroundTransparency = 1
		numLbl.AutoLocalize = false
		numLbl.Font = Enum.Font.GothamBlack
		numLbl.TextScaled = true
		numLbl.TextColor3 = hex("10262A")
		numLbl.Text = formatSpacedIdpel(tostring(meta.idpel), tostring(meta.productId))
		numLbl.Parent = numBox

		local ownerLbl = Instance.new("TextLabel")
		ownerLbl.Position = UDim2.fromOffset(22, if meta.prefersVa and meta.bpjsVaNumber then 188 else 198)
		ownerLbl.Size = UDim2.fromOffset(376, if meta.prefersVa and meta.bpjsVaNumber then 34 else 50)
		ownerLbl.BackgroundTransparency = 1
		ownerLbl.AutoLocalize = false
		ownerLbl.Font = Enum.Font.GothamBlack
		ownerLbl.TextSize = if meta.prefersVa and meta.bpjsVaNumber then 21 else 24
		ownerLbl.TextXAlignment = Enum.TextXAlignment.Left
		ownerLbl.TextColor3 = hex("152D30")
		ownerLbl.Text = "NAMA: " .. string.upper(tostring(meta.writtenName or "WARGA"))
		ownerLbl.Parent = m.docRoot
		if meta.prefersVa and typeof(meta.bpjsVaNumber) == "string" and meta.bpjsVaNumber ~= "" then
			local vaLbl = Instance.new("TextLabel")
			vaLbl.Position = UDim2.fromOffset(22, 224)
			vaLbl.Size = UDim2.fromOffset(376, 30)
			vaLbl.BackgroundTransparency = 1
			vaLbl.AutoLocalize = false
			vaLbl.Font = Enum.Font.GothamBold
			vaLbl.TextScaled = true
			vaLbl.TextXAlignment = Enum.TextXAlignment.Left
			vaLbl.TextColor3 = hex("0F5E43")
			vaLbl.Text = "VA: " .. IdpelFormat.formatForDisplay("bpjs", meta.bpjsVaNumber)
			vaLbl.Parent = m.docRoot
		end
		return
	end

	-- Tiga varian kertas potret (kertas_rapi, kertas_coretan, struk_lecek)
	m.docSurfaceGui.CanvasSize = Vector2.new(400, 480)

	if media == "struk_lecek" then
		-- Struk bulan lalu horisontal 1/3 A4 resolusi tinggi & tipografi tebal agar tajam di PC maupun HP
		local slipW, slipH = 960, 516
		local slipBase = m.base * cf(0.20, 0.016, -0.68) * ang(0, math.rad(flatYawDeg), 0)
		m.docSheet.Size = v(0.62, 0.011, 1.16)
		m.docSheet.Color = hex("FDFCF6")
		m.docSheet.CFrame = slipBase * ang(0, -math.pi * 0.5, 0)
		m.docSurfaceGui.CanvasSize = Vector2.new(slipW, slipH)
		m.docRoot.BackgroundColor3 = hex("FDFCF6")

		local dateAttr = workspace:GetAttribute("KampungDate")
		local rMeta = IdpelFormat.buildReceiptMeta({
			productId = tostring(meta.productId),
			idpel = tostring(meta.idpel),
			customerName = tostring(meta.writtenName or "WARGA"),
			dateKey = if typeof(dateAttr) == "string" and dateAttr ~= "" then dateAttr else "2026-12-19",
			loketName = "LOKET BERKAH",
			isPrevMonth = true,
			refSeed = tostring(seed),
			operatorName = meta.operatorName,
		})

		-- Bingkai tegas ala struk PPOB komputer asli dengan kontras tinggi
		local frameBox = Instance.new("Frame")
		frameBox.Position = UDim2.fromOffset(14, 14)
		frameBox.Size = UDim2.fromOffset(slipW - 28, slipH - 28)
		frameBox.BackgroundColor3 = hex("FDFCF6")
		frameBox.BorderSizePixel = 0
		frameBox.Parent = m.docRoot
		local frameStroke = Instance.new("UIStroke")
		frameStroke.Color = hex("222B2D")
		frameStroke.Thickness = 3
		frameStroke.Parent = frameBox

		local inkDark = hex("0E1719")
		local inkMuted = hex("364245")
		local function addTxt(
			x: number,
			y: number,
			w: number,
			h: number,
			txt: string,
			col: Color3,
			font: Enum.Font,
			maxSz: number,
			align: Enum.TextXAlignment?,
			parentInst: Instance?
		): TextLabel
			local l = Instance.new("TextLabel")
			l.Position = UDim2.fromOffset(x, y)
			l.Size = UDim2.fromOffset(w, h)
			l.BackgroundTransparency = 1
			l.AutoLocalize = false
			l.Font = font
			l.TextScaled = true
			l.TextWrapped = true
			l.TextXAlignment = align or Enum.TextXAlignment.Left
			l.TextColor3 = col
			l.Text = txt
			local c = Instance.new("UITextSizeConstraint")
			c.MaxTextSize = maxSz
			c.Parent = l
			l.Parent = parentInst or frameBox
			return l
		end

		-- Header atas: tag portal kiri + stempel STRUK BULAN LALU kanan
		addTxt(18, 8, 540, 26, rMeta.portalTag, inkMuted, Enum.Font.GothamBold, 18, Enum.TextXAlignment.Left)
		local stampPill = Instance.new("Frame")
		stampPill.Position = UDim2.fromOffset(656, 6)
		stampPill.Size = UDim2.fromOffset(258, 30)
		stampPill.BackgroundColor3 = hex("FEF3C7")
		stampPill.BorderSizePixel = 0
		stampPill.Parent = frameBox
		local stStroke = Instance.new("UIStroke")
		stStroke.Color = hex("B45309")
		stStroke.Thickness = 2
		stStroke.Parent = stampPill
		addTxt(6, 2, 246, 26, "STRUK BULAN LALU", hex("92400E"), Enum.Font.GothamBlack, 17, Enum.TextXAlignment.Center, stampPill)

		-- Judul tengah tebal (contoh: STRUK PEMBAYARAN TAGIHAN LISTRIK / STRUK BAYAR PDAM KOTA SURABAYA)
		addTxt(18, 38, 896, 36, rMeta.title, inkDark, Enum.Font.GothamBlack, 28, Enum.TextXAlignment.Center)
		local ruleTop = Instance.new("Frame")
		ruleTop.Position = UDim2.fromOffset(18, 77)
		ruleTop.Size = UDim2.fromOffset(896, 3)
		ruleTop.BackgroundColor3 = hex("222B2D")
		ruleTop.BorderSizePixel = 0
		ruleTop.Parent = frameBox

		-- Pita highlight IDPEL / NOPEL ekstra besar & tebal supaya langsung terbaca jelas di layar HP
		local idBand = Instance.new("Frame")
		idBand.Position = UDim2.fromOffset(18, 86)
		idBand.Size = UDim2.fromOffset(638, 76)
		idBand.BackgroundColor3 = hex("E2F0E8")
		idBand.BorderSizePixel = 0
		idBand.Parent = frameBox
		Theme.addCorner(idBand, 8)
		local idStroke = Instance.new("UIStroke")
		idStroke.Color = hex("1E5245")
		idStroke.Thickness = 2.5
		idStroke.Parent = idBand

		addTxt(10, 8, 156, 60, rMeta.idLabel .. ":", hex("163830"), Enum.Font.GothamBold, 24, Enum.TextXAlignment.Left, idBand)
		local idValStr = if rMeta.isPdam
			then string.format("%s / %s", rMeta.formattedIdpel, rMeta.tarifPdam)
			else rMeta.formattedIdpel
		addTxt(168, 4, 460, 68, idValStr, hex("091315"), Enum.Font.GothamBlack, 46, Enum.TextXAlignment.Left, idBand)

		local blBox = Instance.new("Frame")
		blBox.Position = UDim2.fromOffset(666, 86)
		blBox.Size = UDim2.fromOffset(248, 76)
		blBox.BackgroundColor3 = hex("F1EFE2")
		blBox.BorderSizePixel = 0
		blBox.Parent = frameBox
		Theme.addCorner(blBox, 8)
		local blStroke = Instance.new("UIStroke")
		blStroke.Color = hex("7A8276")
		blStroke.Thickness = 2
		blStroke.Parent = blBox
		addTxt(12, 6, 224, 22, "BL/TH", inkMuted, Enum.Font.GothamBold, 16, Enum.TextXAlignment.Left, blBox)
		addTxt(12, 28, 224, 42, rMeta.blTh, inkDark, Enum.Font.GothamBlack, 30, Enum.TextXAlignment.Left, blBox)

		-- Kolom kiri (NAMA, TARIF/ALAMAT, TAGIHAN BLN LALU, ADMIN, TOTAL BAYAR)
		local ownerUpper = string.upper(tostring(meta.writtenName or "WARGA"))
		addTxt(22, 174, 576, 34, "NAMA       : " .. ownerUpper, inkDark, Enum.Font.GothamBold, 24)
		if rMeta.isPdam then
			addTxt(22, 210, 576, 34, "ALAMAT     : " .. rMeta.alamat, inkDark, Enum.Font.GothamBold, 22)
			addTxt(22, 246, 576, 34, "TAGIHAN    : " .. FormatUtil.formatRupiah(rMeta.tagihanBlnIni), inkDark, Enum.Font.GothamBold, 22)
			addTxt(22, 282, 576, 32, "SUB TOTAL  : " .. FormatUtil.formatRupiah(rMeta.subTotal), inkDark, Enum.Font.GothamBold, 21)
			addTxt(22, 316, 576, 32, "ADMIN      : " .. FormatUtil.formatRupiah(rMeta.loketAdmin), inkMuted, Enum.Font.GothamBold, 21)
			addTxt(22, 350, 576, 38, "TOTAL BAYAR: " .. FormatUtil.formatRupiah(rMeta.totalBayar), inkDark, Enum.Font.GothamBlack, 25)
		else
			local thirdLine = if rMeta.isPlnPost or rMeta.isPlnPre
				then ("TARIF/DAYA : " .. rMeta.tarifDaya)
				else ("LAYANAN    : " .. tostring(meta.productNaturalLabel))
			addTxt(22, 210, 576, 34, thirdLine, inkDark, Enum.Font.GothamBold, 22)
			addTxt(22, 246, 576, 34, "BLN LALU   : " .. FormatUtil.formatRupiah(rMeta.tagihanBlnIni), inkDark, Enum.Font.GothamBold, 22)
			addTxt(22, 282, 576, 32, "REF        : " .. string.sub(rMeta.refCode, 1, 14), inkMuted, Enum.Font.GothamBold, 21)
			addTxt(22, 316, 576, 32, "ADMIN      : " .. FormatUtil.formatRupiah(rMeta.loketAdmin), inkMuted, Enum.Font.GothamBold, 21)
			addTxt(22, 350, 576, 38, "TOTAL BAYAR: " .. FormatUtil.formatRupiah(rMeta.totalBayar), inkDark, Enum.Font.GothamBlack, 25)
		end

		-- Kolom kanan (STAND METER, JATUH TEMPO / RET KEBERSIHAN / VA BPJS)
		if rMeta.isPdam then
			addTxt(620, 174, 294, 28, "JATUH TEMPO:", inkMuted, Enum.Font.GothamBold, 20)
			addTxt(620, 204, 294, 32, rMeta.tglJatuhTempo, inkDark, Enum.Font.GothamBold, 21)
			addTxt(620, 242, 294, 28, "STAND METER:", inkMuted, Enum.Font.GothamBold, 20)
			addTxt(620, 272, 294, 32, rMeta.standMeterPdam, inkDark, Enum.Font.GothamBold, 20)
			addTxt(620, 312, 294, 32, "RET KEBERS.: " .. FormatUtil.formatRupiah(rMeta.retKebersihan), inkMuted, Enum.Font.GothamBold, 20)
			addTxt(620, 350, 294, 36, "STATUS: LUNAS BLN LALU", hex("0F5E43"), Enum.Font.GothamBlack, 20)
		elseif meta.prefersVa and typeof(meta.bpjsVaNumber) == "string" and meta.bpjsVaNumber ~= "" then
			addTxt(620, 174, 294, 28, "METODE VA:", inkMuted, Enum.Font.GothamBold, 20)
			addTxt(620, 208, 294, 44, IdpelFormat.formatForDisplay("bpjs", meta.bpjsVaNumber), hex("0F5E43"), Enum.Font.GothamBold, 22)
			addTxt(620, 350, 294, 36, "STATUS: LUNAS BLN LALU", hex("0F5E43"), Enum.Font.GothamBlack, 20)
		else
			addTxt(620, 174, 294, 28, "STAND METER:", inkMuted, Enum.Font.GothamBold, 20)
			addTxt(620, 204, 294, 36, rMeta.standMeterPln, inkDark, Enum.Font.GothamBold, 23)
			addTxt(620, 252, 294, 28, "REF:", inkMuted, Enum.Font.GothamBold, 20)
			addTxt(620, 282, 294, 30, string.sub(rMeta.refCode, 1, 14), inkMuted, Enum.Font.GothamBold, 20)
			addTxt(620, 350, 294, 36, "STATUS: LUNAS BLN LALU", hex("0F5E43"), Enum.Font.GothamBlack, 20)
		end

		-- Garis tipis bawah + TERBILANG + VALIDASI + catatan diegetik
		local ruleBot = Instance.new("Frame")
		ruleBot.Position = UDim2.fromOffset(18, 398)
		ruleBot.Size = UDim2.fromOffset(896, 2)
		ruleBot.BackgroundColor3 = hex("788078")
		ruleBot.BorderSizePixel = 0
		ruleBot.Parent = frameBox
		addTxt(22, 404, 890, 36, "TERBILANG : " .. rMeta.terbilang, inkMuted, Enum.Font.GothamMedium, 18)
		addTxt(22, 444, 536, 32, "VALIDASI  : " .. rMeta.validationLine, inkMuted, Enum.Font.GothamMedium, 17)
		addTxt(560, 444, 352, 32, "(Cek tagihan bulan ini di PC)", hex("92400E"), Enum.Font.GothamBold, 19, Enum.TextXAlignment.Right)

		-- Garis lipatan kertas pudar vertikal halus di tengah
		local foldV = Instance.new("Frame")
		foldV.Position = UDim2.fromOffset(608, 172)
		foldV.Size = UDim2.fromOffset(2, 218)
		foldV.BackgroundColor3 = hex("CCC8B4")
		foldV.BorderSizePixel = 0
		foldV.Parent = frameBox
		return
	end

	if media == "kertas_coretan" then
		m.docSheet.Size = v(1.04, 0.010, 0.90)
		m.docSheet.Color = hex("EFE1BF")
		m.docSheet.CFrame = docBase * ang(0, -math.pi * 0.5, 0)
		m.docRoot.BackgroundColor3 = hex("EFE1BF")

		m.dogEar.Size = v(0.16, 0.012, 0.16)
		m.dogEar.Color = hex("DFCEAA")
		m.dogEar.CFrame = docBase * cf(0.36, 0.008, -0.43) * ang(math.rad(7), math.rad(45), 0)
		m.dogEar.Transparency = 0

		-- Bekas cangkir kopi tipis di sudut kanan atas
		for _, ringSp in { { x = 278, y = 20, sz = 94, tr = 0.36 }, { x = 282, y = 23, sz = 88, tr = 0.55 } } do
			local stain = Instance.new("Frame")
			stain.Position = UDim2.fromOffset(ringSp.x, ringSp.y)
			stain.Size = UDim2.fromOffset(ringSp.sz, ringSp.sz)
			stain.BackgroundTransparency = 1
			stain.Parent = m.docRoot
			local sc = Instance.new("UICorner")
			sc.CornerRadius = UDim.new(0.5, 0)
			sc.Parent = stain
			local ss = Instance.new("UIStroke")
			ss.Color = hex("CFAF7E")
			ss.Thickness = 3.5
			ss.Transparency = ringSp.tr
			ss.Parent = stain
		end

		-- Kata salah tulis yang dicoret garis pulpen ganda lalu dikoreksi di sebelahnya (write-by-code)
		local scratch = Instance.new("TextLabel")
		scratch.Position = UDim2.fromOffset(22, 16)
		scratch.Size = UDim2.fromOffset(132, 34)
		scratch.BackgroundTransparency = 1
		scratch.AutoLocalize = false
		scratch.Font = Enum.Font.IndieFlower
		scratch.TextScaled = true
		scratch.TextXAlignment = Enum.TextXAlignment.Left
		scratch.TextColor3 = hex("786A52")
		scratch.Text = "53198.."
		scratch.Parent = m.docRoot
		for _, sSpec in { { y = 30, rot = -5 }, { y = 35, rot = 3.5 } } do
			local strike = Instance.new("Frame")
			strike.Position = UDim2.fromOffset(18, sSpec.y)
			strike.Size = UDim2.fromOffset(118, 3)
			strike.Rotation = sSpec.rot
			strike.BackgroundColor3 = hex("2E2720")
			strike.BorderSizePixel = 0
			strike.Parent = m.docRoot
		end
		local fixNote = Instance.new("TextLabel")
		fixNote.Position = UDim2.fromOffset(146, 16)
		fixNote.Size = UDim2.fromOffset(136, 34)
		fixNote.BackgroundTransparency = 1
		fixNote.AutoLocalize = false
		fixNote.Font = Enum.Font.IndieFlower
		fixNote.TextScaled = true
		fixNote.TextXAlignment = Enum.TextXAlignment.Left
		fixNote.TextColor3 = hex("2E2720")
		fixNote.Rotation = -2
		fixNote.Text = "bukan, yg bawah:"
		fixNote.Parent = m.docRoot

		local prod = Instance.new("TextLabel")
		prod.Position = UDim2.fromOffset(24, 68)
		prod.Size = UDim2.fromOffset(336, 52)
		prod.BackgroundTransparency = 1
		prod.AutoLocalize = false
		prod.Font = Enum.Font.IndieFlower
		prod.TextScaled = true
		prod.TextXAlignment = Enum.TextXAlignment.Left
		prod.TextColor3 = hex("24201B")
		prod.Text = if tostring(meta.productId) == "pulsa" and (meta.spokenOperatorName or meta.operatorName)
			then ("Pulsa " .. tostring(meta.spokenOperatorName or meta.operatorName))
			else tostring(meta.productNaturalLabel)
		prod.Rotation = -1.6
		prod.Parent = m.docRoot
		drawHandOval(m.docRoot, 18, 66, 260, 56, hex("4A3E31"))
		drawHandArrow(m.docRoot, 26, 130, 42, 24, hex("3B332A"))

		renderDigitsRow(
			m.docRoot,
			156,
			88,
			tostring(meta.idpel),
			meta.ambiguousIndex,
			meta.ambiguousPair,
			meta.clarified == true,
			hex("1E1B18"),
			Enum.Font.IndieFlower,
			tostring(meta.productId)
		)

		drawDoublePenUnderline(m.docRoot, 26, 248, 344, hex("3B332A"))

		if typeof(meta.writtenName) == "string" and meta.writtenName ~= "" then
			local nm = Instance.new("TextLabel")
			nm.Position = UDim2.fromOffset(26, 276)
			nm.Size = UDim2.fromOffset(348, 48)
			nm.BackgroundTransparency = 1
			nm.AutoLocalize = false
			nm.Font = Enum.Font.IndieFlower
			nm.TextScaled = true
			nm.TextXAlignment = Enum.TextXAlignment.Left
			nm.TextColor3 = hex("383129")
			nm.Text = "a.n. " .. meta.writtenName
			nm.Parent = m.docRoot
		end

		if meta.clarified == true and typeof(meta.ambiguousIndex) == "number" then
			local note = Instance.new("TextLabel")
			note.Position = UDim2.fromOffset(24, 352)
			note.Size = UDim2.fromOffset(352, 92)
			note.BackgroundTransparency = 1
			note.AutoLocalize = false
			note.Font = Enum.Font.IndieFlower
			note.TextScaled = true
			note.TextWrapped = true
			note.TextColor3 = hex("0F4C81")
			note.Text = "\"" .. tostring(meta.clarifyLine) .. "\""
			note.Parent = m.docRoot
		end
		return
	end

	-- Default: kertas_rapi (sobekan buku tulis bergaris biru rapi)
	m.docSheet.Size = v(1.12, 0.010, 0.86)
	m.docSheet.Color = hex("FFFDF4")
	m.docSheet.CFrame = docBase * ang(0, -math.pi * 0.5, 0)
	m.docRoot.BackgroundColor3 = hex("FFFDF4")

	-- Garis buku tulis biru muda + garis margin merah kiri
	for rowY = 58, 448, 38 do
		local rl = Instance.new("Frame")
		rl.Position = UDim2.fromOffset(0, rowY)
		rl.Size = UDim2.fromOffset(400, 2)
		rl.BackgroundColor3 = hex("CFE2F2")
		rl.BorderSizePixel = 0
		rl.Parent = m.docRoot
	end
	local margin = Instance.new("Frame")
	margin.Position = UDim2.fromOffset(38, 0)
	margin.Size = UDim2.fromOffset(2, 480)
	margin.BackgroundColor3 = hex("EAA8A8")
	margin.BorderSizePixel = 0
	margin.Parent = m.docRoot

	local penBlue = hex("163B73")
	local headLbl = Instance.new("TextLabel")
	headLbl.Position = UDim2.fromOffset(48, 16)
	headLbl.Size = UDim2.fromOffset(332, 40)
	headLbl.BackgroundTransparency = 1
	headLbl.AutoLocalize = false
	headLbl.Font = Enum.Font.PatrickHand
	headLbl.TextScaled = true
	headLbl.TextXAlignment = Enum.TextXAlignment.Left
	headLbl.TextColor3 = hex("496691")
	headLbl.Text = "Catatan Pembayaran:"
	headLbl.Parent = m.docRoot

	local prodLbl = Instance.new("TextLabel")
	prodLbl.Position = UDim2.fromOffset(48, 62)
	prodLbl.Size = UDim2.fromOffset(334, 52)
	prodLbl.BackgroundTransparency = 1
	prodLbl.AutoLocalize = false
	prodLbl.Font = Enum.Font.PatrickHand
	prodLbl.TextScaled = true
	prodLbl.TextXAlignment = Enum.TextXAlignment.Left
	prodLbl.TextColor3 = penBlue
	prodLbl.Text = if tostring(meta.productId) == "pulsa" and (meta.spokenOperatorName or meta.operatorName)
		then ("Pulsa " .. tostring(meta.spokenOperatorName or meta.operatorName))
		else tostring(meta.productNaturalLabel)
	prodLbl.Parent = m.docRoot
	drawDoublePenUnderline(m.docRoot, 48, 114, 240, penBlue)
	drawHandArrow(m.docRoot, 8, 166, 30, 0, hex("B5332A"))

	renderDigitsRow(m.docRoot, 138, 76, tostring(meta.idpel), nil, nil, true, penBlue, Enum.Font.PatrickHand, tostring(meta.productId))

	local curY = 232
	if meta.prefersVa and typeof(meta.bpjsVaNumber) == "string" and meta.bpjsVaNumber ~= "" then
		local vaLbl = Instance.new("TextLabel")
		vaLbl.Position = UDim2.fromOffset(48, curY)
		vaLbl.Size = UDim2.fromOffset(332, 40)
		vaLbl.BackgroundTransparency = 1
		vaLbl.AutoLocalize = false
		vaLbl.Font = Enum.Font.PatrickHand
		vaLbl.TextScaled = true
		vaLbl.TextXAlignment = Enum.TextXAlignment.Left
		vaLbl.TextColor3 = hex("0F5E43")
		vaLbl.Text = "VA BPJS: " .. IdpelFormat.formatForDisplay("bpjs", meta.bpjsVaNumber)
		vaLbl.Parent = m.docRoot
		curY += 46
	end
	if typeof(meta.writtenName) == "string" and meta.writtenName ~= "" then
		local nm = Instance.new("TextLabel")
		nm.Position = UDim2.fromOffset(48, curY)
		nm.Size = UDim2.fromOffset(332, 46)
		nm.BackgroundTransparency = 1
		nm.AutoLocalize = false
		nm.Font = Enum.Font.PatrickHand
		nm.TextScaled = true
		nm.TextXAlignment = Enum.TextXAlignment.Left
		nm.TextColor3 = penBlue
		nm.Text = "Nama: " .. meta.writtenName
		nm.Parent = m.docRoot
		curY += 52
	end

	-- Khusus transfer bank: warga menulis bank tujuan, kota, nominal kirim, dan pesan berita
	if tostring(meta.productId) == "transfer_bank" or meta.transferAmount ~= nil then
		local bankInfo = string.format(
			"Tujuan: Bank %s (%s)",
			tostring(meta.transferBankCode or "BKH"),
			tostring(meta.transferCity or "Kampung Harapan")
		)
		local bLbl = Instance.new("TextLabel")
		bLbl.Position = UDim2.fromOffset(48, curY)
		bLbl.Size = UDim2.fromOffset(332, 42)
		bLbl.BackgroundTransparency = 1
		bLbl.AutoLocalize = false
		bLbl.Font = Enum.Font.PatrickHand
		bLbl.TextScaled = true
		bLbl.TextXAlignment = Enum.TextXAlignment.Left
		bLbl.TextColor3 = penBlue
		bLbl.Text = bankInfo
		bLbl.Parent = m.docRoot
		curY += 46

		if typeof(meta.transferAmount) == "number" and meta.transferAmount > 0 then
			local amtLbl = Instance.new("TextLabel")
			amtLbl.Position = UDim2.fromOffset(48, curY)
			amtLbl.Size = UDim2.fromOffset(332, 48)
			amtLbl.BackgroundTransparency = 1
			amtLbl.AutoLocalize = false
			amtLbl.Font = Enum.Font.PatrickHand
			amtLbl.TextScaled = true
			amtLbl.TextXAlignment = Enum.TextXAlignment.Left
			amtLbl.TextColor3 = hex("0F5E43")
			amtLbl.Text = "Nominal: " .. FormatUtil.formatRupiah(meta.transferAmount)
			amtLbl.Parent = m.docRoot
			curY += 50
		end

		if typeof(meta.transferNote) == "string" and meta.transferNote ~= "" then
			local nLbl = Instance.new("TextLabel")
			nLbl.Position = UDim2.fromOffset(48, curY)
			nLbl.Size = UDim2.fromOffset(332, 40)
			nLbl.BackgroundTransparency = 1
			nLbl.AutoLocalize = false
			nLbl.Font = Enum.Font.PatrickHand
			nLbl.TextScaled = true
			nLbl.TextXAlignment = Enum.TextXAlignment.Left
			nLbl.TextColor3 = penBlue
			nLbl.Text = "Berita: " .. meta.transferNote
			nLbl.Parent = m.docRoot
		end
	end
end

local function refreshMountedDocument()
	local m = mounted
	if not m then
		return
	end
	local c = currentCustomer
	if not c or c.state ~= "WAITING_INPUT" then
		currentMediaType = "kertas_rapi"
		lastRenderSignature = ""
		m.docSheet.Transparency = 1
		m.docSheet.CanQuery = false
		m.docSurfaceGui.Enabled = false
		m.docTouchGui.Active = false
		m.docTouchBtn.Active = false
		m.creaseLeft.Transparency = 1
		m.creaseRight.Transparency = 1
		m.dogEar.Transparency = 1
		if onStateUpdatedCallback then
			onStateUpdatedCallback()
		end
		return
	end

	local meta = extractMeta(c)
	currentMediaType = meta.mediaType :: MediaType

	if currentMediaType == "lisan" then
		if lisanSpokenAtByCustomer[c.id] == nil then
			lisanSpokenAtByCustomer[c.id] = {
				startAt = os.clock(),
				duration = if meta.clarified then LISAN_CLARIFIED_DURATION else LISAN_FRESH_DURATION,
			}
		end
		lastRenderSignature = "lisan:" .. c.id .. ":" .. tostring(meta.clarified)
		m.docSheet.Transparency = 1
		m.docSheet.CanQuery = false
		m.docSurfaceGui.Enabled = false
		m.docTouchGui.Active = false
		m.docTouchBtn.Active = false
		m.creaseLeft.Transparency = 1
		m.creaseRight.Transparency = 1
		m.dogEar.Transparency = 1
		if onStateUpdatedCallback then
			onStateUpdatedCallback()
		end
		return
	end

	local sig = table.concat({
		c.id,
		tostring(meta.mediaType),
		tostring(meta.idpel),
		tostring(meta.productNaturalLabel),
		tostring(meta.writtenName or ""),
		tostring(meta.ambiguousIndex or ""),
		tostring(meta.clarified),
		tostring(meta.transferAmount or ""),
	}, "|")

	if sig ~= lastRenderSignature then
		lastRenderSignature = sig
		paintDocumentSurface(m, meta)
	end

	m.docSheet.Transparency = 0
	m.docSurfaceGui.Enabled = true
	m.docSheet.CanQuery = seatedMode
	m.docTouchGui.Active = seatedMode
	m.docTouchBtn.Active = seatedMode

	if onStateUpdatedCallback then
		onStateUpdatedCallback()
	end
end

function BerkasMeja.mount(base: CFrame, folder: Folder, counterIndex: number)
	BerkasMeja.unmount()

	local conns: { RBXScriptConnection } = {}
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	-- === 1. Buku Catatan Paman Hendra di sudut kiri-depan meja ===
	local bookModel = Instance.new("Model")
	bookModel.Name = "BukuPanduanLoket"
	local bookOrigin = base * cf(-4.56, 0, -0.34) * ang(0, math.rad(10), 0)

	local function bookPart(name: string, size: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = bookOrigin * localCF
		p.Color = col
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Parent = bookModel
		return p
	end

	local bottomBoard = bookPart("SampulBawah", v(0.74, 0.018, 0.96), cf(0, 0.009, 0), hex("6B2D22"), Enum.Material.Fabric)
	bottomBoard.CastShadow = true
	bookPart("BlokHalaman", v(0.70, 0.068, 0.92), cf(0.014, 0.050, 0), hex("F4E7C8"))
	bookPart("PunggungBuku", v(0.066, 0.102, 0.97), cf(-0.345, 0.051, 0), hex("17463A"), Enum.Material.Fabric)
	bookPart("JilidAtas", v(0.072, 0.106, 0.036), cf(-0.345, 0.051, -0.32), hex("D8A94B"), Enum.Material.Metal)
	bookPart("JilidBawah", v(0.072, 0.106, 0.036), cf(-0.345, 0.051, 0.32), hex("D8A94B"), Enum.Material.Metal)
	bookPart("PitaPembatas", v(0.044, 0.008, 0.18), cf(0.08, 0.016, 0.50) * ang(0, math.rad(12), 0), hex("B5332A"), Enum.Material.Fabric)
	bookPart("SisipanKuning", v(0.14, 0.006, 0.24), cf(0.33, 0.062, -0.14) * ang(0, math.rad(-8), 0), hex("F8E074"))

	-- Pulpen kayu/biru Paman Hendra di sebelah kanan buku
	local penBody = bookPart("PulpenMeja", v(0.54, 0.034, 0.034), cf(0.45, 0.018, 0.06) * ang(0, math.rad(84), 0), hex("1A3B6E"))
	penBody.Shape = Enum.PartType.Cylinder
	bookPart("KlipPulpen", v(0.014, 0.016, 0.16), cf(0.46, 0.036, -0.08) * ang(0, math.rad(-6), 0), hex("D8A94B"), Enum.Material.Metal)

	-- Sampul atas diputar Y = -90 derajat agar SurfaceGui Top terbaca potret menghadap kasir
	local topCover = bookPart(
		"SampulAtas",
		v(0.96, 0.018, 0.74),
		cf(0, 0.092, 0) * ang(0, -math.pi * 0.5, 0),
		hex("7A3326"),
		Enum.Material.Fabric
	)
	bookModel.PrimaryPart = topCover

	local coverPrint = Instance.new("SurfaceGui")
	coverPrint.Name = "SablonSampulBuku"
	coverPrint.Face = Enum.NormalId.Top
	coverPrint.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	coverPrint.CanvasSize = Vector2.new(260, 340)
	coverPrint.LightInfluence = 0.15
	coverPrint.Active = false
	coverPrint.Parent = topCover

	-- Lakban krem miring pada sampul buku dengan spidol PermanentMarker + catatan IndieFlower
	local tapeShadow = Instance.new("Frame")
	tapeShadow.Position = UDim2.fromOffset(20, 48)
	tapeShadow.Size = UDim2.fromOffset(222, 164)
	tapeShadow.Rotation = -1.6
	tapeShadow.BackgroundColor3 = hex("3D1912")
	tapeShadow.BackgroundTransparency = 0.45
	tapeShadow.BorderSizePixel = 0
	tapeShadow.Parent = coverPrint

	local sticker = Instance.new("Frame")
	sticker.Position = UDim2.fromOffset(18, 44)
	sticker.Size = UDim2.fromOffset(224, 164)
	sticker.Rotation = -1.6
	sticker.BackgroundColor3 = hex("F3E3B5")
	sticker.BorderSizePixel = 0
	sticker.Parent = coverPrint
	Theme.addCorner(sticker, 4)
	Theme.addStroke(sticker, hex("CBB37B"), 2)

	local bTitle = Instance.new("TextLabel")
	bTitle.Position = UDim2.fromOffset(10, 10)
	bTitle.Size = UDim2.fromOffset(204, 74)
	bTitle.BackgroundTransparency = 1
	bTitle.AutoLocalize = false
	bTitle.Font = Enum.Font.PermanentMarker
	bTitle.TextScaled = true
	bTitle.TextColor3 = hex("1D2424")
	bTitle.Text = "BUKU CATATAN\nLOKET - HENDRA"
	bTitle.Parent = sticker

	drawDoublePenUnderline(sticker, 16, 86, 192, hex("B52B24"))

	local bOwner = Instance.new("TextLabel")
	bOwner.Position = UDim2.fromOffset(12, 96)
	bOwner.Size = UDim2.fromOffset(200, 56)
	bOwner.BackgroundTransparency = 1
	bOwner.AutoLocalize = false
	bOwner.Font = Enum.Font.IndieFlower
	bOwner.TextScaled = true
	bOwner.TextColor3 = hex("1A3B6E")
	bOwner.Text = "jangan sampai hilang!\nbaca kalau lupa cara kerja"
	bOwner.Parent = sticker

	-- ProximityPrompt untuk membaca panduan kapan saja saat berdiri di dekat meja
	local bookPrompt = Instance.new("ProximityPrompt")
	bookPrompt.Name = "BukuPanduanPrompt"
	bookPrompt.ObjectText = "Buku Catatan Paman Hendra"
	bookPrompt.ActionText = "Baca Panduan"
	bookPrompt.KeyboardKeyCode = Enum.KeyCode.G
	bookPrompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	bookPrompt.ClickablePrompt = false
	bookPrompt.HoldDuration = 0
	bookPrompt.MaxActivationDistance = 10
	bookPrompt.RequiresLineOfSight = false
	bookPrompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	bookPrompt.Parent = bottomBoard

	table.insert(conns, bookPrompt.Triggered:Connect(function(triggerPlayer: Player)
		if triggerPlayer == localPlayer then
			BerkasMeja.openManualBook()
		end
	end))

	-- Bidang sentuh 3D saat duduk di kursi kasir
	local bookTouchGui = Instance.new("SurfaceGui")
	bookTouchGui.Name = "SentuhBukuPanduanGui"
	bookTouchGui.Face = Enum.NormalId.Top
	bookTouchGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	bookTouchGui.CanvasSize = Vector2.new(260, 340)
	bookTouchGui.AlwaysOnTop = false
	bookTouchGui.ResetOnSpawn = false
	bookTouchGui.Active = false
	bookTouchGui.Enabled = true
	bookTouchGui.MaxDistance = 24
	bookTouchGui.Adornee = topCover
	bookTouchGui.Parent = playerGui

	local bookTouchBtn = Instance.new("TextButton")
	bookTouchBtn.Name = "OpenManualBook3DBtn"
	bookTouchBtn.Size = UDim2.fromScale(1, 1)
	bookTouchBtn.BackgroundTransparency = 1
	bookTouchBtn.Text = ""
	bookTouchBtn.AutoLocalize = false
	bookTouchBtn.Active = false
	bookTouchBtn.Parent = bookTouchGui

	table.insert(conns, bookTouchBtn.Activated:Connect(function()
		if not seatedMode or GuiService.MenuIsOpen then
			return
		end
		BerkasMeja.openManualBook()
	end))

	bookModel.Parent = folder

	-- === 2. Berkas Pelanggan 3D di tengah meja ===
	local docModel = Instance.new("Model")
	docModel.Name = "BerkasPelangganMeja"

	local function makeDocPart(name: string, size: Vector3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = base * cf(0.16, 0.016, -0.82) * ang(0, -math.pi * 0.5, 0)
		p.Color = hex("FFFDF4")
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Transparency = 1
		p.Parent = docModel
		return p
	end

	local docSheet = makeDocPart("LembarBerkas", v(1.12, 0.010, 0.86))
	docModel.PrimaryPart = docSheet
	local creaseLeft = makeDocPart("LipatanKiri", v(0.18, 0.010, 0.83))
	local creaseRight = makeDocPart("LipatanKanan", v(0.18, 0.010, 0.83))
	local dogEar = makeDocPart("LipatanSudut", v(0.16, 0.012, 0.16))

	local docSurfaceGui = Instance.new("SurfaceGui")
	docSurfaceGui.Name = "TulisanBerkasWarga"
	docSurfaceGui.Face = Enum.NormalId.Top
	docSurfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	docSurfaceGui.CanvasSize = Vector2.new(400, 480)
	docSurfaceGui.LightInfluence = 0
	docSurfaceGui.Active = false
	docSurfaceGui.Enabled = false
	docSurfaceGui.Parent = docSheet

	local docRoot = Instance.new("Frame")
	docRoot.Name = "KertasRoot"
	docRoot.Size = UDim2.fromScale(1, 1)
	docRoot.BackgroundColor3 = hex("FFFDF4")
	docRoot.BorderSizePixel = 0
	docRoot.ClipsDescendants = true
	docRoot.Parent = docSurfaceGui

	local docTouchGui = Instance.new("SurfaceGui")
	docTouchGui.Name = "SentuhBerkasWargaGui"
	docTouchGui.Face = Enum.NormalId.Top
	docTouchGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	docTouchGui.CanvasSize = Vector2.new(400, 480)
	docTouchGui.AlwaysOnTop = false
	docTouchGui.ResetOnSpawn = false
	docTouchGui.Active = false
	docTouchGui.Enabled = true
	docTouchGui.MaxDistance = 24
	docTouchGui.Adornee = docSheet
	docTouchGui.Parent = playerGui

	local docTouchBtn = Instance.new("TextButton")
	docTouchBtn.Name = "InspectBerkas3DBtn"
	docTouchBtn.Size = UDim2.fromScale(1, 1)
	docTouchBtn.BackgroundTransparency = 1
	docTouchBtn.Text = ""
	docTouchBtn.AutoLocalize = false
	docTouchBtn.Active = false
	docTouchBtn.Parent = docTouchGui

	table.insert(conns, docTouchBtn.Activated:Connect(function()
		if not seatedMode or GuiService.MenuIsOpen or not currentCustomer then
			return
		end
		Audio.play("sfx_ui_click")
		Tangan.touchDeskItem(docSheet.CFrame, false)
		if onDocClickedCallback then
			onDocClickedCallback()
		end
	end))

	docModel.Parent = folder

	local cleaned = false
	local item: MountedDeskItems
	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		if GuiService.SelectedObject then
			if GuiService.SelectedObject:IsDescendantOf(bookTouchGui) or GuiService.SelectedObject:IsDescendantOf(docTouchGui) then
				GuiService.SelectedObject = nil
			end
		end
		if bookTouchGui.Parent then
			bookTouchGui:Destroy()
		end
		if docTouchGui.Parent then
			docTouchGui:Destroy()
		end
		if bookModel.Parent then
			bookModel:Destroy()
		end
		if docModel.Parent then
			docModel:Destroy()
		end
		if mounted == item then
			mounted = nil
		end
	end

	item = {
		base = base,
		folder = folder,
		counterIndex = counterIndex,
		bookModel = bookModel,
		bookCover = topCover,
		bookPrompt = bookPrompt,
		bookTouchGui = bookTouchGui,
		bookTouchBtn = bookTouchBtn,
		docModel = docModel,
		docSheet = docSheet,
		docTouchGui = docTouchGui,
		docTouchBtn = docTouchBtn,
		docSurfaceGui = docSurfaceGui,
		docRoot = docRoot,
		creaseLeft = creaseLeft,
		creaseRight = creaseRight,
		dogEar = dogEar,
		conns = conns,
		cleanup = cleanup,
	}
	mounted = item
	lastRenderSignature = ""

	table.insert(conns, folder.Destroying:Connect(cleanup))

	BerkasMeja.setSeated(seatedMode)
	currentCustomer = ClientState.getMyCounterCustomer(counterIndex)
	refreshMountedDocument()
end

function BerkasMeja.unmount()
	if mounted then
		mounted.cleanup()
		mounted = nil
	end
end

function BerkasMeja.setSeated(isSeated: boolean)
	seatedMode = isSeated
	local m = mounted
	if not m then
		return
	end
	m.bookPrompt.Enabled = not isSeated
	m.bookCover.CanQuery = isSeated
	m.bookTouchGui.Active = isSeated
	m.bookTouchBtn.Active = isSeated

	local hasPaper = currentCustomer ~= nil and currentCustomer.state == "WAITING_INPUT" and currentMediaType ~= "lisan"
	m.docSheet.CanQuery = isSeated and hasPaper
	m.docTouchGui.Active = isSeated and hasPaper
	m.docTouchBtn.Active = isSeated and hasPaper
end

function BerkasMeja.setCustomer(counterIndex: number, cust: ClientState.ClientCustomer?)
	if mounted then
		mounted.counterIndex = counterIndex
	end
	currentCustomer = cust
	refreshMountedDocument()
end

function BerkasMeja.hasPhysicalDocument(): boolean
	return currentCustomer ~= nil and currentCustomer.state == "WAITING_INPUT" and currentMediaType ~= "lisan"
end

function BerkasMeja.isSpokenOrder(): boolean
	return currentCustomer ~= nil and currentCustomer.state == "WAITING_INPUT" and currentMediaType == "lisan"
end

function BerkasMeja.getCurrentMediaType(): MediaType?
	if not currentCustomer or currentCustomer.state ~= "WAITING_INPUT" then
		return nil
	end
	return currentMediaType
end

-- Mengembalikan status ucapan warga untuk mode `lisan` maupun balasan konfirmasi setelah ditanya.
function BerkasMeja.formatSpokenGroups(raw: string, productId: string?): string
	return IdpelFormat.formatForDisplay(productId, raw)
end

function BerkasMeja.getSpokenInfo(): (boolean, string, string, string, string, string)
	local c = currentCustomer
	if not c or c.state ~= "WAITING_INPUT" then
		return false, "", "", "", "", ""
	end
	local meta = extractMeta(c)
	if meta.mediaType == "lisan" then
		local rawDigits = string.gsub(tostring(meta.idpel or ""), "%D", "")
		local grouped = BerkasMeja.formatSpokenGroups(rawDigits, tostring(meta.productId))
		local serviceLbl = tostring(meta.productNaturalLabel or "")
		local line = if meta.clarified then tostring(meta.clarifyLine) else tostring(meta.spokenIntro)
		return true, c.id, c.displayName, serviceLbl, rawDigits, grouped .. "|" .. line
	end
	local ov = clarifiedOverrideByCustomer[c.id]
	if meta.clarified and ov and not ov.dismissed then
		local rawDigits = string.gsub(tostring(meta.idpel or ""), "%D", "")
		local grouped = BerkasMeja.formatSpokenGroups(rawDigits, tostring(meta.productId))
		return false, c.id, c.displayName, tostring(meta.productNaturalLabel or ""), rawDigits, grouped .. "|" .. tostring(meta.clarifyLine)
	end
	return false, "", "", "", "", ""
end

function BerkasMeja.getSpokenBannerState(): (boolean, string, string, number)
	local c = currentCustomer
	if not c or c.state ~= "WAITING_INPUT" then
		return false, "", "", 0
	end
	local meta = extractMeta(c)
	if meta.mediaType == "lisan" then
		-- Tetap tampil penuh (remainFrac = 1) selama pemain mengetik, tidak pernah memudar/hilang sendiri.
		local line = if meta.clarified then tostring(meta.clarifyLine) else tostring(meta.spokenIntro)
		return true, c.displayName, line, 1
	end

	-- Untuk berkas fisik: tampilkan ucapan warga bila pemain baru saja bertanya memastikan tulisan
	local ov = clarifiedOverrideByCustomer[c.id]
	if meta.clarified and ov and not ov.dismissed then
		return true, c.displayName, "\"" .. tostring(meta.clarifyLine) .. "\"", 1
	end
	return false, "", "", 0
end

function BerkasMeja.getClarifySeq(): number
	local c = currentCustomer
	if not c or c.state ~= "WAITING_INPUT" then
		return 0
	end
	local ov = clarifiedOverrideByCustomer[c.id]
	if ov and not ov.dismissed then
		return ov.seq or 0
	end
	return 0
end

function BerkasMeja.dismissClarifyBanner()
	local c = currentCustomer
	if not c then
		return
	end
	local ov = clarifiedOverrideByCustomer[c.id]
	if ov then
		ov.dismissed = true
		if onStateUpdatedCallback then
			onStateUpdatedCallback()
		end
	end
end

function BerkasMeja.askCustomerClarify(counterIndex: number)
	local now = os.clock()
	if now - lastAskAt < 0.45 then
		return
	end
	lastAskAt = now
	local c = currentCustomer
	if not c or c.state ~= "WAITING_INPUT" then
		return
	end
	Audio.play("sfx_ui_click")
	if mounted and mounted.docSheet.Parent and currentMediaType ~= "lisan" then
		Tangan.touchDeskItem(mounted.docSheet.CFrame, false)
	end

	local remoteName = (RemotesContract.ClientToServer :: any).RequestPPOBAction or "RequestPPOBAction"
	ClientState.fireServer(remoteName, {
		action = "ask_customer_clarify",
		counterIndex = counterIndex,
	})
end

function BerkasMeja.view(base: CFrame, cam: Camera?): (CFrame, number, Vector3)
	local docX, docZ, needW, needH = 0.16, -0.82, 0.86, 1.12
	if currentMediaType == "struk_lecek" then
		docX, docZ, needW, needH = 0.20, -0.68, 1.16, 0.62
	elseif currentMediaType == "kartu_resmi" then
		docX, docZ, needW, needH = 0.16, -0.82, 1.18, 0.76
	elseif currentMediaType == "kertas_coretan" then
		docX, docZ, needW, needH = 0.16, -0.82, 0.90, 1.04
	end
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local aspect = math.max(0.5, vp.X / math.max(1, vp.Y))
	local isPortrait = aspect < 1.2
	local isCompact = vp.Y < 500 or vp.X < 900
	local fillH = if isPortrait then 0.64 else 0.70
	local fillW = if isPortrait then 0.86 else 0.64
	local visibleH = math.max(needH / fillH, needW / (aspect * fillW))
	local dist = 1.46
	local fov = math.clamp(math.deg(2 * math.atan(visibleH / (2 * dist))), 26, 72)
	local aimX = docX + (if isPortrait then 0 else 0.03)
	local aimZ = docZ + (if isPortrait then 0.04 elseif isCompact then 0.02 else 0.03)
	local aim = base:PointToWorldSpace(v(aimX, 0.016, aimZ))
	local eye = base:PointToWorldSpace(v(aimX, 1.436, aimZ + 0.35))
	return CFrame.lookAt(eye, aim), fov, aim
end

function BerkasMeja.init()
	if initialized then
		return
	end
	initialized = true

	ClientState.onCustomerChanged(function(kind, cust, removed)
		if kind == "removed" and removed then
			clarifiedOverrideByCustomer[removed.id] = nil
			lisanSpokenAtByCustomer[removed.id] = nil
		end
		if mounted then
			local latest = ClientState.getMyCounterCustomer(mounted.counterIndex)
			currentCustomer = latest
			refreshMountedDocument()
		end
	end)

	ClientState.onFX(function(packet)
		if packet.plotIndex ~= ClientState.getMyPlotIndex() then
			return
		end
		if packet.kind == "customer_clarify_idpel" then
			local payload = if typeof(packet.payload) == "table" then packet.payload else {}
			local cid = tostring(payload.customerId or (currentCustomer and currentCustomer.id) or "")
			if cid ~= "" then
				clarifySeqCounter += 1
				clarifiedOverrideByCustomer[cid] = {
					clarified = true,
					clarifyLine = if typeof(payload.clarifyLine) == "string" then payload.clarifyLine else nil,
					cleanIdpel = if typeof(payload.cleanIdpel) == "string" then payload.cleanIdpel else nil,
					seq = clarifySeqCounter,
					dismissed = false,
				}
				lisanSpokenAtByCustomer[cid] = {
					startAt = os.clock(),
					duration = 99999,
				}
				lastRenderSignature = ""
				refreshMountedDocument()
				if onStateUpdatedCallback then
					onStateUpdatedCallback()
				end
			end
		end
	end)

	local _ = LISAN_PERSISTENT
end

return BerkasMeja
