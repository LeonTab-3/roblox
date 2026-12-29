--!strict
-- Everything that moves: fire wall, dragon face, camera shake, hopping dragons and floating eggs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)

local BaseView = require(script.Parent.BaseView)
local Motion = require(script.Parent.Motion)
local Rainbow = require(script.Parent.Rainbow)
local Sounds = require(script.Parent.Sounds)
local Strikes = require(script.Parent.Strikes)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer

local BOB_DISTANCE = 90
local TAP_PART = "Anchor" -- holds the label and catches taps, so it must not move
local SHAKE_DISTANCE = 300
local WIGGLE_SECONDS = 0.45
local APPEAR_SECONDS = 0.4
local EYE_LOOKS: { [string]: { height: number, color: Color3, throat: number } } = {
	Sleep = { height = 0.8, color = Color3.fromRGB(120, 84, 30), throat = 1 },
	Stir = { height = 3.4, color = Color3.fromRGB(255, 200, 60), throat = 0.5 },
	Fire = { height = 5.5, color = Color3.fromRGB(255, 40, 20), throat = 0 },
	Rest = { height = 2, color = Color3.fromRGB(255, 160, 60), throat = 0.8 },
}

local Effects = {}

local fireParts: { { part: BasePart, x: number, height: number, phase: number } } = {}
local fireFolder: Folder
local eyes: { BasePart } = {}
local throat: BasePart
local jaw: BasePart
local jawRest: CFrame
type Pet = { base: CFrame, appearedAt: number, rig: Motion.Rig? }
local pets: { [Model]: Pet } = {}
local snore: Sound
local sleepText: TextLabel
local lastPhase = "Sleep"

local function buildFireWall()
	fireFolder = Instance.new("Folder")
	fireFolder.Name = "FireWall"
	fireFolder.Parent = Workspace
	local colors =
		{ Color3.fromRGB(255, 70, 16), Color3.fromRGB(255, 140, 30), Color3.fromRGB(255, 214, 90) }
	local count = 14
	for index = 1, count do
		local part = Instance.new("Part")
		part.Name = "Flame"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = colors[index % #colors + 1]
		part.Transparency = 1
		part.Size = Vector3.new(9, 30, Config.Dragon.fireThickness)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		if index % 3 == 1 then
			local fire = Instance.new("Fire")
			fire.Size = 26
			fire.Heat = 20
			fire.Enabled = false
			fire.Parent = part
		end
		part.Parent = fireFolder
		local x = ((index - 0.5) / count * 2 - 1) * Layout.HalfWidth
		table.insert(fireParts, { part = part, x = x, height = 18 + (index * 7) % 12, phase = index * 1.7 })
	end
end

local function updateFireWall(phase: string, elapsed: number, now: number)
	local active = phase == "Fire"
	local front = Layout.fireFrontZ(math.max(0, elapsed))
	for _, flame in fireParts do
		flame.part.Transparency = if active then 0.15 else 1
		local fire = flame.part:FindFirstChildOfClass("Fire")
		if fire then
			fire.Enabled = active
		end
		if active then
			local wobble = math.sin(now * 14 + flame.phase)
			local z = front - Config.Dragon.fireThickness / 2 + wobble * 2
			flame.part.CFrame = CFrame.new(flame.x, flame.height / 2 + wobble * 2 - 2, z)
		end
	end
end

local function updateDragon(phase: string, now: number)
	local look = EYE_LOOKS[phase] or EYE_LOOKS.Sleep
	for _, eye in eyes do
		local height = eye.Size.Y + (look.height - eye.Size.Y) * 0.2
		eye.Size = Vector3.new(eye.Size.X, height, eye.Size.Z)
		eye.Color = eye.Color:Lerp(look.color, 0.2)
	end
	throat.Transparency += (look.throat - throat.Transparency) * 0.2
	local breath = math.sin(now * 1.4) * 0.4
	local drop = if phase == "Fire" then -1.4 elseif phase == "Stir" then -0.8 else breath
	jaw.CFrame = jaw.CFrame:Lerp(jawRest * CFrame.new(0, drop, 0), 0.15)
	local isAsleep = phase == "Sleep" or phase == "Rest"
	if snore.Playing ~= isAsleep then
		snore.Playing = isAsleep
	end
	sleepText.Visible = isAsleep
	sleepText.Position = UDim2.fromScale(0.5, 0.5 + math.sin(now * 1.4) * 0.12)
	sleepText.Rotation = math.sin(now * 0.9) * 8
end

local function shakeCamera(phase: string, elapsed: number, now: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return
	end
	local strength = 0
	if phase == "Stir" then
		strength = 0.12
	elseif phase == "Fire" then
		local distance = math.abs(root.Position.Z - Layout.fireFrontZ(elapsed))
		strength = 0.5 * math.clamp(1 - distance / SHAKE_DISTANCE, 0, 1)
	end
	strength = math.max(strength, Strikes.shake() * 0.7)
	humanoid.CameraOffset = Vector3.new(math.sin(now * 41), math.sin(now * 53), 0) * strength
end

local function trackPets()
	local function track(instance: Instance)
		if instance:IsA("Model") and instance.Name == "Pet" and instance:GetAttribute("Bob") then
			pets[instance] = { base = instance:GetPivot(), appearedAt = os.clock(), rig = nil }
		end
	end
	local map = Workspace:WaitForChild("Map")
	for _, descendant in map:GetDescendants() do
		track(descendant)
	end
	map.DescendantAdded:Connect(track)
	map.DescendantRemoving:Connect(function(instance)
		pets[instance :: any] = nil
		Rainbow.remove(instance :: any)
	end)
end

-- Eggs rock gently, dragons hop. A tap makes both jiggle.
local function petOffset(model: Model, phase: number, clock: number): CFrame
	local tappedAt = BaseView.wiggles[model]
	local jiggle = 0
	if tappedAt and clock - tappedAt < WIGGLE_SECONDS then
		local left = 1 - (clock - tappedAt) / WIGGLE_SECONDS
		jiggle = math.sin((clock - tappedAt) * 45) * 0.28 * left
	end
	if model:FindFirstChild("Shell") then
		return CFrame.Angles(0, 0, math.sin(phase * 0.8) * 0.05 + jiggle)
	end
	local hop = math.abs(math.sin(phase)) * 0.35 + math.abs(jiggle) * 2
	return CFrame.new(0, hop, 0) * CFrame.Angles(0, math.sin(phase * 0.5) * 0.25, jiggle)
end

local function animatePets(now: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye, clock = camera.CFrame.Position, os.clock()
	for model, pet in pets do
		local position = pet.base.Position
		if (position - eye).Magnitude < BOB_DISTANCE then
			-- Set up late: when it was added, its parts may still have been on their way.
			if not pet.rig then
				Rainbow.add(model)
			end
			local rig = pet.rig or Motion.rig(model, TAP_PART)
			pet.rig = rig
			local rise = math.clamp((clock - pet.appearedAt) / APPEAR_SECONDS, 0, 1)
			local drop = CFrame.new(0, (1 - rise) ^ 2 * 5, 0)
			Motion.place(rig, pet.base * drop * petOffset(model, now * 3 + position.X + position.Z, clock))
		end
	end
end

local function buildSleepText()
	local gui: BillboardGui = Ui.make("BillboardGui", {
		Name = "SleepText",
		Size = UDim2.fromScale(26, 13),
		StudsOffsetWorldSpace = Vector3.new(14, 22, 0),
		MaxDistance = 700,
		Parent = jaw,
	})
	sleepText = Ui.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(1, 0.7),
		Text = "Z z z",
		Parent = gui,
	}, 2.5)
end

function Effects.start()
	local map = Workspace:WaitForChild("Map")
	local dragon = map:WaitForChild("Dragon")
	throat = dragon:WaitForChild("Throat") :: BasePart
	for _, child in dragon:GetChildren() do
		if child.Name == "Eye" then
			table.insert(eyes, child :: BasePart)
		end
	end
	jaw = dragon:WaitForChild("Jaw") :: BasePart
	jawRest = jaw.CFrame
	snore = Sounds.snoreFrom(jaw)
	buildSleepText()
	buildFireWall()
	trackPets()
end

function Effects.step(now: number, phase: string, elapsed: number)
	if phase ~= lastPhase then
		lastPhase = phase
		if phase == "Stir" then
			Sounds.play("stir")
		elseif phase == "Fire" then
			Sounds.play("roar")
			Sounds.play("whoosh")
		end
	end
	updateFireWall(phase, elapsed, now)
	updateDragon(phase, now)
	shakeCamera(phase, elapsed, now)
	animatePets(now)
end

return Effects
