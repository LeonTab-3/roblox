--!strict
-- Battle pass, permanent shop and the squad panel of the lobby.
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
local hostRow: Frame
local lobbyOnly: { GuiObject } = {}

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

local function drawPass()
	Ui.clear(passBody)
	local tier = Meta.tier(record.xp)
	Ui.row(passBody, 1, string.format("Stufe %d/%d", tier, Meta.Tiers), string.format("%d XP · %d pro Stufe", record.xp, Meta.XpPerTier), if record.premium then "PREMIUM ✓" else "PREMIUM KAUFEN", Ui.Gold, function()
		if not record.premium then
			action:FireServer("robux", "premium")
		end
	end)
	for i = 1, Meta.Tiers do
		local row = Ui.row(passBody, i + 1, "Stufe " .. i, "")
		for column, premium in { false, true } do
			local claimed = (if premium then record.paid else record.free)["t" .. i]
			local open = tier >= i and (not premium or record.premium) and not claimed
			local text = (if claimed then "✓ " elseif premium then "★ " else "") .. rewardText(Meta.reward(i, premium))
			local color = if open then Ui.Green elseif premium then Color3.fromRGB(104, 80, 30) else Color3.fromRGB(60, 66, 80)
			Ui.button(row, text, UDim2.new(0.36, 0, 0, 40), UDim2.new(0.24 + (column - 1) * 0.38, 0, 0, 7), color, function()
				if open then
					action:FireServer("claim", { tier = i, premium = premium })
				end
			end)
		end
	end
end

local function drawShop()
	Ui.clear(shopBody)
	local n = 0
	local function row(title: string, text: string, button: string, color: Color3, run: () -> ())
		n += 1
		Ui.row(shopBody, n, title, text, button, color, run)
	end
	for _, upgrade in Meta.Upgrades do
		local level = record.upgrades[upgrade.id] or 0
		local price = Meta.upgradePrice(record, upgrade.id)
		row(string.format("%s  %d/%d", upgrade.name, level, upgrade.max), upgrade.text, if price then price .. " Marken" else "MAX", if price and record.tags >= price then Ui.Green else Ui.Card, function()
			if price then
				action:FireServer("metabuy", upgrade.id)
			end
		end)
	end
	for _, skin in Meta.Skins do
		local owned = record.skins[skin.id]
		if owned or skin.price >= 0 then
			local button = if record.skin == skin.id then "AKTIV" elseif owned then "ANLEGEN" else skin.price .. " Marken"
			row("Waffen-Skin: " .. skin.name, if owned then "Gehört dir" else "Dauerhaft", button, if owned then Color3.fromRGB(70, 110, 180) else Ui.Green, function()
				action:FireServer("metabuy", skin.id)
			end)
		end
	end
	for _, product in Meta.Products do
		if product.tags > 0 then
			row(product.name, "Mit Robux", product.price .. " R$", Ui.Gold, function()
				action:FireServer("robux", product.key)
			end)
		end
	end
end

function Menus.update(new: any)
	record = new
	tagsLabel.Text = string.format("☠ %d Hundemarken · Rekord: Welle %d", record.tags, record.best)
	drawPass()
	drawShop()
end

function Menus.squad(data: any)
	squadPanel.Visible = data ~= nil
	if not data then
		return
	end
	local difficulty = Config.Difficulties[data.difficulty]
	squadText.Text = string.format("SQUAD %d  (%d/%d)\n%s\n%s · %s", data.pad, #data.names, data.size, table.concat(data.names, ", "), difficulty.name, if data.leaving then "Server wird erstellt..." else "Start in " .. data.clock .. "s")
	hostRow.Visible = data.host and not data.leaving
end

function Menus.setLobby(on: boolean)
	for _, object in lobbyOnly do
		object.Visible = on
	end
	if not on then
		squadPanel.Visible, passWindow.Visible, shopWindow.Visible = false, false, false
	end
end

function Menus.start(gui: ScreenGui, remote: RemoteEvent)
	action = remote
	passWindow, passBody = Ui.window(gui, Meta.SeasonName, 620, 430)
	shopWindow, shopBody = Ui.window(gui, "SHOP", 520, 430)
	local function open(window: Frame)
		local show = not window.Visible
		passWindow.Visible, shopWindow.Visible = false, false
		window.Visible = show
	end
	table.insert(lobbyOnly, Ui.button(gui, "BATTLE PASS", UDim2.fromOffset(140, 48), UDim2.new(0, 12, 0.4, 0), Color3.fromRGB(150, 100, 30), function()
		open(passWindow)
	end))
	table.insert(lobbyOnly, Ui.button(gui, "SHOP", UDim2.fromOffset(140, 48), UDim2.new(0, 12, 0.4, 56), Color3.fromRGB(46, 110, 70), function()
		open(shopWindow)
	end))
	tagsLabel = Ui.label(gui, "", UDim2.fromOffset(420, 28), UDim2.new(0.5, -210, 0, 8), 18, Ui.Gold)
	table.insert(lobbyOnly, tagsLabel)

	squadPanel = Ui.frame(gui, UDim2.fromOffset(330, 190), UDim2.new(0.5, -165, 1, -205))
	squadPanel.Visible = false
	squadText = Ui.label(squadPanel, "", UDim2.new(1, -16, 0, 86), UDim2.fromOffset(8, 6), 16)
	hostRow = Ui.frame(squadPanel, UDim2.new(1, 0, 0, 94), UDim2.fromOffset(0, 94), Ui.Dark, 1)
	for i, difficulty in Config.Difficulties do
		Ui.button(hostRow, difficulty.name, UDim2.new(0.31, 0, 0, 28), UDim2.new(0.02 + (i - 1) * 0.325, 0, 0, 0), difficulty.color:Lerp(Color3.new(), 0.35), function()
			action:FireServer("difficulty", i)
		end)
	end
	for i, size in { 1, 2, 4, 6 } do
		Ui.button(hostRow, size .. (if size == 1 then " Solo" else " Spieler"), UDim2.new(0.23, 0, 0, 26), UDim2.new(0.02 + (i - 1) * 0.245, 0, 0, 32), Ui.Card, function()
			action:FireServer("size", size)
		end)
	end
	Ui.button(hostRow, "JETZT STARTEN", UDim2.new(0.96, 0, 0, 30), UDim2.new(0.02, 0, 0, 62), Ui.Green, function()
		action:FireServer("start")
	end)
end

return Menus
