--!strict
-- Offline tests for Tipsy's muffle as numbers (brief 37 answers 105 to 115: the pure module
-- studio/player/client/TipsyMuffleRules.luau on the repo's Kit.Food.Tipsy). Kit comes in as source text with the stubs'
-- host (studio/npc/tests/kitload.luau loads it), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/tipsy_muffle.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. Every expectation is derived
-- from Kit's values.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../build/Plan"))
local Muffle = require("../client/TipsyMuffleRules")
local Fx = require("../client/TipsyFxRules")

local R: Muffle.Rules = Kit.Food.Tipsy
local FXR: Fx.Rules = Kit.Food.Tipsy
local M = R.Muffle
local TOP = #R.Steps
local CLEAR = M.ClearHz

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
	if math.abs(a - b) > 1e-6 * math.max(1, math.abs(b)) then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- the cutoff's depth in octaves under ClearHz
local function octaves(hz: number): number
	return math.log(CLEAR / hz, 2)
end

-- runs step for `seconds` in frames of `dt` from (hz, wet); the last values
local function run(hz: number, wet: number, level: number, reduce: boolean, photo: boolean, seconds: number)
	local dt = 1 / 60 -- one frame at 60 fps: a test step, not a game value
	for _ = 1, math.floor(seconds / dt) do
		hz, wet = Muffle.step(R, hz, wet, level, reduce, photo, dt)
	end
	return hz, wet
end

test("Kit: a cutoff per level, TIPSY clear, falling each level from MERRY; the echo only from EchoFrom", function()
	eq(#M.CutoffHz, TOP, "a cutoff per level")
	eq(M.CutoffHz[1], CLEAR, "TIPSY: no muffle")
	for level = 2, TOP do
		assert(M.CutoffHz[level] < M.CutoffHz[level - 1], "level " .. level .. " more muffled than the one before")
	end
	eq(M.EchoFrom, TOP, "the echo at SPINNING only")
	assert(M.EchoWet > 0 and M.EchoWet < 1, "a soft echo")
	assert(M.Breathe > 0 and M.Breathe < 1, "the breathing is a share of the depth")
end)

test("target: clear when sober and at TIPSY, each level's cutoff above, the echo from EchoFrom", function()
	local hz, wet = Muffle.target(R, 0, false, false)
	eq(hz, CLEAR, "sober")
	eq(wet, 0, "no echo sober")
	for level = 1, TOP do
		hz, wet = Muffle.target(R, level, false, false)
		eq(hz, M.CutoffHz[level], "level " .. level .. "'s cutoff")
		eq(wet, if level >= M.EchoFrom then M.EchoWet else 0, "level " .. level .. "'s echo")
	end
	hz, wet = Muffle.target(R, TOP + 2, false, false)
	eq(hz, M.CutoffHz[TOP], "past the top reads the top")
	eq(wet, M.EchoWet, "past the top: the echo")
	hz = Muffle.target(R, 0 / 0, false, false)
	eq(hz, CLEAR, "a NaN level is clear")
end)

test("REDUCE MOTION and photo mode clear the muffle and the echo at every level", function()
	for level = 0, TOP do
		for _, flags in { { true, false }, { false, true }, { true, true } } do
			local hz, wet = Muffle.target(R, level, flags[1], flags[2])
			eq(hz, CLEAR, "clear at " .. level)
			eq(wet, 0, "no echo at " .. level)
		end
	end
end)

test("step: eases in over Ease seconds in octaves, never past the target, and back out", function()
	local goal = M.CutoffHz[TOP]
	local hz, wet = Muffle.step(R, CLEAR, 0, TOP, false, false, M.Ease)
	near(octaves(hz), octaves(goal) * (1 - math.exp(-1)), "one Ease: 1 - 1/e of the octaves")
	near(wet, M.EchoWet * (1 - math.exp(-1)), "one Ease: 1 - 1/e of the echo")
	hz, wet = run(CLEAR, 0, TOP, false, false, 3 * M.Ease)
	assert(hz > goal and hz < CLEAR, "on the way in after three Ease")
	assert(octaves(hz) > 0.9 * octaves(goal), "most of the way after three Ease (a few seconds)")
	hz, wet = run(hz, wet, TOP, false, false, 20 * M.Ease)
	near(hz, goal, "settled at the level's cutoff")
	near(wet, M.EchoWet, "settled at the echo")
	hz, wet = run(hz, wet, 0, false, false, 20 * M.Ease)
	near(hz, CLEAR, "eased back to clear when sober")
	near(wet, 0, "the echo gone")
	local same, sameWet = Muffle.step(R, goal, M.EchoWet, TOP, false, false, 0)
	near(same, goal, "no time, no change")
	near(sameWet, M.EchoWet, "no time, no change to the echo")
end)

test("step: photo mode is clear at once, and the muffle eases back on leaving it", function()
	local hz, wet = Muffle.step(R, M.CutoffHz[TOP], M.EchoWet, TOP, false, true, 1 / 60)
	eq(hz, CLEAR, "clear in photo mode")
	eq(wet, 0, "no echo in photo mode")
	hz, wet = Muffle.step(R, hz, wet, TOP, false, false, 1 / 60)
	assert(hz < CLEAR and hz > M.CutoffHz[TOP], "eases back, not at once")
	assert(wet > 0 and wet < M.EchoWet, "the echo eases back")
end)

test("step: a bad current value reads as clear", function()
	local hz = Muffle.step(R, 0 / 0, 0 / 0, 0, false, false, 1)
	eq(hz, CLEAR, "a NaN cutoff")
	hz = Muffle.step(R, -5, 0, 0, false, false, 1)
	eq(hz, CLEAR, "a negative cutoff")
end)

test("breathe: Breathe of the depth either way with the sway, more muffled as it swells; off when clear", function()
	local base = M.CutoffHz[TOP]
	local depth = octaves(base)
	near(octaves(Muffle.breathe(R, base, 1, false)), depth * (1 + M.Breathe), "swelled: deeper")
	near(octaves(Muffle.breathe(R, base, -1, false)), depth * (1 - M.Breathe), "eased: shallower")
	eq(Muffle.breathe(R, base, 0, false), base, "at the middle of the sway: the level's cutoff")
	near(Muffle.breathe(R, base, 5, false), Muffle.breathe(R, base, 1, false), "the sway clamped to 1")
	eq(Muffle.breathe(R, base, 1, true), base, "off under REDUCE MOTION")
	eq(Muffle.breathe(R, CLEAR, 1, false), CLEAR, "nothing to breathe when clear")
	eq(Muffle.breathe(R, base, 0 / 0, false), base, "a NaN sway changes nothing")
	for i = 0, 11 do
		local t = i * FXR.Fx.SwayPeriod / 12
		local hz = Muffle.breathe(R, M.CutoffHz[2], Fx.swayPhase(FXR, t), false)
		assert(hz > 0 and hz <= CLEAR, "within (0, ClearHz] at " .. t)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tipsy muffle tests failed: " .. table.concat(failed, "; "))
end
