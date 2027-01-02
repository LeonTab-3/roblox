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
	Color3.fromRGB(124, 164, 104),
	Color3.fromRGB(142, 170, 118),
	Color3.fromRGB(108, 150, 110),
	Color3.fromRGB(154, 176, 128),
}
-- Everyday clothes, so the horde looks like players who did not make it.
type Outfit = { shirt: Color3, pants: Color3, extra: string }
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local OUTFITS: { Outfit } = {
	{ shirt = rgb(70, 110, 180), pants = rgb(52, 60, 84), extra = "tee" },
	{ shirt = rgb(170, 58, 52), pants = rgb(40, 42, 50), extra = "hoodie" },
	{ shirt = rgb(48, 50, 62), pants = rgb(48, 50, 62), extra = "suit" },
	{ shirt = rgb(222, 120, 38), pants = rgb(72, 78, 96), extra = "worker" },
	{ shirt = rgb(150, 188, 196), pants = rgb(150, 188, 196), extra = "patient" },
	{ shirt = rgb(92, 126, 76), pants = rgb(96, 80, 58), extra = "cap" },
}
local HAIR = { rgb(34, 28, 24), rgb(112, 72, 38), rgb(196, 160, 90), rgb(120, 120, 124) }
local BLOOD = rgb(112, 16, 18)
local BONE = rgb(214, 206, 180)
local INK = rgb(28, 18, 18)

-- A joint group is moved as one piece: `pivot` relative to the feet, parts relative to the pivot.
export type Group = { pivot: CFrame, parts: { { part: BasePart, offset: CFrame } } }
export type Zombie = { model: Model, groups: { [string]: Group }, scale: number, kind: string }

-- Builds a blocky avatar. `detail` false leaves out small parts for weak devices.
function Rig.zombie(kindId: string, variant: number, detail: boolean?): Zombie
	local kind = Config.ZombieById[kindId]
	local s = kind.scale
	local fine = detail ~= false
	local skin = SKINS[variant % #SKINS + 1]
	local outfit = OUTFITS[(variant * 7) % #OUTFITS + 1]
	local shirt, pants = outfit.shirt, outfit.pants
	if kindId == "spitter" then
		skin = rgb(146, 190, 62)
	elseif kindId == "exploder" then
		skin = rgb(184, 150, 90)
	elseif kindId == "screamer" then
		skin = rgb(190, 206, 180)
	elseif kindId == "boss" then
		skin, shirt, pants = rgb(104, 128, 92), rgb(56, 34, 34), rgb(34, 30, 34)
	end
	local model = Instance.new("Model")
	model.Name = kindId
	local groups: { [string]: Group } = {}

	local function group(name: string, pivot: Vector3)
		local g: Group = { pivot = CFrame.new(pivot * s), parts = {} }
		groups[name] = g
		return function(partName: string, size: Vector3, at: Vector3, color: Color3, turn: CFrame?, material: Enum.Material?, shape: Enum.PartType?): Part
			local offset = CFrame.new(at * s) * (turn or CFrame.identity)
			local p = part(model, partName, size * s, g.pivot * offset, color, material or Enum.Material.SmoothPlastic, shape)
			table.insert(g.parts, { part = p :: BasePart, offset = offset })
			return p
		end
	end

	local fat = if kindId == "exploder" then 1.4 elseif kindId == "brute" or kindId == "boss" then 1.25 else 1

	local torso = group("torso", Vector3.new(0, 2, 0))
	torso("Body", Vector3.new(2 * fat, 2, fat), Vector3.new(0, 1, 0), shirt)
	-- torn shirt: skin and a wound show through
	torso("Tear", Vector3.new(0.6, 0.55, 0.06), Vector3.new(-0.42 * fat, 0.45, -0.51 * fat), skin, CFrame.Angles(0, 0, math.rad(24)))
	torso("Wound", Vector3.new(0.36, 0.5, 0.06), Vector3.new(0.45 * fat, 1.15, -0.52 * fat), BLOOD, CFrame.Angles(0, 0, math.rad(-18)))
	if fine then
		torso("Rag", Vector3.new(0.5, 0.45, 0.08), Vector3.new(0.55 * fat, -0.12, -0.46 * fat), shirt, CFrame.Angles(0, 0, math.rad(12)))
		torso("Blood", Vector3.new(0.14, 0.7, 0.05), Vector3.new(0.5 * fat, 0.65, -0.52 * fat), BLOOD)
		if outfit.extra == "suit" then
			torso("Collar", Vector3.new(0.8, 0.9, 0.04), Vector3.new(0, 1.55, -0.51 * fat), rgb(220, 220, 214))
			torso("Tie", Vector3.new(0.22, 1.1, 0.04), Vector3.new(0.06, 1.3, -0.54 * fat), rgb(150, 30, 34), CFrame.Angles(0, 0, math.rad(9)))
		elseif outfit.extra == "worker" then
			for _, x in { -0.55, 0.55 } do
				torso("Stripe", Vector3.new(0.2, 2.02, 1.04), Vector3.new(x * fat, 1, 0), rgb(230, 240, 90), nil, Enum.Material.Neon).Transparency = 0.25
			end
		elseif outfit.extra == "hoodie" then
			torso("Hood", Vector3.new(1.3, 0.7, 0.45), Vector3.new(0, 1.85, 0.55 * fat), shirt:Lerp(Color3.new(), 0.25))
			torso("Pocket", Vector3.new(1.2, 0.55, 0.06), Vector3.new(0, 0.3, -0.53 * fat), shirt:Lerp(Color3.new(), 0.25))
		end
	end

	local head = group("head", Vector3.new(0, 4, 0))
	local skull = head("Head", Vector3.new(1.25, 1.2, 1.25), Vector3.new(0, 0.6, 0), skin)
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Head
	round.Scale = Vector3.new(1.2, 1.2, 1.2)
	round.Parent = skull
	local eye = if kindId == "boss" then rgb(255, 40, 30) elseif variant % 3 == 0 then rgb(255, 200, 60) else rgb(236, 255, 170)
	for _, x in { -0.26, 0.26 } do
		head("Eye", Vector3.new(0.18, 0.14, 0.08), Vector3.new(x, 0.74, -0.73), eye, nil, Enum.Material.Neon)
	end
	head("Mouth", Vector3.new(0.6, 0.22, 0.08), Vector3.new(0.03, 0.3, -0.72), INK, CFrame.Angles(0, 0, math.rad(-7)))
	if fine then
		for i = -1, 1 do
			head("Tooth", Vector3.new(0.09, 0.09, 0.04), Vector3.new(i * 0.16 + 0.03, 0.37, -0.76), BONE)
		end
		head("Scar", Vector3.new(0.07, 0.42, 0.05), Vector3.new(0.5, 0.86, -0.64), BLOOD, CFrame.Angles(0, math.rad(-34), math.rad(30)))
	end
	if outfit.extra == "cap" or outfit.extra == "worker" then
		local hat = if outfit.extra == "worker" then rgb(238, 190, 40) else rgb(170, 44, 40)
		head("Cap", Vector3.new(1.45, 0.34, 1.45), Vector3.new(0, 1.24, 0), hat)
		head("Brim", Vector3.new(1.1, 0.12, 0.5), Vector3.new(0, 1.11, -0.82), hat)
	elseif variant % 5 ~= 0 then
		local hair = HAIR[variant % #HAIR + 1]
		head("Hair", Vector3.new(1.36, 0.36, 1.36), Vector3.new(0, 1.2, 0.04), hair)
		head("HairBack", Vector3.new(1.36, 0.7, 0.3), Vector3.new(0, 0.85, 0.62), hair)
	end

	for side, x in { armL = -1.5, armR = 1.5 } :: { [string]: number } do
		local arm = group(side, Vector3.new(x * fat, 3.6, 0))
		local bare = (side == "armR") == (variant % 2 == 0)
		arm("Sleeve", Vector3.new(fat, if bare then 0.75 else 1.45, fat), Vector3.new(0, if bare then 0.02 else -0.33, 0), shirt)
		arm("Arm", Vector3.new(0.92 * fat, if bare then 1.3 else 0.62, 0.92 * fat), Vector3.new(0, if bare then -0.96 else -1.3, 0), skin)
		if fine and bare then
			arm("Bite", Vector3.new(0.5, 0.3, 0.06), Vector3.new(0, -0.9, -0.48 * fat), BLOOD)
		end
	end
	for side, x in { legL = -0.5, legR = 0.5 } :: { [string]: number } do
		local leg = group(side, Vector3.new(x * fat, 2, 0))
		local torn = (side == "legL") == (variant % 3 == 0)
		leg("Pants", Vector3.new(0.98 * fat, if torn then 1 else 1.65, 0.98), Vector3.new(0, if torn then -0.5 else -0.82, 0), pants)
		if torn then
			leg("Shin", Vector3.new(0.86, 0.65, 0.86), Vector3.new(0, -1.3, 0), skin)
		end
		leg("Shoe", Vector3.new(fat, 0.36, 1.15), Vector3.new(0, -1.82, -0.08), rgb(44, 38, 36))
	end
	if kindId == "exploder" then
		torso("Sack", Vector3.new(1.7, 1.7, 1.7), Vector3.new(0, 0.8, -0.55), rgb(255, 120, 40), nil, Enum.Material.Neon, Enum.PartType.Ball)
	elseif kindId == "spitter" then
		torso("Sack", Vector3.new(0.9, 0.9, 0.9), Vector3.new(0, 1.9, -0.45), rgb(150, 255, 60), nil, Enum.Material.Neon, Enum.PartType.Ball)
	elseif kindId == "boss" or kindId == "brute" then
		for i = -1, 1 do
			torso("Spike", Vector3.new(0.3, 1.1, 0.3), Vector3.new(i * 0.75, 2.3, 0.35), BONE, CFrame.Angles(math.rad(25), 0, math.rad(-i * 18)))
		end
	end
	return { model = model, groups = groups, scale = s, kind = kindId }
end

-- Poses a zombie with its feet at `root`. `t` is its own walk clock. With `parts` and
-- `targets` given, the moves are only collected, so the caller can apply them in one go.
function Rig.pose(zombie: Zombie, root: CFrame, t: number, state: string, parts: { BasePart }?, targets: { CFrame }?)
	local kind = zombie.kind
	local swing = math.sin(t * 6)
	local roll = math.sin(t * 3) * 0.09 -- the uneven sway of a limp
	local lean = CFrame.Angles(math.rad(if kind == "runner" then -24 elseif kind == "crawler" then -78 else -9), 0, roll)
	local drop = if kind == "crawler" then CFrame.new(0, -1.5 * zombie.scale, 0) else CFrame.new(0, math.abs(swing) * 0.09, 0)
	local hips = CFrame.new(0, 2 * zombie.scale, 0)
	local base = root * drop * hips * lean * hips:Inverse()
	local reach = if state == "attack" then 100 + math.sin(t * 14) * 35 else 84
	local angles = {
		torso = CFrame.identity,
		head = CFrame.Angles(math.rad(if kind == "crawler" then 66 else 6), math.sin(t * 2) * 0.16, 0.2 + math.sin(t * 1.3) * 0.16),
		armL = CFrame.Angles(math.rad(reach) + swing * 0.12, 0, math.rad(-5)),
		armR = CFrame.Angles(math.rad(reach - 26) - swing * 0.16, 0, math.rad(9)),
		-- one leg swings, the other one drags
		legL = CFrame.Angles(swing * 0.62, 0, 0),
		legR = CFrame.Angles(-swing * 0.3, 0, math.rad(5)),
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
			if parts and targets then
				table.insert(parts, entry.part)
				table.insert(targets, joint * entry.offset)
			else
				entry.part.CFrame = joint * entry.offset
			end
		end
	end
end

-- A first-person gun. Parts are positioned relative to the grip; -Z is the muzzle.
function Rig.gun(id: string): (Model, { { part: BasePart, offset: CFrame, mag: boolean?, arm: boolean? } }, Vector3)
	local model = Instance.new("Model")
	model.Name = id
	local parts: { { part: BasePart, offset: CFrame, mag: boolean?, arm: boolean? } } = {}
	local dark, steel = Color3.fromRGB(28, 29, 32), Color3.fromRGB(74, 77, 84)
	local wood, sleeve = Color3.fromRGB(92, 62, 40), Color3.fromRGB(46, 54, 42)
	local function add(size: Vector3, at: Vector3, color: Color3, material: Enum.Material?, turn: CFrame?, shape: Enum.PartType?)
		local offset = CFrame.new(at) * (turn or CFrame.identity)
		local p = part(model, "Gun", size, offset, color, material or Enum.Material.Metal, shape)
		p.CastShadow = false
		table.insert(parts, { part = p :: BasePart, offset = offset, mag = false, arm = false })
	end
	local function barrel(radius: number, from: number, to: number, y: number)
		add(Vector3.new(from - to, radius * 2, radius * 2), Vector3.new(0, y, (from + to) / 2), dark, Enum.Material.Metal, CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
	end
	add(Vector3.new(0.26, 0.6, 0.3), Vector3.new(0, -0.2, 0.05), dark, Enum.Material.Plastic, CFrame.Angles(math.rad(14), 0, 0))
	local lengths: { [string]: number } = { pistol = 1.1, magnum = 1.5, autoshotgun = 2.6, smg = 1.6, shotgun = 2.8, rifle = 2.7, lmg = 3, sniper = 3.8 }
	local length = lengths[id] or 1.5
	local handgun = id == "pistol" or id == "magnum"
	local body = if handgun then 0.95 else 1.6
	add(Vector3.new(0.32, 0.36, body), Vector3.new(0, 0.2, -0.25), steel)
	add(Vector3.new(0.24, 0.1, body * 0.9), Vector3.new(0, 0.42, -0.25), dark)
	barrel(if id == "sniper" or id == "shotgun" or id == "autoshotgun" then 0.1 else 0.07, -0.25 - body / 2, -length, 0.24)
	add(Vector3.new(0.06, 0.14, 0.06), Vector3.new(0, 0.52, 0.1), dark)
	add(Vector3.new(0.05, 0.16, 0.05), Vector3.new(0, 0.52, -0.6), dark)
	add(Vector3.new(0.05, 0.05, 0.05), Vector3.new(0, 0.6, -0.6), Color3.fromRGB(255, 70, 50), Enum.Material.Neon)
	if handgun then
		add(Vector3.new(0.2, 0.34, 0.2), Vector3.new(0, -0.34, 0.08), dark)
		parts[#parts].mag = true
		if id == "magnum" then
			add(Vector3.new(0.5, 0.52, 0.52), Vector3.new(0, 0.18, -0.3), Color3.fromRGB(176, 180, 190), Enum.Material.Metal, CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
			add(Vector3.new(0.3, 0.5, 0.34), Vector3.new(0, -0.22, 0.08), wood, Enum.Material.Wood, CFrame.Angles(math.rad(22), 0, 0))
			add(Vector3.new(0.16, 0.12, 1.2), Vector3.new(0, 0.12, -0.9), steel)
		end
	else
		add(Vector3.new(0.26, 0.42, 0.9), Vector3.new(0, 0.08, 0.85), if id == "shotgun" then wood else dark, Enum.Material.Wood)
		-- what goes into the gun is its shape at a glance
		local along = CFrame.Angles(0, math.rad(90), 0)
		if id == "smg" then
			add(Vector3.new(0.18, 0.95, 0.22), Vector3.new(0, -0.42, -0.6), dark)
		elseif id == "rifle" then
			add(Vector3.new(0.22, 0.75, 0.3), Vector3.new(0, -0.32, -0.68), steel, nil, CFrame.Angles(math.rad(-18), 0, 0))
		elseif id == "lmg" then
			add(Vector3.new(0.5, 0.55, 0.65), Vector3.new(0, -0.3, -0.62), Color3.fromRGB(70, 98, 52))
		elseif id == "autoshotgun" then
			add(Vector3.new(0.42, 0.72, 0.72), Vector3.new(0, -0.34, -0.62), dark, nil, nil, Enum.PartType.Cylinder)
		elseif id == "shotgun" then
			add(Vector3.new(0.2, 0.3, 0.3), Vector3.new(0, 0.02, -0.5), Color3.fromRGB(190, 50, 40))
		else
			add(Vector3.new(0.24, 0.4, 0.34), Vector3.new(0, -0.16, -0.55), dark)
		end
		parts[#parts].mag = true
		if id == "shotgun" then
			add(Vector3.new(1.6, 0.14, 0.14), Vector3.new(0, 0.05, -1.85), steel, nil, along, Enum.PartType.Cylinder)
		elseif id == "smg" then
			add(Vector3.new(0.75, 0.24, 0.24), Vector3.new(0, 0.24, -1.45), steel, nil, along, Enum.PartType.Cylinder)
		end
	end
	if id == "shotgun" then
		add(Vector3.new(0.36, 0.26, 0.8), Vector3.new(0, 0.06, -1.75), wood, Enum.Material.Wood)
	elseif id == "autoshotgun" then
		add(Vector3.new(0.38, 0.34, 0.9), Vector3.new(0, 0.2, -1.5), steel)
	elseif id == "rifle" then
		add(Vector3.new(0.36, 0.3, 0.9), Vector3.new(0, 0.18, -1.5), wood, Enum.Material.Wood)
		add(Vector3.new(0.08, 0.1, 0.8), Vector3.new(0, 0.62, -0.25), dark)
	elseif id == "lmg" then
		add(Vector3.new(0.36, 0.3, 0.9), Vector3.new(0, 0.18, -1.5), dark)
		for side = -1, 1, 2 do
			add(Vector3.new(0.07, 0.75, 0.07), Vector3.new(side * 0.2, -0.16, -2.35), steel, nil, CFrame.Angles(math.rad(20), 0, math.rad(side * 18)))
		end
	elseif id == "sniper" then
		add(Vector3.new(1.3, 0.3, 0.3), Vector3.new(0, 0.7, -0.3), dark, Enum.Material.Metal, CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		add(Vector3.new(0.02, 0.24, 0.24), Vector3.new(0, 0.7, -0.96), Color3.fromRGB(90, 190, 255), Enum.Material.Neon, CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		add(Vector3.new(0.18, 0.18, 0.4), Vector3.new(0, 0.24, -length - 0.1), steel)
	end
	-- arms in sleeves and gloves, only seen in first person
	local arms = #parts + 1
	add(Vector3.new(0.36, 0.4, 0.42), Vector3.new(0.02, -0.18, 0.12), Color3.fromRGB(30, 30, 32), Enum.Material.Leather)
	add(Vector3.new(0.42, 0.42, 1.5), Vector3.new(0.28, -0.52, 0.95), sleeve, Enum.Material.Fabric, CFrame.Angles(math.rad(22), math.rad(18), 0))
	local support = if handgun then Vector3.new(-0.18, -0.24, 0.02) else Vector3.new(-0.06, -0.06, -1.1)
	add(Vector3.new(0.34, 0.32, 0.4), support, Color3.fromRGB(30, 30, 32), Enum.Material.Leather)
	add(Vector3.new(0.38, 0.38, 1.7), support + Vector3.new(-0.5, -0.45, 0.8), sleeve, Enum.Material.Fabric, CFrame.Angles(math.rad(26), math.rad(-30), 0))
	for i = arms, #parts do
		parts[i].arm = true
	end
	return model, parts, Vector3.new(0, 0.24, -length - 0.05)
end

return Rig
