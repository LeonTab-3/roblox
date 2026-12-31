--!strict
-- The rainy lobby camp and the arena, built from parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Map = {}

local ASPHALT = Color3.fromRGB(128, 132, 142)
local CONCRETE = Color3.fromRGB(150, 150, 156)
local RUST = Color3.fromRGB(104, 58, 40)
local CONTAINERS = { Color3.fromRGB(46, 84, 104), Color3.fromRGB(112, 46, 40), Color3.fromRGB(62, 86, 62), Color3.fromRGB(122, 94, 40) }

local folder: Folder

local function part(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent or folder
	return p
end

-- The floor is half transparent; a flipped copy of the scenery below it reads as a mirror.
local function mirrored(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local real = part(size, cf, color, material)
	local x, y, z = cf.Position.X, cf.Position.Y, cf.Position.Z
	local _, yaw, _ = cf:ToOrientation()
	local copy = part(size, CFrame.new(x, -y - 0.05, z) * CFrame.Angles(0, yaw, 0), color, material)
	copy.CanCollide, copy.CanQuery, copy.CastShadow = false, false, false
	copy.Name = "Reflection"
	return real
end

local function light(on: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = color, range, brightness
	l.Parent = on
end

local function lamp(x: number, z: number, color: Color3)
	mirrored(Vector3.new(0.8, 18, 0.8), CFrame.new(x, 9, z), Color3.fromRGB(40, 42, 46), Enum.Material.Metal)
	local head = mirrored(Vector3.new(3, 0.8, 3), CFrame.new(x, 18.4, z), color, Enum.Material.Neon)
	light(head, color, 60, 2.4)
end

local function neonText(text: string, cf: CFrame, size: Vector3, color: Color3)
	local board = part(size, cf, Color3.fromRGB(12, 12, 16), Enum.Material.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	light(board, color, 18, 0.8)
	return label
end

local function ground(half: number)
	local floor = part(Vector3.new(half * 2, 1, half * 2), CFrame.new(0, -0.5, 0), ASPHALT, Enum.Material.SmoothPlastic)
	floor.Name = "Floor"
	floor.Transparency = 0.28
	floor.Reflectance = 0.12
	part(Vector3.new(half * 2 + 60, 1, half * 2 + 60), CFrame.new(0, -45, 0), Color3.fromRGB(6, 7, 10), Enum.Material.SmoothPlastic).CanCollide = false
end

local function walls(half: number)
	for i = 0, 3 do
		local turn = CFrame.Angles(0, i * math.pi / 2, 0)
		mirrored(Vector3.new(half * 2, 16, 3), turn * CFrame.new(0, 8, -half - 1.5), CONCRETE, Enum.Material.Concrete)
		for x = -half + 14, half - 14, 24 do
			mirrored(Vector3.new(10, 0.5, 0.4), turn * CFrame.new(x, 12, -half + 0.3), Color3.fromRGB(255, 60, 50), Enum.Material.Neon)
		end
		local barrier = part(Vector3.new(half * 2, 60, 1), turn * CFrame.new(0, 30, -half - 0.5), CONCRETE, Enum.Material.Concrete)
		barrier.Transparency = 1
	end
end

local function reset(): Folder
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Map"
	folder.Parent = workspace
	return folder
end

local function spawnPoint(x: number, z: number)
	local s = Instance.new("SpawnLocation")
	s.Size = Vector3.new(14, 1, 14)
	s.CFrame = CFrame.new(x, -0.4, z)
	s.Transparency = 1
	s.Anchored = true
	s.CanCollide = false
	s.Duration = 0
	s.Parent = folder
end

function Map.arena()
	reset()
	local half = Config.ArenaHalf
	ground(half)
	walls(half)
	spawnPoint(0, 22)
	-- painted lanes so the ways through the arena read at a glance
	for _, lane in { -24, 24 } do
		for at = -half + 8, half - 8, 12 do
			for _, size in { Vector3.new(0.8, 0.08, 6), Vector3.new(6, 0.08, 0.8) } do
				local along = size.Z > size.X
				local stripe = part(size, CFrame.new(if along then lane else at, 0.05, if along then at else lane), Color3.fromRGB(214, 190, 110), Enum.Material.SmoothPlastic)
				stripe.CanCollide, stripe.CanQuery, stripe.CastShadow = false, false, false
			end
		end
	end
	for _, at in { { -60, -12 }, { 60, -12 }, { 0, -92 }, { 0, 92 }, { -30, 68 }, { 30, -68 } } do
		lamp(at[1], at[2], Color3.fromRGB(225, 232, 255))
	end
	for i, box in Config.Obstacles do
		if box.h >= 11 then
			local color = CONTAINERS[i % #CONTAINERS + 1]
			mirrored(Vector3.new(box.w, box.h, box.d), CFrame.new(box.x, box.h / 2, box.z), color, Enum.Material.CorrodedMetal)
			local along = box.w > box.d
			for r = -3, 3 do
				local at = if along then Vector3.new(r * box.w / 8, box.h / 2, box.d / 2 + 0.1) else Vector3.new(box.w / 2 + 0.1, box.h / 2, r * box.d / 8)
				for _, side in { 1, -1 } do
					local flip = if along then Vector3.new(at.X, at.Y, at.Z * side) else Vector3.new(at.X * side, at.Y, at.Z)
					part(Vector3.new(0.5, box.h - 1, 0.5), CFrame.new(box.x + flip.X, flip.Y, box.z + flip.Z), color:Lerp(Color3.new(), 0.3), Enum.Material.Metal).CanCollide = false
				end
			end
		else
			mirrored(Vector3.new(box.w, box.h, box.d), CFrame.new(box.x, box.h / 2, box.z), if box.h > 4 then RUST else CONCRETE, if box.h > 4 then Enum.Material.CorrodedMetal else Enum.Material.Concrete)
		end
	end
	for _, x in { -82, 82 } do
		for _, z in { -82, 82 } do
			lamp(x, z, Color3.fromRGB(190, 214, 255))
		end
	end
	lamp(0, -30, Color3.fromRGB(255, 176, 90))
	lamp(-28, 16, Color3.fromRGB(90, 220, 255))
	lamp(28, 16, Color3.fromRGB(255, 80, 120))
	-- burning barrels
	for _, at in { Vector3.new(-24, 0, -54), Vector3.new(60, 0, 20), Vector3.new(-66, 0, -66), Vector3.new(30, 0, 74) } do
		local barrel = mirrored(Vector3.new(3, 4, 3), CFrame.new(at.X, 2, at.Z), RUST, Enum.Material.CorrodedMetal)
		local fire = Instance.new("Fire")
		fire.Size, fire.Heat = 5, 9
		fire.Parent = barrel
		light(barrel, Color3.fromRGB(255, 130, 40), 30, 2)
	end
	neonText("DEAD RAIN", CFrame.new(0, 24, -half + 0.6) * CFrame.Angles(0, math.pi, 0), Vector3.new(70, 14, 1), Color3.fromRGB(255, 70, 60))
end

Map.Pads = { Vector3.new(-36, 0, -30), Vector3.new(-12, 0, -34), Vector3.new(12, 0, -34), Vector3.new(36, 0, -30) }
Map.PadRadius = 8

-- Returns the sign above every squad pad and the leaderboard text.
function Map.lobby(): ({ TextLabel }, TextLabel)
	reset()
	ground(64)
	walls(64)
	spawnPoint(0, 22)
	local signs = {}
	for i, at in Map.Pads do
		local disc = part(Vector3.new(0.3, Map.PadRadius * 2, Map.PadRadius * 2), CFrame.new(at.X, 0.15, at.Z) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(70, 220, 255), Enum.Material.Neon)
		disc.Shape = Enum.PartType.Cylinder
		disc.Transparency = 0.55
		disc.CanCollide = false
		mirrored(Vector3.new(18, 12, 2), CFrame.new(at.X, 6, at.Z - 11), CONCRETE, Enum.Material.Concrete)
		signs[i] = neonText("SQUAD " .. i .. "\nDraufstellen", CFrame.new(at.X, 9, at.Z - 9.8) * CFrame.Angles(0, math.pi, 0), Vector3.new(16, 6, 0.4), Color3.fromRGB(120, 230, 255))
	end
	neonText("DEAD RAIN", CFrame.new(0, 24, -58) * CFrame.Angles(0, math.pi, 0), Vector3.new(60, 12, 1), Color3.fromRGB(255, 70, 60))
	local board = neonText("BESTE ÜBERLEBENDE", CFrame.new(44, 9, 8) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(24, 15, 0.6), Color3.fromRGB(255, 214, 120))
	for _, x in { -46, 46 } do
		for _, z in { -46, 40 } do
			lamp(x, z, Color3.fromRGB(190, 214, 255))
		end
	end
	for i, color in CONTAINERS do
		mirrored(Vector3.new(20, 10, 9), CFrame.new(-50, 5, -36 + i * 18) * CFrame.Angles(0, math.rad(90 + i * 7), 0), color, Enum.Material.CorrodedMetal)
	end
	local fire = mirrored(Vector3.new(3, 3, 3), CFrame.new(0, 1.5, -2), RUST, Enum.Material.CorrodedMetal)
	local flames = Instance.new("Fire")
	flames.Size, flames.Heat = 7, 10
	flames.Parent = fire
	light(fire, Color3.fromRGB(255, 140, 50), 40, 2.5)
	return signs, board
end

return Map
