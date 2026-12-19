--!strict
-- PlotService.luau
-- Mengelola alokasi kavling pemain (mendukung 1 loket contoh v1.1 hingga 6 kavling),
-- spawn di Bundaran Tengah menghadap loket sendiri, pemasangan prefab upgrade,
-- ProximityPrompt belakang meja kasir, dan validasi posisi kasir 100% di server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)
local FormatUtil = require(ReplicatedStorage.Shared.FormatUtil)

local AnalyticsService = require(script.Parent.AnalyticsService)

local PlotService = {}

local MAX_PLOT_SLOTS = 6
local BUNDARAN_SPAWN_RADIUS = 19.5
local MAX_CASHIER_DIST_XZ = 8.8
local MIN_BEHIND_DESK_DEPTH = 1.6
local MAX_CASHIER_VERTICAL_DIFF = 6.5
local REST_TOGGLE_COOLDOWN_SEC = 0.5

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
	MCBAnchor = true,
	StatusSignAnchor = true,
	SignSlot = true,
	SignAnchor = true,
	ACSlot_1 = true,
	ACSlot_2 = true,
	Pivot = true,
	AssetPivot = true,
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

local plotOwners: { [number]: any } = {}
local playerToPlot: { [any]: number } = {}
local syntheticOwnersByPlot: { [number]: any } = {}
local plotCustomNames: { [number]: string } = {}
local plotRestMode: { [number]: boolean } = {}
local plotLightsDimmed: { [number]: boolean } = {}
local lastRestToggleAt: { [any]: number } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local loggedMissingAssets: { [string]: boolean } = {}
local promptTriggeredCallback: ((Player, number) -> ())? = nil
local restModeListeners: { (Player, number, boolean) -> () } = {}

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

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

function PlotService.getPlayerPlotIndex(player: any): number?
	return playerToPlot[player]
end

function PlotService.getPlotOwner(plotIndex: number): any?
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

function PlotService.onRestModeChanged(callback: (Player, number, boolean) -> ())
	table.insert(restModeListeners, callback)
end

function PlotService.isRestMode(plotIndex: number): boolean
	return plotRestMode[plotIndex] == true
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

function PlotService.getCounterFolder(plotIndex: number, counterIndex: number): Instance?
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return nil
	end
	return getCounterFolder(plot, counterIndex)
end

function PlotService.getAnchorPart(plotIndex: number, anchorName: string, counterIndex: number?): BasePart?
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return nil
	end
	if counterIndex then
		local cFolder = getCounterFolder(plot, counterIndex)
		if cFolder then
			local found = cFolder:FindFirstChild(anchorName)
			if found and found:IsA("BasePart") then
				return found
			end
		end
	end
	local direct = plot:FindFirstChild(anchorName)
	if direct and direct:IsA("BasePart") then
		return direct
	end
	local deep = plot:FindFirstChild(anchorName, true)
	if deep and deep:IsA("BasePart") then
		return deep
	end
	return nil
end

function PlotService.isCounterUnlocked(upgrades: any, counterIndex: number): boolean
	if counterIndex == 1 then
		return true
	end
	if typeof(upgrades) ~= "table" then
		return false
	end
	local cUnlock = tonumber(upgrades.counter_unlock) or 1
	local hireKasir = math.max(tonumber(upgrades.hire_kasir) or 0, tonumber(upgrades.employee_count) or 0)
	if counterIndex == 2 then
		return cUnlock >= 2 or hireKasir >= 1
	elseif counterIndex == 3 then
		return cUnlock >= 3 or hireKasir >= 2
	end
	return false
end

function PlotService.isPlayerNearPlotAnchor(
	player: Player,
	anchorName: string,
	maxDist: number,
	counterIndex: number?
): (boolean, string?)
	local plotIndex = playerToPlot[player]
	if not plotIndex then
		return false, "Kamu belum memiliki loket."
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return false, "Karakter belum aktif."
	end
	local anchor = PlotService.getAnchorPart(plotIndex, anchorName, counterIndex)
	if not anchor then
		return false, "Objek interaksi tidak ditemukan di loketmu."
	end
	local dist = (hrp.Position - anchor.Position).Magnitude
	if dist > maxDist then
		return false, "Terlalu jauh! Dekati loketmu dulu ya."
	end
	return true, nil
end

function PlotService.isPlayerInsideOwnPlot(player: Player, maxDist: number?): (boolean, string?)
	local plotIndex = playerToPlot[player]
	if not plotIndex then
		return false, "Kamu belum memiliki loket."
	end
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return false, "Loket tidak ditemukan."
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return false, "Karakter belum aktif."
	end
	local refPart = plot:FindFirstChild("PlotGround") or plot.PrimaryPart
	if not refPart or not refPart:IsA("BasePart") then
		return true, nil
	end
	local limit = maxDist or 46
	local dx = hrp.Position.X - refPart.Position.X
	local dz = hrp.Position.Z - refPart.Position.Z
	if math.sqrt(dx * dx + dz * dz) > limit then
		return false, "Kembali ke area kavling loketmu dulu ya!"
	end
	return true, nil
end

function PlotService.isPlayerInsideOwnLoketBuilding(player: Player): boolean
	local plotIndex = playerToPlot[player]
	if not plotIndex then
		return false
	end
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return false
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return false
	end

	local floor = plot:FindFirstChild("LantaiKeramikUtama", true)
	if floor and floor:IsA("BasePart") then
		local localPos = floor.CFrame:PointToObjectSpace(hrp.Position)
		if
			math.abs(localPos.X) <= floor.Size.X * 0.52
			and math.abs(localPos.Z) <= floor.Size.Z * 0.52
			and localPos.Y >= -1.5
			and localPos.Y <= 14.5
		then
			return true
		end
	else
		local refPart = plot:FindFirstChild("PlotGround") or plot.PrimaryPart
		if refPart and refPart:IsA("BasePart") then
			local localPos = refPart.CFrame:PointToObjectSpace(hrp.Position)
			if
				math.abs(localPos.X) <= 31.5
				and localPos.Z >= -11.5
				and localPos.Z <= 24.5
				and localPos.Y >= -2.0
				and localPos.Y <= 14.5
			then
				return true
			end
		end
	end

	local behindCounter = PlotService.isPlayerBehindOwnCounter(player, 1)
	return behindCounter == true
end

function PlotService.getAvailableSeatNodes(plotIndex: number, seatingLevel: number): { BasePart }
	local result: { BasePart } = {}
	if typeof(seatingLevel) ~= "number" or seatingLevel <= 0 then
		return result
	end
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return result
	end
	local seatFolder = plot:FindFirstChild("SeatNodes")
	if not seatFolder then
		return result
	end

	local seatCount = 0
	local seatCfg = (UpgradesConfig :: any).seating_level
	if seatCfg and seatCfg.tiers then
		local clampedLv = math.clamp(math.floor(seatingLevel), 0, seatCfg.maxLevel or 3)
		local tier = seatCfg.tiers[clampedLv]
		if tier and typeof(tier.seats) == "number" then
			seatCount = tier.seats
		end
	end
	if seatCount <= 0 then
		if seatingLevel >= 3 then
			seatCount = 8
		elseif seatingLevel == 2 then
			seatCount = 6
		else
			seatCount = 4
		end
	end

	for i = 1, math.min(8, seatCount) do
		local node = seatFolder:FindFirstChild(string.format("SeatNode_%02d", i))
		if node and node:IsA("BasePart") then
			table.insert(result, node)
		end
	end
	return result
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

local function findAssetPrefab(
	category: string,
	preferredName: string,
	fallbackPrefix: string?,
	maxFallbackLevel: number?,
	altFallbackPrefix: string?
): Model?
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
			if altFallbackPrefix then
				local altCandidate = catFolder:FindFirstChild(altFallbackPrefix .. tostring(lv))
				if altCandidate and altCandidate:IsA("Model") then
					return altCandidate
				end
			end
		end
	end

	local key = category .. "/" .. preferredName
	if not loggedMissingAssets[key] then
		loggedMissingAssets[key] = true
		warn("[PlotService] Prefab tidak ditemukan di ReplicatedStorage.Assets:", key)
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
	local isClaimed = (owner ~= nil) and (typeof(ownerIdAttr) ~= "number" or ownerIdAttr ~= 0)

	local activeSignTitle: string
	local papanKasirTitle: string
	local subtitle: string

	if not isClaimed then
		activeSignTitle = "KAVLING LOKET KOSONG • " .. gangUpper
		papanKasirTitle = activeSignTitle
		subtitle = "Siap Diklaim Pemain Baru"
	elseif customName == "" then
		local ownerAny: any = owner
		local ownerDisplay = tostring(ownerAny.DisplayName or ownerAny.Name or "Juragan")
		activeSignTitle = "LOKET BARU • " .. gangUpper
		papanKasirTitle = activeSignTitle
		subtitle = "Pemilik: " .. ownerDisplay .. " (Pilih Nama Loket!)"
	else
		local ownerAny: any = owner
		local ownerDisplay = tostring(ownerAny.DisplayName or ownerAny.Name or "Juragan")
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

-- Tema papan nama loket (kosmetik `starter_juragan` / `cos_papan_neon`)
function PlotService.applySignTheme(plotIndex: number, themeKey: string)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end
	local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
	local theme = MonetizationConfig.getSignTheme(themeKey)
	plot:SetAttribute("SignThemeKey", theme.key)

	local visualMounts = plot:FindFirstChild("VisualMounts")
	local signMount = visualMounts and visualMounts:FindFirstChild("Sign")
	if not signMount then
		return
	end
	for _, desc in ipairs(signMount:GetDescendants()) do
		if desc:IsA("Frame") and (desc.Name == "Bg" or desc.Name == "Panel" or desc.Name == "Root") then
			desc.BackgroundColor3 = theme.bgColor
			local stroke = desc:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = theme.borderColor
			end
		elseif desc:IsA("TextLabel") then
			desc.TextColor3 = theme.textColor
		elseif desc:IsA("UIStroke") and desc.Parent and desc.Parent:IsA("GuiObject") then
			desc.Color = theme.borderColor
		elseif desc:IsA("BasePart") and (string.find(desc.Name, "Frame") or string.find(desc.Name, "Border") or string.find(desc.Name, "Trim")) then
			desc.Color = theme.borderColor
			desc.Material = if theme.glowColor then Enum.Material.Neon else Enum.Material.Metal
		end
	end
end

-- Seragam kasir R15/R6 terpotong rapi (rompi kerah V, batik sanghai, jaket varsity terbuka — non-destruktif)
local function weldUniformPart(
	parent: Instance,
	anchor: BasePart,
	name: string,
	size: Vector3,
	relCf: CFrame,
	color: Color3,
	mat: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = anchor.CFrame * relCf
	p.Parent = parent
	local w = Instance.new("WeldConstraint")
	w.Part0 = anchor
	w.Part1 = p
	w.Parent = p
	return p
end

local function weldUniformWedge(
	parent: Instance,
	anchor: BasePart,
	name: string,
	size: Vector3,
	relCf: CFrame,
	color: Color3,
	mat: Enum.Material
): WedgePart
	local wp = Instance.new("WedgePart")
	wp.Name = name
	wp.Size = size
	wp.Color = color
	wp.Material = mat
	wp.CanCollide = false
	wp.CanQuery = false
	wp.CanTouch = false
	wp.Massless = true
	wp.CastShadow = false
	wp.TopSurface = Enum.SurfaceType.Smooth
	wp.BottomSurface = Enum.SurfaceType.Smooth
	wp.CFrame = anchor.CFrame * relCf
	wp.Parent = parent
	local w = Instance.new("WeldConstraint")
	w.Part0 = anchor
	w.Part1 = wp
	w.Parent = wp
	return wp
end

function PlotService.applyPlayerUniform(player: Player, uniformKey: string)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("LoketUniformOverlay")
	if old then
		old:Destroy()
	end
	if uniformKey == "" or uniformKey == "none" then
		player:SetAttribute("EquippedUniform", "none")
		return
	end
	local upperTorso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not upperTorso or not upperTorso:IsA("BasePart") then
		return
	end
	local lowerTorsoInst = char:FindFirstChild("LowerTorso")
	local lowerTorso = if lowerTorsoInst and lowerTorsoInst:IsA("BasePart") then lowerTorsoInst else nil
	local lArmInst = char:FindFirstChild("LeftUpperArm")
	local rArmInst = char:FindFirstChild("RightUpperArm")
	local lArm = if lArmInst and lArmInst:IsA("BasePart") then lArmInst else nil
	local rArm = if rArmInst and rArmInst:IsA("BasePart") then rArmInst else nil

	local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
	local style = MonetizationConfig.getUniformStyle(uniformKey)
	player:SetAttribute("EquippedUniform", style.key)

	local folder = Instance.new("Model")
	folder.Name = "LoketUniformOverlay"
	folder.Parent = char

	local uSz = upperTorso.Size
	local hw, hh, hd = uSz.X * 0.5, uSz.Y * 0.5, uSz.Z * 0.5
	local t = 0.036 -- ketebalan kain tipis pas badan (tanpa kesan kardus)
	local bodyW = uSz.X * 0.96
	local fZ = -(hd + t * 0.5 + 0.004)
	local bZ = hd + t * 0.5 + 0.004
	local clothMat = Enum.Material.SmoothPlastic -- bebas garis tekstur corduroy kasar di R15

	local mainCol = style.vestColor
	local darkCol = mainCol:Lerp(Color3.new(0, 0, 0), 0.34)
	local accentCol = style.accentColor
	local creamCol = Color3.fromRGB(246, 238, 214)
	local metalCol = Color3.fromRGB(218, 174, 58)
	local silverCol = Color3.fromRGB(214, 220, 228)

	local function addWaistHem(color: Color3, trimCol: Color3, openFront: boolean)
		if not lowerTorso then
			return
		end
		local lSz = lowerTorso.Size
		local lhw, lhh, lhd = lSz.X * 0.5, lSz.Y * 0.5, lSz.Z * 0.5
		local lt = 0.034
		local lBodyW = lSz.X * 0.96
		local lfZ = -(lhd + lt * 0.5 + 0.004)
		local lbZ = lhd + lt * 0.5 + 0.004
		local hemH = lSz.Y * 0.72
		local hemY = lhh - hemH * 0.5
		local trimH = 0.042
		local trimY = hemY - hemH * 0.5 + trimH * 0.5

		-- Punggung + sisi pinggang
		weldUniformPart(folder, lowerTorso, "KelimanBelakang", Vector3.new(lBodyW + lt * 2, hemH, lt), CFrame.new(0, hemY, lbZ), color, clothMat)
		weldUniformPart(folder, lowerTorso, "TrimBelakang", Vector3.new(lBodyW + lt * 2 + 0.008, trimH, lt + 0.008), CFrame.new(0, trimY, lbZ), trimCol, clothMat)
		for _, sx in ipairs({ -1, 1 }) do
			weldUniformPart(folder, lowerTorso, "KelimanSisi", Vector3.new(lt, hemH, lSz.Z + 0.008), CFrame.new(sx * (lBodyW * 0.5 + lt * 0.5 + 0.004), hemY, 0), color, clothMat)
			weldUniformPart(folder, lowerTorso, "TrimSisi", Vector3.new(lt + 0.008, trimH, lSz.Z + 0.014), CFrame.new(sx * (lBodyW * 0.5 + lt * 0.5 + 0.004), trimY, 0), trimCol, clothMat)
		end
		if openFront then
			local panelW = lBodyW * 0.34
			for _, sx in ipairs({ -1, 1 }) do
				local px = sx * (lBodyW * 0.5 - panelW * 0.5)
				weldUniformPart(folder, lowerTorso, "KelimanDepan", Vector3.new(panelW, hemH, lt), CFrame.new(px, hemY, lfZ), color, clothMat)
				weldUniformPart(folder, lowerTorso, "TrimDepan", Vector3.new(panelW + 0.008, trimH, lt + 0.008), CFrame.new(px, trimY, lfZ), trimCol, clothMat)
			end
		else
			local panelW = lBodyW * 0.485
			for _, sx in ipairs({ -1, 1 }) do
				local px = sx * (lBodyW * 0.5 - panelW * 0.5)
				weldUniformPart(folder, lowerTorso, "KelimanDepan", Vector3.new(panelW, hemH, lt), CFrame.new(px, hemY, lfZ), color, clothMat)
				weldUniformPart(folder, lowerTorso, "TrimDepan", Vector3.new(panelW + 0.008, trimH, lt + 0.008), CFrame.new(px, trimY, lfZ), trimCol, clothMat)
			end
		end
		local _ = lhw
	end

	local function addChestNameBadge(xPos: number, yPos: number, labelText: string)
		local rim = weldUniformPart(folder, upperTorso, "BingkaiLencana", Vector3.new(0.56, 0.24, 0.028), CFrame.new(xPos, yPos, fZ - t * 0.5 - 0.008), metalCol, Enum.Material.Metal)
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.CanvasSize = Vector2.new(112, 48)
		sg.LightInfluence = 0.25
		sg.Parent = rim
		local bg = Instance.new("Frame")
		bg.Size = UDim2.new(1, -6, 1, -6)
		bg.Position = UDim2.fromOffset(3, 3)
		bg.BackgroundColor3 = creamCol
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local txt = Instance.new("TextLabel")
		txt.Size = UDim2.fromScale(1, 1)
		txt.BackgroundTransparency = 1
		txt.Font = Enum.Font.GothamBlack
		txt.TextSize = 24
		txt.TextColor3 = darkCol
		txt.Text = labelText
		txt.Parent = bg
	end

	local function addBatikMotifStrip(part: BasePart, face: Enum.NormalId)
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.CanvasSize = Vector2.new(256, 48)
		sg.LightInfluence = 0.25
		sg.Parent = part
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = darkCol
		bg.BorderSizePixel = 0
		bg.Parent = sg
		for i = 0, 7 do
			local diamond = Instance.new("Frame")
			diamond.Size = UDim2.fromOffset(22, 22)
			diamond.AnchorPoint = Vector2.new(0.5, 0.5)
			diamond.Position = UDim2.fromOffset(16 + i * 32, 24)
			diamond.Rotation = 45
			diamond.BackgroundColor3 = accentCol
			diamond.BorderSizePixel = 0
			diamond.Parent = bg
			local inner = Instance.new("Frame")
			inner.Size = UDim2.fromOffset(10, 10)
			inner.AnchorPoint = Vector2.new(0.5, 0.5)
			inner.Position = UDim2.fromScale(0.5, 0.5)
			inner.BackgroundColor3 = creamCol
			inner.BorderSizePixel = 0
			inner.Parent = diamond
		end
	end

	local bh = bodyW * 0.5
	local _ = hw
	local _ = lArm
	local _ = rArm

	if style.key == "batik_juragan" then
		-- Silhouette 2: Outer / Koko Batik Juragan (cokelat soga + kerah sanghai + motif batik diamond + 3 kancing kuningan)
		weldUniformPart(folder, upperTorso, "Punggung", Vector3.new(bodyW + t * 2, uSz.Y + 0.01, t), CFrame.new(0, 0, bZ), mainCol, clothMat)
		local backYoke = weldUniformPart(folder, upperTorso, "YokePunggung", Vector3.new(bodyW + t * 2 + 0.008, 0.24, t + 0.01), CFrame.new(0, hh - 0.30, bZ), darkCol, clothMat)
		addBatikMotifStrip(backYoke, Enum.NormalId.Back)
		local _backDiamond = weldUniformPart(folder, upperTorso, "MotifPunggung", Vector3.new(0.40, 0.40, 0.022), CFrame.new(0, 0.02, bZ + t * 0.5 + 0.006) * CFrame.Angles(0, 0, math.pi * 0.25), accentCol, clothMat)
		weldUniformPart(folder, upperTorso, "IntiMotifPunggung", Vector3.new(0.20, 0.20, 0.026), CFrame.new(0, 0.02, bZ + t * 0.5 + 0.008) * CFrame.Angles(0, 0, math.pi * 0.25), creamCol, clothMat)
		local _ = _backDiamond

		local sideH = uSz.Y * 0.62
		local sideY = -hh + sideH * 0.5
		for _, sx in ipairs({ -1, 1 }) do
			weldUniformPart(folder, upperTorso, "Sisi", Vector3.new(t, sideH, uSz.Z + 0.008), CFrame.new(sx * (bh + t * 0.5 + 0.004), sideY, 0), mainCol, clothMat)
			weldUniformPart(folder, upperTorso, "Bahu", Vector3.new(bodyW * 0.24, t, uSz.Z + t * 2), CFrame.new(sx * (bh - bodyW * 0.14), hh + t * 0.5 + 0.002, 0), mainCol, clothMat)
			weldUniformPart(folder, upperTorso, "ListBahu", Vector3.new(bodyW * 0.24, 0.042, 0.048), CFrame.new(sx * (bh - bodyW * 0.14), hh - 0.05, fZ - 0.006), accentCol, clothMat)
		end

		local chestW = bodyW * 0.49
		for _, sx in ipairs({ -1, 1 }) do
			weldUniformPart(folder, upperTorso, "Dada", Vector3.new(chestW, uSz.Y + 0.01, t), CFrame.new(sx * (bh - chestW * 0.5), 0, fZ), mainCol, clothMat)
			local hemBand = weldUniformPart(folder, upperTorso, "MotifDadaBawah", Vector3.new(chestW - 0.04, 0.17, t + 0.01), CFrame.new(sx * (bh - chestW * 0.5), -hh + 0.14, fZ), darkCol, clothMat)
			addBatikMotifStrip(hemBand, Enum.NormalId.Front)
		end
		weldUniformPart(folder, upperTorso, "PlaketTengah", Vector3.new(0.18, uSz.Y - 0.04, t + 0.014), CFrame.new(0, 0, fZ - 0.006), darkCol, clothMat)
		for i = 0, 2 do
			weldUniformPart(folder, upperTorso, "Kancing_" .. tostring(i + 1), Vector3.new(0.032, 0.088, 0.088), CFrame.new(0, hh - 0.34 - i * 0.36, fZ - t * 0.5 - 0.020) * CFrame.Angles(0, math.pi * 0.5, 0), metalCol, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		weldUniformPart(folder, upperTorso, "KerahSanghaiBelakang", Vector3.new(0.88, 0.20, 0.072), CFrame.new(0, hh + 0.08, hd * 0.72), darkCol, clothMat)
		for _, sx in ipairs({ -1, 1 }) do
			weldUniformPart(folder, upperTorso, "KerahSanghaiSisi", Vector3.new(0.072, 0.18, 0.58), CFrame.new(sx * 0.42, hh + 0.07, 0.05), darkCol, clothMat)
			weldUniformPart(folder, upperTorso, "ListKerah", Vector3.new(0.08, 0.04, 0.60), CFrame.new(sx * 0.42, hh + 0.15, 0.05), accentCol, clothMat)
		end
		weldUniformPart(folder, upperTorso, "SakuDada", Vector3.new(0.44, 0.34, 0.032), CFrame.new(-0.44, 0.22, fZ - t * 0.5 - 0.01), darkCol, clothMat)
		weldUniformPart(folder, upperTorso, "ListSakuDada", Vector3.new(0.46, 0.045, 0.038), CFrame.new(-0.44, 0.38, fZ - t * 0.5 - 0.014), accentCol, clothMat)
		weldUniformPart(folder, upperTorso, "BrosJuragan", Vector3.new(0.18, 0.18, 0.03), CFrame.new(0.44, 0.32, fZ - t * 0.5 - 0.014) * CFrame.Angles(0, 0, math.pi * 0.25), metalCol, Enum.Material.Metal)
		addWaistHem(mainCol, accentCol, false)

	elseif style.key == "jaket_kampung" then
		-- Silhouette 3: Rompi/Outer Varsity Kampung terbuka di tengah (tanpa sayap lengan kaku!)
		weldUniformPart(folder, upperTorso, "Punggung", Vector3.new(bodyW + t * 2, uSz.Y + 0.01, t), CFrame.new(0, 0, bZ), mainCol, clothMat)
		weldUniformPart(folder, upperTorso, "StripPunggung", Vector3.new(bodyW * 0.78, 0.10, 0.022), CFrame.new(0, hh - 0.30, bZ + t * 0.5 + 0.005), creamCol, clothMat)
		local patch = weldUniformPart(folder, upperTorso, "EmblemPunggung", Vector3.new(1.02, 0.56, 0.024), CFrame.new(0, -0.02, bZ + t * 0.5 + 0.005), darkCol, clothMat)
		local psg = Instance.new("SurfaceGui")
		psg.Face = Enum.NormalId.Back
		psg.CanvasSize = Vector2.new(204, 112)
		psg.LightInfluence = 0.25
		psg.Parent = patch
		local pBg = Instance.new("Frame")
		pBg.Size = UDim2.fromScale(1, 1)
		pBg.BackgroundColor3 = darkCol
		pBg.BorderSizePixel = 0
		pBg.Parent = psg
		local pSt = Instance.new("UIStroke")
		pSt.Color = accentCol
		pSt.Thickness = 6
		pSt.Parent = pBg
		local pTxt = Instance.new("TextLabel")
		pTxt.Size = UDim2.new(1, -12, 1, -12)
		pTxt.Position = UDim2.fromOffset(6, 6)
		pTxt.BackgroundTransparency = 1
		pTxt.Font = Enum.Font.GothamBlack
		pTxt.TextScaled = true
		pTxt.TextColor3 = creamCol
		pTxt.Text = "LOKET\nRW 02"
		pTxt.Parent = pBg

		for _, sx in ipairs({ -1, 1 }) do
			weldUniformPart(folder, upperTorso, "Sisi", Vector3.new(t, uSz.Y * 0.66, uSz.Z + 0.008), CFrame.new(sx * (bh + t * 0.5 + 0.004), -hh + uSz.Y * 0.33, 0), mainCol, clothMat)
			weldUniformPart(folder, upperTorso, "Bahu", Vector3.new(bodyW * 0.26, t, uSz.Z + t * 2), CFrame.new(sx * (bh - bodyW * 0.14), hh + t * 0.5 + 0.002, 0), creamCol, clothMat)

			local panelW = bodyW * 0.33
			local px = sx * (bh - panelW * 0.5)
			weldUniformPart(folder, upperTorso, "DadaJaket", Vector3.new(panelW, uSz.Y + 0.01, t), CFrame.new(px, 0, fZ), mainCol, clothMat)
			local zipEdgeX = sx * (bh - panelW + 0.022)
			weldUniformPart(folder, upperTorso, "RelZipper", Vector3.new(0.044, uSz.Y, t + 0.012), CFrame.new(zipEdgeX, 0, fZ - 0.005), silverCol, Enum.Material.Metal)
			weldUniformPart(folder, upperTorso, "ListDadaAtas", Vector3.new(panelW, 0.06, t + 0.01), CFrame.new(px, hh - 0.05, fZ), creamCol, clothMat)
			weldUniformPart(folder, upperTorso, "SakuMiring", Vector3.new(0.36, 0.072, 0.032), CFrame.new(px + sx * 0.02, -hh + 0.38, fZ - t * 0.5 - 0.008) * CFrame.Angles(0, 0, math.rad(sx * -22)), creamCol, clothMat)
		end

		weldUniformPart(folder, upperTorso, "KerahRibBelakang", Vector3.new(0.96, 0.18, 0.08), CFrame.new(0, hh + 0.08, hd * 0.72), creamCol, clothMat)
		weldUniformPart(folder, upperTorso, "GarisKerahBelakang", Vector3.new(0.98, 0.04, 0.09), CFrame.new(0, hh + 0.10, hd * 0.72), mainCol, clothMat)
		for _, sx in ipairs({ -1, 1 }) do
			weldUniformPart(folder, upperTorso, "KerahRibSisi", Vector3.new(0.08, 0.16, 0.62), CFrame.new(sx * 0.45, hh + 0.07, 0.02), creamCol, clothMat)
		end
		addChestNameBadge(0.58, 0.28, "RW02")
		addWaistHem(mainCol, creamCol, true)

	else
		-- Silhouette 1 (default): Rompi Kasir Koperasi — potongan kerah V terbuka, resleting, saku pulpen, lencana nama
		weldUniformPart(folder, upperTorso, "Punggung", Vector3.new(bodyW + t * 2, uSz.Y + 0.01, t), CFrame.new(0, 0, bZ), mainCol, clothMat)
		weldUniformPart(folder, upperTorso, "StripPunggungEmas", Vector3.new(bodyW + t * 2 + 0.008, 0.11, t + 0.01), CFrame.new(0, hh - 0.36, bZ), accentCol, clothMat)
		weldUniformPart(folder, upperTorso, "StripPunggungKecil", Vector3.new(bodyW + t * 2 + 0.008, 0.042, t + 0.01), CFrame.new(0, -hh + 0.20, bZ), accentCol, clothMat)

		local sideH = uSz.Y * 0.58
		local sideY = -hh + sideH * 0.5
		for _, sx in ipairs({ -1, 1 }) do
			weldUniformPart(folder, upperTorso, "SisiRompi", Vector3.new(t, sideH, uSz.Z + 0.008), CFrame.new(sx * (bh + t * 0.5 + 0.004), sideY, 0), mainCol, clothMat)
			weldUniformPart(folder, upperTorso, "TaliBahu", Vector3.new(bodyW * 0.23, t, uSz.Z + t * 2), CFrame.new(sx * (bh - bodyW * 0.13), hh + t * 0.5 + 0.002, 0), mainCol, clothMat)
			weldUniformPart(folder, upperTorso, "ListTaliBahu", Vector3.new(bodyW * 0.23, 0.04, 0.048), CFrame.new(sx * (bh - bodyW * 0.13), hh - 0.04, fZ - 0.006), accentCol, clothMat)
		end

		local lowerChestH = uSz.Y * 0.56
		local lowerChestY = -hh + lowerChestH * 0.5
		local upperChestH = uSz.Y * 0.44 + 0.006
		local upperChestY = -hh + lowerChestH + upperChestH * 0.5
		local chestW = bodyW * 0.485
		local sideUpperW = bodyW * 0.21
		local wedgeW = bodyW * 0.275

		for _, sx in ipairs({ -1, 1 }) do
			weldUniformPart(folder, upperTorso, "DadaBawah", Vector3.new(chestW, lowerChestH, t), CFrame.new(sx * (bh - chestW * 0.5), lowerChestY, fZ), mainCol, clothMat)
			weldUniformPart(folder, upperTorso, "DadaAtasSamping", Vector3.new(sideUpperW, upperChestH, t), CFrame.new(sx * (bh - sideUpperW * 0.5), upperChestY, fZ), mainCol, clothMat)
			local wedgeYaw = if sx < 0 then -math.pi * 0.5 else math.pi * 0.5
			local wedgeX = sx * (bh - sideUpperW - wedgeW * 0.5)
			weldUniformWedge(folder, upperTorso, "KerahV", Vector3.new(t, upperChestH, wedgeW), CFrame.new(wedgeX, upperChestY, fZ) * CFrame.Angles(0, wedgeYaw, 0), mainCol, clothMat)
			-- Piping V dipotong rapi sejajar bahu (tidak menonjol ke atas)
			local pipingLen = math.sqrt(upperChestH * upperChestH + wedgeW * wedgeW) - 0.04
			local pipingAng = math.atan2(wedgeW, upperChestH) * sx
			weldUniformPart(folder, upperTorso, "PipingV", Vector3.new(0.044, pipingLen, t + 0.01), CFrame.new(wedgeX, upperChestY - 0.01, fZ - 0.005) * CFrame.Angles(0, 0, -pipingAng), accentCol, clothMat)

			local pocketX = sx * 0.49
			weldUniformPart(folder, upperTorso, "SakuDepan", Vector3.new(0.45, 0.34, 0.03), CFrame.new(pocketX, -hh + 0.32, fZ - t * 0.5 - 0.01), darkCol, clothMat)
			weldUniformPart(folder, upperTorso, "TutupSaku", Vector3.new(0.47, 0.10, 0.036), CFrame.new(pocketX, -hh + 0.46, fZ - t * 0.5 - 0.014), mainCol, clothMat)
			weldUniformPart(folder, upperTorso, "KancingSaku", Vector3.new(0.034, 0.056, 0.056), CFrame.new(pocketX, -hh + 0.44, fZ - t * 0.5 - 0.030) * CFrame.Angles(0, math.pi * 0.5, 0), metalCol, Enum.Material.Metal, Enum.PartType.Cylinder)
		end

		weldUniformPart(folder, upperTorso, "PulpenSaku", Vector3.new(0.04, 0.22, 0.04), CFrame.new(-0.36, -hh + 0.48, fZ - t * 0.5 - 0.018), silverCol, Enum.Material.Metal)
		weldUniformPart(folder, upperTorso, "ResletingTengah", Vector3.new(0.065, lowerChestH, t + 0.01), CFrame.new(0, lowerChestY, fZ - 0.005), darkCol, clothMat)
		weldUniformPart(folder, upperTorso, "KepalaZipper", Vector3.new(0.06, 0.12, 0.038), CFrame.new(0, -hh + lowerChestH - 0.09, fZ - t * 0.5 - 0.018), metalCol, Enum.Material.Metal)

		weldUniformPart(folder, upperTorso, "KerahBelakang", Vector3.new(0.92, 0.18, 0.072), CFrame.new(0, hh + 0.07, hd * 0.72), darkCol, clothMat)
		weldUniformPart(folder, upperTorso, "ListKerahBelakang", Vector3.new(0.94, 0.036, 0.082), CFrame.new(0, hh + 0.14, hd * 0.72), accentCol, clothMat)
		for _, sx in ipairs({ -1, 1 }) do
			weldUniformPart(folder, upperTorso, "KerahSamping", Vector3.new(0.072, 0.16, 0.54), CFrame.new(sx * 0.44, hh + 0.06, 0.08), darkCol, clothMat)
		end

		addChestNameBadge(0.52, 0.24, "MITRA")
		addWaistHem(mainCol, accentCol, false)
	end
end

-- Dekorasi ruko kehormatan untuk `vip_loket`, `tarif_premium` (piagam), & `fast_process_2x` (aksen kilat)
function PlotService.applyMonetizationPlotDecor(
	plotIndex: number,
	opts: { vipLoket: boolean?, tarifPremium: boolean?, seriKilat: boolean? }
)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end
	local container = plot:FindFirstChild("MitraDecorFolder")
	if not container then
		container = Instance.new("Folder")
		container.Name = "MitraDecorFolder"
		container.Parent = plot
	end
	container:ClearAllChildren()

	local counters = plot:FindFirstChild("Counters")
	local c1 = counters and counters:FindFirstChild("Counter_1")
	local emp = c1 and c1:FindFirstChild("EmployeeSpot")
	local cust = c1 and c1:FindFirstChild("CustomerSpot")
	if not emp or not emp:IsA("BasePart") or not cust or not cust:IsA("BasePart") then
		return
	end
	local front = ((cust.Position - emp.Position) * Vector3.new(1, 0, 1))
	local fwd = if front.Magnitude > 0.05 then front.Unit else Vector3.new(0, 0, 1)
	local right = fwd:Cross(Vector3.yAxis).Unit
	local floorTopY = math.min(emp.Position.Y, cust.Position.Y) - 2.95
	local floorPart = plot:FindFirstChild("LantaiKeramikUtama", true)
	if floorPart and floorPart:IsA("BasePart") then
		floorTopY = floorPart.Position.Y + floorPart.Size.Y * 0.5
	elseif plot.PrimaryPart then
		floorTopY = plot.PrimaryPart.Position.Y - plot.PrimaryPart.Size.Y * 0.5 + 0.1
	end

	local backWallF = -15.05
	local backWallPart = plot:FindFirstChild("BackWallUpper", true)
	if backWallPart and backWallPart:IsA("BasePart") then
		local centerF = (backWallPart.Position - emp.Position):Dot(fwd)
		local halfAlongFwd = math.abs(backWallPart.CFrame.RightVector:Dot(fwd)) * backWallPart.Size.X * 0.5
			+ math.abs(backWallPart.CFrame.UpVector:Dot(fwd)) * backWallPart.Size.Y * 0.5
			+ math.abs(backWallPart.CFrame.LookVector:Dot(fwd)) * backWallPart.Size.Z * 0.5
		backWallF = centerF + halfAlongFwd + 0.08
	end

	if opts.vipLoket then
		local carpet = Instance.new("Part")
		carpet.Name = "KarpetMitraUtama"
		carpet.Anchored = true
		carpet.CanCollide = false
		carpet.CanQuery = false
		carpet.Material = Enum.Material.Fabric
		carpet.Color = Color3.fromRGB(148, 32, 32)
		carpet.Size = Vector3.new(6.8, 0.08, 4.4)
		carpet.CFrame = CFrame.lookAt(Vector3.new(cust.Position.X, floorTopY + 0.08, cust.Position.Z) + fwd * 1.4, Vector3.new(cust.Position.X, floorTopY + 0.08, cust.Position.Z) + fwd * 5)
		carpet.Parent = container

		local trim = Instance.new("Part")
		trim.Name = "KarpetTrimEmas"
		trim.Anchored = true
		trim.CanCollide = false
		trim.CanQuery = false
		trim.Material = Enum.Material.Metal
		trim.Color = Color3.fromRGB(224, 180, 56)
		trim.Size = Vector3.new(7.2, 0.06, 4.8)
		trim.CFrame = carpet.CFrame * CFrame.new(0, -0.02, 0)
		trim.Parent = container
	end

	if opts.tarifPremium then
		local pPos = Vector3.new(emp.Position.X, floorTopY + 8.36, emp.Position.Z) + fwd * backWallF + right * 7.2
		local plaqueCf = CFrame.lookAt(pPos, pPos + fwd)

		local backing = Instance.new("Part")
		backing.Name = "PiagamMitraResmiFrame"
		backing.Anchored = true
		backing.CanCollide = false
		backing.CanQuery = false
		backing.Material = Enum.Material.Wood
		backing.Color = Color3.fromRGB(84, 50, 26)
		backing.Size = Vector3.new(3.04, 2.24, 0.08)
		backing.CFrame = plaqueCf * CFrame.new(0, 0, 0.04)
		backing.Parent = container

		local plaque = Instance.new("Part")
		plaque.Name = "PiagamMitraResmi"
		plaque.Anchored = true
		plaque.CanCollide = false
		plaque.Material = Enum.Material.Wood
		plaque.Color = Color3.fromRGB(108, 66, 36)
		plaque.Size = Vector3.new(2.8, 2.0, 0.14)
		plaque.CFrame = plaqueCf
		plaque.Parent = container

		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.CanvasSize = Vector2.new(320, 220)
		sg.Parent = plaque
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(250, 244, 222)
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(214, 166, 42)
		st.Thickness = 6
		st.Parent = bg
		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -20, 0, 52)
		title.Position = UDim2.fromOffset(10, 20)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBlack
		title.TextSize = 24
		title.TextColor3 = Color3.fromRGB(18, 86, 58)
		title.Text = "SERTIFIKAT MITRA RESMI"
		title.TextScaled = true
		title.Parent = bg
		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(1, -24, 0, 96)
		sub.Position = UDim2.fromOffset(12, 88)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamBold
		sub.TextSize = 18
		sub.TextWrapped = true
		sub.TextColor3 = Color3.fromRGB(64, 52, 36)
		sub.Text = "Batas Tarif Wajar +Rp1.000\nSetor ATM Gratis Admin (Rp0)"
		sub.Parent = bg
	end

	if opts.seriKilat then
		local strip = Instance.new("Part")
		strip.Name = "AksenSeriKilat"
		strip.Anchored = true
		strip.CanCollide = false
		strip.CanQuery = false
		strip.Material = Enum.Material.Neon
		strip.Color = Color3.fromRGB(48, 220, 146)
		strip.Size = Vector3.new(3.6, 0.08, 0.12)
		local mid = (emp.Position + cust.Position) * 0.5
		strip.CFrame = CFrame.lookAt(Vector3.new(mid.X, emp.Position.Y + 0.05, mid.Z) + fwd * 0.9, Vector3.new(mid.X, emp.Position.Y + 0.05, mid.Z) + fwd * 4)
		strip.Parent = container
	end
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

function PlotService.setCounterPromptStatus(
	plotIndex: number,
	counterIndex: number,
	hasCustomerReady: boolean,
	subtitle: string?,
	enabledOverride: boolean?
)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end
	local prompt = ensureCounterPrompt(plot, plotIndex, counterIndex)
	if not prompt then
		return
	end

	local isOwned = plotOwners[plotIndex] ~= nil
	if enabledOverride ~= nil then
		prompt.Enabled = isOwned and enabledOverride
	elseif counterIndex == 1 then
		prompt.Enabled = isOwned
	else
		local cFolder = getCounterFolder(plot, counterIndex)
		local isUnlocked = cFolder ~= nil and cFolder:GetAttribute("CounterUnlocked") == true
		prompt.Enabled = isOwned and isUnlocked
	end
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
				if hasTaggedParts then
					setExpansionNodeVisible(cFolder, isOpen, false)
				end
			end
		end
	end
end

local function updateStatusSignVisual(plot: Model, isClosed: boolean, hasOwnerOverride: boolean?)
	local isClaimed = if hasOwnerOverride ~= nil
		then hasOwnerOverride
		else ((tonumber(plot:GetAttribute("OwnerUserId")) or 0) ~= 0)
	plot:SetAttribute("RestMode", isClaimed and isClosed)

	local statusAnchor = plot:FindFirstChild("StatusSignAnchor")
	if statusAnchor then
		local prompt = statusAnchor:FindFirstChild("RestModePrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			if not isClaimed then
				prompt.ActionText = "Tutup Loket"
				prompt.ObjectText = "Status: KOSONG"
			elseif isClosed then
				prompt.ActionText = "Buka Loket"
				prompt.ObjectText = "Status: TUTUP"
			else
				prompt.ActionText = "Tutup Loket"
				prompt.ObjectText = "Status: BUKA"
			end
		end
	end

	local vis = plot:FindFirstChild("Stage0_StatusSignVisual", true)
	if not vis then
		return
	end
	local plaque = vis:FindFirstChild("StatusPlaque")
	if not plaque or not plaque:IsA("BasePart") then
		return
	end

	local statusMode: string
	local bgCol: Color3
	local titleText: string
	local subText: string
	local subCol: Color3

	if not isClaimed then
		statusMode = "KOSONG"
		bgCol = Color3.fromRGB(92, 102, 114)
		titleText = "KOSONG"
		subText = "SIAP DIKLAIM"
		subCol = Color3.fromRGB(224, 230, 238)
	elseif isClosed then
		statusMode = "TUTUP"
		bgCol = Color3.fromRGB(192, 54, 48)
		titleText = "TUTUP"
		subText = "SEDANG TUTUP"
		subCol = Color3.fromRGB(255, 236, 234)
	else
		statusMode = "BUKA"
		bgCol = Color3.fromRGB(22, 134, 76)
		titleText = "BUKA"
		subText = "MELAYANI PPOB"
		subCol = Color3.fromRGB(228, 255, 232)
	end

	plaque:SetAttribute("StatusMode", statusMode)

	for _, sg in ipairs(plaque:GetChildren()) do
		if sg:IsA("SurfaceGui") then
			local bg = sg:FindFirstChild("Background")
			if bg and bg:IsA("Frame") then
				bg.BackgroundColor3 = bgCol
				local t = bg:FindFirstChild("Title")
				if t and t:IsA("TextLabel") then
					t.AutoLocalize = false
					t.Text = titleText
					t.TextColor3 = Color3.fromRGB(255, 252, 236)
				end
				local s = bg:FindFirstChild("Subtitle")
				if s and s:IsA("TextLabel") then
					s.AutoLocalize = false
					s.Text = subText
					s.TextColor3 = subCol
				end
			end
		end
	end
end

function PlotService.setRestMode(plotIndex: number, isRest: boolean)
	local prev = plotRestMode[plotIndex] == true
	plotRestMode[plotIndex] = isRest
	local owner = plotOwners[plotIndex]
	local plot = PlotService.getPlotModel(plotIndex)
	if plot then
		updateStatusSignVisual(plot, isRest, owner ~= nil)
	end
	if prev ~= isRest and isRealPlayer(owner) then
		for _, cb in ipairs(restModeListeners) do
			task.spawn(cb, owner, plotIndex, isRest)
		end
	end
end

function PlotService.setLoketClosed(player: Player, wantClosed: boolean?): (boolean, boolean?)
	local plotIndex = playerToPlot[player]
	if not plotIndex then
		return false, nil
	end
	local now = os.clock()
	local last = lastRestToggleAt[player] or 0
	if now - last < REST_TOGGLE_COOLDOWN_SEC then
		return false, plotRestMode[plotIndex] == true
	end
	lastRestToggleAt[player] = now

	local nextClosed = if typeof(wantClosed) == "boolean" then wantClosed else not (plotRestMode[plotIndex] == true)
	plotRestMode[plotIndex] = nextClosed
	local plot = PlotService.getPlotModel(plotIndex)
	if plot then
		updateStatusSignVisual(plot, nextClosed, true)
	end
	for _, cb in ipairs(restModeListeners) do
		task.spawn(cb, player, plotIndex, nextClosed)
	end
	return true, nextClosed
end

function PlotService.toggleRestMode(player: Player): (boolean, boolean?)
	return PlotService.setLoketClosed(player, nil)
end

local function ensureRestModePrompt(plot: Model, plotIndex: number): ProximityPrompt?
	local statusAnchor = plot:FindFirstChild("StatusSignAnchor")
	if not statusAnchor or not statusAnchor:IsA("BasePart") then
		return nil
	end

	local prompt = statusAnchor:FindFirstChild("RestModePrompt") :: ProximityPrompt?
	if not prompt then
		local newPrompt = Instance.new("ProximityPrompt")
		newPrompt.Name = "RestModePrompt"
		newPrompt.ActionText = "Tutup Loket"
		newPrompt.ObjectText = "Status: BUKA"
		newPrompt.KeyboardKeyCode = Enum.KeyCode.E
		newPrompt.HoldDuration = 0
		newPrompt.MaxActivationDistance = 13.5
		newPrompt.ClickablePrompt = false
		newPrompt.RequiresLineOfSight = false
		newPrompt.Enabled = false
		newPrompt.Parent = statusAnchor
		prompt = newPrompt
	end

	if prompt then
		prompt.MaxActivationDistance = 13.5
	end

	if prompt and prompt:GetAttribute("PlotServiceBound") ~= true then
		prompt:SetAttribute("PlotServiceBound", true)
		prompt.ClickablePrompt = false
		prompt.Triggered:Connect(function(triggerPlayer: Player)
			if plotOwners[plotIndex] ~= triggerPlayer then
				return
			end
			local nearOk = PlotService.isPlayerNearPlotAnchor(triggerPlayer, "StatusSignAnchor", 14.5)
			if not nearOk then
				return
			end
			PlotService.toggleRestMode(triggerPlayer)
		end)
	end

	return prompt
end

function PlotService.setPrinterVisualState(plotIndex: number, counterIndex: number, status: "ok" | "printing" | "jammed")
	local cFolder = PlotService.getCounterFolder(plotIndex, counterIndex)
	if not cFolder then
		return
	end
	local printerAnchor = cFolder:FindFirstChild("PrinterAnchor")
	local activePrinter = printerAnchor and printerAnchor:FindFirstChild("ActivePrinter")
	if not activePrinter then
		return
	end
	activePrinter:SetAttribute("PrinterStatus", status)
	local led = activePrinter:FindFirstChild("StatusLED", true)
	if led and led:IsA("BasePart") then
		if status == "jammed" then
			led.Color = Color3.fromRGB(235, 52, 52)
		elseif status == "printing" then
			led.Color = Color3.fromRGB(245, 178, 38)
		else
			led.Color = Color3.fromRGB(46, 204, 113)
		end
	end
end

function PlotService.setRouterVisualStatus(plotIndex: number, isDown: boolean)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end
	plot:SetAttribute("RouterDown", isDown)
	local wallBox = plot:FindFirstChild("Stage0_RouterWallBox", true)
	if wallBox then
		local statusLed = wallBox:FindFirstChild("StatusLED", true)
		if statusLed and statusLed:IsA("BasePart") then
			statusLed.Color = if isDown then Color3.fromRGB(235, 52, 52) else Color3.fromRGB(46, 214, 114)
		end
		local sigLed = wallBox:FindFirstChild("SignalLED", true)
		if sigLed and sigLed:IsA("BasePart") then
			sigLed.Color = if isDown then Color3.fromRGB(245, 150, 38) else Color3.fromRGB(58, 178, 242)
		end
	end
	local routerAnchor = plot:FindFirstChild("RouterAnchor")
	if routerAnchor then
		local mounted = routerAnchor:FindFirstChild("ActiveRouter")
		if mounted then
			local led = mounted:FindFirstChild("StatusLED", true)
			if led and led:IsA("BasePart") then
				led.Color = if isDown then Color3.fromRGB(235, 52, 52) else Color3.fromRGB(46, 214, 114)
			end
		end
	end
end

function PlotService.setPlotInteriorLightsDimmed(plotIndex: number, dimmed: boolean)
	plotLightsDimmed[plotIndex] = dimmed
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end
	plot:SetAttribute("MCBTripped", dimmed)

	for _, desc in ipairs(plot:GetDescendants()) do
		if desc:IsA("Light") then
			local origB = desc:GetAttribute("OrigPlotLightBrightness")
			local origE = desc:GetAttribute("OrigPlotLightEnabled")
			if typeof(origB) ~= "number" then
				origB = desc.Brightness
				desc:SetAttribute("OrigPlotLightBrightness", origB)
			end
			if typeof(origE) ~= "boolean" then
				origE = desc.Enabled
				desc:SetAttribute("OrigPlotLightEnabled", origE)
			end
			if dimmed then
				desc.Brightness = math.min(0.08, (origB :: number) * 0.12)
				desc.Enabled = false
			else
				desc.Brightness = origB :: number
				desc.Enabled = origE :: boolean
			end
		end
	end

	local mcbBox = plot:FindFirstChild("Stage0_MCBBoxVisual", true)
	if mcbBox then
		local led = mcbBox:FindFirstChild("MCBLed", true)
		if led and led:IsA("BasePart") then
			led.Color = if dimmed then Color3.fromRGB(235, 52, 52) else Color3.fromRGB(46, 214, 114)
		end
		for i = 1, 3 do
			local sw = mcbBox:FindFirstChild("MCBSwitch_" .. tostring(i), true)
			if sw and sw:IsA("BasePart") then
				sw.Color = if dimmed then Color3.fromRGB(204, 58, 52) else Color3.fromRGB(38, 86, 152)
			end
		end
	end
end

function PlotService.setCashTrayVisual(plotIndex: number, counterIndex: number, amount: number)
	local cFolder = PlotService.getCounterFolder(plotIndex, counterIndex)
	if not cFolder then
		return
	end

	local cleanAmount = math.max(0, math.floor(amount))
	cFolder:SetAttribute("TrayCash", cleanAmount)

	local trayAnchor = cFolder:FindFirstChild("CashTrayAnchor")
	if trayAnchor and trayAnchor:IsA("BasePart") then
		if cleanAmount <= 0 then
			local oldStack = trayAnchor:FindFirstChild("CashStackVisual")
			if oldStack then
				oldStack:Destroy()
			end
		else
			local wantedPrefabName = if cleanAmount >= 40000 then "cash_stack_big" else "cash_stack_small"
			local existing = trayAnchor:FindFirstChild("CashStackVisual")
			if not existing or existing:GetAttribute("PrefabName") ~= wantedPrefabName then
				local prefab = findAssetPrefab("Misc", wantedPrefabName, nil, nil, nil)
				local mounted = mountModelAtCFrame(trayAnchor, prefab, trayAnchor.CFrame, "CashStackVisual")
				if mounted then
					mounted:SetAttribute("PrefabName", wantedPrefabName)
				end
			end
		end
	end

	local collectPad = cFolder:FindFirstChild("CollectPad")
	if collectPad and collectPad:IsA("BasePart") then
		local prompt = collectPad:FindFirstChild("CollectPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			local hasOwner = plotOwners[plotIndex] ~= nil
			prompt.Enabled = hasOwner and cleanAmount > 0
			prompt.ActionText = "Ambil Komisi Kasir"
			prompt.ObjectText = if cleanAmount > 0
				then ("Nampan Loket " .. tostring(counterIndex) .. " • " .. FormatUtil.formatRupiah(cleanAmount))
				else "Nampan Kas Karyawan"
		end
	end
end

local function ensurePaperExitOnPrinter(printerModel: Model)
	if not printerModel:FindFirstChild("PaperExit", true) then
		local body = printerModel:FindFirstChild("PrinterBody") or printerModel.PrimaryPart or printerModel:FindFirstChildWhichIsA("BasePart", true)
		if body and body:IsA("BasePart") then
			local att = Instance.new("Attachment")
			att.Name = "PaperExit"
			att.Position = Vector3.new(0, body.Size.Y * 0.5 + 0.05, 0)
			att.Parent = body
		end
	end
end

local function syncCounterEquipment(plot: Model, plotIndex: number, counterIndex: number, revealed: boolean, upgrades: any?)
	local counterFolder = getCounterFolder(plot, counterIndex)
	if not counterFolder then
		return
	end

	local staticEq = counterFolder:FindFirstChild("MountedEquipment")
	if staticEq then
		staticEq:Destroy()
	end

	-- Sembunyikan blok placeholder statis PC/Printer di ExpansionWing_1/2 saat ActivePC/ActivePrinter dipasang
	if counterIndex == 2 or counterIndex == 3 then
		local expZones = plot:FindFirstChild("ExpansionZones")
		local wingName = if counterIndex == 2 then "ExpansionWing_1" else "ExpansionWing_2"
		local prefix = if counterIndex == 2 then "Wing1_" else "Wing2_"
		local wing = expZones and expZones:FindFirstChild(wingName)
		if wing then
			for _, placeholderName in ipairs({ prefix .. "Monitor", prefix .. "Printer" }) do
				local ph = wing:FindFirstChild(placeholderName)
				if ph and ph:IsA("BasePart") then
					ph:SetAttribute("OrigTransparency", 1)
					ph:SetAttribute("OrigCanCollide", false)
					ph:SetAttribute("OrigCanQuery", false)
					ph.Transparency = 1
					ph.CanCollide = false
					ph.CanQuery = false
				end
			end
		end
	end

	local pcLevel = if upgrades then (tonumber(upgrades.pc_level) or 1) else 1
	local printerLevel = if upgrades then (tonumber(upgrades.printer_level) or 1) else 1
	local qrisUnlock = if upgrades then (tonumber(upgrades.qris_unlock) or 0) else 0

	local pcAnchor = counterFolder:FindFirstChild("PCAnchor")
	if pcAnchor and pcAnchor:IsA("BasePart") then
		if revealed and upgrades then
			local pcCfg = (UpgradesConfig :: any).pc_level
			local pcTier = pcCfg and pcCfg.tiers and (pcCfg.tiers[pcLevel] or pcCfg.tiers[1])
			local preferredPc = (pcTier and pcTier.asset) or ("pc_" .. tostring(pcLevel))
			local pcPrefab = findAssetPrefab("Computers", preferredPc, "pc_", pcLevel, "pc_level_")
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
		if revealed and upgrades then
			local prCfg = (UpgradesConfig :: any).printer_level
			local printerTier = prCfg and prCfg.tiers and (prCfg.tiers[printerLevel] or prCfg.tiers[1])
			local preferredPr = (printerTier and printerTier.asset) or ("printer_" .. tostring(printerLevel))
			local printerPrefab = findAssetPrefab("Printers", preferredPr, "printer_", printerLevel, "printer_level_")
			local mounted = mountModelAtCFrame(printerAnchor, printerPrefab, printerAnchor.CFrame, "ActivePrinter")
			if mounted then
				ensurePaperExitOnPrinter(mounted)
			end
		else
			local activePrinter = printerAnchor:FindFirstChild("ActivePrinter")
			if activePrinter then
				activePrinter:Destroy()
			end
		end
	end

	-- QRIS Standee di Counter saat qris_unlock >= 1
	local qrisAnchor = counterFolder:FindFirstChild("QRISAnchor")
	if qrisAnchor and qrisAnchor:IsA("BasePart") then
		if revealed and upgrades and qrisUnlock >= 1 then
			local qrisPrefab = findAssetPrefab("Misc", "qris_standee", nil, nil, nil)
			mountModelAtCFrame(qrisAnchor, qrisPrefab, qrisAnchor.CFrame, "ActiveQRIS")
		else
			local activeQris = qrisAnchor:FindFirstChild("ActiveQRIS")
			if activeQris then
				activeQris:Destroy()
			end
		end
	end

	-- Pastikan CashierPromptAnchor & CounterPrompt tersedia saat Counter terbuka
	local activeUnlocked = revealed and upgrades ~= nil and PlotService.isCounterUnlocked(upgrades, counterIndex)
	counterFolder:SetAttribute("CounterUnlocked", counterIndex == 1 or activeUnlocked)
	if revealed then
		local prompt = ensureCounterPrompt(plot, plotIndex, counterIndex)
		if prompt then
			if counterIndex == 1 then
				prompt.Enabled = plotOwners[plotIndex] ~= nil
			else
				local hasEmployee = counterFolder:GetAttribute("HasEmployee") == true
				prompt.Enabled = plotOwners[plotIndex] ~= nil and activeUnlocked and not hasEmployee
			end
		end
	else
		local promptHost = counterFolder:FindFirstChild("CashierPromptAnchor")
		local prompt = promptHost and promptHost:FindFirstChild("CounterPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = false
		end
	end
end

local function computeSeatingMountCFrame(plot: Model): CFrame?
	local seatFolder = plot:FindFirstChild("SeatNodes")
	if not seatFolder then
		return nil
	end
	local s1 = seatFolder:FindFirstChild("SeatNode_01")
	local s4 = seatFolder:FindFirstChild("SeatNode_04")
	local s5 = seatFolder:FindFirstChild("SeatNode_05")
	local s8 = seatFolder:FindFirstChild("SeatNode_08")
	if not (s1 and s1:IsA("BasePart")) then
		return nil
	end

	local row1Pos = if s4 and s4:IsA("BasePart") then (s1.Position + s4.Position) * 0.5 else s1.Position
	local floorY = s1.Position.Y - s1.Size.Y * 0.5
	local pg = plot:FindFirstChild("PlotGround")
	if pg and pg:IsA("BasePart") then
		floorY = math.max(floorY, pg.Position.Y + pg.Size.Y * 0.5)
	end
	local basePos = Vector3.new(row1Pos.X, floorY, row1Pos.Z)

	-- Arah LookVector (-Z lokal prefab seating_2/3) menuju barisan kedua (SeatNode_05..08)
	local lookDir = Vector3.new(s1.CFrame.LookVector.X, 0, s1.CFrame.LookVector.Z)
	if s5 and s5:IsA("BasePart") then
		local row2Pos = if s8 and s8:IsA("BasePart") then (s5.Position + s8.Position) * 0.5 else s5.Position
		local delta = Vector3.new(row2Pos.X - row1Pos.X, 0, row2Pos.Z - row1Pos.Z)
		if delta.Magnitude > 0.25 then
			lookDir = delta.Unit
		end
	end
	if lookDir.Magnitude < 0.01 then
		lookDir = Vector3.new(0, 0, -1)
	else
		lookDir = lookDir.Unit
	end

	return CFrame.lookAt(basePos, basePos + lookDir)
end

local function syncACMount(plot: Model, visualMounts: Instance, acLevel: number)
	local acMount = visualMounts:FindFirstChild("AC")
	if not acMount then
		return
	end
	acMount:ClearAllChildren()
	if acLevel <= 0 then
		return
	end

	local acSlots = plot:FindFirstChild("ACSlots")
	local acSlot1 = acSlots and acSlots:FindFirstChild("ACSlot_1")
	local acSlot2 = acSlots and acSlots:FindFirstChild("ACSlot_2")

	local pg = plot:FindFirstChild("PlotGround")
	local floorY = if pg and pg:IsA("BasePart") then (pg.Position.Y + pg.Size.Y * 0.5 + 0.12) else 0.62

	if acLevel == 1 then
		local fanPrefab = findAssetPrefab("AC", "ac_1", "ac_", 1, nil)
		if fanPrefab and acSlot1 and acSlot1:IsA("BasePart") then
			local targetCf = acSlot1.CFrame
			if targetCf.Position.Y - floorY > 2.5 then
				-- Proyeksi kipas angin berdiri agar menapak rapi di lantai, bukan melayang di dinding
				local groundedPos = Vector3.new(targetCf.Position.X, floorY, targetCf.Position.Z)
				targetCf = CFrame.new(groundedPos) * targetCf.Rotation
			end
			mountModelAtCFrame(acMount, fanPrefab, targetCf, "ActiveAC_1")
		end
	elseif acLevel == 2 then
		local ac2Prefab = findAssetPrefab("AC", "ac_2", "ac_", 2, nil)
		if ac2Prefab and acSlot1 and acSlot1:IsA("BasePart") then
			mountModelAtCFrame(acMount, ac2Prefab, acSlot1.CFrame, "ActiveAC_1")
		end
	else
		local ac3Prefab = findAssetPrefab("AC", "ac_3", "ac_", 3, nil)
		local targetSlot = if acSlot2 and acSlot2:IsA("BasePart") then acSlot2 elseif acSlot1 and acSlot1:IsA("BasePart") then acSlot1 else nil
		if ac3Prefab and targetSlot then
			local mounted = mountModelAtCFrame(acMount, ac3Prefab, targetSlot.CFrame, "ActiveAC_2")
			if mounted then
				local purifierBody = mounted:FindFirstChild("PurifierBody", true)
				local purifierTop = mounted:FindFirstChild("PurifierTop", true)
				if purifierBody and purifierBody:IsA("BasePart") then
					local bodyPos = purifierBody.Position
					local bodyY = floorY + purifierBody.Size.Y * 0.5
					purifierBody.CFrame = CFrame.new(bodyPos.X, bodyY, bodyPos.Z) * purifierBody.CFrame.Rotation
					if purifierTop and purifierTop:IsA("BasePart") then
						local topPos = purifierTop.Position
						local topY = floorY + purifierBody.Size.Y + purifierTop.Size.Y * 0.5
						purifierTop.CFrame = CFrame.new(topPos.X, topY, topPos.Z) * purifierTop.CFrame.Rotation
					end
				end
			end
		end
		if acSlot1 and acSlot1:IsA("BasePart") and acSlot1 ~= targetSlot then
			local ac2Prefab = findAssetPrefab("AC", "ac_2", "ac_", 2, nil)
			if ac2Prefab then
				mountModelAtCFrame(acMount, ac2Prefab, acSlot1.CFrame, "ActiveAC_1")
			end
		end
	end
end

local function setStaticWaitingChairsVisible(plot: Model, visible: boolean)
	local csp = plot:FindFirstChild("CreatorStoreProps")
	if not csp then
		return
	end
	for i = 1, 4 do
		local chair = csp:FindFirstChild("KursiTunggu" .. tostring(i))
		if chair then
			setExpansionNodeVisible(chair, visible, false)
		end
	end
end

local function syncSeatingMount(plot: Model, visualMounts: Instance, seatingLevel: number)
	setStaticWaitingChairsVisible(plot, seatingLevel <= 0)
	local seatingMount = visualMounts:FindFirstChild("Seating")
	if not seatingMount then
		return
	end
	seatingMount:ClearAllChildren()
	if seatingLevel <= 0 then
		return
	end

	local clampedLv = math.clamp(math.floor(seatingLevel), 1, 3)
	local seatCfg = (UpgradesConfig :: any).seating_level
	local seatTier = seatCfg and seatCfg.tiers and seatCfg.tiers[clampedLv]
	local preferredName = (seatTier and seatTier.asset) or ("seating_" .. tostring(clampedLv))
	local seatPrefab = findAssetPrefab("Seating", preferredName, "seating_", clampedLv, nil)
	local mountCf = computeSeatingMountCFrame(plot)
	if seatPrefab and mountCf then
		mountModelAtCFrame(seatingMount, seatPrefab, mountCf, "ActiveSeating")
	end
end

local function syncRouterMount(plot: Model, upgrades: any)
	local routerAnchor = plot:FindFirstChild("RouterAnchor")
	if not routerAnchor or not routerAnchor:IsA("BasePart") then
		return
	end
	local hasBackup = (tonumber(upgrades.router_backup) or 0) >= 1 or (tonumber(upgrades.wifi_router) or 1) >= 2
	plot:SetAttribute("HasRouterBackup", hasBackup)
	if hasBackup then
		-- Pasang router backup tambahan di samping kotak router dinding jika belum ada
		if not routerAnchor:FindFirstChild("ActiveRouter") then
			local prefab = findAssetPrefab("Misc", "router_box", nil, nil, nil)
			if prefab then
				mountModelAtCFrame(routerAnchor, prefab, routerAnchor.CFrame * CFrame.new(1.75, 0, 0), "ActiveRouter")
			end
		end
	else
		local old = routerAnchor:FindFirstChild("ActiveRouter")
		if old then
			old:Destroy()
		end
	end
end

function PlotService.applyUpgrades(plotIndex: number, upgrades: Types.UpgradeLevels)
	local plot = PlotService.getPlotModel(plotIndex)
	if not plot then
		return
	end

	local upgAny = upgrades :: any
	local plotExpand = tonumber(upgAny.plot_expand) or 0
	local signLevel = tonumber(upgAny.sign_level) or 0
	local acLevel = tonumber(upgAny.ac_level) or 0
	local seatingLevel = tonumber(upgAny.seating_level) or 0

	-- 1. Toggle lahan ekspansi kavling 68x56 (LahanEkspansi_1/2 vs ExpansionWing_1/2)
	applyExpansionZones(plot, plotExpand)

	local visualMounts = plot:FindFirstChild("VisualMounts")
	if visualMounts then
		-- 2. Bangunan fallback: JANGAN timpa bila plot sudah punya arsitektur Studio asli (HasBuiltArchitecture = true)!
		if plot:GetAttribute("HasBuiltArchitecture") ~= true then
			local buildingMount = visualMounts:FindFirstChild("Building")
			local basePivot = plot.PrimaryPart
			if buildingMount and basePivot then
				local expandCfg = (UpgradesConfig :: any).plot_expand
				local expandTier = expandCfg and expandCfg.tiers and (expandCfg.tiers[plotExpand] or expandCfg.tiers[0])
				local buildingAssetName = (expandTier and expandTier.asset) or ("plot_expand_" .. tostring(plotExpand))
				local buildingPrefab = findAssetPrefab("Buildings", buildingAssetName, "plot_expand_", plotExpand, nil)
				if buildingPrefab then
					local plotOriginCf = basePivot.CFrame * CFrame.new(0, -0.15, -8.5)
					mountModelAtCFrame(buildingMount, buildingPrefab, plotOriginCf, "ActiveBuilding")
				end
			end
		end

		-- 3. Papan Nama (sign_0..4 -> SignSlot / SignAnchor; selalu jaga CustomLoketName!)
		local signMount = visualMounts:FindFirstChild("Sign")
		local signSlot = plot:FindFirstChild("SignSlot") or plot:FindFirstChild("SignAnchor")
		if signMount and signSlot and signSlot:IsA("BasePart") then
			for _, child in ipairs(signMount:GetChildren()) do
				if child.Name ~= "ActiveSign" then
					child:Destroy()
				end
			end
			local signCfg = (UpgradesConfig :: any).sign_level
			local signTier = signCfg and signCfg.tiers and signCfg.tiers[signLevel]
			local signAssetName = (signTier and signTier.asset) or ("sign_" .. tostring(signLevel))
			local signPrefab = findAssetPrefab("Signs", signAssetName, "sign_", signLevel, "sign_level_")
			mountModelAtCFrame(signMount, signPrefab, signSlot.CFrame, "ActiveSign")
		end

		-- 4. AC / Kipas Angin (ac_1..3 -> ACSlot_1..2)
		syncACMount(plot, visualMounts, acLevel)

		-- 5. Kursi Tunggu (seating_1..3 -> SeatNode_01..08)
		syncSeatingMount(plot, visualMounts, seatingLevel)
	end

	-- 6. Router Backup visual
	syncRouterMount(plot, upgAny)

	-- 7. Segarkan teks nama loket pemain & nama gang di ActiveSign + PapanDepanKasir
	PlotService.refreshPlotSignage(plotIndex)

	-- 8. PC, Printer, QRIS Standee & CashierPrompt di Counter_1..3
	local c2Revealed = plotExpand >= 1 or PlotService.isCounterUnlocked(upgAny, 2)
	local c3Revealed = plotExpand >= 2 or PlotService.isCounterUnlocked(upgAny, 3)
	syncCounterEquipment(plot, plotIndex, 1, true, upgAny)
	syncCounterEquipment(plot, plotIndex, 2, c2Revealed, upgAny)
	syncCounterEquipment(plot, plotIndex, 3, c3Revealed, upgAny)

	-- Re-apply MCB dim state jika listrik sedang jeglek saat upgrade dibeli
	if plotLightsDimmed[plotIndex] then
		PlotService.setPlotInteriorLightsDimmed(plotIndex, true)
	end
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
	syncCounterEquipment(plot, plotIndex, 1, false, nil)
	syncCounterEquipment(plot, plotIndex, 2, false, nil)
	syncCounterEquipment(plot, plotIndex, 3, false, nil)
	syncRouterMount(plot, {})
	PlotService.setCashTrayVisual(plotIndex, 1, 0)
	PlotService.setCashTrayVisual(plotIndex, 2, 0)
	PlotService.setCashTrayVisual(plotIndex, 3, 0)
	PlotService.setPrinterVisualState(plotIndex, 1, "ok")
	PlotService.setPrinterVisualState(plotIndex, 2, "ok")
	PlotService.setPrinterVisualState(plotIndex, 3, "ok")
	PlotService.setRestMode(plotIndex, false)
	PlotService.setPlotInteriorLightsDimmed(plotIndex, false)
	PlotService.setRouterVisualStatus(plotIndex, false)

	local restPrompt = ensureRestModePrompt(plot, plotIndex)
	if restPrompt then
		restPrompt.Enabled = false
	end

	local visualMounts = plot:FindFirstChild("VisualMounts")
	if visualMounts then
		if plot:GetAttribute("HasBuiltArchitecture") ~= true then
			local buildingMount = visualMounts:FindFirstChild("Building")
			local basePivot = plot.PrimaryPart
			if buildingMount and basePivot then
				local prefab = findAssetPrefab("Buildings", "plot_expand_0", "plot_expand_", 0, nil)
				if prefab then
					local plotOriginCf = basePivot.CFrame * CFrame.new(0, -0.15, -8.5)
					mountModelAtCFrame(buildingMount, prefab, plotOriginCf, "ActiveBuilding")
				end
			end
		end
		local signMount = visualMounts:FindFirstChild("Sign")
		local signSlot = plot:FindFirstChild("SignSlot") or plot:FindFirstChild("SignAnchor")
		if signMount and signSlot and signSlot:IsA("BasePart") then
			for _, child in ipairs(signMount:GetChildren()) do
				if child.Name ~= "ActiveSign" then
					child:Destroy()
				end
			end
			local signPrefab = findAssetPrefab("Signs", "sign_0", "sign_", 0, "sign_level_")
			mountModelAtCFrame(signMount, signPrefab, signSlot.CFrame, "ActiveSign")
		end
		local acMount = visualMounts:FindFirstChild("AC")
		if acMount then
			acMount:ClearAllChildren()
		end
		local seatingMount = visualMounts:FindFirstChild("Seating")
		if seatingMount then
			seatingMount:ClearAllChildren()
		end
	end

	setStaticWaitingChairsVisible(plot, true)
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
		-- Jika seluruh kavling terisi oleh plot sintetis uji stres ketika pemain nyata baru masuk, bebaskan 1 plot sintetis!
		for idx = MAX_PLOT_SLOTS, 1, -1 do
			if syntheticOwnersByPlot[idx] ~= nil and PlotService.getPlotModel(idx) ~= nil then
				PlotService.teardownSyntheticPlotForTest(idx)
				if plotOwners[idx] == nil then
					chosenIndex = idx
					break
				end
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
	plot:SetAttribute("IsSyntheticOwner", false)
	plot:SetAttribute("CustomLoketName", plotCustomNames[chosenIndex])
	local monetMod = script.Parent:FindFirstChild("MonetizationService")
	local hasVipLoket = false
	if monetMod and monetMod:IsA("ModuleScript") then
		local okM, monetSvc = pcall(require, monetMod)
		if okM and typeof(monetSvc) == "table" and typeof(monetSvc.hasPass) == "function" then
			hasVipLoket = monetSvc.hasPass(player, "vip_loket") == true
		end
	end
	plot:SetAttribute("IsVIPLoket", hasVipLoket)

	AnalyticsService.logOnboardingStep(player, 2, "KlaimLoket", {
		plotIndex = chosenIndex,
	})
	AnalyticsService.logCustom(player, "plot_claimed", chosenIndex, {
		plotIndex = chosenIndex,
	})

	PlotService.setRestMode(chosenIndex, false)
	local restPrompt = ensureRestModePrompt(plot, chosenIndex)
	if restPrompt then
		restPrompt.Enabled = true
	end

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
	lastRestToggleAt[player] = nil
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
		plot:SetAttribute("IsSyntheticOwner", false)
		plot:SetAttribute("IsVIPLoket", false)
		plot:SetAttribute("ActiveEmployeeCount", 0)
		plot:SetAttribute("CustomLoketName", "")
		PlotService.setCounterPromptStatus(plotIndex, 1, false, "Loket Kosong", false)
		PlotService.setCounterPromptStatus(plotIndex, 2, false, "Loket Kosong", false)
		PlotService.setCounterPromptStatus(plotIndex, 3, false, "Loket Kosong", false)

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

local function resolveStressSiblingServices(): (any, any, any, any, any)
	local parentFolder = script.Parent
	local econMod = parentFolder:FindFirstChild("EconomyService")
	local disruptMod = parentFolder:FindFirstChild("DisruptionService")
	local custMod = parentFolder:FindFirstChild("CustomerService")
	local empMod = parentFolder:FindFirstChild("EmployeeService")
	local monetMod = parentFolder:FindFirstChild("MonetizationService")

	local econ = if econMod and econMod:IsA("ModuleScript") then require(econMod) else nil
	local disrupt = if disruptMod and disruptMod:IsA("ModuleScript") then require(disruptMod) else nil
	local cust = if custMod and custMod:IsA("ModuleScript") then require(custMod) else nil
	local emp = if empMod and empMod:IsA("ModuleScript") then require(empMod) else nil
	local monet = if monetMod and monetMod:IsA("ModuleScript") then require(monetMod) else nil
	return econ, disrupt, cust, emp, monet
end

-- Membersihkan satu plot sintetis secara menyeluruh kembali ke OwnerUserId == 0, default visual mounts, & 0 customer/employee.
function PlotService.teardownSyntheticPlotForTest(plotIndex: number): boolean
	if not RunService:IsStudio() then
		return false
	end
	if typeof(plotIndex) ~= "number" or plotIndex ~= plotIndex then
		return false
	end
	local idx = math.floor(plotIndex)
	local syntheticOwner = syntheticOwnersByPlot[idx]
	if not syntheticOwner then
		return false
	end
	if isRealPlayer(plotOwners[idx]) then
		return false
	end

	syntheticOwner.Parent = nil
	local econ, disrupt, cust, emp, monet = resolveStressSiblingServices()

	if emp and typeof(emp.unregisterPlot) == "function" then
		emp.unregisterPlot(idx)
	end
	if cust then
		if typeof(cust.clearPlotCustomers) == "function" then
			cust.clearPlotCustomers(idx)
		end
		if typeof(cust.unregisterPlot) == "function" then
			cust.unregisterPlot(idx)
		end
	end
	if disrupt then
		if typeof(disrupt.clearAllDisruptions) == "function" then
			disrupt.clearAllDisruptions(idx)
		end
		if typeof(disrupt.unregisterPlot) == "function" then
			disrupt.unregisterPlot(idx)
		end
	end
	if monet and typeof(monet.cleanupPlayer) == "function" then
		monet.cleanupPlayer(syntheticOwner)
	end
	if econ and typeof(econ.cleanupSyntheticPlayer) == "function" then
		econ.cleanupSyntheticPlayer(syntheticOwner)
	end

	syntheticOwnersByPlot[idx] = nil
	playerToPlot[syntheticOwner] = nil
	if plotOwners[idx] == syntheticOwner then
		plotOwners[idx] = nil
	end
	plotCustomNames[idx] = ""
	plotRestMode[idx] = false
	plotLightsDimmed[idx] = false

	local plot = PlotService.getPlotModel(idx)
	if plot then
		plot:SetAttribute("OwnerUserId", 0)
		plot:SetAttribute("IsSyntheticOwner", false)
		plot:SetAttribute("IsVIPLoket", false)
		plot:SetAttribute("ActiveEmployeeCount", 0)
		plot:SetAttribute("CustomLoketName", "")
		plot:SetAttribute("RestMode", false)
		PlotService.setCounterPromptStatus(idx, 1, false, "Loket Kosong", false)
		PlotService.setCounterPromptStatus(idx, 2, false, "Loket Kosong", false)
		PlotService.setCounterPromptStatus(idx, 3, false, "Loket Kosong", false)

		local visualMounts = plot:FindFirstChild("VisualMounts")
		if visualMounts then
			for _, mountFolder in ipairs(visualMounts:GetChildren()) do
				if plot:GetAttribute("HasBuiltArchitecture") ~= true or mountFolder.Name ~= "Building" then
					mountFolder:ClearAllChildren()
				end
			end
		end
		mountVacantPlotVisuals(idx, plot)
	end

	return true
end

-- Mengaktifkan plot kosong (mis. Plot_2..Plot_6) dengan pemilik sintetis (userId = -100 - plotIndex),
-- PlayerData penuh di EconomyService, kasir R15 aktif, antrean R15 CustomerService, EmployeeService, & DisruptionService.
function PlotService.activateSyntheticPlotForTest(
	plotIndex: number,
	opts: { [string]: any }?
): (boolean, { [string]: any }?)
	if not RunService:IsStudio() then
		return false, nil
	end
	if typeof(plotIndex) ~= "number" or plotIndex ~= plotIndex then
		return false, nil
	end
	local idx = math.floor(plotIndex)
	if idx < 1 or idx > MAX_PLOT_SLOTS then
		return false, nil
	end
	local plot = PlotService.getPlotModel(idx)
	if not plot then
		return false, nil
	end

	local existingOwner = plotOwners[idx]
	if existingOwner ~= nil then
		if isRealPlayer(existingOwner) then
			return false, nil
		end
		PlotService.teardownSyntheticPlotForTest(idx)
	end

	local econ, disrupt, cust, emp, monet = resolveStressSiblingServices()
	if not econ or not disrupt or not cust or not emp then
		return false, nil
	end

	local customOpts: { [string]: any } = if typeof(opts) == "table" then opts else {}
	local gangName = PlotService.getPlotGangName(idx)
	local syntheticUserId = -100 - idx
	local fallbackDisplay = "Juragan " .. gangName
	local displayName = if typeof(customOpts.displayName) == "string" and customOpts.displayName ~= ""
		then customOpts.displayName
		else fallbackDisplay

	local syntheticOwner = {
		UserId = syntheticUserId,
		Name = string.format("SyntheticOwner_Plot%d", idx),
		DisplayName = displayName,
		Parent = Players,
		Character = nil,
		IsSynthetic = true,
		PlotIndex = idx,
	}

	local data = econ.initSyntheticPlayer(syntheticOwner, customOpts)
	plotOwners[idx] = syntheticOwner
	playerToPlot[syntheticOwner] = idx
	syntheticOwnersByPlot[idx] = syntheticOwner
	plotCustomNames[idx] = data.loketName

	plot:SetAttribute("OwnerUserId", syntheticUserId)
	plot:SetAttribute("IsSyntheticOwner", true)
	plot:SetAttribute("IsVIPLoket", customOpts.vipLoket == true)
	plot:SetAttribute("CustomLoketName", data.loketName)

	PlotService.setRestMode(idx, false)
	local restPrompt = ensureRestModePrompt(plot, idx)
	if restPrompt then
		restPrompt.Enabled = false
	end

	PlotService.applyUpgrades(idx, data.upgrades)
	PlotService.setPlotCustomLoketName(idx, data.loketName)

	if monet and typeof(monet.setDraftPassForTest) == "function" then
		if customOpts.vipLoket == true then
			monet.setDraftPassForTest(syntheticOwner, "vip_loket", true)
		end
		if customOpts.autoCollect == true then
			monet.setDraftPassForTest(syntheticOwner, "auto_collect", true)
		end
		if customOpts.extraEmployee == true then
			monet.setDraftPassForTest(syntheticOwner, "extra_employee", true)
		end
	end

	disrupt.registerPlot(idx, syntheticOwner)
	cust.registerPlot(idx, syntheticOwner)
	emp.registerPlot(idx, syntheticOwner)

	local initialCustomers = if typeof(customOpts.initialCustomers) == "number"
		then math.clamp(math.floor(customOpts.initialCustomers), 0, 6)
		else 3
	local spawnedIds: { string } = {}
	for cNum = 1, initialCustomers do
		local spawnedPayload = cust.spawnTestCustomer(idx, {
			immediate = (cNum == 1),
			replaceCounter = false,
		})
		if typeof(spawnedPayload) == "table" and typeof(spawnedPayload.id) == "string" then
			table.insert(spawnedIds, spawnedPayload.id)
		end
	end

	local attrEmpCount = tonumber(plot:GetAttribute("ActiveEmployeeCount")) or 0
	local activeEmpCount = if typeof(emp.getActiveEmployeeCount) == "function"
		then emp.getActiveEmployeeCount(idx)
		else attrEmpCount

	return true, {
		plotIndex = idx,
		userId = syntheticUserId,
		loketName = data.loketName,
		gangName = gangName,
		activeEmployees = activeEmpCount,
		spawnedCustomers = #spawnedIds,
	}
end

-- Membersihkan seluruh plot sintetis non-pemain sekaligus dan mengembalikan jumlah plot yang dibersihkan.
function PlotService.teardownAllSyntheticPlotsForTest(): number
	if not RunService:IsStudio() then
		return 0
	end
	local cleanedCount = 0
	for idx = 1, MAX_PLOT_SLOTS do
		if syntheticOwnersByPlot[idx] ~= nil then
			if PlotService.teardownSyntheticPlotForTest(idx) then
				cleanedCount += 1
			end
		end
	end
	return cleanedCount
end

function PlotService.init()
	for idx = 1, MAX_PLOT_SLOTS do
		plotCustomNames[idx] = ""
		plotRestMode[idx] = false
		plotLightsDimmed[idx] = false
		local plot = PlotService.getPlotModel(idx)
		if plot then
			plot:SetAttribute("OwnerUserId", 0)
			plot:SetAttribute("IsSyntheticOwner", false)
			plot:SetAttribute("IsVIPLoket", false)
			plot:SetAttribute("ActiveEmployeeCount", 0)
			plot:SetAttribute("CustomLoketName", "")
			plot:SetAttribute("RestMode", false)
			ensureCounterPrompt(plot, idx, 1)
			ensureCounterPrompt(plot, idx, 2)
			ensureCounterPrompt(plot, idx, 3)
			ensureRestModePrompt(plot, idx)
			mountVacantPlotVisuals(idx, plot)
		end
	end
end

return PlotService
