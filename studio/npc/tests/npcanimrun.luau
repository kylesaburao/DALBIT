-- Offline tests for the client runner's pure parts, over stand-in tracks: NpcAnimSlotRun (the hold rule on both clocks,
-- a listener's late start, the song's track, placing once loaded and again whenever it reads off its place, a late
-- one-shot, a republished loop, the Shot slot's one-shots going on and queueing, stops at the record's fade, the
-- speed on the song's speed, the beat lock taking it
-- and a clock's jump or a seek placing again), NpcAnimLock (a looped dance steered on the heard beat, what it leaves
-- to the caller, a deck's speed: the tempoed beat made once and the lag in real seconds),
-- NpcAnimBase (idle, walk, run and sit, none while acting, the Walk slot's loop, the rate's tolerance, a rig with no
-- run) and NpcAnimPathRun (before, during and at the end of a walk, the end written once, the walk's speed). Run from
-- the repo root:
--     luau studio/npc/tests/npcanimrun.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's).
local MixConfig = require("../../services/ReplicatedStorage/DalbitMix/MixConfig")
local NpcAnimNames = require("../NpcAnimNames")
local NpcAnimPlace = require("../NpcAnimPlace")
local NpcGait = require("../NpcGait")
local NpcAnimSlotRun = require("../client/NpcAnimSlotRun")
local NpcAnimBase = require("../client/NpcAnimBase")
local NpcAnimPathRun = require("../client/NpcAnimPathRun")
local NpcAnimLock = require("../client/NpcAnimLock")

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
local LOAD_WAIT = 2 -- fake asset wait, shorter than a loaded track
local STAMP = 1763112345.5 -- a server time's magnitude
local FADE = 0.3 -- the default stop fade
local LENGTH = 4 -- a track's length once loaded

-- a stand-in AnimationTrack: the members the runner uses, and counts of its calls
local function track(length: number): any
	local t = {
		Length = length,
		TimePosition = 0,
		Speed = 1,
		IsPlaying = false,
		Looped = false,
		plays = 0,
		stops = 0,
		adjusts = 0,
	}
	function t.Play(self, fade: number?, weight: number?, speed: number?)
		self.IsPlaying, self.plays, self.playFade, self.weight = true, self.plays + 1, fade, weight
		self.Speed, self.TimePosition = if speed ~= nil then speed else 1, 0
	end
	function t.Stop(self, fade: number?)
		self.IsPlaying, self.stops, self.stopFade = false, self.stops + 1, fade
	end
	function t.AdjustSpeed(self, speed: number)
		self.Speed, self.adjusts = speed, self.adjusts + 1
	end
	return t
end

-- a slot run whose tracks are stand-ins made on first load, by id (tracks[id]), of length (0, not loaded, when nil);
-- lock is the beat lock, if any; jump the clock's tolerance (none, so the other tests' clocks may move freely, when nil)
local function slot(shots: boolean, lock: any?, length: number?, jump: number?): (any, { [number]: any })
	local tracks = {}
	local deps = {
		startsIn = NpcAnimPlace.startsIn,
		at = NpcAnimPlace.at,
		music = MUSIC,
		loadWait = LOAD_WAIT,
		warnOnce = function() end,
		load = function(id: number)
			if tracks[id] == nil then
				tracks[id] = track(if length ~= nil then length else 0) -- Length reads 0 until loaded
			end
			return tracks[id]
		end,
		setup = function(t: any, rec: any)
			t.Looped = rec.looped
		end,
		lock = lock,
		fade = FADE,
		jump = if jump ~= nil then jump else math.huge,
	}
	return NpcAnimSlotRun.new(deps :: any, shots), tracks
end

local function rec(fields: { [string]: any }): any
	local r = { id = 7, clock = SERVER, start = STAMP, rate = 1, looped = true }
	for k, v in fields do
		r[k] = v
	end
	return r
end

-- a frame's clocks: the server's, the real seconds since the last (dt, 0 when nil) and, with a song, the heard music
-- (key, song seconds, speed)
local function now(server: number, song: number?, key: string?, speed: number?, dt: number?): any
	local heard = if song ~= nil
		then {
			key = key,
			seconds = song,
			speed = if speed ~= nil then speed else 1,
			paused = false,
			downbeat = 0,
			hyped = true,
		}
		else nil
	return { server = server, dt = if dt ~= nil then dt else 0, heard = heard }
end

-- ---------------------------------------------------------------- NpcAnimSlotRun
test("a due Server record plays at its fade, weight and rate, and is placed once loaded", function()
	local run, tracks = slot(false)
	NpcAnimSlotRun.set(run, rec({ rate = 1.5, fade = 0.2, weight = 0.6 }))
	NpcAnimSlotRun.step(run, now(STAMP + 1))
	local t = tracks[7]
	eq(t.plays, 1, "played")
	eq(t.playFade, 0.2, "at its fade")
	eq(t.weight, 0.6, "at its weight")
	eq(t.Speed, 1.5, "at its rate")
	eq(t.TimePosition, 0, "not placed before its Length loads")
	t.Length = LENGTH
	NpcAnimSlotRun.step(run, now(STAMP + 2))
	near(t.TimePosition, 3, "placed (2 s at 1.5)")
	t.TimePosition = 0
	NpcAnimSlotRun.step(run, now(STAMP + 2.1))
	eq(t.TimePosition, 0, "placed once")
end)

test("a listener's record waits until its start; the previous track plays on, then stops at the new fade", function()
	local run, tracks = slot(false)
	NpcAnimSlotRun.set(run, rec({ id = 1 }))
	NpcAnimSlotRun.step(run, now(STAMP))
	NpcAnimSlotRun.set(run, rec({ id = 2, start = STAMP + 0.2, fade = 0.4 }))
	NpcAnimSlotRun.step(run, now(STAMP + 0.1))
	eq(tracks[2], nil, "not loaded before its start")
	eq(tracks[1].IsPlaying, true, "the previous plays on")
	NpcAnimSlotRun.step(run, now(STAMP + 0.2))
	eq(tracks[2].IsPlaying, true, "started at its start")
	eq(tracks[1].stopFade, 0.4, "the previous stopped at the new fade")
end)

test("a lag starts the record later", function()
	local run, tracks = slot(false)
	NpcAnimSlotRun.set(run, rec({ lag = 0.5 }))
	NpcAnimSlotRun.step(run, now(STAMP + 0.4))
	eq(tracks[7], nil, "waits out its lag")
	NpcAnimSlotRun.step(run, now(STAMP + 0.5))
	eq(tracks[7].IsPlaying, true, "plays after its lag")
end)

test("a Music record waits for a heard song and its track, then plays at rate x speed", function()
	local run, tracks = slot(false)
	NpcAnimSlotRun.set(run, rec({ clock = MUSIC, start = 100, rate = 1.25, track = "B" }))
	NpcAnimSlotRun.step(run, now(STAMP, nil, nil))
	eq(tracks[7], nil, "no song heard: waits")
	NpcAnimSlotRun.step(run, now(STAMP, 101, "A"))
	eq(tracks[7], nil, "the old song heard: waits")
	NpcAnimSlotRun.step(run, now(STAMP, 101, "B", 1.1))
	local t = tracks[7]
	eq(t.IsPlaying, true, "plays on its song")
	near(t.Speed, 1.25 * 1.1, "at rate x the song's speed")
	t.Length = LENGTH
	NpcAnimSlotRun.step(run, now(STAMP, 102, "B", 1))
	near(t.TimePosition, 2.5, "placed in song seconds")
	near(t.Speed, 1.25, "the speed follows the song's")
end)

test("a Music record is placed again when the song heard comes back to its track", function()
	local run, tracks = slot(false, nil, nil, MixConfig.Listener.BufferSeconds / 2)
	NpcAnimSlotRun.set(run, rec({ clock = MUSIC, start = 100, track = "B" }))
	NpcAnimSlotRun.step(run, now(STAMP, 101, "B"))
	local t = tracks[7]
	t.Length = 100
	NpcAnimSlotRun.step(run, now(STAMP, 101, "B"))
	near(t.TimePosition, 1, "placed")
	NpcAnimSlotRun.step(run, now(STAMP, 5, "C", 2))
	near(t.Speed, 1, "another song cannot change the speed")
	near(t.TimePosition, 1, "another song: left alone")
	NpcAnimSlotRun.step(run, now(STAMP, 110, "B"))
	near(t.TimePosition, 10, "back on its song: placed again")
end)

test("the beat lock takes a Music record's speed when it says so", function()
	local locked = 0
	local run, tracks = slot(false, function()
		locked += 1
		return true
	end)
	NpcAnimSlotRun.set(run, rec({ clock = MUSIC, start = 100, rate = 2 }))
	NpcAnimSlotRun.step(run, now(STAMP, 100, "A"))
	local t = tracks[7]
	t.Speed = 0.9 -- the lock's
	NpcAnimSlotRun.step(run, now(STAMP, 100.1, "A"))
	eq(t.Speed, 0.9, "the lock's speed stands")
	eq(locked, 2, "the lock asked each step")
end)

test("a republished loop of the same id goes on and is placed afresh", function()
	local run, tracks = slot(false)
	NpcAnimSlotRun.set(run, rec({}))
	NpcAnimSlotRun.step(run, now(STAMP))
	local t = tracks[7]
	t.Length = LENGTH
	NpcAnimSlotRun.set(run, rec({ start = STAMP + 1, rate = 2 }))
	NpcAnimSlotRun.step(run, now(STAMP + 2))
	eq(t.plays, 1, "not restarted")
	eq(t.stops, 0, "not stopped")
	near(t.TimePosition, 2, "placed on the new record")
	eq(t.Speed, 2, "at the new rate")
end)

test("a one-shot waits for its length; one already over is dropped unplayed; live() follows its track", function()
	local run, tracks = slot(true)
	NpcAnimSlotRun.set(run, rec({ looped = false }))
	NpcAnimSlotRun.step(run, now(STAMP + 10))
	local t = tracks[7]
	eq(t.plays, 0, "not played before its length loads")
	t.Length = LENGTH
	NpcAnimSlotRun.step(run, now(STAMP + 10))
	eq(t.plays, 0, "over: never played")
	NpcAnimSlotRun.step(run, now(STAMP + 11))
	eq(t.plays, 0, "dropped, not tried again")
	NpcAnimSlotRun.set(run, rec({ looped = false, start = STAMP + 11, seq = 1 }))
	NpcAnimSlotRun.step(run, now(STAMP + 12))
	eq(t.plays, 1, "a fresh one plays")
	near(t.TimePosition, 1, "placed at once")
	eq(NpcAnimSlotRun.live(run), true, "live while it plays")
	t:Stop(0)
	eq(NpcAnimSlotRun.live(run), false, "not live once its track stops")
end)

test("the Shot slot's one-shots go on when the next starts; the same id replays", function()
	local run, tracks = slot(true, nil, LENGTH)
	NpcAnimSlotRun.set(run, rec({ id = 1, looped = false }))
	NpcAnimSlotRun.step(run, now(STAMP))
	NpcAnimSlotRun.set(run, rec({ id = 2, looped = false }))
	NpcAnimSlotRun.step(run, now(STAMP))
	eq(tracks[1].IsPlaying, true, "the first goes on")
	NpcAnimSlotRun.set(run, rec({ id = 2, looped = false, seq = 2 }))
	NpcAnimSlotRun.step(run, now(STAMP))
	eq(tracks[2].plays, 2, "the same id replays")
end)

test("a stop ends the slot's track at its record's fade, else the default", function()
	local run, tracks = slot(false)
	NpcAnimSlotRun.set(run, rec({ fade = 0.7 }))
	NpcAnimSlotRun.step(run, now(STAMP))
	NpcAnimSlotRun.set(run, nil)
	eq(tracks[7].stopFade, 0.7, "the record's fade")
	eq(NpcAnimSlotRun.live(run), false, "nothing live")
	NpcAnimSlotRun.set(run, rec({ id = 8 }))
	NpcAnimSlotRun.step(run, now(STAMP))
	NpcAnimSlotRun.set(run, nil)
	eq(tracks[8].stopFade, FADE, "the default fade")
end)

test(
	"a jump of the clock (a deck taken: the listener buffer gone) places the track again; a steady clock does not",
	function()
		local run, tracks = slot(false, nil, LENGTH * 100, 0.1)
		NpcAnimSlotRun.set(run, rec({ start = 10 })) -- a small clock, so the sums are exact
		NpcAnimSlotRun.step(run, now(11, nil, nil, nil, 1 / 60))
		local t = tracks[7]
		near(t.TimePosition, 1, "placed")
		t.TimePosition = 1.05 -- a frame on, and a little ahead: within the clock's tolerance
		NpcAnimSlotRun.step(run, now(11 + 1 / 60, nil, nil, nil, 1 / 60))
		eq(t.TimePosition, 1.05, "a steady frame: not placed again")
		NpcAnimSlotRun.step(run, now(11.2 + 2 / 60, nil, nil, nil, 1 / 60))
		near(t.TimePosition, 1.2 + 2 / 60, "0.2 s ahead in one frame: placed again")
	end
)

test("a seek in a playing song places a Music record again; a paused song does not", function()
	local run, tracks = slot(false, nil, LENGTH * 100, 0.1)
	NpcAnimSlotRun.set(run, rec({ clock = MUSIC, start = 100 }))
	NpcAnimSlotRun.step(run, now(STAMP, 101, "A", 2, 0.5))
	local t = tracks[7]
	near(t.TimePosition, 1, "placed")
	t.TimePosition = 2.05 -- 0.5 s on at speed 2, and a little ahead: within the clock's tolerance
	NpcAnimSlotRun.step(run, now(STAMP, 102, "A", 2, 0.5))
	eq(t.TimePosition, 2.05, "1 song second in 0.5 s at speed 2: steady")
	NpcAnimSlotRun.step(run, now(STAMP, 150, "A", 2, 0.5))
	near(t.TimePosition, 50, "a seek: placed again")
	t.TimePosition = 99
	local paused = now(STAMP, 150, "A", 2, 0.5)
	paused.heard.paused = true
	NpcAnimSlotRun.step(run, paused)
	eq(t.TimePosition, 99, "paused: left alone")
end)

test("a paused song's loop keeps moving at the song's own speed; the heard speed returns on resume", function()
	local run, tracks = slot(false, nil, LENGTH * 100, 0.1)
	NpcAnimSlotRun.set(run, rec({ clock = MUSIC, start = 100, rate = 1.25 }))
	NpcAnimSlotRun.step(run, now(STAMP, 101, "A", 2, 0.5))
	local t = tracks[7]
	near(t.Speed, 2.5, "playing on a deck at speed 2")
	t.TimePosition = 99
	local paused = now(STAMP, 102, "A", 0.05, 0.5) -- a braked deck's PlaybackSpeed, stopped
	paused.heard.paused = true
	NpcAnimSlotRun.step(run, paused)
	near(t.Speed, 1.25, "paused: rate at the song's own speed, not the deck's")
	eq(t.stops, 0, "not stopped")
	eq(t.TimePosition, 99, "not placed again")
	NpcAnimSlotRun.step(run, now(STAMP, 102, "A", 2, 0.5))
	near(t.Speed, 2.5, "resumed: the heard speed again")
	NpcAnimSlotRun.step(run, now(STAMP, 102.5, "A", 0, 0.5))
	near(t.Speed, 1.25, "a speed that is no positive number: the song's own")
end)

test("a missing length expires even under repeated shots, a valid late load still plays", function()
	local run, tracks = slot(true)
	for i = 1, 20 do
		local at = STAMP + i * LOAD_WAIT
		NpcAnimSlotRun.set(run, rec({ looped = false, start = at }))
		NpcAnimSlotRun.step(run, now(at))
		eq(#run.waiting, 1, "only the new record waits")
	end
	local last = STAMP + 20 * LOAD_WAIT
	tracks[7].Length = LENGTH
	NpcAnimSlotRun.step(run, now(last + LOAD_WAIT / 2))
	eq(tracks[7].plays, 1, "one valid play")
	near(tracks[7].TimePosition, LOAD_WAIT / 2, "late placement")
	eq(#run.waiting, 0, "queue drained")
end)

test("the Shot slot keeps every waiting one-shot; another slot keeps only the latest", function()
	local shots, shotTracks = slot(true, nil, LENGTH)
	NpcAnimSlotRun.set(shots, rec({ id = 1, looped = false, start = STAMP + 0.2 }))
	NpcAnimSlotRun.set(shots, rec({ id = 2, looped = false, start = STAMP + 0.2 }))
	NpcAnimSlotRun.step(shots, now(STAMP + 0.3))
	eq(shotTracks[1].plays, 1, "the first plays")
	eq(shotTracks[2].plays, 1, "the second plays")
	local act, actTracks = slot(false, nil, LENGTH)
	NpcAnimSlotRun.set(act, rec({ id = 1, start = STAMP + 0.2 }))
	NpcAnimSlotRun.set(act, rec({ id = 2, start = STAMP + 0.2 }))
	NpcAnimSlotRun.step(act, now(STAMP + 0.3))
	eq(actTracks[1], nil, "the replaced one never loads")
	eq(actTracks[2].plays, 1, "the latest plays")
end)

test("a body streaming in snaps to its place on the frame after a placing the track did not keep", function()
	local run, tracks = slot(false, nil, nil, 0.1)
	NpcAnimSlotRun.set(run, rec({ clock = MUSIC, start = 100, rate = 1.25 }))
	NpcAnimSlotRun.step(run, now(STAMP, 101, "A", 1, 1 / 60))
	local t = tracks[7]
	eq(t.TimePosition, 0, "its Length not loaded: not placed")
	t.Length = LENGTH
	NpcAnimSlotRun.step(run, now(STAMP, 101 + 1 / 60, "A", 1, 1 / 60))
	near(t.TimePosition, (1 + 1 / 60) * 1.25, "placed the frame its Length loads")
	t.TimePosition = 0 -- the engine dropped the write (the track's first frame)
	NpcAnimSlotRun.step(run, now(STAMP, 101 + 2 / 60, "A", 1, 1 / 60))
	near(t.TimePosition, (1 + 2 / 60) * 1.25, "the next frame: placed again, not left to the lock")
	t.TimePosition += 0.05 -- the track a little ahead of its place: within the clock's tolerance
	NpcAnimSlotRun.step(run, now(STAMP, 101 + 3 / 60, "A", 1, 1 / 60))
	near(t.TimePosition, (1 + 2 / 60) * 1.25 + 0.05, "read at its place: left as it is")
	t.TimePosition = 3 -- off its place later on (a frame the engine stepped short)
	NpcAnimSlotRun.step(run, now(STAMP, 101 + 4 / 60, "A", 1, 1 / 60))
	near(t.TimePosition, (1 + 4 / 60) * 1.25, "off its place: placed again")
end)

test("a looped track's place is read round the loop; a paused song leaves the track as it is", function()
	local run, tracks = slot(false, nil, LENGTH, 0.1)
	NpcAnimSlotRun.set(run, rec({ clock = MUSIC, start = 100 }))
	NpcAnimSlotRun.step(run, now(STAMP, 103.99, "A"))
	local t = tracks[7]
	near(t.TimePosition, 3.99, "placed near the loop's end")
	t.TimePosition = 0.01 -- wrapped past the end: 0.02 from its place round the loop
	NpcAnimSlotRun.step(run, now(STAMP, 103.99, "A"))
	eq(t.TimePosition, 0.01, "at its place round the loop: left as it is")
	local paused, ptracks = slot(false, nil, LENGTH, 0.1)
	NpcAnimSlotRun.set(paused, rec({ clock = MUSIC, start = 100 }))
	NpcAnimSlotRun.step(paused, now(STAMP, 101, "A"))
	local p = ptracks[7]
	p.TimePosition = 2.5 -- the loop played on while the song's seconds stood
	local frame = now(STAMP, 101, "A")
	frame.heard.paused = true
	NpcAnimSlotRun.step(paused, frame)
	eq(p.TimePosition, 2.5, "paused: left as it is")
end)

test("a track that echoes the write before it starts, then starts from 0, is placed again", function()
	local FRAME, RATE, ECHOES, FRAMES = 1 / 60, 2, 3, 30
	local run, tracks = slot(false, nil, LENGTH, 0.1) -- Length readable from the first frame
	local r = rec({ clock = MUSIC, start = 100, rate = RATE })
	NpcAnimSlotRun.set(run, r)
	local song = 101
	NpcAnimSlotRun.step(run, now(STAMP, song, "A", 1, FRAME))
	local t = tracks[7]
	local pending = ECHOES -- engine frames before the track starts: a write reads back, the track does not move
	for _ = 1, FRAMES do
		if pending > 0 then
			pending -= 1
			if pending == 0 then
				t.TimePosition = 0 -- the track starts from 0, dropping the echoed write
			end
		else
			t.TimePosition = (t.TimePosition + FRAME * t.Speed) % t.Length
		end
		song += FRAME
		NpcAnimSlotRun.step(run, now(STAMP, song, "A", 1, FRAME))
	end
	local place = NpcAnimPlace.at(r, song, LENGTH)
	local off = math.abs(t.TimePosition - place)
	off = math.min(off, LENGTH - off)
	if off > FRAME * RATE then
		error(string.format("%d frames in: %.3f s off its place", FRAMES, off))
	end
end)

test("a track the engine steps short through a hitch after its placing is placed again", function()
	local FRAME, CAP = 1 / 60, 0.068 -- the engine's step cap through a hitch: the tests' own
	local HITCH = { FRAME, 0.377, 0.207, 0.818, 0.538, 0.406, FRAME, FRAME, FRAME }
	local run, tracks = slot(false, nil, LENGTH, 0.1)
	local r = rec({ clock = MUSIC, start = 100 })
	NpcAnimSlotRun.set(run, r)
	local song = 101
	NpcAnimSlotRun.step(run, now(STAMP, song, "A", 1, FRAME))
	local t = tracks[7]
	for _, dt in HITCH do
		t.TimePosition = (t.TimePosition + math.min(dt, CAP) * t.Speed) % t.Length
		song += dt
		NpcAnimSlotRun.step(run, now(STAMP, song, "A", 1, dt))
	end
	local place = NpcAnimPlace.at(r, song, LENGTH)
	local off = math.abs(t.TimePosition - place)
	off = math.min(off, LENGTH - off)
	if off > FRAME then
		error(string.format("after the hitch: %.3f s off its place", off))
	end
end)

test("a stop drops a record still waiting", function()
	local run, tracks = slot(false)
	NpcAnimSlotRun.set(run, rec({ start = STAMP + 5 }))
	NpcAnimSlotRun.set(run, nil)
	NpcAnimSlotRun.step(run, now(STAMP + 6))
	eq(tracks[7], nil, "never started")
end)

-- ---------------------------------------------------------------- NpcAnimLock
-- a stand-in DanceTempo: Shuffle is a dance; it records each steerHeard's arguments and heard doubles the bpm
local function tempo(): (any, { any })
	local calls = {}
	return {
		base = function(name: string)
			return if name == "Shuffle" then 120 else nil
		end,
		heard = function(seconds: number?, song: any, speed: number)
			return song.bpm * speed, if seconds ~= nil then seconds / speed else nil, song
		end,
		steerHeard = function(_track, name, bpm, seconds, grid, downbeat, hyped, lag)
			table.insert(calls, {
				name = name,
				bpm = bpm,
				seconds = seconds,
				grid = grid,
				downbeat = downbeat,
				hyped = hyped,
				lag = lag,
			})
		end,
	},
		calls
end

local function heard(fields: { [string]: any }): any
	local h = { key = "A", seconds = 30, speed = 1, paused = false, bpm = 128, downbeat = 2, hyped = true }
	for k, v in fields do
		h[k] = v
	end
	return h
end

test("the lock steers a looped dance on the heard beat at the song's own speed", function()
	local t, calls = tempo()
	local lock = NpcAnimLock.new(t)
	eq(lock(track(LENGTH), rec({ name = "Shuffle", lag = 0.1 }), heard({})), true, "locked")
	local c = calls[1]
	eq(c.bpm, 128, "the track's bpm")
	eq(c.seconds, 30, "the song seconds")
	eq(c.downbeat, 2, "the cue map's downbeat")
	eq(c.lag, 0.1, "the lag as is")
end)

test("the lock leaves one-shots, non-dances, no music, a paused song and no bpm to the caller", function()
	local t, calls = tempo()
	local lock = NpcAnimLock.new(t)
	eq(lock(track(LENGTH), rec({ name = "Shuffle", looped = false }), heard({})), false, "a one-shot")
	eq(lock(track(LENGTH), rec({ name = "Toast" }), heard({})), false, "no dance")
	eq(lock(track(LENGTH), rec({}), heard({})), false, "no name")
	eq(lock(track(LENGTH), rec({ name = "Shuffle" }), nil), false, "no music")
	eq(lock(track(LENGTH), rec({ name = "Shuffle" }), heard({ paused = true })), false, "paused")
	local noBpm = heard({})
	noBpm.bpm = nil
	eq(lock(track(LENGTH), rec({ name = "Shuffle" }), noBpm), false, "no bpm")
	eq(#calls, 0, "never steered")
end)

test("under a deck's speed the lock steers on the tempoed beat, the lag over the speed, made once per heard", function()
	local made = 0
	local t, calls = tempo()
	local plain = t.heard
	t.heard = function(...)
		made += 1
		return plain(...)
	end
	local lock = NpcAnimLock.new(t)
	local h = heard({ speed = 2 })
	lock(track(LENGTH), rec({ name = "Shuffle", lag = 0.4 }), h)
	lock(track(LENGTH), rec({ name = "Shuffle", lag = 0.4 }), h)
	local c = calls[1]
	eq(c.bpm, 256, "the heard bpm")
	eq(c.seconds, 15, "the heard seconds")
	near(c.grid.at(32), 64, "the cue map's beat: (32 - 2) x 128 / 60 at 32 song seconds")
	eq(c.lag, 0.2, "the lag in real seconds")
	eq(made, 1, "tempoed once for one heard")
end)

test(
	"the tempoed beat follows one Heard table refilled each read (VenueHeard's), and is made again only on a change",
	function()
		local made = 0
		local t, calls = tempo()
		local plain = t.heard
		t.heard = function(...)
			made += 1
			return plain(...)
		end
		local lock = NpcAnimLock.new(t)
		local h = heard({ speed = 2 })
		lock(track(LENGTH), rec({ name = "Shuffle" }), h)
		lock(track(LENGTH), rec({ name = "Shuffle" }), h)
		eq(made, 1, "the same fields: made once")
		h.seconds = 40
		lock(track(LENGTH), rec({ name = "Shuffle" }), h)
		lock(track(LENGTH), rec({ name = "Shuffle" }), h)
		eq(made, 2, "the seconds moved: made again, once")
		eq(calls[3].seconds, 20, "the refilled seconds, over the speed")
		h.speed = 4
		lock(track(LENGTH), rec({ name = "Shuffle" }), h)
		eq(made, 3, "the speed changed")
		eq(calls[5].bpm, 512, "the new speed's tempo")
	end
)

-- ---------------------------------------------------------------- NpcAnimBase
local IDS = { Walk = 11, Run = 12, Idle = 13, Sit = 14 }
local GAIT_CFG = {
	Default = IDS,
	Fade = 0.1,
	Drive = { Rate = 0.05 },
	MovingSpeed = 0.5,
	WalkStride = 6,
	RunStride = 12,
	RunSpeed = 9,
}

-- a base over stand-in tracks; ids in missing do not load; asks counts the loads asked for, by id
local function base(cfg: any, missing: { [number]: boolean }?): (any, { [number]: any }, { [number]: number })
	local tracks, asks = {}, {}
	local b = NpcAnimBase.new({
		gait = NpcGait.gait,
		names = NpcGait.Track,
		cfg = cfg,
		load = function(id: number)
			asks[id] = (asks[id] or 0) + 1
			if missing ~= nil and missing[id] then
				return nil
			end
			tracks[id] = track(LENGTH)
			return tracks[id]
		end,
	} :: any)
	return b, tracks, asks
end

test("the base picks idle, walk, run and sit as NpcGait does, and none while acting", function()
	local b, tracks = base(GAIT_CFG)
	NpcAnimBase.step(b, false, false, 0, 1, nil)
	eq(NpcAnimBase.playing(b), "Idle", "at rest")
	eq(tracks[IDS.Idle].IsPlaying, true, "idle plays")
	NpcAnimBase.step(b, false, false, 3, 1, nil)
	eq(NpcAnimBase.playing(b), "Walk", "walking")
	eq(tracks[IDS.Idle].stopFade, 0.1, "idle stops at the fade")
	near(tracks[IDS.Walk].Speed, 0.5, "the walk at speed / stride")
	NpcAnimBase.step(b, false, false, 12, 1, nil)
	eq(NpcAnimBase.playing(b), "Run", "running")
	NpcAnimBase.step(b, false, true, 12, 1, nil)
	eq(NpcAnimBase.playing(b), "Sit", "sitting")
	NpcAnimBase.step(b, true, true, 0, 1, nil)
	eq(NpcAnimBase.playing(b), nil, "acting: none")
	eq(tracks[IDS.Sit].IsPlaying, false, "sit stopped")
end)

test("the Walk slot's loop takes over while walking, and the default comes back", function()
	local b, tracks = base(GAIT_CFG)
	NpcAnimBase.step(b, false, false, 3, 1, nil)
	NpcAnimBase.step(b, false, false, 3, 1, 99)
	eq(tracks[IDS.Walk].IsPlaying, false, "the default walk stopped")
	eq(tracks[99].IsPlaying, true, "the slot's loop plays")
	NpcAnimBase.step(b, false, false, 3, 1, nil)
	eq(tracks[IDS.Walk].IsPlaying, true, "the default back")
end)

test("the base's rate changes only past the tolerance", function()
	local b, tracks = base(GAIT_CFG)
	NpcAnimBase.step(b, false, false, 3, 1, nil)
	local walk = tracks[IDS.Walk]
	local adjusts = walk.adjusts
	NpcAnimBase.step(b, false, false, 3.1, 1, nil) -- rate 0.5167: inside 0.05
	eq(walk.adjusts, adjusts, "inside the tolerance")
	NpcAnimBase.step(b, false, false, 4, 1, nil)
	eq(walk.adjusts, adjusts + 1, "past it")
end)

test("a rig whose run does not load walks at every speed, its load asked once", function()
	local b, _, asks = base(GAIT_CFG, { [IDS.Run] = true })
	NpcAnimBase.step(b, false, false, 12, 1, nil)
	NpcAnimBase.step(b, false, false, 12, 1, nil)
	eq(NpcAnimBase.playing(b), "Walk", "walks fast")
	eq(asks[IDS.Run], 1, "the run asked once")
end)

-- ---------------------------------------------------------------- NpcAnimPathRun
local function walkPath(): any
	return {
		clock = SERVER,
		start = STAMP,
		duration = 2,
		from = { x = 0, y = 5, z = 0, yaw = 0 },
		to = { x = 6, y = 5, z = 8, yaw = 1 },
	}
end

test("interpolation storage belongs to one walk and never aliases an endpoint", function()
	local run = NpcAnimPathRun.new(NpcAnimPlace.pathAt)
	local other = NpcAnimPathRun.new(NpcAnimPlace.pathAt)
	local path = walkPath()
	NpcAnimPathRun.set(run, path)
	NpcAnimPathRun.set(other, path)
	local pose = assert(NpcAnimPathRun.step(run, STAMP), "expected walk start")
	local second = assert(NpcAnimPathRun.step(other, STAMP), "expected second walk start")
	assert(pose ~= second and pose ~= path.from and pose ~= path.to, "shared pose")
	eq(NpcAnimPathRun.step(run, STAMP + 1), pose, "same storage")
	near(pose.x, 3, "updated in place")
	near(second.x, 0, "other walk stays at start")
	eq(NpcAnimPathRun.step(run, STAMP + path.duration), path.to, "published endpoint")
	NpcAnimPathRun.set(run, walkPath())
	local nextPose = NpcAnimPathRun.step(run, STAMP)
	assert(nextPose ~= nil and nextPose ~= pose, "new walk needs separate storage")
	near(pose.x, 3, "new walk leaves the old sample alone")
end)

test("a walk moves the body from its start to its end, then holds the end written once", function()
	local run = NpcAnimPathRun.new(NpcAnimPlace.pathAt)
	eq(NpcAnimPathRun.step(run, STAMP), nil, "no walk")
	NpcAnimPathRun.set(run, walkPath())
	eq(NpcAnimPathRun.step(run, STAMP - 1), nil, "before its start")
	local mid = NpcAnimPathRun.step(run, STAMP + 1)
	near((mid :: any).x, 3, "halfway x")
	near((mid :: any).yaw, 0.5, "halfway yaw")
	local last = NpcAnimPathRun.step(run, STAMP + 2.5)
	near((last :: any).z, 8, "the end")
	eq(NpcAnimPathRun.step(run, STAMP + 3), nil, "the end held, not written again")
	NpcAnimPathRun.set(run, walkPath())
	near((NpcAnimPathRun.step(run, STAMP + 3) :: any).x, 6, "a new record: the end once more (a late join)")
end)

test("the next leg waits for its start, the current one playing on; a removal stops at once", function()
	local run = NpcAnimPathRun.new(NpcAnimPlace.pathAt)
	NpcAnimPathRun.set(run, walkPath())
	local leg = walkPath()
	leg.start, leg.from, leg.to = STAMP + 2, walkPath().to, { x = 6, y = 5, z = 18, yaw = 1 }
	NpcAnimPathRun.set(run, leg)
	near((NpcAnimPathRun.step(run, STAMP + 1) :: any).x, 3, "the first leg plays on")
	near((NpcAnimPathRun.step(run, STAMP + 3) :: any).z, 13, "the next leg, halfway")
	NpcAnimPathRun.set(run, nil)
	eq(NpcAnimPathRun.step(run, STAMP + 3.5), nil, "removed: nothing written")
	eq(NpcAnimPathRun.speed(run, STAMP + 3.5), nil, "removed: no speed")
end)

test("a walk's speed is its distance over its duration while it runs", function()
	local run = NpcAnimPathRun.new(NpcAnimPlace.pathAt)
	NpcAnimPathRun.set(run, walkPath())
	eq(NpcAnimPathRun.speed(run, STAMP - 1), nil, "before")
	near(NpcAnimPathRun.speed(run, STAMP + 1) :: number, 5, "10 studs over 2 s")
	eq(NpcAnimPathRun.speed(run, STAMP + 2), nil, "after")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " failed: " .. table.concat(failed, "; "))
end
