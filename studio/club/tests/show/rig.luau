--!strict
-- The show tests' synthetic venue and track (not a suite; planner.luau, scenes.luau and showcore.luau require it). An
-- ECLIPSE-like rig in the tests' own numbers, so the expectations don't move when the club is tuned:
--   - 12 heads at HEIGHT on two rings round the origin: the outer ring (radius OUTER) at 0, 90, 180 and 270 degrees
--     plus four floods at 22.5, 157.5, 202.5 and 337.5, the inner ring (radius INNER) at 45, 135, 225 and 315. Each
--     mount is its plan yaw, so the mount's -Z points at the ring's center; tilt [-pi/2, -5 deg], pan [-3 pi, 3 pi],
--     360 and 270 deg/s, 1800 deg/s^2;
--   - a floor pit zone, two ledge zones, and two "vip" heads (at 0 and 180 degrees) whose BASELINE alternates to a
--     ledge;
--   - a track at BPM with phrases every PHRASE beats, one section per phrase at the energies in ENERGIES.
-- Rig.config(scenes) returns a fresh ShowConfig (its tables may be changed by the caller); Rig.fixture(...) builds a
-- head; Rig.analysis(bpm) builds the track at another tempo.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")

type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Manifest = ShowTypes.Manifest
type TrackAnalysis = ShowTypes.TrackAnalysis
type ShowConfig = ShowTypes.ShowConfig
type SceneId = ShowTypes.SceneId
type Section = ShowTypes.Section
type Limits = ShowTypes.Limits

local Rig = {}

Rig.HEIGHT = 10
Rig.OUTER = 8
Rig.INNER = 5
Rig.BPM = 128
Rig.PHRASE = 32
Rig.ENERGIES = { 0.1, 0.1, 0.1, 1, 1, 0.3, 0.3, 0.3 }
Rig.PIT = "pit"
Rig.LEDGE_A = "ledge-a"
Rig.LEDGE_B = "ledge-b"
Rig.RING_OUTER = "ring-outer"
Rig.RING_INNER = "ring-inner"
Rig.TRACK = "test-track"
Rig.HARD_MAX = 0.9
Rig.CALM = 0.25

local RAD = math.pi / 180

function Rig.limits(): Limits
	return {
		panMin = -3 * math.pi,
		panMax = 3 * math.pi,
		tiltMin = -math.pi / 2,
		tiltMax = -5 * RAD,
		panVelocity = 360 * RAD,
		tiltVelocity = 270 * RAD,
		panAcceleration = 1800 * RAD,
		tiltAcceleration = 1800 * RAD,
	}
end

function Rig.fixture(id: string, zoneId: string, radius: number, degrees: number, phase: number): Fixture
	local a = degrees * RAD
	local c, s = math.cos(a), math.sin(a)
	return {
		id = id,
		family = ShowNames.Family.MovingHead,
		zoneId = zoneId,
		bindingKey = id,
		position = { x = radius * c, y = Rig.HEIGHT, z = radius * s },
		-- columns: local +X = (s, 0, -c), +Y up, +Z = (c, 0, s), so local -Z points at the origin
		rotation = { r00 = s, r01 = 0, r02 = c, r10 = 0, r11 = 1, r12 = 0, r20 = -c, r21 = 0, r22 = s },
		capabilities = { ShowNames.Capability.Intensity, ShowNames.Capability.Aim },
		tags = {},
		coordinate = { ringPhase = degrees / 360 },
		phase = phase,
		limits = Rig.limits(),
		rest = { pan = 0, tilt = -45 * RAD },
	}
end

local HEADS: { { ring: string, degrees: number } } = {
	{ ring = Rig.RING_OUTER, degrees = 0 },
	{ ring = Rig.RING_OUTER, degrees = 90 },
	{ ring = Rig.RING_OUTER, degrees = 180 },
	{ ring = Rig.RING_OUTER, degrees = 270 },
	{ ring = Rig.RING_INNER, degrees = 45 },
	{ ring = Rig.RING_INNER, degrees = 135 },
	{ ring = Rig.RING_INNER, degrees = 225 },
	{ ring = Rig.RING_INNER, degrees = 315 },
	{ ring = Rig.RING_OUTER, degrees = 22.5 },
	{ ring = Rig.RING_OUTER, degrees = 157.5 },
	{ ring = Rig.RING_OUTER, degrees = 202.5 },
	{ ring = Rig.RING_OUTER, degrees = 337.5 },
}

local function zone(id: string, x: number, y: number, z: number, hx: number, hy: number, hz: number): Zone
	return {
		id = id,
		center = { x = x, y = y, z = z },
		halfExtents = { x = hx, y = hy, z = hz },
		topology = ShowNames.Topology.Surface,
	}
end

function Rig.manifest(): Manifest
	local fixtures: { Fixture } = {}
	for i, head in HEADS do
		local radius = if head.ring == Rig.RING_OUTER then Rig.OUTER else Rig.INNER
		local id = string.format("head-%02d", i)
		table.insert(fixtures, Rig.fixture(id, head.ring, radius, head.degrees, (i - 1) / #HEADS))
	end
	return {
		schemaVersion = ShowNames.SchemaVersion,
		venueId = "test-venue",
		revision = 1,
		units = { name = "stud", metersPerUnit = 0.28 },
		fixtures = fixtures,
		zones = {
			zone(Rig.PIT, 0, 1, 0, 6, 1, 6),
			zone(Rig.LEDGE_A, 10, 4, 0, 1, 0.5, 3),
			zone(Rig.LEDGE_B, -10, 4, 0, 1, 0.5, 3),
			zone(Rig.RING_OUTER, 0, Rig.HEIGHT, 0, Rig.OUTER, 0.5, Rig.OUTER),
			zone(Rig.RING_INNER, 0, Rig.HEIGHT, 0, Rig.INNER, 0.5, Rig.INNER),
		},
	}
end

function Rig.analysis(bpm: number): TrackAnalysis
	local beat = 60 / bpm
	local count = #Rig.ENERGIES * Rig.PHRASE
	local beats, phrases, downbeats, sections = {}, {}, {}, {} :: { Section }
	for i = 0, count do
		table.insert(beats, i * beat)
		if i % 4 == 0 and i < count then
			table.insert(downbeats, i)
		end
	end
	for k, e in Rig.ENERGIES do
		local start = (k - 1) * Rig.PHRASE
		table.insert(phrases, start)
		table.insert(sections, {
			startBeat = start,
			endBeat = start + Rig.PHRASE,
			label = ShowNames.SectionLabel.Unknown,
			energy = e,
			confidence = 1,
		})
	end
	return {
		key = Rig.TRACK,
		revision = 1,
		duration = count * beat,
		beats = beats,
		firstBeat = 0,
		downbeats = downbeats,
		phrases = phrases,
		sections = sections,
		curves = {},
		missing = { [ShowNames.Curve.Rms] = ShowNames.Reason.Unknown },
		confidence = 1,
	}
end

-- BASELINE's injected light: a slow swell that rises above HARD_MAX, so the cap shows
function Rig.baselineSource(_id: string, songTime: number, _beat: number): ShowTypes.BaselineLight
	return { intensity = 0.6 + 0.4 * math.sin(songTime), color = { x = 0.5, y = 0.2, z = 1 } }
end

function Rig.config(scenes: { SceneId }): ShowConfig
	local SCENE = ShowNames.SceneId
	return {
		manifest = Rig.manifest(),
		analysis = Rig.analysis(Rig.BPM),
		seed = 41,
		scenes = scenes,
		fits = {
			[SCENE.Baseline] = { energy = 0.5, fluidity = 0.5, rare = false },
			[SCENE.Orbit] = { energy = 0.4, fluidity = 0.95, rare = false },
			[SCENE.Hammer] = { energy = 0.9, fluidity = 0.12, rare = false },
		},
		baselineScan = {
			zoneId = Rig.PIT,
			period = 7,
			ratio = 1.3,
			spreadMin = 0.4,
			speedMin = 0.3,
			energySmooth = 2,
			alternates = { ["head-01"] = Rig.LEDGE_A, ["head-03"] = Rig.LEDGE_B },
			alternatePeriod = 20,
			alternateDuty = 0.5,
			alternateBlend = 2,
		},
		baselineSource = Rig.baselineSource,
		orbit = { zoneId = Rig.PIT, periodBeats = 32, radiusShare = 0.6, floor = 0.3, peak = 0.5, breathBeats = 16 },
		hammer = {
			zoneId = Rig.PIT,
			holdBeats = 8,
			spreadShare = 0.7,
			planePoint = { x = 0, y = 0, z = 0 },
			planeNormal = { x = 1, y = 0, z = 0 },
			centerTolerance = 0.1,
			maximumMismatch = 0.5,
			floor = 0.12,
			peak = 0.95,
			every = 1,
			width = 0.5,
		},
		calmShare = Rig.CALM,
		hardMax = Rig.HARD_MAX,
	}
end

return table.freeze(Rig)
