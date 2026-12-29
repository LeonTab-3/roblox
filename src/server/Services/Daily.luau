--!strict
-- Counts quest progress and pays out quests and daily gifts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Rewards = require(ReplicatedStorage.Shared.Rewards)

local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local Daily = {}

-- Call when a player did something a quest may be counting.
function Daily.track(player: Player, questId: string, amount: number)
	local session = PlayerData.get(player)
	if not session then
		return
	end
	local profile, finished = Rewards.advanceQuest(session.profile, questId, amount)
	PlayerData.set(session, profile)
	if finished then
		local quest = (Config.Quests :: any)[questId]
		Net.notify(player, `Quest done: {string.format(quest.text, quest.goal)}! Open Daily`, "epic", "chime")
	end
end

function Daily.claimGift(player: Player, session: PlayerData.Session)
	local profile, amount = Rewards.claimGift(session.profile, os.time(), PlayerData.multiplier(session))
	if amount > 0 then
		PlayerData.set(session, profile)
		Net.notify(player, `Day {profile.gift.streak} gift: +{Format.cash(amount)}`, "good", "victory")
	end
end

function Daily.claimQuest(player: Player, session: PlayerData.Session, questId: string)
	local profile, amount = Rewards.claimQuest(session.profile, questId, PlayerData.multiplier(session))
	if amount > 0 then
		PlayerData.set(session, profile)
		Net.notify(player, `Quest reward: +{Format.cash(amount)}`, "good", "collect")
	end
end

-- Hands out new quests on joining and when the day changes.
function Daily.step()
	for player, session in PlayerData.all() do
		PlayerData.set(session, Rewards.refreshQuests(session.profile, player.UserId, os.time()))
	end
end

return Daily
