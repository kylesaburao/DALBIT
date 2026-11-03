--!strict
-- The show core's HAMMER scene (brief 41 item 5; archive docs/12 "HAMMER"): kick-driven mirror pairs hold a decisive
-- fan and punch on the beat. Every value is a pure function of (beat, song time) and the cue's compiled plan, so a
-- seek or a late join agrees with every frame (A04, A11).
--   - Groups: Mirror.mirrorPairs over the manifest's Aim fixtures across (planePoint, planeNormal), a pair needing
--     the same Fixture.zoneId. A pair's left fixture and every solo are group A, its right fixture group B (A02: an
--     odd count leaves a solo, which joins A). Group A's fixtures, in id order, take fan slots o = (2i - 1) / n - 1.
--   - The fan of hold k (holdBeats long from the cue's start, the last cut at the cue's end): bearing
--     a = 2 pi KeyedRandom.unit(variationKey, k); an A fixture aims at the zone's floor center plus spreadShare
--     (h.x o cos a, 0, h.z o sin a), a B fixture at its partner's target reflected across the plane.
--   - Moves: at compile, per fixture, each hold's pose (Aim.aimAt nearest the previous hold's pose, the first nearest
--     rest) is reached by Motion.planMove from the previous hold's pose, timed to arrive on the hold's first beat and
--     starting as late as it can inside the previous hold. A move that can't fit in the previous hold is downgraded:
--     the fixture holds its previous pose through the hold, reason Downgraded, and is never squeezed (I12). An
--     unreachable fan target gives pan and tilt nil with reason Unreachable for that hold; a hold after one is
--     entered without a planned move. The cue's first hold is entered at the renderer's caps.
--   - Comfort: each cue is compiled twice, at full caps and at the comfort calm share s (velocity times s,
--     acceleration times s^2, jerk times s^3, so a move takes 1/s as long), and the frame uses the plan for its
--     motion scale; speed is the motion scale.
--   - Light: group A pulses on the even subdivisions and group B on the odd (Patterns.pairedPulse from the cue's
--     start, width beats wide, floor to peak), every beats slowed by Comfort.subdivision (through
--     Envelopes.subdivision) so the pair never flashes above flashMaxRate; the beat map is unchanged (I04). Under
--     reduced motion (Comfort.allowsPulse false) the light holds at floor.
--
-- API:
--   Hammer.valid(params, zones) -> boolean
--   Hammer.groups(fixtures, params) -> Outcome<HammerGroups>
--   Hammer.compile(fixtures, rests, groups, params, zone, map, cue, scale) -> HammerPlan   (compile time, frozen)
--   Hammer.aim(plan, index, time, beat, motionScale) -> (pan?, tilt?, speed, reason?)
--   Hammer.every(params, beatSeconds, comfort) -> number?      the frame's pulse subdivision in beats
--                                                               (Envelopes.subdivision of params.every); nil holds the
--                                                               light at floor (reduced motion, or a flash cap or beat
--                                                               length that isn't finite and positive)
--   Hammer.light(params, group, startBeat, beat, every) -> number
-- aim, every and light allocate nothing. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames, Aim, BeatMap,
-- Envelopes, KeyedRandom, Mirror, Motion, Patterns and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.Hammer.
-- Mirror of studio/club/client/Show/Hammer.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Aim = require("./Aim")
local BeatMap = require("./BeatMap")
local Envelopes = require("./Envelopes")
local KeyedRandom = require("./KeyedRandom")
local Mirror = require("./Mirror")
local Motion = require("./Motion")
local Patterns = require("./Patterns")
local Vec = require("./Vec")

type HammerParams = ShowTypes.HammerParams
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type RestPose = ShowTypes.RestPose
type Limits = ShowTypes.Limits
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type ScoreCue = ShowTypes.ScoreCue
type ComfortPolicy = ShowTypes.ComfortPolicy
type Outcome<T> = ShowTypes.Outcome<T>
type BeatMap = BeatMap.BeatMap
type PairGroup = Patterns.PairGroup

-- each Aim fixture's group, an A fixture's fan slot in (-1, 1), and a B fixture's partner in A
export type HammerGroups = {
	group: { [string]: PairGroup },
	slot: { [string]: number },
	partner: { [string]: string },
}

-- one hold of one fixture: its pose (nil when unreachable) and reason, and the move into it from (fromPan, fromTilt)
-- over [moveStart, moveStart + moveDuration) in song seconds; moveDuration 0 is no planned move
export type HammerHold = {
	pan: number?,
	tilt: number?,
	reason: Reason?,
	fromPan: number,
	fromTilt: number,
	moveStart: number,
	moveDuration: number,
}

-- one cue's plan at one motion scale: the holds' first beats and, per manifest fixture, its holds (empty without Aim)
export type HammerPlan = { scale: number, holdStarts: { number }, fixtures: { { HammerHold } } }

local REASON = ShowNames.Reason
local GROUP = Patterns.PairGroup
local TAU = 2 * math.pi
-- shares and intensities are in [0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1

local Hammer = {}

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

function Hammer.valid(params: HammerParams, zones: { [string]: Zone }): boolean
	return zones[params.zoneId] ~= nil
		and positive(params.holdBeats)
		and params.spreadShare > SHARE_MIN
		and params.spreadShare <= SHARE_MAX
		and Vec.isFinite(params.planePoint)
		and Vec.unit(params.planeNormal) ~= nil
		and Vec.finite(params.centerTolerance)
		and params.centerTolerance >= 0
		and positive(params.maximumMismatch)
		and params.floor >= SHARE_MIN
		and params.floor <= params.peak
		and params.peak <= SHARE_MAX
		and positive(params.every)
		and params.width > 0
		and params.width <= params.every
end

function Hammer.groups(fixtures: { Fixture }, params: HammerParams): Outcome<HammerGroups>
	local sites: { Mirror.Site } = {}
	for _, f in fixtures do
		if f.limits ~= nil and table.find(f.capabilities, ShowNames.Capability.Aim) ~= nil then
			table.insert(sites, { id = f.id, position = f.position, compatibility = f.zoneId })
		end
	end
	local paired =
		Mirror.mirrorPairs(sites, params.planePoint, params.planeNormal, params.centerTolerance, params.maximumMismatch)
	if not paired.ok then
		return { ok = false, reason = paired.reason }
	end
	local group: { [string]: PairGroup }, partner: { [string]: string } = {}, {}
	local members: { string } = table.clone(paired.value.solo)
	for _, pair in paired.value.pairs do
		group[pair.left], group[pair.right] = GROUP.A, GROUP.B
		partner[pair.right] = pair.left
		table.insert(members, pair.left)
	end
	table.sort(members)
	local slot: { [string]: number } = {}
	for i, id in members do
		group[id] = GROUP.A
		slot[id] = (2 * i - 1) / #members - 1
	end
	return { ok = true, value = { group = group, slot = slot, partner = partner } }
end

-- the fan target of an A slot in hold k's bearing
local function fanPoint(params: HammerParams, zone: Zone, o: number, bearing: number): Vec3
	local c, h, s = zone.center, zone.halfExtents, params.spreadShare
	return Vec.new(c.x + s * h.x * o * math.cos(bearing), c.y - h.y, c.z + s * h.z * o * math.sin(bearing))
end

local function target(params: HammerParams, zone: Zone, groups: HammerGroups, id: string, bearing: number): Vec3?
	local slotOf = groups.slot[id]
	if slotOf ~= nil then
		return fanPoint(params, zone, slotOf, bearing)
	end
	local left = groups.partner[id]
	local leftSlot = if left ~= nil then groups.slot[left] else nil
	if leftSlot == nil then
		return nil
	end
	local mirrored = Aim.reflect(fanPoint(params, zone, leftSlot, bearing), params.planePoint, params.planeNormal)
	return if mirrored.ok then mirrored.value else nil
end

local function scaled(l: Limits, s: number): Limits
	return {
		panMin = l.panMin,
		panMax = l.panMax,
		tiltMin = l.tiltMin,
		tiltMax = l.tiltMax,
		panVelocity = l.panVelocity * s,
		tiltVelocity = l.tiltVelocity * s,
		panAcceleration = l.panAcceleration * s * s,
		tiltAcceleration = l.tiltAcceleration * s * s,
		jerk = if l.jerk ~= nil then l.jerk * s * s * s else nil,
	}
end

-- a hold with no planned move
local function still(pan: number?, tilt: number?, reason: Reason?, rest: RestPose): HammerHold
	local from = if pan ~= nil and tilt ~= nil then { pan = pan, tilt = tilt } else rest
	return table.freeze({
		pan = pan,
		tilt = tilt,
		reason = reason,
		fromPan = from.pan,
		fromTilt = from.tilt,
		moveStart = 0,
		moveDuration = 0,
	})
end

-- the hold entered from the previous reachable pose, or held at it when the move can't fit
local function moved(
	previous: RestPose,
	pose: RestPose,
	limits: Limits,
	windowStart: number,
	arrive: number
): HammerHold
	local plan = Motion.planMove(previous, pose, limits, arrive - windowStart)
	if not plan.ok then
		local reason: Reason = if plan.reason == REASON.Infeasible then REASON.Downgraded else plan.reason
		return still(previous.pan, previous.tilt, reason, previous)
	end
	return table.freeze({
		pan = pose.pan,
		tilt = pose.tilt,
		reason = nil,
		fromPan = previous.pan,
		fromTilt = previous.tilt,
		moveStart = arrive - plan.value.duration,
		moveDuration = plan.value.duration,
	})
end

local function fixtureHolds(
	fixture: Fixture,
	rest: RestPose,
	targets: { Vec3? },
	times: { number },
	limits: Limits
): { HammerHold }
	local holds: { HammerHold } = {}
	local previous: RestPose? = nil
	for k, point in targets do
		local hold: HammerHold
		if point == nil then
			hold = still(nil, nil, REASON.Unreachable, rest)
		else
			local pose = Aim.aimAt(fixture, point, if previous ~= nil then previous else rest)
			if not pose.ok then
				hold = still(nil, nil, pose.reason, rest)
			elseif previous == nil or k == 1 then
				hold = still(pose.value.pan, pose.value.tilt, nil, rest)
			else
				hold = moved(previous, pose.value, limits, times[k - 1], times[k])
			end
		end
		holds[k] = hold
		local pan, tilt = hold.pan, hold.tilt
		previous = if pan ~= nil and tilt ~= nil then { pan = pan, tilt = tilt } else nil
	end
	return table.freeze(holds)
end

function Hammer.compile(
	fixtures: { Fixture },
	rests: { RestPose },
	groups: HammerGroups,
	params: HammerParams,
	zone: Zone,
	map: BeatMap,
	cue: ScoreCue,
	scale: number
): HammerPlan
	local holdStarts: { number }, times: { number }, bearings: { number } = {}, {}, {}
	local k = 0
	while cue.startBeat + k * params.holdBeats < cue.endBeat do
		local beat = cue.startBeat + k * params.holdBeats
		table.insert(holdStarts, beat)
		local t = BeatMap.timeAt(map, beat)
		table.insert(times, if t ~= nil then t else 0)
		table.insert(bearings, TAU * KeyedRandom.unit({ cue.variationKey, KeyedRandom.fromInt(k) }))
		k += 1
	end
	local perFixture: { { HammerHold } } = {}
	for i, f in fixtures do
		local limits = f.limits
		if limits == nil or groups.group[f.id] == nil then
			perFixture[i] = table.freeze({})
		else
			local targets: { Vec3? } = table.create(#bearings)
			for b, bearing in bearings do
				targets[b] = target(params, zone, groups, f.id, bearing)
			end
			perFixture[i] = fixtureHolds(f, rests[i], targets, times, scaled(limits, scale))
		end
	end
	return table.freeze({ scale = scale, holdStarts = table.freeze(holdStarts), fixtures = table.freeze(perFixture) })
end

function Hammer.aim(
	plan: HammerPlan,
	index: number,
	time: number,
	beat: number,
	motionScale: number
): (number?, number?, number, Reason?)
	local holds = plan.fixtures[index]
	if holds == nil or #holds == 0 then
		return nil, nil, motionScale, REASON.MissingCapability
	end
	local k = math.clamp(BeatMap.bisectRight(plan.holdStarts, beat), 1, #holds)
	local hold = holds[k]
	local nextHold = holds[k + 1]
	local pan, tilt = hold.pan, hold.tilt
	if nextHold ~= nil and nextHold.moveDuration > 0 and time >= nextHold.moveStart and pan ~= nil and tilt ~= nil then
		local s = Motion.smooth5((time - nextHold.moveStart) / nextHold.moveDuration)
		local toPan, toTilt = nextHold.pan, nextHold.tilt
		if toPan ~= nil and toTilt ~= nil then
			return pan + (toPan - pan) * s, tilt + (toTilt - tilt) * s, motionScale, hold.reason
		end
	end
	return pan, tilt, motionScale, hold.reason
end

function Hammer.every(params: HammerParams, beatSeconds: number, comfort: ComfortPolicy): number?
	return Envelopes.subdivision(params.every, beatSeconds, comfort)
end

function Hammer.light(params: HammerParams, group: PairGroup, startBeat: number, beat: number, every: number?): number
	if every == nil then
		return params.floor
	end
	return Patterns.pairedPulse(beat, group, every, params.width, startBeat, params.floor, params.peak)
end

return table.freeze(Hammer)
