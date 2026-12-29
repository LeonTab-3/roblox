--!strict
-- Titles worn over the head. Each one is earned and gives a small bonus.
-- The staff titles are not listed here on purpose: they live on the server only.

export type Bonus = { cash: number?, luck: number?, speed: number? }
export type Title = {
	id: string,
	name: string,
	color: Color3,
	bonus: Bonus,
	goal: string, -- how to get it
	stat: string?, -- which number has to reach `need`
	need: number?,
	pass: string?,
}

local rgb = Color3.fromRGB

local Titles = {}

local function title(id: string, name: string, color: Color3, bonus: Bonus, goal: string, stat: string?, need: number?): Title
	return { id = id, name = name, color = color, bonus = bonus, goal = goal, stat = stat, need = need }
end

Titles.List = {
	title("newbie", "Newbie", rgb(200, 205, 215), {}, "Everyone starts here"),
	title("runner", "Egg Runner", rgb(150, 220, 120), { speed = 0.05 }, "Bring home 25 eggs", "delivered", 25),
	title("collector", "Collector", rgb(120, 210, 230), { cash = 0.05 }, "Find 8 different animals", "found", 8),
	title("nestkeeper", "Nest Keeper", rgb(255, 190, 120), { luck = 0.1 }, "Hatch 60 eggs", "hatched", 60),
	title("sneaky", "Sneaky Thief", rgb(190, 130, 255), { speed = 0.08 }, "Steal 5 dragons", "stolen", 5),
	title("lucky", "Lucky One", rgb(110, 235, 130), { luck = 0.4 }, "Hatch 15 mutated animals", "mutated", 15),
	title("tamer", "Dragon Tamer", rgb(90, 170, 255), { luck = 0.2, cash = 0.05 }, "Find 20 different animals", "found", 20),
	title("tycoon", "Tycoon", rgb(255, 200, 70), { cash = 0.15 }, "Earn $25K per second", "income", 25000),
	title("reborn", "Reborn", rgb(255, 120, 90), { cash = 0.1, speed = 0.04 }, "Rebirth once", "rebirths", 1),
	title("immortal", "Immortal", rgb(255, 90, 170), { cash = 0.25, luck = 0.25 }, "Rebirth 5 times", "rebirths", 5),
	title("master", "Dragon Master", rgb(255, 80, 90), { cash = 0.25, luck = 0.5 }, "Find 40 different animals", "found", 40),
	title("supporter", "Supporter", rgb(255, 150, 200), { cash = 0.1 }, "Donate 10 Robux", "donated", 10),
	title("legend", "Legend Donor", rgb(255, 215, 90), { cash = 0.25, luck = 0.5 }, "Donate 1000 Robux", "donated", 1000),
	{ id = "vip", name = "VIP", color = rgb(255, 208, 60), bonus = { cash = 0.1 }, goal = "Own the VIP pass", pass = "vip" },
} :: { Title }

-- `values` holds the numbers titles ask for.
function Titles.isUnlocked(entry: Title, values: { [string]: number }, passes: { [string]: boolean }): boolean
	if entry.pass then
		return passes[entry.pass] == true
	end
	return not entry.stat or (values[entry.stat] or 0) >= (entry.need :: number)
end

function Titles.describe(bonus: Bonus): string
	local parts = {}
	for _, kind in { "cash", "luck", "speed" } do
		local amount = (bonus :: any)[kind]
		if amount then
			table.insert(parts, `+{math.floor(amount * 100 + 0.5)}% {kind}`)
		end
	end
	return if #parts == 0 then "No bonus" else table.concat(parts, "  ")
end

return Titles
