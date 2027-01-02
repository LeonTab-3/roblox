--!strict
-- One run: waves, money, perks, going down and getting back up. The server decides every hit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Map = require(script.Parent.Map)
local Net = require(script.Parent.Net)
local Store = require(script.Parent.Store)
local Zombies = require(script.Parent.Zombies)

local Match = {}

export type Survivor = {
	player: Player,
	cash: number,
	health: number,
	armor: number,
	kills: number,
	weapons: { [string]: { mag: number, reserve: number } },
	current: string,
	perks: { [string]: number },
	offer: { string }?,
	nextShot: number,
	-- when each other gun may fire again; switching does not reset it
	cooldowns: { [string]: number },
	-- waves this run has already been rewarded for (or that were beaten before joining)
	paid: number,
	reloading: number,
	reloadToken: number,
	gearReady: { [string]: number },
	voted: boolean,
	upgrades: { [string]: { [string]: number } },
	downed: number, -- seconds left to be revived, 0 when standing
	revive: number,
	dead: boolean,
	mines: number,
}

local survivors: { [Player]: Survivor } = {}
local difficulty = 1
local wave = 0
local phase = "waiting"
local clock = 0
local queue: { string } = {}
local waveStart = 0
-- waves called on top of the running one and not yet beaten
local stacked = 0
-- set while nobody stands: the moment the run is lost unless someone buys their way back
local lastStand: number? = nil
local nuking = false
local turrets: { { x: number, z: number, owner: Player, untilTime: number, next: number } } = {}
local mines: { { x: number, z: number, owner: Player, id: number } } = {}
local mineId = 0
local coins: { { id: number, x: number, z: number, value: number, owner: Player, born: number } } = {}
local coinId = 0
local drops: { { id: number, x: number, z: number, kind: string, untilTime: number } } = {}
local dropId = 0
local boosts: { [string]: number } = {} -- power-up id -> time it runs out
local spawnTimer, snapshotTimer, stateTimer = 0, 0, 0
local connection: RBXScriptConnection?
local random = Random.new()
local now = 0

local function roll(): number
	return random:NextNumber()
end

local function humanoid(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function position(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

local function upgrade(s: Survivor, id: string): number
	return Store.get(s.player).upgrades[id] or 0
end

local function maxHealth(s: Survivor): number
	return Config.PlayerHealth + 30 * (s.perks.health or 0) + 10 * upgrade(s, "health")
end

local function standing(s: Survivor): boolean
	return not s.dead and s.downed <= 0
end

local function toast(player: Player, text: string)
	Net.send(player, "toast", { text = text })
end

local function stats(s: Survivor, id: string): Rules.Stats
	return Rules.stats(id, s.upgrades[id], s.perks)
end

local function push(s: Survivor)
	Net.send(s.player, "state", {
		cash = math.floor(s.cash),
		health = math.ceil(math.max(0, s.health)),
		maxHealth = maxHealth(s),
		armor = math.ceil(s.armor),
		kills = s.kills,
		weapons = s.weapons,
		current = s.current,
		upgrades = s.upgrades,
		perks = s.perks,
		downed = math.ceil(s.downed),
		dead = s.dead,
	})
end

local function votes(): (number, number)
	local yes, all = 0, 0
	for _, s in survivors do
		-- while zombies are loose, only those on their feet have a say
		if phase == "wave" and not standing(s) then
			continue
		end
		all += 1
		if s.voted then
			yes += 1
		end
	end
	return yes, all
end

local function waveInfo()
	local yes, all = votes()
	return {
		votes = yes,
		voters = all,
		wave = wave,
		phase = phase,
		seconds = math.ceil(clock),
		event = if wave > 0 then Rules.event(wave) else nil,
		left = #queue + Zombies.count(),
		difficulty = difficulty,
	}
end

local function announce()
	Net.all("wave", waveInfo())
end

local function movement(s: Survivor)
	local h = humanoid(s.player)
	if h then
		h.WalkSpeed = if standing(s) then 17 * (1 + 0.12 * (s.perks.speed or 0)) else 0
		h.UseJumpPower = true
		h.JumpPower, h.JumpHeight = 0, 0 -- nobody jumps in this game
		h.MaxHealth = maxHealth(s)
		h.Health = math.clamp(s.health, 1, maxHealth(s))
		s.player:SetAttribute("Downed", not standing(s))
	end
end

local function give(s: Survivor, id: string)
	local w = Config.WeaponById[id]
	s.weapons[id] = { mag = stats(s, id).mag, reserve = w.reserve }
	s.current = id
	s.reloading = 0
	s.reloadToken += 1
end

local function newSurvivor(player: Player): Survivor
	local s: Survivor = {
		player = player,
		cash = Config.StartCash + math.max(0, wave - 1) * 150,
		health = Config.PlayerHealth,
		armor = 0,
		kills = 0,
		weapons = {},
		current = Config.StartWeapon,
		perks = {},
		offer = nil,
		nextShot = 0,
		cooldowns = {},
		paid = 0,
		reloading = 0,
		reloadToken = 0,
		gearReady = {},
		voted = false,
		upgrades = {},
		downed = 0,
		revive = 0,
		dead = false,
		mines = 0,
	}
	give(s, Config.StartWeapon)
	s.cash += 150 * upgrade(s, "cash")
	s.health = maxHealth(s)
	if upgrade(s, "smg") > 0 then
		give(s, "smg")
	end
	return s
end

local function revive(s: Survivor, share: number)
	s.dead, s.downed, s.revive = false, 0, 0
	s.health = maxHealth(s) * share
	movement(s)
	push(s)
end

-- Waves fully beaten so far.
local function beaten(): number
	return if phase == "wave" then math.max(0, wave - 1 - stacked) else wave
end

local function payOut(player: Player, s: Survivor, waves: number, victory: boolean): number
	local fresh = math.max(0, waves - s.paid)
	local tags = Rules.tags(math.max(waves, s.paid), difficulty) - Rules.tags(s.paid, difficulty)
	s.paid = math.max(s.paid, waves)
	task.spawn(Store.finishRun, player, waves, tags, s.kills, victory, fresh)
	s.kills = 0
	return tags
end

local function finish(victory: boolean)
	local waves = if victory then wave else math.max(0, wave - 1 - stacked)
	for player, s in survivors do
		local kills = s.kills
		local tags = payOut(player, s, waves, victory)
		Net.send(player, "over", { waves = waves, tags = tags, kills = kills, victory = victory })
	end
end

local function hurt(player: Player, amount: number)
	local s = survivors[player]
	if not s or not standing(s) or phase ~= "wave" then
		return
	end
	local absorbed = math.min(s.armor, amount * 0.7)
	s.armor -= absorbed
	s.health -= amount - absorbed
	Net.send(player, "hurt", { amount = amount })
	if s.health <= 0 then
		s.health = 0
		s.downed = Config.DownSeconds
		s.revive = 0
		toast(player, "Du liegst am Boden! Ein Teammitglied muss zu dir kommen.")
	end
	movement(s)
	push(s)
end

-- Hands a coin to a survivor. Their own looting perk counts, whoever made the kill.
local function pay(s: Survivor, value: number)
	local gained = math.floor(value * (1 + 0.25 * (s.perks.cash or 0)))
	s.cash += gained
	Net.send(s.player, "gain", { amount = gained })
	push(s)
end

local function takeCoin(index: number, s: Survivor?)
	local coin = table.remove(coins, index) :: any
	local taker = s or survivors[coin.owner]
	if not taker then
		local _, any = next(survivors)
		taker = any
	end
	Net.all("coinGone", { id = coin.id, by = if taker then taker.player.UserId else 0 })
	if taker then
		pay(taker, coin.value)
	end
end

local function dropCoin(zombie: Zombies.Zombie, owner: Player, head: boolean)
	local value, jackpot = Rules.drop(zombie.kind, roll)
	local bonus = Config.Difficulties[difficulty].cash * (if head then 1.25 else 1)
	if (boosts.money or 0) > now then
		bonus *= 2
	end
	coinId += 1
	local coin = { id = coinId, x = zombie.x, z = zombie.z, value = math.round(value * bonus), owner = owner, born = now }
	table.insert(coins, coin)
	Net.all("coin", { id = coin.id, x = coin.x, z = coin.z, value = coin.value, jackpot = jackpot })
	if #coins > Config.MaxCoins then
		takeCoin(1, nil) -- the oldest one flies to whoever earned it
	end
end

local function coinCheck()
	for index = #coins, 1, -1 do
		local coin = coins[index]
		local collector: Survivor? = nil
		for player, s in survivors do
			local at = standing(s) and position(player)
			if at and (at.X - coin.x) ^ 2 + (at.Z - coin.z) ^ 2 < Config.CoinRange ^ 2 then
				collector = s
				break
			end
		end
		if not collector and now - coin.born >= Config.CoinDelay then
			-- to whoever shot it; if they are gone or down, to anyone still standing
			local own = survivors[coin.owner]
			if own and standing(own) then
				collector = own
			else
				for _, s in survivors do
					if standing(s) then
						collector = s
						break
					end
				end
			end
		end
		if collector then
			takeCoin(index, collector)
		end
	end
end

local function reward(s: Survivor)
	s.kills += 1
	s.health = math.min(maxHealth(s), s.health + 3 * (s.perks.vampire or 0))
end

local explode: (x: number, z: number, radius: number, amount: number, owner: Player?, hurtsPlayers: number) -> ()

local function damageZombie(zombie: Zombies.Zombie, amount: number, owner: Player?, head: boolean)
	if not Zombies.get(zombie.id) then
		return
	end
	local trait = Config.Mutations[zombie.mutation]
	local s = owner and survivors[owner]
	if s then
		amount *= 1 + 0.04 * upgrade(s, "damage")
		if (boosts.double or 0) > now then
			amount *= 2
		end
		if (boosts.instakill or 0) > now and zombie.kind ~= "boss" then
			amount = math.huge
		end
	end
	if trait and amount < math.huge then
		amount *= trait.taken
	end
	zombie.health -= amount
	if zombie.kind == "boss" then
		Net.all("boss", { health = math.max(0, zombie.health) / zombie.maxHealth })
	end
	if zombie.health > 0 then
		return
	end
	Zombies.remove(zombie)
	Net.all("dead", { id = zombie.id, x = zombie.x, z = zombie.z, head = head })
	if s and owner then
		reward(s)
		dropCoin(zombie, owner, head)
		push(s)
	end
	if owner and (zombie.kind == "boss" or roll() < Config.PowerUpChance) then
		dropId += 1
		local kind = Config.PowerUps[math.floor(roll() * #Config.PowerUps) + 1] or Config.PowerUps[1]
		table.insert(drops, { id = dropId, x = zombie.x, z = zombie.z, kind = kind.id, untilTime = now + 25 })
		Net.all("drop", { id = dropId, x = zombie.x, z = zombie.z, kind = kind.id })
	end
	if zombie.kind == "exploder" then
		explode(zombie.x, zombie.z, 11, 160, owner, if nuking then 0 else Config.ZombieById.exploder.damage)
	end
end

function explode(x: number, z: number, radius: number, amount: number, owner: Player?, hurtsPlayers: number)
	Net.all("fx", { name = "explosion", x = x, z = z, radius = radius })
	for _, zombie in table.clone(Zombies.list()) do
		if (zombie.x - x) ^ 2 + (zombie.z - z) ^ 2 <= radius ^ 2 then
			damageZombie(zombie, amount, owner, false)
		end
	end
	if hurtsPlayers > 0 then
		for player in survivors do
			local at = position(player)
			if at and (at.X - x) ^ 2 + (at.Z - z) ^ 2 <= radius ^ 2 then
				hurt(player, hurtsPlayers * Config.Difficulties[difficulty].damage)
			end
		end
	end
end

local hooks: Zombies.Hooks = {
	hurt = hurt,
	effect = function(name, x, z, radius)
		Net.all("fx", { name = name, x = x, z = z, radius = radius })
		if name == "slam" then
			for player in survivors do
				local at = position(player)
				if at and (at.X - x) ^ 2 + (at.Z - z) ^ 2 <= radius ^ 2 then
					hurt(player, Config.ZombieById.boss.damage * Config.Difficulties[difficulty].damage)
				end
			end
		end
	end,
	explode = function(zombie)
		damageZombie(zombie, math.huge, nil, false)
	end,
}

local function offerPerks(s: Survivor)
	local offer = Rules.perkChoices(s.perks, roll)
	if #offer > 0 then
		s.offer = offer
		Net.send(s.player, "perks", offer)
	end
end

local function startWave()
	for _, s in survivors do
		s.voted = false
	end
	waveStart = now
	stacked = 0
	wave += 1
	phase = "wave"
	queue = Rules.composition(wave, math.max(1, #Players:GetPlayers()), roll)
	spawnTimer = 1.5
	Net.all("shop", false)
	announce()
end

-- Whether SKIP may call the next wave right now.
local function canSkip(): boolean
	if phase == "intermission" then
		return true
	end
	for _, s in survivors do
		if s.dead then
			return false -- they only come back in a break
		end
	end
	return phase == "wave" and wave ~= Config.Goal and now - waveStart >= Config.SkipCooldown and #queue + Zombies.count() < Config.SkipBacklog
end

-- Everyone wants more: the next wave starts at once, during a break or on top of the last.
local function skip()
	if phase == "intermission" then
		startWave()
		return
	end
	-- the break that would have come is skipped, its bonus is not
	if wave % Config.PerkEvery == 0 then
		for _, s in survivors do
			if not s.offer then
				offerPerks(s)
			end
		end
	end
	wave += 1
	stacked += 1
	waveStart = now
	for _, kind in Rules.composition(wave, math.max(1, #Players:GetPlayers()), roll) do
		table.insert(queue, kind)
	end
	for _, s in survivors do
		s.voted = false
	end
	announce()
end

local function startIntermission(seconds: number)
	phase = "intermission"
	clock = seconds
	for _, s in survivors do
		s.voted = false
		if not standing(s) then
			revive(s, 0.6)
		end
		if wave > 0 and wave % Config.PerkEvery == 0 then
			offerPerks(s)
		end
		-- every wave just beaten pays, also those that were skipped into each other
		for won = math.max(1, wave - stacked), wave do
			s.cash += 60 + won * 6
		end
		push(s)
	end
	if wave > 0 and wave // Config.SupplyEvery > (wave - stacked - 1) // Config.SupplyEvery then
		Net.all("fx", { name = "supply", x = 0, z = 22, radius = 6 })
		for _, s in survivors do
			for id, ammo in s.weapons do
				ammo.reserve = Config.WeaponById[id].reserve
			end
			s.armor = math.max(s.armor, 50)
			toast(s.player, "Versorgungshubschrauber: Munition und Weste aufgefüllt!")
			push(s)
		end
	end
	stacked = 0
	Net.all("shop", true)
	announce()
end

local function reload(s: Survivor)
	local ammo = s.weapons[s.current]
	local own = stats(s, s.current)
	if not standing(s) or now < s.reloading or ammo.mag >= own.mag or ammo.reserve == 0 then
		return
	end
	local seconds = own.reload
	s.reloading = now + seconds
	s.reloadToken += 1
	local token, id = s.reloadToken, s.current
	Net.send(s.player, "reload", { seconds = seconds })
	task.delay(seconds, function()
		-- Switching guns cancels the reload.
		if survivors[s.player] ~= s or s.reloadToken ~= token or s.current ~= id then
			return
		end
		local take = stats(s, id).mag - ammo.mag
		if ammo.reserve >= 0 then
			take = math.min(take, ammo.reserve)
			ammo.reserve -= take
		end
		ammo.mag += math.max(0, take)
		s.reloading = 0
		push(s)
	end)
end

-- An empty magazine reloads by itself.
local function reloadIfEmpty(s: Survivor)
	if s.weapons[s.current].mag <= 0 then
		reload(s)
	end
end

local function fire(s: Survivor, data: any)
	if not standing(s) or type(data) ~= "table" or data.weapon ~= s.current or type(data.hits) ~= "table" then
		return
	end
	local w = Config.WeaponById[s.current]
	local ammo = s.weapons[s.current]
	-- A little slack for network jitter, but never faster than the gun in the long run.
	if now < s.reloading or ammo.mag <= 0 or now < s.nextShot - 0.15 then
		return
	end
	s.nextShot = math.max(s.nextShot, now) + 1 / stats(s, s.current).rate
	ammo.mag -= 1
	local from = position(s.player)
	local direction = data.direction
	-- written so that NaN and absurd vectors fail too
	if not from or typeof(direction) ~= "Vector3" or not (direction.Magnitude >= 0.5 and direction.Magnitude < 2) then
		return
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local limit = if w.pellets > 1 then w.pellets else w.pierce
	local used = 0
	local struck: { [number]: boolean } = {}
	for index = 1, math.min(#data.hits, limit) do
		local hit = data.hits[index]
		if type(hit) ~= "table" or type(hit.id) ~= "number" then
			continue
		end
		local zombie = Zombies.get(hit.id)
		if not zombie or (w.pellets == 1 and struck[hit.id]) then
			continue
		end
		struck[hit.id] = true
		local offset = Vector3.new(zombie.x - from.X, 0, zombie.z - from.Z)
		local distance = offset.Magnitude
		if distance > w.range + 8 or Rules.blocked(from.X, from.Z, zombie.x, zombie.z) then
			continue
		end
		local slack = 0.9 - Config.ZombieById[zombie.kind].scale * 2 / math.max(distance, 1)
		if distance > 8 and (flat.Magnitude <= 0.2 or flat.Unit:Dot(offset.Unit) < slack) then
			continue
		end
		used += 1
		local head = hit.head == true
		local own: { [string]: number } = s.upgrades[w.id] or {}
		local level = own.damage
		damageZombie(zombie, Rules.damage(w.id, head, s.perks, level, own.over), s.player, head)
	end
	if used > 0 then
		Net.send(s.player, "hit", { count = used })
	end
	push(s)
	reloadIfEmpty(s)
end

local function buy(s: Survivor, id: any)
	if type(id) ~= "string" or phase ~= "intermission" or s.dead then
		return
	end
	local isWeapon = Config.WeaponById[id] ~= nil
	local price = Rules.price(if isWeapon then "weapon" else "supply", id)
	if not price or (isWeapon and s.weapons[id]) then
		return
	end
	if s.cash < price then
		toast(s.player, "Nicht genug Geld.")
		return
	end
	s.cash -= price
	local at = position(s.player) or Vector3.zero
	if isWeapon then
		give(s, id)
	elseif id == "ammo" then
		for weaponId, ammo in s.weapons do
			ammo.mag, ammo.reserve = stats(s, weaponId).mag, Config.WeaponById[weaponId].reserve
		end
	elseif id == "medkit" then
		s.health = maxHealth(s)
		movement(s)
	elseif id == "armor" then
		s.armor = 100
	elseif id == "turret" then
		table.insert(turrets, { x = at.X, z = at.Z, owner = s.player, untilTime = math.huge, next = 0 })
		Net.all("turret", { x = at.X, z = at.Z })
	elseif id == "mine" then
		mineId += 1
		table.insert(mines, { x = at.X, z = at.Z, owner = s.player, id = mineId })
		Net.all("mine", { id = mineId, x = at.X, z = at.Z })
	end
	push(s)
end

-- One upgrade level for a gun you own, only during a break.
local function improve(s: Survivor, data: any)
	if type(data) ~= "table" or phase ~= "intermission" or s.dead then
		return
	end
	local id, stat = data.weapon, data.stat
	if type(id) ~= "string" or type(stat) ~= "string" or not s.weapons[id] then
		return
	end
	local levels = s.upgrades[id] or {}
	local level = levels[stat] or 0
	local price = if stat == "over" then Rules.overdrivePrice(id, levels) else Rules.upgradePrice(id, stat, level)
	if not price then
		return
	end
	if s.cash < price then
		toast(s.player, "Nicht genug Geld.")
		return
	end
	s.cash -= price
	levels[stat] = level + 1
	s.upgrades[id] = levels
	if stat == "mag" then
		s.weapons[id].mag = stats(s, id).mag
	end
	push(s)
end

-- The densest group of zombies near a point, as the target of an air strike.
local function cluster(at: Vector3, radius: number): Zombies.Zombie?
	local best, most = nil, 0
	for _, zombie in Zombies.list() do
		if (zombie.x - at.X) ^ 2 + (zombie.z - at.Z) ^ 2 < 90 ^ 2 then
			local near = 0
			for _, other in Zombies.list() do
				if (other.x - zombie.x) ^ 2 + (other.z - zombie.z) ^ 2 < radius ^ 2 then
					near += 1
				end
			end
			if near > most then
				best, most = zombie, near
			end
		end
	end
	return best
end

local function useGear(s: Survivor, id: any)
	if phase ~= "wave" or not standing(s) then
		return
	end
	local at = position(s.player)
	for _, gear in Config.Gear do
		if gear.id ~= id or not at then
			continue
		end
		if now < (s.gearReady[gear.id] or 0) then
			return
		end
		if s.cash < gear.price then
			toast(s.player, "Nicht genug Geld.")
			return
		end
		local target = if gear.id == "strike" then cluster(at, gear.radius) else nil
		if gear.id == "strike" and not target then
			return
		end
		s.cash -= gear.price
		s.gearReady[gear.id] = now + gear.cooldown
		Net.send(s.player, "gearUsed", { id = gear.id, seconds = gear.cooldown })
		if gear.id == "frost" then
			Net.all("fx", { name = "frost", x = at.X, z = at.Z, radius = gear.radius })
			for _, zombie in Zombies.list() do
				if (zombie.x - at.X) ^ 2 + (zombie.z - at.Z) ^ 2 < gear.radius ^ 2 then
					zombie.frozen = now + (if zombie.kind == "boss" then 1.5 else Config.FreezeSeconds)
				end
			end
		elseif gear.id == "heal" then
			Net.all("fx", { name = "heal", x = at.X, z = at.Z, radius = gear.radius })
			for player, other in survivors do
				local there = position(player)
				if there and not other.dead and (there - at).Magnitude < gear.radius then
					revive(other, 1)
				end
			end
		elseif target then
			explode(target.x, target.z, gear.radius, Config.StrikeDamage + wave * 20, s.player, 0)
		end
		push(s)
	end
end

function Match.action(player: Player, name: string, data: any)
	local s = survivors[player]
	if name == "lobby" then
		if not RunService:IsStudio() then
			pcall(function()
				TeleportService:TeleportAsync(game.PlaceId, { player })
			end)
		end
		return
	end
	if not s then
		return
	end
	if name == "fire" then
		fire(s, data)
	elseif name == "reload" then
		reload(s)
	elseif name == "equip" and type(data) == "string" and s.weapons[data] and data ~= s.current then
		s.cooldowns[s.current] = s.nextShot
		s.current, s.reloading = data, 0
		s.reloadToken += 1
		s.nextShot = math.max(now + 0.25, s.cooldowns[data] or 0)
		push(s)
		reloadIfEmpty(s)
	elseif name == "upgrade" then
		improve(s, data)
	elseif name == "buy" then
		buy(s, data)
	elseif name == "perk" and s.offer and table.find(s.offer, data) then
		s.perks[data] = (s.perks[data] or 0) + 1
		s.offer = nil
		if data == "health" then
			s.health += 30
		end
		movement(s)
		push(s)
	elseif name == "ready" and canSkip() and (phase == "intermission" or standing(s)) then
		s.voted = true
		local yes, all = votes()
		if yes >= all then
			skip()
		else
			announce()
		end
	elseif name == "gear" then
		useGear(s, data)
	elseif name == "giveup" and not s.dead and s.downed > 0 then
		s.downed, s.dead = 0, true
		push(s)
	end
end

local function turretFire()
	for index = #turrets, 1, -1 do
		local turret = turrets[index]
		if phase ~= "wave" then
			continue
		end
		if turret.untilTime == math.huge then
			turret.untilTime = now + 60
		end
		if now > turret.untilTime then
			table.remove(turrets, index)
			Net.all("turretGone", { x = turret.x, z = turret.z })
		elseif now >= turret.next then
			turret.next = now + 0.22
			local best, distance = nil, 55 ^ 2
			for _, zombie in Zombies.list() do
				local d = (zombie.x - turret.x) ^ 2 + (zombie.z - turret.z) ^ 2
				if d < distance and not Rules.blocked(turret.x, turret.z, zombie.x, zombie.z) then
					best, distance = zombie, d
				end
			end
			if best then
				Net.all("tracer", { x = turret.x, z = turret.z, tx = best.x, tz = best.z })
				damageZombie(best, 24, turret.owner, false)
			end
		end
	end
end

local function mineCheck()
	for index = #mines, 1, -1 do
		local mine = mines[index]
		for _, zombie in Zombies.list() do
			if (zombie.x - mine.x) ^ 2 + (zombie.z - mine.z) ^ 2 < 4.5 ^ 2 then
				table.remove(mines, index)
				Net.all("mineGone", { id = mine.id })
				explode(mine.x, mine.z, 13, 420, mine.owner, 0)
				break
			end
		end
	end
end

local function collect(kind: string, collector: Player)
	for _, power in Config.PowerUps do
		if power.id ~= kind then
			continue
		end
		Net.all("power", { id = kind, seconds = power.seconds })
		if power.seconds > 0 then
			boosts[kind] = now + power.seconds
		elseif kind == "ammo" then
			for _, s in survivors do
				for weaponId, ammo in s.weapons do
					ammo.mag, ammo.reserve = stats(s, weaponId).mag, Config.WeaponById[weaponId].reserve
				end
				push(s)
			end
		else
			nuking = true
			for _, zombie in table.clone(Zombies.list()) do
				if zombie.kind ~= "boss" then
					damageZombie(zombie, math.huge, collector, false)
				end
			end
			nuking = false
			Net.all("fx", { name = "nuke", x = 0, z = 0, radius = 60 })
		end
	end
end

local function dropCheck()
	for index = #drops, 1, -1 do
		local drop = drops[index]
		local taker: Player? = nil
		for player, s in survivors do
			local at = standing(s) and position(player)
			if at and (at.X - drop.x) ^ 2 + (at.Z - drop.z) ^ 2 < 5 ^ 2 then
				taker = player
			end
		end
		if taker or now > drop.untilTime then
			table.remove(drops, index)
			Net.all("dropGone", { id = drop.id })
			if taker then
				collect(drop.kind, taker)
			end
		end
	end
end

local function downedPlayers(dt: number)
	for player, s in survivors do
		if s.dead or s.downed <= 0 then
			continue
		end
		local at = position(player)
		local helper = false
		local quick = 0
		for other, o in survivors do
			local there = other ~= player and standing(o) and position(other)
			if at ~= nil and there and (there - at).Magnitude <= Config.ReviveRange then
				helper = true
				quick = math.max(quick, upgrade(o, "revive"))
			end
		end
		if helper then
			s.revive += dt * (1 + 0.2 * quick)
			if s.revive >= Config.ReviveSeconds then
				revive(s, 0.4)
				toast(player, "Wiederbelebt!")
			end
		else
			s.revive = 0
			local before = math.ceil(s.downed)
			s.downed -= dt
			if s.downed <= 0 then
				s.downed, s.dead = 0, true
				push(s)
			elseif math.ceil(s.downed) ~= before then
				push(s)
			end
		end
	end
end

local function anyoneStanding(): boolean
	for _, s in survivors do
		if standing(s) then
			return true
		end
	end
	return false
end

local function reset()
	Zombies.clear()
	queue, turrets, mines, drops, boosts, coins = {}, {}, {}, {}, {}, {}
	wave = 0
	stacked = 0
	lastStand = nil
	Net.all("reset", true)
	for player in survivors do
		survivors[player] = newSurvivor(player)
		movement(survivors[player])
	end
	startIntermission(Config.FirstIntermission)
end

function Match.step(dt: number)
	now += dt
	if phase == "waiting" then
		return
	end
	if phase == "over" then
		clock -= dt
		if clock <= 0 then
			reset()
		end
		return
	end
	if phase == "intermission" then
		if not next(survivors) then
			return
		end
		coinCheck()
		local before = math.ceil(clock)
		clock -= dt
		if clock <= 0 then
			startWave()
		elseif math.ceil(clock) ~= before then
			announce()
		end
		return
	end

	downedPlayers(dt)
	coinCheck()
	if not next(survivors) or anyoneStanding() then
		lastStand = nil
	else
		lastStand = lastStand or now + Config.LastStand
		if now < (lastStand :: number) then
			return
		end
		lastStand = nil
		phase, clock = "over", 20
		finish(false)
		Zombies.clear()
		announce()
		return
	end
	spawnTimer -= dt
	if spawnTimer <= 0 and #queue > 0 and Zombies.count() < Config.MaxAlive then
		spawnTimer = math.max(0.15, 1.1 - wave * 0.03)
		local targets = {}
		for player in survivors do
			local at = position(player)
			if at then
				table.insert(targets, { x = at.X, z = at.Z, player = player })
			end
		end
		local kindId = table.remove(queue, 1) :: string
		Zombies.spawn(kindId, Rules.zombieHealth(kindId, wave, math.max(1, #targets), difficulty), targets, now, if kindId == "boss" then 0 else Rules.mutation(wave, roll))
		if kindId == "boss" then
			Net.all("boss", { health = 1 })
		end
	end
	local targets = {}
	for player, s in survivors do
		local at = standing(s) and position(player)
		if at then
			table.insert(targets, { x = at.X, z = at.Z, player = player })
		end
	end
	local moon = if Rules.event(wave) == "bloodmoon" then 1.25 else 1
	Zombies.update(dt, now, targets, Config.Difficulties[difficulty].damage, moon * math.min(1.3, 1 + wave * 0.006), hooks)
	turretFire()
	mineCheck()
	dropCheck()

	snapshotTimer -= dt
	if snapshotTimer <= 0 then
		snapshotTimer = Config.SnapshotSeconds
		Net.Snapshot:FireAllClients(Rules.pack(Zombies.list()))
	end
	stateTimer -= dt
	if stateTimer <= 0 then
		stateTimer = 0.5
		announce()
	end
	if #queue == 0 and Zombies.count() == 0 then
		Net.Snapshot:FireAllClients(Rules.pack({}))
		if wave == Config.Goal then
			finish(true)
			Net.all("toast", { text = "GESCHAFFT! " .. Config.Goal .. " Wellen überlebt. Ab jetzt endlos." })
		end
		for index = #coins, 1, -1 do
			takeCoin(index, nil)
		end
		startIntermission(Config.Intermission)
	end
end

local function spawnCharacter(player: Player)
	player:LoadCharacterAsync()
	local s = survivors[player]
	if s then
		movement(s)
		push(s)
	end
end

function Match.join(player: Player, chosen: number?)
	if chosen and Config.Difficulties[chosen] and wave == 0 then
		difficulty = chosen
	end
	if survivors[player] then
		return
	end
	local s = newSurvivor(player)
	survivors[player] = s
	s.paid = beaten() -- waves from before joining are not theirs
	-- Late joiners wait for the next break so they cannot be used as fresh lives.
	if phase == "wave" then
		s.dead = true
		s.health = 0
	end
	player.CharacterRemoving:Connect(function()
		s.nextShot = now + 1
	end)
	spawnCharacter(player)
	Net.send(player, "match", { difficulty = difficulty })
	Net.send(player, "wave", waveInfo())
	Net.send(player, "shop", phase == "intermission")
	push(s)
end

-- A client that finished loading asks for everything it may have missed.
function Match.hello(player: Player)
	local s = survivors[player]
	if s then
		Net.send(player, "match", { difficulty = difficulty })
		Net.send(player, "wave", waveInfo())
		Net.send(player, "shop", phase == "intermission")
		push(s)
	end
end

function Match.paidRevive(player: Player): boolean
	local s = survivors[player]
	if not s or standing(s) or phase == "over" then
		return false
	end
	local wasDead = s.dead
	if wasDead then
		spawnCharacter(player)
	end
	revive(s, 1)
	return true
end

function Match.respawn(player: Player)
	if survivors[player] then
		spawnCharacter(player)
	end
end

function Match.leave(player: Player)
	local s = survivors[player]
	if s and wave > 0 and phase ~= "over" then
		payOut(player, s, beaten(), false)
	end
	survivors[player] = nil
end

function Match.start()
	Map.arena()
	phase, wave, clock = "intermission", 0, Config.FirstIntermission
	if not connection then
		connection = RunService.Heartbeat:Connect(function(dt)
			Match.step(math.min(dt, 0.1))
		end)
	end
end

return Match
