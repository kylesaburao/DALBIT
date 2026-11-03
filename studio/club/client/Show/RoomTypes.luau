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

-- how a burst steps over its family's emitters: left to right one at a time, mirrored pairs from both ends inward, or
-- all at once (the values are RoomEvents.Sequence's)
export type EventSequence = "left_right" | "mirrored" | "all_at_once"

-- one event family's scarcity and look: cooldown seconds between two of its bursts, cap bursts per song, the
-- sequences a burst may take (a keyed choice picks one), stagger seconds between a sequence's steps, each event's
-- duration in seconds, the intensity floor the peak's energy scales up from (to 1), the seconds an event may still
-- fire late, whether its events are flashes for the aggregate flash guard, and their onsets' priority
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

-- a family's intended flash onset at a song time, before the flash guard ranks it
export type Onset = { id: string, time: number, priority: number }

-- a flash the guard ranks across families: higher priority wins, ties by id
export type FlashRequest = { time: number, family: RoomFamily, priority: number, id: string }

-- each family's flash rank: a higher rank keeps its flashes first when the guard must drop some
export type FlashRank = { [RoomFamily]: number }

-- the flash guard's policy: maxRate flashes a second over window seconds; onsets within clusterWindow count as one
export type FlashParams = { maxRate: number, window: number, clusterWindow: number, rank: FlashRank }

-- a track's compiled flash plan, built only by FlashGuard.compile: acceptedIds the accepted requests' ids,
-- familyTimes[family] that family's accepted onset times ascending (nil: the family has no accepted onset), and
-- starts the accepted clusters' start times ascending
export type FlashPlan = {
	acceptedIds: { [string]: boolean },
	familyTimes: { [RoomFamily]: { number } },
	starts: { number },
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
