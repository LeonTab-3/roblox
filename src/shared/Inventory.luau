--!strict
-- Buying, using and wearing things from the shop. Pure like Profile: every function returns a new
-- profile, or the same one when nothing happened.

local Items = require(script.Parent.Items)
local Profile = require(script.Parent.Profile)

type Profile = Profile.Profile

local Inventory = {}

local function with(profile: Profile, changes: { [string]: any }): Profile
	local copy: any = table.clone(profile)
	for key, value in changes do
		copy[key] = value
	end
	return copy
end

local function withCount(profile: Profile, id: string, change: number): Profile
	local items = table.clone(profile.items)
	local count = (items[id] or 0) + change
	items[id] = if count > 0 then count else nil :: any
	return with(profile, { items = items })
end

function Inventory.count(profile: Profile, id: string): number
	return profile.items[id] or 0
end

-- The second result is what happened: "ok", "full", "poor" or "unknown".
function Inventory.buy(profile: Profile, id: string, income: number): (Profile, string)
	local item = Items.ById[id]
	if not item then
		return profile, "unknown"
	elseif Inventory.count(profile, id) >= Items.MaxStack then
		return profile, "full"
	end
	local price = Items.price(item, income)
	if profile.cash < price then
		return profile, "poor"
	end
	return withCount(Profile.addCash(profile, -price), id, 1), "ok"
end

function Inventory.take(profile: Profile, id: string): (Profile, boolean)
	if Inventory.count(profile, id) < 1 then
		return profile, false
	end
	return withCount(profile, id, -1), true
end

-- For bought packs, so there is no upper limit here.
function Inventory.grant(profile: Profile, counts: { [string]: number }): Profile
	local result = profile
	for id, count in counts do
		result = withCount(result, id, count)
	end
	return result
end

function Inventory.ownsTrail(profile: Profile, passes: { [string]: boolean }, id: string): boolean
	local trail = Items.TrailById[id]
	if not trail then
		return false
	end
	return if trail.pass then passes[trail.pass] == true else profile.trails[id] == true
end

-- A bought trail is put on right away.
function Inventory.buyTrail(profile: Profile, id: string): (Profile, string)
	local trail = Items.TrailById[id]
	if not trail or not trail.cost or profile.trails[id] then
		return profile, "unknown"
	elseif profile.cash < trail.cost then
		return profile, "poor"
	end
	local trails = table.clone(profile.trails)
	trails[id] = true
	return with(profile, { cash = profile.cash - trail.cost, trails = trails, trail = id }), "ok"
end

-- Wears a trail, or takes it off when it is already worn.
function Inventory.wearTrail(profile: Profile, passes: { [string]: boolean }, id: string): Profile
	if not Inventory.ownsTrail(profile, passes, id) then
		return profile
	end
	return with(profile, { trail = if profile.trail == id then "" else id })
end

return Inventory
