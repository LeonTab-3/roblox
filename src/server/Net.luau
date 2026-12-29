--!strict
-- Remotes and the shared world state that clients read as attributes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Tone = "good" | "bad" | "info" | "epic"

local Net = {}

local folder = Instance.new("Folder")
folder.Name = "Remotes"

local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = folder
	return event
end

Net.State = remote("State")
Net.Notice = remote("Notice")
Net.Action = remote("Action")
Net.Hatch = remote("Hatch")
Net.Attack = remote("Attack")
folder.Parent = ReplicatedStorage

local world = Instance.new("Configuration")
world.Name = "WorldState"
world.Parent = ReplicatedStorage
Net.World = world

function Net.notify(player: Player, text: string, tone: Tone, sound: string?)
	Net.Notice:FireClient(player, { text = text, tone = tone, sound = sound })
end

function Net.notifyAll(text: string, tone: Tone, sound: string?)
	Net.Notice:FireAllClients({ text = text, tone = tone, sound = sound })
end

return Net
