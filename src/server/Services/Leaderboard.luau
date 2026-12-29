--!strict
-- The board in the hub with the ten best earners of all servers.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Profile = require(ReplicatedStorage.Shared.Profile)

local PlayerData = require(script.Parent.PlayerData)

local STORE_NAME = "TopIncome_v1"
local MAX_STORED = 2 ^ 53 -- larger whole numbers lose digits

local Leaderboard = {}

local store: OrderedDataStore? = nil
local rows: { TextLabel } = {}
local names: { [number]: string } = {}
local written: { [Player]: number } = {}
local isBusy = false

do
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[Leaderboard] unavailable:", result)
	end
end

-- Bought passes do not count, so the board stays fair.
local function scoreOf(session: PlayerData.Session): number
	return math.floor(math.min(MAX_STORED, Profile.incomePerSecond(session.profile, 1)))
end

local function submit(player: Player, session: PlayerData.Session)
	local score = scoreOf(session)
	if not session.persistent or score <= 0 or written[player] == score then
		return
	end
	local ok, message = pcall(function()
		(store :: OrderedDataStore):SetAsync(tostring(player.UserId), score)
	end)
	if not ok then
		warn(`[Leaderboard] Saving {player.UserId} failed: {message}`)
	elseif player.Parent then -- may have left while this was saving
		written[player] = score
	end
end

local function nameOf(userId: number): string
	local known = names[userId]
	if known then
		return known
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if not ok then
		return "???" -- not remembered, so the next refresh tries again
	end
	names[userId] = name
	return name
end

local function show()
	local ok, page = pcall(function()
		return (store :: OrderedDataStore):GetSortedAsync(false, #rows):GetCurrentPage()
	end)
	if not ok then
		warn(`[Leaderboard] Loading failed: {page}`)
		return
	end
	for place, label in rows do
		local entry = page[place]
		label.Text = if entry
			then `{place}. {nameOf(tonumber(entry.key) :: number)}   {Format.cash(entry.value)}/s`
			else `{place}. ...`
	end
end

-- Yields.
function Leaderboard.refresh()
	if not store or isBusy then
		return
	end
	isBusy = true
	local ok, message = pcall(function()
		for player, session in table.clone(PlayerData.all()) do
			submit(player, session)
		end
		show()
	end)
	isBusy = false -- also after an error, or the board would never change again
	if not ok then
		warn(`[Leaderboard] Refreshing failed: {message}`)
	end
end

function Leaderboard.forget(player: Player)
	written[player] = nil
end

function Leaderboard.start(labels: { TextLabel })
	rows = labels
	task.spawn(Leaderboard.refresh)
end

return Leaderboard
