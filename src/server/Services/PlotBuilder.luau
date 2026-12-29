--!strict
-- The physical side of a base: floor, pads, pedestals and labels. No game rules in here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Models = require(ReplicatedStorage.Shared.Models)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Parts = require(script.Parent.Parent.Parts)

local PEDESTAL_TOP = 1.5
local LOCKED_COLOR = Color3.fromRGB(150, 140, 130)
local OPEN_COLOR = Color3.fromRGB(255, 236, 196)
local STRAW = Color3.fromRGB(232, 190, 104)
local FENCE = Color3.fromRGB(255, 246, 226)
local WOOD = Color3.fromRGB(168, 112, 66)
local DARK_WOOD = Color3.fromRGB(122, 78, 48)
local LAWN = Color3.fromRGB(146, 220, 98)
local FENCE_HEIGHT = 2.6
local FENCE_POST_GAP = 5
local PET_LABEL_DISTANCE = 32 -- from further away the rows would cover each other
local TAP_ZONE = Vector3.new(4.4, 5, 4.4)
local GOLD = Color3.fromRGB(255, 200, 60)
local SHIELD_BLUE = Color3.fromRGB(90, 190, 255)

-- Rebirths show on the outside: the best style whose `rebirths` are reached counts.
type Style = { rebirths: number, fence: Color3, material: Enum.Material, lawn: Color3 }
local STYLES: { Style } = {
	{ rebirths = 0, fence = FENCE, material = Enum.Material.Wood, lawn = LAWN },
	{ rebirths = 1, fence = Color3.fromRGB(255, 158, 84), material = Enum.Material.Wood, lawn = LAWN },
	{ rebirths = 2, fence = Color3.fromRGB(96, 190, 255), material = Enum.Material.Wood, lawn = LAWN },
	{ rebirths = 3, fence = Color3.fromRGB(214, 224, 238), material = Enum.Material.Metal, lawn = Color3.fromRGB(120, 224, 150) },
	{ rebirths = 5, fence = GOLD, material = Enum.Material.Metal, lawn = Color3.fromRGB(190, 226, 96) },
	{ rebirths = 8, fence = Color3.fromRGB(196, 110, 255), material = Enum.Material.Neon, lawn = Color3.fromRGB(150, 120, 226) },
}

export type View = {
	index: number,
	model: Model,
	ownerLabel: TextLabel,
	floor: BasePart,
	fence: { BasePart },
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
	label.Text = ""
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(60, 34, 24)
	stroke.Parent = label
	return label
end

local function buildPad(model: Model, index: number, offset: Layout.Point, color: Color3, name: string): TextLabel
	local diameter = Layout.PadRadius * 1.9
	Parts.part(model, {
		name = "PadRim",
		size = Vector3.new(diameter + 1.4, 0.5, diameter + 1.4),
		cframe = frame(index, offset, 0.6),
		color = Color3.new(1, 1, 1),
		collide = false,
		disc = true,
	})
	local pad = Parts.part(model, {
		name = name,
		size = Vector3.new(diameter, 0.6, diameter),
		cframe = frame(index, offset, 0.66),
		color = color,
		material = Enum.Material.Neon,
		collide = false,
		disc = true,
	})
	return floatingLabel(pad, UDim2.fromOffset(160, 50), 2.6, 90)
end

-- White picket fence on three sides; the side towards the lane stays open.
local function buildFence(model: Model, index: number): { BasePart }
	local parts: { BasePart } = {}
	local half = Layout.PlotSize / 2
	local function rail(center: Layout.Point, size: Vector3)
		for _, y in { 1.2, 2.2 } do
			local part = Parts.part(model, {
				name = "Fence",
				size = size,
				cframe = frame(index, center, y),
				color = FENCE,
				material = Enum.Material.Wood,
			})
			table.insert(parts, part)
		end
	end
	local function post(offset: Layout.Point)
		local part = Parts.part(model, {
			name = "FencePost",
			size = Vector3.new(0.9, FENCE_HEIGHT, 0.9),
			cframe = frame(index, offset, FENCE_HEIGHT / 2 + 0.4),
			color = FENCE,
			material = Enum.Material.Wood,
		})
		table.insert(parts, part)
	end
	rail({ x = 0, z = half }, Vector3.new(Layout.PlotSize, 0.4, 0.3))
	for step = 0, Layout.PlotSize / FENCE_POST_GAP do
		post({ x = -half + step * FENCE_POST_GAP, z = half })
	end
	for _, side in { -1, 1 } do
		rail({ x = side * half, z = 0 }, Vector3.new(0.3, 0.4, Layout.PlotSize))
		for step = 0, Layout.PlotSize / FENCE_POST_GAP - 1 do
			post({ x = side * half, z = -half + step * FENCE_POST_GAP })
		end
	end
	return parts
end

function PlotBuilder.build(parent: Instance, index: number): View
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	local origin = { x = 0, z = 0 }

	local floor = Parts.part(model, {
		name = "Floor",
		size = Vector3.new(Layout.PlotSize, 0.5, Layout.PlotSize),
		cframe = frame(index, origin, 0.25),
		color = LAWN,
		material = Enum.Material.Grass,
	})
	local fence = buildFence(model, index)
	for _, x in { -9, 9 } do
		Parts.part(model, {
			name = "SignPost",
			size = Vector3.new(1.2, 13, 1.2),
			cframe = frame(index, { x = x, z = 19.6 }, 6.5),
			color = DARK_WOOD,
			material = Enum.Material.Wood,
		})
	end
	local sign = Parts.part(model, {
		name = "Sign",
		size = Vector3.new(22, 6, 0.8),
		cframe = frame(index, { x = 0, z = 19 }, 13),
		color = WOOD,
		material = Enum.Material.WoodPlanks,
		collide = false,
	})
	local ownerLabel = Parts.sign(sign, Enum.NormalId.Front, "Free base", GOLD)

	local cashLabel = buildPad(model, index, Layout.CollectPad, GOLD, "CollectPad")
	local shieldLabel = buildPad(model, index, Layout.ShieldPad, SHIELD_BLUE, "ShieldPad")

	local pedestals = {}
	for slot = 1, Config.MaxSlots do
		local pedestal = Parts.part(model, {
			name = "Pedestal" .. slot,
			size = Vector3.new(5.4, 1, 5.4),
			cframe = frame(index, Layout.slotOffset(slot), 0.9),
			color = LOCKED_COLOR,
			disc = true,
		})
		Parts.part(model, {
			name = "Straw",
			size = Vector3.new(4.4, 0.3, 4.4),
			cframe = frame(index, Layout.slotOffset(slot), 1.35),
			color = STRAW,
			material = Enum.Material.Fabric,
			collide = false,
			disc = true,
		})
		table.insert(pedestals, pedestal)
	end

	local dome = Parts.part(model, {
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
		floor = floor,
		fence = fence,
		cashLabel = cashLabel,
		shieldLabel = shieldLabel,
		dome = dome,
		spawn = spawnLocation,
		pedestals = pedestals,
	}
end

-- Without an owner the base goes back to how it was built.
function PlotBuilder.setOwner(view: View, name: string?, rebirths: number)
	local style = STYLES[1]
	for _, candidate in STYLES do
		if rebirths >= candidate.rebirths then
			style = candidate
		end
	end
	if not name then
		view.ownerLabel.Text = "Free base"
	else
		view.ownerLabel.Text = if rebirths > 0 then `{name}'s Lair 🔥{rebirths}` else `{name}'s Lair`
	end
	view.floor.Color = style.lawn
	for _, part in view.fence do
		part.Color = style.fence
		part.Material = style.material
	end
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

-- A tapped egg hatches earlier. Clients read the time from the attribute.
function PlotBuilder.setHatchAt(model: Model, hatchAt: number)
	local label = model:FindFirstChild("PetLabel", true)
	if label then
		label:SetAttribute("HatchAt", hatchAt)
	end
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
		model = Models.egg(species, pet.mutation)
	else
		model = Models.dragonling(species, pet.mutation)
	end
	model.Name = "Pet"
	model:PivotTo(frame(view.index, Layout.slotOffset(slot), PEDESTAL_TOP))
	model:SetAttribute("Bob", not isStolen)
	model:SetAttribute("PetId", pet.id)
	model:SetAttribute("OwnerId", owner.UserId)

	-- Invisible part that holds the label and prompts and catches taps.
	local anchor = Parts.part(model, {
		name = "Anchor",
		size = TAP_ZONE,
		cframe = frame(view.index, Layout.slotOffset(slot), PEDESTAL_TOP + 1.5),
		color = Color3.new(1, 1, 1),
		transparency = 1,
		collide = false,
	})
	if not isStolen then
		local detector = Instance.new("ClickDetector")
		detector.MaxActivationDistance = Config.CrackRange
		detector.Parent = anchor
	end
	local label = floatingLabel(anchor, UDim2.fromOffset(150, 46), 3.6, PET_LABEL_DISTANCE)
	label.Name = "PetLabel"
	label.TextColor3 = Config.RarityColors[species.rarity]
	if isStolen then
		label.Text = "BEING STOLEN!"
		label.TextColor3 = Color3.fromRGB(255, 80, 80)
	elseif pet.hatchAt then
		label.Text = "Hatching..."
		label:SetAttribute("HatchAt", pet.hatchAt)
		label:SetAttribute("HatchSeconds", Config.Zones[species.zone].hatchSeconds)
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
