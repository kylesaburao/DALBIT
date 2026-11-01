--!strict
-- How each drone of the light show flies and drifts (docs/detail-notes/b5-features-design.md section 1): pure Luau, no
-- Roblox API, the values passed in (a DroneConfig), so the client (ReplicatedStorage.DalbitSky.Drones) and the offline
-- tests (studio/sky/tests/drones.luau) share one rule. Every result comes from the drone's index, the config's seeds and
-- the seconds into the show, so every client flies the same swarm from the server's clock. Positions are in DroneShow's
-- show coordinates: studs about a swarm's centre, u across (the viewers' right), v up, w toward the viewers.
--   DroneFlight.drones(config) -> { Drone }
--                                   -- config.Count drones' own draws (from config.Flight.seed): a take-off delay (a
--                                   -- share of the move, the first 0 and the last config.Flight.spread exactly), its
--                                   -- curve's bend aside (bow), its wobble's rate and phase on each axis and its
--                                   -- twinkle's phase (glint)
--   DroneFlight.ease(config, f)     -- a drone's own flight, 0 to 1 at f 0 to 1: it eases out, passes its place by
--                                   -- config.Flight.overshoot and brakes back over the last config.Flight.settle
--   DroneFlight.progress(config, drone, f) -> (q, p)
--                                   -- a drone f of the way into a step (DroneShow.at): q how far through its own
--                                   -- flight (0 before its take-off, 1 from its arrival), p its eased place (ease(q))
--   DroneFlight.travel(config, drone, f, a, b, dropFrom, dropTo) -> (u, v, w, q)
--                                   -- a drone between its places a and b (DroneShow points) f of the way into a step,
--                                   -- bending aside on its own curve, its drop eased from dropFrom to dropTo the same
--                                   -- way (subtracted from v); q as progress gives it
--   DroneFlight.gusts(config, length) -> { Gust }
--                                   -- the gusts of a show `length` seconds long (from config.Seed): one each
--                                   -- config.Wind.every seconds, up to jitter later, blowing toward +u or -u (dir)
--   DroneFlight.gust(config, gusts, t, u) -> number
--                                   -- the gust at a drone at `u`, t seconds into the show: a wave crossing Width in
--                                   -- config.Wind.cross seconds, config.Wind.seconds long where it passes, signed by
--                                   -- its direction (-1 to 1; 0 between gusts)
--   DroneFlight.drift(config, drone, gusts, t, u) -> (du, dv, dw, level)
--                                   -- the wind on a drone: its own wobble, the shared breeze and the gust's push (up
--                                   -- by config.Wind.lift of it), and the gust's level (DroneFlight.gust)
--   DroneFlight.twinkle(config, drone, t, level) -> number
--                                   -- how much its glow rises: 0 without a gust, up to config.Wind.twinkle at a gust's
--                                   -- peak, flickering at config.Wind.twinkleRate
-- ModuleScript at ReplicatedStorage.DalbitSky.DroneFlight. Mirror of studio/sky/client/DroneFlight.luau in the project
-- folder.
local DroneShow = require("./DroneShow")

type Config = typeof(require("./DroneConfig"))
type Point = DroneShow.Point

export type Drone = {
	delay: number, -- the share of a move before it takes off
	bow: number, -- its curve's bend aside, a signed share of its travel
	rate: { number }, -- radians a second: its wobble on u, v and w
	phase: { number }, -- radians: where each wobble starts
	glint: number, -- radians: where its twinkle starts
}
export type Gust = { start: number, dir: number }

local DroneFlight = {}

local TAU = 2 * math.pi
local AXES = 3 -- u, v and w
-- the draws' generator (Park and Miller's, as DroneShow's stars): every step exact in a double, so every client draws
-- the same
local MODULUS, MULTIPLIER = 2147483647, 16807

-- 0 to 1, a draw at a time, from a seed
local function stream(seed: number): () -> number
	local state = seed % MODULUS
	return function(): number
		state = (state * MULTIPLIER) % MODULUS
		return state / MODULUS
	end
end

-- 0 to 1 with no speed at either end (Perlin's smootherstep)
local function smoother(x: number): number
	return x * x * x * (x * (x * 6 - 15) + 10)
end

function DroneFlight.drones(config: Config): { Drone }
	local F, W = config.Flight, config.Wind
	local draw = stream(F.seed)
	local out: { Drone } = {}
	local low, high = math.huge, -math.huge
	for k = 1, config.Count do
		local delay = draw()
		local bow = (draw() * 2 - 1) * F.bow
		local rate, phase = {}, {}
		for axis = 1, AXES do
			rate[axis] = TAU / (W.wobbleFast + (W.wobbleSlow - W.wobbleFast) * draw())
			phase[axis] = TAU * draw()
		end
		out[k] = { delay = delay, bow = bow, rate = rate, phase = phase, glint = TAU * draw() }
		low, high = math.min(low, delay), math.max(high, delay)
	end
	-- the delays stretched over the spread: the first drone takes off at the move's start, the last at spread, so it
	-- lands at the move's end
	for _, drone in out do
		drone.delay = (drone.delay - low) / (high - low) * F.spread
	end
	return out
end

function DroneFlight.ease(config: Config, f: number): number
	local F = config.Flight
	if f <= 0 then
		return 0
	elseif f >= 1 then
		return 1
	end
	local brake = 1 - F.settle
	if f < brake then
		return smoother(f / brake) * (1 + F.overshoot)
	end
	return 1 + F.overshoot * (1 + math.cos(math.pi * (f - brake) / F.settle)) / 2
end

function DroneFlight.progress(config: Config, drone: Drone, f: number): (number, number)
	local q = math.clamp((f - drone.delay) / (1 - config.Flight.spread), 0, 1)
	return q, DroneFlight.ease(config, q)
end

function DroneFlight.travel(
	config: Config,
	drone: Drone,
	f: number,
	a: Point,
	b: Point,
	dropFrom: number,
	dropTo: number
): (number, number, number, number)
	local q, p = DroneFlight.progress(config, drone, f)
	local du, dv, dw = b.u - a.u, b.v - a.v, b.w - a.w
	-- the bend: across the travel in the show's plane, none at either end
	local side = if q > 0 and q < 1 then drone.bow * math.sin(math.pi * q) else 0
	local drop = dropFrom + (dropTo - dropFrom) * p
	return a.u + du * p - dv * side, a.v + dv * p + du * side - drop, a.w + dw * p, q
end

function DroneFlight.gusts(config: Config, length: number): { Gust }
	local W = config.Wind
	local draw = stream(config.Seed)
	local out: { Gust } = {}
	for i = 0, math.ceil(length / W.every) do
		local start = i * W.every + W.jitter * draw()
		table.insert(out, { start = start, dir = if draw() < 0.5 then -1 else 1 })
	end
	return out
end

function DroneFlight.gust(config: Config, gusts: { Gust }, t: number, u: number): number
	local W = config.Wind
	-- gust i starts in its own `every` seconds and is over before the next one's (jitter + cross + seconds < every), so
	-- only this period's gust and the last one's can be blowing
	local i = math.floor(t / W.every) + 1
	local level = 0
	for j = i - 1, i do
		local g = gusts[j]
		if g ~= nil then
			local across = (u * g.dir + config.Width / 2) / config.Width -- 0 at the edge it comes from, 1 at the far one
			local tau = (t - g.start - across * W.cross) / W.seconds
			if tau > 0 and tau < 1 then
				level += g.dir * math.sin(math.pi * tau) ^ 2
			end
		end
	end
	return level
end

function DroneFlight.drift(
	config: Config,
	drone: Drone,
	gusts: { Gust },
	t: number,
	u: number
): (number, number, number, number)
	local W = config.Wind
	local rate, phase = drone.rate, drone.phase
	-- two slow sways, half the breeze each, across; their cosines, lift of it, up and down
	local slow, fast = TAU * t / W.breezeSlow, TAU * t / W.breezeFast
	local half = W.breeze / 2
	local level = DroneFlight.gust(config, gusts, t, u)
	local push = W.gust * level
	local across = half * (math.sin(slow) + math.sin(fast)) + push
	local up = W.lift * (half * (math.cos(slow) + math.cos(fast)) + math.abs(push))
	return W.wobble * math.sin(rate[1] * t + phase[1]) + across,
		W.wobble * math.sin(rate[2] * t + phase[2]) + up,
		W.wobble * math.sin(rate[3] * t + phase[3]),
		level
end

function DroneFlight.twinkle(config: Config, drone: Drone, t: number, level: number): number
	local W = config.Wind
	return W.twinkle * math.abs(level) * (1 + math.sin(TAU * W.twinkleRate * t + drone.glint)) / 2
end

return table.freeze(DroneFlight)
