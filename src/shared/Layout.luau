--!strict
-- Pure map geometry, shared by the map builder, the server rules and the client effects.
-- The canyon runs along -Z from the gate at z = 0; the hub is on the +Z side.

local Config = require(script.Parent.Config)

local Layout = {}

Layout.HalfWidth = 40
Layout.WallHeight = 44
Layout.ZoneLength = 150
Layout.LairLength = 130
Layout.AlcoveWidth = 24
Layout.AlcoveDepth = 18
Layout.PlotSize = 40
Layout.PlotSpacing = 54
Layout.LaneOffset = 46
Layout.FirstPlotZ = 58
Layout.PadRadius = 5

Layout.CaveEndZ = -Layout.ZoneLength * #Config.Zones

-- The first zone is kind. After that there is one shelter per zone, left and right in turn.
local KIND_ZONE = 1
local KIND_ZONE_ROWS = 2

export type Point = { x: number, z: number }
export type Alcove = { z: number, side: number, zone: number }

function Layout.zoneAt(z: number): number?
	if z >= 0 or z < Layout.CaveEndZ then
		return nil
	end
	return math.min(#Config.Zones, math.floor(-z / Layout.ZoneLength) + 1)
end

function Layout.isInCanyon(z: number): boolean
	return z < 0
end

function Layout.isSheltered(x: number, z: number): boolean
	return Layout.isInCanyon(z) and math.abs(x) > Layout.HalfWidth
end

function Layout.alcoves(): { Alcove }
	local result = {}
	for zone = 1, #Config.Zones do
		local isKind = zone == KIND_ZONE
		local count = if isKind then KIND_ZONE_ROWS else 1
		for index = 1, count do
			local depth = (zone - 1 + (index - 0.5) / count) * Layout.ZoneLength
			local sides = if isKind then { -1, 1 } elseif zone % 2 == 0 then { -1 } else { 1 }
			for _, side in sides do
				table.insert(result, { z = -depth, side = side, zone = zone })
			end
		end
	end
	return result
end

function Layout.fireFrontZ(elapsed: number): number
	return math.min(0, Layout.CaveEndZ + elapsed * Config.Dragon.fireSpeed)
end

function Layout.fireDuration(): number
	return -Layout.CaveEndZ / Config.Dragon.fireSpeed
end

-- True when the fire wall touched this spot while its front moved from `fromZ` to `toZ`.
function Layout.isBurned(x: number, z: number, fromZ: number, toZ: number): boolean
	if not Layout.isInCanyon(z) or Layout.isSheltered(x, z) then
		return false
	end
	return z <= toZ and (z >= fromZ - Config.Dragon.fireThickness or fromZ <= Layout.CaveEndZ)
end

-- Plots alternate between the left and right side of the lane.
function Layout.plotCenter(index: number): (Point, number)
	local side = if index % 2 == 1 then -1 else 1
	local row = math.floor((index - 1) / 2)
	return { x = side * Layout.LaneOffset, z = Layout.FirstPlotZ + row * Layout.PlotSpacing }, side
end

function Layout.isInPlot(index: number, x: number, z: number): boolean
	local center = Layout.plotCenter(index)
	local half = Layout.PlotSize / 2
	return math.abs(x - center.x) <= half and math.abs(z - center.z) <= half
end

-- Local offsets inside a plot. Negative z faces the lane.
Layout.CollectPad = { x = -10, z = -13 }
Layout.ShieldPad = { x = 10, z = -13 }

function Layout.slotOffset(slot: number): Point
	local column = (slot - 1) % 4
	local row = math.floor((slot - 1) / 4)
	return { x = -12 + column * 8, z = -4 + row * 6.5 }
end

function Layout.plotToWorld(index: number, offset: Point): Point
	local center, side = Layout.plotCenter(index)
	-- Rotates so that local -Z points at the lane (x = 0).
	return { x = center.x + side * offset.z, z = center.z - side * offset.x }
end

-- Whether someone could have walked this far. The slack absorbs lag, never a teleport.
function Layout.isReachable(from: Point, to: Point, seconds: number, speed: number): boolean
	local distance = math.sqrt((to.x - from.x) ^ 2 + (to.z - from.z) ^ 2)
	return distance <= speed * 1.5 * seconds + 12
end

return Layout
