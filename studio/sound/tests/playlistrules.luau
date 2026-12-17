-- Offline tests for the zone playlists' transport state machine (the pure module studio/sound/PlaylistRules.luau, over
-- studio/sound/client/Transport.luau): what a track start, a pause, a resume, a seek and a list change do to a zone's
-- deck, the next track's timing, and the hand-over to a player DJ's decks and back. Run from the repo root:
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

-- a deck handed to a player DJ's decks
local function handed(key, start, length, paused)
	local d = deck(key, start, length, paused)
	d.handed = true
	return d
end

test("a hand gives the decks the track on and its start; a paused one's start as a resume would set it", function()
	local act, key, start = rules.hand(deck("A", 1000, LENGTH, nil), 1100)
	eq(act, Act.Hold, "handed")
	eq(key, "A", "the track on")
	eq(start, 1000, "its TrackStart")
	act, key, start = rules.hand(deck("A", 1000, LENGTH, 40), 1100)
	eq(act, Act.Hold, "handed while paused")
	eq(key, "A", "the paused track")
	eq(start, 1060, "40 s in at 1100")
	act, key, start = rules.hand(deck(nil, nil, nil, nil), 1100)
	eq(act, Act.Warn, "not handed with nothing of the list on (a zone handed with no track stayed silent)")
	eq(key, nil, "no track")
	eq(start, nil, "no start")
	act, key, start = rules.hand(deck("A", 1000, nil, nil), 1100)
	eq(act, Act.Warn, "not handed while the built track loops (the hall stayed silent)")
	eq(key, nil, "the built track is no track to hand")
	eq(start, nil, "no start for it")
end)

test(
	"a hand while already handed (the decks left with a release pending) keeps the zone the decks', not Refuse or Warn (the taker was seated with no decks)",
	function()
		local act, key, start = rules.hand(handed("A", 1000, LENGTH, nil), 1100)
		eq(act, Act.Keep, "still handed")
		eq(key, nil, "no track handed twice: the decks hold their own")
		eq(start, nil, "no start handed twice")
		act = rules.hand(handed("A", 1000, LENGTH, 40), 1100)
		eq(act, Act.Keep, "still handed while paused")
	end
)

test("while handed the transport refuses: pause, resume, seek, and a skip or pick or staff verb", function()
	local d = handed("A", 1000, LENGTH, nil)
	eq(rules.refuses(d), true, "handed refuses")
	eq(rules.refuses(deck("A", 1000, LENGTH, nil)), false, "the house's own refuses nothing")
	eq((rules.pause(d, 1100)), Act.Refuse, "pause")
	eq((rules.resume(handed("A", 1000, LENGTH, 40))), Act.Refuse, "resume")
	eq((rules.seek(d, 60)), Act.Refuse, "seek")
end)

test("a list change while handed waits for the release; an empty one still warns", function()
	eq(rules.setList(handed("A", 1000, LENGTH, nil), { "A", "B" }), Act.Wait, "on the list: waits")
	eq(rules.setList(handed("A", 1000, LENGTH, nil), { "B" }), Act.Wait, "off the list: waits")
	eq(rules.setList(handed("A", 1000, LENGTH, nil), {}), Act.Warn, "empty")
end)

test("a release needs a handed zone and a finite end time", function()
	eq(rules.release(handed("A", 1000, LENGTH, nil), 1500), Act.Advance, "handed, a time")
	eq(rules.release(deck("A", 1000, LENGTH, nil), 1500), Act.Warn, "not handed")
	eq(rules.release(handed("A", 1000, LENGTH, nil), "1500"), Act.Warn, "no number")
	eq(rules.release(handed("A", 1000, LENGTH, nil), 0 / 0), Act.Warn, "NaN")
	eq(rules.release(handed("A", 1000, LENGTH, nil), math.huge), Act.Warn, "infinity")
	eq(rules.release(handed("A", 1000, LENGTH, nil), nil), Act.Warn, "nil")
end)

test("the house's next track starts the fade before the decks' end, or one reach on when that has passed", function()
	local FADE = 8
	eq(rules.releaseAt(1500, FADE, 1400, PRESS), 1492, "under the decks' last seconds")
	eq(rules.releaseAt(1500, FADE, 1492, PRESS), 1492, "loaded on the planned start")
	eq(rules.releaseAt(1500, FADE, 1495, PRESS), 1495 + PRESS, "loaded late: one reach on")
	eq(rules.releaseAt(1500, 0, 1400, PRESS), 1500, "no fade: at the end")
end)

test("event change replaces a handback draw at its original deadline, a retake cancels it", function()
	local pending: PlaylistRules.Pending = { endsAt = LENGTH, key = "normal" }
	local party = { "party" }
	eq(rules.redraw(pending, party), LENGTH, "excluded after loading")
	pending.key = nil
	eq(rules.redraw(pending, party), LENGTH, "loading under previous list")
	pending.key = party[1]
	eq(rules.redraw(pending, party), nil, "replacement still eligible")
	eq(rules.redraw(nil, { "normal" }), nil, "no release after retake")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
