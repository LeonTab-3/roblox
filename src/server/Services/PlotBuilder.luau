--!strict
-- The physical side of a base: floor, pads, pedestals and labels. No game rules in here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Models = require(ReplicatedStorage.Shared.Models)
local Profile = require(ReplicatedStorage.Shared.Profile)

local MapBuilder = require(script.Parent.Parent.MapBuilder)

local PEDESTAL_TOP = 1.5
local LOCKED_COLOR = Color3.fromRGB(52, 48, 58)
local OPEN_COLOR = Color3.fromRGB(150, 140, 158)
local GOLD = Color3.fromRGB(255, 200, 60)
local SHIELD_BLUE = Color3.fromRGB(90, 190, 255)

export type View = {
	index: number,
	model: Model,
	ownerLabel: TextLabel,
	cashLabel: TextLabel,
	shieldLabel: TextLabel,
	dome: BasePart,
	spawn: SpawnLocation,
	pedestals: { BasePart },
}

local PlotBuilder = {}

local function frame(index: number, offset: Layout.Point, y: number): CFrame
	local world = Layout.plotToWorld(index, offset)
	local _, side = Layout.plotCenter(index)
	return CFrame.new(world.x, y, world.z) * CFrame.Angles(0, side * math.pi / 2, 0)
end

local function floatingLabel(anchor: BasePart, size: UDim2, height: number, distance: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = size
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = distance
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Text = ""
	label.Parent = gui
	return label
end

local function buildPad(model: Model, index: number, offset: Layout.Point, color: Color3, name: string): TextLabel
	local pad = MapBuilder.part(model, {
		name = name,
		size = Vector3.new(Layout.PadRadius * 1.7, 0.4, Layout.PadRadius * 1.7),
		cframe = frame(index, offset, 0.7),
		color = color,
		material = Enum.Material.Neon,
		collide = false,
	})
	return floatingLabel(pad, UDim2.fromOffset(180, 58), 4, 110)
end

function PlotBuilder.build(parent: Instance, index: number): View
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	local origin = { x = 0, z = 0 }

	local floor = MapBuilder.part(model, {
		name = "Floor",
		size = Vector3.new(Layout.PlotSize, 0.5, Layout.PlotSize),
		cframe = frame(index, origin, 0.25),
		color = Color3.fromRGB(92, 78, 104),
		material = Enum.Material.Slate,
	})
	local sign = MapBuilder.part(model, {
		name = "Sign",
		size = Vector3.new(22, 6, 0.8),
		cframe = frame(index, { x = 0, z = 19 }, 13),
		color = Color3.fromRGB(44, 34, 54),
		material = Enum.Material.Wood,
		collide = false,
	})
	local ownerLabel = MapBuilder.sign(sign, Enum.NormalId.Front, "Free base", GOLD)

	local cashLabel = buildPad(model, index, Layout.CollectPad, GOLD, "CollectPad")
	local shieldLabel = buildPad(model, index, Layout.ShieldPad, SHIELD_BLUE, "ShieldPad")

	local pedestals = {}
	for slot = 1, Config.MaxSlots do
		local pedestal = MapBuilder.part(model, {
			name = "Pedestal" .. slot,
			size = Vector3.new(4.4, 1, 4.4),
			cframe = frame(index, Layout.slotOffset(slot), 1),
			color = LOCKED_COLOR,
			material = Enum.Material.Marble,
		})
		table.insert(pedestals, pedestal)
	end

	local dome = MapBuilder.part(model, {
		name = "ShieldDome",
		size = Vector3.new(Layout.PlotSize + 6, 34, Layout.PlotSize + 6),
		cframe = frame(index, origin, 4),
		color = SHIELD_BLUE,
		material = Enum.Material.ForceField,
		transparency = 1,
		collide = false,
		round = true,
	})
	dome.CanQuery = false
	dome.CastShadow = false

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "Spawn"
	spawnLocation.Size = Vector3.new(6, 0.4, 6)
	spawnLocation.CFrame = frame(index, { x = 0, z = -13 }, 0.6)
	spawnLocation.Anchored = true
	spawnLocation.CanCollide = false
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Transparency = 1
	spawnLocation.Parent = model

	floor.CanTouch = false
	model.Parent = parent
	return {
		index = index,
		model = model,
		ownerLabel = ownerLabel,
		cashLabel = cashLabel,
		shieldLabel = shieldLabel,
		dome = dome,
		spawn = spawnLocation,
		pedestals = pedestals,
	}
end

function PlotBuilder.setSlots(view: View, unlocked: number)
	for slot, pedestal in view.pedestals do
		pedestal.Color = if slot <= unlocked then OPEN_COLOR else LOCKED_COLOR
	end
end

function PlotBuilder.setShield(view: View, active: boolean)
	view.dome.Transparency = if active then 0.2 else 1
end

local function prompt(parent: Instance, name: string, text: string, object: string, hold: number): ProximityPrompt
	local created = Instance.new("ProximityPrompt")
	created.Name = name
	created.ActionText = text
	created.ObjectText = object
	created.HoldDuration = hold
	created.MaxActivationDistance = 7
	created.RequiresLineOfSight = false
	created.Parent = parent
	return created
end

local function petText(pet: Profile.Pet, species: Config.Species): string
	local mutation = Config.MutationById[pet.mutation or ""]
	local prefix = if mutation then mutation.name .. " " else ""
	return `{prefix}{species.name}\n{Format.cash(Profile.petIncome(pet))}/s`
end

export type PetHandlers = { sell: (Player) -> (), steal: (Player) -> () }

-- Puts an egg, a dragon or an empty "stolen" marker on a pedestal.
function PlotBuilder.showPet(
	view: View,
	slot: number,
	owner: Player,
	pet: Profile.Pet,
	isStolen: boolean,
	handlers: PetHandlers
): Model
	local species = Config.SpeciesById[pet.species]
	local model: Model
	if isStolen then
		model = Instance.new("Model")
	elseif pet.hatchAt then
		model = Models.egg(species)
	else
		model = Models.dragonling(species, pet.mutation)
	end
	model.Name = "Pet"
	model:PivotTo(frame(view.index, Layout.slotOffset(slot), PEDESTAL_TOP))
	model:SetAttribute("Bob", not isStolen)

	-- Invisible part that holds the label and prompts.
	local anchor = MapBuilder.part(model, {
		name = "Anchor",
		size = Vector3.new(1, 1, 1),
		cframe = frame(view.index, Layout.slotOffset(slot), PEDESTAL_TOP + 1.5),
		color = Color3.new(1, 1, 1),
		transparency = 1,
		collide = false,
	})
	anchor.CanQuery = false
	local label = floatingLabel(anchor, UDim2.fromOffset(150, 46), 3.6, 60)
	label.Name = "PetLabel"
	label.TextColor3 = Config.RarityColors[species.rarity]
	if isStolen then
		label.Text = "BEING STOLEN!"
		label.TextColor3 = Color3.fromRGB(255, 80, 80)
	elseif pet.hatchAt then
		label.Text = "Hatching..."
		label:SetAttribute("HatchAt", pet.hatchAt)
	else
		label.Text = petText(pet, species)
		local sell = prompt(anchor, "SellPrompt", `Sell for {Format.cash(Profile.sellValue(pet))}`, species.name, 1)
		sell:SetAttribute("OwnerId", owner.UserId)
		sell.Triggered:Connect(handlers.sell)
		local steal = prompt(anchor, "StealPrompt", "Steal", species.name, Config.StealHoldSeconds)
		steal:SetAttribute("OwnerId", owner.UserId)
		steal.Triggered:Connect(handlers.steal)
	end
	model.Parent = view.model
	return model
end

return PlotBuilder
