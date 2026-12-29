--!strict
-- Bases: who owns which, delivering, collecting, selling, shields and stealing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Profile = require(ReplicatedStorage.Shared.Profile)

local BloodMoon = require(script.Parent.BloodMoon)
local Carry = require(script.Parent.Carry)
local Daily = require(script.Parent.Daily)
local Net = require(script.Parent.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local PlotBuilder = require(script.Parent.PlotBuilder)

local STEAL_RANGE = 14
local CRACK_RANGE_SLACK = 6
local ANNOUNCED_RARITIES = { Mythic = true, Secret = true }
local ANNOUNCED_MUTATIONS = { inferno = true, rainbow = true }

type Shown = { key: string, model: Model, position: Vector3 }
type Plot = {
	view: PlotBuilder.View,
	owner: Player?,
	shown: { [number]: Shown },
	shieldUntil: number,
	shieldReadyAt: number,
}

local FASTEST_BOOSTS = 2 -- potion, pass and title together, also when the potion ended on the way

local Plots = {}

local plots: { Plot } = {}
local plotByPlayer: { [Player]: Plot } = {}
local random = Random.new()

local function petName(pet: Profile.Pet): string
	local mutation = Config.MutationById[pet.mutation or ""]
	return (if mutation then mutation.name .. " " else "") .. Config.SpeciesById[pet.species].name
end

function Plots.start(map: Instance, count: number)
	Carry.onTheftEnded = Plots.render
	for index = 1, count do
		table.insert(plots, {
			view = PlotBuilder.build(map, index),
			owner = nil,
			shown = {},
			shieldUntil = 0,
			shieldReadyAt = 0,
		})
	end
end

function Plots.assign(player: Player): boolean
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			plot.shieldUntil = 0
			plot.shieldReadyAt = 0
			plotByPlayer[player] = plot
			player.RespawnLocation = plot.view.spawn
			player:SetAttribute("PlotIndex", plot.view.index)
			return true
		end
	end
	return false
end

function Plots.free(player: Player)
	local plot = plotByPlayer[player]
	if not plot then
		return
	end
	for _, shown in plot.shown do
		shown.model:Destroy()
	end
	plot.shown = {}
	plot.owner = nil
	PlotBuilder.setOwner(plot.view, nil, 0)
	plot.view.cashLabel.Text = ""
	plot.view.shieldLabel.Text = ""
	PlotBuilder.setShield(plot.view, false)
	plotByPlayer[player] = nil
end

-- The best dragon walks along with its owner. Clients draw it from this attribute.
local function companionOf(profile: Profile.Profile): string?
	local best: Profile.Pet? = nil
	for _, pet in profile.pets do
		if not pet.hatchAt and (not best or Profile.petIncome(pet) > Profile.petIncome(best)) then
			best = pet
		end
	end
	return if best then `{best.species}/{best.mutation or ""}` else nil
end

-- Brings the pedestals in line with the profile, touching only what changed.
function Plots.render(player: Player)
	local plot, session = plotByPlayer[player], PlayerData.get(player)
	if not plot or not session then
		return
	end
	local stolen = Carry.stolenFrom(player)
	-- Dragons from older saves have no place yet.
	for _, pet in session.profile.pets do
		if not pet.spot then
			local spot = Layout.freeSpot(nil, Profile.takenSpots(session.profile))
			PlayerData.set(session, Profile.placePet(session.profile, pet.id, spot))
		end
	end
	local wanted: { [number]: string } = {}
	for _, pet in session.profile.pets do
		local status = if stolen[pet.id] then "stolen" elseif pet.hatchAt then "egg" else "pet"
		local spot = pet.spot :: Profile.Spot
		wanted[pet.id] = `{pet.species}/{pet.mutation}/{status}/{spot.x}/{spot.z}`
	end
	for id, shown in plot.shown do
		if wanted[id] ~= shown.key then
			shown.model:Destroy()
			plot.shown[id] = nil
		end
	end
	for _, pet in session.profile.pets do
		if plot.shown[pet.id] then
			continue
		end
		local model = PlotBuilder.showPet(plot.view, pet.spot :: Profile.Spot, player, pet, stolen[pet.id] == true, {
			sell = function(by)
				Plots.sell(by, player, pet.id)
			end,
			steal = function(by)
				Plots.steal(by, player, pet.id)
			end,
		})
		local world = Layout.plotToWorld(plot.view.index, pet.spot :: Profile.Spot)
		plot.shown[pet.id] = { key = wanted[pet.id], model = model, position = Vector3.new(world.x, 1.5, world.z) }
	end
	local crown = if session.passes.vip then "👑 " else ""
	PlotBuilder.setOwner(plot.view, crown .. player.DisplayName, session.profile.rebirths)
	player:SetAttribute("Companion", companionOf(session.profile))
end

function Plots.sell(by: Player, owner: Player, petId: number)
	local session = PlayerData.get(owner)
	if by ~= owner or not session or Carry.stolenFrom(owner)[petId] then
		return
	end
	local pet = Profile.findPet(session.profile, petId)
	local profile, value = Profile.sellPet(session.profile, petId)
	if not pet or value == 0 then
		return
	end
	PlayerData.set(session, profile)
	Plots.render(owner)
	Net.notify(owner, `Sold {petName(pet)} for {Format.cash(value)}`, "good", "collect")
end

-- One tap on an egg. Only the owner can crack, and only from close by.
function Plots.crack(player: Player, petId: number)
	local plot, session, root = plotByPlayer[player], PlayerData.get(player), Carry.root(player)
	local shown = plot and plot.shown[petId]
	if not plot or not session or not root or not shown then
		return
	end
	if (root.Position - shown.position).Magnitude > Config.CrackRange + CRACK_RANGE_SLACK then
		return
	end
	local profile = Profile.crack(session.profile, petId, os.time())
	if profile == session.profile then
		return
	end
	PlayerData.set(session, profile)
	Daily.track(player, "tap", 1)
	PlotBuilder.setHatchAt(shown.model, (Profile.findPet(profile, petId) :: Profile.Pet).hatchAt :: number)
end

local function whyNotStealable(thief: Player, victim: Player, petId: number): string?
	local plot, session = plotByPlayer[victim], PlayerData.get(victim)
	if not plot or not session then
		return "This base is empty."
	end
	local pet = Profile.findPet(session.profile, petId)
	if not pet or pet.hatchAt or Carry.stolenFrom(victim)[petId] then
		return "Someone was faster!"
	end
	if Workspace:GetServerTimeNow() < plot.shieldUntil then
		return "This base is shielded!"
	end
	if #session.profile.pets < Config.StealProtectedBelow then
		return "New players are protected. Pick a bigger base!"
	end
	if Carry.eggCount(thief) > 0 or Carry.theft(thief) then
		return "Your hands are full!"
	end
	return nil
end

function Plots.steal(thief: Player, victim: Player, petId: number)
	local root, plot = Carry.root(thief), plotByPlayer[victim]
	local shown: Shown? = if plot then plot.shown[petId] else nil
	if thief == victim or not PlayerData.get(thief) or not plot or not root or not shown then
		return
	end
	local pedestal = shown.position
	if (root.Position - pedestal).Magnitude > STEAL_RANGE then
		return
	end
	local reason = whyNotStealable(thief, victim, petId)
	if reason then
		Net.notify(thief, reason, "bad")
		return
	end
	local session = PlayerData.get(victim) :: PlayerData.Session
	local pet = Profile.findPet(session.profile, petId) :: Profile.Pet
	Carry.startTheft(thief, victim, pet, { x = pedestal.X, z = pedestal.Z })
	Plots.render(victim)
	Net.notify(thief, `Run home with {petName(pet)}!`, "info")
	Net.notify(victim, `🚨 {thief.DisplayName} is stealing your {petName(pet)}! Bonk them!`, "bad", "alarm")
end

local function finishTheft(thief: Player, session: PlayerData.Session)
	local theft = Carry.endTheft(thief)
	local victimSession = theft and PlayerData.get(theft.victim)
	local pet = victimSession and theft and Profile.findPet(victimSession.profile, theft.petId)
	if not theft or not victimSession or not pet then
		return
	end
	PlayerData.set(victimSession, Profile.removePet(victimSession.profile, pet.id))
	local moved: Profile.Pet = table.clone(pet)
	moved.spot = nil -- it gets a free place in its new home
	local profile, result = Profile.addPet(session.profile, moved, Carry.stolenFrom(thief))
	PlayerData.set(session, Profile.count(Profile.discover(profile, pet.species), "stolen", 1))
	Plots.render(theft.victim) -- the pet left the profile after endTheft drew it
	Plots.render(thief)
	Net.notify(theft.victim, `{thief.DisplayName} got away with your {petName(pet)}!`, "bad", "alarm")
	local ending = if result.kind == "sold" then ` Base full, sold for {Format.cash(result.cash)}.` else ""
	Net.notify(thief, `{petName(pet)} is yours now!{ending}`, "good", "victory")
	-- The loss is stored first, so a crash in between cannot duplicate the dragon.
	task.spawn(function()
		if PlayerData.save(victimSession) then
			PlayerData.save(session)
		end
	end)
end

local function isNear(position: Vector3, index: number, pad: Layout.Point): boolean
	local world = Layout.plotToWorld(index, pad)
	return Vector2.new(position.X - world.x, position.Z - world.z).Magnitude <= Layout.PadRadius
end

local function raiseShield(player: Player, plot: Plot)
	local now = Workspace:GetServerTimeNow()
	if now < plot.shieldReadyAt then
		return
	end
	plot.shieldUntil = now + Profile.shieldSeconds((PlayerData.get(player) :: PlayerData.Session).profile)
	plot.shieldReadyAt = plot.shieldUntil + Config.ShieldCooldown
	Net.notify(player, `Shield up for {math.floor(plot.shieldUntil - now)}s!`, "good", "deliver")
end

-- A teleporter has to stand in their base until the walk would have been over, so stealing by
-- exploit is never faster than running. Honest players are always past this point already.
local function hasWalkedHome(session: PlayerData.Session, position: Vector3, load: any): boolean
	local speed = Profile.walkSpeed(session.profile, 0, false) * FASTEST_BOOSTS
	return Layout.isReachable(load.from, { x = position.X, z = position.Z }, os.clock() - load.startedAt, speed)
end

local function haveAllWalkedHome(session: PlayerData.Session, position: Vector3, eggs: { Carry.Egg }): boolean
	for _, egg in eggs do
		if not hasWalkedHome(session, position, egg) then
			return false
		end
	end
	return true
end

local function hatchSeconds(profile: Profile.Profile, species: Config.Species): number
	local warmer = 1 - (profile.upgrades.warmer or 0) * Config.WarmerPerLevel
	return math.ceil(Config.Zones[species.zone].hatchSeconds * warmer)
end

local function placeEgg(player: Player, session: PlayerData.Session, wish: Profile.Spot)
	local egg = Carry.takeEgg(player)
	if not egg then
		return
	end
	local species = Config.SpeciesById[egg.species]
	local pet: Profile.Pet = {
		id = 0,
		species = egg.species,
		mutation = egg.mutation,
		hatchAt = os.time() + hatchSeconds(session.profile, species),
		spot = Layout.freeSpot(wish, Profile.takenSpots(session.profile)),
	}
	local profile, result = Profile.addPet(session.profile, pet, Carry.stolenFrom(player))
	PlayerData.set(session, Profile.count(profile, "delivered", 1))
	if result.kind == "added" then
		Net.notify(player, `{petName(pet)} egg is hatching!`, "good", "deliver")
	else
		local sold = petName(result.sold :: Profile.Pet)
		Net.notify(player, `Base full: sold {sold} for {Format.cash(result.cash)}`, "info", "collect")
	end
	Daily.track(player, "deliver", 1)
	Plots.render(player)
end

-- A tap on the own floor: moves a dragon there, or puts down the next carried egg.
function Plots.place(player: Player, x: number, z: number, petId: number?)
	local plot, session, root = plotByPlayer[player], PlayerData.get(player), Carry.root(player)
	if not plot or not session or not root or x ~= x or z ~= z then
		return
	end
	local index, position = plot.view.index, root.Position
	if not Layout.isInPlot(index, position.X, position.Z) or not Layout.isInPlot(index, x, z) then
		return
	end
	local wish = Layout.worldToPlot(index, x, z)
	if petId then
		if Profile.findPet(session.profile, petId) and not Carry.stolenFrom(player)[petId] then
			local spot = Layout.freeSpot(wish, Profile.takenSpots(session.profile, petId))
			PlayerData.set(session, Profile.placePet(session.profile, petId, spot))
			Plots.render(player)
		end
	elseif Carry.eggCount(player) > 0 and haveAllWalkedHome(session, position, Carry.eggs(player)) then
		placeEgg(player, session, wish)
	end
end

-- Position checks for everyone's own base, a few times per second.
local function collectCash(player: Player, session: PlayerData.Session)
	local profile, amount = Profile.collect(session.profile)
	if amount > 0 then
		PlayerData.set(session, profile)
		player:SetAttribute("LastCollect", amount)
		player:SetAttribute("Collects", (player:GetAttribute("Collects") or 0) :: number + 1)
	end
end

function Plots.step()
	for player, plot in plotByPlayer do
		local session, root = PlayerData.get(player), Carry.root(player)
		if not session or not root then
			continue
		end
		local position, index = root.Position, plot.view.index
		local theft = Carry.theft(player)
		if theft and os.clock() - theft.startedAt > Config.TheftSeconds then
			Carry.dropAll(player)
			theft = nil
		end
		if not Layout.isInPlot(index, position.X, position.Z) then
			continue
		end
		if theft and hasWalkedHome(session, position, theft) then
			finishTheft(player, session)
		end
		if isNear(position, index, Layout.CollectPad) then
			collectCash(player, session)
		elseif isNear(position, index, Layout.ShieldPad) then
			raiseShield(player, plot)
		end
	end
end

local function announceHatch(player: Player, pet: Profile.Pet, isNew: boolean, isFusion: boolean?)
	local species = Config.SpeciesById[pet.species]
	Net.Hatch:FireClient(player, {
		petId = pet.id,
		species = pet.species,
		mutation = pet.mutation,
		isNew = isNew,
		isFusion = isFusion == true,
	})
	if ANNOUNCED_RARITIES[species.rarity] or ANNOUNCED_MUTATIONS[pet.mutation or ""] then
		Net.notifyAll(`✨ {player.DisplayName} {if isFusion then "fused" else "hatched"} a {petName(pet)}!`, "epic")
	end
end

function Plots.fuse(player: Player, session: PlayerData.Session, species: string, mutation: string?)
	local profile, born = Profile.fuse(session.profile, species, mutation, Carry.stolenFrom(player))
	if not born then
		Net.notify(player, `You need {Config.FusionCount} of the same dragon.`, "bad")
		return
	end
	PlayerData.set(session, profile)
	Plots.render(player)
	announceHatch(player, born, false, true)
end

-- Income, hatching and labels, once per second.
function Plots.tick(dt: number)
	local serverTime = Workspace:GetServerTimeNow()
	for player, plot in plotByPlayer do
		local session = PlayerData.get(player)
		if not session then
			continue
		end
		local known = session.profile.index
		local luck = (Profile.luck(session.profile) + (session.titleBonus.luck or 0)) * BloodMoon.luck()
		local profile, hatched = Profile.hatchReady(session.profile, os.time(), luck, function()
			return random:NextNumber()
		end)
		PlayerData.set(session, Profile.accrue(profile, dt, PlayerData.multiplier(session)))
		if session.passes.autoCollect then
			PlayerData.set(session, (Profile.collect(session.profile)))
		end
		for _, pet in hatched do
			PlayerData.set(session, Profile.count(session.profile, "hatched", 1))
			if pet.mutation then
				PlayerData.set(session, Profile.count(session.profile, "mutated", 1))
			end
			announceHatch(player, pet, not known[pet.species])
			Daily.track(player, "hatch", 1)
			if pet.mutation then
				Daily.track(player, "mutate", 1)
			end
		end
		if #hatched > 0 then
			Plots.render(player)
		end

		plot.view.cashLabel.Text = `COLLECT\n{Format.cash(session.profile.pending)}`
		local shieldLeft = plot.shieldUntil - serverTime
		PlotBuilder.setShield(plot.view, shieldLeft > 0)
		plot.view.shieldLabel.Text = if shieldLeft > 0
			then `SHIELD\n{Format.duration(shieldLeft)}`
			elseif serverTime < plot.shieldReadyAt then `RECHARGING\n{Format.duration(plot.shieldReadyAt - serverTime)}`
			else "SHIELD\nStep here"
	end
end

return Plots
