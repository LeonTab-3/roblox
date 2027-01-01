--!strict
-- Battle pass, permanent shop and the squad panel of the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Meta = require(ReplicatedStorage.Shared.Meta)
local Ui = require(script.Parent.Ui)

local Menus = {}

local action: RemoteEvent
local record: any = Meta.fresh()
local passWindow: Frame, passBody: ScrollingFrame
local shopWindow: Frame, shopBody: ScrollingFrame
local tagsLabel: TextLabel
local squadPanel: Frame
local squadText: TextLabel
local squadTitle: TextLabel, squadClock: TextLabel
local hostRow: Frame
local lobbyOnly: { GuiObject } = {}
local dailyWindow: Frame, dailyBody: ScrollingFrame
local dailyDot: Frame
local offered = false

local function rewardText(reward: Meta.Reward): string
	if reward.kind == "skin" then
		for _, skin in Meta.Skins do
			if skin.id == reward.skin then
				return "Skin " .. skin.name
			end
		end
	end
	return tostring(reward.amount) .. " Marken"
end

local function card(parent: Instance, size: UDim2, position: UDim2, accent: Color3): Frame
	local frame = Ui.frame(parent, size, position, accent:Lerp(Ui.Dark, 0.42), 0)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(130, 130, 150))
	shade.Parent = frame
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness, rim.Transparency = Ui.Ink, 3, 0
	rim.Parent = frame
	return frame
end

local function skinColor(id: string): Color3
	for _, skin in Meta.Skins do
		if skin.id == id then
			return skin.color
		end
	end
	return Ui.Gold
end

-- The battle pass is a track you swipe along: free on top, premium below.
local function drawPass()
	Ui.clear(passBody)
	local tier = Meta.tier(record.xp)
	local head = card(passBody, UDim2.fromOffset(170, 330), UDim2.fromOffset(2, 4), Ui.Gold)
	Ui.label(head, "STUFE", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 30), 18, Ui.Muted)
	Ui.label(head, tier .. "/" .. Meta.Tiers, UDim2.new(1, 0, 0, 60), UDim2.fromOffset(0, 58), 44, Ui.Gold)
	local bar = Ui.bar(head, UDim2.new(1, -28, 0, 12), UDim2.fromOffset(14, 140), Ui.Gold)
	bar.Size = UDim2.fromScale((record.xp % Meta.XpPerTier) / Meta.XpPerTier, 1)
	Ui.label(head, record.xp % Meta.XpPerTier .. " / " .. Meta.XpPerTier .. " XP", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 158), 14)
	Ui.button(head, if record.premium then "PREMIUM AKTIV" else "PREMIUM\nHOLEN", UDim2.new(1, -28, 0, 60), UDim2.new(0, 14, 1, -74), Color3.fromRGB(214, 140, 30), function()
		if not record.premium then
			action:FireServer("robux", "premium")
		end
	end)
	for i = 1, Meta.Tiers do
		local x = 180 + (i - 1) * 106
		Ui.label(passBody, tostring(i), UDim2.fromOffset(100, 24), UDim2.fromOffset(x, 4), 18, if tier >= i then Ui.Gold else Ui.Muted)
		for row, premium in { false, true } do
			local reward = Meta.reward(i, premium)
			local claimed = (if premium then record.paid else record.free)["t" .. i]
			local open = tier >= i and (not premium or record.premium) and not claimed
			local accent = if open then Ui.Green elseif premium then Ui.Gold else Ui.Blue
			local box = card(passBody, UDim2.fromOffset(100, 146), UDim2.fromOffset(x, 32 + (row - 1) * 154), accent)
			if reward.kind == "skin" then
				local swatch = Ui.icon(box, "spray", UDim2.fromOffset(62, 62), UDim2.new(0.5, 0, 0, 42))
				swatch.ImageColor3 = skinColor(reward.skin or "")
			else
				Ui.icon(box, if ((reward :: any).amount or 0) >= 150 then "chest" elseif ((reward :: any).amount or 0) >= 90 then "tags" else "tag", UDim2.fromOffset(62, 62), UDim2.new(0.5, 0, 0, 42))
			end
			local name = Ui.label(box, rewardText(reward), UDim2.new(1, -8, 0, 34), UDim2.fromOffset(4, 72), 13)
			name.TextWrapped = true
			local claim = Ui.button(box, if claimed then "" elseif open then "ABHOLEN" elseif premium and not record.premium then "PREMIUM" else "STUFE " .. i, UDim2.new(1, -12, 0, 30), UDim2.new(0, 6, 1, -36), if open then Ui.Green else Ui.Card, function()
				if open then
					action:FireServer("claim", { tier = i, premium = premium })
				end
			end)
			if claimed then
				Ui.icon(claim, "check", UDim2.fromOffset(26, 26), UDim2.fromScale(0.5, 0.45))
			end
		end
	end
end

-- The shop is a wall of cards: a picture, a name and the price.
local function drawShop()
	Ui.clear(shopBody)
	local n = 0
	local function item(icon: string, tint: Color3, title: string, level: string?, price: number | string, color: Color3, run: () -> ())
		local column, row = n % 3, n // 3
		n += 1
		local box = card(shopBody, UDim2.new(0.333, -10, 0, 178), UDim2.new(column * 0.333, 5, 0, row * 186 + 4), tint)
		local picture = Ui.icon(box, icon, UDim2.fromOffset(88, 88), UDim2.new(0.5, 0, 0, 52))
		if icon == "spray" then
			picture.ImageColor3 = tint
		end
		if level then
			local badge = Ui.label(box, level, UDim2.fromOffset(40, 22), UDim2.new(1, -44, 0, 4), 15, Ui.Gold)
			badge.ZIndex = 3
		end
		Ui.label(box, title, UDim2.new(1, -8, 0, 40), UDim2.fromOffset(4, 98), 16)
		local buy = Ui.button(box, if type(price) == "number" then "   " .. price else price, UDim2.new(1, -16, 0, 34), UDim2.new(0, 8, 1, -40), color, run)
		if type(price) == "number" then
			Ui.price(buy, "tag")
		end
	end
	local icons: { [string]: string } = { cash = "wallet", health = "fit", damage = "damage", revive = "heart", smg = "gun" }
	local short: { [string]: string } = { cash = "+150 $ Startgeld", health = "+10 Leben", damage = "+4% Schaden", revive = "Schneller helfen", smg = "Start mit MP" }
	local bags: { [string]: string } = { tags500 = "tag", tags1500 = "tags", tags5000 = "chest" }
	for _, product in Meta.Products do
		if product.tags > 0 then
			item(bags[product.key] or "tag", Ui.Gold, product.name, nil, product.price .. " R$", Color3.fromRGB(46, 160, 90), function()
				action:FireServer("robux", product.key)
			end)
		end
	end
	for _, upgrade in Meta.Upgrades do
		local level = record.upgrades[upgrade.id] or 0
		local price = Meta.upgradePrice(record, upgrade.id)
		item(icons[upgrade.id] or "crown", Color3.fromRGB(110, 170, 255), short[upgrade.id] or upgrade.name, level .. "/" .. upgrade.max, price or "MAX", if price and record.tags >= price then Ui.Green else Ui.Card, function()
			if price then
				action:FireServer("metabuy", upgrade.id)
			end
		end)
	end
	for _, skin in Meta.Skins do
		local owned = record.skins[skin.id]
		if owned or skin.price >= 0 then
			local button: number | string = if record.skin == skin.id then "AKTIV" elseif owned then "ANLEGEN" else skin.price
			item("spray", skin.color, skin.name, nil, button, if owned then Color3.fromRGB(70, 110, 180) else Ui.Green, function()
				action:FireServer("metabuy", skin.id)
			end)
		end
	end
end

local function drawDaily()
	Ui.clear(dailyBody)
	local day = os.time() // 86400
	local open = Meta.dailyDay(record, day)
	dailyDot.Visible = open ~= nil
	local at = open or record.streak
	for i, amount in Meta.Daily do
		local done = i < at or (not open and i == at)
		local color = if i == open then Ui.Green elseif done then Color3.fromRGB(70, 78, 96) else Color3.fromRGB(196, 62, 66)
		local column, row = (i - 1) % 4, (i - 1) // 4
		local day_card = Ui.button(dailyBody, "", UDim2.new(if i == 7 then 0.5 else 0.25, -8, 0, 92), UDim2.new(column * 0.25, 4, 0, row * 100), color, function()
			if i == open then
				action:FireServer("daily")
			end
		end)
		Ui.label(day_card, "TAG " .. i, UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 3), 14)
		Ui.icon(day_card, if done then "check" elseif i == 7 then "chest" elseif i >= 4 then "tags" else "tag", UDim2.fromOffset(46, 46), UDim2.new(0.5, 0, 0, 45))
		Ui.label(day_card, if i == open then "ABHOLEN " .. amount else tostring(amount), UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, -24), 15, Ui.Gold)
		if i == open then
			Ui.pulse(day_card)
		end
	end
end

function Menus.update(new: any)
	record = new
	tagsLabel.Text = string.format("%d Hundemarken · Rekord: Welle %d", record.tags, record.best)
	drawPass()
	drawShop()
	drawDaily()
	-- the present shows itself once when there is one to take
	if not offered and dailyDot.Visible and lobbyOnly[1].Visible then
		offered = true
		dailyWindow.Visible = true
	end
end

local difficultyButtons: { TextButton } = {}
local sizeButtons: { [number]: TextButton } = {}

local function mark(button: TextButton, chosen: boolean)
	button.BackgroundTransparency = if chosen then 0 else 0.6
	local rim = button:FindFirstChildOfClass("UIStroke")
	if rim then
		rim.Color, rim.Thickness = if chosen then Ui.White else Ui.Ink, if chosen then 3.5 else 2
	end
end

function Menus.squad(data: any)
	squadPanel.Visible = data ~= nil
	if not data then
		return
	end
	local difficulty = Config.Difficulties[data.difficulty]
	squadTitle.Text = string.format("SQUAD %d   %d/%d", data.pad, #data.names, data.size)
	squadText.Text = table.concat(data.names, "  ·  ")
	squadClock.Text = if data.leaving then "Server wird erstellt …" else difficulty.name .. "  ·  Start in " .. data.clock .. "s"
	hostRow.Visible = data.host and not data.leaving
	for i, button in difficultyButtons do
		mark(button, i == data.difficulty)
	end
	for size, button in sizeButtons do
		mark(button, size == data.size)
	end
end

function Menus.setLobby(on: boolean)
	for _, object in lobbyOnly do
		object.Visible = on
	end
	if not on then
		squadPanel.Visible, passWindow.Visible, shopWindow.Visible = false, false, false
		dailyWindow.Visible = false
	end
end

function Menus.start(gui: ScreenGui, remote: RemoteEvent)
	action = remote
	passWindow, passBody = Ui.window(gui, Meta.SeasonName, 680, 400)
	passBody.ScrollingDirection, passBody.AutomaticCanvasSize = Enum.ScrollingDirection.X, Enum.AutomaticSize.X
	shopWindow, shopBody = Ui.window(gui, "SHOP", 560, 440)
	dailyWindow, dailyBody = Ui.window(gui, "TÄGLICHE BELOHNUNG", 460, 270)
	local function open(window: Frame)
		local show = not window.Visible
		passWindow.Visible, shopWindow.Visible, dailyWindow.Visible = false, false, false
		window.Visible = show
	end
	-- big round buttons on the left, two by two
	local function round(column: number, row: number, icon: string, caption: string, color: Color3, run: () -> ()): TextButton
		local b = Ui.button(gui, "", UDim2.fromOffset(68, 68), UDim2.new(0, 12 + column * 78, 0.34, row * 78), color, run)
		Ui.icon(b, icon, UDim2.fromOffset(36, 36), UDim2.new(0.5, 0, 0.4, 0))
		local text = Ui.label(b, caption, UDim2.new(1, -4, 0, 14), UDim2.new(0, 2, 1, -18), 11)
		text.TextScaled = true
		table.insert(lobbyOnly, b)
		return b
	end
	round(0, 0, "shop", "SHOP", Color3.fromRGB(236, 92, 120), function()
		open(shopWindow)
	end)
	round(1, 0, "pass", "PASS", Color3.fromRGB(240, 164, 40), function()
		open(passWindow)
	end)
	local daily = round(0, 1, "gift", "TÄGLICH", Color3.fromRGB(70, 176, 100), function()
		open(dailyWindow)
	end)
	dailyDot = Ui.frame(daily, UDim2.fromOffset(16, 16), UDim2.new(1, -12, 0, -4), Ui.Red, 0)
	dailyDot.Visible = false
	round(1, 1, "friends", "EINLADEN", Color3.fromRGB(66, 134, 236), function()
		local ok = pcall(function()
			game:GetService("SocialService"):PromptGameInvite(Players.LocalPlayer)
		end)
		if not ok then
			warn("invite not possible here")
		end
	end)
	local chip = Ui.panel(gui, UDim2.fromOffset(360, 36), UDim2.new(0.5, -180, 0, 8))
	tagsLabel = Ui.label(chip, "", UDim2.fromScale(1, 1), UDim2.new(), 17, Ui.Gold)
	Ui.icon(chip, "tag", UDim2.fromOffset(28, 28), UDim2.new(0, 18, 0.5, 0))
	table.insert(lobbyOnly, chip)

	squadPanel = Ui.frame(gui, UDim2.fromOffset(380, 236), UDim2.new(0.5, -190, 1, -248), Ui.Dark, 0.08)
	squadPanel.Visible = false
	Ui.frame(squadPanel, UDim2.new(1, -32, 0, 2), UDim2.fromOffset(16, 40), Ui.Red, 0)
	squadTitle = Ui.label(squadPanel, "", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 8), 22, Ui.Gold)
	squadText = Ui.label(squadPanel, "", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 48), 15)
	squadText.TextTruncate = Enum.TextTruncate.AtEnd
	squadClock = Ui.label(squadPanel, "", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 70), 14, Ui.Muted)
	hostRow = Ui.frame(squadPanel, UDim2.new(1, -24, 0, 130), UDim2.fromOffset(12, 98), Ui.Dark, 1)
	for i, difficulty in Config.Difficulties do
		difficultyButtons[i] = Ui.button(hostRow, difficulty.name, UDim2.new(0.333, -6, 0, 36), UDim2.new((i - 1) * 0.333, 3, 0, 0), difficulty.color:Lerp(Color3.new(), 0.25), function()
			action:FireServer("difficulty", i)
		end)
	end
	for i, size in { 1, 2, 4, 6 } do
		sizeButtons[size] = Ui.button(hostRow, if size == 1 then "SOLO" else size .. "er", UDim2.new(0.25, -6, 0, 34), UDim2.new((i - 1) * 0.25, 3, 0, 42), Color3.fromRGB(66, 120, 200), function()
			action:FireServer("size", size)
		end)
	end
	local go = Ui.button(hostRow, "JETZT STARTEN", UDim2.new(1, -6, 0, 42), UDim2.fromOffset(3, 84), Ui.Green, function()
		action:FireServer("start")
	end)
	go.TextSize = 18
	Ui.pulse(go)
end

return Menus
