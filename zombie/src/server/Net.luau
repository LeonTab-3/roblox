--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = Instance.new("Folder")
folder.Name = "Remotes"
folder.Parent = ReplicatedStorage

local function make(class: string, name: string): any
	local remote = Instance.new(class)
	remote.Name = name
	remote.Parent = folder
	return remote
end

local Net = {
	Action = make("RemoteEvent", "Action") :: RemoteEvent,
	Event = make("RemoteEvent", "Event") :: RemoteEvent,
	Snapshot = make("UnreliableRemoteEvent", "Snapshot") :: UnreliableRemoteEvent,
}

function Net.send(player: Player, name: string, data: any)
	Net.Event:FireClient(player, name, data)
end

function Net.all(name: string, data: any)
	Net.Event:FireAllClients(name, data)
end

return Net
