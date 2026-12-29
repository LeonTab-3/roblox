--!strict
-- Builds the whole map from code when the server starts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)

local Decor = require(script.Parent.Decor)
local Parts = require(script.Parent.Parts)
local Rocks = require(script.Parent.Rocks)

local MapBuilder = {}

local rgb = Color3.fromRGB
local HEDGE = rgb(82, 168, 72)
local DARK_WOOD = rgb(122, 78, 48)
local SAFE_GREEN = rgb(90, 255, 150)
local LAVA = rgb(255, 120, 40)
local GOLD = rgb(255, 208, 70)
local WHITE = Color3.new(1, 1, 1)
local DRAGON_BODY = rgb(196, 52, 62)
local DRAGON_BELLY = rgb(255, 176, 104)
local LAWN = { rgb(124, 204, 84), rgb(112, 192, 76) }
local LAWN_STRIPE = 13
local BOARD_PLACES = 10

-- What floor and walls of each zone are made of.
local MATERIALS: { { floor: Enum.Material, wall: Enum.Material } } = {
	{ floor = Enum.Material.Ground, wall = Enum.Material.Sandstone },
	{ floor = Enum.Material.Grass, wall = Enum.Material.Rock },
	{ floor = Enum.Material.Slate, wall = Enum.Material.Basalt },
	{ floor = Enum.Material.Sand, wall = Enum.Material.Limestone },
	{ floor = Enum.Material.Basalt, wall = Enum.Material.CrackedLava },
	{ floor = Enum.Material.Snow, wall = Enum.Material.Glacier },
	{ floor = Enum.Material.Slate, wall = Enum.Material.Slate },
	{ floor = Enum.Material.Basalt, wall = Enum.Material.Basalt },
	{ floor = Enum.Material.Pebble, wall = Enum.Material.Marble },
}
assert(#MATERIALS == #Config.Zones, "every zone needs materials")

local function buildLawn(parent: Instance, width: number, length: number)
	for index = 0, math.ceil(length / LAWN_STRIPE) - 1 do
		local depth = math.min(LAWN_STRIPE, length - index * LAWN_STRIPE)
		Parts.part(parent, {
			name = "Lawn",
			size = Vector3.new(width, 4, depth),
			cframe = CFrame.new(0, -2, index * LAWN_STRIPE + depth / 2),
			color = LAWN[index % 2 + 1],
			material = Enum.Material.Grass,
		})
	end
	Parts.part(parent, {
		name = "Lane",
		size = Vector3.new(22, 0.2, length),
		cframe = CFrame.new(0, 0.05, length / 2),
		color = rgb(236, 206, 150),
		material = Enum.Material.Sand,
	})
	for index = 0, math.floor(length / 7) - 1 do
		Parts.part(parent, {
			name = "SteppingStone",
			size = Vector3.new(5, 0.3, 5),
			cframe = CFrame.new(if index % 2 == 0 then -3 else 3, 0.15, 5 + index * 7),
			color = rgb(250, 232, 196),
			collide = false,
			disc = true,
		})
	end
end

local function buildHedge(parent: Instance, size: Vector3, position: Vector3)
	Parts.part(parent, {
		name = "Hedge",
		size = size,
		cframe = CFrame.new(position),
		color = HEDGE,
		material = Enum.Material.Grass,
	})
	Parts.part(parent, {
		name = "HedgeTop",
		size = Vector3.new(size.X + 1.4, 2, size.Z + 1.4),
		cframe = CFrame.new(position + Vector3.new(0, size.Y / 2, 0)),
		color = LAWN[1],
		material = Enum.Material.Grass,
	})
end

local function buildHub(parent: Instance, plotCount: number, random: Random): (any, any)
	local rows = math.ceil(plotCount / 2)
	local length = Layout.FirstPlotZ + rows * Layout.PlotSpacing
	local width = (Layout.LaneOffset + Layout.PlotSize / 2) * 2 + 24
	buildLawn(parent, width, length)
	for _, side in { -1, 1 } do
		buildHedge(parent, Vector3.new(6, 16, length), Vector3.new(side * (width / 2 + 3), 6, length / 2))
		-- Closes the gap between the hub and the narrower canyon.
		local gap = width / 2 - Layout.HalfWidth
		buildHedge(parent, Vector3.new(gap, 16, 6), Vector3.new(side * (Layout.HalfWidth + gap / 2), 6, 3))
	end
	buildHedge(parent, Vector3.new(width + 12, 16, 6), Vector3.new(0, 6, length + 3))

	local garden = Instance.new("Folder")
	garden.Name = "Garden"
	Decor.garden(garden, length, width, random)
	-- All of them face the bases, so the signs can be read on the way to the canyon.
	Decor.stall(garden, Vector3.new(-26, 0, 16), math.pi, "UPGRADES", "Upgrades", rgb(96, 200, 96))
	Decor.stall(garden, Vector3.new(-48, 0, 16), math.pi, "REBIRTH", "Rebirth", rgb(255, 110, 170))
	Decor.stall(garden, Vector3.new(26, 0, 16), math.pi, "DRAGON INDEX", "Index", rgb(90, 160, 255))
	Decor.stall(garden, Vector3.new(48, 0, 16), math.pi, "SHOP", "Shop", rgb(172, 120, 255))
	-- At the far end: the earners on the left, donating and the donors on the right.
	local back = length - 5
	local earners = Decor.leaderboard(garden, CFrame.new(-34, 0, back), BOARD_PLACES, "TOP DRAGON LAIRS", "CASH / SEC", GOLD)
	local donors = Decor.leaderboard(garden, CFrame.new(34, 0, back), BOARD_PLACES, "TOP DONORS", "ROBUX", rgb(255, 120, 190))
	Decor.stall(garden, Vector3.new(0, 0, back - 4), 0, "DONATE 💝", "Donate", rgb(255, 120, 190))
	garden.Parent = parent
	return earners, donors
end

local function buildGate(parent: Instance)
	for _, side in { -1, 1 } do
		Parts.part(parent, {
			name = "GatePillar",
			size = Vector3.new(7, 34, 7),
			cframe = CFrame.new(side * (Layout.HalfWidth - 4), 17, 3),
			color = DARK_WOOD,
			material = Enum.Material.Wood,
			disc = true,
		})
		local torch = Parts.part(parent, {
			name = "Torch",
			size = Vector3.new(3, 3.6, 3),
			cframe = CFrame.new(side * (Layout.HalfWidth - 9), 16, 7),
			color = LAVA,
			material = Enum.Material.Neon,
			collide = false,
			round = true,
		})
		local fire = Instance.new("Fire")
		fire.Size = 6
		fire.Heat = 8
		fire.Parent = torch
	end
	local beam = Parts.part(parent, {
		name = "GateBeam",
		size = Vector3.new(Layout.HalfWidth * 2, 12, 10), -- deeper than the pillars, so they do not cover the text
		cframe = CFrame.new(0, 34, 3),
		color = rgb(168, 112, 66),
		material = Enum.Material.WoodPlanks,
	})
	Parts.sign(beam, Enum.NormalId.Back, "DON'T WAKE THE DRAGON!", GOLD)
	Parts.sign(beam, Enum.NormalId.Front, "SAFE ZONE", SAFE_GREEN)
end

local function buildAlcove(parent: Instance, alcove: Layout.Alcove)
	local x = alcove.side * (Layout.HalfWidth + Layout.AlcoveDepth / 2)
	local depth, width = Layout.AlcoveDepth, Layout.AlcoveWidth
	local wall = Config.Zones[alcove.zone].wall
	local shade = wall:Lerp(Color3.new(), 0.25)
	Parts.part(parent, {
		name = "AlcoveFloor",
		size = Vector3.new(depth, 4, width),
		cframe = CFrame.new(x, -1.9, alcove.z),
		color = rgb(120, 214, 130),
		material = Enum.Material.Grass,
	})
	Parts.part(parent, {
		name = "AlcoveBack",
		size = Vector3.new(4, 18, width + 8),
		cframe = CFrame.new(alcove.side * (Layout.HalfWidth + depth + 2), 9, alcove.z),
		color = shade,
	})
	local lintel = Parts.part(parent, {
		name = "AlcoveLintel",
		size = Vector3.new(8, Layout.WallHeight - 14, width),
		cframe = CFrame.new(alcove.side * (Layout.HalfWidth + 4), 14 + (Layout.WallHeight - 14) / 2, alcove.z),
		color = wall,
	})
	local strip = Parts.part(parent, {
		name = "SafeStrip",
		size = Vector3.new(0.6, 1.2, width),
		cframe = CFrame.new(alcove.side * (Layout.HalfWidth - 0.2), 14, alcove.z),
		color = SAFE_GREEN,
		material = Enum.Material.Neon,
		collide = false,
	})
	local face = if alcove.side == 1 then Enum.NormalId.Left else Enum.NormalId.Right
	local board = Parts.part(parent, {
		name = "SafeSign",
		size = Vector3.new(0.4, 5, 14),
		cframe = CFrame.new(alcove.side * (Layout.HalfWidth - 0.2), 18, alcove.z),
		color = DARK_WOOD,
		collide = false,
	})
	Parts.sign(board, face, "HIDE HERE", SAFE_GREEN)
	local light = Instance.new("PointLight")
	light.Color = SAFE_GREEN
	light.Range = 26
	light.Brightness = 2
	light.Parent = strip
	lintel.CastShadow = false
end

-- One piece of canyon wall inside a single zone, with a coloured layer on top.
local function buildWallPiece(parent: Instance, side: number, fromZ: number, toZ: number)
	local zone = Layout.zoneAt((fromZ + toZ) / 2) or #Config.Zones
	local info, wallMaterial = Config.Zones[zone], MATERIALS[zone].wall
	local depth = 8 + Layout.AlcoveDepth
	local x = side * (Layout.HalfWidth + depth / 2)
	local length, middle = fromZ - toZ, (fromZ + toZ) / 2
	Parts.part(parent, {
		name = "CanyonWall",
		size = Vector3.new(depth, Layout.WallHeight, length),
		cframe = CFrame.new(x, Layout.WallHeight / 2 - 2, middle),
		color = info.wall,
		material = wallMaterial,
	})
	for index, height in { 12, 27 } do
		Parts.part(parent, {
			name = "WallBand",
			size = Vector3.new(depth, 3, length),
			cframe = CFrame.new(x - side * 0.3 * index, height, middle),
			color = info.wall:Lerp(WHITE, 0.08 * index),
			material = wallMaterial,
			collide = false,
		})
	end
	Parts.part(parent, {
		name = "WallCap",
		size = Vector3.new(depth + 3, 4, length),
		cframe = CFrame.new(x, Layout.WallHeight - 1, middle),
		color = info.cap,
	})
end

-- Fills the canyon wall between the alcove openings on one side.
local function buildWall(parent: Instance, side: number, alcoves: { Layout.Alcove })
	local farEnd = Layout.CaveEndZ - Layout.LairLength
	local cursor = 0
	local function fill(toZ: number)
		while cursor > toZ + 0.01 do
			local zoneEnd = -(math.floor(-cursor / Layout.ZoneLength + 1e-6) + 1) * Layout.ZoneLength
			local stop = if cursor > Layout.CaveEndZ then math.max(toZ, zoneEnd) else toZ
			buildWallPiece(parent, side, cursor, stop)
			cursor = stop
		end
	end
	for _, alcove in alcoves do
		if alcove.side == side then
			fill(alcove.z + Layout.AlcoveWidth / 2)
			cursor = alcove.z - Layout.AlcoveWidth / 2
		end
	end
	fill(farEnd)
end

local function dressZone(parent: Instance, zone: number, random: Random)
	local info, alcoves = Config.Zones[zone], Layout.alcoves()
	local look: Rocks.Look = {
		wall = info.wall,
		cap = info.cap,
		color = info.color,
			wallMaterial = MATERIALS[zone].wall,
	}
	local rocks = Instance.new("Folder")
	rocks.Name = "Rocks" .. zone
	Rocks.wall(rocks, zone, look, random, function(z)
		return Decor.isAtAlcove(z, alcoves)
	end)
	if zone > 1 then
		Rocks.arch(rocks, -(zone - 1) * Layout.ZoneLength - 6, look, random)
	end
	rocks.Parent = parent

	local decor = Instance.new("Folder")
	decor.Name = "Decor" .. zone
	Decor.zone(decor, zone, random)
	decor.Parent = parent
end

local function buildZone(parent: Instance, zone: number, random: Random)
	local info = Config.Zones[zone]
	local startZ = -(zone - 1) * Layout.ZoneLength
	local middle = startZ - Layout.ZoneLength / 2
	Parts.part(parent, {
		name = "ZoneFloor",
		size = Vector3.new(Layout.HalfWidth * 2, 4, Layout.ZoneLength),
		cframe = CFrame.new(0, -2, middle),
		color = info.color,
		material = MATERIALS[zone].floor,
	})
	local line = Parts.part(parent, {
		name = "ZoneLine",
		size = Vector3.new(Layout.HalfWidth * 2, 0.2, 1.5),
		cframe = CFrame.new(0, 0.1, startZ - 1),
		color = info.color:Lerp(Color3.new(1, 1, 1), 0.4),
		material = Enum.Material.Neon,
		collide = false,
	})
	line.CastShadow = false
	local board = Parts.part(parent, {
		name = "ZoneSign",
		size = Vector3.new(40, 9, 1),
		cframe = CFrame.new(0, 25, startZ - 2),
		color = DARK_WOOD,
		material = Enum.Material.Wood,
		collide = false,
	})
	local requirement = if zone == 1 then "No Heat Suit needed" else `Needs Heat Suit Lv {zone - 1}`
	Parts.sign(board, Enum.NormalId.Back, info.name, info.cap:Lerp(WHITE, 0.35), requirement)

	-- Soft spots on the floor so it does not look like one flat plate.
	for _ = 1, 12 do
		local size = random:NextNumber(5, 12)
		local x = random:NextNumber(-Layout.HalfWidth + 7, Layout.HalfWidth - 7)
		local z = startZ - random:NextNumber(8, Layout.ZoneLength - 8)
		Parts.part(parent, {
			name = "FloorSpot",
			size = Vector3.new(size, 0.12, size),
			cframe = CFrame.new(x, 0.04, z),
			color = info.color:Lerp(if random:NextNumber() < 0.5 then WHITE else info.wall, 0.16),
			collide = false,
			disc = true,
		})
	end

	dressZone(parent, zone, random)
end

local function buildDragonHead(model: Model, z: number)
	Parts.part(model, {
		name = "Skull",
		size = Vector3.new(26, 18, 26),
		cframe = CFrame.new(0, 15, z),
		color = DRAGON_BODY,
		round = true,
	})
	Parts.part(model, {
		name = "Snout",
		size = Vector3.new(17, 9, 24),
		cframe = CFrame.new(0, 11.5, z + 14),
		color = DRAGON_BODY,
		round = true,
	})
	Parts.part(model, {
		name = "Jaw",
		size = Vector3.new(15, 5, 24),
		cframe = CFrame.new(0, 5.5, z + 12),
		color = DRAGON_BELLY,
		round = true,
	})
	Parts.part(model, {
		name = "Throat",
		size = Vector3.new(9, 4, 9),
		cframe = CFrame.new(0, 8, z + 20),
		color = LAVA,
		material = Enum.Material.Neon,
		transparency = 1,
		collide = false,
		round = true,
	})
	for index = -3, 3 do
		Parts.part(model, {
			name = "Tooth",
			class = "WedgePart",
			size = Vector3.new(1.3, 2.4, 1.3),
			cframe = CFrame.new(index * 1.9, 8.6, z + 23.4 - math.abs(index) * 0.9),
			color = rgb(255, 250, 235),
			collide = false,
		})
	end
	for _, side in { -1, 1 } do
		Parts.part(model, {
			name = "Cheek",
			size = Vector3.new(6, 4, 3),
			cframe = CFrame.new(side * 9.6, 12.5, z + 8.5),
			color = rgb(255, 128, 128),
			collide = false,
			round = true,
		})
		Parts.part(model, {
			name = "Eye",
			size = Vector3.new(5, 0.8, 3),
			cframe = CFrame.new(side * 7.5, 18.5, z + 10.5) * CFrame.Angles(0, side * 0.35, side * -0.2),
			color = GOLD,
			material = Enum.Material.Neon,
			collide = false,
			round = true,
		})
		Parts.part(model, {
			name = "Nostril",
			size = Vector3.new(1.6, 1.6, 1.6),
			cframe = CFrame.new(side * 3.4, 14, z + 24),
			color = rgb(96, 22, 36),
			collide = false,
			round = true,
		})
		Parts.part(model, {
			name = "Horn",
			class = "WedgePart",
			size = Vector3.new(4, 20, 6),
			cframe = CFrame.new(side * 8, 29, z - 6) * CFrame.Angles(math.rad(-35), 0, side * -0.3),
			color = rgb(255, 238, 200),
		})
	end
end

local function buildLair(parent: Instance, random: Random)
	local lairMiddle = Layout.CaveEndZ - Layout.LairLength / 2
	Parts.part(parent, {
		name = "LairFloor",
		size = Vector3.new(Layout.HalfWidth * 2, 4, Layout.LairLength),
		cframe = CFrame.new(0, -2, lairMiddle),
		color = rgb(255, 206, 84),
		material = Enum.Material.Pebble,
	})
	Parts.part(parent, {
		name = "LairBack",
		size = Vector3.new(Layout.HalfWidth * 2 + 60, Layout.WallHeight + 30, 8),
		cframe = CFrame.new(0, 35, Layout.CaveEndZ - Layout.LairLength - 4),
		color = Config.Zones[#Config.Zones].wall,
	})
	Parts.part(parent, {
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
	Parts.part(dragon, {
		name = "Body",
		size = Vector3.new(64, 46, 70),
		cframe = CFrame.new(0, 14, headZ - 48),
		color = DRAGON_BODY,
		round = true,
	})
	for _, side in { -1, 1 } do
		Parts.part(dragon, {
			name = "Wing",
			class = "WedgePart",
			size = Vector3.new(3, 46, 58),
			cframe = CFrame.new(side * 30, 36, headZ - 42) * CFrame.Angles(0, 0, side * -0.6),
			color = DRAGON_BODY:Lerp(DRAGON_BELLY, 0.35),
		})
	end
	for index = 0, 5 do
		Parts.part(dragon, {
			name = "Spike",
			class = "WedgePart",
			size = Vector3.new(2, 9, 8),
			cframe = CFrame.new(0, 34 + math.sin(index / 5 * math.pi) * 6, headZ - 24 - index * 9),
			color = GOLD,
		})
	end
	dragon.Parent = parent

	local hoard = Instance.new("Folder")
	hoard.Name = "Hoard"
	for index = 0, 11 do
		local side = if index % 2 == 0 then -1 else 1
		local position = Vector3.new(side * random:NextNumber(21, 35), 0.6, Layout.CaveEndZ - 8 - index * 6)
		Decor.goldPile(hoard, position, random:NextNumber(1.2, 2.2), random)
	end
	hoard.Parent = parent
end

-- Also returns the rows of the two boards.
function MapBuilder.build(plotCount: number): (Folder, any, any)
	local map = Instance.new("Folder")
	map.Name = "Map"
	local random = Random.new(2026)

	local earners, donors = buildHub(map, plotCount, random)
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
	buildLair(map, random)

	map.Parent = Workspace
	return map, earners, donors
end

return MapBuilder
