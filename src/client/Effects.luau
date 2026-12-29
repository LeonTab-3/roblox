--!strict
-- Everything that only looks good: fire wall, dragon face, camera shake, idle dragons, sky.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)

local Sounds = require(script.Parent.Sounds)

local player = Players.LocalPlayer
local world = ReplicatedStorage:WaitForChild("WorldState")

local BOB_DISTANCE = 130
local SHAKE_DISTANCE = 300
local NORMAL_SKY = Lighting.OutdoorAmbient
local BLOOD_SKY = Color3.fromRGB(150, 30, 40)
local EYE_LOOKS = {
	Sleep = { height = 0.8, color = Color3.fromRGB(120, 84, 30), throat = 1 },
	Stir = { height = 3.4, color = Color3.fromRGB(255, 200, 60), throat = 0.5 },
	Fire = { height = 5.5, color = Color3.fromRGB(255, 40, 20), throat = 0 },
	Rest = { height = 2, color = Color3.fromRGB(255, 160, 60), throat = 0.8 },
}

local Effects = {}

local fireParts: { { part: BasePart, x: number, height: number, phase: number } } = {}
local fireFolder: Folder
local dragon: Instance
local jaw: BasePart
local jawRest: CFrame
local baseCFrames: { [Model]: CFrame } = {}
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
	for _, child in dragon:GetChildren() do
		if child.Name == "Eye" and child:IsA("BasePart") then
			local height = child.Size.Y + (look.height - child.Size.Y) * 0.2
			child.Size = Vector3.new(child.Size.X, height, child.Size.Z)
			child.Color = child.Color:Lerp(look.color, 0.2)
		elseif child.Name == "Throat" and child:IsA("BasePart") then
			child.Transparency += (look.throat - child.Transparency) * 0.2
		end
	end
	local breath = math.sin(now * 1.4) * 0.4
	local drop = if phase == "Fire" then -1.4 elseif phase == "Stir" then -0.8 else breath
	jaw.CFrame = jaw.CFrame:Lerp(jawRest * CFrame.new(0, drop, 0), 0.15)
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
	humanoid.CameraOffset = Vector3.new(math.sin(now * 41), math.sin(now * 53), 0) * strength
end

local function trackPets()
	local function track(instance: Instance)
		if instance:IsA("Model") and instance.Name == "Pet" and instance:GetAttribute("Bob") then
			baseCFrames[instance] = instance:GetPivot()
		end
	end
	local map = Workspace:WaitForChild("Map")
	for _, descendant in map:GetDescendants() do
		track(descendant)
	end
	map.DescendantAdded:Connect(track)
	map.DescendantRemoving:Connect(function(instance)
		baseCFrames[instance :: any] = nil
	end)
end

local function animatePets(now: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	for model, base in baseCFrames do
		if (base.Position - eye).Magnitude < BOB_DISTANCE then
			local phase = now * 3 + base.Position.X + base.Position.Z
			local hop = math.abs(math.sin(phase)) * 0.35
			model:PivotTo(base * CFrame.new(0, hop, 0) * CFrame.Angles(0, math.sin(phase * 0.5) * 0.25, 0))
		end
	end
end

local function updateSky(now: number)
	local isBloodMoon = now < ((world:GetAttribute("BloodMoonUntil") or 0) :: number)
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(if isBloodMoon then BLOOD_SKY else NORMAL_SKY, 0.03)
end

function Effects.start()
	local map = Workspace:WaitForChild("Map")
	dragon = map:WaitForChild("Dragon")
	jaw = dragon:WaitForChild("Jaw") :: BasePart
	jawRest = jaw.CFrame
	buildFireWall()
	trackPets()
end

function Effects.step(now: number)
	local phase = (world:GetAttribute("Phase") or "Sleep") :: string
	local elapsed = now - ((world:GetAttribute("PhaseStart") or now) :: number)
	if phase ~= lastPhase then
		lastPhase = phase
		if phase == "Stir" then
			Sounds.play("stir")
		elseif phase == "Fire" then
			Sounds.play("roar")
		end
	end
	updateFireWall(phase, elapsed, now)
	updateDragon(phase, now)
	shakeCamera(phase, elapsed, now)
	animatePets(now)
	updateSky(now)
end

return Effects
