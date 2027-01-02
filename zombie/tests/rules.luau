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

test("one present a day, and a streak that starts over after a gap", function()
	local record = Meta.fresh()
	equal(Meta.claimDaily(record, 100), 50, "first day")
	equal(Meta.claimDaily(record, 100), nil, "only once a day")
	equal(Meta.claimDaily(record, 101), 75, "second day in a row")
	equal(Meta.claimDaily(record, 105), 50, "gap")
	equal(record.tags, 175, "all presents counted")
end)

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

local Layout = context.require(shared.Layout)

-- Common phones and tablets in landscape, in points.
local SCREENS = { { 568, 320 }, { 667, 375 }, { 736, 414 }, { 844, 390 }, { 932, 430 }, { 1024, 768 }, { 1180, 820 }, { 1366, 1024 } }

test("touch buttons and panels never overlap on any screen", function()
	for _, screen in SCREENS do
		local width, height = screen[1], screen[2] - 36 -- the Roblox top bar
		local rects = Layout.compute(width, height)
		local names = {}
		for name, r in rects do
			table.insert(names, name)
			assert(r.x >= 0 and r.y >= 0 and r.x + r.w <= width and r.y + r.h <= height, `{name} leaves a {screen[1]}x{screen[2]} screen`)
		end
		for i, one in names do
			for j = i + 1, #names do
				local a, b = rects[one], rects[names[j]]
				local apart = a.x + a.w <= b.x or b.x + b.w <= a.x or a.y + a.h <= b.y or b.y + b.h <= a.y
				local round = { fire = true, aim = true, swap = true, reload = true, light = true }
				if round[one] and round[names[j]] then
					local dx, dy = (a.x + a.w / 2) - (b.x + b.w / 2), (a.y + a.h / 2) - (b.y + b.h / 2)
					apart = math.sqrt(dx * dx + dy * dy) >= (a.w + b.w) / 2 + 4
				end
				assert(apart, `{one} overlaps {names[j]} on {screen[1]}x{screen[2]}`)
			end
		end
		for _, name in { "reload", "swap" } do
			assert(rects[name].w >= 46, `{name} too small on {screen[1]}x{screen[2]}`)
		end
		assert(rects.fire.w > rects.aim.w, "fire is the biggest button")
	end
end)

test("upgrades make a gun better, up to a limit", function()
	local plain = Rules.stats("rifle", {}, {})
	local best = Rules.stats("rifle", { damage = 5, mag = 5, reload = 5, rate = 5 }, {})
	assert(best.damage > plain.damage and best.mag > plain.mag, "damage and magazine")
	assert(best.reload < plain.reload and best.reload > 0.5, "reload")
	assert(best.rate > plain.rate, "fire rate")
	assert(Rules.upgradePrice("rifle", "damage", 1) > Rules.upgradePrice("rifle", "damage", 0), "price grows")
	equal(Rules.upgradePrice("rifle", "damage", Config.UpgradeLevels), nil, "maximum")
	equal(Rules.upgradePrice("rifle", "luck", 0), nil, "unknown stat")
	equal(#Config.Weapons, 8, "weapons")
end)

test("a fully upgraded gun can be overcharged, at a growing price", function()
	local full = { damage = 5, mag = 5, reload = 5, rate = 5 }
	equal(Rules.overdrivePrice("lmg", { damage = 5, mag = 5, reload = 5 }), nil, "locked")
	equal(Rules.overdrivePrice("lmg", full), 7500, "first")
	full.over = 1
	equal(Rules.overdrivePrice("lmg", full), 15000, "second")
	assert(Rules.stats("lmg", full, {}).damage > Rules.stats("lmg", { damage = 5 }, {}).damage, "hits harder")
	full.over = Config.Overdrive.max
	equal(Rules.overdrivePrice("lmg", full), nil, "top")
end)

test("every zombie drops coins worth about its value", function()
	for _, kind in Config.Zombies do
		local value = Rules.drop(kind.id, half)
		assert(value >= kind.cash * 0.7 and value <= kind.cash * 1.35, kind.id)
	end
	local low = Rules.drop("walker", function()
		return 0
	end)
	assert(low > Rules.drop("walker", half), "jackpot")
end)

test("non-German players read English", function()
	local I18n = context.require(shared.I18n)
	equal(I18n.translate("WELLE 7 / 100"), "WAVE 7 / 100", "wave")
	equal(I18n.translate("12 Hundemarken · Rekord: Welle 9"), "12 dog tags · Best: wave 9", "tags")
	equal(I18n.translate("ETWAS KOMMT IN 3 WELLEN …"), "SOMETHING COMES IN 3 WAVES …", "boss")
	equal(I18n.translate("+50% Schaden"), "+50% damage", "percent")
	equal(I18n.translate("Alice"), "Alice", "names stay")
	for _, list in { Config.Weapons, Config.Upgrades, Config.Supplies, Config.Perks, Config.PowerUps } do
		for _, entry in list do
			local out = I18n.translate(entry.name)
			assert(not string.find(out, "[ÄÖÜäöüß]"), "still German: " .. out)
		end
	end
	for _, perk in Config.Perks do
		local out = I18n.translate(perk.name .. "\n\n" .. perk.text)
		assert(out ~= perk.name .. "\n\n" .. perk.text, "not translated: " .. perk.text)
		assert(not string.find(out, "Schaden") and not string.find(out, "schneller") and not string.find(out, " pro "), out)
	end
end)

process.exit(if Harness.finish() then 0 else 1)
