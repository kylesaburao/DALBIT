--!strict
-- Where a player car goes and who sits where (brief 69 items 9, 11, 13, 23, 27, 29 and 31): the spots a summoned car
-- may settle on, the sky point it drops from and flies off to, the pilot's seat, the seats a passenger may take and
-- where a rider is set out. Pure Luau with no Roblox API: the glue (SkyCarPilotServer, SkyCarPilotApply,
-- SkyCarPilotBoard, SkyCarPilotFlights and SkyCarFleet.replace) tests each spot against the world and turns the Vecs
-- into CFrames.
--   SkyCarPilotPlace.candidates(at, side, gap, pilot) -> { Vec }
--       the flat points a summoned car's centre may settle on round at (the player's root, item 9), nearest first:
--       gap studs to the player's side (side flat and unit), then the other side, then rings round at every
--       pilot.SpotStep studs out to pilot.SpotReach, each ring's points about SpotStep apart along it. Each at at's
--       height; the glue finds the ground under each
--   SkyCarPilotPlace.skyPad(spot, away, cfg) -> Pad
--       the sky point over a spot (items 23, 11 and 31): cfg.Pilot.SkyOut studs along away (flat, unit) and
--       cfg.Pilot.SkyHeight up, facing back toward the spot, its climb cfg.HoverLow so its lift is still. A drop-in is a
--       SkyCarPath flight from it to the spot's pad (SkyCarPilotPlace.spotPad, out along away) and a fly-off one from
--       the spot's pad to it, so the car comes in from, and leaves toward, the same side
--   SkyCarPilotPlace.inBand(ground, floor, band) -> boolean
--       a spot's ground stands within band studs (Kit.SkyCar.Flight.ExitDrop, a step in or out) above or below the
--       floor under the player (item 69), so a summon never targets a roof or a ledge far below or above them
--   SkyCarPilotPlace.bearings(away, n) -> { Vec }
--       the n flat ways out a drop-in may come in from (item 69, n Kit.SkyCar.Pilot.SkyBearings): away first, then
--       the others an n-th of a turn apart, nearest away first, left before right
--   SkyCarPilotPlace.dropIn(ground, away, cfg, seconds) -> Plan
--       a summoned car's drop-in as SkyCarPilotApply flies it: the SkyCarPath plan from skyPad(ground, away) to
--       spotPad(ground, away) with moveConfig(cfg, seconds) (Kit.SkyCar.Pilot.DropTime), its start heading the sky
--       point's out
--   SkyCarPilotPlace.pick(candidates, at, floor, band, n, look) -> (Vec?, Vec?)
--       the summon's spot (items 9 and 69): the first candidate (candidates' order) whose ground (look.ground(c), nil
--       for none flat) is inBand of floor and fits the car (look.fits(ground)), with the first of its bearings (from
--       the flat way from at to the ground, look.forward when there is none) whose drop-in is clear
--       (look.clear(ground, away)): that ground and way out; nil when none qualifies (the summon's NoSpot)
--   SkyCarPilotPlace.spotPad(at, away, cfg) -> Pad   a pad at a ground point at, facing out along away, climb
--       cfg.Climb (a sky car pad's own climb when it has none)
--   SkyCarPilotPlace.centres(seats, perBench) -> { number }   each bench's centre seat (item 29: the pilot's), by index
--   SkyCarPilotPlace.tailEnd(seat, perBench) -> number   the end the bench of seat (1-based) is at, as
--       SkyCarNames.thrusterEnd gives it: the first bench's seats +1 (end A), the next bench's -1 (end B); the end of the
--       car behind the pilot, where the plate and tail lamps are
--   SkyCarPilotPlace.pilotSeat(seats, taken, centres, at) -> number?
--       the free centre seat nearest at (the bench the pilot boards, item 29 as clarified); nil when both are taken
--   SkyCarPilotPlace.passengerSeat(taken, centres, i) -> boolean
--       a passenger may take seat i (item 13): it is free and, when it is a centre seat, another centre seat stays free
--       for the pilot (item 11: the pilot's seat stays theirs while they are away)
--   SkyCarPilotPlace.exitSpots(points, centre, out) -> { Vec }
--       where riders are set out (items 27 and 31): each boarding point pushed out studs on the flat away from centre
--   SkyCarPilotPlace.exitPoses(points, centre, out) -> { Pose }
--       the same spots as standing poses, each facing away from the car (SkyCarCabin.clear's spots)
--   SkyCarPilotPlace.approach(home, cfg) -> (Pad, Plan)
--       a fleet replacement's flight in to its Home pad home (items 6 and 68): the sky point over it (skyPad, away
--       along home.out) and the SkyCarPath plan from there to home with the fleet's cfg, its start heading the sky
--       point's out, the heading SkyCarFleet.replace rests the new car with: the flight fleet.replace flies
--   SkyCarPilotPlace.walkCorridor(plan, since, size, visit) -> boolean
--       visit each corridor point in order, stopping immediately and returning false if visit refuses one
--   SkyCarPilotPlace.corridor(plan, since, size) -> { Vec }
--       the Root's points along the rest of plan, from since seconds after its Start to its end (item 68): the
--       straight lift and descent by their ends, the glide at times so close that no chord between neighbours is
--       longer than the car's longer flat side (size: a car's extents; its minimum-jerk ease's peak speed is PEAK
--       times its mean)
--   SkyCarPilotPlace.pathClear(points, cars, size, margin) -> boolean
--       no car's centre (cars: the player cars' Root positions) lies within two cars' room of the path through points
--       (item 68): the round tube about each chord whose half-width is the car's footprint diagonal (size: a car's
--       extents; two hulls meeting corner to corner) plus margin (Kit.SkyCar.Pilot.ApproachMargin) and whose
--       half-height is its height plus margin, so a fleet replacement flies in only while no player car is anywhere on
--       its approach, on its Home pad, beside it on the deck or under the descent included, and a car on the deck
--       under the glide, clear below it, never holds it. One point is the pad's own room
--   SkyCarPilotPlace.remainingClear(plan, since, cars, size, margin, cache) -> (boolean, CorridorCache?)
--       pathClear for the remaining corridor. An empty dense array of current player car Root positions clears
--       the route without sampling it. Pass back the same replacement's cache of scheduled points on its
--       immutable flight. The current pose and all car clearances are recomputed on every populated call.
--   SkyCarPilotPlace.heldStart(start, pausedAt, t) -> number
--       a paused flight's Start at t (item 68: SkyCarFleet.pause): start moved on by the time since pausedAt, so the
--       seconds since Start, and the car's pose, stay as they were at pausedAt
--   SkyCarPilotPlace.moveConfig(cfg, seconds) -> Config
--       cfg with its FlightTime seconds (a scripted move's whole time, Kit.SkyCar.Pilot.DropTime, SetDownTime or
--       FlyOffTime), its LiftTime, DescentTime and the rest as they are: the config a scripted move's SkyCarPath flight
--       is planned with, so a fleet flight (cfg itself) keeps its own time. seconds must leave the glide time
-- Recovery: depth resolves a deep search's lower bound, destinations visits one column per tick,
-- and exits reserves distinct supported floor points, including the inner edge of each door.
-- Types: PilotPlace, Config, Plan.
-- Test: tests/skycar_pilot_glue.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotPlace. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau.
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPath = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local SkyCarSpots = require("./SkyCarSpots")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")

type Vec = SkyCarTypes.Vec
type Pad = SkyCarTypes.Pad

export type PilotPlace = { SpotStep: number, SpotReach: number, SkyOut: number, SkyHeight: number }
export type Config = { HoverLow: number, Climb: number, Pilot: PilotPlace }
-- the world's answers pick asks for (SkyCarPilotProbe's, in the glue; stand-ins offline)
export type Look = {
	ground: (c: Vec) -> Vec?,
	fits: (ground: Vec) -> boolean,
	clear: (ground: Vec, away: Vec) -> boolean,
	forward: Vec,
}
type Pose = SkyCarTypes.Pose
export type Plan = SkyCarPath.Plan
export type CorridorCache = {
	plan: Plan,
	since: number,
	x: number,
	y: number,
	z: number,
	margin: number,
	across: number,
	high: number,
	times: { number },
	points: { Vec },
}

local V = SkyCarVec
-- a player car's pads belong to no bay: their bay, name and id are empty
local NO_BAY = ""
local UP = V.new(0, 1, 0)
-- the way a pose faces when its point has no direction away from the centre
local FORWARD = V.new(0, 0, 1)
-- the minimum-jerk ease's peak speed over its mean: its slope 30 u^2 (1 - u)^2 at u = 1/2
local PEAK = 15 / 8

local SkyCarPilotPlace = {}

function SkyCarPilotPlace.candidates(at: Vec, side: Vec, gap: number, pilot: PilotPlace): { Vec }
	local out: { Vec } = {}
	if gap > 0 then
		table.insert(out, V.add(at, V.scale(side, gap)))
		table.insert(out, V.add(at, V.scale(side, -gap)))
	else
		table.insert(out, at)
	end
	local r = pilot.SpotStep
	while r <= pilot.SpotReach do
		local n = math.max(1, math.floor(2 * math.pi * r / pilot.SpotStep))
		for k = 0, n - 1 do
			local a = 2 * math.pi * k / n
			table.insert(out, V.new(at.x + r * math.cos(a), at.y, at.z + r * math.sin(a)))
		end
		r += pilot.SpotStep
	end
	return out
end

local function pad(at: Vec, out: Vec, climb: number): Pad
	return {
		id = NO_BAY,
		bay = NO_BAY,
		bayName = NO_BAY,
		role = SkyCarNames.Role.Arrival,
		pos = at,
		out = out,
		climb = climb,
	}
end

function SkyCarPilotPlace.spotPad(at: Vec, away: Vec, cfg: Config): Pad
	return pad(at, away, cfg.Climb)
end

function SkyCarPilotPlace.skyPad(spot: Vec, away: Vec, cfg: Config): Pad
	local at = V.add(V.add(spot, V.scale(away, cfg.Pilot.SkyOut)), V.scale(UP, cfg.Pilot.SkyHeight))
	return pad(at, V.scale(away, -1), cfg.HoverLow)
end

function SkyCarPilotPlace.inBand(ground: Vec, floor: Vec, band: number): boolean
	return math.abs(ground.y - floor.y) <= band
end

function SkyCarPilotPlace.bearings(away: Vec, n: number): { Vec }
	local out = { away }
	local turn = 2 * math.pi / n
	for k = 1, n - 1 do
		-- k = 1, 2, 3, ...: +1, -1, +2, -2 steps, so the nearest to away come first, left before right
		local step = math.ceil(k / 2) * (if k % 2 == 1 then 1 else -1)
		table.insert(out, V.rotate(away, UP, step * turn))
	end
	return out
end

function SkyCarPilotPlace.dropIn(ground: Vec, away: Vec, cfg: SkyCarTypes.Config & Config, seconds: number): Plan
	local sky = SkyCarPilotPlace.skyPad(ground, away, cfg)
	local to = SkyCarPilotPlace.spotPad(ground, away, cfg)
	return SkyCarPath.plan(sky, to, SkyCarPilotPlace.moveConfig(cfg, seconds), sky.out)
end

function SkyCarPilotPlace.pick(
	candidates: { Vec },
	at: Vec,
	floor: Vec,
	band: number,
	n: number,
	look: Look
): (Vec?, Vec?)
	for _, c in candidates do
		local ground = look.ground(c)
		if ground ~= nil and SkyCarPilotPlace.inBand(ground, floor, band) and look.fits(ground) then
			local out = V.unit(V.flat(V.sub(ground, at)))
			for _, away in SkyCarPilotPlace.bearings(if out ~= nil then out else look.forward, n) do
				if look.clear(ground, away) then
					return ground, away
				end
			end
		end
	end
	return nil, nil
end

function SkyCarPilotPlace.centres(seats: number, perBench: number): { number }
	local out: { number } = {}
	local mid = math.ceil(perBench / 2)
	for first = 0, seats - 1, perBench do
		table.insert(out, first + mid)
	end
	return out
end

function SkyCarPilotPlace.tailEnd(seat: number, perBench: number): number
	return SkyCarNames.thrusterEnd(math.ceil(seat / perBench))
end

function SkyCarPilotPlace.pilotSeat(seats: { Vec }, taken: { [number]: boolean }, centres: { number }, at: Vec): number?
	local closed: { [number]: boolean } = {}
	for i in seats do
		closed[i] = true
	end
	for _, i in centres do
		closed[i] = taken[i] == true
	end
	return SkyCarSpots.nearestSeat(seats, closed, at)
end

function SkyCarPilotPlace.passengerSeat(taken: { [number]: boolean }, centres: { number }, i: number): boolean
	if taken[i] == true then
		return false
	end
	if table.find(centres, i) == nil then
		return true
	end
	for _, c in centres do
		if c ~= i and taken[c] ~= true then
			return true
		end
	end
	return false
end

function SkyCarPilotPlace.exitPoses(points: { Vec }, centre: Vec, out: number): { Pose }
	local poses: { Pose } = {}
	for _, p in points do
		local away = V.unit(V.flat(V.sub(p, centre)))
		local look = if away ~= nil then away else FORWARD
		table.insert(poses, { pos = V.add(p, V.scale(look, if away ~= nil then out else 0)), look = look, up = UP })
	end
	return poses
end

function SkyCarPilotPlace.exitSpots(points: { Vec }, centre: Vec, out: number): { Vec }
	local spots: { Vec } = {}
	for _, pose in SkyCarPilotPlace.exitPoses(points, centre, out) do
		table.insert(spots, pose.pos)
	end
	return spots
end

function SkyCarPilotPlace.approach(home: Pad, cfg: SkyCarTypes.Config & Config): (Pad, Plan)
	local sky = SkyCarPilotPlace.skyPad(home.pos, home.out, cfg)
	return sky, SkyCarPath.plan(sky, home, cfg, sky.out)
end

local function walkTimes(plan: Plan, since: number, size: Vec, visit: (number) -> boolean): boolean
	local step = math.max(size.x, size.z)
	local glideFrom, glideTo = plan.liftTime, plan.liftTime + plan.glideTime
	local n = math.max(1, math.ceil(PEAK * SkyCarPath.length(plan) / step))
	local last = -math.huge
	local function sample(t: number): boolean
		if t >= since and t > last then
			last = t
			return visit(t)
		end
		return true
	end
	if not sample(since) then
		return false
	end
	for k = 0, n do
		if not sample(glideFrom + plan.glideTime * k / n) then
			return false
		end
	end
	return sample(glideTo) and sample(SkyCarPath.duration(plan))
end

function SkyCarPilotPlace.walkCorridor(plan: Plan, since: number, size: Vec, visit: (Vec) -> boolean): boolean
	return walkTimes(plan, since, size, function(t)
		return visit(SkyCarPath.pose(plan, t).pos)
	end)
end

function SkyCarPilotPlace.corridor(plan: Plan, since: number, size: Vec): { Vec }
	local points: { Vec } = {}
	SkyCarPilotPlace.walkCorridor(plan, since, size, function(point)
		table.insert(points, point)
		return true
	end)
	return points
end

-- a point in the space where two cars' room is the unit ball: flat by its half-width, up by its half-height
local function squash(v: Vec, across: number, high: number): Vec
	return V.new(v.x / across, v.y / high, v.z / across)
end

-- whether c lies within the unit ball's tube about the chord a to b (all squashed)
local function nearChord(a: Vec, b: Vec, c: Vec): boolean
	local ab = V.sub(b, a)
	local lenSq = V.dot(ab, ab)
	local u = if lenSq > 0 then math.clamp(V.dot(V.sub(c, a), ab) / lenSq, 0, 1) else 0
	return V.len(V.sub(c, V.add(a, V.scale(ab, u)))) < 1
end

local function tubeScale(size: Vec, margin: number): (number, number)
	return math.sqrt(size.x * size.x + size.z * size.z) + margin, size.y + margin
end

function SkyCarPilotPlace.pathClear(points: { Vec }, cars: { Vec }, size: Vec, margin: number): boolean
	local across, high = tubeScale(size, margin)
	for _, at in cars do
		local c = squash(at, across, high)
		for i, p in points do
			local q = points[i + 1] or p
			if nearChord(squash(p, across, high), squash(q, across, high), c) then
				return false
			end
		end
	end
	return true
end

-- Only future scheduled points are reusable. The partial first chord starts at the exact current pose.
local function schedule(plan: Plan, since: number, size: Vec, margin: number): CorridorCache
	local across, high = tubeScale(size, margin)
	local times: { number } = {}
	local points: { Vec } = {}
	walkTimes(plan, since, size, function(t)
		if t > since then
			table.insert(times, t)
			table.insert(points, squash(SkyCarPath.pose(plan, t).pos, across, high))
		end
		return true
	end)
	return {
		plan = plan,
		since = since,
		x = size.x,
		y = size.y,
		z = size.z,
		margin = margin,
		across = across,
		high = high,
		times = times,
		points = points,
	}
end

-- A hold or rewind can move the first remaining sample in either direction.
local function firstAfter(times: { number }, since: number): number
	local lo, hi = 1, #times + 1
	while lo < hi do
		local mid = (lo + hi) // 2
		if times[mid] <= since then
			lo = mid + 1
		else
			hi = mid
		end
	end
	return lo
end

function SkyCarPilotPlace.remainingClear(
	plan: Plan,
	since: number,
	cars: { Vec },
	size: Vec,
	margin: number,
	cache: CorridorCache?
): (boolean, CorridorCache?)
	if
		cache ~= nil
		and (
			cache.plan ~= plan
			or since < cache.since
			or cache.x ~= size.x
			or cache.y ~= size.y
			or cache.z ~= size.z
			or cache.margin ~= margin
		)
	then
		cache = nil
	end
	if #cars == 0 then
		return true, cache
	end
	local current = SkyCarPath.pose(plan, since).pos
	local route = if cache ~= nil then cache else schedule(plan, since, size, margin)
	local start = squash(current, route.across, route.high)
	local first = firstAfter(route.times, since)
	for _, at in cars do
		local c = squash(at, route.across, route.high)
		local a = start
		for i = first, #route.points do
			local b = route.points[i]
			if nearChord(a, b, c) then
				return false, route
			end
			a = b
		end
		if nearChord(a, a, c) then
			return false, route
		end
	end
	return true, route
end

-- A turn needs the full diagonal on both axes. Keep the square aligned
-- with the held frame so its corners stay inside the same deck corridor.
function SkyCarPilotPlace.sweepHull(size: Vec, held: Vec, fixed: Vec?): (Vec, Vec)
	if fixed ~= nil then
		return size, fixed
	end
	local across = math.sqrt(size.x ^ 2 + size.z ^ 2)
	return V.new(across, size.y, across), held
end

-- Project the moving hull and a parked vehicle or reserved footprint onto
-- their axes. An axis separating the entire chord proves that pass clear.
-- The moving hull stays level. A tilted neighbour contributes its real up axis.
function SkyCarPilotPlace.passes(a: Vec, b: Vec, look: Vec, size: Vec, other: Pose, otherSize: Vec): boolean
	local right = V.cross(look, UP)
	local side = V.cross(other.look, other.up)
	local centre = V.add(other.pos, V.scale(other.up, otherSize.y / 2))
	local from = V.sub(V.add(a, V.scale(UP, size.y / 2)), centre)
	local to = V.sub(V.add(b, V.scale(UP, size.y / 2)), centre)
	for _, axis in { UP, right, look, side, other.look, other.up } do
		local span = (
			math.abs(V.dot(axis, look)) * size.z
			+ math.abs(V.dot(axis, right)) * size.x
			+ math.abs(axis.y) * size.y
			+ math.abs(V.dot(axis, other.look)) * otherSize.z
			+ math.abs(V.dot(axis, side)) * otherSize.x
			+ math.abs(V.dot(axis, other.up)) * otherSize.y
		) / 2
		local first, last = V.dot(from, axis), V.dot(to, axis)
		if math.min(first, last) > span or math.max(first, last) < -span then
			return true
		end
	end
	return false
end

-- Transfer without climbing into an overhang when the held altitude already
-- clears the destination climb. The glide's endpoints are level.
function SkyCarPilotPlace.transfer(from: Pad, to: Pad, at: Vec, config: Config): boolean
	local heading = V.unit(V.flat(V.sub(to.pos, at)))
	if heading == nil then
		return false
	end
	from.pos = V.sub(at, V.scale(UP, config.HoverLow))
	local top = math.max(at.y, to.pos.y + config.Climb)
	from.climb, to.climb = top - from.pos.y, top - to.pos.y
	from.out, to.out = heading, V.scale(heading, -1)
	return true
end

function SkyCarPilotPlace.heldStart(start: number, pausedAt: number, t: number): number
	return start + (t - pausedAt)
end

function SkyCarPilotPlace.moveConfig(cfg: SkyCarTypes.Config, seconds: number): SkyCarTypes.Config
	local timed = table.clone(cfg)
	timed.FlightTime = seconds
	return table.freeze(timed)
end

export type Exit = { door: Vec, floor: Vec }
export type Support = (door: Vec, point: Vec) -> Vec?

function SkyCarPilotPlace.depth(y: number, street: number?, lift: number): number?
	if street == nil or not (street <= y) or street == -math.huge or y == math.huge then
		return nil
	end
	return y - street + 2 * lift
end

-- Actual RideAt points in the proposed frame. Try the doors first, then alternating
-- offsets along each side. Leave half a stride between the inner row and the door.
function SkyCarPilotPlace.exits(
	doors: { Vec },
	centre: Vec,
	out: number,
	gap: number,
	count: number,
	span: number,
	support: Support
): { Exit }?
	local exits: { Exit } = {}
	if count == 0 then
		return exits
	end
	local offsets = SkyCarPilotPlace.exitPoses(doors, centre, out)
	for k = 0, 2 * math.ceil(span / gap) do
		local shift = math.ceil(k / 2) * gap * (if k % 2 == 0 then -1 else 1)
		for _, reach in { out, gap / 2 } do
			for i, pose in offsets do
				local point = V.add(V.add(doors[i], V.scale(pose.look, reach)), V.scale(V.cross(pose.look, UP), shift))
				local floor = support(doors[i], point)
				if floor == nil then
					continue
				end
				local free = true
				for _, other in exits do
					if V.len(V.flat(V.sub(other.floor, floor))) + V.TINY < gap then
						free = false
						break
					end
				end
				if free then
					table.insert(exits, { door = doors[i], floor = floor })
					if #exits == count then
						return exits
					end
				end
			end
		end
	end
	return nil
end

function SkyCarPilotPlace.destinations(
	at: Vec,
	pads: { Pad },
	pilot: PilotPlace,
	clearance: number,
	look: Vec?
): { Vec }
	local points = SkyCarPilotPlace.candidates(at, FORWARD, 0, pilot)
	if look ~= nil then
		local step = V.scale(V.cross(look, UP), pilot.SpotStep)
		table.insert(points, 2, V.add(at, step))
		table.insert(points, 3, V.sub(at, step))
	end
	local approaches: { Vec } = {}
	for _, padAt in pads do
		-- Both directions along each pad axis.
		local axes = 2
		for _, away in SkyCarPilotPlace.bearings(padAt.out, 2 * axes) do
			table.insert(approaches, V.add(padAt.pos, V.scale(away, clearance)))
		end
	end
	table.sort(approaches, function(a, b)
		return V.len(V.sub(a, at)) < V.len(V.sub(b, at))
	end)
	for _, approach in approaches do
		table.insert(points, approach)
	end
	return points
end

return table.freeze(SkyCarPilotPlace)
