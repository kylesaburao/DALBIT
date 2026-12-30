--!strict
-- Room-side partition faces, in upper GUST metres. Follow a face along
-- (du,dv) from (u,v), with the finished room to the left. A nil room
-- is an internal passage. The exterior window ring belongs to the shell.
local Rooms = require("./ResidenceRooms")
local Shell = require("./ResidenceShellPlan")
local Floors = require("./ResidenceFloorsPlan")
local R = Rooms.byId
local HALF = Rooms.wall / 2
local SIDES = table.freeze({ -1, 1 })
local HORIZONTAL = "h"

export type Face = {
	room: Rooms.Room?,
	u: number,
	v: number,
	du: number,
	dv: number,
	width: number,
	overdoor: boolean,
	guestBath: boolean?,
	ensuite: boolean?,
}
type Zone = { room: Rooms.Room, poly: Rooms.Polygon }
type Point = { number }

-- The clipped corners and L-shaped rooms share bounding boxes with
-- passages. Classify at the wall surface, never on the common centreline.
local function roomAt(zones: { Zone }, u: number, v: number): Rooms.Room?
	for _, z in zones do
		local inside = false
		local a = z.poly[#z.poly]
		for _, b in z.poly do
			if (a[2] > v) ~= (b[2] > v) and u < a[1] + (v - a[2]) * (b[1] - a[1]) / (b[2] - a[2]) then
				inside = not inside
			end
			a = b
		end
		if inside then
			return z.room
		end
	end
	return nil
end

-- The winter room and pool turn onto the outer gallery. Leave that side
-- of the perimeter walls free for the gallery's reliefs and pictures.
local function gallery(line: Shell.Line, side: number, station: number): boolean
	if line.axis == HORIZONTAL then
		return (side > 0 and line.at == R.Q02.v1)
			or (side < 0 and (line.at == R.H07.v0 or (line.at == R.W01.v0 and station < R.H07.u0)))
	end
	return side < 0 and line.at == R.Q05.u0 and station >= R.Q05.v0
end

-- Reserve the near-side tees, jambs and diagonal returns before splitting.
-- A zero-width cut is a change of finish on a continuous partition, such
-- as the open breakfast room and kitchen.
local function cutsFor(
	line: Shell.Line,
	crosses: { [number]: Shell.Line },
	side: number,
	zones: { Zone },
	jamb: number
): { Shell.Span }
	local cuts: { Shell.Span } = {}
	local function cut(x: number, width: number)
		table.insert(cuts, { lo = x - width, hi = x + width })
	end
	local horizontal = line.axis == HORIZONTAL
	local face = line.at + side * HALF
	for _, cross in crosses do
		for _, band in cross.spans do
			if band.lo <= face and band.hi >= face then
				cut(cross.at, HALF)
			end
		end
	end
	for _, z in zones do
		for _, p in z.poly do
			if p[if horizontal then 2 else 1] == line.at then
				cut(p[if horizontal then 1 else 2], 0)
			end
		end
	end
	for _, d in line.doors do
		table.insert(cuts, { lo = d.lo - jamb, hi = d.hi + jamb })
	end
	local g = Shell.guestInfill
	if horizontal and line.at == g.at then
		table.insert(cuts, { lo = g.lo - jamb, hi = g.hi + jamb })
	end
	if horizontal and line.at == side * R.P05.v0 then
		-- The two entry chamfers meet the long breakfast and salon
		-- partitions obliquely. Project their thickness onto this side.
		local p, q = R.P05.poly[1], R.P05.poly[2]
		local slope = (p[1] - q[1]) / (p[2] - q[2])
		cut(q[1] + slope * HALF, HALF * math.sqrt(1 + slope * slope))
	elseif not horizontal and line.at == R.P05.u0 and side > 0 then
		for _, i in { 3, 4 } do
			local p, q = Rooms.sleep[i], Rooms.sleep[if i == 3 then 2 else 5]
			local slope = (q[2] - p[2]) / (q[1] - p[1])
			cut(p[2] + slope * HALF, HALF * math.sqrt(1 + slope * slope))
		end
	end
	table.sort(cuts, function(a, b)
		return a.lo < b.lo
	end)
	return cuts
end

local function straight(
	faces: { Face },
	line: Shell.Line,
	crosses: { [number]: Shell.Line },
	zones: { Zone },
	side: number,
	jamb: number,
	reveal: number
)
	local horizontal = line.axis == HORIZONTAL
	local across = line.at + side * HALF
	local function add(lo: number, hi: number, overdoor: boolean)
		local mid = (lo + hi) / 2
		if hi - lo <= 2 * reveal or gallery(line, side, mid) then
			return
		end
		local u, v = if horizontal then mid else across, if horizontal then across else mid
		local du, dv = if horizontal then side else 0, if horizontal then 0 else -side
		local width = hi - lo - 2 * reveal
		table.insert(faces, {
			room = roomAt(zones, u, v),
			u = u - du * width / 2,
			v = v - dv * width / 2,
			du = du,
			dv = dv,
			width = width,
			overdoor = overdoor,
		})
	end
	local cuts = cutsFor(line, crosses, side, zones, jamb)
	for _, span in line.spans do
		local cursor = span.lo
		for _, cut in cuts do
			if cut.lo >= span.hi then
				break
			end
			if cut.hi > cursor then
				add(cursor, cut.lo, false)
				cursor = cut.hi
			end
		end
		add(cursor, span.hi, false)
	end
	for _, door in line.doors do
		add(door.lo - jamb, door.hi + jamb, true)
	end
end

local function side(faces: { Face }, room: Rooms.Room?, a: Point, b: Point, inset: number): Face
	local x, y = b[1] - a[1], b[2] - a[2]
	local length = math.sqrt(x * x + y * y)
	local du, dv = x / length, y / length
	local face: Face = {
		room = room,
		u = a[1] + du * inset - dv * HALF,
		v = a[2] + dv * inset + du * HALF,
		du = du,
		dv = dv,
		width = length - 2 * inset,
		overdoor = false,
	}
	table.insert(faces, face)
	return face
end

-- Short square ends leave the shell's mitres exposed as corner beads.
local function diagonals(faces: { Face })
	side(faces, R.W01, R.W01.poly[5], R.W01.poly[1], Rooms.wall)
	side(faces, R.Q04, R.Q04.poly[3], R.Q04.poly[4], Rooms.wall)
	for _, r in { R.P05, R.S02 } do
		local i = if r == R.P05 then 1 else #r.poly - 1
		local a, b = r.poly[i], r.poly[i + 1]
		side(faces, r, a, b, 2 * Rooms.wall)
		side(faces, nil, b, a, 2 * Rooms.wall)
	end
end

-- The ensuite is left of the return from the inner corner to the glass.
-- With no jamb, describe the uninterrupted lining for the Edit survey.
local function chamber(jamb: number?, reveal: number): { Face }
	local faces: { Face } = {}
	local p = Rooms.sleep
	local c = Shell.chamber()
	for _, direction in SIDES do
		local wet = direction > 0
		local a, b = if wet then p[3] else p[2], if wet then p[2] else p[3]
		if jamb == nil then
			side(faces, R.P05, a, b, 2 * Rooms.wall)
			continue
		end
		local begin = Shell.between(a, b, 2 * Rooms.wall)
		local finish = Shell.between(b, a, 2 * Rooms.wall)
		local e, f = if wet then c.f else c.e, if wet then c.e else c.f
		local near = Shell.between(e, a, jamb)
		local far = Shell.between(f, b, jamb)
		side(faces, R.P05, begin, near, reveal).ensuite = wet
		local head = side(faces, R.P05, near, far, reveal)
		head.ensuite, head.overdoor = wet, true
		side(faces, R.P05, far, finish, reveal).ensuite = wet
	end
	return faces
end

-- Keep the padded wall seams at the sides of the TV bay. Its lining
-- spans the full height on both sides of the infill.
local function guest(jamb: number, reveal: number, previous: boolean): { Face }
	local g = Shell.guestInfill
	local width = g.hi - g.lo + 2 * (jamb - reveal)
	local faces: { Face } = {}
	for _, direction in SIDES do
		table.insert(faces, {
			room = R.Q01,
			u = (g.lo + g.hi - direction * width) / 2,
			v = g.at + direction * HALF,
			du = direction,
			dv = 0,
			width = width,
			overdoor = previous,
		})
	end
	return faces
end

local function make(jamb: number, reveal: number): { Face }
	local lines = Shell.make()
	local faces: { Face } = {}
	local zones: { Zone } = {}
	for _, room in Rooms.list do
		if not room.subspace then
			table.insert(zones, { room = room, poly = Shell.envelope(room) })
		end
	end
	for _, group in { lines.h, lines.v } do
		for _, line in group do
			local crosses = if line.axis == HORIZONTAL then lines.v else lines.h
			for _, sign in SIDES do
				straight(faces, line, crosses, zones, sign, jamb, reveal)
			end
		end
	end
	diagonals(faces)
	for _, face in guest(jamb, reveal, false) do
		table.insert(faces, face)
	end
	for _, face in chamber(jamb, reveal) do
		table.insert(faces, face)
	end
	local u, v = Floors.guestBath(lines)
	for _, face in faces do
		if face.room == R.Q01 then
			face.guestBath = face.u + face.du * face.width / 2 > u and face.v + face.dv * face.width / 2 > v
		end
	end
	return faces
end

return table.freeze({ make = make, chamber = chamber, guest = guest })
