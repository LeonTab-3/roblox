--!strict
-- What is inside the windows: upgrades, dragon index, rebirth and settings.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Profile = require(ReplicatedStorage.Shared.Profile)

local DailyPanel = require(script.Parent.DailyPanel)
local DonatePanel = require(script.Parent.DonatePanel)
local FusionPanel = require(script.Parent.FusionPanel)
local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local Rows = require(script.Parent.Rows)
local ShopPanel = require(script.Parent.ShopPanel)
local TitlePanel = require(script.Parent.TitlePanel)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent

local MAX_PIPS = 10
local INDEX_COLUMNS, INDEX_CARD, INDEX_GAP = 3, Vector2.new(186, 162), 14
local PROGRESS_HEIGHT = 36
local REBIRTH_LINE, REBIRTH_BUTTON, REBIRTH_GAP = 66, 78, 14
local UPGRADE_LOOKS: { [string]: { icon: string, color: Color3 } } = {
	suit = { icon = "suit", color = Ui.Colors.Orange },
	speed = { icon = "boot", color = Ui.Colors.Blue },
	gold = { icon = "coin", color = Ui.Colors.Gold },
	nest = { icon = "nest", color = Ui.Colors.Pink },
	warmer = { icon = "egg", color = Ui.Colors.Orange },
	quiet = { icon = "hush", color = Ui.Colors.Purple },
	shield = { icon = "shield", color = Ui.Colors.Blue },
	carry = { icon = "backpack", color = Color3.fromRGB(240, 190, 130) },
	luck = { icon = "clover", color = Ui.Colors.Green },
}

local Panels = {}

-- Upgrades ---------------------------------------------------------------------------------

local function describeUpgrade(kind: string, level: number): string
	if kind == "suit" then
		local zone = Config.Zones[level + 2]
		return if zone then `Unlocks {zone.name}` else "Every zone is safe"
	elseif kind == "speed" then
		return `Speed {Config.BaseWalkSpeed + level * Config.SpeedPerLevel}`
	elseif kind == "gold" then
		return `+{math.floor(level * Config.GoldPerLevel * 100 + 0.5)}% cash from your animals`
	elseif kind == "nest" then
		return `{level} extra {if level == 1 then "nest" else "nests"}`
	elseif kind == "warmer" then
		return `Eggs hatch {math.floor(level * Config.WarmerPerLevel * 100 + 0.5)}% faster`
	elseif kind == "quiet" then
		return `{math.floor(level * Config.QuietPerLevel * 100 + 0.5)}% less noise`
	elseif kind == "shield" then
		return `Shield lasts {Config.ShieldSeconds + level * Config.ShieldPerLevel}s`
	elseif kind == "carry" then
		local eggs = Config.BaseCarry + level
		return `Carry {eggs} {if eggs == 1 then "egg" else "eggs"}`
	end
	return string.format("Mutation luck x%.2f", 1 + level * Config.LuckPerLevel)
end

-- A row of little lamps, one per level (or per share of the levels when there are many).
local function addPips(card: Instance, count: number): { Frame }
	local holder = Ui.frame({
		Position = UDim2.fromOffset(92, 64),
		Size = UDim2.new(1, -262, 0, 12),
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		Ui.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 5),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local pips = {}
	for index = 1, count do
		pips[index] = Ui.frame({
			LayoutOrder = index,
			Size = UDim2.new(1 / count, -5, 1, 0),
			Parent = holder,
		}, { Ui.corner(6) })
	end
	return pips
end

local function buildUpgrades()
	local window = Windows.create("Upgrades", "UPGRADES", "arrow", Ui.Colors.Green)
	Rows.addList(window.body)
	Rows.fit(window, #Config.UpgradeOrder)
	local rows: { [string]: { row: Rows.Row, pips: { Frame }, level: number? } } = {}
	for order, kind in Config.UpgradeOrder do
		local look = UPGRADE_LOOKS[kind]
		local row = Rows.create(window.body, order, look.icon, look.color, function()
			actionRemote:FireServer("upgrade", kind)
		end)
		local levels = (Config.Upgrades :: any)[kind].maxLevel
		rows[kind] = { row = row, pips = addPips(row.card, math.min(MAX_PIPS, levels)), level = nil }
	end
	window.update = function(state)
		for kind, entry in rows do
			local definition = (Config.Upgrades :: any)[kind]
			local row, level = entry.row, state.upgrades[kind]
			local cost = Profile.upgradeCost(kind, level)
			row.title.Text = `{definition.name}  Lv {level}`
			row.detail.Text = describeUpgrade(kind, level)
			local affordable = cost ~= nil and state.cash >= cost
			Rows.setButton(
				row.button,
				if cost then Format.cash(cost) else "MAX",
				if affordable then Ui.Colors.Green elseif cost then Ui.Colors.Grey else Ui.Colors.Gold
			)
			for index, pip in entry.pips do
				local lit = level / definition.maxLevel >= index / #entry.pips
				pip.BackgroundColor3 = if lit then UPGRADE_LOOKS[kind].color else Ui.Colors.CardShade
			end
			if entry.level and level > entry.level then
				Ui.pop(row.card, 1.06)
			end
			entry.level = level
		end
	end
end

-- Index ------------------------------------------------------------------------------------

local function createIndexCard(parent: Instance, order: number, species: Config.Species, known: boolean): Frame
	local rarityColor = Config.RarityColors[species.rarity]
	local card = Ui.frame({
		LayoutOrder = order,
		BackgroundColor3 = if known then rarityColor:Lerp(Ui.Colors.Card, 0.82) else Ui.Colors.CardShade,
		Parent = parent,
	}, { Ui.corner(22), Ui.edge(0.3) })
	Icons.dragon(species, nil, card, {
		Size = UDim2.new(1, 0, 0, 104),
		ImageColor3 = if known then Ui.Colors.White else Color3.fromRGB(24, 22, 38),
	})
	Ui.text({
		Position = UDim2.new(0, 6, 0, 101),
		Size = UDim2.new(1, -12, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Text = if known then species.name else "???",
		Parent = card,
	})
	local pill = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 128),
		Size = UDim2.new(1, -20, 0, 24),
		BackgroundColor3 = if known then rarityColor:Lerp(Ui.Colors.Ink, 0.18) else Ui.Colors.Grey,
		ZIndex = 2,
		Parent = card,
	}, { Ui.corner(12) })
	Ui.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -12, 0, 17),
		Text = if known then `{Format.cash(species.income)}/s` else Config.Zones[species.zone].name,
		Parent = pill,
	}, 1.5)
	return card
end

local function buildIndex()
	local window = Windows.create("Index", "DRAGON INDEX", "book", Ui.Colors.Blue)
	Rows.addList(window.body)
	local gridHeight = math.ceil(#Config.SpeciesList / INDEX_COLUMNS) * (INDEX_CARD.Y + INDEX_GAP)
	Windows.setContentHeight(window, PROGRESS_HEIGHT + Rows.Gap + gridHeight)
	local progress = Ui.frame({
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, PROGRESS_HEIGHT),
		BackgroundColor3 = Ui.Colors.CardShade,
		Parent = window.body,
	}, { Ui.corner(18) })
	local fill = Ui.frame({
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Ui.Colors.Blue,
		Parent = progress,
	}, { Ui.corner(18), Ui.shine() })
	local progressLabel = Ui.text({
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -24, 0, 22),
		ZIndex = 2,
		Parent = progress,
	})
	local grid = Ui.frame({
		Name = "Cards",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, gridHeight),
		BackgroundTransparency = 1,
		Parent = window.body,
	}, {
		Ui.make("UIGridLayout", {
			CellSize = UDim2.fromOffset(INDEX_CARD.X, INDEX_CARD.Y),
			CellPadding = UDim2.fromOffset(INDEX_GAP, INDEX_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local shown: { [string]: boolean } = {}
	local cards: { [string]: Frame } = {}
	window.update = function(state)
		local found = 0
		for order, species in Config.SpeciesList do
			local known = state.index[species.id] == true
			found += if known then 1 else 0
			if shown[species.id] == known then
				continue
			end
			if cards[species.id] then
				cards[species.id]:Destroy()
			end
			shown[species.id] = known
			cards[species.id] = createIndexCard(grid, order, species, known)
		end
		fill.Size = UDim2.fromScale(found / #Config.SpeciesList, 1)
		local bonus = math.floor(Profile.completeZones(state.index) * Config.IndexZoneBonus * 100 + 0.5)
		progressLabel.Text = `{found}/{#Config.SpeciesList} found   Full rows: +{bonus}% cash`
	end
end

-- Rebirth ----------------------------------------------------------------------------------

local function buildRebirth()
	local window = Windows.create("Rebirth", "REBIRTH", "flame", Ui.Colors.Pink)
	Rows.addList(window.body, REBIRTH_GAP)
	Windows.setContentHeight(window, 3 * (REBIRTH_LINE + REBIRTH_GAP) + REBIRTH_BUTTON)
	local function line(order: number, icon: string, color: Color3): TextLabel
		local card = Ui.frame({
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, REBIRTH_LINE),
			BackgroundColor3 = Ui.Colors.Card,
			Parent = window.body,
		}, { Ui.corner(22), Ui.edge(0.3) })
		local tile = Ui.frame({
			Position = UDim2.fromOffset(9, 8),
			Size = UDim2.fromOffset(50, 50),
			BackgroundColor3 = color:Lerp(Ui.Colors.White, 0.8),
			Parent = card,
		}, { Ui.corner(16) })
		Icons.add(icon, tile, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.74, 0.74),
			ZIndex = 2,
		})
		return Ui.text({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 74, 0.5, 0),
			Size = UDim2.new(1, -90, 0, 26),
			Parent = card,
		})
	end
	local bonusLine = line(1, "coin", Ui.Colors.Green)
	local slotLine = line(2, "flame", Ui.Colors.Orange)
	local keepLine = line(3, "book", Ui.Colors.Blue)
	local button = Ui.button({
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, REBIRTH_BUTTON),
		Parent = window.body,
	}, Ui.Colors.Pink, "", function()
		actionRemote:FireServer("rebirth")
	end)
	window.update = function(state: any)
		local bonus = Config.RebirthBonus * 100
		bonusLine.Text = `Cash forever: +{state.rebirths * bonus}% → +{(state.rebirths + 1) * bonus}%`
		slotLine.Text = if state.slots < Config.MaxSlots
			then `Dragon slots: {state.slots} → {state.slots + 1}`
			else "You have every dragon slot!"
		keepLine.Text = "Dragons stay. Cash and upgrades start over."
		Rows.setButton(
			button,
			`REBIRTH for {Format.cash(state.rebirthCost)}`,
			if state.cash >= state.rebirthCost then Ui.Colors.Pink else Ui.Colors.Grey
		)
	end
end

-- Settings ---------------------------------------------------------------------------------

local function buildCodeRow(body: Instance, order: number)
	local box: TextBox
	local row = Rows.create(body, order, "gift", Ui.Colors.CardShade, function()
		if box.Text ~= "" then
			actionRemote:FireServer("code", box.Text)
			box.Text = ""
		end
	end)
	row.card.Name = "Code"
	row.title.Text = "Got a code?"
	row.detail:Destroy()
	Rows.setButton(row.button, "REDEEM", Ui.Colors.Green)
	box = Ui.make("TextBox", {
		Position = UDim2.fromOffset(92, 42),
		Size = UDim2.new(1, -262, 0, 34),
		BackgroundColor3 = Ui.Colors.CardShade,
		BorderSizePixel = 0,
		Font = Ui.TextFont,
		TextSize = 20,
		TextColor3 = Ui.Colors.Text,
		PlaceholderText = "Type it here",
		PlaceholderColor3 = Ui.Colors.Muted,
		Text = "",
		ClearTextOnFocus = false,
		Parent = row.card,
	}, { Ui.corner(14) })
end

local function buildSettings()
	local window = Windows.create("Settings", "SETTINGS", "gear", Ui.Colors.Orange)
	Rows.addList(window.body)
	Rows.fit(window, 3)
	local enabled: { [string]: boolean } = {}
	local rows: { [string]: Rows.Row } = {}
	local function show(key: string)
		Rows.setButton(
			rows[key].button,
			if enabled[key] then "ON" else "OFF",
			if enabled[key] then Ui.Colors.Green else Ui.Colors.Red
		)
	end
	for order, entry in {
		{ key = "music", icon = "note", title = "Music", detail = "Relaxing background tune" },
		{ key = "effects", icon = "speaker", title = "Sounds", detail = "Crunches, pops and snoring" },
	} do
		local key = entry.key
		rows[key] = Rows.create(window.body, order, entry.icon, Ui.Colors.CardShade, function()
			enabled[key] = not enabled[key]
			show(key)
			Sounds.setEnabled(key, enabled[key])
			actionRemote:FireServer("setting", { key = key, enabled = enabled[key] })
		end)
		rows[key].title.Text = entry.title
		rows[key].detail.Text = entry.detail
	end
	buildCodeRow(window.body, 3)
	window.update = function(state)
		for key in rows do
			enabled[key] = state.settings[key]
			show(key)
		end
	end
end

function Panels.start()
	buildUpgrades()
	buildIndex()
	buildRebirth()
	buildSettings()
	DailyPanel.build()
	FusionPanel.build()
	ShopPanel.build()
	TitlePanel.build()
	DonatePanel.build()
	local function opener(name: string): () -> ()
		return function()
			Windows.toggle(name)
		end
	end
	Hud.addButton("Upgrades", "arrow", Ui.Colors.Green, opener("Upgrades"))
	Hud.addButton("Index", "book", Ui.Colors.Blue, opener("Index"))
	Hud.addButton("Rebirth", "flame", Ui.Colors.Pink, opener("Rebirth"))
	Hud.addButton("Shop", "gem", Ui.Colors.Purple, opener("Shop"))
	Hud.addButton("Daily", "gift", Ui.Colors.Gold, opener("Daily"))
	Hud.addButton("Fusion", "star", Ui.Colors.Orange, opener("Fusion"))
	Hud.addButton("Titles", "title", Ui.Colors.Pink, opener("Titles"))
	Hud.addButton("Donate", "donate", Ui.Colors.Red, opener("Donate"))
	Hud.addSmallButton("Settings", "gear", Ui.Colors.Card, opener("Settings"))
end

return Panels
