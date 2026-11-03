--!strict
-- The pattern-family suites' shared rig (not a suite; hold.luau and driftingarcs.luau require it): the manifests a
-- family is tested on and the SceneContext the core would give it, built here so a suite runs a family before Scenes
-- registers it.
--   - eclipse(): ECLIPSE's 12 heads (fixtures/eclipseheads.luau, mounted as baselinegolden.luau mounts them) at b1's
--     moment caps, over today's pit box;
--   - ring(n, limits?): n synthetic heads (Rig.fixture) evenly round Rig's outer ring over Rig's pit, at Rig's caps or
--     the limits given;
--   - spec(row, zoneId): a SceneSpec from a catalogue heads row (the scene's numbers in FamilyRig.Row);
--   - context(venue, sceneId, spec): the SceneContext ShowCore.new forms (Groupings.form's slots, Rig's track at Rig.BPM);
--   - cue(sceneId, startBeat, endBeat, variationKey): a ScoreCue;
--   - slowLimits(): Rig's caps at SLOW_SHARE of their speed, for a rate downgrade;
--   - floorHit(fixture, pan, tilt, floorY): where the beam meets the horizontal plane at floorY (nil when it points
--     away from it);
--   - sweep(compiled, venue, map, startBeat, endBeat, motionScale, visit): steps the cue every STEP_BEATS beats,
--     calling visit(index, beat, pan?, tilt?, speed, reason?) for each Aim fixture;
--   - rateFault(compiled, venue, map, startBeat, endBeat, motionScale, includeDowngraded?): the first frame-to-frame
--     joint rate above the fixture's caps times the speed share (by RATE_SLACK), as text, or nil; a frame marked
--     Downgraded is skipped unless includeDowngraded (a shrunk path must fit too);
--   - aimedFault(...): the same sweep's first Aim fixture with no pose and a reason other than Unreachable, or an
--     Unreachable frame with a pose, as text, or nil.
local ShowTypes = require("../../../client/Show/ShowTypes")
local ShowNames = require("../../../client/Show/ShowNames")
local SceneTypes = require("../../../client/Show/SceneTypes")
local BeatMap = require("../../../client/Show/BeatMap")
local Groupings = require("../../../client/Show/Groupings")
local Aim = require("../../../client/Show/Aim")
local Vec = require("../../../client/Show/Vec")
local Rig = require("../rig")
local Eclipse = require("./eclipseheads")

type Vec3 = ShowTypes.Vec3
type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type SceneSpec = ShowTypes.SceneSpec
type ScoreCue = ShowTypes.ScoreCue
type SceneId = ShowTypes.SceneId
type Pattern = ShowTypes.Pattern
type Grouping = ShowTypes.Grouping
type Envelope = ShowTypes.Envelope
type Transition = ShowTypes.Transition
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type Reason = ShowTypes.Reason
type Head = Eclipse.Head

-- a venue for one test: its fixtures and zones, and the zone the scenes use
export type Venue = { fixtures: { Fixture }, zones: { [string]: Zone }, zoneId: string }

-- a catalogue heads row's numbers (archive docs/12; presets.json's heads, duration_beats, entry and exit)
export type Row = {
	sceneId: SceneId,
	pattern: Pattern,
	grouping: Grouping,
	periodBeats: number,
	envelope: Envelope,
	floor: number,
	peak: number,
	activeShare: number,
	entry: Transition,
	exit: Transition,
	durationBeats: number,
	spreadShare: number,
}

local K = Eclipse.kit
local QUARTER = math.pi / 2
local PIT = Rig.PIT
local REASON = ShowNames.Reason
-- a SceneSpec's single group and its unused pulse (steady envelopes don't pulse)
local ONE_GROUP = 1
local NO_PULSE_EVERY = 1
local NO_PULSE_WIDTH = 1
local HALF = 0.5
local SECONDS_PER_MINUTE = 60

local FamilyRig = {}

FamilyRig.SLOW_SHARE = 0.005
-- the sweep's step in beats and the rate check's step in seconds; the rate a finite difference may pass the cap by
FamilyRig.STEP_BEATS = 0.25
FamilyRig.RATE_DT = 1 / 120
FamilyRig.RATE_SLACK = 0.05

local function yawMat(deg: number): Mat3
	local c, s = math.cos(math.rad(deg)), math.sin(math.rad(deg))
	return { r00 = c, r01 = 0, r02 = s, r10 = 0, r11 = 1, r12 = 0, r20 = -s, r21 = 0, r22 = c }
end

local function momentLimits(): Limits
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

local function headFixture(h: Head): Fixture
	local rest: RestPose = { pan = 0, tilt = -QUARTER }
	return {
		id = h.name,
		family = ShowNames.Family.MovingHead,
		zoneId = PIT,
		bindingKey = h.name,
		position = h.origin,
		rotation = yawMat(h.yaw),
		capabilities = { ShowNames.Capability.Intensity, ShowNames.Capability.Aim },
		tags = {},
		coordinate = {},
		phase = (h.n - 1) / #Eclipse.heads,
		limits = momentLimits(),
		rest = rest,
	}
end

function FamilyRig.eclipse(): Venue
	local fixtures: { Fixture } = {}
	for _, h in Eclipse.heads do
		table.insert(fixtures, headFixture(h))
	end
	local lo, hi = Eclipse.pitMin, Eclipse.pitMax
	local pit: Zone = {
		id = PIT,
		center = Vec.scale(Vec.add(lo, hi), HALF),
		halfExtents = Vec.scale(Vec.sub(hi, lo), HALF),
		topology = ShowNames.Topology.Surface,
	}
	return { fixtures = fixtures, zones = { [PIT] = pit }, zoneId = PIT }
end

function FamilyRig.ring(n: number, limits: Limits?): Venue
	local fixtures: { Fixture } = {}
	for i = 1, n do
		local f = Rig.fixture(string.format("ring-%02d", i), Rig.RING_OUTER, Rig.OUTER, 360 * (i - 1) / n, (i - 1) / n)
		if limits ~= nil then
			f.limits = table.clone(limits)
		end
		table.insert(fixtures, f)
	end
	local zones: { [string]: Zone } = {}
	for _, z in Rig.manifest().zones do
		zones[z.id] = z
	end
	return { fixtures = fixtures, zones = zones, zoneId = Rig.PIT }
end

function FamilyRig.slowLimits(): Limits
	local l = Rig.limits()
	l.panVelocity *= FamilyRig.SLOW_SHARE
	l.tiltVelocity *= FamilyRig.SLOW_SHARE
	return l
end

function FamilyRig.spec(row: Row, zoneId: string): SceneSpec
	return {
		pattern = row.pattern,
		grouping = row.grouping,
		periodBeats = row.periodBeats,
		envelope = row.envelope,
		floor = row.floor,
		peak = row.peak,
		activeShare = row.activeShare,
		entry = row.entry,
		exit = row.exit,
		durationBeats = row.durationBeats,
		rare = false,
		zoneId = zoneId,
		spreadShare = row.spreadShare,
		groups = ONE_GROUP,
		pulseEvery = NO_PULSE_EVERY,
		pulseWidth = NO_PULSE_WIDTH,
		mirror = nil,
		extras = nil,
	}
end

function FamilyRig.context(venue: Venue, sceneId: SceneId, spec: SceneSpec): SceneContext
	local map = BeatMap.fromAnalysis(Rig.analysis(Rig.BPM))
	assert(map.ok, "FamilyRig: beat map")
	local rests: { RestPose } = {}
	local aims: { boolean } = {}
	for i, f in venue.fixtures do
		local rest = f.rest
		rests[i] = if rest ~= nil then rest else { pan = 0, tilt = 0 }
		aims[i] = Groupings.aims(f)
	end
	local zone = venue.zones[spec.zoneId]
	return {
		sceneId = sceneId,
		spec = spec,
		fixtures = venue.fixtures,
		rests = rests,
		aims = aims,
		zones = venue.zones,
		zone = zone,
		map = map.value,
		shortestBeat = SECONDS_PER_MINUTE / Rig.BPM,
		grouped = Groupings.form(venue.fixtures, spec.grouping, zone, spec.groups, spec.mirror),
	}
end

function FamilyRig.cue(sceneId: SceneId, startBeat: number, endBeat: number, variationKey: string): ScoreCue
	return {
		id = variationKey,
		sceneId = sceneId,
		startBeat = startBeat,
		endBeat = endBeat,
		variation = 0,
		variationKey = variationKey,
	}
end

function FamilyRig.floorHit(fixture: Fixture, pan: number, tilt: number, floorY: number): Vec3?
	local beam = Aim.toWorld(fixture.rotation, Aim.direction(pan, tilt))
	local p = fixture.position
	if not (beam.y < 0 and p.y > floorY) then
		return nil
	end
	return Vec.add(p, Vec.scale(beam, (floorY - p.y) / beam.y))
end

type Visit = (index: number, beat: number, pan: number?, tilt: number?, speed: number, reason: Reason?) -> ()

function FamilyRig.sweep(
	compiled: CompiledCue,
	venue: Venue,
	map: BeatMap.BeatMap,
	startBeat: number,
	endBeat: number,
	motionScale: number,
	visit: Visit
)
	local beat = startBeat
	while beat < endBeat do
		local t = BeatMap.timeAt(map, beat)
		assert(t ~= nil, "FamilyRig: beat in the map")
		for i, f in venue.fixtures do
			if Groupings.aims(f) then
				local pan: number?, tilt: number?, speed: number, reason: Reason? =
					compiled.aim(i, t, beat, motionScale)
				visit(i, beat, pan, tilt, speed, reason)
			end
		end
		beat += FamilyRig.STEP_BEATS
	end
end

function FamilyRig.rateFault(
	compiled: CompiledCue,
	venue: Venue,
	map: BeatMap.BeatMap,
	startBeat: number,
	endBeat: number,
	motionScale: number,
	includeDowngraded: boolean?
): string?
	local fault: string? = nil
	local skipDowngraded = includeDowngraded ~= true
	FamilyRig.sweep(compiled, venue, map, startBeat, endBeat, motionScale, function(i, beat, pan, tilt, speed, reason)
		if fault ~= nil or pan == nil or tilt == nil or (skipDowngraded and reason == REASON.Downgraded) then
			return
		end
		local t = BeatMap.timeAt(map, beat) :: number
		local nextBeat = BeatMap.beatAt(map, t + FamilyRig.RATE_DT)
		if nextBeat == nil or nextBeat >= endBeat then
			return
		end
		local pan2, tilt2 = compiled.aim(i, t + FamilyRig.RATE_DT, nextBeat, motionScale)
		if pan2 == nil or tilt2 == nil then
			return
		end
		local limits = venue.fixtures[i].limits :: Limits
		local panRate = math.abs(Aim.wrapAngle(pan2 - pan)) / FamilyRig.RATE_DT
		local tiltRate = math.abs(tilt2 - tilt) / FamilyRig.RATE_DT
		local share = math.max(panRate / limits.panVelocity, tiltRate / limits.tiltVelocity)
		if share > speed * (1 + FamilyRig.RATE_SLACK) then
			fault = string.format("fixture %d at beat %.3f uses %.4f of the caps at speed %.4f", i, beat, share, speed)
		end
	end)
	return fault
end

function FamilyRig.aimedFault(
	compiled: CompiledCue,
	venue: Venue,
	map: BeatMap.BeatMap,
	startBeat: number,
	endBeat: number,
	motionScale: number
): string?
	local fault: string? = nil
	FamilyRig.sweep(compiled, venue, map, startBeat, endBeat, motionScale, function(i, beat, pan, tilt, _speed, reason)
		if fault ~= nil then
			return
		end
		local posed = pan ~= nil and tilt ~= nil
		if reason == REASON.Unreachable and posed then
			fault = string.format("fixture %d at beat %.3f is Unreachable with a pose", i, beat)
		elseif not posed and reason ~= REASON.Unreachable then
			fault = string.format("fixture %d at beat %.3f has no pose, reason %s", i, beat, tostring(reason))
		end
	end)
	return fault
end

return table.freeze(FamilyRig)
