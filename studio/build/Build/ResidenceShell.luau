--!strict
-- R031 fixed enclosure. GUST owns the actual glass. This shell frames the
-- clear apertures against it, with wall thickness kept inside the survey.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local Plan = require("./ResidenceShellPlan")
local Skin = require("./ResidenceShellSkin")
local Kit, P, SCALE = N.Kit, N.P, N.MetresPerStud
local K, R = Kit.Residence, Rooms.byId
local HALF, TOP = Rooms.wall / 2, Rooms.galleryCeiling
local FRAME = Kit.Detail.BRASS_LINE_D * SCALE
local JAMB = Kit.Detail.BRASS_LINE * SCALE
local BASE = Kit.Detail.SKIRTING_H * SCALE
local GLASS = Rooms.innerGlass
local U, V = GLASS[3][1], GLASS[5][2]
local SQRT2 = math.sqrt(2)
type Point = { number }
type Polygon = Rooms.Polygon
type Finish = N.Finish
type Span = Plan.Span
type Abut = { abut: number, across: { number } }
type Ends = { start: Abut?, finish: Abut? }
local function abut(u: number, v: number): Abut
	local x, y = N.xyz(0, 0, 0)
	local a, b = N.xyz(u, v, 0)
	return { abut = Rooms.wall / SCALE, across = { a - x, b - y, 0 } }
end

local function run(parent: Instance, name: string, points: Polygon, lo: number, hi: number, finish: Finish, ends: Ends?)
	local path = {}
	for _, p in points do
		local x, y = N.xyz(p[1], p[2], 0)
		table.insert(path, { x, y })
	end
	local _, _, z0 = N.xyz(0, 0, lo)
	local _, _, z1 = N.xyz(0, 0, hi)
	Kit.run(parent, name, path, { across = Rooms.wall / SCALE, z0 = z0, z1 = z1 }, finish, ends)
end

local function partition(parent: Instance, points: Polygon, ends: Ends?)
	run(parent, "StoneBase", points, 0, BASE, P.BlackStone, ends)
	run(parent, "Partition", points, BASE, TOP, P.Paving, ends)
end

local function between(a: Point, b: Point, metres: number): Point
	local x, y = b[1] - a[1], b[2] - a[2]
	local factor = metres / math.sqrt(x * x + y * y)
	return { a[1] + factor * x, a[2] + factor * y }
end

local function doorway(parent: Instance, a: Point, b: Point)
	local head = Rooms.doorHead
	local start, stop = between(a, b, -JAMB), between(b, a, -JAMB)
	run(parent, "DoorJamb", { start, a }, 0, head, P.Oak)
	run(parent, "DoorJamb", { b, stop }, 0, head, P.Oak)
	run(parent, "BronzeHead", { start, stop }, head, head + FRAME, P.Fin)
	run(parent, "DoorHead", { start, stop }, head + FRAME, head + JAMB, P.Oak)
	run(parent, "Overdoor", { start, stop }, head + JAMB, TOP, P.Paving)
end

-- Use the same door edges for the clear opening, jambs and both adjoining
-- solid members. A service division can have several independent entrances.
local function member(parent: Instance, line: Plan.Line, lo: number, hi: number): number
	local function point(x: number): Point
		return if line.axis == "h" then { x, line.at } else { line.at, x }
	end
	local count = 0
	local function solid(stop: number)
		assert(
			stop >= lo - Kit.Detail.JOINT_TOL * SCALE,
			`ResidenceShell: {line.axis} {line.at} insufficient return {lo}..{stop}`
		)
		if stop > lo + Kit.Detail.JOINT_TOL * SCALE then
			partition(parent, { point(lo), point(stop) })
		end
	end
	for _, door in line.doors do
		if door.lo >= lo and door.hi <= hi then
			solid(door.lo - JAMB)
			doorway(parent, point(door.lo), point(door.hi))
			lo = door.hi + JAMB
			count += 1
		end
	end
	solid(hi)
	return count
end

local function vertical(parent: Instance, line: Plan.Line, span: Span, sorted: { Plan.Line }): number
	local cursor, stop = span.lo, span.hi
	local count = 0
	for _, cross in sorted do
		if cross.at < span.lo or cross.at > stop then
			continue
		end
		for _, band in cross.spans do
			if band.lo <= line.at and band.hi >= line.at then
				if cross.at - HALF > cursor then
					count += member(parent, line, cursor, cross.at - HALF)
				end
				cursor = cross.at + HALF
				break
			end
		end
	end
	if cursor < stop then
		count += member(parent, line, cursor, stop)
	end
	return count
end

local function ordered(group: { [number]: Plan.Line }): { Plan.Line }
	local lines = {}
	for _, line in group do
		table.insert(lines, line)
	end
	table.sort(lines, function(a, b)
		return a.at < b.at
	end)
	return lines
end

-- The west mitres turn one wall thickness onto both adjoining tangents.
-- The daily room and dining diagonals end in the long shared kitchen wall.
local function corners(parent: Instance, lines: Plan.Lines)
	local function shorten(axis: Plan.Axis, at: number, x: number, delta: number)
		for _, span in lines[axis][at].spans do
			if span.lo == x then
				span.lo += delta
				return
			elseif span.hi == x then
				span.hi += delta
				return
			end
		end
		error("ResidenceShell: missing corner")
	end
	for _, sign in { -1, 1 } do
		local west = if sign > 0 then R.Q04.poly else R.W01.poly
		local a, b = if sign > 0 then west[3] else west[1], if sign > 0 then west[4] else west[5]
		shorten("h", a[2], a[1], Rooms.wall + HALF)
		shorten("v", b[1], b[2], -sign * Rooms.wall)
		partition(parent, { { a[1] + Rooms.wall, a[2] }, a, b, { b[1], b[2] - sign * Rooms.wall } })
		local p, q = R.P05.poly[1], R.P05.poly[2]
		local y = sign * p[2]
		shorten("v", p[1], y, sign * Rooms.wall)
		partition(
			parent,
			{ { p[1], y + sign * Rooms.wall }, { p[1], y }, { q[1], sign * q[2] } },
			{ finish = abut(1, 0) }
		)
	end
end

local function walls(parent: Instance)
	local m, flush = Kit.chunk("Partitions")
	local lines = Plan.make()
	corners(m, lines)
	local horizontal = ordered(lines.h)
	for _, line in horizontal do
		local count = 0
		for _, span in line.spans do
			count += member(
				m,
				line,
				math.max(-U + Rooms.wall, span.lo - HALF),
				math.min(U - Rooms.wall, span.hi + HALF)
			)
		end
		assert(count == #line.doors, `ResidenceShell: missed horizontal door at {line.at}`)
	end
	for _, line in ordered(lines.v) do
		local count = 0
		for _, span in line.spans do
			count += vertical(m, line, span, horizontal)
		end
		assert(count == #line.doors, `ResidenceShell: missed vertical door at {line.at}`)
	end
	Kit.structural(flush(parent))
end

-- The sleeping chamber sits square to the diagonal view. Its back turn is
-- mitred and the offset opening lands behind the console.
local function chamber(parent: Instance)
	local m, flush = Kit.chunk("SleepingChamber")
	local p = Rooms.sleep
	local glassSet = (p[1][1] + p[1][2] - GLASS[4][1] - GLASS[4][2]) / SQRT2 + Rooms.wall
	local endA, endB = between(p[1], p[5], glassSet), between(p[2], p[3], glassSet)
	local centre = between(p[5], p[4], math.sqrt((p[1][1] - p[2][1]) ^ 2 + (p[1][2] - p[2][2]) ^ 2) / 2)
	local a, b = between(centre, p[5], 0.2), between(centre, p[5], 1.7)
	local c, d = between(p[1], p[5], 3), between(p[1], p[5], 5)
	partition(m, { endB, p[3] }, { finish = abut(0, 1) })
	partition(m, { p[4], between(a, p[4], JAMB) }, { start = abut(0, 1) })
	partition(m, { between(b, p[5], JAMB), p[5], between(d, p[5], JAMB) })
	partition(m, { between(c, p[1], JAMB), endA })
	doorway(m, a, b)
	doorway(m, c, d)
	Kit.structural(flush(parent))
end

type Window = { face: number, lo: number, hi: number, sill: number, head: number }
-- Counterclockwise station from each face midpoint. East returns stop before
-- the shoulders, and north views between the existing loggia jambs.
local function views(): { Window }
	local schedule: { Window } = {}
	local function add(face: number, lo: number, hi: number, sill: number, head: number)
		table.insert(schedule, { face = face, lo = lo, hi = hi, sill = sill, head = head })
	end
	local half = K.DiagonalWidth / 2
	add(2, -half, half, K.ViewSill, K.EastHead)
	add(3, -31.5, -26, K.EastSill, K.EastHead)
	add(3, -22.5, -9, K.EastSill, K.EastHead)
	add(3, -K.LoggiaWidth / 2, K.LoggiaWidth / 2, K.EastSill, K.EastHead)
	add(3, 9, 22.5, K.EastSill, K.EastHead)
	add(3, 26, 31.5, K.EastSill, K.ViewHead)
	add(4, -half, half, K.ViewSill, K.ViewHead)
	add(5, -K.StudioOuter, -K.StudioInner, K.NorthSill, K.ViewHead)
	add(5, K.StudioInner, K.StudioOuter, K.NorthSill, K.ViewHead)
	add(7, -28, -20, K.ViewSill, K.ViewHead)
	add(7, 8, 18, K.ViewSill, K.ViewHead)
	return schedule
end

local function window(parent: Instance, w: Window, point: (number) -> Point)
	local function piece(name: string, lo: number, hi: number, bottom: number, top: number, finish: Finish)
		run(parent, name, { point(lo), point(hi) }, bottom, top, finish)
	end
	local a, b = w.lo, w.hi
	piece("WindowSill", a - FRAME, b + FRAME, 0, w.sill - FRAME, P.BlackStone)
	piece("SillCap", a - FRAME, b + FRAME, w.sill - FRAME, w.sill, P.Fin)
	piece("BlindPocket", a - FRAME, b + FRAME, w.head, w.head + JAMB, P.Fin)
	piece("WindowHead", a - FRAME, b + FRAME, w.head + JAMB, TOP, P.Oak)
	piece("OakReveal", a - JAMB, a - FRAME, 0, TOP, P.Oak)
	piece("OakReveal", b + FRAME, b + JAMB, 0, TOP, P.Oak)
	piece("GlazingBar", a - FRAME, a, w.sill, w.head, P.Fin)
	piece("GlazingBar", b, b + FRAME, w.sill, w.head, P.Fin)
end

local function facade(parent: Instance)
	local m, flush = Kit.chunk("ViewFrames")
	local ring: Polygon = {}
	local along = HALF * (SQRT2 - 1)
	for _, p in GLASS do
		table.insert(ring, {
			p[1] - math.sign(p[1]) * (if math.abs(p[1]) == U then HALF else along),
			p[2] - math.sign(p[2]) * (if math.abs(p[2]) == V then HALF else along),
		})
	end
	local path: Polygon = {}
	local first: Polygon? = nil
	local openings = views()
	for face, a in ring do
		table.insert(path, a)
		local b = ring[face % #ring + 1]
		local mid = { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }
		local function point(x: number): Point
			return between(mid, b, x)
		end
		for _, w in openings do
			if w.face == face then
				table.insert(path, point(w.lo - JAMB))
				if first == nil then
					first = path
				else
					partition(m, path)
				end
				window(m, w, point)
				path = { point(w.hi + JAMB) }
			end
		end
	end
	for _, p in assert(first, "ResidenceShell: empty aperture schedule") do
		table.insert(path, p)
	end
	partition(m, path)
	Kit.structural(flush(parent))
end

local function build(parent: Instance)
	Skin.build(parent)
	facade(parent)
	walls(parent)
	chamber(parent)
end

return table.freeze({ build = build })
