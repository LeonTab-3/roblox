--!strict
-- Everything on screen during a run.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Rig = require(ReplicatedStorage.Shared.Rig)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)
local Weapons = require(script.Parent.Weapons)

local Hud = {}

local action: RemoteEvent
local root: Frame
local health: Frame, armor: Frame
local healthText: TextLabel, ammoText: TextLabel, cashText: TextLabel
local gunText: TextLabel, reserveText: TextLabel
local reloadBox: Frame, reloadFill: Frame
local popups: Frame
local shownCash, targetCash, pendingGain = 0, 0, 0
local tab = "weapons"
local chosen = ""
local waveText: TextLabel, subText: TextLabel, toastText: TextLabel, powerText: TextLabel, downText: TextLabel
local bossBar: Frame, bossFill: Frame
local hitMark: TextLabel
local vignette: Frame
local shopWindow: Frame, shopBody: ScrollingFrame
local shopButton: TextButton, readyButton: TextButton, reviveButton: TextButton
local skipLabel: TextLabel
local perkPanel: Frame
local bonusButton: TextButton
local overPanel: Frame
local overText: TextLabel
local state: any = nil
local toastUntil, hitUntil, hurtAlpha, now = 0, 0, 0, 0
local powers: { [string]: number } = {}
local drawnShop = ""
local drawShop: () -> ()
local autoSkip = false
local lastPhase = ""
local trackText: TextLabel
local dots: { TextLabel } = {}
local gearButtons: { [string]: { frame: Frame, wait: TextLabel, ready: number } } = {}
local downPanel: Frame, downTime: TextLabel, giveFill: Frame
local giveSince: number? = nil
local loadingPanel: Frame, loadingFill: Frame
local loadingSince: number? = nil
local LOADING_PICTURE = "rbxassetid://103189077281914"
local LOADING_SECONDS = 3
local GIVE_UP_SECONDS = 1.5

-- Boss waves come every tenth wave: the next four, the one ahead lit.
local function track(wave: number)
	local first = math.floor(wave / 10) * 10 + 10
	local away = first - wave
	trackText.Text = if away == 10 and wave > 0 then "DER BOSS IST DA!" else "ETWAS KOMMT IN " .. away .. " WELLEN …"
	for i, dot in dots do
		dot.Text = tostring(first + (i - 1) * 10)
		dot.BackgroundColor3 = if i == 1 then Ui.Red else Ui.Dark
	end
end

function Hud.loading()
	loadingSince = now
	loadingPanel.Visible = true
end

function Hud.gearUsed(id: string, seconds: number)
	local entry = gearButtons[id]
	if entry then
		entry.ready = now + seconds
	end
end

local STAT_TEXT: { [string]: string } = { damage = "%d Schaden", mag = "%d Schuss", reload = "%.1f s", rate = "%.1f /s" }

-- A weapon seen from the side, drawn from the same parts as the one in your hands.
-- built once per weapon: the shop redraws with every change of the money
local gunViews: { [string]: ViewportFrame } = {}

local function gunPicture(parent: Instance, id: string, size: UDim2, position: UDim2)
	local kept = gunViews[id]
	if kept then
		kept.Parent = parent
		return
	end
	local view = Instance.new("ViewportFrame")
	view.Size, view.Position = size, position
	view.BackgroundTransparency = 1
	view.Ambient, view.LightColor = Color3.fromRGB(235, 235, 250), Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-1, -1, -0.4)
	view.Parent = parent
	local model, parts = Rig.gun(id)
	local low: number = 100
	local high: number = -100
	for _, entry in parts do
		if entry.arm then
			entry.part:Destroy()
			continue
		end
		entry.part.CFrame = entry.offset
		local z = (entry.offset.Position :: Vector3).Z
		-- how far the part reaches along the barrel, also when it is turned
		local box, turn = entry.part.Size :: Vector3, entry.offset :: CFrame
		local half = (math.abs(turn.RightVector.Z) * box.X + math.abs(turn.UpVector.Z) * box.Y + math.abs(turn.LookVector.Z) * box.Z) / 2
		low = math.min(low, z - half)
		high = math.max(high, z + half)
	end
	model.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	local middle = Vector3.new(0, -0.1, (low + high) / 2)
	camera.CFrame = CFrame.lookAt(middle + Vector3.new(1, 0.18, -0.12).Unit * math.max(4.5, (high - low) * 1.45), middle)
	camera.Parent = view
	view.CurrentCamera = camera
	gunViews[id] = view
end

local function tile(n: number, height: number, accent: Color3): Frame
	local column, row = n % 2, n // 2
	local box = Ui.frame(shopBody, UDim2.new(0.5, -10, 0, height), UDim2.new(column * 0.5, 4, 0, row * (height + 10) + 4), accent, 0)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 120, 145))
	shade.Parent = box
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness = Ui.Ink, 3
	rim.Parent = box
	return box
end

local function weaponPage()
	local n = 0
	for _, w in Config.Weapons do
		if w.price > 0 then
			local has = state.weapons[w.id] ~= nil
			local box = tile(n, 190, if has then Color3.fromRGB(40, 120, 80) else Color3.fromRGB(70, 92, 170))
			n += 1
			Ui.label(box, w.name, UDim2.new(1, -8, 0, 22), UDim2.fromOffset(4, 4), 16)
			gunPicture(box, w.id, UDim2.new(1, -12, 0, 70), UDim2.fromOffset(6, 26))
			local stats = {
				{ "SCHADEN", w.damage * w.pellets / 200, Ui.Red },
				{ "TEMPO", w.rate / 14, Ui.Gold },
				{ "MAGAZIN", w.mag / 100, Ui.Blue },
			}
			for i, stat in stats do
				local y = 98 + (i - 1) * 16
				local name = Ui.label(box, stat[1] :: string, UDim2.new(0.36, 0, 0, 14), UDim2.new(0, 8, 0, y), 11, Ui.Muted)
				name.TextXAlignment = Enum.TextXAlignment.Left
				local fill = Ui.bar(box, UDim2.new(0.6, -12, 0, 9), UDim2.new(0.4, 0, 0, y + 3), stat[3] :: Color3)
				fill.Size = UDim2.fromScale(math.clamp(stat[2] :: number, 0.06, 1), 1)
			end
			Ui.button(box, if has then "GEKAUFT" else "$" .. w.price, UDim2.new(1, -16, 0, 34), UDim2.new(0, 8, 1, -41), if has then Ui.Card elseif state.cash >= w.price then Ui.Green else Ui.Red, function()
				if not has then
					action:FireServer("buy", w.id)
				end
			end)
		end
	end
end

local SUPPLY_ICONS: { [string]: string } = { ammo = "ammo", medkit = "medic", armor = "shield", turret = "turret", mine = "mine" }

local function supplyPage()
	for n, supply in Config.Supplies do
		local box = tile(n - 1, 140, Color3.fromRGB(70, 92, 170))
		Ui.icon(box, SUPPLY_ICONS[supply.id] or "ammo", UDim2.fromOffset(68, 68), UDim2.new(0.5, 0, 0, 38))
		Ui.label(box, supply.name, UDim2.new(1, -8, 0, 36), UDim2.fromOffset(4, 60), 14)
		Ui.button(box, "$" .. supply.price, UDim2.new(1, -16, 0, 34), UDim2.new(0, 8, 1, -41), if state.cash >= supply.price then Ui.Green else Ui.Red, function()
			action:FireServer("buy", supply.id)
		end)
	end
end

local function upgradePage()
	if not state.weapons[chosen] then
		chosen = state.current
	end
	local strip = Ui.frame(shopBody, UDim2.new(1, -8, 0, 40), UDim2.new(), Ui.Dark, 1)
	local owned = {}
	for _, w in Config.Weapons do
		if state.weapons[w.id] then
			table.insert(owned, w)
		end
	end
	for i, w in owned do
		Ui.button(strip, w.name, UDim2.new(1 / #owned, -4, 1, 0), UDim2.fromScale((i - 1) / #owned, 0), if w.id == chosen then Ui.Blue else Ui.Card, function()
			chosen = w.id
			drawnShop = ""
			drawShop()
		end).TextScaled = #owned > 3
	end
	local levels = state.upgrades[chosen] or {}
	local own = Rules.stats(chosen, levels, state.perks) :: any
	for n, upgrade in Config.Upgrades do
		local level = levels[upgrade.id] or 0
		local price = Rules.upgradePrice(chosen, upgrade.id, level)
		local pips = string.rep("■", level) .. string.rep("□", Config.UpgradeLevels - level)
		local text = string.format(STAT_TEXT[upgrade.id], own[upgrade.id])
		if price then
			local better = table.clone(levels)
			better[upgrade.id] = level + 1
			text ..= "  →  " .. string.format(STAT_TEXT[upgrade.id], (Rules.stats(chosen, better, state.perks) :: any)[upgrade.id])
		end
		local row = Ui.row(shopBody, n + 1, upgrade.name .. "  " .. pips, text, if price then "$" .. price else "MAX", if not price then Ui.Card elseif state.cash >= price then Ui.Green else Ui.Red, function()
			if price then
				action:FireServer("upgrade", { weapon = chosen, stat = upgrade.id })
			end
		end)
		row.Position = UDim2.fromOffset(0, 48 + (n - 1) * 60)
	end
	local level = levels.over or 0
	local price = Rules.overdrivePrice(chosen, levels)
	local full = level >= Config.Overdrive.max
	local text = if price or full then string.format("+%d%% Schaden", level * Config.Overdrive.step * 100) else "Erst alle vier voll ausbauen"
	local row = Ui.row(shopBody, 6, "ÜBERLADEN  " .. level .. "/" .. Config.Overdrive.max, text, if price then "$" .. price elseif full then "MAX" else "GESPERRT", if not price then Ui.Card elseif state.cash >= price then Color3.fromRGB(170, 80, 255) else Ui.Red, function()
		if price then
			action:FireServer("upgrade", { weapon = chosen, stat = "over" })
		end
	end)
	row.Position = UDim2.fromOffset(0, 48 + #Config.Upgrades * 60)
end

function drawShop()
	if not state or not shopWindow.Visible then
		return
	end
	local parts = { tab, chosen, state.current, tostring(state.cash) }
	for _, w in Config.Weapons do
		if state.weapons[w.id] then
			table.insert(parts, w.id)
			for _, upgrade in Config.Upgrades do
				table.insert(parts, tostring((state.upgrades[w.id] or {})[upgrade.id] or 0))
			end
			table.insert(parts, tostring((state.upgrades[w.id] or {}).over or 0))
		end
	end
	local key = table.concat(parts, "/")
	if key == drawnShop then
		return
	end
	drawnShop = key
	for _, view in gunViews do
		view.Parent = nil
	end
	Ui.clear(shopBody)
	if tab == "weapons" then
		weaponPage()
	elseif tab == "upgrades" then
		upgradePage()
	else
		supplyPage()
	end
end

function Hud.state(new: any)
	state = new
	health.Size = UDim2.fromScale(math.clamp(new.health / new.maxHealth, 0, 1), 1)
	armor.Size = UDim2.fromScale(math.clamp(new.armor / 100, 0, 1), 1)
	healthText.Text = string.format("%d%s", new.health, if new.armor > 0 then "  +" .. new.armor else "")
	local ammo = new.weapons[new.current]
	gunText.Text = Config.WeaponById[new.current].name
	ammoText.Text = tostring(ammo.mag)
	ammoText.TextColor3 = if ammo.mag == 0 then Ui.Red else Ui.White
	reserveText.Text = "/ " .. (if ammo.reserve < 0 then "∞" else tostring(ammo.reserve))
	targetCash = new.cash
	if new.cash < shownCash then
		shownCash = new.cash -- spending shows at once, earning counts up
	end
	downText.Text = if new.dead then "DU BIST TOT\nNächste Pause bist du wieder dabei" else ""
	downPanel.Visible = new.downed > 0 and not new.dead
	downTime.Text = new.downed .. "s"
	reviveButton.Visible = (new.dead or new.downed > 0) and lastPhase ~= "over"
	if not downPanel.Visible then
		giveSince = nil
	end
	drawShop()
end

-- "+10" rises next to the money; pickups close together are added up.
function Hud.gain(amount: number)
	pendingGain += amount
	Sounds.play("coin")
	local old = popups:FindFirstChildOfClass("TextLabel")
	if old then
		old.Text = "+" .. pendingGain
		return
	end
	pendingGain = amount
	local popup = Ui.label(popups, "+" .. amount, UDim2.fromScale(1, 0), UDim2.fromScale(0, 0.5), 28, Ui.Gold)
	popup.AutomaticSize = Enum.AutomaticSize.Y
	task.spawn(function()
		for i = 1, 12 do
			task.wait(0.06)
			popup.Position = UDim2.fromScale(0, 0.5 - i * 0.04)
			popup.TextTransparency = math.max(0, (i - 8) / 4)
		end
		popup:Destroy()
	end)
end

function Hud.wave(info: any)
	local events: { [string]: string } = { boss = "BOSSWELLE", bloodmoon = "BLUTMOND", blackout = "STROMAUSFALL" }
	local event = events[info.event or ""]
	if info.phase == "intermission" then
		waveText.Text = if info.wave == 0 then "MACH DICH BEREIT" else "WELLE " .. info.wave .. " GESCHAFFT"
		subText.Text = "Nächste Welle in " .. info.seconds .. "s"
	elseif info.phase == "over" then
		waveText.Text = "ÜBERRANNT"
		subText.Text = "Neustart in " .. info.seconds .. "s"
	else
		waveText.Text = "WELLE " .. info.wave .. " / " .. Config.Goal
		subText.Text = info.left .. " Zombies" .. (if event then "  ·  " .. event else "")
	end
	readyButton.Visible = info.phase == "intermission" or info.phase == "wave"
	skipLabel.Text = string.format("SKIP  %d/%d", info.votes or 0, info.voters or 1)
	track(info.wave)
	if info.phase == "intermission" and lastPhase ~= "intermission" and autoSkip then
		action:FireServer("ready")
	end
	-- a break opens the waiting choice by itself; a new run forgets it
	if info.phase == "intermission" and bonusButton.Visible then
		bonusButton.Visible, perkPanel.Visible = false, true
	elseif info.phase == "over" then
		bonusButton.Visible, perkPanel.Visible = false, false
	end
	lastPhase = info.phase
	if info.phase == "over" then
		reviveButton.Visible = false
	end
	if info.phase ~= "wave" then
		bossBar.Visible = false
	end
	if info.phase ~= "over" then
		overPanel.Visible = false
	end
end

function Hud.shop(open: boolean)
	shopButton.Visible = open
	if not open then
		shopWindow.Visible = false
	end
end

function Hud.toast(text: string)
	toastText.Text = text
	toastUntil = now + 3.5
end

function Hud.hit()
	hitUntil = now + 0.12
	Sounds.play("hit")
end

function Hud.hurt()
	hurtAlpha = 0.55
	Sounds.play("hurt")
end

function Hud.boss(fraction: number)
	bossBar.Visible = fraction > 0
	bossFill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
end

function Hud.power(id: string, seconds: number)
	for _, power in Config.PowerUps do
		if power.id == id then
			Sounds.play("power")
			Hud.toast(string.upper(power.name) .. "!")
			if seconds > 0 then
				powers[id] = now + seconds
			end
		end
	end
end

function Hud.perks(offer: { string })
	Ui.clear(perkPanel)
	-- never over the fight: while zombies are loose it waits behind a small button
	perkPanel.Visible = lastPhase ~= "wave"
	bonusButton.Visible = lastPhase == "wave"
	Ui.label(perkPanel, "WÄHLE EINEN BONUS", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 4), 18, Ui.Gold)
	for i, id in offer do
		for _, perk in Config.Perks do
			if perk.id == id then
				local b = Ui.button(perkPanel, perk.name .. "\n\n" .. perk.text, UDim2.new(0.31, 0, 1, -46), UDim2.new(0.02 + (i - 1) * 0.325, 0, 0, 38), Color3.fromRGB(70, 48, 110), function()
					perkPanel.Visible, bonusButton.Visible = false, false
					action:FireServer("perk", id)
				end)
				b.Modal = true
			end
		end
	end
end

function Hud.over(data: any)
	overPanel.Visible = true
	overText.Text = string.format("%s\n\nWellen: %d\nKills: %d\n+%d Hundemarken", if data.victory then "SIEG!" else "ÜBERRANNT", data.waves, data.kills, data.tags)
end

function Hud.reset()
	powers = {}
	perkPanel.Visible, overPanel.Visible, bossBar.Visible = false, false, false
	bonusButton.Visible = false
end

function Hud.setMatch(on: boolean)
	root.Visible = on
end

function Hud.start(gui: ScreenGui, remote: RemoteEvent)
	action = remote
	root = Ui.frame(gui, UDim2.fromScale(1, 1), UDim2.new(), Ui.Dark, 1)
	root.Visible = false
	vignette = Ui.frame(root, UDim2.fromScale(1, 1), UDim2.new(), Ui.Red, 1)
	for _, offset in { Vector2.new(-9, 0), Vector2.new(9, 0), Vector2.new(0, -9), Vector2.new(0, 9) } do
		local size = if offset.X ~= 0 then UDim2.fromOffset(8, 2) else UDim2.fromOffset(2, 8)
		local line = Ui.frame(root, size, UDim2.new(0.5, offset.X, 0.5, offset.Y), Ui.White, 0.1)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	hitMark = Ui.label(root, "✕", UDim2.fromOffset(40, 40), UDim2.new(0.5, -20, 0.5, -20), 30, Ui.Red)
	hitMark.Visible = false

	local placed: { [string]: GuiObject } = {}
	local function place(name: string, object: GuiObject)
		placed[name] = object
	end

	-- the wave in big letters, and the way to the next boss under it
	local wavePanel = Ui.frame(root, UDim2.new(), UDim2.new(), Ui.Dark, 1)
	place("wave", wavePanel)
	waveText = Ui.label(wavePanel, "", UDim2.fromScale(1, 0.34), UDim2.new(), 26, Color3.fromRGB(255, 92, 74))
	subText = Ui.label(wavePanel, "", UDim2.fromScale(1, 0.18), UDim2.fromScale(0, 0.33), 14, Ui.White)
	trackText = Ui.label(wavePanel, "", UDim2.fromScale(1, 0.16), UDim2.fromScale(0, 0.52), 12, Ui.Gold)
	waveText.TextScaled, subText.TextScaled, trackText.TextScaled = true, true, true
	local line = Ui.frame(wavePanel, UDim2.fromScale(0.66, 0.04), UDim2.fromScale(0.17, 0.83), Ui.Dark, 0.3)
	line.BorderSizePixel = 0
	for i = 1, 4 do
		local dot = Ui.label(wavePanel, "", UDim2.fromScale(0.11, 0.27), UDim2.fromScale(0.115 + (i - 1) * 0.22, 0.71), 12)
		dot.BackgroundTransparency = 0.1
		dot.TextScaled = true
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = dot
		dots[i] = dot
	end
	track(0)
	bossBar = Ui.frame(root, UDim2.fromOffset(300, 12), UDim2.new(0.5, -150, 0, 108), Color3.fromRGB(8, 10, 16), 0.3)
	bossFill = Ui.frame(bossBar, UDim2.fromScale(1, 1), UDim2.new(), Ui.Red, 0)
	bossBar.Visible = false
	powerText = Ui.label(root, "", UDim2.new(0.6, 0, 0, 24), UDim2.new(0.2, 0, 0, 122), 16, Ui.Gold)
	toastText = Ui.label(root, "", UDim2.new(0.6, 0, 0, 50), UDim2.new(0.2, 0, 0.32, 0), 19, Ui.Gold)
	downText = Ui.label(root, "", UDim2.new(0.6, 0, 0, 80), UDim2.new(0.2, 0, 0.56, 0), 24, Ui.Red)

	local healthPanel = Ui.panel(root, UDim2.new(), UDim2.new())
	place("health", healthPanel)
	health = Ui.bar(healthPanel, UDim2.fromScale(0.92, 0.6), UDim2.fromScale(0.04, 0.12), Ui.Red)
	armor = Ui.bar(healthPanel, UDim2.fromScale(0.92, 0.12), UDim2.fromScale(0.04, 0.8), Ui.Blue)
	healthText = Ui.label(healthPanel, "", UDim2.fromScale(0.88, 0.5), UDim2.fromScale(0.06, 0.17), 16)
	healthText.TextScaled = true
	healthText.ZIndex = 3
	Ui.icon(healthPanel, "heart", UDim2.fromOffset(34, 34), UDim2.new(0, 20, 0, 22)).ZIndex = 4

	local ammoPanel = Ui.panel(root, UDim2.new(), UDim2.new())
	place("ammo", ammoPanel)
	gunText = Ui.label(ammoPanel, "", UDim2.fromScale(0.94, 0.3), UDim2.fromScale(0.03, 0.03), 13, Ui.Muted)
	ammoText = Ui.label(ammoPanel, "", UDim2.fromScale(0.5, 0.64), UDim2.fromScale(0, 0.33), 34)
	reserveText = Ui.label(ammoPanel, "", UDim2.fromScale(0.46, 0.45), UDim2.fromScale(0.52, 0.46), 18, Ui.Muted)
	ammoText.TextXAlignment = Enum.TextXAlignment.Right
	reserveText.TextXAlignment = Enum.TextXAlignment.Left
	gunText.TextScaled, ammoText.TextScaled = true, true

	reloadBox = Ui.panel(root, UDim2.fromOffset(170, 40), UDim2.new(0.5, -85, 0.5, 30))
	Ui.label(reloadBox, "LÄDT NACH …", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 2), 14)
	reloadFill = Ui.bar(reloadBox, UDim2.new(1, -20, 0, 8), UDim2.fromOffset(10, 27), Ui.Gold)
	reloadBox.Visible = false

	local cashPanel = Ui.panel(root, UDim2.new(), UDim2.new())
	place("cash", cashPanel)
	cashText = Ui.label(cashPanel, "$0", UDim2.fromScale(0.92, 0.86), UDim2.fromScale(0.04, 0.07), 22, Ui.Gold)
	cashText.TextScaled = true
	popups = Ui.frame(root, UDim2.fromOffset(130, 60), UDim2.new(1, -260, 0, 8), Ui.Dark, 1)

	shopWindow, shopBody = Ui.window(root, "ARSENAL", 540, 420)
	shopBody.Position, shopBody.Size = UDim2.fromOffset(10, 94), UDim2.new(1, -20, 1, -102)
	local tabs: { [string]: TextButton } = {}
	local function show(page: string)
		tab, drawnShop = page, ""
		for id, button in tabs do
			button.BackgroundColor3 = if id == page then Ui.Blue else Ui.Card
		end
		drawShop()
	end
	for i, page in { { "weapons", "WAFFEN" }, { "upgrades", "UPGRADES" }, { "supplies", "VORRÄTE" } } do
		tabs[page[1]] = Ui.button(shopWindow, page[2], UDim2.new(0.333, -10, 0, 36), UDim2.new((i - 1) * 0.333, 10, 0, 50), Ui.Card, function()
			show(page[1])
		end)
	end
	local function toggleShop()
		if shopButton.Visible then
			shopWindow.Visible = not shopWindow.Visible
			show(tab)
		end
	end
	shopButton = Ui.pill(root, "shop", "SHOP", UDim2.new(), UDim2.new(), Color3.fromRGB(255, 176, 50), toggleShop)
	place("shop", shopButton)
	readyButton, skipLabel = Ui.pill(root, "ready", "SKIP", UDim2.new(), UDim2.new(), Color3.fromRGB(90, 224, 130), function()
		action:FireServer("ready")
	end)
	place("skip", readyButton)
	local autoButton: TextButton, autoLabel: TextLabel
	autoButton, autoLabel = Ui.pill(root, "reload", "AUTO: AUS", UDim2.new(), UDim2.new(), Color3.fromRGB(235, 90, 100), function()
		autoSkip = not autoSkip
		local accent = if autoSkip then Color3.fromRGB(90, 224, 130) else Color3.fromRGB(235, 90, 100)
		autoButton.BackgroundColor3 = accent
		autoLabel.Text = if autoSkip then "AUTO: AN" else "AUTO: AUS"
		if autoSkip and lastPhase == "intermission" then
			action:FireServer("ready")
		end
	end)
	place("auto", autoButton)
	local viewButton = Ui.pill(root, "aim", "SICHT", UDim2.new(), UDim2.new(), Color3.fromRGB(110, 170, 255), Weapons.toggleView)
	place("view", viewButton)

	-- abilities, paid with the money of the run
	for i, gear in Config.Gear do
		local frame, press = Ui.control(root, gear.id, "$" .. gear.price, gear.color)
		local button = Instance.new("TextButton")
		button.Size = UDim2.fromScale(1, 1)
		button.BackgroundTransparency = 1
		button.Text = ""
		button.ZIndex = 4
		button.Parent = frame
		Ui.tap(button, function()
			press(true)
			task.delay(0.12, press, false)
			action:FireServer("gear", gear.id)
		end)
		local wait = Ui.label(frame, "", UDim2.fromScale(1, 1), UDim2.new(), 20)
		wait.ZIndex = 3
		gearButtons[gear.id] = { frame = frame, wait = wait, ready = 0 }
		place("gear" .. i, frame)
	end
	shopButton.Visible, readyButton.Visible = false, false
	reviveButton = Ui.button(root, "SOFORT AUFSTEHEN", UDim2.fromOffset(220, 40), UDim2.new(0.5, -110, 0.5, 84), Ui.Gold, function()
		action:FireServer("robux", "revive")
	end)
	reviveButton.Modal = true
	reviveButton.Visible = false
	reviveButton.ZIndex = 6

	-- down on the ground: the clock, and a way to give up by holding
	downPanel = Ui.frame(root, UDim2.fromOffset(300, 190), UDim2.new(0.5, -150, 0.5, -70))
	downPanel.Visible, downPanel.ZIndex = false, 5
	Ui.label(downPanel, "DU BIST AM BODEN", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 8), 20, Ui.Red)
	downTime = Ui.label(downPanel, "", UDim2.new(1, 0, 0, 56), UDim2.fromOffset(0, 40), 46)
	Ui.label(downPanel, "Halte AUFGEBEN, um zu beenden", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 98), 12, Ui.Muted)
	local give = Ui.button(downPanel, "AUFGEBEN", UDim2.fromOffset(220, 30), UDim2.fromOffset(40, 120), Color3.fromRGB(150, 44, 52), function() end)
	give.Modal = true
	giveFill = Ui.frame(give, UDim2.fromScale(0, 0.16), UDim2.fromScale(0, 0.84), Ui.White, 0.2)
	give.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			giveSince = now
		end
	end)
	give.InputEnded:Connect(function()
		giveSince = nil
	end)

	perkPanel = Ui.frame(root, UDim2.fromOffset(480, 190), UDim2.new(0.5, -240, 0.5, -95))
	perkPanel.Visible, perkPanel.ZIndex = false, 6
	bonusButton = Ui.button(root, "BONUS WÄHLEN", UDim2.fromOffset(160, 36), UDim2.new(0.5, -80, 0, 152), Color3.fromRGB(170, 80, 255), function()
		perkPanel.Visible = not perkPanel.Visible
	end)
	bonusButton.Visible = false
	overPanel = Ui.frame(root, UDim2.fromOffset(340, 260), UDim2.new(0.5, -170, 0.5, -130))
	overPanel.Visible, overPanel.ZIndex = false, 7
	overText = Ui.label(overPanel, "", UDim2.new(1, -20, 0, 190), UDim2.fromOffset(10, 8), 22)
	local home = Ui.button(overPanel, "ZUR LOBBY", UDim2.new(1, -40, 0, 42), UDim2.new(0, 20, 1, -54), Ui.Red, function()
		action:FireServer("lobby")
	end)
	home.Modal = true

	local lamp: Part? = nil
	local function flashlight(): boolean
		if lamp then
			lamp:Destroy()
			lamp = nil
			return false
		end
		local camera = workspace.CurrentCamera
		if camera then
			local holder = Instance.new("Part")
			holder.Name = "Flashlight"
			holder.Size = Vector3.one * 0.2
			holder.Transparency, holder.Anchored = 1, true
			holder.CanCollide, holder.CanQuery = false, false
			holder.Parent = camera
			local light = Instance.new("SpotLight")
			light.Range, light.Angle, light.Brightness, light.Face = 60, 55, 4, Enum.NormalId.Front
			light.Parent = holder
			lamp = holder
		end
		return lamp ~= nil
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not root.Visible then
			return
		end
		if input.KeyCode == Enum.KeyCode.B then
			toggleShop()
		elseif input.KeyCode == Enum.KeyCode.V then
			action:FireServer("ready")
		elseif input.KeyCode == Enum.KeyCode.F then
			flashlight()
		end
	end)

	-- the picture shown while the arena is being entered
	loadingPanel = Ui.frame(root, UDim2.new(1, 0, 1, 80), UDim2.fromOffset(0, -60), Ui.Dark, 0)
	loadingPanel.Visible, loadingPanel.ZIndex = false, 9
	local picture = Instance.new("ImageLabel")
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position, picture.Size = UDim2.fromScale(0.5, 0.4), UDim2.fromScale(0.8, 0.52)
	picture.BackgroundTransparency = 1
	picture.ScaleType = Enum.ScaleType.Fit
	picture.Image = LOADING_PICTURE
	picture.ZIndex = 9
	picture.Parent = loadingPanel
	local title = Ui.label(loadingPanel, "BEREITE DEN EINSATZ VOR …", UDim2.fromScale(0.8, 0.09), UDim2.fromScale(0.1, 0.68), 30, Ui.Gold)
	title.TextScaled, title.ZIndex = true, 9
	loadingFill = Ui.bar(loadingPanel, UDim2.fromScale(0.4, 0.015), UDim2.fromScale(0.3, 0.81), Ui.Gold)
	loadingFill.ZIndex = 9
	;(loadingFill.Parent :: Frame).ZIndex = 9

	if UserInputService.TouchEnabled then
		-- A control that reacts to a tap. `run` returns whether it should stay lit.
		local function pad(name: string, caption: string, accent: Color3, run: () -> boolean?)
			local frame, press = Ui.control(root, name, caption, accent)
			place(name, frame)
			local button = Instance.new("TextButton")
			button.Size = UDim2.fromScale(1, 1)
			button.BackgroundTransparency = 1
			button.Text = ""
			button.Parent = frame
			local lit = false
			Ui.tap(button, function()
				lit = run() == true
				press(true)
				task.delay(0.12, function()
					press(lit)
				end)
			end)
		end

		-- The fire button does not swallow the finger, so dragging on it still turns the camera.
		local fire, pressFire = Ui.control(root, "fire", "FEUER", Ui.Red)
		place("fire", fire)
		local finger: InputObject? = nil
		UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch or finger or not root.Visible or shopWindow.Visible then
				return
			end
			local center = fire.AbsolutePosition + fire.AbsoluteSize / 2
			if (Vector2.new(input.Position.X, input.Position.Y) - center).Magnitude <= fire.AbsoluteSize.X / 2 + 6 then
				finger = input
				pressFire(true)
				Weapons.trigger(true)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input == finger then
				finger = nil
				pressFire(false)
				Weapons.trigger(false)
			end
		end)
		local aim = false
		pad("aim", "ZIELEN", Ui.Blue, function()
			aim = not aim
			Weapons.aim(aim)
			return aim
		end)
		pad("reload", "LADEN", Ui.Blue, function()
			Weapons.reload()
			return false
		end)
		pad("swap", "WAFFE", Ui.Blue, function()
			Weapons.cycle()
			return false
		end)
		pad("light", "LICHT", Ui.Blue, flashlight)
	end

	local function arrange()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local view: Vector2 = root.AbsoluteSize
		if not view or view.X <= 0 then
			view = camera.ViewportSize
		end
		for name, r in Layout.compute(view.X, view.Y) do
			local object = placed[name]
			if object then
				object.Position, object.Size = UDim2.fromOffset(r.x, r.y), UDim2.fromOffset(r.w, r.h)
			end
			if name == "wave" then
				bossBar.Position = UDim2.new(0.5, -150, 0, r.y + r.h + 2)
				powerText.Position = UDim2.new(0.2, 0, 0, r.y + r.h + 16)
			end
		end
	end
	arrange()
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)

	RunService.RenderStepped:Connect(function(dt)
		now += dt
		hitMark.Visible = now < hitUntil
		if shownCash < targetCash then
			shownCash = math.min(targetCash, shownCash + math.max(1, (targetCash - shownCash) * dt * 8))
		end
		cashText.Text = "$" .. math.floor(shownCash)
		local progress = Weapons.progress()
		reloadBox.Visible = progress ~= nil
		if progress then
			reloadFill.Size = UDim2.fromScale(progress, 1)
		end
		toastText.Visible = now < toastUntil
		hurtAlpha = math.max(0, hurtAlpha - dt * 1.4)
		local low = if state and state.health < state.maxHealth * 0.3 and not state.dead then 0.18 else 0
		vignette.BackgroundTransparency = 1 - math.max(hurtAlpha, low)
		local lines = {}
		for id, untilTime in table.clone(powers) do
			if now >= untilTime then
				powers[id] = nil
				continue
			end
			for _, power in Config.PowerUps do
				if power.id == id then
					table.insert(lines, power.name .. " " .. math.ceil(untilTime - now) .. "s")
				end
			end
		end
		powerText.Text = table.concat(lines, "  ·  ")
		for _, gear in Config.Gear do
			local entry = gearButtons[gear.id]
			local wait = math.ceil(entry.ready - now)
			entry.frame.Visible = lastPhase == "wave"
			entry.wait.Text = if wait > 0 then wait .. "s" else ""
			local symbol = entry.frame:FindFirstChild("Icon") :: ImageLabel?
			if symbol then
				symbol.ImageTransparency = if wait > 0 or shownCash < gear.price then 0.65 else 0
			end
		end
		if giveSince then
			local held = (now - giveSince) / GIVE_UP_SECONDS
			if held >= 1 then
				giveSince = nil
				action:FireServer("giveup")
			end
		end
		giveFill.Size = UDim2.fromScale(if giveSince then math.min(1, (now - giveSince) / GIVE_UP_SECONDS) else 0, 0.16)
		if loadingSince then
			local done = (now - loadingSince) / LOADING_SECONDS
			loadingFill.Size = UDim2.fromScale(math.clamp(done, 0, 1), 1)
			if done >= 1 then
				loadingSince = nil
				loadingPanel.Visible = false
			end
		end
		local camera = workspace.CurrentCamera
		if lamp and camera then
			lamp.CFrame = camera.CFrame * CFrame.new(0.3, -0.3, -0.5)
		end
	end)
end

return Hud
