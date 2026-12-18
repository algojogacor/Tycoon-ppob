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
local deskSwitchBtn: TextButton? = nil
local bookBtn: TextButton? = nil
local docZoomBtn: TextButton? = nil
local berkasActionBar: Frame? = nil
local spokenBar: Frame? = nil
local spokenTextLbl: TextLabel? = nil
local spokenAskBtn: TextButton? = nil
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
local promptState, mouseState = true,true
local behavior = Enum.MouseBehavior.Default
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
	if not bar or not lbl then
		return
	end
	if not desk or (phase ~= "pc" and phase ~= "duduk" and phase ~= "berkas") or Tangan.isBusyHandover() then
		bar.Visible = false
		return
	end
	local showSpoken, speakerName, quoteText, remainFrac = Berkas.getSpokenBannerState()
	if not showSpoken then
		bar.Visible = false
		return
	end
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local isCompact = vp.Y < 500 or vp.X < 900
	bar.Size = UDim2.fromOffset(if isCompact then 346 else 486, 48)
	bar.Position = UDim2.new(0.5, if isCompact then -26 else -16, 0, 5)
	bar.Visible = true
	lbl.Text = speakerName .. ": " .. quoteText
	lbl.TextTransparency = if remainFrac <= 0 then 0.35 else math.clamp((1 - remainFrac) * 0.42, 0, 0.42)
	if spokenAskBtn then
		spokenAskBtn.Visible = Berkas.isSpokenOrder()
	end
end

local function updateDeskSwitchButton()
	local btn = deskSwitchBtn
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local isCompact = vp.Y < 500 or vp.X < 900
	local busy = not desk or phase == "laci" or phase == "antar" or Tangan.isBusyHandover()

	if bookBtn then
		bookBtn.Visible = (not busy) and phase ~= "struk"
	end
	if docZoomBtn then
		local hasDoc = Berkas.hasPhysicalDocument()
		docZoomBtn.Visible = (not busy) and hasDoc and (phase == "pc" or phase == "duduk" or phase == "berkas")
		if phase == "berkas" then
			docZoomBtn.Text = "Ke Layar PC"
			docZoomBtn.BackgroundColor3 = Theme.Colors.PrimarySoft
			docZoomBtn.TextColor3 = Theme.Colors.PrimaryDark
		else
			docZoomBtn.Text = "Lihat Berkas"
			docZoomBtn.BackgroundColor3 = Color3.fromHex("FFF6D6")
			docZoomBtn.TextColor3 = Theme.Colors.TextMain
		end
	end
	if berkasActionBar then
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
	if name == "struk" then
		Printer.syncPhoneOrderOnPrinterView()
	end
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
		-- Bingkai workstation monitor + tombol daya dagu + ujung keyboard & mouse ergonomis di depan layar.
		local screenCenter = Vector3.new(-2.65, 1.38, -0.92)
		local depth = 3.28
		local height = 2.46
		local width = 4.25
		local visible = math.max(height / .86, width / (aspect * (if size.Y < 500 then .815 else .88)))
		local fov = math.deg(2 * math.atan(visible / (2 * depth)))
		local eye = base:PointToWorldSpace(Vector3.new(screenCenter.X, screenCenter.Y + 0.14, screenCenter.Z + depth))
		local aim = base:PointToWorldSpace(Vector3.new(screenCenter.X, screenCenter.Y - 0.16, screenCenter.Z))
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
	restoreCashierChair()
	if layer then layer:Destroy() end
	layer,nextButton,deskSwitchBtn,bookBtn,docZoomBtn,berkasActionBar,spokenBar,spokenTextLbl,spokenAskBtn=nil,nil,nil,nil,nil,nil,nil,nil,nil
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
	Input.MouseBehavior,Input.MouseIconEnabled=behavior,mouseState
	pl:SetAttribute("KasirTahap",nil)
	local c=workspace.CurrentCamera
	if c then
		c.CFrame,c.Focus,c.FieldOfView=original,originalFocus,oldFov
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
	promptState,mouseState,behavior=Prompts.Enabled,Input.MouseIconEnabled,Input.MouseBehavior
	Prompts.Enabled=false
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
	gui.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent=pl:WaitForChild("PlayerGui")
	layer=gui
	local exit=Theme.createButton({Name="BerdiriBtn",Text="Keluar",Parent=gui,BgColor=Theme.Colors.SurfaceWhite,
		TextColor=Theme.Colors.PrimaryDark,Size=UDim2.fromOffset(76,44),Position=UDim2.new(1,-6,0,6),AnchorPoint=Vector2.new(1,0),TextSize=16})
	Theme.addStroke(exit,Theme.Colors.PrimaryDark,2)
	exit.Modal=true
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

	-- Tombol diegetik Buku Catatan Paman Hendra & Lihat Berkas Warga di margin kiri luar monitor
	local manualBtn = Theme.createButton({
		Name = "BukuCatatanBtn",
		Text = "Buku Catatan",
		Parent = gui,
		BgColor = Color3.fromHex("FAF0D4"),
		TextColor = Theme.Colors.PrimaryDark,
		Size = UDim2.fromOffset(106, 44),
		Position = UDim2.new(0, 6, 0, 54),
		TextSize = 14,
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
		Size = UDim2.fromOffset(106, 44),
		Position = UDim2.new(0, 6, 0, 104),
		TextSize = 14,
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

	-- Pita ucapan warga untuk mode lisan (memudar setelah ~7.5 dtk) + tombol Minta Sebut Ulang
	local sBar = Instance.new("Frame")
	sBar.Name = "UcapanWargaBar"
	sBar.Size = UDim2.fromOffset(486, 48)
	sBar.Position = UDim2.new(0.5, -16, 0, 5)
	sBar.AnchorPoint = Vector2.new(0.5, 0)
	sBar.BackgroundColor3 = Color3.fromHex("FFFDF2")
	sBar.BorderSizePixel = 0
	sBar.Visible = false
	sBar.Parent = gui
	Theme.addCorner(sBar, 12)
	Theme.addStroke(sBar, Theme.Colors.PrimaryDark, 2)
	spokenBar = sBar

	local sTxt = Instance.new("TextLabel")
	sTxt.Name = "UcapanText"
	sTxt.Position = UDim2.fromOffset(12, 3)
	sTxt.Size = UDim2.new(1, -132, 1, -6)
	sTxt.BackgroundTransparency = 1
	sTxt.AutoLocalize = false
	sTxt.Font = Theme.Fonts.SemiBold
	sTxt.TextSize = 14
	sTxt.TextWrapped = true
	sTxt.TextXAlignment = Enum.TextXAlignment.Left
	sTxt.TextColor3 = Theme.Colors.TextMain
	sTxt.Text = ""
	sTxt.Parent = sBar
	spokenTextLbl = sTxt

	local repeatBtn = Theme.createButton({
		Name = "MintaSebutUlangBtn",
		Text = "Minta Ulang",
		Parent = sBar,
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextMain,
		Size = UDim2.fromOffset(114, 44),
		Position = UDim2.new(1, -2, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		TextSize = 14,
	})
	spokenAskBtn = repeatBtn
	repeatBtn.Activated:Connect(function()
		if not desk then return end
		Berkas.askCustomerClarify(activeCounterIdx)
	end)

	table.insert(conns, Input.InputBegan:Connect(function(inp, processed)
		if processed or Input:GetFocusedTextBox() ~= nil or Gui.MenuIsOpen or not desk or Tangan.isBusyHandover() then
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
