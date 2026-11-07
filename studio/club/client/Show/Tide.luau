--!strict
-- The show core's tidal motion (brief 41 item 15; archive docs/12 "TIDAL", "AFTERGLOW" and docs/07's traveling wave):
-- a broad wave across the slots whose amplitude swells slowly and whose travel reverses at the phrase. Every value is
-- a pure function of the beat and what was compiled once, so a seek or a late join agrees with every frame. In a cue
-- starting at beat b0, with s = beat - b0, period P = periodBeats and a fixture's slot coordinate u (GroupSlot.u):
--   - the target is docs/07's traveling wave over the zone's floor centre c = (c.x, c.y - h.y, c.z): along the zone's
--     long horizontal axis e1 (x when halfExtents.x >= halfExtents.z, else z, as Groupings' spatial banks) the slot's
--     place c + a (2u - 1) e1, and across it the wave b f A(s) Patterns.travelingWave(u, d F(s), P, cycles) e2, where
--     a and b are the long and short half extents times spreadShare;
--   - d (+1 or -1) is the cue's keyed direction and R its keyed reversal interval, P or P / 2 (one KeyedRandom unit
--     over the cue's variationKey: its first half picks d, its second bit R), both fixed per cue;
--   - F(s) is the travel in beats: it runs forward at rate 1 and reverses at every R beats from the cue start
--     (s = R, 2R, ...), the rate turning from +1 to -1 (or back) along a half sine over the reversalShare R beats
--     either side of each mark, so the wave's phase is continuous with a continuous rate through every reversal
--     (a cue of R beats or fewer never reverses: its reversal is the phrase boundary). |dF/ds| <= 1 everywhere;
--   - A(s) = swellFloor + (1 - swellFloor) (1 - cos(2 pi s / (swellPeriods P))) / 2 is the slow swell, at its floor
--     at the cue start and full after swellPeriods P / 2 beats;
--   - f = min(motionScale, allowed) shrinks the wave's amplitude, never the slots' spread or the phase, so a comfort
--     change keeps the phase (Comfort.motionScale never exceeds 1). allowed is the rate check: at prepare each
--     fixture's wave segment (its slot's place, the across offset over [-f b, f b] at SAMPLES + 1 even points) is
--     measured at LEVELS factors f = k / LEVELS with the speed bound f b (2 pi / P + (1 - swellFloor) pi /
--     (swellPeriods P)) per beat at the beat map's shortest beat, along e2 (PathRate.worstShare, singular and
--     unreachable samples skipped as Orbit's, PathRate.levelShares). Per frame allowed is PathRate.allowedScale at
--     speed motionScale; reason Downgraded means exactly that allowed is below motionScale, so a wave the caps can't
--     follow is shrunk explicitly (I12);
--   - speed is motionScale; pan and tilt are Aim.aimAt's pose nearest the fixture's rest, Unreachable nil (I12).
-- The shape (TideShape) is the spec's extras (SceneExtras), each missing one at its default:
--   - tide_cycles, cycles: the spatial wave cycles across the slots; default Tide.CYCLES, in (0, inf);
--   - tide_swell_floor, swellFloor: the swell's floor, a share of the full amplitude; default Tide.SWELL_FLOOR, in
--     [0, 1];
--   - tide_swell_periods, swellPeriods: the swell's period in geometry periods; default Tide.SWELL_PERIODS, in
--     (0, inf);
--   - tide_reversal_share, reversalShare: the share of R the rate takes to turn either side of each mark; default
--     Tide.REVERSAL_SHARE, in (0, 1/2], so the windows either side of two marks never overlap.
--
-- API:
--   Tide.CYCLES, Tide.SWELL_FLOOR, Tide.SWELL_PERIODS, Tide.REVERSAL_SHARE   the shape's defaults
--   Tide.SAMPLES, Tide.LEVELS                                                the rate check's resolution
--   Tide.EXTRAS                                                              the shape's ExtraDefs
--   Tide.DEFAULT_SHAPE                                                       every default, frozen
--   Tide.valid(spec, zones) -> boolean                                       the spec's fields and its extras
--   Tide.shape(spec) -> TideShape                                            frozen, the spec's extras or defaults
--   Tide.variation(variationKey, periodBeats) -> (direction, reversalBeats)   +1 or -1, and P or P / 2
--   Tide.travel(s, reversalBeats, reversalShare?) -> number                   F(s), in beats (nil: the default)
--   Tide.swell(s, periodBeats, shape?) -> number                              A(s), in [swellFloor, 1] (nil: defaults)
--   Tide.prepare(fixture, rest, u, spec, zone, shortestBeat) -> TideFixture   at the spec's shape
--   Tide.compile(startBeat, variationKey, periodBeats, shape?) -> TideCue     frozen, one per cue (nil: defaults)
--   Tide.amplitudeFactor(prepared, motionScale) -> (number, boolean)          f and whether the rate check lowered it
--   Tide.offset(prepared, cue, beat, f) -> number                             the across offset b f A(s) wave
--   Tide.aim(prepared, cue, beat, motionScale) -> (pan?, tilt?, speed, reason?)
-- aim writes its target into the prepared fixture's own scratch point and allocates only what Aim.aimAt returns; the
-- other per-frame calls allocate nothing. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames, Aim,
-- KeyedRandom, PathRate, Patterns, SceneExtras and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.Tide.
-- Mirror of studio/club/client/Show/Tide.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Aim = require("./Aim")
local KeyedRandom = require("./KeyedRandom")
local PathRate = require("./PathRate")
local Patterns = require("./Patterns")
local SceneExtras = require("./SceneExtras")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type RestPose = ShowTypes.RestPose
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type ExtraDef = SceneExtras.ExtraDef

-- the tide's shape, the spec's extras (the header's table)
export type TideShape = { cycles: number, swellFloor: number, swellPeriods: number, reversalShare: number }

-- one fixture's tidal constants: its slot's place on the zone floor, the wave's full amplitude b along e2 (alongX:
-- e1 is x and e2 is z, else the other way), its worst share of the caps per amplitude level (shares[k + 1] at factor
-- k / LEVELS; empty without limits), the shape it was measured at and the point aim writes its target into
export type TideFixture = {
	fixture: Fixture,
	rest: RestPose,
	u: number,
	place: Vec3,
	alongX: boolean,
	amplitude: number,
	shares: { number },
	shape: TideShape,
	scratch: Vec3,
}

-- one cue's tide: its start beat, keyed direction and reversal interval, the period and the shape
export type TideCue = {
	startBeat: number,
	direction: number,
	reversalBeats: number,
	periodBeats: number,
	shape: TideShape,
}

local REASON = ShowNames.Reason
local TAU = 2 * math.pi
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1
-- the keyed unit's halves: below SPLIT one way, at or above it the other; its doubled fraction picks the interval
local SPLIT = 0.5
local DOUBLE = 2
-- the shorter reversal interval is half the period
local HALF = 0.5
local EXTRA = ShowNames.Extra

local Tide = {}

-- the rate check's per-sample route, read once here instead of through PathRate's table on each sample
local worstShare = PathRate.worstShare

-- spatial wave cycles across the slots: one broad wave
Tide.CYCLES = 1
-- the swell's floor, a share of the full amplitude
Tide.SWELL_FLOOR = 0.5
-- the swell's period in geometry periods: full after one period, back at the floor after two
Tide.SWELL_PERIODS = 2
-- the share of the reversal interval the rate takes to turn either side of each mark
Tide.REVERSAL_SHARE = 1 / 8
-- the rate check's points along a wave segment and its amplitude levels
local SAMPLES = 64
Tide.SAMPLES = SAMPLES
Tide.LEVELS = 64

-- the shape's extras; the reversal windows either side of each mark never overlap, so the share is at most HALF
local OPEN, CLOSED, UNBOUNDED = SceneExtras.OPEN, SceneExtras.CLOSED, SceneExtras.UNBOUNDED
local CYCLES_DEF = SceneExtras.def(EXTRA.TideCycles, Tide.CYCLES, 0, UNBOUNDED, OPEN, OPEN)
local SWELL_FLOOR_DEF = SceneExtras.def(EXTRA.TideSwellFloor, Tide.SWELL_FLOOR, SHARE_MIN, SHARE_MAX, CLOSED, CLOSED)
local SWELL_PERIODS_DEF = SceneExtras.def(EXTRA.TideSwellPeriods, Tide.SWELL_PERIODS, 0, UNBOUNDED, OPEN, OPEN)
local REVERSAL_SHARE_DEF = SceneExtras.def(EXTRA.TideReversalShare, Tide.REVERSAL_SHARE, 0, HALF, OPEN, CLOSED)
local EXTRAS: { ExtraDef } = table.freeze({ CYCLES_DEF, SWELL_FLOOR_DEF, SWELL_PERIODS_DEF, REVERSAL_SHARE_DEF })
Tide.EXTRAS = EXTRAS

local DEFAULT_SHAPE: TideShape = table.freeze({
	cycles = Tide.CYCLES,
	swellFloor = Tide.SWELL_FLOOR,
	swellPeriods = Tide.SWELL_PERIODS,
	reversalShare = Tide.REVERSAL_SHARE,
})
Tide.DEFAULT_SHAPE = DEFAULT_SHAPE

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

function Tide.valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and positive(spec.periodBeats)
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
		and SceneExtras.valid(spec, Tide.EXTRAS)
end

function Tide.shape(spec: SceneSpec): TideShape
	return table.freeze({
		cycles = SceneExtras.value(spec, CYCLES_DEF),
		swellFloor = SceneExtras.value(spec, SWELL_FLOOR_DEF),
		swellPeriods = SceneExtras.value(spec, SWELL_PERIODS_DEF),
		reversalShare = SceneExtras.value(spec, REVERSAL_SHARE_DEF),
	})
end

function Tide.variation(variationKey: string, periodBeats: number): (number, number)
	local unit = KeyedRandom.unit({ variationKey })
	local direction = if unit < SPLIT then 1 else -1
	local halved = (unit * DOUBLE) % 1 < SPLIT
	return direction, if halved then periodBeats * HALF else periodBeats
end

function Tide.travel(s: number, reversalBeats: number, reversalShare: number?): number
	local h = reversalBeats * (if reversalShare ~= nil then reversalShare else Tide.REVERSAL_SHARE)
	if s < reversalBeats - h then
		return s
	end
	-- the reversal window j (centred on the mark j R) that s has entered, and s's offset from that mark
	local j = math.floor((s + h) / reversalBeats)
	local t = s - j * reversalBeats
	-- the travel at each window's edges: R - h after an odd mark's forward run, h after an even mark's backward run
	local base = if j % 2 == 1 then reversalBeats - h else h
	local before = if j % 2 == 1 then 1 else -1
	if t < h then
		return base + before * (2 * h / math.pi) * math.cos(math.pi * t / (2 * h))
	end
	return base - before * (t - h)
end

function Tide.swell(s: number, periodBeats: number, shape: TideShape?): number
	local at = if shape ~= nil then shape else Tide.DEFAULT_SHAPE
	local raised = (1 - math.cos(TAU * s / (at.swellPeriods * periodBeats))) / 2
	return at.swellFloor + (1 - at.swellFloor) * raised
end

-- the worst share of the caps along the fixture's wave segment at amplitude factor f, the target moving at most speed
-- units per second per unit amplitude across the zone, at least floor
local function shareAt(prepared: TideFixture, speed: number, f: number, floor: number): number
	local limits = prepared.fixture.limits
	if limits == nil then
		return 0
	end
	local b = prepared.amplitude * f
	local v = speed * b
	local alongX = prepared.alongX
	local vx, vz = if alongX then 0 else v, if alongX then v else 0
	local fixture = prepared.fixture
	local place = prepared.place
	local placeX, placeY, placeZ = place.x, place.y, place.z
	local worst = floor
	for i = 0, SAMPLES do
		local across = b * (2 * i / SAMPLES - 1)
		local px = if alongX then placeX else placeX + across
		local pz = if alongX then placeZ + across else placeZ
		worst = worstShare(fixture, limits, worst, px, placeY, pz, vx, 0, vz)
	end
	return worst
end

function Tide.prepare(
	fixture: Fixture,
	rest: RestPose,
	u: number,
	spec: SceneSpec,
	zone: Zone,
	shortestBeat: number
): TideFixture
	local c, h = zone.center, zone.halfExtents
	local alongX = h.x >= h.z
	local long = (if alongX then h.x else h.z) * spec.spreadShare
	local slot = long * (2 * u - 1)
	local floorY = c.y - h.y
	local prepared: TideFixture = {
		fixture = fixture,
		rest = rest,
		u = u,
		place = table.freeze(if alongX then Vec.new(c.x + slot, floorY, c.z) else Vec.new(c.x, floorY, c.z + slot)),
		alongX = alongX,
		amplitude = (if alongX then h.z else h.x) * spec.spreadShare,
		shares = table.freeze({}),
		shape = Tide.shape(spec),
		scratch = Vec.new(c.x, floorY, c.z),
	}
	if fixture.limits ~= nil then
		local p, shape = spec.periodBeats, prepared.shape
		-- the across speed per unit amplitude, per second at the shortest beat: the wave's and the swell's maxima
		local speed = (TAU / p + (1 - shape.swellFloor) * math.pi / (shape.swellPeriods * p)) / shortestBeat
		prepared.shares = PathRate.levelShares(Tide.LEVELS, function(f: number, floor: number): number
			return shareAt(prepared, speed, f, floor)
		end)
	end
	return table.freeze(prepared)
end

function Tide.compile(startBeat: number, variationKey: string, periodBeats: number, shape: TideShape?): TideCue
	local direction, reversalBeats = Tide.variation(variationKey, periodBeats)
	return table.freeze({
		startBeat = startBeat,
		direction = direction,
		reversalBeats = reversalBeats,
		periodBeats = periodBeats,
		shape = if shape ~= nil then shape else Tide.DEFAULT_SHAPE,
	})
end

function Tide.amplitudeFactor(prepared: TideFixture, motionScale: number): (number, boolean)
	local f = math.min(motionScale, PathRate.allowedScale(prepared.shares, motionScale, motionScale))
	return f, f < motionScale
end

function Tide.offset(prepared: TideFixture, cue: TideCue, beat: number, f: number): number
	local s = beat - cue.startBeat
	local shape = cue.shape
	local phaseBeats = cue.direction * Tide.travel(s, cue.reversalBeats, shape.reversalShare)
	local wave = Patterns.travelingWave(prepared.u, phaseBeats, cue.periodBeats, shape.cycles)
	return prepared.amplitude * f * Tide.swell(s, cue.periodBeats, shape) * wave
end

function Tide.aim(
	prepared: TideFixture,
	cue: TideCue,
	beat: number,
	motionScale: number
): (number?, number?, number, Reason?)
	local f, lowered = Tide.amplitudeFactor(prepared, motionScale)
	local across = Tide.offset(prepared, cue, beat, f)
	local place, target = prepared.place, prepared.scratch
	target.x, target.y, target.z = place.x, place.y, place.z
	if prepared.alongX then
		target.z += across
	else
		target.x += across
	end
	local pose = Aim.aimAt(prepared.fixture, target, prepared.rest)
	if not pose.ok then
		return nil, nil, motionScale, pose.reason
	end
	return pose.value.pan, pose.value.tilt, motionScale, if lowered then REASON.Downgraded else nil
end

return table.freeze(Tide)
