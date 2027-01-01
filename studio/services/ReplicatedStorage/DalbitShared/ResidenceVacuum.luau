--!strict
-- Parallel passes over the straight, dry parts of the residence ring.
-- Each sweep has its own state. X is forward along the plan segment, Y
-- points to its left, distances are metres and angles are radians.
-- tests/residence_vacuum.luau covers the drive and lane changes.
local Plan = require("./Residence93Plan")
local BODY = 0.19
local HEIGHT = 0.13
local BRUSH_OFFSET, BRUSH = 0.16, 0.095
-- Keep the rotor within the shallow gallery margin. Its aft edge
-- still clears the tread while the spindle stays on the same radius.
local FORWARD = 0.108
local BACK = BODY + 0.0035 -- bumper clearance to a flush wall shoe
local JOIN = -math.pi / 2 -- perpendicular feed into the working lanes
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

export type Dock = { x: number, y: number, yaw: number, entry: number }
export type Route = { name: string, u: number, v: number, yaw: number, limit: number, lane: number, dock: Dock }
export type State = {
	route: Route,
	x: number,
	y: number,
	yaw: number,
	direction: number,
	side: number,
	lane: number,
	arc: number?,
}

-- Leave the crossings free. The half-width setbacks at each end also
-- separate neighbouring machines throughout their complete turning arcs.
-- Set out from the finished wall face. An end wall uses an initial
-- straight leg to the transverse approach, clear of the garden stairs.
local function route(name: string, index: number, lane: number, backU: number, backV: number, entry: number?): Route
	local a, b = Plan.ring[index], Plan.ring[index % #Plan.ring + 1]
	local u, v = b[1] - a[1], b[2] - a[2]
	local limit = math.sqrt(u * u + v * v) / 2 - HALF - TURN - REACH
	local midU, midV = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
	local angle = math.atan2(v, u)
	local c, s = math.cos(angle), math.sin(angle)
	local dx, dy = backU - midU, backV - midV
	local wx, wy = dx * c + dy * s, dy * c - dx * s
	local yaw = if entry == nil then JOIN elseif entry < wx then math.pi else 0
	local x, y = wx + BACK * math.cos(yaw), wy + BACK * math.sin(yaw)
	local join = entry or x
	assert(math.abs(join) < limit and y >= HALF + BODY and onDeck(lane), name)
	return table.freeze({
		name = name,
		u = midU,
		v = midV,
		yaw = angle,
		limit = limit,
		lane = lane,
		dock = table.freeze({ x = x, y = y, yaw = yaw, entry = join }),
	})
end

local rooms, halfWall = Plan.rooms, Plan.typical / 2
local Vacuum = {
	Body = BODY,
	DockBack = BACK,
	JoinYaw = JOIN,
	BrushOffset = BRUSH_OFFSET,
	BrushForward = FORWARD,
	BrushLeft = math.sqrt(BRUSH_OFFSET ^ 2 - FORWARD ^ 2),
	Brush = BRUSH,
	Reach = REACH,
	Height = HEIGHT,
	Skirt = HEIGHT * 0.2,
	Frame = "Frame",
	Floor = "Floor",
	Docks = "VacuumDocks",
	Tag = "ResidenceVacuum",
	Running = "VacuumRunning",
	Speed = SPEED,
	Pitch = PITCH,
	TurnRadius = TURN,
	HalfWidth = LANES * PITCH + REACH,
	RightExtent = RIGHT * PITCH + REACH,
	Routes = table.freeze({
		route("LibraryWalk", 1, 0, -30.4, rooms.StudioA.v0 - halfWall),
		route("GardenWalk", 4, 2, 51.2, rooms.Garden.v0 + halfWall, 6.5),
		route("SouthGallery", 9, -1, 6, rooms.Bar.v1 + halfWall),
		route("WestWalk", #Plan.ring, 1, rooms.Suite01.u1 + halfWall, 7),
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
		arc = nil,
	}
end

-- Each pass ends at the authored limit. A semicircle joins the next
-- lane, reversing the order of passes at either edge of the strip.
function Vacuum.step(s: State, dt: number)
	local travel = SPEED * dt
	local dir = s.direction
	local endpoint = dir * s.route.limit
	if s.arc == nil then
		local remaining = s.route.limit - dir * s.x
		if travel < remaining then
			s.x += dir * travel
			return
		end
		travel -= remaining
		if not onDeck(s.lane + s.side) then
			s.side = -s.side
		end
	else
		travel += s.arc * TURN
	end
	-- Carry every remainder over the tangent, including a frame that
	-- finishes the turn partway through its step.
	if travel >= math.pi * TURN then
		s.lane += s.side
		s.x, s.y = endpoint - dir * (travel - math.pi * TURN), s.lane * PITCH
		s.direction, s.arc = -dir, nil
		s.yaw = if dir > 0 then math.pi else 0
		return
	end
	local angle = travel / TURN
	s.arc = angle
	s.x = endpoint + dir * TURN * math.sin(angle)
	s.y = s.lane * PITCH + s.side * TURN * (1 - math.cos(angle))
	s.yaw = (if dir > 0 then 0 else math.pi) + s.side * dir * angle
end

return table.freeze(Vacuum)
