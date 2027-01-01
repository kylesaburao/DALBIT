--!strict
-- Parallel passes over the straight, dry parts of the residence ring.
-- Each sweep has its own state. X is forward along the plan segment, Y
-- points to its left, distances are metres and angles are radians.
-- tests/residence_vacuum.luau covers the drive and obstacle response.
local Plan = require("./Residence93Plan")
local BODY = 0.19
local HEIGHT = 0.13
local BRUSH_OFFSET, BRUSH = 0.16, 0.095
local REACH = BRUSH_OFFSET + BRUSH
local SPEED = 0.36 -- metres per second
local PITCH = BODY * 2 -- the side brush overlaps the preceding pass
local TURN = PITCH / 2
local HALF = Plan.ringWidth / 2
local LANES = math.floor((HALF - REACH) / PITCH)
-- The attendant follows the ring clockwise. Leave the three rightmost
-- passes free for its body, arm swing and dusting head.
local RIGHT = LANES - 3
local function onDeck(lane: number): boolean
	return lane >= -RIGHT and lane <= LANES
end

export type Dock = { x: number, y: number, yaw: number }
export type Route = { name: string, u: number, v: number, yaw: number, limit: number, lane: number, dock: Dock }
export type State = {
	route: Route,
	x: number,
	y: number,
	yaw: number,
	direction: number,
	side: number,
	lane: number,
	turnAt: number?,
	arc: number,
}
export type Obstacle = { x: number, y: number, w: number, d: number }

-- Leave the crossings free. The half-width setbacks at each end also
-- separate neighbouring machines throughout their complete turning arcs.
local function route(name: string, index: number, lane: number, x: number, y: number, skew: number?): Route
	local a, b = Plan.ring[index], Plan.ring[index % #Plan.ring + 1]
	local u, v = b[1] - a[1], b[2] - a[2]
	local limit = math.sqrt(u * u + v * v) / 2 - HALF - TURN - REACH
	assert(math.abs(x) < limit and y >= HALF + BODY and onDeck(lane), name)
	return table.freeze({
		name = name,
		u = (a[1] + b[1]) / 2,
		v = (a[2] + b[2]) / 2,
		yaw = math.atan2(v, u),
		limit = limit,
		lane = lane,
		dock = table.freeze({ x = x, y = y, yaw = math.rad(skew or 0) - math.pi / 2 }),
	})
end

local Vacuum = {
	Body = BODY,
	BrushOffset = BRUSH_OFFSET,
	Brush = BRUSH,
	Reach = REACH,
	Height = HEIGHT,
	Skirt = HEIGHT * 0.2,
	Docks = "VacuumDocks",
	Tag = "ResidenceVacuum",
	Running = "VacuumRunning",
	Speed = SPEED,
	Pitch = PITCH,
	LookAhead = PITCH * 2, -- allow room for a complete change of lane
	HalfWidth = LANES * PITCH + REACH,
	RightExtent = RIGHT * PITCH + REACH,
	Routes = table.freeze({
		-- Outside the walk against the ink wall, garden drum, south art
		-- wall and west planter. Cant the south brush along the plinth.
		route("LibraryWalk", 1, 0, -30.4, 2.6),
		route("GardenWalk", 4, 2, -4.3, 2.27),
		route("SouthGallery", 9, -1, -7.5, 2.2, 15),
		route("WestWalk", #Plan.ring, 1, 17.44, 2.45),
	}),
}

function Vacuum.new(path: Route, round: number?): State
	local lane = (path.lane + RIGHT + (round or 0)) % (LANES + RIGHT + 1) - RIGHT
	return {
		route = path,
		x = 0,
		y = lane * PITCH,
		yaw = 0,
		direction = 1,
		side = 1,
		lane = lane,
		turnAt = nil,
		arc = 0,
	}
end

-- Check the whole swept rectangle, including the rotating brush. This
-- also handles a player arriving partway through a turn.
local function clear(obstacles: { Obstacle }, x: number, y: number, x1: number, y1: number, radius: number?): boolean
	for _, b in obstacles do
		local dx = math.max(0, math.min(x, x1) - b.x, b.x - math.max(x, x1)) - b.w
		local dy = math.max(0, math.min(y, y1) - b.y, b.y - math.max(y, y1)) - b.d
		if math.max(dx, 0) ^ 2 + math.max(dy, 0) ^ 2 <= (radius or REACH) ^ 2 then
			return false
		end
	end
	return true
end
Vacuum.clear = clear

function Vacuum.available(s: State, obstacles: { Obstacle }): boolean
	return clear(obstacles, s.x, s.y, s.x, s.y)
end

-- A full semicircle joins adjacent passes with matching tangents. Turn
-- early if the next stretch is occupied, yielding if both sides are busy.
local function startTurn(s: State, obstacles: { Obstacle }): boolean
	for _ = 1, 2 do
		if onDeck(s.lane + s.side) and clear(obstacles, s.x, s.y, s.x + s.direction * TURN, s.y + s.side * PITCH) then
			s.turnAt = s.x
			s.arc = 0
			return true
		end
		s.side = -s.side
	end
	return false
end

-- Returns whether to drive the wheels and brush. Never integrate through
-- a blocked span or catch up for time spent waiting or streamed out.
function Vacuum.step(s: State, dt: number, obstacles: { Obstacle }): boolean
	local travel = SPEED * dt
	local dir = s.direction
	if s.turnAt == nil then
		local remaining = s.route.limit - dir * s.x
		if remaining > 0 and clear(obstacles, s.x, s.y, s.x + dir * math.min(remaining, Vacuum.LookAhead), s.y) then
			s.x = if travel >= remaining then dir * s.route.limit else s.x + dir * travel
			return true
		end
		if not startTurn(s, obstacles) then
			return false
		end
	end
	local start = assert(s.turnAt, "ResidenceVacuum: missing turn origin")
	local angle = math.min(math.pi, s.arc + travel / TURN)
	local x = start + dir * TURN * math.sin(angle)
	local y = s.lane * PITCH + s.side * TURN * (1 - math.cos(angle))
	if not clear(obstacles, s.x, s.y, x, y) then
		return false
	end
	s.arc, s.x, s.y = angle, x, y
	s.yaw = (if dir > 0 then 0 else math.pi) + s.side * dir * angle
	if angle == math.pi then
		s.lane += s.side
		s.x, s.y = start, s.lane * PITCH
		s.direction, s.turnAt = -dir, nil
	end
	return true
end

return table.freeze(Vacuum)
