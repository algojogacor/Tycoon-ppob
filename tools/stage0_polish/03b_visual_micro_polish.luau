-- tools/stage0_polish/03b_visual_micro_polish.luau
-- Stage 0 Visual Critique Micro-Polish (based on honest inspection of Edit previews A/B/C):
-- 1. Remove the 4 old stranded-in-grass bicycles (SepedaKeranjang_10..13) that clipped our new front yard fences
--    (every residential yard already has its own neatly parked scooter/bicycle!).
-- 2. Upgrade PohonPisangHalaman inside PolishingGangWarga with scaled (0.45x) verified Creator Store
--    Pokok Pishang MeshPart clumps from PepohonanKampung.PohonPisang_1 (0-script, ultra organic tropical foliage!).
-- 3. Polish spbu_umum forecourt framing: add red-cream brick perimeter curb, corner flower planters,
--    and a tall generic red-cream Price Totem ("HARGA BBM UMUM • BUKA 24 JAM") so no bare grass flanks the forecourt!
-- 4. Give ExchangePoints attendants crisp solid-color Indonesian uniforms (remove dark plaid Shirt overlay on SPBU/Minimarket/Bank
--    attendants so their red-cream / emerald-gold uniforms pop cleanly!).

local Workspace = game:GetService("Workspace")

local mapFolder = Workspace:FindFirstChild("Map")
assert(mapFolder, "Workspace.Map missing")
local env = mapFolder:FindFirstChild("Environment")
local properti = env and env:FindFirstChild("PropertiHidup")
local trees = env and env:FindFirstChild("PepohonanKampung")
local polish = env and env:FindFirstChild("PolishingGangWarga")
local exchangePoints = mapFolder:FindFirstChild("ExchangePoints")

local fixedBikes, upgradedBananas, polishedAttendants = 0, 0, 0

-- 1) Remove old stranded gang bicycles clipping new front-yard fences
if properti then
	for _, nm in ipairs({ "SepedaKeranjang_10", "SepedaKeranjang_11", "SepedaKeranjang_12", "SepedaKeranjang_13" }) do
		local b = properti:FindFirstChild(nm)
		if b then
			b:Destroy()
			fixedBikes += 1
		end
	end
end

-- 2) Upgrade yard banana plants with 0.45x verified Creator Store Pokok Pishang MeshPart!
local csBananaTpl = trees and trees:FindFirstChild("PohonPisang_1")
if polish and csBananaTpl and csBananaTpl:IsA("Model") then
	local targets = {}
	for _, d in ipairs(polish:GetDescendants()) do
		if d:IsA("Model") and d.Name == "PohonPisangHalaman" then
			table.insert(targets, d)
		end
	end
	for idx, oldB in ipairs(targets) do
		local parent = oldB.Parent
		local cf, sz = oldB:GetBoundingBox()
		local basePos = Vector3.new(cf.Position.X, cf.Position.Y - sz.Y * 0.5, cf.Position.Z)
		local clone = csBananaTpl:Clone()
		clone.Name = "PohonPisangHalaman"
		clone:ScaleTo(0.46)
		clone:PivotTo(CFrame.Angles(0, math.rad((idx * 53) % 360), 0))
		local ccf, csz = clone:GetBoundingBox()
		local cBot = Vector3.new(ccf.Position.X, ccf.Position.Y - csz.Y * 0.5, ccf.Position.Z)
		clone:PivotTo(clone:GetPivot() + (basePos - cBot))
		for _, p in ipairs(clone:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
			elseif p:IsA("LuaSourceContainer") then
				p:Destroy()
			end
		end
		oldB:Destroy()
		clone.Parent = parent
		upgradedBananas += 1
		if upgradedBananas % 10 == 0 then
			task.wait()
		end
	end
end

-- 3) Polish spbu_umum framing: add perimeter red-cream curb, corner planters & tall generic Price Totem!
local spbu = exchangePoints and exchangePoints:FindFirstChild("spbu_umum")
if spbu and spbu:IsA("Model") then
	local oldPolishSpbu = spbu:FindFirstChild("Stage0_SPBUPolish")
	if oldPolishSpbu then oldPolishSpbu:Destroy() end
	local sf = Instance.new("Folder")
	sf.Name = "Stage0_SPBUPolish"
	local cf = CFrame.new(35.0, 0.22, -116.0) * CFrame.Angles(0, math.rad(90), 0)

	local function mp(nm: string, sz: Vector3, lcf: CFrame, col: Color3, mat: Enum.Material, collide: boolean)
		local p = Instance.new("Part")
		p.Name = nm
		p.Size = sz
		p.CFrame = cf * lcf
		p.Color = col
		p.Material = mat
		p.Anchored = true
		p.CanCollide = collide
		p.CanQuery = collide
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = sf
		return p
	end

	local COL_RED = Color3.fromRGB(196, 46, 42)
	local COL_CREAM = Color3.fromRGB(246, 238, 220)

	-- Side & rear red-cream perimeter curb walls + lush side planters framing the forecourt!
	mp("PagarSPBU_Kiri", Vector3.new(0.65, 2.0, 28.0), CFrame.new(-15.7, 1.15, 0), COL_CREAM, Enum.Material.Concrete, true)
	mp("TopiSPBU_Kiri", Vector3.new(0.85, 0.35, 28.2), CFrame.new(-15.7, 2.25, 0), COL_RED, Enum.Material.Concrete, false)
	mp("PagarSPBU_Kanan", Vector3.new(0.65, 2.0, 28.0), CFrame.new(15.7, 1.15, 0), COL_CREAM, Enum.Material.Concrete, true)
	mp("TopiSPBU_Kanan", Vector3.new(0.85, 0.35, 28.2), CFrame.new(15.7, 2.25, 0), COL_RED, Enum.Material.Concrete, false)
	mp("PagarSPBU_Belakang", Vector3.new(32.0, 2.4, 0.65), CFrame.new(0, 1.35, 13.7), COL_CREAM, Enum.Material.Concrete, true)
	mp("TopiSPBU_Belakang", Vector3.new(32.2, 0.35, 0.85), CFrame.new(0, 2.65, 13.7), COL_RED, Enum.Material.Concrete, false)

	-- Corner brick planter beds with lush shrubs flanking the driveway entrance
	for idx, sx in ipairs({ -12.6, 12.6 }) do
		mp("PlanterSPBU_" .. idx, Vector3.new(5.6, 0.85, 2.4), CFrame.new(sx, 0.56, -14.8), Color3.fromRGB(182, 98, 68), Enum.Material.Brick, false)
		local bush = mp("SemakSPBU_" .. idx, Vector3.new(4.8, 1.5, 1.8), CFrame.new(sx, 1.48, -14.8), Color3.fromRGB(62, 142, 54), Enum.Material.Grass, false)
		Instance.new("SpecialMesh", bush).MeshType = Enum.MeshType.Sphere
	end

	-- Iconic Generic Red-Cream Roadside Price Totem Sign (left corner facing boulevard!)
	mp("TotemBase", Vector3.new(2.2, 0.55, 1.6), CFrame.new(-13.8, 0.42, -11.4), Color3.fromRGB(162, 158, 152), Enum.Material.Concrete, true)
	mp("TotemPillar", Vector3.new(1.2, 14.5, 0.85), CFrame.new(-13.8, 7.6, -11.4), COL_CREAM, Enum.Material.Metal, true)
	local totemFace = mp("TotemPanel", Vector3.new(3.8, 7.2, 0.96), CFrame.new(-13.8, 10.2, -11.4), COL_RED, Enum.Material.SmoothPlastic, false)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.Parent = totemFace
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = COL_RED
	bg.BorderSizePixel = 0
	bg.Parent = sg
	local st = Instance.new("UIStroke")
	st.Color = COL_CREAM
	st.Thickness = 5
	st.Parent = bg
	local t1 = Instance.new("TextLabel")
	t1.Size = UDim2.new(0.92, 0, 0.34, 0)
	t1.Position = UDim2.new(0.04, 0, 0.06, 0)
	t1.BackgroundTransparency = 1
	t1.Font = Enum.Font.GothamBlack
	t1.TextScaled = true
	t1.TextColor3 = Color3.fromRGB(255, 250, 232)
	t1.Text = "BBM UMUM\n24 JAM"
	t1.AutoLocalize = false
	t1.Parent = bg
	local t2 = Instance.new("TextLabel")
	t2.Size = UDim2.new(0.90, 0, 0.48, 0)
	t2.Position = UDim2.new(0.05, 0, 0.46, 0)
	t2.BackgroundColor3 = Color3.fromRGB(26, 40, 36)
	t2.BorderSizePixel = 0
	t2.Font = Enum.Font.Code
	t2.TextScaled = true
	t2.TextColor3 = Color3.fromRGB(134, 248, 162)
	t2.Text = "REG  10.000\nPRO  12.500\nTUKAR UANG\n   BUKA!"
	t2.AutoLocalize = false
	t2.Parent = bg

	sf.Parent = spbu
end

-- 4) Make ExchangePoint R15 attendants wear clean bright solid uniforms (no dark plaid Shirt tint artifact!)
if exchangePoints then
	local UNIFORM_STYLES = {
		{ ex = "spbu_umum",       rig = "Attendant_SPBU",         torso = Color3.fromRGB(214, 52, 46),  pants = Color3.fromRGB(54, 60, 68) },
		{ ex = "minimarket_lokal",rig = "Attendant_Minimarket",   torso = Color3.fromRGB(34, 158, 96),  pants = Color3.fromRGB(48, 56, 68) },
		{ ex = "pos_bank_lokal",  rig = "Attendant_BankLokal",    torso = Color3.fromRGB(26, 128, 82),  pants = Color3.fromRGB(42, 48, 58) },
	}
	for _, u in ipairs(UNIFORM_STYLES) do
		local exM = exchangePoints:FindFirstChild(u.ex)
		local rig = exM and exM:FindFirstChild(u.rig)
		if rig and rig:IsA("Model") then
			local sh = rig:FindFirstChildOfClass("Shirt")
			if sh then sh:Destroy() end
			local pt = rig:FindFirstChildOfClass("Pants")
			if pt then pt:Destroy() end
			local bc = rig:FindFirstChildOfClass("BodyColors")
			if bc then
				bc.TorsoColor3 = u.torso
				bc.LeftLegColor3 = u.pants
				bc.RightLegColor3 = u.pants
			end
			for _, nm in ipairs({ "UpperTorso", "LeftUpperArm", "RightUpperArm" }) do
				local p = rig:FindFirstChild(nm)
				if p and p:IsA("BasePart") then p.Color = u.torso end
			end
			for _, nm in ipairs({ "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" }) do
				local p = rig:FindFirstChild(nm)
				if p and p:IsA("BasePart") then p.Color = u.pants end
			end
			polishedAttendants += 1
		end
	end
end

return string.format(
	"03B_VISUAL_MICRO_POLISH DONE: fixedBikes=%d, upgradedBananas=%d (CreatorStore MeshPart 0.46x), spbuTotemAndPlanters=true, polishedAttendants=%d.",
	fixedBikes,
	upgradedBananas,
	polishedAttendants
)
