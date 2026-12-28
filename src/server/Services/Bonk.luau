--!strict
-- The hammer everyone gets. It only works on people carrying a stolen dragon.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Carry = require(script.Parent.Carry)
local Net = require(script.Parent.Parent.Net)

local Bonk = {}

local lastSwing: { [Player]: number } = {}

function Bonk.swing(player: Player)
	local root = Carry.root(player)
	local now = os.clock()
	if not root or now - (lastSwing[player] or -math.huge) < Config.BonkCooldown then
		return
	end
	lastSwing[player] = now
	for _, thief in Carry.thieves() do
		local target = Carry.root(thief)
		if thief == player or not target then
			continue
		end
		if (target.Position - root.Position).Magnitude <= Config.BonkRange then
			Carry.dropAll(thief)
			Net.notify(player, `BONK! You stopped {thief.DisplayName}.`, "good", "bonk")
			Net.notify(thief, `{player.DisplayName} bonked you!`, "bad", "bonk")
		end
	end
end

function Bonk.give(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack or backpack:FindFirstChild("Bonk Hammer") then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = "Bonk Hammer"
	tool.ToolTip = "Stops dragon thieves"
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -1.4, 0)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 4, 0.4)
	handle.Color = Color3.fromRGB(128, 84, 48)
	handle.Material = Enum.Material.Wood
	handle.Massless = true
	handle.Parent = tool
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.5, 1.5, 2.8)
	head.Color = Color3.fromRGB(255, 92, 120)
	head.Massless = true
	head.CanCollide = false
	head.CFrame = CFrame.new(0, 1.9, 0)
	head.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = head
	weld.Parent = head
	tool.Activated:Connect(function()
		Bonk.swing(player)
	end)
	tool.Parent = backpack
end

function Bonk.forget(player: Player)
	lastSwing[player] = nil
end

return Bonk
