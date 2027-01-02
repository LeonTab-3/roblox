--!strict
-- One place, two jobs: a public server is the lobby, a reserved server is a match.
local Players = game:GetService("Players")

local Commerce = require(script.Commerce)
local Lobby = require(script.Lobby)
local Match = require(script.Match)
local Net = require(script.Net)
local Store = require(script.Store)

local reserved = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
local mode = if reserved then "match" else "lobby"
workspace:SetAttribute("Mode", mode)

local function difficultyOf(player: Player): number?
	local ok, result = pcall(function()
		return player:GetJoinData().TeleportData
	end)
	local data: any = result
	if ok and type(data) == "table" and type(data.difficulty) == "number" then
		return data.difficulty
	end
	return nil
end

local function enter(player: Player)
	Store.load(player)
	Commerce.join(player)
	if player.Parent ~= Players then
		return
	end
	player.CharacterAdded:Connect(function(character)
		local h = character:WaitForChild("Humanoid") :: Humanoid
		h.UseJumpPower = true
		h.JumpPower, h.JumpHeight = 0, 0
		h.Died:Connect(function()
			task.wait(3)
			if player.Parent == Players then
				if mode == "lobby" then
					player:LoadCharacterAsync()
				else
					Match.respawn(player)
				end
			end
		end)
	end)
	if mode == "match" then
		Match.join(player, difficultyOf(player))
	else
		player:LoadCharacterAsync()
	end
end

local function localMatch(members: { Player }, difficulty: number)
	mode = "match"
	workspace:SetAttribute("Mode", mode)
	Lobby.stop()
	Match.start()
	for _, player in members do
		Match.join(player, difficulty)
	end
end

Commerce.start(Match.paidRevive)
if mode == "match" then
	Match.start()
else
	Lobby.start(localMatch)
end

Net.Action.OnServerEvent:Connect(function(player: Player, name: unknown, data: unknown)
	if type(name) ~= "string" then
		return
	end
	if name == "hello" then
		Store.sync(player)
		if mode == "match" then
			Match.hello(player)
		end
		return
	end
	if Commerce.action(player, name, data) then
		return
	end
	if mode == "match" then
		Match.action(player, name, data)
	else
		Lobby.action(player, name, data)
	end
end)

Players.PlayerAdded:Connect(enter)
Players.PlayerRemoving:Connect(function(player)
	Match.leave(player)
	Store.release(player)
end)
for _, player in Players:GetPlayers() do
	task.spawn(enter, player)
end

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		Store.save(player)
	end
	Store.flush() -- the last player's save may still be running
end)
