-- build_mega_kampung_06_verify.luau
-- Langkah 6: Hapus ServerStorage._MegaCache, audit 0 script, 0 y=0.00 surfaces, 0 unanchored parts,
-- cek kontrak koordinat 6 plot 68x56, cek world-AABB overlap antar landmark/rumah/plot,
-- dan cek zero real-world brands.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local Lighting = game:GetService("Lighting")

-- 1. Hapus ServerStorage._MegaCache
local cache = ServerStorage:FindFirstChild("_MegaCache")
if cache then
	cache:Destroy()
end

local issues = {}
local function fail(msg) table.insert(issues, "FAIL: " .. msg) end

-- 2. Audit 0 scripts di Workspace & ServerStorage
local scriptCount = 0
for _, root in ipairs({ Workspace, ServerStorage }) do
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			scriptCount += 1
			fail("Stray script: " .. d:GetFullName())
		end
	end
end

-- 3. Audit BaseParts: total count, unanchored, y=0.00 surfaces
local totalBP, unanchored, yZero = 0, 0, 0
local yZeroSamples = {}
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") and not d:IsA("Terrain") then
		totalBP += 1
		if not d.Anchored then
			unanchored += 1
		end
		-- Check horizontal top surface near y = 0.00 (only for large visible horizontal surfaces)
		if d.Transparency < 0.98 and math.abs(d.CFrame.UpVector.Y) > 0.95 then
			local topY = d.Position.Y + d.Size.Y * 0.5
			if math.abs(topY) < 0.015 then
				yZero += 1
				if #yZeroSamples < 10 then
					table.insert(yZeroSamples, string.format("%s(topY=%.4f)", d:GetFullName(), topY))
				end
			end
		end
	end
end
if totalBP >= 14500 then fail("BasePart count >= 14500: " .. totalBP) end
if unanchored > 0 then fail("Unanchored BaseParts: " .. unanchored) end
if yZero > 0 then fail("Surfaces at y=0.00 (" .. yZero .. "): " .. table.concat(yZeroSamples, ", ")) end

-- 4. Audit Baseplate & Streaming & Lighting
local bp = Workspace:FindFirstChild("Baseplate")
if not bp or not bp:IsA("BasePart") then
	fail("Baseplate missing")
else
	local topY = bp.Position.Y + bp.Size.Y * 0.5
	if math.abs(topY - (-0.08)) > 0.01 or bp.Size.X ~= 1320 or bp.Size.Z ~= 1320 then
		fail(string.format("Baseplate mismatch: sz=%s topY=%.3f", tostring(bp.Size), topY))
	end
end
if not Workspace.StreamingEnabled or Workspace.StreamingMinRadius ~= 128 or Workspace.StreamingTargetRadius ~= 260 then
	fail("Streaming settings mismatch")
end

local skyCount, atmoCount = 0, 0
for _, c in ipairs(Lighting:GetChildren()) do
	if c:IsA("Sky") then skyCount += 1 end
	if c:IsA("Atmosphere") then
		atmoCount += 1
		if math.abs(c.Density - 0.125) > 0.005 or math.abs(c.Haze - 0.32) > 0.01 then
			fail(string.format("Atmosphere mismatch: Density=%.3f Haze=%.3f", c.Density, c.Haze))
		end
	end
end
if skyCount ~= 1 or atmoCount ~= 1 then
	fail(string.format("Lighting Sky=%d Atmo=%d (expected 1/1)", skyCount, atmoCount))
end

-- 5. Audit 6 Expandable 68x56 Plots
local plotsFolder = Workspace:FindFirstChild("Plots")
local plotAABBs = {}
local function getWorldAABB(inst: Instance)
	local minX, maxX, minZ, maxZ = 1e9, -1e9, 1e9, -1e9
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.99 and d.Name ~= "JembatanMasukKavling" then
			local cf, sz = d.CFrame, d.Size
			for _, sx in ipairs({ -0.5, 0.5 }) do
				for _, szm in ipairs({ -0.5, 0.5 }) do
					local w = cf:PointToWorldSpace(Vector3.new(sz.X * sx, 0, sz.Z * szm))
					if w.X < minX then minX = w.X end
					if w.X > maxX then maxX = w.X end
					if w.Z < minZ then minZ = w.Z end
					if w.Z > maxZ then maxZ = w.Z end
				end
			end
		end
	end
	return minX, maxX, minZ, maxZ
end

for i = 1, 6 do
	local p = plotsFolder and plotsFolder:FindFirstChild("Plot_" .. i)
	if not p or not p:IsA("Model") then
		fail("Missing Plot_" .. i)
	else
		if p.ModelStreamingMode ~= Enum.ModelStreamingMode.Persistent then
			fail("Plot_" .. i .. " not Persistent")
		end
		local pg = p:FindFirstChild("PlotGround")
		if not pg or not pg:IsA("BasePart") or pg.Size.X ~= 68 or pg.Size.Z ~= 56 then
			fail("Plot_" .. i .. " PlotGround not 68x56")
		end
		local ez = p:FindFirstChild("ExpansionZones")
		if not ez or not ez:FindFirstChild("LahanEkspansi_1") or not ez:FindFirstChild("ExpansionWing_1") or not ez:FindFirstChild("LahanEkspansi_2") or not ez:FindFirstChild("ExpansionWing_2") then
			fail("Plot_" .. i .. " missing ExpansionZones children")
		end
		local cts = p:FindFirstChild("Counters")
		if not cts or not cts:FindFirstChild("Counter_1") or not cts:FindFirstChild("Counter_2") or not cts:FindFirstChild("Counter_3") then
			fail("Plot_" .. i .. " missing Counters 1..3")
		end
		local brand = tostring(p:GetAttribute("BrandTitle"))
		if not string.find(brand, "KAVLING LOKET KOSONG", 1, true) then
			fail("Plot_" .. i .. " BrandTitle not unclaimed default: " .. brand)
		end
		local x1, x2, z1, z2 = getWorldAABB(p)
		table.insert(plotAABBs, { name = p.Name, x1 = x1, x2 = x2, z1 = z1, z2 = z2 })
	end
end

-- 6. Audit Plot vs House/Landmark AABB Overlaps (world space!)
local env = Workspace.Map.Environment
local function overlaps(a, b, pad)
	return (a.x1 + pad < b.x2) and (a.x2 - pad > b.x1) and (a.z1 + pad < b.z2) and (a.z2 - pad > b.z1)
end

for _, folderName in ipairs({ "RumahWarga", "LandmarksKampung" }) do
	local f = env:FindFirstChild(folderName)
	if f then
		for _, child in ipairs(f:GetChildren()) do
			if child:IsA("Model") then
				local x1, x2, z1, z2 = getWorldAABB(child)
				local box = { name = child.Name, x1 = x1, x2 = x2, z1 = z1, z2 = z2 }
				for _, pb in ipairs(plotAABBs) do
					if overlaps(pb, box, 1.0) then
						fail(string.format("OVERLAP %s vs %s", pb.name, box.name))
					end
				end
			end
		end
	end
end

-- Check House vs House overlaps
local houseBoxes = {}
local rw = env:FindFirstChild("RumahWarga")
if rw then
	for _, h in ipairs(rw:GetChildren()) do
		if h:IsA("Model") then
			local x1, x2, z1, z2 = getWorldAABB(h)
			local box = { name = h.Name, x1 = x1, x2 = x2, z1 = z1, z2 = z2 }
			for _, prev in ipairs(houseBoxes) do
				if overlaps(prev, box, 1.5) then
					fail(string.format("HOUSE OVERLAP %s vs %s", prev.name, box.name))
				end
			end
			table.insert(houseBoxes, box)
		end
	end
end

-- 7. Audit forbidden real-world brand words in TextLabels
local forbidden = { "PLN", "PDAM", "BPJS", "INDOMARET", "ALFAMART", "GOJEK", "SHOPEE", "THERMOLOTH", "AKHIR PEKAN" }
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("TextLabel") then
		local up = string.upper(d.Text)
		for _, bad in ipairs(forbidden) do
			if string.find(up, bad, 1, true) then
				fail(string.format("Forbidden brand %q in %s (%q)", bad, d:GetFullName(), d.Text))
			end
		end
	end
end

local lines = {
	string.format("AUDIT SUMMARY: BaseParts=%d (<14500), Scripts=%d, Unanchored=%d, YZero=%d, Houses=%d, Landmarks=%d, Trees=%d",
		totalBP, scriptCount, unanchored, yZero,
		#env.RumahWarga:GetChildren(), #env.LandmarksKampung:GetChildren(), #env.PepohonanKampung:GetChildren()),
	string.format("ServerStorage._MegaCache exists=%s", tostring(ServerStorage:FindFirstChild("_MegaCache") ~= nil)),
	string.format("BundaranSpawn=%s | ExchangePoint=%s", tostring(Workspace.Map.BundaranSpawn.Position), tostring(Workspace.Map.ExchangePoint.Position)),
}
if #issues == 0 then
	table.insert(lines, "VERDICT: ALL CHECKS PASSED (0 ISSUES)!")
else
	table.insert(lines, string.format("VERDICT: %d ISSUES FOUND:", #issues))
	for _, iss in ipairs(issues) do table.insert(lines, "  " .. iss) end
end
return table.concat(lines, "\n")
