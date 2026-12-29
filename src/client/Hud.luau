--!strict
-- Always-visible interface: wake meter, cash, hints and the side buttons.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local DragonCycle = require(ReplicatedStorage.Shared.DragonCycle)
local Format = require(ReplicatedStorage.Shared.Format)
local Profile = require(ReplicatedStorage.Shared.Profile)
local Rewards = require(ReplicatedStorage.Shared.Rewards)

local Guide = require(script.Parent.Guide)
local Icons = require(script.Parent.Icons)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local world = ReplicatedStorage:WaitForChild("WorldState")

local REFERENCE_HEIGHT = 720
local TILE = 78
local TILE_GAP = 12
local SIDE_ROWS = 4
local COUNT_SPEED = 0.18 -- share of the difference the cash counter closes per frame

local Hud = {}

local gui: ScreenGui = Ui.make("ScreenGui", {
	Name = "Hud",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
Hud.gui = gui

-- Fire and heat tint, behind everything else and across the whole screen.
local tintGui: ScreenGui = Ui.make("ScreenGui", {
	Name = "Tint",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = -1,
	Parent = player:WaitForChild("PlayerGui"),
})
local tint: Frame = Ui.frame({
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 60, 20),
	BackgroundTransparency = 1,
	Parent = tintGui,
})

-- Wake meter -------------------------------------------------------------------------------

local meterFrame = Ui.frame({
	Name = "Meter",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	Size = UDim2.fromOffset(420, 44),
	BackgroundColor3 = Ui.Colors.Window,
	Parent = gui,
}, { Ui.corner(22), Ui.edge(0.2, Ui.Colors.White) })
Ui.shadow(meterFrame, 14, 0.6)
local meterTrack = Ui.frame({
	Position = UDim2.fromOffset(5, 5),
	Size = UDim2.new(1, -10, 1, -10),
	BackgroundTransparency = 1,
	Parent = meterFrame,
})
local meterFill = Ui.frame({
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Ui.Colors.Green,
	Parent = meterTrack,
}, { Ui.corner(17), Ui.shine(0.14) })
local meterLabel = Ui.text({
	TextXAlignment = Enum.TextXAlignment.Center,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 16, 0.5, 0),
	Size = UDim2.new(1, -76, 0, 23),
	ZIndex = 3,
	Parent = meterFrame,
})
local dragonBadge = Ui.frame({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0, 8, 0.5, 0),
	Size = UDim2.fromOffset(62, 62),
	BackgroundColor3 = Ui.Colors.Window,
	ZIndex = 4,
	Parent = meterFrame,
}, { Ui.corner(31), Ui.edge(0.2, Ui.Colors.White) })
Icons.dragon(Config.SpeciesById.magmaw, nil, dragonBadge, { Size = UDim2.fromScale(1, 1), ZIndex = 5 })

local moonFrame = Ui.frame({
	Name = "Moon",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 58),
	Size = UDim2.fromOffset(230, 28),
	BackgroundColor3 = Color3.fromRGB(104, 84, 180),
	Parent = gui,
}, { Ui.corner(14), Ui.edge(0.5, Ui.Colors.White), Ui.shine(0.2) })
Icons.add("moon", moonFrame, { Position = UDim2.fromOffset(2, 0), Size = UDim2.fromOffset(28, 28) })
local moonLabel = Ui.label({
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 34, 0.5, 0),
	Size = UDim2.new(1, -46, 0, 18),
	Parent = moonFrame,
}, 1.5)

local function updateMeter(now: number)
	local phase = world:GetAttribute("Phase") or "Sleep"
	local meter = (world:GetAttribute("Meter") or 0) :: number
	local elapsed = now - ((world:GetAttribute("PhaseStart") or now) :: number)
	local fill, color, text = meter / 100, Ui.Colors.Green, "Shhh... the dragon sleeps"
	local tilt = math.sin(now * 1.4) * 3
	if phase == "Stir" then
		local left = DragonCycle.duration("Stir") - elapsed
		fill, color, text = 1, Ui.Colors.Gold, `IT'S WAKING UP! HIDE! {Format.duration(left)}`
		tilt = math.sin(now * 30) * 10
	elseif phase == "Fire" then
		fill, color, text = 1, Ui.Colors.Red, "FIRE! STAY IN A GREEN CAVE!"
		tilt = math.sin(now * 45) * 14
	elseif phase == "Rest" then
		fill, color, text = 0, Ui.Colors.Green, "Dozing off again..."
	elseif meter >= 70 then
		color, text = Ui.Colors.Orange, "The dragon is getting restless!"
		tilt = math.sin(now * 10) * 6
	end
	local target = math.clamp(fill, 0, 1)
	meterFill.Size = UDim2.fromScale(meterFill.Size.X.Scale + (target - meterFill.Size.X.Scale) * 0.15, 1)
	meterFill.BackgroundColor3 = meterFill.BackgroundColor3:Lerp(color, 0.2)
	meterLabel.Text = text
	dragonBadge.Rotation = tilt
end

local function updateMoon(now: number)
	local activeUntil = (world:GetAttribute("BloodMoonUntil") or 0) :: number
	local nextAt = (world:GetAttribute("BloodMoonNext") or 0) :: number
	if now < activeUntil then
		moonFrame.BackgroundColor3 = Ui.Colors.Red
		moonLabel.Text = `{Config.BloodMoonLuck}x MUTATIONS! {Format.duration(activeUntil - now)}`
	else
		moonFrame.BackgroundColor3 = Color3.fromRGB(104, 84, 180)
		moonLabel.Text = `Blood Moon in {Format.duration(nextAt - now)}`
	end
end

-- Cash -------------------------------------------------------------------------------------

-- Top left: the bottom corners belong to the thumbstick and jump button on phones.
local cashFrame = Ui.frame({
	Name = "Cash",
	Position = UDim2.fromOffset(12, 8),
	Size = UDim2.fromOffset(230, 92),
	BackgroundTransparency = 1,
	Parent = gui,
})
local cashPill = Ui.frame({
	Position = UDim2.fromOffset(18, 4),
	Size = UDim2.fromOffset(200, 46),
	BackgroundColor3 = Ui.Colors.Window,
	Parent = cashFrame,
}, { Ui.corner(23), Ui.edge(0.2, Ui.Colors.White) })
Ui.shadow(cashPill, 12, 0.65)
local cashIcon = Icons.add("coin", cashFrame, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(28, 27),
	Size = UDim2.fromOffset(54, 54),
	ZIndex = 3,
})
local cashLabel = Ui.text({
	Position = UDim2.fromOffset(44, 6),
	Size = UDim2.new(1, -58, 1, -12),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "$0",
	Parent = cashPill,
})

local function chip(x: number, width: number, color: Color3): TextLabel
	local frame = Ui.frame({
		Position = UDim2.fromOffset(x, 58),
		Size = UDim2.fromOffset(width, 28),
		BackgroundColor3 = color,
		Parent = cashFrame,
	}, { Ui.corner(14), Ui.edge(0.5, Ui.Colors.White), Ui.shine() })
	return Ui.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -16, 0, 18),
		Parent = frame,
	}, 1.5)
end
local incomeLabel = chip(22, 92, Ui.Colors.Green)
local petLabel = chip(122, 96, Ui.Colors.Orange)

Hud.cashIcon = cashIcon
local shownCash, targetCash = 0, 0

function Hud.bounceCash()
	Ui.pop(cashIcon, 1.3)
end

local function updateCash()
	if shownCash == targetCash then
		return
	end
	local gap = targetCash - shownCash
	shownCash = if math.abs(gap) < math.max(1, targetCash * 0.004) then targetCash else shownCash + gap * COUNT_SPEED
	cashLabel.Text = Format.cash(math.floor(shownCash))
end

-- Hint -------------------------------------------------------------------------------------

local hintFrame = Ui.frame({
	Name = "Hint",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -84),
	Size = UDim2.fromOffset(440, 44),
	BackgroundColor3 = Ui.Colors.Window,
	Parent = gui,
}, { Ui.corner(22), Ui.edge(0.2, Ui.Colors.White) })
Ui.shadow(hintFrame, 12, 0.65)
local hintLabel = Ui.text({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -36, 0, 24),
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "Loading your lair...",
	Parent = hintFrame,
})

local function canAfford(state: any): boolean
	for kind, level in state.upgrades do
		local cost = Profile.upgradeCost(kind, level)
		if cost and state.cash >= cost then
			return true
		end
	end
	return false
end

local function chooseHint(state: any): string
	local eggs = (player:GetAttribute("EggsCarried") or 0) :: number
	if player:GetAttribute("IsThief") then
		return "🏃 Run to YOUR base before you get bonked!"
	elseif player:GetAttribute("Overheating") then
		return "🥵 Too hot! You need a better Heat Suit"
	elseif eggs >= state.capacity then
		return "🏠 Backpack full! Go home and place your eggs"
	elseif eggs > 0 then
		return `🥚 {eggs}/{state.capacity} eggs. Grab more, or place them in your base`
	elseif state.petCount == 0 then
		return "🥚 Run into the canyon and grab an egg!"
	elseif state.hatching > 0 then
		return "👆 Tap your egg to crack it open!"
	end
	if Guide.isNewcomer(state) then
		local goal = Guide.goal(state, eggs)
		if goal == "upgrade" then
			return "👟 You can buy Swift Boots! Open Upgrades"
		elseif goal == "collect" then
			return "💰 Step on the golden pad to collect your cash"
		end
		return "🥚 Your dragon earns cash! Go grab another egg"
	end
	local suitCost = Profile.upgradeCost("suit", state.upgrades.suit)
	if suitCost and state.cash >= suitCost then
		return "🧥 You can afford a Heat Suit! Open Upgrades"
	elseif state.cash >= state.rebirthCost then
		return "🔥 You are ready to rebirth!"
	end
	return ""
end

function Hud.update(state: any)
	targetCash = state.cash
	incomeLabel.Text = `+{Format.cash(state.income)}/s`
	petLabel.Text = `🐲 {state.petCount}/{state.slots}`
	local hint = chooseHint(state)
	if hint ~= hintLabel.Text and hint ~= "" then
		hintLabel.Text = hint
		Ui.pop(hintFrame, 1.08)
	end
	hintFrame.Visible = hint ~= ""
	Hud.setBadge("Upgrades", canAfford(state))
	Hud.setBadge("Rebirth", state.cash >= state.rebirthCost)
	Hud.setBadge("Fusion", Profile.canFuse(state.fusions))
	Hud.setBadge("Daily", Rewards.hasClaim(state.gift, state.quests, Workspace:GetServerTimeNow()))
end

-- Side buttons -----------------------------------------------------------------------------

local sideBar = Ui.frame({
	Name = "SideBar",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 14, 0.56, 0),
	Size = UDim2.fromOffset(TILE * 2 + TILE_GAP, TILE * SIDE_ROWS + TILE_GAP * (SIDE_ROWS - 1)),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	Ui.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(TILE, TILE),
		CellPadding = UDim2.fromOffset(TILE_GAP, TILE_GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local buttonCount = 0
local badges: { [string]: Frame } = {}

function Hud.addButton(name: string, icon: string, color: Color3, onClick: () -> ())
	buttonCount += 1
	-- The grid sets the size of this holder, so the button inside is free to bounce.
	local holder = Ui.frame({ LayoutOrder = buttonCount, BackgroundTransparency = 1, Parent = sideBar })
	local button = Ui.button({
		Name = "Open" .. name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Parent = holder,
	}, Ui.Colors.Card, nil, onClick)
	Icons.add(icon, button.face, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 9),
		Size = UDim2.fromOffset(42, 42),
		ZIndex = 3,
	})
	Ui.text({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -7),
		Size = UDim2.new(1, -8, 0, 15),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Text = name,
		Parent = button.face,
	})
	-- A thin line in the button's colour, like a selected item in Windows.
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -2),
		Size = UDim2.fromOffset(22, 3),
		BackgroundColor3 = color,
		ZIndex = 4,
		Parent = button.face,
	}, { Ui.corner(2) })
	badges[name] = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 8),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = Ui.Colors.Red,
		Visible = false,
		ZIndex = 5,
		Parent = button.root,
	}, { Ui.corner(14), Ui.edge(0, Ui.Colors.White) })
	Ui.label({ Size = UDim2.fromScale(1, 1), ZIndex = 6, Text = "!", Parent = badges[name] }, 2)
end

-- For things nobody needs often: a small button next to the cash.
function Hud.addSmallButton(name: string, icon: string, color: Color3, onClick: () -> ())
	local button = Ui.button({
		Name = "Open" .. name,
		Position = UDim2.fromOffset(226, 3),
		Size = UDim2.fromOffset(48, 48),
		Parent = cashFrame, -- shares its scale on small screens
	}, color, nil, onClick)
	Icons.add(icon, button.face, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.68, 0.68),
		ZIndex = 3,
	})
end

function Hud.setBadge(name: string, visible: boolean)
	local badge = badges[name]
	if badge and badge.Visible ~= visible then
		badge.Visible = visible
		if visible then
			Ui.pop(badge, 0.2)
		end
	end
end

-- Loop -------------------------------------------------------------------------------------

local scaled = { meterFrame, moonFrame, cashFrame, sideBar }

function Hud.viewportScale(): number
	local camera = Workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else REFERENCE_HEIGHT
	return math.clamp(height / REFERENCE_HEIGHT, 0.6, 1.4)
end

-- Narrow screens (phones held upright) have no room for the meter next to the cash.
local function topOffset(scale: number): number
	local camera = Workspace.CurrentCamera
	local width = if camera then camera.ViewportSize.X else REFERENCE_HEIGHT
	return if width < 900 * scale then 104 * scale else 8
end

function Hud.toastTop(): number
	local scale = Hud.viewportScale()
	return topOffset(scale) + 90 * scale
end

function Hud.step(now: number)
	updateMeter(now)
	updateMoon(now)
	updateCash()
	local scale = Hud.viewportScale()
	for _, frame in scaled do
		Ui.scaleOf(frame).Scale = scale
	end
	local top = topOffset(scale)
	meterFrame.Position = UDim2.new(0.5, 10 * scale, 0, top)
	moonFrame.Position = UDim2.new(0.5, 10 * scale, 0, top + 52 * scale)
	hintFrame.Size = UDim2.fromOffset(440 * scale, 44 * scale)
	hintLabel.Size = UDim2.new(1, -36 * scale, 0, 24 * scale)
	for _, badge in badges do
		if badge.Visible then
			badge.Rotation = math.sin(now * 6) * 8
		end
	end

	local strength = 0
	if world:GetAttribute("Phase") == "Fire" then
		strength = 0.18
	end
	if player:GetAttribute("Overheating") then
		strength = math.max(strength, 0.2 + 0.1 * math.sin(now * 8))
	end
	tint.BackgroundTransparency += ((1 - strength) - tint.BackgroundTransparency) * 0.15
end

return Hud
