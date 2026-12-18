--!strict
-- tools/beban/beban_6plot_setup.luau
-- Jalankan di konteks Server saat Play mode.
-- Mengaktifkan skenario beban maksimal 6 plot simultan (Plot_1 pemain upgrade penuh +
-- Plot_2..Plot_6 sintetis) dengan pelanggan R15, pegawai kasir R15, gangguan, event
-- "awal_bulan", serta jam malam hujan puncak (20.35 -> KampungHujan == true).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local t0 = os.clock()
local player = Players:GetPlayers()[1]
while not player and os.clock() - t0 < 8 do
	task.wait(0.2)
	player = Players:GetPlayers()[1]
end
assert(player, "[beban_6plot_setup] Tidak ada Player aktif di Play mode!")
if not player.Character then
	player.CharacterAdded:Wait()
end

local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
assert(bridge and bridge:IsA("BindableFunction"), "[beban_6plot_setup] _StudioTestBridge tidak ditemukan!")

-- Pastikan Plot_1 pemain dalam kondisi penuh (ekspansi Lv.2, 3 meja, 2 pegawai, seating Lv.3, AC Lv.3, QRIS)
bridge:Invoke("resetM4StateForQA", player, {
	loketName = "Loket Mandiri Jaya",
	cash = 250000,
	reputation = 55,
	tutorialsCompleted = 10,
	pauseSpawnSec = 6,
})
-- Keluar dari mode pembuka bila pemain baru (mock data Studio) agar Plot_1 menerima arus pelanggan reguler penuh
if (player:GetAttribute("OpeningStep") or 0) ~= 0 then
	bridge:Invoke("reassignPlot", player, 2)
	bridge:Invoke("reassignPlot", player, 1)
end
bridge:Invoke("setUpgrade", player, "plot_expand", 2)
bridge:Invoke("setUpgrade", player, "counter_unlock", 3)
bridge:Invoke("setUpgrade", player, "hire_kasir", 2)
bridge:Invoke("setUpgrade", player, "sign_level", 4)
bridge:Invoke("setUpgrade", player, "pc_level", 5)
bridge:Invoke("setUpgrade", player, "printer_level", 5)
bridge:Invoke("setUpgrade", player, "ac_level", 3)
bridge:Invoke("setUpgrade", player, "seating_level", 3)
bridge:Invoke("setUpgrade", player, "drawer_level", 3)
bridge:Invoke("setUpgrade", player, "qris_unlock", 1)

-- Jadwalkan event ramai + tahan jam malam hujan puncak (KampungWeather shower 20..22 -> rain == 1.0 di 20.35)
bridge:Invoke("setActiveEvent", player, "awal_bulan", 300)
local okHold = bridge:Invoke("holdClockTime", player, 20.35, 5)
if not okHold then
	bridge:Invoke("setClockTime", player, 20.35, 5)
end

-- Isi Plot_1 dengan 3 pelanggan di meja + 3 pelanggan antre/duduk
bridge:Invoke("clearCustomers", player, 5)
local p1Archetypes = { "ibu_token", "bapak_tagihan", "karyawan_qris", "pedagang_pasar", "mahasiswa_skripsi", "nenek_santai" }
for idx, arch in ipairs(p1Archetypes) do
	local cIdx: number? = if idx <= 3 then idx else nil
	bridge:Invoke("spawnTestCustomer", player, {
		archetypeId = arch,
		counterIndex = cIdx,
		immediate = (cIdx ~= nil),
		replaceCounter = (cIdx ~= nil),
		pauseAutoSpawnSec = 5,
	})
end

-- Aktifkan Plot_2..Plot_6 sintetis lengkap dengan 5 pelanggan/plot, kasir R15 aktif, dan gangguan
local okAct, actInfo = bridge:Invoke("activateSyntheticPlots", player, {
	initialCustomers = 5,
	extraEmployee = true,
	autoCollect = true,
	fastEquip = true,
	withDisruptions = true,
	pauseAutoSpawnSec = 4.0,
})
assert(okAct == true, "[beban_6plot_setup] activateSyntheticPlots gagal: " .. tostring(actInfo))

task.wait(0.6)
pcall(function()
	player:RequestStreamAroundAsync(Vector3.new(-66, 6, 188))
end)
local okStatus, status6 = bridge:Invoke("getSixPlotsStatus", player)
assert(okStatus == true and typeof(status6) == "table", "[beban_6plot_setup] getSixPlotsStatus gagal")
assert(status6.activePlotCount == 6, "[beban_6plot_setup] activePlotCount ~= 6: " .. tostring(status6.activePlotCount))

return HttpService:JSONEncode({
	ok = true,
	clockTime = Workspace:GetAttribute("KampungClockTime"),
	activeEvent = Workspace:GetAttribute("ActiveSeasonalEvent"),
	activePlotCount = status6.activePlotCount,
	totalCustomersAll = status6.totalCustomersAll,
	totalEmployeesAll = status6.totalEmployeesAll,
	serverLuaHeapMb = math.round((gcinfo() / 1024) * 100) / 100,
	workspaceDescendants = #Workspace:GetDescendants(),
	plots = status6.plots,
})
