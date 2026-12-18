--!strict
-- tools/beban/beban_client_measure.luau
-- Jalankan di konteks Client saat Play mode (desktop maupun simulator HP Samsung Galaxy A16/A06).
-- Mengunci kamera ke sudut standar Plot_1 + jalan utama (identik ukur_frame.luau di LAPORAN-POLISH.md),
-- menunggu warmup 2.5 dtk, lalu merekam 10 dtk bersih TANPA scan Workspace di dalam jendela sampel:
--   * FPS, PreRender frameMs (avg/P50/P95/P99/max)
--   * Stats.RenderCPUFrameTime * 1000 (ms)
--   * Fisika klien PreSimulation -> PostSimulation (ms)
--   * Heartbeat klien (ms)
--   * Deteksi throttle fokus Studio (simStepsPerRender >= 3 atau median > 55 ms)
-- Setelah jendela selesai, membaca memori (gcinfo + Stats per tag), jumlah instance,
-- rig pool (ClientCustomerPool), dan objek cuaca/pantulan jalan basah, lalu memulihkan kamera.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = assert(Players.LocalPlayer, "[beban_client_measure] Wajib di konteks Client!")
local camera = assert(Workspace.CurrentCamera, "[beban_client_measure] CurrentCamera nil")
local playerGui = player:WaitForChild("PlayerGui", 5)
local mainHud = playerGui and playerGui:FindFirstChild("PPOB_MainHUD")
if mainHud and mainHud:IsA("ScreenGui") then
	mainHud.Enabled = true
end

local savedCamType = camera.CameraType
local savedFov = camera.FieldOfView
local savedCFrame = camera.CFrame
local savedFocus = camera.Focus

local BIND_NAME = "BebanTestView"
RunService:UnbindFromRenderStep(BIND_NAME)
RunService:UnbindFromRenderStep("TestView")

local viewCF = CFrame.lookAt(Vector3.new(-66, 8, 145), Vector3.new(-66, 6, 188))
local viewFocus = CFrame.new(-66, 6, 188)

RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 10, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 57
	camera.Focus = viewFocus
	camera.CFrame = viewCF
end)

local function restoreCamera()
	RunService:UnbindFromRenderStep(BIND_NAME)
	camera.CameraType = savedCamType
	camera.FieldOfView = savedFov
	camera.CFrame = savedCFrame
	camera.Focus = savedFocus
end

local okRun, resultOrErr = pcall(function()
	-- Pemanasan 2.5 dtk agar streaming, rig pool, & partikel hujan stabil
	task.wait(2.5)

	local heapBeforeMb = gcinfo() / 1024
	local framesMs: { number } = {}
	local renderCpuMs: { number } = {}
	local physMs: { number } = {}
	local hbMs: { number } = {}

	local simSteps = 0
	local preSimAt = 0
	local sampling = true

	local connPreSim = RunService.PreSimulation:Connect(function()
		if not sampling then return end
		simSteps += 1
		preSimAt = os.clock()
	end)
	local connPostSim = RunService.PostSimulation:Connect(function()
		if not sampling or preSimAt <= 0 then return end
		table.insert(physMs, (os.clock() - preSimAt) * 1000)
		preSimAt = 0
	end)
	local connHb = RunService.Heartbeat:Connect(function(dt: number)
		if not sampling then return end
		table.insert(hbMs, dt * 1000)
	end)

	local t0 = os.clock()
	repeat
		local dt = RunService.PreRender:Wait()
		table.insert(framesMs, dt * 1000)
		table.insert(renderCpuMs, Stats.RenderCPUFrameTime * 1000)
	until os.clock() - t0 >= 10.0
	local dur = os.clock() - t0
	sampling = false

	connPreSim:Disconnect()
	connPostSim:Disconnect()
	connHb:Disconnect()

	local heapAfterMb = gcinfo() / 1024

	local function summarize(arr: { number })
		local copy = table.clone(arr)
		table.sort(copy)
		local n = #copy
		local function pct(f: number): number
			if n == 0 then return 0 end
			return math.round(copy[math.max(1, math.ceil(f * n))] * 100) / 100
		end
		local sum = 0
		for _, v in ipairs(copy) do sum += v end
		return {
			n = n,
			avg = if n > 0 then math.round((sum / n) * 100) / 100 else 0,
			median = pct(0.5),
			p95 = pct(0.95),
			p99 = pct(0.99),
			max = pct(1.0),
		}
	end

	local frameSummary = summarize(framesMs)
	local simStepsPerRender = if #framesMs > 0 then math.round((simSteps / #framesMs) * 100) / 100 else 0
	local focusThrottled = (simStepsPerRender >= 2.8) or (frameSummary.median >= 55.0)

	-- Audit instance, memori & cuaca SETELAH sampel frame berakhir (0 polusi ke P95/P99)
	local totalInst = 0
	local baseParts = 0
	local meshParts = 0
	local humanoids = 0
	local weatherCounts: { [string]: number } = {
		petakHujan = 0,
		estimasiTetes = 0,
		sorotAktif = 0,
		kilauPart = 0,
		genanganPart = 0,
		pitaPantulBeam = 0,
		jalanBasah = 0,
		jendelaNyala = 0,
		payung = 0,
	}

	for _, d in ipairs(Workspace:GetDescendants()) do
		totalInst += 1
		if d:IsA("BasePart") then
			baseParts += 1
			if d:IsA("MeshPart") then
				meshParts += 1
			end
			local nm = d.Name
			if nm == "KilauGenangan" then
				weatherCounts.kilauPart += 1
			elseif nm == "GenanganAir" then
				weatherCounts.genanganPart += 1
			elseif string.match(nm, "^JalanRaya_") and (d.Reflectance > 0.03 or d.Material == Enum.Material.SmoothPlastic) then
				weatherCounts.jalanBasah += 1
			elseif string.find(nm, "Jendela") and d.Material == Enum.Material.Neon then
				weatherCounts.jendelaNyala += 1
			end
		elseif d:IsA("Humanoid") then
			humanoids += 1
		elseif d:IsA("ParticleEmitter") and d.Enabled and d.Name == "Rintik" then
			weatherCounts.petakHujan += 1
			weatherCounts.estimasiTetes += math.ceil(d.Rate * d.Lifetime.Max)
		elseif d:IsA("SpotLight") and d.Name == "SorotJalan" and d.Enabled then
			weatherCounts.sorotAktif += 1
		elseif d:IsA("Beam") and d.Enabled and (string.find(d.Name, "Pantul") or string.find(d.Name, "Kilau")) then
			weatherCounts.pitaPantulBeam += 1
		elseif d.Name == "PayungGang" then
			weatherCounts.payung += 1
		end
	end

	-- Baca rig pool via atribut & _StudioClientBridge (tanpa require modul baru)
	local npcPool = Workspace:FindFirstChild("ClientCustomerPool")
	local poolInfo = {
		activeRigCount = if npcPool then (tonumber(npcPool:GetAttribute("ActiveRigCount")) or #npcPool:GetChildren()) else 0,
		crowdThrottleActive = if npcPool then (npcPool:GetAttribute("CrowdThrottleActive") == true) else false,
		farThrottledCount = if npcPool then (tonumber(npcPool:GetAttribute("FarThrottledCount")) or 0) else 0,
		poolChildren = if npcPool then #npcPool:GetChildren() else 0,
	}
	local clientBridge = playerGui and playerGui:FindFirstChild("_StudioClientBridge")
	local bridgePerfStats: any = nil
	if clientBridge and clientBridge:IsA("BindableFunction") then
		local okBr, uiState = pcall(function()
			return clientBridge:Invoke("getUIState")
		end)
		if okBr and typeof(uiState) == "table" then
			bridgePerfStats = uiState.perfStats
		end
	end

	-- Memori total & per tag
	local okTotalMem, totalMemMb = pcall(function()
		return Stats:GetTotalMemoryUsageMb()
	end)
	local memTags: { [string]: number } = {}
	for _, tagName in ipairs({ "Script", "Instances", "GraphicsParts", "GraphicsMeshParts", "GraphicsTexture", "PhysicsParts", "Animation", "Gui", "Sounds" }) do
		local okTag, mb = pcall(function()
			local enumItem = (Enum.DeveloperMemoryTag :: any)[tagName]
			return Stats:GetMemoryUsageMbForTag(enumItem)
		end)
		if okTag and typeof(mb) == "number" then
			memTags[tagName] = math.round(mb * 100) / 100
		end
	end

	local okDev, devName = pcall(function()
		return (game:GetService("StudioDeviceSimulatorService") :: any):GetDeviceAsync()
	end)
	local okQual, qualName = pcall(function()
		return tostring(settings().Rendering.QualityLevel)
	end)

	return HttpService:JSONEncode({
		context = "Client",
		seconds = math.round(dur * 100) / 100,
		fps = math.round((#framesMs / dur) * 100) / 100,
		frameMs = frameSummary,
		renderCpuMs = summarize(renderCpuMs),
		clientPhysicsMs = summarize(physMs),
		heartbeatMs = summarize(hbMs),
		simStepsPerRender = simStepsPerRender,
		focusThrottled = focusThrottled,
		clientLuaHeapBeforeMb = math.round(heapBeforeMb * 100) / 100,
		clientLuaHeapAfterMb = math.round(heapAfterMb * 100) / 100,
		studioProcessTotalMemMb = if okTotalMem then math.round((totalMemMb :: number) * 100) / 100 else -1,
		memoryTagsMb = memTags,
		instances = {
			workspaceDescendants = totalInst,
			baseParts = baseParts,
			meshParts = meshParts,
			humanoids = humanoids,
		},
		rigPool = poolInfo,
		bridgePerfStats = bridgePerfStats,
		weather = weatherCounts,
		env = {
			device = if okDev then tostring(devName) else "unknown",
			viewport = string.format("%dx%d", math.floor(camera.ViewportSize.X), math.floor(camera.ViewportSize.Y)),
			preferredInput = UserInputService.PreferredInput.Name,
			quality = if okQual then qualName else "unknown",
			streamingEnabled = Workspace.StreamingEnabled,
			clockTime = Workspace:GetAttribute("KampungClockTime"),
			raining = Workspace:GetAttribute("KampungHujan") == true,
			activeEvent = Workspace:GetAttribute("ActiveSeasonalEvent"),
		},
		limitations = "Studio Solo satu proses PC (termasuk beban Server+Editor di memori); Device Simulator hanya meniru resolusi/DPI/sentuh, bukan CPU/GPU/RAM/termal HP fisik; Plot_2..6 sintetis bukan 6 klien jaringan nyata.",
	})
end)

restoreCamera()
if not okRun then
	error(resultOrErr)
end
return resultOrErr
