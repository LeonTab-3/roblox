-- Runs the real server and client scripts with a fake player: lobby, squad, waves, death.
local Harness = require("./harness")
local process = require("@lune/process")

local test, equal, advance = Harness.test, Harness.equal, Harness.advance
Harness.isStudio = true -- the squad then plays on this server instead of teleporting
local game = Harness.open(process.args[1])
local shared = game.ReplicatedStorage.Shared
local serverScript = game.ServerScriptService.Server
local server, client = Harness.newContext(), Harness.newContext()
local Config = server.require(shared.Config)
local Rules = server.require(shared.Rules)

local alice = Harness.newPlayer(1, "Alice")
Harness.localPlayer = alice
game:GetService("Players").LocalPlayer = alice

local function sent(name)
	for i = #Harness.remoteLog, 1, -1 do
		local entry = Harness.remoteLog[i]
		if entry.remote == "Event" and entry.args[1] == name then
			return entry.args[2]
		end
	end
	return nil
end

local function send(name, data)
	Harness.signal(game.ReplicatedStorage.Remotes.Action, "OnServerEvent"):Fire(alice, name, data)
end

local Zombies

test("server and client start in the lobby", function()
	server.start(serverScript)
	Harness.join(alice)
	client.start(game.StarterPlayer.StarterPlayerScripts.Client)
	advance(1)
	equal(game.Workspace:GetAttribute("Mode"), "lobby", "mode")
	assert(alice.Character, "no character")
	assert(sent("meta"), "no progress sent")
	Zombies = server.require(serverScript.Zombies)
end)

test("standing on a pad makes a squad that can start", function()
	Harness.moveTo(alice, -36, -30)
	advance(1)
	local squad = sent("squad")
	equal(squad.host, true, "host")
	send("difficulty", 2)
	send("size", 1)
	advance(1)
	equal(sent("squad").difficulty, 2, "difficulty")
	send("start")
	advance(1)
	equal(game.Workspace:GetAttribute("Mode"), "match", "mode")
	equal(sent("match").difficulty, 2, "difficulty in the match")
	equal(sent("state").current, "pistol", "start weapon")
end)

test("waves start and zombies arrive", function()
	send("ready")
	advance(5)
	equal(sent("wave").phase, "wave", "phase")
	assert(Zombies.count() > 0, "no zombies")
end)

local function shootEverything()
	local root = alice.Character.HumanoidRootPart
	local zombie = Zombies.list()[1]
	if not zombie then
		advance(0.5)
		return
	end
	-- stand next to it, clear of cover, and aim at it
	Harness.moveTo(alice, zombie.x, zombie.z + 6)
	send("fire", { weapon = sent("state").current, direction = Harness.roblox.Vector3.new(0, 0, -1), hits = { { id = zombie.id, head = true } } })
	if sent("state").weapons[sent("state").current].mag == 0 then
		send("reload")
		advance(2)
	end
	advance(0.25)
	return root
end

test("shooting kills, pays and finishes a wave", function()
	local before = sent("state").cash
	local cleared = false
	for _ = 1, 600 do
		shootEverything()
		if sent("wave").phase == "intermission" then
			cleared = true
			break
		end
	end
	if not cleared then
		local s, w = sent("state"), sent("wave")
		print("debug", w.phase, w.wave, w.left, s.health, s.downed, s.dead, s.weapons.pistol.mag, Zombies.count(), Zombies.list()[1] and Zombies.list()[1].health)
	end
	equal(cleared, true, "wave cleared")
	assert(sent("state").cash > before, "no money")
	assert(sent("state").kills > 0, "no kills")
end)

test("the server ignores cheating shots", function()
	send("ready")
	advance(5)
	local zombie = Zombies.list()[1]
	Harness.moveTo(alice, 0, 22)
	zombie.x, zombie.z, zombie.health = 0, -90, 1e6
	advance(1)
	local health = zombie.health
	send("fire", { weapon = "rifle", direction = Harness.roblox.Vector3.new(0, 0, -1), hits = { { id = zombie.id, head = true } } })
	equal(zombie.health, health, "a gun that was never bought")
	send("fire", { weapon = "pistol", direction = Harness.roblox.Vector3.new(0, 0, 1), hits = { { id = zombie.id, head = true } } })
	equal(zombie.health, health, "shooting backwards")
	advance(1)
	send("fire", { weapon = "pistol", direction = Harness.roblox.Vector3.new(0, 1, 0), hits = { { id = zombie.id, head = true } } })
	equal(zombie.health, health, "shooting at the sky hits nothing far away")
	advance(1)
	send("fire", { weapon = "pistol", direction = Harness.roblox.Vector3.new(0 / 0, 0, 0), hits = { { id = zombie.id, head = true } } })
	equal(zombie.health, health, "a broken direction")
	send("buy", "sniper")
	equal(sent("state").weapons.sniper, nil, "buying during a wave")
end)

local function nextBreak()
	for _, difficulty in Config.Difficulties do
		difficulty.damage = 0
	end
	for _ = 1, 2000 do
		if sent("wave").phase == "intermission" then
			break
		end
		if Zombies.list()[1] then
			Zombies.list()[1].health = 1
		end
		shootEverything()
	end
	equal(sent("wave").phase, "intermission", "break")
end

local function state()
	return sent("state")
end

test("an empty magazine reloads by itself", function()
	nextBreak()
	send("ready")
	advance(5)
	Harness.moveTo(alice, 0, 22)
	local reloads = 0
	for _ = 1, 40 do
		if state().weapons.pistol.mag == 0 then
			break
		end
		send("fire", { weapon = "pistol", direction = Harness.roblox.Vector3.new(0, 0, -1), hits = {} })
		advance(0.25)
	end
	equal(state().weapons.pistol.mag, 0, "emptied")
	assert(sent("reload"), "no reload started")
	advance(2)
	equal(state().weapons.pistol.mag, 15, "full again")
end)

test("coins lie on the ground until picked up, then count", function()
	Harness.moveTo(alice, 0, 22)
	local zombie = Zombies.list()[1]
	zombie.x, zombie.z, zombie.health = 0, -5, 1
	advance(0.3)
	local before = state().cash
	send("fire", { weapon = "pistol", direction = Harness.roblox.Vector3.new(0, 0, -1), hits = { { id = zombie.id, head = false } } })
	local coin = sent("coin")
	assert(coin and coin.value > 0, "no coin")
	equal(state().cash, before, "paid before pickup")
	Harness.moveTo(alice, coin.x, coin.z)
	advance(0.3)
	equal(state().cash, before + sent("gain").amount, "paid on pickup")
	equal(sent("coinGone").id, coin.id, "coin removed")
end)

test("coins come to you on their own after a moment", function()
	local zombie = Zombies.list()[1]
	assert(zombie, "a zombie")
	Harness.moveTo(alice, 0, 22)
	zombie.x, zombie.z, zombie.health = 0, -5, 1
	advance(0.3)
	local before = state().cash
	send("fire", { weapon = "pistol", direction = Harness.roblox.Vector3.new(0, 0, -1), hits = { { id = zombie.id, head = false } } })
	equal(state().cash, before, "not at once")
	advance(1.2)
	assert(state().cash > before, "coin never arrived")
end)

test("the server sells and applies upgrades", function()
	send("upgrade", { weapon = "pistol", stat = "damage" })
	equal(state().upgrades.pistol, nil, "during a wave")
	nextBreak()
	send("upgrade", { weapon = "sniper", stat = "damage" })
	equal(state().upgrades.sniper, nil, "a gun you do not own")
	local cash = state().cash
	local price = Rules.upgradePrice("pistol", "mag", 0)
	assert(cash >= price, "test needs money")
	send("upgrade", { weapon = "pistol", stat = "mag" })
	equal(state().cash, cash - price, "price taken")
	equal(state().upgrades.pistol.mag, 1, "level")
	equal(state().weapons.pistol.mag, 18, "bigger magazine")
	send("upgrade", { weapon = "pistol", stat = "nonsense" })
	equal(state().cash, cash - price, "unknown stat costs nothing")
end)

test("skip calls the next wave at once, even on top of a running one", function()
	if sent("wave").phase == "intermission" then
		send("ready")
		equal(sent("wave").phase, "wave", "a break ends at once")
	end
	advance(3)
	local before = sent("wave")
	equal(before.phase, "wave", "a wave is running")
	send("ready")
	local after = sent("wave")
	equal(after.wave, before.wave + 1, "next wave")
	assert(after.left > before.left, "its zombies are added")
	send("ready")
	equal(sent("wave").wave, after.wave, "not twice in a row")
end)

test("beating stacked waves pays for every one of them", function()
	local last = sent("wave")
	equal(last.phase, "wave", "still fighting")
	local cash = state().cash
	for _ = 1, 400 do
		Zombies.clear()
		advance(0.5)
		if sent("wave").phase == "intermission" then
			break
		end
	end
	equal(sent("wave").phase, "intermission", "cleared")
	local one = 60 + last.wave * 6
	local two = one + 60 + (last.wave - 1) * 6
	assert(state().cash - cash >= two, "both waves paid, got " .. (state().cash - cash))
end)

test("abilities cost money, cool down and freeze", function()
	send("ready")
	advance(8)
	equal(state().upgrades.pistol.mag, 1, "still the same run")
	local zombie = Zombies.list()[1]
	assert(zombie, "a zombie to freeze")
	local root = alice.Character:FindFirstChild("HumanoidRootPart")
	zombie.x, zombie.z = root.Position.X + 12, root.Position.Z
	local cash = state().cash
	assert(cash >= 70, "test needs money")
	send("gear", "frost")
	equal(state().cash, cash - 70, "price taken")
	send("gear", "frost")
	equal(state().cash, cash - 70, "not again while cooling down")
	local x = zombie.x
	advance(1)
	equal(zombie.x, x, "frozen in place")
	send("gear", "nonsense")
	equal(state().cash, cash - 70, "unknown ability costs nothing")
end)

test("nobody can jump", function()
	local humanoid = alice.Character:FindFirstChildOfClass("Humanoid")
	equal(humanoid.JumpPower, 0, "jump power")
	equal(humanoid.JumpHeight, 0, "jump height")
end)

test("going down alone ends the run and records it", function()
	Config.Difficulties[2].damage = 1.35
	send("ready")
	advance(5)
	local hurt = false
	for _ = 1, 400 do
		local zombie = Zombies.list()[1]
		if zombie then
			Harness.moveTo(alice, zombie.x, zombie.z + 2)
		end
		advance(0.5)
		if sent("over") then
			hurt = true
			break
		end
	end
	equal(hurt, true, "game over")
	assert(sent("over").waves >= 1, "waves")
	assert(sent("meta").xp > 0, "battle pass XP")
	assert(sent("meta").tags > 0, "dog tags")
	advance(25)
	equal(sent("wave").wave, 0, "a new run")
	equal(sent("state").dead, false, "alive again")
end)

test("a long run holds up: perks, bosses, mutations, power-ups", function()
	for _, difficulty in Config.Difficulties do
		difficulty.damage = 0
	end
	local seenBoss, seenPerks = false, false
	for _ = 1, 30000 do
		if sent("wave").phase == "intermission" then
			if sent("perks") then
				seenPerks = true
				send("perk", sent("perks")[1])
			end
			send("ready")
			advance(1.2)
			continue
		end
		local zombie = Zombies.list()[1]
		if zombie then
			seenBoss = seenBoss or zombie.kind == "boss"
			zombie.health = 1 -- this test is about the flow, not about aim
			shootEverything()
		else
			advance(0.5)
		end
		if sent("wave").wave >= 16 then
			break
		end
	end
	assert(sent("wave").wave >= 16, "only reached wave " .. sent("wave").wave .. " " .. sent("wave").phase .. " left " .. sent("wave").left .. " alive " .. Zombies.count() .. " hp " .. sent("state").health .. " ammo " .. sent("state").weapons.pistol.mag)
	equal(seenBoss, true, "a boss appeared")
	equal(seenPerks, true, "perks offered")
end)

test("no script errors anywhere", function()
	equal(Harness.errors[1], nil, "first error")
	equal(Harness.warnings[1], nil, "first warning")
end)

process.exit(if Harness.finish() then 0 else 1)
