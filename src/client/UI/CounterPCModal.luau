--!strict
-- CounterPCModal.luau
-- Pengendali monitor 3D PPOB_Monitor (1110x548) di meja kasir first-person.
-- Menghubungkan perangkat fisik MejaPC (tombol Power & LED), OS Laptop NusaOS 11 + portal NusaBayar PPOB (PPOBAppUI),
-- tampilan standby/lockscreen NusaOS saat berdiri dari kursi, penolakan penipu kasbon, perbaikan PC macet,
-- serta pencetakan Rekap Harian / Cetak Ulang di ReceiptModal.
-- 0 fungsi/tombol salin otomatis IDPEL (100% ketik manual).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local Audio = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local MejaPC = require(script.Parent.MejaPC)
local Art = require(script.Parent.NusaDesktopArt)
local PPOBAppUI = require(script.Parent.PPOBAppUI)
local ReceiptModal = require(script.Parent.ReceiptModal)
local Theme = require(script.Parent.Theme)

local CounterPCModal = {}

local C = Theme.Colors
local F = Theme.Fonts
local offset = UDim2.fromOffset
local hex = Color3.fromHex

local screenPart: BasePart? = nil
local terminal: Model? = nil
local surfaceGui: SurfaceGui? = nil
local rootFrame: Frame? = nil
local standbyFrame: Frame? = nil
local standbyOffLayer: Frame? = nil
local standbyOnLayer: Frame? = nil
local standbyTitle: TextLabel? = nil
local standbySub: TextLabel? = nil
local standbyClock: TextLabel? = nil
local appInstance: PPOBAppUI.AppInstance? = nil
local returnToPcOverlay: TextButton? = nil
local returnToPcCallback: (() -> ())? = nil

local activeCustomer: ClientState.ClientCustomer? = nil
local activeCounter = 1
local isOpened = false
local onCloseCallback: (() -> ())? = nil
local mejaPowerBound = false

local function syncHardwarePowerVisual()
	local pState = if appInstance then appInstance.getPowerState() else "OFF"
	local stalled = ClientState.hasActiveDisruption("PC_STALLED", activeCounter)
	local effectiveState = if stalled and pState ~= "OFF" then "STALLED" else pState

	if terminal and terminal.Parent then
		terminal:SetAttribute("PowerState", effectiveState)
	end
	local mejaAny: any = MejaPC
	if typeof(mejaAny.setPowerState) == "function" then
		pcall(mejaAny.setPowerState, effectiveState)
	end

	if standbyFrame and standbyOffLayer and standbyOnLayer and standbyTitle and standbySub then
		if pState == "OFF" then
			standbyFrame.BackgroundColor3 = hex("091117")
			standbyOffLayer.Visible = true
			standbyOnLayer.Visible = false
		else
			standbyFrame.BackgroundColor3 = hex("0E3D47")
			standbyOffLayer.Visible = false
			standbyOnLayer.Visible = true
			local stateLabel = if stalled
				then "Komputer Tidak Merespons"
				elseif pState == "APP_MAIN" then "NusaBayar PPOB Aktif"
				elseif pState == "APP_LOGIN" then "NusaBayar PPOB: Belum Masuk"
				elseif pState == "BOOTING" then "Memulai NusaOS 11..."
				else "NusaOS 11 Terkunci"
			standbyTitle.Text = stateLabel
			standbySub.Text = "Saldo Deposit: " .. FormatUtil.formatRupiah(PPOBAppUI.getDepositBalance())
			if standbyClock then
				local rawClock = tostring(ClientState.getState().dayTimeLabel or "09:00")
				local hhmm = string.match(rawClock, "%d%d:%d%d") or "09:00"
				standbyClock.Text = hhmm .. " WIB"
			end
		end
	end
end

local function clearGamepadFocus()
	local focus = GuiService.SelectedObject
	if focus and rootFrame and focus:IsDescendantOf(rootFrame) then
		GuiService.SelectedObject = nil
	end
end

local function bindMejaPhysicalPowerOnce()
	if mejaPowerBound then
		return
	end
	local mejaAny: any = MejaPC
	if typeof(mejaAny.onPowerPressed) == "function" then
		mejaPowerBound = true
		pcall(mejaAny.onPowerPressed, function()
			if appInstance then
				appInstance.triggerPhysicalPower()
			end
		end)
	end
end

local function buildDisplay()
	local gui = MejaPC.display(Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui)
	surfaceGui = gui

	local root = Instance.new("Frame")
	root.Name = "CounterPCDrawer"
	root.Position = offset(0, 0)
	root.Size = offset(1110, 548)
	root.BackgroundColor3 = hex("091117")
	root.BorderSizePixel = 0
	root.SelectionGroup = true
	root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	root.Parent = gui
	rootFrame = root

	local retOverlay = Instance.new("TextButton")
	retOverlay.Name = "ReturnToPcOverlay"
	retOverlay.Position = offset(0, 0)
	retOverlay.Size = offset(1110, 548)
	retOverlay.BackgroundTransparency = 1
	retOverlay.BorderSizePixel = 0
	retOverlay.Text = ""
	retOverlay.AutoButtonColor = false
	retOverlay.Active = true
	retOverlay.Selectable = false
	retOverlay.ZIndex = 999
	retOverlay.Visible = false
	retOverlay.Parent = root
	retOverlay.Activated:Connect(function()
		if returnToPcCallback then
			returnToPcCallback()
		end
	end)
	returnToPcOverlay = retOverlay

	appInstance = PPOBAppUI.mountInto(root, {
		onPhysicalPowerRequested = function()
			local mejaAny: any = MejaPC
			if typeof(mejaAny.pressPower) == "function" then
				pcall(mejaAny.pressPower)
			end
		end,
		onRejectFraud = function()
			if activeCustomer then
				ClientState.requestAskExactCash(activeCounter, "REJECT_FRAUD")
			end
		end,
		onFixStalled = function()
			ClientState.requestFixMachine("PC_STALLED", activeCounter)
		end,
		onRequestSpecialPrint = function(modeStr: string, data: any)
			local recAny: any = ReceiptModal
			if typeof(recAny.openSpecialPrint) == "function" then
				pcall(recAny.openSpecialPrint, activeCounter, modeStr, data)
			end
		end,
	})

	-- Overlay Standby saat pemain tidak duduk di depan monitor (ZIndex >= 65 agar selalu di atas Start Menu)
	local standby = Instance.new("Frame")
	standby.Name = "Siaga"
	standby.Position = offset(0, 0)
	standby.Size = offset(1110, 548)
	standby.BackgroundColor3 = hex("091117")
	standby.BorderSizePixel = 0
	standby.ZIndex = 65
	standby.ClipsDescendants = true
	standby.Parent = root
	standbyFrame = standby

	-- Standby Mode OFF
	local offLayer = Instance.new("Frame")
	offLayer.Name = "SiagaMati"
	offLayer.Size = UDim2.fromScale(1, 1)
	offLayer.BackgroundColor3 = hex("091117")
	offLayer.BorderSizePixel = 0
	offLayer.ZIndex = 66
	offLayer.Parent = standby
	standbyOffLayer = offLayer

	local offRing = Instance.new("Frame")
	offRing.Name = "OffMedallion"
	offRing.Position = offset(505, 134)
	offRing.Size = offset(100, 100)
	offRing.BackgroundColor3 = hex("12222E")
	offRing.BorderSizePixel = 0
	offRing.ZIndex = 67
	Theme.addCorner(offRing, 50)
	Theme.addStroke(offRing, hex("294B63"), 2)
	offRing.Parent = offLayer
	Art.drawSystemIcon(offRing, "power", 52, UDim2.fromScale(0.5, 0.5), hex("64748B"), { bg = hex("12222E") })

	local offTitle = Instance.new("TextLabel")
	offTitle.Name = "OffStatus"
	offTitle.Position = offset(80, 256)
	offTitle.Size = offset(950, 48)
	offTitle.BackgroundTransparency = 1
	offTitle.AutoLocalize = false
	offTitle.Font = F.Heading
	offTitle.TextSize = 36
	offTitle.TextColor3 = hex("94A3B8")
	offTitle.TextXAlignment = Enum.TextXAlignment.Center
	offTitle.Text = "Tidak Ada Sinyal"
	offTitle.ZIndex = 67
	offTitle.Parent = offLayer

	local offSub = Instance.new("TextLabel")
	offSub.Name = "OffSubStatus"
	offSub.Position = offset(80, 312)
	offSub.Size = offset(950, 38)
	offSub.BackgroundTransparency = 1
	offSub.AutoLocalize = false
	offSub.Font = F.SemiBold
	offSub.TextSize = 26
	offSub.TextColor3 = hex("64748B")
	offSub.TextXAlignment = Enum.TextXAlignment.Center
	offSub.Text = "Komputer dalam keadaan mati"
	offSub.ZIndex = 67
	offSub.Parent = offLayer

	-- Standby Mode ON (Lockscreen Nusantara yang hidup terlihat dari ruang loket!)
	local onLayer = Instance.new("Frame")
	onLayer.Name = "SiagaNyala"
	onLayer.Size = UDim2.fromScale(1, 1)
	onLayer.BackgroundColor3 = hex("165E73")
	onLayer.BorderSizePixel = 0
	onLayer.ZIndex = 66
	onLayer.Visible = false
	onLayer.Parent = standby
	standbyOnLayer = onLayer

	Art.drawWallpaper(onLayer, 66)

	local lockCard = Instance.new("Frame")
	lockCard.Name = "KartuLockscreen"
	lockCard.Position = offset(225, 118)
	lockCard.Size = offset(660, 296)
	lockCard.BackgroundColor3 = hex("0D202C")
	lockCard.BackgroundTransparency = 0.12
	lockCard.BorderSizePixel = 0
	lockCard.ZIndex = 75
	Theme.addCorner(lockCard, 16)
	Theme.addStroke(lockCard, hex("386278"), 2)
	lockCard.Parent = onLayer

	Art.drawBootLogo(lockCard, 84, offset(330, 66), 76)

	local clk = Instance.new("TextLabel")
	clk.Name = "JamLockStatus"
	clk.Position = offset(24, 118)
	clk.Size = offset(612, 42)
	clk.BackgroundTransparency = 1
	clk.AutoLocalize = false
	clk.Font = F.Heading
	clk.TextSize = 36
	clk.TextColor3 = hex("F8FAFC")
	clk.TextXAlignment = Enum.TextXAlignment.Center
	clk.Text = "09:00 WIB"
	clk.ZIndex = 76
	clk.Parent = lockCard
	standbyClock = clk

	local stTitle = Instance.new("TextLabel")
	stTitle.Name = "Status"
	stTitle.Position = offset(24, 168)
	stTitle.Size = offset(612, 44)
	stTitle.BackgroundTransparency = 1
	stTitle.AutoLocalize = false
	stTitle.Font = F.Heading
	stTitle.TextSize = 30
	stTitle.TextColor3 = hex("BAE6FD")
	stTitle.TextXAlignment = Enum.TextXAlignment.Center
	stTitle.Text = "NusaOS 11 Terkunci"
	stTitle.ZIndex = 76
	stTitle.Parent = lockCard
	standbyTitle = stTitle

	local stSub = Instance.new("TextLabel")
	stSub.Name = "SubStatus"
	stSub.Position = offset(24, 220)
	stSub.Size = offset(612, 42)
	stSub.BackgroundTransparency = 1
	stSub.AutoLocalize = false
	stSub.Font = F.Heading
	stSub.TextSize = 30
	stSub.TextColor3 = C.Gold
	stSub.TextXAlignment = Enum.TextXAlignment.Center
	stSub.Text = "Saldo Deposit: Rp250.000"
	stSub.ZIndex = 76
	stSub.Parent = lockCard
	standbySub = stSub
end

function CounterPCModal.screen(): BasePart?
	return screenPart
end

function CounterPCModal.isVisible(): boolean
	return isOpened and screenPart ~= nil and screenPart.Parent ~= nil
end

function CounterPCModal.onClosed(cb: () -> ())
	onCloseCallback = cb
end

function CounterPCModal.showProcessing(durationSec: number)
	if appInstance and isOpened then
		appInstance.showProcessingBar(durationSec)
	end
end

local function refreshContext()
	if not appInstance then
		return
	end
	local cust = activeCustomer
	local stalled = (cust ~= nil and cust.state == "PC_STALLED")
		or ClientState.hasActiveDisruption("PC_STALLED", activeCounter)
	local processing = cust ~= nil and cust.state == "PROCESSING_PC"
	appInstance.setContext(activeCounter, cust, stalled, processing)
	syncHardwarePowerVisual()
end

function CounterPCModal.open(index: number, c: ClientState.ClientCustomer?)
	activeCounter = index
	activeCustomer = c
	isOpened = true
	bindMejaPhysicalPowerOnce()

	if surfaceGui and rootFrame and standbyFrame then
		surfaceGui.Enabled = true
		surfaceGui.Active = true
		rootFrame.Interactable = true
		standbyFrame.Visible = false
	end
	refreshContext()
end

function CounterPCModal.openStandalone(index: number?)
	local idx = index or activeCounter or 1
	local cust = ClientState.getMyCounterCustomer(idx)
	if cust and cust.state == "APPROACHING_COUNTER" then
		cust = nil
	end
	CounterPCModal.open(idx, cust)
end

function CounterPCModal.close()
	isOpened = false
	clearGamepadFocus()
	if surfaceGui and rootFrame and standbyFrame then
		local overlayActive = returnToPcOverlay ~= nil and returnToPcOverlay.Visible
		rootFrame.Interactable = overlayActive
		surfaceGui.Active = overlayActive
		standbyFrame.Visible = true
	end
	syncHardwarePowerVisual()
end

function CounterPCModal.unmount()
	CounterPCModal.close()
	if surfaceGui then
		surfaceGui.Adornee = nil
		surfaceGui.Enabled = false
	end
	screenPart = nil
	if terminal then
		terminal:Destroy()
		terminal = nil
	end
end

function CounterPCModal.mount(base: CFrame, folder: Folder)
	if terminal then
		CounterPCModal.unmount()
	end
	local model, part = MejaPC.mount(base, folder)
	terminal = model
	screenPart = part
	bindMejaPhysicalPowerOnce()

	if surfaceGui then
		surfaceGui.Adornee = part
		surfaceGui.Enabled = true
		if isOpened then
			CounterPCModal.open(activeCounter, activeCustomer)
		else
			CounterPCModal.close()
		end
	end
end

function CounterPCModal.init(_parentGui: ScreenGui)
	if surfaceGui then
		return
	end
	buildDisplay()
	bindMejaPhysicalPowerOnce()

	UserInputService.InputBegan:Connect(function(input, processed)
		if not CounterPCModal.isVisible() or processed or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
			return
		end
		local tahap = Players.LocalPlayer:GetAttribute("KasirTahap")
		if tahap == "berkas" or tahap == "struk" or tahap == "laci" or tahap == "antar" or tahap == "duduk" then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if input.KeyCode == Enum.KeyCode.R and activeCustomer then
			local isFraud = activeCustomer.archetypeId == "penipu_kasbon"
				or activeCustomer.isFraud == true
				or activeCustomer.fraudSuspected == true
			if isFraud then
				Audio.play("sfx_ui_click")
				ClientState.requestAskExactCash(activeCounter, "REJECT_FRAUD")
				return
			end
		end
		if appInstance then
			appInstance.handleKeyInput(input.KeyCode)
		end
	end)

	ClientState.onStateChanged(function()
		if isOpened then
			refreshContext()
		else
			syncHardwarePowerVisual()
		end
	end)

	PPOBAppUI.onSyncChanged(function()
		syncHardwarePowerVisual()
	end)

	if screenPart and surfaceGui then
		surfaceGui.Adornee = screenPart
		surfaceGui.Enabled = true
		if isOpened then
			CounterPCModal.open(activeCounter, activeCustomer)
		else
			CounterPCModal.close()
		end
	end
end

function CounterPCModal.setReturnToPcOverlay(visible: boolean, onClick: (() -> ())?)
	returnToPcCallback = onClick
	if returnToPcOverlay then
		returnToPcOverlay.Visible = visible
		returnToPcOverlay.Active = visible
	end
	if surfaceGui and rootFrame then
		local keepActive = isOpened or visible
		surfaceGui.Active = keepActive
		rootFrame.Interactable = keepActive
	end
end

return CounterPCModal
