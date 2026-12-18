--!strict
-- Poster sablon dan nat ubin lokal. Satu SurfaceGui per bidang, ukuran tetap dalam piksel cetak.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Ink = require(script.Parent.UI.LoketIcons)
local InteriorLoket = {}
local rgb = Color3.fromRGB
local xy = UDim2.fromOffset
local jade = rgb(9, 87, 62)
local fern = rgb(16, 135, 94)
local paper = rgb(255, 246, 210)
local gold = rgb(255, 208, 58)
local oxide = rgb(194, 52, 30)
local ink = rgb(24, 54, 53)
local blue = rgb(29, 106, 159)
local started = false
local surfaces: { [BasePart]: boolean } = {}

local function block(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, turn: number?): Frame
	local item = Instance.new("Frame")
	item.Position, item.Size = xy(x, y), xy(w, h)
	item.BorderSizePixel = 0
	item.BackgroundColor3 = color
	item.Rotation = turn or 0
	item.Parent = parent
	return item
end

local function disc(parent: Instance, x: number, y: number, d: number, color: Color3): Frame
	local item = block(parent, x, y, d, d, color)
	local curve = Instance.new("UICorner")
	curve.CornerRadius = UDim.new(0.5, 0)
	curve.Parent = item
	return item
end

local function title(parent: Instance, text: string, x: number, y: number, w: number, h: number, color: Color3)
	local label = Instance.new("TextLabel")
	label.Position, label.Size = xy(x, y), xy(w, h)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.AutoLocalize = false
	label.Parent = parent
	return label
end

local function badge(parent: Frame, x: number, name: string, tint: Color3)
	local item = disc(parent, x - 43, 167, 86, tint)
	if name == "PULSA" then
		for i = 0, 3 do
			block(item, 17 + i * 14, 50 - i * 10, 10, 12 + i * 10, paper)
		end
	elseif name == "LISTRIK" then
		disc(item, 23, 12, 40, paper)
		block(item, 32, 41, 22, 15, gold)
		block(item, 32, 59, 22, 5, paper)
		block(item, 37, 67, 12, 4, paper)
	elseif name == "AIR" then
		disc(item, 20, 27, 46, paper)
		block(item, 27, 18, 32, 32, paper, 45)
		disc(item, 28, 40, 22, blue)
		disc(item, 33, 34, 22, paper)
	elseif name == "IURAN" then
		-- Hati putih di bidang merah bata.
		disc(item, 13, 19, 35, paper)
		disc(item, 38, 19, 35, paper)
		block(item, 26, 29, 34, 34, paper, 45)
	else
		Ink.draw(item, "saldo", 67, UDim2.fromScale(0.5, 0.5))
	end
	title(parent, name, x - 85, 254, 170, 39, ink)
end

local function poster(canvas: SurfaceGui)
	canvas.Face = Enum.NormalId.Front
	canvas.CanvasSize = Vector2.new(1008, 384)
	canvas.MaxDistance = 82
	canvas.LightInfluence = 0.37
	for _, item in canvas:GetChildren() do
		if item:IsA("GuiObject") then
			item.Visible = false
		end
	end
	local print = block(canvas, 0, 0, 1008, 384, jade)
	print.Name = "SablonLoket"
	block(print, 8, 8, 992, 368, paper)
	block(print, 15, 15, 978, 134, jade)
	block(print, 15, 137, 978, 10, gold)
	Ink.draw(print, "toko", 122, xy(96, 73))
	title(print, "LOKET PEMBAYARAN", 165, 28, 675, 99, ink)
	title(print, "LOKET PEMBAYARAN", 161, 23, 675, 99, gold)
	local seal = disc(print, 867, 20, 112, gold)
	seal.Rotation = -8
	disc(seal, 5, 5, 102, oxide)
	title(seal, "RW", 22, 14, 68, 29, paper)
	title(seal, "02", 13, 38, 86, 56, paper)
	badge(print, 112, "PULSA", jade)
	badge(print, 308, "LISTRIK", oxide)
	badge(print, 504, "AIR", blue)
	badge(print, 700, "IURAN", oxide)
	badge(print, 896, "DOMPET", fern)
	for i = 1, 4 do
		block(print, i * 196 + 13, 176, 3, 106, rgb(208, 193, 153))
	end
	block(print, 15, 305, 978, 62, oxide)
	title(print, "CEK NOMOR DULU    •    SIMPAN STRUKNYA, YA!", 54, 312, 900, 46, paper)
	for _, x in { 31, 964 } do
		for _, y in { 29, 343 } do
			disc(print, x, y, 11, rgb(221, 215, 180))
		end
	end
end

local function tiles(canvas: SurfaceGui, size: Vector3)
	canvas.Face = Enum.NormalId.Top
	local w, h = math.round(size.X * 24), math.round(size.Z * 24)
	canvas.CanvasSize = Vector2.new(w, h)
	canvas.MaxDistance = 65
	canvas.LightInfluence = 1
	local grid = block(canvas, 0, 0, w, h, paper)
	grid.Name = "NatUbin"
	grid.BackgroundTransparency = 1
	local grout = rgb(94, 76, 54)
	local nx, ny = math.round(w / 72), math.round(h / 72)
	for col = 1, nx - 1 do
		local x = math.round(w * col / nx)
		block(grid, x, 0, 2, h, grout).BackgroundTransparency = 0.62
		block(grid, x + 2, 0, 1, h, paper).BackgroundTransparency = 0.46
	end
	for row = 1, ny - 1 do
		local y = math.round(h * row / ny)
		block(grid, 0, y, w, 2, grout).BackgroundTransparency = 0.62
		block(grid, 0, y + 2, w, 1, paper).BackgroundTransparency = 0.46
	end
	-- Lis tipis hijau dengan tegel wajik di empat sudut, satu ubin dari dinding.
	local dx, dy = math.round(w / nx), math.round(h / ny)
	for _, x in { dx, w - dx } do
		block(grid, x - 2, dy, 5, h - 2 * dy, jade).BackgroundTransparency = 0.42
	end
	for _, y in { dy, h - dy } do
		block(grid, dx, y - 2, w - 2 * dx, 5, jade).BackgroundTransparency = 0.42
		for _, x in { dx, w - dx } do
			block(grid, x - 10, y - 10, 20, 20, jade, 45)
			block(grid, x - 5, y - 5, 10, 10, gold, 45)
		end
	end
end

local function decorate(p: BasePart)
	local old = p:FindFirstChildOfClass("SurfaceGui")
	local gui = old or Instance.new("SurfaceGui")
	if gui:FindFirstChild("NatUbin") or gui:FindFirstChild("SablonLoket") then
		return
	end
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.AlwaysOnTop = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Active = false
	if p.Name == "PosterLayananResmi" then
		poster(gui)
	else
		tiles(gui, p.Size)
	end
	if not old then
		gui.Name = "CetakLokal"
		gui.Parent = p
	end
end

local function add(d: Instance)
	if d.Name == "PosterLayananResmi" or d.Name == "LantaiKeramikUtama" then
		if d:IsA("BasePart") then
			surfaces[d] = true
		end
	elseif d:IsA("SurfaceGui") and d.Name ~= "CetakLokal" then
		local p = d.Parent
		if p and p.Name == "PosterLayananResmi" and p:IsA("BasePart") then
			-- Saat server baru mengirim GUI aslinya, gunakan itu saja.
			local localGui = p:FindFirstChild("CetakLokal")
			if localGui then
				localGui:Destroy()
			end
			surfaces[p] = true
		end
	end
end

function InteriorLoket.init()
	if started then
		return
	end
	started = true
	task.defer(function()
		local plots = Workspace:WaitForChild("Plots", 25)
		if not plots then
			return
		end
		plots.DescendantAdded:Connect(add)
		plots.DescendantRemoving:Connect(function(d)
			if d:IsA("BasePart") then
				surfaces[d] = nil
			end
		end)
		for _, d in plots:GetDescendants() do
			add(d)
		end
		local nextScan = 0
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			local camera = Workspace.CurrentCamera
			if now >= nextScan and camera then
				nextScan = now + 0.35
				for part in surfaces do
					if (part.Position - camera.CFrame.Position).Magnitude < 95 then
						decorate(part)
						surfaces[part] = nil
					end
				end
			end
		end)
	end)
end

return InteriorLoket
