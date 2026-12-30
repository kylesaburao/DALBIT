--!strict
-- python3 studio/gates/luau_bundle.py studio/npc/tests/data_centre_robot_stations.luau kit studio/npc/tests/kit.luau
local Stations = require("../DataCentreRobotStations")
local Rounds = require("../DataCentreStaffRounds")
local Layout = require("../../build/Build/DataCentreLayout")
local Racks = require("../../build/Build/DataCentreKitRacks")
local Displays = require("../../build/Build/DataCentreKitOperations")
local Deck = require("../../build/Build/DataCentreDeckLayout")
local Walls = require("../../build/Build/DataCentrePartitionLayout")
local Crossings = require("../../build/Build/DataCentrePartitionCrossings")
local Network = require("../../build/Build/DataCentreNetworkLayout")
local Plan = require("../../build/Plan")
local kitSource, stubs = ...
local kit = require("./kitload").load(kitSource, stubs, Plan)
local data = kit.DataCentre
local stations = Stations.make(Layout, Racks)
local first = stations[1]
assert(first.row == Rounds.EAST_RUN and first.cabinet == 1, "technician's first cabinet")
local halls: { [number]: number } = {}
local rows: { [number]: boolean } = {}

-- The signs show the destination on the opposite side of the screen.
local function checkHall(s: Stations.Station)
	for _, wall in Crossings.runs do
		if math.sign(s.v) == math.sign(wall.lo) then
			local face = math.sign(s.u - wall.line)
			assert(s.hall == tonumber(Walls.destination(wall, face)), `{wall.name} sign at row {s.row}`)
			return
		end
	end
	error(`Missing hall sign for row {s.row}`)
end

for _, s in stations do
	checkHall(s)
	halls[s.hall] = (halls[s.hall] or 0) + 1
	assert(not rows[s.row], `duplicate row {s.row}`)
	rows[s.row] = true
	local row = Layout.rows[s.row]
	local count = Layout.counts[s.row]
	assert(s.cabinet % 1 == 0 and s.cabinet >= 1 and s.cabinet <= count, `cabinet on row {s.row}`)
	local center = (row[1] + row[3]) / 2
	local expected = center + (s.cabinet - (count + 1) / 2) * Racks.Pitch
	assert(math.abs(s.u - expected) < Racks.Plate and s.shoulderX == Racks.TagU, `tag on row {s.row}`)
	assert(s.middle == (row[2] + row[4]) / 2 and s.v > row[4], `service side of row {s.row}`)
	assert(math.abs((s.v - s.middle) - (first.v - first.middle)) < Racks.Plate, `scan depth on row {s.row}`)
end
local PER_HALL = 3
local HALLS = 4
assert(#stations == PER_HALL * HALLS, "inspector count")
for hall = 1, HALLS do
	assert(halls[hall] == PER_HALL, `inspectors in hall {hall}`)
end
print("PASS  three distinct service fronts per signed hall at the same optical depth")

type Rect = { number }
local function gap(u: number, v: number, r: Rect): number
	local du = u - math.clamp(u, r[1], r[3])
	local dv = v - math.clamp(v, r[2], r[4])
	return math.sqrt(du ^ 2 + dv ^ 2)
end

local obstacles = table.clone(Layout.rows)
for _, r in { Layout.core, Layout.stairs, data.LocalShaft, data.LocalApron } do
	table.insert(obstacles, r)
end
for _, area in { Layout.plant.A, Layout.plant.B, Layout.plant.Cooling } do
	table.insert(obstacles, Deck.bounds(area))
end
for _, desk in Layout.engineeringInstalled do
	table.insert(obstacles, desk.bounds)
end
for _, runs in { Walls.runs, Crossings.runs } do
	for _, wall in runs do
		local u, v = Walls.uv(wall, wall.lo, if wall.alongU then -Walls.HalfDepth else Walls.HalfDepth)
		local x, y = Walls.uv(wall, wall.hi, if wall.alongU then Walls.HalfDepth else -Walls.HalfDepth)
		table.insert(obstacles, { u, v, x, y })
	end
end

-- Reserve one cabinet across for a turn. The scanning reach stays in
-- the same bay between the stance and the finished face. A full aisle
-- disc must fit immediately behind the turn for a visitor.
local turn = Racks.Pitch / 2
local viewer = Plan.CLEAR_AISLE * data.MetresPerStud / 2
local worker = kit.Npc.AgentRadius * data.MetresPerStud
local rounds = Rounds.make(Layout, Displays, Racks.Pitch, kit.Npc.Anim)
for _, s in stations do
	local label = Racks.id(s.row)
	local viewV = s.v + turn + viewer
	for _, r in obstacles do
		assert(gap(s.u, s.v, r) >= turn, `{label} turn`)
		assert(gap(s.u, viewV, r) >= viewer, `{label} visitor`)
	end
	for _, r in Layout.primary do
		assert(gap(s.u, s.v, r) >= turn, `{label} primary aisle`)
	end
	for _, r in Layout.aprons do
		assert(gap(s.u, s.v, r) >= turn, `{label} landing`)
	end
	for _, pier in Layout.circles do
		local u, v, radius = pier[1] :: number, pier[2] :: number, pier[3] :: number
		assert((s.u - u) ^ 2 + (s.v - v) ^ 2 >= (turn + radius) ^ 2, `{label} column`)
		assert((s.u - u) ^ 2 + (viewV - v) ^ 2 >= (viewer + radius) ^ 2, `{label} column beside visitor`)
	end
	for _, round in rounds do
		local a, b = round.stops[1], round.stops[2]
		local path = Deck.bounds({ { a.u, a.v }, { b.u, b.v } })
		assert(a.h > Racks.Height or gap(s.u, s.v, path) >= turn + worker, `{label} {round.look.name}`)
	end
	table.insert(obstacles, { s.u - turn, Layout.rows[s.row][4], s.u + turn, s.v + turn })
end
for _, span in Network.build().spans do
	assert(math.min(span.a.h, span.b.h) - Network.Main.socket > Racks.Height, `overhead {span.id}`)
end
print("PASS  turning room, viewing aisles, staff routes, crossings and overhead services")
