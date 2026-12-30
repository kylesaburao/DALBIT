--!strict
-- R031 fixed enclosure. GUST owns the actual glass. This shell frames the
-- clear apertures against it, with wall thickness kept inside the survey.
local N = require("./ResidenceNative")
local Rooms = require("./ResidenceRooms")
local Plan = require("./ResidenceShellPlan")
local Skin = require("./ResidenceShellSkin")
local Kit, P, SCALE = N.Kit, N.P, N.MetresPerStud
local K, R = Kit.Residence, Rooms.byId
local BASE_NAME, WALL_NAME = "StoneBase", "Partition"
local FRAMES = "ViewFrames"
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
	run(parent, BASE_NAME, points, 0, BASE, P.BlackStone, ends)
	run(parent, WALL_NAME, points, BASE, TOP, P.Paving, ends)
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

export type Window = { face: number, lo: number, hi: number, sill: number, head: number }

-- Each group shares one uninterrupted backing wall. North runs toward -U
-- and west toward -V. The west bays stop short of the gym and guest returns.
local function gallery(): { { Window } }
	local function opening(face: number, lo: number, hi: number): Window
		return { face = face, lo = lo, hi = hi, sill = K.NorthSill, head = K.ViewHead }
	end
	local half = 2.8 -- clear half-width between the gallery picture lights
	local function bay(face: number, centre: number): Window
		return opening(face, centre - half, centre + half)
	end
	return {
		{ bay(1, -42), bay(1, -32), bay(1, -23), bay(1, 23), bay(1, 32), bay(1, 42) },
		{ bay(5, -42), bay(5, -32), bay(5, -23) },
		{ bay(5, 23), bay(5, 42) },
		{ opening(7, -15, -6.5) },
		{ opening(7, 24.5, 30) },
	}
end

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
	for _, bays in gallery() do
		for _, w in bays do
			table.insert(schedule, w)
		end
	end
	table.sort(schedule, function(a, b)
		if a.face == b.face then
			return a.lo < b.lo
		end
		return a.face < b.face
	end)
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

local function centreLines(): Polygon
	local ring: Polygon = {}
	local along = HALF * (SQRT2 - 1)
	for _, p in GLASS do
		table.insert(ring, {
			p[1] - math.sign(p[1]) * (if math.abs(p[1]) == U then HALF else along),
			p[2] - math.sign(p[2]) * (if math.abs(p[2]) == V then HALF else along),
		})
	end
	return ring
end

local function faceLine(ring: Polygon, face: number): (Point, (number) -> Point)
	local a, b = ring[face], ring[face % #ring + 1]
	local mid = { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }
	return mid, function(x: number): Point
		return between(mid, b, x)
	end
end

local function facade(parent: Instance)
	local m, flush = Kit.chunk(FRAMES)
	local ring = centreLines()
	local path: Polygon = {}
	local first: Polygon? = nil
	local openings = views()
	for face, a in ring do
		table.insert(path, a)
		local _, point = faceLine(ring, face)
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

-- The writer supplies BuildingFrame.cframe(Kit.Building, Kit.Y0). Match both
-- courses in installed space before making any cut, including on a repeat call.
type Course = { part: BasePart, lo: number, hi: number }
local function backing(children: { Instance }, axis: CFrame, bays: { Window }, name: string): Course
	local tol = Kit.Detail.JOINT_TOL * SCALE
	local match: Course? = nil
	for _, part in children do
		if part.Name ~= name or not part:IsA("BasePart") then
			continue
		end
		local pos = axis:PointToObjectSpace(part.Position) * SCALE
		local half = part.Size.X * SCALE / 2
		local lo, hi = pos.X - half, pos.X + half
		if math.abs(pos.Z) > tol or lo >= bays[1].lo - JAMB or hi <= bays[#bays].hi + JAMB then
			continue
		end
		local bottom, top = if name == BASE_NAME then 0 else BASE, if name == BASE_NAME then BASE else TOP
		assert(
			match == nil and part.Anchored and part.Locked and part:GetAttribute(Kit.STRUCTURAL) == true,
			`ResidenceShell: unexpected {name} on face {bays[1].face}`
		)
		assert(
			math.abs(pos.Y - (top + bottom) / 2) <= tol
				and math.abs(part.Size.Y * SCALE - (top - bottom)) <= tol
				and math.abs(part.Size.Z * SCALE - Rooms.wall) <= tol
				and (part.CFrame.RightVector - axis.RightVector).Magnitude * half <= tol,
			`ResidenceShell: misaligned {name} on face {bays[1].face}`
		)
		match = { part = part, lo = lo, hi = hi }
	end
	return assert(match, `ResidenceShell: missing {name} on face {bays[1].face}`)
end

-- Keep the starting length of each existing member, including its mitred
-- joint. Only the new lengths and the frame pieces need placing on site.
local function pierce(parent: Instance, frame: CFrame)
	assert(parent.Name == FRAMES, "ResidenceShell: expected installed ViewFrames")
	local ring, children = centreLines(), parent:GetChildren()
	local existing: { [Instance]: boolean } = {}
	for _, child in children do
		existing[child] = true
	end
	local cuts = {}
	local tol = Kit.Detail.JOINT_TOL * SCALE
	for _, bays in gallery() do
		local face = bays[1].face
		local mid, point = faceLine(ring, face)
		local axis = frame * N.cf(mid[1], mid[2], 0, (face - 1) * 360 / #ring)
		local base = backing(children, axis, bays, BASE_NAME)
		local wall = backing(children, axis, bays, WALL_NAME)
		assert(
			math.abs(base.lo - wall.lo) <= tol and math.abs(base.hi - wall.hi) <= tol,
			`ResidenceShell: unequal courses on face {face}`
		)
		table.insert(cuts, { bays = bays, point = point, base = base, wall = wall })
	end
	for _, cut in cuts do
		local point = cut.point
		for _, course in { cut.base, cut.wall } do
			local part = course.part
			local stop = cut.bays[1].lo - JAMB
			part.Size = Vector3.new((stop - course.lo) / SCALE, part.Size.Y, part.Size.Z)
			part.CFrame *= CFrame.new((stop - course.hi) / (2 * SCALE), 0, 0)
		end
		for i, w in cut.bays do
			window(parent, w, point)
			local nextBay = cut.bays[i + 1]
			local stop = if nextBay ~= nil then nextBay.lo - JAMB else cut.wall.hi
			partition(parent, { point(w.hi + JAMB), point(stop) })
		end
	end
	for _, part in parent:GetChildren() do
		if existing[part] == nil and part:IsA("BasePart") then
			part.CFrame = frame * part.CFrame
			Kit.structural(part)
		end
	end
end

local function build(parent: Instance)
	Skin.build(parent)
	facade(parent)
	walls(parent)
	chamber(parent)
end

return table.freeze({ build = build, views = views, jamb = JAMB, pierce = pierce })
