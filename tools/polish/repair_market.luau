-- Jalankan di Edit pada place kampung lengkap. Setiap komponen dipindah dari koordinat
-- awalnya, termasuk barang yang disimpan terpisah oleh fix_03_lively_interiors.
-- Tidak menghapus, menggandakan, mengganti nama, atau memindah parent aset lama.
assert(not game:GetService("RunService"):IsRunning(), "Gunakan mode Edit")
local env = workspace.Map.Environment
local landmarks = env.LandmarksKampung
local pasar = landmarks.PasarRakyatKampungHarapan
local interior = env.HidupkanBangunan.Interior_PasarRakyat
local cart = landmarks.GerobakMieAyamKampung
local main = pasar.KiosPasarUtama_1
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local function yaw(deg) return A(0, math.rad(deg), 0) end
local floor = pasar.PlazaPasarRakyat
assert((floor.Position - V(115, 0.15, 102)).Magnitude < 0.02, "Layout pasar berbeda")

-- Sumbu lokal -Z selalu menghadap pembeli. Sisakan lorong dari gapura di X=108
-- dan ruang ngobrol Bu Ningsih / Bu Marni di X=81..84, Z=84.
local fronts = {
	{ "LapakSayurSegar", 104, 92, 97, 86.5, 0, "PenjualLapak_Sayur" },
	{ "LapakBuahLokal", 122, 92, 119, 86.5, 0, "PenjualLapak_Buah" },
	{ "LapakIkanLauk", 122, 106, 119, 103, 180 },
	{ "LapakBumbuDapur", 104, 106, 97, 103, 180 },
}
local tents = {
	{ "Buah", "MejaBuah1", 104, 113.5, CF(120, 0, 121) },
	{ "Sayur", "MejaSayur2", 84, 113.5, CF(87, 0, 121) },
	{ "Kerupuk", "MejaKelontong3", 139, 86, CF(144, 0, 87) * yaw(90) },
}
local staple = CF(141, 0, 115)
local extra = pasar:FindFirstChild("PengikatPasar")
assert(not extra or extra:GetAttribute("PolesPasar") == true, "Nama PengikatPasar telah dipakai")
local plan, additions, zones = {}, {}, {}
local zone

local function original(item)
	return item:GetAttribute("PasarCFrameAsal") or (if item:IsA("BasePart") then item.CFrame else item:GetPivot())
end
local function size(item)
	return item:GetAttribute("PasarUkuranAsal") or item.Size
end
local function place(item, cf, dim)
	assert(not plan[item], "Barang terdaftar dua kali " .. item:GetFullName())
	plan[item] = { cf = cf, size = dim, zone = zone }
end
local function detail(name, cf, dim, metal)
	table.insert(additions, { name = zone .. "_" .. name, cf = cf, size = dim, metal = metal, zone = zone })
end
local function person(name, cf)
	local model = interior[name]
	place(model, cf * CF(0, original(model).Y, 0))
end
local function lamp(name, frame, x, y, z, cable)
	local model = interior[name]
	local bulb = original(model.Bohlam)
	local target = frame * CF(x, y, z)
	for _, part in model:GetChildren() do
		if part.Name == "Kabel" then
			place(part, target * CF(0, 0.27 + cable / 2, 0) * A(0, 0, math.pi / 2), V(cable, 0.08, 0.08))
		elseif part.Name == "Kap" or part.Name == "Bohlam" then
			place(part, target * bulb:ToObjectSpace(original(part)))
		end
	end
end

-- Keranjang dan isinya masing-masing berupa enam Part sejajar di folder interior.
-- Gunakan koordinat resep aslinya agar karung/timbangan tetangga tidak tertarik.
local goods = interior:GetChildren()
local function pack(x, z, radius, names, dest, expected)
	local count = 0
	for _, item in goods do
		if names[item.Name] then
			local from = original(item)
			if math.abs(from.X - x) < radius and math.abs(from.Z - z) < radius then
				place(item, dest * CF(-x, 0, -z) * from)
				count += 1
			end
		end
	end
	assert(count == expected, string.format("%s di %.1f, %.1f berisi %d/%d barang", zone, x, z, count, expected))
end
local function basket(x, z, target)
	pack(x, z, 0.5, { Bakul=true, Buah_1=true, Buah_2=true, Buah_3=true, Buah_4=true, Buah_5=true }, target, 6)
end
local function sack(x, z, target)
	pack(x, z, 0.15, { Karung=true, StripKarung=true }, target, 2)
end
local function scale(x, z, dial, ceiling)
	local parts = { DialTimbangan=true, TaliTimbangan=true, BakiTimbangan=true }
	local found = 0
	for _, p in goods do
		if parts[p.Name] then
			local old = original(p)
			if math.abs(x - old.X) < 0.1 and math.abs(z - old.Z) < 0.1 then
				if p.Name == "TaliTimbangan" then
					local length = ceiling - dial.Y
					place(p, dial * CF(0, length / 2, 0) * old.Rotation, V(length, 0.08, 0.08))
				else
					place(p, dial * CF(0, if p.Name == "BakiTimbangan" then -1.05 else 0, 0) * old.Rotation)
				end
				found += 1
			end
		end
	end
	assert(found == 3, "Timbangan tidak lengkap " .. zone)
	detail("GantunganBaki", dial * CF(0, -0.65, 0), V(0.055, 0.77, 0.055), true)
end

for i, data in fronts do
	local name, ox, oz, x, z, deg, seller = table.unpack(data)
	zone = name
	local stall = pasar[name]
	local basis = CF(ox, 0, oz) * yaw(deg)
	local target = CF(x, 0, z) * yaw(deg)
	local tilt = math.rad(6)
	for _, p in stall:GetChildren() do
		if not p:IsA("BasePart") then continue end
		local rel = basis:ToObjectSpace(original(p))
		if p.Name == "TiangLapak" then
			local depth = if rel.Z < 0 then -2.94 else 4.75
			local height = 7.90 + (depth - 1) * math.tan(tilt)
			place(p, target * CF(rel.X, 0.30 + height / 2, depth), V(0.32, height, 0.32))
		elseif p.Name:match("^Terpal_%d+$") then
			place(p, target * CF(rel.X, 8.28, 1) * A(-tilt, 0, 0), V(2.3, 0.16, 8.7))
		elseif p.Name == "PapanLapak" then
			place(p, target * CF(0, 7.04, -3.25), V(9.25, 1.36, 0.16))
		elseif p.Name == "MejaLapak" then
			place(p, target * CF(0, 1.51, 0), V(10.5, 2.42, 4.2))
		elseif p.Name:match("^Peti_%d+$") then
			place(p, target * CF(rel.X, 3.045, 0), V(2.6, 0.65, 2.4))
		elseif p.Name:match("^IsiDagangan_%d+$") then
			place(p, target * CF(rel.X, 3.44, 0), V(2.2, 0.15, 2))
		end
	end
	detail("Palang", target * CF(0, 7.48, -3.02), V(10.32, 0.36, 0.30))
	place(interior["HargaLapak_" .. i], target * CF(0, 1.64, -2.17), V(7.8, 1.06, 0.1))
	for off = -3.2, 3.21, 3.2 do
		basket(ox + off, oz, CF(x + off, -0.41, z))
	end
	scale(ox + 3.8, oz, target * CF(4.03, 6.22, -0.8), 8.02)
	local dir = if deg == 0 then 1 else -1
	pack(ox - 2.6, oz + dir * 3.1, 0.1, { KursiPlastik=true }, CF(x - 3.42, 0, z + dir * 3.58), 1)
	if seller then person(seller, target * CF(0, 0, 3.65)) end
end

for i, data in tents do
	local role, tableName, ox, oz, target = table.unpack(data)
	zone = "KiosPasarLP_" .. i
	local stall = pasar[zone]
	local function mesh(prefix)
		for _, p in stall:GetDescendants() do
			if p:IsA("BasePart") and p.Name:sub(1, #prefix) == prefix then return p end
		end
		error("Mesh tidak ditemukan " .. prefix)
	end
	local frame, canopy = mesh("Pazar-Destek"), mesh("Pazar-Üst")
	local top = 9.12
	local cover = target * yaw(90)
	place(frame, cover * CF(0, (top + 0.3) / 2, 0), V(size(frame).X, top - 0.3, size(frame).Z))
	place(canopy, cover * CF(0, top - 0.58, 0))
	detail("Palang", target * CF(0, 7.80, -4.75), V(14.05, 0.36, 0.64))
	detail("Penggantung", target * CF(0, 7.65, -2.6), V(14.05, 0.22, 0.19))
	-- Meja kas kecil, kotak radio, bumbu dan tong adalah mesh terpisah.
	-- Perkecil tong lalu letakkan di baris belakang, bebas dari badan pedagang.
	local function stock(prefix, x, z, factor, extras)
		local p = mesh(prefix)
		local dim = size(p) * factor
		local ref = original(p)
		local dest = cover * CF(-z, 0.3 + dim.Y / 2, x)
		place(p, dest, dim)
		for _, child in extras or {} do
			local item = mesh(child)
			place(item, dest * ref:ToObjectSpace(original(item)))
		end
	end
	stock("Variller", 2.16, 3.32, 0.59)
	stock("Baharatlar", -4.12, 2.67, 0.68)
	stock("Kasalar", -5.45, -1.85, 1, { "Radyo" })
	stock("Sehpa", 5.39, -2.52, 1, { "Kavanoz Kağıdı", "Paralar" })
	local jar = assert(stall:FindFirstChild("Kavanoz", true))
	local stand = mesh("Sehpa")
	place(jar, plan[stand].cf * original(stand):ToObjectSpace(original(jar)))

	local side = i == 3
	local sign = interior["PapanKios" .. (if side then "Kelontong" else role)]
	place(sign, target * CF(0, 7.52, -5.15), V(11.9, 1.76, 0.16))
	place(interior[tableName], target * CF(0, 1.60, -2.90) * yaw(if side then -90 else 0))
	person("Pedagang_" .. role, target * CF(0, 0, -0.02))
	lamp("LampuKiosLP" .. i, target, 3.32, 6.62, -2.6, 0.72)
	if side then
		person("Pembeli_Pasar1", target * CF(0, 0, -6.42) * yaw(180))
		for _, itemZ in { 83.6, 85.4 } do
			pack(139, itemZ, 0.5, { KalengKerupuk=true, KacaKerupuk=true, TutupKerupuk=true },
				target * CF(-(itemZ - 86), 0, -2.9), 3)
		end
		basket(139, 88, target * CF(-2.1, 0, -2.9))
		sack(136.4, 83.2, target * CF(4.2, 0, -5.46) * yaw(-90))
		sack(136.4, 88.8, target * CF(-4.2, 0, -5.46) * yaw(-90))
	else
		for _, off in { -2.8, 0, 2.8 } do
			basket(ox + off, oz - 0.3, target * CF(off, 0, -2.95))
		end
		if i == 1 then
			basket(100.8, 111, target * CF(-3.7, 0, -5.50))
			scale(104, 113, target * CF(-3.42, 5.78, -2.6), 7.6)
		else
			sack(87.2, 111, target * CF(3.7, 0, -5.50))
		end
	end
end

-- Model impor menyimpan rotasi berbeda pada struktur dan properti lepasan.
-- Gunakan bibir meja depan untuk menentukan arah keseluruhan kios.
zone = main.Name
local ledge
for _, p in main:GetDescendants() do
	if p:IsA("BasePart") and math.abs(size(p).X - 13.19724) < 0.01 then ledge = p end
end
assert(ledge, "Bibir meja KiosPasarUtama tidak ditemukan")
local datum = original(ledge)
local transform = staple * yaw(180) * CF(0, datum.Y, 0) * datum:Inverse()
local sideTop
for _, p in main:GetDescendants() do
	if not p:IsA("BasePart") then continue end
	if p.Name == "Table" then
		sideTop = 0.30 + size(p).Y
		place(p, staple * CF(9.4, 0.30 + size(p).Y / 2, 2.04) * yaw(180))
	elseif p.Name == "CrateStack" then
		place(p, staple * CF(-2.39, 0.30 + size(p).Y / 2, 5.75))
	elseif p.Name == "CrateGeneric" then
		place(p, staple * CF(-8.64, 0.30 + size(p).Y / 2, 1.46))
	else
		place(p, transform * original(p))
	end
end
assert(sideTop, "Meja samping tidak ditemukan")
place(interior.PapanKiosSembako, staple * CF(0, 7.75, -1.39), V(11.8, 1.77, 0.18))
for _, x in { -4.82, 4.82 } do
	detail("Siku_" .. x, staple * CF(x, 8.4, -0.7), V(0.25, 0.26, 1.25))
end
place(interior.MejaSembako, staple * CF(0, 1.65, -1.88))
for _, p in goods do
	if p.Name:match("^Minyak_%d+$") or p.Name:match("^Telur_%d+$") then
		place(p, staple * CF(-132, 0, -107.88) * original(p))
	end
end
person("Pedagang_Sembako", staple * CF(0, 0, 2.15))
lamp("LampuKiosUtama", staple, 3.5, 7.13, 0, 0.94)
scale(132, 105.4, staple * CF(-3.96, 6.34, 0), 8.4)
for _, x in { 126.2, 128.4, 127.3 } do
	sack(x, 104.5, staple * CF(9.4, sideTop - 0.3, 1.3 + (x - 127.3)) * yaw(90))
end
sack(136.8, 104.5, staple * CF(-4.72, 0, -1.94))

zone = cart.Name
local pivot = original(cart)
place(cart, CF(86.4, pivot.Y, 76.1) * yaw(-9) * pivot.Rotation)

-- Semua pencocokan selesai sebelum menulis. Simpan posisi asal untuk pengulangan.
if not extra then
	extra = Instance.new("Folder")
	extra.Name = "PengikatPasar"
	extra:SetAttribute("PolesPasar", true)
	extra.Parent = pasar
end
for _, item in additions do
	local p = extra:FindFirstChild(item.name) or Instance.new("Part")
	p.Name = item.name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material = if item.metal then Enum.Material.Metal else Enum.Material.Wood
	p.Color = if item.metal then Color3.fromRGB(61, 69, 65) else Color3.fromRGB(123, 79, 46)
	p.Size, p.CFrame = item.size, item.cf
	p.Parent = extra
	zones[p] = item.zone
end

-- Papan yang diubah ukurannya saat masih ter-render di Studio dapat menyisakan
-- bidang teks lama di sudut. Atur ulang ukuran bidang dan kedua baris bersama.
local function printSign(board)
	local canvas = board:FindFirstChildOfClass("SurfaceGui")
	local panel = canvas and canvas:FindFirstChildOfClass("Frame")
	if not (canvas and panel) then return end
	local w, h = math.round(board.Size.X * 72), math.round(board.Size.Y * 72)
	canvas.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	canvas.CanvasSize = Vector2.new(w, h)
	panel.Position = UDim2.fromOffset(0, 0)
	panel.Size = UDim2.fromOffset(w, h)
	local second = panel:FindFirstChild("Subtitle")
	for _, line in panel:GetChildren() do
		if not line:IsA("TextLabel") then continue end
		local start, height = 0.08, 0.84
		if line == second then
			start, height = 0.63, 0.31
		elseif second then
			start, height = 0.06, 0.54
		end
		line.Position = UDim2.fromOffset(math.round(w * 0.03), math.round(h * start))
		line.Size = UDim2.fromOffset(math.round(w * 0.94), math.round(h * height))
		line.TextScaled = true
		line.TextXAlignment = Enum.TextXAlignment.Center
		line.TextYAlignment = Enum.TextYAlignment.Center
	end
end

for item, update in plan do
	if not item:GetAttribute("PasarCFrameAsal") then item:SetAttribute("PasarCFrameAsal", original(item)) end
	if item:IsA("Model") then
		for _, part in item:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				zones[part] = update.zone
			end
		end
		item:PivotTo(update.cf)
	else
		item.Anchored = true
		if update.size then
			if not item:GetAttribute("PasarUkuranAsal") then item:SetAttribute("PasarUkuranAsal", item.Size) end
			item.Size = update.size
		end
		item.CFrame = update.cf
		zones[item] = update.zone
		if item.Name:match("^Papan") or item.Name:match("^HargaLapak_") then
			printSign(item)
		end
	end
end

-- Kain lama berupa balok penuh setinggi mata. Tarik ke belakang lalu bentuk
-- lipatan di ubun-ubun dan pelipis. Semua lipatan lokal mengikuti kepala rig.
local function scarf(rig)
	local props = rig:FindFirstChild("RoleProps")
	local head = rig:FindFirstChild("Head")
	local fabric = props and props:FindFirstChild("KerudungAtas")
	if not (head and fabric and fabric:IsA("Part")) then return end
	local function soften(p)
		if p:FindFirstChildOfClass("SpecialMesh") then return end
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	local function drape(p, offset, scale, tilt)
		if not p:GetAttribute("PasarUkuranAsal") then
			p:SetAttribute("PasarUkuranAsal", p.Size)
			p:SetAttribute("PasarCFrameAsal", p.CFrame)
		end
		p.Size = head.Size * scale
		p.CFrame = head.CFrame * CF(head.Size * offset) * A(0, 0, tilt)
		soften(p)
		zones[p] = plan[rig].zone
	end
	drape(fabric, V(0, -0.06, 0.29), V(1.22, 1.47, 1.04), 0)
	local shoulder = props:FindFirstChild("KerudungBahu")
	if shoulder and shoulder:IsA("Part") then soften(shoulder) end
	local function fold(name, offset, dim, tilt)
		local p = head:FindFirstChild(name)
		if p and not p:GetAttribute("PolesPasar") then return end
		if not p then
			p = Instance.new("Part")
			p.Name = name
			p:SetAttribute("PolesPasar", true)
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			p.Material, p.Color = fabric.Material, fabric.Color
			p.CastShadow = false
		end
		drape(p, offset, dim, tilt)
		p.Parent = head
	end
	fold("LipatanAtas", V(0, 0.42, 0.03), V(1.22, 0.56, 1.32), 0)
	for _, side in { -1, 1 } do
		fold("LipatanSisi" .. side, V(side * 0.475, -0.08, 0.02), V(0.30, 1.25, 1.04), side * 0.15)
	end
end
scarf(interior.Pedagang_Buah)
scarf(interior.Pembeli_Pasar1)

for _, stall in pasar:GetChildren() do
	if stall:IsA("Model") and not stall.PrimaryPart and (stall.Name:match("^Lapak") or stall.Name:match("^KiosPasar")) then
		stall.WorldPivot = stall:GetBoundingBox()
	end
end

local bounds, issues, total = {}, {}, 0
for p, owner in zones do
	total += 1
	local extent = p.Size / 2
	local box = bounds[owner] or { lo=V(999,999,999), hi=V(-999,-999,-999) }
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				local point = p.CFrame * (extent * V(x, y, z))
				box.lo = box.lo:Min(point)
				box.hi = box.hi:Max(point)
			end
		end
	end
	bounds[owner] = box
end
for name, a in bounds do
	if a.lo.Y < 0.27 or a.lo.Y > 0.36 then table.insert(issues, name .. " lantai " .. a.lo.Y) end
	if a.lo.X < 112 and a.hi.X > 104 then table.insert(issues, name .. " melintasi jalur gerbang") end
	for other, b in bounds do
		if other > name and a.lo.X < b.hi.X and a.hi.X > b.lo.X and a.lo.Z < b.hi.Z and a.hi.Z > b.lo.Z then
			table.insert(issues, name .. " berimpit " .. other)
		end
	end
end
return game:GetService("HttpService"):JSONEncode({ bagian = total, pengikat = #additions, periksa = issues })
