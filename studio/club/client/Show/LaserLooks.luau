--!strict
-- The laser looks (brief 41 item 19): one pure field function per RoomNames.LaserLook, the field constructions of
-- archive docs/08 "Angular field" in the renderer's normalized plane (x in [-1, 1] across a projector's pan span, y in
-- [0, 1] of its tilt range, 0 the lowest allowed), and each look's spec: its pulse schedule, whether it has a spatial
-- mask, and how it uses the accent. Lasers.luau owns the rig, the relationships, the active share, comfort and the
-- pulses; it fills one RaySample per ray and calls the look's field, which writes the ray's x, y, mask and group.
--
-- RaySample inputs (Lasers fills them): index (1-based) and count of the ray in its projector; u its coordinate
-- (RoomMath.fanCoordinate) and xk = 2u - 1; phase the look's geometry phase in cycles ((beat - cueStartBeat) /
-- periodBeats plus the relationship's offset); calmPhase the same with its time part scaled by motion; progress the
-- cue's progress in [0, 1]; motion the comfort motion scale; step the current gate step; chaseOffset and chaseStride
-- the fragmented chase's keyed walk; swap whether the projector leads with its other group; ring the projector's
-- coordinate, chaseRing its place in the chase (LaserGroups.chaseRings: its mirror pair's, so both partners light together), seed its keyed draw (its mirror pair's, Projector.pair, so both partners draw alike), fireGroup the
-- rapid_fire step's group and calm whether reduced motion holds a pulse look steady; beat the frame's beat, burst the frame's whole-rig burst and laserGroup the projector's turn (NO_GROUP: none).
-- Outputs: x, y; mask in
-- [0, 1] (the ray's share of its look's intensity); group 0 or 1 (which pulse or colour group the ray is in).
-- Every motion term is multiplied by motion (the tunnel scales its rotation speed instead); progress-driven growth is
-- not motion and isn't scaled. Every reversal is sinusoidal (no triangle waves). A field may write a direction outside
-- the domain (its tuning's choice); Lasers turns such a ray dark and invalid, never clamps it.
--
-- Looks (psi = 2 pi phase; B a spread share; A an amplitude):
--   negative_space: a narrow still fan (curtainSpread) with a slow drift; its sparsity is the row's active share;
--   curtain: nearly parallel rays (curtainSpread) in a slow common translation and lift;
--   pendulum: a wide fan in one common sinusoidal sweep, lifting at both ends of its swing;
--   counter_sweep: alternate rays (parity groups) sweep with opposite signs across a wide fan; group 1 is accent;
--   lattice: two interleaved planes with opposite tilt slopes (latticeCrossing) and quarter-offset drifts; the planes
--     alternate gate steps; group 1 is accent;
--   scissors: the fan's two halves as narrow bundles sweeping with opposite signs, crossing at the centre;
--   fragmented_chase: groups of chaseGroupSize rays light one at a time per gate step in a keyed order; all accent;
--   progressive_stack: rays stacked in tilt, visible where u <= progress with a soft edge (stackEdge); masked;
--   collapse_bloom: a fan whose spread goes from bloomStartShare to bloomEndShare over the cue (smooth5 of progress);
--   fan: a fan that opens to spreadShare on each period's stab and closes by fanClosing between them; impact white;
--   tunnel: a ring of radius tunnelRadius around (0, tunnelCenterY), rays evenly round it, its angle advancing one turn
--     a period; a heartbeat each period; all accent;
--   rhythmic_gate: a held fan with a slow drift, gated every gate step;
--   roof_sweep: the pendulum's fan and sweep at the top of the tilt range: y starts at 1 and falls by tiltAmplitude,
--     so tiltAmplitude alone sets how low it reaches;
--   rapid_fire: the pendulum's fan and sweep, its mask the step's group: a sector of chaseSectors chasing round chaseRing, so
--     mirror partners light together,
--     alternate sectors of alternateSectors, each ray by a keyed draw per mirror pair and step under randomShare (seekable,
--     and a lit laser's partner is lit on the same ray), or all (burst);
--     all under calm. A projector with a laserGroup (LaserGroups) lights these only on its turn of turnBeats, and at most
--     the one ray LaserGroups keeps, nearest the middle; the frame's burst lights every ray of every laser; calm holds one
--     group steady on that ray with no burst;
--   tower_shapes: a held fan; the renderer aims it from LaserFrame.shape, which Lasers fills.
-- Pulse kinds: none (smooth), gate (every gateStepBeats, every ray), alternate (every gateStepBeats, group step % 2),
-- stab (every periodBeats, attack and decay), heartbeat (every periodBeats, two pulses heartbeatSpacingBeats apart),
-- rapid (every span step from its anchor, on for fireDuty of it, off otherwise) and refire (a tower shape's onset).
-- Accent uses: none, group (group 1 takes the accent) and all.
-- API: LaserLooks.spec(look) -> LookSpec? (nil for an unknown look); LaserLooks.chaseGroups(count, size) -> number;
-- LaserLooks.PulseKind and LaserLooks.AccentUse, the frozen names; LaserLooks.Group, the two group numbers (A 0, B 1).
-- Pure: no Roblox API, no Kit, no state; allocates nothing. ModuleScript at ReplicatedStorage.DalbitClub.Show.LaserLooks.
-- Mirror of studio/club/client/Show/LaserLooks.luau.
local KeyedRandom = require("./KeyedRandom")
local LaserGroups = require("../LaserGroups")
local Motion = require("./Motion")
local RoomNames = require("./RoomNames")
local RoomTypes = require("./RoomTypes")

type LaserParams = RoomTypes.LaserParams
type LaserLook = RoomTypes.LaserLook

local LaserLooks = {}

export type PulseKind = "none" | "gate" | "alternate" | "stab" | "heartbeat" | "rapid" | "refire"
local PULSE_KIND: {
	None: PulseKind,
	Gate: PulseKind,
	Alternate: PulseKind,
	Stab: PulseKind,
	Heartbeat: PulseKind,
	Rapid: PulseKind,
	Refire: PulseKind,
} =
	{
		None = "none",
		Gate = "gate",
		Alternate = "alternate",
		Stab = "stab",
		Heartbeat = "heartbeat",
		Rapid = "rapid",
		Refire = "refire",
	}
LaserLooks.PulseKind = table.freeze(PULSE_KIND)

export type AccentUse = "none" | "group" | "all"
local ACCENT_USE: { None: AccentUse, Group: AccentUse, All: AccentUse } =
	{ None = "none", Group = "group", All = "all" }
LaserLooks.AccentUse = table.freeze(ACCENT_USE)

-- a RaySample.laserGroup with no turn; LaserGroups' groups count from 1
local NO_GROUP = 0
LaserLooks.NO_GROUP = NO_GROUP

export type RaySample = {
	index: number,
	count: number,
	u: number,
	xk: number,
	phase: number,
	calmPhase: number,
	progress: number,
	motion: number,
	step: number,
	chaseOffset: number,
	chaseStride: number,
	swap: boolean,
	ring: number,
	chaseRing: number,
	seed: number,
	fireGroup: RoomTypes.FireGroup,
	calm: boolean,
	beat: number,
	burst: boolean,
	laserGroup: number,
	x: number,
	y: number,
	mask: number,
	group: number,
}

export type LookField = (s: RaySample, p: LaserParams) -> ()

export type LookSpec = { field: LookField, pulse: PulseKind, masked: boolean, accent: AccentUse }

local TAU = 2 * math.pi
-- the two groups a grouped look splits its rays into, and the sign each sweeps with
local GROUP_A = 0
local GROUP_B = 1
local GROUPS = 2
LaserLooks.Group = table.freeze({ A = GROUP_A, B = GROUP_B })
-- u above this is a fan's second half (the centre ray stays in the first)
local HALF = 0.5
-- a lattice's second plane drifts a quarter turn behind its first
local QUARTER = 0.25
-- the lift curves are raised cosines, (1 - cos) / 2, between 0 and 1
local RAISED = 0.5
-- a fan's half-turn of the swing: the pendulum lifts at both ends, twice a period
local TWICE = 2

local function sweepSign(group: number): number
	if group == GROUP_A then
		return 1
	end
	return -1
end

-- a raised cosine of the phase, 0 at phase 0 and 1 half a turn later
local function raised(psi: number): number
	return RAISED * (1 - math.cos(psi))
end

local function parityGroup(s: RaySample): number
	local g = (s.index - 1) % GROUPS
	if s.swap then
		return GROUPS - 1 - g
	end
	return g
end

local function halfGroup(s: RaySample): number
	local g = GROUP_A
	if s.u > HALF then
		g = GROUP_B
	end
	if s.swap then
		return GROUPS - 1 - g
	end
	return g
end

local function plain(s: RaySample)
	s.mask = 1
	s.group = GROUP_A
end

local function negativeSpace(s: RaySample, p: LaserParams)
	local psi = TAU * s.phase
	s.x = p.curtainSpread * s.xk + s.motion * p.driftAmplitude * math.sin(psi)
	s.y = p.baseTilt
	plain(s)
end

local function curtain(s: RaySample, p: LaserParams)
	local psi = TAU * s.phase
	s.x = p.curtainSpread * s.xk + s.motion * p.driftAmplitude * math.sin(psi)
	s.y = p.baseTilt + s.motion * p.tiltAmplitude * raised(psi)
	plain(s)
end

local function pendulum(s: RaySample, p: LaserParams)
	local psi = TAU * s.phase
	s.x = p.spreadShare * s.xk + s.motion * p.scanAmplitude * math.sin(psi)
	s.y = p.baseTilt + s.motion * p.tiltAmplitude * raised(TWICE * psi)
	plain(s)
end

local function counterSweep(s: RaySample, p: LaserParams)
	local g = parityGroup(s)
	s.x = p.spreadShare * s.xk + s.motion * p.scanAmplitude * sweepSign(g) * math.sin(TAU * s.phase)
	s.y = p.baseTilt
	s.mask = 1
	s.group = g
end

local function lattice(s: RaySample, p: LaserParams)
	local g = parityGroup(s)
	local psi = TAU * (s.phase + g * QUARTER)
	s.x = p.spreadShare * s.xk + s.motion * p.driftAmplitude * math.sin(psi)
	s.y = p.baseTilt + p.latticeCrossing * RAISED * (1 + sweepSign(g) * s.xk)
	s.mask = 1
	s.group = g
end

local function scissors(s: RaySample, p: LaserParams)
	local g = halfGroup(s)
	s.x = p.curtainSpread * s.xk + s.motion * p.scanAmplitude * sweepSign(g) * math.sin(TAU * s.phase)
	s.y = p.baseTilt
	s.mask = 1
	s.group = g
end

-- the number of fragmented-chase groups in a projector of count rays
function LaserLooks.chaseGroups(count: number, size: number): number
	return math.ceil(count / size)
end

local function fragmentedChase(s: RaySample, p: LaserParams)
	local groups = LaserLooks.chaseGroups(s.count, p.chaseGroupSize)
	local own = math.floor((s.index - 1) / p.chaseGroupSize)
	local active = (s.chaseOffset + s.step * s.chaseStride) % groups
	s.x = p.spreadShare * s.xk + s.motion * p.driftAmplitude * math.sin(TAU * s.phase)
	s.y = p.baseTilt
	s.mask = if own == active then 1 else 0
	s.group = GROUP_A
end

local function progressiveStack(s: RaySample, p: LaserParams)
	s.x = p.curtainSpread * s.xk + s.motion * p.driftAmplitude * math.sin(TAU * s.phase)
	s.y = p.baseTilt + p.tiltAmplitude * s.u
	-- 0 everywhere at progress 0, 1 everywhere at progress 1, a soft edge stackEdge wide between
	s.mask = Motion.smooth5((s.progress * (1 + p.stackEdge) - s.u) / p.stackEdge)
	s.group = GROUP_A
end

local function collapseBloom(s: RaySample, p: LaserParams)
	local psi = TAU * s.phase
	local spread = p.bloomStartShare + (p.bloomEndShare - p.bloomStartShare) * Motion.smooth5(s.progress)
	s.x = spread * s.xk + s.motion * p.driftAmplitude * math.sin(psi)
	s.y = p.baseTilt + s.motion * p.tiltAmplitude * raised(psi)
	plain(s)
end

local function fan(s: RaySample, p: LaserParams)
	-- fully open at each period's start (the stab), closed by fanClosing half a period later
	local closing = s.motion * p.fanClosing * raised(TAU * s.phase)
	s.x = p.spreadShare * (1 - closing) * s.xk
	s.y = p.baseTilt
	plain(s)
end

local function tunnel(s: RaySample, p: LaserParams)
	local alpha = TAU * ((s.index - 1) / s.count + s.calmPhase)
	s.x = p.tunnelRadius * math.cos(alpha)
	s.y = p.tunnelCenterY + p.tunnelRadius * math.sin(alpha)
	plain(s)
end

local function rhythmicGate(s: RaySample, p: LaserParams)
	s.x = p.spreadShare * s.xk + s.motion * p.driftAmplitude * math.sin(TAU * s.phase)
	s.y = p.baseTilt
	plain(s)
end

local function roofSweep(s: RaySample, p: LaserParams)
	local psi = TAU * s.phase
	s.x = p.spreadShare * s.xk + s.motion * p.scanAmplitude * math.sin(psi)
	s.y = 1 - s.motion * p.tiltAmplitude * raised(psi)
	plain(s)
end

local FIRE_GROUP = RoomNames.FireGroup

-- whether this step's group picks ray k of the sample's projector
local function firePicks(s: RaySample, p: RoomTypes.LaserPatternParams, k: number): boolean
	local group = s.fireGroup
	if s.calm or group == FIRE_GROUP.Burst then
		return true
	elseif group == FIRE_GROUP.Chase then
		return math.floor(s.chaseRing * p.chaseSectors) == s.step % p.chaseSectors
	elseif group == FIRE_GROUP.Alternate then
		return math.floor(s.ring * p.alternateSectors) % GROUPS == s.step % GROUPS
	end
	local draw = KeyedRandom.extendInt(KeyedRandom.extendInt(s.seed, k), s.step)
	return KeyedRandom.toUnit(draw) < p.randomShare
end

-- the share of its look's intensity a rapid_fire ray takes on this step: the one place that says which rays of which
-- lasers a step lights
local function fireMask(s: RaySample, p: RoomTypes.LaserPatternParams): number
	if s.laserGroup == NO_GROUP then
		return if firePicks(s, p, s.index) then 1 else 0
	elseif s.burst and not s.calm then
		return 1
	end
	-- a nil beat holds one group, so reduced motion doesn't take turns
	local beat = if s.calm then nil else s.beat
	if not (LaserGroups.lit(s.laserGroup, beat, p.turnBeats, false) and firePicks(s, p, s.index)) then
		return 0
	end
	local picked = 0
	for k = 1, s.count do
		if firePicks(s, p, k) then
			picked = LaserGroups.with(picked, k)
		end
	end
	return if LaserGroups.keep(s.index, picked) then 1 else 0
end

local function rapidFire(s: RaySample, p: LaserParams)
	pendulum(s, p)
	local patterns = p.patterns
	s.mask = if patterns ~= nil then fireMask(s, patterns) else 0
end

local function towerShapes(s: RaySample, _p: LaserParams)
	s.x = 0
	s.y = 0
	plain(s)
end

local LOOK = RoomNames.LaserLook
local SPECS: { [LaserLook]: LookSpec } = {
	[LOOK.NegativeSpace] = { field = negativeSpace, pulse = PULSE_KIND.None, masked = false, accent = ACCENT_USE.None },
	[LOOK.Curtain] = { field = curtain, pulse = PULSE_KIND.None, masked = false, accent = ACCENT_USE.None },
	[LOOK.Pendulum] = { field = pendulum, pulse = PULSE_KIND.None, masked = false, accent = ACCENT_USE.None },
	[LOOK.CounterSweep] = { field = counterSweep, pulse = PULSE_KIND.None, masked = false, accent = ACCENT_USE.Group },
	[LOOK.Lattice] = { field = lattice, pulse = PULSE_KIND.Alternate, masked = false, accent = ACCENT_USE.Group },
	[LOOK.Scissors] = { field = scissors, pulse = PULSE_KIND.None, masked = false, accent = ACCENT_USE.None },
	[LOOK.FragmentedChase] = {
		field = fragmentedChase,
		pulse = PULSE_KIND.Gate,
		masked = true,
		accent = ACCENT_USE.All,
	},
	[LOOK.ProgressiveStack] = {
		field = progressiveStack,
		pulse = PULSE_KIND.None,
		masked = true,
		accent = ACCENT_USE.None,
	},
	[LOOK.CollapseBloom] = { field = collapseBloom, pulse = PULSE_KIND.None, masked = false, accent = ACCENT_USE.None },
	[LOOK.Fan] = { field = fan, pulse = PULSE_KIND.Stab, masked = false, accent = ACCENT_USE.None },
	[LOOK.Tunnel] = { field = tunnel, pulse = PULSE_KIND.Heartbeat, masked = false, accent = ACCENT_USE.All },
	[LOOK.RhythmicGate] = { field = rhythmicGate, pulse = PULSE_KIND.Gate, masked = false, accent = ACCENT_USE.None },
	[LOOK.RoofSweep] = { field = roofSweep, pulse = PULSE_KIND.None, masked = false, accent = ACCENT_USE.None },
	[LOOK.RapidFire] = { field = rapidFire, pulse = PULSE_KIND.Rapid, masked = false, accent = ACCENT_USE.All },
	[LOOK.TowerShapes] = { field = towerShapes, pulse = PULSE_KIND.Refire, masked = false, accent = ACCENT_USE.All },
}
for _, spec in SPECS do
	table.freeze(spec)
end
table.freeze(SPECS)

function LaserLooks.spec(look: LaserLook): LookSpec?
	return SPECS[look]
end

return table.freeze(LaserLooks)
