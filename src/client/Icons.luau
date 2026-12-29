--!strict
-- Little 3D icons made from plain parts and shown in ViewportFrames. No uploaded images needed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Models = require(ReplicatedStorage.Shared.Models)

local Ui = require(script.Parent.Ui)

local Icons = {}

local rgb = Color3.fromRGB
local GOLD, DARK_GOLD = rgb(255, 206, 56), rgb(236, 154, 30)
local WHITE = Color3.new(1, 1, 1)

type Shape = "ball" | "box" | "disc" | "wedge"

-- Every icon is built around the origin, about 4 studs big, and is seen from the front (-Z),
-- so +X is on the left.
local function add(model: Model, shape: Shape, size: Vector3, cframe: CFrame, color: Color3)
	local part: BasePart = if shape == "wedge" then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored = true
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = cframe
	if shape == "ball" then
		Ui.make("SpecialMesh", { MeshType = Enum.MeshType.Sphere, Parent = part })
	elseif shape == "disc" then
		-- Cylinders lie along X; turned so the round side faces the camera. Size is (w, h, depth).
		(part :: Part).Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(size.Z, size.Y, size.X)
		part.CFrame = cframe * CFrame.Angles(0, math.pi / 2, 0)
	end
	part.Parent = model
end

local function at(x: number, y: number, z: number, roll: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, 0, roll or 0)
end

local BUILDERS: { [string]: (Model) -> () } = {
	chest = function(m)
		add(m, "box", Vector3.new(4.2, 1.9, 2.6), at(0, -0.9, 0), rgb(168, 98, 52))
		add(m, "box", Vector3.new(4, 0.9, 2.4), at(0, 0.2, 0), GOLD)
		for index = -1, 1 do
			add(m, "ball", Vector3.new(1.5, 1.2, 1.5), at(index * 1.1, 0.7, -0.4), if index == 0 then GOLD else DARK_GOLD)
		end
		add(m, "box", Vector3.new(4.3, 1.3, 0.8), CFrame.new(0, 1.7, 1.2) * CFrame.Angles(0.5, 0, 0), rgb(190, 116, 62))
		for _, side in { -1, 1 } do
			add(m, "box", Vector3.new(0.5, 2, 2.75), at(side * 1.6, -0.9, 0), DARK_GOLD)
		end
		add(m, "box", Vector3.new(0.9, 0.9, 0.3), at(0, -0.5, -1.4), rgb(255, 232, 130))
	end,
	potion = function(m)
		add(m, "ball", Vector3.new(3.4, 3.2, 3), at(0, -0.6, 0), rgb(120, 214, 255))
		add(m, "ball", Vector3.new(2.7, 1.9, 2.8), at(0, -1, -0.3), rgb(40, 130, 255))
		add(m, "box", Vector3.new(1.2, 1.3, 1.2), at(0, 1.2, 0), rgb(190, 236, 255))
		add(m, "box", Vector3.new(1.7, 0.4, 1.7), at(0, 1.7, 0), WHITE)
		add(m, "box", Vector3.new(1, 0.7, 1), at(0, 2.1, 0), rgb(176, 112, 62))
		add(m, "ball", Vector3.new(0.7, 1.1, 0.3), at(0.9, -0.1, -1.4, 0.4), WHITE)
	end,
	feather = function(m)
		add(m, "box", Vector3.new(0.24, 4.6, 0.24), at(0, -0.2, 0, -0.5), rgb(236, 226, 200))
		for index = 0, 5 do
			local along = CFrame.new(0, -0.2, 0) * CFrame.Angles(0, 0, -0.5) * CFrame.new(0, index * 0.62 - 0.9, 0)
			local width = 1.7 - math.abs(index - 2) * 0.24
			local color = WHITE:Lerp(rgb(120, 230, 150), index / 6)
			add(m, "ball", Vector3.new(width, 0.9, 0.4), along * CFrame.new(width * 0.42, 0, 0) * CFrame.Angles(0, 0, 0.6), color)
			add(m, "ball", Vector3.new(width, 0.9, 0.4), along * CFrame.new(-width * 0.42, 0, 0) * CFrame.Angles(0, 0, -0.6), color)
		end
	end,
	crown = function(m)
		add(m, "box", Vector3.new(3.8, 1.1, 0.9), at(0, -1.1, 0), GOLD)
		add(m, "box", Vector3.new(3.9, 0.4, 1), at(0, -1.6, 0), DARK_GOLD)
		for index = -1, 1 do
			local height = if index == 0 then 2.4 else 1.9
			add(m, "box", Vector3.new(1, height, 0.8), at(index * 1.4, height / 2 - 0.8, 0), GOLD)
			local gem = if index == 0 then rgb(255, 80, 110) else rgb(90, 190, 255)
			add(m, "ball", Vector3.new(0.9, 0.9, 0.9), at(index * 1.4, height - 0.5, 0), gem)
		end
		add(m, "ball", Vector3.new(0.7, 0.7, 0.4), at(0, -1.05, -0.45), rgb(255, 80, 110))
	end,
	magnet = function(m)
		for index = 0, 6 do
			local angle = math.pi * index / 6
			local spot = CFrame.new(math.cos(angle) * 1.35, 0.3 + math.sin(angle) * 1.35, 0) * CFrame.Angles(0, 0, angle)
			add(m, "box", Vector3.new(1.1, 0.95, 1), spot, rgb(240, 70, 80))
		end
		for _, side in { -1, 1 } do
			add(m, "box", Vector3.new(1.1, 1.4, 1), at(side * 1.35, -0.6, 0), rgb(240, 70, 80))
			add(m, "box", Vector3.new(1.15, 0.8, 1.05), at(side * 1.35, -1.6, 0), rgb(236, 240, 248))
		end
	end,
	coin = function(m)
		add(m, "disc", Vector3.new(4, 4, 0.6), at(0, 0, 0), DARK_GOLD)
		add(m, "disc", Vector3.new(3.2, 3.2, 0.7), at(0, 0, -0.05), GOLD)
		add(m, "box", Vector3.new(0.5, 2.3, 0.3), at(0, 0, -0.45), DARK_GOLD)
		for _, y in { 0.8, 0, -0.8 } do
			add(m, "box", Vector3.new(1.5, 0.42, 0.3), at(0, y, -0.5), DARK_GOLD)
		end
		add(m, "box", Vector3.new(0.42, 0.7, 0.3), at(0.56, 0.42, -0.5), DARK_GOLD)
		add(m, "box", Vector3.new(0.42, 0.7, 0.3), at(-0.56, -0.42, -0.5), DARK_GOLD)
	end,
	arrow = function(m)
		for _, side in { -1, 1 } do
			add(m, "box", Vector3.new(2.7, 1.1, 1), at(side * 0.85, 1, 0, side * -0.785), rgb(150, 255, 110))
		end
		add(m, "box", Vector3.new(1.2, 3, 1), at(0, -0.6, 0.1), rgb(110, 226, 84))
	end,
	book = function(m)
		add(m, "box", Vector3.new(3.2, 3.8, 0.4), at(0.1, 0, 0.5), rgb(40, 110, 210))
		add(m, "box", Vector3.new(2.9, 3.5, 0.8), at(0.2, 0, 0), rgb(255, 250, 232))
		add(m, "box", Vector3.new(3.2, 3.8, 0.3), at(0.1, 0, -0.5), rgb(80, 160, 255))
		add(m, "box", Vector3.new(0.6, 3.8, 1.3), at(-1.5, 0, 0), rgb(40, 110, 210))
		add(m, "ball", Vector3.new(1.3, 1.7, 0.4), at(0.3, 0.1, -0.7), GOLD)
	end,
	flame = function(m)
		add(m, "ball", Vector3.new(3, 3.2, 1.6), at(0, -0.6, 0.2), rgb(255, 92, 40))
		add(m, "ball", Vector3.new(1.5, 3, 1.2), at(0.3, 0.9, 0.2, 0.2), rgb(255, 92, 40))
		add(m, "ball", Vector3.new(1.1, 2.2, 1), at(-0.95, 0.3, 0.2, 0.25), rgb(255, 92, 40))
		add(m, "ball", Vector3.new(2, 2.4, 1), at(0, -0.8, -0.5), rgb(255, 176, 40))
		add(m, "ball", Vector3.new(1.1, 1.5, 0.8), at(0, -1.1, -0.9), rgb(255, 240, 140))
	end,
	gem = function(m)
		add(m, "box", Vector3.new(2.5, 2.5, 1.2), at(0, 0, 0, math.pi / 4), rgb(70, 200, 255))
		add(m, "box", Vector3.new(1.6, 1.6, 1.4), at(0, 0.25, -0.1, math.pi / 4), rgb(150, 232, 255))
		add(m, "ball", Vector3.new(0.6, 0.6, 0.3), at(-0.5, 0.75, -0.9), WHITE)
	end,
	gear = function(m)
		for index = 0, 3 do
			add(m, "box", Vector3.new(4, 0.95, 0.8), at(0, 0, 0, index * math.pi / 4), rgb(176, 186, 206))
		end
		add(m, "disc", Vector3.new(3, 3, 0.9), at(0, 0, -0.1), rgb(206, 214, 230))
		add(m, "disc", Vector3.new(1.2, 1.2, 1), at(0, 0, -0.2), rgb(90, 98, 124))
	end,
	suit = function(m)
		add(m, "box", Vector3.new(2.5, 3.2, 1.2), at(0, -0.2, 0), rgb(255, 120, 50))
		for _, side in { -1, 1 } do
			add(m, "box", Vector3.new(0.95, 2.5, 1), at(side * 1.6, 0.1, 0, side * 0.3), rgb(240, 96, 40))
			add(m, "box", Vector3.new(0.9, 0.3, 0.2), at(side * 0.7, -0.9, -0.65), rgb(255, 230, 120))
		end
		add(m, "box", Vector3.new(0.3, 3.2, 0.2), at(0, -0.2, -0.65), rgb(255, 230, 120))
		add(m, "ball", Vector3.new(1.5, 0.9, 1.3), at(0, 1.5, 0), rgb(90, 60, 60))
	end,
	boot = function(m)
		add(m, "box", Vector3.new(1.5, 2.6, 1.6), at(-0.6, 0.6, 0), rgb(80, 180, 255))
		add(m, "ball", Vector3.new(3, 1.7, 1.7), at(0.3, -0.9, 0), rgb(80, 180, 255))
		add(m, "box", Vector3.new(3.2, 0.5, 1.8), at(0.2, -1.7, 0), WHITE)
		add(m, "box", Vector3.new(1.8, 0.6, 1.8), at(-0.6, 1.7, 0), WHITE)
		add(m, "wedge", Vector3.new(0.3, 1.1, 1.4), CFrame.new(-1.5, 0.8, -0.2) * CFrame.Angles(0, 1.57, 0.3), GOLD)
	end,
	backpack = function(m)
		add(m, "ball", Vector3.new(3.2, 3.8, 2), at(0, 0, 0), rgb(214, 128, 66))
		add(m, "box", Vector3.new(2.8, 2, 1.6), at(0, -0.7, -0.1), rgb(214, 128, 66))
		add(m, "box", Vector3.new(1.9, 1.4, 0.8), at(0, -0.9, -0.9), rgb(244, 168, 96))
		add(m, "box", Vector3.new(1.9, 0.35, 0.9), at(0, -0.2, -0.95), rgb(160, 90, 46))
		add(m, "ball", Vector3.new(0.5, 0.5, 0.4), at(0, -0.4, -1.4), GOLD)
	end,
	clover = function(m)
		for index = 0, 3 do
			local angle = index * math.pi / 2 + math.pi / 4
			local spot = at(math.cos(angle) * 1.05, 0.4 + math.sin(angle) * 1.05, 0)
			add(m, "ball", Vector3.new(1.95, 1.95, 0.8), spot, rgb(84, 208, 84))
		end
		add(m, "ball", Vector3.new(0.7, 0.7, 0.9), at(0, 0.4, -0.1), rgb(160, 246, 130))
		add(m, "box", Vector3.new(0.35, 1.8, 0.4), at(0.3, -1.3, 0.1, 0.3), rgb(56, 160, 66))
	end,
	gift = function(m)
		add(m, "box", Vector3.new(3.2, 2.4, 2.4), at(0, -0.7, 0), rgb(255, 96, 120))
		add(m, "box", Vector3.new(3.6, 0.9, 2.8), at(0, 0.8, 0), rgb(255, 126, 146))
		add(m, "box", Vector3.new(0.8, 3.4, 2.9), at(0, -0.3, -0.05), GOLD)
		for _, side in { -1, 1 } do
			add(m, "ball", Vector3.new(1.5, 0.9, 0.8), at(side * 0.7, 1.75, 0, side * 0.45), GOLD)
		end
		add(m, "ball", Vector3.new(0.6, 0.6, 0.9), at(0, 1.5, 0), DARK_GOLD)
	end,
	egg = function(m)
		add(m, "ball", Vector3.new(3, 3.9, 3), at(0, 0, 0), rgb(255, 236, 200))
		for _, spot in { { 0.7, 0.8 }, { -0.8, 0.1 }, { 0.5, -0.9 } } do
			add(m, "ball", Vector3.new(0.9, 0.9, 0.5), at(spot[1], spot[2], -1.25), rgb(255, 130, 90))
		end
		for index = 0, 3 do
			local lean = if index % 2 == 0 then 0.8 else -0.8
			add(m, "box", Vector3.new(0.8, 0.18, 0.3), at(-0.9 + index * 0.55, 0.45, -1.5, lean), rgb(90, 56, 48))
		end
	end,
	nest = function(m)
		add(m, "ball", Vector3.new(2, 2.7, 2), at(0.7, 0.5, 0), rgb(110, 190, 255))
		add(m, "ball", Vector3.new(2, 2.7, 2), at(-0.8, 0.4, -0.3), rgb(255, 150, 90))
		add(m, "ball", Vector3.new(4.2, 1.9, 3), at(0, -1.1, 0), rgb(214, 166, 88))
		for index = -1, 1 do
			add(m, "ball", Vector3.new(1.7, 0.5, 0.5), at(index * 1.2, -1, -1.4, index * 0.2), rgb(240, 200, 116))
		end
	end,
	heart = function(m)
		for _, side in { -1, 1 } do
			add(m, "ball", Vector3.new(2.3, 2.3, 1.4), at(side * 0.85, 0.7, 0), rgb(255, 92, 130))
			add(m, "box", Vector3.new(1.9, 1.9, 1), at(side * 0.1, -0.45, 0, math.pi / 4), rgb(255, 92, 130))
		end
		add(m, "ball", Vector3.new(0.8, 0.6, 0.4), at(1, 1.1, -0.7), rgb(255, 214, 224))
	end,
	shield = function(m)
		add(m, "box", Vector3.new(3.2, 2.2, 0.7), at(0, 0.6, 0), rgb(72, 170, 255))
		add(m, "box", Vector3.new(2.26, 2.26, 0.7), at(0, -0.5, 0, math.pi / 4), rgb(72, 170, 255))
		add(m, "box", Vector3.new(2.3, 1.5, 0.5), at(0, 0.6, -0.3), rgb(150, 214, 255))
		add(m, "box", Vector3.new(1.62, 1.62, 0.5), at(0, -0.2, -0.3, math.pi / 4), rgb(150, 214, 255))
		add(m, "ball", Vector3.new(1.1, 1.1, 0.5), at(0, 0.2, -0.6), GOLD)
	end,
	star = function(m)
		for index = 0, 4 do
			local angle = math.pi / 2 + index * math.pi * 2 / 5
			local spot = at(math.cos(angle) * 1.15, math.sin(angle) * 1.15, 0, angle + math.pi / 4)
			add(m, "box", Vector3.new(1.35, 1.35, 0.9), spot, GOLD)
		end
		add(m, "ball", Vector3.new(2.5, 2.5, 1.2), at(0, 0, 0), GOLD)
		add(m, "ball", Vector3.new(0.7, 0.7, 0.4), at(0.5, 0.6, -0.7), rgb(255, 246, 200))
	end,
	moon = function(m)
		add(m, "ball", Vector3.new(3.8, 3.8, 2), at(0, 0, 0), rgb(255, 120, 110))
		add(m, "ball", Vector3.new(0.9, 0.9, 0.4), at(-0.7, 0.6, -0.9), rgb(222, 80, 86))
		add(m, "ball", Vector3.new(0.6, 0.6, 0.4), at(0.7, -0.4, -0.95), rgb(222, 80, 86))
	end,
	note = function(m)
		for _, side in { -1, 1 } do
			add(m, "ball", Vector3.new(1.3, 1, 0.8), at(side * 1.1 - 0.3, -1.3, 0), rgb(172, 120, 255))
			add(m, "box", Vector3.new(0.35, 2.7, 0.4), at(side * 1.1 + 0.15, 0, 0), rgb(172, 120, 255))
		end
		add(m, "box", Vector3.new(2.55, 0.7, 0.5), at(0.15, 1.3, 0), rgb(200, 160, 255))
	end,
	speaker = function(m)
		add(m, "box", Vector3.new(1.2, 1.5, 1), at(1.2, 0, 0), rgb(72, 176, 255))
		add(m, "ball", Vector3.new(1.7, 3.4, 1.4), at(0.2, 0, 0), rgb(110, 200, 255))
		add(m, "box", Vector3.new(0.35, 1.2, 0.4), at(-1.1, 0, 0), WHITE)
		add(m, "box", Vector3.new(0.35, 2.3, 0.4), at(-1.8, 0, 0), WHITE)
	end,
}

local function viewport(model: Model, parent: Instance, camera: CFrame, properties: { [string]: any }): ViewportFrame
	local frame: ViewportFrame = Ui.make("ViewportFrame", {
		BackgroundTransparency = 1,
		Ambient = rgb(200, 196, 206),
		LightColor = WHITE,
		LightDirection = Vector3.new(0.4, -1, 0.7),
	})
	for key, value in properties do
		(frame :: any)[key] = value
	end
	model.Parent = frame
	local eye = Instance.new("Camera")
	eye.FieldOfView = 34
	eye.CFrame = camera
	eye.Parent = frame
	frame.CurrentCamera = eye
	frame.Parent = parent
	return frame
end

-- A speaker that is crossed out.
BUILDERS.hush = function(m)
	BUILDERS.speaker(m)
	add(m, "box", Vector3.new(0.6, 5, 0.5), at(0, 0, -1.6, 0.785), rgb(240, 70, 80))
end

function Icons.add(name: string, parent: Instance, properties: { [string]: any }): ViewportFrame
	local model = Instance.new("Model")
	BUILDERS[name](model)
	return viewport(model, parent, CFrame.lookAt(Vector3.new(2.6, 1.6, -7.6), Vector3.new(0, 0, 0)), properties)
end

function Icons.dragon(species: Config.Species, mutation: string?, parent: Instance, properties: { [string]: any })
	-- Big and small species fill the picture equally.
	local scale = Models.scaleOf(species)
	local camera = CFrame.lookAt(Vector3.new(3.6, 3.7, -9.2) * scale, Vector3.new(0, 1.95, 0) * scale)
	return viewport(Models.dragonling(species, mutation), parent, camera, properties)
end

function Icons.egg(species: Config.Species, parent: Instance, properties: { [string]: any })
	local camera = CFrame.lookAt(Vector3.new(1.6, 2.4, -7), Vector3.new(0, 1.55, 0))
	return viewport(Models.egg(species), parent, camera, properties)
end

return Icons
