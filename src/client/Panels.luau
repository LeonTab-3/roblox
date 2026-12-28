--!strict
-- Pop-up windows: upgrades, dragon index, rebirth and the Robux shop.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Models = require(ReplicatedStorage.Shared.Models)
local Monetization = require(ReplicatedStorage.Shared.Monetization)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Hud = require(script.Parent.Hud)
local Ui = require(script.Parent.Ui)

local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent
local player = Players.LocalPlayer

type Panel = { frame: Frame, scale: UIScale, body: ScrollingFrame, update: ((any) -> ())? }

local Panels = {}

local panels: { [string]: Panel } = {}
local latest: any = nil

local function setOpen(name: string?)
	for key, panel in panels do
		local open = key == name and not panel.frame.Visible
		panel.frame.Visible = open
		if open then
			if panel.update and latest then
				panel.update(latest)
			end
			panel.scale.Scale = Hud.viewportScale() * 0.9
			Ui.tween(panel.scale, 0.2, { Scale = Hud.viewportScale() }, Enum.EasingStyle.Back)
		end
	end
end

local function createPanel(name: string, title: string): Panel
	local scale = Ui.make("UIScale", {})
	local frame: Frame = Ui.make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(520, 420),
		BackgroundColor3 = Ui.Colors.Panel,
		Visible = false,
		ZIndex = 5,
		Active = true,
		Parent = Hud.gui,
	}, { Ui.corner(18), Ui.outline(4), scale })
	Ui.label({
		Position = UDim2.fromOffset(20, 12),
		Size = UDim2.new(1, -90, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
		Parent = frame,
	})
	Ui.button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = Ui.Colors.Red,
		Text = "X",
		Parent = frame,
	}, function()
		setOpen(nil)
	end)
	local body: ScrollingFrame = Ui.make("ScrollingFrame", {
		Position = UDim2.fromOffset(16, 64),
		Size = UDim2.new(1, -32, 1, -80),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = frame,
	})
	Ui.make("UIPadding", {
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 14),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
		Parent = body,
	})
	local panel: Panel = { frame = frame, scale = scale, body = body, update = nil }
	panels[name] = panel
	return panel
end

type Row = { title: TextLabel, detail: TextLabel, button: TextButton }

local function createRow(parent: Instance, order: number, buttonColor: Color3, onClick: () -> ()): Row
	local card: Frame = Ui.make("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 76),
		BackgroundColor3 = Ui.Colors.Card,
		Parent = parent,
	}, { Ui.corner(14), Ui.outline(3) })
	local title = Ui.label({
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -180, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local detail = Ui.label({
		Position = UDim2.fromOffset(14, 40),
		Size = UDim2.new(1, -180, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Ui.Colors.Gold,
		Parent = card,
	})
	local button = Ui.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(142, 50),
		BackgroundColor3 = buttonColor,
		Parent = card,
	}, onClick)
	return { title = title, detail = detail, button = button }
end

local function addList(body: Instance)
	Ui.make("UIListLayout", {
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = body,
	})
end

-- Upgrades ---------------------------------------------------------------------------------

local function describeUpgrade(kind: string, level: number): string
	if kind == "suit" then
		local zone = Config.Zones[level + 2]
		return if zone then `Unlocks {zone.name}` else "Every zone is safe"
	elseif kind == "speed" then
		return `Speed {Config.BaseWalkSpeed + level * Config.SpeedPerLevel}`
	elseif kind == "carry" then
		return `Carry {Config.BaseCarry + level} eggs`
	end
	return string.format("Mutation luck x%.2f", 1 + level * Config.LuckPerLevel)
end

local function buildUpgrades()
	local panel = createPanel("Upgrades", "⬆️ Upgrades")
	addList(panel.body)
	local rows: { [string]: Row } = {}
	for order, kind in Config.UpgradeOrder do
		rows[kind] = createRow(panel.body, order, Ui.Colors.Green, function()
			actionRemote:FireServer("upgrade", kind)
		end)
	end
	panel.update = function(state)
		for kind, row in rows do
			local definition = (Config.Upgrades :: any)[kind]
			local level = state.upgrades[kind]
			local cost = Profile.upgradeCost(kind, level)
			row.title.Text = `{definition.icon} {definition.name} Lv {level}`
			row.detail.Text = describeUpgrade(kind, level)
			row.button.Text = if cost then Format.cash(cost) else "MAX"
			row.button.Active = cost ~= nil
			row.button.BackgroundColor3 = if cost and state.cash >= cost then Ui.Colors.Green else Ui.Colors.Grey
		end
	end
end

-- Index ------------------------------------------------------------------------------------

local function addPortrait(parent: Instance, species: Config.Species, known: boolean)
	local viewport: ViewportFrame = Ui.make("ViewportFrame", {
		Size = UDim2.new(1, 0, 0, 92),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(190, 190, 200),
		LightColor = Ui.Colors.White,
		ImageColor3 = if known then Ui.Colors.White else Color3.new(0, 0, 0),
		Parent = parent,
	})
	Models.dragonling(species, nil).Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(Vector3.new(3.4, 3.4, -7.4), Vector3.new(0, 1.9, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

local function buildIndex()
	local panel = createPanel("Index", "📖 Dragon Index")
	Ui.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(148, 146),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = panel.body,
	})
	local shown: { [string]: boolean } = {}
	local cards: { [string]: Frame } = {}
	panel.update = function(state)
		for order, species in Config.SpeciesList do
			local known = state.index[species.id] == true
			if shown[species.id] == known then
				continue
			end
			if cards[species.id] then
				cards[species.id]:Destroy()
			end
			local rarityColor = Config.RarityColors[species.rarity]
			local card: Frame = Ui.make("Frame", {
				LayoutOrder = order,
				BackgroundColor3 = Ui.Colors.Card,
				Parent = panel.body,
			}, { Ui.corner(12), Ui.outline(3, rarityColor) })
			addPortrait(card, species, known)
			Ui.label({
				Position = UDim2.new(0, 6, 0, 94),
				Size = UDim2.new(1, -12, 0, 22),
				Text = if known then species.name else "???",
				Parent = card,
			})
			Ui.label({
				Position = UDim2.new(0, 6, 0, 118),
				Size = UDim2.new(1, -12, 0, 18),
				TextColor3 = rarityColor,
				Text = if known then `{Format.cash(species.income)}/s` else Config.Zones[species.zone].name,
				Parent = card,
			})
			shown[species.id] = known
			cards[species.id] = card
		end
	end
end

-- Rebirth ----------------------------------------------------------------------------------

local function buildRebirth()
	local panel = createPanel("Rebirth", "🔥 Rebirth")
	addList(panel.body)
	local info = Ui.label({
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 190),
		TextScaled = false,
		TextSize = 22,
		TextWrapped = true,
		Parent = panel.body,
	})
	local button = Ui.button({
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 64),
		BackgroundColor3 = Ui.Colors.Pink,
		Parent = panel.body,
	}, function()
		actionRemote:FireServer("rebirth")
	end)
	panel.update = function(state)
		local bonus = Config.RebirthBonus * 100
		local newSlot = if state.slots < Config.MaxSlots then "\n+1 dragon slot" else ""
		info.Text = `You have {state.rebirths} rebirths (+{state.rebirths * bonus}% cash)\n\n`
			.. `Next one: +{bonus}% cash forever{newSlot}\n\n`
			.. "You keep ALL dragons.\nCash and upgrades start over."
		button.Text = `Rebirth for {Format.cash(state.rebirthCost)}`
		button.BackgroundColor3 = if state.cash >= state.rebirthCost then Ui.Colors.Pink else Ui.Colors.Grey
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
	local panel = createPanel("Shop", "💎 Shop")
	addList(panel.body)
	local passRows: { [string]: Row } = {}
	for order, entry in passes do
		local row = createRow(panel.body, order, Ui.Colors.Blue, function()
			MarketplaceService:PromptGamePassPurchase(player, entry.offer.id)
		end)
		row.title.Text = entry.offer.name
		row.detail.Text = entry.offer.description
		passRows[entry.key] = row
	end
	local productRows = {}
	for order, entry in products do
		local row = createRow(panel.body, 100 + order, Ui.Colors.Blue, function()
			MarketplaceService:PromptProductPurchase(player, entry.offer.id)
		end)
		row.title.Text = entry.offer.name
		row.button.Text = "Buy"
		table.insert(productRows, { row = row, offer = entry.offer })
	end
	panel.update = function(state)
		for key, row in passRows do
			row.button.Text = if state.passes[key] then "Owned" else "Buy"
		end
		for _, entry in productRows do
			local amount = math.max(entry.offer.minimum, math.floor(state.income * entry.offer.incomeSeconds))
			entry.row.detail.Text = "+" .. Format.cash(amount)
		end
	end
	return true
end

function Panels.update(state: any)
	latest = state
	for _, panel in panels do
		if panel.frame.Visible and panel.update then
			panel.update(state)
		end
	end
end

function Panels.start()
	buildUpgrades()
	buildIndex()
	buildRebirth()
	local function opener(name: string): () -> ()
		return function()
			setOpen(name)
		end
	end
	Hud.addButton("⬆️ Upgrades", Ui.Colors.Green, opener("Upgrades"))
	Hud.addButton("📖 Index", Ui.Colors.Blue, opener("Index"))
	Hud.addButton("🔥 Rebirth", Ui.Colors.Pink, opener("Rebirth"))
	if buildShop() then
		Hud.addButton("💎 Shop", Ui.Colors.Gold, opener("Shop"))
	end
end

return Panels
