--!strict
-- The horde lives on the server as plain numbers; every client draws its own bodies.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Zombies = {}

export type Zombie = {
	id: number,
	kind: string,
	x: number,
	z: number,
	heading: number,
	health: number,
	maxHealth: number,
	nextAttack: number,
	nextSpecial: number,
	side: number,
	attacking: boolean,
	boost: number,
	frozen: number,
	mutation: number,
}
export type Target = { x: number, z: number, player: Player }
export type Hooks = {
	hurt: (player: Player, amount: number) -> (),
	effect: (name: string, x: number, z: number, radius: number) -> (),
	explode: (zombie: Zombie) -> (),
}

local list: { Zombie } = {}
local byId: { [number]: Zombie } = {}
local nextId = 0
local random = Random.new()

function Zombies.clear()
	list, byId = {}, {}
end

function Zombies.list(): { Zombie }
	return list
end

function Zombies.count(): number
	return #list
end

function Zombies.get(id: number): Zombie?
	return byId[id]
end

function Zombies.spawn(kindId: string, health: number, targets: { Target }, now: number, mutation: number): Zombie
	local x, z = 0, 0
	for _ = 1, 8 do
		local angle = random:NextNumber(0, 2 * math.pi)
		local radius = Config.ArenaHalf - 8
		x, z = Rules.collide(math.cos(angle) * radius, math.sin(angle) * radius, 3)
		local clear = true
		for _, target in targets do
			clear = clear and (target.x - x) ^ 2 + (target.z - z) ^ 2 > 45 ^ 2
		end
		if clear then
			break
		end
	end
	nextId = nextId % 60000 + 1
	local trait = Config.Mutations[mutation]
	if trait then
		health = math.floor(health * trait.health)
	end
	local zombie: Zombie = {
		id = nextId,
		kind = kindId,
		x = x,
		z = z,
		heading = 0,
		health = health,
		maxHealth = health,
		nextAttack = now + 1,
		nextSpecial = now + 6,
		side = if nextId % 2 == 0 then 1 else -1,
		attacking = false,
		boost = 0,
		frozen = 0,
		mutation = mutation,
	}
	table.insert(list, zombie)
	byId[zombie.id] = zombie
	return zombie
end

function Zombies.remove(zombie: Zombie)
	byId[zombie.id] = nil
	local index = table.find(list, zombie)
	if index then
		table.remove(list, index)
	end
end

local function nearest(zombie: Zombie, targets: { Target }): (Target?, number)
	local best, distance = nil, math.huge
	for _, target in targets do
		local d = math.sqrt((target.x - zombie.x) ^ 2 + (target.z - zombie.z) ^ 2)
		if d < distance then
			best, distance = target, d
		end
	end
	return best, distance
end

function Zombies.update(dt: number, now: number, targets: { Target }, damage: number, speed: number, hooks: Hooks)
	for _, zombie in table.clone(list) do
		if not byId[zombie.id] then
			continue
		end
		local kind = Config.ZombieById[zombie.kind]
		local target, distance = nearest(zombie, targets)
		zombie.attacking = false
		local trait = Config.Mutations[zombie.mutation]
		if trait and trait.regen > 0 then
			zombie.health = math.min(zombie.maxHealth, zombie.health + zombie.maxHealth * trait.regen * dt)
		end
		if not target or zombie.frozen > now then
			continue
		end
		zombie.heading = math.atan2(-(target.x - zombie.x), -(target.z - zombie.z))
		local ranged = zombie.kind == "spitter"
		local inReach = distance <= kind.reach and (not ranged or not Rules.blocked(zombie.x, zombie.z, target.x, target.z))
		if inReach then
			zombie.attacking = true
			if now >= zombie.nextAttack then
				zombie.nextAttack = now + kind.attack
				if zombie.kind == "exploder" then
					hooks.explode(zombie)
				else
					hooks.hurt(target.player, kind.damage * damage * (if trait then trait.damage else 1))
					if ranged then
						hooks.effect("spit", target.x, target.z, 3)
					end
				end
			end
		else
			local boost = if zombie.boost > now then 1.4 else 1
			local step = math.min(kind.speed * speed * boost * (if trait then trait.speed else 1) * dt, distance)
			zombie.x, zombie.z = Rules.step(zombie.x, zombie.z, target.x, target.z, step, kind.scale * 0.9, zombie.side)
			zombie.nextAttack = math.max(zombie.nextAttack, now + 0.35)
		end
		if now >= zombie.nextSpecial then
			if zombie.kind == "screamer" then
				zombie.nextSpecial = now + 8
				hooks.effect("scream", zombie.x, zombie.z, 30)
				for _, other in list do
					if (other.x - zombie.x) ^ 2 + (other.z - zombie.z) ^ 2 < 30 ^ 2 then
						other.boost = now + 6
					end
				end
			elseif zombie.kind == "boss" and distance < 60 then
				-- A slam is announced first, so it can be dodged.
				zombie.nextSpecial = now + 7
				local x, z = target.x, target.z
				hooks.effect("warn", x, z, 13)
				task.delay(1.6, function()
					if byId[zombie.id] then
						hooks.effect("slam", x, z, 13)
					end
				end)
			end
		end
	end
	-- Keep bodies from stacking into one.
	for i = 1, #list do
		local a = list[i]
		for j = i + 1, #list do
			local b = list[j]
			local dx, dz = b.x - a.x, b.z - a.z
			local space = (Config.ZombieById[a.kind].scale + Config.ZombieById[b.kind].scale) * 0.9
			local d2 = dx * dx + dz * dz
			if d2 < space * space and d2 > 0.0001 then
				local d = math.sqrt(d2)
				local push = (space - d) / d * 0.25
				a.x, a.z = a.x - dx * push, a.z - dz * push
				b.x, b.z = b.x + dx * push, b.z + dz * push
			end
		end
	end
	for _, zombie in list do
		zombie.x, zombie.z = Rules.collide(zombie.x, zombie.z, Config.ZombieById[zombie.kind].scale * 0.9)
	end
end

return Zombies
