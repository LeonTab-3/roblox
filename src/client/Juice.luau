--!strict
-- Small rewards for the senses: floating symbols, shell splinters, flying coins and vibration.

local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent.Ui)

local Juice = {}

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local MAX_COINS = 10
local COIN_SECONDS = 0.6

local random = Random.new()
local folder: Folder = Ui.make("Folder", { Name = "Juice", Parent = Workspace })
local coinGui: ScreenGui? = nil
local haptics: { [string]: HapticEffect } = {}

for _, name in { "UIClick", "UINotification", "GameplayCollision", "GameplayExplosion" } do
	haptics[name] = Ui.make("HapticEffect", { Type = (Enum.HapticEffectType :: any)[name], Parent = folder })
end

function Juice.buzz(kind: string)
	haptics[kind]:Play()
end

local function anchor(position: Vector3, seconds: number): BasePart
	local part = Ui.make("Part", {
		Name = "JuiceAnchor",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(position),
		Parent = folder,
	})
	task.delay(seconds, function()
		part:Destroy()
	end)
	return part
end

-- Text or an emoji that rises and fades above a spot in the world.
function Juice.float(position: Vector3, text: string, color: Color3?, size: number?)
	local offset = Vector3.new(random:NextNumber(-1.2, 1.2), 0, random:NextNumber(-1.2, 1.2))
	local pixels = size or 44
	local gui: BillboardGui = Ui.make("BillboardGui", {
		Size = UDim2.fromOffset(pixels * 3, pixels),
		AlwaysOnTop = true,
		Parent = anchor(position + offset, 1.1),
	})
	local label = Ui.label({
		Size = UDim2.fromScale(1, 1),
		Text = text,
		TextColor3 = color or Ui.Colors.White,
		Parent = gui,
	})
	Ui.pop(label, 0.3)
	Ui.tween(gui, 1, { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) })
	task.delay(0.6, function()
		Ui.tween(label, 0.4, { TextTransparency = 1 })
		Ui.tween(label:FindFirstChildOfClass("UIStroke") :: UIStroke, 0.4, { Transparency = 1 })
	end)
end

function Juice.burst(position: Vector3, color: Color3, count: number)
	local emitter: ParticleEmitter = Ui.make("ParticleEmitter", {
		Texture = SPARK,
		Color = ColorSequence.new(Ui.Colors.White, color),
		LightEmission = 0.6,
		Enabled = false,
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(8, 16),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
		Acceleration = Vector3.new(0, -8, 0),
		Size = NumberSequence.new(1.1, 0),
		Parent = anchor(position, 1.4),
	})
	emitter:Emit(count)
end

-- Bits of eggshell that hop off and fall down.
function Juice.shards(position: Vector3, color: Color3, count: number)
	for _ = 1, count do
		local angle, reach = random:NextNumber(0, math.pi * 2), random:NextNumber(1.5, 3.4)
		local start = position + Vector3.new(math.cos(angle), 0.4, math.sin(angle))
		local size = random:NextNumber(0.25, 0.6)
		local shard = Ui.make("WedgePart", {
			Name = "Shard",
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Color = color,
			Size = Vector3.new(0.12, size, size),
			CFrame = CFrame.new(start) * CFrame.Angles(angle, angle * 2, 0),
			Parent = folder,
		})
		local peak = CFrame.new(position + Vector3.new(math.cos(angle) * reach * 0.6, 1.8, math.sin(angle) * reach * 0.6))
		local landing = CFrame.new(position + Vector3.new(math.cos(angle) * reach, -1.5, math.sin(angle) * reach))
		Ui.tween(shard, 0.18, { CFrame = peak * CFrame.Angles(angle * 3, 2, 1) })
		task.delay(0.18, function()
			local goal = { CFrame = landing * CFrame.Angles(angle * 5, 4, 2), Transparency = 0.6 }
			Ui.tween(shard, 0.35, goal, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		task.delay(0.6, function()
			shard:Destroy()
		end)
	end
end

local function coinLayer(): ScreenGui
	local existing = coinGui
	if existing then
		return existing
	end
	local created: ScreenGui = Ui.make("ScreenGui", {
		Name = "Coins",
		ResetOnSpawn = false,
		DisplayOrder = 4,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"),
	})
	coinGui = created
	return created
end

-- Coins hop out of a spot in the world and fly into the cash counter.
function Juice.coins(from: Vector3, target: GuiObject, count: number, onLand: () -> ())
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local screen, visible = camera:WorldToScreenPoint(from)
	local start = if visible
		then Vector2.new(screen.X, screen.Y)
		else Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y * 0.6)
	local goal = target.AbsolutePosition + target.AbsoluteSize / 2
	for index = 1, math.min(count, MAX_COINS) do
		local coin = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(start.X, start.Y),
			Size = UDim2.fromOffset(26, 26),
			BackgroundColor3 = Ui.Colors.Gold,
			Parent = coinLayer(),
		}, { Ui.corner(13), Ui.outline(2.5), Ui.shine(0.25) })
		Ui.text({
			Size = UDim2.fromScale(1, 1),
			Text = "$",
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = coin,
		})
		local hop = UDim2.fromOffset(start.X + random:NextNumber(-70, 70), start.Y + random:NextNumber(-70, 20))
		Ui.tween(coin, 0.2, { Position = hop }, Enum.EasingStyle.Back)
		task.delay(0.2 + index * 0.04, function()
			local move = { Position = UDim2.fromOffset(goal.X, goal.Y), Size = UDim2.fromOffset(16, 16) }
			Ui.tween(coin, COIN_SECONDS, move, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		task.delay(0.2 + index * 0.04 + COIN_SECONDS, function()
			coin:Destroy()
			onLand()
		end)
	end
end

return Juice
