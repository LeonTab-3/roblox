--!strict
-- Where everything on screen goes, for any screen size. Pure, so it can be tested.
local Layout = {}

export type Rect = { x: number, y: number, w: number, h: number }

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = math.round(x), y = math.round(y), w = math.round(w), h = math.round(h) }
end

-- The size factor: small phones shrink a little, tablets grow.
function Layout.scale(width: number, height: number): number
	return math.clamp(math.min(width, height) / 400, 0.8, 1.45)
end

function Layout.compute(width: number, height: number): { [string]: Rect }
	local s = Layout.scale(width, height)
	local m = 10 * s
	-- The fire button sits under the right thumb; the others fan out around it in an arc.
	local big, small, tiny = 96 * s, 58 * s, 46 * s
	local cx, cy = width - m - 70 * s, height - m - 84 * s
	local function around(dx: number, dy: number, size: number): Rect
		return rect(cx + dx * s - size / 2, cy + dy * s - size / 2, size, size)
	end
	return {
		health = rect(m, m, 190 * s, 52 * s),
		wave = rect(width / 2 - 120 * s, m, 240 * s, 52 * s),
		cash = rect(width - m - 130 * s, m, 130 * s, 44 * s),
		ammo = rect(width / 2 - 90 * s, height - m - 62 * s, 180 * s, 62 * s),
		shop = rect(m, height * 0.28, 112 * s, 40 * s),
		ready = rect(m, height * 0.28 + 48 * s, 112 * s, 40 * s),
		fire = around(0, 0, big),
		aim = around(0, -93, small),
		swap = around(-66, -66, small),
		reload = around(-93, 0, small),
		light = around(-132, -48, tiny),
	}
end

return Layout
