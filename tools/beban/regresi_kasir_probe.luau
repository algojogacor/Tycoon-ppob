--!strict
-- tools/beban/regresi_kasir_probe.luau
-- Jalankan di konteks Client saat uji regresi alur kasir.
-- Mengembalikan status kamera/duduk/SeatWeld/tahap kasir, teks monitor/laci/printer,
-- dan koordinat klik layar (WorldToScreenPoint, sudah bebas GuiInset) untuk user_mouse_input.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local player = assert(Players.LocalPlayer, "[regresi_kasir_probe] Wajib di Client!")
local gui = player:WaitForChild("PlayerGui", 5) :: PlayerGui
local cam = assert(Workspace.CurrentCamera, "[regresi_kasir_probe] CurrentCamera nil")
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

-- 1. Proyeksikan semua tombol SurfaceGui 3D yang aktif memakai WorldToScreenPoint (koordinat pas untuk user_mouse_input)
local buttons3D: { [string]: any } = {}
local texts3D: { [string]: string } = {}
for _, g in ipairs(gui:GetDescendants()) do
	local surf = g:FindFirstAncestorOfClass("SurfaceGui")
	if not surf or not surf.Enabled then
		continue
	end
	if g:IsA("TextLabel") and isGuiVisible(g, surf) then
		if g.Name == "InputIdpel" or g.Name == "IdpelTail4" or g.Name == "Status" or g.Name == "Tagihan" or g.Name == "Total" or g.Name == "BakiNilai" or g.Name == "KembalianNilai" or g.Name == "BadgeLembar" then
			texts3D[surf.Name .. "." .. g.Name] = g.Text
		end
	elseif g:IsA("GuiButton") and isGuiVisible(g, surf) then
		local adornee = surf.Adornee
		if adornee and adornee:IsA("BasePart") and surf.Face == Enum.NormalId.Back then
			local function projScreen(pos: Vector2)
				local x = pos.X / surf.CanvasSize.X - 0.5
				local y = 0.5 - pos.Y / surf.CanvasSize.Y
				local world = adornee.CFrame:PointToWorldSpace(Vector3.new(x * adornee.Size.X, y * adornee.Size.Y, adornee.Size.Z * 0.5))
				return cam:WorldToScreenPoint(world)
			end
			local center, onScreen = projScreen(g.AbsolutePosition + g.AbsoluteSize * 0.5)
			if onScreen then
				local lo = projScreen(g.AbsolutePosition)
				local hi = projScreen(g.AbsolutePosition + g.AbsoluteSize)
				buttons3D[g.Name] = {
					clickX = math.round(center.X),
					clickY = math.round(center.Y),
					width = math.round(math.abs(hi.X - lo.X)),
					height = math.round(math.abs(hi.Y - lo.Y)),
					text = if g:IsA("TextButton") then g.Text else "",
				}
			end
		end
	end
end

-- 2. Tombol 2D kasir/HUD penting (koordinat layar langsung: AbsolutePosition + Size/2, tanpa menambah inset ganda)
local buttons2D: { [string]: any } = {}
for _, g in ipairs(gui:GetDescendants()) do
	if g:IsA("GuiButton") and (g.Name == "ServeBtn" or g.Name == "BerdiriBtn" or g.Name == "LayaniLagiBtn" or g.Name == "SettingsBtn" or g.Name == "StandUpBtn") then
		local sg = g:FindFirstAncestorOfClass("ScreenGui")
		if sg and sg.Enabled and isGuiVisible(g, sg) and g.AbsoluteSize.X > 4 and g.AbsoluteSize.Y > 4 then
			local pos = g.AbsolutePosition
			local sz = g.AbsoluteSize
			buttons2D[g.Name] = {
				clickX = math.round(pos.X + sz.X * 0.5),
				clickY = math.round(pos.Y + sz.Y * 0.5),
				viewportX = math.round(pos.X + sz.X * 0.5),
				viewportY = math.round(pos.Y + sz.Y * 0.5 + inset.Y),
				width = math.round(sz.X),
				height = math.round(sz.Y),
				text = if g:IsA("TextButton") then g.Text else "",
			}
		end
	end
end

local char = player.Character
local hum = char and char:FindFirstChildOfClass("Humanoid")
local seatPart = hum and hum.SeatPart

return HttpService:JSONEncode({
	phase = player:GetAttribute("KasirTahap"),
	reducedMotion = player:GetAttribute("KasirTanpaGerak") == true,
	sit = if hum then hum.Sit else false,
	seatName = if seatPart then seatPart.Name else nil,
	seatPath = if seatPart then seatPart:GetFullName() else nil,
	cameraType = cam.CameraType.Name,
	viewport = string.format("%dx%d", math.floor(cam.ViewportSize.X), math.floor(cam.ViewportSize.Y)),
	guiInsetY = math.round(inset.Y),
	texts3D = texts3D,
	buttons3D = buttons3D,
	buttons2D = buttons2D,
})
