--!strict
-- MonetizationWorldService.luau
-- Prop 3D & NPC diegetik hangat kampung Indonesia untuk seluruh penawaran Kemitraan & Donasi:
--   1. NPC Sales "Mas Hendri (Sales Mitra)" (R15) di Alun-Alun dekat jalan utama
--   2. Papan Donatur Kampung Harapan (live Top 10 OrderedDataStore)
--   3. Gazebo Santai Mitra (teras santai khusus pemilik Loket Mitra Utama VIP)
--   4. Per-plot: Kotak Apresiasi Pengembang (berdiri stainless) & Poster Promo Dinding (tempel tembok)
-- Menggunakan palet kayu jati, hijau kampung, krem hangat, & aksen kuningan (0 greybox, 0 popup paksa).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local MonetizationService = require(script.Parent.MonetizationService)
local EconomyService = require(script.Parent.EconomyService)
local PlotService = require(script.Parent.PlotService)

local MonetizationWorldService = {}

local initialized = false
local remotesFolder: Folder? = nil
local worldFolder: Folder? = nil
local donorRowsFrames: { Frame } = {}

local WOOD_TEAK = Color3.fromRGB(116, 72, 42)
local WOOD_DARK = Color3.fromRGB(78, 48, 28)
local WOOD_LIGHT = Color3.fromRGB(154, 108, 66)
local KAMPUNG_GREEN = Color3.fromRGB(22, 98, 66)
local KAMPUNG_GOLD = Color3.fromRGB(226, 178, 48)
local BRASS_TRIM = Color3.fromRGB(214, 168, 52)
local CREAM_PAPER = Color3.fromRGB(250, 244, 224)
local TERRACOTTA = Color3.fromRGB(178, 86, 52)
local ROOF_RIDGE = Color3.fromRGB(132, 54, 34)
local STONE_BASE = Color3.fromRGB(138, 134, 126)
local BRICK_WARM = Color3.fromRGB(172, 92, 66)
local LEATHER_DARK = Color3.fromRGB(62, 40, 24)
local CERAMIC_CUP = Color3.fromRGB(244, 238, 224)
local COFFEE_DARK = Color3.fromRGB(58, 36, 22)
local SNACK_GOLD = Color3.fromRGB(218, 156, 54)

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	collide: boolean?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = if collide == nil then true else collide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	collide: boolean?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = mat
	w.Anchored = true
	w.CanCollide = if collide == nil then true else collide
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
	return w
end

local function fireOpenCatalog(player: Player, tab: string, surface: string)
	if not remotesFolder then
		return
	end
	local remote = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.PromptMonetization)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireClient(player, {
			action = "open_catalog",
			tab = tab,
			surface = surface,
		})
	end
end

local function addPrompt(parent: BasePart, actionText: string, objectText: string, dist: number, onTrigger: (Player) -> ())
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = actionText
	pp.ObjectText = objectText
	pp.HoldDuration = 0
	pp.MaxActivationDistance = dist
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	pp.Triggered:Connect(onTrigger)
	return pp
end

local function findGroundY(x: number, z: number, fallbackY: number): number
	local rParams = RaycastParams.new()
	rParams.FilterType = Enum.RaycastFilterType.Exclude
	if worldFolder then
		rParams.FilterDescendantsInstances = { worldFolder }
	end
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -100, 0), rParams)
	if hit then
		return hit.Position.Y
	end
	return fallbackY
end

local function buildDonorBoardSurface(boardPart: BasePart, face: Enum.NormalId): Frame
	local sg = Instance.new("SurfaceGui")
	sg.Name = "PapanDonaturGui_" .. face.Name
	sg.Face = face
	sg.CanvasSize = Vector2.new(520, 340)
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.LightInfluence = 0.25
	sg.Parent = boardPart

	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = CREAM_PAPER
	root.BorderSizePixel = 0
	root.Parent = sg
	local st = Instance.new("UIStroke")
	st.Color = KAMPUNG_GOLD
	st.Thickness = 6
	st.Parent = root

	local hdr = Instance.new("Frame")
	hdr.Size = UDim2.new(1, 0, 0, 66)
	hdr.BackgroundColor3 = KAMPUNG_GREEN
	hdr.BorderSizePixel = 0
	hdr.Parent = root

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(1, -24, 0, 34)
	hTitle.Position = UDim2.fromOffset(12, 8)
	hTitle.BackgroundTransparency = 1
	hTitle.Font = Enum.Font.GothamBlack
	hTitle.TextSize = 23
	hTitle.TextColor3 = KAMPUNG_GOLD
	hTitle.Text = "PAPAN DONATUR KAMPUNG HARAPAN"
	hTitle.Parent = hdr

	local hSub = Instance.new("TextLabel")
	hSub.Size = UDim2.new(1, -24, 0, 18)
	hSub.Position = UDim2.fromOffset(12, 42)
	hSub.BackgroundTransparency = 1
	hSub.Font = Enum.Font.GothamSemibold
	hSub.TextSize = 14
	hSub.TextColor3 = CREAM_PAPER
	hSub.Text = "Dukungan sukarela untuk pengembang • 0 keuntungan permainan"
	hSub.Parent = hdr

	local rows = Instance.new("Frame")
	rows.Name = "Rows"
	rows.Position = UDim2.fromOffset(18, 76)
	rows.Size = UDim2.new(1, -36, 1, -90)
	rows.BackgroundTransparency = 1
	rows.Parent = root
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 6)
	lay.Parent = rows
	return rows
end

local function refreshDonorBoardUI(entries: { any })
	for _, rows in ipairs(donorRowsFrames) do
		if not rows or not rows.Parent then
			continue
		end
		for _, ch in ipairs(rows:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		if #entries == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, 0, 0, 120)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.GothamSemibold
			empty.TextSize = 20
			empty.TextWrapped = true
			empty.TextColor3 = WOOD_DARK
			empty.Text = "Belum ada donatur tercatat.\nJadilah pendukung pertama lewat Kotak Apresiasi!"
			empty.Parent = rows
			continue
		end
		for i = 1, math.min(7, #entries) do
			local e = entries[i]
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 28)
			row.BackgroundColor3 = if i % 2 == 1 then Color3.fromRGB(240, 232, 206) else CREAM_PAPER
			row.BorderSizePixel = 0
			row.Parent = rows

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.68, -8, 1, 0)
			nameLbl.Position = UDim2.fromOffset(8, 0)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextSize = 15
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.TextColor3 = KAMPUNG_GREEN
			nameLbl.Text = string.format("%d. %s  (%s)", i, tostring(e.displayName), tostring(e.title))
			nameLbl.Parent = row

			local amtLbl = Instance.new("TextLabel")
			amtLbl.Size = UDim2.new(0.32, -8, 1, 0)
			amtLbl.Position = UDim2.new(0.68, 0, 0, 0)
			amtLbl.BackgroundTransparency = 1
			amtLbl.Font = Enum.Font.GothamBlack
			amtLbl.TextSize = 15
			amtLbl.TextXAlignment = Enum.TextXAlignment.Right
			amtLbl.TextColor3 = Color3.fromRGB(168, 118, 18)
			amtLbl.Text = string.format("R$ %d", math.floor(tonumber(e.totalRobux) or 0))
			amtLbl.Parent = row
		end
	end
end

local function buildDonorBoard(parent: Folder)
	-- Plaza Timur-Laut Bundaran (bebas jalur NPC X=-13.5 & menghadap terbuka ke Halte Angkot / Boulevard)
	donorRowsFrames = {}
	local bx, bz = 12.2, 13.2
	local by = findGroundY(bx, bz, 0.3)
	local model = Instance.new("Model")
	model.Name = "PapanDonaturKampung"
	model.Parent = parent

	-- Local -Z (NormalId.Front) menghadap keluar timur-laut menuju jalan/Halte; +Z menghadap dalam bundaran
	local center = CFrame.lookAt(Vector3.new(bx, by, bz), Vector3.new(24.4, by, 26.4))

	-- Pondasi batu bata bertingkat + umpak tiang
	makePart(model, "PondasiBatu", Vector3.new(10.0, 0.45, 2.5), center * CFrame.new(0, 0.225, 0), STONE_BASE, Enum.Material.Cobblestone)
	makePart(model, "PondasiBata", Vector3.new(9.2, 0.35, 1.85), center * CFrame.new(0, 0.625, 0), BRICK_WARM, Enum.Material.Brick)
	makePart(model, "UmpakKiri", Vector3.new(0.95, 0.55, 0.95), center * CFrame.new(-4.15, 0.95, 0), STONE_BASE, Enum.Material.Concrete)
	makePart(model, "UmpakKanan", Vector3.new(0.95, 0.55, 0.95), center * CFrame.new(4.15, 0.95, 0), STONE_BASE, Enum.Material.Concrete)

	-- Tiang kayu jati + balok lintang + siku penguat
	makePart(model, "TiangKiri", Vector3.new(0.55, 7.2, 0.55), center * CFrame.new(-4.15, 4.75, 0), WOOD_TEAK, Enum.Material.Wood)
	makePart(model, "TiangKanan", Vector3.new(0.55, 7.2, 0.55), center * CFrame.new(4.15, 4.75, 0), WOOD_TEAK, Enum.Material.Wood)
	makePart(model, "BalokBawah", Vector3.new(8.8, 0.42, 0.66), center * CFrame.new(0, 2.32, 0), WOOD_DARK, Enum.Material.Wood)
	makePart(model, "BalokAtas", Vector3.new(9.2, 0.44, 0.68), center * CFrame.new(0, 8.02, 0), WOOD_DARK, Enum.Material.Wood)
	for _, sx in ipairs({ -1, 1 }) do
		makePart(
			model,
			"SikuTiang_" .. (if sx < 0 then "L" else "R"),
			Vector3.new(0.30, 1.45, 0.30),
			center * CFrame.new(sx * 3.55, 7.42, 0) * CFrame.Angles(0, 0, math.rad(sx * 45)),
			WOOD_DARK,
			Enum.Material.Wood
		)
	end

	-- Bingkai kayu berlis kuningan + papan informasi dua sisi (Front & Back)
	makePart(model, "BingkaiPapan", Vector3.new(8.3, 5.28, 0.50), center * CFrame.new(0, 5.18, 0), WOOD_DARK, Enum.Material.Wood)
	makePart(model, "ListEmasAtas", Vector3.new(8.38, 0.14, 0.58), center * CFrame.new(0, 7.76, 0), BRASS_TRIM, Enum.Material.Metal, false)
	makePart(model, "ListEmasBawah", Vector3.new(8.38, 0.14, 0.58), center * CFrame.new(0, 2.60, 0), BRASS_TRIM, Enum.Material.Metal, false)
	local board = makePart(model, "BidangPapan", Vector3.new(7.85, 4.92, 0.56), center * CFrame.new(0, 5.18, 0), CREAM_PAPER, Enum.Material.SmoothPlastic)
	table.insert(donorRowsFrames, buildDonorBoardSurface(board, Enum.NormalId.Front))
	table.insert(donorRowsFrames, buildDonorBoardSurface(board, Enum.NormalId.Back))

	-- Atap pelana genteng terakota miring dua sisi + bubungan & mahkota kuningan
	makeWedge(model, "AtapDepan", Vector3.new(10.6, 1.32, 1.85), center * CFrame.new(0, 8.90, -0.925), TERRACOTTA, Enum.Material.Slate)
	makeWedge(model, "AtapBelakang", Vector3.new(10.6, 1.32, 1.85), center * CFrame.new(0, 8.90, 0.925) * CFrame.Angles(0, math.pi, 0), TERRACOTTA, Enum.Material.Slate)
	makePart(model, "LisPlangDepan", Vector3.new(10.7, 0.30, 0.20), center * CFrame.new(0, 8.26, -1.82), WOOD_DARK, Enum.Material.Wood)
	makePart(model, "LisPlangBelakang", Vector3.new(10.7, 0.30, 0.20), center * CFrame.new(0, 8.26, 1.82), WOOD_DARK, Enum.Material.Wood)
	makePart(model, "BubunganAtap", Vector3.new(10.8, 0.32, 0.42), center * CFrame.new(0, 9.62, 0), ROOF_RIDGE, Enum.Material.Slate)
	makePart(model, "MahkotaKiri", Vector3.new(0.36, 0.36, 0.36), center * CFrame.new(-5.15, 9.86, 0), BRASS_TRIM, Enum.Material.Metal, false, Enum.PartType.Ball)
	makePart(model, "MahkotaKanan", Vector3.new(0.36, 0.36, 0.36), center * CFrame.new(5.15, 9.86, 0), BRASS_TRIM, Enum.Material.Metal, false, Enum.PartType.Ball)

	addPrompt(board, "Lihat Papan & Donasi", "Papan Donatur Kampung", 14, function(pl)
		fireOpenCatalog(pl, "donasi", "papan_donatur")
	end)
end

local function buildNpcSalesMasHendri(parent: Folder)
	-- Berdiri rapi di antara Tugu Jam (0,16) & Papan Donatur (12.2,13.2), bebas tiang bendera (-5.9,16.2)
	local nx, nz = 5.8, 16.2
	local ny = findGroundY(nx, nz, 0.3)
	local model = Instance.new("Model")
	model.Name = "NPC_MasHendri_SalesMitra"
	model.Parent = parent

	local base = CFrame.lookAt(Vector3.new(nx, ny, nz), Vector3.new(13.0, ny, 28.0))
	local skin = Color3.fromRGB(214, 168, 128)
	local batik = Color3.fromRGB(22, 104, 72)
	local pants = Color3.fromRGB(48, 52, 60)

	makePart(model, "SepatuKiri", Vector3.new(0.88, 0.32, 1.12), base * CFrame.new(-0.48, 0.16, -0.10), LEATHER_DARK, Enum.Material.SmoothPlastic)
	makePart(model, "SepatuKanan", Vector3.new(0.88, 0.32, 1.12), base * CFrame.new(0.48, 0.16, -0.10), LEATHER_DARK, Enum.Material.SmoothPlastic)
	makePart(model, "KakiKiri", Vector3.new(0.86, 1.72, 0.86), base * CFrame.new(-0.48, 1.16, 0), pants, Enum.Material.Fabric)
	makePart(model, "KakiKanan", Vector3.new(0.86, 1.72, 0.86), base * CFrame.new(0.48, 1.16, 0), pants, Enum.Material.Fabric)
	makePart(model, "SabukKulit", Vector3.new(2.04, 0.24, 1.04), base * CFrame.new(0, 2.08, 0), LEATHER_DARK, Enum.Material.SmoothPlastic, false)
	makePart(model, "GesperSabuk", Vector3.new(0.32, 0.22, 0.08), base * CFrame.new(0, 2.08, -0.54), BRASS_TRIM, Enum.Material.Metal, false)
	local torso = makePart(model, "Torso", Vector3.new(2.0, 1.92, 1.0), base * CFrame.new(0, 3.06, 0), batik, Enum.Material.Fabric)
	makePart(model, "ListHemBatik", Vector3.new(2.03, 0.14, 1.03), base * CFrame.new(0, 2.26, 0), KAMPUNG_GOLD, Enum.Material.Fabric, false)
	makePart(model, "KerahKemeja", Vector3.new(0.76, 0.22, 1.05), base * CFrame.new(0, 3.96, 0), CREAM_PAPER, Enum.Material.Fabric, false)
	makePart(model, "LencanaEmas", Vector3.new(0.48, 0.22, 0.06), base * CFrame.new(0.50, 3.40, -0.52), KAMPUNG_GOLD, Enum.Material.Metal, false)
	makePart(model, "LenganKiri", Vector3.new(0.82, 1.48, 0.82), base * CFrame.new(-1.42, 3.22, 0), batik, Enum.Material.Fabric)
	makePart(model, "TanganKiri", Vector3.new(0.72, 0.44, 0.72), base * CFrame.new(-1.42, 2.28, 0), skin, Enum.Material.SmoothPlastic)
	local armRcf = base * CFrame.new(1.42, 3.20, -0.14) * CFrame.Angles(math.rad(-22), 0, 0)
	makePart(model, "LenganKanan", Vector3.new(0.82, 1.42, 0.82), armRcf, batik, Enum.Material.Fabric)
	makePart(model, "TanganKanan", Vector3.new(0.72, 0.44, 0.72), armRcf * CFrame.new(0, -0.92, 0), skin, Enum.Material.SmoothPlastic)

	local folderMap = makePart(model, "MapKatalog", Vector3.new(0.95, 1.25, 0.12), base * CFrame.new(1.42, 2.48, -0.78) * CFrame.Angles(math.rad(-12), math.rad(-14), 0), KAMPUNG_GREEN, Enum.Material.SmoothPlastic, false)
	local msg = Instance.new("SurfaceGui")
	msg.Face = Enum.NormalId.Front
	msg.CanvasSize = Vector2.new(120, 160)
	msg.Parent = folderMap
	local ml = Instance.new("TextLabel")
	ml.Size = UDim2.new(1, -12, 1, -20)
	ml.Position = UDim2.fromOffset(6, 10)
	ml.BackgroundTransparency = 1
	ml.Font = Enum.Font.GothamBlack
	ml.TextSize = 18
	ml.TextWrapped = true
	ml.TextColor3 = KAMPUNG_GOLD
	ml.Text = "KATALOG\nMITRA\nRW 02"
	ml.Parent = msg

	local head = makePart(model, "Head", Vector3.new(1.24, 1.24, 1.24), base * CFrame.new(0, 4.66, 0), skin, Enum.Material.SmoothPlastic)
	local faceGui = Instance.new("SurfaceGui")
	faceGui.Face = Enum.NormalId.Front
	faceGui.CanvasSize = Vector2.new(128, 128)
	faceGui.Parent = head
	for _, ex in ipairs({ 34, 82 }) do
		local brow = Instance.new("Frame")
		brow.Size = UDim2.fromOffset(22, 6)
		brow.Position = UDim2.fromOffset(ex - 4, 34)
		brow.BackgroundColor3 = Color3.fromRGB(44, 32, 24)
		brow.BorderSizePixel = 0
		brow.Parent = faceGui
		local eye = Instance.new("Frame")
		eye.Size = UDim2.fromOffset(14, 18)
		eye.Position = UDim2.fromOffset(ex, 46)
		eye.BackgroundColor3 = Color3.fromRGB(28, 22, 20)
		eye.BorderSizePixel = 0
		eye.Parent = faceGui
		local ec = Instance.new("UICorner")
		ec.CornerRadius = UDim.new(1, 0)
		ec.Parent = eye
	end
	local smile = Instance.new("Frame")
	smile.Size = UDim2.fromOffset(42, 8)
	smile.Position = UDim2.fromOffset(43, 84)
	smile.BackgroundColor3 = Color3.fromRGB(118, 52, 42)
	smile.BorderSizePixel = 0
	smile.Parent = faceGui
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(1, 0)
	sc.Parent = smile

	makePart(model, "PeciHitam", Vector3.new(1.30, 0.56, 1.30), base * CFrame.new(0, 5.42, 0), Color3.fromRGB(28, 30, 34), Enum.Material.Fabric, false)
	makePart(model, "LisPeciEmas", Vector3.new(1.32, 0.08, 1.32), base * CFrame.new(0, 5.18, 0), BRASS_TRIM, Enum.Material.Metal, false)

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(190, 44)
	bb.StudsOffset = Vector3.new(0, 1.65, 0)
	bb.MaxDistance = 42
	bb.Parent = head
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = KAMPUNG_GREEN
	lbl.BackgroundTransparency = 0.12
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 14
	lbl.TextColor3 = CREAM_PAPER
	lbl.Text = "Mas Hendri\nSales Mitra Koperasi"
	lbl.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = lbl
	local s = Instance.new("UIStroke")
	s.Color = KAMPUNG_GOLD
	s.Thickness = 2
	s.Parent = lbl

	addPrompt(torso, "Tanya Katalog Mitra", "Mas Hendri (Sales Koperasi)", 12, function(pl)
		fireOpenCatalog(pl, "mitra", "npc_sales")
	end)
end

local function buildGazeboMitraVIP(parent: Folder)
	-- Lahan rumput Taman Utara Boulevard (-28, 100): rata, ov=0, 21m utara Pos Ronda, menghadap timur (+X) ke jalan
	local gx, gz = -28.0, 100.0
	local gy = findGroundY(gx, gz, -0.08)
	local model = Instance.new("Model")
	model.Name = "GazeboSantaiMitraVIP"
	model.Parent = parent

	-- Local -Z menghadap timur (+X) menuju Boulevard Utara
	local base = CFrame.lookAt(Vector3.new(gx, gy, gz), Vector3.new(0.0, gy, gz))

	-- Pelataran paving batu & batu pijakan setapak menuju trotoar barat
	makePart(model, "PelataranGazebo", Vector3.new(12.6, 0.24, 12.6), base * CFrame.new(0, 0.12, 0), STONE_BASE, Enum.Material.Cobblestone)
	for i, dz in ipairs({ -7.4, -9.8, -12.2 }) do
		makePart(model, "BatuPijakan_" .. tostring(i), Vector3.new(3.2, 0.16, 1.4), base * CFrame.new(0, 0.08, dz), Color3.fromRGB(168, 160, 146), Enum.Material.Cobblestone, false)
	end

	-- Panggung dek kayu jati + anak tangga masuk sisi depan (-Z lokal)
	makePart(model, "DekKayu", Vector3.new(10.4, 0.60, 10.4), base * CFrame.new(0, 0.54, 0), WOOD_TEAK, Enum.Material.WoodPlanks)
	makePart(model, "LisDekKayu", Vector3.new(10.56, 0.20, 10.56), base * CFrame.new(0, 0.74, 0), WOOD_DARK, Enum.Material.Wood)
	makePart(model, "TanggaDepan", Vector3.new(4.6, 0.30, 1.2), base * CFrame.new(0, 0.39, -5.8), WOOD_LIGHT, Enum.Material.WoodPlanks)

	-- 4 tiang utama kayu jati dengan umpak batu, balok ring atas, & 8 siku penguat
	for _, ox in ipairs({ -4.4, 4.4 }) do
		for _, oz in ipairs({ -4.4, 4.4 }) do
			makePart(model, "UmpakBatu", Vector3.new(1.05, 0.50, 1.05), base * CFrame.new(ox, 1.09, oz), STONE_BASE, Enum.Material.Concrete)
			makePart(model, "TiangUtama", Vector3.new(0.58, 6.95, 0.58), base * CFrame.new(ox, 4.81, oz), WOOD_TEAK, Enum.Material.Wood)
			local sx = if ox < 0 then 1 else -1
			local sz = if oz < 0 then 1 else -1
			makePart(model, "SikuX", Vector3.new(0.28, 1.35, 0.28), base * CFrame.new(ox + sx * 0.58, 7.62, oz) * CFrame.Angles(0, 0, math.rad(sx * 45)), WOOD_DARK, Enum.Material.Wood)
			makePart(model, "SikuZ", Vector3.new(0.28, 1.35, 0.28), base * CFrame.new(ox, 7.62, oz + sz * 0.58) * CFrame.Angles(math.rad(-sz * 45), 0, 0), WOOD_DARK, Enum.Material.Wood)
		end
	end
	makePart(model, "BalokRingDepan", Vector3.new(9.5, 0.48, 0.56), base * CFrame.new(0, 8.18, -4.4), WOOD_DARK, Enum.Material.Wood)
	makePart(model, "BalokRingBelakang", Vector3.new(9.5, 0.48, 0.56), base * CFrame.new(0, 8.18, 4.4), WOOD_DARK, Enum.Material.Wood)
	makePart(model, "BalokRingKiri", Vector3.new(0.56, 0.48, 9.5), base * CFrame.new(-4.4, 8.18, 0), WOOD_DARK, Enum.Material.Wood)
	makePart(model, "BalokRingKanan", Vector3.new(0.56, 0.48, 9.5), base * CFrame.new(4.4, 8.18, 0), WOOD_DARK, Enum.Material.Wood)

	-- Pagar langkan kayu (sisi kiri, kanan, belakang; sisi depan terbuka lebar!)
	local function addRailAndBalusters(isZ: boolean, fixedCoord: number)
		if isZ then
			makePart(model, "LangkanAtas", Vector3.new(8.2, 0.22, 0.34), base * CFrame.new(0, 3.18, fixedCoord), WOOD_DARK, Enum.Material.Wood)
			for i = -3, 3 do
				makePart(model, "JariLangkan", Vector3.new(0.22, 2.25, 0.22), base * CFrame.new(i * 1.15, 2.00, fixedCoord), WOOD_LIGHT, Enum.Material.Wood)
			end
		else
			makePart(model, "LangkanAtas", Vector3.new(0.34, 0.22, 8.2), base * CFrame.new(fixedCoord, 3.18, 0), WOOD_DARK, Enum.Material.Wood)
			for i = -3, 3 do
				makePart(model, "JariLangkan", Vector3.new(0.22, 2.25, 0.22), base * CFrame.new(fixedCoord, 2.00, i * 1.15), WOOD_LIGHT, Enum.Material.Wood)
			end
		end
	end
	addRailAndBalusters(true, 4.4)
	addRailAndBalusters(false, -4.4)
	addRailAndBalusters(false, 4.4)

	-- Bangku duduk kayu terpadu + Seat sungguhan menghadap meja kopi
	local function addBench(name: string, cf: CFrame, size: Vector3, seatCf: CFrame)
		makePart(model, name, size, cf, WOOD_LIGHT, Enum.Material.WoodPlanks)
		local seat = Instance.new("Seat")
		seat.Name = name .. "_Seat"
		seat.Size = Vector3.new(2.0, 0.2, 1.4)
		seat.CFrame = seatCf
		seat.Anchored = true
		seat.CanCollide = false
		seat.Transparency = 1
		seat.Parent = model
	end
	addBench("BangkuBelakang", base * CFrame.new(0, 1.98, 3.45), Vector3.new(6.8, 0.28, 1.5), CFrame.lookAt((base * CFrame.new(0, 2.15, 3.45)).Position, (base * CFrame.new(0, 2.15, 0)).Position))
	addBench("BangkuKiri", base * CFrame.new(-3.45, 1.98, 0), Vector3.new(1.5, 0.28, 5.4), CFrame.lookAt((base * CFrame.new(-3.45, 2.15, 0)).Position, (base * CFrame.new(0, 2.15, 0)).Position))
	addBench("BangkuKanan", base * CFrame.new(3.45, 1.98, 0), Vector3.new(1.5, 0.28, 5.4), CFrame.lookAt((base * CFrame.new(3.45, 2.15, 0)).Position, (base * CFrame.new(0, 2.15, 0)).Position))

	-- Atap joglo/limasan genteng terakota miring bertingkat (4 WedgePart silang + mahkota puncak kuningan)
	makePart(model, "LisPlangAtap", Vector3.new(12.8, 0.34, 12.8), base * CFrame.new(0, 8.38, 0), WOOD_DARK, Enum.Material.Wood)
	makeWedge(model, "AtapDepan", Vector3.new(12.6, 2.10, 6.3), base * CFrame.new(0, 9.58, -3.15), TERRACOTTA, Enum.Material.Slate)
	makeWedge(model, "AtapBelakang", Vector3.new(12.6, 2.10, 6.3), base * CFrame.new(0, 9.58, 3.15) * CFrame.Angles(0, math.pi, 0), TERRACOTTA, Enum.Material.Slate)
	makeWedge(model, "AtapKiri", Vector3.new(12.6, 2.02, 6.3), base * CFrame.new(-3.15, 9.54, 0) * CFrame.Angles(0, math.pi * 0.5, 0), ROOF_RIDGE, Enum.Material.Slate)
	makeWedge(model, "AtapKanan", Vector3.new(12.6, 2.02, 6.3), base * CFrame.new(3.15, 9.54, 0) * CFrame.Angles(0, -math.pi * 0.5, 0), ROOF_RIDGE, Enum.Material.Slate)

	-- Kubah / mahkota puncak bertingkat khas saung kampung
	makePart(model, "LeherPuncak", Vector3.new(5.4, 0.58, 5.4), base * CFrame.new(0, 10.62, 0), WOOD_DARK, Enum.Material.Wood)
	makeWedge(model, "PuncakDepan", Vector3.new(6.2, 1.35, 3.1), base * CFrame.new(0, 11.58, -1.55), TERRACOTTA, Enum.Material.Slate)
	makeWedge(model, "PuncakBelakang", Vector3.new(6.2, 1.35, 3.1), base * CFrame.new(0, 11.58, 1.55) * CFrame.Angles(0, math.pi, 0), TERRACOTTA, Enum.Material.Slate)
	makeWedge(model, "PuncakKiri", Vector3.new(6.2, 1.28, 3.1), base * CFrame.new(-1.55, 11.54, 0) * CFrame.Angles(0, math.pi * 0.5, 0), ROOF_RIDGE, Enum.Material.Slate)
	makeWedge(model, "PuncakKanan", Vector3.new(6.2, 1.28, 3.1), base * CFrame.new(1.55, 11.54, 0) * CFrame.Angles(0, -math.pi * 0.5, 0), ROOF_RIDGE, Enum.Material.Slate)
	makePart(model, "MahkotaPuncak", Vector3.new(0.65, 1.15, 0.65), base * CFrame.new(0, 12.62, 0), BRASS_TRIM, Enum.Material.Metal, false)
	makePart(model, "BolaMahkota", Vector3.new(0.62, 0.62, 0.62), base * CFrame.new(0, 13.28, 0), BRASS_TRIM, Enum.Material.Metal, false, Enum.PartType.Ball)

	-- Lentera gantung kuningan lembut (mobile-safe PointLight)
	makePart(model, "RantaiLampu", Vector3.new(0.12, 1.1, 0.12), base * CFrame.new(0, 7.8, 0), WOOD_DARK, Enum.Material.Metal, false)
	local lamp = makePart(model, "LampuGazebo", Vector3.new(0.72, 0.72, 0.72), base * CFrame.new(0, 7.05, 0), Color3.fromRGB(255, 224, 152), Enum.Material.SmoothPlastic, false, Enum.PartType.Ball)
	local plLight = Instance.new("PointLight")
	plLight.Brightness = 0.45
	plLight.Range = 16
	plLight.Color = Color3.fromRGB(255, 224, 166)
	plLight.Shadows = false
	plLight.Parent = lamp

	-- Plang kayu menghadap timur (+X, Boulevard Utara)
	local sign = makePart(model, "PlangGazebo", Vector3.new(6.8, 1.22, 0.28), base * CFrame.new(0, 7.85, -5.05), KAMPUNG_GREEN, Enum.Material.Wood)
	makePart(model, "BingkaiPlangGazebo", Vector3.new(7.0, 1.38, 0.18), base * CFrame.new(0, 7.85, -4.96), BRASS_TRIM, Enum.Material.Metal, false)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(360, 72)
	sg.LightInfluence = 0.25
	sg.Parent = sign
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundTransparency = 1
	tl.Font = Enum.Font.GothamBlack
	tl.TextSize = 22
	tl.TextColor3 = KAMPUNG_GOLD
	tl.Text = "GAZEBO SANTAI MITRA VIP"
	tl.Parent = sg

	-- Meja kopi kayu + teko kuningan detail + 2 cangkir kopi + piring gorengan
	makePart(model, "MejaKopiGazebo", Vector3.new(3.8, 0.24, 2.5), base * CFrame.new(0, 2.26, 0), WOOD_DARK, Enum.Material.Wood)
	makePart(model, "RakMejaKopi", Vector3.new(3.0, 0.16, 1.8), base * CFrame.new(0, 1.42, 0), WOOD_LIGHT, Enum.Material.Wood)
	for _, lx in ipairs({ -1.55, 1.55 }) do
		for _, lz in ipairs({ -0.95, 0.95 }) do
			makePart(model, "KakiMeja", Vector3.new(0.28, 1.34, 0.28), base * CFrame.new(lx, 1.51, lz), WOOD_DARK, Enum.Material.Wood)
		end
	end

	local pot = makePart(model, "TekoKopiGazebo", Vector3.new(0.76, 0.72, 0.72), base * CFrame.new(-0.55, 2.74, 0) * CFrame.Angles(0, 0, math.pi * 0.5), BRASS_TRIM, Enum.Material.Metal, false, Enum.PartType.Cylinder)
	makePart(model, "TutupTeko", Vector3.new(0.14, 0.52, 0.52), base * CFrame.new(-0.55, 3.16, 0) * CFrame.Angles(0, 0, math.pi * 0.5), WOOD_DARK, Enum.Material.Wood, false, Enum.PartType.Cylinder)
	makePart(model, "CorongTeko", Vector3.new(0.14, 0.42, 0.14), base * CFrame.new(-0.14, 2.86, 0) * CFrame.Angles(0, 0, math.rad(-35)), BRASS_TRIM, Enum.Material.Metal, false)
	makePart(model, "PeganganTeko", Vector3.new(0.12, 0.48, 0.14), base * CFrame.new(-0.98, 2.80, 0), WOOD_DARK, Enum.Material.Wood, false)

	for i, cx in ipairs({ 0.45, 1.15 }) do
		makePart(model, "CangkirKopi_" .. tostring(i), Vector3.new(0.36, 0.34, 0.34), base * CFrame.new(cx, 2.56, 0.45) * CFrame.Angles(0, 0, math.pi * 0.5), CERAMIC_CUP, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
		makePart(model, "IsiKopi_" .. tostring(i), Vector3.new(0.06, 0.26, 0.26), base * CFrame.new(cx, 2.73, 0.45) * CFrame.Angles(0, 0, math.pi * 0.5), COFFEE_DARK, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	end
	makePart(model, "PiringGorengan", Vector3.new(0.10, 1.05, 1.05), base * CFrame.new(0.75, 2.43, -0.55) * CFrame.Angles(0, 0, math.pi * 0.5), CERAMIC_CUP, Enum.Material.SmoothPlastic, false, Enum.PartType.Cylinder)
	for _, go in ipairs({ Vector3.new(0.62, 2.56, -0.45), Vector3.new(0.88, 2.56, -0.52), Vector3.new(0.72, 2.56, -0.72) }) do
		makePart(model, "Gorengan", Vector3.new(0.36, 0.18, 0.28), base * CFrame.new(go), SNACK_GOLD, Enum.Material.Fabric, false)
	end

	addPrompt(pot, "Seduh Kopi Santai", "Gazebo Mitra Utama VIP", 10, function(pl)
		if MonetizationService.hasPass(pl, "vip_loket") then
			EconomyService.sendToast(pl, "success", "Nikmati kopi hangat di Gazebo Mitra Utama!")
			local char = pl.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.Health = hum.MaxHealth
			end
		else
			fireOpenCatalog(pl, "mitra", "gazebo_vip")
		end
	end)
end

function MonetizationWorldService.mountPlotProps(plotIndex: number, _player: Player)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end
	local old = plot:FindFirstChild("MitraTouchpoints")
	if old then
		old:Destroy()
	end
	local counters = plot:FindFirstChild("Counters")
	local c1 = counters and counters:FindFirstChild("Counter_1")
	local emp = c1 and c1:FindFirstChild("EmployeeSpot")
	local cust = c1 and c1:FindFirstChild("CustomerSpot")
	if not emp or not emp:IsA("BasePart") or not cust or not cust:IsA("BasePart") then
		return
	end
	local front = ((cust.Position - emp.Position) * Vector3.new(1, 0, 1))
	local fwd = if front.Magnitude > 0.05 then front.Unit else Vector3.new(0, 0, 1)
	local right = fwd:Cross(Vector3.yAxis).Unit

	local folder = Instance.new("Folder")
	folder.Name = "MitraTouchpoints"
	folder.Parent = plot

	local floorTopY = math.min(emp.Position.Y, cust.Position.Y) - 2.95
	local floorPart = plot:FindFirstChild("LantaiKeramikUtama", true)
	if floorPart and floorPart:IsA("BasePart") then
		floorTopY = floorPart.Position.Y + floorPart.Size.Y * 0.5
	end

	local backWallF = -15.05
	local backWallPart = plot:FindFirstChild("BackWallUpper", true)
	if backWallPart and backWallPart:IsA("BasePart") then
		local centerF = (backWallPart.Position - emp.Position):Dot(fwd)
		local halfAlongFwd = math.abs(backWallPart.CFrame.RightVector:Dot(fwd)) * backWallPart.Size.X * 0.5
			+ math.abs(backWallPart.CFrame.UpVector:Dot(fwd)) * backWallPart.Size.Y * 0.5
			+ math.abs(backWallPart.CFrame.LookVector:Dot(fwd)) * backWallPart.Size.Z * 0.5
		backWallF = centerF + halfAlongFwd + 0.08
	end

	-- 1. Kotak Apresiasi Pengembang berdiri sendiri (stainless steel berkaki 4) di sudut lobi depan kiri
	local STEEL_LIGHT = Color3.fromRGB(206, 212, 218)
	local STEEL_MID = Color3.fromRGB(178, 185, 194)
	local STEEL_DARK = Color3.fromRGB(122, 130, 140)
	local SLOT_DARK = Color3.fromRGB(24, 28, 32)
	local BRASS_LOCK = Color3.fromRGB(214, 186, 118)

	local standPos = Vector3.new(emp.Position.X, floorTopY, emp.Position.Z) - right * 10.5 + fwd * 10.0
	local lookDir = (right * 0.92 - fwd * 0.39).Unit
	local standCf = CFrame.lookAt(standPos, standPos + lookDir)

	local boxModel = Instance.new("Model")
	boxModel.Name = "KotakApresiasiPengembang"
	boxModel.Parent = folder

	-- 4 kaki kotak stainless ramping
	for i, corner in ipairs({
		Vector3.new(-0.78, 0.95, -0.68),
		Vector3.new(0.78, 0.95, -0.68),
		Vector3.new(-0.78, 0.95, 0.68),
		Vector3.new(0.78, 0.95, 0.68),
	}) do
		makePart(boxModel, "Kaki_" .. tostring(i), Vector3.new(0.13, 1.90, 0.13), standCf * CFrame.new(corner), STEEL_MID, Enum.Material.Metal, true)
	end
	-- Palang bawah (y = 0.36) & rangka atas dudukan kotak (y = 1.90)
	for _, r in ipairs({
		{ name = "PalangBawahDepan", sz = Vector3.new(1.56, 0.11, 0.11), pos = Vector3.new(0, 0.36, -0.68) },
		{ name = "PalangBawahBelakang", sz = Vector3.new(1.56, 0.11, 0.11), pos = Vector3.new(0, 0.36, 0.68) },
		{ name = "PalangBawahKiri", sz = Vector3.new(0.11, 0.11, 1.36), pos = Vector3.new(-0.78, 0.36, 0) },
		{ name = "PalangBawahKanan", sz = Vector3.new(0.11, 0.11, 1.36), pos = Vector3.new(0.78, 0.36, 0) },
		{ name = "RangkaAtasDepan", sz = Vector3.new(1.69, 0.11, 0.11), pos = Vector3.new(0, 1.90, -0.68) },
		{ name = "RangkaAtasBelakang", sz = Vector3.new(1.69, 0.11, 0.11), pos = Vector3.new(0, 1.90, 0.68) },
		{ name = "RangkaAtasKiri", sz = Vector3.new(0.11, 0.11, 1.36), pos = Vector3.new(-0.78, 1.90, 0) },
		{ name = "RangkaAtasKanan", sz = Vector3.new(0.11, 0.11, 1.36), pos = Vector3.new(0.78, 1.90, 0) },
	}) do
		makePart(boxModel, r.name, r.sz, standCf * CFrame.new(r.pos), STEEL_MID, Enum.Material.Metal, false)
	end

	-- Badan kotak stainless utama, tutup, lis sambungan, & celah uang di atas
	local body = makePart(boxModel, "BadanKotak", Vector3.new(1.74, 1.66, 1.54), standCf * CFrame.new(0, 2.73, 0), STEEL_LIGHT, Enum.Material.Metal, true)
	boxModel.PrimaryPart = body
	makePart(boxModel, "LisTutup", Vector3.new(1.78, 0.03, 1.58), standCf * CFrame.new(0, 3.55, 0), STEEL_DARK, Enum.Material.Metal, false)
	makePart(boxModel, "TutupKotak", Vector3.new(1.82, 0.14, 1.62), standCf * CFrame.new(0, 3.63, 0), STEEL_MID, Enum.Material.Metal, false)
	makePart(boxModel, "BingkaiCelah", Vector3.new(0.78, 0.03, 0.18), standCf * CFrame.new(0, 3.702, 0), STEEL_DARK, Enum.Material.Metal, false)
	makePart(boxModel, "CelahUang", Vector3.new(0.68, 0.04, 0.10), standCf * CFrame.new(0, 3.71, 0), SLOT_DARK, Enum.Material.SmoothPlastic, false)

	-- Engsel & pengunci gembok depan (sisi -Z)
	makePart(boxModel, "PlatEngselAtas", Vector3.new(0.22, 0.16, 0.06), standCf * CFrame.new(0, 3.56, -0.80), STEEL_DARK, Enum.Material.Metal, false)
	makePart(boxModel, "PengunciHasp", Vector3.new(0.18, 0.42, 0.06), standCf * CFrame.new(0, 3.30, -0.80), STEEL_MID, Enum.Material.Metal, false)
	makePart(boxModel, "GembokKuningan", Vector3.new(0.16, 0.18, 0.09), standCf * CFrame.new(0, 3.16, -0.82), BRASS_LOCK, Enum.Material.Metal, false)

	local bsg = Instance.new("SurfaceGui")
	bsg.Name = "LabelKotakApresiasi"
	bsg.Face = Enum.NormalId.Front
	bsg.CanvasSize = Vector2.new(260, 220)
	bsg.Parent = body
	local plate = Instance.new("Frame")
	plate.Size = UDim2.new(0.84, 0, 0.42, 0)
	plate.Position = UDim2.new(0.08, 0, 0.48, 0)
	plate.BackgroundColor3 = KAMPUNG_GREEN
	plate.BorderSizePixel = 0
	plate.Parent = bsg
	local plateCorner = Instance.new("UICorner")
	plateCorner.CornerRadius = UDim.new(0, 10)
	plateCorner.Parent = plate
	local plateStroke = Instance.new("UIStroke")
	plateStroke.Color = KAMPUNG_GOLD
	plateStroke.Thickness = 3
	plateStroke.Parent = plate
	local plateTxt = Instance.new("TextLabel")
	plateTxt.Size = UDim2.new(1, -12, 1, -10)
	plateTxt.Position = UDim2.fromOffset(6, 5)
	plateTxt.BackgroundTransparency = 1
	plateTxt.Font = Enum.Font.GothamBlack
	plateTxt.TextScaled = true
	plateTxt.TextWrapped = true
	plateTxt.TextColor3 = CREAM_PAPER
	plateTxt.Text = "KOTAK APRESIASI\nDukung Pengembang • Sukarela"
	plateTxt.Parent = plate

	addPrompt(body, "Dukung Pengembang", "Kotak Apresiasi (Sukarela)", 7, function(pl)
		fireOpenCatalog(pl, "donasi", "kotak_donasi")
	end)

	-- 2. Poster Promo Dinding menempel rata di tembok belakang kanan (sebelah KalenderWarga2026)
	local posterPos = Vector3.new(emp.Position.X, floorTopY + 7.56, emp.Position.Z) + fwd * backWallF + right * 16.5
	local posterCf = CFrame.lookAt(posterPos, posterPos + fwd)
	makePart(folder, "PosterPromoMitraFrame", Vector3.new(2.56, 3.16, 0.06), posterCf * CFrame.new(0, 0, 0.03), WOOD_DARK, Enum.Material.Wood, false)
	local poster = makePart(folder, "PosterPromoMitra", Vector3.new(2.4, 3.0, 0.12), posterCf, CREAM_PAPER, Enum.Material.SmoothPlastic, false)
	local psg = Instance.new("SurfaceGui")
	psg.Face = Enum.NormalId.Front
	psg.CanvasSize = Vector2.new(240, 300)
	psg.Parent = poster
	local pBg = Instance.new("Frame")
	pBg.Size = UDim2.fromScale(1, 1)
	pBg.BackgroundColor3 = CREAM_PAPER
	pBg.BorderSizePixel = 0
	pBg.Parent = psg
	local pSt = Instance.new("UIStroke")
	pSt.Color = KAMPUNG_GREEN
	pSt.Thickness = 5
	pSt.Parent = pBg
	local pTxt = Instance.new("TextLabel")
	pTxt.Size = UDim2.new(1, -16, 1, -20)
	pTxt.Position = UDim2.fromOffset(8, 10)
	pTxt.BackgroundTransparency = 1
	pTxt.Font = Enum.Font.GothamBlack
	pTxt.TextSize = 20
	pTxt.TextWrapped = true
	pTxt.TextColor3 = KAMPUNG_GREEN
	pTxt.Text = "SPANDUK PROMO\n+50% KOMISI\n\n30 Menit Asli\natau\n1 Jam Asli!"
	pTxt.Parent = pBg
	addPrompt(poster, "Lihat Promo & Bekal", "Poster Promo Loket", 11, function(pl)
		fireOpenCatalog(pl, "bekal", "poster_dinding")
	end)
end

function MonetizationWorldService.clearPlotProps(plotIndex: number)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end
	local old = plot:FindFirstChild("MitraTouchpoints")
	if old then
		old:Destroy()
	end
	local decor = plot:FindFirstChild("MitraDecorFolder")
	if decor then
		decor:Destroy()
	end
end

function MonetizationWorldService.init(remotes: Folder)
	if initialized then
		return
	end
	initialized = true
	remotesFolder = remotes

	local old = Workspace:FindFirstChild("MonetizationWorldProps")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "MonetizationWorldProps"
	f.Parent = Workspace
	worldFolder = f

	buildDonorBoard(f)
	buildNpcSalesMasHendri(f)
	buildGazeboMitraVIP(f)

	MonetizationService.onDonorBoardUpdated(refreshDonorBoardUI)
	refreshDonorBoardUI(MonetizationService.getDonorBoard())

	-- Refresh Papan Donatur berkala 60 dtk (ramah kuota OrderedDataStore)
	task.spawn(function()
		while true do
			task.wait(60)
			if #Players:GetPlayers() > 0 then
				MonetizationService.refreshDonorBoard(false)
			end
		end
	end)

	local _ = MonetizationConfig
end

return MonetizationWorldService
