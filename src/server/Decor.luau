--!strict
-- Everything in the world that is only there to look nice. Nothing here collides with players,
-- except the tree trunks and stalls in the hub.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)

local Parts = require(script.Parent.Parts)

local MEDALS = { Color3.fromRGB(255, 214, 70), Color3.fromRGB(226, 234, 244), Color3.fromRGB(240, 164, 100) }

local Decor = {}

local rgb = Color3.fromRGB
local WOOD = rgb(168, 112, 66)
local DARK_WOOD = rgb(122, 78, 48)
local CREAM = rgb(255, 244, 218)
local LEAVES = { rgb(94, 190, 74), rgb(118, 208, 84), rgb(72, 170, 78), rgb(255, 170, 200) }
local PETALS = { rgb(255, 120, 150), rgb(255, 214, 80), rgb(255, 255, 255), rgb(170, 130, 255), rgb(255, 150, 70) }

local function pick<T>(list: { T }, random: Random): T
	return list[math.min(#list, math.floor(random:NextNumber(0, #list)) + 1)]
end

local function blob(parent: Instance, position: Vector3, size: Vector3, color: Color3, material: Enum.Material?)
	local part = Parts.part(parent, {
		name = "Decor",
		size = size,
		cframe = CFrame.new(position),
		color = color,
		material = material,
		collide = false,
		round = true,
	})
	part.CanQuery = false
	return part
end

function Decor.tree(parent: Instance, position: Vector3, scale: number, random: Random)
	Parts.part(parent, {
		name = "Trunk",
		size = Vector3.new(2, 8, 2) * scale,
		cframe = CFrame.new(position + Vector3.new(0, 4 * scale, 0)),
		color = DARK_WOOD,
		material = Enum.Material.Wood,
		disc = true,
	})
	local leaf = pick(LEAVES, random)
	for index = 0, 3 do
		local angle = index * math.pi * 2 / 3 + random:NextNumber(0, 1)
		local spread = if index == 3 then 0 else 2.6 * scale
		local offset =
			Vector3.new(math.cos(angle) * spread, (if index == 3 then 12 else 9) * scale, math.sin(angle) * spread)
		local size = random:NextNumber(6, 7.4) * scale
		blob(parent, position + offset, Vector3.new(size, size * 0.85, size), leaf:Lerp(CREAM, index * 0.05))
	end
end

local function flower(parent: Instance, position: Vector3, random: Random)
	Parts.part(parent, {
		name = "Stem",
		size = Vector3.new(0.2, 1.4, 0.2),
		cframe = CFrame.new(position + Vector3.new(0, 0.7, 0)),
		color = rgb(70, 150, 60),
		collide = false,
	})
	blob(parent, position + Vector3.new(0, 1.5, 0), Vector3.new(1.3, 0.6, 1.3), pick(PETALS, random))
	blob(parent, position + Vector3.new(0, 1.75, 0), Vector3.new(0.55, 0.45, 0.55), rgb(255, 210, 60))
end

local function bush(parent: Instance, position: Vector3, random: Random)
	local color = pick({ LEAVES[1], LEAVES[2], LEAVES[3] }, random)
	for index = -1, 1 do
		local size = random:NextNumber(3, 4.4)
		local offset = Vector3.new(index * 1.8, size * 0.32, random:NextNumber(-0.6, 0.6))
		blob(parent, position + offset, Vector3.new(size, size * 0.85, size), color)
	end
end

-- Plants for the strips between the bases and along the walls.
function Decor.garden(parent: Instance, length: number, width: number, random: Random)
	local rows = math.floor((length - Layout.FirstPlotZ) / Layout.PlotSpacing + 0.5)
	for _, side in { -1, 1 } do
		for row = 0, rows do
			local gapZ = Layout.FirstPlotZ + (row - 0.5) * Layout.PlotSpacing
			local wallX = side * (width / 2 - 6)
			Decor.tree(parent, Vector3.new(wallX, 0, gapZ), random:NextNumber(0.9, 1.25), random)
			for _ = 1, 2 do
				bush(parent, Vector3.new(side * random:NextNumber(30, 60), 0, gapZ + random:NextNumber(-3, 3)), random)
			end
			for _ = 1, 5 do
				local x = side * random:NextNumber(18, 62)
				flower(parent, Vector3.new(x, 0, gapZ + random:NextNumber(-5, 5)), random)
			end
		end
	end
end

-- A market stall that opens one of the menus. The client reads the `Panel` attribute.
function Decor.stall(parent: Instance, position: Vector3, facing: number, title: string, panel: string, color: Color3)
	local model = Instance.new("Model")
	model.Name = "Stall" .. panel
	local origin = CFrame.new(position) * CFrame.Angles(0, facing, 0)
	for _, x in { -6, 6 } do
		for _, z in { -3, 3 } do
			Parts.part(model, {
				name = "Post",
				size = Vector3.new(0.9, 10, 0.9),
				cframe = origin * CFrame.new(x, 5, z),
				color = DARK_WOOD,
				material = Enum.Material.Wood,
			})
		end
	end
	local counter = Parts.part(model, {
		name = "Counter",
		size = Vector3.new(13, 3.6, 2.4),
		cframe = origin * CFrame.new(0, 1.8, -3),
		color = WOOD,
		material = Enum.Material.WoodPlanks,
	})
	for index = 0, 6 do
		Parts.part(model, {
			name = "Awning",
			size = Vector3.new(2.1, 0.5, 9),
			cframe = origin * CFrame.new(-6.3 + index * 2.1, 10.2, -0.6) * CFrame.Angles(math.rad(-14), 0, 0),
			color = if index % 2 == 0 then color else CREAM,
			collide = false,
		})
	end
	local board = Parts.part(model, {
		name = "Board",
		size = Vector3.new(14, 3.6, 0.6),
		cframe = origin * CFrame.new(0, 13.2, -2.4),
		color = DARK_WOOD,
		material = Enum.Material.Wood,
		collide = false,
	})
	Parts.sign(board, Enum.NormalId.Front, title, Color3.new(1, 1, 1))

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StallPrompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = title
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Panel", panel)
	prompt.Parent = counter
	model.Parent = parent
end

-- The big wooden board for the best players. Returns one label per place.
local BOARD_TEXT = Enum.Font.BuilderSansExtraBold

local function boardLabel(parent: Instance, name: string, x: number, width: number, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = UDim2.fromScale(x, y)
	label.Size = UDim2.fromScale(width, height)
	label.BackgroundTransparency = 1
	label.Font = BOARD_TEXT
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	label.Parent = parent
	return label
end

-- A board with names on the left and numbers on the right.
function Decor.leaderboard(
	parent: Instance,
	origin: CFrame,
	places: number,
	heading: string,
	column: string,
	accent: Color3
): { { name: TextLabel, value: TextLabel } }
	local model = Instance.new("Model")
	model.Name = "Leaderboard"
	for _, x in { -13, 13 } do
		Parts.part(model, {
			name = "Post",
			size = Vector3.new(1.6, 26, 1.6),
			cframe = origin * CFrame.new(x, 13, 0.6),
			color = DARK_WOOD,
			material = Enum.Material.Wood,
		})
	end
	local title = Parts.part(model, {
		name = "Title",
		size = Vector3.new(28, 4, 1.2),
		cframe = origin * CFrame.new(0, 25, 0),
		color = DARK_WOOD,
		material = Enum.Material.Wood,
	})
	Parts.sign(title, Enum.NormalId.Front, heading, accent)
	local board = Parts.part(model, {
		name = "Board",
		size = Vector3.new(26, 20, 0.8),
		cframe = origin * CFrame.new(0, 13, 0),
		color = WOOD,
		material = Enum.Material.WoodPlanks,
	})
	local panel = Parts.panel(board, Enum.NormalId.Front, accent)
	local head = 0.085
	local headName = boardLabel(panel, "HeadName", 0.05, 0.5, 0.02, head * 0.8)
	headName.Text, headName.TextXAlignment, headName.TextColor3 = "NAME", Enum.TextXAlignment.Left, accent
	local headValue = boardLabel(panel, "HeadValue", 0.6, 0.35, 0.02, head * 0.8)
	headValue.Text, headValue.TextXAlignment, headValue.TextColor3 = column, Enum.TextXAlignment.Right, accent
	local rows = {}
	local height = (0.97 - head) / places
	for place = 1, places do
		local y = head + 0.01 + (place - 1) * height
		local name = boardLabel(panel, "Place" .. place, 0.05, 0.56, y, height * 0.86)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextColor3 = MEDALS[place] or Color3.new(1, 1, 1)
		name.Text = `{place}. ...`
		local value = boardLabel(panel, "Value" .. place, 0.62, 0.33, y, height * 0.86)
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.TextColor3 = Color3.fromRGB(130, 240, 150)
		table.insert(rows, { name = name, value = value })
	end
	model.Parent = parent
	return rows
end


-- Zone themes ------------------------------------------------------------------------------

local function mushroom(parent: Instance, position: Vector3, scale: number, color: Color3)
	Parts.part(parent, {
		name = "Decor",
		size = Vector3.new(1.3, 4, 1.3) * scale,
		cframe = CFrame.new(position + Vector3.new(0, 2 * scale, 0)),
		color = CREAM,
		collide = false,
		disc = true,
	})
	blob(parent, position + Vector3.new(0, 4.2 * scale, 0), Vector3.new(5, 2.8, 5) * scale, color)
	for index = 0, 3 do
		local angle = index * math.pi / 2 + 0.4
		local dot = Vector3.new(math.cos(angle) * 1.6, 5 + (index % 2) * 0.2, math.sin(angle) * 1.6) * scale
		blob(parent, position + dot, Vector3.new(0.9, 0.5, 0.9) * scale, CREAM)
	end
end

local CRYSTAL_COLORS = { rgb(120, 220, 255), rgb(190, 140, 255), rgb(255, 150, 230) }
local ICE_COLORS = { rgb(236, 250, 255), rgb(170, 220, 255), rgb(120, 190, 250) }

local function crystal(parent: Instance, position: Vector3, scale: number, random: Random, colors: { Color3 })
	for _ = 1, 4 do
		local height = random:NextNumber(4, 9) * scale
		local tilt = CFrame.Angles(random:NextNumber(-0.45, 0.45), random:NextNumber(0, 3), random:NextNumber(-0.45, 0.45))
		Parts.part(parent, {
			name = "Decor",
			size = Vector3.new(1.4 * scale, height, 1.4 * scale),
			cframe = CFrame.new(position) * tilt * CFrame.new(0, height * 0.4, 0),
			color = pick(colors, random),
			material = Enum.Material.Glass,
			transparency = 0.15,
			collide = false,
		})
	end
end

local function rib(parent: Instance, position: Vector3, side: number)
	local cframe = CFrame.new(position)
	for index = 0, 3 do
		cframe *= CFrame.Angles(0, 0, side * 0.38)
		Parts.part(parent, {
			name = "Decor",
			size = Vector3.new(1.4 - index * 0.2, 5, 1.4 - index * 0.2),
			cframe = cframe * CFrame.new(0, 2.5, 0),
			color = CREAM,
			collide = false,
		})
		cframe *= CFrame.new(0, 4.6, 0)
	end
end

local function lavaPool(parent: Instance, position: Vector3, size: number)
	for index, look in { { 1.25, rgb(70, 34, 40) }, { 1, rgb(255, 96, 24) }, { 0.6, rgb(255, 196, 70) } } do
		local diameter = size * (look[1] :: number)
		Parts.part(parent, {
			name = if index == 2 then "LavaPool" else "Decor",
			size = Vector3.new(diameter, 0.2, diameter),
			cframe = CFrame.new(position + Vector3.new(0, 0.02 + index * 0.06, 0)),
			color = look[2] :: Color3,
			material = if index == 1 then Enum.Material.SmoothPlastic else Enum.Material.Neon,
			collide = false,
			disc = true,
		})
	end
end

-- A dark stone needle with a glowing tip and sparks around it.
local function stormRod(parent: Instance, position: Vector3, scale: number, random: Random)
	local height = 13 * scale
	for index = 0, 2 do
		local width = (3.4 - index) * scale
		Parts.part(parent, {
			name = "Decor",
			size = Vector3.new(width, height / 3 + 0.4, width),
			cframe = CFrame.new(position + Vector3.new(0, height * (index + 0.5) / 3, 0))
				* CFrame.Angles(0, random:NextNumber(0, 1.5), 0),
			color = rgb(58, 62, 88):Lerp(CREAM, index * 0.06),
			material = Enum.Material.Slate,
			collide = false,
		})
	end
	local tip = position + Vector3.new(0, height + 1.2 * scale, 0)
	blob(parent, tip, Vector3.new(2.2, 2.8, 2.2) * scale, rgb(150, 230, 255), Enum.Material.Neon)
	for index = 0, 2 do
		local angle = index * 2.1 + random:NextNumber(0, 1)
		Parts.part(parent, {
			name = "Decor",
			size = Vector3.new(0.35, 3.4, 0.35) * scale,
			cframe = CFrame.new(tip) * CFrame.Angles(angle, angle * 2, 0.9) * CFrame.new(0, 2.4 * scale, 0),
			color = rgb(255, 240, 130),
			material = Enum.Material.Neon,
			collide = false,
		})
	end
end

-- Broken pieces of ground that float over a glowing hole.
local function voidShards(parent: Instance, position: Vector3, random: Random)
	for index, look in { { 8, rgb(30, 18, 50) }, { 5.6, rgb(196, 84, 255) } } do
		local diameter = look[1] :: number
		Parts.part(parent, {
			name = "Decor",
			size = Vector3.new(diameter, 0.2, diameter),
			cframe = CFrame.new(position + Vector3.new(0, index * 0.07, 0)),
			color = look[2] :: Color3,
			material = if index == 1 then Enum.Material.SmoothPlastic else Enum.Material.Neon,
			collide = false,
			disc = true,
		})
	end
	for index = 1, 4 do
		local size = random:NextNumber(1.4, 3.2)
		local spot = Vector3.new(random:NextNumber(-3, 3), index * 2.6, random:NextNumber(-3, 3))
		Parts.part(parent, {
			name = "Decor",
			class = if index % 2 == 0 then "WedgePart" else "Part",
			size = Vector3.new(size, size * 1.4, size),
			cframe = CFrame.new(position + spot) * CFrame.Angles(index, index * 2, 0.6),
			color = if index == 3 then rgb(214, 110, 255) else rgb(62, 40, 100),
			material = if index == 3 then Enum.Material.Neon else Enum.Material.Slate,
			collide = false,
		})
	end
end

function Decor.goldPile(parent: Instance, position: Vector3, scale: number, random: Random)
	blob(parent, position, Vector3.new(9, 4.6, 9) * scale, rgb(255, 196, 50), Enum.Material.Foil)
	for _ = 1, 5 do
		local angle, distance = random:NextNumber(0, math.pi * 2), random:NextNumber(2, 5) * scale
		local spot = position + Vector3.new(math.cos(angle) * distance, 0.4, math.sin(angle) * distance)
		Parts.part(parent, {
			name = "Decor",
			size = Vector3.new(1.8, 0.35, 1.8) * scale,
			cframe = CFrame.new(spot) * CFrame.Angles(random:NextNumber(-0.5, 0.5), 0, random:NextNumber(-0.5, 0.5)),
			color = rgb(255, 224, 90),
			material = Enum.Material.Metal,
			collide = false,
			disc = true,
		})
	end
	blob(
		parent,
		position + Vector3.new(0, 2.4 * scale, 0),
		Vector3.new(1.4, 1.4, 1.4) * scale,
		pick({ rgb(255, 70, 110), rgb(90, 200, 255), rgb(120, 255, 150) }, random),
		Enum.Material.Neon
	)
end

local THEMES: { (Instance, Vector3, number, Random) -> () } = {
	function(parent, position, _, random)
		mushroom(parent, position, random:NextNumber(0.6, 1.1), rgb(240, 90, 70))
	end,
	function(parent, position, _, random)
		if random:NextNumber() < 0.5 then
			mushroom(parent, position, random:NextNumber(1.1, 2), pick({ rgb(120, 200, 255), rgb(255, 130, 190) }, random))
		else
			bush(parent, position, random)
		end
	end,
	function(parent, position, _, random)
		crystal(parent, position, random:NextNumber(0.8, 1.4), random, CRYSTAL_COLORS)
	end,
	function(parent, position, side)
		rib(parent, position, side)
	end,
	function(parent, position, _, random)
		lavaPool(parent, position, random:NextNumber(5, 9))
	end,
	function(parent, position, _, random)
		crystal(parent, position, random:NextNumber(1.1, 1.9), random, ICE_COLORS)
		blob(parent, position, Vector3.new(9, 1.6, 8), rgb(250, 253, 255))
	end,
	function(parent, position, _, random)
		stormRod(parent, position, random:NextNumber(0.8, 1.3), random)
	end,
	function(parent, position, _, random)
		voidShards(parent, position, random)
	end,
	function(parent, position, _, random)
		Decor.goldPile(parent, position, random:NextNumber(0.6, 1.1), random)
	end,
}

function Decor.isAtAlcove(z: number, alcoves: { Layout.Alcove }): boolean
	for _, alcove in alcoves do
		if math.abs(alcove.z - z) < Layout.AlcoveWidth / 2 + 4 then
			return true
		end
	end
	return false
end

local PROPS_PER_SIDE = 10

-- Props stand right at the walls and never in front of a shelter.
function Decor.zone(parent: Instance, zone: number, random: Random)
	local alcoves = Layout.alcoves()
	local startZ = -(zone - 1) * Layout.ZoneLength
	for step = 0, PROPS_PER_SIDE - 1 do
		local z = startZ - 14 - step * (Layout.ZoneLength - 24) / (PROPS_PER_SIDE - 1)
		if Decor.isAtAlcove(z, alcoves) then
			continue
		end
		for _, side in { -1, 1 } do
			local x = side * (Layout.HalfWidth - random:NextNumber(3, 5))
			THEMES[zone](parent, Vector3.new(x, 0, z + random:NextNumber(-2, 2)), side, random)
		end
	end
end

Decor.ZoneThemes = #THEMES
assert(#THEMES == #Config.Zones, "every zone needs a theme")

return Decor
