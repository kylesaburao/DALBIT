--!strict
-- The show core's contract (brief 41 items 1 and 15): the record types every core module and every venue adapter
-- shares, the moving-heads subset of the portable contract
-- (docs/detail-notes/show-control/archive/docs/02-contracts-and-data.md).
-- Types only: the module returns an empty frozen table. The names these records hold (families, capabilities, scenes,
-- reasons and the rest) come from ShowNames, whose unions are re-exported here, so a caller needs only this module for
-- types. No Roblox API, no Kit and no ECLIPSE names: an adapter builds these records from its own values.
--
-- Conventions, binding on every record:
--   - the frame is right-handed with +Y up; a mount maps a local vector to world as v_world = R * v_local (Mat3);
--   - in mount-local space the neutral optical direction is -Z; pan is positive toward +X, tilt positive upward, so
--     d(pan, tilt) = (sin pan cos tilt, sin tilt, -cos pan cos tilt), and a world target P seen from a fixture at L
--     has the local direction normalize(R^T (P - L));
--   - angles are radians, rates rad/s, accelerations rad/s^2, jerk rad/s^3, times seconds of song time;
--   - every length (positions, zone extents, pattern radii, targets) is in the manifest's one unit (Units); the core
--     never assumes a unit is a metre;
--   - every interval is [start, end), in seconds or in beats as its field names say;
--   - beat numbers are musical coordinates: the knot beats[i] is beat firstBeat + i - 1, so a beat number (in
--     downbeats, phrases, sections and cues) is never a Luau array position;
--   - an unknown value is nil with a Reason beside it, never 0 (invariant I08); an explicit failure is an Outcome
--     with a Reason (I12).
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.ShowTypes. Mirror of studio/club/client/Show/ShowTypes.luau.
local ShowNames = require("./ShowNames")

export type Family = ShowNames.Family
export type Capability = ShowNames.Capability
export type Topology = ShowNames.Topology
export type SectionLabel = ShowNames.SectionLabel
export type CurveName = ShowNames.CurveName
export type SceneId = ShowNames.SceneId
export type Recovery = ShowNames.Recovery
export type LayerOp = ShowNames.LayerOp
export type Reason = ShowNames.Reason
export type CueKind = ShowNames.CueKind
export type Pattern = ShowNames.Pattern
export type Grouping = ShowNames.Grouping
export type Envelope = ShowNames.Envelope
export type Transition = ShowNames.Transition
export type SetKind = ShowNames.SetKind

-- a point or direction in the manifest's frame, or a linear RGB colour in [0, 1] per channel
export type Vec3 = { x: number, y: number, z: number }

-- a mount's rotation, row-major, in the order and meaning of the rotation part of a CFrame's GetComponents():
-- v_world = R * v_local, and column 0 (r00, r10, r20) is the local +X axis in world. Valid when R^T R = I and
-- det R = +1 within tolerance.
export type Mat3 = {
	r00: number,
	r01: number,
	r02: number,
	r10: number,
	r11: number,
	r12: number,
	r20: number,
	r21: number,
	r22: number,
}

-- the manifest's length unit: its name and how many metres one unit is
export type Units = { name: string, metersPerUnit: number }

-- a head's mechanical limits, per axis: ranges in radians, velocity in rad/s, acceleration in rad/s^2, jerk in rad/s^3
-- (nil: jerk is not constrained); a multi-axis move takes the longest axis' bound so both axes finish together
export type Limits = {
	panMin: number,
	panMax: number,
	tiltMin: number,
	tiltMax: number,
	panVelocity: number,
	tiltVelocity: number,
	panAcceleration: number,
	tiltAcceleration: number,
	jerk: number?,
}

-- a head's rest pose, in radians
export type RestPose = { pan: number, tilt: number }

-- a fixture's logical topology coordinates, each in [0, 1): its place around a ring and along a path. Which side of
-- a mirror plane a fixture is on comes from its position (the mirror pairing), not from a field.
export type Coordinate = { ringPhase: number?, pathU: number? }

-- a head's own floor area (Aim.footprintXZ): a target's plan x and z become centre + (target - pivot) * scale, its
-- height kept, so every scene's shape plays inside this head's area instead of over the whole zone. pivot is the scene
-- zone's center and centre the area's middle (only their x and z are read); scale is positive and
-- finite (Manifest.check)
export type Footprint = { pivot: Vec3, centre: Vec3, scale: number }

-- one fixture of the manifest. id is stable for the manifest's life; bindingKey is what the adapter binds to a
-- render handle. phase is the fixture's own phase offset in cycles. limits is required when capabilities hold Aim.
-- footprint (nil: the fixture aims at every target as given) is the head's own floor area.
export type Fixture = {
	id: string,
	family: Family,
	zoneId: string,
	bindingKey: string,
	position: Vec3,
	rotation: Mat3,
	capabilities: { Capability },
	tags: { string },
	coordinate: Coordinate,
	phase: number,
	limits: Limits?,
	rest: RestPose?,
	footprint: Footprint?,
}

-- a zone: its box (center and half extents) and topology, its parent zone, and the height above center its patterns
-- aim at (nil: the center's height)
export type Zone = {
	id: string,
	parentId: string?,
	center: Vec3,
	halfExtents: Vec3,
	topology: Topology,
	focusHeight: number?,
}

-- a venue's versioned manifest; a venue edit is a new revision
export type Manifest = {
	schemaVersion: number,
	venueId: string,
	revision: number,
	units: Units,
	fixtures: { Fixture },
	zones: { Zone },
}

-- a track section in beats, [startBeat, endBeat); energy in [0, 1], nil with reason when unknown
export type Section = {
	startBeat: number,
	endBeat: number,
	label: SectionLabel,
	energy: number?,
	confidence: number,
	reason: Reason?,
}

-- a span of song time in seconds, [startTime, endTime)
export type TimeSpan = { startTime: number, endTime: number }

-- a sampled curve: values[i] is at start + (i - 1) * hop seconds, in units; inside a gap the value is unknown
export type Curve = {
	hop: number,
	start: number,
	values: { number },
	units: string,
	gaps: { TimeSpan }?,
}

-- a track's band-energy curves, each named by ShowNames.Curve; an absent curve has its reason in TrackAnalysis.missing
export type Curves = { rms: Curve?, bass: Curve?, mid: Curve?, high: Curve?, energy: Curve? }

-- one track's analysis, keyed by the venue's asset key. beats are the beat knots' song times, strictly increasing,
-- at least two, and the first knot is beat firstBeat. downbeats and phrases list beat numbers (bar starts and phrase
-- starts). revision identifies this analysis (I09). confidence is nil with reason when unknown.
export type TrackAnalysis = {
	key: string,
	revision: number,
	duration: number,
	beats: { number },
	firstBeat: number,
	downbeats: { number },
	phrases: { number },
	sections: { Section },
	curves: Curves,
	missing: { [CurveName]: Reason },
	confidence: number?,
	reason: Reason?,
}

-- one cue of a score: a scene over beats [startBeat, endBeat), with its variation index and stable variation key
export type ScoreCue = {
	id: string,
	sceneId: SceneId,
	startBeat: number,
	endBeat: number,
	variation: number,
	variationKey: string,
}

-- why a cue (cueId) or, with cueId nil, the whole score plays other than its rule asks
export type ScoreNote = { cueId: string?, reason: Reason }

-- a track's show score, fixed per track (I05) and identified by the analysis, venue, preset and compiler versions
-- plus the seed (I09). Its cues cover the track's beats from the first knot to the last, in order, with no gap or
-- overlap (ScenePlan.compile). fallback is nil for a planned score; set, every cue is BASELINE because the plan failed
-- for that reason (A18: the fallback terminates). notes says where a planned score plays other than the scene rule
-- asks (SceneRules): a note per such cue, and one with cueId nil for the whole score; nil or empty when none.
export type ShowScore = {
	trackKey: string,
	seed: number,
	analysisRevision: number,
	venueRevision: number,
	presetRevision: number,
	compilerVersion: number,
	cues: { ScoreCue },
	fallback: Reason?,
	notes: { ScoreNote }?,
}

-- the authoritative transport: song time = songAnchor + (serverTime - serverAnchor) * rate, or songAnchor while
-- paused. A new epoch is a discontinuity (seek, restart, track change, loop); a revision within an epoch is
-- continuous. discontinuity marks the snapshot that starts an epoch, so a seek is never inferred from a frame gap.
export type TransportSnapshot = {
	sessionId: string,
	epoch: number,
	revision: number,
	serverAnchor: number,
	songAnchor: number,
	rate: number,
	paused: boolean,
	discontinuity: boolean,
	trackKey: string,
	showDigest: string,
	venueRevision: number,
}

-- what the core asks of one fixture this frame. pan and tilt in radians (nil: no aim), intensity in [0, 1], color
-- linear RGB (nil: the venue's own), beamWidth in radians, speed the share of the fixture's rate caps its renderer may
-- use to follow the aim (nil: the renderer's own). valid false carries the reason.
export type FixtureIntent = {
	fixtureId: string,
	pan: number?,
	tilt: number?,
	speed: number?,
	intensity: number,
	color: Vec3?,
	beamWidth: number?,
	valid: boolean,
	reason: Reason?,
}

-- one fixture's light as the venue's own show computes it, injected by the adapter for the BASELINE scene: BASELINE
-- takes intensity and colour from here and its aim from BaselineScan
export type BaselineLight = { intensity: number, color: Vec3? }
export type BaselineSource = (fixtureId: string, songTime: number, beat: number) -> BaselineLight

-- BASELINE's aim: a Lissajous over a zone's floor box as a pure function of song time t (seconds), the same on every
-- client. target = center + halfExtents * spread * (sin(2pi*t/period + phi), sin(2pi*t/(period*ratio) + phi)) on the
-- zone's x and z, at the zone's floor (center.y - halfExtents.y), with phi = 2pi * Fixture.phase.
-- spread = spreadMin + (1 - spreadMin) * energy and speed share = speedMin + (1 - speedMin) * energy, where energy in
-- [0, 1] comes from the track analysis (its band curve, else its sections' energy); unknown energy is 0, calm (I08).
-- energySmooth (seconds) smooths the energy so spread and speed never jump. A fixture listed in alternates scans
-- that zone instead for the first alternateDuty share of each alternatePeriod (seconds), the switch blended over
-- alternateBlend seconds. limitSpread (nil means false) false never lowers the spread and leaves the whole path to the
-- renderer's caps; true lowers it, with reason Downgraded, where the path would pass the head's rate caps at the speed
-- share.
-- speedScale (nil means 1) in (0, 1] scales the speed share, a share of the fixture's Limits, when the venue's everyday
-- scan caps sit below those limits (ECLIPSE: today's head caps over its moment caps).
-- reach (nil means no bound), a positive length in manifest units, is the farthest beam length the venue's renderer
-- draws: a target farther than reach from the fixture comes in along the floor, toward the fixture's floor point in the
-- target's plan direction, until it is reach away (BaselineScan's header gives the rule).
export type BaselineScan = {
	zoneId: string,
	period: number,
	ratio: number,
	spreadMin: number,
	speedMin: number,
	energySmooth: number,
	alternates: { [string]: string },
	alternatePeriod: number,
	alternateDuty: number,
	alternateBlend: number,
	limitSpread: boolean?,
	speedScale: number?,
	reach: number?,
}

-- a one-shot event at a song time: it fires on a forward crossing (previous, current] no later than maxLate seconds
-- after time, and recovery says what a join or seek does with it
export type ShowEvent = { id: string, time: number, maxLate: number, recovery: Recovery }

-- the player's comfort caps: flashes per second at most, and reduced motion
export type ComfortPolicy = { flashMaxRate: number, reduceMotion: boolean }

-- one compositor layer on a scalar channel; layers apply in (priority, id) order
export type Layer = { id: string, priority: number, op: LayerOp, value: number }

-- a result that is either a value or an explicit failure with its reason
export type Outcome<T> = { ok: true, value: T } | { ok: false, reason: Reason }

-- ORBIT: flowing circles over a zone's floor box (docs/12 "ORBIT"): each fixture's target goes round an ellipse of
-- radiusShare times the box's half size once every periodBeats, phase-staggered by Fixture.phase; the light breathes
-- between floor and peak over breathBeats.
export type OrbitParams = {
	zoneId: string,
	periodBeats: number,
	radiusShare: number,
	floor: number,
	peak: number,
	breathBeats: number,
}

-- HAMMER: paired punches on the beat (docs/12 "HAMMER"): mirror pairs across the plane (planePoint, planeNormal)
-- hold a fan pose over a zone's floor box for holdBeats, then move to the next; group A pulses on even subdivisions
-- of every beats and group B on odd, width beats wide, between floor and peak, the subdivision slowed by comfort.
export type HammerParams = {
	zoneId: string,
	holdBeats: number,
	spreadShare: number,
	planePoint: Vec3,
	planeNormal: Vec3,
	centerTolerance: number,
	maximumMismatch: number,
	floor: number,
	peak: number,
	every: number,
	width: number,
}

-- a scene's fit for the per-phrase planner (the archive's planner.py): energy and fluidity in [0, 1], rare scenes
-- limited by the plan's rare budget
export type SceneFit = { energy: number, fluidity: number, rare: boolean }

-- the per-phrase planner's policy (the archive's planner.py plan_scenes): at most rareBudget rare scenes per track, no
-- scene more than maxRepeat phrases running, and repetitionPenalty off a phrase's score for repeating the previous
-- scene. ScenePlan.planScenes takes these; ScenePlan.compile plans by SceneRules (answer 12) and reads only
-- presetRevision, which identifies the scene parameters in the score (I09).
export type PlannerParams = {
	rareBudget: number,
	maxRepeat: number,
	repetitionPenalty: number,
	presetRevision: number,
}

-- an authored mirror plane for the mirror_pairs grouping (Mirror.mirrorPairs): the plane through point with normal,
-- a fixture within centerTolerance of it staying solo, and a pair allowed at most maximumMismatch from an exact mirror
export type MirrorPlane = { point: Vec3, normal: Vec3, centerTolerance: number, maximumMismatch: number }

-- one scene's heads row (the scene catalogue, archive docs/12 and examples/presets.json "heads", plus the preset's
-- entry, exit, duration and rarity), with the few geometry and pulse knobs the catalogue leaves to the venue. Scenes
-- validates it (Scenes.valid) and its pattern's PatternFamily runs it; the light is Envelopes' by envelope.
--   pattern: the head motion pattern; Scenes maps it to its PatternFamily
--   grouping: how the Aim fixtures group (Groupings.form); a grouping the rig can't form falls back, reason Downgraded
--   periodBeats: the geometry period in beats (> 0); breathing's period too
--   envelope: the intensity envelope (Envelopes)
--   floor, peak: the envelope's levels, 0 <= floor <= peak <= 1, fractions of the calibrated maximum (the
--     catalogue's "base" and "peak")
--   activeShare: in (0, 1], the share of the Aim fixtures lit (Groupings.lit: a stable subset spread across the
--     groups, keyed per cue); the rest are dark. 1 lights every head
--   entry, exit: the catalogue's transitions in and out
--   durationBeats: the catalogue's nominal duration (> 0), data only: a cue spans what the score gives it
--   rare: the catalogue's rare allocation
--   zoneId: the zone the pattern plays over (a manifest zone)
--   spreadShare: in (0, 1], the share of the zone's half extents the pattern spans
--   groups: an integer >= 1, the groups neighbor_groups, spatial_banks and radial_sectors form (the others ignore it)
--   pulseEvery: the pulsing envelopes' subdivision in beats (> 0) before comfort slows it (Envelopes.every)
--   pulseWidth: a pulse's width in beats, in (0, pulseEvery]; impact's decay constant in beats
--   mirror: the plane mirror_pairs pairs across; nil where the grouping isn't mirror_pairs (mirror_pairs without one
--     falls back, reason Downgraded)
--   extras: family-specific numbers, keyed by the names the family's module exports; nil when it needs none
export type SceneSpec = {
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
	rare: boolean,
	zoneId: string,
	spreadShare: number,
	groups: number,
	pulseEvery: number,
	pulseWidth: number,
	mirror: MirrorPlane?,
	extras: { [string]: number }?,
}

-- a venue's stable lower-case id, chosen by the adapter; the core never reads it
export type VenueId = string

-- one flash-like onset for the flash guard: id is a stable keyed id, so the guard's choice is deterministic; time is in
-- song seconds; priority is the onset's own weight, which the guard checks but doesn't rank by; emitters names the
-- fixtures that flash on it, each by an id unique within its family (nil: the family's one shared schedule)
export type Onset = { id: string, time: number, priority: number, emitters: { string }? }

-- everything one show needs, all passed in by the adapter: the core reads no Kit and no Instance. scenes lists the
-- scenes the planner may pick per phrase (BASELINE alone carries today's look); calmShare is the club's reduced-motion
-- share of the rate caps; hardMax caps every intensity. planner is the planner's policy; nil plays the reference's
-- defaults (ScenePlan.REFERENCE_POLICY). specs gives a scene its heads row: a listed scene with a spec runs its
-- pattern's PatternFamily (Scenes) and Envelopes' light, ORBIT and HAMMER included; ORBIT and HAMMER without one run
-- from orbit and hammer, and any other listed scene without one fails ShowCore.new (InvalidInput). eventBeats are the
-- beat numbers of the track's approved events (onsets and peaks), strictly increasing, the event_pulse envelope's
-- mask; nil pulses event_pulse on every beat. set is the track's set (answer 12's drop picks, SceneRules); nil plays
-- the club set with a score note. transitionBeats is each cue boundary's transition window in beats (Transitions),
-- clipped to half of the shorter neighbouring cue: finite and non-negative, 0 plays no windows, nil plays
-- Transitions.DEFAULT_BEATS.
export type ShowConfig = {
	manifest: Manifest,
	analysis: TrackAnalysis,
	seed: number,
	scenes: { SceneId },
	fits: { [SceneId]: SceneFit },
	baselineScan: BaselineScan,
	baselineSource: BaselineSource,
	orbit: OrbitParams,
	hammer: HammerParams,
	calmShare: number,
	hardMax: number,
	planner: PlannerParams?,
	specs: { [SceneId]: SceneSpec }?,
	eventBeats: { number }?,
	set: SetKind?,
	transitionBeats: number?,
}

-- one compiled show: the score is fixed per track (I05); evaluate fills out[i] for the manifest's fixtures in order
-- at a song time, allocating nothing, and returns how many it wrote. evaluateForced does the same with sceneId played
-- over the whole track (a scene config.scenes lists; any other writes every intent with reason InvalidInput). onsets
-- lists the head flash onsets under a comfort from the show's own compiled state (HeadOnsets)
export type Show = {
	score: ShowScore,
	evaluate: (songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }) -> number,
	evaluateForced: (sceneId: SceneId, songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }) -> number,
	onsets: (comfort: ComfortPolicy) -> Outcome<{ Onset }>,
}

return table.freeze({})
