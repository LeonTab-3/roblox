--!strict
-- Loads, stores and saves profiles. Everything else reads a session and hands back a new profile.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Profile = require(ReplicatedStorage.Shared.Profile)

local STORE_NAME = "Profiles_v1"
local LOCK_TIMEOUT = 300 -- a crashed server's lock expires after this many seconds
local LOAD_ATTEMPTS = 8
local LOAD_RETRY_SECONDS = 5
local SAVE_ATTEMPTS = 3
local VIP_CASH = 1.25
local SWIFT_FEET = 1.2

export type Session = {
	player: Player,
	profile: Profile.Profile,
	passes: { [string]: boolean },
	boosts: { [string]: number }, -- server time at which each one ends
	friends: number, -- how many of them are on this server
	titleBonus: { cash: number?, luck: number?, speed: number? }, -- from the worn title
	offlineEarned: number,
	dirty: boolean,
	saving: boolean,
	released: boolean,
	persistent: boolean,
}

local PlayerData = {}

local sessions: { [Player]: Session } = {}
local openWrites = 0 -- saves in progress; a closing server waits for them
-- Unique per server; JobId is empty in Studio.
local serverId = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[PlayerData] DataStores unavailable:", result)
	end
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function isLockedElsewhere(lock: any): boolean
	return type(lock) == "table"
		and lock.server ~= serverId
		and type(lock.time) == "number"
		and os.time() - lock.time < LOCK_TIMEOUT
end

-- Claims the session lock and returns the saved profile. "locked" means another server has it.
local function claim(player: Player): (string, any)
	local status, saved = "error", nil
	local ok, message = pcall(function()
		(store :: DataStore):UpdateAsync(keyFor(player), function(old: any)
			local record = if type(old) == "table" then old else {}
			if isLockedElsewhere(record.lock) then
				status = "locked"
				return nil
			end
			status, saved = "ok", record.profile
			return { profile = record.profile, lock = { server = serverId, time = os.time() } }
		end)
	end)
	if not ok then
		warn(`[PlayerData] Loading {player.UserId} failed: {message}`)
		return "error", nil
	end
	return status, saved
end

local function writeWithRetries(session: Session, release: boolean): boolean
	for attempt = 1, SAVE_ATTEMPTS do
		local wrote = false
		local ok, message = pcall(function()
			(store :: DataStore):UpdateAsync(keyFor(session.player), function(old: any)
				local isStale = session.released and not release
				if isStale or (type(old) == "table" and isLockedElsewhere(old.lock)) then
					wrote = false
					return nil
				end
				wrote = true
				-- Read here, not before the call, so a retry never writes a stale profile.
				local profile: any = table.clone(session.profile)
				profile.lastSeen = os.time()
				return {
					profile = profile,
					lock = if release then nil else { server = serverId, time = os.time() },
				}
			end)
		end)
		if ok then
			if not wrote and not session.released then
				warn(`[PlayerData] {session.player.UserId} is owned by another server, not saved`)
			end
			return wrote
		end
		warn(`[PlayerData] Saving {session.player.UserId} failed (try {attempt}): {message}`)
		task.wait(attempt)
	end
	return false
end

local function write(session: Session, release: boolean): boolean
	if not session.persistent then
		return true
	end
	openWrites += 1
	local wrote = writeWithRetries(session, release)
	openWrites -= 1
	return wrote
end

local function loadRecord(player: Player): (string, any)
	if not store then
		return "error", nil
	end
	for attempt = 1, LOAD_ATTEMPTS do
		local status, saved = claim(player)
		if status == "ok" then
			return status, saved
		end
		if RunService:IsStudio() and status == "error" then
			break -- API access is off in Studio; no point in waiting
		end
		if attempt < LOAD_ATTEMPTS then
			task.wait(LOAD_RETRY_SECONDS)
		end
		if not player.Parent then
			break
		end
	end
	return "error", nil
end

-- Yields. Returns nil if the player left or was turned away because their data did not load.
function PlayerData.load(player: Player): Session?
	local status, saved = loadRecord(player)
	local persistent = status == "ok"
	if not persistent then
		if not RunService:IsStudio() then
			player:Kick("Your save could not be loaded, so we stopped before anything got lost. Please rejoin!")
			return nil
		end
		warn("[PlayerData] Studio without DataStore access: progress will not be saved")
	end

	local profile, offline = Profile.applyOffline(Profile.fromSave(saved, os.time()), os.time(), 1)
	local session: Session = {
		player = player,
		profile = profile,
		passes = {},
		boosts = {},
		friends = 0,
		titleBonus = {},
		offlineEarned = offline,
		dirty = true,
		saving = false,
		released = false,
		persistent = persistent,
	}
	if not player.Parent then
		write(session, true)
		return nil
	end
	sessions[player] = session
	return session
end

function PlayerData.get(player: Player): Session?
	return sessions[player]
end

function PlayerData.all(): { [Player]: Session }
	return sessions
end

function PlayerData.set(session: Session, profile: Profile.Profile)
	if session.profile ~= profile then
		session.profile = profile
		session.dirty = true
	end
end

function PlayerData.save(session: Session): boolean
	return write(session, false)
end

function PlayerData.release(player: Player)
	local session = sessions[player]
	if session then
		sessions[player] = nil
		-- Stops a slower save that is still running from taking the lock again.
		session.released = true
		write(session, true)
	end
end

function PlayerData.autosave()
	for _, session in sessions do
		if not session.saving then
			session.saving = true
			task.spawn(function()
				write(session, false)
				session.saving = false
			end)
		end
	end
end

function PlayerData.multiplier(session: Session): number
	local passes = (if session.passes.doubleCash then 2 else 1) * (if session.passes.vip then VIP_CASH else 1)
	return passes * Profile.friendMultiplier(session.friends) * (1 + (session.titleBonus.cash or 0))
end

function PlayerData.speedFactor(session: Session): number
	local boosts = (if session.boosts.dash then Items.DashSpeed else 1) * (if session.passes.swiftFeet then SWIFT_FEET else 1)
	return boosts * (1 + (session.titleBonus.speed or 0))
end

function PlayerData.carryCapacity(session: Session): number
	return Profile.carryCapacity(session.profile, if session.passes.bigBackpack then 2 else 0)
end

-- Saves everyone in parallel when the server shuts down.
function PlayerData.bindToClose()
	game:BindToClose(function()
		for player in table.clone(sessions) do
			task.spawn(PlayerData.release, player)
		end
		-- Also covers players whose save started before the shutdown did.
		local deadline = os.clock() + 25
		while openWrites > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

PlayerData.AutosaveSeconds = Config.AutosaveSeconds

return PlayerData
