--!strict
-- Flat icons from Microsoft's Fluent Emoji set (MIT licence), uploaded for this game.
-- Dragons and eggs are still drawn from their 3D models.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Models = require(ReplicatedStorage.Shared.Models)

local Ui = require(script.Parent.Ui)

local Icons = {}

local rgb = Color3.fromRGB

local IMAGES: { [string]: number } = {
	arrow = 78397162807176,
	backpack = 140478980696592,
	book = 122671872029257,
	boot = 94526420718733,
	chest = 109526759598328,
	clover = 78452790725862,
	coin = 101211123294030,
	crown = 83389691017316,
	donate = 138921932700255,
	dragon = 76271947842297,
	egg = 104791112108029,
	feather = 122533013125659,
	flame = 87790053498959,
	gear = 131623896587522,
	gem = 120214745189598,
	gift = 108160180214659,
	hammer = 100300741861443,
	heart = 87389223176245,
	hush = 85300604761952,
	magnet = 89742607831201,
	moon = 115479539395362,
	nest = 97421661431817,
	note = 126683697882884,
	pin = 92279457157311,
	potion = 98085551453092,
	shadow = 140245567958416,
	shield = 140351331396081,
	shop = 126844310018448,
	speaker = 76940560130918,
	star = 120288471482687,
	suit = 80093604030299,
	timer = 115363467712384,
	title = 102009413613161,
	trophy = 132104742207803,
}

-- `properties` give the box; the picture keeps its shape inside it.
function Icons.add(name: string, parent: Instance, properties: { [string]: any }): ImageLabel
	local image: ImageLabel = Ui.make("ImageLabel", {
		BackgroundTransparency = 1,
		Image = "rbxassetid://" .. assert(IMAGES[name], `no icon called {name}`),
		ScaleType = Enum.ScaleType.Fit,
	})
	for key, value in properties do
		(image :: any)[key] = value
	end
	image.Parent = parent
	return image
end

local function viewport(model: Model, parent: Instance, camera: CFrame, properties: { [string]: any }): ViewportFrame
	local frame: ViewportFrame = Ui.make("ViewportFrame", {
		BackgroundTransparency = 1,
		Ambient = rgb(200, 196, 206),
		LightColor = Color3.new(1, 1, 1),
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

function Icons.dragon(species: Config.Species, mutation: string?, parent: Instance, properties: { [string]: any })
	-- Big and small species fill the picture equally.
	local scale = Models.scaleOf(species)
	local camera = CFrame.lookAt(Vector3.new(3.6, 3.7, -9.6) * scale, Vector3.new(0, 2.1, 0) * scale)
	return viewport(Models.dragonling(species, mutation), parent, camera, properties)
end

function Icons.egg(species: Config.Species, parent: Instance, properties: { [string]: any })
	local camera = CFrame.lookAt(Vector3.new(1.6, 2.4, -7), Vector3.new(0, 1.55, 0))
	return viewport(Models.egg(species), parent, camera, properties)
end

return Icons
