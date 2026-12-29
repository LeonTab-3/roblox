--!strict
-- The one place where the dragon kills somebody, whatever it did.

local Net = require(script.Parent.Parent.Net)
local Boosts = require(script.Parent.Boosts)
local Carry = require(script.Parent.Carry)

local Danger = {}

function Danger.strike(player: Player, message: string)
	local root = Carry.root(player)
	if not root then
		return
	end
	if Boosts.absorb(player) then
		return
	end
	local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid") :: Humanoid
	Carry.dropAll(player)
	humanoid.Health = 0
	Net.notify(player, message, "bad", "burn")
end

return Danger
