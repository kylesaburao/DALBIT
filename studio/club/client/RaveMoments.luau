--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"; brief 18 item 51): the cones' special moments.
--   RaveMoments.moments(cues, event, C, span), RaveMoments.momentAt(list, pos)
--                               -- the cones' special moments in a cue map (each a time and a shape) and the one at pos
--   RaveMoments.momentLead(C), RaveMoments.momentFactor(ring, heads), RaveMoments.momentLap(C, CL, beatLen, factor)
--                               -- the beats a moment's heads move in black before its drop; how much faster than the
--                               -- lap the circle turns the fastest-turning beam; its lap in beats
--   RaveMoments.moment(s, P, n, age, shape, fastest, factor), RaveMoments.momentAim(C, shape, age, a, lap, sx, sz)
--                               -- a moment's state this frame (its cones' levels, the blend back to ClubRig's scan) and
--                               -- a head's aim in it
--   RaveMoments.slew(err, vel, maxRate, accel, dt)
--                               -- one frame of a head axis's motion in a moment (ClubRig's hook): under a rate cap and an
--                               -- acceleration limit
-- ClubRave re-exports all of them.
-- The only time the cones aim together (Kit.ClubLife.Rave.Cones' Moment values): each peak drop in a track's cue map
-- starts one, and at Event any other drop with chance MomentEventChance, drawn from the drop's time so every client
-- agrees (a track with no map has none). A moment runs one shape, never the one before it. Its heads move in black into
-- the shape's first pose before the drop (momentLead: the drop's dark gap beats, else MomentBlackBeats), light on the
-- drop already in it, and run the shape for MomentPhrases phrases (a break inside them included): every cone on at
-- MomentBase, pulsing to the flash peak (conePeak) every MomentPulse beats under the rig's flash cap. Then over
-- MomentEaseBeats each head's aim blends back from the shape's into ClubRig's own scan (the blend 1 to 0 on a half
-- cosine, so it leaves and lands with no jolt) while the cones run their looks again. Through it all the heads move as
-- a real fast fixture would (slew, in ClubRig's hook): at most MomentPanSpeed and MomentTiltSpeed, speeding up and
-- slowing down at most MomentAccel. The shapes run a lap each momentLap beats: the fewest whole beats in which the
-- circle turns no head's beam faster than MomentPanSpeed (momentFactor), over the level's MomentPace (Club half speed).
-- Never at Normal.
--   circle  each head tilts out to its own bearing on a true circle MomentRing of the pit's short half round its
--           middle, the set spinning a lap a lap
--   fan     each head aims across the pit at its own side and sweeps the pit's length and back, one after another
--           from the west side to the east going, the east side first coming back, there and back a lap
--   eight   a figure eight through the pit's middle, its loops along the pit's length, once round a lap, the heads
--           strung MomentChain of a lap along it by their bearings
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveMoments. Mirror of studio/club/client/RaveMoments.luau in the
-- project folder.
local N = require("./RaveNames")
local RaveParams = require("./RaveParams")
local RaveClock = require("./RaveClock")
local RaveFrame = require("./RaveFrame")
local RaveShared = require("./RaveShared")

type Params = RaveParams.Params
type Values = RaveParams.Values
type State = RaveFrame.State
type Cue = RaveClock.Cue

local share = RaveShared.share

local RaveMoments = {}

-- a moment in a cue map: its drop's time and its shape
export type Moment = { t: number, shape: string }
-- a head for momentFactor: its distance from the pit's middle in plan, and its height over the circle's
export type Head = { r: number, drop: number }

-- the cue map's times are in hundredths of a second (ClubCues), so a drop's key is its time in them
local CUE_STEPS = 100
-- the fan: a lap is the sweep there then the sweep back, each half a lap, split between the stagger across the pit
-- and each head's own sweep
local FAN_HALF = 1 / 2
local FAN_STAGGER, FAN_SWEEP = FAN_HALF / 2, FAN_HALF / 2
local TURN = 2 * math.pi
local DEGREES = 360 -- a turn, in degrees (Kit's speeds)
-- a float guard, so a lap of a whole number of beats is not rounded up to the next
local LAP_GUARD = 1e-9

-- the shapes a moment after `last` may take: MomentShapes but last (all of them when that leaves none)
local function shapesAfter(shapes: { string }, last: string?): { string }
	local pick = {}
	for _, shape in shapes do
		if shape ~= last then
			table.insert(pick, shape)
		end
	end
	if #pick == 0 then
		return shapes
	end
	return pick
end

-- The moments in cues (ClubCues.parse's, in time order) on parameters C (P.cones), event whether the event mode is on,
-- span the seconds a moment and its ease last (a drop inside one starts none): a list of { t = the drop's time,
-- shape }, each shape drawn from MomentShapes but the moment before's (from the hash's high bits, as the cones' group
-- sizes are)
function RaveMoments.moments(cues: { Cue }, event: boolean, C: Values, span: number): { Moment }
	local list: { Moment }, last: string?, ends = {}, nil, -math.huge
	for _, c in cues do
		local key = math.round(c.t * CUE_STEPS)
		if
			c.kind == N.CUE.DROP
			and c.t >= ends
			and (c.peak == true or (event and share(key, C.Seed) < C.MomentEventChance))
		then
			local pick = shapesAfter(C.momentShapes, last)
			local shape = pick[math.floor(share(key, C.Seed + 1) * #pick) + 1]
			last = shape
			table.insert(list, { t = c.t, shape = shape })
			ends = c.t + span
		end
	end
	return list
end

-- the latest moment in list at or before pos (a track's seconds; RaveRig asks the lead ahead), or nil
function RaveMoments.momentAt(list: { Moment }, pos: number): Moment?
	local at = nil
	for _, m in list do
		if m.t > pos then
			break
		end
		at = m
	end
	return at
end

-- the beats before a moment's drop its heads move in black: the drop's dark gap (the cones' GapBeats), else
-- MomentBlackBeats
function RaveMoments.momentLead(C: Values): number
	return if C.GapBeats > 0 then C.GapBeats else C.MomentBlackBeats
end

-- How much faster than the lap's turn the circle (radius `ring`, in studs) turns the fastest-turning head's beam, heads
-- a list of { r = its distance from the pit's middle in plan, drop = its height over the circle's }: the circle's point
-- runs at ring times the lap's rate and a beam turns at that over the point's distance from its head, least where the
-- circle passes nearest it (|r - ring| in plan, drop under it). Always finite: a head inside, on or outside the circle
-- (the halo is an oval, its outer heads well out from the pit's middle) turns its beam fastest where the point passes
-- under it
function RaveMoments.momentFactor(ring: number, heads: { Head }): number
	local factor = 0
	for _, h in heads do
		factor = math.max(factor, ring / math.sqrt((h.r - ring) ^ 2 + h.drop ^ 2))
	end
	return factor
end

-- A moment's lap in beats at level values CL for a beat of beatLen seconds: the fewest whole beats in which the
-- circle's fastest-turning beam (it turns `factor` times the lap's rate, momentFactor) keeps under MomentPanSpeed, over
-- the level's MomentPace
function RaveMoments.momentLap(C: Values, CL: Values, beatLen: number, factor: number): number
	return math.ceil(DEGREES * factor / C.MomentPanSpeed / beatLen - LAP_GUARD) / CL.MomentPace
end

-- The moment in state s (after RaveCones.cones, for its n places), age beats into a moment of `shape` (nil: none; from
-- -momentLead, its heads moving in black before the drop), `fastest` the least time between flashes in seconds and
-- `factor` the circle's turn over the lap's (momentFactor): s.momentShape, s.momentAge (held at 0 before the drop) and
-- s.momentLap while it, its lead or its ease runs (else nil); s.momentBlend (1 from the lead through the moment, falling
-- to 0 over the ease) and s.momentOn (the moment itself, from its drop). Before the drop every place dark; through the
-- moment every place on at MomentBase pulsing to the flash peak on each pulse step, a pulse fading over the level's
-- Decay. Nothing at Normal
function RaveMoments.moment(
	s: State,
	P: Params,
	n: number,
	age: number?,
	shape: string?,
	fastest: number,
	factor: number
)
	local C, CL = P.cones, s.coneL
	s.momentShape, s.momentAge, s.momentLap, s.momentBlend, s.momentOn = nil, nil, nil, nil, false
	if age == nil or shape == nil or CL == nil or s.coneLook == nil or s.level == N.NORMAL then
		return
	end
	if age < -RaveMoments.momentLead(C) then
		return
	end
	local len = C.MomentPhrases * P.PhraseBeats
	if age >= len + C.MomentEaseBeats then
		return
	end
	s.momentShape, s.momentAge, s.momentLap = shape, math.max(age, 0), RaveMoments.momentLap(C, CL, s.beatLen, factor)
	if age >= len then
		s.momentBlend = (1 + math.cos(math.pi * (age - len) / C.MomentEaseBeats)) / 2
		return
	end
	s.momentBlend = 1
	if age < 0 then
		for k = 1, n do
			s.coneG[k], s.coneOn[k] = 0, false
		end
		return
	end
	s.momentOn = true
	local step = RaveShared.capStep(C.MomentPulse, s.beatLen, fastest)
	local level = C.MomentBase + (s.conePeak - C.MomentBase) * math.exp(-(s.b % step) / CL.Decay)
	for k = 1, n do
		s.coneG[k], s.coneOn[k] = level, true
	end
end

-- 0 .. 1 over x 0 .. 1 on a half cosine, held either side
local function sweep(x: number): number
	return (1 - math.cos(math.pi * math.clamp(x, 0, 1))) / 2
end

-- A head's aim age beats into a moment of `shape` lapping every `lap` beats on parameters C (P.cones), a its bearing
-- from the rig's middle (a share of a turn counter-clockwise in plan from +X, its direction (cos, -sin) in X and Z, as
-- RaveRig's around), sx and sz the pit's half-sizes across (X) and along (Z) it: the aim's offset from the pit's middle
-- in X and Z, in studs. The circle is a true circle on the short half; the fan and the eight span the pit's halves
function RaveMoments.momentAim(
	C: Values,
	shape: string,
	age: number,
	a: number,
	lap: number,
	sx: number,
	sz: number
): (number, number)
	local ring, turns = C.MomentRing, age / lap
	if shape == N.CIRCLE then
		local r, th = ring * math.min(sx, sz), TURN * (a + turns)
		return r * math.cos(th), -r * math.sin(th)
	elseif shape == N.FAN then
		local across = math.cos(TURN * a)
		local rank = (1 + across) / 2
		local p = turns % 1
		local there = sweep((p - rank * FAN_STAGGER) / FAN_SWEEP)
		local back = sweep((p - FAN_HALF - (1 - rank) * FAN_STAGGER) / FAN_SWEEP)
		return ring * sx * across, ring * sz * (2 * (there - back) - 1)
	end
	local th = TURN * (turns + C.MomentChain * a)
	return ring * sx * math.sin(2 * th), ring * sz * math.sin(th)
end

-- One frame (dt seconds) of a head axis's motion in a moment, err the way to its target (radians) and vel its speed
-- now: the speed that can still stop on the target (sqrt(2 accel |err|)), at most maxRate and at most the speed that
-- reaches it this frame (|err| / dt), reached changing vel by at most accel * dt; a step that would reach or pass the
-- target lands on it instead, so a held target is met and kept with no hunting either side of it; returns the step and
-- the new speed
function RaveMoments.slew(err: number, vel: number, maxRate: number, accel: number, dt: number): (number, number)
	if dt <= 0 then
		return 0, vel
	end
	local want = math.sign(err) * math.min(maxRate, math.sqrt(2 * accel * math.abs(err)), math.abs(err) / dt)
	vel += math.clamp(want - vel, -accel * dt, accel * dt)
	local step = vel * dt
	if err * step >= 0 and math.abs(step) >= math.abs(err) then
		return err, vel
	end
	return step, vel
end

return table.freeze(RaveMoments)
