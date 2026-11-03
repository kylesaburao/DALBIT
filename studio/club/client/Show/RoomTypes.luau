--!strict
-- The room generators' contract (brief 41 item 19): the record types the laser, architecture, atmosphere, event,
-- flash-guard and semantic modules and every venue adapter share (archive docs/08, 09, 10 and 12). Types only: the
-- module returns an empty frozen table. The names these records hold come from RoomNames, whose unions are
-- re-exported here; the shared show-core records (Vec3, Mat3, Recovery, SectionLabel, SceneId) come from ShowTypes. No
-- Roblox API, no Kit and no ECLIPSE names: an adapter builds these records from its own values.
--
-- Conventions, binding on every record (ShowTypes' conventions hold too):
--   - angles are radians, times seconds of song time, beats musical beat numbers (never Luau array positions);
--   - every level, share, intensity and coordinate named as one is in [0, 1];
--   - frames (LaserFrame, ArchFrame) are caller-owned buffers a generator fills in place, allocating nothing.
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

-- one laser projector: coordinate is its v in [0, 1] from the venue topology, side its bank (-1 or +1); its rays
-- aim within basePan +/- panHalfSpan and [tiltMin, tiltMax], in mount-local radians
export type Projector = {
	id: string,
	rayCount: number,
	coordinate: number,
	side: number,
	position: ShowTypes.Vec3,
	mount: ShowTypes.Mat3,
	basePan: number,
	baseTilt: number,
	panHalfSpan: number,
	tiltMin: number,
	tiltMax: number,
}

-- one ray's intent: its aim in radians, intensity in [0, 1] and colour role; valid false means the ray is dark
export type LaserRay = { pan: number, tilt: number, intensity: number, role: ColourRole, valid: boolean }

-- one projector's frame: rays[i] is its ray i, a caller-owned buffer filled in place
export type LaserFrame = { projectorId: string, rays: { LaserRay } }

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

-- one domain's frame: levels[i] in [0, 1] and roles[i] for its sample i, caller-owned buffers filled in place
export type ArchFrame = { domainId: string, levels: { number }, roles: { ColourRole } }

-- one atmosphere zone and its weight in the room's density
export type AtmosphereZone = { id: string, weight: number }

-- one atmosphere sample: density, drift, mist share and burst, each relative to the venue's calibration
export type AtmosphereSample = { density: number, drift: number, mistShare: number, burst: number }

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

return table.freeze({})
