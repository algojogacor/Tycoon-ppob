--!strict
-- PrinterFXController.luau
-- Menangani efek 3D Printer Dot Matrix 9-Pin & umpan balik audio-visual Milestone 2 + Milestone 3:
--   - Kertas struk 3D keluar bertahap dari PaperExit lengkap dengan nama custom `loketName`
--   - Partikel cetak halus & partikel selebrasi sukses saat serah terima struk
--   - Indikator LED printer/router & suara terpusat untuk QRIS, gangguan, tolak penipu, komisi pegawai
--   - Selebrasi M3: Struk Emas baru, Rebirth berhasil, Klaim Misi, Hadiah Harian, dan Kode Promo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local AudioController = require(script.Parent.AudioController)
local ClientState = require(script.Parent.ClientState)

local PrinterFXController = {}

local activeReceipts: { [string]: Model } = {}
local lastPrinterJamAt: { [string]: number } = {}

local function getKey(plotIndex: number, counterIndex: number): string
	return tostring(plotIndex) .. "_" .. tostring(counterIndex)
end

local function getPlotModel(plotIndex: number): Model?
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot_" .. tostring(plotIndex))
	if plot and plot:IsA("Model") then
		return plot
	end
	return nil
end

local function isPlotNearCamera(plotIndex: number, maxDist: number): boolean
	if plotIndex <= 0 then
		return true
	end
	local plot = getPlotModel(plotIndex)
	if not plot then
		return false
	end
	local plotPos = if plot.PrimaryPart then plot.PrimaryPart.Position else plot:GetPivot().Position
	local cam = Workspace.CurrentCamera
	if cam then
		return (cam.CFrame.Position - plotPos).Magnitude <= maxDist
	end
	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return (hrp.Position - plotPos).Magnitude <= maxDist
	end
	return false
end

local function clearPlotReceipts(plotIndex: number)
	local prefix = tostring(plotIndex) .. "_"
	for key, receipt in pairs(activeReceipts) do
		if string.sub(key, 1, #prefix) == prefix then
			activeReceipts[key] = nil
			if receipt and receipt.Parent then
				receipt:Destroy()
			end
		end
	end
end

local function getCounterParts(plotIndex: number, counterIndex: number): (Model?, BasePart?, BasePart?)
	local plot = getPlotModel(plotIndex)
	if not plot then
		return nil, nil, nil
	end
	local counters = plot:FindFirstChild("Counters")
	local counter = counters and counters:FindFirstChild("Counter_" .. tostring(counterIndex))
	if not counter then
		local expZones = plot:FindFirstChild("ExpansionZones")
		counter = expZones and expZones:FindFirstChild("Counter_" .. tostring(counterIndex), true)
	end
	if not counter then
		return nil, nil, nil
	end

	local printerAnchor = counter:FindFirstChild("PrinterAnchor")
	local activePrinter = printerAnchor and printerAnchor:FindFirstChild("ActivePrinter")
	local customerSpot = counter:FindFirstChild("CustomerSpot")
	local cashTrayAnchor = counter:FindFirstChild("CashTrayAnchor")

	return if activePrinter and activePrinter:IsA("Model") then activePrinter else nil,
		if customerSpot and customerSpot:IsA("BasePart") then customerSpot else nil,
		if cashTrayAnchor and cashTrayAnchor:IsA("BasePart") then cashTrayAnchor else nil
end

local function resolvePlotLoketName(plotIndex: number, payload: { [string]: any }?): string
	if payload and typeof(payload.loketName) == "string" and payload.loketName ~= "" then
		return payload.loketName
	end
	local plot = getPlotModel(plotIndex)
	if plot then
		local attr = plot:GetAttribute("CustomLoketName")
		if typeof(attr) == "string" and attr ~= "" then
			return attr
		end
	end
	if ClientState.getMyPlotIndex() == plotIndex then
		local stName = ClientState.getState().loketName
		if typeof(stName) == "string" and stName ~= "" then
			return stName
		end
	end
	return "LOKET PPOB"
end

local function setPrinterLedColor(printer: Model?, color: Color3)
	if not printer then
		return
	end
	local led = printer:FindFirstChild("StatusLED", true)
	if led and led:IsA("BasePart") then
		led.Color = color
	end
end

local function setPlotRouterLedColor(plotIndex: number, color: Color3)
	local plot = getPlotModel(plotIndex)
	if not plot then
		return
	end
	local routerBox = plot:FindFirstChild("Stage0_RouterWallBox", true) or plot:FindFirstChild("ActiveRouter", true)
	if routerBox then
		local led = routerBox:FindFirstChild("StatusLED", true)
		if led and led:IsA("BasePart") then
			led.Color = color
		end
	end
end

local function getPaperExitCFrame(printer: Model): CFrame
	local exitAtt = printer:FindFirstChild("PaperExit", true)
	if exitAtt and exitAtt:IsA("Attachment") then
		return exitAtt.WorldCFrame
	end
	local body = printer:FindFirstChild("PrinterBody") or printer.PrimaryPart
	if body and body:IsA("BasePart") then
		return body.CFrame * CFrame.new(0, 0.55, 0)
	end
	return printer:GetPivot()
end

-- Cetak nama custom loketName & garis dot-matrix pada kertas struk 3D
local function stampCustomLoketOn3DReceipt(sheet: BasePart, loketName: string, payload: { [string]: any }?)
	local titleUpper = string.upper(loketName)
	local svcText = if payload and typeof(payload.serviceName) == "string" and payload.serviceName ~= ""
		then string.upper(payload.serviceName)
		else "TRANSAKSI PPOB"
	local totalNum = if payload then tonumber(payload.totalBill) else nil
	local footerLine = if totalNum and totalNum > 0
		then FormatUtil.formatRupiah(totalNum) .. " • LUNAS"
		else "STRUK RESMI • LUNAS"

	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local existing = sheet:FindFirstChild("ReceiptInk_" .. face.Name)
		if existing then
			existing:Destroy()
		end
		local sg = Instance.new("SurfaceGui")
		sg.Name = "ReceiptInk_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 72
		sg.LightInfluence = 0.25
		sg.Parent = sheet

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(252, 252, 246)
		bg.BackgroundTransparency = 0.08
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local header = Instance.new("TextLabel")
		header.Name = "LoketNameInk"
		header.Size = UDim2.new(0.90, 0, 0.26, 0)
		header.Position = UDim2.new(0.05, 0, 0.08, 0)
		header.BackgroundTransparency = 1
		header.AutoLocalize = false
		header.RichText = false
		header.Font = Enum.Font.RobotoMono
		header.TextColor3 = Color3.fromRGB(22, 30, 36)
		header.TextScaled = true
		header.Text = titleUpper
		header.Parent = bg

		local divider = Instance.new("Frame")
		divider.Size = UDim2.new(0.86, 0, 0.025, 0)
		divider.Position = UDim2.new(0.07, 0, 0.36, 0)
		divider.BackgroundColor3 = Color3.fromRGB(36, 128, 92)
		divider.BorderSizePixel = 0
		divider.Parent = bg

		local body = Instance.new("TextLabel")
		body.Size = UDim2.new(0.90, 0, 0.24, 0)
		body.Position = UDim2.new(0.05, 0, 0.43, 0)
		body.BackgroundTransparency = 1
		body.AutoLocalize = false
		body.RichText = false
		body.Font = Enum.Font.RobotoMono
		body.TextColor3 = Color3.fromRGB(54, 62, 70)
		body.TextScaled = true
		body.Text = svcText
		body.Parent = bg

		local foot = Instance.new("TextLabel")
		foot.Size = UDim2.new(0.90, 0, 0.22, 0)
		foot.Position = UDim2.new(0.05, 0, 0.70, 0)
		foot.BackgroundTransparency = 1
		foot.AutoLocalize = false
		foot.RichText = false
		foot.Font = Enum.Font.RobotoMono
		foot.TextColor3 = Color3.fromRGB(19, 138, 99)
		foot.TextScaled = true
		foot.Text = footerLine
		foot.Parent = bg
	end
end

-- Partikel selebrasi ringan (emit sekali lalu bersih otomatis -> aman untuk FPS mobile!)
local function emitBurstParticles(worldPos: Vector3, primaryColor: Color3, secondaryColor: Color3, count: number)
	local p = Instance.new("Part")
	p.Name = "PPOB_BurstFX"
	p.Size = Vector3.new(0.25, 0.25, 0.25)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = CFrame.new(worldPos)
	p.Parent = Workspace

	local pe = Instance.new("ParticleEmitter")
	pe.Enabled = false
	pe.Color = ColorSequence.new(primaryColor, secondaryColor)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.65, 0.18),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.75, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(0.55, 0.95)
	pe.Speed = NumberRange.new(3.2, 6.8)
	pe.SpreadAngle = Vector2.new(65, 65)
	pe.Acceleration = Vector3.new(0, -10, 0)
	pe.RotSpeed = NumberRange.new(-160, 160)
	pe.Parent = p
	pe:Emit(count)

	task.delay(1.15, function()
		if p.Parent then
			p:Destroy()
		end
	end)
end

local function spawnFloatingPopup(
	worldPos: Vector3,
	mainText: string,
	mainColor: Color3,
	subText: string?,
	subColor: Color3?,
	_widthPx: number?,
	isOwnPlot: boolean?
)
	local anchor = Instance.new("Part")
	anchor.Name = "CashPopupAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Anchored = true
	anchor.CFrame = CFrame.new(worldPos)
	anchor.Parent = Workspace

	local own = isOwnPlot == true
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(4.2, 1.25)
	bb.AlwaysOnTop = own
	bb.MaxDistance = if own then 65 else 36
	bb.Adornee = anchor
	bb.Parent = anchor

	local mainLbl = Instance.new("TextLabel")
	mainLbl.Size = UDim2.fromScale(1, if subText then 0.58 else 0.85)
	mainLbl.BackgroundTransparency = 1
	mainLbl.AutoLocalize = false
	mainLbl.Text = mainText
	mainLbl.TextColor3 = mainColor
	mainLbl.TextStrokeTransparency = 0.2
	mainLbl.TextStrokeColor3 = Color3.fromRGB(16, 42, 32)
	mainLbl.Font = Enum.Font.GothamBlack
	mainLbl.TextScaled = true
	mainLbl.Parent = bb

	if subText and subText ~= "" then
		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.fromScale(1, 0.36)
		subLbl.Position = UDim2.fromScale(0, 0.60)
		subLbl.BackgroundTransparency = 1
		subLbl.AutoLocalize = false
		subLbl.Text = subText
		subLbl.TextColor3 = subColor or Color3.fromRGB(255, 210, 72)
		subLbl.TextStrokeTransparency = 0.25
		subLbl.TextStrokeColor3 = Color3.fromRGB(48, 36, 10)
		subLbl.Font = Enum.Font.GothamBold
		subLbl.TextScaled = true
		subLbl.Parent = bb
	end

	local tween = TweenService:Create(
		anchor,
		TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = anchor.CFrame * CFrame.new(0, 2.8, 0) }
	)
	tween:Play()
	task.delay(1.55, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function resolveEffectWorldPos(plotIndex: number, counterIndex: number, preferPlayer: boolean?): Vector3?
	if preferPlayer then
		local lp = Players.LocalPlayer
		local char = lp and lp.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp.Position + Vector3.new(0, 3.8, 0)
		end
	end
	if plotIndex > 0 then
		local _, customerSpot = getCounterParts(plotIndex, counterIndex)
		if customerSpot then
			return customerSpot.Position + Vector3.new(0, 4.9, 0)
		end
		local plot = getPlotModel(plotIndex)
		if plot and plot.PrimaryPart then
			return plot.PrimaryPart.Position + Vector3.new(0, 5.5, 0)
		end
	end
	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position + Vector3.new(0, 3.8, 0)
	end
	return nil
end

local function spawnCashPopup(plotIndex: number, counterIndex: number, totalCash: number, tip: number, isOwnPlot: boolean)
	local _, customerSpot = getCounterParts(plotIndex, counterIndex)
	if not customerSpot then
		return
	end
	local tipText = if tip > 0 then ("Tip +" .. FormatUtil.formatRupiah(tip)) else nil
	spawnFloatingPopup(
		customerSpot.Position + Vector3.new(0, 5.2, 0),
		"+" .. FormatUtil.formatRupiah(totalCash),
		Color3.fromRGB(38, 212, 134),
		tipText,
		Color3.fromRGB(255, 210, 72),
		nil,
		isOwnPlot
	)
end

local function handleDotMatrixStart(plotIndex: number, counterIndex: number, duration: number, payload: { [string]: any })
	local key = getKey(plotIndex, counterIndex)
	if activeReceipts[key] then
		activeReceipts[key]:Destroy()
		activeReceipts[key] = nil
	end

	local printer = getCounterParts(plotIndex, counterIndex)
	if not printer then
		return
	end

	local isOwnPlot = ClientState.getMyPlotIndex() == plotIndex
	setPrinterLedColor(printer, Color3.fromRGB(245, 178, 38))
	if isOwnPlot and payload.isEmployee ~= true then
		AudioController.play("sfx_dotmatrix_print")
	end

	if not isOwnPlot and not isPlotNearCamera(plotIndex, 85) then
		return
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local misc = assets and assets:FindFirstChild("Misc")
	local receiptsFolder = assets and assets:FindFirstChild("Receipts")
	local prefab = (misc and misc:FindFirstChild("receipt_paper"))
		or (receiptsFolder and receiptsFolder:FindFirstChild("receipt_paper"))
	if not prefab or not prefab:IsA("Model") then
		return
	end

	local receipt = prefab:Clone()
	receipt.Name = "ActiveReceipt_" .. key
	local sheet = (receipt:FindFirstChild("Sheet") or receipt.PrimaryPart) :: BasePart?
	local fullWidth = if sheet then sheet.Size.X else 1.12
	local fullHeight = if sheet then math.max(1.35, sheet.Size.Y) else 1.42
	local fullThick = if sheet then math.min(0.08, sheet.Size.Z) else 0.045

	if sheet then
		local loketName = resolvePlotLoketName(plotIndex, payload)
		stampCustomLoketOn3DReceipt(sheet, loketName, payload)
	end

	-- Miring sedikit ke belakang (-16 deg) keluar tegak dari celah atas PaperExit printer dot matrix
	local baseCf = getPaperExitCFrame(printer) * CFrame.Angles(math.rad(-16), 0, 0)
	local startH = 0.24
	if sheet then
		sheet.Size = Vector3.new(fullWidth, startH, fullThick)
	end
	receipt:PivotTo(baseCf * CFrame.new(0, startH * 0.5 - 0.08, 0))
	receipt.Parent = printer
	activeReceipts[key] = receipt

	-- Partikel titik cetak halus dari nozzle PaperExit
	emitBurstParticles(baseCf.Position + Vector3.new(0, 0.25, 0), Color3.fromRGB(252, 250, 236), Color3.fromRGB(168, 224, 198), 6)

	-- Ekstrusi kertas keluar bertahap ke atas ala tractor-feed dot matrix 9-pin (tanpa celah melayang!)
	task.spawn(function()
		local steps = 8
		local stepDelay = math.max(0.10, duration / steps)
		for i = 1, steps do
			if activeReceipts[key] ~= receipt or not receipt.Parent then
				return
			end
			local progress = i / steps
			local curH = startH + (fullHeight - startH) * progress
			local jitterX = if i % 2 == 0 then 0.028 else -0.028
			if sheet then
				sheet.Size = Vector3.new(fullWidth, curH, fullThick)
			end
			receipt:PivotTo(baseCf * CFrame.new(jitterX, curH * 0.5 - 0.08, 0))
			if i == 4 then
				emitBurstParticles(baseCf.Position + Vector3.new(0, 0.45, 0), Color3.fromRGB(255, 252, 240), Color3.fromRGB(186, 238, 206), 4)
			end
			task.wait(stepDelay)
		end
		if activeReceipts[key] == receipt and receipt.Parent then
			if sheet then
				sheet.Size = Vector3.new(fullWidth, fullHeight, fullThick)
			end
			receipt:PivotTo(baseCf * CFrame.new(0, fullHeight * 0.5 - 0.08, 0))
		end
	end)
end

local function handleDotMatrixDone(plotIndex: number, counterIndex: number, payload: { [string]: any })
	local printer = getCounterParts(plotIndex, counterIndex)
	setPrinterLedColor(printer, Color3.fromRGB(46, 204, 113))
	if ClientState.getMyPlotIndex() == plotIndex and payload.isEmployee ~= true then
		AudioController.stop("sfx_dotmatrix_print")
		AudioController.play("sfx_pc_ding")
	end
end

local function handleHandover(plotIndex: number, counterIndex: number, payload: { [string]: any })
	local key = getKey(plotIndex, counterIndex)
	local receipt = activeReceipts[key]
	activeReceipts[key] = nil

	local isOwnPlot = ClientState.getMyPlotIndex() == plotIndex
	if isOwnPlot then
		AudioController.stop("sfx_dotmatrix_print")
		if payload.isEmployee ~= true then
			AudioController.play("sfx_paper_tear")
			AudioController.play("sfx_coin_reward")
		end
	end

	local nearFx = isOwnPlot or isPlotNearCamera(plotIndex, 85)
	if not nearFx then
		if receipt and receipt.Parent then
			receipt:Destroy()
		end
		return
	end

	local _, customerSpot = getCounterParts(plotIndex, counterIndex)
	if receipt and receipt.Parent then
		if customerSpot then
			local startCf = receipt:GetPivot()
			local endPos = customerSpot.Position + Vector3.new(0, 3.6, 0)
			task.spawn(function()
				for i = 1, 10 do
					if not receipt.Parent then
						return
					end
					local alpha = i / 10
					local pos = startCf.Position:Lerp(endPos, alpha)
					receipt:PivotTo(CFrame.new(pos) * startCf.Rotation)
					task.wait(0.025)
				end
				if receipt.Parent then
					receipt:Destroy()
				end
			end)
		else
			receipt:Destroy()
		end
	end

	-- Partikel sukses emas-emerald di atas loket
	if customerSpot then
		emitBurstParticles(
			customerSpot.Position + Vector3.new(0, 4.4, 0),
			Color3.fromRGB(38, 212, 134),
			Color3.fromRGB(255, 212, 66),
			14
		)
	end

	local totalCash = tonumber(payload.totalCashEarned) or 0
	local tip = tonumber(payload.tip) or 0
	if totalCash > 0 then
		spawnCashPopup(plotIndex, counterIndex, totalCash, tip, isOwnPlot)
	end
end

function PrinterFXController.init()
	ClientState.onFX(function(packet)
		local kind = packet.kind
		local plotIndex = tonumber(packet.plotIndex) or 0
		local counterIndex = tonumber(packet.counterIndex) or 1
		local payload = packet.payload or {}
		local isOwnPlot = ClientState.getMyPlotIndex() == plotIndex

		if kind == "dotmatrix_start" then
			handleDotMatrixStart(plotIndex, counterIndex, tonumber(payload.duration) or 2.0, payload)
		elseif kind == "dotmatrix_done" then
			handleDotMatrixDone(plotIndex, counterIndex, payload)
		elseif kind == "handover" then
			handleHandover(plotIndex, counterIndex, payload)
		elseif kind == "upgrade_bought" then
			if isOwnPlot then
				AudioController.play("sfx_upgrade_buy")
			end
		elseif kind == "qris_scan_start" or kind == "qris_paid" or kind == "qris_success" or kind == "qris_beep" then
			if isOwnPlot then
				AudioController.play("sfx_qris_beep")
			end
		elseif kind == "payment_accepted" then
			if isOwnPlot then
				local m = string.lower(tostring(payload.method or payload.paymentMethod or ""))
				if m == "qris" then
					AudioController.play("sfx_qris_beep")
				else
					AudioController.play("sfx_pc_ding")
				end
			end
		elseif kind == "speed_boost_hit" or kind == "exact_cash_accepted" then
			if isOwnPlot then
				AudioController.play("sfx_pc_ding")
			end
		elseif kind == "cash_exchanged" then
			if isOwnPlot then
				AudioController.play("sfx_cash_drawer")
			end
		elseif kind == "loket_closed" then
			clearPlotReceipts(plotIndex)
			if isOwnPlot then
				AudioController.stop("sfx_dotmatrix_print")
			end
		elseif kind == "paper_jam" or kind == "printer_jammed" or (kind == "disruption_started" and payload.kind == "PRINTER_JAMMED") then
			local printer = getCounterParts(plotIndex, counterIndex)
			setPrinterLedColor(printer, Color3.fromRGB(224, 52, 52))
			if isOwnPlot then
				AudioController.stop("sfx_dotmatrix_print")
				local jamKey = getKey(plotIndex, counterIndex)
				local now = os.clock()
				if kind == "printer_jammed" then
					lastPrinterJamAt[jamKey] = now
					AudioController.play("sfx_printer_jam")
				elseif kind == "paper_jam" then
					if (now - (lastPrinterJamAt[jamKey] or 0)) > 0.6 then
						AudioController.play("sfx_printer_jam")
					end
				end
			end
		elseif kind == "fraud_scammed" then
			if isOwnPlot then
				AudioController.play("sfx_customer_angry")
			end
		elseif kind == "pc_stalled" or kind == "router_down" or kind == "mcb_jeglek" or kind == "disruption_started" then
			if kind == "router_down" or payload.kind == "ROUTER_DOWN" then
				setPlotRouterLedColor(plotIndex, Color3.fromRGB(224, 52, 52))
			end
			local isInfra = (kind == "router_down" or kind == "mcb_jeglek" or payload.kind == "ROUTER_DOWN" or payload.kind == "MCB_JEGLEK")
			if isOwnPlot and (not isInfra or isPlotNearCamera(plotIndex, 75)) then
				AudioController.play("sfx_pc_lag")
			end
		elseif kind == "disruption_fixed" then
			local printer = getCounterParts(plotIndex, counterIndex)
			setPrinterLedColor(printer, Color3.fromRGB(46, 204, 113))
			setPlotRouterLedColor(plotIndex, Color3.fromRGB(46, 214, 114))
			if isOwnPlot then
				AudioController.play("sfx_pc_ding")
			end
		elseif kind == "fraud_rejected" then
			if isOwnPlot then
				AudioController.play("sfx_coin_reward")
			end
			if isOwnPlot or isPlotNearCamera(plotIndex, 85) then
				local _, customerSpot = getCounterParts(plotIndex, counterIndex)
				if customerSpot then
					emitBurstParticles(customerSpot.Position + Vector3.new(0, 4.2, 0), Color3.fromRGB(46, 212, 134), Color3.fromRGB(255, 224, 92), 10)
					spawnFloatingPopup(
						customerSpot.Position + Vector3.new(0, 5.1, 0),
						"MODUSAN DITOLAK!",
						Color3.fromRGB(38, 212, 134),
						"+Reputasi Amanah",
						Color3.fromRGB(255, 216, 76),
						nil,
						isOwnPlot
					)
				end
			end
		elseif kind == "vip_spawned" then
			if isOwnPlot then
				AudioController.play("sfx_vip_spawn")
			end
		elseif kind == "customer_angry" then
			if isOwnPlot then
				AudioController.play("sfx_customer_angry")
			end
		elseif kind == "tray_collected" then
			if isOwnPlot then
				AudioController.play("sfx_coin_reward")
			end
			if isOwnPlot or isPlotNearCamera(plotIndex, 85) then
				local amt = tonumber(payload.amount) or tonumber(payload.totalCash) or 0
				local _, customerSpot, cashTrayAnchor = getCounterParts(plotIndex, counterIndex)
				local anchorPart = cashTrayAnchor or customerSpot
				if anchorPart and amt > 0 then
					emitBurstParticles(anchorPart.Position + Vector3.new(0, 1.8, 0), Color3.fromRGB(255, 210, 68), Color3.fromRGB(38, 212, 134), 12)
					spawnFloatingPopup(
						anchorPart.Position + Vector3.new(0, 3.0, 0),
						"+" .. FormatUtil.formatRupiah(amt),
						Color3.fromRGB(255, 214, 72),
						"Komisi Pegawai Diambil!",
						Color3.fromRGB(38, 212, 134),
						nil,
						isOwnPlot
					)
				end
			end
		elseif kind == "golden_receipt_unlocked" then
			local forSelf = isOwnPlot or plotIndex == 0
			if forSelf then
				AudioController.play("sfx_vip_spawn")
				AudioController.play("sfx_coin_reward")
			end
			if forSelf or isPlotNearCamera(plotIndex, 85) then
				local fxPos = resolveEffectWorldPos(plotIndex, counterIndex, false)
				if fxPos then
					emitBurstParticles(fxPos, Color3.fromRGB(255, 214, 52), Color3.fromRGB(38, 212, 134), 22)
					local archLabel = if typeof(payload.title) == "string" and payload.title ~= ""
						then payload.title
						elseif typeof(payload.roleLabel) == "string" and payload.roleLabel ~= "" then payload.roleLabel
						elseif typeof(payload.archetypeName) == "string" and payload.archetypeName ~= "" then payload.archetypeName
						elseif typeof(payload.displayName) == "string" and payload.displayName ~= "" then payload.displayName
						else "Buku Warga Kampung"
					spawnFloatingPopup(
						fxPos + Vector3.new(0, 0.7, 0),
						"★ STRUK EMAS BARU! (+1% Komisi)",
						Color3.fromRGB(255, 216, 56),
						archLabel,
						Color3.fromRGB(160, 248, 206),
						300,
						forSelf
					)
				end
			end
		elseif kind == "rebirth_completed" then
			local forSelf = isOwnPlot or plotIndex == 0
			clearPlotReceipts(plotIndex)
			if forSelf then
				AudioController.stop("sfx_dotmatrix_print")
				AudioController.play("sfx_upgrade_buy")
				AudioController.play("sfx_vip_spawn")
			end
			if forSelf or isPlotNearCamera(plotIndex, 85) then
				local fxPos = resolveEffectWorldPos(plotIndex, 1, forSelf)
				if fxPos then
					emitBurstParticles(fxPos, Color3.fromRGB(255, 212, 56), Color3.fromRGB(34, 208, 132), 26)
					task.delay(0.25, function()
						emitBurstParticles(fxPos + Vector3.new(0, 1.0, 0), Color3.fromRGB(255, 244, 180), Color3.fromRGB(255, 190, 28), 18)
					end)
					local rTitle = if typeof(payload.rebirthTitle) == "string" and payload.rebirthTitle ~= ""
						then payload.rebirthTitle
						elseif typeof(payload.title) == "string" and payload.title ~= "" then payload.title
						else ClientState.getRebirthTitle()
					local rMult = tonumber(payload.rebirthMultiplier) or tonumber(payload.multiplier) or ClientState.getRebirthMultiplier()
					spawnFloatingPopup(
						fxPos + Vector3.new(0, 0.8, 0),
						"REBIRTH BERHASIL! " .. string.upper(rTitle),
						Color3.fromRGB(255, 218, 62),
						string.format("Komisi Permanen ×%.2f!", rMult),
						Color3.fromRGB(142, 248, 198),
						320,
						forSelf
					)
				end
			end
		elseif kind == "quest_claimed" then
			local forSelf = isOwnPlot or plotIndex == 0
			if forSelf then
				AudioController.play("sfx_coin_reward")
			end
			if forSelf or isPlotNearCamera(plotIndex, 85) then
				local fxPos = resolveEffectWorldPos(plotIndex, counterIndex, forSelf)
				if fxPos then
					emitBurstParticles(fxPos, Color3.fromRGB(38, 212, 134), Color3.fromRGB(255, 214, 68), 14)
					local rewardCash = tonumber(payload.rewardCash) or tonumber(payload.cash) or 0
					local rewardRep = tonumber(payload.rewardRep) or tonumber(payload.reputation) or 0
					local boostSec = tonumber(payload.boostSec) or 0
					local isPromoCode = typeof(payload.code) == "string" and payload.code ~= ""
					local mainTxt: string
					if isPromoCode then
						mainTxt = if rewardCash > 0
							then ("KODE PROMO! +" .. FormatUtil.formatRupiah(rewardCash))
							else "KODE PROMO BERHASIL!"
					elseif rewardCash > 0 then
						mainTxt = "MISI SELESAI! +" .. FormatUtil.formatRupiah(rewardCash)
					else
						mainTxt = "MISI SELESAI!"
					end
					local subTxt: string
					if boostSec > 0 then
						subTxt = string.format("Boost Komisi 2x (%d Menit)!", math.max(1, math.floor(boostSec / 60)))
					elseif rewardRep > 0 then
						subTxt = string.format("+%d Reputasi Kampung", rewardRep)
					elseif isPromoCode then
						subTxt = "Kode: " .. tostring(payload.code)
					elseif typeof(payload.title) == "string" and payload.title ~= "" then
						subTxt = payload.title
					else
						subTxt = "Hadiah Misi Diklaim!"
					end
					spawnFloatingPopup(
						fxPos + Vector3.new(0, 0.5, 0),
						mainTxt,
						Color3.fromRGB(48, 224, 144),
						subTxt,
						Color3.fromRGB(255, 216, 72),
						275,
						forSelf
					)
				end
			end
		elseif kind == "daily_claimed" then
			local forSelf = isOwnPlot or plotIndex == 0
			if forSelf then
				AudioController.play("sfx_coin_reward")
				AudioController.play("sfx_pc_ding")
			end
			if forSelf or isPlotNearCamera(plotIndex, 85) then
				local fxPos = resolveEffectWorldPos(plotIndex, counterIndex, forSelf)
				if fxPos then
					emitBurstParticles(fxPos, Color3.fromRGB(255, 212, 62), Color3.fromRGB(38, 212, 134), 18)
					local dayNum = math.max(1, math.floor(tonumber(payload.day) or tonumber(payload.dailyStreak) or ClientState.getDailyStreak()))
					local rewardCash = tonumber(payload.rewardCash) or tonumber(payload.cash) or 0
					local subTxt = if typeof(payload.rewardLabel) == "string" and payload.rewardLabel ~= ""
						then payload.rewardLabel
						elseif typeof(payload.label) == "string" and payload.label ~= "" then payload.label
						elseif rewardCash > 0 then ("+" .. FormatUtil.formatRupiah(rewardCash))
						else "Streak Harian Bertambah!"
					spawnFloatingPopup(
						fxPos + Vector3.new(0, 0.6, 0),
						string.format("★ HADIAH HARI KE-%d!", dayNum),
						Color3.fromRGB(255, 216, 64),
						subTxt,
						Color3.fromRGB(142, 248, 198),
						270,
						forSelf
					)
				end
			end
		elseif kind == "code_redeemed" then
			local forSelf = isOwnPlot or plotIndex == 0
			if forSelf then
				AudioController.play("sfx_coin_reward")
			end
			if forSelf or isPlotNearCamera(plotIndex, 85) then
				local fxPos = resolveEffectWorldPos(plotIndex, counterIndex, forSelf)
				if fxPos then
					emitBurstParticles(fxPos, Color3.fromRGB(255, 214, 68), Color3.fromRGB(38, 212, 134), 16)
					local subTxt = if typeof(payload.rewardLabel) == "string" and payload.rewardLabel ~= ""
						then payload.rewardLabel
						elseif typeof(payload.code) == "string" and payload.code ~= "" then ("Kode: " .. payload.code)
						else "Hadiah Promo Masuk!"
					spawnFloatingPopup(
						fxPos + Vector3.new(0, 0.5, 0),
						"KODE PROMO BERHASIL!",
						Color3.fromRGB(48, 224, 144),
						subTxt,
						Color3.fromRGB(255, 216, 72),
						260,
						forSelf
					)
				end
			end
		end
	end)
end

return PrinterFXController
