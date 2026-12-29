--!strict
-- The big moment: a shaking egg, a crack, a flash, and the new dragon pops out.
-- Shown for new species, mutations and rare dragons; everyday hatches only get a small burst.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local Juice = require(script.Parent.Juice)
local Sounds = require(script.Parent.Sounds)
local Toasts = require(script.Parent.Toasts)
local Ui = require(script.Parent.Ui)

export type Hatch = { petId: number, species: string, mutation: string?, isNew: boolean, isFusion: boolean? }

local BIG_RARITIES = { Epic = true, Legendary = true, Mythic = true, Secret = true }
local MAX_QUEUE = 3
local SHAKES = 3
local SHAKE_SECONDS = 0.32
local SHOW_SECONDS = 2.8
local MIN_REVEAL_SECONDS = 0.8 -- taps meant for the egg must not skip the reveal
local RAY_COUNT = 12
local RAY_SPEED = 26 -- degrees per second

local player = Players.LocalPlayer

local HatchShow = {}

local queue: { Hatch } = {}
local playing = false
local dismissed = false
local canDismiss = false

local gui: ScreenGui = Ui.make("ScreenGui", {
	Name = "HatchShow",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
	Enabled = false,
	Parent = player:WaitForChild("PlayerGui"),
})
local shade: TextButton = Ui.make("TextButton", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(46, 26, 60),
	BackgroundTransparency = 0.3,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Parent = gui,
})
local stage = Ui.frame({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(560, 560),
	BackgroundTransparency = 1,
	Parent = gui,
})
local rays = Ui.frame({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.fromOffset(10, 10),
	BackgroundTransparency = 1,
	Parent = stage,
})
for index = 1, RAY_COUNT do
	Ui.frame({
		Name = "Ray",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(46, 1200),
		Rotation = (index - 1) * 180 / RAY_COUNT,
		BackgroundTransparency = 0.78,
		Parent = rays,
	}, {
		Ui.make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
end
local flash = Ui.frame({
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 20,
	Parent = gui,
})

local function caption(y: number, height: number, stroke: number): TextLabel
	return Ui.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, y),
		Size = UDim2.fromOffset(520, height),
		ZIndex = 5,
		Parent = stage,
	}, stroke)
end
local newLabel = caption(4, 50, 4)
local nameLabel = caption(394, 60, 5)
local rarityLabel = caption(456, 36, 3.5)
local incomeLabel = caption(494, 32, 3)

local function centerView(size: number): { [string]: any }
	return {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 4,
	}
end

local function describe(hatch: Hatch, species: Config.Species)
	local mutation = Config.MutationById[hatch.mutation or ""]
	newLabel.Text = if hatch.isNew then "NEW DRAGON!" elseif hatch.isFusion then "FUSION!" elseif mutation then "MUTATION!" else "WOW!"
	newLabel.TextColor3 = Ui.Colors.Gold
	nameLabel.Text = species.name
	rarityLabel.Text = if mutation then `{mutation.name} {species.rarity}` else species.rarity
	rarityLabel.TextColor3 = Config.RarityColors[species.rarity]
	incomeLabel.Text = `+{Format.cash(Profile.petIncome({ id = 0, species = species.id, mutation = hatch.mutation }))}/s`
	incomeLabel.TextColor3 = Ui.Colors.Green
end

local function setCaptions(visible: boolean)
	for _, label in { newLabel, nameLabel, rarityLabel, incomeLabel } do
		label.Visible = visible
	end
	rays.Visible = visible
end

local function shakeEgg(egg: ViewportFrame)
	for shake = 1, SHAKES do
		if dismissed then
			return
		end
		Sounds.play("crack", 0.9 + shake * 0.12)
		Juice.buzz("GameplayCollision")
		Ui.pop(egg, 1.06 + shake * 0.05)
		egg.Rotation = if shake % 2 == 0 then 13 else -13
		Ui.tween(egg, SHAKE_SECONDS, { Rotation = 0 }, Enum.EasingStyle.Elastic)
		task.wait(SHAKE_SECONDS)
	end
end

local function play(hatch: Hatch)
	local species = Config.SpeciesById[hatch.species]
	local color = Config.RarityColors[species.rarity]
	dismissed, canDismiss = false, false
	describe(hatch, species)
	setCaptions(false)
	Ui.scaleOf(stage).Scale = Hud.viewportScale()
	gui.Enabled = true

	local egg = Icons.egg(species, stage, centerView(300))
	shakeEgg(egg)
	egg:Destroy()

	flash.BackgroundTransparency = 0
	Ui.tween(flash, 0.45, { BackgroundTransparency = 1 })
	Sounds.play("shatter")
	Sounds.play("sparkle")
	Sounds.play("chime")
	Juice.buzz("GameplayExplosion")
	for _, ray in rays:GetChildren() do
		(ray :: Frame).BackgroundColor3 = color
	end
	setCaptions(true)
	local dragon = Icons.dragon(species, hatch.mutation, stage, centerView(360))
	Ui.pop(dragon, 0.2)
	Ui.pop(nameLabel, 0.4)
	Ui.pop(newLabel, 0.4)
	local waited = 0
	while waited < SHOW_SECONDS and not dismissed do
		waited += task.wait()
		canDismiss = waited >= MIN_REVEAL_SECONDS
	end
	dragon:Destroy()
	gui.Enabled = false
end

local function isSafe(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and not Layout.isInCanyon(root.Position.Z)
end

local function runQueue()
	playing = true
	while #queue > 0 do
		local hatch = table.remove(queue, 1) :: Hatch
		-- Never cover the screen of someone who is running from the dragon.
		if isSafe() then
			play(hatch)
		end
	end
	playing = false
end

function HatchShow.add(hatch: Hatch)
	local species = Config.SpeciesById[hatch.species]
	local mutation = Config.MutationById[hatch.mutation or ""]
	local name = (if mutation then mutation.name .. " " else "") .. species.name
	Toasts.show({ text = `{name} {if hatch.isFusion then "fused" else "hatched"}!`, tone = if mutation then "epic" else "good" })
	Sounds.play("shatter")
	if (hatch.isNew or mutation or BIG_RARITIES[species.rarity]) and #queue < MAX_QUEUE then
		table.insert(queue, hatch)
		if not playing then
			task.spawn(runQueue)
		end
	end
end

function HatchShow.step(dt: number, now: number)
	if gui.Enabled and not isSafe() then
		dismissed = true
		gui.Enabled = false
		table.clear(queue)
	end
	if gui.Enabled then
		rays.Rotation = (rays.Rotation + RAY_SPEED * dt) % 360
		stage.Position = UDim2.new(0.5, 0, 0.5, math.sin(now * 2) * 5)
	end
end

shade.Activated:Connect(function()
	if canDismiss then
		dismissed = true
	end
end)

return HatchShow
