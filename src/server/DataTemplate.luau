--!strict
-- DataTemplate.luau
-- Template awal PlayerData & fungsi migrasi skema (Server-only).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DenominationsConfig = require(ReplicatedStorage.Shared.Config.DenominationsConfig)

local DataTemplate = {}

DataTemplate.SCHEMA_VERSION = 1

function DataTemplate.createDefault(): { [string]: any }
	local starterFloat = {}
	for denomStr, qty in pairs(DenominationsConfig.StarterFloat) do
		starterFloat[denomStr] = qty
	end

	return {
		schemaVersion = DataTemplate.SCHEMA_VERSION,
		loketName = "",
		cash = 0,
		lifetimeCommission = 0,
		reputation = 0,
		rebirthCount = 0,
		tutorialsCompleted = 0,
		drawerStock = starterFloat,
		upgrades = {
			pc_level = 1,
			printer_level = 1,
			seating_level = 0,
			ac_level = 0,
			sign_level = 0,
			qris_unlock = 0,
			plot_expand = 0,
			counter_unlock = 1,
			employee_count = 0,
			employee_speed = 1,
			cash_drawer_cap = 1,
			wifi_router = 1,
		},
		pendingTrayCash = {
			["1"] = 0,
			["2"] = 0,
			["3"] = 0,
		},
		boostExpiresAt = 0,
		dailyStreak = 0,
		lastDailyClaimAt = 0,
		questDayKey = "",
		dailyQuests = {},
		redeemedCodes = {},
		processedReceiptIds = {},
		lastLogoutAt = 0,
		settings = {
			musicMuted = false,
			sfxMuted = false,
			lowGraphics = false,
		},
	}
end

-- Tambahkan migrasi bertahap setiap kali SCHEMA_VERSION dinaikkan.
function DataTemplate.reconcile(saved: { [string]: any }): { [string]: any }
	local defaults = DataTemplate.createDefault()
	for k, v in pairs(defaults) do
		if saved[k] == nil then
			saved[k] = v
		elseif typeof(v) == "table" and typeof(saved[k]) == "table" then
			for subK, subV in pairs(v) do
				if saved[k][subK] == nil then
					saved[k][subK] = subV
				end
			end
		end
	end
	if typeof(saved.loketName) ~= "string" then
		saved.loketName = ""
	end
	saved.schemaVersion = DataTemplate.SCHEMA_VERSION
	return saved
end

return DataTemplate
