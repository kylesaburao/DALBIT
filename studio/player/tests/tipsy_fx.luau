--!strict
-- Offline tests for Tipsy's effects as numbers (6b3-D D2 and D3: the pure module studio/player/client/TipsyFxRules.luau
-- on the repo's Kit.Food.Tipsy, with Tipsy.effects for the REDUCE MOTION switch; contract C5,
-- docs/detail-notes/6b/6b3-c5-tipsy.md). Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau
-- loads it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/tipsy_fx.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. Every expectation is derived from Kit's values.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../build/Plan"))
local Tipsy = require("../client/Tipsy")
local Fx = require("../client/TipsyFxRules")

local R = Kit.Food.Tipsy
local E, FX, LOOK = R.Effects, R.Fx, R.Look
local TOP = #R.Steps

local passed, failed = 0, {}

local function test(name: string, fn: () -> ...unknown)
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
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- the targets the screen would ease toward at a level, through Tipsy.effects as TipsyFx asks
local function targetsAt(level: number, reduceMotion: boolean): (number, number)
	local fx = Tipsy.effects(R, level, reduceMotion)
	return Fx.targets(R, level, fx.Sway, fx.Swirl)
end

test("grow: 1 at the gate, Grow more each level above, capped at the top level", function()
	near(Fx.grow(R, E.Sway, E.Sway), 1, "at the gate")
	near(Fx.grow(R, E.Sway, E.Sway + 1), 1 + FX.Grow, "one above")
	near(Fx.grow(R, E.Sway, TOP + 3), 1 + FX.Grow * (TOP - E.Sway), "never past the top level")
end)

test("targets: no sway or swirl below their gates", function()
	for level = 0, E.Sway - 1 do
		local a, b = targetsAt(level, false)
		eq(a, 0, "sway at " .. level)
		eq(b, 0, "swirl at " .. level)
	end
	local a, b = targetsAt(E.Sway, false)
	near(a, 1, "sway at its gate")
	eq(b, if E.Swirl <= E.Sway then 1 else 0, "swirl at the sway gate")
end)

test("targets: the swirl at its gate, over a grown sway", function()
	local a, b = targetsAt(E.Swirl, false)
	near(a, Fx.grow(R, E.Sway, E.Swirl), "sway grown")
	near(b, 1, "swirl at its gate")
end)

test("REDUCE MOTION: no camera turn and no edge at any level; the cheeks stay", function()
	for level = 0, TOP do
		local a, b = targetsAt(level, true)
		eq(a, 0, "sway at " .. level)
		eq(b, 0, "swirl at " .. level)
		local fx = Tipsy.effects(R, level, true)
		eq(fx.Blur, false, "edge at " .. level)
		eq(fx.Cheeks, level >= E.Cheeks, "cheeks at " .. level)
		local pitch, yaw, roll = Fx.angles(R, a, b, 1.234)
		eq(pitch, 0, "pitch")
		eq(yaw, 0, "yaw")
		eq(roll, 0, "roll")
	end
end)

test("angles: zero at no amount; bounded by Kit's degrees", function()
	local p, y, r = Fx.angles(R, 0, 0, 3.7)
	eq(p, 0, "pitch")
	eq(y, 0, "yaw")
	eq(r, 0, "roll")
	local sway, swirl = targetsAt(TOP, false)
	local maxPitch = math.rad((FX.SwayPitch * sway + FX.SwirlCircle * swirl))
	local maxYaw = math.rad((FX.SwayYaw * sway + FX.SwirlCircle * swirl))
	local maxRoll = math.rad((FX.SwayRoll * sway + FX.SwirlRoll * swirl))
	for i = 0, 400 do
		local t = i * 0.05
		p, y, r = Fx.angles(R, sway, swirl, t)
		assert(math.abs(p) <= maxPitch + 1e-12, "pitch bounded at " .. t)
		assert(math.abs(y) <= maxYaw + 1e-12, "yaw bounded at " .. t)
		assert(math.abs(r) <= maxRoll + 1e-12, "roll bounded at " .. t)
	end
end)

test("angles: the sway alone repeats each SwayPeriod and rolls to SwayRoll at a quarter", function()
	local a = 1
	local p0, y0, r0 = Fx.angles(R, a, 0, 0.4)
	local p1, y1, r1 = Fx.angles(R, a, 0, 0.4 + FX.SwayPeriod)
	near(p0, p1, "pitch")
	near(y0, y1, "yaw")
	near(r0, r1, "roll")
	local _, _, r = Fx.angles(R, a, 0, FX.SwayPeriod / 4)
	near(r, math.rad(FX.SwayRoll), "roll at the quarter")
end)

test("swayPhase: -1 to 1 in step with the sway's roll, 1 at a quarter period, repeating each SwayPeriod", function()
	near(Fx.swayPhase(R, 0), 0, "0 at the start")
	near(Fx.swayPhase(R, FX.SwayPeriod / 4), 1, "1 at the quarter")
	near(Fx.swayPhase(R, 3 * FX.SwayPeriod / 4), -1, "-1 at three quarters")
	for i = 0, 11 do
		local t = i * FX.SwayPeriod / 12
		local phase = Fx.swayPhase(R, t)
		near(phase, Fx.swayPhase(R, t + FX.SwayPeriod), "repeats at " .. t)
		local _, _, roll = Fx.angles(R, 1, 0, t)
		near(roll, math.rad(FX.SwayRoll) * phase, "the roll follows it at " .. t)
	end
end)

test("angles: the swirl circles the gaze SwirlCircle off centre", function()
	for i = 0, 7 do
		local t = i * FX.SwirlPeriod / 8
		local p, y = Fx.angles(R, 0, 1, t)
		near(math.sqrt(p * p + y * y), math.rad(FX.SwirlCircle), "radius at " .. t)
	end
end)

test("approach: eases toward the target, never past it; no ease is instant", function()
	local x = Fx.approach(0, 1, FX.Ease, FX.Ease)
	near(x, 1 - math.exp(-1), "one ease time")
	local y = 0
	for _ = 1, 600 do
		y = Fx.approach(y, 1, 1 / 60, FX.Ease)
		assert(y <= 1, "past the target")
	end
	assert(y > 0.99, "settles")
	eq(Fx.approach(0.3, 1, 0, FX.Ease), 0.3, "no time, no change")
	eq(Fx.approach(0.3, 1, 1 / 60, 0), 1, "no ease")
end)

test(
	"edge: nil below EdgeFrom; each level's EdgePeak as a transparency and its EdgeDepth, the top's past it",
	function()
		for level = 0, FX.EdgeFrom - 1 do
			eq(Fx.edge(R, level), nil, "edge at " .. level)
			eq(Fx.edgeDepth(R, level), nil, "depth at " .. level)
		end
		local lastT, lastD = math.huge, 0
		for level = FX.EdgeFrom, TOP do
			local t = Fx.edge(R, level) :: number
			local d = Fx.edgeDepth(R, level) :: number
			near(t, 1 - FX.EdgePeak[level], "transparency at " .. level)
			eq(d, FX.EdgeDepth[level], "depth at " .. level)
			assert(t >= 0 and t <= 1, "in range at " .. level)
			assert(t < lastT and d > lastD, "darker and deeper than the level before at " .. level)
			lastT, lastD = t, d
		end
		near(Fx.edge(R, TOP + 2) :: number, 1 - FX.EdgePeak[TOP], "past the top")
		eq(Fx.edgeDepth(R, TOP + 2), FX.EdgeDepth[TOP], "depth past the top")
	end
)

test(
	"edge: shown at levels 1 to the top as the spec draws, and REDUCE MOTION's switch (Tipsy.effects at the top)",
	function()
		eq(FX.EdgeFrom, 1, "the edge from level 1")
		for level = 1, TOP do
			assert(Fx.edge(R, level) ~= nil and Fx.edgeDepth(R, level) ~= nil, "a look at " .. level)
		end
		eq(Tipsy.effects(R, TOP, false).Blur, true, "allowed without reduce motion")
		eq(Tipsy.effects(R, TOP, true).Blur, false, "off under reduce motion")
	end
)

test("cheeks: nil while sober, Transparency at the gate, Step deeper each level, within 0..1", function()
	for level = 0, E.Cheeks - 1 do
		eq(Fx.cheeks(R, level), nil, "cheeks at " .. level)
	end
	near(Fx.cheeks(R, E.Cheeks) :: number, LOOK.Transparency, "at the gate")
	for level = E.Cheeks + 1, TOP do
		local t = Fx.cheeks(R, level) :: number
		near(t, LOOK.Transparency - LOOK.Step * (level - E.Cheeks), "at " .. level)
		assert(t >= 0 and t <= 1, "in range at " .. level)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tipsy fx tests failed: " .. table.concat(failed, "; "))
end
