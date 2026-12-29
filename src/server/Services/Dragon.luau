--!strict
-- Runs the dragon for the whole server and burns whoever is in the open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local DragonCycle = require(ReplicatedStorage.Shared.DragonCycle)
local Layout = require(ReplicatedStorage.Shared.Layout)

local Carry = require(script.Parent.Carry)
local Daily = require(script.Parent.Daily)
local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local Dragon = {}

-- Positions reach the server late, so its fire trails the one players see by this much.
local LAG_GRACE_SECONDS = 0.2

local state = DragonCycle.new()
local hasHidden: { [Player]: boolean } = {} -- counted once per fire

local function publishPhase()
	Net.World:SetAttribute("PhaseStart", Workspace:GetServerTimeNow())
	Net.World:SetAttribute("Phase", state.phase)
end

local function publishMeter()
	Net.World:SetAttribute("Meter", math.floor(state.meter))
end

local function burn(fromZ: number, toZ: number)
	for _, player in Players:GetPlayers() do
		local root = Carry.root(player)
		if root and Layout.isBurned(root.Position.X, root.Position.Z, fromZ, toZ) then
			local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid") :: Humanoid
			Carry.dropAll(player)
			humanoid.Health = 0
			Net.notify(player, "Toasted! Hide in a green alcove when the dragon stirs.", "bad", "burn")
		elseif root and not hasHidden[player] and Layout.isSheltered(root.Position.X, root.Position.Z) then
			if root.Position.Z >= fromZ and root.Position.Z <= toZ then
				hasHidden[player] = true
				Daily.track(player, "hide", 1)
			end
		end
	end
end

function Dragon.noise(amount: number)
	state = DragonCycle.addNoise(state, amount, #Players:GetPlayers())
	publishMeter()
end

function Dragon.phase(): string
	return state.phase
end

function Dragon.step(dt: number)
	local before = state
	state = DragonCycle.step(state, dt)
	if before.phase == "Fire" then
		local toZ = if state.phase == "Fire" then Layout.fireFrontZ(state.elapsed - LAG_GRACE_SECONDS) else 0
		burn(Layout.fireFrontZ(before.elapsed - LAG_GRACE_SECONDS), toZ)
	end
	if state.phase ~= before.phase then
		table.clear(hasHidden)
		publishPhase()
	end
	if math.floor(state.meter) ~= math.floor(before.meter) then
		publishMeter()
	end
end

-- Zones hotter than the player's suit hurt, but a quick dash is survivable.
function Dragon.heatStep(dt: number)
	for player, session in PlayerData.all() do
		local root = Carry.root(player)
		local zone = root and Layout.zoneAt(root.Position.Z)
		local missing = if zone then math.max(0, zone - 1 - session.profile.upgrades.suit) else 0
		player:SetAttribute("Overheating", missing > 0)
		if root and missing > 0 then
			local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid") :: Humanoid
			humanoid:TakeDamage(Config.HeatDamagePerMissingLevel * missing * dt)
		end
	end
end

function Dragon.start()
	publishPhase()
	publishMeter()
end

return Dragon
