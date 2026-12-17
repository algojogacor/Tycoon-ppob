--!strict
-- PlotService.luau
-- Mengelola alokasi kavling pemain (mendukung 1 loket contoh v1.1 hingga 6 kavling),
-- spawn di Bundaran Tengah menghadap loket sendiri, pemasangan prefab upgrade,
-- ProximityPrompt belakang meja kasir, dan validasi posisi kasir 100% di server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local PlotService = {}

local MAX_PLOT_SLOTS = 6
local BUNDARAN_SPAWN_RADIUS = 19.5
local MAX_CASHIER_DIST_XZ = 8.8
local MIN_BEHIND_DESK_DEPTH = 1.6
local MAX_CASHIER_VERTICAL_DIFF = 6.5

local DEFAULT_GANG_NAMES: { [number]: string } = {
	[1] = "Gg. Masjid",
	[2] = "Gg. Kenanga",
	[3] = "Gg. Sawah",
	[4] = "Gg. Mawar",
	[5] = "Gg. Cempaka",
	[6] = "Gg. Melati",
}

local INVISIBLE_ANCHOR_NAMES: { [string]: boolean } = {
	CustomerSpot = true,
	EmployeeSpot = true,
	InteractPart = true,
	PCAnchor = true,
	PrinterAnchor = true,
	QRISAnchor = true,
	CashTrayAnchor = true,
	CollectPad = true,
	CashierPromptAnchor = true,
	OwnerSpawn = true,
	SpawnPoint = true,
	ExitPoint = true,
	RouterAnchor = true,
	SignSlot = true,
}

local STOREFRONT_SIGN_CONTAINERS: { [string]: boolean } = {
	ActiveSign = true,
	PapanNama = true,
	PapanNamaLoket = true,
	PapanNamaRuko = true,
	PapanNamaUtama = true,
	PapanUtama = true,
	FasciaSign = true,
	StorefrontSign = true,
	MainSign = true,
	PlangLoket = true,
}

local plotOwners: { [number]: Player } = {}
local playerToPlot: { [Player]: number } = {}
local plotCustomNames: { [number]: string } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local loggedMissingAssets: { [string]: boolean } = {}
local promptTriggeredCallback: ((Player, number) -> ())? = nil

local function getPlotsFolder(): Folder?
	local folder = Workspace:FindFirstChild("Plots")
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

function PlotService.getPlotModel(plotIndex: number): Model?
	local plotsFolder = getPlotsFolder()
	if not plotsFolder then
		return nil
	end
	local plot = plotsFolder:FindFirstChild("Plot_" .. tostring(plotIndex))
	if plot and plot:IsA("Model") then
		return plot
	end
	return nil
end

function PlotService.getPlayerPlotIndex(player: Player): number?
	return playerToPlot[player]
end

function PlotService.getPlotOwner(plotIndex: number): Player?
	return plotOwners[plotIndex]
end

function PlotService.getPlotGangName(plotIndex: number): string
	local plot = PlotService.getPlotModel(plotIndex)
	if plot then
		local rawGang = plot:GetAttribute("GangName")
		if typeof(rawGang) == "string" and rawGang ~= "" then
			return rawGang
		end
	end
	return DEFAULT_GANG_NAMES[plotIndex] or ("Gang #" .. tostring(plotIndex))
end

function PlotService.getPlotCustomLoketName(plotIndex: number): string
	return plotCustomNames[plotIndex] or ""
end

function PlotService.onCounterPromptTriggered(callback: (Player, number) -> ())
	promptTriggeredCallback = callback
end

local function getCounterFolder(plot: Model, counterIndex: number): Instance?
	local targetName = "Counter_" .. tostring(counterIndex)
	local counters = plot:FindFirstChild("Counters")
	if counters then
		local direct = counters:FindFirstChild(targetName)
		if direct then
			return direct
		end
	end
	local expansionZones = plot:FindFirstChild("ExpansionZones")
	if expansionZones then
		local inWing = expansionZones:FindFirstChild(targetName, true)
		if inWing then
			return inWing
		end
	end
	return nil
end

-- Validasi posisi server-authoritative: pemain WAJIB berdiri di belakang meja kasir loketnya sendiri.
-- Di luar loket, di jalan/bundaran, di depan meja (sisi pelanggan), atau di atap -> ditolak server.
function PlotService.isPlayerBehindOwnCounter(player: Player, counterIndex: number): (boolean, string?)
	local plotIndex = playerToPlot[player]
	if not plotIndex then
		return false, "Kamu belum memiliki loket."
	end
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return false, "Loket tidak ditemukan."
	end

	local character = player.Character
	if not character then
		return false, "Karakter belum siap."
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return false, "Karakter tidak aktif."
	end

	local counterFolder = getCounterFolder(plot, counterIndex)
	if not counterFolder then
		return false, "Meja kasir tidak ditemukan."
	end

	local employeeSpot = counterFolder:FindFirstChild("EmployeeSpot")
	local customerSpot = counterFolder:FindFirstChild("CustomerSpot")
	if not employeeSpot or not employeeSpot:IsA("BasePart") then
		return false, "Zona kasir belum terpasang."
	end

	local empPos = employeeSpot.Position
	local hrpPos = hrp.Position

	if math.abs(hrpPos.Y - empPos.Y) > MAX_CASHIER_VERTICAL_DIFF then
		return false, "Berdiri di lantai belakang meja kasir loketmu dulu untuk melayani!"
	end

	local dx = hrpPos.X - empPos.X
	local dz = hrpPos.Z - empPos.Z
	local distXZ = math.sqrt(dx * dx + dz * dz)
	if distXZ > MAX_CASHIER_DIST_XZ then
		return false, "Masuk ke belakang meja kasir loketmu dulu untuk melayani pelanggan!"
	end

	if customerSpot and customerSpot:IsA("BasePart") then
		local custPos = customerSpot.Position
		local planarToCashier = Vector3.new(empPos.X - custPos.X, 0, empPos.Z - custPos.Z)
		if planarToCashier.Magnitude > 0.1 then
			local dir = planarToCashier.Unit
			local deskMid = (empPos + custPos) * 0.5
			local rel = Vector3.new(hrpPos.X - deskMid.X, 0, hrpPos.Z - deskMid.Z)
			local signedDepth = rel:Dot(dir)
			if signedDepth < MIN_BEHIND_DESK_DEPTH then
				return false, "Melayani hanya bisa dari BELAKANG meja kasir loketmu, bukan dari sisi depan/luar!"
			end
		end
	end

	return true, nil
end

local function findAssetPrefab(category: string, preferredName: string, fallbackPrefix: string?, maxFallbackLevel: number?): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return nil
	end
	local catFolder = assets:FindFirstChild(category)
	if not catFolder then
		return nil
	end

	local exact = catFolder:FindFirstChild(preferredName)
	if exact and exact:IsA("Model") then
		return exact
	end

	if fallbackPrefix and maxFallbackLevel then
		for lv = maxFallbackLevel, 0, -1 do
			local candidate = catFolder:FindFirstChild(fallbackPrefix .. tostring(lv))
			if candidate and candidate:IsA("Model") then
				return candidate
			end
		end
	end

	local key = category .. "/" .. preferredName
	if not loggedMissingAssets[key] then
		loggedMissingAssets[key] = true
	end

	return nil
end

local TITLE_LABEL_NAMES: { [string]: boolean } = {
	Title = true,
	MainText = true,
	BrandTitle = true,
	SignTitle = true,
	NamaLoket = true,
	Header = true,
}

local SUBTITLE_LABEL_NAMES: { [string]: boolean } = {
	Subtitle = true,
	SubText = true,
	SignSubtitle = true,
	OwnerLabel = true,
	OwnerText = true,
	Tagline = true,
	Sub = true,
}

local function ensureSignRolesForGui(gui: Instance): { TextLabel }
	local labels: { TextLabel } = {}
	local needsClassification = false
	for _, desc in ipairs(gui:GetDescendants()) do
		if desc:IsA("TextLabel") then
			table.insert(labels, desc)
			if typeof(desc:GetAttribute("SignRole")) ~= "string" then
				needsClassification = true
			end
		end
	end

	if #labels == 0 or not needsClassification then
		return labels
	end

	if #labels == 1 then
		labels[1]:SetAttribute("SignRole", "title")
		return labels
	end

	local titleLabel: TextLabel? = nil
	local subtitleLabel: TextLabel? = nil

	for _, lbl in ipairs(labels) do
		local existingRole = lbl:GetAttribute("SignRole")
		if existingRole == "title" then
			titleLabel = lbl
		elseif existingRole == "subtitle" then
			subtitleLabel = lbl
		elseif TITLE_LABEL_NAMES[lbl.Name] and not titleLabel then
			titleLabel = lbl
		elseif SUBTITLE_LABEL_NAMES[lbl.Name] and not subtitleLabel then
			subtitleLabel = lbl
		end
	end

	if not titleLabel then
		for _, lbl in ipairs(labels) do
			if lbl ~= subtitleLabel then
				local up = string.upper(lbl.Text)
				if
					string.find(up, "KAVLING LOKET", 1, true)
					or string.find(up, "LOKET", 1, true)
					or string.find(up, "KIOS", 1, true)
					or string.find(up, "PPOB", 1, true)
				then
					titleLabel = lbl
					break
				end
			end
		end
	end

	local sortedByY = table.clone(labels)
	table.sort(sortedByY, function(a: TextLabel, b: TextLabel)
		local ay = a.Position.Y.Scale * 1000 + a.Position.Y.Offset
		local by = b.Position.Y.Scale * 1000 + b.Position.Y.Offset
		if math.abs(ay - by) > 0.001 then
			return ay < by
		end
		return a.Size.Y.Scale > b.Size.Y.Scale
	end)

	if not titleLabel then
		for _, lbl in ipairs(sortedByY) do
			if lbl ~= subtitleLabel then
				titleLabel = lbl
				break
			end
		end
	end

	if not subtitleLabel then
		for _, lbl in ipairs(sortedByY) do
			if lbl ~= titleLabel then
				local up = string.upper(lbl.Text)
				if
					string.find(up, "SIAP DIKLAIM", 1, true)
					or string.find(up, "PEMILIK", 1, true)
					or string.find(up, "RESMI", 1, true)
					or string.find(up, "PULSA", 1, true)
					or string.find(up, "TOKEN", 1, true)
				then
					subtitleLabel = lbl
					break
				end
			end
		end
	end

	if not subtitleLabel then
		for _, lbl in ipairs(sortedByY) do
			if lbl ~= titleLabel then
				subtitleLabel = lbl
				break
			end
		end
	end

	for _, lbl in ipairs(labels) do
		if lbl == titleLabel then
			lbl:SetAttribute("SignRole", "title")
		elseif lbl == subtitleLabel then
			lbl:SetAttribute("SignRole", "subtitle")
		else
			lbl:SetAttribute("SignRole", "ignore")
		end
	end

	return labels
end

local function applyTextToSignGui(gui: Instance, titleText: string, subtitleText: string)
	local labels = ensureSignRolesForGui(gui)
	for _, lbl in ipairs(labels) do
		local role = lbl:GetAttribute("SignRole")
		if role == "title" then
			lbl.AutoLocalize = false
			lbl.Text = titleText
		elseif role == "subtitle" then
			lbl.AutoLocalize = false
			lbl.Text = subtitleText
		end
	end
end

local function applyAccentAndTextToSignContainer(
	container: Instance,
	accent: any,
	tintParts: boolean,
	titleText: string,
	subtitleText: string,
	visitedGuis: { [Instance]: boolean }
)
	if container:IsA("SurfaceGui") or container:IsA("BillboardGui") then
		visitedGuis[container] = true
		applyTextToSignGui(container, titleText, subtitleText)
		return
	end

	if tintParts and container:IsA("BasePart") and typeof(accent) == "Color3" then
		if
			container.Material ~= Enum.Material.Wood
			and container.Material ~= Enum.Material.WoodPlanks
			and container.Material ~= Enum.Material.Metal
		then
			container.Color = accent
		end
	end

	for _, d in ipairs(container:GetDescendants()) do
		if tintParts and d:IsA("BasePart") and typeof(accent) == "Color3" then
			if d.Material ~= Enum.Material.Wood and d.Material ~= Enum.Material.WoodPlanks and d.Material ~= Enum.Material.Metal then
				d.Color = accent
			end
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			visitedGuis[d] = true
			applyTextToSignGui(d, titleText, subtitleText)
		end
	end
end

local function isStorefrontFasciaGui(plot: Model, gui: Instance): boolean
	local cur: Instance? = gui.Parent
	while cur and cur ~= plot do
		if STOREFRONT_SIGN_CONTAINERS[cur.Name] then
			return true
		end
		cur = cur.Parent
	end

	for _, desc in ipairs(gui:GetDescendants()) do
		if desc:IsA("TextLabel") then
			if typeof(desc:GetAttribute("SignRole")) == "string" then
				return true
			end
			local up = string.upper(desc.Text)
			if
				string.find(up, "KAVLING LOKET KOSONG", 1, true)
				or string.find(up, "LOKET BARU •", 1, true)
				or string.find(up, "SIAP DIKLAIM PEMAIN BARU", 1, true)
			then
				return true
			end
		end
	end
	return false
end

function PlotService.refreshPlotSignage(plotIndex: number)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end

	local gangName = PlotService.getPlotGangName(plotIndex)
	local gangUpper = string.upper(gangName)
	local customName = plotCustomNames[plotIndex] or ""
	local accent = plot:GetAttribute("AccentColor")

	local owner = plotOwners[plotIndex]
	local ownerIdAttr = plot:GetAttribute("OwnerUserId")
	if not owner and typeof(ownerIdAttr) == "number" and ownerIdAttr > 0 then
		owner = Players:GetPlayerByUserId(ownerIdAttr)
	end
	local isClaimed = (owner ~= nil) and (typeof(ownerIdAttr) ~= "number" or ownerIdAttr > 0)

	local activeSignTitle: string
	local papanKasirTitle: string
	local subtitle: string

	if not isClaimed then
		activeSignTitle = "KAVLING LOKET KOSONG • " .. gangUpper
		papanKasirTitle = activeSignTitle
		subtitle = "Siap Diklaim Pemain Baru"
	elseif customName == "" then
		local ownerDisplay = (owner :: Player).DisplayName
		activeSignTitle = "LOKET BARU • " .. gangUpper
		papanKasirTitle = activeSignTitle
		subtitle = "Pemilik: " .. ownerDisplay .. " (Pilih Nama Loket!)"
	else
		local ownerDisplay = (owner :: Player).DisplayName
		local customUpper = string.upper(customName)
		activeSignTitle = customUpper .. " • " .. gangUpper
		papanKasirTitle = customUpper
		subtitle = "Agen Resmi: " .. ownerDisplay
	end

	plot:SetAttribute("BrandTitle", activeSignTitle)

	local expansionZones = plot:FindFirstChild("ExpansionZones")
	local visitedGuis: { [Instance]: boolean } = {}

	-- 1. Papan Depan Kasir (preserve plot AccentColor; tampilkan customName murni saat sudah dinamai)
	for _, desc in ipairs(plot:GetDescendants()) do
		if expansionZones and desc:IsDescendantOf(expansionZones) then
			continue
		end
		if desc.Name == "PapanDepanKasir" or desc.Name == "PapanKasir" or desc.Name == "DeskSign" then
			applyAccentAndTextToSignContainer(desc, accent, false, papanKasirTitle, subtitle, visitedGuis)
		end
	end

	-- 2. ActiveSign di VisualMounts.Sign (termasuk pewarnaan AccentColor plot)
	local visualMounts = plot:FindFirstChild("VisualMounts")
	local signMount = visualMounts and visualMounts:FindFirstChild("Sign")
	if signMount then
		for _, signChild in ipairs(signMount:GetChildren()) do
			applyAccentAndTextToSignContainer(signChild, accent, true, activeSignTitle, subtitle, visitedGuis)
		end
	end

	-- 3. Papan fasad utama ruko lainnya (bila dibangun langsung pada arsitektur plot di luar VisualMounts.Sign)
	for _, desc in ipairs(plot:GetDescendants()) do
		if visitedGuis[desc] then
			continue
		end
		if expansionZones and desc:IsDescendantOf(expansionZones) then
			continue
		end
		if (desc:IsA("SurfaceGui") or desc:IsA("BillboardGui")) and isStorefrontFasciaGui(plot, desc) then
			visitedGuis[desc] = true
			applyTextToSignGui(desc, activeSignTitle, subtitle)
		end
	end
end

function PlotService.setPlotCustomLoketName(plotIndex: number, customName: string)
	plotCustomNames[plotIndex] = customName
	local plot = PlotService.getPlotModel(plotIndex)
	if plot then
		plot:SetAttribute("CustomLoketName", customName)
	end
	PlotService.refreshPlotSignage(plotIndex)
end

local function mountModelAtCFrame(container: Instance, prefab: Model?, targetCFrame: CFrame, tagName: string): Model?
	local existing = container:FindFirstChild(tagName)
	if existing then
		existing:Destroy()
	end
	if not prefab then
		return nil
	end
	local clone = prefab:Clone()
	clone.Name = tagName
	clone:PivotTo(targetCFrame)
	clone.Parent = container
	return clone
end

local function ensureCounterPrompt(plot: Model, plotIndex: number, counterIndex: number): ProximityPrompt?
	local counterFolder = getCounterFolder(plot, counterIndex)
	if not counterFolder then
		return nil
	end

	-- Pasang prompt di sisi belakang meja kasir (dekat EmployeeSpot) agar tidak memancing klik dari luar meja
	local promptHost = counterFolder:FindFirstChild("CashierPromptAnchor") :: BasePart?
	if not promptHost then
		local empSpot = counterFolder:FindFirstChild("EmployeeSpot")
		local custSpot = counterFolder:FindFirstChild("CustomerSpot")
		if empSpot and empSpot:IsA("BasePart") then
			local anchor = Instance.new("Part")
			anchor.Name = "CashierPromptAnchor"
			anchor.Size = Vector3.new(1, 1, 1)
			anchor.Transparency = 1
			anchor.Anchored = true
			anchor.CanCollide = false
			anchor.CanQuery = false
			anchor.CastShadow = false
			local offsetPos = empSpot.Position + Vector3.new(0, 2.8, 0)
			if custSpot and custSpot:IsA("BasePart") then
				local towardDesk = Vector3.new(custSpot.Position.X - empSpot.Position.X, 0, custSpot.Position.Z - empSpot.Position.Z)
				if towardDesk.Magnitude > 0.1 then
					offsetPos += towardDesk.Unit * 1.6
				end
			end
			anchor.CFrame = CFrame.new(offsetPos)
			anchor.Parent = counterFolder
			promptHost = anchor
		else
			local interactPart = counterFolder:FindFirstChild("InteractPart")
			if interactPart and interactPart:IsA("BasePart") then
				promptHost = interactPart
			end
		end
	end

	if not promptHost then
		return nil
	end

	-- Bersihkan prompt lama jika sempat berada di InteractPart
	local interactPart = counterFolder:FindFirstChild("InteractPart")
	if interactPart and interactPart ~= promptHost then
		local stale = interactPart:FindFirstChild("CounterPrompt")
		if stale then
			stale:Destroy()
		end
	end

	local prompt = promptHost:FindFirstChild("CounterPrompt") :: ProximityPrompt?
	if not prompt then
		local newPrompt = Instance.new("ProximityPrompt")
		newPrompt.Name = "CounterPrompt"
		newPrompt.ActionText = "Layani Pelanggan"
		newPrompt.ObjectText = "Loket " .. tostring(counterIndex)
		newPrompt.KeyboardKeyCode = Enum.KeyCode.E
		newPrompt.HoldDuration = 0
		newPrompt.MaxActivationDistance = 7.5
		newPrompt.ClickablePrompt = false -- mencegah klik kursor tertelan (roblox-input)
		newPrompt.RequiresLineOfSight = false
		newPrompt.Enabled = false
		newPrompt.Parent = promptHost

		newPrompt.Triggered:Connect(function(triggerPlayer: Player)
			if plotOwners[plotIndex] ~= triggerPlayer then
				return
			end
			if promptTriggeredCallback then
				promptTriggeredCallback(triggerPlayer, counterIndex)
			end
		end)
		prompt = newPrompt
	end

	return prompt
end

function PlotService.setCounterPromptStatus(plotIndex: number, counterIndex: number, hasCustomerReady: boolean, subtitle: string?)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end
	local prompt = ensureCounterPrompt(plot, plotIndex, counterIndex)
	if not prompt then
		return
	end

	local isOwned = plotOwners[plotIndex] ~= nil
	prompt.Enabled = isOwned
	prompt.ActionText = if hasCustomerReady then "Layani Pelanggan" else "Buka Komputer Kasir"
	prompt.ObjectText = subtitle or (if hasCustomerReady then "Pelanggan Menunggu!" else "Meja Kasir Loket " .. tostring(counterIndex))
end

local function applySingleInstanceVisibility(inst: Instance, visible: boolean, isStakePreview: boolean)
	if inst:IsA("BasePart") then
		if INVISIBLE_ANCHOR_NAMES[inst.Name] then
			inst.Transparency = 1
			inst.CanCollide = false
			inst.CanQuery = false
			return
		end

		local origTrans = inst:GetAttribute("OrigTransparency")
		if typeof(origTrans) ~= "number" then
			local altTrans = inst:GetAttribute("OriginalTransparency")
			if typeof(altTrans) == "number" then
				origTrans = altTrans
			elseif inst.Transparency < 0.99 or isStakePreview then
				origTrans = inst.Transparency
			else
				origTrans = if inst.Material == Enum.Material.Glass then 0.35 else 0
			end
			inst:SetAttribute("OrigTransparency", origTrans)
		end

		local origCollide = inst:GetAttribute("OrigCanCollide")
		if typeof(origCollide) ~= "boolean" then
			local altCollide = inst:GetAttribute("OriginalCanCollide")
			if typeof(altCollide) == "boolean" then
				origCollide = altCollide
			elseif inst.CanCollide or isStakePreview then
				origCollide = inst.CanCollide
			else
				origCollide = (origTrans :: number) < 0.99
			end
			inst:SetAttribute("OrigCanCollide", origCollide)
		end

		local origQuery = inst:GetAttribute("OrigCanQuery")
		if typeof(origQuery) ~= "boolean" then
			if inst.CanQuery or isStakePreview then
				origQuery = inst.CanQuery
			else
				origQuery = (origTrans :: number) < 0.99
			end
			inst:SetAttribute("OrigCanQuery", origQuery)
		end

		if visible then
			inst.Transparency = origTrans :: number
			inst.CanCollide = origCollide :: boolean
			inst.CanQuery = origQuery :: boolean
		else
			inst.Transparency = 1
			inst.CanCollide = false
			inst.CanQuery = false
		end
	elseif inst:IsA("Decal") or inst:IsA("Texture") then
		local origTrans = inst:GetAttribute("OrigTransparency")
		if typeof(origTrans) ~= "number" then
			local altTrans = inst:GetAttribute("OriginalTransparency")
			if typeof(altTrans) == "number" then
				origTrans = altTrans
			elseif inst.Transparency < 0.99 or isStakePreview then
				origTrans = inst.Transparency
			else
				origTrans = 0
			end
			inst:SetAttribute("OrigTransparency", origTrans)
		end
		inst.Transparency = if visible then (origTrans :: number) else 1
	elseif inst:IsA("SurfaceGui") or inst:IsA("BillboardGui") or inst:IsA("Light") or inst:IsA("ProximityPrompt") or inst:IsA("ParticleEmitter") or inst:IsA("Beam") then
		local anyEnabled = inst :: any
		local origEnabled = inst:GetAttribute("OrigEnabled")
		if typeof(origEnabled) ~= "boolean" then
			local altEnabled = inst:GetAttribute("OriginalEnabled")
			if typeof(altEnabled) == "boolean" then
				origEnabled = altEnabled
			elseif anyEnabled.Enabled == true or isStakePreview then
				origEnabled = anyEnabled.Enabled == true
			else
				origEnabled = true
			end
			inst:SetAttribute("OrigEnabled", origEnabled)
		end
		anyEnabled.Enabled = if visible then (origEnabled :: boolean) else false
	end
end

local function setExpansionNodeVisible(node: Instance?, visible: boolean, isStakePreview: boolean)
	if not node then
		return
	end
	applySingleInstanceVisibility(node, visible, isStakePreview)
	for _, desc in ipairs(node:GetDescendants()) do
		applySingleInstanceVisibility(desc, visible, isStakePreview)
	end
end

local function findExpansionNode(plot: Model, expansionZones: Instance?, name: string): Instance?
	if expansionZones then
		local direct = expansionZones:FindFirstChild(name)
		if direct then
			return direct
		end
		local nested = expansionZones:FindFirstChild(name, true)
		if nested then
			return nested
		end
	end
	return plot:FindFirstChild(name)
end

local function applyExpansionZones(plot: Model, plotExpandLevel: number)
	local expansionZones = plot:FindFirstChild("ExpansionZones")
	local tier1Open = plotExpandLevel >= 1
	local tier2Open = plotExpandLevel >= 2

	local lahan1 = findExpansionNode(plot, expansionZones, "LahanEkspansi_1")
	local wing1 = findExpansionNode(plot, expansionZones, "ExpansionWing_1")
	local lahan2 = findExpansionNode(plot, expansionZones, "LahanEkspansi_2")
	local wing2 = findExpansionNode(plot, expansionZones, "ExpansionWing_2")

	setExpansionNodeVisible(lahan1, not tier1Open, true)
	setExpansionNodeVisible(wing1, tier1Open, false)
	setExpansionNodeVisible(lahan2, not tier2Open, true)
	setExpansionNodeVisible(wing2, tier2Open, false)

	-- Jika Counter_2 / Counter_3 diletakkan langsung di Plot.Counters (di luar ExpansionZones) dengan atribut OrigTransparency
	local counters = plot:FindFirstChild("Counters")
	if counters then
		local tierOpenList: { boolean } = { tier1Open, tier2Open }
		for tierIdx, isOpen in ipairs(tierOpenList) do
			local cFolder = counters:FindFirstChild("Counter_" .. tostring(tierIdx + 1))
			if cFolder and not (expansionZones and cFolder:IsDescendantOf(expansionZones)) then
				local hasTaggedParts = false
				for _, desc in ipairs(cFolder:GetDescendants()) do
					if desc:GetAttribute("OrigTransparency") ~= nil or desc:GetAttribute("OriginalTransparency") ~= nil then
						hasTaggedParts = true
						break
					end
				end
				if hasTaggedParts or expansionZones ~= nil then
					setExpansionNodeVisible(cFolder, isOpen, false)
				end
			end
		end
	end
end

local function syncCounterEquipment(plot: Model, counterIndex: number, unlocked: boolean, upgrades: Types.UpgradeLevels?)
	local counterFolder = getCounterFolder(plot, counterIndex)
	if not counterFolder then
		return
	end

	local staticEq = counterFolder:FindFirstChild("MountedEquipment")
	if staticEq then
		staticEq:Destroy()
	end

	local pcAnchor = counterFolder:FindFirstChild("PCAnchor")
	if pcAnchor and pcAnchor:IsA("BasePart") then
		if unlocked and upgrades then
			local pcTier = UpgradesConfig.pc_level.tiers[upgrades.pc_level] or UpgradesConfig.pc_level.tiers[1]
			local pcPrefab = findAssetPrefab("Computers", pcTier.asset or "pc_level_1", "pc_level_", upgrades.pc_level)
			mountModelAtCFrame(pcAnchor, pcPrefab, pcAnchor.CFrame, "ActivePC")
		else
			local activePc = pcAnchor:FindFirstChild("ActivePC")
			if activePc then
				activePc:Destroy()
			end
		end
	end

	local printerAnchor = counterFolder:FindFirstChild("PrinterAnchor")
	if printerAnchor and printerAnchor:IsA("BasePart") then
		if unlocked and upgrades then
			local printerTier = UpgradesConfig.printer_level.tiers[upgrades.printer_level] or UpgradesConfig.printer_level.tiers[1]
			local printerPrefab = findAssetPrefab("Printers", printerTier.asset or "printer_level_1", "printer_level_", upgrades.printer_level)
			mountModelAtCFrame(printerAnchor, printerPrefab, printerAnchor.CFrame, "ActivePrinter")
		else
			local activePrinter = printerAnchor:FindFirstChild("ActivePrinter")
			if activePrinter then
				activePrinter:Destroy()
			end
		end
	end
end

function PlotService.applyUpgrades(plotIndex: number, upgrades: Types.UpgradeLevels)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end

	-- 1. Toggle lahan ekspansi kavling 68x56 (LahanEkspansi_1/2 vs ExpansionWing_1/2)
	applyExpansionZones(plot, upgrades.plot_expand)

	local visualMounts = plot:FindFirstChild("VisualMounts")
	if visualMounts then
		-- 2. Bangunan fallback: JANGAN timpa bila plot sudah punya arsitektur Studio asli (HasBuiltArchitecture = true)!
		if plot:GetAttribute("HasBuiltArchitecture") ~= true then
			local buildingMount = visualMounts:FindFirstChild("Building")
			local basePivot = plot.PrimaryPart
			if buildingMount and basePivot then
				local expandTier = UpgradesConfig.plot_expand.tiers[upgrades.plot_expand] or UpgradesConfig.plot_expand.tiers[0]
				local buildingAssetName = expandTier.asset or "plot_expand_0"
				local buildingPrefab = findAssetPrefab("Buildings", buildingAssetName, "plot_expand_", upgrades.plot_expand)
				if buildingPrefab then
					local plotOriginCf = basePivot.CFrame * CFrame.new(0, -0.15, -8.5)
					mountModelAtCFrame(buildingMount, buildingPrefab, plotOriginCf, "ActiveBuilding")
				end
			end
		end

		-- 3. Papan Nama (sign_level)
		local signMount = visualMounts:FindFirstChild("Sign")
		local signSlot = plot:FindFirstChild("SignSlot")
		if signMount and signSlot and signSlot:IsA("BasePart") then
			for _, child in ipairs(signMount:GetChildren()) do
				if child.Name ~= "ActiveSign" then
					child:Destroy()
				end
			end
			local signTier = UpgradesConfig.sign_level.tiers[upgrades.sign_level]
			local signAssetName = (signTier and signTier.asset) or ("sign_level_" .. tostring(upgrades.sign_level))
			local signPrefab = findAssetPrefab("Signs", signAssetName, "sign_level_", upgrades.sign_level)
			mountModelAtCFrame(signMount, signPrefab, signSlot.CFrame, "ActiveSign")
		end
	end

	-- 4. Segarkan teks nama loket pemain & nama gang di ActiveSign + PapanDepanKasir
	PlotService.refreshPlotSignage(plotIndex)

	-- 5. PC & Printer di Counter_1 (serta Counter_2/Counter_3 saat sayap ekspansi terbuka)
	syncCounterEquipment(plot, 1, true, upgrades)
	syncCounterEquipment(plot, 2, upgrades.plot_expand >= 1, upgrades)
	syncCounterEquipment(plot, 3, upgrades.plot_expand >= 2, upgrades)
end

-- Spawn di tepi luar Alun-Alun BundaranCobblePlaza (diameter 48 studs, radius 19.5 studs dari BundaranSpawn)
-- menghadap lurus menyusuri jalan utama menuju gang & loket milik pemain.
local function teleportCharacterToBundaran(character: Model, plot: Model, plotIndex: number)
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if not hrp or not hrp:IsA("BasePart") then
		return
	end

	local mapFolder = Workspace:FindFirstChild("Map")
	local bundaranSpawn = mapFolder and mapFolder:FindFirstChild("BundaranSpawn")
	local centerPos = Vector3.new(0, 0.45, 0)
	if bundaranSpawn and bundaranSpawn:IsA("BasePart") then
		centerPos = bundaranSpawn.Position
	end

	local targetPos = if plot.PrimaryPart then plot.PrimaryPart.Position else Vector3.new(0, centerPos.Y, 190)
	local radial = Vector3.new(targetPos.X - centerPos.X, 0, targetPos.Z - centerPos.Z)
	local dir = if radial.Magnitude > 1 then radial.Unit else Vector3.new(0, 0, 1)
	local right = Vector3.new(-dir.Z, 0, dir.X)
	local lateralJitter = ((plotIndex % 2 == 0) and 1.8 or -1.8)

	-- Berdiri di tepi luar Alun-Alun BundaranCobblePlaza (radius 19.5 studs dari BundaranSpawn)
	local spawnBasePos = Vector3.new(centerPos.X, centerPos.Y + 2.85, centerPos.Z) + dir * BUNDARAN_SPAWN_RADIUS + right * lateralJitter
	local flatLook = spawnBasePos + dir * 28.0
	character:PivotTo(CFrame.lookAt(spawnBasePos, flatLook))
end

local function mountVacantPlotVisuals(plotIndex: number, plot: Model)
	applyExpansionZones(plot, 0)
	syncCounterEquipment(plot, 2, false, nil)
	syncCounterEquipment(plot, 3, false, nil)

	local visualMounts = plot:FindFirstChild("VisualMounts")
	if visualMounts then
		if plot:GetAttribute("HasBuiltArchitecture") ~= true then
			local buildingMount = visualMounts:FindFirstChild("Building")
			local basePivot = plot.PrimaryPart
			if buildingMount and basePivot then
				local prefab = findAssetPrefab("Buildings", "plot_expand_0", "plot_expand_", 0)
				if prefab then
					local plotOriginCf = basePivot.CFrame * CFrame.new(0, -0.15, -8.5)
					mountModelAtCFrame(buildingMount, prefab, plotOriginCf, "ActiveBuilding")
				end
			end
		end
		local signMount = visualMounts:FindFirstChild("Sign")
		local signSlot = plot:FindFirstChild("SignSlot")
		if signMount and signSlot and signSlot:IsA("BasePart") then
			for _, child in ipairs(signMount:GetChildren()) do
				if child.Name ~= "ActiveSign" then
					child:Destroy()
				end
			end
			local signPrefab = findAssetPrefab("Signs", "sign_level_0", "sign_level_", 0)
			mountModelAtCFrame(signMount, signPrefab, signSlot.CFrame, "ActiveSign")
		end
	end

	PlotService.refreshPlotSignage(plotIndex)
end

function PlotService.assignPlot(player: Player, initialUpgrades: Types.UpgradeLevels, preferredPlotIndex: number?): number?
	if playerToPlot[player] then
		return playerToPlot[player]
	end

	local chosenIndex: number? = nil
	if preferredPlotIndex and preferredPlotIndex >= 1 and preferredPlotIndex <= MAX_PLOT_SLOTS then
		if plotOwners[preferredPlotIndex] == nil and PlotService.getPlotModel(preferredPlotIndex) ~= nil then
			chosenIndex = preferredPlotIndex
		end
	end
	if not chosenIndex then
		for idx = 1, MAX_PLOT_SLOTS do
			if plotOwners[idx] == nil and PlotService.getPlotModel(idx) ~= nil then
				chosenIndex = idx
				break
			end
		end
	end

	if not chosenIndex then
		warn("[PlotService] Tidak ada plot kosong tersisa untuk pemain:", player.Name)
		return nil
	end

	plotOwners[chosenIndex] = player
	playerToPlot[player] = chosenIndex
	plotCustomNames[chosenIndex] = plotCustomNames[chosenIndex] or ""

	local plot = PlotService.getPlotModel(chosenIndex) :: Model
	plot:SetAttribute("OwnerUserId", player.UserId)
	plot:SetAttribute("CustomLoketName", plotCustomNames[chosenIndex])

	PlotService.applyUpgrades(chosenIndex, initialUpgrades)
	PlotService.setCounterPromptStatus(chosenIndex, 1, false, "Meja Kasir Loket 1")

	local conns: { RBXScriptConnection } = {}
	playerConnections[player] = conns

	table.insert(
		conns,
		player.CharacterAdded:Connect(function(character: Model)
			task.defer(function()
				if playerToPlot[player] == chosenIndex then
					teleportCharacterToBundaran(character, plot, chosenIndex)
				end
			end)
		end)
	)

	if player.Character then
		task.defer(function()
			if playerToPlot[player] == chosenIndex and player.Character then
				teleportCharacterToBundaran(player.Character, plot, chosenIndex)
			end
		end)
	end

	return chosenIndex
end

function PlotService.releasePlot(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in ipairs(conns) do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end

	local plotIndex = playerToPlot[player]
	if not plotIndex then
		return
	end

	playerToPlot[player] = nil
	if plotOwners[plotIndex] == player then
		plotOwners[plotIndex] = nil
	end
	plotCustomNames[plotIndex] = ""

	local plot = PlotService.getPlotModel(plotIndex)
	if plot then
		plot:SetAttribute("OwnerUserId", 0)
		plot:SetAttribute("CustomLoketName", "")
		PlotService.setCounterPromptStatus(plotIndex, 1, false, "Loket Kosong")

		local visualMounts = plot:FindFirstChild("VisualMounts")
		if visualMounts then
			for _, mountFolder in ipairs(visualMounts:GetChildren()) do
				if plot:GetAttribute("HasBuiltArchitecture") ~= true or mountFolder.Name ~= "Building" then
					mountFolder:ClearAllChildren()
				end
			end
		end
		mountVacantPlotVisuals(plotIndex, plot)
	end
end

function PlotService.init()
	for idx = 1, MAX_PLOT_SLOTS do
		plotCustomNames[idx] = ""
		local plot = PlotService.getPlotModel(idx)
		if plot then
			plot:SetAttribute("OwnerUserId", 0)
			plot:SetAttribute("CustomLoketName", "")
			ensureCounterPrompt(plot, idx, 1)
			mountVacantPlotVisuals(idx, plot)
		end
	end
end

return PlotService
