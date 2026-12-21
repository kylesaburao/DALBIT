--!strict
-- Offline tests for the sky car HUD's model (ReplicatedStorage.DalbitSkyCar.SkyCarHudModel). They catch a Changed that
-- fires every frame for an unchanged view (the HUD redrawn per frame), one that misses a clock's second, a title's, a
-- kind's or a resting view's flown change, a pick view or a result that outlives the view it came from, a server's
-- Failed laid on the wrong press (or on none), a result that never clears, a press routed to the wrong action, and a
-- listener that outlives its Disconnect. Words come from SkyCarRide.view itself, with test words. Run from the repo
-- root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_hud_model.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarHudModel = require("../SkyCarHudModel")
local SkyCarNames = require("../SkyCarNames")
local SkyCarRide = require("../SkyCarRide")
local SkyCarTypes = require("../SkyCarTypes")

type CarState = SkyCarTypes.CarState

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

-- test data: the words' shapes (Kit.SkyCar.Words' formats), a slot and a log of the presses
local WORDS: SkyCarTypes.Words = {
	RideTo = "TEST RIDE TO %s",
	Ride = "TEST RIDE",
	Leaving = "TEST LEAVING %d",
	RideNow = "TEST NOW",
	Skip = "TEST SKIP",
	Waiting = "TEST WAITING",
}
local SLOT: SkyCarHudModel.Slot = { Side = "TestSide", SmallBelow = 1, SmallBottom = 0.5 }
local CAR = SkyCarNames.State
local S = SkyCarRide.State
local VERB = SkyCarNames.Verb
local AWAY = { key = "TestAway", name = "AWAY" }

local function newModel(): (SkyCarHudModel.Model, { string })
	local log = {}
	local model = SkyCarHudModel.new(SLOT, {
		go = function()
			table.insert(log, "go")
		end,
		skip = function()
			table.insert(log, "skip")
		end,
		ride = function()
			table.insert(log, "ride")
		end,
		choose = function(key: string)
			table.insert(log, "choose " .. key)
		end,
	})
	return model, log
end

local function viewAt(state: SkyCarRide.RiderState, car: CarState, now: number, at: string?): SkyCarRide.View?
	local rider = SkyCarRide.new()
	rider.state = state
	local viewCar: SkyCarRide.ViewCar = {
		owned = false,
		state = car,
		countdownEnds = 10,
		arrivesAt = 30,
		destName = AWAY.name,
		atName = at or "HOME",
		dests = { AWAY },
	}
	return SkyCarRide.view(rider, viewCar, now, WORDS)
end

test("Changed fires on a change only: a new second, a new kind, the HUD gone", function()
	local model = newModel()
	local fired = 0
	SkyCarHudModel.onChanged(model, function()
		fired += 1
	end)
	SkyCarHudModel.setView(model, viewAt(S.Seated, CAR.Boarding, 5.1))
	SkyCarHudModel.setView(model, viewAt(S.Seated, CAR.Boarding, 5.6))
	assert(fired == 1, "the same second twice fires once: " .. fired)
	SkyCarHudModel.setView(model, viewAt(S.Seated, CAR.Boarding, 6.1))
	assert(fired == 2, "a new second fires")
	SkyCarHudModel.setView(model, viewAt(S.Locked, CAR.Flying, 7))
	assert(fired == 3, "a new kind fires")
	SkyCarHudModel.setView(model, viewAt(S.Locked, CAR.Flying, 7.5))
	assert(fired == 3, "the flight's same second fires once")
	SkyCarHudModel.setView(model, viewAt(S.Locked, CAR.Flying, 8.5))
	assert(fired == 4, "the flight's new second fires")
	SkyCarHudModel.setView(model, viewAt(S.Landed, CAR.Landed, 9))
	SkyCarHudModel.setView(model, viewAt(S.Landed, CAR.Landed, 9, "ELSEWHERE"))
	assert(fired == 6, "a new title fires")
	SkyCarHudModel.setView(model, viewAt(S.Seated, CAR.Docked, 9, "ELSEWHERE"))
	SkyCarHudModel.setView(model, viewAt(S.Seated, CAR.Docked, 9, "ELSEWHERE"))
	assert(fired == 7, "a rider who sat at rest: the same RIDE TO, its label gone, fires once")
	SkyCarHudModel.setView(model, viewAt(S.Landed, CAR.Docked, 9, "ELSEWHERE"))
	assert(fired == 8, "flown changed alone (LANDED back) fires")
	SkyCarHudModel.setView(model, nil)
	SkyCarHudModel.setView(model, nil)
	assert(fired == 9 and model.view == nil, "the HUD gone fires once")
end)

test("the pick view stays open through a choice and goes with its view", function()
	local model, log = newModel()
	SkyCarHudModel.setView(model, viewAt(S.Landed, CAR.Docked, 1))
	SkyCarHudModel.openPick(model, { AWAY })
	assert(model.pick ~= nil and #model.pick == 1, "open")
	SkyCarHudModel.choose(model, AWAY.key)
	assert(model.pick ~= nil and log[1] == "choose " .. AWAY.key, "sent, still open while the server answers")
	SkyCarHudModel.setView(model, viewAt(S.Seated, CAR.Boarding, 2))
	assert(model.pick == nil, "the countdown's view closes it")
	SkyCarHudModel.setView(model, viewAt(S.Landed, CAR.Docked, 3))
	SkyCarHudModel.openPick(model, { AWAY })
	SkyCarHudModel.setView(model, nil)
	assert(model.pick == nil, "standing up closes it")
end)

test("a Failed lands on the press it answers, holds, and goes with its view", function()
	local model = newModel()
	SkyCarHudModel.setView(model, viewAt(S.Locked, CAR.Flying, 1))
	local fired = 0
	SkyCarHudModel.onChanged(model, function()
		fired += 1
	end)
	SkyCarHudModel.fail(model, VERB.Skip)
	assert(model.result == nil and fired == 0, "a Failed with no press changes nothing")
	SkyCarHudModel.skip(model)
	SkyCarHudModel.fail(model, VERB.Go)
	assert(model.result == nil and fired == 0, "a Go's Failed is not the SKIP's")
	SkyCarHudModel.fail(model, VERB.Skip)
	assert(model.result ~= nil and model.result.verb == "Skip" and fired == 1, "SKIP FAILED")
	SkyCarHudModel.clearResult(model)
	SkyCarHudModel.clearResult(model)
	assert(model.result == nil and fired == 2, "cleared once")
	-- a pick's Failed lands on the RIDE TO or the row that sent it
	SkyCarHudModel.setView(model, viewAt(S.Landed, CAR.Landed, 2))
	SkyCarHudModel.choose(model, AWAY.key)
	SkyCarHudModel.fail(model, VERB.Pick)
	assert(model.result ~= nil and model.result.key == AWAY.key, "the row's Notice")
	SkyCarHudModel.setView(model, viewAt(S.Seated, CAR.Boarding, 3))
	assert(model.result == nil, "a new kind of view drops the result")
end)

test("route follows the actual flight clock and a refusal cannot cross touchdown", function()
	local model = newModel()
	local duration = 20
	local origin = "DEPARTURE"
	SkyCarHudModel.setView(model, viewAt(S.Locked, CAR.Flying, 20), origin, duration)
	assert(model.origin == origin and model.progress == 0.5, "halfway route")
	SkyCarHudModel.skip(model)
	SkyCarHudModel.setView(model, viewAt(S.Locked, CAR.Flying, 25), origin, duration)
	assert(model.progress == 0.75 and model.pressed ~= nil, "tick keeps in-flight skip")
	SkyCarHudModel.setView(model, viewAt(S.Landed, CAR.Landed, 30, AWAY.name), AWAY.name)
	SkyCarHudModel.fail(model, VERB.Skip)
	assert(model.result == nil and model.progress == 1 and model.origin == origin, "arrival discards stale refusal")
	SkyCarHudModel.setView(model, nil)
	assert(model.origin == "" and model.progress == 0, "route cleared when leaving")
end)

test("each press reaches its own action", function()
	local model, log = newModel()
	SkyCarHudModel.go(model)
	SkyCarHudModel.skip(model)
	SkyCarHudModel.ride(model)
	SkyCarHudModel.choose(model, "TestHome")
	assert(table.concat(log, ",") == "go,skip,ride,choose TestHome", table.concat(log, ","))
	assert(model.slot == SLOT, "the slot kept")
end)

test("a disconnected listener hears nothing more", function()
	local model = newModel()
	local fired = 0
	local connection = SkyCarHudModel.onChanged(model, function()
		fired += 1
	end)
	SkyCarHudModel.openPick(model, {})
	connection:Disconnect()
	SkyCarHudModel.closePick(model)
	assert(fired == 1, "one call: " .. fired)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_hud_model: " .. table.concat(failed, ", "))
end
