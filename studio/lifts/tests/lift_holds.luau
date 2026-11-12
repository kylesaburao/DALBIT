--!strict
-- Offline test of placing a character (studio/lifts/LiftHolds.luau; docs/ops/rules.md "States and screen space are
-- explicit"; docs/reviews/61-state-audit.md finding 4): one general step. Each holder once (Free, Seat, Lift, Dance, Gone),
-- the placer's own hold kept, and the wait given up on once. The Play bug it catches: a take while seated on a hall stool
-- unseated the character but left it at the stool, since the move ran before the unseat took effect; and a mover that
-- frees a character from one holder only. Each test names the failure it catches. Run from the repo root:
--     luau studio/lifts/tests/lift_holds.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local LiftHolds = require("../LiftHolds")

local Holder, Step = LiftHolds.Holder, LiftHolds.Step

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

-- the wait the tests give a hold to let go: only waited's place against it matters (the runtime's is
-- Kit.Lifts.FreeSeconds)
local WAIT = 1

-- a living body, free unless the overrides say otherwise; its own joints and a carried tray's weld never hold it
local function body(over: { riding: boolean?, dancing: boolean?, sitting: boolean?, pins: { string }? }): LiftHolds.Body
	local joints: { LiftHolds.Joint<string> } = {
		{ joint = "Neck", holds = false },
		{ joint = "TrayWeld", holds = false },
	}
	local pins = over.pins
	if pins ~= nil then
		for _, id in pins do
			table.insert(joints, { joint = id, holds = true })
		end
	end
	return {
		alive = true,
		riding = over.riding == true,
		dancing = over.dancing == true,
		sitting = over.sitting == true,
		joints = joints,
	}
end

test("Free: nothing holds it, so it is placed at once and none of its own joints go", function()
	local plan = LiftHolds.look(body({}), nil, 0, WAIT)
	assert(LiftHolds.holderOf(body({}), nil) == Holder.Free, "a free body was taken as held")
	assert(plan.step == Step.Place, "a free body was not placed at once: " .. plan.step)
	assert(#plan.release == 0 and not plan.unsit, "a free body's own joints were let go")
end)

test("Seat: sitting and pinned, it is freed first and never moved while held (the stool bug)", function()
	local held = body({ sitting = true, pins = { "SeatWeld", "Rope" } })
	local plan = LiftHolds.look(held, nil, 0, WAIT)
	assert(plan.holder == Holder.Seat and plan.step == Step.Free, "a seated body was moved before it was freed")
	assert(plan.unsit, "its sitting was not ended")
	local let: { [string]: boolean } = {}
	for _, id in plan.release do
		let[id] = true
	end
	assert(let.SeatWeld and let.Rope and let.Neck == nil and let.TrayWeld == nil, "the wrong joints were let go")
end)

test("Lift: a rider is freed from the lift before anything else holds it", function()
	local plan = LiftHolds.look(body({ riding = true, sitting = true, pins = { "SeatWeld" } }), nil, 0, WAIT)
	assert(plan.holder == Holder.Lift and plan.step == Step.Free, "a rider was not freed from the lift first")
	assert(#plan.release == 0 and not plan.unsit, "the lift's step let go of the seat's hold too")
end)

test("Dance: a paired dancer is freed from the pair, unless the dance is the one placing them", function()
	local dancer = body({ dancing = true })
	local plan = LiftHolds.look(dancer, nil, 0, WAIT)
	assert(plan.holder == Holder.Dance and plan.step == Step.Free, "a paired dancer was moved out of the pair")
	local own = LiftHolds.look(dancer, Holder.Dance, 0, WAIT)
	assert(own.step == Step.Place, "the dance placing its own joiner broke the pair: " .. own.step)
end)

test("Gone: no living character is never moved, and says why", function()
	local gone = body({ sitting = true })
	gone.alive = false
	local plan = LiftHolds.look(gone, nil, 0, WAIT)
	assert(plan.holder == Holder.Gone and plan.step == Step.Skip, "a missing or dead character was moved")
	assert(plan.reason ~= nil and plan.reason ~= "", "the skip said no reason")
end)

test("a hold that will not let go by the end of the wait is given up on: placed anyway, with its reason", function()
	local held = body({ sitting = true, pins = { "SeatWeld" } })
	assert(LiftHolds.look(held, nil, WAIT / 2, WAIT).step == Step.Free, "a held body was moved inside the wait")
	local plan = LiftHolds.look(held, nil, WAIT, WAIT)
	assert(plan.step == Step.GiveUp, "a stuck hold was waited on for ever: " .. plan.step)
	assert(plan.reason ~= nil and plan.reason ~= "", "giving up said no reason")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("lift_holds: " .. #failed .. " failed")
end
