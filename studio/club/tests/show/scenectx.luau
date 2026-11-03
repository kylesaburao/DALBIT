--!strict
-- The head pattern family suites' shared venue and sampling (not a suite; march.luau and holdfan.luau require it):
--   - Ctx.ROWS: the catalogue's heads rows for MACHINE, HAMMER, FRACTURE and IGNITION (archive examples/presets.json:
--     pattern, grouping, period, intensity mode, base as floor, peak, entry, exit, duration, rare). activeShare is 1,
--     as the framework's catalogue fixture gives these scenes (answer 17). The framework's fixtures/scenespecs.luau
--     and specs.luau supersede ROWS and spec once they reach this branch;
--   - Ctx.KNOBS: the venue knobs the framework's test specs use (spreadShare, groups, pulseEvery, pulseWidth);
--   - Ctx.spec(sceneId, zoneId, mirror?) -> SceneSpec: a row with the knobs;
--   - Ctx.context(sceneId, spec, manifest, map) -> SceneContext: as ShowCompile builds it (Groupings.form, each
--     fixture's rest or the middle of its limits, whether it aims, the beat map's shortest beat);
--   - Ctx.synthetic(n) -> Venue: the first n of the tests' rig heads (rig.luau) over its pit, mirrored across the
--     rig's HAMMER plane, at Rig.BPM;
--   - Ctx.eclipse(Kit, Plan) -> Venue: ECLIPSE's 12 heads (EclipseManifest.build) over the pit, HAMMER's mirror plane
--     and the beat map of the first hard-set track TrackData holds (EclipseShow.config);
--   - Ctx.cue(sceneId, startBeat, endBeat, key) -> ScoreCue;
--   - Ctx.frames(compiled, venue, cue, scale) -> { Frame }: every Aim fixture's aim at FRAME steps over the cue;
--   - Ctx.rateProblems(frames, venue, scale) -> { string }: consecutive aimed frames whose joint speed passes the caps
--     times the scale by more than RATE_SLACK without reason Downgraded, and aimed frames with reason Unreachable;
--   - Ctx.floorPoint(fixture, pan, tilt, zone) -> Vec3?: where the beam meets the zone's floor plane;
--   - Ctx.steps(venue, cue, period) -> ({ number }, { number }): the cue's step (hold) first beats and their times;
--   - Ctx.longestMove(compiled, venue, beats, times, scale) -> number: walks every Aim fixture's frames through each
--     step, erroring unless each step is still and then (at most) one unbroken move landing on the next step's beat,
--     still on landing; returns the longest move in beats.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local Aim = require("../../client/Show/Aim")
local BeatMap = require("../../client/Show/BeatMap")
local Groupings = require("../../client/Show/Groupings")
local TrackData = require("../../client/Show/TrackData")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseShow = require("../../client/EclipseShow")
local Names = require("../../client/EclipseShowNames")
local Rig = require("./rig")

type Vec3 = ShowTypes.Vec3
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Manifest = ShowTypes.Manifest
type RestPose = ShowTypes.RestPose
type Reason = ShowTypes.Reason
type SceneId = ShowTypes.SceneId
type SceneSpec = ShowTypes.SceneSpec
type MirrorPlane = ShowTypes.MirrorPlane
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue

-- a venue the suites run on
export type Venue = {
	manifest: Manifest,
	hammer: ShowTypes.HammerParams,
	zones: { [string]: Zone },
	zoneId: string,
	mirror: MirrorPlane,
	map: BeatMap.BeatMap,
}

-- one fixture's aim at one song time
export type Frame = {
	index: number,
	time: number,
	beat: number,
	pan: number?,
	tilt: number?,
	speed: number,
	reason: Reason?,
}

export type Row = {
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
-- answer 17: these scenes light every head
local ACTIVE_SHARE = 1
-- the frames' step in seconds
local FRAME = 1 / 240
-- how far a finite-difference joint speed may pass its cap (the frames are finite differences of the quintic)
local RATE_SLACK = 0.02

local Ctx = {}

Ctx.FRAME = FRAME

Ctx.KNOBS = table.freeze({ spreadShare = 0.7, groups = 4, pulseEvery = 1, pulseWidth = 0.22 })

local ROWS: { [string]: Row } = {
	[SCENE.Machine] = table.freeze({
		pattern = PATTERN.MechanicalMarch,
		grouping = GROUPING.MirrorPairs,
		periodBeats = 8,
		envelope = ENVELOPE.Alternating,
		floor = 0.12,
		peak = 0.75,
		entry = TRANSITION.DarkTravel,
		exit = TRANSITION.Freeze,
		durationBeats = 32,
		rare = false,
	}),
	[SCENE.Hammer] = table.freeze({
		pattern = PATTERN.HoldFan,
		grouping = GROUPING.MirrorPairs,
		periodBeats = 8,
		envelope = ENVELOPE.PairedPulse,
		floor = 0.12,
		peak = 0.95,
		entry = TRANSITION.DarkTravel,
		exit = TRANSITION.Morph,
		durationBeats = 32,
		rare = false,
	}),
	[SCENE.Fracture] = table.freeze({
		pattern = PATTERN.HoldFan,
		grouping = GROUPING.NeighborGroups,
		periodBeats = 8,
		envelope = ENVELOPE.EventPulse,
		floor = 0.1,
		peak = 0.8,
		entry = TRANSITION.Crossfade,
		exit = TRANSITION.Crossfade,
		durationBeats = 32,
		rare = false,
	}),
	[SCENE.Ignition] = table.freeze({
		pattern = PATTERN.HoldFan,
		grouping = GROUPING.All,
		periodBeats = 4,
		envelope = ENVELOPE.Impact,
		floor = 0.3,
		peak = 1,
		entry = TRANSITION.BlackoutReveal,
		exit = TRANSITION.Crossfade,
		durationBeats = 4,
		rare = false,
	}),
}
Ctx.ROWS = table.freeze(ROWS)

function Ctx.spec(sceneId: SceneId, zoneId: string, mirror: MirrorPlane?): SceneSpec
	local row = Ctx.ROWS[sceneId]
	assert(row ~= nil, "no row for " .. sceneId)
	return {
		pattern = row.pattern,
		grouping = row.grouping,
		periodBeats = row.periodBeats,
		envelope = row.envelope,
		floor = row.floor,
		peak = row.peak,
		activeShare = ACTIVE_SHARE,
		entry = row.entry,
		exit = row.exit,
		durationBeats = row.durationBeats,
		rare = row.rare,
		zoneId = zoneId,
		spreadShare = Ctx.KNOBS.spreadShare,
		groups = Ctx.KNOBS.groups,
		pulseEvery = Ctx.KNOBS.pulseEvery,
		pulseWidth = Ctx.KNOBS.pulseWidth,
		mirror = mirror,
	}
end

local function zonesOf(manifest: Manifest): { [string]: Zone }
	local out: { [string]: Zone } = {}
	for _, z in manifest.zones do
		out[z.id] = z
	end
	return out
end

local function restOf(f: Fixture): RestPose
	local rest, limits = f.rest, f.limits
	if rest ~= nil then
		return rest
	end
	assert(limits ~= nil, "a fixture without limits has no rest")
	return { pan = (limits.panMin + limits.panMax) / 2, tilt = (limits.tiltMin + limits.tiltMax) / 2 }
end

local function shortestBeat(map: BeatMap.BeatMap): number
	local shortest = math.huge
	for i = 2, #map.times do
		shortest = math.min(shortest, map.times[i] - map.times[i - 1])
	end
	return shortest
end

function Ctx.context(sceneId: SceneId, spec: SceneSpec, manifest: Manifest, map: BeatMap.BeatMap): SceneContext
	local zones = zonesOf(manifest)
	local zone = zones[spec.zoneId]
	local rests: { RestPose }, aims: { boolean } = {}, {}
	for i, f in manifest.fixtures do
		aims[i] = Groupings.aims(f)
		rests[i] = if aims[i] then restOf(f) else { pan = 0, tilt = 0 }
	end
	return table.freeze({
		sceneId = sceneId,
		spec = spec,
		fixtures = manifest.fixtures,
		rests = rests,
		aims = aims,
		zones = zones,
		zone = zone,
		map = map,
		shortestBeat = shortestBeat(map),
		grouped = Groupings.form(manifest.fixtures, spec.grouping, zone, spec.groups, spec.mirror),
	})
end

function Ctx.synthetic(n: number): Venue
	local manifest = Rig.manifest()
	local heads: { Fixture } = {}
	for i = 1, n do
		heads[i] = manifest.fixtures[i]
	end
	manifest.fixtures = heads
	local hammer = Rig.config({}).hammer
	local map = BeatMap.fromAnalysis(Rig.analysis(Rig.BPM))
	assert(map.ok, "rig beat map")
	return {
		manifest = manifest,
		hammer = hammer,
		zones = zonesOf(manifest),
		zoneId = Rig.PIT,
		mirror = {
			point = hammer.planePoint,
			normal = hammer.planeNormal,
			centerTolerance = hammer.centerTolerance,
			maximumMismatch = hammer.maximumMismatch,
		},
		map = map.value,
	}
end

local DARK: ShowTypes.BaselineLight = table.freeze({ intensity = 0 })
local function dark(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
	return DARK
end

-- Kit and Plan are KitShim's untyped tables
function Ctx.eclipse(kit: any, plan: any): Venue
	local manifest = EclipseManifest.build(plan, kit)
	local key: string? = nil
	for _, k in kit.Sound.Party.Eclipse do
		if key == nil and TrackData[k] ~= nil then
			key = k
		end
	end
	assert(key ~= nil, "no hard-set track in TrackData")
	local cfg = EclipseShow.config(manifest, kit, TrackData, key, nil, dark, function(_message: string) end)
	assert(cfg.ok, "ECLIPSE config")
	local h = cfg.value.hammer
	local map = BeatMap.fromAnalysis(cfg.value.analysis)
	assert(map.ok, "ECLIPSE beat map")
	return {
		manifest = manifest,
		hammer = h,
		zones = zonesOf(manifest),
		zoneId = Names.Zone.Pit,
		mirror = {
			point = h.planePoint,
			normal = h.planeNormal,
			centerTolerance = h.centerTolerance,
			maximumMismatch = h.maximumMismatch,
		},
		map = map.value,
	}
end

function Ctx.cue(sceneId: SceneId, startBeat: number, endBeat: number, key: string): ScoreCue
	return table.freeze({
		id = key,
		sceneId = sceneId,
		startBeat = startBeat,
		endBeat = endBeat,
		variation = 0,
		variationKey = key,
	})
end

function Ctx.frames(compiled: CompiledCue, venue: Venue, cue: ScoreCue, scale: number): { Frame }
	local t0, t1 = BeatMap.timeAt(venue.map, cue.startBeat), BeatMap.timeAt(venue.map, cue.endBeat)
	assert(t0 ~= nil and t1 ~= nil, "cue beats without times")
	local out: { Frame } = {}
	for i, f in venue.manifest.fixtures do
		if Groupings.aims(f) then
			local t = t0
			while t < t1 do
				local beat = BeatMap.beatAt(venue.map, t)
				assert(beat ~= nil, "frame without a beat")
				local pan, tilt, speed, reason = compiled.aim(i, t, beat, scale)
				table.insert(
					out,
					{ index = i, time = t, beat = beat, pan = pan, tilt = tilt, speed = speed, reason = reason }
				)
				t += FRAME
			end
		end
	end
	return out
end

function Ctx.rateProblems(frames: { Frame }, venue: Venue, scale: number): { string }
	local problems: { string } = {}
	for k = 2, #frames do
		local a, b = frames[k - 1], frames[k]
		if b.reason == REASON.Unreachable and (b.pan ~= nil or b.tilt ~= nil) then
			table.insert(problems, string.format("fixture %d aimed while Unreachable at %.3f", b.index, b.time))
		end
		local ap, at, bp, bt = a.pan, a.tilt, b.pan, b.tilt
		if a.index == b.index and ap ~= nil and at ~= nil and bp ~= nil and bt ~= nil then
			local limits = venue.manifest.fixtures[b.index].limits
			assert(limits ~= nil, "aimed fixture without limits")
			local dt = b.time - a.time
			local panShare = math.abs(bp - ap) / dt / (limits.panVelocity * scale)
			local tiltShare = math.abs(bt - at) / dt / (limits.tiltVelocity * scale)
			if math.max(panShare, tiltShare) > 1 + RATE_SLACK and b.reason ~= REASON.Downgraded then
				table.insert(
					problems,
					string.format(
						"fixture %d at %.3f: %.3f of its caps",
						b.index,
						b.time,
						math.max(panShare, tiltShare)
					)
				)
			end
		end
	end
	return problems
end

function Ctx.floorPoint(f: Fixture, pan: number, tilt: number, zone: Zone): Vec3?
	local dir = Aim.toWorld(f.rotation, Aim.direction(pan, tilt))
	local floorY = zone.center.y - zone.halfExtents.y
	if dir.y >= 0 then
		return nil
	end
	local s = (floorY - f.position.y) / dir.y
	return { x = f.position.x + s * dir.x, y = floorY, z = f.position.z + s * dir.z }
end

local function timeOf(venue: Venue, beat: number): number
	local t = BeatMap.timeAt(venue.map, beat)
	assert(t ~= nil, "a beat without a time")
	return t
end

local function beatOf(venue: Venue, t: number): number
	local beat = BeatMap.beatAt(venue.map, t)
	assert(beat ~= nil, "a time without a beat")
	return beat
end

function Ctx.steps(venue: Venue, cue: ScoreCue, period: number): ({ number }, { number })
	local beats: { number }, times: { number } = {}, {}
	local b = cue.startBeat
	while b < cue.endBeat do
		table.insert(beats, b)
		table.insert(times, timeOf(venue, b))
		b += period
	end
	return beats, times
end

-- one fixture's step k: still, then one unbroken move; the move's start time, nil when it holds
local function stepMove(
	c: CompiledCue,
	venue: Venue,
	i: number,
	t0: number,
	t1: number,
	b0: number,
	scale: number
): number?
	local pan0, tilt0 = c.aim(i, t0, b0, scale)
	local moving: number? = nil
	local t = t0
	while t < t1 do
		local pan, tilt = c.aim(i, t, beatOf(venue, t), scale)
		local still = pan == pan0 and tilt == tilt0
		if moving == nil and not still then
			moving = t
		elseif moving ~= nil and still then
			error(string.format("fixture %d stopped mid-move at %.4f", i, t))
		end
		t += FRAME
	end
	return moving
end

function Ctx.longestMove(c: CompiledCue, venue: Venue, beats: { number }, times: { number }, scale: number): number
	local longest = 0
	for i, f in venue.manifest.fixtures do
		if Groupings.aims(f) then
			for k = 1, #times - 1 do
				local started = stepMove(c, venue, i, times[k], times[k + 1], beats[k], scale)
				if started ~= nil then
					longest = math.max(longest, beats[k + 1] - beatOf(venue, started))
				end
				-- landed: the next step's first beat holds its pose until its own move
				local pan1, tilt1 = c.aim(i, times[k + 1], beats[k + 1], scale)
				local pan2, tilt2 = c.aim(i, times[k + 1] + FRAME, beats[k + 1], scale)
				assert(pan1 == pan2 and tilt1 == tilt2, string.format("fixture %d moved after landing", i))
			end
		end
	end
	return longest
end

return table.freeze(Ctx)
