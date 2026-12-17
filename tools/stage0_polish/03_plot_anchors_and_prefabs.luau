-- tools/stage0_polish/03_plot_anchors_and_prefabs.luau
-- Stage 0 Contract Completion:
-- 1. Verifies & completes ALL anchors and physical interactive props on Plot_1..Plot_6:
--    - SeatNodes (SeatNode_01..08 inside waiting area facing counter/TV)
--    - ACSlots (ACSlot_1, ACSlot_2)
--    - VisualMounts (Building, Sign, Seating, AC, Decor)
--    - RouterAnchor + wall modem box w/ green StatusLED
--    - MCBAnchor + wall electricity MCB switch box behind counter w/ MCBPrompt (Enabled=false)
--    - StatusSignAnchor near entrance + reversible wooden sign "BUKA" green / "ISTIRAHAT" amber w/ RestModePrompt
--    - Every Counter_1, Counter_2, Counter_3: CustomerSpot, EmployeeSpot, CashierPromptAnchor,
--      PCAnchor, PrinterAnchor, QRISAnchor, CashTrayAnchor, CollectPad (w/ CollectPrompt Enabled=false)
-- 2. Completes ReplicatedStorage.Assets with clean 0-script prefabs for ALL upgrade tiers & R15 rigs:
--    - Computers/pc_1..5 (preserving pc_level_1..2)
--    - Printers/printer_1..5 (preserving printer_level_1; ALL keep exact PaperExit Attachment & StatusLED!)
--    - Signs/sign_0..4 (preserving sign_level_0..1; ALL have SignRole="title" & "subtitle", AutoLocalize=false!)
--    - Seating/seating_1..3 (4 stools, 6 bench seats, 8 cushions/sofas)
--    - AC/ac_1..3 (standing fan, split AC, dual split AC + purifier)
--    - Misc/qris_standee, cash_stack_small, cash_stack_big, router_box, kucing_tidur (+ receipt_paper)
--    - Customers/ibu_token, bapak_tagihan, bocil_topup, karyawan_qris, nenek_santai,
--      vip_juragan, penipu_kasbon, mahasiswa_skripsi, pedagang_pasar (ALL R15!)
--    - Employees/kasir_npc_default (R15 cashier uniform)
--
-- Idempotent, chunk-yielding, 0 scripts in Workspace/ReplicatedStorage.Assets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local plotsFolder = Workspace:FindFirstChild("Plots")
assert(plotsFolder, "[03_plot_anchors_and_prefabs] Workspace.Plots tidak ditemukan!")

local assets = ReplicatedStorage:FindFirstChild("Assets")
assert(assets, "[03_plot_anchors_and_prefabs] ReplicatedStorage.Assets tidak ditemukan!")

local function getOrCreateFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	canCollide: boolean?,
	canQuery: boolean?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	if shape then p.Shape = shape end
	p.Anchored = true
	local col = if canCollide == nil then false else canCollide
	p.CanCollide = col
	p.CanQuery = if canQuery == nil then col else canQuery
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function makeCyl(parent: Instance, name: string, radius: number, height: number, cf: CFrame, color: Color3, material: Enum.Material?, canCollide: boolean?): Part
	return makePart(parent, name, Vector3.new(height, radius * 2, radius * 2), cf * CFrame.Angles(0, 0, math.rad(90)), color, material, 0, canCollide, canCollide, Enum.PartType.Cylinder)
end

local function makeAnchor(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local existing = parent:FindFirstChild(name)
	local p: Part
	if existing and existing:IsA("Part") then
		p = existing
	else
		if existing then existing:Destroy() end
		p = Instance.new("Part")
		p.Name = name
		p.Parent = parent
	end
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function ensurePrompt(
	host: Instance,
	name: string,
	actionText: string,
	objectText: string,
	maxDist: number,
	holdDur: number,
	defaultEnabled: boolean
): ProximityPrompt
	local existing = host:FindFirstChild(name)
	local pr: ProximityPrompt
	if existing and existing:IsA("ProximityPrompt") then
		pr = existing
	else
		if existing then existing:Destroy() end
		pr = Instance.new("ProximityPrompt")
		pr.Name = name
		pr.Parent = host
	end
	pr.ActionText = actionText
	pr.ObjectText = objectText
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.MaxActivationDistance = maxDist
	pr.HoldDuration = holdDur
	pr.ClickablePrompt = false
	pr.RequiresLineOfSight = false
	pr.Enabled = defaultEnabled
	return pr
end

local function addSurfacePanel(
	part: BasePart,
	face: Enum.NormalId,
	title: string,
	subtitle: string?,
	bgColor: Color3,
	titleColor: Color3,
	subColor: Color3?,
	tagSignRoles: boolean?
)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SignGui_" .. face.Name
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0.2
	sg.Parent = part

	local f = Instance.new("Frame")
	f.Name = "Background"
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = bgColor
	f.BorderSizePixel = 0
	f.Parent = sg

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(246, 224, 152)
	st.Thickness = 4
	st.Parent = f

	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.Size = if subtitle then UDim2.new(0.92, 0, 0.54, 0) else UDim2.new(0.92, 0, 0.84, 0)
	t.Position = UDim2.new(0.04, 0, 0.08, 0)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = titleColor
	t.Text = title
	t.AutoLocalize = false
	if tagSignRoles then
		t:SetAttribute("SignRole", "title")
	end
	t.Parent = f

	if subtitle then
		local s = Instance.new("TextLabel")
		s.Name = "Subtitle"
		s.Size = UDim2.new(0.92, 0, 0.30, 0)
		s.Position = UDim2.new(0.04, 0, 0.64, 0)
		s.BackgroundTransparency = 1
		s.Font = Enum.Font.GothamBold
		s.TextScaled = true
		s.TextColor3 = subColor or Color3.fromRGB(255, 236, 168)
		s.Text = subtitle
		s.AutoLocalize = false
		if tagSignRoles then
			s:SetAttribute("SignRole", "subtitle")
		end
		s.Parent = f
	end
end

-- =========================================================================
-- PART 1: COMPLETE ANCHORS & INTERACTIVE PROPS ON ALL 6 PLOTS (Plot_1..6)
-- =========================================================================
local plotsCompleted = 0

local function buildWallRouterModel(parent: Instance, cf: CFrame)
	local old = parent:FindFirstChild("Stage0_RouterWallBox")
	if old then old:Destroy() end
	local m = Instance.new("Model")
	m.Name = "Stage0_RouterWallBox"
	local body = makePart(m, "RouterBody", Vector3.new(1.5, 0.42, 0.95), cf, Color3.fromRGB(238, 240, 242), Enum.Material.SmoothPlastic, 0, false, false)
	makePart(m, "RouterFrontTrim", Vector3.new(1.42, 0.28, 0.10), cf * CFrame.new(0, 0, -0.46), Color3.fromRGB(42, 46, 52), Enum.Material.SmoothPlastic, 0, false, false)
	makeCyl(m, "AntennaL", 0.045, 1.15, cf * CFrame.new(-0.55, 0.62, 0.25), Color3.fromRGB(36, 38, 42), Enum.Material.SmoothPlastic, false)
	makeCyl(m, "AntennaR", 0.045, 1.15, cf * CFrame.new(0.55, 0.62, 0.25), Color3.fromRGB(36, 38, 42), Enum.Material.SmoothPlastic, false)
	makePart(m, "StatusLED", Vector3.new(0.14, 0.14, 0.12), cf * CFrame.new(-0.42, 0, -0.48), Color3.fromRGB(46, 214, 114), Enum.Material.Neon, 0, false, false)
	makePart(m, "SignalLED", Vector3.new(0.14, 0.14, 0.12), cf * CFrame.new(-0.18, 0, -0.48), Color3.fromRGB(58, 178, 242), Enum.Material.Neon, 0, false, false)
	m.PrimaryPart = body
	m.Parent = parent
end

local function buildWallMCBModel(parent: Instance, cf: CFrame)
	local old = parent:FindFirstChild("Stage0_MCBBoxVisual")
	if old then old:Destroy() end
	local m = Instance.new("Model")
	m.Name = "Stage0_MCBBoxVisual"
	local box = makePart(m, "MCBHousing", Vector3.new(1.6, 2.1, 0.55), cf, Color3.fromRGB(224, 226, 222), Enum.Material.SmoothPlastic, 0, false, false)
	makePart(m, "MCBCover", Vector3.new(1.38, 1.45, 0.12), cf * CFrame.new(0, -0.1, -0.28), Color3.fromRGB(92, 112, 126), Enum.Material.Glass, 0.45, false, false)
	for i = -1, 1 do
		makePart(m, "MCBSwitch_" .. (i + 2), Vector3.new(0.24, 0.46, 0.22), cf * CFrame.new(i * 0.36, -0.1, -0.20), Color3.fromRGB(38, 86, 152), Enum.Material.SmoothPlastic, 0, false, false)
	end
	makePart(m, "MCBLed", Vector3.new(0.16, 0.16, 0.10), cf * CFrame.new(0.52, 0.78, -0.26), Color3.fromRGB(46, 214, 114), Enum.Material.Neon, 0, false, false)
	local badge = makePart(m, "MCBBadge", Vector3.new(1.15, 0.38, 0.06), cf * CFrame.new(-0.12, 0.78, -0.28), Color3.fromRGB(246, 206, 46), Enum.Material.SmoothPlastic, 0, false, false)
	addSurfacePanel(badge, Enum.NormalId.Front, "MCB LISTRIK", nil, Color3.fromRGB(246, 206, 46), Color3.fromRGB(38, 34, 24), nil, false)
	m.PrimaryPart = box
	m.Parent = parent
end

local function buildReversibleStatusSign(parent: Instance, cf: CFrame)
	local old = parent:FindFirstChild("Stage0_StatusSignVisual")
	if old then old:Destroy() end
	local m = Instance.new("Model")
	m.Name = "Stage0_StatusSignVisual"
	-- Hanging iron arm + chains + reversible wooden plaque ("BUKA" green front / "ISTIRAHAT" amber back)
	makePart(m, "BracketBar", Vector3.new(3.4, 0.16, 0.16), cf * CFrame.new(0, 1.15, 0), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, 0, false, false)
	makePart(m, "ChainL", Vector3.new(0.08, 0.65, 0.08), cf * CFrame.new(-1.1, 0.82, 0), Color3.fromRGB(72, 76, 82), Enum.Material.Metal, 0, false, false)
	makePart(m, "ChainR", Vector3.new(0.08, 0.65, 0.08), cf * CFrame.new(1.1, 0.82, 0), Color3.fromRGB(72, 76, 82), Enum.Material.Metal, 0, false, false)
	local plaque = makePart(m, "StatusPlaque", Vector3.new(3.0, 1.45, 0.22), cf * CFrame.new(0, 0, 0), Color3.fromRGB(118, 76, 42), Enum.Material.WoodPlanks, 0, false, false)
	-- Both faces default to green "BUKA" while open (server toggles both faces to amber "ISTIRAHAT" in rest mode!)
	addSurfacePanel(plaque, Enum.NormalId.Front, "BUKA", "MELAYANI PPOB", Color3.fromRGB(22, 134, 76), Color3.fromRGB(255, 252, 236), Color3.fromRGB(228, 255, 232), false)
	addSurfacePanel(plaque, Enum.NormalId.Back, "BUKA", "MELAYANI PPOB", Color3.fromRGB(22, 134, 76), Color3.fromRGB(255, 252, 236), Color3.fromRGB(228, 255, 232), false)
	plaque:SetAttribute("StatusMode", "BUKA")
	m.PrimaryPart = plaque
	m.Parent = parent
end

for idx = 1, 6 do
	local plot = plotsFolder:FindFirstChild("Plot_" .. idx)
	if not plot or not plot:IsA("Model") then
		continue
	end
	plot.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local pg = plot:FindFirstChild("PlotGround")
	if not pg or not pg:IsA("BasePart") then
		continue
	end
	local originCf = pg.CFrame -- Local: -Z = front toward gang, +Z = back, +X = right (expansion side), -X = left (starter ruko side)

	-- 1) VisualMounts: Building, Sign, Seating, AC, Decor
	local visualMounts = getOrCreateFolder(plot, "VisualMounts")
	for _, vmName in ipairs({ "Building", "Sign", "Seating", "AC", "Decor" }) do
		getOrCreateFolder(visualMounts, vmName)
	end

	-- 2) SeatNodes: verify SeatNode_01..04, add SeatNode_05..08 cleanly inside waiting area facing counter/TV
	local seatNodes = getOrCreateFolder(plot, "SeatNodes")
	local existingSeats: { BasePart } = {}
	for i = 1, 4 do
		local sn = seatNodes:FindFirstChild(string.format("SeatNode_%02d", i))
		if sn and sn:IsA("BasePart") then
			sn.Anchored = true
			sn.Transparency = 1
			sn.CanCollide = false
			sn.CanQuery = false
			table.insert(existingSeats, sn)
		end
	end

	-- Read counter direction for orientation reference
	local counters = getOrCreateFolder(plot, "Counters")
	local c1 = counters:FindFirstChild("Counter_1")
	local c1Cust = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?
	local c1Emp = c1 and c1:FindFirstChild("EmployeeSpot") :: BasePart?

	-- Default waiting-area basis relative to PlotGround (Starter Ruko is centered around local X=-12, Z=+1.5)
	if #existingSeats == 0 then
		for i = 1, 4 do
			local lx = -22.5 + (i - 1) * 3.2
			local cf = originCf * CFrame.new(lx, 0.72, -6.5) * CFrame.Angles(0, math.rad(180), 0)
			table.insert(existingSeats, makeAnchor(seatNodes, string.format("SeatNode_%02d", i), Vector3.new(2.0, 0.4, 2.0), cf))
		end
	end

	-- Create SeatNode_05..08 as a neat parallel second waiting row offset cleanly from SeatNode_01..04
	local ref1 = existingSeats[1]
	local ref4 = existingSeats[#existingSeats]
	local rowStep = Vector3.new(3.2, 0, 0)
	local rowOffsetLocal = Vector3.new(0, 0, -3.6)
	if ref1 and ref4 and #existingSeats >= 2 then
		local p1 = originCf:PointToObjectSpace(ref1.Position)
		local pLast = originCf:PointToObjectSpace(ref4.Position)
		local span = pLast - p1
		if span.Magnitude > 1 then
			rowStep = span / (#existingSeats - 1)
			-- Choose perpendicular offset toward open interior side (toward +X or -Z away from wall)
			if math.abs(span.X) >= math.abs(span.Z) then
				rowOffsetLocal = Vector3.new(0, 0, if p1.Z > 0 then -3.6 else 3.6)
			else
				rowOffsetLocal = Vector3.new(if p1.X < -14 then 3.6 else -3.6, 0, 0)
			end
		end
	end

	for i = 5, 8 do
		local baseIdx = i - 4
		local baseNode = existingSeats[math.min(baseIdx, #existingSeats)]
		local baseLocal = if baseNode then originCf:PointToObjectSpace(baseNode.Position) else Vector3.new(-22.5 + (baseIdx - 1) * 3.2, 0.72, -6.5)
		local newLocal = baseLocal + rowOffsetLocal
		local lookLocal = if c1Cust then originCf:PointToObjectSpace(c1Cust.Position) else Vector3.new(-12, newLocal.Y, 4)
		local worldPos = originCf:PointToWorldSpace(newLocal)
		local worldLook = originCf:PointToWorldSpace(Vector3.new(lookLocal.X, newLocal.Y, lookLocal.Z))
		local seatCf = if (worldLook - worldPos).Magnitude > 0.2 then CFrame.lookAt(worldPos, worldLook) else originCf * CFrame.new(newLocal)
		makeAnchor(seatNodes, string.format("SeatNode_%02d", i), Vector3.new(2.0, 0.4, 2.0), seatCf)
	end

	-- 3) ACSlots: verify ACSlot_1 and add ACSlot_2 (high interior wall for dual split AC!)
	local acSlots = getOrCreateFolder(plot, "ACSlots")
	local ac1 = acSlots:FindFirstChild("ACSlot_1")
	if not ac1 or not ac1:IsA("BasePart") then
		ac1 = makeAnchor(acSlots, "ACSlot_1", Vector3.new(3.2, 1.4, 1.2), originCf * CFrame.new(-22.0, 9.6, 4.0) * CFrame.Angles(0, math.rad(-90), 0))
	else
		ac1.Anchored = true
		ac1.Transparency = 1
		ac1.CanCollide = false
		ac1.CanQuery = false
	end
	-- Place ACSlot_2 on opposite upper wall inside Starter Ruko / counter area
	makeAnchor(acSlots, "ACSlot_2", Vector3.new(3.6, 1.4, 1.2), originCf * CFrame.new(-12.0, 10.2, 12.2))

	-- 4) RouterAnchor + Wall Modem Box w/ LED
	local routerAnchor = plot:FindFirstChild("RouterAnchor")
	local routerCf: CFrame
	if routerAnchor and routerAnchor:IsA("BasePart") then
		routerAnchor.Anchored = true
		routerAnchor.Transparency = 1
		routerAnchor.CanCollide = false
		routerAnchor.CanQuery = false
		routerCf = routerAnchor.CFrame
	else
		-- Behind Counter_1 on interior back wall
		local baseLocal = if c1Emp then originCf:PointToObjectSpace(c1Emp.Position) else Vector3.new(-12.0, 0.62, 9.5)
		routerCf = originCf * CFrame.new(baseLocal.X - 3.6, 6.2, baseLocal.Z + 3.0)
		routerAnchor = makeAnchor(plot, "RouterAnchor", Vector3.new(1.8, 1.0, 1.2), routerCf)
	end
	local propsContainer = plot:FindFirstChild("CreatorStoreProps") or plot
	buildWallRouterModel(propsContainer, routerCf)

	-- 5) MCBAnchor (wall electricity MCB switch box behind counter w/ MCBPrompt Enabled=false)
	local routerLocal = originCf:PointToObjectSpace(routerCf.Position)
	local mcbLocal = Vector3.new(routerLocal.X + 4.4, math.clamp(routerLocal.Y - 0.6, 4.8, 6.4), routerLocal.Z)
	-- Ensure MCB faces toward the front (-Z local, facing cashier/room!)
	local mcbCf = originCf * CFrame.new(mcbLocal)
	local mcbAnchor = makeAnchor(plot, "MCBAnchor", Vector3.new(1.8, 2.2, 1.0), mcbCf)
	ensurePrompt(mcbAnchor, "MCBPrompt", "Naikkan Saklar MCB", "Kotak Listrik MCB", 8, 0.4, false)
	buildWallMCBModel(propsContainer, mcbCf)

	-- 6) StatusSignAnchor near left terrace corner (high & clear of NPC queues/pills, green "BUKA" on both faces by default)
	local statusLocal = Vector3.new(-24.6, 8.2, -13.8)
	local statusCf = originCf * CFrame.new(statusLocal)
	local statusAnchor = makeAnchor(plot, "StatusSignAnchor", Vector3.new(3.2, 2.0, 1.2), statusCf)
	ensurePrompt(statusAnchor, "RestModePrompt", "Ubah Status Buka/Istirahat", "Papan Status Loket", 9, 0, false)
	buildReversibleStatusSign(propsContainer, statusCf)

	-- 7) Verify EVERY Counter_1, Counter_2, Counter_3 has all 8 required anchors + CollectPrompt (Enabled=false)
	local fallbackCounterSpecs = {
		[1] = { deskX = -12.0, deskZ = 5.5,  empZ = 9.5,  custZ = 1.2 },
		[2] = { deskX = 20.5,  deskZ = -4.5, empZ = -0.5, custZ = -8.8 },
		[3] = { deskX = 16.5,  deskZ = 16.5, empZ = 20.2, custZ = 12.2 },
	}
	for cIdx = 1, 3 do
		local cName = "Counter_" .. cIdx
		local cFolder = getOrCreateFolder(counters, cName)
		cFolder:SetAttribute("CounterIndex", cIdx)
		local fb = fallbackCounterSpecs[cIdx]

		local custSpot = cFolder:FindFirstChild("CustomerSpot") :: BasePart?
		if not custSpot then
			custSpot = makeAnchor(cFolder, "CustomerSpot", Vector3.new(2.6, 0.2, 2.6), originCf * CFrame.new(fb.deskX, 0.62, fb.custZ))
		else
			custSpot.Anchored = true; custSpot.Transparency = 1; custSpot.CanCollide = false; custSpot.CanQuery = false
		end

		local empSpot = cFolder:FindFirstChild("EmployeeSpot") :: BasePart?
		if not empSpot then
			empSpot = makeAnchor(cFolder, "EmployeeSpot", Vector3.new(8.5, 0.4, 5.5), originCf * CFrame.new(fb.deskX, 0.62, fb.empZ))
		else
			empSpot.Anchored = true; empSpot.Transparency = 1; empSpot.CanCollide = false; empSpot.CanQuery = false
		end

		-- CashierPromptAnchor behind desk facing counter (exact PlotService math!)
		local promptPos = empSpot.Position + Vector3.new(0, 2.8, 0)
		local towardDesk = Vector3.new(custSpot.Position.X - empSpot.Position.X, 0, custSpot.Position.Z - empSpot.Position.Z)
		if towardDesk.Magnitude > 0.1 then
			promptPos += towardDesk.Unit * 1.6
		end
		local existingCashierAnchor = cFolder:FindFirstChild("CashierPromptAnchor")
		if existingCashierAnchor and existingCashierAnchor:IsA("BasePart") then
			existingCashierAnchor.Anchored = true
			existingCashierAnchor.Transparency = 1
			existingCashierAnchor.CanCollide = false
			existingCashierAnchor.CanQuery = false
		else
			makeAnchor(cFolder, "CashierPromptAnchor", Vector3.new(1.2, 1.2, 1.2), CFrame.new(promptPos))
		end

		-- PCAnchor, PrinterAnchor, QRISAnchor, CashTrayAnchor, CollectPad
		local function ensureCounterAnchor(aName: string, sz: Vector3, localOff: CFrame): BasePart
			local ex = cFolder:FindFirstChild(aName)
			if ex and ex:IsA("BasePart") then
				ex.Anchored = true
				ex.Transparency = 1
				ex.CanCollide = false
				ex.CanQuery = false
				return ex
			end
			return makeAnchor(cFolder, aName, sz, originCf * localOff)
		end

		ensureCounterAnchor("PCAnchor", Vector3.new(2.2, 2.0, 1.8), CFrame.new(fb.deskX - 2.0, 4.0, fb.deskZ))
		ensureCounterAnchor("PrinterAnchor", Vector3.new(2.2, 1.4, 1.8), CFrame.new(fb.deskX + 2.1, 4.0, fb.deskZ))
		ensureCounterAnchor("QRISAnchor", Vector3.new(0.9, 1.2, 0.5), CFrame.new(fb.deskX, 4.2, fb.deskZ - 0.8))
		ensureCounterAnchor("CashTrayAnchor", Vector3.new(1.6, 0.5, 1.0), CFrame.new(fb.deskX, 4.1, fb.deskZ + 0.6))
		local collectPad = ensureCounterAnchor("CollectPad", Vector3.new(2.6, 0.25, 2.6), CFrame.new(fb.deskX + 3.0, 0.62, fb.empZ))
		ensurePrompt(collectPad, "CollectPrompt", "Ambil Uang Kasir", "Nampan Kas Karyawan", 8, 0, false)
	end

	plotsCompleted += 1
	task.wait()
end

-- =========================================================================
-- PART 2: COMPLETE REPLICATEDSTORAGE.ASSETS PREFABS (0-SCRIPT!)
-- =========================================================================
local computersFolder = getOrCreateFolder(assets, "Computers")
local printersFolder = getOrCreateFolder(assets, "Printers")
local signsFolder = getOrCreateFolder(assets, "Signs")
local seatingFolder = getOrCreateFolder(assets, "Seating")
local acFolder = getOrCreateFolder(assets, "AC")
local miscFolder = getOrCreateFolder(assets, "Misc")
local customersFolder = getOrCreateFolder(assets, "Customers")
local employeesFolder = getOrCreateFolder(assets, "Employees")

local function replacePrefab(folder: Folder, name: string, model: Model)
	local old = folder:FindFirstChild(name)
	if old then old:Destroy() end
	model.Name = name
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	model.Parent = folder
end

-- -------------------------------------------------------------------------
-- 2A. COMPUTERS: pc_1 .. pc_5 (aligned to existing pc_level_1 / pc_level_2 pivot!)
-- -------------------------------------------------------------------------
local refPc1 = computersFolder:FindFirstChild("pc_level_1") :: Model?
local refPc2 = computersFolder:FindFirstChild("pc_level_2") :: Model?

-- Measure reference base pivot so pc_3..pc_5 align identically on PCAnchor
local pcBaseCf = CFrame.new(0, 0, 0)
local pcBaseBottomY = -0.8
if refPc2 and refPc2:IsA("Model") then
	pcBaseCf = refPc2:GetPivot()
	local bcf, bsz = refPc2:GetBoundingBox()
	pcBaseBottomY = (pcBaseCf:PointToObjectSpace(bcf.Position)).Y - bsz.Y * 0.5
elseif refPc1 and refPc1:IsA("Model") then
	pcBaseCf = refPc1:GetPivot()
	local bcf, bsz = refPc1:GetBoundingBox()
	pcBaseBottomY = (pcBaseCf:PointToObjectSpace(bcf.Position)).Y - bsz.Y * 0.5
end

-- pc_1 & pc_2: direct sanitized clones of proven pc_level_1 & pc_level_2
if refPc1 and refPc1:IsA("Model") then
	replacePrefab(computersFolder, "pc_1", refPc1:Clone())
end
if refPc2 and refPc2:IsA("Model") then
	replacePrefab(computersFolder, "pc_2", refPc2:Clone())
end

local function buildComputerTier(name: string, tier: number)
	local m = Instance.new("Model")
	local piv = makePart(m, "Pivot", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 0, 0), Color3.fromRGB(1, 1, 1), Enum.Material.SmoothPlastic, 1, false, false)
	m.PrimaryPart = piv
	local by = pcBaseBottomY

	local darkFrame = if tier == 5 then Color3.fromRGB(30, 34, 40) else Color3.fromRGB(40, 44, 50)
	local screenBg = if tier == 3 then Color3.fromRGB(28, 86, 128) elseif tier == 4 then Color3.fromRGB(24, 114, 76) else Color3.fromRGB(20, 126, 98)

	if tier == 3 then
		-- pc_3: Clean widescreen LCD office monitor + compact tower + keyboard (faces +Z toward cashier behind counter!)
		makePart(m, "BaseStand", Vector3.new(0.95, 0.08, 0.65), CFrame.new(0, by + 0.04, 0), darkFrame, Enum.Material.Metal, 0, false, false)
		makePart(m, "StandNeck", Vector3.new(0.22, 0.52, 0.16), CFrame.new(0, by + 0.32, -0.10), darkFrame, Enum.Material.Metal, 0, false, false)
		makePart(m, "MonitorBezel", Vector3.new(2.15, 1.32, 0.14), CFrame.new(0, by + 1.12, 0), darkFrame, Enum.Material.SmoothPlastic, 0, false, false)
		local scr = makePart(m, "Screen", Vector3.new(2.00, 1.16, 0.04), CFrame.new(0, by + 1.12, 0.07), screenBg, Enum.Material.SmoothPlastic, 0, false, false)
		addSurfacePanel(scr, Enum.NormalId.Back, "PPOB KIOS v3", "SIAP TRANSAKSI", screenBg, Color3.fromRGB(232, 255, 240))
		makePart(m, "Keyboard", Vector3.new(1.55, 0.08, 0.55), CFrame.new(0, by + 0.04, 0.68), Color3.fromRGB(52, 56, 62), Enum.Material.SmoothPlastic, 0, false, false)
		makePart(m, "MiniTower", Vector3.new(0.52, 1.15, 1.10), CFrame.new(1.42, by + 0.58, -0.12), Color3.fromRGB(58, 62, 68), Enum.Material.Metal, 0, false, false)
	elseif tier == 4 then
		-- pc_4: Dual Monitor fast cashier workstation (faces +Z toward cashier)
		makePart(m, "DualBase", Vector3.new(1.25, 0.10, 0.72), CFrame.new(0, by + 0.05, -0.15), darkFrame, Enum.Material.Metal, 0, false, false)
		makePart(m, "DualArm", Vector3.new(2.6, 0.14, 0.14), CFrame.new(0, by + 0.85, -0.22), darkFrame, Enum.Material.Metal, 0, false, false)
		makePart(m, "DualPole", Vector3.new(0.20, 0.85, 0.20), CFrame.new(0, by + 0.48, -0.22), darkFrame, Enum.Material.Metal, 0, false, false)
		for side, sx in ipairs({ -1.02, 1.02 }) do
			local ang = math.rad(if side == 1 then -12 else 12)
			local mCf = CFrame.new(sx, by + 1.12, -0.04) * CFrame.Angles(0, ang, 0)
			makePart(m, "Monitor_" .. side, Vector3.new(1.92, 1.24, 0.12), mCf, darkFrame, Enum.Material.SmoothPlastic, 0, false, false)
			local scr = makePart(m, "Screen_" .. side, Vector3.new(1.78, 1.10, 0.04), mCf * CFrame.new(0, 0, 0.06), screenBg, Enum.Material.SmoothPlastic, 0, false, false)
			addSurfacePanel(scr, Enum.NormalId.Back, if side == 1 then "PPOB PRO" else "ANTRIAN LIVE", "DUAL MONITOR", screenBg, Color3.fromRGB(235, 255, 242))
		end
		makePart(m, "Keyboard", Vector3.new(1.65, 0.09, 0.56), CFrame.new(0, by + 0.05, 0.68), darkFrame, Enum.Material.SmoothPlastic, 0, false, false)
		makePart(m, "Mouse", Vector3.new(0.28, 0.10, 0.42), CFrame.new(1.08, by + 0.05, 0.65), darkFrame, Enum.Material.SmoothPlastic, 0, false, false)
	else
		-- pc_5: Workstation Pro (Ultrawide + side vertical display + emerald LED, faces +Z toward cashier)
		makePart(m, "ProBase", Vector3.new(1.5, 0.10, 0.78), CFrame.new(-0.2, by + 0.05, -0.18), Color3.fromRGB(168, 174, 180), Enum.Material.Metal, 0, false, false)
		makePart(m, "ProNeck", Vector3.new(0.28, 0.78, 0.18), CFrame.new(-0.2, by + 0.44, -0.24), Color3.fromRGB(168, 174, 180), Enum.Material.Metal, 0, false, false)
		makePart(m, "UltrawideBezel", Vector3.new(2.75, 1.28, 0.14), CFrame.new(-0.2, by + 1.16, -0.05), darkFrame, Enum.Material.Metal, 0, false, false)
		local uw = makePart(m, "UltrawideScreen", Vector3.new(2.60, 1.14, 0.04), CFrame.new(-0.2, by + 1.16, 0.02), screenBg, Enum.Material.SmoothPlastic, 0, false, false)
		addSurfacePanel(uw, Enum.NormalId.Back, "WORKSTATION PPOB ULTRA", "PROSES KILAT 1.0s • 99% STABIL", screenBg, Color3.fromRGB(244, 255, 244), Color3.fromRGB(255, 234, 134))
		-- Side vertical status monitor
		local vCf = CFrame.new(1.58, by + 1.15, -0.16) * CFrame.Angles(0, math.rad(18), 0)
		makePart(m, "VertBezel", Vector3.new(0.82, 1.32, 0.12), vCf, darkFrame, Enum.Material.Metal, 0, false, false)
		local vScr = makePart(m, "VertScreen", Vector3.new(0.70, 1.18, 0.04), vCf * CFrame.new(0, 0, 0.06), Color3.fromRGB(26, 54, 72), Enum.Material.SmoothPlastic, 0, false, false)
		addSurfacePanel(vScr, Enum.NormalId.Back, "STRUK", "OK", Color3.fromRGB(26, 54, 72), Color3.fromRGB(132, 246, 172))
		makePart(m, "DeskMat", Vector3.new(2.2, 0.04, 0.85), CFrame.new(-0.1, by + 0.02, 0.68), Color3.fromRGB(34, 44, 42), Enum.Material.Fabric, 0, false, false)
		makePart(m, "ProKeyboard", Vector3.new(1.65, 0.09, 0.52), CFrame.new(-0.25, by + 0.07, 0.68), darkFrame, Enum.Material.Metal, 0, false, false)
		makePart(m, "LedAccent", Vector3.new(1.62, 0.04, 0.05), CFrame.new(-0.25, by + 0.11, 0.94), Color3.fromRGB(48, 224, 146), Enum.Material.Neon, 0, false, false)
	end

	replacePrefab(computersFolder, name, m)
end

buildComputerTier("pc_3", 3)
buildComputerTier("pc_4", 4)
buildComputerTier("pc_5", 5)

-- -------------------------------------------------------------------------
-- 2B. PRINTERS: printer_1 .. printer_5 (ALL KEEP WORKING PaperExit & StatusLED!)
-- -------------------------------------------------------------------------
local refPrinter = printersFolder:FindFirstChild("printer_level_1") :: Model?
local paperExitLocalCf = CFrame.new(0, 0.55, 0)
local printerBottomY = -0.45

if refPrinter and refPrinter:IsA("Model") then
	local p1 = refPrinter:Clone()
	local pivCf = p1:GetPivot()
	local bcf, bsz = p1:GetBoundingBox()
	printerBottomY = (pivCf:PointToObjectSpace(bcf.Position)).Y - bsz.Y * 0.5
	local pe = p1:FindFirstChild("PaperExit", true)
	if pe and pe:IsA("Attachment") then
		paperExitLocalCf = pivCf:ToObjectSpace(pe.WorldCFrame)
	else
		local body = p1.PrimaryPart or p1:FindFirstChildWhichIsA("BasePart", true)
		if body then
			local att = Instance.new("Attachment")
			att.Name = "PaperExit"
			att.Position = Vector3.new(0, body.Size.Y * 0.5 + 0.05, 0)
			att.Parent = body
			paperExitLocalCf = pivCf:ToObjectSpace(att.WorldCFrame)
		end
	end
	-- Ensure StatusLED exists on printer_1
	if not p1:FindFirstChild("StatusLED", true) then
		local led = makePart(p1, "StatusLED", Vector3.new(0.14, 0.14, 0.14), pivCf * CFrame.new(0.55, 0.25, -0.58), Color3.fromRGB(46, 204, 113), Enum.Material.Neon, 0, false, false)
		led.Parent = p1
	end
	replacePrefab(printersFolder, "printer_1", p1)
end

local PRINTER_TIERS = {
	{ name = "printer_2", label = "DOT-9 PLUS",    bodyCol = Color3.fromRGB(228, 224, 212), trimCol = Color3.fromRGB(58, 128, 178), lidCol = Color3.fromRGB(148, 168, 182), width = 1.95, hasRack = false },
	{ name = "printer_3", label = "LX-PPOB 9P",    bodyCol = Color3.fromRGB(238, 236, 230), trimCol = Color3.fromRGB(28, 138, 86),  lidCol = Color3.fromRGB(164, 198, 188), width = 2.15, hasRack = true },
	{ name = "printer_4", label = "HEAVY-9 PRO",   bodyCol = Color3.fromRGB(76, 82, 88),    trimCol = Color3.fromRGB(224, 164, 38), lidCol = Color3.fromRGB(118, 128, 138), width = 2.25, hasRack = true },
	{ name = "printer_5", label = "PPOB ULTRA-9",  bodyCol = Color3.fromRGB(42, 48, 54),    trimCol = Color3.fromRGB(36, 198, 128), lidCol = Color3.fromRGB(96, 152, 142),  width = 2.35, hasRack = true },
}

for _, pt in ipairs(PRINTER_TIERS) do
	local m = Instance.new("Model")
	local piv = makePart(m, "Pivot", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 0, 0), Color3.fromRGB(1, 1, 1), Enum.Material.SmoothPlastic, 1, false, false)
	m.PrimaryPart = piv
	local by = printerBottomY

	local body = makePart(m, "PrinterBody", Vector3.new(pt.width, 0.72, 1.48), CFrame.new(0, by + 0.36, 0), pt.bodyCol, Enum.Material.SmoothPlastic, 0, false, false)
	makePart(m, "AccentBar", Vector3.new(pt.width + 0.04, 0.16, 1.52), CFrame.new(0, by + 0.64, 0), pt.trimCol, Enum.Material.SmoothPlastic, 0, false, false)
	-- Translucent ribbon cover + dark paper-extrusion nozzle slot! (Front badge & LED face +Z toward cashier!)
	makePart(m, "RibbonCover", Vector3.new(pt.width - 0.30, 0.22, 0.68), CFrame.new(0, by + 0.80, 0.18), pt.lidCol, Enum.Material.Glass, 0.42, false, false)
	makePart(m, "NozzleSlot", Vector3.new(1.36, 0.08, 0.20), CFrame.new(0, by + 0.74, -0.22), Color3.fromRGB(28, 30, 34), Enum.Material.Metal, 0, false, false)
	-- Tractor feed rollers left & right
	makeCyl(m, "KnobL", 0.16, 0.14, CFrame.new(-pt.width * 0.5 - 0.07, by + 0.44, -0.18) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(48, 52, 58), Enum.Material.SmoothPlastic, false)
	makeCyl(m, "KnobR", 0.16, 0.14, CFrame.new(pt.width * 0.5 + 0.07, by + 0.44, -0.18) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(48, 52, 58), Enum.Material.SmoothPlastic, false)
	-- Cashier-facing brandless generic label + StatusLED (required by PrinterFXController!)
	local lblPart = makePart(m, "ModelBadge", Vector3.new(1.1, 0.24, 0.04), CFrame.new(-0.22, by + 0.36, 0.75), pt.trimCol, Enum.Material.SmoothPlastic, 0, false, false)
	addSurfacePanel(lblPart, Enum.NormalId.Back, pt.label, nil, pt.trimCol, Color3.fromRGB(255, 252, 236), nil, false)
	makePart(m, "StatusLED", Vector3.new(0.16, 0.16, 0.10), CFrame.new(pt.width * 0.38, by + 0.42, 0.75), Color3.fromRGB(46, 204, 113), Enum.Material.Neon, 0, false, false)

	if pt.hasRack then
		makePart(m, "PaperRack", Vector3.new(1.45, 0.85, 0.08), CFrame.new(0, by + 0.92, -0.68) * CFrame.Angles(math.rad(-22), 0, 0), Color3.fromRGB(186, 190, 196), Enum.Material.Metal, 0, false, false)
	end

	-- Exact PaperExit Attachment aligned to paper nozzle slot!
	local peAtt = Instance.new("Attachment")
	peAtt.Name = "PaperExit"
	peAtt.CFrame = body.CFrame:ToObjectSpace(CFrame.new(0, by + 0.78, -0.22) * paperExitLocalCf.Rotation)
	peAtt.Parent = body

	replacePrefab(printersFolder, pt.name, m)
end

-- -------------------------------------------------------------------------
-- 2C. SIGNS: sign_0 .. sign_4 (matching sign_level_1 exact size/face + SignRole!)
-- -------------------------------------------------------------------------
local refSign = (signsFolder:FindFirstChild("sign_level_1") or signsFolder:FindFirstChild("sign_level_0")) :: Model?
local signW, signH, signD = 18.0, 3.6, 0.45
local signFace = Enum.NormalId.Front

if refSign and refSign:IsA("Model") then
	local _, bsz = refSign:GetBoundingBox()
	signW = math.clamp(bsz.X, 10, 26)
	signH = math.clamp(bsz.Y, 2.4, 5.2)
	signD = math.clamp(bsz.Z, 0.25, 1.2)
	local sg = refSign:FindFirstChildWhichIsA("SurfaceGui", true)
	if sg then
		signFace = sg.Face
	end
end

local SIGN_TIERS = {
	{ name = "sign_0", bg = Color3.fromRGB(152, 112, 68), frame = Color3.fromRGB(108, 72, 40), mat = Enum.Material.Cardboard, light = false, led = false },
	{ name = "sign_1", bg = Color3.fromRGB(22, 132, 76),  frame = Color3.fromRGB(194, 198, 202), mat = Enum.Material.Fabric,    light = false, led = false },
	{ name = "sign_2", bg = Color3.fromRGB(24, 118, 74),  frame = Color3.fromRGB(236, 232, 220), mat = Enum.Material.SmoothPlastic, light = false, led = false },
	{ name = "sign_3", bg = Color3.fromRGB(26, 136, 82),  frame = Color3.fromRGB(228, 184, 64),  mat = Enum.Material.SmoothPlastic, light = true,  led = false },
	{ name = "sign_4", bg = Color3.fromRGB(22, 42, 48),   frame = Color3.fromRGB(44, 50, 58),    mat = Enum.Material.Metal,     light = true,  led = true },
}

for _, st in ipairs(SIGN_TIERS) do
	local m = Instance.new("Model")
	local board = makePart(m, "SignBoard", Vector3.new(signW, signH, signD), CFrame.new(0, 0, 0), st.bg, st.mat, 0, false, false)
	m.PrimaryPart = board
	-- Top & bottom frame bars (using Wood/Metal so PlotService keeps frame distinct while tinting board with plot AccentColor!)
	makePart(m, "FrameTop", Vector3.new(signW + 0.45, 0.26, signD + 0.16), CFrame.new(0, signH * 0.5 + 0.12, 0), st.frame, Enum.Material.Metal, 0, false, false)
	makePart(m, "FrameBot", Vector3.new(signW + 0.45, 0.26, signD + 0.16), CFrame.new(0, -signH * 0.5 - 0.12, 0), st.frame, Enum.Material.Metal, 0, false, false)
	makePart(m, "FrameL", Vector3.new(0.28, signH + 0.48, signD + 0.16), CFrame.new(-signW * 0.5 - 0.14, 0, 0), st.frame, Enum.Material.Metal, 0, false, false)
	makePart(m, "FrameR", Vector3.new(0.28, signH + 0.48, signD + 0.16), CFrame.new(signW * 0.5 + 0.14, 0, 0), st.frame, Enum.Material.Metal, 0, false, false)

	addSurfacePanel(board, signFace, "KAVLING LOKET KOSONG", "Siap Diklaim Pemain Baru", st.bg, Color3.fromRGB(255, 250, 232), Color3.fromRGB(255, 234, 158), true)

	if st.light then
		local pl = Instance.new("PointLight")
		pl.Name = "SignGlow"
		pl.Color = Color3.fromRGB(255, 236, 186)
		pl.Brightness = 0.28
		pl.Range = 13
		pl.Shadows = false
		pl.Parent = board
	end
	if st.led then
		makePart(m, "LedBarTop", Vector3.new(signW - 0.6, 0.16, 0.14), CFrame.new(0, signH * 0.5 + 0.28, -signD * 0.5), Color3.fromRGB(246, 206, 68), Enum.Material.Neon, 0, false, false)
		makePart(m, "LedBarBot", Vector3.new(signW - 0.6, 0.14, 0.14), CFrame.new(0, -signH * 0.5 - 0.28, -signD * 0.5), Color3.fromRGB(48, 214, 138), Enum.Material.Neon, 0, false, false)
	end

	replacePrefab(signsFolder, st.name, m)
end

-- Ensure existing sign_level_0 & sign_level_1 also carry SignRole tags & AutoLocalize=false
for _, slName in ipairs({ "sign_level_0", "sign_level_1" }) do
	local sl = signsFolder:FindFirstChild(slName)
	if sl then
		local lbls = {}
		for _, d in ipairs(sl:GetDescendants()) do
			if d:IsA("TextLabel") then
				d.AutoLocalize = false
				table.insert(lbls, d)
			end
		end
		table.sort(lbls, function(a, b) return a.Position.Y.Scale < b.Position.Y.Scale end)
		if lbls[1] then lbls[1]:SetAttribute("SignRole", "title") end
		if lbls[2] then lbls[2]:SetAttribute("SignRole", "subtitle") end
	end
end

-- -------------------------------------------------------------------------
-- 2D. SEATING: seating_1 (4 stools), seating_2 (6 bench seats), seating_3 (8 sofas)
-- -------------------------------------------------------------------------
do
	-- seating_1: 4 Indonesian plastic stools (2 red, 2 blue)
	local s1 = Instance.new("Model")
	local piv = makePart(s1, "Pivot", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 0, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1, false, false)
	s1.PrimaryPart = piv
	for i = 1, 4 do
		local x = -4.8 + (i - 1) * 3.2
		local col = if i % 2 == 1 then Color3.fromRGB(206, 48, 46) else Color3.fromRGB(36, 114, 182)
		makePart(s1, "SeatTop_" .. i, Vector3.new(1.5, 0.22, 1.5), CFrame.new(x, 1.55, 0), col, Enum.Material.SmoothPlastic, 0, true, true)
		for _, lx in ipairs({ -0.58, 0.58 }) do
			for _, lz in ipairs({ -0.58, 0.58 }) do
				makePart(s1, "Leg", Vector3.new(0.18, 1.48, 0.18), CFrame.new(x + lx, 0.74, lz), col, Enum.Material.SmoothPlastic, 0, false, false)
			end
		end
	end
	replacePrefab(seatingFolder, "seating_1", s1)

	-- seating_2: 6 Waiting-Room Steel Bench Seats (two 3-seater benches)
	local s2 = Instance.new("Model")
	local piv2 = makePart(s2, "Pivot", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 0, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1, false, false)
	s2.PrimaryPart = piv2
	for row = 0, 1 do
		local rz = if row == 0 then 0 else -3.6
		makePart(s2, "SteelBeam_" .. (row + 1), Vector3.new(9.8, 0.24, 0.34), CFrame.new(0, 1.25, rz), Color3.fromRGB(168, 174, 180), Enum.Material.Metal, 0, true, true)
		for _, lx in ipairs({ -4.2, 4.2 }) do
			makePart(s2, "BenchLeg", Vector3.new(0.24, 1.25, 1.8), CFrame.new(lx, 0.62, rz), Color3.fromRGB(72, 78, 84), Enum.Material.Metal, 0, false, false)
		end
		for s = -1, 1 do
			local sx = s * 3.1
			makePart(s2, "SeatShell", Vector3.new(2.4, 0.24, 1.85), CFrame.new(sx, 1.48, rz), Color3.fromRGB(32, 128, 118), Enum.Material.SmoothPlastic, 0, true, true)
			makePart(s2, "BackShell", Vector3.new(2.4, 1.55, 0.22), CFrame.new(sx, 2.28, rz + 0.85), Color3.fromRGB(32, 128, 118), Enum.Material.SmoothPlastic, 0, false, false)
		end
	end
	replacePrefab(seatingFolder, "seating_2", s2)

	-- seating_3: 8 Plush Waiting Sofas/Cushions (two 4-seat emerald-and-teak lounge sofas)
	local s3 = Instance.new("Model")
	local piv3 = makePart(s3, "Pivot", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 0, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1, false, false)
	s3.PrimaryPart = piv3
	for row = 0, 1 do
		local rz = if row == 0 then 0 else -3.8
		makePart(s3, "SofaFrame_" .. (row + 1), Vector3.new(12.6, 0.55, 2.5), CFrame.new(0, 0.58, rz), Color3.fromRGB(116, 76, 44), Enum.Material.Wood, 0, true, true)
		makePart(s3, "SofaBack_" .. (row + 1), Vector3.new(12.4, 2.15, 0.65), CFrame.new(0, 1.95, rz + 0.95), Color3.fromRGB(36, 116, 86), Enum.Material.Fabric, 0, true, true)
		for _, ax in ipairs({ -6.15, 6.15 }) do
			makePart(s3, "Armrest", Vector3.new(0.55, 1.65, 2.4), CFrame.new(ax, 1.35, rz), Color3.fromRGB(116, 76, 44), Enum.Material.Wood, 0, false, false)
		end
		for c = 1, 4 do
			local cx = -4.5 + (c - 1) * 3.0
			makePart(s3, "Cushion_" .. (row * 4 + c), Vector3.new(2.85, 0.62, 2.1), CFrame.new(cx, 1.15, rz - 0.1), Color3.fromRGB(44, 138, 102), Enum.Material.Fabric, 0, true, true)
		end
	end
	replacePrefab(seatingFolder, "seating_3", s3)
end

-- -------------------------------------------------------------------------
-- 2E. AC: ac_1 (standing fan), ac_2 (split AC), ac_3 (dual split AC + purifier)
-- -------------------------------------------------------------------------
do
	-- ac_1: Standing Fan
	local a1 = Instance.new("Model")
	local base = makePart(a1, "AlasKipas", Vector3.new(1.6, 0.24, 1.6), CFrame.new(0, 0.12, 0), Color3.fromRGB(236, 240, 244), Enum.Material.SmoothPlastic, 0, false, false)
	a1.PrimaryPart = base
	makeCyl(a1, "TiangKipas", 0.12, 3.6, CFrame.new(0, 2.0, 0), Color3.fromRGB(184, 190, 196), Enum.Material.Metal, false)
	makePart(a1, "MotorKipas", Vector3.new(0.72, 0.72, 0.92), CFrame.new(0, 3.9, 0.32), Color3.fromRGB(48, 118, 174), Enum.Material.SmoothPlastic, 0, false, false)
	makeCyl(a1, "SangkarKipas", 0.95, 0.30, CFrame.new(0, 3.9, -0.25) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(224, 228, 232), Enum.Material.Metal, false)
	for i = 0, 2 do
		makePart(a1, "Baling_" .. (i + 1), Vector3.new(0.30, 0.78, 0.08), CFrame.new(0, 3.9, -0.22) * CFrame.Angles(0, 0, math.rad(i * 120)) * CFrame.new(0, 0.35, 0), Color3.fromRGB(64, 156, 212), Enum.Material.SmoothPlastic, 0, false, false)
	end
	replacePrefab(acFolder, "ac_1", a1)

	-- Helper to build indoor split AC unit at local offset
	local function addSplitACUnit(parent: Instance, prefix: string, offset: CFrame)
		local body = makePart(parent, prefix .. "_Body", Vector3.new(4.2, 1.18, 0.95), offset, Color3.fromRGB(244, 246, 248), Enum.Material.SmoothPlastic, 0, false, false)
		makePart(parent, prefix .. "_Vent", Vector3.new(3.8, 0.24, 0.14), offset * CFrame.new(0, -0.40, -0.46), Color3.fromRGB(54, 60, 68), Enum.Material.SmoothPlastic, 0, false, false)
		makePart(parent, prefix .. "_Led", Vector3.new(0.14, 0.14, 0.06), offset * CFrame.new(1.65, -0.10, -0.48), Color3.fromRGB(52, 222, 134), Enum.Material.Neon, 0, false, false)
		local disp = makePart(parent, prefix .. "_Temp", Vector3.new(0.85, 0.34, 0.06), offset * CFrame.new(1.10, 0.06, -0.48), Color3.fromRGB(32, 42, 48), Enum.Material.SmoothPlastic, 0, false, false)
		addSurfacePanel(disp, Enum.NormalId.Front, "24°C", nil, Color3.fromRGB(28, 42, 48), Color3.fromRGB(132, 246, 255), nil, false)
		return body
	end

	-- ac_2: Split AC 1 PK
	local a2 = Instance.new("Model")
	a2.PrimaryPart = addSplitACUnit(a2, "SplitAC1", CFrame.new(0, 0, 0))
	replacePrefab(acFolder, "ac_2", a2)

	-- ac_3: Dual Split AC + Standing Air Purifier
	local a3 = Instance.new("Model")
	a3.PrimaryPart = addSplitACUnit(a3, "SplitAC_A", CFrame.new(-3.2, 0, 0))
	addSplitACUnit(a3, "SplitAC_B", CFrame.new(3.2, 0, 0))
	makeCyl(a3, "PurifierBody", 0.58, 2.4, CFrame.new(0, -6.8, 0.3), Color3.fromRGB(246, 248, 250), Enum.Material.SmoothPlastic, false)
	makeCyl(a3, "PurifierRing", 0.52, 0.12, CFrame.new(0, -5.55, 0.3), Color3.fromRGB(82, 218, 244), Enum.Material.Neon, false)
	replacePrefab(acFolder, "ac_3", a3)
end

-- -------------------------------------------------------------------------
-- 2F. MISC: qris_standee, cash_stack_small, cash_stack_big, router_box, kucing_tidur
-- -------------------------------------------------------------------------
do
	-- qris_standee (generic geometric QR pixel mosaic, 0 real logos!)
	local qr = Instance.new("Model")
	local qBase = makePart(qr, "StandBase", Vector3.new(1.05, 0.16, 0.62), CFrame.new(0, 0.08, 0), Color3.fromRGB(122, 80, 44), Enum.Material.Wood, 0, false, false)
	qr.PrimaryPart = qBase
	local card = makePart(qr, "QRCard", Vector3.new(0.95, 1.32, 0.08), CFrame.new(0, 0.78, 0) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(252, 252, 248), Enum.Material.SmoothPlastic, 0, false, false)
	addSurfacePanel(card, Enum.NormalId.Front, "QRIS LOKET", "SCAN BAYAR", Color3.fromRGB(248, 250, 246), Color3.fromRGB(22, 118, 72), Color3.fromRGB(48, 56, 62), false)
	makePart(qr, "QRHeader", Vector3.new(0.96, 0.24, 0.10), CFrame.new(0, 1.32, -0.09) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(22, 128, 76), Enum.Material.SmoothPlastic, 0, false, false)
	replacePrefab(miscFolder, "qris_standee", qr)

	-- cash_stack_small
	local cs = Instance.new("Model")
	local b1 = makePart(cs, "Bills100k", Vector3.new(0.85, 0.22, 0.42), CFrame.new(0, 0.11, 0), Color3.fromRGB(218, 96, 112), Enum.Material.SmoothPlastic, 0, false, false)
	cs.PrimaryPart = b1
	makePart(cs, "Strap", Vector3.new(0.18, 0.24, 0.44), CFrame.new(0, 0.11, 0), Color3.fromRGB(248, 246, 236), Enum.Material.SmoothPlastic, 0, false, false)
	makePart(cs, "Bills50k", Vector3.new(0.82, 0.18, 0.40), CFrame.new(0.06, 0.30, 0.02) * CFrame.Angles(0, math.rad(8), 0), Color3.fromRGB(68, 146, 206), Enum.Material.SmoothPlastic, 0, false, false)
	replacePrefab(miscFolder, "cash_stack_small", cs)

	-- cash_stack_big
	local cb = Instance.new("Model")
	local tray = makePart(cb, "CashTray", Vector3.new(1.65, 0.14, 1.05), CFrame.new(0, 0.07, 0), Color3.fromRGB(54, 62, 68), Enum.Material.Metal, 0, false, false)
	cb.PrimaryPart = tray
	local billCols = { Color3.fromRGB(218, 96, 112), Color3.fromRGB(68, 146, 206), Color3.fromRGB(82, 168, 108) }
	for s = 0, 2 do
		for h = 0, 2 do
			local sx = -0.48 + s * 0.48
			local sy = 0.22 + h * 0.18
			local col = billCols[((s + h) % #billCols) + 1]
			makePart(cb, "Bundle_" .. s .. "_" .. h, Vector3.new(0.42, 0.16, 0.78), CFrame.new(sx, sy, 0) * CFrame.Angles(0, math.rad((h - 1) * 4), 0), col, Enum.Material.SmoothPlastic, 0, false, false)
		end
	end
	replacePrefab(miscFolder, "cash_stack_big", cb)

	-- router_box
	local rb = Instance.new("Model")
	local rBody = makePart(rb, "RouterBody", Vector3.new(1.5, 0.42, 0.95), CFrame.new(0, 0.21, 0), Color3.fromRGB(238, 240, 242), Enum.Material.SmoothPlastic, 0, false, false)
	rb.PrimaryPart = rBody
	makePart(rb, "RouterTrim", Vector3.new(1.42, 0.28, 0.10), CFrame.new(0, 0.21, -0.46), Color3.fromRGB(42, 46, 52), Enum.Material.SmoothPlastic, 0, false, false)
	makeCyl(rb, "AntL", 0.045, 1.15, CFrame.new(-0.55, 0.82, 0.25), Color3.fromRGB(36, 38, 42), Enum.Material.SmoothPlastic, false)
	makeCyl(rb, "AntR", 0.045, 1.15, CFrame.new(0.55, 0.82, 0.25), Color3.fromRGB(36, 38, 42), Enum.Material.SmoothPlastic, false)
	makePart(rb, "StatusLED", Vector3.new(0.14, 0.14, 0.12), CFrame.new(-0.42, 0.21, -0.48), Color3.fromRGB(46, 214, 114), Enum.Material.Neon, 0, false, false)
	replacePrefab(miscFolder, "router_box", rb)

	-- kucing_tidur: Prefer cloning verified Creator Store Sleeping Cats mesh from PropertiHidup if available, else cute sculpted tabby!
	local env = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Environment")
	local properti = env and env:FindFirstChild("PropertiHidup")
	local csCat = properti and properti:FindFirstChild("KucingKampung_1")
	local catModel: Model
	if csCat and csCat:IsA("Model") then
		catModel = csCat:Clone()
		for _, d in ipairs(catModel:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			elseif d:IsA("LuaSourceContainer") or d:IsA("Sound") then
				d:Destroy()
			end
		end
		local bcf, bsz = catModel:GetBoundingBox()
		local bot = Vector3.new(bcf.Position.X, bcf.Position.Y - bsz.Y * 0.5, bcf.Position.Z)
		catModel:PivotTo(catModel:GetPivot() - bot)
	else
		catModel = Instance.new("Model")
		local mat = makePart(catModel, "KesetKucing", Vector3.new(2.2, 0.10, 1.8), CFrame.new(0, 0.05, 0), Color3.fromRGB(168, 128, 78), Enum.Material.Fabric, 0, false, false)
		catModel.PrimaryPart = mat
		local body = makePart(catModel, "BadanKucing", Vector3.new(1.35, 0.68, 1.05), CFrame.new(0, 0.42, 0), Color3.fromRGB(234, 146, 56), Enum.Material.SmoothPlastic, 0, false, false)
		Instance.new("SpecialMesh", body).MeshType = Enum.MeshType.Sphere
		local head = makePart(catModel, "KepalaKucing", Vector3.new(0.72, 0.62, 0.68), CFrame.new(-0.56, 0.48, -0.22), Color3.fromRGB(242, 162, 74), Enum.Material.SmoothPlastic, 0, false, false)
		Instance.new("SpecialMesh", head).MeshType = Enum.MeshType.Sphere
		makePart(catModel, "Belang1", Vector3.new(0.24, 0.56, 0.96), CFrame.new(0.08, 0.46, 0), Color3.fromRGB(178, 92, 28), Enum.Material.SmoothPlastic, 0, false, false)
		makePart(catModel, "TelingaL", Vector3.new(0.18, 0.28, 0.14), CFrame.new(-0.68, 0.80, -0.34), Color3.fromRGB(234, 146, 56), Enum.Material.SmoothPlastic, 0, false, false)
		makePart(catModel, "TelingaR", Vector3.new(0.18, 0.28, 0.14), CFrame.new(-0.44, 0.80, -0.34), Color3.fromRGB(234, 146, 56), Enum.Material.SmoothPlastic, 0, false, false)
		makePart(catModel, "EkorKucing", Vector3.new(0.95, 0.18, 0.22), CFrame.new(0.55, 0.20, -0.35) * CFrame.Angles(0, math.rad(28), 0), Color3.fromRGB(218, 126, 44), Enum.Material.SmoothPlastic, 0, false, false)
	end
	replacePrefab(miscFolder, "kucing_tidur", catModel)
end

-- -------------------------------------------------------------------------
-- 2G. R15 CUSTOMER & EMPLOYEE RIGS (4 NEW CUSTOMERS + kasir_npc_default!)
-- -------------------------------------------------------------------------
local function weldAccessoryPart(target: BasePart, part: BasePart, offset: CFrame)
	part.CFrame = target.CFrame * offset
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	local wc = Instance.new("WeldConstraint")
	wc.Part0 = target
	wc.Part1 = part
	wc.Parent = part
end

local function createR15Variant(
	targetFolder: Folder,
	rigName: string,
	baseTemplateName: string,
	cfg: { skin: Color3, shirt: Color3, pants: Color3, hat: Color3?, extras: string? }
)
	local base = customersFolder:FindFirstChild(baseTemplateName)
		or customersFolder:FindFirstChild("bapak_tagihan")
		or customersFolder:FindFirstChildOfClass("Model")
	assert(base and base:IsA("Model"), "Missing base R15 rig for " .. rigName)

	local rig = base:Clone()
	rig.Name = rigName
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then
			d:Destroy()
		end
	end

	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	rig.PrimaryPart = hrp

	local bc = rig:FindFirstChildOfClass("BodyColors")
	if bc then
		bc.HeadColor3 = cfg.skin
		bc.LeftArmColor3 = cfg.skin
		bc.RightArmColor3 = cfg.skin
	end
	for _, nm in ipairs({ "Head", "LeftHand", "RightHand" }) do
		local p = rig:FindFirstChild(nm)
		if p and p:IsA("BasePart") then p.Color = cfg.skin end
	end
	local s = rig:FindFirstChildOfClass("Shirt")
	if s then s.Color3 = cfg.shirt elseif bc then bc.TorsoColor3 = cfg.shirt end
	local pt = rig:FindFirstChildOfClass("Pants")
	if pt then pt.Color3 = cfg.pants elseif bc then bc.LeftLegColor3 = cfg.pants; bc.RightLegColor3 = cfg.pants end

	if cfg.hat then
		for _, ch in ipairs(rig:GetChildren()) do
			if ch:IsA("Accessory") then
				local h = ch:FindFirstChild("Handle")
				if h and h:IsA("BasePart") then
					local sm = h:FindFirstChildOfClass("SpecialMesh")
					if sm and sm.TextureId ~= "" then
						sm.VertexColor = Vector3.new(cfg.hat.R, cfg.hat.G, cfg.hat.B)
					else
						h.Color = cfg.hat
					end
				end
			end
		end
	end

	local head = rig:FindFirstChild("Head") :: BasePart?
	local ut = rig:FindFirstChild("UpperTorso") :: BasePart?
	local lHand = rig:FindFirstChild("LeftHand") :: BasePart?

	if cfg.extras == "juragan" then
		if head then
			local shades = Instance.new("Part")
			shades.Name = "KacamataJuragan"
			shades.Size = Vector3.new(1.06, 0.28, 0.14)
			shades.Color = Color3.fromRGB(28, 30, 34)
			shades.Material = Enum.Material.Metal
			shades.Parent = rig
			weldAccessoryPart(head, shades, CFrame.new(0, 0.08, -0.58))
			local peci = Instance.new("Part")
			peci.Name = "PeciBeludru"
			peci.Size = Vector3.new(1.20, 0.56, 1.26)
			peci.Color = Color3.fromRGB(26, 26, 30)
			peci.Material = Enum.Material.Fabric
			peci.Parent = rig
			weldAccessoryPart(head, peci, CFrame.new(0, 0.60, 0))
		end
		if lHand then
			local bag = Instance.new("Part")
			bag.Name = "TasKulitJuragan"
			bag.Size = Vector3.new(0.28, 0.95, 1.35)
			bag.Color = Color3.fromRGB(94, 56, 32)
			bag.Material = Enum.Material.Leather
			bag.Parent = rig
			weldAccessoryPart(lHand, bag, CFrame.new(0, -0.55, 0))
		end
	elseif cfg.extras == "penipu" then
		if head then
			local shades = Instance.new("Part")
			shades.Name = "KacamataHitam"
			shades.Size = Vector3.new(1.08, 0.26, 0.12)
			shades.Color = Color3.fromRGB(20, 20, 24)
			shades.Material = Enum.Material.SmoothPlastic
			shades.Parent = rig
			weldAccessoryPart(head, shades, CFrame.new(0, 0.06, -0.58))
			local cap = Instance.new("Part")
			cap.Name = "TopiMiring"
			cap.Size = Vector3.new(1.24, 0.34, 1.48)
			cap.Color = Color3.fromRGB(48, 52, 62)
			cap.Material = Enum.Material.Fabric
			cap.Parent = rig
			weldAccessoryPart(head, cap, CFrame.new(0, 0.52, -0.10) * CFrame.Angles(0, math.rad(14), math.rad(-6)))
		end
	elseif cfg.extras == "mahasiswa" and ut then
		local pack = Instance.new("Part")
		pack.Name = "RanselSkripsi"
		pack.Size = Vector3.new(1.38, 1.65, 0.72)
		pack.Color = Color3.fromRGB(64, 78, 96)
		pack.Material = Enum.Material.Fabric
		pack.Parent = rig
		weldAccessoryPart(ut, pack, CFrame.new(0, -0.05, ut.Size.Z * 0.5 + 0.36))
	elseif cfg.extras == "pedagang" then
		if ut then
			local apron = Instance.new("Part")
			apron.Name = "CelemekPasar"
			apron.Size = Vector3.new(ut.Size.X * 0.94, 1.85, 0.12)
			apron.Color = Color3.fromRGB(198, 96, 36)
			apron.Material = Enum.Material.Fabric
			apron.Parent = rig
			weldAccessoryPart(ut, apron, CFrame.new(0, -0.55, -(ut.Size.Z * 0.5 + 0.05)))
		end
		if lHand then
			local basket = Instance.new("Part")
			basket.Name = "KeranjangPasar"
			basket.Size = Vector3.new(0.85, 0.78, 1.05)
			basket.Color = Color3.fromRGB(178, 138, 76)
			basket.Material = Enum.Material.WoodPlanks
			basket.Parent = rig
			weldAccessoryPart(lHand, basket, CFrame.new(0, -0.52, 0))
		end
	elseif cfg.extras == "kasir_uniform" and ut then
		local lanyard = Instance.new("Part")
		lanyard.Name = "BadgeKasir"
		lanyard.Size = Vector3.new(0.46, 0.62, 0.06)
		lanyard.Color = Color3.fromRGB(246, 224, 128)
		lanyard.Material = Enum.Material.SmoothPlastic
		lanyard.Parent = rig
		weldAccessoryPart(ut, lanyard, CFrame.new(0.32, 0.08, -(ut.Size.Z * 0.5 + 0.05)))
	end

	-- Lock zero-physics R15 state
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			if d == hrp then
				d.Anchored = true
			else
				d.Anchored = false
				d.Massless = true
			end
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local hum = rig:FindFirstChildOfClass("Humanoid") or Instance.new("Humanoid")
	hum.Parent = rig
	hum.EvaluateStateMachine = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff

	replacePrefab(targetFolder, rigName, rig)
end

createR15Variant(customersFolder, "vip_juragan", "bapak_tagihan", {
	skin = Color3.fromRGB(224, 180, 144),
	shirt = Color3.fromRGB(198, 152, 48),
	pants = Color3.fromRGB(34, 38, 44),
	extras = "juragan",
})
createR15Variant(customersFolder, "penipu_kasbon", "karyawan_qris", {
	skin = Color3.fromRGB(214, 168, 132),
	shirt = Color3.fromRGB(58, 62, 72),
	pants = Color3.fromRGB(42, 44, 50),
	extras = "penipu",
})
createR15Variant(customersFolder, "mahasiswa_skripsi", "bocil_topup", {
	skin = Color3.fromRGB(232, 192, 158),
	shirt = Color3.fromRGB(44, 72, 124),
	pants = Color3.fromRGB(52, 68, 92),
	extras = "mahasiswa",
})
createR15Variant(customersFolder, "pedagang_pasar", "warga_warung", {
	skin = Color3.fromRGB(216, 166, 126),
	shirt = Color3.fromRGB(242, 212, 158),
	pants = Color3.fromRGB(84, 64, 48),
	hat = Color3.fromRGB(196, 86, 42),
	extras = "pedagang",
})
createR15Variant(employeesFolder, "kasir_npc_default", "karyawan_qris", {
	skin = Color3.fromRGB(234, 194, 160),
	shirt = Color3.fromRGB(22, 142, 86),
	pants = Color3.fromRGB(38, 44, 52),
	extras = "kasir_uniform",
})

-- Final strict Zero-Script audit across ReplicatedStorage.Assets & Workspace.Plots
local strayAssets, strayPlots = 0, 0
for _, d in ipairs(assets:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		strayAssets += 1
		d:Destroy()
	end
end
for _, d in ipairs(plotsFolder:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		strayPlots += 1
		d:Destroy()
	end
end

local function listNames(f: Folder): string
	local t = {}
	for _, c in ipairs(f:GetChildren()) do table.insert(t, c.Name) end
	table.sort(t)
	return table.concat(t, ",")
end

return string.format(
	"03_PLOT_ANCHORS_AND_PREFABS DONE: Updated %d Plots (SeatNode_01..08, ACSlot_1..2, VisualMounts+Decor, RouterAnchor+WallBox, MCBAnchor+MCBPrompt[false], StatusSignAnchor+RestModePrompt, Counters 1..3 + CashierPromptAnchor + CollectPrompt[false]).\nAssets:\n- Computers: %s\n- Printers: %s\n- Signs: %s\n- Seating: %s\n- AC: %s\n- Misc: %s\n- Customers: %s\n- Employees: %s\nAudit: strayAssets=%d, strayPlots=%d",
	plotsCompleted,
	listNames(computersFolder),
	listNames(printersFolder),
	listNames(signsFolder),
	listNames(seatingFolder),
	listNames(acFolder),
	listNames(miscFolder),
	listNames(customersFolder),
	listNames(employeesFolder),
	strayAssets,
	strayPlots
)
