--!strict
-- Undangan mengisi slot kedatangan reguler berikutnya, tanpa mencetak uang/bonus baru.
-- Menyimpan posisi percakapan terverifikasi (origin) agar warga berjalan kontinu ke loket.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Dialog = require(Shared.Config.Neighbourhood)
local Plots = require(script.Parent.PlotService)
local Economy = require(script.Parent.EconomyService)
local Opening = require(script.Parent.OpeningService)

local Service = {}
local rng = Random.new()

export type Guest = {
	source: string,
	name: string,
	origin: Vector3?,
}

local pending: { [number]: Guest } = {}
local cooldown: { [number]: { [string]: number } } = {}
local lastCall: { [number]: number } = {}
local reserved: { [string]: number } = {}
local slotBusyUntil: { [number]: number } = {}
local onAcceptedCallback: ((number) -> ())? = nil
local answerRemote: RemoteEvent? = nil

function Service.onAccepted(cb: (number) -> ())
	onAcceptedCallback = cb
end

function Service.markSlotBusyUntil(index: number, untilClock: number)
	slotBusyUntil[index] = untilClock
end

function Service.clear(index: number)
	pending[index], cooldown[index], lastCall[index], slotBusyUntil[index] = nil, nil, nil, nil
	for key, owner in reserved do
		if owner == index then
			reserved[key] = nil
		end
	end
end

function Service.take(index: number): Guest?
	local guest = pending[index]
	pending[index] = nil
	return guest
end

function Service.peek(index: number): Guest?
	return pending[index]
end

function Service.release(source: string?)
	if source then
		reserved[source] = nil
	end
end

local function isFiniteVec3(v: any): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	return math.abs(v.X) < 2000 and math.abs(v.Y) < 500 and math.abs(v.Z) < 2000
end

-- Pejalan dianimasikan lokal di klien. Server memproyeksikan titik terdekat pada
-- pivot asli atau polilin Waypoint_1..N milik model tersebut.
local function closestPointOnResident(model: Model, pos: Vector3): (Vector3, number)
	local bestPt = model:GetPivot().Position
	local bestDist = (bestPt - pos).Magnitude
	local count = math.clamp(tonumber(model:GetAttribute("WaypointCount")) or 0, 0, 32)
	for i = 1, count do
		if i == count and model:GetAttribute("AmbientMode") ~= "loop" then
			break
		end
		local a = model:GetAttribute("Waypoint_" .. i)
		local b = model:GetAttribute("Waypoint_" .. (i % count + 1))
		if typeof(a) == "Vector3" and typeof(b) == "Vector3" then
			local d = b - a
			local t = math.clamp((pos - a):Dot(d) / math.max(0.01, d:Dot(d)), 0, 1)
			local candidate = a + d * t
			local dist = (pos - candidate).Magnitude
			if dist < bestDist then
				bestDist = dist
				bestPt = candidate
			end
		end
	end
	return bestPt, bestDist
end

local function nearby(model: Model, pos: Vector3): boolean
	local _, dist = closestPointOnResident(model, pos)
	return dist <= 13.0
end

local function resolveVerifiedOrigin(model: Model, playerPos: Vector3, clientPos: any): Vector3
	if isFiniteVec3(clientPos) then
		local cp = clientPos :: Vector3
		if (cp - playerPos).Magnitude <= 14.5 then
			local _, routeDist = closestPointOnResident(model, cp)
			if routeDist <= 4.5 then
				return cp
			end
		end
	end
	local fallbackPt, _ = closestPointOnResident(model, playerPos)
	return fallbackPt
end

local function handleInviteRemote(player: Player, resident: any, clientOrigin: any)
	local index = Plots.getPlayerPlotIndex(player)
	if not index then
		return
	end
	local now = os.clock()
	if now - (lastCall[index] or -5) < 0.65 then
		return
	end
	lastCall[index] = now

	local data = Economy.getPlayerData(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not data or not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then
		return
	end

	local source: string
	local name: string
	local origin: Vector3
	if resident == "Tetangga_warga_ronda" then
		local point = player:GetAttribute("OpeningNeighbour")
		if typeof(point) ~= "Vector3" or (root.Position - point).Magnitude > 12 then
			return
		end
		source, name, origin = resident, "Pak Darto", point
	else
		local map = workspace:FindFirstChild("Map")
		if
			not map
			or typeof(resident) ~= "Instance"
			or not resident:IsA("Model")
			or not resident:IsDescendantOf(map)
			or resident:FindFirstAncestor("QuestNPCs") ~= nil
			or not resident:FindFirstChildOfClass("Humanoid")
			or not nearby(resident, root.Position)
		then
			return
		end
		source = resident:GetFullName()
		name = Dialog.describe(resident, 0, false)
		origin = resolveVerifiedOrigin(resident, root.Position, clientOrigin)
	end

	local function reply(line: string)
		if answerRemote then
			answerRemote:FireClient(player, source, line)
		end
	end

	if Plots.isRestMode(index) then
		return reply("Lho, papannya masih tutup. Kabari kalau sudah buka, ya.")
	end
	if reserved[source] then
		return reply("Saya sudah janji mampir ke loket. Sampai nanti!")
	end
	if pending[index] or (slotBusyUntil[index] or 0) > now then
		return reply("Layani dulu yang tadi kamu ajak. Nanti kita ngobrol lagi.")
	end

	local seen = cooldown[index] or {}
	cooldown[index] = seen
	if (seen[source] or 0) > now then
		return reply("Tadi kita sudah ngobrol. Saya lanjut dulu, ya.")
	end
	seen[source] = now + 90

	local chance = 0.45
		+ math.min(0.22, data.reputation * 0.002)
		+ math.min(0.09, (data.upgrades.sign_level or 0) * 0.03)
	if rng:NextNumber() >= chance then
		return reply(Dialog.no[rng:NextInteger(1, #Dialog.no)])
	end

	reserved[source] = index
	pending[index] = {
		source = source,
		name = name,
		origin = origin,
	}

	if Opening.step(index) > 0 then
		reply("Boleh. Selesaikan dulu urusan Bu Sari, saya menyusul setelah itu.")
	else
		reply(Dialog.yes[rng:NextInteger(1, #Dialog.yes)])
		if onAcceptedCallback then
			task.defer(onAcceptedCallback, index)
		end
	end
end

function Service.dispatchForTest(player: Player, resetRateLimit: boolean?, ...: any): (boolean, string?)
	if not RunService:IsStudio() then
		return false, "studio only"
	end
	if resetRateLimit == true then
		local index = Plots.getPlayerPlotIndex(player)
		if index then
			lastCall[index] = nil
		end
	end
	local packed = table.pack(...)
	local ok, err = pcall(function()
		handleInviteRemote(player, packed[1], packed[2])
	end)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

function Service.init(request: RemoteEvent, answer: RemoteEvent)
	answerRemote = answer
	request.OnServerEvent:Connect(handleInviteRemote)
end

return Service
