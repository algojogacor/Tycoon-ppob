--!strict
-- Ilustrasi 24 unit. Bentuk, palet dan detail digambar lokal, tanpa ID gambar.
local Ink = {}
local dark = Color3.fromHex("103F36")
local yellow = Color3.fromHex("FFCC38")
local red = Color3.fromHex("D95132")
local ivory = Color3.fromHex("FFF9DF")
local teal = Color3.fromHex("26AD82")

function Ink.draw(parent: GuiObject, name: string, size: number, center: UDim2): Frame
	local icon = Instance.new("Frame")
	icon.Name = "Ink_" .. name
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromOffset(size, size)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = center

	local function box(x: number, y: number, w: number, h: number, col: Color3, r: number?, rot: number?)
		local f = Instance.new("Frame")
		f.Name = "Ink"
		f.Size = UDim2.fromScale(w / 24, h / 24)
		f.Position = UDim2.fromScale(x / 24, y / 24)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = col
		f.Rotation = rot or 0
		if r then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(r / math.min(w, h), 0)
			corner.Parent = f
		end
		f.Parent = icon
	end

	if name == "toko" then
		box(3, 5, 18, 17, dark, 2)
		box(5, 10, 14, 10, ivory)
		box(7, 12, 5, 8, teal)
		box(14, 12, 4, 4, dark)
		box(1, 3, 22, 8, dark, 2)
		for i = 0, 4 do
			box(2 + 4 * i, 4, 4, 6, if i % 2 == 0 then red else ivory, 1)
		end
	elseif name == "misi" then
		box(3, 2, 18, 21, dark, 3)
		box(5, 4, 14, 17, ivory, 1)
		box(8, 0, 8, 6, dark, 2)
		box(9, 1, 6, 3, yellow, 1)
		for _, y in { 9, 15 } do
			box(7, y, 3, 3, teal, 1)
			box(11, y, 6, 2, dark, 1)
		end
	elseif name == "kasir" then
		box(5, 2, 14, 8, dark, 2)
		box(7, 4, 10, 4, teal, 1)
		box(1, 9, 22, 13, dark, 3)
		box(3, 11, 18, 5, ivory, 1)
		for i = 0, 3 do
			box(5 + 4 * i, 12, 2, 3, dark)
		end
		box(8, 18, 8, 2, yellow, 1)
	elseif name == "saldo" then
		box(3, 4, 16, 11, ivory, 2, -12)
		box(1, 7, 21, 15, yellow, 3)
		box(1, 9, 21, 2, Color3.fromHex("DF8E26"))
		box(13, 12, 10, 7, dark, 2)
		box(15, 14, 3, 3, ivory, 2)
	elseif name == "atur" then
		for i = 0, 2 do
			local x = if i == 1 then 13 else 5
			box(2, 4 + i * 7, 20, 2, dark, 1)
			box(x, 2 + i * 7, 6, 6, dark, 3)
			box(x + 2, 4 + i * 7, 2, 2, yellow, 1)
		end
	elseif name == "jam" then
		box(1, 1, 22, 22, yellow, 11)
		box(3, 3, 18, 18, ivory, 9)
		box(11, 5, 2, 8, dark, 1)
		box(11, 12, 6, 2, dark, 1, 24)
	elseif name == "arah" then
		box(5, 8, 14, 12, dark, 1, 45)
		box(3, 1, 18, 18, dark, 9)
		box(6, 4, 12, 12, ivory, 6)
		box(9, 7, 6, 6, red, 3)
	elseif name == "panah" then
		box(9.5, 4, 5, 19, dark, 2)
		box(0.7, 5.6, 15, 5, dark, 2, -45)
		box(8.3, 5.6, 15, 5, dark, 2, 45)
	elseif name == "sapa" then
		box(5, 13, 7, 7, dark, 1, 45)
		box(1, 2, 22, 16, dark, 5)
		box(3, 4, 18, 12, yellow, 3)
		for i = 0, 2 do
			box(6 + 5 * i, 8.5, 2.5, 3, dark, 1)
		end
	elseif name == "tutup" then
		box(1, 10.5, 22, 3, ivory, 1.5, 45)
		box(1, 10.5, 22, 3, ivory, 1.5, -45)
	elseif name == "tulis" then
		box(1, 11, 19, 5, yellow, 1, -45)
		box(14, 4, 7, 5, ivory, 1, -45)
		box(3, 21, 18, 2, ivory)
	elseif name == "daya" then
		box(3, 4, 18, 18, teal, 9)
		box(6, 7, 12, 12, dark, 6)
		box(9, 2, 6, 8, dark)
		box(10.5, 2, 3, 10, ivory, 1.5)
	elseif name == "printer" then
		box(6, 2, 12, 6, ivory, 1)
		box(2, 7, 20, 10, dark, 2.5)
		box(17, 9, 3, 3, teal, 1.5)
		box(6, 14, 12, 8, ivory, 1)
		box(8, 17, 8, 2, dark, 1)
	elseif name == "kunci" then
		box(6, 2, 12, 11, teal, 6)
		box(9, 5, 6, 6, dark, 3)
		box(4, 10, 16, 12, yellow, 2.5)
		box(10.5, 14, 3, 4.5, dark, 1)
	end
	icon.Parent = parent
	return icon
end

return Ink
