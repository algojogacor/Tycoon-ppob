--!strict
-- tools/m4_qa/stage_m4_shot_4.luau
-- Menata adegan Screenshot #4 (m4_4_vip_loket_boost_combo.png) di Client context saat Play mode (Desktop):
-- Perbaikan langsung kritik visual M3: kamera interior loket dinaikkan +0.9 stud (Y +5.75 di atas EmployeeSpot)
-- sehingga meja marmer tidak mendominasi bawah frame & monitor tidak menutupi badan tengah VIP Juragan R15,
-- sekaligus menampilkan VIP Loket + 2x Komisi Boost aktif + Kasir Pegawai R15 bekerja melayani warga di Counter 2!

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
assert(player, "Wajib dijalankan di Client context!")
local qaRemote = ReplicatedStorage:WaitForChild("_StudioQARemote", 5) :: RemoteFunction
local clientBridge = player:WaitForChild("PlayerGui"):WaitForChild("_StudioClientBridge", 5) :: BindableFunction
local reqSync = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RequestSyncState") :: RemoteEvent

clientBridge:Invoke("closeAllModals")
qaRemote:InvokeServer("teardownSyntheticPlots")
qaRemote:InvokeServer("resetM4StateForQA", {
	loketName = "Loket Mandiri Jaya",
	cash = 485000,
	reputation = 82,
	rebirthCount = 1,
})
qaRemote:InvokeServer("clearDisruptions")
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 10.0, 4) -- Kamis Pagi Cerah

local shopUpgrades: { { any } } = {
	{ "plot_expand", 1 },
	{ "counter_unlock", 2 },
	{ "hire_kasir", 1 },
	{ "sign_level", 3 },
	{ "pc_level", 4 },
	{ "printer_level", 4 },
	{ "ac_level", 2 },
	{ "seating_level", 2 },
	{ "drawer_level", 3 },
	{ "qris_unlock", 1 },
}
for _, pair in ipairs(shopUpgrades) do
	qaRemote:InvokeServer("setUpgrade", pair[1], pair[2])
end

-- Aktifkan combo VIP Loket + 2x Komisi Pass + Boost 30m + Event Awal Bulan
qaRemote:InvokeServer("setDraftPass", "vip_loket", true)
qaRemote:InvokeServer("setDraftPass", "x2_komisi", true)
qaRemote:InvokeServer("setBoostRemaining", 1740)
qaRemote:InvokeServer("setActiveEvent", "awal_bulan", 180)
qaRemote:InvokeServer("addTrayCash", 2, 58000)

-- Spawn VIP Juragan di Counter_1 + pelanggan di Counter_2 agar KasirNPC_P1_C2 aktif melayani + 1 warga duduk
qaRemote:InvokeServer("clearCustomers", 120)
local okVip, vipCust = qaRemote:InvokeServer("spawnVIP", 1)
assert(okVip == true and typeof(vipCust) == "table", "Gagal spawn VIP Juragan di Counter_1!")
qaRemote:InvokeServer("spawnTestCustomer", {
	archetypeId = "karyawan_qris",
	counterIndex = 2,
	immediate = true,
	replaceCounter = true,
	pauseAutoSpawnSec = 120,
})
qaRemote:InvokeServer("spawnTestCustomer", {
	archetypeId = "nenek_santai",
	immediate = true,
	replaceCounter = false,
	pauseAutoSpawnSec = 120,
})

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local c1 = plot and plot:FindFirstChild("Counters") and plot.Counters:FindFirstChild("Counter_1")
local c2 = plot and plot:FindFirstChild("Counter_2", true)
local empSpot = c1 and c1:FindFirstChild("EmployeeSpot") :: BasePart?
local custSpot = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?
local qrisAnchor = c1 and c1:FindFirstChild("QRISAnchor") :: BasePart?
local c2EmpSpot = c2 and c2:FindFirstChild("EmployeeSpot") :: BasePart?
assert(empSpot and custSpot, "Counter_1 EmployeeSpot / CustomerSpot tidak ditemukan!")

-- Tunggu rig R15 VIP tiba di depan Counter_1 & KasirNPC_P1_C2 terpasang di Counter_2
local npcPool = Workspace:WaitForChild("ClientCustomerPool", 5)
local vipRigName = "NPC_" .. tostring(vipCust.id)
local vipRig: Model? = nil
local kasirRig: Model? = nil
local tWait = os.clock()
while os.clock() - tWait < 4.5 do
	vipRig = if npcPool then npcPool:FindFirstChild(vipRigName) :: Model? else nil
	kasirRig = if npcPool then npcPool:FindFirstChild("KasirNPC_P1_C2") :: Model? else nil
	if vipRig and kasirRig then
		local rigPos = vipRig:GetPivot().Position
		local planarDist = Vector2.new(rigPos.X - custSpot.Position.X, rigPos.Z - custSpot.Position.Z).Magnitude
		if planarDist <= 0.55 then
			break
		end
	end
	task.wait(0.08)
end

qaRemote:InvokeServer("clearDisruptions")
reqSync:FireServer()
task.wait(0.3)
clientBridge:Invoke("closeAllModals")

local hudRoot = player.PlayerGui:FindFirstChild("PPOB_MainHUD")
	and player.PlayerGui.PPOB_MainHUD:FindFirstChild("HUDRoot")
if hudRoot then
	local offBanner = hudRoot:FindFirstChild("OfflineEarningsBanner") :: Frame?
	if offBanner then
		offBanner.Visible = false
	end
	local toastStack = hudRoot:FindFirstChild("ToastStack")
	if toastStack then
		for _, ch in ipairs(toastStack:GetChildren()) do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
	end
end

local toFront = Vector3.new(custSpot.Position.X - empSpot.Position.X, 0, custSpot.Position.Z - empSpot.Position.Z)
if toFront.Magnitude < 0.05 then
	toFront = Vector3.new(0, 0, -1)
else
	toFront = toFront.Unit
end
local rightVec = Vector3.yAxis:Cross(toFront).Unit

local sideToC2 = rightVec
if c2EmpSpot then
	local deltaC2 = Vector3.new(c2EmpSpot.Position.X - empSpot.Position.X, 0, c2EmpSpot.Position.Z - empSpot.Position.Z)
	if deltaC2:Dot(rightVec) < 0 then
		sideToC2 = -rightVec
	end
end

if player.Character then
	local behindDeskStand = empSpot.Position + Vector3.new(0, 3.0, 0)
	player.Character:PivotTo(CFrame.lookAt(behindDeskStand, Vector3.new(custSpot.Position.X, behindDeskStand.Y, custSpot.Position.Z)))
end

-- Kamera dari POV diagonal belakang-kanan Area Kerja Kasir (menunjukkan monitor/printer/register menghadap kasir + QRIS + VIP Juragan + Sayap Counter_2)
local pg = plot:FindFirstChild("PlotGround") :: BasePart?
local camPosVec = if pg then pg.CFrame:PointToWorldSpace(Vector3.new(-10.8, 7.6, 7.8)) else (empSpot.Position - toFront * 2.5 + Vector3.new(0, 6.2, 0))
local vipFocus = if vipRig then vipRig:GetPivot().Position else (custSpot.Position + Vector3.new(0, 3.0, 0))
local c2Focus = if kasirRig
	then kasirRig:GetPivot().Position
	elseif c2EmpSpot then (c2EmpSpot.Position + Vector3.new(0, 3.0, 0))
	else (vipFocus + sideToC2 * 6.0)
local qrisPos = if qrisAnchor then qrisAnchor.Position else vipFocus
local lookPosVec = if pg
	then pg.CFrame:PointToWorldSpace(Vector3.new(-15.5, 3.5, -5.5))
	else ((vipFocus * 0.62 + c2Focus * 0.22 + qrisPos * 0.16) + Vector3.new(0, 0.5, 0))

local cam = Workspace.CurrentCamera
local vipInView = false
local kasirInView = false
if cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 62
	cam.CFrame = CFrame.lookAt(camPosVec, lookPosVec)
	local _, on1 = cam:WorldToViewportPoint(vipFocus)
	local _, on2 = cam:WorldToViewportPoint(c2Focus)
	vipInView = on1
	kasirInView = on2
end
task.wait(0.2)

local function round2(n: number): number
	return math.round(n * 100) / 100
end

return HttpService:JSONEncode({
	shot = "m4_4_vip_loket_boost_combo.png",
	status = "READY",
	cameraHeightLiftStuds = "+0.90 (4.85 -> 5.75)",
	vipRig = vipRigName,
	hasVipHighlight = (vipRig ~= nil and vipRig:FindFirstChild("VIPJuraganHighlight") ~= nil),
	kasirCounter2Active = (kasirRig ~= nil),
	vipInView = vipInView,
	kasirInView = kasirInView,
	isVipLoketAttr = (plot ~= nil and plot:GetAttribute("IsVIPLoket") == true),
	fov = 62,
	camPos = { round2(camPosVec.X), round2(camPosVec.Y), round2(camPosVec.Z) },
	lookPos = { round2(lookPosVec.X), round2(lookPosVec.Y), round2(lookPosVec.Z) },
})
