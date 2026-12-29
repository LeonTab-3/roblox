--!strict
-- What each player is holding: eggs from the canyon or one stolen dragon. Never saved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Models = require(ReplicatedStorage.Shared.Models)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

-- `startedAt` and `from` let the server check that the way home was really walked.
export type Egg = { species: string, mutation: string?, startedAt: number, from: Layout.Point }
export type Theft = { victim: Player, petId: number, startedAt: number, from: Layout.Point }
type Load = { eggs: { Egg }, theft: Theft?, visuals: { Model } }

local Carry = {}

local loads: { [Player]: Load } = {}

-- Set by Plots so the victim's pedestal is redrawn however the theft ended.
Carry.onTheftEnded = function(_victim: Player) end

local function loadOf(player: Player): Load
	local existing = loads[player]
	if existing then
		return existing
	end
	local created: Load = { eggs = {}, theft = nil, visuals = {} }
	loads[player] = created
	return created
end

function Carry.root(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Carry.refresh(player: Player)
	local session = PlayerData.get(player)
	local load = loadOf(player)
	player:SetAttribute("EggsCarried", #load.eggs)
	player:SetAttribute("IsThief", load.theft ~= nil)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if session and humanoid then
		local speed = Profile.walkSpeed(session.profile, #load.eggs, load.theft ~= nil)
		humanoid.WalkSpeed = speed * PlayerData.speedFactor(session)
	end
end

local function show(player: Player, model: Model, height: number)
	local root = Carry.root(player)
	if root then
		Models.attach(model, root, CFrame.new(0, height, 0))
		table.insert(loadOf(player).visuals, model)
	end
end

local function clearVisuals(load: Load)
	for _, model in load.visuals do
		model:Destroy()
	end
	load.visuals = {}
end

function Carry.eggCount(player: Player): number
	return #loadOf(player).eggs
end

function Carry.theft(player: Player): Theft?
	return loadOf(player).theft
end

function Carry.eggs(player: Player): { Egg }
	return loadOf(player).eggs
end

function Carry.addEgg(player: Player, egg: Egg)
	local load = loadOf(player)
	table.insert(load.eggs, egg)
	show(player, Models.egg(Config.SpeciesById[egg.species], egg.mutation), 2.6 + (#load.eggs - 1) * 2.8)
	Carry.refresh(player)
end

-- The eggs count as fairly carried to this spot, however they got there.
function Carry.excuseTheWay(player: Player, spot: Layout.Point)
	local excused = {}
	for _, egg in loadOf(player).eggs do
		local copy: Egg = table.clone(egg)
		copy.from = spot
		table.insert(excused, copy)
	end
	loadOf(player).eggs = excused
end

function Carry.takeEggs(player: Player): { Egg }
	local load = loadOf(player)
	local eggs = load.eggs
	load.eggs = {}
	clearVisuals(load)
	Carry.refresh(player)
	return eggs
end

-- The egg on top, for putting it down. The others stay on the head.
function Carry.takeEgg(player: Player): Egg?
	local load = loadOf(player)
	local egg = table.remove(load.eggs)
	if egg then
		local visual = table.remove(load.visuals)
		if visual then
			visual:Destroy()
		end
		Carry.refresh(player)
	end
	return egg
end

function Carry.startTheft(thief: Player, victim: Player, pet: Profile.Pet, from: Layout.Point)
	loadOf(thief).theft = { victim = victim, petId = pet.id, startedAt = os.clock(), from = from }
	show(thief, Models.dragonling(Config.SpeciesById[pet.species], pet.mutation), 2.8)
	Carry.refresh(thief)
end

function Carry.endTheft(thief: Player): Theft?
	local load = loadOf(thief)
	local theft = load.theft
	if theft then
		load.theft = nil
		clearVisuals(load)
		Carry.refresh(thief)
		Carry.onTheftEnded(theft.victim)
	end
	return theft
end

-- Ids of this player's dragons that are on someone's head right now.
function Carry.stolenFrom(victim: Player): { [number]: boolean }
	local result: { [number]: boolean } = {}
	for _, load in loads do
		if load.theft and load.theft.victim == victim then
			result[load.theft.petId] = true
		end
	end
	return result
end

function Carry.thievesOf(victim: Player): { Player }
	local result = {}
	for player, load in loads do
		if load.theft and load.theft.victim == victim then
			table.insert(result, player)
		end
	end
	return result
end

function Carry.thieves(): { Player }
	local result = {}
	for player, load in loads do
		if load.theft then
			table.insert(result, player)
		end
	end
	return result
end

-- Death, fire or a bonk: eggs are gone, a stolen dragon goes back home.
function Carry.dropAll(player: Player)
	local eggs = Carry.takeEggs(player)
	if #eggs > 0 then
		Net.notify(player, `You lost {#eggs} egg{if #eggs == 1 then "" else "s"}!`, "bad")
	end
	local theft = Carry.endTheft(player)
	if theft then
		Net.notify(player, "The stolen dragon ran back home.", "bad")
		Net.notify(theft.victim, "Your dragon is back home safe!", "good", "collect")
	end
end

function Carry.forget(player: Player)
	for _, thief in Carry.thievesOf(player) do
		Carry.endTheft(thief)
		Net.notify(thief, "The owner left, so the dragon went with them.", "info")
	end
	local load = loads[player]
	if load then
		clearVisuals(load)
		loads[player] = nil
		if load.theft then
			Carry.onTheftEnded(load.theft.victim)
		end
	end
end

return Carry
