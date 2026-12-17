-- tools/stage0_polish/05c_server_swap_plot4.luau
-- Runs on Server during Play mode via the Studio-only _StudioTestBridge BindableFunction
-- to reassign the solo test player between Plot_1 and Plot_4 inside the REAL live Server VM!

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 5)
assert(bridge and bridge:IsA("BindableFunction"), "[05c_server_swap_plot4] _StudioTestBridge BindableFunction tidak ditemukan!")

local player = Players:GetPlayers()[1]
assert(player, "[05c_server_swap_plot4] Tidak ada player aktif!")

local curPlot = bridge:Invoke("getPlot", player)
local targetPlot = if curPlot == 4 then 1 else 4
local ok, info = bridge:Invoke("reassignPlot", player, targetPlot)
assert(ok, "[05c_server_swap_plot4] Reassign gagal: " .. tostring(info))

return string.format("SWAPPED_OK: Player %s moved from Plot_%s -> Plot_%d (%s)", player.Name, tostring(curPlot), targetPlot, tostring(info))
