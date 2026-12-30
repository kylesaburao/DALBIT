--!strict
-- luau studio/build/tests/residence_doors.luau
-- Sweep each complete leaf envelope, including face trim and pulls, from
-- closed to parked. All dimensions here are upper-grid metres.
local Doors = require("../Build/ResidenceDoorsPlan")
local Shell = require("../Build/ResidenceShellPlan")
local Floors = require("../Build/ResidenceFloorsPlan")
local Rooms = require("../Build/ResidenceRooms")
local Tower = require("../Build/DataCentreLayout")
local openings = Doors.make()
local lines = Shell.make()
local chamber = Shell.chamber()
local p = Rooms.sleep
local seen: { [Doors.Opening]: boolean } = {}
local count, singles, pairs, stacks = 0, 0, 0, 0

type Sweep = { u: number, v: number, du: number, dv: number, half: number, depth: number }
local sweeps: { Sweep } = {}

local function projection(s: Sweep, x: number, y: number): number
	return math.abs(s.du * x + s.dv * y) * s.half + math.abs(s.du * y - s.dv * x) * s.depth
end

local function register(s: Sweep)
	for _, pier in Tower.circles do
		local u, v, r = pier[1], pier[2], pier[3]
		assert(type(u) == "number" and type(v) == "number" and type(r) == "number", "invalid pier survey")
		local x, y = u - s.u, v - s.v
		local a = math.max(0, math.abs(x * s.du + y * s.dv) - s.half)
		local b = math.max(0, math.abs(y * s.du - x * s.dv) - s.depth)
		assert(a * a + b * b > r * r, `pier {pier[4]} intersects door at {s.u}, {s.v}`)
	end
	table.insert(sweeps, s)
end

local function check(u: number, v: number, du: number, dv: number, w: number, left: number, right: number)
	local label = `door {u},{v}`
	local found: Doors.Opening? = nil
	for _, o in openings do
		if o.u == u and o.v == v then
			assert(found == nil and not seen[o], label .. " duplicate")
			found = o
		end
	end
	local door = assert(found, label .. " missing")
	seen[door] = true
	assert(door.du == du and door.dv == dv and door.width == w, label .. " incorrect travel axis")
	local closed: { Shell.Span } = {}
	for _, leaf in door.leaves do
		local a = leaf.x - leaf.width / 2
		local b = leaf.x + leaf.width / 2
		table.insert(closed, { lo = a, hi = b })
		local lo, hi = a + leaf.travel, b + leaf.travel
		assert(hi < -w / 2 or lo > w / 2, label .. " visible when open")
		assert(lo > -w / 2 - left and hi < w / 2 + right, label .. " overshoots backing")
		assert(math.abs(leaf.offset) + leaf.depth / 2 < Rooms.wall / 2, label .. " exposed track")
		local x = leaf.x + leaf.travel / 2
		register({
			u = u + x * du - leaf.offset * dv,
			v = v + x * dv + leaf.offset * du,
			du = du,
			dv = dv,
			half = (math.abs(leaf.travel) + leaf.width) / 2,
			depth = leaf.depth / 2,
		})
		count += 1
	end
	table.sort(closed, function(a, b)
		return a.lo < b.lo
	end)
	local endX = -w / 2
	for _, span in closed do
		assert(span.lo - endX <= Doors.gap * 2 and span.lo >= -w / 2, label .. " open seam")
		endX = span.hi
	end
	assert(endX <= w / 2 and w / 2 - endX <= Doors.gap, label .. " open edge")
	if #closed == 1 then
		singles += 1
	elseif #closed == 2 and door.leaves[1].travel * door.leaves[2].travel < 0 then
		pairs += 1
	else
		stacks += 1
	end
end

for _, group in { lines.h, lines.v } do
	for _, line in group do
		local h = line.axis == "h"
		for _, d in line.doors do
			local mid = (d.lo + d.hi) / 2
			for _, wall in line.spans do
				if wall.lo <= d.lo and wall.hi >= d.hi then
					local u, v = if h then mid else line.at, if h then line.at else mid
					check(u, v, if h then 1 else 0, if h then 0 else 1, d.hi - d.lo, d.lo - wall.lo, wall.hi - d.hi)
				end
			end
		end
	end
end

type Point = { number }
local function length(a: Point, b: Point): number
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
end

local function diagonal(start: Point, a: Point, b: Point, finish: Point)
	local w = length(a, b)
	local x, y = b[1] - a[1], b[2] - a[2]
	check(
		(a[1] + b[1]) / 2,
		(a[2] + b[2]) / 2,
		x / w,
		y / w,
		w,
		length(start, a) - Rooms.wall,
		length(b, finish) - Rooms.wall
	)
end
diagonal(p[4], chamber.a, chamber.b, p[5])
diagonal(chamber.endA, chamber.c, chamber.d, p[5])
diagonal(chamber.endB, chamber.e, chamber.f, p[3])
assert(singles + pairs + stacks == #openings, "unframed pocket door")
assert(Doors.bottom > Floors.top and Doors.top < Rooms.doorHead, "threshold or head contact")

-- Sort by left extent and test only overlapping bounds in each strip.
local function startU(a: Sweep): number
	return a.u - projection(a, 1, 0)
end
table.sort(sweeps, function(a, b)
	return startU(a) < startU(b)
end)
for i, a in sweeps do
	local stop = a.u + projection(a, 1, 0)
	for j = i + 1, #sweeps do
		local b = sweeps[j]
		if startU(b) >= stop then
			break
		end
		local function clear(x: number, y: number): boolean
			return math.abs((a.u - b.u) * x + (a.v - b.v) * y) > projection(a, x, y) + projection(b, x, y)
		end
		assert(
			clear(0, 1) or clear(a.du, a.dv) or clear(-a.dv, a.du) or clear(b.du, b.dv) or clear(-b.dv, b.du),
			`intersecting pockets at {a.u}, {a.v} and {b.u}, {b.v}`
		)
	end
end
print(
	"PASS residence_doors",
	#openings,
	"openings",
	singles,
	"single",
	pairs,
	"paired",
	stacks,
	"telescoping",
	count,
	"leaves"
)
