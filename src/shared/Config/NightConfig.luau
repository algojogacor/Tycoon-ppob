--!strict
-- NightConfig.luau
-- Konfigurasi terpusat Item 10 (Sistem Tidur Loket, Rolling Door 6 Plot, Risiko Kemalingan Malam,
-- Status Ngantuk/Tired) & prop 3D ATM_BankKampung untuk Bank Kampung Harapan.
-- Semua probabilitas adil, transparan, dan bebas merek asli.

local NightConfig = {}

export type NightStateRecord = {
	lastSleptDay: number,
	tiredLevel: number,
	rollingDoorClosed: boolean,
	lastBurglaryLoss: number,
	totalNightsSlept: number,
}

-- Jadwal tidur & pergantian hari (jam in-game 0..24)
NightConfig.Schedule = table.freeze({
	SleepWindowStartHour = 19.5, -- 19:30 malam mulai boleh tidur
	SleepWindowEndHour = 5.5, -- sampai 05:30 subuh
	DawnTiredHour = 5.5, -- lewat 05:30 tanpa tidur -> TiredLevel = 1
	MorningWakeHour = 6.5, -- 06:30 pagi bangun segar
	SoloSleepFadeSec = 2.6, -- durasi fade tidur solo (maju ke 06:30)
	MultiplayerSleepFadeSec = 3.5, -- durasi fade tidur singkat di server >1 pemain (tanpa ganggu pemain lain)
	JoinDawnGraceSec = 45.0, -- tenggang waktu pemain baru masuk sebelum kena penalti begadang di subuh pertama
})

-- Risiko kemalingan adil & terbaca (100% dikendalikan server)
NightConfig.Burglary = table.freeze({
	ChanceOpenDoor = 0.45, -- 45% peluang kemalingan jika tidur tanpa menutup rolling door
	ChanceClosedDoor = 0.0, -- 0% kemalingan jika rolling door tertutup (aman 100%)
	LossMinRate = 0.15, -- 15% potongan minimum kas/laci
	LossMaxRate = 0.25, -- 25% potongan maksimum kas/laci
})

-- Efek Ngantuk / TiredLevel
NightConfig.Tired = table.freeze({
	NormalWalkSpeed = 16.0,
	TiredWalkSpeed = 11.2,
	PatienceDrainMult = 1.20, -- +20% kesabaran pelanggan terkuras (dibaca CustomerService)
	CaptchaDigits = 5, -- 5 digit captcha + noise saat ngantuk (dibaca TransactionService)
	ToastMessage = "Matamu berat karena belum tidur semalaman. Badan terasa lesu dan pandangan mulai kabur.",
	BadgeText = "Ngantuk - Istirahat dulu",
})

-- Validasi jarak, rate-limit, & animasi
NightConfig.Security = table.freeze({
	RollingDoorMaxDist = 18.0,
	KasurMaxDist = 14.0,
	ATMMaxDist = 16.0,
	ToggleDoorCooldownSec = 0.75,
	SleepCooldownSec = 3.2,
	RollingDoorAnimSec = 0.85,
	ATMDefaultErrorSec = 45.0,
})

-- Palet visual hangat kampung Indonesia (roblox-loket-art, bebas merek asli)
NightConfig.Palette = table.freeze({
	-- Rolling Door ruko Indonesia
	DoorRailMetal = Color3.fromRGB(58, 64, 72),
	DoorBoxCream = Color3.fromRGB(224, 214, 192),
	DoorBoxTrim = Color3.fromRGB(24, 96, 66),
	DoorSlatLight = Color3.fromRGB(238, 228, 204),
	DoorSlatShade = Color3.fromRGB(222, 210, 184),
	DoorVentBand = Color3.fromRGB(26, 86, 62),
	DoorVentSlit = Color3.fromRGB(34, 42, 40),
	DoorHazardYellow = Color3.fromRGB(236, 188, 34),
	DoorHazardBlack = Color3.fromRGB(36, 40, 44),
	DoorHandleChrome = Color3.fromRGB(196, 204, 210),
	DoorPadlockBrass = Color3.fromRGB(222, 178, 48),

	-- Kasur & Dipan istirahat loket
	BedWood = Color3.fromRGB(142, 94, 52),
	BedWoodDark = Color3.fromRGB(98, 62, 34),
	BedMattress = Color3.fromRGB(240, 232, 210),
	BedMattressStripe = Color3.fromRGB(198, 218, 196),
	BedBlanket = Color3.fromRGB(28, 118, 82),
	BedBlanketTrim = Color3.fromRGB(186, 68, 52),
	BedPillow = Color3.fromRGB(252, 248, 238),
	BedBolster = Color3.fromRGB(244, 224, 174),
	BedMat = Color3.fromRGB(178, 142, 88),

	-- ATM Bank Kampung Harapan (hijau-emas khas bank kampung, 0 merek asli)
	ATMBoothGreen = Color3.fromRGB(20, 108, 66),
	ATMBoothDark = Color3.fromRGB(14, 78, 48),
	ATMBoothGold = Color3.fromRGB(224, 180, 56),
	ATMBoothCream = Color3.fromRGB(246, 238, 220),
	ATMGlassTint = Color3.fromRGB(178, 220, 228),
	ATMBodyMetal = Color3.fromRGB(54, 62, 70),
	ATMFrontPanel = Color3.fromRGB(224, 228, 230),
	ATMScreenReadyBg = Color3.fromRGB(14, 82, 54),
	ATMScreenReadyPill = Color3.fromRGB(40, 196, 106),
	ATMScreenErrorBg = Color3.fromRGB(118, 24, 24),
	ATMScreenErrorPill = Color3.fromRGB(232, 58, 52),
})

-- Koordinat default ATM di teras kanan Bank Kampung Harapan (bebas tabrakan teller, NPC, & kolom)
NightConfig.ATMPlacement = table.freeze({
	WorldPosition = Vector3.new(64.4, 0.65, 78.8),
	FacingLookVector = Vector3.new(0, 0, -1),
	FallbackOffsetFromBankPoint = Vector3.new(11.2, 0, 1.1),
	BrandTitle = "ATM BANK KAMPUNG HARAPAN",
	BrandSubtitle = "SETOR DEPOSIT LOKET • 24 JAM",
	PromptAction = "Setor Deposit (ATM)",
	PromptObject = "ATM Bank Kampung Harapan",
})

-- Suara mekanis terverifikasi dari SoundBank (Creator Store gratis, IsLoaded terverifikasi Studio)
NightConfig.Audio = table.freeze({
	RollingDoorRollId = "rbxassetid://9118939571", -- Servo Motor 12 (ProSoundEffects, di-pitch rendah -> gesekan rolling door besi)
	RollingDoorLatchId = "rbxassetid://9118046636", -- Ratchet Wrench Gear (ProSoundEffects -> klik kunci/gembok rolling door)
	BurglaryAlertId = "rbxassetid://9114130739", -- Door Buzzer 2 (ProSoundEffects -> alarm laporan kemalingan)
	MorningWakeId = "rbxassetid://9119802003", -- Synth Chime (ProSoundEffects -> lonceng pagi segar)
})

-- Salinan teks UI Bahasa Indonesia santai (100% diegetik, tanpa persentase RNG & tanpa em-dash)
NightConfig.Copy = table.freeze({
	OpenDoorPrompt = "Buka Rolling Door",
	CloseDoorPrompt = "Tutup Rolling Door",
	RollingDoorObject = "Rolling Door Loket",
	SleepPromptAction = "Tidur Sampai Pagi",
	SleepPromptObject = "Kasur Istirahat Loket",
	SleepConfirmTitle = "Istirahat Malam",
	SleepConfirmBody = "Mau tidur sampai besok pagi?",
	SleepConfirmStayAwakeBtn = "Tetap Bangun",
	SleepConfirmSleepBtn = "Tidur Sekarang",
	TooEarlyToSleep = "Hari masih terang dan badanmu belum capek. Istirahat malam baru enak mulai jam setengah delapan malam.",
	BurglaryReportTitle = "Gawat! Loket Kemalingan Semalam!",
	SafeMorningToast = "Tidur semalam nyenyak. Pintu loket aman terkunci dan badan sudah segar lagi.",
	LuckyOpenDoorToast = "Huff... baru sadar semalam rolling door lupa ditutup! Alhamdulillah uang di laci masih aman semua, besok jangan sampai lupa lagi.",
	OpenDoorLuckyLines = table.freeze({
		"Huff... baru sadar semalam rolling door lupa ditutup! Alhamdulillah uang di laci masih aman semua, besok jangan sampai lupa lagi.",
		"Astaga, pintu ruko ternyata kebuka dari semalam! Untung saja tidak ada yang masuk, kas masih utuh. Malam nanti wajib dikunci rapat.",
		"Ya ampun, semalam ketiduran sampai lupa gembok rolling door. Syukurlah isi laci masih aman semua, lain kali jangan teledor lagi.",
		"Waduh, angin pagi masuk kencang banget, ternyata rolling door belum ditutup semalam! Untung aman, besok malam harus cek pintu dulu sebelum tidur.",
	}),
})

function NightConfig.isInSleepHours(clockTime: number): boolean
	local h = clockTime % 24
	return h >= NightConfig.Schedule.SleepWindowStartHour or h < NightConfig.Schedule.SleepWindowEndHour
end

function NightConfig.canSleepNow(clockTime: number, tiredLevel: number): boolean
	if tiredLevel > 0 then
		return true
	end
	return NightConfig.isInSleepHours(clockTime)
end

return table.freeze(NightConfig)
