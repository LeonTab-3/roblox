--!strict
-- Server-wide race: now and then one egg in the canyon is golden.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Eggs = require(script.Parent.Eggs)
local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local GoldenEgg = {}

local random = Random.new()
local waited = 0

-- A zone that at least one player on the server can stand in.
local function pickZone(): number?
	local suits = {}
	for _, session in PlayerData.all() do
		table.insert(suits, session.profile.upgrades.suit)
	end
	if #suits == 0 then
		return nil
	end
	local suit = suits[math.min(#suits, math.floor(random:NextNumber(0, #suits)) + 1)]
	return math.min(#Config.Zones, suit + 1)
end

function GoldenEgg.step(dt: number)
	waited += dt
	if waited < Config.GoldenEggEvery or Eggs.hasMutated() then
		return
	end
	local zone = pickZone()
	if not zone then
		return
	end
	waited = 0
	Eggs.spawnMutated(zone, Config.GoldenEggMutation)
	Net.notifyAll(`🥇 A GOLDEN EGG appeared in {Config.Zones[zone].name}! Follow the light!`, "epic", "event")
end

return GoldenEgg
