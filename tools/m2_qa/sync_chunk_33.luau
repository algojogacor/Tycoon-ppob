-- tools/m2_qa/sync_chunk_33.luau
-- Final Sync Chunk (33/33): Prunes obsolete scripts in synced roots & verifies all 36 M2 modules.

local bit32 = bit32

local function fnv1a32(str: string): number
	local h = 2166136261
	for i = 1, #str do
		h = bit32.bxor(h, string.byte(str, i))
		-- 16777619 = 0x01000193 = (1 << 24) + 0x193 (exact 32-bit unsigned multiply without float drift)
		local lo = (h % 65536) * 0x0193
		local hi = (math.floor(h / 65536) * 0x0193) % 65536
		local shift24 = (h % 256) * 16777216
		h = (lo + hi * 65536 + shift24) % 4294967296
	end
	return h
end

local ALLOWED = {
	["ReplicatedStorage/Shared/Config/CustomersConfig::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Config/DenominationsConfig::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Config/DisruptionsConfig::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Config/EmployeesConfig::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Config/EventsConfig::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Config/MonetizationConfig::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Config/SoundBank::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Config/TransactionsConfig::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Config/UpgradesConfig::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Config::Folder"] = true,
	["ReplicatedStorage/Shared/FormatUtil::ModuleScript"] = true,
	["ReplicatedStorage/Shared/RemotesContract::ModuleScript"] = true,
	["ReplicatedStorage/Shared/Types::ModuleScript"] = true,
	["ReplicatedStorage/Shared::Folder"] = true,
	["ServerScriptService/Server/CustomerService::ModuleScript"] = true,
	["ServerScriptService/Server/DataTemplate::ModuleScript"] = true,
	["ServerScriptService/Server/DevFallbackBuilder::ModuleScript"] = true,
	["ServerScriptService/Server/DisruptionService::ModuleScript"] = true,
	["ServerScriptService/Server/EconomyService::ModuleScript"] = true,
	["ServerScriptService/Server/EmployeeService::ModuleScript"] = true,
	["ServerScriptService/Server/PlotService::ModuleScript"] = true,
	["ServerScriptService/Server/TransactionService::ModuleScript"] = true,
	["ServerScriptService/Server/WorldCycleService::ModuleScript"] = true,
	["ServerScriptService/Server::Script"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/AudioController::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/ClientState::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/CustomerVisualController::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/InteractionController::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/PrinterFXController::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/UI/CounterPCModal::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/UI/ExchangeModal::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/UI/HUDController::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/UI/LoketNameModal::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/UI/PaymentModal::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/UI/ReceiptModal::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/UI/ShopModal::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/UI/Theme::ModuleScript"] = true,
	["StarterPlayer/StarterPlayerScripts/Client/UI::Folder"] = true,
	["StarterPlayer/StarterPlayerScripts/Client::LocalScript"] = true,
	["StarterPlayer/StarterPlayerScripts::StarterPlayerScripts"] = true,
}

local ROOTS = {
	{ service = "ReplicatedStorage", path = { "Shared" } },
	{ service = "ServerScriptService", path = { "Server" } },
	{ service = "StarterPlayer", path = { "StarterPlayerScripts", "Client" } },
}

-- Remove stale Edit-mode _StudioTestBridge if left over from old manual runs
local staleBridge = game:GetService("ServerScriptService"):FindFirstChild("_StudioTestBridge")
if staleBridge then
	staleBridge:Destroy()
end

local pruned = {}
local function pruneSubtree(svcName: string, inst: Instance, relPath: string)
	for _, child in ipairs(inst:GetChildren()) do
		local childRel = relPath .. "/" .. child.Name
		local key = svcName .. "/" .. childRel .. "::" .. child.ClassName
		if not ALLOWED[key] then
			table.insert(pruned, child:GetFullName())
			child:Destroy()
		else
			pruneSubtree(svcName, child, childRel)
		end
	end
end

for _, r in ipairs(ROOTS) do
	local cur: Instance? = game:GetService(r.service)
	for _, seg in ipairs(r.path) do
		cur = if cur then cur:FindFirstChild(seg) else nil
	end
	if cur then
		pruneSubtree(r.service, cur, table.concat(r.path, "/"))
	end
end

local MANIFEST = {
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "FormatUtil", "ModuleScript" } }, bytes = 2340, fnv32 = 3488244547, rel = "src/shared/FormatUtil.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "RemotesContract", "ModuleScript" } }, bytes = 1340, fnv32 = 597414333, rel = "src/shared/RemotesContract.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Types", "ModuleScript" } }, bytes = 4806, fnv32 = 165441580, rel = "src/shared/Types.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Config", "Folder" }, { "CustomersConfig", "ModuleScript" } }, bytes = 16910, fnv32 = 1779074037, rel = "src/shared/Config/CustomersConfig.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Config", "Folder" }, { "DenominationsConfig", "ModuleScript" } }, bytes = 5185, fnv32 = 1274911870, rel = "src/shared/Config/DenominationsConfig.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Config", "Folder" }, { "DisruptionsConfig", "ModuleScript" } }, bytes = 7038, fnv32 = 510174725, rel = "src/shared/Config/DisruptionsConfig.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Config", "Folder" }, { "EmployeesConfig", "ModuleScript" } }, bytes = 3905, fnv32 = 826773430, rel = "src/shared/Config/EmployeesConfig.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Config", "Folder" }, { "EventsConfig", "ModuleScript" } }, bytes = 1356, fnv32 = 707179764, rel = "src/shared/Config/EventsConfig.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Config", "Folder" }, { "MonetizationConfig", "ModuleScript" } }, bytes = 2084, fnv32 = 1477779556, rel = "src/shared/Config/MonetizationConfig.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Config", "Folder" }, { "SoundBank", "ModuleScript" } }, bytes = 9137, fnv32 = 2520881348, rel = "src/shared/Config/SoundBank.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Config", "Folder" }, { "TransactionsConfig", "ModuleScript" } }, bytes = 3146, fnv32 = 657446191, rel = "src/shared/Config/TransactionsConfig.luau" },
	{ service = "ReplicatedStorage", chain = { { "Shared", "Folder" }, { "Config", "Folder" }, { "UpgradesConfig", "ModuleScript" } }, bytes = 15438, fnv32 = 4017140124, rel = "src/shared/Config/UpgradesConfig.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" } }, bytes = 16177, fnv32 = 3167440916, rel = "src/server/init.server.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" }, { "CustomerService", "ModuleScript" } }, bytes = 52976, fnv32 = 1066367194, rel = "src/server/CustomerService.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" }, { "DataTemplate", "ModuleScript" } }, bytes = 1926, fnv32 = 3521584092, rel = "src/server/DataTemplate.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" }, { "DevFallbackBuilder", "ModuleScript" } }, bytes = 75275, fnv32 = 696529682, rel = "src/server/DevFallbackBuilder.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" }, { "DisruptionService", "ModuleScript" } }, bytes = 29306, fnv32 = 4108389145, rel = "src/server/DisruptionService.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" }, { "EconomyService", "ModuleScript" } }, bytes = 57795, fnv32 = 55625078, rel = "src/server/EconomyService.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" }, { "EmployeeService", "ModuleScript" } }, bytes = 23372, fnv32 = 4200873160, rel = "src/server/EmployeeService.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" }, { "PlotService", "ModuleScript" } }, bytes = 58264, fnv32 = 2075994219, rel = "src/server/PlotService.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" }, { "TransactionService", "ModuleScript" } }, bytes = 45520, fnv32 = 1934548172, rel = "src/server/TransactionService.luau" },
	{ service = "ServerScriptService", chain = { { "Server", "Script" }, { "WorldCycleService", "ModuleScript" } }, bytes = 16876, fnv32 = 3094626173, rel = "src/server/WorldCycleService.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" } }, bytes = 6073, fnv32 = 855491257, rel = "src/client/init.client.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "AudioController", "ModuleScript" } }, bytes = 10291, fnv32 = 309945158, rel = "src/client/AudioController.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "ClientState", "ModuleScript" } }, bytes = 20181, fnv32 = 1549621580, rel = "src/client/ClientState.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "CustomerVisualController", "ModuleScript" } }, bytes = 56190, fnv32 = 1136305579, rel = "src/client/CustomerVisualController.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "InteractionController", "ModuleScript" } }, bytes = 18491, fnv32 = 2713853808, rel = "src/client/InteractionController.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "PrinterFXController", "ModuleScript" } }, bytes = 18944, fnv32 = 1803385226, rel = "src/client/PrinterFXController.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "UI", "Folder" }, { "CounterPCModal", "ModuleScript" } }, bytes = 30713, fnv32 = 2141835218, rel = "src/client/UI/CounterPCModal.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "UI", "Folder" }, { "ExchangeModal", "ModuleScript" } }, bytes = 26875, fnv32 = 4171141429, rel = "src/client/UI/ExchangeModal.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "UI", "Folder" }, { "HUDController", "ModuleScript" } }, bytes = 35622, fnv32 = 3570215140, rel = "src/client/UI/HUDController.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "UI", "Folder" }, { "LoketNameModal", "ModuleScript" } }, bytes = 21657, fnv32 = 3590661384, rel = "src/client/UI/LoketNameModal.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "UI", "Folder" }, { "PaymentModal", "ModuleScript" } }, bytes = 34111, fnv32 = 3895424115, rel = "src/client/UI/PaymentModal.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "UI", "Folder" }, { "ReceiptModal", "ModuleScript" } }, bytes = 13682, fnv32 = 4086425548, rel = "src/client/UI/ReceiptModal.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "UI", "Folder" }, { "ShopModal", "ModuleScript" } }, bytes = 32967, fnv32 = 169208999, rel = "src/client/UI/ShopModal.luau" },
	{ service = "StarterPlayer", chain = { { "StarterPlayerScripts", "StarterPlayerScripts" }, { "Client", "LocalScript" }, { "UI", "Folder" }, { "Theme", "ModuleScript" } }, bytes = 4974, fnv32 = 2146603499, rel = "src/client/UI/Theme.luau" },
}

local issues = {}
local totalBytes = 0
for _, item in ipairs(MANIFEST) do
	local cur: Instance? = game:GetService(item.service)
	for _, pair in ipairs(item.chain) do
		cur = if cur then cur:FindFirstChild(pair[1]) else nil
	end
	local leafPair = item.chain[#item.chain]
	local expectedClass = leafPair[2]
	if not cur then
		table.insert(issues, "MISSING: " .. item.rel)
	elseif cur.ClassName ~= expectedClass then
		table.insert(issues, string.format("CLASS_MISMATCH %s: got %s expected %s", item.rel, cur.ClassName, expectedClass))
	else
		local src = (cur :: any).Source :: string
		totalBytes += #src
		if #src ~= item.bytes then
			table.insert(issues, string.format("LEN_MISMATCH %s: got %d expected %d", item.rel, #src, item.bytes))
		else
			local actualHash = fnv1a32(src)
			if actualHash ~= item.fnv32 then
				table.insert(issues, string.format("HASH_MISMATCH %s: got %u expected %u", item.rel, actualHash, item.fnv32))
			end
		end
	end
end

if #issues > 0 then
	error("SYNC_VERIFY_FAILED:\n" .. table.concat(issues, "\n"))
end

return string.format(
	"SYNC_VERIFY_PASS: %d/%d modules exact (total %d bytes) | Pruned=%d (%s)",
	#MANIFEST,
	#MANIFEST,
	totalBytes,
	#pruned,
	if #pruned > 0 then table.concat(pruned, ", ") else "none"
)
