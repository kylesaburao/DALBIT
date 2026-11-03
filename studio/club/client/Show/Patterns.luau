--!strict
-- The show core's pattern primitives (brief 41 item 5): spatial fields that place a target from a phase, and the
-- intensity envelopes the heads' scenes use, a port of the reference's psc/patterns.py plus the scene catalogue's
-- illumination types (archive docs/12-presets-and-configuration.md). Every function is a pure function of its
-- arguments: seekable, with no accumulated state and no frame dependence, and none changes the beat map (I04).
--
-- Units: phases are cycles (1 is one full turn), beats are musical beats, lengths are the manifest's unit, and every
-- intensity is a fraction in [0, 1] of the fixture's calibrated maximum.
--
-- Spatial fields:
--   orbit(center: Vec3, radiusX: number, radiusZ: number, phase: number, height: number) -> Vec3: the point
--     center + (radiusX cos 2 pi phase, height, radiusZ sin 2 pi phase), an ellipse in the horizontal plane;
--   figureEight(center: Vec3, radiusX: number, radiusZ: number, phase: number) -> Vec3: the point
--     center + (radiusX sin 2 pi phase, 0, radiusZ sin 4 pi phase);
--   travelingWave(coordinate: number, beat: number, period: number, cycles: number) -> number: a value in [-1, 1],
--     sin 2 pi (beat / period - cycles * coordinate), a wave travelling along a topology coordinate.
-- Envelopes:
--   pulse(beat, every, width, phase, base, peak) -> number: a finite smooth pulse every `every` beats from `phase`,
--     sin^2 over its first `width` beats (zero slope at both ends) between base and peak, base elsewhere. It is not a
--     flash-safety guarantee: Comfort picks `every`;
--   decayPulse(beat: number, every: number, tau: number, phase: number) -> number: exp(-x / tau) where x is the beats
--     since the last pulse, in (0, 1];
--   smoothNoise(key: string, time: number, interval: number) -> number: seekable C2 value noise in [0, 1): knots every
--     `interval` (in time's own unit) take KeyedRandom.unit of (key, the knot index as decimal text), blended by the
--     quintic smoothstep. A knot index of negative zero hashes as "0", as the reference's int does;
--   steady(level: number) -> number: the constant level (the catalogue's `steady`; its entry and exit fades are the
--     transition's, not the envelope's);
--   breathing(beat, period, phase, floor, peak) -> number: a low-frequency raised cosine, floor at `phase`, peak half
--     a period later, back to floor after `period` beats;
--   pairedPulse(beat, group: PairGroup, every, width, phase, floor, peak) -> number: two stable groups alternate.
--     Counting subdivisions of `every` beats from `phase`, group A pulses on the even ones (0, 2, 4, ...) and group B
--     on the odd ones, each a `pulse` of `width` beats between floor and peak. The combined pair flashes once per
--     `every` beats, so `every` is the subdivision Comfort.subdivision returns.
--   PairGroup: the frozen names of pairedPulse's two groups, A and B.
-- Invalid parameters (a non-positive period, interval, every or tau; a width outside (0, every]; intensities outside
-- 0 <= floor <= peak <= 1) raise an error naming the function, as the reference raises ValueError: they are
-- configuration errors the adapter rejects when it builds a scene, so the per-frame path allocates no failure record.
-- Pure: no Roblox API, no Kit, no state. ModuleScript at ReplicatedStorage.DalbitClub.Show.Patterns. Mirror of
-- studio/club/client/Show/Patterns.luau.
local ShowTypes = require("./ShowTypes")
local KeyedRandom = require("./KeyedRandom")

type Vec3 = ShowTypes.Vec3

local Patterns = {}

-- pairedPulse's two groups
export type PairGroup = "a" | "b"
local PAIR_GROUP: { A: PairGroup, B: PairGroup } = { A = "a", B = "b" }
Patterns.PairGroup = table.freeze(PAIR_GROUP)

local TAU = 2 * math.pi
-- intensities are fractions of the calibrated maximum
local INTENSITY_MIN = 0
local INTENSITY_MAX = 1
-- a pair's two groups share one schedule of twice the subdivision, group B offset by one subdivision
local PAIR_CYCLE = 2

local function fail(name: string, what: string): never
	error("Patterns." .. name .. ": " .. what, 3)
end

local function add(a: Vec3, b: Vec3): Vec3
	return { x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }
end

-- the reference's motion.smooth5: the rest-to-rest quintic 10u^3 - 15u^4 + 6u^5 on u clamped to [0, 1]
local function smooth5(u: number): number
	local c = math.clamp(u, 0, 1)
	return c * c * c * (10 + c * (-15 + 6 * c))
end

-- floor <= peak, both in [0, 1]; written positively so a NaN fails
local function validLevels(floor: number, peak: number): boolean
	return floor >= INTENSITY_MIN and floor <= peak and peak <= INTENSITY_MAX
end

function Patterns.orbit(center: Vec3, radiusX: number, radiusZ: number, phase: number, height: number): Vec3
	local a = TAU * phase
	return add(center, { x = radiusX * math.cos(a), y = height, z = radiusZ * math.sin(a) })
end

function Patterns.figureEight(center: Vec3, radiusX: number, radiusZ: number, phase: number): Vec3
	local a = TAU * phase
	return add(center, { x = radiusX * math.sin(a), y = 0, z = radiusZ * math.sin(2 * a) })
end

function Patterns.travelingWave(coordinate: number, beat: number, period: number, cycles: number): number
	if not (period > 0) then
		fail("travelingWave", "period must be positive")
	end
	return math.sin(TAU * (beat / period - cycles * coordinate))
end

function Patterns.pulse(beat: number, every: number, width: number, phase: number, base: number, peak: number): number
	if not (every > 0 and width > 0 and width <= every and validLevels(base, peak)) then
		fail("pulse", "needs every > 0, 0 < width <= every and 0 <= base <= peak <= 1")
	end
	local x = (beat - phase) % every
	if x >= width then
		return base
	end
	local s = math.sin(math.pi * x / width)
	return base + (peak - base) * s * s
end

function Patterns.decayPulse(beat: number, every: number, tau: number, phase: number): number
	if not (every > 0 and tau > 0) then
		fail("decayPulse", "needs a positive interval and decay")
	end
	return math.exp(-((beat - phase) % every) / tau)
end

function Patterns.smoothNoise(key: string, time: number, interval: number): number
	if not (interval > 0) then
		fail("smoothNoise", "interval must be positive")
	end
	local index = math.floor(time / interval)
	local keyed = KeyedRandom.extend(KeyedRandom.EMPTY, key)
	local a = KeyedRandom.toUnit(KeyedRandom.extend(keyed, KeyedRandom.fromInt(index)))
	local b = KeyedRandom.toUnit(KeyedRandom.extend(keyed, KeyedRandom.fromInt(index + 1)))
	return a + (b - a) * smooth5(time / interval - index)
end

function Patterns.steady(level: number): number
	if not (level >= INTENSITY_MIN and level <= INTENSITY_MAX) then
		fail("steady", "level must be in [0, 1]")
	end
	return level
end

function Patterns.breathing(beat: number, period: number, phase: number, floor: number, peak: number): number
	if not (period > 0 and validLevels(floor, peak)) then
		fail("breathing", "needs period > 0 and 0 <= floor <= peak <= 1")
	end
	local raised = (1 - math.cos(TAU * (beat - phase) / period)) / 2
	return floor + (peak - floor) * raised
end

function Patterns.pairedPulse(
	beat: number,
	group: PairGroup,
	every: number,
	width: number,
	phase: number,
	floor: number,
	peak: number
): number
	if not (every > 0 and width > 0 and width <= every and validLevels(floor, peak)) then
		fail("pairedPulse", "needs every > 0, 0 < width <= every and 0 <= floor <= peak <= 1")
	end
	local start = phase
	if group == PAIR_GROUP.B then
		start = phase + every
	elseif group ~= PAIR_GROUP.A then
		fail("pairedPulse", "unknown group " .. tostring(group))
	end
	return Patterns.pulse(beat, PAIR_CYCLE * every, width, start, floor, peak)
end

return table.freeze(Patterns)
