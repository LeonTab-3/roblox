--!strict
-- Stone dressing of the canyon: boulders along the walls, rugged edges, torches and zone arches.

local Layout = require(game:GetService("ReplicatedStorage").Shared.Layout)

local Parts = require(script.Parent.Parts)

export type Look = { wall: Color3, cap: Color3, wallMaterial: Enum.Material }

local BOULDER_EVERY = 13
local EDGE_EVERY = 16
local ARCH_HEIGHT = 34
local BLACK, WHITE = Color3.new(), Color3.new(1, 1, 1)

local Rocks = {}

local function rock(parent: Instance, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material): BasePart
	return Parts.part(parent, {
		name = "Rock",
		size = size,
		cframe = cframe,
		color = color,
		material = material,
		collide = false,
	})
end

local function tilt(random: Random, amount: number): CFrame
	return CFrame.Angles(
		random:NextNumber(-amount, amount),
		random:NextNumber(0, math.pi),
		random:NextNumber(-amount, amount)
	)
end

-- Loose rocks at the foot of the wall and broken blocks on its edge, so it is no flat plate.
function Rocks.wall(parent: Instance, zone: number, look: Look, random: Random, isBlocked: (number) -> boolean)
	local startZ = -(zone - 1) * Layout.ZoneLength
	for _, side in { -1, 1 } do
		for index = 0, math.floor(Layout.ZoneLength / BOULDER_EVERY) - 1 do
			local z = startZ - (index + random:NextNumber(0.2, 0.8)) * BOULDER_EVERY
			local size = random:NextNumber(3, 7)
			local shade = look.wall:Lerp(if random:NextNumber() < 0.5 then BLACK else WHITE, random:NextNumber(0.05, 0.2))
			if not isBlocked(z) then
				local spot = CFrame.new(side * (Layout.HalfWidth - 0.4), size * 0.2, z) * tilt(random, 0.5)
				rock(parent, spot, Vector3.new(size, size * 0.8, size * 1.2), shade, look.wallMaterial)
			end
		end
		for index = 0, math.floor(Layout.ZoneLength / EDGE_EVERY) - 1 do
			local z = startZ - (index + 0.5) * EDGE_EVERY
			local size = random:NextNumber(8, 14)
			local spot = CFrame.new(side * (Layout.HalfWidth + 2), Layout.WallHeight + random:NextNumber(-3, 1), z)
			rock(parent, spot * tilt(random, 0.35), Vector3.new(size, size * 0.8, size * 1.3), look.cap, look.wallMaterial)
		end
	end
end

local function torch(parent: Instance, position: Vector3, color: Color3)
	local flame = Parts.part(parent, {
		name = "ArchTorch",
		size = Vector3.new(2.4, 3.2, 2.4),
		cframe = CFrame.new(position),
		color = color,
		material = Enum.Material.Neon,
		collide = false,
		round = true,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 34
	light.Brightness = 1.6
	light.Parent = flame
end

-- A stone gate at the start of a zone. Nobody gets stuck on it.
function Rocks.arch(parent: Instance, z: number, look: Look, random: Random)
	local stone = look.wall:Lerp(BLACK, 0.18)
	for _, side in { -1, 1 } do
		local x = side * (Layout.HalfWidth - 3)
		for level = 0, 3 do
			local width = 10 - level * 0.9
			local spot = CFrame.new(x, level * 8.4 + 4, z) * CFrame.Angles(0, random:NextNumber(-0.25, 0.25), 0)
			local color = stone:Lerp(WHITE, level * 0.05)
			rock(parent, spot, Vector3.new(width, 9, width), color, look.wallMaterial)
		end
		torch(parent, Vector3.new(x - side * 6.5, 15, z + 2), look.cap)
	end
	local blocks = 7
	local width = Layout.HalfWidth * 2 / blocks
	for index = 1, blocks do
		local x = (index - (blocks + 1) / 2) * width
		local rise = 3.5 * (1 - (x / Layout.HalfWidth) ^ 2)
		local spot = CFrame.new(x, ARCH_HEIGHT + rise, z) * CFrame.Angles(0, random:NextNumber(-0.1, 0.1), -x * 0.004)
		rock(parent, spot, Vector3.new(width + 1, 8, 8), stone:Lerp(look.cap, 0.25), look.wallMaterial)
	end
end

return Rocks
