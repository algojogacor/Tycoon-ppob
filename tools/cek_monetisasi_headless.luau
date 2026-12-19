--!strict
-- cek_monetisasi_headless.luau
-- Gate ketat headless (dijalankan lewat tools\cek_monetisasi.ps1 dengan shim Color3 + live MonetizationConfig.luau).
-- Memastikan seluruh katalog Batch 1 Soft Launch mematuhi keputusan owner:
--   - 9 Game Pass + 13 Developer Product (7 consumable + 6 donasi) = 22 item
--   - 1 Subscription (sub_paguyuban) NONAKTIF (enabled == false, id == "")
--   - 0 cash_pack_*, 0 x2_komisi, boost strictly 1.5x (+50%)
--   - Semua durasi berbasis waktu asli dunia nyata & tertulis eksplisit "menit asli" / "jam asli"
--   - Semua 6 donasi: isDonation == true, gameplayAdvantage == false, copy sukarela jelas
--   - 0 istilah developer di teks pemain
--   - Seluruh helper MonetizationConfig berfungsi benar
--   - Mode REQUIRE_LIVE_IDS: seluruh 22 item wajib memiliki id > 0 dan unik per jenis.

local function runMonetizationChecks(MonetizationConfig: any, requireLiveIds: boolean)
	local passed = 0
	local failed = 0

	local function check(cond: boolean, label: string)
		if cond then
			passed += 1
		else
			failed += 1
			print("FAIL: " .. label)
		end
	end

	local function countKeys(tbl: { [any]: any }): number
		local n = 0
		for _ in pairs(tbl) do
			n += 1
		end
		return n
	end

	local function hasBannedDevTerm(text: string): string?
		local low = string.lower(text)
		local banned = {
			"draft",
			"uji coba",
			"buy now",
			"pending_arya",
			"cash_pack",
			"cash pack",
			"x2_komisi",
			"x2 komisi",
			"2x komisi",
			"todo",
			"fixme",
		}
		for _, term in ipairs(banned) do
			if string.find(low, term, 1, true) ~= nil then
				return term
			end
		end
		return nil
	end

	-- 1. Jumlah katalog tepat 9 Game Pass + 13 Developer Product = 22
	check(#MonetizationConfig.Batch1PassOrder == 6, "Batch1PassOrder tepat 6 pass inti")
	check(#MonetizationConfig.Batch1CosmeticOrder == 3, "Batch1CosmeticOrder tepat 3 pass kosmetik")
	check(#MonetizationConfig.Batch1ConsumableOrder == 7, "Batch1ConsumableOrder tepat 7 consumable")
	check(#MonetizationConfig.Batch1DonationOrder == 6, "Batch1DonationOrder tepat 6 donasi")
	check(countKeys(MonetizationConfig.GamePasses) == 9, "Total GamePasses tepat 9")
	check(countKeys(MonetizationConfig.DeveloperProducts) == 13, "Total DeveloperProducts tepat 13")

	-- 2. Nol item terlarang
	local forbiddenKeys = {
		"x2_komisi",
		"cash_pack_small",
		"cash_pack_med",
		"cash_pack_large",
		"laci_besar",
		"extra_employee",
		"branch_express",
	}
	for _, fk in ipairs(forbiddenKeys) do
		check(MonetizationConfig.GamePasses[fk] == nil, "GamePasses tidak memuat " .. fk)
		check(MonetizationConfig.DeveloperProducts[fk] == nil, "DeveloperProducts tidak memuat " .. fk)
	end

	-- 3. Daftar harga & properti tepat sesuai persetujuan owner
	local expectedPasses: { [string]: number } = {
		starter_juragan = 29,
		rolling_auto = 49,
		auto_collect = 69,
		fast_process_2x = 89,
		tarif_premium = 99,
		vip_loket = 179,
		cos_rolling_colors = 29,
		cos_seragam_pack = 29,
		cos_papan_neon = 39,
	}
	local seenPassIds: { [number]: string } = {}
	for key, expPrice in pairs(expectedPasses) do
		local def = MonetizationConfig.GamePasses[key]
		check(def ~= nil, "Pass ada: " .. key)
		if def then
			check(def.key == key, "Pass key cocok: " .. key)
			check(def.fallbackPriceRobux == expPrice, string.format("Harga pass %s == %d R$", key, expPrice))
			local badTitle = hasBannedDevTerm(tostring(def.displayName or ""))
			local badDesc = hasBannedDevTerm(tostring(def.description or ""))
			local badEff = hasBannedDevTerm(tostring(def.effectSummary or ""))
			check(badTitle == nil, "Judul pass bebas istilah dev: " .. key .. (if badTitle then " [" .. badTitle .. "]" else ""))
			check(badDesc == nil, "Deskripsi pass bebas istilah dev: " .. key .. (if badDesc then " [" .. badDesc .. "]" else ""))
			check(badEff == nil, "Ringkasan pass bebas istilah dev: " .. key .. (if badEff then " [" .. badEff .. "]" else ""))
			if requireLiveIds then
				local idNum = tonumber(def.id) or 0
				check(idNum > 0 and idNum == math.floor(idNum), "Pass ID live valid > 0: " .. key .. "=" .. tostring(idNum))
				check(seenPassIds[idNum] == nil, "Pass ID unik: " .. key .. " vs " .. tostring(seenPassIds[idNum]))
				seenPassIds[idNum] = key
			end
		end
	end

	local expectedProducts: { [string]: { price: number, cat: string, dur: number?, mult: number?, don: boolean? } } = {
		kopi_lembur = { price = 15, cat = "bekal", dur = 900 },
		kupon_bank_3x = { price = 19, cat = "bekal" },
		deposit_darurat = { price = 25, cat = "bekal" },
		boost_komisi_30m = { price = 29, cat = "bekal", dur = 1800, mult = 1.5 },
		boost_komisi_60m = { price = 49, cat = "bekal", dur = 3600, mult = 1.5 },
		traktir_kampung_event = { price = 29, cat = "bekal", dur = 600 },
		spawn_vip_customer = { price = 35, cat = "bekal" },
		donasi_gorengan = { price = 10, cat = "donasi", don = true },
		donasi_esteh = { price = 25, cat = "donasi", don = true },
		donasi_kopisusu = { price = 50, cat = "donasi", don = true },
		donasi_nasipadang = { price = 100, cat = "donasi", don = true },
		donasi_tumpeng = { price = 250, cat = "donasi", don = true },
		donasi_kehormatan = { price = 500, cat = "donasi", don = true },
	}
	local seenProductIds: { [number]: string } = {}
	for key, spec in pairs(expectedProducts) do
		local def = MonetizationConfig.DeveloperProducts[key]
		check(def ~= nil, "Product ada: " .. key)
		if def then
			check(def.key == key, "Product key cocok: " .. key)
			check(def.category == spec.cat, "Product category cocok: " .. key)
			check(def.fallbackPriceRobux == spec.price, string.format("Harga product %s == %d R$", key, spec.price))
			if spec.dur then
				check(def.durationRealSec == spec.dur, string.format("Durasi asli %s == %ds", key, spec.dur))
				local descLow = string.lower(tostring(def.description or ""))
				local effLow = string.lower(tostring(def.effectSummary or ""))
				local lblLow = string.lower(tostring(def.durationLabel or ""))
				local hasRealDesc = string.find(descLow, "menit", 1, true) ~= nil and string.find(descLow, "asli", 1, true) ~= nil
					or (string.find(descLow, "jam", 1, true) ~= nil and string.find(descLow, "asli", 1, true) ~= nil)
				local hasRealEff = (string.find(effLow, "menit asli", 1, true) ~= nil) or (string.find(effLow, "jam asli", 1, true) ~= nil)
				local hasRealLbl = (string.find(lblLow, "menit asli", 1, true) ~= nil) or (string.find(lblLow, "jam asli", 1, true) ~= nil)
				check(hasRealDesc and hasRealEff and hasRealLbl, "Copy durasi eksplisit waktu asli: " .. key)
			end
			if spec.mult then
				check(def.boostMult == spec.mult, string.format("Boost mult %s == %.1f (+50%%)", key, spec.mult))
				check(string.find(tostring(def.displayName), "+50%", 1, true) ~= nil, "Judul boost mencantumkan +50%: " .. key)
			end
			if spec.don then
				check(def.isDonation == true, "Donasi bertanda isDonation=true: " .. key)
				check(def.gameplayAdvantage == false, "Donasi gameplayAdvantage=false: " .. key)
				local descLow = string.lower(tostring(def.description or ""))
				check(string.find(descLow, "sukarela", 1, true) ~= nil and string.find(descLow, "pengembang", 1, true) ~= nil, "Deskripsi donasi menyebut sukarela + pengembang: " .. key)
			end
			local badTitle = hasBannedDevTerm(tostring(def.displayName or ""))
			local badDesc = hasBannedDevTerm(tostring(def.description or ""))
			local badEff = hasBannedDevTerm(tostring(def.effectSummary or ""))
			check(badTitle == nil, "Judul product bebas istilah dev: " .. key .. (if badTitle then " [" .. badTitle .. "]" else ""))
			check(badDesc == nil, "Deskripsi product bebas istilah dev: " .. key .. (if badDesc then " [" .. badDesc .. "]" else ""))
			check(badEff == nil, "Ringkasan product bebas istilah dev: " .. key .. (if badEff then " [" .. badEff .. "]" else ""))
			if requireLiveIds then
				local idNum = tonumber(def.id) or 0
				check(idNum > 0 and idNum == math.floor(idNum), "Product ID live valid > 0: " .. key .. "=" .. tostring(idNum))
				check(seenProductIds[idNum] == nil, "Product ID unik: " .. key .. " vs " .. tostring(seenProductIds[idNum]))
				seenProductIds[idNum] = key
			end
		end
	end

	-- 4. Verifikasi Deposit Darurat & Starter Bundle
	check(MonetizationConfig.DeveloperProducts.deposit_darurat.depositReward == 150000, "Deposit Darurat = Rp150.000")
	check(MonetizationConfig.DeveloperProducts.kupon_bank_3x.couponCount == 3, "Kupon Bank = 3")
	local st = MonetizationConfig.GamePasses.starter_juragan
	check(st.isOneTimeBundle == true and st.starterGrants ~= nil, "Starter bundle bertanda 1x")
	if st.starterGrants then
		check(st.starterGrants.depositRupiah == 50000, "Starter deposit Rp50.000")
		check(st.starterGrants.kopiCount == 2, "Starter 2 kopi")
		check(st.starterGrants.bankCoupons == 1, "Starter 1 kupon bank")
	end

	-- 5. Langganan siap tapi NONAKTIF
	local sub = MonetizationConfig.Subscription
	check(sub.key == "sub_paguyuban", "Key subscription == sub_paguyuban")
	check(sub.enabled == false, "Subscription WAJIB nonaktif dulu")
	check(sub.id == "", "Subscription ID WAJIB kosong dulu")
	check(sub.fallbackPriceRobux >= 49, "Subscription >= 49 R$")

	-- 6. Kosmetik & donor tiers
	check(#MonetizationConfig.RollingDoorColors == 6, "6 pilihan warna rolling door")
	check(#MonetizationConfig.UniformStyles == 4, "4 opsi seragam (none + 3 seragam)")
	check(#MonetizationConfig.SignThemes == 4, "4 tema papan nama")
	check(#MonetizationConfig.DonorTiers == 6, "6 tingkatan gelar donatur")

	-- 7. Helper functions
	local k1, d1 = MonetizationConfig.getItem("tarif_premium")
	check(k1 == "gamepass" and d1 ~= nil and d1.fallbackPriceRobux == 99, "getItem gamepass")
	local k2, d2 = MonetizationConfig.getItem("donasi_tumpeng")
	check(k2 == "devproduct" and d2 ~= nil and d2.fallbackPriceRobux == 250, "getItem devproduct")
	local k3, d3 = MonetizationConfig.getItem("tidak_ada")
	check(k3 == nil and d3 == nil, "getItem unknown returns nil")

	check(MonetizationConfig.isUniformUnlockedByPasses("none", {}) == true, "Seragam none selalu terbuka")
	check(MonetizationConfig.isUniformUnlockedByPasses("rompi_koperasi", {}) == false, "Rompi terkunci tanpa pass")
	check(MonetizationConfig.isUniformUnlockedByPasses("rompi_koperasi", { starter_juragan = true }) == true, "Rompi terbuka via starter_juragan")
	check(MonetizationConfig.isUniformUnlockedByPasses("rompi_koperasi", { cos_seragam_pack = true }) == true, "Rompi terbuka via cos_seragam_pack")
	check(MonetizationConfig.isUniformUnlockedByPasses("batik_juragan", { starter_juragan = true }) == false, "Batik tidak terbuka via starter")
	check(MonetizationConfig.isUniformUnlockedByPasses("batik_juragan", { cos_seragam_pack = true }) == true, "Batik terbuka via cos_seragam_pack")

	check(MonetizationConfig.isSignThemeUnlockedByPasses("klasik", {}) == true, "Tema papan klasik terbuka")
	check(MonetizationConfig.isSignThemeUnlockedByPasses("emas_juragan", { starter_juragan = true }) == true, "Bingkai emas terbuka via starter")
	check(MonetizationConfig.isSignThemeUnlockedByPasses("neon_hijau", { starter_juragan = true }) == false, "Neon tidak terbuka via starter")
	check(MonetizationConfig.isSignThemeUnlockedByPasses("neon_hijau", { cos_papan_neon = true }) == true, "Neon terbuka via cos_papan_neon")

	local t0 = MonetizationConfig.getDonorTier(9)
	check(t0 == nil, "9 R$ belum dapat gelar donatur")
	local t10 = MonetizationConfig.getDonorTier(10)
	check(t10 ~= nil and t10.title == "Sahabat Loket", "10 R$ -> Sahabat Loket")
	local t500 = MonetizationConfig.getDonorTier(750)
	check(t500 ~= nil and t500.title == "Sesepuh Donatur", "750 R$ -> Sesepuh Donatur")

	check(MonetizationConfig.formatRealDuration(0) == "00:00", "formatRealDuration 0")
	check(MonetizationConfig.formatRealDuration(900) == "15:00", "formatRealDuration 900s -> 15:00")
	check(MonetizationConfig.formatRealDuration(3661) == "1:01:01", "formatRealDuration 3661s -> 1:01:01")

	print(string.format("MONETISASI_HEADLESS_RESULT: %d PASSED, %d FAILED (requireLiveIds=%s)", passed, failed, tostring(requireLiveIds)))
	if failed > 0 then
		error("Monetization headless gate gagal: " .. tostring(failed) .. " assertion.")
	end
end

return runMonetizationChecks
