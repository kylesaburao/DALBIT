--!strict
-- The player-flown sky car's flight (brief 69 items 3, 8, 12, 18, 28, 29, 30, 39, 46): one pure step from the pilot's
-- input and the car's state to the drive's targets, so the offline test drives it. Pure Luau, no Roblox API; every
-- number is Kit.SkyCar.Flight's (Config), passed in. The pilot's client glue (SkyCarPilot) runs it each frame and sets
-- the drive from its Out.
-- The car has no front (item 29 as clarified): the pilot sits at the centre of either bench and the car flies the way
-- the pilot faces, Car.sign times Root's flat look (sign +1 on the bench facing Root's look, -1 on the other). Out's
-- pitch and roll are in Root's frame, so the glue lays them on Root as they are and the lean is right on either bench.
--   cruise   the stick's speed is Env.cruise (the fleet's speed times Kit CruiseShare, items 12 and 70), times Boost while boost is held, eased toward at
--            Accel and down at Brake (studs/s/s); turn yaws at TurnRate degrees/s at full input, eased over TurnEase;
--            UP and DOWN climb at Climb studs/s (BOOST scales it too), eased at ClimbAccel
--   hover    hands off (item 30) the car brakes to a stop and holds the height it had when UP or DOWN let go, bobbing
--            BobHeight either side over BobPeriod, closing on it at HoldGain per second
--   lean     (item 3) it rolls into a turn by LeanGain degrees per stud/s/s of turning acceleration up to LeanMax, and
--            pitches its nose down speeding up (up braking) by PitchGain per stud/s/s up to PitchMax
--   limits   (item 28) Env.limits (SkyCarFlight.limits: just above the tallest tower, out to the built city's edge): over
--            the last LimitEase studs the outward speed is capped at the axis's most (the boosted cruise, or climb)
--            times the share of the band left, so it eases to a stop at the limit; past a limit the car is drawn back at
--            HoldGain. Out.limit is set while the pilot pushes outward within that band (the HUD's TURN BACK line);
--            flying back in or down from the ceiling is never slowed
--   settle   (item 14) within SettleEase of the surface below the descent is capped the same way, down to
--            SettleSpeed, so the car settles onto the ground and never strikes it (no bump)
--   footing  (item 68) Car.legs, the surface under each leg pad: the deck is the flat level the most legs within reach
--            share (reach: SettleEase plus HoldAbove under Root; a tie goes to the level nearest the surface under
--            Root), and a leg is over deck when its surface is flat and within LegLevel of it. While a leg within
--            reach is not over deck (a rail, glass, an edge, nothing below), the car never lands: a floor HoldAbove
--            over the highest surface under any leg eases its descent to a stop as the settle does and draws it back
--            up from below. DOWN within reach of that floor latches: hands off the stick (DOWN held or let go),
--            the car eases toward the legs over deck at EaseSpeed (away from the others when none is), and once all
--            its legs are over deck the hold drops onto the deck so it touches down. The stick or UP ends the latch.
--            Car.belly, the surface under each belly point (the hull's centre and ends, item 69), catches what lies
--            between the legs: a belly point whose surface stands within reach and more than LegLevel over the deck
--            (a rail or guard the car straddles) blocks like a leg off the deck. It never votes for the deck, it
--            raises the floor, and the ease leaves it behind: away from the blocked points, toward the legs over deck;
--            where that has no way (a rail centred under the hull) it eases across the blocked points' line (along
--            the hull's belly line for a single point, to the pilot's forward side or right). The
--            blocked spot farthest along the ease is kept, so the hold stays until that spot is out from under the
--            car's footprint (the span of its leg and belly points along the ease and across it), even after the
--            belly points have passed it. A landed car (at rest wherever it was set down) skips the footing until it
--            rises off
----   gusts    (item 39) from GustFrom studs above the surface below, full by GustFull, times Env.weather (0 dry to 1,
--            the rain's level, a storm full): a sideways push of GustSpeed and a rock of GustRock degrees, as two slow
--            sine waves of the clock (GustPeriod and GustPeriod times the golden ratio), so it is the same on every
--            replay and never random. Low down it is calm. The place publishes no wind strength; one would feed
--            Env.weather the same way
--   bumps    (item 8) a hit is Car.hit (the glue's own contact normal: the street's cars, which physics never touches,
--            found by query; its speed into the hit is at least BumpKick, so it pushes a still car aside too) or a sudden drop of BumpKick studs/s in the car's speed along the way it was going (a
--            wall, a tower, another car): the car keeps BumpSlow of its speed, recovering over BumpRecover, its speed
--            into the hit is dropped and Bounce of the hit speed is sent back out along the normal, fading over
--            BumpRecover. Out.jolt is true on the step of a hit (the sound); hits closer than BumpGap count once. No
--            damage
--   readout  Out.speed (studs/s, the car's), Out.height (Car.height), Out.low (within ExitDrop of the surface below:
--            step-out allowed, items 18 and 46), Out.stopped (slower than StillSpeed, item 13), Out.landed (stopped
--            within LandHeight; once landed, until it rises past twice BobHeight more, and a landed car doesn't bob); the edges Out.flew (moving off from stopped under the pilot's input) and
--            Out.touchdown (just landed) with Out.roof (that surface over Env.street by RoofAbove)
-- API:
--   SkyCarFlight.new() -> State             a car's flight state, made once when a pilot takes it
--   SkyCarFlight.newOut() -> Out            the caller's out record, made once
--   SkyCarFlight.step(state, input, car, env, cfg, dt, out)   one step: writes out, allocates nothing
--   SkyCarFlight.limits(boxes, tops, cfg) -> Limits?   the limits from the city's footprints (world X and Z boxes) and
--                                           tops (world heights): the highest top plus CeilingAbove, the boxes' bounds
--                                           widened by EdgeBeyond; nil with no box or no top
--   SkyCarFlight.cruise(lengths, glide) -> number?    the fleet's mean glide speed: the routes' glide lengths' mean
--                                           over the glide's seconds; nil with no route or no glide time
--   SkyCarFlight.forward(look, sign) -> (x, z)        the pilot's flat forward: sign times look made flat and unit
--   SkyCarFlight.classify(speed, height, wasLanded, cfg) -> (low, stopped, landed)   the readout's three flags from
--                                           a speed (studs/s), a height over the surface below and whether it was
--                                           landed the step before; every client reads a piloted car's look by it too
--                                           (SkyCarFlown)
-- Types: Config, Limits, Box, Input, Car, Env, Out, State.
-- Test: tests/skycar_flight.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarFlight. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlight.luau.
local SkyCarTypes = require("./SkyCarTypes")

type Vec = SkyCarTypes.Vec

export type Config = {
	Boost: number,
	Accel: number,
	Brake: number,
	Climb: number,
	ClimbAccel: number,
	TurnRate: number,
	TurnEase: number,
	LeanGain: number,
	LeanMax: number,
	PitchGain: number,
	PitchMax: number,
	BobHeight: number,
	BobPeriod: number,
	HoldGain: number,
	CeilingAbove: number,
	EdgeBeyond: number,
	LimitEase: number,
	GustFrom: number,
	GustFull: number,
	GustSpeed: number,
	GustRock: number,
	GustPeriod: number,
	BumpKick: number,
	Bounce: number,
	BumpSlow: number,
	BumpRecover: number,
	BumpGap: number,
	ExitDrop: number,
	LandHeight: number,
	SettleEase: number,
	LegLevel: number,
	HoldAbove: number,
	EaseSpeed: number,
	SettleSpeed: number,
	StillSpeed: number,
	RoofAbove: number,
}
export type Limits = { ceiling: number, minX: number, maxX: number, minZ: number, maxZ: number }
export type Box = { minX: number, maxX: number, minZ: number, maxZ: number }
-- move: forward (+) and back (-), -1..1; turn: the pilot's right (+) and left (-), -1..1
export type Input = { move: number, turn: number, up: boolean, down: boolean, boost: boolean }
-- a leg pad's footing: x, z its flat offset from Root in world axes; y the world height of the surface under it
-- (-math.huge with none); flat whether that surface is flat enough to stand on
export type Leg = { x: number, z: number, y: number, flat: boolean }
-- a belly point's: x, z its flat offset from Root in world axes; y the world height of the surface under it
-- (-math.huge with none)
export type Under = { x: number, z: number, y: number }
-- pos: Root's world position; vel: its velocity; look: Root's look; sign: the pilot's bench (+1 or -1); height: to the
-- surface below; hit: a contact normal the glue found (pointing away from the obstacle), or nil; legs: each leg pad's
-- footing (none: no footing rule); belly: each belly point's (none: no belly rule)
export type Car = {
	pos: Vec,
	vel: Vec,
	look: Vec,
	sign: number,
	height: number,
	hit: Vec?,
	legs: { Leg },
	belly: { Under },
}
-- now: the clock in seconds (the waves' time); street: the street's world height, nil when unknown
export type Env = { cruise: number, weather: number, limits: Limits?, street: number?, now: number }
export type Out = {
	vel: Vec,
	yawRate: number,
	pitch: number,
	roll: number,
	limit: boolean,
	jolt: boolean,
	speed: number,
	height: number,
	low: boolean,
	stopped: boolean,
	landed: boolean,
	flew: boolean,
	touchdown: boolean,
	roof: boolean,
}
export type State = {
	-- the stick's horizontal velocity (y unused), the climb rate and the yaw rate as eased so far
	h: Vec,
	vy: number,
	yaw: number,
	-- the held height while hands off; nil while UP or DOWN is held
	holdY: number?,
	-- the last hit's clock, its bounce and the car's velocity at the last step (nil before the first)
	hitAt: number?,
	bounce: Vec,
	lastVel: Vec,
	seen: boolean,
	-- the input's wanted direction this step (the limits' flag), kept to allocate nothing
	want: Vec,
	stopped: boolean,
	landed: boolean,
	-- the footing's floor (world height) while a leg within reach is off the deck, else nil; the deck's level, nil
	-- with none; the unit flat way toward open deck (0, 0 with none); and the latch of a descent that met the floor
	floor: number?,
	deck: number?,
	easeX: number,
	easeZ: number,
	onto: boolean,
	-- the blocked belly spot kept until it is out from under the car: its world x, z and surface height (nil with
	-- none), and the unit flat way the car eases off it
	spotX: number,
	spotZ: number,
	spotY: number?,
	spotDX: number,
	spotDZ: number,
}

local TAU = 2 * math.pi
local PHI = (1 + math.sqrt(5)) / 2
-- a flat vector shorter than this has no direction; a speed below it is none
local TINY = 1e-6

local SkyCarFlight = {}

local function clamp(x: number, lo: number, hi: number): number
	return if x < lo then lo elseif x > hi then hi else x
end

-- 0 at or below a, 1 at or above b, linear between
local function ramp(x: number, a: number, b: number): number
	return if b <= a then (if x >= b then 1 else 0) else clamp((x - a) / (b - a), 0, 1)
end

function SkyCarFlight.forward(look: Vec, sign: number): (number, number)
	local x, z = look.x * sign, look.z * sign
	local n = math.sqrt(x * x + z * z)
	if n < TINY then
		return 0, -1
	end
	return x / n, z / n
end

function SkyCarFlight.new(): State
	return {
		h = { x = 0, y = 0, z = 0 },
		vy = 0,
		yaw = 0,
		holdY = nil,
		hitAt = nil,
		bounce = { x = 0, y = 0, z = 0 },
		lastVel = { x = 0, y = 0, z = 0 },
		seen = false,
		want = { x = 0, y = 0, z = 0 },
		stopped = true,
		landed = false,
		floor = nil,
		deck = nil,
		easeX = 0,
		easeZ = 0,
		onto = false,
		spotX = 0,
		spotZ = 0,
		spotY = nil,
		spotDX = 0,
		spotDZ = 0,
	}
end

function SkyCarFlight.newOut(): Out
	return {
		vel = { x = 0, y = 0, z = 0 },
		yawRate = 0,
		pitch = 0,
		roll = 0,
		limit = false,
		jolt = false,
		speed = 0,
		height = 0,
		low = false,
		stopped = true,
		landed = false,
		flew = false,
		touchdown = false,
		roof = false,
	}
end

-- the share of a hit's effect left at now: 1 just after it, 0 once BumpRecover has passed
local function hitLeft(state: State, now: number, cfg: Config): number
	local at = state.hitAt
	if at == nil then
		return 0
	end
	return 1 - ramp(now - at, 0, cfg.BumpRecover)
end

-- the hit's normal and speed into it, from the glue's contact or the car's own speed drop; nil for none
local function findHit(state: State, car: Car, cfg: Config): (number, number, number, number)
	local hit = car.hit
	local v, last = car.vel, state.lastVel
	if hit ~= nil then
		local n = math.sqrt(hit.x * hit.x + hit.y * hit.y + hit.z * hit.z)
		if n >= TINY then
			local nx, ny, nz = hit.x / n, hit.y / n, hit.z / n
			-- the speed into it: the larger of the last step's and this one's (the glue may see the contact either side),
			-- and at least BumpKick, so a street car pushes a hovering or resting car aside too
			local before = -(last.x * nx + last.y * ny + last.z * nz)
			return nx, ny, nz, math.max(cfg.BumpKick, before, -(v.x * nx + v.y * ny + v.z * nz))
		end
	end
	if not state.seen then
		return 0, 0, 0, 0
	end
	local s = math.sqrt(last.x * last.x + last.y * last.y + last.z * last.z)
	if s < cfg.BumpKick then
		return 0, 0, 0, 0
	end
	local dx, dy, dz = v.x - last.x, v.y - last.y, v.z - last.z
	-- the drop along the way it was going
	local drop = -(dx * last.x + dy * last.y + dz * last.z) / s
	if drop < cfg.BumpKick then
		return 0, 0, 0, 0
	end
	local dn = math.sqrt(dx * dx + dy * dy + dz * dz)
	return dx / dn, dy / dn, dz / dn, drop
end

local function bump(state: State, car: Car, now: number, cfg: Config): boolean
	local nx, ny, nz, into = findHit(state, car, cfg)
	if into <= 0 then
		return false
	end
	local at = state.hitAt
	if at ~= nil and now - at < cfg.BumpGap then
		return false
	end
	state.hitAt = now
	local h = state.h
	-- the stick's speed into the hit is dropped, the rest kept at BumpSlow
	local into0 = h.x * nx + h.z * nz
	if into0 < 0 then
		h.x -= into0 * nx
		h.z -= into0 * nz
	end
	h.x *= cfg.BumpSlow
	h.z *= cfg.BumpSlow
	if state.vy * ny < 0 then
		state.vy = 0
	end
	local b = into * cfg.Bounce
	state.bounce.x, state.bounce.y, state.bounce.z = nx * b, ny * b, nz * b
	return true
end

-- v moved toward the target (tx, tz) by at most step
local function approach2(v: Vec, tx: number, tz: number, step: number)
	local dx, dz = tx - v.x, tz - v.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d <= step or d < TINY then
		v.x, v.z = tx, tz
	else
		v.x += dx / d * step
		v.z += dz / d * step
	end
end

local function approach(x: number, t: number, step: number): number
	return if math.abs(t - x) <= step then t elseif t > x then x + step else x - step
end

-- one axis against its limits: (the bounded velocity, whether the pilot pushes outward inside the band). Over the
-- last LimitEase studs the outward speed is capped at top (the axis's most speed) times the share of the band left, so
-- the car closes on the limit and stops there whatever its speed; past it the car is drawn back at HoldGain
local function limitAxis(
	v: number,
	wants: number,
	pos: number,
	lo: number,
	hi: number,
	top: number,
	cfg: Config
): (number, boolean)
	local ease, gain = cfg.LimitEase, cfg.HoldGain
	local up, down = hi - pos, pos - lo
	local pushing = (wants > TINY and up < ease) or (wants < -TINY and down < ease)
	if up <= 0 then
		return math.min(v, up * gain), pushing
	elseif down <= 0 then
		return math.max(v, -down * gain), pushing
	elseif up < ease then
		return math.min(v, top * up / ease), pushing
	elseif down < ease then
		return math.max(v, -top * down / ease), pushing
	end
	return v, pushing
end

-- a velocity (x, y, z) against the limits and the surface below: (x, y, z, whether the pilot pushes outward at a
-- limit). want: the input's wanted direction. A descent within SettleEase of the surface is capped likewise, down to
-- SettleSpeed, so the car settles onto it (answer 14); within SettleEase of the footing's floor (nil for none) it is
-- capped down to a stop at the floor, and below the floor the car is drawn back up at HoldGain
local function bound(
	x: number,
	y: number,
	z: number,
	car: Car,
	env: Env,
	want: Vec,
	floor: number?,
	cfg: Config
): (number, number, number, boolean)
	local px, py, pz = false, false, false
	local flat, climb = env.cruise * cfg.Boost, cfg.Climb * cfg.Boost
	local limits = env.limits
	if limits ~= nil then
		local pos = car.pos
		x, px = limitAxis(x, want.x, pos.x, limits.minX, limits.maxX, flat, cfg)
		z, pz = limitAxis(z, want.z, pos.z, limits.minZ, limits.maxZ, flat, cfg)
		-- the ceiling alone: below, the surface's settle
		y, py = limitAxis(y, want.y, pos.y, -math.huge, limits.ceiling, climb, cfg)
	end
	if car.height < cfg.SettleEase then
		y = math.max(y, -math.max(cfg.SettleSpeed, climb * math.max(car.height, 0) / cfg.SettleEase))
	end
	if floor ~= nil then
		local gap = car.pos.y - floor
		if gap <= 0 then
			y = math.max(y, math.min(-gap * cfg.HoldGain, climb))
		elseif gap < cfg.SettleEase then
			y = math.max(y, -climb * gap / cfg.SettleEase)
		end
	end
	return x, y, z, px or py or pz
end

-- the stick's horizontal and vertical velocity toward the input, and the hold: returns the input's wanted direction
-- (world x, y, z) for the limits' flag, and the forward acceleration for the pitch
local function drive(
	state: State,
	input: Input,
	car: Car,
	env: Env,
	cfg: Config,
	dt: number,
	fx: number,
	fz: number,
	want: Vec
): number
	local boost = if input.boost then cfg.Boost else 1
	local slow = 1 - (1 - cfg.BumpSlow) * hitLeft(state, env.now, cfg)
	local move = clamp(input.move, -1, 1)
	local speed = env.cruise * boost * slow * move
	local tx, tz = fx * speed, fz * speed
	if state.onto then
		-- the footing's ease toward open deck, hands off the stick
		tx, tz = state.easeX * cfg.EaseSpeed, state.easeZ * cfg.EaseSpeed
	end
	local h = state.h
	local before = h.x * fx + h.z * fz
	local rate = if tx * tx + tz * tz >= h.x * h.x + h.z * h.z then cfg.Accel else cfg.Brake
	approach2(h, tx, tz, rate * dt)
	local aFwd = if dt > 0 then (h.x * fx + h.z * fz - before) / dt else 0
	want.x, want.y, want.z = tx, 0, tz
	local vyTarget
	if input.up ~= input.down then
		want.y = if input.up then 1 else -1
		vyTarget = want.y * cfg.Climb * boost
		state.holdY = nil
	else
		local held = state.holdY
		local hold: number = if held ~= nil then held else car.pos.y
		state.holdY = hold
		-- no bob for a car resting on the surface below
		local bob = if car.height <= cfg.LandHeight then 0 else cfg.BobHeight * math.sin(TAU * env.now / cfg.BobPeriod)
		vyTarget = clamp((hold + bob - car.pos.y) * cfg.HoldGain, -cfg.Climb, cfg.Climb)
	end
	state.vy = approach(state.vy, vyTarget, cfg.ClimbAccel * dt)
	-- the stick's own speeds bounded too, so none builds up against a limit and turning back is never slowed
	local _
	h.x, state.vy, h.z, _ = bound(h.x, state.vy, h.z, car, env, want, state.floor, cfg)
	return aFwd
end

-- the legs within LegLevel of the height y on a flat surface
local function sharing(legs: { Leg }, y: number, cfg: Config): number
	local n = 0
	for _, leg in legs do
		if leg.flat and math.abs(leg.y - y) <= cfg.LegLevel then
			n += 1
		end
	end
	return n
end

-- the deck's level among the legs within reach (the flat level the most of them share, a tie to the one nearest the
-- surface under Root) and the highest surface under any of them; (nil, -math.huge) with no leg within reach
local function deckOf(car: Car, cfg: Config): (number?, number)
	local reach = car.pos.y - cfg.SettleEase - cfg.HoldAbove
	local under = car.pos.y - car.height
	local top, deck, most = -math.huge, nil :: number?, 0
	for _, leg in car.legs do
		if leg.y >= reach then
			top = math.max(top, leg.y)
			local n = if leg.flat then sharing(car.legs, leg.y, cfg) else 0
			if
				n > most or (n > 0 and n == most and deck ~= nil and math.abs(leg.y - under) < math.abs(deck - under))
			then
				deck, most = leg.y, n
			end
		end
	end
	return deck, top
end

-- the span (lo, hi) of the car's leg and belly points' offsets along the flat unit way (dx, dz)
local function span(car: Car, dx: number, dz: number): (number, number)
	local lo, hi = math.huge, -math.huge
	for _, leg in car.legs do
		local d = leg.x * dx + leg.z * dz
		lo, hi = math.min(lo, d), math.max(hi, d)
	end
	for _, b in car.belly do
		local d = b.x * dx + b.z * dz
		lo, hi = math.min(lo, d), math.max(hi, d)
	end
	return lo, hi
end

-- whether the flat offset (rx, rz) from Root is under the car's footprint: within its points' span along the unit
-- way (dx, dz) and across it
local function under(car: Car, rx: number, rz: number, dx: number, dz: number): boolean
	local lo, hi = span(car, dx, dz)
	local along = rx * dx + rz * dz
	if along < lo or along > hi then
		return false
	end
	lo, hi = span(car, -dz, dx)
	local across = -rx * dz + rz * dx
	return across >= lo and across <= hi
end

-- a belly point blocks when its surface is within reach and stands more than LegLevel over the deck (any surface
-- within reach blocks with no deck)
local function blocks(b: Under, deck: number?, reach: number, cfg: Config): boolean
	return b.y >= reach and (deck == nil or b.y > deck + cfg.LegLevel)
end

-- the unit way across the blocked belly points' line when the ease has none: across their line, or for a single point
-- (or several at one spot) along the hull's belly line (a rail crossing under the centre), else the pilot's forward;
-- to the pilot's forward side, or right where it is square
local function across(car: Car, deck: number?, reach: number, cfg: Config): (number, number)
	local fx, fz = SkyCarFlight.forward(car.look, car.sign)
	local first: Under?, last: Under? = nil, nil
	for _, b in car.belly do
		if blocks(b, deck, reach, cfg) then
			if first == nil then
				first = b
			end
			last = b
		end
	end
	if first == nil or last == nil then
		return fx, fz
	end
	local lx, lz = last.x - first.x, last.z - first.z
	local n = math.sqrt(lx * lx + lz * lz)
	local px, pz
	if n >= TINY then
		px, pz = -lz / n, lx / n
	else
		-- the hull's own line: its first belly point to its last
		local a, b = car.belly[1], car.belly[#car.belly]
		lx, lz = b.x - a.x, b.z - a.z
		n = math.sqrt(lx * lx + lz * lz)
		if n < TINY then
			return fx, fz
		end
		px, pz = lx / n, lz / n
	end
	local side = px * fx + pz * fz
	if math.abs(side) < TINY then
		-- square to the forward: the pilot's right, (-fz, fx)
		side = -px * fz + pz * fx
	end
	if side < 0 then
		return -px, -pz
	end
	return px, pz
end

-- the kept spot into state's floor and ease while it is still under the car; dropped once it is out
local function keptSpot(state: State, car: Car, cfg: Config)
	local y = state.spotY
	if y == nil then
		return
	end
	local dx, dz = state.spotDX, state.spotDZ
	if not under(car, state.spotX - car.pos.x, state.spotZ - car.pos.z, dx, dz) then
		state.spotY = nil
		return
	end
	local floor = state.floor
	state.floor = math.max(if floor ~= nil then floor else -math.huge, y + cfg.HoldAbove)
	if floor == nil then
		state.easeX, state.easeZ = dx, dz
	end
end

-- the blocked belly point farthest along the ease (unit dx, dz) kept as the spot
local function keepSpot(state: State, car: Car, deck: number?, reach: number, dx: number, dz: number, cfg: Config)
	local best: Under?, most = nil, -math.huge
	for _, b in car.belly do
		local d = b.x * dx + b.z * dz
		if blocks(b, deck, reach, cfg) and d > most then
			best, most = b, d
		end
	end
	if best ~= nil then
		state.spotX, state.spotZ, state.spotY = car.pos.x + best.x, car.pos.z + best.z, best.y
		state.spotDX, state.spotDZ = dx, dz
	end
end

-- the footing (items 68 and 69) into state: the deck, and while a leg within reach is not over it or a belly point
-- blocks, the floor and the unit way toward open deck: from the blocked points' mean toward the legs over deck's
-- (away from the blocked points' when no leg is over deck, across their line when that has no way); a blocked belly
-- spot is kept until it is out from under the car
local function footing(state: State, car: Car, cfg: Config)
	state.floor, state.deck, state.easeX, state.easeZ = nil, nil, 0, 0
	if state.landed or #car.legs == 0 then
		-- a car at rest stays put wherever it was set down, until it rises off it; no legs, no footing
		state.spotY = nil
		return
	end
	local deck, top = deckOf(car, cfg)
	state.deck = deck
	local reach = car.pos.y - cfg.SettleEase - cfg.HoldAbove
	local gx, gz, bx, bz, good, bad, blocked = 0, 0, 0, 0, 0, 0, 0
	for _, leg in car.legs do
		if deck ~= nil and leg.flat and math.abs(leg.y - deck) <= cfg.LegLevel then
			gx, gz, good = gx + leg.x, gz + leg.z, good + 1
		else
			bx, bz, bad = bx + leg.x, bz + leg.z, bad + 1
		end
	end
	for _, b in car.belly do
		if blocks(b, deck, reach, cfg) then
			bx, bz, bad, blocked = bx + b.x, bz + b.z, bad + 1, blocked + 1
			top = math.max(top, b.y)
		end
	end
	if top == -math.huge or (good == #car.legs and blocked == 0) then
		keptSpot(state, car, cfg)
		return
	end
	state.floor = top + cfg.HoldAbove
	local dx, dz = -bx / math.max(bad, 1), -bz / math.max(bad, 1)
	if good > 0 then
		dx, dz = dx + gx / good, dz + gz / good
	end
	local n = math.sqrt(dx * dx + dz * dz)
	if n >= TINY then
		dx, dz = dx / n, dz / n
	elseif blocked > 0 then
		dx, dz = across(car, deck, reach, cfg)
	else
		dx, dz = 0, 0
	end
	state.easeX, state.easeZ = dx, dz
	if blocked > 0 then
		keepSpot(state, car, deck, reach, dx, dz, cfg)
	else
		keptSpot(state, car, cfg)
	end
end

-- the footing's latch: DOWN with the stick at rest while the floor holds sets it; once all the legs are over deck after
-- it, the hold drops onto the deck so the car touches down, DOWN held or not. The stick or UP ends it
local function latch(state: State, input: Input)
	local up = input.up and not input.down
	local floor, held = state.floor, state.holdY
	if floor ~= nil and not up and input.move == 0 then
		if input.down then
			state.onto = true
		end
		return
	end
	local deck = state.deck
	if state.onto and floor == nil and deck ~= nil and held ~= nil and not up and input.move == 0 then
		state.holdY = math.min(held, deck)
	end
	state.onto = false
end

function SkyCarFlight.classify(
	speed: number,
	height: number,
	wasLanded: boolean,
	cfg: Config
): (boolean, boolean, boolean)
	local stopped = speed <= cfg.StillSpeed
	-- once landed it stays landed until it rises past a bob over LandHeight, so a hover at the line fires one touchdown
	local landed = stopped and height <= cfg.LandHeight + (if wasLanded then 2 * cfg.BobHeight else 0)
	return height <= cfg.ExitDrop, stopped, landed
end

local function readout(state: State, input: Input, car: Car, env: Env, cfg: Config, out: Out)
	local v = car.vel
	local speed = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
	local low, stopped, landed = SkyCarFlight.classify(speed, car.height, state.landed, cfg)
	-- never landed while a leg is off the deck (item 68)
	landed = landed and state.floor == nil
	local active = input.move ~= 0 or input.up ~= input.down
	out.speed, out.height = speed, car.height
	out.low = low
	out.stopped, out.landed = stopped, landed
	out.flew = state.stopped and not stopped and active
	out.touchdown = landed and not state.landed
	local street = env.street
	out.roof = out.touchdown and street ~= nil and car.pos.y - car.height - street > cfg.RoofAbove
	state.stopped, state.landed = stopped, landed
end

function SkyCarFlight.step(state: State, input: Input, car: Car, env: Env, cfg: Config, dt: number, out: Out)
	local now = env.now
	out.jolt = bump(state, car, now, cfg)
	footing(state, car, cfg)
	latch(state, input)
	local fx, fz = SkyCarFlight.forward(car.look, car.sign)
	local aFwd = drive(state, input, car, env, cfg, dt, fx, fz, state.want)
	-- the yaw: the pilot's right is a clockwise turn seen from above, a negative turn about +Y, on either bench
	local yawTarget = -clamp(input.turn, -1, 1) * math.rad(cfg.TurnRate)
	local k = if cfg.TurnEase > 0 then 1 - math.exp(-dt / cfg.TurnEase) else 1
	state.yaw += (yawTarget - state.yaw) * k
	out.yawRate = state.yaw
	-- the gust: sideways to the pilot's forward (the right is (-fz, 0, fx))
	local g = env.weather * ramp(car.height, cfg.GustFrom, cfg.GustFull)
	local push = cfg.GustSpeed * g * math.sin(TAU * now / cfg.GustPeriod)
	local left = hitLeft(state, now, cfg)
	local b, h, vel = state.bounce, state.h, out.vel
	vel.x, vel.y, vel.z, out.limit = bound(
		h.x - fz * push + b.x * left,
		state.vy + b.y * left,
		h.z + fx * push + b.z * left,
		car,
		env,
		state.want,
		state.floor,
		cfg
	)
	-- the lean in the pilot's frame, then into Root's by the bench (a half turn about Y flips pitch and roll)
	local along = h.x * fx + h.z * fz
	local aLat = along * -state.yaw
	local lean = math.rad(cfg.LeanMax)
	local roll = -clamp(math.rad(cfg.LeanGain) * aLat, -lean, lean)
	roll += math.rad(cfg.GustRock) * g * math.sin(TAU * now / (cfg.GustPeriod * PHI))
	local pitchMax = math.rad(cfg.PitchMax)
	local pitch = -clamp(math.rad(cfg.PitchGain) * aFwd, -pitchMax, pitchMax)
	out.roll, out.pitch = car.sign * roll, car.sign * pitch
	readout(state, input, car, env, cfg, out)
	local last = state.lastVel
	last.x, last.y, last.z = car.vel.x, car.vel.y, car.vel.z
	state.seen = true
end

function SkyCarFlight.limits(boxes: { Box }, tops: { number }, cfg: Config): Limits?
	if #boxes == 0 then
		return nil
	end
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, b in boxes do
		minX, maxX = math.min(minX, b.minX), math.max(maxX, b.maxX)
		minZ, maxZ = math.min(minZ, b.minZ), math.max(maxZ, b.maxZ)
	end
	local top = -math.huge
	for _, t in tops do
		top = math.max(top, t)
	end
	if top == -math.huge then
		return nil
	end
	local e = cfg.EdgeBeyond
	return {
		ceiling = top + cfg.CeilingAbove,
		minX = minX - e,
		maxX = maxX + e,
		minZ = minZ - e,
		maxZ = maxZ + e,
	}
end

function SkyCarFlight.cruise(lengths: { number }, glide: number): number?
	if #lengths == 0 or glide <= 0 then
		return nil
	end
	local sum = 0
	for _, l in lengths do
		sum += l
	end
	return sum / #lengths / glide
end

return table.freeze(SkyCarFlight)
