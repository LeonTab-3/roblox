--!strict
-- Permanent progress: best wave, dog tags, kills, victories.
local DataStoreService = game:GetService("DataStoreService")
local Net = require(script.Parent.Net)

local Meta = require(game:GetService("ReplicatedStorage").Shared.Meta)

local Store = {}

local records: { [Player]: Meta.Record } = {}
local loaded: { [Player]: boolean } = {}
local saving = 0

local function store(): DataStore?
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("DeadRainV1")
	end)
	return if ok then result else nil
end

local function ranking(): OrderedDataStore?
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore("DeadRainBestV1")
	end)
	return if ok then result else nil
end

-- Sends the permanent progress to its owner.
function Store.sync(player: Player)
	local record = records[player]
	if record then
		player:SetAttribute("BestWave", record.best)
		player:SetAttribute("Skin", record.skin)
		Net.send(player, "meta", record)
	end
end

function Store.load(player: Player)
	local data = store()
	local ok, saved = false, nil
	if data then
		-- one hiccup must not cost a whole session of progress
		for attempt = 1, 3 do
			ok, saved = pcall(function()
				return data:GetAsync("p" .. player.UserId)
			end)
			if ok then
				break
			end
			if attempt < 3 then
				task.wait(attempt)
			end
		end
	end
	records[player] = Meta.restore(if ok then saved else nil)
	loaded[player] = ok -- never overwrite a save that could not be read
	Store.sync(player)
end

function Store.get(player: Player): Meta.Record
	records[player] = records[player] or Meta.fresh()
	return records[player]
end

function Store.loaded(player: Player): boolean
	return loaded[player] == true
end

function Store.save(player: Player): boolean
	local data, record = store(), records[player]
	if not data or not record or not loaded[player] then
		return false
	end
	saving += 1
	local ok = pcall(function()
		data:SetAsync("p" .. player.UserId, record)
	end)
	local board = ranking()
	if board and record.best > 0 then
		pcall(function()
			(board :: OrderedDataStore):SetAsync(tostring(player.UserId), record.best)
		end)
	end
	saving -= 1
	return ok
end

-- Waits for saves still on their way, for a server that is closing.
function Store.flush()
	local waited = 0
	while saving > 0 and waited < 25 do
		waited += task.wait(0.2)
	end
end

function Store.finishRun(player: Player, waves: number, tags: number, kills: number, victory: boolean, fresh: number?)
	local record = Store.get(player)
	record.best = math.max(record.best, waves)
	record.tags += tags
	record.kills += kills
	record.wins += if victory then 1 else 0
	record.xp += (fresh or waves) * 90 + kills * 6 + (if victory then 2000 else 0)
	Store.sync(player)
	Store.save(player)
end

function Store.release(player: Player)
	Store.save(player)
	records[player], loaded[player] = nil, nil
end

function Store.top(count: number): { { userId: number, best: number } }
	local list = {}
	local board = ranking()
	if board then
		pcall(function()
			for _, entry in (board :: OrderedDataStore):GetSortedAsync(false, count):GetCurrentPage() do
				table.insert(list, { userId = tonumber(entry.key) or 0, best = entry.value })
			end
		end)
	end
	return list
end

return Store
