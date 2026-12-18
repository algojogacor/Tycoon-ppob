-- tools/cerita_qa/measure_story_ui.luau
-- Script Client QA: mengukur keterbacaan teks efektif, ukuran tombol sentuh (>= 44x44),
-- serta cek tabrakan StoryTrackerBtn terhadap elemen HUD lain pada desktop maupun Galaxy A16/A06.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local hud = pg:WaitForChild("PPOB_MainHUD")
local root = hud:WaitForChild("HUDRoot")

local function isVisibleChain(obj: GuiObject, stopAt: Instance): boolean
	local cur: Instance? = obj
	while cur and cur ~= stopAt do
		if cur:IsA("GuiObject") and not cur.Visible then
			return false
		end
		cur = cur.Parent
	end
	return true
end

local function effectiveScale(obj: Instance): number
	local mult = 1.0
	local cur: Instance? = obj
	while cur and not cur:IsA("ScreenGui") do
		local sc = cur:FindFirstChildOfClass("UIScale")
		if sc then
			mult *= sc.Scale
		end
		cur = cur.Parent
	end
	return mult
end

local function rectOf(g: GuiObject)
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	return { x1 = p.X, y1 = p.Y, x2 = p.X + s.X, y2 = p.Y + s.Y, w = s.X, h = s.Y }
end

local function overlaps(a, b): boolean
	return a.x1 < b.x2 - 0.5 and a.x2 > b.x1 + 0.5 and a.y1 < b.y2 - 0.5 and a.y2 > b.y1 + 0.5
end

local function auditContainer(container: Instance, stopAt: Instance)
	local buttons, smallBtns, textCount, smallTexts, overflowTexts = 0, {}, 0, {}, {}
	local minTextPx = math.huge
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("GuiObject") and isVisibleChain(d, stopAt) then
			if d:IsA("GuiButton") and d.Name ~= "StoryJournalBackdrop" and d.Name ~= "BukuManualBackdrop" then
				buttons += 1
				local sz = d.AbsoluteSize
				if sz.X < 43.9 or sz.Y < 43.9 then
					table.insert(smallBtns, string.format("%s=%.1fx%.1f", d.Name, sz.X, sz.Y))
				end
			end
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
				textCount += 1
				local px = d.TextSize * effectiveScale(d)
				if px < minTextPx then
					minTextPx = px
				end
				if px < 11.9 then
					table.insert(smallTexts, string.format("%s=%.1fpx", d.Name, px))
				end
				if not d.TextFits and d.TextTruncate == Enum.TextTruncate.None then
					table.insert(overflowTexts, d.Name .. ":" .. string.sub(d.Text, 1, 28))
				end
			end
		end
	end
	return {
		buttons = buttons,
		smallBtns = smallBtns,
		textCount = textCount,
		minTextPx = if minTextPx == math.huge then 0 else math.floor(minTextPx * 10 + 0.5) / 10,
		smallTexts = smallTexts,
		overflowTexts = overflowTexts,
	}
end

local report: { [string]: any } = {
	viewport = tostring(Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.zero),
	safeSize = tostring(root.AbsoluteSize),
	trackerOverlap = {},
}

local tracker = root:FindFirstChild("StoryTrackerBtn")
local papan = root:FindFirstChild("PapanLoket")
if tracker and tracker:IsA("GuiObject") and tracker.Visible and papan then
	local tr = rectOf(tracker)
	report.trackerRect = tr
	for _, nm in ipairs({ "StatsCard", "ObjectivePill", "SeasonalEventText", "FixDisruptionBtn", "ToggleLoketOpenBtn", "SettingsBtn", "LeftDock" }) do
		local other = papan:FindFirstChild(nm)
		if other and other:IsA("GuiObject") and other.Visible then
			local orRect = rectOf(other)
			if overlaps(tr, orRect) then
				table.insert(report.trackerOverlap, nm)
			end
		end
	end
	report.trackerAudit = auditContainer(tracker, root)
end

local dialog = root:FindFirstChild("StoryDialogueCard")
if dialog and dialog:IsA("GuiObject") and dialog.Visible then
	report.dialogueAudit = auditContainer(dialog, root)
end

local journal = root:FindFirstChild("StoryJournalModal")
if journal and journal:IsA("GuiObject") and journal.Visible then
	report.journalAudit = auditContainer(journal, root)
end

local cine = pg:FindFirstChild("PPOB_StoryCinematic")
if cine and cine:IsA("ScreenGui") and cine.Enabled then
	report.cinematicAudit = auditContainer(cine, cine)
end

local manualGui = pg:FindFirstChild("PPOB_BukuManualGui")
if manualGui and manualGui:IsA("ScreenGui") and manualGui.Enabled then
	local cover = manualGui:FindFirstChild("BukuManualCover")
	if cover then
		report.manualAudit = auditContainer(cover, manualGui)
	end
end

local panduanGui = pg:FindFirstChild("PPOB_PanduanDuniaGui")
if panduanGui and panduanGui:IsA("ScreenGui") and panduanGui.Enabled then
	local pill = panduanGui:FindFirstChild("PanduanUcapanWarga")
	if pill and pill:IsA("GuiObject") and pill.Visible then
		report.panduanAudit = auditContainer(pill, panduanGui)
	end
end

return HttpService:JSONEncode(report)
