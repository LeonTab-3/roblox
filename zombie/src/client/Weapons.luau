--!strict
-- The gun in your hands: aiming, firing, recoil and what you see of it.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Meta = require(ReplicatedStorage.Shared.Meta)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Rig = require(ReplicatedStorage.Shared.Rig)
local Sounds = require(script.Parent.Sounds)
local ZombieView = require(script.Parent.ZombieView)

local Weapons = {}

local player = Players.LocalPlayer
local random = Random.new()
local action: RemoteEvent

local state: any = nil
local model: Model? = nil
local parts: { { part: BasePart, offset: CFrame, mag: boolean? } } = {}
local muzzle = Vector3.zero
local shownKey = ""
local holding, aiming = false, false
local cooldown, reloadUntil, kick, swap, now = 0, 0, 0, 0, 0
local reloadTime = 1
local reloadToken = 0
local predicted = 0
local enabled = false

local function current(): Config.Weapon?
	return state and Config.WeaponById[state.current]
end

local function build(id: string, skinId: string)
	if model then
		model:Destroy()
	end
	model, parts, muzzle = Rig.gun(id)
	for _, skin in Meta.Skins do
		if skin.id == skinId and skin.id ~= "standard" then
			for _, entry in parts do
				if entry.part.Color == Color3.fromRGB(74, 77, 84) or entry.part.Color == Color3.fromRGB(92, 62, 40) then
					entry.part.Color = skin.color
					entry.part.Material = if skin.neon then Enum.Material.Neon else Enum.Material.Metal
				end
			end
		end
	end
	(model :: Model).Parent = workspace.CurrentCamera
	swap = 0.3
end

local function canShoot(): boolean
	return enabled and state ~= nil and not state.dead and state.downed <= 0
end

local function tracer(from: Vector3, to: Vector3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 220, 140)
	p.Transparency = 0.3
	p.Size = Vector3.new(0.05, 0.05, (to - from).Magnitude)
	p.CFrame = CFrame.lookAt((from + to) / 2, to)
	p.Parent = workspace
	task.delay(0.05, function()
		p:Destroy()
	end)
end
Weapons.tracer = tracer

local function flash(at: CFrame)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 190, 80)
	p.Size = Vector3.one * random:NextNumber(0.25, 0.45)
	p.CFrame = at
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = p.Color, 18, 3
	light.Parent = p
	p.Parent = workspace
	task.delay(0.04, function()
		p:Destroy()
	end)
end

function Weapons.reload()
	local w = current()
	if w and canShoot() and now >= reloadUntil then
		action:FireServer("reload")
	end
end

-- The server started a reload: play it in three beats (magazine out, in, bolt).
function Weapons.reloading(seconds: number)
	reloadUntil = now + seconds
	reloadTime = seconds
	reloadToken += 1
	local token = reloadToken
	Sounds.play("reload")
	task.delay(seconds * 0.55, function()
		if token == reloadToken then
			Sounds.play("reload")
		end
	end)
	task.delay(seconds * 0.85, function()
		if token == reloadToken then
			Sounds.play("bolt")
		end
	end)
end

-- How far the running reload is, from 0 to 1, or nil when none runs.
function Weapons.progress(): number?
	if now >= reloadUntil then
		return nil
	end
	return math.clamp(1 - (reloadUntil - now) / reloadTime, 0, 1)
end

local function shoot()
	local w = current()
	local camera = workspace.CurrentCamera
	if not w or not camera or not canShoot() or now < reloadUntil or now < cooldown then
		return
	end
	if predicted <= 0 then
		cooldown = now + 0.3
		Sounds.play("empty")
		Weapons.reload()
		return
	end
	predicted -= 1
	cooldown = now + 1 / Rules.stats(w.id, state.upgrades and state.upgrades[w.id], state.perks or {}).rate
	local origin = camera.CFrame.Position
	local hits = {}
	local spread = math.rad(w.spread * (if aiming then 0.45 else 1))
	local tip = camera.CFrame * (CFrame.new(0.55, -0.55, -1.4) * CFrame.new(muzzle))
	for pellet = 1, w.pellets do
		local look = camera.CFrame * CFrame.Angles(random:NextNumber(-spread, spread), random:NextNumber(-spread, spread), 0)
		local direction = look.LookVector
		local from, struck = origin, {}
		for _ = 1, w.pierce do
			local id, head, point = ZombieView.hit(from, direction, w.range)
			if pellet <= 3 and from == origin then
				tracer(tip.Position, point)
			end
			if not id or struck[id] then
				break
			end
			struck[id] = true
			table.insert(hits, { id = id, head = head })
			from = point + direction * 1.5
		end
	end
	action:FireServer("fire", { weapon = w.id, direction = camera.CFrame.LookVector, hits = hits })
	flash(tip)
	Sounds.shot(w.sound, w.pitch)
	if w.id == "shotgun" then
		task.delay(0.3, function()
			Sounds.play("pump")
		end)
	end
	kick = math.min(1.6, kick + w.recoil * 0.12)
	camera.CFrame *= CFrame.Angles(math.rad(w.recoil * (if aiming then 0.35 else 0.6)), math.rad(random:NextNumber(-0.3, 0.3) * w.recoil), 0)
end

function Weapons.trigger(down: boolean)
	holding = down
	if down then
		shoot()
	end
end

function Weapons.aim(on: boolean)
	aiming = on
end

function Weapons.cycle()
	if not state then
		return
	end
	local owned = {}
	for _, w in Config.Weapons do
		if state.weapons[w.id] then
			table.insert(owned, w.id)
		end
	end
	local index = table.find(owned, state.current) or 1
	action:FireServer("equip", owned[index % #owned + 1])
end

function Weapons.update(new: any)
	state = new
	local ammo = new.weapons[new.current]
	predicted = if ammo then ammo.mag else 0
	local skin = player:GetAttribute("Skin") or "standard"
	local key = new.current .. "/" .. tostring(skin)
	if key ~= shownKey then
		shownKey = key
		reloadUntil = 0
		reloadToken += 1
		build(new.current, skin :: string)
	end
end

function Weapons.enable(on: boolean)
	enabled = on
	if on then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	end
end

function Weapons.start(remote: RemoteEvent)
	action = remote
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Weapons.trigger(true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			Weapons.aim(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Weapons.trigger(false)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			Weapons.aim(false)
		end
	end)
	local function bind(name: string, run: () -> (), ...: Enum.KeyCode)
		ContextActionService:BindAction(name, function(_, inputState)
			if inputState == Enum.UserInputState.Begin then
				run()
			end
			return Enum.ContextActionResult.Pass
		end, false, ...)
	end
	bind("reload", Weapons.reload, Enum.KeyCode.R, Enum.KeyCode.ButtonX)
	bind("swap", Weapons.cycle, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)
	for index, w in Config.Weapons do
		bind("weapon" .. index, function()
			if state and state.weapons[w.id] then
				action:FireServer("equip", w.id)
			end
		end, ({ Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight })[index])
	end

	RunService.RenderStepped:Connect(function(dt)
		now += dt
		local camera = workspace.CurrentCamera
		local w = current()
		if not camera or not w then
			return
		end
		if holding and w.auto then
			shoot()
		end
		kick = math.max(0, kick - dt * 6 * math.max(0.3, kick))
		swap = math.max(0, swap - dt)
		camera.FieldOfView += ((if aiming then (if w.id == "sniper" then 22 else 50) else 76) - camera.FieldOfView) * math.min(1, dt * 14)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local walk = if humanoid and humanoid.MoveDirection.Magnitude > 0.1 then 1 else 0.15
		local bob = Vector3.new(math.sin(now * 8) * 0.03, math.abs(math.cos(now * 8)) * 0.03, 0) * walk
		local hold = if aiming then Vector3.new(0, -0.55, -1.1) else Vector3.new(0.55, -0.62, -1.3)
		-- Reload animation: tip the gun, drop the magazine, push a new one in, level out.
		local progress = Weapons.progress()
		local tip = if progress then math.min(1, progress * 6, (1 - progress) * 6) else 0
		local out = if progress then math.clamp(math.min((progress - 0.15) * 5, (0.7 - progress) * 5), 0, 1) else 0
		local dip = CFrame.new(0, -0.3 * tip, 0) * CFrame.Angles(math.rad(-20) * tip, 0, math.rad(28) * tip)
		local base = camera.CFrame * CFrame.new(hold + bob + Vector3.new(0, -swap * 2, kick * 0.22)) * CFrame.Angles(kick * 0.12, 0, 0) * dip
		local visible = canShoot() and not (aiming and w.id == "sniper")
		for _, entry in parts do
			entry.part.CFrame = base * (if entry.mag then CFrame.new(0, -0.9 * out, 0) * entry.offset else entry.offset)
			entry.part.LocalTransparencyModifier = if visible then 0 else 1
		end
	end)
end

return Weapons
