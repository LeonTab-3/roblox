--!strict
-- Squads form on the pads like in a camp: the first one on a pad leads it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local Map = require(script.Parent.Map)
local Net = require(script.Parent.Net)
local Store = require(script.Parent.Store)

local Lobby = {}

local COUNTDOWN = 30
local MAX_SQUAD = 6

type Squad = { members: { Player }, difficulty: number, size: number, clock: number, leaving: boolean }

local squads: { Squad } = {}
local signs: { TextLabel } = {}
local running = false
local startLocal: ((members: { Player }, difficulty: number) -> ())?

local function root(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function onPad(player: Player, pad: Vector3): boolean
	local at = root(player)
	if not at then
		return false
	end
	local offset = at.Position - pad
	return offset.X * offset.X + offset.Z * offset.Z <= Map.PadRadius ^ 2
end

local function describe(index: number): any
	local squad = squads[index]
	local names = {}
	for _, member in squad.members do
		table.insert(names, member.DisplayName)
	end
	return { pad = index, names = names, difficulty = squad.difficulty, size = squad.size, clock = math.ceil(squad.clock), leaving = squad.leaving }
end

local function refresh(index: number)
	local squad = squads[index]
	local host = squad.members[1]
	if signs[index] then
		signs[index].Text = if host
			then string.format("%s\n%d/%d · %s · %ds", host.DisplayName, #squad.members, squad.size, Config.Difficulties[squad.difficulty].name, math.ceil(squad.clock))
			else "SQUAD " .. index .. "\nDraufstellen"
	end
	for position, member in squad.members do
		local data = describe(index)
		data.host = position == 1
		Net.send(member, "squad", data)
	end
end

local function launch(members: { Player }, difficulty: number): boolean
	if startLocal and RunService:IsStudio() then
		-- Teleports do not work in Studio, so the match runs right here.
		startLocal(members, difficulty)
		return true
	end
	local ok, problem = pcall(function()
		local options = Instance.new("TeleportOptions")
		;(options :: any).ShouldReserveServer = true -- a fresh private server for this squad
		options:SetTeleportData({ difficulty = difficulty, size = #members })
		TeleportService:TeleportAsync(game.PlaceId, members, options)
	end)
	if not ok then
		warn("teleport failed: " .. tostring(problem))
		for _, member in members do
			Net.send(member, "toast", { text = "Teleport fehlgeschlagen, versuch es nochmal." })
		end
	end
	return ok
end

local function depart(index: number)
	local squad = squads[index]
	squad.leaving = true
	refresh(index)
	local members = table.clone(squad.members)
	if not launch(members, squad.difficulty) then
		squad.leaving, squad.clock = false, COUNTDOWN
		return
	end
	-- A teleport that silently stalls must not block the pad forever.
	task.delay(20, function()
		squad.leaving, squad.clock = false, COUNTDOWN
	end)
end

local function update(index: number, dt: number)
	local squad, pad = squads[index], Map.Pads[index]
	if squad.leaving then
		return
	end
	local changed = false
	for position = #squad.members, 1, -1 do
		local member = squad.members[position]
		if member.Parent ~= Players or not onPad(member, pad) then
			table.remove(squad.members, position)
			Net.send(member, "squad", nil)
			changed = true
		end
	end
	for _, player in Players:GetPlayers() do
		if #squad.members < squad.size and not table.find(squad.members, player) and onPad(player, pad) then
			table.insert(squad.members, player)
			changed = true
			if #squad.members == 1 then
				squad.clock, squad.difficulty, squad.size = COUNTDOWN, 1, MAX_SQUAD
			end
		end
	end
	if #squad.members == 0 then
		squad.clock = COUNTDOWN
	else
		local before = math.ceil(squad.clock)
		squad.clock -= dt
		changed = changed or math.ceil(squad.clock) ~= before
	end
	if changed then
		refresh(index)
	end
	if #squad.members > 0 and squad.clock <= 0 then
		depart(index)
	end
end

local function leadBy(player: Player): (Squad?, number)
	for index, squad in squads do
		if squad.members[1] == player and not squad.leaving then
			return squad, index
		end
	end
	return nil, 0
end

function Lobby.action(player: Player, name: string, data: any)
	local squad, index = leadBy(player)
	if not squad then
		return
	end
	if name == "difficulty" and type(data) == "number" and Config.Difficulties[data] then
		squad.difficulty = data
		refresh(index)
	elseif name == "size" and type(data) == "number" and data % 1 == 0 and data >= 1 and data <= MAX_SQUAD then
		squad.size = math.max(data, #squad.members)
		refresh(index)
	elseif name == "start" then
		depart(index)
	end
end

local function showRanking(board: TextLabel)
	local lines = { "BESTE ÜBERLEBENDE" }
	for place, entry in Store.top(10) do
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(entry.userId)
		end)
		table.insert(lines, string.format("%d. %s — Welle %d", place, if ok then name else "?", entry.best))
	end
	board.Text = table.concat(lines, "\n")
end

function Lobby.start(localMatch: (members: { Player }, difficulty: number) -> ())
	startLocal = localMatch
	local newSigns, board = Map.lobby()
	signs = newSigns
	for index in Map.Pads do
		squads[index] = { members = {}, difficulty = 1, size = MAX_SQUAD, clock = COUNTDOWN, leaving = false }
	end
	running = true
	task.spawn(function()
		while running do
			showRanking(board)
			task.wait(90)
		end
	end)
	task.spawn(function()
		while running do
			local dt = task.wait(0.25)
			for index in Map.Pads do
				if running then
					update(index, dt)
				end
			end
		end
	end)
end

function Lobby.stop()
	running = false
end

return Lobby
