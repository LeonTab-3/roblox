-- Runs the built place inside Lune with a small fake Roblox around it: virtual time, players,
-- remotes and DataStores. Instances are real enough that a misspelled class or property errors.
-- It does not simulate physics, rendering or real networking.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

local Harness = {}
Harness.roblox = roblox
Harness.errors = {}
Harness.warnings = {}
Harness.stores = {}
Harness.isStudio = false
Harness.ownedPasses = {}
Harness.storeDelay = 0
Harness.sounds = {}
Harness.mouse = {}

local now = 0
local EPOCH = 1_800_000_000
local FRAME = 1 / 30
local FRAMES_PER_RENDER = 3 -- drawing less often than thinking keeps the tests quick
local FRAMES_PER_RENDER_IDLE = 30
local framesPerRender = FRAMES_PER_RENDER
local waiting = {}

-- Signals and per-instance extras -------------------------------------------------------------

local function newSignal()
	local signal = { handlers = {} }
	function signal:Connect(handler)
		table.insert(self.handlers, handler)
		return { Disconnect = function() end }
	end
	function signal:Fire(...)
		for _, handler in table.clone(self.handlers) do
			Harness.spawn(handler, ...)
		end
	end
	return signal
end

local extras = {}
local function extra(instance)
	extras[instance] = extras[instance] or {}
	return extras[instance]
end

function Harness.signal(instance, name)
	local bag = extra(instance)
	bag[name] = bag[name] or newSignal()
	return bag[name]
end

-- Scheduler -----------------------------------------------------------------------------------

local function resume(thread, ...)
	local ok, message = coroutine.resume(thread, ...)
	if not ok then
		table.insert(Harness.errors, tostring(message) .. "\n" .. debug.traceback(thread))
	end
end

function Harness.spawn(callback, ...)
	local thread = if type(callback) == "thread" then callback else coroutine.create(callback)
	resume(thread, ...)
	return thread
end

local task = {
	spawn = Harness.spawn,
	defer = Harness.spawn,
	delay = function(seconds, callback, ...)
		local arguments = { ... }
		table.insert(waiting, {
			at = now + seconds,
			thread = coroutine.create(function()
				callback(table.unpack(arguments))
			end),
		})
	end,
	wait = function(seconds)
		table.insert(waiting, { at = now + (seconds or 0), since = now, thread = coroutine.running() })
		return coroutine.yield()
	end,
}

-- Fake API ------------------------------------------------------------------------------------

local function signalProperty(class, name)
	roblox.implementProperty(class, name, function(instance)
		return Harness.signal(instance, name)
	end)
end

-- Lune knows the type of every property, but not the engine's default for these.
local ENGINE_DEFAULTS = {
	Model = { WorldPivot = CFrame.new() },
	Humanoid = { Health = 100, CameraOffset = Vector3.zero, MoveDirection = Vector3.zero },
	ScreenGui = { AbsoluteSize = roblox.Vector2.new(1280, 664), Enabled = true },
	ViewportFrame = { AbsoluteSize = roblox.Vector2.new(60, 60), AbsolutePosition = roblox.Vector2.new(10, 10) },
	Sound = { Playing = false },
	Frame = { AbsoluteSize = roblox.Vector2.new(844, 390), AbsolutePosition = roblox.Vector2.new(0, 0) },
}
local FakeInstance = {
	new = function(className)
		local instance = Instance.new(className)
		for name, value in ENGINE_DEFAULTS[className] or {} do
			instance[name] = value
		end
		return instance
	end,
}

-- Lune stores Position separately from CFrame, so it has to be copied over.
function Harness.syncPositions(root)
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") then
			part.Position = part.CFrame.Position
		end
	end
end

for _, entry in {
	{ "Players", "PlayerAdded" },
	{ "Players", "PlayerRemoving" },
	{ "RunService", "Heartbeat" },
	{ "RunService", "RenderStepped" },
	{ "RemoteEvent", "OnServerEvent" },
	{ "RemoteEvent", "OnClientEvent" },
	{ "ProximityPrompt", "Triggered" },
	{ "Tool", "Activated" },
	{ "UserInputService", "TouchTapInWorld" },
	{ "UserInputService", "InputBegan" },
	{ "GuiButton", "Activated" },
	{ "GuiButton", "MouseButton1Down" },
	{ "GuiButton", "MouseButton1Up" },
	{ "GuiObject", "MouseEnter" },
	{ "GuiObject", "InputBegan" },
	{ "GuiObject", "InputEnded" },
	{ "GuiObject", "MouseLeave" },
	{ "ClickDetector", "MouseClick" },
	{ "MarketplaceService", "PromptGamePassPurchaseFinished" },
	{ "Instance", "DescendantAdded" },
	{ "Instance", "ChildAdded" },
	{ "Player", "CharacterAdded" },
	{ "Instance", "DescendantRemoving" },
	{ "UnreliableRemoteEvent", "OnClientEvent" },
	{ "UserInputService", "InputEnded" },
	{ "Humanoid", "Died" },
	{ "Player", "CharacterRemoving" },
} do
	signalProperty(entry[1], entry[2])
end

-- A callback, which Lune's API database does not list as a property.
roblox.implementProperty("MarketplaceService", "ProcessReceipt", function(service)
	return extra(service).ProcessReceipt
end, function(service, callback)
	extra(service).ProcessReceipt = callback
end)

roblox.implementMethod("Model", "GetPivot", function(model)
	return model.WorldPivot
end)
roblox.implementMethod("Model", "PivotTo", function(model, target)
	local delta = target * model.WorldPivot:Inverse()
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			child.CFrame = delta * child.CFrame
		end
	end
	model.WorldPivot = target
	Harness.syncPositions(model)
end)
roblox.implementMethod("Instance", "WaitForChild", function(instance, name)
	local child = instance:FindFirstChild(name)
	if not child then
		error(`WaitForChild("{name}") would hang on {instance:GetFullName()}`)
	end
	return child
end)
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(instance, name)
	return Harness.signal(instance, "Changed:" .. name)
end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function(instance, name)
	return Harness.signal(instance, "Attribute:" .. name)
end)
roblox.implementMethod("Humanoid", "TakeDamage", function(humanoid, amount)
	humanoid.Health = math.max(0, humanoid.Health - amount)
end)
roblox.implementMethod("Sound", "Play", function(sound)
	table.insert(Harness.sounds, sound.Name)
end)
roblox.implementMethod("HapticEffect", "Play", function() end)
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
roblox.implementMethod("InsertService", "LoadAsset", function()
	return roblox.Instance.new("Model")
end)
roblox.implementMethod("Camera", "WorldToScreenPoint", function()
	return Vector3.new(400, 300, 10), true
end)
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, targets)
	assert(#parts == #targets, "one target per part")
	for index, part in parts do
		part.CFrame = targets[index]
	end
end)
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return EPOCH + now
end)
roblox.implementMethod("RunService", "IsStudio", function()
	return Harness.isStudio
end)
roblox.implementMethod("HttpService", "GenerateGUID", function()
	return "guid"
end)
roblox.implementMethod("MarketplaceService", "UserOwnsGamePassAsync", function(_, _, passId)
	return Harness.ownedPasses[passId] == true
end)
roblox.implementMethod("MarketplaceService", "PromptGamePassPurchase", function() end)
roblox.implementMethod("MarketplaceService", "PromptProductPurchase", function() end)
roblox.implementMethod("MarketplaceService", "GetProductInfoAsync", function()
	return { PriceInRobux = 49 }
end)
roblox.implementMethod("DataModel", "BindToClose", function(_, callback)
	Harness.close = callback
end)
roblox.implementMethod("TweenService", "Create", function(_, instance, _, goal)
	return {
		Play = function()
			for key, value in goal do
				instance[key] = value
			end
		end,
	}
end)

local remoteLog = {}
Harness.remoteLog = remoteLog
roblox.implementMethod("RemoteEvent", "FireClient", function(remote, player, ...)
	table.insert(remoteLog, { remote = remote.Name, player = player, args = { ... } })
	if player == Harness.localPlayer then
		Harness.signal(remote, "OnClientEvent"):Fire(...)
	end
end)
roblox.implementMethod("RemoteEvent", "FireAllClients", function(remote, ...)
	table.insert(remoteLog, { remote = remote.Name, player = "all", args = { ... } })
	Harness.signal(remote, "OnClientEvent"):Fire(...)
end)
roblox.implementMethod("RemoteEvent", "FireServer", function(remote, ...)
	Harness.signal(remote, "OnServerEvent"):Fire(Harness.localPlayer, ...)
end)

roblox.implementMethod("DataStoreService", "GetDataStore", function(_, name)
	Harness.stores[name] = Harness.stores[name] or {}
	local data = Harness.stores[name]
	return {
		GetAsync = function(_, key)
			if Harness.storeFails then
				error("simulated DataStore outage")
			end
			return if data[key] then serde.decode("json", data[key]) else nil
		end,
		SetAsync = function(_, key, value)
			if Harness.storeFails then
				error("simulated DataStore outage")
			end
			data[key] = serde.encode("json", value)
		end,
		UpdateAsync = function(_, key, transform)
			if Harness.storeFails then
				error("simulated DataStore outage")
			end
			if Harness.storeDelay > 0 then
				task.wait(Harness.storeDelay)
			end
			-- JSON round trip, like the real service: catches values that cannot be saved.
			local old = if data[key] then serde.decode("json", data[key]) else nil
			local new = transform(old)
			if new ~= nil then
				data[key] = serde.encode("json", new)
			end
			return new
		end,
	}
end)

-- Sorted lists of whole numbers, like the real service.
roblox.implementMethod("DataStoreService", "GetOrderedDataStore", function(_, name)
	Harness.stores[name] = Harness.stores[name] or {}
	local data = Harness.stores[name]
	return {
		SetAsync = function(_, key, value)
			if Harness.storeFails then
				error("simulated DataStore outage")
			end
			assert(value == math.floor(value), "ordered stores only take whole numbers")
			data[key] = value
		end,
		GetSortedAsync = function(_, ascending, size)
			assert(size >= 1 and size <= 100)
			local entries = {}
			for key, value in data do
				table.insert(entries, { key = key, value = value })
			end
			table.sort(entries, function(a, b)
				return if ascending then a.value < b.value else a.value > b.value
			end)
			return {
				GetCurrentPage = function()
					return { table.unpack(entries, 1, size) }
				end,
			}
		end,
	}
end)

roblox.implementMethod("UnreliableRemoteEvent", "FireAllClients", function(remote, data)
	assert(buffer.len(data) <= 900, "unreliable payload over 900 bytes")
	Harness.signal(remote, "OnClientEvent"):Fire(data)
end)
roblox.implementMethod("WorldRoot", "Raycast", function()
	return nil
end)
roblox.implementMethod("StarterGui", "SetCoreGuiEnabled", function() end)
roblox.implementMethod("ContextActionService", "BindAction", function() end)
roblox.implementMethod("ContextActionService", "BindActionAtPriority", function() end)
roblox.implementMethod("Humanoid", "SetStateEnabled", function() end)

-- Players -------------------------------------------------------------------------------------

local players = {}
local game

roblox.implementMethod("Players", "GetPlayers", function()
	return table.clone(players)
end)
roblox.implementMethod("Players", "GetPlayerByUserId", function(_, userId)
	for _, player in players do
		if player.UserId == userId then
			return player
		end
	end
	return nil
end)
Harness.friends = {} -- "1-2" = true
roblox.implementMethod("Player", "IsFriendsWithAsync", function(player, userId)
	local low, high = math.min(player.UserId, userId), math.max(player.UserId, userId)
	return Harness.friends[`{low}-{high}`] == true
end)
roblox.implementMethod("Players", "GetNameFromUserIdAsync", function(_, userId)
	return "User" .. userId
end)
roblox.implementMethod("Player", "GetMouse", function()
	return Harness.mouse
end)
roblox.implementMethod("Player", "Kick", function(player, reason)
	extra(player).kicked = reason
	Harness.leave(player)
end)
roblox.implementMethod("Player", "LoadCharacterAsync", function(player)
	if player.Character then
		player.Character:Destroy()
	end
	local character = FakeInstance.new("Model")
	character.Name = player.Name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = CFrame.new(0, 3, 22)
	root.Parent = character
	local humanoid = FakeInstance.new("Humanoid")
	humanoid.Parent = character
	character.Parent = game:GetService("Workspace")
	player.Character = character
	Harness.syncPositions(character)
	if not player:FindFirstChildOfClass("Backpack") then
		Instance.new("Backpack").Parent = player
	end
end)

function Harness.newPlayer(userId, name)
	local player = Instance.new("Player")
	player.Name = name
	player.DisplayName = name
	player.UserId = userId
	Instance.new("PlayerGui").Parent = player
	return player
end

function Harness.join(player)
	player.Parent = game:GetService("Players")
	table.insert(players, player)
	Harness.signal(game:GetService("Players"), "PlayerAdded"):Fire(player)
end

function Harness.leave(player)
	local index = table.find(players, player)
	if index then
		table.remove(players, index)
		Harness.signal(game:GetService("Players"), "PlayerRemoving"):Fire(player)
		if player.Character then
			player.Character:Destroy()
			player.Character = nil
		end
		player.Parent = nil
	end
end

function Harness.kickReason(player)
	return extra(player).kicked
end

function Harness.moveTo(player, x, z)
	player.Character.HumanoidRootPart.CFrame = CFrame.new(x, 3, z)
	player.Character.WorldPivot = CFrame.new(x, 3, z)
	Harness.syncPositions(player.Character)
end

function Harness.isAlive(player)
	return player.Character ~= nil and player.Character:FindFirstChildOfClass("Humanoid").Health > 0
end

-- Script loading ------------------------------------------------------------------------------

local Random = {
	new = function(seed)
		local state = seed or 12345
		return {
			NextNumber = function(_, low, high)
				state = (state * 1103515245 + 12345) % 2147483648
				local value = state / 2147483648
				return if low then low + value * (high - low) else value
			end,
		}
	end,
}

-- Server and client each get their own module cache, like in the real engine.
function Harness.newContext()
	local cache = {}
	local context = {}

	local function run(script, source)
		local environment = {
			game = game,
			workspace = game:GetService("Workspace"),
			script = script,
			Instance = FakeInstance,
			TweenInfo = {
				new = function(...)
					return { ... }
				end,
			},
			task = task,
			Random = Random,
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			os = {
				clock = function()
					return now
				end,
				time = function()
					return math.floor(EPOCH + now)
				end,
			},
			warn = function(...)
				local pieces = {}
				for _, piece in { ... } do
					table.insert(pieces, tostring(piece))
				end
				table.insert(Harness.warnings, table.concat(pieces, " "))
			end,
			require = function(module)
				return context.require(module)
			end,
		}
		for key, value in roblox do
			environment[key] = environment[key] or value
		end
		local bytecode = luau.compile(source)
		return luau.load(bytecode, { debugName = script:GetFullName(), environment = environment })
	end

	function context.require(module)
		if cache[module] == nil then
			assert(module.ClassName == "ModuleScript", `cannot require {module:GetFullName()}`)
			local result = run(module, module.Source)()
			assert(result ~= nil, `{module:GetFullName()} returned nothing`)
			cache[module] = result
		end
		return cache[module]
	end

	function context.start(script)
		Harness.spawn(run(script, script.Source))
	end

	return context
end

-- Time ----------------------------------------------------------------------------------------

local known, knownTop = {}, {}

-- Eggs and dragons come and go as whole models two levels below the map. Comparing only those
-- first avoids walking every part on every frame.
local function topLevelChanged(map)
	local top, count, changed = {}, 0, false
	for _, group in map:GetChildren() do
		-- Only these two hold things that come and go; the rest is scenery.
		if group.Name ~= "Nests" and not string.match(group.Name, "^Plot%d") then
			continue
		end
		for _, child in group:GetChildren() do
			top[child] = true
			count += 1
			changed = changed or not knownTop[child]
		end
	end
	for _ in knownTop do
		count -= 1
	end
	knownTop = top
	return changed or count ~= 0
end

local function pumpDescendants()
	local map = game:GetService("Workspace"):FindFirstChild("Map")
	if not map or not Harness.localPlayer or not topLevelChanged(map) then
		return
	end
	local current = {}
	for _, instance in map:GetDescendants() do
		current[instance] = true
		if not known[instance] and next(known) then
			if instance:IsA("BasePart") then
				instance.Position = instance.CFrame.Position
			end
			Harness.signal(map, "DescendantAdded"):Fire(instance)
		end
	end
	for instance in known do
		if not current[instance] then
			Harness.signal(map, "DescendantRemoving"):Fire(instance)
		end
	end
	known = current
end

local frames = 0
local attributes = {}
local function pumpAttributes()
	local player = Harness.localPlayer
	if not player then
		return
	end
	for name, value in player:GetAttributes() do
		if attributes[name] ~= value then
			attributes[name] = value
			Harness.signal(player, "Attribute:" .. name):Fire()
		end
	end
end

function Harness.time()
	return EPOCH + now
end

function Harness.advance(seconds)
	local target = now + seconds
	while now < target - 1e-9 do
		now += FRAME
		local due, later = {}, {}
		for _, entry in waiting do
			table.insert(if entry.at <= now then due else later, entry)
		end
		waiting = later
		for _, entry in due do
			resume(entry.thread, if entry.since then now - entry.since else FRAME)
		end
		Harness.signal(game:GetService("RunService"), "Heartbeat"):Fire(FRAME)
		frames += 1
		if Harness.localPlayer and frames % framesPerRender == 0 then
			pumpDescendants()
			pumpAttributes()
			Harness.signal(game:GetService("RunService"), "RenderStepped"):Fire(FRAME * framesPerRender)
		end
	end
end

-- For long waits: the game thinks as often as always, only the screen is drawn less often.
function Harness.idle(seconds)
	framesPerRender = FRAMES_PER_RENDER_IDLE
	Harness.advance(seconds)
	framesPerRender = FRAMES_PER_RENDER
end

function Harness.advanceUntil(limit, condition)
	local start = now
	while not condition() do
		if now - start > limit then
			return false
		end
		Harness.advance(FRAME)
	end
	return true
end

function Harness.open(path)
	game = roblox.deserializePlace(fs.readFile(path))
	Harness.game = game
	game.JobId = "server-A"
	game.PrivateServerId = ""
	game.PrivateServerOwnerId = 0
	game:GetService("UserInputService").TouchEnabled = false
	game:GetService("UserInputService").MouseEnabled = true
	game:GetService("UserInputService").KeyboardEnabled = true
	local camera = Instance.new("Camera")
	camera.ViewportSize = roblox.Vector2.new(1280, 720)
	camera.Parent = game:GetService("Workspace")
	game:GetService("Workspace").CurrentCamera = camera
	return game
end

-- Assertions ----------------------------------------------------------------------------------

local passed, failed = 0, 0

function Harness.test(name, body)
	local errorsBefore = #Harness.errors
	local finished, message = false, nil
	local thread = coroutine.create(function()
		body()
		finished = true
	end)
	local ok, problem = coroutine.resume(thread)
	if not ok then
		message = tostring(problem) .. "\n" .. debug.traceback(thread)
	elseif not finished then
		message = "test yielded and never finished"
	elseif #Harness.errors > errorsBefore then
		message = "script error: " .. Harness.errors[errorsBefore + 1]
	end
	if message then
		failed += 1
		print(`FAIL  {name}\n      {message}`)
	else
		passed += 1
		print(`ok    {name}`)
	end
end

function Harness.equal(actual, expected, what)
	if actual ~= expected then
		error(`{what or "value"}: expected {expected}, got {actual}`, 2)
	end
end

function Harness.finish()
	print(`\n{passed} passed, {failed} failed`)
	return failed == 0
end

return Harness
