--!strict
-- A few words at the right moment for someone who has never finished a wave.
local Hud = require(script.Parent.Hud)

local Hints = {}

local TIPS: { [string]: string } = {
	["intermission0"] = "Kopfschüsse machen viel mehr Schaden!",
	["intermission1"] = "Jetzt im SHOP stärkere Waffen kaufen!",
	["intermission2"] = "SKIP startet die nächste Welle sofort.",
	["intermission3"] = "Bleib beim Team: Am Boden hilft dir ein Freund auf.",
}

local newcomer = false
local shown: { [string]: boolean } = {}

function Hints.meta(record: any)
	newcomer = (record.best or 0) == 0
end

function Hints.wave(info: any)
	local key = tostring(info.phase) .. tostring(info.wave)
	local tip = TIPS[key]
	if newcomer and tip and not shown[key] then
		shown[key] = true
		task.delay(1.5, Hud.toast, tip)
	end
end

return Hints
