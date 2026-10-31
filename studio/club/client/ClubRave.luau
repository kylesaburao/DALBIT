-- ECLIPSE's rave (brief 18 item 21, README "ECLIPSE rave"): the pure half of the rave lighting, plain numbers, strings and
-- tables, so ReplicatedStorage.DalbitClub.RaveRig drives the rig from it on each client and the offline tests
-- (studio/club/tests/rave.luau) drive it frame by frame.
--   ClubRave.params(attrs)      -- the rave's values from ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Rave,
--                               -- published as Rave_<Name> and Rave_<Level>_<Name>), or nil until every one is there
--   ClubRave.hardSet(list)      -- the hard tracks' keys (a comma-joined list) as a set
--   ClubRave.level(track, hard, event, cue, calm)
--                               -- Normal, Club, Rave or Event: Normal under a cue other than Music or with reduce
--                               -- motion on, Event while the event mode is on, Rave for a hard track, else Club
--   ClubRave.scope(level, P)    -- what RaveRig asks ClubRig for at a level: nothing at Normal, the loop alone at Club
--                               -- (P.OwnLoop), the loop and the lasers with the beat flashes at Rave and Event (P.OwnAll)
--   ClubRave.drive(scope, answer, asked, hookWait, P)
--                               -- how to write, given what ClubRig answered: "none" (nothing asked, or the loop asked
--                               -- of a ClubRig without the hook: ClubRig's show), "wait" (asked, no answer yet), "own"
--                               -- (ClubRig answers the scope) or "over" (the lasers and loop asked, no answer after
--                               -- hookWait seconds: a ClubRig without the hook; write after it)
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
--   ClubRave.partition(g, n, key, gmin, gmax)
--                               -- splits a unit's n beams into runs of gmin..gmax beams (fills g.start, g.size; the
--                               -- split drawn from key), returns how many
--   ClubRave.lasers(s, P, n)    -- this frame's lasers (fills s's beam arrays for a unit of n beams)
--   ClubRave.beam(s, i, k, n)   -- laser unit i's beam k of n in state s: how lit (0..1), its yaw (-1..1 of the span
--                               -- either side of the unit's aim), its tilt (0..1, from LaserRise to LaserTilt) and
--                               -- whether it takes the accent (else white)
-- The room's accent (s.accent, Violet or Red, and s.allRed) is decided in ClubRave.frame, the one source RaveRig,
-- ClubRig's wash (through RaveRig's rig attributes) and HaloShow's loop all follow.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRave. Mirror of studio/club/client/ClubRave.luau in the project folder.
local ClubRave = {}

ClubRave.NORMAL, ClubRave.CLUB, ClubRave.RAVE, ClubRave.EVENT = "Normal", "Club", "Rave", "Event"
-- ClubRig's default cue: the rave runs under it only (the staff's other cues stay ClubRig's)
ClubRave.MUSIC = "Music"
-- the prefix of the rave's attributes on ReplicatedStorage.ClubLife (Kit.ClubLife's publishing loop)
ClubRave.PREFIX = "Rave_"
-- the values every level carries (Kit.ClubLife.Rave.Levels) and the shared ones (Kit.ClubLife.Rave)
ClubRave.LEVEL_KEYS = {
	"LaserWidth", "LaserT", "LaserBrightness", "SweepScale", "SweepBeats", "TiltBeats", "PulseBeats",
	"LowFireBeats", "DropFanBeats", "FlashEvery", "FlashBeats", "RampDoublings", "FlashBoost", "Looks", "Density",
	"SpeedSteps", "Cap", "LitFloor", "LowShare", "LookBars", "Accent", "DropAccent", "DropPhrases", "AccentFixtures",
}
ClubRave.SHARED_KEYS = {
	"Hard", "Own", "Yield", "Flash", "OwnLoop", "OwnAll", "ColorSteps", "PhraseBeats", "RampBeats", "HookWait",
	"OnsetSlowest", "NominalBeat", "BarBeats", "GroupMin", "GroupMax", "GroupSpacing", "LooksAtOnce", "PeakAllBeats",
	"RedLight", "RedLens", "AccentAttr", "AccentLensAttr", "ClubAccents", "ClubFixtures", "PeakRedBeats", "AccentLit",
	"ClubLaserColor", "ClubLaserTone",
}
-- the room's accents (one at a time, with white), the Club lasers' colours, and the fixtures that take the accent
ClubRave.VIOLET, ClubRave.RED = "Violet", "Red"
ClubRave.ACCENTS = { Violet = true, Red = true }
ClubRave.CLUB_LASER = { Accent = true, White = true, Blue = true }
ClubRave.FIXTURES = { Wash = true, Lasers = true, Halo = true }
-- the lasers' looks. Each unit's beams move in groups (runs of GroupMin..GroupMax beams, a new split each look): a
-- group's beams share their on and off, angle and motion, GroupSpacing apart round the group's angle, and each group
-- has its own phase, sweep period (SweepBeats halved or doubled up to SpeedSteps times) and direction. The second unit
-- mirrors the first. A look holds LookBars bars; LooksAtOnce looks run at once, the groups taking them in turn:
--   cross      lit, swinging wide, so the two units' beams cross between them
--   fan        lit, each group opening out from the aim to its place in the fan and closing again
--   alternate  the groups lit a beat each in turn, each sweeping its own way
--   scan       about half the groups swinging, the rest lit and holding still at their place
--   stabs      on each beat about Density of the groups fire together and fall over PulseBeats
--   chase      one group lit at a time, a beat each, across the fan
-- Every start, stop and stab falls on a beat and every turn on a beat or half-beat; at most Cap of a unit's beams are
-- lit at once (the groups the beat ranks first), all of them only through PeakAllBeats of a peak drop.
ClubRave.LASER_LOOKS = { cross = true, fan = true, alternate = true, scan = true, stabs = true, chase = true }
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
		L.looks = string.split(L.Looks, ",")
		for _, look in L.looks do
			if not ClubRave.LASER_LOOKS[look] then
				return nil
			end
		end
		L.fixtures = ClubRave.hardSet(L.AccentFixtures)
		if not (ClubRave.ACCENTS[L.Accent] and ClubRave.ACCENTS[L.DropAccent]) then
			return nil
		end
		P.levels[level] = L
	end
	P.clubAccents = string.split(P.ClubAccents, ",")
	for _, a in P.clubAccents do
		if not ClubRave.ACCENTS[a] then
			return nil
		end
	end
	P.clubFixtures = ClubRave.hardSet(P.ClubFixtures)
	if not ClubRave.CLUB_LASER[P.ClubLaserColor] then
		return nil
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
	return ClubRave.CLUB
end

function ClubRave.scope(level: string, P: Params): string?
	if level == ClubRave.NORMAL then
		return nil
	elseif level == ClubRave.CLUB then
		return P.OwnLoop
	end
	return P.OwnAll
end

function ClubRave.drive(scope: string?, answer: any, asked: number, hookWait: number, P: Params): string
	if scope == nil then
		return "none"
	elseif answer == scope then
		return "own"
	elseif asked >= hookWait then
		return scope == P.OwnAll and "over" or "none"
	end
	return "wait"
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
	section: string, dropAt: number?, dropAge: number, breakAge: number, buildProgress: number, buildBeats: number,
	beatsToDrop: number, peak: boolean,
}

function ClubRave.newSection(): Section
	return { section = ClubRave.MAIN, dropAt = nil, dropAge = math.huge, breakAge = math.huge, buildProgress = 0,
		buildBeats = 1, beatsToDrop = math.huge, peak = false }
end

-- sec from the cue map's cues (ClubCues.parse's, in time order; a cue's peak is true for a drop flagged "peak") at
-- pos: a drop starts a drop section, a burst inside one starts it again (its fan and flashes; a burst in a break is
-- left out, so the build into the next drop still runs), a break starts a break; the build is the ramp into the next drop, from the last
-- build cue between the break and it, else rampBeats beats before it (never before the break), buildProgress running
-- 0 to 1 across it and reaching 1 on the drop's time, buildBeats its whole length in beats (rampBeats outside one);
-- beatsToDrop the beats to the next drop (math.huge with none ahead)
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
	sec.buildBeats = rampBeats
	sec.beatsToDrop = nextDrop and (nextDrop.t - pos) / beatLen or math.huge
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
			sec.buildBeats = (nextDrop.t - start) / beatLen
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
	sec.buildBeats = 1
	sec.beatsToDrop = math.huge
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
-- odd ones (the chases and waves reverse each phrase); lsec is the section on the half-beat grid for the lasers
-- (sec where none is given); flashKey is the beat (counted from the drop) of a head and strobe flash, or nil. At Club
-- (no lasers, no beat flashes: P.levels has no Club) only the loop's state is filled
function ClubRave.frame(s: { [string]: any }, P: Params, level: string, b: number, beatLen: number, sec: Section,
	swell: number, base: number, phraseBase: number, lsec: Section?)
	local pb = P.PhraseBeats
	local rel = b - base
	local L = P.levels[level]
	if L and sec.peak and sec.section == ClubRave.DROP then
		L = P.levels[ClubRave.EVENT]
	end
	s.level, s.L, s.b, s.beatLen = level, L, b, beatLen
	s.beatsPerPhrase = pb
	s.phrase = phraseBase + math.floor(rel / pb)
	s.beat = rel % pb
	s.dir = s.phrase % 2 == 0 and 1 or -1
	s.section, s.buildProgress, s.dropAge, s.breakAge, s.peak = sec.section, sec.buildProgress, sec.dropAge,
		sec.breakAge, sec.peak
	s.buildBeats, s.beatsToDrop = sec.buildBeats, sec.beatsToDrop
	s.reduceMotion, s.swell = false, swell
	-- the room's accent: at Club the ClubAccents a phrase each; at Rave and Event the level's Accent, its DropAccent
	-- from a drop to the DropPhrases-th phrase change after it; allRed through a peak drop's first PeakRedBeats beats
	local levelValues = P.levels[level]
	if level == ClubRave.CLUB or not levelValues then
		s.accent = P.clubAccents[s.phrase % #P.clubAccents + 1]
		s.allRed = false
	else
		local since = math.huge
		if sec.dropAge < math.huge then
			since = s.phrase - (phraseBase + math.floor((b - sec.dropAge - base) / pb + 1e-6))
		end
		s.accent = since < levelValues.DropPhrases and levelValues.DropAccent or levelValues.Accent
		s.allRed = sec.peak and sec.dropAge < P.PeakRedBeats
		if s.allRed then
			s.accent = ClubRave.RED
		end
	end
	if not L then
		s.flashKey = nil
		return s
	end
	local ls = lsec or sec
	s.lsection, s.ldropAge, s.lbuildProgress, s.lpeak = ls.section, ls.dropAge, ls.buildProgress, ls.peak
	local age = math.floor(sec.dropAge)
	s.flashKey = sec.section == ClubRave.DROP and sec.dropAge < L.FlashBeats and age % L.FlashEvery == 0 and age or nil
	return s
end

-- a step's pulse: full on the step, falling over PulseBeats beats
local function pulse(L, since: number): number
	return math.exp(-since / L.PulseBeats)
end

-- a share 0..1 from two integers
local function share(a: number, b: number): number
	return hash(a, b) / 2 ^ 31
end

-- a triangle wave, -1..1, turning where x is a whole or a half
local function tri(x: number): number
	local f = x % 1
	return f < 1 / 2 and 4 * f - 1 or 3 - 4 * f
end

function ClubRave.partition(g: { start: { number }, size: { number } }, n: number, key: number, gmin: number,
	gmax: number): number
	local count, at = 0, 1
	while at <= n do
		local left = n - at + 1
		local size = gmin + hash(key, count) % (gmax - gmin + 1)
		if left <= gmax and (left < gmin * 2 or size >= left) then
			size = left
		elseif left - size < gmin then
			size = left - gmin
		end
		count += 1
		g.start[count], g.size[count] = at, size
		at += size
	end
	return count
end

-- the arrays a state's lasers are written into, made once
local function arrays(s)
	if not s.beamG then
		s.beamG, s.beamYaw, s.beamTilt, s.groupOf, s.beamAccent = {}, {}, {}, {}, {}
		s.groups = { start = {}, size = {}, look = {}, on = {}, g = {}, accent = {} }
	end
end

function ClubRave.lasers(s: { [string]: any }, P: Params, n: number)
	arrays(s)
	local L, b, G = s.L, s.b, s.groups
	local beat, peakAll = math.floor(b), false
	-- the look period: LookBars bars of the phrases; its groups and its looks
	local lookPhrases = L.LookBars * P.BarBeats / P.PhraseBeats
	local period = math.floor(s.phrase / lookPhrases)
	local count = ClubRave.partition(G, n, period, P.GroupMin, P.GroupMax)
	s.groupCount, s.lookPeriod = count, period
	local nLooks = #L.looks
	for gi = 1, count do
		G.look[gi] = L.looks[(period * P.LooksAtOnce + (gi - 1) % P.LooksAtOnce) % nLooks + 1]
	end
	-- the build's ramp halves the sweep's period RampDoublings times into the drop
	local doublings = s.lsection == ClubRave.BUILD
		and math.min(math.floor(s.lbuildProgress * (L.RampDoublings + 1)), L.RampDoublings) or 0
	local env = 1 / 2 + pulse(L, b - beat) / 2
	local lit = 0
	for gi = 1, count do
		local start, size = G.start[gi], G.size[gi]
		local place = n > 1 and 2 * (start + (size - 1) / 2 - 1) / (n - 1) - 1 or 0
		-- the group's own phase (on the half-beat grid), sweep period (whole beats) and direction
		local r = hash(gi, period + 1) % (2 * L.SpeedSteps + 1) - L.SpeedSteps
		local P2 = math.max(1, math.floor(L.SweepBeats * 2 ^ r / 2 ^ doublings))
		local off = math.floor(share(gi, period) * P2 * 2) / 2
		local dir = (share(gi + n, period) < 1 / 2 and 1 or -1) * s.dir
		local swing = dir * tri((b + off) / P2)
		local tiltOff = math.floor(share(gi + 2 * n, period) * L.TiltBeats * 2) / 2
		local tilt = (1 + tri((b + tiltOff) / L.TiltBeats)) / 2
		local look = G.look[gi]
		local on, g, angle = false, 1, place
		if s.lsection == ClubRave.DROP then
			if s.lpeak and s.ldropAge < P.PeakAllBeats then
				on, peakAll, angle = true, true, place / 2 + swing / 2
			elseif s.ldropAge < L.DropFanBeats then
				on, g, angle = true, env, place / 2 + swing / 2
			elseif look == "cross" then
				on, angle = true, place / 4 + swing * 3 / 4
			elseif look == "fan" then
				on, angle = true, place * (1 + tri((b + off) / P2)) / 2
			elseif look == "alternate" then
				on, angle = (gi + beat) % 2 == 0, place / 3 + swing * 2 / 3
			elseif look == "scan" then
				on = true
				angle = share(gi, period + 2) < 1 / 2 and place / 4 + swing * 3 / 4 or place
			elseif look == "stabs" then
				on, g, angle = share(gi, beat) < L.Density, env, place / 2 + swing / 2
			else
				on = beat % count == (s.dir > 0 and gi - 1 or count - gi)
				angle = place * 2 / 3 + swing / 3
			end
		elseif s.lsection == ClubRave.BUILD then
			on = share(gi, beat) < L.Density * (1 + s.lbuildProgress) / 2
			g, angle = env * (1 + s.lbuildProgress) / 2, place / 2 + swing / 2
		elseif L.LowFireBeats > 0 then
			on = beat % L.LowFireBeats == 0 and share(gi, beat) < L.LowShare
			g, angle = env, place / 2 + swing / 2
		end
		-- the group's colour this look period: the accent for about AccentLit of the groups, else white; all accent
		-- through a peak's red
		G.on[gi], G.g[gi] = on, g
		G.accent[gi] = s.allRed or share(gi, period + 3 * n) < P.AccentLit
		if on then
			lit += size
		end
		for m = 0, size - 1 do
			local k = start + m
			s.groupOf[k] = gi
			s.beamYaw[k] = math.clamp(angle + (m - (size - 1) / 2) * P.GroupSpacing, -1, 1)
			s.beamTilt[k] = tilt
		end
	end
	-- the cap: the lit groups the beat ranks first, while they fit (all of them only on a peak drop's first beats)
	local cap = peakAll and n or math.max(math.round(L.Cap * n), P.GroupMax)
	while lit > cap do
		local worst, rank = nil, -1
		for gi = 1, count do
			local h = share(gi, beat + n * n)
			if G.on[gi] and h > rank then
				worst, rank = gi, h
			end
		end
		G.on[worst] = false
		lit -= G.size[worst]
	end
	s.litShare = lit / n
	for k = 1, n do
		local gi = s.groupOf[k]
		s.beamG[k] = G.on[gi] and G.g[gi] or 0
		s.beamAccent[k] = G.accent[gi]
	end
end

function ClubRave.beam(s: { [string]: any }, i: number, k: number, n: number): (number, number, number, boolean)
	-- the second unit mirrors the first: its beam k is the first's beam n + 1 - k, turned the other way, in its colour
	if i % 2 == 0 then
		local m = n + 1 - k
		return s.beamG[m], -s.beamYaw[m], s.beamTilt[m], s.beamAccent[m]
	end
	return s.beamG[k], s.beamYaw[k], s.beamTilt[k], s.beamAccent[k]
end

return table.freeze(ClubRave)
