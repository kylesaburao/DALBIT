--!strict
-- R031 shared partitions. Union collinear allocation edges before framing
-- doors. At tees the U member owns the junction and V returns stop on it.
local Rooms = require("./ResidenceRooms")
local R = Rooms.byId
local W = Rooms.wall
-- Widen the wet transition between the two illustrated cubicle fronts.
local SAUNA_FRONT, CHANGE_FRONT = R.W05.v1 - 0.3, R.W04.v1 + 0.4
local U = Rooms.innerGlass[3][1] - W
local V = Rooms.innerGlass[5][2] - W
local GUEST_CENTRE, GUEST_WIDTH = R.Q01.u0 + 4, 2.4
local GUEST_INFILL = table.freeze({
	at = R.Q01.v0 + 5,
	lo = GUEST_CENTRE - GUEST_WIDTH / 2,
	hi = GUEST_CENTRE + GUEST_WIDTH / 2,
})

export type Span = { lo: number, hi: number }
export type Axis = "h" | "v"
export type Line = { axis: Axis, at: number, spans: { Span }, doors: { Span } }
export type Lines = { h: { [number]: Line }, v: { [number]: Line } }
type Point = { number }

local function between(a: Point, b: Point, metres: number): Point
	local x, y = b[1] - a[1], b[2] - a[2]
	local factor = metres / math.sqrt(x * x + y * y)
	return { a[1] + factor * x, a[2] + factor * y }
end

-- The chamber doors are oblique to the grid. Both the shell and the
-- moving joinery use these clear jamb edges, ordered toward the mitre.
local function chamber()
	local p, glass = Rooms.sleep, Rooms.innerGlass
	local glassSet = (p[1][1] + p[1][2] - glass[4][1] - glass[4][2]) / math.sqrt(2) + W
	local centre = between(p[5], p[4], math.sqrt((p[1][1] - p[2][1]) ^ 2 + (p[1][2] - p[2][2]) ^ 2) / 2)
	local bath = 4.5 -- clear approach between the window chair and the bedside cabinet
	return {
		endA = between(p[1], p[5], glassSet),
		endB = between(p[2], p[3], glassSet),
		a = between(centre, p[5], 0.2),
		b = between(centre, p[5], 1.7),
		c = between(p[1], p[5], 3),
		d = between(p[1], p[5], 5),
		e = between(p[2], p[3], bath - Rooms.doorMin / 2),
		f = between(p[2], p[3], bath + Rooms.doorMin / 2),
	}
end

local function add(lines: Lines, axis: Axis, at: number, a: number, b: number)
	local group = lines[axis]
	local line = group[at]
	if line == nil then
		line = { axis = axis, at = at, spans = {}, doors = {} }
		group[at] = line
	end
	table.insert(line.spans, { lo = math.min(a, b), hi = math.max(a, b) })
end

-- Reveal floors continue the two studios, guest bay and gym as far as
-- GUST's inside glass. The chamfer rooms terminate against the same face.
local function envelope(room: Rooms.Room): Rooms.Polygon
	local points: Rooms.Polygon = {}
	for _, p in room.poly do
		local u = math.clamp(p[1], -U, U)
		local v = math.clamp(p[2], -V, V)
		if (room == R.P13 or room == R.P14) and v == room.v1 then
			v = V
		elseif (room == R.Q01 or room == R.W02) and u == room.u0 then
			u = -U
		end
		table.insert(points, { u, v })
	end
	return points
end

local function boundaries(lines: Lines)
	for _, room in Rooms.list do
		if room.subspace or room == R.H08 then
			continue
		end
		local poly = envelope(room)
		for i, a in poly do
			local b = poly[i % #poly + 1]
			if a[1] == b[1] and math.abs(a[1]) < U then
				-- The loggia opens along the whole east axis. Kitchen and breakfast are one room.
				if room ~= R.A06 and not ((room == R.P03 or room == R.P04) and a[1] == R.P03.u0) then
					add(lines, "v", a[1], a[2], b[2])
				end
			elseif a[2] == b[2] and math.abs(a[2]) < V then
				if a[2] ~= R.P02.v1 or (room ~= R.P02 and room ~= R.P03 and room ~= R.P04) then
					add(lines, "h", a[2], a[1], b[1])
				end
			end
		end
	end

	-- Master privacy screens flank the study gate and residents' court.
	add(lines, "h", 5, R.P01.u1, R.A06.u0)
	add(lines, "v", R.A06.u0, 5, R.A06.v1)
	add(lines, "h", R.P11.v0, R.Q02.u1, R.P11.u0)
	add(lines, "v", R.Q02.u1, R.P11.v0, R.Q02.v0)
	add(lines, "v", R.P15.u0, R.P15.v1, R.P11.v0)
end

-- The fit-out sheets locate internal walls in metres from their room origins.
local function interiors(lines: Lines)
	local bath, powder, guest, kitchen = R.P10, R.A07, R.Q01, R.P04
	add(lines, "h", 37.1, bath.u0, bath.u1)
	add(lines, "v", 32.5, bath.v0, 37.1)
	add(lines, "h", 16, kitchen.u0, 51.5)
	add(lines, "h", kitchen.v0, kitchen.u0, 51.5)
	add(lines, "v", 51.5, 16, kitchen.v0)
	for _, studio in { R.P13, R.P14 } do
		local far = if studio == R.P13 then studio.u0 else studio.u1
		local inside = far - math.sign(far) * 3.1
		add(lines, "h", 32.2, far, inside)
		add(lines, "v", inside, studio.v0, 32.2)
	end
	local screen = powder.u0 + 5.2
	add(lines, "h", powder.v0 + 2, powder.u0, screen)
	add(lines, "v", screen, powder.v0, powder.v1)
	local returnU = guest.u0 + 8
	add(lines, "v", returnU, guest.v0, guest.v1)
	-- The partition ends short of the west glazing, leaving the two
	-- halves of the guest suite connected around its free end.
	add(lines, "h", GUEST_INFILL.at, guest.u0, guest.u1)
	add(lines, "h", guest.v0 + 7, returnU, guest.u1)
	for _, r in { R.H03, R.H04 } do
		add(lines, "h", (r.v0 + r.v1) / 2, r.u0, r.u1)
	end
	add(lines, "v", -25, R.H07.v0, R.H07.v1)

	local wet, showers, sauna = R.W03, R.W04, R.W05
	-- Join the backs of the wet cubicles to the enclosing wall. Leave
	-- the common change bench open and the dry connector outside the suite.
	add(lines, "v", sauna.u1, wet.v0, SAUNA_FRONT)
	add(lines, "h", SAUNA_FRONT, wet.u0, sauna.u1)
	add(lines, "v", showers.u0, showers.v0, showers.v1)
	add(lines, "v", (showers.u0 + showers.u1) / 2, showers.v0, showers.v1)
	add(lines, "h", showers.v0, showers.u0, wet.u1)
	add(lines, "h", showers.v1, showers.u0, wet.u1)
	add(lines, "h", CHANGE_FRONT, wet.u0, wet.u0 + 4.5)
	add(lines, "v", wet.u0 + 4.5, showers.v1, wet.v1)
	add(lines, "h", showers.v1, wet.u0 + 4.5, showers.u0)
end

local function connect(lines: Lines, axis: Axis, at: number, centre: number, width: number?)
	local line = assert(lines[axis][at], `ResidenceShell: no wall {axis} at {at}`)
	local half = (width or Rooms.doorMin) / 2
	table.insert(line.doors, { lo = centre - half, hi = centre + half })
end

local function master(lines: Lines)
	for _, opening in Rooms.openings do
		local horizontal = opening.axis == "h"
		local at = if horizontal then opening.v else opening.u
		local centre = if horizontal then opening.u else opening.v
		local width = math.max(opening.width, Rooms.doorMin)
		if not horizontal and (at == R.H03.u0 or at == R.H04.u0) and centre < R.H03.v1 then
			-- Separate clean and dirty compartments each receive a door below.
			continue
		elseif not horizontal and at == R.W03.u0 then
			centre = (SAUNA_FRONT + CHANGE_FRONT) / 2
			width = CHANGE_FRONT - SAUNA_FRONT - 2 * W
		elseif at == R.P04.u0 and centre > R.P04.v0 and centre < R.P04.v1 then
			centre = 22.9 -- between fridge and preparation counter
		elseif at == R.S02.u0 and centre < R.S02.v1 then
			centre = -30.4 -- below the dining entrance chamfer
		elseif horizontal and at == R.P11.v0 and centre == 0 then
			width = 2 * Rooms.doorMin -- double leaf on the main private axis
		elseif not horizontal and at == R.Q01.u1 and centre > R.Q01.v0 and centre < R.Q01.v1 then
			width = 1.5 -- between the two returns of the guest vestibule
		end
		connect(lines, opening.axis, at, centre, width)
	end
end

local function additional(lines: Lines)
	local function h(u: number, v: number, width: number?)
		connect(lines, "h", v, u, width)
	end
	local function v(u: number, y: number, width: number?)
		connect(lines, "v", u, y, width)
	end
	v(R.P15.u0, 15)
	v(R.P15.u1, 15)
	v(R.P12.u0, 27.4)
	v(51.5, 17.5)
	h(30.85, 37.1)
	h(34.5, 37.1)
	for _, studio in { R.P13, R.P14 } do
		local far = if studio == R.P13 then studio.u0 else studio.u1
		v(far - math.sign(far) * 3.1, 30.1)
	end

	local guest = R.Q01
	h(-32, R.Q02.v0)
	h(-32, R.Q03.v1)
	v(R.Q04.u1, 35)
	v(R.Q05.u1, 10)
	v(guest.u0 + 8, guest.v0 + 6, 1.5)
	h(guest.u0 + 10.4, GUEST_INFILL.at)
	h(guest.u0 + 10.4, guest.v0 + 7)
	for _, y in { 1, 3 } do
		v(R.A07.u0 + 5.2, R.A07.v0 + y, 1.5)
	end
	h(31, R.S03.v0)
	h(56, R.S01.v0)
	v(R.H06.u1, (R.H06.v0 + R.H06.v1) / 2)
	h(-22, R.H06B.v1)
	h(-22, R.H06B.v0)
	for _, r in { R.H03, R.H04 } do
		local offset = (r.v1 - r.v0) / 4
		v(r.u0, r.v0 + offset)
		v(r.u0, r.v1 - offset)
	end

	local wet, showers = R.W03, R.W04
	v(R.W01.u1, wet.v0 + 1.2, 1.5)
	v(R.W06.u0, -25)
	h(-24, R.W06.v1)
	h(wet.u0 + 1.9, SAUNA_FRONT, 1.5)
	v(showers.u0, wet.v0 + 3.6, 1.5)
	v(wet.u0 + 4.5, -17.4, 1.5)
	v(wet.u1, -17.95, 1.5)
	h(wet.u0 + 9.6, showers.v1, 1.5)
	for _, x in { 1.3, 3.5 } do
		h(wet.u0 + x, CHANGE_FRONT, 1.5)
	end
end

local function byStart(a: Span, b: Span): boolean
	return a.lo < b.lo
end

local function union(line: Line)
	table.sort(line.spans, byStart)
	table.sort(line.doors, byStart)
	local merged: { Span } = {}
	for _, span in line.spans do
		local prev = merged[#merged]
		if prev ~= nil and span.lo <= prev.hi then
			prev.hi = math.max(prev.hi, span.hi)
		else
			table.insert(merged, span)
		end
	end
	line.spans = merged
end

local function make(): Lines
	local lines: Lines = { h = {}, v = {} }
	boundaries(lines)
	interiors(lines)
	master(lines)
	additional(lines)
	for _, group in { lines.h, lines.v } do
		for _, line in group do
			union(line)
		end
	end
	return lines
end

-- Surveying the installed doorway also needs its neighbouring pocket.
local function guest(previous: boolean): Line
	local line = make().h[GUEST_INFILL.at]
	if previous then
		table.insert(line.doors, 1, { lo = GUEST_INFILL.lo, hi = GUEST_INFILL.hi })
	end
	return line
end

return table.freeze({
	make = make,
	envelope = envelope,
	chamber = chamber,
	between = between,
	guest = guest,
	guestInfill = GUEST_INFILL,
})
