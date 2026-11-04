--!strict
-- The ring families' test venue (not a suite; spiral.luau and crowns.luau require it): the catalogue's heads rows for
-- CONVERGENCE, BLOOM, SUPERNOVA and FINALE (archive examples/presets.json, the numbers fixtures/scenespecs.luau carries
-- on the framework's branch) as SceneSpecs with the framework tests' venue knobs, two rigs, a SceneContext built as
-- ShowCompile builds it, and the sampled rate sweep the suites assert on.
--   RingScenes.KNOBS                                   spreadShare, groups, pulseEvery, pulseWidth (specs.luau's)
--   RingScenes.spec(sceneId, zoneId) -> SceneSpec      the catalogue row with KNOBS
--   RingScenes.rig(count?) -> Venue                    the tests' synthetic rig (rig.luau), its first count heads
--   RingScenes.eclipse() -> Venue                      ECLIPSE's 12 heads (fixtures/eclipseheads.luau, as
--                                                      baselinegolden.luau builds them) with b1's moment caps over the pit
--   RingScenes.slowed(venue, share) -> Venue           the venue with every head's rate caps times share
--   RingScenes.context(venue, sceneId, spec) -> SceneContext
--   RingScenes.cue(sceneId, startBeat, endBeat, key) -> ScoreCue
--   RingScenes.sweep(venue, compiled, cue, motionScale) -> Sweep
--       every Aim head's aim at SWEEP_STEP beats over the cue: the worst ratio of a frame's joint speed (the wrapped pan
--       and the tilt difference over the frame's seconds) to its caps times the speed share, outside NADIR_CONE of
--       straight down (the foot point, where the renderer's caps carry the pass), and the counts of frames, of nadir
--       frames, of Downgraded frames and of nil frames (each asserted Unreachable)
--   RingScenes.floorPoint(fixture, pan, tilt, floorY) -> Vec3   where the beam meets the plane y = floorY
--   RingScenes.polar(ring, point) -> (rho, turns)      a floor point's radius share and angle on a RingPath ring
local ShowTypes = require("../../../client/Show/ShowTypes")
local ShowNames = require("../../../client/Show/ShowNames")
local SceneTypes = require("../../../client/Show/SceneTypes")
local Aim = require("../../../client/Show/Aim")
local BeatMap = require("../../../client/Show/BeatMap")
local Groupings = require("../../../client/Show/Groupings")
local RingPath = require("../../../client/Show/RingPath")
local Vec = require("../../../client/Show/Vec")
local Rig = require("../rig")
local Eclipse = require("./eclipseheads")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type SceneId = ShowTypes.SceneId
type SceneSpec = ShowTypes.SceneSpec
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type Ring = RingPath.Ring

export type Venue = {
	fixtures: { Fixture },
	rests: { RestPose },
	zones: { [string]: Zone },
	zoneId: string,
	map: BeatMap.BeatMap,
	beatSeconds: number,
}

export type Sweep = { worst: number, frames: number, nadir: number, downgraded: number, unreachable: number }

-- a catalogue row's own fields
type Row = {
	pattern: ShowTypes.Pattern,
	grouping: ShowTypes.Grouping,
	periodBeats: number,
	envelope: ShowTypes.Envelope,
	floor: number,
	peak: number,
	entry: ShowTypes.Transition,
	exit: ShowTypes.Transition,
	durationBeats: number,
	rare: boolean,
}

local SCENE = ShowNames.SceneId
local PATTERN = ShowNames.Pattern
local GROUPING = ShowNames.Grouping
local ENVELOPE = ShowNames.Envelope
local TRANSITION = ShowNames.Transition
local REASON = ShowNames.Reason
local QUARTER = math.pi / 2
-- the sweep's step in beats, and the cone round straight down it leaves to the renderer's caps (baselinegolden's)
local SWEEP_STEP = 1 / 32
local NADIR_CONE = math.rad(15)
local ECLIPSE_PIT = "pit"

local ROWS: { [string]: Row } = {
	[SCENE.Convergence] = {
		pattern = PATTERN.ConvergingSpiral,
		grouping = GROUPING.Distributed,
		periodBeats = 16,
		envelope = ENVELOPE.Rising,
		floor = 0.2,
		peak = 0.75,
		entry = TRANSITION.Collapse,
		exit = TRANSITION.DarkTravel,
		durationBeats = 32,
		rare = false,
	},
	[SCENE.Bloom] = {
		pattern = PATTERN.BreathingCrown,
		grouping = GROUPING.RadialSectors,
		periodBeats = 16,
		envelope = ENVELOPE.SoftPulse,
		floor = 0.65,
		peak = 0.95,
		entry = TRANSITION.Expansion,
		exit = TRANSITION.Morph,
		durationBeats = 32,
		rare = false,
	},
	[SCENE.Supernova] = {
		pattern = PATTERN.RadialCrown,
		grouping = GROUPING.RadialSectors,
		periodBeats = 4,
		envelope = ENVELOPE.Impact,
		floor = 0.65,
		peak = 1,
		entry = TRANSITION.BlackoutReveal,
		exit = TRANSITION.LayerRemoval,
		durationBeats = 8,
		rare = true,
	},
	[SCENE.Finale] = {
		pattern = PATTERN.BreathingCrown,
		grouping = GROUPING.RadialSectors,
		periodBeats = 32,
		envelope = ENVELOPE.Falling,
		floor = 0.2,
		peak = 0.8,
		entry = TRANSITION.Expansion,
		exit = TRANSITION.LayerRemoval,
		durationBeats = 32,
		rare = false,
	},
}

local RingScenes = {}

RingScenes.KNOBS = table.freeze({ spreadShare = 0.7, groups = 4, pulseEvery = 1, pulseWidth = 0.22 })

function RingScenes.spec(sceneId: SceneId, zoneId: string): SceneSpec
	local row = ROWS[sceneId]
	assert(row ~= nil, "no catalogue row for " .. sceneId)
	return {
		pattern = row.pattern,
		grouping = row.grouping,
		periodBeats = row.periodBeats,
		envelope = row.envelope,
		floor = row.floor,
		peak = row.peak,
		activeShare = 1,
		entry = row.entry,
		exit = row.exit,
		durationBeats = row.durationBeats,
		rare = row.rare,
		zoneId = zoneId,
		spreadShare = RingScenes.KNOBS.spreadShare,
		groups = RingScenes.KNOBS.groups,
		pulseEvery = RingScenes.KNOBS.pulseEvery,
		pulseWidth = RingScenes.KNOBS.pulseWidth,
	}
end

local function beatMap(): BeatMap.BeatMap
	local map = BeatMap.fromAnalysis(Rig.analysis(Rig.BPM))
	assert(map.ok, "beat map")
	return map.value
end

local function restsOf(fixtures: { Fixture }): { RestPose }
	local rests: { RestPose } = {}
	for i, f in fixtures do
		rests[i] = f.rest :: RestPose
	end
	return rests
end

local function venue(fixtures: { Fixture }, zones: { [string]: Zone }, zoneId: string): Venue
	return {
		fixtures = fixtures,
		rests = restsOf(fixtures),
		zones = zones,
		zoneId = zoneId,
		map = beatMap(),
		beatSeconds = 60 / Rig.BPM,
	}
end

function RingScenes.rig(count: number?): Venue
	local manifest = Rig.manifest()
	local fixtures: { Fixture } = {}
	for i, f in manifest.fixtures do
		if count == nil or i <= count then
			table.insert(fixtures, f)
		end
	end
	local zones: { [string]: Zone } = {}
	for _, z in manifest.zones do
		zones[z.id] = z
	end
	return venue(fixtures, zones, Rig.PIT)
end

local function yawMat(deg: number): Mat3
	local c, s = math.cos(math.rad(deg)), math.sin(math.rad(deg))
	return { r00 = c, r01 = 0, r02 = s, r10 = 0, r11 = 1, r12 = 0, r20 = -s, r21 = 0, r22 = c }
end

local function eclipseLimits(): Limits
	local K = Eclipse.kit
	local pan = K.PAN_HALF_TURNS * math.pi
	return {
		panMin = -pan,
		panMax = pan,
		tiltMin = -QUARTER,
		tiltMax = math.rad(K.HEAD_TILT_MAX) - QUARTER,
		panVelocity = math.rad(K.HEAD_PAN_SPEED * K.MOMENT_SPEED),
		tiltVelocity = math.rad(K.HEAD_TILT_SPEED * K.MOMENT_SPEED),
		panAcceleration = math.rad(K.MOMENT_ACCEL),
		tiltAcceleration = math.rad(K.MOMENT_ACCEL),
	}
end

function RingScenes.eclipse(): Venue
	local fixtures: { Fixture } = {}
	for _, h in Eclipse.heads do
		table.insert(fixtures, {
			id = h.name,
			family = ShowNames.Family.MovingHead,
			zoneId = ECLIPSE_PIT,
			bindingKey = h.name,
			position = h.origin,
			rotation = yawMat(h.yaw),
			capabilities = { ShowNames.Capability.Intensity, ShowNames.Capability.Aim },
			tags = {},
			coordinate = {},
			phase = (h.n - 1) / #Eclipse.heads,
			limits = eclipseLimits(),
			rest = { pan = 0, tilt = -QUARTER },
		})
	end
	local lo, hi = Eclipse.pitMin, Eclipse.pitMax
	local pit: Zone = {
		id = ECLIPSE_PIT,
		center = Vec.scale(Vec.add(lo, hi), 0.5),
		halfExtents = Vec.scale(Vec.sub(hi, lo), 0.5),
		topology = ShowNames.Topology.Surface,
	}
	return venue(fixtures, { [ECLIPSE_PIT] = pit }, ECLIPSE_PIT)
end

function RingScenes.slowed(v: Venue, share: number): Venue
	local fixtures: { Fixture } = {}
	for i, f in v.fixtures do
		local copy = table.clone(f)
		local limits = table.clone(f.limits :: Limits)
		limits.panVelocity *= share
		limits.tiltVelocity *= share
		copy.limits = limits
		fixtures[i] = copy
	end
	return venue(fixtures, v.zones, v.zoneId)
end

local function shortestBeat(map: BeatMap.BeatMap): number
	local shortest = math.huge
	for i = 2, #map.times do
		shortest = math.min(shortest, map.times[i] - map.times[i - 1])
	end
	return shortest
end

function RingScenes.context(v: Venue, sceneId: SceneId, spec: SceneSpec): SceneContext
	local aims: { boolean } = {}
	for i, f in v.fixtures do
		aims[i] = Groupings.aims(f)
	end
	local zone = v.zones[spec.zoneId]
	return table.freeze({
		sceneId = sceneId,
		spec = spec,
		fixtures = v.fixtures,
		rests = v.rests,
		aims = aims,
		zones = v.zones,
		zone = zone,
		map = v.map,
		shortestBeat = shortestBeat(v.map),
		grouped = Groupings.form(v.fixtures, spec.grouping, zone, spec.groups, spec.mirror),
	})
end

function RingScenes.cue(sceneId: SceneId, startBeat: number, endBeat: number, key: string): ScoreCue
	return {
		id = key,
		sceneId = sceneId,
		startBeat = startBeat,
		endBeat = endBeat,
		variation = 0,
		variationKey = key,
	}
end

local function nearNadir(tilt: number): boolean
	return math.abs(tilt + QUARTER) < NADIR_CONE
end

function RingScenes.sweep(v: Venue, compiled: CompiledCue, cue: ScoreCue, motionScale: number): Sweep
	local out: Sweep = { worst = 0, frames = 0, nadir = 0, downgraded = 0, unreachable = 0 }
	local dt = SWEEP_STEP * v.beatSeconds
	for i, f in v.fixtures do
		local limits = f.limits :: Limits
		local prevPan, prevTilt = nil :: number?, nil :: number?
		local beat = cue.startBeat
		while beat <= cue.endBeat do
			local pan, tilt, speed, reason = compiled.aim(i, beat * v.beatSeconds, beat, motionScale)
			out.frames += 1
			if reason == REASON.Downgraded then
				out.downgraded += 1
			end
			if pan == nil or tilt == nil then
				assert(reason == REASON.Unreachable, "a nil aim carries Unreachable")
				out.unreachable += 1
			elseif prevPan ~= nil and prevTilt ~= nil then
				if nearNadir(tilt) or nearNadir(prevTilt) then
					out.nadir += 1
				else
					local panShare = math.abs(Aim.wrapAngle(pan - prevPan)) / dt / (limits.panVelocity * speed)
					local tiltShare = math.abs(tilt - prevTilt) / dt / (limits.tiltVelocity * speed)
					out.worst = math.max(out.worst, panShare, tiltShare)
				end
			end
			prevPan, prevTilt = pan, tilt
			beat += SWEEP_STEP
		end
	end
	return out
end

function RingScenes.floorPoint(f: Fixture, pan: number, tilt: number, floorY: number): Vec3
	local beam = Aim.toWorld(f.rotation, Aim.direction(pan, tilt))
	local k = (floorY - f.position.y) / beam.y
	return Vec.add(f.position, Vec.scale(beam, k))
end

function RingScenes.polar(ring: Ring, point: Vec3): (number, number)
	local x = (point.x - ring.center.x) / ring.radiusX
	local z = (point.z - ring.center.z) / ring.radiusZ
	return math.sqrt(x * x + z * z), (math.atan2(z, x) / (2 * math.pi)) % 1
end

return table.freeze(RingScenes)
