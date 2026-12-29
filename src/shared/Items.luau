--!strict
-- Everything the shop sells for in-game cash: helpers that are used up and trails that stay.
-- Ids are written to save data, so never rename them.

export type Item = {
	id: string,
	name: string,
	detail: string,
	icon: string,
	color: Color3,
	incomeSeconds: number, -- the price is this many seconds of income, but at least `minimum`
	minimum: number,
	seconds: number?, -- how long it works; without it the effect is instant
	isPassive: boolean?, -- works by itself and has no button
}
export type Trail = { id: string, name: string, colors: { Color3 }, cost: number?, pass: string? }

local rgb = Color3.fromRGB

local Items = {}

Items.MaxStack = 9 -- cash cannot buy more of one kind than this
Items.DashSpeed = 1.35
Items.QuietNoise = 0.4

Items.List = {
	{
		id = "shield",
		name = "Fire Shield",
		detail = "Saves you from one deadly hit",
		icon = "shield",
		color = rgb(255, 150, 52),
		incomeSeconds = 90,
		minimum = 150,
		isPassive = true,
	},
	{
		id = "dash",
		name = "Dash Potion",
		detail = "35% faster for 45 seconds",
		icon = "potion",
		color = rgb(72, 176, 255),
		incomeSeconds = 45,
		minimum = 60,
		seconds = 45,
	},
	{
		id = "quiet",
		name = "Sneaky Socks",
		detail = "60% less noise for 90 seconds",
		icon = "boot",
		color = rgb(172, 120, 255),
		incomeSeconds = 45,
		minimum = 60,
		seconds = 90,
	},
	{
		id = "warmer",
		name = "Egg Warmer",
		detail = "Hatches every egg in your base now",
		icon = "egg",
		color = rgb(255, 112, 178),
		incomeSeconds = 60,
		minimum = 100,
	},
	{
		id = "feather",
		name = "Home Feather",
		detail = "Flies you and your eggs home",
		icon = "feather",
		color = rgb(98, 210, 72),
		incomeSeconds = 240,
		minimum = 600,
	},
} :: { Item }

Items.Trails = {
	{ id = "leaf", name = "Leaf Trail", colors = { rgb(140, 230, 90), rgb(60, 160, 70) }, cost = 2500 },
	{ id = "ember", name = "Ember Trail", colors = { rgb(255, 200, 80), rgb(255, 70, 30) }, cost = 75000 },
	{ id = "frost", name = "Frost Trail", colors = { rgb(255, 255, 255), rgb(90, 180, 255) }, cost = 2000000 },
	{ id = "storm", name = "Storm Trail", colors = { rgb(255, 244, 120), rgb(90, 100, 220) }, cost = 60000000 },
	{ id = "void", name = "Void Trail", colors = { rgb(226, 110, 255), rgb(50, 20, 90) }, cost = 2e9 },
	{
		id = "rainbow",
		name = "Rainbow Trail",
		colors = { rgb(255, 90, 90), rgb(255, 214, 80), rgb(96, 220, 110), rgb(80, 170, 255), rgb(190, 110, 255) },
		cost = 1e11,
	},
	{ id = "vip", name = "VIP Trail", colors = { rgb(255, 250, 214), rgb(255, 190, 30) }, pass = "vip" },
} :: { Trail }

Items.ById = {} :: { [string]: Item }
for _, item in Items.List do
	Items.ById[item.id] = item
end
Items.TrailById = {} :: { [string]: Trail }
for _, trail in Items.Trails do
	Items.TrailById[trail.id] = trail
end

function Items.price(item: Item, income: number): number
	return math.max(item.minimum, math.floor(income * item.incomeSeconds))
end

-- Turns saved counts into valid ones. Unknown ids are dropped.
function Items.cleanCounts(raw: any): { [string]: number }
	local counts: { [string]: number } = {}
	for id, count in if type(raw) == "table" then raw else {} do
		if Items.ById[id] and type(count) == "number" and count >= 1 and count < 1e6 then
			counts[id] = math.floor(count)
		end
	end
	return counts
end

function Items.cleanTrails(raw: any): { [string]: boolean }
	local owned: { [string]: boolean } = {}
	for id, isOwned in if type(raw) == "table" then raw else {} do
		if Items.TrailById[id] and isOwned == true then
			owned[id] = true
		end
	end
	return owned
end

return Items
