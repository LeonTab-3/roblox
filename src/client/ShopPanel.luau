--!strict
-- The shop window: helpers and trails for in-game cash, passes and packs for Robux.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Items = require(ReplicatedStorage.Shared.Items)
local Monetization = require(ReplicatedStorage.Shared.Monetization)

local Icons = require(script.Parent.Icons)
local Rows = require(script.Parent.Rows)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent
local player = Players.LocalPlayer

local COLUMNS, CARD, GAP = 3, Vector2.new(186, 214), 14
local TAB_HEIGHT, TAB_GAP = 46, 10
local PICTURE_HEIGHT = 78
local ROBUX = utf8.char(0xE002)

type Card = { root: Frame, picture: Frame, title: TextLabel, detail: TextLabel, button: Ui.Button, tag: TextLabel }
type Offer = { key: string, offer: any }
type Tab = { button: Ui.Button, page: Frame, count: number, color: Color3 }

local ShopPanel = {}

local tabs: { Tab } = {}
local updaters: { (any) -> () } = {}
local window: Windows.Window

-- Cards ------------------------------------------------------------------------------------

local function createTag(root: Frame): TextLabel
	local ribbon = Ui.frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(84, 22),
		BackgroundColor3 = Ui.Colors.Ink,
		BackgroundTransparency = 0.1,
		Visible = false,
		ZIndex = 4,
		Parent = root,
	}, { Ui.corner(11) })
	return Ui.text({
		TextColor3 = Ui.Colors.White,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -12, 0, 14),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
		Parent = ribbon,
	})
end

local function setTag(card: Card, text: string?)
	(card.tag.Parent :: Frame).Visible = text ~= nil
	card.tag.Text = text or ""
end

local function createCard(page: Frame, order: number, color: Color3, onClick: () -> ()): Card
	local root = Ui.frame({
		LayoutOrder = order,
		BackgroundColor3 = Ui.Colors.Card,
		Parent = page,
	}, { Ui.corner(26), Ui.edge(0.35) })
	Ui.shadow(root, 9, 0.82)
	local picture = Ui.frame({
		Position = UDim2.fromOffset(7, 7),
		Size = UDim2.new(1, -14, 0, PICTURE_HEIGHT),
		BackgroundColor3 = color:Lerp(Ui.Colors.White, 0.74),
		Parent = root,
	}, { Ui.corner(20) })
	local title = Ui.text({
		Position = UDim2.fromOffset(10, PICTURE_HEIGHT + 12),
		Size = UDim2.new(1, -20, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = root,
	})
	local detail = Ui.text({
		Position = UDim2.fromOffset(10, PICTURE_HEIGHT + 36),
		Size = UDim2.new(1, -20, 0, 40),
		TextColor3 = Ui.Colors.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextScaled = false,
		TextSize = 15,
		TextWrapped = true,
		Parent = root,
	})
	local button = Ui.button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(1, -20, 0, 44),
		Parent = root,
	}, Ui.Colors.Green, "", onClick)
	return { root = root, picture = picture, title = title, detail = detail, button = button, tag = createTag(root) }
end

local function addIcon(card: Card, icon: string)
	Icons.add(icon, card.picture, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(58, 58),
		ZIndex = 2,
	})
end

local function setPrice(card: Card, price: number, cash: number)
	Rows.setButton(card.button, Format.cash(price), if cash >= price then Ui.Colors.Green else Ui.Colors.Grey)
end

-- Tabs -------------------------------------------------------------------------------------

local function selectTab(index: number)
	for position, tab in tabs do
		tab.page.Visible = position == index
		Ui.paint(tab.button, if position == index then tab.color else Ui.Colors.Card)
	end
	local rows = math.ceil(tabs[index].count / COLUMNS)
	Windows.setContentHeight(window, TAB_HEIGHT + TAB_GAP + rows * (CARD.Y + GAP) - GAP)
	window.body.CanvasPosition = Vector2.zero
end

local function addTab(title: string, color: Color3, count: number): Frame
	local index = #tabs + 1
	local button = Ui.button({
		Name = "Tab" .. title,
		LayoutOrder = index,
		Size = UDim2.new(0.25, -8, 1, 0),
		Parent = window.body:FindFirstChild("Tabs"),
	}, color, title, function()
		selectTab(index)
	end)
	local page = Ui.frame({
		Name = "Page" .. title,
		Position = UDim2.fromOffset(0, TAB_HEIGHT + TAB_GAP),
		Size = UDim2.new(1, 0, 0, math.ceil(count / COLUMNS) * (CARD.Y + GAP)),
		BackgroundTransparency = 1,
		Parent = window.body,
	}, {
		Ui.make("UIGridLayout", {
			CellSize = UDim2.fromOffset(CARD.X, CARD.Y),
			CellPadding = UDim2.fromOffset(GAP, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	tabs[index] = { button = button, page = page, count = count, color = color }
	return page
end

-- For in-game cash -------------------------------------------------------------------------

local function buildItems()
	local page = addTab("ITEMS", Ui.Colors.Blue, #Items.List)
	for order, item in Items.List do
		local card = createCard(page, order, item.color, function()
			actionRemote:FireServer("buyItem", item.id)
		end)
		card.root.Name = "Item_" .. item.id
		addIcon(card, item.icon)
		card.title.Text, card.detail.Text = item.name, item.detail
		table.insert(updaters, function(state)
			local count = state.items[item.id] or 0
			setTag(card, if count > 0 then `x{count} owned` else nil)
			if count >= Items.MaxStack then
				Rows.setButton(card.button, "FULL", Ui.Colors.Gold)
			else
				setPrice(card, Items.price(item, state.income), state.cash)
			end
		end)
	end
end

local function swatch(colors: { Color3 }): UIGradient
	local points = {}
	for index, color in colors do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#colors - 1), color))
	end
	return Ui.make("UIGradient", { Rotation = 12, Color = ColorSequence.new(points) })
end

local function updateTrail(card: Card, trail: Items.Trail, state: any)
	local isOwned = if trail.pass then state.passes[trail.pass] == true else state.trails[trail.id] == true
	if isOwned then
		local isWorn = state.trail == trail.id
		Rows.setButton(card.button, if isWorn then "TAKE OFF" else "WEAR", if isWorn then Ui.Colors.Gold else Ui.Colors.Blue)
	elseif trail.cost then
		setPrice(card, trail.cost, state.cash)
	else
		Rows.setButton(card.button, "VIP ONLY", Ui.Colors.Grey)
	end
end

local function buildTrails()
	local page = addTab("TRAILS", Ui.Colors.Pink, #Items.Trails)
	for order, trail in Items.Trails do
		local card = createCard(page, order, Ui.Colors.Grey, function()
			actionRemote:FireServer("trail", trail.id)
		end)
		card.root.Name = "Trail_" .. trail.id
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -28, 0, 26),
			Rotation = -8,
			ZIndex = 2,
			BackgroundColor3 = Color3.new(1, 1, 1),
			Parent = card.picture,
		}, { Ui.corner(13), swatch(trail.colors) })
		card.title.Text = trail.name
		card.detail.Text = if trail.pass then "Comes with the VIP pass" else "Yours forever, even after a rebirth"
		table.insert(updaters, function(state)
			updateTrail(card, trail, state)
		end)
	end
end

-- For Robux --------------------------------------------------------------------------------

local function sortedOffers(offers: any): { Offer }
	local result: { Offer } = {}
	for key, offer in offers do
		if offer.id ~= 0 then
			table.insert(result, { key = key, offer = offer })
		end
	end
	table.sort(result, function(a: Offer, b: Offer)
		return a.offer.order < b.offer.order
	end)
	return result
end

-- Asks Roblox for the real price; until it answers the note from Monetization.luau is shown.
local function watchPrice(offer: any, infoType: Enum.InfoType): () -> string
	local price = offer.price
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(offer.id, infoType)
		end)
		if ok and type(info) == "table" and info.PriceInRobux then
			price = info.PriceInRobux
		elseif not ok then
			warn(`[Shop] No price for {offer.name}: {info}`)
		end
	end)
	return function()
		return `{ROBUX} {price}`
	end
end

local function buildPasses(passes: { Offer })
	if #passes == 0 then
		return
	end
	local page = addTab("PASSES", Ui.Colors.Purple, #passes)
	for order, entry in passes do
		local offer = entry.offer
		local card = createCard(page, order, if entry.key == "vip" then Ui.Colors.Gold else Ui.Colors.Purple, function()
			MarketplaceService:PromptGamePassPurchase(player, offer.id)
		end)
		card.root.Name = "Pass_" .. entry.key
		addIcon(card, offer.icon)
		card.title.Text, card.detail.Text = offer.name, offer.description
		local price = watchPrice(offer, Enum.InfoType.GamePass)
		table.insert(updaters, function(state)
			local isOwned = state.passes[entry.key] == true
			Rows.setButton(card.button, if isOwned then "OWNED" else price(), if isOwned then Ui.Colors.Gold else Ui.Colors.Green)
		end)
	end
end

local function describePack(offer: any, income: number): string
	if not offer.items then
		return "+" .. Format.cash(math.max(offer.minimum, math.floor(income * offer.incomeSeconds)))
	end
	return offer.description
end

local function buildPacks(products: { Offer })
	if #products == 0 then
		return
	end
	local page = addTab("PACKS", Ui.Colors.Orange, #products)
	for order, entry in products do
		local offer = entry.offer
		local card = createCard(page, order, if offer.items then Ui.Colors.Orange else Ui.Colors.Green, function()
			MarketplaceService:PromptProductPurchase(player, offer.id)
		end)
		card.root.Name = "Pack_" .. entry.key
		addIcon(card, offer.icon)
		card.title.Text = offer.name
		setTag(card, offer.tag)
		local price = watchPrice(offer, Enum.InfoType.Product)
		table.insert(updaters, function(state)
			card.detail.Text = describePack(offer, state.income)
			Rows.setButton(card.button, price(), Ui.Colors.Green)
		end)
	end
end

function ShopPanel.build()
	window = Windows.create("Shop", "SHOP", "gem", Ui.Colors.Purple)
	Ui.frame({
		Name = "Tabs",
		Size = UDim2.new(1, 0, 0, TAB_HEIGHT),
		BackgroundTransparency = 1,
		Parent = window.body,
	}, {
		Ui.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	buildItems()
	buildTrails()
	buildPasses(sortedOffers(Monetization.Passes))
	buildPacks(sortedOffers(Monetization.Products))
	selectTab(1)
	window.update = function(state)
		for _, update in updaters do
			update(state)
		end
	end
end

return ShopPanel
