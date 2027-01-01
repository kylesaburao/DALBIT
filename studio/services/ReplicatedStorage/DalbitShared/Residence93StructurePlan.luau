--!strict
-- Study 02 sections and bathing court. U,V and elevations from G in metres.
-- Deck, stair and well outlines are clear of finishes except for the guards,
-- which seat on the deck. A basin's rectangle is its finished inside face.
-- The Luau CLI cannot resolve the shared link. Use its source path on disk.
type RoomsApi = typeof(require("./ResidenceRooms"))
local Rooms = require(if script then "./ResidenceRooms" else "../../../build/Build/ResidenceRooms") :: RoomsApi

export type Rect = { number }
export type Basin = {
	u0: number,
	v0: number,
	u1: number,
	v1: number,
	depth: number,
	coping: number,
	water: number,
}
export type Flight = {
	u: number,
	v: number,
	du: number,
	dv: number,
	low: number,
	high: number,
	rises: number,
}

local LEVEL = 2.85
local WIDTH, GOING, RISES = 2, 0.3, 18
local TURN = 1.8
local GUARD = 0.1 -- maximum projection inside either edge of the gross flight
local WATER = -0.08
local SPA_DEPTH, SPA_RIM = 1.1, 0.08

local function rect(u0: number, v0: number, u1: number, v1: number): Rect
	return table.freeze({ u0, v0, u1, v1 })
end

local function basin(r: Rect, depth: number, coping: number): Basin
	return table.freeze({ u0 = r[1], v0 = r[2], u1 = r[3], v1 = r[4], depth = depth, coping = coping, water = WATER })
end

local function bounds(b: Basin, allowance: number): Rect
	return rect(b.u0 - allowance, b.v0 - allowance, b.u1 + allowance, b.v1 + allowance)
end

local function rim(b: Basin): Rect
	return bounds(b, b.coping)
end

local basins: { [string]: Basin } = table.freeze({
	lap = basin(rect(-56, -31, -31, -27), 1.25, 0.15),
	hot = basin(rect(-37.4, -42, -32.4, -37), SPA_DEPTH, SPA_RIM),
	plunge = basin(rect(-30.9, -35.5, -28.8, -33.6), SPA_DEPTH, SPA_RIM),
})

local decks: { [string]: Rect } = table.freeze({
	garden = rect(57.1, -7.6, 59.5, 7.6),
	library = rect(-9, 37.1, 9, 43),
	retreat = rect(48.5, 22.5, 56.9, 29.5),
})

-- Local gallery ceiling openings. Leave the roof, every pier, and a collar
-- around the perimeter glazing continuous.
local cuts: { [string]: Rect } = table.freeze({
	garden = rect(38, -9, 60, 9),
	library = rect(-10, 27, 10, 44.4),
	retreat = rect(48.25, 22.25, 57.75, 30),
})

local function flight(u: number, v: number, du: number, dv: number, low: number, high: number, rises: number): Flight
	return table.freeze({ u = u, v = v, du = du, dv = dv, low = low, high = high, rises = rises })
end

local function run(rises: number): number
	return GOING * (rises - 1)
end

-- First nosing on the centreline, then a unit vector up the flight.
local garden, library, retreat = decks.garden, decks.library, decks.retreat
local foot = garden[1] - run(RISES)
local start, split = retreat[2] + WIDTH, retreat[1] + WIDTH
local landing = start + run(RISES / 2)
local flights: { [string]: Flight } = table.freeze({
	south = flight(foot, garden[2] + WIDTH / 2, 1, 0, 0, LEVEL, RISES),
	north = flight(foot, garden[4] - WIDTH / 2, 1, 0, 0, LEVEL, RISES),
	library = flight(6, library[2] - run(RISES), 0, 1, 0, LEVEL, RISES),
	outward = flight(split - WIDTH / 2, start, 0, 1, 0, LEVEL / 2, RISES / 2),
	inward = flight(split + WIDTH / 2, landing, 0, -1, LEVEL / 2, LEVEL, RISES / 2),
})

-- A shadow gap beside the projection clears the outboard stair inlay.
-- The return post closes the gap beside the stair newel.
local edge = flights.library.u - WIDTH / 2 - GUARD
local study = rect(-edge, 29.2, edge, library[2])
local reading = table.freeze({ v = library[2] + 3.05, half = 1.95, depth = 0.2, clear = 1.8, height = 2.3 })

-- Plan footprint only. The east landing belongs to the public stair.
local function inReading(u: number, v: number): boolean
	if v < library[2] then
		return v >= study[2] and u >= study[1] and u <= study[3]
	end
	return v <= library[4] and u >= library[1] and u <= library[3] and (u <= -reading.half or v >= reading.v)
end

return table.freeze({
	basins = basins,
	bounds = bounds,
	rim = rim,
	riser = table.freeze({ u = -55.85, v = -3.4, top = 0.45, radius = 0.075 }),
	level = LEVEL,
	roof = Rooms.byId.W01.ceiling,
	width = WIDTH,
	guard = GUARD,
	going = GOING,
	decks = decks,
	study = study,
	desk = table.freeze({ v = (study[2] + study[4]) / 2, row = 1.53 }),
	cuts = cuts,
	flights = flights,
	void = rect(retreat[1], start, split + WIDTH, landing + TURN),
	landing = rect(retreat[1], landing, split + WIDTH, landing + TURN),
	reading = reading,
	inReading = inReading,
})
