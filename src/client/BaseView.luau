--!strict
-- Personal view of the bases: a marker over your own one, the right prompts, hatch timers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage.Shared.Format)

local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer

local BaseView = {}

local marker: BillboardGui
local hatchLabels: { [TextLabel]: number } = {}

-- Owners see "Sell", everyone else sees "Steal". The server checks both again.
local function setUpPrompt(prompt: ProximityPrompt)
	local ownerId = prompt:GetAttribute("OwnerId")
	if ownerId then
		prompt.Enabled = (ownerId == player.UserId) == (prompt.Name == "SellPrompt")
	end
end

local function onAdded(instance: Instance)
	if instance:IsA("ProximityPrompt") then
		setUpPrompt(instance)
	elseif instance:IsA("TextLabel") and instance:GetAttribute("HatchAt") then
		hatchLabels[instance] = instance:GetAttribute("HatchAt") :: number
	end
end

local function updateMarker()
	local index = player:GetAttribute("PlotIndex")
	local map = Workspace:FindFirstChild("Map")
	local plot = map and index and map:FindFirstChild("Plot" .. tostring(index))
	marker.Adornee = plot and plot:FindFirstChild("Sign") :: any
end

function BaseView.start()
	marker = Ui.make("BillboardGui", {
		Name = "BaseMarker",
		Size = UDim2.fromOffset(150, 40),
		StudsOffsetWorldSpace = Vector3.new(0, 14, 0),
		AlwaysOnTop = true,
		ResetOnSpawn = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	Ui.label({
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Ui.Colors.Gold,
		Text = "🏠 YOUR BASE",
		Parent = marker,
	})
	local map = Workspace:WaitForChild("Map")
	for _, descendant in map:GetDescendants() do
		onAdded(descendant)
	end
	map.DescendantAdded:Connect(onAdded)
	map.DescendantRemoving:Connect(function(instance)
		hatchLabels[instance :: any] = nil
	end)
	player:GetAttributeChangedSignal("PlotIndex"):Connect(updateMarker)
	updateMarker()
end

function BaseView.step(serverTime: number)
	for label, hatchAt in hatchLabels do
		label.Text = `Hatching {Format.duration(hatchAt - serverTime)}`
	end
end

return BaseView
