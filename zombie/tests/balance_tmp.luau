local Harness = require("./harness")
local process = require("@lune/process")
local game = Harness.open(process.args[1])
local ctx = Harness.newContext()
local Config = ctx.require(game.ReplicatedStorage.Shared.Config)
local Rules = ctx.require(game.ReplicatedStorage.Shared.Rules)
local seed = Random and nil
local n = 0
local function rnd() n = (n * 1103515245 + 12345) % 2147483648 return n / 2147483648 end
for _, difficulty in { 1, 3 } do
	local cash = 0
	print("difficulty " .. difficulty)
	print("wave count  totalHP   cashEarned  seconds@best-gun(dps)")
	local owned, levels = { "pistol" }, {}
	for wave = 1, 100 do
		local list = Rules.composition(wave, 1, rnd)
		local hp, earn = 0, 0
		for _, id in list do
			hp += Rules.zombieHealth(id, wave, 1, difficulty)
			earn += Config.ZombieById[id].cash * (Config.DropSpread[1] + Config.DropSpread[2]) / 2 * (1 + Config.JackpotChance * (Config.JackpotFactor - 1)) * Config.Difficulties[difficulty].cash
		end
		cash += earn + 60 + wave * 6
		-- greedy: buy the better gun, then upgrade its damage and rate
		local function dps(id, lv)
			local s = Rules.stats(id, lv, {})
			local w = Config.WeaponById[id]
			return s.damage * w.pellets * (if w.pellets > 1 then 0.6 else 1) * s.mag / (s.mag / s.rate + s.reload)
		end
		local best = owned[#owned]
		for _, id in { "smg", "rifle", "lmg", "sniper" } do
			local price = Config.WeaponById[id].price
			if not table.find(owned, id) and cash >= price and dps(id, {}) > dps(best, levels[best] or {}) then
				cash -= price table.insert(owned, id) best = id
			end
		end
		levels[best] = levels[best] or {}
		for _ = 1, 20 do
			local bought = false
			for _, stat in { "damage", "rate", "reload", "mag" } do
				local price = Rules.upgradePrice(best, stat, levels[best][stat] or 0)
				if price and cash >= price + (if best == "pistol" or best == "smg" then 1500 else 0) then
					cash -= price levels[best][stat] = (levels[best][stat] or 0) + 1 bought = true
				end
			end
			if not bought then break end
		end
		if wave % 10 == 0 or wave == 1 or wave == 5 then
			print(string.format("%3d %5d %9d %9d %8d   %s (%d dps)", wave, #list, hp, earn, hp / dps(best, levels[best]), best, dps(best, levels[best])))
		end
	end
	print("money left after 100: " .. math.floor(cash))
end
