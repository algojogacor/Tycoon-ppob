--!strict
-- HUDController.luau
-- HUD DOM-style mobile-first sesuai roblox-loket-art & roblox-ui:
-- Saldo Rupiah, reputasi, panduan objektif <10 detik, audio mute, toast, tombol cepat Layani,
-- dan Upgrade Drawer bawah (maks <=36% tinggi layar, tanpa modal fullscreen bertumpuk!).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local ClientState = require(script.Parent.Parent.ClientState)
local AudioController = require(script.Parent.Parent.AudioController)
local Theme = require(script.Parent.Theme)

local HUDController = {}

local screenGui: ScreenGui? = nil
local cashLabel: TextLabel? = nil
local repLabel: TextLabel? = nil
local plotBadgeLabel: TextLabel? = nil
local plotBadgePill: TextButton? = nil
local plotNumberTag: TextLabel? = nil
local objectiveLabel: TextLabel? = nil
local objectiveFrame: Frame? = nil
local audioBtn: TextButton? = nil
local serveBtn: TextButton? = nil
local upgradeDot: Frame? = nil
local toastContainer: Frame? = nil
local upgradeDrawer: Frame? = nil
local upgradeListContainer: Frame? = nil
local leftDock: Frame? = nil

local onServeRequested: (() -> ())? = nil
local onRenameRequested: (() -> ())? = nil
local isTransactionDrawerOpen = false
local isUpgradeDrawerOpen = false
local isNameModalOpen = false
local isAtCashierZone = false

local M1_UPGRADE_ORDER = { "sign_level", "pc_level", "plot_expand" }

function HUDController.onServeButtonClicked(cb: () -> ())
	onServeRequested = cb
end

function HUDController.onRenameButtonClicked(cb: () -> ())
	onRenameRequested = cb
end

local function updateTouchControlsForDrawer()
	local anyOpen = isTransactionDrawerOpen or isUpgradeDrawerOpen or isNameModalOpen
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		pcall(function()
			GuiService.TouchControlsEnabled = not anyOpen
		end)
	end
end

local function refreshLeftDockVisibility()
	if leftDock then
		leftDock.Visible = not (isTransactionDrawerOpen or isUpgradeDrawerOpen or isNameModalOpen)
	end
end

function HUDController.isTransactionModalOpen(): boolean
	return isTransactionDrawerOpen
end

function HUDController.isAnyModalOpen(): boolean
	return isTransactionDrawerOpen or isUpgradeDrawerOpen or isNameModalOpen
end

function HUDController.setTransactionModalOpen(isOpen: boolean)
	isTransactionDrawerOpen = isOpen
	if isOpen and upgradeDrawer then
		isUpgradeDrawerOpen = false
		upgradeDrawer.Visible = false
	end
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setNameModalOpen(isOpen: boolean)
	isNameModalOpen = isOpen
	if isOpen and upgradeDrawer then
		isUpgradeDrawerOpen = false
		upgradeDrawer.Visible = false
	end
	refreshLeftDockVisibility()
	updateTouchControlsForDrawer()
end

local function triggerRenameModal()
	if isTransactionDrawerOpen then
		return
	end
	AudioController.play("sfx_ui_click")
	if isUpgradeDrawerOpen and upgradeDrawer then
		isUpgradeDrawerOpen = false
		upgradeDrawer.Visible = false
		refreshLeftDockVisibility()
		updateTouchControlsForDrawer()
	end
	if onRenameRequested then
		onRenameRequested()
	end
end

local function canAffordAnyM1Upgrade(state: ClientState.SyncedState): boolean
	for _, id in ipairs(M1_UPGRADE_ORDER) do
		local enabledMap = state.m1EnabledUpgrades
		if enabledMap and enabledMap[id] == false then
			continue
		end
		local def = (UpgradesConfig :: any)[id]
		if def then
			local curLv = state.upgrades[id] or def.minLevel
			if curLv < def.maxLevel then
				local nextTier = def.tiers[curLv + 1]
				if nextTier and state.cash >= nextTier.cost then
					return true
				end
			end
		end
	end
	return false
end

local function refreshUpgradeDrawer(state: ClientState.SyncedState)
	if not upgradeListContainer then
		return
	end
	for _, child in ipairs(upgradeListContainer:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	for idx, upgradeId in ipairs(M1_UPGRADE_ORDER) do
		local def = (UpgradesConfig :: any)[upgradeId]
		if not def then
			continue
		end

		local curLv = state.upgrades[upgradeId] or def.minLevel
		local curTier = def.tiers[curLv]
		local nextTier = if curLv < def.maxLevel then def.tiers[curLv + 1] else nil
		local isMax = nextTier == nil
		local affordable = (not isMax) and state.cash >= nextTier.cost

		local card = Instance.new("Frame")
		card.Name = "UpgradeRow_" .. upgradeId
		card.Size = UDim2.new(0.324, 0, 1, 0)
		card.BackgroundColor3 = Theme.Colors.SurfaceWhite
		card.LayoutOrder = idx
		card.Parent = upgradeListContainer
		Theme.addCorner(card, 12)
		Theme.addStroke(card, if affordable then Theme.Colors.Primary else Theme.Colors.Border, if affordable then 2 else 1.5)
		Theme.addPadding(card, 10, 10, 12, 12)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, 0, 0, 22)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Text = string.format("%s (Lv.%d/%d)", def.displayName, curLv, def.maxLevel)
		titleLbl.TextColor3 = Theme.Colors.TextMain
		titleLbl.Font = Theme.Fonts.Heading
		titleLbl.TextSize = 15
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.Parent = card

		local curDesc = Instance.new("TextLabel")
		curDesc.Size = UDim2.new(1, 0, 0, 18)
		curDesc.Position = UDim2.new(0, 0, 0, 24)
		curDesc.BackgroundTransparency = 1
		curDesc.Text = "Saat ini: " .. (if curTier then curTier.name else "-")
		curDesc.TextColor3 = Theme.Colors.TextMuted
		curDesc.Font = Theme.Fonts.Body
		curDesc.TextSize = 12
		curDesc.TextTruncate = Enum.TextTruncate.AtEnd
		curDesc.TextXAlignment = Enum.TextXAlignment.Left
		curDesc.Parent = card

		local effectText = ""
		if isMax then
			if upgradeId == "plot_expand" then
				effectText = "Kavling 68×56 sudah penuh (Sayap Meja Pegawai #2 & #3 aktif, +45% komisi)!"
			else
				effectText = "Sudah mencapai level maksimal!"
			end
		elseif upgradeId == "sign_level" then
			local pct = math.floor(((nextTier.spawnMult or 1) - 1) * 100 + 0.5)
			effectText = string.format("Berikutnya: %s (+%d%% pelanggan datang ke loket)", nextTier.name, pct)
		elseif upgradeId == "pc_level" then
			effectText = string.format("Berikutnya: %s (proses tagihan lebih ngebut %.1f dtk)", nextTier.name, nextTier.processSec or 2.5)
		elseif upgradeId == "plot_expand" then
			if curLv == 0 then
				effectText = "Buka lahan samping kavling 68×56 untuk Sayap Meja Pegawai #2 & #3 (+20% komisi)!"
			else
				local pct = math.floor(((nextTier.commissionMult or 1.45) - 1) * 100 + 0.5)
				effectText = string.format(
					"Buka Sayap Meja Pegawai #3 di kavling 68×56 (%s, +%d%% komisi)!",
					nextTier.name,
					pct
				)
			end
		end

		local nextDesc = Instance.new("TextLabel")
		nextDesc.Size = UDim2.new(1, 0, 0, 68)
		nextDesc.Position = UDim2.new(0, 0, 0, 44)
		nextDesc.BackgroundTransparency = 1
		nextDesc.Text = effectText
		nextDesc.TextColor3 = Theme.Colors.PrimaryDark
		nextDesc.Font = Theme.Fonts.SemiBold
		nextDesc.TextSize = 12
		nextDesc.TextWrapped = true
		nextDesc.TextXAlignment = Enum.TextXAlignment.Left
		nextDesc.TextYAlignment = Enum.TextYAlignment.Top
		nextDesc.Parent = card

		local buyBtn = Theme.createButton({
			Name = "BuyBtn_" .. upgradeId,
			Text = if isMax then "MAKSIMAL" else "BELI — " .. FormatUtil.formatRupiah(nextTier.cost),
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.new(0, 0, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BgColor = if isMax
				then Theme.Colors.SurfaceSubtle
				elseif affordable then Theme.Colors.Primary
				else Theme.Colors.BorderStrong,
			TextColor = if isMax then Theme.Colors.TextMuted else Theme.Colors.TextInverse,
			TextSize = 14,
			Radius = 10,
			Parent = card,
		})
		buyBtn.Active = affordable
		buyBtn.MouseButton1Click:Connect(function()
			if not affordable then
				return
			end
			AudioController.play("sfx_ui_click")
			ClientState.fireServer(RemotesContract.ClientToServer.RequestBuyUpgrade, upgradeId)
		end)
	end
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
	local plots = game:GetService("Workspace"):FindFirstChild("Plots")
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
			or cust.state == "CASH_HANDLING"
			or cust.state == "READY_TO_PRINT"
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

	if state.upgrades.sign_level == 0 and state.cash >= 4000 then
		objectiveLabel.Text = "Saldo cukup! Tap 'UPGRADE LOKET' untuk pasang Spanduk Baru (Rp4.000)!"
		objectiveFrame.BackgroundColor3 = Theme.Colors.GoldSoft
		objectiveLabel.TextColor3 = Theme.Colors.GoldText
	elseif cust and cust.state == "WAITING_INPUT" then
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
	elseif cust and cust.state == "CASH_HANDLING" then
		objectiveLabel.Text = "Susun pecahan kembalian yang pas di drawer kasir bawah."
		objectiveFrame.BackgroundColor3 = Theme.Colors.PrimarySoft
		objectiveLabel.TextColor3 = Theme.Colors.PrimaryDark
	elseif cust and (cust.state == "READY_TO_PRINT" or cust.state == "READY_HANDOVER") then
		objectiveLabel.Text = "Cetak struk Dot Matrix lalu serahkan ke pelanggan!"
		objectiveFrame.BackgroundColor3 = Theme.Colors.PrimarySoft
		objectiveLabel.TextColor3 = Theme.Colors.PrimaryDark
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
	if audioBtn then
		audioBtn.Text = if state.settings.sfxMuted then "Suara: MATI" else "Suara: AKTIF"
		audioBtn.BackgroundColor3 = if state.settings.sfxMuted then Theme.Colors.SurfaceSubtle else Theme.Colors.SurfaceWhite
	end
	if upgradeDot then
		upgradeDot.Visible = canAffordAnyM1Upgrade(state)
	end
	if isUpgradeDrawerOpen then
		refreshUpgradeDrawer(state)
	end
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
	lbl.TextSize = 14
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

	-- Kunci lanskap di HP & matikan hotbar Backpack default agar tombol angka 1-9,0 bebas untuk kasir IDPEL (roblox-ui & roblox-input)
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

	-- 1. Top-Left Card: Identitas Loket, Saldo Komisi & Reputasi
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

	-- Baris 0: Badge Nama Loket + Nama Gang (klik untuk ganti nama kapan saja)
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

	-- 2. Top-Center Objective Guide Pill
	local objFrame = Instance.new("Frame")
	objFrame.Name = "ObjectivePill"
	objFrame.Size = UDim2.fromOffset(490, 42)
	objFrame.Position = UDim2.fromScale(0.5, 0.018)
	objFrame.AnchorPoint = Vector2.new(0.5, 0)
	objFrame.BackgroundColor3 = Theme.Colors.Surface
	objFrame.BorderSizePixel = 0
	objFrame.Parent = root
	Theme.addCorner(objFrame, 12)
	Theme.addStroke(objFrame, Theme.Colors.Border, 1.5)
	Theme.addPadding(objFrame, 4, 4, 14, 14)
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
	objLbl.TextSize = 13
	objLbl.TextWrapped = true
	objLbl.Parent = objFrame
	objectiveLabel = objLbl

	-- 3. Top-Right Audio Toggle
	local muteBtn = Theme.createButton({
		Name = "AudioToggleBtn",
		Text = "Suara: AKTIF",
		Size = UDim2.fromOffset(124, 44),
		Position = UDim2.fromScale(0.986, 0.018),
		AnchorPoint = Vector2.new(1, 0),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.TextMain,
		Font = Theme.Fonts.SemiBold,
		TextSize = 13,
		Radius = 11,
		Parent = root,
	})
	Theme.addStroke(muteBtn, Theme.Colors.Border, 1.5)
	muteBtn.MouseButton1Click:Connect(function()
		local st = ClientState.getState()
		local nextMuted = not st.settings.sfxMuted
		ClientState.fireServer(RemotesContract.ClientToServer.RequestUpdateSettings, "sfxMuted", nextMuted)
	end)
	audioBtn = muteBtn

	-- 4. Left Dock (di tengah-kiri, aman dari joystick kiri-bawah HP)
	local dock = Instance.new("Frame")
	dock.Name = "LeftDock"
	dock.Size = UDim2.fromOffset(122, 166)
	dock.Position = UDim2.fromScale(0.014, 0.40)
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
		Size = UDim2.fromOffset(118, 54),
		BgColor = Theme.Colors.SurfaceWhite,
		TextColor = Theme.Colors.TextMuted,
		Font = Theme.Fonts.Heading,
		TextSize = 13,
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

	local upgButton = Theme.createButton({
		Name = "UpgradeMenuBtn",
		Text = "UPGRADE\nLOKET",
		Size = UDim2.fromOffset(118, 54),
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 13,
		Radius = 12,
		LayoutOrder = 2,
		Parent = dock,
	})
	Theme.addStroke(upgButton, Color3.fromRGB(186, 128, 0), 1.5)

	local dot = Instance.new("Frame")
	dot.Name = "AffordableDot"
	dot.Size = UDim2.fromOffset(16, 16)
	dot.Position = UDim2.new(1, -4, 0, -4)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = Theme.Colors.Primary
	dot.Visible = false
	dot.Parent = upgButton
	Theme.addCorner(dot, 8)
	Theme.addStroke(dot, Theme.Colors.SurfaceWhite, 2)
	upgradeDot = dot

	local renameDockBtn = Theme.createButton({
		Name = "RenameLoketBtn",
		Text = "NAMA LOKET",
		Size = UDim2.fromOffset(118, 42),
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

	-- 5. Toast Stack (top-center tepat di bawah Objective Pill)
	local toasts = Instance.new("Frame")
	toasts.Name = "ToastStack"
	toasts.Size = UDim2.fromOffset(450, 96)
	toasts.Position = UDim2.fromScale(0.5, 0.088)
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.BackgroundTransparency = 1
	toasts.Parent = root
	toastContainer = toasts

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.FillDirection = Enum.FillDirection.Vertical
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.Parent = toasts

	-- 6. Bottom-Docked Upgrade Drawer (<=35% tinggi layar, TANPA modal fullscreen!)
	local drawer = Instance.new("Frame")
	drawer.Name = "UpgradeDrawer"
	drawer.Size = UDim2.fromOffset(920, 248)
	drawer.Position = UDim2.new(0.5, 0, 1, -10)
	drawer.AnchorPoint = Vector2.new(0.5, 1)
	drawer.BackgroundColor3 = Theme.Colors.Surface
	drawer.BorderSizePixel = 0
	drawer.Active = true
	drawer.Visible = false
	drawer.ZIndex = 18
	drawer.Parent = root
	Theme.addCorner(drawer, 14)
	Theme.addStroke(drawer, Theme.Colors.BorderStrong, 2)
	upgradeDrawer = drawer

	local header = Instance.new("Frame")
	header.Name = "DrawerHeader"
	header.Size = UDim2.new(1, 0, 0, 42)
	header.BackgroundColor3 = Theme.Colors.Primary
	header.BorderSizePixel = 0
	header.Parent = drawer
	Theme.addCorner(header, 14)

	local headerFix = Instance.new("Frame")
	headerFix.Size = UDim2.new(1, 0, 0, 12)
	headerFix.Position = UDim2.new(0, 0, 1, -12)
	headerFix.BackgroundColor3 = Theme.Colors.Primary
	headerFix.BorderSizePixel = 0
	headerFix.Parent = header

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(1, -228, 1, 0)
	hTitle.Position = UDim2.new(0, 16, 0, 0)
	hTitle.BackgroundTransparency = 1
	hTitle.Text = "UPGRADE & PERLUASAN LOKET PPOB"
	hTitle.TextColor3 = Theme.Colors.TextInverse
	hTitle.Font = Theme.Fonts.Heading
	hTitle.TextSize = 16
	hTitle.TextTruncate = Enum.TextTruncate.AtEnd
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Parent = header

	local renameFromDrawerBtn = Theme.createButton({
		Name = "RenameFromDrawerBtn",
		Text = "UBAH NAMA LOKET",
		Size = UDim2.fromOffset(152, 32),
		Position = UDim2.new(1, -56, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.Gold,
		TextColor = Theme.Colors.TextInverse,
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		Radius = 8,
		Parent = header,
	})
	renameFromDrawerBtn.MouseButton1Click:Connect(triggerRenameModal)

	local closeUpg = Theme.createButton({
		Name = "CloseUpgradeBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 34),
		Position = UDim2.new(1, -5, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BgColor = Theme.Colors.PrimaryDark,
		TextSize = 16,
		Radius = 8,
		Parent = header,
	})
	closeUpg.MouseButton1Click:Connect(function()
		AudioController.play("sfx_ui_click")
		isUpgradeDrawerOpen = false
		drawer.Visible = false
		refreshLeftDockVisibility()
		updateTouchControlsForDrawer()
	end)

	local listHolder = Instance.new("Frame")
	listHolder.Name = "UpgradeList"
	listHolder.Size = UDim2.new(1, -24, 1, -56)
	listHolder.Position = UDim2.new(0, 12, 0, 48)
	listHolder.BackgroundTransparency = 1
	listHolder.Parent = drawer
	upgradeListContainer = listHolder

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Horizontal
	listLayout.Padding = UDim.new(0.014, 0)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = listHolder

	upgButton.MouseButton1Click:Connect(function()
		if isTransactionDrawerOpen or isNameModalOpen then
			return
		end
		AudioController.play("sfx_ui_click")
		isUpgradeDrawerOpen = not isUpgradeDrawerOpen
		drawer.Visible = isUpgradeDrawerOpen
		if isUpgradeDrawerOpen then
			refreshUpgradeDrawer(ClientState.getState())
		end
		refreshLeftDockVisibility()
		updateTouchControlsForDrawer()
	end)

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
