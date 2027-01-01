--!strict
-- Pocket reservations in residence metres. Each opening uses local X
-- along its wall and positive offset to the left. Travel is signed along X.
local Rooms = require("./ResidenceRooms")
local Shell = require("./ResidenceShellPlan")
local Floors = require("./ResidenceFloorsPlan")

export type Leaf = {
	x: number,
	offset: number,
	width: number,
	depth: number,
	travel: number,
	leading: boolean,
}
export type Opening = {
	u: number,
	v: number,
	du: number,
	dv: number,
	width: number,
	leaves: { Leaf },
}

local GAP = 0.006 -- running clearance at the head, meeting stiles and between tracks
local LAP = 2 * GAP -- overlap staggered edges and bury open noses behind the jamb
local POCKET = Rooms.wall - 2 * LAP
local PANEL = 0.064 -- finished thickness, including the two faces
local SIDES = table.freeze({ -1, 1 })

-- Prefer opposed wings on one track. A short return can instead use one
-- long pocket. Only compact cubicles need a stack of telescoping panels.
local function leaves(width: number, left: number, right: number): { Leaf }
	local half = width / 2
	assert(math.max(left, right) > 2 * LAP, "ResidenceDoors: missing pocket return")
	local short = math.min(left, right)
	local paired = if short > 2 * LAP then math.ceil(half / (short - 2 * LAP)) else math.huge
	local single = math.ceil(width / (math.max(left, right) - 2 * LAP))
	local split = paired <= single
	local tracks = if split then paired else single
	local pitch = (if split then half else width) / tracks
	local lane = POCKET / tracks
	local result: { Leaf } = {}
	for _, sign in SIDES do
		if not split and sign ~= math.sign(right - left) then
			continue
		end
		for i = 1, tracks do
			local start = if split then 0 else -half
			local lo = start + (i - 1) * pitch + (if i == 1 then GAP / 2 else -LAP / 2)
			local hi = start + i * pitch + (if i == tracks then -GAP / 2 else LAP / 2)
			table.insert(result, {
				x = sign * (lo + hi) / 2,
				offset = (i - (tracks + 1) / 2) * lane,
				width = hi - lo,
				depth = math.min(PANEL, lane - GAP),
				travel = sign * (half + LAP - lo),
				leading = i == 1,
			})
		end
	end
	return result
end

-- Divide the solid pier between adjacent openings before laying out
-- either pocket. A discontinuity in a wall always ends the reservation.
local function straight(result: { Opening }, line: Shell.Line)
	local horizontal = line.axis == "h"
	for _, wall in line.spans do
		for i, door in line.doors do
			if door.lo < wall.lo or door.hi > wall.hi then
				continue
			end
			local left, right = door.lo - wall.lo, wall.hi - door.hi
			local before, after = line.doors[i - 1], line.doors[i + 1]
			if before ~= nil and before.hi > wall.lo then
				left = (door.lo - before.hi) / 2
			end
			if after ~= nil and after.lo < wall.hi then
				right = (after.lo - door.hi) / 2
			end
			local mid = (door.lo + door.hi) / 2
			local width = door.hi - door.lo
			table.insert(result, {
				u = if horizontal then mid else line.at,
				v = if horizontal then line.at else mid,
				du = if horizontal then 1 else 0,
				dv = if horizontal then 0 else 1,
				width = width,
				leaves = leaves(width, left, right),
			})
		end
	end
end

type Point = { number }

local function length(a: Point, b: Point): number
	return math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
end

local function diagonal(start: Point, a: Point, b: Point, finish: Point): Opening
	local width = length(a, b)
	return {
		u = (a[1] + b[1]) / 2,
		v = (a[2] + b[2]) / 2,
		du = (b[1] - a[1]) / width,
		dv = (b[2] - a[2]) / width,
		width = width,
		leaves = leaves(width, length(start, a) - Rooms.wall, length(b, finish) - Rooms.wall),
	}
end

local function make(): { Opening }
	local lines = Shell.make()
	local result: { Opening } = {}
	for _, group in { lines.h, lines.v } do
		for _, line in group do
			straight(result, line)
		end
	end
	local p, c = Rooms.sleep, Shell.chamber()
	table.insert(result, diagonal(p[4], c.a, c.b, p[5]))
	table.insert(result, diagonal(c.endA, c.c, c.d, p[5]))
	table.insert(result, diagonal(c.endB, c.e, c.f, p[3]))
	table.sort(result, function(a, b)
		return if a.u == b.u then a.v < b.v else a.u < b.u
	end)
	return result
end

-- Pocket numbers identify installed mechanisms. The guest TV bay occupies
-- the first station in the U-ordered sequence, so its number stays unused.
local GUEST_INDEX = 1
local function guest(): (number, Opening)
	local entries: { Opening } = {}
	straight(entries, Shell.guest(true))
	return GUEST_INDEX, entries[1]
end

return table.freeze({
	leaves = leaves,
	make = make,
	guest = guest,
	guestIndex = GUEST_INDEX,
	bottom = Floors.top + GAP,
	top = Rooms.doorHead - 2 * GAP,
	gap = GAP,
})
