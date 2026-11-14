-- Offline tests for a club or stadium body's published animation record (studio/club/DanceRecord.luau): placed back by
-- NpcAnimPlace, a record gives the position the server's timing set, on the Music clock at a deck's speed and on the
-- Server clock alike; the lag is the ripple behind the beat; notBefore moves the begin on by whole loops; a rate of 0
-- starts at now; the record encodes. Run from the repo root:
--     luau studio/club/tests/dancerecord.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below are
-- the tests' own.
local DanceRecord = require("../DanceRecord")
local NpcAnimNames = require("../../npc/NpcAnimNames")
local NpcAnimPlace = require("../../npc/NpcAnimPlace")
local NpcAnimRecord = require("../../npc/NpcAnimRecord")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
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

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local MUSIC, SERVER = NpcAnimNames.Clock.Music, NpcAnimNames.Clock.Server
local ID = 102599872092043
local LENGTH = 4 -- the track's authored seconds
local SONG = 312.5 -- seconds into the song now
local STAMP = 1763112345.678901 -- a server time's magnitude

local function spec(): DanceRecord.Spec
	return {
		id = ID,
		name = "Shuffle",
		track = "Neon",
		clock = MUSIC,
		now = SONG,
		position = 1.5,
		rate = 1.25,
		looped = true,
		priority = NpcAnimNames.Priority.Action,
		fade = 0.3,
	}
end

test("DanceRecord: on the Music clock the record places the track where the server set it, and on", function()
	local r = DanceRecord.make(spec())
	eq(r.clock, MUSIC, "clock")
	eq(r.track, "Neon", "track")
	eq(r.name, "Shuffle", "name")
	near(NpcAnimPlace.at(r, SONG, LENGTH), 1.5, "now")
	near(NpcAnimPlace.at(r, SONG + 1, LENGTH), (1.5 + 1.25) % LENGTH, "a second on")
	eq(r.lag, nil, "no lag")
end)

test("DanceRecord: at a deck's speed the rate and lag are per song second, the real playback unchanged", function()
	local s = spec()
	s.speed = 1.08
	s.lag = 0.05
	local r = DanceRecord.make(s)
	near(r.rate, 1.25 / 1.08, "rate per song second")
	near(r.lag :: number, 0.05 * 1.08, "lag in song seconds")
	near(NpcAnimPlace.at(r, SONG, LENGTH), 1.5, "now")
	-- one real second on, the song is 1.08 seconds on and the track 1.25 seconds on
	near(NpcAnimPlace.at(r, SONG + 1.08, LENGTH), (1.5 + 1.25) % LENGTH, "a real second on")
end)

test("DanceRecord: the lag is the ripple: the start is the begin less the lag", function()
	local s = spec()
	s.lag = 0.12
	local r = DanceRecord.make(s)
	near(NpcAnimPlace.begins(r) - r.start, 0.12, "begins adds the lag back")
	near(NpcAnimPlace.at(r, SONG, LENGTH), 1.5, "now")
end)

test("DanceRecord: notBefore moves the begin on by whole loops, so it starts there on the same beat", function()
	local s = spec()
	s.position = 0.5 -- the begin was 0.4 s ago
	s.notBefore = SONG + 0.5
	s.period = 3.2 -- a loop's real seconds
	local r = DanceRecord.make(s)
	local begins = NpcAnimPlace.begins(r)
	near(begins, SONG - 0.4 + 3.2, "one loop on")
	eq(begins >= SONG + 0.5, true, "at or after notBefore")
	eq(NpcAnimPlace.startsIn(r, SONG) > 0, true, "not started yet")
	s.notBefore = SONG - 1
	near(NpcAnimPlace.begins(DanceRecord.make(s)), SONG - 0.4, "a notBefore already passed moves nothing")
end)

test("DanceRecord: on the Server clock a one-shot from its start; a rate of 0 starts at now", function()
	local s = spec()
	s.clock, s.track, s.now, s.position, s.looped, s.rate = SERVER, nil, STAMP, 0, false, 1
	local r = DanceRecord.make(s)
	eq(r.start, STAMP, "starts now")
	local _, ended = NpcAnimPlace.at(r, STAMP + LENGTH, LENGTH)
	eq(ended, true, "ended at its length")
	s.rate, s.position = 0, 2
	eq(DanceRecord.make(s).start, STAMP, "rate 0")
end)

test("DanceRecord: its records encode and decode back", function()
	local s = spec()
	s.lag, s.beats = 0.07, 8
	local text = NpcAnimRecord.encode(DanceRecord.make(s))
	eq(type(text), "string", "encoded")
	local back = NpcAnimRecord.decode(text :: string) :: any
	eq(back.track, "Neon", "track")
	eq(back.beats, 8, "beats")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("dancerecord: " .. #failed .. " failed")
end
