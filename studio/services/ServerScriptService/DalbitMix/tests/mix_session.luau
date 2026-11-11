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
local TARGET = MixRules.target(track, TIMING) :: number

type Log = { hype: number, bumps: { string }, rated: { string }, said: number }

local function make(withTrack: boolean)
	local log: Log = { hype = 0, bumps = {}, rated = {}, said = 0 }
	local session = MixSession.new({
		trackOf = function(_zone: string, _key: string): MixRules.MixTrack?
			return if withTrack then track else nil
		end,
		timing = TIMING,
		riserPad = RISER,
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

-- plays one track at `start`; perfect: its taps and drop are exact
local function playTrack(
	session: MixSession.Session<string>,
	who: string,
	start: number,
	perfect: boolean,
	mixed: boolean
)
	session.played(who, ZONE, "k", start, mixed)
	if perfect then
		local ok = session.report(who, { trackStart = start, offsetsMs = perfectOffsets() })
		check(ok, "the report is accepted")
		session.padFired(who, ZONE, RISER, start + MixRules.riserAt(TARGET, TIMING))
	end
end

test("a perfect set of four rates LEGENDARY and counts a great set", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks do
		playTrack(s, "a", i * 1000, true, true)
	end
	check(#log.rated == 0, "the last track is scored when the next begins")
	s.played("a", ZONE, "k", 9000, true)
	check(
		#log.rated == 1 and log.rated[1] == ZONE .. ":" .. MixNames.Rating.Legendary,
		"rated LEGENDARY: " .. table.concat(log.rated)
	)
	check(#log.bumps == 1 and log.bumps[1] == MixNames.Stat.GreatSets .. ":1", "greatSets +1")
	check(log.hype == MixConfig.Set.Tracks, "one HYPE per CLEAN drop")
end)

test("a set at GOOD is rated GOOD and does not count as great", function()
	local s, log = make(true)
	-- 2 perfect tracks = 6 points, 2 blank = 0: GOOD
	playTrack(s, "a", 1000, true, true)
	playTrack(s, "a", 2000, true, true)
	playTrack(s, "a", 3000, false, true)
	playTrack(s, "a", 4000, false, true)
	s.played("a", ZONE, "k", 5000, true)
	check(#log.rated == 1 and log.rated[1] == ZONE .. ":" .. MixNames.Rating.Good, "GOOD")
	check(#log.bumps == 0, "no stat for GOOD")
end)

test("a track that was not mixed scores 0", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks do
		playTrack(s, "a", i * 1000, true, false)
	end
	s.played("a", ZONE, "k", 9000, true)
	check(#log.rated == 0, "nothing rated")
end)

test("a track with no beat scores 0 and warns", function()
	local s, log = make(false)
	for i = 1, MixConfig.Set.Tracks do
		playTrack(s, "a", i * 1000, false, true)
	end
	s.played("a", ZONE, "k", 9000, true)
	check(#log.rated == 0 and log.said > 0, "unrated with a warning")
end)

test("a partial set at clock-out is not rated", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks - 1 do
		playTrack(s, "a", i * 1000, true, true)
	end
	s.clear("a")
	s.played("a", ZONE, "k", 9000, true)
	check(#log.rated == 0 and s.setOf("a") ~= nil and (s.setOf("a") :: MixSession.SetView).tracks == 0, "no set kept")
end)

test("a track from another zone starts a new set", function()
	local s, log = make(true)
	for i = 1, MixConfig.Set.Tracks - 1 do
		playTrack(s, "a", i * 1000, true, true)
	end
	s.played("a", OTHER, "k", 8000, true)
	local view = s.setOf("a") :: MixSession.SetView
	check(view.tracks == 0 and #log.rated == 0, "the first zone's tracks are dropped")
end)

test("a drop is CLEAN only inside its window; HYPE fires on CLEAN once", function()
	local s, log = make(true)
	s.played("a", ZONE, "k", 100, true)
	local at = 100 + MixRules.riserAt(TARGET, TIMING)
	s.padFired("a", ZONE, RISER, at + PERIOD) -- a beat late: MISSED
	check(log.hype == 0, "no HYPE on a miss")
	s.padFired("a", ZONE, RISER, at)
	s.padFired("a", ZONE, RISER, at)
	check(log.hype == 1, "HYPE once")
	s.padFired("a", ZONE, "Filter", at)
	s.padFired("a", OTHER, RISER, at)
	check(log.hype == 1, "another pad or zone does nothing")
end)

test("reports: one per track start, stale starts and bad shapes refused", function()
	local s = make(true)
	s.played("a", ZONE, "k", 100, true)
	local ok, why = s.report("a", { trackStart = 100, offsetsMs = { 0 } })
	check(ok, "first accepted")
	ok, why = s.report("a", { trackStart = 100, offsetsMs = { 0 } })
	check(not ok and why == MixNames.Reject.Duplicate, "second refused")
	s.played("a", ZONE, "k", 200, true)
	ok, why = s.report("a", { trackStart = 100, offsetsMs = {} })
	check(not ok and why == MixNames.Reject.Stale, "the earlier start is stale")
	ok, why = s.report("a", "x")
	check(not ok and why == MixNames.Reject.Shape, "shape")
	ok, why = s.report("a", { trackStart = 200, offsetsMs = { PERIOD * MixConfig.Report.MsPerSecond * 2 } })
	check(not ok and why == MixNames.Reject.OutOfRange, "out of range")
	ok, why = s.report("nobody", { trackStart = 1, offsetsMs = {} })
	check(not ok and why == MixNames.Reject.Stale, "no track")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("FAIL " .. table.concat(failed, ", "))
end
