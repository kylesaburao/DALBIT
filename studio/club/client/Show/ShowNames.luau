--!strict
-- The show core's names (brief 41 items 1 and 15): every family, capability, topology, section label, curve, scene,
-- pattern, grouping, envelope, transition, set, recovery policy, layer operation and id, outcome reason, cue kind and
-- family extra the core compares, in frozen tables, with a string-union type beside each table. Each table is typed by
-- its union, so a value outside the union fails the type check, and a caller that writes ShowNames.Capability.Aim gets
-- the singleton type, not a bare string. ShowTypes re-exports the unions but Extra, which SceneExtras reads from here.
-- Values are the portable contract's own strings (the archive's schemas, docs/detail-notes/show-control/archive/), so a
-- manifest or score written for the reference reads unchanged. No Roblox API, no Kit and no ECLIPSE names; requires
-- nothing.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.ShowNames. Mirror of studio/club/client/Show/ShowNames.luau.

local ShowNames = {}

-- a fixture's family (the moving-heads subset)
export type Family = "moving_head"
local FAMILY: { MovingHead: Family } = { MovingHead = "moving_head" }
ShowNames.Family = table.freeze(FAMILY)

-- what a fixture can do; a fixture without Aim never gets a pan or tilt
export type Capability = "intensity" | "color" | "aim" | "beam_width"
local CAPABILITY: { Intensity: Capability, Color: Capability, Aim: Capability, BeamWidth: Capability } = {
	Intensity = "intensity",
	Color = "color",
	Aim = "aim",
	BeamWidth = "beam_width",
}
ShowNames.Capability = table.freeze(CAPABILITY)

-- a zone's topology
export type Topology = "ring" | "path" | "surface" | "volume" | "graph"
local TOPOLOGY: { Ring: Topology, Path: Topology, Surface: Topology, Volume: Topology, Graph: Topology } = {
	Ring = "ring",
	Path = "path",
	Surface = "surface",
	Volume = "volume",
	Graph = "graph",
}
ShowNames.Topology = table.freeze(TOPOLOGY)

-- a track section's label; Main is the track's ordinary running level between its events; Unknown is a section whose
-- character the analysis can't tell
export type SectionLabel = "intro" | "main" | "build" | "drop" | "breakdown" | "outro" | "unknown"
local SECTION_LABEL: {
	Intro: SectionLabel,
	Main: SectionLabel,
	Build: SectionLabel,
	Drop: SectionLabel,
	Breakdown: SectionLabel,
	Outro: SectionLabel,
	Unknown: SectionLabel,
} =
	{
		Intro = "intro",
		Main = "main",
		Build = "build",
		Drop = "drop",
		Breakdown = "breakdown",
		Outro = "outro",
		Unknown = "unknown",
	}
ShowNames.SectionLabel = table.freeze(SECTION_LABEL)

-- a track analysis's curves; each is a field of ShowTypes.Curves under the same name. rms, bass, mid and high are the
-- logged levels as measured; energy is the analysis's musical energy in [0, 1], normalised as its generator states
export type CurveName = "rms" | "bass" | "mid" | "high" | "energy"
local CURVE: { Rms: CurveName, Bass: CurveName, Mid: CurveName, High: CurveName, Energy: CurveName } = {
	Rms = "rms",
	Bass = "bass",
	Mid = "mid",
	High = "high",
	Energy = "energy",
}
ShowNames.Curve = table.freeze(CURVE)

-- the heads' scenes; the values are the scene catalogue's preset ids (archive examples/presets.json), Baseline being
-- the venue's own look carried through
export type SceneId =
	"baseline"
	| "rest"
	| "nocturne"
	| "orbit"
	| "tidal"
	| "hypnosis"
	| "machine"
	| "hammer"
	| "fracture"
	| "convergence"
	| "void"
	| "bloom"
	| "ignition"
	| "supernova"
	| "afterglow"
	| "counterpoint"
	| "finale"
local SCENE_ID: {
	Baseline: SceneId,
	Rest: SceneId,
	Nocturne: SceneId,
	Orbit: SceneId,
	Tidal: SceneId,
	Hypnosis: SceneId,
	Machine: SceneId,
	Hammer: SceneId,
	Fracture: SceneId,
	Convergence: SceneId,
	Void: SceneId,
	Bloom: SceneId,
	Ignition: SceneId,
	Supernova: SceneId,
	Afterglow: SceneId,
	Counterpoint: SceneId,
	Finale: SceneId,
} =
	{
		Baseline = "baseline",
		Rest = "rest",
		Nocturne = "nocturne",
		Orbit = "orbit",
		Tidal = "tidal",
		Hypnosis = "hypnosis",
		Machine = "machine",
		Hammer = "hammer",
		Fracture = "fracture",
		Convergence = "convergence",
		Void = "void",
		Bloom = "bloom",
		Ignition = "ignition",
		Supernova = "supernova",
		Afterglow = "afterglow",
		Counterpoint = "counterpoint",
		Finale = "finale",
	}
ShowNames.SceneId = table.freeze(SCENE_ID)

-- a scene's head motion pattern (the catalogue's heads "pattern"; archive docs/07 "Cardinality-independent target
-- patterns"); Scenes maps each to its PatternFamily
export type Pattern =
	"hold"
	| "drifting_arcs"
	| "orbit"
	| "tidal"
	| "pendulum"
	| "mechanical_march"
	| "hold_fan"
	| "converging_spiral"
	| "breathing_crown"
	| "radial_crown"
local PATTERN: {
	Hold: Pattern,
	DriftingArcs: Pattern,
	Orbit: Pattern,
	Tidal: Pattern,
	Pendulum: Pattern,
	MechanicalMarch: Pattern,
	HoldFan: Pattern,
	ConvergingSpiral: Pattern,
	BreathingCrown: Pattern,
	RadialCrown: Pattern,
} =
	{
		Hold = "hold",
		DriftingArcs = "drifting_arcs",
		Orbit = "orbit",
		Tidal = "tidal",
		Pendulum = "pendulum",
		MechanicalMarch = "mechanical_march",
		HoldFan = "hold_fan",
		ConvergingSpiral = "converging_spiral",
		BreathingCrown = "breathing_crown",
		RadialCrown = "radial_crown",
	}
ShowNames.Pattern = table.freeze(PATTERN)

-- how a scene groups the manifest's Aim fixtures (the catalogue's heads "grouping"; Groupings forms them)
export type Grouping = "all" | "distributed" | "mirror_pairs" | "neighbor_groups" | "spatial_banks" | "radial_sectors"
local GROUPING: {
	All: Grouping,
	Distributed: Grouping,
	MirrorPairs: Grouping,
	NeighborGroups: Grouping,
	SpatialBanks: Grouping,
	RadialSectors: Grouping,
} =
	{
		All = "all",
		Distributed = "distributed",
		MirrorPairs = "mirror_pairs",
		NeighborGroups = "neighbor_groups",
		SpatialBanks = "spatial_banks",
		RadialSectors = "radial_sectors",
	}
ShowNames.Grouping = table.freeze(GROUPING)

-- a scene's intensity envelope (the catalogue's heads "intensity_mode", docs/12 "Intensity envelope vocabulary";
-- Envelopes evaluates them)
export type Envelope =
	"steady"
	| "breathing"
	| "soft_pulse"
	| "alternating"
	| "paired_pulse"
	| "event_pulse"
	| "rising"
	| "impact"
	| "falling"
local ENVELOPE: {
	Steady: Envelope,
	Breathing: Envelope,
	SoftPulse: Envelope,
	Alternating: Envelope,
	PairedPulse: Envelope,
	EventPulse: Envelope,
	Rising: Envelope,
	Impact: Envelope,
	Falling: Envelope,
} =
	{
		Steady = "steady",
		Breathing = "breathing",
		SoftPulse = "soft_pulse",
		Alternating = "alternating",
		PairedPulse = "paired_pulse",
		EventPulse = "event_pulse",
		Rising = "rising",
		Impact = "impact",
		Falling = "falling",
	}
ShowNames.Envelope = table.freeze(ENVELOPE)

-- a scene's entry or exit (every "entry" and "exit" word of the catalogue)
export type Transition =
	"crossfade"
	| "morph"
	| "dark_travel"
	| "collapse"
	| "blackout_reveal"
	| "layer_removal"
	| "expansion"
	| "freeze"
local TRANSITION: {
	Crossfade: Transition,
	Morph: Transition,
	DarkTravel: Transition,
	Collapse: Transition,
	BlackoutReveal: Transition,
	LayerRemoval: Transition,
	Expansion: Transition,
	Freeze: Transition,
} =
	{
		Crossfade = "crossfade",
		Morph = "morph",
		DarkTravel = "dark_travel",
		Collapse = "collapse",
		BlackoutReveal = "blackout_reveal",
		LayerRemoval = "layer_removal",
		Expansion = "expansion",
		Freeze = "freeze",
	}
ShowNames.Transition = table.freeze(TRANSITION)

-- the set a track plays in, which picks its drop scenes (brief 41 answer 12): the hard set or the club set
export type SetKind = "hard" | "club"
local SET_KIND: { Hard: SetKind, Club: SetKind } = { Hard = "hard", Club = "club" }
ShowNames.SetKind = table.freeze(SET_KIND)

-- what a one-shot event does on a join, a seek or a late frame (archive docs/04 "Continuous versus event semantics")
export type Recovery = "skip_on_join" | "skip_on_seek" | "late_within" | "persistent_state"
local RECOVERY: { SkipOnJoin: Recovery, SkipOnSeek: Recovery, LateWithin: Recovery, PersistentState: Recovery } = {
	SkipOnJoin = "skip_on_join",
	SkipOnSeek = "skip_on_seek",
	LateWithin = "late_within",
	PersistentState = "persistent_state",
}
ShowNames.Recovery = table.freeze(RECOVERY)

-- how a compositor layer combines with the value below it; Cap lowers the ceiling and never raises it
export type LayerOp = "replace" | "multiply" | "add" | "cap"
local LAYER_OP: { Replace: LayerOp, Multiply: LayerOp, Add: LayerOp, Cap: LayerOp } = {
	Replace = "replace",
	Multiply = "multiply",
	Add = "add",
	Cap = "cap",
}
ShowNames.LayerOp = table.freeze(LAYER_OP)

-- the ids of the compositor layers the core itself writes: SceneCap is the light ceiling of a family's cue
-- (SceneTypes.CompiledCue.cap) or a transition window's darkness
export type LayerId = "scene_cap"
local LAYER_ID: { SceneCap: LayerId } = { SceneCap = "scene_cap" }
ShowNames.LayerId = table.freeze(LAYER_ID)

-- why a value is missing or an action failed (invariants I08 and I12): every explicit failure names one
export type Reason =
	"unreachable"
	| "infeasible"
	| "downgraded"
	| "undefined_direction"
	| "unknown"
	| "missing_capability"
	| "invalid_input"
	| "unbound"
	| "writer_conflict"
local REASON: {
	-- every aim branch is outside the fixture's limits
	Unreachable: Reason,
	-- a move can't finish inside its window under the fixture's speed caps
	Infeasible: Reason,
	-- the action ran in a simpler form than asked
	Downgraded: Reason,
	-- the target is at the fixture's own position, so it has no direction
	UndefinedDirection: Reason,
	-- the analysis can't tell the value
	Unknown: Reason,
	-- the fixture lacks the capability the action needs
	MissingCapability: Reason,
	-- an input is non-finite, out of range or out of order
	InvalidInput: Reason,
	-- the fixture has no render handle bound
	Unbound: Reason,
	-- a channel already has a different final writer (I03)
	WriterConflict: Reason,
} =
	{
		Unreachable = "unreachable",
		Infeasible = "infeasible",
		Downgraded = "downgraded",
		UndefinedDirection = "undefined_direction",
		Unknown = "unknown",
		MissingCapability = "missing_capability",
		InvalidInput = "invalid_input",
		Unbound = "unbound",
		WriterConflict = "writer_conflict",
	}
ShowNames.Reason = table.freeze(REASON)

-- a track cue's kind (TrackCues): Drop starts a drop, Burst an extra rise inside one, Break ends a running drop and
-- Build marks a rise before one. The values are the venue cue maps' kind words, so an adapter passes a cue on unchanged
-- (studio/club/tests/show/trackcues.luau checks them against the venue reader's)
export type CueKind = "drop" | "burst" | "break" | "build"
local CUE_KIND: { Drop: CueKind, Burst: CueKind, Break: CueKind, Build: CueKind } = {
	Drop = "drop",
	Burst = "burst",
	Break = "break",
	Build = "build",
}
ShowNames.CueKind = table.freeze(CUE_KIND)

-- a family's shape value in SceneSpec.extras, the venue's to tune (SceneExtras reads and checks them; each family's
-- header gives its own with their defaults and ranges). A spec's extras may name only its own pattern's
export type Extra =
	"tide_cycles"
	| "tide_swell_floor"
	| "tide_swell_periods"
	| "tide_reversal_share"
	| "pendulum_slot_lag"
	| "spiral_floor_share"
	| "spiral_radial_budget"
	| "spiral_rotation"
	| "breathing_inner_share"
	| "radial_rotation"
	| "march_shift_share"
local EXTRA: {
	TideCycles: Extra,
	TideSwellFloor: Extra,
	TideSwellPeriods: Extra,
	TideReversalShare: Extra,
	PendulumSlotLag: Extra,
	SpiralFloorShare: Extra,
	SpiralRadialBudget: Extra,
	SpiralRotation: Extra,
	BreathingInnerShare: Extra,
	RadialRotation: Extra,
	MarchShiftShare: Extra,
} =
	{
		TideCycles = "tide_cycles",
		TideSwellFloor = "tide_swell_floor",
		TideSwellPeriods = "tide_swell_periods",
		TideReversalShare = "tide_reversal_share",
		PendulumSlotLag = "pendulum_slot_lag",
		SpiralFloorShare = "spiral_floor_share",
		SpiralRadialBudget = "spiral_radial_budget",
		SpiralRotation = "spiral_rotation",
		BreathingInnerShare = "breathing_inner_share",
		RadialRotation = "radial_rotation",
		MarchShiftShare = "march_shift_share",
	}
ShowNames.Extra = table.freeze(EXTRA)

-- the length unit's name a Roblox venue's manifest states (Manifest.unit): the stud, whose size in metres the venue
-- gives; shared so every venue's manifest builder names it from here, not from another venue's names
ShowNames.Unit = "stud"

-- the contract's schema version: a Manifest's schemaVersion must equal it (docs/02: a breaking change raises it)
ShowNames.SchemaVersion = 1

return table.freeze(ShowNames)
