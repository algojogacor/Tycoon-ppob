--!strict
-- Run in Studio in Edit mode or on the server after syncing Shared.CustomerRoute.
-- No spawning or scene mutation. This is a geometry check, not collision physics.
local Route = require(game:GetService("ReplicatedStorage").Shared.CustomerRoute)
local plots = workspace:FindFirstChild("Plots")
assert(plots, "Plots belum tersedia")
local report = {}
local count = 0
local maxGateDistance = 0
local function testRoute(plot: Model, cf: CFrame, target: BasePart, serial: number, outbound: boolean)
	local id = "p" .. plot.Name:sub(6) .. "_c" .. serial
	local path = Route.journey(plot, target.Position, id, outbound, 0)
	local gate = Route.gate(plot)
	local nearest = math.huge
	local endpoint = if outbound then path[1] else path[#path]
	assert((endpoint - target.Position).Magnitude < 0.01, "Tujuan salah")
	for i = 2, #path do
		local prev, curr = path[i-1], path[i]
		assert((curr - prev).Magnitude > 0.001, "Waypoint kembar")
		for sample = 0, 50 do
			local point = prev:Lerp(curr, sample / 50)
			local v = cf:PointToObjectSpace(point)
			nearest = math.min(nearest, (point - gate).Magnitude)
			if math.abs(v.X) < 35 and math.abs(v.Z + 27.5) < 0.5 then
				assert(math.abs(v.X) < 23.9, "Menabrak pagar depan")
			end
			if v.Z > -7.35 and v.Z < -1.3 then
				assert(v.X <= 13.9 or v.X > 27, "Memotong meja kasir 2")
			end
			if math.abs(v.Z + 13.4) < 0.55 then
				assert(v.X < 18.8, "Memotong jendela sayap")
			end
		end
	end
	assert(nearest < 2.1, "Tidak lewat gapura " .. plot.Name)
	maxGateDistance = math.max(maxGateDistance, nearest)
	count += 1
end

for index = 1, 6 do
	local plot = plots:FindFirstChild("Plot_" .. index)
	assert(plot and plot:IsA("Model"), "Plot hilang")
	local ground = plot:FindFirstChild("PlotGround")
	assert(ground and ground:IsA("BasePart"), "PlotGround hilang")
	local targets: { BasePart } = {}
	for i = 1, 3 do
		local folder = plot:FindFirstChild("Counter_" .. i, true)
		local spot = folder and folder:FindFirstChild("CustomerSpot")
		assert(spot and spot:IsA("BasePart"), "CustomerSpot hilang")
		table.insert(targets, spot)
	end
	for _, i in {1, 4, 8} do
		local spot = plot:FindFirstChild(string.format("QueueNode_%02d", i), true)
		assert(spot and spot:IsA("BasePart"), "QueueNode hilang")
		table.insert(targets, spot)
	end
	local durations = {}
	for _, target in targets do
		local duration = Route.arrival(plot, target, "p" .. index .. "_c1")
		table.insert(durations, string.format("%.2f", duration))
		for serial = 1, 5 do
			testRoute(plot, ground.CFrame, target, serial, false)
			testRoute(plot, ground.CFrame, target, serial, true)
		end
	end
	table.insert(report, plot.Name .. " (C1/C2/C3/Q1/Q4/Q8) " .. table.concat(durations, "/") .. " detik")
end
assert(count == 360)
table.insert(report, string.format("%d jalur lulus, jarak terjauh dari sumbu portal %.3f stud", count, maxGateDistance))
return table.concat(report, "\n")
