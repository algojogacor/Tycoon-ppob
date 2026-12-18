--!strict
-- tools/prepublish_audit/fix_02_gapura_signs_props.luau
-- Pre-Publish Comprehensive 3D Audit — Category 2 Idempotent World Repair Script
-- Scope: Gapuras (4), RambuArahKayu (2 x 5 arms), HalteAngkot_AlunAlun, TuguJamKampung & TiangBenderaAlunAlun,
--        PortalGang_* (6), Bridges (3), DermagaPemancingKayu, SaungPetani_* (3), TiangDanKabel (44 poles + 44 flyers + 216 cables),
--        PropertiHidup (all 73 props), Plot parked scooters/bikes (Plot_1..Plot_6), and Landmark grounding/sunk-part hygiene
--        (RukoFotocopyDanLaundry -12.51 outlier + commercial aprons, BangkuWarungBuTini, BangkuPenontonBadminton,
--         AngkotParkir_Utara, GerobakBaksoLapangan, Poskamling_GgMelati).
--
-- Guardrails:
--   * Idempotent: safe to run multiple times in Edit mode; uses live vector/position checks and named container replacement.
--   * 0 scripts created or left in world props/ornaments; Anchored = true on 100% of BaseParts.
--   * CanCollide = false, CanQuery = false, CanTouch = false on small props, flyers, cables, overhead letters, and plot vehicles.
--   * Does NOT touch src/, MonetizationConfig, RumahWarga, PolishingGangWarga, or HidupkanBangunan.

local Workspace = game:GetService("Workspace")

local mapFolder = Workspace:FindFirstChild("Map")
assert(mapFolder, "[fix_02] Workspace.Map tidak ditemukan!")
local env = mapFolder:FindFirstChild("Environment")
assert(env, "[fix_02] Workspace.Map.Environment tidak ditemukan!")

local roadsFolder = env:FindFirstChild("RoadsAndGangs")
local riverFolder = env:FindFirstChild("SungaiSawahDanGapura")
local propFolder = env:FindFirstChild("PropertiHidup")
local tiangFolder = env:FindFirstChild("TiangDanKabel")
local landmarksFolder = env:FindFirstChild("LandmarksKampung")
local plotsFolder = Workspace:FindFirstChild("Plots")

-- Dedicated idempotent container inside RoadsAndGangs for Category 2 foundation aprons/plinths
local APRON_FOLDER_NAME = "PondasiOrnamen_Audit02"
if roadsFolder then
	local oldAprons = roadsFolder:FindFirstChild(APRON_FOLDER_NAME)
	if oldAprons then
		oldAprons:Destroy()
	end
end
local apronFolder = Instance.new("Folder")
apronFolder.Name = APRON_FOLDER_NAME
if roadsFolder then
	apronFolder.Parent = roadsFolder
else
	apronFolder.Parent = env
end

-- =========================================================================
-- GEOMETRY & RAYCAST HELPERS
-- =========================================================================
local function partWorldBounds(part: BasePart): (Vector3, Vector3)
	local cf = part.CFrame
	local half = part.Size * 0.5
	local r = cf.RightVector
	local u = cf.UpVector
	local l = cf.LookVector
	local ex = math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z
	local ey = math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z
	local ez = math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
	local pos = cf.Position
	return Vector3.new(pos.X - ex, pos.Y - ey, pos.Z - ez), Vector3.new(pos.X + ex, pos.Y + ey, pos.Z + ez)
end

local function computeVisibleWorldAABB(root: Instance): (boolean, Vector3, Vector3)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local found = false

	local function visit(inst: Instance)
		if inst:IsA("BasePart") and inst.Transparency < 0.95 then
			found = true
			local bMin, bMax = partWorldBounds(inst)
			if bMin.X < minX then minX = bMin.X end
			if bMin.Y < minY then minY = bMin.Y end
			if bMin.Z < minZ then minZ = bMin.Z end
			if bMax.X > maxX then maxX = bMax.X end
			if bMax.Y > maxY then maxY = bMax.Y end
			if bMax.Z > maxZ then maxZ = bMax.Z end
		end
	end

	visit(root)
	for _, d in ipairs(root:GetDescendants()) do
		visit(d)
	end

	if not found then
		return false, Vector3.zero, Vector3.zero
	end
	return true, Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
end

local function translateSubtree(root: Instance, delta: Vector3)
	if delta.Magnitude < 1e-4 then
		return
	end
	if root:IsA("Model") then
		root:PivotTo(root:GetPivot() + delta)
	elseif root:IsA("BasePart") then
		root.CFrame = root.CFrame + delta
	else
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CFrame = d.CFrame + delta
			end
		end
	end
end

local function rotateSubtreeAroundWorldPointY(root: Instance, pivotXZ: Vector3, yawRad: number)
	if math.abs(yawRad) < 1e-5 then
		return
	end
	local rotOrigin = CFrame.new(pivotXZ.X, 0, pivotXZ.Z)
	local transform = rotOrigin * CFrame.Angles(0, yawRad, 0) * rotOrigin:Inverse()
	if root:IsA("Model") then
		root:PivotTo(transform * root:GetPivot())
	elseif root:IsA("BasePart") then
		root.CFrame = transform * root.CFrame
	else
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CFrame = transform * d.CFrame
			end
		end
	end
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	canQuery: boolean?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = canCollide
	p.CanQuery = if canQuery == nil then canCollide else canQuery
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function sampleGroundTopY(x: number, z: number, startY: number, excludeInst: Instance?, alsoExcludeHouses: boolean?): (number, string)
	local excludes: { Instance } = {}
	if excludeInst then
		table.insert(excludes, excludeInst)
	end
	for _, nm in ipairs({ "PepohonanKampung", "TiangDanKabel", "WargaAmbient", "PropertiHidup", "HorizonPerbukitan", "PerimeterBarriers", "HidupkanBangunan" }) do
		local f = env:FindFirstChild(nm)
		if f and f ~= excludeInst then
			table.insert(excludes, f)
		end
	end
	if alsoExcludeHouses then
		local rw = env:FindFirstChild("RumahWarga")
		if rw and rw ~= excludeInst then
			table.insert(excludes, rw)
		end
	end
	local q = mapFolder:FindFirstChild("QuestNPCs")
	if q then table.insert(excludes, q) end
	local ex = mapFolder:FindFirstChild("ExchangePoints")
	if ex then table.insert(excludes, ex) end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludes
	params.IgnoreWater = true

	local curY = math.max(startY, 6.0)
	for _ = 1, 10 do
		local res = Workspace:Raycast(Vector3.new(x, curY, z), Vector3.new(0, -50, 0), params)
		if not res then
			break
		end
		local hit = res.Instance
		local hitNameLower = string.lower(hit.Name)
		local isWaterSheet = string.find(hitNameLower, "air") ~= nil or string.find(hitNameLower, "riak") ~= nil
		if hit:IsA("BasePart") and hit.Transparency < 0.95 and not isWaterSheet and res.Normal.Y > 0.65 then
			return res.Position.Y, hit.Name
		end
		table.insert(excludes, hit)
		params.FilterDescendantsInstances = excludes
		curY = res.Position.Y - 0.05
	end

	local bp = Workspace:FindFirstChild("Baseplate")
	if bp and bp:IsA("BasePart") then
		return bp.Position.Y + bp.Size.Y * 0.5, "Baseplate"
	end
	return -0.08, "Fallback"
end

local function seatModelToGround(inst: Instance, targetOffset: number?, alsoExcludeHouses: boolean?): number
	local ok, bMin, bMax = computeVisibleWorldAABB(inst)
	if not ok then
		return 0
	end
	local center = (bMin + bMax) * 0.5
	local gY, _ = sampleGroundTopY(center.X, center.Z, bMax.Y + 2.0, inst, alsoExcludeHouses)
	local desiredMinY = gY + (targetOffset or 0)
	local dy = desiredMinY - bMin.Y
	if math.abs(dy) > 0.004 then
		translateSubtree(inst, Vector3.new(0, dy, 0))
	end
	return dy
end

local function sanitizeSmallPropFlags(root: Instance, allowMainCollision: boolean?)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		else
			if d:IsA("Seat") or d:IsA("VehicleSeat") then
				d.Disabled = true
			end
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanTouch = false
				if not allowMainCollision then
					d.CanCollide = false
					d.CanQuery = false
				end
			end
		end
	end
	if root:IsA("Seat") or root:IsA("VehicleSeat") then
		root.Disabled = true
	end
	if root:IsA("BasePart") then
		root.Anchored = true
		root.CanTouch = false
		if not allowMainCollision then
			root.CanCollide = false
			root.CanQuery = false
		end
	end
end

-- =========================================================================
-- 1. FIX ALL 4 GRAND GAPURAS (ROTATE ACROSS BOULEVARDS, LEVEL LETTERS, ADD PLINTHS)
-- =========================================================================
local stats = {
	gapurasFixed = 0,
	gapuraLettersLeveled = 0,
	rambuPlanksFixed = 0,
	halteFixed = false,
	alunUnobstructed = false,
	bridgesFixed = 0,
	saungsFixed = 0,
	polesMoved = 0,
	polesGrounded = 0,
	flyersPinned = 0,
	cablesRebuilt = 0,
	sunkOutliersCleaned = 0,
	propsRelocated = 0,
	propsGrounded = 0,
	plotVehiclesFixed = 0,
	scriptsRemoved = 0,
}

local GAPURA_TARGETS = {
	{
		name = "GapuraUtara",
		targetCenterXZ = Vector3.new(0, 0, 358.0),
		inwardNormal = Vector3.new(0, 0, -1), -- "SELAMAT JALAN" faces South toward departing village traffic
		spanAxis = "X",
		pillarOffset = 24.3,
	},
	{
		name = "GapuraSelatan",
		targetCenterXZ = Vector3.new(0, 0, -358.0),
		inwardNormal = Vector3.new(0, 0, 1), -- "SELAMAT JALAN" faces North toward departing village traffic
		spanAxis = "X",
		pillarOffset = 24.3,
	},
	{
		name = "GapuraBarat",
		targetCenterXZ = Vector3.new(-358.0, 0, 52.0),
		inwardNormal = Vector3.new(1, 0, 0), -- "SELAMAT JALAN" faces East toward departing village traffic
		spanAxis = "Z",
		pillarOffset = 23.0,
	},
	{
		name = "GapuraTimur",
		-- Shifted from X=358 to X=372.4 so North/South pillars clear SawahTeraseringKampung Tier 3 (X<=370.0)!
		targetCenterXZ = Vector3.new(372.4, 0, 52.0),
		inwardNormal = Vector3.new(-1, 0, 0), -- "SELAMAT JALAN" faces West toward departing village traffic
		spanAxis = "Z",
		pillarOffset = 23.0,
	},
}

if riverFolder then
	for _, spec in ipairs(GAPURA_TARGETS) do
		local gapura = riverFolder:FindFirstChild(spec.name)
		if gapura then
			-- 1A. Build cobblestone roadside foundation pads bridging sidewalk edge to both Gapura pillars (topY = 0.20)
			if spec.spanAxis == "X" then
				for _, sgn in ipairs({ -1, 1 }) do
					makePart(
						apronFolder,
						"AlasPondasi_" .. spec.name .. (if sgn < 0 then "_W" else "_E"),
						Vector3.new(14.0, 0.30, 12.6),
						CFrame.new(spec.targetCenterXZ.X + sgn * 23.0, 0.05, spec.targetCenterXZ.Z),
						Color3.fromRGB(164, 156, 142),
						Enum.Material.Cobblestone,
						true,
						true
					)
				end
			else
				for _, sgn in ipairs({ -1, 1 }) do
					makePart(
						apronFolder,
						"AlasPondasi_" .. spec.name .. (if sgn < 0 then "_S" else "_N"),
						Vector3.new(12.6, 0.30, 14.0),
						CFrame.new(spec.targetCenterXZ.X, 0.05, spec.targetCenterXZ.Z + sgn * 23.0),
						Color3.fromRGB(164, 156, 142),
						Enum.Material.Cobblestone,
						true,
						true
					)
				end
			end

			-- 1B. Find letter 'J' (uni004A, unique to "SELAMAT JALAN") to determine exact current inward face normal
			local jLetter: BasePart? = nil
			for _, d in ipairs(gapura:GetDescendants()) do
				if d:IsA("BasePart") and d.Name == "uni004A" then
					jLetter = d
					break
				end
			end

			local ok, bMin, bMax = computeVisibleWorldAABB(gapura)
			if ok then
				local curCenter = (bMin + bMax) * 0.5
				if jLetter then
					local curLook = Vector3.new(jLetter.CFrame.LookVector.X, 0, jLetter.CFrame.LookVector.Z)
					if curLook.Magnitude > 1e-4 then
						curLook = curLook.Unit
						local tgt = spec.inwardNormal.Unit
						local dot = math.clamp(curLook:Dot(tgt), -1, 1)
						-- In right-handed Y-up (X,Y,Z), R_y(theta)*(x,0,z) = (x cos + z sin, 0, -x sin + z cos),
						-- so cur.Z*tgt.X - cur.X*tgt.Z = sin(theta).
						local sinTheta = curLook.Z * tgt.X - curLook.X * tgt.Z
						local yawDelta = math.atan2(sinTheta, dot)
						if math.abs(yawDelta) > 1e-4 then
							rotateSubtreeAroundWorldPointY(gapura, curCenter, yawDelta)
						end
					end
				end

				-- Re-measure bounds after rotation and snap XZ center + Y base (topY = 0.20 on AlasPondasi)
				local ok2, bMin2, bMax2 = computeVisibleWorldAABB(gapura)
				if ok2 then
					local c2 = (bMin2 + bMax2) * 0.5
					local shift = Vector3.new(
						spec.targetCenterXZ.X - c2.X,
						0.20 - bMin2.Y,
						spec.targetCenterXZ.Z - c2.Z
					)
					translateSubtree(gapura, shift)
				end

				-- 1C. Level micro-tilt on all 3D letters (uni*) and vertical pillars, and disable query/collision on high letters
				for _, d in ipairs(gapura:GetDescendants()) do
					if d:IsA("LuaSourceContainer") then
						d:Destroy()
						stats.scriptsRemoved += 1
					elseif d:IsA("BasePart") then
						d.Anchored = true
						d.CanTouch = false
						if string.sub(d.Name, 1, 3) == "uni" then
							d.CanCollide = false
							d.CanQuery = false
							-- Level any 0.164 deg pitch/roll tilt while preserving exact horizontal LookVector & Position
							local horizLook = Vector3.new(d.CFrame.LookVector.X, 0, d.CFrame.LookVector.Z)
							if horizLook.Magnitude > 0.5 and d.CFrame.UpVector.Y > 0.95 then
								local cleanLook = horizLook.Unit
								local cleanRight = cleanLook:Cross(Vector3.yAxis).Unit
								d.CFrame = CFrame.fromMatrix(d.Position, cleanRight, Vector3.yAxis, -cleanLook)
								stats.gapuraLettersLeveled += 1
							end
						elseif d.CFrame.UpVector.Y > 0.98 and d.CFrame.UpVector.Y < 0.999999 then
							-- Level 0.028 deg pillar micro-tilt without touching intentional 90-deg horizontal frame bars
							local horizLook = Vector3.new(d.CFrame.LookVector.X, 0, d.CFrame.LookVector.Z)
							if horizLook.Magnitude > 0.5 then
								local cleanLook = horizLook.Unit
								local cleanRight = cleanLook:Cross(Vector3.yAxis).Unit
								d.CFrame = CFrame.fromMatrix(d.Position, cleanRight, Vector3.yAxis, -cleanLook)
							end
						end
					end
				end

				stats.gapurasFixed += 1
			end
		end
	end
end

-- =========================================================================
-- 2. FIX RAMBU ARAH KAYU (BOTH FACES POINT TO TIP + TRUE WORLD BEARINGS + 3D CHEVRON TIPS)
-- =========================================================================
local RAMBU_SPECS = {
	RambuArahKayu_UtaraBarat = {
		pos = Vector3.new(-16.5, 0.30, 14.5),
		arms = {
			{ dest = "GG. MASJID & MUSHOLLA AGUNG", yaw = 150, bg = Color3.fromRGB(28, 108, 66) },
			{ dest = "PASAR & BANK TUKAR UANG",     yaw = -132, bg = Color3.fromRGB(168, 92, 26) },
			{ dest = "LAP. TENIS & TAMAN JOGGING",  yaw = 100, bg = Color3.fromRGB(36, 98, 152) },
			{ dest = "GG. MELATI & BALAI DESA",     yaw = 56,  bg = Color3.fromRGB(122, 58, 148) },
			{ dest = "GG. KENANGA & LOKET #2",      yaw = -161, bg = Color3.fromRGB(48, 86, 134) },
		},
	},
	RambuArahKayu_SelatanTimur = {
		pos = Vector3.new(16.5, 0.30, -14.5),
		arms = {
			{ dest = "GG. SAWAH, SUNGAI & SAWAH", yaw = -93,  bg = Color3.fromRGB(162, 62, 42) },
			{ dest = "GG. MAWAR & LOKET #4",      yaw = -10,  bg = Color3.fromRGB(172, 118, 24) },
			{ dest = "GG. CEMPAKA & SD NEGERI",   yaw = 48,   bg = Color3.fromRGB(176, 82, 32) },
			{ dest = "WARUNG BU TINI & PASAR",    yaw = -132, bg = Color3.fromRGB(32, 116, 72) },
			{ dest = "LAP. BULUTANGKIS WARGA",    yaw = -123, bg = Color3.fromRGB(38, 102, 156) },
		},
	},
}

local function setPlankFaceText(plank: BasePart, face: Enum.NormalId, text: string, bgCol: Color3)
	local existing: SurfaceGui? = nil
	for _, c in ipairs(plank:GetChildren()) do
		if c:IsA("SurfaceGui") and c.Face == face then
			existing = c
			break
		end
	end
	if not existing then
		local sg = Instance.new("SurfaceGui")
		sg.Name = "SignGui_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.LightInfluence = 0.2
		sg.Parent = plank
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = bgCol
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local lbl = Instance.new("TextLabel")
		lbl.Name = "Title"
		lbl.Size = UDim2.new(0.94, 0, 0.84, 0)
		lbl.Position = UDim2.new(0.03, 0, 0.08, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(255, 248, 224)
		lbl.AutoLocalize = false
		lbl.Parent = bg
		existing = sg
	end
	for _, d in ipairs(existing:GetDescendants()) do
		if d:IsA("Frame") then
			d.BackgroundColor3 = bgCol
		elseif d:IsA("TextLabel") then
			d.Text = text
			d.AutoLocalize = false
		end
	end
end

if roadsFolder then
	for rambuName, rSpec in pairs(RAMBU_SPECS) do
		local m = roadsFolder:FindFirstChild(rambuName)
		if m and m:IsA("Model") then
			-- Remove old pointer tips if re-running
			for _, c in ipairs(m:GetChildren()) do
				if string.sub(c.Name, 1, 11) == "UjungPanah_" then
					c:Destroy()
				end
			end
			for i, arm in ipairs(rSpec.arms) do
				local plank = m:FindFirstChild("PapanArah_" .. i)
				if plank and plank:IsA("BasePart") then
					local y = rSpec.pos.Y + 10.2 - (i - 1) * 1.45
					local armBaseCf = CFrame.new(rSpec.pos.X, y, rSpec.pos.Z) * CFrame.Angles(0, math.rad(arm.yaw), 0)
					plank.Size = Vector3.new(0.24, 1.05, 4.6)
					plank.CFrame = armBaseCf * CFrame.new(0, 0, -2.1)
					plank.Anchored = true
					plank.CanCollide = false
					plank.CanQuery = false
					plank.CanTouch = false

					-- Right (+X) face: viewer's right hand is +LookVector (toward tip) -> "<DEST> →"
					-- Left  (-X) face: viewer's left  hand is +LookVector (toward tip) -> "← <DEST>"
					setPlankFaceText(plank, Enum.NormalId.Right, arm.dest .. " →", arm.bg)
					setPlankFaceText(plank, Enum.NormalId.Left, "← " .. arm.dest, arm.bg)

					-- 3D painted wooden arrowhead chevron at outer tip (-Z end, Z = -4.4) so silhouette points unmistakably!
					local tip = Instance.new("Part")
					tip.Name = "UjungPanah_" .. i
					tip.Size = Vector3.new(0.22, 0.74, 0.74)
					tip.CFrame = armBaseCf * CFrame.new(0, 0, -4.38) * CFrame.Angles(math.rad(45), 0, 0)
					tip.Color = arm.bg
					tip.Material = Enum.Material.WoodPlanks
					tip.Anchored = true
					tip.CanCollide = false
					tip.CanQuery = false
					tip.CanTouch = false
					tip.TopSurface = Enum.SurfaceType.Smooth
					tip.BottomSurface = Enum.SurfaceType.Smooth
					tip.Parent = m

					stats.rambuPlanksFixed += 1
				end
			end
		end
	end
end

-- =========================================================================
-- 3. FIX HALTE ANGKOT ALUN-ALUN, TUGU JAM, TIANG BENDERA, & PORTAL GANGS
-- =========================================================================
if roadsFolder then
	-- 3A. HalteAngkot_AlunAlun: rotate to yaw = +45 deg facing BundaranAsphaltRing at (31.2, 0.26, 32.8)
	--     Clears ExchangePoints.tukang_parkir (42.5, 32.5) by 4.9 studs and JalanRaya_Utara_Timur1 (Z=43) by 2.1 studs!
	local halte = roadsFolder:FindFirstChild("HalteAngkot_AlunAlun")
	if halte and halte:IsA("Model") then
		local hCf = CFrame.new(31.2, 0.26, 32.8) * CFrame.Angles(0, math.rad(45), 0)
		local lantai = halte:FindFirstChild("LantaiHalte")
		if lantai and lantai:IsA("BasePart") then
			-- Deepen foundation plinth from 0.36 -> 0.70 (minY = -0.08, topY = 0.62? No, keep walkable step topY = 0.44, minY = -0.10 -> Size.Y = 0.54, center local Y = -0.09)
			lantai.Size = Vector3.new(14.0, 0.54, 6.4)
			lantai.CFrame = hCf * CFrame.new(0, -0.09, 0)
		end
		local dinding = halte:FindFirstChild("DindingBelakang")
		if dinding and dinding:IsA("BasePart") then
			dinding.CFrame = hCf * CFrame.new(0, 3.45, 2.6)
		end
		local lis = halte:FindFirstChild("LisHijauHalte")
		if lis and lis:IsA("BasePart") then
			lis.CFrame = hCf * CFrame.new(0, 1.05, 2.58)
		end
		local frontPosts, backPosts = {}, {}
		for _, c in ipairs(halte:GetChildren()) do
			if c:IsA("BasePart") and c.Name == "TiangHalte" then
				table.insert(frontPosts, c)
			elseif c:IsA("BasePart") and c.Name == "TiangHalteB" then
				table.insert(backPosts, c)
			end
		end
		local pxs = { -6.2, 0, 6.2 }
		for idx, p in ipairs(frontPosts) do
			if pxs[idx] then p.CFrame = hCf * CFrame.new(pxs[idx], 3.95, -2.5) end
		end
		for idx, p in ipairs(backPosts) do
			if pxs[idx] then p.CFrame = hCf * CFrame.new(pxs[idx], 4.05, 2.5) end
		end
		local atap = halte:FindFirstChild("AtapHalte")
		if atap and atap:IsA("BasePart") then
			atap.CFrame = hCf * CFrame.new(0, 7.75, 0) * CFrame.Angles(math.rad(-7), 0, 0)
		end
		local bangku = halte:FindFirstChild("BangkuHalte")
		if bangku and bangku:IsA("BasePart") then
			bangku.CFrame = hCf * CFrame.new(0, 1.65, 1.3)
		end
		local papan = halte:FindFirstChild("PapanHalte")
		if papan and papan:IsA("BasePart") then
			papan.CFrame = hCf * CFrame.new(0, 8.65, -2.75)
			papan.CanCollide = false
			papan.CanQuery = false
		end
		halte.WorldPivot = hCf
		stats.halteFixed = true
	end

	-- 3B. Unobstruct TuguJamKampung & TiangBenderaAlunAlun from PohonBeringinAgung canopy
	local beringin = roadsFolder:FindFirstChild("TamanBeringinTengah")
	local pohonAgung = beringin and beringin:FindFirstChild("PohonBeringinAgung")
	if pohonAgung and pohonAgung:IsA("Model") then
		-- Scale cleanly to 0.74 (still ~30 studs tall & 31 studs wide!) so maxZ <= 13.8, 100% clear of TuguJam ClockBox (Z=14.15..17.85)!
		pohonAgung:ScaleTo(0.74)
		local okB, bMinB, bMaxB = computeVisibleWorldAABB(pohonAgung)
		if okB then
			local cB = (bMinB + bMaxB) * 0.5
			translateSubtree(pohonAgung, Vector3.new(0 - cB.X, 1.55 - bMinB.Y, 0 - cB.Z))
		end
	end

	local tugu = roadsFolder:FindFirstChild("TuguJamKampung")
	if tugu and tugu:IsA("Model") then
		local okT, bMinT, bMaxT = computeVisibleWorldAABB(tugu)
		if okT then
			local cT = (bMinT + bMaxT) * 0.5
			translateSubtree(tugu, Vector3.new(0 - cT.X, 0.30 - bMinT.Y, 16.0 - cT.Z))
		end
		for _, d in ipairs(tugu:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				if string.find(d.Name, "Plakat") or string.find(d.Name, "ClockDial") or d.Name == "FinialSpire" then
					d.CanCollide = false
					d.CanQuery = false
				end
			end
		end
	end

	local flagM = roadsFolder:FindFirstChild("TiangBenderaAlunAlun")
	if flagM and flagM:IsA("Model") then
		-- Position beside TuguJamKampung at (-7.2, 0.30, 16.2) with crisp 14.2-stud mast so Merah-Putih flies in open sky & in cat2_04 frame!
		local alas = flagM:FindFirstChild("AlasBendera")
		local tiangBesi = flagM:FindFirstChild("TiangBesi")
		local merah = flagM:FindFirstChild("BenderaMerah")
		local putih = flagM:FindFirstChild("BenderaPutih")
		local fx, fz = -7.2, 16.2
		if alas and alas:IsA("BasePart") then
			alas.Size = Vector3.new(2.2, 0.55, 2.2)
			alas.CFrame = CFrame.new(fx, 0.575, fz)
		end
		if tiangBesi and tiangBesi:IsA("BasePart") then
			tiangBesi.Size = Vector3.new(14.2, 0.32, 0.32)
			tiangBesi.CFrame = CFrame.new(fx, 7.90, fz) * CFrame.Angles(0, 0, math.rad(90))
		end
		if merah and merah:IsA("BasePart") then
			merah.CFrame = CFrame.new(fx + 1.85, 14.30, fz)
			merah.CanCollide = false
			merah.CanQuery = false
		end
		if putih and putih:IsA("BasePart") then
			putih.CFrame = CFrame.new(fx + 1.85, 13.15, fz)
			putih.CanCollide = false
			putih.CanQuery = false
		end
		flagM.WorldPivot = CFrame.new(fx, 0.30, fz)
		stats.alunUnobstructed = true
	end

	-- 3C. Alun-Alun small props & PortalGang_* query/collision hygiene
	for _, child in ipairs(roadsFolder:GetChildren()) do
		if string.find(child.Name, "PortalGang_") then
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("LuaSourceContainer") then
					d:Destroy()
					stats.scriptsRemoved += 1
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanTouch = false
					if d.Name == "PlangNamaGang" then
						d.CanCollide = false
						d.CanQuery = false
					end
				end
			end
		elseif string.find(child.Name, "PotAlunAlun") or string.find(child.Name, "TongSampahAlun") then
			sanitizeSmallPropFlags(child, false)
			seatModelToGround(child, 0, false)
		elseif string.find(child.Name, "BangkuAlunAlun") then
			sanitizeSmallPropFlags(child, true)
			seatModelToGround(child, 0, false)
		end
	end
end

-- =========================================================================
-- 4. FIX 3 ARCHED BRIDGES (FLUSH ROAD THRESHOLDS), PIER PROPS, & 3 SAUNG PETANI
-- =========================================================================
if riverFolder then
	-- 4A. Lower bridge abutments from 1.04-stud roadblock wall (maxY=1.22) to flush stone road thresholds (topY=0.21)
	--     with decorative stone cheek-bollards strictly outside the traffic/walking deck!
	local BRIDGE_WIDTHS = {
		JembatanSungaiUtara = { z = 52.0, w = 13.0 },
		JembatanSungaiSelatan = { z = -52.0, w = 13.0 },
		JembatanSungaiKampungSelatan = { z = -190.0, w = 9.6 },
	}
	for bName, bInfo in pairs(BRIDGE_WIDTHS) do
		local br = riverFolder:FindFirstChild(bName)
		if br and br:IsA("Model") then
			-- Clean previous cheek bollards on re-run
			for _, c in ipairs(br:GetChildren()) do
				if string.sub(c.Name, 1, 13) == "PilarTanggul_" then
					c:Destroy()
				end
			end
			local abW = br:FindFirstChild("AbutmentBarat")
			if abW and abW:IsA("BasePart") then
				abW.Size = Vector3.new(5.4, 0.42, bInfo.w + 1.6)
				abW.CFrame = CFrame.new(237.2, 0.00, bInfo.z) -- topY = 0.21, bridges X=234.5..239.9 into road X=240 smoothly!
			end
			local abE = br:FindFirstChild("AbutmentTimur")
			if abE and abE:IsA("BasePart") then
				abE.Size = Vector3.new(5.4, 0.42, bInfo.w + 1.6)
				abE.CFrame = CFrame.new(266.8, 0.00, bInfo.z) -- topY = 0.21, bridges X=264.1..269.5 into road X=264 smoothly!
			end
			-- Low decorative stone cheek-blocks ONLY outside the roadway edges
			for _, sx in ipairs({ 235.6, 268.4 }) do
				for _, sgnZ in ipairs({ -1, 1 }) do
					makePart(
						br,
						string.format("PilarTanggul_%s_%s", if sx < 252 then "W" else "E", if sgnZ < 0 then "S" else "N"),
						Vector3.new(3.2, 1.35, 1.1),
						CFrame.new(sx, 0.58, bInfo.z + sgnZ * (bInfo.w * 0.5 + 0.55)),
						Color3.fromRGB(146, 138, 126),
						Enum.Material.Cobblestone,
						true,
						true
					)
				end
			end
			stats.bridgesFixed += 1
		end
	end

	-- 4B. DermagaPemancingKayu small props (EmberUmpan, KotakIkan -> CanCollide=false, CanQuery=false)
	local pier = riverFolder:FindFirstChild("DermagaPemancingKayu")
	if pier and pier:IsA("Model") then
		for _, nm in ipairs({ "EmberUmpan", "KotakIkan" }) do
			local p = pier:FindFirstChild(nm)
			if p and p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
			end
		end
	end

	-- 4C. SawahTeraseringKampung: unbury SaungPetani_Utara & Selatan decks above PelataranSaung (0.57 -> deck topY = 0.64),
	--     and clear flooded rice stalks/water overlapping SaungPetani_TerasAtas on Tier 2!
	local sawah = riverFolder:FindFirstChild("SawahTeraseringKampung")
	if sawah and sawah:IsA("Model") then
		local SAUNG_DECK_TARGETS = {
			SaungPetani_Utara = 0.64,
			SaungPetani_Selatan = 0.64,
			SaungPetani_TerasAtas = 1.92,
		}
		for sName, targetDeckTopY in pairs(SAUNG_DECK_TARGETS) do
			local saung = sawah:FindFirstChild(sName)
			if saung and saung:IsA("Model") then
				local dek = saung:FindFirstChild("DekSaung")
				if dek and dek:IsA("BasePart") then
					local curTopY = dek.Position.Y + dek.Size.Y * 0.5
					local dy = targetDeckTopY - curTopY
					if math.abs(dy) > 0.005 then
						translateSubtree(saung, Vector3.new(0, dy, 0))
					end
				end
				stats.saungsFixed += 1
			end
		end

		-- Remove/trim any HamparanPadi / AirSawah inside SaungPetani_TerasAtas footprint (X=314..332, Z=164..180)
		local saungAtas = sawah:FindFirstChild("SaungPetani_TerasAtas")
		if saungAtas then
			local okS, sMin, sMax = computeVisibleWorldAABB(saungAtas)
			if okS then
				for _, c in ipairs(sawah:GetChildren()) do
					if c:IsA("BasePart") and (c.Name == "HamparanPadi" or c.Name == "AirSawah") then
						local pMin, pMax = partWorldBounds(c)
						local overlapX = pMin.X < sMax.X + 0.5 and pMax.X > sMin.X - 0.5
						local overlapZ = pMin.Z < sMax.Z + 0.5 and pMax.Z > sMin.Z - 0.5
						if overlapX and overlapZ then
							if c.Name == "HamparanPadi" then
								c:Destroy()
							elseif c.Name == "AirSawah" then
								-- Replace paddy water under upper saung with dry PelataranSaung earth pad
								c.Name = "PelataranSaung_Atas"
								c.Color = Color3.fromRGB(152, 126, 86)
								c.Material = Enum.Material.Ground
								c.Transparency = 0
								c.CanCollide = true
							end
						end
					end
				end
			end
		end
	end
end

-- =========================================================================
-- 5. FIX TIANG DAN KABEL (44 POLES OUT OF DITCHES/SIGHTLINES, FLYERS ON TRUNKS, CABLES ON INSULATORS)
-- =========================================================================
local function findPoleTrunkAndInsulators(pole: Instance): (BasePart?, { Vector3 })
	local trunk: BasePart? = nil
	local bestH = -1
	local poleMaxY = -math.huge
	local allTopParts: { { part: BasePart, min: Vector3, max: Vector3 } } = {}

	for _, d in ipairs(pole:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local bMin, bMax = partWorldBounds(d)
			local sz = bMax - bMin
			if bMax.Y > poleMaxY then
				poleMaxY = bMax.Y
			end
			if sz.Y > bestH and math.max(sz.X, sz.Z) < 2.2 then
				bestH = sz.Y
				trunk = d
			end
			table.insert(allTopParts, { part = d, min = bMin, max = bMax })
		end
	end

	-- Find ceramic pin insulators near top of crossarm (small-footprint parts near poleMaxY, excluding tall trunk)
	local insulators: { Vector3 } = {}
	local crossarm: { part: BasePart, min: Vector3, max: Vector3 }? = nil
	local bestArmSpan = 2.8
	for _, info in ipairs(allTopParts) do
		local sz = info.max - info.min
		if info.max.Y > poleMaxY - 2.6 and info.min.Y > poleMaxY - 4.8 and math.max(sz.X, sz.Z) < 1.15 and sz.Y < 3.0 then
			local c = (info.min + info.max) * 0.5
			table.insert(insulators, Vector3.new(c.X, info.max.Y - 0.12, c.Z))
		elseif info.min.Y > poleMaxY - 5.5 and sz.Y < 1.6 and math.max(sz.X, sz.Z) > bestArmSpan then
			bestArmSpan = math.max(sz.X, sz.Z)
			crossarm = info
		end
	end

	local anchors: { Vector3 } = {}
	if #insulators >= 2 then
		-- Pick the two farthest apart insulators (outer left & outer right on the crossarm)
		local bestA, bestB = insulators[1], insulators[2]
		local bestDist = -1
		for i = 1, #insulators do
			for j = i + 1, #insulators do
				local dist = (insulators[i] - insulators[j]).Magnitude
				if dist > bestDist then
					bestDist = dist
					bestA, bestB = insulators[i], insulators[j]
				end
			end
		end
		anchors = { bestA, bestB }
	elseif crossarm then
		local c = (crossarm.min + crossarm.max) * 0.5
		local sz = crossarm.max - crossarm.min
		if sz.X >= sz.Z then
			anchors = {
				Vector3.new(c.X - sz.X * 0.38, crossarm.max.Y + 0.15, c.Z),
				Vector3.new(c.X + sz.X * 0.38, crossarm.max.Y + 0.15, c.Z),
			}
		else
			anchors = {
				Vector3.new(c.X, crossarm.max.Y + 0.15, c.Z - sz.Z * 0.38),
				Vector3.new(c.X, crossarm.max.Y + 0.15, c.Z + sz.Z * 0.38),
			}
		end
	elseif trunk then
		local tPos = trunk.Position
		anchors = {
			Vector3.new(tPos.X + 1.35, poleMaxY - 1.2, tPos.Z),
			Vector3.new(tPos.X - 1.35, poleMaxY - 1.2, tPos.Z),
		}
	end

	return trunk, anchors
end

local POLE_CHAINS = {
	{ startIdx = 1,  endIdx = 10, roadDir = "NS" }, -- East sidewalk of JalanRaya_NS (X=15.2)
	{ startIdx = 11, endIdx = 21, roadDir = "EW" }, -- South sidewalk of JalanRaya_Utara (Z=39.2)
	{ startIdx = 22, endIdx = 30, roadDir = "EW" }, -- North sidewalk of JalanRaya_Selatan (Z=-39.2)
	{ startIdx = 31, endIdx = 34, roadDir = "EW" }, -- Gang Masjid verge
	{ startIdx = 35, endIdx = 37, roadDir = "EW" }, -- Gang Kenanga verge
	{ startIdx = 38, endIdx = 41, roadDir = "EW" }, -- Gang Cempaka verge
	{ startIdx = 42, endIdx = 44, roadDir = "EW" }, -- Gang Mawar verge
}

if tiangFolder then
	-- Collect any house culvert slabs (JembatanSelokan) so shifted gang poles never block a house driveway
	local culvertBoxes: { { x1: number, x2: number, z1: number, z2: number } } = {}
	local polishFolder = env:FindFirstChild("PolishingGangWarga")
	if polishFolder then
		for _, d in ipairs(polishFolder:GetDescendants()) do
			if d:IsA("BasePart") and string.find(d.Name, "JembatanSelokan") then
				local pMin, pMax = partWorldBounds(d)
				table.insert(culvertBoxes, { x1 = pMin.X - 0.8, x2 = pMax.X + 0.8, z1 = pMin.Z - 0.8, z2 = pMax.Z + 0.8 })
			end
		end
	end

	local poleAnchors: { [number]: { Vector3 } } = {}

	for idx = 1, 44 do
		local pole = tiangFolder:FindFirstChild("TiangListrik_" .. idx)
		if pole then
			local trunk, _ = findPoleTrunkAndInsulators(pole)
			if trunk then
				local tx, tz = trunk.Position.X, trunk.Position.Z
				local targetTx, targetTz = tx, tz

				-- 5A. Move Gapura-sightline-blocking poles along their same sidewalk
				if idx == 1 and tz < -315 then
					targetTz = -300.0
				elseif idx == 11 and tx < -320 then
					targetTx = -304.0
				end

				-- 5B. Move gang poles (31..44) out of open SelokanGangWarga channels (Z = ±149.15) onto solid verge
				if idx >= 31 and idx <= 37 then
					-- Gang Masjid / Kenanga (gang Z=150..160, ditch Z=148.3..150.0) -> place trunk cleanly at Z = 147.55
					if targetTz > 148.0 and targetTz < 150.3 then
						targetTz = 147.55
					end
				elseif idx >= 38 and idx <= 44 then
					-- Gang Cempaka / Mawar (gang Z=-160..-150, ditch Z=-150.0..-148.3) -> place trunk cleanly at Z = -147.55
					if targetTz < -148.0 and targetTz > -150.3 then
						targetTz = -147.55
					end
				end

				-- Ensure gang pole trunk never sits on a house driveway culvert
				if idx >= 31 then
					for _, cb in ipairs(culvertBoxes) do
						if targetTx >= cb.x1 and targetTx <= cb.x2 and targetTz >= cb.z1 and targetTz <= cb.z2 then
							targetTx = cb.x2 + 1.2
						end
					end
				end

				local dx = targetTx - tx
				local dz = targetTz - tz
				if math.abs(dx) > 0.01 or math.abs(dz) > 0.01 then
					translateSubtree(pole, Vector3.new(dx, 0, dz))
					stats.polesMoved += 1
				end

				-- Ground pole bottom flush to actual surface under trunk
				local okP, pMin, pMax = computeVisibleWorldAABB(pole)
				if okP then
					local gY, _ = sampleGroundTopY(trunk.Position.X, trunk.Position.Z, pMax.Y, pole, false)
					local dy = (gY - 0.02) - pMin.Y
					if math.abs(dy) > 0.005 then
						translateSubtree(pole, Vector3.new(0, dy, 0))
					end
					stats.polesGrounded += 1
				end

				-- Re-read trunk & insulator world anchors after move/grounding
				local trunk2, anchors2 = findPoleTrunkAndInsulators(pole)
				poleAnchors[idx] = anchors2

				-- 5C. Pin BrosurTiang_idx FLUSH onto the actual wooden pole trunk (fixes 2-stud mid-air floating flyers!)
				local flyer = tiangFolder:FindFirstChild("BrosurTiang_" .. idx)
				if flyer and flyer:IsA("BasePart") and trunk2 then
					local tMin, tMax = partWorldBounds(trunk2)
					local tSpan = tMax - tMin
					local trunkRadius = math.clamp(math.min(tSpan.X, tSpan.Z) * 0.5, 0.35, 0.75)
					local gY, _ = sampleGroundTopY(trunk2.Position.X, trunk2.Position.Z, 8.0, pole, false)
					local flyerY = gY + 4.85 + (idx % 3) * 0.32
					local skew = math.rad(((idx % 3) - 1) * 6)

					-- Face toward the adjacent road/gang so pedestrians read the flyer directly
					local faceYawDeg = 0
					if idx <= 10 then
						faceYawDeg = 90 -- trunk at X=+15.2 -> Front (-Z) rotated +90 faces -X (toward N-S boulevard)
					elseif idx <= 21 then
						faceYawDeg = 180 -- trunk at Z=+39.2 -> rotated 180 faces +Z (toward JalanRaya_Utara)
					elseif idx <= 30 then
						faceYawDeg = 0 -- trunk at Z=-39.2 -> faces -Z (toward JalanRaya_Selatan)
					elseif idx <= 37 then
						faceYawDeg = 180 -- trunk at Z=+147.55 -> faces +Z (toward Gang Masjid / Kenanga)
					else
						faceYawDeg = 0 -- trunk at Z=-147.55 -> faces -Z (toward Gang Cempaka / Mawar)
					end

					flyer.CFrame = CFrame.new(trunk2.Position.X, flyerY, trunk2.Position.Z)
						* CFrame.Angles(0, math.rad(faceYawDeg), skew)
						* CFrame.new(0, 0, -(trunkRadius + flyer.Size.Z * 0.5 + 0.015))
					flyer.Anchored = true
					flyer.CanCollide = false
					flyer.CanQuery = false
					flyer.CanTouch = false
					stats.flyersPinned += 1
				end
			end

			for _, d in ipairs(pole:GetDescendants()) do
				if d:IsA("LuaSourceContainer") then
					d:Destroy()
					stats.scriptsRemoved += 1
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanTouch = false
				end
			end
		end
	end

	-- 5D. Rebuild all KabelListrik catenary spans directly between actual crossarm ceramic insulator tips!
	for _, c in ipairs(tiangFolder:GetChildren()) do
		if c:IsA("BasePart") and string.find(c.Name, "Kabel") then
			c:Destroy()
		end
	end

	local function addSagWire(p1: Vector3, p2: Vector3, sag: number)
		local segs = 3
		for s = 0, segs - 1 do
			local t0 = s / segs
			local t1 = (s + 1) / segs
			local a = p1:Lerp(p2, t0) - Vector3.new(0, 4 * sag * t0 * (1 - t0), 0)
			local b = p1:Lerp(p2, t1) - Vector3.new(0, 4 * sag * t1 * (1 - t1), 0)
			local len = (b - a).Magnitude
			if len > 0.2 then
				local mid = (a + b) * 0.5
				makePart(
					tiangFolder,
					"KabelListrik",
					Vector3.new(0.10, 0.10, len + 0.08),
					CFrame.lookAt(mid, b),
					Color3.fromRGB(28, 30, 34),
					Enum.Material.SmoothPlastic,
					false,
					false
				)
				stats.cablesRebuilt += 1
			end
		end
	end

	for _, chain in ipairs(POLE_CHAINS) do
		for i = chain.startIdx, chain.endIdx - 1 do
			local a = poleAnchors[i]
			local b = poleAnchors[i + 1]
			if a and b and #a >= 2 and #b >= 2 then
				local dist = (Vector3.new(a[1].X, 0, a[1].Z) - Vector3.new(b[1].X, 0, b[1].Z)).Magnitude
				if dist < 125 then
					-- Pair parallel insulators (minimum total chord length prevents X-crossed wires)
					local dDirect = (a[1] - b[1]).Magnitude + (a[2] - b[2]).Magnitude
					local dCross = (a[1] - b[2]).Magnitude + (a[2] - b[1]).Magnitude
					if dDirect <= dCross then
						addSagWire(a[1], b[1], 1.55)
						addSagWire(a[2], b[2], 1.85)
					else
						addSagWire(a[1], b[2], 1.55)
						addSagWire(a[2], b[1], 1.85)
					end
				end
			end
		end
	end
end

-- =========================================================================
-- 6. LANDMARKS SUNK-PART HYGIENE (RukoFotocopy -12.51), COMMERCIAL APRONS, CARTS & BENCHES
-- =========================================================================
-- 6A. Commercial concrete forecourt aprons under floating West shophouses (topY = 0.20, minY = -0.10)
--     Grounds RukoFotocopyDanLaundry, RukoAgenGalonDanElpiji, WartegBahariKampung & RukoPangkasDanKelontong
--     to bottomGap = 0.00 WITHOUT shifting any interior furniture coordinates!
makePart(
	apronFolder,
	"PelataranRukoUtaraBarat",
	Vector3.new(90.0, 0.30, 42.6),
	CFrame.new(-91.8, 0.05, 88.9), -- X=-136.8..-46.8, Z=67.6..110.2 (clear behind TrotoarU_N_3_Selokan Z=66.1..67.6!)
	Color3.fromRGB(186, 178, 162),
	Enum.Material.Concrete,
	true,
	true
)
-- Two concrete driveway culverts bridging TrotoarU_N_3 (Z=66) across selokan into PelataranRukoUtaraBarat
for _, cx in ipairs({ -68.0, -118.0 }) do
	makePart(
		apronFolder,
		"JembatanRukoUtara_" .. tostring(math.abs(cx)),
		Vector3.new(16.0, 0.32, 2.4),
		CFrame.new(cx, 0.07, 66.8),
		Color3.fromRGB(172, 166, 154),
		Enum.Material.Concrete,
		true,
		true
	)
end

makePart(
	apronFolder,
	"PelataranNiagaAlunBarat",
	Vector3.new(27.0, 0.30, 58.0),
	CFrame.new(-61.0, 0.05, -2.0), -- X=-74.5..-47.5, Z=-31.0..+27.0 (grounds WartegBahari & RukoPangkas + front props!)
	Color3.fromRGB(186, 178, 162),
	Enum.Material.Concrete,
	true,
	true
)

-- Cobblestone street-food bay under GerobakBaksoLapangan & Bang Fikri at (30.5, -41.5) (topY = 0.26)
makePart(
	apronFolder,
	"PelataranBaksoBangFikri",
	Vector3.new(18.5, 0.36, 8.6),
	CFrame.new(29.2, 0.08, -41.2), -- topY = 0.26 -> grounds GerobakBaksoLapangan (minY=0.26) to bottomGap = 0.00!
	Color3.fromRGB(184, 172, 152),
	Enum.Material.Cobblestone,
	true,
	true
)

if landmarksFolder then
	-- 6B. Clean ANY underground outlier part (e.g. RukoFotocopyDanLaundry -12.51 hidden/sunk part) across landmarks
	for _, lm in ipairs(landmarksFolder:GetChildren()) do
		for _, d in ipairs(lm:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
				stats.scriptsRemoved += 1
			elseif d:IsA("BasePart") then
				d.Anchored = true
				local pMin, pMax = partWorldBounds(d)
				if pMin.Y < -0.55 then
					local hasVisualChild = d:FindFirstChildOfClass("SurfaceGui") ~= nil
						or d:FindFirstChildOfClass("BillboardGui") ~= nil
						or d:FindFirstChildOfClass("Decal") ~= nil
						or d:FindFirstChildOfClass("Texture") ~= nil
						or d:FindFirstChildOfClass("SpecialMesh") ~= nil
					if d.Transparency >= 0.95 and not hasVisualChild then
						d:Destroy()
						stats.sunkOutliersCleaned += 1
					elseif pMax.Y < -0.05 then
						-- Entirely underground stray part (e.g. -12.51 outlier slab)
						d:Destroy()
						stats.sunkOutliersCleaned += 1
					elseif d:IsA("Part") and math.abs(d.CFrame.UpVector.Y) > 0.98 and pMax.Y > 0.05 then
						-- Upright structural block extending deeply underground: trim bottom up to -0.10 while keeping topY fixed!
						local newHeight = pMax.Y - (-0.10)
						local newCenterY = (pMax.Y + (-0.10)) * 0.5
						d.Size = Vector3.new(d.Size.X, newHeight, d.Size.Z)
						d.CFrame = CFrame.fromMatrix(Vector3.new(d.Position.X, newCenterY, d.Position.Z), d.CFrame.RightVector, d.CFrame.UpVector, -d.CFrame.LookVector)
						stats.sunkOutliersCleaned += 1
					end
				end
			end
		end
	end

	-- 6C. Ground floating standalone street vehicles/posts & sanitize benches
	for _, seatTarget in ipairs({ "AngkotParkir_Utara", "AngkotParkir_Barat", "Poskamling_GgMelati", "GerobakBaksoLapangan", "GerobakMieAyamKampung", "GerobakGorenganSore" }) do
		local m = landmarksFolder:FindFirstChild(seatTarget)
		if m then
			seatModelToGround(m, 0, false)
		end
	end

	for _, benchName in ipairs({ "BangkuWarungBuTini", "BangkuPenontonBadminton" }) do
		local b = landmarksFolder:FindFirstChild(benchName)
		if b then
			for _, d in ipairs(b:GetDescendants()) do
				if d:IsA("Seat") or d:IsA("VehicleSeat") then
					d.Disabled = true
					d.CanTouch = false
				elseif d:IsA("BasePart") and d.Transparency >= 0.95 then
					local pMin, _ = partWorldBounds(d)
					if pMin.Y < 0.15 then
						d:Destroy()
					end
				end
			end
			seatModelToGround(b, 0, false)
		end
	end
end

-- =========================================================================
-- 7. FIX ALL 73 PROPERTI HIDUP (RELOCATE OVERLAPS, GROUND ALL 73 TO 0.00 GAP, SMALL-PROP FLAGS)
-- =========================================================================
local PROP_RELOCATIONS: { [string]: Vector3 } = {
	-- Was at (-324, -64) jutting straight across JalanRaya_Selatan_Barat (Z=-61..-43)! Move to clear SW garden lot:
	KebunPekarangan_BaratTengah = Vector3.new(-250.0, 0, -310.0),
	-- Was at (-204, 60) buried -0.605 inside PulauTamanOlahraga.BataPulau! Move to tennis spectator apron:
	SepedaKeranjang_7 = Vector3.new(-204.4, 0, 67.6),
	-- Were buried inside Creator Store house foundations (RumahCS_Masjid_1, Kenanga_1, Cempaka_1):
	KucingKampung_8 = Vector3.new(-126.0, 0, 162.4),
	KucingKampung_9 = Vector3.new(126.0, 0, 162.4),
	KucingKampung_11 = Vector3.new(-126.0, 0, -162.4),
	-- Were overhanging SelokanGangWarga open ditches at Z = ±148:
	BangkuJalan_7 = Vector3.new(-196.0, 0, -146.2),
	TongSampahJalan_7 = Vector3.new(-190.8, 0, -146.2),
	BangkuJalan_8 = Vector3.new(-196.0, 0, 146.2),
	TongSampahJalan_8 = Vector3.new(-190.8, 0, 146.2),
}

-- Add neat cobblestone pads under BangkuJalan_7 & BangkuJalan_8 so street benches don't sit in raw mud/grass
for idx, bz in ipairs({ -146.2, 146.2 }) do
	makePart(
		apronFolder,
		"AlasBangkuGang_" .. idx,
		Vector3.new(11.6, 0.26, 4.4),
		CFrame.new(-193.8, 0.03, bz), -- topY = 0.16, minY = -0.10
		Color3.fromRGB(182, 172, 152),
		Enum.Material.Cobblestone,
		true,
		true
	)
end

if propFolder then
	for _, prop in ipairs(propFolder:GetChildren()) do
		local pname = prop.Name

		-- Strip any underground invisible outlier parts first (e.g. GentongAirMusholla / PenjahitTerasKontrakan)
		for _, d in ipairs(prop:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
				stats.scriptsRemoved += 1
			elseif d:IsA("BasePart") and d.Transparency >= 0.95 then
				local pMin, _ = partWorldBounds(d)
				if pMin.Y < -0.25 then
					d:Destroy()
					stats.sunkOutliersCleaned += 1
				end
			end
		end

		-- Relocate overlapping/buried props idempotently by XZ center
		local relocTarget = PROP_RELOCATIONS[pname]
		if relocTarget then
			local okR, rMin, rMax = computeVisibleWorldAABB(prop)
			if okR then
				local rCenter = (rMin + rMax) * 0.5
				local dx = relocTarget.X - rCenter.X
				local dz = relocTarget.Z - rCenter.Z
				if math.abs(dx) > 0.05 or math.abs(dz) > 0.05 then
					translateSubtree(prop, Vector3.new(dx, 0, dz))
					stats.propsRelocated += 1
				end
			end
		end

		-- Apply collision/query hygiene per brief: small props -> CanCollide=false, CanQuery=false;
		-- Benches & Kebun fences keep main collision, vegetable leaves non-collide/non-query.
		local isBench = string.find(pname, "BangkuJalan_") ~= nil
		local isKebun = string.find(pname, "KebunPekarangan_") ~= nil
		if isKebun then
			for _, d in ipairs(prop:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanTouch = false
					if string.find(d.Name, "Tanaman") then
						d.CanCollide = false
						d.CanQuery = false
					end
				end
			end
		elseif isBench then
			sanitizeSmallPropFlags(prop, true)
		else
			-- Bicycles, scooters, cats, clotheslines, gas/gallon racks, trash cans, GentongAirMusholla, PenjahitTerasKontrakan
			sanitizeSmallPropFlags(prop, false)
		end

		-- Universal exact visible-AABB ground seating (fixes all 20 FLOATING + all 8 SUNK props to 0.00 gap!)
		seatModelToGround(prop, 0, true)
		stats.propsGrounded += 1
	end
end

-- =========================================================================
-- 8. FIX PLOT SCOOTERS & TERRACE BICYCLES ACROSS PLOT_1..PLOT_6
-- =========================================================================
if plotsFolder then
	for i = 1, 6 do
		local plot = plotsFolder:FindFirstChild("Plot_" .. i)
		local pg = plot and plot:FindFirstChild("PlotGround")
		local csp = plot and plot:FindFirstChild("CreatorStoreProps")
		if plot and pg and pg:IsA("BasePart") and csp then
			local plotTopY = pg.Position.Y + pg.Size.Y * 0.5
			for _, vName in ipairs({ "MotorWargaParkir1", "SepedaTerasLoket" }) do
				local veh = csp:FindFirstChild(vName)
				if veh then
					sanitizeSmallPropFlags(veh, false)
					local okV, vMin, _ = computeVisibleWorldAABB(veh)
					if okV then
						local dy = plotTopY - vMin.Y
						if math.abs(dy) > 0.003 then
							translateSubtree(veh, Vector3.new(0, dy, 0))
						end
						stats.plotVehiclesFixed += 1
					end
				end
			end
		end
	end
end

return string.format(
	"FIX_02_ORNAMENTS_OK: gapuras=%d(lettersLeveled=%d) | rambuArms=%d | halte=%s | alunUnobstructed=%s | bridges=%d | saungs=%d | polesMoved=%d,grounded=%d,flyersPinned=%d,cables=%d | sunkOutliersCleaned=%d | propsRelocated=%d,grounded=%d | plotVehicles=%d | scriptsRemoved=%d",
	stats.gapurasFixed,
	stats.gapuraLettersLeveled,
	stats.rambuPlanksFixed,
	tostring(stats.halteFixed),
	tostring(stats.alunUnobstructed),
	stats.bridgesFixed,
	stats.saungsFixed,
	stats.polesMoved,
	stats.polesGrounded,
	stats.flyersPinned,
	stats.cablesRebuilt,
	stats.sunkOutliersCleaned,
	stats.propsRelocated,
	stats.propsGrounded,
	stats.plotVehiclesFixed,
	stats.scriptsRemoved
)
