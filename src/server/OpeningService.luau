--!strict
-- Progres pembuka selesai saat transaksi pertama tercatat. Tidak ada hadiah
-- kedua atau kolom save baru. Pemain lama langsung bisa membuka loket.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.OpeningConfig)
local Route = require(Shared.CustomerRoute)
local Plots = require(script.Parent.PlotService)
local Economy = require(script.Parent.EconomyService)
local Opening = {}

type Session = {
	owner: Player, plot: Model, step: number, last: number,
	points: {Vector3}, banner: BasePart?,
}
local sessions: {[number]: Session} = {}
local completedListeners: {(Player, number) -> ()} = {}
local readyCallback: ((number) -> ())? = nil

function Opening.onCompleted(callback: (Player, number) -> ())
	if typeof(callback) == "function" then
		table.insert(completedListeners, callback)
	end
end

local function install(session: Session)
	if session.banner then return end
	local ground = session.plot:FindFirstChild("PlotGround")
	if not ground or not ground:IsA("BasePart") then return end
	local canvas = Instance.new("Part")
	canvas.Name = "SpandukWarga"
	canvas.Anchored, canvas.CanCollide, canvas.CanTouch, canvas.CanQuery = true, false, false, false
	canvas.CastShadow = false
	canvas.Material = Enum.Material.Fabric
	canvas.Color = Color3.fromRGB(255,192,45)
	canvas.Size = Vector3.new(22, 2.45, .07)
	canvas.CFrame = ground.CFrame * CFrame.new(-12,10.96,-17.08)
	canvas:SetAttribute("HariPertama",session.step~=0)
	canvas.Parent = session.plot
	session.banner = canvas
end

local function advance(session: Session, step: number)
	session.step = step
	local pl = session.owner
	if step == 0 or step >= 3 then install(session) end
	pl:SetAttribute("OpeningHint", if step > 0 then Config.steps[step].hint else nil)
	pl:SetAttribute("OpeningTarget", session.points[step])
	pl:SetAttribute("OpeningStep", step)
end

function Opening.register(index: number, owner: Player)
	local plot = Plots.getPlotModel(index)
	local data = Economy.getPlayerData(owner)
	if not plot or not data then return end
	local ground = plot:FindFirstChild("PlotGround")
	local spot = plot.Counters.Counter_1.EmployeeSpot :: BasePart
	local cf = if ground and ground:IsA("BasePart") then ground.CFrame else plot:GetPivot()
	local start = Route.journey(plot, spot.Position, "p"..index.."_c1", false, 0)[1]
	local points = {
		start + Vector3.new(0, 3.08, 0),
		cf:PointToWorldSpace(Vector3.new(-12, 3.2, -19.8)),
		cf:PointToWorldSpace(Vector3.new(-5, 3.2, -17)),
		spot.Position + Vector3.new(0, 2.9, 0),
	}
	local session: Session = {owner=owner, plot=plot, points=points, step=0, last=-1, banner=nil}
	sessions[index] = session
	local story = (data :: any).storyProgress
	local storyPassed = typeof(story) == "table" and story.prologueDone == true
	local fresh = not storyPassed and (data.totalCustomersServed or 0) == 0 and data.rebirthCount == 0 and (data.tutorialsCompleted or 0) == 0
	owner:SetAttribute("OpeningVisitor", if fresh then points[1] else nil)
	owner:SetAttribute("OpeningNeighbour", if fresh then points[3] else nil)
	owner:SetAttribute("OpeningFacing", cf.LookVector)
	advance(session, if fresh then 1 else 0)
end

function Opening.remove(index: number)
	local session = sessions[index]
	if not session then return end
	if session.banner then session.banner:Destroy() end
	sessions[index] = nil
end

function Opening.step(index: number): number
	local s = sessions[index]
	return if s then s.step else 0
end

function Opening.complete(index: number)
	local s = sessions[index]
	if s and s.step == 4 then
		advance(s, 0)
		Economy.sendToast(s.owner, "success", "Struk listrik Bu Sari beres! Beliau pamit sambil senyum mau cerita ke tetangga.")
		for _, cb in ipairs(completedListeners) do
			task.spawn(cb, s.owner, index)
		end
	end
end

local function handleOpeningStepRemote(player: Player, expected: any)
	local index = Plots.getPlayerPlotIndex(player)
	if not index then return end
	local s = sessions[index]
	if not s or s.owner ~= player or s.step ~= expected or s.step < 1 or s.step > 3 then return end
	local now = os.clock()
	if now - s.last < .45 then return end
	s.last = now
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then return end
	if (root.Position - s.points[s.step]).Magnitude > 10 then return end
	if Plots.isRestMode(index) then
		Economy.sendToast(player, "info", "Balik papan tanda loket ke BUKA dulu sebelum menyapa warga, ya.")
		return
	end
	local reply = Config.steps[s.step].reply
	advance(s, s.step + 1)
	Economy.sendToast(player, "info", reply)
	if s.step == 4 and readyCallback then readyCallback(index) end
end

function Opening.dispatchForTest(player: Player, resetRateLimit: boolean?, ...: any): (boolean, string?)
	if not RunService:IsStudio() then
		return false, "studio only"
	end
	if resetRateLimit == true then
		local index = Plots.getPlayerPlotIndex(player)
		local s = if index then sessions[index] else nil
		if s and s.owner == player then
			s.last = -1
		end
	end
	local packed = table.pack(...)
	local ok, err = pcall(function()
		handleOpeningStepRemote(player, packed[1])
	end)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

function Opening.init(remote: RemoteEvent, onReady: (number)->())
	readyCallback = onReady
	remote.OnServerEvent:Connect(handleOpeningStepRemote)
end

return Opening
