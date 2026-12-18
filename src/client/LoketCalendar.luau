--!strict
-- Kertas kalender, jarum dan spanduk digambar lokal pada properti asli.
local Shared = game:GetService("ReplicatedStorage").Shared
local Calendar = require(Shared.Calendar)
local Module = {}
local green = Color3.fromHex("085B44")
local cream = Color3.fromHex("FFF9E7")
local yellow = Color3.fromHex("FFD248")
local ink = Color3.fromHex("173E36")
local brick = Color3.fromHex("BE3524")
local clocks: {[BasePart]: {BasePart}} = {}
local calendars: {[BasePart]: SurfaceGui} = {}

local function paper(part: BasePart, w: number, h: number)
	local old = part:FindFirstChild("Cetakan")
	if old then old:Destroy() end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Cetakan"
	gui.CanvasSize = Vector2.new(w,h)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = .22
	gui.MaxDistance = 95
	gui.Parent = part
	return gui
end

local function box(gui: Instance, text: string, x:number,y:number,w:number,h:number, size:number, color:Color3, fill:Color3?)
	local item = Instance.new("TextLabel")
	item.Size = UDim2.fromOffset(w,h)
	item.Position = UDim2.fromOffset(x,y)
	item.Text, item.TextColor3, item.TextSize = text,color,size
	item.Font = Enum.Font.BuilderSansExtraBold
	item.AutoLocalize = false
	item.BackgroundTransparency = if fill then 0 else 1
	item.BackgroundColor3 = fill or cream
	item.BorderSizePixel = 0
	item.Parent = gui
	return item
end

local function printMonth(page: SurfaceGui)
	local date = Calendar.at(workspace:GetServerTimeNow())
	page:ClearAllChildren()
	box(page,"",0,0,380,440,1,ink,cream)
	box(page,"LOKET    /    KAMPUNG HARAPAN",0,0,380,35,18,cream,green)
	box(page,string.upper(Calendar.months[date.month]),8,40,242,54,35,ink)
	box(page,tostring(date.year),255,44,110,46,30,ink,yellow)
	for i,day in {"SEN","SEL","RAB","KAM","JUM","SAB","MIN"} do
		box(page,day,8+(i-1)*52,104,51,34,18,cream,if i==7 then brick else green)
	end
	local height = math.floor(244 / math.ceil((date.count+date.first-1)/7))
	for i=1,date.count do
		local slot=i+date.first-2
		local color=if slot%7==6 then brick else ink
		local cell=box(page,tostring(i),10+slot%7*52,144+math.floor(slot/7)*height,47,height-3,27,
			if i==date.day then cream else color,if i==date.day then brick else nil)
		if i==date.day then
			cell.Name="HariIni"
			Instance.new("UICorner",cell).CornerRadius=UDim.new(.5,0)
		end
	end
	box(page,string.upper(Calendar.days[date.weekday]).."   /   "..date.key.."   WIB",0,395,380,45,20,ink,yellow)
end

local function banner(part: BasePart)
	local gui=paper(part,1320,147)
	box(gui,"",0,0,1320,147,1,green,yellow)
	local newShop = part:GetAttribute("HariPertama")
	box(gui,if newShop then "BARU" else "LOKET",23,14,224,54,42,cream,brick)
	box(gui,if newShop then "BUKA" else "WARGA",23,68,224,65,58,cream,brick)
	box(gui,"BAYAR TAGIHAN DI SINI",251,9,1049,75,67,green)
	box(gui,"TOKEN LISTRIK     /     PULSA     /     AIR     /     IURAN",266,87,1035,45,33,cream,green)
	for _,x in {7,1306} do
		for _,y in {7,133} do
			local stud=box(gui,"",x,y,7,7,1,ink,ink)
			Instance.new("UICorner",stud).CornerRadius=UDim.new(.5,0)
		end
	end
end

local function updateClock(dial: BasePart, hands: {BasePart})
	local hour = workspace:GetAttribute("KampungClockTime") or game.Lighting.ClockTime
	-- Bidang depan jam pada sumbu -Z lokal meja. Pivot model lama jauh dari pelat.
	local basis = CFrame.fromMatrix(dial.Position, -dial.CFrame.RightVector, -dial.CFrame.ZVector)
	for i,hand in hands do
		local turns = if i==1 then hour/12 else hour
		hand.CFrame = basis * CFrame.new(0,0,-.32-i*.025) * CFrame.Angles(0,0,turns*math.pi*2)
			* CFrame.new(0,hand.Size.Y*.42,0)
	end
end

local function connectDial(dial: BasePart)
	if clocks[dial] then return end
	local hands = {}
	for i=1,2 do
		local hand = Instance.new("Part")
		hand.Name = if i==1 then "JarumJam" else "JarumMenit"
		hand.Size = if i==1 then Vector3.new(.112,.74,.025) else Vector3.new(.068,1.14,.025)
		hand.Color = if i==1 then ink else brick
		hand.Anchored, hand.CanCollide, hand.CanQuery, hand.CanTouch = true,false,false,false
		hand.CastShadow = false
		hand.Parent = dial
		table.insert(hands,hand)
	end
	clocks[dial] = hands
	updateClock(dial,hands)
end

local function watch(item: Instance)
	if item.Name=="KalenderWarga2026" and item:IsA("BasePart") then
		local page = paper(item,380,440)
		calendars[item]=page
		printMonth(page)
	elseif item:IsA("SurfaceGui") and item.Name=="SurfaceGui" and item.Parent and item.Parent.Name=="KalenderWarga2026" then
		item.Enabled=false
	elseif item.Name=="SpandukWarga" and item:IsA("BasePart") then
		banner(item)
	elseif item:IsA("BasePart") and item:FindFirstAncestor("JamDindingLoket") then
		if item:IsA("MeshPart") and item.Transparency == 0 then
			connectDial(item)
		elseif item.Name=="Part" and item.Size.X>.45 then
			item.LocalTransparencyModifier=1
		end
	end
end

function Module.init()
	local plots=workspace:WaitForChild("Plots")
	for _,v in plots:GetDescendants() do watch(v) end
	plots.DescendantAdded:Connect(watch)
	plots.DescendantRemoving:Connect(function(v)
		if v:IsA("BasePart") then
			if calendars[v] then calendars[v]:Destroy() calendars[v]=nil end
			if clocks[v] then
				for _,hand in clocks[v] do hand:Destroy() end
				clocks[v]=nil
			end
		end
	end)
	workspace:GetAttributeChangedSignal("KampungDate"):Connect(function()
		for _,page in calendars do printMonth(page) end
	end)
	workspace:GetAttributeChangedSignal("KampungClockTime"):Connect(function()
		for dial,hands in clocks do updateClock(dial,hands) end
	end)
end
return Module
