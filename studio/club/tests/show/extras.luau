--!strict
-- Offline tests for the show core's family extras (studio/club/client/Show/SceneExtras.luau): a def's range with open
-- and closed ends and its default checked at load; a spec's extras read at their value, a missing key or nil extras at
-- the default; valid refusing a key the family doesn't declare, a non-finite value and one outside its range; and
-- Scenes.valid refusing a spec whose extras its family refuses, while Tide's declared defaults pass. Each
-- family's own extras (a non-default value changing its motion, an out-of-range one refused) are tested in its suite:
-- tidal, pendulum, spiral, crowns and march. Run from the repo root:
--     luau studio/club/tests/show/extras.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneExtras = require("../../client/Show/SceneExtras")
local Scenes = require("../../client/Show/Scenes")
local Tide = require("../../client/Show/Tide")
local Pendulum = require("../../client/Show/Pendulum")
local WaveScenes = require("./fixtures/wavescenes")
local SpecExtras = require("./fixtures/specextras")

type SceneSpec = ShowTypes.SceneSpec
type ExtraDef = SceneExtras.ExtraDef

local EXTRA = ShowNames.Extra
local SCENE = ShowNames.SceneId
local OPEN, CLOSED, UNBOUNDED = SceneExtras.OPEN, SceneExtras.CLOSED, SceneExtras.UNBOUNDED
-- a test def's range and default: (LOW, HIGH] with DEFAULT inside
local LOW = 0
local HIGH = 1
local DEFAULT = 0.25
local INSIDE = 0.75

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local venue = WaveScenes.synthetic(2)

local function tidal(): SceneSpec
	return WaveScenes.spec(SCENE.Tidal, venue.zoneId)
end

local function def(): ExtraDef
	return SceneExtras.def(EXTRA.TideCycles, DEFAULT, LOW, HIGH, OPEN, CLOSED)
end

test("a def's range: open ends exclude, closed ends include, non-finite is never within", function()
	local d = def()
	eq(SceneExtras.within(d, LOW), false, "the open min")
	eq(SceneExtras.within(d, HIGH), true, "the closed max")
	eq(SceneExtras.within(d, INSIDE), true, "inside")
	eq(SceneExtras.within(d, HIGH + DEFAULT), false, "above")
	eq(SceneExtras.within(d, 0 / 0), false, "NaN")
	local unbounded = SceneExtras.def(EXTRA.TideCycles, DEFAULT, LOW, UNBOUNDED, CLOSED, OPEN)
	eq(SceneExtras.within(unbounded, LOW), true, "the closed min")
	eq(SceneExtras.within(unbounded, 1e9), true, "unbounded above")
	eq(SceneExtras.within(unbounded, math.huge), false, "inf is never within")
end)

test("a def whose default is outside its range fails at load", function()
	local ok = pcall(SceneExtras.def, EXTRA.TideCycles, LOW, LOW, HIGH, OPEN, CLOSED)
	eq(ok, false, "the default on an open end")
end)

test("value reads the spec's extra, or the default when the key or extras is missing", function()
	local d = def()
	eq(SceneExtras.value(tidal(), d), DEFAULT, "extras nil")
	eq(SceneExtras.value(SpecExtras.with(tidal(), { [EXTRA.TideSwellFloor] = INSIDE }), d), DEFAULT, "key missing")
	eq(SceneExtras.value(SpecExtras.with(tidal(), { [EXTRA.TideCycles] = INSIDE }), d), INSIDE, "the spec's value")
end)

test("valid refuses an undeclared key, a non-finite value and an out-of-range one", function()
	local defs = { def() }
	eq(SceneExtras.valid(tidal(), defs), true, "extras nil")
	eq(SceneExtras.valid(SpecExtras.with(tidal(), {}), defs), true, "extras empty")
	eq(SceneExtras.valid(SpecExtras.with(tidal(), { [EXTRA.TideCycles] = INSIDE }), defs), true, "in range")
	eq(SceneExtras.valid(SpecExtras.with(tidal(), { [EXTRA.TideSwellFloor] = INSIDE }), defs), false, "undeclared")
	eq(SceneExtras.valid(SpecExtras.with(tidal(), { [EXTRA.TideCycles] = 0 / 0 }), defs), false, "NaN")
	eq(SceneExtras.valid(SpecExtras.with(tidal(), { [EXTRA.TideCycles] = LOW }), defs), false, "out of range")
end)

test("Scenes.valid refuses a spec its family's extras refuse; the declared defaults pass", function()
	eq(Scenes.valid(tidal(), venue.zones), true, "the row")
	for _, d in Tide.EXTRAS do
		local spec = SpecExtras.with(tidal(), { [d.name] = d.default })
		eq(Scenes.valid(spec, venue.zones), true, d.name .. " at its default")
	end
	local other = SpecExtras.with(tidal(), { [EXTRA.PendulumSlotLag] = Pendulum.SLOT_LAG })
	eq(Scenes.valid(other, venue.zones), false, "another family's extra")
	local wide = SpecExtras.with(tidal(), { [EXTRA.TideSwellFloor] = HIGH + DEFAULT })
	eq(Scenes.valid(wide, venue.zones), false, "out of range")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(string.format("%d extras test(s) failed", #failed))
end
