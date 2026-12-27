--!strict
-- Offline tests for the sky car's flight path (ReplicatedStorage.DalbitSkyCar.SkyCarPath) with the real Kit.SkyCar.
-- Each test names the failure it catches: a jump at a phase seam or inside the glide, a flight that misses its pads, a
-- glide that sags below the climb tops, a height that turns back, is not steady in the middle or descends steeper than
-- the ease allows (item 58), a bank away from the turn or a look that pitches, a path that depends on its direction, a
-- pad pair that needs a table, a flight that does not last FlightTime, a sweep that turns the long way or picks a half
-- turn's side by float noise, and, the car having no front (item 70): a car that turns round to point one end forward,
-- a descent that turns, a next flight that does not start from the last one's rest, and a client plan from the
-- attributes' single floats that differs from the server's. Kit comes in as source text with the stubs' host
-- (studio/npc/tests/kitload.luau loads it; kit.luau's header says why Kit needs them offline). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_path.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarPath = require("../SkyCarPath")
local SkyCarNames = require("../SkyCarNames")
local SkyCarTypes = require("../SkyCarTypes")
local SkyCarVec = require("../SkyCarVec")

type Vec = SkyCarTypes.Vec
type Pad = SkyCarTypes.Pad
type Pose = SkyCarTypes.Pose

local C: SkyCarTypes.Config = Kit.SkyCar
local UP = SkyCarVec.UP

-- the tests' own tolerances: a float's rounding, a stud's hundredth (the arc-length table's lookup), and the step
-- either side of a seam (seconds), where the eased speed is near zero so the pose barely moves
local EPS = 1e-9
local STUD = 1e-2
local SEAM_STEP = 1e-4
-- the glide's scan: its steps, and the most a step may move the look or up vector (a smooth turn's step is far less)
local SCAN = 2000
local FRAME_STEP = 0.02
-- how far below the lower climb top the glide may dip, in studs: the table's rounding only
local SAG = 1e-6
-- the glide's slope measured between scan steps strays from the rule's by the chords' rounding against the plan
-- table's: a relative share (measured: 2e-5 on the 550-stud steep pair, 1.2e-4 on the 1,560-stud glide, whose table
-- segments are longest; a thousandth of a degree)
local SLOPE_SHARE = 2.5e-4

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
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end
local function near(a: Vec, b: Vec, tol: number, what: string)
	local d = SkyCarVec.len(SkyCarVec.sub(a, b))
	if d > tol then
		error(
			string.format(
				"%s: (%.6f, %.6f, %.6f) vs (%.6f, %.6f, %.6f), %.3g apart",
				what,
				a.x,
				a.y,
				a.z,
				b.x,
				b.y,
				b.z,
				d
			),
			2
		)
	end
end
local function finite(n: number): boolean
	return n == n and math.abs(n) < math.huge
end
local v = SkyCarVec.new
local function above(p: Vec, h: number): Vec
	return SkyCarVec.add(p, SkyCarVec.scale(UP, h))
end

local function pad(id: string, bay: string, pos: Vec, out: Vec, climb: number): Pad
	return {
		id = id,
		bay = bay,
		bayName = string.upper(bay),
		role = SkyCarNames.Role.Home,
		pos = pos,
		out = out,
		climb = climb,
	}
end

-- Two pads whose glide turns left: A faces north (-Z), B lies north-west and faces east, so the car arrives
-- heading west.
local A = pad("a1", "alpha", v(0, 600, 0), v(0, 0, -1), C.Climb)
local B = pad("b1", "beta", v(-420, 590, -380), v(1, 0, 0), C.Climb)
-- A third pad anywhere: off-axis out, its own climb, far lower than A
local P = pad("c1", "gamma", v(733.3, 212.7, 91.1), v(-0.3, 0, 0.8), 37.5)
-- A pad far below A and near it in plan, as the bays are (item 58): a steep pair
local D = pad("d1", "delta", v(-260, 268, -330), v(1, 0, 0), C.Climb)

-- a flight from a car parked facing its pad's out direction, as the build parks it
local function planOf(from: Pad, to: Pad): SkyCarPath.Plan
	return SkyCarPath.plan(from, to, C, from.out)
end

local function lookOf(pose: Pose): Vec
	local h = SkyCarVec.unit(SkyCarVec.flat(pose.look))
	assert(h ~= nil, "a vertical look")
	return h
end

local function glideTimes(_plan: SkyCarPath.Plan): (number, number)
	return C.LiftTime, C.FlightTime - C.DescentTime
end

-- The glide scanned in SCAN steps: each step's plan distance and height change, and the plan length they sum to.
local function scanGlide(plan: SkyCarPath.Plan): ({ number }, { number }, number)
	local g0, g1 = glideTimes(plan)
	local runs, rises, total = {}, {}, 0
	local prev = SkyCarPath.pose(plan, g0).pos
	for i = 1, SCAN do
		local here = SkyCarPath.pose(plan, g0 + (g1 - g0) * i / SCAN).pos
		local run = SkyCarVec.len(SkyCarVec.flat(SkyCarVec.sub(here, prev)))
		runs[i], rises[i] = run, here.y - prev.y
		total += run
		prev = here
	end
	return runs, rises, total
end

-- ---------------------------------------------------------------- tests
test("packed coordinates and flat distances match vector samples through touchdown", function()
	local below = pad("below", A.bay, v(A.pos.x, P.pos.y, A.pos.z), A.out, A.climb)
	local sink = SkyCarPath.plan(A, below, C, A.out, true)
	for _, p in { planOf(P, B), planOf(A, B), planOf(A, below), planOf(A, A), sink } do
		local n = #p.arcs - 1
		check(#p.points == 2 * #p.arcs and #p.flats == #p.arcs, "sample count")
		check(if p == sink then n == -1 else n > 0, "vertical-only skips sampling")
		local prev: Vec? = nil
		local total = 0
		for i = 0, n do
			local s = i / n
			local w = 1 - s
			local a, b, c, d = w * w * w, 3 * w * w * s, 3 * w * s * s, s * s * s
			local point = SkyCarVec.add(
				SkyCarVec.add(
					SkyCarVec.add(SkyCarVec.scale(p.p0, a), SkyCarVec.scale(p.p1, b)),
					SkyCarVec.scale(p.p2, c)
				),
				SkyCarVec.scale(p.p3, d)
			)
			if prev ~= nil then
				total += SkyCarVec.len(SkyCarVec.flat(SkyCarVec.sub(point, prev)))
			end
			check(p.points[2 * i + 1] == point.x and p.points[2 * i + 2] == point.z, "packed point " .. i)
			check(p.flats[i + 1] == total, "flat distance " .. i)
			prev = point
		end
		check(p.planLength == total, "total flat distance")
		local final = SkyCarPath.pose(p, SkyCarPath.duration(p))
		near(final.pos, above(p.to.pos, C.HoverLow), EPS, "touchdown")
		near(final.look, SkyCarPath.restLook(p), EPS, "rest heading")
		near(final.up, UP, EPS, "level at rest")
	end
end)

test("every seam is continuous in position, heading and bank, with no speed; the glide has no jump", function()
	for _, pair in { { A, B }, { B, A }, { A, P }, { P, B } } do
		local plan = planOf(pair[1], pair[2])
		local g0, g1 = glideTimes(plan)
		for _, seam in { g0, g1 } do
			local before, mb = SkyCarPath.pose(plan, seam - SEAM_STEP)
			local after, ma = SkyCarPath.pose(plan, seam + SEAM_STEP)
			near(before.pos, after.pos, STUD, "position at a seam")
			near(before.look, after.look, STUD, "look at a seam")
			near(before.up, after.up, STUD, "up at a seam")
			near(after.up, UP, STUD, "level at a seam")
			check(math.abs(mb.speed) < STUD and math.abs(ma.speed) < STUD, "speed at a seam")
			check(math.abs(mb.height - ma.height) < STUD, "height at a seam")
		end
		local prev = SkyCarPath.pose(plan, g0)
		local dt = (g1 - g0) / SCAN
		-- the most a step may move: the glide's peak speed (1.875 x the average under the minimum-jerk ease) times dt
		local reach = 2 * SkyCarPath.length(plan) / (g1 - g0) * dt + STUD
		for i = 1, SCAN do
			local here = SkyCarPath.pose(plan, g0 + i * dt)
			near(prev.pos, here.pos, reach, "a jump in the glide")
			near(prev.look, here.look, FRAME_STEP, "a turn's jump in the glide")
			near(prev.up, here.up, FRAME_STEP, "a bank's jump in the glide")
			prev = here
		end
	end
end)

test("the path starts and ends on the pads, from its start heading to its arrival heading, and t is clamped", function()
	for _, pair in { { A, B }, { P, A } } do
		local from, to = pair[1], pair[2]
		local plan = planOf(from, to)
		local d = SkyCarPath.duration(plan)
		local first, m0 = SkyCarPath.pose(plan, 0)
		near(first.pos, above(from.pos, C.HoverLow), EPS, "the start")
		near(first.look, assert(SkyCarVec.unit(from.out)), EPS, "the start's heading")
		check(m0.phase == SkyCarPath.Phase.Lift and m0.speed == 0, "the start is a still lift")
		local last, m1 = SkyCarPath.pose(plan, d)
		near(last.pos, above(to.pos, C.HoverLow), EPS, "the end")
		near(last.look, SkyCarVec.scale(assert(SkyCarVec.unit(to.out)), -1), EPS, "the end's heading: as it arrived")
		near(last.look, SkyCarPath.restLook(plan), EPS, "the end's heading is not restLook")
		check(m1.phase == SkyCarPath.Phase.Descent and math.abs(m1.speed) < EPS, "the end is a still descent")
		near(SkyCarPath.pose(plan, -5).pos, first.pos, EPS, "t below 0")
		near(SkyCarPath.pose(plan, d + 5).pos, last.pos, EPS, "t past the duration")
		local top = SkyCarPath.pose(plan, C.LiftTime)
		near(top.pos, above(from.pos, from.climb), EPS, "the climb top T_A")
	end
end)

test("the glide stays above the lower climb top", function()
	for _, pair in { { A, B }, { B, A }, { A, P }, { P, A } } do
		local from, to = pair[1], pair[2]
		local plan = planOf(from, to)
		local floor = math.min(from.pos.y + from.climb, to.pos.y + to.climb) - SAG
		local g0, g1 = glideTimes(plan)
		for i = 0, SCAN do
			local pose, motion = SkyCarPath.pose(plan, g0 + (g1 - g0) * i / SCAN)
			check(motion.phase == SkyCarPath.Phase.Glide or i == SCAN, "not the glide inside its times")
			check(pose.pos.y >= floor, string.format("the glide dips to %.3f under %.3f", pose.pos.y, floor))
		end
	end
end)

test("the bank leans toward the turn, the body is level apart from the bank, and the frame is true", function()
	local plan = planOf(A, B)
	local g0, g1 = glideTimes(plan)
	local leftTurns = 0
	for i = 1, SCAN - 1 do
		local u = i / SCAN
		local pose, m = SkyCarPath.pose(plan, g0 + (g1 - g0) * u)
		check(
			math.abs(SkyCarVec.len(pose.look) - 1) < EPS and math.abs(SkyCarVec.len(pose.up) - 1) < EPS,
			"a unit frame"
		)
		check(math.abs(SkyCarVec.dot(pose.look, pose.up)) < EPS, "look and up square")
		local lean = SkyCarVec.dot(pose.up, SkyCarVec.cross(UP, lookOf(pose)))
		if math.abs(m.turn) > STUD then
			check((lean > 0) == (m.turn > 0), string.format("the bank leans %.4f against a turn of %.4f", lean, m.turn))
			if m.turn > 0 then
				leftTurns += 1
			end
		end
		check(math.asin(math.abs(lean)) <= math.rad(C.BankMax) + EPS, "the bank past BankMax")
		check(math.abs(pose.look.y) < EPS, "the nose pitches")
		check((u < 0.5) == (m.accel > 0) or math.abs(m.accel) < EPS, "the glide speeds up then brakes")
	end
	check(leftTurns > 0, "the north-to-west glide never turns left")
end)

test("the height runs one way, steady through the middle, and no steeper than the ease allows (item 58)", function()
	for _, pair in { { A, D }, { D, A }, { A, B }, { P, B } } do
		local from, to = pair[1], pair[2]
		local plan = planOf(from, to)
		local runs, rises, planLength = scanGlide(plan)
		local drop = (to.pos.y + to.climb) - (from.pos.y + from.climb)
		local what = from.id .. " to " .. to.id
		-- the rule's middle slope: the mean over the plan length, over 1 - EaseShare
		local middle = drop / planLength / (1 - C.EaseShare)
		local flown = 0
		for i = 1, SCAN do
			check(rises[i] * drop >= -EPS, what .. ": the height turns back at step " .. i)
			local from_, to_ = flown / planLength, (flown + runs[i]) / planLength
			flown += runs[i]
			if runs[i] > EPS and from_ > C.EaseShare and to_ < 1 - C.EaseShare then
				local slope = rises[i] / runs[i]
				check(
					math.abs(slope - middle) <= SLOPE_SHARE * math.abs(middle) + EPS,
					string.format("%s: the middle's slope %.6f at step %d is not %.6f", what, slope, i, middle)
				)
			end
		end
	end
	-- the steep pair's steepest descent is at most the bound its pads give
	local plan = planOf(A, D)
	local runs, rises, planLength = scanGlide(plan)
	local drop = math.abs((D.pos.y + D.climb) - (A.pos.y + A.climb))
	local bound = math.atan(drop / planLength / (1 - C.EaseShare))
	local steepest = 0
	for i = 1, SCAN do
		if runs[i] > EPS then
			steepest = math.max(steepest, math.atan(math.abs(rises[i]) / runs[i]))
		end
	end
	check(
		steepest <= bound * (1 + SLOPE_SHARE),
		string.format("the steepest descent %.3f deg is past the bound %.3f deg", math.deg(steepest), math.deg(bound))
	)
end)

test("reversing the pads reverses the glide's positions", function()
	for _, pair in { { A, B }, { A, P } } do
		local go, back = planOf(pair[1], pair[2]), planOf(pair[2], pair[1])
		check(math.abs(SkyCarPath.length(go) - SkyCarPath.length(back)) < STUD, "the two glides' lengths differ")
		local g0, g1 = glideTimes(go)
		local span = g1 - g0
		for i = 0, 100 do
			local tau = span * i / 100
			near(
				SkyCarPath.pose(go, g0 + tau).pos,
				SkyCarPath.pose(back, g0 + span - tau).pos,
				STUD,
				"the reversed glide"
			)
		end
	end
end)

test("a third pad anywhere gives a valid path from its pad record alone", function()
	for _, pair in { { P, A }, { B, P } } do
		local plan = planOf(pair[1], pair[2])
		local d = SkyCarPath.duration(plan)
		check(finite(d) and d > C.LiftTime + C.DescentTime, "no glide")
		local lastAlong = -1
		local lastPhase = SkyCarPath.Phase.Lift
		for i = 0, SCAN do
			local pose, m = SkyCarPath.pose(plan, d * i / SCAN)
			for _, n in { pose.pos.x, pose.pos.y, pose.pos.z, pose.look.x, pose.look.z, pose.up.y, m.turn, m.accel } do
				check(finite(n), "a value that is not finite")
			end
			check(m.along >= 0 and m.along <= 1 and m.speed >= 0, "along outside 0 to 1, or a negative speed")
			if m.phase == lastPhase then
				check(m.along >= lastAlong - EPS, "along runs backward")
			end
			lastAlong, lastPhase = m.along, m.phase
			check(m.height >= C.HoverLow - EPS, "a height below the pad's hover: the legs would drop in the air")
		end
	end
end)

test("every flight lasts FlightTime, whatever its pads", function()
	for _, pair in { { A, B }, { P, A }, { A, D } } do
		local plan = planOf(pair[1], pair[2])
		check(math.abs(SkyCarPath.duration(plan) - C.FlightTime) < EPS, "the duration is not FlightTime")
		-- the length is the curve's, not the chord's: never shorter than the straight line between the climb tops
		local chord = SkyCarVec.len(SkyCarVec.sub(above(pair[2].pos, pair[2].climb), above(pair[1].pos, pair[1].climb)))
		check(SkyCarPath.length(plan) >= chord, "a glide shorter than its chord")
	end
end)

test("sweep turns the shorter way, and left at a half turn", function()
	local north, west, east = v(0, 0, -1), v(-1, 0, 0), v(1, 0, 0)
	check(math.abs(SkyCarPath.sweep(north, west) - math.pi / 2) < EPS, "north to west is not a quarter left")
	check(math.abs(SkyCarPath.sweep(north, east) + math.pi / 2) < EPS, "north to east is not a quarter right")
	check(SkyCarPath.sweep(east, west) == math.pi, "a half turn does not go left")
	check(SkyCarPath.sweep(west, east) == math.pi, "a half turn does not go left")
	-- a half turn off by float noise either way still goes left
	local noisy = assert(SkyCarVec.unit(v(1, 0, 1e-12)))
	check(SkyCarPath.sweep(west, noisy) == math.pi, "noise picks a half turn's side")
	noisy = assert(SkyCarVec.unit(v(1, 0, -1e-12)))
	check(SkyCarPath.sweep(west, noisy) == math.pi, "noise picks a half turn's side")
end)

-- the yaw a flight's look turns through, summed over a scan of the whole flight, and the track's own turn, summed over
-- the glide's flat chords between its scanned positions, both in radians: a car that turns round shows as more yaw
-- than its track's
local function yawTotals(plan: SkyCarPath.Plan): (number, number)
	local d = SkyCarPath.duration(plan)
	local prevLook = lookOf((SkyCarPath.pose(plan, 0)))
	local look = 0
	for i = 1, SCAN do
		local h = lookOf((SkyCarPath.pose(plan, d * i / SCAN)))
		look += math.abs(SkyCarPath.sweep(prevLook, h))
		prevLook = h
	end
	local g0, g1 = glideTimes(plan)
	local prevPos = SkyCarPath.pose(plan, g0).pos
	local prevChord: Vec? = nil
	local track = 0
	for i = 1, SCAN do
		local pos = SkyCarPath.pose(plan, g0 + (g1 - g0) * i / SCAN).pos
		local chord = SkyCarVec.unit(SkyCarVec.flat(SkyCarVec.sub(pos, prevPos)))
		if chord ~= nil then
			if prevChord ~= nil then
				track += math.abs(SkyCarPath.sweep(prevChord, chord))
			end
			prevChord = chord
		end
		prevPos = pos
	end
	return look, track
end

test("either end leads: a start heading against the departure tangent flies with lead -1 and no extra yaw", function()
	for _, pair in { { A, B }, { B, P }, { A, D } } do
		local from, to = pair[1], pair[2]
		local fore = SkyCarPath.plan(from, to, C, from.out)
		local aft = SkyCarPath.plan(from, to, C, SkyCarVec.scale(from.out, -1))
		local what = from.id .. " to " .. to.id
		local d = SkyCarPath.duration(fore)
		for i = 0, SCAN do
			local t = d * i / SCAN
			local pf, mf = SkyCarPath.pose(fore, t)
			local pa, ma = SkyCarPath.pose(aft, t)
			check(mf.lead == 1 and ma.lead == -1, what .. ": the lead is not +1 and -1")
			near(pa.pos, pf.pos, EPS, what .. ": the position depends on the lead")
			near(pa.up, pf.up, EPS, what .. ": the bank depends on the lead")
			near(pa.look, SkyCarVec.scale(pf.look, -1), EPS, what .. ": the -look end does not lead")
			check(ma.turn == mf.turn and ma.accel == mf.accel, what .. ": the motion depends on the lead")
		end
		-- the car never turns more than its track does: no half turn to point an end forward
		local look, track = yawTotals(aft)
		check(look <= track + STUD, string.format("%s: the look yaws %.4f, the track %.4f", what, look, track))
		check(track < math.pi, what .. ": the track itself turns round")
	end
	-- a start heading a little off the out line turns onto it in the lift, eased with the climb (half way at half the
	-- lift's time), so the glide starts along it
	local back = SkyCarVec.scale(A.out, -1)
	local skew = SkyCarVec.rotate(back, UP, math.rad(30))
	local plan = SkyCarPath.plan(A, B, C, skew)
	near((SkyCarPath.pose(plan, 0)).look, skew, EPS, "the lift starts from the start heading")
	near((SkyCarPath.pose(plan, C.LiftTime / 2)).look, SkyCarVec.rotate(back, UP, math.rad(15)), EPS, "mid-lift")
	near((SkyCarPath.pose(plan, C.LiftTime - SEAM_STEP)).look, back, STUD, "the lift ends along -out_A")
end)

test("the descent holds the arrival heading: no half turn, and the car rests as it arrived", function()
	for _, start in { A.out, SkyCarVec.scale(A.out, -1) } do
		local plan = SkyCarPath.plan(A, B, C, start)
		local _, g1 = glideTimes(plan)
		local rest = SkyCarPath.restLook(plan)
		local _, m0 = SkyCarPath.pose(plan, 0)
		near(rest, SkyCarVec.scale(B.out, -m0.lead), EPS, "the rest is not the arrival along -out_B, lead's end first")
		for i = 0, SCAN do
			local pose, m = SkyCarPath.pose(plan, g1 + C.DescentTime * i / SCAN)
			check(m.phase == SkyCarPath.Phase.Descent or i == 0, "not the descent inside its times")
			near(pose.look, rest, EPS, "the descent turns")
		end
	end
end)

test("the next flight starts from the last one's rest, and either end may lead it", function()
	-- out to B and home again: the car arrives along -out_B, so it leaves B with its other end leading and comes home
	-- facing as it was built
	local out = planOf(A, B)
	local rest = SkyCarPath.restLook(out)
	local home = SkyCarPath.plan(B, A, C, rest)
	local first, m = SkyCarPath.pose(home, 0)
	near(first.look, rest, EPS, "the next flight does not start from the rest")
	check(m.lead == -1, "the flight home does not lead with the other end")
	near(SkyCarPath.restLook(home), A.out, EPS, "home, the car does not face as it was built")
	local look, track = yawTotals(home)
	check(look <= track + STUD, string.format("the flight home yaws %.4f, its track %.4f", look, track))
end)

-- a number as a single float, as Roblox stores a CFrame's and a Vector3's parts
local function single(n: number): number
	return (string.unpack("f", string.pack("f", n)))
end
local function singles(p: Vec): Vec
	return v(single(p.x), single(p.y), single(p.z))
end

test("server and client plans agree, given the same rest", function()
	-- the server plans from its pad records and the rest heading read back from the RestAt it wrote; a client from the
	-- From and To CFrames' single floats, the climbs and that same RestAt
	for _, pair in { { A, B }, { B, A }, { P, D } } do
		local from, to = pair[1], pair[2]
		for _, start in { from.out, SkyCarVec.scale(from.out, -1) } do
			local rest = singles(start)
			local server = SkyCarPath.plan(from, to, C, rest)
			local function client(record: Pad): Pad
				return {
					id = "",
					bay = "",
					bayName = "",
					role = "",
					pos = singles(record.pos),
					out = singles(record.out),
					climb = record.climb,
				}
			end
			local seen = SkyCarPath.plan(client(from), client(to), C, rest)
			local d = SkyCarPath.duration(server)
			for i = 0, SCAN do
				local t = d * i / SCAN
				local ps, ms = SkyCarPath.pose(server, t)
				local pc, mc = SkyCarPath.pose(seen, t)
				check(ms.lead == mc.lead and ms.phase == mc.phase, "the lead or the phase differs")
				near(pc.pos, ps.pos, STUD, "the position differs")
				near(pc.look, ps.look, STUD, "the look differs")
				near(pc.up, ps.up, STUD, "the up differs")
			end
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_path: " .. table.concat(failed, ", "))
end
