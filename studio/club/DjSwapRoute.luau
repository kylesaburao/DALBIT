--!strict
-- The way a swapping DJ walks between the stage and the DJ green room (brief 46 item 25), read from the Below section of
-- the Seoul plan: no typed coordinate. Pure: no Roblox API, no Kit, the plan's tables and the values passed in, so the
-- offline test (studio/club/tests/djswaproute.luau) runs it on the real SeoulPlan.
--
-- The body walks these points as Path legs (VenueStageSwaps, ClubAnim.walk) and nothing stops it, so no leg may run through
-- a solid part; the offline test checks every leg against the plan's. The way up, from a waiting spot: the point inside the room level with the
-- door's open leaf's tip; the room's door gate, centred; the point on Gallery A's axis outside it; Gallery A's pit end, stepping up
-- onto the pit's floor; round the Stage spiral on that floor, its stair's plan box plus inset clear (east of it on the
-- gallery's axis, its south-east corner, south of the foot landing); the spiral's foot landing, its flights and landings in
-- order, to its head on the deck; round the deck's lane
-- (DjRotation.ringPath, Lane and Step as the DJs walk between the sets) from the stand nearest the head to the DJ's own; its
-- Stand.
-- The way down is the same reversed.
--
--   DjSwapRoute.PLAN                 -- the plan's names this module reads: its Below section, the Names module, the places
--   DjSwapRoute.Reason.<r>           -- why fromPlan or paths gives nothing
--   DjSwapRoute.fromPlan(below, rows, o) -> (Route?, reason?)
--       -- below: the plan's Below table; rows: SeoulNames.Rows; o: base (added to every z: Root.z), spots (how many waiting
--       -- spots), spacing (between spots), inset (the path agent's radius: the way round the stair's clearance), body (a body's half-width: a spot's clearance from the room's edge and any
--       -- furniture), standStep and agentHeight (the band over the floor a body stands in: a part outside it, or a decor part,
--       -- is no furniture). Spots are on a spacing grid round the room's centre, nearest the centre first, a door's width
--       -- clear of the door and a spacing off the point inside it, each with a straight clear line from that point, past the
--       -- open leaf
--   DjSwapRoute.paths(route, ring, centre, station, spot, cfg) -> (up: Path?, down: Path?, reason?)
--       -- both ways between waiting spot `spot` and the stand `station` (ring: one DJ set's stands as DjRotation's
--       -- counters, in order along the set)
--   DjSwapRoute.length(path, upto, from) -> number
--       -- the flat studs along path's points from..upto, from 1 when not given (a humanoid's WalkSpeed is flat: stairs count
--       -- as their run)
-- A flight's feet run on the treads' line, within half a riser of every tread: the slope a riser over a tread, so the plan's
-- flight with half a tread more at each end, its z0 and z1 there.
-- A Path's points start where the body stands; legs run to points 2..#points. holdBefore: the point by which the door has
-- swung open, before the leaf's arc; releaseAfter: the point at which the door is let go, past it; ready: the last point before the counter (the way up's point
-- to wait on until the counter is free; #points on the way down).
-- Points are plan { x, y, z }, z raised by base. Mirror of studio/club/DjSwapRoute.luau in the project folder.
local DjRotation = require("./DjRotation")

local DjSwapRoute = {}

type Point = DjRotation.Point
type Raw = { [string]: unknown }
type Row = { [number]: unknown }

export type Path = { points: { Point }, holdBefore: number, releaseAfter: number, ready: number }
export type Spot = { at: Point, yaw: number }
-- the door's leaf as the plan builds it: its hinge (a plan point) and width
export type Gate = { hinge: Point, width: number, at: Point, openYaw: number }
export type Route = {
	spots: { Spot },
	-- the point in the room straight in from the door, level with its open leaf's tip
	inside: Point,
	gate: Gate,
	-- from the point on the gallery outside the door to the stair's head
	body: { Point },
}
-- SeoulNames.Rows' parts this module reads
export type Rows = {
	Key: { Models: string, Parts: string, Gates: string, Strings: string },
	Columns: {
		Models: { name: number, parent: number },
		Parts: {
			cx: number,
			cy: number,
			cz: number,
			sx: number,
			sy: number,
			sz: number,
			yaw: number,
			flags: number,
			model: number,
		},
		Gates: { hx: number, hy: number, hz: number, width: number, cx: number, cy: number, openYaw: number },
	},
	Flag: { Decor: string },
}
export type Opts = {
	base: number,
	spots: number,
	spacing: number,
	inset: number,
	body: number,
	standStep: number,
	agentHeight: number,
}

DjSwapRoute.PLAN = table.freeze({
	Below = "Below",
	Names = "SeoulNames",
	Room = "DJ green room",
	Corridor = "Gallery A",
	Stair = "Stage spiral",
})
local PLAN = DjSwapRoute.PLAN

DjSwapRoute.Reason = table.freeze({
	NoRoom = "the plan has no DJ green room with a door",
	NoCorridor = "the plan has no Gallery A",
	NoStair = "the plan has no Stage spiral with flights and landings",
	NoGate = "no gate row stands at the green room's door",
	NoSpots = "the green room has too few clear waiting spots",
	Malformed = "a plan row the route reads is malformed",
})
local REASON = DjSwapRoute.Reason

-- the room record's door sides and fields, each name once
local SIDE = table.freeze({ UMinus = "u-", UPlus = "u+", VMinus = "v-", VPlus = "v+" })
local FIELD = table.freeze({
	Rooms = "Rooms",
	Corridors = "Corridors",
	Stairs = "Stairs",
	name = "name",
	cx = "cx",
	cy = "cy",
	yaw = "yaw",
	w = "w",
	d = "d",
	z = "z",
	doors = "doors",
	side = "side",
	s = "s",
	width = "width",
	a = "a",
	b = "b",
	flights = "flights",
	landings = "landings",
	z0 = "z0",
	z1 = "z1",
	risers = "risers",
})

local function list(t: unknown): { Raw }?
	if type(t) ~= "table" then
		return nil
	end
	return t :: { Raw }
end

-- the record named name in the list t[key]
local function named(t: Raw, key: string, name: string): Raw?
	local records = list(t[key])
	if records == nil then
		return nil
	end
	for _, record in records do
		if record[FIELD.name] == name then
			return record
		end
	end
	return nil
end

local function point(x: unknown, y: unknown, z: unknown, base: number): Point?
	if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
		return nil
	end
	return { x = x, y = y, z = z + base }
end

local function pair(t: unknown, z: unknown, base: number): Point?
	if type(t) ~= "table" then
		return nil
	end
	local xy = t :: Row
	return point(xy[1], xy[2], z, base)
end

local function flatGap(a: Point, b: Point): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

-- the room's door centre: on the side the door names, s along the side, in the room's yaw
local function doorOf(room: Raw): (number?, number?, number?)
	local doors = list(room[FIELD.doors])
	local door = if doors ~= nil then doors[1] else nil
	if door == nil then
		return nil, nil, nil
	end
	local cx, cy, yaw, w, d = room[FIELD.cx], room[FIELD.cy], room[FIELD.yaw], room[FIELD.w], room[FIELD.d]
	local side, s, width = door[FIELD.side], door[FIELD.s], door[FIELD.width]
	if
		type(cx) ~= "number"
		or type(cy) ~= "number"
		or type(yaw) ~= "number"
		or type(w) ~= "number"
		or type(d) ~= "number"
		or type(s) ~= "number"
		or type(width) ~= "number"
	then
		return nil, nil, nil
	end
	local u, v = 0, 0
	if side == SIDE.VMinus or side == SIDE.VPlus then
		u, v = s, if side == SIDE.VMinus then -d / 2 else d / 2
	elseif side == SIDE.UMinus or side == SIDE.UPlus then
		u, v = if side == SIDE.UMinus then -w / 2 else w / 2, s
	else
		return nil, nil, nil
	end
	local c, n = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	return cx + u * c - v * n, cy + u * n + v * c, width
end

-- the gate row at the door: the nearest on the room's floor, within a door's width
local function gateAt(below: Raw, rows: Rows, x: number, y: number, width: number, z: number, base: number): Gate?
	local gates = below[rows.Key.Gates]
	if type(gates) ~= "table" then
		return nil
	end
	local P = rows.Columns.Gates
	local best: Row? = nil
	local bestGap = width
	for _, row in gates :: { Row } do
		local cx, cy = row[P.cx], row[P.cy]
		if row[P.hz] == z and type(cx) == "number" and type(cy) == "number" then
			local gap = math.sqrt((cx - x) ^ 2 + (cy - y) ^ 2)
			if gap <= bestGap then
				best, bestGap = row, gap
			end
		end
	end
	if best == nil then
		return nil
	end
	local hinge = point(best[P.hx], best[P.hy], best[P.hz], base)
	local at = point(best[P.cx], best[P.cy], best[P.hz], base)
	local leaf, openYaw = best[P.width], best[P.openYaw]
	if hinge == nil or at == nil or type(leaf) ~= "number" or type(openYaw) ~= "number" then
		return nil
	end
	return { hinge = hinge, width = leaf, at = at, openYaw = openYaw }
end

type Box = { x0: number, y0: number, x1: number, y1: number }

-- adds p to points; a point on the last one's plan spot takes its place (a step onto a floor has no run of its own)
local function push(points: { Point }, p: Point)
	local n = #points
	if n > 0 and flatGap(points[n], p) == 0 then
		points[n] = p
	else
		table.insert(points, p)
	end
end

-- adds flight's walking line to line: its plan ends with half a tread more each way (a flight with no run keeps tread, the
-- last flight's, along the way it is come to); the tread it has, or nil when malformed
local function pushFlight(line: { Point }, flight: Raw, tread: number, base: number): number?
	local a, b = pair(flight[FIELD.a], flight[FIELD.z0], base), pair(flight[FIELD.b], flight[FIELD.z1], base)
	local risers = flight[FIELD.risers]
	if a == nil or b == nil or type(risers) ~= "number" then
		return nil
	end
	local run = flatGap(a, b)
	local from = if run > 0 then a else line[#line]
	local to = if run > 0 then b else a
	local gap = flatGap(from, to)
	local dx, dy = (to.x - from.x) / gap, (to.y - from.y) / gap
	local own = if risers > 1 then run / (risers - 1) else tread
	local half = own / 2
	table.insert(line, { x = a.x - dx * half, y = a.y - dy * half, z = a.z })
	table.insert(line, { x = b.x + dx * half, y = b.y + dy * half, z = b.z })
	return own
end

-- the stair's walking line from its foot landing to its head, or nil
local function stairLine(stair: Raw, base: number): { Point }?
	local flights, landings = list(stair[FIELD.flights]), list(stair[FIELD.landings])
	if flights == nil or landings == nil or #flights == 0 or #landings == 0 then
		return nil
	end
	local line: { Point } = {}
	local tread = 0
	for i = 1, math.max(#landings, #flights) do
		local landing = landings[i]
		if landing ~= nil then
			local p = point(landing[FIELD.cx], landing[FIELD.cy], landing[FIELD.z], base)
			if p == nil then
				return nil
			end
			push(line, p)
		end
		local flight = flights[i]
		if flight ~= nil then
			local own = pushFlight(line, flight, tread, base)
			if own == nil then
				return nil
			end
			tread = own
		end
	end
	return line
end

-- the plan box of the stair's landings and flights, or nil when one is malformed
local function stairBox(stair: Raw): Box?
	local flights, landings = list(stair[FIELD.flights]), list(stair[FIELD.landings])
	if flights == nil or landings == nil then
		return nil
	end
	local box: Box = { x0 = math.huge, y0 = math.huge, x1 = -math.huge, y1 = -math.huge }
	local function grow(x: unknown, y: unknown, hx: unknown, hy: unknown): boolean
		if type(x) ~= "number" or type(y) ~= "number" or type(hx) ~= "number" or type(hy) ~= "number" then
			return false
		end
		box.x0, box.y0 = math.min(box.x0, x - hx), math.min(box.y0, y - hy)
		box.x1, box.y1 = math.max(box.x1, x + hx), math.max(box.y1, y + hy)
		return true
	end
	for _, l in landings do
		local w, d, yaw = l[FIELD.w], l[FIELD.d], l[FIELD.yaw]
		if type(w) ~= "number" or type(d) ~= "number" or type(yaw) ~= "number" then
			return nil
		end
		local c, n = math.abs(math.cos(math.rad(yaw))), math.abs(math.sin(math.rad(yaw)))
		if not grow(l[FIELD.cx], l[FIELD.cy], (w * c + d * n) / 2, (w * n + d * c) / 2) then
			return nil
		end
	end
	return box
end

-- the way from the pit end (a point on the pit's floor) round the stair's box, inset clear, to south of the foot landing
local function roundStair(pit: Point, foot: Point, box: Box, inset: number): { Point }
	local east, south = box.x1 + inset, box.y0 - inset
	return {
		{ x = east, y = pit.y, z = foot.z },
		{ x = east, y = south, z = foot.z },
		{ x = foot.x, y = south, z = foot.z },
	}
end

-- the gallery point nearest (x, y), on the corridor's axis, and its pit end
local function corridorLine(corridor: Raw, x: number, y: number, base: number): (Point?, Point?)
	local z = corridor[FIELD.z]
	local a, b = pair(corridor[FIELD.a], z, base), pair(corridor[FIELD.b], z, base)
	if a == nil or b == nil then
		return nil, nil
	end
	local dx, dy = b.x - a.x, b.y - a.y
	local t = math.clamp(((x - a.x) * dx + (y - a.y) * dy) / (dx * dx + dy * dy), 0, 1)
	return { x = a.x + t * dx, y = a.y + t * dy, z = a.z }, a
end

-- the model rows under the room's model (named name): a set of their indices
local function roomModels(below: Raw, rows: Rows, strings: { string }, name: string): { [number]: boolean }
	local set: { [number]: boolean } = {}
	local models = below[rows.Key.Models]
	if type(models) ~= "table" then
		return set
	end
	local P = rows.Columns.Models
	for i, row in models :: { Row } do
		local index, parent = row[P.name], row[P.parent]
		local isRoom = type(index) == "number" and strings[index] == name
		if isRoom or (type(parent) == "number" and set[parent]) then
			set[i] = true
		end
	end
	return set
end

-- the furniture's plan boxes: the solid parts of the room's models in the band a body stands in
local function furniture(below: Raw, rows: Rows, floor: number, name: string, o: Opts): { Box }
	local out: { Box } = {}
	local strings, parts = below[rows.Key.Strings], below[rows.Key.Parts]
	if type(strings) ~= "table" or type(parts) ~= "table" then
		return out
	end
	local names = strings :: { string }
	local models = roomModels(below, rows, names, name)
	local P = rows.Columns.Parts
	for _, row in parts :: { { number } } do
		local flags = names[row[P.flags]]
		if models[row[P.model]] and (flags == nil or string.find(flags, rows.Flag.Decor, 1, true) == nil) then
			local half = row[P.sz] / 2
			local bottom, top = row[P.cz] - half, row[P.cz] + half
			if top > floor + o.standStep and bottom < floor + o.agentHeight then
				local c, n = math.abs(math.cos(math.rad(row[P.yaw]))), math.abs(math.sin(math.rad(row[P.yaw])))
				local hx = (row[P.sx] * c + row[P.sy] * n) / 2
				local hy = (row[P.sx] * n + row[P.sy] * c) / 2
				table.insert(out, {
					x0 = row[P.cx] - hx,
					y0 = row[P.cy] - hy,
					x1 = row[P.cx] + hx,
					y1 = row[P.cy] + hy,
				})
			end
		end
	end
	return out
end

-- the plan box of the door's leaf swung open
local function openLeaf(gate: Gate): Box
	local yaw = math.atan2(gate.at.y - gate.hinge.y, gate.at.x - gate.hinge.x) + math.rad(gate.openYaw)
	local tipX, tipY = gate.hinge.x + gate.width * math.cos(yaw), gate.hinge.y + gate.width * math.sin(yaw)
	return {
		x0 = math.min(gate.hinge.x, tipX),
		y0 = math.min(gate.hinge.y, tipY),
		x1 = math.max(gate.hinge.x, tipX),
		y1 = math.max(gate.hinge.y, tipY),
	}
end

-- whether (x, y) stands clear studs off box
local function clearOf(box: Box, x: number, y: number, clear: number): boolean
	return x <= box.x0 - clear or x >= box.x1 + clear or y <= box.y0 - clear or y >= box.y1 + clear
end

-- whether the straight line from a to b stays clear studs off every box, a sample every clear / 2 studs
local function lineClear(a: Point, b: Point, boxes: { Box }, clear: number): boolean
	local samples = math.max(1, math.ceil(flatGap(a, b) * 2 / clear))
	for k = 0, samples do
		local t = k / samples
		local x, y = a.x + t * (b.x - a.x), a.y + t * (b.y - a.y)
		for _, box in boxes do
			if not clearOf(box, x, y, clear) then
				return false
			end
		end
	end
	return true
end

-- count spots on a spacing grid round the room's centre, body clear of its edges and every box, a door's width clear of the
-- door, a spacing off inside and in a straight clear line from it (past the open leaf); nil when too few
local function waitingSpots(room: Raw, boxes: { Box }, gate: Gate, inside: Point, floor: number, o: Opts): { Spot }?
	local cx, cy, w, d, yaw = room[FIELD.cx], room[FIELD.cy], room[FIELD.w], room[FIELD.d], room[FIELD.yaw]
	if
		type(cx) ~= "number"
		or type(cy) ~= "number"
		or type(w) ~= "number"
		or type(d) ~= "number"
		or type(yaw) ~= "number"
	then
		return nil
	end
	local c, n = math.abs(math.cos(math.rad(yaw))), math.abs(math.sin(math.rad(yaw)))
	local halfX, halfY = (w * c + d * n) / 2 - o.body, (w * n + d * c) / 2 - o.body
	local onWay = table.clone(boxes)
	table.insert(onWay, openLeaf(gate))
	local found: { Point } = {}
	for i = -math.floor(halfX / o.spacing), math.floor(halfX / o.spacing) do
		for j = -math.floor(halfY / o.spacing), math.floor(halfY / o.spacing) do
			local x, y = cx + i * o.spacing, cy + j * o.spacing
			local p = { x = x, y = y, z = floor + o.base }
			if
				flatGap(p, gate.at) >= gate.width
				and flatGap(p, inside) >= o.spacing
				and lineClear(inside, p, onWay, o.body)
			then
				table.insert(found, p)
			end
		end
	end
	if #found < o.spots then
		return nil
	end
	table.sort(found, function(p: Point, q: Point): boolean
		local a, b = (p.x - cx) ^ 2 + (p.y - cy) ^ 2, (q.x - cx) ^ 2 + (q.y - cy) ^ 2
		if a ~= b then
			return a < b
		end
		return if p.x ~= q.x then p.x < q.x else p.y < q.y
	end)
	local spots: { Spot } = {}
	for i = 1, o.spots do
		local p = found[i]
		table.insert(spots, { at = p, yaw = math.atan2(cy - p.y, cx - p.x) })
	end
	return spots
end

function DjSwapRoute.fromPlan(below: unknown, rows: Rows, o: Opts): (Route?, string?)
	if type(below) ~= "table" then
		return nil, REASON.Malformed
	end
	local t = below :: Raw
	local room = named(t, FIELD.Rooms, PLAN.Room)
	if room == nil then
		return nil, REASON.NoRoom
	end
	local doorX, doorY, width = doorOf(room)
	local floor = room[FIELD.z]
	if doorX == nil or doorY == nil or width == nil or type(floor) ~= "number" then
		return nil, REASON.NoRoom
	end
	local gate = gateAt(t, rows, doorX, doorY, width, floor, o.base)
	if gate == nil then
		return nil, REASON.NoGate
	end
	local corridor = named(t, FIELD.Corridors, PLAN.Corridor)
	if corridor == nil then
		return nil, REASON.NoCorridor
	end
	local outside, pitEnd = corridorLine(corridor, gate.at.x, gate.at.y, o.base)
	if outside == nil or pitEnd == nil then
		return nil, REASON.NoCorridor
	end
	local stair = named(t, FIELD.Stairs, PLAN.Stair)
	local line = if stair ~= nil then stairLine(stair, o.base) else nil
	local box = if stair ~= nil then stairBox(stair) else nil
	if line == nil or box == nil then
		return nil, REASON.NoStair
	end
	local foot = line[1]
	local body = { outside, pitEnd, { x = pitEnd.x, y = pitEnd.y, z = foot.z } }
	for _, p in roundStair(pitEnd, foot, box, o.inset) do
		table.insert(body, p)
	end
	for _, p in line do
		table.insert(body, p)
	end
	-- straight through the door: the point inside on outside's line, level with the open leaf's tip
	local past = gate.width / flatGap(gate.at, outside)
	local inside = {
		x = gate.at.x + (gate.at.x - outside.x) * past,
		y = gate.at.y + (gate.at.y - outside.y) * past,
		z = gate.at.z,
	}
	local spots = waitingSpots(room, furniture(t, rows, floor, PLAN.Room, o), gate, inside, floor, o)
	if spots == nil then
		return nil, REASON.NoSpots
	end
	return { spots = spots, inside = inside, gate = gate, body = body }, nil
end

-- the stand in ring nearest p: its station
local function nearestStation(ring: { DjRotation.Counter }, p: Point): string?
	local best: string? = nil
	local bestGap = math.huge
	for _, c in ring do
		local gap = flatGap(c.Stand, p)
		if gap < bestGap then
			best, bestGap = c.Station, gap
		end
	end
	return best
end

function DjSwapRoute.paths(
	route: Route,
	ring: { DjRotation.Counter },
	centre: Point,
	station: string,
	spot: number,
	cfg: DjRotation.PathCfg
): (Path?, Path?, string?)
	local head = route.body[#route.body]
	local nearest = nearestStation(ring, head)
	if nearest == nil then
		return nil, nil, DjRotation.REASON.UNKNOWN_STATION
	end
	local lane, why = DjRotation.ringPath(ring, centre, station, nearest, cfg)
	if lane == nil then
		return nil, nil, why
	end
	local points: { Point } = { route.spots[spot].at, route.inside, route.gate.at }
	for _, p in route.body do
		table.insert(points, p)
	end
	-- the ring path runs Stand, lane..., the nearest's Stand: up it runs the lane back from the head, then the DJ's Stand
	for i = #lane - 1, 2, -1 do
		table.insert(points, lane[i])
	end
	table.insert(points, lane[1])
	local n = #points
	local reversed: { Point } = {}
	for i = n, 1, -1 do
		table.insert(reversed, points[i])
	end
	local INSIDE, OUTSIDE = 2, 4 -- the way up's points either side of the door
	return { points = points, holdBefore = INSIDE, releaseAfter = OUTSIDE, ready = n - 1 },
		{ points = reversed, holdBefore = n + 1 - OUTSIDE, releaseAfter = n + 1 - INSIDE, ready = n },
		nil
end

function DjSwapRoute.length(path: Path, upto: number, from: number?): number
	local total = 0
	for i = (if from ~= nil then from else 1) + 1, upto do
		total += flatGap(path.points[i - 1], path.points[i])
	end
	return total
end

return table.freeze(DjSwapRoute)
