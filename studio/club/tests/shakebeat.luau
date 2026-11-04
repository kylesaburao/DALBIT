--!strict
-- Offline tests for the camera shake's beat on the show's grid (ShakeMath.gridBeat, studio/club/client/ShakeMath.luau):
-- 1 on a grid beat, the e-fold fall over the decay, nothing before a beat or on a non-finite time, and the same curve
-- as ClubRig's Beat envelope (1 on an onset, times exp(-dt / BeatDecay) each frame) stepped frame by frame. Run from
-- the repo root:
--     luau studio/club/tests/shakebeat.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The decay, frame
-- step and beat period are the tests' own, so the expectations don't move when Kit is tuned.
local ShakeMath = require("../client/ShakeMath")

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

local CLOSE = 1e-9 -- float rounding
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > CLOSE then
		error(string.format("%s: expected %.9f, got %.9f", what, expected, actual), 2)
	end
end

local DECAY = 0.2 -- the tests' own BeatDecay, seconds
local FRAME = 1 / 60 -- a frame's dt, seconds
local PERIOD = 0.5 -- a beat's length on the tests' grid, seconds (120 BPM)

test("gridBeat is 1 on a grid beat", function()
	near(ShakeMath.gridBeat(0, DECAY), 1, "on the beat")
end)

test("gridBeat falls by e every decay seconds", function()
	near(ShakeMath.gridBeat(DECAY, DECAY), math.exp(-1), "one decay on")
	near(ShakeMath.gridBeat(2 * DECAY, DECAY), math.exp(-2), "two decays on")
end)

test("gridBeat falls steadily between beats", function()
	local last = ShakeMath.gridBeat(0, DECAY)
	for i = 1, math.floor(PERIOD / FRAME) do
		local now = ShakeMath.gridBeat(i * FRAME, DECAY)
		assert(now < last, "frame " .. i .. " not below the one before")
		last = now
	end
end)

test("gridBeat is 0 before a beat and on a non-finite time", function()
	near(ShakeMath.gridBeat(-FRAME, DECAY), 0, "before the beat")
	near(ShakeMath.gridBeat(0 / 0, DECAY), 0, "NaN")
	near(ShakeMath.gridBeat(math.huge, DECAY), 0, "infinitely long after")
end)

test("gridBeat matches ClubRig's Beat envelope stepped each frame", function()
	-- ClubRig's envelope: 1 on an onset, then times exp(-dt / BeatDecay) each frame
	local env = 1
	for i = 1, math.floor(PERIOD / FRAME) do
		env *= math.exp(-FRAME / DECAY)
		near(ShakeMath.gridBeat(i * FRAME, DECAY), env, "frame " .. i)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("shakebeat: " .. table.concat(failed, ", "))
end
