--!strict
-- What is inside the windows: upgrades, dragon index, rebirth, Robux shop and settings.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Monetization = require(ReplicatedStorage.Shared.Monetization)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent
local player = Players.LocalPlayer

local MAX_PIPS = 10
local ROW_HEIGHT, ROW_GAP = 88, 12
local INDEX_COLUMNS, INDEX_CARD, INDEX_GAP = 3, Vector2.new(166, 162), 13
local PROGRESS_HEIGHT = 36
local REBIRTH_LINE, REBIRTH_BUTTON, REBIRTH_GAP = 66, 78, 14
local UPGRADE_LOOKS: { [string]: { icon: string, color: Color3 } } = {
	suit = { icon = "suit", color = Ui.Colors.Orange },
	speed = { icon = "boot", color = Ui.Colors.Blue },
	carry = { icon = "backpack", color = Color3.fromRGB(240, 190, 130) },
	luck = { icon = "clover", color = Ui.Colors.Green },
}
local PASS_ICONS = { doubleCash = "coin", bigBackpack = "backpack" }

local Panels = {}

type Row = { card: Frame, title: TextLabel, detail: TextLabel, button: Ui.Button }

local function createRow(parent: Instance, order: number, icon: string, tileColor: Color3, onClick: () -> ()): Row
	local card = Ui.frame({
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		BackgroundColor3 = Ui.Colors.Card,
		Parent = parent,
	}, { Ui.corner(20), Ui.outline(3.5), Ui.shine(0.08) })
	local tile = Ui.frame({
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(68, 68),
		BackgroundColor3 = tileColor,
		Parent = card,
	}, { Ui.corner(16), Ui.outline(3), Ui.shine(0.2) })
	Icons.add(icon, tile, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local title = Ui.text({
		Position = UDim2.fromOffset(92, 10),
		Size = UDim2.new(1, -256, 0, 28),
		Parent = card,
	})
	local detail = Ui.text({
		Position = UDim2.fromOffset(92, 38),
		Size = UDim2.new(1, -256, 0, 20),
		TextColor3 = Color3.fromRGB(150, 104, 70),
		Parent = card,
	})
	local button = Ui.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(140, 60),
		Parent = card,
	}, Ui.Colors.Green, "", onClick)
	return { card = card, title = title, detail = detail, button = button }
end

local function setButton(button: Ui.Button, text: string, color: Color3)
	(button.label :: TextLabel).Text = text
	Ui.paint(button, color)
end

local function addList(body: Instance, padding: number?)
	Ui.make("UIListLayout", {
		Padding = UDim.new(0, padding or ROW_GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = body,
	})
end

local function fitRows(window: Windows.Window, count: number)
	Windows.setContentHeight(window, count * (ROW_HEIGHT + ROW_GAP) - ROW_GAP)
end

-- Upgrades ---------------------------------------------------------------------------------

local function describeUpgrade(kind: string, level: number): string
	if kind == "suit" then
		local zone = Config.Zones[level + 2]
		return if zone then `Unlocks {zone.name}` else "Every zone is safe"
	elseif kind == "speed" then
		return `Speed {Config.BaseWalkSpeed + level * Config.SpeedPerLevel}`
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
		}, { Ui.corner(6), Ui.outline(2) })
	end
	return pips
end

local function buildUpgrades()
	local window = Windows.create("Upgrades", "UPGRADES", "arrow", Ui.Colors.Green)
	addList(window.body)
	fitRows(window, #Config.UpgradeOrder)
	local rows: { [string]: { row: Row, pips: { Frame }, level: number? } } = {}
	for order, kind in Config.UpgradeOrder do
		local look = UPGRADE_LOOKS[kind]
		local row = createRow(window.body, order, look.icon, look.color, function()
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
			setButton(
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
		BackgroundColor3 = if known then rarityColor:Lerp(Ui.Colors.White, 0.55) else Ui.Colors.CardShade,
		Parent = parent,
	}, { Ui.corner(18), Ui.outline(3.5), Ui.shine(0.12) })
	Icons.dragon(species, nil, card, {
		Size = UDim2.new(1, 0, 0, 104),
		ImageColor3 = if known then Ui.Colors.White else Color3.fromRGB(96, 66, 50),
	})
	Ui.label({
		Position = UDim2.new(0, 6, 0, 100),
		Size = UDim2.new(1, -12, 0, 24),
		ZIndex = 2,
		Text = if known then species.name else "???",
		Parent = card,
	}, 2.5)
	local pill = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 128),
		Size = UDim2.new(1, -20, 0, 24),
		BackgroundColor3 = if known then rarityColor else Ui.Colors.Grey,
		ZIndex = 2,
		Parent = card,
	}, { Ui.corner(12), Ui.outline(2.5) })
	Ui.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -12, 0, 17),
		Text = if known then `{Format.cash(species.income)}/s` else Config.Zones[species.zone].name,
		Parent = pill,
	}, 2)
	return card
end

local function buildIndex()
	local window = Windows.create("Index", "DRAGON INDEX", "book", Ui.Colors.Blue)
	addList(window.body)
	local gridHeight = math.ceil(#Config.SpeciesList / INDEX_COLUMNS) * (INDEX_CARD.Y + INDEX_GAP)
	Windows.setContentHeight(window, PROGRESS_HEIGHT + ROW_GAP + gridHeight)
	local progress = Ui.frame({
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, PROGRESS_HEIGHT),
		BackgroundColor3 = Ui.Colors.CardShade,
		Parent = window.body,
	}, { Ui.corner(18), Ui.outline(3.5) })
	local fill = Ui.frame({
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Ui.Colors.Blue,
		Parent = progress,
	}, { Ui.corner(18), Ui.shine() })
	local progressLabel = Ui.label({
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
		progressLabel.Text = `{found} / {#Config.SpeciesList} dragons found`
	end
end

-- Rebirth ----------------------------------------------------------------------------------

local function buildRebirth()
	local window = Windows.create("Rebirth", "REBIRTH", "flame", Ui.Colors.Pink)
	addList(window.body, REBIRTH_GAP)
	Windows.setContentHeight(window, 3 * (REBIRTH_LINE + REBIRTH_GAP) + REBIRTH_BUTTON)
	local function line(order: number, icon: string, color: Color3): TextLabel
		local card = Ui.frame({
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, REBIRTH_LINE),
			BackgroundColor3 = Ui.Colors.Card,
			Parent = window.body,
		}, { Ui.corner(20), Ui.outline(3.5), Ui.shine(0.08) })
		local tile = Ui.frame({
			Position = UDim2.fromOffset(9, 8),
			Size = UDim2.fromOffset(50, 50),
			BackgroundColor3 = color,
			Parent = card,
		}, { Ui.corner(14), Ui.outline(3), Ui.shine(0.2) })
		Icons.add(icon, tile, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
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
	window.update = function(state)
		local bonus = Config.RebirthBonus * 100
		bonusLine.Text = `Cash forever: +{state.rebirths * bonus}% → +{(state.rebirths + 1) * bonus}%`
		slotLine.Text = if state.slots < Config.MaxSlots
			then `Dragon slots: {state.slots} → {state.slots + 1}`
			else "You have every dragon slot!"
		keepLine.Text = "Dragons stay. Cash and upgrades start over."
		setButton(
			button,
			`REBIRTH for {Format.cash(state.rebirthCost)}`,
			if state.cash >= state.rebirthCost then Ui.Colors.Pink else Ui.Colors.Grey
		)
	end
end

-- Robux shop -------------------------------------------------------------------------------

local function sortedOffers(offers: any): { any }
	local result = {}
	for key, offer in offers do
		if offer.id ~= 0 then
			table.insert(result, { key = key, offer = offer })
		end
	end
	table.sort(result, function(a, b)
		return a.key < b.key
	end)
	return result
end

-- Returns false when no offer has an id yet, so the button can stay hidden.
local function buildShop(): boolean
	local passes, products = sortedOffers(Monetization.Passes), sortedOffers(Monetization.Products)
	if #passes + #products == 0 then
		return false
	end
	local window = Windows.create("Shop", "SHOP", "gem", Ui.Colors.Purple)
	addList(window.body)
	fitRows(window, #passes + #products)
	local passRows: { [string]: Row } = {}
	for order, entry in passes do
		local icon = PASS_ICONS[entry.key] or "gem"
		local row = createRow(window.body, order, icon, Ui.Colors.Purple, function()
			MarketplaceService:PromptGamePassPurchase(player, entry.offer.id)
		end)
		row.title.Text = entry.offer.name
		row.detail.Text = entry.offer.description
		passRows[entry.key] = row
	end
	local productRows = {}
	for order, entry in products do
		local row = createRow(window.body, 100 + order, "coin", Ui.Colors.Green, function()
			MarketplaceService:PromptProductPurchase(player, entry.offer.id)
		end)
		row.title.Text = entry.offer.name
		setButton(row.button, "BUY", Ui.Colors.Green)
		table.insert(productRows, { row = row, offer = entry.offer })
	end
	window.update = function(state)
		for key, row in passRows do
			local owned = state.passes[key] == true
			setButton(row.button, if owned then "OWNED" else "BUY", if owned then Ui.Colors.Gold else Ui.Colors.Green)
		end
		for _, entry in productRows do
			local amount = math.max(entry.offer.minimum, math.floor(state.income * entry.offer.incomeSeconds))
			entry.row.detail.Text = "+" .. Format.cash(amount)
		end
	end
	return true
end

-- Settings ---------------------------------------------------------------------------------

local function buildSettings()
	local window = Windows.create("Settings", "SETTINGS", "gear", Ui.Colors.Orange)
	addList(window.body)
	fitRows(window, 2)
	local enabled: { [string]: boolean } = {}
	local rows: { [string]: Row } = {}
	local function show(key: string)
		setButton(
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
		rows[key] = createRow(window.body, order, entry.icon, Ui.Colors.CardShade, function()
			enabled[key] = not enabled[key]
			show(key)
			Sounds.setEnabled(key, enabled[key])
			actionRemote:FireServer("setting", { key = key, enabled = enabled[key] })
		end)
		rows[key].title.Text = entry.title
		rows[key].detail.Text = entry.detail
	end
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
	local function opener(name: string): () -> ()
		return function()
			Windows.toggle(name)
		end
	end
	Hud.addButton("Upgrades", "arrow", Ui.Colors.Green, opener("Upgrades"))
	Hud.addButton("Index", "book", Ui.Colors.Blue, opener("Index"))
	Hud.addButton("Rebirth", "flame", Ui.Colors.Pink, opener("Rebirth"))
	if buildShop() then
		Hud.addButton("Shop", "gem", Ui.Colors.Purple, opener("Shop"))
	end
	Hud.addButton("Settings", "gear", Ui.Colors.Orange, opener("Settings"))
end

return Panels
