--!strict
-- Putting eggs down and moving dragons: tap your own floor, or use the big button.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Layout)

local Hud = require(script.Parent.Hud)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local player = Players.LocalPlayer
local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent

local AHEAD = 4 -- the button puts the egg this far in front of you
local RAY_LENGTH = 500

local Placement = {}

local movingId: number? = nil

local holder = Ui.frame({
	Name = "Placement",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -140),
	Size = UDim2.fromOffset(280, 60),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = Hud.gui,
})

local function root(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isOnOwnFloor(position: Vector3): boolean
	local index = player:GetAttribute("PlotIndex") :: number?
	return index ~= nil and Layout.isInPlot(index, position.X, position.Z)
end

local function eggs(): number
	return (player:GetAttribute("EggsCarried") or 0) :: number
end

local function place(position: Vector3)
	if not isOnOwnFloor(position) or (not movingId and eggs() == 0) then
		return
	end
	actionRemote:FireServer("place", { x = position.X, z = position.Z, petId = movingId })
	movingId = nil
	Sounds.play("click")
end

local button = Ui.button({
	Name = "Place",
	Size = UDim2.fromScale(1, 1),
	Parent = holder,
}, Ui.Colors.Green, "PLACE EGG", function()
	if movingId then
		movingId = nil -- the button cancels a move
		return
	end
	local body = root()
	if body then
		local spot = body.Position + body.CFrame.LookVector * AHEAD
		place(if isOnOwnFloor(spot) then spot else body.Position)
	end
end)

local function tapped(screen: Vector2)
	local camera = Workspace.CurrentCamera
	if not camera or Windows.isOpen() or (not movingId and eggs() == 0) then
		return
	end
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH)
	if hit then
		place(hit.Position)
	end
end

function Placement.move(petId: number)
	movingId = petId
end

function Placement.start()
	UserInputService.TouchTapInWorld:Connect(function(position: Vector2, processed: boolean)
		if not processed then
			tapped(position)
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
			tapped(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
end

function Placement.step()
	local body = root()
	local atHome = body ~= nil and isOnOwnFloor(body.Position)
	if movingId and not atHome then
		movingId = nil
	end
	local carried = eggs()
	holder.Visible = atHome and (movingId ~= nil or carried > 0)
	if holder.Visible then
		(button.label :: TextLabel).Text = if movingId then "TAP THE FLOOR  ✕" else `PLACE EGG ({carried})`
		Ui.paint(button, if movingId then Ui.Colors.Blue else Ui.Colors.Green)
		Ui.scaleOf(holder).Scale = Hud.viewportScale()
	end
end

return Placement
