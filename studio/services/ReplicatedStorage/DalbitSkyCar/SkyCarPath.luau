--!strict
-- The sky car's flight path (brief 68; docs/detail-notes/68/runtime.md "The path"; items 58, 70): from one pad to
-- another in three phases, as a pure function of the two pads, the heading the car starts with, Kit.SkyCar
-- (SkyCarTypes.Config) and the seconds since the flight's Start, so the server and every client pose the same car at
-- the same time. Every flight lasts cfg.FlightTime, whatever its pads. Pure Luau, no Roblox API.
-- The car has no front (item 70): either end may lead. Its look follows the track's tangent line, not its direction: of
-- the tangent and its reverse, the one nearer the car's heading. The flat tangent turns continuously, so that choice
-- holds for the whole flight and is made once from the start heading: lead = +1 (the car's +look end leads) where the
-- start heading is within a quarter turn of pad A's out direction, -1 (its -look end leads) otherwise; a start heading
-- square to out_A leads with +look. The car never turns round to point an end forward.
--   Lift     straight up from the pad's touchdown point + HoverLow to the climb top T_A = pad.pos + pad.climb, over
--            LiftTime with a minimum-jerk ease. The look turns from the start heading to lead * out_A by
--            SkyCarPath.sweep, eased with the climb: none for a car parked along its pad's out line, as every car the
--            glue parks is, and never more than a quarter turn
--   Glide    over FlightTime - LiftTime - DescentTime. Its plan (x and z) is the cubic Bezier T_A, T_A + k out_A,
--            T_B + k out_B, T_B made flat, k = TangentShare * |T_B - T_A|. Its height follows the plan distance flown
--            s (item 58, site-and-route.md section 3c): y = y_A + (y_B - y_A) * heightEase(s / P), P the plan length,
--            where heightEase is linear in the middle and eases in and out over the first and last EaseShare of P (its
--            slope rises by a smooth step), so the steepest descent is the mean slope over 1 - EaseShare. The car runs
--            along the 3D path on its arc length L with a minimum-jerk ease (its average speed is L over the glide's
--            time). The look is lead times the plan's tangent (the travel heading arrives along -out_B); the body is
--            level apart from the bank (item 58): roll toward the turn's side = clamp(BankGain * turn, +-BankMax),
--            Kit's angles in degrees, about the travel heading, so it leans into the turn whichever end leads
--   Descent  straight down from T_B to pad B's touchdown point + HoverLow over DescentTime, eased; the look holds the
--            glide's arrival look, lead * -out_B, which is the heading the car rests with and the next flight's start
-- Position, heading and bank are continuous at both seams, and the speed is zero there.
--   SkyCarPath.Phase.<p>                  the phases: Lift, Glide, Descent (the Phase type's values)
--   SkyCarPath.plan(from, to, cfg, startLook, verticalOnly?) -> Plan
--            once per flight: the control points, the arc-length tables, the phase times, the lead. startLook is the
--            car's heading parked on from (its rest look; only its flat part counts). A pad whose out direction, or a
--            startLook, has no flat part is an error naming it. A vertical-only sink or set-down uses the whole
--            time for Descent from the current root (from.pos) to HoverLow above the surface, holding its heading
--   SkyCarPath.replan(from, to, cfg, startLook, seconds, verticalOnly) -> Plan
--            reconstruct a published flight with its optional FlightTime and VerticalOnly attributes
--   SkyCarPath.duration(plan) -> number   cfg.FlightTime: LiftTime + the glide's time + DescentTime, in seconds
--   SkyCarPath.length(plan) -> number     the glide's arc length L in 3D, in studs
--   SkyCarPath.restLook(plan) -> Vec      the flat unit heading the car rests with on pad B: the look at duration
--   SkyCarPath.pose(plan, t) -> (Pose, Motion)
--            t in seconds since Start, clamped to [0, duration]. Motion's fields:
--              phase   a Phase value
--              lead    +1 while the car's +look end leads the motion, -1 while its -look end does; the plan's, in every
--                      phase
--              along   the eased share of the phase's distance, 0 to 1
--              speed   studs/s along the path, 0 at both seams
--              turn    the horizontal lateral acceleration in studs/s^2, + = to the left of the travel heading (the
--                      leading end's way); 0 in Lift and Descent
--              accel   the along-path acceleration in studs/s^2, + = speeding up
--              height  the Root's height above pad A's touchdown point in Lift and pad B's in Descent; in the glide
--                      the climb, running from pad A's to pad B's by heightEase (its height over a deck line that
--                      eases from one touchdown height to the other the same way), so it is continuous at the seams
--                      and never below the smaller climb, wherever the pads lie
--   SkyCarPath.sweep(from, to) -> number
--            the signed yaw in radians from one flat heading to another, + = left (a positive turn about +Y), the
--            shorter way; headings within ANTIPARALLEL of a half turn give +pi, so a half turn always goes left
-- Test: tests/skycar_path.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPath. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPath.luau.
local SkyCarTypes = require("./SkyCarTypes")
local SkyCarVec = require("./SkyCarVec")

type Vec = SkyCarTypes.Vec
type Pose = SkyCarTypes.Pose
type Pad = SkyCarTypes.Pad
type Config = SkyCarTypes.Config

export type Phase = "Lift" | "Glide" | "Descent"

export type Motion = {
	phase: Phase,
	lead: number,
	along: number,
	speed: number,
	turn: number,
	accel: number,
	height: number,
}

-- Opaque to callers: read it only through the functions below.
export type Plan = {
	from: Pad,
	to: Pad,
	-- the lift's start, the climb tops (the glide's ends), the descent's end
	liftFrom: Vec,
	p0: Vec,
	p1: Vec,
	p2: Vec,
	p3: Vec,
	landTo: Vec,
	outA: Vec,
	-- the glide's flat arrival travel heading
	arrive: Vec,
	-- the flat start heading, the lead (+1 or -1) and the lift's signed yaw from the start heading to lead * out_A
	startLook: Vec,
	lead: number,
	liftSweep: number,
	-- at SAMPLES + 1 evenly spaced curve parameters: the Bezier's points, the cumulative 3D arc length, from 0 to
	-- length, and the cumulative plan (flat) arc length, from 0 to planLength
	points: { number }, -- sample i stores x and z at 2*i-1 and 2*i
	arcs: { number },
	flats: { number },
	length: number,
	planLength: number,
	-- the height ease's end share (Kit's EaseShare) and its middle slope, 1 / (1 - easeShare)
	easeShare: number,
	easeSlope: number,
	liftTime: number,
	glideTime: number,
	descentTime: number,
	-- Kit's bank gain and cap, in radians
	bankGain: number,
	bankMax: number,
}

local MODULE = "SkyCarPath"

local Phase = table.freeze({
	Lift = "Lift" :: Phase,
	Glide = "Glide" :: Phase,
	Descent = "Descent" :: Phase,
})

-- the arc-length tables' segments: the plan table's chord sum falls under a hundredth of a stud short of a 2,000-step
-- scan's (measured on the tests' glides, up to 1,560 studs in plan)
local SAMPLES = 256
-- two headings this near a half turn (radians) count as one, so float noise never picks the turn's side
local ANTIPARALLEL = 1e-6
local UP = SkyCarVec.UP

local SkyCarPath = {}
SkyCarPath.Phase = Phase

-- The minimum-jerk ease at u in [0, 1]: its value, first and second derivatives in u.
local function ease(u: number): (number, number, number)
	local u2 = u * u
	local w = 1 - u
	return u2 * u * (10 - 15 * u + 6 * u2), 30 * u2 * w * w, 60 * u * w * (1 - 2 * u)
end

local function bezier(p: Plan, s: number): (number, number)
	local w = 1 - s
	local a, b, c, d = w * w * w, 3 * w * w * s, 3 * w * s * s, s * s * s
	return a * p.p0.x + b * p.p1.x + c * p.p2.x + d * p.p3.x, a * p.p0.z + b * p.p1.z + c * p.p2.z + d * p.p3.z
end

local function flatChord(dx: number, dz: number): number
	return math.sqrt(dx * dx + dz * dz)
end

local function bezierD1(p: Plan, s: number): Vec
	local w = 1 - s
	local a, b, c = 3 * w * w, 6 * w * s, 3 * s * s
	return SkyCarVec.add(
		SkyCarVec.add(SkyCarVec.scale(SkyCarVec.sub(p.p1, p.p0), a), SkyCarVec.scale(SkyCarVec.sub(p.p2, p.p1), b)),
		SkyCarVec.scale(SkyCarVec.sub(p.p3, p.p2), c)
	)
end

-- The glide's height ease at u in [0, 1], the share of the plan length flown: its value and its slope in u. Over each
-- end share a its slope rises from 0 to the middle's m = 1 / (1 - a) by the smooth step 3x^2 - 2x^3 (x = u / a), whose
-- mean is 1/2, so the value is m a (x^3 - x^4 / 2) there and meets 1 at u = 1.
local function heightEase(p: Plan, u: number): (number, number)
	local a, m = p.easeShare, p.easeSlope
	local w = math.min(u, 1 - u)
	local value: number, slope: number
	if a > 0 and w < a then
		local x = w / a
		value, slope = m * a * x * x * x * (1 - x / 2), m * x * x * (3 - 2 * x)
	else
		value, slope = m * a / 2 + m * (w - a), m
	end
	if u > 0.5 then
		return 1 - value, slope
	end
	return value, slope
end

local function bezierD2(p: Plan, s: number): Vec
	local first = SkyCarVec.add(SkyCarVec.sub(p.p2, SkyCarVec.scale(p.p1, 2)), p.p0)
	local second = SkyCarVec.add(SkyCarVec.sub(p.p3, SkyCarVec.scale(p.p2, 2)), p.p1)
	return SkyCarVec.add(SkyCarVec.scale(first, 6 * (1 - s)), SkyCarVec.scale(second, 6 * s))
end

-- The flat heading at curve parameter s: the tangent made flat, or, where the tangent is vertical, the nearer end's.
local function headingAt(p: Plan, s: number): Vec
	local h = SkyCarVec.unit(SkyCarVec.flat(bezierD1(p, s)))
	if h ~= nil then
		return h
	end
	return if s < 0.5 then p.outA else p.arrive
end

-- The curve parameter at 3D arc distance d from the glide's start, from the table, and its table segment's start.
local function locate(p: Plan, d: number): (number, number)
	local arcs = p.arcs
	local lo, hi = 1, SAMPLES + 1
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if arcs[mid] <= d then
			lo = mid
		else
			hi = mid
		end
	end
	local span = arcs[hi] - arcs[lo]
	local frac = if span > 0 then math.clamp((d - arcs[lo]) / span, 0, 1) else 0
	return (lo - 1 + frac) / SAMPLES, lo
end

-- The plan distance flown to the curve's point (x, z), in table segment lo: the segment's start plus the flat chord from
-- its start point, so the height steps exactly with the plan distance a car covers.
local function flownTo(p: Plan, x: number, z: number, lo: number): number
	local chord = flatChord(x - p.points[2 * lo - 1], z - p.points[2 * lo])
	return math.min(p.flats[lo] + chord, p.flats[lo + 1])
end

-- The Root's look and up from a flat travel heading, a roll (+ = leaning left of it), in radians, and the lead: the
-- look along the leading end's way, level apart from the bank about the travel heading.
local function frame(h: Vec, roll: number, lead: number): (Vec, Vec)
	return SkyCarVec.new(lead * h.x, lead * h.y, lead * h.z), SkyCarVec.rotate(UP, h, -roll)
end

local function flatOut(pad: Pad): Vec
	local out = SkyCarVec.unit(SkyCarVec.flat(pad.out))
	if out == nil then
		error(string.format("%s: pad %s has no flat out direction", MODULE, pad.id), 3)
	end
	return out
end

local function flatStart(startLook: Vec, from: Pad): Vec
	local look = SkyCarVec.unit(SkyCarVec.flat(startLook))
	if look == nil then
		error(string.format("%s: the start heading on pad %s has no flat part", MODULE, from.id), 3)
	end
	return look
end

function SkyCarPath.sweep(from: Vec, to: Vec): number
	local angle = math.atan2(from.z * to.x - from.x * to.z, from.x * to.x + from.z * to.z)
	if math.pi - math.abs(angle) < ANTIPARALLEL then
		return math.pi
	end
	return angle
end

-- The Bezier's sample points and the plan's cumulative flat length, then the 3D one with the height the plan distance
-- gives.
local function arcTables(p: Plan): ({ number }, { number }, { number })
	local points = table.create(2 * (SAMPLES + 1), 0)
	local flats = table.create(SAMPLES + 1, 0)
	for i = 0, SAMPLES do
		local x, z = bezier(p, i / SAMPLES)
		points[2 * i + 1], points[2 * i + 2] = x, z
		if i > 0 then
			flats[i + 1] = flats[i] + flatChord(x - points[2 * i - 1], z - points[2 * i])
		end
	end
	local planLength = flats[SAMPLES + 1]
	local drop = p.p3.y - p.p0.y
	local arcs = table.create(SAMPLES + 1, 0)
	local prevY = p.p0.y
	for i = 1, SAMPLES do
		local u = if planLength > 0 then flats[i + 1] / planLength else i / SAMPLES
		local y = p.p0.y + drop * heightEase(p, u)
		local flat = flats[i + 1] - flats[i]
		arcs[i + 1] = arcs[i] + math.sqrt(flat * flat + (y - prevY) * (y - prevY))
		prevY = y
	end
	return points, arcs, flats
end

function SkyCarPath.plan(from: Pad, to: Pad, cfg: Config, startLook: Vec, verticalOnly: boolean?): Plan
	local glideTime = cfg.FlightTime - cfg.LiftTime - cfg.DescentTime
	assert(
		if verticalOnly then cfg.FlightTime > 0 else glideTime > 0,
		MODULE .. ": FlightTime leaves no time for the glide"
	)
	assert(cfg.EaseShare >= 0 and cfg.EaseShare < 0.5, MODULE .. ": EaseShare must be at least 0 and under one half")
	local outA, outB = flatOut(from), flatOut(to)
	local start = flatStart(startLook, from)
	local lead = if SkyCarVec.dot(start, outA) >= 0 then 1 else -1
	local topA = SkyCarVec.add(from.pos, SkyCarVec.scale(UP, from.climb))
	local topB = SkyCarVec.add(to.pos, SkyCarVec.scale(UP, to.climb))
	local k = if verticalOnly then 0 else cfg.TangentShare * SkyCarVec.len(SkyCarVec.sub(topB, topA))
	local p: Plan = {
		from = from,
		to = to,
		liftFrom = SkyCarVec.add(from.pos, SkyCarVec.scale(UP, cfg.HoverLow)),
		p0 = topA,
		p1 = SkyCarVec.add(topA, SkyCarVec.scale(outA, k)),
		p2 = SkyCarVec.add(topB, SkyCarVec.scale(outB, k)),
		p3 = topB,
		landTo = SkyCarVec.add(to.pos, SkyCarVec.scale(UP, cfg.HoverLow)),
		outA = outA,
		arrive = SkyCarVec.scale(outB, -1),
		startLook = start,
		lead = lead,
		liftSweep = SkyCarPath.sweep(start, SkyCarVec.scale(outA, lead)),
		points = {},
		arcs = {},
		flats = {},
		length = 0,
		planLength = 0,
		easeShare = cfg.EaseShare,
		easeSlope = 1 / (1 - cfg.EaseShare),
		liftTime = cfg.LiftTime,
		glideTime = glideTime,
		descentTime = cfg.DescentTime,
		bankGain = math.rad(cfg.BankGain),
		bankMax = math.rad(cfg.BankMax),
	}
	if verticalOnly then
		-- The held car already names its root position. Skip both lift and glide, including the arc tables.
		p.liftFrom, p.p3 = from.pos, from.pos
		p.landTo = SkyCarVec.new(from.pos.x, to.pos.y + cfg.HoverLow, from.pos.z)
		p.liftTime, p.glideTime, p.descentTime = 0, 0, cfg.FlightTime
		p.arrive, p.lead = start, 1
		return p
	end
	p.arrive = headingAt(p, 1)
	p.points, p.arcs, p.flats = arcTables(p)
	p.length = p.arcs[SAMPLES + 1]
	p.planLength = p.flats[SAMPLES + 1]
	return p
end

function SkyCarPath.replan(
	from: Pad,
	to: Pad,
	cfg: Config,
	startLook: Vec,
	seconds: number?,
	verticalOnly: unknown
): Plan
	if seconds ~= nil then
		cfg = table.clone(cfg)
		cfg.FlightTime = seconds
	end
	return SkyCarPath.plan(from, to, cfg, startLook, verticalOnly == true)
end

function SkyCarPath.duration(p: Plan): number
	return p.liftTime + p.glideTime + p.descentTime
end

function SkyCarPath.length(p: Plan): number
	return p.length
end

function SkyCarPath.restLook(p: Plan): Vec
	return SkyCarVec.scale(p.arrive, p.lead)
end

-- The share of a phase of time phaseTime that tau has run, 1 for a phase with no time.
local function share(tau: number, phaseTime: number): number
	return if phaseTime > 0 then math.clamp(tau / phaseTime, 0, 1) else 1
end

-- A vertical leg from a to b over time, eased: its pose with a fixed look's level frame (new records, so a caller never
-- holds the plan's), and its motion.
local function vertical(
	p: Plan,
	a: Vec,
	b: Vec,
	time: number,
	u: number,
	h: Vec,
	phase: Phase,
	ground: number
): (Pose, Motion)
	local e, e1, e2 = ease(u)
	local dist = math.abs(b.y - a.y)
	local pos = SkyCarVec.lerp(a, b, e)
	local speed = if time > 0 then dist / time * e1 else 0
	local accel = if time > 0 then dist / (time * time) * e2 else 0
	return { pos = pos, look = SkyCarVec.new(h.x, h.y, h.z), up = SkyCarVec.new(UP.x, UP.y, UP.z) }, {
		phase = phase,
		lead = p.lead,
		along = e,
		speed = speed,
		turn = 0,
		accel = accel,
		height = pos.y - ground,
	}
end

local function glide(p: Plan, tau: number): (Pose, Motion)
	local e, e1, e2 = ease(share(tau, p.glideTime))
	local s, lo = locate(p, p.length * e)
	local x, z = bezier(p, s)
	local u = if p.planLength > 0 then flownTo(p, x, z, lo) / p.planLength else e
	local rise, riseSlope = heightEase(p, u)
	local pos = SkyCarVec.new(x, p.p0.y + (p.p3.y - p.p0.y) * rise, z)
	local speed = p.length / p.glideTime * e1
	local accel = p.length / (p.glideTime * p.glideTime) * e2
	local h = headingAt(p, s)
	-- the plan's curvature across the heading, times the horizontal speed squared: the speed along the path less the
	-- slope's share (gradient g = dy / ds_plan)
	local d1, d2 = SkyCarVec.flat(bezierD1(p, s)), SkyCarVec.flat(bezierD2(p, s))
	local d1sq = SkyCarVec.dot(d1, d1)
	local g = if p.planLength > 0 then (p.p3.y - p.p0.y) * riseSlope / p.planLength else 0
	local flatSpeedSq = speed * speed / (1 + g * g)
	local turn = if d1sq > SkyCarVec.TINY then flatSpeedSq * SkyCarVec.dot(d2, SkyCarVec.cross(UP, h)) / d1sq else 0
	local roll = math.clamp(p.bankGain * turn, -p.bankMax, p.bankMax)
	local look, up = frame(h, roll, p.lead)
	-- the climbs blended by the same ease are the height over the deck line that eases between the touchdown points
	local height = p.from.climb + (p.to.climb - p.from.climb) * rise
	return { pos = pos, look = look, up = up }, {
		phase = Phase.Glide,
		lead = p.lead,
		along = e,
		speed = speed,
		turn = turn,
		accel = accel,
		height = height,
	}
end

function SkyCarPath.pose(p: Plan, t: number): (Pose, Motion)
	local tau = math.clamp(t, 0, SkyCarPath.duration(p))
	if tau < p.liftTime then
		local u = share(tau, p.liftTime)
		local pose, motion = vertical(p, p.liftFrom, p.p0, p.liftTime, u, p.startLook, Phase.Lift, p.from.pos.y)
		pose.look = SkyCarVec.rotate(p.startLook, UP, p.liftSweep * motion.along)
		return pose, motion
	end
	tau -= p.liftTime
	if tau < p.glideTime then
		return glide(p, tau)
	end
	tau -= p.glideTime
	local u = share(tau, p.descentTime)
	return vertical(p, p.p3, p.landTo, p.descentTime, u, SkyCarPath.restLook(p), Phase.Descent, p.to.pos.y)
end

return table.freeze(SkyCarPath)
