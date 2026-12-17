--!strict
-- RedeemCodesConfig.luau
-- Daftar kode promo resmi Tycoon Loket PPOB (Milestone 3 + v1.1).
-- Seluruh input pemain dinormalisasi dengan trim + string.upper di server.

export type RedeemCodeDef = {
	code: string,
	active: boolean,
	cash: number,
	rewardCash: number,
	reputation: number,
	rewardRep: number,
	refillSmallNotes: boolean,
	smallNotes: { [string]: number }?,
	boostSec: number,
	description: string,
}

local SMALL_NOTES_PACK: { [string]: number } = {
	["1000"] = 10,
	["2000"] = 8,
	["5000"] = 4,
}

local CODES: { [string]: RedeemCodeDef } = {
	LOKETBARU = {
		code = "LOKETBARU",
		active = true,
		cash = 15000,
		rewardCash = 15000,
		reputation = 0,
		rewardRep = 0,
		refillSmallNotes = true,
		smallNotes = SMALL_NOTES_PACK,
		boostSec = 0,
		description = "+Rp15.000 & isi ulang receh baki kasir!",
	},
	JURAGAN2026 = {
		code = "JURAGAN2026",
		active = true,
		cash = 0,
		rewardCash = 0,
		reputation = 0,
		rewardRep = 0,
		refillSmallNotes = false,
		smallNotes = nil,
		boostSec = 600,
		description = "Boost Komisi 2x selama 10 menit!",
	},
	KAMPUNGAMANAH = {
		code = "KAMPUNGAMANAH",
		active = true,
		cash = 25000,
		rewardCash = 25000,
		reputation = 5,
		rewardRep = 5,
		refillSmallNotes = false,
		smallNotes = nil,
		boostSec = 0,
		description = "+Rp25.000 & +5 Reputasi Kampung!",
	},
	STRUKEMAS = {
		code = "STRUKEMAS",
		active = true,
		cash = 10000,
		rewardCash = 10000,
		reputation = 3,
		rewardRep = 3,
		refillSmallNotes = false,
		smallNotes = nil,
		boostSec = 0,
		description = "+Rp10.000 & +3 Reputasi Kampung!",
	},
}

local CODE_ORDER: { string } = {
	"LOKETBARU",
	"JURAGAN2026",
	"KAMPUNGAMANAH",
	"STRUKEMAS",
}

local RedeemCodesConfig = {
	Order = CODE_ORDER,
	Codes = CODES,
}

function RedeemCodesConfig.normalizeCode(rawCode: any): string
	if typeof(rawCode) ~= "string" then
		return ""
	end
	local cleaned = string.gsub(rawCode, "%c", "")
	local trimmed = string.match(cleaned, "^%s*(.-)%s*$") or ""
	return string.upper(trimmed)
end

function RedeemCodesConfig.getCode(rawCode: any): RedeemCodeDef?
	local normalized = RedeemCodesConfig.normalizeCode(rawCode)
	if normalized == "" then
		return nil
	end
	return CODES[normalized]
end

return RedeemCodesConfig
