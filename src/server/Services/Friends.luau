--!strict
-- Playing with friends pays: every friend on the same server adds to your income.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local Friends = {}

local known: { [Player]: { [Player]: boolean } } = {}

local function areFriends(player: Player, other: Player): boolean
	-- Fails when Roblox has trouble or one of them just left. Then there simply is no bonus.
	local ok, result = pcall(function()
		return player:IsFriendsWithAsync(other.UserId)
	end)
	if not ok then
		warn(`Could not check whether {player.UserId} and {other.UserId} are friends: {result}`)
	end
	return ok and result == true
end

local function refresh(player: Player)
	local session = PlayerData.get(player)
	if not session then
		return
	end
	local count = 0
	for _ in known[player] or {} do
		count += 1
	end
	session.friends = count
	session.dirty = true
end

local function link(player: Player, friend: Player)
	known[player] = known[player] or {}
	known[player][friend] = true
	refresh(player)
	local percent = math.floor(Config.FriendBonus * 100 + 0.5)
	Net.notify(player, `Your friend {friend.DisplayName} is here: +{percent}% cash!`, "epic")
end

function Friends.join(player: Player)
	for _, other in Players:GetPlayers() do
		if other ~= player and areFriends(player, other) then
			-- The check takes a moment, so both have to be here still.
			if PlayerData.get(player) and PlayerData.get(other) then
				link(player, other)
				link(other, player)
			end
		end
	end
end

function Friends.forget(player: Player)
	known[player] = nil
	for other, friends in known do
		if friends[player] then
			friends[player] = nil
			refresh(other)
		end
	end
end

return Friends
