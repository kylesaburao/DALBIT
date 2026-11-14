--!strict
-- Offline tests for what the sky car panel shows (ReplicatedStorage.DalbitSkyCar.SkyCarHudView), on Kit.SkyCar's words
-- and views made by SkyCarRide.view itself. They catch a state with the wrong title, label, clock or action, a second
-- filled action, a pick view that isn't the panel while it is open or that shows with no view (R1), a refused press
-- with no result in the label's place or a pick row with no Notice (R12), a clock that isn't m:ss, and a slot reserve
-- that misses a word the label or the clock can show. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_hud_view.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local SkyCarHudView = require("../SkyCarHudView")
local SkyCarNames = require("../SkyCarNames")
local SkyCarRide = require("../SkyCarRide")
local SkyCarTypes = require("../SkyCarTypes")

type CarState = SkyCarTypes.CarState

local WORDS = Kit.SkyCar.Words
local HUD = Kit.SkyCar.Hud
local CAR = SkyCarNames.State
local Kind, Verb = SkyCarHudView.Kind, SkyCarHudView.Verb
local DEST, HOME = "SKY GARDEN", "MOONLIGHT"
local NOW = 100
local TO_FLY = 18 -- seconds from NOW to the flight's touchdown (test data)
local HOME_DEST = { key = "Moonlight", name = HOME }

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- SkyCarRide's view of a rider in `riderState` aboard a car in `car` standing at DEST, its countdown ending `left` s
-- from NOW, its flight touching down TO_FLY s from NOW, its one destination home
local function viewOf(riderState: SkyCarRide.RiderState, car: CarState, left: number?): SkyCarRide.View?
	local rider = SkyCarRide.new()
	rider.state = riderState
	local ends = if left ~= nil then NOW + left else nil
	local viewCar: SkyCarRide.ViewCar = {
		state = car,
		countdownEnds = ends,
		arrivesAt = NOW + TO_FLY,
		destName = DEST,
		atName = DEST,
		dests = { HOME_DEST },
	}
	return SkyCarRide.view(rider, viewCar, NOW, WORDS)
end

local function show(
	view: SkyCarRide.View?,
	pick: { SkyCarRide.Dest }?,
	result: { verb: SkyCarHudView.Verb, key: string? }?
): SkyCarHudView.Show
	return SkyCarHudView.show(view, pick, result, WORDS, HUD.Words, HUD.Clock)
end

local function one(s: SkyCarHudView.Show): SkyCarHudView.Act
	eq(s.kind, Kind.Ride, "a ride's panel")
	eq(#s.acts, 1, "one action")
	return s.acts[1]
end

test("Boarding: LEAVING IN, the countdown in the clock's slot, RIDE NOW the one filled action", function()
	local s = show(viewOf(SkyCarRide.State.Seated, CAR.Boarding, 4))
	eq(s.title, DEST, "title: the destination")
	eq(s.label, HUD.Words.Leaving, "label")
	eq(s.clock, SkyCarHudView.clockText(4, HUD.Clock), "clock")
	eq(s.result, false, "not a result")
	local a = one(s)
	eq(a.verb, Verb.Go, "verb")
	eq(a.text, WORDS.RideNow, "words")
	eq(a.filled, true, "filled")
end)

test("Holding: WAITING FOR PAD, no clock, SKIP", function()
	local s = show(viewOf(SkyCarRide.State.Locked, CAR.Holding))
	eq(s.title, DEST, "title: the destination")
	eq(s.label, WORDS.Waiting, "label")
	eq(s.clock, "", "no clock: the wait has no end time")
	local a = one(s)
	eq(a.verb, Verb.Skip, "verb")
	eq(a.text, WORDS.Skip, "words")
	eq(a.filled, false, "secondary")
end)

test("Flying: the destination's title, ARRIVING IN and the time to touchdown, SKIP", function()
	local s = show(viewOf(SkyCarRide.State.Locked, CAR.Flying))
	eq(s.title, DEST, "title")
	eq(s.label, HUD.Words.Arriving, "label")
	eq(s.clock, SkyCarHudView.clockText(TO_FLY, HUD.Clock), "clock")
	eq(one(s).verb, Verb.Skip, "verb")
end)

test("SKIP FAILED and RIDE FAILED in the label's place; a refused RIDE NOW shows no words (R12)", function()
	local skip = { verb = Verb.Skip, key = nil }
	local flying = show(viewOf(SkyCarRide.State.Locked, CAR.Flying), nil, skip)
	eq(flying.label, HUD.Words.SkipFailed, "SKIP FAILED in flight")
	eq(flying.result, true, "at full strength")
	eq(flying.clock, SkyCarHudView.clockText(TO_FLY, HUD.Clock), "the clock runs on")
	eq(one(flying).verb, Verb.Skip, "SKIP at rest again")
	eq(show(viewOf(SkyCarRide.State.Locked, CAR.Holding), nil, skip).label, HUD.Words.SkipFailed, "while holding")
	local ride = show(viewOf(SkyCarRide.State.Landed, CAR.Landed), nil, { verb = Verb.Ride, key = nil })
	eq(ride.label, HUD.Words.RideFailed, "RIDE FAILED")
	local go = show(viewOf(SkyCarRide.State.Seated, CAR.Boarding, 4), nil, { verb = Verb.Go, key = nil })
	eq(go.label, HUD.Words.Leaving, "a refused RIDE NOW: the countdown runs on")
	eq(go.result, false, "no result")
end)

test("Landed: the bay it stands at, LANDED and RIDE TO the home bay, RIDE its fallback", function()
	local s = show(viewOf(SkyCarRide.State.Landed, CAR.Landed))
	eq(s.title, DEST, "title: the bay it stands at")
	eq(s.label, HUD.Words.Landed, "label")
	local a = one(s)
	eq(a.verb, Verb.Ride, "verb")
	eq(a.text, string.upper(string.format(WORDS.RideTo, HOME)), "words")
	eq(a.fallback, WORDS.Ride, "fallback")
	eq(a.filled, false, "secondary: standing up is the default path")
end)

test("a rider who sat in a resting car (item 83): RIDE TO its one destination, BOARDING, not LANDED", function()
	local s = show(viewOf(SkyCarRide.State.Seated, CAR.Docked))
	eq(s.kind, Kind.Ride, "a panel, however they sat")
	eq(s.title, DEST, "title: the bay it stands at")
	eq(s.label, HUD.Words.Boarding, "BOARDING: the car never carried them")
	eq(s.clock, "", "no clock")
	local a = one(s)
	eq(a.verb, Verb.Ride, "verb")
	eq(a.text, string.upper(string.format(WORDS.RideTo, HOME)), "words")
	local refused = show(viewOf(SkyCarRide.State.Seated, CAR.Docked), nil, { verb = Verb.Ride, key = nil })
	eq(refused.label, HUD.Words.RideFailed, "RIDE FAILED in the label's place")
end)

test("no view: nothing; the pick view while open: SKY CAR and one secondary Choose per bay", function()
	eq(show(nil).kind, Kind.None, "none")
	local dests = { { key = "SkyGarden", name = DEST }, { key = "Bay3", name = "BAY 3" } }
	eq(show(nil, dests).kind, Kind.None, "no pick view without a seat (R1)")
	local s = show(viewOf(SkyCarRide.State.Landed, CAR.Landed), dests)
	eq(s.kind, Kind.Pick, "the pick view is the panel")
	eq(s.title, HUD.Words.Pick, "title")
	eq(#s.acts, #dests, "one row per bay")
	for i, a in s.acts do
		eq(a.verb, Verb.Choose, "verb")
		eq(a.key, dests[i].key, "its bay")
		eq(a.text, dests[i].name, "its name")
		eq(a.filled, false, "secondary")
		eq(a.notice, nil, "no Notice")
	end
	local refused = show(viewOf(SkyCarRide.State.Landed, CAR.Landed), dests, { verb = Verb.Choose, key = "Bay3" })
	eq(refused.acts[1].notice, nil, "the other row stays")
	eq(refused.acts[2].notice, HUD.Words.RideFailed, "the refused row's Notice")
end)

test("the stage: a change of state is a new stage (a cross-fade); a tick or a result keeps it (a cut)", function()
	local VIEW = SkyCarRide.Kind
	local boarding = show(viewOf(SkyCarRide.State.Seated, CAR.Boarding, 4))
	eq(boarding.stage, VIEW.Countdown, "Boarding")
	eq(show(viewOf(SkyCarRide.State.Seated, CAR.Boarding, 3)).stage, boarding.stage, "a tick: the same stage")
	local holding = show(viewOf(SkyCarRide.State.Locked, CAR.Holding))
	local flying = show(viewOf(SkyCarRide.State.Locked, CAR.Flying))
	eq(holding.stage, VIEW.Waiting, "Holding")
	eq(flying.stage, VIEW.Flying, "Flying: a new stage though SKIP stays")
	local skip = { verb = Verb.Skip, key = nil }
	eq(show(viewOf(SkyCarRide.State.Locked, CAR.Flying), nil, skip).stage, flying.stage, "SKIP FAILED: the same stage")
	local landed = viewOf(SkyCarRide.State.Landed, CAR.Landed)
	eq(show(landed).stage, VIEW.Landed, "Landed")
	eq(show(landed, { HOME_DEST }).stage, VIEW.Pick, "the pick view opened over it")
	eq(show(nil).stage, nil, "no view: no stage")
end)

test("the clock: m:ss to the second, never under zero", function()
	eq(SkyCarHudView.clockText(4, HUD.Clock), "0:04", "four seconds")
	eq(SkyCarHudView.clockText(18.7, HUD.Clock), "0:18", "whole seconds")
	eq(SkyCarHudView.clockText(75, HUD.Clock), "1:15", "a minute")
	eq(SkyCarHudView.clockText(-1, HUD.Clock), "0:00", "never under zero")
end)

test("the slots' reserves: every status word and every digit; the actions a ride can show, once each", function()
	local status = SkyCarHudView.status(WORDS, HUD.Words)
	for _, word in { HUD.Words.Leaving, WORDS.Waiting, HUD.Words.Arriving, HUD.Words.Landed, HUD.Words.Boarding } do
		assert(table.find(status, word) ~= nil, word .. " reserved")
	end
	eq(#SkyCarHudView.clocks(HUD.Clock), 10, "a clock per digit")
	local home = string.upper(string.format(WORDS.RideTo, HOME))
	local acts = SkyCarHudView.actions(WORDS, { home, home, WORDS.Skip })
	eq(#acts, 3, "RIDE NOW, SKIP and the RIDE TO, once each")
	eq(acts[3], home, "the ride's RIDE TO")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_hud_view: " .. table.concat(failed, "; "))
end
