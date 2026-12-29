--!strict
-- Eggs and baby dragons built from plain parts, so the game needs no uploaded assets.
-- Models have their pivot at the feet and face -Z.

local Config = require(script.Parent.Config)

local Models = {}

local BLACK = Color3.fromRGB(18, 16, 22)
local WHITE = Color3.new(1, 1, 1)
local BLUSH = Color3.fromRGB(255, 140, 150)
local SHELL_RADIUS = 1.25
local SHELL_HALF_HEIGHT = 1.6
Models.CrackSteps = 8
local BOSS_RARITY_SCALE = { Legendary = 1.12, Mythic = 1.25, Secret = 0.8 }

type Look = { color: Color3, material: Enum.Material?, transparency: number? }

local function blob(parent: Instance, name: string, size: Vector3, cframe: CFrame, look: Look): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = look.color
	part.Material = look.material or Enum.Material.SmoothPlastic
	part.Transparency = look.transparency or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = parent
	return part
end

local function wedge(parent: Instance, name: string, size: Vector3, cframe: CFrame, look: Look): WedgePart
	local part = Instance.new("WedgePart")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = look.color
	part.Material = look.material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function newModel(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.WorldPivot = CFrame.new()
	return model
end

-- A zigzag line around the shell, hidden until the egg gets tapped.
local function addCracks(model: Model)
	local function onShell(step: number): Vector3
		local angle = -math.pi / 2 + (step - Models.CrackSteps / 2) * 0.42
		local height = if step % 2 == 0 then 0.42 else -0.02
		local radius = SHELL_RADIUS * math.sqrt(1 - (height / SHELL_HALF_HEIGHT) ^ 2) + 0.01
		return Vector3.new(math.cos(angle) * radius, SHELL_HALF_HEIGHT + height, math.sin(angle) * radius)
	end
	for step = 1, Models.CrackSteps do
		local from, to = onShell(step - 1), onShell(step)
		local crack = wedge(
			model,
			"Crack" .. step,
			Vector3.new(0.1, 0.12, (to - from).Magnitude + 0.08),
			CFrame.lookAt((from + to) / 2, to),
			{ color = Color3.fromRGB(70, 44, 40) }
		)
		crack.Transparency = 1
	end
end

local function addSparkles(model: Model, partName: string, color: Color3)
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = color
	sparkles.Parent = model:FindFirstChild(partName)
end

-- Eggs only have a mutation when it is already decided, like the golden one from the event.
function Models.egg(species: Config.Species, mutationId: string?): Model
	local model = newModel("Egg")
	local rarityColor = Config.RarityColors[species.rarity]
	local mutation = Config.MutationById[mutationId or ""]
	local color = if mutation and mutation.color then mutation.color else species.color
	blob(model, "Shell", Vector3.new(2.5, 3.2, 2.5), CFrame.new(0, 1.6, 0), { color = color })
	for index = 0, 4 do
		local angle = index * math.pi * 2 / 5
		local height = 1.1 + (index % 3) * 0.5
		local position = Vector3.new(math.cos(angle) * 1.02, height, math.sin(angle) * 1.02)
		blob(model, "Spot", Vector3.new(0.7, 0.7, 0.7), CFrame.new(position), { color = species.accent })
	end
	blob(
		model,
		"Glow",
		Vector3.new(3.6, 0.3, 3.6),
		CFrame.new(0, 0.15, 0),
		{ color = rarityColor, material = Enum.Material.Neon, transparency = 0.35 }
	)
	blob(model, "Shine", Vector3.new(0.5, 0.8, 0.3), CFrame.new(-0.55, 2.35, -0.86), { color = WHITE, transparency = 0.25 })
	addCracks(model)
	if mutation and mutation.color then
		addSparkles(model, "Shell", mutation.color)
	end
	return model
end

local function addFace(model: Model, accent: Look, s: number)
	for _, side in { -1, 1 } do
		blob(
			model,
			"EyeWhite",
			Vector3.new(0.62, 0.74, 0.4) * s,
			CFrame.new(side * 0.48 * s, 2.75 * s, -1.5 * s),
			{ color = WHITE }
		)
		blob(
			model,
			"Pupil",
			Vector3.new(0.34, 0.46, 0.25) * s,
			CFrame.new(side * 0.45 * s, 2.72 * s, -1.66 * s),
			{ color = BLACK }
		)
		blob(
			model,
			"EyeShine",
			Vector3.new(0.14, 0.18, 0.12) * s,
			CFrame.new(side * 0.45 * s + 0.08 * s, 2.86 * s, -1.78 * s),
			{ color = WHITE, material = Enum.Material.Neon }
		)
		blob(
			model,
			"Blush",
			Vector3.new(0.42, 0.24, 0.2) * s,
			CFrame.new(side * 0.78 * s, 2.4 * s, -1.32 * s),
			{ color = BLUSH }
		)
		blob(
			model,
			"Nostril",
			Vector3.new(0.12, 0.12, 0.12) * s,
			CFrame.new(side * 0.2 * s, 2.36 * s, -2.02 * s),
			{ color = BLACK }
		)
		wedge(
			model,
			"Horn",
			Vector3.new(0.28, 0.85, 0.4) * s,
			CFrame.new(side * 0.5 * s, 3.55 * s, -0.55 * s) * CFrame.Angles(math.rad(25), 0, side * -0.25),
			accent
		)
	end
	blob(model, "Snout", Vector3.new(1.0, 0.6, 0.8) * s, CFrame.new(0, 2.25 * s, -1.65 * s), accent)
end

local function addLimbs(model: Model, body: Look, accent: Look, s: number)
	for _, side in { -1, 1 } do
		blob(model, "Foot", Vector3.new(0.75, 0.6, 1) * s, CFrame.new(side * 0.6 * s, 0.3 * s, -0.25 * s), body)
		wedge(
			model,
			"Wing",
			Vector3.new(0.14, 1.5, 1.7) * s,
			CFrame.new(side * 1.35 * s, 2.0 * s, 0.75 * s) * CFrame.Angles(0, side * 0.9, side * -0.75),
			accent
		)
	end
	for index = 1, 4 do
		local size = (0.95 - index * 0.17) * s
		local position = Vector3.new(0, (0.75 + index * 0.13) * s, (0.75 + index * 0.5) * s)
		blob(model, "Tail", Vector3.new(size, size, size), CFrame.new(position), body)
	end
end

-- What makes the other animals look different from a plain dragon.
local TRAITS: { [string]: (Model, Look, Look, number) -> () } = {
	bunny = function(model, body, accent, s)
		for _, side in { -1, 1 } do
			local ear = CFrame.new(side * 0.55 * s, 4.3 * s, -0.5 * s) * CFrame.Angles(0, 0, side * -0.18)
			blob(model, "Ear", Vector3.new(0.6, 2, 0.45) * s, ear, body)
			blob(model, "InnerEar", Vector3.new(0.3, 1.5, 0.15) * s, ear * CFrame.new(0, 0, -0.22 * s), accent)
		end
		blob(model, "Puff", Vector3.new(1, 1, 1) * s, CFrame.new(0, 1.3 * s, 2.9 * s), accent)
	end,
	cat = function(model, body, accent, s)
		for _, side in { -1, 1 } do
			local ear = CFrame.new(side * 0.95 * s, 3.65 * s, -0.55 * s)
			for _, turn in { 0, math.pi } do
				wedge(model, "Ear", Vector3.new(0.3, 0.9, 0.45) * s, ear * CFrame.Angles(0, math.pi / 2 + turn, 0) * CFrame.new(0, 0, 0.22 * s), body)
			end
			for index = -1, 1 do
				local whisker = CFrame.new(side * 0.9 * s, (2.25 + index * 0.14) * s, -1.6 * s) * CFrame.Angles(0, 0, side * index * 0.2)
				blob(model, "Whisker", Vector3.new(0.9, 0.05, 0.05) * s, whisker, accent)
			end
		end
	end,
	fox = function(model, body, accent, s)
		for _, side in { -1, 1 } do
			local ear = CFrame.new(side * 0.8 * s, 3.8 * s, -0.5 * s) * CFrame.Angles(0, 0, side * -0.3)
			blob(model, "Ear", Vector3.new(0.55, 1.3, 0.4) * s, ear, body)
			blob(model, "EarTip", Vector3.new(0.35, 0.5, 0.45) * s, ear * CFrame.new(0, 0.55 * s, 0), accent)
		end
		blob(model, "Brush", Vector3.new(1.3, 1.3, 2.1) * s, CFrame.new(0, 2 * s, 2.7 * s) * CFrame.Angles(math.rad(-35), 0, 0), body)
		blob(model, "BrushTip", Vector3.new(0.85, 0.85, 1) * s, CFrame.new(0, 2.5 * s, 3.45 * s), accent)
	end,
	turtle = function(model, _, accent, s)
		blob(model, "Carapace", Vector3.new(2.7, 2.1, 2.6) * s, CFrame.new(0, 1.75 * s, 0.65 * s), accent)
		for index = 0, 5 do
			local angle = index * math.pi / 3
			local at = CFrame.new(math.cos(angle) * 0.75 * s, 2.65 * s, (0.75 + math.sin(angle) * 0.75) * s)
			blob(model, "Plate", Vector3.new(0.7, 0.35, 0.7) * s, at, { color = accent.color:Lerp(BLACK, 0.25) })
		end
	end,
	unicorn = function(model, _, accent, s)
		for index = 0, 3 do
			local size = (0.5 - index * 0.1) * s
			local look: Look = { color = accent.color, material = Enum.Material.Neon }
			blob(model, "Spiral", Vector3.new(size, size * 1.4, size), CFrame.new(0, (3.65 + index * 0.45) * s, (-1.2 - index * 0.1) * s), look)
		end
	end,
	fins = function(model, _, accent, s)
		for _, side in { -1, 1 } do
			wedge(model, "Fin", Vector3.new(0.12, 1.1, 1.3) * s, CFrame.new(side * 1.15 * s, 3 * s, -0.5 * s) * CFrame.Angles(0, side * 0.5, side * -1.1), accent)
		end
		for index = 0, 3 do
			wedge(model, "Crest", Vector3.new(0.14, 0.9, 0.7) * s, CFrame.new(0, (3.7 - index * 0.55) * s, (-0.4 + index * 0.55) * s), accent)
		end
	end,
}

function Models.scaleOf(species: Config.Species): number
	return BOSS_RARITY_SCALE[species.rarity] or 1
end

function Models.dragonling(species: Config.Species, mutationId: string?, size: number?): Model
	local model = newModel("Dragonling")
	local mutation = Config.MutationById[mutationId or ""]
	local s = Models.scaleOf(species) * (size or 1)
	local body: Look = { color = species.color }
	if mutation and mutation.color then
		local material = if mutation.id == "golden" then Enum.Material.Metal else Enum.Material.Neon
		body = { color = species.color:Lerp(mutation.color, 0.75), material = material } :: Look
	end
	local accent: Look = { color = species.accent }
	model:SetAttribute("Mutation", mutationId)

	blob(model, "Body", Vector3.new(2.1, 2.1, 2.3) * s, CFrame.new(0, 1.2 * s, 0.1 * s), body)
	blob(model, "Belly", Vector3.new(1.5, 1.6, 1) * s, CFrame.new(0, 1.15 * s, -0.75 * s), accent)
	blob(model, "Head", Vector3.new(2.0, 1.8, 1.8) * s, CFrame.new(0, 2.7 * s, -0.7 * s), body)
	addFace(model, accent, s)
	addLimbs(model, body, accent, s)
	local trait = TRAITS[species.trait or ""]
	if trait then
		trait(model, body, accent, s)
	end

	if mutation and mutation.color then
		addSparkles(model, "Body", mutation.color)
	end
	return model
end

-- Welds a finished model above a character. Weld C0 keeps the layout without anchoring.
function Models.attach(model: Model, root: BasePart, offset: CFrame)
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			local weld = Instance.new("Weld")
			weld.Part0 = root
			weld.Part1 = child
			weld.C0 = offset * child.CFrame
			weld.Parent = child
			child.Anchored = false
			child.Massless = true
		end
	end
	model.Parent = root.Parent
end

return Models
