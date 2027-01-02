-- A long run: a bot plays past wave 100, buys, skips, picks perks, dies, and sends the server junk.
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

local V = Harness.roblox.Vector3
local function state() return sent("state") end
local function wave() return sent("wave") end

local function shoot(count)
	local list = Zombies.list()
	for i = 1, math.min(count, #list) do
		local zombie = list[i]
		if zombie then
			Harness.moveTo(alice, 0, 22)
			zombie.x, zombie.z, zombie.health = 0, -5, 1
			advance(0.4)
			send("fire", { weapon = state().current, direction = V.new(0, 0, -1), hits = { { id = zombie.id, head = i % 2 == 0 } } })
		end
	end
end

local junk = { nil, true, -1, 0, 1e18, 0 / 0, "", "x", {}, { weapon = 5 }, { weapon = "pistol", direction = "no", hits = 3 }, { weapon = "pistol", direction = V.new(0, 0, 0), hits = { 1, 2 } }, { id = {}, tier = "x" }, V.new(1, 1, 1) }
local names = { "fire", "reload", "switch", "buy", "upgrade", "perk", "ready", "gear", "revive", "giveup", "light", "claim", "metabuy", "daily", "robux", "difficulty", "size", "start", "lobby", "nonsense" }

test("start a solo run", function()
	server.start(serverScript)
	Harness.join(alice)
	client.start(game.StarterPlayer.StarterPlayerScripts.Client)
	advance(1)
	Zombies = server.require(serverScript.Zombies)
	Harness.moveTo(alice, -36, -30)
	advance(1)
	send("size", 1)
	send("start")
	advance(2)
	equal(game.Workspace:GetAttribute("Mode"), "match", "mode")
end)

test("junk from the client never breaks the server", function()
	for _, phase in { "intermission", "wave" } do
		for _, name in names do
			if name ~= "lobby" and name ~= "giveup" and not (phase == "intermission" and name == "ready") then
				for i = 1, #junk + 1 do
					send(name, junk[i])
				end
			end
		end
		advance(2)
		send("ready")
		advance(3)
	end
	equal(Harness.errors[1], nil, "first error")
end)

local reached = 0
test("a bot gets past wave 100", function()
	local buys = { "smg", "shotgun", "rifle", "magnum", "lmg", "sniper", "autoshotgun", "ammo", "medkit", "armor", "turret", "mine" }
	local rounds = 0
	while rounds < 400 and wave().wave < 104 do
		rounds += 1
		local info = wave()
		assert(info.phase ~= "over", "died at wave " .. info.wave)
		if info.phase == "intermission" then
			send("buy", buys[rounds % #buys + 1])
			send("upgrade", { weapon = state().current, stat = "damage" })
			local offer = sent("perks")
			if offer then
				send("perk", offer[1])
			end
			send("ready")
			advance(1)
		else
			shoot(2)
			send("gear", ({ "frost", "heal", "strike" })[rounds % 3 + 1])
			if rounds % 4 == 0 then
				advance(2)
				send("ready") -- skip on top of the running wave
			end
			for _ = 1, 160 do
				Zombies.clear()
				advance(0.5)
				if wave().phase ~= "wave" then
					break
				end
			end
		end
		reached = math.max(reached, wave().wave)
		equal(Harness.errors[1], nil, "error at wave " .. reached)
	end
	assert(reached >= 101, "only reached wave " .. reached)
	assert(state().cash >= 0, "money went negative")
	print("      reached wave " .. reached .. ", cash " .. state().cash)
end)

test("dying ends the run and a new one can begin", function()
	if wave().phase == "intermission" then
		send("ready")
		advance(2)
	end
	send("giveup")
	local root = alice.Character.HumanoidRootPart
	for _ = 1, 600 do
		if wave().phase == "over" then
			break
		end
		local zombie = Zombies.list()[1]
		if zombie then
			zombie.x, zombie.z = root.Position.X, root.Position.Z
		end
		send("giveup")
		advance(0.5)
	end
	equal(wave().phase, "over", "run ended")
	assert(sent("over").waves >= 100, "waves counted: " .. sent("over").waves)
	advance(60)
	equal(Harness.errors[1], nil, "first error")
end)

test("no script errors or warnings", function()
	equal(Harness.errors[1], nil, "first error")
	equal(Harness.warnings[1], nil, "first warning")
end)

process.exit(if Harness.finish() then 0 else 1)
