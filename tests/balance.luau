-- Prints how long a sensible solo player needs for each milestone. Not a pass/fail test:
-- run it after changing numbers in Config.luau.
local Harness = require("./harness")
local process = require("@lune/process")

local shared = Harness.open(process.args[1]).ReplicatedStorage.Shared
local context = Harness.newContext()
local Config = context.require(shared.Config)
local Layout = context.require(shared.Layout)
local Profile = context.require(shared.Profile)

local GRAB_SECONDS = 3 -- finding and holding, per egg
local DANGER = 1.35 -- time lost to hiding and failed runs
local TARGET_REBIRTHS = 3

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

local profile, clock = Profile.new(0), 0
local function log(text)
	print(string.format("%6.1f min  %s", clock / 60, text))
end

local bestZone = 0
while profile.rebirths < TARGET_REBIRTHS and clock < 40 * 3600 do
	local zone = profile.upgrades.suit + 1
	if zone > bestZone then
		bestZone = zone
		log(`first trip to {Config.Zones[zone].name} (income {Profile.incomePerSecond(profile, 1) // 1}/s)`)
	end
	local eggs = Profile.carryCapacity(profile, 0)
	local distance = (zone - 0.5) * Layout.ZoneLength + 80
	local trip = distance / Profile.walkSpeed(profile, 0, false) + distance / Profile.walkSpeed(profile, eggs, false)
	local seconds = (trip + eggs * GRAB_SECONDS) * DANGER
	clock += seconds
	profile = Profile.collect(Profile.accrue(profile, seconds, 1))
	for _ = 1, eggs do
		local egg = { id = 0, species = average(zone), hatchAt = clock + Config.Zones[zone].hatchSeconds }
		profile = Profile.addPet(profile, egg, {})
	end
	profile = Profile.hatchReady(profile, clock, Profile.luck(profile), math.random)

	if profile.cash >= Profile.rebirthCost(profile) then
		profile = Profile.rebirth(profile)
		bestZone = 0
		log(`REBIRTH {profile.rebirths}`)
	end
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
end
