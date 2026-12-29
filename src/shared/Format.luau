--!strict
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc" }

local Format = {}

function Format.number(value: number): string
	if value < 1000 then
		return tostring(math.floor(value))
	end
	local tier = math.min(#SUFFIXES - 1, math.floor(math.log10(value) / 3 + 1e-9))
	local scaled = value / 1000 ^ tier
	local pattern = if scaled < 10 then "%.2f" elseif scaled < 100 then "%.1f" else "%.0f"
	-- Round down so a price never looks affordable before it is.
	local step = if scaled < 10 then 100 elseif scaled < 100 then 10 else 1
	return string.format(pattern, math.floor(scaled * step + 1e-6) / step) .. SUFFIXES[tier + 1]
end

function Format.cash(value: number): string
	return "$" .. Format.number(value)
end

function Format.duration(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	if total < 60 then
		return `{total}s`
	end
	return string.format("%d:%02d", total // 60, total % 60)
end

-- For long waits: hours and minutes.
function Format.countdown(seconds: number): string
	local minutes = math.max(0, math.ceil(seconds / 60))
	return `{minutes // 60}h {minutes % 60}m`
end

return Format
