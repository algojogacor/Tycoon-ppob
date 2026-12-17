--!strict
-- tools/m3_qa/stage_m3_shot_4.luau
-- Menata adegan Screenshot #4 (m3_4_vip_customer_counter.png) di Client context saat Play mode:
-- Menampilkan Pelanggan VIP Juragan R15 bergaya emas (VIPJuraganHighlight Warm Gold + bros VIPGoldAccent + pill ★ VIP)
-- berdiri tepat di depan Counter_1 (PC workstation + Standee QRIS + Printer), dilengkapi OfflineEarningsBanner
-- ("★ SELAMAT DATANG KEMBALI, JURAGAN!") & HUD M3 lengkap tanpa modal tengah.
-- Mengembalikan string JSON berisi camPos & lookPos agar coordinator dapat meneruskannya langsung ke screen_capture!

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
qaRemote:InvokeServer("clearDisruptions")
qaRemote:InvokeServer("setRestMode", false)
qaRemote:InvokeServer("setClockTime", 10.0, 4) -- Kamis Pagi Cerah
qaRemote:InvokeServer("setRebirthCount", 1) -- Lv.1 Juragan Kampung (×1.75)
qaRemote:InvokeServer("setCash", 420000)
qaRemote:InvokeServer("setRep", 68)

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

-- Spawn VIP Juragan di Counter_1 + 1 warga duduk santai di ruang tunggu untuk suasana loket hidup
qaRemote:InvokeServer("clearCustomers", 120)
local okVip, vipCust = qaRemote:InvokeServer("spawnVIP", 1)
assert(okVip == true and typeof(vipCust) == "table", "Gagal spawn VIP Juragan di Counter_1!")
qaRemote:InvokeServer("spawnTestCustomer", {
	archetypeId = "nenek_santai",
	counterIndex = 0,
	immediate = true,
	pauseAutoSpawnSec = 120,
})

local plot = Workspace.Plots:FindFirstChild("Plot_1") :: Model
local c1 = plot and plot.Counters:FindFirstChild("Counter_1")
local empSpot = c1 and c1:FindFirstChild("EmployeeSpot") :: BasePart?
local custSpot = c1 and c1:FindFirstChild("CustomerSpot") :: BasePart?
local qrisAnchor = c1 and c1:FindFirstChild("QRISAnchor") :: BasePart?
assert(empSpot and custSpot, "Counter_1 EmployeeSpot / CustomerSpot tidak ditemukan!")

-- Tunggu sampai rig R15 VIP selesai berjalan ke depan meja Counter_1 agar tidak tertangkap di tengah jalan!
local npcPool = Workspace:WaitForChild("ClientCustomerPool", 5)
local vipRigName = "NPC_" .. tostring(vipCust.id)
local tWait = os.clock()
local vipRig: Model? = nil
while os.clock() - tWait < 4.5 do
	vipRig = if npcPool then npcPool:FindFirstChild(vipRigName) :: Model? else nil
	if vipRig then
		local rigPos = vipRig:GetPivot().Position
		local planarDist = Vector2.new(rigPos.X - custSpot.Position.X, rigPos.Z - custSpot.Position.Z).Magnitude
		if planarDist <= 0.55 then
			break
		end
	end
	task.wait(0.08)
end
task.wait(0.25)

-- Picu Offline Earnings (3 jam = 10.800 dtk) tepat sebelum capture agar OfflineEarningsBanner tampil segar!
local okOff, offInfo = qaRemote:InvokeServer("simulateOfflineEarnings", 10800)
reqSync:FireServer()
task.wait(0.25)
clientBridge:Invoke("closeAllModals")

-- Bersihkan toast sementara namun pertahankan OfflineEarningsBanner tetap menyala!
local hudRoot = player.PlayerGui:FindFirstChild("PPOB_MainHUD")
	and player.PlayerGui.PPOB_MainHUD:FindFirstChild("HUDRoot")
local offBannerVisible = false
if hudRoot then
	local toastStack = hudRoot:FindFirstChild("ToastStack")
	if toastStack then
		for _, ch in ipairs(toastStack:GetChildren()) do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
	end
	local offBanner = hudRoot:FindFirstChild("OfflineEarningsBanner") :: Frame?
	if offBanner then
		offBanner.Visible = true
		offBannerVisible = true
	end
end

-- Tempatkan karakter pemain di samping kiri belakang meja agar kamera menatap bersih ke VIP Juragan + Standee QRIS + PC
local toFront = Vector3.new(custSpot.Position.X - empSpot.Position.X, 0, custSpot.Position.Z - empSpot.Position.Z)
if toFront.Magnitude < 0.05 then
	toFront = Vector3.new(0, 0, -1)
else
	toFront = toFront.Unit
end
local rightVec = Vector3.yAxis:Cross(toFront).Unit

if player.Character then
	local sideStand = empSpot.Position - rightVec * 4.2 + Vector3.new(0, 3.0, 0)
	player.Character:PivotTo(CFrame.lookAt(sideStand, custSpot.Position + Vector3.new(0, 3.0, 0)))
end

-- Sudut over-the-counter 3/4: memperlihatkan meja kasir (PC + QRIS + Printer) + sosok penuh VIP Juragan R15 + pill ★ VIP
local camPosVec = empSpot.Position - toFront * 1.15 + rightVec * 1.65 + Vector3.new(0, 4.85, 0)
local vipFocusBase = if vipRig then vipRig:GetPivot().Position else (custSpot.Position + Vector3.new(0, 3.0, 0))
local lookPosVec = if qrisAnchor
	then (vipFocusBase * 0.72 + qrisAnchor.Position * 0.28 + Vector3.new(0, 0.55, 0))
	else (vipFocusBase + Vector3.new(0, 0.45, 0))

local cam = Workspace.CurrentCamera
if cam then
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 58
	cam.CFrame = CFrame.lookAt(camPosVec, lookPosVec)
end
task.wait(0.2)

local function round2(n: number): number
	return math.round(n * 100) / 100
end

return HttpService:JSONEncode({
	shot = "m3_4_vip_customer_counter.png",
	status = "READY",
	vipRig = vipRigName,
	hasHighlight = (vipRig ~= nil and vipRig:FindFirstChild("VIPJuraganHighlight") ~= nil),
	offlineBannerVisible = offBannerVisible,
	offlineAmount = if okOff and typeof(offInfo) == "table" then offInfo.amount else 0,
	fov = 58,
	camPos = { round2(camPosVec.X), round2(camPosVec.Y), round2(camPosVec.Z) },
	lookPos = { round2(lookPosVec.X), round2(lookPosVec.Y), round2(lookPosVec.Z) },
})
