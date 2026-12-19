--!strict
-- FormatUtil.luau
-- Utilitas pemformatan angka Rupiah, IDPEL, timer, dan label satuan tagihan.

local FormatUtil = {}

function FormatUtil.formatRupiah(amount: number): string
	local rounded = math.floor(amount + 0.5)
	local isNegative = rounded < 0
	local absVal = math.abs(rounded)
	local raw = tostring(absVal)

	local parts: { string } = {}
	local len = #raw
	while len > 3 do
		table.insert(parts, 1, string.sub(raw, len - 2, len))
		len -= 3
	end
	table.insert(parts, 1, string.sub(raw, 1, len))

	local formatted = "Rp" .. table.concat(parts, ".")
	if isNegative then
		return "-" .. formatted
	end
	return formatted
end

function FormatUtil.formatShortRupiah(amount: number): string
	local absVal = math.abs(amount)
	local prefix = if amount < 0 then "-Rp" else "Rp"
	if absVal >= 1_000_000 then
		local val = absVal / 1_000_000
		local str = string.gsub(string.format("%.2f", val), "%.?0+$", "")
		str = string.gsub(str, "%.", ",")
		return prefix .. str .. "jt"
	elseif absVal >= 1000 then
		local val = absVal / 1000
		local str = string.gsub(string.format("%.1f", val), "%.0$", "")
		str = string.gsub(str, "%.", ",")
		return prefix .. str .. "rb"
	end
	return FormatUtil.formatRupiah(amount)
end

function FormatUtil.formatIdpelGrouped(idpel: string): string
	local digits = string.gsub(idpel, "%D", "")
	local groups: { string } = {}
	local idx = 1
	local len = #digits
	while idx <= len do
		local endIdx = math.min(idx + 3, len)
		table.insert(groups, string.sub(digits, idx, endIdx))
		idx = endIdx + 1
	end
	return table.concat(groups, " ")
end

function FormatUtil.maskIdpel(idpel: string): string
	local digits = string.gsub(idpel, "%D", "")
	local len = #digits
	if len <= 6 then
		return digits
	end
	if len == 7 then
		return string.sub(digits, 1, 3) .. "**" .. string.sub(digits, 6, 7)
	end
	local head = string.sub(digits, 1, 4)
	local tail = string.sub(digits, len - 3, len)
	local stars = string.rep("*", math.max(2, len - 8))
	return head .. stars .. tail
end

function FormatUtil.formatTimer(seconds: number): string
	local clamped = math.max(0, math.floor(seconds))
	local mins = math.floor(clamped / 60)
	local secs = clamped % 60
	return string.format("%02d:%02d", mins, secs)
end

function FormatUtil.getBillUnitLabel(serviceId: string): string
	if serviceId == "tagihan_pln" or serviceId == "pdam" or serviceId == "bpjs" then
		return "Bulan"
	end
	return "Item"
end

return FormatUtil
