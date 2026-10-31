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
--   ClubRave.partition(g, n, key, gmin, gmax, draw)
--                               -- splits a unit's n beams into runs of gmin..gmax beams (fills g.start, g.size; the
--                               -- split drawn from key, by draw or the hash's low bits), returns how many
--   ClubRave.lasers(s, P, n)    -- this frame's lasers (fills s's beam arrays for a unit of n beams)
--   ClubRave.beam(s, i, k, n)   -- laser unit i's beam k of n in state s: how lit (0..1), its yaw (-1..1 of the span
--                               -- either side of the unit's aim), its tilt (0..1, from LaserRise to LaserTilt) and
--                               -- whether it takes the accent (else white)
--   ClubRave.laserLooks(s, P)   -- the lasers' looks now (a set)
--   ClubRave.coneLook(s, P)     -- the cones' look now (never a laser look) and its look period
--   ClubRave.coneGrid(CL, C, beatLen, fastest)
--                               -- the cones' flash grid: its step in beats, and the steps between a group's flashes
--   ClubRave.conePeak(s, P, CL)  -- the cones' flash peak now (the level's Peak by the track's energy)
--   ClubRave.cones(s, P, n, fastest)
--                               -- this frame's cones (fills s's cone arrays for n places)
--   ClubRave.dj(s, P), ClubRave.cone(s, P, across)
--                               -- the DJ front light (its level and accent) and the level it follows
--   ClubRave.moments(cues, event, C, span), ClubRave.momentAt(list, pos)
--                               -- the cones' special moments in a cue map (each a time and a shape) and the one at pos
--   ClubRave.momentLead(C), ClubRave.momentFactor(ring, heads), ClubRave.momentLap(C, CL, beatLen, factor)
--                               -- the beats a moment's heads move in black before its drop; how much faster than the
--                               -- lap the circle turns the fastest-turning beam; its lap in beats
--   ClubRave.moment(s, P, n, age, shape, fastest, factor), ClubRave.momentAim(C, shape, age, a, lap, sx, sz)
--                               -- a moment's state this frame (its cones' levels, the blend back to ClubRig's scan) and
--                               -- a head's aim in it
--   ClubRave.slew(err, vel, maxRate, accel, dt)
--                               -- one frame of a head axis's motion in a moment (ClubRig's hook): under a rate cap and an
--                               -- acceleration limit
--   ClubRave.hazeField(x0, z0, x1, z1, pit, cell, spread, skip)
--                               -- the silhouette haze's field over the club's plan (brief 18 item 50)
-- The lasers and the cones share the grouping (ClubRave.partition, each its own group sizes), the look schedule (one
-- look list in turn a look period), the density cap and the look names; the room runs LooksAtOnce laser looks and one
-- cone look.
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
	"RedLight", "RedLens", "AccentAttr", "AccentLensAttr", "ClubAccents", "ClubFixtures", "PeakRedBeats", "DropMinBeats",
	"AccentLit",
	"ClubLaserColor", "ClubLaserTone",
}
-- the room's accents (one at a time, with white), the Club lasers' colours, and the fixtures that take the accent
ClubRave.VIOLET, ClubRave.RED = "Violet", "Red"
ClubRave.ACCENTS = { Violet = true, Red = true }
ClubRave.CLUB_LASER = { Accent = true, White = true, Blue = true }
ClubRave.FIXTURES = { Wash = true, Lasers = true, Halo = true }
-- the cones' flash cap modes (Kit.ClubLife.Rave.Cones.CapMode, ClubRave.coneGrid): on the whole rig, or on each cone
ClubRave.CAP_RIG, ClubRave.CAP_CONE = "Rig", "Cone"
ClubRave.CAP_MODES = { Rig = true, Cone = true }
-- the cones' special moments' shapes (Kit.ClubLife.Rave.Cones.MomentShapes, ClubRave.momentAim)
ClubRave.CIRCLE, ClubRave.FAN, ClubRave.EIGHT = "circle", "fan", "eight"
ClubRave.MOMENT_SHAPES = { circle = true, fan = true, eight = true }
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
-- The cones take their looks from the same names (each its own way, ClubRave.cones), so they can pass over the lasers'.
ClubRave.LASER_LOOKS = { cross = true, fan = true, alternate = true, scan = true, stabs = true, chase = true }
-- the cones' values (Kit.ClubLife.Rave.Cones, published as RaveCone_<Name> and RaveCone_<Level>_<Name>)
ClubRave.CONE_PREFIX = "RaveCone_"
ClubRave.CONE_SHARED = { "Mirror", "GroupMin", "GroupMax", "BreakPeak", "SwellPeak", "Aim", "Shaft", "Glow", "Open",
	"Air", "Down", "HitBeats", "GapBeats", "Seed", "CapMode", "VipJoin", "CalmSpeed", "ChaseSteps", "SlamBeats",
	"RampCurve", "DjAccentBeats", "DjBrightness", "MomentPhrases", "MomentEaseBeats", "MomentEventChance", "MomentShapes",
	"MomentRing", "MomentChain", "MomentBase", "MomentPulse", "MomentPanSpeed", "MomentTiltSpeed", "MomentAccel",
	"MomentBlackBeats", "MomentSpeed", "MomentForce" }
ClubRave.CONE_LEVEL = { "Looks", "LookBars", "Step", "Decay", "Peak", "Density", "Cap", "SweepBeats", "SnapBeats", "Speed",
	"Fill", "Kick", "ChaseKick", "PulseBeats", "DjFloor", "MomentPace" }
-- the cones' values this frame, from RaveRig to ClubRig's hook on the same client (one table for both): active while
-- RaveRig drives them (ClubRig reads them only while it answers RaveRig's ask); by head number the heads' levels, aims
-- and whether each is white (else the room's colour), by lens the pars' levels and whether each is white; shaft the
-- beams' share of a head's level, speed the heads' share of their pan and tilt caps, open and openRange their cones'
-- opening (0 the wash .. 1 the burst cone); through a special moment and its ease (ClubRave.moment) accel the heads'
-- acceleration limit in radians a second a second (ClubRig moves them by ClubRave.slew), and blend the share of each
-- head's aim that is the bus's (the rest ClubRig's own scan target; nil: all the bus's)
ClubRave.bus = { active = false, heads = {}, aim = {}, headWhite = {}, pars = {}, parWhite = {}, shaft = 0, speed = 1,
	open = 1, openRange = 1 }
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
	-- Enabled: whether RaveRig drives the cones; off when unpublished
	local C = { levels = {}, Enabled = attrs[ClubRave.CONE_PREFIX .. "Enabled"] == true }
	for _, k in ClubRave.CONE_SHARED do
		C[k] = attrs[ClubRave.CONE_PREFIX .. k]
		if C[k] == nil then
			return nil
		end
	end
	if not ClubRave.CAP_MODES[C.CapMode] then
		return nil
	end
	C.momentShapes = string.split(C.MomentShapes, ",")
	for _, shape in C.momentShapes do
		if not ClubRave.MOMENT_SHAPES[shape] then
			return nil
		end
	end
	for _, level in { ClubRave.CLUB, ClubRave.RAVE, ClubRave.EVENT } do
		local L = {}
		for _, k in ClubRave.CONE_LEVEL do
			L[k] = attrs[ClubRave.CONE_PREFIX .. level .. "_" .. k]
			if L[k] == nil then
				return nil
			end
		end
		L.looks = string.split(L.Looks, ",")
		for _, look in L.looks do
			if not ClubRave.LASER_LOOKS[look] then
				return nil
			end
		end
		C.levels[level] = L
	end
	P.cones = C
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
	s.levelCones = P.cones.levels[level]
	s.reduceMotion, s.swell = false, swell
	-- the room's accent: at Club the ClubAccents a phrase each; at Rave and Event the level's Accent, its DropAccent
	-- from a drop to the DropPhrases-th phrase change after it, counting only phrase changes at least DropMinBeats after
	-- the drop; allRed through a peak drop's first PeakRedBeats beats
	local levelValues = P.levels[level]
	if level == ClubRave.CLUB or not levelValues then
		s.accent = P.clubAccents[s.phrase % #P.clubAccents + 1]
		s.allRed = false
	else
		local since = math.huge
		if sec.dropAge < math.huge then
			local at = b - sec.dropAge - base -- the drop, in beats from the grid's base
			local dropPhrase = math.floor(at / pb + 1e-6)
			if (dropPhrase + 1) * pb - at < P.DropMinBeats then
				dropPhrase += 1 -- a drop just before a phrase change counts from that change
			end
			since = s.phrase - (phraseBase + dropPhrase)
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

-- draw(key, count, span): a run's size over gmin, 0..span - 1; by default the hash's low bits (the lasers')
function ClubRave.partition(g: { start: { number }, size: { number } }, n: number, key: number, gmin: number,
	gmax: number, draw: ((number, number, number) -> number)?): number
	local count, at = 0, 1
	while at <= n do
		local left = n - at + 1
		local span = gmax - gmin + 1
		local size = gmin + (if draw then draw(key, count, span) else hash(key, count) % span)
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

-- the look a set of groups runs in look period `period`: the j-th (from 0) of the `atOnce` looks it runs together, the
-- list's looks taken in turn
local function lookAt(looks: { string }, period: number, atOnce: number, j: number): string
	return looks[(period * atOnce + j) % #looks + 1]
end

-- the density cap on groups G (count of them, `lit` members lit): while more than `cap` are lit, the lit group the
-- key ranks first goes dark; returns the members left lit
local function capGroups(G, count: number, lit: number, cap: number, key: number): number
	while lit > cap do
		local worst, rank = nil, -1
		for gi = 1, count do
			local h = share(gi, key)
			if G.on[gi] and h > rank then
				worst, rank = gi, h
			end
		end
		G.on[worst] = false
		lit -= G.size[worst]
	end
	return lit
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
	for gi = 1, count do
		G.look[gi] = lookAt(L.looks, period, P.LooksAtOnce, (gi - 1) % P.LooksAtOnce)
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
	lit = capGroups(G, count, lit, peakAll and n or math.max(math.round(L.Cap * n), P.GroupMax), beat + n * n)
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

-- ---- the cones (brief 18 items 39 to 42) ----
-- The moving heads (the halo's and its four floods) and the pars, as n places in order round the halo from the DJ's end
-- (RaveRig ranks them): with the cones' Mirror each place a cone and its partner mirrored across the rig's middle line
-- (one on the line is its own), so the rig runs as one half; without it each cone its own place. Each place has its own
-- level, aim and colour, the places in groups of the cones' GroupMin..GroupMax (alone or in pairs, a new split each
-- look) that flash and move as one, groups on their own. The cones run one look a look period (the level's LookBars),
-- the level's Looks in turn, passing over the lasers' look for the period, so the room runs two looks at once. A look's
-- flashes fall on the flash grid (coneGrid): a lit group snaps on to the flash peak (conePeak, the level's Peak by the
-- track's energy) at its step's start and fades to the Glow (the dim glow and faint beam between flashes, a share of
-- full) over Decay beats; an unlit group holds the Glow. At most Cap of the places flash in a step (the groups the step
-- ranks first). Each mapped drop: the cones dark from GapBeats before it, then every group flashes on its first step
-- from the drop, for HitBeats (at least a step), past the cap: the all-cone hit; then the looks again.
--   stabs      about Density of the groups flash each step; the groups snap to new aims every SnapBeats
--   alternate  the groups flash a step each in turn; each snaps to a new aim on the step it goes dark
--   chase      one group flashes a step, in order round the rig; each snaps to a new aim the step after its flash
--   scan       every group flashes; about half sweep across the pit, the rest hold their aim
--   cross      every group flashes, sweeping between its own end and the far end, so the mirrored halves cross
--   fan        every group flashes, its aim opening from the middle out to its place across the far half and back
-- A sweep takes SweepBeats there and back, each group its own phase (on the half-beat grid) and direction, so every
-- turn falls on a beat or half-beat; every snap falls on a step. An aim (ClubRave.cone's u, v, down) is across the
-- pit's width (u, -1 the west side .. 1 the DJ's east), along it (v, 1 the cone's own end .. -1 the far end: the
-- mirror) and up or down: a group's aims go down onto the floor for a look with chance Down, else up into the air at
-- Air of the heads' height, across the crowd (a snapped up aim over the middle to the far end).

-- the lasers' looks in state s (a set: their look period's LooksAtOnce looks; none at Club, where ClubRig runs them)
function ClubRave.laserLooks(s: { [string]: any }, P: Params): { [string]: boolean }
	local set = s.laserSet or {}
	s.laserSet = set
	table.clear(set)
	local L = s.L
	if L then
		local period = math.floor(s.phrase / (L.LookBars * P.BarBeats / P.PhraseBeats))
		for j = 0, P.LooksAtOnce - 1 do
			set[lookAt(L.looks, period, P.LooksAtOnce, j)] = true
		end
	end
	return set
end

-- the cones' values in state s: the level's, Event's while the lasers take Event's (through a peak drop); nil at Normal
local function coneLevel(s: { [string]: any }, P: Params)
	if s.L ~= nil and s.L == P.levels[ClubRave.EVENT] then
		return P.cones.levels[ClubRave.EVENT]
	end
	return P.cones.levels[s.level]
end

-- the cones' look in state s and its look period: the level's Looks in turn, the first that is not a laser look now
function ClubRave.coneLook(s: { [string]: any }, P: Params): (string?, number)
	local CL = coneLevel(s, P)
	if not CL then
		return nil, 0
	end
	local period = math.floor(s.phrase / (CL.LookBars * P.BarBeats / P.PhraseBeats))
	local avoid = ClubRave.laserLooks(s, P)
	for j = 0, #CL.looks - 1 do
		local look = lookAt(CL.looks, period + j, 1, 0)
		if not avoid[look] then
			return look, period
		end
	end
	return nil, period
end

-- The cones' flash grid at level values CL for a beat of beatLen seconds, `fastest` the least time between flashes
-- (1 / FlashMaxRate): its step in beats and the steps between one group's flashes. CapMode Rig (the cap on the whole
-- rig): the level's Step, doubled until a step lasts `fastest`, every group on every step. CapMode Cone (the cap on each
-- cone): the level's Step kept, each group flashing only every so many steps, its turn by its number, so no cone
-- flashes within `fastest` of its last flash (the rig's flashes spread over the steps between)
-- a step of `step` beats doubled until it lasts `fastest` seconds at a beat of beatLen: the flash cap on the whole rig
local function capStep(step: number, beatLen: number, fastest: number): number
	while step * beatLen < fastest do
		step *= 2
	end
	return step
end

function ClubRave.coneGrid(CL, C, beatLen: number, fastest: number): (number, number)
	local step, every = CL.Step, 1
	if C.CapMode == ClubRave.CAP_RIG then
		step = capStep(step, beatLen, fastest)
	else
		while every * step * beatLen < fastest do
			every += 1
		end
	end
	return step, every
end

-- the cones' group sizes: drawn from the hash's high bits (share), since its low bits round off to even for most keys
-- and an even span (alone or in pairs) would draw the smallest size nearly always
local function coneDraw(key: number, count: number, span: number): number
	return math.floor(share(key, count) * span)
end

-- the arrays a state's cones are written into, made once
local function coneArrays(s)
	if not s.coneG then
		s.coneG, s.coneU, s.coneV, s.coneDown, s.coneAccent, s.coneOn, s.coneGroupOf = {}, {}, {}, {}, {}, {}, {}
		s.coneGroups = { start = {}, size = {}, on = {}, prev = {} }
	end
end

-- whether each group flashes in its cycle `cycle` (one flash step of each group's), in G[into], under the cap: the
-- look's own rule, then at most Cap of the places (the groups the cycle ranks first)
local function coneCycle(s, P, CL, C, G, count: number, n: number, look: string, cycle: number, into: string)
	local on, lit = G[into], 0
	for gi = 1, count do
		local f
		if look == "stabs" then
			f = share(gi + C.Seed, cycle) < CL.Density
		elseif look == "alternate" then
			f = (gi + cycle) % 2 == 0
		elseif look == "chase" then
			f = cycle % count == (s.dir > 0 and gi - 1 or count - gi)
		else
			f = true
		end
		on[gi] = f
		if f then
			lit += G.size[gi]
		end
	end
	return capGroups({ on = on, size = G.size }, count, lit, math.max(math.round(CL.Cap * n), C.GroupMax),
		cycle + n * n + C.Seed)
end

-- The cones' flash peak in state s at level values CL: the level's Peak by the track's energy, BreakPeak of it through
-- a break, rising with the build's progress from there to full on the drop, full through a drop (a peak's too), and
-- with no map (main) from SwellPeak of it at no swell to full at the swell's crest
function ClubRave.conePeak(s: { [string]: any }, P: Params, CL): number
	local C = P.cones
	local energy = 1
	if s.section == ClubRave.BREAK then
		energy = C.BreakPeak
	elseif s.section == ClubRave.BUILD then
		energy = C.BreakPeak + (1 - C.BreakPeak) * s.buildProgress
	elseif s.section == ClubRave.MAIN then
		energy = C.SwellPeak + (1 - C.SwellPeak) * s.swell
	end
	return CL.Peak * energy
end

-- This frame's cones in state s (fills its cone arrays for n places, each by its place k): coneG (its level, 0..1 of
-- full), coneU, coneV, coneDown (its aim), coneAccent (the room's accent, else white), coneOn (flashing this step);
-- s.coneLook, s.conePeak (a flash's peak now), s.coneLit (the share of the places flashing this cycle), s.coneHit (the
-- all-cone hit).
-- `fastest` the least time between flashes, in seconds (1 / FlashMaxRate). Nil look at Normal.
function ClubRave.cones(s: { [string]: any }, P: Params, n: number, fastest: number)
	coneArrays(s)
	local C = P.cones
	local CL = coneLevel(s, P)
	local look, period = ClubRave.coneLook(s, P)
	s.coneLook, s.conePeriod, s.coneL = look, period, CL
	if not (CL and look) then
		return
	end
	local G, b, seed = s.coneGroups, s.b, C.Seed
	local count = ClubRave.partition(G, n, period + seed, C.GroupMin, C.GroupMax, coneDraw)
	s.coneCount = count
	local step, every = ClubRave.coneGrid(CL, C, s.beatLen, fastest)
	local cycleLen = step * every
	s.coneStep, s.coneEvery = step, every
	-- the cycle now: each group's flash comes at its own offset into it
	local cycle = math.floor(b / cycleLen)
	s.coneLit = coneCycle(s, P, CL, C, G, count, n, look, cycle, "on") / n
	if every > 1 then
		coneCycle(s, P, CL, C, G, count, n, look, cycle - 1, "prev")
	end
	-- the drop: dark from GapBeats before a mapped one; from it (a drop or a burst) each group's first step on is the
	-- hit, for HitBeats or a cycle, whichever is longer
	local gap = s.beatsToDrop > 0 and s.beatsToDrop <= C.GapBeats
	local dropB = s.section == ClubRave.DROP and b - s.dropAge or nil
	local window = math.max(C.HitBeats, cycleLen)
	s.coneHit = false
	-- CapMode Cone, a new look period: a group's step begun in the last period flashes nothing, and a place's group
	-- may take an earlier turn than its last group did, so a group skips its first step in the period if it comes
	-- before the latest turn any of its places had in the last period
	local lookPhrases = CL.LookBars * P.BarBeats / P.PhraseBeats
	local periodStart = b - s.beat - (s.phrase - period * lookPhrases) * P.PhraseBeats
	local lastTurn = nil
	if every > 1 then
		local old = s.coneOld or { start = {}, size = {} }
		s.coneOld = old
		lastTurn = {}
		for gi = 1, ClubRave.partition(old, n, period - 1 + seed, C.GroupMin, C.GroupMax, coneDraw) do
			for k = old.start[gi], old.start[gi] + old.size[gi] - 1 do
				lastTurn[k] = ((gi - 1) % every) * step
			end
		end
	end
	s.conePeak = ClubRave.conePeak(s, P, CL)
	local glow, rise = C.Glow, s.conePeak - C.Glow
	local P2 = CL.SweepBeats
	for gi = 1, count do
		local start, size = G.start[gi], G.size[gi]
		local place = n > 1 and 2 * (start + (size - 1) / 2 - 1) / (n - 1) - 1 or 0
		-- the group's step: its offset into the cycle, its step's start and its cycle
		local offset = ((gi - 1) % every) * step
		local own = math.floor((b - offset) / cycleLen)
		local from = own * cycleLen + offset
		local on = (own == cycle and G.on or G.prev)[gi]
		if from < periodStart - 1e-6 then
			-- a step begun in the last look period: no flash of this period's in it
			on = false
		elseif lastTurn and from < periodStart + cycleLen - 1e-6 then
			for k = start, start + size - 1 do
				on = on and offset >= lastTurn[k]
			end
		end
		local level
		if gap then
			level, on = 0, false
		elseif dropB and from < dropB - 1e-6 and s.dropAge < window then
			-- the drop came inside this step: dark until the group's first step from it (1e-6: a float guard, so a
			-- step starting on the drop counts as from it)
			level, on = 0, false
		elseif dropB and from >= dropB - 1e-6 and from < dropB + window - 1e-6 then
			s.coneHit, on = true, true
		end
		if not level then
			level = on and glow + rise * math.exp(-(b - from) / CL.Decay) or glow
		end
		-- the aim: up or down for the look; swept or snapped by the look
		local down = share(gi + n, period + seed) < C.Down
		local off = math.floor(share(gi + 2 * n, period + seed) * P2 * 2) / 2
		local dir = (share(gi + 3 * n, period + seed) < 1 / 2 and 1 or -1) * s.dir
		local swing = dir * tri((b + off) / P2)
		local key
		if look == "stabs" then
			key = math.floor(b / CL.SnapBeats)
		elseif look == "alternate" then
			key = math.floor((own + gi + 1) / 2)
		elseif look == "chase" then
			key = math.floor((own - (s.dir > 0 and gi - 1 or count - gi) - 1) / count)
		else
			key = period
		end
		local u = 2 * share(gi + 4 * n, key + seed) - 1
		local v = down and 2 * share(gi + 5 * n, key + seed) - 1 or -share(gi + 5 * n, key + seed)
		if look == "cross" then
			u, v = -place, swing
		elseif look == "fan" then
			local open = (1 + tri((b + off) / P2)) / 2
			u, v = -place * open, -open
		elseif look == "scan" and share(gi + 6 * n, period + seed) < 1 / 2 then
			u = swing
		end
		local accent = s.allRed or share(gi + 7 * n, period + seed) < P.AccentLit
		for m = 0, size - 1 do
			local k = start + m
			s.coneGroupOf[k] = gi
			s.coneG[k], s.coneOn[k], s.coneU[k], s.coneV[k], s.coneDown[k], s.coneAccent[k] = level, on, u, v, down, accent
		end
	end
end

-- The DJ front light in state s: its level (ClubRave.cone's at the rig's middle, never under the level's DjFloor) and
-- whether it takes the accent (DjAccentBeats from a drop), else white. Nil at Normal.
function ClubRave.dj(s: { [string]: any }, P: Params): (number?, boolean?)
	local L = P.cones.levels[s.level]
	if not L then
		return nil, nil
	end
	return math.max(ClubRave.cone(s, P, 0) :: number, L.DjFloor), s.dropAge < P.cones.DjAccentBeats
end

-- The level the DJ front light follows (0..1 of its full) in state s at `across` (0 at the rig's middle line, 1 at its
-- sides, the same both sides): its level's fill with a kick on each beat falling over PulseBeats; through a drop, the chase's band
-- (ChaseSteps bands from the middle out, stepping a beat each, outward on even phrases) kicking ChaseKick; a build
-- ramping to full; black for the last GapBeats before a mapped drop, full for SlamBeats from it. Nil at Normal.
function ClubRave.cone(s: { [string]: any }, P: Params, across: number): number?
	local C = P.cones
	local L = C.levels[s.level]
	if not L then
		return nil
	end
	if s.beatsToDrop > 0 and s.beatsToDrop <= C.GapBeats then
		return 0
	elseif s.dropAge < C.SlamBeats then
		return 1
	elseif s.section == ClubRave.BUILD then
		return L.Fill + (1 - L.Fill) * s.buildProgress ^ C.RampCurve
	end
	local b = s.b
	local beat = math.floor(b)
	local env = math.exp(-(b - beat) / L.PulseBeats)
	local kick = L.Kick * env
	if s.section == ClubRave.DROP then
		local band = math.min(math.floor(math.clamp(across, 0, 1) * C.ChaseSteps), C.ChaseSteps - 1)
		local step = beat % C.ChaseSteps
		if (s.dir > 0 and step or C.ChaseSteps - 1 - step) == band then
			kick = math.max(kick, L.ChaseKick * env)
		end
	end
	return L.Fill + (1 - L.Fill) * kick
end

-- ---- the special moments (brief 18 item 51) ----
-- The only time the cones aim together (README "ECLIPSE rave"; Kit.ClubLife.Rave.Cones' Moment values): each peak drop
-- in a track's cue map starts one, and at Event any other drop with chance MomentEventChance, drawn from the drop's
-- time so every client agrees (a track with no map has none). A moment runs one shape, never the one before it. Its
-- heads move in black into the shape's first pose before the drop (momentLead: the drop's dark gap beats, else
-- MomentBlackBeats), light on the drop already in it, and run the shape for MomentPhrases phrases (a break inside them
-- included): every cone on at MomentBase, pulsing to the flash peak (conePeak) every MomentPulse beats under the rig's
-- flash cap. Then over MomentEaseBeats each head's aim blends back from the shape's into ClubRig's own scan (the blend 1
-- to 0 on a half cosine, so it leaves and lands with no jolt) while the cones run their looks again. Through it all the
-- heads move as a real fast fixture would (ClubRave.slew, in ClubRig's hook): at most MomentPanSpeed and
-- MomentTiltSpeed, speeding up and slowing down at most MomentAccel. The shapes run a lap each momentLap beats: the
-- fewest whole beats in which the circle turns no head's beam faster than MomentPanSpeed (momentFactor), over the
-- level's MomentPace (Club half speed). Never at Normal.
--   circle  each head tilts out to its own bearing on a true circle MomentRing of the pit's short half round its
--           middle, the set spinning a lap a lap
--   fan     each head aims across the pit at its own side and sweeps the pit's length and back, one after another
--           from the west side to the east going, the east side first coming back, there and back a lap
--   eight   a figure eight through the pit's middle, its loops along the pit's length, once round a lap, the heads
--           strung MomentChain of a lap along it by their bearings

-- the cue map's times are in hundredths of a second (ClubCues), so a drop's key is its time in them
local CUE_STEPS = 100
-- the fan: a lap is the sweep there then the sweep back, each half a lap, split between the stagger across the pit
-- and each head's own sweep
local FAN_HALF = 1 / 2
local FAN_STAGGER, FAN_SWEEP = FAN_HALF / 2, FAN_HALF / 2
local TURN = 2 * math.pi
local DEGREES = 360 -- a turn, in degrees (Kit's speeds)

-- The moments in cues (ClubCues.parse's, in time order) on parameters C (P.cones), event whether the event mode is on,
-- span the seconds a moment and its ease last (a drop inside one starts none): a list of { t = the drop's time,
-- shape }, each shape drawn from MomentShapes but the moment before's (from the hash's high bits, as coneDraw's)
function ClubRave.moments(cues: { any }, event: boolean, C, span: number): { { t: number, shape: string } }
	local list, last, ends = {}, nil, -math.huge
	local shapes = C.momentShapes
	for _, c in cues do
		local key = math.round(c.t * CUE_STEPS)
		if c.kind == "drop" and c.t >= ends
			and (c.peak or event and share(key, C.Seed) < C.MomentEventChance) then
			local pick = {}
			for _, shape in shapes do
				if shape ~= last then
					table.insert(pick, shape)
				end
			end
			if #pick == 0 then
				pick = shapes
			end
			last = pick[math.floor(share(key, C.Seed + 1) * #pick) + 1]
			table.insert(list, { t = c.t, shape = last })
			ends = c.t + span
		end
	end
	return list
end

-- the latest moment in list at or before pos (a track's seconds; RaveRig asks the lead ahead), or nil
function ClubRave.momentAt(list: { { t: number, shape: string } }, pos: number): { t: number, shape: string }?
	local at = nil
	for _, m in list do
		if m.t > pos then
			break
		end
		at = m
	end
	return at
end

-- the beats before a moment's drop its heads move in black: the drop's dark gap (the cones' GapBeats), else
-- MomentBlackBeats
function ClubRave.momentLead(C): number
	return C.GapBeats > 0 and C.GapBeats or C.MomentBlackBeats
end

-- How much faster than the lap's turn the circle (radius `ring`, in studs) turns the fastest-turning head's beam, heads
-- a list of { r = its distance from the pit's middle in plan, drop = its height over the circle's }: the circle's point
-- runs at ring times the lap's rate and a beam turns at that over the point's distance from its head, least where the
-- circle passes nearest it (|r - ring| in plan, drop under it). Always finite: a head inside, on or outside the circle
-- (the halo is an oval, its outer heads 15 to 30 studs out) turns its beam fastest where the point passes under it
function ClubRave.momentFactor(ring: number, heads: { { r: number, drop: number } }): number
	local factor = 0
	for _, h in heads do
		factor = math.max(factor, ring / math.sqrt((h.r - ring) ^ 2 + h.drop ^ 2))
	end
	return factor
end

-- A moment's lap in beats at level values CL for a beat of beatLen seconds: the fewest whole beats in which the
-- circle's fastest-turning beam (it turns `factor` times the lap's rate, momentFactor) keeps under MomentPanSpeed, over
-- the level's MomentPace
function ClubRave.momentLap(C, CL, beatLen: number, factor: number): number
	return math.ceil(DEGREES * factor / C.MomentPanSpeed / beatLen - 1e-9) / CL.MomentPace
end

-- The moment in state s (after ClubRave.cones, for its n places), age beats into a moment of `shape` (nil: none; from
-- -momentLead, its heads moving in black before the drop), `fastest` the least time between flashes in seconds and
-- `factor` the circle's turn over the lap's (momentFactor): s.momentShape, s.momentAge (held at 0 before the drop) and
-- s.momentLap while it, its lead or its ease runs (else nil); s.momentBlend (1 from the lead through the moment, falling
-- to 0 over the ease) and s.momentOn (the moment itself, from its drop). Before the drop every place dark; through the
-- moment every place on at MomentBase pulsing to the flash peak on each pulse step, a pulse fading over the level's
-- Decay. Nothing at Normal
function ClubRave.moment(s: { [string]: any }, P: Params, n: number, age: number?, shape: string?, fastest: number,
	factor: number)
	local C, CL = P.cones, s.coneL
	s.momentShape, s.momentAge, s.momentLap, s.momentBlend, s.momentOn = nil, nil, nil, nil, false
	if not (age and shape and CL and s.coneLook and s.level ~= ClubRave.NORMAL) or age < -ClubRave.momentLead(C) then
		return
	end
	local len = C.MomentPhrases * P.PhraseBeats
	if age >= len + C.MomentEaseBeats then
		return
	end
	s.momentShape, s.momentAge, s.momentLap = shape, math.max(age, 0), ClubRave.momentLap(C, CL, s.beatLen, factor)
	if age >= len then
		s.momentBlend = (1 + math.cos(math.pi * (age - len) / C.MomentEaseBeats)) / 2
		return
	end
	s.momentBlend = 1
	if age < 0 then
		for k = 1, n do
			s.coneG[k], s.coneOn[k] = 0, false
		end
		return
	end
	s.momentOn = true
	local step = capStep(C.MomentPulse, s.beatLen, fastest)
	local level = C.MomentBase + (s.conePeak - C.MomentBase) * math.exp(-(s.b % step) / CL.Decay)
	for k = 1, n do
		s.coneG[k], s.coneOn[k] = level, true
	end
end

-- 0 .. 1 over x 0 .. 1 on a half cosine, held either side
local function sweep(x: number): number
	return (1 - math.cos(math.pi * math.clamp(x, 0, 1))) / 2
end

-- A head's aim age beats into a moment of `shape` lapping every `lap` beats on parameters C (P.cones), a its bearing
-- from the rig's middle (a share of a turn counter-clockwise in plan from +X, its direction (cos, -sin) in X and Z, as
-- RaveRig's around), sx and sz the pit's half-sizes across (X) and along (Z) it: the aim's offset from the pit's middle
-- in X and Z, in studs. The circle is a true circle on the short half; the fan and the eight span the pit's halves
function ClubRave.momentAim(C, shape: string, age: number, a: number, lap: number, sx: number, sz: number): (number, number)
	local ring, turns = C.MomentRing, age / lap
	if shape == ClubRave.CIRCLE then
		local r, th = ring * math.min(sx, sz), TURN * (a + turns)
		return r * math.cos(th), -r * math.sin(th)
	elseif shape == ClubRave.FAN then
		local across = math.cos(TURN * a)
		local rank = (1 + across) / 2
		local p = turns % 1
		local there = sweep((p - rank * FAN_STAGGER) / FAN_SWEEP)
		local back = sweep((p - FAN_HALF - (1 - rank) * FAN_STAGGER) / FAN_SWEEP)
		return ring * sx * across, ring * sz * (2 * (there - back) - 1)
	end
	local th = TURN * (turns + C.MomentChain * a)
	return ring * sx * math.sin(2 * th), ring * sz * math.sin(th)
end

-- One frame (dt seconds) of a head axis's motion in a moment, err the way to its target (radians) and vel its speed
-- now: the speed that can still stop on the target (sqrt(2 accel |err|)), at most maxRate and at most the speed that
-- reaches it this frame (|err| / dt), reached changing vel by at most accel * dt; a step that would reach or pass the
-- target lands on it instead, so a held target is met and kept with no hunting either side of it; returns the step and
-- the new speed
function ClubRave.slew(err: number, vel: number, maxRate: number, accel: number, dt: number): (number, number)
	if dt <= 0 then
		return 0, vel
	end
	local want = math.sign(err) * math.min(maxRate, math.sqrt(2 * accel * math.abs(err)), math.abs(err) / dt)
	vel += math.clamp(want - vel, -accel * dt, accel * dt)
	local step = vel * dt
	if err * step >= 0 and math.abs(step) >= math.abs(err) then
		return err, vel
	end
	return step, vel
end

-- The silhouette haze's field (brief 18 item 50): the club's plan x0..x1 by z0..z1 (world X and Z) cut into columns
-- about `cell` studs square, each with its weight: 1 over the pit (pit = { x0, z0, x1, z1 }), falling as
-- exp(-d / spread) with the plan distance d of the column's middle from the pit, so the haze thins into the room with no
-- edge; a column whose middle is in `skip` (the same form: the vestibule) is left out. Each column { x, z, sx, sz, w }:
-- its middle, its size and its weight.
function ClubRave.hazeField(x0: number, z0: number, x1: number, z1: number, pit: { number }, cell: number,
	spread: number, skip: { number }?): { { number } }
	local nx, nz = math.max(1, math.round((x1 - x0) / cell)), math.max(1, math.round((z1 - z0) / cell))
	local sx, sz = (x1 - x0) / nx, (z1 - z0) / nz
	local out = {}
	for i = 0, nx - 1 do
		for k = 0, nz - 1 do
			local x, z = x0 + (i + 1 / 2) * sx, z0 + (k + 1 / 2) * sz
			local inSkip = skip and x > skip[1] and x < skip[3] and z > skip[2] and z < skip[4]
			if not inSkip then
				local dx = math.max(pit[1] - x, 0, x - pit[3])
				local dz = math.max(pit[2] - z, 0, z - pit[4])
				table.insert(out, { x, z, sx, sz, math.exp(-math.sqrt(dx * dx + dz * dz) / spread) })
			end
		end
	end
	return out
end

return table.freeze(ClubRave)
