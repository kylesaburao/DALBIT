--!strict
-- The player-flown sky car's flight (brief 69 items 3, 8, 12, 18, 28, 29, 30, 39, 46): one pure step from the pilot's
-- input and the car's state to the drive's targets, so the offline test drives it. Pure Luau, no Roblox API; every
-- number is Kit.SkyCar.Flight's (Config), passed in. The pilot's client glue (SkyCarPilot) runs it each frame and sets
-- the drive from its Out.
-- The car has no front (item 29 as clarified): the pilot sits at the centre of either bench and the car flies the way
-- the pilot faces, Car.sign times Root's flat look (sign +1 on the bench facing Root's look, -1 on the other). Out's
-- pitch and roll are in Root's frame, so the glue lays them on Root as they are and the lean is right on either bench.
--   cruise   the stick's speed is Env.cruise (the fleet's, item 12), times Boost while boost is held, eased toward at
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
--   gusts    (item 39) from GustFrom studs above the surface below, full by GustFull, times Env.weather (0 dry to 1,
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
	SettleSpeed: number,
	StillSpeed: number,
	RoofAbove: number,
}
export type Limits = { ceiling: number, minX: number, maxX: number, minZ: number, maxZ: number }
export type Box = { minX: number, maxX: number, minZ: number, maxZ: number }
-- move: forward (+) and back (-), -1..1; turn: the pilot's right (+) and left (-), -1..1
export type Input = { move: number, turn: number, up: boolean, down: boolean, boost: boolean }
-- pos: Root's world position; vel: its velocity; look: Root's look; sign: the pilot's bench (+1 or -1); height: to the
-- surface below; hit: a contact normal the glue found (pointing away from the obstacle), or nil
export type Car = { pos: Vec, vel: Vec, look: Vec, sign: number, height: number, hit: Vec? }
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
-- SettleSpeed, so the car settles onto it (answer 14)
local function bound(
	x: number,
	y: number,
	z: number,
	car: Car,
	env: Env,
	want: Vec,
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
	h.x, state.vy, h.z, _ = bound(h.x, state.vy, h.z, car, env, want, cfg)
	return aFwd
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
