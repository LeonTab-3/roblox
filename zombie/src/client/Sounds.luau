--!strict
-- Audio from Roblox's licensed Pro Sound Effects library. Every sound has a limit on how
-- many may play at once, so a big horde does not turn into one wall of noise.
local SoundService = game:GetService("SoundService")

type Entry = { ids: { number }, volume: number, speed: number?, max: number?, gap: number?, length: number? }

local LIBRARY: { [string]: Entry } = {
	click = { ids = { 9119669295 }, volume = 0.35 },
	empty = { ids = { 9120102194 }, volume = 0.5, speed = 1.3, max = 1 },
	reload = { ids = { 9117396156 }, volume = 0.7, max = 1, length = 0.3 },
	bolt = { ids = { 9116357355 }, volume = 0.45, speed = 1.2, max = 1 },
	pump = { ids = { 9112913564 }, volume = 0.5 },
	hit = { ids = { 9113513536 }, volume = 0.45, speed = 1.1, max = 2, gap = 0.09, length = 0.4 },
	squish = { ids = { 9114788214 }, volume = 0.4, max = 2, gap = 0.2, length = 0.8 },
	groan = { ids = { 9114628818, 9114628321, 9114663862 }, volume = 0.35, speed = 0.95, max = 2, gap = 1.6, length = 2.2 },
	death = { ids = { 9114030073 }, volume = 0.4, speed = 0.75, max = 2, gap = 0.25, length = 1 },
	thud = { ids = { 9113480915, 9113480917 }, volume = 0.35, max = 2, gap = 0.2, length = 0.8 },
	coin = { ids = { 127645268874265 }, volume = 0.45, max = 2, gap = 0.08, length = 0.5 },
	roar = { ids = { 9113980319 }, volume = 0.9, speed = 0.7, max = 1, length = 2 },
	explosion = { ids = { 9114224354 }, volume = 0.8, speed = 1.2, max = 3, length = 1.5 },
	thunder = { ids = { 9120016037, 9120018172 }, volume = 0.6 },
	helicopter = { ids = { 9113417759 }, volume = 0.6 },
	power = { ids = { 9116395089 }, volume = 0.6 },
	hurt = { ids = { 9114482566 }, volume = 0.6, speed = 0.8, max = 1, gap = 0.4, length = 0.6 },
	wave = { ids = { 9113583960 }, volume = 0.35, speed = 0.7, max = 1 },
}

local Sounds = {}
local random = Random.new()
local playing: { [string]: number } = {}
local lastAt: { [string]: number } = {}

local function sound(id: number, volume: number, speed: number, parent: Instance): Sound
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.Parent = parent
	return s
end

local function start(name: string, loudness: number, parent: Instance, holder: Instance?)
	local entry = LIBRARY[name]
	local now = os.clock()
	if not entry or (entry.max and (playing[name] or 0) >= entry.max) or (entry.gap and now - (lastAt[name] or -100) < entry.gap) then
		if holder then
			holder:Destroy()
		end
		return
	end
	lastAt[name] = now
	playing[name] = (playing[name] or 0) + 1
	local id = entry.ids[math.floor(random:NextNumber(0, #entry.ids)) + 1] or entry.ids[1]
	local s = sound(id, entry.volume * loudness, (entry.speed or 1) * random:NextNumber(0.9, 1.1), parent)
	s.RollOffMinDistance, s.RollOffMaxDistance = 12, 110
	s:Play()
	task.delay(entry.length or 2.5, function()
		playing[name] -= 1
		s:Destroy()
		if holder then
			holder:Destroy()
		end
	end)
end

function Sounds.play(name: string, loudness: number?)
	start(name, loudness or 1, SoundService, nil)
end

-- A sound that comes from a spot in the world, quieter the farther it is.
function Sounds.at(name: string, position: Vector3, loudness: number?)
	local holder = Instance.new("Part")
	holder.Name = "SoundSpot"
	holder.Size = Vector3.one * 0.2
	holder.Position = position
	holder.Transparency, holder.Anchored = 1, true
	holder.CanCollide, holder.CanQuery, holder.CanTouch = false, false, false
	holder.Parent = workspace
	start(name, loudness or 1, holder, holder)
end

function Sounds.shot(id: number, pitch: number, loudness: number?)
	local s = sound(id, 0.45 * (loudness or 1), pitch * random:NextNumber(0.96, 1.04), SoundService)
	s:Play()
	task.delay(1.5, function()
		s:Destroy()
	end)
end

function Sounds.ambience()
	for _, layer in { { 9112853422, 0.3, 1 }, { 9112775165, 0.18, 0.7 } } do
		local s = sound(layer[1], layer[2], layer[3], SoundService)
		s.Looped = true
		s:Play()
	end
end

return Sounds
