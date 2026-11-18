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
	return { class = class, secs = secs, frozen = true, since = 0 }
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

test("hot lasts Kit.Food.Eat.Hot.Seconds from since, frozen only, never once cooled", function()
	local s = Kit.Food.Eat.Hot.Seconds
	local p = piece(meatName, 0)
	eq(BiteRules.hot(p, s - 0.01, nil, s), true, "just inside")
	eq(BiteRules.hot(p, s, nil, s), false, "at the limit")
	eq(BiteRules.hot(p, 1, 1, s), false, "blown cool")
	p.frozen = false
	eq(BiteRules.hot(p, 1, nil, s), false, "not frozen")
	p.frozen, p.since = true, nil
	eq(BiteRules.hot(p, 1, nil, s), false, "no since")
end)

-- catches: the client's ToolAttr.HotUntil test and the server's blow disagreeing (one helper for both), a hotUntil not
-- since + seconds, or a cooled or missing hotUntil reading hot
test("hotUntil is since + seconds for a frozen piece only; hotAt is before it and not cooled", function()
	local s = Kit.Food.Eat.Hot.Seconds
	local p = piece(meatName, 0)
	p.since = 3
	eq(BiteRules.hotUntil(p, s), 3 + s, "since + seconds")
	eq(BiteRules.hotAt(3 + s, nil, 3 + s - 0.01), true, "just before")
	eq(BiteRules.hotAt(3 + s, nil, 3 + s), false, "at it")
	eq(BiteRules.hotAt(3 + s, 4, 4), false, "blown cool")
	eq(BiteRules.hotAt(nil, nil, 0), false, "no hotUntil")
	p.frozen = false
	eq(BiteRules.hotUntil(p, s), nil, "not frozen")
	p.frozen, p.since = true, nil
	eq(BiteRules.hotUntil(p, s), nil, "no since")
end)

-- catches: a Tool's HotUntil that outlives CooledAt (a blown piece still reading hot to the client), a cooledAt that
-- invents a heat end for a piece with none, a grade missing, and a nil piece giving values
test("toolHeat is the grade and hotUntil capped at cooledAt; a nil piece gives nil, nil", function()
	local s = Kit.Food.Eat.Hot.Seconds
	local p = piece(meatName, meat.DoneAt)
	p.since = 3
	local grade, hotUntil = BiteRules.toolHeat(p, nil, cfg, s)
	eq(grade, GRADE.Perfect, "the grade")
	eq(hotUntil, 3 + s, "uncooled: since + seconds")
	_, hotUntil = BiteRules.toolHeat(p, 4, cfg, s)
	eq(hotUntil, 4, "blown at 4: ends there")
	eq(BiteRules.hotAt(hotUntil, nil, 4), false, "cool at once")
	_, hotUntil = BiteRules.toolHeat(p, 3 + s + 1, cfg, s)
	eq(hotUntil, 3 + s, "cooled after the heat ended: the heat's own end")
	p.since = nil
	_, hotUntil = BiteRules.toolHeat(p, 4, cfg, s)
	eq(hotUntil, nil, "no since: no heat end, cooled or not")
	local none, noneUntil = BiteRules.toolHeat(nil, 4, cfg, s)
	eq(none, nil, "no piece, no grade")
	eq(noneUntil, nil, "no piece, no heat")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
