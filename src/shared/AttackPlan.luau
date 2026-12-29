--!strict
-- What the dragon does in its sleep: which spots an attack covers and how often one comes.
-- Pure functions, so the server and the warnings on the screen always agree.

local Config = require(script.Parent.Config)
local Layout = require(script.Parent.Layout)

-- Everything within `halfX` and `halfZ` of the middle is hit; meteors are round.
export type Attack = { kind: string, x: number, z: number, halfX: number, halfZ: number, hitAt: number }

local METEOR_SPREAD = 26
local METEOR_STAGGER = 0.22 -- seconds between the meteors of one shower

local AttackPlan = {}

function AttackPlan.pause(meter: number): number
	local share = math.clamp(meter / 100, 0, 1)
	return Config.AttackSecondsCalm + (Config.AttackSecondsRestless - Config.AttackSecondsCalm) * share
end

function AttackPlan.kindsIn(zone: number): { string }
	local kinds = {}
	for _, kind in Config.AttackOrder do
		if zone >= (Config.Attacks :: any)[kind].fromZone then
			table.insert(kinds, kind)
		end
	end
	return kinds
end

local function clampX(x: number): number
	return math.clamp(x, -Layout.HalfWidth, Layout.HalfWidth)
end

local function meteors(zone: number, x: number, z: number, now: number, random: () -> number): { Attack }
	local config = Config.Attacks.meteor
	local list = {}
	for index = 1, math.min(Config.MaxMeteors, 1 + math.floor(zone * 0.75)) do
		-- The first one goes for the player, the others make running away harder.
		local reach = if index == 1 then 0 else METEOR_SPREAD
		table.insert(list, {
			kind = "meteor",
			x = clampX(x + (random() * 2 - 1) * reach),
			z = math.min(-config.radius, z + (random() * 2 - 1) * reach),
			halfX = config.radius,
			halfZ = config.radius,
			hitAt = now + config.warn + (index - 1) * METEOR_STAGGER,
		})
	end
	return list
end

-- Everything that belongs to one attack on somebody standing at (x, z).
function AttackPlan.create(kind: string, x: number, z: number, now: number, random: () -> number): { Attack }
	if kind == "meteor" then
		return meteors(Layout.zoneAt(z) or 1, x, z, now, random)
	elseif kind == "slam" then
		local config = Config.Attacks.slam
		local middle = math.min(-config.halfDepth, z)
		return { { kind = kind, x = 0, z = middle, halfX = Layout.HalfWidth, halfZ = config.halfDepth, hitAt = now + config.warn } }
	end
	local config = Config.Attacks.beam
	local middle = math.min(-config.halfLength, z)
	return { { kind = "beam", x = clampX(x), z = middle, halfX = config.halfWidth, halfZ = config.halfLength, hitAt = now + config.warn } }
end

-- Shelters and the safe zone are never hit.
function AttackPlan.hits(attack: Attack, x: number, z: number): boolean
	if not Layout.isInCanyon(z) or Layout.isSheltered(x, z) then
		return false
	end
	local dx, dz = math.abs(x - attack.x), math.abs(z - attack.z)
	if attack.kind == "meteor" then
		return dx * dx + dz * dz <= attack.halfX * attack.halfX
	end
	return dx <= attack.halfX and dz <= attack.halfZ
end

return AttackPlan
