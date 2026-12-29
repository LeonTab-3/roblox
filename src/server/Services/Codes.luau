--!strict
-- Gift codes for the community. Kept on the server, so nobody can read them out of the game.
-- Every player can use each code once. Pays `seconds` of income, but at least `minimum`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Rewards = require(ReplicatedStorage.Shared.Rewards)

local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local CODES: { [string]: { seconds: number, minimum: number } } = {
	RELEASE = { seconds = 300, minimum = 500 },
	SHHH = { seconds = 300, minimum = 500 },
}
local MAX_LENGTH = 20

local Codes = {}

function Codes.redeem(player: Player, session: PlayerData.Session, input: string)
	if #input > MAX_LENGTH then
		Net.notify(player, "That code does not exist.", "bad")
		return
	end
	local code = string.upper((string.gsub(input, "%s", "")))
	local payout = CODES[code]
	if not payout then
		Net.notify(player, "That code does not exist.", "bad")
		return
	end
	local profile, amount = Rewards.redeemCode(session.profile, code, payout, PlayerData.multiplier(session))
	if amount == 0 then
		Net.notify(player, "You already used this code.", "bad")
		return
	end
	PlayerData.set(session, profile)
	Net.notify(player, `Code redeemed: +{Format.cash(amount)}`, "epic", "victory")
end

return Codes
