--!strict
-- Offline tests for PERFECT (ReplicatedStorage/DalbitFood/BiteRules.luau), with the real Kit.Food.Grill classes.
-- Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it),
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

-- the first class of a Kind
local function classOf(kind: string): (string, any)
	for name, class in cfg.Classes do
		if class.Kind == kind then
			return name, class
		end
	end
	error("no class of " .. kind)
end
local meatName, meat = classOf("meat")
local sideName, side = classOf("side")
local function piece(class: string, secs: number): any
	return { class = class, secs = secs }
end
local burntAt = meat.DoneAt + meat.DoneWindow + cfg.CharDelay

-- catches PERFECT missing a piece cooked through as one inside its window (brief 74 item 34: one doneness)
test("a meat piece inside its window is Perfect, at the window's first second too", function()
	eq(BiteRules.grade(piece(meatName, meat.DoneAt), cfg), GRADE.Perfect, "at DoneAt")
	eq(BiteRules.grade(piece(meatName, meat.DoneAt + meat.DoneWindow - 0.5), cfg), GRADE.Perfect, "inside")
end)

test("short of done is Under", function()
	eq(BiteRules.grade(piece(meatName, meat.DoneAt - 1), cfg), GRADE.Under, "nearly done")
	eq(BiteRules.grade(piece(meatName, 0), cfg), GRADE.Under, "raw")
end)

test("past the window but not burnt is Done, not Perfect", function()
	eq(BiteRules.grade(piece(meatName, meat.DoneAt + meat.DoneWindow), cfg), GRADE.Done, "window end is outside it")
end)

test("burnt at DoneAt + DoneWindow + CharDelay", function()
	eq(BiteRules.grade(piece(meatName, burntAt), cfg), GRADE.Burnt, "burnt")
	eq(BiteRules.grade(piece(meatName, burntAt - 0.5), cfg), GRADE.Done, "just short of burnt")
end)

test("a grill side is never Perfect", function()
	eq(BiteRules.grade(piece(sideName, side.DoneAt), cfg), GRADE.Done, "a done side")
end)

test("an unknown class is Under", function()
	eq(BiteRules.grade(piece("NoSuchClass", 99), cfg), GRADE.Under, "unknown")
end)

-- catches: a missing grade on a Tool's piece, and a nil piece giving one
test("toolGrade is the piece's grade; a nil piece gives nil", function()
	eq(BiteRules.toolGrade(piece(meatName, meat.DoneAt), cfg), GRADE.Perfect, "the grade")
	eq(BiteRules.toolGrade(nil, cfg), nil, "no piece, no grade")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
