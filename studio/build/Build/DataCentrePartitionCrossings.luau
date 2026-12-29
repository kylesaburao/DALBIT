--!strict
-- Inner crossings share hall identities with the outer arms. The lower
-- pair of drives finish beneath the transverse service cases. On the
-- north walk the opening is centred on the deck, independent of the aisle.
local Plan = require("./DataCentreLayout")
local Layout = require("./DataCentrePartitionLayout")

local function axis(side: number): Layout.Run
	for _, run in Layout.runs do
		if not run.alongU and math.sign(run.lo) == side then
			return run
		end
	end
	error(`Missing partition arm for side {side}`)
end

local function station(rect: { number }): number
	return (rect[2] + rect[4]) / 2
end

local function rackGate(code: string, lane: { number }): Layout.Gate
	return table.freeze({ code = code, station = station(lane), floor = 0, head = Layout.Soffit - Layout.Drive })
end

local n, s = axis(1), axis(-1)
local northAisle = rackGate("N02", Plan.primary[4])
local southAisle = rackGate("S02", Plan.primary[3])
local walk: Layout.Gate = table.freeze({
	code = "N03",
	station = station(Plan.walkwayDecks[4]),
	floor = Plan.walkwayLevels.top,
	head = Layout.Top - Layout.Drive,
})
local north: Layout.Run = table.freeze({
	name = n.name,
	alongU = false,
	line = n.line,
	lo = 11, -- include the return from the lift core
	hi = northAisle.station + Layout.HalfHeader,
	gates = table.freeze({ northAisle, walk }),
	positive = n.positive,
	negative = n.negative,
})
local south: Layout.Run = table.freeze({
	name = s.name,
	alongU = false,
	line = 1.78, -- preserve the primary route west of the engineering desks
	lo = southAisle.station - Layout.HalfHeader,
	hi = southAisle.station + Layout.HalfHeader,
	gates = table.freeze({ southAisle }),
	positive = s.positive,
	negative = s.negative,
})

-- The independent door on the east stair rest parks north. Its station,
-- support limits and hall labels stay in +V here for the rails and wall.
local rest: Layout.Gate = table.freeze({
	code = "S03",
	station = station(Plan.stairs),
	floor = Plan.walkwayLevels.top / 2,
	head = Plan.walkwayLevels.top / 2 + walk.head - walk.floor,
})
local stair: Layout.Run = table.freeze({
	name = s.name,
	alongU = false,
	line = 7.08, -- between the operations cradle and the upper promenade
	lo = rest.station - Layout.header(s, 1),
	hi = rest.station + Layout.header(s, -1),
	gates = table.freeze({ rest }),
	positive = s.positive,
	negative = s.negative,
})

return table.freeze({ north = north, south = south, stair = stair, runs = table.freeze({ north, south }) })
