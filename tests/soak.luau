-- Eight players do random things for a long time, politely and not. Whatever happens, no script
-- may fail, no base may overflow and every profile must survive saving. Prints what happened, so
-- a run in which nothing happened is easy to spot.
local Harness = require("./harness")
local process = require("@lune/process")

local equal = Harness.equal
local game = Harness.open(process.args[1])
local seed = tonumber(process.args[2]) or 1
math.randomseed(seed)
local shared = game.ReplicatedStorage.Shared
local serverScript = game.ServerScriptService.Server
local server = Harness.newContext()
local Config = server.require(shared.Config)
local Layout = server.require(shared.Layout)

local PLAYERS = 8
local STEPS = 700
local STEP_SECONDS = 1.5
local SCRAP = { "upgrade", "sell", "", 5, true, {}, { species = {} }, { key = 1 }, 0 / 0, math.huge, "__index" }

local players = {}
local PlayerData, Eggs, Profile

local function pick(list)
	return list[math.random(#list)]
end

local function action(player, name, argument)
	Harness.localPlayer = player
	game.ReplicatedStorage.Remotes.Action:FireServer(name, argument)
end

local function triggerSome(root, name, player)
	local prompts = {}
	for _, child in root:GetDescendants() do
		if child.Name == name then
			table.insert(prompts, child)
		end
	end
	if #prompts > 0 then
		Harness.signal(pick(prompts), "Triggered"):Fire(player)
	end
end

local moves = {
	grab = function(player)
		local nest = pick(Eggs.nests())
		if nest.model then
			Harness.moveTo(player, nest.position.X, nest.position.Z)
			Harness.signal(nest.model:FindFirstChild("ProximityPrompt", true), "Triggered"):Fire(player)
		end
	end,
	home = function(player)
		local pad = pick({ { x = 0, z = 0 }, Layout.CollectPad, Layout.ShieldPad })
		local spot = Layout.plotToWorld(player:GetAttribute("PlotIndex"), pad)
		Harness.moveTo(player, spot.x, spot.z)
		local action = game.ReplicatedStorage.Remotes.Action
		Harness.signal(action, "OnServerEvent"):Fire(player, "place", { x = spot.x + math.random(-25, 25), z = spot.z + math.random(-25, 25) })
	end,
	steal = function(player)
		local victim = pick(players)
		local plot = game.Workspace.Map["Plot" .. victim:GetAttribute("PlotIndex")]
		for _, child in plot:GetChildren() do
			if child.Name == "Pet" then
				Harness.moveTo(player, child.WorldPivot.Position.X, child.WorldPivot.Position.Z)
				break
			end
		end
		Harness.syncPositions(plot)
		triggerSome(plot, "StealPrompt", player)
	end,
	sell = function(player)
		triggerSome(game.Workspace.Map["Plot" .. player:GetAttribute("PlotIndex")], "SellPrompt", player)
	end,
	buy = function(player)
		action(player, "upgrade", pick(Config.UpgradeOrder))
	end,
	rebirth = function(player)
		action(player, "rebirth")
	end,
	fuse = function(player)
		local fusion = Profile.fusions(PlayerData.get(player).profile, {})[1]
		if fusion then
			action(player, "fuse", { species = fusion.species, mutation = fusion.mutation })
		end
	end,
	claim = function(player)
		action(player, "claimGift")
		action(player, "claimQuest", pick(Config.QuestOrder))
		action(player, "code", "RELEASE")
	end,
	nonsense = function(player)
		action(player, pick({ "upgrade", "crack", "setting", "fuse", "code", "claimQuest", "nope", 7 }), pick(SCRAP))
	end,
	windfall = function(player)
		local session = PlayerData.get(player)
		PlayerData.set(session, Profile.addCash(session.profile, 10 ^ math.random(2, 10)))
		local species = pick(Config.SpeciesList).id
		for _ = 1, 3 do
			PlayerData.set(session, Profile.addPet(session.profile, { id = 0, species = species }, {}))
		end
	end,
}
local moveNames = {}
for name in moves do
	table.insert(moveNames, name)
end
table.sort(moveNames)

local function checkPlayer(player)
	local profile = PlayerData.get(player).profile
	assert(profile.cash >= 0 and profile.cash < math.huge, "cash is broken: " .. profile.cash)
	assert(profile.pending >= 0, "pending is negative")
	assert(#profile.pets <= Profile.slots(profile), "more dragons than slots")
	local seen = {}
	for _, pet in profile.pets do
		assert(not seen[pet.id], "two dragons share an id")
		seen[pet.id] = true
		assert(Config.SpeciesById[pet.species], "unknown species")
	end
	local eggs = player:GetAttribute("EggsCarried") or 0
	assert(eggs <= Config.BaseCarry + Config.Upgrades.carry.maxLevel, "too many eggs in the backpack")
	local restored = Profile.fromSave(profile, profile.lastSeen)
	equal(#restored.pets, #profile.pets)
	equal(restored.cash, profile.cash)
end

Harness.test(`{PLAYERS} players act randomly for {STEPS * STEP_SECONDS // 60} minutes (seed {seed})`, function()
	server.start(serverScript)
	Harness.advance(1)
	PlayerData = server.require(serverScript.Services.PlayerData)
	Eggs = server.require(serverScript.Services.Eggs)
	Profile = server.require(shared.Profile)
	for index = 1, PLAYERS do
		players[index] = Harness.newPlayer(index, "Player" .. index)
		Harness.join(players[index])
	end
	Harness.advance(2)
	for step = 1, STEPS do
		for _, player in players do
			if Harness.isAlive(player) then
				moves[pick(moveNames)](player)
			end
		end
		if step % 100 == 0 then
			-- Someone leaves, maybe in the middle of a theft, and comes back.
			local index = math.random(PLAYERS)
			local old = players[index]
			Harness.leave(old)
			Harness.advance(3)
			players[index] = Harness.newPlayer(old.UserId, old.Name)
			Harness.join(players[index])
			Harness.advance(1)
		end
		Harness.localPlayer = nil
		Harness.advance(STEP_SECONDS)
		for _, player in players do
			checkPlayer(player)
		end
	end
end)

for _, text in { "is stealing", "got away", "Sold", "Quest done", "Quest reward", "gift:", "GOLDEN", "reached rebirth" } do
	local count = 0
	for _, entry in Harness.remoteLog do
		count += if entry.remote == "Notice" and string.find(entry.args[1].text, text, 1, true) then 1 else 0
	end
	print(string.format("%5d x %s", count, text))
end
local fusions, hatches = 0, 0
for _, entry in Harness.remoteLog do
	if entry.remote == "Hatch" then
		hatches += 1
		fusions += if entry.args[1].isFusion then 1 else 0
	end
end
print(string.format("%5d x hatched, %d of them by fusion", hatches, fusions))
for _, message in Harness.errors do
	print("script error: " .. message)
end
process.exit(if Harness.finish() and #Harness.errors == 0 then 0 else 1)
