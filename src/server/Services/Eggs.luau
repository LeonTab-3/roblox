--!strict
-- Nests in the canyon: spawns eggs and lets players grab them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Models = require(ReplicatedStorage.Shared.Models)

local Boosts = require(script.Parent.Boosts)
local Carry = require(script.Parent.Carry)
local Dragon = require(script.Parent.Dragon)
local Parts = require(script.Parent.Parent.Parts)
local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local GRAB_RANGE = 18
local MIN_NEST_DISTANCE = 13
local BEACON_HEIGHT = 70

type Nest = {
	zone: number,
	base: BasePart,
	position: Vector3,
	species: string?,
	mutation: string?,
	model: Model?,
	respawnAt: number,
}

local Eggs = {}

local nests: { Nest } = {}
local random = Random.new()
local folder: Folder

local function pickSpecies(zone: number): Config.Species
	local total = 0
	for _, species in Config.SpeciesList do
		if species.zone == zone then
			total += species.weight
		end
	end
	local roll = random:NextNumber(0, total)
	local last: Config.Species? = nil
	for _, species in Config.SpeciesList do
		if species.zone == zone then
			last = species
			roll -= species.weight
			if roll <= 0 then
				break
			end
		end
	end
	return last :: Config.Species
end

local function addLabel(anchor: BasePart, species: Config.Species, mutation: Config.Mutation?)
	local gui = Instance.new("BillboardGui")
	gui.Name = "EggLabel"
	gui.Size = UDim2.fromOffset(170, 52)
	gui.StudsOffset = Vector3.new(0, 3.4, 0)
	gui.MaxDistance = 90
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansExtraBold
	label.TextScaled = true
	label.TextColor3 = Config.RarityColors[species.rarity]
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(60, 34, 24)
	stroke.Parent = label
	if mutation then
		gui.MaxDistance = 200
		label.TextColor3 = mutation.color or label.TextColor3
		label.Text = `{mutation.name} {species.name}\n{Format.cash(species.income * mutation.multiplier)}/s`
	else
		label.Text = `{species.name}\n{Format.cash(species.income)}/s`
	end
	label.Parent = gui
end

local function clear(nest: Nest)
	if nest.model then
		nest.model:Destroy()
	end
	nest.model = nil
	nest.species = nil
	nest.mutation = nil
	nest.respawnAt = os.clock() + random:NextNumber(Config.NestRespawnMin, Config.NestRespawnMax)
end

function Eggs.grab(player: Player, nest: Nest)
	local session = PlayerData.get(player)
	local root = Carry.root(player)
	local speciesId = nest.species
	if not session or not root or not speciesId then
		return
	end
	if (root.Position - nest.position).Magnitude > GRAB_RANGE then
		return
	end
	if Carry.theft(player) then
		Net.notify(player, "Your hands are full with a stolen dragon!", "bad")
		return
	end
	if Carry.eggCount(player) >= PlayerData.carryCapacity(session) then
		Net.notify(player, "Backpack full! Bring your eggs home first.", "bad")
		return
	end
	local mutation = nest.mutation
	clear(nest)
	Carry.addEgg(player, {
		species = speciesId,
		mutation = mutation,
		startedAt = os.clock(),
		from = { x = nest.position.X, z = nest.position.Z },
	})
	local quiet = 1 - (session.profile.upgrades.quiet or 0) * Config.QuietPerLevel
	Dragon.noise(Config.Zones[nest.zone].noise * Boosts.noiseFactor(session) * quiet)
	session.dirty = true
end

-- A pillar of light that can be seen from the far end of the canyon.
local function addBeacon(model: Model, position: Vector3, color: Color3)
	local beacon = Parts.part(model, {
		name = "Beacon",
		size = Vector3.new(2, BEACON_HEIGHT, 2),
		cframe = CFrame.new(position + Vector3.new(0, BEACON_HEIGHT / 2, 0)),
		color = color,
		material = Enum.Material.Neon,
		transparency = 0.55,
		collide = false,
		disc = true,
	})
	beacon.CanQuery = false
	beacon.CastShadow = false
end

local function spawn(nest: Nest, mutationId: string?)
	local mutation = Config.MutationById[mutationId or ""]
	local species = pickSpecies(nest.zone)
	local model = Models.egg(species, mutationId)
	model:PivotTo(CFrame.new(nest.position))
	local shell = model:FindFirstChild("Shell") :: BasePart
	addLabel(shell, species, mutation)
	if mutation and mutation.color then
		addBeacon(model, nest.position, mutation.color)
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Grab"
	prompt.ObjectText = species.name
	prompt.HoldDuration = 0.4 + nest.zone * 0.2
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = shell
	prompt.Triggered:Connect(function(player)
		Eggs.grab(player, nest)
	end)

	nest.species = species.id
	nest.mutation = mutationId
	nest.model = model
	model.Parent = folder
end

local function isFree(x: number, z: number): boolean
	for _, nest in nests do
		if (Vector3.new(x, nest.position.Y, z) - nest.position).Magnitude < MIN_NEST_DISTANCE then
			return false
		end
	end
	return true
end

local function placeNest(zone: number)
	local zoneStart = -(zone - 1) * Layout.ZoneLength
	local x, z = 0, 0
	for _ = 1, 40 do
		x = random:NextNumber(-Layout.HalfWidth + 7, Layout.HalfWidth - 7)
		z = zoneStart - random:NextNumber(10, Layout.ZoneLength - 6)
		if isFree(x, z) then
			break
		end
	end
	local base = Parts.part(folder, {
		name = "Nest",
		size = Vector3.new(6, 1.2, 6),
		cframe = CFrame.new(x, 0.4, z),
		color = Color3.fromRGB(196, 146, 78),
		material = Enum.Material.Fabric,
		round = true,
		collide = false,
	})
	for index = 0, 7 do
		local angle = index * math.pi / 4
		local rim = CFrame.new(x + math.cos(angle) * 2.6, 0.7, z + math.sin(angle) * 2.6)
		Parts.part(folder, {
			name = "Straw",
			size = Vector3.new(2.6, 0.8, 1.1),
			cframe = rim * CFrame.Angles(0, -angle + math.pi / 2, 0.15),
			color = if index % 2 == 0 then Color3.fromRGB(232, 190, 104) else Color3.fromRGB(212, 164, 84),
			material = Enum.Material.Fabric,
			round = true,
			collide = false,
		})
	end
	table.insert(nests, {
		zone = zone,
		base = base,
		position = Vector3.new(x, 0.8, z),
		species = nil,
		mutation = nil,
		model = nil,
		respawnAt = 0,
	})
end

function Eggs.step()
	local now = os.clock()
	for _, nest in nests do
		if not nest.species and now >= nest.respawnAt then
			spawn(nest)
		end
	end
end

function Eggs.start(map: Instance)
	folder = Instance.new("Folder")
	folder.Name = "Nests"
	folder.Parent = map
	for zone = 1, #Config.Zones do
		for _ = 1, Config.NestsPerZone do
			placeNest(zone)
		end
	end
	Eggs.step()
end

function Eggs.hasMutated(): boolean
	for _, nest in nests do
		if nest.mutation then
			return true
		end
	end
	return false
end

-- Swaps the egg of a random nest in this zone for one whose mutation is already decided.
function Eggs.spawnMutated(zone: number, mutationId: string)
	local inZone: { Nest } = {}
	for _, nest in nests do
		if nest.zone == zone then
			table.insert(inZone, nest)
		end
	end
	local nest = inZone[math.min(#inZone, math.floor(random:NextNumber(0, #inZone)) + 1)]
	if nest.model then
		nest.model:Destroy()
	end
	spawn(nest, mutationId)
end

function Eggs.nests(): { Nest }
	return nests
end

return Eggs
