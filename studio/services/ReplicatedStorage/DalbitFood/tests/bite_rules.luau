--!strict
-- Offline tests for PERFECT and hot (ReplicatedStorage/DalbitFood/BiteRules.luau), with the real Kit.Food.Grill classes
-- and Kit.Food.Eat.Hot. Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it),
-- Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/bite_rules.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local BiteRules = require("../BiteRules")
local EatDepthNames = require("../EatDepthNames")

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local cfg = Kit.Food.Grill
local GRADE = EatDepthNames.GRADE

-- the first class of each shape, found by its Kind and Flip
local function classOf(kind: string, flip: boolean): (string, any)
	for name, class in cfg.Classes do
		if class.Kind == kind and class.Flip == flip then
			return name, class
		end
	end
	error("no class of " .. kind .. " Flip " .. tostring(flip))
end
local meatName, meat = classOf("meat", true)
local sideName, side = classOf("side", false)
local function piece(class: string, s1: number, s2: number): any
	return { class = class, secs1 = s1, secs2 = s2, frozen = true, downAt = 0 }
end
local burntAt = meat.DoneAt + meat.DoneWindow + cfg.CharDelay

test("a meat piece with both sides inside the window is Perfect, at the window's first second too", function()
	eq(BiteRules.grade(piece(meatName, meat.DoneAt, meat.DoneAt), cfg), GRADE.Perfect, "both at DoneAt")
	eq(
		BiteRules.grade(piece(meatName, meat.DoneAt + 1, meat.DoneAt + meat.DoneWindow - 0.5), cfg),
		GRADE.Perfect,
		"inside"
	)
end)

test("one side short of done is Under, not Done (catches judging only the face down)", function()
	eq(BiteRules.grade(piece(meatName, meat.DoneAt, meat.DoneAt - 1), cfg), GRADE.Under, "a raw side")
	eq(BiteRules.grade(piece(meatName, 0, 0), cfg), GRADE.Under, "raw")
end)

test("a side past the window but not burnt makes the piece Done, not Perfect", function()
	local past = meat.DoneAt + meat.DoneWindow
	eq(BiteRules.grade(piece(meatName, meat.DoneAt, past), cfg), GRADE.Done, "window end is outside it")
	eq(BiteRules.grade(piece(meatName, past, past), cfg), GRADE.Done, "both past")
end)

test("burnt at DoneAt + DoneWindow + CharDelay on either side", function()
	eq(BiteRules.grade(piece(meatName, meat.DoneAt, burntAt), cfg), GRADE.Burnt, "one side burnt")
	eq(BiteRules.grade(piece(meatName, burntAt - 0.5, burntAt - 0.5), cfg), GRADE.Done, "just short of burnt")
end)

test("a grill side is never Perfect", function()
	eq(BiteRules.grade(piece(sideName, side.DoneAt, side.DoneAt), cfg), GRADE.Done, "a done side")
end)

test("a one-sided meat class judges its cooked side only", function()
	local oneName, one
	for name, class in cfg.Classes do
		if class.Kind == "meat" and not class.Flip then
			oneName, one = name, class
		end
	end
	if oneName == nil then
		return -- Kit has no one-sided meat class: nothing to check
	end
	eq(BiteRules.grade(piece(oneName, one.DoneAt, 0), cfg), GRADE.Perfect, "cooked side one")
	eq(BiteRules.grade(piece(oneName, 0, one.DoneAt), cfg), GRADE.Perfect, "cooked side two")
end)

test("an unknown class is Under", function()
	eq(BiteRules.grade(piece("NoSuchClass", 99, 99), cfg), GRADE.Under, "unknown")
end)

test("hot lasts Kit.Food.Eat.Hot.Seconds from downAt, frozen only, never once cooled", function()
	local s = Kit.Food.Eat.Hot.Seconds
	local p = piece(meatName, 0, 0)
	eq(BiteRules.hot(p, s - 0.01, nil, s), true, "just inside")
	eq(BiteRules.hot(p, s, nil, s), false, "at the limit")
	eq(BiteRules.hot(p, 1, 1, s), false, "blown cool")
	p.frozen = false
	eq(BiteRules.hot(p, 1, nil, s), false, "not frozen")
	p.frozen, p.downAt = true, nil
	eq(BiteRules.hot(p, 1, nil, s), false, "no downAt")
end)

-- catches: the client's ToolAttr.HotUntil test and the server's blow disagreeing (one helper for both), a hotUntil not
-- downAt + seconds, or a cooled or missing hotUntil reading hot
test("hotUntil is downAt + seconds for a frozen piece only; hotAt is before it and not cooled", function()
	local s = Kit.Food.Eat.Hot.Seconds
	local p = piece(meatName, 0, 0)
	p.downAt = 3
	eq(BiteRules.hotUntil(p, s), 3 + s, "downAt + seconds")
	eq(BiteRules.hotAt(3 + s, nil, 3 + s - 0.01), true, "just before")
	eq(BiteRules.hotAt(3 + s, nil, 3 + s), false, "at it")
	eq(BiteRules.hotAt(3 + s, 4, 4), false, "blown cool")
	eq(BiteRules.hotAt(nil, nil, 0), false, "no hotUntil")
	p.frozen = false
	eq(BiteRules.hotUntil(p, s), nil, "not frozen")
	p.frozen, p.downAt = true, nil
	eq(BiteRules.hotUntil(p, s), nil, "no downAt")
end)

-- catches: a Tool's HotUntil that outlives CooledAt (a blown piece still reading hot to the client), a cooledAt that
-- invents a heat end for a piece with none, a grade missing, and a nil piece giving values
test("toolHeat is the grade and hotUntil capped at cooledAt; a nil piece gives nil, nil", function()
	local s = Kit.Food.Eat.Hot.Seconds
	local p = piece(meatName, meat.DoneAt, meat.DoneAt)
	p.downAt = 3
	local grade, hotUntil = BiteRules.toolHeat(p, nil, cfg, s)
	eq(grade, GRADE.Perfect, "the grade")
	eq(hotUntil, 3 + s, "uncooled: downAt + seconds")
	_, hotUntil = BiteRules.toolHeat(p, 4, cfg, s)
	eq(hotUntil, 4, "blown at 4: ends there")
	eq(BiteRules.hotAt(hotUntil, nil, 4), false, "cool at once")
	_, hotUntil = BiteRules.toolHeat(p, 3 + s + 1, cfg, s)
	eq(hotUntil, 3 + s, "cooled after the heat ended: the heat's own end")
	p.downAt = nil
	_, hotUntil = BiteRules.toolHeat(p, 4, cfg, s)
	eq(hotUntil, nil, "no downAt: no heat end, cooled or not")
	local none, noneUntil = BiteRules.toolHeat(nil, 4, cfg, s)
	eq(none, nil, "no piece, no grade")
	eq(noneUntil, nil, "no piece, no heat")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
