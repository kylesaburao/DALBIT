--!strict
-- Run from the root: luau studio/build/tests/residence93_structure_plan.luau
-- Drawing areas and dimensions are from study 02 sheets 03 and 05.
local P = require("../Build/Residence93StructurePlan")
local Tower = require("../Build/DataCentreLayout")
local Rooms = require("../Build/ResidenceRooms")

local function area(r: P.Rect): number
	return (r[3] - r[1]) * (r[4] - r[2])
end

local function inside(a: P.Rect, b: P.Rect): boolean
	return a[1] >= b[1] and a[2] >= b[2] and a[3] <= b[3] and a[4] <= b[4]
end

local function measured(n: number): number
	return math.round(n * 100) / 100 -- area schedule in hundredths of a square metre
end

local decks, cuts = P.decks, P.cuts
assert(measured(area(decks.garden)) == 36.48, "bridge and both turns")
assert(measured(area(decks.library)) == 106.2, "library")
assert(measured(area(decks.retreat) - area(P.void)) == 42, "retreat net of well")
assert(inside(P.landing, P.void) and inside(P.void, decks.retreat), "turn outside well")
for id, deck in decks do
	local cut = cuts[id]
	assert(inside(deck, cut), `{id} not under high roof`)
	for _, column in Tower.circles do
		local u, v, r = column[1], column[2], column[3]
		assert(type(u) == "number" and type(v) == "number" and type(r) == "number", "pier data")
		local x, y = math.clamp(u, cut[1], cut[3]), math.clamp(v, cut[2], cut[4])
		assert((x - u) ^ 2 + (y - v) ^ 2 > r ^ 2, `{id} ceiling cut touches pier`)
	end
end
local function endAt(f: P.Flight, u: number, v: number)
	local travel = P.going * (f.rises - 1)
	assert(measured(f.u + travel * f.du) == u and measured(f.v + travel * f.dv) == v, "missed landing")
end
endAt(P.flights.north, decks.garden[1], 6.6)
endAt(P.flights.south, decks.garden[1], -6.6)
endAt(P.flights.library, 6, decks.library[2])
endAt(P.flights.outward, 49.5, measured(P.landing[2]))
endAt(P.flights.inward, 51.5, P.void[2])
assert(P.flights.inward.low == P.flights.outward.high, "turning landing")
assert(P.roof == Rooms.byId.W01.ceiling and measured(P.roof - P.level) == 2.55, "upper clearance")
assert(measured(P.width - 2 * P.guard) == 1.8, "stair clear width")
local lap, hot, plunge = P.basins.lap, P.basins.hot, P.basins.plunge
assert(area(P.bounds(lap, 0)) == 100 and measured(area(P.bounds(hot, 0))) == 25, "lap and hot tub")
assert(measured(area(P.bounds(plunge, 0))) == 3.99, "cold plunge")
for _, b in P.basins do
	assert(inside(P.bounds(b, 0), P.rim(b)) and b.water < 0 and b.water > -b.depth, "wet envelope")
end
print("PASS residence93_structure_plan", "three upper rooms, five flights, three clear pools")
