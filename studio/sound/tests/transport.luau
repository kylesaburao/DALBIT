-- Offline tests for the playlist music's transport (the pure module studio/sound/client/Transport.luau): the staff's
-- pause and resume on the server clock, what each client does to its copy (MusicSync), and its hold through a player
-- DJ's hand-over. Run from the repo root:
--     luau studio/sound/tests/transport.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The times, lengths
-- and tolerance are the tests' own.
local MusicBinding = require("../client/MusicBinding")
local Transport = require("../client/Transport")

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

local TOLERANCE = 0.5
local LENGTH = 300

-- a client's state: a ready copy at `position`, playing or not, of a track started at `start` (paused at pausedAt)
local function state(start, pausedAt, now, position, playing)
	return {
		start = start,
		pausedAt = pausedAt,
		now = now,
		ready = true,
		length = LENGTH,
		position = position,
		playing = playing,
		tolerance = TOLERANCE,
	}
end

test("a pause holds the place reached, within the track", function()
	eq(Transport.pause(1000, 1100, LENGTH), 100, "mid-track")
	eq(Transport.pause(1000, 999, LENGTH), 0, "before the start")
	eq(Transport.pause(1000, 1400, LENGTH), LENGTH, "past the end")
end)

test("a resume carries on from where it stopped, however long the pause", function()
	local pausedAt = Transport.pause(1000, 1100, LENGTH)
	local start = Transport.resume(pausedAt, 5000)
	eq(Transport.at(start, nil, 5000), 100, "at the resume")
	eq(Transport.at(start, nil, 5010), 110, "ten seconds on")
	eq(Transport.at(start, pausedAt, 5010), 100, "held while paused")
end)

test("the next track loads lead before the end, from the resumed start", function()
	eq(Transport.loadAt(1000, LENGTH, 20, 1000), 280, "a new track")
	local start = Transport.resume(100, 5000)
	eq(Transport.loadAt(start, LENGTH, 20, 5000), 180, "resumed at 100")
	eq(Transport.loadAt(start, LENGTH, 20, 5290), 0, "past the lead: at once")
end)

test("a playing copy follows the clock: start inside the track, seek past tolerance", function()
	local stop, play, seek = Transport.client(state(1000, nil, 1100, 0, false))
	eq(stop, false, "stop")
	eq(play, true, "play")
	eq(seek, 100, "seek")
	stop, play, seek = Transport.client(state(1000, nil, 1100, 99.8, true))
	eq(play, false, "already playing")
	eq(seek, nil, "within tolerance")
	stop, play, seek = Transport.client(state(1000, nil, 1400, 0, false))
	eq(play, false, "past the end: not started again")
	eq(seek, nil, "past the end: no seek")
	stop, play = Transport.client(state(1000, nil, 990, 0, false))
	eq(play, false, "before the start")
end)

test("a paused copy is stopped and held at PausedAt", function()
	local stop, play, seek = Transport.client(state(1000, 100, 1500, 100.3, true))
	eq(stop, true, "stopped")
	eq(play, false, "not started")
	eq(seek, nil, "within tolerance: where it stands")
	stop, play, seek = Transport.client(state(1000, 100, 1500, 0, false))
	eq(stop, false, "already stopped")
	eq(play, false, "never started while paused, past the track's end on the old start")
	eq(seek, 100, "a copy that lost its place goes back to PausedAt")
end)

test("after a resume every copy plays in step from PausedAt", function()
	local start = Transport.resume(100, 5000)
	local _, play, seek = Transport.client(state(start, nil, 5000.1, 100, false))
	eq(play, true, "started")
	eq(seek, nil, "held copy within tolerance")
	_, play, seek = Transport.client(state(start, nil, 5000.1, 0, false))
	eq(seek and math.abs(seek - 100.1) < 1e-9, true, "a copy reset by its stop seeks to the shared place")
end)

test("nothing before the copy loads or the start is known", function()
	local s = state(1000, nil, 1100, 0, false)
	s.ready = false
	local stop, play, seek = Transport.client(s)
	eq(stop or play or seek ~= nil, false, "not ready")
	stop, play, seek = Transport.client(state(nil, nil, 1100, 0, false))
	eq(stop or play or seek ~= nil, false, "no start")
end)

local PRESS_LEAD = 0.6 -- the tests' reach (Kit.Sound.Sync.PressLead's shape)

test("NextStart: a natural end is the start plus the length; a skip or pick, one reach on", function()
	eq(Transport.nextStart(1000, LENGTH), 1300, "a natural end")
	eq(Transport.pressAt(1100, PRESS_LEAD), 1100.6, "a skip loaded at 1100")
	-- a resume publishes the end from the new start
	local start = Transport.resume(100, 5000)
	eq(Transport.nextStart(start, LENGTH), 5200, "resumed at 100")
end)

test("the next track starts at the planned end, or one reach on when it loaded late", function()
	eq(Transport.nextAt(1300, 1280, PRESS_LEAD), 1300, "loaded in the lead")
	eq(Transport.nextAt(1300, 1300, PRESS_LEAD), 1300, "loaded on the end")
	eq(Transport.nextAt(1300, 1302, PRESS_LEAD), 1302.6, "loaded past the end: one reach on")
end)

test("a track started at a planned time plays from the time since it, and the clients agree", function()
	eq(Transport.offset(1000.6, 1000.6), 0, "on time")
	eq(Transport.offset(1000.5, 1000.75), 0.25, "a quarter second late")
	eq(Transport.offset(1000.6, 1000.5), 0, "never before its start")
	-- a client seeks to the same place from TrackStart
	local stop, play, seek = Transport.client(state(1000.6, nil, 1001.6, 0, false))
	eq(stop, false, "stop")
	eq(play, true, "play")
	eq(seek, 1, "seek a second in")
end)

test("a seek: seconds in, or from the end when negative, within the track; the start that far before now", function()
	eq(Transport.seek(4.9, LENGTH), 4.9, "into the track")
	eq(Transport.seek(-15, LENGTH), LENGTH - 15, "15 s before the end")
	eq(Transport.seek(LENGTH + 10, LENGTH), LENGTH, "past the end: the end")
	eq(Transport.seek(-(LENGTH + 10), LENGTH), 0, "before the start: the start")
	local now = 5000
	local start = Transport.resume(Transport.seek(-15, LENGTH), now)
	eq(start, now - (LENGTH - 15), "TrackStart")
	eq(Transport.nextStart(start, LENGTH), now + 15, "NextStart 15 s on")
	eq(Transport.loadAt(start, LENGTH, 10, now), 5, "the next track's load, lead before the new end")
	eq(Transport.offset(start, now), LENGTH - 15, "the server player's TimePosition")
	-- a client on the old start seeks to the new place
	local _, _, seek = Transport.client(state(start, nil, now, 120, true))
	eq(seek, LENGTH - 15, "the client re-seeks")
end)

test("a handed zone's copy holds on its marked track until the release's new start or asset arrives", function()
	local old = { start = 1000, asset = "rbxassetid://1" }
	local hold, mark = Transport.held(0, nil, old)
	assert(hold, "handed: held")
	assert(mark == old, "the track it had, marked")
	hold, mark = Transport.held(0, mark, { start = 1000, asset = "rbxassetid://1" })
	assert(hold and mark == old, "still handed: the first mark kept")
	hold, mark = Transport.held(nil, old, { start = 1000, asset = "rbxassetid://1" })
	assert(hold and mark == old, "the mark cleared first: the old track is never restarted")
	hold, mark = Transport.held(nil, old, { start = 1500, asset = "rbxassetid://1" })
	assert(not hold and mark == nil, "a new start: let go")
	hold, mark = Transport.held(nil, old, { start = 1000, asset = "rbxassetid://2" })
	assert(not hold and mark == nil, "a new asset (the built track looping): let go")
	hold, mark = Transport.held(nil, nil, old)
	assert(not hold and mark == nil, "never handed: nothing held")
	hold, mark = Transport.held(0, nil, { start = nil, asset = "" })
	assert(hold and mark ~= nil and mark.start == nil, "handed before any start: held")
end)

test("join during preload, change, promotion, cancellation and stream out own one silent player", function()
	local nextAsset: string? = "next"
	local current, live, count = "house", "", 0
	local refresh, clear = Transport.preload(function()
		return nextAsset, current
	end, function(asset)
		eq(live, "", "overlapping players")
		live, count = asset, count + 1
		return function()
			eq(live, asset, "double destruction")
			live = ""
		end
	end)
	eq(live, nextAsset, "initial preload")
	refresh()
	eq(count, 1, "unchanged")
	nextAsset = "other"
	refresh()
	eq(live, nextAsset, "changed")
	current = "other"
	refresh()
	eq(live, "", "current track")
	nextAsset = nil
	refresh()
	eq(count, 2, "cleared")
	nextAsset = "last"
	refresh()
	clear()
	clear()
	eq(live, "", "stream out")
end)

test("the house stops at the listener anchor or immediately for its DJ", function()
	eq(Transport.handDelay(100, 99, false), 1, "listener")
	eq(Transport.handDelay(100, 100, false), 0, "anchor")
	eq(Transport.handDelay(100, 99, true), 0, "DJ")
	eq(Transport.handDelay(nil, 101, false), nil, "released")
end)

test("pending hand after clock rollback is distinct from hand-back", function()
	local old = { start = 10, asset = "old" }
	local held, mark = Transport.held(0, nil, old)
	eq(held, true, "taken")
	eq(Transport.held(nil, mark, old), true, "release waits for fresh start")
	eq(Transport.held(1, mark, old), false, "lead needs house")
	eq(Transport.handDelay(math.huge, 10, true), nil, "invalid stamp")
end)

test("replacement invalidates old SoundSync callbacks before releasing their watches", function()
	local active, cleaned = 0, 0
	local function attach(value, current)
		active += 1
		eq(active, 1, "duplicate watches")
		return function()
			eq(current(), false, "stale callback")
			active -= 1
			cleaned += value
		end
	end
	local set = MusicBinding.slot(attach)
	set(1)
	set(1)
	set(2)
	set(nil)
	set(nil)
	eq(active, 0, "remaining watches")
	eq(cleaned, 3, "one cleanup per identity")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
