--!strict
-- TrackCodec: decodes the compact strings of the generated track analyses (Show/TrackData.luau, written by
-- docs/detail-notes/show-control/tools/track_analysis.py) once, at require time. A curve's values and a track's beat
-- knots as Luau number literals would make TrackData several hundred kilobytes and too complex for the type checker,
-- so the generator writes each as a string of base-64 digits in ALPHABET (a digit's value is its position, from 0),
-- and these functions turn them back into arrays. The generator reads ALPHABET, LEVEL_DIGITS, TIME_DIGITS and
-- TIME_UNIT from this file, so the two sides share one definition. Pure Luau: no Roblox API, no Kit.
--
--   TrackCodec.decodeLevels(encoded: string) -> { number }
--       one value per LEVEL_DIGITS digits, each digits / LEVEL_TOP, so in [0, 1]
--   TrackCodec.decodeTimes(first: number, encoded: string) -> { number }
--       strictly increasing times: first, then first plus the running sum of the deltas, one per TIME_DIGITS digits,
--       each a whole number of TIME_UNIT seconds and at least one (the running sum is a whole number, so the times
--       carry no accumulated rounding)
--   TrackCodec.steps(first: number, step: number, last: number) -> { number }
--       first, first + step, ... up to and including last (empty when first > last)
-- Each errors, naming the module, on a digit outside ALPHABET, a length that isn't a whole number of values, a zero
-- delta or a step that isn't positive: the strings are generated, so a bad one is a generator fault to fix, never
-- data to skip.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.TrackCodec. Mirror of studio/club/client/Show/TrackCodec.luau.

local MODULE = "TrackCodec"

-- the digits, in value order: URL-safe base 64, which needs no escape in a Luau string
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local BASE = 64
-- a level is one digit: 64 steps over [0, 1], each under half a decibel of the analysis' energy scale
local LEVEL_DIGITS = 1
-- a beat delta is three digits of TIME_UNIT: up to 64^3 - 1 units, about 2.6 s, past the slowest beat's interval
local TIME_DIGITS = 3
local TIME_UNIT = 1e-5

-- the largest value LEVEL_DIGITS digits hold, which decodes to 1
local LEVEL_TOP = BASE ^ LEVEL_DIGITS - 1

-- each digit's byte to its value, built once
local DIGIT: { [number]: number } = {}
for i = 1, #ALPHABET do
	DIGIT[string.byte(ALPHABET, i)] = i - 1
end

local TrackCodec = {}

local function number(encoded: string, at: number, digits: number): number
	local value = 0
	for i = at, at + digits - 1 do
		local d = DIGIT[string.byte(encoded, i)]
		if d == nil then
			error(string.format("%s: digit %q at %d is not in the alphabet", MODULE, string.sub(encoded, i, i), i))
		end
		value = value * BASE + d
	end
	return value
end

local function count(encoded: string, digits: number): number
	if #encoded % digits ~= 0 then
		error(string.format("%s: length %d is not a whole number of %d-digit values", MODULE, #encoded, digits))
	end
	return #encoded // digits
end

function TrackCodec.decodeLevels(encoded: string): { number }
	local n = count(encoded, LEVEL_DIGITS)
	local out = table.create(n)
	for i = 1, n do
		out[i] = number(encoded, (i - 1) * LEVEL_DIGITS + 1, LEVEL_DIGITS) / LEVEL_TOP
	end
	return out
end

function TrackCodec.decodeTimes(first: number, encoded: string): { number }
	local n = count(encoded, TIME_DIGITS)
	local out = table.create(n + 1)
	out[1] = first
	local units = 0
	for i = 1, n do
		local delta = number(encoded, (i - 1) * TIME_DIGITS + 1, TIME_DIGITS)
		if delta < 1 then
			error(string.format("%s: delta %d is zero, so the times don't strictly increase", MODULE, i))
		end
		units += delta
		out[i + 1] = first + units * TIME_UNIT
	end
	return out
end

function TrackCodec.steps(first: number, step: number, last: number): { number }
	if not (step > 0) then
		error(string.format("%s: step %s is not positive", MODULE, tostring(step)))
	end
	local out = {}
	local value = first
	while value <= last do
		table.insert(out, value)
		value += step
	end
	return out
end

return table.freeze(TrackCodec)
