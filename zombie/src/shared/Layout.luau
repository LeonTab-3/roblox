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
	local fire = rect(width - m - 112 * s, height - m - 132 * s, 92 * s, 92 * s)
	local reload = rect(fire.x - 80 * s, fire.y + 40 * s, 66 * s, 66 * s)
	local swap = rect(reload.x, reload.y - 78 * s, 66 * s, 66 * s)
	return {
		health = rect(m, m, 190 * s, 52 * s),
		wave = rect(width / 2 - 120 * s, m, 240 * s, 52 * s),
		cash = rect(width - m - 130 * s, m, 130 * s, 44 * s),
		ammo = rect(width / 2 - 90 * s, height - m - 62 * s, 180 * s, 62 * s),
		shop = rect(m, height * 0.28, 112 * s, 40 * s),
		ready = rect(m, height * 0.28 + 48 * s, 112 * s, 40 * s),
		fire = fire,
		aim = rect(fire.x + 13 * s, fire.y - 78 * s, 66 * s, 66 * s),
		reload = reload,
		swap = swap,
		light = rect(swap.x - 62 * s, swap.y + 14 * s, 50 * s, 50 * s),
	}
end

return Layout
