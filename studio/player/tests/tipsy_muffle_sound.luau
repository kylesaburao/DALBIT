--!strict
-- Offline tests for Tipsy's muffle as the sound effects' settings (brief 37 answers 105 to 115: the pure module
-- studio/player/client/TipsyMuffleSound.luau). Run from the repo root:
--     luau studio/player/tests/tipsy_muffle_sound.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The cutoffs, slopes and
-- shares below are the tests' own (the shapes of Kit.Food.Tipsy.Muffle's values, not its numbers); the engine's limits
-- come from the module.
local Sound = require("../client/TipsyMuffleSound")

local ENGINE = Sound.ENGINE
local CLEAR = 20000
local SLOPE = 24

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

test("slope: read from a low-pass type's name; nil for any other", function()
	eq(Sound.slope("Lowpass12dB"), 12, "12 dB")
	eq(Sound.slope("Lowpass24dB"), 24, "24 dB")
	eq(Sound.slope("Lowpass48dB"), 48, "48 dB")
	eq(Sound.slope("Highpass24dB"), nil, "a high-pass")
	eq(Sound.slope("Peak"), nil, "no slope")
end)

test("wetDb: 20 log10 of the share; silent (nil) at 0, bad, or at the floor", function()
	eq(Sound.wetDb(1, ENGINE.MinDb), 0, "full is 0 dB")
	near(Sound.wetDb(0.25, ENGINE.MinDb) :: number, 20 * math.log10(0.25), "a quarter")
	eq(Sound.wetDb(2, ENGINE.MinDb), 0, "over 1 reads as 1")
	eq(Sound.wetDb(0, ENGINE.MinDb), nil, "none")
	eq(Sound.wetDb(-1, ENGINE.MinDb), nil, "negative")
	eq(Sound.wetDb(0 / 0, ENGINE.MinDb), nil, "NaN")
	eq(Sound.wetDb(10 ^ (ENGINE.MinDb / 20), ENGINE.MinDb), nil, "at the floor")
	local just = Sound.wetDb(10 ^ (ENGINE.MinDb / 20) * 2, ENGINE.MinDb)
	assert(just ~= nil and just > ENGINE.MinDb, "just over the floor is heard")
end)

test("bands: all 0 when clear or bad", function()
	for _, hz in { CLEAR, CLEAR * 2, 0, -5, 0 / 0, math.huge } do
		local low, mid, high = Sound.bands(hz, CLEAR, SLOPE, ENGINE)
		eq(low, 0, "low at " .. hz)
		eq(mid, 0, "mid at " .. hz)
		eq(high, 0, "high at " .. hz)
	end
end)

test("bands: each band falls by the slope at its frequency, 0 under the cutoff, floored at MinDb", function()
	local midHz = math.sqrt(ENGINE.LowTop * ENGINE.HighBottom)
	local highHz = math.sqrt(ENGINE.HighBottom * CLEAR)
	local cutoff = (midHz + highHz) / 2 -- between the mid and high bands' frequencies
	local low, mid, high = Sound.bands(cutoff, CLEAR, SLOPE, ENGINE)
	eq(low, 0, "low under the cutoff")
	eq(mid, 0, "mid under the cutoff")
	near(high, math.max(-SLOPE * math.log(highHz / cutoff, 2), ENGINE.MinDb), "high falls by the slope")
	assert(high < 0, "high is cut")
	cutoff = ENGINE.LowTop
	low, mid, high = Sound.bands(cutoff, CLEAR, SLOPE, ENGINE)
	eq(low, 0, "low at the cutoff")
	near(mid, -SLOPE * math.log(midHz / cutoff, 2), "mid falls by the slope")
	eq(high, ENGINE.MinDb, "high floored")
end)

test("bands: a lower cutoff never raises a band; a steeper slope cuts more", function()
	local lastLow, lastMid, lastHigh = 0, 0, 0
	local hz = CLEAR
	while hz > ENGINE.LowTop / 4 do
		local low, mid, high = Sound.bands(hz, CLEAR, SLOPE, ENGINE)
		assert(low <= lastLow and mid <= lastMid and high <= lastHigh, "monotone at " .. hz)
		lastLow, lastMid, lastHigh = low, mid, high
		hz /= 1.5
	end
	local _, mid12 = Sound.bands(ENGINE.LowTop, CLEAR, 12, ENGINE)
	local _, mid48 = Sound.bands(ENGINE.LowTop, CLEAR, 48, ENGINE)
	assert(mid48 < mid12, "48 dB cuts more than 12 dB")
end)

test("nearClear: within eps octaves of clear and eps of wet; bad values read as clear", function()
	local eps = 1e-4
	assert(Sound.nearClear(CLEAR, CLEAR, 0, eps), "clear")
	assert(Sound.nearClear(CLEAR, CLEAR / 2 ^ (eps / 2), eps / 2, eps), "just under eps")
	assert(not Sound.nearClear(CLEAR, CLEAR / 2 ^ (eps * 2), 0, eps), "the cutoff too low")
	assert(not Sound.nearClear(CLEAR, CLEAR, eps * 2, eps), "the echo still heard")
	assert(Sound.nearClear(CLEAR, 0 / 0, 0 / 0, eps), "NaN reads as clear")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tipsy muffle sound tests failed: " .. table.concat(failed, "; "))
end
