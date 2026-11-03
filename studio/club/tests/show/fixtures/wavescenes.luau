--!strict
-- The tidal and pendulum suites' shared rigs and scene contexts (not a suite; tidal.luau and pendulum.luau require
-- it): ECLIPSE's 12 heads (fixtures/eclipseheads.luau, as baselinegolden.luau builds them: tilt-axis origin, plan-yaw
-- mount, rest straight down, the moments' caps) over the pit, the tests' synthetic rig (rig.luau) cut to its first n
-- heads over its pit, the catalogue's heads rows for TIDAL, AFTERGLOW and HYPNOSIS (archive docs/12) as SceneSpecs,
-- and a SceneContext built the way ShowCompile builds one (Groupings.form, the beat map's shortest beat), so the
-- suites run a family before the registry lists it. It also carries the suites' small test runner.
local ShowTypes = require("../../../client/Show/ShowTypes")
local ShowNames = require("../../../client/Show/ShowNames")
local SceneTypes = require("../../../client/Show/SceneTypes")
local BeatMap = require("../../../client/Show/BeatMap")
local Groupings = require("../../../client/Show/Groupings")
local Vec = require("../../../client/Show/Vec")
local Eclipse = require("./eclipseheads")
local Rig = require("../rig")

type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Limits = ShowTypes.Limits
type Mat3 = ShowTypes.Mat3
type SceneSpec = ShowTypes.SceneSpec
type SceneId = ShowTypes.SceneId
type ScoreCue = ShowTypes.ScoreCue
type RestPose = ShowTypes.RestPose
type SceneContext = SceneTypes.SceneContext

-- one venue for a suite: its fixtures, its zones by id and the zone its scenes play over
export type Venue = { name: string, fixtures: { Fixture }, zones: { [string]: Zone }, zoneId: string }

local SCENE = ShowNames.SceneId
local PATTERN = ShowNames.Pattern
local GROUPING = ShowNames.Grouping
local ENVELOPE = ShowNames.Envelope
local TRANSITION = ShowNames.Transition
local K = Eclipse.kit
local QUARTER = math.pi / 2
local ECLIPSE_PIT = "pit"
-- the venue knobs the catalogue leaves open: the share of the pit the patterns span, the banks spatial_banks forms,
-- and the soft pulse's subdivision and width
local SPREAD = 0.8
local BANKS = 2
local PULSE_EVERY = 1
local PULSE_WIDTH = 0.5

local WaveScenes = {}

-- a suite scene by its id: a suite passes a scene as text, since a SceneId crossing between test modules reads as a
-- plain string to the checker
local function sceneOf(name: string): SceneId
	if name == SCENE.Tidal then
		return SCENE.Tidal
	elseif name == SCENE.Afterglow then
		return SCENE.Afterglow
	elseif name == SCENE.Hypnosis then
		return SCENE.Hypnosis
	end
	error("WaveScenes: not a suite scene: " .. name)
end

WaveScenes.ECLIPSE = "eclipse"

local function yawMat(deg: number): Mat3
	local c, s = math.cos(math.rad(deg)), math.sin(math.rad(deg))
	return { r00 = c, r01 = 0, r02 = s, r10 = 0, r11 = 1, r12 = 0, r20 = -s, r21 = 0, r22 = c }
end

local function eclipseLimits(): Limits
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

function WaveScenes.eclipse(): Venue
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
	return { name = WaveScenes.ECLIPSE, fixtures = fixtures, zones = { [ECLIPSE_PIT] = pit }, zoneId = ECLIPSE_PIT }
end

-- the synthetic rig's first n heads over its pit
function WaveScenes.synthetic(n: number): Venue
	local manifest = Rig.manifest()
	local fixtures: { Fixture } = {}
	for i = 1, n do
		table.insert(fixtures, manifest.fixtures[i])
	end
	local zones: { [string]: Zone } = {}
	for _, z in manifest.zones do
		zones[z.id] = z
	end
	return { name = string.format("synthetic %d", n), fixtures = fixtures, zones = zones, zoneId = Rig.PIT }
end

-- a scene's heads row (archive docs/12) over the venue's zone, the scene named by its id
function WaveScenes.spec(name: string, zoneId: string): SceneSpec
	local scene = sceneOf(name)
	local spec: SceneSpec = {
		pattern = PATTERN.Tidal,
		grouping = GROUPING.SpatialBanks,
		periodBeats = 32,
		envelope = ENVELOPE.Breathing,
		floor = 0.35,
		peak = 0.6,
		activeShare = 0.8,
		entry = TRANSITION.Morph,
		exit = TRANSITION.Collapse,
		durationBeats = 32,
		rare = false,
		zoneId = zoneId,
		spreadShare = SPREAD,
		groups = BANKS,
		pulseEvery = PULSE_EVERY,
		pulseWidth = PULSE_WIDTH,
	}
	if scene == SCENE.Afterglow then
		spec.grouping = GROUPING.Distributed
		spec.envelope = ENVELOPE.Steady
		spec.floor, spec.peak, spec.activeShare = 0.25, 0.45, 0.55
		spec.exit = TRANSITION.Crossfade
	elseif scene == SCENE.Hypnosis then
		spec.pattern = PATTERN.Pendulum
		spec.periodBeats = 16
		spec.envelope = ENVELOPE.SoftPulse
		spec.floor, spec.peak, spec.activeShare = 0.3, 0.55, 0.6
		spec.exit = TRANSITION.Crossfade
	end
	return table.freeze(spec)
end

function WaveScenes.map(bpm: number): BeatMap.BeatMap
	local map = BeatMap.fromAnalysis(Rig.analysis(bpm))
	assert(map.ok, "beat map")
	return map.value
end

function WaveScenes.shortestBeat(map: BeatMap.BeatMap): number
	local shortest = math.huge
	for i = 2, #map.times do
		shortest = math.min(shortest, map.times[i] - map.times[i - 1])
	end
	return shortest
end

function WaveScenes.context(name: string, spec: SceneSpec, venue: Venue, map: BeatMap.BeatMap): SceneContext
	local rests: { RestPose } = {}
	local aims: { boolean } = {}
	for i, f in venue.fixtures do
		local rest = f.rest
		rests[i] = if rest ~= nil then rest else { pan = 0, tilt = 0 }
		aims[i] = Groupings.aims(f)
	end
	local zone = venue.zones[spec.zoneId]
	return table.freeze({
		sceneId = sceneOf(name),
		spec = spec,
		fixtures = venue.fixtures,
		rests = rests,
		aims = aims,
		zones = venue.zones,
		zone = zone,
		map = map,
		shortestBeat = WaveScenes.shortestBeat(map),
		grouped = Groupings.form(venue.fixtures, spec.grouping, zone, spec.groups, spec.mirror),
	})
end

function WaveScenes.cue(name: string, startBeat: number, endBeat: number, variationKey: string): ScoreCue
	return {
		id = variationKey,
		sceneId = sceneOf(name),
		startBeat = startBeat,
		endBeat = endBeat,
		variation = 0,
		variationKey = variationKey,
	}
end

-- a copy of a fixture with its rate caps times share
function WaveScenes.slowedBy(f: Fixture, share: number): Fixture
	local copy = table.clone(f)
	local limits = table.clone(f.limits :: Limits)
	limits.panVelocity *= share
	limits.tiltVelocity *= share
	copy.limits = limits
	return copy
end

-- a venue whose fixtures' caps are times share
function WaveScenes.slowed(venue: Venue, share: number): Venue
	local fixtures: { Fixture } = {}
	for i, f in venue.fixtures do
		fixtures[i] = WaveScenes.slowedBy(f, share)
	end
	return { name = venue.name, fixtures = fixtures, zones = venue.zones, zoneId = venue.zoneId }
end

-- the suites' runner: test(name, fn) prints PASS or FAIL per test, finish() prints the totals and raises on a failure
export type Runner = { test: (name: string, fn: () -> ()) -> (), finish: () -> () }

function WaveScenes.runner(): Runner
	local passed, failed = 0, {} :: { string }
	local function test(name: string, fn: () -> ())
		local ok, err = pcall(function(): unknown
			fn()
			return nil
		end)
		if ok then
			passed += 1
			print("PASS  " .. name)
		else
			table.insert(failed, name)
			print("FAIL  " .. name .. ": " .. tostring(err))
		end
	end
	local function finish()
		print(string.format("%d passed, %d failed", passed, #failed))
		if #failed > 0 then
			error("failed: " .. table.concat(failed, ", "))
		end
	end
	return { test = test, finish = finish }
end

return table.freeze(WaveScenes)
