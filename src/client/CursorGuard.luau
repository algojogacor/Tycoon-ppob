--!strict
-- CursorGuard.luau
-- Pengaman terpusat kursor mouse & kamera bebas nyangkut untuk PC dan HP:
--   1. Satu sumber kebenaran apakah UI interaktif sedang terbuka (termasuk CashierView, seluruh modal Theme,
--      BugReportUI, BukuManualUI, PhoneChatUI, NightSecurity, StoryUI, dan SapaWarga).
--   2. Saat UI terbuka: menjaga MouseBehavior = Default, MouseIconEnabled = true, dan Modal unlocker aktif.
--   3. Saat free roaming: otomatis memulihkan jika MouseBehavior terkunci atau MouseIconEnabled mati
--      tanpa alasan (bukan first-person zoom <= 1.25, bukan Shift-Lock CameraRelative, bukan tahan RMB),
--      serta memulihkan CameraType Scriptable/Fixed yang tertinggal bila tidak ada pemilik kamera aktif.
--   4. Jalan keluar manual: tombol "Bebaskan Kursor (F8)" di menu Kelola Loket & pintasan F8.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CursorGuard = {}

local player = Players.LocalPlayer
local initialized = false
local uiCheckers: { [string]: () -> boolean } = {}
local cameraOwners: { [string]: () -> boolean } = {}
local unlockerGui: ScreenGui? = nil
local unlockerBtn: ImageButton? = nil
local toastCallback: ((string) -> ())? = nil
local forceReleaseCameraCallback: (() -> ())? = nil

local badCursorSince: number? = nil
local stuckCameraSince: number? = nil
local autoRecoverCount = 0
local lastManualRecoverAt = 0
local manualFreeCursor = false

local function isInFirstPersonZoom(): boolean
	local cam = Workspace.CurrentCamera
	local char = player.Character
	if not cam or not char then
		return false
	end
	local head = char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return false
	end
	return (cam.CFrame.Position - head.Position).Magnitude <= 1.25
end

local function isShiftLockActive(): boolean
	local ok, rotType = pcall(function()
		local ugs = UserSettings():GetService("UserGameSettings")
		return ugs.RotationType
	end)
	return ok and rotType == Enum.RotationType.CameraRelative
end

function CursorGuard.registerUiChecker(name: string, fn: () -> boolean)
	uiCheckers[name] = fn
end

function CursorGuard.registerCameraOwner(name: string, fn: () -> boolean)
	cameraOwners[name] = fn
end

function CursorGuard.setToastCallback(cb: (string) -> ())
	toastCallback = cb
end

function CursorGuard.setForceReleaseCameraCallback(cb: () -> ())
	forceReleaseCameraCallback = cb
end

function CursorGuard.isAnyInteractiveUIOpen(): boolean
	for _, checker in pairs(uiCheckers) do
		local ok, res = pcall(checker)
		if ok and res == true then
			return true
		end
	end
	return false
end

function CursorGuard.isAnyCameraOwnerActive(): boolean
	for _, owner in pairs(cameraOwners) do
		local ok, res = pcall(owner)
		if ok and res == true then
			return true
		end
	end
	return false
end

function CursorGuard.unlockNow()
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	if not UserInputService.MouseIconEnabled then
		UserInputService.MouseIconEnabled = true
	end
end

function CursorGuard.getDiagnostics(): { [string]: any }
	local cam = Workspace.CurrentCamera
	return {
		anyUiOpen = CursorGuard.isAnyInteractiveUIOpen(),
		anyCameraOwner = CursorGuard.isAnyCameraOwnerActive(),
		manualFreeCursor = manualFreeCursor,
		mouseBehavior = tostring(UserInputService.MouseBehavior),
		mouseIconEnabled = UserInputService.MouseIconEnabled,
		cameraType = if cam then tostring(cam.CameraType) else "nil",
		autoRecoverCount = autoRecoverCount,
	}
end

local function isStuckCameraType(camType: Enum.CameraType): boolean
	return camType == Enum.CameraType.Scriptable or camType == Enum.CameraType.Fixed
end

local function releaseStuckCameraIfUnowned()
	if CursorGuard.isAnyCameraOwnerActive() then
		return
	end
	if forceReleaseCameraCallback then
		pcall(forceReleaseCameraCallback)
	end
	local cam = Workspace.CurrentCamera
	if cam and isStuckCameraType(cam.CameraType) then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
		cam.FieldOfView = 70
		cam.CameraType = Enum.CameraType.Custom
	end
end

function CursorGuard.isManualFreeCursor(): boolean
	return manualFreeCursor
end

function CursorGuard.toggleManualFreeCursor(silent: boolean?): boolean
	local now = os.clock()
	if not silent and (now - lastManualRecoverAt) < 0.22 then
		return manualFreeCursor
	end
	lastManualRecoverAt = now
	manualFreeCursor = not manualFreeCursor
	player:SetAttribute("ManualFreeCursor", manualFreeCursor)
	badCursorSince = nil
	stuckCameraSince = nil

	local freeActive = CursorGuard.isAnyInteractiveUIOpen() or manualFreeCursor
	if unlockerBtn then
		unlockerBtn.Modal = freeActive
		unlockerBtn.Visible = freeActive
	end

	if manualFreeCursor then
		CursorGuard.unlockNow()
		releaseStuckCameraIfUnowned()
		if not silent and toastCallback then
			pcall(toastCallback, "Kursor bebas aktif (tekan F8 untuk kunci lagi).")
		end
	else
		if freeActive then
			CursorGuard.unlockNow()
		end
		if not silent and toastCallback then
			pcall(toastCallback, "Kursor kembali normal.")
		end
	end

	return manualFreeCursor
end

function CursorGuard.forceRecover(silent: boolean?)
	local now = os.clock()
	if not silent and (now - lastManualRecoverAt) < 0.35 then
		return
	end
	lastManualRecoverAt = now

	badCursorSince = nil
	stuckCameraSince = nil
	CursorGuard.unlockNow()

	local freeActive = CursorGuard.isAnyInteractiveUIOpen() or manualFreeCursor
	if unlockerBtn then
		unlockerBtn.Modal = freeActive
		unlockerBtn.Visible = freeActive
	end

	-- Lepaskan kamera Scriptable yang nyangkut bila tidak ada pemilik kamera aktif.
	releaseStuckCameraIfUnowned()

	if not silent and toastCallback then
		pcall(toastCallback, "Kursor dan kamera sudah dipulihkan.")
	end
end

function CursorGuard.init()
	if initialized then
		return
	end
	initialized = true
	player:SetAttribute("ManualFreeCursor", false)

	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local existing = pg:FindFirstChild("PPOB_CursorGuard")
	if existing and existing:IsA("ScreenGui") then
		existing:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PPOB_CursorGuard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1
	gui.Enabled = true
	gui.Parent = pg
	unlockerGui = gui

	local btn = Instance.new("ImageButton")
	btn.Name = "CursorModalUnlocker"
	btn.Size = UDim2.fromOffset(0, 0)
	btn.Position = UDim2.fromOffset(0, 0)
	btn.BackgroundTransparency = 1
	btn.ImageTransparency = 1
	btn.Image = ""
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Active = false
	btn.Selectable = false
	btn.Modal = false
	btn.Visible = false
	btn.Parent = gui
	unlockerBtn = btn

	UserInputService.InputBegan:Connect(function(input: InputObject, _processed: boolean)
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.F8 then
			CursorGuard.toggleManualFreeCursor(false)
		end
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local anyUi = CursorGuard.isAnyInteractiveUIOpen()
		local freeActive = anyUi or manualFreeCursor

		if unlockerBtn then
			if unlockerBtn.Modal ~= freeActive or unlockerBtn.Visible ~= freeActive then
				unlockerBtn.Modal = freeActive
				unlockerBtn.Visible = freeActive
			end
		end

		if freeActive then
			badCursorSince = nil
			CursorGuard.unlockNow()
		else
			-- Free roaming: periksa apakah kursor terkunci tanpa alasan yang sah
			local beh = UserInputService.MouseBehavior
			local iconOk = UserInputService.MouseIconEnabled
			local rmbHeld = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			local firstPerson = isInFirstPersonZoom()
			local shiftLock = isShiftLockActive()

			local badIcon = (not iconOk) and (not firstPerson)
			local badLockPos = (beh == Enum.MouseBehavior.LockCurrentPosition) and (not rmbHeld)
			local badLockCenter = (beh == Enum.MouseBehavior.LockCenter) and (not firstPerson) and (not shiftLock)

			if badIcon or badLockPos or badLockCenter then
				if not badCursorSince then
					badCursorSince = now
				elseif (now - badCursorSince) >= 0.2 then
					badCursorSince = nil
					autoRecoverCount += 1
					CursorGuard.unlockNow()
				end
			else
				badCursorSince = nil
			end
		end

		-- Periksa kamera Scriptable/Fixed tertinggal tanpa pemilik sah (tetap berjalan saat UI terbuka)
		local cam = Workspace.CurrentCamera
		if cam and isStuckCameraType(cam.CameraType) and not CursorGuard.isAnyCameraOwnerActive() then
			if not stuckCameraSince then
				stuckCameraSince = now
			elseif (now - stuckCameraSince) >= 0.20 then
				stuckCameraSince = nil
				autoRecoverCount += 1
				releaseStuckCameraIfUnowned()
				CursorGuard.unlockNow()
			end
		else
			stuckCameraSince = nil
		end
	end)
end

return CursorGuard
