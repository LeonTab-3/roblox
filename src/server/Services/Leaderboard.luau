--!strict
-- The two boards in the hub: the best earners and the biggest donors of all servers.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Profile = require(ReplicatedStorage.Shared.Profile)

local PlayerData = require(script.Parent.PlayerData)

local STORE_NAME = "TopIncome_v1"
local DONOR_STORE_NAME = "TopDonors_v1"
local MAX_STORED = 2 ^ 53 -- larger whole numbers lose digits

local Leaderboard = {}

export type Row = { name: TextLabel, value: TextLabel }

local function open(name: string): OrderedDataStore?
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(name)
	end)
	if not ok then
		warn(`[Leaderboard] {name} unavailable: {result}`)
		return nil
	end
	return result
end

local store = open(STORE_NAME)
local donorStore = open(DONOR_STORE_NAME)
local rows: { Row } = {}
local donorRows: { Row } = {}
local names: { [number]: string } = {}
local written: { [Player]: number } = {}
local isBusy = false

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

local function show(from: OrderedDataStore, into: { Row }, format: (number) -> string)
	local ok, page = pcall(function()
		return from:GetSortedAsync(false, #into):GetCurrentPage()
	end)
	if not ok then
		warn(`[Leaderboard] Loading failed: {page}`)
		return
	end
	for place, row in into do
		local entry = page[place]
		row.name.Text = if entry then `{place}. {nameOf(tonumber(entry.key) :: number)}` else `{place}. ...`
		row.value.Text = if entry then format(entry.value) else ""
	end
end

local function income(value: number): string
	return Format.cash(value) .. "/s"
end

local function robux(value: number): string
	return `{utf8.char(0xE002)} {value}`
end

-- The total is stored in the profile, so writing it again never counts a gift twice. Yields.
function Leaderboard.submitDonor(player: Player)
	local session = PlayerData.get(player)
	if not donorStore or not session or not session.persistent or session.profile.donated <= 0 then
		return
	end
	local ok, message = pcall(function()
		(donorStore :: OrderedDataStore):SetAsync(tostring(player.UserId), session.profile.donated)
	end)
	if not ok then
		warn(`[Leaderboard] Saving donor {player.UserId} failed: {message}`)
		return
	end
	show(donorStore :: OrderedDataStore, donorRows, robux)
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
		show(store :: OrderedDataStore, rows, income)
		if donorStore then
			show(donorStore, donorRows, robux)
		end
	end)
	isBusy = false -- also after an error, or the board would never change again
	if not ok then
		warn(`[Leaderboard] Refreshing failed: {message}`)
	end
end

function Leaderboard.forget(player: Player)
	written[player] = nil
end

function Leaderboard.start(earners: { Row }, donors: { Row })
	rows, donorRows = earners, donors
	task.spawn(Leaderboard.refresh)
end

return Leaderboard
