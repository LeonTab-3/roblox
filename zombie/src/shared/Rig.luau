--!strict
-- Zombies and guns are built from parts in code, so the place needs no uploaded models.
local Config = require(script.Parent.Config)

local Rig = {}

local function part(model: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = name == "Head" or name == "Body"
	p.CastShadow = size.Magnitude > 1.5
	p.Parent = model
	return p
end

local SKINS = {
	Color3.fromRGB(122, 138, 108),
	Color3.fromRGB(140, 132, 118),
	Color3.fromRGB(105, 122, 112),
	Color3.fromRGB(150, 140, 130),
}
local CLOTHES = {
	Color3.fromRGB(52, 58, 72),
	Color3.fromRGB(80, 40, 36),
	Color3.fromRGB(62, 66, 48),
	Color3.fromRGB(70, 70, 74),
}
local BLOOD = Color3.fromRGB(92, 12, 14)
local BONE = Color3.fromRGB(205, 196, 170)

-- A joint group is moved as one piece: `pivot` relative to the feet, parts relative to the pivot.
export type Group = { pivot: CFrame, parts: { { part: BasePart, offset: CFrame } } }
export type Zombie = { model: Model, groups: { [string]: Group }, scale: number, kind: string }

function Rig.zombie(kindId: string, variant: number): Zombie
	local kind = Config.ZombieById[kindId]
	local s = kind.scale
	local skin = SKINS[variant % #SKINS + 1]
	local cloth = CLOTHES[(variant // 4) % #CLOTHES + 1]
	if kindId == "spitter" then
		skin = Color3.fromRGB(118, 160, 70)
	elseif kindId == "exploder" then
		skin = Color3.fromRGB(176, 112, 80)
	elseif kindId == "screamer" then
		skin = Color3.fromRGB(186, 176, 180)
	elseif kindId == "boss" then
		skin, cloth = Color3.fromRGB(104, 84, 90), Color3.fromRGB(40, 30, 30)
	end
	local model = Instance.new("Model")
	model.Name = kindId
	local groups: { [string]: Group } = {}

	local function group(name: string, pivot: Vector3): (string, Vector3, Vector3, Color3, Enum.Material, CFrame?, Enum.PartType?, string?) -> ()
		local g: Group = { pivot = CFrame.new(pivot * s), parts = {} }
		groups[name] = g
		return function(partName, size, at, color, material, turn, shape, _)
			local offset = CFrame.new(at * s) * (turn or CFrame.identity)
			local p = part(model, partName, size * s, g.pivot * offset, color, material, shape)
			table.insert(g.parts, { part = p, offset = offset })
		end
	end

	local fat = if kindId == "exploder" then 1.55 elseif kindId == "brute" or kindId == "boss" then 1.35 else 1
	local torso = group("torso", Vector3.new(0, 2.1, 0))
	torso("Body", Vector3.new(1.7 * fat, 1.9, 0.95 * fat), Vector3.new(0, 0.95, 0), cloth, Enum.Material.Fabric)
	torso("Hips", Vector3.new(1.4 * fat, 0.55, 0.85), Vector3.new(0, 0.05, 0), cloth, Enum.Material.Fabric)
	torso("Wound", Vector3.new(0.55, 0.75, 0.08), Vector3.new(0.3, 0.9, -0.48 * fat), BLOOD, Enum.Material.Glass)
	for i = 0, 2 do
		torso("Rib", Vector3.new(0.5, 0.08, 0.1), Vector3.new(0.3, 0.68 + i * 0.22, -0.52 * fat), BONE, Enum.Material.SmoothPlastic)
	end
	torso("Shoulders", Vector3.new(2.1 * fat, 0.45, 0.8), Vector3.new(0, 1.75, 0), skin, Enum.Material.Slate)

	local head = group("head", Vector3.new(0, 4.2, -0.05))
	head("Head", Vector3.new(1, 1.1, 1), Vector3.new(0, 0.45, 0), skin, Enum.Material.Slate)
	head("Jaw", Vector3.new(0.72, 0.26, 0.6), Vector3.new(0.05, -0.2, -0.24), skin, Enum.Material.Slate, CFrame.Angles(math.rad(-16), 0, math.rad(6)))
	head("Mouth", Vector3.new(0.56, 0.22, 0.1), Vector3.new(0, 0.1, -0.49), BLOOD, Enum.Material.Glass)
	for i = -2, 2 do
		head("Tooth", Vector3.new(0.07, 0.13, 0.05), Vector3.new(i * 0.11, 0.16 - (i % 2) * 0.04, -0.54), BONE, Enum.Material.SmoothPlastic)
	end
	local eye = if kindId == "boss" then Color3.fromRGB(255, 40, 30) elseif variant % 3 == 0 then Color3.fromRGB(255, 190, 60) else Color3.fromRGB(225, 235, 190)
	for _, x in { -0.22, 0.22 } do
		head("Socket", Vector3.new(0.27, 0.21, 0.06), Vector3.new(x, 0.54, -0.5), Color3.fromRGB(30, 18, 20), Enum.Material.SmoothPlastic)
		head("Eye", Vector3.new(0.11, 0.09, 0.05), Vector3.new(x, 0.54, -0.54), eye, Enum.Material.Neon)
	end
	head("Hair", Vector3.new(1.04, 0.2, 0.9), Vector3.new(0, 1.02, 0.08), Color3.fromRGB(32, 26, 22), Enum.Material.Fabric)

	for side, x in { armL = -1.2, armR = 1.2 } :: { [string]: number } do
		local arm = group(side, Vector3.new(x * fat, 3.75, 0))
		arm("Upper", Vector3.new(0.52 * fat, 1.15, 0.52 * fat), Vector3.new(0, -0.5, 0), cloth, Enum.Material.Fabric)
		arm("Fore", Vector3.new(0.4 * fat, 1.1, 0.4 * fat), Vector3.new(0, -1.55, 0), skin, Enum.Material.Slate)
		arm("Hand", Vector3.new(0.42, 0.34, 0.3), Vector3.new(0, -2.22, 0), skin, Enum.Material.Slate)
		for finger = -1, 1 do
			arm("Claw", Vector3.new(0.08, 0.34, 0.08), Vector3.new(finger * 0.13, -2.5, -0.05), Color3.fromRGB(45, 30, 28), Enum.Material.SmoothPlastic)
		end
	end
	for side, x in { legL = -0.45, legR = 0.45 } :: { [string]: number } do
		local leg = group(side, Vector3.new(x * fat, 2.1, 0))
		leg("Thigh", Vector3.new(0.65, 1.05, 0.65), Vector3.new(0, -0.5, 0), cloth, Enum.Material.Fabric)
		leg("Shin", Vector3.new(0.52, 1, 0.52), Vector3.new(0, -1.45, 0), if variant % 2 == 0 then skin else cloth, Enum.Material.Slate)
		leg("Foot", Vector3.new(0.6, 0.3, 0.95), Vector3.new(0, -1.95, -0.16), Color3.fromRGB(34, 30, 28), Enum.Material.Leather)
	end
	if kindId == "exploder" then
		torso("Sack", Vector3.new(1.7, 1.7, 1.7), Vector3.new(0, 0.7, -0.45), Color3.fromRGB(255, 120, 40), Enum.Material.Neon, nil, Enum.PartType.Ball)
	elseif kindId == "spitter" then
		torso("Sack", Vector3.new(0.9, 0.9, 0.9), Vector3.new(0, 1.9, -0.35), Color3.fromRGB(150, 255, 60), Enum.Material.Neon, nil, Enum.PartType.Ball)
	elseif kindId == "boss" or kindId == "brute" then
		for i = -1, 1 do
			torso("Spike", Vector3.new(0.3, 1.1, 0.3), Vector3.new(i * 0.75, 2.25, 0.3), BONE, Enum.Material.Slate, CFrame.Angles(math.rad(25), 0, math.rad(-i * 18)))
		end
	end
	return { model = model, groups = groups, scale = s, kind = kindId }
end

-- Poses a zombie with its feet at `root`. `t` is its own walk clock.
function Rig.pose(zombie: Zombie, root: CFrame, t: number, state: string)
	local kind = zombie.kind
	local swing = math.sin(t * 6)
	local lean = CFrame.Angles(math.rad(if kind == "runner" then -26 elseif kind == "crawler" then -78 else -10), 0, math.sin(t * 3) * 0.05)
	local drop = if kind == "crawler" then CFrame.new(0, -1.5 * zombie.scale, 0) else CFrame.new(0, math.abs(swing) * 0.08, 0)
	local hips = CFrame.new(0, 2.1 * zombie.scale, 0)
	local base = root * drop * hips * lean * hips:Inverse()
	local reach = if state == "attack" then 100 + math.sin(t * 14) * 35 else 78
	local angles = {
		torso = CFrame.identity,
		head = CFrame.Angles(math.rad(if kind == "crawler" then 66 else 8), math.sin(t * 2) * 0.18, math.sin(t * 1.3) * 0.22),
		armL = CFrame.Angles(math.rad(reach) + swing * 0.14, 0, math.rad(-4)),
		armR = CFrame.Angles(math.rad(reach - 14) - swing * 0.14, 0, math.rad(4)),
		legL = CFrame.Angles(swing * 0.6, 0, 0),
		legR = CFrame.Angles(-swing * 0.6, 0, 0),
	}
	if kind == "crawler" then
		angles.legL, angles.legR = CFrame.Angles(math.rad(-74) + swing * 0.2, 0, 0), CFrame.Angles(math.rad(-74) - swing * 0.2, 0, 0)
	elseif state == "attack" then
		angles.legL, angles.legR = CFrame.identity, CFrame.identity
	end
	for name, group in zombie.groups do
		local anchor = if name == "legL" or name == "legR" then root * drop else base
		local joint = anchor * group.pivot * angles[name]
		for _, entry in group.parts do
			entry.part.CFrame = joint * entry.offset
		end
	end
end

-- A first-person gun. Parts are positioned relative to the grip; -Z is the muzzle.
function Rig.gun(id: string): (Model, { { part: BasePart, offset: CFrame } }, Vector3)
	local model = Instance.new("Model")
	model.Name = id
	local parts: { { part: BasePart, offset: CFrame } } = {}
	local dark, steel = Color3.fromRGB(28, 29, 32), Color3.fromRGB(74, 77, 84)
	local wood, sleeve = Color3.fromRGB(92, 62, 40), Color3.fromRGB(46, 54, 42)
	local function add(size: Vector3, at: Vector3, color: Color3, material: Enum.Material?, turn: CFrame?, shape: Enum.PartType?)
		local offset = CFrame.new(at) * (turn or CFrame.identity)
		local p = part(model, "Gun", size, offset, color, material or Enum.Material.Metal, shape)
		p.CastShadow = false
		table.insert(parts, { part = p :: BasePart, offset = offset })
	end
	local function barrel(radius: number, from: number, to: number, y: number)
		add(Vector3.new(from - to, radius * 2, radius * 2), Vector3.new(0, y, (from + to) / 2), dark, Enum.Material.Metal, CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
	end
	add(Vector3.new(0.26, 0.6, 0.3), Vector3.new(0, -0.2, 0.05), dark, Enum.Material.Plastic, CFrame.Angles(math.rad(14), 0, 0))
	local lengths: { [string]: number } = { pistol = 1.1, smg = 1.6, shotgun = 2.8, rifle = 2.7, lmg = 3, sniper = 3.8 }
	local length = lengths[id] or 1.5
	local body = if id == "pistol" then 0.95 else 1.6
	add(Vector3.new(0.32, 0.36, body), Vector3.new(0, 0.2, -0.25), steel)
	add(Vector3.new(0.24, 0.1, body * 0.9), Vector3.new(0, 0.42, -0.25), dark)
	barrel(if id == "sniper" or id == "shotgun" then 0.1 else 0.07, -0.25 - body / 2, -length, 0.24)
	add(Vector3.new(0.06, 0.14, 0.06), Vector3.new(0, 0.52, 0.1), dark)
	add(Vector3.new(0.05, 0.16, 0.05), Vector3.new(0, 0.52, -0.6), dark)
	add(Vector3.new(0.05, 0.05, 0.05), Vector3.new(0, 0.6, -0.6), Color3.fromRGB(255, 70, 50), Enum.Material.Neon)
	if id ~= "pistol" then
		add(Vector3.new(0.26, 0.42, 0.9), Vector3.new(0, 0.08, 0.85), if id == "shotgun" then wood else dark, Enum.Material.Wood)
		add(Vector3.new(0.24, if id == "lmg" then 0.5 else 0.7, if id == "lmg" then 0.6 else 0.28), Vector3.new(0, -0.28, -0.55), dark)
	end
	if id == "shotgun" then
		add(Vector3.new(0.34, 0.24, 0.8), Vector3.new(0, 0.06, -1.7), wood, Enum.Material.Wood)
	elseif id == "rifle" or id == "lmg" then
		add(Vector3.new(0.36, 0.3, 0.9), Vector3.new(0, 0.18, -1.5), dark)
	elseif id == "sniper" then
		add(Vector3.new(1, 0.26, 0.26), Vector3.new(0, 0.68, -0.3), dark, Enum.Material.Metal, CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		add(Vector3.new(0.02, 0.2, 0.2), Vector3.new(0, 0.68, -0.82), Color3.fromRGB(90, 190, 255), Enum.Material.Neon, CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
	end
	-- arms in sleeves and gloves
	add(Vector3.new(0.36, 0.4, 0.42), Vector3.new(0.02, -0.18, 0.12), Color3.fromRGB(30, 30, 32), Enum.Material.Leather)
	add(Vector3.new(0.42, 0.42, 1.5), Vector3.new(0.28, -0.52, 0.95), sleeve, Enum.Material.Fabric, CFrame.Angles(math.rad(22), math.rad(18), 0))
	local support = if id == "pistol" then Vector3.new(-0.18, -0.24, 0.02) else Vector3.new(-0.06, -0.06, -1.1)
	add(Vector3.new(0.34, 0.32, 0.4), support, Color3.fromRGB(30, 30, 32), Enum.Material.Leather)
	add(Vector3.new(0.38, 0.38, 1.7), support + Vector3.new(-0.5, -0.45, 0.8), sleeve, Enum.Material.Fabric, CFrame.Angles(math.rad(26), math.rad(-30), 0))
	return model, parts, Vector3.new(0, 0.24, -length - 0.05)
end

return Rig
