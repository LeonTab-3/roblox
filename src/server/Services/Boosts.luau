--!strict
-- What shop items do in the world: speed, silence, a saved life, warm eggs, the way home, trails.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Inventory = require(ReplicatedStorage.Shared.Inventory)
local Items = require(ReplicatedStorage.Shared.Items)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Profile = require(ReplicatedStorage.Shared.Profile)

local Carry = require(script.Parent.Carry)
local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)

local SAVED_SECONDS = 2.5 -- nothing hurts for this long after a shield broke
local PHOENIX_SECONDS = 300
local FEATHER_COOLDOWN = 30

local Boosts = {}

local safeUntil: { [Player]: number } = {}
local phoenixReadyAt: { [Player]: number } = {}
local featherReadyAt: { [Player]: number } = {}

-- Clients show the time that is left from this attribute.
local function publish(player: Player, id: string, endsAt: number?)
	player:SetAttribute("Boost_" .. id, endsAt)
end

local function startTimed(player: Player, session: PlayerData.Session, item: Items.Item)
	local now = Workspace:GetServerTimeNow()
	-- A second one adds its time instead of being wasted.
	local endsAt = math.max(now, session.boosts[item.id] or 0) + (item.seconds :: number)
	session.boosts[item.id] = endsAt
	publish(player, item.id, endsAt)
	Carry.refresh(player)
end

local function warmEggs(session: PlayerData.Session): string?
	local profile, warmed = Profile.warmEggs(session.profile, os.time())
	if warmed == 0 then
		return "There is no egg in your base."
	end
	PlayerData.set(session, profile)
	return nil
end

local function flyHome(player: Player): string?
	local root = Carry.root(player)
	local plot = player:GetAttribute("PlotIndex") :: number?
	if not root or not plot then
		return "Not right now."
	elseif Carry.theft(player) then
		return "Thieves have to run!"
	elseif os.clock() < (featherReadyAt[player] or 0) then
		return "Catch your breath first."
	end
	featherReadyAt[player] = os.clock() + FEATHER_COOLDOWN
	local spot = Layout.plotToWorld(plot, { x = 0, z = -10 })
	Carry.excuseTheWay(player, spot);
	(root.Parent :: Model):PivotTo(CFrame.new(spot.x, 5, spot.z))
	return nil
end

-- Returns why it did not work, or nil.
local function apply(player: Player, session: PlayerData.Session, item: Items.Item): string?
	if item.seconds then
		startTimed(player, session, item)
		return nil
	elseif item.id == "warmer" then
		return warmEggs(session)
	elseif item.id == "feather" then
		return flyHome(player)
	end
	return "This one works by itself."
end

function Boosts.use(player: Player, session: PlayerData.Session, id: string)
	local item = Items.ById[id]
	if not item or Inventory.count(session.profile, id) < 1 then
		return
	end
	local problem = apply(player, session, item)
	if problem then
		Net.notify(player, problem, "bad")
		return
	end
	PlayerData.set(session, (Inventory.take(session.profile, id)))
	Net.notify(player, `{item.name} used!`, "good", "upgrade")
end

function Boosts.buy(player: Player, session: PlayerData.Session, id: string)
	local income = Profile.incomePerSecond(session.profile, PlayerData.multiplier(session))
	local profile, result = Inventory.buy(session.profile, id, income)
	if result == "ok" then
		PlayerData.set(session, profile)
		Net.notify(player, `{Items.ById[id].name} added to your bag!`, "good", "upgrade")
	elseif result == "full" then
		Net.notify(player, `You cannot carry more than {Items.MaxStack} of these.`, "bad")
	elseif result == "poor" then
		Net.notify(player, "Not enough cash yet.", "bad")
	end
end

-- Trails -----------------------------------------------------------------------------------

local function removeTrail(root: BasePart)
	for _, name in { "ShopTrail", "TrailTop", "TrailBottom" } do
		local old = root:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
end

local function trailColors(colors: { Color3 }): ColorSequence
	local points = {}
	for index, color in colors do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#colors - 1), color))
	end
	return ColorSequence.new(points)
end

function Boosts.showTrail(player: Player)
	local session, root = PlayerData.get(player), Carry.root(player)
	if not session or not root then
		return
	end
	removeTrail(root)
	local worn = session.profile.trail
	if not Inventory.ownsTrail(session.profile, session.passes, worn) then
		return
	end
	local function addEnd(name: string, height: number): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.Position = Vector3.new(0, height, 0.6)
		attachment.Parent = root
		return attachment
	end
	local trail = Instance.new("Trail")
	trail.Name = "ShopTrail"
	trail.Attachment0, trail.Attachment1 = addEnd("TrailTop", 1.4), addEnd("TrailBottom", -2.2)
	trail.Color = trailColors(Items.TrailById[worn].colors)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.WidthScale = NumberSequence.new(1, 0.3)
	trail.Lifetime = 0.8
	trail.LightEmission = 0.5
	trail.Parent = root
end

-- Buys a trail, or puts an owned one on and off.
function Boosts.trail(player: Player, session: PlayerData.Session, id: string)
	local profile, result = Inventory.buyTrail(session.profile, id)
	if result == "poor" then
		Net.notify(player, "Not enough cash yet.", "bad")
		return
	elseif result == "ok" then
		Net.notify(player, `{Items.TrailById[id].name} is yours!`, "epic", "victory")
	else
		profile = Inventory.wearTrail(session.profile, session.passes, id)
	end
	PlayerData.set(session, profile)
	Boosts.showTrail(player)
end

-- Saved lives and silence ------------------------------------------------------------------

local function breakShield(player: Player, session: PlayerData.Session): boolean
	local now = os.clock()
	if session.passes.phoenix and now >= (phoenixReadyAt[player] or 0) then
		phoenixReadyAt[player] = now + PHOENIX_SECONDS
		Net.notify(player, "Your Phoenix Heart saved you!", "epic", "shatter")
		return true
	end
	local profile, had = Inventory.take(session.profile, "shield")
	if had then
		PlayerData.set(session, profile)
		Net.notify(player, "Your Fire Shield saved you!", "epic", "shatter")
	end
	return had
end

-- True when the hit does nothing because a shield took it, now or a moment ago.
function Boosts.absorb(player: Player): boolean
	local session = PlayerData.get(player)
	if not session then
		return false
	elseif os.clock() < (safeUntil[player] or 0) then
		return true
	elseif breakShield(player, session) then
		safeUntil[player] = os.clock() + SAVED_SECONDS
		return true
	end
	return false
end

function Boosts.noiseFactor(session: PlayerData.Session): number
	local isSneaking = (session.boosts.quiet or 0) > Workspace:GetServerTimeNow()
	return (if isSneaking then Items.QuietNoise else 1) * (if session.passes.silentSteps then 0.5 else 1)
end

function Boosts.step()
	local now = Workspace:GetServerTimeNow()
	for player, session in PlayerData.all() do
		for id, endsAt in table.clone(session.boosts) do
			if now >= endsAt then
				session.boosts[id] = nil
				publish(player, id, nil)
				Carry.refresh(player)
			end
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	safeUntil[player], phoenixReadyAt[player], featherReadyAt[player] = nil, nil, nil
end)

return Boosts
