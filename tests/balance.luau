-- Prints how long sensible solo players typically need for each milestone (the median of many),
-- without and with everything that pays extra. Not a pass/fail test:
-- run it after changing numbers in Config.luau.
local Harness = require("./harness")
local process = require("@lune/process")

local shared = Harness.open(process.args[1]).ReplicatedStorage.Shared
local context = Harness.newContext()
local Config = context.require(shared.Config)
local Layout = context.require(shared.Layout)
local Profile = context.require(shared.Profile)
local Rewards = context.require(shared.Rewards)

-- A second argument tries another price growth without touching the config.
Config.RebirthCostGrowth = tonumber(process.args[2]) or Config.RebirthCostGrowth

local GRAB_SECONDS = 3 -- finding and holding, per egg
local DANGER = 1.35 -- time lost to hiding and failed runs
local TARGET_REBIRTHS = 8
local RUNS = 40
local MAX_SECONDS = 40 * 3600
local FIRST_QUEST, QUEST_EVERY = 6 * 60, 7 * 60 -- when a player tends to finish the three quests
local GOLDEN_EGG_SHARE = 0.4 -- how many of the golden eggs this player gets to first
local CODES = { { seconds = 300, minimum = 150 }, { seconds = 300, minimum = 150 } }

local function average(zone)
	local pick = math.random() * 100
	for _, species in Config.SpeciesList do
		if species.zone == zone then
			pick -= species.weight
			if pick <= 0 then
				return species.id
			end
		end
	end
	error("weights of a zone must add up to 100")
end

-- Everything on top of plain egg running, paid when it is due.
local function claimExtras(profile, clock, taken)
	if not taken.gift then
		taken.gift = true
		profile = Rewards.claimGift(profile, 86400, 1)
		for index, payout in CODES do
			profile = Rewards.redeemCode(profile, "CODE" .. index, payout, 1)
		end
	end
	while taken.quests < Config.QuestsPerDay and clock >= FIRST_QUEST + taken.quests * QUEST_EVERY do
		taken.quests += 1
		profile = Profile.addCash(profile, Rewards.amount(Config.QuestReward, Profile.incomePerSecond(profile, 1)))
	end
	for _, fusion in Profile.fusions(profile, {}) do
		if fusion.count >= Config.FusionCount then
			profile = Profile.fuse(profile, fusion.species, fusion.mutation, {})
		end
	end
	return profile
end

local function shop(profile)
	local bought = true
	while bought do
		bought = false
		local suit = Profile.upgradeCost("suit", profile.upgrades.suit)
		for _, kind in Config.UpgradeOrder do
			local cost = Profile.upgradeCost(kind, profile.upgrades[kind])
			-- Saves for the next suit instead of spending everything on side upgrades.
			if cost and (kind == "suit" or not suit or cost < suit * 0.25) then
				local done
				profile, done = Profile.buyUpgrade(profile, kind)
				bought = bought or done
			end
		end
	end
	return profile
end

local function play(withExtras)
	local profile, clock, bestZone = Profile.new(0), 0, 1
	local taken, nextGolden, reached = { quests = 0 }, Config.GoldenEggEvery, {}
	while profile.rebirths < TARGET_REBIRTHS and clock < MAX_SECONDS do
		local zone = profile.upgrades.suit + 1
		if zone > bestZone and profile.rebirths == 0 then
			bestZone = zone
			reached[Config.Zones[zone].name] = clock
		end
		local eggs = Profile.carryCapacity(profile, 0)
		local distance = (zone - 0.5) * Layout.ZoneLength + 80
		local trip = distance / Profile.walkSpeed(profile, 0, false) + distance / Profile.walkSpeed(profile, eggs, false)
		local seconds = (trip + eggs * GRAB_SECONDS) * DANGER
		clock += seconds
		profile = Profile.collect(Profile.accrue(profile, seconds, 1))
		for _ = 1, eggs do
			local egg = { id = 0, species = average(zone), hatchAt = clock + Config.Zones[zone].hatchSeconds }
			if withExtras and clock >= nextGolden then
				nextGolden += Config.GoldenEggEvery
				egg.mutation = if math.random() < GOLDEN_EGG_SHARE then Config.GoldenEggMutation else nil
			end
			profile = Profile.addPet(profile, egg, {})
		end
		profile = Profile.hatchReady(profile, clock, Profile.luck(profile), math.random)
		if withExtras then
			profile = claimExtras(profile, clock, taken)
		end
		if profile.cash >= Profile.rebirthCost(profile) then
			profile = Profile.rebirth(profile)
			reached["Rebirth " .. profile.rebirths] = clock
		end
		profile = shop(profile)
	end
	return reached
end

local function medians(withExtras)
	local times = {}
	for _ = 1, RUNS do
		for name, clock in play(withExtras) do
			times[name] = times[name] or {}
			table.insert(times[name], clock)
		end
	end
	for name, list in times do
		table.sort(list)
		times[name] = list[math.ceil(#list / 2)] / 60
	end
	return times
end

local plain, extras = medians(false), medians(true)
local names = {}
for name in plain do
	table.insert(names, name)
end
table.sort(names, function(a, b)
	return plain[a] < plain[b]
end)
print(string.format("%-16s %8s %8s", "minutes until", "plain", "extras"))
for _, name in names do
	print(string.format("%-16s %8.1f %8.1f", name, plain[name], extras[name] or MAX_SECONDS / 60))
end
