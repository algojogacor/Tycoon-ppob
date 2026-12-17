--!strict
-- PrinterFXController.luau
-- Menangani efek 3D Printer Dot Matrix 9-Pin (kertas struk keluar bertahap dari PaperExit,
-- indikator LED status, serah terima struk, dan angka komisi melayang di atas loket).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local ClientState = require(script.Parent.ClientState)
local AudioController = require(script.Parent.AudioController)

local PrinterFXController = {}

local activeReceipts: { [string]: Model } = {}

local function getKey(plotIndex: number, counterIndex: number): string
	return tostring(plotIndex) .. "_" .. tostring(counterIndex)
end

local function getCounterParts(plotIndex: number, counterIndex: number): (Model?, BasePart?)
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot_" .. tostring(plotIndex))
	local counters = plot and plot:FindFirstChild("Counters")
	local counter = counters and counters:FindFirstChild("Counter_" .. tostring(counterIndex))
	if not counter then
		return nil, nil
	end

	local printerAnchor = counter:FindFirstChild("PrinterAnchor")
	local activePrinter = printerAnchor and printerAnchor:FindFirstChild("ActivePrinter")
	local customerSpot = counter:FindFirstChild("CustomerSpot")

	return if activePrinter and activePrinter:IsA("Model") then activePrinter else nil,
		if customerSpot and customerSpot:IsA("BasePart") then customerSpot else nil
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

local function spawnCashPopup(plotIndex: number, counterIndex: number, totalCash: number, tip: number)
	local _, customerSpot = getCounterParts(plotIndex, counterIndex)
	if not customerSpot then
		return
	end

	local anchor = Instance.new("Part")
	anchor.Name = "CashPopupAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.Anchored = true
	anchor.CFrame = CFrame.new(customerSpot.Position + Vector3.new(0, 5.2, 0))
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 58)
	bb.AlwaysOnTop = true
	bb.Adornee = anchor
	bb.Parent = anchor

	local mainLbl = Instance.new("TextLabel")
	mainLbl.Size = UDim2.fromScale(1, 0.6)
	mainLbl.BackgroundTransparency = 1
	mainLbl.Text = "+" .. FormatUtil.formatRupiah(totalCash)
	mainLbl.TextColor3 = Color3.fromRGB(38, 212, 134)
	mainLbl.TextStrokeTransparency = 0.2
	mainLbl.TextStrokeColor3 = Color3.fromRGB(16, 42, 32)
	mainLbl.Font = Enum.Font.GothamBlack
	mainLbl.TextScaled = true
	mainLbl.Parent = bb

	if tip > 0 then
		local tipLbl = Instance.new("TextLabel")
		tipLbl.Size = UDim2.fromScale(1, 0.36)
		tipLbl.Position = UDim2.fromScale(0, 0.62)
		tipLbl.BackgroundTransparency = 1
		tipLbl.Text = "Tip +" .. FormatUtil.formatRupiah(tip)
		tipLbl.TextColor3 = Color3.fromRGB(255, 210, 72)
		tipLbl.TextStrokeTransparency = 0.25
		tipLbl.TextStrokeColor3 = Color3.fromRGB(48, 36, 10)
		tipLbl.Font = Enum.Font.GothamBold
		tipLbl.TextScaled = true
		tipLbl.Parent = bb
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

local function handleDotMatrixStart(plotIndex: number, counterIndex: number, duration: number)
	local key = getKey(plotIndex, counterIndex)
	if activeReceipts[key] then
		activeReceipts[key]:Destroy()
		activeReceipts[key] = nil
	end

	local printer = getCounterParts(plotIndex, counterIndex)
	if not printer then
		return
	end

	setPrinterLedColor(printer, Color3.fromRGB(245, 178, 38))
	if ClientState.getMyPlotIndex() == plotIndex then
		AudioController.play("sfx_dotmatrix_print")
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

	-- Miring sedikit ke belakang (-16 deg) keluar tegak dari celah atas PaperExit printer dot matrix
	local baseCf = getPaperExitCFrame(printer) * CFrame.Angles(math.rad(-16), 0, 0)
	local startH = 0.24
	if sheet then
		sheet.Size = Vector3.new(fullWidth, startH, fullThick)
	end
	receipt:PivotTo(baseCf * CFrame.new(0, startH * 0.5 - 0.08, 0))
	receipt.Parent = printer
	activeReceipts[key] = receipt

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
			local jitterX = if i % 2 == 0 then 0.025 else -0.025
			if sheet then
				sheet.Size = Vector3.new(fullWidth, curH, fullThick)
			end
			receipt:PivotTo(baseCf * CFrame.new(jitterX, curH * 0.5 - 0.08, 0))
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

local function handleDotMatrixDone(plotIndex: number, counterIndex: number)
	local printer = getCounterParts(plotIndex, counterIndex)
	setPrinterLedColor(printer, Color3.fromRGB(46, 204, 113))
	if ClientState.getMyPlotIndex() == plotIndex then
		AudioController.stop("sfx_dotmatrix_print")
		AudioController.play("sfx_pc_ding")
	end
end

local function handleHandover(plotIndex: number, counterIndex: number, payload: { [string]: any })
	local key = getKey(plotIndex, counterIndex)
	local receipt = activeReceipts[key]
	activeReceipts[key] = nil

	if ClientState.getMyPlotIndex() == plotIndex then
		AudioController.play("sfx_paper_tear")
		AudioController.play("sfx_coin_reward")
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

	local totalCash = tonumber(payload.totalCashEarned) or 0
	local tip = tonumber(payload.tip) or 0
	if totalCash > 0 then
		spawnCashPopup(plotIndex, counterIndex, totalCash, tip)
	end
end

function PrinterFXController.init()
	ClientState.onFX(function(packet)
		local kind = packet.kind
		local plotIndex = tonumber(packet.plotIndex) or 0
		local counterIndex = tonumber(packet.counterIndex) or 1
		local payload = packet.payload or {}

		if kind == "dotmatrix_start" then
			handleDotMatrixStart(plotIndex, counterIndex, tonumber(payload.duration) or 2.0)
		elseif kind == "dotmatrix_done" then
			handleDotMatrixDone(plotIndex, counterIndex)
		elseif kind == "handover" then
			handleHandover(plotIndex, counterIndex, payload)
		elseif kind == "upgrade_bought" then
			if ClientState.getMyPlotIndex() == plotIndex then
				AudioController.play("sfx_upgrade_buy")
			end
		end
	end)
end

return PrinterFXController
