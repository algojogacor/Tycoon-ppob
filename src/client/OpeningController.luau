--!strict
-- Kedua warga khusus pemain ini. Ketika undangan diterima, rig antrean
-- mengambil alih tepat di titik tunggu Bu Sari pada trotoar mulut gang.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Config = require(Storage.Shared.Config.OpeningConfig)
local ClientState = require(script.Parent.ClientState)
local HUD = require(script.Parent.UI.HUDController)
local OpeningController = {}
local player = Players.LocalPlayer

local function resident(rig: string, pos: Vector3, facing: Vector3): Model?
	local assets = Storage:FindFirstChild("Assets")
	local customers = assets and assets:FindFirstChild("Customers")
	local original = customers and customers:FindFirstChild(rig)
	if not original or not original:IsA("Model") then return nil end
	local model = original:Clone()
	model.Name = "Tetangga_"..rig
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.EvaluateStateMachine = false
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
			item.Anchored = item.Name == "HumanoidRootPart"
		elseif item:IsA("BillboardGui") or item:IsA("BaseScript") then
			item:Destroy()
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and hum then
		local h = root.Size.Y*.5 + hum.HipHeight
		pos += Vector3.yAxis * (h - (if rig=="ibu_token" then 3.02 else 3))
	end
	model:PivotTo(CFrame.lookAt(pos, pos+facing))
	model.Parent = workspace
	model:AddTag("WargaPembuka")
	return model
end

function OpeningController.init()
	local action = Storage.Remotes:WaitForChild("RequestOpeningStep") :: RemoteEvent
	local anchor = Instance.new("Part")
	anchor.Name = "TujuanPembuka"
	anchor.Transparency = 1
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Size = Vector3.one * 0.1
	anchor.Parent = workspace

	local pin = Instance.new("BillboardGui")
	pin.Name = "PetunjukGang"
	pin.Size = UDim2.fromOffset(142, 36)
	pin.StudsOffsetWorldSpace = Vector3.yAxis * 4
	pin.AlwaysOnTop = true
	pin.LightInfluence = 0
	pin.Enabled = false
	pin.Parent = anchor
	local pointer = Instance.new("Frame")
	pointer.Size = UDim2.fromOffset(11,11)
	pointer.Position = UDim2.new(.5,-5,0,22)
	pointer.Rotation = 45
	pointer.BorderSizePixel = 0
	pointer.BackgroundColor3 = Color3.fromHex("FFCA43")
	pointer.Parent = pin
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1,0,0,27)
	label.BackgroundColor3 = pointer.BackgroundColor3
	label.TextColor3 = Color3.fromHex("083E34")
	label.Font = Enum.Font.BuilderSansExtraBold
	label.TextSize = 15
	label.Parent = pin
	Instance.new("UICorner",label).CornerRadius = UDim.new(0,6)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SapaWarga"
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.ClickablePrompt = true
	prompt.Enabled = false
	prompt.Parent = anchor
	local step = 0
	local visitor: Model? = nil
	local neighbour: Model? = nil
	local lastPos: Vector3? = nil
	local handedOff = false
	-- OpeningStep and CustomerSpawned can arrive in either order. Keep Bu
	-- Sari at the gate until her walking model exists on this client.
	local function handoffIfReady()
		if not visitor or handedOff then return end
		local plot = ClientState.getMyPlotIndex()
		local pool = workspace:FindFirstChild("ClientCustomerPool")
		if not plot or not pool then return end
		for _, customer in ClientState.getAllCustomers() do
			if customer.plotIndex == plot and customer.displayName == Config.visitor
				and customer.archetypeId == "ibu_token" and pool:FindFirstChild("NPC_"..customer.id) then
				handedOff = true
				visitor:Destroy()
				visitor = nil
				return
			end
		end
	end
	local function refresh()
		step = player:GetAttribute("OpeningStep") or 0
		local target = player:GetAttribute("OpeningTarget")
		local visitorPos = player:GetAttribute("OpeningVisitor")
		local neighbourPos = player:GetAttribute("OpeningNeighbour")
		local face = player:GetAttribute("OpeningFacing") or -Vector3.zAxis
		if lastPos ~= visitorPos then
			if visitor then visitor:Destroy() visitor = nil end
			if neighbour then neighbour:Destroy() neighbour = nil end
			lastPos = visitorPos
			handedOff = false
		end
		if visitorPos and step > 0 and step < 4 and not visitor and not handedOff then
			visitor = resident("ibu_token",visitorPos,face)
		elseif visitor and step == 0 then
			visitor:Destroy()
			visitor = nil
		elseif step >= 4 then
			handoffIfReady()
		end
		if neighbourPos and not neighbour then
			neighbour = resident("warga_ronda",neighbourPos,(face+face:Cross(Vector3.yAxis)*-1.6).Unit)
		end
		local spec = Config.steps[step]
		if not spec or not target then
			pin.Enabled, prompt.Enabled = false, false
			return
		end
		anchor.Position = target
		label.Text = spec.label
		if step < 4 then
			prompt.ObjectText = spec.object or ""
			prompt.ActionText = spec.verb or ""
		end
		pin.Enabled = true
		prompt.Enabled = step < 4
	end
	prompt.Triggered:Connect(function()
		if step > 0 and step < 4 then action:FireServer(step) end
	end)
	for _,field in {"OpeningStep","OpeningTarget","OpeningVisitor","OpeningNeighbour","OpeningFacing"} do
		player:GetAttributeChangedSignal(field):Connect(refresh)
	end
	ClientState.onCustomerChanged(function(_, customer)
		if visitor and customer and customer.displayName == Config.visitor then handoffIfReady() end
	end)
	refresh()
	task.spawn(function()
		while anchor.Parent do
			task.wait(.2)
			if step > 0 then
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				local cineOn = player:GetAttribute("StoryCinematicActive") == true
				local visible = not cineOn and not HUD.isAnyModalOpen() and not ClientState.getState().restMode
				local near = root and root:IsA("BasePart") and (root.Position-anchor.Position).Magnitude < 9
				pin.Enabled = visible and not near
				prompt.Enabled = visible and step < 4
			end
		end
	end)
end
return OpeningController
