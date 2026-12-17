-- tools/stage0_polish/03c_fix_status_sign.luau
-- Fast incremental Edit-mode visual critique patch:
-- 1. Moves StatusSignAnchor & Stage0_StatusSignVisual on Plot_1..6 to left terrace corner (-24.6, 8.2, -13.8)
--    clear of all NPC queues & overhead labels, and sets both Front & Back faces to green "BUKA • MELAYANI PPOB"
--    by default (M2 PlotService toggles both faces to amber "ISTIRAHAT" when restMode activates).
-- 2. Elevates Minimarket Warga fascia sign PapanMinimarket by +1.2 studs cleanly above the striped awning.

local Workspace = game:GetService("Workspace")

local plots = Workspace:FindFirstChild("Plots")
local fixedPlots = 0

if plots then
	for i = 1, 6 do
		local p = plots:FindFirstChild("Plot_" .. i)
		local pg = p and p:FindFirstChild("PlotGround")
		if p and pg and pg:IsA("BasePart") then
			local targetCf = pg.CFrame * CFrame.new(-24.6, 8.2, -13.8)
			local anchor = p:FindFirstChild("StatusSignAnchor")
			if anchor and anchor:IsA("BasePart") then
				anchor.CFrame = targetCf
			end
			local vis = p:FindFirstChild("Stage0_StatusSignVisual", true)
			if vis and vis:IsA("Model") then
				vis:PivotTo(targetCf)
				local plaque = vis:FindFirstChild("StatusPlaque")
				if plaque and plaque:IsA("BasePart") then
					plaque:SetAttribute("StatusMode", "BUKA")
					for _, sg in ipairs(plaque:GetChildren()) do
						if sg:IsA("SurfaceGui") then
							local bg = sg:FindFirstChild("Background")
							if bg and bg:IsA("Frame") then
								bg.BackgroundColor3 = Color3.fromRGB(22, 134, 76)
								local t = bg:FindFirstChild("Title")
								if t and t:IsA("TextLabel") then
									t.Text = "BUKA"
									t.TextColor3 = Color3.fromRGB(255, 252, 236)
								end
								local s = bg:FindFirstChild("Subtitle")
								if s and s:IsA("TextLabel") then
									s.Text = "MELAYANI PPOB"
									s.TextColor3 = Color3.fromRGB(228, 255, 232)
								end
							end
						end
					end
				end
			end
			fixedPlots += 1
		end
	end
end

-- Elevate Minimarket Warga fascia sign cleanly above canopy
local ex = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("ExchangePoints")
local mini = ex and ex:FindFirstChild("minimarket_lokal")
local mSign = mini and mini:FindFirstChild("PapanMinimarket")
local fixedMini = false
if mSign and mSign:IsA("BasePart") then
	local pos = mSign.Position
	mSign.CFrame = CFrame.new(pos.X, 12.82, pos.Z) * mSign.CFrame.Rotation
	fixedMini = true
end

return string.format("03C_FIX_STATUS_SIGN DONE: fixedPlots=%d (StatusSign -> (-24.6, 8.2, -13.8) both faces BUKA green), fixedMinimarketSign=%s", fixedPlots, tostring(fixedMini))
