--!strict
-- The architecture fields (brief 41 item 19): every halo, corona, LED wall, glass line, door leak and dance-floor tile
-- the sixteen scenes light, as sampled ring and path fields (archive docs/09 "Generalize rings into sampled fields"),
-- plus the wash's colour role and the strobes' pulse on the same clock. A venue declares each run of lights as an
-- ArchDomain (a halo ring, the corona, an LED wall's strip, the glass lines, the door leak and the dance tiles are all
-- rings or paths: there is no separate API for any of them), and the renderer turns each sample's level and accent
-- share into its own properties.
--
-- API:
--   new(domains: { ArchDomain }) -> Outcome<ArchRig>: checks the domains (unique ids, a known topology, sampleCount an
--     integer >= 1, origin in [0, 1), direction -1 or +1, radius in [0, 1]; InvalidInput otherwise), lays out each
--     sample's u (a ring's origin + direction * (i - 1) / n mod 1, a path's RoomMath.fanCoordinate: (i - 1) / (n - 1),
--     0.5 for one sample) and allocates every frame. Domains rank by radius (ties by declaration order); odd ranks
--     turn with counter_rotation's phase and even ranks against it;
--   checkParams(params: ArchParams) -> Outcome<ArchParams>: InvalidInput when a param is out of its range
--     (RoomTypes.ArchParams). The adapter checks its params once; evaluate, wash, strobe and onsets take checked params;
--   frames(rig) -> { ArchFrame }: the rig's frames, one per domain in declaration order; the same tables every frame;
--   evaluate(rig, row: ArchRow, ctx: RoomContext, params, gate: FlashGate?) -> boolean: fills every frame's levels and
--     accentShares for ctx.beat. False (frames at 0) for a row with an unknown field, a periodBeats not finite and
--     positive or an intensity outside [0, 1]; the caller warns;
--   wash(row, ctx, params, out: WashSample) -> boolean: the wash's role and mix (below); false for an invalid row;
--   strobe(row, ctx, params, gate: FlashGate?) -> number: the strobes' strength this frame (below);
--   onsets(row, params, startBeat, endBeat, beatTime: (beat: number) -> number, out: { Onset }, emitters: { string }?)
--     -> number: appends the field's intended flash onsets in [startBeat, endBeat), the cue's own start and end beats,
--     and returns how many. Ids are the field and the onset beat (ONSET_ID), so the same cue gives the same ids;
--     priority is the row's intensity. Onsets are concentric_impact's impacts, alternate's bank switches when
--     params.alternateFlashes, and clockwork's steps when params.strobe and params.clockworkStrobe. Each onset names
--     emitters (the room passes every domain's id: every domain flashes on each of these, alternate one bank of its
--     own samples, so the guard limits each domain on its own; nil: the family's shared schedule). The strobes flash on
--     the same accepted onsets (strobe below), so they keep each domain's rate;
--   gate: a RoomTypes.FlashGate, (time: number) -> boolean, whether the room's flash guard accepted the
--     onset at that song time (FlashGuard.gate). evaluate and strobe ask it about the onset beat's time
--     ctx.songTime + (beat - ctx.beat) * ctx.beatSeconds, linear in the frame's local beat period: exact under the
--     current tempo, and within one beat's tempo drift of beatTime(beat) otherwise, which the guard's tolerance
--     absorbs. A nil gate accepts every onset.
--
-- Levels: a sample's level is floor + (intensity - floor) * shape * ramp, with floor = min(params.floor,
-- row.intensity), the look's shape in [0, 1] (ArchLooks) and ramp the cue-edge fade, smooth5 of the beats to the
-- nearer cue edge over params.fadeBeats, 0 outside the cue. So every level is in [floor, row.intensity]. Phases run
-- from the cue's start (the section anchor), times Comfort's motion scale (params.calmShare under reduced motion), and
-- ctx.variation offsets every lobe's place. concentric_impact skips the entry ramp: its first impact is the cue's
-- start. Impact looks (concentric_impact, alternate) hold at the floor under reduced motion and for an onset the gate
-- rejects; alternate is gated only when its switches are flashes.
-- Accent shares: params.accentShare * shape, so the floor shows base; concentric_impact shows impact white at its peak,
-- accentShare * (1 - shape). Under ctx.allAccent every sample's share is 1. The accent itself is ctx.accent, never
-- chosen here.
-- Wash: phrase-level with no beat terms, so it holds within a phrase. Accent when ctx.allAccent; Ambient when the row's
-- intensity is at or below params.floor; Accent when ctx.energy >= params.washAccentEnergy; Base otherwise. Its mix is
-- the row's intensity.
-- Strobe: row.intensity for params.strobeBeats after each of the field's accepted onsets inside the cue (the onsets
-- list's: impacts, alternate's switches when they flash, clockwork's steps when allowed), when params.strobe; else 0,
-- and always 0 under reduced motion.
-- Allocation: new and checkParams allocate; evaluate, wash and strobe allocate nothing, except that broken_orbit and
-- falling_embers build one keyed slot text (KeyedRandom.fromInt) when their slot changes (once per gapEvery or
-- emberEvery beats, not per frame); onsets allocates its records. The rig's slot memo is a cache of a pure function of
-- the beat, so evaluation stays seekable.
-- Pure: no Roblox API, no Kit, no venue names. Requires RoomNames, RoomTypes, ShowNames, ShowTypes, RoomMath,
-- KeyedRandom, Comfort, Motion and ArchLooks. ModuleScript at ReplicatedStorage.DalbitClub.Show.ArchFields. Mirror of
-- studio/club/client/Show/ArchFields.luau.
local ArchLooks = require("./ArchLooks")
local Comfort = require("./Comfort")
local KeyedRandom = require("./KeyedRandom")
local Motion = require("./Motion")
local RoomMath = require("./RoomMath")
local RoomNames = require("./RoomNames")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type ArchDomain = RoomTypes.ArchDomain
type ArchFrame = RoomTypes.ArchFrame
type ArchParams = RoomTypes.ArchParams
type ArchRow = RoomTypes.ArchRow
type RoomContext = RoomTypes.RoomContext
type WashSample = RoomTypes.WashSample
type Onset = RoomTypes.Onset
type Outcome<T> = ShowTypes.Outcome<T>
type DomainSlot = ArchLooks.DomainSlot
type DomainTopology = RoomTypes.DomainTopology
type FieldState = ArchLooks.FieldState

type FlashGate = RoomTypes.FlashGate

-- a rig: its domain layouts, their frames, the frame's shared state and the keyed slot memos (the slot index each
-- text was built for)
export type ArchRig = {
	slots: { DomainSlot },
	frames: { ArchFrame },
	state: FieldState,
	gapMemo: number,
	emberMemo: number,
}

local ArchFields = {}

local FIELD = RoomNames.ArchField
local ROLE = RoomNames.ColourRole
local TOPOLOGY = RoomNames.DomainTopology
local REASON = ShowNames.Reason
local NO_IMPACT = ArchLooks.NO_IMPACT
-- no slot text built yet: below every slot index
local NO_SLOT = -math.huge
-- an onset's id: the field and its beat
local ONSET_ID = "%s@%.6f"
-- a sense: counter_rotation's odd radius ranks turn with the phase, even ones against it
local SENSES = 2

local function finite(x: number): boolean
	return x == x and x < math.huge and x > -math.huge
end

local function isInteger(x: number): boolean
	return finite(x) and x == math.floor(x)
end

local function unit(x: number): boolean
	return x >= 0 and x <= 1 -- false for NaN
end

local function positive(x: number): boolean
	return x > 0 and x < math.huge
end

local function validDomain(domain: ArchDomain): boolean
	local topology = domain.topology
	return (topology == TOPOLOGY.Ring or topology == TOPOLOGY.Path)
		and isInteger(domain.sampleCount)
		and domain.sampleCount >= 1
		and domain.origin >= 0
		and domain.origin < 1
		and (domain.direction == 1 or domain.direction == -1)
		and unit(domain.radius)
end

local function layout(domain: ArchDomain, rank: number, ownRank: number): (DomainSlot, ArchFrame)
	local n = domain.sampleCount
	local isRing = domain.topology == TOPOLOGY.Ring
	local u, along, hashes, levels, shares = {}, {}, {}, {}, {}
	local idHash = KeyedRandom.extend(KeyedRandom.EMPTY, domain.id)
	for i = 1, n do
		if isRing then
			along[i] = (i - 1) / n
			u[i] = (domain.origin + domain.direction * along[i]) % 1
		else
			along[i] = RoomMath.fanCoordinate(i, n)
			u[i] = along[i]
		end
		hashes[i] = KeyedRandom.extend(idHash, KeyedRandom.fromInt(i))
		levels[i] = 0
		shares[i] = 0
	end
	local sense = 1
	if ownRank % SENSES == 0 then
		sense = -1
	end
	local slot: DomainSlot = {
		id = domain.id,
		topology = domain.topology,
		isRing = isRing,
		count = n,
		radius = domain.radius,
		rank = rank,
		sense = sense,
		u = u,
		along = along,
		hashes = hashes,
	}
	return slot, { domainId = domain.id, levels = levels, accentShares = shares }
end

local function newState(domainCount: number): FieldState
	return {
		beat = 0,
		sinceCue = 0,
		cueBeats = 0,
		progress = 0,
		period = 1,
		motion = 1,
		phase = 0,
		offset = 0,
		allowImpact = true,
		domainCount = domainCount,
		impactInterval = 1,
		impactIndex = NO_IMPACT,
		impactGate = true,
		impactGatePrev = true,
		alternateIndex = 0,
		alternateGate = true,
		gapText = "",
		emberText = "",
		emberPrevText = "",
		emberIndex = NO_IMPACT,
		holdPhase = 0,
		lockPhase = 0,
	}
end

-- each domain's rank by radius among the domains that pass keep (all when nil), ties by declaration order
local function ranks(domains: { ArchDomain }, keep: DomainTopology?): { number }
	local order = {}
	for i, domain in domains do
		if keep == nil or domain.topology == keep then
			table.insert(order, i)
		end
	end
	table.sort(order, function(a: number, b: number): boolean
		local ra, rb = domains[a].radius, domains[b].radius
		if ra ~= rb then
			return ra < rb
		end
		return a < b
	end)
	local rank = {}
	for r, i in order do
		rank[i] = r
	end
	return rank
end

function ArchFields.new(domains: { ArchDomain }): Outcome<ArchRig>
	local seen: { [string]: boolean } = {}
	for _, domain in domains do
		if seen[domain.id] ~= nil or not validDomain(domain) then
			return { ok = false, reason = REASON.InvalidInput }
		end
		seen[domain.id] = true
	end
	local rank = ranks(domains, nil)
	local ringRank, pathRank = ranks(domains, TOPOLOGY.Ring), ranks(domains, TOPOLOGY.Path)
	local slots, frames = {}, {}
	for i, domain in domains do
		local own = if domain.topology == TOPOLOGY.Ring then ringRank[i] else pathRank[i]
		slots[i], frames[i] = layout(domain, rank[i], own)
	end
	local rig: ArchRig =
		{ slots = slots, frames = frames, state = newState(#domains), gapMemo = NO_SLOT, emberMemo = NO_SLOT }
	return { ok = true, value = rig }
end

-- the shares and levels: every one in [0, 1]
local function validShares(p: ArchParams): boolean
	return unit(p.floor)
		and unit(p.accentShare)
		and unit(p.driftContrast)
		and unit(p.gapShare)
		and unit(p.sparkleDensity)
		and unit(p.emberStagger)
		and p.calmShare > 0
		and p.calmShare <= 1
		and p.clockworkGlide > 0
		and p.clockworkGlide <= 1
		and finite(p.washAccentEnergy)
end

-- the widths, lengths and counts
local function validSizes(p: ArchParams): boolean
	return positive(p.strobeBeats)
		and positive(p.lobeWidth)
		and positive(p.cometTrail)
		and positive(p.driftWidth)
		and positive(p.auroraWidth)
		and positive(p.barfillEdge)
		and positive(p.eclipseWidth)
		and positive(p.rippleWidth)
		and positive(p.rippleSpeed)
		and isInteger(p.auroraLobes)
		and p.auroraLobes >= 1
		and isInteger(p.clockworkSteps)
		and p.clockworkSteps >= 1
		and finite(p.auroraSpread)
		and finite(p.eclipseDrift)
end

-- the timings, in beats
local function validTimings(p: ArchParams): boolean
	return p.fadeBeats >= 0
		and finite(p.fadeBeats)
		and positive(p.alternateEvery)
		and p.alternateWidth > 0
		and p.alternateWidth <= p.alternateEvery
		and positive(p.gapEvery)
		and positive(p.impactPeriods)
		and finite(p.impactDelay)
		and positive(p.impactDecay)
		and positive(p.emberEvery)
		and positive(p.emberAttack)
		and positive(p.emberDecay)
		and p.holdAnchor >= 0
		and finite(p.holdAnchor)
		and p.holdBeats >= 0
		and finite(p.holdBeats)
		and (p.lockPhase == nil or finite(p.lockPhase))
end

function ArchFields.checkParams(params: ArchParams): Outcome<ArchParams>
	if not (validShares(params) and validSizes(params) and validTimings(params)) then
		return { ok = false, reason = REASON.InvalidInput }
	end
	return { ok = true, value = params }
end

function ArchFields.frames(rig: ArchRig): { ArchFrame }
	return rig.frames
end

local function validRow(row: ArchRow): boolean
	return ArchLooks.Looks[row.field] ~= nil and positive(row.periodBeats) and unit(row.intensity)
end

-- the song time of an onset beat, linear in the frame's local beat period
local function onsetTime(ctx: RoomContext, beat: number): number
	return ctx.songTime + (beat - ctx.beat) * ctx.beatSeconds
end

-- whether the guard accepted the onset at beat; an onset at or past the cue's end isn't the cue's, so it never fires
local function accepts(gate: FlashGate?, ctx: RoomContext, beat: number): boolean
	if beat >= ctx.cueEndBeat then
		return false
	elseif gate == nil then
		return true
	end
	return gate(onsetTime(ctx, beat))
end

-- the beats between the field's flash onsets, or nil when it has none
local function flashEvery(row: ArchRow, params: ArchParams): number?
	if row.field == FIELD.ConcentricImpact then
		return row.periodBeats * params.impactPeriods
	elseif row.field == FIELD.Alternate and params.alternateFlashes then
		return params.alternateEvery
	elseif row.field == FIELD.Clockwork and params.strobe and params.clockworkStrobe then
		return row.periodBeats / params.clockworkSteps
	end
	return nil
end

local function fillImpacts(rig: ArchRig, row: ArchRow, ctx: RoomContext, params: ArchParams, gate: FlashGate?)
	local state = rig.state
	local interval = row.periodBeats * params.impactPeriods
	state.impactInterval = interval
	state.impactIndex = NO_IMPACT
	if row.field ~= FIELD.ConcentricImpact or state.sinceCue < 0 then
		return
	end
	local index = math.floor(state.sinceCue / interval)
	state.impactIndex = index
	state.impactGate = accepts(gate, ctx, ctx.cueStartBeat + index * interval)
	state.impactGatePrev = index > 0 and accepts(gate, ctx, ctx.cueStartBeat + (index - 1) * interval)
end

local function fillAlternate(rig: ArchRig, row: ArchRow, ctx: RoomContext, params: ArchParams, gate: FlashGate?)
	local state = rig.state
	local index = math.floor(state.sinceCue / params.alternateEvery)
	state.alternateIndex = index
	state.alternateGate = true
	if row.field == FIELD.Alternate and params.alternateFlashes and state.sinceCue >= 0 then
		state.alternateGate = accepts(gate, ctx, ctx.cueStartBeat + index * params.alternateEvery)
	end
end

-- the keyed slot texts, rebuilt only when their slot changes
local function fillSlots(rig: ArchRig, row: ArchRow, params: ArchParams)
	local state = rig.state
	if row.field == FIELD.BrokenOrbit then
		local index = math.floor(state.sinceCue / params.gapEvery)
		if index ~= rig.gapMemo then
			rig.gapMemo = index
			state.gapText = KeyedRandom.fromInt(index)
		end
	end
	state.emberIndex = NO_IMPACT
	if row.field == FIELD.FallingEmbers and state.sinceCue >= 0 then
		local index = math.floor(state.sinceCue / params.emberEvery)
		state.emberIndex = index
		if index ~= rig.emberMemo then
			rig.emberMemo = index
			state.emberText = KeyedRandom.fromInt(index)
			state.emberPrevText = KeyedRandom.fromInt(index - 1)
		end
	end
end

-- hold_release's beats of travel: frozen at the anchor for holdBeats, then resumed without a jump
local function heldBeats(sinceCue: number, params: ArchParams): number
	if sinceCue < params.holdAnchor then
		return sinceCue
	elseif sinceCue < params.holdAnchor + params.holdBeats then
		return params.holdAnchor
	end
	return sinceCue - params.holdBeats
end

local function fillState(rig: ArchRig, row: ArchRow, ctx: RoomContext, params: ArchParams, gate: FlashGate?)
	local state = rig.state
	local period = row.periodBeats
	local sinceCue = ctx.beat - ctx.cueStartBeat
	local cueBeats = math.max(ctx.cueEndBeat - ctx.cueStartBeat, 0)
	state.beat = ctx.beat
	state.sinceCue = sinceCue
	state.cueBeats = cueBeats
	state.progress = if cueBeats > 0 then math.clamp(sinceCue / cueBeats, 0, 1) else 1
	state.period = period
	state.motion = Comfort.motionScale(ctx, params.calmShare)
	state.phase = sinceCue * state.motion / period
	state.offset = ctx.variation
	state.allowImpact = Comfort.allowsPulse(ctx)
	state.holdPhase = heldBeats(sinceCue, params) * state.motion / period
	local lockPhase = params.lockPhase
	state.lockPhase = if lockPhase ~= nil then lockPhase else ctx.beat / period
	fillImpacts(rig, row, ctx, params, gate)
	fillAlternate(rig, row, ctx, params, gate)
	fillSlots(rig, row, params)
end

-- the cue-edge fade: 0 outside the cue, smooth5 of the beats to the nearer edge over fadeBeats inside it
local function ramp(row: ArchRow, ctx: RoomContext, params: ArchParams): number
	local sinceCue = ctx.beat - ctx.cueStartBeat
	local toEnd = ctx.cueEndBeat - ctx.beat
	if sinceCue < 0 or toEnd < 0 then
		return 0
	end
	if params.fadeBeats <= 0 then
		return 1
	end
	if row.field == FIELD.ConcentricImpact then
		return Motion.smooth5(toEnd / params.fadeBeats)
	end
	return Motion.smooth5(math.min(sinceCue, toEnd) / params.fadeBeats)
end

local function clear(rig: ArchRig)
	for _, frame in rig.frames do
		local levels, shares = frame.levels, frame.accentShares
		for i = 1, #levels do
			levels[i] = 0
			shares[i] = 0
		end
	end
end

function ArchFields.evaluate(
	rig: ArchRig,
	row: ArchRow,
	ctx: RoomContext,
	params: ArchParams,
	gate: FlashGate?
): boolean
	local look = ArchLooks.Looks[row.field]
	if look == nil or not validRow(row) then
		clear(rig)
		return false
	end
	fillState(rig, row, ctx, params, gate)
	local state = rig.state
	local peak = row.intensity
	local floor = math.min(params.floor, peak)
	local fade = ramp(row, ctx, params)
	local white = row.field == FIELD.ConcentricImpact
	local accent = params.accentShare
	for d, slot in rig.slots do
		local frame = rig.frames[d]
		local levels, shares = frame.levels, frame.accentShares
		for i = 1, slot.count do
			local shape = math.clamp(look(state, slot, i, params), 0, 1)
			levels[i] = floor + (peak - floor) * shape * fade
			if ctx.allAccent then
				shares[i] = 1
			elseif white then
				shares[i] = accent * (1 - shape)
			else
				shares[i] = accent * shape
			end
		end
	end
	return true
end

function ArchFields.wash(row: ArchRow, ctx: RoomContext, params: ArchParams, out: WashSample): boolean
	if not validRow(row) then
		out.role = ROLE.Ambient
		out.mix = 0
		return false
	end
	local atFloor = row.intensity <= params.floor
	if ctx.allAccent or (not atFloor and ctx.energy >= params.washAccentEnergy) then
		out.role = ROLE.Accent
	elseif atFloor then
		out.role = ROLE.Ambient
	else
		out.role = ROLE.Base
	end
	out.mix = row.intensity
	return true
end

function ArchFields.strobe(row: ArchRow, ctx: RoomContext, params: ArchParams, gate: FlashGate?): number
	if not (params.strobe and Comfort.allowsPulse(ctx) and validRow(row)) then
		return 0
	end
	local every = flashEvery(row, params)
	local sinceCue = ctx.beat - ctx.cueStartBeat
	if every == nil or sinceCue < 0 or ctx.beat >= ctx.cueEndBeat then
		return 0
	end
	local onset = ctx.cueStartBeat + math.floor(sinceCue / every) * every
	if ctx.beat - onset >= params.strobeBeats or not accepts(gate, ctx, onset) then
		return 0
	end
	return row.intensity
end

function ArchFields.onsets(
	row: ArchRow,
	params: ArchParams,
	startBeat: number,
	endBeat: number,
	beatTime: (beat: number) -> number,
	out: { Onset },
	emitters: { string }?
): number
	local every = if validRow(row) then flashEvery(row, params) else nil
	if every == nil then
		return 0
	end
	local count = 0
	local beat = startBeat
	while beat < endBeat do
		table.insert(out, {
			id = string.format(ONSET_ID, row.field, beat),
			time = beatTime(beat),
			priority = row.intensity,
			emitters = emitters,
		})
		count += 1
		beat = startBeat + count * every
	end
	return count
end

return table.freeze(ArchFields)
