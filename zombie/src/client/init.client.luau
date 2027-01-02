--!strict
-- Wires the server's messages to the screen, the guns and the horde.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local I18n = require(ReplicatedStorage.Shared.I18n)
local Coins = require(script.Coins)
local Hud = require(script.Hud)
local Hints = require(script.Hints)
local Menus = require(script.Menus)
local Sounds = require(script.Sounds)
local Weapons = require(script.Weapons)
local Weather = require(script.Weather)
local Scenery = require(script.Scenery)
local ZombieView = require(script.ZombieView)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local action = remotes:WaitForChild("Action") :: RemoteEvent
local event = remotes:WaitForChild("Event") :: RemoteEvent
local snapshot = remotes:WaitForChild("Snapshot") :: UnreliableRemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "DeadRain"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

-- everything written from here on is read in the player's language
local gotLocale, locale = pcall(function()
	return game:GetService("LocalizationService").RobloxLocaleId
end)
I18n.start(if gotLocale then locale else nil, { gui, workspace })

task.spawn(function()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end)
		if ok then
			break
		end
		task.wait(1)
	end
end)

local weak = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
Hud.start(gui, action)
Menus.start(gui, action)
Weapons.start(action)
ZombieView.start(weak)
Weather.start(weak)
Scenery.start(weak)
Coins.start()

-- Nobody jumps: no key, no gamepad button, no touch button.
game:GetService("ContextActionService"):BindActionAtPriority("nojump", function()
	return Enum.ContextActionResult.Sink
end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
local function ground(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.UseJumpPower = true
	humanoid.JumpPower, humanoid.JumpHeight = 0, 0
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	-- whatever still asks for a jump is taken back at once
	humanoid:GetPropertyChangedSignal("Jump"):Connect(function()
		humanoid.Jump = false
	end)
end
player.CharacterAdded:Connect(ground)
if player.Character then
	task.spawn(ground, player.Character)
end

-- Roblox's own jump button on phones and tablets stays hidden.
local function hideJump(object: Instance)
	if object.Name == "JumpButton" and object:IsA("GuiObject") then
		object.Visible = false
		object:GetPropertyChangedSignal("Visible"):Connect(function()
			if object.Visible then
				object.Visible = false
			end
		end)
	end
end
local playerGui = player:WaitForChild("PlayerGui")
playerGui.DescendantAdded:Connect(hideJump)
for _, object in playerGui:GetDescendants() do
	hideJump(object)
end
Sounds.ambience()

local marks: { [string]: Part } = {}

local function unmark(key: string)
	if marks[key] then
		marks[key]:Destroy()
		marks[key] = nil
	end
end

local function marker(key: string, size: Vector3, at: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Size, p.Position = size, at
	p.Color, p.Material = color, material
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Parent = workspace
	unmark(key)
	marks[key] = p
	return p
end

local function burst(at: Vector3, radius: number, color: Color3, seconds: number)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material, p.Color = Enum.Material.Neon, color
	p.Size = Vector3.one * radius
	p.Position = at
	p.Transparency = 0.35
	p.Parent = workspace
	task.spawn(function()
		for i = 1, 8 do
			task.wait(seconds / 8)
			p.Size = Vector3.one * radius * (1 + i / 8)
			p.Transparency = 0.35 + i * 0.08
		end
		p:Destroy()
	end)
end

local function setMatch(on: boolean)
	Hud.setMatch(on)
	Menus.setLobby(not on)
	Weapons.enable(on)
	if not on then
		player.CameraMode = Enum.CameraMode.Classic
	end
end

local function effect(data: any)
	local at = Vector3.new(data.x, 1, data.z)
	if data.name == "explosion" or data.name == "slam" or data.name == "nuke" then
		burst(at, data.radius, Color3.fromRGB(255, 150, 50), 0.4)
		Sounds.play("explosion")
	elseif data.name == "warn" then
		local disc = marker("warn", Vector3.new(0.2, data.radius * 2, data.radius * 2), Vector3.new(data.x, 0.2, data.z), Color3.fromRGB(255, 40, 30), Enum.Material.Neon)
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.2, data.radius * 2, data.radius * 2)
		disc.CFrame = CFrame.new(data.x, 0.2, data.z) * CFrame.Angles(0, 0, math.pi / 2)
		disc.Transparency = 0.6
		Sounds.play("roar")
		task.delay(1.6, unmark, "warn")
	elseif data.name == "frost" then
		burst(at, data.radius, Color3.fromRGB(140, 220, 255), 0.5)
		Sounds.play("power")
	elseif data.name == "heal" then
		burst(at, data.radius, Color3.fromRGB(110, 255, 150), 0.5)
		Sounds.play("power")
	elseif data.name == "scream" then
		Sounds.play("roar", 0.6)
	elseif data.name == "spit" then
		burst(at + Vector3.new(0, 2, 0), data.radius, Color3.fromRGB(130, 255, 60), 0.3)
	elseif data.name == "supply" then
		Sounds.play("helicopter")
	end
end

local handlers: { [string]: (any) -> () } = {
	state = function(data)
		Weapons.update(data)
		Hud.state(data)
	end,
	wave = function(info: any)
		Hud.wave(info)
		Hints.wave(info)
	end,
	match = function()
		setMatch(true)
		Hud.loading()
	end,
	meta = function(record: any)
		Menus.update(record)
		Hints.meta(record)
	end,
	squad = Menus.squad,
	shop = Hud.shop,
	toast = function(data)
		Hud.toast(data.text)
	end,
	hit = function()
		Hud.hit()
	end,
	gearUsed = function(data)
		Hud.gearUsed(data.id, data.seconds)
	end,
	coin = Coins.add,
	coinGone = Coins.take,
	gain = function(data)
		Hud.gain(data.amount)
	end,
	hurt = function()
		Hud.hurt()
	end,
	reload = function(data)
		Weapons.reloading(data.seconds)
	end,
	dead = function(data)
		ZombieView.kill(data.id)
		if data.head then
			Sounds.at("squish", Vector3.new(data.x, 4, data.z))
		end
	end,
	boss = function(data)
		Hud.boss(data.health)
	end,
	perks = Hud.perks,
	over = Hud.over,
	power = function(data)
		Hud.power(data.id, data.seconds)
	end,
	fx = effect,
	drop = function(data)
		for _, power in Config.PowerUps do
			if power.id == data.kind then
				local p = marker("drop" .. data.id, Vector3.new(1.8, 1.8, 1.8), Vector3.new(data.x, 2.5, data.z), power.color, Enum.Material.Neon)
				local light = Instance.new("PointLight")
				light.Color, light.Range, light.Brightness = power.color, 14, 3
				light.Parent = p
			end
		end
	end,
	dropGone = function(data)
		unmark("drop" .. data.id)
	end,
	mine = function(data)
		marker("mine" .. data.id, Vector3.new(1.6, 0.5, 1.6), Vector3.new(data.x, 0.3, data.z), Color3.fromRGB(255, 50, 40), Enum.Material.Neon)
	end,
	mineGone = function(data)
		unmark("mine" .. data.id)
	end,
	turret = function(data)
		marker("turret" .. data.x .. data.z, Vector3.new(2, 4, 2), Vector3.new(data.x, 2, data.z), Color3.fromRGB(90, 96, 110), Enum.Material.Metal)
	end,
	turretGone = function(data)
		unmark("turret" .. data.x .. data.z)
	end,
	tracer = function(data)
		Weapons.tracer(Vector3.new(data.x, 4, data.z), Vector3.new(data.tx, 3, data.tz))
		Sounds.shot(9117399569, 1.5, 0.3)
	end,
	reset = function()
		ZombieView.clear()
		Coins.clear()
		for key in table.clone(marks) do
			unmark(key)
		end
		Hud.reset()
	end,
}

event.OnClientEvent:Connect(function(name: string, data: any)
	local handler = handlers[name]
	if handler then
		handler(data)
	end
end)
snapshot.OnClientEvent:Connect(ZombieView.snapshot)

setMatch(workspace:GetAttribute("Mode") == "match")
action:FireServer("hello")
