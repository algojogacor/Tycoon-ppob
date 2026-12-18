--!strict
-- tools/prepublish_audit/fix_03_p1.luau (Chunk 1/4 of fix_03_lively_interiors.luau, stateless Edit-mode safe)
-- Stages slice [0..26450] into ServerStorage._AuditStage_03.

local ServerStorage = game:GetService("ServerStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")

local STAGE_NAME = "_AuditStage_03"

local function getOrCreateStage(reset: boolean): ModuleScript
	local existing = ServerStorage:FindFirstChild(STAGE_NAME)
	if reset and existing then
		existing:Destroy()
		existing = nil
	end
	if existing and existing:IsA("ModuleScript") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local mod = Instance.new("ModuleScript")
	mod.Name = STAGE_NAME
	mod.Parent = ServerStorage
	return mod
end

local function writeSlice(mod: ModuleScript, offset: number, slice: string): number
	local finalLen = 0
	local ok, err = pcall(function()
		ScriptEditorService:UpdateSourceAsync(mod, function(old: string)
			if offset == 0 then
				finalLen = #slice
				return slice
			end
			assert(#old == offset, string.format("Out-of-order chunk on %s: expected offset %d, got %d", STAGE_NAME, offset, #old))
			local nextSrc = old .. slice
			finalLen = #nextSrc
			return nextSrc
		end)
	end)
	if not ok then
		local anyMod: any = mod
		local curSrc = anyMod.Source :: string
		if offset == 0 then
			anyMod.Source = slice
			finalLen = #slice
		else
			assert(#curSrc == offset, string.format("Out-of-order fallback on %s: expected %d, got %d (%s)", STAGE_NAME, offset, #curSrc, tostring(err)))
			local nextSrc = curSrc .. slice
			anyMod.Source = nextSrc
			finalLen = #nextSrc
		end
	end
	return finalLen
end

local mod = getOrCreateStage(true)
local written = writeSlice(mod, 0, [======[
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
]======])
return string.format("FIX_03_P1_STAGED: %d/90860 bytes -> run fix_03_p2.luau next", written)
