--!strict
-- HUDController.luau
-- HUD DOM-style mobile-first Milestone 2 sesuai roblox-loket-art & roblox-ui:
-- - Top-Left: StatsCard (Nama Loket + Gang, Saldo Komisi, Reputasi)
-- - Top-Center: Pill Jam Kampung + Ticker "Info Warga Hari Ini" + Badge BUKA/ISTIRAHAT,
--               Objective Pill, dan Disruption Alert Banner ("Atasi Gangguan!")
-- - Top-Right: Tombol Audio (SFX & Musik) kompak ramah sentuh (>= 44px)
-- - Left Dock: Layani Loket 1, Toko & Upgrade (buka ShopModal), Nama Loket, dan Badge Ambil Komisi Pegawai.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local AudioController = require(script.Parent.Parent.AudioController)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Theme)

local HUDController = {}

local screenGui: ScreenGui? = nil
local cashLabel: TextLabel? = nil
local repLabel: TextLabel? = nil
local plotBadgeLabel: TextLabel? = nil
local plotBadgePill: TextButton? = nil
local plotNumberTag: TextLabel? = nil

local clockPill: Frame? = nil
local clockLabel: TextLabel? = nil
local surgePill: Frame? = nil
local surgeLabel: TextLabel? = nil
local restBadge: Frame? = nil
local restBadgeLabel: TextLabel? = nil

local objectiveFrame: Frame? = nil
local objectiveLabel: TextLabel? = nil
local disruptionBanner: Frame? = nil
local disruptionTextLabel: TextLabel? = nil
local disruptionFixBtn: TextButton? = nil

local sfxAudioBtn: TextButton? = nil
local bgmAudioBtn: TextButton? = nil
local serveBtn: TextButton? = nil
local upgradeDot: Frame? = nil
local collectTrayBtn: TextButton? = nil
local toastContainer: Frame? = nil
local leftDock: Frame? = nil

local onServeRequested: (() -> ())? = nil
local onRenameRequested: (() -> ())? = nil
local onShopRequested: (() -> ())? = nil
local onCollectTrayRequested: (() -> ())? = nil
local onFixDisruptionRequested: ((string, number) -> ())? = nil
local onForceCloseAuxiliaryModals: (() -> ())? = nil

local isTransactionDrawerOpen = false
local isShopModalOpen = false
local isExchangeModalOpen = false
local isNameModalOpen = false
local isAtCashierZone = false
local activeTopDisruption: ClientState.ActiveDisruption? = nil

function HUDController.onServeButtonClicked(cb: () -> ())
	onServeRequested = cb
end

function HUDController.onRenameButtonClicked(cb: () -> ())
	onRenameRequested = cb
end

function HUDController.onShopButtonClicked(cb: () -> ())
	onShopRequested = cb
end

function HUDController.onCollectTrayClicked(cb: () -> ())
	onCollectTrayRequested = cb
end

function HUDController.onFixDisruptionClicked(cb: (string, number) -> ())
	onFixDisruptionRequested = cb
end

function HUDController.onCloseAuxiliaryModals(cb: () -> ())
	onForceCloseAuxiliaryModals = cb
end

local function updateTouchControlsForDrawer()
	local anyOpen = isTransactionDrawerOpen or isShopModalOpen or isExchangeModalOpen or isNameModalOpen
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		pcall(function()
			GuiService.TouchControlsEnabled = not anyOpen
		end)
	end
end

local function refreshLeftDockVisibility()
	if leftDock then
		leftDock.Visible = not (isTransactionDrawerOpen or isShopModalOpen or isExchangeModalOpen or isNameModalOpen)
	end
end

function HUDController.isTransactionModalOpen(): boolean
	return isTransactionDrawerOpen
end

function HUDController.isAnyModalOpen(): boolean
	return isTransactionDrawerOpen or isShopModalOpen or isExchangeModalOpen or isNameModalOpen
end

function HUDController.setTransactionModalOpen(isOpen: boolean)
	isTransactionDrawerOpen = isOpen
	if isOpen and (isShopModalOpen or isExchangeModalOpen) then
		isShopModalOpen = false
		isExchangeModalOpen = false
		if onForceCloseAuxiliaryModals then
			onForceCloseAuxiliaryModals()
		end
	end
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setShopModalOpen(isOpen: boolean)
	isShopModalOpen = isOpen
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setExchangeModalOpen(isOpen: boolean)
	isExchangeModalOpen = isOpen
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setNameModalOpen(isOpen: boolean)
	isNameModalOpen = isOpen
	if isOpen and (isShopModalOpen or isExchangeModalOpen) then
		isShopModalOpen = false
		isExchangeModalOpen = false
		if onForceCloseAuxiliaryModals then
			onForceCloseAuxiliaryModals()
		end
	end
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

local function triggerRenameModal()
	if isTransactionDrawerOpen then
		return
	end
	AudioController.play("sfx_ui_click")
	if onRenameRequested then
		onRenameRequested()
	end
end

local function isUpgradeDef(entry: any): boolean
	return typeof(entry) == "table"
		and typeof(entry.displayName) == "string"
		and typeof(entry.tiers) == "table"
		and typeof(entry.maxLevel) == "number"
end

local function canAffordAnyUpgrade(state: ClientState.SyncedState): boolean
	local cfgAny = UpgradesConfig :: any
	for id, def in pairs(cfgAny) do
		if typeof(id) == "string" and isUpgradeDef(def) then
			local curLv = ClientState.getUpgradeLevel(id)
			if curLv < def.maxLevel then
				local nextTier = def.tiers[curLv + 1]
				if nextTier and typeof(nextTier.cost) == "number" and state.cash >= nextTier.cost then
					local prereqOk = true
					if typeof(cfgAny.checkPrerequisite) == "function" then
						local ok, passed = pcall(cfgAny.checkPrerequisite, id, state.upgrades)
						if ok and typeof(passed) == "boolean" then
							prereqOk = passed
						end
					elseif typeof(nextTier.requires) == "table" then
						for reqId, reqLv in pairs(nextTier.requires) do
							if ClientState.getUpgradeLevel(reqId) < reqLv then
								prereqOk = false
								break
							end
						end
					end
					if prereqOk then
						return true
					end
				end
			end
		end
	end
	return false
end

local function isSmallChangeLow(state: ClientState.SyncedState): boolean
	local stock = state.drawerStock
	if typeof(stock) ~= "table" then
		return false
	end
	local smallNotes = (stock["1000"] or 0) + (stock["2000"] or 0) + (stock["5000"] or 0) + (stock["10000"] or 0)
	local largeNotes = (stock["50000"] or 0) + (stock["100000"] or 0)
	return smallNotes <= 5 and largeNotes >= 1
end

local function getAssignedGangLabel(state: ClientState.SyncedState): string
	local stateGang = state.gangName
	if typeof(stateGang) == "string" and stateGang ~= "" then
		return stateGang
	end
	local plotIndex = state.plotIndex
	if not plotIndex then
		return "Kampung"
	end
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot_" .. tostring(plotIndex))
	local gang = plot and plot:GetAttribute("GangName")
	if typeof(gang) == "string" and gang ~= "" then
		return gang
	end
	return "Loket #" .. tostring(plotIndex)
end

local function getDisplayLoketTitle(state: ClientState.SyncedState): string
	local customName = state.loketName
	if typeof(customName) == "string" and customName ~= "" then
		return customName
	end
	return "Loket #" .. tostring(state.plotIndex or 1)
end

local function refreshDisruptionBanner()
	if not disruptionBanner or not disruptionTextLabel or not disruptionFixBtn then
		return
	end
	local activeList = ClientState.getActiveDisruptions()
	local top = activeList[1]
	activeTopDisruption = top

	if top then
		local extraCount = #activeList - 1
		local suffix = if extraCount > 0 then string.format(" (+%d lainnya)", extraCount) else ""
		local counterTag = if top.kind == "PC_STALLED" or top.kind == "PRINTER_JAMMED"
			then string.format(" (Loket %d)", top.counterIndex)
			else ""
		local tapTag = if top.tapsRequired and top.tapsRequired > 1
			then string.format(" [%d/%d]", top.tapsDone or 0, top.tapsRequired)
			else ""
		disruptionTextLabel.Text = string.format("⚠ %s%s%s!%s", string.upper(top.label), counterTag, tapTag, suffix)

		if top.kind == "MCB_JEGLEK" then
			disruptionFixBtn.Text = "NAIKKAN MCB!"
		elseif top.kind == "ROUTER_DOWN" then
			disruptionFixBtn.Text = "RESET ROUTER!"
		elseif top.kind == "PRINTER_JAMMED" then
			disruptionFixBtn.Text = if tapTag ~= "" then ("BERESKAN " .. tapTag) else "BERESKAN!"
		else
			disruptionFixBtn.Text = if tapTag ~= "" then ("PERBAIKI " .. tapTag) else "ATASI GANGGUAN!"
		end

		disruptionBanner.Visible = true
		if toastContainer then
			toastContainer.Position = UDim2.new(0.5, 0, 0, 140)
		end
	else
		disruptionBanner.Visible = false
		if toastContainer then
			toastContainer.Position = UDim2.new(0.5, 0, 0, 96)
		end
	end
end

local function refreshObjective()
	if not objectiveLabel or not objectiveFrame or not serveBtn then
		return
	end
	local state = ClientState.getState()
	local cust = ClientState.getMyCounterCustomer(1)
	local gangLabel = getAssignedGangLabel(state)
	local loketTitle = getDisplayLoketTitle(state)

	local hasReady = cust ~= nil
		and (
			cust.state == "WAITING_INPUT"
			or cust.state == "PC_STALLED"
			or cust.state == "AWAITING_PAYMENT"
			or cust.state == "CASH_HANDLING"
			or cust.state == "QRIS_CONFIRM"
			or cust.state == "READY_TO_PRINT"
			or cust.state == "PRINTER_JAMMED"
			or cust.state == "READY_HANDOVER"
		)

	if hasReady and cust then
		if isAtCashierZone then
			serveBtn.BackgroundColor3 = Theme.Colors.Primary
			serveBtn.TextColor3 = Theme.Colors.TextInverse
			serveBtn.Text = "LAYANI\nLOKET 1"
		else
			serveBtn.BackgroundColor3 = Theme.Colors.GoldSoft
			serveBtn.TextColor3 = Theme.Colors.GoldText
			serveBtn.Text = "KE MEJA\nKASIR"
		end
	else
		serveBtn.BackgroundColor3 = Theme.Colors.SurfaceWhite
		serveBtn.TextColor3 = Theme.Colors.TextMuted
		serveBtn.Text = "LOKET 1\n(Tunggu)"
	end

	if state.restMode == true then
		objectiveLabel.Text = "Mode ISTIRAHAT aktif — pelanggan baru dijeda. Selesaikan antrean tersisa atau tukar uang!"
		objectiveFrame.BackgroundColor3 = Theme.Colors.WarnSoft
		objectiveLabel.TextColor3 = Theme.Colors.GoldText
	elseif state.upgrades.sign_level == 0 and state.cash >= 4000 then
		objectiveLabel.Text = "Saldo cukup! Tap 'TOKO & UPGRADE' untuk pasang Spanduk Baru (Rp4.000)!"
		objectiveFrame.BackgroundColor3 = Theme.Colors.GoldSoft
		objectiveLabel.TextColor3 = Theme.Colors.GoldText
	elseif cust and (cust.state == "WAITING_INPUT" or cust.state == "PC_STALLED") then
		if isAtCashierZone then
			objectiveLabel.Text = string.format(
				"%s menunggu di Loket 1 — tekan [E] atau tap 'LAYANI LOKET 1'!",
				cust.displayName
			)
			objectiveFrame.BackgroundColor3 = Theme.Colors.PrimarySoft
			objectiveLabel.TextColor3 = Theme.Colors.PrimaryDark
		else
			objectiveLabel.Text = string.format(
				"%s menunggu! Jalan ke %s (%s) dan berdiri di belakang meja kasir.",
				cust.displayName,
				loketTitle,
				gangLabel
			)
			objectiveFrame.BackgroundColor3 = Theme.Colors.GoldSoft
			objectiveLabel.TextColor3 = Theme.Colors.GoldText
		end
	elseif cust and (cust.state == "CASH_HANDLING" or cust.state == "AWAITING_PAYMENT" or cust.state == "QRIS_CONFIRM") then
		objectiveLabel.Text = "Selesaikan pembayaran Tunai / QRIS di drawer kasir bawah."
		objectiveFrame.BackgroundColor3 = Theme.Colors.PrimarySoft
		objectiveLabel.TextColor3 = Theme.Colors.PrimaryDark
	elseif cust and (cust.state == "READY_TO_PRINT" or cust.state == "PRINTER_JAMMED" or cust.state == "READY_HANDOVER") then
		objectiveLabel.Text = "Cetak struk Dot Matrix lalu serahkan ke pelanggan!"
		objectiveFrame.BackgroundColor3 = Theme.Colors.PrimarySoft
		objectiveLabel.TextColor3 = Theme.Colors.PrimaryDark
	elseif isSmallChangeLow(state) then
		objectiveLabel.Text = "Kembalian kecil menipis! Jalan ke Tukang Parkir / Minimarket untuk tukar uang."
		objectiveFrame.BackgroundColor3 = Theme.Colors.WarnSoft
		objectiveLabel.TextColor3 = Theme.Colors.GoldText
	elseif state.tutorialsCompleted == 0 then
		if isAtCashierZone then
			objectiveLabel.Text = "Pelanggan pertama segera tiba di loketmu — siap di meja kasir!"
		else
			objectiveLabel.Text = string.format(
				"Ikuti rambu arah menuju %s kamu di mulut %s!",
				loketTitle,
				gangLabel
			)
		end
		objectiveFrame.BackgroundColor3 = Theme.Colors.Surface
		objectiveLabel.TextColor3 = Theme.Colors.TextMain
	else
		objectiveLabel.Text = string.format(
			"%s (%s) aktif • Layani warga & kumpulkan komisi!",
			loketTitle,
			gangLabel
		)
		objectiveFrame.BackgroundColor3 = Theme.Colors.Surface
		objectiveLabel.TextColor3 = Theme.Colors.TextMain
	end
end

local function refreshTopBarM2(state: ClientState.SyncedState)
	-- 1. Pill Jam Kampung
	if clockLabel and clockPill then
		local rawTime = state.dayTimeLabel or "08:00 • Pagi"
		local lower = string.lower(rawTime)
		local icon = "☀ "
		if string.find(lower, "malam", 1, true) then
			icon = "☾ "
			clockPill.BackgroundColor3 = Color3.fromRGB(36, 46, 62)
			clockLabel.TextColor3 = Color3.fromRGB(246, 236, 198)
		elseif string.find(lower, "sore", 1, true) or string.find(lower, "senja", 1, true) then
			icon = "🌇 "
			clockPill.BackgroundColor3 = Theme.Colors.WarnSoft
			clockLabel.TextColor3 = Theme.Colors.GoldText
		else
			clockPill.BackgroundColor3 = Theme.Colors.Surface
			clockLabel.TextColor3 = Theme.Colors.TextMain
		end
		clockLabel.Text = icon .. rawTime
	end

	-- 2. Ticker Info Warga Hari Ini
	if surgeLabel and surgePill then
		local ticker = ClientState.getSurgeTickerText()
		surgeLabel.Text = ticker
		local rawSurge = state.surgeInfo
		local multVal = if typeof(rawSurge) == "table"
			then (tonumber((rawSurge :: any).commissionMult) or tonumber((rawSurge :: any).commissionMultiplier) or tonumber((rawSurge :: any).multiplier) or 1)
			else 1
		local hasSurge = multVal > 1.01
		surgePill.BackgroundColor3 = if hasSurge then Theme.Colors.GoldSoft else Theme.Colors.SurfaceWhite
		surgeLabel.TextColor3 = if hasSurge then Theme.Colors.GoldText else Theme.Colors.PrimaryDark
	end

	-- 3. Badge Status BUKA / ISTIRAHAT
	if restBadge and restBadgeLabel then
		local resting = state.restMode == true
		if resting then
			restBadge.BackgroundColor3 = Theme.Colors.Warn
			restBadgeLabel.Text = "ISTIRAHAT"
			restBadgeLabel.TextColor3 = Theme.Colors.TextInverse
		else
			restBadge.BackgroundColor3 = Theme.Colors.Primary
			restBadgeLabel.Text = "● BUKA"
			restBadgeLabel.TextColor3 = Theme.Colors.TextInverse
		end
	end

	-- 4. Banner Gangguan Aktif
	refreshDisruptionBanner()
end

local function refreshHUD(state: ClientState.SyncedState)
	if cashLabel then
		cashLabel.Text = FormatUtil.formatRupiah(state.cash)
	end
	if repLabel then
		repLabel.Text = "★ Reputasi " .. tostring(state.reputation)
	end
	if plotNumberTag then
		plotNumberTag.Text = "LOKET #" .. tostring(state.plotIndex or 1)
	end
	if plotBadgeLabel and plotBadgePill then
		local gangUpper = string.upper(getAssignedGangLabel(state))
		local customName = state.loketName
		if typeof(customName) == "string" and customName ~= "" then
			plotBadgeLabel.Text = string.upper(customName) .. " • " .. gangUpper
			plotBadgePill.BackgroundColor3 = Theme.Colors.PrimarySoft
			plotBadgeLabel.TextColor3 = Theme.Colors.PrimaryDark
		else
			plotBadgeLabel.Text = "PILIH NAMA • " .. gangUpper
			plotBadgePill.BackgroundColor3 = Theme.Colors.GoldSoft
			plotBadgeLabel.TextColor3 = Theme.Colors.GoldText
		end
	end
	if sfxAudioBtn then
		sfxAudioBtn.Text = if state.settings.sfxMuted then "SFX: OFF" else "SFX: ON"
		sfxAudioBtn.BackgroundColor3 = if state.settings.sfxMuted then Theme.Colors.SurfaceSubtle else Theme.Colors.SurfaceWhite
		sfxAudioBtn.TextColor3 = if state.settings.sfxMuted then Theme.Colors.TextMuted else Theme.Colors.TextMain
	end
	if bgmAudioBtn then
		bgmAudioBtn.Text = if state.settings.musicMuted then "Musik: OFF" else "Musik: ON"
		bgmAudioBtn.BackgroundColor3 = if state.settings.musicMuted then Theme.Colors.SurfaceSubtle else Theme.Colors.SurfaceWhite
		bgmAudioBtn.TextColor3 = if state.settings.musicMuted then Theme.Colors.TextMuted else Theme.Colors.PrimaryDark
	end
	if upgradeDot then
		upgradeDot.Visible = canAffordAnyUpgrade(state)
	end

	-- Badge Ambil Komisi Pegawai bila employeeTrayCash > 0
	if collectTrayBtn then
		local trayCash = ClientState.getEmployeeTrayCash()
		collectTrayBtn.Visible = trayCash > 0
		if trayCash > 0 then
			collectTrayBtn.Text = "KOMISI PEGAWAI\n+" .. FormatUtil.formatShortRupiah(trayCash)
		end
	end

	refreshTopBarM2(state)
	refreshObjective()
end

function HUDController.showToast(level: string, text: string)
	if not toastContainer then
		return
	end
	local existing = {}
	for _, child in ipairs(toastContainer:GetChildren()) do
		if child:IsA("Frame") then
			table.insert(existing, child)
		end
	end
	if #existing >= 2 then
		existing[1]:Destroy()
	end

	local accent = Theme.Colors.Primary
	local bgColor = Theme.Colors.SurfaceWhite
	if level == "error" then
		accent = Theme.Colors.Danger
		bgColor = Theme.Colors.DangerSoft
	elseif level == "warn" then
		accent = Theme.Colors.Warn
		bgColor = Theme.Colors.WarnSoft
	elseif level == "success" then
		accent = Theme.Colors.Primary
		bgColor = Theme.Colors.PrimarySoft
	end

	local pill = Instance.new("Frame")
	pill.Name = "ToastPill"
	pill.Size = UDim2.new(1, 0, 0, 38)
	pill.BackgroundColor3 = bgColor
	pill.BorderSizePixel = 0
	pill.Parent = toastContainer
	Theme.addCorner(pill, 10)
	Theme.addStroke(pill, accent, 1.5)

	local stripe = Instance.new("Frame")
	stripe.Size = UDim2.new(0, 6, 1, -10)
	stripe.Position = UDim2.new(0, 6, 0, 5)
	stripe.BackgroundColor3 = accent
	stripe.BorderSizePixel = 0
	stripe.Parent = pill
	Theme.addCorner(stripe, 3)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -24, 1, 0)
	lbl.Position = UDim2.new(0, 18, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.AutoLocalize = false
	lbl.RichText = false
	lbl.Text = text
	lbl.TextColor3 = Theme.Colors.TextMain
	lbl.Font = Theme.Fonts.SemiBold
	lbl.TextSize = 13
	lbl.TextWrapped = true
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = pill

	task.delay(3.4, function()
		if not pill.Parent then
			return
		end
		local fade = TweenService:Create(pill, TweenInfo.new(0.25), { BackgroundTransparency = 1 })
		fade:Play()
		task.delay(0.26, function()
			if pill.Parent then
				pill:Destroy()
			end
		end)
	end)
end

function HUDController.setAtCashierZone(inZone: boolean)
	if isAtCashierZone == inZone then
		return
	end
	isAtCashierZone = inZone
	refreshObjective()
end

function HUDController.init(): ScreenGui
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

	-- Kunci lanskap di HP & matikan hotbar Backpack default agar tombol angka 1-9,0 bebas untuk kasir IDPEL
	pcall(function()
		StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
		playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "PPOB_MainHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	screenGui = gui

	local root = Instance.new("Frame")
	root.Name = "HUDRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui
	Theme.attachResponsiveScale(root)

	-- =========================================================================
	-- 1. Top-Left Card: Identitas Loket, Saldo Komisi & Reputasi (284x96)
	-- =========================================================================
	local statsCard = Instance.new("Frame")
	statsCard.Name = "StatsCard"
	statsCard.Size = UDim2.fromOffset(284, 96)
	statsCard.Position = UDim2.fromScale(0.014, 0.018)
	statsCard.BackgroundColor3 = Theme.Colors.Surface
	statsCard.BorderSizePixel = 0
	statsCard.Parent = root
	Theme.addCorner(statsCard, 14)
	Theme.addStroke(statsCard, Theme.Colors.Border, 1.5)
	Theme.addPadding(statsCard, 8, 8, 12, 12)

	local badgePill = Instance.new("TextButton")
	badgePill.Name = "PlotBadgePill"
	badgePill.Size = UDim2.new(1, 0, 0, 22)
	badgePill.BackgroundColor3 = Theme.Colors.GoldSoft
	badgePill.Text = ""
	badgePill.AutoButtonColor = true
	badgePill.BorderSizePixel = 0
	badgePill.Parent = statsCard
	Theme.addCorner(badgePill, 6)
	Theme.addPadding(badgePill, 0, 0, 8, 8)
	badgePill.MouseButton1Click:Connect(triggerRenameModal)
	plotBadgePill = badgePill

	local badgeLbl = Instance.new("TextLabel")
	badgeLbl.Name = "PlotBadge"
	badgeLbl.Size = UDim2.fromScale(1, 1)
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.AutoLocalize = false
	badgeLbl.RichText = false
	badgeLbl.Text = "PILIH NAMA • KAMPUNG"
	badgeLbl.TextColor3 = Theme.Colors.GoldText
	badgeLbl.Font = Theme.Fonts.Heading
	badgeLbl.TextSize = 11
	badgeLbl.TextTruncate = Enum.TextTruncate.AtEnd
	badgeLbl.TextXAlignment = Enum.TextXAlignment.Left
	badgeLbl.Parent = badgePill
	plotBadgeLabel = badgeLbl

	local topRow = Instance.new("Frame")
	topRow.Size = UDim2.new(1, 0, 0, 14)
	topRow.Position = UDim2.new(0, 0, 0, 25)
	topRow.BackgroundTransparency = 1
	topRow.Parent = statsCard

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(0.62, 0, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "SALDO KOMISI"
	titleLbl.TextColor3 = Theme.Colors.TextMuted
	titleLbl.Font = Theme.Fonts.Heading
	titleLbl.TextSize = 10
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = topRow

	local numTag = Instance.new("TextLabel")
	numTag.Name = "PlotNumberTag"
	numTag.Size = UDim2.new(0.38, 0, 1, 0)
	numTag.Position = UDim2.new(0.62, 0, 0, 0)
	numTag.BackgroundTransparency = 1
	numTag.Text = "LOKET #1"
	numTag.TextColor3 = Theme.Colors.TextMuted
	numTag.Font = Theme.Fonts.Heading
	numTag.TextSize = 10
	numTag.TextXAlignment = Enum.TextXAlignment.Right
	numTag.Parent = topRow
	plotNumberTag = numTag

	local cashLbl = Instance.new("TextLabel")
	cashLbl.Name = "CashValue"
	cashLbl.Size = UDim2.new(1, 0, 0, 24)
	cashLbl.Position = UDim2.new(0, 0, 0, 38)
	cashLbl.BackgroundTransparency = 1
	cashLbl.Text = "Rp0"
	cashLbl.TextColor3 = Theme.Colors.PrimaryDark
	cashLbl.Font = Theme.Fonts.Heading
	cashLbl.TextSize = 22
	cashLbl.TextXAlignment = Enum.TextXAlignment.Left
	cashLbl.Parent = statsCard
	cashLabel = cashLbl

	local repLbl = Instance.new("TextLabel")
	repLbl.Name = "ReputationValue"
	repLbl.Size = UDim2.new(1, 0, 0, 16)
	repLbl.Position = UDim2.new(0, 0, 0, 64)
	repLbl.BackgroundTransparency = 1
	repLbl.Text = "★ Reputasi 0"
	repLbl.TextColor3 = Theme.Colors.GoldText
	repLbl.Font = Theme.Fonts.SemiBold
	repLbl.TextSize = 12
	repLbl.TextXAlignment = Enum.TextXAlignment.Left
	repLbl.Parent = statsCard
	repLabel = repLbl

	-- =========================================================================
	-- 2. Top-Center Stack (486px — clearance >= 60px dari StatsCard bahkan di iPhone SE!)
	-- =========================================================================

	-- Baris 2A: Pill Jam Kampung + Ticker "Info Warga Hari Ini" + Badge BUKA/ISTIRAHAT
	local infoStrip = Instance.new("Frame")
	infoStrip.Name = "TopInfoStrip"
	infoStrip.Size = UDim2.fromOffset(486, 32)
	infoStrip.Position = UDim2.new(0.5, 0, 0, 12)
	infoStrip.AnchorPoint = Vector2.new(0.5, 0)
	infoStrip.BackgroundTransparency = 1
	infoStrip.Parent = root

	local infoLayout = Instance.new("UIListLayout")
	infoLayout.FillDirection = Enum.FillDirection.Horizontal
	infoLayout.Padding = UDim.new(0, 6)
	infoLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	infoLayout.SortOrder = Enum.SortOrder.LayoutOrder
	infoLayout.Parent = infoStrip

	local cPill = Instance.new("Frame")
	cPill.Name = "ClockPill"
	cPill.Size = UDim2.fromOffset(168, 32)
	cPill.BackgroundColor3 = Theme.Colors.Surface
	cPill.BorderSizePixel = 0
	cPill.LayoutOrder = 1
	cPill.Parent = infoStrip
	Theme.addCorner(cPill, 9)
	Theme.addStroke(cPill, Theme.Colors.Border, 1.3)
	Theme.addPadding(cPill, 0, 0, 8, 8)
	clockPill = cPill

	local cLbl = Instance.new("TextLabel")
	cLbl.Name = "ClockLabel"
	cLbl.Size = UDim2.fromScale(1, 1)
	cLbl.BackgroundTransparency = 1
	cLbl.AutoLocalize = false
	cLbl.Text = "☀ Senin • 09:24 (Pagi)"
	cLbl.TextColor3 = Theme.Colors.TextMain
	cLbl.Font = Theme.Fonts.Heading
	cLbl.TextSize = 11
	cLbl.TextTruncate = Enum.TextTruncate.AtEnd
	cLbl.Parent = cPill
	clockLabel = cLbl

	local sPill = Instance.new("Frame")
	sPill.Name = "SurgeTickerPill"
	sPill.Size = UDim2.fromOffset(230, 32)
	sPill.BackgroundColor3 = Theme.Colors.SurfaceWhite
	sPill.BorderSizePixel = 0
	sPill.LayoutOrder = 2
	sPill.Parent = infoStrip
	Theme.addCorner(sPill, 9)
	Theme.addStroke(sPill, Theme.Colors.Border, 1.3)
	Theme.addPadding(sPill, 0, 0, 9, 9)
	surgePill = sPill

	local sLbl = Instance.new("TextLabel")
	sLbl.Name = "SurgeTickerText"
	sLbl.Size = UDim2.fromScale(1, 1)
	sLbl.BackgroundTransparency = 1
	sLbl.AutoLocalize = false
	sLbl.Text = "Info Warga: Suasana kampung ramai lancar"
	sLbl.TextColor3 = Theme.Colors.PrimaryDark
	sLbl.Font = Theme.Fonts.SemiBold
	sLbl.TextSize = 11
	sLbl.TextTruncate = Enum.TextTruncate.AtEnd
	sLbl.TextXAlignment = Enum.TextXAlignment.Left
	sLbl.Parent = sPill
	surgeLabel = sLbl

	local rBadge = Instance.new("Frame")
	rBadge.Name = "RestModeBadge"
	rBadge.Size = UDim2.fromOffset(76, 32)
	rBadge.BackgroundColor3 = Theme.Colors.Primary
	rBadge.BorderSizePixel = 0
	rBadge.LayoutOrder = 3
	rBadge.Parent = infoStrip
	Theme.addCorner(rBadge, 9)
	restBadge = rBadge

	local rLbl = Instance.new("TextLabel")
	rLbl.Name = "RestModeText"
	rLbl.Size = UDim2.fromScale(1, 1)
	rLbl.BackgroundTransparency = 1
	rLbl.AutoLocalize = false
	rLbl.Text = "● BUKA"
	rLbl.TextColor3 = Theme.Colors.TextInverse
	rLbl.Font = Theme.Fonts.Heading
	rLbl.TextSize = 11
	rLbl.Parent = rBadge
	restBadgeLabel = rLbl

	-- Baris 2B: Objective Guide Pill (Y = 50, height = 38)
	local objFrame = Instance.new("Frame")
	objFrame.Name = "ObjectivePill"
	objFrame.Size = UDim2.fromOffset(486, 38)
	objFrame.Position = UDim2.new(0.5, 0, 0, 50)
	objFrame.AnchorPoint = Vector2.new(0.5, 0)
	objFrame.BackgroundColor3 = Theme.Colors.Surface
	objFrame.BorderSizePixel = 0
	objFrame.Parent = root
	Theme.addCorner(objFrame, 11)
	Theme.addStroke(objFrame, Theme.Colors.Border, 1.4)
	Theme.addPadding(objFrame, 4, 4, 12, 12)
	objectiveFrame = objFrame

	local objLbl = Instance.new("TextLabel")
	objLbl.Name = "ObjectiveText"
	objLbl.Size = UDim2.fromScale(1, 1)
	objLbl.BackgroundTransparency = 1
	objLbl.AutoLocalize = false
	objLbl.RichText = false
	objLbl.Text = "Menunggu pelanggan pertama di Loket 1..."
	objLbl.TextColor3 = Theme.Colors.TextMain
	objLbl.Font = Theme.Fonts.SemiBold
	objLbl.TextSize = 12
	objLbl.TextWrapped = true
	objLbl.Parent = objFrame
	objectiveLabel = objLbl

	-- Baris 2C (Kondisional): Disruption Alert Banner + Tombol Cepat "ATASI GANGGUAN!"
	local dBanner = Instance.new("Frame")
	dBanner.Name = "DisruptionBanner"
	dBanner.Size = UDim2.fromOffset(486, 40)
	dBanner.Position = UDim2.new(0.5, 0, 0, 94)
	dBanner.AnchorPoint = Vector2.new(0.5, 0)
	dBanner.BackgroundColor3 = Theme.Colors.DangerSoft
	dBanner.BorderSizePixel = 0
	dBanner.Visible = false
	dBanner.Parent = root
	Theme.addCorner(dBanner, 11)
	Theme.addStroke(dBanner, Theme.Colors.Danger, 1.8)
	Theme.addPadding(dBanner, 4, 4, 12, 6)
	disruptionBanner = dBanner

	local dText = Instance.new("TextLabel")
	dText.Name = "DisruptionText"
	dText.Size = UDim2.new(1, -158, 1, 0)
	dText.BackgroundTransparency = 1
	dText.AutoLocalize = false
	dText.Text = "⚠ GANGGUAN OPERASIONAL AKTIF!"
	dText.TextColor3 = Theme.Colors.Danger
	dText.Font = Theme.Fonts.Heading
	dText.TextSize = 12
	dText.TextTruncate = Enum.TextTruncate.AtEnd
	dText.TextXAlignment = Enum.TextXAlignment.Left
	dText.Parent = dBanner
	disruptionTextLabel = dText

	local fixBtn = Theme.createButton({
		Name = "FixDisruptionBtn",
		Text = "ATASI GANGGUAN!",
		Size = UDim2.fromOffset(148, 32),
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.Danger,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 8,
		Parent = dBanner,
	})
	fixBtn.MouseButton1Click:Connect(function()
		local top = activeTopDisruption
		if not top then
			return
		end
		AudioController.play("sfx_ui_click")
		if onFixDisruptionRequested then
			onFixDisruptionRequested(top.kind, top.counterIndex)
		else
			ClientState.requestFixMachine(top.kind, top.counterIndex)
		end
	end)
	disruptionFixBtn = fixBtn

	-- =========================================================================
	-- 3. Top-Right Audio Controls (SFX & Musik, masing-masing >= 44px tinggi)
	-- =========================================================================
	local topRight = Instance.new("Frame")
	topRight.Name = "TopRightAudio"
	topRight.Size = UDim2.fromOffset(210, 44)
	topRight.Position = UDim2.fromScale(0.986, 0.018)
	topRight.AnchorPoint = Vector2.new(1, 0)
	topRight.BackgroundTransparency = 1
	topRight.Parent = root

	local trLayout = Instance.new("UIListLayout")
	trLayout.FillDirection = Enum.FillDirection.Horizontal
	trLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	trLayout.Padding = UDim.new(0, 6)
	trLayout.SortOrder = Enum.SortOrder.LayoutOrder
	trLayout.Parent = topRight

	local bgmBtn = Theme.createButton({
		Name = "MusicToggleBtn",
		Text = "Musik: ON",
		Size = UDim2.fromOffset(102, 44),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.PrimaryDark,
		Font = Theme.Fonts.SemiBold,
		TextSize = 12,
		Radius = 11,
		LayoutOrder = 1,
		Parent = topRight,
	})
	Theme.addStroke(bgmBtn, Theme.Colors.Border, 1.5)
	bgmBtn.MouseButton1Click:Connect(function()
		local st = ClientState.getState()
		local nextMuted = not st.settings.musicMuted
		AudioController.applySettings({ sfxMuted = st.settings.sfxMuted, musicMuted = nextMuted })
		ClientState.fireServer(RemotesContract.ClientToServer.RequestUpdateSettings, "musicMuted", nextMuted)
	end)
	bgmAudioBtn = bgmBtn

	local muteBtn = Theme.createButton({
		Name = "AudioToggleBtn",
		Text = "SFX: ON",
		Size = UDim2.fromOffset(102, 44),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.SemiBold,
		TextSize = 12,
		Radius = 11,
		LayoutOrder = 2,
		Parent = topRight,
	})
	Theme.addStroke(muteBtn, Theme.Colors.Border, 1.5)
	muteBtn.MouseButton1Click:Connect(function()
		local st = ClientState.getState()
		local nextMuted = not st.settings.sfxMuted
		AudioController.applySettings({ sfxMuted = nextMuted, musicMuted = st.settings.musicMuted })
		ClientState.fireServer(RemotesContract.ClientToServer.RequestUpdateSettings, "sfxMuted", nextMuted)
	end)
	sfxAudioBtn = muteBtn

	-- =========================================================================
	-- 4. Left Dock (di tengah-kiri, aman di bawah StatsCard & di atas joystick HP)
	-- =========================================================================
	local dock = Instance.new("Frame")
	dock.Name = "LeftDock"
	dock.Size = UDim2.fromOffset(132, 224)
	dock.Position = UDim2.fromScale(0.014, 0.43)
	dock.AnchorPoint = Vector2.new(0, 0.5)
	dock.BackgroundTransparency = 1
	dock.Parent = root
	leftDock = dock

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.FillDirection = Enum.FillDirection.Vertical
	dockLayout.Padding = UDim.new(0, 8)
	dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dockLayout.Parent = dock

	local serveButton = Theme.createButton({
		Name = "QuickServeBtn",
		Text = "LOKET 1\n(Tunggu)",
		Size = UDim2.fromOffset(126, 50),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.TextMuted,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 12,
		LayoutOrder = 1,
		Parent = dock,
	})
	Theme.addStroke(serveButton, Theme.Colors.Border, 1.5)
	serveButton.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		if onServeRequested then
			onServeRequested()
		end
	end)
	serveBtn = serveButton

	-- Tetap gunakan nama "UpgradeMenuBtn" agar tombol "Toko & Upgrade" kompatibel penuh dengan QA
	local shopButton = Theme.createButton({
		Name = "UpgradeMenuBtn",
		Text = "TOKO &\nUPGRADE",
		Size = UDim2.fromOffset(126, 50),
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 12,
		LayoutOrder = 2,
		Parent = dock,
	})
	Theme.addStroke(shopButton, Color3.fromRGB(186, 128, 0), 1.5)
	shopButton.MouseButton1Click:Connect(function()
		if isTransactionDrawerOpen or isNameModalOpen then
			return
		end
		AudioController.play("sfx_ui_click")
		if onShopRequested then
			onShopRequested()
		end
	end)

	local dot = Instance.new("Frame")
	dot.Name = "AffordableDot"
	dot.Size = UDim2.fromOffset(16, 16)
	dot.Position = UDim2.new(1, -4, 0, -4)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = Theme.Colors.Primary
	dot.Visible = false
	dot.Parent = shopButton
	Theme.addCorner(dot, 8)
	Theme.addStroke(dot, Theme.Colors.SurfaceWhite, 2)
	upgradeDot = dot

	local renameDockBtn = Theme.createButton({
		Name = "RenameLoketBtn",
		Text = "NAMA LOKET",
		Size = UDim2.fromOffset(126, 40),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.PrimaryDark,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 11,
		LayoutOrder = 3,
		Parent = dock,
	})
	Theme.addStroke(renameDockBtn, Theme.Colors.Primary, 1.5)
	renameDockBtn.MouseButton1Click:Connect(triggerRenameModal)

	-- Badge Ambil Komisi Pegawai (hanya muncul bila employeeTrayCash > 0)
	local trayBtn = Theme.createButton({
		Name = "CollectTrayBtn",
		Text = "KOMISI PEGAWAI\n+Rp0",
		Size = UDim2.fromOffset(126, 50),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 11,
		Radius = 12,
		LayoutOrder = 4,
		Parent = dock,
	})
	trayBtn.Visible = false
	Theme.addStroke(trayBtn, Theme.Colors.Gold, 2)
	trayBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_coin_reward")
		if onCollectTrayRequested then
			onCollectTrayRequested()
		else
			ClientState.requestCollectTray()
		end
	end)
	collectTrayBtn = trayBtn

	-- =========================================================================
	-- 5. Toast Stack (di bawah Objective Pill / Disruption Banner)
	-- =========================================================================
	local toasts = Instance.new("Frame")
	toasts.Name = "ToastStack"
	toasts.Size = UDim2.fromOffset(468, 86)
	toasts.Position = UDim2.new(0.5, 0, 0, 96)
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.BackgroundTransparency = 1
	toasts.Parent = root
	toastContainer = toasts

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.FillDirection = Enum.FillDirection.Vertical
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.Parent = toasts

	ClientState.onStateChanged(function(st)
		AudioController.applySettings(st.settings)
		refreshHUD(st)
	end)
	ClientState.onCustomerChanged(function()
		refreshObjective()
	end)
	ClientState.onToast(function(toast)
		HUDController.showToast(toast.level, toast.text)
	end)

	refreshHUD(ClientState.getState())
	return gui
end

return HUDController
