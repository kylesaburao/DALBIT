--!strict
-- luau studio/build/tests/residence93_plan.luau
-- Check complete pocket reservations and every parked leaf against each
-- opening as drawn. All lengths are upper GUST metres.
local Plan = require("../Build/Residence93Plan")
local Doors = require("../Build/ResidenceDoorsPlan")
local Tower = require("../Build/DataCentreLayout")
local tol = 1e-6
local counts = { [0] = 0, [1] = 0, [2] = 0, [4] = 0 }
local used: { [string]: Plan.Door } = {}
local leaves = 0
local minimum = math.huge
local function checkDoor(d: Plan.Door, wall: Plan.Wall)
	if d.name == "FernStudy" then
		assert(wall.name == "Outer02" and wall.skin == Plan.panel.walnut, "walnut partition to Suite 02")
	end
	assert(not used[d.name], "duplicate door " .. d.name)
	used[d.name] = d
	counts[d.leaves] += 1
	assert(d.head <= wall.top - wall.base + tol, d.name)
	if d.leaves == 0 then
		return
	end
	local lo, hi = Plan.recess(d)
	local half = d.width / 2
	local panels = Doors.leaves(d.width, d.centre - half - lo, hi - d.centre - half)
	assert(#panels == d.leaves, d.name .. " mechanism")
	for _, p in panels do
		local start = d.centre + p.x
		local finish = start + p.travel
		local side = math.sign(p.travel)
		assert(d.side == 0 or side == d.side, d.name .. " parks on wrong side")
		assert(math.abs(p.x) + p.width / 2 <= half + tol, d.name .. " beyond aperture")
		assert(math.abs(finish - d.centre) - p.width / 2 > half, d.name .. " doesn't clear")
		assert(finish - p.width / 2 > lo and finish + p.width / 2 < hi, d.name .. " past pocket")
		assert(2 * math.abs(p.offset) + p.depth < wall.depth, d.name .. " too deep")
		leaves += 1
	end
end

local function distance(w: Plan.Wall, u: number, v: number): number
	local x, y = if w.alongV then v else u, if w.alongV then u else v
	local a, b = math.max(0, w.lo - x, x - w.hi), math.max(0, math.abs(y - w.at) - w.depth / 2)
	return math.sqrt(a * a + b * b)
end

for _, w in Plan.walls do
	local cursor = w.lo
	for _, d in w.doors do
		local start, stop = Plan.recess(d)
		assert(start >= cursor - tol and stop <= w.hi + tol, d.name .. " blocked pocket")
		checkDoor(d, w)
		cursor = stop
	end
	assert(w.hi > w.lo and w.depth > 0, w.name)
	for _, pier in Tower.circles do
		local u, v, radius = pier[1], pier[2], pier[3]
		assert(type(u) == "number" and type(v) == "number" and type(radius) == "number", "invalid tower pier")
		local gap = distance(w, u, v) - radius
		assert(gap >= 1.8 - tol, w.name .. " clips pier reserve " .. tostring(pier[4]) .. " " .. gap)
		minimum = math.min(minimum, gap)
	end
end
print(
	"PASS residence93 plan",
	#Plan.walls,
	"walls",
	counts[0],
	"open",
	counts[1],
	"single",
	counts[2],
	"pair",
	counts[4],
	"telescope",
	leaves,
	"leaves",
	minimum,
	"min pier gap"
)

-- Distance to a rectangle is convex on each ring segment. Its minimum
-- occurs at an end, an edge crossing or a projection of a corner.
local function gapAlong(w: Plan.Wall, a: { number }, b: { number }): number
	local du, dv = b[1] - a[1], b[2] - a[2]
	local closest = math.min(distance(w, a[1], a[2]), distance(w, b[1], b[2]))
	local function sample(t: number)
		if t >= 0 and t <= 1 then
			closest = math.min(closest, distance(w, a[1] + du * t, a[2] + dv * t))
		end
	end
	for _, x in { w.lo, w.hi } do
		for _, y in { w.at - w.depth / 2, w.at + w.depth / 2 } do
			local u, v = if w.alongV then y else x, if w.alongV then x else y
			if du ~= 0 then
				sample((u - a[1]) / du)
			end
			if dv ~= 0 then
				sample((v - a[2]) / dv)
			end
			sample(((u - a[1]) * du + (v - a[2]) * dv) / (du * du + dv * dv))
		end
	end
	return closest
end
local length, clearance = 0, math.huge
for i, a in Plan.ring do
	local b = Plan.ring[i % #Plan.ring + 1]
	length += math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
	for _, w in Plan.walls do
		local gap = gapAlong(w, a, b)
		assert(gap + tol >= Plan.ringWidth / 2, w.name .. " at ring section " .. i .. " clearance " .. gap)
		clearance = math.min(gap, clearance)
	end
end
assert(math.round(length * 10) == 2518, "wrong circulation length")
print("PASS residence93 ring", length, "m", clearance * 2, "m minimum")

type Bounds = { u: number, v: number, x: number, y: number, name: string }
local boxes: { Bounds } = {}
local byName: { [string]: Bounds } = {}
for _, w in Plan.walls do
	if w.base > 0 then
		continue
	end
	local a, b = w.at - w.depth / 2, w.at + w.depth / 2
	local box = if w.alongV
		then { u = a, v = w.lo, x = b, y = w.hi, name = w.name }
		else { u = w.lo, v = a, x = w.hi, y = b, name = w.name }
	table.insert(boxes, box)
	byName[w.name] = box
end
-- The arrival washroom abuts the west walk along the full run, including
-- both corners. The privacy screen meets the room side of the partition.
local westEdge = Plan.ring[#Plan.ring][1] + Plan.ringWidth / 2
local front, side, back = byName.WestArrival, byName.ArrivalWest, byName.WestLinen
for _, panel in { front, side, back } do
	assert(math.abs(panel.u - westEdge) <= tol, panel.name .. " misses the ring edge")
end
assert(math.abs(front.y - side.v) <= tol and math.abs(side.y - back.v) <= tol, "open washroom corner")
assert(math.abs(side.x - Plan.rooms.ArrivalWC.u0) <= tol, "washroom finish misses wall")
assert(math.abs(side.x - byName.ArrivalReturn.u) <= tol, "gap behind privacy screen")
-- Check finished courses at both corners, the opening between the rooms,
-- and the passage beside the writing room.
local ink, rear, west = byName.Ink, byName.InkRear, byName.InkWest
local snug, stop = byName.ReadingSide, byName.ReadingEnd
for _, wall in { ink, rear, west, stop } do
	assert(math.abs(wall.u - snug.u) <= tol, wall.name .. " steps out of the snug plane")
end
assert(
	math.abs(west.x - snug.x) <= tol and math.abs(ink.y - west.v) <= tol and math.abs(west.y - rear.v) <= tol,
	"open studio return"
)
assert(math.abs(stop.y - snug.v) <= tol and stop.v - rear.y >= 1.8 - tol, "studio cross passage")
assert(snug.u - byName.WritingEnd.x >= 2.3 - tol, "writing passage narrowed")
assert(used.StudioA.centre == -24 and used.Snug.centre == 40, "studio or snug threshold displaced")
table.sort(boxes, function(a, b)
	return a.u < b.u
end)
for i, box in boxes do
	for j = i + 1, #boxes do
		local other = boxes[j]
		if other.u >= box.x - tol then
			break
		end
		assert(math.min(other.y, box.y) - math.max(other.v, box.v) <= tol, box.name .. " overlaps " .. other.name)
	end
end

-- The gallery axes continue from the four retained hall portals to their
-- destinations. The west end frames the plant doors, the south end the art.
local r = Plan.rooms
local galleryEnd = r.Bar.v1 + Plan.typical / 2
for _, box in boxes do
	if box.y > galleryEnd + tol and box.v < -18 - tol then
		assert(box.x <= -3 + tol or box.u >= 3 - tol, box.name .. " overhangs south approach")
	end
end
for _, a in
	{
		{ { -24, 0 }, { r.Plant.u1 + Plan.typical / 2 + 3, 0 } },
		{ { 24, 0 }, { Plan.faceU, 0 } },
		{ { 0, 18 }, { 0, r.Library.v1 } },
		{ { 0, -18 }, { 0, r.Bar.v1 + Plan.typical / 2 + 3 } },
	}
do
	for _, w in Plan.walls do
		if w.base > 0 then
			continue
		end
		assert(gapAlong(w, a[1], a[2]) >= 3 - tol, w.name .. " closes gallery")
	end
end
assert(used.FernStudy.leaves == 1 and used.FernStudy.side == 1 and used.FernStudy.framed, "fern study framed pocket")
assert(used.Piano.leaves == 0 and used.Lounge == nil and used.Records.side == -1, "bar lobby")
assert(used.Concealed.concealed and used.Concealed.side == 1 and used.Listening.leaves == 2, "acoustic vestibule")
assert(used.UpperReading.framed and used.UpperReading.leaves == 2, "library enclosure")
assert(used.Breakfast == nil, "garden to breakfast remains open")
for _, w in Plan.walls do
	assert(gapAlong(w, { 50.15, r.Garden.v1 }, { Plan.faceU, r.Garden.v1 }) > tol, w.name .. " screens breakfast")
end
assert(used.Salon == nil, "closed salon")
for _, d in { used.Spa, used.Dining, used.Dinner } do
	assert(d.leaves == 4 and d.side == 0, d.name .. " telescope")
end
print("PASS residence93 wall contacts, 6m gallery bands and threshold classes")
