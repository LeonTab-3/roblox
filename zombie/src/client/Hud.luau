--!strict
-- Everything on screen during a run.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)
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
local perkPanel: Frame
local overPanel: Frame
local overText: TextLabel
local state: any = nil
local toastUntil, hitUntil, hurtAlpha, now = 0, 0, 0, 0
local powers: { [string]: number } = {}
local drawnShop = ""
local drawShop: () -> ()

local STAT_TEXT: { [string]: string } = { damage = "%d Schaden", mag = "%d Schuss", reload = "%.1f s", rate = "%.1f /s" }

local function weaponPage()
	local n = 0
	for _, w in Config.Weapons do
		if w.price > 0 then
			n += 1
			local has = state.weapons[w.id] ~= nil
			local text = string.format("Schaden %d%s · %d Schuss · %.1f/s", w.damage, if w.pellets > 1 then "x" .. w.pellets else "", w.mag, w.rate)
			Ui.row(shopBody, n, w.name, text, if has then "GEKAUFT" else "$" .. w.price, if has then Ui.Card elseif state.cash >= w.price then Ui.Green else Ui.Red, function()
				if not has then
					action:FireServer("buy", w.id)
				end
			end)
		end
	end
end

local function supplyPage()
	for n, supply in Config.Supplies do
		Ui.row(shopBody, n, supply.name, "Verbrauch", "$" .. supply.price, if state.cash >= supply.price then Ui.Green else Ui.Red, function()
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
		end
	end
	local key = table.concat(parts, "/")
	if key == drawnShop then
		return
	end
	drawnShop = key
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
	healthText.Text = string.format("♥ %d%s", new.health, if new.armor > 0 then "   🛡 " .. new.armor else "")
	local ammo = new.weapons[new.current]
	gunText.Text = Config.WeaponById[new.current].name
	ammoText.Text = tostring(ammo.mag)
	ammoText.TextColor3 = if ammo.mag == 0 then Ui.Red else Ui.White
	reserveText.Text = "/ " .. (if ammo.reserve < 0 then "∞" else tostring(ammo.reserve))
	targetCash = new.cash
	if new.cash < shownCash then
		shownCash = new.cash -- spending shows at once, earning counts up
	end
	downText.Text = if new.dead then "DU BIST TOT\nNächste Pause bist du wieder dabei" elseif new.downed > 0 then "AM BODEN  " .. new.downed .. "s\nWarte auf Hilfe" else ""
	reviveButton.Visible = new.dead or new.downed > 0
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
	local events: { [string]: string } = { boss = "☠ BOSSWELLE", bloodmoon = "🩸 BLUTMOND", blackout = "⚡ STROMAUSFALL" }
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
	readyButton.Visible = info.phase == "intermission"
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
	perkPanel.Visible = true
	Ui.label(perkPanel, "WÄHLE EINEN BONUS", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 4), 18, Ui.Gold)
	for i, id in offer do
		for _, perk in Config.Perks do
			if perk.id == id then
				local b = Ui.button(perkPanel, perk.name .. "\n\n" .. perk.text, UDim2.new(0.31, 0, 1, -46), UDim2.new(0.02 + (i - 1) * 0.325, 0, 0, 38), Color3.fromRGB(70, 48, 110), function()
					perkPanel.Visible = false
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

	local wavePanel = Ui.panel(root, UDim2.new(), UDim2.new())
	place("wave", wavePanel)
	waveText = Ui.label(wavePanel, "", UDim2.fromScale(0.96, 0.56), UDim2.fromScale(0.02, 0.02), 22)
	subText = Ui.label(wavePanel, "", UDim2.fromScale(0.96, 0.4), UDim2.fromScale(0.02, 0.56), 14, Ui.Muted)
	waveText.TextScaled, subText.TextScaled = true, true
	bossBar = Ui.frame(root, UDim2.fromOffset(300, 12), UDim2.new(0.5, -150, 0, 82), Color3.fromRGB(8, 10, 16), 0.3)
	bossFill = Ui.frame(bossBar, UDim2.fromScale(1, 1), UDim2.new(), Ui.Red, 0)
	bossBar.Visible = false
	powerText = Ui.label(root, "", UDim2.new(0.6, 0, 0, 24), UDim2.new(0.2, 0, 0, 98), 16, Ui.Gold)
	toastText = Ui.label(root, "", UDim2.new(0.6, 0, 0, 50), UDim2.new(0.2, 0, 0.27, 0), 19, Ui.Gold)
	downText = Ui.label(root, "", UDim2.new(0.6, 0, 0, 80), UDim2.new(0.2, 0, 0.6, 0), 24, Ui.Red)

	local healthPanel = Ui.panel(root, UDim2.new(), UDim2.new())
	place("health", healthPanel)
	healthText = Ui.label(healthPanel, "", UDim2.fromScale(0.92, 0.44), UDim2.fromScale(0.05, 0.04), 16)
	healthText.TextXAlignment = Enum.TextXAlignment.Left
	healthText.TextScaled = true
	health = Ui.bar(healthPanel, UDim2.fromScale(0.9, 0.24), UDim2.fromScale(0.05, 0.52), Ui.Red)
	armor = Ui.bar(healthPanel, UDim2.fromScale(0.9, 0.1), UDim2.fromScale(0.05, 0.82), Ui.Blue)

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
	popups = Ui.frame(root, UDim2.fromOffset(130, 60), UDim2.new(1, -140, 0, 60), Ui.Dark, 1)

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
	shopButton = Ui.button(root, "SHOP [B]", UDim2.new(), UDim2.new(), Color3.fromRGB(176, 118, 36), toggleShop)
	place("shop", shopButton)
	readyButton = Ui.button(root, "BEREIT [V]", UDim2.new(), UDim2.new(), Ui.Green, function()
		action:FireServer("ready")
	end)
	place("ready", readyButton)
	shopButton.Visible, readyButton.Visible = false, false
	reviveButton = Ui.button(root, "SOFORT AUFSTEHEN", UDim2.fromOffset(220, 40), UDim2.new(0.5, -110, 0.62, 88), Ui.Gold, function()
		action:FireServer("robux", "revive")
	end)
	reviveButton.Modal = true
	reviveButton.Visible = false

	perkPanel = Ui.frame(root, UDim2.fromOffset(480, 190), UDim2.new(0.5, -240, 0.5, -95))
	perkPanel.Visible, perkPanel.ZIndex = false, 6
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

	-- icons on the two side buttons
	for name, button in { shop = shopButton, ready = readyButton } :: { [string]: TextButton } do
		Ui.icon(button, name, UDim2.fromOffset(20, 20), UDim2.new(0, 20, 0.5, 0))
		button.TextXAlignment = Enum.TextXAlignment.Right
		button.Text ..= "   "
	end
	if UserInputService.TouchEnabled then
		shopButton.Text, readyButton.Text = "SHOP   ", "BEREIT   "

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
			button.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					press(true)
				end
			end)
			button.InputEnded:Connect(function()
				press(lit)
			end)
			button.Activated:Connect(function()
				lit = run() == true
				press(lit)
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
		local camera = workspace.CurrentCamera
		if lamp and camera then
			lamp.CFrame = camera.CFrame * CFrame.new(0.3, -0.3, -0.5)
		end
	end)
end

return Hud
