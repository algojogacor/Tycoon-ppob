--!strict
-- HUDController.luau
-- HUD DOM-style mobile-first Milestone 4 sesuai roblox-loket-art & roblox-ui:
-- - Top-Left: StatsCard (Nama Loket + Gang, Saldo Komisi, Reputasi & Multiplier Rebirth)
-- - Top-Center: TopInfoStrip (Jam Kampung + SurgeTickerPill 340px bebas elipsis + Badge BUKA/ISTIRAHAT
--               + sub-row Event Musiman & 2x Komisi Boost MM:SS), Objective Pill, Disruption Banner, Offline Banner
-- - Top-Right: Tombol Audio (SFX & Musik) + ToastStack otomatis kanan-atas pada ponsel kecil (<800x420) / modal aktif
-- - Left Dock: Layani Loket 1, Toko & Upgrade, Misi & Warga, Rebirth, Nama Loket, & Komisi Pegawai.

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
local restBadge: TextButton? = nil
local eventBoostRow: Frame? = nil
local seasonalEventPill: Frame? = nil
local seasonalEventStroke: UIStroke? = nil
local seasonalEventLabel: TextLabel? = nil
local boostPill: Frame? = nil
local boostLabel: TextLabel? = nil
local hudRootRef: Frame? = nil
local lastAnnouncedEventId: string? = nil
local wasBoostActive = false

local TOP_STRIP_BASE_WIDTH = 602
local CLOCK_PILL_WIDTH = 156
local REST_BADGE_WIDTH = 96
local ROW_GAP_PX = 5
local currentStripWidth = TOP_STRIP_BASE_WIDTH
local currentCenterScaleX = 0.5
local currentCenterOffsetX = 0

local objectiveFrame: Frame? = nil
local objectiveLabel: TextLabel? = nil
local disruptionBanner: Frame? = nil
local disruptionTextLabel: TextLabel? = nil
local disruptionFixBtn: TextButton? = nil

local sfxAudioBtn: TextButton? = nil
local bgmAudioBtn: TextButton? = nil
local serveBtn: TextButton? = nil
local toggleLoketBtn: TextButton? = nil
local toggleLoketStroke: UIStroke? = nil
local upgradeDot: Frame? = nil
local questBtn: TextButton? = nil
local questClaimableDot: Frame? = nil
local rebirthBtn: TextButton? = nil
local rebirthReadyDot: Frame? = nil
local collectTrayBtn: TextButton? = nil
local toastContainer: Frame? = nil
local leftDock: Frame? = nil
local topInfoStripRef: Frame? = nil
local offlineBanner: Frame? = nil
local offlineSubLabel: TextLabel? = nil
local offlineDismissToken = 0
local lastOfflineBannerKey: string? = nil
local shouldShowDisruptionBanner = false
local shouldShowOfflineBanner = false

local onServeRequested: (() -> ())? = nil
local onToggleLoketOpenRequested: (() -> ())? = nil
local onRenameRequested: (() -> ())? = nil
local onShopRequested: (() -> ())? = nil
local onQuestRequested: (() -> ())? = nil
local onRebirthRequested: (() -> ())? = nil
local onCollectTrayRequested: (() -> ())? = nil
local onFixDisruptionRequested: ((string, number) -> ())? = nil
local onForceCloseAuxiliaryModals: (() -> ())? = nil
local onForceCloseM3Modals: (() -> ())? = nil

local isTransactionDrawerOpen = false
local isShopModalOpen = false
local isExchangeModalOpen = false
local isNameModalOpen = false
local isQuestModalOpen = false
local isRebirthModalOpen = false
local isAtCashierZone = false
local activeTopDisruption: ClientState.ActiveDisruption? = nil

function HUDController.onServeButtonClicked(cb: () -> ())
	onServeRequested = cb
end

function HUDController.onToggleLoketOpenClicked(cb: () -> ())
	onToggleLoketOpenRequested = cb
end

function HUDController.onRenameButtonClicked(cb: () -> ())
	onRenameRequested = cb
end

function HUDController.onShopButtonClicked(cb: () -> ())
	onShopRequested = cb
end

function HUDController.onQuestButtonClicked(cb: () -> ())
	onQuestRequested = cb
end

function HUDController.onRebirthButtonClicked(cb: () -> ())
	onRebirthRequested = cb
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

function HUDController.onCloseM3Modals(cb: () -> ())
	onForceCloseM3Modals = cb
end

local function closeM3ModalsIfOpen()
	if isQuestModalOpen or isRebirthModalOpen then
		isQuestModalOpen = false
		isRebirthModalOpen = false
		if onForceCloseM3Modals then
			onForceCloseM3Modals()
		end
	end
end

local function isAnyCenterModalOpen(): boolean
	return isShopModalOpen or isExchangeModalOpen or isNameModalOpen or isQuestModalOpen or isRebirthModalOpen
end

local function isSmallPhoneViewport(): boolean
	local cam = Workspace.CurrentCamera
	if cam and cam.ViewportSize.X > 10 and cam.ViewportSize.Y > 10 then
		if cam.ViewportSize.Y < 420 or cam.ViewportSize.X < 800 then
			return true
		end
	end
	if screenGui and screenGui.AbsoluteSize.X > 10 and screenGui.AbsoluteSize.Y > 10 then
		if screenGui.AbsoluteSize.Y < 420 or screenGui.AbsoluteSize.X < 800 then
			return true
		end
	end
	return false
end

local function hasEventOrBoostSubRow(): boolean
	local hasEvent = seasonalEventPill ~= nil and seasonalEventPill.Visible
	local hasBoost = boostPill ~= nil and boostPill.Visible
	return hasEvent or hasBoost
end

local function computeTopCenterMetrics(): (number, number, number)
	local virtualW = 1280
	if hudRootRef and hudRootRef.AbsoluteSize.X > 10 then
		local scaleObj = hudRootRef:FindFirstChild("ResponsiveScale")
		local curScale = if scaleObj and scaleObj:IsA("UIScale") and scaleObj.Scale > 0.05 then scaleObj.Scale else 1
		virtualW = hudRootRef.AbsoluteSize.X / curScale
	end

	local leftBound = virtualW * 0.014 + 264 + 8
	local rightBound = virtualW * 0.986 - 198 - 8
	local availGap = math.max(360, rightBound - leftBound)
	local stripW = math.clamp(math.floor(availGap), 360, TOP_STRIP_BASE_WIDTH)

	local halfW = stripW * 0.5
	local defaultCenter = virtualW * 0.5
	local offsetX = 0
	if defaultCenter - halfW < leftBound or defaultCenter + halfW > rightBound then
		local midX = (leftBound + rightBound) * 0.5
		offsetX = math.round(midX - defaultCenter)
	end

	return stripW, 0.5, offsetX
end

local function updateToastPlacement()
	if not toastContainer then
		return
	end
	if isAnyCenterModalOpen() or isSmallPhoneViewport() then
		toastContainer.Size = UDim2.fromOffset(316, 86)
		toastContainer.Position = UDim2.new(0.986, 0, 0, 64)
		toastContainer.AnchorPoint = Vector2.new(1, 0)
	else
		local stripH = if hasEventOrBoostSubRow() then 61 else 30
		local objY = 10 + stripH + 6
		local disruptY = objY + 38 + 6
		local topY = if disruptionBanner and disruptionBanner.Visible then (disruptY + 46) else disruptY
		if offlineBanner and offlineBanner.Visible then
			topY += 72
		end
		toastContainer.Size = UDim2.fromOffset(486, 86)
		toastContainer.Position = UDim2.new(currentCenterScaleX, currentCenterOffsetX, 0, topY)
		toastContainer.AnchorPoint = Vector2.new(0.5, 0)
	end
end

local function layoutTopCenterStack()
	local stripW, centerScaleX, centerOffsetX = computeTopCenterMetrics()
	currentStripWidth = stripW
	currentCenterScaleX = centerScaleX
	currentCenterOffsetX = centerOffsetX

	local hasSubRow = hasEventOrBoostSubRow()
	local stripH = if hasSubRow then 61 else 30

	if topInfoStripRef then
		topInfoStripRef.Size = UDim2.fromOffset(stripW, stripH)
		topInfoStripRef.Position = UDim2.new(centerScaleX, centerOffsetX, 0, 10)
	end
	if surgePill then
		local surgeW = math.max(130, stripW - CLOCK_PILL_WIDTH - REST_BADGE_WIDTH - ROW_GAP_PX * 2)
		surgePill.Size = UDim2.fromOffset(surgeW, 30)
	end
	if eventBoostRow then
		eventBoostRow.Visible = hasSubRow
	end
	if seasonalEventPill and boostPill then
		local evVis = seasonalEventPill.Visible
		local boVis = boostPill.Visible
		if evVis and boVis then
			local boW = math.min(216, math.floor(stripW * 0.40))
			local evW = math.max(140, stripW - boW - 6)
			seasonalEventPill.Size = UDim2.fromOffset(evW, 26)
			boostPill.Size = UDim2.fromOffset(boW, 26)
		elseif evVis then
			seasonalEventPill.Size = UDim2.fromOffset(math.min(380, stripW), 26)
		elseif boVis then
			boostPill.Size = UDim2.fromOffset(math.min(236, stripW), 26)
		end
	end

	local centerOpen = isAnyCenterModalOpen()

	local objY = 10 + stripH + 6
	if objectiveFrame then
		objectiveFrame.Visible = not centerOpen
		objectiveFrame.Size = UDim2.fromOffset(stripW, 38)
		objectiveFrame.Position = UDim2.new(centerScaleX, centerOffsetX, 0, objY)
	end

	local disruptY = objY + 38 + 6
	if disruptionBanner then
		disruptionBanner.Visible = (not centerOpen) and shouldShowDisruptionBanner
		disruptionBanner.Size = UDim2.fromOffset(stripW, 40)
		disruptionBanner.Position = UDim2.new(centerScaleX, centerOffsetX, 0, disruptY)
	end

	if offlineBanner then
		offlineBanner.Visible = (not centerOpen) and shouldShowOfflineBanner
		offlineBanner.Size = UDim2.fromOffset(math.min(468, stripW), 66)
		local bannerY = if disruptionBanner and disruptionBanner.Visible then (disruptY + 46) else disruptY
		offlineBanner.Position = UDim2.new(centerScaleX, centerOffsetX, 0, bannerY)
	end

	updateToastPlacement()
end

local function updateTouchControlsForDrawer()
	local anyOpen = isTransactionDrawerOpen
		or isShopModalOpen
		or isExchangeModalOpen
		or isNameModalOpen
		or isQuestModalOpen
		or isRebirthModalOpen
	if not anyOpen then
		pcall(function()
			GuiService.TouchControlsEnabled = true
		end)
	elseif UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		pcall(function()
			GuiService.TouchControlsEnabled = false
		end)
	end
end

local function refreshLeftDockVisibility()
	local dockVisible = not (
		isTransactionDrawerOpen
		or isShopModalOpen
		or isExchangeModalOpen
		or isNameModalOpen
		or isQuestModalOpen
		or isRebirthModalOpen
	)
	if leftDock then
		leftDock.Visible = dockVisible
	end
	if collectTrayBtn then
		collectTrayBtn.Visible = dockVisible and (ClientState.getEmployeeTrayCash() > 0)
	end
	layoutTopCenterStack()
end

function HUDController.isTransactionModalOpen(): boolean
	return isTransactionDrawerOpen
end

function HUDController.isAnyModalOpen(): boolean
	return isTransactionDrawerOpen
		or isShopModalOpen
		or isExchangeModalOpen
		or isNameModalOpen
		or isQuestModalOpen
		or isRebirthModalOpen
end

function HUDController.setTransactionModalOpen(isOpen: boolean)
	isTransactionDrawerOpen = isOpen
	if isOpen then
		if isShopModalOpen or isExchangeModalOpen then
			isShopModalOpen = false
			isExchangeModalOpen = false
			if onForceCloseAuxiliaryModals then
				onForceCloseAuxiliaryModals()
			end
		end
		closeM3ModalsIfOpen()
	end
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setShopModalOpen(isOpen: boolean)
	isShopModalOpen = isOpen
	if isOpen then
		closeM3ModalsIfOpen()
	end
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setExchangeModalOpen(isOpen: boolean)
	isExchangeModalOpen = isOpen
	if isOpen then
		closeM3ModalsIfOpen()
	end
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setNameModalOpen(isOpen: boolean)
	isNameModalOpen = isOpen
	if isOpen then
		if isShopModalOpen or isExchangeModalOpen then
			isShopModalOpen = false
			isExchangeModalOpen = false
			if onForceCloseAuxiliaryModals then
				onForceCloseAuxiliaryModals()
			end
		end
		closeM3ModalsIfOpen()
	end
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setQuestModalOpen(isOpen: boolean)
	isQuestModalOpen = isOpen
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setRebirthModalOpen(isOpen: boolean)
	isRebirthModalOpen = isOpen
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

		shouldShowDisruptionBanner = true
	else
		shouldShowDisruptionBanner = false
	end
	layoutTopCenterStack()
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

	if state.restMode == true then
		serveBtn.BackgroundColor3 = Theme.Colors.DangerSoft
		serveBtn.TextColor3 = Theme.Colors.Danger
		serveBtn.Text = "LOKET\nTUTUP"
	elseif hasReady and cust then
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
		objectiveLabel.Text = "Loket sedang TUTUP (bebas penalti reputasi) — bebas keliling kampung atau tap 'BUKA LOKET' kapan saja!"
		objectiveFrame.BackgroundColor3 = Theme.Colors.DangerSoft
		objectiveLabel.TextColor3 = Theme.Colors.Danger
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

local function formatMMSS(seconds: number): string
	local clamped = math.max(0, math.floor(seconds))
	local mins = math.floor(clamped / 60)
	local secs = clamped % 60
	return string.format("%02d:%02d", mins, secs)
end

local function resolveEventTheme(eventId: string): (Color3, Color3, Color3, string)
	local lower = string.lower(eventId)
	if lower == "mati_lampu_massal" then
		return Theme.Colors.DangerSoft, Theme.Colors.Danger, Theme.Colors.Danger, "⚡ "
	elseif lower == "awal_bulan" then
		return Theme.Colors.PrimarySoft, Theme.Colors.Primary, Theme.Colors.PrimaryDark, "★ "
	elseif lower == "tanggal_tua" then
		return Theme.Colors.WarnSoft, Theme.Colors.Warn, Theme.Colors.GoldText, "● "
	elseif lower == "jumat_berkah" then
		return Theme.Colors.GoldSoft, Theme.Colors.Gold, Theme.Colors.GoldText, "★ "
	end
	return Theme.Colors.GoldSoft, Theme.Colors.Gold, Theme.Colors.GoldText, "★ "
end

local function refreshEventAndBoostStrip(allowCue: boolean?)
	local activeEvent = ClientState.getActiveEvent()
	local boostSec = ClientState.getBoostRemainingSec()

	if seasonalEventPill and seasonalEventLabel then
		if activeEvent then
			local bgCol, strokeCol, txtCol, icon = resolveEventTheme(activeEvent.id)
			seasonalEventPill.BackgroundColor3 = bgCol
			if seasonalEventStroke then
				seasonalEventStroke.Color = strokeCol
			end
			seasonalEventLabel.TextColor3 = txtCol
			if activeEvent.remainingSec > 0 then
				seasonalEventLabel.Text = string.format(
					"%sEvent: %s (%s)",
					icon,
					activeEvent.displayName,
					formatMMSS(activeEvent.remainingSec)
				)
			else
				seasonalEventLabel.Text = string.format("%sEvent: %s", icon, activeEvent.displayName)
			end
			seasonalEventPill.Visible = true
			if allowCue and lastAnnouncedEventId ~= activeEvent.id then
				lastAnnouncedEventId = activeEvent.id
				AudioController.play("seasonal_event")
			end
		else
			seasonalEventPill.Visible = false
			lastAnnouncedEventId = nil
		end
	end

	if boostPill and boostLabel then
		if boostSec > 0 then
			boostLabel.Text = string.format("⚡ 2x Komisi Boost (%s)", formatMMSS(boostSec))
			boostPill.Visible = true
			if allowCue and not wasBoostActive then
				wasBoostActive = true
				AudioController.play("boost_start")
			end
		else
			boostPill.Visible = false
			wasBoostActive = false
		end
	end

	layoutTopCenterStack()
end

local function refreshTopBarM2(state: ClientState.SyncedState)
	-- 1. Pill Jam Kampung (hindari karakter bulan/senja yang rawan tofu box di beberapa font OS)
	if clockLabel and clockPill then
		local rawTime = state.dayTimeLabel or "08:00 • Pagi"
		local lower = string.lower(rawTime)
		local icon = "☀ "
		if string.find(lower, "malam", 1, true) then
			icon = "★ "
			clockPill.BackgroundColor3 = Color3.fromRGB(36, 46, 62)
			clockLabel.TextColor3 = Color3.fromRGB(246, 236, 198)
		elseif string.find(lower, "sore", 1, true) or string.find(lower, "senja", 1, true) then
			icon = "☀ "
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

	-- 3. Badge Status BUKA / TUTUP & Tombol Grid Toggle Loket
	local resting = state.restMode == true
	if restBadge then
		if resting then
			restBadge.BackgroundColor3 = Theme.Colors.Danger
			restBadge.Text = "■ TUTUP"
			restBadge.TextColor3 = Theme.Colors.TextInverse
		else
			restBadge.BackgroundColor3 = Theme.Colors.Primary
			restBadge.Text = "● BUKA"
			restBadge.TextColor3 = Theme.Colors.TextInverse
		end
	end
	if toggleLoketBtn then
		if resting then
			toggleLoketBtn.BackgroundColor3 = Theme.Colors.Primary
			toggleLoketBtn.TextColor3 = Theme.Colors.TextInverse
			toggleLoketBtn.Text = "BUKA\nLOKET"
			if toggleLoketStroke then
				toggleLoketStroke.Color = Theme.Colors.PrimaryDark
			end
		else
			toggleLoketBtn.BackgroundColor3 = Theme.Colors.WarnSoft
			toggleLoketBtn.TextColor3 = Theme.Colors.Danger
			toggleLoketBtn.Text = "TUTUP\nLOKET"
			if toggleLoketStroke then
				toggleLoketStroke.Color = Theme.Colors.Danger
			end
		end
	end

	-- 4. Sub-row Event Musiman & 2x Komisi Boost + Banner Gangguan Aktif
	refreshEventAndBoostStrip(true)
	refreshDisruptionBanner()
end

local function formatOfflineDuration(seconds: number): string
	local sec = math.max(60, math.floor(seconds))
	local hours = math.floor(sec / 3600)
	local mins = math.floor((sec % 3600) / 60)
	if hours > 0 and mins > 0 then
		return string.format("%d jam %d mnt", hours, mins)
	elseif hours > 0 then
		return string.format("%d jam", hours)
	end
	return string.format("%d menit", math.max(1, mins))
end

local function getShortRebirthBadge(rebirthCount: number, rebirthTitle: string): string
	if rebirthCount <= 0 then
		return "Lv.0 Pemula"
	end
	local shortWord = string.gsub(rebirthTitle, "^Juragan%s+", "")
	return string.format("Lv.%d %s", rebirthCount, shortWord)
end

function HUDController.showOfflineEarningsBanner(amount: number, offlineSeconds: number)
	if not offlineBanner or not offlineSubLabel or amount <= 0 then
		return
	end
	offlineDismissToken += 1
	local myToken = offlineDismissToken

	local durText = formatOfflineDuration(offlineSeconds)
	offlineSubLabel.Text = string.format(
		"Kasirmu setor +%s selama kamu offline (%s)!",
		FormatUtil.formatRupiah(amount),
		durText
	)
	shouldShowOfflineBanner = true
	layoutTopCenterStack()
	AudioController.play("sfx_coin_reward")

	task.delay(9.5, function()
		if offlineDismissToken == myToken and offlineBanner then
			shouldShowOfflineBanner = false
			layoutTopCenterStack()
		end
	end)
end

local function refreshHUD(state: ClientState.SyncedState)
	if cashLabel then
		cashLabel.Text = FormatUtil.formatRupiah(state.cash)
	end
	if repLabel then
		local rCount = ClientState.getRebirthCount()
		local rMult = ClientState.getRebirthMultiplier()
		if rCount > 0 then
			repLabel.Text = string.format("★ Rep %d • ×%.2f", state.reputation, rMult)
		else
			repLabel.Text = "★ Reputasi " .. tostring(state.reputation)
		end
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
	if questClaimableDot then
		questClaimableDot.Visible = ClientState.hasAnyClaimableQuestOrDaily()
	end
	if rebirthBtn and rebirthReadyDot then
		local rCount = ClientState.getRebirthCount()
		local rTitle = ClientState.getRebirthTitle()
		local ready = ClientState.canAffordRebirth()
		rebirthBtn.Text = "REBIRTH\n" .. getShortRebirthBadge(rCount, rTitle)
		rebirthReadyDot.Visible = ready
		if ready then
			rebirthBtn.BackgroundColor3 = Theme.Colors.GoldSoft
			rebirthBtn.TextColor3 = Theme.Colors.GoldText
		else
			rebirthBtn.BackgroundColor3 = Theme.Colors.SurfaceWhite
			rebirthBtn.TextColor3 = Theme.Colors.TextMain
		end
	end

	-- Tampilkan Offline Earnings Welcome Banner non-intrusif sekali per payload login
	local offInfo = ClientState.getOfflineEarningsInfo()
	if offInfo and offInfo.amount > 0 then
		local dedupKey = tostring(offInfo.amount) .. "_" .. tostring(offInfo.offlineSeconds)
		if lastOfflineBannerKey ~= dedupKey then
			lastOfflineBannerKey = dedupKey
			HUDController.showOfflineEarningsBanner(offInfo.amount, offInfo.offlineSeconds)
		end
	end

	-- Badge Ambil Komisi Pegawai bila employeeTrayCash > 0 & LeftDock terlihat
	if collectTrayBtn then
		local trayCash = ClientState.getEmployeeTrayCash()
		local dockVisible = if leftDock then leftDock.Visible else true
		collectTrayBtn.Visible = dockVisible and (trayCash > 0)
		if trayCash > 0 then
			collectTrayBtn.Text = "KOMISI PEGAWAI +" .. FormatUtil.formatShortRupiah(trayCash)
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
	hudRootRef = root
	Theme.attachResponsiveScale(root)

	-- =========================================================================
	-- 1. Top-Left Card: Identitas Loket, Saldo Komisi & Reputasi (264x98)
	-- =========================================================================
	local statsCard = Instance.new("Frame")
	statsCard.Name = "StatsCard"
	statsCard.Size = UDim2.fromOffset(264, 98)
	statsCard.Position = UDim2.new(0.014, 0, 0, 10)
	statsCard.BackgroundColor3 = Theme.Colors.Surface
	statsCard.BorderSizePixel = 0
	statsCard.Parent = root
	Theme.addCorner(statsCard, 14)
	Theme.addStroke(statsCard, Theme.Colors.Border, 1.5)
	Theme.addPadding(statsCard, 8, 8, 11, 11)

	local badgePill = Instance.new("TextButton")
	badgePill.Name = "PlotBadgePill"
	badgePill.Size = UDim2.new(1, 0, 0, 26)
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
	badgeLbl.TextSize = 12
	badgeLbl.TextTruncate = Enum.TextTruncate.AtEnd
	badgeLbl.TextXAlignment = Enum.TextXAlignment.Left
	badgeLbl.Parent = badgePill
	plotBadgeLabel = badgeLbl

	local topRow = Instance.new("Frame")
	topRow.Size = UDim2.new(1, 0, 0, 16)
	topRow.Position = UDim2.new(0, 0, 0, 28)
	topRow.BackgroundTransparency = 1
	topRow.Parent = statsCard

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(0.56, 0, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "SALDO KOMISI"
	titleLbl.TextColor3 = Theme.Colors.TextMuted
	titleLbl.Font = Theme.Fonts.Heading
	titleLbl.TextSize = 11
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = topRow

	local numTag = Instance.new("TextLabel")
	numTag.Name = "PlotNumberTag"
	numTag.Size = UDim2.new(0.44, 0, 1, 0)
	numTag.Position = UDim2.new(0.56, 0, 0, 0)
	numTag.BackgroundTransparency = 1
	numTag.Text = "LOKET #1"
	numTag.TextColor3 = Theme.Colors.TextMuted
	numTag.Font = Theme.Fonts.Heading
	numTag.TextSize = 13
	numTag.TextXAlignment = Enum.TextXAlignment.Right
	numTag.Parent = topRow
	plotNumberTag = numTag

	local cashLbl = Instance.new("TextLabel")
	cashLbl.Name = "CashValue"
	cashLbl.Size = UDim2.new(1, 0, 0, 24)
	cashLbl.Position = UDim2.new(0, 0, 0, 42)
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
	repLbl.Position = UDim2.new(0, 0, 0, 66)
	repLbl.BackgroundTransparency = 1
	repLbl.Text = "★ Reputasi 0"
	repLbl.TextColor3 = Theme.Colors.GoldText
	repLbl.Font = Theme.Fonts.SemiBold
	repLbl.TextSize = 12
	repLbl.TextXAlignment = Enum.TextXAlignment.Left
	repLbl.Parent = statsCard
	repLabel = repLbl

	-- =========================================================================
	-- 2. Top-Center Stack (576px: Clock 156 + Surge 340 + Rest 70 + gaps 10,
	--    ditambah sub-row Event Musiman & 2x Komisi Boost menyatu tanpa overlap)
	-- =========================================================================

	-- Baris 2A: Container TopInfoStrip (tinggi dinamis 30px -> 61px saat event/boost aktif)
	local infoStrip = Instance.new("Frame")
	infoStrip.Name = "TopInfoStrip"
	infoStrip.Size = UDim2.fromOffset(TOP_STRIP_BASE_WIDTH, 30)
	infoStrip.Position = UDim2.new(0.5, 0, 0, 10)
	infoStrip.AnchorPoint = Vector2.new(0.5, 0)
	infoStrip.BackgroundTransparency = 1
	infoStrip.Parent = root
	topInfoStripRef = infoStrip

	local topInfoRow = Instance.new("Frame")
	topInfoRow.Name = "TopInfoRow"
	topInfoRow.Size = UDim2.new(1, 0, 0, 30)
	topInfoRow.BackgroundTransparency = 1
	topInfoRow.Parent = infoStrip

	local infoLayout = Instance.new("UIListLayout")
	infoLayout.FillDirection = Enum.FillDirection.Horizontal
	infoLayout.Padding = UDim.new(0, ROW_GAP_PX)
	infoLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	infoLayout.SortOrder = Enum.SortOrder.LayoutOrder
	infoLayout.Parent = topInfoRow

	local cPill = Instance.new("Frame")
	cPill.Name = "ClockPill"
	cPill.Size = UDim2.fromOffset(CLOCK_PILL_WIDTH, 30)
	cPill.BackgroundColor3 = Theme.Colors.Surface
	cPill.BorderSizePixel = 0
	cPill.LayoutOrder = 1
	cPill.Parent = topInfoRow
	Theme.addCorner(cPill, 9)
	Theme.addStroke(cPill, Theme.Colors.Border, 1.3)
	Theme.addPadding(cPill, 0, 0, 7, 7)
	clockPill = cPill

	local cLbl = Instance.new("TextLabel")
	cLbl.Name = "ClockLabel"
	cLbl.Size = UDim2.fromScale(1, 1)
	cLbl.BackgroundTransparency = 1
	cLbl.AutoLocalize = false
	cLbl.RichText = false
	cLbl.Text = "☀ Senin • 09:24 (Pagi)"
	cLbl.TextColor3 = Theme.Colors.TextMain
	cLbl.Font = Theme.Fonts.Heading
	cLbl.TextSize = 12
	cLbl.TextTruncate = Enum.TextTruncate.AtEnd
	cLbl.Parent = cPill
	clockLabel = cLbl

	local sPill = Instance.new("Frame")
	sPill.Name = "SurgeTickerPill"
	sPill.Size = UDim2.fromOffset(TOP_STRIP_BASE_WIDTH - CLOCK_PILL_WIDTH - REST_BADGE_WIDTH - ROW_GAP_PX * 2, 30)
	sPill.BackgroundColor3 = Theme.Colors.SurfaceWhite
	sPill.BorderSizePixel = 0
	sPill.LayoutOrder = 2
	sPill.Parent = topInfoRow
	Theme.addCorner(sPill, 9)
	Theme.addStroke(sPill, Theme.Colors.Border, 1.3)
	Theme.addPadding(sPill, 0, 0, 8, 8)
	surgePill = sPill

	local sLbl = Instance.new("TextLabel")
	sLbl.Name = "SurgeTickerText"
	sLbl.Size = UDim2.fromScale(1, 1)
	sLbl.BackgroundTransparency = 1
	sLbl.AutoLocalize = false
	sLbl.RichText = false
	sLbl.Text = "Info Warga: Suasana kampung ramai lancar"
	sLbl.TextColor3 = Theme.Colors.PrimaryDark
	sLbl.Font = Theme.Fonts.SemiBold
	sLbl.TextSize = 12
	sLbl.TextTruncate = Enum.TextTruncate.AtEnd
	sLbl.TextXAlignment = Enum.TextXAlignment.Left
	sLbl.Parent = sPill
	surgeLabel = sLbl

	local rBadge = Instance.new("TextButton")
	rBadge.Name = "RestModeBadge"
	rBadge.Size = UDim2.fromOffset(REST_BADGE_WIDTH, 30)
	rBadge.BackgroundColor3 = Theme.Colors.Primary
	rBadge.AutoButtonColor = true
	rBadge.AutoLocalize = false
	rBadge.RichText = false
	rBadge.Text = "● BUKA"
	rBadge.TextColor3 = Theme.Colors.TextInverse
	rBadge.Font = Theme.Fonts.Heading
	rBadge.TextSize = 12
	rBadge.TextTruncate = Enum.TextTruncate.AtEnd
	rBadge.BorderSizePixel = 0
	rBadge.LayoutOrder = 3
	rBadge.Parent = topInfoRow
	Theme.addCorner(rBadge, 9)
	Theme.addPadding(rBadge, 0, 0, 6, 6)
	rBadge.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		if onToggleLoketOpenRequested then
			onToggleLoketOpenRequested()
		end
	end)
	restBadge = rBadge

	-- Sub-baris 2A-2 (Kondisional di dalam TopInfoStrip): Event Musiman + Countdown 2x Komisi Boost (MM:SS)
	local subRow = Instance.new("Frame")
	subRow.Name = "EventBoostRow"
	subRow.Size = UDim2.new(1, 0, 0, 26)
	subRow.Position = UDim2.fromOffset(0, 35)
	subRow.BackgroundTransparency = 1
	subRow.Visible = false
	subRow.Parent = infoStrip
	eventBoostRow = subRow

	local subLayout = Instance.new("UIListLayout")
	subLayout.FillDirection = Enum.FillDirection.Horizontal
	subLayout.Padding = UDim.new(0, 6)
	subLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	subLayout.SortOrder = Enum.SortOrder.LayoutOrder
	subLayout.Parent = subRow

	local evPill = Instance.new("Frame")
	evPill.Name = "SeasonalEventPill"
	evPill.Size = UDim2.fromOffset(354, 26)
	evPill.BackgroundColor3 = Theme.Colors.GoldSoft
	evPill.BorderSizePixel = 0
	evPill.LayoutOrder = 1
	evPill.Visible = false
	evPill.Parent = subRow
	Theme.addCorner(evPill, 8)
	seasonalEventStroke = Theme.addStroke(evPill, Theme.Colors.Gold, 1.4)
	Theme.addPadding(evPill, 0, 0, 10, 10)
	seasonalEventPill = evPill

	local evLbl = Instance.new("TextLabel")
	evLbl.Name = "SeasonalEventText"
	evLbl.Size = UDim2.fromScale(1, 1)
	evLbl.BackgroundTransparency = 1
	evLbl.AutoLocalize = false
	evLbl.RichText = false
	evLbl.Text = "★ Event: Awal Bulan"
	evLbl.TextColor3 = Theme.Colors.GoldText
	evLbl.Font = Theme.Fonts.Heading
	evLbl.TextSize = 11
	evLbl.TextTruncate = Enum.TextTruncate.AtEnd
	evLbl.Parent = evPill
	seasonalEventLabel = evLbl

	local bPill = Instance.new("Frame")
	bPill.Name = "BoostCountdownPill"
	bPill.Size = UDim2.fromOffset(216, 26)
	bPill.BackgroundColor3 = Theme.Colors.Gold
	bPill.BorderSizePixel = 0
	bPill.LayoutOrder = 2
	bPill.Visible = false
	bPill.Parent = subRow
	Theme.addCorner(bPill, 8)
	Theme.addStroke(bPill, Theme.Colors.PrimaryDark, 1.3)
	Theme.addPadding(bPill, 0, 0, 9, 9)
	boostPill = bPill

	local bLbl = Instance.new("TextLabel")
	bLbl.Name = "BoostCountdownText"
	bLbl.Size = UDim2.fromScale(1, 1)
	bLbl.BackgroundTransparency = 1
	bLbl.AutoLocalize = false
	bLbl.RichText = false
	bLbl.Text = "⚡ 2x Komisi Boost (30:00)"
	bLbl.TextColor3 = Theme.Colors.TextMain
	bLbl.Font = Theme.Fonts.Heading
	bLbl.TextSize = 11
	bLbl.TextTruncate = Enum.TextTruncate.AtEnd
	bLbl.Parent = bPill
	boostLabel = bLbl

	-- Baris 2B: Objective Guide Pill (Y dinamis tepat di bawah TopInfoStrip, selaras lebar 576px)
	local objFrame = Instance.new("Frame")
	objFrame.Name = "ObjectivePill"
	objFrame.Size = UDim2.fromOffset(TOP_STRIP_BASE_WIDTH, 38)
	objFrame.Position = UDim2.new(0.5, 0, 0, 46)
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
	dBanner.Size = UDim2.fromOffset(TOP_STRIP_BASE_WIDTH, 40)
	dBanner.Position = UDim2.new(0.5, 0, 0, 90)
	dBanner.AnchorPoint = Vector2.new(0.5, 0)
	dBanner.BackgroundColor3 = Theme.Colors.DangerSoft
	dBanner.BorderSizePixel = 0
	dBanner.Visible = false
	dBanner.Parent = root
	Theme.addCorner(dBanner, 11)
	Theme.addStroke(dBanner, Theme.Colors.Danger, 1.8)
	Theme.addPadding(dBanner, 2, 2, 12, 6)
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
		Size = UDim2.fromOffset(148, 36),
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
	-- 3. Top-Right Audio Controls (SFX & Musik, masing-masing 96x44 ramah sentuh)
	-- =========================================================================
	local topRight = Instance.new("Frame")
	topRight.Name = "TopRightAudio"
	topRight.Size = UDim2.fromOffset(198, 44)
	topRight.Position = UDim2.new(0.986, 0, 0, 10)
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
		Size = UDim2.fromOffset(96, 44),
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
		Size = UDim2.fromOffset(96, 44),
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

	-- Safeguard posisi & lebar TopInfoStrip / ObjectivePill + ToastStack saat viewport berubah (568x320 s.d. 1080p)
	local camViewportConn: RBXScriptConnection? = nil
	local function bindHudCamera(cam: Camera?)
		if camViewportConn then
			camViewportConn:Disconnect()
			camViewportConn = nil
		end
		if cam then
			camViewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(layoutTopCenterStack)
		end
	end
	bindHudCamera(Workspace.CurrentCamera)
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindHudCamera(Workspace.CurrentCamera)
		layoutTopCenterStack()
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutTopCenterStack)
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutTopCenterStack)
	local rootScaleInst = root:FindFirstChild("ResponsiveScale")
	if rootScaleInst and rootScaleInst:IsA("UIScale") then
		rootScaleInst:GetPropertyChangedSignal("Scale"):Connect(layoutTopCenterStack)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateTouchControlsForDrawer)
	layoutTopCenterStack()

	-- =========================================================================
	-- 4. Left Dock: Grid 2 kolom kompak (264x138, Y = 112..250 aman di atas thumbstick HP!)
	-- =========================================================================
	local dock = Instance.new("Frame")
	dock.Name = "LeftDock"
	dock.Size = UDim2.fromOffset(264, 138)
	dock.Position = UDim2.new(0.014, 0, 0, 112)
	dock.AnchorPoint = Vector2.new(0, 0)
	dock.BackgroundTransparency = 1
	dock.Parent = root
	leftDock = dock

	local dockLayout = Instance.new("UIGridLayout")
	dockLayout.CellSize = UDim2.fromOffset(129, 42)
	dockLayout.CellPadding = UDim2.fromOffset(6, 6)
	dockLayout.FillDirection = Enum.FillDirection.Horizontal
	dockLayout.FillDirectionMaxCells = 2
	dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dockLayout.Parent = dock

	local serveButton = Theme.createButton({
		Name = "QuickServeBtn",
		Text = "LOKET 1\n(Tunggu)",
		Size = UDim2.fromOffset(129, 42),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.TextMuted,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 11,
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

	local toggleLoketButton = Theme.createButton({
		Name = "ToggleLoketOpenBtn",
		Text = "TUTUP\nLOKET",
		Size = UDim2.fromOffset(129, 42),
		BgColor = Theme.Colors.WarnSoft,
		TextColor = Theme.Colors.Danger,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 11,
		LayoutOrder = 2,
		Parent = dock,
	})
	toggleLoketButton.AutoLocalize = false
	toggleLoketButton.RichText = false
	toggleLoketStroke = Theme.addStroke(toggleLoketButton, Theme.Colors.Danger, 1.5)
	toggleLoketButton.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		if onToggleLoketOpenRequested then
			onToggleLoketOpenRequested()
		end
	end)
	toggleLoketBtn = toggleLoketButton

	-- Tetap gunakan nama "UpgradeMenuBtn" agar tombol "Toko & Upgrade" kompatibel penuh dengan QA
	local shopButton = Theme.createButton({
		Name = "UpgradeMenuBtn",
		Text = "TOKO &\nUPGRADE",
		Size = UDim2.fromOffset(129, 42),
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 11,
		LayoutOrder = 3,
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
	dot.Size = UDim2.fromOffset(15, 15)
	dot.Position = UDim2.new(1, -4, 0, -4)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = Theme.Colors.Primary
	dot.Visible = false
	dot.Parent = shopButton
	Theme.addCorner(dot, 8)
	Theme.addStroke(dot, Theme.Colors.SurfaceWhite, 2)
	upgradeDot = dot

	-- Tombol M3: MISI & WARGA (dengan QuestClaimableDot hijau/emas)
	local misiButton = Theme.createButton({
		Name = "MisiWargaBtn",
		Text = "MISI &\nWARGA",
		Size = UDim2.fromOffset(129, 42),
		BgColor = Theme.Colors.PrimarySoft,
		TextColor = Theme.Colors.PrimaryDark,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 11,
		LayoutOrder = 4,
		Parent = dock,
	})
	misiButton.AutoLocalize = false
	misiButton.RichText = false
	Theme.addStroke(misiButton, Theme.Colors.Primary, 1.5)
	misiButton.MouseButton1Click:Connect(function()
		if isTransactionDrawerOpen or isNameModalOpen then
			return
		end
		AudioController.play("sfx_ui_click")
		if onQuestRequested then
			onQuestRequested()
		end
	end)
	questBtn = misiButton

	local qDot = Instance.new("Frame")
	qDot.Name = "QuestClaimableDot"
	qDot.Size = UDim2.fromOffset(15, 15)
	qDot.Position = UDim2.new(1, -4, 0, -4)
	qDot.AnchorPoint = Vector2.new(0.5, 0.5)
	qDot.BackgroundColor3 = Theme.Colors.Gold
	qDot.Visible = false
	qDot.Parent = misiButton
	Theme.addCorner(qDot, 8)
	Theme.addStroke(qDot, Theme.Colors.SurfaceWhite, 2)
	questClaimableDot = qDot

	-- Tombol M3: REBIRTH (dengan badge gelar singkat & titik nyala bila saldo >= nextRebirthCost)
	local rebirthButton = Theme.createButton({
		Name = "RebirthMenuBtn",
		Text = "REBIRTH\nLv.0 Pemula",
		Size = UDim2.fromOffset(129, 42),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 11,
		LayoutOrder = 5,
		Parent = dock,
	})
	rebirthButton.AutoLocalize = false
	rebirthButton.RichText = false
	Theme.addStroke(rebirthButton, Theme.Colors.Gold, 1.6)
	rebirthButton.MouseButton1Click:Connect(function()
		if isTransactionDrawerOpen or isNameModalOpen then
			return
		end
		AudioController.play("sfx_ui_click")
		if onRebirthRequested then
			onRebirthRequested()
		end
	end)
	rebirthBtn = rebirthButton

	local rDot = Instance.new("Frame")
	rDot.Name = "RebirthReadyDot"
	rDot.Size = UDim2.fromOffset(15, 15)
	rDot.Position = UDim2.new(1, -4, 0, -4)
	rDot.AnchorPoint = Vector2.new(0.5, 0.5)
	rDot.BackgroundColor3 = Theme.Colors.Primary
	rDot.Visible = false
	rDot.Parent = rebirthButton
	Theme.addCorner(rDot, 8)
	Theme.addStroke(rDot, Theme.Colors.Gold, 2)
	rebirthReadyDot = rDot

	local renameDockBtn = Theme.createButton({
		Name = "RenameLoketBtn",
		Text = "NAMA\nLOKET",
		Size = UDim2.fromOffset(129, 42),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.PrimaryDark,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 11,
		LayoutOrder = 6,
		Parent = dock,
	})
	Theme.addStroke(renameDockBtn, Theme.Colors.Primary, 1.4)
	renameDockBtn.MouseButton1Click:Connect(triggerRenameModal)

	-- Badge Ambil Komisi Pegawai di luar UIGridLayout, tepat di bawah LeftDock (Y=256)
	local trayBtn = Theme.createButton({
		Name = "CollectTrayBtn",
		Text = "KOMISI PEGAWAI +Rp0",
		Size = UDim2.fromOffset(264, 40),
		Position = UDim2.new(0.014, 0, 0, 256),
		AnchorPoint = Vector2.new(0, 0),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 11,
		Parent = root,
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
	-- 4B. Offline Earnings Welcome Banner (non-intrusif, muncul saat offlineEarningsInfo.amount > 0)
	-- =========================================================================
	local offBanner = Instance.new("Frame")
	offBanner.Name = "OfflineEarningsBanner"
	offBanner.Size = UDim2.fromOffset(468, 66)
	offBanner.Position = UDim2.new(0.5, 0, 0, 96)
	offBanner.AnchorPoint = Vector2.new(0.5, 0)
	offBanner.BackgroundColor3 = Theme.Colors.GoldSoft
	offBanner.BorderSizePixel = 0
	offBanner.Visible = false
	offBanner.ZIndex = 18
	offBanner.Parent = root
	Theme.addCorner(offBanner, 12)
	Theme.addStroke(offBanner, Theme.Colors.Gold, 2)
	offlineBanner = offBanner

	local offStripe = Instance.new("Frame")
	offStripe.Size = UDim2.new(0, 7, 1, -14)
	offStripe.Position = UDim2.new(0, 7, 0, 7)
	offStripe.BackgroundColor3 = Theme.Colors.Primary
	offStripe.BorderSizePixel = 0
	offStripe.Parent = offBanner
	Theme.addCorner(offStripe, 4)

	local offTitle = Instance.new("TextLabel")
	offTitle.Size = UDim2.new(1, -94, 0, 20)
	offTitle.Position = UDim2.new(0, 22, 0, 10)
	offTitle.BackgroundTransparency = 1
	offTitle.AutoLocalize = false
	offTitle.RichText = false
	offTitle.Text = "★ SELAMAT DATANG KEMBALI, JURAGAN!"
	offTitle.TextColor3 = Theme.Colors.PrimaryDark
	offTitle.Font = Theme.Fonts.Heading
	offTitle.TextSize = 13
	offTitle.TextTruncate = Enum.TextTruncate.AtEnd
	offTitle.TextXAlignment = Enum.TextXAlignment.Left
	offTitle.Parent = offBanner

	local offSub = Instance.new("TextLabel")
	offSub.Name = "OfflineSubText"
	offSub.Size = UDim2.new(1, -94, 0, 24)
	offSub.Position = UDim2.new(0, 22, 0, 32)
	offSub.BackgroundTransparency = 1
	offSub.AutoLocalize = false
	offSub.RichText = false
	offSub.Text = "Kasirmu setor komisi selama kamu offline!"
	offSub.TextColor3 = Theme.Colors.GoldText
	offSub.Font = Theme.Fonts.SemiBold
	offSub.TextSize = 12
	offSub.TextWrapped = true
	offSub.TextXAlignment = Enum.TextXAlignment.Left
	offSub.Parent = offBanner
	offlineSubLabel = offSub

	local offDismissBtn = Theme.createButton({
		Name = "DismissOfflineBannerBtn",
		Text = "SIP!",
		Size = UDim2.fromOffset(60, 42),
		Position = UDim2.new(1, -10, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.Primary,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 13,
		Radius = 9,
		Parent = offBanner,
	})
	offDismissBtn.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		offlineDismissToken += 1
		shouldShowOfflineBanner = false
		layoutTopCenterStack()
	end)

	-- =========================================================================
	-- 5. Toast Stack (di bawah Objective Pill / Disruption Banner, geser ke kanan-atas saat modal tengah aktif)
	-- =========================================================================
	local toasts = Instance.new("Frame")
	toasts.Name = "ToastStack"
	toasts.Size = UDim2.fromOffset(486, 86)
	toasts.Position = UDim2.new(0.5, 0, 0, 96)
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.BackgroundTransparency = 1
	toasts.ZIndex = 35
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
	layoutTopCenterStack()

	-- Timer 1 detik ringan untuk countdown live 2x Komisi Boost (MM:SS) & Event Musiman (MM:SS)
	task.spawn(function()
		while gui.Parent do
			if (seasonalEventPill and seasonalEventPill.Visible) or (boostPill and boostPill.Visible) or ClientState.getBoostRemainingSec() > 0 or ClientState.getActiveEvent() ~= nil then
				refreshEventAndBoostStrip(false)
			end
			task.wait(1)
		end
	end)

	return gui
end

return HUDController
