--!strict
-- One slot of one NPC body on a client (brief 61 item 242): plays the records its server publishes in that slot
-- (NpcAnimNames.SlotAttr: Act, Over, Pose, Walk's id aside, Shot) on this client's own clock, so every viewer sees each
-- body timed on what it hears. Pure: the Roblox calls (loading a track, its priority) and the shared modules
-- (NpcAnimPlace) are passed in, so the offline test drives it with stand-in tracks; a track here is an AnimationTrack in
-- the place, a table with the same members offline.
--   NpcAnimSlotRun.new(deps, shots) -> Run  -- a slot that plays nothing; shots: the Shot slot, whose one-shots go on
--                                           -- when the next starts (the others' previous track stops at the new fade)
--   NpcAnimSlotRun.set(run, rec?)           -- the slot's attribute changed: rec (decoded) waits to start, in place of
--                                           -- the one waiting (the Shot slot's queue behind it, so no one-shot is
--                                           -- lost to the next); nil drops the waiting ones and stops the slot's track
--                                           -- at the last record's fade (deps.fade without one)
--   NpcAnimSlotRun.step(run, now)           -- each frame: starts a waiting record once it is due, places a started
--                                           -- track once its Length has loaded, and keeps its speed
--   NpcAnimSlotRun.live(run) -> boolean     -- whether the slot plays a record now: a looped one until stopped, a
--                                           -- one-shot while its track plays (the gait stands aside for a live Act)
-- The hold rule (one for both clocks): a record waits, the slot's previous track playing on, until its clock can be read
-- (now.heard for a Music record: the venue's song is heard), its track is the song heard (a Music record's track field,
-- when given) and NpcAnimPlace.startsIn is 0 or less; a one-shot waits too until its track's Length has loaded, and
-- one already over by then (a late join, a body streamed in) is dropped unplayed. Then its track (deps.load, cached by
-- the caller) is set up (deps.setup: looped and priority), plays at its fade and weight (1 when nil) and is placed at
-- NpcAnimPlace.at once its Length reads above 0 (a looped one's at once, its place when it loads). A placing lands only
-- once a later step reads the track at its place (within deps.jump of its clock) and moved off the value written (by
-- over half the frame's advance, now.dt times its speed); until then each step places it again, so a body streaming in
-- snaps to its place within a frame of its track starting, whatever the engine does with a write it does not keep (one
-- read back unmoved before the track starts, then dropped as it starts from 0). A looped track whose id
-- is the playing one goes on and is placed afresh (a republish on a new key or rate); a one-shot replays. A Music
-- record is placed again when the song heard changes to its track (a listener reaching the new song). Any record is
-- placed again when its clock jumps: it moved by more than deps.jump from what the frame's real seconds (now.dt, times
-- the heard speed for a Music record) would move it (this client taking or leaving a deck shifts ListenerClock by the
-- listener buffer; a seek moves the song), except while the song is paused.
-- Speed: a Music record at rate x the heard speed (song seconds per real second; its rate is track seconds per song
-- second; NpcAnimLock.songSpeed: the song's own while it is paused, so a paused song's loop keeps moving as the server's
-- crowd lock kept it), a Server one at rate. deps.lock, when given, may take a playing Music record's speed instead
-- (the beat lock, NpcAnimLock: it returns true when it set the speed). A speed is written only when it changes.
-- Now: server (ListenerClock.now(): a Server record's clock), dt (real seconds since the last step) and heard (the
-- body's venue's music on this client, NpcAnimLock.Heard: its key, its song seconds on this client's clock and its
-- speed; nil when none is heard).
-- ModuleScript at ReplicatedStorage.DalbitNpcs.NpcAnimSlotRun. Tested by studio/npc/tests/npcanimrun.luau.
local NpcAnimLock = require("./NpcAnimLock")

local NpcAnimSlotRun = {}

-- the record fields read here (NpcAnimRecord.Record's)
export type Rec = {
	id: number,
	clock: string,
	start: number,
	rate: number,
	looped: boolean,
	lag: number?,
	weight: number?,
	fade: number?,
	track: string?,
	[string]: any,
}

type Heard = NpcAnimLock.Heard

export type Now = { server: number, dt: number, heard: Heard? }

export type Deps = {
	-- NpcAnimPlace's startsIn and at
	startsIn: (rec: Rec, now: number) -> number,
	at: (rec: Rec, now: number, length: number) -> (number, boolean),
	music: string, -- NpcAnimNames.Clock.Music
	load: (id: number) -> AnimationTrack?, -- the body's track for id, nil when it does not load (the caller warns)
	setup: (track: AnimationTrack, rec: Rec) -> (), -- Looped and Priority from rec
	lock: ((track: AnimationTrack, rec: Rec, heard: Heard?) -> boolean)?,
	fade: number, -- a stop's fade when the record names none (Kit.Npc.Fade)
	jump: number, -- seconds a clock may stray from the frame's real seconds before the track is placed again
}

export type Run = {
	deps: Deps,
	shots: boolean,
	rec: Rec?, -- the record playing, its track, whether placed and the song key it was placed on
	track: AnimationTrack?,
	placed: boolean,
	landed: boolean, -- whether a step since the last placing read the track at its place, moved off the write
	wrote: number, -- the TimePosition the last placing wrote
	key: string?,
	last: number?, -- the playing record's clock at the last step
	waiting: { Rec }, -- the records waiting to start, oldest first (one at most but on the Shot slot)
}

local WEIGHT = 1 -- a record's weight when it names none (AnimationTrack.Play's own default)

function NpcAnimSlotRun.new(deps: Deps, shots: boolean): Run
	return {
		deps = deps,
		shots = shots,
		rec = nil,
		track = nil,
		placed = false,
		landed = false,
		wrote = 0,
		key = nil,
		last = nil,
		waiting = {},
	}
end

local function fadeOf(run: Run, rec: Rec?): number
	local fade = if rec ~= nil then rec.fade else nil
	return if fade ~= nil then fade else run.deps.fade
end

function NpcAnimSlotRun.set(run: Run, rec: Rec?)
	if rec ~= nil then
		if not run.shots then
			table.clear(run.waiting)
		end
		table.insert(run.waiting, rec)
		return
	end
	table.clear(run.waiting)
	local track = run.track
	if track ~= nil then
		track:Stop(fadeOf(run, run.rec))
	end
	run.rec, run.track, run.placed, run.landed, run.key, run.last = nil, nil, false, false, nil, nil
end

-- the heard song's key; nil when none is heard
local function keyOf(now: Now): string?
	local heard = now.heard
	return if heard ~= nil then heard.key else nil
end

-- the record's clock now; nil while it cannot be read
local function clockOf(run: Run, rec: Rec, now: Now): number?
	if rec.clock ~= run.deps.music then
		return now.server
	end
	local heard = now.heard
	return if heard ~= nil then heard.seconds else nil
end

-- whether rec may start now (the header's hold rule)
local function due(run: Run, rec: Rec, now: Now): boolean
	local t = clockOf(run, rec, now)
	if t == nil then
		return false
	elseif rec.clock == run.deps.music and rec.track ~= nil and rec.track ~= keyOf(now) then
		return false
	end
	return run.deps.startsIn(rec, t) <= 0
end

local function speedOf(run: Run, rec: Rec, now: Now): number
	local heard = now.heard
	return if rec.clock == run.deps.music and heard ~= nil then rec.rate * NpcAnimLock.songSpeed(heard) else rec.rate
end

local function start(run: Run, rec: Rec, now: Now)
	local track = run.deps.load(rec.id)
	if track == nil then
		return -- the slot keeps what it played; deps.load warned
	end
	local old = run.track
	local same = old == track and rec.looped and track.IsPlaying
	if old ~= nil and old ~= track and not run.shots then
		old:Stop(fadeOf(run, rec))
	end
	run.rec, run.track, run.placed, run.landed, run.key, run.last = rec, track, false, false, keyOf(now), nil
	if not same then
		run.deps.setup(track, rec)
		track:Play(fadeOf(run, rec), if rec.weight ~= nil then rec.weight else WEIGHT, speedOf(run, rec, now))
	end
end

-- sets the track's position on rec's clock once its Length is known; a one-shot over by then stops
local function place(run: Run, rec: Rec, track: AnimationTrack, now: Now)
	local t = clockOf(run, rec, now)
	if t == nil or track.Length <= 0 then
		return
	end
	local position, ended = run.deps.at(rec, t, track.Length)
	run.placed, run.landed, run.key = true, ended, keyOf(now)
	if ended then
		track:Stop(0)
		return
	end
	track.TimePosition = position
	run.wrote = position
end

-- the distance from a to b on the track, a looped one's taken round the loop
local function apart(rec: Rec, length: number, a: number, b: number): number
	local off = math.abs(a - b)
	if rec.looped then
		off %= length
		off = math.min(off, length - off)
	end
	return off
end

-- whether the playing track reads at its place on rec's clock now (within deps.jump of the clock, times the record's
-- rate, in track seconds) and moved off the value the placing wrote by over half the frame's advance (a write read
-- back unmoved is not yet kept: the track has not started); a one-shot over is (its own end stops it)
local function atPlace(run: Run, rec: Rec, track: AnimationTrack, t: number, now: Now): boolean
	local length = track.Length
	local position, ended = run.deps.at(rec, t, length)
	if ended then
		return true
	end
	local read = track.TimePosition
	local advance = now.dt * math.abs(track.Speed)
	return apart(rec, length, read, position) <= run.deps.jump * math.abs(rec.rate)
		and apart(rec, length, read, run.wrote) > advance / 2
end

-- a placing not yet seen to land (the header's rule): landed once the track reads at its place, moved off the write,
-- else placed again; a paused song lands it as it is (the song's seconds stand while the loop plays on)
local function checkLanded(run: Run, rec: Rec, track: AnimationTrack, now: Now)
	local t = clockOf(run, rec, now)
	if t == nil or not track.IsPlaying then
		return
	end
	local heard = now.heard
	if (rec.clock == run.deps.music and heard ~= nil and heard.paused) or atPlace(run, rec, track, t, now) then
		run.landed = true
	else
		run.placed = false
	end
end

-- what a waiting record does now: START it, WAIT, or DROP it (a one-shot whose track does not load or that is over
-- once its Length has loaded); a looped one starts once due, a one-shot once due and loaded
local START, WAIT, DROP = 1, 2, 3
local function fate(run: Run, rec: Rec, now: Now): number
	if not due(run, rec, now) then
		return WAIT
	elseif rec.looped then
		return START
	end
	local track = run.deps.load(rec.id)
	local t = clockOf(run, rec, now)
	if track == nil or t == nil then
		return DROP
	elseif track.Length <= 0 then
		return WAIT
	end
	local _, ended = run.deps.at(rec, t, track.Length)
	return if ended then DROP else START
end

-- starts the waiting records that are due, oldest first; the others wait on
local function startDue(run: Run, now: Now)
	local waiting = run.waiting
	local i = 1
	while i <= #waiting do
		local rec = waiting[i]
		local f = fate(run, rec, now)
		if f == WAIT then
			i += 1
		else
			table.remove(waiting, i)
			if f == START then
				start(run, rec, now)
			end
		end
	end
end

-- marks the playing record for placing again when its clock jumped (the header's rule)
local function watchJump(run: Run, rec: Rec, now: Now)
	local t = clockOf(run, rec, now)
	local last = run.last
	run.last = t
	if t == nil or last == nil then
		return
	end
	local heard = now.heard
	local rate = 1
	if rec.clock == run.deps.music and heard ~= nil then
		if heard.paused then
			return
		end
		rate = NpcAnimLock.songSpeed(heard)
	end
	if math.abs((t - last) - now.dt * rate) > run.deps.jump then
		run.placed = false
	end
end

function NpcAnimSlotRun.step(run: Run, now: Now)
	if #run.waiting > 0 then
		startDue(run, now)
	end
	local rec, track = run.rec, run.track
	if rec == nil or track == nil then
		return
	end
	local music = rec.clock == run.deps.music
	local key = keyOf(now)
	if music and key ~= run.key then
		run.key = key
		if rec.track == nil or rec.track == key then
			run.placed = false -- the song heard changed to the record's: place it again
		end
	end
	watchJump(run, rec, now)
	if run.placed and not run.landed then
		checkLanded(run, rec, track, now)
	end
	if not run.placed then
		place(run, rec, track, now)
	end
	if not track.IsPlaying then
		return
	end
	local lock = run.deps.lock
	if music and lock ~= nil and lock(track, rec, now.heard) then
		return
	end
	local speed = speedOf(run, rec, now)
	if track.Speed ~= speed then
		track:AdjustSpeed(speed)
	end
end

function NpcAnimSlotRun.live(run: Run): boolean
	local rec, track = run.rec, run.track
	return rec ~= nil and track ~= nil and (rec.looped or track.IsPlaying)
end

return table.freeze(NpcAnimSlotRun)
