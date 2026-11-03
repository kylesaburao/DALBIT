--!strict
-- The show core's names (brief 41 item 1): every family, capability, topology, section label, curve, scene, recovery
-- policy, layer operation, outcome reason and cue kind the core compares, in frozen tables, with a string-union type beside each
-- table. Each table is typed by its union, so a value outside the union fails the type check, and a caller that
-- writes ShowNames.Capability.Aim gets the singleton type, not a bare string. ShowTypes re-exports the unions.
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
export type SceneId = "baseline" | "orbit" | "hammer"
local SCENE_ID: { Baseline: SceneId, Orbit: SceneId, Hammer: SceneId } = {
	Baseline = "baseline",
	Orbit = "orbit",
	Hammer = "hammer",
}
ShowNames.SceneId = table.freeze(SCENE_ID)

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

-- the contract's schema version: a Manifest's schemaVersion must equal it (docs/02: a breaking change raises it)
ShowNames.SchemaVersion = 1

return table.freeze(ShowNames)
