--!strict
-- Offline tests for the sky car's cosmetic levels (ReplicatedStorage.DalbitSkyCar.SkyCarPose), with Kit.SkyCar from the
-- real Kit. They catch a state mapped to the wrong target for any output (a door open while the seats are locked), a
-- flight phase given the wrong glow or thrust, a cruise thruster pushing from the leading end (item 70: either end may
-- lead), legs that ignore the height, a pod swivelling the wrong way for either lead or past its range, a belt that never buckles or never comes off at Landed, a car that hovers while not operating or departs before it has
-- risen to HoverLow (item 94), a pad
-- light that brightens before the descent or stays lit after touchdown, and an output that jumps to its target at a
-- state change instead of following it. Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau
-- loads it; kit.luau's header says why Kit needs them offline), Plan straight from studio/build. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pose.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarNames = require("../SkyCarNames")
local SkyCarPath = require("../SkyCarPath")
local SkyCarPose = require("../SkyCarPose")
local SkyCarTypes = require("../SkyCarTypes")
local SkyCarVec = require("../SkyCarVec")

type Config = SkyCarTypes.Config
type CarState = SkyCarTypes.CarState
type Vec = SkyCarTypes.Vec
type Look = SkyCarPose.Look
type Motion = SkyCarPath.Motion
type Levels = SkyCarPose.Levels

local C: Config = Kit.SkyCar
local State = SkyCarNames.State
local PHASE = SkyCarPath.Phase
-- the tests' own tolerance for a float's last bits
local EPS = 1e-9
-- the steepest slope of the module's 0 to 1 ease (3p^2 - 2p^3), at p = 1/2
local EASE_SLOPE = 1.5
-- the test frame
local DT = 1 / 60
-- Root's frame: its +look end is -z, left is -x, down is -y
local FORWARD: Vec = { x = 0, y = 0, z = -1 }
local RIGHT: Vec = { x = 1, y = 0, z = 0 }
local DOWN: Vec = { x = 0, y = -1, z = 0 }
-- each pod's RigRangeDeg in these tests (test data: the car's own is its rig's attribute)
local RANGE = 25

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %.17g, got %.17g", what, expected, actual), 2)
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

-- ---------------------------------------------------------------- looks
local function axes(): { Vec }
	local out = {}
	for i = 1, C.Nozzles do
		out[i] = FORWARD
	end
	return out
end

local function ranges(): { number }
	local out = {}
	for i = 1, C.Nozzles do
		out[i] = RANGE
	end
	return out
end

-- a motion with the +look end leading; set lead for the other
local function motion(phase: SkyCarPath.Phase, height: number, turn: number, accel: number): Motion
	return { phase = phase, lead = 1, along = 0, speed = 0, turn = turn, accel = accel, height = height }
end

local function look(state: CarState, m: Motion?, seated: { [number]: number? }, isNear: boolean, now: number): Look
	return {
		state = state,
		motion = m,
		seated = seated,
		near = isNear,
		axes = axes(),
		ranges = ranges(),
		now = now,
	}
end

-- a glide high above both pads, turning
local function glide(turn: number, accel: number): Motion
	return motion(PHASE.Glide, C.LegsBelow + C.Climb, turn, accel)
end

-- a descent onto its pad, the share along run of it
local function descent(along: number): Motion
	local m = motion(PHASE.Descent, C.LegsBelow, 0, 0)
	m.along = along
	return m
end

-- ---------------------------------------------------------------- tests
test("each output's target per state", function()
	-- per state: belt on for a seated rider, door open, glow, thrust (no motion: a flight at the lift's start), hover
	-- (item 94: on the pad unless Boarding or about to lift off)
	type Row = { state: CarState, belt: number, open: number, glow: number, thrust: number, hover: number }
	local function row(state: CarState, belt: number, open: number, glow: number, thrust: number, hover: number): Row
		return { state = state, belt = belt, open = open, glow = glow, thrust = thrust, hover = hover }
	end
	local rows: { Row } = {
		row(State.Docked, 1, 1, C.GlowIdle, C.ThrustIdle, 0),
		row(State.Boarding, 1, 1, C.GlowIdle, C.ThrustIdle, C.HoverLow),
		row(State.Holding, 1, 0, C.GlowIdle, C.ThrustIdle, 0),
		row(State.Flying, 1, 0, C.GlowSwell, C.ThrustSwell, C.HoverLow),
		row(State.Landed, 0, 1, C.GlowIdle, C.ThrustIdle, 0),
		row(State.Returning, 1, 0, C.GlowSwell, C.ThrustSwell, C.HoverLow),
	}
	-- every state has its row
	local count = 0
	for _ in State do
		count += 1
	end
	check(#rows == count, "a state has no row")
	for _, e in rows do
		local state: CarState = e.state
		local L = SkyCarPose.settled(look(state, nil, { [1] = 0 }, false, 0), C)
		near(L.belts[1], e.belt, state .. " belt 1 (seated)")
		near(L.belts[2], 0, state .. " belt 2 (free)")
		near(L.doorOpen, e.open, state .. " door open")
		near(L.legsUp, 0, state .. " legs down on the pad")
		near(L.hover, e.hover, state .. " hover")
		near(SkyCarPose.readyIn(L, C), if e.hover > 0 then 0 else C.SinkTime, state .. " time to HoverLow")
		near(L.glow, e.glow, state .. " glow")
		for i = 1, C.Thrusters do
			near(L.thrust[i], e.thrust, state .. " thrust " .. i)
		end
		local s = (e.glow - C.GlowIdle) / (C.GlowSwell - C.GlowIdle)
		near(L.sound.volume, C.VolumeLow + (C.VolumeHigh - C.VolumeLow) * s, state .. " volume")
		near(L.sound.pitch, C.PitchLow + (C.PitchHigh - C.PitchLow) * s, state .. " pitch")
		near(L.padGlow, 0, state .. " pad lights with no descent")
		for i = 1, C.Nozzles do
			near(L.swivels[i], 0, state .. " swivel " .. i .. " off the glide")
		end
	end
end)

test("the flight's phases: glow, thrust, legs and swivel", function()
	local turn = RANGE / C.SwivelGain / 2
	local cases: { { m: Motion, glow: number, thrust: number?, up: number, swivel: boolean } } = {
		{ m = motion(PHASE.Lift, 0, turn, 0), glow = C.GlowSwell, thrust = C.ThrustSwell, up = 0, swivel = false },
		{
			m = motion(PHASE.Lift, C.LegsBelow, turn, 0),
			glow = C.GlowSwell,
			thrust = C.ThrustSwell,
			up = 1,
			swivel = false,
		},
		-- the glide's thrust per end is the next test's
		{ m = glide(turn, 0), glow = C.GlowCruise, thrust = nil, up = 1, swivel = true },
		{ m = motion(PHASE.Descent, 0, turn, 0), glow = C.GlowSwell, thrust = C.ThrustSwell, up = 0, swivel = false },
	}
	for _, c in cases do
		local what = c.m.phase .. " at " .. c.m.height
		local L = SkyCarPose.settled(look(State.Flying, c.m, {}, false, 0), C)
		near(L.glow, c.glow, what .. " glow")
		local thrust = c.thrust
		if thrust ~= nil then
			for i = 1, C.Thrusters do
				near(L.thrust[i], thrust, what .. " thrust " .. i)
			end
		end
		near(L.legsUp, c.up, what .. " legs up")
		check((L.swivels[1] ~= 0) == c.swivel, what .. " swivel " .. L.swivels[1])
	end
end)

test("the trailing thruster pushes in each direction; the leading one idles; both swell to lift and land", function()
	for _, lead in { 1, -1 } do
		local m = glide(0, 0)
		m.lead = lead
		local L = SkyCarPose.settled(look(State.Flying, m, {}, false, 0), C)
		local pushing = 0
		for i = 1, C.Thrusters do
			local trailing = SkyCarNames.thrusterEnd(i) == -lead
			near(L.thrust[i], if trailing then C.ThrustCruise else C.ThrustIdle, "lead " .. lead .. " thrust " .. i)
			if trailing then
				pushing += 1
			end
		end
		check(pushing > 0, "lead " .. lead .. ": no thruster at the trailing end")
		for _, phase: SkyCarPath.Phase in { PHASE.Lift, PHASE.Descent } do
			local swell = motion(phase, C.LegsBelow, 0, 0)
			swell.lead = lead
			local S = SkyCarPose.settled(look(State.Flying, swell, {}, false, 0), C)
			for i = 1, C.Thrusters do
				near(S.thrust[i], C.ThrustSwell, "lead " .. lead .. " " .. phase .. " thrust " .. i)
			end
		end
	end
	check(SkyCarNames.thrusterEnd(1) == 1 and SkyCarNames.thrusterEnd(2) == -1, "CruiseA is not the +look end's")
end)

test("the hover: on the pad not operating, at HoverLow to board and before lift-off", function()
	-- a player near or a rider seated keeps a resting car on its pad, legs down
	for _, seated in { {}, { [2] = 0 } } do
		for _, isNear in { false, true } do
			local L = SkyCarPose.settled(look(State.Docked, nil, seated, isNear, 0), C)
			near(L.hover, 0, "docked on the pad")
			near(L.legsUp, 0, "docked legs down")
		end
	end
	-- Boarding rises over SinkTime: halfway at half of it, at HoverLow at the end
	local L = SkyCarPose.settled(look(State.Docked, nil, {}, true, 0), C)
	SkyCarPose.step(L, look(State.Boarding, nil, {}, true, C.SinkTime / 2), C)
	near(L.hover, C.HoverLow / 2, "half the rise")
	near(SkyCarPose.readyIn(L, C), C.SinkTime / 2, "half the rise left before a departure")
	SkyCarPose.step(L, look(State.Boarding, nil, {}, true, C.SinkTime), C)
	near(L.hover, C.HoverLow, "the rise's end")
	near(SkyCarPose.readyIn(L, C), 0, "ready to lift off")
	-- an instant departure from the pad (an NPC trip): Flying rises to HoverLow by readyIn, then touchdown sinks
	local D = SkyCarPose.settled(look(State.Docked, nil, {}, false, 0), C)
	SkyCarPose.step(D, look(State.Flying, nil, {}, false, 0), C)
	local ready = SkyCarPose.readyIn(D, C)
	near(ready, C.SinkTime, "a departure from the pad waits SinkTime")
	SkyCarPose.step(D, look(State.Flying, nil, {}, false, ready), C)
	near(D.hover, C.HoverLow, "at HoverLow at Start")
	SkyCarPose.step(D, look(State.Landed, nil, {}, false, ready + C.SinkTime), C)
	near(D.hover, 0, "Landed settles onto the pad")
	near(D.legsUp, 0, "Landed legs down")
end)

test("the belt buckles over BeltTime and unbuckles at Landed", function()
	local L = SkyCarPose.settled(look(State.Boarding, nil, {}, true, 0), C)
	near(L.belts[1], 0, "free seat")
	SkyCarPose.step(L, look(State.Boarding, nil, { [1] = 0 }, true, C.BeltTime / 2), C)
	near(L.belts[1], 0.5, "half buckled")
	SkyCarPose.step(L, look(State.Boarding, nil, { [1] = 0 }, true, C.BeltTime), C)
	near(L.belts[1], 1, "buckled")
	-- Landed comes in on the same frame: the belt starts from where it was
	local landed = C.BeltTime
	SkyCarPose.step(L, look(State.Landed, nil, { [1] = 0 }, true, landed), C)
	near(L.belts[1], 1, "Landed's first frame: no jump")
	SkyCarPose.step(L, look(State.Landed, nil, { [1] = 0 }, true, landed + C.BeltTime / 2), C)
	near(L.belts[1], 0.5, "half unbuckled")
	SkyCarPose.step(L, look(State.Landed, nil, { [1] = 0 }, true, landed + C.BeltTime), C)
	near(L.belts[1], 0, "unbuckled")
end)

test("the swivel leans the exhaust against the acceleration, capped at the pod's range", function()
	local small = RANGE / C.SwivelGain / 2
	-- a left turn (+turn) about the forward axis, then forward accel about the right axis: in each the turned exhaust
	-- leans away from the push
	-- with the -look end leading the travel is Root's +z, so each push in Root's frame turns round
	local cases: { { axis: Vec, m: Motion, push: Vec } } = {
		{ axis = FORWARD, m = glide(small, 0), push = { x = -1, y = 0, z = 0 } },
		{ axis = FORWARD, m = glide(-small, 0), push = { x = 1, y = 0, z = 0 } },
		{ axis = RIGHT, m = glide(0, small), push = FORWARD },
		{ axis = RIGHT, m = glide(0, -small), push = SkyCarVec.scale(FORWARD, -1) },
	}
	-- either sign of RigRangeDeg (SkyCarNames' rule: the build writes the recipe's turn negated): the glue's turn, the
	-- share times the signed range, leans the same way
	for _, range in { RANGE, -RANGE } do
		for _, lead in { 1, -1 } do
			for n, c in cases do
				c.m.lead = lead
				local lk = look(State.Flying, c.m, {}, false, 0)
				lk.axes[1] = c.axis
				lk.ranges[1] = range
				local share = SkyCarPose.settled(lk, C).swivels[1]
				local deg = share * range
				local what = "range " .. range .. " lead " .. lead .. " case " .. n
				near(math.abs(share), 1 / 2, what .. " size")
				check(
					SkyCarVec.dot(SkyCarVec.rotate(DOWN, c.axis, math.rad(deg)), SkyCarVec.scale(c.push, lead)) < 0,
					what .. " leans with the push: " .. deg
				)
			end
		end
	end
	for _, sign in { 1, -1 } do
		local L = SkyCarPose.settled(look(State.Flying, glide(sign * small * 10, 0), {}, false, 0), C)
		near(math.abs(L.swivels[1]), 1, "the cap")
	end
	-- a pod with no range does not swivel
	local still = look(State.Flying, glide(small, 0), {}, false, 0)
	still.ranges[1] = 0
	near(SkyCarPose.settled(still, C).swivels[1], 0, "no range")
end)

test("every output follows its target: no jump at any state change", function()
	-- a full trip: docked with a player near, a rider sits, waits for the pad, lifts, glides turning and braking,
	-- descends, lands, the rider stands, the car flies home and docks
	local trip: { { state: CarState, m: Motion?, seated: { [number]: number? }, isNear: boolean } } = {
		{ state = State.Docked, seated = {}, isNear = false },
		{ state = State.Docked, seated = {}, isNear = true },
		{ state = State.Boarding, seated = { [1] = 0 }, isNear = true },
		{ state = State.Holding, seated = { [1] = 0 }, isNear = true },
		{ state = State.Flying, m = motion(PHASE.Lift, 0, 0, 0), seated = { [1] = 0 }, isNear = true },
		{ state = State.Flying, m = glide(RANGE, -RANGE), seated = { [1] = 0 }, isNear = false },
		{ state = State.Flying, m = descent(1), seated = { [1] = 0 }, isNear = false },
		{ state = State.Landed, seated = { [1] = 0 }, isNear = true },
		{ state = State.Landed, seated = {}, isNear = false },
		{ state = State.Returning, m = motion(PHASE.Lift, 0, 0, 0), seated = {}, isNear = false },
		{ state = State.Docked, seated = {}, isNear = false },
	}
	local glowSpan = math.max(C.GlowIdle, C.GlowCruise, C.GlowSwell) - math.min(C.GlowIdle, C.GlowCruise, C.GlowSwell)
	local thrustSpan = math.max(C.ThrustIdle, C.ThrustCruise, C.ThrustSwell)
		- math.min(C.ThrustIdle, C.ThrustCruise, C.ThrustSwell)
	local glowRate = glowSpan / C.GlowTime
	local soundShare = glowRate / (C.GlowSwell - C.GlowIdle)
	-- each output's most change per second
	local rate = {
		belt = EASE_SLOPE / C.BeltTime,
		doorOpen = EASE_SLOPE / C.DoorTime,
		legsUp = EASE_SLOPE / C.LegTime,
		hover = EASE_SLOPE * C.HoverLow / C.SinkTime,
		swivel = 1 / C.SwivelTime,
		glow = glowRate,
		thrust = thrustSpan / C.GlowTime,
		volume = soundShare * math.abs(C.VolumeHigh - C.VolumeLow),
		pitch = soundShare * math.abs(C.PitchHigh - C.PitchLow),
		padGlow = 1 / C.PadGlowTime,
	}
	-- each leg of the trip runs long enough for every output to settle
	local hold = math.max(C.BeltTime, C.DoorTime, C.LegTime, C.SinkTime, C.GlowTime, C.SwivelTime, C.PadGlowTime) * 2
	local function snap(L: Levels): { [string]: { number } }
		return {
			belt = table.clone(L.belts),
			doorOpen = { L.doorOpen },
			legsUp = { L.legsUp },
			hover = { L.hover },
			swivel = table.clone(L.swivels),
			glow = { L.glow },
			thrust = table.clone(L.thrust),
			volume = { L.sound.volume },
			pitch = { L.sound.pitch },
			padGlow = { L.padGlow },
		}
	end
	local first = trip[1]
	local L = SkyCarPose.settled(look(first.state, first.m, first.seated, first.isNear, 0), C)
	local now = 0
	for n, leg in trip do
		local frames = math.ceil(hold / DT)
		for _ = 1, frames do
			local before = snap(L)
			now += DT
			SkyCarPose.step(L, look(leg.state, leg.m, leg.seated, leg.isNear, now), C)
			for key, after in snap(L) do
				for i, v in after do
					local moved = math.abs(v - before[key][i])
					check(
						moved <= rate[key] * DT + EPS,
						string.format("leg %d %s %s %d jumps %.6g", n, leg.state, key, i, moved)
					)
				end
			end
		end
		-- and it settles where settled() puts it
		local want = SkyCarPose.settled(look(leg.state, leg.m, leg.seated, leg.isNear, now), C)
		for key, got in snap(L) do
			for i, v in got do
				near(v, snap(want)[key][i], string.format("leg %d %s %s %d settles", n, leg.state, key, i))
			end
		end
	end
end)

test("the pad lights rise over the descent onto the pad and fall after touchdown", function()
	-- a real flight between two pads (test data): the lights stay dark through the lift and the glide, so the pad the
	-- car leaves never brightens, are full at touchdown, and fall over PadGlowTime once the car has Landed
	local function pad(id: string, pos: Vec, out: Vec): SkyCarTypes.Pad
		return {
			id = id,
			bay = id,
			bayName = id,
			role = SkyCarNames.Role.Arrival,
			pos = pos,
			out = out,
			climb = C.Climb,
		}
	end
	local from = pad("from", SkyCarVec.new(0, 600, 0), SkyCarVec.new(0, 0, -1))
	local to = pad("to", SkyCarVec.new(-300, 400, -250), SkyCarVec.new(1, 0, 0))
	local plan = SkyCarPath.plan(from, to, C, from.out)
	local flight = SkyCarPath.duration(plan)
	local _, m0 = SkyCarPath.pose(plan, 0)
	local L = SkyCarPose.settled(look(State.Flying, m0, { [1] = 0 }, false, 0), C)
	local now = 0
	while now < flight do
		now = math.min(flight, now + DT)
		local _, m = SkyCarPath.pose(plan, now)
		SkyCarPose.step(L, look(State.Flying, m, { [1] = 0 }, false, now), C)
		if m.phase ~= PHASE.Descent then
			near(L.padGlow, 0, "the pad lights before the descent, " .. m.phase)
		end
	end
	near(L.padGlow, 1, "the pad lights at touchdown")
	local landed = now
	SkyCarPose.step(L, look(State.Landed, nil, { [1] = 0 }, true, landed + C.PadGlowTime / 2), C)
	near(L.padGlow, 0.5, "half faded")
	SkyCarPose.step(L, look(State.Landed, nil, { [1] = 0 }, true, landed + C.PadGlowTime), C)
	near(L.padGlow, 0, "faded")
	-- a car first seen mid-descent shows the descent's run
	near(SkyCarPose.settled(look(State.Returning, descent(0.25), {}, false, 0), C).padGlow, 0.25, "settled mid-descent")
end)

-- ---------------------------------------------------------------- lamps
local END_A, END_B = SkyCarNames.thrusterEnd(1), SkyCarNames.thrusterEnd(2)

local function targets(lamp: SkyCarPose.Lamp): SkyCarPose.LampTargets
	local into: SkyCarPose.LampTargets = {
		head = { [END_A] = 0, [END_B] = 0 },
		tail = { [END_A] = 0, [END_B] = 0 },
		plate = { [END_A] = false, [END_B] = false },
		landing = 0,
	}
	SkyCarPose.lampTargets(into, lamp, C)
	return into
end

local function lampIn(player: boolean, piloted: boolean, moving: boolean, tail: number, height: number): SkyCarPose.Lamp
	return { player = player, piloted = piloted, moving = moving, tail = tail, height = height }
end

test("lamps: a seated pilot lights the head at the far end and the tail at the tail end", function()
	local t = targets(lampIn(true, true, false, END_A, C.Landing.Light.Range + 1))
	near(t.head[END_B], C.Lamps.HeadLevel, "head at the end the pilot faces")
	near(t.head[END_A], 0, "no head at the tail end")
	near(t.tail[END_A], C.Lamps.TailLevel, "tail at the tail end")
	near(t.tail[END_B], 0, "no tail at the head end")
	local u = targets(lampIn(true, true, false, END_B, 0))
	near(u.head[END_A], C.Lamps.HeadLevel, "swapped: head at A")
	near(u.tail[END_B], C.Lamps.TailLevel, "swapped: tail at B")
end)

test("lamps: a parked empty player car and every fleet car stay dark, a drop-in or fly-off lights", function()
	local parked = targets(lampIn(true, false, false, END_A, 0))
	local fleet = targets(lampIn(false, true, true, END_A, 0))
	for _, e in { END_A, END_B } do
		near(parked.head[e] + parked.tail[e], 0, "parked empty is dark")
		near(fleet.head[e] + fleet.tail[e], 0, "a fleet car is dark")
		check(not fleet.plate[e], "a fleet car's plate is off")
	end
	near(parked.landing + fleet.landing, 0, "no landing light when dark")
	local flying = targets(lampIn(true, false, true, END_B, 0))
	near(flying.head[END_A], C.Lamps.HeadLevel, "a scripted flight lights the head")
end)

test("lamps: the plate is lit at the tail end of any player car, even parked", function()
	local t = targets(lampIn(true, false, false, END_A, 0))
	check(t.plate[END_A] and not t.plate[END_B], "parked: only the tail end's plate")
	local u = targets(lampIn(true, true, false, END_B, 0))
	check(u.plate[END_B] and not u.plate[END_A], "the tail follows the pilot's bench")
end)

test("lamps: a fly-off led with its red tail lamps", function()
	local flight = glide(0, 0)
	flight.lead = END_A
	local trailing = SkyCarPose.tailEndOf(true, flight, END_A) -- the Tail attribute names the leading end
	local t = targets(lampIn(true, false, true, trailing, 0))
	near(t.head[END_A], C.Lamps.HeadLevel, "the leading end shows white")
	near(t.tail[END_B], C.Lamps.TailLevel, "the trailing end shows red")
	check(t.plate[END_B] and not t.plate[END_A], "the plate is at the trailing end")
	check(SkyCarPose.tailEndOf(false, flight, END_A) == END_A, "parked or piloted keeps the Tail attribute")
	check(SkyCarPose.tailEndOf(true, nil, END_B) == END_B, "no flight plan keeps the Tail attribute")
end)

test("lamps: the landing light is on only within its reach", function()
	near(targets(lampIn(true, true, false, END_A, C.Landing.Light.Range)).landing, 1, "at the reach")
	near(targets(lampIn(true, true, false, END_A, C.Landing.Light.Range + 0.5)).landing, 0, "beyond the reach")
end)

test("lamps: levels cross-fade over GlowTime and a car with no lamps is dark", function()
	local lit = look(State.Docked, nil, {}, false, 0)
	check(SkyCarPose.settled(lit, C).lamps.landing == 0, "no lamp input: dark")
	lit.lamp = lampIn(true, true, false, END_A, 0)
	local L = SkyCarPose.settled(look(State.Docked, nil, {}, false, 0), C)
	SkyCarPose.step(L, lit, C)
	near(L.lamps.head[END_B], 0, "no jump at the first frame's clock")
	lit.now = C.GlowTime / 2
	SkyCarPose.step(L, lit, C)
	near(L.lamps.head[END_B], C.Lamps.HeadLevel / 2, "half way")
	lit.now = C.GlowTime * 2
	SkyCarPose.step(L, lit, C)
	near(L.lamps.head[END_B], C.Lamps.HeadLevel, "head up")
	near(L.lamps.tail[END_A], C.Lamps.TailLevel, "tail up")
	check(L.lamps.plate[END_A], "plate lit")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_pose: " .. table.concat(failed, ", "))
end
