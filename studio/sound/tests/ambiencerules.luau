-- Offline tests for the ambience's pure rules (studio/sound/AmbienceRules.luau): the rain level is 0 without SkySync,
-- the wind rises from its dry volume by level * lift, a one-shot zone needs oneShot and every, its wait runs over
-- every[1]..every[2] with the draw, and its pick gives each sound an equal share of the draws. Run from the repo root:
--     luau studio/sound/tests/ambiencerules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local AmbienceRules = require("../AmbienceRules")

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

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- stand-ins for Kit.Sound's shapes: the tests need only their form, not the game's values
local EVERY = { 10, 40 }
local SOUNDS = { "A", "B", "C", "D" }
local DRY, LIFT = 0.5, 0.75

test("the module is frozen", function()
	eq(table.isfrozen(AmbienceRules), true, "AmbienceRules frozen")
end)

test("the rain level is the sky's while SkySync is there, 0 without it", function()
	eq(AmbienceRules.rainLevel(nil), 0, "no SkySync")
	eq(AmbienceRules.rainLevel(0), 0, "dry")
	eq(AmbienceRules.rainLevel(0.4), 0.4, "a shower rising")
	eq(AmbienceRules.rainLevel(1), 1, "a full shower")
end)

test("the wind rises from its dry volume by level * lift", function()
	eq(AmbienceRules.wind(DRY, 0, LIFT), DRY, "dry")
	near(AmbienceRules.wind(DRY, 1, LIFT), DRY + LIFT, "a full shower")
	near(AmbienceRules.wind(DRY, 0.5, LIFT), DRY + LIFT / 2, "half")
	eq(AmbienceRules.wind(0, 1, 0), 0, "no lift")
end)

test("a one-shot zone needs oneShot and every", function()
	eq(AmbienceRules.isOneShot({ oneShot = true, every = EVERY, sounds = SOUNDS }), true, "both")
	eq(AmbienceRules.isOneShot({ oneShot = true, sounds = SOUNDS }), false, "no every")
	eq(AmbienceRules.isOneShot({ every = EVERY, sounds = SOUNDS }), false, "no oneShot")
	eq(AmbienceRules.isOneShot({ oneShot = false, every = EVERY, sounds = SOUNDS }), false, "oneShot false")
	eq(AmbienceRules.isOneShot({ sounds = SOUNDS }), false, "a looped zone")
end)

test("a one-shot's wait runs from every[1] to every[2] with the draw", function()
	eq(AmbienceRules.oneShotWait(EVERY, 0), EVERY[1], "draw 0")
	eq(AmbienceRules.oneShotWait(EVERY, 1), EVERY[2], "draw 1")
	near(AmbienceRules.oneShotWait(EVERY, 0.5), (EVERY[1] + EVERY[2]) / 2, "draw 0.5")
	eq(AmbienceRules.oneShotWait({ 5, 5 }, 0.7), 5, "a fixed wait")
end)

test("a one-shot's pick gives each sound an equal share of the draws", function()
	eq(AmbienceRules.oneShotPick(SOUNDS, 0), SOUNDS[1], "draw 0")
	eq(AmbienceRules.oneShotPick(SOUNDS, 0.2499), SOUNDS[1], "the first quarter")
	eq(AmbienceRules.oneShotPick(SOUNDS, 0.25), SOUNDS[2], "the second quarter")
	eq(AmbienceRules.oneShotPick(SOUNDS, 0.99), SOUNDS[4], "the last quarter")
	eq(AmbienceRules.oneShotPick(SOUNDS, 1), SOUNDS[4], "draw 1 stays on the last")
	eq(AmbienceRules.oneShotPick({ "Only" }, 0.6), "Only", "one sound")
	local counts = {}
	for k = 0, 999 do
		local key = AmbienceRules.oneShotPick(SOUNDS, k / 1000)
		counts[key] = (counts[key] or 0) + 1
	end
	for _, key in SOUNDS do
		eq(counts[key], 250, "draws on " .. key)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("ambiencerules: " .. table.concat(failed, ", "))
end
