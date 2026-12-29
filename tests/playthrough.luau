-- Plays the real server and client scripts end to end with fake players.
local Harness = require("./harness")
local process = require("@lune/process")
local serde = require("@lune/serde")

local test, equal, advance = Harness.test, Harness.equal, Harness.advance
local game = Harness.open(process.args[1])
local shared = game.ReplicatedStorage.Shared
local serverScript = game.ServerScriptService.Server
local server, client = Harness.newContext(), Harness.newContext()
client.require(shared.Monetization).Products.cashSmall.id = 77
local Config = server.require(shared.Config)
local Layout = server.require(shared.Layout)
local Monetization = server.require(shared.Monetization)
Monetization.Products.cashSmall.id = 77 -- pretend one product and one pass were set up
Monetization.Passes.doubleCash.id = 88
Monetization.Products.shieldPack.id = 78
local attackPause = Config.AttackSecondsCalm
Config.AttackSecondsCalm, Config.AttackSecondsRestless = 1e9, 1e9 -- only the attack tests want them

local alice = Harness.newPlayer(1, "Alice")
local bob = Harness.newPlayer(2, "Bob")
local PlayerData, Eggs, Plots, Profile, world

local function profileOf(player)
	return PlayerData.get(player).profile
end

local function give(player, ...)
	local session = PlayerData.get(player)
	for _, species in { ... } do
		PlayerData.set(session, Profile.addPet(session.profile, { id = 0, species = species }, {}))
	end
	Plots.render(player)
end

local function setCash(player, cash)
	local session = PlayerData.get(player)
	PlayerData.set(session, Profile.addCash(session.profile, cash - session.profile.cash))
end

-- Without a pad: walk into the base and put every carried egg down.
local function goHome(player, pad)
	local spot = Layout.plotToWorld(player:GetAttribute("PlotIndex"), pad or { x = 0, z = 0 })
	Harness.moveTo(player, spot.x, spot.z)
	if not pad then
		for _ = 1, player:GetAttribute("EggsCarried") or 0 do
			Harness.signal(game.ReplicatedStorage.Remotes.Action, "OnServerEvent"):Fire(player, "place", { x = spot.x, z = spot.z })
		end
	end
end

local function nestIn(zone)
	for _, nest in Eggs.nests() do
		if nest.zone == zone and nest.species then
			return nest
		end
	end
	error("no egg in zone " .. zone)
end

local function grab(player, zone)
	local nest = nestIn(zone)
	Harness.moveTo(player, nest.position.X, nest.position.Z)
	Harness.signal(nest.model:FindFirstChild("ProximityPrompt", true), "Triggered"):Fire(player)
end

local function waitForPhase(phase)
	assert(Harness.advanceUntil(90, function()
		return world:GetAttribute("Phase") == phase
	end), "never reached " .. phase)
end

local function petModel(player, index)
	local plot = game.Workspace.Map["Plot" .. player:GetAttribute("PlotIndex")]
	local found = {}
	for _, child in plot:GetChildren() do
		if child.Name == "Pet" then
			table.insert(found, child)
		end
	end
	return found[index], #found
end

local function press(prompt, player)
	assert(prompt, "prompt is missing")
	Harness.signal(prompt, "Triggered"):Fire(player)
end

local function stealFirst(thief, victim)
	local model = petModel(victim, 1)
	Harness.moveTo(thief, model.WorldPivot.Position.X, model.WorldPivot.Position.Z)
	press(model:FindFirstChild("StealPrompt", true), thief)
end

local function sawNotice(text)
	for _, entry in Harness.remoteLog do
		if entry.remote == "Notice" and string.find(entry.args[1].text, text, 1, true) then
			return true
		end
	end
	return false
end

test("the server boots and builds the map", function()
	server.start(serverScript)
	advance(1)
	PlayerData = server.require(serverScript.Services.PlayerData)
	Eggs = server.require(serverScript.Services.Eggs)
	Plots = server.require(serverScript.Services.Plots)
	Profile = server.require(shared.Profile)
	world = game.ReplicatedStorage.WorldState
	Harness.syncPositions(game.Workspace.Map)
	assert(game.Workspace.Map.Dragon.Jaw)
	equal(#Eggs.nests(), #Config.Zones * Config.NestsPerZone)
	equal(world:GetAttribute("Phase"), "Sleep")
end)

test("a player joins, gets a base and spawns in it", function()
	Harness.localPlayer = alice
	game:GetService("Players").LocalPlayer = alice
	Harness.join(alice)
	client.start(game.StarterPlayer.StarterPlayerScripts.Client)
	advance(1)
	equal(alice:GetAttribute("PlotIndex"), 1)
	local position = alice.Character.HumanoidRootPart.Position
	equal(Layout.isInPlot(1, position.X, position.Z), true)
	equal(alice.Character.Humanoid.WalkSpeed, Config.BaseWalkSpeed)
	equal(alice.leaderstats.Cash.Value, "$0")
	assert(alice.Backpack:FindFirstChild("Bonk Hammer"))
	assert(alice.PlayerGui.Hud:FindFirstChild("Upgrades"), "client interface is missing")
end)

local function click(button)
	Harness.signal(button, "Activated"):Fire()
end

test("every window opens, fills and closes", function()
	local hud = alice.PlayerGui.Hud
	for _, name in { "Upgrades", "Index", "Rebirth", "Shop", "Daily", "Fusion", "Settings" } do
		local panel = hud:FindFirstChild(name)
		click(hud:FindFirstChild("Open" .. name, true))
		equal(panel.Visible, true, name)
		equal(hud.Shade.Visible, true)
		click(panel:FindFirstChild("Close", true))
		equal(panel.Visible, false, name)
		equal(hud.Shade.Visible, false)
	end
	local cards = 0
	for _, child in hud.Index:FindFirstChild("Cards", true):GetChildren() do
		cards += if child:IsA("Frame") then 1 else 0
	end
	equal(cards, #Config.SpeciesList)
end)

test("the market stalls open the same windows", function()
	local stall = game.Workspace.Map:FindFirstChild("StallIndex", true)
	press(stall:FindFirstChild("StallPrompt", true), alice)
	equal(alice.PlayerGui.Hud.Index.Visible, true)
	click(alice.PlayerGui.Hud.Shade)
	equal(alice.PlayerGui.Hud.Index.Visible, false)
end)

test("settings are remembered on the server", function()
	local music = game:GetService("SoundService").music
	equal(music.Volume, 1)
	click(alice.PlayerGui.Hud:FindFirstChild("OpenSettings", true))
	local button = alice.PlayerGui.Hud.Settings.Body:FindFirstChildWhichIsA("TextButton", true)
	click(button)
	equal(music.Volume, 0)
	equal(profileOf(alice).settings.music, false)
	click(button)
	equal(profileOf(alice).settings.music, true)
	click(alice.PlayerGui.Hud.Shade)
end)

local function arrowTarget()
	local arrow = game.Workspace:FindFirstChild("GuideArrow")
	return arrow and arrow.WorldPivot.Position
end

test("the arrow leads a newcomer to an egg and back home", function()
	advance(1)
	local target = arrowTarget()
	assert(target and Layout.zoneAt(target.Z) == 1, "no arrow over an egg in the first zone")
	grab(alice, 1)
	advance(1)
	local home = arrowTarget()
	equal(Layout.isInPlot(1, home.X, home.Z), true)
	server.require(serverScript.Services.Carry).takeEggs(alice)
end)

test("the daily gift is paid once and the window shows it", function()
	local action = game.ReplicatedStorage.Remotes.Action
	local hud = alice.PlayerGui.Hud
	click(hud:FindFirstChild("OpenDaily", true))
	local claim = hud.Daily:FindFirstChild("ClaimGift", true)
	local before = profileOf(alice).cash
	click(claim)
	advance(0.5)
	equal(profileOf(alice).cash, before + Config.Gifts[1].minimum)
	action:FireServer("claimGift")
	equal(profileOf(alice).cash, before + Config.Gifts[1].minimum, "claimed twice")
	local quests = 0
	for _, child in hud.Daily.Body:GetChildren() do
		quests += if child.Name == "Quest" then 1 else 0
	end
	equal(quests, Config.QuestsPerDay)
	click(hud.Shade)
	setCash(alice, before)
end)

test("quests count what players do and pay out once", function()
	local Daily = server.require(serverScript.Services.Daily)
	local session = PlayerData.get(alice)
	equal(#profileOf(alice).quests.list, Config.QuestsPerDay)
	local id = profileOf(alice).quests.list[1].id
	local action = game.ReplicatedStorage.Remotes.Action
	advance(1.1)
	local before = profileOf(alice).cash
	action:FireServer("claimQuest", id)
	action:FireServer("claimQuest", { id })
	equal(profileOf(alice).cash, before, "paid too early")
	Daily.track(alice, id, 1000)
	action:FireServer("claimQuest", id)
	local paid = profileOf(alice).cash
	equal(paid, before + Config.QuestReward.minimum)
	action:FireServer("claimQuest", id)
	equal(profileOf(alice).cash, paid, "paid twice")
	setCash(alice, before)
	equal(session.profile.quests.list[1].claimed, true)
end)

test("grabbing an egg fills the backpack and makes noise", function()
	local before = world:GetAttribute("Meter")
	grab(alice, 1)
	equal(alice:GetAttribute("EggsCarried"), 1)
	assert(world:GetAttribute("Meter") > before)
	assert(alice.Character:FindFirstChild("Egg"), "egg is not visible on the player")
	grab(alice, 1)
	equal(alice:GetAttribute("EggsCarried"), 1, "over capacity")
end)

test("teleporting home with an egg is no faster than walking", function()
	server.require(serverScript.Services.Carry).takeEggs(alice)
	grab(alice, 6)
	goHome(alice)
	advance(0.5)
	equal(alice:GetAttribute("EggsCarried"), 1)
	equal(#profileOf(alice).pets, 0)
	server.require(serverScript.Services.Carry).takeEggs(alice)
end)

test("a delivered egg hatches, earns and pays out on the pad", function()
	grab(alice, 1)
	Harness.moveTo(alice, 0, 20)
	advance(8)
	goHome(alice)
	advance(0.5)
	equal(#profileOf(alice).pets, 1)
	assert(profileOf(alice).pets[1].hatchAt)
	advance(Config.Zones[1].hatchSeconds + 5)
	equal(profileOf(alice).pets[1].hatchAt, nil)
	assert(profileOf(alice).pending > 0)
	goHome(alice, Layout.CollectPad)
	advance(0.5)
	assert(profileOf(alice).cash > 0, "nothing collected")
	advance(3)
end)

test("a golden egg appears for everyone and hatches golden", function()
	Harness.idle(Config.GoldenEggEvery - Config.GoldenEggEvery % 60)
	local golden
	assert(Harness.advanceUntil(Config.GoldenEggEvery + 5, function()
		for _, nest in Eggs.nests() do
			if nest.mutation then
				golden = nest
			end
		end
		return golden ~= nil
	end), "no golden egg")
	equal(golden.zone, 1, "nobody here can reach other zones")
	assert(golden.model:FindFirstChild("Beacon"))
	assert(sawNotice("GOLDEN EGG"))
	waitForPhase("Sleep")
	Harness.moveTo(alice, golden.position.X, golden.position.Z)
	press(golden.model:FindFirstChild("ProximityPrompt", true), alice)
	equal(golden.mutation, nil)
	Harness.moveTo(alice, 0, 20)
	advance(8)
	goHome(alice)
	advance(Config.Zones[1].hatchSeconds + 3)
	local pets = profileOf(alice).pets
	local last = pets[#pets]
	equal(last.mutation, "golden")
	equal(last.hatchAt, nil)
	PlayerData.set(PlayerData.get(alice), Profile.removePet(profileOf(alice), last.id))
	Plots.render(alice)
	advance(1)
end)

test("the fusion window turns three dragons into one", function()
	local before = profileOf(alice)
	give(alice, "mossling", "mossling", "mossling")
	advance(0.5)
	local hud = alice.PlayerGui.Hud
	click(hud:FindFirstChild("OpenFusion", true))
	local row = hud.Fusion.Body:FindFirstChild("Fusion")
	assert(row, "no row for the group")
	click(row:FindFirstChildWhichIsA("TextButton", true))
	advance(0.5)
	local pets = profileOf(alice).pets
	equal(#pets, #before.pets + 1)
	equal(pets[#pets].mutation, "golden")
	game.ReplicatedStorage.Remotes.Action:FireServer("fuse", { species = "mossling" })
	game.ReplicatedStorage.Remotes.Action:FireServer("fuse", { species = 5, mutation = {} })
	game.ReplicatedStorage.Remotes.Action:FireServer("fuse", "mossling")
	equal(#profileOf(alice).pets, #before.pets + 1)
	PlayerData.set(PlayerData.get(alice), before)
	Plots.render(alice)
	click(hud.Shade)
	advance(8)
end)

test("codes can be typed in once", function()
	local body = alice.PlayerGui.Hud.Settings.Body
	local box = body.Code:FindFirstChildOfClass("TextBox")
	local button = body.Code:FindFirstChildOfClass("TextButton")
	local before = profileOf(alice).cash
	box.Text = " release "
	click(button)
	local paid = profileOf(alice).cash
	assert(paid >= before + 150, "code was not paid")
	box.Text = "RELEASE"
	click(button)
	box.Text = "nonsense"
	click(button)
	equal(profileOf(alice).cash, paid)
	assert(sawNotice("already used"))
	assert(sawNotice("does not exist"))
	setCash(alice, before)
end)

test("the best dragon follows its owner", function()
	local best = profileOf(alice).pets[1]
	equal(alice:GetAttribute("Companion"), `{best.species}/{best.mutation or ""}`)
	local folder = game.Workspace.Companions
	equal(#folder:GetChildren(), 1)
	goHome(alice)
	advance(2)
	local position = alice.Character.HumanoidRootPart.Position
	assert((folder:GetChildren()[1].Body.CFrame.Position - position).Magnitude < 8, "left behind")
end)

test("rainbow dragons change their color", function()
	local before = profileOf(alice)
	PlayerData.set(PlayerData.get(alice), Profile.addPet(before, { id = 0, species = "magmaw", mutation = "rainbow" }, {}))
	Plots.render(alice)
	advance(1)
	local body = game.Workspace.Companions:GetChildren()[1].Body
	local first = body.Color
	advance(1)
	assert(body.Color ~= first, "the color stands still")
	PlayerData.set(PlayerData.get(alice), before)
	Plots.render(alice)
	advance(1)
end)

test("the leaderboard shows the best earners", function()
	Harness.stores.TopIncome_v1["99"] = 5000
	Harness.idle(121)
	local labels = game.Workspace.Map:FindFirstChild("Leaderboard", true)
	local first = labels:FindFirstChild("Place1", true).Text
	local second = labels:FindFirstChild("Place2", true).Text
	local value = labels:FindFirstChild("Value1", true).Text
	assert(string.find(first, "User99", 1, true) and value == "$5.00K/s", first .. value)
	assert(string.find(second, "User1", 1, true), second)
	Harness.advanceUntil(60, function()
		return world:GetAttribute("Phase") == "Sleep"
	end)
end)

test("tapping an egg makes it hatch sooner, but only for its owner and from nearby", function()
	local session = PlayerData.get(alice)
	local pet = { id = 0, species = "cinderpup", hatchAt = Harness.time() + 30 }
	PlayerData.set(session, (Profile.addPet(session.profile, pet, {})))
	Plots.render(alice)
	advance(0.5)
	local id = profileOf(alice).pets[2].id
	local function hatchAt()
		return Profile.findPet(profileOf(alice), id).hatchAt
	end
	local start = hatchAt()
	Plots.crack(bob, id)
	equal(hatchAt(), start, "stranger")
	Harness.moveTo(alice, 0, -100)
	Plots.crack(alice, id)
	equal(hatchAt(), start, "too far away")
	goHome(alice)
	local egg = petModel(alice, 2)
	assert(egg.Crack1, "egg has no cracks")
	Harness.signal(egg:FindFirstChild("ClickDetector", true), "MouseClick"):Fire(alice)
	assert(hatchAt() < start, "tap did nothing")
	equal(egg:FindFirstChild("PetLabel", true):GetAttribute("HatchAt"), hatchAt())
	for _ = 1, 100 do
		advance(0.15)
		if not Profile.findPet(profileOf(alice), id).hatchAt then
			break
		end
		Harness.signal(egg:FindFirstChild("ClickDetector", true), "MouseClick"):Fire(alice)
	end
	equal(hatchAt(), nil, "never hatched")
	PlayerData.set(session, Profile.removePet(profileOf(alice), id))
	Plots.render(alice)
end)

test("stroking a dragon squeaks and changes nothing", function()
	local before = profileOf(alice).pets
	Harness.signal(petModel(alice, 1):FindFirstChild("ClickDetector", true), "MouseClick"):Fire(alice)
	equal(profileOf(alice).pets, before)
end)

test("a swing with the hammer in hand still cracks your egg", function()
	local session = PlayerData.get(alice)
	local pet = { id = 0, species = "cinderpup", hatchAt = Harness.time() + 30 }
	PlayerData.set(session, (Profile.addPet(session.profile, pet, {})))
	Plots.render(alice)
	advance(0.5)
	local egg = petModel(alice, 2)
	local id = egg:GetAttribute("PetId")
	local before = Profile.findPet(profileOf(alice), id).hatchAt
	local hammer = alice.Backpack["Bonk Hammer"]
	hammer.Parent = alice.Character
	Harness.signal(alice, "CharacterAdded"):Fire(alice.Character)
	Harness.mouse = { Target = egg.Anchor }
	Harness.signal(hammer, "Activated"):Fire()
	assert(Profile.findPet(profileOf(alice), id).hatchAt < before, "swing did nothing")
	Harness.mouse = {}
	hammer.Parent = alice.Backpack
	PlayerData.set(session, Profile.removePet(profileOf(alice), id))
	Plots.render(alice)
	advance(0.5)
end)

test("the hatch show plays for a new dragon and gets out of the way", function()
	local show = alice.PlayerGui.HatchShow
	Harness.advanceUntil(20, function()
		return not show.Enabled
	end)
	local hatch = { petId = 1, species = "glintscale", mutation = "golden", isNew = true }
	game.ReplicatedStorage.Remotes.Hatch:FireClient(alice, hatch)
	advance(0.1)
	equal(show.Enabled, true)
	local shade = show:FindFirstChildOfClass("TextButton")
	for _ = 1, 12 do
		click(shade) -- still hammering on the egg
		advance(0.1)
	end
	equal(show.Enabled, true, "frantic taps skipped the reveal")
	advance(1.5)
	click(shade)
	advance(0.2)
	equal(show.Enabled, false, "a later tap closes it")
	game.ReplicatedStorage.Remotes.Hatch:FireClient(alice, hatch)
	advance(0.5)
	Harness.moveTo(alice, 0, -50)
	advance(0.2)
	equal(show.Enabled, false, "stays up while running into the canyon")
	advance(3)
	Harness.moveTo(alice, 0, -50)
	game.ReplicatedStorage.Remotes.Hatch:FireClient(alice, hatch)
	advance(0.1)
	equal(show.Enabled, false, "covers the screen inside the canyon")
	Harness.moveTo(alice, 0, 20)
end)

test("grabbing from far away is ignored", function()
	local nest = nestIn(2)
	Harness.moveTo(alice, 0, 20)
	press(nest.model:FindFirstChild("ProximityPrompt", true), alice)
	equal(alice:GetAttribute("EggsCarried"), 0)
end)

test("a friend on the server raises the income until they leave", function()
	local alone = PlayerData.multiplier(PlayerData.get(alice))
	local carol = Harness.newPlayer(3, "Carol")
	Harness.friends["1-3"] = true
	Harness.join(carol)
	advance(1)
	equal(PlayerData.multiplier(PlayerData.get(alice)), alone * (1 + Config.FriendBonus))
	equal(PlayerData.get(carol).friends, 1)
	assert(sawNotice("Your friend Carol"))
	Harness.leave(carol)
	advance(1)
	equal(PlayerData.multiplier(PlayerData.get(alice)), alone)
end)

test("fire burns the open canyon but not shelters or the hub", function()
	Harness.join(bob)
	advance(1)
	-- Give Bob the quest, whatever today's three are.
	local quests = { day = profileOf(bob).quests.day, list = { { id = "hide", progress = 0, claimed = false } } }
	local changed = table.clone(profileOf(bob))
	changed.quests = quests
	PlayerData.set(PlayerData.get(bob), changed)
	local function countedHides()
		return profileOf(bob).quests.list[1].progress
	end
	waitForPhase("Stir")
	local shelter = Layout.alcoves()[1]
	Harness.moveTo(bob, shelter.side * (Layout.HalfWidth + 9), shelter.z)
	grab(alice, 1)
	advance(0.6)
	local escape = arrowTarget()
	assert(escape and (escape.Z > 0 or Layout.isSheltered(escape.X, escape.Z)), "no arrow to safety")
	waitForPhase("Rest")
	equal(Harness.isAlive(alice), false)
	equal(alice:GetAttribute("EggsCarried"), 0)
	equal(Harness.isAlive(bob), true)
	equal(countedHides(), 1, "hiding counts once per fire")
	advance(5)
	equal(Harness.isAlive(alice), true, "respawned")
	equal(alice.Character.Humanoid.WalkSpeed, Config.BaseWalkSpeed)
end)

test("hot zones hurt without a suit and are fine with one", function()
	waitForPhase("Sleep")
	Harness.moveTo(alice, 0, -Layout.ZoneLength - 10)
	advance(2)
	assert(alice.Character.Humanoid.Health < 100)
	equal(alice:GetAttribute("Overheating"), true)
	setCash(alice, 1000)
	game.ReplicatedStorage.Remotes.Action:FireServer("upgrade", "suit")
	equal(profileOf(alice).upgrades.suit, 1)
	local health = alice.Character.Humanoid.Health
	advance(2)
	equal(alice.Character.Humanoid.Health, health)
end)

test("the sleeping dragon strikes, and a fire shield saves one life", function()
	local Attacks = server.require(serverScript.Services.Attacks)
	waitForPhase("Sleep")
	alice.Character.Humanoid.Health = 100
	Harness.moveTo(alice, 0, -60)
	setCash(alice, 1000)
	local cash, action = profileOf(alice).cash, game.ReplicatedStorage.Remotes.Action
	action:FireServer("buyItem", "shield")
	equal(profileOf(alice).items.shield, 1)
	assert(profileOf(alice).cash < cash)
	Attacks.launch("slam", 0, -60)
	advance(1)
	assert(game.Workspace:FindFirstChild("Strike"), "the attack is not shown")
	equal(profileOf(alice).items.shield, 1, "too early")
	advance(2)
	equal(profileOf(alice).items.shield, nil)
	equal(Harness.isAlive(alice), true)
	assert(sawNotice("Your Fire Shield saved you"))
	equal(game.Workspace:FindFirstChild("Strike"), nil, "the mark stays behind")
	advance(3)
	Attacks.launch("meteor", 0, -60)
	advance(3)
	equal(Harness.isAlive(alice), false)
	assert(sawNotice("Hit by a meteor"))
	advance(5)
	equal(Harness.isAlive(alice), true)
end)

test("attacks come by themselves, but not into shelters", function()
	Config.AttackSecondsCalm, Config.AttackSecondsRestless = attackPause, 3.5
	local shelter = Layout.alcoves()[1]
	waitForPhase("Sleep")
	Harness.moveTo(alice, shelter.side * (Layout.HalfWidth + 9), shelter.z)
	advance(20)
	equal(Harness.isAlive(alice), true)
	waitForPhase("Rest")
	waitForPhase("Sleep")
	Harness.moveTo(alice, 0, -60)
	assert(Harness.advanceUntil(20, function()
		return not Harness.isAlive(alice)
	end), "stood still and nothing happened")
	Config.AttackSecondsCalm, Config.AttackSecondsRestless = 1e9, 1e9
	advance(5)
end)

test("potions, warmers, feathers and trails do what they say", function()
	local action = game.ReplicatedStorage.Remotes.Action
	waitForPhase("Sleep")
	setCash(alice, 1e6)
	for _, id in { "dash", "quiet", "warmer", "feather" } do
		action:FireServer("buyItem", id)
	end
	advance(1.1)
	action:FireServer("useItem", "dash")
	local fast = alice.Character.Humanoid.WalkSpeed
	assert(fast > Config.BaseWalkSpeed * 1.3, "no faster")
	assert(alice:GetAttribute("Boost_dash"), "no timer")
	action:FireServer("useItem", "dash")
	equal(profileOf(alice).items.dash, nil)
	action:FireServer("useItem", "quiet")
	grab(alice, 1)
	equal(alice:GetAttribute("EggsCarried"), 1)
	action:FireServer("useItem", "feather")
	advance(0.5)
	equal(alice:GetAttribute("EggsCarried"), 1, "the egg came along")
	goHome(alice)
	equal(alice:GetAttribute("EggsCarried"), 0)
	action:FireServer("useItem", "warmer")
	advance(1.2)
	for _, pet in profileOf(alice).pets do
		equal(pet.hatchAt, nil)
	end
	action:FireServer("trail", "leaf")
	assert(alice.Character.HumanoidRootPart:FindFirstChild("ShopTrail"))
	action:FireServer("trail", "leaf")
	equal(alice.Character.HumanoidRootPart:FindFirstChild("ShopTrail"), nil)
	action:FireServer("trail", "vip")
	equal(profileOf(alice).trail, "")
	advance(46)
	assert(alice.Character.Humanoid.WalkSpeed < fast)
	equal(alice:GetAttribute("Boost_dash"), nil)
	action:FireServer("buyItem", { "dash" })
	action:FireServer("useItem", "nonsense")
	setCash(alice, 0)
end)

test("hostile remote calls do nothing", function()
	local before = profileOf(alice)
	local action = game.ReplicatedStorage.Remotes.Action
	action:FireServer()
	action:FireServer("upgrade")
	action:FireServer("upgrade", { "speed" })
	action:FireServer("upgrade", "__index")
	action:FireServer(42, {})
	equal(profileOf(alice), before)
	advance(1.1)
	setCash(alice, 1e12)
	for _ = 1, 40 do
		action:FireServer("upgrade", "speed")
	end
	assert(profileOf(alice).upgrades.speed <= 10, "rate limit is not working")
	advance(1.1)
end)

test("small bases are protected, bigger ones can be robbed", function()
	goHome(bob, { x = 0, z = -13 })
	give(bob, "cinderpup")
	stealFirst(alice, bob)
	equal(alice:GetAttribute("IsThief"), false)
	assert(sawNotice("New players are protected"))
	give(bob, "pebblefang", "toastwing")
	stealFirst(alice, bob)
	equal(alice:GetAttribute("IsThief"), true)
	advance(0.1)
	equal(select(2, petModel(bob)), 3, "marker stays on the pedestal")
end)

test("a bonk sends the stolen dragon home", function()
	local target = alice.Character.HumanoidRootPart.Position
	Harness.moveTo(bob, target.X + 60, target.Z)
	local hammer = bob.Backpack["Bonk Hammer"]
	Harness.signal(hammer, "Activated"):Fire()
	equal(alice:GetAttribute("IsThief"), true, "out of range")
	advance(1)
	Harness.moveTo(bob, target.X + 5, target.Z)
	Harness.signal(hammer, "Activated"):Fire()
	equal(alice:GetAttribute("IsThief"), false)
	equal(#profileOf(bob).pets, 3)
	local model = petModel(bob, 3)
	assert(model:FindFirstChild("StealPrompt", true), "pedestal was not restored")
end)

test("the owner cannot sell a dragon that is being stolen", function()
	stealFirst(alice, bob)
	equal(alice:GetAttribute("IsThief"), true)
	local id = server.require(serverScript.Services.Carry).theft(alice).petId
	Plots.sell(bob, bob, id)
	equal(#profileOf(bob).pets, 3)
end)

test("bringing it home moves the dragon exactly once", function()
	local before = #profileOf(alice).pets
	advance(4)
	goHome(alice)
	advance(1)
	equal(#profileOf(alice).pets, before + 1)
	equal(#profileOf(bob).pets, 2)
	equal(alice:GetAttribute("IsThief"), false)
end)

test("a thief who teleports has to wait, one who hides loses the dragon", function()
	give(bob, "glintscale")
	goHome(bob, { x = 0, z = -13 })
	stealFirst(alice, bob)
	Harness.moveTo(alice, 0, 600)
	advance(0.3)
	equal(alice:GetAttribute("IsThief"), true)
	Harness.idle(Config.TheftSeconds + 1)
	equal(alice:GetAttribute("IsThief"), false)
	equal(#profileOf(bob).pets, 3)
	local theft = { from = { x = 0, z = 0 }, to = { x = 200, z = 0 } }
	equal(Layout.isReachable(theft.from, theft.to, 0.2, 18), false)
	equal(Layout.isReachable(theft.from, theft.to, 200 / 18, 18), true)
end)

test("a shield blocks thieves", function()
	goHome(bob, Layout.ShieldPad)
	advance(0.5)
	stealFirst(alice, bob)
	equal(alice:GetAttribute("IsThief"), false)
	assert(sawNotice("This base is shielded"))
	goHome(bob, { x = 0, z = -13 })
	Harness.idle(Config.ShieldSeconds + 1)
	stealFirst(alice, bob)
	equal(alice:GetAttribute("IsThief"), true)
end)

test("when the owner leaves mid-theft they keep the dragon", function()
	Harness.leave(bob)
	advance(1)
	equal(alice:GetAttribute("IsThief"), false)
	local saved = serde.decode("json", Harness.stores.Profiles_v1.player_2)
	equal(#saved.profile.pets, 3)
	equal(saved.lock, nil)
end)

test("selling pays only the owner", function()
	local pets = #profileOf(alice).pets
	local cash = profileOf(alice).cash
	local prompt = petModel(alice, 1):FindFirstChild("SellPrompt", true)
	press(prompt, alice)
	equal(#profileOf(alice).pets, pets - 1)
	assert(profileOf(alice).cash > cash)
end)

test("progress survives leaving and dragons work offline", function()
	give(alice, "magmaw")
	local before = profileOf(alice)
	Harness.leave(alice)
	Harness.idle(600)
	alice = Harness.newPlayer(1, "Alice")
	Harness.localPlayer = nil
	Harness.join(alice)
	advance(1)
	local after = profileOf(alice)
	equal(after.cash, before.cash)
	equal(#after.pets, #before.pets)
	equal(after.upgrades.suit, 1)
	assert(after.pending > before.pending)
	assert(sawNotice("Welcome back"))
end)

test("rebirth works through the remote", function()
	setCash(alice, Config.RebirthBaseCost)
	Harness.signal(game.ReplicatedStorage.Remotes.Action, "OnServerEvent"):Fire(alice, "rebirth")
	equal(profileOf(alice).rebirths, 1)
	equal(profileOf(alice).cash, 0)
	local plot = game.Workspace.Map["Plot" .. alice:GetAttribute("PlotIndex")]
	assert(string.find(plot.Sign:FindFirstChildWhichIsA("TextLabel", true).Text, "🔥1", 1, true), "the sign does not show it")
	assert(plot.FencePost.Color ~= game.Workspace.Map.Plot8.FencePost.Color, "the fence looks the same")
end)

test("a purchase pays out once, even when saving fails at first", function()
	local process = game:GetService("MarketplaceService").ProcessReceipt
	local receipt = { PlayerId = 1, ProductId = 77, PurchaseId = "abc" }
	local answer
	Harness.storeFails = true
	Harness.spawn(function()
		answer = process(receipt)
	end)
	advance(10)
	equal(answer, Harness.roblox.Enum.ProductPurchaseDecision.NotProcessedYet)
	local cash = profileOf(alice).cash
	assert(cash >= 1000)
	Harness.storeFails = false
	Harness.spawn(function()
		answer = process(receipt)
	end)
	equal(answer, Harness.roblox.Enum.ProductPurchaseDecision.PurchaseGranted)
	equal(profileOf(alice).cash, cash)
	Harness.spawn(function()
		process({ PlayerId = 1, ProductId = 78, PurchaseId = "def" })
	end)
	equal(profileOf(alice).items.shield, 5)
	receipt.ProductId = 0
	equal(process(receipt), Harness.roblox.Enum.ProductPurchaseDecision.NotProcessedYet)
end)

test("a faked pass purchase is ignored, a real one counts", function()
	local finished = Harness.signal(game:GetService("MarketplaceService"), "PromptGamePassPurchaseFinished")
	finished:Fire(alice, 88, true)
	advance(60)
	equal(PlayerData.get(alice).passes.doubleCash, nil)
	Harness.ownedPasses[88] = true
	finished:Fire(alice, 88, true)
	equal(PlayerData.get(alice).passes.doubleCash, true)
end)

test("every pass does what it promises", function()
	local session = PlayerData.get(alice)
	local speed, factor = alice.Character.Humanoid.WalkSpeed, PlayerData.multiplier(session)
	local owned = { vip = 91, autoCollect = 92, swiftFeet = 93, phoenix = 94, silentSteps = 95 }
	local finished = Harness.signal(game:GetService("MarketplaceService"), "PromptGamePassPurchaseFinished")
	for key, id in owned do
		Monetization.Passes[key].id = id
		Harness.ownedPasses[id] = true
		finished:Fire(alice, id, true)
		equal(session.passes[key], true, key)
	end
	equal(PlayerData.multiplier(session), factor * 1.25)
	assert(alice.Character.Humanoid.WalkSpeed > speed * 1.19)
	equal(server.require(serverScript.Services.Boosts).noiseFactor(session), 0.5)
	advance(2.2)
	assert(profileOf(alice).pending < 1, "auto collect leaves nothing on the pad")
	Harness.signal(game.ReplicatedStorage.Remotes.Action, "OnServerEvent"):Fire(alice, "trail", "vip")
	equal(profileOf(alice).trail, "vip")
	local plot = game.Workspace.Map["Plot" .. alice:GetAttribute("PlotIndex")]
	assert(string.find(plot.Sign:FindFirstChildWhichIsA("TextLabel", true).Text, "👑", 1, true))
	-- The heart saves once, then the shields from the pack are used, one per hit.
	local Danger = server.require(serverScript.Services.Danger)
	for hit, left in { 5, 4 } do
		Danger.strike(alice, "ouch")
		equal(profileOf(alice).items.shield, left, `shields after hit {hit}`)
		equal(Harness.isAlive(alice), true)
		advance(3)
	end
end)

test("eggs and dragons stand where their owner puts them", function()
	local index = alice:GetAttribute("PlotIndex")
	give(alice, "cinderpup")
	local pets = profileOf(alice).pets
	local id = pets[#pets].id
	goHome(alice, { x = 0, z = 0 })
	local function move(offset)
		local world = Layout.plotToWorld(index, offset)
		Harness.signal(game.ReplicatedStorage.Remotes.Action, "OnServerEvent"):Fire(alice, "place", { x = world.x, z = world.z, petId = id })
		return Profile.findPet(profileOf(alice), id).spot
	end
	local spot = move({ x = 10, z = 20 })
	assert(math.abs(spot.x - 10) < 8 and math.abs(spot.z - 20) < 8, `stands at {spot.x} {spot.z}`)
	local onPad = move(Layout.CollectPad)
	assert(Layout.isPlaceable(onPad), "not on a pad")
	advance(1.1)
	local before = onPad
	local outside = Layout.plotToWorld(index % 8 + 1, { x = 0, z = 0 })
	Harness.signal(game.ReplicatedStorage.Remotes.Action, "OnServerEvent"):Fire(alice, "place", { x = outside.x, z = outside.z, petId = id })
	equal(Profile.findPet(profileOf(alice), id).spot.x, before.x, "not into another base")
	PlayerData.set(PlayerData.get(alice), Profile.removePet(profileOf(alice), id))
	Plots.render(alice)
end)

test("titles are earned, give a bonus and the staff ones are for the owner only", function()
	local Titles = server.require(serverScript.Services.TitleService)
	local session = PlayerData.get(alice)
	local function ids()
		local found = {}
		for _, entry in Titles.listFor(session) do
			found[entry.id] = entry
		end
		return found
	end
	equal(ids().owner, nil)
	equal(ids().newbie.unlocked, true)
	equal(ids().reborn.unlocked, profileOf(alice).rebirths >= 1)
	local action = game.ReplicatedStorage.Remotes.Action
	advance(1.1)
	Harness.signal(action, "OnServerEvent"):Fire(alice, "title", "owner")
	assert(profileOf(alice).title ~= "owner", "a stranger took the owner title")
	PlayerData.set(session, Profile.count(profileOf(alice), "delivered", 100))
	local speed = alice.Character.Humanoid.WalkSpeed
	Harness.signal(action, "OnServerEvent"):Fire(alice, "title", "runner")
	equal(profileOf(alice).title, "runner")
	assert(alice.Character.Humanoid.WalkSpeed > speed, "no faster")
	Harness.signal(action, "OnServerEvent"):Fire(alice, "title", "")
	local StaffTitles = server.require(serverScript.StaffTitles)
	local real = StaffTitles.OwnerId
	StaffTitles.OwnerId = alice.UserId
	equal(ids().owner.unlocked, true)
	equal(ids().tester.unlocked, true)
	StaffTitles.OwnerId = real
end)

test("a donation is counted once and lands on the donor board", function()
	local Shop = server.require(serverScript.Services.Shop)
	local donation = Monetization.Donations[2]
	local receipt = { PlayerId = alice.UserId, ProductId = donation.id, PurchaseId = "gift-1", CurrencySpent = donation.price }
	local before = profileOf(alice).donated
	equal(Shop.processReceipt(receipt), Harness.roblox.Enum.ProductPurchaseDecision.PurchaseGranted)
	equal(Shop.processReceipt(receipt), Harness.roblox.Enum.ProductPurchaseDecision.PurchaseGranted)
	equal(profileOf(alice).donated, before + donation.price)
	advance(1)
	equal(Harness.stores.TopDonors_v1[tostring(alice.UserId)], before + donation.price)
end)

test("a save that is open on another server is not touched", function()
	local other = { profile = { cash = 5 }, lock = { server = "server-B", time = 2e9 } }
	Harness.stores.Profiles_v1.player_3 = serde.encode("json", other)
	local carol = Harness.newPlayer(3, "Carol")
	Harness.join(carol)
	advance(60)
	assert(Harness.kickReason(carol), "should have been turned away")
	equal(serde.decode("json", Harness.stores.Profiles_v1.player_3).lock.server, "server-B")
end)

test("the blood moon starts by itself", function()
	assert(Harness.advanceUntil(Config.BloodMoonEvery + 5, function()
		return world:GetAttribute("BloodMoonUntil") > 0
	end))
end)

test("shutting down saves everyone and frees the locks", function()
	-- Dave's save is already running when the shutdown begins.
	local dave = Harness.newPlayer(4, "Dave")
	Harness.join(dave)
	advance(1)
	Harness.storeDelay = 2
	Harness.leave(dave)
	local closed = false
	Harness.spawn(function()
		Harness.close()
		closed = true
	end)
	advance(1)
	equal(closed, false, "closed while saves were running")
	advance(3)
	equal(closed, true)
	equal(serde.decode("json", Harness.stores.Profiles_v1.player_4).lock, nil)
	equal(serde.decode("json", Harness.stores.Profiles_v1.player_1).lock, nil)
end)

if #Harness.errors > 0 then
	print(`\n{#Harness.errors} script errors, first one:\n{Harness.errors[1]}`)
end
for _, warning in Harness.warnings do
	print("warn: " .. warning)
end
process.exit(if Harness.finish() and #Harness.errors == 0 then 0 else 1)
