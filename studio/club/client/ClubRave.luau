-- ECLIPSE's rave (brief 18 item 21, README "ECLIPSE rave"): the pure half of the rave lighting, plain numbers, strings and
-- tables, so ReplicatedStorage.DalbitClub.RaveRig drives the rig from it on each client and the offline tests
-- (studio/club/tests/rave.luau) drive it frame by frame.
--   ClubRave.params(attrs)      -- the rave's values from ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Rave,
--                               -- published as Rave_<Name> and Rave_<Level>_<Name>), or nil until every one is there
--   ClubRave.hardSet(list)      -- the hard tracks' keys (a comma-joined list) as a set
--   ClubRave.level(track, hard, event, cue, calm)
--                               -- Normal, Rave or Event: Normal under a cue other than Music or with reduce motion on,
--                               -- Event while the event mode is on, Rave for a hard track, else Normal
--   ClubRave.drive(level, yielded, asked, hookWait)
--                               -- whether to ask ClubRig for the rig, and how to write: "none" (Normal: ClubRig's
--                               -- show), "wait" (asked, no answer yet), "own" (ClubRig yields) or "over" (no answer
--                               -- after hookWait seconds of asking: a ClubRig without the hook; write after it)
--   ClubRave.anchor(cues)       -- the beat grid's anchor: the first drop's time, or 0 (the track's start)
--   ClubRave.tempoBeat(bpm, maxRate)
--                               -- the grid's beat length, in seconds: a beat at bpm, counted half time (and again)
--                               -- while it would come more than maxRate times a second
--   ClubRave.newOnsets(beatLen), ClubRave.onset(c, now, slowest, fastest), ClubRave.onsetBeats(c, now),
--   ClubRave.reanchor(c, now)   -- the fallback clock on ClubRig's Beat onsets (a track with no published tempo)
-- Every beat the rave counts comes at most FlashMaxRate (the user's flash cap) a second, so the loop's and the lasers'
-- once-a-beat flashes and pumps keep under it at any tempo: a faster track is counted half time.
--   ClubRave.section(sec, cues, pos, beatLen, rampBeats)
--                               -- where pos stands in a track's cue map (fills sec)
--   ClubRave.detected(sec, now, dropAt, bursting, beatLen)
--                               -- the same from ClubRig's loudness detector (a track with no map)
--   ClubRave.frame(s, P, level, b, beatLen, sec, swell, base, phraseBase)
--                               -- this frame's state (fills s): the clock, the section, the level's values
--   ClubRave.beam(s, i, k, n)   -- how lit (0..1) laser i's beam k of n is in state s
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRave. Mirror of studio/club/client/ClubRave.luau in the project folder.
local ClubRave = {}

local TURN = 2 * math.pi -- a full turn, in radians

ClubRave.NORMAL, ClubRave.RAVE, ClubRave.EVENT = "Normal", "Rave", "Event"
-- ClubRig's default cue: the rave runs under it only (the staff's other cues stay ClubRig's)
ClubRave.MUSIC = "Music"
-- the prefix of the rave's attributes on ReplicatedStorage.ClubLife (Kit.ClubLife's publishing loop)
ClubRave.PREFIX = "Rave_"
-- the values every level carries (Kit.ClubLife.Rave.Levels) and the shared ones (Kit.ClubLife.Rave)
ClubRave.LEVEL_KEYS = {
	"LaserWidth", "LaserT", "LaserBrightness", "SweepScale", "SweepBeats", "TiltBeats", "ChaseSteps", "PulseBeats",
	"LowFireBeats", "DropFanBeats", "FlashEvery", "FlashBeats", "RampDoublings", "FlashBoost",
}
ClubRave.SHARED_KEYS = {
	"Hard", "Own", "Yield", "Flash", "PhraseBeats", "RampBeats", "HookWait", "OnsetSlowest", "NominalBeat",
}
-- the laser patterns, one per phrase in turn: all beams on the step, a chase across the fan (mirrored on the second
-- laser), odd and even beams in turn, one beam at random per laser, the two lasers in turn
ClubRave.LASER_PATTERNS = { "fan", "chase", "alternate", "random", "split" }
-- the sections: a drop (from a drop or burst until the next break), a break (from a break until the build), a build
-- (the ramp into a mapped drop) and main (no map information)
ClubRave.DROP, ClubRave.BREAK, ClubRave.BUILD, ClubRave.MAIN = "drop", "break", "build", "main"

export type Params = { [string]: any, levels: { [string]: { [string]: number } } }

function ClubRave.params(attrs: { [string]: any }): Params?
	local P = { levels = {} }
	for _, k in ClubRave.SHARED_KEYS do
		local v = attrs[ClubRave.PREFIX .. k]
		if v == nil then
			return nil
		end
		P[k] = v
	end
	for _, level in { ClubRave.RAVE, ClubRave.EVENT } do
		local L = {}
		for _, k in ClubRave.LEVEL_KEYS do
			local v = attrs[ClubRave.PREFIX .. level .. "_" .. k]
			if v == nil then
				return nil
			end
			L[k] = v
		end
		P.levels[level] = L
	end
	P.hard = ClubRave.hardSet(P.Hard)
	return P
end

function ClubRave.hardSet(list: string): { [string]: boolean }
	local set = {}
	for key in string.gmatch(list, "[^,]+") do
		set[key] = true
	end
	return set
end

function ClubRave.level(track: string?, hard: { [string]: boolean }, event: boolean, cue: string?, calm: boolean): string
	if (cue or ClubRave.MUSIC) ~= ClubRave.MUSIC or calm then
		return ClubRave.NORMAL
	elseif event then
		return ClubRave.EVENT
	elseif track and hard[track] then
		return ClubRave.RAVE
	end
	return ClubRave.NORMAL
end

function ClubRave.drive(level: string, yielded: boolean, asked: number, hookWait: number): (boolean, string)
	if level == ClubRave.NORMAL then
		return false, "none"
	elseif yielded then
		return true, "own"
	elseif asked >= hookWait then
		return true, "over"
	end
	return true, "wait"
end

function ClubRave.tempoBeat(bpm: number, maxRate: number): number
	local len = 60 / bpm
	while len < 1 / maxRate do
		len *= 2
	end
	return len
end

function ClubRave.anchor(cues: { { t: number, kind: string } }): number
	for _, c in cues do
		if c.kind == "drop" then
			return c.t
		end
	end
	return 0
end

-- the onset clock: count (onsets so far), last (the last onset's time), len (the beat's length: the last onset gap
-- under `slowest`, else as it was), base (the beats at the last re-anchor), phrases (the phrase count at it). An onset
-- under `fastest` (1 / FlashMaxRate) after the last one counted is not counted, so a fast track counts half time
export type Onsets = { count: number, last: number?, len: number, base: number, phrases: number }

function ClubRave.newOnsets(beatLen: number): Onsets
	return { count = 0, last = nil, len = beatLen, base = 0, phrases = 0 }
end

function ClubRave.onset(c: Onsets, now: number, slowest: number, fastest: number)
	if c.last and now - c.last < fastest then
		return
	end
	if c.last and now - c.last <= slowest then
		c.len = now - c.last
	end
	c.last = now
	c.count += 1
end

-- the beats so far: whole onsets, and the way through the next by the beat's length (held at the next whole beat
-- until its onset comes), so the count never runs backward
function ClubRave.onsetBeats(c: Onsets, now: number): number
	return c.count + (c.last and math.min((now - c.last) / c.len, 1) or 0)
end

-- a drop: a new phrase starts now
function ClubRave.reanchor(c: Onsets, now: number, phraseBeats: number)
	local b = ClubRave.onsetBeats(c, now)
	c.phrases += math.floor((b - c.base) / phraseBeats) + 1
	c.base = b
end

export type Section = {
	section: string, dropAt: number?, dropAge: number, breakAge: number, buildProgress: number, peak: boolean,
}

function ClubRave.newSection(): Section
	return { section = ClubRave.MAIN, dropAt = nil, dropAge = math.huge, breakAge = math.huge, buildProgress = 0,
		peak = false }
end

-- sec from the cue map's cues (ClubCues.parse's, in time order; a cue's peak is true for a drop flagged "peak") at
-- pos: a drop starts a drop section, a burst inside one starts it again (its fan and flashes; a burst in a break is
-- left out, so the build into the next drop still runs), a break starts a break; the build is the ramp into the next drop, from the last
-- build cue between the break and it, else rampBeats beats before it (never before the break), buildProgress running
-- 0 to 1 across it and reaching 1 on the drop's time
function ClubRave.section(sec: Section, cues: { any }, pos: number, beatLen: number, rampBeats: number)
	local drop, brk, nextDrop, build = nil, nil, nil, nil
	for _, c in cues do
		if c.t <= pos then
			if c.kind == "drop" or (c.kind == "burst" and drop and (not brk or drop.t >= brk.t)) then
				drop = c
			elseif c.kind == "break" then
				brk = c
			elseif c.kind == "build" then
				build = c
			end
		elseif c.kind == "drop" then
			nextDrop = c
			break
		elseif c.kind == "build" then
			build = c
		end
	end
	sec.dropAt = drop and drop.t
	sec.dropAge = drop and (pos - drop.t) / beatLen or math.huge
	sec.breakAge = brk and (pos - brk.t) / beatLen or math.huge
	sec.peak = drop ~= nil and drop.peak == true
	sec.buildProgress = 0
	if drop and (not brk or drop.t >= brk.t) then
		sec.section = ClubRave.DROP
		return
	end
	if nextDrop then
		-- the build cue counts only after the last drop or break
		local after = math.max(drop and drop.t or -math.huge, brk and brk.t or -math.huge)
		local start = build and build.t > after and build.t < nextDrop.t and build.t
			or math.max(nextDrop.t - rampBeats * beatLen, after)
		if pos >= start then
			sec.section = ClubRave.BUILD
			sec.buildProgress = math.clamp((pos - start) / math.max(nextDrop.t - start, 1e-9), 0, 1)
			return
		end
	end
	sec.section = brk and ClubRave.BREAK or ClubRave.MAIN
end

function ClubRave.detected(sec: Section, now: number, dropAt: number?, bursting: boolean, beatLen: number)
	sec.dropAt = dropAt
	sec.dropAge = dropAt and (now - dropAt) / beatLen or math.huge
	sec.breakAge = math.huge
	sec.peak = false
	sec.buildProgress = 0
	sec.section = bursting and ClubRave.DROP or ClubRave.MAIN
end

-- a hash of two integers to 0 .. 2^31 - 1, the same on every client
local function hash(a: number, b: number): number
	local x = bit32.bxor((a * 73856093) % 2 ^ 32, (b * 19349663) % 2 ^ 32)
	return (x * 83492791) % 2 ^ 31
end
ClubRave.hash = hash

-- the state for a frame. b is the beats since the clock's anchor (base and phraseBase: the onset clock's re-anchor and
-- its phrase count; 0 for the tempo grid), so phrase = phraseBase + floor((b - base) / PhraseBeats) and beat the beats
-- into it. The level's values L are the next level's through a peak drop's section. dir is +1 on even phrases and -1 on
-- odd ones (the chases and waves reverse each phrase); the laser pattern changes each phrase; sweep (-1..1) and tilt
-- (0..1) run on the beat; flashKey is the beat (counted from the drop) of a head and strobe flash, or nil
function ClubRave.frame(s: { [string]: any }, P: Params, level: string, b: number, beatLen: number, sec: Section,
	swell: number, base: number, phraseBase: number)
	local pb = P.PhraseBeats
	local rel = b - base
	local bump = sec.peak and sec.section == ClubRave.DROP
	local L = P.levels[bump and ClubRave.EVENT or level]
	s.level, s.L, s.b, s.beatLen = level, L, b, beatLen
	s.beatsPerPhrase = pb
	s.phrase = phraseBase + math.floor(rel / pb)
	s.beat = rel % pb
	s.dir = s.phrase % 2 == 0 and 1 or -1
	s.section, s.buildProgress, s.dropAge, s.breakAge, s.peak = sec.section, sec.buildProgress, sec.dropAge,
		sec.breakAge, sec.peak
	s.reduceMotion, s.swell = false, swell
	s.laserPattern = ClubRave.LASER_PATTERNS[s.phrase % #ClubRave.LASER_PATTERNS + 1]
	s.sweep = math.sin(TURN * b / L.SweepBeats)
	s.tilt = (1 - math.cos(TURN * b / L.TiltBeats)) / 2
	local age = math.floor(sec.dropAge)
	s.flashKey = sec.section == ClubRave.DROP and sec.dropAge < L.FlashBeats and age % L.FlashEvery == 0 and age or nil
	return s
end

-- a step's pulse: full on the step, falling over PulseBeats beats
local function pulse(L, since: number): number
	return math.exp(-since / L.PulseBeats)
end

function ClubRave.beam(s: { [string]: any }, i: number, k: number, n: number): number
	local L, b = s.L, s.b
	if s.section == ClubRave.DROP then
		if s.dropAge < L.DropFanBeats then
			-- the drop: the whole fan on each beat
			return pulse(L, s.dropAge % 1)
		end
		local steps = L.ChaseSteps
		local step = math.floor(b * steps)
		local env = pulse(L, (b * steps - step) / steps)
		local p = s.laserPattern
		local lit
		if p == "fan" then
			lit = true
		elseif p == "chase" then
			local at = step % n
			local beamAt = s.dir > 0 and at + 1 or n - at
			lit = (i % 2 == 1 and beamAt or n + 1 - beamAt) == k
		elseif p == "alternate" then
			lit = (k + step) % 2 == 0
		elseif p == "random" then
			lit = hash(step, i) % n + 1 == k
		else
			lit = (i + step) % 2 == 0
		end
		return lit and env or 0
	elseif s.section == ClubRave.BUILD then
		-- the ramp: a chase that doubles its speed RampDoublings times and brightens to the drop
		local steps = L.ChaseSteps * 2 ^ math.min(math.floor(s.buildProgress * (L.RampDoublings + 1)), L.RampDoublings)
		local step = math.floor(b * steps)
		local at = step % n
		local beamAt = s.dir > 0 and at + 1 or n - at
		local lit = (i % 2 == 1 and beamAt or n + 1 - beamAt) == k
		return lit and pulse(L, (b * steps - step) / steps) * s.buildProgress or 0
	elseif L.LowFireBeats > 0 then
		-- between drops: a single beam at random per laser every LowFireBeats beats
		local step = math.floor(b / L.LowFireBeats)
		return hash(step, i) % n + 1 == k and pulse(L, b - step * L.LowFireBeats) or 0
	end
	return 0
end

return table.freeze(ClubRave)
