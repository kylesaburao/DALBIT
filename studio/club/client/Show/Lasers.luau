--!strict
-- The laser generator (brief 41 item 19): a rig of projectors with any ray counts, the scene's laser row evaluated into
-- caller-owned LaserFrames each frame, the projector relationships, the active share, comfort and the flash onsets the
-- room's flash guard ranks (archive docs/08, 11 and 12). The looks' fields are LaserLooks'; this module owns
-- everything around them. b1's venue renderer maps a ray's x in [-1, 1] to its pan span and y in [0, 1] to its tilt
-- range, keeps its raycasts and minimum height, and never points down toward the crowd.
--
-- API:
--   Lasers.new(projectors: { Projector }) -> Outcome<LaserRig>: InvalidInput unless every id is unique, every
--     rayCount an integer >= 0, every coordinate in [0, 1] and every side -1 or +1. The rig orders its projectors by
--     coordinate then id, allocates one LaserFrame per projector, one LaserRay per ray, once, and takes each projector's
--     place in rapid_fire's chase once (LaserGroups.chaseRings);
--   Lasers.frames(rig) -> { LaserFrame }: the rig's frames, in its order (the same tables every frame);
--   Lasers.evaluate(rig, row, ctx, params, gate: RoomTypes.FlashGate?) -> boolean: fills every frame in place for this
--     frame and allocates nothing. false, with every frame dark and every ray invalid, on an invalid row, context or
--     params;
--   Lasers.onsets(row, params, startBeat, endBeat, beatTime, out, emitters?) -> number: appends to out, in time order, an
--     Onset for every intended flash onset of the row's look over the cue [startBeat, endBeat) and returns how many;
--     smooth looks append none, and an invalid row or params or an empty cue appends none (for a span's row, pass the
--     span's own beats); tower_shapes appends each shape's refire and its lasers' turns outside the cut. Each id is the
--     look and the onset's beat, so it is stable across seeks and rebuilds; priority is params.onsetPriority. Each onset
--     names emitters (the room passes every projector's id, so the guard limits each projector on its own; nil: the
--     family's shared schedule): pulses stay on the room's one schedule, and naming every projector never lets one
--     flash faster than the rate, though a chase's turn lights only some. It allocates its onsets.
-- Evaluation, a pure function of (row, ctx, params) and the gate's answers (seekable, no frame dependence):
--   - geometry phase (beat - cueStartBeat) / periodBeats; progress (beat - cueStartBeat) / (cueEndBeat - cueStartBeat)
--     clamped to [0, 1];
--   - relationships per projector: identical (the same field); mirrored (x negated on side -1); inverted (x negated
--     and, on side -1, a masked look's mask is 1 - mask and an alternating look's groups swap); counterphase (side -1
--     half a period later); independent (a keyed phase offset and leader per projector, and a per-projector chase
--     order, from KeyedRandom keyed by ctx.variation and the projector id); ring_chase (a projector's phase lags by its
--     coordinate, so one wave runs round the ring toward rising coordinate each period, whatever its side). Pulses stay
--     on the room's one schedule whatever the relationship, so onsets needs no rig;
--   - pulses: each look's PulseKind; a pulse whose onset is outside the cue, whose onset time the gate rejects, or any
--     pulse under reduced motion (Comfort.allowsPulse) holds at floor. evaluate asks gate about
--     songTime + (onsetBeat - beat) * beatSeconds: exact under the current tempo, and within one beat's tempo drift of
--     beatTime(onsetBeat) otherwise, which the gate's tolerance absorbs. A ray's intensity is its look's mask
--     times its level (peak for a steady look, floor + (peak - floor) * pulse for a pulsed one);
--   - comfort: motion is Comfort.motionScale (calmShare under reduced motion) on every motion term;
--   - the active share: floor(activeShare * total rays) rays may be lit, shared over the projectors by largest
--     remainder of rayCount * share (ties in rig order), and within a projector the evenly spaced representatives at a
--     keyed offset (ctx.variation), the same index set on every projector so mirror pairs survive. The rest are dark;
--     activeShare 0 is fully dark;
--   - a ray outside the domain (x outside [-1, 1] or y outside [0, 1], or not a number) is dark and valid = false,
--     never clamped;
--   - roles: base, accent where the look uses it, impact_white on an accepted stab; every ray accent under allAccent.
--     With params.accentRest: accent, and impact_white on an accepted stab or heartbeat, allAccent or not;
--   - a frame's brightness is the cue-edge fade: smooth5 of the beats from the nearer cue edge over fadeBeats, so a
--     cue fades in over its first fadeBeats and out over its last; its width is params.widths[look];
--   - rapid_fire, a row with a span (RoomTypes.LaserSpan) and params.patterns: one onset per step of stepBeats from the
--     anchor, inside the span. An accepted step's rays are on for fireDuty of it, at peak, and off (0, not floor) otherwise,
--     so a refused step stays dark; there is no cue-edge fade. Each groupBeats takes the next of fireGroups, from
--     span.firstGroup plus the variation's offset. A step on a whole hitEvery from the anchor is impact white. Under reduced motion: no onset
--     counts, restShare of the rays (with groups, LaserLooks' held group and beams) hold steady at peak in the accent on a
--     calm sweep. Its frames carry limited = true, as
--     its look keeps a projector with a group to LaserGroups' turns and beams (LaserLooks);
--   - tower_shapes, a row with a span and params.patterns: a shape holds stepBeats from the anchor and the next follows in
--     shapeOffsets, from span.firstShape; its refire, a flash onset, starts the span and each change inside it. One laser per tower has a turn:
--     counting span.sequenceBeats from the shape's refire, turn t lights the towerPlace t % the tower's lasers + 1, all
--     towers in step. That projector gets frame.shape (the rig's own record, written in place) and every other projector goes
--     dark. Each turn is a flash onset, but for those inside the cut, and a refused one keeps the turn before it, back to
--     the refire. The beams are off (level 0) for cutBeats before an accepted refire and white for whiteBeats after one; a
--     refused refire has no cut and no white. Under reduced motion: no onset, no cut and no white, place 1 of each tower stays
--     lit, level dims to calmDim calmFadeBeats either side of a change. The lit rays carry the level and role (impact white
--     on white, else accent) and frame.brightness is 1. Any other look leaves frame.shape nil.
-- The rig memoises the KeyedRandom values (the hashes of ctx.variation) and recomputes them when the variation or the
-- chase group size changes, so they are a pure function of the inputs and evaluation hashes no text per frame.
-- Pure: no Roblox API, no Kit, no venue names. ModuleScript at ReplicatedStorage.DalbitClub.Show.Lasers. Mirror of
-- studio/club/client/Show/Lasers.luau.
local Comfort = require("./Comfort")
local KeyedRandom = require("./KeyedRandom")
local LaserGroups = require("../LaserGroups")
local LaserLooks = require("./LaserLooks")
local Motion = require("./Motion")
local RoomMath = require("./RoomMath")
local RoomNames = require("./RoomNames")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type Projector = RoomTypes.Projector
type LaserFrame = RoomTypes.LaserFrame
type LaserRay = RoomTypes.LaserRay
type LaserRow = RoomTypes.LaserRow
type LaserParams = RoomTypes.LaserParams
type RoomContext = RoomTypes.RoomContext
type Onset = RoomTypes.Onset
type FlashGate = RoomTypes.FlashGate
type ColourRole = RoomTypes.ColourRole
type Relationship = RoomTypes.Relationship
type Outcome<T> = ShowTypes.Outcome<T>
type ComfortPolicy = ShowTypes.ComfortPolicy
type LookSpec = LaserLooks.LookSpec
type PulseKind = LaserLooks.PulseKind
type RaySample = LaserLooks.RaySample
type LaserSpan = RoomTypes.LaserSpan
type LaserShape = RoomTypes.LaserShape
type LaserPatternParams = RoomTypes.LaserPatternParams

-- the per-frame values every projector reads, filled in place
type FrameState = {
	rel: number,
	timePhase: number,
	progress: number,
	motion: number,
	fade: number,
	width: number,
	shape: number,
	accepted: boolean,
	step: number,
	hit: boolean,
	calm: boolean,
	fireGroup: RoomTypes.FireGroup,
}

export type LaserRig = {
	projectors: { Projector },
	frames: { LaserFrame },
	-- the shape records of the projectors with a tower, by rig index
	shapes: { [number]: LaserShape },
	-- how many lasers take turns on each tower, by its index
	towerLasers: { [number]: number },
	-- whether a projector has a turn (LaserGroups), when rapid_fire's look alone says which of its rays rest lit
	grouped: boolean,
	totalRays: number,
	litCounts: { number },
	extras: { boolean },
	phaseOffsets: { number },
	fireSeeds: { number },
	chaseRings: { number },
	swaps: { boolean },
	chaseOffsetsShared: { number },
	chaseStridesShared: { number },
	chaseOffsetsOwn: { number },
	chaseStridesOwn: { number },
	selectOffset: number,
	memoValid: boolean,
	memoVariation: number,
	memoGroupSize: number,
	policy: ComfortPolicy,
	sample: RaySample,
	state: FrameState,
}

local Lasers = {}

local ROLE = RoomNames.ColourRole
local REL = RoomNames.Relationship
local PULSE = LaserLooks.PulseKind
local ACCENT_USE = LaserLooks.AccentUse
local GROUP = LaserLooks.Group
local FIRE_GROUP = RoomNames.FireGroup

-- the purposes a keyed value is drawn for: one field each after the variation
local KEY = table.freeze({ Phase = "phase", Leader = "leader", Chase = "chase", Stride = "stride", Select = "select" })
-- an onset's id: the look, then its beat
local ONSET_ID = "%s:%.4f"

-- a projector's two banks
local SIDE_PLUS = 1
local SIDE_MINUS = -1
-- counterphase puts side -1 half a period later
local HALF_PERIOD = 0.5
-- a keyed unit below this swaps an independent projector's leading group
local LEADER_SHARE = 0.5
-- the alternating pulse lights group (step % ALTERNATE_GROUPS)
local ALTERNATE_GROUPS = 2
-- the normalized domain: x across the pan span, y up the tilt range
local X_MIN, X_MAX = -1, 1
local Y_MIN, Y_MAX = 0, 1
-- share * total rays is floored after this tolerance, so 0.29 * 100 lights 29 rays and not 28
local SHARE_EPSILON = 1e-9
local HALF_PI = math.pi / 2
-- 2^32: a keyed unit back to its hash
local MOD32 = 4294967296

local function finite(x: number): boolean
	return x == x and x > -math.huge and x < math.huge
end

local function isInteger(x: number): boolean
	return finite(x) and x == math.floor(x)
end

local function unitRange(x: number): boolean
	return x >= 0 and x <= 1 -- false for NaN
end

local VALID_RELATIONSHIP: { [Relationship]: boolean } = table.freeze({
	[REL.Identical] = true,
	[REL.Mirrored] = true,
	[REL.Inverted] = true,
	[REL.Counterphase] = true,
	[REL.Independent] = true,
	[REL.RingChase] = true,
})

local function invalid(): Outcome<LaserRig>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

local function validProjectors(projectors: { Projector }): boolean
	local seen: { [string]: boolean } = {}
	for _, p in projectors do
		local okSide = p.side == SIDE_PLUS or p.side == SIDE_MINUS
		if seen[p.id] ~= nil or not (isInteger(p.rayCount) and p.rayCount >= 0) or not unitRange(p.coordinate) then
			return false
		end
		if not okSide or not (p.tower == nil or (isInteger(p.tower) and p.tower >= 1)) then
			return false
		end
		local place = p.towerPlace
		if p.tower ~= nil and not (place ~= nil and isInteger(place) and place >= 1) then
			return false
		end
		seen[p.id] = true
	end
	return true
end

local function newSample(): RaySample
	return {
		index = 1,
		count = 1,
		u = 0,
		xk = 0,
		phase = 0,
		calmPhase = 0,
		progress = 0,
		motion = 1,
		step = 0,
		chaseOffset = 0,
		chaseStride = 1,
		swap = false,
		ring = 0,
		chaseRing = 0,
		seed = 0,
		fireGroup = FIRE_GROUP.Burst,
		calm = false,
		beat = 0,
		burst = false,
		laserGroup = LaserLooks.NO_GROUP,
		x = 0,
		y = 0,
		mask = 0,
		group = 0,
	}
end

local function newFrame(p: Projector): LaserFrame
	local rays: { LaserRay } = table.create(p.rayCount)
	for i = 1, p.rayCount do
		rays[i] = { x = 0, y = 0, intensity = 0, role = ROLE.Base, valid = false }
	end
	return { projectorId = p.id, rays = rays, width = 0, brightness = 0 }
end

-- each projector's place in rapid_fire's chase, by rig index
local function chaseRingsOf(ordered: { Projector }): { number }
	local members: { LaserGroups.ChaseMember } = table.create(#ordered)
	for j, p in ordered do
		members[j] = { coordinate = p.coordinate, group = p.group, pair = p.pair }
	end
	return LaserGroups.chaseRings(members)
end

function Lasers.new(projectors: { Projector }): Outcome<LaserRig>
	if not validProjectors(projectors) then
		return invalid()
	end
	local ordered = table.clone(projectors)
	table.sort(ordered, function(a: Projector, b: Projector): boolean
		if a.coordinate ~= b.coordinate then
			return a.coordinate < b.coordinate
		end
		return a.id < b.id
	end)
	local n = #ordered
	local frames: { LaserFrame } = table.create(n)
	local shapes: { [number]: LaserShape } = {}
	local towerLasers: { [number]: number } = {}
	local total = 0
	local grouped = false
	for j, p in ordered do
		frames[j] = newFrame(p)
		total += p.rayCount
		grouped = grouped or p.group ~= nil
		if p.tower ~= nil and p.towerPlace ~= nil then
			shapes[j] = { offset = 0, level = 0, white = false }
			towerLasers[p.tower] = math.max(towerLasers[p.tower] or 0, p.towerPlace)
		end
	end
	local rig: LaserRig = {
		projectors = ordered,
		frames = frames,
		shapes = shapes,
		towerLasers = towerLasers,
		grouped = grouped,
		totalRays = total,
		litCounts = table.create(n, 0),
		extras = table.create(n, false),
		phaseOffsets = table.create(n, 0),
		fireSeeds = table.create(n, 0),
		chaseRings = chaseRingsOf(ordered),
		swaps = table.create(n, false),
		chaseOffsetsShared = table.create(n, 0),
		chaseStridesShared = table.create(n, 1),
		chaseOffsetsOwn = table.create(n, 0),
		chaseStridesOwn = table.create(n, 1),
		selectOffset = 0,
		memoValid = false,
		memoVariation = 0,
		memoGroupSize = 0,
		policy = { flashMaxRate = 1, reduceMotion = false },
		sample = newSample(),
		state = {
			rel = 0,
			timePhase = 0,
			progress = 0,
			motion = 1,
			fade = 0,
			width = 0,
			shape = 0,
			accepted = false,
			step = 0,
			hit = false,
			calm = false,
			fireGroup = FIRE_GROUP.Burst,
		},
	}
	return { ok = true, value = rig }
end

function Lasers.frames(rig: LaserRig): { LaserFrame }
	return rig.frames
end

-- the look's spec when the row and params are valid for it, else nil
local function validLook(row: LaserRow, p: LaserParams): LookSpec?
	local spec = LaserLooks.spec(row.look)
	if spec == nil or VALID_RELATIONSHIP[row.relationship] ~= true then
		return nil
	end
	local period = row.periodBeats
	if not (finite(period) and period > 0 and unitRange(row.activeShare)) then
		return nil
	end
	local width = p.widths[row.look]
	local levels = unitRange(p.floor) and unitRange(p.peak) and p.floor <= p.peak
	local gates = finite(p.gateStepBeats) and p.gateStepBeats > 0 and p.gateWidthBeats > 0
	if not (levels and gates and p.gateWidthBeats <= p.gateStepBeats and finite(p.fadeBeats) and p.fadeBeats > 0) then
		return nil
	end
	local calm = p.calmShare > 0 and p.calmShare <= 1
	local chase = isInteger(p.chaseGroupSize) and p.chaseGroupSize >= 1
	if not (calm and chase and finite(p.stackEdge) and p.stackEdge > 0 and width ~= nil and finite(width)) then
		return nil
	end
	if not (width > 0 and finite(p.onsetPriority)) then
		return nil
	end
	if (spec.pulse == PULSE.Rapid or spec.pulse == PULSE.Refire) and (row.span == nil or p.patterns == nil) then
		return nil
	end
	if spec.pulse == PULSE.Stab then
		local okStab = p.stabAttackBeats > 0 and p.stabDecayBeats > 0
		if not (okStab and p.stabAttackBeats + p.stabDecayBeats <= period) then
			return nil
		end
	elseif spec.pulse == PULSE.Heartbeat then
		local spacing = p.heartbeatSpacingBeats
		if not (p.gateWidthBeats <= spacing and spacing + p.gateWidthBeats <= period) then
			return nil
		end
	end
	return spec
end

local function validContext(ctx: RoomContext): boolean
	local times = finite(ctx.songTime) and finite(ctx.beat) and finite(ctx.beatSeconds) and ctx.beatSeconds > 0
	local cue = finite(ctx.cueStartBeat) and finite(ctx.cueEndBeat) and ctx.cueEndBeat > ctx.cueStartBeat
	return times and cue and isInteger(ctx.variation)
end

local function darkAll(rig: LaserRig)
	for _, frame in rig.frames do
		frame.brightness = 0
		frame.shape = nil
		frame.limited = nil
		for _, ray in frame.rays do
			ray.intensity = 0
			ray.valid = false
			ray.role = ROLE.Base
		end
	end
end

local function gcd(a: number, b: number): number
	local x, y = a, b
	while y ~= 0 do
		x, y = y, x % y
	end
	return x
end

-- a stride coprime with groups, picked by a keyed unit, so the chase visits every group once per cycle
local function pickStride(groups: number, unit: number): number
	if groups <= ALTERNATE_GROUPS then
		return 1
	end
	local count = 0
	for s = 1, groups - 1 do
		if gcd(s, groups) == 1 then
			count += 1
		end
	end
	local target = math.floor(unit * count)
	for s = 1, groups - 1 do
		if gcd(s, groups) == 1 then
			if target == 0 then
				return s
			end
			target -= 1
		end
	end
	return 1
end

local function refreshMemo(rig: LaserRig, variation: number, groupSize: number)
	if rig.memoValid and rig.memoVariation == variation and rig.memoGroupSize == groupSize then
		return
	end
	local base = KeyedRandom.extend(KeyedRandom.EMPTY, KeyedRandom.fromInt(variation))
	local phase = KeyedRandom.extend(base, KEY.Phase)
	local leader = KeyedRandom.extend(base, KEY.Leader)
	local chase = KeyedRandom.extend(base, KEY.Chase)
	local stride = KeyedRandom.extend(base, KEY.Stride)
	rig.selectOffset = KeyedRandom.toUnit(KeyedRandom.extend(base, KEY.Select))
	for j, p in rig.projectors do
		local groups = LaserLooks.chaseGroups(p.rayCount, groupSize)
		rig.phaseOffsets[j] = KeyedRandom.toUnit(KeyedRandom.extend(phase, p.id))
		local drawKey = if p.pair ~= nil then p.pair else p.id
		rig.fireSeeds[j] = KeyedRandom.toUnit(KeyedRandom.extend(phase, drawKey)) * MOD32
		rig.swaps[j] = KeyedRandom.toUnit(KeyedRandom.extend(leader, p.id)) < LEADER_SHARE
		rig.chaseOffsetsShared[j] = math.floor(KeyedRandom.toUnit(chase) * groups)
		rig.chaseStridesShared[j] = pickStride(groups, KeyedRandom.toUnit(stride))
		rig.chaseOffsetsOwn[j] = math.floor(KeyedRandom.toUnit(KeyedRandom.extend(chase, p.id)) * groups)
		rig.chaseStridesOwn[j] = pickStride(groups, KeyedRandom.toUnit(KeyedRandom.extend(stride, p.id)))
	end
	rig.memoValid = true
	rig.memoVariation = variation
	rig.memoGroupSize = groupSize
end

-- floor(share * total) lit rays over the projectors: each its floor of rayCount * share, then one more each to the
-- largest remainders (ties in rig order) until the total is reached
local function distributeShare(rig: LaserRig, share: number)
	local target = math.floor(share * rig.totalRays + SHARE_EPSILON)
	local given = 0
	for j, p in rig.projectors do
		local count = math.floor(p.rayCount * share + SHARE_EPSILON)
		rig.litCounts[j] = count
		rig.extras[j] = false
		given += count
	end
	for _ = given + 1, target do
		local best, bestRemainder = 0, -1
		for j, p in rig.projectors do
			local remainder = p.rayCount * share - rig.litCounts[j]
			if not rig.extras[j] and rig.litCounts[j] < p.rayCount and remainder > bestRemainder then
				best, bestRemainder = j, remainder
			end
		end
		if best == 0 then
			return
		end
		rig.litCounts[best] += 1
		rig.extras[best] = true
	end
end

-- whether ray i0 (0-based) of total is one of lit evenly spaced representatives at offset in [0, 1)
local function isRepresentative(i0: number, total: number, lit: number, offset: number): boolean
	if lit >= total then
		return true
	end
	if lit <= 0 then
		return false
	end
	local a = i0 * lit / total - offset
	local b = (i0 + 1) * lit / total - offset
	return math.ceil(b) - math.ceil(a) >= 1
end

local function sin2(x: number): number
	local s = math.sin(x)
	return s * s
end

-- the current pulse: its shape in [0, 1] and its onset, in beats from the cue start
local function currentPulse(kind: PulseKind, rel: number, period: number, p: LaserParams): (number, number)
	if kind == PULSE.Gate or kind == PULSE.Alternate then
		local onset = math.floor(rel / p.gateStepBeats) * p.gateStepBeats
		local x = rel - onset
		return if x < p.gateWidthBeats then sin2(math.pi * x / p.gateWidthBeats) else 0, onset
	elseif kind == PULSE.Stab then
		local onset = math.floor(rel / period) * period
		local x = rel - onset
		if x < p.stabAttackBeats then
			return sin2(HALF_PI * x / p.stabAttackBeats), onset
		end
		x -= p.stabAttackBeats
		return if x < p.stabDecayBeats then 1 - sin2(HALF_PI * x / p.stabDecayBeats) else 0, onset
	elseif kind == PULSE.Heartbeat then
		local onset = math.floor(rel / period) * period
		if rel - onset >= p.heartbeatSpacingBeats then
			onset += p.heartbeatSpacingBeats
		end
		local x = rel - onset
		return if x < p.gateWidthBeats then sin2(math.pi * x / p.gateWidthBeats) else 0, onset
	end
	return 0, rel
end

local function fillState(
	rig: LaserRig,
	spec: LookSpec,
	row: LaserRow,
	ctx: RoomContext,
	p: LaserParams,
	gate: FlashGate?
)
	local st = rig.state
	local span = ctx.cueEndBeat - ctx.cueStartBeat
	st.rel = ctx.beat - ctx.cueStartBeat
	st.timePhase = st.rel / row.periodBeats
	st.progress = math.clamp(st.rel / span, 0, 1)
	rig.policy.reduceMotion = ctx.reduceMotion
	rig.policy.flashMaxRate = ctx.flashMaxRate
	st.motion = Comfort.motionScale(rig.policy, p.calmShare)
	st.fade = Motion.smooth5(math.min(st.rel, ctx.cueEndBeat - ctx.beat) / p.fadeBeats)
	st.width = p.widths[row.look]
	st.step = math.floor(st.rel / p.gateStepBeats)
	if spec.pulse == PULSE.Rapid or spec.pulse == PULSE.Refire then
		-- their pulses and fade are their own (fillFire, fillShapes)
		st.shape, st.accepted = 0, false
		return
	end
	local shape, onset = currentPulse(spec.pulse, st.rel, row.periodBeats, p)
	local accepted = shape > 0 and onset >= 0 and onset < span and Comfort.allowsPulse(rig.policy)
	if accepted and gate ~= nil then
		accepted = gate(ctx.songTime + (ctx.cueStartBeat + onset - ctx.beat) * ctx.beatSeconds)
	end
	st.shape = shape
	st.accepted = accepted
end

-- the sample's relationship inputs for projector j
local function relate(rig: LaserRig, j: number, relationship: Relationship)
	local s = rig.sample
	local st = rig.state
	local side = rig.projectors[j].side
	local offset = 0
	local own = relationship == REL.Independent
	if relationship == REL.Counterphase and side == SIDE_MINUS then
		offset = HALF_PERIOD
	elseif own then
		offset = rig.phaseOffsets[j]
	elseif relationship == REL.RingChase then
		offset = -rig.projectors[j].coordinate
	end
	s.phase = st.timePhase + offset
	s.calmPhase = st.motion * st.timePhase + offset
	s.progress = st.progress
	s.motion = st.motion
	s.step = st.step
	s.swap = own and rig.swaps[j]
	s.ring = rig.projectors[j].coordinate
	s.chaseRing = rig.chaseRings[j]
	s.seed = rig.fireSeeds[j]
	s.fireGroup = st.fireGroup
	s.calm = st.calm
	s.chaseOffset = if own then rig.chaseOffsetsOwn[j] else rig.chaseOffsetsShared[j]
	s.chaseStride = if own then rig.chaseStridesOwn[j] else rig.chaseStridesShared[j]
end

local function rayLevel(spec: LookSpec, st: FrameState, group: number, p: LaserParams): number
	if spec.pulse == PULSE.None then
		return p.peak
	elseif spec.pulse == PULSE.Rapid then
		return if st.calm or (st.accepted and st.shape > 0) then p.peak else 0
	end
	local joins = spec.pulse ~= PULSE.Alternate or st.step % ALTERNATE_GROUPS == group
	if st.accepted and joins then
		return p.floor + (p.peak - p.floor) * st.shape
	end
	return p.floor
end

local function rayRole(
	spec: LookSpec,
	st: FrameState,
	group: number,
	allAccent: boolean,
	accentRest: boolean
): ColourRole
	if spec.pulse == PULSE.Rapid and st.accepted and st.hit then
		return ROLE.ImpactWhite
	end
	if accentRest then
		local hit = st.accepted and (spec.pulse == PULSE.Stab or spec.pulse == PULSE.Heartbeat)
		return if hit then ROLE.ImpactWhite else ROLE.Accent
	end
	if allAccent or spec.accent == ACCENT_USE.All or (spec.accent == ACCENT_USE.Group and group == GROUP.B) then
		return ROLE.Accent
	end
	if spec.pulse == PULSE.Stab and st.accepted then
		return ROLE.ImpactWhite
	end
	return ROLE.Base
end

local function fillProjector(rig: LaserRig, j: number, spec: LookSpec, row: LaserRow, ctx: RoomContext, p: LaserParams)
	local frame = rig.frames[j]
	local st = rig.state
	local s = rig.sample
	local count = #frame.rays
	frame.brightness = st.fade
	frame.width = st.width
	frame.shape = nil
	frame.limited = if spec.pulse == PULSE.Rapid then true else nil
	if count == 0 then
		return
	end
	relate(rig, j, row.relationship)
	local laserGroup = rig.projectors[j].group
	s.beat, s.burst = ctx.beat, ctx.allAccent
	s.laserGroup = if laserGroup ~= nil then laserGroup else LaserLooks.NO_GROUP
	local minus = rig.projectors[j].side == SIDE_MINUS
	local negate = minus and (row.relationship == REL.Mirrored or row.relationship == REL.Inverted)
	local invert = minus and row.relationship == REL.Inverted
	local lit = rig.litCounts[j]
	for i, ray in frame.rays do
		s.index = i
		s.count = count
		s.u = RoomMath.fanCoordinate(i, count)
		s.xk = 2 * s.u - 1
		spec.field(s, p)
		local x = if negate then -s.x else s.x
		local mask, group = s.mask, s.group
		if invert and spec.masked then
			mask = 1 - mask
		end
		if invert and spec.pulse == PULSE.Alternate then
			group = GROUP.A + GROUP.B - group
		end
		local inside = x >= X_MIN and x <= X_MAX and s.y >= Y_MIN and s.y <= Y_MAX
		local chosen = isRepresentative(i - 1, count, lit, rig.selectOffset)
		ray.x = x
		ray.y = s.y
		ray.valid = inside
		ray.intensity = if inside and chosen then mask * rayLevel(spec, st, group, p) else 0
		ray.role = rayRole(spec, st, group, ctx.allAccent, p.accentRest == true)
	end
end

-- this frame's rapid_fire step, whether it fires, and its group; the fans' fade stays full, as a step is a cut
local function fillFire(rig: LaserRig, span: LaserSpan, pat: LaserPatternParams, ctx: RoomContext, gate: FlashGate?)
	local st = rig.state
	local from = ctx.beat - span.anchorBeat
	local step = math.floor(from / span.stepBeats)
	local onset = span.anchorBeat + step * span.stepBeats
	st.step = step
	st.fade = 1
	st.calm = not Comfort.allowsPulse(rig.policy)
	st.hit = (onset - span.anchorBeat) % pat.hitEvery == 0
	st.shape = if ctx.beat - onset < span.stepBeats * pat.fireDuty then 1 else 0
	local accepted = onset >= span.startBeat and onset < span.endBeat and not st.calm
	if accepted and gate ~= nil then
		accepted = gate(ctx.songTime + (onset - ctx.beat) * ctx.beatSeconds)
	end
	st.accepted = accepted
	local groups = pat.fireGroups
	local turn = math.floor(from / span.groupBeats) + span.firstGroup + math.floor(rig.selectOffset * #groups)
	st.fireGroup = groups[turn % #groups + 1]
end

-- the beats from a beat to the nearest shape change strictly inside the span, infinite with none
local function beatsToChange(span: LaserSpan, n: number, beat: number): number
	local before = span.anchorBeat + n * span.stepBeats
	local after = before + span.stepBeats
	local a = if before > span.startBeat then beat - before else math.huge
	local b = if after < span.endBeat then after - beat else math.huge
	return math.min(a, b)
end

-- shape n's refire beat
local function refireOf(span: LaserSpan, n: number): number
	return math.max(span.startBeat, span.anchorBeat + n * span.stepBeats)
end

-- whether a beat falls in the cut before shape n's end, where a next refire inside the span would turn the beams off
local function inCut(span: LaserSpan, pat: LaserPatternParams, n: number, beat: number): boolean
	local nextOnset = span.anchorBeat + (n + 1) * span.stepBeats
	return nextOnset - beat <= pat.cutBeats and nextOnset < span.endBeat
end

-- this frame's turn in shape n: the last whose onset the gate accepts, back to the refire's
local function litTurn(span: LaserSpan, pat: LaserPatternParams, n: number, ctx: RoomContext, gate: FlashGate?): number
	local refire = refireOf(span, n)
	local turn = math.floor((ctx.beat - refire) / span.sequenceBeats)
	if gate == nil then
		return math.max(turn, 0)
	end
	for t = turn, 1, -1 do
		local onset = refire + t * span.sequenceBeats
		if not inCut(span, pat, n, onset) and gate(ctx.songTime + (onset - ctx.beat) * ctx.beatSeconds) then
			return t
		end
	end
	return 0
end

-- this frame's tower shape level and white: a cut before an accepted refire and white after one, or reduced motion's dim
local function shapeLevel(
	span: LaserSpan,
	pat: LaserPatternParams,
	n: number,
	calm: boolean,
	ctx: RoomContext,
	gate: FlashGate?
): (number, boolean)
	local beat = ctx.beat
	if calm then
		local d = beatsToChange(span, n, beat)
		if d < pat.calmFadeBeats then
			return pat.calmDim + (1 - pat.calmDim) * Motion.smooth5(d / pat.calmFadeBeats), false
		end
		return 1, false
	end
	local nextOnset = span.anchorBeat + (n + 1) * span.stepBeats
	local onset = refireOf(span, n)
	if inCut(span, pat, n, beat) then
		local fires = gate == nil or gate(ctx.songTime + (nextOnset - beat) * ctx.beatSeconds)
		return if fires then 0 else 1, false
	elseif beat - onset < pat.whiteBeats then
		return 1, gate == nil or gate(ctx.songTime + (onset - beat) * ctx.beatSeconds)
	end
	return 1, false
end

local function fillShapes(rig: LaserRig, span: LaserSpan, pat: LaserPatternParams, ctx: RoomContext, gate: FlashGate?)
	local st = rig.state
	local n = math.floor((ctx.beat - span.anchorBeat) / span.stepBeats)
	local offset = pat.shapeOffsets[(span.firstShape + n) % #pat.shapeOffsets + 1]
	local calm = not Comfort.allowsPulse(rig.policy)
	local level, white = shapeLevel(span, pat, n, calm, ctx, gate)
	local turn = if calm then 0 else litTurn(span, pat, n, ctx, gate)
	local role: ColourRole = if white then ROLE.ImpactWhite else ROLE.Accent
	for j, frame in rig.frames do
		local shape: LaserShape? = rig.shapes[j]
		local p = rig.projectors[j]
		local place, tower = p.towerPlace, p.tower
		if place ~= nil and tower ~= nil and (place - 1) ~= turn % rig.towerLasers[tower] then
			shape = nil
		end
		frame.shape = shape
		frame.limited = nil
		frame.width = st.width
		frame.brightness = if shape ~= nil then 1 else 0
		for _, ray in frame.rays do
			ray.x, ray.y = 0, 0
			ray.valid = shape ~= nil
			ray.intensity = if shape ~= nil then level else 0
			ray.role = role
		end
		if shape ~= nil then
			shape.offset, shape.level, shape.white = offset, level, white
		end
	end
end

function Lasers.evaluate(rig: LaserRig, row: LaserRow, ctx: RoomContext, params: LaserParams, gate: FlashGate?): boolean
	local spec = validLook(row, params)
	if spec == nil or not validContext(ctx) then
		darkAll(rig)
		return false
	end
	refreshMemo(rig, ctx.variation, params.chaseGroupSize)
	fillState(rig, spec, row, ctx, params, gate)
	local span, pat = row.span, params.patterns
	local share = row.activeShare
	if span ~= nil and pat ~= nil then
		if spec.pulse == PULSE.Refire then
			fillShapes(rig, span, pat, ctx, gate)
			return true
		end
		fillFire(rig, span, pat, ctx, gate)
		share = if rig.state.calm and not rig.grouped then span.restShare else share
	end
	distributeShare(rig, share)
	for j = 1, #rig.frames do
		fillProjector(rig, j, spec, row, ctx, params)
	end
	return true
end

local function appendOnset(
	out: { Onset },
	look: string,
	beat: number,
	beatTime: (beat: number) -> number,
	p: LaserParams
)
	table.insert(out, { id = string.format(ONSET_ID, look, beat), time = beatTime(beat), priority = p.onsetPriority })
end

-- every shape's refire and its turns outside the cut, in time order, over the span within [startBeat, endBeat)
local function appendShapeOnsets(
	row: LaserRow,
	span: LaserSpan,
	params: LaserParams,
	pat: LaserPatternParams,
	startBeat: number,
	endBeat: number,
	beatTime: (beat: number) -> number,
	out: { Onset }
)
	local n = math.floor((startBeat - span.anchorBeat) / span.stepBeats)
	local refire = refireOf(span, n)
	while refire < endBeat do
		local nextRefire = span.anchorBeat + (n + 1) * span.stepBeats
		local onset = refire
		while onset < nextRefire and onset < endBeat and (onset == refire or not inCut(span, pat, n, onset)) do
			appendOnset(out, row.look, onset, beatTime, params)
			onset += span.sequenceBeats
		end
		n += 1
		refire = nextRefire
	end
end

-- the row's onsets over the cue, appended to out (Lasers.onsets without the emitters)
local function appendOnsets(
	row: LaserRow,
	params: LaserParams,
	startBeat: number,
	endBeat: number,
	beatTime: (beat: number) -> number,
	out: { Onset }
): number
	local spec = validLook(row, params)
	if spec == nil or not (finite(startBeat) and finite(endBeat) and endBeat > startBeat) then
		return 0
	end
	local kind = spec.pulse
	if kind == PULSE.None then
		return 0
	end
	local span = row.span
	if span ~= nil then
		local before = #out
		local pat = params.patterns
		if kind == PULSE.Refire and pat ~= nil then
			appendShapeOnsets(row, span, params, pat, startBeat, endBeat, beatTime, out)
			return #out - before
		end
		local k = math.ceil((startBeat - span.anchorBeat) / span.stepBeats)
		while span.anchorBeat + k * span.stepBeats < endBeat do
			appendOnset(out, row.look, span.anchorBeat + k * span.stepBeats, beatTime, params)
			k += 1
		end
		return #out - before
	end
	local every = row.periodBeats
	if kind == PULSE.Gate or kind == PULSE.Alternate then
		every = params.gateStepBeats
	end
	local before = #out
	local n = 0
	while startBeat + n * every < endBeat do
		local beat = startBeat + n * every
		appendOnset(out, row.look, beat, beatTime, params)
		local second = beat + params.heartbeatSpacingBeats
		if kind == PULSE.Heartbeat and second < endBeat then
			appendOnset(out, row.look, second, beatTime, params)
		end
		n += 1
	end
	return #out - before
end

function Lasers.onsets(
	row: LaserRow,
	params: LaserParams,
	startBeat: number,
	endBeat: number,
	beatTime: (beat: number) -> number,
	out: { Onset },
	emitters: { string }?
): number
	local before = #out
	local count = appendOnsets(row, params, startBeat, endBeat, beatTime, out)
	if emitters ~= nil then
		for k = before + 1, #out do
			out[k].emitters = emitters
		end
	end
	return count
end

return table.freeze(Lasers)
