-- Offline tests for the zone playlists' transport state machine (the pure module studio/sound/PlaylistRules.luau, over
-- studio/sound/client/Transport.luau): what a track start, a pause, a resume, a seek and a list change do to a zone's
-- deck, and the next track's timing. Run from the repo root:
--     luau studio/sound/tests/playlistrules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The times, lengths
-- and keys are the tests' own.
local PlaylistRules = require("../PlaylistRules")
local Transport = require("../client/Transport")

local rules = PlaylistRules.new(Transport)
local Act = PlaylistRules.Act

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
local PRESS = 0.6

-- a deck playing `key` from `start`, paused at `paused` when given
local function deck(key, start, length, paused)
	return { now = key, start = start, length = length, paused = paused }
end

test("the module and its acts are frozen; each act is its own name", function()
	eq(table.isfrozen(PlaylistRules), true, "PlaylistRules frozen")
	eq(table.isfrozen(Act), true, "Act frozen")
	eq(table.isfrozen(rules), true, "rules frozen")
	for key, name in Act do
		eq(name, key, "Act." .. key)
	end
end)

test("a track plays at its own volume on the zone's own list, else at the built track's", function()
	local own = { "Built", "A", "B" }
	eq(rules.volumeKey(own, "A"), "A", "on the list")
	eq(rules.volumeKey(own, "Built"), "Built", "the built track")
	eq(rules.volumeKey(own, "Borrowed"), "Built", "off the list")
end)

test("only a start of the same track past its start carries on (a resume or a seek)", function()
	local d = deck("A", 1000, LENGTH, nil)
	eq(rules.resuming(d, "A", 40), true, "same track, 40 s in")
	eq(rules.resuming(d, "A", 0), false, "same track from its start")
	eq(rules.resuming(d, "B", 40), false, "another track")
	eq(rules.resuming(deck(nil, nil, nil, nil), "A", 40), false, "nothing playing")
end)

test("a new track at a timed start plays from where that start puts it now", function()
	local go = rules.play(LENGTH, 0, 2000, 2000.25)
	eq(go.start, 2000, "TrackStart is the timed start")
	eq(go.position, 0.25, "TimePosition the time since it")
	eq(go.nextStart, 2000 + LENGTH, "NextStart its natural end")
	local early = rules.play(LENGTH, 0, 2000, 1999)
	eq(early.position, 0, "never before the start")
end)

test("a resume or a seek starts that far before now", function()
	local go = rules.play(LENGTH, 90, nil, 5000)
	eq(go.start, 4910, "TrackStart")
	eq(go.position, 90, "TimePosition the offset")
	eq(go.nextStart, 4910 + LENGTH, "NextStart")
end)

test("the next track starts at the end while it loads in time, else one reach on, republished", function()
	local at, moved = rules.carry(1000, LENGTH, true, 1290, PRESS)
	eq(at, 1300, "loaded before the end")
	eq(moved, false, "no republish")
	at, moved = rules.carry(1000, LENGTH, true, 1300, PRESS)
	eq(at, 1300, "loaded on the end")
	eq(moved, false, "no republish on the end")
	at, moved = rules.carry(1000, LENGTH, true, 1305, PRESS)
	eq(at, 1305 + PRESS, "loaded late")
	eq(moved, true, "republished")
	at, moved = rules.carry(1000, LENGTH, false, 1305, PRESS)
	eq(at, 1305 + PRESS, "no next: the same time for the fall back")
	eq(moved, false, "nothing to republish without a next")
end)

test("a pause holds the place reached; a paused deck is left alone; nothing playing warns", function()
	local act, at = rules.pause(deck("A", 1000, LENGTH, nil), 1100)
	eq(act, Act.Hold, "playing")
	eq(at, 100, "PausedAt")
	act, at = rules.pause(deck("A", 1000, LENGTH, nil), 2000)
	eq(at, LENGTH, "within the track")
	act, at = rules.pause(deck("A", 1000, LENGTH, 50), 1100)
	eq(act, Act.None, "already paused")
	eq(at, nil, "no PausedAt")
	act = rules.pause(deck(nil, nil, nil, nil), 1100)
	eq(act, Act.Warn, "nothing playing")
	act = rules.pause(deck("A", 1000, nil, nil), 1100)
	eq(act, Act.Warn, "the built track looping (no length)")
end)

test("a resume plays on from PausedAt; nothing unless paused", function()
	local act, offset = rules.resume(deck("A", 1000, LENGTH, 75))
	eq(act, Act.Play, "paused")
	eq(offset, 75, "from PausedAt")
	act, offset = rules.resume(deck("A", 1000, LENGTH, nil))
	eq(act, Act.None, "playing")
	eq(offset, nil, "no offset")
end)

test("a seek moves a playing track, or the held place while paused, within the track", function()
	local act, offset = rules.seek(deck("A", 1000, LENGTH, nil), 120)
	eq(act, Act.Play, "playing")
	eq(offset, 120, "seconds in")
	act, offset = rules.seek(deck("A", 1000, LENGTH, nil), -15)
	eq(offset, LENGTH - 15, "from the end")
	act, offset = rules.seek(deck("A", 1000, LENGTH, nil), LENGTH + 50)
	eq(offset, LENGTH, "within the track")
	act, offset = rules.seek(deck("A", 1000, LENGTH, 30), 60)
	eq(act, Act.Hold, "paused")
	eq(offset, 60, "the held place")
	act = rules.seek(deck(nil, nil, nil, nil), 60)
	eq(act, Act.Warn, "nothing playing")
	act = rules.seek(deck("A", 1000, LENGTH, nil), "60")
	eq(act, Act.Warn, "no number")
end)

test("a list change carries the track playing on when it is on the new list, else the next starts", function()
	local playing = deck("A", 1000, LENGTH, nil)
	eq(rules.setList(playing, { "B", "A" }), Act.Carry, "on the new list")
	eq(rules.setList(playing, { "B", "C" }), Act.Advance, "off the new list")
	eq(rules.setList(deck("A", 1000, LENGTH, 40), { "A" }), Act.Advance, "paused")
	eq(rules.setList(deck(nil, nil, nil, nil), { "A" }), Act.Advance, "nothing playing")
	eq(rules.setList(deck("A", 1000, nil, nil), { "A" }), Act.Advance, "the built track looping")
	eq(rules.setList(playing, {}), Act.Warn, "an empty list")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
