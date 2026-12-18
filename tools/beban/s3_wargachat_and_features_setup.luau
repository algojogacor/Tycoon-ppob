--!strict
-- tools/beban/s3_wargachat_and_features_setup.luau
-- Setup Server untuk bukti tambahan studio-3:
-- 1) Aktifkan event & hadiah HP WargaChat + spawn 1 order WargaChat deterministik.
-- 2) Set override wrongIdpelRoll = 0.90 agar uji salah ketik IDPEL pasti memunculkan WRONG_TARGET (nama warga lain).
-- 3) Kembalikan karakter berdiri di belakang Counter_1 Plot_1 dengan saldo deposit memadai (300rb).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local player = assert(Players:GetPlayers()[1], "[s3_wargachat_and_features_setup] Tidak ada Player aktif!")
local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
local ppobBridge = ServerScriptService:WaitForChild("_StudioPPOBServerBridge", 8) :: BindableFunction
local phoneBridge = ServerScriptService:WaitForChild("_StudioPhoneServerBridge", 8) :: BindableFunction

bridge:Invoke("setActiveEvent", player, "awal_bulan", 300)
ppobBridge:Invoke("setDeposit", 300000)
ppobBridge:Invoke("setOverrides", {
	bootDurationSec = 0.4,
	payDurationSec = 0.5,
	wrongIdpelRoll = 0.90, -- Pasti memunculkan WRONG_TARGET (nama pelanggan berbeda!) saat salah ketik IDPEL
})

-- Berikan HP WargaChat & spawn 1 pesanan chat warga
phoneBridge:Invoke("grantPhone")
local okSpawn, spawnedOrder = phoneBridge:Invoke("spawnOrder")

-- Posisikan kembali ke belakang meja Counter_1 Plot_1
local plot1 = Workspace:FindFirstChild("Plots") and Workspace.Plots:FindFirstChild("Plot_1")
local c1 = plot1 and plot1:FindFirstChild("Counters") and plot1.Counters:FindFirstChild("Counter_1")
local empSpot = c1 and c1:FindFirstChild("EmployeeSpot") :: BasePart?
local custSpot = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?
if empSpot and custSpot and player.Character then
	local standPos = empSpot.Position + Vector3.new(0, 3.0, 0)
	local lookPos = Vector3.new(custSpot.Position.X, standPos.Y, custSpot.Position.Z)
	player.Character:PivotTo(CFrame.lookAt(standPos, lookPos))
end
pcall(function()
	if empSpot then
		player:RequestStreamAroundAsync(empSpot.Position)
	end
end)
task.wait(0.35)

local _, phoneSt = phoneBridge:Invoke("getState")
local _, ppobSt = ppobBridge:Invoke("getState", 1)
local st = bridge:Invoke("getState", player)
return HttpService:JSONEncode({
	ok = okSpawn == true,
	spawnedOrder = spawnedOrder,
	phoneState = phoneSt,
	beforeCash = st.cash,
	beforeDeposit = if typeof(ppobSt) == "table" then ppobSt.depositBalance else 0,
	pcState = if typeof(ppobSt) == "table" then ppobSt.pcState else "UNKNOWN",
	printerPowerOn = if typeof(ppobSt) == "table" then ppobSt.printerPowerOn else false,
})
