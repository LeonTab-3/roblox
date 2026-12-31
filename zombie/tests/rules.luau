-- The pure rules and the permanent progress.
local Harness = require("./harness")
local process = require("@lune/process")

local test, equal = Harness.test, Harness.equal
local game = Harness.open(process.args[1])
local shared = game.ReplicatedStorage.Shared
local context = Harness.newContext()
local Config = context.require(shared.Config)
local Rules = context.require(shared.Rules)
local Meta = context.require(shared.Meta)

local function half()
	return 0.5
end

test("waves grow and end with a boss every tenth", function()
	assert(Rules.waveSize(20, 1) > Rules.waveSize(1, 1))
	assert(Rules.waveSize(5, 4) > Rules.waveSize(5, 1))
	local ten = Rules.composition(10, 1, half)
	equal(ten[#ten], "boss", "last zombie of wave 10")
	equal(table.find(Rules.composition(9, 1, half), "boss"), nil, "no boss in wave 9")
	for wave = 1, 120 do
		for _, id in Rules.composition(wave, 2, math.random) do
			assert(Config.ZombieById[id], "unknown kind " .. tostring(id))
		end
	end
end)

test("zombies get stronger and mutate only later", function()
	assert(Rules.zombieHealth("walker", 50, 1, 1) > 4 * Rules.zombieHealth("walker", 1, 1, 1))
	assert(Rules.zombieHealth("walker", 5, 1, 3) > Rules.zombieHealth("walker", 5, 1, 1))
	equal(Rules.mutation(11, function()
		return 0
	end), 0, "mutation before wave 12")
	equal(Rules.mutation(40, function()
		return 0
	end), 1, "first mutation")
end)

test("a snapshot survives the trip and fits one packet", function()
	local list = {}
	for i = 1, Config.MaxAlive do
		list[i] = { id = i, kind = "brute", x = -109.5, z = 87.25, heading = 3, attacking = i % 2 == 0, mutation = i % 5 }
	end
	local data = Rules.pack(list)
	assert(buffer.len(data) <= 900, "too large: " .. buffer.len(data))
	local back = Rules.unpack(data)
	equal(#back, Config.MaxAlive, "count")
	equal(back[2].attacking, true, "attacking")
	equal(back[4].mutation, 4, "mutation")
	equal(back[1].x, -109.5, "x")
end)

test("nothing walks into cover and boxes block shots", function()
	local box = Config.Obstacles[1]
	local x, z = Rules.collide(box.x + 1, box.z, 1)
	assert(math.abs(x - box.x) >= box.w / 2 + 1 or math.abs(z - box.z) >= box.d / 2 + 1, "still inside")
	equal(Rules.blocked(box.x - 30, box.z, box.x + 30, box.z), true, "through a container")
	equal(Rules.blocked(-100, 100, 100, 100), false, "along the wall")
end)

test("the battle pass pays each tier once", function()
	local record = Meta.fresh()
	equal(Meta.claim(record, 1, false), false, "without XP")
	record.xp = Meta.XpPerTier * 5
	equal(Meta.claim(record, 5, true), false, "premium without pass")
	equal(Meta.claim(record, 1, false), true, "first claim")
	equal(Meta.claim(record, 1, false), false, "second claim")
	record.premium = true
	equal(Meta.claim(record, 5, true), true, "premium claim")
	equal(record.skins.toxic, true, "skin")
end)

test("the shop takes tags and respects limits", function()
	local record = Meta.fresh()
	equal(Meta.buy(record, "damage"), false, "no money")
	record.tags = 100000
	for _ = 1, 5 do
		equal(Meta.buy(record, "damage"), true, "level")
	end
	equal(Meta.buy(record, "damage"), false, "over the maximum")
	equal(Meta.buy(record, "toxic"), false, "pass-only skin")
	equal(Meta.buy(record, "gold"), true, "skin")
	equal(record.skin, "gold", "equipped")
end)

test("a damaged or old save is repaired", function()
	local record = Meta.restore({ tags = "viel", xp = 900, season = 0, premium = true, best = 12 })
	equal(record.tags, 0, "tags")
	equal(record.best, 12, "best")
	equal(record.xp, 0, "a new season starts at zero")
	equal(record.premium, false, "pass of an old season")
end)

process.exit(if Harness.finish() then 0 else 1)
