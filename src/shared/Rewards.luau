--!strict
-- The daily gift and the daily quests. Pure functions like in Profile: they return a new
-- profile and leave the one passed in alone.

local Config = require(script.Parent.Config)
local Profile = require(script.Parent.Profile)

type Payout = { seconds: number, minimum: number }

local DAY_SECONDS = 86400

local Rewards = {}

local function with(profile: Profile.Profile, changes: { [string]: any }): Profile.Profile
	local copy: any = table.clone(profile)
	for key, value in changes do
		copy[key] = value
	end
	return copy
end

function Rewards.dayOf(now: number): number
	return math.floor(now / DAY_SECONDS)
end

function Rewards.secondsUntilTomorrow(now: number): number
	return DAY_SECONDS - now % DAY_SECONDS
end

function Rewards.amount(payout: Payout, income: number): number
	return math.max(payout.minimum, math.floor(income * payout.seconds))
end

-- Gift -------------------------------------------------------------------------------------

-- Which of the seven gifts a streak is on.
function Rewards.giftDay(streak: number): number
	return (streak - 1) % #Config.Gifts + 1
end

function Rewards.canClaimGift(gift: { day: number, streak: number }, now: number): boolean
	return Rewards.dayOf(now) > gift.day
end

-- The streak after claiming today. Missing a day starts over.
function Rewards.nextStreak(gift: { day: number, streak: number }, now: number): number
	return if gift.day == Rewards.dayOf(now) - 1 then gift.streak + 1 else 1
end

function Rewards.claimGift(profile: Profile.Profile, now: number, multiplier: number): (Profile.Profile, number)
	if not Rewards.canClaimGift(profile.gift, now) then
		return profile, 0
	end
	local streak = Rewards.nextStreak(profile.gift, now)
	local payout = Config.Gifts[Rewards.giftDay(streak)]
	local amount = Rewards.amount(payout, Profile.incomePerSecond(profile, multiplier))
	return with(profile, {
		cash = profile.cash + amount,
		gift = { day = Rewards.dayOf(now), streak = streak },
	}),
		amount
end

-- Quests -----------------------------------------------------------------------------------

-- Hands out today's quests. The same player always gets the same ones on the same day.
function Rewards.refreshQuests(profile: Profile.Profile, userId: number, now: number): Profile.Profile
	local today = Rewards.dayOf(now)
	if profile.quests.day == today then
		return profile
	end
	local list: { Profile.Quest } = {}
	for offset = 0, Config.QuestsPerDay - 1 do
		local index = (userId + today * 2 + offset) % #Config.QuestOrder + 1
		table.insert(list, { id = Config.QuestOrder[index], progress = 0, claimed = false })
	end
	return with(profile, { quests = { day = today, list = list } })
end

local function replaceQuest(profile: Profile.Profile, index: number, quest: Profile.Quest): Profile.Profile
	local list = table.clone(profile.quests.list)
	list[index] = quest
	return with(profile, { quests = { day = profile.quests.day, list = list } })
end

local function findQuest(profile: Profile.Profile, id: string): (number?, Profile.Quest?)
	for index, quest in profile.quests.list do
		if quest.id == id then
			return index, quest
		end
	end
	return nil, nil
end

function Rewards.isDone(quest: Profile.Quest): boolean
	return quest.progress >= (Config.Quests :: any)[quest.id].goal
end

-- The second result is true for the step that finished the quest.
function Rewards.advanceQuest(profile: Profile.Profile, id: string, amount: number): (Profile.Profile, boolean)
	local index, quest = findQuest(profile, id)
	if not index or not quest or Rewards.isDone(quest) then
		return profile, false
	end
	local goal = (Config.Quests :: any)[id].goal
	local moved: Profile.Quest = {
		id = id,
		progress = math.min(goal, quest.progress + amount),
		claimed = false,
	}
	return replaceQuest(profile, index, moved), Rewards.isDone(moved)
end

function Rewards.claimQuest(profile: Profile.Profile, id: string, multiplier: number): (Profile.Profile, number)
	local index, quest = findQuest(profile, id)
	if not index or not quest or quest.claimed or not Rewards.isDone(quest) then
		return profile, 0
	end
	local amount = Rewards.amount(Config.QuestReward, Profile.incomePerSecond(profile, multiplier))
	local paid = with(profile, { cash = profile.cash + amount })
	return replaceQuest(paid, index, { id = id, progress = quest.progress, claimed = true }), amount
end

-- Every code pays once per player.
function Rewards.redeemCode(
	profile: Profile.Profile,
	code: string,
	payout: Payout,
	multiplier: number
): (Profile.Profile, number)
	if profile.codes[code] then
		return profile, 0
	end
	local amount = Rewards.amount(payout, Profile.incomePerSecond(profile, multiplier))
	local codes = table.clone(profile.codes)
	codes[code] = true
	return with(profile, { cash = profile.cash + amount, codes = codes }), amount
end

-- Whether anything is waiting to be picked up, for the badge on the button.
function Rewards.hasClaim(gift: { day: number, streak: number }, quests: { Profile.Quest }, now: number): boolean
	if Rewards.canClaimGift(gift, now) then
		return true
	end
	for _, quest in quests do
		if not quest.claimed and Rewards.isDone(quest) then
			return true
		end
	end
	return false
end

return Rewards
