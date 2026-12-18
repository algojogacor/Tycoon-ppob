--!strict
-- Payung.luau
-- Payung warga saat hujan: 100% Anchored = true di luar Model Humanoid (0 rigid body fisika,
-- 0 WeldConstraint, 0 invalidasi assembly Humanoid), digerakkan serentak lewat BulkMoveTo di PreRender.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Payung = {}

local PALETTE = {
	Color3.fromRGB(12, 119, 96),
	Color3.fromRGB(176, 55, 40),
	Color3.fromRGB(31, 88, 143),
	Color3.fromRGB(234, 158, 34),
}
local PIPING = Color3.fromRGB(255, 222, 152)
local METAL = Color3.fromRGB(85, 80, 70)
local GRIP = Color3.fromRGB(101, 55, 35)

local HAND_TILT = CFrame.Angles(math.rad(-80 + 14), 0, math.rad(16))
local SHAFT_ROT = CFrame.Angles(0, 0, math.pi * 2 * 0.25)
local OPEN_DURATION = 0.30

type PieceEntry = {
	part: Part,
	mesh: SpecialMesh,
	localCf: CFrame,
	targetScale: Vector3,
	isDome: boolean,
}

type ActiveUmbrella = {
	model: Model,
	hand: BasePart,
	rig: Instance?,
	scale: number,
	bornAt: number,
	opened: boolean,
	hidden: boolean,
	lastHandCf: CFrame,
	pieces: { PieceEntry },
}

local activeList: { ActiveUmbrella } = {}
local byModel: { [Model]: ActiveUmbrella } = {}
local stepperConn: RBXScriptConnection? = nil
local movePartsBuf: { BasePart } = {}
local moveCfsBuf: { CFrame } = {}
local fxContainer: Folder? = nil

local function getContainer(): Folder
	local cur = fxContainer
	if cur and cur.Parent == Workspace then
		return cur
	end
	local found = Workspace:FindFirstChild("EfekJalanBasah")
	if found and found:IsA("Folder") then
		fxContainer = found
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = "EfekJalanBasah"
	folder.Parent = Workspace
	fxContainer = folder
	return folder
end

local function removeEntryAt(idx: number)
	local entry = activeList[idx]
	if not entry then
		return
	end
	byModel[entry.model] = nil
	local n = #activeList
	activeList[idx] = activeList[n]
	activeList[n] = nil
end

local function stepAllUmbrellas()
	if #activeList == 0 then
		if stepperConn then
			stepperConn:Disconnect()
			stepperConn = nil
		end
		return
	end

	local now = os.clock()
	local moveCount = 0
	table.clear(movePartsBuf)
	table.clear(moveCfsBuf)

	local idx = 1
	while idx <= #activeList do
		local entry = activeList[idx]
		local model = entry.model
		local hand = entry.hand
		if not model.Parent or not hand.Parent or not hand:IsDescendantOf(Workspace) then
			if model.Parent then
				model:Destroy()
			end
			removeEntryAt(idx)
			continue
		end

		local rig = entry.rig
		local shouldHide = hand.LocalTransparencyModifier >= 0.95
			or (rig ~= nil and rig:GetAttribute("SedangMampir") == true)
		if shouldHide ~= entry.hidden then
			entry.hidden = shouldHide
			local alpha = if shouldHide then 1 else 0
			for _, pc in ipairs(entry.pieces) do
				pc.part.Transparency = alpha
			end
		end

		if not shouldHide then
			local openProgress = 1.0
			if not entry.opened then
				local u = math.clamp((now - entry.bornAt) / OPEN_DURATION, 0, 1)
				openProgress = 1 - (1 - u) * (1 - u)
				if u >= 1 then
					entry.opened = true
				end
				for _, pc in ipairs(entry.pieces) do
					if pc.isDome then
						local ts = pc.targetScale
						local rScale = 0.18 + 0.82 * openProgress
						pc.mesh.Scale = Vector3.new(ts.X * rScale, ts.Y, ts.Z * rScale)
					end
				end
			end

			local hCf = hand.CFrame
			local prevCf = entry.lastHandCf
			local dPos = hCf.Position - prevCf.Position
			local moved = (dPos.X * dPos.X + dPos.Y * dPos.Y + dPos.Z * dPos.Z) > 0.00008
				or hCf.LookVector:Dot(prevCf.LookVector) < 0.9997
				or hCf.UpVector:Dot(prevCf.UpVector) < 0.9997
			if moved then
				entry.lastHandCf = hCf
				local axis = hCf * HAND_TILT
				for _, pc in ipairs(entry.pieces) do
					moveCount += 1
					movePartsBuf[moveCount] = pc.part
					moveCfsBuf[moveCount] = axis * pc.localCf
				end
			end
		end

		idx += 1
	end

	if moveCount > 0 then
		Workspace:BulkMoveTo(movePartsBuf, moveCfsBuf, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function ensureStepper()
	if not stepperConn then
		stepperConn = RunService.PreRender:Connect(stepAllUmbrellas)
	end
end

function Payung.make(hand: BasePart, height: number, seed: number): Model
	local scale = math.clamp(height / 3.05, 0.82, 1.3)
	local model = Instance.new("Model")
	model.Name = "PayungGang"
	local color = PALETTE[1 + seed % #PALETTE]
	local axis = hand.CFrame * HAND_TILT
	local pieces: { PieceEntry } = {}

	local function addPiece(
		name: string,
		meshType: Enum.MeshType,
		size: Vector3,
		localOffset: CFrame,
		tint: Color3,
		material: Enum.Material,
		isDome: boolean
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Block
		p.Material = material
		p.Color = tint
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Massless = true

		local placedLocal = CFrame.new(localOffset.Position * scale) * localOffset.Rotation
		p.CFrame = axis * placedLocal

		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = meshType
		local fullScale = (size * scale) / 0.2
		if isDome then
			mesh.Scale = Vector3.new(fullScale.X * 0.18, fullScale.Y, fullScale.Z * 0.18)
		else
			mesh.Scale = fullScale
		end
		mesh.Parent = p
		p.Parent = model

		table.insert(pieces, {
			part = p,
			mesh = mesh,
			localCf = placedLocal,
			targetScale = fullScale,
			isDome = isDome,
		})
	end

	-- 5 part Anchored ringan (menggantikan 14 part unanchored + 14 WeldConstraint + 10 TweenService):
	addPiece("Gagang", Enum.MeshType.Cylinder, Vector3.new(0.84, 0.15, 0.15), CFrame.new(0, -0.08, 0) * SHAFT_ROT, GRIP, Enum.Material.Wood, false)
	addPiece("Tiang", Enum.MeshType.Cylinder, Vector3.new(4.12, 0.068, 0.068), CFrame.new(0, 2.25, 0) * SHAFT_ROT, METAL, Enum.Material.Metal, false)
	addPiece("Kain", Enum.MeshType.Sphere, Vector3.new(4.64, 1.06, 4.64), CFrame.new(0, 3.60, 0), color, Enum.Material.Fabric, true)
	addPiece("Lis", Enum.MeshType.Sphere, Vector3.new(4.74, 0.25, 4.74), CFrame.new(0, 3.47, 0), PIPING, Enum.Material.Fabric, true)
	addPiece("Puncak", Enum.MeshType.Sphere, Vector3.new(0.24, 0.22, 0.24), CFrame.new(0, 4.16, 0), PIPING, Enum.Material.Metal, false)

	model.Parent = getContainer()

	local entry: ActiveUmbrella = {
		model = model,
		hand = hand,
		rig = hand.Parent,
		scale = scale,
		bornAt = os.clock(),
		opened = false,
		hidden = false,
		lastHandCf = hand.CFrame,
		pieces = pieces,
	}
	table.insert(activeList, entry)
	byModel[model] = entry

	model.Destroying:Connect(function()
		local tracked = byModel[model]
		if not tracked then
			return
		end
		for i = 1, #activeList do
			if activeList[i] == tracked then
				removeEntryAt(i)
				break
			end
		end
	end)

	ensureStepper()
	return model
end

return Payung
