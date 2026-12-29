--!strict
-- Server entry point: builds the map, handles players joining and leaving, runs the loops.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Format = require(ReplicatedStorage.Shared.Format)
local Profile = require(ReplicatedStorage.Shared.Profile)

local MapBuilder = require(script.MapBuilder)
local Net = require(script.Net)
local Attacks = require(script.Services.Attacks)
local BloodMoon = require(script.Services.BloodMoon)
local Boosts = require(script.Services.Boosts)
local Bonk = require(script.Services.Bonk)
local Carry = require(script.Services.Carry)
local Codes = require(script.Services.Codes)
local Daily = require(script.Services.Daily)
local Dragon = require(script.Services.Dragon)
local Eggs = require(script.Services.Eggs)
local Friends = require(script.Services.Friends)
local GoldenEgg = require(script.Services.GoldenEgg)
local Leaderboard = require(script.Services.Leaderboard)
local PlayerData = require(script.Services.PlayerData)
local Plots = require(script.Services.Plots)
local Shop = require(script.Services.Shop)
local TitleService = require(script.Services.TitleService)

local RESPAWN_SECONDS = 3
local ACTIONS_PER_SECOND = 10
local WELCOME_BACK_MINIMUM = 1
local LEADERBOARD_SECONDS = 120

local deadSince: { [Player]: number } = {}
local actionBudget: { [Player]: number } = {}
local spawning: { [Player]: boolean } = {}

local function setStat(player: Player, name: string, value: string)
	local folder: Instance = player:FindFirstChild("leaderstats") or Instance.new("Folder")
	if not folder.Parent then
		folder.Name = "leaderstats"
		folder.Parent = player
	end
	local stat = folder:FindFirstChild(name) :: StringValue?
	if not stat then
		local created = Instance.new("StringValue")
		created.Name = name
		created.Parent = folder
		stat = created
	end
	(stat :: StringValue).Value = value
end

local function sendState(player: Player, session: PlayerData.Session)
	local profile = session.profile
	local hatching = 0
	for _, pet in profile.pets do
		hatching += if pet.hatchAt then 1 else 0
	end
	Net.State:FireClient(player, {
		cash = profile.cash,
		pending = profile.pending,
		income = Profile.incomePerSecond(profile, PlayerData.multiplier(session)),
		rebirths = profile.rebirths,
		rebirthCost = Profile.rebirthCost(profile),
		upgrades = profile.upgrades,
		petCount = #profile.pets,
		hatching = hatching,
		slots = Profile.slots(profile),
		index = profile.index,
		capacity = PlayerData.carryCapacity(session),
		passes = session.passes,
		settings = profile.settings,
		gift = profile.gift,
		quests = profile.quests.list,
		items = profile.items,
		trails = profile.trails,
		trail = profile.trail,
		title = profile.title,
		titles = TitleService.listFor(session),
		donated = profile.donated,
		stats = profile.stats,
		luck = Profile.luck(profile) + (session.titleBonus.luck or 0),
		fusions = Profile.fusions(profile, Carry.stolenFrom(player)),
	})
	setStat(player, "Cash", Format.cash(profile.cash))
	setStat(player, "Rebirths", tostring(profile.rebirths))
end

local function spawnCharacter(player: Player)
	if spawning[player] then
		return
	end
	spawning[player] = true
	local ok, message = pcall(player.LoadCharacterAsync, player)
	spawning[player] = nil
	deadSince[player] = nil
	if not ok then
		warn(`[Server] Could not spawn {player.Name}: {message}`)
		return
	end
	if not player.Parent then
		return
	end
	Carry.refresh(player)
	Bonk.give(player)
	Boosts.showTrail(player)
	TitleService.show(player)
end

local function onJoin(player: Player)
	local session = PlayerData.load(player)
	if not session then
		return
	end
	if not Plots.assign(player) then
		PlayerData.release(player)
		player:Kick("Every base on this server is taken. Please join again!")
		return
	end
	Plots.render(player)
	spawnCharacter(player)
	Shop.loadPasses(session)
	TitleService.show(player)
	Carry.refresh(player)
	local earned = session.offlineEarned
	-- Offline cash was worked out before the passes were known, so their share follows here.
	local extra = math.floor(earned * (PlayerData.multiplier(session) - 1))
	if extra > 0 then
		PlayerData.set(session, Profile.addPending(session.profile, extra))
		earned += extra
	end
	if earned >= WELCOME_BACK_MINIMUM then
		Net.notify(player, `Welcome back! Your dragons made {Format.cash(earned)}.`, "good", "victory")
	end
	Friends.join(player)
end

local function onLeave(player: Player)
	Carry.forget(player)
	Plots.free(player)
	Bonk.forget(player)
	Leaderboard.forget(player)
	Friends.forget(player)
	deadSince[player] = nil
	actionBudget[player] = nil
	PlayerData.release(player)
end

local actions: { [string]: (Player, PlayerData.Session, any) -> () } = {
	upgrade = function(player, session, kind)
		if type(kind) ~= "string" then
			return
		end
		local profile, bought = Profile.buyUpgrade(session.profile, kind)
		if bought then
			PlayerData.set(session, profile)
			Carry.refresh(player)
			Net.notify(player, "Upgraded!", "good", "upgrade")
		else
			Net.notify(player, "Not enough cash yet.", "bad")
		end
	end,
	rebirth = function(player, session)
		local profile, done = Profile.rebirth(session.profile)
		if done then
			PlayerData.set(session, profile)
			Carry.refresh(player)
			Plots.render(player)
			Net.notifyAll(`🔥 {player.DisplayName} reached rebirth {profile.rebirths}!`, "epic", "victory")
		else
			Net.notify(player, `Rebirth costs {Format.cash(Profile.rebirthCost(session.profile))}.`, "bad")
		end
	end,
}

actions.crack = function(player, _, petId)
	if type(petId) == "number" then
		Plots.crack(player, petId)
	end
end

actions.setting = function(_, session, change)
	if type(change) == "table" and type(change.key) == "string" and type(change.enabled) == "boolean" then
		PlayerData.set(session, Profile.setSetting(session.profile, change.key, change.enabled))
	end
end

actions.fuse = function(player, session, choice)
	if type(choice) ~= "table" then
		return
	end
	local species, mutation = (choice :: any).species, (choice :: any).mutation
	if type(species) == "string" and (mutation == nil or type(mutation) == "string") then
		Plots.fuse(player, session, species, mutation)
	end
end

actions.claimGift = function(player, session)
	Daily.claimGift(player, session)
end

actions.claimQuest = function(player, session, questId)
	if type(questId) == "string" then
		Daily.claimQuest(player, session, questId)
	end
end

actions.code = function(player, session, input)
	if type(input) == "string" then
		Codes.redeem(player, session, input)
	end
end

actions.title = function(player, session, id)
	if type(id) == "string" then
		TitleService.wear(player, session, id)
		Carry.refresh(player)
		session.dirty = true
	end
end

actions.place = function(player, _, choice)
	if type(choice) ~= "table" then
		return
	end
	local x, z, petId = (choice :: any).x, (choice :: any).z, (choice :: any).petId
	if type(x) == "number" and type(z) == "number" and (petId == nil or type(petId) == "number") then
		Plots.place(player, x, z, petId)
	end
end

actions.buyItem = function(player, session, id)
	if type(id) == "string" then
		Boosts.buy(player, session, id)
	end
end

actions.useItem = function(player, session, id)
	if type(id) == "string" then
		Boosts.use(player, session, id)
	end
end

actions.trail = function(player, session, id)
	if type(id) == "string" then
		Boosts.trail(player, session, id)
	end
end

local function onAction(player: Player, name: any, argument: any)
	local session = PlayerData.get(player)
	local handler = if type(name) == "string" then actions[name] else nil
	local budget = actionBudget[player] or ACTIONS_PER_SECOND
	if not session or not handler or budget <= 0 then
		return
	end
	actionBudget[player] = budget - 1
	handler(player, session, argument)
end

-- Runs `callback` about every `interval` seconds, passing the real time that went by.
local function every(interval: number, callback: (number) -> ())
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= interval then
			local passed = elapsed
			elapsed = 0
			callback(passed)
		end
	end)
end

-- Polling also covers characters that fell out of the map without a Died event.
local function respawnStep()
	local now = os.clock()
	for player in PlayerData.all() do
		if Carry.root(player) then
			deadSince[player] = nil
		elseif not deadSince[player] then
			deadSince[player] = now
			Carry.dropAll(player)
		elseif now - deadSince[player] >= RESPAWN_SECONDS and player:GetAttribute("PlotIndex") then
			task.spawn(spawnCharacter, player)
		end
	end
end

local plotCount = math.max(1, Players.MaxPlayers)
local map, earnerRows, donorRows = MapBuilder.build(plotCount)
Plots.start(map, plotCount)
Eggs.start(map)
Dragon.start()
Leaderboard.start(earnerRows, donorRows)
BloodMoon.start()
Shop.onPass = function(player)
	Carry.refresh(player)
	Boosts.showTrail(player)
	Plots.render(player)
end
Shop.onDonation = function(player)
	TitleService.show(player)
	Leaderboard.submitDonor(player)
end
Shop.start()
PlayerData.bindToClose()

Net.Action.OnServerEvent:Connect(onAction)
Players.PlayerAdded:Connect(onJoin)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do
	task.spawn(onJoin, player)
end

every(0, Dragon.step)
every(0, Attacks.step)
every(0.2, Plots.step)
every(0.25, function()
	for player, session in PlayerData.all() do
		if session.dirty then
			session.dirty = false
			sendState(player, session)
		end
	end
end)
every(0.5, Dragon.heatStep)
every(0.5, respawnStep)
every(0.5, Boosts.step)
every(1, Plots.tick)
every(1, Eggs.step)
every(1, Daily.step)
every(1, GoldenEgg.step)
every(1, BloodMoon.step)
every(1, function()
	table.clear(actionBudget)
end)
every(LEADERBOARD_SECONDS, function()
	task.spawn(Leaderboard.refresh)
end)
every(PlayerData.AutosaveSeconds, PlayerData.autosave)
