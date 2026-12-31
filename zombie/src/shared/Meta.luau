--!strict
-- Everything that stays between runs: battle pass, permanent shop, Robux items.
local Meta = {}

Meta.Season = 1
Meta.SeasonName = "Saison 1: Schwarzer Regen"
Meta.XpPerTier = 600
Meta.Tiers = 30

export type Reward = { kind: string, amount: number?, skin: string? }
export type Record = {
	best: number,
	tags: number,
	kills: number,
	wins: number,
	xp: number,
	season: number,
	premium: boolean,
	free: { [string]: boolean },
	paid: { [string]: boolean },
	skins: { [string]: boolean },
	skin: string,
	upgrades: { [string]: number },
	receipts: { string },
	daily: number,
	streak: number,
}

Meta.Skins = {
	{ id = "standard", name = "Standard", price = 0, color = Color3.fromRGB(74, 77, 84), neon = false },
	{ id = "desert", name = "Wüstensand", price = 150, color = Color3.fromRGB(176, 148, 104), neon = false },
	{ id = "forest", name = "Waldtarn", price = 150, color = Color3.fromRGB(74, 98, 60), neon = false },
	{ id = "crimson", name = "Blutrot", price = 400, color = Color3.fromRGB(150, 24, 28), neon = false },
	{ id = "gold", name = "Gold", price = 1500, color = Color3.fromRGB(255, 196, 60), neon = false },
	{ id = "toxic", name = "Toxisch", price = -1, color = Color3.fromRGB(120, 255, 70), neon = true }, -- pass only
	{ id = "plasma", name = "Plasma", price = -1, color = Color3.fromRGB(90, 200, 255), neon = true },
	{ id = "inferno", name = "Inferno", price = -1, color = Color3.fromRGB(255, 96, 30), neon = true },
}

-- Permanent upgrades bought with dog tags.
Meta.Upgrades = {
	{ id = "cash", name = "Startkapital", text = "+150 $ zu Beginn", max = 5, price = 80 },
	{ id = "health", name = "Kondition", text = "+10 maximale HP", max = 5, price = 100 },
	{ id = "damage", name = "Waffentraining", text = "+4% Schaden", max = 5, price = 140 },
	{ id = "revive", name = "Ersthelfer", text = "20% schneller wiederbeleben", max = 3, price = 120 },
	{ id = "smg", name = "Start mit Vektor MP", text = "Jede Runde mit MP beginnen", max = 1, price = 900 },
}

-- One present a day; seven days in a row lead to the big one.
Meta.Daily = { 50, 75, 100, 150, 200, 300, 500 }

-- Which day of the streak can be claimed today (day = os.time() // 86400), or nil.
function Meta.dailyDay(record: any, day: number): number?
	if record.daily == day then
		return nil
	end
	return if record.daily == day - 1 then record.streak % #Meta.Daily + 1 else 1
end

function Meta.claimDaily(record: any, day: number): number?
	local streak = Meta.dailyDay(record, day)
	if not streak then
		return nil
	end
	record.daily, record.streak = day, streak
	record.tags += Meta.Daily[streak]
	return Meta.Daily[streak]
end

-- Robux items (0 would mean not on sale).
Meta.PremiumPass = 2136050794
Meta.Products = {
	{ key = "tags500", id = 3757250533, name = "500 Hundemarken", price = 49, tags = 500 },
	{ key = "tags1500", id = 3757250549, name = "1.500 Hundemarken", price = 129, tags = 1500 },
	{ key = "tags5000", id = 3757250570, name = "5.000 Hundemarken", price = 379, tags = 5000 },
	{ key = "revive", id = 3757250589, name = "Sofort wiederbeleben", price = 25, tags = 0 },
}

function Meta.fresh(): Record
	return { best = 0, tags = 0, kills = 0, wins = 0, xp = 0, season = Meta.Season, premium = false, free = {}, paid = {}, skins = { standard = true }, skin = "standard", upgrades = {}, receipts = {}, daily = 0, streak = 0 }
end

-- Reads a save of any age without trusting its shape.
function Meta.restore(saved: any): Record
	local record = Meta.fresh()
	if type(saved) ~= "table" then
		return record
	end
	for key, default in record :: any do
		if type(saved[key]) == type(default) then
			(record :: any)[key] = saved[key]
		end
	end
	if record.season ~= Meta.Season then
		record.season, record.xp, record.free, record.paid, record.premium = Meta.Season, 0, {}, {}, false
	end
	record.skins.standard = true
	return record
end

function Meta.tier(xp: number): number
	return math.min(Meta.Tiers, xp // Meta.XpPerTier)
end

function Meta.reward(tier: number, premium: boolean): Reward
	if premium then
		local skins = { [5] = "toxic", [15] = "plasma", [30] = "inferno" }
		if skins[tier] then
			return { kind = "skin", skin = skins[tier] }
		end
		return { kind = "tags", amount = 60 + tier * 6 }
	end
	if tier == 10 then
		return { kind = "skin", skin = "desert" }
	elseif tier == 20 then
		return { kind = "skin", skin = "crimson" }
	end
	return { kind = "tags", amount = 20 + tier * 3 }
end

function Meta.claim(record: Record, tier: number, premium: boolean): boolean
	if tier % 1 ~= 0 or tier < 1 or tier > Meta.tier(record.xp) or (premium and not record.premium) then
		return false
	end
	local claimed = if premium then record.paid else record.free
	local key = "t" .. tier
	if claimed[key] then
		return false
	end
	claimed[key] = true
	local reward = Meta.reward(tier, premium)
	if reward.kind == "skin" then
		local skin = reward.skin :: string
		if record.skins[skin] then
			record.tags += 200
		end
		record.skins[skin] = true
	else
		record.tags += reward.amount :: number
	end
	return true
end

function Meta.upgradePrice(record: Record, id: string): number?
	for _, upgrade in Meta.Upgrades do
		if upgrade.id == id then
			local level = record.upgrades[id] or 0
			return if level < upgrade.max then upgrade.price * (level + 1) else nil
		end
	end
	return nil
end

-- Buys an upgrade or a skin with dog tags; equips an owned skin.
function Meta.buy(record: Record, id: string): boolean
	local price = Meta.upgradePrice(record, id)
	if price then
		if record.tags < price then
			return false
		end
		record.tags -= price
		record.upgrades[id] = (record.upgrades[id] or 0) + 1
		return true
	end
	for _, skin in Meta.Skins do
		if skin.id == id then
			if not record.skins[id] then
				if skin.price < 0 or record.tags < skin.price then
					return false
				end
				record.tags -= skin.price
				record.skins[id] = true
			end
			record.skin = id
			return true
		end
	end
	return false
end

return Meta
