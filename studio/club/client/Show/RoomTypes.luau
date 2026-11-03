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
export type ArchField = RoomNames.ArchField
export type AtmospherePreset = RoomNames.AtmospherePreset
export type EventPermission = RoomNames.EventPermission
export type EventFamily = RoomNames.EventFamily
export type ColourRole = RoomNames.ColourRole
export type RoomAccent = RoomNames.RoomAccent
export type RoomFamily = RoomNames.RoomFamily
export type SemanticKind = RoomNames.SemanticKind
export type DomainTopology = RoomNames.DomainTopology

-- a scene's laser row: its look, how the banks relate, the look's period in beats and the share of rays lit
export type LaserRow = { look: LaserLook, relationship: Relationship, periodBeats: number, activeShare: number }

-- a scene's architecture row: its field, the field's intensity and its period in beats
export type ArchRow = { field: ArchField, intensity: number, periodBeats: number }

-- a scene's atmosphere row: its preset, the density multiplier on the venue's calibration, and the response time
export type AtmosphereRow = { preset: AtmospherePreset, multiplier: number, responseSeconds: number }

-- a scene's event row: when each event family may fire
export type EventRow = { jets: EventPermission, confetti: EventPermission, sparks: EventPermission }

-- one scene's room row: its laser, architecture, atmosphere and event rows
export type RoomRow = { laser: LaserRow, arch: ArchRow, atmosphere: AtmosphereRow, events: EventRow }

-- one laser projector: coordinate is its v in [0, 1] from the venue topology, side its bank (-1 or +1)
export type Projector = { id: string, rayCount: number, coordinate: number, side: number }

-- one ray's intent: x in [-1, 1] across its projector's pan span, y in [0, 1] of its tilt range (0 the lowest allowed)
export type LaserRay = { x: number, y: number, intensity: number, role: ColourRole, valid: boolean }

-- one projector's frame: rays[i] is its ray i, width the beam width scale and brightness the projector's level
export type LaserFrame = { projectorId: string, rays: { LaserRay }, width: number, brightness: number }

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

-- a family's intended flash onset at a song time, before the flash guard ranks it
export type Onset = { id: string, time: number, priority: number }

-- a flash the guard ranks across families: higher priority wins, ties by id
export type FlashRequest = { time: number, family: RoomFamily, priority: number, id: string }

-- each family's flash rank: a higher rank keeps its flashes first when the guard must drop some
export type FlashRank = { [RoomFamily]: number }

-- the flash guard's policy: maxRate flashes a second over window seconds; onsets within clusterWindow count as one
export type FlashParams = { maxRate: number, window: number, clusterWindow: number, rank: FlashRank }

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

-- the clock at one song time: beat number, its integer index and phase in [0, 1), bar number, beat in bar and bar
-- phase, the local beat period in seconds and the phrase start (a beat number) the time falls in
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

-- the room's accent policy (provisional: it follows b1's ECLIPSE palette rule, one accent at a time room-wide).
-- alternate, when set, steps the accent through its list one phrase each, and drops don't change it; otherwise the
-- accent is base, or drop (when set) from a drop until the first phrase start at least dropMinBeats beats after it.
-- peakAllBeats (nil: never) puts the whole room in accent B, impact white included, through a selected peak drop's
-- first peakAllBeats beats
export type AccentPolicy = {
	alternate: { RoomAccent }?,
	base: RoomAccent,
	drop: RoomAccent?,
	dropMinBeats: number,
	peakAllBeats: number?,
}

-- the semantic stream's policy: the energy change that makes an Energy event, each event's maxLate in seconds, and
-- the accent policy
export type SemanticParams = { energyStep: number, maxLate: number, accent: AccentPolicy }

-- one semantic event: a ShowEvent with its kind, beat number and the fields its kind sets (nil: not this kind's)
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
	selected: boolean?,
	energy: number?,
	accent: RoomAccent?,
	allAccent: boolean?,
}

-- the room's semantic state at a song time: its section, phrase, energy, scene and accent, whether the whole room is
-- in the accent (impact white included), and the last peak's time and the seconds since it (nil: no peak yet)
export type SemanticState = {
	section: ShowTypes.SectionLabel?,
	phrase: number?,
	energy: number,
	scene: ShowTypes.SceneId?,
	accent: RoomAccent,
	allAccent: boolean,
	lastPeakTime: number?,
	sinceLastPeak: number?,
}

-- a track's semantic stream, built only by Semantic.build: events in time order with times[i] = events[i].time, and
-- states[i] the state just after events[i] (initial the state before the first), so a query bisects times and reads
-- states without walking the events
export type SemanticStream = {
	events: { SemanticEvent },
	times: { number },
	states: { SemanticState },
	initial: SemanticState,
	clock: BeatClock,
}

return table.freeze({})
