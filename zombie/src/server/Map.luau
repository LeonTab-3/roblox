--!strict
-- The rainy lobby camp and the arena, built from parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Props = require(script.Parent.Props)

local Map = {}

local ASPHALT = Color3.fromRGB(44, 48, 60)
local CONCRETE = Color3.fromRGB(104, 108, 118)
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

local function beam(from: BasePart, to: Vector3, color: Color3, top: number, bottom: number)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = from, from
	a.Position, b.Position = Vector3.zero, from.CFrame:PointToObjectSpace(to)
	local cone = Instance.new("Beam")
	cone.Attachment0, cone.Attachment1 = a, b
	cone.Width0, cone.Width1 = top, bottom
	cone.Color = ColorSequence.new(color)
	cone.Transparency = NumberSequence.new(0.86, 1)
	cone.LightEmission, cone.LightInfluence = 1, 0
	cone.FaceCamera = true
	cone.Segments = 8
	cone.Parent = from
end

local function particles(on: BasePart, texture: string, color: Color3, rate: number, life: number, speed: number, size: number, alpha: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(color)
	e.Rate = rate
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.Size = NumberSequence.new(size)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, alpha), NumberSequenceKeypoint.new(1, 1) })
	e.SpreadAngle = Vector2.new(60, 60)
	e.LightEmission = 0.5
	e.Parent = on
	return e
end

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local WARM = Color3.fromRGB(255, 190, 110)

-- A street lantern: footed post, arm, caged bulb, a cone of light in the rain and moths around it.
local function lamp(x: number, z: number, color: Color3, shadows: boolean?)
	local iron = Color3.fromRGB(30, 32, 38)
	local parent = folder
	-- an unseen heart for the light; the lantern around it is a mesh
	local bulb = part(Vector3.new(1, 1, 1), CFrame.new(x, 17.8, z), color, Enum.Material.Neon)
	bulb.Transparency = 1
	bulb.CanCollide, bulb.CanQuery = false, false
	local pole = part(Vector3.new(1.2, 16, 1.2), CFrame.new(x, 8, z), iron, Enum.Material.Metal)
	pole.Transparency = 1
	Props.place("lantern", CFrame.new(x, 0, z), {
		iron = { color = Color3.fromRGB(48, 52, 64), material = Enum.Material.Metal },
		glass = { color = color, material = Enum.Material.Neon },
	}, parent, true, function()
		pole.Transparency = 0
		bulb.Transparency = 0
	end)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = color, 52, 2.8
	glow.Shadows = shadows == true
	glow:SetAttribute("Flicker", 2.8)
	glow.Parent = bulb
	beam(bulb, Vector3.new(x, 0.2, z), color, 2, 22)
	particles(bulb, SPARK, WARM, 4, 2.5, 2, 0.25, 0.2)
end

-- A barrel fire with flames, sparks and smoke.
local function fireBarrel(at: Vector3)
	local barrel = part(Vector3.new(2.6, 3.4, 2.6), CFrame.new(at.X, 1.9, at.Z), RUST, Enum.Material.CorrodedMetal)
	barrel.Transparency = 1
	Props.place("barrel", CFrame.new(at.X, 0, at.Z), {
		body = { color = Color3.fromRGB(128, 66, 42), material = Enum.Material.CorrodedMetal },
		rings = { color = Color3.fromRGB(70, 70, 76), material = Enum.Material.Metal },
	}, folder, true, function()
		barrel.Transparency = 0
	end)
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 6, 10
	fire.Parent = barrel
	light(barrel, Color3.fromRGB(255, 136, 44), 26, 2)
	local sparks = particles(barrel, SPARK, Color3.fromRGB(255, 160, 60), 14, 2.2, 7, 0.35, 0)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(20, 20)
	sparks.Acceleration = Vector3.new(0, 2, 0)
end

-- Ground mist drifting over an area.
local function mist(x: number, z: number, width: number, depth: number)
	local holder = part(Vector3.new(width, 0.2, depth), CFrame.new(x, 1, z), ASPHALT, Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	holder.CanCollide, holder.CanQuery = false, false
	local fog = particles(holder, SMOKE, Color3.fromRGB(150, 168, 205), 5, 9, 1.5, 11, 0.9)
	fog.EmissionDirection = Enum.NormalId.Top
	fog.SpreadAngle = Vector2.new(85, 85)
	fog.LightEmission = 0.15
	fog.RotSpeed = NumberRange.new(-8, 8)
end

-- A picture on a framed board, lit from itself.
local function poster(asset: number, cf: CFrame, width: number, height: number)
	part(Vector3.new(width + 1, height + 1, 0.6), cf * CFrame.new(0, 0, 0.35), Color3.fromRGB(24, 26, 32), Enum.Material.Metal)
	local board = part(Vector3.new(width, height, 0.2), cf, Color3.fromRGB(10, 10, 14), Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = board
	local picture = Instance.new("ImageLabel")
	picture.Size = UDim2.fromScale(1, 1)
	picture.BackgroundTransparency = 1
	picture.Image = "rbxassetid://" .. asset
	picture.Parent = gui
	light(board, Color3.fromRGB(255, 110, 90), 16, 1)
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
	floor.Material, floor.MaterialVariant = Enum.Material.Asphalt, "WetAsphalt"
	floor.Color = Color3.fromRGB(122, 128, 146)
	floor.Transparency = 0.22
	floor.Reflectance = 0.02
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

local function deadTree(x: number, z: number, yaw: number, scale: number)
	Props.place("deadtree", CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0), { wood = { color = Color3.fromRGB(74, 58, 46), material = Enum.Material.Wood } }, folder, scale > 0, nil)
end

local function stone(kind: string, x: number, z: number, yaw: number)
	Props.place(kind, CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0), { stone = { color = Color3.fromRGB(108, 112, 124), material = Enum.Material.Slate } }, folder, false, nil)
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
			mirrored(Vector3.new(box.w, box.h, box.d), CFrame.new(box.x, box.h / 2, box.z), color, Enum.Material.Metal)
			local along = box.w > box.d
			for r = -3, 3 do
				local at = if along then Vector3.new(r * box.w / 8, box.h / 2, box.d / 2 + 0.1) else Vector3.new(box.w / 2 + 0.1, box.h / 2, r * box.d / 8)
				for _, side in { 1, -1 } do
					local flip = if along then Vector3.new(at.X, at.Y, at.Z * side) else Vector3.new(at.X * side, at.Y, at.Z)
					part(Vector3.new(0.5, box.h - 1, 0.5), CFrame.new(box.x + flip.X, flip.Y, box.z + flip.Z), color:Lerp(Color3.new(), 0.3), Enum.Material.Metal).CanCollide = false
				end
			end
		else
			mirrored(Vector3.new(box.w, box.h, box.d), CFrame.new(box.x, box.h / 2, box.z), if box.h > 4 then RUST else CONCRETE, if box.h > 4 then Enum.Material.Metal else Enum.Material.Concrete)
		end
	end
	for _, x in { -82, 82 } do
		for _, z in { -82, 82 } do
			lamp(x, z, Color3.fromRGB(190, 214, 255))
		end
	end
	lamp(0, -30, Color3.fromRGB(255, 176, 90))
	lamp(-28, 16, Color3.fromRGB(205, 222, 255))
	lamp(28, 16, Color3.fromRGB(255, 205, 150))
	for _, at in { Vector3.new(-24, 0, -54), Vector3.new(60, 0, 20), Vector3.new(-66, 0, -66), Vector3.new(30, 0, 74) } do
		fireBarrel(at)
	end
	for i, at in { { -half + 6, -40 }, { half - 6, 36 }, { -40, half - 6 }, { 44, -half + 6 } } do
		deadTree(at[1], at[2], i * 83, 0)
	end
	for _, x in { -55, 55 } do
		for _, z in { -55, 55 } do
			mist(x, z, 60, 60)
		end
	end
	neonText("DEAD RAIN", CFrame.new(0, 24, -half + 0.6) * CFrame.Angles(0, math.pi, 0), Vector3.new(70, 14, 1), Color3.fromRGB(255, 70, 60))
end

Map.Pads = { Vector3.new(-36, 0, -30), Vector3.new(-12, 0, -34), Vector3.new(12, 0, -34), Vector3.new(36, 0, -30) }
Map.PadRadius = 8

-- Returns the sign above every squad pad and the leaderboard text.
local PORTALS = { Color3.fromRGB(60, 200, 255), Color3.fromRGB(90, 255, 130), Color3.fromRGB(255, 180, 50), Color3.fromRGB(255, 80, 190) }

local function box(x: number, y: number, z: number, size: Vector3, yaw: number, color: Color3, material: Enum.Material): Part
	return part(size, CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0), color, material)
end

-- A chain link fence, so the dead walking outside can be seen.
local function fence(half: number)
	local iron = Color3.fromRGB(70, 74, 84)
	for i = 0, 3 do
		local turn = CFrame.Angles(0, i * math.pi / 2, 0)
		for x = -half, half, 8 do
			part(Vector3.new(0.6, 11, 0.6), turn * CFrame.new(x, 5.5, -half), iron, Enum.Material.Metal)
		end
		for _, y in { 1.5, 5, 8.5, 10.8 } do
			part(Vector3.new(half * 2, 0.22, 0.22), turn * CFrame.new(0, y, -half), iron, Enum.Material.Metal)
		end
		for x = -half + 2, half - 2, 4 do
			part(Vector3.new(0.12, 10, 0.12), turn * CFrame.new(x, 5.2, -half), iron, Enum.Material.Metal)
		end
		local barrier = part(Vector3.new(half * 2, 60, 1), turn * CFrame.new(0, 30, -half - 0.6), iron, Enum.Material.Metal)
		barrier.Transparency = 1
	end
end

local function wreck(x: number, z: number, yaw: number, paint: Color3)
	local at = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local function piece(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material)
		mirrored(size, at * offset, color, material)
	end
	local collider = part(Vector3.new(7, 4, 14.5), at * CFrame.new(0, 2.5, 0), paint, Enum.Material.CorrodedMetal)
	collider.Transparency = 1
	Props.place("car", at, {
		body = { color = paint, material = Enum.Material.CorrodedMetal },
		dark = { color = Color3.fromRGB(28, 36, 48), material = Enum.Material.Glass },
		rubber = { color = Color3.fromRGB(16, 16, 18), material = Enum.Material.SmoothPlastic },
	}, folder, true, function()
		collider.Transparency = 0
	end)
	for _, dx in { -2.4, 2.4 } do
		piece(Vector3.new(1.2, 0.7, 0.2), CFrame.new(dx, 2.5, -7.05), Color3.fromRGB(255, 232, 170), Enum.Material.Neon)
		piece(Vector3.new(1.2, 0.5, 0.2), CFrame.new(dx, 2.5, 7.05), Color3.fromRGB(255, 50, 40), Enum.Material.Neon)
	end
end

local function sandbags(x: number, z: number, yaw: number)
	local at = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local collider = part(Vector3.new(12, 3, 2), at * CFrame.new(0, 1.5, 0), Color3.fromRGB(126, 108, 76), Enum.Material.Fabric)
	collider.Transparency = 1
	Props.place("sandbags", at, { cloth = { color = Color3.fromRGB(132, 112, 78), material = Enum.Material.Fabric } }, folder, false, function()
		collider.Transparency = 0
	end)
end

local function tent(x: number, z: number, yaw: number)
	local at = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	for _, side in { -1, 1 } do
		part(Vector3.new(0.3, 9.6, 12), at * CFrame.new(side * 3.4, 4, 0) * CFrame.Angles(0, 0, math.rad(side * 46)), Color3.fromRGB(66, 82, 58), Enum.Material.Fabric)
	end
	local bulb = part(Vector3.new(0.7, 0.9, 0.7), at * CFrame.new(0, 5.6, 0), WARM, Enum.Material.Neon)
	light(bulb, WARM, 22, 3)
end

-- A watchtower whose searchlight sweeps over the camp.
local function tower(x: number, z: number)
	local wood = Color3.fromRGB(66, 48, 34)
	for _, dx in { -3, 3 } do
		for _, dz in { -3, 3 } do
			part(Vector3.new(0.9, 24, 0.9), CFrame.new(x + dx, 12, z + dz), wood, Enum.Material.Wood)
		end
	end
	box(x, 24, z, Vector3.new(9, 0.8, 9), 0, wood, Enum.Material.WoodPlanks)
	box(x, 30, z, Vector3.new(10, 0.6, 10), 0, Color3.fromRGB(52, 56, 64), Enum.Material.CorrodedMetal)
	local head = part(Vector3.new(2, 2, 2.4), CFrame.new(x, 26, z), Color3.fromRGB(235, 240, 255), Enum.Material.Neon)
	head.CanCollide = false
	local spot = Instance.new("SpotLight")
	spot.Face, spot.Angle, spot.Range, spot.Brightness = Enum.NormalId.Front, 36, 60, 8
	spot.Shadows = true
	spot.Parent = head
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = head, head
	b.Position = Vector3.new(0, 0, -52)
	local cone = Instance.new("Beam")
	cone.Attachment0, cone.Attachment1 = a, b
	cone.Width0, cone.Width1 = 2, 16
	cone.Transparency = NumberSequence.new(0.78, 1)
	cone.LightEmission, cone.LightInfluence = 1, 0
	cone.FaceCamera = true
	cone.Parent = head
	head.CFrame = CFrame.lookAt(head.CFrame.Position, Vector3.new(0, 0, 0))
	head:SetAttribute("Sweep", true)
end

-- A survivor camp at night in the rain; each squad pad is a turning gate into the fight.
function Map.lobby(): ({ TextLabel }, TextLabel)
	reset()
	ground(96)
	fence(64)
	spawnPoint(0, 22)
	local signs = {}
	for i, at in Map.Pads do
		local color = PORTALS[i]
		local disc = part(Vector3.new(0.3, Map.PadRadius * 2, Map.PadRadius * 2), CFrame.new(at.X, 0.15, at.Z) * CFrame.Angles(0, 0, math.pi / 2), color, Enum.Material.Neon)
		disc.Shape = Enum.PartType.Cylinder
		disc.Transparency = 0.6
		disc.CanCollide = false
		light(disc, color, 26, 2.5)
		local rise = particles(disc, SPARK, color, 16, 2.5, 4, 0.5, 0.1)
		rise.EmissionDirection = Enum.NormalId.Right -- the disc lies on its side
		rise.SpreadAngle = Vector2.new(5, 5)
		-- the gate: a ring of segments that turns around its own middle
		local middle = CFrame.new(at.X, 9, at.Z - 9)
		for segment = 0, 23 do
			local angle = segment / 24 * 2 * math.pi
			local offset = CFrame.Angles(0, 0, angle) * CFrame.new(0, 8.4, 0)
			local lit = segment % 3 == 0
			local piece = part(Vector3.new(2.3, if lit then 0.7 else 1.3, if lit then 1.5 else 1.1), middle * offset, if lit then color:Lerp(Color3.new(), 0.3) else Color3.fromRGB(34, 36, 44), if lit then Enum.Material.Neon else Enum.Material.Metal)
			piece.CanCollide = false
			piece:SetAttribute("Spin", middle.Position)
		end
		local veil = part(Vector3.new(0.2, 15, 15), middle * CFrame.Angles(0, math.pi / 2, 0), color, Enum.Material.ForceField)
		veil.Shape = Enum.PartType.Cylinder
		veil.CanCollide = false
		signs[i] = neonText("SQUAD " .. i .. "\nDraufstellen", CFrame.new(at.X, 20.5, at.Z - 9) * CFrame.Angles(0, math.pi, 0), Vector3.new(15, 5, 0.4), color)
	end
	neonText("DEAD RAIN", CFrame.new(0, 31, -60) * CFrame.Angles(0, math.pi, 0), Vector3.new(60, 11, 1), Color3.fromRGB(255, 62, 52))
	poster(103189077281914, CFrame.new(0, 15, -60) * CFrame.Angles(0, math.pi, 0), 34, 19)
	poster(95358349246138, CFrame.new(-60, 11, 22) * CFrame.Angles(0, math.rad(-90), 0), 13.5, 18)
	poster(73187121624047, CFrame.new(-60, 10, 42) * CFrame.Angles(0, math.rad(-90), 0), 15, 15)
	local board = neonText("BESTE ÜBERLEBENDE", CFrame.new(44, 9, 8) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(24, 15, 0.6), Color3.fromRGB(255, 214, 120))
	for _, at in { { -20, 6 }, { 20, 6 }, { -48, -14 }, { 48, -18 }, { -40, 40 }, { 40, 40 } } do
		lamp(at[1], at[2], WARM, math.abs(at[1]) == 20)
	end
	for _, at in { Vector3.new(0, 0, -2), Vector3.new(-48, 0, 8), Vector3.new(34, 0, 26) } do
		fireBarrel(at)
	end
	for i, color in CONTAINERS do
		mirrored(Vector3.new(16, 8, 8), CFrame.new(-54, 4, -52 + i * 9) * CFrame.Angles(0, math.rad(84 + i * 5), 0), color, Enum.Material.CorrodedMetal)
	end
	wreck(46, 44, 30, Color3.fromRGB(116, 44, 36))
	wreck(-34, 50, -74, Color3.fromRGB(48, 72, 104))
	sandbags(-14, 46, 0)
	sandbags(14, 46, 0)
	sandbags(52, -36, 90)
	tent(-28, 24, 30)
	tent(28, 40, -40)
	for i, at in { { -76, -30 }, { 78, -44 }, { -74, 38 }, { 76, 26 }, { -40, 76 }, { 34, 78 }, { -30, -76 }, { 46, -74 }, { -58, 56 }, { 58, -2 } } do
		deadTree(at[1], at[2], i * 67, 1)
	end
	for i, at in { { -70, -56 }, { 72, 58 }, { -72, 8 }, { 68, -14 }, { 6, 74 }, { -12, -74 }, { -46, 56 }, { 56, 14 } } do
		stone("rock", at[1], at[2], i * 49)
	end
	for i = 0, 11 do
		stone("grave", -34 + (i % 6) * 6.5 + (i % 3), 70 + (i // 6) * 7, 180 + (i % 5) * 4 - 8)
	end
	tower(-52, -52)
	tower(52, -52)
	for _, at in { { -30, -20 }, { 30, -20 }, { -30, 34 }, { 30, 34 } } do
		mist(at[1], at[2], 50, 45)
	end
	return signs, board
end

return Map
