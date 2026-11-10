--!strict
-- The room generators' contract (brief 41 item 19): the record types the laser, architecture, atmosphere, event,
-- flash-guard and semantic modules and every venue adapter share (archive docs/08, 09, 10 and 12). Types only: the
-- module returns an empty frozen table. The names these records hold come from RoomNames, whose unions are
-- re-exported here; the shared show-core records (Recovery, SectionLabel, SceneId) come from ShowTypes. No
-- Roblox API, no Kit and no ECLIPSE names: an adapter builds these records from its own values.
--
-- Conventions, binding on every record (ShowTypes' conventions hold too):
--   - angles are radians, times seconds of song time, beats musical beat numbers (never Luau array positions);
--   - every level, share, intensity and coordinate named as one is in [0, 1] unless its record says otherwise;
--   - frames (LaserFrame, ArchFrame) are caller-owned buffers a generator fills in place, allocating nothing, and the
--     composer fills one RoomContext in place per frame.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.RoomTypes. Mirror of studio/club/client/Show/RoomTypes.luau.
local BeatMap = require("./BeatMap")
local RoomNames = require("./RoomNames")
local ShowTypes = require("./ShowTypes")

export type LaserLook = RoomNames.LaserLook
export type Relationship = RoomNames.Relationship
export type LaserPattern = RoomNames.LaserPattern
export type FireGroup = RoomNames.FireGroup
export type ArchField = RoomNames.ArchField
export type AtmospherePreset = RoomNames.AtmospherePreset
export type EventPermission = RoomNames.EventPermission
export type EventFamily = RoomNames.EventFamily
export type ColourRole = RoomNames.ColourRole
export type RoomAccent = RoomNames.RoomAccent
export type RoomFamily = RoomNames.RoomFamily
export type SemanticKind = RoomNames.SemanticKind
export type DomainTopology = RoomNames.DomainTopology
export type EventSequence = RoomNames.EventSequence

-- a scene that takes the high-energy laser patterns wherever it plays (Show/PatternPlan): minEnergy, the share of the
-- track's top phrase energy its phrases need
export type LaserRapid = { minEnergy: number }

-- one stretch of a pattern over beats [startBeat, endBeat), inside one cue and one phrase (Show/PatternPlan):
--   anchorBeat: its half's start, which its steps, group changes and shape changes count from; a piece that joined the half
--     after it starts before this, on the grid counted back;
--   stepBeats: rapid_fire's step, or tower_shapes' beats between shape changes;
--   sequenceBeats: tower_shapes' beats between one tower laser's turn and the next;
--   groupBeats: rapid_fire's beats between group changes;
--   firstShape: tower_shapes' place in the shape order at the anchor (0-based, counted over the track), 0 on rapid_fire;
--   firstGroup: rapid_fire's place in the group order at the anchor (0-based, counted over the track, before the variation's
--     offset), 0 on tower_shapes;
--   restShare: the rays rapid_fire lights steadily under reduced motion, the scene's own active share
export type LaserSpan = {
	anchorBeat: number,
	startBeat: number,
	endBeat: number,
	stepBeats: number,
	sequenceBeats: number,
	groupBeats: number,
	firstShape: number,
	firstGroup: number,
	restShare: number,
}

-- a scene's laser row: its look, how the banks relate, the look's period in beats and the share of rays lit. rapid: the
-- scene always takes the patterns (nil: only where PatternPlan's other rules say). calm: a quiet scene, which takes them
-- only inside a drop whatever the track or the energy. span: set only on the rows
-- PatternPlan makes for the looks rapid_fire and tower_shapes, which need one
export type LaserRow = {
	look: LaserLook,
	relationship: Relationship,
	periodBeats: number,
	activeShare: number,
	rapid: LaserRapid?,
	calm: boolean?,
	span: LaserSpan?,
}

-- a scene's architecture row: its field, the field's intensity and its period in beats
export type ArchRow = { field: ArchField, intensity: number, periodBeats: number }

-- a scene's atmosphere row: its preset, the density multiplier on the venue's calibration, and the response time
export type AtmosphereRow = { preset: AtmospherePreset, multiplier: number, responseSeconds: number }

-- a scene's event row: when each event family may fire
export type EventRow = { jets: EventPermission, confetti: EventPermission, sparks: EventPermission }

-- one scene's room row: its laser, architecture, atmosphere and event rows
export type RoomRow = { laser: LaserRow, arch: ArchRow, atmosphere: AtmosphereRow, events: EventRow }

-- one laser projector: coordinate is its v in [0, 1] from the venue topology, side its bank (-1 or +1). tower: its tower's
-- 1-based index by ring order when it draws tower_shapes (nil: it goes dark for them), towerPlace its 1-based order among
-- that tower's rows, set with tower. group: its turn among the rig's
-- lasers (LaserGroups; nil: rapid_fire holds it to no turns). pair: the key it and its mirror partner share, so rapid_fire's
-- random draw and chase light them together (LaserGroups; nil: its own id, a draw and a place of its own)
export type Projector = {
	id: string,
	rayCount: number,
	coordinate: number,
	side: number,
	tower: number?,
	towerPlace: number?,
	group: number?,
	pair: string?,
}

-- one ray's intent: x in [-1, 1] across its projector's pan span, y in [0, 1] of its tilt range (0 the lowest allowed)
export type LaserRay = { x: number, y: number, intensity: number, role: ColourRole, valid: boolean }

-- a tower shape's intent for one projector: offset the rotation step to the target tower (1 octagon, 2 squares, 3 star,
-- 4 cross), level 0 in the cut and 1 lit, white true on the refire's onset only
export type LaserShape = { offset: number, level: number, white: boolean }

-- one projector's frame: rays[i] is its ray i, width the beam width scale and brightness the projector's level. shape:
-- set while the projector has its turn in tower_shapes, when its rays carry the level and the role but no aim. limited: true while
-- the frame's look selects its own lit lasers within the item 71 limit (rapid_fire), so the render's gate leaves it alone
export type LaserFrame = {
	projectorId: string,
	rays: { LaserRay },
	width: number,
	brightness: number,
	shape: LaserShape?,
	limited: boolean?,
}

-- the high-energy patterns' tuning (Show/PatternPlan, Lasers, LaserLooks), from the venue's Kit. Beats are musical beats,
-- energies shares of the track's top phrase energy:
--   minEnergy: the share a phrase needs to take a pattern, for a scene with no rapid; fastEnergy: the share at and above
--     which rapid_fire asks for fastStep, not slowStep;
--   dropShare: the share of a phrase's beats in drop sections that makes it a drop phrase;
--   hardShare: the share of a hard-set track's phrase time its patterns aim for;
--   minBeats: a stretch shorter than this keeps the scene's own look (a drop's four-beat landing);
--   fastStep, slowStep: rapid_fire's asked-for step in beats, slowed by Comfort.subdivision past the flash cap;
--   fireDuty: the share of a step its rays stay on, in (0, 1]; hitEvery: the beats between rapid_fire's white hits;
--   firePeriod, fireRelationship: its sweep's period and how the fans' sweeps relate;
--   fireGroups, groupBars: its group order and the bars each group holds;
--   chaseSectors, alternateSectors: the ring's sectors for the chase and the alternating groups;
--   randomShare: the share of rays a random step lights;
--   turnBeats: the beats of each laser group's turn (LaserGroups.lit);
--   shapeOffsets, shapeBars: the shape order (LaserShape.offset) and the bars each shape holds;
--   spellBars: the bars of tower_shapes, and then of rapid_fire, in turn inside a phrase;
--   cutBeats: how long the beams stay off before a change; whiteBeats: how long a refire stays white;
--   sequenceStep: the beats asked for between one tower laser's turn and the next, slowed by Comfort.subdivision past
--     the flash cap;
--   calmDim, calmFadeBeats: reduced motion's level at a shape change and the beats either side it dims over.
export type LaserPatternParams = {
	minEnergy: number,
	fastEnergy: number,
	dropShare: number,
	hardShare: number,
	minBeats: number,
	fastStep: number,
	slowStep: number,
	fireDuty: number,
	hitEvery: number,
	firePeriod: number,
	fireRelationship: Relationship,
	fireGroups: { FireGroup },
	groupBars: number,
	chaseSectors: number,
	alternateSectors: number,
	randomShare: number,
	turnBeats: number,
	shapeOffsets: { number },
	shapeBars: number,
	spellBars: number,
	cutBeats: number,
	whiteBeats: number,
	sequenceStep: number,
	calmDim: number,
	calmFadeBeats: number,
}

-- the laser looks' tuning, from the venue's Kit (Lasers.luau and LaserLooks.luau read it). x shares are of the
-- normalized pan range [-1, 1], y shares of the tilt range [0, 1], beats are musical beats:
--   fadeBeats: a cue fades in over its first fadeBeats and out over its last (looks change in the dark), > 0;
--   floor, peak: a pulse's resting and top intensity (0 <= floor <= peak <= 1); a steady look holds peak;
--   spreadShare: a fan's half-width in x; curtainSpread: a curtain's or a bundle's half-width in x;
--   scanAmplitude: the sweep of the pendulum, counter-sweep, scissors and roof sweep in x; driftAmplitude: the slow common
--     translation of the calm looks in x;
--   baseTilt: the lowest y a look rests at; tiltAmplitude: how far above baseTilt a look rises (a roof sweep: how far
--     below y 1 it falls);
--   fanClosing: the share of its spread a fan closes by between its stabs, in [0, 1];
--   latticeCrossing: the tilt difference across the fan between a lattice's two planes;
--   tunnelRadius, tunnelCenterY: the tunnel's ring radius and centre height in the (x, y) plane (centre x 0);
--   gateStepBeats: the rhythmic gate's, lattice alternation's and chase's step; gateWidthBeats: a gate or heartbeat
--     pulse's width, in (0, gateStepBeats] (and at most the heartbeat spacing);
--   stabAttackBeats, stabDecayBeats: a fan stab's rise and fall, each > 0, together at most the look's period;
--   heartbeatSpacingBeats: the gap between a heartbeat's two pulses, which with a pulse's width fit in the period;
--   chaseGroupSize: the rays (an integer >= 1) in one fragmented-chase group;
--   stackEdge: the softness of a progressive stack's edge, in u, > 0;
--   bloomStartShare, bloomEndShare: a collapse or bloom's spread in x at the cue's start and end;
--   calmShare: the motion share under reduced motion (Comfort.motionScale), in (0, 1];
--   onsetPriority: the priority each laser flash onset carries to the flash guard;
--   widths: each look's beam width scale, > 0;
--   accentRest: true, every ray is accent but an accepted stab's or heartbeat's, which is impact white; nil, each look's
--     own accent use (Lasers' roles);
--   patterns: the high-energy patterns' tuning; nil, the venue plays each scene's own look throughout.
export type LaserParams = {
	fadeBeats: number,
	floor: number,
	peak: number,
	spreadShare: number,
	curtainSpread: number,
	scanAmplitude: number,
	driftAmplitude: number,
	baseTilt: number,
	tiltAmplitude: number,
	fanClosing: number,
	latticeCrossing: number,
	tunnelRadius: number,
	tunnelCenterY: number,
	gateStepBeats: number,
	gateWidthBeats: number,
	stabAttackBeats: number,
	stabDecayBeats: number,
	heartbeatSpacingBeats: number,
	chaseGroupSize: number,
	stackEdge: number,
	bloomStartShare: number,
	bloomEndShare: number,
	calmShare: number,
	onsetPriority: number,
	widths: { [LaserLook]: number },
	accentRest: boolean?,
	patterns: LaserPatternParams?,
}

-- one architecture domain: origin is u of sample 1, direction (-1 or +1) the way u runs, and radius in [0, 1] its
-- radial coordinate (for example an inner ring, an outer ring, a corona)
export type ArchDomain = {
	id: string,
	topology: DomainTopology,
	sampleCount: number,
	origin: number,
	direction: number,
	radius: number,
}

-- one domain's frame: levels[i] and accentShares[i] (the accent's share of the colour) for its sample i
export type ArchFrame = { domainId: string, levels: { number }, accentShares: { number } }

-- one wash light's intent: its colour role and mix in [0, 1]
export type WashSample = { role: ColourRole, mix: number }

-- the architecture fields' tuning (ArchFields), built by the adapter from its venue values and checked once by
-- ArchFields.checkParams. Widths, shares, edges and coordinates are fractions in [0, 1] of a domain (a ring's cycle or a
-- path's length) unless named otherwise; *Beats and *Every are beats.
--   floor: the ambient level every field rests on and fades to (capped at the row's intensity);
--   accentShare: the accent's share of a fully lit sample's colour (0 white or base, 1 the room's accent);
--   fadeBeats: the ramp from and to the floor at the cue's edges (0: none);
--   calmShare: the motion speed factor under reduced motion, Comfort.motionScale's calm share, in (0, 1];
--   strobe: whether the strobes pulse at all; strobeBeats (> 0): one strobe pulse's length;
--   lobeWidth (> 0): a moving lobe's width (counter_rotation, clockwork, broken_orbit, hold_release, phase_lock);
--   cometTrail (> 0): broken_orbit's trail length behind its head;
--   driftWidth (> 0), driftContrast: lunar_drift's broad lobe width, and the share of the level the lobe carries;
--   auroraLobes (an integer >= 1), auroraWidth (> 0), auroraSpread: aurora's lobe count, width and the speed step
--     between lobes;
--   clockworkSteps (an integer >= 1), clockworkGlide (in (0, 1]), clockworkStrobe: steps a period, the share of a step
--     spent moving, and whether each step pulses the strobes;
--   alternateEvery (> 0), alternateWidth (in (0, alternateEvery]), alternateFlashes: beats per bank, a bank pulse's
--     beats, and whether a bank switch is a flash the guard ranks (high contrast);
--   gapShare, gapEvery (> 0): broken_orbit's share of samples dark, and the beats between new gap masks;
--   barfillEdge (> 0): barfill's soft edge;
--   eclipseWidth (> 0), eclipseDrift: eclipse's lit region width, and its drift in cycles a period;
--   rippleSpeed (> 0), rippleWidth (> 0): radial_ripple's expansions a period and its ring width in radius;
--   impactPeriods (> 0), impactDelay, impactDecay (> 0): concentric_impact's field periods between impacts, the beats
--     the impact takes across the radius (>= 0 outward from radius 0, < 0 inward from radius 1; |impactDelay| below the
--     impact interval) and its decay in beats;
--   sparkleDensity, emberEvery (> 0), emberStagger, emberAttack (> 0), emberDecay (> 0): falling_embers' share of
--     samples lit a slot, the slot length, the share of a slot the start falls along the domain, and each ember's
--     rise and decay;
--   lockPhase: phase_lock's phase in cycles from the primary formation, written by the adapter each frame (nil: the
--     beat grid's own phase, beat / periodBeats);
--   holdAnchor (>= 0), holdBeats (>= 0): hold_release's freeze, holdAnchor beats after the cue's start, for holdBeats;
--   washAccentEnergy: the room energy at or above which the wash shows the accent.
export type ArchParams = {
	floor: number,
	accentShare: number,
	fadeBeats: number,
	calmShare: number,
	strobe: boolean,
	strobeBeats: number,
	lobeWidth: number,
	cometTrail: number,
	driftWidth: number,
	driftContrast: number,
	auroraLobes: number,
	auroraWidth: number,
	auroraSpread: number,
	clockworkSteps: number,
	clockworkGlide: number,
	clockworkStrobe: boolean,
	alternateEvery: number,
	alternateWidth: number,
	alternateFlashes: boolean,
	gapShare: number,
	gapEvery: number,
	barfillEdge: number,
	eclipseWidth: number,
	eclipseDrift: number,
	rippleSpeed: number,
	rippleWidth: number,
	impactPeriods: number,
	impactDelay: number,
	impactDecay: number,
	sparkleDensity: number,
	emberEvery: number,
	emberStagger: number,
	emberAttack: number,
	emberDecay: number,
	lockPhase: number?,
	holdAnchor: number,
	holdBeats: number,
	washAccentEnergy: number,
}

-- one atmosphere zone: its weight in the room's density and its bias on the zone's own density
export type AtmosphereZone = { id: string, weight: number, bias: number }

-- one atmosphere sample: density a multiple (>= 0) of the venue's calibrated rate, patchPhase in cycles
export type AtmosphereSample =
	{ density: number, lift: number, patchPhase: number, mistShare: number, role: ColourRole }

-- one atmosphere preset's venue calibration: target the density (a multiple of the venue's rate) the row's multiplier
-- scales, drift the patch phase's rate in cycles a second, lift and mistShare the sample's, and sourceScale (nil: 1)
-- the share of the steady source a steady preset feeds (0 lets the density decay)
export type PresetShape = { target: number, drift: number, lift: number, mistShare: number, sourceScale: number? }

-- the puff bursts' policy: enabled (false: no puffs), share the chance an eligible pulse_clouds time puffs, the
-- per-song cap and the cooldown in seconds between any two puffs, each puff's maxLate and duration in seconds, the
-- pulse and impact intensities (the burst's share of the venue's calibrated burst), the emitters and the seed key
export type PuffParams = {
	enabled: boolean,
	share: number,
	maxPerSong: number,
	cooldown: number,
	maxLate: number,
	duration: number,
	pulseIntensity: number,
	impactIntensity: number,
	emitterIds: { string },
	seedKey: string,
}

-- the atmosphere's venue calibration: each preset's shape, the source cap, the density at song time 0, the response
-- in seconds outside every scene (a BASELINE span, a gap, after the last span), fade_out's constant-source steps, the
-- seconds lift and mistShare take to cross between scenes, the patch noise's knot interval in seconds and its depth
-- in cycles, and the puffs
export type AtmosphereParams = {
	presets: { [AtmospherePreset]: PresetShape },
	sourceCap: number,
	initialDensity: number,
	baselineResponseSeconds: number,
	fadeSteps: number,
	transitionSeconds: number,
	noiseInterval: number,
	noiseDepth: number,
	puffs: PuffParams,
}

-- one stretch of the track under one scene: row nil is the BASELINE scene, and puffTimes the song times in the span a
-- pulse_clouds puff may land on (phrase or bar starts the caller takes from its beat clock; nil: none)
export type AtmosphereSpan = { startTime: number, endTime: number, row: AtmosphereRow?, puffTimes: { number }? }

-- one special-effect event: a ShowEvent with its family, emitters, duration in seconds, intensity and its own seed
export type RoomEvent = {
	id: string,
	time: number,
	maxLate: number,
	recovery: ShowTypes.Recovery,
	family: EventFamily,
	emitterIds: { string },
	duration: number,
	intensity: number,
	seed: number,
}

-- one peak of the semantic stream, as the composer passes it to RoomEvents: its song time, beat number, energy in
-- [0, 1], whether its cue marks it a peak (major), and whether it is the track's one selected peak
export type PeakMark = { time: number, beat: number, energy: number, major: boolean, selected: boolean }

-- each event family's emitter ids, in the venue's left-to-right order (a family absent or empty has no renderer)
export type EventEmitters = { [EventFamily]: { string } }

-- one event family's scarcity and look: cooldown seconds between two of its bursts, cap bursts per song, the
-- sequences a burst may take (a keyed choice picks one), stagger seconds between a sequence's steps, each event's
-- duration in seconds, the intensity floor the peak's energy scales up from (to 1), the seconds an event may still
-- fire late, whether its events are flashes for the flash guard, and their onsets' priority
export type EventFamilyParams = {
	cooldown: number,
	cap: number,
	sequences: { EventSequence },
	stagger: number,
	duration: number,
	minIntensity: number,
	maxLate: number,
	flash: boolean,
	priority: number,
}

-- every event-row family's params (jets, confetti and sparks each need an entry)
export type EventParams = { [EventFamily]: EventFamilyParams }

-- a family's intended flash onset at a song time, before the flash guard limits it (ShowTypes defines it)
export type Onset = ShowTypes.Onset

-- one flash onset the guard limits: its song time, family, priority (the onset's own) and id; emitters names the
-- fixtures that flash on it, each limited on its own (FlashGuard), nil or empty when every fixture of the family
-- flashes on it
export type FlashRequest = {
	time: number,
	family: RoomFamily,
	priority: number,
	id: string,
	emitters: { string }?,
}

-- the flash guard's policy: each emitter flashes at most maxRate times a second
export type FlashParams = { maxRate: number }

-- a family's flash gate: whether the flash guard accepted the family's flash onset at a song time (FlashGuard.gate
-- builds one; Lasers.evaluate, ArchFields.evaluate and ArchFields.strobe take one)
export type FlashGate = (time: number) -> boolean

-- a track's compiled flash plan, built only by FlashGuard.compile: acceptedIds the accepted requests' ids,
-- familyTimes[family] that family's accepted onset times ascending (nil: the family has no accepted onset), and
-- emitterTimes[key] each emitter's accepted flash times ascending, by FlashGuard.emitterKey
export type FlashPlan = {
	acceptedIds: { [string]: boolean },
	familyTimes: { [RoomFamily]: { number } },
	emitterTimes: { [string]: { number } },
}

-- the per-frame inputs every family generator reads, filled in place once per frame by the composer
export type RoomContext = {
	songTime: number,
	beat: number,
	beatSeconds: number,
	cueStartBeat: number,
	cueEndBeat: number,
	variation: number,
	accent: RoomAccent,
	allAccent: boolean,
	energy: number,
	reduceMotion: boolean,
	flashMaxRate: number,
}

-- a compiled beat clock: the track's beat map with its downbeats and phrase starts (beat numbers), built by its
-- compiler only
export type BeatClock = {
	map: BeatMap.BeatMap,
	downbeats: { number },
	phrases: { number },
	beatsPerBar: number,
}

-- the clock at one song time (Beat.sample): beat number, its integer index and phase in [0, 1), bar (how many
-- downbeats are <= beat: the 1-based bar number, 0 before the first downbeat), beat in bar and bar phase, the local beat
-- period in seconds, and phrase (how many phrase starts are <= beat: the 1-based phrase number, 0 before the first)
export type BeatSample = {
	beat: number,
	beatIndex: number,
	phase: number,
	bar: number,
	beatInBar: number,
	barPhase: number,
	period: number,
	phrase: number,
}

-- the room's accent policy (provisional: it follows b1's ECLIPSE palette rule, one accent at a time room-wide,
-- changing only at a phrase start or a drop). alternate, when set, steps the accent through its list one phrase each
-- (the first entry before the first phrase), and drops don't change it; otherwise the accent is base, or drop (when
-- set) from each drop until the first phrase start at least dropMinBeats beats after it. peakAllBeats (nil: never) puts
-- the whole room in one accent, impact white included, through each major drop's first peakAllBeats beats: the accent
-- peakAll, or with peakAll nil the accent current just after that drop
export type AccentPolicy = {
	alternate: { RoomAccent }?,
	base: RoomAccent,
	drop: RoomAccent?,
	dropMinBeats: number,
	peakAllBeats: number?,
	peakAll: RoomAccent?,
}

-- the semantic stream's policy: the energy change that makes an Energy event, each event's maxLate in seconds, and
-- the accent policy (nil: the stream has no accent events and its state's accent is nil)
export type SemanticParams = { energyStep: number, maxLate: number, accent: AccentPolicy? }

-- one semantic event: a ShowEvent with its kind, beat number and the fields its kind sets (nil: not this kind's).
-- A peak event is a drop cue: peak its energy, major true when the cue's peak flag is set, selected true on the one
-- selected peak
export type SemanticEvent = {
	id: string,
	time: number,
	maxLate: number,
	recovery: ShowTypes.Recovery,
	kind: SemanticKind,
	beat: number,
	phrase: number?,
	section: ShowTypes.SectionLabel?,
	scene: ShowTypes.SceneId?,
	peak: number?,
	major: boolean?,
	selected: boolean?,
	energy: number?,
	accent: RoomAccent?,
	allAccent: boolean?,
}

-- the room's semantic state at a song time: its section, phrase, energy, scene and accent (nil: no accent policy),
-- whether the whole room is in the accent (impact white included), and the last peak's time and the seconds since it
-- (nil: no peak yet)
export type SemanticState = {
	section: ShowTypes.SectionLabel?,
	phrase: number?,
	energy: number,
	scene: ShowTypes.SceneId?,
	accent: RoomAccent?,
	allAccent: boolean,
	lastPeakTime: number?,
	sinceLastPeak: number?,
}

-- a track's semantic stream, built only by Semantic.build: events in time order with times[i] = events[i].time, and
-- states[i] the state just after events[i] (initial the state before the first), so a query bisects times and reads
-- states without walking the events. cursorEvents[i] is events[i] as a plain ShowEvent (same id, time, maxLate and
-- recovery) for EventCursor.new, and byId maps an id back to its event
export type SemanticStream = {
	events: { SemanticEvent },
	times: { number },
	states: { SemanticState },
	initial: SemanticState,
	clock: BeatClock,
	cursorEvents: { ShowTypes.ShowEvent },
	byId: { [string]: SemanticEvent },
}

-- The composer's records (RoomCue, RoomShow).

-- the per-frame inputs the venue adapter hands the composer: the beat and its period in seconds, the room's accent and
-- whether the whole room is in it, the energy, the player's reduce-motion setting and the flash guard's rate cap
export type RoomInputs = {
	beat: number,
	beatSeconds: number,
	accent: RoomAccent,
	allAccent: boolean,
	energy: number,
	reduceMotion: boolean,
	flashMaxRate: number,
}

-- one score cue as the room reads it: its beats [startBeat, endBeat), the same span in song seconds, its scene and
-- variation, and the scene's room row (nil: BASELINE or a scene with no row, so the room has no intent and the venue's
-- own look runs)
export type RoomCueEntry = {
	id: string,
	startBeat: number,
	endBeat: number,
	startTime: number,
	endTime: number,
	sceneId: ShowTypes.SceneId,
	variation: number,
	row: RoomRow?,
}

-- a track's cues as the room reads them, built only by RoomCue.new: entries in score order, startTimes[i] =
-- entries[i].startTime for the search, and missing the scenes other than BASELINE that had no row, each once, in first
-- appearance order, so the adapter can warn
export type RoomCues = { entries: { RoomCueEntry }, startTimes: { number }, missing: { ShowTypes.SceneId } }

return table.freeze({})
