--!strict
-- Rain around the camera, splashes on the floor and lightning.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Sounds = require(script.Parent.Sounds)

local Weather = {}

local random = Random.new()

local function emitter(parent: BasePart, rate: number, lifetime: number, speed: number, size: number, squash: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(170, 195, 230))
	e.Transparency = NumberSequence.new(0.45)
	e.Size = NumberSequence.new(size)
	e.Squash = NumberSequence.new(squash)
	e.Rate = rate
	e.Lifetime = NumberRange.new(lifetime)
	e.Speed = NumberRange.new(speed)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.LightEmission = 0.3
	e.LightInfluence = 0.6
	e.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	e.Parent = parent
	return e
end

local function carrier(size: Vector3): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Parent = workspace
	return p
end

function Weather.start(weak: boolean)
	local sky = carrier(Vector3.new(90, 1, 90))
	emitter(sky, if weak then 80 else 260, 0.55, 90, 0.5, 3)
	local floor = carrier(Vector3.new(70, 0.1, 70))
	local splash = emitter(floor, if weak then 20 else 70, 0.25, 0.01, 0.35, -0.7)
	splash.EmissionDirection = Enum.NormalId.Top

	-- A soft light that travels with the player, so zombies nearby are never lost in the dark.
	local lantern = carrier(Vector3.one * 0.2)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(214, 226, 255)
	glow.Range, glow.Brightness, glow.Shadows = 24, 0.25, false
	glow.Parent = lantern
	local flashIn, flash = 8, 0
	-- the camp is sunny; rain and lightning belong to the fight
	local rain = { [sky] = true, [floor] = true }
	local function weather()
		local on = workspace:GetAttribute("Mode") == "match"
		for holder in rain do
			for _, child in holder:GetChildren() do
				if child:IsA("ParticleEmitter") then
					child.Enabled = on
				end
			end
		end
	end
	weather()
	workspace:GetAttributeChangedSignal("Mode"):Connect(weather)
	local base = Lighting.ExposureCompensation
	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local at = camera.CFrame.Position
		lantern.CFrame = CFrame.new(at.X, at.Y + 3, at.Z)
		sky.CFrame = CFrame.new(at.X, at.Y + 34, at.Z)
		floor.CFrame = CFrame.new(at.X, 0.15, at.Z)
		flashIn -= dt
		if flashIn <= 0 and workspace:GetAttribute("Mode") == "match" then
			flashIn = random:NextNumber(9, 24)
			flash = 0.45
			task.delay(random:NextNumber(0.4, 1.6), function()
				Sounds.play("thunder")
			end)
		end
		flash = math.max(0, flash - dt)
		-- two quick flickers
		local strength = if flash > 0.35 or (flash > 0.1 and flash < 0.22) then 0.5 else 0
		Lighting.ExposureCompensation = base + strength
	end)
end

return Weather
