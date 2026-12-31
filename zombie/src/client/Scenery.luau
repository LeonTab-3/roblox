--!strict
-- What moves in the world: turning gates, flickering lanterns, sweeping searchlights,
-- and in the camp the dead shuffling along outside the fence. Only for the eyes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Rig = require(ReplicatedStorage.Shared.Rig)

local Scenery = {}

local random = Random.new()

type Spin = { part: BasePart, center: Vector3, offset: CFrame }
type Walker = { rig: Rig.Zombie, angle: number, radius: number, speed: number, clock: number }

-- False once the map it belonged to is gone.
local function alive(object: Instance): boolean
	local ok, result = pcall(function()
		return object:IsDescendantOf(workspace)
	end)
	return ok and result
end

function Scenery.start(weak: boolean)
	local spins: { Spin } = {}
	local sweeps: { { part: BasePart, at: CFrame } } = {}
	local lights: { Light } = {}
	local walkers: { Walker } = {}

	local function watch(object: Instance)
		local center = object:GetAttribute("Spin")
		if object:IsA("BasePart") and typeof(center) == "Vector3" then
			table.insert(spins, { part = object, center = center, offset = CFrame.new(center):ToObjectSpace(object.CFrame) })
		elseif object:IsA("BasePart") and object:GetAttribute("Sweep") then
			table.insert(sweeps, { part = object, at = object.CFrame })
		elseif object:IsA("Light") and object:GetAttribute("Flicker") then
			table.insert(lights, object)
		end
	end
	workspace.DescendantAdded:Connect(watch)
	for _, object in workspace:GetDescendants() do
		watch(object)
	end

	local crowd = Instance.new("Folder")
	crowd.Name = "Onlookers"
	crowd.Parent = workspace
	local function populate()
		local lobby = workspace:GetAttribute("Mode") == "lobby"
		if lobby and #walkers == 0 then
			for i = 1, if weak then 6 else 14 do
				local rig = Rig.zombie(if i % 6 == 0 then "brute" else "walker", i * 3, not weak)
				rig.model.Parent = crowd
				table.insert(walkers, { rig = rig, angle = i * 2.4, radius = random:NextNumber(70, 86), speed = random:NextNumber(0.02, 0.05) * (if i % 2 == 0 then 1 else -1), clock = i })
			end
		elseif not lobby then
			crowd:ClearAllChildren()
			table.clear(walkers)
		end
	end
	populate()
	workspace:GetAttributeChangedSignal("Mode"):Connect(populate)

	local now, frame = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		now += dt
		frame += 1
		for i = #spins, 1, -1 do
			local spin = spins[i]
			if not alive(spin.part) then
				table.remove(spins, i)
				continue
			end
			spin.part.CFrame = CFrame.new(spin.center) * CFrame.Angles(0, 0, now * 0.6) * spin.offset
		end
		for i, sweep in sweeps do
			if not alive(sweep.part) then
				continue
			end
			sweep.part.CFrame = sweep.at * CFrame.Angles(0, math.sin(now * 0.45 + i * 2) * 0.8, 0)
		end
		if frame % 3 == 0 then
			for i, glow in lights do
				if not alive(glow) then
					continue
				end
				local base = glow:GetAttribute("Flicker") :: number
				glow.Brightness = base * (0.92 + math.noise(now * 3, i) * 0.25)
			end
		end
		-- the far crowd only needs to move every other frame
		if frame % 2 == 0 then
			for _, walker in walkers do
				walker.angle += walker.speed * dt * 2
				walker.clock += dt
				local x, z = math.cos(walker.angle) * walker.radius, math.sin(walker.angle) * walker.radius
				local ahead = walker.angle + math.sign(walker.speed) * 0.05
				local to = Vector3.new(math.cos(ahead) * walker.radius, 0, math.sin(ahead) * walker.radius)
				Rig.pose(walker.rig, CFrame.lookAt(Vector3.new(x, 0, z), to), walker.clock, "walk")
			end
		end
	end)
end

return Scenery
