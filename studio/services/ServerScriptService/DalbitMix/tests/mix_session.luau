--!strict
-- Offline tests for MixSession (a DJ's track and set state over MixRules) with stand-in deps. Tracks are synthetic grids
-- at 120 bpm; every window and count comes from MixConfig. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_session.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixRules = require("../../../ReplicatedStorage/DalbitMix/MixRules")
local MixSession = require("../MixSession")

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

local BPM = 120
local PERIOD = MixRules.period(BPM)
local TIMING: MixRules.Timing = { nextLead = 8, padSeconds = 4, barBeats = 4 }
local ZONE, OTHER = "Eclipse", "Dj"
local RISER = MixNames.Pad.Riser
local PHRASE = 32 * PERIOD
local LENGTH = 200

local track: MixRules.MixTrack = {
	bpm = BPM,
	length = LENGTH,
	phrases = (function(): { number }
		local out = {}
		for i = 0, 10 do
			table.insert(out, i * PHRASE)
		end
		return out
	end)(),
	beatsAt = function(s: number): number?
		return s / PERIOD
	end,
	timeAt = function(b: number): number?
		return b * PERIOD
	end,
}

type Log = { hype: number, bumps: { string }, rated: { string }, said: number }

-- a manual clock and scheduler: flush runs every fn later() was given
local now = 0
local tasks: { () -> () } = {}

local function flush()
	local run = tasks
	tasks = {}
	for _, fn in run do
		fn()
	end
end

local function make(withTrack: boolean)
	now = 0
	tasks = {}
	local log: Log = { hype = 0, bumps = {}, rated = {}, said = 0 }
	local session = MixSession.new({
		trackOf = function(_zone: string, _key: string): MixRules.MixTrack?
			return if withTrack then track else nil
		end,
		timing = TIMING,
		riserPad = RISER,
		now = function(): number
			return now
		end,
		later = function(_seconds: number, fn: () -> ())
			table.insert(tasks, fn)
		end,
		hype = function(_p: string): boolean
			log.hype += 1
			return true
		end,
		bump = function(_p: string, stat: string, delta: number): boolean
			table.insert(log.bumps, stat .. ":" .. delta)
			return true
		end,
		rated = function(_p: string, zone: string, rating: string)
			table.insert(log.rated, zone .. ":" .. rating)
		end,
		say = function()
			log.said += 1
		end,
	})
	return session, log
end

local function perfectOffsets(): { number }
	local out = {}
	for _ = 1, MixConfig.Tap.RowTaps do
		table.insert(out, 0)
	end
	return out
end

-- plays one track at `start`; perfect: its taps and drop are exact (the press and the report arrive together)
local function playTrack(
	session: MixSession.Session<string>,
	who: string,
	start: number,
	perfect: boolean,
	mixed: boolean
)
	session.played(who, ZONE, "k", start, mixed)
	if perfect then
		session.padFired(who, ZONE, RISER, now)
		local ok = session.report(who, { trackStart = start, offsetsMs = perfectOffsets(), dropMs = 0 })
		check(ok, "the report is accepted")
	end
end

test("a perfect set of four rates LEGENDARY and counts a great set", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks do
		playTrack(s, "a", i * 1000, true, true)
	end
	check(#log.rated == 0, "the last track is scored when the next begins")
	s.played("a", ZONE, "k", 9000, true)
	flush()
	check(
		#log.rated == 1 and log.rated[1] == ZONE .. ":" .. MixNames.Rating.Legendary,
		"rated LEGENDARY: " .. table.concat(log.rated)
	)
	check(#log.bumps == 1 and log.bumps[1] == MixNames.Stat.GreatSets .. ":1", "greatSets +1")
	check(log.hype == MixConfig.Set.Tracks, "one HYPE per CLEAN drop")
end)

test("a set at GOOD is rated GOOD and does not count as great", function()
	local s, log = make(true)
	playTrack(s, "a", 1000, true, true)
	playTrack(s, "a", 2000, true, true)
	playTrack(s, "a", 3000, false, true)
	playTrack(s, "a", 4000, false, true)
	s.played("a", ZONE, "k", 5000, true)
	flush()
	check(#log.rated == 1 and log.rated[1] == ZONE .. ":" .. MixNames.Rating.Good, "GOOD")
	check(#log.bumps == 0, "no stat for GOOD")
end)

test("a track that was not mixed scores 0", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks do
		playTrack(s, "a", i * 1000, true, false)
	end
	s.played("a", ZONE, "k", 9000, true)
	flush()
	check(#log.rated == 0, "nothing rated")
end)

test("a track with no beat scores 0 and warns", function()
	local s, log = make(false)
	for i = 1, MixConfig.Set.Tracks do
		playTrack(s, "a", i * 1000, false, true)
	end
	s.played("a", ZONE, "k", 9000, true)
	flush()
	check(#log.rated == 0 and log.said > 0, "unrated with a warning")
end)

test("a partial set at stop is not rated", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks - 1 do
		playTrack(s, "a", i * 1000, true, true)
	end
	s.clear("a")
	s.played("a", ZONE, "k", 9000, true)
	flush()
	local view = s.setOf("a") :: MixSession.SetView
	check(#log.rated == 0 and view.tracks == 0, "no set kept")
end)

test("a track from another zone starts a new set", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks - 1 do
		playTrack(s, "a", i * 1000, true, true)
	end
	s.played("a", OTHER, "k", 8000, true)
	flush()
	local view = s.setOf("a") :: MixSession.SetView
	check(view.tracks == 0 and #log.rated == 0, "the first zone's tracks are dropped")
end)

test("the drop is graded from dropMs; CLEAN calls HYPE once; the press may come after the report", function()
	local s, log = make(true)
	s.played("a", ZONE, "k", 100, true)
	local missMs = PERIOD * MixConfig.Report.MsPerSecond -- a beat off: MISSED
	check(s.report("a", { trackStart = 100, offsetsMs = {}, dropMs = missMs }), "accepted")
	s.padFired("a", ZONE, RISER, now)
	check(log.hype == 0, "no HYPE on a miss")
	s.played("a", ZONE, "k", 200, true)
	check(s.report("a", { trackStart = 200, offsetsMs = {}, dropMs = 0 }), "report first")
	check(log.hype == 0, "no press yet: not graded")
	s.padFired("a", ZONE, RISER, now)
	s.padFired("a", ZONE, RISER, now)
	check(log.hype == 1, "HYPE once, on the press that backs it")
	s.padFired("a", ZONE, "Filter", now)
	s.padFired("a", OTHER, RISER, now)
	check(log.hype == 1, "another pad or zone does nothing")
end)

test("a drop with no riser press near the report is not graded", function()
	local s, log = make(true)
	s.played("a", ZONE, "k", 100, true)
	s.padFired("a", ZONE, RISER, now)
	now += MixConfig.Report.PressWindow + 1
	check(s.report("a", { trackStart = 100, offsetsMs = {}, dropMs = 0 }), "the report is accepted")
	check(log.hype == 0 and log.said > 0, "no HYPE, warned")
end)

test("a track with no report at all scores 0 once its report time is up", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks - 1 do
		playTrack(s, "a", i * 1000, true, true)
	end
	s.played("a", ZONE, "k", 4000, true)
	s.played("a", ZONE, "k", 5000, true)
	flush()
	check(#log.rated == 1 and log.rated[1] == ZONE .. ":" .. MixNames.Rating.Great, "9 points from three: GREAT")
end)

test("a late report for the track just ended is accepted before it is scored", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks - 1 do
		playTrack(s, "a", i * 1000, true, true)
	end
	s.played("a", ZONE, "k", 4000, true)
	s.padFired("a", ZONE, RISER, now)
	s.played("a", ZONE, "k", 5000, true)
	check(s.report("a", { trackStart = 4000, offsetsMs = perfectOffsets() }), "the earlier start is still open")
	check(#log.rated == 1, "scored on its report: 3 x 3 + 1 = 10, GREAT")
	check(not s.report("a", { trackStart = 4000, offsetsMs = {} }), "and then closed")
end)

test("reports: one per track start, stale starts and bad shapes refused", function()
	local s = make(true)
	s.played("a", ZONE, "k", 100, true)
	local ok, why = s.report("a", { trackStart = 100, offsetsMs = { 0 } })
	check(ok, "first accepted")
	ok, why = s.report("a", { trackStart = 100, offsetsMs = { 0 } })
	check(not ok and why == MixNames.Reject.Duplicate, "second refused")
	s.played("a", ZONE, "k", 200, true)
	s.played("a", ZONE, "k", 300, true)
	ok, why = s.report("a", { trackStart = 100, offsetsMs = {} })
	check(not ok and why == MixNames.Reject.Stale, "an older start is stale")
	ok, why = s.report("a", "x")
	check(not ok and why == MixNames.Reject.Shape, "shape")
	ok, why = s.report("a", { trackStart = 300, offsetsMs = { PERIOD * MixConfig.Report.MsPerSecond * 2 } })
	check(not ok and why == MixNames.Reject.OutOfRange, "out of range")
	ok, why = s.report("a", { trackStart = 300, offsetsMs = {}, dropMs = "x" })
	check(not ok and why == MixNames.Reject.Shape, "a bad dropMs")
	ok, why = s.report("nobody", { trackStart = 1, offsetsMs = {} })
	check(not ok and why == MixNames.Reject.Stale, "no track")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("FAIL " .. table.concat(failed, ", "))
end
