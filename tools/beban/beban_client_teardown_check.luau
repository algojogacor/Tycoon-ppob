--!strict
-- tools/beban/beban_client_teardown_check.luau
-- Jalankan di konteks Client sesudah beban_teardown.luau (Server).
-- Memastikan 0 rig pelanggan/kasir sintetis Plot_2..6 tersisa di ClientCustomerPool.

local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local npcPool = Workspace:FindFirstChild("ClientCustomerPool")
local leftovers: { string } = {}
local t0 = os.clock()
while os.clock() - t0 < 3.0 do
	table.clear(leftovers)
	if npcPool then
		for _, ch in ipairs(npcPool:GetChildren()) do
			if ch:IsA("Model") then
				for pIdx = 2, 6 do
					if string.sub(ch.Name, 1, 6) == string.format("NPC_p%d", pIdx)
						or string.sub(ch.Name, 1, 11) == string.format("KasirNPC_P%d", pIdx) then
						table.insert(leftovers, ch.Name)
						break
					end
				end
			end
		end
	end
	if #leftovers == 0 then
		break
	end
	task.wait(0.15)
end

if #leftovers > 0 then
	error("CLIENT_TEARDOWN_LEFTOVERS: " .. table.concat(leftovers, ", "))
end

return HttpService:JSONEncode({
	ok = true,
	synthLeftovers = 0,
	remainingPoolChildren = if npcPool then #npcPool:GetChildren() else 0,
	activeRigAttr = if npcPool then npcPool:GetAttribute("ActiveRigCount") else 0,
})
