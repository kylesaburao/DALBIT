--!strict
-- Offline tests for MixBeat over a stand-in club. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_beat.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local MixBeat = require("../MixBeat")
local MixRules = require("../../../ReplicatedStorage/DalbitMix/MixRules")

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

type Fake = { bpm: number }

local function club(asked: { string })
	local known: { [string]: Fake } = { a = { bpm = 120 } }
	local lengths: { [string]: number } = { a = 180 }
	return {
		track = function(key: string): Fake?
			table.insert(asked, key)
			return known[key]
		end,
		bpm = function(t: Fake): number
			return t.bpm
		end,
		beats = function(t: Fake, s: number): number?
			return s * t.bpm / 60
		end,
		timeAt = function(t: Fake, b: number): number?
			return b * 60 / t.bpm
		end,
		phrases = function(_t: Fake): { number }
			return { 0, 16 }
		end,
		lengthOf = function(key: string): number?
			return lengths[key]
		end,
	}
end

test("a known key gives its beat, built once", function()
	local asked: { string } = {}
	local beat = MixBeat.new(club(asked))
	local t = beat.trackOf("a")
	check(t ~= nil, "a track")
	local track = t :: MixRules.MixTrack
	check(track.bpm == 120 and track.length == 180 and #track.phrases == 2, "its values")
	check(track.beatsAt(1) == 2 and track.timeAt(2) == 1, "its grid")
	check(beat.trackOf("a") == t and #asked == 1, "kept")
end)

test("an unknown key gives nil and is asked again", function()
	local asked: { string } = {}
	local beat = MixBeat.new(club(asked))
	local first = beat.trackOf("z")
	local second = beat.trackOf("z")
	check(first == nil and second == nil and #asked == 2, "nil, asked each time")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("FAIL " .. table.concat(failed, ", "))
end
