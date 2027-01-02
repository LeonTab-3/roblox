--!strict
-- Every number of the game in one place.
local Config = {}

Config.Goal = 100 -- surviving this wave is a victory; the run can continue endlessly after it
Config.MaxAlive = 45
Config.SnapshotSeconds = 0.1
Config.Intermission = 18
-- seconds a wiped squad has to buy someone back before the run ends
Config.LastStand = 8
-- SKIP during a running wave calls the next one on top of it: not twice within this many
-- seconds, and not while this many zombies are still to beat.
Config.SkipCooldown = 2
Config.SkipBacklog = 90
Config.FirstIntermission = 12
Config.StartCash = 250
Config.StartWeapon = "pistol"
Config.PerkEvery = 5
Config.BossEvery = 10
Config.BloodMoonEvery = 7
Config.BlackoutEvery = 9
Config.SupplyEvery = 6
Config.PlayerHealth = 100
Config.DownSeconds = 30
Config.ReviveSeconds = 3
Config.ReviveRange = 8
Config.ArenaHalf = 110

export type Weapon = {
	id: string,
	name: string,
	price: number,
	damage: number,
	pellets: number,
	rate: number, -- shots per second
	mag: number,
	reserve: number, -- -1 means unlimited
	reload: number,
	spread: number, -- degrees
	recoil: number,
	auto: boolean,
	range: number,
	pierce: number,
	sound: number,
	pitch: number,
}

local function weapon(w): Weapon
	return w
end

Config.Weapons = {
	weapon({ id = "pistol", name = "M9 Pistole", price = 0, damage = 28, pellets = 1, rate = 5, mag = 15, reserve = -1, reload = 1.2, spread = 1.2, recoil = 2.2, auto = false, range = 200, pierce = 1, sound = 9117402631, pitch = 1.1 }),
	weapon({ id = "smg", name = "Vektor MP", price = 900, damage = 19, pellets = 1, rate = 13, mag = 32, reserve = 192, reload = 1.7, spread = 2.6, recoil = 1, auto = true, range = 160, pierce = 1, sound = 9117399569, pitch = 1.25 }),
	weapon({ id = "shotgun", name = "Pumpgun", price = 1600, damage = 17, pellets = 9, rate = 1.25, mag = 7, reserve = 49, reload = 2.4, spread = 5.5, recoil = 6, auto = false, range = 90, pierce = 1, sound = 9112912106, pitch = 1 }),
	weapon({ id = "rifle", name = "AR-4 Sturmgewehr", price = 3200, damage = 36, pellets = 1, rate = 9, mag = 30, reserve = 210, reload = 2, spread = 1.4, recoil = 1.4, auto = true, range = 260, pierce = 2, sound = 9118173988, pitch = 1.35 }),
	weapon({ id = "lmg", name = "M249 MG", price = 7500, damage = 34, pellets = 1, rate = 12, mag = 120, reserve = 360, reload = 4.2, spread = 2.8, recoil = 1.1, auto = true, range = 240, pierce = 2, sound = 9118173988, pitch = 1.15 }),
	weapon({ id = "sniper", name = "Kaliber .50", price = 9000, damage = 420, pellets = 1, rate = 0.8, mag = 5, reserve = 35, reload = 3, spread = 0.1, recoil = 9, auto = false, range = 400, pierce = 6, sound = 9118173988, pitch = 0.7 }),
	weapon({ id = "magnum", name = "Magnum Revolver", price = 1200, damage = 95, pellets = 1, rate = 2.2, mag = 6, reserve = 54, reload = 2.1, spread = 0.8, recoil = 5, auto = false, range = 220, pierce = 2, sound = 9117402631, pitch = 0.75 }),
	weapon({ id = "autoshotgun", name = "Auto-Schrotflinte", price = 6000, damage = 15, pellets = 8, rate = 3.2, mag = 12, reserve = 96, reload = 2.8, spread = 6, recoil = 3.5, auto = true, range = 90, pierce = 1, sound = 9112912106, pitch = 1.15 }),
}
-- Keys 1-8 and the order in the shop.
table.sort(Config.Weapons, function(a, b)
	return (a.price :: number) < (b.price :: number)
end)

-- Every gun can be improved during a run. `step` is the change per level.
Config.Upgrades = {
	{ id = "damage", name = "Schaden", step = 0.15 },
	{ id = "mag", name = "Magazin", step = 0.2 },
	{ id = "reload", name = "Nachladen", step = 0.09 },
	{ id = "rate", name = "Feuerrate", step = 0.08 },
}
Config.UpgradeLevels = 5
-- The late money sink: a weapon with all four upgrades full can be overcharged further.
Config.Overdrive = { step = 0.25, max = 10, price = 6000 }

-- Coins a dead zombie leaves behind: kind.cash times a random factor, sometimes a jackpot.
Config.DropSpread = { 0.7, 1.35 }
Config.JackpotChance = 0.05
Config.JackpotFactor = 3
Config.CoinRange = 7
-- A coin shows for this long where it fell, then flies to its owner by itself.
Config.CoinDelay = 0.7
Config.MaxCoins = 50
Config.WeaponById = {} :: { [string]: Weapon }
for _, w in Config.Weapons do
	Config.WeaponById[w.id] = w
end

export type Kind = {
	id: string,
	name: string,
	health: number,
	speed: number,
	damage: number,
	attack: number, -- seconds between hits
	reach: number,
	cash: number,
	scale: number,
	from: number, -- first wave it shows up in
	weight: number,
}

local function kind(k): Kind
	return k
end

Config.Zombies = {
	kind({ id = "walker", name = "Schlurfer", health = 70, speed = 7, damage = 11, attack = 1.2, reach = 4, cash = 12, scale = 1, from = 1, weight = 10 }),
	kind({ id = "runner", name = "Raser", health = 48, speed = 15, damage = 8, attack = 0.9, reach = 4, cash = 15, scale = 0.95, from = 3, weight = 5 }),
	kind({ id = "crawler", name = "Kriecher", health = 55, speed = 10, damage = 9, attack = 1, reach = 3.5, cash = 16, scale = 0.9, from = 5, weight = 3 }),
	kind({ id = "spitter", name = "Spucker", health = 90, speed = 6, damage = 13, attack = 2.6, reach = 38, cash = 25, scale = 1.05, from = 8, weight = 2 }),
	kind({ id = "exploder", name = "Bläher", health = 110, speed = 9, damage = 45, attack = 1, reach = 5, cash = 30, scale = 1.15, from = 11, weight = 2 }),
	kind({ id = "screamer", name = "Schreier", health = 130, speed = 8, damage = 6, attack = 1.4, reach = 4, cash = 40, scale = 1.1, from = 14, weight = 1 }),
	kind({ id = "brute", name = "Brecher", health = 650, speed = 5.5, damage = 30, attack = 1.8, reach = 6, cash = 90, scale = 1.7, from = 9, weight = 1 }),
	kind({ id = "boss", name = "DER KOLOSS", health = 3200, speed = 6.5, damage = 45, attack = 2, reach = 9, cash = 600, scale = 3.2, from = 10, weight = 0 }),
}
Config.ZombieById = {} :: { [string]: Kind }
Config.ZombieIndex = {} :: { [string]: number }
for index, k in Config.Zombies do
	Config.ZombieById[k.id] = k
	Config.ZombieIndex[k.id] = index
end

Config.Difficulties = {
	{ id = "normal", name = "Normal", health = 1, damage = 1, cash = 1, color = Color3.fromRGB(90, 200, 120) },
	{ id = "hard", name = "Schwer", health = 1.45, damage = 1.35, cash = 1.15, color = Color3.fromRGB(240, 170, 60) },
	{ id = "nightmare", name = "Albtraum", health = 2.1, damage = 1.8, cash = 1.35, color = Color3.fromRGB(230, 60, 60) },
}

-- From later waves on, some zombies mutate. Their glow tells what they can do.
Config.Mutations = {
	{ id = "armored", name = "Gepanzert", from = 12, color = Color3.fromRGB(150, 170, 200), health = 1.3, speed = 0.92, damage = 1, taken = 0.65, regen = 0 },
	{ id = "frenzied", name = "Rasend", from = 16, color = Color3.fromRGB(255, 60, 60), health = 1, speed = 1.35, damage = 1.2, taken = 1, regen = 0 },
	{ id = "regen", name = "Regenerierend", from = 22, color = Color3.fromRGB(80, 255, 130), health = 1.4, speed = 1, damage = 1, taken = 1, regen = 0.06 },
	{ id = "titan", name = "Titan", from = 30, color = Color3.fromRGB(190, 90, 255), health = 2.4, speed = 1.05, damage = 1.5, taken = 0.85, regen = 0.01 },
}

-- Abilities for the run's money, usable during a wave, each with its own cooldown.
Config.Gear = {
	{ id = "frost", name = "Frostwelle", price = 70, cooldown = 18, radius = 28, color = Color3.fromRGB(90, 190, 255) },
	{ id = "heal", name = "Sani-Kreis", price = 120, cooldown = 25, radius = 20, color = Color3.fromRGB(80, 220, 130) },
	{ id = "strike", name = "Luftschlag", price = 150, cooldown = 30, radius = 17, color = Color3.fromRGB(255, 140, 60) },
}
Config.FreezeSeconds = 4
Config.StrikeDamage = 450

-- Dropped by dead zombies now and then; walking over one helps the whole team.
Config.PowerUps = {
	{ id = "double", name = "Doppelter Schaden", color = Color3.fromRGB(255, 70, 70), seconds = 20 },
	{ id = "instakill", name = "Sofort-Kill", color = Color3.fromRGB(255, 255, 255), seconds = 12 },
	{ id = "money", name = "Doppeltes Geld", color = Color3.fromRGB(90, 255, 110), seconds = 25 },
	{ id = "ammo", name = "Max. Munition", color = Color3.fromRGB(255, 200, 60), seconds = 0 },
	{ id = "nuke", name = "Atombombe", color = Color3.fromRGB(160, 255, 60), seconds = 0 },
}
Config.PowerUpChance = 0.035

-- Bought between waves.
Config.Supplies = {
	{ id = "ammo", name = "Munition auffüllen", price = 250 },
	{ id = "medkit", name = "Medikit (volle HP)", price = 300 },
	{ id = "armor", name = "Schutzweste (+100 Rüstung)", price = 600 },
	{ id = "turret", name = "Geschützturm (60 s)", price = 1500 },
	{ id = "mine", name = "Sprengfalle", price = 450 },
}

-- One of three is offered every few waves and lasts for the run.
Config.Perks = {
	{ id = "damage", name = "Hohlmantel", text = "+20% Schaden" },
	{ id = "reload", name = "Schnelle Hände", text = "+25% schneller nachladen" },
	{ id = "speed", name = "Adrenalin", text = "+12% Lauftempo" },
	{ id = "health", name = "Zäh", text = "+30 maximale HP" },
	{ id = "cash", name = "Plünderer", text = "+25% Geld" },
	{ id = "vampire", name = "Blutdurst", text = "+3 HP pro Kill" },
	{ id = "head", name = "Scharfschütze", text = "+40% Kopfschuss-Schaden" },
	{ id = "mag", name = "Trommelmagazin", text = "+30% Magazin" },
}
Config.MaxPerkStacks = 4

-- Cover in the arena, as axis-aligned boxes { x, z, width, depth, height }.
Config.Obstacles = {
	{ x = -46, z = -38, w = 26, d = 10, h = 11 },
	{ x = 48, z = -44, w = 10, d = 26, h = 11 },
	{ x = -52, z = 42, w = 10, d = 24, h = 11 },
	{ x = 42, z = 46, w = 24, d = 10, h = 11 },
	{ x = 0, z = -68, w = 18, d = 8, h = 6 },
	{ x = 0, z = 66, w = 16, d = 8, h = 6 },
	{ x = -74, z = 0, w = 8, d = 16, h = 6 },
	{ x = 74, z = 2, w = 8, d = 16, h = 6 },
	{ x = 0, z = 0, w = 12, d = 12, h = 3 },
}

return Config
