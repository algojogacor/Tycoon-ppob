--!strict
-- Terminal workstation kasir (monitor tipis, tombol Power pill ber-LED rata di bibir bawah,
-- alas meja, keyboard chiclet + numpad PPOB, mousepad, dan mouse ergonomis).
-- Hanya kaca aktif (`LayarKasir`) dan area sentuh tombol daya (`HitDayaPC`) yang menerima hit
-- agar bingkai, keyboard, mouse, dan penyangga tidak pernah mencuri masukan dari SurfaceGui.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local Audio = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Tangan = require(script.Parent.Parent.TanganKasir)

local MejaPC = {}
local v = Vector3.new
local cf = CFrame.new
local ang = CFrame.Angles
local matte = Enum.Material.SmoothPlastic
local steel = Enum.Material.Metal
local fabric = Enum.Material.Fabric
local ink = Color3.fromHex("172728")
local black = Color3.fromHex("0B1416")
local edge = Color3.fromHex("465456")
local trim = Color3.fromHex("A4ABA0")
local ochre = Color3.fromHex("E6B84C")
local matCol = Color3.fromHex("182C2E")
local kbBody = Color3.fromHex("233235")
local kbPlate = Color3.fromHex("334548")
local mouseBody = Color3.fromHex("29393B")

local LED_OFF = Color3.fromHex("E0534A")
local LED_BOOT = Color3.fromHex("F6C343")
local LED_ON = Color3.fromHex("47DD9D")
local LED_STALL = Color3.fromHex("EF6B3B")

local PILL_BG_OFF = Color3.fromHex("223234")
local PILL_BG_BOOT = Color3.fromHex("5A4414")
local PILL_BG_ON = Color3.fromHex("123D31")
local PILL_BG_STALL = Color3.fromHex("5F2119")

type MountedTerminal = {
	model: Model,
	origin: CFrame,
	powerCap: Part,
	powerCapRestLocal: CFrame,
	powerHit: Part,
	powerHitRestLocal: CFrame,
	powerGui: SurfaceGui,
	powerBtn: TextButton,
	powerPill: Frame,
	powerStroke: UIStroke,
	powerLabel: TextLabel,
	powerDot: Frame,
	powerEvent: BindableEvent,
	powerState: string,
	pressStamp: number,
	lastPressAt: number,
	interactive: boolean,
	requestedInteractive: boolean,
	lastVisualAt: number,
	conns: { RBXScriptConnection },
	cleanup: () -> (),
}

local activeTerminal: MountedTerminal? = nil
local externalPowerCallback: ((number) -> ())? = nil
local lastKnownPowerState: string = "OFF"

local function isCalm(): boolean
	return GuiService.ReducedMotionEnabled or Players.LocalPlayer:GetAttribute("KasirTanpaGerak") == true
end

local function normalizePowerState(raw: any): string
	if typeof(raw) ~= "string" then
		return "OFF"
	end
	local u = string.upper(raw)
	if u == "OFF" then
		return "OFF"
	elseif u == "BOOTING" or u == "BOOT" then
		return "BOOTING"
	elseif u == "STALLED" or u == "PC_STALLED" then
		return "STALLED"
	elseif u == "ON" or u == "DESKTOP" or u == "APP_LOGIN" or u == "APP_MAIN" or u == "READY" then
		return "ON"
	end
	return "OFF"
end

local function applyPowerVisual(term: MountedTerminal, now: number)
	local st = term.powerState
	if st == "ON" then
		term.powerPill.BackgroundColor3 = PILL_BG_ON
		term.powerStroke.Color = LED_ON
		term.powerDot.BackgroundColor3 = LED_ON
		term.powerLabel.Text = "HIDUP"
		term.powerLabel.TextColor3 = Color3.fromHex("D9FFEC")
		term.powerCap.Color = PILL_BG_ON
	elseif st == "BOOTING" then
		local blink = if isCalm() then 0.85 else (0.45 + 0.55 * math.abs(math.sin(now * 6.5)))
		local col = LED_BOOT:Lerp(Color3.new(1, 1, 1), blink * 0.25)
		term.powerPill.BackgroundColor3 = PILL_BG_BOOT
		term.powerStroke.Color = col
		term.powerDot.BackgroundColor3 = col
		term.powerLabel.Text = "NYALA"
		term.powerLabel.TextColor3 = Color3.fromHex("FFF2C2")
		term.powerCap.Color = PILL_BG_BOOT
	elseif st == "STALLED" then
		local blink = if isCalm() then 0.9 else (0.35 + 0.65 * math.abs(math.sin(now * 9.0)))
		local col = LED_STALL:Lerp(ochre, blink * 0.35)
		term.powerPill.BackgroundColor3 = PILL_BG_STALL
		term.powerStroke.Color = col
		term.powerDot.BackgroundColor3 = col
		term.powerLabel.Text = "MACET"
		term.powerLabel.TextColor3 = Color3.fromHex("FFD7CE")
		term.powerCap.Color = PILL_BG_STALL
	else
		local pulse = if isCalm() then 0.55 else (0.25 + 0.75 * (0.5 + 0.5 * math.sin(now * 3.0)))
		local col = LED_OFF:Lerp(ochre, pulse * 0.35)
		term.powerPill.BackgroundColor3 = PILL_BG_OFF
		term.powerStroke.Color = col
		term.powerDot.BackgroundColor3 = col
		term.powerLabel.Text = "MATI"
		term.powerLabel.TextColor3 = Color3.fromHex("FFF5D6")
		term.powerCap.Color = PILL_BG_OFF
	end
end

local function triggerPressVisual(term: MountedTerminal)
	local now = os.clock()
	if term.pressStamp >= 0 and (now - term.pressStamp) < 0.22 then
		return
	end
	if not isCalm() then
		term.pressStamp = now
		Tangan.pressPCPower(term.powerCap.CFrame)
	end
end

-- Cetak tata letak tuts keyboard chiclet + numpad PPOB pada permukaan atas keyboard.
local function paintKeyboardDeck(plate: BasePart)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SablonKeyboard"
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(640, 205)
	sg.LightInfluence = 0.2
	sg.Active = false
	sg.Parent = plate

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = kbBody
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local keyBase = Color3.fromHex("3B4D50")
	local keyDark = Color3.fromHex("2A393C")
	local keyNum = Color3.fromHex("495D5E")
	local keyAccent = Color3.fromHex("157A56")
	local keyEsc = Color3.fromHex("C9643B")
	local inkText = Color3.fromHex("E6F0EC")

	local function addKey(x: number, y: number, w: number, h: number, col: Color3, lbl: string?)
		local k = Instance.new("Frame")
		k.Position = UDim2.fromOffset(x, y)
		k.Size = UDim2.fromOffset(w, h)
		k.BackgroundColor3 = col
		k.BorderSizePixel = 0
		k.Parent = bg
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(0, 4)
		cr.Parent = k
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromHex("162224")
		st.Thickness = 1.5
		st.Parent = k
		if lbl and lbl ~= "" then
			local t = Instance.new("TextLabel")
			t.Size = UDim2.fromScale(1, 1)
			t.BackgroundTransparency = 1
			t.AutoLocalize = false
			t.Font = Enum.Font.GothamBold
			t.TextSize = if #lbl > 2 then 9 else 11
			t.TextColor3 = inkText
			t.Text = lbl
			t.Parent = k
		end
	end

	-- Baris fungsi (F1..F12) + 3 LED status di kanan atas numpad
	addKey(12, 10, 30, 22, keyEsc, "ESC")
	for i = 1, 12 do
		local gap = math.floor((i - 1) / 4) * 8
		addKey(50 + (i - 1) * 32 + gap, 10, 28, 22, keyDark, "F" .. tostring(i))
	end
	for i = 0, 2 do
		local led = Instance.new("Frame")
		led.Position = UDim2.fromOffset(536 + i * 26, 16)
		led.Size = UDim2.fromOffset(10, 10)
		led.BackgroundColor3 = if i == 0 then LED_ON else Color3.fromHex("263537")
		led.BorderSizePixel = 0
		led.Parent = bg
		local lc = Instance.new("UICorner")
		lc.CornerRadius = UDim.new(0.5, 0)
		lc.Parent = led
	end

	-- Baris angka + Backspace
	local r1 = { "`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
	for i, ch in ipairs(r1) do
		addKey(12 + (i - 1) * 32, 42, 28, 30, keyBase, ch)
	end
	addKey(428, 42, 54, 30, keyDark, "DEL")

	-- Baris QWERTY
	addKey(12, 78, 44, 30, keyDark, "TAB")
	local r2 = { "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "[", "]" }
	for i, ch in ipairs(r2) do
		addKey(60 + (i - 1) * 32, 78, 28, 30, keyBase, ch)
	end
	addKey(444, 78, 38, 30, keyDark, "\\")

	-- Baris ASDF + ENTER hijau loket
	addKey(12, 114, 52, 30, keyDark, "CAPS")
	local r3 = { "A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "'" }
	for i, ch in ipairs(r3) do
		addKey(68 + (i - 1) * 32, 114, 28, 30, keyBase, ch)
	end
	addKey(420, 114, 62, 30, keyAccent, "ENTER")

	-- Baris ZXCV + Shift
	addKey(12, 150, 66, 30, keyDark, "SHIFT")
	local r4 = { "Z", "X", "C", "V", "B", "N", "M", ",", ".", "/" }
	for i, ch in ipairs(r4) do
		addKey(82 + (i - 1) * 32, 150, 28, 30, keyBase, ch)
	end
	addKey(402, 150, 80, 30, keyDark, "SHIFT")

	-- Baris Space + modifier
	addKey(12, 182, 42, 20, keyDark, "CTRL")
	addKey(58, 182, 38, 20, keyDark, "OS")
	addKey(100, 182, 40, 20, keyDark, "ALT")
	addKey(144, 182, 198, 20, keyBase, "")
	addKey(346, 182, 40, 20, keyDark, "ALT")
	addKey(390, 182, 92, 20, keyDark, "◀ ▼ ▶")

	-- Blok NumPad kanan (khas kasir PPOB untuk ketik manual IDPEL)
	local numRows = {
		{ "7", "8", "9", "+" },
		{ "4", "5", "6", "-" },
		{ "1", "2", "3", "OK" },
		{ "0", "00", ".", "OK" },
	}
	for rIdx, row in ipairs(numRows) do
		local yPos = 42 + (rIdx - 1) * 36
		local hKey = if rIdx == 4 then 26 else 30
		for cIdx, lbl in ipairs(row) do
			if rIdx == 4 and cIdx == 4 then
				continue
			end
			local isOk = lbl == "OK"
			local col = if isOk then keyAccent elseif cIdx == 4 then keyDark else keyNum
			local hUse = if isOk then 62 else hKey
			addKey(496 + (cIdx - 1) * 34, yPos, 30, hUse, col, lbl)
		end
	end
end

function MejaPC.mount(base: CFrame, folder: Folder): (Model, BasePart)
	if activeTerminal then
		activeTerminal.cleanup()
		activeTerminal = nil
	end

	local model = Instance.new("Model")
	model.Name = "TerminalLoket"
	-- Monitor dimundurkan sedikit & diturunkan ergonomis di atas meja agar keyboard + mouse
	-- masuk proporsional di depan layar layaknya workstation PC kasir sungguhan.
	local origin = base * cf(-2.65, 1.38, -0.92)
	local deskOrigin = base * cf(-2.65, 0, 0)

	local function piece(name: string, size: Vector3, pos: CFrame, color: Color3, material: Enum.Material?, round: boolean?)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = material or matte
		p.Color = color
		p.Size = size
		p.CFrame = origin * pos
		if round then
			p.Shape = Enum.PartType.Cylinder
		end
		p.Parent = model
		return p
	end

	local function deskPiece(name: string, size: Vector3, pos: CFrame, color: Color3, material: Enum.Material?, round: boolean?)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = material or matte
		p.Color = color
		p.Size = size
		p.CFrame = deskOrigin * pos
		if round then
			p.Shape = Enum.PartType.Cylinder
		end
		p.Parent = model
		return p
	end

	-- Alas monitor ramping + leher aluminium + engsel.
	piece("Bantalan", v(1.56, 0.036, 0.62), cf(0, -1.362, -0.10), black)
	piece("Alas", v(1.68, 0.056, 0.68), cf(0, -1.318, -0.10), ink, steel).CanQuery = true
	piece("Pelat", v(1.52, 0.022, 0.56), cf(0, -1.28, -0.11), edge, steel).CanQuery = true
	piece("Penyangga", v(0.32, 0.96, 0.18), cf(0, -0.80, -0.29), edge, steel).CanQuery = true
	piece("Rel", v(0.20, 0.74, 0.030), cf(0, -0.88, -0.19), trim, steel)
	piece("Engsel", v(0.62, 0.25, 0.25), cf(0, -0.34, -0.29), black, steel, true)
	local rumah = piece("Rumah", v(4.31, 2.24, 0.176), cf(0, -0.04, -0.18), ink)
	rumah.CastShadow = true
	rumah.CanQuery = true
	piece("TutupBelakang", v(2.40, 1.22, 0.118), cf(0, -0.115, -0.295), black)
	piece("LisLuar", v(4.44, 2.355, 0.088), cf(0, -0.042, -0.062), edge, steel).CanQuery = true
	piece("Bingkai", v(4.412, 2.325, 0.044), cf(0, -0.042, -0.016), ink).CanQuery = true

	local screen = piece("LayarKasir", v(4.25, 2.10, 0.026), CFrame.identity, black)
	screen.CanQuery = true
	model.PrimaryPart = screen

	-- Bibir bawah monitor bersih elegan + Post-it kuning fisik tulisan tangan Paman Hendra di dagu kiri.
	piece("BibirBawah", v(4.414, 0.172, 0.048), cf(0, -1.142, 0.006), black).CanQuery = true
	piece("EmblemTengah", v(0.24, 0.018, 0.008), cf(0, -1.142, 0.032), edge, steel)

	local postItCF = cf(-1.58, -1.186, 0.038) * ang(math.rad(-4), 0, math.rad(-3.5))
	piece("BayangPostIt", v(0.66, 0.22, 0.006), postItCF * cf(0.012, -0.012, -0.004), Color3.fromHex("050B0C"))
	local postIt = piece("PostItHendra", v(0.66, 0.22, 0.010), postItCF, Color3.fromHex("FCE97F"))
	local postGui = Instance.new("SurfaceGui")
	postGui.Name = "CatatanPostItHendra"
	postGui.Face = Enum.NormalId.Back
	postGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	postGui.CanvasSize = Vector2.new(264, 88)
	postGui.LightInfluence = 0.12
	postGui.Active = false
	postGui.Parent = postIt
	local postStrip = Instance.new("Frame")
	postStrip.Size = UDim2.fromOffset(264, 15)
	postStrip.BackgroundColor3 = Color3.fromHex("F0D354")
	postStrip.BorderSizePixel = 0
	postStrip.Parent = postGui

	local penInk = Color3.fromHex("1A365D")
	local redMarker = Color3.fromHex("B52B24")

	local postL1 = Instance.new("TextLabel")
	postL1.Position = UDim2.fromOffset(10, 14)
	postL1.Size = UDim2.fromOffset(92, 34)
	postL1.BackgroundTransparency = 1
	postL1.AutoLocalize = false
	postL1.Font = Enum.Font.IndieFlower
	postL1.TextScaled = true
	postL1.TextXAlignment = Enum.TextXAlignment.Left
	postL1.TextColor3 = penInk
	postL1.Text = "Cocokin"
	postL1.Parent = postGui

	-- Kata "NAMA" ditegaskan dengan PermanentMarker merah + lingkaran oval pulpen write-by-code tidak simetris
	local postNama = Instance.new("TextLabel")
	postNama.Position = UDim2.fromOffset(102, 13)
	postNama.Size = UDim2.fromOffset(78, 34)
	postNama.BackgroundTransparency = 1
	postNama.AutoLocalize = false
	postNama.Font = Enum.Font.PermanentMarker
	postNama.TextScaled = true
	postNama.TextColor3 = redMarker
	postNama.Rotation = -2
	postNama.Text = "NAMA"
	postNama.Parent = postGui

	for _, ovalSpec in { { x = 98, y = 12, w = 86, h = 35, rot = -2.5 }, { x = 100, y = 14, w = 83, h = 33, rot = 1.8 } } do
		local oval = Instance.new("Frame")
		oval.Position = UDim2.fromOffset(ovalSpec.x, ovalSpec.y)
		oval.Size = UDim2.fromOffset(ovalSpec.w, ovalSpec.h)
		oval.Rotation = ovalSpec.rot
		oval.BackgroundTransparency = 1
		oval.Parent = postGui
		local oc = Instance.new("UICorner")
		oc.CornerRadius = UDim.new(0.5, 0)
		oc.Parent = oval
		local os = Instance.new("UIStroke")
		os.Color = redMarker
		os.Thickness = 2
		os.Transparency = 0.15
		os.Parent = oval
	end

	local postL1Tail = Instance.new("TextLabel")
	postL1Tail.Position = UDim2.fromOffset(186, 14)
	postL1Tail.Size = UDim2.fromOffset(68, 34)
	postL1Tail.BackgroundTransparency = 1
	postL1Tail.AutoLocalize = false
	postL1Tail.Font = Enum.Font.IndieFlower
	postL1Tail.TextScaled = true
	postL1Tail.TextXAlignment = Enum.TextXAlignment.Left
	postL1Tail.TextColor3 = penInk
	postL1Tail.Text = "dulu"
	postL1Tail.Parent = postGui

	local postL2 = Instance.new("TextLabel")
	postL2.Position = UDim2.fromOffset(12, 48)
	postL2.Size = UDim2.fromOffset(242, 34)
	postL2.BackgroundTransparency = 1
	postL2.AutoLocalize = false
	postL2.Font = Enum.Font.IndieFlower
	postL2.TextScaled = true
	postL2.TextXAlignment = Enum.TextXAlignment.Left
	postL2.TextColor3 = penInk
	postL2.Text = "baru Bayar!  -Hendra"
	postL2.Parent = postGui

	-- Garis bawah pulpen ganda miring write-by-code di bawah "baru Bayar!"
	for idx, rot in { -1.6, 0.9 } do
		local ul = Instance.new("Frame")
		ul.Position = UDim2.fromOffset(14, 79 + (idx - 1) * 3)
		ul.Size = UDim2.fromOffset(118 - (idx - 1) * 10, 2)
		ul.Rotation = rot
		ul.BackgroundColor3 = penInk
		ul.BorderSizePixel = 0
		ul.Parent = postGui
	end

	-- Tombol Power pill ramping rata di dagu kanan-bawah bingkai (tidak menabrak LayarKasir,
	-- visual ramping ~0.125 stud dengan bidang sentuh transparan nyaman >= 44x44 px di HP).
	local capRestLocal = cf(1.86, -1.142, 0.038)
	local powerCap = piece("TombolDayaPC", v(0.50, 0.124, 0.032), capRestLocal, PILL_BG_OFF, steel)

	-- Bidang sentuh tombol daya dimulai di y = -1.056 (di bawah LayarKasir) turun ke celah bawah
	-- bingkai sehingga jari di HP mudah mengetuk (>= 45 px) sementara pill visual tetap ramping & rapi.
	local hitLocal = cf(1.86, -1.246, 0.056)
	local powerHit = piece("HitDayaPC", v(0.60, 0.38, 0.014), hitLocal, black, matte)
	powerHit.Transparency = 1
	powerHit.CanQuery = false

	local powerGui = Instance.new("SurfaceGui")
	powerGui.Name = "TombolDayaPCGui"
	powerGui.Face = Enum.NormalId.Back
	powerGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	powerGui.CanvasSize = Vector2.new(240, 152)
	powerGui.LightInfluence = 0
	powerGui.AlwaysOnTop = false
	powerGui.ResetOnSpawn = false
	powerGui.Active = false
	powerGui.Enabled = true
	powerGui.MaxDistance = 30
	powerGui.Adornee = powerHit
	powerGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local powerBtn = Instance.new("TextButton")
	powerBtn.Name = "PCPowerBtn"
	powerBtn.Size = UDim2.fromScale(1, 1)
	powerBtn.BackgroundTransparency = 1
	powerBtn.BorderSizePixel = 0
	powerBtn.AutoButtonColor = false
	powerBtn.Text = ""
	powerBtn.AutoLocalize = false
	powerBtn.Parent = powerGui

	-- Pill visual elegan tepat sejajar dagu bingkai monitor (tinggi 46/152 = 0.115 stud)
	local powerPill = Instance.new("Frame")
	powerPill.Name = "PowerPill"
	powerPill.Position = UDim2.fromOffset(18, 12)
	powerPill.Size = UDim2.fromOffset(204, 46)
	powerPill.BackgroundColor3 = PILL_BG_OFF
	powerPill.BorderSizePixel = 0
	powerPill.Parent = powerBtn

	local pillCorner = Instance.new("UICorner")
	pillCorner.CornerRadius = UDim.new(0.5, 0)
	pillCorner.Parent = powerPill

	local powerStroke = Instance.new("UIStroke")
	powerStroke.Color = LED_OFF
	powerStroke.Thickness = 3
	powerStroke.Parent = powerPill

	local powerDot = Instance.new("Frame")
	powerDot.Name = "LedDot"
	powerDot.Size = UDim2.fromOffset(18, 18)
	powerDot.Position = UDim2.fromOffset(16, 14)
	powerDot.BackgroundColor3 = LED_OFF
	powerDot.BorderSizePixel = 0
	powerDot.Parent = powerPill
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(0.5, 0)
	dotCorner.Parent = powerDot

	local powerLabel = Instance.new("TextLabel")
	powerLabel.Name = "PowerCaption"
	powerLabel.Size = UDim2.fromOffset(148, 42)
	powerLabel.Position = UDim2.fromOffset(42, 2)
	powerLabel.BackgroundTransparency = 1
	powerLabel.AutoLocalize = false
	powerLabel.RichText = false
	powerLabel.Font = Enum.Font.GothamBlack
	powerLabel.TextSize = 22
	powerLabel.TextXAlignment = Enum.TextXAlignment.Center
	powerLabel.TextColor3 = Color3.fromHex("FFF5D6")
	powerLabel.Text = "MATI"
	powerLabel.Parent = powerPill

	local powerEvent = Instance.new("BindableEvent")
	powerEvent.Name = "PowerPressed"
	powerEvent.Parent = model

	for _, side in { -1, 1 } do
		piece("TutupEngsel", v(0.035, 0.145, 0.145), cf(side * 0.315, -0.34, -0.29), trim, steel, true)
		piece("Sambungan", v(0.031, 2.256, 0.031), cf(side * 2.17, -0.04, 0.006), black)
	end

	-- === Perangkat Meja Kerja Workstation (Alas Meja, Keyboard Chiclet + Numpad, Mousepad & Mouse) ===
	-- Digeser sedikit ke kanan dalam area monitor agar sudut kiri-depan meja lapang untuk Buku Catatan Paman Hendra.
	deskPiece("AlasMejaPC", v(4.06, 0.014, 1.48), cf(0.18, 0.007, -0.58), matCol, fabric).CanQuery = true
	deskPiece("LisAlasMeja", v(4.06, 0.016, 0.020), cf(0.18, 0.008, 0.155), ochre, steel)

	-- Keyboard chiclet kasir miring ergonomis +6 derajat tepat di depan monitor.
	-- Catatan orientasi SurfaceGui Enum.NormalId.Top di Roblox: rotasi lokal Y = -90 derajat + Size(0.80, 0.014, 2.50)
	-- memetakan kanvas X (0..640) tepat kiri-ke-kanan (-X..+X meja) dan kanvas Y (0..205) belakang-ke-depan (-Z..+Z meja).
	local kbTilt = cf(-0.14, 0.056, -0.28) * ang(math.rad(6), 0, 0)
	local kbBodyPart = deskPiece("BodyKeyboard", v(2.58, 0.068, 0.86), kbTilt, kbBody, matte)
	kbBodyPart.CastShadow = true
	kbBodyPart.CanQuery = true
	deskPiece("LisKeyboard", v(2.60, 0.018, 0.88), kbTilt * cf(0, -0.022, 0), edge, steel)
	local kbPlatePart = deskPiece(
		"PelatKeyboard",
		v(0.80, 0.014, 2.50),
		kbTilt * cf(0, 0.036, 0) * ang(0, -math.pi * 0.5, 0),
		kbPlate,
		matte
	)
	kbPlatePart.CanQuery = true
	paintKeyboardDeck(kbPlatePart)
	deskPiece("KabelKeyboard", v(0.032, 0.024, 0.42), cf(-0.14, 0.024, -0.88), black, matte)

	-- Mousepad & Mouse optik ergonomis di kanan keyboard
	deskPiece("AlasMouse", v(0.86, 0.016, 0.86), cf(1.64, 0.016, -0.28), Color3.fromHex("112426"), fabric)
	deskPiece("LisMousepad", v(0.88, 0.012, 0.018), cf(1.64, 0.016, 0.145), Color3.fromHex("2A5A50"), matte)
	local mouseBase = cf(1.62, 0.058, -0.26) * ang(0, math.rad(-5), 0)
	deskPiece("BodiMouse", v(0.34, 0.072, 0.54), mouseBase, mouseBody, matte).CastShadow = true
	deskPiece("PunggungMouse", v(0.30, 0.044, 0.42), mouseBase * cf(0, 0.042, 0.03), kbPlate, matte)
	deskPiece("CelahKlikMouse", v(0.014, 0.012, 0.22), mouseBase * cf(0, 0.062, -0.14), black, matte)
	deskPiece("RodaScroll", v(0.038, 0.058, 0.058), mouseBase * cf(0, 0.062, -0.13), trim, steel, true)
	deskPiece("SensorMouse", v(0.24, 0.012, 0.026), mouseBase * cf(0, -0.022, 0.26), LED_ON, Enum.Material.Neon)
	deskPiece("KabelMouse", v(0.028, 0.020, 0.48), cf(1.58, 0.022, -0.74) * ang(0, math.rad(14), 0), black, matte)

	model:SetAttribute("PowerState", lastKnownPowerState)
	model:SetAttribute("CounterIndex", 1)
	model.Parent = folder

	local conns: { RBXScriptConnection } = {}
	local cleaned = false

	local term: MountedTerminal
	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(powerGui) then
			GuiService.SelectedObject = nil
		end
		if powerGui.Parent then
			powerGui:Destroy()
		end
		if activeTerminal == term then
			activeTerminal = nil
		end
	end

	term = {
		model = model,
		origin = origin,
		powerCap = powerCap,
		powerCapRestLocal = capRestLocal,
		powerHit = powerHit,
		powerHitRestLocal = hitLocal,
		powerGui = powerGui,
		powerBtn = powerBtn,
		powerPill = powerPill,
		powerStroke = powerStroke,
		powerLabel = powerLabel,
		powerDot = powerDot,
		powerEvent = powerEvent,
		powerState = normalizePowerState(lastKnownPowerState),
		pressStamp = -1,
		lastPressAt = 0,
		interactive = false,
		requestedInteractive = false,
		lastVisualAt = 0,
		conns = conns,
		cleanup = cleanup,
	}
	activeTerminal = term
	applyPowerVisual(term, os.clock())

	local function syncInteractiveForPhase()
		local tahap = Players.LocalPlayer:GetAttribute("KasirTahap")
		local blocked = (tahap == nil) or (tahap == "berkas") or (tahap == "struk") or (tahap == "laci")
		local effective = term.requestedInteractive and not blocked
		term.interactive = effective
		term.powerHit.CanQuery = effective
		term.powerGui.Active = effective
		term.powerBtn.Active = effective
	end

	table.insert(conns, Players.LocalPlayer:GetAttributeChangedSignal("KasirTahap"):Connect(syncInteractiveForPhase))

	table.insert(conns, model:GetAttributeChangedSignal("PowerState"):Connect(function()
		local nextState = normalizePowerState(model:GetAttribute("PowerState"))
		term.powerState = nextState
		lastKnownPowerState = nextState
		applyPowerVisual(term, os.clock())
	end))

	table.insert(conns, model:GetAttributeChangedSignal("PressPowerSeq"):Connect(function()
		triggerPressVisual(term)
	end))

	table.insert(conns, powerBtn.Activated:Connect(function()
		if cleaned or not term.interactive or GuiService.MenuIsOpen then
			return
		end
		local tahap = Players.LocalPlayer:GetAttribute("KasirTahap")
		if tahap == nil or tahap == "berkas" or tahap == "struk" or tahap == "laci" then
			return
		end
		local now = os.clock()
		if now - term.lastPressAt < 0.25 then
			return
		end
		term.lastPressAt = now
		Audio.play("sfx_ui_click")
		triggerPressVisual(term)

		local cIdx = tonumber(model:GetAttribute("CounterIndex")) or 1
		powerEvent:Fire(cIdx)
		if externalPowerCallback then
			externalPowerCallback(cIdx)
		elseif model:GetAttribute("PowerHandledExternally") ~= true then
			local remoteName = (RemotesContract.ClientToServer :: any).RequestPPOBAction or "RequestPPOBAction"
			ClientState.fireServer(remoteName, {
				action = "power_pc",
				counterIndex = cIdx,
			})
		end
	end))

	table.insert(conns, RunService.RenderStepped:Connect(function()
		if cleaned or not model.Parent then
			cleanup()
			return
		end
		local now = os.clock()
		if term.pressStamp >= 0 then
			local span = math.clamp((now - term.pressStamp) / 0.16, 0, 1)
			local push = -0.022 * math.sin(span * math.pi)
			powerCap.CFrame = origin * term.powerCapRestLocal * cf(0, 0, push)
			powerHit.CFrame = origin * term.powerHitRestLocal * cf(0, 0, push)
			if span >= 1 then
				term.pressStamp = -1
				powerCap.CFrame = origin * term.powerCapRestLocal
				powerHit.CFrame = origin * term.powerHitRestLocal
			end
		end
		if term.powerState ~= "ON" and not isCalm() and (now - term.lastVisualAt) >= 0.08 then
			local cam = workspace.CurrentCamera
			if term.interactive or (cam ~= nil and (cam.CFrame.Position - origin.Position).Magnitude <= 24) then
				term.lastVisualAt = now
				applyPowerVisual(term, now)
			end
		end
	end))

	table.insert(conns, model.Destroying:Connect(cleanup))

	return model, screen
end

function MejaPC.setPowerState(state: string)
	local norm = normalizePowerState(state)
	lastKnownPowerState = norm
	local term = activeTerminal
	if term and term.model.Parent then
		term.powerState = norm
		if term.model:GetAttribute("PowerState") ~= norm then
			term.model:SetAttribute("PowerState", norm)
		end
		applyPowerVisual(term, os.clock())
	end
end

function MejaPC.onPowerPressed(cb: ((number) -> ())?)
	externalPowerCallback = cb
end

function MejaPC.pressPower()
	local term = activeTerminal
	if term and term.model.Parent then
		local now = os.clock()
		if term.pressStamp >= 0 and (now - term.pressStamp) < 0.22 then
			return
		end
		Audio.play("sfx_ui_click")
		triggerPressVisual(term)
	end
end

function MejaPC.setPowerInteractive(enabled: boolean)
	local term = activeTerminal
	if term and term.model.Parent then
		term.requestedInteractive = enabled
		local tahap = Players.LocalPlayer:GetAttribute("KasirTahap")
		local blocked = (tahap == nil) or (tahap == "berkas") or (tahap == "struk") or (tahap == "laci")
		local effective = enabled and not blocked
		term.interactive = effective
		local hit = term.model:FindFirstChild("HitDayaPC")
		if hit and hit:IsA("BasePart") then
			hit.CanQuery = effective
		end
		term.powerGui.Active = effective
		term.powerBtn.Active = effective
	end
end

function MejaPC.setCounterIndex(counterIndex: number)
	local term = activeTerminal
	if term and term.model.Parent then
		term.model:SetAttribute("CounterIndex", counterIndex)
	end
end

function MejaPC.getPowerButton(): BasePart?
	local term = activeTerminal
	if term and term.powerCap.Parent then
		return term.powerCap
	end
	return nil
end

function MejaPC.display(parent: PlayerGui): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PPOB_Monitor"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(1110, 548)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Enabled = false
	gui.Active = true
	gui.MaxDistance = 30
	gui.Parent = parent
	return gui
end

return MejaPC
