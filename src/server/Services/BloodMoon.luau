--!strict
-- Server-wide event: every few minutes mutations become far more likely for a short time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Parent.Net)

local BloodMoon = {}

local nextAt = 0
local activeUntil = 0

local function publish()
	Net.World:SetAttribute("BloodMoonUntil", activeUntil)
	Net.World:SetAttribute("BloodMoonNext", nextAt)
end

function BloodMoon.luck(): number
	return if Workspace:GetServerTimeNow() < activeUntil then Config.BloodMoonLuck else 1
end

function BloodMoon.start()
	nextAt = Workspace:GetServerTimeNow() + Config.BloodMoonEvery
	publish()
end

function BloodMoon.step()
	local now = Workspace:GetServerTimeNow()
	if now < nextAt then
		return
	end
	activeUntil = now + Config.BloodMoonDuration
	nextAt = now + Config.BloodMoonEvery
	publish()
	Net.notifyAll(`🌕 BLOOD MOON! Mutations are {Config.BloodMoonLuck}x more likely. Hatch now!`, "epic", "event")
end

return BloodMoon
