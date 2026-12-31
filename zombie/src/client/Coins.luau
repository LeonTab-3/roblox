--!strict
-- The coins zombies drop: they spin on the ground and fly to whoever picks them up.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Coins = {}

type Coin = { part: Part, base: Vector3, flying: number, target: Player? }
local coins: { [number]: Coin } = {}
local now = 0

function Coins.add(data: any)
	local size = if data.jackpot then 2.4 else 1.4
	local p = Instance.new("Part")
	p.Name = "Coin"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.25, size, size)
	p.Color = if data.jackpot then Color3.fromRGB(255, 140, 40) else Color3.fromRGB(255, 205, 60)
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	local base = Vector3.new(data.x, 1.4, data.z)
	p.CFrame = CFrame.new(base)
	p.Parent = workspace
	coins[data.id] = { part = p, base = base, flying = 0 }
end

function Coins.take(data: any)
	local coin = coins[data.id]
	if coin then
		coin.flying = 0.001
		coin.target = Players:GetPlayerByUserId(data.by)
	end
end

function Coins.clear()
	for id, coin in table.clone(coins) do
		coin.part:Destroy()
		coins[id] = nil
	end
end

function Coins.start()
	RunService.RenderStepped:Connect(function(dt)
		now += dt
		for id, coin in coins do
			local spin = CFrame.Angles(0, now * 4 + id, 0)
			if coin.flying == 0 then
				coin.part.CFrame = CFrame.new(coin.base + Vector3.new(0, math.sin(now * 3 + id) * 0.25, 0)) * spin
				continue
			end
			coin.flying += dt
			local character = coin.target and coin.target.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local goal = if root then root.Position else coin.base + Vector3.new(0, 4, 0)
			coin.part.CFrame = CFrame.new(coin.base:Lerp(goal, math.min(1, coin.flying / 0.25))) * spin
			if coin.flying >= 0.25 then
				coin.part:Destroy()
				coins[id] = nil
			end
		end
	end)
end

return Coins
