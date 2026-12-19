--!strict
-- Satu pengendali kamera dan kursi untuk tiga alat di meja lokal.
-- Tidak mengirim data transaksi. Hanya InteractionController yang boleh memulai sesi.
local Players = game:GetService("Players")
local Gui = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local Prompts = game:GetService("ProximityPromptService")
local PC = require(script.Parent.UI.CounterPCModal)
local MejaPC = require(script.Parent.UI.MejaPC)
local Berkas = require(script.Parent.UI.BerkasMeja)
local Cash = require(script.Parent.UI.PaymentModal)
local Printer = require(script.Parent.UI.ReceiptModal)
local Theme = require(script.Parent.UI.Theme)
local ClientState = require(script.Parent.ClientState)
local Tangan = require(script.Parent.TanganKasir)
local VoiceDict = require(script.Parent.VoiceDictationController)
local pl = Players.LocalPlayer
local View = {}
local BIND = "PPOB_KameraKasir"
local base = CFrame.identity
local desk: Folder? = nil
local equipment: Folder? = nil
local prepared: Instance? = nil
local toolsConns: {RBXScriptConnection} = {}
local layer: ScreenGui? = nil
local subject: Humanoid? = nil
local usedBangku = false
local nextButton: TextButton? = nil
local exitBtn: TextButton? = nil
local deskSwitchBtn: TextButton? = nil
local bookBtn: TextButton? = nil
local docZoomBtn: TextButton? = nil
local berkasActionBar: Frame? = nil
local spokenBar: Frame? = nil
local spokenHeaderLbl: TextLabel? = nil
local spokenAudioBadge: TextLabel? = nil
local spokenDigitsLbl: TextLabel? = nil
local spokenDigitsConstraint: UITextSizeConstraint? = nil
local spokenTextLbl: TextLabel? = nil
local spokenAskBtn: TextButton? = nil
local spokenCloseBtn: TextButton? = nil
local lastPhaseSwitchAt = 0
local lastLisanCustomerId = ""
local lastActiveCustomerId = ""
local lastClarifySpokenSeq = 0
local phase = ""
local desired = ""
local activeCounterIdx = 1
local enterAt = 0
local startAt, duration, oldFov, fromFov = 0,0,70,70
local fromCF, fromFocus, original, originalFocus = CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity
type ConcealedPartState = {
	ltm: number,
	collide: boolean,
	touch: boolean,
	query: boolean,
}
local hidden: {[BasePart]: ConcealedPartState} = {}
local chairHidden: {[BasePart]: number} = {}
local disabled: {[LayerCollector]: boolean} = {}
local conns: {RBXScriptConnection} = {}
local promptState = true
local function calm(): boolean
	return Gui.ReducedMotionEnabled or pl:GetAttribute("KasirTanpaGerak")==true
end

local function getBangku(): any?
	local mod = script.Parent:FindFirstChild("BangkuController")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

local function conceal(obj: Instance)
	if obj:IsA("BasePart") then
		if hidden[obj] == nil then
			hidden[obj] = {
				ltm = obj.LocalTransparencyModifier,
				collide = obj.CanCollide,
				touch = obj.CanTouch,
				query = obj.CanQuery,
			}
		end
		obj.LocalTransparencyModifier = 1
		obj.CanCollide = false
		obj.CanTouch = false
		obj.CanQuery = false
	elseif obj:IsA("SurfaceGui") or obj:IsA("BillboardGui") then
		if disabled[obj] == nil then disabled[obj] = obj.Enabled end
		obj.Enabled = false
	end
end

local function coverDevice(obj: Instance)
	conceal(obj)
	for _,i in obj:GetDescendants() do conceal(i) end
	table.insert(toolsConns,obj.DescendantAdded:Connect(conceal))
	table.insert(toolsConns,obj.DescendantRemoving:Connect(function(i)
		if i:IsA("BasePart") then hidden[i]=nil
		elseif i:IsA("SurfaceGui") or i:IsA("BillboardGui") then disabled[i]=nil end
	end))
end

local function unload()
	if not equipment then return end
	for _,c in toolsConns do c:Disconnect() end
	table.clear(toolsConns)
	for part,was in hidden do
		if part.Parent then
			part.LocalTransparencyModifier = was.ltm
			part.CanCollide = was.collide
			part.CanTouch = was.touch
			part.CanQuery = was.query
		end
	end
	for g,was in disabled do if g.Parent then g.Enabled=was end end
	table.clear(hidden)
	table.clear(disabled)
	PC.unmount()
	Printer.unmount()
	Berkas.unmount()
	equipment:Destroy()
	equipment,prepared=nil,nil
end

-- Tampilkan alat yang sama saat mendekat, duduk dan berdiri. Fungsi ini
-- tidak menyentuh kamera, pose, masukan atau status transaksi.
local function prepare(index:number, nearOnly:boolean):Instance?
	local plots = workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot_"..tostring(ClientState.getMyPlotIndex()))
	local counters = plot and plot:FindFirstChild("Counters")
	local counter = counters and counters:FindFirstChild("Counter_"..index)
	local emp = counter and counter:FindFirstChild("EmployeeSpot")
	local cust = counter and counter:FindFirstChild("CustomerSpot")
	local top = counter and counter:FindFirstChild("PrinterAnchor")
	local screen = counter and counter:FindFirstChild("PCAnchor")
	local center = counter and counter:FindFirstChild("InteractPart")
	local char=pl.Character
	if not counter or not emp or not emp:IsA("BasePart") or not cust or not cust:IsA("BasePart")
		or not top or not top:IsA("BasePart") or not center or not center:IsA("BasePart")
		or not screen or not char or (nearOnly and (char:GetPivot().Position-center.Position).Magnitude >
			(if prepared==counter then 78 else 58)) then
		unload()
		return nil
	end
	if prepared==counter then return counter end
	unload()
	local front = ((cust.Position-emp.Position)*Vector3.new(1,0,1)).Unit
	local origin = Vector3.new(center.Position.X,top.Position.Y+.012,center.Position.Z)
	base=CFrame.lookAt(origin,origin+front)*CFrame.new(0,0,1.985)
	local bin=Instance.new("Folder")
	bin.Name="PerangkatKasir"
	bin.Parent=workspace
	equipment,prepared=bin,counter
	coverDevice(top)
	coverDevice(screen)
	PC.mount(base,bin)
	MejaPC.setCounterIndex(index)
	Printer.mount(base,bin)
	Printer.setCounterIndex(index)
	Berkas.init()
	Berkas.mount(base,bin,index)
	return counter
end

function View.preview()
	if not desk then prepare(1,true) end
end

local function updateSpokenBanner()
	local bar = spokenBar
	local lbl = spokenTextLbl
	local dLbl = spokenDigitsLbl
	local hLbl = spokenHeaderLbl
	local aBadge = spokenAudioBadge
	if not bar or not lbl then
		return
	end
	if not desk or (phase ~= "pc" and phase ~= "berkas") or Tangan.isBusyHandover() then
		bar.Visible = false
		return
	end
	local isLisan, custId, speakerName, serviceLabel, rawDigits, packed = Berkas.getSpokenInfo()
	local showSpoken, bSpeaker, quoteText = Berkas.getSpokenBannerState()
	if not showSpoken then
		bar.Visible = false
		return
	end
	local cam = workspace.CurrentCamera
	local vp = if layer and layer.AbsoluteSize.X > 0 and layer.AbsoluteSize.Y > 0
		then layer.AbsoluteSize
		elseif cam then cam.ViewportSize
		else Vector2.new(1280, 720)
	local isNarrow = vp.X < 520
	local isCompact = vp.Y < 500 or vp.X < 900

	local sep = string.find(packed, "|", 1, true)
	local grouped = if sep then string.sub(packed, 1, sep - 1) else Berkas.formatSpokenGroups(rawDigits)
	local lineText = if sep then string.sub(packed, sep + 1) else quoteText

	-- Baik dikte `lisan` maupun balasan klarifikasi berkas fisik tampil di BAWAH (menutupi area keyboard 3D),
	-- agar tidak pernah menutupi layar monitor NusaBayar di HP maupun PC.
	local bottomOffset = if phase == "berkas" then (if isCompact then -54 else -64) else -4
	local maxW = if isNarrow
		then math.max(260, vp.X - 16)
		elseif isCompact then math.min(580, vp.X - 24)
		else math.clamp(vp.X - 240, 460, 760)
	local cardH = if phase == "berkas" and isCompact then 74 elseif isNarrow then 98 elseif isCompact then 82 else 116
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Size = UDim2.fromOffset(maxW, cardH)
	bar.Position = UDim2.new(0.5, 0, 1, bottomOffset)
	bar.Visible = true

	local padX = if isCompact then 12 else 16
	local badgeW = if isNarrow then 86 else 100
	local rightReserve: number
	local btnTopReserve: number

	if isLisan then
		local askBtnW = if isNarrow then 100 elseif isCompact then 112 else 142
		local askBtnH = if isCompact then 40 else 48
		if spokenCloseBtn then
			spokenCloseBtn.Visible = false
		end
		if spokenAskBtn then
			spokenAskBtn.Visible = true
			spokenAskBtn.Text = "Minta Ulang"
			spokenAskBtn.Size = UDim2.fromOffset(askBtnW, askBtnH)
			spokenAskBtn.TextSize = if isNarrow then 13 elseif isCompact then 14 else 16
			if isNarrow then
				spokenAskBtn.AnchorPoint = Vector2.new(1, 0)
				spokenAskBtn.Position = UDim2.new(1, -10, 0, 28)
			else
				spokenAskBtn.AnchorPoint = Vector2.new(1, 0.5)
				spokenAskBtn.Position = UDim2.new(1, -10, 0.5, 0)
			end
		end
		rightReserve = askBtnW + 20
		btnTopReserve = if isNarrow then badgeW + 20 else rightReserve + badgeW + 10
	else
		local closeW = if isNarrow then 52 elseif isCompact then 60 else 76
		local askBtnW = if isNarrow then 66 elseif isCompact then 74 else 92
		local btnH = if isCompact then 38 else 46
		local btnGap = if isCompact then 6 else 8
		if spokenCloseBtn then
			spokenCloseBtn.Visible = true
			spokenCloseBtn.Text = "Tutup"
			spokenCloseBtn.Size = UDim2.fromOffset(closeW, btnH)
			spokenCloseBtn.TextSize = if isCompact then 13 else 14
			spokenCloseBtn.AnchorPoint = Vector2.new(1, 0.5)
			spokenCloseBtn.Position = UDim2.new(1, -10, 0.5, 0)
		end
		if spokenAskBtn then
			spokenAskBtn.Visible = true
			spokenAskBtn.Text = "Ulangi"
			spokenAskBtn.Size = UDim2.fromOffset(askBtnW, btnH)
			spokenAskBtn.TextSize = if isCompact then 13 else 15
			spokenAskBtn.AnchorPoint = Vector2.new(1, 0.5)
			spokenAskBtn.Position = UDim2.new(1, -(10 + closeW + btnGap), 0.5, 0)
		end
		rightReserve = closeW + askBtnW + btnGap + 20
		btnTopReserve = if isNarrow then badgeW + 20 else rightReserve + badgeW + 10
	end

	local headerH = if phase == "berkas" and isCompact then 16 elseif isCompact then 18 else 22
	local headerY = if phase == "berkas" and isCompact then 4 elseif isCompact then 5 else 6
	local digitsY = headerY + headerH
	local digitsH = if phase == "berkas" and isCompact then 34 elseif isNarrow then 46 elseif isCompact then 36 else 54
	local subH = if phase == "berkas" and isCompact then 16 elseif isNarrow then 20 elseif isCompact then 18 else 24
	local subY = math.min(cardH - subH - (if isCompact then 4 else 6), digitsY + digitsH)

	if aBadge then
		local voiceReady = VoiceDict.isVoiceAvailable()
		aBadge.Text = if voiceReady then "SUARA DIKTE" else "TEKS SAJA"
		aBadge.BackgroundColor3 = if voiceReady then Theme.Colors.Gold else Theme.Colors.SurfaceSubtle
		aBadge.TextColor3 = if voiceReady then Theme.Colors.TextMain else Theme.Colors.TextMuted
		aBadge.Size = UDim2.fromOffset(badgeW, if phase == "berkas" and isCompact then 16 else 18)
		aBadge.TextSize = if isNarrow or isCompact then 11 else 12
		aBadge.Position = if isNarrow
			then UDim2.new(1, -10, 0, headerY)
			else UDim2.new(1, -rightReserve, 0, headerY)
		aBadge.Visible = true
	end
	if hLbl then
		local svc = if serviceLabel ~= "" then ("  ·  " .. serviceLabel) else ""
		local baseSpeaker = if speakerName ~= "" then speakerName else bSpeaker
		hLbl.Text = baseSpeaker .. svc
		hLbl.Position = UDim2.fromOffset(padX, headerY)
		hLbl.Size = UDim2.new(1, -(btnTopReserve + padX), 0, headerH)
		hLbl.TextSize = if isNarrow then 12 elseif isCompact then 13 else 15
		hLbl.Visible = true
	end
	if dLbl then
		dLbl.Text = if grouped ~= "" then grouped else lineText
		dLbl.Position = UDim2.fromOffset(padX, digitsY)
		dLbl.Size = UDim2.new(1, -(rightReserve + padX), 0, digitsH)
		dLbl.TextSize = if isNarrow then 24 elseif isCompact then 26 else 36
		if spokenDigitsConstraint then
			spokenDigitsConstraint.MinTextSize = 18
			spokenDigitsConstraint.MaxTextSize = if isCompact then 28 else 38
		end
		dLbl.Visible = true
	end
	lbl.Text = if isLisan then lineText else ("\"" .. lineText .. "\"")
	lbl.TextWrapped = false
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.TextSize = if isNarrow then 11 elseif isCompact then 12 else 14
	lbl.TextTransparency = 0
	lbl.Position = UDim2.fromOffset(padX, subY)
	lbl.Size = UDim2.new(1, -((if isNarrow then 12 else rightReserve) + padX), 0, subH)

	if isLisan then
		if phase == "pc" and custId ~= "" and custId ~= lastLisanCustomerId and rawDigits ~= "" then
			lastLisanCustomerId = custId
			VoiceDict.playDictation(custId, speakerName, rawDigits, false)
		end
	else
		local cSeq = Berkas.getClarifySeq()
		if cSeq > 0 and cSeq ~= lastClarifySpokenSeq and rawDigits ~= "" then
			lastClarifySpokenSeq = cSeq
			VoiceDict.playDictation(custId, speakerName, rawDigits, true)
		end
	end
end

local function updateDeskSwitchButton()
	local btn = deskSwitchBtn
	local cam = workspace.CurrentCamera
	local vp = if layer and layer.AbsoluteSize.X > 0 and layer.AbsoluteSize.Y > 0
		then layer.AbsoluteSize
		elseif cam then cam.ViewportSize
		else Vector2.new(1280, 720)
	local isCompact = vp.Y < 500 or vp.X < 900
	local busy = not desk or phase == "laci" or phase == "antar" or Tangan.isBusyHandover()

	local padR = 6
	local topRowY = 6
	local rowH = if isCompact then 36 else 44
	local gapY = if isCompact then 6 else 8
	local exitW = if isCompact then 74 else 76
	local switchW = if isCompact then 100 else 106
	local toolW = if isCompact then 108 else 128

	if exitBtn then
		exitBtn.Size = UDim2.fromOffset(exitW, rowH)
		exitBtn.Position = UDim2.new(1, -padR, 0, topRowY)
		exitBtn.TextSize = if isCompact then 15 else 16
	end
	if btn then
		btn.Size = UDim2.fromOffset(switchW, rowH)
		btn.Position = UDim2.new(1, -(padR + exitW + 6), 0, topRowY)
		btn.TextSize = if isCompact then 14 else 15
	end

	-- Susun tombol alat meja di rel kanan luar monitor agar layar NusaBayar di HP tidak tertutup.
	local nextY = topRowY + rowH + gapY
	if bookBtn then
		local showBook = (not busy) and phase ~= "struk"
		bookBtn.Visible = showBook
		if showBook then
			bookBtn.AnchorPoint = Vector2.new(1, 0)
			bookBtn.Size = UDim2.fromOffset(toolW, rowH)
			bookBtn.Position = UDim2.new(1, -padR, 0, nextY)
			bookBtn.TextSize = if isCompact then 13 else 14
			nextY += rowH + gapY
		end
	end
	if docZoomBtn then
		local hasDoc = Berkas.hasPhysicalDocument()
		local showDoc = (not busy) and hasDoc and (phase == "pc" or phase == "duduk" or phase == "berkas")
		docZoomBtn.Visible = showDoc
		if phase == "berkas" then
			docZoomBtn.Text = "Ke Layar PC"
			docZoomBtn.BackgroundColor3 = Theme.Colors.PrimarySoft
			docZoomBtn.TextColor3 = Theme.Colors.PrimaryDark
		else
			docZoomBtn.Text = "Lihat Berkas"
			docZoomBtn.BackgroundColor3 = Color3.fromHex("FFF6D6")
			docZoomBtn.TextColor3 = Theme.Colors.TextMain
		end
		if showDoc then
			docZoomBtn.AnchorPoint = Vector2.new(1, 0)
			docZoomBtn.Size = UDim2.fromOffset(toolW, rowH)
			docZoomBtn.Position = UDim2.new(1, -padR, 0, nextY)
			docZoomBtn.TextSize = if isCompact then 13 else 14
			nextY += rowH + gapY
		end
	end
	pl:SetAttribute("KasirRightStackBottom", nextY - gapY)

	if berkasActionBar then
		local barH = if isCompact then 42 else 48
		berkasActionBar.Size = UDim2.fromOffset(332, barH)
		berkasActionBar.Position = UDim2.new(0.5, 0, 1, if isCompact then -6 else -10)
		berkasActionBar.Visible = (not busy) and phase == "berkas" and Berkas.hasPhysicalDocument()
	end
	updateSpokenBanner()

	if not btn then
		return
	end
	if busy or phase == "berkas" then
		btn.Visible = false
		return
	end
	if phase == "struk" then
		local c = ClientState.getMyCounterCustomer(activeCounterIdx)
		local lockedOnCust = c ~= nil and (c.state == "PRINTING_RECEIPT" or c.state == "READY_HANDOVER")
		btn.Visible = not lockedOnCust
		btn.Text = "Ke Layar PC"
		btn.BackgroundColor3 = Theme.Colors.SurfaceWhite
		btn.TextColor3 = Theme.Colors.PrimaryDark
	else
		if phase == "pc" and isCompact then
			btn.Visible = false
			return
		end
		btn.Visible = true
		btn.Text = "Ke Printer"
		btn.BackgroundColor3 = Theme.Colors.SurfaceWhite
		btn.TextColor3 = Theme.Colors.PrimaryDark
	end
end

local function switch(name: string, seconds: number)
	local c = workspace.CurrentCamera
	if phase == name or not c then return end
	phase = name
	fromCF,fromFocus,fromFov = c.CFrame,c.Focus,c.FieldOfView
	duration,startAt = if calm() then 0 else seconds,os.clock()
	pl:SetAttribute("KasirTahap",name)
	Tangan.setPhase(name)
	MejaPC.setPowerInteractive(desk ~= nil and (name == "pc" or name == "duduk"))
	if name == "struk" then
		Printer.syncPhoneOrderOnPrinterView()
	end
	local pcAny: any = PC
	if typeof(pcAny.setReturnToPcOverlay) == "function" then
		pcAny.setReturnToPcOverlay(name == "berkas", function()
			if not desk or Tangan.isBusyHandover() then
				return
			end
			if os.clock() - lastPhaseSwitchAt < 0.18 then
				return
			end
			if phase == "berkas" then
				if not PC.isVisible() and typeof(pcAny.openStandalone) == "function" then
					pcall(pcAny.openStandalone, activeCounterIdx)
				end
				View.phase("pc")
			end
		end)
	end
	lastPhaseSwitchAt = os.clock()
	updateDeskSwitchButton()
end

-- Fit berdasarkan tinggi vertikal dan lebar layar. Bidang klik dan gambar
-- diproyeksikan oleh kamera yang sama, termasuk jika layar berubah ukuran.
local function framing(cam: Camera): (CFrame,number,Vector3)
	local size = cam.ViewportSize
	local aspect = math.max(.2,size.X/math.max(size.Y,1))
	if phase=="antar" then
		local handCam, handFov, handAim = Tangan.getHandoverView(aspect)
		if handCam and handFov and handAim then
			return handCam, handFov, handAim
		end
		local eye = base:PointToWorldSpace(Vector3.new(0.24, 2.12, -0.65))
		local target = base:PointToWorldSpace(Vector3.new(-0.02, 0.96, -3.95))
		return CFrame.lookAt(eye, target), if aspect < 1.65 then 65 else 60, target
	end
	if phase=="struk" then return Printer.view() end
	if phase=="berkas" then return Berkas.view(base, cam) end
	if phase=="pc" then
		-- Bingkai workstation monitor + tombol daya dagu + berkas warga di kanan agar selalu terlihat & bisa diklik.
		local screenCenter = Vector3.new(-2.65, 1.38, -0.92)
		local depth = 3.52
		local height = 2.58
		local width = 5.18
		local visible = math.max(height / .86, width / (aspect * (if size.Y < 500 then .84 else .90)))
		local fov = math.min(98, math.deg(2 * math.atan(visible / (2 * depth))))
		local eye = base:PointToWorldSpace(Vector3.new(-2.30, screenCenter.Y + 0.14, screenCenter.Z + depth))
		local aim = base:PointToWorldSpace(Vector3.new(-2.26, screenCenter.Y - 0.16, screenCenter.Z))
		return CFrame.lookAt(eye, aim), fov, aim
	end
	if phase=="laci" then
		local target = Vector3.new(0,-.675,1.59)
		local depth = 4.1
		local height = 2.96
		local width = 6
		local visible = math.max(height / .82, width / (aspect * (if size.Y<500 then .815 else .88)))
		local fov = math.deg(2*math.atan(visible/(2*depth)))
		local cf = base*CFrame.new(target)*CFrame.Angles(-math.rad(78),0,0)
		return cf*CFrame.new(0,0,depth), fov, cf.Position
	end
	local eye = base:PointToWorldSpace(Vector3.new(0,1.85,3.4))
	local aim = base:PointToWorldSpace(Vector3.new(0,.89,-4.8))
	return CFrame.lookAt(eye,aim),if aspect > 1.8 then 63 else 69,aim
end

local function render()
	local cam=workspace.CurrentCamera
	if not cam or not desk then return end
	local freezeU = if Run:IsStudio() then pl:GetAttribute("_StudioTanganFreezeU") else nil
	local frozenAntar = phase=="antar" and typeof(freezeU) == "number"
	if frozenAntar then enterAt = os.clock() + 0.45 end
	if phase=="laci" and not calm() and Tangan.isBusyHandover() then
		switch("antar", .30)
		enterAt = os.clock() + 1.12
	end
	if (phase=="duduk" or phase=="antar") and desired~=phase and os.clock()>=enterAt and not frozenAntar then switch(desired,.42) end
	local cf,fov,focus = framing(cam)
	local x = if duration<=0 or calm() then 1 else math.clamp((os.clock()-startAt)/duration,0,1)
	local t=x*x*(3-2*x)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = fromCF:Lerp(cf,t)
	cam.FieldOfView = fromFov+(fov-fromFov)*t
	cam.Focus = fromFocus:Lerp(CFrame.new(focus),t)
	Input.MouseBehavior = Enum.MouseBehavior.Default
	Input.MouseIconEnabled = true
end

function View.phase(name: string)
	if not desk or desired==name then return end
	local sendingCash = desired=="laci" and name=="struk" and not calm() and Tangan.isBusyHandover()
	desired = name
	if nextButton then nextButton.Visible = false end
	if sendingCash then
		if phase ~= "antar" then
			switch("antar",.30)
			enterAt=os.clock()+1.12
		end
		return
	end
	if os.clock() >= enterAt or name=="duduk" then switch(name,.46) end
	updateDeskSwitchButton()
end

function View.isSeated(): boolean
	return desk ~= nil
end

function View.getCurrentPhase(): string
	return phase
end

function View.getBaseCFrame(): CFrame
	return base
end

function View.refresh(index: number)
	if not nextButton or not desk then return end
	activeCounterIdx = index
	local buyer = ClientState.getMyCounterCustomer(index)
	Tangan.setCustomer(if buyer then buyer.id else nil, index)
	Berkas.setCustomer(index, buyer)
	if buyer then
		VoiceDict.preloadVoiceForCustomer(buyer.id, buyer.displayName)
	end
	local newActiveId = if buyer then buyer.id else ""
	if lastActiveCustomerId ~= "" and newActiveId ~= lastActiveCustomerId then
		lastClarifySpokenSeq = 0
		VoiceDict.stop()
	end
	lastActiveCustomerId = newActiveId
	if lastLisanCustomerId ~= "" and (not buyer or buyer.id ~= lastLisanCustomerId) then
		lastLisanCustomerId = ""
		VoiceDict.stop()
		VoiceDict.resetAutoDictation()
	elseif not buyer then
		lastLisanCustomerId = ""
		lastClarifySpokenSeq = 0
	end
	if phase == "berkas" and not Berkas.hasPhysicalDocument() then
		View.phase(if buyer then "pc" else "duduk")
	end
	nextButton.Visible = desired=="duduk" and buyer~=nil and buyer.state~="APPROACHING_COUNTER"
	if buyer then nextButton.Text = "Layani "..buyer.displayName end
	updateDeskSwitchButton()
end

local function hideCashierChair(counter: Instance, index: number)
	local plot = counter:FindFirstAncestor("Plot_" .. tostring(ClientState.getMyPlotIndex()))
	if not plot then return end
	local function hideOne(inst: Instance?)
		if not inst then return end
		if inst:IsA("BasePart") then
			if chairHidden[inst] == nil then chairHidden[inst] = inst.LocalTransparencyModifier end
			inst.LocalTransparencyModifier = 1
		end
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then
				if chairHidden[d] == nil then chairHidden[d] = d.LocalTransparencyModifier end
				d.LocalTransparencyModifier = 1
			end
		end
	end
	if index == 1 then
		local props = plot:FindFirstChild("CreatorStoreProps")
		hideOne(props and props:FindFirstChild("KursiKasir"))
	elseif index == 2 then
		local exp = plot:FindFirstChild("ExpansionZones") or plot
		local w1 = exp:FindFirstChild("ExpansionWing_1", true)
		if w1 then
			for _, d in w1:GetDescendants() do
				if d:IsA("BasePart") and string.find(d.Name, "Chair", 1, true) then
					hideOne(d)
				end
			end
		end
	elseif index == 3 then
		local exp = plot:FindFirstChild("ExpansionZones") or plot
		local w2 = exp:FindFirstChild("ExpansionWing_2", true)
		if w2 then
			for _, d in w2:GetDescendants() do
				if d:IsA("BasePart") and string.find(d.Name, "Chair", 1, true) then
					hideOne(d)
				end
			end
		end
	end
end

local function restoreCashierChair()
	for part, was in chairHidden do
		if part.Parent then
			part.LocalTransparencyModifier = was
		end
	end
	table.clear(chairHidden)
end

function View.leave()
	if not desk then return end
	local bin = desk
	desk = nil
	Run:UnbindFromRenderStep(BIND)
	for _,c in conns do c:Disconnect() end
	table.clear(conns)
	Tangan.detach()
	MejaPC.setPowerInteractive(false)
	Printer.setPowerInteractive(false)
	Berkas.setSeated(false)
	VoiceDict.stop()
	VoiceDict.resetAutoDictation()
	lastLisanCustomerId = ""
	lastActiveCustomerId = ""
	lastClarifySpokenSeq = 0
	pl:SetAttribute("KasirRightStackBottom", nil)
	local pcAnyLeave: any = PC
	if typeof(pcAnyLeave.setReturnToPcOverlay) == "function" then
		pcAnyLeave.setReturnToPcOverlay(false, nil)
	end
	restoreCashierChair()
	if layer then layer:Destroy() end
	layer,nextButton,exitBtn,deskSwitchBtn,bookBtn,docZoomBtn,berkasActionBar,spokenBar,spokenHeaderLbl,spokenAudioBadge,spokenDigitsLbl,spokenDigitsConstraint,spokenTextLbl,spokenAskBtn,spokenCloseBtn=nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil
	if usedBangku then
		usedBangku = false
		local bangku = getBangku()
		if bangku and type(bangku.standCashier) == "function" then
			bangku.standCashier()
		elseif subject and subject.Parent and subject.Health>0 and subject.Sit then
			subject.Sit = false
		end
	elseif subject and subject.Parent and subject.Health>0 and subject.Sit then
		subject.Sit=false
	end
	subject=nil
	Prompts.Enabled = promptState
	-- Jangan pernah mengembalikan MouseBehavior terkunci atau MouseIconEnabled = false saat keluar ke free roam!
	Input.MouseBehavior = Enum.MouseBehavior.Default
	Input.MouseIconEnabled = true
	pl:SetAttribute("KasirTahap",nil)
	local c=workspace.CurrentCamera
	if c then
		c.CFrame,c.Focus,c.FieldOfView=original,originalFocus,if oldFov > 10 then oldFov else 70
		local h=pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
		if h then c.CameraSubject=h end
		c.CameraType=Enum.CameraType.Custom
	end
	Cash.unmount()
	bin:Destroy()
end

function View.enter(index:number, stand:()->(), serve:()->()):boolean
	if desk then return true end
	local counter = prepare(index,false)
	local char,cam = pl.Character,workspace.CurrentCamera
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not counter or not char or not hum or not cam or hum.Health<=0 then return false end
	local bin=Instance.new("Folder")
	bin.Name="MejaPemain"
	bin.Parent=workspace
	desk=bin
	promptState=Prompts.Enabled
	Prompts.Enabled=false
	Input.MouseBehavior = Enum.MouseBehavior.Default
	Input.MouseIconEnabled = true
	original,originalFocus,oldFov = cam.CFrame,cam.Focus,cam.FieldOfView
	subject=hum
	usedBangku = false
	local bangku = getBangku()
	if bangku and type(bangku.sitCashier) == "function" then
		local ok = bangku.sitCashier(index, base, stand)
		if ok then
			usedBangku = true
		end
	end
	if not usedBangku then
		-- Fallback sementara bila BangkuController belum tersedia.
		local seat=Instance.new("Part")
		seat.Name="Dudukan"
		seat.Anchored=true
		seat.CanTouch,seat.CanQuery,seat.CanCollide=false,false,true
		seat.Size=Vector3.new(2.2,.24,2.05)
		seat.CFrame=base*CFrame.new(0,-1.47,3.45)
		seat.Material=Enum.Material.Fabric
		seat.Color=Color3.fromHex("1D5147")
		seat.Parent=bin
		local root=hum.RootPart
		if root then
			root.AssemblyLinearVelocity=Vector3.zero
			root.AssemblyAngularVelocity=Vector3.zero
			root.CFrame=seat.CFrame*CFrame.new(0,1.35,0)
		end
		hum.Sit=true
		table.insert(conns,hum.Seated:Connect(function(sittingNow)
			if not sittingNow and desk==bin then stand() end
		end))
	end
	local gui=Instance.new("ScreenGui")
	gui.Name="PPOB_Kursi"
	gui.ResetOnSpawn=false
	gui.DisplayOrder=42
	gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent=pl:WaitForChild("PlayerGui")
	layer=gui
	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateDeskSwitchButton))
	local exit=Theme.createButton({Name="BerdiriBtn",Text="Keluar",Parent=gui,BgColor=Theme.Colors.SurfaceWhite,
		TextColor=Theme.Colors.PrimaryDark,Size=UDim2.fromOffset(76,44),Position=UDim2.new(1,-6,0,6),AnchorPoint=Vector2.new(1,0),TextSize=16})
	Theme.addStroke(exit,Theme.Colors.PrimaryDark,2)
	exit.Modal=true
	exitBtn=exit
	exit.Activated:Connect(stand)
	local switchDesk=Theme.createButton({Name="DeskSwitchBtn",Text="Ke Printer",Parent=gui,BgColor=Theme.Colors.SurfaceWhite,
		TextColor=Theme.Colors.PrimaryDark,Size=UDim2.fromOffset(106,44),Position=UDim2.new(1,-88,0,6),AnchorPoint=Vector2.new(1,0),TextSize=15})
	Theme.addStroke(switchDesk,Theme.Colors.PrimaryDark,2)
	deskSwitchBtn=switchDesk
	switchDesk.Activated:Connect(function()
		if not desk or Tangan.isBusyHandover() then return end
		if phase == "struk" then
			local pcAny: any = PC
			if not PC.isVisible() and typeof(pcAny.openStandalone) == "function" then
				pcall(pcAny.openStandalone, activeCounterIdx)
			end
			View.phase("pc")
		else
			View.phase("struk")
		end
	end)

	-- Tombol diegetik Buku Catatan Paman Hendra & Lihat Berkas Warga di rel kanan luar monitor
	local manualBtn = Theme.createButton({
		Name = "BukuCatatanBtn",
		Text = "Buku Catatan",
		Parent = gui,
		BgColor = Color3.fromHex("FAF0D4"),
		TextColor = Theme.Colors.PrimaryDark,
		Size = UDim2.fromOffset(108, 36),
		Position = UDim2.new(1, -6, 0, 48),
		AnchorPoint = Vector2.new(1, 0),
		TextSize = 13,
	})
	Theme.addStroke(manualBtn, Color3.fromHex("8C5E2A"), 2)
	bookBtn = manualBtn
	manualBtn.Activated:Connect(function()
		if not desk then return end
		Berkas.openManualBook()
	end)

	local zoomDoc = Theme.createButton({
		Name = "LihatBerkasBtn",
		Text = "Lihat Berkas",
		Parent = gui,
		BgColor = Color3.fromHex("FFF6D6"),
		TextColor = Theme.Colors.TextMain,
		Size = UDim2.fromOffset(108, 36),
		Position = UDim2.new(1, -6, 0, 90),
		AnchorPoint = Vector2.new(1, 0),
		TextSize = 13,
	})
	Theme.addStroke(zoomDoc, Theme.Colors.PrimaryDark, 2)
	zoomDoc.Visible = false
	docZoomBtn = zoomDoc
	zoomDoc.Activated:Connect(function()
		if not desk or Tangan.isBusyHandover() then return end
		if phase == "berkas" then
			local pcAny: any = PC
			if not PC.isVisible() and typeof(pcAny.openStandalone) == "function" then
				pcall(pcAny.openStandalone, activeCounterIdx)
			end
			View.phase("pc")
		elseif Berkas.hasPhysicalDocument() then
			View.phase("berkas")
		end
	end)

	-- Bar bawah saat meneliti berkas fisik dari dekat (Tanya Pelanggan & Ketik di PC tanpa mereset ketikan)
	local bBar = Instance.new("Frame")
	bBar.Name = "BerkasActionBar"
	bBar.Size = UDim2.fromOffset(332, 48)
	bBar.Position = UDim2.new(0.5, 0, 1, -10)
	bBar.AnchorPoint = Vector2.new(0.5, 1)
	bBar.BackgroundTransparency = 1
	bBar.Visible = false
	bBar.Parent = gui
	berkasActionBar = bBar

	local askDocBtn = Theme.createButton({
		Name = "TanyaPelangganBtn",
		Text = "Tanya Pelanggan",
		Parent = bBar,
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextMain,
		Size = UDim2.fromOffset(168, 46),
		Position = UDim2.fromOffset(0, 1),
		TextSize = 15,
	})
	Theme.addStroke(askDocBtn, Theme.Colors.PrimaryDark, 2)
	askDocBtn.Activated:Connect(function()
		if not desk then return end
		Berkas.askCustomerClarify(activeCounterIdx)
	end)

	local backPcBtn = Theme.createButton({
		Name = "KembaliKePCBtn",
		Text = "Ketik di PC",
		Parent = bBar,
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.PrimaryDark,
		Size = UDim2.fromOffset(152, 46),
		Position = UDim2.fromOffset(180, 1),
		TextSize = 15,
	})
	Theme.addStroke(backPcBtn, Theme.Colors.PrimaryDark, 2)
	backPcBtn.Activated:Connect(function()
		if not desk then return end
		local pcAny: any = PC
		if not PC.isVisible() and typeof(pcAny.openStandalone) == "function" then
			pcall(pcAny.openStandalone, activeCounterIdx)
		end
		View.phase("pc")
	end)

	-- Kartu dikte nomor lisan besar & kontras tinggi di area bawah (menutupi keyboard 3D), tetap tampil selama mengetik.
	local sBar = Instance.new("Frame")
	sBar.Name = "UcapanWargaBar"
	sBar.Size = UDim2.fromOffset(720, 114)
	sBar.Position = UDim2.new(0.5, 0, 1, -8)
	sBar.AnchorPoint = Vector2.new(0.5, 1)
	sBar.BackgroundColor3 = Theme.Colors.ReceiptPaper
	sBar.BorderSizePixel = 0
	sBar.ClipsDescendants = true
	sBar.Active = true
	sBar.ZIndex = 20
	sBar.Visible = false
	sBar.Parent = gui
	Theme.addCorner(sBar, 14)
	Theme.addStroke(sBar, Theme.Colors.PrimaryDark, 2.5)
	spokenBar = sBar

	local sHeader = Instance.new("TextLabel")
	sHeader.Name = "UcapanHeader"
	sHeader.Position = UDim2.fromOffset(16, 6)
	sHeader.Size = UDim2.new(1, -290, 0, 22)
	sHeader.BackgroundTransparency = 1
	sHeader.AutoLocalize = false
	sHeader.Font = Theme.Fonts.Heading
	sHeader.TextSize = 15
	sHeader.TextXAlignment = Enum.TextXAlignment.Left
	sHeader.TextTruncate = Enum.TextTruncate.AtEnd
	sHeader.TextColor3 = Theme.Colors.PrimaryDark
	sHeader.Text = ""
	sHeader.ZIndex = 21
	sHeader.Parent = sBar
	spokenHeaderLbl = sHeader

	local sBadge = Instance.new("TextLabel")
	sBadge.Name = "AudioStatusBadge"
	sBadge.Position = UDim2.new(1, -166, 0, 7)
	sBadge.AnchorPoint = Vector2.new(1, 0)
	sBadge.Size = UDim2.fromOffset(102, 20)
	sBadge.BackgroundColor3 = Theme.Colors.Gold
	sBadge.BorderSizePixel = 0
	sBadge.AutoLocalize = false
	sBadge.Font = Theme.Fonts.Heading
	sBadge.TextSize = 12
	sBadge.TextColor3 = Theme.Colors.TextMain
	sBadge.Text = "SUARA DIKTE"
	sBadge.ZIndex = 21
	sBadge.Parent = sBar
	Theme.addCorner(sBadge, 6)
	spokenAudioBadge = sBadge

	local sDigits = Instance.new("TextLabel")
	sDigits.Name = "UcapanNomorBesar"
	sDigits.Position = UDim2.fromOffset(16, 28)
	sDigits.Size = UDim2.new(1, -178, 0, 52)
	sDigits.BackgroundTransparency = 1
	sDigits.AutoLocalize = false
	sDigits.Font = Enum.Font.GothamBlack
	sDigits.TextSize = 38
	sDigits.TextScaled = true
	sDigits.TextXAlignment = Enum.TextXAlignment.Left
	sDigits.TextYAlignment = Enum.TextYAlignment.Center
	sDigits.TextColor3 = Theme.Colors.TextMain
	sDigits.Text = ""
	sDigits.ZIndex = 21
	sDigits.Parent = sBar
	local dLim = Instance.new("UITextSizeConstraint")
	dLim.MinTextSize = 22
	dLim.MaxTextSize = 40
	dLim.Parent = sDigits
	spokenDigitsConstraint = dLim
	spokenDigitsLbl = sDigits

	local sTxt = Instance.new("TextLabel")
	sTxt.Name = "UcapanText"
	sTxt.Position = UDim2.fromOffset(16, 80)
	sTxt.Size = UDim2.new(1, -178, 0, 26)
	sTxt.BackgroundTransparency = 1
	sTxt.AutoLocalize = false
	sTxt.Font = Theme.Fonts.SemiBold
	sTxt.TextSize = 14
	sTxt.TextTruncate = Enum.TextTruncate.AtEnd
	sTxt.TextXAlignment = Enum.TextXAlignment.Left
	sTxt.TextColor3 = Theme.Colors.TextMuted
	sTxt.Text = ""
	sTxt.ZIndex = 21
	sTxt.Parent = sBar
	spokenTextLbl = sTxt

	local repeatBtn = Theme.createButton({
		Name = "MintaSebutUlangBtn",
		Text = "Minta Ulang",
		Parent = sBar,
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextMain,
		Size = UDim2.fromOffset(146, 52),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		TextSize = 16,
		Radius = 10,
	})
	repeatBtn.ZIndex = 22
	Theme.addStroke(repeatBtn, Theme.Colors.PrimaryDark, 2)
	spokenAskBtn = repeatBtn
	repeatBtn.Activated:Connect(function()
		if not desk then return end
		local isLisan, custId, speakerName, _svc, rawDigits = Berkas.getSpokenInfo()
		if isLisan then
			Berkas.askCustomerClarify(activeCounterIdx)
			if rawDigits ~= "" then
				VoiceDict.playDictation(custId, speakerName, rawDigits, true)
			end
		elseif rawDigits ~= "" then
			VoiceDict.playDictation(custId, speakerName, rawDigits, true)
		end
	end)

	local closeSpokenBtn = Theme.createButton({
		Name = "TutupUcapanBtn",
		Text = "Tutup",
		Parent = sBar,
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.PrimaryDark,
		Size = UDim2.fromOffset(72, 46),
		Position = UDim2.new(1, -10, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		TextSize = 14,
		Radius = 10,
	})
	closeSpokenBtn.ZIndex = 22
	closeSpokenBtn.Visible = false
	Theme.addStroke(closeSpokenBtn, Theme.Colors.PrimaryDark, 2)
	spokenCloseBtn = closeSpokenBtn
	closeSpokenBtn.Activated:Connect(function()
		VoiceDict.stop()
		Berkas.dismissClarifyBanner()
	end)

	-- Klik / ketuk langsung area PC (saat melihat berkas) untuk kembali ke PC, atau klik kertas (saat di PC) untuk membuka berkas.
	table.insert(conns, Input.InputBegan:Connect(function(inp, processed)
		if processed or Input:GetFocusedTextBox() ~= nil or Gui.MenuIsOpen or not desk or Tangan.isBusyHandover() then
			return
		end
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			if os.clock() - lastPhaseSwitchAt < 0.18 then
				return
			end
			local camNow = workspace.CurrentCamera
			if camNow and equipment then
				local pos = inp.Position
				local ray = camNow:ScreenPointToRay(pos.X, pos.Y)
				local rParams = RaycastParams.new()
				rParams.FilterType = Enum.RaycastFilterType.Include
				rParams.FilterDescendantsInstances = { equipment }
				local hit = workspace:Raycast(ray.Origin, ray.Direction * 18, rParams)
				if hit and hit.Instance then
					if phase == "berkas" then
						local term = equipment:FindFirstChild("TerminalLoket")
						if term and hit.Instance:IsDescendantOf(term) then
							local pcAny: any = PC
							if not PC.isVisible() and typeof(pcAny.openStandalone) == "function" then
								pcall(pcAny.openStandalone, activeCounterIdx)
							end
							View.phase("pc")
							return
						end
					elseif (phase == "pc" or phase == "duduk") and Berkas.hasPhysicalDocument() then
						local docModel = equipment:FindFirstChild("BerkasPelangganMeja")
						if docModel and hit.Instance:IsDescendantOf(docModel) then
							View.phase("berkas")
							return
						end
					end
				end
			end
			return
		end
		if inp.KeyCode == Enum.KeyCode.Tab then
			if phase == "berkas" then
				local pcAny: any = PC
				if not PC.isVisible() and typeof(pcAny.openStandalone) == "function" then
					pcall(pcAny.openStandalone, activeCounterIdx)
				end
				View.phase("pc")
			elseif (phase == "pc" or phase == "duduk") and Berkas.hasPhysicalDocument() then
				View.phase("berkas")
			end
		end
	end))
	local call=Theme.createButton({Name="LayaniLagiBtn",Text="Layani",Parent=gui,BgColor=Theme.Colors.Gold,
		TextColor=Theme.Colors.TextMain,Size=UDim2.fromOffset(246,50),Position=UDim2.new(.5,0,1,-12),AnchorPoint=Vector2.new(.5,1),TextSize=17})
	nextButton=call
	call.Visible=false
	call.Activated:Connect(serve)
	table.insert(conns,hum.Died:Connect(stand))
	table.insert(conns,pl.CharacterRemoving:Connect(stand))
	table.insert(conns,counter.AncestryChanged:Connect(function()
		if not counter:IsDescendantOf(workspace) then stand() end
	end))
	activeCounterIdx = index
	Cash.mount(base,bin)
	MejaPC.setCounterIndex(index)
	MejaPC.setPowerInteractive(true)
	Printer.setCounterIndex(index)
	Printer.setPowerInteractive(true)
	hideCashierChair(counter, index)
	local buyer = ClientState.getMyCounterCustomer(index)
	Tangan.setCustomer(if buyer then buyer.id else nil, index)
	Berkas.setCustomer(index, buyer)
	Berkas.setSeated(true)
	Tangan.attach(base, bin)
	phase,desired="","duduk"
	enterAt=os.clock()+(if calm() then 0 else 1.17)
	switch("duduk",.44)
	Run:BindToRenderStep(BIND,Enum.RenderPriority.Camera.Value+12,render)
	return true
end

Printer.setViewBridge({
	isSeated = View.isSeated,
	getCurrentPhase = View.getCurrentPhase,
	phase = View.phase,
})

Berkas.onDocumentClicked(function()
	if not desk or Tangan.isBusyHandover() then
		return
	end
	if os.clock() - lastPhaseSwitchAt < 0.18 then
		return
	end
	if phase == "berkas" then
		local pcAny: any = PC
		if not PC.isVisible() and typeof(pcAny.openStandalone) == "function" then
			pcall(pcAny.openStandalone, activeCounterIdx)
		end
		View.phase("pc")
	elseif Berkas.hasPhysicalDocument() then
		View.phase("berkas")
	end
end)

Berkas.onStateUpdated(function()
	if desk then
		updateDeskSwitchButton()
	end
end)

return View
