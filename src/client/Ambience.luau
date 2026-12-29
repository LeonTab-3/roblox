--!strict
-- Mood of the place you are in: music, birds, cave rumble, drifting particles and light.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)

local Sounds = require(script.Parent.Sounds)
local Toasts = require(script.Parent.Toasts)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local world = ReplicatedStorage:WaitForChild("WorldState")

local rgb = Color3.fromRGB
local LAVA_ZONE = 5
local DAY = { clock = Lighting.ClockTime, ambient = Lighting.OutdoorAmbient, tint = rgb(255, 255, 255) }
local BLOOD_MOON = { clock = 20.5, ambient = rgb(190, 90, 110), tint = rgb(255, 196, 200) }
local FIRE_TINT = rgb(255, 206, 170)
local MOOD_SPEED = 0.04

-- Petals in the hub, then one kind of drifting speck per zone.
local HUB_LOOK = { color = rgb(255, 190, 214), rise = -1.2 }
local ZONE_LOOKS = {
	{ color = rgb(255, 226, 150), rise = 0.4 },
	{ color = rgb(150, 255, 140), rise = 0.8 },
	{ color = rgb(170, 220, 255), rise = 0.5 },
	{ color = rgb(255, 250, 230), rise = -0.6 },
	{ color = rgb(255, 130, 50), rise = 3 },
	{ color = rgb(255, 220, 90), rise = 1 },
}

local Ambience = {}

local cloud: Part
local specks: ParticleEmitter
local mood = Lighting:WaitForChild("Mood") :: ColorCorrectionEffect
local currentZone: number? = -1

local function applyZone(zone: number?)
	local look = if zone then ZONE_LOOKS[zone] else HUB_LOOK
	specks.Color = ColorSequence.new(look.color)
	specks.Acceleration = Vector3.new(0, look.rise, 0)
	if zone then
		local info = Config.Zones[zone]
		Toasts.banner(info.name, info.cap:Lerp(Ui.Colors.White, 0.25))
	end
end

local function updateSounds(zone: number?, inCanyon: boolean, phase: string)
	local danger = phase == "Stir" or phase == "Fire"
	Sounds.setLevel("music", if danger then 0 elseif inCanyon then 0.45 else 1)
	Sounds.setLevel("birds", if inCanyon then 0 else 1)
	Sounds.setLevel("leaves", if inCanyon and zone ~= 2 then 0 else 1)
	Sounds.setLevel("cave", if inCanyon then 1 else 0)
	Sounds.setLevel("lava", if zone == LAVA_ZONE then 1 else 0)
	Sounds.setLevel("rumble", if danger then (if inCanyon then 1 else 0.35) else 0)
	Sounds.setLevel("fire", if phase == "Fire" then (if inCanyon then 1 else 0.25) else 0)
end

local function updateLight(now: number, phase: string)
	local isBloodMoon = now < ((world:GetAttribute("BloodMoonUntil") or 0) :: number)
	local goal = if isBloodMoon then BLOOD_MOON else DAY
	Lighting.ClockTime += (goal.clock - Lighting.ClockTime) * MOOD_SPEED
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(goal.ambient, MOOD_SPEED)
	mood.TintColor = mood.TintColor:Lerp(if phase == "Fire" then FIRE_TINT else goal.tint, MOOD_SPEED)
end

function Ambience.start()
	cloud = Ui.make("Part", {
		Name = "Specks",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(90, 36, 90),
		Parent = Workspace,
	})
	specks = Ui.make("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 22,
		Lifetime = NumberRange.new(4, 7),
		Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new(0.34),
		LightEmission = 0.4,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.3),
			NumberSequenceKeypoint.new(0.8, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = cloud,
	})
end

function Ambience.step(now: number, phase: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local z = if root then root.Position.Z else 1
	local zone = Layout.zoneAt(z)
	if zone ~= currentZone then
		currentZone = zone
		applyZone(zone)
	end
	if root then
		cloud.CFrame = CFrame.new(root.Position + Vector3.new(0, 12, 0))
	end
	updateSounds(zone, Layout.isInCanyon(z), phase)
	updateLight(now, phase)
end

return Ambience
