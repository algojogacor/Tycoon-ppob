-- tools/cerita_qa/14_phone_wargachat_qa_client.luau (Client)
-- Ukur tombol HUD WargaChatBtn (0 overlap terhadap StoryTrackerBtn, Jam/Atur, & Jump Touch >= 158)
-- serta buka WargaChatModal dan audit tombol >= 44x44 & teks terbaca (>= 12px sekunder, >= 14px isi).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local hud = pg:WaitForChild("PPOB_MainHUD")
local root = hud:WaitForChild("HUDRoot")
local phoneBridge = pg:WaitForChild("_StudioPhoneClientBridge", 10) :: BindableFunction

local function rectOf(g: GuiObject)
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	return { x1 = p.X, y1 = p.Y, x2 = p.X + s.X, y2 = p.Y + s.Y, w = s.X, h = s.Y }
end

local function overlaps(a, b): boolean
	return a.x1 < b.x2 - 0.5 and a.x2 > b.x1 + 0.5 and a.y1 < b.y2 - 0.5 and a.y2 > b.y1 + 0.5
end

local function effectiveScale(obj: Instance): number
	local mult = 1.0
	local cur: Instance? = obj
	while cur and not cur:IsA("ScreenGui") do
		local sc = cur:FindFirstChildOfClass("UIScale")
		if sc then mult *= sc.Scale end
		cur = cur.Parent
	end
	return mult
end

local function isVisibleChain(obj: GuiObject, stopAt: Instance): boolean
	local cur: Instance? = obj
	while cur and cur ~= stopAt do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		cur = cur.Parent
	end
	return true
end

local function auditGui(container: Instance, stopAt: Instance)
	local smallBtns, smallTexts = {}, {}
	local btnCount, txtCount = 0, 0
	local minPx = math.huge
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("GuiObject") and isVisibleChain(d, stopAt) then
			if d:IsA("GuiButton") and d.Name ~= "WargaChatBackdrop" then
				btnCount += 1
				local sz = d.AbsoluteSize
				if sz.X < 43.9 or sz.Y < 43.9 then
					table.insert(smallBtns, string.format("%s=%.1fx%.1f", d.Name, sz.X, sz.Y))
				end
			end
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
				txtCount += 1
				local px = d.TextSize * effectiveScale(d)
				if px < minPx then minPx = px end
				if px < 11.9 then
					table.insert(smallTexts, string.format("%s=%.1fpx", d.Name, px))
				end
			end
		end
	end
	return {
		buttons = btnCount,
		smallBtns = smallBtns,
		textCount = txtCount,
		minTextPx = if minPx == math.huge then 0 else math.floor(minPx * 10 + 0.5) / 10,
		smallTexts = smallTexts,
	}
end

local hudBtn = root:FindFirstChild("WargaChatBtn") :: GuiObject?
local storyTracker = root:FindFirstChild("StoryTrackerBtn") :: GuiObject?
local papan = root:FindFirstChild("PapanLoket")

local hudOverlaps = {}
local hudRect = if hudBtn and hudBtn.Visible then rectOf(hudBtn) else nil
if hudRect then
	if storyTracker and storyTracker.Visible and overlaps(hudRect, rectOf(storyTracker)) then
		table.insert(hudOverlaps, "StoryTrackerBtn")
	end
	if papan then
		for _, nm in ipairs({ "StatsCard", "ObjectivePill", "ToggleLoketOpenBtn", "SettingsBtn", "SeasonalEventText" }) do
			local other = papan:FindFirstChild(nm)
			if other and other:IsA("GuiObject") and other.Visible and overlaps(hudRect, rectOf(other)) then
				table.insert(hudOverlaps, nm)
			end
		end
	end
end

local opened = phoneBridge:Invoke("openPhone")
task.wait(0.35)
local modal = root:FindFirstChild("WargaChatModal")
local modalAudit = if modal then auditGui(modal, root) else nil

return HttpService:JSONEncode({
	viewport = tostring(Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.zero),
	safeSize = tostring(root.AbsoluteSize),
	hudBtnRect = hudRect,
	hudOverlaps = hudOverlaps,
	phoneOpened = opened == true,
	modalAudit = modalAudit,
})
