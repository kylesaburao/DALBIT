--!strict
-- Offline test of placing a player (DalbitMix/MixLineFree.luau, brief 61 items 153.4 and 167; docs/ops/rules.md "States and
-- screen space are explicit"): one general step. A character is first freed from whatever holds it (its sitting, and every joint
-- or constraint from one of its parts to an anchored part outside it), and moved only once a fresh look finds nothing holding it; a hold
-- that will not let go is given up on after the wait, and the character placed anyway. The Play bug it was written for: a take
-- while seated on a hall stool unseated the character but left it at the stool, since the move ran before the unseat took
-- effect. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_line_free.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixLineFree = require("../MixLineFree")

local Step = MixLineFree.Step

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

local WAIT = 1 -- the wait the tests give a hold to let go (the runtime's is MixLineConfig.Place.FreeSeconds)

-- a body: its sitting and its joints (each one that holds it, to an anchored part outside it, or one that doesn't: its own, or a
-- carried prop's)
local function body(sitting: boolean, outside: { string }, inside: { string }?): MixLineFree.Body
	local joints: { MixLineFree.Joint<string> } = {}
	for _, id in outside do
		table.insert(joints, { joint = id, holds = true })
	end
	if inside ~= nil then
		for _, id in inside do
			table.insert(joints, { joint = id, holds = false })
		end
	end
	return { sitting = sitting, joints = joints } :: MixLineFree.Body
end

test("a character nothing holds is placed at once (its own joints and a carried tray's weld are not holds)", function()
	local plan = MixLineFree.look(body(false, {}, { "Neck", "RootJoint", "TrayWeld" }), 0, WAIT)
	assert(plan.step == Step.Place, "a free character was not placed at once: " .. plan.step)
	assert(#plan.release == 0 and not plan.unsit, "a free character's own joints were let go")
end)

test("a held character is freed first, never moved while held (the seated take left the DJ at the stool)", function()
	-- seated (sitting and the seat's weld), and also welded and roped to things outside it: every hold goes, none of its own
	local held = body(true, { "SeatWeld", "CartWeld", "Rope" }, { "Neck" })
	local plan = MixLineFree.look(held, 0, WAIT)
	assert(plan.step == Step.Free, "a held character was moved before it was freed: " .. plan.step)
	assert(plan.unsit, "its sitting was not ended")
	local let: { [string]: boolean } = {}
	for _, id in plan.release do
		let[id] = true
	end
	assert(let.SeatWeld and let.CartWeld and let.Rope, "not every hold outside it was let go")
	assert(let.Neck == nil, "one of its own joints was let go")
end)

test("then placed once a fresh look finds it free", function()
	local plan = MixLineFree.look(body(false, {}, { "Neck" }), 0.1, WAIT)
	assert(plan.step == Step.Place, "the freed character was not placed: " .. plan.step)
end)

test("a hold that has not let go yet is freed again while the wait runs (the unseat has not taken effect)", function()
	local plan = MixLineFree.look(body(true, { "SeatWeld" }), WAIT / 2, WAIT)
	assert(plan.step == Step.Free, "a still-held character was moved inside the wait: " .. plan.step)
end)

test("a hold that will not let go by the end of the wait is given up on: placed anyway, with its reason", function()
	local plan = MixLineFree.look(body(true, { "SeatWeld" }), WAIT, WAIT)
	assert(plan.step == Step.GiveUp, "a stuck hold was waited on for ever: " .. plan.step)
	assert(plan.reason ~= nil and plan.reason ~= "", "giving up said no reason")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_line_free: " .. #failed .. " failed")
end
