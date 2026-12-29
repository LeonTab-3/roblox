--!strict
-- Every rule that touches save data, as pure functions: they return a new profile and never
-- modify the one passed in. The server is the only caller that stores the result.

local Config = require(script.Parent.Config)
local Items = require(script.Parent.Items)
local Layout = require(script.Parent.Layout)

-- `spot` is where it stands in the base, relative to the middle of the plot.
export type Spot = { x: number, z: number }
export type Pet = { id: number, species: string, mutation: string?, hatchAt: number?, spot: Spot? }

export type Quest = { id: string, progress: number, claimed: boolean }

export type Profile = {
	version: number,
	cash: number,
	pending: number,
	rebirths: number,
	upgrades: { [string]: number },
	pets: { Pet },
	nextPetId: number,
	index: { [string]: boolean },
	receipts: { string },
	settings: { [string]: boolean },
	gift: { day: number, streak: number }, -- day of the last claim, days in a row
	quests: { day: number, list: { Quest } },
	codes: { [string]: boolean }, -- the ones already used
	items: { [string]: number }, -- helpers from the shop
	trails: { [string]: boolean },
	trail: string, -- the one being worn, or ""
	stats: { [string]: number }, -- counters that unlock titles
	title: string, -- the one being worn, or ""
	donated: number, -- Robux given on the donation board
	lastSeen: number,
}

local MAX_RECEIPTS = 100
local VERSION = 1

local Profile = {}

local function with(profile: Profile, changes: { [string]: any }): Profile
	local copy: any = table.clone(profile)
	for key, value in changes do
		copy[key] = value
	end
	return copy
end

-- Settings the player can switch off. Unknown keys are never stored.
function Profile.defaultSettings(): { [string]: boolean }
	return { music = true, effects = true }
end

function Profile.noUpgrades(): { [string]: number }
	local upgrades = {}
	for kind in Config.Upgrades :: any do
		upgrades[kind] = 0
	end
	return upgrades
end

function Profile.startingUpgrades(profile: Profile): { [string]: number }
	local upgrades = Profile.noUpgrades()
	upgrades.nest = profile.upgrades.nest or 0
	return upgrades
end

function Profile.new(now: number): Profile
	return {
		version = VERSION,
		cash = 0,
		pending = 0,
		rebirths = 0,
		upgrades = Profile.noUpgrades(),
		pets = {},
		nextPetId = 1,
		index = {},
		receipts = {},
		settings = Profile.defaultSettings(),
		gift = { day = 0, streak = 0 },
		quests = { day = 0, list = {} },
		codes = {},
		items = {},
		trails = {},
		trail = "",
		stats = {},
		title = "",
		donated = 0,
		lastSeen = now,
	}
end

local function cleanNumber(value: any, fallback: number, max: number): number
	if type(value) ~= "number" or value ~= value or value < 0 then
		return fallback
	end
	return math.min(value, max)
end

local function cleanSpot(raw: any): Spot?
	local limit = Layout.PlotSize / 2
	if type(raw) ~= "table" or type(raw.x) ~= "number" or type(raw.z) ~= "number" then
		return nil
	end
	if not (math.abs(raw.x) <= limit and math.abs(raw.z) <= limit) then
		return nil
	end
	return { x = raw.x, z = raw.z }
end

local function cleanStats(raw: any): { [string]: number }
	local stats = {}
	for key, value in if type(raw) == "table" then raw else {} do
		if type(key) == "string" then
			stats[key] = math.floor(cleanNumber(value, 0, 2 ^ 50))
		end
	end
	return stats
end

local function cleanPets(raw: any): ({ Pet }, number)
	local pets: { Pet } = {}
	local seen: { [number]: boolean } = {}
	local highest = 0
	for _, pet in if type(raw) == "table" then raw else {} do
		if type(pet) ~= "table" or type(pet.id) ~= "number" or seen[pet.id] then
			continue
		end
		if not Config.SpeciesById[pet.species] then
			continue
		end
		seen[pet.id] = true
		highest = math.max(highest, pet.id)
		table.insert(pets, {
			id = pet.id,
			species = pet.species,
			mutation = if Config.MutationById[pet.mutation or ""] then pet.mutation else nil,
			hatchAt = if type(pet.hatchAt) == "number" then pet.hatchAt else nil,
			spot = cleanSpot(pet.spot),
		})
	end
	return pets, highest
end

local function cleanCodes(raw: any): { [string]: boolean }
	local codes = {}
	for code, used in if type(raw) == "table" then raw else {} do
		if type(code) == "string" and used == true then
			codes[code] = true
		end
	end
	return codes
end

local function cleanGift(raw: any): { day: number, streak: number }
	local gift = if type(raw) == "table" then raw else {}
	return {
		day = math.floor(cleanNumber(gift.day, 0, 1e6)),
		streak = math.floor(cleanNumber(gift.streak, 0, 1e6)),
	}
end

local function cleanQuests(raw: any): { day: number, list: { Quest } }
	local quests = if type(raw) == "table" then raw else {}
	local list: { Quest } = {}
	for _, quest in if type(quests.list) == "table" then quests.list else {} do
		local definition = if type(quest) == "table" then (Config.Quests :: any)[quest.id] else nil
		if definition then
			table.insert(list, {
				id = quest.id,
				progress = math.floor(cleanNumber(quest.progress, 0, definition.goal)),
				claimed = quest.claimed == true,
			})
		end
	end
	return { day = math.floor(cleanNumber(quests.day, 0, 1e6)), list = list }
end

-- Turns whatever came out of the DataStore into a valid profile.
function Profile.fromSave(raw: any, now: number): Profile
	local fresh = Profile.new(now)
	if type(raw) ~= "table" then
		return fresh
	end
	local savedUpgrades = if type(raw.upgrades) == "table" then raw.upgrades else {}
	local upgrades = {}
	for kind, definition in Config.Upgrades :: any do
		upgrades[kind] = math.floor(cleanNumber(savedUpgrades[kind], 0, definition.maxLevel))
	end
	local pets, highestId = cleanPets(raw.pets)
	local index = {}
	for id in if type(raw.index) == "table" then raw.index else {} do
		if Config.SpeciesById[id] then
			index[id] = true
		end
	end
	local settings = Profile.defaultSettings()
	for key in settings do
		if type(raw.settings) == "table" and raw.settings[key] == false then
			settings[key] = false
		end
	end
	return {
		version = VERSION,
		settings = settings,
		gift = cleanGift(raw.gift),
		quests = cleanQuests(raw.quests),
		codes = cleanCodes(raw.codes),
		items = Items.cleanCounts(raw.items),
		trails = Items.cleanTrails(raw.trails),
		trail = if type(raw.trail) == "string" and Items.TrailById[raw.trail] then raw.trail else "",
		stats = cleanStats(raw.stats),
		title = if type(raw.title) == "string" then raw.title else "",
		donated = math.floor(cleanNumber(raw.donated, 0, 2 ^ 50)),
		cash = cleanNumber(raw.cash, 0, math.huge),
		pending = cleanNumber(raw.pending, 0, math.huge),
		rebirths = math.floor(cleanNumber(raw.rebirths, 0, 1000)),
		upgrades = upgrades,
		pets = pets,
		nextPetId = math.max(highestId + 1, math.floor(cleanNumber(raw.nextPetId, 1, 2 ^ 50))),
		index = index,
		receipts = if type(raw.receipts) == "table" then table.clone(raw.receipts) else {},
		lastSeen = cleanNumber(raw.lastSeen, now, now),
	}
end

-- Derived values ---------------------------------------------------------------------------

function Profile.slots(profile: Profile): number
	return math.min(Config.MaxSlots, Config.BaseSlots + profile.rebirths + (profile.upgrades.nest or 0))
end

function Profile.carryCapacity(profile: Profile, bonus: number): number
	return Config.BaseCarry + profile.upgrades.carry + bonus
end

function Profile.walkSpeed(profile: Profile, eggsCarried: number, isThief: boolean): number
	local speed = Config.BaseWalkSpeed + profile.upgrades.speed * Config.SpeedPerLevel
	local slowed = speed * (1 - math.min(0.4, eggsCarried * Config.CarrySlowdownPerEgg))
	return if isThief then slowed * Config.ThiefSpeedMultiplier else slowed
end

function Profile.shieldSeconds(profile: Profile): number
	return Config.ShieldSeconds + (profile.upgrades.shield or 0) * Config.ShieldPerLevel
end

function Profile.luck(profile: Profile): number
	return 1 + profile.upgrades.luck * Config.LuckPerLevel
end

function Profile.petIncome(pet: Pet): number
	if pet.hatchAt then
		return 0
	end
	local mutation = Config.MutationById[pet.mutation or ""]
	return Config.SpeciesById[pet.species].income * (if mutation then mutation.multiplier else 1)
end

function Profile.sellValue(pet: Pet): number
	local mutation = Config.MutationById[pet.mutation or ""]
	local income = Config.SpeciesById[pet.species].income * (if mutation then mutation.multiplier else 1)
	return income * Config.SellSeconds
end

-- How many zones have every one of their dragons in the index.
function Profile.completeZones(index: { [string]: boolean }): number
	local missing: { [number]: boolean } = {}
	for _, species in Config.SpeciesList do
		if not index[species.id] then
			missing[species.zone] = true
		end
	end
	local complete = 0
	for zone in Config.Zones do
		complete += if missing[zone] then 0 else 1
	end
	return complete
end

function Profile.incomePerSecond(profile: Profile, multiplier: number): number
	local total = 0
	for _, pet in profile.pets do
		total += Profile.petIncome(pet)
	end
	local indexBonus = 1 + Profile.completeZones(profile.index) * Config.IndexZoneBonus
	local golden = 1 + (profile.upgrades.gold or 0) * Config.GoldPerLevel
	return total * (1 + profile.rebirths * Config.RebirthBonus) * indexBonus * golden * multiplier
end

function Profile.findPet(profile: Profile, petId: number): Pet?
	for _, pet in profile.pets do
		if pet.id == petId then
			return pet
		end
	end
	return nil
end

function Profile.upgradeCost(kind: string, level: number): number?
	local definition = (Config.Upgrades :: any)[kind]
	if not definition or level >= definition.maxLevel then
		return nil
	end
	if definition.costs then
		return definition.costs[level + 1]
	end
	return math.floor(definition.baseCost * definition.growth ^ level)
end

function Profile.rebirthCost(profile: Profile): number
	return Config.RebirthBaseCost * Config.RebirthCostGrowth ^ profile.rebirths
end

-- Transitions ------------------------------------------------------------------------------

function Profile.addCash(profile: Profile, amount: number): Profile
	return with(profile, { cash = profile.cash + amount })
end

function Profile.addPending(profile: Profile, amount: number): Profile
	return with(profile, { pending = profile.pending + amount })
end

function Profile.accrue(profile: Profile, seconds: number, multiplier: number): Profile
	local income = Profile.incomePerSecond(profile, multiplier)
	if income == 0 then
		return profile
	end
	return with(profile, { pending = profile.pending + income * seconds })
end

function Profile.collect(profile: Profile): (Profile, number)
	local amount = math.floor(profile.pending)
	if amount <= 0 then
		return profile, 0
	end
	return with(profile, { cash = profile.cash + amount, pending = profile.pending - amount }), amount
end

function Profile.applyOffline(profile: Profile, now: number, multiplier: number): (Profile, number)
	local away = math.clamp(now - profile.lastSeen, 0, Config.MaxOfflineSeconds)
	local earned = math.floor(Profile.incomePerSecond(profile, multiplier) * away * Config.OfflineRate)
	return with(profile, { pending = profile.pending + earned, lastSeen = now }), earned
end

function Profile.buyUpgrade(profile: Profile, kind: string): (Profile, boolean)
	local cost = Profile.upgradeCost(kind, profile.upgrades[kind] or 0)
	if not cost or profile.cash < cost then
		return profile, false
	end
	local upgrades = table.clone(profile.upgrades)
	upgrades[kind] += 1
	return with(profile, { cash = profile.cash - cost, upgrades = upgrades }), true
end

function Profile.removePet(profile: Profile, petId: number): Profile
	local pets = {}
	for _, pet in profile.pets do
		if pet.id ~= petId then
			table.insert(pets, pet)
		end
	end
	return with(profile, { pets = pets })
end

function Profile.sellPet(profile: Profile, petId: number): (Profile, number)
	local pet = Profile.findPet(profile, petId)
	if not pet or pet.hatchAt then
		return profile, 0
	end
	local value = Profile.sellValue(pet)
	return Profile.addCash(Profile.removePet(profile, petId), value), value
end

local function weakestPet(profile: Profile, locked: { [number]: boolean }): Pet?
	local weakest: Pet? = nil
	for _, pet in profile.pets do
		if locked[pet.id] then
			continue
		end
		if not weakest or Profile.sellValue(pet) < Profile.sellValue(weakest) then
			weakest = pet
		end
	end
	return weakest
end

export type AddResult = { kind: "added" | "replaced" | "sold", cash: number, sold: Pet? }

-- Adds a pet or egg. A full base keeps the better of the newcomer and the weakest resident and
-- sells the other. `locked` holds residents that must stay, e.g. because they are being stolen.
function Profile.addPet(profile: Profile, incoming: Pet, locked: { [number]: boolean }): (Profile, AddResult)
	local pet: Pet = table.clone(incoming)
	pet.id = profile.nextPetId
	local base = with(profile, { nextPetId = profile.nextPetId + 1 })

	if #profile.pets < Profile.slots(profile) then
		local pets = table.clone(profile.pets)
		table.insert(pets, pet)
		return with(base, { pets = pets }), { kind = "added", cash = 0, sold = nil } :: AddResult
	end

	local weakest = weakestPet(profile, locked)
	if not weakest or Profile.sellValue(weakest) >= Profile.sellValue(pet) then
		local value = Profile.sellValue(pet)
		return Profile.addCash(profile, value), { kind = "sold", cash = value, sold = pet } :: AddResult
	end

	local value = Profile.sellValue(weakest)
	local pets = table.clone(Profile.removePet(profile, weakest.id).pets)
	table.insert(pets, pet)
	return with(base, { pets = pets, cash = profile.cash + value }),
		{ kind = "replaced", cash = value, sold = weakest } :: AddResult
end

-- `roll` is a uniform random number in [0, 1).
function Profile.rollMutation(luck: number, roll: number): string?
	local threshold = 0
	for _, mutation in Config.Mutations do
		threshold += mutation.chance * luck
		if roll < threshold then
			return mutation.id
		end
	end
	return nil
end

function Profile.hatchReady(
	profile: Profile,
	now: number,
	luck: number,
	random: () -> number
): (Profile, { Pet })
	local hatched: { Pet } = {}
	local pets: { Pet } = {}
	local index = table.clone(profile.index)
	for _, pet in profile.pets do
		if pet.hatchAt and pet.hatchAt <= now then
			-- Pets keep the mutation they had, so a stolen egg cannot be re-rolled.
			local mutation = pet.mutation or Profile.rollMutation(luck, random())
			local born: Pet = { id = pet.id, species = pet.species, mutation = mutation, spot = pet.spot }
			index[pet.species] = true
			table.insert(hatched, born)
			table.insert(pets, born)
		else
			table.insert(pets, pet)
		end
	end
	if #hatched == 0 then
		return profile, hatched
	end
	return with(profile, { pets = pets, index = index }), hatched
end

-- One tap on an egg. Returns the same profile when there is nothing to crack.
function Profile.crack(profile: Profile, petId: number, now: number): Profile
	local pet = Profile.findPet(profile, petId)
	if not pet or not pet.hatchAt or pet.hatchAt <= now then
		return profile
	end
	local full = Config.Zones[Config.SpeciesById[pet.species].zone].hatchSeconds
	local cracked: Pet = table.clone(pet)
	cracked.hatchAt = pet.hatchAt - math.max(Config.CrackMinSeconds, full * Config.CrackShare)
	local pets = table.clone(profile.pets)
	pets[table.find(pets, pet) :: number] = cracked
	return with(profile, { pets = pets })
end

-- Makes every egg ready to hatch. The second result is how many there were.
function Profile.warmEggs(profile: Profile, now: number): (Profile, number)
	local pets, warmed = {}, 0
	for _, pet in profile.pets do
		local copy: Pet = table.clone(pet)
		if copy.hatchAt and copy.hatchAt > now then
			copy.hatchAt = now
			warmed += 1
		end
		table.insert(pets, copy)
	end
	return if warmed == 0 then profile else with(profile, { pets = pets }), warmed
end

-- The mutation a dragon gets when it is fused, or nil when it already has the best one.
function Profile.nextMutation(mutationId: string?): string?
	local list = Config.Mutations -- best first
	if not mutationId then
		return list[#list].id
	end
	for index, mutation in list do
		if mutation.id == mutationId then
			return if index > 1 then list[index - 1].id else nil
		end
	end
	return nil
end

export type Fusion = { species: string, mutation: string?, result: string, count: number }

local function fusionKey(species: string, mutation: string?): string
	return species .. "/" .. (mutation or "")
end

-- Groups of at least two equal, hatched dragons, the most valuable first.
function Profile.fusions(profile: Profile, locked: { [number]: boolean }): { Fusion }
	local groups: { [string]: Fusion } = {}
	for _, pet in profile.pets do
		local result = Profile.nextMutation(pet.mutation)
		if pet.hatchAt or locked[pet.id] or not result then
			continue
		end
		local key = fusionKey(pet.species, pet.mutation)
		local known = groups[key]
		groups[key] = {
			species = pet.species,
			mutation = pet.mutation,
			result = result,
			count = if known then known.count + 1 else 1,
		}
	end
	local list: { Fusion } = {}
	for _, group in groups do
		if group.count >= 2 then
			table.insert(list, group)
		end
	end
	table.sort(list, function(a, b)
		local valueA = Profile.sellValue({ id = 0, species = a.species, mutation = a.mutation })
		local valueB = Profile.sellValue({ id = 0, species = b.species, mutation = b.mutation })
		if valueA ~= valueB then
			return valueA > valueB
		end
		return fusionKey(a.species, a.mutation) < fusionKey(b.species, b.mutation)
	end)
	return list
end

function Profile.canFuse(fusions: { Fusion }): boolean
	for _, fusion in fusions do
		if fusion.count >= Config.FusionCount then
			return true
		end
	end
	return false
end

-- Turns equal dragons into one with the next better mutation. `locked` ones stay as they are.
function Profile.fuse(
	profile: Profile,
	species: string,
	mutation: string?,
	locked: { [number]: boolean }
): (Profile, Pet?)
	local result = Profile.nextMutation(mutation)
	if not result then
		return profile, nil
	end
	local used, rest, spot = 0, {}, nil :: Spot?
	for _, pet in profile.pets do
		local isEqual = pet.species == species and pet.mutation == mutation
		if used < Config.FusionCount and isEqual and not pet.hatchAt and not locked[pet.id] then
			used += 1
			spot = spot or pet.spot
		else
			table.insert(rest, pet)
		end
	end
	if used < Config.FusionCount then
		return profile, nil
	end
	-- The new dragon stands where the first of the old ones stood.
	local born: Pet = { id = profile.nextPetId, species = species, mutation = result, spot = spot }
	table.insert(rest, born)
	return with(profile, { pets = rest, nextPetId = profile.nextPetId + 1 }), born
end

function Profile.placePet(profile: Profile, petId: number, spot: Spot): Profile
	local pet = Profile.findPet(profile, petId)
	if not pet then
		return profile
	end
	local moved: Pet = table.clone(pet)
	moved.spot = { x = spot.x, z = spot.z }
	local pets = table.clone(profile.pets)
	pets[table.find(pets, pet) :: number] = moved
	return with(profile, { pets = pets })
end

-- Where the other eggs and dragons stand.
function Profile.takenSpots(profile: Profile, exceptId: number?): { Spot }
	local spots = {}
	for _, pet in profile.pets do
		if pet.spot and pet.id ~= exceptId then
			table.insert(spots, pet.spot)
		end
	end
	return spots
end

function Profile.count(profile: Profile, stat: string, amount: number): Profile
	local stats = table.clone(profile.stats)
	stats[stat] = (stats[stat] or 0) + amount
	return with(profile, { stats = stats })
end

function Profile.setTitle(profile: Profile, title: string): Profile
	return with(profile, { title = title })
end

function Profile.addDonation(profile: Profile, robux: number): Profile
	return with(profile, { donated = profile.donated + robux })
end

function Profile.setSetting(profile: Profile, key: string, enabled: boolean): Profile
	if profile.settings[key] == nil then
		return profile
	end
	local settings = table.clone(profile.settings)
	settings[key] = enabled
	return with(profile, { settings = settings })
end

function Profile.discover(profile: Profile, speciesId: string): Profile
	if profile.index[speciesId] then
		return profile
	end
	local index = table.clone(profile.index)
	index[speciesId] = true
	return with(profile, { index = index })
end

-- Dragons, the index and receipts survive; cash and upgrades start over.
function Profile.rebirth(profile: Profile): (Profile, boolean)
	if profile.cash < Profile.rebirthCost(profile) then
		return profile, false
	end
	return with(profile, {
		cash = 0,
		pending = 0,
		rebirths = profile.rebirths + 1,
		-- The nests stay: the dragons in them stay too.
		upgrades = Profile.startingUpgrades(profile),
	}),
		true
end

function Profile.hasReceipt(profile: Profile, receiptId: string): boolean
	return table.find(profile.receipts, receiptId) ~= nil
end

function Profile.recordReceipt(profile: Profile, receiptId: string): Profile
	local receipts = table.clone(profile.receipts)
	table.insert(receipts, receiptId)
	while #receipts > MAX_RECEIPTS do
		table.remove(receipts, 1)
	end
	return with(profile, { receipts = receipts })
end

function Profile.friendMultiplier(friends: number): number
	return 1 + math.min(Config.MaxFriendBonus, friends * Config.FriendBonus)
end

return Profile
