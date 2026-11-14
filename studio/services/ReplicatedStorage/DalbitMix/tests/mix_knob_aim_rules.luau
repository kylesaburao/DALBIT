--!strict
-- Offline test of the knobs' click-to-set rules (DalbitMix/MixKnobAimRules.luau). Each test names the failure it catches.
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_knob_aim_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixKnobAimRules = require("../MixKnobAimRules")
local MixPanelClientConfig = require("../MixPanelClientConfig")
local MixPanelInputRules = require("../MixPanelInputRules")
local MixPanelNames = require("../MixPanelNames")

local Rules = MixKnobAimRules
local InputKind = MixPanelNames.InputKind
local sweep = MixPanelClientConfig.Look.KnobSweepDegrees
local mid = MixConfig.Defaults.Knob
local RADIUS, MARGIN = 22, 4
local EPS = 1e-6
local passed, failed = 0, 0

local function near(a: number, b: number): boolean
	return math.abs(a - b) < EPS
end

local function test(name: string, body: () -> boolean)
	if body() then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function aimAt(x: number, y: number): number?
	return Rules.aim(0, 0, x, y, RADIUS, MARGIN)
end

test("up is the centre value, right and left are a quarter of the sweep either side", function()
	local right, left = aimAt(RADIUS, 0), aimAt(-RADIUS, 0)
	return near(aimAt(0, -RADIUS) :: number, mid)
		and near(right :: number, mid + 90 / sweep)
		and near(left :: number, mid - 90 / sweep)
end)

test("the aim is the angle mapping's own value (one mapping, not a copy)", function()
	return near(aimAt(10, -15) :: number, MixPanelInputRules.knobAngleValue(0, 0, 10, -15))
end)

test("the dead zone below the knob snaps to the nearer end", function()
	local low, high = aimAt(-3, RADIUS), aimAt(3, RADIUS)
	return low == 0 and high == 1
end)

test("the ends of the travel are the values 0 and 1, and just inside them a degree short", function()
	local function at(degrees: number): number
		local r = math.rad(degrees)
		return Rules.aim(0, 0, math.sin(r) * RADIUS, -math.cos(r) * RADIUS, RADIUS, MARGIN) :: number
	end
	local edge = sweep / 2
	return near(at(edge), 1)
		and near(at(-edge), 0)
		and near(at(edge - 1), 1 - 1 / sweep)
		and near(at(-edge + 1), 1 / sweep)
		and at(edge + 1) == 1
		and at(-edge - 1) == 0
end)

test("the reach boundary: the ring margin aims, past it does not", function()
	return aimAt(Rules.reach(RADIUS, MARGIN) - 0.01, 0) ~= nil and aimAt(Rules.reach(RADIUS, MARGIN) + 0.01, 0) == nil
end)

test("a pointer at the centre aims at nothing", function()
	return aimAt(0, 0) == nil
		and aimAt(0, -MixPanelClientConfig.Input.KnobAimDeadShare * RADIUS * 0.9) == nil
		and aimAt(0, -MixPanelClientConfig.Input.KnobAimDeadShare * RADIUS * 1.1) ~= nil
end)

test("a mouse shows the ghost on hover, not while pressed; a touch only while down", function()
	return Rules.ghost(InputKind.Mouse, 0.3, false) == 0.3
		and Rules.ghost(InputKind.Mouse, 0.3, true) == nil
		and Rules.ghost(InputKind.Touch, 0.3, true) == 0.3
		and Rules.ghost(InputKind.Touch, 0.3, false) == nil
		and Rules.ghost(InputKind.Gamepad, 0.3, false) == nil
		and Rules.ghost(InputKind.Mouse, nil, false) == nil
end)

test("a tap is a touch under the slop; the slop is a share of the radius", function()
	local slop = Rules.tapSlop(RADIUS)
	return near(slop, MixPanelClientConfig.Input.KnobTapShare * RADIUS)
		and Rules.isTap(RADIUS, slop - 0.01)
		and not Rules.isTap(RADIUS, slop + 0.01)
end)

test("a fine press does not jump", function()
	return Rules.pressValue(0.7, true) == nil
		and Rules.pressValue(0.7, false) == 0.7
		and Rules.pressValue(nil, false) == nil
end)

test("press then drag: the drag carries on from the jumped value, up and right raise it", function()
	local jumped = Rules.pressValue(aimAt(0, -RADIUS), false) :: number
	local px = MixConfig.Input.KnobPixels
	return near(Rules.drag(jumped, 0, 0, false), jumped)
		and near(Rules.drag(jumped, 0, -px / 4, false), jumped + 0.25)
		and near(Rules.drag(jumped, -px / 4, 0, false), jumped - 0.25)
		and Rules.drag(jumped, 0, -10 * px, false) == 1
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("mix_knob_aim_rules failed")
end
