--!strict
-- ECLIPSE's overhead loop (brief 18 items 21, 29 and 30, README "ECLIPSE rave"): the pure half of the loop's show,
-- plain numbers and strings, so ReplicatedStorage.DalbitClub.RaveRig lights the halo's glow lines and the corona from
-- it on each client and the offline tests (studio/club/tests/halo.luau) drive it. With reduce motion on, under a staff
-- cue other than Music or without the hook a player stays at Normal (ClubRig's breathing) and this is not called.
--   HaloShow.params(attrs)   -- the loop's values from ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Rave.Halo,
--                            -- published as RaveHalo_<Name> and RaveHalo_<Level>_<Name>), or nil until every one is
--                            -- there and each level's pattern list reads. Call it when the attributes change
--   HaloShow.pattern(s, P)   -- the name of the pattern s's phrase shows at its level
--   HaloShow.glow(s, P, u, i, ring)
--                            -- how lit one glow segment is and its accent share (each 0..1): RaveRig writes its
--                            -- Transparency as Dim * (1 - glow), as ClubRig does the loop's (the corona at CoronaGlow
--                            -- of it), and lerps its built white toward the state's accent colour by the share. s
--                            -- is RaveRig's state, P from params, u the segment's plan angle round the pit's centre
--                            -- (0..1, a turn), i its place in its ring sorted by u, ring one of HaloShow.RINGS.
--                            -- Allocates nothing
-- The state s: level (one of HaloShow.LEVELS); beat (0..beatsPerPhrase, continuous) since the phrase began;
-- beatsPerPhrase; phrase (an integer, negative before the first drop); section (one of HaloShow.SECTION: main,
-- build, drop or break);
-- buildProgress (0..1, 1 on the drop's time) and buildBeats (the build's length in beats); dropAge and breakAge (beats
-- since the last drop and break, math.huge for none); peak (the last drop was a peak); beatsToDrop (beats to the next
-- mapped drop, math.huge if unknown); allRed (a peak's moment: the whole loop in the accent, ClubRave's call);
-- swell (the loop's glow in ClubRig's show, GlowMin to 1). Which accent (s.accent, violet or red) is ClubRave's.
-- Each level is its own show, from its own values (Levels.Club, Levels.Rave, Levels.Event):
--   time: the chase, the comet, the ripple and the scanner run at Tempo times the beat (Club half time, Event
--     double); the patterns' steps and the strobes stay on the beat itself, so they never pass FLASH_CALM_RATE.
--   the patterns: one each phrase from the level's own Patterns list, in order. Each gives a shape c (0..1) per
--     segment, shown from the trough, Floor of the swell, to the crest, the swell lifted Lift of the way to full:
--       chase      Lobes lobes round each ring (raised cosines to the power Sharp), ChaseRate lobe spacings a beat, the
--                  next ring in RingLag of a spacing behind, turning the other way each phrase
--       counter    the chase, the rings turning opposite ways
--       spiral     the chase, the corona leading, the inner ring SpiralTwist of a spacing behind, the outer twice that
--       comet      one head per ring, a lap each BarBeats, its tail falling by e each CometTail of a turn behind it
--       ripple     each beat a pulse from the corona out, each ring RippleLag beats after the one inside it, falling
--                  over RippleLen beats by the power PumpCurve
--       scanner    two patches ScanWidth of a turn wide, meeting each ScanBeats and parting to opposite sides between
--       barfill    a BarBeats-th of each ring more each beat, the whole ring on the bar's last beat, then one again
--       halves, alternate, quarters, rings, sparkle
--                  the chase with only part of the loop lit, the rest at MaskFloor of it, stepping each beat: the two
--                  halves swapping (the rings opposite); every other segment; one quarter stepping round; one ring at a
--                  time in RINGS' order; SparkleShare of the segments, a new spread each beat
--       strobe     the chase at MaskFloor of itself, the whole loop full for the first StrobeOn of each beat
--   colour: white, with the accent on AccentBand of each lobe spacing round the chase's crests (the scanner's
--     patches, the comet's head over AccentBand of a turn, the bar fill's newest share); a flash, a pump, a strobe or a
--     gap hit is white; while allRed the whole loop is the accent. AccentBand 0 keeps a level white.
--   a drop: each beat a whole-loop pump, Pump of the way to full, falling over the beat by the power PumpCurve; and a
--     flash, the whole loop Flash of the way to full (PeakFlash on a peak), falling with time constant FlashDecay beats
--     (PeakHold times that on a peak). Where GapBeats is over 0 the loop is dark for the GapBeats before a mapped drop
--     and full through the drop's first beat. Where BlinderBeats is over 0 a peak instead goes full for BlinderBeats,
--     dark for BlinderBlack, then strobes, full for the first StrobeOn of each beat, for StrobeBeats.
--   a build: the chase doubles its speed Doublings times on the way to the drop, its troughs and crests climbing from
--     the level's own to full by the power BuildCurve, so the loop is solid on the drop.
--   a break: dark for BlackBeats, then one lobe (Ember of the swell at its crest, AccentBand of a turn round its
--     crest EmberAccent in the accent) fades in over EmberBeats and drifts once round the ring each phrase.
--   the loop never falls under Min.
-- ModuleScript at ReplicatedStorage.DalbitClub.HaloShow. Mirror of studio/club/client/HaloShow.luau in the project
-- folder.
local HaloShow = {}

export type State = {
	level: string,
	beat: number,
	beatsPerPhrase: number,
	phrase: number,
	section: string,
	buildProgress: number,
	buildBeats: number,
	dropAge: number,
	breakAge: number,
	peak: boolean,
	beatsToDrop: number,
	allRed: boolean,
	swell: number,
}
-- any: the values are attributes by name, each its own kind (numbers, strings, colours)
export type Level = { [string]: any, patterns: { number } }
export type Params = { [string]: any, levels: { [string]: Level } }

local TURN = 2 * math.pi -- a full turn, in radians
-- the golden ratio's fraction: n times it, taken mod 1, spreads any run of n evenly over 0..1 (the sparkle's spread)
local GOLDEN = (math.sqrt(5) - 1) / 2

HaloShow.RINGS = table.freeze({ "Outer", "Inner", "Corona" })
HaloShow.LEVELS = table.freeze({ "Club", "Rave", "Event" })
HaloShow.PATTERNS = table.freeze({
	"chase",
	"counter",
	"spiral",
	"comet",
	"ripple",
	"scanner",
	"barfill",
	"halves",
	"alternate",
	"quarters",
	"rings",
	"sparkle",
	"strobe",
})
-- the published values: the shared ones (RaveHalo_<Name>) and each level's (RaveHalo_<Level>_<Name>)
HaloShow.SHARED = table.freeze({
	"ChaseRate",
	"RingLag",
	"SpiralTwist",
	"BarBeats",
	"CometTail",
	"RippleLag",
	"RippleLen",
	"ScanBeats",
	"ScanWidth",
	"SparkleShare",
	"StrobeOn",
	"PumpCurve",
	"BuildCurve",
	"PeakHold",
	"EmberBeats",
})
HaloShow.LEVEL = table.freeze({
	"Patterns",
	"Tempo",
	"Lobes",
	"Sharp",
	"Lift",
	"Floor",
	"Min",
	"MaskFloor",
	"Pump",
	"Flash",
	"PeakFlash",
	"FlashDecay",
	"GapBeats",
	"BlinderBeats",
	"BlinderBlack",
	"StrobeBeats",
	"Doublings",
	"BlackBeats",
	"Ember",
	"AccentBand",
	"EmberAccent",
})
-- the state's sections (s.section, ClubRave's)
HaloShow.SECTION = table.freeze({ main = "main", build = "build", drop = "drop", ["break"] = "break" })

-- the published attributes' prefix and the separator between a level and its value's name
local ATTR_PREFIX = "RaveHalo_"
local ATTR_SEPARATOR = "_"
local PATTERN_SEPARATOR = "," -- between the names in a level's Patterns
local TRIMMED = "^%s*(.-)%s*$"
local PATTERNS_KEY = "Patterns" -- the level value naming its patterns (one of HaloShow.LEVEL)

local ringAt: { [string]: number } = {}
for k, name in HaloShow.RINGS do
	ringAt[name] = k - 1
end
local patternAt: { [string]: number } = {}
for k, name in HaloShow.PATTERNS do
	patternAt[name] = k
end
local P_ = patternAt
-- the patterns by id; chase is the default, the chase with nothing over it
local COUNTER, SPIRAL, COMET, RIPPLE, SCANNER, BARFILL =
	P_.counter, P_.spiral, P_.comet, P_.ripple, P_.scanner, P_.barfill
local HALVES, ALTERNATE, QUARTERS, RINGS, SPARKLE, STROBE =
	P_.halves, P_.alternate, P_.quarters, P_.rings, P_.sparkle, P_.strobe

-- attrs: ReplicatedStorage.ClubLife's attributes (GetAttributes), any as attributes are
function HaloShow.params(attrs: { [string]: any }): Params?
	local P: Params = { levels = {} }
	for _, name in HaloShow.SHARED do
		local v = attrs[ATTR_PREFIX .. name]
		if v == nil then
			return nil
		end
		P[name] = v
	end
	for _, level in HaloShow.LEVELS do
		local L: Level = { patterns = {} }
		for _, name in HaloShow.LEVEL do
			local v = attrs[ATTR_PREFIX .. level .. ATTR_SEPARATOR .. name]
			if v == nil then
				return nil
			end
			L[name] = v
		end
		for _, entry in string.split(L[PATTERNS_KEY], PATTERN_SEPARATOR) do
			local name = string.match(entry, TRIMMED)
			local id = if name ~= nil then patternAt[name] else nil
			if id == nil then
				return nil
			end
			table.insert(L.patterns, id)
		end
		P.levels[level] = L
	end
	return P
end

local function patternOf(s: State, L: Level): number
	return L.patterns[s.phrase % #L.patterns + 1]
end

function HaloShow.pattern(s: State, P: Params): string?
	local L = P.levels[s.level]
	return if L ~= nil then HaloShow.PATTERNS[patternOf(s, L)] else nil
end

-- the chase's raised-cosine lobe at u, phase in lobe spacings
local function lobe(L: Level, u: number, phase: number): number
	return ((1 + math.cos(TURN * (L.Lobes * u - phase))) / 2) ^ L.Sharp
end

-- whether u is in the accent band round the chase's crests: within half of AccentBand of a lobe spacing of one
local function band(L: Level, u: number, phase: number): boolean
	return math.abs((L.Lobes * u - phase + 0.5) % 1 - 0.5) < L.AccentBand / 2
end

-- a patch w wide (a share of a turn) centred at p, at u: a raised cosine, 0 beyond it
local function patch(u: number, p: number, w: number): number
	local d = math.abs((u - p + 0.5) % 1 - 0.5) -- the way round the ring between them, at most half a turn
	return if d < w / 2 then (1 + math.cos(TURN * d / w)) / 2 else 0
end

-- pattern id's shape (0..1) at segment (u, i) of ring r (0-based) at level L, the chase turning dir, and whether the
-- segment is in the pattern's accent: the chase's crests (AccentBand of each lobe spacing), the scanner's patches, the
-- comet's head (AccentBand of a turn) or the bar fill's newest share; t is the level's time (the beat times Tempo),
-- b the beat's whole number
local function shape(
	P: Params,
	L: Level,
	id: number,
	s: State,
	u: number,
	i: number,
	r: number,
	dir: number,
	t: number,
	b: number
): (number, boolean)
	local out = #HaloShow.RINGS - 1 - r -- the ring's place counted out from the corona
	if id == COMET then
		local behind = (dir * (t / P.BarBeats - u)) % 1
		return math.exp(-behind / P.CometTail), behind < L.AccentBand
	elseif id == RIPPLE then
		local x = t % 1 - out * P.RippleLag
		return if x >= 0 and x < P.RippleLen then (1 - x / P.RippleLen) ^ P.PumpCurve else 0, false
	elseif id == SCANNER then
		local x = (t % P.ScanBeats) / P.ScanBeats
		-- each patch's way from the meeting point, at most a quarter turn: the two then stand opposite
		local d = (1 - math.abs(2 * x - 1)) / 4
		local c = math.max(patch(u, d, P.ScanWidth), patch(u, -d, P.ScanWidth))
		return c, c > 0 and L.AccentBand > 0
	elseif id == BARFILL then
		local n = P.BarBeats
		local k = math.floor(((dir * u) % 1) * n)
		return if k <= b % n then 1 else 0, k == b % n and L.AccentBand > 0
	end
	local phase = P.ChaseRate * t
	if id == COUNTER then
		phase = dir * (if r % 2 == 0 then 1 else -1) * (phase + P.RingLag * r)
	elseif id == SPIRAL then
		phase = dir * (phase - P.SpiralTwist * out)
	else
		phase = dir * (phase + P.RingLag * r)
	end
	local c, accented = lobe(L, u, phase), band(L, u, phase)
	local lit = true
	if id == HALVES then
		lit = (math.floor(2 * u) + b + r) % 2 == 0
	elseif id == ALTERNATE then
		lit = (i + b) % 2 == 0
	elseif id == QUARTERS then
		lit = math.floor(4 * u) == (dir * b) % 4
	elseif id == RINGS then
		lit = r == b % #HaloShow.RINGS
	elseif id == SPARKLE then
		lit = (i * GOLDEN + (b + r * s.beatsPerPhrase) * GOLDEN * GOLDEN) % 1 < P.SparkleShare
	elseif id == STROBE then
		if s.beat % 1 < P.StrobeOn then
			return 1, false
		end
		lit = false
	end
	return if lit then c else c * L.MaskFloor, accented
end

local function done(L: Level, g: number, accent: number): (number, number)
	return math.clamp(math.max(g, L.Min), 0, 1), math.clamp(accent, 0, 1)
end

function HaloShow.glow(s: State, P: Params, u: number, i: number, ring: string): (number, number)
	local L = P.levels[s.level]
	local swell = s.swell
	if L == nil then
		return swell, 0
	end
	local r = ringAt[ring]
	if r == nil then
		r = 0
	end
	local dir = if s.phrase % 2 == 0 then 1 else -1
	local beat, section = s.beat, s.section
	local b = math.floor(beat)
	-- the gap before a mapped drop
	if
		L.GapBeats > 0
		and s.beatsToDrop > 0
		and s.beatsToDrop <= L.GapBeats
		and section ~= HaloShow.SECTION["break"]
	then
		return done(L, 0, 0)
	end
	if section == HaloShow.SECTION["break"] then
		local age = s.breakAge - L.BlackBeats
		if age <= 0 then
			return done(L, 0, 0)
		end
		local ember = L.Ember * swell * math.min(age / P.EmberBeats, 1)
		local at = u - dir * beat / s.beatsPerPhrase -- the way round from the ember's crest
		local accent = if math.abs((at + 0.5) % 1 - 0.5) < L.AccentBand / 2 then L.EmberAccent else 0
		return done(L, ember * (1 + math.cos(TURN * at)) / 2, accent)
	end
	-- a drop's moments: a peak's blinder, black and strobes; a drop's hit after the gap. While allRed the whole loop
	-- is in the accent
	local age = s.dropAge
	local allAccent = s.allRed and L.AccentBand > 0
	if age < math.huge then
		if s.peak and L.BlinderBeats > 0 then
			if age < L.BlinderBeats then
				return done(L, 1, if allAccent then 1 else 0)
			elseif age < L.BlinderBeats + L.BlinderBlack then
				return done(L, 0, 0)
			elseif age < L.BlinderBeats + L.BlinderBlack + L.StrobeBeats then
				return done(L, if age % 1 < P.StrobeOn then 1 else 0, 0)
			end
		elseif L.GapBeats > 0 and age < 1 then
			return done(L, 1, 0)
		end
	end
	local lo, hi = swell * L.Floor, swell + (1 - swell) * L.Lift
	local c: number, g: number, accent: number
	if section == HaloShow.SECTION.build then
		local p = math.clamp(s.buildProgress, 0, 1)
		-- the chase's way so far: its rate, doubling Doublings times over the build (2^(D p)), summed over the build's
		-- beats, so it speeds up without a jump
		local rate, d = P.ChaseRate * L.Tempo, L.Doublings
		local phase = if d > 0
			then rate * s.buildBeats * (2 ^ (d * p) - 1) / (d * math.log(2))
			else rate * s.buildBeats * p
		phase = dir * (phase + P.RingLag * r)
		c = lobe(L, u, phase)
		local fill = p ^ P.BuildCurve
		lo, hi = lo + (1 - lo) * fill, hi + (1 - hi) * fill
		g = lo + (hi - lo) * c
		accent = if band(L, u, phase) then 1 - fill else 0
	else
		local accented
		c, accented = shape(P, L, patternOf(s, L), s, u, i, r, dir, beat * L.Tempo, b)
		g = lo + (hi - lo) * c
		accent = if accented then 1 else 0
		if section == HaloShow.SECTION.drop then
			local pump = L.Pump * (1 - (beat - b)) ^ P.PumpCurve
			g += (1 - g) * pump
			accent *= 1 - pump
		end
	end
	if age < math.huge then
		local f = if s.peak
			then L.PeakFlash * math.exp(-age / (L.FlashDecay * P.PeakHold))
			else L.Flash * math.exp(-age / L.FlashDecay)
		g = f + (1 - f) * g
		accent *= 1 - f
	end
	return done(L, g, if allAccent then 1 else accent)
end

return HaloShow
