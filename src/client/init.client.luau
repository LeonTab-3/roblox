--!strict
-- Client entry point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Format"))

local Ambience = require(script.Ambience)
local BaseView = require(script.BaseView)
local Companions = require(script.Companions)
local Effects = require(script.Effects)
local Guide = require(script.Guide)
local HatchShow = require(script.HatchShow)
local Hud = require(script.Hud)
local ItemBar = require(script.ItemBar)
local Juice = require(script.Juice)
local Motion = require(script.Motion)
local Panels = require(script.Panels)
local Placement = require(script.Placement)
local Rainbow = require(script.Rainbow)
local Sounds = require(script.Sounds)
local Strikes = require(script.Strikes)
local Toasts = require(script.Toasts)
local Ui = require(script.Ui)
local Windows = require(script.Windows)

local BIG_COLLECT = 10
local BIG_COLLECT_PAUSE = 3 -- seconds between coin showers while standing on the pad

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local world = ReplicatedStorage:WaitForChild("WorldState")

Sounds.start()
Panels.start()
Ambience.start()
BaseView.start()
Effects.start()
Companions.start()
Guide.start()
Strikes.start()
ItemBar.start()
Placement.start()

local latest: any = nil
local eggsBefore = 0
local lastShower = 0

local function refresh()
	if latest then
		Hud.update(latest)
		ItemBar.update(latest)
		Windows.update(latest)
	end
end

local function waitForRemote(name: string): RemoteEvent
	return remotes:WaitForChild(name) :: RemoteEvent
end

waitForRemote("State").OnClientEvent:Connect(function(state)
	if not latest then
		for group, enabled in state.settings do
			Sounds.setEnabled(group, enabled)
		end
	end
	latest = state
	refresh()
end)
waitForRemote("Notice").OnClientEvent:Connect(Toasts.show)
waitForRemote("Hatch").OnClientEvent:Connect(HatchShow.add)

for _, attribute in { "EggsCarried", "IsThief", "Overheating" } do
	player:GetAttributeChangedSignal(attribute):Connect(refresh)
end

player:GetAttributeChangedSignal("EggsCarried"):Connect(function()
	local eggs = (player:GetAttribute("EggsCarried") or 0) :: number
	if eggs > eggsBefore then
		Sounds.play("grab", 1 + eggs * 0.08)
		Juice.buzz("UINotification")
	end
	eggsBefore = eggs
end)

player:GetAttributeChangedSignal("Collects"):Connect(function()
	local amount = (player:GetAttribute("LastCollect") or 0) :: number
	local pad = BaseView.collectPad()
	if not pad then
		return
	end
	-- Standing on the pad collects every second; only now and then that is worth a shower.
	if amount < BIG_COLLECT or os.clock() - lastShower < BIG_COLLECT_PAUSE then
		return
	end
	lastShower = os.clock()
	Sounds.play("collect")
	Juice.float(pad.Position + Vector3.new(0, 3, 0), `+{Format.cash(amount)}`, Ui.Colors.Gold)
	Juice.coins(pad.Position, Hud.cashIcon, 4 + math.floor(math.log10(amount)) * 2, Hud.bounceCash)
end)

RunService.RenderStepped:Connect(function(dt: number)
	local now = Workspace:GetServerTimeNow()
	local phase = (world:GetAttribute("Phase") or "Sleep") :: string
	local elapsed = now - ((world:GetAttribute("PhaseStart") or now) :: number)
	Hud.step(now)
	ItemBar.step(now)
	Placement.step()
	Toasts.step()
	HatchShow.step(dt, now)
	Strikes.step(now)
	Effects.step(now, phase, elapsed)
	Ambience.step(now, phase)
	BaseView.step(now)
	Companions.step(dt, now)
	Guide.step(now, phase, elapsed, latest)
	Motion.flush()
	Rainbow.step(now)
	Sounds.step(dt)
end)
