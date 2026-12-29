--!strict
-- All audio: button clicks, crunchy egg taps, ambience and music.
-- Effects and ambience come from Roblox's licensed Pro Sound Effects library, music from APM.

local SoundService = game:GetService("SoundService")

type Entry = { ids: { number }, volume: number, speed: number?, jitter: number? }

-- Several ids per sound and a little random pitch keep repeated sounds pleasant.
local LIBRARY: { [string]: Entry } = {
	click = { ids = { 9119668978, 9119669065, 9119669225 }, volume = 0.35, speed = 1.35, jitter = 0.08 },
	open = { ids = { 9119669295 }, volume = 0.4, speed = 1.1 },
	close = { ids = { 9119669074 }, volume = 0.35, speed = 0.9 },
	crack = {
		ids = { 9113959343, 9113959332, 9113959071, 9113959737, 9113958797 },
		volume = 0.75,
		speed = 1.1,
		jitter = 0.14,
	},
	shatter = { ids = { 9113958649, 9113959542 }, volume = 0.9, speed = 0.92 },
	pop = { ids = { 9113537815, 9113537810 }, volume = 0.6, speed = 1.1, jitter = 0.08 },
	sparkle = { ids = { 9119447936, 9119448154 }, volume = 0.45 },
	chime = { ids = { 9116395089, 9116394545 }, volume = 0.6 },
	squeak = { ids = { 9120222027, 9120222115 }, volume = 0.3, speed = 1.35, jitter = 0.15 },
	collect = { ids = { 9113849492, 9113849445 }, volume = 0.5, speed = 1.15, jitter = 0.1 },
	deliver = { ids = { 9126073001, 9126073026 }, volume = 0.5 },
	upgrade = { ids = { 9126073318 }, volume = 0.6, speed = 1.1 },
	grab = { ids = { 9119669618 }, volume = 0.6, jitter = 0.06 },
	victory = { ids = { 9116395085 }, volume = 0.8, speed = 1.1 },
	event = { ids = { 9119447936 }, volume = 0.6, speed = 0.8 },
	bonk = { ids = { 9120917813, 9120917438 }, volume = 0.9, speed = 0.8 },
	alarm = { ids = { 9113583960 }, volume = 0.45 },
	burn = { ids = { 9119166424 }, volume = 0.7 },
	stir = { ids = { 9116300504 }, volume = 1, speed = 0.55 },
	roar = { ids = { 9125629454 }, volume = 1.2, speed = 0.6 },
	warning = { ids = { 9113583960 }, volume = 0.3, speed = 1.5 },
	impact = { ids = { 9119166424 }, volume = 1, speed = 0.6, jitter = 0.08 },
	zap = { ids = { 9114439212 }, volume = 0.8, speed = 1.6 },
	whoosh = { ids = { 9114439212 }, volume = 0.9 },
}

-- Looped layers. `Sounds.setLevel` fades between them.
local LAYERS: { [string]: { id: number, volume: number, speed: number?, group: string } } = {
	music = { id = 1837465295, volume = 0.22, group = "music" },
	birds = { id = 9116971178, volume = 0.3, group = "effects" },
	leaves = { id = 9116258071, volume = 0.18, group = "effects" },
	cave = { id = 9112775165, volume = 0.16, speed = 0.9, group = "effects" },
	lava = { id = 9112752570, volume = 0.3, speed = 0.6, group = "effects" },
	rumble = { id = 9112775181, volume = 0.7, group = "effects" },
	fire = { id = 9112780561, volume = 0.8, group = "effects" },
}
local SNORE = 9113862735
local FADE_PER_SECOND = 1.2

local Sounds = {}

local groups: { [string]: SoundGroup } = {}
local cache: { [number]: Sound } = {}
local layers: { [string]: { sound: Sound, level: number, target: number } } = {}
local random = Random.new()

for _, name in { "music", "effects" } do
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = 1
	group.Parent = SoundService
	groups[name] = group
end

local function newSound(id: number, group: string, parent: Instance): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. id
	sound.SoundGroup = groups[group]
	sound.Parent = parent
	return sound
end

-- `pitch` is a multiplier, so a series of taps can climb up the scale.
function Sounds.play(name: string, pitch: number?)
	local entry = LIBRARY[name]
	if not entry then
		return
	end
	local id = entry.ids[math.min(#entry.ids, math.floor(random:NextNumber(0, #entry.ids)) + 1)]
	local sound = cache[id] or newSound(id, "effects", SoundService)
	cache[id] = sound
	local jitter = entry.jitter or 0
	sound.Volume = entry.volume
	sound.PlaybackSpeed = (entry.speed or 1) * (pitch or 1) * (1 + random:NextNumber(-jitter, jitter))
	sound:Play()
end

function Sounds.setLevel(layer: string, level: number)
	layers[layer].target = level
end

function Sounds.setEnabled(group: string, enabled: boolean)
	groups[group].Volume = if enabled then 1 else 0
end

-- The dragon's snoring is heard from where it lies, louder the closer you get.
function Sounds.snoreFrom(part: BasePart): Sound
	local sound = newSound(SNORE, "effects", part)
	sound.Looped = true
	sound.Volume = 1.6
	sound.PlaybackSpeed = 0.55
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 60
	sound.RollOffMaxDistance = 620
	return sound
end

function Sounds.start()
	for name, layer in LAYERS do
		local sound = newSound(layer.id, layer.group, SoundService)
		sound.Name = name
		sound.Looped = true
		sound.Volume = 0
		sound.PlaybackSpeed = layer.speed or 1
		sound:Play()
		layers[name] = { sound = sound, level = 0, target = 0 }
	end
end

function Sounds.step(dt: number)
	for name, layer in layers do
		if layer.level ~= layer.target then
			local change = math.clamp(layer.target - layer.level, -FADE_PER_SECOND * dt, FADE_PER_SECOND * dt)
			layer.level += change
			layer.sound.Volume = LAYERS[name].volume * layer.level
		end
	end
end

return Sounds
