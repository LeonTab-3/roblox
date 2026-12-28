--!strict
-- Always-visible interface: wake meter, cash, hints, notices and the side buttons.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local DragonCycle = require(ReplicatedStorage.Shared.DragonCycle)
local Format = require(ReplicatedStorage.Shared.Format)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local world = ReplicatedStorage:WaitForChild("WorldState")

local MAX_NOTICES = 4
local NOTICE_SECONDS = 4
local REFERENCE_HEIGHT = 720

local TONES = {
	good = Ui.Colors.Green,
	bad = Ui.Colors.Red,
	info = Ui.Colors.Blue,
	epic = Ui.Colors.Pink,
}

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
local tint: Frame = Ui.make("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 60, 20),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Parent = tintGui,
})

-- Wake meter -------------------------------------------------------------------------------

local meterFrame: Frame = Ui.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 6),
	Size = UDim2.fromOffset(360, 34),
	BackgroundColor3 = Ui.Colors.Ink,
	Parent = gui,
}, { Ui.corner(17), Ui.outline(3, Ui.Colors.White) })
local meterFill: Frame = Ui.make("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Ui.Colors.Green,
	Parent = meterFrame,
}, { Ui.corner(17) })
local meterLabel = Ui.label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -24, 0, 22),
	ZIndex = 3,
	Parent = meterFrame,
})
local moonLabel = Ui.label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 44),
	Size = UDim2.fromOffset(330, 18),
	Parent = gui,
})

local function updateMeter(now: number)
	local phase = world:GetAttribute("Phase") or "Sleep"
	local meter = (world:GetAttribute("Meter") or 0) :: number
	local elapsed = now - ((world:GetAttribute("PhaseStart") or now) :: number)
	local fill, color, text = meter / 100, Ui.Colors.Green, "💤 Dragon is asleep"
	if phase == "Stir" then
		local left = DragonCycle.duration("Stir") - elapsed
		fill, color, text = 1, Ui.Colors.Gold, `⚠️ IT'S WAKING UP! HIDE! {Format.duration(left)}`
	elseif phase == "Fire" then
		fill, color, text = 1, Ui.Colors.Red, "🔥 FIRE! STAY IN A GREEN ALCOVE!"
	elseif phase == "Rest" then
		fill, color, text = 0, Ui.Colors.Green, "😴 Dozing off again..."
	elseif meter >= 70 then
		color, text = Ui.Colors.Gold, "👀 Dragon is getting restless"
	end
	meterFill.Size = UDim2.fromScale(math.clamp(fill, 0, 1), 1)
	meterFill.BackgroundColor3 = color
	meterLabel.Text = text
end

local function updateMoon(now: number)
	local activeUntil = (world:GetAttribute("BloodMoonUntil") or 0) :: number
	local nextAt = (world:GetAttribute("BloodMoonNext") or 0) :: number
	if now < activeUntil then
		moonLabel.TextColor3 = Ui.Colors.Red
		moonLabel.Text = `🌕 BLOOD MOON: {Config.BloodMoonLuck}x mutations! {Format.duration(activeUntil - now)}`
	else
		moonLabel.TextColor3 = Ui.Colors.White
		moonLabel.Text = `🌕 Blood Moon in {Format.duration(nextAt - now)}`
	end
end

-- Cash -------------------------------------------------------------------------------------

local cashFrame: Frame = Ui.make("Frame", {
	-- Top left: the bottom corners belong to the thumbstick and jump button on phones.
	Position = UDim2.fromOffset(12, 6),
	Size = UDim2.fromOffset(240, 84),
	BackgroundTransparency = 1,
	Parent = gui,
})
local cashLabel = Ui.label({
	Size = UDim2.new(1, 0, 0, 44),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Ui.Colors.Gold,
	Text = "$0",
	Parent = cashFrame,
})
local incomeLabel = Ui.label({
	Position = UDim2.fromOffset(0, 44),
	Size = UDim2.new(1, 0, 0, 20),
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = cashFrame,
})
local baseLabel = Ui.label({
	Position = UDim2.fromOffset(0, 64),
	Size = UDim2.new(1, 0, 0, 20),
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = cashFrame,
})

-- Hint -------------------------------------------------------------------------------------

local hintLabel = Ui.label({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -88),
	Size = UDim2.fromOffset(460, 28),
	TextColor3 = Ui.Colors.Gold,
	Text = "Loading your lair...",
	Parent = gui,
})

local function chooseHint(state: any): string
	local eggs = (player:GetAttribute("EggsCarried") or 0) :: number
	if player:GetAttribute("IsThief") then
		return "🏃 Run to YOUR base before you get bonked!"
	elseif player:GetAttribute("Overheating") then
		return "🥵 Too hot! You need a better Heat Suit"
	elseif eggs >= state.capacity then
		return "🏠 Backpack full! Bring your eggs home"
	elseif eggs > 0 then
		return `🥚 {eggs}/{state.capacity} eggs. Grab more or run home`
	elseif state.petCount == 0 then
		return "🥚 Run into the canyon and grab an egg!"
	elseif state.cash == 0 and state.pending >= 5 then
		return "💰 Step on the golden pad to collect your cash"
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
	cashLabel.Text = Format.cash(state.cash)
	incomeLabel.Text = `{Format.cash(state.income)}/s`
	baseLabel.Text = `🐲 {state.petCount}/{state.slots} dragons`
	hintLabel.Text = chooseHint(state)
end

-- Notices ----------------------------------------------------------------------------------

local noticeList: Frame = Ui.make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 74),
	Size = UDim2.fromOffset(440, 170),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	Ui.make("UIListLayout", {
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local noticeCount = 0

function Hud.notify(notice: { text: string, tone: string, sound: string? })
	noticeCount += 1
	local label = Ui.label({
		Name = "Notice",
		LayoutOrder = -noticeCount, -- newest on top
		Size = UDim2.new(1, 0, 0, 26),
		TextColor3 = TONES[notice.tone] or Ui.Colors.White,
		Text = notice.text,
		Parent = noticeList,
	})
	Ui.pop(label)
	if notice.sound then
		Sounds.play(notice.sound)
	end
	local notices = {}
	for _, child in noticeList:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(notices, child)
		end
	end
	table.sort(notices, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for index = MAX_NOTICES + 1, #notices do
		notices[index]:Destroy()
	end
	task.delay(NOTICE_SECONDS, function()
		label:Destroy()
	end)
end

-- Side buttons -----------------------------------------------------------------------------

local sideBar: Frame = Ui.make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.42, 0),
	Size = UDim2.fromOffset(120, 230),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	Ui.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local buttonCount = 0

function Hud.addButton(text: string, color: Color3, onClick: () -> ())
	buttonCount += 1
	Ui.button({
		LayoutOrder = buttonCount,
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundColor3 = color,
		Text = text,
		Parent = sideBar,
	}, onClick)
end

-- Loop -------------------------------------------------------------------------------------

local scales: { UIScale } = {}
for _, frame in { meterFrame, cashFrame, hintLabel, noticeList, sideBar, moonLabel } :: { any } do
	table.insert(scales, Ui.make("UIScale", { Parent = frame }))
end

function Hud.viewportScale(): number
	local camera = Workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else REFERENCE_HEIGHT
	return math.clamp(height / REFERENCE_HEIGHT, 0.62, 1.4)
end

function Hud.step(now: number)
	updateMeter(now)
	updateMoon(now)
	local scale = Hud.viewportScale()
	for _, uiScale in scales do
		uiScale.Scale = scale
	end
	moonLabel.Position = UDim2.new(0.5, 0, 0, 6 + 40 * scale)
	noticeList.Position = UDim2.new(0.5, 0, 0, 6 + 66 * scale)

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
