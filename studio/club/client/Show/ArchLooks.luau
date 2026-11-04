--!strict
-- The architecture fields' looks (brief 41 item 19): one pure function per RoomNames.ArchField, the field recipes of
-- archive docs/09 ("Existing and expanded vocabulary"). Each look returns one sample's shape in [0, 1], before the
-- floor, the row's intensity and the cue-edge fade, which ArchFields applies. A look reads only the frame's
-- FieldState, the sample's DomainSlot and the params, all filled by ArchFields, so a look is a pure function of song
-- time: seekable, no accumulated state, and no frame-random flicker (keyed choices hash the sample's own key with a
-- slot's text through KeyedRandom). Looks allocate nothing.
--
-- Coordinates: a ring sample's u is its place round the ring in cycles, so a ring lobe uses RoomMath's circular
-- distance; a path sample's u is its place along the path in [0, 1], and a moving centre on a path ping-pongs as
-- (1 + sin 2 pi phase) / 2 (the docs' scanner, a smooth reversal). `along` is the sample's share from the domain's
-- first sample ((i - 1) / n on a ring, u on a path).
--
-- API:
--   Looks: { [ArchField]: Look }: the look for every field, frozen;
--   lobeAt(slot, index, phase, width) -> number: the moving lobe round a ring or along a path at `phase` cycles;
--   Look = (state: FieldState, slot: DomainSlot, index: number, params: ArchParams) -> number.
-- Pure: no Roblox API, no Kit, no venue names. Requires RoomNames, RoomTypes, RoomMath, KeyedRandom, Patterns and
-- Motion. ModuleScript at ReplicatedStorage.DalbitClub.Show.ArchLooks. Mirror of studio/club/client/Show/ArchLooks.luau.
local KeyedRandom = require("./KeyedRandom")
local Motion = require("./Motion")
local Patterns = require("./Patterns")
local RoomMath = require("./RoomMath")
local RoomNames = require("./RoomNames")
local RoomTypes = require("./RoomTypes")

type ArchParams = RoomTypes.ArchParams
type ArchField = RoomTypes.ArchField
type DomainTopology = RoomTypes.DomainTopology

-- one domain as ArchFields lays it out: u and along per sample, its radius rank among every domain (1 the smallest
-- radius, ties by declaration order; eclipse's lit domain), its sense (counter_rotation's direction: +1 for an odd
-- radius rank among the domains of its own topology, -1 for an even one), and each sample's key hash, KeyedRandom of
-- (domain id, sample index)
export type DomainSlot = {
	id: string,
	topology: DomainTopology,
	isRing: boolean,
	count: number,
	radius: number,
	rank: number,
	sense: number,
	u: { number },
	along: { number },
	hashes: { number },
}

-- the frame's shared inputs, filled in place by ArchFields.evaluate:
--   beat, sinceCue (beats since the cue's start), cueBeats (the cue's length), progress (sinceCue / cueBeats in [0, 1]),
--   period (the row's periodBeats), motion (Comfort's motion scale), phase (sinceCue * motion / period, cycles),
--   offset (the cue's variation, a phase offset in cycles), allowImpact (false under reduced motion), domainCount;
--   impactInterval, impactIndex (the latest impact at or before this beat, cue-relative; -1 none) and the guard's
--     answers for it and the one before (impactGate, impactGatePrev);
--   alternateIndex and alternateGate: the bank subdivision this beat falls in and the guard's answer for its switch;
--   gapText, emberText and emberPrevText: the keyed slot texts for broken_orbit's gap mask and falling_embers' slot and
--     the slot before (ArchFields rebuilds a text only when its slot changes), emberIndex the current ember slot;
--   holdPhase: hold_release's phase, lockPhase: phase_lock's phase (cycles).
export type FieldState = {
	beat: number,
	sinceCue: number,
	cueBeats: number,
	progress: number,
	period: number,
	motion: number,
	phase: number,
	offset: number,
	allowImpact: boolean,
	domainCount: number,
	impactInterval: number,
	impactIndex: number,
	impactGate: boolean,
	impactGatePrev: boolean,
	alternateIndex: number,
	alternateGate: boolean,
	gapText: string,
	emberText: string,
	emberPrevText: string,
	emberIndex: number,
	holdPhase: number,
	lockPhase: number,
}

export type Look = (state: FieldState, slot: DomainSlot, index: number, params: ArchParams) -> number

local ArchLooks = {}

local TAU = 2 * math.pi
-- a path's moving centre swings about the path's middle over its whole length: (1 + sin) / 2
local PATH_MIDDLE = 0.5
-- the Gaussian exponent factor, -1/2, as RoomMath.haloLobe's
local GAUSS = -0.5
-- radial_ripple's radius runs this many widths past each end, so a ripple enters and leaves dark (exp(-4.5) ~ 0.011)
local RIPPLE_REACH = 3
-- alternate's banks: a sample's bank is its index's parity; a subdivision's parity picks the bank lit
local BANKS = 2
-- concentric_impact's sample with no impact yet in this cue
local NO_IMPACT = -1

local function gauss(distance: number, width: number): number
	local r = distance / width
	return math.exp(GAUSS * r * r)
end

local function pathCentre(phase: number): number
	return PATH_MIDDLE + PATH_MIDDLE * math.sin(TAU * phase)
end

function ArchLooks.lobeAt(slot: DomainSlot, index: number, phase: number, width: number): number
	if slot.isRing then
		return RoomMath.haloLobe(slot.u[index], phase, width)
	end
	return gauss(math.abs(slot.along[index] - pathCentre(phase)), width)
end

-- a keyed unit value for a sample in a slot: the sample's key, the field and the slot's text
local function keyed(slot: DomainSlot, index: number, field: string, text: string): number
	return KeyedRandom.toUnit(KeyedRandom.extend(KeyedRandom.extend(slot.hashes[index], field), text))
end

local function breathingHalo(state: FieldState, _slot: DomainSlot, _index: number, _params: ArchParams): number
	return Patterns.breathing(state.phase, 1, 0, 0, 1)
end

local function lunarDrift(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	local lobe = ArchLooks.lobeAt(slot, index, state.phase + state.offset, params.driftWidth)
	return (1 - params.driftContrast) + params.driftContrast * lobe
end

local function counterRotation(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	return ArchLooks.lobeAt(slot, index, slot.sense * state.phase + state.offset, params.lobeWidth)
end

local function aurora(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	local count = params.auroraLobes
	local sum = 0
	for k = 1, count do
		local speed = 1 + (k - 1) * params.auroraSpread
		if k % BANKS == 0 then
			speed = -speed
		end
		sum += ArchLooks.lobeAt(slot, index, (k - 1) / count + state.offset + speed * state.phase, params.auroraWidth)
	end
	return sum / count -- every lobe peaks at 1, so the normalized sum keeps the cap
end

local function clockwork(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	local steps = params.clockworkSteps
	local x = state.phase * steps
	local step = math.floor(x)
	local moved = Motion.smooth5((x - step) / params.clockworkGlide)
	return ArchLooks.lobeAt(slot, index, (step + moved) / steps + state.offset, params.lobeWidth)
end

local function alternate(state: FieldState, _slot: DomainSlot, index: number, params: ArchParams): number
	if not state.allowImpact or (params.alternateFlashes and not state.alternateGate) then
		return 0
	end
	if (index - 1) % BANKS ~= state.alternateIndex % BANKS then
		return 0
	end
	local every = params.alternateEvery
	return Patterns.pulse(state.sinceCue - state.alternateIndex * every, every, params.alternateWidth, 0, 0, 1)
end

-- the signed ring distance from the head to the sample, in (-0.5, 0.5], positive ahead in the motion's sense
local function ahead(slot: DomainSlot, index: number, head: number, sense: number): number
	if slot.isRing then
		local d = (slot.u[index] - head) % 1
		if d > PATH_MIDDLE then
			d -= 1
		end
		return d * sense
	end
	local velocity = math.cos(TAU * head)
	local d = slot.along[index] - pathCentre(head)
	if velocity < 0 then
		return -d
	end
	return d
end

local function brokenOrbit(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	if keyed(slot, index, RoomNames.ArchField.BrokenOrbit, state.gapText) < params.gapShare then
		return 0
	end
	local d = ahead(slot, index, state.phase + state.offset, slot.sense)
	if d >= 0 then
		return gauss(d, params.lobeWidth)
	end
	return math.exp(d / params.cometTrail)
end

local function barfill(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	local edge = params.barfillEdge
	local s = (state.progress * (1 + edge) - slot.along[index]) / edge
	return math.clamp(s, 0, 1) -- non-decreasing in progress for every sample
end

local function eclipse(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	local lit = math.min(state.domainCount, 1 + math.floor(state.offset * state.domainCount))
	if slot.rank ~= lit then
		return 0
	end
	return ArchLooks.lobeAt(slot, index, state.offset + state.phase * params.eclipseDrift, params.eclipseWidth)
end

local function radialRipple(state: FieldState, slot: DomainSlot, _index: number, params: ArchParams): number
	local width = params.rippleWidth
	local x = state.phase * params.rippleSpeed
	local reach = RIPPLE_REACH * width
	local radius = -reach + (x - math.floor(x)) * (1 + 2 * reach)
	return gauss(math.abs(slot.radius - radius), width)
end

-- the impact's beats of delay at a radius: outward from radius 0, or inward from radius 1
local function impactLag(radius: number, delay: number): number
	if delay >= 0 then
		return delay * radius
	end
	return -delay * (1 - radius)
end

local function concentricImpact(state: FieldState, slot: DomainSlot, _index: number, params: ArchParams): number
	if not state.allowImpact or state.impactIndex == NO_IMPACT then
		return 0
	end
	local lagged = state.sinceCue - impactLag(slot.radius, params.impactDelay)
	local which = math.floor(lagged / state.impactInterval)
	if which < 0 then
		return 0 -- the cue's first impact hasn't reached this radius yet
	end
	local accepted = state.impactGate
	if which == state.impactIndex - 1 then
		accepted = state.impactGatePrev
	elseif which ~= state.impactIndex then
		return 0 -- unreachable while |impactDelay| is below the interval (checkParams)
	end
	if not accepted then
		return 0
	end
	return math.exp(-(lagged - which * state.impactInterval) / params.impactDecay)
end

-- one ember in a slot: keyed whether the sample lights, and its start (staggered along the domain plus keyed jitter)
local function ember(slot: DomainSlot, index: number, text: string, age: number, params: ArchParams): number
	local r = keyed(slot, index, RoomNames.ArchField.FallingEmbers, text)
	local density = params.sparkleDensity
	if not (r < density) then
		return 0
	end
	local every = params.emberEvery
	local stagger = params.emberStagger
	local start = every * (stagger * slot.along[index] + (1 - stagger) * (r / density))
	local x = age - start
	if x < 0 then
		return 0
	end
	local rise = math.min(x / params.emberAttack, 1)
	return rise * math.exp(-math.max(x - params.emberAttack, 0) / params.emberDecay)
end

local function fallingEmbers(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	if state.emberIndex < 0 then
		return 0
	end
	local age = state.sinceCue - state.emberIndex * params.emberEvery
	local now = ember(slot, index, state.emberText, age, params)
	if state.emberIndex == 0 then
		return now
	end
	return math.max(now, ember(slot, index, state.emberPrevText, age + params.emberEvery, params))
end

local function phaseLock(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	return ArchLooks.lobeAt(slot, index, state.lockPhase + state.offset, params.lobeWidth)
end

local function holdRelease(state: FieldState, slot: DomainSlot, index: number, params: ArchParams): number
	return ArchLooks.lobeAt(slot, index, state.holdPhase + state.offset, params.lobeWidth)
end

local FIELD = RoomNames.ArchField
local LOOKS: { [ArchField]: Look } = {
	[FIELD.BreathingHalo] = breathingHalo,
	[FIELD.LunarDrift] = lunarDrift,
	[FIELD.CounterRotation] = counterRotation,
	[FIELD.Aurora] = aurora,
	[FIELD.Clockwork] = clockwork,
	[FIELD.Alternate] = alternate,
	[FIELD.BrokenOrbit] = brokenOrbit,
	[FIELD.Barfill] = barfill,
	[FIELD.Eclipse] = eclipse,
	[FIELD.RadialRipple] = radialRipple,
	[FIELD.ConcentricImpact] = concentricImpact,
	[FIELD.FallingEmbers] = fallingEmbers,
	[FIELD.PhaseLock] = phaseLock,
	[FIELD.HoldRelease] = holdRelease,
}
ArchLooks.Looks = table.freeze(LOOKS)
ArchLooks.NO_IMPACT = NO_IMPACT

return table.freeze(ArchLooks)
