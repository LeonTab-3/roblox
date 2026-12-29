--!strict
-- Everyone's best dragon trots along behind them. Purely visual, so each client draws its own.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Models = require(ReplicatedStorage.Shared.Models)

local Motion = require(script.Parent.Motion)
local Rainbow = require(script.Parent.Rainbow)
local Ui = require(script.Parent.Ui)

local SIZE = 0.62
local OFFSET = CFrame.new(3.4, -3, 3.2) -- from the middle of the character, down to the ground
local VIEW_DISTANCE = 110
local SNAP_DISTANCE = 45 -- after a respawn it appears next to you instead of racing over
local FOLLOW_SPEED = 5
local TURN_DISTANCE = 0.6

type Companion = { key: string, model: Model, rig: Motion.Rig, position: Vector3, facing: CFrame }

local Companions = {}

local companions: { [Player]: Companion } = {}
local folder: Folder = Ui.make("Folder", { Name = "Companions", Parent = Workspace })

local function remove(player: Player)
	local companion = companions[player]
	if companion then
		Rainbow.remove(companion.model)
		companion.model:Destroy()
		companions[player] = nil
	end
end

local function create(key: string, at: Vector3): Companion?
	local parts = string.split(key, "/")
	local species = Config.SpeciesById[parts[1]]
	if not species then
		return nil
	end
	local model = Models.dragonling(species, if parts[2] ~= "" then parts[2] else nil, SIZE)
	model.Parent = folder
	Rainbow.add(model)
	return { key = key, model = model, rig = Motion.rig(model), position = at, facing = CFrame.new() }
end

local function follow(companion: Companion, root: BasePart, dt: number, now: number)
	local goal = (root.CFrame * OFFSET).Position
	local gap = goal - companion.position
	if gap.Magnitude > SNAP_DISTANCE then
		companion.position = goal
	else
		companion.position += gap * math.min(1, dt * FOLLOW_SPEED)
	end
	local flat = Vector3.new(gap.X, 0, gap.Z)
	local isRunning = flat.Magnitude > TURN_DISTANCE
	if isRunning then
		companion.facing = companion.facing:Lerp(CFrame.lookAt(Vector3.zero, flat), math.min(1, dt * 10))
	end
	local hop = if isRunning then math.abs(math.sin(now * 11)) * 0.9 else math.abs(math.sin(now * 2.5)) * 0.12
	Motion.place(companion.rig, CFrame.new(companion.position + Vector3.new(0, hop, 0)) * companion.facing)
end

local function update(player: Player, eye: Vector3, dt: number, now: number)
	local key = player:GetAttribute("Companion") :: string?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not key or not root or (root.Position - eye).Magnitude > VIEW_DISTANCE then
		remove(player)
		return
	end
	local companion = companions[player]
	if companion and companion.key ~= key then
		remove(player)
		companion = nil :: any
	end
	if not companion then
		local created = create(key, (root.CFrame * OFFSET).Position)
		if not created then
			return
		end
		companion = created
		companions[player] = created
	end
	follow(companion, root, dt, now)
end

function Companions.start()
	Players.PlayerRemoving:Connect(remove)
end

function Companions.step(dt: number, now: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	for _, player in Players:GetPlayers() do
		update(player, eye, dt, now)
	end
end

return Companions
