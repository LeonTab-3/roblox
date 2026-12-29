-- Unit tests for the pure rules in src/shared.
local Harness = require("./harness")
local process = require("@lune/process")

local test, equal = Harness.test, Harness.equal
local shared = Harness.open(process.args[1]).ReplicatedStorage.Shared
local context = Harness.newContext()
local Config = context.require(shared.Config)
local AttackPlan = context.require(shared.AttackPlan)
local DragonCycle = context.require(shared.DragonCycle)
local Format = context.require(shared.Format)
local Layout = context.require(shared.Layout)
local Inventory = context.require(shared.Inventory)
local Items = context.require(shared.Items)
local Profile = context.require(shared.Profile)
local Rewards = context.require(shared.Rewards)

local function rich(cash)
	return Profile.addCash(Profile.new(0), cash)
end

local function withPets(profile, ...)
	for _, species in { ... } do
		profile = Profile.addPet(profile, { id = 0, species = species }, {})
	end
	return profile
end

test("numbers are shortened and never rounded up", function()
	equal(Format.number(0), "0")
	equal(Format.number(999.9), "999")
	equal(Format.number(1000), "1.00K")
	equal(Format.number(1999), "1.99K")
	equal(Format.number(12345), "12.3K")
	equal(Format.number(999999), "999K")
	equal(Format.number(2500000), "2.50M")
	equal(Format.duration(61), "1:01")
end)

test("every zone has eggs and every rarity has a color", function()
	local zones = {}
	for _, species in Config.SpeciesList do
		zones[species.zone] = true
		assert(Config.RarityColors[species.rarity], species.id)
	end
	equal(#zones, #Config.Zones)
	equal(#Config.Upgrades.suit.costs, Config.Upgrades.suit.maxLevel)
	equal(Config.Upgrades.suit.maxLevel, #Config.Zones - 1)
end)

test("zones, shelters and plots are where they should be", function()
	equal(Layout.zoneAt(5), nil)
	equal(Layout.zoneAt(-1), 1)
	equal(Layout.zoneAt(-Layout.ZoneLength - 1), 2)
	equal(Layout.zoneAt(Layout.CaveEndZ), #Config.Zones)
	equal(Layout.isSheltered(Layout.HalfWidth + 5, -30), true)
	equal(Layout.isSheltered(Layout.HalfWidth - 1, -30), false)
	equal(Layout.isSheltered(Layout.HalfWidth + 5, 60), false)
	for index = 1, 12 do
		local center = Layout.plotCenter(index)
		equal(Layout.isInPlot(index, center.x, center.z), true)
		equal(Layout.isInPlot(index % 12 + 1, center.x, center.z), false)
		local pad = Layout.plotToWorld(index, Layout.CollectPad)
		equal(Layout.isInPlot(index, pad.x, pad.z), true)
		assert(math.abs(pad.x) < math.abs(center.x), "pads face the lane")
	end
	for slot = 1, Config.MaxSlots do
		local world = Layout.plotToWorld(1, Layout.slotOffset(slot))
		equal(Layout.isInPlot(1, world.x, world.z), true)
	end
end)

test("the fire wall passes everyone exactly while it sweeps", function()
	for _, z in { -5, -300, Layout.CaveEndZ + 1 } do
		local hits, from = 0, Layout.fireFrontZ(0)
		for frame = 1, 30 * 15 do
			local to = Layout.fireFrontZ(frame / 30)
			if Layout.isBurned(0, z, from, to) then
				hits += 1
			end
			from = to
		end
		assert(hits > 0, `nobody burned at {z}`)
		equal(Layout.isBurned(Layout.HalfWidth + 5, z, -720, 0), false)
	end
	equal(Layout.isBurned(0, 10, -720, 0), false)
	equal(Layout.isBurned(0, -100, -50, -45), false, "already passed")
	equal(Layout.isBurned(0, -10, -50, -45), false, "not there yet")
end)

test("everyone can reach a shelter in time from everywhere", function()
	local alcoves = Layout.alcoves()
	for z = -1, Layout.CaveEndZ + 1, -5 do
		-- Beginners start slow; nobody gets to the later zones without a few speed levels.
		local speed = Config.BaseWalkSpeed + (Layout.zoneAt(z) - 1) * Config.SpeedPerLevel
		local best = math.huge
		for _, alcove in alcoves do
			local dz = math.max(0, math.abs(alcove.z - z) - Layout.AlcoveWidth / 2)
			-- From the far wall for a shelter on the other side.
			best = math.min(best, math.sqrt(dz ^ 2 + (Layout.HalfWidth * 1.5) ^ 2))
		end
		local time = Config.Dragon.stirSeconds + (z - Layout.CaveEndZ) / Config.Dragon.fireSpeed
		assert(best / speed < time, `unfair at z = {z}: {best / speed} s, but only {time} s`)
	end
end)

test("the dragon cycles and noise wakes it early", function()
	local state = DragonCycle.new()
	state = DragonCycle.addNoise(state, 60, 1)
	equal(state.meter, 60)
	equal(DragonCycle.addNoise(DragonCycle.new(), 60, 8).meter, 15)
	local order = {}
	for _ = 1, 30 * 50 do
		local before = state.phase
		state = DragonCycle.step(state, 1 / 30)
		if state.phase ~= before then
			table.insert(order, state.phase)
		end
	end
	equal(table.concat(order, ","), "Stir,Fire,Rest,Sleep")
	equal(DragonCycle.addNoise({ phase = "Fire", elapsed = 0, meter = 100 }, 5, 1).phase, "Fire")
end)

test("every attack covers its mark, never a shelter, and can be escaped", function()
	local function half()
		return 0.5
	end
	for _, kind in Config.AttackOrder do
		for _, z in { -2, -300, Layout.CaveEndZ + 2 } do
			for _, attack in AttackPlan.create(kind, 10, z, 100, half) do
				equal(AttackPlan.hits(attack, attack.x, attack.z), true, kind .. " hits its middle")
				equal(AttackPlan.hits(attack, Layout.HalfWidth + 5, attack.z), false, kind .. " spares shelters")
				equal(AttackPlan.hits(attack, attack.x, 5), false, kind .. " spares the safe zone")
				equal(AttackPlan.hits(attack, attack.x, attack.z - attack.halfZ - 1), false)
				-- Out of the way in time, even slowed down by a full backpack.
				local way = if kind == "slam" then attack.halfZ else attack.halfX
				assert(way / (Config.BaseWalkSpeed * 0.6) < attack.hitAt - 100, kind .. " is unfair")
			end
		end
	end
	equal(table.concat(AttackPlan.kindsIn(1), ","), "meteor")
	equal(#AttackPlan.kindsIn(#Config.Zones), #Config.AttackOrder)
	assert(AttackPlan.pause(100) < AttackPlan.pause(0))
end)

test("shop items cost what the income allows and stack up to a limit", function()
	local item = Items.ById.shield
	equal(Items.price(item, 0), item.minimum)
	equal(Items.price(item, 1000), 1000 * item.incomeSeconds)
	local poor, why = Inventory.buy(rich(item.minimum - 1), "shield", 0)
	equal(why, "poor")
	equal(Inventory.count(poor, "shield"), 0)
	equal(select(2, Inventory.buy(rich(1e9), "nonsense", 0)), "unknown")
	local profile, result = rich(1e9), nil
	for _ = 1, Items.MaxStack + 1 do
		profile, result = Inventory.buy(profile, "shield", 0)
	end
	equal(result, "full")
	equal(Inventory.count(profile, "shield"), Items.MaxStack)
	equal(profile.cash, 1e9 - Items.MaxStack * item.minimum)
	equal(Inventory.count(Inventory.grant(profile, { shield = 5 }), "shield"), Items.MaxStack + 5)
	local used, had = Inventory.take(rich(0), "shield")
	equal(had, false)
	equal(Inventory.count(used, "shield"), 0)
end)

test("trails are bought once, worn and taken off, and survive saving", function()
	local profile = Inventory.buyTrail(rich(3000), "leaf")
	equal(profile.trail, "leaf")
	equal(profile.cash, 500)
	equal(Inventory.buyTrail(profile, "leaf"), profile, "already owned")
	equal(Inventory.wearTrail(profile, {}, "leaf").trail, "")
	equal(Inventory.wearTrail(profile, {}, "vip"), profile, "needs the pass")
	equal(Inventory.wearTrail(profile, { vip = true }, "vip").trail, "vip")
	equal(select(2, Inventory.buyTrail(rich(1e18), "vip")), "unknown", "not for cash")
	local saved = Profile.fromSave(Inventory.grant(profile, { dash = 2 }), 0)
	equal(saved.trail, "leaf")
	equal(saved.trails.leaf, true)
	equal(saved.items.dash, 2)
	local broken = Profile.fromSave({ items = { shield = -4, dash = "x", junk = 3 }, trails = { junk = true }, trail = 7 }, 0)
	equal(next(broken.items), nil)
	equal(next(broken.trails), nil)
	equal(broken.trail, "")
	equal(Profile.rebirth(Profile.addCash(saved, 1e12)).trails.leaf, true, "rebirth keeps trails")
end)

test("profiles are never changed in place", function()
	local before = withPets(rich(1e9), "cinderpup")
	local copy = { cash = before.cash, pets = #before.pets, speed = before.upgrades.speed }
	Profile.buyUpgrade(before, "speed")
	Profile.sellPet(before, 1)
	Profile.rebirth(before)
	Profile.collect(Profile.accrue(before, 100, 1))
	equal(before.cash, copy.cash)
	equal(#before.pets, copy.pets)
	equal(before.upgrades.speed, copy.speed)
end)

test("upgrades cost money and stop at the maximum", function()
	local profile, bought = Profile.buyUpgrade(rich(24), "speed")
	equal(bought, false)
	profile, bought = Profile.buyUpgrade(rich(30), "speed")
	equal(bought, true)
	equal(profile.cash, 5)
	profile, bought = Profile.buyUpgrade(rich(1e15), "nonsense")
	equal(bought, false)
	profile = rich(1e15)
	for _ = 1, 10 do
		profile = Profile.buyUpgrade(profile, "suit")
	end
	equal(profile.upgrades.suit, Config.Upgrades.suit.maxLevel)
end)

test("a full base keeps the better dragon and respects locked ones", function()
	local profile = Profile.new(0)
	for _ = 1, Config.BaseSlots do
		profile = withPets(profile, "pebblefang")
	end
	local worse, result = Profile.addPet(profile, { id = 0, species = "cinderpup" }, {})
	equal(result.kind, "sold")
	equal(worse.cash, 30)
	equal(#worse.pets, Config.BaseSlots)
	local better
	better, result = Profile.addPet(profile, { id = 0, species = "magmaw" }, { [1] = true })
	equal(result.kind, "replaced")
	equal(result.sold.id, 2, "id 1 is locked")
	equal(#better.pets, Config.BaseSlots)
end)

test("eggs earn nothing until they hatch and stolen mutations stay", function()
	local profile = Profile.addPet(Profile.new(0), { id = 0, species = "toastwing", hatchAt = 10 }, {})
	equal(Profile.incomePerSecond(profile, 1), 0)
	equal(select(2, Profile.sellPet(profile, 1)), 0)
	local early = Profile.hatchReady(profile, 9, 1, function()
		return 0
	end)
	equal(early, profile)
	local born, list = Profile.hatchReady(profile, 10, 1, function()
		return 0.0005
	end)
	equal(#list, 1)
	equal(born.pets[1].mutation, "rainbow")
	equal(Profile.incomePerSecond(born, 1), 100)
	equal(born.index.toastwing, true)
end)

test("mutation odds follow luck", function()
	equal(Profile.rollMutation(1, 0.999), nil)
	equal(Profile.rollMutation(1, 0.05), "golden")
	equal(Profile.rollMutation(1, 0.2), nil)
	equal(Profile.rollMutation(5, 0.2), "golden")
end)

test("rebirth keeps dragons, resets the rest and adds a slot", function()
	equal(select(2, Profile.rebirth(rich(5))), false)
	local profile, done = Profile.rebirth(withPets(rich(Config.RebirthBaseCost), "mossling"))
	equal(done, true)
	equal(profile.cash, 0)
	equal(#profile.pets, 1)
	equal(Profile.slots(profile), Config.BaseSlots + 1)
	equal(Profile.incomePerSecond(profile, 1), 18)
end)

test("offline earnings are capped and never negative", function()
	local profile = withPets(Profile.new(1000), "cinderpup")
	equal(select(2, Profile.applyOffline(profile, 1100, 1)), 25)
	equal(select(2, Profile.applyOffline(profile, 0, 1)), 0)
	local cap = Config.MaxOfflineSeconds * Config.OfflineRate
	equal(select(2, Profile.applyOffline(profile, 1e9, 1)), cap)
end)

test("broken save data is repaired instead of crashing", function()
	equal(Profile.fromSave(nil, 5).cash, 0)
	equal(Profile.fromSave("junk", 5).cash, 0)
	local profile = Profile.fromSave({
		cash = 0 / 0,
		rebirths = -4,
		upgrades = { speed = 9999, luck = "x" },
		pets = {
			{ id = 7, species = "cinderpup", mutation = "deleted" },
			{ id = 7, species = "cinderpup" },
			{ id = 8, species = "removed_species" },
			"garbage",
		},
		index = { cinderpup = true, removed_species = true },
	}, 5)
	equal(profile.cash, 0)
	equal(profile.rebirths, 0)
	equal(profile.upgrades.speed, Config.Upgrades.speed.maxLevel)
	equal(profile.upgrades.luck, 0)
	equal(#profile.pets, 1)
	equal(profile.pets[1].mutation, nil)
	equal(profile.nextPetId, 8)
	equal(profile.index.removed_species, nil)
end)

local DAY = 86400

test("the daily gift can be claimed once a day and grows with the streak", function()
	local start = Profile.new(0)
	local profile, first = Rewards.claimGift(start, 100 * DAY, 1)
	equal(first, Config.Gifts[1].minimum)
	equal(profile.cash, first)
	equal(start.cash, 0, "input was changed")
	equal(select(2, Rewards.claimGift(profile, 100 * DAY + 5, 1)), 0, "same day")
	equal(select(2, Rewards.claimGift(profile, 99 * DAY, 1)), 0, "clock went back")
	local second
	profile, second = Rewards.claimGift(profile, 101 * DAY, 1)
	equal(second, Config.Gifts[2].minimum)
	equal(profile.gift.streak, 2)
	equal(Rewards.claimGift(profile, 103 * DAY, 1).gift.streak, 1, "a missed day starts over")
	for day = 102, 107 do
		profile = Rewards.claimGift(profile, day * DAY, 1)
	end
	equal(profile.gift.streak, 8)
	equal(Rewards.giftDay(profile.gift.streak), 1, "the week repeats")
end)

test("rewards grow with income", function()
	local profile = withPets(Profile.new(0), "goldgorger")
	local income = Profile.incomePerSecond(profile, 2)
	equal(select(2, Rewards.claimGift(profile, DAY, 2)), income * Config.Gifts[1].seconds)
end)

test("quests change daily, count up and pay out once", function()
	local profile = Rewards.refreshQuests(Profile.new(0), 7, 50 * DAY)
	equal(#profile.quests.list, Config.QuestsPerDay)
	equal(Rewards.refreshQuests(profile, 7, 50 * DAY + 60), profile, "same day")
	local id = profile.quests.list[1].id
	local goal = Config.Quests[id].goal
	equal(select(2, Rewards.claimQuest(profile, id, 1)), 0, "not finished")
	local done, finished
	done, finished = Rewards.advanceQuest(profile, id, goal - 1)
	equal(finished, false)
	done, finished = Rewards.advanceQuest(done, id, 5)
	equal(finished, true)
	equal(done.quests.list[1].progress, goal)
	equal(profile.quests.list[1].progress, 0, "input was changed")
	equal(Rewards.advanceQuest(done, id, 1), done)
	equal(Rewards.advanceQuest(done, "unknown", 1), done)
	local paid, amount = Rewards.claimQuest(done, id, 1)
	equal(amount, Config.QuestReward.minimum)
	equal(paid.cash, amount)
	equal(select(2, Rewards.claimQuest(paid, id, 1)), 0, "claimed twice")
	local tomorrow = Rewards.refreshQuests(paid, 7, 51 * DAY)
	equal(tomorrow.quests.list[1].progress, 0)
	assert(tomorrow.quests.list[1].id ~= id, "same quests again")
end)

test("a complete index zone raises income for good", function()
	local profile = withPets(Profile.new(0), "goldgorger")
	local before = Profile.incomePerSecond(profile, 1)
	local first = {}
	for _, species in Config.SpeciesList do
		if species.zone == 1 then
			table.insert(first, species.id)
		end
	end
	local last = table.remove(first) :: string
	for _, id in first do
		profile = Profile.discover(profile, id)
	end
	equal(Profile.incomePerSecond(profile, 1), before, "one missing")
	profile = Profile.discover(profile, last)
	equal(Profile.completeZones(profile.index), 1)
	equal(Profile.incomePerSecond(profile, 1), before * (1 + Config.IndexZoneBonus))
end)

test("gift and quest saves are kept, broken ones repaired", function()
	local profile = Rewards.refreshQuests(Profile.new(0), 7, 50 * DAY)
	profile = Rewards.claimGift(profile, 50 * DAY, 1)
	profile = Rewards.advanceQuest(profile, profile.quests.list[1].id, 1)
	local again = Profile.fromSave(profile, 50 * DAY)
	equal(again.gift.streak, 1)
	equal(again.quests.list[1].progress, 1)
	local broken = Profile.fromSave({ gift = "x", quests = { day = 5, list = { { id = "gone" }, 4 } } }, 0)
	equal(broken.gift.day, 0)
	equal(#broken.quests.list, 0)
end)

test("three equal dragons fuse into the next mutation", function()
	local profile = withPets(Profile.new(0), "cinderpup", "cinderpup", "cinderpup", "mossling", "mossling")
	local list = Profile.fusions(profile, {})
	equal(#list, 2)
	equal(list[1].species, "mossling", "the most valuable group comes first")
	equal(list[2].count, 3)
	equal(Profile.canFuse(list), true)
	local fused, born = Profile.fuse(profile, "cinderpup", nil, {})
	equal(born.mutation, "golden")
	equal(#fused.pets, 3)
	equal(#profile.pets, 5, "the old profile must not change")
	equal(select(2, Profile.fuse(profile, "mossling", nil, {})), nil, "two are not enough")
end)

test("fusing skips eggs, stolen dragons and the best mutation", function()
	local profile = withPets(Profile.new(0), "cinderpup", "cinderpup", "cinderpup")
	equal(select(2, Profile.fuse(profile, "cinderpup", nil, { [profile.pets[1].id] = true })), nil)
	local withEgg = Profile.addPet(withPets(Profile.new(0), "cinderpup", "cinderpup"), { id = 0, species = "cinderpup", hatchAt = 9 }, {})
	equal(select(2, Profile.fuse(withEgg, "cinderpup", nil, {})), nil)
	equal(Profile.nextMutation("golden"), "crystal")
	equal(Profile.nextMutation("inferno"), "rainbow")
	equal(Profile.nextMutation("rainbow"), nil)
	equal(Profile.nextMutation("nonsense"), nil)
end)

test("a code pays once, and that survives saving", function()
	local payout = { seconds = 60, minimum = 500 }
	local profile, amount = Rewards.redeemCode(Profile.new(0), "HELLO", payout, 1)
	equal(amount, 500)
	equal(profile.cash, 500)
	local again = Profile.fromSave(profile, 0)
	equal(select(2, Rewards.redeemCode(again, "HELLO", payout, 1)), 0)
	equal(next(Profile.fromSave({ codes = { 5, HELLO = "x" } }, 0).codes), nil)
end)

process.exit(if Harness.finish() then 0 else 1)
