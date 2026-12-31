--!strict
-- Audio from Roblox's licensed Pro Sound Effects library.
local SoundService = game:GetService("SoundService")

local LIBRARY: { [string]: { ids: { number }, volume: number, speed: number? } } = {
	click = { ids = { 9119669295 }, volume = 0.4 },
	empty = { ids = { 9120102194 }, volume = 0.6, speed = 1.3 },
	reload = { ids = { 9117396156 }, volume = 0.8 },
	pump = { ids = { 9112913564 }, volume = 0.6 },
	hit = { ids = { 9114482141, 9114482300 }, volume = 0.5, speed = 1.2 },
	growl = { ids = { 9125475729, 9114628818, 9113984054, 9116303194 }, volume = 0.6, speed = 0.8 },
	roar = { ids = { 9113980319 }, volume = 1.3, speed = 0.7 },
	explosion = { ids = { 9114224354 }, volume = 1, speed = 1.2 },
	thunder = { ids = { 9120016037, 9120018172 }, volume = 0.8 },
	helicopter = { ids = { 9113417759 }, volume = 0.8 },
	power = { ids = { 9116395089 }, volume = 0.8 },
	hurt = { ids = { 9114482566 }, volume = 0.8, speed = 0.8 },
	wave = { ids = { 9113583960 }, volume = 0.45, speed = 0.7 },
}

local Sounds = {}
local random = Random.new()

local function sound(id: number, volume: number, speed: number): Sound
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.Parent = SoundService
	return s
end

local function playOnce(id: number, volume: number, speed: number)
	local s = sound(id, volume, speed)
	s:Play()
	task.delay(6, function()
		s:Destroy()
	end)
end

function Sounds.play(name: string, loudness: number?)
	local entry = LIBRARY[name]
	if entry then
		local id = entry.ids[math.floor(random:NextNumber(0, #entry.ids)) + 1] or entry.ids[1]
		playOnce(id, entry.volume * (loudness or 1), (entry.speed or 1) * random:NextNumber(0.92, 1.08))
	end
end

function Sounds.shot(id: number, pitch: number, loudness: number?)
	playOnce(id, 0.55 * (loudness or 1), pitch * random:NextNumber(0.96, 1.04))
end

function Sounds.ambience()
	for _, layer in { { 9112853422, 0.35, 1 }, { 9112775165, 0.25, 0.7 } } do
		local s = sound(layer[1], layer[2], layer[3])
		s.Looped = true
		s:Play()
	end
end

return Sounds
