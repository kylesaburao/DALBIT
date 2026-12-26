--!strict
-- Offline tests for the pilot glue's pure parts (ServerScriptService.DalbitSkyCar: SkyCarPilotCheck,
-- SkyCarPilotEffects and SkyCarPilotPlace; brief 69 items 6, 9-11, 13, 18, 23, 27, 29, 31, 38 and 68) and the names they
-- share (ReplicatedStorage.DalbitSkyCar.SkyCarPilotNames). They catch:
--   - the remote: a verb that is no Verb, a SendAway naming a car by anything but a whole number from 1, a Touchdown
--     without a boolean, or an arg on a verb that takes none, let through; a request that carries the client's string
--     rather than the names table's own; a verb with no Kit.SkyCar.Pilot.Limits gap (the limiter refuses it forever);
--   - the server's truth: a step out allowed past Kit.SkyCar.Flight.ExitDrop, a rooftop paid with no street or under
--     RoofAbove, or a Touchdown counted while the car is not low; a client claiming a roof the server does not see;
--   - the Failed reasons: a machine or rules refusal with no reason of its own, or a sentence leaking to the client;
--   - the effects' order: Take while another car is out not applying the old car's SetDown before the new car's Adopt,
--     Replace and SeatPilot; a follow-up (SetDownDone) fired inside the list rather than after it; a refused first
--     event applying anything; a goal bumping a stat other than Kit.Profile.SkyCounters' own, or any other effect
--     bumping one;
--   - the moves' times: a scripted move lasting the fleet's FlightTime rather than its own DropTime, SetDownTime or
--     FlyOffTime, a time with no glide left, moveConfig changing the config it is given, or an exit pose that does not
--     face away from the car (the client's plan from the FlightTime attribute is SkyCarMotion's, not driven offline);
--   - the places: the summoned car not tried beside the player first, both sides, then outward rings nearest first and
--     never past SpotReach; the sky point not SkyHeight up and SkyOut out, or not facing the spot; a drop-in or set-down
--     plan SkyCarPath refuses or poses off its pads; the pilot's seat not a bench's centre, or a passenger allowed the
--     last free centre seat; a rider set out inside the car rather than past its boarding point;
--   - items 6 and 68's replacement: a pad called clear while a player car still stands on it or rests on the deck
--     beside it within two cars' room and Kit.SkyCar.Pilot.ApproachMargin (the jolt the user saw), or still held once
--     that car has flown clear, climbed clear above it or gone; an approach not fleet.replace's flight, or a corridor whose glide chords are longer than a car's
--     room, or that misses the start or the touchdown; a car hovering in the descent's column or crossing the glide let
--     through, a car parked on the deck under the glide or far off holding it forever; a
--     descending replacement held for a car behind it on the glide, or let down onto a car on its pad; a paused
--     flight's pose moving while paused, or jumping or restarting on resume (SkyCarFleet.pause's Start shift);
--   - item 69's summon: a spot outside ExitDrop of the player's floor taken (the Gust tower 695 studs below the deck),
--     the beside spot losing to an outer ring, a canopy over the straight dive sending the car elsewhere rather than
--     turning its bearing, bearings tried twice or out of order, a blocked deck or a roofed lobby not ending in NoSpot,
--     and a refused summon (no access, cooldown, no spot) left unanswered;
--   - item 69's goal events: only observed travel counts and a rapid exit retains the full-car event
--   - item 59's prompts: FLY and RIDE left off once a sink rests the car, or once its flight is refused or dropped (the
--     pilot retaking it mid-sink), or shown while a scripted flight is under way or the car is leaving.
-- Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_pilot_glue.luau \
--       kit studio/npc/tests/kit.luau studio/services/ServerScriptService/DalbitSkyCar/SkyCarRecovery.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc, recoverySrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarPath = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local SkyCarPilotNames = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilotRules = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules")
local SkyCarPilots = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarPilots")
local SkyCarTypes = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarPilotCheck = require("../SkyCarPilotCheck")
local SkyCarPilotEffects = require("../SkyCarPilotEffects")
local SkyCarPilotPlace = require("../SkyCarPilotPlace")

type Effect = SkyCarPilots.Effect
type Fire = SkyCarPilotEffects.Fire
type Vec = SkyCarTypes.Vec

local C = Kit.SkyCar
local P, F = C.Pilot, C.Flight
local VERB, REASON = SkyCarPilotNames.Verb, SkyCarPilotNames.Reason
local V = SkyCarVec
local EPS = 1e-6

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
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end
local function near(a: Vec, b: Vec, what: string)
	check(V.len(V.sub(a, b)) < 1e-3, what)
end

-- ---------------------------------------------------------------- names and the remote's request
test("every verb has a Kit.SkyCar.Pilot.Limits gap and every gap a verb", function()
	-- both tables read as plain string maps, through tostring, so each side is checked against the other
	local limits: { [string]: number } = {}
	for key, gap in P.Limits do
		limits[tostring(key)] = gap
	end
	local verbs: { [string]: string } = {}
	for key, v in VERB do
		verbs[tostring(key)] = tostring(v)
	end
	for _, v in verbs do
		local gap = limits[v]
		check(gap ~= nil and gap > 0, v .. " has no gap")
	end
	for key in limits do
		check(verbs[key] == key, key .. " is a gap with no verb")
	end
end)

test(
	"request: known verbs pass with the names table's value; unknown, mistyped and out-of-range args are refused",
	function()
		local r = SkyCarPilotCheck.request(VERB.Summon, nil)
		check(r ~= nil and r.verb == VERB.Summon, "Summon refused")
		-- the same text built afresh, as a client's string arrives
		local copy = VERB.Lock:sub(1, 1) .. VERB.Lock:sub(2)
		local lock = SkyCarPilotCheck.request(copy, nil)
		check(lock ~= nil and rawequal(lock.verb, VERB.Lock), "Lock not carried as the names table's value")
		local refusal = SkyCarPilotCheck.Refusal
		eq(select(2, SkyCarPilotCheck.request("Fly", nil)), refusal.Verb, "an unknown verb")
		eq(select(2, SkyCarPilotCheck.request(7, nil)), refusal.Verb, "a verb that is no string")
		eq(select(2, SkyCarPilotCheck.request(VERB.Exit, true)), refusal.Arg, "an arg on Exit")
		local own = SkyCarPilotCheck.request(VERB.SendAway, nil)
		check(own ~= nil and own.car == nil, "SendAway with no arg is not the sender's own car")
		local staff = SkyCarPilotCheck.request(VERB.SendAway, 3)
		check(staff ~= nil and staff.car == 3, "SendAway naming car 3 refused")
		local bads: { unknown } = { 0, -1, 1.5, 0 / 0, math.huge, "3", true }
		for _, bad in bads do
			eq(select(2, SkyCarPilotCheck.request(VERB.SendAway, bad)), refusal.Arg, "SendAway arg " .. tostring(bad))
		end
		local roof = SkyCarPilotCheck.request(VERB.Touchdown, true)
		check(roof ~= nil and roof.roof == true, "Touchdown's roof lost")
		eq(select(2, SkyCarPilotCheck.request(VERB.Touchdown, nil)), refusal.Arg, "Touchdown with no roof")
	end
)

-- ---------------------------------------------------------------- the server's truth
test("low, stopped and roof by Kit.SkyCar.Flight", function()
	check(SkyCarPilotCheck.low(F.ExitDrop, F), "ExitDrop itself is not low")
	check(not SkyCarPilotCheck.low(F.ExitDrop + EPS, F), "past ExitDrop is low")
	check(SkyCarPilotCheck.stopped(F.StillSpeed, F) and not SkyCarPilotCheck.stopped(F.StillSpeed + EPS, F), "stopped")
	local street = 10
	check(SkyCarPilotCheck.roof(street + F.RoofAbove, street, F), "RoofAbove over the street is no roof")
	check(not SkyCarPilotCheck.roof(street + F.RoofAbove - EPS, street, F), "under RoofAbove is a roof")
	check(not SkyCarPilotCheck.roof(1e6, nil, F), "a roof with no street published")
end)

test("every refusal maps to a Failed reason, never its sentence", function()
	local known: { [string]: boolean } = {}
	for _, r in REASON do
		known[tostring(r)] = true
	end
	local sentences: { string } = {}
	for _, sentence in SkyCarPilots.Refusal do
		table.insert(sentences, tostring(sentence))
	end
	for _, sentence in SkyCarPilotRules.Refusal do
		table.insert(sentences, tostring(sentence))
	end
	for _, sentence in sentences do
		check(known[SkyCarPilotCheck.reason(sentence)] == true, sentence .. " has no reason")
	end
	eq(SkyCarPilotCheck.reason(SkyCarPilots.Refusal.Booked), REASON.Busy, "Booked")
	eq(SkyCarPilotCheck.reason(SkyCarPilotRules.Refusal.TooHigh), REASON.TooHigh, "TooHigh")
	eq(SkyCarPilotCheck.reason(SkyCarPilots.Refusal.NoRow), REASON.NoCar, "NoRow")
end)

-- ---------------------------------------------------------------- the effects' order
local VIP: SkyCarPilots.Ctx = { player = 101, access = { vip = true, staff = false } }
local T0 = 1000

local function fleet(): SkyCarPilots.Target
	return {
		kind = SkyCarPilots.Target.Fleet,
		fleet = { id = "SkyCar1", bay = "B", pad = "H1", docked = true, booked = false, riders = 0 },
	}
end

local function run(
	reg: SkyCarPilots.Registry,
	first: Fire,
	followUp: (Effect) -> { Fire }?
): ({ string }, { string }, string?)
	local kinds, refused = {}, {}
	local refusal = SkyCarPilotEffects.drive(reg, first, T0, function(e: Effect): { Fire }?
		table.insert(kinds, e.kind)
		return followUp(e)
	end, function(f: Fire, reason: string)
		table.insert(refused, f.event .. ":" .. reason)
	end)
	return kinds, refused, refusal
end

local function none(_e: Effect): { Fire }?
	return nil
end

test(
	"drive: the old car's set-down comes first, then Adopt, Replace, SeatPilot; follow-ups only after the list",
	function()
		local reg = SkyCarPilots.new(C)
		run(reg, { event = SkyCarPilots.Event.Summon, ctx = VIP }, none)
		local old = SkyCarPilots.carOf(reg, VIP.player) :: number
		local ctx = table.clone(VIP)
		ctx.target = fleet()
		local kinds = run(reg, { event = SkyCarPilots.Event.Take, ctx = ctx }, function(e: Effect): { Fire }?
			if e.kind == SkyCarPilots.Out.SetDown then
				-- nobody aboard: done at once, as the glue answers
				return { { event = SkyCarPilots.Event.SetDownDone, ctx = { player = VIP.player, car = e.car } } }
			end
			return nil
		end)
		local O = SkyCarPilots.Out
		eq(
			table.concat(kinds, " "),
			table.concat({ O.CancelReserve, O.SetDown, O.Adopt, O.Replace, O.SeatPilot, O.FlyOff }, " "),
			"the order"
		)
		eq(SkyCarPilots.car(reg, old), nil, "the old car not forgotten after its FlyOff")
	end
)

test("drive: a refused first event applies nothing; a refused follow-up is heard and the rest goes on", function()
	local reg = SkyCarPilots.new(C)
	local kinds, _, refusal = run(reg, { event = SkyCarPilots.Event.Summon, ctx = { player = 5 } }, none)
	eq(refusal, SkyCarPilots.Refusal.NoAccess, "a non-VIP summon")
	eq(#kinds, 0, "effects applied for a refused event")
	local _, refused = run(reg, { event = SkyCarPilots.Event.Summon, ctx = VIP }, function(e: Effect): { Fire }?
		if e.kind == SkyCarPilots.Out.Spawn then
			return { { event = SkyCarPilots.Event.Lock, ctx = { player = 999, car = e.car } } }
		end
		return nil
	end)
	eq(#refused, 1, "the refused follow-up not heard")
end)

test("goalStat: each goal bumps its Kit.Profile.SkyCounters stat, nothing else bumps", function()
	for _, goal in SkyCarPilots.Goal do
		local kind: string = tostring(goal)
		eq(SkyCarPilotEffects.goalStat(kind, Kit.Profile.SkyCounters), Kit.Profile.SkyCounters[kind], kind)
	end
	local others: { string } = { SkyCarPilots.Out.Spawn, SkyCarPilots.Out.SetDown, SkyCarPilots.Out.StartCooldown }
	for _, kind in others do
		eq(SkyCarPilotEffects.goalStat(kind, Kit.Profile.SkyCounters), nil, kind .. " bumps a stat")
	end
end)

-- ---------------------------------------------------------------- places
local AT = V.new(100, 50, -20)
local SIDE = V.new(1, 0, 0)

test("candidates: beside, then the other side, then rings nearest first within SpotReach", function()
	local gap = 7
	local list = SkyCarPilotPlace.candidates(AT, SIDE, gap, P)
	near(list[1], V.add(AT, V.scale(SIDE, gap)), "the first is not to the player's side")
	near(list[2], V.add(AT, V.scale(SIDE, -gap)), "the second is not the other side")
	local last = 0
	for i = 3, #list do
		local d = V.len(V.sub(list[i], AT))
		check(d >= last - EPS, "the rings are not nearest first")
		check(d <= P.SpotReach + EPS, "a candidate past SpotReach")
		check(math.abs(list[i].y - AT.y) < EPS, "a candidate off the player's height")
		last = d
	end
	check(last > P.SpotReach - P.SpotStep, "the rings stop short of SpotReach")
end)

test("the sky point: SkyOut out and SkyHeight up, facing the spot; ordinary plans pose on their pads", function()
	local away = V.new(0, 0, 1)
	local sky = SkyCarPilotPlace.skyPad(AT, away, C)
	near(sky.pos, V.new(AT.x, AT.y + P.SkyHeight, AT.z + P.SkyOut), "the sky point")
	near(sky.out, V.scale(away, -1), "the sky point does not face the spot")
	local spot = SkyCarPilotPlace.spotPad(AT, away, C)
	for _, pair in { { sky, spot }, { spot, sky } } do
		local plan = SkyCarPath.plan(pair[1], pair[2], C, pair[1].out)
		local endPose = SkyCarPath.pose(plan, SkyCarPath.duration(plan))
		near(endPose.pos, V.add(pair[2].pos, V.new(0, C.HoverLow, 0)), "a plan that does not end on its pad")
	end
end)

test("set-down and sink: server and replicated poses descend in place without reversing", function()
	local look = V.new(1, 0, 0)
	local ground = SkyCarPilotPlace.spotPad(AT, look, C)
	local seconds = P.SetDownTime
	for _, height in { 10, 300, 790 } do
		local from = SkyCarPilotPlace.spotPad(V.add(AT, V.new(0, height, 0)), look, C)
		from.climb = C.HoverLow
		local server = SkyCarPath.plan(from, ground, SkyCarPilotPlace.moveConfig(C, seconds), look, true)
		local client = SkyCarPath.replan(from, ground, C, look, seconds, true)
		eq(SkyCarPath.duration(server), seconds, "configured duration")
		near(SkyCarPath.pose(server, 0).pos, from.pos, "starts at the held root")
		local previous = SkyCarPath.pose(server, 0)
		for i = 0, 900 do
			local t = seconds * i / 900
			local pose, motion = SkyCarPath.pose(server, t)
			local replica = SkyCarPath.pose(client, t)
			eq(motion.phase, SkyCarPath.Phase.Descent, "no lift or glide")
			near(pose.pos, V.new(AT.x, pose.pos.y, AT.z), "straight down")
			check(pose.pos.y <= previous.pos.y + EPS, "upward movement")
			check(V.dot(pose.look, previous.look) > 1 - EPS, "heading reversed")
			near(pose.look, look, "held heading")
			near(replica.pos, pose.pos, "replicated position")
			near(replica.look, pose.look, "replicated heading")
			previous = pose
		end
		near(previous.pos, V.add(AT, V.new(0, C.HoverLow, 0)), "final flying hover")
		near(SkyCarPath.restLook(server), look, "landing heading")
	end
end)

test("seats: the pilot takes a free centre seat nearest them; a passenger never takes the last free centre", function()
	local centres = SkyCarPilotPlace.centres(C.Seats, C.SeatsPerBench)
	eq(#centres, C.Seats // C.SeatsPerBench, "one centre per bench")
	eq(centres[1], math.ceil(C.SeatsPerBench / 2), "bench A's centre")
	local seats: { Vec } = {}
	for i = 1, C.Seats do
		seats[i] = V.new(if i <= C.SeatsPerBench then 1 else -1, 0, i % C.SeatsPerBench)
	end
	eq(SkyCarPilotPlace.pilotSeat(seats, {}, centres, V.new(-5, 0, 0)), centres[2], "the far bench's centre")
	eq(SkyCarPilotPlace.pilotSeat(seats, { [centres[2]] = true }, centres, V.new(-5, 0, 0)), centres[1], "taken centre")
	eq(SkyCarPilotPlace.pilotSeat(seats, { [centres[1]] = true, [centres[2]] = true }, centres, AT), nil, "both taken")
	local perBench = Kit.SkyCar.SeatsPerBench
	eq(SkyCarPilotPlace.tailEnd(1, perBench), 1, "the first bench's seats tail at end A")
	eq(SkyCarPilotPlace.tailEnd(perBench, perBench), 1, "the first bench's last seat")
	eq(SkyCarPilotPlace.tailEnd(perBench + 1, perBench), -1, "the second bench tails at end B")
	check(SkyCarPilotPlace.passengerSeat({}, centres, centres[1]), "a centre refused with the other free")
	check(
		not SkyCarPilotPlace.passengerSeat({ [centres[2]] = true }, centres, centres[1]),
		"the last centre given away"
	)
	check(SkyCarPilotPlace.passengerSeat({ [centres[2]] = true }, centres, 1), "a side seat refused")
	check(not SkyCarPilotPlace.passengerSeat({ [1] = true }, centres, 1), "a taken seat given")
end)

test("exit spots: each boarding point pushed ExitOut out from the car's centre", function()
	local spots = SkyCarPilotPlace.exitSpots({ V.new(3, 0, 0), V.new(0, 1, -2) }, V.new(0, 0, 0), P.ExitOut)
	near(spots[1], V.new(3 + P.ExitOut, 0, 0), "the first exit")
	near(spots[2], V.new(0, 1, -2 - P.ExitOut), "the second exit")
end)

test("moves' times: each scripted move lasts its own Kit time, the fleet's FlightTime is untouched", function()
	local away = V.new(0, 0, 1)
	local sky = SkyCarPilotPlace.skyPad(AT, away, C)
	local spot = SkyCarPilotPlace.spotPad(AT, away, C)
	local before = C.FlightTime
	local times: { [string]: number } = { Drop = P.DropTime, SetDown = P.SetDownTime, FlyOff = P.FlyOffTime }
	for name, seconds in times do
		check(seconds > C.LiftTime + C.DescentTime, name .. " leaves no glide")
		check(seconds < C.FlightTime, name .. " is not briefer than the fleet's flight")
		local plan = SkyCarPath.plan(sky, spot, SkyCarPilotPlace.moveConfig(C, seconds), sky.out)
		near(
			V.new(SkyCarPath.duration(plan), 0, 0),
			V.new(seconds, 0, 0),
			name .. " does not last its time (a flight that takes the fleet's FlightTime)"
		)
	end
	eq(C.FlightTime, before, "moveConfig changed the fleet's FlightTime")
	local fleetPlan = SkyCarPath.plan(sky, spot, C, sky.out)
	near(V.new(SkyCarPath.duration(fleetPlan), 0, 0), V.new(C.FlightTime, 0, 0), "the fleet's flight lost its time")
	-- the plan SkyCarMotion makes from the FlightTime attribute (a cfg clone) poses as the server's does at any moment
	local clone = table.clone(C)
	clone.FlightTime = P.DropTime
	local server = SkyCarPath.plan(sky, spot, SkyCarPilotPlace.moveConfig(C, P.DropTime), sky.out)
	local client = SkyCarPath.replan(sky, spot, C, sky.out, clone.FlightTime, false)
	for _, t in { 0, P.DropTime / 3, P.DropTime / 2, P.DropTime } do
		near(SkyCarPath.pose(server, t).pos, SkyCarPath.pose(client, t).pos, "client and server disagree at " .. t)
	end
end)

test("exit poses: each boarding point pushed out and facing away; one with no way out stays put", function()
	local poses = SkyCarPilotPlace.exitPoses({ V.new(3, 0, 0), V.new(0, 0, 0) }, V.new(0, 0, 0), P.ExitOut)
	near(poses[1].pos, V.new(3 + P.ExitOut, 0, 0), "the pushed spot")
	near(poses[1].look, V.new(1, 0, 0), "facing away")
	near(poses[2].pos, V.new(0, 0, 0), "a point at the centre moved")
end)

-- a synthetic car's extents (x, y, z): the rules read its footprint and its height
local CAR_SIZE = V.new(8, 4, 12)
local ACROSS = math.max(CAR_SIZE.x, CAR_SIZE.z)
local MARGIN = P.ApproachMargin
-- two cars' room on the flat and up (pathClear's tube): the footprint's diagonal and the height, each past MARGIN
local ROOM = math.sqrt(CAR_SIZE.x * CAR_SIZE.x + CAR_SIZE.z * CAR_SIZE.z) + MARGIN
local ROOM_UP = CAR_SIZE.y + MARGIN
-- a Home pad on a deck, facing out along +x
local HOME = SkyCarPilotPlace.spotPad(V.new(100, 30, -50), V.new(1, 0, 0), C)

test("pathClear at a pad: held while a player car is in two cars' room of it", function()
	local pad = { HOME.pos }
	local function clear(at: Vec): boolean
		return SkyCarPilotPlace.pathClear(pad, { at }, CAR_SIZE, MARGIN)
	end
	check(SkyCarPilotPlace.pathClear(pad, {}, CAR_SIZE, MARGIN), "a pad with no player car held")
	check(not clear(V.add(HOME.pos, V.new(0, CAR_SIZE.y / 2, 0))), "the taken car still on the pad called clear")
	-- the jolt the user saw: their car resting on the deck next to the pad, past the longer side the old rule allowed
	check(not clear(V.add(HOME.pos, V.new(ACROSS + 1, 0, 0))), "a car on the deck beside the pad called clear")
	check(not clear(V.add(HOME.pos, V.new(ROOM - 1, 0, 0))), "a car inside the margin called clear")
	check(clear(V.add(HOME.pos, V.new(ROOM + 1, 0, 0))), "a car flown clear of the pad still holds it")
	check(clear(V.add(HOME.pos, V.new(0, ROOM_UP + 1, 0))), "a car climbed clear above still holds it")
	local away = V.add(HOME.pos, V.new(ROOM + 1, 0, 0))
	check(not SkyCarPilotPlace.pathClear(pad, { away, HOME.pos }, CAR_SIZE, MARGIN), "one car on the pad missed")
end)

test("approach: fleet.replace's flight, from the sky point over its Home pad onto it", function()
	local sky, plan = SkyCarPilotPlace.approach(HOME, C)
	near(sky.pos, SkyCarPilotPlace.skyPad(HOME.pos, HOME.out, C).pos, "not the sky point fleet.replace starts from")
	near(SkyCarPath.pose(plan, 0).pos, SkyCarPath.plan(sky, HOME, C, sky.out).liftFrom, "a different plan's start")
	local last = SkyCarPath.pose(plan, SkyCarPath.duration(plan)).pos
	near(V.flat(last), V.flat(HOME.pos), "the flight does not end over its Home pad")
end)

test("corridor: the whole approach in chords no longer than a car", function()
	local _, plan = SkyCarPilotPlace.approach(HOME, C)
	local points = SkyCarPilotPlace.corridor(plan, 0, CAR_SIZE)
	near(points[1], SkyCarPath.pose(plan, 0).pos, "the corridor misses the flight's start")
	near(points[#points], SkyCarPath.pose(plan, SkyCarPath.duration(plan)).pos, "the corridor misses the touchdown")
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		-- the lift and the descent are straight up and down: only the glide's chords must stay short
		if V.len(V.flat(V.sub(b, a))) > 1e-6 then
			check(V.len(V.sub(b, a)) <= ACROSS + 1e-6, "a glide chord longer than a car at point " .. i)
		end
	end
end)

test("the corridor holds for a car anywhere on the approach, never one below it", function()
	local _, plan = SkyCarPilotPlace.approach(HOME, C)
	local whole = SkyCarPilotPlace.corridor(plan, 0, CAR_SIZE)
	local function clear(at: Vec): boolean
		return SkyCarPilotPlace.pathClear(whole, { at }, CAR_SIZE, MARGIN)
	end
	check(not clear(V.add(HOME.pos, V.new(ACROSS / 2, CAR_SIZE.y / 2, 0))), "a car on the deck beside the pad")
	-- a car hovering in the descent's column over the pad, which the pad's own room never covered
	check(not clear(V.add(HOME.pos, V.new(0, HOME.climb / 2, 0))), "a car hovering over the pad under the descent")
	local midGlide = SkyCarPath.pose(plan, plan.liftTime + plan.glideTime / 2).pos
	check(not clear(midGlide), "a car flying across the glide")
	local underGlide = V.new(midGlide.x, HOME.pos.y + CAR_SIZE.y / 2, midGlide.z)
	check(midGlide.y - underGlide.y > ROOM_UP, "the glide is not above the deck at its middle (the case below)")
	check(clear(underGlide), "a car parked on the deck under the glide held it forever")
	check(clear(V.add(HOME.pos, V.new(-2 * ROOM, 0, 0))), "a car far off the approach held it")
end)

test("the rest of the corridor: a descending car is not held for one it has flown past", function()
	local _, plan = SkyCarPilotPlace.approach(HOME, C)
	local descending = SkyCarPath.duration(plan) - plan.descentTime / 2
	local rest = SkyCarPilotPlace.corridor(plan, descending, CAR_SIZE)
	near(rest[1], SkyCarPath.pose(plan, descending).pos, "the rest starts somewhere other than where the car is")
	local midGlide = SkyCarPath.pose(plan, plan.liftTime + plan.glideTime / 2).pos
	check(SkyCarPilotPlace.pathClear(rest, { midGlide }, CAR_SIZE, MARGIN), "a car behind it on the glide held it")
	check(not SkyCarPilotPlace.pathClear(rest, { HOME.pos }, CAR_SIZE, MARGIN), "a car on the pad let it descend")
end)

test("heldStart: a paused flight keeps its pose while paused and goes on from it on resume", function()
	local _, plan = SkyCarPilotPlace.approach(HOME, C)
	local start = 1000
	local pausedAt = start + plan.liftTime + plan.glideTime / 3
	local frozen = SkyCarPath.pose(plan, pausedAt - start).pos
	-- each Heartbeat moves Start on by the time since the last: the pose at each is the pose at the pause
	local held, at = start, pausedAt
	for _, t in { pausedAt + 0.5, pausedAt + 2, pausedAt + 7 } do
		held = SkyCarPilotPlace.heldStart(held, at, t)
		at = t
		near(SkyCarPath.pose(plan, t - held).pos, frozen, "the paused car moved by " .. (t - pausedAt) .. " s")
	end
	local resumed = at + 1
	held = SkyCarPilotPlace.heldStart(held, at, resumed)
	near(SkyCarPath.pose(plan, resumed - held).pos, frozen, "the resume jumped the car")
	local later = SkyCarPath.pose(plan, resumed + 1 - held).pos
	near(
		later,
		SkyCarPath.pose(plan, pausedAt - start + 1).pos,
		"the resumed flight is not the rest of the same flight"
	)
end)

test("dismissal during friendship lookup or deferred seating invalidates boarding", function()
	local reg = SkyCarPilots.new(C)
	run(reg, { event = SkyCarPilots.Event.Summon, ctx = VIP }, none)
	local id = assert(SkyCarPilots.carOf(reg, VIP.player))
	local car = assert(SkyCarPilots.car(reg, id))
	run(reg, { event = SkyCarPilots.Event.Lock, ctx = { player = VIP.player, car = id } }, none)
	local function eligible(): boolean
		return SkyCarPilotCheck.boardable(car, SkyCarPilots.car(reg, id), false, true, true)
	end
	check(eligible(), "current")
	check(not SkyCarPilotCheck.boardable(car, car, false, false, true), "replacement")
	check(not SkyCarPilotCheck.boardable(car, car, false, true, false), "walked away")
	run(reg, { event = SkyCarPilots.Event.SendAway, ctx = { player = VIP.player, car = id } }, none)
	check(not eligible(), "dismissed")
end)

test("observed travel, full restart and immediate exit deliver each edge synchronously", function()
	local reg = SkyCarPilots.new(C)
	local ctx = table.clone(VIP)
	ctx.target = fleet()
	run(reg, { event = SkyCarPilots.Event.Take, ctx = ctx }, none)
	local id = assert(SkyCarPilots.carOf(reg, VIP.player))
	local motion = { moving = false, travelling = false }
	local function sample(moving: boolean, displaced: boolean, height: number, riders: number): { string }
		local start, land = SkyCarPilotCheck.observe(motion, moving, displaced, height, F)
		if not start and not land then
			return {}
		end
		local effects = run(reg, {
			event = if start then SkyCarPilots.Event.Flew else SkyCarPilots.Event.Touchdown,
			ctx = { player = VIP.player, car = id, riders = riders, roof = true },
		}, none)
		return effects
	end
	local all = C.Seats - 1
	eq(#sample(false, false, 0, all), 0, "stationary")
	eq(#sample(true, false, 0, all), 0, "speed without displacement")
	eq(#sample(true, true, F.ExitDrop, 0), 1, "first flight")
	eq(#sample(true, true, 0, all), 0, "low pass")
	eq(#sample(false, true, F.LandHeight + EPS, all), 0, "hover")
	eq(sample(false, true, F.LandHeight, all)[1], SkyCarPilots.Goal.RooftopLanding, "contact")
	eq(#sample(false, false, 0, all), 0, "no replay")
	local full = sample(true, true, F.ExitDrop, all)
	run(reg, { event = SkyCarPilots.Event.PilotLeft, ctx = { player = VIP.player, car = id, riders = all } }, none)
	eq(full[2], SkyCarPilots.Goal.CarriedFive, "full before exit within gap")
end)

-- the Play's summon from the bay deck (item 69): the player's root and the Gust tower point the old search took
local DECK_ROOT = V.new(1461.9, 36.4, 37.0)
local TOWER = V.new(1377.4, -659, -30.3)
-- a stand-in: the deck's floor 3 studs under the root (the probe measures it in the place)
local DECK_FLOOR = V.new(DECK_ROOT.x, DECK_ROOT.y - 3, DECK_ROOT.z)
local EAST = V.new(1, 0, 0)

-- the deck's world, as the probe answers it: flat floor within deckReach of the root, the tower far below past it
local function deckWorld(deckReach: number, clearFrom: Vec?): SkyCarPilotPlace.Look
	return {
		ground = function(c: Vec): Vec?
			if V.len(V.flat(V.sub(c, DECK_ROOT))) <= deckReach then
				return V.new(c.x, DECK_FLOOR.y, c.z)
			end
			return V.new(c.x, TOWER.y, c.z)
		end,
		fits = function(_g: Vec): boolean
			return true
		end,
		-- the canopy over the deck blocks every dive but the one from clearFrom (none: every dive over the deck)
		clear = function(g: Vec, away: Vec): boolean
			if g.y < DECK_FLOOR.y - F.ExitDrop then
				return true -- the open air off the deck
			end
			return clearFrom ~= nil and V.len(V.sub(away, clearFrom)) < 1e-6
		end,
		forward = EAST,
	}
end

test("inBand: a spot within ExitDrop of the player's floor, never the tower far below", function()
	check(SkyCarPilotPlace.inBand(DECK_FLOOR, DECK_FLOOR, F.ExitDrop), "the player's own deck refused")
	check(SkyCarPilotPlace.inBand(V.add(DECK_FLOOR, V.new(0, -F.ExitDrop, 0)), DECK_FLOOR, F.ExitDrop), "a step down")
	check(not SkyCarPilotPlace.inBand(TOWER, DECK_FLOOR, F.ExitDrop), "the Gust tower 695 studs down taken")
	check(
		not SkyCarPilotPlace.inBand(V.add(DECK_FLOOR, V.new(0, F.ExitDrop + 1, 0)), DECK_FLOOR, F.ExitDrop),
		"a ledge above"
	)
end)

test("bearings: the way out first, then the rest an n-th of a turn apart, nearest first", function()
	local list = SkyCarPilotPlace.bearings(EAST, P.SkyBearings)
	check(#list == P.SkyBearings, "not SkyBearings ways out")
	near(list[1], EAST, "the way out from the player not tried first")
	local turn = 2 * math.pi / P.SkyBearings
	near(list[2], V.rotate(EAST, V.UP, turn), "the second not the next to the left")
	near(list[3], V.rotate(EAST, V.UP, -turn), "the third not the next to the right")
	for i = 1, #list do
		for j = i + 1, #list do
			check(V.len(V.sub(list[i], list[j])) > 1e-6, "a bearing tried twice")
		end
	end
end)

test("pick, the Play's deck: the beside spot wins through a clear bearing, never the tower below", function()
	local candidates = SkyCarPilotPlace.candidates(DECK_ROOT, V.new(0, 0, 1), 10, P)
	local turn = 2 * math.pi / P.SkyBearings
	-- the canopy blocks the straight dive; the bearing a turn-step to the left is open
	local beside = candidates[1]
	local out = V.unit(V.flat(V.sub(beside, DECK_ROOT)))
	assert(out ~= nil, "the beside spot has no way out")
	local open = V.rotate(out, V.UP, turn)
	local ground, away = SkyCarPilotPlace.pick(
		candidates,
		DECK_ROOT,
		DECK_FLOOR,
		F.ExitDrop,
		P.SkyBearings,
		deckWorld(P.SpotReach, open)
	)
	check(ground ~= nil and away ~= nil, "no spot on the deck")
	if ground ~= nil and away ~= nil then
		near(ground, V.new(beside.x, DECK_FLOOR.y, beside.z), "the beside spot did not win")
		near(away, open, "the open bearing not the one taken")
	end
	-- the old failure: every dive over the deck blocked, the outer rings off its edge over the tower in open air; the
	-- search must say NoSpot, never drop to the tower
	local blocked = SkyCarPilotPlace.pick(
		candidates,
		DECK_ROOT,
		DECK_FLOOR,
		F.ExitDrop,
		P.SkyBearings,
		deckWorld(3 * P.SpotStep, nil)
	)
	check(blocked == nil, "a blocked deck sent the car to a spot far below")
end)

test("pick, indoors: the nearest open deck spot on the player's level, or none", function()
	local lobby = V.new(1462.6, 35.8, -199.8)
	local floor = V.new(lobby.x, lobby.y - 3, lobby.z)
	local candidates = SkyCarPilotPlace.candidates(lobby, V.new(1, 0, 0), 10, P)
	-- under the deck above, no box fits within roof reach; the open deck starts past it
	local reach = 2 * P.SpotStep
	local look: SkyCarPilotPlace.Look = {
		ground = function(c: Vec): Vec?
			return V.new(c.x, floor.y, c.z)
		end,
		fits = function(g: Vec): boolean
			return V.len(V.flat(V.sub(g, lobby))) > reach
		end,
		clear = function(_g: Vec, _a: Vec): boolean
			return true
		end,
		forward = V.new(1, 0, 0),
	}
	local ground = SkyCarPilotPlace.pick(candidates, lobby, floor, F.ExitDrop, P.SkyBearings, look)
	check(ground ~= nil, "no spot outside found from the lobby")
	check(ground ~= nil and V.len(V.flat(V.sub(ground, lobby))) > reach, "a spot under the roof taken")
	look.fits = function(_g: Vec): boolean
		return false
	end
	check(
		SkyCarPilotPlace.pick(candidates, lobby, floor, F.ExitDrop, P.SkyBearings, look) == nil,
		"a spot with no room"
	)
end)

test("summon's answer: every refusal has a reason and starts no cooldown; only a found spot fires", function()
	check(SkyCarPilotCheck.summon(false, 0, true) == REASON.NoAccess, "no VIP or staff not answered NoAccess")
	check(SkyCarPilotCheck.summon(true, 1, true) == REASON.Cooldown, "a running cooldown not answered Cooldown")
	-- the lobby's silent clicks: no spot must answer, never return quietly
	check(SkyCarPilotCheck.summon(true, 0, false) == REASON.NoSpot, "no spot found not answered NoSpot")
	check(SkyCarPilotCheck.summon(true, 0, true) == nil, "a summon that may fire refused")
end)

test("promptsOn: FLY and RIDE live exactly while no scripted flight runs and the car is not leaving", function()
	check(SkyCarPilotCheck.promptsOn(false, false), "the prompts left off once the sink rests or its flight drops")
	check(not SkyCarPilotCheck.promptsOn(true, false), "the prompts shown during a sink or a drop-in")
	check(not SkyCarPilotCheck.promptsOn(false, true), "the prompts shown on a car being sent off")
	check(not SkyCarPilotCheck.promptsOn(true, true), "the prompts shown on a car flying off")
end)

test("recovery reaches beyond the HUD ray and tries the nearest column before pad approaches", function()
	local high = F.HeightProbe + F.ExitDrop
	check(SkyCarPilotPlace.depth(high, nil, F.ProbeLift) == nil, "missing street")
	check(assert(SkyCarPilotPlace.depth(high, 0, F.ProbeLift)) > high, "cut short")
	local here = V.new(0, high, 0)
	local points = SkyCarPilotPlace.destinations(here, { HOME }, P, C.ExitGap)
	near(points[1], here, "first column")
	local last = 0
	local fallback = false
	for _, point in points do
		if point.y == high then
			local radius = V.len(V.sub(point, here))
			check(radius + EPS >= last and not fallback, "nearby order")
			last = radius
		else
			fallback = true
			check(math.abs(V.len(V.sub(point, HOME.pos)) - C.ExitGap) < EPS, "reserved pad")
		end
	end
	check(fallback, "no fallback")
end)

local newRecoveryWorld = require("./recovery_world")
local function recoveryWorld(n: number)
	local reg = SkyCarPilots.new(C)
	local ctx = table.clone(VIP)
	ctx.target = fleet()
	run(reg, { event = SkyCarPilots.Event.Take, ctx = ctx }, none)
	return newRecoveryWorld(Kit, recoverySrc, reg, VIP, T0, n, HOME, CAR_SIZE)
end
test("miss, blocked sweep, staff during Sink, stale flight and deferred full-car release", function()
	local w = recoveryWorld(C.Seats)
	w.start(false)
	w.tick()
	check(w.casts == 1 and w.done == 0 and #w.pending == 0 and not w.prompts, "miss")
	w.floor = true
	w.clear = false
	w.tick()
	check(w.casts == 2 and w.car.flight == nil, "blocked sweep")
	w.clear = true
	w.tick()
	local stale = assert(w.car.flight, "no lateral flight")
	check(not stale.vertical, "lateral approach")
	w.start(true)
	check(not stale.clear(w.car.root.Position, 0), "stale sink")
	w.tick()
	check(w.car.flight.vertical and w.car.flight.now == w.time, "vertical retry")
	w.car.flight = nil
	w.low = true
	w.headroom = false
	w.tick()
	check(#w.pending == 0 and w.done == 0, "lost clearance")
	w.headroom = true
	w.tick()
	check(#w.pending == C.Seats and w.done == 0, "full release")
	for i = 1, C.Seats - 1 do
		w.pending[i]()
	end
	w.tick()
	check(w.done == 0, "premature departure")
	w.floor = false
	w.pending[C.Seats]()
	w.tick()
	check(w.stood == C.Seats - 1 and w.done == 0 and w.car.seats[1].Occupant ~= nil, "unprotected failed placement")
	w.floor = true
	w.tick()
	w.pending[C.Seats + 1]()
	w.tick()
	w.tick()
	check(w.done == 1 and w.stood == C.Seats, "duplicate placement or completion")
end)

test("reset keeps passengers, failed pilot seat reserves an empty car, missing cabin blocks departure", function()
	for _, n in { 0, 1 } do
		local w = recoveryWorld(n)
		w.start(false)
		w.floor = true
		w.low = true
		w.tick()
		check(
			w.record().state == SkyCarPilots.State.Waiting and w.prompts and #w.pending == 0,
			"sink ejected passengers"
		)
		check((w.record().reserveAt ~= nil) == (n == 0), "empty reserve")
	end
	local w = recoveryWorld(0)
	w.start(true)
	w.standing = nil
	w.tick()
	check(w.done == 0, "missing cabin")
	w.standing = {}
	w.tick()
	check(w.done == 1, "cleared car held")
end)
test("flight envelope: no approaches holds every rider, then an open pad approach recovers", function()
	local Context = require("../../../../context/ContextPlan")
	local Seoul = require("../../../../context/SeoulPlan")
	local City = require("../SkyCarCity")
	local Flight = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarFlight")
	local boxes, tops, street = City.read(
		{ towers = Context.TOWERS, own = Context.OWN, seoul = Seoul.Root.bounds, ground = Context.GROUND_Z },
		function(x, y, z)
			local point = Kit.world(x, y, z)
			return point.X, point.Y, point.Z
		end
	)
	local limits = assert(Flight.limits(boxes, tops, F), "missing city bounds")
	check(
		assert(SkyCarPilotPlace.depth(limits.ceiling, street, F.ProbeLift)) > limits.ceiling - street,
		"street beyond search"
	)
	for _, x in { limits.minX, limits.maxX } do
		for _, z in { limits.minZ, limits.maxZ } do
			local w = recoveryWorld(C.Seats)
			w.car.root.Position = vector.create(x, limits.ceiling, z)
			w.pads = { HOME }
			w.disconnect()
			w.tick()
			local pass = #w.car.recovery.points
			for _ = 2, pass do
				w.tick()
			end
			check(w.casts == pass and #w.pending == 0 and w.car.flight == nil and w.done == 0, "no-approach exhaustion")
			for _, seat in w.car.seats do
				check(seat.Occupant ~= nil, "lost passenger")
			end
			w.approach = true
			for _ = 1, pass do
				if w.car.flight ~= nil then
					break
				end
				w.tick()
			end
			check(w.car.flight ~= nil and not w.car.flight.vertical and #w.warnings == 1, "open approach after retry")
			check(w.casts <= pass * 2, "unbounded retry")
			w.clear = false
			check(not w.car.flight.clear(w.car.root.Position, 0), "new obstacle ignored")
		end
	end
end)

test("unsupported EXIT refuses, stale callbacks leave a replacement body alone", function()
	local w = recoveryWorld(1)
	w.low = true
	check(not w.exit() and #w.pending == 0, "no supported exit")
	w.floor = true
	local h = w.car.occupants[1]
	check(w.exit() and #w.pending == 1, "supported exit")
	w.start(true)
	h.Parent = nil
	w.pending[1]()
	check(w.stood == 0, "stale stand")
	w.tick()
	check(w.done == 1, "departed character retained")
end)

test("a refused plan or unseated stander cannot start a flight", function()
	local w = recoveryWorld(C.Seats)
	w.start(true)
	w.floor = true
	local heading = w.car.restLook
	w.car.restLook = V.new(0, 0, 0)
	w.tick()
	check(w.car.flight == nil and w.done == 0 and #w.pending == 0, "refused plan moved")
	w.car.restLook = heading
	local other = recoveryWorld(1)
	local h = other.car.occupants[1]
	h.SeatPart = nil
	w.standing = { h.Parent }
	w.tick()
	check(w.car.flight == nil and w.done == 0 and #w.pending == 0, "unseated stander ignored")
	w.standing = {}
	w.tick()
	check(w.car.flight ~= nil, "no retry once cabin clear")
end)

test("Gust overhang: refuse overlapping parallel drop and sweep a turned lateral recovery", function()
	-- Measured at held SeatA2, with the replacement occupying the Home below.
	local held = V.new(1440.95312, 81.668129, -6.91796827)
	local look = V.new(-0.513773859, 0, 0.857925594)
	local size = V.new(11, 10.04, 27)
	local turn, axis = SkyCarPilotPlace.sweepHull(size, look, nil)
	near(axis, look, "world-aligned square clips the overhang supports")
	check(turn.x == turn.z and math.abs(turn.x ^ 2 - size.x ^ 2 - size.z ^ 2) < EPS, "turn diagonal")
	local ceiling = 92
	local parked = { pos = V.new(1428.88196, 32.6, 13.257), look = V.new(-0.5139606, 0, 0.857813776), up = V.UP }
	local deck = V.new(held.x, parked.pos.y + C.HoverLow, held.z)
	check(not SkyCarPilotPlace.passes(held, deck, look, size, parked, size), "direct drop intersects parked car")
	local w = recoveryWorld(C.Seats)
	w.floor, w.deck = true, parked.pos.y
	w.turnCeiling = 91.4 - size.y -- lower edge of the overhang at the back of the car
	w.state.size = vector.create(size.x, size.y, size.z)
	w.car.root.Position = vector.create(held.x, held.y, held.z)
	w.car.restLook = look
	w.pads = { SkyCarPilotPlace.spotPad(parked.pos, parked.look, C) }
	w.start(true)
	w.tick()
	check(w.car.flight == nil, "occupied column accepted")
	w.tick()
	check(w.car.flight.vertical and w.car.flight.plan.landTo.y < w.turnCeiling, "turn under low wedge")
	local staged = w.car.flight.plan.landTo
	w.car.root.Position = vector.create(staged.x, staged.y, staged.z)
	w.car.flight = nil
	w.tick()
	w.tick()
	check(
		not w.car.flight.vertical and w.car.flight.plan.p0.y < w.turnCeiling and #w.pending == 0,
		"no transfer below wedge"
	)
	local candidates = SkyCarPilotPlace.destinations(held, {}, P, 0, look)
	local at = candidates[3]
	local from = SkyCarPilotPlace.spotPad(held, look, C)
	local to = SkyCarPilotPlace.spotPad(V.new(at.x, parked.pos.y, at.z), look, C)
	check(SkyCarPilotPlace.transfer(from, to, held, C), "no transfer")
	local plan = SkyCarPath.plan(from, to, SkyCarPilotPlace.moveConfig(C, P.SetDownTime), look)
	local heading = SkyCarPath.restLook(plan)
	local points = SkyCarPilotPlace.corridor(plan, 0, size)
	for i, b in points do
		check(b.y + size.y < ceiling, "hit slab")
		check(SkyCarPilotPlace.passes(points[i - 1] or b, b, heading, size, parked, size), "blocked by Home")
	end
	local atEnd = { pos = to.pos, look = look, up = V.UP }
	check(not SkyCarPilotPlace.passes(plan.p3, plan.landTo, heading, size, atEnd, size), "crosswise car ignored")
end)

test("delayed placement rejects a foreign SeatPart despite stale local Occupant", function()
	local w = recoveryWorld(1)
	local h = w.car.occupants[1]
	local seat = h.SeatPart
	local foreign = recoveryWorld(1).car.seats[1]
	w.floor, w.low = true, true
	w.start(true)
	w.tick()
	seat.Occupant = h
	h.SeatPart = foreign
	foreign.Occupant = h
	w.pending[1]()
	w.tick()
	check(w.stood == 0 and #w.pending == 1 and foreign.Occupant == h and h.SeatPart == foreign, "foreign rider moved")
end)

test("a stale Occupant alone cannot authorize a delayed stand or drop the unresolved rider", function()
	local w = recoveryWorld(1)
	local h = w.car.occupants[1]
	local seat = h.SeatPart
	w.floor, w.low = true, true
	w.start(true)
	w.tick()
	seat.Occupant = h
	w.pending[1]()
	w.tick()
	w.tick()
	check(w.stood == 0 and #w.pending == 1 and w.done == 0, "released during disagreement")
	seat.Occupant = nil
	w.tick()
	w.pending[2]()
	w.tick()
	check(w.stood == 1 and #w.pending == 2 and w.done == 1, "missing or duplicate stand")
end)

local function interrupted()
	local w = recoveryWorld(1)
	local h = w.car.occupants[1]
	local seat = h.SeatPart
	w.floor, w.low = true, true
	w.start(true)
	w.tick()
	w.floor = false
	w.pending[1]()
	w.floor = true
	h.SeatPart = seat
	check(seat.Occupant == nil and next(w.car.occupants) == nil and #w.standing == 0, "uncleared fixture")
	return w, h, seat
end

test("stale own SeatPart holds until detachment, then stands once before departure", function()
	local w, h = interrupted()
	for _ = 1, 2 do
		w.tick()
		check(
			w.done == 0 and w.stood == 0 and #w.pending == 1 and w.car.flight == nil and w.casts == 0,
			"disagreement released rider"
		)
	end
	h.SeatPart = nil
	w.tick()
	w.tick()
	check(w.done == 0 and #w.pending == 2, "retry missing or duplicated")
	w.pending[2]()
	w.tick()
	w.tick()
	check(w.done == 1 and w.stood == 1 and #w.pending == 2, "wrong terminal counts")
end)

test("stale rider cannot unseat the replacement, reclaim a foreign seat or move a departed body", function()
	local w, h, seat = interrupted()
	local replacement = recoveryWorld(1).car.occupants[1]
	seat.Occupant = replacement
	replacement.SeatPart = seat
	w.car.occupants[1] = replacement
	w.tick()
	w.tick()
	check(w.done == 0 and #w.pending == 1 and seat.Occupant == replacement, "replacement released on stale claim")
	h.SeatPart = nil
	w.tick()
	check(#w.pending == 3 and w.done == 0, "fresh roster omitted rider")
	for _, reason in { "death", "replacement", "transfer" } do
		local stale, old = interrupted()
		local model = old.Parent
		local foreign = recoveryWorld(1).car.seats[1]
		if reason == "death" then
			old.Health = 0
		elseif reason == "replacement" then
			old.Parent = {}
		else
			old.SeatPart = foreign
			foreign.Occupant = old
		end
		stale.car.occupants[1] = old
		stale.standing = { model }
		stale.tick()
		check(#stale.pending == 1 and stale.done == 1 and stale.stood == 0, reason)
		if reason == "transfer" then
			check(foreign.Occupant == old and old.SeatPart == foreign, "foreign rider stolen")
		end
	end
end)

test("Sink waits for conflicting pointers and keeps a genuinely reseated passenger", function()
	local w = recoveryWorld(1)
	local h = w.car.occupants[1]
	local seat = h.SeatPart
	w.start(false)
	w.floor, w.low = true, true
	w.car.recovery.unresolved[h] = h.Parent
	seat.Occupant = nil
	w.car.occupants[1] = nil
	w.tick()
	w.tick()
	check(not w.prompts and w.car.recovery ~= nil, "Sink unlocked while seat unknown")
	seat.Occupant = h
	w.car.occupants[1] = h
	w.tick()
	check(
		w.prompts and seat.Occupant == h and #w.pending == 0 and w.record().reserveAt == nil,
		"reseated passenger ejected"
	)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_pilot_glue: " .. table.concat(failed, ", "))
end
