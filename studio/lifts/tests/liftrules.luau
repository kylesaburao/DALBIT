-- Offline tests for studio/lifts/LiftRules.luau, the lifts' runtime decisions on plain values (the car state's
-- attributes and their writes, the car panel's buttons, a rider's request, the NPC tickets' steps, a party call's car
-- and bank, the shuffle and the floors' order, LiftRequest's limiter gaps driving DalbitShared.Limiter), and for
-- Lifts.Rules re-exporting it. Run from the repo root:
--     luau studio/lifts/tests/liftrules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The names and values
-- below are the tests' own.
local LiftRules = require("../LiftRules")
local Lifts = require("../Lifts")
local Dispatch = require("../Dispatch")
local Limiter = require("../../services/ReplicatedStorage/DalbitShared/Limiter")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local DOOR = Dispatch.Door
local STEP, BOARD = LiftRules.Step, LiftRules.Board

-- a car's state as Dispatch.state reports it, with fields overridden
local function state(over: { [string]: any }?): Dispatch.State
	local s: { [string]: any } = {
		floor = "151",
		dir = 0,
		riding = false,
		loading = false,
		doors = DOOR.Closed,
		calls = {},
		reserved = false,
		occupied = false,
		kept = false,
		held = false,
	}
	for k, v in over or {} do
		s[k] = v
	end
	return s :: any
end

local NAMES = {
	Floor = "aFloor",
	Dir = "aDir",
	Riding = "aRiding",
	RideFrom = "aFrom",
	RideTo = "aTo",
	RideT0 = "aT0",
	RideDuration = "aDuration",
	DoorState = "aDoors",
	DoorT0 = "aDoorT0",
	DoorFrom = "aDoorFrom",
	DoorDuration = "aDoorDuration",
	Loading = "aLoading",
}
local ACTIONS = { Floor = "F", Open = "O", Close = "C" }

test("Lifts.Rules is LiftRules", function()
	eq(Lifts.Rules, LiftRules)
end)

test("stateValues names every field, a nil field absent", function()
	local v = LiftRules.stateValues(
		state({ riding = true, from = "150", to = "151", t0 = 3, duration = 2, held = true }),
		NAMES,
		"aHeld"
	)
	eq(v.aFloor, "151")
	eq(v.aDir, 0)
	eq(v.aRiding, true)
	eq(v.aFrom, "150")
	eq(v.aTo, "151")
	eq(v.aT0, 3)
	eq(v.aDuration, 2)
	eq(v.aDoors, DOOR.Closed)
	eq(v.aDoorT0, nil)
	eq(v.aLoading, false)
	eq(v.aHeld, true)
end)

test("changes sets what differs and clears what is gone", function()
	local out = LiftRules.changes({ a = 1, b = 2, c = 3 }, { a = 1, b = 5, d = 4 })
	local got: { [string]: any } = {}
	local cleared: { [string]: boolean } = {}
	for _, change in out do
		if change.value == nil then
			cleared[change.name] = true
		else
			got[change.name] = change.value
		end
	end
	eq(#out, 3, "writes")
	eq(got.b, 5)
	eq(got.d, 4)
	eq(got.a, nil, "unchanged a")
	eq(cleared.c, true, "c cleared")
end)

test("changes writes nothing when shown matches", function()
	eq(#LiftRules.changes({ a = 1 }, { a = 1 }), 0)
end)

test("partyKey joins floor and way", function()
	eq(LiftRules.partyKey("150", "Up"), "150_Up")
end)

test("buttonsWant: open while opening, close while closing, the calls lit", function()
	local open, close, lit = LiftRules.buttonsWant({ "150", "181" }, DOOR.Opening)
	eq(open, true)
	eq(close, false)
	eq(lit["150"], true)
	eq(lit["181"], true)
	eq(lit["151"], nil)
	open, close = LiftRules.buttonsWant({}, DOOR.Closing)
	eq(open, false)
	eq(close, true)
	open, close = LiftRules.buttonsWant({}, DOOR.Open)
	eq(open, false)
	eq(close, false)
end)

test("honoured checks the action and the floor", function()
	local serves = { ["150"] = true, ["151"] = true }
	eq(LiftRules.honoured("F", "150", serves, ACTIONS), "F")
	eq(LiftRules.honoured("F", "181", serves, ACTIONS), nil, "a floor not served")
	eq(LiftRules.honoured("F", 150, serves, ACTIONS), nil, "a number floor")
	eq(LiftRules.honoured("F", nil, serves, ACTIONS), nil, "no floor")
	eq(LiftRules.honoured("O", nil, serves, ACTIONS), "O")
	eq(LiftRules.honoured("C", { 1 }, serves, ACTIONS), "C")
	eq(LiftRules.honoured("X", "150", serves, ACTIONS), nil, "an unknown action")
	eq(LiftRules.honoured(nil, nil, serves, ACTIONS), nil, "nothing")
end)

test("requestGaps: the press gap for each HUD action, none for anything else", function()
	local gaps = LiftRules.requestGaps(ACTIONS, 0.25)
	eq(gaps.F, 0.25, "Floor")
	eq(gaps.O, 0.25, "Open")
	eq(gaps.C, 0.25, "Close")
	local n = 0
	for _ in gaps do
		n += 1
	end
	eq(n, 3, "only the three HUD actions")
	eq(table.isfrozen(gaps), true, "frozen")
end)

test("requestGaps drive the shared limiter: one per gap per player and action, spam dropped", function()
	local warned = 0
	local limiter = Limiter.new(LiftRules.requestGaps(ACTIONS, 0.25), function()
		warned += 1
	end)
	eq(limiter.allow("p1", "F", 10), true, "the first floor pick")
	eq(limiter.allow("p1", "F", 10.125), false, "a second inside the gap")
	eq(limiter.allow("p1", "F", 10.25), true, "the gap after the last allowed one, not the refused one")
	eq(limiter.allow("p1", "O", 10.25), true, "another action keeps its own gap")
	eq(limiter.allow("p2", "F", 10.25), true, "another player keeps their own")
	local spam = 0
	for i = 0, 63 do
		if limiter.allow("p3", "C", 20 + i / 64) then
			spam += 1
		end
	end
	eq(spam, 4, "sixty-four presses in a second: one per gap")
	limiter.forget("p1")
	eq(limiter.allow("p1", "F", 10.375), true, "forgotten when they leave")
	eq(warned, 0, "no unknown act")
end)

test("letGo: a Dispatch hold ended, or a hold till empty with no NPC left", function()
	local asked = 0
	local function holding(v: boolean): () -> boolean
		return function()
			asked += 1
			return v
		end
	end
	eq(LiftRules.letGo(true, holding(false), nil, true), true)
	eq(LiftRules.letGo(true, holding(true), nil, true), false)
	eq(LiftRules.letGo(nil, holding(false), true, false), true)
	eq(LiftRules.letGo(nil, holding(false), true, true), false)
	asked = 0
	eq(LiftRules.letGo(nil, holding(false), nil, false), false)
	eq(asked, 0, "holding not asked without a hold")
end)

test("ticketStep: expiry, the shut time, then letGo", function()
	local yes = function()
		return true
	end
	local no = function()
		return false
	end
	eq(LiftRules.ticketStep(10, nil, 10, no), STEP.Finish, "expired")
	eq(LiftRules.ticketStep(10, 5, 11, no), STEP.Finish, "expired beats unshut")
	eq(LiftRules.ticketStep(10, 5, 6, yes), STEP.Unshut, "shut time passed")
	eq(LiftRules.ticketStep(nil, 7, 6, yes), STEP.Finish, "let go")
	eq(LiftRules.ticketStep(nil, 7, 6, no), STEP.Keep)
	eq(LiftRules.ticketStep(nil, nil, 6, no), STEP.Keep)
end)

test("lampCar keeps the known car, else takes the lamp's", function()
	eq(LiftRules.lampCar("Lift1", "Lift2"), "Lift1")
	eq(LiftRules.lampCar(nil, "Lift2"), "Lift2")
	eq(LiftRules.lampCar(nil, LiftRules.UNASSIGNED), nil)
	eq(LiftRules.lampCar(nil, nil), nil)
end)

test("carFree: standing at the floor, not riding, reserved or kept", function()
	eq(LiftRules.carFree(state(), "151"), true)
	eq(LiftRules.carFree(state(), "150"), false)
	eq(LiftRules.carFree(state({ riding = true }), "151"), false)
	eq(LiftRules.carFree(state({ reserved = true }), "151"), false)
	eq(LiftRules.carFree(state({ kept = true }), "151"), false)
end)

test("boardStep: wait, board or press", function()
	local states: { [string]: Dispatch.State } = {}
	local function stateOf(id: string): Dispatch.State
		return states[id]
	end
	eq(LiftRules.boardStep(nil, nil, stateOf, "151"), BOARD.Wait, "no car yet")
	eq(LiftRules.boardStep("Lift1", "Lift1", stateOf, "151"), BOARD.Wait, "not served yet")
	states.Lift1 = state({ doors = DOOR.Open })
	eq(LiftRules.boardStep("Lift1", nil, stateOf, "151"), BOARD.Board, "open there")
	states.Lift1 = state({ doors = DOOR.Opening })
	eq(LiftRules.boardStep("Lift1", nil, stateOf, "151"), BOARD.Wait, "opening there")
	states.Lift1 = state({ doors = DOOR.Closed })
	eq(LiftRules.boardStep("Lift1", nil, stateOf, "151"), BOARD.Press, "shut there")
	states.Lift1 = state({ doors = DOOR.Open, kept = true })
	eq(LiftRules.boardStep("Lift1", nil, stateOf, "151"), BOARD.Press, "kept for a player")
	states.Lift1 = state({ floor = "150", doors = DOOR.Open })
	eq(LiftRules.boardStep("Lift1", nil, stateOf, "151"), BOARD.Press, "left")
end)

test("pickBank: lit beats free beats first, the last of each", function()
	local free = { b = true, c = true }
	local lit = { a = true }
	local function isFree(k: string): boolean
		return free[k] == true
	end
	local function isLit(k: string): boolean
		return lit[k] == true
	end
	eq(LiftRules.pickBank({ "a", "b", "c" }, isFree, isLit), "a", "lit")
	lit = {}
	eq(LiftRules.pickBank({ "a", "b", "c" }, isFree, isLit), "c", "last free")
	free = {}
	eq(LiftRules.pickBank({ "a", "b", "c" }, isFree, isLit), "a", "first")
end)

test("shuffle swaps by the random given, in place", function()
	local list = { "a", "b", "c" }
	-- always the first: i=3 swaps 3 and 1 (c b a), i=2 swaps 2 and 1 (b c a)
	local out = LiftRules.shuffle(list, function()
		return 1
	end)
	eq(out, list, "in place")
	eq(table.concat(list, ""), "bca")
	-- always i: nothing moves
	LiftRules.shuffle(list, function(i: number): number
		return i
	end)
	eq(table.concat(list, ""), "bca")
end)

test("byLevel sorts lowest first", function()
	local levels = { G = 0, ["150"] = 20, ["151"] = 40, ["181"] = 90 }
	local floors = LiftRules.byLevel({ "181", "G", "151", "150" }, function(k: string): number
		return levels[k]
	end)
	eq(table.concat(floors, ","), "G,150,151,181")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("liftrules: " .. #failed .. " failed")
end
