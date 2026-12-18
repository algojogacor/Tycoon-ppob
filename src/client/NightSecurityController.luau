--!strict
-- NightSecurityController.luau
-- Controller sisi klien untuk Item 10 (animasi halus Rolling Door + suara logam, dialog konfirmasi tidur
-- dengan peringatan pintu terbuka, transisi fade malam->pagi, laporan pagi/kemalingan, efek vignette & kedip
-- mengantuk menghormati ReducedMotion + WalkSpeed) serta pemicu prompt ATM_BankKampung (Item 7).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)
local NightConfig = require(ReplicatedStorage.Shared.Config.NightConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local AudioController = require(script.Parent.AudioController)
local ClientState = require(script.Parent.ClientState)
local HUDController = require(script.Parent.UI.HUDController)
local Theme = require(script.Parent.UI.Theme)

local NightSecurityController = {}

local localPlayer = Players.LocalPlayer
local C = Theme.Colors
local F = Theme.Fonts

type NightClientState = {
	plotIndex: number?,
	rollingDoorClosed: boolean,
	tiredLevel: number,
	canSleepNow: boolean,
	dayIndex: number,
	clockTime: number,
	lastBurglaryLoss: number,
	totalNightsSlept: number,
}

local initialized = false
local state: NightClientState = {
	plotIndex = nil,
	rollingDoorClosed = false,
	tiredLevel = 0,
	canSleepNow = false,
	dayIndex = 1,
	clockTime = 9.4,
	lastBurglaryLoss = 0,
	totalNightsSlept = 0,
}

local effectsGui: ScreenGui? = nil
local sleepConfirmCard: Frame? = nil
local burglaryCard: Frame? = nil
local morningReliefCard: Frame? = nil
local modalBackdrop: ImageButton? = nil

-- Referensi isi SleepConfirmCard (100% netral anti-salah-pencet, tidak pernah menyinggung rolling door!)
local confirmTitleLbl: TextLabel? = nil
local confirmBodyLbl: TextLabel? = nil

-- Referensi isi BurglaryReportCard
local burglaryLossLbl: TextLabel? = nil
local burglaryBodyLbl: TextLabel? = nil

-- Referensi isi MorningReliefDialog (ucapan lega karakter saat pagi pintu lupa ditutup & aman)
local reliefSpeakerLbl: TextLabel? = nil
local reliefBodyLbl: TextLabel? = nil

-- Referensi VFX Ngantuk & Transisi Tidur (di PPOB_NightEffectsGui, ScreenInsets = None)
local tiredVignetteRoot: Frame? = nil
local eyelidTop: Frame? = nil
local eyelidBottom: Frame? = nil
local sleepFadeFrame: Frame? = nil
local sleepFadeTitle: TextLabel? = nil
local sleepFadeSub: TextLabel? = nil

local doorAnimTokens: { [number]: number } = {}
local sleepFadeToken = 0
local drowsyLoopRunning = false
local savedTouchControls: boolean? = nil
local nightSounds: { [string]: Sound } = {}

local function isReducedMotion(): boolean
	return GuiService.ReducedMotionEnabled or ClientState.getState().settings.lowGraphics == true
end

local function ensureSound(name: string, assetId: string, volume: number, speed: number): Sound?
	local existing = nightSounds[name]
	if existing and existing.Parent then
		return existing
	end
	local folder = SoundService:FindFirstChild("PPOB_Audio") or SoundService
	local s = Instance.new("Sound")
	s.Name = "Night_" .. name
	s.SoundId = assetId
	s.Volume = volume
	s.PlaybackSpeed = speed
	local master = SoundService:FindFirstChild("Master")
	local sfxGroup = master and master:FindFirstChild("SFX")
	if sfxGroup and sfxGroup:IsA("SoundGroup") then
		s.SoundGroup = sfxGroup
	end
	s.Parent = folder
	nightSounds[name] = s
	return s
end

local function playNightSfx(name: string, assetId: string, volume: number, speed: number)
	if AudioController.isSfxMuted() then
		return
	end
	pcall(function()
		local snd = ensureSound(name, assetId, volume, speed)
		if snd then
			snd.TimePosition = 0
			snd:Play()
		end
	end)
end

local function applyClientWalkSpeed()
	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum.WalkSpeed = if state.tiredLevel > 0
			then NightConfig.Tired.TiredWalkSpeed
			else NightConfig.Tired.NormalWalkSpeed
	end
end

-- =============================================================================
-- 1. ANIMASI HALUS ROLLING DOOR (SELURUH 6 PLOT RADIAL) + SUARA LOGAM
-- =============================================================================

local function animateRollingDoorVisual(plotIndex: number, targetClosed: boolean, durationSec: number)
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot_" .. tostring(plotIndex))
	if not plot then
		return
	end
	local pg = plot:FindFirstChild("PlotGround")
	local doorModel = plot:FindFirstChild("RollingDoorLoket")
	if not pg or not pg:IsA("BasePart") or not doorModel then
		return
	end

	local originCf = pg.CFrame
	local defaultOpenTopY = tonumber(doorModel:GetAttribute("OpenTopY")) or 10.0

	type AnimBayGroup = {
		openTopY: number,
		rotCf: CFrame,
		slats: { Part },
		bottomParts: { Part },
		padlocks: { Part },
		bottomClosedRef: number,
		bottomOpenRef: number,
	}

	local bayGroups: { AnimBayGroup } = {}
	local function collectBayGroup(container: Instance, bayOpenTopY: number, yawDeg: number)
		local curtain = container:FindFirstChild("TiraiRollingDoor")
		local bottomFolder = container:FindFirstChild("LisBawahRollingDoor")
		if not curtain or not bottomFolder then
			return
		end
		local slats: { Part } = {}
		for _, ch in ipairs(curtain:GetChildren()) do
			if ch:IsA("Part") then
				table.insert(slats, ch)
			end
		end
		local bottomParts: { Part } = {}
		local padlocks: { Part } = {}
		local bClosed = bayOpenTopY - 9.0
		local bOpen = bayOpenTopY - 0.28
		for _, ch in ipairs(bottomFolder:GetChildren()) do
			if ch:IsA("Part") then
				if ch.Name == "BalokLisBawah" then
					bClosed = tonumber(ch:GetAttribute("ClosedY")) or bClosed
					bOpen = tonumber(ch:GetAttribute("OpenY")) or bOpen
				end
				if ch.Name == "GembokKuningan" or ch.Name == "ShackleGembok" then
					table.insert(padlocks, ch)
				else
					table.insert(bottomParts, ch)
				end
			end
		end
		table.insert(bayGroups, {
			openTopY = bayOpenTopY,
			rotCf = CFrame.Angles(0, math.rad(yawDeg), 0),
			slats = slats,
			bottomParts = bottomParts,
			padlocks = padlocks,
			bottomClosedRef = bClosed,
			bottomOpenRef = bOpen,
		})
	end

	-- Kumpulkan seluruh bay aktif (BayDepanUtama, BaySampingKiri, BaySampingKanan / BayEkspansi*)
	for _, ch in ipairs(doorModel:GetChildren()) do
		if ch:IsA("Folder") and ch:GetAttribute("BayKey") ~= nil then
			if ch:GetAttribute("BayInstalled") ~= false then
				local bTop = tonumber(ch:GetAttribute("OpenTopY")) or defaultOpenTopY
				local bYaw = tonumber(ch:GetAttribute("LocalYawDeg")) or 0
				collectBayGroup(ch, bTop, bYaw)
			end
		end
	end
	-- Fallback kompatibilitas struktur lama satu pintu
	if #bayGroups == 0 then
		collectBayGroup(doorModel, defaultOpenTopY, 0)
	end
	if #bayGroups == 0 then
		return
	end

	-- Putar suara gesekan logam rolling door bila kamera/karakter cukup dekat (<= 75 stud)
	local cam = Workspace.CurrentCamera
	local doorPos = if doorModel:IsA("Model") then doorModel:GetPivot().Position else pg.Position
	local nearSound = (cam == nil) or ((cam.CFrame.Position - doorPos).Magnitude <= 75)
	if nearSound then
		playNightSfx("DoorRoll", NightConfig.Audio.RollingDoorRollId, 0.40, if targetClosed then 0.62 else 0.70)
	end

	doorAnimTokens[plotIndex] = (doorAnimTokens[plotIndex] or 0) + 1
	local myToken = doorAnimTokens[plotIndex]

	local function applyProgress(alpha: number)
		-- alpha = 0 -> TERBUKA penuh; alpha = 1 -> TERTUTUP penuh (serempak di seluruh bukaan depan & samping!)
		local showPadlock = targetClosed and alpha >= 0.98
		for _, grp in ipairs(bayGroups) do
			local travelY = (grp.bottomOpenRef - grp.bottomClosedRef) * (1 - alpha)
			local rotCf = grp.rotCf

			for _, bp in ipairs(grp.bottomParts) do
				local lx = tonumber(bp:GetAttribute("LocalX")) or 0
				local lz = tonumber(bp:GetAttribute("LocalZ")) or 0
				local cY = tonumber(bp:GetAttribute("ClosedY")) or grp.bottomClosedRef
				local oY = tonumber(bp:GetAttribute("OpenY")) or grp.bottomOpenRef
				local y = oY + (cY - oY) * alpha
				bp.CFrame = originCf * CFrame.new(lx, y, lz) * rotCf
				bp.Transparency = 0
			end

			for _, slat in ipairs(grp.slats) do
				local lx = tonumber(slat:GetAttribute("LocalX")) or 0
				local lz = tonumber(slat:GetAttribute("LocalZ")) or 0
				local cY = tonumber(slat:GetAttribute("ClosedY")) or (grp.openTopY - 1)
				local curY = math.min(grp.openTopY + 0.10, cY + travelY)
				local emerged = curY < (grp.openTopY - 0.08)
				slat.CFrame = originCf * CFrame.new(lx, curY, lz) * rotCf
				slat.Transparency = if emerged then 0 else 1
				local sg = slat:FindFirstChildOfClass("SurfaceGui")
				if sg then
					sg.Enabled = emerged and alpha > 0.72
				end
			end

			for _, pad in ipairs(grp.padlocks) do
				local lx = tonumber(pad:GetAttribute("LocalX")) or 0
				local lz = tonumber(pad:GetAttribute("LocalZ")) or 0
				local cY = tonumber(pad:GetAttribute("ClosedY")) or grp.bottomClosedRef
				pad.CFrame = originCf * CFrame.new(lx, cY, lz) * rotCf
				pad.Transparency = if showPadlock then 0 else 1
			end
		end
	end

	local dur = math.max(0.15, durationSec)
	if isReducedMotion() then
		applyProgress(if targetClosed then 1 else 0)
		if nearSound and targetClosed then
			playNightSfx("DoorLatch", NightConfig.Audio.RollingDoorLatchId, 0.42, 0.86)
		end
		return
	end

	local startAlpha = if targetClosed then 0 else 1
	local endAlpha = if targetClosed then 1 else 0
	local startAt = os.clock()

	-- Mulai dari pose awal pada frame pertama sebelum menimpakan interpolasi halus
	applyProgress(startAlpha)

	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		if doorAnimTokens[plotIndex] ~= myToken or not doorModel.Parent then
			if conn then
				conn:Disconnect()
			end
			return
		end
		local t = math.clamp((os.clock() - startAt) / dur, 0, 1)
		-- Smooth ease-out-in untuk rasa tirai besi berbobot
		local eased = if t < 0.5 then 2 * t * t else 1 - ((-2 * t + 2) ^ 2) / 2
		local alpha = startAlpha + (endAlpha - startAlpha) * eased
		applyProgress(alpha)

		if t >= 1 then
			if conn then
				conn:Disconnect()
			end
			if nearSound and targetClosed then
				playNightSfx("DoorLatch", NightConfig.Audio.RollingDoorLatchId, 0.44, 0.85)
			end
		end
	end)
end

-- =============================================================================
-- 2. EFEK VISUAL NGANTUK (VIGNETTE + KEDIP HALUS, HORMATI REDUCEDMOTION)
-- =============================================================================

local function setEyelidOpenAmount(closedFraction: number)
	if not eyelidTop or not eyelidBottom then
		return
	end
	local h = math.clamp(closedFraction, 0, 0.44)
	eyelidTop.Size = UDim2.fromScale(1, h)
	eyelidBottom.Size = UDim2.fromScale(1, h)
	eyelidBottom.Position = UDim2.fromScale(0, 1 - h)
	local vis = h > 0.004
	eyelidTop.Visible = vis
	eyelidBottom.Visible = vis
end

local function refreshTiredEffects()
	local isTired = state.tiredLevel > 0
	if tiredVignetteRoot then
		tiredVignetteRoot.Visible = isTired
	end
	if not isTired then
		setEyelidOpenAmount(0)
		return
	end
	if drowsyLoopRunning then
		return
	end
	drowsyLoopRunning = true

	task.spawn(function()
		while state.tiredLevel > 0 do
			if isReducedMotion() then
				-- Hormati ReducedMotion / lowGraphics: hanya vignette tepi statis lembut, 0 kedipan!
				setEyelidOpenAmount(0)
				task.wait(1.0)
				continue
			end

			-- Jeda alami antar kedipan mengantuk (4.5 - 6.5 dtk)
			task.wait(5.2)
			if state.tiredLevel <= 0 or isReducedMotion() then
				setEyelidOpenAmount(0)
				continue
			end

			-- Kedip berat singkat yang halus (0 -> 0.24 -> 0 dalam ~0.75 dtk, tidak menghalangi layar penuh)
			local steps = { 0.06, 0.14, 0.22, 0.24, 0.18, 0.10, 0.04, 0 }
			for _, frac in ipairs(steps) do
				if state.tiredLevel <= 0 or isReducedMotion() then
					break
				end
				setEyelidOpenAmount(frac)
				task.wait(0.08)
			end
			setEyelidOpenAmount(0)
		end
		setEyelidOpenAmount(0)
		drowsyLoopRunning = false
	end)
end

-- =============================================================================
-- 3. UI KONFIRMASI TIDUR, TRANSISI FADE PAGI, & LAPORAN KEMALINGAN
-- =============================================================================

local function syncTouchControlsForModal(isOpen: boolean)
	local hide = isOpen and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if hide and savedTouchControls == nil then
		savedTouchControls = GuiService.TouchControlsEnabled
		GuiService.TouchControlsEnabled = false
	elseif not hide and savedTouchControls ~= nil then
		GuiService.TouchControlsEnabled = savedTouchControls
		savedTouchControls = nil
	end
end

local function setCardButtonsModal(card: Frame?, enabled: boolean)
	if not card then
		return
	end
	for _, desc in ipairs(card:GetDescendants()) do
		if desc:IsA("GuiButton") then
			desc.Modal = enabled
		end
	end
end

local function setBackdropOpen(isOpen: boolean)
	if modalBackdrop then
		modalBackdrop.Visible = isOpen
		modalBackdrop.Modal = isOpen
	end
end

local function updateBackdropVisibility()
	local sleepOpen = sleepConfirmCard ~= nil and Theme.showing(sleepConfirmCard)
	local burglaryOpen = burglaryCard ~= nil and Theme.showing(burglaryCard)
	local reliefOpen = morningReliefCard ~= nil and Theme.showing(morningReliefCard)
	local centerOpen = sleepOpen or burglaryOpen
	setBackdropOpen(centerOpen)
	setCardButtonsModal(sleepConfirmCard, sleepOpen)
	setCardButtonsModal(burglaryCard, burglaryOpen)
	setCardButtonsModal(morningReliefCard, reliefOpen)
	syncTouchControlsForModal(centerOpen or reliefOpen)
end

local function closeNightModals()
	if sleepConfirmCard and Theme.showing(sleepConfirmCard) then
		Theme.dismiss(sleepConfirmCard)
	end
	if burglaryCard and Theme.showing(burglaryCard) then
		Theme.dismiss(burglaryCard)
	end
	if morningReliefCard and Theme.showing(morningReliefCard) then
		Theme.dismiss(morningReliefCard)
	end
	setCardButtonsModal(sleepConfirmCard, false)
	setCardButtonsModal(burglaryCard, false)
	setCardButtonsModal(morningReliefCard, false)
	setBackdropOpen(false)
	syncTouchControlsForModal(false)
	if GuiService.SelectedObject then
		GuiService.SelectedObject = nil
	end
end

function NightSecurityController.isModalOpen(): boolean
	return (sleepConfirmCard ~= nil and Theme.showing(sleepConfirmCard))
		or (burglaryCard ~= nil and Theme.showing(burglaryCard))
		or (morningReliefCard ~= nil and Theme.showing(morningReliefCard))
end

function NightSecurityController.closeAll()
	closeNightModals()
end

-- Dialog konfirmasi tidur sederhana & 100% netral anti-salah-pencet (tidak menyinggung rolling door!)
function NightSecurityController.openSleepConfirm(_unusedOverride: boolean?)
	if not sleepConfirmCard or not confirmTitleLbl or not confirmBodyLbl then
		return
	end
	if burglaryCard and Theme.showing(burglaryCard) then
		Theme.dismiss(burglaryCard)
	end
	if morningReliefCard and Theme.showing(morningReliefCard) then
		Theme.dismiss(morningReliefCard)
	end
	setCardButtonsModal(burglaryCard, false)
	setCardButtonsModal(morningReliefCard, false)

	confirmTitleLbl.Text = NightConfig.Copy.SleepConfirmTitle
	confirmBodyLbl.Text = NightConfig.Copy.SleepConfirmBody

	setBackdropOpen(true)
	syncTouchControlsForModal(true)
	Theme.present(sleepConfirmCard)
	setCardButtonsModal(sleepConfirmCard, true)
end

-- Dialog karakter pagi hari saat rolling door semalam lupa ditutup tetapi loket aman/beruntung
function NightSecurityController.openMorningReliefDialog(customLine: string?)
	if not morningReliefCard or not reliefBodyLbl then
		local fallback = customLine or NightConfig.Copy.LuckyOpenDoorToast
		HUDController.showToast("info", fallback)
		return
	end
	if sleepConfirmCard and Theme.showing(sleepConfirmCard) then
		Theme.dismiss(sleepConfirmCard)
	end
	if burglaryCard and Theme.showing(burglaryCard) then
		Theme.dismiss(burglaryCard)
	end
	setCardButtonsModal(sleepConfirmCard, false)
	setCardButtonsModal(burglaryCard, false)
	setBackdropOpen(false)

	if reliefSpeakerLbl then
		local speaker = if localPlayer.DisplayName ~= "" then localPlayer.DisplayName else "Kamu"
		reliefSpeakerLbl.Text = speaker .. " (Penjaga Loket)"
	end
	local lineText = if typeof(customLine) == "string" and customLine ~= ""
		then customLine
		else NightConfig.Copy.OpenDoorLuckyLines[1]
	reliefBodyLbl.Text = '"' .. lineText .. '"'

	playNightSfx("MorningWake", NightConfig.Audio.MorningWakeId, 0.34, 0.96)
	syncTouchControlsForModal(true)
	Theme.present(morningReliefCard)
	setCardButtonsModal(morningReliefCard, true)
end

local function showBurglaryReport(totalLost: number, cashLost: number, drawerLost: number, message: string)
	if not burglaryCard or not burglaryLossLbl or not burglaryBodyLbl then
		HUDController.showToast("error", message)
		return
	end
	if sleepConfirmCard and Theme.showing(sleepConfirmCard) then
		Theme.dismiss(sleepConfirmCard)
	end
	if morningReliefCard and Theme.showing(morningReliefCard) then
		Theme.dismiss(morningReliefCard)
	end
	setCardButtonsModal(sleepConfirmCard, false)
	setCardButtonsModal(morningReliefCard, false)

	burglaryLossLbl.Text = if totalLost > 0
		then ("UANG HILANG: " .. FormatUtil.formatRupiah(totalLost))
		else "LACI DIACAK-ACAK • UANG KOSONG"

	local detailParts: { string } = {}
	if cashLost > 0 then
		table.insert(detailParts, "Kas Komisi " .. FormatUtil.formatRupiah(cashLost))
	end
	if drawerLost > 0 then
		table.insert(detailParts, "Laci Tunai " .. FormatUtil.formatRupiah(drawerLost))
	end
	local breakdown = if #detailParts > 0 then (" (" .. table.concat(detailParts, ", ") .. ")") else ""

	burglaryBodyLbl.Text = string.format(
		"%s%s\n\nPintu ruko semalam belum digembok waktu ditinggal tidur. Pastikan semua rolling door tertutup rapat sebelum istirahat malam.",
		message,
		breakdown
	)

	playNightSfx("BurglaryAlert", NightConfig.Audio.BurglaryAlertId, 0.46, 1.0)
	setBackdropOpen(true)
	syncTouchControlsForModal(true)
	Theme.present(burglaryCard)
	setCardButtonsModal(burglaryCard, true)
end

local function playSleepTransition(sleepEvent: { [string]: any })
	closeNightModals()

	local fadeDur = tonumber(sleepEvent.fadeDurationSec) or NightConfig.Schedule.SoloSleepFadeSec
	local sleepType = tostring(sleepEvent.type or (if sleepEvent.burglarized == true then "burglary" elseif sleepEvent.rollingDoorClosed == true then "safe" else "open_door_lucky"))
	local burglarized = sleepType == "burglary" or sleepEvent.burglarized == true
	local isOpenDoorLucky = (not burglarized) and (sleepType == "open_door_lucky" or sleepEvent.doorWasOpen == true or sleepEvent.rollingDoorClosed == false)
	local clockAdvanced = sleepEvent.clockAdvanced == true
	local totalLost = math.floor(tonumber(sleepEvent.totalLost) or 0)
	local cashLost = math.floor(tonumber(sleepEvent.cashLost) or 0)
	local drawerLost = math.floor(tonumber(sleepEvent.drawerLost) or 0)
	local msg = tostring(sleepEvent.message or NightConfig.Copy.SafeMorningToast)
	local luckyLine = if typeof(sleepEvent.luckyLine) == "string" and sleepEvent.luckyLine ~= "" then sleepEvent.luckyLine else msg

	if not sleepFadeFrame or not sleepFadeTitle or not sleepFadeSub then
		if burglarized then
			showBurglaryReport(totalLost, cashLost, drawerLost, msg)
		elseif isOpenDoorLucky then
			NightSecurityController.openMorningReliefDialog(luckyLine)
		else
			HUDController.showToast("success", msg)
		end
		return
	end

	sleepFadeToken += 1
	local myToken = sleepFadeToken
	local fadeInSec = math.clamp(fadeDur * 0.28, 0.35, 0.85)
	local holdSec = math.clamp(fadeDur * 0.44, 0.70, 1.65)
	local fadeOutSec = math.clamp(fadeDur * 0.28, 0.35, 0.85)

	sleepFadeFrame.Visible = true
	sleepFadeTitle.Text = "Mematikan lampu dan beristirahat..."
	sleepFadeSub.Text = "Malam mulai larut di Kampung Harapan..."

	local reduced = isReducedMotion()
	if reduced then
		sleepFadeFrame.BackgroundTransparency = 0.06
		sleepFadeTitle.TextTransparency = 0
		sleepFadeSub.TextTransparency = 0
	else
		sleepFadeFrame.BackgroundTransparency = 1
		sleepFadeTitle.TextTransparency = 1
		sleepFadeSub.TextTransparency = 1
		TweenService:Create(sleepFadeFrame, TweenInfo.new(fadeInSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.04 }):Play()
		TweenService:Create(sleepFadeTitle, TweenInfo.new(fadeInSec), { TextTransparency = 0 }):Play()
		TweenService:Create(sleepFadeSub, TweenInfo.new(fadeInSec), { TextTransparency = 0 }):Play()
	end

	task.spawn(function()
		task.wait(fadeInSec + holdSec * 0.55)
		if sleepFadeToken ~= myToken then
			return
		end

		if sleepFadeTitle and sleepFadeSub then
			if burglarized then
				sleepFadeTitle.Text = "Terdengar suara berisik dari arah depan ruko..."
				sleepFadeSub.Text = "Mengecek laci dan meja kasir..."
			elseif clockAdvanced then
				sleepFadeTitle.Text = "Pagi di Kampung Harapan"
				sleepFadeSub.Text = "Badan sudah segar. Siap menyalakan komputer dan buka loket."
			else
				sleepFadeTitle.Text = "Selesai Beristirahat"
				sleepFadeSub.Text = "Badan sudah segar kembali. Siap buka layanan lagi."
			end
		end

		task.wait(holdSec * 0.45)
		if sleepFadeToken ~= myToken then
			return
		end

		if sleepFadeFrame and sleepFadeTitle and sleepFadeSub then
			if reduced then
				sleepFadeFrame.Visible = false
			else
				local tw = TweenService:Create(sleepFadeFrame, TweenInfo.new(fadeOutSec, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
				TweenService:Create(sleepFadeTitle, TweenInfo.new(fadeOutSec * 0.8), { TextTransparency = 1 }):Play()
				TweenService:Create(sleepFadeSub, TweenInfo.new(fadeOutSec * 0.8), { TextTransparency = 1 }):Play()
				tw:Play()
				tw.Completed:Wait()
				if sleepFadeToken == myToken and sleepFadeFrame then
					sleepFadeFrame.Visible = false
				end
			end
		end

		if sleepFadeToken ~= myToken then
			return
		end
		if burglarized then
			showBurglaryReport(totalLost, cashLost, drawerLost, msg)
		elseif isOpenDoorLucky then
			NightSecurityController.openMorningReliefDialog(luckyLine)
		else
			playNightSfx("MorningWake", NightConfig.Audio.MorningWakeId, 0.36, 1.0)
			HUDController.showToast("success", msg)
		end
	end)
end

-- =============================================================================
-- 4. PEMBANGUNAN UI (HORMATI SAFE INSETS & MOBILE 685x338!)
-- =============================================================================

local function buildEffectsGui(playerGui: PlayerGui)
	local old = playerGui:FindFirstChild("PPOB_NightEffectsGui")
	if old then
		old:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "PPOB_NightEffectsGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 35
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	effectsGui = gui

	-- 1. Vignette mengantuk 4 sisi lembut (tidak memblokir sentuhan & tidak memburamkan tengah layar)
	local vigRoot = Instance.new("Frame")
	vigRoot.Name = "TiredVignetteRoot"
	vigRoot.Size = UDim2.fromScale(1, 1)
	vigRoot.BackgroundTransparency = 1
	vigRoot.Visible = false
	vigRoot.Parent = gui
	tiredVignetteRoot = vigRoot

	local vigColor = Color3.fromRGB(16, 20, 42)
	local function addEdgeBand(name: string, pos: UDim2, size: UDim2, rot: number)
		local f = Instance.new("Frame")
		f.Name = name
		f.Position = pos
		f.Size = size
		f.BackgroundColor3 = vigColor
		f.BackgroundTransparency = 0
		f.BorderSizePixel = 0
		f.Parent = vigRoot

		local g = Instance.new("UIGradient")
		g.Rotation = rot
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.32),
			NumberSequenceKeypoint.new(0.55, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
	end

	addEdgeBand("VignetteTop", UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.16), 90)
	addEdgeBand("VignetteBottom", UDim2.fromScale(0, 0.84), UDim2.fromScale(1, 0.16), -90)
	addEdgeBand("VignetteLeft", UDim2.fromScale(0, 0), UDim2.fromScale(0.11, 1), 0)
	addEdgeBand("VignetteRight", UDim2.fromScale(0.89, 0), UDim2.fromScale(0.11, 1), 180)

	local lidTop = Instance.new("Frame")
	lidTop.Name = "EyelidTop"
	lidTop.Position = UDim2.fromScale(0, 0)
	lidTop.Size = UDim2.fromScale(1, 0)
	lidTop.BackgroundColor3 = Color3.fromRGB(10, 12, 24)
	lidTop.BackgroundTransparency = 0.22
	lidTop.BorderSizePixel = 0
	lidTop.Visible = false
	lidTop.Parent = vigRoot
	eyelidTop = lidTop

	local lidBot = Instance.new("Frame")
	lidBot.Name = "EyelidBottom"
	lidBot.Position = UDim2.fromScale(0, 1)
	lidBot.Size = UDim2.fromScale(1, 0)
	lidBot.BackgroundColor3 = Color3.fromRGB(10, 12, 24)
	lidBot.BackgroundTransparency = 0.22
	lidBot.BorderSizePixel = 0
	lidBot.Visible = false
	lidBot.Parent = vigRoot
	eyelidBottom = lidBot

	-- 2. Layar transisi tidur malam -> pagi
	local fade = Instance.new("Frame")
	fade.Name = "SleepFadeOverlay"
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundColor3 = Color3.fromRGB(10, 14, 28)
	fade.BackgroundTransparency = 1
	fade.BorderSizePixel = 0
	fade.Visible = false
	fade.ZIndex = 10
	fade.Parent = gui
	sleepFadeFrame = fade

	local fTitle = Instance.new("TextLabel")
	fTitle.Name = "SleepFadeTitle"
	fTitle.AnchorPoint = Vector2.new(0.5, 0.5)
	fTitle.Position = UDim2.fromScale(0.5, 0.45)
	fTitle.Size = UDim2.fromScale(0.82, 0.11)
	fTitle.BackgroundTransparency = 1
	fTitle.Font = F.Heading
	fTitle.TextColor3 = Color3.fromRGB(255, 248, 224)
	fTitle.TextScaled = true
	fTitle.AutoLocalize = false
	fTitle.Text = "Mematikan lampu dan beristirahat..."
	fTitle.Parent = fade
	sleepFadeTitle = fTitle

	local fSub = Instance.new("TextLabel")
	fSub.Name = "SleepFadeSub"
	fSub.AnchorPoint = Vector2.new(0.5, 0.5)
	fSub.Position = UDim2.fromScale(0.5, 0.56)
	fSub.Size = UDim2.fromScale(0.76, 0.065)
	fSub.BackgroundTransparency = 1
	fSub.Font = F.SemiBold
	fSub.TextColor3 = Color3.fromRGB(224, 214, 184)
	fSub.TextScaled = true
	fSub.AutoLocalize = false
	fSub.Text = ""
	fSub.Parent = fade
	sleepFadeSub = fSub
end

local function buildNightModals(mainGui: ScreenGui)
	local root = mainGui:FindFirstChild("HUDRoot") or mainGui

	local oldShade = root:FindFirstChild("NightModalBackdrop")
	if oldShade then
		oldShade:Destroy()
	end
	local oldConfirm = root:FindFirstChild("SleepConfirmCard")
	if oldConfirm then
		oldConfirm:Destroy()
	end
	local oldReport = root:FindFirstChild("BurglaryReportCard")
	if oldReport then
		oldReport:Destroy()
	end
	local oldRelief = root:FindFirstChild("MorningReliefDialog")
	if oldRelief then
		oldRelief:Destroy()
	end

	local backdrop = Instance.new("ImageButton")
	backdrop.Name = "NightModalBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = C.OverlayBackdrop
	backdrop.BackgroundTransparency = 0.52
	backdrop.BorderSizePixel = 0
	backdrop.Image = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.Active = true
	backdrop.Modal = false
	backdrop.Visible = false
	backdrop.ZIndex = 30
	backdrop.Parent = root
	modalBackdrop = backdrop

	-- 1. Dialog Konfirmasi Tidur Netral Anti-Salah-Pencet (396x188, 100% netral tidak menyinggung rolling door!)
	local card = Instance.new("Frame")
	card.Name = "SleepConfirmCard"
	card.Size = UDim2.fromOffset(396, 188)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.BackgroundColor3 = C.Surface
	card.BorderSizePixel = 0
	card.Active = true
	card.Visible = false
	card.ZIndex = 34
	card.Parent = root
	Theme.addCorner(card, 14)
	Theme.addStroke(card, C.TextMain, 2)
	Theme.attachModalScale(card, { baseWidth = 396, baseHeight = 188 })
	sleepConfirmCard = card

	local hdr = Instance.new("Frame")
	hdr.Name = "Header"
	hdr.Size = UDim2.new(1, 0, 0, 46)
	hdr.BackgroundColor3 = C.PrimaryDark
	hdr.BorderSizePixel = 0
	hdr.Parent = card
	Theme.addCorner(hdr, 12)

	local hdrTitle = Instance.new("TextLabel")
	hdrTitle.Name = "Title"
	hdrTitle.Position = UDim2.fromOffset(14, 4)
	hdrTitle.Size = UDim2.new(1, -64, 1, -8)
	hdrTitle.BackgroundTransparency = 1
	hdrTitle.Font = F.Heading
	hdrTitle.TextSize = 18
	hdrTitle.TextColor3 = C.TextInverse
	hdrTitle.TextXAlignment = Enum.TextXAlignment.Left
	hdrTitle.AutoLocalize = false
	hdrTitle.Text = NightConfig.Copy.SleepConfirmTitle
	hdrTitle.Parent = hdr
	confirmTitleLbl = hdrTitle

	local closeBtn = Theme.createButton({
		Name = "CloseSleepConfirmBtn",
		Text = "X",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -45, 0, 1),
		BgColor = C.OverlayBackdrop,
		TextColor = C.TextInverse,
		Radius = 9,
		Parent = hdr,
	})
	closeBtn.Activated:Connect(function()
		closeNightModals()
	end)

	local body = Instance.new("TextLabel")
	body.Name = "BodyText"
	body.Position = UDim2.fromOffset(18, 60)
	body.Size = UDim2.new(1, -36, 0, 56)
	body.BackgroundTransparency = 1
	body.Font = F.SemiBold
	body.TextSize = 17
	body.TextColor3 = C.TextMain
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Center
	body.TextYAlignment = Enum.TextYAlignment.Center
	body.AutoLocalize = false
	body.Text = NightConfig.Copy.SleepConfirmBody
	body.Parent = card
	confirmBodyLbl = body

	local btnStayAwake = Theme.createButton({
		Name = "SleepStayAwakeBtn",
		Text = NightConfig.Copy.SleepConfirmStayAwakeBtn,
		Size = UDim2.new(0.45, 0, 0, 48),
		Position = UDim2.new(0.04, 0, 1, -60),
		BgColor = C.SurfaceSubtle,
		TextColor = C.TextMain,
		TextSize = 15,
		Radius = 10,
		Parent = card,
	})
	Theme.addStroke(btnStayAwake, C.TextMain, 1.5)

	local btnSleepNow = Theme.createButton({
		Name = "SleepNowBtn",
		Text = NightConfig.Copy.SleepConfirmSleepBtn,
		Size = UDim2.new(0.45, 0, 0, 48),
		Position = UDim2.new(0.51, 0, 1, -60),
		BgColor = C.Primary,
		TextColor = C.TextInverse,
		TextSize = 15,
		Radius = 10,
		Parent = card,
	})
	Theme.addStroke(btnSleepNow, C.TextMain, 1.5)

	btnStayAwake.Activated:Connect(function()
		closeNightModals()
	end)

	btnSleepNow.Activated:Connect(function()
		closeNightModals()
		ClientState.fireServer(RemotesContract.ClientToServer.RequestNightAction, {
			action = "sleep",
		})
	end)

	-- 1B. Panel Dialog Bawah Ucapan Lega Karakter Pagi Hari (saat pintu lupa ditutup & aman)
	local rCard = Instance.new("Frame")
	rCard.Name = "MorningReliefDialog"
	rCard.Size = UDim2.fromOffset(540, 148)
	rCard.AnchorPoint = Vector2.new(0.5, 1)
	rCard.Position = UDim2.new(0.5, 0, 1, -14)
	rCard.BackgroundColor3 = C.Surface
	rCard.BorderSizePixel = 0
	rCard.Active = true
	rCard.Visible = false
	rCard.ZIndex = 35
	rCard.Parent = root
	Theme.addCorner(rCard, 14)
	Theme.addStroke(rCard, C.PrimaryDark, 2.5)
	Theme.attachModalScale(rCard, { baseWidth = 540, baseHeight = 148 })
	morningReliefCard = rCard

	local rTag = Instance.new("Frame")
	rTag.Name = "SpeakerTag"
	rTag.Position = UDim2.fromOffset(16, -15)
	rTag.Size = UDim2.fromOffset(230, 30)
	rTag.BackgroundColor3 = C.PrimaryDark
	rTag.BorderSizePixel = 0
	rTag.ZIndex = 36
	rTag.Parent = rCard
	Theme.addCorner(rTag, 8)
	Theme.addStroke(rTag, C.SurfaceWhite, 1.5)

	local rSpeaker = Instance.new("TextLabel")
	rSpeaker.Name = "SpeakerLabel"
	rSpeaker.Size = UDim2.new(1, -16, 1, 0)
	rSpeaker.Position = UDim2.fromOffset(8, 0)
	rSpeaker.BackgroundTransparency = 1
	rSpeaker.Font = F.Heading
	rSpeaker.TextSize = 14
	rSpeaker.TextColor3 = C.TextInverse
	rSpeaker.TextXAlignment = Enum.TextXAlignment.Left
	rSpeaker.AutoLocalize = false
	rSpeaker.Text = "Kamu (Penjaga Loket)"
	rSpeaker.Parent = rTag
	reliefSpeakerLbl = rSpeaker

	local rBody = Instance.new("TextLabel")
	rBody.Name = "ReliefText"
	rBody.Position = UDim2.fromOffset(18, 22)
	rBody.Size = UDim2.new(1, -36, 0, 68)
	rBody.BackgroundTransparency = 1
	rBody.Font = F.SemiBold
	rBody.TextSize = 16
	rBody.TextColor3 = C.TextMain
	rBody.TextWrapped = true
	rBody.TextXAlignment = Enum.TextXAlignment.Left
	rBody.TextYAlignment = Enum.TextYAlignment.Top
	rBody.AutoLocalize = false
	rBody.Text = ""
	rBody.Parent = rCard
	reliefBodyLbl = rBody

	local rAck = Theme.createButton({
		Name = "MorningReliefAckBtn",
		Text = "Syukurlah...",
		Size = UDim2.fromOffset(148, 44),
		Position = UDim2.new(1, -164, 1, -52),
		BgColor = C.Primary,
		TextColor = C.TextInverse,
		TextSize = 15,
		Radius = 10,
		Parent = rCard,
	})
	Theme.addStroke(rAck, C.TextMain, 1.5)
	rAck.Activated:Connect(function()
		closeNightModals()
	end)

	-- 2. Kartu Laporan Pagi Kemalingan (456x264)
	local bCard = Instance.new("Frame")
	bCard.Name = "BurglaryReportCard"
	bCard.Size = UDim2.fromOffset(456, 264)
	bCard.AnchorPoint = Vector2.new(0.5, 0.5)
	bCard.Position = UDim2.fromScale(0.5, 0.5)
	bCard.BackgroundColor3 = C.DangerSoft
	bCard.BorderSizePixel = 0
	bCard.Active = true
	bCard.Visible = false
	bCard.ZIndex = 35
	bCard.Parent = root
	Theme.addCorner(bCard, 14)
	Theme.addStroke(bCard, C.Danger, 2.5)
	Theme.attachModalScale(bCard, { baseWidth = 456, baseHeight = 264 })
	burglaryCard = bCard

	local bHdr = Instance.new("Frame")
	bHdr.Size = UDim2.new(1, 0, 0, 48)
	bHdr.BackgroundColor3 = C.Danger
	bHdr.BorderSizePixel = 0
	bHdr.Parent = bCard
	Theme.addCorner(bHdr, 12)

	local bTitle = Instance.new("TextLabel")
	bTitle.Position = UDim2.fromOffset(14, 4)
	bTitle.Size = UDim2.new(1, -28, 1, -8)
	bTitle.BackgroundTransparency = 1
	bTitle.Font = F.Heading
	bTitle.TextSize = 18
	bTitle.TextColor3 = C.TextInverse
	bTitle.TextXAlignment = Enum.TextXAlignment.Left
	bTitle.AutoLocalize = false
	bTitle.Text = NightConfig.Copy.BurglaryReportTitle
	bTitle.Parent = bHdr

	local bLoss = Instance.new("TextLabel")
	bLoss.Name = "LossBadge"
	bLoss.Position = UDim2.fromOffset(16, 58)
	bLoss.Size = UDim2.new(1, -32, 0, 36)
	bLoss.BackgroundColor3 = C.SurfaceWhite
	bLoss.Font = F.Heading
	bLoss.TextSize = 19
	bLoss.TextColor3 = C.Danger
	bLoss.AutoLocalize = false
	bLoss.Text = "UANG HILANG: Rp0"
	bLoss.Parent = bCard
	Theme.addCorner(bLoss, 8)
	Theme.addStroke(bLoss, C.Danger, 1.5)
	burglaryLossLbl = bLoss

	local bBody = Instance.new("TextLabel")
	bBody.Name = "ReportBody"
	bBody.Position = UDim2.fromOffset(16, 102)
	bBody.Size = UDim2.new(1, -32, 0, 96)
	bBody.BackgroundTransparency = 1
	bBody.Font = F.SemiBold
	bBody.TextSize = 15
	bBody.TextColor3 = C.TextMain
	bBody.TextWrapped = true
	bBody.TextXAlignment = Enum.TextXAlignment.Left
	bBody.TextYAlignment = Enum.TextYAlignment.Top
	bBody.AutoLocalize = false
	bBody.Text = ""
	bBody.Parent = bCard
	burglaryBodyLbl = bBody

	local bOk = Theme.createButton({
		Name = "BurglaryAckBtn",
		Text = "Mengerti, Cek Loket",
		Size = UDim2.new(1, -32, 0, 48),
		Position = UDim2.new(0, 16, 1, -58),
		BgColor = C.Danger,
		TextColor = C.TextInverse,
		TextSize = 16,
		Radius = 10,
		Parent = bCard,
	})
	Theme.addStroke(bOk, C.TextMain, 1.5)
	bOk.Activated:Connect(function()
		closeNightModals()
	end)
	setCardButtonsModal(sleepConfirmCard, false)
	setCardButtonsModal(morningReliefCard, false)
	setCardButtonsModal(burglaryCard, false)
end

-- =============================================================================
-- 5. KONEKSI ATM_BankKampung & REMOTES
-- =============================================================================

local function openATMDepositModal()
	local uiFolder = script.Parent:FindFirstChild("UI")
	local modalMod = uiFolder and uiFolder:FindFirstChild("DepositBankModal")
	if modalMod and modalMod:IsA("ModuleScript") then
		local ok, depositModal = pcall(require, modalMod)
		if ok and typeof(depositModal) == "table" and typeof(depositModal.open) == "function" then
			if typeof(depositModal.isVisible) == "function" and depositModal.isVisible() then
				return
			end
			depositModal.open("atm")
			return
		end
	end
	HUDController.showToast("info", "ATM Bank Kampung Harapan siap digunakan untuk setor deposit!")
end

local function handleDepositEventVisual(packet: any)
	if typeof(packet) ~= "table" then
		return
	end
	local atmModel = Workspace:FindFirstChild("ATM_BankKampung", true)
	if not atmModel then
		return
	end
	local scr = atmModel:FindFirstChild("LayarStatusATM", true)
	local led = atmModel:FindFirstChild("LEDStatusATM", true)
	if not scr or not scr:IsA("BasePart") then
		return
	end
	local sg = scr:FindFirstChild("ATMScreenGui")
	local bg = sg and sg:FindFirstChild("ScreenBg")
	local footer = bg and bg:FindFirstChild("FooterText")

	if packet.status == "ATM_ERROR" then
		if footer and footer:IsA("TextLabel") then
			footer.Text = "UANG AMAN • KE TELLER"
		end
		if led and led:IsA("BasePart") and not isReducedMotion() then
			-- Kedipan lampu LED merah singkat sebagai umpan balik lokal ATM gangguan E-91
			task.spawn(function()
				for i = 1, 6 do
					if not led.Parent or atmModel:GetAttribute("ATMStatus") ~= "ERROR" then
						break
					end
					led.Color = if i % 2 == 1
						then NightConfig.Palette.ATMScreenErrorPill
						else Color3.fromRGB(110, 26, 24)
					task.wait(0.28)
				end
				if led.Parent and atmModel:GetAttribute("ATMStatus") == "ERROR" then
					led.Color = NightConfig.Palette.ATMScreenErrorPill
				end
			end)
		end
	end
end

local NIGHT_PROMPT_NAMES: { [string]: boolean } = {
	RollingDoorPrompt = true,
	KasurPrompt = true,
	ATMDepositPrompt = true,
}

local function isTouchInputPreferred(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
		or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
end

local function syncNightPromptsClickable()
	local allowClick = isTouchInputPreferred()
	local plots = Workspace:FindFirstChild("Plots")
	if plots then
		for _, plot in ipairs(plots:GetChildren()) do
			local door = plot:FindFirstChild("RollingDoorLoket")
			local dp = door and door:FindFirstChild("RollingDoorPrompt", true)
			if dp and dp:IsA("ProximityPrompt") then
				dp.ClickablePrompt = allowClick
			end
			local bed = plot:FindFirstChild("KasurLoket")
			local bp = bed and bed:FindFirstChild("KasurPrompt", true)
			if bp and bp:IsA("ProximityPrompt") then
				bp.ClickablePrompt = allowClick
			end
		end
	end
	local atm = Workspace:FindFirstChild("ATM_BankKampung", true)
	local ap = atm and atm:FindFirstChild("ATMDepositPrompt", true)
	if ap and ap:IsA("ProximityPrompt") then
		ap.ClickablePrompt = allowClick
	end
end

function NightSecurityController.getState(): NightClientState
	return table.clone(state)
end

function NightSecurityController.init(mainGui: ScreenGui)
	if initialized then
		return
	end
	initialized = true

	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
	buildEffectsGui(playerGui)
	buildNightModals(mainGui)

	-- Baca atribut awal TiredLevel + pantau perubahan real-time
	local initialTired = tonumber(localPlayer:GetAttribute("TiredLevel")) or 0
	state.tiredLevel = if initialTired > 0 then 1 else 0
	applyClientWalkSpeed()
	refreshTiredEffects()

	localPlayer:GetAttributeChangedSignal("TiredLevel"):Connect(function()
		local raw = tonumber(localPlayer:GetAttribute("TiredLevel")) or 0
		state.tiredLevel = if raw > 0 then 1 else 0
		applyClientWalkSpeed()
		refreshTiredEffects()
	end)

	localPlayer.CharacterAdded:Connect(function()
		task.defer(applyClientWalkSpeed)
	end)

	-- Animasi Rolling Door untuk seluruh plot via FXTrigger
	ClientState.onFX(function(packet)
		if packet.kind == "rolling_door_toggle" then
			local pIdx = tonumber(packet.plotIndex)
			local payload = packet.payload
			if pIdx and typeof(payload) == "table" then
				local closed = payload.closed == true
				local dur = tonumber(payload.duration) or NightConfig.Security.RollingDoorAnimSec
				if pIdx == ClientState.getMyPlotIndex() then
					state.rollingDoorClosed = closed
				end
				animateRollingDoorVisual(pIdx, closed, dur)
			end
		end
	end)

	-- Sinkron ClickablePrompt adaptif: true di HP touch-only (wajib agar tombol sentuh muncul), false di desktop agar klik tidak tertelan
	syncNightPromptsClickable()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(syncNightPromptsClickable)
	UserInputService.LastInputTypeChanged:Connect(syncNightPromptsClickable)
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
		if NIGHT_PROMPT_NAMES[prompt.Name] then
			prompt.ClickablePrompt = (inputType == Enum.ProximityPromptInputType.Touch) or isTouchInputPreferred()
		end
	end)

	-- Prompt ATM_BankKampung & umpan balik klik RollingDoor / Kasur
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, triggerPlayer: Player)
		if triggerPlayer ~= localPlayer then
			return
		end
		if prompt.Name == "ATMDepositPrompt" then
			AudioController.play("sfx_ui_click")
			openATMDepositModal()
		elseif prompt.Name == "RollingDoorPrompt" or prompt.Name == "KasurPrompt" then
			AudioController.play("sfx_ui_click")
		end
	end)

	-- Tutup dialog malam lewat Gamepad B / Esc
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape then
			if NightSecurityController.isModalOpen() then
				closeNightModals()
			end
		end
	end)

	-- Hubungkan RemoteEvent NightStateSync & DepositEvent
	local remotes = ReplicatedStorage:FindFirstChild(RemotesContract.FolderName)
	if remotes then
		local nightSync = remotes:FindFirstChild(RemotesContract.ServerToClient.NightStateSync)
		if nightSync and nightSync:IsA("RemoteEvent") then
			nightSync.OnClientEvent:Connect(function(payload: any)
				if typeof(payload) ~= "table" then
					return
				end
				if typeof(payload.plotIndex) == "number" then
					state.plotIndex = payload.plotIndex
				end
				if typeof(payload.rollingDoorClosed) == "boolean" then
					state.rollingDoorClosed = payload.rollingDoorClosed
				end
				if typeof(payload.tiredLevel) == "number" then
					state.tiredLevel = if payload.tiredLevel > 0 then 1 else 0
					applyClientWalkSpeed()
					refreshTiredEffects()
				end
				if typeof(payload.canSleepNow) == "boolean" then
					state.canSleepNow = payload.canSleepNow
				end
				if typeof(payload.dayIndex) == "number" then
					state.dayIndex = payload.dayIndex
				end
				if typeof(payload.clockTime) == "number" then
					state.clockTime = payload.clockTime
				end
				if typeof(payload.lastBurglaryLoss) == "number" then
					state.lastBurglaryLoss = payload.lastBurglaryLoss
				end
				if typeof(payload.totalNightsSlept) == "number" then
					state.totalNightsSlept = payload.totalNightsSlept
				end

				local sleepEv = payload.sleepEvent
				if typeof(sleepEv) == "table" then
					if sleepEv.status == "PROMPT_SLEEP_UI" then
						NightSecurityController.openSleepConfirm()
					elseif sleepEv.status == "COMPLETED" then
						playSleepTransition(sleepEv)
					end
				end
				updateBackdropVisibility()
			end)
		end

		local depositEv = remotes:FindFirstChild(RemotesContract.ServerToClient.DepositEvent)
		if depositEv and depositEv:IsA("RemoteEvent") then
			depositEv.OnClientEvent:Connect(handleDepositEventVisual)
		end
	end

	-- Minta sinkronisasi state malam awal
	task.defer(function()
		ClientState.fireServer(RemotesContract.ClientToServer.RequestNightAction, {
			action = "sync",
		})
	end)
end

return NightSecurityController
