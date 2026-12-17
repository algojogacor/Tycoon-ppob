--!strict
-- EmployeesConfig.luau
-- Konfigurasi karyawan kasir R15 otomatis (`kasir_npc_default`) untuk Counter_2 & Counter_3:
-- tarif gaji periodik, kecepatan layanan, efisiensi komisi/tip, dan batas CashTray.

export type EmployeeSlotConfig = {
	slotIndex: number,
	requiredHireLevel: number,
	counterIndex: number,
	displayName: string,
	roleLabel: string,
	rigName: string,
}

local SLOTS: { [number]: EmployeeSlotConfig } = {
	[1] = {
		slotIndex = 1,
		requiredHireLevel = 1,
		counterIndex = 2, -- Loket 2 (tidak menyentuh Counter_1 milik pemain!)
		displayName = "Mbak Dewi",
		roleLabel = "Kasir Pegawai • Loket 2",
		rigName = "kasir_npc_default",
	},
	[2] = {
		slotIndex = 2,
		requiredHireLevel = 2,
		counterIndex = 3, -- Loket 3
		displayName = "Mas Rizki",
		roleLabel = "Kasir Pegawai • Loket 3",
		rigName = "kasir_npc_default",
	},
}

local EmployeesConfig = {
	-- Kontrak rig R15 di ReplicatedStorage.Assets.Employees.kasir_npc_default
	AssetsFolder = "Employees",
	RigName = "kasir_npc_default",
	DefaultRigName = "kasir_npc_default",
	MaxEmployees = 2,

	-- Pemetaan slot hire_kasir (1..2) -> Counter_2 & Counter_3
	AssignedCounters = {
		[1] = 2,
		[2] = 3,
	},
	CounterToSlot = {
		[2] = 1,
		[3] = 2,
	},
	Slots = SLOTS,

	-- Tarif gaji periodik yang adil (dipotong tiap 60 detik per pegawai aktif)
	WagePerEmployee = 3500,
	WageAmount = 3500,
	BaseWage = 3500,
	WageIntervalSec = 60.0,
	WagePeriodSec = 60.0,
	PauseWageDuringRest = true,

	-- Kecepatan layanan & efisiensi otomatis
	BaseServiceSec = 9.5,
	ServiceDurationSec = 9.5,
	CycleSec = 9.5,
	MinServiceSec = 4.2,
	PcLevelSpeedBonusSec = 0.65, -- tiap kenaikan pc_level mempercepat kasir NPC
	PrinterLevelSpeedBonusSec = 0.45, -- tiap kenaikan printer_level mempercepat kasir NPC

	CommissionEfficiency = 0.90, -- 90% efisiensi komisi dasar (tetap mendapat multiplier ruko/rebirth)
	Efficiency = 0.90,
	TipEfficiency = 0.65, -- 65% efisiensi tip pelanggan
	AutoRejectFraudChance = 0.85, -- kasir terlatih otomatis menolak mayoritas modus kasbon

	-- Batas penumpukan nampan uang fisik (CashTrayAnchor & CollectPad di Counter_2 / Counter_3)
	MaxTrayCashPerCounter = 150000,
	TrayCapPerCounter = 150000,
	MaxCashTray = 150000,
	MaxTotalTrayCash = 300000,
	MaxCollectDistanceStuds = 14.0,

	-- Ambang model visual tumpukan uang di ReplicatedStorage.Assets.Misc
	SmallStackThreshold = 1,
	BigStackThreshold = 40000,
	SmallStackAsset = "cash_stack_small",
	BigStackAsset = "cash_stack_big",
}

-- Menghitung durasi layanan 1 pelanggan oleh kasir R15 berdasarkan level PC & Printer loket.
function EmployeesConfig.getServiceDurationSec(upgrades: { [string]: number }?): number
	local upg = upgrades or {}
	local pcExtra = math.max(0, (upg.pc_level or 1) - 1) * EmployeesConfig.PcLevelSpeedBonusSec
	local prExtra = math.max(0, (upg.printer_level or 1) - 1) * EmployeesConfig.PrinterLevelSpeedBonusSec
	local raw = EmployeesConfig.BaseServiceSec - pcExtra - prExtra
	return math.clamp(raw, EmployeesConfig.MinServiceSec, EmployeesConfig.BaseServiceSec)
end

-- Menghitung total tagihan gaji periodik untuk jumlah kasir aktif (`hire_kasir`).
function EmployeesConfig.getTotalPeriodicWage(hiredCount: number): number
	if typeof(hiredCount) ~= "number" or hiredCount ~= hiredCount or hiredCount <= 0 then
		return 0
	end
	local count = math.clamp(math.floor(hiredCount), 0, EmployeesConfig.MaxEmployees)
	return count * EmployeesConfig.WagePerEmployee
end

-- Menentukan nama prefab tumpukan uang untuk nominal CashTray saat ini (`nil` jika Rp0).
function EmployeesConfig.getCashStackAsset(trayAmount: number): string?
	if typeof(trayAmount) ~= "number" or trayAmount ~= trayAmount or trayAmount < EmployeesConfig.SmallStackThreshold then
		return nil
	end
	if trayAmount >= EmployeesConfig.BigStackThreshold then
		return EmployeesConfig.BigStackAsset
	end
	return EmployeesConfig.SmallStackAsset
end

return EmployeesConfig
