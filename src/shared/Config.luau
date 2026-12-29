--!strict
-- All balancing lives here. Change numbers, not code.

export type UpgradeKind = "speed" | "carry" | "luck" | "suit"

export type Species = {
	id: string,
	name: string,
	zone: number,
	rarity: string,
	income: number,
	weight: number,
	color: Color3,
	accent: Color3,
}

export type Mutation = { id: string, name: string, multiplier: number, chance: number, color: Color3? }

local Config = {}

-- `color` is the floor, `wall` the canyon rock and `cap` the layer on top of it.
local function defineZone(name: string, noise: number, hatchSeconds: number, color: Color3, wall: Color3, cap: Color3)
	return { name = name, noise = noise, hatchSeconds = hatchSeconds, color = color, wall = wall, cap = cap }
end

local rgb = Color3.fromRGB

Config.Zones = {
	defineZone("Ember Burrow", 4, 5, rgb(222, 164, 108), rgb(186, 116, 80), rgb(122, 200, 84)),
	defineZone("Moss Hollow", 5, 10, rgb(116, 188, 96), rgb(98, 130, 92), rgb(72, 168, 74)),
	defineZone("Crystal Rift", 6, 20, rgb(126, 150, 226), rgb(88, 98, 176), rgb(170, 228, 255)),
	defineZone("Bone Yard", 8, 35, rgb(230, 216, 184), rgb(176, 154, 128), rgb(248, 240, 220)),
	defineZone("Magma Maw", 10, 50, rgb(128, 60, 54), rgb(84, 42, 50), rgb(255, 128, 48)),
	defineZone("Dragon's Hoard", 13, 75, rgb(246, 200, 84), rgb(132, 66, 104), rgb(255, 220, 100)),
}

Config.RarityColors = {
	Common = Color3.fromRGB(205, 205, 205),
	Uncommon = Color3.fromRGB(110, 220, 110),
	Rare = Color3.fromRGB(90, 160, 255),
	Epic = Color3.fromRGB(190, 110, 255),
	Legendary = Color3.fromRGB(255, 190, 50),
	Mythic = Color3.fromRGB(255, 80, 110),
	Secret = Color3.fromRGB(255, 255, 255),
} :: { [string]: Color3 }

local function species(
	id: string,
	name: string,
	zone: number,
	rarity: string,
	income: number,
	weight: number,
	color: Color3,
	accent: Color3
): Species
	return {
		id = id,
		name = name,
		zone = zone,
		rarity = rarity,
		income = income,
		weight = weight,
		color = color,
		accent = accent,
	}
end

-- `id` is written to save data: never rename one that has shipped.
Config.SpeciesList = {
	species("cinderpup", "Cinderpup", 1, "Common", 1, 70, rgb(214, 96, 64), rgb(255, 196, 120)),
	species("pebblefang", "Pebblefang", 1, "Common", 2, 25, rgb(140, 134, 128), rgb(214, 206, 190)),
	species("toastwing", "Toastwing", 1, "Uncommon", 5, 5, rgb(222, 158, 74), rgb(120, 72, 40)),
	species("mossling", "Mossling", 2, "Uncommon", 12, 70, rgb(92, 158, 82), rgb(196, 226, 122)),
	species("sprigtail", "Sprigtail", 2, "Uncommon", 25, 25, rgb(58, 128, 98), rgb(255, 166, 196)),
	species("bogbeast", "Bogbeast", 2, "Rare", 55, 5, rgb(74, 92, 52), rgb(178, 255, 90)),
	species("glintscale", "Glintscale", 3, "Rare", 110, 70, rgb(92, 152, 232), rgb(206, 238, 255)),
	species("prismo", "Prismo", 3, "Rare", 220, 25, rgb(162, 116, 236), rgb(255, 206, 255)),
	species("shardlord", "Shardlord", 3, "Epic", 500, 5, rgb(64, 226, 226), rgb(255, 255, 255)),
	species("rattlewing", "Rattlewing", 4, "Epic", 1000, 70, rgb(230, 224, 206), rgb(74, 66, 60)),
	species("gravelord", "Gravelord", 4, "Epic", 2000, 25, rgb(78, 74, 96), rgb(148, 255, 176)),
	species("skullvern", "Skullvern", 4, "Legendary", 4600, 5, rgb(36, 34, 42), rgb(255, 78, 78)),
	species("magmaw", "Magmaw", 5, "Legendary", 9500, 70, rgb(86, 26, 20), rgb(255, 128, 26)),
	species("solarion", "Solarion", 5, "Legendary", 19000, 25, rgb(255, 176, 34), rgb(255, 244, 186)),
	species("hellhatch", "Hellhatch", 5, "Mythic", 44000, 5, rgb(176, 14, 34), rgb(26, 12, 16)),
	species("goldgorger", "Goldgorger", 6, "Mythic", 90000, 70, rgb(255, 208, 58), rgb(172, 28, 58)),
	species("voidwyrm", "Voidwyrm", 6, "Mythic", 185000, 25, rgb(44, 18, 74), rgb(214, 90, 255)),
	species("tinytyrant", "Tiny Tyrant", 6, "Secret", 500000, 5, rgb(20, 20, 26), rgb(255, 255, 255)),
} :: { Species }

local speciesById: { [string]: Species } = {}
for _, entry in Config.SpeciesList do
	speciesById[entry.id] = entry
end
Config.SpeciesById = speciesById

-- Rolled when an egg hatches, rarest first. Chances are before luck.
Config.Mutations = {
	{ id = "rainbow", name = "Rainbow", multiplier = 20, chance = 0.001, color = rgb(255, 120, 230) },
	{ id = "inferno", name = "Inferno", multiplier = 8, chance = 0.007, color = rgb(255, 72, 20) },
	{ id = "crystal", name = "Crystal", multiplier = 4, chance = 0.025, color = rgb(130, 232, 255) },
	{ id = "golden", name = "Golden", multiplier = 2, chance = 0.08, color = rgb(255, 206, 50) },
} :: { Mutation }

local mutationById: { [string]: Mutation } = {}
for _, entry in Config.Mutations do
	mutationById[entry.id] = entry
end
Config.MutationById = mutationById

Config.Upgrades = {
	speed = { name = "Swift Boots", icon = "👟", maxLevel = 30, baseCost = 25, growth = 1.7 },
	carry = { name = "Egg Backpack", icon = "🎒", maxLevel = 4, baseCost = 400, growth = 40 },
	luck = { name = "Lucky Charm", icon = "🍀", maxLevel = 15, baseCost = 250, growth = 2.6 },
	-- One level per deeper zone; tuned by hand instead of by a curve.
	suit = { name = "Heat Suit", icon = "🧥", maxLevel = 5, costs = { 600, 60000, 1500000, 25000000, 500000000 } },
}
Config.UpgradeOrder = { "suit", "speed", "carry", "luck" }

Config.BaseWalkSpeed = 18
Config.SpeedPerLevel = 1.5
Config.CarrySlowdownPerEgg = 0.05
Config.ThiefSpeedMultiplier = 0.75
Config.BaseCarry = 1
Config.LuckPerLevel = 0.15
Config.HeatDamagePerMissingLevel = 12

-- Tapping an egg cracks it: every tap takes this share off its hatch time.
Config.CrackShare = 0.03
Config.CrackMinSeconds = 0.4
Config.CrackRange = 34

Config.BaseSlots = 8
Config.MaxSlots = 16
Config.SellSeconds = 30
Config.MaxOfflineSeconds = 4 * 60 * 60
Config.OfflineRate = 0.25

Config.RebirthBaseCost = 250000000
Config.RebirthCostGrowth = 4
Config.RebirthBonus = 0.5

-- This many equal dragons fuse into one with the next better mutation.
Config.FusionCount = 3

-- Every zone whose dragons are all in the index adds this much income.
Config.IndexZoneBonus = 0.1

-- One gift per day in a row. Pays this many seconds of income, but at least `minimum`.
Config.Gifts = {
	{ seconds = 60, minimum = 100 },
	{ seconds = 90, minimum = 200 },
	{ seconds = 120, minimum = 350 },
	{ seconds = 180, minimum = 500 },
	{ seconds = 240, minimum = 750 },
	{ seconds = 300, minimum = 1000 },
	{ seconds = 900, minimum = 3000 },
}

-- `id` is written to save data. `%d` becomes the goal.
Config.Quests = {
	deliver = { text = "Bring home %d eggs", goal = 12, icon = "nest" },
	tap = { text = "Tap your eggs %d times", goal = 60, icon = "egg" },
	hatch = { text = "Hatch %d dragons", goal = 10, icon = "heart" },
	hide = { text = "Hide from the fire %d times", goal = 3, icon = "shield" },
	mutate = { text = "Hatch %d mutated dragons", goal = 2, icon = "star" },
}
Config.QuestOrder = { "deliver", "tap", "hide", "hatch", "mutate" }
Config.QuestsPerDay = 3
Config.QuestReward = { seconds = 150, minimum = 300 }

Config.Dragon = {
	secondsToWake = 45, -- with nobody making noise
	stirSeconds = 4,
	fireSpeed = 95,
	fireThickness = 14,
	restSeconds = 4,
}

Config.NestsPerZone = 8
Config.NestRespawnMin = 6
Config.NestRespawnMax = 14

Config.ShieldSeconds = 60
Config.ShieldCooldown = 45
Config.StealHoldSeconds = 2.5
Config.TheftSeconds = 60 -- after this the dragon runs home by itself
Config.StealProtectedBelow = 3 -- bases with fewer dragons cannot be robbed
Config.BonkRange = 11
Config.BonkCooldown = 0.8

Config.BloodMoonEvery = 600
Config.BloodMoonDuration = 90
Config.BloodMoonLuck = 5

-- Extra income for every friend on the same server.
Config.FriendBonus = 0.1
Config.MaxFriendBonus = 0.5

-- A golden egg shows up somewhere in the canyon. Whoever brings it home gets a golden dragon.
Config.GoldenEggEvery = 240
Config.GoldenEggMutation = "golden"

Config.AutosaveSeconds = 90

return Config
