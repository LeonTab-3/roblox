--!strict
-- The dragon as a pure state machine: sleep -> stir -> fire -> rest -> sleep.
-- Grabbing eggs fills the wake meter for the whole server.

local Config = require(script.Parent.Config)
local Layout = require(script.Parent.Layout)

export type Phase = "Sleep" | "Stir" | "Fire" | "Rest"
export type State = { phase: Phase, elapsed: number, meter: number }

local DragonCycle = {}

local NEXT: { [Phase]: Phase } = { Sleep = "Stir", Stir = "Fire", Fire = "Rest", Rest = "Sleep" }

function DragonCycle.new(): State
	return { phase = "Sleep", elapsed = 0, meter = 0 }
end

function DragonCycle.duration(phase: Phase): number
	if phase == "Stir" then
		return Config.Dragon.stirSeconds
	elseif phase == "Fire" then
		return Layout.fireDuration()
	elseif phase == "Rest" then
		return Config.Dragon.restSeconds
	end
	return math.huge
end

function DragonCycle.addNoise(state: State, noise: number, playerCount: number): State
	if state.phase ~= "Sleep" then
		return state
	end
	-- Full servers grab more eggs, so each grab counts for less.
	local scaled = noise / math.max(1, playerCount / 2)
	return { phase = state.phase, elapsed = state.elapsed, meter = math.min(100, state.meter + scaled) }
end

function DragonCycle.step(state: State, dt: number): State
	local elapsed = state.elapsed + dt
	if state.phase == "Sleep" then
		local meter = state.meter + dt * 100 / Config.Dragon.secondsToWake
		if meter >= 100 then
			return { phase = "Stir", elapsed = 0, meter = 100 }
		end
		return { phase = "Sleep", elapsed = elapsed, meter = meter }
	end
	if elapsed >= DragonCycle.duration(state.phase) then
		local nextPhase = NEXT[state.phase]
		return { phase = nextPhase, elapsed = 0, meter = if nextPhase == "Fire" then 100 else 0 }
	end
	return { phase = state.phase, elapsed = elapsed, meter = state.meter }
end

return DragonCycle
