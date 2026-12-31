--!strict
-- Everything on screen during a run.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)
local Weapons = require(script.Parent.Weapons)

local Hud = {}

local action: RemoteEvent
local root: Frame
local health: Frame, armor: Frame
local healthText: TextLabel, ammoText: TextLabel, cashText: TextLabel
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

local function drawShop()
	if not state then
		return
	end
	local owned = {}
	for id in state.weapons do
		table.insert(owned, id)
	end
	table.sort(owned)
	local key = state.cash .. table.concat(owned)
	if key == drawnShop then
		return
	end
	drawnShop = key
	Ui.clear(shopBody)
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
	for _, supply in Config.Supplies do
		n += 1
		Ui.row(shopBody, n, supply.name, "Verbrauch", "$" .. supply.price, if state.cash >= supply.price then Ui.Green else Ui.Red, function()
			action:FireServer("buy", supply.id)
		end)
	end
end

function Hud.state(new: any)
	state = new
	health.Size = UDim2.fromScale(math.clamp(new.health / new.maxHealth, 0, 1), 1)
	armor.Size = UDim2.fromScale(math.clamp(new.armor / 100, 0, 1), 1)
	healthText.Text = string.format("%d HP%s", new.health, if new.armor > 0 then "  +" .. new.armor else "")
	local ammo = new.weapons[new.current]
	local w = Config.WeaponById[new.current]
	ammoText.Text = string.format("%s\n%d / %s", w.name, ammo.mag, if ammo.reserve < 0 then "∞" else tostring(ammo.reserve))
	cashText.Text = string.format("$%d\n%d Kills", new.cash, new.kills)
	downText.Text = if new.dead then "DU BIST TOT\nNächste Pause bist du wieder dabei" elseif new.downed > 0 then "AM BODEN  " .. new.downed .. "s\nWarte auf Hilfe" else ""
	reviveButton.Visible = new.dead or new.downed > 0
	drawShop()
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

	waveText = Ui.label(root, "", UDim2.fromOffset(460, 34), UDim2.new(0.5, -230, 0, 6), 28)
	subText = Ui.label(root, "", UDim2.fromOffset(460, 22), UDim2.new(0.5, -230, 0, 40), 16, Color3.fromRGB(190, 198, 214))
	bossBar = Ui.frame(root, UDim2.fromOffset(360, 14), UDim2.new(0.5, -180, 0, 68))
	bossFill = Ui.frame(bossBar, UDim2.fromScale(1, 1), UDim2.new(), Ui.Red, 0)
	bossBar.Visible = false
	powerText = Ui.label(root, "", UDim2.fromOffset(460, 24), UDim2.new(0.5, -230, 0, 88), 17, Ui.Gold)
	toastText = Ui.label(root, "", UDim2.fromOffset(460, 50), UDim2.new(0.5, -230, 0.25, 0), 20, Ui.Gold)
	downText = Ui.label(root, "", UDim2.fromOffset(460, 80), UDim2.new(0.5, -230, 0.62, 0), 26, Ui.Red)

	local bar = Ui.frame(root, UDim2.fromOffset(230, 18), UDim2.new(0, 14, 1, -52))
	health = Ui.frame(bar, UDim2.fromScale(1, 1), UDim2.new(), Ui.Red, 0)
	local armorBar = Ui.frame(root, UDim2.fromOffset(230, 7), UDim2.new(0, 14, 1, -30))
	armor = Ui.frame(armorBar, UDim2.fromScale(0, 1), UDim2.new(), Color3.fromRGB(90, 160, 255), 0)
	healthText = Ui.label(root, "", UDim2.fromOffset(230, 22), UDim2.new(0, 14, 1, -76), 16)
	ammoText = Ui.label(root, "", UDim2.fromOffset(220, 56), UDim2.new(1, -234, 1, -72), 20)
	ammoText.TextXAlignment = Enum.TextXAlignment.Right
	cashText = Ui.label(root, "", UDim2.fromOffset(160, 50), UDim2.new(1, -174, 0, 8), 19, Ui.Green)
	cashText.TextXAlignment = Enum.TextXAlignment.Right

	shopWindow, shopBody = Ui.window(root, "WAFFEN & VORRÄTE", 500, 420)
	local function toggleShop()
		if shopButton.Visible then
			shopWindow.Visible = not shopWindow.Visible
			drawShop()
		end
	end
	shopButton = Ui.button(root, "SHOP [B]", UDim2.fromOffset(120, 42), UDim2.new(0, 14, 0.35, 0), Color3.fromRGB(150, 100, 30), toggleShop)
	readyButton = Ui.button(root, "BEREIT [V]", UDim2.fromOffset(120, 42), UDim2.new(0, 14, 0.35, 50), Ui.Green, function()
		action:FireServer("ready")
	end)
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
	local function flashlight()
		if lamp then
			lamp:Destroy()
			lamp = nil
			return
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

	if UserInputService.TouchEnabled then
		local function pad(text: string, x: number, y: number, size: number, color: Color3, run: () -> ()): TextButton
			local b = Ui.button(root, text, UDim2.fromOffset(size, size), UDim2.new(1, x, 1, y), color, run)
			b.BackgroundTransparency = 0.35
			return b
		end
		local fire = pad("FEUER", -190, -190, 88, Ui.Red, function() end)
		fire.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Weapons.trigger(true)
			end
		end)
		fire.InputEnded:Connect(function()
			Weapons.trigger(false)
		end)
		local aim = false
		pad("ZIEL", -96, -230, 62, Ui.Card, function()
			aim = not aim
			Weapons.aim(aim)
		end)
		pad("LADEN", -270, -130, 62, Ui.Card, Weapons.reload)
		pad("WAFFE", -96, -154, 62, Ui.Card, Weapons.cycle)
		pad("LICHT", -270, -204, 62, Ui.Card, flashlight)
	end

	RunService.RenderStepped:Connect(function(dt)
		now += dt
		hitMark.Visible = now < hitUntil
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
