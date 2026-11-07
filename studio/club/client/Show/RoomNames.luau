--!strict
-- The room generators' names (brief 41 item 19): every laser look, bank relationship, architecture field, atmosphere
-- preset, event permission, family and sequence, colour role, room accent, flash-guard family, semantic event kind and
-- architecture domain topology the room generators compare, in frozen tables, with a string-union type beside each
-- table. Each table is typed by its union, so a value outside the union fails the type check, and a caller that writes
-- RoomNames.LaserLook.Curtain gets the singleton type, not a bare string. RoomTypes re-exports the unions.
-- Values are the archive's own strings (docs/detail-notes/show-control/archive/docs/08, 09, 10 and 12), so a preset
-- written for the reference reads unchanged, but for the stadium's own LaserLook.RoofSweep and Relationship.RingChase
-- (brief 46 item 39) and LaserLook.RapidFire and TowerShapes with LaserPattern and FireGroup (items 62 and 64), which no
-- archive row and no ECLIPSE row names. No Roblox API, no Kit and no ECLIPSE names; requires nothing.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.RoomNames. Mirror of studio/club/client/Show/RoomNames.luau.

local RoomNames = {}

-- a laser scene's look (archive docs/08 and 12)
export type LaserLook =
	"negative_space"
	| "curtain"
	| "pendulum"
	| "counter_sweep"
	| "lattice"
	| "scissors"
	| "fragmented_chase"
	| "progressive_stack"
	| "collapse_bloom"
	| "fan"
	| "tunnel"
	| "rhythmic_gate"
	| "roof_sweep"
	| "rapid_fire"
	| "tower_shapes"
local LASER_LOOK: {
	NegativeSpace: LaserLook,
	Curtain: LaserLook,
	Pendulum: LaserLook,
	CounterSweep: LaserLook,
	Lattice: LaserLook,
	Scissors: LaserLook,
	FragmentedChase: LaserLook,
	ProgressiveStack: LaserLook,
	CollapseBloom: LaserLook,
	Fan: LaserLook,
	Tunnel: LaserLook,
	RhythmicGate: LaserLook,
	RoofSweep: LaserLook,
	RapidFire: LaserLook,
	TowerShapes: LaserLook,
} =
	{
		NegativeSpace = "negative_space",
		Curtain = "curtain",
		Pendulum = "pendulum",
		CounterSweep = "counter_sweep",
		Lattice = "lattice",
		Scissors = "scissors",
		FragmentedChase = "fragmented_chase",
		ProgressiveStack = "progressive_stack",
		CollapseBloom = "collapse_bloom",
		Fan = "fan",
		Tunnel = "tunnel",
		RhythmicGate = "rhythmic_gate",
		RoofSweep = "roof_sweep",
		RapidFire = "rapid_fire",
		TowerShapes = "tower_shapes",
	}
RoomNames.LaserLook = table.freeze(LASER_LOOK)

-- a high-energy phrase's laser pattern, which takes the place of the scene's own look (Show/PatternPlan)
export type LaserPattern = "fire" | "shapes"
local LASER_PATTERN: { Fire: LaserPattern, Shapes: LaserPattern } = { Fire = "fire", Shapes = "shapes" }
RoomNames.LaserPattern = table.freeze(LASER_PATTERN)

-- which rays a rapid_fire step lights: sectors chasing round the ring, sectors alternating, random individual rays, or
-- every ray of every fan
export type FireGroup = "chase" | "alternate" | "random" | "burst"
local FIRE_GROUP: { Chase: FireGroup, Alternate: FireGroup, Random: FireGroup, Burst: FireGroup } =
	{ Chase = "chase", Alternate = "alternate", Random = "random", Burst = "burst" }
RoomNames.FireGroup = table.freeze(FIRE_GROUP)

-- how one laser bank moves against the other (archive docs/08)
export type Relationship = "identical" | "mirrored" | "inverted" | "counterphase" | "independent" | "ring_chase"
local RELATIONSHIP: {
	Identical: Relationship,
	Mirrored: Relationship,
	Inverted: Relationship,
	Counterphase: Relationship,
	Independent: Relationship,
	RingChase: Relationship,
} =
	{
		Identical = "identical",
		Mirrored = "mirrored",
		Inverted = "inverted",
		Counterphase = "counterphase",
		Independent = "independent",
		RingChase = "ring_chase",
	}
RoomNames.Relationship = table.freeze(RELATIONSHIP)

-- an architecture scene's field over its domains (archive docs/09 and 12)
export type ArchField =
	"breathing_halo"
	| "lunar_drift"
	| "counter_rotation"
	| "aurora"
	| "clockwork"
	| "alternate"
	| "broken_orbit"
	| "barfill"
	| "eclipse"
	| "radial_ripple"
	| "concentric_impact"
	| "falling_embers"
	| "phase_lock"
	| "hold_release"
local ARCH_FIELD: {
	BreathingHalo: ArchField,
	LunarDrift: ArchField,
	CounterRotation: ArchField,
	Aurora: ArchField,
	Clockwork: ArchField,
	Alternate: ArchField,
	BrokenOrbit: ArchField,
	Barfill: ArchField,
	Eclipse: ArchField,
	RadialRipple: ArchField,
	ConcentricImpact: ArchField,
	FallingEmbers: ArchField,
	PhaseLock: ArchField,
	HoldRelease: ArchField,
} =
	{
		BreathingHalo = "breathing_halo",
		LunarDrift = "lunar_drift",
		CounterRotation = "counter_rotation",
		Aurora = "aurora",
		Clockwork = "clockwork",
		Alternate = "alternate",
		BrokenOrbit = "broken_orbit",
		Barfill = "barfill",
		Eclipse = "eclipse",
		RadialRipple = "radial_ripple",
		ConcentricImpact = "concentric_impact",
		FallingEmbers = "falling_embers",
		PhaseLock = "phase_lock",
		HoldRelease = "hold_release",
	}
RoomNames.ArchField = table.freeze(ARCH_FIELD)

-- an atmosphere scene's preset (archive docs/10 and 12)
export type AtmospherePreset =
	"clear"
	| "velvet"
	| "veil"
	| "pressure"
	| "pulse_clouds"
	| "residual"
	| "impact_plume"
	| "fade_out"
local ATMOSPHERE_PRESET: {
	Clear: AtmospherePreset,
	Velvet: AtmospherePreset,
	Veil: AtmospherePreset,
	Pressure: AtmospherePreset,
	PulseClouds: AtmospherePreset,
	Residual: AtmospherePreset,
	ImpactPlume: AtmospherePreset,
	FadeOut: AtmospherePreset,
} =
	{
		Clear = "clear",
		Velvet = "velvet",
		Veil = "veil",
		Pressure = "pressure",
		PulseClouds = "pulse_clouds",
		Residual = "residual",
		ImpactPlume = "impact_plume",
		FadeOut = "fade_out",
	}
RoomNames.AtmospherePreset = table.freeze(ATMOSPHERE_PRESET)

-- when a scene lets an event family fire: never, on a selected peak only, or on every event peak (archive docs/12)
export type EventPermission = "off" | "selected_peak" | "event_peak"
local EVENT_PERMISSION: { Off: EventPermission, SelectedPeak: EventPermission, EventPeak: EventPermission } = {
	Off = "off",
	SelectedPeak = "selected_peak",
	EventPeak = "event_peak",
}
RoomNames.EventPermission = table.freeze(EVENT_PERMISSION)

-- a one-shot special effect's family (archive docs/10); puffs are atmosphere bursts
export type EventFamily = "jets" | "confetti" | "sparks" | "puffs"
local EVENT_FAMILY: { Jets: EventFamily, Confetti: EventFamily, Sparks: EventFamily, Puffs: EventFamily } = {
	Jets = "jets",
	Confetti = "confetti",
	Sparks = "sparks",
	Puffs = "puffs",
}
RoomNames.EventFamily = table.freeze(EVENT_FAMILY)

-- how an event burst steps over its family's emitters: left to right one at a time, mirrored pairs from both ends
-- inward, or all at once
export type EventSequence = "left_right" | "mirrored" | "all_at_once"
local EVENT_SEQUENCE: { LeftRight: EventSequence, Mirrored: EventSequence, AllAtOnce: EventSequence } = {
	LeftRight = "left_right",
	Mirrored = "mirrored",
	AllAtOnce = "all_at_once",
}
RoomNames.EventSequence = table.freeze(EVENT_SEQUENCE)

-- a palette role a generator asks for; the venue's palette maps each role to a colour (archive COMPLETE_PROPOSAL
-- "palette"). Accent is the room's one active accent, which the semantic stream picks from Accent, so a generator
-- only ever emits Accent and never names accent A or B
export type ColourRole = "base" | "accent" | "impact_white" | "ambient"
local COLOUR_ROLE: {
	Base: ColourRole,
	Accent: ColourRole,
	ImpactWhite: ColourRole,
	Ambient: ColourRole,
} = {
	Base = "base",
	Accent = "accent",
	ImpactWhite = "impact_white",
	Ambient = "ambient",
}
RoomNames.ColourRole = table.freeze(COLOUR_ROLE)

-- the room's one active accent at a time, room-wide: which of the palette's two accents ColourRole.Accent shows
export type RoomAccent = "accent_a" | "accent_b"
local ACCENT: { AccentA: RoomAccent, AccentB: RoomAccent } = { AccentA = "accent_a", AccentB = "accent_b" }
RoomNames.Accent = table.freeze(ACCENT)

-- the fixture families the flash guard ranks against each other
export type RoomFamily = "heads" | "lasers" | "architecture" | "atmosphere" | "events"
local ROOM_FAMILY: {
	Heads: RoomFamily,
	Lasers: RoomFamily,
	Architecture: RoomFamily,
	Atmosphere: RoomFamily,
	Events: RoomFamily,
} =
	{
		Heads = "heads",
		Lasers = "lasers",
		Architecture = "architecture",
		Atmosphere = "atmosphere",
		Events = "events",
	}
RoomNames.RoomFamily = table.freeze(ROOM_FAMILY)

-- a semantic event's kind: a phrase start, a section change, a scene change, a peak, an energy step, or an accent
-- change
export type SemanticKind = "phrase" | "section" | "scene" | "peak" | "energy" | "accent"
local SEMANTIC_KIND: {
	Phrase: SemanticKind,
	Section: SemanticKind,
	Scene: SemanticKind,
	Peak: SemanticKind,
	Energy: SemanticKind,
	Accent: SemanticKind,
} =
	{
		Phrase = "phrase",
		Section = "section",
		Scene = "scene",
		Peak = "peak",
		Energy = "energy",
		Accent = "accent",
	}
RoomNames.SemanticKind = table.freeze(SEMANTIC_KIND)

-- an architecture domain's topology: a closed ring or an open path
export type DomainTopology = "ring" | "path"
local DOMAIN_TOPOLOGY: { Ring: DomainTopology, Path: DomainTopology } = { Ring = "ring", Path = "path" }
RoomNames.DomainTopology = table.freeze(DOMAIN_TOPOLOGY)

return table.freeze(RoomNames)
