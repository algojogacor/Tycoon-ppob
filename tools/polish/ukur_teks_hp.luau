--!strict
-- tools/polish/ukur_teks_hp.luau
-- Pengukur keterbacaan teks efektif (px layar), ketepatan kotak teks (TextFits),
-- ukuran sentuh tombol (>= 44x44 px), dan tumpang-tindih HUD pada viewport HP lanskap
-- (Samsung Galaxy A16 685x338 & Galaxy A06 705x338).
-- Mencakup:
--   1. ScreenGui 2D (HUD, SapaWarga, Toko, Misi 4 tab, Bank/Penukaran, Rebirth, Nama Loket, Pengaturan, StoryUI)
--   2. SurfaceGui 3D (PPOB_Monitor / CounterPCModal, PaymentDrawer, StrukPelanggan) via proyeksi kamera nyata
--   3. BillboardGui 3D di atas pelanggan/pegawai/warga (CustomerOverhead, EmployeeTag, AmbientChatBubble)
--
-- Mode pakai di Play Client:
--   - Default (tanpa _G._UkurTeksMode atau "current"): ukur layar yang sedang tampil saat ini + SurfaceGui + BillboardGui.
--   - _G._UkurTeksMode = "sweep": ukur HUD + semua tab QuestModal, ShopModal, RebirthModal lewat _StudioClientBridge.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = assert(Players.LocalPlayer, "Jalankan ukur_teks_hp.luau di konteks Play Client")
local playerGui = player:WaitForChild("PlayerGui")
local cam = assert(Workspace.CurrentCamera, "CurrentCamera belum siap")

-- Pola nama elemen sekunder (caption kecil, lencana, tag status, subjudul) yang batas minimumnya >= 12 px
-- sedangkan seluruh teks isi, dialog, tombol aksi, nominal, dan instruksi wajib >= 14 px.
local SECONDARY_NAME_PATTERNS: { string } = {
	"badge",
	"tag",
	"caption",
	"cap$",
	"^cap",
	"sub",
	"meta",
	"kind",
	"lock",
	"eyebrow",
	"keterangan",
	"restmode",
	"status",
	"progress",
	"mult",
	"stockchip",
	"own",
	"warn",
	"vipdraft",
	"jumlah",
	"det",
	"role",
	"page",
	"foot",
	"trackertag",
	"trackerdist",
	"speaker",
	"cinetitle",
}

local SECONDARY_EXACT_PATHS: { [string]: boolean } = {
	["SettingsBtn.Label"] = true,
	["ToggleLoketOpenBtn.RestModeBadge"] = true,
	["ObjectivePill.Keterangan"] = true,
	["StatsCard.PlotBadge"] = true,
	["PPOB_Monitor.IdpelCaption"] = true,
	["PPOB_Monitor.Jumlah"] = true,
	["PPOB_Monitor.SumberOrder"] = true,
	["PPOB_Monitor.WaktuServer"] = true,
	["PPOB_Monitor.ColProduk"] = true,
	["PPOB_Monitor.ColNama"] = true,
	["PPOB_Monitor.ColKet"] = true,
	["PPOB_Monitor.ColTot"] = true,
	["PPOB_Monitor.InfoMargin"] = true,
	["PPOB_Monitor.TeksWajar"] = true,
	["CustomerOverhead.ServiceBadge"] = true,
}

local function isSecondaryLabel(g: GuiObject, containerName: string): boolean
	local shortKey = containerName .. "." .. g.Name
	if SECONDARY_EXACT_PATHS[shortKey] then
		return true
	end
	local parentName = if g.Parent then g.Parent.Name else ""
	if SECONDARY_EXACT_PATHS[parentName .. "." .. g.Name] then
		return true
	end
	local lower = string.lower(g.Name)
	for _, pat in ipairs(SECONDARY_NAME_PATTERNS) do
		if string.find(lower, pat) ~= nil then
			return true
		end
	end
	return false
end

local function isChainVisible(inst: Instance, rootStop: Instance): boolean
	local cur: Instance? = inst
	while cur and cur ~= rootStop do
		if cur:IsA("GuiObject") then
			if not cur.Visible then
				return false
			end
		elseif cur:IsA("LayerCollector") then
			if not cur.Enabled then
				return false
			end
		end
		cur = cur.Parent
	end
	if rootStop:IsA("LayerCollector") and not rootStop.Enabled then
		return false
	end
	return true
end

local function computeUIScaleProduct(inst: Instance, rootStop: Instance): number
	local scale = 1.0
	local cur: Instance? = inst
	while cur do
		for _, ch in ipairs(cur:GetChildren()) do
			if ch:IsA("UIScale") then
				scale *= ch.Scale
			end
		end
		if cur == rootStop then
			break
		end
		cur = cur.Parent
	end
	return scale
end

local function estimateTextScaledFontPx(lbl: TextLabel | TextButton | TextBox): number
	local absSize = lbl.AbsoluteSize
	if absSize.X <= 1 or absSize.Y <= 1 then
		return 0
	end
	local padX, padY = 0, 0
	local pad = lbl:FindFirstChildOfClass("UIPadding")
	if pad then
		padX = pad.PaddingLeft.Offset + pad.PaddingRight.Offset + absSize.X * (pad.PaddingLeft.Scale + pad.PaddingRight.Scale)
		padY = pad.PaddingTop.Offset + pad.PaddingBottom.Offset + absSize.Y * (pad.PaddingTop.Scale + pad.PaddingBottom.Scale)
	end
	local availW = math.max(4, absSize.X - padX)
	local availH = math.max(4, absSize.Y - padY)

	local minConstraint, maxConstraint = 1, 100
	local tc = lbl:FindFirstChildOfClass("UITextSizeConstraint")
	if tc then
		minConstraint = math.max(1, tc.MinTextSize)
		maxConstraint = math.max(minConstraint, tc.MaxTextSize)
	end

	local rawText = lbl.ContentText
	if rawText == "" then
		rawText = lbl.Text
	end
	local wrapW = if lbl.TextWrapped then math.floor(availW) else 10000
	local lo = minConstraint
	local hi = math.min(maxConstraint, math.ceil(availH))
	local best = lo
	while lo <= hi do
		local mid = math.floor((lo + hi) * 0.5)
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(rawText, mid, lbl.Font, Vector2.new(wrapW, 10000))
		end)
		if ok and bounds.X <= availW + 1.5 and bounds.Y <= availH + 1.5 then
			best = mid
			lo = mid + 1
		else
			hi = mid - 1
		end
	end
	return best
end

local function surfaceCanvasToWorld(surface: SurfaceGui, part: BasePart, canvasPos: Vector2): Vector3
	local cs = surface.CanvasSize
	local u = if cs.X > 0 then (canvasPos.X / cs.X - 0.5) else 0
	local v = if cs.Y > 0 then (0.5 - canvasPos.Y / cs.Y) else 0
	local sx, sy, sz = part.Size.X, part.Size.Y, part.Size.Z
	local face = surface.Face
	local localPt: Vector3
	if face == Enum.NormalId.Back then
		localPt = Vector3.new(u * sx, v * sy, sz * 0.5)
	elseif face == Enum.NormalId.Front then
		localPt = Vector3.new(-u * sx, v * sy, -sz * 0.5)
	elseif face == Enum.NormalId.Top then
		localPt = Vector3.new(u * sx, sy * 0.5, -v * sz)
	elseif face == Enum.NormalId.Bottom then
		localPt = Vector3.new(u * sx, -sy * 0.5, v * sz)
	elseif face == Enum.NormalId.Right then
		localPt = Vector3.new(sx * 0.5, v * sy, u * sz)
	else -- Left
		localPt = Vector3.new(-sx * 0.5, v * sy, -u * sz)
	end
	return part.CFrame:PointToWorldSpace(localPt)
end

local function checkHudOverlaps(): ({ string }, number)
	local overlaps: { string } = {}
	local mainHud = playerGui:FindFirstChild("PPOB_MainHUD")
	local hudRoot = mainHud and mainHud:FindFirstChild("HUDRoot")
	local papan = hudRoot and hudRoot:FindFirstChild("PapanLoket")
	if not mainHud or not mainHud:IsA("ScreenGui") or not mainHud.Enabled then
		return overlaps, 0
	end
	if not papan or not papan:IsA("GuiObject") or not papan.Visible then
		return overlaps, 0
	end

	local boxes: { { name: string, x0: number, y0: number, x1: number, y1: number } } = {}
	local areaSum = 0
	local function addBox(g: Instance?)
		if not g or not g:IsA("GuiObject") or not isChainVisible(g, mainHud) then
			return
		end
		local pos = g.AbsolutePosition
		local sz = g.AbsoluteSize
		if sz.X <= 2 or sz.Y <= 2 then
			return
		end
		areaSum += sz.X * sz.Y
		table.insert(boxes, {
			name = g.Name,
			x0 = pos.X,
			y0 = pos.Y,
			x1 = pos.X + sz.X,
			y1 = pos.Y + sz.Y,
		})
	end

	for _, childName in ipairs({
		"StatsCard",
		"DepositChip",
		"TiredBadge",
		"CollectTrayBtn",
		"ObjectivePill",
		"SeasonalEventText",
		"FixDisruptionBtn",
		"ToggleLoketOpenBtn",
		"SettingsBtn",
	}) do
		addBox(papan:FindFirstChild(childName))
	end
	local dock = papan:FindFirstChild("LeftDock")
	if dock and dock:IsA("GuiObject") and dock.Visible then
		for _, ch in ipairs(dock:GetChildren()) do
			if ch:IsA("GuiButton") then
				addBox(ch)
			end
		end
	end
	if hudRoot then
		addBox(hudRoot:FindFirstChild("StoryTrackerBtn"))
	end
	local storyGui = playerGui:FindFirstChild("PPOB_StoryUI")
	if storyGui and storyGui:IsA("ScreenGui") and storyGui.Enabled then
		local tracker = storyGui:FindFirstChild("StoryTrackerPill", true) or storyGui:FindFirstChild("StoryTrackerBtn", true)
		if tracker and tracker:IsA("GuiObject") and isChainVisible(tracker, storyGui) then
			addBox(tracker)
		end
	end
	for _, extraGuiName in ipairs({ "PPOB_PhoneOrderUI", "PhoneOrderGui", "WargaChatGui" }) do
		local pGui = playerGui:FindFirstChild(extraGuiName)
		if pGui and pGui:IsA("ScreenGui") and pGui.Enabled then
			local wBtn = pGui:FindFirstChild("WargaChatBtn", true) or pGui:FindFirstChild("PhoneToggleBtn", true)
			if wBtn and wBtn:IsA("GuiObject") and isChainVisible(wBtn, pGui) then
				addBox(wBtn)
			end
		end
	end

	for i = 1, #boxes do
		for j = i + 1, #boxes do
			local a, b = boxes[i], boxes[j]
			local ix = math.min(a.x1, b.x1) - math.max(a.x0, b.x0)
			local iy = math.min(a.y1, b.y1) - math.max(a.y0, b.y0)
			if ix > 1.5 and iy > 1.5 then
				table.insert(overlaps, string.format("%s <-> %s (%.1fx%.1f)", a.name, b.name, ix, iy))
			end
		end
	end
	local vpArea = math.max(1, cam.ViewportSize.X * cam.ViewportSize.Y)
	local coveragePct = math.round((areaSum / vpArea) * 1000) / 10
	return overlaps, coveragePct
end

local function trimSample(s: string): string
	local clean = string.gsub(s, "%s+", " ")
	if #clean > 36 then
		return string.sub(clean, 1, 36) .. "..."
	end
	return clean
end

local function measureCurrentSnapshot(tag: string): { [string]: any }
	task.wait(0.28)

	local textCount2D = 0
	local minAny2DPx = math.huge
	local minContent2DPx = math.huge
	local minSecondary2DPx = math.huge
	local under12_2D: { any } = {}
	local under14Content_2D: { any } = {}
	local secondary12to14_2D: { any } = {}
	local overflow2D: { string } = {}
	local truncated2D: { string } = {}

	local buttonCount2D = 0
	local minBtnW2D = math.huge
	local minBtnH2D = math.huge
	local smallButtons2D: { string } = {}

	for _, sg in ipairs(playerGui:GetChildren()) do
		if sg:IsA("ScreenGui") and sg.Enabled and not string.find(sg.Name, "^Freecam") then
			for _, g in ipairs(sg:GetDescendants()) do
				if g:IsA("GuiObject") and isChainVisible(g, sg) then
					if g:IsA("GuiButton") and g.Active and g.Interactable then
						local sz = g.AbsoluteSize
						if sz.X > 1 and sz.Y > 1 then
							buttonCount2D += 1
							minBtnW2D = math.min(minBtnW2D, sz.X)
							minBtnH2D = math.min(minBtnH2D, sz.Y)
							if sz.X < 43.9 or sz.Y < 43.9 then
								table.insert(smallButtons2D, string.format("%s.%s (%.1fx%.1f)", sg.Name, g.Name, sz.X, sz.Y))
							end
						end
					end

					if (g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox")) and g.TextTransparency < 0.98 then
						local raw = string.gsub(g.Text, "%s+", "")
						if raw ~= "" then
							textCount2D += 1
							local uiScale = computeUIScaleProduct(g, sg)
							local effPx = if g.TextScaled
								then estimateTextScaledFontPx(g)
								else (g.TextSize * uiScale)
							effPx = math.round(effPx * 100) / 100

							local secondary = isSecondaryLabel(g, sg.Name)
							minAny2DPx = math.min(minAny2DPx, effPx)
							if secondary then
								minSecondary2DPx = math.min(minSecondary2DPx, effPx)
							else
								minContent2DPx = math.min(minContent2DPx, effPx)
							end

							local itemInfo = {
								gui = sg.Name,
								parent = if g.Parent then g.Parent.Name else "",
								name = g.Name,
								px = effPx,
								text = trimSample(g.Text),
							}
							if effPx < 11.95 then
								table.insert(under12_2D, itemInfo)
							elseif effPx < 13.95 then
								if secondary then
									table.insert(secondary12to14_2D, itemInfo)
								else
									table.insert(under14Content_2D, itemInfo)
								end
							end

							if (g:IsA("TextLabel") or g:IsA("TextButton")) and not g.TextFits and g.AbsoluteSize.X > 2 and g.AbsoluteSize.Y > 2 then
								local desc = string.format("%s.%s (%s)", if g.Parent then g.Parent.Name else sg.Name, g.Name, trimSample(g.Text))
								if g.TextTruncate == Enum.TextTruncate.None then
									if #overflow2D < 16 then
										table.insert(overflow2D, desc)
									end
								else
									if #truncated2D < 16 then
										table.insert(truncated2D, desc)
									end
								end
							end
						end
					end
				end
			end
		end
	end

	-- 2. SurfaceGui 3D yang sedang aktif dipakai pemain (Active == true pada PPOB_Monitor, PaymentDrawer, StrukPelanggan, TombolDayaPCGui)
	local surfaces3D: { [string]: any } = {}
	for _, surf in ipairs(playerGui:GetDescendants()) do
		if surf:IsA("SurfaceGui") and surf.Enabled and surf.Active and surf.Adornee and surf.Adornee:IsA("BasePart") then
			local part = surf.Adornee :: BasePart
			local centerWorld = part.Position
			local _, centerOnScreen = cam:WorldToViewportPoint(centerWorld)
			local distStuds = (cam.CFrame.Position - centerWorld).Magnitude
			if centerOnScreen and distStuds <= 18 then
				local sTexts: { any } = {}
				local sUnder12: { any } = {}
				local sUnder14Content: { any } = {}
				local sOverflow: { string } = {}
				local sSmallBtns: { string } = {}
				local sMinAny = math.huge
				local sMinContent = math.huge
				local sMinBtnW, sMinBtnH = math.huge, math.huge

				for _, g in ipairs(surf:GetDescendants()) do
					if g:IsA("GuiObject") and isChainVisible(g, surf) and g.AbsoluteSize.X > 1 and g.AbsoluteSize.Y > 1 then
						local topMid = g.AbsolutePosition + Vector2.new(g.AbsoluteSize.X * 0.5, 0)
						local botMid = g.AbsolutePosition + Vector2.new(g.AbsoluteSize.X * 0.5, g.AbsoluteSize.Y)
						local leftMid = g.AbsolutePosition + Vector2.new(0, g.AbsoluteSize.Y * 0.5)
						local rightMid = g.AbsolutePosition + Vector2.new(g.AbsoluteSize.X, g.AbsoluteSize.Y * 0.5)

						local pTop, on1 = cam:WorldToViewportPoint(surfaceCanvasToWorld(surf, part, topMid))
						local pBot, on2 = cam:WorldToViewportPoint(surfaceCanvasToWorld(surf, part, botMid))
						local pLeft = cam:WorldToViewportPoint(surfaceCanvasToWorld(surf, part, leftMid))
						local pRight = cam:WorldToViewportPoint(surfaceCanvasToWorld(surf, part, rightMid))

						if on1 or on2 then
							local screenH = (Vector2.new(pBot.X - pTop.X, pBot.Y - pTop.Y)).Magnitude
							local screenW = (Vector2.new(pRight.X - pLeft.X, pRight.Y - pLeft.Y)).Magnitude
							local projScale = screenH / math.max(1, g.AbsoluteSize.Y)

							if g:IsA("GuiButton") and g.Active and g.Interactable then
								sMinBtnW = math.min(sMinBtnW, screenW)
								sMinBtnH = math.min(sMinBtnH, screenH)
								if screenW < 43.9 or screenH < 43.9 then
									table.insert(sSmallBtns, string.format("%s (%.1fx%.1f)", g.Name, screenW, screenH))
								end
							end

							if (g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox")) and g.TextTransparency < 0.98 then
								local raw = string.gsub(g.Text, "%s+", "")
								if raw ~= "" then
									local uiScale = computeUIScaleProduct(g, surf)
									local canvasFontPx = if g.TextScaled
										then estimateTextScaledFontPx(g)
										else (g.TextSize * uiScale)
									local effPx = math.round(canvasFontPx * projScale * 100) / 100
									local secondary = isSecondaryLabel(g, surf.Name)
									sMinAny = math.min(sMinAny, effPx)
									if not secondary then
										sMinContent = math.min(sMinContent, effPx)
									end
									local rec = {
										name = g.Name,
										canvasTextSize = math.round(canvasFontPx * 10) / 10,
										projScale = math.round(projScale * 1000) / 1000,
										effectivePx = effPx,
										secondary = secondary,
										text = trimSample(g.Text),
									}
									table.insert(sTexts, rec)
									if effPx < 11.95 then
										table.insert(sUnder12, rec)
									elseif effPx < 13.95 and not secondary then
										table.insert(sUnder14Content, rec)
									end
									if (g:IsA("TextLabel") or g:IsA("TextButton")) and not g.TextFits then
										table.insert(sOverflow, string.format("%s (%s)", g.Name, trimSample(g.Text)))
									end
								end
							end
						end
					end
				end

				surfaces3D[surf.Name] = {
					distStuds = math.round(distStuds * 100) / 100,
					canvasSize = tostring(surf.CanvasSize),
					textCount = #sTexts,
					minAnyPx = if sMinAny < math.huge then sMinAny else nil,
					minContentPx = if sMinContent < math.huge then sMinContent else nil,
					minButtonWidthPx = if sMinBtnW < math.huge then math.round(sMinBtnW * 10) / 10 else nil,
					minButtonHeightPx = if sMinBtnH < math.huge then math.round(sMinBtnH * 10) / 10 else nil,
					under12 = sUnder12,
					under14Content = sUnder14Content,
					overflow = sOverflow,
					smallButtons = sSmallBtns,
					labels = sTexts,
				}
			end
		end
	end

	-- 3. BillboardGui 3D pelanggan/pegawai/warga (CustomerOverhead, EmployeeTag, AmbientChatBubble)
	local billboards3D: { [string]: any } = {}
	local TARGET_BILLBOARDS = {
		CustomerOverhead = true,
		EmployeeTag = true,
		AmbientChatBubble = true,
	}
	for _, bb in ipairs(Workspace:GetDescendants()) do
		if bb:IsA("BillboardGui") and TARGET_BILLBOARDS[bb.Name] and bb.Enabled then
			local adornee = bb.Adornee or (if bb.Parent and bb.Parent:IsA("BasePart") then bb.Parent else nil)
			if adornee and adornee:IsA("BasePart") then
				local dist = (cam.CFrame.Position - adornee.Position).Magnitude
				if bb.MaxDistance <= 0 or dist <= bb.MaxDistance then
					local bucket = billboards3D[bb.Name]
					if not bucket then
						bucket = {
							countActive = 0,
							billboardOffsetPx = string.format("%dx%d", bb.Size.X.Offset, bb.Size.Y.Offset),
							minEffectivePx = math.huge,
							samples = {},
						}
						billboards3D[bb.Name] = bucket
					end
					bucket.countActive += 1
					if #bucket.samples < 4 then
						for _, lbl in ipairs(bb:GetDescendants()) do
							if (lbl:IsA("TextLabel") or lbl:IsA("TextButton")) and lbl.Visible and string.gsub(lbl.Text, "%s+", "") ~= "" then
								-- BillboardGui memakai UDim2.fromOffset(W, H) sehingga ukuran di layar konstan W x H px.
								local bbW = if bb.AbsoluteSize.X > 1 then bb.AbsoluteSize.X else bb.Size.X.Offset
								local bbH = if bb.AbsoluteSize.Y > 1 then bb.AbsoluteSize.Y else bb.Size.Y.Offset
								local boxW = bbW * lbl.Size.X.Scale + lbl.Size.X.Offset
								local boxH = bbH * lbl.Size.Y.Scale + lbl.Size.Y.Offset
								local padY = 0
								local pad = lbl:FindFirstChildOfClass("UIPadding")
								if pad then
									padY = pad.PaddingTop.Offset + pad.PaddingBottom.Offset + boxH * (pad.PaddingTop.Scale + pad.PaddingBottom.Scale)
								end
								local effPx = if lbl.TextScaled and lbl.AbsoluteSize.X > 1
									then estimateTextScaledFontPx(lbl)
									else math.floor(math.max(1, boxH - padY) * 0.72)
								bucket.minEffectivePx = math.min(bucket.minEffectivePx, effPx)
								table.insert(bucket.samples, {
									label = lbl.Name,
									boxPx = string.format("%.1fx%.1f", boxW, boxH),
									effectivePx = effPx,
									secondary = isSecondaryLabel(lbl, bb.Name),
									text = trimSample(lbl.Text),
								})
							end
						end
					end
				end
			end
		end
	end
	for _, b in pairs(billboards3D) do
		if b.minEffectivePx == math.huge then
			b.minEffectivePx = nil
		end
	end

	local overlaps, hudCoveragePct = checkHudOverlaps()

	return {
		tag = tag,
		hudCoveragePct = hudCoveragePct,
		textCount2D = textCount2D,
		minAny2DPx = if minAny2DPx < math.huge then minAny2DPx else nil,
		minContent2DPx = if minContent2DPx < math.huge then minContent2DPx else nil,
		minSecondary2DPx = if minSecondary2DPx < math.huge then minSecondary2DPx else nil,
		under12Count = #under12_2D,
		under14ContentCount = #under14Content_2D,
		under12 = under12_2D,
		under14Content = under14Content_2D,
		secondary12to14 = secondary12to14_2D,
		overflow = overflow2D,
		truncated = truncated2D,
		buttonCount2D = buttonCount2D,
		minButtonWidthPx = if minBtnW2D < math.huge then math.round(minBtnW2D * 10) / 10 else nil,
		minButtonHeightPx = if minBtnH2D < math.huge then math.round(minBtnH2D * 10) / 10 else nil,
		smallButtons = smallButtons2D,
		hudOverlapsCount = #overlaps,
		hudOverlaps = overlaps,
		surfaces3D = surfaces3D,
		billboards3D = billboards3D,
	}
end

local mainHud = playerGui:FindFirstChild("PPOB_MainHUD")
local hudRoot = mainHud and mainHud:FindFirstChild("HUDRoot")
local insetTL, insetBR = GuiService:GetGuiInset()
local mode = tostring((_G :: any)._UkurTeksMode or "current")
local out: { [string]: any } = {
	mode = mode,
	viewport = string.format("%dx%d", math.round(cam.ViewportSize.X), math.round(cam.ViewportSize.Y)),
	safeCanvas = if hudRoot and hudRoot:IsA("GuiObject")
		then string.format("%dx%d", math.round(hudRoot.AbsoluteSize.X), math.round(hudRoot.AbsoluteSize.Y))
		else "n/a",
	guiInsetTop = math.round(insetTL.Y),
	guiInsetBottom = math.round(insetBR.Y),
	preferredInput = UserInputService.PreferredInput.Name,
	screens = {},
}

local bridge = playerGui:FindFirstChild("_StudioClientBridge")
if mode == "sweep" and bridge and bridge:IsA("BindableFunction") then
	bridge:Invoke("closeAllModals")
	out.screens.hud_idle = measureCurrentSnapshot("hud_idle")

	for _, case in ipairs({
		{ "openShop", "peralatan", "toko_peralatan" },
		{ "openShop", "karyawan", "toko_karyawan" },
		{ "openQuest", "misi", "misi_cerita" },
		{ "openQuest", "harian", "misi_harian" },
		{ "openQuest", "warga", "misi_buku_warga" },
		{ "openQuest", "kode", "misi_kode" },
		{ "openRebirth", nil, "rebirth" },
	}) do
		local ok = bridge:Invoke(case[1], case[2])
		if ok then
			out.screens[case[3]] = measureCurrentSnapshot(case[3])
		else
			out.screens[case[3]] = { error = "gagal membuka " .. tostring(case[3]) }
		end
	end
	bridge:Invoke("closeAllModals")
else
	local labelTag = tostring((_G :: any)._UkurTeksTag or "current")
	out.screens[labelTag] = measureCurrentSnapshot(labelTag)
end

return HttpService:JSONEncode(out)
