--!strict
-- Nota pembuka, papan kasir, dan tombol pintas di luar area gerak HP.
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

local Ink = require(script.Parent.LoketIcons)
local C = Theme.Colors
local F = Theme.Fonts
local offset = UDim2.fromOffset
local player = Players.LocalPlayer

local screenGui: ScreenGui?
local menuOpen = false
local chatClose: (() -> ())? = nil
local refreshVisibility: () -> () = function() end
local refreshObjective: () -> () = function() end
local announce: (string, string, number) -> () = function() end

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
local isDepositModalOpen = false
local isNameModalOpen = false
local isQuestModalOpen = false
local isRebirthModalOpen = false
local isAtCashierZone = false
local curDepositBalance = 250000
local curTiredLevel = 0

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
	return isShopModalOpen
		or isExchangeModalOpen
		or isDepositModalOpen
		or isNameModalOpen
		or isQuestModalOpen
		or isRebirthModalOpen
end

local function refreshHudVisibility()
	if isAnyCenterModalOpen() or isTransactionDrawerOpen then
		menuOpen = false
		if chatClose then
			chatClose()
		end
	end
	refreshVisibility()
end

local touchState: boolean? = nil
local function updateTouchControlsForDrawer()
	local hide = HUDController.isAnyModalOpen() and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if hide and touchState == nil then
		touchState = GuiService.TouchControlsEnabled
		GuiService.TouchControlsEnabled = false
	elseif not hide and touchState ~= nil then
		GuiService.TouchControlsEnabled = touchState
		touchState = nil
	end
end

function HUDController.isTransactionModalOpen(): boolean
	return isTransactionDrawerOpen
end

function HUDController.isAnyModalOpen(): boolean
	return menuOpen
		or chatClose ~= nil
		or isTransactionDrawerOpen
		or isShopModalOpen
		or isExchangeModalOpen
		or isDepositModalOpen
		or isNameModalOpen
		or isQuestModalOpen
		or isRebirthModalOpen
end

function HUDController.setConversation(close: (() -> ())?)
	chatClose = close
	if close then
		menuOpen = false
	end
	refreshVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setTransactionModalOpen(isOpen: boolean)
	isTransactionDrawerOpen = isOpen
	if isOpen then
		if isShopModalOpen or isExchangeModalOpen or isDepositModalOpen then
			isShopModalOpen = false
			isExchangeModalOpen = false
			isDepositModalOpen = false
			if onForceCloseAuxiliaryModals then
				onForceCloseAuxiliaryModals()
			end
		end
		closeM3ModalsIfOpen()
	end
	refreshHudVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setShopModalOpen(isOpen: boolean)
	isShopModalOpen = isOpen
	if isOpen then
		closeM3ModalsIfOpen()
	end
	refreshHudVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setExchangeModalOpen(isOpen: boolean)
	isExchangeModalOpen = isOpen
	if isOpen then
		closeM3ModalsIfOpen()
	end
	refreshHudVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setDepositModalOpen(isOpen: boolean)
	isDepositModalOpen = isOpen
	if isOpen then
		closeM3ModalsIfOpen()
	end
	refreshHudVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setNameModalOpen(isOpen: boolean)
	isNameModalOpen = isOpen
	if isOpen then
		if isShopModalOpen or isExchangeModalOpen or isDepositModalOpen then
			isShopModalOpen = false
			isExchangeModalOpen = false
			isDepositModalOpen = false
			if onForceCloseAuxiliaryModals then
				onForceCloseAuxiliaryModals()
			end
		end
		closeM3ModalsIfOpen()
	end
	refreshHudVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setQuestModalOpen(isOpen: boolean)
	isQuestModalOpen = isOpen
	refreshHudVisibility()
	updateTouchControlsForDrawer()
end

function HUDController.setRebirthModalOpen(isOpen: boolean)
	isRebirthModalOpen = isOpen
	refreshHudVisibility()
	updateTouchControlsForDrawer()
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

local function cleanHudCopy(raw: string): string
	local s = string.gsub(raw, "—", "-")
	s = string.gsub(s, "–", "-")
	s = string.gsub(s, "%s*%(%+%d+%%[^%)]*%)", "")
	s = string.gsub(s, "%s*%(%-%d+%s*Reputasi%)", "")
	s = string.gsub(s, "%s*%(Rp0[^%)]*%)", "")
	s = string.gsub(s, "%s%s+", " ")
	return s
end

function HUDController.showToast(level: string, text: string)
	announce(level, cleanHudCopy(text), 3.4)
end

function HUDController.showOfflineEarningsBanner(amount: number, offlineSeconds: number)
	if amount <= 0 then
		return
	end
	local duration = math.max(1, math.floor(offlineSeconds / 60))
	announce(
		"success",
		string.format("Setoran pegawai saat kamu pergi (%d menit)   +%s", duration, FormatUtil.formatRupiah(amount)),
		7
	)
	AudioController.play("sfx_coin_reward")
end

function HUDController.setAtCashierZone(inZone: boolean)
	if isAtCashierZone == inZone then
		return
	end
	isAtCashierZone = inZone
	refreshObjective()
end

local function block(parent: Instance, name: string, color: Color3?, radius: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = if color then 0 else 1
	f.BackgroundColor3 = color or C.Surface
	f.BorderSizePixel = 0
	if radius then
		Theme.addCorner(f, radius)
	end
	f.Parent = parent
	return f
end

local function label(parent: Instance, name: string, font: Enum.Font, size: number, ink: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Text = ""
	t.TextSize = size
	t.Font = font
	t.TextColor3 = ink
	t.AutoLocalize = false
	t.BackgroundTransparency = 1
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Parent = parent
	return t
end

local function place(obj: GuiObject, x: number, y: number, width: number, height: number)
	obj.Position = offset(x, y)
	obj.Size = offset(width, height)
end

local function key(parent: Instance, name: string, title: string, color: Color3, ink: Color3, action: () -> ()): TextButton
	local b = Theme.createButton({
		Name = name,
		Text = title,
		TextSize = 16,
		BgColor = color,
		TextColor = ink,
		Size = offset(100, 48),
		Radius = 10,
		Parent = parent,
	})
	Theme.addStroke(b, C.TextMain, 1.5)
	b.Activated:Connect(action)
	return b
end

local function badge(parent: GuiObject): Frame
	local dot = block(parent, "Siap", C.Danger, 6)
	dot.Visible = false
	dot.Size = offset(11, 11)
	dot.Position = UDim2.new(1, -10, 0, -2)
	Theme.addStroke(dot, C.SurfaceWhite, 2)
	return dot
end

-- Tween berhenti sendiri. StateSync lain tidak mengulang hitungan yang sama.
local function counter(parent: GuiObject, money: TextLabel)
	local n = Instance.new("NumberValue")
	n.Name = "SaldoBerjalan"
	n.Parent = parent
	local last: number? = nil
	local active: Tween?
	local function draw()
		local amount = math.round(n.Value)
		money.Text = if amount >= 1000000 and money.AbsoluteSize.X < 160
			then FormatUtil.formatShortRupiah(amount)
			else FormatUtil.formatRupiah(amount)
	end
	n.Changed:Connect(draw)
	money:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
	return function(amount: number)
		if amount == last then
			return
		end
		if active then
			active:Cancel()
		end
		if last == nil or GuiService.ReducedMotionEnabled then
			n.Value = amount
			draw()
		else
			money.TextColor3 = if amount > last then C.Gold else C.DangerSoft
			TweenService:Create(money, TweenInfo.new(0.65), { TextColor3 = C.TextInverse }):Play()
			local tw = TweenService:Create(n, TweenInfo.new(0.48, Enum.EasingStyle.Cubic), { Value = amount })
			active = tw
			tw:Play()
		end
		last = amount
	end
end

local function makeMenu(root: Frame, close: () -> ())
	local pane = block(root, "Pengaturan", C.Surface, 13)
	pane.Size = offset(446, 260)
	pane.AnchorPoint = Vector2.new(0.5, 0.5)
	pane.Active = true
	pane.Visible = false
	pane.ZIndex = 25
	Theme.attachModalScale(pane, { baseWidth = 446, baseHeight = 260 })
	Theme.addStroke(pane, C.TextMain, 2)
	local title = label(pane, "MenuTitle", F.Heading, 19, C.PrimaryDark)
	place(title, 15, 6, 370, 24)
	title.Text = "KELOLA LOKET"
	local summary = label(pane, "MenuSaldo", F.SemiBold, 14, C.TextMain)
	place(summary, 15, 29, 370, 22)
	local exit = key(pane, "CloseSettingsBtn", "X", C.PrimaryDark, C.TextInverse, close)
	place(exit, 392, 7, 44, 44)

	local toggles: { [string]: TextButton } = {}
	local function toggle(column: number, row: number, name: string, field: string, caption: string)
		local b = key(pane, name, "", C.SurfaceWhite, C.PrimaryDark, function()
			if field == "musicMuted" or field == "sfxMuted" then
				local settings = ClientState.getState().settings
				local nextMuted = if field == "musicMuted" then not settings.musicMuted else not settings.sfxMuted
				AudioController.applySettings({
					musicMuted = if field == "musicMuted" then nextMuted else settings.musicMuted,
					sfxMuted = if field == "sfxMuted" then nextMuted else settings.sfxMuted,
				})
				ClientState.fireServer(RemotesContract.ClientToServer.RequestUpdateSettings, field, nextMuted)
			else
				player:SetAttribute(field, player:GetAttribute(field) ~= true)
			end
		end)
		place(b, 12 + column * 216, 56 + row * 50, 205, 44)
		b:SetAttribute("Caption", caption)
		b.TextSize = 15
		toggles[field] = b
	end
	toggle(0, 0, "MusicToggleBtn", "musicMuted", "Musik")
	toggle(1, 0, "AudioToggleBtn", "sfxMuted", "Tombol & kasir")
	toggle(0, 1, "AmbienceToggleBtn", "KampungAmbienceMuted", "Suara kampung")
	toggle(1, 1, "WeatherToggleBtn", "KampungEffectsOff", "Efek cuaca")
	toggle(0, 2, "CameraToggleBtn", "KasirTanpaGerak", "Gerakan kamera kasir")
	place(toggles.KasirTanpaGerak,12,156,421,44)
	local rename = key(pane, "RenameLoketBtn", "Ubah nama", C.Gold, C.TextMain, function()
		close()
		if onRenameRequested then
			onRenameRequested()
		end
	end)
	place(rename, 12, 206, 205, 44)
	local prestige = key(pane, "RebirthMenuBtn", "", C.PrimaryDark, C.TextInverse, function()
		close()
		if onRebirthRequested then
			onRebirthRequested()
		end
	end)
	place(prestige, 228, 206, 205, 44)
	local ready = badge(prestige)

	local function refresh()
		local state = ClientState.getState()
		summary.Text = getDisplayLoketTitle(state)
			.. "  /  "
			.. getAssignedGangLabel(state)
			.. "  /  "
			.. FormatUtil.formatRupiah(state.cash)
		prestige.Text = if state.rebirthCount > 0
			then ("Buka Cabang (" .. tostring(state.rebirthCount) .. "x)")
			else "Buka Cabang"
		ready.Visible = ClientState.canAffordRebirth()
		for field, b in toggles do
			local off = if field == "musicMuted"
				then state.settings.musicMuted
				elseif field == "sfxMuted" then state.settings.sfxMuted
				else player:GetAttribute(field) == true
			b.Text = tostring(b:GetAttribute("Caption")) .. (if off then "   MATI" else "   NYALA")
			b.BackgroundColor3 = if off then C.SurfaceSubtle else C.PrimarySoft
			b.TextColor3 = if off then C.TextMuted else C.PrimaryDark
		end
	end
	player:GetAttributeChangedSignal("KampungAmbienceMuted"):Connect(refresh)
	player:GetAttributeChangedSignal("KampungEffectsOff"):Connect(refresh)
	player:GetAttributeChangedSignal("KasirTanpaGerak"):Connect(refresh)
	return pane, refresh
end

function HUDController.init(): ScreenGui
	if screenGui then
		return screenGui
	end
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PPOB_MainHUD"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	screenGui = gui

	local root = block(gui, "HUDRoot")
	root.Size = UDim2.fromScale(1, 1)
	local surface = block(root, "PapanLoket")
	surface.Size = UDim2.fromScale(1, 1)
	local shade = block(root, "LatarMenu", C.OverlayBackdrop)
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundTransparency = 0.54
	shade.Active = true
	shade.Visible = false
	shade.ZIndex = 10
	local compact = false

	-- Papan saldo dengan dompet kuning dan label nama yang bisa disentuh.
	local wallet = key(surface, "StatsCard", "", C.PrimaryDark, C.TextInverse, function()
		if onRenameRequested then
			onRenameRequested()
		end
	end)
	local purse = Ink.draw(wallet, "saldo", 33, offset(26, 40))
	local pencil = Ink.draw(wallet, "tulis", 15, offset(220, 17))
	local name = label(wallet, "PlotBadge", F.Heading, 13, C.Gold)
	local cash = label(wallet, "CashValue", F.Heading, 26, C.TextInverse)
	local countCash = counter(wallet, cash)
	local rep = label(wallet, "ReputationValue", F.SemiBold, 14, C.PrimarySoft)

	-- Pita Saldo Deposit PPOB & Pita Kasir Ngantuk di kolom kiri bawah StatsCard
	local depositChip = label(surface, "DepositChip", F.Heading, 14, C.PrimaryDark)
	depositChip.BackgroundColor3 = C.SurfaceWhite
	depositChip.BackgroundTransparency = 0
	depositChip.TextXAlignment = Enum.TextXAlignment.Center
	Theme.addCorner(depositChip, 7)
	local depositChipStroke = Theme.addStroke(depositChip, C.PrimaryDark, 1.4)

	local tiredBadge = label(surface, "TiredBadge", F.Heading, 14, C.TextMain)
	tiredBadge.BackgroundColor3 = C.WarnSoft
	tiredBadge.BackgroundTransparency = 0
	tiredBadge.TextXAlignment = Enum.TextXAlignment.Center
	tiredBadge.Visible = false
	Theme.addCorner(tiredBadge, 7)
	local tiredBadgeStroke = Theme.addStroke(tiredBadge, C.Danger, 1.4)

	local function refreshStatusPills()
		local lowDep = curDepositBalance < 50000
		local critDep = curDepositBalance < 15000
		depositChip.BackgroundColor3 = if critDep then C.DangerSoft elseif lowDep then C.WarnSoft else C.SurfaceWhite
		depositChip.TextColor3 = if lowDep then C.Danger else C.PrimaryDark
		depositChipStroke.Color = if lowDep then C.Danger else C.PrimaryDark
		if compact then
			local prefix = if lowDep then "! Dep " else "Dep "
			depositChip.Text = prefix .. FormatUtil.formatShortRupiah(curDepositBalance)
		else
			local prefix = if lowDep then "! Deposit: " else "Deposit: "
			depositChip.Text = prefix
				.. (if curDepositBalance >= 1000000
					then FormatUtil.formatShortRupiah(curDepositBalance)
					else FormatUtil.formatRupiah(curDepositBalance))
		end

		local showTired = (not isTransactionDrawerOpen and chatClose == nil) and curTiredLevel > 0
		tiredBadge.Visible = showTired
		tiredBadge.BackgroundColor3 = if curTiredLevel >= 2 then C.DangerSoft else C.WarnSoft
		tiredBadge.TextColor3 = if curTiredLevel >= 2 then C.Danger else C.TextMain
		tiredBadgeStroke.Color = if curTiredLevel >= 2 then C.Danger else C.Warn
		local tightW = gui.AbsoluteSize.X > 0 and gui.AbsoluteSize.X < 625
		tiredBadge.Text = if tightW
			then "Mata Berat!"
			elseif compact then "Ngantuk, Tidur"
			else "Mata Berat, Istirahat Dulu"
	end

	-- Sobekan nomor antrean. Garis putus dan lubang kertas dipakai sebagai
	-- pemisah tutup loket, nomor langkah, serta arah tujuan.
	local ticket = block(surface, "ObjectivePill", C.ReceiptPaper, 10)
	Theme.shadow(ticket, 4, 3, 0.45)
	Theme.addStroke(ticket, C.TextMain, 1.5)
	local tab = block(ticket, "Nomor", C.Gold, 9)
	local tabCorner = tab:FindFirstChildOfClass("UICorner")
	if tabCorner then
		tabCorner.TopRightRadius = UDim.new(0, 0)
		tabCorner.BottomRightRadius = UDim.new(0, 0)
	end
	local pin = Ink.draw(tab, "arah", 25, UDim2.fromScale(0.5, 0.35))
	local arrow = Ink.draw(tab, "panah", 25, pin.Position)
	arrow.Visible = false
	local step = label(tab, "Urutan", F.Heading, 15, C.TextMain)
	step.TextXAlignment = Enum.TextXAlignment.Center
	step.Size = UDim2.new(1, 0, 0, 19)
	step.Position = UDim2.new(0, 0, 1, -23)
	for i = 1, 6 do
		local hole = block(tab, "Perforasi", C.ReceiptPaper, 3)
		hole.Size = offset(5, 5)
		hole.Position = UDim2.new(1, -2, i / 7, -2)
	end
	local eyebrow = label(ticket, "Keterangan", F.Heading, 13, C.Primary)
	local target = label(ticket, "Jarak", F.SemiBold, 14, C.GoldText)
	target.TextXAlignment = Enum.TextXAlignment.Right
	local goal = label(ticket, "ObjectiveText", F.Heading, 18, C.TextMain)
	goal.TextWrapped = true
	local news = label(surface, "SeasonalEventText", F.SemiBold, 14, C.TextMain)
	news.BackgroundColor3 = C.Gold
	news.BackgroundTransparency = 0
	news.TextXAlignment = Enum.TextXAlignment.Center
	Theme.addCorner(news, 7)
	Theme.addStroke(news, C.TextMain, 1.4)

	local clock = key(surface, "ToggleLoketOpenBtn", "", C.PrimaryDark, C.TextInverse, function()
		if onToggleLoketOpenRequested then
			onToggleLoketOpenRequested()
		end
	end)
	local dial = Ink.draw(clock, "jam", 28, offset(23, 29))
	local hour = label(clock, "ClockLabel", F.Heading, 19, C.TextInverse)
	local status = label(clock, "RestModeBadge", F.Heading, 13, C.Gold)
	hour.TextXAlignment = Enum.TextXAlignment.Center
	status.TextXAlignment = Enum.TextXAlignment.Center
	local function toggleMenu()
		menuOpen = not menuOpen
		refreshVisibility()
		updateTouchControlsForDrawer()
	end
	local settings = key(surface, "SettingsBtn", "", C.SurfaceWhite, C.TextMain, toggleMenu)
	local settingsIcon = Ink.draw(settings, "atur", 24, UDim2.fromScale(0.5, 0.36))
	local options = label(settings, "Label", F.Heading, 13, C.TextMain)
	options.Text = "Atur"
	options.TextXAlignment = Enum.TextXAlignment.Center
	options.Size = UDim2.new(1, 0, 0, 16)
	options.Position = UDim2.new(0, 0, 1, -20)
	local canRebirth = badge(settings)

	local menu, refreshMenu = makeMenu(root, toggleMenu)
	local dock = block(surface, "LeftDock")
	dock.AnchorPoint = Vector2.new(0.5, 1)
	dock.Position = UDim2.new(0.5, 0, 1, -14)
	local dockLayout = Instance.new("UIListLayout")
	dockLayout.FillDirection = Enum.FillDirection.Horizontal
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dockLayout.Padding = UDim.new(0, 10)
	dockLayout.Parent = dock

	local function shortcut(id: string, title: string, icon: string, order: number, bg: Color3, fn: () -> ())
		local btn = key(dock, id, "", bg, C.TextMain, fn)
		btn.LayoutOrder = order
		local art = Ink.draw(btn, icon, 29, UDim2.new(0, 24, 0.5, 0))
		local text = label(btn, "Label", F.Heading, 17, C.TextMain)
		text.Text = title
		text.TextXAlignment = Enum.TextXAlignment.Center
		return btn, text, art
	end
	local shop, shopTitle, shopIcon = shortcut("UpgradeMenuBtn", "Toko", "toko", 1, C.SurfaceWhite, function()
		if onShopRequested then
			onShopRequested()
		end
	end)
	local misi, misiTitle, misiIcon = shortcut("MisiWargaBtn", "Misi", "misi", 3, C.SurfaceWhite, function()
		if onQuestRequested then
			onQuestRequested()
		end
	end)
	local serve, serveTitle, serveIcon = shortcut("QuickServeBtn", "Layani", "kasir", 2, C.Gold, function()
		if onServeRequested then
			onServeRequested()
		end
	end)
	local upgradeDot = badge(shop)
	local rewardDot = badge(misi)
	local tray = key(surface, "CollectTrayBtn", "", C.Primary, C.TextInverse, function()
		if onCollectTrayRequested then
			onCollectTrayRequested()
		end
	end)
	local fix = key(surface, "FixDisruptionBtn", "", C.Danger, C.TextInverse, function()
		local first = ClientState.getActiveDisruptions()[1]
		if first and onFixDisruptionRequested then
			onFixDisruptionRequested(first.kind, first.counterIndex)
		end
	end)
	local toast = label(root, "ToastStack", F.SemiBold, 15, C.TextMain)
	toast.BackgroundTransparency = 0
	toast.ZIndex = 40
	toast.Visible = false
	toast.TextWrapped = true
	toast.TextXAlignment = Enum.TextXAlignment.Center
	toast.AnchorPoint = Vector2.new(0.5, 0)
	Theme.addCorner(toast, 9)
	local outline = Theme.addStroke(toast, C.PrimaryDark, 2)
	Theme.addPadding(toast, 3, 3, 9, 9)
	Theme.shadow(toast, 3, 4, 0.35)

	local function arrange()
		local w, h = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
		if w < 250 or h < 140 then
			return
		end
		compact = w < 970 or h < 510
		local pad = if compact then 4 else 16
		local left = if not compact then 242 elseif w < 625 then 124 else 154
		local right = if not compact then 218 elseif w < 625 then 116 else 142
		local th = if compact then 46 else 74
		local maxTicketW = if compact then 280 else 460
		local availMid = math.max(1, w - left - right - pad * 4)
		local slot = math.max(1, math.min(maxTicketW, availMid))
		local cx = math.max(left + 2 * pad + slot / 2, math.min(w * 0.5, w - right - 2 * pad - slot / 2))
		local tx = math.floor(cx - slot / 2)
		local inset = if not compact then 51 elseif w < 625 then 8 else 33
		place(wallet, pad, pad, left, if compact then th else 86)
		name.Visible = not compact
		purse.Visible = w >= 625
		purse.Size = if compact then offset(21, 21) else offset(33, 33)
		purse.Position = if compact then offset(17, 23) else offset(26, 40)
		pencil.Visible = not compact
		place(name, 13, 5, left - 40, 20)
		place(cash, inset, if compact then 3 else 22, left - inset - 5, if compact then 22 else 33)
		cash.TextSize = if compact then 17 else 27
		place(rep, inset, if compact then 25 else 54, left - inset - 4, if compact then 19 else 22)
		rep.TextSize = if compact then 14 else 15

		local pillGap = if compact then 3 else 6
		local pillH = if compact then 24 else 28
		local walletBottom = pad + (if compact then th else 86)
		local nextLeftY = walletBottom + pillGap
		place(depositChip, pad, nextLeftY, left, pillH)
		depositChip.TextSize = if compact then 14 else 15
		nextLeftY += pillH + pillGap
		if tiredBadge.Visible then
			place(tiredBadge, pad, nextLeftY, left, pillH)
			tiredBadge.TextSize = if compact then 14 else 15
			nextLeftY += pillH + pillGap
		end
		place(tray, pad, nextLeftY, left, if compact then 44 else 46)
		tray.TextSize = if compact then 14 else 16

		local tw = if compact then 38 else 62
		place(ticket, tx, pad, slot, th)
		ticket.BackgroundTransparency = if compact then 0.05 else 0
		place(tab, 0, 0, tw, th)
		pin.Size = if compact then offset(17, 17) else offset(28, 28)
		pin.Position = UDim2.fromScale(0.5, if compact then 0.30 else 0.35)
		arrow.Size = pin.Size
		arrow.Position = pin.Position
		step.TextSize = if compact then 14 else 15
		step.Size = UDim2.new(1, 0, 0, if compact then 17 else 19)
		step.Position = UDim2.new(0, 0, 1, if compact then -19 else -23)
		local l = tw + (if compact then 8 else 14)
		place(eyebrow, l, if compact then 2 else 7, slot - l - 56, if compact then 14 else 18)
		eyebrow.TextSize = if compact then 12 else 14
		place(target, slot - 56, if compact then 2 else 7, 50, if compact then 15 else 18)
		target.TextSize = 14
		place(goal, l, if compact then 16 else 25, slot - l - 6, if compact then 29 else 46)
		goal.TextSize = if compact then 14 else 18
		if isTransactionDrawerOpen or chatClose then
			place(news, w - pad - right, pad, right, th)
		else
			local newsLen = #news.Text
			local newsW = if compact
				then math.clamp(newsLen * 8 + 24, 152, slot)
				else slot
			local newsH = if compact
				then (if newsLen > 28 then 34 else 24)
				else (if slot < 375 then 36 else 28)
			place(news, math.floor(cx - newsW * 0.5), pad + th + (if compact then 3 else 6), newsW, newsH)
		end
		news.TextWrapped = true
		news.TextSize = if compact then 14 else 15
		place(fix, tx, pad + th + (if compact then 3 else 6), slot, if compact then 44 else 46)
		fix.TextWrapped = true
		fix.TextSize = if compact then 14 else 16
		local controlW = if compact then 46 else 62
		place(settings, w - pad - controlW, pad, controlW, th)
		settingsIcon.Size = if compact then offset(19, 19) else offset(24, 24)
		settingsIcon.Position = UDim2.fromScale(0.5, if compact then 0.33 else 0.36)
		options.TextSize = if compact then 12 else 13
		options.Size = UDim2.new(1, 0, 0, if compact then 15 else 16)
		options.Position = UDim2.new(0, 0, 1, if compact then -17 else -20)
		place(clock, w - pad - right, pad, right - controlW - (if compact then 6 else 8), th)
		dial.Visible = not compact
		dial.Position = offset(23, th / 2)
		local dx = if compact then 0 else 39
		local clockW = right - controlW - (if compact then 6 else 8) - dx
		place(hour, dx, if compact then 4 else 11, clockW, if compact then 21 else 24)
		hour.TextSize = if compact then 17 else 19
		place(status, dx, if compact then 25 else 37, clockW, if compact then 17 else 21)
		status.TextSize = if compact then 12 else 14
		local tight = w < 625
		dock.Position = UDim2.new(0.5, 0, 1, if compact then -6 else -14)
		dock.Size = offset(w, if compact then 44 else 60)
		local function align(button: TextButton, title: TextLabel, art: Frame, width: number)
			local side = if tight then 0 elseif compact then 28 else 43
			button.Size = UDim2.new(0, width, 1, 0)
			title.Position = offset(side, 0)
			title.Size = UDim2.new(1, -side - (if tight then 0 else 5), 1, 0)
			title.TextSize = if compact then 15 else 18
			art.Size = if compact then offset(20, 20) else offset(32, 32)
			art.Position = UDim2.new(0, side / 2 + 2, 0.5, 0)
			art.Visible = not tight
		end
		local width = if tight then 70 elseif compact then 86 else 128
		align(shop, shopTitle, shopIcon, width)
		align(misi, misiTitle, misiIcon, width)
		align(serve, serveTitle, serveIcon, width + (if compact then 20 else 24))
		toast.Size = offset(math.min(w - 24, if compact then 340 else 488), if compact then 40 else 48)
		toast.TextSize = if compact then 14 else 15
		toast.Position = UDim2.new(0.5, 0, 0, if surface.Visible then pad + th + (if compact then 4 else 10) else 4)
	end

	local toastSeq = 0
	announce = function(level, text, seconds)
		toastSeq += 1
		local id = toastSeq
		toast.Text = text
		toast.Visible = true
		news.Visible = false
		outline.Color = if level == "error" then C.Danger elseif level == "warn" then C.Warn else C.Primary
		toast.BackgroundColor3 = if level == "error"
			then C.DangerSoft
			elseif level == "warn" then C.WarnSoft
			else C.ReceiptPaper
		local pos = UDim2.new(0.5, 0, 0, if surface.Visible then (if compact then 54 else 100) else 4)
		toast.Position = pos
		if not GuiService.ReducedMotionEnabled then
			toast.Position = pos + offset(0, -12)
			TweenService:Create(toast, TweenInfo.new(0.2), { Position = pos }):Play()
		end
		task.delay(seconds, function()
			if id == toastSeq then
				toast.Visible = false
				news.Visible = news.Text ~= "" and not fix.Visible
			end
		end)
	end

	local function distance()
		local pos = player:GetAttribute("OpeningTarget")
		local character = player.Character
		local part = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local nextText = ""
		local pointing = false
		if
			typeof(pos) == "Vector3"
			and part
			and part:IsA("BasePart")
			and (tonumber(player:GetAttribute("OpeningStep")) or 0) > 0
			and not isTransactionDrawerOpen
			and chatClose == nil
			and not ClientState.getState().restMode
		then
			local delta = pos - part.Position
			nextText = tostring(math.round(delta.Magnitude * 0.3)) .. " m"
			local camera = Workspace.CurrentCamera
			if camera and delta.Magnitude > 8 then
				local side = camera.CFrame.RightVector
				local ahead = Vector3.yAxis:Cross(side)
				arrow.Rotation = math.deg(math.atan2(delta:Dot(side), delta:Dot(ahead)))
				pointing = true
			end
		end
		arrow.Visible = pointing
		pin.Visible = not pointing
		if target.Text ~= nextText then
			target.Text = nextText
		end
	end

	local announced: string? = nil
	local boosted = false
	local function refreshNews()
		local event = ClientState.getActiveEvent()
		local boost = ClientState.getBoostRemainingSec()
		if event and event.id ~= announced then
			AudioController.play("seasonal_event")
		end
		announced = if event then event.id else nil
		if boost > 0 and not boosted then
			AudioController.play("boost_start")
		end
		boosted = boost > 0
		local items = {}
		if event then
			local suffix = if event.remainingSec > 0 then "  " .. FormatUtil.formatTimer(event.remainingSec) else ""
			table.insert(items, cleanHudCopy(event.displayName) .. suffix)
		end
		if boosted then
			table.insert(items, "Ramai Pelanggan  " .. FormatUtil.formatTimer(boost))
		end
		news.Text = table.concat(items, "   /   ")
		news.Visible = news.Text ~= "" and not fix.Visible and not toast.Visible
		arrange()
	end

	refreshObjective = function()
		local state = ClientState.getState()
		local customer = ClientState.getMyCounterCustomer(1)
		local n = tonumber(player:GetAttribute("OpeningStep")) or 0
		local hint = player:GetAttribute("OpeningHint")
		local resting = state.restMode == true
		local disruption = ClientState.getActiveDisruptions()[1]
		fix.Visible = disruption ~= nil and not isTransactionDrawerOpen and chatClose == nil
		if disruption then
			local taps = if disruption.tapsRequired and disruption.tapsRequired > 1
				then string.format("   %d/%d", disruption.tapsDone or 0, disruption.tapsRequired)
				else ""
			fix.Text = disruption.label .. "   /   Perbaiki" .. taps
		end
		local waiting = customer
			and (
				customer.state == "WAITING_INPUT"
				or customer.state == "PC_STALLED"
				or customer.state == "PROCESSING_PC"
				or customer.state == "AWAITING_PAYMENT"
				or customer.state == "CASH_HANDLING"
				or customer.state == "QRIS_CONFIRM"
				or customer.state == "READY_TO_PRINT"
				or customer.state == "PRINTING_RECEIPT"
				or customer.state == "PRINTER_JAMMED"
				or customer.state == "READY_HANDOVER"
			)
		serve.Visible = not resting and waiting == true and isAtCashierZone
		step.Text = if n > 0 then tostring(n) .. "/4" else string.format("#%02d", state.plotIndex or 1)
		local title = getAssignedGangLabel(state)
		local text = cleanHudCopy(ClientState.getSurgeTickerText())
		if resting then
			title = "Istirahat"
			text = "Ketuk jam di kanan untuk buka lagi."
		elseif isTransactionDrawerOpen then
			title = if customer then customer.displayName else "Loket"
			text = if customer and customer.state == "WAITING_INPUT"
				then "Cek berkas warga di meja lalu proses."
				elseif customer and customer.state == "PC_STALLED" then "Komputer macet. Ketuk Perbaiki."
				elseif customer and customer.state == "PROCESSING_PC" then "Sedang mengecek tagihan..."
				elseif customer and customer.state == "PRINTER_JAMMED" then "Tarik kertas yang tersangkut."
				elseif customer and customer.state == "PRINTING_RECEIPT" then "Tunggu struk selesai dicetak."
				elseif customer and customer.state == "READY_TO_PRINT" then "Cetak bukti pembayaran."
				elseif customer and customer.state == "READY_HANDOVER" then "Serahkan struk ke pelanggan."
				elseif customer and customer.state == "QRIS_CONFIRM" then "Cek pembayaran QRIS."
				elseif customer and customer.order.expectedChange > 0 then "Kembalikan " .. FormatUtil.formatRupiah(
					customer.order.expectedChange
				) .. "."
				else "Periksa uang dan kembalian."
		elseif n == 4 and customer and waiting and isAtCashierZone then
			title = "Pembeli pertama"
			text = "Ketuk Layani untuk mulai."
		elseif n > 0 and typeof(hint) == "string" and hint ~= "" then
			title = "Buka loket"
			text = hint
		elseif customer and waiting then
			title = customer.displayName
			text = if isAtCashierZone then "Ketuk Layani untuk mulai." else "Ke belakang meja kasir, yuk!"
		elseif customer and customer.state == "APPROACHING_COUNTER" then
			text = "Pelanggan sedang menuju loketmu."
		elseif curDepositBalance < 25000 then
			title = "Deposit tipis"
			text = "Setor tunai ke ATM atau Teller Bank Kampung."
		elseif curTiredLevel >= 2 then
			title = "Badan lelah"
			text = "Rebahan dulu di kasur belakang loket."
		elseif isSmallChangeLow(state) then
			title = "Receh menipis"
			text = "Tukar uang di minimarket atau tukang parkir."
		end
		eyebrow.Text = string.upper(title)
		goal.Text = text
		distance()
		refreshNews()
	end

	refreshVisibility = function()
		local center = isAnyCenterModalOpen() or menuOpen
		if menuOpen then
			refreshMenu()
			Theme.present(menu)
		else
			Theme.dismiss(menu)
		end
		shade.Visible = center
		surface.Visible = not center and not isTransactionDrawerOpen
		local free = not isTransactionDrawerOpen and chatClose == nil
		dock.Visible = free
		settings.Visible = free
		clock.Visible = free
		wallet.Interactable = free
		depositChip.Visible = free
		refreshStatusPills()
		tray.Visible = free and ClientState.getEmployeeTrayCash() > 0
		arrange()
		refreshObjective()
	end

	local function clockUpdate()
		local raw = Workspace:GetAttribute("DayTimeLabel") or ClientState.getState().dayTimeLabel or ""
		hour.Text = string.match(tostring(raw), "%d%d:%d%d") or "08:00"
	end

	local lastOffline: string?
	local function update(state: ClientState.SyncedState)
		if
			AudioController.isSfxMuted() ~= state.settings.sfxMuted
			or AudioController.isMusicMuted() ~= state.settings.musicMuted
		then
			AudioController.applySettings(state.settings)
		end
		countCash(state.cash)
		name.Text = if state.loketName and state.loketName ~= "" then string.upper(state.loketName) else "BERI NAMA LOKET"
		rep.Text = (if compact then "Warga " else "Nama Baik ") .. tostring(state.reputation)
		clock.BackgroundColor3 = if state.restMode then C.Danger else C.PrimaryDark
		status.Text = if state.restMode then "TUTUP" else "BUKA"
		clockUpdate()
		canRebirth.Visible = ClientState.canAffordRebirth()
		upgradeDot.Visible = canAffordAnyUpgrade(state)
		rewardDot.Visible = ClientState.hasAnyClaimableQuestOrDaily()
		local stAny = state :: any
		if typeof(stAny.depositBalance) == "number" then
			curDepositBalance = math.max(0, math.floor(stAny.depositBalance))
		end
		if typeof(stAny.tiredLevel) == "number" then
			curTiredLevel = math.max(0, math.floor(stAny.tiredLevel))
		elseif typeof(stAny.nightState) == "table" and typeof(stAny.nightState.tiredLevel) == "number" then
			curTiredLevel = math.max(0, math.floor(stAny.nightState.tiredLevel))
		end
		refreshStatusPills()
		local trayCash = ClientState.getEmployeeTrayCash()
		tray.Visible = not isTransactionDrawerOpen and chatClose == nil and trayCash > 0
		tray.Text = "Ambil " .. FormatUtil.formatShortRupiah(trayCash)
		arrange()
		local earnings = ClientState.getOfflineEarningsInfo()
		if earnings and earnings.amount > 0 then
			local sig = tostring(earnings.amount) .. "_" .. tostring(earnings.offlineSeconds)
			if sig ~= lastOffline then
				lastOffline = sig
				HUDController.showOfflineEarningsBanner(earnings.amount, earnings.offlineSeconds)
			end
		end
		if menuOpen then
			refreshMenu()
		end
		refreshObjective()
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		arrange()
		update(ClientState.getState())
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateTouchControlsForDrawer)
	UserInputService.InputBegan:Connect(function(input)
		if menuOpen and input.KeyCode == Enum.KeyCode.ButtonB then
			toggleMenu()
		end
	end)
	Workspace:GetAttributeChangedSignal("DayTimeLabel"):Connect(clockUpdate)
	for _, field in { "OpeningStep", "OpeningHint", "OpeningTarget" } do
		player:GetAttributeChangedSignal(field):Connect(refreshObjective)
	end
	player:GetAttributeChangedSignal("TiredLevel"):Connect(function()
		local attrLv = tonumber(player:GetAttribute("TiredLevel"))
		if attrLv ~= nil then
			curTiredLevel = math.max(0, math.floor(attrLv))
			refreshStatusPills()
			arrange()
			refreshObjective()
		end
	end)
	player:GetAttributeChangedSignal("DepositBalance"):Connect(function()
		local attrDep = tonumber(player:GetAttribute("DepositBalance"))
		if attrDep ~= nil then
			curDepositBalance = math.max(0, math.floor(attrDep))
			refreshStatusPills()
			refreshObjective()
		end
	end)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 15)
		if not folder then
			return
		end
		local ppobSync = folder:FindFirstChild(RemotesContract.ServerToClient.PPOBStateSync)
		if ppobSync and ppobSync:IsA("RemoteEvent") then
			ppobSync.OnClientEvent:Connect(function(payload: any)
				if typeof(payload) ~= "table" then
					return
				end
				local changed = false
				if typeof(payload.depositBalance) == "number" then
					curDepositBalance = math.max(0, math.floor(payload.depositBalance))
					changed = true
				end
				if typeof(payload.tiredLevel) == "number" then
					curTiredLevel = math.max(0, math.floor(payload.tiredLevel))
					changed = true
				end
				if changed then
					refreshStatusPills()
					arrange()
					refreshObjective()
				end
			end)
		end
		local depEv = folder:FindFirstChild(RemotesContract.ServerToClient.DepositEvent)
		if depEv and depEv:IsA("RemoteEvent") then
			depEv.OnClientEvent:Connect(function(ev: any)
				if typeof(ev) == "table" and typeof(ev.newDepositBalance) == "number" then
					curDepositBalance = math.max(0, math.floor(ev.newDepositBalance))
					refreshStatusPills()
					refreshObjective()
				end
			end)
		end
		local nightSync = folder:FindFirstChild(RemotesContract.ServerToClient.NightStateSync)
		if nightSync and nightSync:IsA("RemoteEvent") then
			nightSync.OnClientEvent:Connect(function(ns: any)
				if typeof(ns) == "table" and typeof(ns.tiredLevel) == "number" then
					curTiredLevel = math.max(0, math.floor(ns.tiredLevel))
					refreshStatusPills()
					arrange()
					refreshObjective()
				end
			end)
		end
	end)
	ClientState.onStateChanged(update)
	ClientState.onCustomerChanged(function()
		refreshObjective()
	end)
	ClientState.onToast(function(t)
		HUDController.showToast(t.level, t.text)
	end)
	refreshVisibility()
	update(ClientState.getState())
	task.spawn(function()
		while gui.Parent do
			for _ = 1, 4 do
				task.wait(0.25)
				if surface.Visible and (tonumber(player:GetAttribute("OpeningStep")) or 0) > 0 then
					distance()
				end
			end
			if boosted or announced then
				refreshNews()
			end
		end
	end)
	return gui
end

return HUDController
