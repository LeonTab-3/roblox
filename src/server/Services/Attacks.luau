--!strict
-- The sleeping dragon strikes at whoever is in the canyon: meteors, claw slams and eye beams.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AttackPlan = require(ReplicatedStorage.Shared.AttackPlan)
local Layout = require(ReplicatedStorage.Shared.Layout)

local Carry = require(script.Parent.Carry)
local Danger = require(script.Parent.Danger)
local Dragon = require(script.Parent.Dragon)
local Net = require(script.Parent.Parent.Net)

-- Positions reach the server late, so a hit is judged a moment after players saw it.
local LAG_GRACE_SECONDS = 0.15
local MESSAGES = {
	meteor = "Hit by a meteor! Get out of the red circles.",
	slam = "Crushed! Run out of the red stripe before the claw lands.",
	beam = "Zapped! Step out of the red lane.",
}

local Attacks = {}

local random = Random.new()
local pending: { AttackPlan.Attack } = {}
local waited = 0

local function roll(): number
	return random:NextNumber()
end

local function pickTarget(): Vector3?
	local spots: { Vector3 } = {}
	for _, player in Players:GetPlayers() do
		local root = Carry.root(player)
		if root and Layout.zoneAt(root.Position.Z) and not Layout.isSheltered(root.Position.X, root.Position.Z) then
			table.insert(spots, root.Position)
		end
	end
	if #spots == 0 then
		return nil
	end
	return spots[math.min(#spots, math.floor(roll() * #spots) + 1)]
end

function Attacks.launch(kind: string, x: number, z: number)
	local attacks = AttackPlan.create(kind, x, z, Workspace:GetServerTimeNow(), roll)
	for _, attack in attacks do
		table.insert(pending, attack)
	end
	Net.Attack:FireAllClients(attacks)
end

local function resolve(attack: AttackPlan.Attack)
	for _, player in Players:GetPlayers() do
		local root = Carry.root(player)
		if root and AttackPlan.hits(attack, root.Position.X, root.Position.Z) then
			Danger.strike(player, (MESSAGES :: any)[attack.kind])
		end
	end
end

local function resolveDue()
	local now = Workspace:GetServerTimeNow()
	local later = {}
	for _, attack in pending do
		if now >= attack.hitAt + LAG_GRACE_SECONDS then
			resolve(attack)
		else
			table.insert(later, attack)
		end
	end
	pending = later
end

function Attacks.step(dt: number)
	resolveDue()
	if Dragon.phase() ~= "Sleep" then
		waited = 0
		return
	end
	waited += dt
	if waited < AttackPlan.pause(Dragon.meter()) then
		return
	end
	local target = pickTarget()
	if not target then
		return
	end
	waited = 0
	local kinds = AttackPlan.kindsIn(Layout.zoneAt(target.Z) or 1)
	Attacks.launch(kinds[math.min(#kinds, math.floor(roll() * #kinds) + 1)], target.X, target.Z)
end

return Attacks
