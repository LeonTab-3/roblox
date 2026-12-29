--!strict
-- Personal view of the bases: a marker over your own one, the right prompts, and tapping:
-- eggs crack open bit by bit, dragons enjoy being stroked.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Models = require(ReplicatedStorage.Shared.Models)

local Juice = require(script.Parent.Juice)
local Placement = require(script.Parent.Placement)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local player = Players.LocalPlayer
local actionRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent

local TAP_COOLDOWN = 0.13
local HEARTS = { "💗", "💖", "💕", "✨" }

type HatchBar = { model: Model, fill: Frame, cracks: number }

local BaseView = {}
BaseView.wiggles = {} :: { [Model]: number } -- when each model was last tapped

local marker: BillboardGui
local hatching: { [TextLabel]: HatchBar } = {}
local taps: { [Instance]: () -> () } = {} -- what happens when this part is tapped
local lastTap = 0
local tapCount = 0

-- Owners see "Sell", everyone else sees "Steal". The server checks both again.
local function setUpPrompt(prompt: ProximityPrompt)
	local ownerId = prompt:GetAttribute("OwnerId")
	if prompt.Name == "MovePrompt" then
		prompt.Enabled = ownerId == player.UserId
		prompt.Triggered:Connect(function()
			local model = prompt:FindFirstAncestorOfClass("Model") :: Model
			Placement.move(model:GetAttribute("PetId") :: number)
		end)
	elseif ownerId then
		prompt.Enabled = (ownerId == player.UserId) == (prompt.Name == "SellPrompt")
	elseif prompt.Name == "StallPrompt" then
		prompt.Triggered:Connect(function()
			Windows.toggle(prompt:GetAttribute("Panel") :: string)
		end)
	end
end

local function crackEgg(model: Model, position: Vector3)
	local shell = model:FindFirstChild("Shell") :: BasePart
	tapCount += 1
	-- Every tap sounds a little higher, up to a point.
	Sounds.play("crack", 0.92 + (tapCount % 12) * 0.03)
	Juice.shards(position, shell.Color, 3)
	Juice.buzz("GameplayCollision")
	actionRemote:FireServer("crack", model:GetAttribute("PetId"))
end

local function strokeDragon(position: Vector3)
	Sounds.play("squeak")
	Juice.float(position + Vector3.new(0, 2.5, 0), HEARTS[math.random(#HEARTS)])
	Juice.buzz("UIClick")
end

local function setUpTaps(detector: ClickDetector)
	local anchor = detector.Parent :: BasePart
	local model = anchor.Parent :: Model
	if model:GetAttribute("OwnerId") ~= player.UserId then
		detector.MaxActivationDistance = 0
		return
	end
	local function tap()
		local now = os.clock()
		if now - lastTap < TAP_COOLDOWN then
			return
		end
		lastTap = now
		BaseView.wiggles[model] = now
		if model:FindFirstChild("Shell") then
			crackEgg(model, anchor.Position)
		else
			strokeDragon(anchor.Position)
		end
	end
	taps[anchor] = tap
	detector.MouseClick:Connect(tap)
end

-- ClickDetectors stay silent while a tool is in hand, so a hammer swing at your own egg or
-- dragon counts as a tap too. The cooldown keeps it from counting twice.
local function watchTools(character: Model)
	local function watch(child: Instance)
		if not child:IsA("Tool") or child:GetAttribute("TapsWatched") then
			return
		end
		child:SetAttribute("TapsWatched", true)
		child.Activated:Connect(function()
			local target = player:GetMouse().Target
			local tap = target and taps[target]
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tap and root and (root.Position - (target :: BasePart).Position).Magnitude <= Config.CrackRange then
				tap()
			end
		end)
	end
	for _, child in character:GetChildren() do
		watch(child)
	end
	character.ChildAdded:Connect(watch)
end

local function setUpHatchBar(label: TextLabel)
	local model = label:FindFirstAncestorOfClass("Model") :: Model
	label.Size = UDim2.fromScale(1, 0.55)
	local track = Ui.frame({
		Name = "HatchBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.95),
		Size = UDim2.fromScale(0.8, 0.27),
		BackgroundColor3 = Ui.Colors.Ink,
		Parent = label.Parent,
	}, { Ui.corner(8), Ui.outline(1.5) })
	local fill = Ui.frame({
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Ui.Colors.Gold,
		Parent = track,
	}, { Ui.corner(8), Ui.shine() })
	hatching[label] = { model = model, fill = fill, cracks = 0 }
end

-- The crack line grows with the bar.
local function showCracks(bar: HatchBar, share: number)
	while bar.cracks < Models.CrackSteps and share >= (bar.cracks + 1) / (Models.CrackSteps + 1) do
		local crack = bar.model:FindFirstChild("Crack" .. bar.cracks + 1) :: BasePart?
		if not crack then
			return
		end
		crack.Transparency = 0
		bar.cracks += 1
	end
end

local function onAdded(instance: Instance)
	if instance:IsA("ProximityPrompt") then
		setUpPrompt(instance)
	elseif instance:IsA("ClickDetector") then
		setUpTaps(instance)
	elseif instance:IsA("TextLabel") and instance:GetAttribute("HatchAt") then
		setUpHatchBar(instance)
	end
end

local function updateMarker()
	local index = player:GetAttribute("PlotIndex")
	local map = Workspace:FindFirstChild("Map")
	local plot = map and index and map:FindFirstChild("Plot" .. tostring(index))
	marker.Adornee = plot and plot:FindFirstChild("Sign") :: any
end

function BaseView.collectPad(): BasePart?
	local index = player:GetAttribute("PlotIndex")
	local map = Workspace:FindFirstChild("Map")
	local plot = map and index and map:FindFirstChild("Plot" .. tostring(index))
	return plot and plot:FindFirstChild("CollectPad") :: any
end

function BaseView.start()
	marker = Ui.make("BillboardGui", {
		Name = "BaseMarker",
		Size = UDim2.fromOffset(170, 44),
		StudsOffsetWorldSpace = Vector3.new(0, 8, 0),
		AlwaysOnTop = true,
		ResetOnSpawn = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	Ui.label({
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Ui.Colors.Gold,
		Text = "🏠 YOUR BASE",
		Parent = marker,
	}, 2)
	local map = Workspace:WaitForChild("Map")
	for _, descendant in map:GetDescendants() do
		onAdded(descendant)
	end
	map.DescendantAdded:Connect(onAdded)
	map.DescendantRemoving:Connect(function(instance)
		hatching[instance :: any] = nil
		BaseView.wiggles[instance :: any] = nil
		taps[instance] = nil
	end)
	if player.Character then
		watchTools(player.Character)
	end
	player.CharacterAdded:Connect(watchTools)
	player:GetAttributeChangedSignal("PlotIndex"):Connect(updateMarker)
	updateMarker()
end

function BaseView.step(serverTime: number)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 8 + math.sin(serverTime * 2.5) * 0.8, 0)
	for label, bar in hatching do
		local left = (label:GetAttribute("HatchAt") :: number) - serverTime
		local share = math.clamp(1 - left / (label:GetAttribute("HatchSeconds") :: number), 0, 1)
		local isMine = bar.model:GetAttribute("OwnerId") == player.UserId
		label.Text = if isMine then `TAP! {Format.duration(left)}` else Format.duration(left)
		bar.fill.Size = UDim2.fromScale(share, 1)
		showCracks(bar, share)
	end
end

return BaseView
