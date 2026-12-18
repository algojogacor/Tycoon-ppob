--!strict
-- DisruptionService.luau
-- Mengelola 4 gangguan fisik khas loket PPOB Indonesia secara 100% server-authoritative:
-- PC_STALLED (PC nge-freeze), PRINTER_JAMMED (kertas macet + cameo model kucing_tidur di atas printer!),
-- ROUTER_DOWN (koneksi router putus di RouterAnchor, dimitigasi router_backup),
-- dan MCB_JEGLEK (listrik loket turun & lampu meredup, di-reset lewat MCBAnchor.MCBPrompt / RequestFixMachine, dimitigasi stabilizer_listrik).
-- Menjamin nol gangguan pada 2 transaksi onboarding pertama pemain baru!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local UpgradesConfig = require(ReplicatedStorage.Shared.Config.UpgradesConfig)

local PlotService = require(script.Parent.PlotService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local AnalyticsService = require(script.Parent.AnalyticsService)

local DisruptionService = {}

export type DisruptionKind = "PC_STALLED" | "PRINTER_JAMMED" | "ROUTER_DOWN" | "MCB_JEGLEK"

export type ActiveDisruptionInfo = {
	kind: DisruptionKind,
	active: boolean,
	counterIndex: number,
	label: string,
	actionHint: string,
	tapsDone: number,
	tapsRequired: number,
	clicksRequired: number,
	clicksRemaining: number,
	hasCatCameo: boolean,
	mitigated: boolean,
	startedAt: number,
}

type PlotDisruptionState = {
	plotIndex: number,
	owner: any,
	active: { [string]: ActiveDisruptionInfo }, -- key = DisruptionKind
	lastResolvedAt: number,
	lastAmbientRollAt: number,
}

local MIN_TUTORIALS_BEFORE_DISRUPTION = 2
local DEFAULT_COOLDOWN_SEC = 28
local AMBIENT_TICK_SEC = 12
local FIX_RATE_LIMIT_SEC = 0.12

local DEFAULT_SPECS: {
	[string]: {
		label: string,
		actionHint: string,
		baseChance: number,
		tapsRequired: number,
		toastStart: string,
		toastFixed: string,
	},
} = {
	PC_STALLED = {
		label = "PC Loket Nge-Freeze",
		actionHint = "Klik 'Perbaiki PC' untuk gebrak & refresh!",
		baseChance = 0.12,
		tapsRequired = 2,
		toastStart = "Waduh! Komputer loket nge-freeze! Klik 'Perbaiki PC' untuk refresh!",
		toastFixed = "Mantap! Komputer loket lancar lagi!",
	},
	PRINTER_JAMMED = {
		label = "Printer Macet (Kucing Tidur!)",
		actionHint = "Usir kucing pelan & tarik kertas printer!",
		baseChance = 0.12,
		tapsRequired = 2,
		toastStart = "Astaga! Kucing kampung tidur di atas printer, kertas jadi macet! Usir & tarik kertas!",
		toastFixed = "Kucingnya sudah minggir & kertas printer beres! Cetak lanjut!",
	},
	ROUTER_DOWN = {
		label = "Router Wi-Fi Putus",
		actionHint = "Restart kotak Router di dinding belakang kasir!",
		baseChance = 0.08,
		tapsRequired = 1,
		toastStart = "Koneksi Router Wi-Fi putus! QRIS & proses PC terganggu — restart Router di dinding!",
		toastFixed = "Sinyal Wi-Fi loket kembali kencang! QRIS & PC siap!",
	},
	MCB_JEGLEK = {
		label = "Listrik MCB Jeglek!",
		actionHint = "Naikkan saklar MCB di dinding belakang kasir!",
		baseChance = 0.06,
		tapsRequired = 1,
		toastStart = "JEGLEK! Listrik loket padam! Naikkan saklar MCB di kotak listrik dinding!",
		toastFixed = "Byar! Listrik loket nyala lagi! Semua alat siap beroperasi!",
	},
}

local initialized = false
local remotesFolder: Folder? = nil
local cachedExternalConfig: any? = nil
local externalConfigChecked = false

local plotStates: { [number]: PlotDisruptionState } = {}
local lastFixTapAt: { [any]: number } = {}
local fixedListeners: { (any, number, DisruptionKind, number) -> () } = {}
local changedListeners: { (any, number) -> () } = {}
local rng = Random.new()

local function isRealPlayer(p: any): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function isSyntheticOwner(p: any): boolean
	return typeof(p) == "table" and p.IsSynthetic == true
end

local function getExternalConfig(): any?
	if externalConfigChecked then
		return cachedExternalConfig
	end
	externalConfigChecked = true
	local configFolder = ReplicatedStorage.Shared:FindFirstChild("Config")
	local mod = configFolder and configFolder:FindFirstChild("DisruptionsConfig")
	if mod and mod:IsA("ModuleScript") then
		local ok, loaded = pcall(require, mod)
		if ok and typeof(loaded) == "table" then
			cachedExternalConfig = loaded
		end
	end
	return cachedExternalConfig
end

local function getSpecForKind(kind: DisruptionKind): {
	label: string,
	actionHint: string,
	baseChance: number,
	tapsRequired: number,
	toastStart: string,
	toastFixed: string,
}
	local base = DEFAULT_SPECS[kind]
	local ext = getExternalConfig()
	if not ext then
		return base
	end
	local bucket = ext.Disruptions or ext.Kinds or ext
	local cfg = if typeof(bucket) == "table" then bucket[kind] else nil
	if typeof(cfg) ~= "table" then
		return base
	end
	return {
		label = if typeof(cfg.displayName) == "string" then cfg.displayName elseif typeof(cfg.label) == "string" then cfg.label else base.label,
		actionHint = if typeof(cfg.fixActionText) == "string" then cfg.fixActionText elseif typeof(cfg.actionHint) == "string" then cfg.actionHint else base.actionHint,
		baseChance = if typeof(cfg.baseChance) == "number" then cfg.baseChance elseif typeof(cfg.chance) == "number" then cfg.chance else base.baseChance,
		tapsRequired = math.clamp(
			math.floor(tonumber(cfg.clicksRequired or cfg.tapsRequired or cfg.fixTaps) or base.tapsRequired),
			1,
			5
		),
		toastStart = if typeof(cfg.toastTrigger) == "string" then cfg.toastTrigger elseif typeof(cfg.toastStart) == "string" then cfg.toastStart else base.toastStart,
		toastFixed = if typeof(cfg.toastResolved) == "string" then cfg.toastResolved elseif typeof(cfg.toastFixed) == "string" then cfg.toastFixed else base.toastFixed,
	}
end

local function fireFX(player: any?, kind: string, plotIndex: number, counterIndex: number, payload: { [string]: any }?)
	if not remotesFolder then
		return
	end
	if player ~= nil and not isRealPlayer(player) then
		return
	end
	local fxRemote = remotesFolder:FindFirstChild(RemotesContract.ServerToClient.FXTrigger)
	if not fxRemote or not fxRemote:IsA("RemoteEvent") then
		return
	end
	local packet = {
		kind = kind,
		plotIndex = plotIndex,
		counterIndex = counterIndex,
		payload = payload or {},
	}
	if player then
		fxRemote:FireClient(player :: Player, packet)
	else
		fxRemote:FireAllClients(packet)
	end
end

local function notifyChanged(player: any, plotIndex: number)
	if not isRealPlayer(player) then
		return
	end
	for _, cb in ipairs(changedListeners) do
		task.spawn(cb, player, plotIndex)
	end
end

local function normalizeDisruptionKind(raw: any): DisruptionKind?
	if typeof(raw) ~= "string" then
		return nil
	end
	local up = string.upper(string.match(raw, "^%s*(.-)%s*$") or "")
	if up == "PC_STALLED" or up == "PC" or up == "KOMPUTER" then
		return "PC_STALLED"
	elseif up == "PRINTER_JAMMED" or up == "PRINTER" or up == "PAPER_JAM" or up == "KUCING" then
		return "PRINTER_JAMMED"
	elseif up == "ROUTER_DOWN" or up == "ROUTER" or up == "WIFI" then
		return "ROUTER_DOWN"
	elseif up == "MCB_JEGLEK" or up == "MCB" or up == "LISTRIK" then
		return "MCB_JEGLEK"
	end
	return nil
end

local function spawnSleepingCatOnPrinter(plotIndex: number, counterIndex: number): boolean
	local cFolder = PlotService.getCounterFolder(plotIndex, counterIndex)
	if not cFolder then
		return false
	end
	local printerAnchor = cFolder:FindFirstChild("PrinterAnchor")
	if not printerAnchor or not printerAnchor:IsA("BasePart") then
		return false
	end

	local existing = printerAnchor:FindFirstChild("KucingTidurDisruption")
	if existing then
		existing:Destroy()
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local misc = assets and assets:FindFirstChild("Misc")
	local catPrefab = misc and misc:FindFirstChild("kucing_tidur")
	if not catPrefab or not catPrefab:IsA("Model") then
		return false
	end

	local cat = catPrefab:Clone()
	cat.Name = "KucingTidurDisruption"
	for _, desc in ipairs(cat:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
		elseif desc:IsA("LuaSourceContainer") then
			desc:Destroy()
		end
	end

	local targetCf = printerAnchor.CFrame * CFrame.new(0, 0.72, 0)
	local activePrinter = printerAnchor:FindFirstChild("ActivePrinter")
	if activePrinter and activePrinter:IsA("Model") then
		-- Gunakan permukaan atas RibbonCover / PrinterBody agar kucing tidak melayang di ujung kawat PaperRack (printer_3..5)
		local coverPart = activePrinter:FindFirstChild("RibbonCover", true)
		local bodyPart = activePrinter:FindFirstChild("PrinterBody", true)
		local bcf, bsz = activePrinter:GetBoundingBox()
		local topY = bcf.Position.Y + bsz.Y * 0.5
		if coverPart and coverPart:IsA("BasePart") then
			topY = coverPart.Position.Y + coverPart.Size.Y * 0.5
		elseif bodyPart and bodyPart:IsA("BasePart") then
			topY = bodyPart.Position.Y + bodyPart.Size.Y * 0.5
		end
		local pos = Vector3.new(bcf.Position.X, topY + 0.02, bcf.Position.Z)
		targetCf = CFrame.new(pos) * printerAnchor.CFrame.Rotation
	end

	-- Sesuaikan pivot kucing agar bagian bawah tubuh kucing menempel rapi di atas bodi printer
	local catBcf, catBsz = cat:GetBoundingBox()
	local catPiv = cat:GetPivot()
	local catBottomOffsetY = (catPiv.Position.Y - (catBcf.Position.Y - catBsz.Y * 0.5))
	cat:PivotTo(targetCf * CFrame.new(0, math.clamp(catBottomOffsetY, 0, 0.65), 0))
	cat.Parent = printerAnchor
	return true
end

local function removeSleepingCatFromPrinter(plotIndex: number, counterIndex: number)
	local cFolder = PlotService.getCounterFolder(plotIndex, counterIndex)
	if not cFolder then
		return
	end
	local printerAnchor = cFolder:FindFirstChild("PrinterAnchor")
	if not printerAnchor then
		return
	end
	local cat = printerAnchor:FindFirstChild("KucingTidurDisruption")
	if cat then
		cat:Destroy()
	end
end

local function setWorldPromptEnabled(plotIndex: number, anchorName: string, promptName: string, enabled: boolean, actionText: string?, objectText: string?)
	local anchor = PlotService.getAnchorPart(plotIndex, anchorName)
	if not anchor then
		return
	end
	local prompt = anchor:FindFirstChild(promptName) :: ProximityPrompt?
	if not prompt then
		local newPrompt = Instance.new("ProximityPrompt")
		newPrompt.Name = promptName
		newPrompt.ActionText = actionText or "Perbaiki"
		newPrompt.ObjectText = objectText or anchorName
		newPrompt.KeyboardKeyCode = Enum.KeyCode.E
		newPrompt.HoldDuration = 0.35
		newPrompt.MaxActivationDistance = 9.0
		newPrompt.ClickablePrompt = false
		newPrompt.RequiresLineOfSight = false
		newPrompt.Enabled = enabled
		newPrompt.Parent = anchor
		prompt = newPrompt
	else
		prompt.Enabled = enabled
		if actionText then
			prompt.ActionText = actionText
		end
		if objectText then
			prompt.ObjectText = objectText
		end
	end
end

local function clearVisualsForDisruption(plotIndex: number, kind: DisruptionKind, counterIndex: number)
	if kind == "PC_STALLED" then
		local cFolder = PlotService.getCounterFolder(plotIndex, counterIndex)
		local pcAnchor = cFolder and cFolder:FindFirstChild("PCAnchor")
		local activePc = pcAnchor and pcAnchor:FindFirstChild("ActivePC")
		if activePc then
			activePc:SetAttribute("PCStalled", false)
		end
	elseif kind == "PRINTER_JAMMED" then
		removeSleepingCatFromPrinter(plotIndex, counterIndex)
		PlotService.setPrinterVisualState(plotIndex, counterIndex, "ok")
	elseif kind == "ROUTER_DOWN" then
		PlotService.setRouterVisualStatus(plotIndex, false)
		setWorldPromptEnabled(plotIndex, "RouterAnchor", "RouterPrompt", false)
	elseif kind == "MCB_JEGLEK" then
		PlotService.setPlotInteriorLightsDimmed(plotIndex, false)
		setWorldPromptEnabled(plotIndex, "MCBAnchor", "MCBPrompt", false)
	end
end

local function clearAllPlotDisruptions(plotIndex: number)
	local pState = plotStates[plotIndex]
	if pState then
		for kindKey, info in pairs(pState.active) do
			clearVisualsForDisruption(plotIndex, kindKey :: DisruptionKind, info.counterIndex)
		end
		table.clear(pState.active)
	else
		clearVisualsForDisruption(plotIndex, "PC_STALLED", 1)
		clearVisualsForDisruption(plotIndex, "PRINTER_JAMMED", 1)
		clearVisualsForDisruption(plotIndex, "ROUTER_DOWN", 1)
		clearVisualsForDisruption(plotIndex, "MCB_JEGLEK", 1)
	end
end

function DisruptionService.clearAllDisruptions(plotIndex: number)
	local pState = plotStates[plotIndex]
	clearAllPlotDisruptions(plotIndex)
	if pState and pState.owner.Parent then
		pState.lastResolvedAt = 0
		notifyChanged(pState.owner, plotIndex)
	end
end

function DisruptionService.clearCounterDisruptions(plotIndex: number, counterIndex: number?)
	local pState = plotStates[plotIndex]
	if not pState then
		return
	end
	local clearedAny = false
	for _, kindName in ipairs({ "PC_STALLED", "PRINTER_JAMMED" }) do
		local info = pState.active[kindName]
		if info and (counterIndex == nil or info.counterIndex == counterIndex) then
			local cIdx = info.counterIndex
			pState.active[kindName] = nil
			clearVisualsForDisruption(plotIndex, kindName :: DisruptionKind, cIdx)
			if isRealPlayer(pState.owner) and pState.owner.Parent then
				fireFX(pState.owner, "disruption_fixed", plotIndex, cIdx, {
					kind = kindName,
					clearedByLeave = true,
				})
			end
			clearedAny = true
		end
	end
	if clearedAny and pState.owner.Parent then
		notifyChanged(pState.owner, plotIndex)
	end
end

function DisruptionService.onDisruptionFixed(callback: (Player, number, DisruptionKind, number) -> ())
	table.insert(fixedListeners, callback)
end

function DisruptionService.onDisruptionChanged(callback: (Player, number) -> ())
	table.insert(changedListeners, callback)
end

function DisruptionService.canTriggerForPlayer(player: Player, plotIndex: number): boolean
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false
	end
	local ext = getExternalConfig()
	local graceTx = math.max(MIN_TUTORIALS_BEFORE_DISRUPTION, (ext and tonumber(ext.GraceTransactions)) or MIN_TUTORIALS_BEFORE_DISRUPTION)
	-- Jaminan onboarding M1: JANGAN pernah mengganggu transaksi onboarding pertama pemain baru!
	if (data.tutorialsCompleted or 0) < graceTx then
		return false
	end
	if PlotService.isRestMode(plotIndex) then
		return false
	end
	local pState = plotStates[plotIndex]
	if not pState then
		return false
	end
	local cooldown = (ext and tonumber(ext.GlobalCooldownSec)) or DEFAULT_COOLDOWN_SEC
	local now = os.clock()
	if pState.lastResolvedAt > 0 and (now - pState.lastResolvedAt) < cooldown then
		return false
	end
	return true
end

function DisruptionService.isDisruptionActive(plotIndex: number, kind: string, counterIndex: number?): boolean
	local norm = normalizeDisruptionKind(kind)
	if not norm then
		return false
	end
	local pState = plotStates[plotIndex]
	if not pState then
		return false
	end
	local info = pState.active[norm]
	if not info or not info.active then
		return false
	end
	if counterIndex and (norm == "PC_STALLED" or norm == "PRINTER_JAMMED") then
		return info.counterIndex == counterIndex
	end
	return true
end

function DisruptionService.getBlockingReason(
	plotIndex: number,
	counterIndex: number,
	context: "pc" | "printer" | "qris" | "any"
): string?
	local pState = plotStates[plotIndex]
	if not pState then
		return nil
	end
	if pState.active.MCB_JEGLEK then
		return "Listrik loket sedang jeglek! Naikkan saklar MCB di dinding belakang kasir dulu!"
	end
	if context == "qris" and pState.active.ROUTER_DOWN then
		return "Router Wi-Fi sedang putus! Restart kotak Router dulu agar bisa menerima QRIS!"
	end
	if (context == "pc" or context == "any") and pState.active.PC_STALLED and pState.active.PC_STALLED.counterIndex == counterIndex then
		return "Komputer loket lagi nge-freeze! Klik 'Perbaiki PC' dulu!"
	end
	if (context == "printer" or context == "any") and pState.active.PRINTER_JAMMED and pState.active.PRINTER_JAMMED.counterIndex == counterIndex then
		return "Printer dot matrix lagi macet diduduki kucing! Usir & tarik kertasnya dulu!"
	end
	return nil
end

function DisruptionService.getActiveDisruptions(plotIndex: number): { [string]: ActiveDisruptionInfo }
	local out: { [string]: ActiveDisruptionInfo } = {}
	local pState = plotStates[plotIndex]
	if not pState then
		return out
	end
	for k, info in pairs(pState.active) do
		local rem = math.max(0, info.tapsRequired - info.tapsDone)
		out[k] = {
			kind = info.kind,
			active = true,
			counterIndex = info.counterIndex,
			label = info.label,
			actionHint = info.actionHint,
			tapsDone = info.tapsDone,
			tapsRequired = info.tapsRequired,
			clicksRequired = info.tapsRequired,
			clicksRemaining = rem,
			hasCatCameo = info.hasCatCameo,
			mitigated = info.mitigated,
			startedAt = info.startedAt,
		}
	end
	return out
end

function DisruptionService.triggerDisruption(plotIndex: number, rawKind: string, counterIndex: number?): boolean
	local kind = normalizeDisruptionKind(rawKind)
	if not kind then
		return false
	end
	local pState = plotStates[plotIndex]
	if not pState or not pState.owner.Parent then
		return false
	end
	if pState.active[kind] then
		return false
	end

	local cIdx = counterIndex or 1
	local spec = getSpecForKind(kind)
	local ownerData = EconomyService.getPlayerData(pState.owner)
	local upgAny = if ownerData then (ownerData.upgrades :: any) else {}
	local isMitigated = (kind == "ROUTER_DOWN" and (tonumber(upgAny.router_backup) or 0) >= 1)
		or (kind == "MCB_JEGLEK" and (tonumber(upgAny.stabilizer_listrik) or 0) >= 1)

	local info: ActiveDisruptionInfo = {
		kind = kind,
		active = true,
		counterIndex = cIdx,
		label = spec.label,
		actionHint = spec.actionHint,
		tapsDone = 0,
		tapsRequired = spec.tapsRequired,
		clicksRequired = spec.tapsRequired,
		clicksRemaining = spec.tapsRequired,
		hasCatCameo = false,
		mitigated = isMitigated,
		startedAt = os.clock(),
	}
	pState.active[kind] = info

	local hasCat = false
	if kind == "PC_STALLED" then
		local cFolder = PlotService.getCounterFolder(plotIndex, cIdx)
		local pcAnchor = cFolder and cFolder:FindFirstChild("PCAnchor")
		local activePc = pcAnchor and pcAnchor:FindFirstChild("ActivePC")
		if activePc then
			activePc:SetAttribute("PCStalled", true)
		end
	elseif kind == "PRINTER_JAMMED" then
		hasCat = spawnSleepingCatOnPrinter(plotIndex, cIdx)
		info.hasCatCameo = hasCat
		PlotService.setPrinterVisualState(plotIndex, cIdx, "jammed")
		fireFX(nil, "printer_jammed", plotIndex, cIdx, {
			kind = kind,
			hasCat = hasCat,
		})
		fireFX(nil, "paper_jam", plotIndex, cIdx, {
			kind = kind,
			hasCat = hasCat,
		})
	elseif kind == "ROUTER_DOWN" then
		PlotService.setRouterVisualStatus(plotIndex, true)
		setWorldPromptEnabled(plotIndex, "RouterAnchor", "RouterPrompt", true, "Restart Router Wi-Fi", "Kotak Router (Putus!)")
		-- Jika router_backup aktif, jadwalkan pemulihan otomatis sesuai DisruptionsConfig!
		if isMitigated then
			local ext = getExternalConfig()
			local rCfg = ext and ext.ROUTER_DOWN
			local autoSec = (rCfg and tonumber(rCfg.autoRecoverSecWithBackup)) or 6.0
			local capturedStarted = info.startedAt
			task.delay(autoSec, function()
				local curPlot = plotStates[plotIndex]
				local curInfo = curPlot and curPlot.active.ROUTER_DOWN
				if curPlot and curInfo and curInfo.startedAt == capturedStarted and curPlot.owner.Parent then
					curPlot.active.ROUTER_DOWN = nil
					curPlot.lastResolvedAt = os.clock()
					clearVisualsForDisruption(plotIndex, "ROUTER_DOWN", 1)
					fireFX(nil, "disruption_fixed", plotIndex, 1, { kind = "ROUTER_DOWN", autoRecovered = true })
					EconomyService.sendToast(curPlot.owner, "success", "Router Cadangan aktif! Koneksi Wi-Fi pulih otomatis!")
					notifyChanged(curPlot.owner, plotIndex)
				end
			end)
		end
	elseif kind == "MCB_JEGLEK" then
		PlotService.setPlotInteriorLightsDimmed(plotIndex, true)
		setWorldPromptEnabled(plotIndex, "MCBAnchor", "MCBPrompt", true, "Naikkan Saklar MCB", "Kotak Listrik MCB (Jeglek!)")
	end

	fireFX(pState.owner, "disruption_started", plotIndex, cIdx, {
		kind = kind,
		label = info.label,
		actionHint = info.actionHint,
		tapsRequired = info.tapsRequired,
		hasCat = hasCat,
	})
	AnalyticsService.logCustom(pState.owner, "disruption_triggered", 1, {
		kind = kind,
		plotIndex = plotIndex,
		counterIndex = cIdx,
	})
	EconomyService.sendToast(pState.owner, "warn", spec.toastStart)
	notifyChanged(pState.owner, plotIndex)

	-- Pemulihan otomatis untuk plot sintetis (uji stres 6 plot) agar tidak membeku permanen
	if isSyntheticOwner(pState.owner) then
		local capturedStarted = info.startedAt
		task.delay(8.0, function()
			local curPlot = plotStates[plotIndex]
			local curInfo = curPlot and curPlot.active[kind]
			if curPlot and curInfo and curInfo.startedAt == capturedStarted and curPlot.owner.Parent then
				curPlot.active[kind] = nil
				curPlot.lastResolvedAt = os.clock()
				clearVisualsForDisruption(plotIndex, kind, cIdx)
				fireFX(nil, "disruption_fixed", plotIndex, cIdx, { kind = kind, autoRecovered = true })
			end
		end)
	end

	return true
end

function DisruptionService.rollPCDisruption(player: any, plotIndex: number, counterIndex: number): boolean
	if not DisruptionService.canTriggerForPlayer(player, plotIndex) then
		return false
	end
	local pState = plotStates[plotIndex]
	if not pState or pState.active.PC_STALLED or pState.active.MCB_JEGLEK then
		return false
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false
	end
	local pcLevel = tonumber((data.upgrades :: any).pc_level) or 1
	local pcCfg = (UpgradesConfig :: any).pc_level
	local pcTier = pcCfg and pcCfg.tiers and (pcCfg.tiers[pcLevel] or pcCfg.tiers[1])
	local baseChance = if pcTier and typeof(pcTier.lagChance) == "number" then pcTier.lagChance else getSpecForKind("PC_STALLED").baseChance
	local chance = math.clamp(baseChance * EventService.getDisruptionRateMult(), 0, 0.95)
	if rng:NextNumber() < chance then
		return DisruptionService.triggerDisruption(plotIndex, "PC_STALLED", counterIndex)
	end
	return false
end

function DisruptionService.rollPrinterDisruption(player: any, plotIndex: number, counterIndex: number): boolean
	if not DisruptionService.canTriggerForPlayer(player, plotIndex) then
		return false
	end
	local pState = plotStates[plotIndex]
	if not pState or pState.active.PRINTER_JAMMED or pState.active.MCB_JEGLEK then
		return false
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false
	end
	local prLevel = tonumber((data.upgrades :: any).printer_level) or 1
	local prCfg = (UpgradesConfig :: any).printer_level
	local prTier = prCfg and prCfg.tiers and (prCfg.tiers[prLevel] or prCfg.tiers[1])
	local baseChance = if prTier and typeof(prTier.jamChance) == "number" then prTier.jamChance else getSpecForKind("PRINTER_JAMMED").baseChance
	local chance = math.clamp(baseChance * EventService.getDisruptionRateMult(), 0, 0.95)
	if rng:NextNumber() < chance then
		return DisruptionService.triggerDisruption(plotIndex, "PRINTER_JAMMED", counterIndex)
	end
	return false
end

local function resolveDisruptionInternal(player: Player, plotIndex: number, kind: DisruptionKind, fromWorldPrompt: boolean): (boolean, string?)
	local pState = plotStates[plotIndex]
	if not pState then
		return false, "Data gangguan loket tidak ditemukan."
	end
	local info = pState.active[kind]
	if not info then
		return false, "Tidak ada gangguan aktif tersebut saat ini."
	end

	local cIdx = info.counterIndex
	if fromWorldPrompt then
		info.tapsDone = info.tapsRequired
	else
		info.tapsDone += 1
	end

	if info.tapsDone < info.tapsRequired then
		fireFX(player, "disruption_progress", plotIndex, cIdx, {
			kind = kind,
			tapsDone = info.tapsDone,
			tapsRequired = info.tapsRequired,
		})
		EconomyService.sendToast(
			player,
			"info",
			string.format("Memperbaiki %s... (%d/%d)", info.label, info.tapsDone, info.tapsRequired)
		)
		notifyChanged(player, plotIndex)
		return true, nil
	end

	-- Selesai diperbaiki!
	pState.active[kind] = nil
	pState.lastResolvedAt = os.clock()
	if fromWorldPrompt then
		lastFixTapAt[player] = os.clock() + 0.35
	end
	clearVisualsForDisruption(plotIndex, kind, cIdx)

	local spec = getSpecForKind(kind)
	fireFX(nil, "disruption_fixed", plotIndex, cIdx, {
		kind = kind,
	})
	AnalyticsService.logCustom(player, "disruption_fixed", 1, {
		kind = kind,
		plotIndex = plotIndex,
		counterIndex = cIdx,
	})
	EconomyService.sendToast(player, "success", spec.toastFixed)
	notifyChanged(player, plotIndex)

	for _, cb in ipairs(fixedListeners) do
		task.spawn(cb, player, plotIndex, kind, cIdx)
	end
	return true, spec.toastFixed
end

-- Mendukung 2 urutan argumen: RequestFixMachine(kind, counterIndex) DAN RequestFixMachine(counterIndex, target)
function DisruptionService.handleFixMachine(player: Player, arg1: any, arg2: any): (boolean, string?)
	local now = os.clock()
	local last = lastFixTapAt[player] or 0
	if now - last < FIX_RATE_LIMIT_SEC then
		return false, nil
	end
	lastFixTapAt[player] = now

	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		return false, "Kamu belum memiliki loket."
	end
	local pState = plotStates[plotIndex]
	if not pState then
		return false, "Loket tidak aktif."
	end

	local kind: DisruptionKind? = nil
	local counterIndex = 1
	if typeof(arg1) == "string" then
		kind = normalizeDisruptionKind(arg1)
		if typeof(arg2) == "number" and arg2 == arg2 and arg2 >= 1 and arg2 <= 3 then
			counterIndex = math.floor(arg2)
		end
	elseif typeof(arg1) == "number" and arg1 == arg1 then
		counterIndex = math.clamp(math.floor(arg1), 1, 3)
		kind = normalizeDisruptionKind(arg2)
	end

	-- Jika tombol cepat HUD tidak menyebut jenis spesifik, pilih prioritas gangguan aktif pertama
	if not kind then
		local priorityOrder: { DisruptionKind } = { "MCB_JEGLEK", "ROUTER_DOWN", "PC_STALLED", "PRINTER_JAMMED" }
		for _, candidate in ipairs(priorityOrder) do
			if pState.active[candidate] then
				kind = candidate
				counterIndex = pState.active[candidate].counterIndex
				break
			end
		end
	end

	if not kind or not pState.active[kind] then
		return false, "Semua peralatan loket dalam kondisi baik!"
	end

	-- Validasi jarak server-authoritative sesuai lokasi perangkat
	if kind == "PC_STALLED" or kind == "PRINTER_JAMMED" then
		local targetCounter = pState.active[kind].counterIndex
		local nearOk, nearErr = PlotService.isPlayerNearPlotAnchor(
			player,
			if kind == "PC_STALLED" then "PCAnchor" else "PrinterAnchor",
			18.0,
			targetCounter
		)
		if not nearOk then
			return false, nearErr or "Dekati meja kasir loketmu dulu untuk memperbaiki mesin!"
		end
	elseif kind == "ROUTER_DOWN" then
		local nearOk, nearErr = PlotService.isPlayerNearPlotAnchor(player, "RouterAnchor", 28.0)
		if not nearOk then
			return false, nearErr or "Masuk ke dalam loketmu untuk me-restart Router!"
		end
	elseif kind == "MCB_JEGLEK" then
		local nearOk, nearErr = PlotService.isPlayerNearPlotAnchor(player, "MCBAnchor", 28.0)
		if not nearOk then
			return false, nearErr or "Masuk ke dalam loketmu untuk menaikkan saklar MCB!"
		end
	end

	return resolveDisruptionInternal(player, plotIndex, kind, false)
end

local function bindPlotPrompts(plotIndex: number)
	local mcbAnchor = PlotService.getAnchorPart(plotIndex, "MCBAnchor")
	if mcbAnchor then
		local mcbPrompt = mcbAnchor:FindFirstChild("MCBPrompt") :: ProximityPrompt?
		if not mcbPrompt then
			setWorldPromptEnabled(plotIndex, "MCBAnchor", "MCBPrompt", false, "Naikkan Saklar MCB", "Kotak Listrik MCB")
			mcbPrompt = mcbAnchor:FindFirstChild("MCBPrompt") :: ProximityPrompt?
		end
		if mcbPrompt and mcbPrompt:GetAttribute("DisruptionBound") ~= true then
			mcbPrompt:SetAttribute("DisruptionBound", true)
			mcbPrompt.ClickablePrompt = false
			mcbPrompt.Triggered:Connect(function(triggerPlayer: Player)
				if PlotService.getPlotOwner(plotIndex) ~= triggerPlayer then
					return
				end
				if not PlotService.isPlayerNearPlotAnchor(triggerPlayer, "MCBAnchor", 14.0) then
					return
				end
				resolveDisruptionInternal(triggerPlayer, plotIndex, "MCB_JEGLEK", true)
			end)
		end
	end

	local routerAnchor = PlotService.getAnchorPart(plotIndex, "RouterAnchor")
	if routerAnchor then
		local routerPrompt = routerAnchor:FindFirstChild("RouterPrompt") :: ProximityPrompt?
		if not routerPrompt then
			setWorldPromptEnabled(plotIndex, "RouterAnchor", "RouterPrompt", false, "Restart Router Wi-Fi", "Kotak Router")
			routerPrompt = routerAnchor:FindFirstChild("RouterPrompt") :: ProximityPrompt?
		end
		if routerPrompt and routerPrompt:GetAttribute("DisruptionBound") ~= true then
			routerPrompt:SetAttribute("DisruptionBound", true)
			routerPrompt.ClickablePrompt = false
			routerPrompt.Triggered:Connect(function(triggerPlayer: Player)
				if PlotService.getPlotOwner(plotIndex) ~= triggerPlayer then
					return
				end
				if not PlotService.isPlayerNearPlotAnchor(triggerPlayer, "RouterAnchor", 14.0) then
					return
				end
				resolveDisruptionInternal(triggerPlayer, plotIndex, "ROUTER_DOWN", true)
			end)
		end
	end
end

local function stepAmbientDisruptions()
	local now = os.clock()
	for plotIndex, pState in pairs(plotStates) do
		local owner = pState.owner
		if not owner.Parent then
			continue
		end
		if not DisruptionService.canTriggerForPlayer(owner, plotIndex) then
			continue
		end
		-- Jangan menumpuk gangguan plot-wide
		if pState.active.ROUTER_DOWN or pState.active.MCB_JEGLEK then
			continue
		end
		if now - pState.lastAmbientRollAt < AMBIENT_TICK_SEC then
			continue
		end
		pState.lastAmbientRollAt = now

		local data = EconomyService.getPlayerData(owner)
		if not data then
			continue
		end
		local ext = getExternalConfig()
		local upg = data.upgrades :: any

		local eventDisruptMult = EventService.getDisruptionRateMult()

		-- 1. Cek peluang ROUTER_DOWN (dimitigasi router_backup via DisruptionsConfig.getEffectiveChance)
		local routerChance: number
		if ext and typeof(ext.getEffectiveChance) == "function" then
			routerChance = ext.getEffectiveChance("ROUTER_DOWN", upg) * 0.55 * eventDisruptMult
		else
			local hasRouterBackup = (tonumber(upg.router_backup) or 0) >= 1
			routerChance = getSpecForKind("ROUTER_DOWN").baseChance * 0.55 * (if hasRouterBackup then 0.35 else 1.0) * eventDisruptMult
		end

		if rng:NextNumber() < math.clamp(routerChance, 0, 0.95) then
			DisruptionService.triggerDisruption(plotIndex, "ROUTER_DOWN", 1)
			continue
		end

		-- 2. Cek peluang MCB_JEGLEK (dimitigasi stabilizer_listrik via DisruptionsConfig.getEffectiveChance)
		local mcbChance: number
		if ext and typeof(ext.getEffectiveChance) == "function" then
			mcbChance = ext.getEffectiveChance("MCB_JEGLEK", upg) * 0.45 * eventDisruptMult
		else
			local hasStabilizer = (tonumber(upg.stabilizer_listrik) or 0) >= 1
			mcbChance = getSpecForKind("MCB_JEGLEK").baseChance * 0.45 * (if hasStabilizer then 0.30 else 1.0) * eventDisruptMult
		end
		if rng:NextNumber() < math.clamp(mcbChance, 0, 0.95) then
			DisruptionService.triggerDisruption(plotIndex, "MCB_JEGLEK", 1)
		end
	end
end

function DisruptionService.registerPlot(plotIndex: number, owner: any)
	if plotStates[plotIndex] and plotStates[plotIndex].owner == owner then
		return
	end
	clearAllPlotDisruptions(plotIndex)
	plotStates[plotIndex] = {
		plotIndex = plotIndex,
		owner = owner,
		active = {},
		lastResolvedAt = 0,
		lastAmbientRollAt = os.clock(),
	}
	bindPlotPrompts(plotIndex)
end

function DisruptionService.unregisterPlot(plotIndex: number)
	local pState = plotStates[plotIndex]
	if pState then
		lastFixTapAt[pState.owner] = nil
	end
	clearAllPlotDisruptions(plotIndex)
	plotStates[plotIndex] = nil
end

function DisruptionService.init(remotes: Folder)
	if initialized then
		return
	end
	initialized = true
	remotesFolder = remotes

	for plotIndex = 1, 6 do
		bindPlotPrompts(plotIndex)
	end

	task.spawn(function()
		while true do
			task.wait(AMBIENT_TICK_SEC)
			stepAmbientDisruptions()
		end
	end)
end

return DisruptionService
