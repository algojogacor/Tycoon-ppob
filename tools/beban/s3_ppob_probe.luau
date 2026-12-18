--!strict
-- tools/beban/s3_ppob_probe.luau
-- Probe Client universal untuk studio-3 (Fase 3).
-- Melaporkan status kamera/duduk/SeatWeld/tahap kasir, semua tombol SurfaceGui 3D (MejaPC/NusaBayar/Laci/Printer)
-- dan tombol 2D (HUD/DepositBankModal/WargaChat) dalam koordinat WorldToScreenPoint (siap untuk user_mouse_input).

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local player = assert(Players.LocalPlayer, "[s3_ppob_probe] Wajib di konteks Client!")
local gui = player:WaitForChild("PlayerGui", 5) :: PlayerGui
local cam = assert(Workspace.CurrentCamera, "[s3_ppob_probe] CurrentCamera nil")
local inset = GuiService:GetGuiInset()

local function isGuiVisible(obj: Instance?, stopAt: Instance): boolean
	local cur = obj
	while cur and cur ~= stopAt do
		if cur:IsA("GuiObject") and (not cur.Visible or not cur.Interactable) then
			return false
		end
		cur = cur.Parent
	end
	return true
end

local function projectSurfacePoint(surf: SurfaceGui, adornee: BasePart, pos: Vector2)
	local x = pos.X / math.max(1, surf.CanvasSize.X) - 0.5
	local y = 0.5 - pos.Y / math.max(1, surf.CanvasSize.Y)
	local localVec: Vector3
	if surf.Face == Enum.NormalId.Back then
		localVec = Vector3.new(x * adornee.Size.X, y * adornee.Size.Y, adornee.Size.Z * 0.5)
	elseif surf.Face == Enum.NormalId.Front then
		localVec = Vector3.new(-x * adornee.Size.X, y * adornee.Size.Y, -adornee.Size.Z * 0.5)
	elseif surf.Face == Enum.NormalId.Top then
		localVec = Vector3.new(x * adornee.Size.X, adornee.Size.Y * 0.5, -y * adornee.Size.Z)
	else
		localVec = Vector3.new(x * adornee.Size.X, y * adornee.Size.Y, adornee.Size.Z * 0.5)
	end
	return cam:WorldToScreenPoint(adornee.CFrame:PointToWorldSpace(localVec))
end

local buttons3D: { [string]: any } = {}
local texts3D: { [string]: string } = {}
for _, g in ipairs(gui:GetDescendants()) do
	local surf = g:FindFirstAncestorOfClass("SurfaceGui")
	if not surf or not surf.Enabled then
		continue
	end
	local adornee = surf.Adornee
	if not (adornee and adornee:IsA("BasePart")) then
		continue
	end
	if g:IsA("TextLabel") and isGuiVisible(g, surf) and g.Text ~= "" then
		local n = g.Name
		if
			n == "SaldoDeposit"
			or n == "SaldoDepositNilai"
			or n == "Status"
			or n == "StatusInquiry"
			or n == "NamaPelanggan"
			or n == "NamaPelangganInquiry"
			or n == "StatusBaris"
			or n == "InputIdpel"
			or n == "BakiNilai"
			or n == "KembalianNilai"
			or n == "BadgeLembar"
			or n == "PowerCaption"
			or n == "SlipCatatan"
			or n == "ErrorBanner"
			or n == "RowStatus"
			or n == "TeksStatusCaptcha"
			or n == "GrandTotalText"
		then
			texts3D[surf.Name .. "." .. n] = string.sub(g.Text, 1, 100)
		end
	elseif (g:IsA("GuiButton") or g:IsA("TextBox")) and isGuiVisible(g, surf) then
		if g.AbsoluteSize.X > 2 and g.AbsoluteSize.Y > 2 then
			local center, onScreen = projectSurfacePoint(surf, adornee, g.AbsolutePosition + g.AbsoluteSize * 0.5)
			if onScreen then
				local lo = projectSurfacePoint(surf, adornee, g.AbsolutePosition)
				local hi = projectSurfacePoint(surf, adornee, g.AbsolutePosition + g.AbsoluteSize)
				buttons3D[g.Name] = {
					surf = surf.Name,
					cls = g.ClassName,
					active = surf.Active and g.Active,
					clickX = math.round(center.X),
					clickY = math.round(center.Y),
					width = math.round(math.abs(hi.X - lo.X)),
					height = math.round(math.abs(hi.Y - lo.Y)),
					text = if g:IsA("TextButton") or g:IsA("TextBox") then string.sub(g.Text, 1, 48) else "",
				}
			end
		end
	end
end

local buttons2D: { [string]: any } = {}
local texts2D: { [string]: string } = {}
for _, g in ipairs(gui:GetDescendants()) do
	if g:IsA("TextLabel") then
		local sg = g:FindFirstAncestorOfClass("ScreenGui")
		if sg and sg.Enabled and isGuiVisible(g, sg) and g.Text ~= "" then
			local nm = g.Name
			if nm == "StatusTitle" or nm == "StatusDesc" or nm == "BalanceValue" or nm == "ReceiptSummary" or nm == "ReplyText" then
				local key = (if g.Parent then g.Parent.Name .. "." else "") .. nm
				texts2D[key] = string.sub(g.Text, 1, 100)
			end
		end
	elseif g:IsA("GuiButton") then
		local sg = g:FindFirstAncestorOfClass("ScreenGui")
		if sg and sg.Enabled and isGuiVisible(g, sg) and g.AbsoluteSize.X > 4 and g.AbsoluteSize.Y > 4 then
			local nm = g.Name
			if
				nm == "ServeBtn"
				or nm == "QuickServeBtn"
				or nm == "BerdiriBtn"
				or nm == "LayaniLagiBtn"
				or nm == "DeskSwitchBtn"
				or nm == "BukuCatatanBtn"
				or nm == "LihatBerkasBtn"
				or nm == "TanyaPelangganBtn"
				or nm == "KembaliKePCBtn"
				or nm == "MintaUlangBtn"
				or nm == "CloseManualBtn"
				or nm == "TutupBukuBtn"
				or nm == "WargaChatBtn"
				or nm == "SelectOrderBtn"
				or nm == "PrintPhoneReceiptBtn"
				or nm == "SendReceiptPhotoBtn"
				or nm == "ClosePhoneBtn"
				or nm == "TabDepositATM"
				or nm == "TabDepositTeller"
				or nm == "ConfirmDepositBtn"
				or nm == "CancelDepositBtn"
				or nm == "CloseDepositModalBtn"
				or string.sub(nm, 1, 8) == "ChatRow_"
				or string.sub(nm, 1, 10) == "PresetDep_"
				or string.sub(nm, 1, 7) == "BabTab_"
			then
				local pos = g.AbsolutePosition
				local sz = g.AbsoluteSize
				buttons2D[nm] = {
					active = g.Active,
					clickX = math.round(pos.X + sz.X * 0.5),
					clickY = math.round(pos.Y + sz.Y * 0.5),
					width = math.round(sz.X),
					height = math.round(sz.Y),
					text = if g:IsA("TextButton") then string.sub(g.Text, 1, 48) else "",
				}
			end
		end
	end
end

local char = player.Character
local hum = char and char:FindFirstChildOfClass("Humanoid")
local seatPart = hum and hum.SeatPart

return HttpService:JSONEncode({
	phase = player:GetAttribute("KasirTahap"),
	phoneOrderId = player:GetAttribute("PhoneActiveOrderId"),
	phoneOrderStatus = player:GetAttribute("PhoneActiveOrderStatus"),
	tiredLevel = player:GetAttribute("TiredLevel"),
	sit = if hum then hum.Sit else false,
	seatName = if seatPart then seatPart.Name else nil,
	cameraType = cam.CameraType.Name,
	viewport = string.format("%dx%d", math.floor(cam.ViewportSize.X), math.floor(cam.ViewportSize.Y)),
	guiInsetY = math.round(inset.Y),
	texts3D = texts3D,
	texts2D = texts2D,
	buttons3D = buttons3D,
	buttons2D = buttons2D,
})
