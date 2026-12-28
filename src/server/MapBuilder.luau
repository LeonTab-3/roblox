--!strict
-- Builds the whole map from code when the server starts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)

local MapBuilder = {}

local ROCK = Color3.fromRGB(58, 48, 54)
local DARK_ROCK = Color3.fromRGB(38, 31, 38)
local SAFE_GREEN = Color3.fromRGB(90, 255, 150)
local LAVA = Color3.fromRGB(255, 104, 26)
local GOLD = Color3.fromRGB(255, 200, 60)
local DRAGON_BODY = Color3.fromRGB(104, 24, 34)
local DRAGON_BELLY = Color3.fromRGB(196, 118, 66)

type Options = {
	name: string?,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	collide: boolean?,
	class: string?,
	round: boolean?,
}

function MapBuilder.part(parent: Instance, options: Options): BasePart
	local part = Instance.new((options.class or "Part") :: any) :: BasePart
	part.Name = options.name or "Part"
	part.Size = options.size
	part.CFrame = options.cframe
	part.Color = options.color
	part.Material = options.material or Enum.Material.Slate
	part.Transparency = options.transparency or 0
	part.Anchored = true
	part.CanCollide = options.collide ~= false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if options.round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Parent = parent
	return part
end

function MapBuilder.sign(part: BasePart, face: Enum.NormalId, text: string, color: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = gui
	return label
end

local function buildHub(parent: Instance, plotCount: number): number
	local rows = math.ceil(plotCount / 2)
	local length = Layout.FirstPlotZ + rows * Layout.PlotSpacing
	local width = (Layout.LaneOffset + Layout.PlotSize / 2) * 2 + 24
	MapBuilder.part(parent, {
		name = "HubGround",
		size = Vector3.new(width, 4, length),
		cframe = CFrame.new(0, -2, length / 2),
		color = Color3.fromRGB(86, 112, 74),
		material = Enum.Material.Grass,
	})
	MapBuilder.part(parent, {
		name = "Lane",
		size = Vector3.new(24, 0.2, length),
		cframe = CFrame.new(0, 0.1, length / 2),
		color = Color3.fromRGB(150, 118, 86),
		material = Enum.Material.Cobblestone,
	})
	for _, side in { -1, 1 } do
		MapBuilder.part(parent, {
			name = "HubWall",
			size = Vector3.new(6, 30, length),
			cframe = CFrame.new(side * (width / 2 + 3), 13, length / 2),
			color = ROCK,
		})
		-- Closes the gap between the hub walls and the narrower canyon.
		local gap = width / 2 - Layout.HalfWidth
		MapBuilder.part(parent, {
			name = "GateWall",
			size = Vector3.new(gap, 30, 6),
			cframe = CFrame.new(side * (Layout.HalfWidth + gap / 2), 13, 3),
			color = ROCK,
		})
	end
	MapBuilder.part(parent, {
		name = "HubWall",
		size = Vector3.new(width + 12, 30, 6),
		cframe = CFrame.new(0, 13, length + 3),
		color = ROCK,
	})
	return length
end

local function buildGate(parent: Instance)
	for _, side in { -1, 1 } do
		MapBuilder.part(parent, {
			name = "GatePillar",
			size = Vector3.new(8, 34, 8),
			cframe = CFrame.new(side * (Layout.HalfWidth - 4), 17, 3),
			color = DARK_ROCK,
		})
	end
	local beam = MapBuilder.part(parent, {
		name = "GateBeam",
		size = Vector3.new(Layout.HalfWidth * 2, 12, 10), -- deeper than the pillars, so they do not cover the text
		cframe = CFrame.new(0, 34, 3),
		color = DARK_ROCK,
	})
	MapBuilder.sign(beam, Enum.NormalId.Back, "DON'T WAKE THE DRAGON!", LAVA)
	MapBuilder.sign(beam, Enum.NormalId.Front, "SAFE ZONE", SAFE_GREEN)
end

local function buildAlcove(parent: Instance, alcove: Layout.Alcove)
	local x = alcove.side * (Layout.HalfWidth + Layout.AlcoveDepth / 2)
	local depth, width = Layout.AlcoveDepth, Layout.AlcoveWidth
	MapBuilder.part(parent, {
		name = "AlcoveFloor",
		size = Vector3.new(depth, 4, width),
		cframe = CFrame.new(x, -1.9, alcove.z),
		color = Color3.fromRGB(46, 84, 62),
	})
	MapBuilder.part(parent, {
		name = "AlcoveBack",
		size = Vector3.new(4, 18, width + 8),
		cframe = CFrame.new(alcove.side * (Layout.HalfWidth + depth + 2), 9, alcove.z),
		color = DARK_ROCK,
	})
	local lintel = MapBuilder.part(parent, {
		name = "AlcoveLintel",
		size = Vector3.new(8, Layout.WallHeight - 14, width),
		cframe = CFrame.new(alcove.side * (Layout.HalfWidth + 4), 14 + (Layout.WallHeight - 14) / 2, alcove.z),
		color = ROCK,
	})
	local strip = MapBuilder.part(parent, {
		name = "SafeStrip",
		size = Vector3.new(0.6, 1.2, width),
		cframe = CFrame.new(alcove.side * (Layout.HalfWidth - 0.2), 14, alcove.z),
		color = SAFE_GREEN,
		material = Enum.Material.Neon,
		collide = false,
	})
	local face = if alcove.side == 1 then Enum.NormalId.Left else Enum.NormalId.Right
	local board = MapBuilder.part(parent, {
		name = "SafeSign",
		size = Vector3.new(0.4, 5, 14),
		cframe = CFrame.new(alcove.side * (Layout.HalfWidth - 0.2), 18, alcove.z),
		color = DARK_ROCK,
		collide = false,
	})
	MapBuilder.sign(board, face, "HIDE HERE", SAFE_GREEN)
	local light = Instance.new("PointLight")
	light.Color = SAFE_GREEN
	light.Range = 26
	light.Brightness = 2
	light.Parent = strip
	lintel.CastShadow = false
end

-- Fills the canyon wall between the alcove openings on one side.
local function buildWall(parent: Instance, side: number, alcoves: { Layout.Alcove })
	local farEnd = Layout.CaveEndZ - Layout.LairLength
	local cursor = 0
	local function fill(toZ: number)
		local length = cursor - toZ
		if length <= 0 then
			return
		end
		MapBuilder.part(parent, {
			name = "CanyonWall",
			size = Vector3.new(8 + Layout.AlcoveDepth, Layout.WallHeight, length),
			cframe = CFrame.new(
				side * (Layout.HalfWidth + (8 + Layout.AlcoveDepth) / 2),
				Layout.WallHeight / 2 - 2,
				toZ + length / 2
			),
			color = ROCK,
		})
	end
	for _, alcove in alcoves do
		if alcove.side == side then
			fill(alcove.z + Layout.AlcoveWidth / 2)
			cursor = alcove.z - Layout.AlcoveWidth / 2
		end
	end
	fill(farEnd)
end

local function buildZone(parent: Instance, zone: number, random: Random)
	local info = Config.Zones[zone]
	local startZ = -(zone - 1) * Layout.ZoneLength
	local middle = startZ - Layout.ZoneLength / 2
	MapBuilder.part(parent, {
		name = "ZoneFloor",
		size = Vector3.new(Layout.HalfWidth * 2, 4, Layout.ZoneLength),
		cframe = CFrame.new(0, -2, middle),
		color = info.color,
		material = Enum.Material.Basalt,
	})
	local line = MapBuilder.part(parent, {
		name = "ZoneLine",
		size = Vector3.new(Layout.HalfWidth * 2, 0.2, 1.5),
		cframe = CFrame.new(0, 0.1, startZ - 1),
		color = info.color:Lerp(Color3.new(1, 1, 1), 0.4),
		material = Enum.Material.Neon,
		collide = false,
	})
	line.CastShadow = false
	local board = MapBuilder.part(parent, {
		name = "ZoneSign",
		size = Vector3.new(40, 9, 1),
		cframe = CFrame.new(0, 25, startZ - 2),
		color = DARK_ROCK,
		collide = false,
	})
	local requirement = if zone == 1 then "" else `\nHeat Suit Lv {zone - 1} needed`
	MapBuilder.sign(board, Enum.NormalId.Back, info.name .. requirement, Color3.new(1, 1, 1))

	-- Lava cracks and rubble get denser with depth; rubble hugs the walls to keep runs fair.
	for _ = 1, 3 + zone do
		local x = random:NextNumber(-Layout.HalfWidth + 8, Layout.HalfWidth - 8)
		local z = startZ - random:NextNumber(6, Layout.ZoneLength - 6)
		MapBuilder.part(parent, {
			name = "LavaCrack",
			size = Vector3.new(random:NextNumber(0.6, 1.4), 0.15, random:NextNumber(8, 20)),
			cframe = CFrame.new(x, 0.08, z) * CFrame.Angles(0, random:NextNumber(0, math.pi), 0),
			color = LAVA,
			material = Enum.Material.Neon,
			collide = false,
		})
	end
	for _ = 1, 8 do
		local side = if random:NextNumber() < 0.5 then -1 else 1
		local size = random:NextNumber(4, 11)
		local z = startZ - random:NextNumber(4, Layout.ZoneLength - 4)
		MapBuilder.part(parent, {
			name = "Rubble",
			size = Vector3.new(size, size * 0.8, size),
			cframe = CFrame.new(side * (Layout.HalfWidth + 5), Layout.WallHeight - 2, z)
				* CFrame.Angles(random:NextNumber(0, 1), random:NextNumber(0, 3), 0),
			color = info.color:Lerp(ROCK, 0.5),
			collide = false,
		})
	end
end

local function buildDragonHead(model: Model, z: number)
	MapBuilder.part(model, {
		name = "Skull",
		size = Vector3.new(26, 18, 26),
		cframe = CFrame.new(0, 15, z),
		color = DRAGON_BODY,
		round = true,
	})
	MapBuilder.part(model, {
		name = "Snout",
		size = Vector3.new(17, 9, 24),
		cframe = CFrame.new(0, 11.5, z + 14),
		color = DRAGON_BODY,
		round = true,
	})
	MapBuilder.part(model, {
		name = "Jaw",
		size = Vector3.new(15, 5, 24),
		cframe = CFrame.new(0, 5.5, z + 12),
		color = DRAGON_BELLY,
		round = true,
	})
	MapBuilder.part(model, {
		name = "Throat",
		size = Vector3.new(9, 4, 9),
		cframe = CFrame.new(0, 8, z + 20),
		color = LAVA,
		material = Enum.Material.Neon,
		transparency = 1,
		collide = false,
		round = true,
	})
	for _, side in { -1, 1 } do
		MapBuilder.part(model, {
			name = "Eye",
			size = Vector3.new(5, 0.8, 3),
			cframe = CFrame.new(side * 7.5, 18.5, z + 10.5) * CFrame.Angles(0, side * 0.35, side * -0.2),
			color = GOLD,
			material = Enum.Material.Neon,
			collide = false,
			round = true,
		})
		MapBuilder.part(model, {
			name = "Nostril",
			size = Vector3.new(1.6, 1.6, 1.6),
			cframe = CFrame.new(side * 3.4, 14, z + 24),
			color = DARK_ROCK,
			collide = false,
			round = true,
		})
		MapBuilder.part(model, {
			name = "Horn",
			class = "WedgePart",
			size = Vector3.new(4, 20, 6),
			cframe = CFrame.new(side * 8, 29, z - 6) * CFrame.Angles(math.rad(-35), 0, side * -0.3),
			color = Color3.fromRGB(226, 208, 176),
		})
	end
end

local function buildLair(parent: Instance)
	local lairMiddle = Layout.CaveEndZ - Layout.LairLength / 2
	MapBuilder.part(parent, {
		name = "LairFloor",
		size = Vector3.new(Layout.HalfWidth * 2, 4, Layout.LairLength),
		cframe = CFrame.new(0, -2, lairMiddle),
		color = Color3.fromRGB(196, 148, 40),
		material = Enum.Material.Pebble,
	})
	MapBuilder.part(parent, {
		name = "LairBack",
		size = Vector3.new(Layout.HalfWidth * 2 + 60, Layout.WallHeight + 30, 8),
		cframe = CFrame.new(0, 35, Layout.CaveEndZ - Layout.LairLength - 4),
		color = DARK_ROCK,
	})
	MapBuilder.part(parent, {
		name = "LairBarrier",
		size = Vector3.new(Layout.HalfWidth * 2, Layout.WallHeight, 2),
		cframe = CFrame.new(0, Layout.WallHeight / 2, Layout.CaveEndZ - 1),
		color = GOLD,
		transparency = 1,
	})

	local dragon = Instance.new("Model")
	dragon.Name = "Dragon"
	local headZ = Layout.CaveEndZ - 36
	buildDragonHead(dragon, headZ)
	MapBuilder.part(dragon, {
		name = "Body",
		size = Vector3.new(64, 46, 70),
		cframe = CFrame.new(0, 14, headZ - 48),
		color = DRAGON_BODY,
		round = true,
	})
	for _, side in { -1, 1 } do
		MapBuilder.part(dragon, {
			name = "Wing",
			class = "WedgePart",
			size = Vector3.new(3, 46, 58),
			cframe = CFrame.new(side * 30, 36, headZ - 42) * CFrame.Angles(0, 0, side * -0.6),
			color = DRAGON_BODY:Lerp(DRAGON_BELLY, 0.35),
		})
	end
	for index = 0, 5 do
		MapBuilder.part(dragon, {
			name = "Spike",
			class = "WedgePart",
			size = Vector3.new(2, 9, 8),
			cframe = CFrame.new(0, 34 + math.sin(index / 5 * math.pi) * 6, headZ - 24 - index * 9),
			color = GOLD,
		})
	end
	dragon.Parent = parent
end

function MapBuilder.build(plotCount: number): Folder
	local map = Instance.new("Folder")
	map.Name = "Map"
	local random = Random.new(2026)

	buildHub(map, plotCount)
	buildGate(map)
	local alcoves = Layout.alcoves()
	for _, alcove in alcoves do
		buildAlcove(map, alcove)
	end
	for _, side in { -1, 1 } do
		buildWall(map, side, alcoves)
	end
	for zone = 1, #Config.Zones do
		buildZone(map, zone, random)
	end
	buildLair(map)

	map.Parent = Workspace
	return map
end

return MapBuilder
