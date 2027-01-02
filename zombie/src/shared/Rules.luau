--!strict
-- Pure game rules, shared by server, client and tests.
local Config = require(script.Parent.Config)

local Rules = {}

function Rules.isBossWave(wave: number): boolean
	return wave % Config.BossEvery == 0
end

function Rules.event(wave: number): string?
	if Rules.isBossWave(wave) then
		return "boss"
	elseif wave % Config.BloodMoonEvery == 0 then
		return "bloodmoon"
	elseif wave % Config.BlackoutEvery == 0 then
		return "blackout"
	end
	return nil
end

function Rules.waveSize(wave: number, players: number): number
	local base = 7 + wave * 2.2
	return math.floor(math.min(220, base * (1 + (players - 1) * 0.6)))
end

function Rules.zombieHealth(kindId: string, wave: number, players: number, difficulty: number): number
	local kind = Config.ZombieById[kindId]
	local growth = 1 + (wave - 1) * 0.07 + math.max(0, wave - 20) * 0.04
	local team = if kindId == "boss" then 1 + (players - 1) * 0.75 else 1
	return math.floor(kind.health * growth * team * Config.Difficulties[difficulty].health)
end

-- The list of zombie kinds of one wave, bosses last.
function Rules.composition(wave: number, players: number, random: () -> number): { string }
	local pool, total = {}, 0
	for _, kind in Config.Zombies do
		if kind.weight > 0 and wave >= kind.from then
			total += kind.weight
			table.insert(pool, kind)
		end
	end
	local list = {}
	for _ = 1, Rules.waveSize(wave, players) do
		local pick = random() * total
		for _, kind in pool do
			pick -= kind.weight
			if pick <= 0 then
				table.insert(list, kind.id)
				break
			end
		end
	end
	if Rules.isBossWave(wave) then
		for _ = 1, math.min(5, wave // 30 + 1) do
			table.insert(list, "boss")
		end
	end
	return list
end

-- Pushes a circle out of the cover boxes and keeps it inside the walls.
function Rules.collide(x: number, z: number, radius: number): (number, number)
	for _, box in Config.Obstacles do
		local hw, hd = box.w / 2 + radius, box.d / 2 + radius
		local dx, dz = x - box.x, z - box.z
		if math.abs(dx) < hw and math.abs(dz) < hd then
			if hw - math.abs(dx) < hd - math.abs(dz) then
				x = box.x + (if dx >= 0 then hw else -hw)
			else
				z = box.z + (if dz >= 0 then hd else -hd)
			end
		end
	end
	local limit = Config.ArenaHalf - radius
	return math.clamp(x, -limit, limit), math.clamp(z, -limit, limit)
end

-- One movement step towards a target that slides around boxes instead of getting stuck.
function Rules.step(x: number, z: number, tx: number, tz: number, distance: number, radius: number, side: number): (number, number)
	local dx, dz = tx - x, tz - z
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 0.001 then
		return x, z
	end
	dx, dz = dx / length, dz / length
	local nx, nz = Rules.collide(x + dx * distance, z + dz * distance, radius)
	local moved = math.sqrt((nx - x) ^ 2 + (nz - z) ^ 2)
	local progress = (nx - x) * dx + (nz - z) * dz
	if moved < distance * 0.6 or progress < distance * 0.4 then
		-- Blocked: walk along the obstacle, each zombie keeps to its own side.
		nx, nz = Rules.collide(x - dz * distance * side, z + dx * distance * side, radius)
	end
	return nx, nz
end

-- Whether a tall box stands between two points on the ground.
function Rules.blocked(x1: number, z1: number, x2: number, z2: number): boolean
	for _, box in Config.Obstacles do
		if box.h < 6 then
			continue
		end
		local t0: number, t1: number = 0, 1
		for _, axis in { { x1, x2 - x1, box.x, box.w }, { z1, z2 - z1, box.z, box.d } } do
			local from, delta = axis[1] :: number, axis[2] :: number
			local low, high = (axis[3] :: number) - (axis[4] :: number) / 2, (axis[3] :: number) + (axis[4] :: number) / 2
			if math.abs(delta) < 1e-6 then
				if from < low or from > high then
					t0, t1 = 1, 0
				end
			else
				local a, b = (low - from) / delta, (high - from) / delta
				t0, t1 = math.max(t0, math.min(a, b)), math.min(t1, math.max(a, b))
			end
		end
		if (t0 :: number) < (t1 :: number) then
			return true
		end
	end
	return false
end

-- Snapshot of all zombies, small enough for an unreliable remote: 9 bytes each.
Rules.RECORD = 9

function Rules.pack(list: { any }): buffer
	local data = buffer.create(#list * Rules.RECORD)
	for i, z in list do
		local at = (i - 1) * Rules.RECORD
		buffer.writeu16(data, at, z.id)
		buffer.writeu8(data, at + 2, Config.ZombieIndex[z.kind])
		buffer.writei16(data, at + 3, math.round(z.x * 100))
		buffer.writei16(data, at + 5, math.round(z.z * 100))
		buffer.writeu8(data, at + 7, math.round((z.heading % (2 * math.pi)) / (2 * math.pi) * 255))
		buffer.writeu8(data, at + 8, (if z.attacking then 1 else 0) + z.mutation * 2)
	end
	return data
end

function Rules.unpack(data: buffer)
	local list = {}
	for at = 0, buffer.len(data) - Rules.RECORD, Rules.RECORD do
		table.insert(list, {
			id = buffer.readu16(data, at),
			kind = Config.Zombies[buffer.readu8(data, at + 2)].id,
			x = buffer.readi16(data, at + 3) / 100,
			z = buffer.readi16(data, at + 5) / 100,
			heading = buffer.readu8(data, at + 7) / 255 * 2 * math.pi,
			attacking = buffer.readu8(data, at + 8) % 2 == 1,
			mutation = buffer.readu8(data, at + 8) // 2,
		})
	end
	return list
end

-- 0 means an ordinary zombie, otherwise the index in Config.Mutations.
function Rules.mutation(wave: number, random: () -> number): number
	local open = {}
	for index, mutation in Config.Mutations do
		if wave >= mutation.from then
			table.insert(open, index)
		end
	end
	if #open == 0 or random() > math.min(0.45, 0.08 + (wave - 12) * 0.008) then
		return 0
	end
	return (open[math.floor(random() * #open) + 1] or open[#open]) :: number
end

function Rules.price(kindOfThing: string, id: string): number?
	if kindOfThing == "weapon" then
		local weapon = Config.WeaponById[id]
		return weapon and weapon.price
	end
	for _, supply in Config.Supplies do
		if supply.id == id then
			return supply.price
		end
	end
	return nil
end

function Rules.magSize(weaponId: string, stacks: number, level: number?): number
	local step = Config.Upgrades[2].step
	return math.floor(Config.WeaponById[weaponId].mag * (1 + 0.3 * stacks) * (1 + step * (level or 0)))
end

function Rules.damage(weaponId: string, head: boolean, perks: { [string]: number }, level: number?, over: number?): number
	local step = Config.Upgrades[1].step
	local damage = Config.WeaponById[weaponId].damage * (1 + 0.2 * (perks.damage or 0)) * (1 + step * (level or 0)) * (1 + Config.Overdrive.step * (over or 0))
	if head then
		damage *= 2.2 + 0.4 * (perks.head or 0)
	end
	return damage
end

export type Stats = { damage: number, mag: number, reload: number, rate: number }

-- What a gun can do with its upgrade levels and the perks of its owner.
function Rules.stats(weaponId: string, levels: { [string]: number }?, perks: { [string]: number }): Stats
	local w = Config.WeaponById[weaponId]
	local own: { [string]: number } = levels or {}
	return {
		damage = Rules.damage(weaponId, false, perks, own.damage, own.over),
		mag = Rules.magSize(weaponId, perks.mag or 0, own.mag),
		reload = w.reload * (1 - Config.Upgrades[3].step * (own.reload or 0)) / (1 + 0.25 * (perks.reload or 0)),
		rate = w.rate * (1 + Config.Upgrades[4].step * (own.rate or 0)),
	}
end

-- Price of the next level, nil when the gun or stat is unknown or already maxed.
-- The price of the next overcharge, or nil while locked or at the top.
function Rules.overdrivePrice(weaponId: string, levels: { [string]: number }?): number?
	local w = Config.WeaponById[weaponId]
	local own: { [string]: number } = levels or {}
	if not w or (own.over or 0) >= Config.Overdrive.max then
		return nil
	end
	for _, upgrade in Config.Upgrades do
		if (own[upgrade.id] or 0) < Config.UpgradeLevels then
			return nil
		end
	end
	return math.max(Config.Overdrive.price, w.price) * ((own.over or 0) + 1)
end

function Rules.upgradePrice(weaponId: string, stat: string, level: number): number?
	local w = Config.WeaponById[weaponId]
	if not w or level >= Config.UpgradeLevels then
		return nil
	end
	for _, upgrade in Config.Upgrades do
		if upgrade.id == stat then
			local base = math.max(250, w.price * 0.25)
			return math.floor(base * (level + 1) / 10) * 10
		end
	end
	return nil
end

-- How many coins one dead zombie is worth before bonuses, and whether it was a jackpot.
function Rules.drop(kindId: string, random: () -> number): (number, boolean)
	local low, high = Config.DropSpread[1], Config.DropSpread[2]
	local value = Config.ZombieById[kindId].cash * (low + random() * (high - low))
	local jackpot = random() < Config.JackpotChance
	if jackpot then
		value *= Config.JackpotFactor
	end
	return math.max(1, math.round(value)), jackpot
end

function Rules.perkChoices(owned: { [string]: number }, random: () -> number): { string }
	local open = {}
	for _, perk in Config.Perks do
		if (owned[perk.id] or 0) < Config.MaxPerkStacks then
			table.insert(open, perk.id)
		end
	end
	local picked = {}
	while #picked < 3 and #open > 0 do
		table.insert(picked, table.remove(open, math.floor(random() * #open) + 1) :: string)
	end
	return picked
end

-- Dog tags are the permanent reward of a run.
function Rules.tags(waves: number, difficulty: number): number
	return math.floor((waves + (waves // 10) * 5) * ({ 1, 1.5, 2.5 })[difficulty])
end

return Rules
