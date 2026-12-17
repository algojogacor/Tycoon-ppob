-- build_mega_kampung_03_plots.luau
-- Fase 2 Mega-Kampung (760x760)
-- Langkah 3: Bangun ulang 6 kavling loket PPOB 68x56 studs yang dapat diperluas (Plot_1..Plot_6)
-- dengan ModelStreamingMode = Persistent, Starter Ruko bergeser ke kiri (-12, 0, +1.5),
-- ExpansionZones (LahanEkspansi_1/2 + ExpansionWing_1/2 pre-built & hidden dgn OrigTransparency/OrigCanCollide),
-- Counters.Counter_2 & Counter_3, papan default "KAVLING LOKET KOSONG • <GANG>", serta optimasi part count.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cache = ServerStorage:FindFirstChild("_MegaCache")
assert(cache, "ServerStorage._MegaCache tidak ditemukan!")
local plotTemplate = cache:FindFirstChild("Plot_1_Template")
assert(plotTemplate and plotTemplate:IsA("Model"), "Plot_1_Template tidak ditemukan di _MegaCache!")

-- Also ensure ReplicatedStorage.Assets.Signs templates have zero real-world brand text (PLN/PDAM/BPJS -> parodi)
local signsFolder = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Signs")
if signsFolder then
	for _, d in ipairs(signsFolder:GetDescendants()) do
		if d:IsA("TextLabel") then
			local up = string.upper(d.Text)
			if string.find(up, "PLN") or string.find(up, "PDAM") or string.find(up, "BPJS") then
				d.Text = "Siap Diklaim Pemain Baru"
			elseif string.find(up, "LOKET") then
				d.Text = "KAVLING LOKET KOSONG"
			end
			d.AutoLocalize = false
		end
	end
end

local PLOT_SPECS = {
	{ index = 1, gang = "Gg. Masjid",  pos = Vector3.new(-62, 0.22, 190),  yaw = 0,   accent = Color3.fromRGB(22, 132, 76),  dark = Color3.fromRGB(18, 96, 54) },
	{ index = 2, gang = "Gg. Kenanga", pos = Vector3.new(62, 0.22, 190),   yaw = 0,   accent = Color3.fromRGB(32, 108, 178), dark = Color3.fromRGB(22, 78, 134) },
	{ index = 3, gang = "Gg. Sawah",   pos = Vector3.new(136, 0.22, 0),    yaw = -90, accent = Color3.fromRGB(184, 62, 46),  dark = Color3.fromRGB(138, 44, 32) },
	{ index = 4, gang = "Gg. Mawar",   pos = Vector3.new(62, 0.22, -190),  yaw = 180, accent = Color3.fromRGB(198, 136, 22), dark = Color3.fromRGB(148, 98, 14) },
	{ index = 5, gang = "Gg. Cempaka", pos = Vector3.new(-62, 0.22, -190), yaw = 180, accent = Color3.fromRGB(196, 88, 28),  dark = Color3.fromRGB(148, 62, 18) },
	{ index = 6, gang = "Gg. Melati",  pos = Vector3.new(-136, 0.22, 0),   yaw = 90,  accent = Color3.fromRGB(122, 58, 158), dark = Color3.fromRGB(88, 40, 118) },
}

local function makeLocalPart(parent, originCf, name, size, localCf, color, material, transparency, canCollide)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = originCf * localCf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = if canCollide == nil then true else canCollide
	p.CanQuery = p.CanCollide or p.Transparency < 0.99
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeAnchorPart(parent, originCf, name, size, localCf)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = originCf * localCf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function addBoardGui(part, face, title, subtitle, bgColor, titleColor)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "BoardGui"
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0.2
	sg.Parent = part

	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = bgColor
	f.BorderSizePixel = 0
	f.Parent = sg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(246, 224, 152)
	stroke.Thickness = 4
	stroke.Parent = f

	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.Size = UDim2.new(0.92, 0, 0.54, 0)
	t.Position = UDim2.new(0.04, 0, 0.08, 0)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = titleColor or Color3.fromRGB(255, 250, 232)
	t.Text = title
	t.AutoLocalize = false
	t.Parent = f

	if subtitle then
		local s = Instance.new("TextLabel")
		s.Name = "Subtitle"
		s.Size = UDim2.new(0.92, 0, 0.30, 0)
		s.Position = UDim2.new(0.04, 0, 0.64, 0)
		s.BackgroundTransparency = 1
		s.Font = Enum.Font.GothamBold
		s.TextScaled = true
		s.TextColor3 = Color3.fromRGB(255, 234, 158)
		s.Text = subtitle
		s.AutoLocalize = false
		s.Parent = f
	end
end

local function cacheAndHideSubtree(root: Instance)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			d:SetAttribute("OrigTransparency", d.Transparency)
			d:SetAttribute("OrigCanCollide", d.CanCollide)
			d:SetAttribute("OrigCanQuery", d.CanQuery)
			d.Transparency = 1
			d.CanCollide = false
			d.CanQuery = false
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Light") then
			d:SetAttribute("OrigEnabled", (d :: any).Enabled)
			;(d :: any).Enabled = false
		elseif d:IsA("Decal") or d:IsA("Texture") then
			d:SetAttribute("OrigTransparency", d.Transparency)
			d.Transparency = 1
		end
	end
end

local function tagVisibleSubtree(root: Instance)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			d:SetAttribute("OrigTransparency", d.Transparency)
			d:SetAttribute("OrigCanCollide", d.CanCollide)
			d:SetAttribute("OrigCanQuery", d.CanQuery)
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Light") then
			d:SetAttribute("OrigEnabled", (d :: any).Enabled)
		end
	end
end

-- Build a clean, lightweight 10-part Indonesian standing fan (replaces heavy 118-part branded fan)
local function buildCleanFan(parent, originCf, localPos)
	local m = Instance.new("Model")
	m.Name = "KipasAnginBerdiri"
	local baseCf = originCf * CFrame.new(localPos)
	makeLocalPart(m, baseCf, "AlasKipas", Vector3.new(1.6, 0.25, 1.6), CFrame.new(0, 0.125, 0), Color3.fromRGB(236, 240, 242), Enum.Material.SmoothPlastic, 0, true)
	makeLocalPart(m, baseCf, "TiangKipas", Vector3.new(0.22, 3.6, 0.22), CFrame.new(0, 2.0, 0), Color3.fromRGB(184, 192, 198), Enum.Material.Metal, 0, true)
	makeLocalPart(m, baseCf, "MotorKipas", Vector3.new(0.75, 0.75, 0.95), CFrame.new(0, 3.9, 0.35), Color3.fromRGB(48, 118, 168), Enum.Material.SmoothPlastic, 0, true)
	local cage = makeLocalPart(m, baseCf, "SangkarKipas", Vector3.new(0.32, 1.9, 1.9), CFrame.new(0, 3.9, -0.25) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(224, 228, 232), Enum.Material.Metal, 0.55, false)
	cage.Shape = Enum.PartType.Cylinder
	for i = 0, 2 do
		local a = math.rad(i * 120 + 20)
		makeLocalPart(m, baseCf, "Baling_" .. (i + 1), Vector3.new(0.32, 0.78, 0.08), CFrame.new(0, 3.9, -0.22) * CFrame.Angles(0, 0, a) * CFrame.new(0, 0.36, 0), Color3.fromRGB(62, 152, 204), Enum.Material.SmoothPlastic, 0, false)
	end
	makeLocalPart(m, baseCf, "TutupTengah", Vector3.new(0.35, 0.35, 0.18), CFrame.new(0, 3.9, -0.34), Color3.fromRGB(246, 244, 236), Enum.Material.SmoothPlastic, 0, false)
	m.Parent = parent
end

local function buildMasterExpandablePlot(): Model
	local plot = plotTemplate:Clone()
	plot.Name = "Plot_Master68x56"
	plot.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	-- Normalize master to world origin with LookVector=(0,0,-1) (Plot_1 already has Identity orientation!)
	local oldPg = plot:FindFirstChild("PlotGround") :: BasePart
	assert(oldPg, "PlotGround missing in template")
	local oldCf = oldPg.CFrame
	local targetOrigin = CFrame.new(0, 0.22, 0) -- identity: LookVector=(0,0,-1), RightVector=(+1,0,0)
	local toOrigin = targetOrigin * oldCf:Inverse()

	-- Move ALL existing BaseParts to origin FIRST
	for _, d in ipairs(plot:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame = toOrigin * d.CFrame
			d.Anchored = true
		end
	end

	-- Optimize heavy starter props BEFORE shifting:
	local csp = plot:FindFirstChild("CreatorStoreProps")
	if csp then
		-- 1) Replace heavy 118-part branded KipasAnginBerdiri with crisp 8-part standing fan
		local oldFan = csp:FindFirstChild("KipasAnginBerdiri")
		if oldFan then
			oldFan:Destroy()
		end
		buildCleanFan(csp, targetOrigin, Vector3.new(-11.1, 0.45, 12.3))

		-- 2) Replace MotorWargaParkir2 (93 bp) with clean SepedaKeranjang (1 bp)
		local motor2 = csp:FindFirstChild("MotorWargaParkir2")
		if motor2 then
			motor2:Destroy()
		end
		local bikeTpl = cache:FindFirstChild("SepedaTemplate")
		if bikeTpl then
			local bike = bikeTpl:Clone()
			bike.Name = "SepedaTerasLoket"
			bike:PivotTo(CFrame.Angles(0, math.rad(28), 0))
			local bcf, bsz = bike:GetBoundingBox()
			local bot = Vector3.new(bcf.Position.X, bcf.Position.Y - bsz.Y * 0.5, bcf.Position.Z)
			bike:PivotTo(bike:GetPivot() + (Vector3.new(12.2, 0.42, -17.2) - bot))
			bike.Parent = csp
		end

		-- 3) Sanitize PosterLayananResmi (NO PLN / PDAM / BPJS real brands!)
		local poster = csp:FindFirstChild("PosterLayananResmi")
		if poster then
			for _, lbl in ipairs(poster:GetDescendants()) do
				if lbl:IsA("TextLabel") then
					local up = string.upper(lbl.Text)
					if string.find(up, "PLN") or string.find(up, "PDAM") or string.find(up, "BPJS") then
						lbl.Text = "PULSA • TOKEN SETRUM • AIR TIRTA • IURAN SEHAT • DOMPETKILAT"
					end
					lbl.AutoLocalize = false
				end
			end
		end
	end

	-- Remove old narrow 44x38 side fences inside RukoArchitecture (will be replaced by full 68x56 kavling border!)
	local rukoArch = plot:FindFirstChild("RukoArchitecture")
	if rukoArch then
		for _, c in ipairs(rukoArch:GetChildren()) do
			if c.Name == "PagarBataSamping" or c.Name == "TopiPagarBata" then
				c:Destroy()
			end
		end
	end

	-- Shift EVERYTHING (except PlotGround) by local (-12.0, 0, +1.5) so Starter Ruko sits cleanly on the left 60%!
	local starterShift = Vector3.new(-12.0, 0, 1.5)
	for _, d in ipairs(plot:GetDescendants()) do
		if d:IsA("BasePart") and d ~= oldPg then
			d.CFrame = d.CFrame + starterShift
		end
	end

	-- Resize PlotGround to FULL 68 x 0.4 x 56 (topY = 0.42)
	oldPg.Size = Vector3.new(68, 0.4, 56)
	oldPg.CFrame = targetOrigin
	oldPg.Material = Enum.Material.Concrete
	oldPg.Color = Color3.fromRGB(198, 190, 174)
	plot.PrimaryPart = oldPg

	-- Reposition SpawnPoint & ExitPoint cleanly at front gang entrance of 68x56 kavling
	local sp = plot:FindFirstChild("SpawnPoint")
	if sp and sp:IsA("BasePart") then
		sp.CFrame = targetOrigin * CFrame.new(-24.0, 0.5, -27.2)
	end
	local ep = plot:FindFirstChild("ExitPoint")
	if ep and ep:IsA("BasePart") then
		ep.CFrame = targetOrigin * CFrame.new(24.0, 0.5, -27.2)
	end

	-- =========================================================================
	-- FULL 68x56 KAVLING COURTYARD BORDER, FRONT ENTRY BRIDGE & BACK PATIO
	-- =========================================================================
	local borderFolder = Instance.new("Folder")
	borderFolder.Name = "KavlingBorder68x56"
	local brickCol = Color3.fromRGB(186, 106, 76)
	local capCol = Color3.fromRGB(244, 236, 218)
	local hedgeCol = Color3.fromRGB(64, 128, 56)

	-- Left & Right low brick walls (X = ±33.6, Z = -27.6..+27.6)
	for _, sx in ipairs({ -33.6, 33.6 }) do
		makeLocalPart(borderFolder, targetOrigin, "PagarKavlingSamping", Vector3.new(0.7, 2.2, 55.2), CFrame.new(sx, 1.3, 0), brickCol, Enum.Material.Brick, 0, true)
		makeLocalPart(borderFolder, targetOrigin, "TopiPagarKavling", Vector3.new(1.0, 0.24, 55.6), CFrame.new(sx, 2.52, 0), capCol, Enum.Material.Concrete, 0, true)
		makeLocalPart(borderFolder, targetOrigin, "HedgeKavling", Vector3.new(1.2, 1.4, 48.0), CFrame.new(sx + (sx < 0 and 1.0 or -1.0), 0.9, 2.0), hedgeCol, Enum.Material.Grass, 0, false)
	end
	-- Rear brick wall (Z = +27.6, X = -33.6..+33.6)
	makeLocalPart(borderFolder, targetOrigin, "PagarKavlingBelakang", Vector3.new(67.9, 2.6, 0.7), CFrame.new(0, 1.5, 27.6), brickCol, Enum.Material.Brick, 0, true)
	makeLocalPart(borderFolder, targetOrigin, "TopiPagarBelakang", Vector3.new(68.2, 0.24, 1.0), CFrame.new(0, 2.92, 27.6), capCol, Enum.Material.Concrete, 0, true)
	-- Front entrance corner gate pillars (X = ±33.3, Z = -27.5) + short flanking wings leaving 48-stud wide open entrance!
	for _, sx in ipairs({ -33.3, 33.3 }) do
		makeLocalPart(borderFolder, targetOrigin, "PilarGerbangKavling", Vector3.new(1.6, 3.8, 1.6), CFrame.new(sx, 2.1, -27.5), capCol, Enum.Material.Concrete, 0, true)
		makeLocalPart(borderFolder, targetOrigin, "TopiPilarGerbang", Vector3.new(2.0, 0.35, 2.0), CFrame.new(sx, 4.15, -27.5), brickCol, Enum.Material.Brick, 0, true)
		local wingX = if sx < 0 then -28.6 else 28.6
		makeLocalPart(borderFolder, targetOrigin, "SayapPagarDepan", Vector3.new(8.2, 1.7, 0.65), CFrame.new(wingX, 1.05, -27.5), brickCol, Enum.Material.Brick, 0, true)
		makeLocalPart(borderFolder, targetOrigin, "TopiSayapDepan", Vector3.new(8.4, 0.22, 0.9), CFrame.new(wingX, 2.0, -27.5), capCol, Enum.Material.Concrete, 0, true)
	end
	-- Front concrete entry apron bridging into the gang cobble (Z = -29.6, width 46)
	makeLocalPart(borderFolder, targetOrigin, "JembatanMasukKavling", Vector3.new(46.0, 0.28, 3.4), CFrame.new(0, 0.04, -29.5), Color3.fromRGB(168, 164, 156), Enum.Material.Concrete, 0, true)
	borderFolder.Parent = plot

	-- =========================================================================
	-- EXPANSION ZONES (Right side of 68x56 Kavling: X = +9.5 .. +31.5)
	-- =========================================================================
	local expZones = Instance.new("Folder")
	expZones.Name = "ExpansionZones"

	-- Helper to build demarcated LahanEkspansi stake preview
	local function buildLahanPreview(folderName, cx, cz, w, d, boardTitle, boardSub)
		local f = Instance.new("Folder")
		f.Name = folderName
		-- Gravel/paved expansion pad (slightly raised above PlotGround topY=0.42 -> topY=0.47)
		makeLocalPart(f, targetOrigin, "LantaiLahanEkspansi", Vector3.new(w, 0.14, d), CFrame.new(cx, 0.28, cz), Color3.fromRGB(186, 174, 152), Enum.Material.Pebble, 0, true)
		-- 4 corner wooden patok posts + yellow-white rope rails
		local hw, hd = w * 0.5 - 0.6, d * 0.5 - 0.6
		local corners = { { -hw, -hd }, { hw, -hd }, { hw, hd }, { -hw, hd } }
		for i, c in ipairs(corners) do
			makeLocalPart(f, targetOrigin, "PatokKayu_" .. i, Vector3.new(0.45, 3.0, 0.45), CFrame.new(cx + c[1], 1.75, cz + c[2]), Color3.fromRGB(134, 88, 48), Enum.Material.Wood, 0, true)
			makeLocalPart(f, targetOrigin, "UjungPatok_" .. i, Vector3.new(0.48, 0.55, 0.48), CFrame.new(cx + c[1], 3.05, cz + c[2]), Color3.fromRGB(242, 198, 36), Enum.Material.SmoothPlastic, 0, false)
		end
		-- Rope/ribbon lines between patoks (yellow-white caution barrier)
		makeLocalPart(f, targetOrigin, "TaliBatasDepan", Vector3.new(w - 1.2, 0.16, 0.16), CFrame.new(cx, 2.45, cz - hd), Color3.fromRGB(244, 204, 42), Enum.Material.SmoothPlastic, 0, false)
		makeLocalPart(f, targetOrigin, "TaliBatasBelakang", Vector3.new(w - 1.2, 0.16, 0.16), CFrame.new(cx, 2.45, cz + hd), Color3.fromRGB(244, 204, 42), Enum.Material.SmoothPlastic, 0, false)
		makeLocalPart(f, targetOrigin, "TaliBatasKanan", Vector3.new(0.16, 0.16, d - 1.2), CFrame.new(cx + hw, 2.45, cz), Color3.fromRGB(248, 246, 236), Enum.Material.SmoothPlastic, 0, false)
		makeLocalPart(f, targetOrigin, "TaliBatasKiri", Vector3.new(0.16, 0.16, d - 1.2), CFrame.new(cx - hw, 2.45, cz), Color3.fromRGB(248, 246, 236), Enum.Material.SmoothPlastic, 0, false)
		-- Stacked red bricks & wooden pallet (authentic Indonesian expansion site!)
		makeLocalPart(f, targetOrigin, "TumpukanBata", Vector3.new(3.6, 1.3, 2.2), CFrame.new(cx + hw - 3.2, 1.0, cz + hd - 3.0), Color3.fromRGB(178, 84, 58), Enum.Material.Brick, 0, true)
		makeLocalPart(f, targetOrigin, "PaletKayu", Vector3.new(3.8, 0.35, 2.8), CFrame.new(cx - hw + 3.4, 0.55, cz + hd - 3.2), Color3.fromRGB(148, 108, 66), Enum.Material.WoodPlanks, 0, true)
		-- Readable Bahasa Indonesia Wooden Signboard facing front (-Z)
		makeLocalPart(f, targetOrigin, "TiangPapanKiri", Vector3.new(0.35, 5.6, 0.35), CFrame.new(cx - 4.4, 3.05, cz - 1.5), Color3.fromRGB(112, 74, 42), Enum.Material.Wood, 0, true)
		makeLocalPart(f, targetOrigin, "TiangPapanKanan", Vector3.new(0.35, 5.6, 0.35), CFrame.new(cx + 4.4, 3.05, cz - 1.5), Color3.fromRGB(112, 74, 42), Enum.Material.Wood, 0, true)
		local board = makeLocalPart(f, targetOrigin, "PapanLahanEkspansi", Vector3.new(11.4, 3.4, 0.35), CFrame.new(cx, 5.2, cz - 1.5), Color3.fromRGB(118, 76, 42), Enum.Material.WoodPlanks, 0, true)
		addBoardGui(board, Enum.NormalId.Front, boardTitle, boardSub, Color3.fromRGB(34, 78, 52), Color3.fromRGB(255, 250, 228))
		addBoardGui(board, Enum.NormalId.Back, boardTitle, boardSub, Color3.fromRGB(34, 78, 52), Color3.fromRGB(255, 250, 228))
		tagVisibleSubtree(f)
		f.Parent = expZones
	end

	-- LahanEkspansi_1: Front-right (X = +9.5..+31.5 -> cx=+20.5, w=22; Z = -13.5..+6.5 -> cz=-3.5, d=20)
	buildLahanPreview(
		"LahanEkspansi_1",
		20.5, -3.5, 22, 20,
		"LAHAN PERLUASAN TAHAP 1 • Sayap Meja Pegawai #2",
		"Beli Upgrade 'Perluasan Bangunan' untuk Membuka Sayap Kanan!"
	)

	-- LahanEkspansi_2: Rear-right (X = +9.5..+31.5 -> cx=+20.5, w=22; Z = +7.5..+25.5 -> cz=+16.5, d=18)
	buildLahanPreview(
		"LahanEkspansi_2",
		20.5, 16.5, 22, 18,
		"LAHAN PERLUASAN TAHAP 2 • Ruang VIP & Meja Pegawai #3",
		"Perluasan Ruko Modern + Ruang Tunggu Ber-AC & Meja #3!"
	)

	-- =========================================================================
	-- PRE-BUILT EXPANSION WING 1 (Sayap Meja Pegawai #2, hidden by default)
	-- =========================================================================
	local wing1 = Instance.new("Folder")
	wing1.Name = "ExpansionWing_1"
	local accentDef = Color3.fromRGB(22, 132, 76)
	local darkDef = Color3.fromRGB(18, 96, 54)
	local creamWall = Color3.fromRGB(248, 241, 224)

	-- Ceramic floor seamless with starter ruko
	makeLocalPart(wing1, targetOrigin, "Wing1_Floor", Vector3.new(23.5, 0.32, 20.5), CFrame.new(19.5, 0.36, -3.5), Color3.fromRGB(244, 238, 224), Enum.Material.Marble, 0, true)
	-- Right exterior wall with big storefront glass window
	makeLocalPart(wing1, targetOrigin, "Wing1_WallRightLow", Vector3.new(0.85, 4.0, 20.5), CFrame.new(31.0, 2.5, -3.5), accentDef, Enum.Material.Concrete, 0, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_WallRightUp", Vector3.new(0.85, 4.8, 20.5), CFrame.new(31.0, 12.2, -3.5), creamWall, Enum.Material.Concrete, 0, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_GlassRight", Vector3.new(0.24, 5.4, 15.0), CFrame.new(31.0, 7.2, -3.5), Color3.fromRGB(186, 224, 236), Enum.Material.Glass, 0.42, true)
	-- Corner pillars
	for _, pz in ipairs({ -13.4, 6.4 }) do
		makeLocalPart(wing1, targetOrigin, "Wing1_Pillar", Vector3.new(1.3, 14.2, 1.3), CFrame.new(31.0, 7.6, pz), creamWall, Enum.Material.Concrete, 0, true)
		makeLocalPart(wing1, targetOrigin, "Wing1_PillarBase", Vector3.new(1.5, 3.4, 1.5), CFrame.new(31.0, 2.2, pz), accentDef, Enum.Material.Concrete, 0, true)
	end
	-- Front glass showcase + wide open customer entrance
	makeLocalPart(wing1, targetOrigin, "Wing1_FrontHeader", Vector3.new(23.5, 3.8, 0.85), CFrame.new(19.5, 12.6, -13.4), creamWall, Enum.Material.Concrete, 0, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_FrontGlass", Vector3.new(10.5, 6.4, 0.24), CFrame.new(25.2, 7.2, -13.4), Color3.fromRGB(186, 224, 236), Enum.Material.Glass, 0.40, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_FrontLowWall", Vector3.new(10.8, 3.6, 0.85), CFrame.new(25.2, 2.3, -13.4), accentDef, Enum.Material.Concrete, 0, true)
	-- Rear divider wall (with doorway into Wing 2)
	makeLocalPart(wing1, targetOrigin, "Wing1_BackWallL", Vector3.new(7.5, 14.0, 0.85), CFrame.new(12.5, 7.5, 6.4), creamWall, Enum.Material.Concrete, 0, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_BackWallR", Vector3.new(7.5, 14.0, 0.85), CFrame.new(27.2, 7.5, 6.4), creamWall, Enum.Material.Concrete, 0, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_BackHeader", Vector3.new(8.2, 4.5, 0.85), CFrame.new(19.8, 12.2, 6.4), creamWall, Enum.Material.Concrete, 0, true)
	-- Roof deck + matching striped front awning (AccentColor tagged!)
	makeLocalPart(wing1, targetOrigin, "Wing1_Roof", Vector3.new(25.0, 0.65, 22.0), CFrame.new(19.6, 14.9, -3.4), darkDef, Enum.Material.Metal, 0, true):SetAttribute("PlotTint", "dark")
	for i = 0, 5 do
		local c = if i % 2 == 0 then accentDef else Color3.fromRGB(250, 244, 228)
		local p = makeLocalPart(wing1, targetOrigin, "Wing1_Kanopi_" .. (i + 1), Vector3.new(3.8, 0.22, 6.6), CFrame.new(10.2 + i * 3.8, 11.8, -16.2) * CFrame.Angles(math.rad(-14), 0, 0), c, Enum.Material.Fabric, 0, false)
		if i % 2 == 0 then p:SetAttribute("PlotTint", "accent") end
	end
	-- Interior Counter_2 Desk + Glass Partition + Staff Chair + Desktop PC/Printer Visuals + Sign
	makeLocalPart(wing1, targetOrigin, "Wing1_DeskBody", Vector3.new(10.5, 3.3, 3.0), CFrame.new(20.5, 2.15, -4.5), Color3.fromRGB(142, 96, 58), Enum.Material.WoodPlanks, 0, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_DeskTop", Vector3.new(11.0, 0.25, 3.4), CFrame.new(20.5, 3.9, -4.5), Color3.fromRGB(246, 242, 232), Enum.Material.Marble, 0, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_DeskGlass", Vector3.new(9.8, 2.2, 0.16), CFrame.new(20.5, 5.1, -5.8), Color3.fromRGB(196, 230, 242), Enum.Material.Glass, 0.48, false)
	local w1Sign = makeLocalPart(wing1, targetOrigin, "Wing1_Banner", Vector3.new(10.2, 1.5, 0.2), CFrame.new(20.5, 10.6, -13.95), accentDef, Enum.Material.SmoothPlastic, 0, false)
	w1Sign:SetAttribute("PlotTint", "accent")
	addBoardGui(w1Sign, Enum.NormalId.Front, "SAYAP MEJA PEGAWAI #2", "LAYANAN CEPAT PPOB", accentDef, Color3.fromRGB(255, 252, 236))
	-- Staff chair & computer monitor visual on Counter_2
	makeLocalPart(wing1, targetOrigin, "Wing1_ChairSeat", Vector3.new(2.0, 0.3, 2.0), CFrame.new(20.5, 1.9, -0.5), Color3.fromRGB(48, 54, 62), Enum.Material.SmoothPlastic, 0, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_ChairBack", Vector3.new(2.0, 2.2, 0.3), CFrame.new(20.5, 3.1, 0.4), Color3.fromRGB(48, 54, 62), Enum.Material.SmoothPlastic, 0, true)
	makeLocalPart(wing1, targetOrigin, "Wing1_Monitor", Vector3.new(2.4, 1.6, 0.25), CFrame.new(18.5, 4.9, -4.3), Color3.fromRGB(36, 40, 46), Enum.Material.SmoothPlastic, 0, false)
	makeLocalPart(wing1, targetOrigin, "Wing1_Printer", Vector3.new(1.8, 0.9, 1.5), CFrame.new(22.6, 4.5, -4.3), Color3.fromRGB(224, 218, 204), Enum.Material.SmoothPlastic, 0, false)
	-- Tag accent parts for per-plot recolor
	for _, nm in ipairs({ "Wing1_WallRightLow", "Wing1_PillarBase", "Wing1_FrontLowWall" }) do
		for _, c in ipairs(wing1:GetChildren()) do
			if c.Name == nm then c:SetAttribute("PlotTint", "accent") end
		end
	end
	wing1.Parent = expZones

	-- =========================================================================
	-- PRE-BUILT EXPANSION WING 2 (Ruang VIP & Meja Pegawai #3, hidden by default)
	-- =========================================================================
	local wing2 = Instance.new("Folder")
	wing2.Name = "ExpansionWing_2"
	makeLocalPart(wing2, targetOrigin, "Wing2_Floor", Vector3.new(23.5, 0.32, 19.0), CFrame.new(19.5, 0.36, 15.8), Color3.fromRGB(246, 240, 228), Enum.Material.Marble, 0, true)
	makeLocalPart(wing2, targetOrigin, "Wing2_WallRightLow", Vector3.new(0.85, 4.0, 19.0), CFrame.new(31.0, 2.5, 15.8), accentDef, Enum.Material.Concrete, 0, true):SetAttribute("PlotTint", "accent")
	makeLocalPart(wing2, targetOrigin, "Wing2_WallRightUp", Vector3.new(0.85, 4.8, 19.0), CFrame.new(31.0, 12.2, 15.8), creamWall, Enum.Material.Concrete, 0, true)
	makeLocalPart(wing2, targetOrigin, "Wing2_GlassRight", Vector3.new(0.24, 5.4, 14.0), CFrame.new(31.0, 7.2, 15.8), Color3.fromRGB(186, 224, 236), Enum.Material.Glass, 0.40, true)
	makeLocalPart(wing2, targetOrigin, "Wing2_WallBack", Vector3.new(23.5, 14.2, 0.85), CFrame.new(19.5, 7.6, 25.0), creamWall, Enum.Material.Concrete, 0, true)
	makeLocalPart(wing2, targetOrigin, "Wing2_WallBackLow", Vector3.new(23.6, 4.0, 0.95), CFrame.new(19.5, 2.5, 25.0), accentDef, Enum.Material.Concrete, 0, true):SetAttribute("PlotTint", "accent")
	makeLocalPart(wing2, targetOrigin, "Wing2_Roof", Vector3.new(25.0, 0.65, 20.5), CFrame.new(19.6, 14.9, 15.8), darkDef, Enum.Material.Metal, 0, true):SetAttribute("PlotTint", "dark")
	-- Counter_3 Desk + VIP Waiting Lounge Sofa + Coffee Table + Wall AC
	makeLocalPart(wing2, targetOrigin, "Wing2_DeskBody", Vector3.new(9.5, 3.3, 2.8), CFrame.new(16.5, 2.15, 16.5), Color3.fromRGB(134, 88, 52), Enum.Material.WoodPlanks, 0, true)
	makeLocalPart(wing2, targetOrigin, "Wing2_DeskTop", Vector3.new(10.0, 0.25, 3.2), CFrame.new(16.5, 3.9, 16.5), Color3.fromRGB(248, 244, 234), Enum.Material.Marble, 0, true)
	makeLocalPart(wing2, targetOrigin, "Wing2_Monitor", Vector3.new(2.4, 1.6, 0.25), CFrame.new(15.0, 4.9, 16.6), Color3.fromRGB(36, 40, 46), Enum.Material.SmoothPlastic, 0, false)
	makeLocalPart(wing2, targetOrigin, "Wing2_Printer", Vector3.new(1.8, 0.9, 1.5), CFrame.new(18.2, 4.5, 16.6), Color3.fromRGB(224, 218, 204), Enum.Material.SmoothPlastic, 0, false)
	-- VIP Lounge Sofa & Coffee Table
	makeLocalPart(wing2, targetOrigin, "Wing2_VipSofaSeat", Vector3.new(3.0, 1.4, 8.2), CFrame.new(28.2, 1.2, 15.5), Color3.fromRGB(64, 92, 118), Enum.Material.Fabric, 0, true)
	makeLocalPart(wing2, targetOrigin, "Wing2_VipSofaBack", Vector3.new(0.8, 2.6, 8.2), CFrame.new(29.4, 2.5, 15.5), Color3.fromRGB(54, 78, 102), Enum.Material.Fabric, 0, true)
	makeLocalPart(wing2, targetOrigin, "Wing2_VipTable", Vector3.new(2.6, 1.3, 5.2), CFrame.new(24.8, 1.15, 15.5), Color3.fromRGB(154, 108, 66), Enum.Material.Wood, 0, true)
	makeLocalPart(wing2, targetOrigin, "Wing2_ACUnit", Vector3.new(4.2, 1.2, 1.0), CFrame.new(22.0, 11.4, 24.1), Color3.fromRGB(242, 244, 246), Enum.Material.SmoothPlastic, 0, false)
	local w2Sign = makeLocalPart(wing2, targetOrigin, "Wing2_VipPlaque", Vector3.new(9.2, 2.2, 0.2), CFrame.new(16.5, 8.4, 24.45), accentDef, Enum.Material.SmoothPlastic, 0, false)
	w2Sign:SetAttribute("PlotTint", "accent")
	addBoardGui(w2Sign, Enum.NormalId.Front, "RUANG VIP & MEJA PEGAWAI #3", "KOMISI +45% • LAYANAN PRIORITAS", accentDef, Color3.fromRGB(255, 250, 224))
	wing2.Parent = expZones

	expZones.Parent = plot

	-- =========================================================================
	-- COUNTERS.COUNTER_2 & COUNTERS.COUNTER_3 (server/client compatible anchors)
	-- =========================================================================
	local counters = plot:FindFirstChild("Counters")
	if counters then
		local function addCounterAnchors(cName, deskX, deskZ, empZ, custZ)
			local old = counters:FindFirstChild(cName)
			if old then old:Destroy() end
			local cf = Instance.new("Folder")
			cf.Name = cName
			makeAnchorPart(cf, targetOrigin, "CustomerSpot", Vector3.new(2.6, 0.2, 2.6), CFrame.new(deskX, 0.62, custZ))
			makeAnchorPart(cf, targetOrigin, "EmployeeSpot", Vector3.new(8.5, 0.4, 5.5), CFrame.new(deskX, 0.62, empZ))
			makeAnchorPart(cf, targetOrigin, "InteractPart", Vector3.new(7.5, 3.4, 3.6), CFrame.new(deskX, 3.6, deskZ))
			makeAnchorPart(cf, targetOrigin, "PCAnchor", Vector3.new(2.2, 2.0, 1.8), CFrame.new(deskX - 2.0, 4.0, deskZ))
			makeAnchorPart(cf, targetOrigin, "PrinterAnchor", Vector3.new(2.2, 1.4, 1.8), CFrame.new(deskX + 2.1, 4.0, deskZ))
			makeAnchorPart(cf, targetOrigin, "QRISAnchor", Vector3.new(0.9, 1.2, 0.5), CFrame.new(deskX, 4.2, deskZ - 0.8))
			makeAnchorPart(cf, targetOrigin, "CashTrayAnchor", Vector3.new(1.6, 0.5, 1.0), CFrame.new(deskX, 4.1, deskZ + 0.6))
			makeAnchorPart(cf, targetOrigin, "CollectPad", Vector3.new(2.5, 0.2, 2.5), CFrame.new(deskX + 3.0, 0.62, empZ))
			cf.Parent = counters
		end
		addCounterAnchors("Counter_2", 20.5, -4.5, -0.5, -8.8)
		addCounterAnchors("Counter_3", 16.5, 16.5, 20.2, 12.2)
	end

	return plot
end

-- Helper to recolor a cloned master plot to each plot's unique Accent/Dark color & GangName
local function applyPlotIdentity(plot: Model, spec)
	local gangUpper = string.upper(spec.gang)
	local emptyTitle = "KAVLING LOKET KOSONG • " .. gangUpper
	local emptySub = "Siap Diklaim Pemain Baru"

	plot.Name = "Plot_" .. tostring(spec.index)
	plot:SetAttribute("PlotIndex", spec.index)
	plot:SetAttribute("GangName", spec.gang)
	plot:SetAttribute("OwnerUserId", 0)
	plot:SetAttribute("CustomLoketName", "")
	plot:SetAttribute("BrandTitle", emptyTitle)
	plot:SetAttribute("HasBuiltArchitecture", true)
	plot:SetAttribute("AccentColor", spec.accent)
	plot:SetAttribute("AccentDarkColor", spec.dark)

	-- Recolor green starter accents (22,132,76) & dark green (18,96,54) + tagged PlotTint parts
	local oldAccent = Color3.fromRGB(22, 132, 76)
	local oldDark = Color3.fromRGB(18, 96, 54)
	local function colorNear(a: Color3, b: Color3): boolean
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.08
	end

	for _, d in ipairs(plot:GetDescendants()) do
		if d:IsA("BasePart") then
			local tint = d:GetAttribute("PlotTint")
			if tint == "accent" then
				d.Color = spec.accent
			elseif tint == "dark" then
				d.Color = spec.dark
			elseif colorNear(d.Color, oldAccent) then
				d.Color = spec.accent
			elseif colorNear(d.Color, oldDark) then
				d.Color = spec.dark
			end
		end
	end

	-- Update PapanDepanKasir & VisualMounts.Sign to unclaimed default ("KAVLING LOKET KOSONG • <GANG>")
	local function setSignGui(container: Instance)
		for _, sg in ipairs(container:GetDescendants()) do
			if sg:IsA("SurfaceGui") then
				for _, f in ipairs(sg:GetDescendants()) do
					if f:IsA("Frame") and colorNear(f.BackgroundColor3, oldAccent) then
						f.BackgroundColor3 = spec.accent
					end
				end
				local labels = {}
				for _, l in ipairs(sg:GetDescendants()) do
					if l:IsA("TextLabel") then table.insert(labels, l) end
				end
				table.sort(labels, function(a, b)
					return a.Position.Y.Scale < b.Position.Y.Scale
				end)
				if labels[1] then
					labels[1].Text = emptyTitle
					labels[1].AutoLocalize = false
					labels[1]:SetAttribute("SignRole", "title")
				end
				if labels[2] then
					labels[2].Text = emptySub
					labels[2].AutoLocalize = false
					labels[2]:SetAttribute("SignRole", "subtitle")
				end
			end
		end
	end

	local vmSign = plot:FindFirstChild("VisualMounts") and plot.VisualMounts:FindFirstChild("Sign")
	if vmSign then setSignGui(vmSign) end
	local papanKasir = plot:FindFirstChild("CreatorStoreProps") and plot.CreatorStoreProps:FindFirstChild("PapanDepanKasir")
	if papanKasir then setSignGui(papanKasir) end

	-- Recolor wing banners background frames too BEFORE hiding
	local expZones = plot:FindFirstChild("ExpansionZones")
	if expZones then
		for _, wingName in ipairs({ "ExpansionWing_1", "ExpansionWing_2" }) do
			local w = expZones:FindFirstChild(wingName)
			if w then
				for _, f in ipairs(w:GetDescendants()) do
					if f:IsA("Frame") then
						f.BackgroundColor3 = spec.accent
					end
				end
				cacheAndHideSubtree(w)
			end
		end
	end

	-- Pivot to final world position & yaw
	plot:PivotTo(CFrame.new(spec.pos) * CFrame.Angles(0, math.rad(spec.yaw), 0))
end

-- Build master off-tree, clone 6 times, then replace Workspace.Plots cleanly
local master = buildMasterExpandablePlot()
local builtPlots = {}
for _, spec in ipairs(PLOT_SPECS) do
	local p = master:Clone()
	applyPlotIdentity(p, spec)
	table.insert(builtPlots, p)
end
master:Destroy()

local plotsFolder = Workspace:FindFirstChild("Plots")
if plotsFolder then
	plotsFolder:ClearAllChildren()
else
	plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = Workspace
end
task.wait()

local totalBP = 0
local summary = {}
for _, p in ipairs(builtPlots) do
	p.Parent = plotsFolder
	local bp = 0
	for _, d in ipairs(p:GetDescendants()) do
		if d:IsA("BasePart") then bp += 1 end
	end
	totalBP += bp
	local piv = p:GetPivot()
	table.insert(summary, string.format("%s(%s) pos=(%.0f,%.2f,%.0f) look=(%.1f,%.1f) bp=%d",
		p.Name, tostring(p:GetAttribute("GangName")), piv.Position.X, piv.Position.Y, piv.Position.Z, piv.LookVector.X, piv.LookVector.Z, bp))
end

return string.format("STEP 3 DONE: 6 Expandable 68x56 Plots built (total %d BaseParts):\n%s", totalBP, table.concat(summary, "\n"))
