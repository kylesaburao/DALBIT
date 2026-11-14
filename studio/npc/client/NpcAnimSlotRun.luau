--!strict
-- One slot of one NPC body on a client (brief 61 item 242): plays the records its server publishes in that slot
-- (NpcAnimNames.SlotAttr: Act, Over, Pose, Walk's id aside, Shot) on this client's own clock, so every viewer sees each
-- body timed on what it hears. Pure: the Roblox calls (loading a track, its priority) and the shared modules
-- (NpcAnimPlace) are passed in, so the offline test drives it with stand-in tracks; a track here is an AnimationTrack in
-- the place, a table with the same members offline.
--   NpcAnimSlotRun.new(deps, shots) -> Run  -- a slot that plays nothing; shots: the Shot slot, whose one-shots go on
--                                           -- when the next starts (the others' previous track stops at the new fade)
--   NpcAnimSlotRun.set(run, rec?)           -- the slot's attribute changed: rec (decoded) waits to start; nil stops
--                                           -- the slot's track at the last record's fade (deps.fade without one)
--   NpcAnimSlotRun.step(run, now)           -- each frame: starts a waiting record once it is due, places a started
--                                           -- track once its Length has loaded, and keeps its speed
--   NpcAnimSlotRun.live(run) -> boolean     -- whether the slot plays a record now: a looped one until stopped, a
--                                           -- one-shot while its track plays (the gait stands aside for a live Act)
-- The hold rule (one for both clocks): a record waits, the slot's previous track playing on, until its clock can be read
-- (now.heard for a Music record: the venue's song is heard), its track is the song heard (a Music record's track field,
-- when given) and NpcAnimPlace.startsIn is 0 or less; a one-shot waits too until its track's Length has loaded, and
-- one already over by then (a late join, a body streamed in) is dropped unplayed. Then its track (deps.load, cached by
-- the caller) is set up (deps.setup: looped and priority), plays at its fade and weight (1 when nil) and is placed at
-- NpcAnimPlace.at once its Length reads above 0 (a looped one's at once, its place when it loads). A looped track whose id
-- is the playing one goes on and is placed afresh (a republish on a new key or rate); a one-shot replays. A Music
-- record is placed again when the song heard changes to its track (a listener reaching the new song, a seek).
-- Speed: a Music record at rate x the heard speed (song seconds per real second; its rate is track seconds per song
-- second), a Server one at rate. deps.lock, when given, may take a playing Music record's speed instead (the beat lock,
-- NpcAnimLock: it returns true when it set the speed). A speed is written only when it changes.
-- Now: server (ListenerClock.now(): a Server record's clock) and heard (the body's venue's music on this client,
-- NpcAnimLock.Heard: its key, its song seconds on this client's clock and its speed; nil when none is heard).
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

export type Now = { server: number, heard: Heard? }

export type Deps = {
	-- NpcAnimPlace's startsIn and at
	startsIn: (rec: Rec, now: number) -> number,
	at: (rec: Rec, now: number, length: number) -> (number, boolean),
	music: string, -- NpcAnimNames.Clock.Music
	load: (id: number) -> AnimationTrack?, -- the body's track for id, nil when it does not load (the caller warns)
	setup: (track: AnimationTrack, rec: Rec) -> (), -- Looped and Priority from rec
	lock: ((track: AnimationTrack, rec: Rec, heard: Heard?) -> boolean)?,
	fade: number, -- a stop's fade when the record names none (Kit.Npc.Fade)
}

export type Run = {
	deps: Deps,
	shots: boolean,
	rec: Rec?, -- the record playing, its track, whether placed and the song key it was placed on
	track: AnimationTrack?,
	placed: boolean,
	key: string?,
	pending: Rec?,
}

local WEIGHT = 1 -- a record's weight when it names none (AnimationTrack.Play's own default)

function NpcAnimSlotRun.new(deps: Deps, shots: boolean): Run
	return { deps = deps, shots = shots, rec = nil, track = nil, placed = false, key = nil, pending = nil }
end

local function fadeOf(run: Run, rec: Rec?): number
	local fade = if rec ~= nil then rec.fade else nil
	return if fade ~= nil then fade else run.deps.fade
end

function NpcAnimSlotRun.set(run: Run, rec: Rec?)
	if rec ~= nil then
		run.pending = rec
		return
	end
	run.pending = nil
	local track = run.track
	if track ~= nil then
		track:Stop(fadeOf(run, run.rec))
	end
	run.rec, run.track, run.placed, run.key = nil, nil, false, nil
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
	return if rec.clock == run.deps.music and heard ~= nil then rec.rate * heard.speed else rec.rate
end

local function start(run: Run, rec: Rec, now: Now)
	run.pending = nil
	local track = run.deps.load(rec.id)
	if track == nil then
		return -- the slot keeps what it played; deps.load warned
	end
	local old = run.track
	local same = old == track and rec.looped and track.IsPlaying
	if old ~= nil and old ~= track and not run.shots then
		old:Stop(fadeOf(run, rec))
	end
	run.rec, run.track, run.placed, run.key = rec, track, false, keyOf(now)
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
	run.placed, run.key = true, keyOf(now)
	if ended then
		track:Stop(0)
		return
	end
	track.TimePosition = position
end

-- whether a due record starts now: a looped one at once; a one-shot once its Length has loaded, dropped (nothing
-- started) when it does not load or is already over
local function loadedOrLooped(run: Run, rec: Rec, now: Now): boolean
	if rec.looped then
		return true
	end
	local track = run.deps.load(rec.id)
	local t = clockOf(run, rec, now)
	if track == nil or t == nil then
		run.pending = nil
		return false
	elseif track.Length <= 0 then
		return false
	end
	local _, ended = run.deps.at(rec, t, track.Length)
	if ended then
		run.pending = nil
	end
	return not ended
end

function NpcAnimSlotRun.step(run: Run, now: Now)
	local pending = run.pending
	if pending ~= nil and due(run, pending, now) and loadedOrLooped(run, pending, now) then
		start(run, pending, now)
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
