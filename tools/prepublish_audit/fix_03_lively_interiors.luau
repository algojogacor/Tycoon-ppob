--!strict
-- tools/prepublish_audit/fix_03_lively_interiors.luau
-- Pre-Publish Audit Category 3: Warm, Detailed, Lively Indonesian Kampung Interiors & Stalls
-- Idempotent (rebuilds Workspace.Map.Environment.HidupkanBangunan; stamps Audit03_Oriented=true).
-- Guardrails: 0 scripts/sounds/prompts, 0 real brands, 0 Akhir Pekan IP, all parts Anchored=true,
-- all PointLights Brightness <= 0.42 (<= 0.45), posed R15s EvaluateStateMachine=false & Anchored=true.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local mapFolder = Workspace:FindFirstChild("Map")
assert(mapFolder, "[fix_03] Workspace.Map tidak ditemukan!")
local env = mapFolder:FindFirstChild("Environment")
assert(env, "[fix_03] Workspace.Map.Environment tidak ditemukan!")

local landmarks = env:FindFirstChild("LandmarksKampung")
local roadsFolder = env:FindFirstChild("RoadsAndGangs")
local riverFolder = env:FindFirstChild("SungaiSawahDanGapura")
local wargaAmbient = env:FindFirstChild("WargaAmbient")
local assets = ReplicatedStorage:FindFirstChild("Assets")
local customersFolder = assets and (assets:FindFirstChild("Customers") or assets:FindFirstChild("CustomerRigs"))

local oldRoot = env:FindFirstChild("HidupkanBangunan")
if oldRoot then
	oldRoot:Destroy()
	task.wait()
end

local root = Instance.new("Folder")
root.Name = "HidupkanBangunan"

local V = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local C3 = Color3.fromRGB
local M = Enum.Material
local rad = math.rad

local stats = { parts = 0, lights = 0, npcs = 0, zones = 0, badRigHeightCount = 0, oriented = {} :: { string }, hollowed = {} :: { string } }

-- Warm Indonesian Kampung Palette
local COL_CREAM = C3(246, 238, 220)
local COL_CONC = C3(194, 184, 166)
local COL_TILE = C3(236, 230, 214)
local COL_TEAK = C3(122, 78, 44)
local COL_WOOD = C3(168, 124, 74)
local COL_BAMBOO = C3(184, 152, 86)
local COL_PANDAN = C3(178, 156, 94)
local COL_EMERALD = C3(22, 114, 70)
local COL_TEAL = C3(34, 146, 138)
local COL_GOLD = C3(224, 178, 56)
local COL_RED = C3(196, 48, 38)
local COL_YELLOW = C3(244, 184, 34)
local COL_BLUE = C3(42, 122, 188)
local COL_GREEN = C3(48, 152, 78)
local COL_LPG = C3(116, 184, 82)
local COL_GALON = C3(64, 162, 224)
local COL_IRON = C3(52, 56, 62)
local COL_STONE = C3(88, 90, 94)
local COL_CHALK = C3(34, 82, 54)
local COL_TERRA = C3(194, 128, 72)
local COL_BULB_W = C3(246, 212, 138)
local COL_BULB_C = C3(252, 244, 218)
local SK_L, SK_W, SK_T, SK_D = C3(236, 200, 168), C3(220, 178, 142), C3(198, 152, 116), C3(174, 128, 96)

-- =========================================================================
-- CORE GEOMETRY, LIGHTING & SIGN HELPERS
-- =========================================================================
local function mkPart(parent: Instance, name: string, sz: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, tr: number?, collide: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, sz, cf, col
	p.Material = mat or M.SmoothPlastic
	p.Transparency = tr or 0
	if shape then p.Shape = shape end
	p.Anchored = true
	local c = if collide == nil then true else collide
	p.CanCollide, p.CanQuery, p.CanTouch = c, c, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	stats.parts += 1
	return p
end

local function mkDeco(parent: Instance, name: string, sz: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, tr: number?, shape: Enum.PartType?): Part
	return mkPart(parent, name, sz, cf, col, mat, tr, false, shape)
end

local function mkCyl(parent: Instance, name: string, r: number, h: number, cf: CFrame, col: Color3, mat: Enum.Material?, tr: number?): Part
	return mkPart(parent, name, V(h, r * 2, r * 2), cf * ANG(0, 0, rad(90)), col, mat, tr or 0, false, Enum.PartType.Cylinder)
end

-- NormalId.Front (-Z_local) faces worldDir; surface width=Size.X, height=Size.Y, thickness=Size.Z
local function faceCF(pos: Vector3, dir: Vector3): CFrame
	local d = V(dir.X, 0, dir.Z)
	if d.Magnitude < 0.001 then d = V(0, 0, -1) end
	return CFrame.lookAt(pos, pos + d.Unit)
end

local function addSign(part: BasePart, face: Enum.NormalId, title: string, sub: string?, bg: Color3, fg: Color3?, sc: Color3?, stroke: Color3?)
	local sg = Instance.new("SurfaceGui")
	sg.Name, sg.Face = "SignGui_" .. face.Name, face
	sg.SizingMode, sg.PixelsPerStud, sg.LightInfluence = Enum.SurfaceGuiSizingMode.PixelsPerStud, 36, 0.18
	sg.Parent = part
	local f = Instance.new("Frame")
	f.Size, f.BackgroundColor3, f.BorderSizePixel, f.Parent = UDim2.fromScale(1, 1), bg, 0, sg
	if stroke then
		local st = Instance.new("UIStroke")
		st.Color, st.Thickness, st.Parent = stroke, 4, f
	end
	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.Size = if sub then UDim2.new(0.94, 0, 0.54, 0) else UDim2.new(0.94, 0, 0.84, 0)
	t.Position, t.BackgroundTransparency, t.Font, t.TextScaled, t.TextWrapped = UDim2.new(0.03, 0, 0.07, 0), 1, Enum.Font.GothamBlack, true, true
	t.TextColor3, t.Text, t.AutoLocalize, t.Parent = fg or C3(255, 252, 236), title, false, f
	if sub then
		local s = Instance.new("TextLabel")
		s.Name, s.Size, s.Position, s.BackgroundTransparency = "Subtitle", UDim2.new(0.92, 0, 0.32, 0), UDim2.new(0.04, 0, 0.63, 0), 1
		s.Font, s.TextScaled, s.TextWrapped, s.TextColor3, s.Text, s.AutoLocalize, s.Parent = Enum.Font.GothamBold, true, true, sc or C3(255, 238, 166), sub, false, f
	end
end

local function addBulb(parent: Instance, name: string, pos: Vector3, cord: number, lCol: Color3, br: number, rng: number, shade: Color3?)
	local m = Instance.new("Model")
	m.Name = name
	if cord > 0.1 then mkCyl(m, "Kabel", 0.04, cord, CF(pos + V(0, cord * 0.5 + 0.25, 0)), COL_IRON, M.SmoothPlastic) end
	if shade then mkCyl(m, "Kap", 0.52, 0.22, CF(pos + V(0, 0.28, 0)), shade, M.Metal) end
	local b = mkDeco(m, "Bohlam", V(0.42, 0.42, 0.42), CF(pos), if lCol.B > 0.8 then COL_BULB_C else COL_BULB_W, M.Neon, 0.1, Enum.PartType.Ball)
	local pl = Instance.new("PointLight")
	pl.Name, pl.Color, pl.Brightness, pl.Range, pl.Shadows, pl.Parent = "WarmLight", lCol, math.clamp(br, 0.15, 0.42), math.clamp(rng, 8, 18), false, b
	stats.lights += 1
	m.Parent = parent
end

local function partMinMax(p: BasePart): (Vector3, Vector3)
	local cf, sz = p.CFrame, p.Size
	local hx, hy, hz = sz.X * 0.5, sz.Y * 0.5, sz.Z * 0.5
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * hx + math.abs(u.X) * hy + math.abs(l.X) * hz
	local ey = math.abs(r.Y) * hx + math.abs(u.Y) * hy + math.abs(l.Y) * hz
	local ez = math.abs(r.Z) * hx + math.abs(u.Z) * hy + math.abs(l.Z) * hz
	local pos = cf.Position
	return V(pos.X - ex, pos.Y - ey, pos.Z - ez), V(pos.X + ex, pos.Y + ey, pos.Z + ez)
end

local function modelBounds(inst: Instance): (Vector3, Vector3)
	local mnX, mnY, mnZ, mxX, mxY, mxZ = math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local a, b = partMinMax(d)
			if a.X < mnX then mnX = a.X end; if a.Y < mnY then mnY = a.Y end; if a.Z < mnZ then mnZ = a.Z end
			if b.X > mxX then mxX = b.X end; if b.Y > mxY then mxY = b.Y end; if b.Z > mxZ then mxZ = b.Z end
		end
	end
	if mnX == math.huge then return Vector3.zero, Vector3.zero end
	return V(mnX, mnY, mnZ), V(mxX, mxY, mxZ)
end

local function rotModelY(model: Instance, deg: number, tgtXZ: Vector2?, tgtMinY: number?)
	local a, b = modelBounds(model)
	if a == Vector3.zero and b == Vector3.zero then return end
	local c = (a + b) * 0.5
	if math.abs(deg) > 0.01 then
		local rot = CF(c) * ANG(0, rad(deg), 0) * CF(-c)
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then d.CFrame = rot * d.CFrame end
		end
	end
	local na, nb = modelBounds(model)
	local nc = (na + nb) * 0.5
	local dx = if tgtXZ then (tgtXZ.X - nc.X) else 0
	local dz = if tgtXZ then (tgtXZ.Y - nc.Z) else 0
	local dy = if tgtMinY then (tgtMinY - na.Y) else 0
	if math.abs(dx) > 0.001 or math.abs(dy) > 0.001 or math.abs(dz) > 0.001 then
		local sh = V(dx, dy, dz)
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then d.CFrame = d.CFrame + sh end
		end
	end
	if model:IsA("Model") and not model.PrimaryPart then
		local fa, fb = modelBounds(model)
		model.WorldPivot = CF((fa + fb) * 0.5)
	end
end

local function rayY(x: number, z: number, fromY: number, fallback: number, inc: Instance?): number
	local rp = RaycastParams.new()
	rp.FilterType, rp.FilterDescendantsInstances, rp.IgnoreWater = Enum.RaycastFilterType.Include, { inc or mapFolder }, true
	local hit = Workspace:Raycast(V(x, fromY, z), V(0, -(fromY + 2), 0), rp)
	return if hit and hit.Instance and hit.Instance.Transparency < 0.95 then hit.Position.Y else fallback
end

-- =========================================================================
-- POSED STATIC R15 CITIZEN BUILDER (FK Motor6D Solver, Anchored=true, 0 Scripts)
-- =========================================================================
local LIMBS: { [string]: boolean } = {
	Head = true, UpperTorso = true, LowerTorso = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
	RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
	RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
}

local function findTpl(key: string): Model?
	if customersFolder then
		local d = customersFolder:FindFirstChild(key)
		if d and d:IsA("Model") then return d end
		for _, k in ipairs({ "karyawan_qris", "bapak_tagihan", "ibu_token", "bocil_topup", "nenek_santai" }) do
			local f = customersFolder:FindFirstChild(k)
			if f and f:IsA("Model") then return f end
		end
		return customersFolder:FindFirstChildOfClass("Model")
	end
	if wargaAmbient then
		for _, ch in ipairs(wargaAmbient:GetChildren()) do
			if ch:IsA("Model") and ch:FindFirstChild("HumanoidRootPart") then return ch end
		end
	end
	return nil
end

local POSES: { [string]: { [string]: CFrame } } = {
	idle_friendly = {
		RightShoulder = ANG(rad(14), 0, rad(6)), RightElbow = ANG(rad(22), 0, 0),
		LeftShoulder = ANG(rad(8), 0, rad(-5)), LeftElbow = ANG(rad(14), 0, 0), Neck = ANG(rad(-4), rad(6), 0),
	},
	cook_wok = {
		Waist = ANG(rad(-10), rad(6), 0), Neck = ANG(rad(-16), 0, 0),
		RightShoulder = ANG(rad(58), rad(-10), rad(8)), RightElbow = ANG(rad(38), 0, 0),
		LeftShoulder = ANG(rad(42), rad(12), rad(-8)), LeftElbow = ANG(rad(48), 0, 0),
	},
	point_order = {
		Neck = ANG(rad(-8), rad(-6), 0), RightShoulder = ANG(rad(68), rad(-8), rad(6)), RightElbow = ANG(rad(16), 0, 0),
		LeftShoulder = ANG(rad(16), 0, rad(-6)), LeftElbow = ANG(rad(28), 0, 0),
	},
	work_desk = {
		Neck = ANG(rad(-12), 0, 0), RightShoulder = ANG(rad(42), rad(-14), 0), RightElbow = ANG(rad(48), 0, 0),
		LeftShoulder = ANG(rad(42), rad(14), 0), LeftElbow = ANG(rad(48), 0, 0),
	},
	sit_eat = {
		LeftHip = ANG(rad(84), rad(-6), 0), LeftKnee = ANG(rad(-84), 0, 0),
		RightHip = ANG(rad(84), rad(6), 0), RightKnee = ANG(rad(-84), 0, 0),
		Waist = ANG(rad(-8), 0, 0), Neck = ANG(rad(-14), 0, 0),
		RightShoulder = ANG(rad(52), rad(-16), 0), RightElbow = ANG(rad(56), 0, 0),
		LeftShoulder = ANG(rad(44), rad(16), 0), LeftElbow = ANG(rad(48), 0, 0),
	},
	sit_wait = {
		LeftHip = ANG(rad(84), rad(-4), 0), LeftKnee = ANG(rad(-84), 0, 0),
		RightHip = ANG(rad(84), rad(4), 0), RightKnee = ANG(rad(-84), 0, 0),
		RightShoulder = ANG(rad(26), rad(-12), 0), RightElbow = ANG(rad(38), 0, 0),
		LeftShoulder = ANG(rad(22), rad(12), 0), LeftElbow = ANG(rad(34), 0, 0), Neck = ANG(rad(-4), rad(8), 0),
	},
	sit_read = {
		LeftHip = ANG(rad(84), rad(-5), 0), LeftKnee = ANG(rad(-84), 0, 0),
		RightHip = ANG(rad(84), rad(5), 0), RightKnee = ANG(rad(-84), 0, 0), Neck = ANG(rad(-20), 0, 0),
		RightShoulder = ANG(rad(48), rad(-18), 0), RightElbow = ANG(rad(52), 0, 0),
		LeftShoulder = ANG(rad(48), rad(18), 0), LeftElbow = ANG(rad(52), 0, 0),
	},
	sit_lesehan = {
		LeftHip = ANG(rad(76), rad(-28), rad(-20)), LeftKnee = ANG(rad(-106), 0, 0),
		RightHip = ANG(rad(76), rad(28), rad(20)), RightKnee = ANG(rad(-106), 0, 0),
		Waist = ANG(rad(-6), 0, 0), Neck = ANG(rad(-16), 0, 0),
		RightShoulder = ANG(rad(46), rad(-16), 0), RightElbow = ANG(rad(50), 0, 0),
		LeftShoulder = ANG(rad(42), rad(16), 0), LeftElbow = ANG(rad(46), 0, 0),
	},
}

type ExtraNpc = {
	longSleeve: boolean?,
	apron: Color3?,
	headband: Color3?,
	hijab: Color3?,
	prop: string?,
	scale: number?,
}

local R15_TREE: { { joint: string, p0: string, p1: string, att: string } } = {
	{ joint = "Root",          p0 = "HumanoidRootPart", p1 = "LowerTorso",     att = "RootRigAttachment" },
	{ joint = "Waist",         p0 = "LowerTorso",       p1 = "UpperTorso",     att = "WaistRigAttachment" },
	{ joint = "Neck",          p0 = "UpperTorso",       p1 = "Head",           att = "NeckRigAttachment" },
	{ joint = "LeftShoulder",  p0 = "UpperTorso",       p1 = "LeftUpperArm",   att = "LeftShoulderRigAttachment" },
	{ joint = "LeftElbow",     p0 = "LeftUpperArm",     p1 = "LeftLowerArm",   att = "LeftElbowRigAttachment" },
	{ joint = "LeftWrist",     p0 = "LeftLowerArm",     p1 = "LeftHand",       att = "LeftWristRigAttachment" },
	{ joint = "RightShoulder", p0 = "UpperTorso",       p1 = "RightUpperArm",  att = "RightShoulderRigAttachment" },
	{ joint = "RightElbow",    p0 = "RightUpperArm",    p1 = "RightLowerArm",  att = "RightElbowRigAttachment" },
	{ joint = "RightWrist",    p0 = "RightLowerArm",    p1 = "RightHand",      att = "RightWristRigAttachment" },
	{ joint = "LeftHip",       p0 = "LowerTorso",       p1 = "LeftUpperLeg",   att = "LeftHipRigAttachment" },
	{ joint = "LeftKnee",      p0 = "LeftUpperLeg",     p1 = "LeftLowerLeg",   att = "LeftKneeRigAttachment" },
	{ joint = "LeftAnkle",     p0 = "LeftLowerLeg",     p1 = "LeftFoot",       att = "LeftAnkleRigAttachment" },
	{ joint = "RightHip",      p0 = "LowerTorso",       p1 = "RightUpperLeg",  att = "RightHipRigAttachment" },
	{ joint = "RightKnee",     p0 = "RightUpperLeg",    p1 = "RightLowerLeg",  att = "RightKneeRigAttachment" },
	{ joint = "RightAnkle",    p0 = "RightLowerLeg",    p1 = "RightFoot",      att = "RightAnkleRigAttachment" },
}

local function addNpc(parent: Instance, name: string, tplKey: string, pos: Vector3, look: Vector3, pose: string, skin: Color3, shirt: Color3, pants: Color3, ex: ExtraNpc?): Model?
	local tpl = findTpl(tplKey)
	if not tpl then return nil end
	local rig = tpl:Clone()
	rig.Name, rig.ModelStreamingMode = name, Enum.ModelStreamingMode.Atomic

	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("BillboardGui") or d:IsA("Animator") then
			d:Destroy()
		end
	end
	for _, k in ipairs({ "CitizenProps", "SportGear", "RoleProps" }) do
		local f = rig:FindFirstChild(k)
		if f then f:Destroy() end
	end

	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then rig:Destroy(); return nil end
	rig.PrimaryPart = hrp

	-- 1) Scale rig to exact 5.5 * scale in rest space BEFORE snapshots/posing
	local limbMinY, limbMaxY = math.huge, -math.huge
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") and LIMBS[d.Name] then
			local a, b = partMinMax(d)
			if a.Y < limbMinY then limbMinY = a.Y end
			if b.Y > limbMaxY then limbMaxY = b.Y end
		end
	end
	local targetH = 5.5 * (if ex and ex.scale then ex.scale else 1.0)
	if limbMinY < math.huge and (limbMaxY - limbMinY) > 0.5 then
		local curH = limbMaxY - limbMinY
		if math.abs(curH - targetH) > 0.08 then
			rig:ScaleTo(targetH / curH)
		end
	elseif ex and ex.scale and math.abs(ex.scale - 1) > 0.02 then
		rig:ScaleTo(ex.scale)
	end

	-- 2) Crisp solid-color Indonesian outfits (avoids dark plaid template tint artifacts)
	local stripHeadgear = ex ~= nil and (ex.hijab ~= nil or ex.headband ~= nil)
	for _, ch in ipairs(rig:GetChildren()) do
		if ch:IsA("Shirt") or ch:IsA("Pants") or ch:IsA("ShirtGraphic") or ch:IsA("BodyColors") then
			ch:Destroy()
		elseif stripHeadgear and (ch:IsA("Accessory") or (ch:IsA("BasePart") and (ch.Name == "Hijab" or ch.Name == "Peci" or ch.Name == "Cap"))) then
			ch:Destroy()
		end
	end
	local lArm = if ex and ex.longSleeve then shirt else skin
	local shoe = C3(54, 48, 44)
	local cmap: { [string]: Color3 } = {
		Head = skin, UpperTorso = shirt, LeftUpperArm = shirt, RightUpperArm = shirt,
		LeftLowerArm = lArm, RightLowerArm = lArm, LeftHand = skin, RightHand = skin,
		LowerTorso = pants, LeftUpperLeg = pants, RightUpperLeg = pants,
		LeftLowerLeg = pants, RightLowerLeg = pants, LeftFoot = shoe, RightFoot = shoe,
	}
	for ln, col in pairs(cmap) do
		local p = rig:FindFirstChild(ln)
		if p and p:IsA("BasePart") then p.Color = col end
	end

	-- 3) Snapshot origCF[part], limb attachment lookup, and Accessory.Handle / extra part offsets
	local origCF: { [BasePart]: CFrame } = {}
	local limbParts: { [string]: BasePart } = { HumanoidRootPart = hrp }
	local limbAttOwner: { [string]: BasePart } = {}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			origCF[d] = d.CFrame
			if LIMBS[d.Name] then
				limbParts[d.Name] = d
				for _, ch in ipairs(d:GetChildren()) do
					if ch:IsA("Attachment") then limbAttOwner[ch.Name] = d end
				end
			end
		end
	end

	local headPart = limbParts.Head
	local upperTorsoPart = limbParts.UpperTorso
	local extraFollow: { { part: BasePart, host: BasePart, rel: CFrame } } = {}
	for part, pCf in pairs(origCF) do
		if part ~= hrp and not LIMBS[part.Name] then
			local host: BasePart? = nil
			-- Match via Weld/WeldConstraint first
			for _, d in ipairs(rig:GetDescendants()) do
				if (d:IsA("Weld") or d:IsA("WeldConstraint")) and d.Part0 and d.Part1 then
					if d.Part0 == part and LIMBS[d.Part1.Name] then host = d.Part1; break
					elseif d.Part1 == part and LIMBS[d.Part0.Name] then host = d.Part0; break end
				end
			end
			-- Match via shared Attachment name (HatAttachment, HairAttachment, etc.)
			if not host then
				for _, ch in ipairs(part:GetChildren()) do
					if ch:IsA("Attachment") and limbAttOwner[ch.Name] then
						host = limbAttOwner[ch.Name]
						break
					end
				end
			end
			-- Fallback: Head for Accessory above torso, else nearest limb in rest space
			if not host then
				if part.Parent and part.Parent:IsA("Accessory") and headPart then
					host = headPart
				else
					local bestDist = math.huge
					for _, lp in pairs(limbParts) do
						if lp ~= hrp then
							local dist = (origCF[lp].Position - pCf.Position).Magnitude
							if dist < bestDist then bestDist = dist; host = lp end
						end
					end
					host = host or upperTorsoPart or hrp
				end
			end
			if host and origCF[host] then
				table.insert(extraFollow, { part = part, host = host, rel = origCF[host]:ToObjectSpace(pCf) })
			end
		end
	end

	-- 4) Move the entire rig model rigidly to target position & facing first
	local sRoot = V(pos.X, pos.Y + 3, pos.Z)
	local sLook = V(look.X, pos.Y + 3, look.Z)
	if (sLook - sRoot).Magnitude < 0.05 then sLook = sRoot + V(0, 0, -5) end
	local targetRootCF = CFrame.lookAt(sRoot, sLook)
	rig:PivotTo(targetRootCF)
	if (hrp.CFrame.Position - targetRootCF.Position).Magnitude > 0.02 then
		local deltaCF = targetRootCF * origCF[hrp]:Inverse()
		for part, pCf in pairs(origCF) do
			part.CFrame = deltaCF * pCf
		end
	end
	hrp.CFrame = targetRootCF

	-- 5) Deterministic R15 FK tree solver using *RigAttachment pairs (works with 0 Motor6Ds in Edit mode!)
	local pMap = POSES[pose] or POSES.idle_friendly
	for _, edge in ipairs(R15_TREE) do
		local p0 = limbParts[edge.p0]
		local p1 = limbParts[edge.p1]
		if p0 and p1 then
			local poseRot = pMap[edge.joint] or CFrame.identity
			local a0 = p0:FindFirstChild(edge.att)
			local a1 = p1:FindFirstChild(edge.att)
			if a0 and a0:IsA("Attachment") and a1 and a1:IsA("Attachment") then
				p1.CFrame = p0.CFrame * a0.CFrame * poseRot * a1.CFrame:Inverse()
			else
				local m6 = p1:FindFirstChild(edge.joint) or p0:FindFirstChild(edge.joint)
				if m6 and m6:IsA("Motor6D") and m6.Part0 == p0 and m6.Part1 == p1 then
					p1.CFrame = p0.CFrame * m6.C0 * poseRot * m6.C1:Inverse()
				elseif origCF[p0] and origCF[p1] then
					local restRel = origCF[p0]:ToObjectSpace(origCF[p1])
					local hingeOff = CF(0, p1.Size.Y * 0.42, 0)
					p1.CFrame = p0.CFrame * (restRel * hingeOff) * poseRot * hingeOff:Inverse()
				end
			end
		end
	end

	-- 6) Restore Accessory.Handle & non-limb parts relative to posed Head/UpperTorso/limbs
	for _, ef in ipairs(extraFollow) do
		ef.part.CFrame = ef.host.CFrame * ef.rel
	end

	-- 7) Ground accurately (seated -> LowerTorso bottom on seatTopY; standing -> lowest limb on floorY)
	local refY = math.huge
	if string.sub(pose, 1, 4) == "sit_" then
		local lt = limbParts.LowerTorso
		if lt then refY = partMinMax(lt).Y - 0.14 end
	end
	if refY == math.huge then
		for ln, lp in pairs(limbParts) do
			if ln ~= "HumanoidRootPart" then
				local by = partMinMax(lp).Y
				if by < refY then refY = by end
			end
		end
	end
	if refY ~= math.huge then
		local sh = V(0, pos.Y - refY, 0)
		for _, d in ipairs(rig:GetDescendants()) do
			if d:IsA("BasePart") then d.CFrame = d.CFrame + sh end
		end
	end
	rig.WorldPivot = hrp.CFrame

	-- 8) Attach role accessories/hand props directly on posed & grounded limbs
	if ex then
		local pf = Instance.new("Folder"); pf.Name = "RoleProps"; pf.Parent = rig
		local ut, hd, rh, lh = limbParts.UpperTorso, limbParts.Head, limbParts.RightHand, limbParts.LeftHand
		if ex.apron and ut then
			mkDeco(pf, "Celemek", V(ut.Size.X * 0.92, 1.75, 0.10), ut.CFrame * CF(0, -0.45, -(ut.Size.Z * 0.5 + 0.05)), ex.apron, M.Fabric)
		end
		if ex.headband and hd then
			mkDeco(pf, "IkatKepala", V(hd.Size.X * 1.08, 0.24, hd.Size.Z * 1.08), hd.CFrame * CF(0, hd.Size.Y * 0.26, 0), ex.headband, M.Fabric)
		end
		if ex.hijab and hd then
			mkDeco(pf, "KerudungAtas", V(hd.Size.X * 1.16, hd.Size.Y * 0.82, hd.Size.Z * 1.18), hd.CFrame * CF(0, 0.14, 0.08), ex.hijab, M.Fabric)
			if ut then mkDeco(pf, "KerudungBahu", V(ut.Size.X * 0.88, 0.72, ut.Size.Z * 1.06), ut.CFrame * CF(0, 0.42, 0), ex.hijab, M.Fabric) end
		end
		if ex.prop == "spatula" and rh then
			mkDeco(pf, "GagangSodet", V(0.10, 0.10, 1.35), rh.CFrame * CF(0, -0.05, -0.68), COL_WOOD, M.Wood)
			mkDeco(pf, "UjungSodet", V(0.42, 0.06, 0.52), rh.CFrame * CF(0, -0.05, -1.42), C3(186, 192, 198), M.Metal)
		elseif ex.prop == "book" and rh then
			mkDeco(pf, "SampulBuku", V(1.05, 0.14, 0.78), rh.CFrame * CF(-0.35, 0.12, -0.35) * ANG(rad(-25), 0, 0), COL_BLUE, M.SmoothPlastic)
			mkDeco(pf, "HalamanBuku", V(0.96, 0.16, 0.70), rh.CFrame * CF(-0.35, 0.15, -0.35) * ANG(rad(-25), 0, 0), C3(252, 248, 236), M.SmoothPlastic)
		elseif ex.prop == "cup" and rh then
			mkCyl(pf, "GelasKopi", 0.18, 0.40, rh.CFrame * CF(0, 0.05, -0.22), C3(246, 242, 232), M.SmoothPlastic)
		elseif ex.prop == "clipboard" and lh then
			mkDeco(pf, "PapanCatat", V(0.76, 0.96, 0.08), lh.CFrame * CF(0.1, 0.08, -0.32) * ANG(rad(-28), 0, 0), COL_TEAK, M.Wood)
			mkDeco(pf, "KertasCatat", V(0.64, 0.80, 0.04), lh.CFrame * CF(0.1, 0.10, -0.36) * ANG(rad(-28), 0, 0), C3(252, 250, 244), M.SmoothPlastic)
		elseif ex.prop == "bag" and lh then
			mkDeco(pf, "TasBelanja", V(0.45, 0.95, 0.82), lh.CFrame * CF(-0.14, -0.58, 0), C3(224, 96, 62), M.Fabric)
		elseif ex.prop == "scissors" and rh then
			mkDeco(pf, "GuntingCukur", V(0.12, 0.06, 0.72), rh.CFrame * CF(0, 0, -0.38), C3(212, 218, 224), M.Metal)
		end
	end

	-- 9) Anchor all BaseParts & remove joints/welds so posed R15 limbs stay locked forever
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		elseif d:IsA("Motor6D") or d:IsA("Weld") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	local hum = rig:FindFirstChildOfClass("Humanoid") or Instance.new("Humanoid")
	hum.Parent, hum.EvaluateStateMachine = rig, false
	hum.DisplayDistanceType, hum.HealthDisplayType, hum.BreakJointsOnDeath = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff, false
	rig.Parent = parent
	stats.npcs += 1
	if stats.npcs % 12 == 0 then task.wait() end
	return rig
end

-- =========================================================================
-- REUSABLE INDONESIAN FURNITURE & FOOD PROP BUILDERS
-- =========================================================================
local function mkStool(parent: Instance, pos: Vector3, col: Color3)
	local m = Instance.new("Model"); m.Name = "KursiPlastik"
	local cf = CF(pos)
	mkDeco(m, "Dudukan", V(1.25, 0.16, 1.25), cf * CF(0, 1.38, 0), col, M.SmoothPlastic)
	for _, ox in ipairs({ -0.46, 0.46 }) do
		for _, oz in ipairs({ -0.46, 0.46 }) do mkDeco(m, "Kaki", V(0.16, 1.34, 0.16), cf * CF(ox, 0.67, oz), col, M.SmoothPlastic) end
	end
	m.Parent = parent
end

local function mkTable(parent: Instance, name: string, pos: Vector3, w: number, h: number, d: number, topCol: Color3?, col: boolean?)
	local m = Instance.new("Model"); m.Name = name
	local cf = CF(pos)
	mkPart(m, "Top", V(w, 0.18, d), cf * CF(0, h - 0.09, 0), topCol or COL_WOOD, M.WoodPlanks, 0, col)
	local lx, lz = w * 0.5 - 0.25, d * 0.5 - 0.25
	for _, sx in ipairs({ -lx, lx }) do
		for _, sz in ipairs({ -lz, lz }) do mkDeco(m, "Kaki", V(0.22, h - 0.18, 0.22), cf * CF(sx, (h - 0.18) * 0.5, sz), COL_TEAK, M.Wood) end
	end
	m.Parent = parent
end

local function mkMeal(parent: Instance, pos: Vector3, bottle: boolean)
	local cf = CF(pos)
	mkCyl(parent, "Piring", 0.50, 0.08, cf * CF(0, 0.04, 0), C3(246, 246, 242), M.SmoothPlastic)
	mkDeco(parent, "Nasi", V(0.46, 0.24, 0.46), cf * CF(-0.14, 0.16, 0), C3(252, 250, 244), M.SmoothPlastic, 0, Enum.PartType.Ball)
	mkDeco(parent, "Lauk", V(0.56, 0.18, 0.30), cf * CF(0.18, 0.15, 0.04) * ANG(0, rad(20), 0), C3(186, 108, 34), M.SmoothPlastic)
	mkDeco(parent, "Sambal", V(0.20, 0.08, 0.20), cf * CF(0.14, 0.11, -0.22), C3(204, 38, 28), M.SmoothPlastic, 0, Enum.PartType.Ball)
	mkCyl(parent, "EsTeh", 0.17, 0.48, cf * CF(0.70, 0.24, -0.18), C3(178, 98, 32), M.Glass, 0.25)
	if bottle then
		mkCyl(parent, "Kecap", 0.14, 0.72, cf * CF(-0.85, 0.36, -0.35), C3(48, 28, 18), M.Glass, 0.15)
		mkCyl(parent, "TutupKecap", 0.09, 0.14, cf * CF(-0.85, 0.78, -0.35), C3(224, 48, 38), M.SmoothPlastic)
	end
end

local function mkKerupuk(parent: Instance, pos: Vector3, col: Color3?)
	local cf = CF(pos)
	mkDeco(parent, "KalengKerupuk", V(0.95, 1.35, 0.95), cf * CF(0, 0.675, 0), col or COL_BLUE, M.Metal)
	mkDeco(parent, "KacaKerupuk", V(0.72, 0.72, 0.08), cf * CF(0, 0.72, -0.46), C3(246, 232, 186), M.Glass, 0.25)
	mkCyl(parent, "TutupKerupuk", 0.36, 0.16, cf * CF(0, 1.42, 0), C3(218, 224, 228), M.Metal)
end

local function mkThermos(parent: Instance, pos: Vector3, col: Color3?)
	local cf = CF(pos)
	mkCyl(parent, "Termos", 0.28, 1.15, cf * CF(0, 0.575, 0), col or COL_RED, M.SmoothPlastic)
	mkCyl(parent, "TutupTermos", 0.24, 0.20, cf * CF(0, 1.24, 0), C3(248, 246, 238), M.SmoothPlastic)
	mkCyl(parent, "Cangkir1", 0.16, 0.36, cf * CF(0.55, 0.18, 0.15), C3(246, 242, 232), M.SmoothPlastic)
	mkCyl(parent, "Cangkir2", 0.16, 0.36, cf * CF(0.52, 0.18, -0.35), C3(72, 154, 118), M.SmoothPlastic)
end

local function mkLPG(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "GasMelon", 0.46, 1.05, cf * CF(0, 0.58, 0), COL_LPG, M.Metal)
	mkCyl(parent, "KerahGas", 0.30, 0.26, cf * CF(0, 1.20, 0), COL_LPG, M.Metal)
	mkCyl(parent, "KatupGas", 0.10, 0.22, cf * CF(0, 1.32, 0), COL_GOLD, M.Metal)
end

local function mkGalon(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "Galon19L", 0.48, 1.38, cf * CF(0, 0.69, 0), COL_GALON, M.Glass, 0.24)
	mkCyl(parent, "TutupGalon", 0.20, 0.28, cf * CF(0, 1.50, 0), C3(242, 248, 252), M.SmoothPlastic)
end

local function mkPot(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "Pot", 0.62, 1.15, cf * CF(0, 0.575, 0), COL_TERRA, M.Concrete)
	local lf = mkDeco(parent, "DaunPot", V(1.85, 1.75, 1.85), cf * CF(0, 1.85, 0), C3(58, 138, 62), M.Grass)
	Instance.new("SpecialMesh", lf).MeshType = Enum.MeshType.Sphere
end

local function mkBasket(parent: Instance, pos: Vector3, col: Color3, r: number)
	local cf = CF(pos)
	mkCyl(parent, "Bakul", 0.95, 0.72, cf * CF(0, 0.36, 0), COL_BAMBOO, M.WoodPlanks)
	for i, off in ipairs({ V(-0.34, 0.80, -0.22), V(0.32, 0.80, -0.20), V(-0.28, 0.80, 0.30), V(0.30, 0.80, 0.28), V(0, 1.04, 0.02) }) do
		mkDeco(parent, "Buah_" .. i, V(r, r * 0.88, r), cf * CF(off), col, M.SmoothPlastic, 0, Enum.PartType.Ball)
	end
end

local function mkSack(parent: Instance, pos: Vector3, yaw: number, strip: Color3?)
	local cf = CF(pos) * ANG(0, rad(yaw), 0)
	mkDeco(parent, "Karung", V(1.85, 1.15, 1.35), cf * CF(0, 0.575, 0), C3(224, 210, 178), M.Fabric)
	mkDeco(parent, "StripKarung", V(1.88, 0.24, 1.38), cf * CF(0, 0.62, 0), strip or COL_RED, M.Fabric)
end

local function mkScale(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "TaliTimbangan", 0.04, 1.6, cf * CF(0, 0.8, 0), COL_IRON, M.Metal)
	mkCyl(parent, "DialTimbangan", 0.38, 0.16, cf * ANG(rad(90), 0, 0), C3(246, 244, 232), M.Metal)
	mkCyl(parent, "BakiTimbangan", 0.55, 0.10, cf * CF(0, -1.05, 0), C3(196, 200, 206), M.Metal)
end

local function mkChess(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkDeco(parent, "PapanCatur", V(1.55, 0.08, 1.55), cf * CF(0, 0.04, 0), C3(240, 232, 212), M.Wood)
	for ix = -1, 1 do
		for iz = -1, 1 do
			if (ix + iz) % 2 == 0 then mkDeco(parent, "Petak", V(0.42, 0.02, 0.42), cf * CF(ix * 0.44, 0.09, iz * 0.44), C3(48, 42, 38), M.SmoothPlastic) end
		end
	end
	for _, px in ipairs({ -0.45, 0, 0.45 }) do
		mkCyl(parent, "BidakP", 0.08, 0.24, cf * CF(px, 0.21, -0.44), C3(248, 244, 234), M.SmoothPlastic)
		mkCyl(parent, "BidakH", 0.08, 0.24, cf * CF(px, 0.21, 0.44), C3(36, 38, 42), M.SmoothPlastic)
	end
end

local function mkKentongan(parent: Instance, pos: Vector3)
	local cf = CF(pos)
	mkCyl(parent, "TaliKentongan", 0.04, 0.9, cf * CF(0, 1.35, 0), C3(92, 66, 38), M.Fabric)
	mkCyl(parent, "BambuKentongan", 0.30, 1.85, cf, COL_BAMBOO, M.Wood)
	mkDeco(parent, "Celah", V(0.14, 1.25, 0.14), cf * CF(0, 0, -0.26), C3(48, 34, 20), M.Wood)
	mkCyl(parent, "Pemukul", 0.09, 0.95, cf * CF(0.46, -0.15, 0) * ANG(0, 0, rad(22)), COL_TEAK, M.Wood)
end

local function mkBookshelf(parent: Instance, cf: CFrame, w: number, h: number)
	local m = Instance.new("Model"); m.Name = "RakBuku"
	mkPart(m, "Back", V(w, h, 0.18), cf * CF(0, h * 0.5, 0.55), COL_TEAK, M.WoodPlanks, 0, true)
	mkPart(m, "SideL", V(0.22, h, 1.25), cf * CF(-w * 0.5 + 0.11, h * 0.5, 0), COL_TEAK, M.WoodPlanks, 0, true)
	mkPart(m, "SideR", V(0.22, h, 1.25), cf * CF(w * 0.5 - 0.11, h * 0.5, 0), COL_TEAK, M.WoodPlanks, 0, true)
	local cols = { C3(214, 62, 54), C3(48, 128, 194), C3(238, 184, 42), C3(54, 158, 92), C3(168, 86, 178), C3(236, 124, 42) }
	for lv = 0, 3 do
		local sy = 0.25 + lv * ((h - 0.45) / 3)
		mkDeco(m, "Rak_" .. lv, V(w - 0.2, 0.16, 1.20), cf * CF(0, sy, 0), COL_WOOD, M.WoodPlanks)
		if lv < 3 then
			local n = math.max(4, math.floor((w - 0.6) / 0.52))
			for bi = 1, n do
				local bx = -w * 0.5 + 0.46 + (bi - 1) * ((w - 0.92) / math.max(1, n - 1))
				local bh = 0.78 + ((bi + lv) % 3) * 0.14
				mkDeco(m, "Buku", V(0.32, bh, 0.76), cf * CF(bx, sy + 0.08 + bh * 0.5, 0.05), cols[((bi + lv * 2) % #cols) + 1], M.SmoothPlastic)
			end
		end
	end
	m.Parent = parent
end

-- =========================================================================
-- 1. WARUNG TENDA PENYETAN & PECEL LELE CAK BUDI (66, -86)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_WarungPenyetan"; zf.Parent = root
	local cx, cz, py = 66.0, -86.0, 0.22

	-- Concrete pad + walkway to JalanRaya_Selatan sidewalk (100% clear of MotorWargaKampung_4 at 54, -76!)
	mkPart(zf, "AlasWarungPenyetan", V(24.0, 0.30, 16.5), CF(66.5, py - 0.15, -85.75), COL_CONC, M.Concrete, 0, true)
	mkDeco(zf, "ListAlas", V(24.4, 0.16, 16.9), CF(66.5, py - 0.18, -85.75), C3(168, 156, 138), M.Cobblestone)
	mkPart(zf, "JalurMasukWarung", V(9.6, 0.28, 12.0), CF(66.0, py - 0.14, -71.8), C3(186, 174, 152), M.Cobblestone, 0, true)

	local warung = landmarks and landmarks:FindFirstChild("WarungTendaPenyetan")
	if warung and warung:IsA("Model") then
		for _, d in ipairs(warung:GetDescendants()) do
			if d:IsA("Decal") or d:IsA("Texture") then
				d:Destroy() -- removes old blocking banner decal cleanly!
			elseif d:IsA("BasePart") then
				d.Anchored = true
				if d.Color.R > 0.80 and d.Color.G > 0.80 and d.Color.B > 0.80 then
					d.Color, d.Material = C3(246, 234, 198), M.Fabric
				end
			end
		end
		local bMin, bMax = modelBounds(warung)
		local sp = bMax - bMin
		if not warung:GetAttribute("Audit03_Oriented") or sp.Z > sp.X then
			rotModelY(warung, if sp.Z > sp.X then 90 else 0, Vector2.new(cx, cz), py)
			warung:SetAttribute("Audit03_Oriented", true)
			table.insert(stats.oriented, "WarungTendaPenyetan(+90deg->+Z)")
		end
	end

	-- High Fascia Spanduk along open +Z North eave
	local spanduk = mkDeco(zf, "SpandukWarungCakBudi", V(19.6, 1.95, 0.18), faceCF(V(cx, 8.65, -80.05), V(0, 0, 1)), COL_RED, M.Fabric)
	addSign(spanduk, Enum.NormalId.Front, "WARUNG PENYETAN & PECEL LELE CAK BUDI", "LELE GORENG • AYAM PENYET • TAHU TEMPE • SAMBAL TERASI SEGAR", COL_RED, C3(255, 248, 196), C3(255, 232, 118), COL_YELLOW)
	addSign(spanduk, Enum.NormalId.Back, "SELAMAT MENIKMATI — CAK BUDI", "SAMBAL DADAKAN • LALAPAN SEGAR • BUKA TIAP HARI", COL_RED, C3(255, 248, 196), C3(255, 232, 118), COL_YELLOW)

	-- Colorful Food Menu Board on back canvas wall
	local menu = mkDeco(zf, "PapanMenuPenyetan", V(6.8, 3.4, 0.16), faceCF(V(62.2, 5.5, -90.55), V(0, 0, 1)), C3(252, 244, 206), M.SmoothPlastic)
	addSign(menu, Enum.NormalId.Front, "MENU CAK BUDI\nPECEL LELE 15K • AYAM PENYET 18K", "TAHU TEMPE 8K • NASI UDUK 5K • ES TEH 4K", C3(246, 202, 46), C3(142, 28, 22), C3(34, 48, 36), COL_RED)

	-- Glass Etalase Food Showcase displaying fried catfish, chicken, tofu, tempeh & fresh lalapan
	local eCf = CF(62.2, py, -82.2)
	mkPart(zf, "BaseEtalase", V(4.8, 2.7, 2.2), eCf * CF(0, 1.35, 0), COL_TEAK, M.WoodPlanks, 0, true)
	mkDeco(zf, "KacaEtalase", V(4.7, 2.2, 2.0), eCf * CF(0, 3.80, 0), C3(214, 240, 248), M.Glass, 0.62)
	mkDeco(zf, "AtapEtalase", V(4.9, 0.14, 2.2), eCf * CF(0, 4.92, 0), C3(204, 208, 214), M.Metal)
	mkDeco(zf, "RakEtalase", V(4.5, 0.10, 1.8), eCf * CF(0, 3.75, 0), C3(224, 232, 236), M.Glass, 0.35)
	mkDeco(zf, "NampanAyam", V(1.9, 0.12, 1.4), eCf * CF(-1.15, 2.78, 0), C3(214, 218, 222), M.Metal)
	mkDeco(zf, "NampanLele", V(1.9, 0.12, 1.4), eCf * CF(1.15, 2.78, 0), C3(214, 218, 222), M.Metal)
	for i = -1, 1 do
		mkDeco(zf, "Ayam_" .. i, V(0.48, 0.32, 0.62), eCf * CF(-1.15 + i * 0.55, 2.98, 0) * ANG(0, rad(i * 18), 0), C3(196, 118, 38), M.SmoothPlastic, 0, Enum.PartType.Ball)
		mkDeco(zf, "Lele_" .. i, V(0.28, 0.22, 1.05), eCf * CF(1.15 + i * 0.52, 2.94, 0) * ANG(0, rad(i * 8), 0), C3(132, 82, 34), M.SmoothPlastic)
	end
	mkDeco(zf, "NampanTahu", V(1.9, 0.10, 1.4), eCf * CF(-1.15, 3.85, 0), C3(220, 224, 228), M.Metal)
	mkDeco(zf, "Tahu", V(0.68, 0.34, 0.68), eCf * CF(-1.55, 4.06, 0.12), C3(246, 212, 74), M.SmoothPlastic)
	mkDeco(zf, "Tempe", V(0.76, 0.32, 0.68), eCf * CF(-0.72, 4.05, -0.08), C3(192, 136, 62), M.SmoothPlastic)
	mkDeco(zf, "NampanLalapan", V(1.9, 0.10, 1.4), eCf * CF(1.15, 3.85, 0), C3(220, 224, 228), M.Metal)
	mkDeco(zf, "Kol", V(0.64, 0.42, 0.64), eCf * CF(0.72, 4.08, 0.15), C3(198, 232, 152), M.Grass, 0, Enum.PartType.Ball)
	mkDeco(zf, "KemangiTimun", V(0.74, 0.32, 0.68), eCf * CF(1.48, 4.04, 0.08), C3(58, 166, 66), M.Grass)
	mkDeco(zf, "Tomat", V(0.32, 0.28, 0.32), eCf * CF(1.18, 4.04, -0.36), C3(224, 48, 38), M.SmoothPlastic, 0, Enum.PartType.Ball)
	local eLbl = mkDeco(zf, "LabelEtalase", V(3.8, 0.72, 0.10), faceCF(V(62.2, 2.0, -81.05), V(0, 0, 1)), COL_YELLOW, M.SmoothPlastic)
	addSign(eLbl, Enum.NormalId.Front, "LELE • AYAM • TAHU • TEMPE • LALAPAN", nil, COL_YELLOW, C3(134, 26, 20))

	-- Sizzling Wok + 2-Burner Gas Stove + Green 3kg LPG + Stone Cobek Sambal
	mkTable(zf, "MejaKompor", V(59.0, py, -85.2), 3.6, 2.6, 2.3, C3(178, 182, 188), true)
	mkDeco(zf, "KomporGas", V(2.6, 0.38, 1.5), CF(59.0, py + 2.79, -85.2), C3(64, 68, 74), M.Metal)
	mkCyl(zf, "Wajan", 0.92, 0.42, CF(58.5, py + 3.16, -85.2), COL_IRON, M.Metal)
	mkCyl(zf, "Minyak", 0.80, 0.10, CF(58.5, py + 3.36, -85.2), C3(242, 186, 44), M.Glass, 0.2)
	mkDeco(zf, "LeleWajan", V(0.24, 0.16, 0.96), CF(58.5, py + 3.44, -85.2) * ANG(0, rad(28), 0), C3(168, 102, 34), M.SmoothPlastic)
	mkLPG(zf, V(58.6, py, -85.2))
	mkTable(zf, "MejaCobek", V(61.9, py, -85.4), 2.1, 2.5, 2.0, COL_WOOD, true)
	mkCyl(zf, "CobekBatu", 0.68, 0.32, CF(61.9, py + 2.66, -85.4), COL_STONE, M.Slate)
	mkCyl(zf, "SambalTerasi", 0.50, 0.08, CF(61.9, py + 2.83, -85.4), C3(204, 42, 28), M.SmoothPlastic)
	mkCyl(zf, "Ulekan", 0.14, 0.72, CF(62.18, py + 2.94, -85.25) * ANG(rad(62), 0, rad(25)), COL_STONE, M.Slate)
	mkKerupuk(zf, V(63.4, py, -85.6), COL_BLUE)

	-- 3 Long Eating Tables + Colorful Plastic Stools + Lesehan Woven Mat (`Tikar`)
	local tCol = C3(238, 224, 192)
	mkTable(zf, "MejaMakan_1", V(67.2, py, -83.2), 4.6, 2.5, 2.3, tCol, true)
	mkMeal(zf, V(66.4, py + 2.5, -83.0), true); mkMeal(zf, V(68.2, py + 2.5, -83.4), false)
	mkStool(zf, V(66.2, py, -81.5), COL_RED); mkStool(zf, V(68.2, py, -81.5), COL_BLUE)
	mkStool(zf, V(66.2, py, -84.9), COL_GREEN); mkStool(zf, V(68.2, py, -84.9), COL_RED)

	mkTable(zf, "MejaMakan_2", V(72.6, py, -83.2), 4.2, 2.5, 2.3, tCol, true)
	mkMeal(zf, V(72.0, py + 2.5, -83.2), true); mkMeal(zf, V(73.6, py + 2.5, -83.2), false)
	mkStool(zf, V(71.8, py, -81.5), COL_BLUE); mkStool(zf, V(73.5, py, -81.5), COL_GREEN); mkStool(zf, V(72.6, py, -84.9), COL_RED)

	mkTable(zf, "MejaMakan_3", V(72.6, py, -78.8), 4.2, 2.5, 2.2, tCol, true)
	mkMeal(zf, V(72.6, py + 2.5, -78.8), true)
	mkStool(zf, V(71.6, py, -77.3), COL_GREEN); mkStool(zf, V(73.6, py, -77.3), COL_RED)

	mkDeco(zf, "TikarLesehan", V(8.2, 0.06, 3.8), CF(69.6, py + 0.03, -88.5), COL_PANDAN, M.Fabric)
	mkDeco(zf, "LisTikar", V(8.3, 0.04, 0.24), CF(69.6, py + 0.05, -86.65), COL_RED, M.Fabric)
	mkTable(zf, "MejaLesehan", V(69.6, py + 0.06, -88.0), 4.4, 1.15, 1.8, COL_WOOD, false)
	mkMeal(zf, V(68.8, py + 1.21, -88.0), true); mkMeal(zf, V(70.5, py + 1.21, -88.0), false)

	-- 3 Warm Hanging Yellow Bulbs (Brightness = 0.40 <= 0.45)
	for i, bx in ipairs({ 60.5, 66.0, 71.5 }) do addBulb(zf, "LampuWarung_" .. i, V(bx, 7.6, -84.2), 1.4, C3(255, 212, 132), 0.40, 16, COL_YELLOW) end

	-- Cak Budi grilling at wok + 4 warga ordering / eating / lesehan!
	addNpc(zf, "CakBudi_Penyetan", "bapak_tagihan", V(59.0, py, -87.4), V(59.0, py, -83.0), "cook_wok", SK_T, C3(246, 244, 236), C3(48, 52, 60), { apron = COL_RED, headband = COL_YELLOW, prop = "spatula" })
	addNpc(zf, "PembeliPenyetan_Pesan", "karyawan_qris", V(62.2, py, -79.4), V(62.2, py, -83.5), "point_order", SK_L, C3(54, 146, 204), C3(52, 58, 70))
	addNpc(zf, "PembeliPenyetan_Makan1", "ibu_token", V(66.2, py + 1.46, -81.5), V(66.2, py + 1.46, -84.0), "sit_eat", SK_W, C3(224, 118, 138), C3(54, 46, 56), { longSleeve = true, hijab = C3(242, 186, 198) })
	addNpc(zf, "PembeliPenyetan_Makan2", "warga_ronda", V(72.6, py + 1.46, -84.9), V(72.6, py + 1.46, -82.0), "sit_eat", SK_D, C3(64, 156, 98), C3(62, 54, 46))
	addNpc(zf, "PembeliPenyetan_Lesehan", "bocil_topup", V(69.6, py + 0.08, -89.4), V(69.6, py + 0.08, -86.0), "sit_lesehan", SK_W, C3(244, 168, 48), C3(48, 72, 116))
	stats.zones += 1
end

-- =========================================================================
-- 2. BANK KAMPUNG HARAPAN INTERIOR (34..70, 83..113, floor topY=0.65)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_BankKampung"; zf.Parent = root
	local bank = landmarks and landmarks:FindFirstChild("BankKampung_SentraTukarUang")
	if bank then
		for _, gn in ipairs({ "KacaBankKiri", "KacaBankKanan", "PintuKacaBank" }) do
			local g = bank:FindFirstChild(gn)
			if g and g:IsA("BasePart") then g.Transparency = 0.56 end
		end
	end

	local fy = 0.65
	mkDeco(zf, "KarpetBank", V(7.4, 0.05, 4.4), CF(52.0, fy + 0.025, 86.2), COL_EMERALD, M.Fabric)
	mkDeco(zf, "LisKarpet", V(7.6, 0.04, 4.6), CF(52.0, fy + 0.02, 86.2), COL_GOLD, M.Fabric)

	for i, ts in ipairs({
		{ x = 41.5, t = "TELLER 1", s = "SETOR & TARIK TUNAI" },
		{ x = 52.0, t = "TELLER 2", s = "TUKAR UANG RECEH" },
		{ x = 62.5, t = "CUSTOMER SERVICE", s = "BUKA REKENING WARGA" },
	}) do
		local d = CF(ts.x, fy, 102.5)
		mkPart(zf, "MejaTeller_" .. i, V(7.6, 3.1, 2.6), d * CF(0, 1.55, 0), COL_EMERALD, M.WoodPlanks, 0, true)
		mkPart(zf, "TopTeller_" .. i, V(8.0, 0.24, 3.0), d * CF(0, 3.22, 0), COL_CREAM, M.Marble, 0, true)
		mkDeco(zf, "KacaTeller_" .. i, V(6.8, 2.2, 0.10), d * CF(0, 4.44, -1.15), C3(204, 236, 246), M.Glass, 0.52)
		mkDeco(zf, "Monitor_" .. i, V(1.5, 1.15, 0.16), d * CF(-1.4, 4.05, 0.35), C3(38, 44, 52), M.SmoothPlastic)
		mkDeco(zf, "Layar_" .. i, V(1.32, 0.94, 0.06), d * CF(-1.4, 4.05, 0.25), C3(118, 214, 172), M.SmoothPlastic)
		mkDeco(zf, "HitungUang_" .. i, V(1.0, 0.72, 0.85), d * CF(1.8, 3.70, 0.1), C3(228, 230, 234), M.Metal)
		local plq = mkDeco(zf, "PlakatTeller_" .. i, V(4.8, 1.05, 0.14), faceCF(V(ts.x, fy + 6.15, 101.4), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
		addSign(plq, Enum.NormalId.Front, ts.t, ts.s, COL_EMERALD, C3(255, 250, 224), COL_GOLD, COL_GOLD)
	end

	for i, sx in ipairs({ 44.5, 49.5, 54.5, 59.5 }) do
		mkCyl(zf, "TiangAntre_" .. i, 0.10, 2.8, CF(sx, fy + 1.45, 96.0), COL_GOLD, M.Metal)
		mkCyl(zf, "AlasAntre_" .. i, 0.42, 0.14, CF(sx, fy + 0.07, 96.0), COL_GOLD, M.Metal)
	end
	mkDeco(zf, "TaliAntreL", V(5.0, 0.12, 0.12), CF(47.0, fy + 2.45, 96.0), COL_EMERALD, M.Fabric)
	mkDeco(zf, "TaliAntreR", V(5.0, 0.12, 0.12), CF(57.0, fy + 2.45, 96.0), COL_EMERALD, M.Fabric)

	-- West Waiting Sofa + Coffee Table (visible through KacaBankKiri)
	local sCf = CF(41.2, fy, 92.2)
	mkPart(zf, "SofaBank", V(6.2, 1.35, 2.4), sCf * CF(0, 0.675, 0), COL_EMERALD, M.Fabric, 0, true)
	mkDeco(zf, "SofaBack", V(6.2, 1.85, 0.65), sCf * CF(0, 1.95, 0.92), C3(28, 134, 84), M.Fabric)
	mkDeco(zf, "SofaArmL", V(0.55, 1.85, 2.4), sCf * CF(-2.85, 1.15, 0), COL_TEAK, M.Wood)
	mkDeco(zf, "SofaArmR", V(0.55, 1.85, 2.4), sCf * CF(2.85, 1.15, 0), COL_TEAK, M.Wood)
	mkTable(zf, "MejaTungguBank", V(41.2, fy, 88.8), 3.6, 1.5, 1.8, COL_WOOD, false)
	mkDeco(zf, "BrosurBank", V(0.85, 0.08, 0.62), CF(40.6, fy + 1.54, 88.8) * ANG(0, rad(15), 0), COL_GOLD, M.SmoothPlastic)
	mkPot(zf, V(36.8, fy, 85.8)); mkPot(zf, V(67.2, fy, 85.8))

	-- East Customer Writing Desk & Queue Kiosk (visible through KacaBankKanan)
	mkTable(zf, "MejaSlipBank", V(62.8, fy, 89.2), 4.8, 3.0, 2.0, COL_CREAM, true)
	mkDeco(zf, "SlipSetor", V(1.1, 0.14, 0.8), CF(62.0, fy + 3.07, 89.2), C3(252, 250, 240), M.SmoothPlastic)
	mkPart(zf, "MesinAntrean", V(1.8, 4.6, 1.4), CF(58.4, fy + 2.3, 86.4), COL_EMERALD, M.Metal, 0, true)
	local qS = mkDeco(zf, "LayarAntrean", V(1.3, 1.1, 0.10), faceCF(V(58.4, fy + 3.5, 85.66), V(0, 0, -1)), C3(238, 248, 242), M.SmoothPlastic)
	addSign(qS, Enum.NormalId.Front, "NOMOR ANTREAN", "TEKAN TOMBOL", COL_EMERALD, C3(255, 252, 232), COL_GOLD)

	local bBan = mkDeco(zf, "SpandukDindingBank", V(20.0, 3.8, 0.18), faceCF(V(52.0, fy + 9.2, 111.75), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
	addSign(bBan, Enum.NormalId.Front, "BANK KAMPUNG HARAPAN", "AMAN • TERPERCAYA • MELAYANI KAS & TABUNGAN WARGA", COL_EMERALD, C3(255, 250, 224), COL_GOLD, COL_GOLD)
	local rBrd = mkDeco(zf, "PapanInfoBank", V(7.4, 3.2, 0.16), faceCF(V(35.3, fy + 6.4, 96.5), V(1, 0, 0)), COL_CREAM, M.SmoothPlastic)
	addSign(rBrd, Enum.NormalId.Front, "LAYANAN KAS DESA", "TUKAR RECEH • TABUNGAN PELAJAR • SETOR TUNAI", COL_EMERALD, C3(255, 252, 236), COL_GOLD, COL_GOLD)

	for i, bp in ipairs({ V(42.5, 13.4, 90.0), V(61.5, 13.4, 90.0), V(44.0, 13.4, 102.5), V(60.0, 13.4, 102.5) }) do
		addBulb(zf, "LampuBank_" .. i, bp, 1.6, C3(255, 244, 214), 0.42, 18, COL_GOLD)
	end

	addNpc(zf, "TellerBank_1", "ibu_token", V(41.5, fy, 105.0), V(41.5, fy, 95.0), "work_desk", SK_L, COL_EMERALD, C3(36, 42, 48), { longSleeve = true, hijab = C3(246, 238, 214) })
	addNpc(zf, "TellerBank_2", "karyawan_qris", V(52.0, fy, 105.0), V(52.0, fy, 95.0), "work_desk", SK_W, COL_EMERALD, C3(36, 42, 48), { longSleeve = true })
	addNpc(zf, "NasabahBank_Antre", "bapak_tagihan", V(41.5, fy, 99.6), V(41.5, fy, 104.0), "idle_friendly", SK_T, C3(196, 134, 72), C3(52, 56, 66))
	addNpc(zf, "NasabahBank_Duduk", "nenek_santai", V(41.2, fy + 1.38, 91.9), V(41.2, fy + 1.38, 86.0), "sit_wait", SK_L, C3(148, 118, 186), C3(62, 54, 68), { longSleeve = true, hijab = C3(224, 206, 242), prop = "bag" })
	stats.zones += 1
end

-- =========================================================================
-- 3. PASAR RAKYAT KAMPUNG HARAPAN (KiosPasarUtama_1, LP_1..3 & 4 Lapaks)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_PasarRakyat"; zf.Parent = root
	local py = 0.30

	-- KiosPasarUtama_1 (132, 114): Sembako, rice sacks, oil, egg trays, hanging scale, vendor
	mkSack(zf, V(126.2, py, 104.5), 12, COL_RED); mkSack(zf, V(128.4, py, 104.5), -8, COL_GREEN)
	mkSack(zf, V(127.3, py + 1.15, 104.5), 4, COL_GOLD); mkSack(zf, V(136.8, py, 104.5), -14, COL_BLUE)
	mkTable(zf, "MejaSembako", V(132.0, py, 106.0), 6.4, 2.7, 2.6, COL_WOOD, true)
	for i = 0, 2 do mkDeco(zf, "Minyak_" .. i, V(0.65, 1.05, 0.55), CF(129.8 + i * 0.85, py + 3.22, 105.6), C3(246, 212, 48), M.SmoothPlastic) end
	for i = 0, 1 do mkDeco(zf, "Telur_" .. i, V(1.1, 0.32, 1.1), CF(133.4 + i * 1.25, py + 2.86, 105.8), C3(204, 152, 98), M.SmoothPlastic) end
	mkScale(zf, V(132.0, py + 6.4, 105.4))
	local sU = mkDeco(zf, "PapanKiosSembako", V(10.5, 1.5, 0.18), faceCF(V(132.0, py + 8.6, 103.0), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
	addSign(sU, Enum.NormalId.Front, "KIOS SEMBAKO & BERAS PAK HAJI", "BERAS PULEN • MINYAK • TELUR • GULA", COL_EMERALD, C3(255, 250, 224), COL_GOLD)
	addBulb(zf, "LampuKiosUtama", V(132.0, py + 7.2, 106.5), 1.2, C3(255, 218, 144), 0.38, 16, COL_EMERALD)
	addNpc(zf, "Pedagang_Sembako", "bapak_tagihan", V(132.0, py, 108.5), V(132.0, py, 100.0), "idle_friendly", SK_T, C3(246, 242, 228), C3(54, 62, 58), { apron = COL_EMERALD })

	-- KiosPasarLP_1 (104, 118): Tropical Fruits
	mkTable(zf, "MejaBuah1", V(104.0, py, 113.5), 7.8, 2.6, 2.8, COL_WOOD, true)
	mkBasket(zf, V(101.2, py + 2.6, 113.2), C3(246, 198, 36), 0.42)
	mkBasket(zf, V(104.0, py + 2.6, 113.2), C3(218, 46, 42), 0.38)
	mkBasket(zf, V(106.8, py + 2.6, 113.2), C3(56, 152, 62), 0.56)
	mkBasket(zf, V(100.8, py, 111.0), C3(238, 126, 36), 0.46)
	mkScale(zf, V(104.0, py + 5.6, 113.0))
	local s1 = mkDeco(zf, "PapanKiosBuah", V(8.2, 1.3, 0.16), faceCF(V(104.0, py + 6.4, 110.2), V(0, 0, -1)), C3(214, 92, 34), M.SmoothPlastic)
	addSign(s1, Enum.NormalId.Front, "KIOS BUAH SEGAR BU SARI", "MANGGA • SEMANGKA • PEPAYA • PISANG", C3(214, 92, 34), C3(255, 250, 224))
	addBulb(zf, "LampuKiosLP1", V(104.0, py + 5.8, 114.5), 0.8, C3(255, 218, 144), 0.35, 14, C3(214, 92, 34))
	addNpc(zf, "Pedagang_Buah", "ibu_token", V(104.0, py, 116.2), V(104.0, py, 106.0), "idle_friendly", SK_W, C3(238, 146, 62), C3(58, 52, 48), { longSleeve = true, hijab = C3(252, 232, 178) })

	-- KiosPasarLP_2 (84, 118): Fresh Vegetables & Spices
	mkTable(zf, "MejaSayur2", V(84.0, py, 113.5), 7.8, 2.6, 2.8, COL_WOOD, true)
	mkBasket(zf, V(81.2, py + 2.6, 113.2), C3(58, 168, 62), 0.42)
	mkBasket(zf, V(84.0, py + 2.6, 113.2), C3(238, 118, 34), 0.34)
	mkBasket(zf, V(86.8, py + 2.6, 113.2), C3(142, 54, 148), 0.42)
	mkSack(zf, V(87.2, py, 111.0), 18, COL_GREEN)
	local s2 = mkDeco(zf, "PapanKiosSayur", V(8.2, 1.3, 0.16), faceCF(V(84.0, py + 6.4, 110.2), V(0, 0, -1)), C3(36, 138, 68), M.SmoothPlastic)
	addSign(s2, Enum.NormalId.Front, "KIOS SAYUR & REMPAH", "BAYAM • WORTEL • TERONG • CABAI", C3(36, 138, 68), C3(255, 250, 224))
	addBulb(zf, "LampuKiosLP2", V(84.0, py + 5.8, 114.5), 0.8, C3(255, 218, 144), 0.35, 14, C3(36, 138, 68))
	addNpc(zf, "Pedagang_Sayur", "warga_warung", V(84.0, py, 116.2), V(84.0, py, 106.0), "idle_friendly", SK_T, C3(72, 166, 98), C3(52, 54, 58), { apron = C3(236, 194, 58) })

	-- KiosPasarLP_3 (142, 86): Kerupuk Tins, Rice Sacks, Vendor & Shopper
	mkTable(zf, "MejaKelontong3", V(139.0, py, 86.0), 2.6, 2.6, 7.6, COL_WOOD, true)
	mkKerupuk(zf, V(139.0, py + 2.6, 83.6), COL_BLUE); mkKerupuk(zf, V(139.0, py + 2.6, 85.4), COL_RED)
	mkBasket(zf, V(139.0, py + 2.6, 88.0), C3(242, 188, 52), 0.40)
	mkSack(zf, V(136.4, py, 83.2), 85, COL_RED); mkSack(zf, V(136.4, py, 88.8), 95, COL_GOLD)
	local s3 = mkDeco(zf, "PapanKiosKelontong", V(8.2, 1.3, 0.16), faceCF(V(135.4, py + 6.4, 86.0), V(-1, 0, 0)), COL_BLUE, M.SmoothPlastic)
	addSign(s3, Enum.NormalId.Front, "KIOS KERUPUK & KELONTONG", "KERUPUK • BERAS • KECAP • BUMBU", COL_BLUE, C3(255, 250, 224))
	addBulb(zf, "LampuKiosLP3", V(140.5, py + 5.8, 86.0), 0.8, C3(255, 218, 144), 0.35, 14, COL_BLUE)
	addNpc(zf, "Pedagang_Kerupuk", "bapak_tagihan", V(141.6, py, 86.0), V(132.0, py, 86.0), "idle_friendly", SK_D, C3(64, 134, 198), C3(48, 52, 60))
	addNpc(zf, "Pembeli_Pasar1", "ibu_token", V(135.5, py, 86.0), V(141.0, py, 86.0), "point_order", SK_L, C3(214, 96, 136), C3(54, 48, 56), { longSleeve = true, hijab = C3(246, 214, 224), prop = "bag" })

	-- 4 Central Custom Lapak* Stalls enriched with 3D produce baskets, hanging scales, price boards & 2 vendors
	for li, ld in ipairs({
		{ x = 104, z = 92, dir = V(0, 0, -1), cols = { C3(56, 168, 58), C3(224, 48, 38), C3(112, 186, 62) }, tag = "BAYAM Rp5K • CABAI Rp35K" },
		{ x = 122, z = 92, dir = V(0, 0, -1), cols = { C3(244, 184, 34), C3(58, 152, 62), C3(238, 118, 36) }, tag = "MANGGA Rp18K • JERUK Rp15K" },
		{ x = 122, z = 106, dir = V(0, 0, 1), cols = { C3(168, 196, 214), C3(226, 204, 156), C3(142, 168, 188) }, tag = "IKAN SEGAR • TEMPE • TAHU" },
		{ x = 104, z = 106, dir = V(0, 0, 1), cols = { C3(218, 42, 34), C3(238, 188, 42), C3(178, 108, 54) }, tag = "BAWANG • KUNYIT • JAHE" },
	}) do
		for ci, col in ipairs(ld.cols) do mkBasket(zf, V(ld.x - 3.2 + (ci - 1) * 3.2, py + 3.62, ld.z), col, 0.36) end
		mkScale(zf, V(ld.x + 3.8, py + 6.4, ld.z))
		local pb = mkDeco(zf, "HargaLapak_" .. li, V(4.6, 0.85, 0.10), faceCF(V(ld.x, py + 1.85, ld.z + ld.dir.Z * 2.18), ld.dir), C3(38, 44, 40), M.SmoothPlastic)
		addSign(pb, Enum.NormalId.Front, ld.tag, nil, C3(38, 44, 40), C3(255, 246, 186))
		mkStool(zf, V(ld.x - 2.6, py, ld.z - ld.dir.Z * 3.1), COL_RED)
	end
	addNpc(zf, "PenjualLapak_Sayur", "warga_warung", V(104.0, py, 95.1), V(104.0, py, 86.0), "idle_friendly", SK_W, C3(236, 188, 72), C3(68, 56, 48), { apron = C3(38, 146, 76) })
	addNpc(zf, "PenjualLapak_Buah", "karyawan_qris", V(122.0, py, 95.1), V(122.0, py, 86.0), "idle_friendly", SK_T, C3(224, 96, 48), C3(52, 56, 66))
	stats.zones += 1
end

-- =========================================================================
-- 4. SD NEGERI & TAMAN BACAAN KAMPUNG (-268..-194, -128..-66)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_SDNegeri"; zf.Parent = root
	local school = landmarks and landmarks:FindFirstChild("SDNegeri_TamanBacaanKampung")
	local yardY = 0.32

	-- 4A. GazeboTamanBacaan (-214, -76): bookshelves, books, mat, low reading table, SD kids!
	local gazebo = school and school:FindFirstChild("GazeboTamanBacaan")
	local deckY = rayY(-214, -76, 6.0, 2.05, gazebo or school)
	if deckY < 0.8 or deckY > 4.2 then deckY = 2.05 end

	local tbSign = school and school:FindFirstChild("PapanTamanBacaan")
	if tbSign and tbSign:IsA("BasePart") then
		local sp = tbSign.Position
		mkPart(zf, "TiangTBL", V(0.32, sp.Y - yardY, 0.32), CF(sp.X, (sp.Y + yardY) * 0.5, sp.Z - 3.2), COL_TEAK, M.Wood, 0, true)
		mkPart(zf, "TiangTBR", V(0.32, sp.Y - yardY, 0.32), CF(sp.X, (sp.Y + yardY) * 0.5, sp.Z + 3.2), COL_TEAK, M.Wood, 0, true)
		if not tbSign:FindFirstChild("SignGui_Back") then
			addSign(tbSign, Enum.NormalId.Back, "TAMAN BACAAN WARGA", "PINJAM BUKU GRATIS", C3(36, 118, 162), C3(255, 252, 236))
		end
	end

	mkBookshelf(zf, faceCF(V(-218.0, deckY, -78.2), V(1, 0, 0)), 3.8, 4.4)
	mkBookshelf(zf, faceCF(V(-218.0, deckY, -73.8), V(1, 0, 0)), 3.8, 4.4)
	mkDeco(zf, "TikarBacaan", V(6.2, 0.06, 6.8), CF(-213.4, deckY + 0.03, -76.0), COL_PANDAN, M.Fabric)
	mkDeco(zf, "LisTikarBaca", V(6.3, 0.04, 0.25), CF(-213.4, deckY + 0.05, -72.65), C3(36, 118, 162), M.Fabric)
	mkTable(zf, "MejaBaca", V(-213.4, deckY + 0.06, -76.0), 2.8, 1.15, 3.6, COL_WOOD, false)
	mkDeco(zf, "Buku1", V(0.95, 0.08, 0.72), CF(-213.2, deckY + 1.25, -77.0) * ANG(0, rad(14), 0), C3(252, 248, 236), M.SmoothPlastic)
	mkDeco(zf, "Buku2", V(0.95, 0.08, 0.72), CF(-213.6, deckY + 1.25, -75.0) * ANG(0, rad(-18), 0), C3(252, 248, 236), M.SmoothPlastic)
	mkCyl(zf, "WadahPensil", 0.16, 0.38, CF(-213.4, deckY + 1.40, -76.0), COL_YELLOW, M.SmoothPlastic)
	addBulb(zf, "LampuTamanBacaan", V(-214.0, deckY + 6.4, -76.0), 1.4, C3(255, 224, 152), 0.36, 15, C3(36, 118, 162))

	addNpc(zf, "SiswaSD_Baca1", "bocil_topup", V(-211.5, deckY + 0.08, -77.1), V(-214.0, deckY + 0.08, -77.0), "sit_lesehan", SK_W, C3(250, 250, 248), C3(186, 38, 42), { scale = 0.92, prop = "book" })
	addNpc(zf, "SiswaSD_Baca2", "bocil_topup", V(-211.5, deckY + 0.08, -74.9), V(-214.0, deckY + 0.08, -75.0), "sit_lesehan", SK_L, C3(250, 250, 248), C3(186, 38, 42), { scale = 0.90, hijab = C3(250, 250, 248), prop = "book" })
	addNpc(zf, "Warga_PilihBuku", "karyawan_qris", V(-216.2, deckY, -75.8), V(-219.0, deckY, -75.8), "point_order", SK_T, C3(58, 152, 178), C3(48, 56, 68))

	-- 4B. Hollow RuangKelas_A so 3 real classrooms (chalkboards, desks, lights, students) show through JendelaKelas_0..2!
	if school then
		for _, hn in ipairs({ "RuangKelas_A", "LisBawahKelas_A" }) do
			local p = school:FindFirstChild(hn)
			if p and p:IsA("BasePart") then p.Transparency, p.CanCollide, p.CanQuery = 1, false, false end
		end
		for idx = 0, 2 do
			local j = school:FindFirstChild("JendelaKelas_" .. idx)
			if j and j:IsA("BasePart") then j.Transparency = 0.62 end
		end
		table.insert(stats.hollowed, "SDNegeri.RuangKelas_A")
	end

	local kf, wc = 0.86, C3(252, 246, 224)
	mkPart(zf, "LantaiKelasSD", V(16.0, 0.30, 50.0), CF(-254.0, kf - 0.15, -98.0), COL_TILE, M.Marble, 0, true)
	mkPart(zf, "DindingBelakangSD", V(0.8, 10.5, 50.0), CF(-261.6, 6.1, -98.0), wc, M.Concrete, 0, true)
	mkPart(zf, "DindingSelatanSD", V(16.0, 10.5, 0.8), CF(-254.0, 6.1, -122.6), wc, M.Concrete, 0, true)
	mkPart(zf, "DindingUtaraSD", V(16.0, 10.5, 0.8), CF(-254.0, 6.1, -73.4), wc, M.Concrete, 0, true)
	mkPart(zf, "SekatKelas_1", V(15.2, 10.2, 0.6), CF(-254.0, 6.0, -106.0), wc, M.Concrete, 0, true)
	mkPart(zf, "SekatKelas_2", V(15.2, 10.2, 0.6), CF(-254.0, 6.0, -90.0), wc, M.Concrete, 0, true)
	mkPart(zf, "FasadBawahKelas", V(0.8, 3.14, 50.0), CF(-246.4, 2.43, -98.0), COL_TERRA, M.Concrete, 0, true)
	mkPart(zf, "FasadAtasKelas", V(0.8, 3.75, 50.0), CF(-246.4, 9.475, -98.0), wc, M.Concrete, 0, true)
	for pi, seg in ipairs({ { -123.0, -114.5 }, { -107.1, -98.5 }, { -91.1, -82.5 }, { -75.1, -73.0 } }) do
		mkPart(zf, "PilarKelas_" .. pi, V(0.8, 3.6, seg[2] - seg[1]), CF(-246.4, 5.8, (seg[1] + seg[2]) * 0.5), wc, M.Concrete, 0, true)
	end

	for ci, cl in ipairs({
		{ cz = -114.0, t = "KELAS 1 & 2", l = "A B C • 2 + 3 = 5 • RAJIN BELAJAR" },
		{ cz = -98.0, t = "KELAS 3 & 4", l = "PANCASILA • BHINNEKA TUNGGAL IKA" },
		{ cz = -82.0, t = "KELAS 5 & 6", l = "IPA & IPS • KAMPUNG HARAPAN" },
	}) do
		local cb = mkDeco(zf, "PapanTulis_" .. ci, V(8.6, 3.6, 0.22), faceCF(V(-261.0, kf + 4.9, cl.cz + 1.5), V(1, 0, 0)), COL_CHALK, M.SmoothPlastic)
		addSign(cb, Enum.NormalId.Front, cl.t, cl.l, COL_CHALK, C3(246, 250, 242), C3(246, 234, 152), COL_TEAK)
		mkTable(zf, "MejaGuru_" .. ci, V(-258.5, kf, cl.cz - 3.6), 2.2, 2.5, 4.2, COL_TEAK, false)
		for row = 0, 1 do
			for col = 0, 1 do
				local dx, dz = -254.6 + row * 4.2, cl.cz - 0.8 + col * 4.4
				mkTable(zf, "MejaSiswa", V(dx, kf, dz), 2.0, 2.3, 3.4, COL_WOOD, false)
				mkDeco(zf, "KursiSiswa", V(1.1, 1.4, 3.0), CF(dx + 1.45, kf + 0.7, dz), COL_TEAK, M.Wood)
			end
		end
		addBulb(zf, "LampuKelas_" .. ci, V(-254.0, 9.8, cl.cz + 1.5), 1.4, C3(255, 246, 224), 0.38, 16, C3(242, 244, 246))
	end
	addNpc(zf, "SiswaKelas_1", "bocil_topup", V(-253.2, kf + 1.42, -98.8), V(-261.0, kf + 1.42, -98.8), "sit_read", SK_W, C3(250, 250, 248), C3(186, 38, 42), { scale = 0.88 })
	addNpc(zf, "SiswaKelas_2", "bocil_topup", V(-253.2, kf + 1.42, -94.4), V(-261.0, kf + 1.42, -94.4), "sit_read", SK_L, C3(250, 250, 248), C3(186, 38, 42), { scale = 0.86, hijab = C3(250, 250, 248) })

	-- 4C. Dress up blank RuangGuru_B courtyard & East walls (prominent in cat3_04!)
	for i, gx in ipairs({ -234.0, -224.0, -214.0 }) do
		mkDeco(zf, "JendelaGuru_" .. i, V(5.4, 3.2, 0.24), CF(gx, 5.8, -110.9), C3(174, 220, 236), M.Glass, 0.32)
		mkDeco(zf, "BingkaiGuru_" .. i, V(5.8, 0.28, 0.45), CF(gx, 4.1, -110.85), COL_TEAK, M.Wood)
	end
	local mural = mkDeco(zf, "MuralSekolahTimur", V(10.6, 4.2, 0.20), faceCF(V(-204.85, 6.2, -118.0), V(1, 0, 0)), C3(246, 234, 186), M.SmoothPlastic)
	addSign(mural, Enum.NormalId.Front, "SDN KAMPUNG HARAPAN 01", "RAJIN PANGKAL PANDAI • BERSIH • RAPI • BERPRESTASI", C3(38, 118, 162), C3(255, 252, 236), C3(255, 234, 128), C3(218, 62, 46))
	mkPot(zf, V(-240.0, 0.86, -104.0)); mkPot(zf, V(-240.0, 0.86, -86.0))
	mkTable(zf, "BangkuKoridorSD", V(-224.0, yardY, -109.2), 6.2, 1.45, 1.6, COL_TEAK, true)
	stats.zones += 1
end

-- =========================================================================
-- 5. POSYANDU MELATI RW 02 (-246..-218, -241..-219, topY=0.765)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_PosyanduMelati"; zf.Parent = root
	local balaiArea = landmarks and landmarks:FindFirstChild("KompleksBalaiDesa_Posyandu")
	local posy = balaiArea and balaiArea:FindFirstChild("PosyanduMelati_RW02")
	if posy then
		for _, hn in ipairs({ "BadanPosyandu", "LisTealPosyandu", "PintuPosyandu" }) do
			local p = posy:FindFirstChild(hn)
			if p and p:IsA("BasePart") then p.Transparency, p.CanCollide, p.CanQuery = 1, false, false end
		end
		for _, jn in ipairs({ "JendelaPosyandu1", "JendelaPosyandu2" }) do
			local j = posy:FindFirstChild(jn)
			if j and j:IsA("BasePart") then j.Transparency = 0.62 end
		end
		table.insert(stats.hollowed, "PosyanduMelati_RW02")
	end

	local fy, ww = 0.765, C3(246, 250, 248)
	mkPart(zf, "DindingBelakangPosy", V(0.8, 9.6, 18.0), CF(-244.6, 5.56, -230.0), ww, M.Concrete, 0, true)
	mkPart(zf, "DindingUtaraPosy", V(20.0, 9.6, 0.8), CF(-235.0, 5.56, -221.4), ww, M.Concrete, 0, true)
	mkPart(zf, "DindingSelatanPosy", V(20.0, 9.6, 0.8), CF(-235.0, 5.56, -238.6), ww, M.Concrete, 0, true)
	mkDeco(zf, "LisTealN", V(20.2, 2.8, 0.96), CF(-235.0, 2.16, -221.4), COL_TEAL, M.Concrete)
	mkDeco(zf, "LisTealS", V(20.2, 2.8, 0.96), CF(-235.0, 2.16, -238.6), COL_TEAL, M.Concrete)
	mkPart(zf, "FasadAtasPosy", V(0.8, 2.8, 18.0), CF(-225.3, 8.95, -230.0), ww, M.Concrete, 0, true)
	mkPart(zf, "FasadBawahKiri", V(0.8, 3.0, 6.8), CF(-225.3, 2.26, -224.4), COL_TEAL, M.Concrete, 0, true)
	mkPart(zf, "FasadBawahKanan", V(0.8, 3.0, 6.8), CF(-225.3, 2.26, -235.6), COL_TEAL, M.Concrete, 0, true)
	mkPart(zf, "PilarPintuL", V(0.8, 3.8, 1.6), CF(-225.3, 5.66, -227.0), ww, M.Concrete, 0, true)
	mkPart(zf, "PilarPintuR", V(0.8, 3.8, 1.6), CF(-225.3, 5.66, -233.0), ww, M.Concrete, 0, true)
	mkPart(zf, "PilarSudutN", V(0.8, 3.8, 1.1), CF(-225.3, 5.66, -221.45), ww, M.Concrete, 0, true)
	mkPart(zf, "PilarSudutS", V(0.8, 3.8, 1.1), CF(-225.3, 5.66, -238.55), ww, M.Concrete, 0, true)
	mkDeco(zf, "DaunPintuTerbuka", V(3.6, 6.6, 0.24), CF(-227.2, fy + 3.3, -227.85), COL_TEAL, M.Wood)

	-- Registration Desk + Baby Scale Table + Medicine Cabinet + Health Posters + Waiting Chairs
	mkTable(zf, "MejaDaftarPosy", V(-231.2, fy, -225.8), 2.4, 2.7, 5.0, COL_CREAM, true)
	mkDeco(zf, "MapKMS1", V(0.95, 0.14, 1.25), CF(-231.0, fy + 2.78, -224.6), C3(246, 198, 72), M.SmoothPlastic)
	mkDeco(zf, "MapKMS2", V(0.95, 0.14, 1.25), CF(-231.2, fy + 2.78, -226.4), C3(64, 178, 168), M.SmoothPlastic)
	local pD = mkDeco(zf, "PlakatDaftar", V(3.4, 0.72, 0.14), faceCF(V(-229.95, fy + 3.12, -225.8), V(1, 0, 0)), COL_TEAL, M.SmoothPlastic)
	addSign(pD, Enum.NormalId.Front, "MEJA PENDAFTARAN & KMS", nil, COL_TEAL, C3(255, 255, 250))

	mkTable(zf, "MejaTimbangan", V(-236.5, fy, -234.8), 4.6, 2.7, 2.6, C3(224, 244, 242), true)
	mkDeco(zf, "AlasTimbang", V(2.2, 0.14, 1.6), CF(-236.2, fy + 2.78, -234.8), C3(142, 212, 232), M.Fabric)
	mkDeco(zf, "TimbangBase", V(1.5, 0.45, 1.1), CF(-236.2, fy + 3.06, -234.8), C3(248, 250, 252), M.SmoothPlastic)
	mkDeco(zf, "BakiBayi", V(1.9, 0.24, 1.25), CF(-236.2, fy + 3.42, -234.8), C3(238, 244, 246), M.SmoothPlastic)
	mkCyl(zf, "VitaminA", 0.16, 0.44, CF(-238.1, fy + 2.92, -234.5), C3(238, 134, 42), M.SmoothPlastic)

	mkPart(zf, "LemariObat", V(1.8, 6.2, 4.6), CF(-243.1, fy + 3.1, -230.0), C3(242, 248, 246), M.Metal, 0, true)
	mkDeco(zf, "PalangH", V(0.12, 0.42, 1.25), CF(-242.15, fy + 4.8, -230.0), C3(218, 46, 46), M.SmoothPlastic)
	mkDeco(zf, "PalangV", V(0.12, 1.25, 0.42), CF(-242.15, fy + 4.8, -230.0), C3(218, 46, 46), M.SmoothPlastic)

	local p1 = mkDeco(zf, "PosterPosy1", V(5.2, 3.2, 0.14), faceCF(V(-244.1, fy + 5.6, -225.2), V(1, 0, 0)), COL_TEAL, M.SmoothPlastic)
	addSign(p1, Enum.NormalId.Front, "IMUNISASI LENGKAP", "BALITA SEHAT • GENERASI KUAT RW 02", COL_TEAL, C3(255, 255, 250), C3(255, 240, 152))
	local p2 = mkDeco(zf, "PosterPosy2", V(5.2, 3.2, 0.14), faceCF(V(-244.1, fy + 5.6, -234.8), V(1, 0, 0)), C3(48, 134, 186), M.SmoothPlastic)
	addSign(p2, Enum.NormalId.Front, "GIZI SEIMBANG & VITAMIN A", "TIMBANG RUTIN TIAP BULAN", C3(48, 134, 186), C3(255, 255, 250))

	for i = 0, 2 do mkStool(zf, V(-234.5 - i * 2.4, fy, -223.2), COL_TEAL) end
	mkTable(zf, "BangkuTerasPosy1", V(-222.4, fy, -224.2), 1.6, 1.45, 4.6, COL_TEAL, true)
	mkTable(zf, "BangkuTerasPosy2", V(-222.4, fy, -235.8), 1.6, 1.45, 4.6, COL_TEAL, true)
	mkPot(zf, V(-220.4, fy, -221.2)); mkPot(zf, V(-220.4, fy, -238.8))

	addBulb(zf, "LampuPosy_1", V(-232.0, 9.2, -226.5), 1.0, C3(255, 248, 228), 0.40, 16, C3(244, 248, 248))
	addBulb(zf, "LampuPosy_2", V(-237.5, 9.2, -233.5), 1.0, C3(255, 248, 228), 0.40, 16, C3(244, 248, 248))

	addNpc(zf, "Bidan_Posyandu", "ibu_token", V(-233.2, fy, -225.8), V(-226.0, fy, -225.8), "work_desk", SK_L, C3(250, 252, 252), C3(36, 132, 126), { longSleeve = true, hijab = COL_TEAL, prop = "clipboard" })
	addNpc(zf, "IbuBalita_Posyandu", "warga_warung", V(-229.0, fy, -225.8), V(-233.5, fy, -225.8), "idle_friendly", SK_W, C3(242, 152, 168), C3(68, 56, 66), { longSleeve = true, hijab = C3(248, 212, 220) })
	addNpc(zf, "WargaTunggu_Posyandu", "nenek_santai", V(-222.2, fy + 1.46, -235.6), V(-214.0, fy + 1.46, -235.6), "sit_wait", SK_T, C3(168, 206, 162), C3(62, 54, 48), { longSleeve = true, hijab = C3(234, 224, 198) })
	stats.zones += 1
end

-- =========================================================================
-- 6. BALAI DESA PENDOPO JOGLO RW 02 (-234, -194)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_BalaiDesa"; zf.Parent = root
	local balaiArea = landmarks and landmarks:FindFirstChild("KompleksBalaiDesa_Posyandu")
	local balai = balaiArea and balaiArea:FindFirstChild("BalaiDesaPendopoJoglo_RW02")
	local deckY = 1.25

	if balai and balai:IsA("Model") then
		local bMin, bMax = modelBounds(balai)
		local bc = (bMin + bMax) * 0.5
		local eWall, wWall = 0, 0
		for _, d in ipairs(balai:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.5 then
				local pA, pB = partMinMax(d)
				local sp = pB - pA
				if sp.Y >= 5.0 and sp.Z >= 10.0 and sp.X <= 2.5 then
					local mx = (pA.X + pB.X) * 0.5
					if mx > bc.X + 1.0 then eWall += sp.Z * sp.Y elseif mx < bc.X - 1.0 then wWall += sp.Z * sp.Y end
				end
			end
		end
		if not balai:GetAttribute("Audit03_Oriented") and eWall > wWall then
			rotModelY(balai, 180, Vector2.new(bc.X, bc.Z), 0.32)
			balai:SetAttribute("Audit03_Oriented", true)
			table.insert(stats.oriented, "BalaiDesaPendopoJoglo_RW02(180deg->OpenEast)")
		end
		local hy = rayY(bc.X + 2.0, bc.Z, 5.5, 1.35, balai)
		if hy >= 0.32 and hy <= 3.5 then deckY = hy end
	end

	local tcx, tcz = -232.0, -194.0
	mkTable(zf, "MejaMusyawarah", V(tcx, deckY, tcz), 4.6, 2.6, 12.6, COL_TEAK, true)
	mkDeco(zf, "TaplakBatik", V(2.2, 0.05, 11.4), CF(tcx, deckY + 2.63, tcz), COL_EMERALD, M.Fabric)
	mkDeco(zf, "LisTaplak", V(2.35, 0.04, 11.55), CF(tcx, deckY + 2.62, tcz), COL_GOLD, M.Fabric)
	mkThermos(zf, V(tcx, deckY + 2.65, tcz - 2.0), C3(168, 72, 46))
	mkThermos(zf, V(tcx, deckY + 2.65, tcz + 2.5), C3(36, 118, 86))
	mkDeco(zf, "MapRapat", V(1.1, 0.12, 1.4), CF(tcx + 0.6, deckY + 2.69, tcz), C3(248, 246, 236), M.SmoothPlastic)
	for _, dz in ipairs({ -4.2, 0, 4.2 }) do
		mkStool(zf, V(tcx - 3.2, deckY, tcz + dz), COL_TEAK)
		mkStool(zf, V(tcx + 3.2, deckY, tcz + dz), COL_TEAK)
	end

	local wbP = V(-238.5, deckY, -185.5)
	mkPart(zf, "TiangWBL", V(0.24, 5.8, 0.24), CF(wbP.X, deckY + 2.9, wbP.Z - 2.6), COL_IRON, M.Metal, 0, true)
	mkPart(zf, "TiangWBR", V(0.24, 5.8, 0.24), CF(wbP.X, deckY + 2.9, wbP.Z + 2.6), COL_IRON, M.Metal, 0, true)
	local wb = mkDeco(zf, "PapanTulisBalai", V(5.6, 3.4, 0.20), faceCF(V(wbP.X + 0.1, deckY + 4.4, wbP.Z), V(1, 0, 0)), C3(248, 250, 252), M.SmoothPlastic)
	addSign(wb, Enum.NormalId.Front, "AGENDA MUSYAWARAH RW 02", "1. KERJA BAKTI MINGGU • 2. POSYANDU MELATI • 3. LOMBA 17-AN", C3(248, 250, 252), C3(28, 52, 42), C3(168, 56, 38), COL_TEAK)

	mkDeco(zf, "AlasBendera", V(1.5, 0.5, 1.5), CF(-238.5, deckY + 0.25, -202.5), COL_TEAK, M.Wood)
	mkCyl(zf, "TiangBendera", 0.08, 7.6, CF(-238.5, deckY + 4.0, -202.5), COL_GOLD, M.Metal)
	mkDeco(zf, "BenderaM", V(0.10, 0.95, 2.2), CF(-238.5, deckY + 7.1, -201.3), C3(214, 34, 34), M.Fabric)
	mkDeco(zf, "BenderaP", V(0.10, 0.95, 2.2), CF(-238.5, deckY + 6.15, -201.3), C3(250, 250, 248), M.Fabric)

	addBulb(zf, "LampuPendopo_1", V(tcx, deckY + 7.8, tcz - 4.2), 1.6, C3(255, 218, 146), 0.40, 18, COL_GOLD)
	addBulb(zf, "LampuPendopo_2", V(tcx, deckY + 7.8, tcz + 4.2), 1.6, C3(255, 218, 146), 0.40, 18, COL_GOLD)

	addNpc(zf, "PengurusBalai_1", "bapak_tagihan", V(tcx - 3.2, deckY + 1.46, tcz), V(tcx + 4.0, deckY + 1.46, tcz), "sit_wait", SK_T, C3(186, 128, 66), C3(46, 48, 56), { prop = "clipboard" })
	addNpc(zf, "PengurusBalai_2", "ibu_token", V(-236.8, deckY, -187.2), V(-231.0, deckY, -193.0), "point_order", SK_L, C3(48, 138, 108), C3(48, 52, 58), { longSleeve = true, hijab = C3(242, 232, 198) })
	stats.zones += 1
end

-- =========================================================================
-- 7. WARTEG BAHARI KAMPUNG (-62, 16) & RUKO PANGKAS & KELONTONG (-64, -18)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_WartegDanPangkas"; zf.Parent = root

	-- 7A. WartegBahariKampung: rotate storefront to face EAST (+X toward Alun-Alun!)
	local warteg = landmarks and landmarks:FindFirstChild("WartegBahariKampung")
	local wSub = warteg and warteg:FindFirstChild("Warteg")
	if warteg and warteg:IsA("Model") and not warteg:GetAttribute("Audit03_Oriented") then
		local tgt: Instance = wSub or warteg
		local wA, wB = modelBounds(tgt); local wc = (wA + wB) * 0.5
		local gx, gz, gc = 0, 0, 0
		for _, d in ipairs(tgt:GetDescendants()) do
			if d:IsA("BasePart") and (d.Material == M.Glass or (d.Transparency > 0.15 and d.Transparency < 0.9)) then
				local pA, pB = partMinMax(d)
				gx += (pA.X + pB.X) * 0.5; gz += (pA.Z + pB.Z) * 0.5; gc += 1
			end
		end
		local ryaw = 180
		if gc > 0 then
			local dx, dz = (gx / gc) - wc.X, (gz / gc) - wc.Z
			ryaw = if math.abs(dx) >= math.abs(dz) then (if dx > 1.0 then 0 else 180) else (if dz > 0 then 90 else -90)
		end
		if ryaw ~= 0 then
			rotModelY(tgt, ryaw, Vector2.new(-62.0, 16.0), 0.20)
			table.insert(stats.oriented, string.format("WartegBahariKampung(%+ddeg->+X)", ryaw))
		end
		local pp = warteg:FindFirstChild("PapanNamaUsaha")
		if pp and pp:IsA("BasePart") then
			local nA, nB = modelBounds(tgt)
			pp.CFrame = faceCF(V(nB.X + 0.35, 9.6, (nA.Z + nB.Z) * 0.5), V(-1, 0, 0))
		end
		for _, d in ipairs(warteg:GetDescendants()) do
			if d:IsA("Seat") then d.Disabled = true elseif d:IsA("Light") then d.Brightness = math.min(d.Brightness, 0.42) end
		end
		warteg:SetAttribute("Audit03_Oriented", true)
	end

	-- Clear of Motor_3 (-50,8), StokGasGalon_2 (-50,22), Kucing_2 (-54,18), & Alun-Alun promenade (-45.8)
	-- Coplanar-safe with fix_02 PelataranNiagaAlunBarat (topY=0.20): only add concrete slab if fix_02 apron is absent!
	local wy = 0.20
	local hasWestApron = roadsFolder and roadsFolder:FindFirstChild("PelataranNiagaAlunBarat", true) ~= nil
	if not hasWestApron then
		mkPart(zf, "TerasWarteg", V(5.8, 0.28, 9.6), CF(-49.3, wy - 0.14, 15.0), COL_CONC, M.Concrete, 0, true)
	else
		mkDeco(zf, "KesetTerasWarteg", V(5.2, 0.04, 8.8), CF(-49.3, wy + 0.02, 15.0), C3(204, 188, 162), M.Cobblestone)
		wy = 0.24
	end
	local we = CF(-50.6, wy, 15.4)
	mkPart(zf, "BaseEtalaseWarteg", V(1.6, 2.6, 3.8), we * CF(0, 1.30, 0), COL_TEAK, M.WoodPlanks, 0, true)
	mkDeco(zf, "KacaEtalaseWarteg", V(1.45, 1.9, 3.6), we * CF(0, 3.55, 0), C3(214, 240, 248), M.Glass, 0.60)
	for li, lc in ipairs({ C3(162, 74, 34), C3(214, 62, 38), C3(238, 188, 52), C3(76, 146, 54) }) do
		mkDeco(zf, "Lauk_" .. li, V(1.05, 0.30, 0.72), we * CF(0, 2.75, -1.25 + (li - 1) * 0.84), lc, M.SmoothPlastic)
	end
	mkKerupuk(zf, V(-50.6, wy + 4.52, 14.2), COL_BLUE)
	mkTable(zf, "MejaWarteg", V(-48.0, wy, 12.6), 2.0, 2.5, 3.6, C3(238, 224, 192), true)
	mkMeal(zf, V(-48.0, wy + 2.5, 11.8), true); mkMeal(zf, V(-48.0, wy + 2.5, 13.4), false)
	mkStool(zf, V(-48.0, wy, 10.3), COL_GREEN); mkStool(zf, V(-48.0, wy, 14.9), COL_RED)
	addBulb(zf, "LampuWarteg", V(-49.6, 6.8, 14.8), 1.4, C3(255, 218, 144), 0.38, 15, COL_GREEN)
	addNpc(zf, "IbuWarteg_Bahari", "warga_warung", V(-50.8, wy, 18.4), V(-45.0, wy, 15.0), "idle_friendly", SK_W, C3(58, 158, 86), C3(52, 54, 58), { longSleeve = true, apron = C3(246, 206, 64), hijab = C3(224, 242, 214) })
	addNpc(zf, "PembeliWarteg_1", "karyawan_qris", V(-48.0, wy + 1.46, 14.9), V(-48.0, wy + 1.46, 11.5), "sit_eat", SK_L, C3(58, 138, 198), C3(48, 54, 66))

	-- 7B. RukoPangkasDanKelontong: flip red-awning bays 180 deg to face EAST (+X toward Alun-Alun!)
	local pangkas = landmarks and landmarks:FindFirstChild("RukoPangkasDanKelontong")
	local rSub = pangkas and pangkas:FindFirstChild("ruko (small)")
	if pangkas and pangkas:IsA("Model") and rSub and not pangkas:GetAttribute("Audit03_Oriented") then
		local rA, rB = modelBounds(rSub); local rc = (rA + rB) * 0.5
		local rx, rn = 0, 0
		for _, d in ipairs(rSub:GetDescendants()) do
			if d:IsA("BasePart") and d.Color.R > 0.62 and d.Color.G < 0.35 and d.Color.B < 0.35 then
				local pA, pB = partMinMax(d); rx += (pA.X + pB.X) * 0.5; rn += 1
			end
		end
		if rn == 0 or (rx / rn) < rc.X then
			rotModelY(rSub, 180, Vector2.new(-64.0, -18.0), 0.20)
			table.insert(stats.oriented, "RukoPangkasDanKelontong(180deg->+X)")
		end
		local nA, nB = modelBounds(rSub); local ncz = (nA.Z + nB.Z) * 0.5
		local pp = pangkas:FindFirstChild("PapanNamaUsaha")
		if pp and pp:IsA("BasePart") then pp.CFrame = faceCF(V(nB.X + 0.35, 8.9, ncz), V(-1, 0, 0)) end
		local bp = pangkas:FindFirstChild("TiangPangkasRambut")
		if bp and bp:IsA("Model") then rotModelY(bp, 0, Vector2.new(nB.X + 0.55, -13.5), 2.5) end
		local kr = pangkas:FindFirstChild("KursiRotan")
		if kr and kr:IsA("Model") then rotModelY(kr, 0, Vector2.new(nB.X - 1.8, -24.5), 0.22) end
		pangkas:SetAttribute("Audit03_Oriented", true)
	end

	-- Clear of SepedaKeranjang_2 at (-52, -10) and coplanar-safe with fix_02 PelataranNiagaAlunBarat!
	local py2 = 0.20
	if not hasWestApron then
		mkPart(zf, "TerasPangkas", V(5.6, 0.28, 16.0), CF(-54.4, py2 - 0.14, -20.4), COL_CONC, M.Concrete, 0, true)
	else
		mkDeco(zf, "KesetTerasPangkas", V(5.0, 0.04, 14.8), CF(-54.4, py2 + 0.02, -20.4), C3(204, 188, 162), M.Cobblestone)
		py2 = 0.24
	end
	mkPart(zf, "MejaPangkas", V(1.5, 2.7, 4.6), CF(-56.2, py2 + 1.35, -18.0), COL_TEAK, M.WoodPlanks, 0, true)
	mkDeco(zf, "CerminPangkas", V(0.14, 3.2, 3.8), CF(-56.8, py2 + 4.4, -18.0), C3(196, 232, 244), M.Glass, 0.22)
	mkDeco(zf, "BingkaiCermin", V(0.22, 3.5, 4.1), CF(-56.9, py2 + 4.4, -18.0), COL_TEAK, M.Wood)
	mkCyl(zf, "BasisKursiCukur", 0.72, 0.24, CF(-53.6, py2 + 0.12, -18.0), C3(186, 192, 198), M.Metal)
	mkCyl(zf, "TiangKursiCukur", 0.22, 1.2, CF(-53.6, py2 + 0.78, -18.0), C3(186, 192, 198), M.Metal)
	mkPart(zf, "KursiCukur", V(1.8, 0.42, 1.8), CF(-53.6, py2 + 1.48, -18.0), COL_RED, M.Fabric, 0, true)
	mkDeco(zf, "SandaranCukur", V(0.36, 2.0, 1.8), CF(-52.75, py2 + 2.55, -18.0), COL_RED, M.Fabric)
	local pc = mkDeco(zf, "PapanHargaCukur", V(2.8, 2.0, 0.14), faceCF(V(-54.8, py2 + 4.6, -13.2), V(1, 0, 0)), COL_BLUE, M.SmoothPlastic)
	addSign(pc, Enum.NormalId.Front, "TARIF PANGKAS", "DEWASA 15K • ANAK 10K • PIJAT 10K", COL_BLUE, C3(255, 252, 236), COL_YELLOW)
	mkTable(zf, "RakKelontong", V(-55.6, py2, -24.8), 2.0, 2.6, 4.4, COL_WOOD, true)
	mkKerupuk(zf, V(-55.6, py2 + 2.6, -23.6), COL_GREEN); mkGalon(zf, V(-55.6, py2 + 2.6, -25.4))
	addBulb(zf, "LampuPangkas", V(-54.0, 6.2, -18.0), 1.0, C3(255, 242, 212), 0.36, 15, COL_BLUE)
	addNpc(zf, "TukangCukur_RapiJaya", "karyawan_qris", V(-52.2, py2, -16.8), V(-54.5, py2, -18.0), "work_desk", SK_T, C3(248, 250, 252), C3(46, 52, 62), { apron = COL_BLUE, prop = "scissors" })
	addNpc(zf, "Pelanggan_Pangkas", "bapak_tagihan", V(-53.6, py2 + 1.68, -18.0), V(-56.8, py2 + 1.68, -18.0), "sit_wait", SK_W, C3(246, 246, 246), C3(54, 58, 66))
	stats.zones += 1
end

-- =========================================================================
-- 8. WARUNG KOPI BU TINI (64, 14 — TerasWarungBuTini topY=0.28)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_WarungBuTini"; zf.Parent = root
	local ty = 0.28
	-- Clear of quest_bu_tini (52,19.2), Tokoh_45 (55.5,11.5), bike (56,24), cat (56,22), gas (54,8)
	mkTable(zf, "MejaKopi1", V(50.6, ty, 25.6), 3.4, 2.4, 2.2, COL_WOOD, true)
	mkThermos(zf, V(50.2, ty + 2.4, 25.6), COL_RED)
	mkCyl(zf, "Toples1", 0.36, 0.72, CF(51.4, ty + 2.76, 25.6), C3(238, 244, 248), M.Glass, 0.38)
	mkDeco(zf, "Gorengan1", V(0.48, 0.42, 0.48), CF(51.4, ty + 2.66, 25.6), C3(204, 134, 42), M.SmoothPlastic, 0, Enum.PartType.Ball)
	mkStool(zf, V(49.4, ty, 27.1), COL_BLUE); mkStool(zf, V(51.8, ty, 24.1), COL_RED)

	mkTable(zf, "MejaKopi2", V(49.8, ty, 14.4), 2.4, 2.4, 3.2, COL_WOOD, true)
	mkKerupuk(zf, V(49.8, ty + 2.4, 13.6), COL_BLUE)
	mkCyl(zf, "Toples2", 0.36, 0.72, CF(49.8, ty + 2.76, 15.2), C3(238, 244, 248), M.Glass, 0.38)
	mkStool(zf, V(49.8, ty, 16.5), COL_GREEN)

	local sCols = { COL_RED, COL_YELLOW, COL_GREEN, COL_BLUE, C3(168, 86, 46) }
	for i = 0, 5 do mkDeco(zf, "Renteng_" .. i, V(0.10, 1.35, 0.52), CF(53.6, 6.2, 16.0 + i * 1.15), sCols[(i % #sCols) + 1], M.SmoothPlastic) end
	local mt = mkDeco(zf, "MenuTini", V(3.6, 1.8, 0.14), faceCF(V(53.4, 5.2, 22.8), V(-1, 0, 0)), COL_TEAK, M.Wood)
	addSign(mt, Enum.NormalId.Front, "KOPI TUBRUK 4K • TEH 3K", "PISANG GORENG • BAKWAN • TEMPE 1K", C3(88, 52, 28), C3(255, 248, 214), COL_YELLOW)
	addBulb(zf, "LampuBuTini", V(52.2, 6.8, 19.0), 0.9, C3(255, 214, 136), 0.35, 14, COL_BLUE)

	addNpc(zf, "PelangganKopi_1", "bapak_tagihan", V(49.4, ty + 1.46, 27.1), V(51.8, ty + 1.46, 24.1), "sit_eat", SK_T, C3(196, 148, 86), C3(48, 52, 60), { prop = "cup" })
	addNpc(zf, "PelangganKopi_2", "warga_ronda", V(51.8, ty + 1.46, 24.1), V(49.4, ty + 1.46, 27.1), "sit_wait", SK_D, C3(72, 134, 178), C3(54, 48, 44))
	stats.zones += 1
end

-- =========================================================================
-- 9. POS RONDA UTAMA RT 04 (-30, 79) & POSKAMLING GG. MELATI (-154, 88)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_PosRonda"; zf.Parent = root

	local pr = landmarks and landmarks:FindFirstChild("PosRondaUtama_RT04")
	local prY = rayY(-30.0, 79.0, 6.0, 2.26, pr)
	if prY < 0.8 or prY > 3.6 then prY = 2.26 end
	mkKentongan(zf, V(-24.2, prY + 4.4, 73.2))
	mkTable(zf, "MejaCaturRT04", V(-28.0, prY, 76.0), 2.8, 1.35, 2.4, COL_WOOD, false)
	mkChess(zf, V(-28.0, prY + 1.35, 76.0))
	mkThermos(zf, V(-26.8, prY + 1.35, 75.3), COL_RED)
	local sRT = mkDeco(zf, "JadwalRT04", V(4.2, 2.2, 0.14), faceCF(V(-26.5, prY + 4.8, 83.2), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
	addSign(sRT, Enum.NormalId.Front, "JADWAL RONDA RT 04", "SENIN: PAK SLAMET • SELASA: KANG DADANG • RABU: PAK YONO", COL_EMERALD, C3(255, 250, 224), COL_YELLOW)
	addBulb(zf, "LampuPosRonda", V(-30.0, prY + 6.4, 77.5), 1.4, C3(255, 214, 134), 0.38, 16, COL_EMERALD)
	addNpc(zf, "WargaRonda_Catur1", "warga_ronda", V(-30.0, prY + 0.06, 76.0), V(-26.0, prY + 0.06, 76.0), "sit_lesehan", SK_T, C3(72, 118, 86), C3(48, 52, 56))
	addNpc(zf, "WargaRonda_Catur2", "bapak_tagihan", V(-26.0, prY + 0.06, 76.0), V(-30.0, prY + 0.06, 76.0), "sit_lesehan", SK_D, C3(218, 174, 112), C3(52, 48, 44), { prop = "cup" })

	local pm = landmarks and landmarks:FindFirstChild("Poskamling_GgMelati")
	mkPart(zf, "PelataranMelati", V(18.0, 0.28, 16.5), CF(-155.2, 0.06, 88.0), COL_CONC, M.Cobblestone, 0, true)
	if pm and pm:IsA("Model") then
		rotModelY(pm, 0, nil, 0.20) -- seat flush on PelataranMelati (topY=0.20) even after fix_02 grounding!
	end
	local pmY = rayY(-154.0, 88.0, 6.0, 2.05, pm)
	if pmY < 0.8 or pmY > 3.6 then pmY = 2.05 end
	mkKentongan(zf, V(-159.4, pmY + 4.2, 83.2))
	mkTable(zf, "MejaCaturMelati", V(-154.2, pmY, 88.0), 2.4, 1.35, 2.6, COL_WOOD, false)
	mkChess(zf, V(-154.2, pmY + 1.35, 88.0))
	mkThermos(zf, V(-154.2, pmY + 1.35, 86.6), COL_BLUE)
	local sM = mkDeco(zf, "JadwalMelati", V(4.0, 2.0, 0.14), faceCF(V(-150.2, pmY + 4.4, 88.0), V(-1, 0, 0)), COL_BLUE, M.SmoothPlastic)
	addSign(sM, Enum.NormalId.Front, "POSKAMLING GG. MELATI", "TAMU WAJIB LAPOR • JAGA KEAMANAN WARGA", COL_BLUE, C3(255, 250, 224), COL_YELLOW)
	addBulb(zf, "LampuPoskamling", V(-154.0, pmY + 6.0, 88.0), 1.2, C3(255, 214, 134), 0.38, 15, COL_BLUE)
	addNpc(zf, "Petugas_PoskamlingMelati", "warga_ronda", V(-156.2, pmY + 0.06, 88.0), V(-165.0, pmY + 0.06, 88.0), "sit_lesehan", SK_T, C3(58, 128, 76), C3(46, 56, 48), { prop = "cup" })
	stats.zones += 1
end

-- =========================================================================
-- 10. RUKO AGEN GALON & ELPIJI (-118, 96) & RUKO FOTOCOPY & LAUNDRY (-68, 96)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_RukoUtara"; zf.Parent = root
	local ry = 0.20

	local agenM = landmarks and landmarks:FindFirstChild("RukoAgenGalonDanElpiji")
	if agenM then
		local oldP = agenM:FindFirstChild("PapanNamaUsaha")
		if oldP and oldP:IsA("BasePart") then
			oldP.Transparency = 1
			for _, g in ipairs(oldP:GetChildren()) do if g:IsA("SurfaceGui") then g.Enabled = false end end
		end
	end
	local hasNorthApron = roadsFolder and roadsFolder:FindFirstChild("PelataranRukoUtaraBarat", true) ~= nil
	if not hasNorthApron then
		mkPart(zf, "ApronAgenGalon", V(36.0, 0.28, 4.2), CF(-118.0, ry - 0.14, 82.3), COL_CONC, M.Concrete, 0, true)
	end
	local aSign = mkDeco(zf, "SpandukAgenPakHendra", V(26.0, 2.3, 0.22), faceCF(V(-118.0, 11.4, 83.2), V(0, 0, -1)), COL_EMERALD, M.SmoothPlastic)
	addSign(aSign, Enum.NormalId.Front, "AGEN AIR GALON & GAS MELON PAK HENDRA", "ISI ULANG GALON Rp6.000 • GAS MELON 3KG Rp22.000 • ANTAR CEPAT", COL_EMERALD, C3(255, 250, 224), COL_YELLOW, COL_YELLOW)

	-- Bay 1: 8 Blue 19L Water Gallons
	mkPart(zf, "RakGalon1", V(8.2, 0.24, 2.4), CF(-129.5, ry + 0.35, 86.4), COL_TEAK, M.WoodPlanks, 0, true)
	mkDeco(zf, "RakGalon2", V(8.2, 0.22, 2.0), CF(-129.5, ry + 2.35, 86.6), COL_TEAK, M.WoodPlanks)
	for i = 0, 4 do mkGalon(zf, V(-132.7 + i * 1.6, ry + 0.48, 86.3)) end
	for i = 0, 2 do mkGalon(zf, V(-131.5 + i * 2.0, ry + 2.46, 86.6)) end

	-- Bay 2: Order Counter, Hand-Truck (`Troli Galon`), Pak Hendra & Customer
	mkTable(zf, "MejaAgenGalon", V(-118.0, ry, 86.2), 5.6, 2.8, 2.2, COL_WOOD, true)
	mkDeco(zf, "BukuAgen", V(1.1, 0.14, 0.9), CF(-118.8, ry + 2.88, 86.1), COL_BLUE, M.SmoothPlastic)
	local pA = mkDeco(zf, "HargaAgen", V(4.2, 1.35, 0.14), faceCF(V(-118.0, ry + 1.65, 85.05), V(0, 0, -1)), COL_BLUE, M.SmoothPlastic)
	addSign(pA, Enum.NormalId.Front, "GALON Rp6K • GAS 3KG Rp22K", "TERIMA PESAN ANTAR GANG", COL_BLUE, C3(255, 252, 236), COL_YELLOW)
	mkDeco(zf, "RangkaTroli", V(1.2, 3.6, 0.14), CF(-113.8, ry + 1.9, 85.4) * ANG(rad(-12), 0, 0), COL_RED, M.Metal)
	mkDeco(zf, "PlatTroli", V(1.3, 0.12, 1.1), CF(-113.8, ry + 0.32, 84.7), COL_IRON, M.Metal)
	mkGalon(zf, V(-113.8, ry + 0.40, 84.8))

	-- Bay 3: 9 Green 3kg LPG Melon Cylinders
	mkPart(zf, "RakGas", V(8.2, 0.26, 2.4), CF(-106.5, ry + 0.35, 86.4), COL_IRON, M.Metal, 0, true)
	for i = 0, 4 do mkLPG(zf, V(-109.7 + i * 1.6, ry + 0.48, 86.3)) end
	for i = 0, 3 do mkLPG(zf, V(-108.9 + i * 1.6, ry + 1.92, 86.5)) end
	local gW = mkDeco(zf, "PapanGas", V(4.8, 1.2, 0.14), faceCF(V(-106.5, ry + 5.2, 84.8), V(0, 0, -1)), COL_YELLOW, M.SmoothPlastic)
	addSign(gW, Enum.NormalId.Front, "STOK GAS 3KG PENUH", "DILARANG MEROKOK DI AREA GAS", COL_YELLOW, C3(162, 28, 22))
	addBulb(zf, "LampuAgen_1", V(-126.0, 6.2, 85.4), 0.9, C3(255, 238, 198), 0.38, 16, COL_EMERALD)
	addBulb(zf, "LampuAgen_2", V(-110.0, 6.2, 85.4), 0.9, C3(255, 238, 198), 0.38, 16, COL_EMERALD)
	addNpc(zf, "PakHendra_AgenGalon", "bapak_tagihan", V(-118.0, ry, 87.8), V(-118.0, ry, 80.0), "idle_friendly", SK_T, COL_EMERALD, C3(48, 52, 60), { prop = "clipboard" })
	addNpc(zf, "Pembeli_AgenGalon", "ibu_token", V(-118.0, ry, 83.2), V(-118.0, ry, 87.5), "point_order", SK_W, C3(232, 134, 96), C3(54, 48, 56), { longSleeve = true, hijab = C3(246, 224, 192) })

	-- RukoFotocopyDanLaundry (-68, 96): entry apron (only if fix_02 apron absent), paper reams, laundry baskets, bench & 3 posed R15s
	if not hasNorthApron then
		mkPart(zf, "ApronFotocopy", V(40.0, 0.28, 4.6), CF(-68.0, ry - 0.14, 79.8), COL_CONC, M.Concrete, 0, true)
	end
	for i = 0, 2 do mkDeco(zf, "RimA4_" .. i, V(1.1, 0.85, 1.5), CF(-83.5, ry + 0.65 + i * 0.86, 84.2) * ANG(0, rad(i * 6), 0), C3(248, 248, 244), M.SmoothPlastic) end
	local fcS = mkDeco(zf, "AFrameFotocopy", V(2.6, 3.0, 0.22), faceCF(V(-85.0, ry + 1.5, 80.5), V(0, 0, -1)), COL_YELLOW, M.SmoothPlastic)
	addSign(fcS, Enum.NormalId.Front, "FOTOCOPY & PRINT", "JILID • SCAN • ATK LENGKAP", COL_YELLOW, C3(36, 44, 52), COL_RED)
	for i, col in ipairs({ C3(224, 92, 118), C3(72, 168, 214), C3(242, 206, 78) }) do
		mkDeco(zf, "Keranjang_" .. i, V(1.8, 1.0, 1.5), CF(-54.8 + (i - 1) * 2.1, ry + 0.72, 84.0), C3(232, 238, 244), M.SmoothPlastic)
		mkDeco(zf, "BajuLipat_" .. i, V(1.5, 0.55, 1.2), CF(-54.8 + (i - 1) * 2.1, ry + 1.38, 84.0), col, M.Fabric)
	end
	mkTable(zf, "BangkuRuko", V(-68.0, ry, 80.8), 5.6, 1.45, 1.6, COL_BLUE, true)
	addNpc(zf, "Petugas_Fotocopy", "karyawan_qris", V(-77.5, ry + 0.45, 92.2), V(-77.5, ry + 0.45, 82.0), "work_desk", SK_L, C3(242, 186, 44), C3(48, 54, 64))
	addNpc(zf, "Petugas_Laundry", "ibu_token", V(-58.2, ry + 0.45, 91.5), V(-58.2, ry + 0.45, 82.0), "work_desk", SK_W, C3(58, 152, 214), C3(46, 52, 64), { longSleeve = true, hijab = C3(224, 242, 252) })
	addNpc(zf, "Pelanggan_RukoUtara", "bocil_topup", V(-68.0, ry + 1.46, 80.8), V(-68.0, ry + 1.46, 72.0), "sit_wait", SK_W, C3(82, 178, 124), C3(48, 56, 68), { prop = "bag" })
	stats.zones += 1
end

-- =========================================================================
-- 11. HALTE ANGKOT ALUN-ALUN (Locked dynamically to LantaiHalte.CFrame)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_HalteAngkot"; zf.Parent = root
	local halte = roadsFolder and roadsFolder:FindFirstChild("HalteAngkot_AlunAlun")
	local lantai = halte and halte:FindFirstChild("LantaiHalte")
	local bangku = halte and halte:FindFirstChild("BangkuHalte")
	local hCf = if lantai and lantai:IsA("BasePart") then lantai.CFrame * CF(0, lantai.Size.Y * 0.5, 0) else CF(33.5, 0.62, 33.5) * ANG(0, rad(-135), 0)

	local rb = mkDeco(zf, "PapanTrayekHalte", V(8.2, 2.8, 0.14), hCf * CF(0, 4.15, 2.28), COL_CREAM, M.SmoothPlastic)
	addSign(rb, Enum.NormalId.Front, "TRAYEK ANGKOT KAMPUNG HARAPAN", "01 PASAR RAKYAT • 02 BALAI DESA • 03 TERMINAL KOTA • TARIF Rp4.000", C3(28, 92, 152), C3(255, 252, 232), COL_YELLOW, COL_GOLD)
	mkPart(zf, "TiangStopAngkot", V(0.24, 6.4, 0.24), hCf * CF(-6.6, 3.2, -2.0), COL_GOLD, M.Metal, 0, true)
	local ss = mkDeco(zf, "RambuStop", V(2.2, 2.2, 0.16), hCf * CF(-6.6, 6.2, -2.0), COL_BLUE, M.SmoothPlastic)
	addSign(ss, Enum.NormalId.Front, "STOP", "ANGKOT", COL_BLUE, C3(255, 255, 255), COL_YELLOW, C3(255, 255, 255))
	addSign(ss, Enum.NormalId.Back, "STOP", "ANGKOT", COL_BLUE, C3(255, 255, 255), COL_YELLOW, C3(255, 255, 255))
	mkCyl(zf, "TongSampahHalte", 0.56, 1.75, hCf * CF(6.4, 0.875, 1.4), COL_EMERALD, M.Metal)
	addBulb(zf, "LampuHalte", (hCf * CF(0, 6.95, 0)).Position, 0.55, C3(255, 238, 196), 0.35, 14, COL_EMERALD)

	local sPos = if bangku and bangku:IsA("BasePart") then (bangku.CFrame * CF(-2.2, bangku.Size.Y * 0.5, -0.1)).Position else (hCf * CF(-2.2, 1.56, 1.2)).Position
	addNpc(zf, "PenumpangHalte_Duduk", "ibu_token", sPos, (hCf * CF(-2.2, 1.56, -6.0)).Position, "sit_wait", SK_W, C3(238, 132, 86), C3(52, 54, 62), { longSleeve = true, hijab = C3(246, 224, 184), prop = "bag" })
	addNpc(zf, "PenumpangHalte_Berdiri", "karyawan_qris", (hCf * CF(3.6, 0, -1.0)).Position, (hCf * CF(3.6, 0, -8.0)).Position, "idle_friendly", SK_L, C3(72, 148, 206), C3(46, 52, 62))
	stats.zones += 1
end

-- =========================================================================
-- 12. ALL 3 SAUNG PETANI (Utara, Selatan, TerasAtas)
-- =========================================================================
do
	local zf = Instance.new("Folder"); zf.Name = "Interior_SaungPetani"; zf.Parent = root
	local sawah = riverFolder and riverFolder:FindFirstChild("SawahTeraseringKampung")
	for idx, sc in ipairs({
		{ name = "SaungPetani_Utara", fb = V(296, 0.45, 20), npc = "IbuPetani_AntarBekal", off = V(1.8, 0, 1.8) },
		{ name = "SaungPetani_Selatan", fb = V(296, 0.55, -120), npc = nil, off = Vector3.zero },
		{ name = "SaungPetani_TerasAtas", fb = V(324, 1.75, 172), npc = "Petani_IstirahatSaungAtas", off = V(0.4, 0, 0.8) },
	}) do
		local sm = sawah and sawah:FindFirstChild(sc.name)
		local dek = sm and sm:FindFirstChild("DekSaung")
		local bp = sc.fb
		if dek and dek:IsA("BasePart") then
			local dA, dB = partMinMax(dek)
			bp = V((dA.X + dB.X) * 0.5 + 1.4, dB.Y, (dA.Z + dB.Z) * 0.5)
		end
		local mp = bp + V(0.6, 0, 0)
		mkDeco(zf, "TikarSaung_" .. idx, V(6.4, 0.06, 5.6), CF(mp + V(0, 0.03, 0)), COL_PANDAN, M.Fabric)
		mkDeco(zf, "LisTikarSaung_" .. idx, V(6.5, 0.04, 0.22), CF(mp + V(0, 0.05, 2.75)), COL_EMERALD, M.Fabric)
		mkThermos(zf, mp + V(-1.4, 0.06, -1.2), COL_GREEN)
		mkDeco(zf, "Kendi_" .. idx, V(0.75, 0.82, 0.75), CF(mp + V(-2.2, 0.45, 0.4)), C3(168, 92, 54), M.Concrete, 0, Enum.PartType.Ball)
		mkCyl(zf, "LeherKendi_" .. idx, 0.16, 0.35, CF(mp + V(-2.2, 0.96, 0.4)), C3(168, 92, 54), M.Concrete)
		mkDeco(zf, "BesekBekal_" .. idx, V(1.15, 0.62, 1.15), CF(mp + V(0.2, 0.37, -1.4)), COL_BAMBOO, M.WoodPlanks)
		mkCyl(zf, "Caping1_" .. idx, 0.95, 0.14, CF(mp + V(1.8, 0.14, -1.5)), COL_BAMBOO, M.WoodPlanks)
		mkCyl(zf, "Caping2_" .. idx, 0.62, 0.18, CF(mp + V(1.8, 0.28, -1.5)), C3(172, 138, 76), M.WoodPlanks)
		mkCyl(zf, "Caping3_" .. idx, 0.28, 0.20, CF(mp + V(1.8, 0.44, -1.5)), C3(154, 118, 62), M.WoodPlanks)
		mkBasket(zf, mp + V(2.2, 0.06, 1.6), C3(224, 198, 72), 0.42)
		addBulb(zf, "LenteraSaung_" .. idx, mp + V(0, 6.2, 0), 1.4, C3(255, 206, 126), 0.32, 14, COL_IRON)

		if sc.npc then
			addNpc(zf, sc.npc, if idx == 1 then "ibu_token" else "bapak_tagihan", mp + sc.off + V(0, 0.08, 0), mp + V(-6.0, 0.08, 0), "sit_lesehan", SK_D, if idx == 1 then C3(228, 126, 86) else C3(186, 214, 152), C3(58, 52, 46), { longSleeve = (idx == 1), hijab = if idx == 1 then C3(244, 224, 182) else nil, prop = "cup" })
		end
	end
	stats.zones += 1
end

root.Parent = env

-- Final Self-Verification Gate (includes R15 limb height >= 3.05 & HRP proximity <= 5.5 check!)
local badScr, badLgt, badAnc, badHum, badRigHeightCount = 0, 0, 0, 0, 0
local minRigH, maxLimbHrp = math.huge, 0
for _, d in ipairs(root:GetDescendants()) do
	if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
		badScr += 1; d:Destroy()
	elseif d:IsA("Light") and d.Brightness > 0.45 then
		badLgt += 1; d.Brightness = 0.42
	elseif d:IsA("BasePart") and not d.Anchored then
		badAnc += 1; d.Anchored = true
	elseif d:IsA("Humanoid") then
		if d.EvaluateStateMachine then badHum += 1; d.EvaluateStateMachine = false end
		local mdl = d.Parent
		if mdl and mdl:IsA("Model") then
			local hrp = mdl:FindFirstChild("HumanoidRootPart")
			local rMinY, rMaxY, maxDist = math.huge, -math.huge, 0
			for _, sub in ipairs(mdl:GetDescendants()) do
				if sub:IsA("BasePart") and LIMBS[sub.Name] then
					local a, b = partMinMax(sub)
					if a.Y < rMinY then rMinY = a.Y end
					if b.Y > rMaxY then rMaxY = b.Y end
					if hrp and hrp:IsA("BasePart") then
						local hDist = math.sqrt((sub.Position.X - hrp.Position.X) ^ 2 + (sub.Position.Z - hrp.Position.Z) ^ 2)
						if hDist > maxDist then maxDist = hDist end
					end
				end
			end
			local rigH = if rMinY < math.huge then (rMaxY - rMinY) else 0
			if rigH < minRigH then minRigH = rigH end
			if maxDist > maxLimbHrp then maxLimbHrp = maxDist end
			if rigH < 3.05 or maxDist > 5.5 then
				badRigHeightCount += 1
			end
		end
	end
end
stats.badRigHeightCount = badRigHeightCount
assert(badRigHeightCount == 0, string.format("[fix_03] R15 pose gate failed: badRigHeightCount=%d (minH=%.2f, maxLimbHrp=%.2f)", badRigHeightCount, minRigH, maxLimbHrp))

return string.format(
	"FIX_03_LIVELY_INTERIORS DONE: zones=%d, createdParts=%d, warmLights=%d (all<=0.42), posedR15=%d (badRigHeightCount=%d, minRigH=%.2f, maxLimbHrp=%.2f), oriented=[%s], hollowed=[%s], auditErr(scr=%d,lgt=%d,anc=%d,hum=%d).",
	stats.zones, stats.parts, stats.lights, stats.npcs, badRigHeightCount,
	if minRigH < math.huge then minRigH else 0, maxLimbHrp,
	table.concat(stats.oriented, ", "), table.concat(stats.hollowed, ", "),
	badScr, badLgt, badAnc, badHum
)
