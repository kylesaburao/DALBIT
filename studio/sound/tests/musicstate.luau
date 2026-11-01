-- Offline tests for the zone music's reader (studio/sound/client/MusicState.luau), its pure part: decode, what a
-- reader sees for a playlist player's attribute values (the ones DalbitSound.Playlists publishes), written into a
-- record it is handed or a new one. Run from the repo root:
--     luau studio/sound/tests/musicstate.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The times, lengths
-- and keys are the tests' own.
local MusicState = require("../client/MusicState")
local SoundNames = require("../client/SoundNames")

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

local LENGTH = 300

test("the transport's attributes are SoundNames', frozen", function()
	eq(table.isfrozen(MusicState), true, "MusicState frozen")
	eq(table.isfrozen(MusicState.Attrs), true, "Attrs frozen")
	local A = SoundNames.Attr
	local want = { A.Track, A.TrackStart, A.PausedAt, A.NextStart }
	eq(#MusicState.Attrs, #want, "four attributes")
	for i, name in want do
		eq(MusicState.Attrs[i], name, "Attrs[" .. i .. "]")
	end
end)

test("a playing track: seconds since its start, its next start, not paused", function()
	local m = MusicState.decode("A", 1000, nil, 1300, LENGTH, 1100)
	assert(m ~= nil, "a Music")
	eq(m.key, "A", "key")
	eq(m.start, 1000, "start")
	eq(m.seconds, 100, "seconds")
	eq(m.paused, false, "paused")
	eq(m.pausedAt, nil, "pausedAt")
	eq(m.nextStart, 1300, "nextStart")
	eq(m.length, LENGTH, "length")
	eq(m.now, 1100, "now")
end)

test("a paused track holds at PausedAt, with or without its start", function()
	local m = MusicState.decode("A", 1000, 42, nil, LENGTH, 5000)
	assert(m ~= nil, "a Music")
	eq(m.paused, true, "paused")
	eq(m.seconds, 42, "seconds held")
	eq(m.nextStart, nil, "no next start while paused")
	local bare = MusicState.decode("A", nil, 42, nil, LENGTH, 5000)
	assert(bare ~= nil, "a Music without a start")
	eq(bare.seconds, 42, "seconds held without a start")
end)

test("no track: nil; a track with neither start nor PausedAt has no seconds", function()
	eq(MusicState.decode(nil, 1000, nil, nil, LENGTH, 1100), nil, "no Track")
	eq(MusicState.decode(7, 1000, nil, nil, LENGTH, 1100), nil, "a Track that is no string")
	local m = MusicState.decode("A", nil, nil, nil, 0, 1100)
	assert(m ~= nil, "a Music")
	eq(m.seconds, nil, "no seconds")
	eq(m.start, nil, "no start")
end)

test("attribute values of the wrong type read as absent", function()
	local m = MusicState.decode("A", "1000", true, "1300", LENGTH, 1100)
	assert(m ~= nil, "a Music")
	eq(m.start, nil, "start")
	eq(m.pausedAt, nil, "pausedAt")
	eq(m.paused, false, "paused")
	eq(m.nextStart, nil, "nextStart")
	eq(m.seconds, nil, "seconds")
end)

test("a record handed in is written over and returned, every field", function()
	local into = MusicState.decode("A", 1000, 42, nil, LENGTH, 5000)
	assert(into ~= nil, "a Music")
	local m = MusicState.decode("B", 2000, nil, 2300, 200, 2010, into)
	eq(m, into, "the same record")
	eq(into.key, "B", "key")
	eq(into.start, 2000, "start")
	eq(into.pausedAt, nil, "pausedAt cleared")
	eq(into.paused, false, "paused cleared")
	eq(into.nextStart, 2300, "nextStart")
	eq(into.seconds, 10, "seconds")
	eq(into.length, 200, "length")
	eq(into.now, 2010, "now")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
