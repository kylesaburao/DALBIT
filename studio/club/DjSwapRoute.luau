--!strict
-- The way a swapping DJ walks between the stage and the DJ green room (brief 46 item 25), read from the Below section of
-- the Seoul plan: no typed coordinate. Pure: no Roblox API, no Kit, the plan's tables and the values passed in, so the
-- offline test (studio/club/tests/djswaproute.luau) runs it on the real SeoulPlan.
--
-- The way up, from a waiting spot: the room's door gate; the point on Gallery A's axis outside it; points along the gallery no
-- more than the walk's Step apart, so a failed leg there costs one Step; Gallery A's pit end, clear of the pit's threshold; the
-- Stage spiral's foot landing, its flights' ends and landings in order, to its head on the deck; round the deck's lane
-- (DjRotation.ringPath, Lane and Step as the headliner walks) from the counter nearest the head to the DJ's own; its Stand.
-- The way down is the same reversed.
--
--   DjSwapRoute.PLAN                 -- the plan's names this module reads: its Below section, the Names module, the places
--   DjSwapRoute.Reason.<r>           -- why fromPlan or paths gives nothing
--   DjSwapRoute.fromPlan(below, rows, o) -> (Route?, reason?)
--       -- below: the plan's Below table; rows: SeoulNames.Rows; o: base (added to every z: Root.z), spots (how many waiting
--       -- spots), spacing (between spots), inset (the path agent's radius: a spot's clearance from the room's edge and any
--       -- furniture), reach (how short of a point a walk stops; the pit end stands inset + reach into the gallery, so a body
--       -- arriving from either side stands the agent's radius clear of the threshold's low parts), standStep
--       -- and agentHeight (the band over the floor a body stands in: a part outside it, or a decor part, is no furniture).
--       -- Spots are on a spacing grid round the room's centre, nearest the centre first, a door's width clear of the door
--   DjSwapRoute.paths(route, ring, centre, station, spot, cfg) -> (up: Path?, down: Path?, reason?)
--       -- both ways between waiting spot `spot` and the counter `station` (ring: DjRotation's counters in ring order)
--   DjSwapRoute.length(path, upto) -> number
--       -- the flat studs along path's points 1..upto (a humanoid's WalkSpeed is flat: stairs count as their run)
-- A Path's points start where the body stands; legs run to points 2..#points. holdBefore: the leg before which the door
-- is held open; releaseAfter: the leg after which it is let go; ready: the last point before the counter (the way up's point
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
export type Gate = { hinge: Point, width: number, at: Point }
export type Route = {
	spots: { Spot },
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
		Gates: { hx: number, hy: number, hz: number, width: number, cx: number, cy: number },
	},
	Flag: { Decor: string },
}
export type Opts = {
	base: number,
	spots: number,
	spacing: number,
	inset: number,
	reach: number,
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

local GALLERY_LEG = 1 -- route.body's leg along the gallery: from its first point, outside the door, to the pit end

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
	local leaf = best[P.width]
	if hinge == nil or at == nil or type(leaf) ~= "number" then
		return nil
	end
	return { hinge = hinge, width = leaf, at = at }
end

-- adds p to points; a point on the last one's plan spot takes its place (a step onto a floor has no run of its own)
local function push(points: { Point }, p: Point)
	local n = #points
	if n > 0 and flatGap(points[n], p) == 0 then
		points[n] = p
	else
		table.insert(points, p)
	end
end

-- the stair's walking line from its foot landing to its head, or nil
local function stairLine(stair: Raw, base: number): { Point }?
	local flights, landings = list(stair[FIELD.flights]), list(stair[FIELD.landings])
	if flights == nil or landings == nil or #flights == 0 or #landings == 0 then
		return nil
	end
	local line: { Point } = {}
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
			local a, b = pair(flight[FIELD.a], flight[FIELD.z0], base), pair(flight[FIELD.b], flight[FIELD.z1], base)
			if a == nil or b == nil then
				return nil
			end
			push(line, a)
			push(line, b)
		end
	end
	return line
end

-- the gallery point nearest (x, y), on the corridor's axis, and its pit end, clear studs along the axis from its first end
local function corridorLine(corridor: Raw, x: number, y: number, clear: number, base: number): (Point?, Point?)
	local z = corridor[FIELD.z]
	local a, b = pair(corridor[FIELD.a], z, base), pair(corridor[FIELD.b], z, base)
	if a == nil or b == nil then
		return nil, nil
	end
	local dx, dy = b.x - a.x, b.y - a.y
	local t = math.clamp(((x - a.x) * dx + (y - a.y) * dy) / (dx * dx + dy * dy), 0, 1)
	local run = clear / math.sqrt(dx * dx + dy * dy)
	return { x = a.x + t * dx, y = a.y + t * dy, z = a.z }, { x = a.x + run * dx, y = a.y + run * dy, z = a.z }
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

type Box = { x0: number, y0: number, x1: number, y1: number }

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

-- count spots on a spacing grid round the room's centre, inset clear of its edges and every box and a door's width clear of
-- the door; nil when too few
local function waitingSpots(room: Raw, boxes: { Box }, gate: Gate, floor: number, o: Opts): { Spot }?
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
	local halfX, halfY = (w * c + d * n) / 2 - o.inset, (w * n + d * c) / 2 - o.inset
	local found: { Point } = {}
	for i = -math.floor(halfX / o.spacing), math.floor(halfX / o.spacing) do
		for j = -math.floor(halfY / o.spacing), math.floor(halfY / o.spacing) do
			local x, y = cx + i * o.spacing, cy + j * o.spacing
			local clear = math.sqrt((x - gate.at.x) ^ 2 + (y - gate.at.y) ^ 2) >= gate.width
			for _, box in boxes do
				if x > box.x0 - o.inset and x < box.x1 + o.inset and y > box.y0 - o.inset and y < box.y1 + o.inset then
					clear = false
					break
				end
			end
			if clear then
				table.insert(found, { x = x, y = y, z = floor + o.base })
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
	local outside, pitEnd = corridorLine(corridor, gate.at.x, gate.at.y, o.inset + o.reach, o.base)
	if outside == nil or pitEnd == nil then
		return nil, REASON.NoCorridor
	end
	local stair = named(t, FIELD.Stairs, PLAN.Stair)
	local line = if stair ~= nil then stairLine(stair, o.base) else nil
	if line == nil then
		return nil, REASON.NoStair
	end
	local spots = waitingSpots(room, furniture(t, rows, floor, PLAN.Room, o), gate, floor, o)
	if spots == nil then
		return nil, REASON.NoSpots
	end
	local body = { outside, pitEnd }
	for _, p in line do
		table.insert(body, p)
	end
	return { spots = spots, gate = gate, body = body }, nil
end

-- the counter in ring nearest p: its station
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

-- adds the points strictly between a and b, evenly spaced and no more than step apart
local function pushBetween(points: { Point }, a: Point, b: Point, step: number)
	local legs = math.ceil(flatGap(a, b) / step)
	for i = 1, legs - 1 do
		local t = i / legs
		table.insert(points, { x = a.x + t * (b.x - a.x), y = a.y + t * (b.y - a.y), z = a.z + t * (b.z - a.z) })
	end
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
	local points: { Point } = { route.spots[spot].at, route.gate.at }
	for i, p in route.body do
		table.insert(points, p)
		if i == GALLERY_LEG then
			pushBetween(points, p, route.body[i + 1], cfg.Step)
		end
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
	local FIRST_LEG, DOOR_PASSED = 2, 3 -- the way up's legs through the door: to the gate, then to the gallery
	return { points = points, holdBefore = FIRST_LEG, releaseAfter = DOOR_PASSED, ready = n - 1 },
		{ points = reversed, holdBefore = n - 1, releaseAfter = n, ready = n },
		nil
end

function DjSwapRoute.length(path: Path, upto: number): number
	local total = 0
	for i = 2, upto do
		total += flatGap(path.points[i - 1], path.points[i])
	end
	return total
end

return table.freeze(DjSwapRoute)
