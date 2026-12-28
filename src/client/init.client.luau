--!strict
-- Client entry point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Format"))

local BaseView = require(script.BaseView)
local Effects = require(script.Effects)
local Hud = require(script.Hud)
local Panels = require(script.Panels)
local Sounds = require(script.Sounds)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")

Panels.start()
Effects.start()
BaseView.start()

local latest: any = nil

local function refresh()
	if latest then
		Hud.update(latest)
		Panels.update(latest)
	end
end

remotes:WaitForChild("State").OnClientEvent:Connect(function(state)
	latest = state
	refresh()
end)
remotes:WaitForChild("Notice").OnClientEvent:Connect(Hud.notify)

for _, attribute in { "EggsCarried", "IsThief", "Overheating" } do
	player:GetAttributeChangedSignal(attribute):Connect(refresh)
end
player:GetAttributeChangedSignal("Collects"):Connect(function()
	local amount = (player:GetAttribute("LastCollect") or 0) :: number
	Sounds.play("collect")
	-- Standing on the pad collects every second; only bigger sums get a line of text.
	if amount >= 10 and (player:GetAttribute("Collects") :: number) % 5 == 1 then
		Hud.notify({ text = `+{Format.cash(amount)}`, tone = "good" })
	end
end)

RunService.RenderStepped:Connect(function()
	local now = Workspace:GetServerTimeNow()
	Hud.step(now)
	Effects.step(now)
	BaseView.step(now)
end)
