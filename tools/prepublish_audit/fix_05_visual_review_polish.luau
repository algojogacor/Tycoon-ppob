--!strict
-- tools/prepublish_audit/fix_05_visual_review_polish.luau
-- Round 1.5 Visual Polish (< 24 KB, 1x execute_luau, idempotent):
--   B: Geometric-box rescue of Plot_3 CreatorStoreProps & river sweep (0 items in AirSungaiKampung X=[238.5..265.5]).
--  C1: Clear HorizonPerbukitan.RumahSiluetLuar_* blocking Gapura roads or buried in hills + lush flanking trees.
--  C2: Shift TiangListrik_43 -> X=129.8, TiangListrik_19 -> X=231.8, TiangListrik_11 -> X=-296 (arm +Z) + rewire KabelListrik.
--   D: WartegBahariKampung warm +X storefront facade, WarungKopiBuTini wood backing/posts + Lampu shift, Cameo_54 -> Bundaran sidewalk.

local Workspace = game:GetService("Workspace")
local mapFolder = Workspace:FindFirstChild("Map")
assert(mapFolder, "[fix_05] Workspace.Map missing")
local env = mapFolder:FindFirstChild("Environment")
assert(env, "[fix_05] Workspace.Map.Environment missing")

local plotsFolder = Workspace:FindFirstChild("Plots")
local propFolder = env:FindFirstChild("PropertiHidup")
local horizonFolder = env:FindFirstChild("HorizonPerbukitan")
local tiangFolder = env:FindFirstChild("TiangDanKabel")
local landmarksFolder = env:FindFirstChild("LandmarksKampung")
local wargaFolder = env:FindFirstChild("WargaAmbient")
local hidupFolder = env:FindFirstChild("HidupkanBangunan")
local bp = Workspace:FindFirstChild("Baseplate")
local baseplateTopY = if bp and bp:IsA("BasePart") then (bp.Position.Y + bp.Size.Y * 0.5) else -0.08

local oldPolish = env:FindFirstChild("PolishVisual_R15")
if oldPolish then oldPolish:Destroy() end
local polishRoot = Instance.new("Folder")
polishRoot.Name = "PolishVisual_R15"

local V, CF, ANG, C3, M, rad = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB, Enum.Material, math.rad
local stats = { plotProps = 0, riverMoved = 0, silCleared = 0, hTrees = 0, poles = 0, cables = 0, warteg = 0, buTini = 0, cameo = 0 }

local function pBounds(p: BasePart): (Vector3, Vector3)
	local cf, h = p.CFrame, p.Size * 0.5
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z
	local ey = math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z
	local ez = math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	local pos = cf.Position
	return V(pos.X - ex, pos.Y - ey, pos.Z - ez), V(pos.X + ex, pos.Y + ey, pos.Z + ez)
end

local function vBounds(root: Instance): (boolean, Vector3, Vector3)
	local mnX, mnY, mnZ, mxX, mxY, mxZ = math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge
	local ok = false
	local function vis(inst: Instance)
		if inst:IsA("BasePart") and inst.Transparency < 0.95 then
			ok = true
			local a, b = pBounds(inst)
			if a.X < mnX then mnX = a.X end; if a.Y < mnY then mnY = a.Y end; if a.Z < mnZ then mnZ = a.Z end
			if b.X > mxX then mxX = b.X end; if b.Y > mxY then mxY = b.Y end; if b.Z > mxZ then mxZ = b.Z end
		end
	end
	vis(root)
	for _, d in ipairs(root:GetDescendants()) do vis(d) end
	if not ok then return false, Vector3.zero, Vector3.zero end
	return true, V(mnX, mnY, mnZ), V(mxX, mxY, mxZ)
end

local function shiftDirect(root: Instance, delta: Vector3)
	if delta.Magnitude < 1e-4 then return end
	if root:IsA("BasePart") then
		root.CFrame = root.CFrame + delta
	else
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") then d.CFrame = d.CFrame + delta end
		end
		if root:IsA("Model") and not root.PrimaryPart then
			local ok, a, b = vBounds(root)
			if ok then root.WorldPivot = CF((a + b) * 0.5) end
		end
	end
end

local function moveByBox(root: Instance, tx: number, tMinY: number, tz: number): boolean
	local ok, a, b = vBounds(root)
	if not ok then return false end
	local c = (a + b) * 0.5
	local d = V(tx - c.X, tMinY - a.Y, tz - c.Z)
	if d.Magnitude > 0.02 then shiftDirect(root, d); return true end
	return false
end

local function groundY(x: number, z: number, startY: number, ex: Instance?): number
	local exc: { Instance } = {}
	if ex then table.insert(exc, ex) end
	for _, nm in ipairs({ "PepohonanKampung", "TiangDanKabel", "WargaAmbient", "PropertiHidup", "HorizonPerbukitan", "PerimeterBarriers" }) do
		local f = env:FindFirstChild(nm)
		if f and f ~= ex then table.insert(exc, f) end
	end
	local rp = RaycastParams.new()
	rp.FilterType, rp.FilterDescendantsInstances, rp.IgnoreWater = Enum.RaycastFilterType.Exclude, exc, true
	local cy = startY
	for _ = 1, 8 do
		local res = Workspace:Raycast(V(x, cy, z), V(0, -40, 0), rp)
		if not res then break end
		local hit = res.Instance
		if hit:IsA("BasePart") and hit.Transparency < 0.95 and res.Normal.Y > 0.65 then return res.Position.Y end
		table.insert(exc, hit); rp.FilterDescendantsInstances = exc; cy = res.Position.Y - 0.05
	end
	return baseplateTopY
end

local function mk(par: Instance, nm: string, sz: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, tr: number?, colFlag: boolean?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material, p.Transparency = nm, sz, cf, col, mat or M.SmoothPlastic, tr or 0
	p.Anchored = true
	local c = if colFlag == nil then false else colFlag
	p.CanCollide, p.CanQuery, p.CanTouch = c, c, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = par
	return p
end

local function addSign(part: BasePart, face: Enum.NormalId, title: string, sub: string, bg: Color3, fg: Color3, sc: Color3)
	local sg = Instance.new("SurfaceGui")
	sg.Name, sg.Face, sg.SizingMode, sg.PixelsPerStud, sg.LightInfluence = "SignGui_" .. face.Name, face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 36, 0.16
	sg.Parent = part
	local f = Instance.new("Frame"); f.Size, f.BackgroundColor3, f.BorderSizePixel, f.Parent = UDim2.fromScale(1, 1), bg, 0, sg
	local st = Instance.new("UIStroke"); st.Color, st.Thickness, st.Parent = C3(244, 206, 98), 4, f
	local t = Instance.new("TextLabel")
	t.Size, t.Position, t.BackgroundTransparency, t.Font, t.TextScaled, t.TextWrapped, t.TextColor3, t.Text, t.AutoLocalize, t.Parent = UDim2.new(0.94, 0, 0.54, 0), UDim2.new(0.03, 0, 0.07, 0), 1, Enum.Font.GothamBlack, true, true, fg, title, false, f
	local s = Instance.new("TextLabel")
	s.Size, s.Position, s.BackgroundTransparency, s.Font, s.TextScaled, s.TextWrapped, s.TextColor3, s.Text, s.AutoLocalize, s.Parent = UDim2.new(0.92, 0, 0.32, 0), UDim2.new(0.04, 0, 0.62, 0), 1, Enum.Font.GothamBold, true, true, sc, sub, false, f
end

local function setPropFlags(root: Instance)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false end
	end
	if root:IsA("BasePart") then root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch = true, false, false, false end
end

local function inRiver(a: Vector3, b: Vector3): boolean
	return b.X >= 238.5 and a.X <= 265.5 and a.Y < 12.0
end

-- === DEFECT B: RESCUE PLOT CREATORSTOREPROPS & RIVER SWEEP ===
if plotsFolder then
	for i = 1, 6 do
		local plot = plotsFolder:FindFirstChild("Plot_" .. i)
		local gnd = plot and plot:FindFirstChild("PlotGround")
		local csp = plot and plot:FindFirstChild("CreatorStoreProps")
		if plot and gnd and gnd:IsA("BasePart") and csp then
			local oCf, pTopY = gnd.CFrame, gnd.Position.Y + gnd.Size.Y * 0.5
			local seats = plot:FindFirstChild("SeatNodes")
			local function fixProp(nm: string, tgtW: Vector3, gy: number)
				local inst = csp:FindFirstChild(nm)
				if not inst then return end
				local ok, a, b = vBounds(inst)
				if not ok then return end
				local c = (a + b) * 0.5
				if inRiver(a, b) or math.sqrt((c.X - tgtW.X) ^ 2 + (c.Z - tgtW.Z) ^ 2) > 2.5 or math.abs(a.Y - gy) > 0.25 then
					moveByBox(inst, tgtW.X, gy, tgtW.Z)
					setPropFlags(inst)
					stats.plotProps += 1
				end
			end
			fixProp("MotorWargaParkir1", oCf:PointToWorldSpace(V(-28.6, 0, -22.6)), pTopY)
			fixProp("SepedaTerasLoket", oCf:PointToWorldSpace(V(28.4, 0, -22.6)), pTopY)
			for sIdx = 1, 4 do
				local sn = seats and seats:FindFirstChild(string.format("SeatNode_%02d", sIdx))
				if sn and sn:IsA("BasePart") then
					local fy = groundY(sn.Position.X, sn.Position.Z, pTopY + 3.0, csp:FindFirstChild("KursiTunggu" .. sIdx))
					if fy < pTopY - 0.1 or fy > pTopY + 1.5 then fy = pTopY + 0.15 end
					fixProp("KursiTunggu" .. sIdx, sn.Position, fy)
				end
			end
			for _, ch in ipairs(csp:GetChildren()) do
				local nl = string.lower(ch.Name)
				if string.find(nl, "sampah") or string.find(nl, "trash") or string.find(nl, "bin") then
					fixProp(ch.Name, oCf:PointToWorldSpace(V(7.8, 0, -15.2)), pTopY)
				end
			end
			for _, ch in ipairs(csp:GetChildren()) do
				local ok, a, b = vBounds(ch)
				if ok and inRiver(a, b) then
					local fb = oCf:PointToWorldSpace(V(22.0, 0, -20.0))
					moveByBox(ch, fb.X, pTopY, fb.Z); setPropFlags(ch); stats.riverMoved += 1
				end
			end
		end
	end
end
if propFolder then
	for _, ch in ipairs(propFolder:GetChildren()) do
		local ok, a, b = vBounds(ch)
		if ok and inRiver(a, b) then
			local c = (a + b) * 0.5
			local sx = if c.X < 252 then 231.5 else 272.5
			moveByBox(ch, sx, groundY(sx, c.Z, 8.0, ch), c.Z); stats.riverMoved += 1
		end
	end
end

-- === DEFECT C1: CLEAR HORIZON SILHOUETTES IN GAPURA CORRIDORS / HILLS ===
if horizonFolder then
	local hills: { BasePart } = {}
	local tplTree: Instance? = nil
	for _, ch in ipairs(horizonFolder:GetChildren()) do
		if ch:IsA("BasePart") and (string.sub(ch.Name, 1, 10) == "BukitDalam" or string.sub(ch.Name, 1, 10) == "GunungLuar") then
			table.insert(hills, ch)
		elseif not tplTree and string.sub(ch.Name, 1, 14) == "PohonSabukLuar" then
			tplTree = ch
		end
	end
	local function inHill(pt: Vector3): boolean
		for _, h in ipairs(hills) do
			local loc = h.CFrame:PointToObjectSpace(pt)
			local rx, ry, rz = h.Size.X * 0.5, h.Size.Y * 0.5, h.Size.Z * 0.5
			if rx > 1 and ry > 1 and rz > 1 and ((loc.X / rx) ^ 2 + (loc.Y / ry) ^ 2 + (loc.Z / rz) ^ 2) < 0.98 then return true end
		end
		return false
	end
	for _, ch in ipairs(horizonFolder:GetChildren()) do
		if string.sub(ch.Name, 1, 15) == "RumahSiluetLuar" then
			local ok, a, b = vBounds(ch)
			if ok then
				local c = (a + b) * 0.5
				local blk = ((a.X < 28 and b.X > -28) and math.abs(c.Z) > 295)
					or ((a.Z < 80 and b.Z > 24) and math.abs(c.X) > 295)
					or ((a.Z < 28 and b.Z > -28) and math.abs(c.X) > 295)
				local bur = inHill(V(c.X, 2.5, c.Z)) or inHill(V(a.X + 1, 2.5, a.Z + 1)) or inHill(V(b.X - 1, 2.5, b.Z - 1))
				if blk or bur then ch:Destroy(); stats.silCleared += 1 end
			end
		end
	end
	if tplTree then
		for ti, tp in ipairs({ V(426, -0.2, 82), V(426, -0.2, 22), V(456, -0.2, 52), V(-426, -0.2, 82), V(-426, -0.2, 22), V(-30, -0.2, 434), V(30, -0.2, 434), V(-30, -0.2, -434), V(30, -0.2, -434) }) do
			local cl = tplTree:Clone(); cl.Name = "PohonHorizonAudit05_" .. ti
			moveByBox(cl, tp.X, tp.Y, tp.Z); setPropFlags(cl); cl.Parent = polishRoot; stats.hTrees += 1
		end
	end
end

-- === DEFECT C2: TIANG LISTRIK 43 / 19 / 11 + DRY SHOULDER SWEEP + REWIRE ===
local function poleInfo(pole: Instance): (BasePart?, { Vector3 })
	local trunk: BasePart? = nil
	local bestH, maxY = -1, -math.huge
	local list: { { min: Vector3, max: Vector3 } } = {}
	for _, d in ipairs(pole:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local a, b = pBounds(d); local sz = b - a
			if b.Y > maxY then maxY = b.Y end
			if sz.Y > bestH and math.max(sz.X, sz.Z) < 2.2 then bestH = sz.Y; trunk = d end
			table.insert(list, { min = a, max = b })
		end
	end
	local ins: { Vector3 } = {}
	local cross: { min: Vector3, max: Vector3 }? = nil
	local bestArm = 2.8
	for _, it in ipairs(list) do
		local sz = it.max - it.min
		if it.max.Y > maxY - 2.6 and it.min.Y > maxY - 4.8 and math.max(sz.X, sz.Z) < 1.15 and sz.Y < 3.0 then
			local c = (it.min + it.max) * 0.5; table.insert(ins, V(c.X, it.max.Y - 0.12, c.Z))
		elseif it.min.Y > maxY - 5.5 and sz.Y < 1.6 and math.max(sz.X, sz.Z) > bestArm then
			bestArm = math.max(sz.X, sz.Z); cross = it
		end
	end
	if #ins >= 2 then
		local bA, bB, bD = ins[1], ins[2], -1
		for i = 1, #ins do for j = i + 1, #ins do local dd = (ins[i] - ins[j]).Magnitude; if dd > bD then bD = dd; bA = ins[i]; bB = ins[j] end end end
		return trunk, { bA, bB }
	elseif cross then
		local c, sz = (cross.min + cross.max) * 0.5, cross.max - cross.min
		return trunk, if sz.X >= sz.Z then { V(c.X - sz.X * 0.38, cross.max.Y + 0.15, c.Z), V(c.X + sz.X * 0.38, cross.max.Y + 0.15, c.Z) } else { V(c.X, cross.max.Y + 0.15, c.Z - sz.Z * 0.38), V(c.X, cross.max.Y + 0.15, c.Z + sz.Z * 0.38) }
	elseif trunk then
		return trunk, { V(trunk.Position.X + 1.35, maxY - 1.2, trunk.Position.Z), V(trunk.Position.X - 1.35, maxY - 1.2, trunk.Position.Z) }
	end
	return nil, {}
end

if tiangFolder then
	local function shiftPole(idx: number, tx: number, tz: number)
		local pole = tiangFolder:FindFirstChild("TiangListrik_" .. idx)
		if not pole then return end
		local tr = poleInfo(pole)
		if not tr then return end
		local ok, a = vBounds(pole)
		local delta = V(tx - tr.Position.X, groundY(tx, tz, 6.0, pole) - (if ok then a.Y else 0.24), tz - tr.Position.Z)
		if delta.Magnitude > 0.05 then
			shiftDirect(pole, delta)
			local fl = tiangFolder:FindFirstChild("BrosurTiang_" .. idx)
			if fl and fl:IsA("BasePart") then fl.CFrame = fl.CFrame + V(delta.X, 0, delta.Z) end
			stats.poles += 1
		end
	end
	local p43 = tiangFolder:FindFirstChild("TiangListrik_43")
	if p43 then local t43 = poleInfo(p43); if t43 then shiftPole(43, 129.8, t43.Position.Z) end end
	shiftPole(19, 231.8, 39.2)
	local p11 = tiangFolder:FindFirstChild("TiangListrik_11")
	if p11 then
		shiftPole(11, -296.0, 39.2)
		local t11 = poleInfo(p11)
		if t11 then
			local armV, bestD = Vector3.zero, 1.5
			for _, d in ipairs(p11:GetDescendants()) do
				if d:IsA("BasePart") and d ~= t11 and d.Position.Y > 18 then
					local dv = V(d.Position.X - t11.Position.X, 0, d.Position.Z - t11.Position.Z)
					if dv.Magnitude > bestD then bestD = dv.Magnitude; armV = dv end
				end
			end
			if armV.Magnitude > 1.5 then
				local dDeg = math.deg(math.atan2(0, 1) - math.atan2(armV.X, armV.Z))
				if math.abs(dDeg) > 15 then
					local piv = V(t11.Position.X, 0, t11.Position.Z)
					local xf = CF(piv) * ANG(0, rad(dDeg), 0) * CF(-piv)
					for _, d in ipairs(p11:GetDescendants()) do if d:IsA("BasePart") then d.CFrame = xf * d.CFrame end end
					stats.poles += 1
				end
			end
		end
	end
	for idx = 1, 44 do
		local pole = tiangFolder:FindFirstChild("TiangListrik_" .. idx)
		if pole then
			local tr = poleInfo(pole)
			if tr then
				local tx, tz = tr.Position.X, tr.Position.Z
				local nx, nz = tx, tz
				if tx >= 237.5 and tx <= 266.5 then nx = if tx < 252 then 231.5 else 272.5 end
				if math.abs(nx) < 10.6 and math.abs(nz) > 42 then nx = if nx >= 0 then 15.2 else -15.2
				elseif nz > 43.2 and nz < 60.8 and math.abs(nx) > 12 then nz = if nz < 52 then 39.2 else 64.5
				elseif nz < -43.2 and nz > -60.8 and math.abs(nx) > 12 then nz = if nz > -52 then -39.2 else -64.5 end
				if math.abs(nx - tx) > 0.2 or math.abs(nz - tz) > 0.2 then shiftPole(idx, nx, nz) end
			end
		end
	end
	for _, ch in ipairs(tiangFolder:GetChildren()) do if ch.Name == "KabelListrik" then ch:Destroy() end end
	local ancs: { [number]: { Vector3 } } = {}
	for idx = 1, 44 do
		local pole = tiangFolder:FindFirstChild("TiangListrik_" .. idx)
		if pole then local _, a = poleInfo(pole); if #a >= 2 then ancs[idx] = a end end
	end
	local function sagWire(p1: Vector3, p2: Vector3, sag: number)
		for s = 0, 2 do
			local t0, t1 = s / 3, (s + 1) / 3
			local a, b = p1:Lerp(p2, t0) - V(0, 4 * sag * t0 * (1 - t0), 0), p1:Lerp(p2, t1) - V(0, 4 * sag * t1 * (1 - t1), 0)
			local len = (b - a).Magnitude
			if len > 0.2 then mk(tiangFolder, "KabelListrik", V(0.10, 0.10, len + 0.08), CFrame.lookAt((a + b) * 0.5, b), C3(28, 30, 34), M.SmoothPlastic, 0, false); stats.cables += 1 end
		end
	end
	for _, ch in ipairs({ { 1, 10 }, { 11, 21 }, { 22, 30 }, { 31, 34 }, { 35, 37 }, { 38, 41 }, { 42, 44 } }) do
		local prev: { Vector3 }? = nil
		for idx = ch[1], ch[2] do
			local cur = ancs[idx]
			if cur and prev then
				local c1, c2 = cur[1], cur[2]
				if (prev[1] - c2).Magnitude + (prev[2] - c1).Magnitude < (prev[1] - c1).Magnitude + (prev[2] - c2).Magnitude then c1, c2 = c2, c1 end
				if (prev[1] - c1).Magnitude < 125 then sagWire(prev[1], c1, 1.55); sagWire(prev[2], c2, 1.85) end
			end
			prev = cur
		end
	end
end

-- === DEFECT D: WARTEG +X FACADE, WARUNG BU TINI BACKING/LIGHT, CAMEO_54 ===
local warteg = landmarksFolder and landmarksFolder:FindFirstChild("WartegBahariKampung")
if warteg then
	local wTgt: Instance = warteg:FindFirstChild("Warteg") or warteg
	local okW, wMin, wMax = vBounds(wTgt)
	if okW then
		local wf = Instance.new("Model"); wf.Name = "WartegFasadTimur"; wf.Parent = polishRoot
		local xW, cz, fy = wMax.X + 0.08, (wMin.Z + wMax.Z) * 0.5, math.max(0.24, wMin.Y)
		mk(wf, "LisBataWarteg", V(0.28, 2.4, 17.6), CF(xW + 0.04, fy + 1.2, cz), C3(168, 92, 58), M.Brick)
		mk(wf, "LisKremWarteg", V(0.32, 0.24, 17.8), CF(xW + 0.06, fy + 2.46, cz), C3(244, 232, 206), M.Concrete)
		for _, dz in ipairs({ -8.6, 8.6 }) do mk(wf, "PilarSudutWarteg", V(0.42, 8.8, 0.55), CF(xW + 0.12, fy + 4.4, cz + dz), C3(242, 234, 212), M.Concrete) end
		local winZ, doorZ = cz - 2.4, cz + 4.8
		mk(wf, "BackdropJendelaWarteg", V(0.18, 4.1, 7.4), CF(xW + 0.06, fy + 4.9, winZ), C3(62, 42, 28))
		mk(wf, "KacaSajiWarteg", V(0.08, 3.8, 7.0), CF(xW + 0.16, fy + 4.9, winZ), C3(198, 232, 240), M.Glass, 0.45)
		mk(wf, "KusenAtasJendela", V(0.34, 0.30, 7.8), CF(xW + 0.14, fy + 7.0, winZ), C3(114, 70, 38), M.Wood)
		mk(wf, "MejaSajiJendela", V(0.95, 0.26, 8.0), CF(xW + 0.46, fy + 2.75, winZ), C3(132, 84, 46), M.WoodPlanks)
		for _, mz in ipairs({ -3.75, -1.25, 1.25, 3.75 }) do mk(wf, "KusenVertJendela", V(0.30, 4.3, 0.24), CF(xW + 0.15, fy + 4.9, winZ + mz), C3(114, 70, 38), M.Wood) end
		mk(wf, "BackdropPintuWarteg", V(0.20, 7.1, 3.6), CF(xW + 0.06, fy + 3.55, doorZ), C3(52, 36, 26))
		mk(wf, "KusenPintuAtas", V(0.38, 0.34, 4.1), CF(xW + 0.16, fy + 7.22, doorZ), C3(110, 68, 36), M.Wood)
		for _, dz in ipairs({ -1.9, 1.9 }) do mk(wf, "KusenPintuSisi", V(0.38, 7.2, 0.30), CF(xW + 0.16, fy + 3.6, doorZ + dz), C3(110, 68, 36), M.Wood) end
		mk(wf, "DaunPintuTerbuka", V(0.20, 6.9, 2.2), CF(xW + 0.72, fy + 3.48, doorZ + 1.45) * ANG(0, rad(-34), 0), C3(138, 86, 48), M.WoodPlanks)
		local sCols = { C3(26, 134, 76), C3(242, 194, 44) }
		for si = 0, 7 do mk(wf, "KanopiStrip_" .. (si + 1), V(3.8, 0.22, 2.08), CF(xW + 1.9, fy + 8.15, (cz - 7.35) + si * 2.1) * ANG(0, 0, rad(-10)), sCols[(si % 2) + 1], M.Fabric) end
		mk(wf, "LisDepanKanopi", V(0.18, 0.55, 16.8), CF(xW + 3.72, fy + 7.62, cz), C3(242, 194, 44), M.Fabric)
		for _, bz in ipairs({ cz - 7.8, cz, cz + 7.8 }) do mk(wf, "SikuKanopi", V(3.2, 0.16, 0.16), CF(xW + 1.5, fy + 7.45, bz) * ANG(0, 0, rad(18)), C3(54, 58, 64), M.Metal) end
		local mPos = V(xW + 3.84, fy + 8.48, cz)
		mk(wf, "BingkaiMenuWarteg", V(0.32, 2.15, 7.6), CF(mPos - V(0.10, 0, 0)), C3(98, 60, 32), M.Wood)
		local mB = mk(wf, "PapanMenuWartegTimur", V(7.2, 1.85, 0.24), CFrame.lookAt(mPos, mPos + V(1, 0, 0)), C3(24, 114, 68))
		addSign(mB, Enum.NormalId.Front, "MASAKAN RUMAHAN • SEDIA 20+ LAUK", "NASI RAMES • OREK • SAYUR ASEM • BUKA 24 JAM", C3(22, 112, 66), C3(255, 252, 236), C3(255, 224, 108))
		local pp = warteg:FindFirstChild("PapanNamaUsaha")
		if pp and pp:IsA("BasePart") then pp.CFrame = CFrame.lookAt(V(xW + 0.35, 10.6, cz), V(xW + 5.35, 10.6, cz)) end
		stats.warteg = #wf:GetChildren()
	end
end

local buTiniModel = landmarksFolder and landmarksFolder:FindFirstChild("WarungKopiBuTini")
local buTiniInt = hidupFolder and hidupFolder:FindFirstChild("Interior_WarungBuTini")
if buTiniInt then
	local mt = buTiniInt:FindFirstChild("MenuTini")
	if mt and mt:IsA("BasePart") then
		local bf = Instance.new("Model"); bf.Name = "RangkaMenuBuTini"; bf.Parent = polishRoot
		local mCf, mSz = mt.CFrame, mt.Size
		mk(bf, "PapanBelakangMenuTini", V(mSz.X + 0.34, mSz.Y + 0.34, 0.24), mCf * CF(0, 0, 0.14), C3(106, 66, 36), M.WoodPlanks)
		local pH = math.max(1.0, (mt.Position.Y + mSz.Y * 0.5 + 0.16) - 0.28)
		for _, sx in ipairs({ -(mSz.X * 0.42), mSz.X * 0.42 }) do
			local wp = (mCf * CF(sx, 0, 0.18)).Position
			mk(bf, "TiangMenuTini", V(0.26, pH, 0.26), CF(wp.X, 0.28 + pH * 0.5, wp.Z), C3(92, 56, 30), M.Wood)
		end
		stats.buTini += 1
	end
	local lmp = buTiniInt:FindFirstChild("LampuBuTini", true)
	if lmp then moveByBox(lmp, 50.2, 5.8, 14.4); stats.buTini += 1 end
end
if buTiniModel then
	local lmpM = buTiniModel:FindFirstChild("LampuBuTini", true)
	if lmpM then moveByBox(lmpM, 50.2, 5.8, 14.4); stats.buTini += 1 end
	local pp = buTiniModel:FindFirstChild("PapanNamaUsaha", true)
	if pp and pp:IsA("BasePart") then
		local pf = Instance.new("Model"); pf.Name = "RangkaPapanBuTini"; pf.Parent = polishRoot
		local pCf, pSz = pp.CFrame, pp.Size
		local fd = math.max(0.36, pSz.Z + 0.18)
		mk(pf, "FrameAtas", V(pSz.X + 0.5, 0.28, fd), pCf * CF(0, pSz.Y * 0.5 + 0.12, 0), C3(98, 60, 32), M.Wood)
		mk(pf, "FrameBawah", V(pSz.X + 0.5, 0.28, fd), pCf * CF(0, -(pSz.Y * 0.5 + 0.12), 0), C3(98, 60, 32), M.Wood)
		mk(pf, "FrameKiri", V(0.28, pSz.Y + 0.5, fd), pCf * CF(-(pSz.X * 0.5 + 0.12), 0, 0), C3(98, 60, 32), M.Wood)
		mk(pf, "FrameKanan", V(0.28, pSz.Y + 0.5, fd), pCf * CF(pSz.X * 0.5 + 0.12, 0, 0), C3(98, 60, 32), M.Wood)
		local pH = math.max(1.0, (pp.Position.Y - pSz.Y * 0.5 - 0.12) - 0.28)
		for _, sx in ipairs({ -(pSz.X * 0.38), pSz.X * 0.38 }) do
			local wp = (pCf * CF(sx, 0, 0)).Position
			mk(pf, "TiangPapanBuTini", V(0.32, pH, 0.32), CF(wp.X, 0.28 + pH * 0.5, wp.Z), C3(86, 52, 28), M.Wood)
		end
		stats.buTini += 1
	end
end

if wargaFolder then
	local miaw = wargaFolder:FindFirstChild("Cameo_54_BangMiawHeadsetOranye")
	if miaw and moveByBox(miaw, 15.2, groundY(15.2, 15.2, 5.0, miaw), 15.2) then stats.cameo += 1 end
	local cat = wargaFolder:FindFirstChild("Prop_KucingTidurMiaw")
	if cat and moveByBox(cat, 16.6, groundY(16.6, 16.0, 5.0, cat), 16.0) then stats.cameo += 1 end
end

polishRoot.Parent = env
return string.format("FIX_05_VISUAL_POLISH_OK: plotProps=%d riverMoved=%d silCleared=%d hTrees=%d poles=%d cables=%d warteg=%d buTini=%d cameo=%d",
	stats.plotProps, stats.riverMoved, stats.silCleared, stats.hTrees, stats.poles, stats.cables, stats.warteg, stats.buTini, stats.cameo)
