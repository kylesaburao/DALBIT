-- Offline tests for the client runner's pure parts, over stand-in tracks: NpcAnimSlotRun (the hold rule on both clocks,
-- a listener's late start, the song's track, placing once loaded, a late one-shot, a republished loop, the Shot slot's
-- one-shots going on, stops at the record's fade, the speed on the song's speed and the beat lock taking it),
-- NpcAnimBase (idle, walk, run and sit, none while acting, the Walk slot's loop, the rate's tolerance, a rig with no
-- run) and NpcAnimPathRun (before, during and at the end of a walk, the end written once, the walk's speed). Run from
-- the repo root:
--     luau studio/npc/tests/npcanimrun.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below
-- are the tests' own (not Kit's).
local NpcAnimNames = require("../NpcAnimNames")
local NpcAnimPlace = require("../NpcAnimPlace")
local NpcGait = require("../NpcGait")
local NpcAnimSlotRun = require("../client/NpcAnimSlotRun")
local NpcAnimBase = require("../client/NpcAnimBase")
local NpcAnimPathRun = require("../client/NpcAnimPathRun")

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

-- a slot run whose tracks are stand-ins made on first load, by id (tracks[id]); lock is the beat lock, if any
local function slot(shots: boolean, lock: any?): (any, { [number]: any })
	local tracks = {}
	local deps = {
		startsIn = NpcAnimPlace.startsIn,
		at = NpcAnimPlace.at,
		music = MUSIC,
		load = function(id: number)
			if tracks[id] == nil then
				tracks[id] = track(0) -- Length reads 0 until loaded
			end
			return tracks[id]
		end,
		setup = function(t: any, rec: any)
			t.Looped = rec.looped
		end,
		lock = lock,
		fade = FADE,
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

local function now(server: number, song: number?, key: string?, speed: number?): any
	return { server = server, song = song, key = key, speed = if speed ~= nil then speed else 1 }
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
	local run, tracks = slot(false)
	NpcAnimSlotRun.set(run, rec({ clock = MUSIC, start = 100, track = "B" }))
	NpcAnimSlotRun.step(run, now(STAMP, 101, "B"))
	local t = tracks[7]
	t.Length = 100
	NpcAnimSlotRun.step(run, now(STAMP, 101, "B"))
	near(t.TimePosition, 1, "placed")
	NpcAnimSlotRun.step(run, now(STAMP, 5, "C"))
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

test("a one-shot already over when its length loads stops; live() is false then", function()
	local run, tracks = slot(true)
	NpcAnimSlotRun.set(run, rec({ looped = false }))
	NpcAnimSlotRun.step(run, now(STAMP + 10))
	eq(NpcAnimSlotRun.live(run), true, "live while it plays")
	local t = tracks[7]
	t.Length = LENGTH
	NpcAnimSlotRun.step(run, now(STAMP + 10))
	eq(t.IsPlaying, false, "stopped: over")
	eq(t.stopFade, 0, "at once")
	eq(NpcAnimSlotRun.live(run), false, "not live")
end)

test("the Shot slot's one-shots go on when the next starts; the same id replays", function()
	local run, tracks = slot(true)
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

test("a stop drops a record still waiting", function()
	local run, tracks = slot(false)
	NpcAnimSlotRun.set(run, rec({ start = STAMP + 5 }))
	NpcAnimSlotRun.set(run, nil)
	NpcAnimSlotRun.step(run, now(STAMP + 6))
	eq(tracks[7], nil, "never started")
end)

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
