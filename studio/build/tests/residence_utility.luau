--!strict
-- luau studio/build/tests/residence_utility.luau
-- Check service equipment in upper GUST metres, before the Edit transform.
local Plan = require("../Build/ResidenceUtilityPlan")
local Rooms = require("../Build/ResidenceRooms")
local lines = require("../Build/ResidenceShellPlan").make()
local R = Rooms.byId
local aisle, half = Rooms.doorMin, Rooms.wall / 2

local function inside(r: Rooms.Room, s: Plan.Station)
	local west, east = s.u - s.width / 2, s.u + s.width / 2
	local south, north = s.v - s.depth / 2, s.v + s.depth / 2
	assert(
		west >= r.u0 + half and east <= r.u1 - half and south >= r.v0 + half and north <= r.v1 - half,
		r.id .. " outside room"
	)
	assert(s.top > 0 and s.top < r.ceiling, r.id .. " height")
	for _, group in { lines.h, lines.v } do
		for _, line in group do
			local horizontal = line.axis == "h"
			local low, high = if horizontal then west else south, if horizontal then east else north
			local gap = if horizontal
				then math.max(south - line.at, line.at - north)
				else math.max(west - line.at, line.at - east)
			for _, span in line.spans do
				assert(gap >= half or low >= span.hi or high <= span.lo, r.id .. " partition")
			end
			for _, opening in line.doors do
				assert(
					gap >= half + opening.hi - opening.lo or low >= opening.hi or high <= opening.lo,
					r.id .. " doorway"
				)
			end
		end
	end
end

-- R031 surveyed pool ends. The press must leave a full approach to the
-- inner chaise on each side. Each tray must be supported by a stone drum.
local deck = Plan.deck(-55, -35)
inside(R.W01, deck.press)
local tray = Plan.tray
assert(tray.radius <= deck.drumRadius, "overhanging tray")
assert(tray.flaskV + tray.flaskRadius <= tray.radius, "carafe support")
for _, cup in tray.cups do
	local distance = math.sqrt(cup.du ^ 2 + cup.dv ^ 2)
	assert(distance + tray.coaster <= tray.radius, "overhanging coaster")
	assert(cup.du ^ 2 + (cup.dv - tray.flaskV) ^ 2 >= (tray.coaster + tray.flaskRadius) ^ 2, "carafe hits coaster")
end
local a, b = tray.cups[1], tray.cups[2]
assert((a.du - b.du) ^ 2 + (a.dv - b.dv) ^ 2 >= (2 * tray.coaster) ^ 2, "coasters overlap")
for _, x in deck.drums do
	local gap = math.abs(x - deck.press.u) - deck.halfPitch - deck.press.width / 2
	assert(gap >= aisle + 0.6, "chaise approach") -- edge of the installed oak chaise tray
end

local mat = Plan.rower
inside(R.W02, mat)
assert(mat.u - mat.width / 2 - Plan.beltEdge >= aisle, "treadmill aisle")
assert(Plan.benchEdge - mat.u - mat.width / 2 >= aisle, "weights aisle")
assert(mat.v - mat.depth / 2 >= -17.5 + aisle, "movement bay approach") -- north edge on the wellness drawing
inside(R.W05, Plan.bucket)
inside(R.H02, Plan.folding)
inside(R.H03, Plan.sorting)
inside(R.H05, Plan.bench)
inside(R.H06, Plan.console)
for id, s in Plan.shelves do
	inside(R[id], Plan.stockRun(s))
end
-- H01's hoist holds the south-west square of the receiving room.
local incoming = Plan.shelves[R.H01.id]
assert(incoming.v - incoming.depth / 2 > R.H01.v0 + 3, "hoist reserve")
print("PASS residence_utility: trays, pool and gym aisles, work surfaces, storage and hoist reserve")
