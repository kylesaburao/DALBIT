-- Offline tests for the glowstick throw's checks on the Sticks remote (studio/player/ThrowRules.luau, with
-- studio/player/ThrowConfig.luau's values). Run from the repo root:
--     luau studio/player/tests/throw.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Every expectation is
-- derived from ThrowConfig's values.
local ThrowRules = require("../ThrowRules")
local ThrowConfig = require("../ThrowConfig")

local VERB = ThrowRules.VERB
local MIN = ThrowConfig.MinAim
local GAP = ThrowConfig.Gap
local THROW = "ThrowVerb" -- a stand-in for EmoteNames.Sticks.Throw: the rule compares against whatever is passed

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

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

local function near(a: number?, b: number, what: string)
	if a == nil or math.abs(a - b) > 1e-9 then
		error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

test("a boolean is the toggle, either way", function()
	eq(ThrowRules.verb(true, THROW), VERB.Toggle, "true")
	eq(ThrowRules.verb(false, THROW), VERB.Toggle, "false")
end)

test("the throw name is the throw", function()
	eq(ThrowRules.verb(THROW, THROW), VERB.Throw, "throw")
end)

test("anything else is Other", function()
	eq(ThrowRules.verb(nil, THROW), VERB.Other, "nil")
	eq(ThrowRules.verb(THROW .. "x", THROW), VERB.Other, "another string")
	eq(ThrowRules.verb(1, THROW), VERB.Other, "a number")
	eq(ThrowRules.verb({}, THROW), VERB.Other, "a table")
end)

test("a long enough aim comes back as its unit direction", function()
	local s = MIN * 4
	local x, y, z = ThrowRules.aim(s * 3, 0, s * 4, MIN)
	near(x, 0.6, "x")
	near(y, 0, "y")
	near(z, 0.8, "z")
end)

test("an aim at or under MinAim is no aim", function()
	eq(ThrowRules.aim(MIN, 0, 0, MIN), nil, "at MinAim")
	eq(ThrowRules.aim(MIN / 2, 0, 0, MIN), nil, "under MinAim")
	eq(ThrowRules.aim(0, 0, 0, MIN), nil, "zero")
end)

test("an aim with a NaN or infinite component is no aim", function()
	local s = MIN * 4
	eq(ThrowRules.aim(0 / 0, s, s, MIN), nil, "NaN")
	eq(ThrowRules.aim(s, math.huge, s, MIN), nil, "inf")
	eq(ThrowRules.aim(s, s, -math.huge, MIN), nil, "-inf")
end)

test("an aim whose length overflows is no aim", function()
	eq(ThrowRules.aim(1e200, 1e200, 0, MIN), nil, "overflow")
end)

test("the first throw is allowed, then not till Gap has passed", function()
	local t = 100
	eq(ThrowRules.allow(nil, t, GAP), true, "first")
	eq(ThrowRules.allow(t, t + GAP / 2, GAP), false, "inside the gap")
	eq(ThrowRules.allow(t, t + GAP, GAP), true, "at the gap")
	eq(ThrowRules.allow(t, t + GAP * 2, GAP), true, "after the gap")
end)

test("the config is frozen with positive values", function()
	eq(table.isfrozen(ThrowConfig), true, "frozen")
	eq(GAP > 0, true, "Gap")
	eq(MIN > 0, true, "MinAim")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("throw tests failed: " .. table.concat(failed, ", "))
end
