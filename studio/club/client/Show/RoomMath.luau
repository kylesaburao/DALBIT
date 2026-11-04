--!strict
-- The show core's room primitives (brief 41 item 19): the numeric pieces the room families share, a port of the
-- reference's psc/patterns.py (ring_distance, halo_lobe, laser_fan), psc/atmosphere.py (density_at,
-- preparation_source, optical_visibility, particle_position) and psc/budget.py (flash_schedule). The atmosphere
-- functions are art-directed visual references, not ventilation or physical safety models, and flashSchedule is a
-- conservative planning guard, not a screen-space flash evaluator (the reference's own words).
--
-- Units: coordinates and phases on a ring are cycles (1 is one full turn), pans are radians, seconds are seconds, and
-- densities are the art-directed fraction the room families blend.
--
-- Rings and fans:
--   ringDistance(a: number, b: number) -> number: the shortest distance between two ring coordinates, in [0, 0.5];
--   haloLobe(coordinate, phase, width) -> number: a Gaussian lobe exp(-0.5 (ringDistance / width)^2) around `phase`;
--   fanCoordinate(index: number, count: number) -> number: ray `index`'s (1-based) coordinate across a fan of `count`
--     rays, (index - 1) / (count - 1), and 0.5 for a single ray (archive docs/08 "Logical model");
--   fanPan(centerPan, spread, index, count) -> number: ray `index`'s pan, centerPan + spread * (coordinate - 0.5), the
--     reference laser_fan's pan for that ray without building its list. The reference's tilt is passed through
--     unchanged, so it is the caller's. A fan of 0 rays has no ray to ask for: index must be an integer in
--     [1, count], so count 0 raises here where laser_fan returns an empty list.
-- Atmosphere:
--   densityAt(initial, source, loss, seconds) -> number: the exact density after `seconds` of
--     d(rho)/dt = source - loss * rho from `initial`, through a stable expm1 so tiny loss * seconds keeps its digits;
--   preparationSource(initial, desired, loss, seconds, cap) -> number: the constant source that reaches `desired`
--     after `seconds`, clamped to [0, cap];
--   opticalVisibility(density, length, extinction) -> number: 1 - exp(-density * length * extinction), an artistic
--     visibility proxy;
--   particlePosition(origin: Vec3, velocity: Vec3, acceleration: Vec3, drag: number, age: number, out: Vec3) -> Vec3:
--     the exact position after `age` seconds under constant acceleration and linear drag, written into `out` and
--     returned (out may be origin: each axis reads its inputs before writing). Below DRAG_MINIMUM it is the drag-free
--     parabola, as the reference.
-- Flash budget:
--   flashSchedule(times: { number }, maximum: number, window: number) -> { number }: the sorted unique times, each
--     accepted when fewer than `maximum` already accepted lie in (t - window, t], with the reference's FLASH_SLACK on
--     the window's open end. It is planning-time: it allocates its sorted copy and its result.
-- Invalid inputs raise an error naming the function, as the reference raises ValueError: a width <= 0; a negative
-- count or spread, a count or index that isn't an integer, an index outside [1, count]; a negative or non-finite
-- atmosphere input, seconds <= 0 for preparationSource; a negative drag or age; a negative maximum, a non-positive or
-- non-finite window, a non-finite time. Checks are written positively, so a NaN fails them (the reference lets a NaN
-- width or maximum through). Every query but flashSchedule allocates nothing.
-- Pure: no Roblox API, no Kit, no state. ModuleScript at ReplicatedStorage.DalbitClub.Show.RoomMath. Mirror of
-- studio/club/client/Show/RoomMath.luau.
local ShowTypes = require("./ShowTypes")

type Vec3 = ShowTypes.Vec3

local RoomMath = {}

-- below this drag the particle follows the drag-free parabola (archive reference/psc/atmosphere.py,
-- particle_position)
RoomMath.DRAG_MINIMUM = 1e-10
-- a flash leaves the window when it is at most t - window plus this slack (archive reference/psc/budget.py,
-- flash_schedule)
RoomMath.FLASH_SLACK = 1e-12

-- a ring is one cycle long, so no two coordinates are more than half a cycle apart
local RING = 1
-- a fan's coordinate is centred: a single ray sits at the middle, and pans spread either side of centerPan
local FAN_CENTER = 0.5
-- the Gaussian lobe's exponent factor, -1/2
local LOBE_EXPONENT = -0.5

local function fail(name: string, what: string): never
	error("RoomMath." .. name .. ": " .. what, 3)
end

local function finiteNonNegative(x: number): boolean
	return x >= 0 and x < math.huge -- false for NaN
end

local function isInteger(x: number): boolean
	return x == math.floor(x) and x < math.huge and x > -math.huge
end

-- exp(x) - 1 without the cancellation near 0 (Kahan's form): the rounding in u = exp(x) cancels in (u - 1) / log(u)
local function expm1(x: number): number
	local u = math.exp(x)
	if u == 1 then
		return x
	end
	local d = u - 1
	if d == -1 or u == math.huge then
		return d
	end
	return d * x / math.log(u)
end

function RoomMath.ringDistance(a: number, b: number): number
	local d = math.abs((a - b) % RING)
	return math.min(d, RING - d)
end

function RoomMath.haloLobe(coordinate: number, phase: number, width: number): number
	if not (width > 0) then
		fail("haloLobe", "width must be positive")
	end
	local r = RoomMath.ringDistance(coordinate, phase) / width
	return math.exp(LOBE_EXPONENT * r * r)
end

local function checkRay(name: string, index: number, count: number)
	if not (isInteger(count) and count >= 1) then
		fail(name, "count must be an integer of at least 1 (a fan of 0 rays has no ray)")
	end
	if not (isInteger(index) and index >= 1 and index <= count) then
		fail(name, "index must be an integer in [1, count]")
	end
end

local function coordinate(index: number, count: number): number
	if count > 1 then
		return (index - 1) / (count - 1)
	end
	return FAN_CENTER
end

function RoomMath.fanCoordinate(index: number, count: number): number
	checkRay("fanCoordinate", index, count)
	return coordinate(index, count)
end

function RoomMath.fanPan(centerPan: number, spread: number, index: number, count: number): number
	if not (spread >= 0) then
		fail("fanPan", "spread must be non-negative")
	end
	checkRay("fanPan", index, count)
	return centerPan + spread * (coordinate(index, count) - FAN_CENTER)
end

function RoomMath.densityAt(initial: number, source: number, loss: number, seconds: number): number
	if
		not (
			finiteNonNegative(initial)
			and finiteNonNegative(source)
			and finiteNonNegative(loss)
			and finiteNonNegative(seconds)
		)
	then
		fail("densityAt", "initial, source, loss and seconds must be finite and non-negative")
	end
	if loss == 0 then
		return initial + source * seconds
	end
	local decay = math.exp(-loss * seconds)
	return initial * decay + source * -expm1(-loss * seconds) / loss
end

function RoomMath.preparationSource(
	initial: number,
	desired: number,
	loss: number,
	seconds: number,
	cap: number
): number
	if
		not (
			seconds > 0
			and finiteNonNegative(initial)
			and finiteNonNegative(desired)
			and finiteNonNegative(loss)
			and finiteNonNegative(seconds)
			and finiteNonNegative(cap)
		)
	then
		fail("preparationSource", "needs seconds > 0 and finite, non-negative initial, desired, loss, seconds and cap")
	end
	local source
	if loss == 0 then
		source = (desired - initial) / seconds
	else
		source = loss * (desired - initial * math.exp(-loss * seconds)) / -expm1(-loss * seconds)
	end
	return math.min(math.max(source, 0), cap)
end

function RoomMath.opticalVisibility(density: number, length: number, extinction: number): number
	if not (finiteNonNegative(density) and finiteNonNegative(length) and finiteNonNegative(extinction)) then
		fail("opticalVisibility", "density, length and extinction must be finite and non-negative")
	end
	return -expm1(-density * length * extinction)
end

local function axis(p: number, v: number, a: number, drag: number, age: number, coefficient: number): number
	if drag < RoomMath.DRAG_MINIMUM then
		return p + v * age + a * age * age / 2
	end
	return p + a / drag * age + (v - a / drag) * coefficient
end

function RoomMath.particlePosition(
	origin: Vec3,
	velocity: Vec3,
	acceleration: Vec3,
	drag: number,
	age: number,
	out: Vec3
): Vec3
	if not (drag >= 0 and age >= 0 and drag + age < math.huge) then
		fail("particlePosition", "drag and age must be finite and non-negative")
	end
	local coefficient = 0
	if drag >= RoomMath.DRAG_MINIMUM then
		coefficient = -expm1(-drag * age) / drag
	end
	out.x = axis(origin.x, velocity.x, acceleration.x, drag, age, coefficient)
	out.y = axis(origin.y, velocity.y, acceleration.y, drag, age, coefficient)
	out.z = axis(origin.z, velocity.z, acceleration.z, drag, age, coefficient)
	return out
end

function RoomMath.flashSchedule(times: { number }, maximum: number, window: number): { number }
	if not (maximum >= 0) or not (window > 0 and window < math.huge) then
		fail("flashSchedule", "needs maximum >= 0 and a finite, positive window")
	end
	local sorted = table.clone(times)
	for _, t in sorted do
		if not (t > -math.huge and t < math.huge) then
			fail("flashSchedule", "every time must be finite")
		end
	end
	table.sort(sorted)
	local accepted: { number } = {}
	-- the active window is accepted[head ..]: every active flash was accepted, in time order
	local head = 1
	local previous: number? = nil
	for _, time in sorted do
		if time ~= previous then -- sorted(set(times)): equal times are one cluster
			previous = time
			while head <= #accepted and accepted[head] <= time - window + RoomMath.FLASH_SLACK do
				head += 1
			end
			if #accepted - head + 1 < maximum then
				table.insert(accepted, time)
			end
		end
	end
	return accepted
end

return table.freeze(RoomMath)
