--!strict
-- Shows the attacks of the sleeping dragon: a red mark that fills up, then the hit itself.
-- The server decides who is hit; this only draws what it announced.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Juice = require(script.Parent.Juice)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local rgb = Color3.fromRGB
local WARN = rgb(255, 40, 40)
local LAVA, EMBER = rgb(255, 120, 30), rgb(255, 214, 90)
local BEAM = rgb(120, 240, 255)
local METEOR_HEIGHT = 110
local METEOR_SECONDS = 0.7
local CLAW_HEIGHT = 60
local CLAW_SECONDS = 0.35
local LINGER_SECONDS = 0.45
local HEAR_DISTANCE = 170
local SHAKE_SECONDS = 0.4

type Attack = { kind: string, x: number, z: number, halfX: number, halfZ: number, hitAt: number }
type Strike = { attack: Attack, startAt: number, folder: Folder, fill: BasePart, bodies: { BasePart }, hasHit: boolean }

local Strikes = {}

local strikes: { Strike } = {}
local shakenAt, shakePower = 0, 0

local function part(parent: Instance, properties: { [string]: any }, isRound: boolean?): BasePart
	local created = Ui.make("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.Neon,
	})
	for key, value in properties do
		created[key] = value
	end
	if isRound then
		Ui.make("SpecialMesh", { MeshType = Enum.MeshType.Sphere, Parent = created })
	end
	created.Parent = parent
	return created
end

local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- lays a cylinder on its round side

local function buildMark(folder: Folder, attack: Attack): BasePart
	local spot = CFrame.new(attack.x, 0.3, attack.z)
	if attack.kind == "meteor" then
		local size = Vector3.new(0.2, attack.halfX * 2, attack.halfX * 2)
		part(folder, { Shape = Enum.PartType.Cylinder, Size = size, CFrame = spot * FLAT, Color = WARN, Transparency = 0.65 })
		return part(folder, {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 0.1, 0.1),
			CFrame = spot * FLAT,
			Color = WARN,
			Transparency = 0.35,
		})
	end
	local size = Vector3.new(attack.halfX * 2, 0.2, attack.halfZ * 2)
	part(folder, { Size = size, CFrame = spot, Color = WARN, Transparency = 0.65 })
	return part(folder, { Size = Vector3.new(0.1, 0.3, 0.1), CFrame = spot, Color = WARN, Transparency = 0.35 })
end

local function buildBodies(folder: Folder, attack: Attack): { BasePart }
	local bodies = {}
	if attack.kind == "meteor" then
		local rock = part(folder, { Size = Vector3.new(8, 8, 8), Color = rgb(90, 40, 34), Material = Enum.Material.CrackedLava }, true)
		Ui.make("Fire", { Size = 14, Heat = 20, Color = LAVA, SecondaryColor = EMBER, Parent = rock })
		table.insert(bodies, rock)
	elseif attack.kind == "slam" then
		for index = -2, 2 do
			local size = Vector3.new(9, 34, 12)
			table.insert(bodies, part(folder, { Name = tostring(index), Size = size, Color = rgb(255, 238, 200), Material = Enum.Material.SmoothPlastic }, true))
		end
	else
		local size = Vector3.new(attack.halfX * 1.5, attack.halfX * 1.5, attack.halfZ * 2)
		table.insert(bodies, part(folder, { Size = size, Color = BEAM }))
		table.insert(bodies, part(folder, { Size = size * Vector3.new(0.5, 0.5, 1), Color = Ui.Colors.White }))
	end
	for _, body in bodies do
		body.Transparency = 1
	end
	return bodies
end

local function add(attack: Attack)
	local folder = Ui.make("Folder", { Name = "Strike", Parent = Workspace })
	table.insert(strikes, {
		attack = attack,
		startAt = Workspace:GetServerTimeNow(),
		folder = folder,
		fill = buildMark(folder, attack),
		bodies = buildBodies(folder, attack),
		hasHit = false,
	})
end

local function moveMark(strike: Strike, now: number)
	local attack = strike.attack
	local share = math.clamp((now - strike.startAt) / math.max(0.1, attack.hitAt - strike.startAt), 0.02, 1)
	if attack.kind == "meteor" then
		strike.fill.Size = Vector3.new(0.3, attack.halfX * 2 * share, attack.halfX * 2 * share)
	else
		-- Slams close in from both sides, beams widen from the middle.
		local shareX = if attack.kind == "beam" then share else 1
		local shareZ = if attack.kind == "slam" then share else 1
		strike.fill.Size = Vector3.new(attack.halfX * 2 * shareX, 0.3, attack.halfZ * 2 * shareZ)
	end
	strike.fill.Transparency = 0.35 + math.sin(now * 18) * 0.12
end

local function moveBodies(strike: Strike, now: number)
	local attack, left = strike.attack, strike.attack.hitAt - now
	if attack.kind == "meteor" then
		local fall = math.clamp(left / METEOR_SECONDS, 0, 1)
		local rock = strike.bodies[1]
		rock.Transparency = if left < METEOR_SECONDS then 0 else 1
		rock.CFrame = CFrame.new(attack.x + fall * 24, 2 + fall * METEOR_HEIGHT, attack.z - fall * 40)
			* CFrame.Angles(now * 6, now * 4, 0)
	elseif attack.kind == "slam" then
		local fall = math.clamp(left / CLAW_SECONDS, 0, 1)
		for index, claw in strike.bodies do
			claw.Transparency = if left < CLAW_SECONDS then 0 else 1
			claw.CFrame = CFrame.new((index - 3) * 15, 12 + fall * CLAW_HEIGHT, attack.z) * CFrame.Angles(0.25, 0, 0)
		end
	else
		for _, ray in strike.bodies do
			ray.Transparency = if left <= 0 then 0.15 - left / LINGER_SECONDS * 0.8 else 1
			ray.CFrame = CFrame.new(attack.x, 5, attack.z)
		end
	end
end

local function hit(strike: Strike)
	strike.hasHit = true
	local attack = strike.attack
	local position = Vector3.new(attack.x, 2, attack.z)
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - position).Magnitude else 0
	if distance > HEAR_DISTANCE then
		return
	end
	local nearness = 1 - distance / HEAR_DISTANCE
	shakenAt, shakePower = os.clock(), math.max(shakePower * 0.5, nearness)
	Sounds.play(if attack.kind == "beam" then "zap" else "impact")
	Juice.burst(position, if attack.kind == "beam" then BEAM else LAVA, 26)
	if attack.kind == "slam" then
		for _, x in { -26, 26 } do
			Juice.burst(Vector3.new(x, 2, attack.z), EMBER, 18)
		end
	end
end

-- How strongly the camera shakes right now, from 0 to about 1.
function Strikes.shake(): number
	local left = 1 - (os.clock() - shakenAt) / SHAKE_SECONDS
	return if left > 0 then left * shakePower else 0
end

function Strikes.step(now: number)
	local remaining = {}
	for _, strike in strikes do
		if now >= strike.attack.hitAt + LINGER_SECONDS then
			strike.folder:Destroy()
			continue
		end
		moveMark(strike, now)
		moveBodies(strike, now)
		if not strike.hasHit and now >= strike.attack.hitAt then
			hit(strike)
		end
		table.insert(remaining, strike)
	end
	strikes = remaining
end

function Strikes.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Attack") :: RemoteEvent
	remote.OnClientEvent:Connect(function(attacks: { Attack })
		local camera, isNear = Workspace.CurrentCamera, false
		for _, attack in attacks do
			add(attack)
			local offset = if camera then camera.CFrame.Position - Vector3.new(attack.x, 2, attack.z) else Vector3.zero
			isNear = isNear or offset.Magnitude < HEAR_DISTANCE
		end
		if isNear then
			Sounds.play("warning")
		end
	end)
end

return Strikes
