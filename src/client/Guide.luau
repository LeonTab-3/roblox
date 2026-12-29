--!strict
-- A bouncing arrow and a trail on the ground: shows newcomers what to do next, and everyone the
-- way to the nearest shelter while the dragon is waking up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Layout)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Ui = require(script.Parent.Ui)

export type Goal = "egg" | "home" | "crack" | "collect" | "upgrade"

local FIRST_UPGRADE = "speed"
local SEARCH_SECONDS = 0.4
local ARROW_HEIGHT = 7.5
local REACHED = 5 -- closer than this the trail only gets in the way
local HUB_ENTRANCE = Vector3.new(0, 0, 6)
local GOLD = Color3.fromRGB(255, 210, 60)
local GREEN = Color3.fromRGB(90, 255, 150)

local Guide = {}

local player = Players.LocalPlayer
local arrow: Model
local arrowParts: { BasePart } = {}
local trail: Beam
local from: Attachment
local to: Attachment
local target: Vector3? = nil
local lastSearch = -math.huge

-- Someone who never bought anything is still learning the ropes.
function Guide.isNewcomer(state: any): boolean
	if state.rebirths > 0 then
		return false
	end
	for _, level in state.upgrades do
		if level > 0 then
			return false
		end
	end
	return true
end

-- The next step for a newcomer.
function Guide.goal(state: any, eggs: number): Goal
	local price = Profile.upgradeCost(FIRST_UPGRADE, 0) :: number
	if eggs > 0 then
		return "home"
	elseif state.hatching > 0 then
		return "crack"
	elseif state.cash >= price then
		return "upgrade"
	elseif state.cash + state.pending >= price then
		return "collect"
	end
	return "egg"
end

local function nearest(position: Vector3, spots: { Vector3 }): Vector3?
	local best: Vector3?, bestDistance = nil, math.huge
	for _, spot in spots do
		local distance = (spot - position).Magnitude
		if distance < bestDistance then
			best, bestDistance = spot, distance
		end
	end
	return best
end

local function shelterFrom(position: Vector3): Vector3?
	local spots = { HUB_ENTRANCE }
	for _, alcove in Layout.alcoves() do
		table.insert(spots, Vector3.new(alcove.side * (Layout.HalfWidth + Layout.AlcoveDepth / 2), 0, alcove.z))
	end
	return nearest(position, spots)
end

local function plotSpot(offset: Layout.Point): Vector3?
	local index = player:GetAttribute("PlotIndex") :: number?
	if not index then
		return nil
	end
	local spot = Layout.plotToWorld(index, offset)
	return Vector3.new(spot.x, 0, spot.z)
end

-- Middle of every egg in a group of the map that passes the check.
local function eggsIn(group: Instance?, accept: (Model) -> boolean): { Vector3 }
	local spots = {}
	for _, child in if group then group:GetChildren() else {} do
		if child:IsA("Model") and child:FindFirstChild("Shell") and accept(child) then
			table.insert(spots, child:GetPivot().Position)
		end
	end
	return spots
end

local function spotFor(goal: Goal, position: Vector3): Vector3?
	local map = Workspace:FindFirstChild("Map")
	if not map then
		return nil
	end
	if goal == "home" then
		return plotSpot({ x = 0, z = -8 })
	elseif goal == "collect" then
		return plotSpot(Layout.CollectPad)
	elseif goal == "crack" then
		local plot = map:FindFirstChild("Plot" .. tostring(player:GetAttribute("PlotIndex")))
		return nearest(position, eggsIn(plot, function()
			return true
		end))
	elseif goal == "egg" then
		return nearest(position, eggsIn(map:FindFirstChild("Nests"), function(egg)
			return Layout.zoneAt(egg:GetPivot().Position.Z) == 1
		end))
	end
	return nil -- the upgrade button is on the screen, not in the world
end

local function isInDanger(position: Vector3, phase: string, elapsed: number): boolean
	if not Layout.isInCanyon(position.Z) or Layout.isSheltered(position.X, position.Z) then
		return false
	end
	-- Once the fire has passed, the way is free.
	return phase == "Stir" or (phase == "Fire" and position.Z > Layout.fireFrontZ(elapsed))
end

local function show(position: Vector3, goalPosition: Vector3?, color: Color3, now: number)
	trail.Enabled = goalPosition ~= nil and (goalPosition - position).Magnitude > REACHED
	arrow.Parent = if goalPosition then Workspace else nil
	if not goalPosition then
		return
	end
	local height = ARROW_HEIGHT + math.sin(now * 5) * 0.8
	arrow:PivotTo(CFrame.new(goalPosition + Vector3.new(0, height, 0)) * CFrame.Angles(0, now * 2, 0))
	for _, part in arrowParts do
		part.Color = color
	end
	trail.Color = ColorSequence.new(color)
	from.Position = Vector3.new(position.X, 0.6, position.Z)
	to.Position = Vector3.new(goalPosition.X, 0.6, goalPosition.Z)
end

local function arrowPiece(className: string, size: Vector3, cframe: CFrame)
	local part = Ui.make(className, {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.Neon,
		Size = size,
		CFrame = cframe,
		Parent = arrow,
	})
	table.insert(arrowParts, part)
end

function Guide.start()
	arrow = Ui.make("Model", { Name = "GuideArrow", WorldPivot = CFrame.new() })
	arrowPiece("Part", Vector3.new(1, 2, 1), CFrame.new(0, 1.6, 0))
	for _, turn in { 0, math.pi } do
		-- Two wedges back to back, upside down, make the tip.
		local tip = CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, 0.75) * CFrame.Angles(math.pi, 0, 0)
		arrowPiece("WedgePart", Vector3.new(1, 1.6, 1.5), tip)
	end
	local ground = Ui.make("Part", {
		Name = "GuideTrail",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(),
		Parent = Workspace,
	})
	from = Ui.make("Attachment", { Parent = ground })
	to = Ui.make("Attachment", { Parent = ground })
	trail = Ui.make("Beam", {
		Attachment0 = from,
		Attachment1 = to,
		FaceCamera = true,
		Width0 = 0.5,
		Width1 = 1.2,
		LightEmission = 0.4,
		LightInfluence = 0,
		Transparency = NumberSequence.new(0.6, 0.15),
		Enabled = false,
		Parent = ground,
	})
end

function Guide.step(now: number, phase: string, elapsed: number, state: any)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not state then
		show(Vector3.zero, nil, GOLD, now)
		return
	end
	local position = root.Position
	local danger = isInDanger(position, phase, elapsed)
	if now - lastSearch > SEARCH_SECONDS then
		lastSearch = now
		if danger then
			target = shelterFrom(position)
		elseif Guide.isNewcomer(state) then
			local eggs = (player:GetAttribute("EggsCarried") or 0) :: number
			target = spotFor(Guide.goal(state, eggs), position)
		else
			target = nil
		end
	end
	show(position, target, if danger then GREEN else GOLD, now)
end

return Guide
