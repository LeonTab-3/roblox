--!strict
-- Uses sounds that ship with the Roblox client, so nothing has to be uploaded.
-- Swap any entry for your own "rbxassetid://..." to upgrade it.

local SoundService = game:GetService("SoundService")

local LIBRARY: { [string]: { id: string, volume: number, speed: number } } = {
	collect = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.35, speed = 1.3 },
	deliver = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5, speed = 0.9 },
	upgrade = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5, speed = 1.6 },
	hatch = { id = "rbxasset://sounds/snap.mp3", volume = 0.6, speed = 1 },
	victory = { id = "rbxasset://sounds/victory.wav", volume = 0.5, speed = 1 },
	event = { id = "rbxasset://sounds/victory.wav", volume = 0.5, speed = 0.7 },
	bonk = { id = "rbxasset://sounds/collide.wav", volume = 0.8, speed = 0.8 },
	alarm = { id = "rbxasset://sounds/bass.wav", volume = 0.7, speed = 1.2 },
	burn = { id = "rbxasset://sounds/collide.wav", volume = 0.8, speed = 0.5 },
	stir = { id = "rbxasset://sounds/bass.wav", volume = 1, speed = 0.5 },
	roar = { id = "rbxasset://sounds/collide.wav", volume = 1, speed = 0.25 },
}

local Sounds = {}

local cache: { [string]: Sound } = {}

function Sounds.play(name: string)
	local entry = LIBRARY[name]
	if not entry then
		return
	end
	local sound = cache[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = entry.id
		sound.Volume = entry.volume
		sound.PlaybackSpeed = entry.speed
		sound.Parent = SoundService
		cache[name] = sound
	end
	sound:Play()
end

return Sounds
