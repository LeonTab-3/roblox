local Harness = require("./harness")
local process = require("@lune/process")
local game = Harness.open(process.args[1])
local ctx = Harness.newContext()
local Config = ctx.require(game.ReplicatedStorage.Shared.Config)
local Rules = ctx.require(game.ReplicatedStorage.Shared.Rules)
for _, w in Config.Weapons do
	for _, case in { { 0, {} }, { Config.UpgradeLevels, {} }, { Config.UpgradeLevels, { damage = 5, mag = 3, reload = 3, head = 3 } } } do
		local L, perks = case[1], case[2]
		local lv = { damage = L, rate = L, reload = L, mag = L }
		local s = Rules.stats(w.id, lv, perks)
		local dps = s.damage * w.pellets * s.mag / (s.mag / s.rate + s.reload)
		print(w.id, L, if next(perks) then "perks" else "", math.floor(dps))
	end
end
