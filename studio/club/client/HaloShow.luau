-- ECLIPSE's overhead loop in the rave (brief 18 item 21, README "ECLIPSE rave"): the pure half of the loop's patterns,
-- plain numbers and strings, so ReplicatedStorage.DalbitClub.RaveRig lights the halo's glow lines and the corona from it
-- on each client and the offline tests (studio/club/tests/halo.luau) drive it. At Normal ClubRig breathes the loop as
-- ever and this module is not called; with reduce motion on a player stays at Normal.
--   HaloShow.params(attrs)   -- the loop's values from ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Rave.Halo,
--                            -- published as RaveHalo_<Name> and RaveHalo_<Level>_<Name>), or nil until every one is
--                            -- there and its pattern list reads. Call it when the attributes change, not each frame
--   HaloShow.glow(s, P, u, i, ring)
--                            -- how lit (0..1) one glow segment is: RaveRig writes its Transparency as
--                            -- Dim * (1 - glow), as ClubRig does the loop's (the corona at CoronaGlow of it). s is
--                            -- RaveRig's state, P from params, u the segment's plan angle round the pit's centre
--                            -- (0..1, a turn), i its place in its ring sorted by u, ring one of HaloShow.RINGS.
--                            -- Allocates nothing
-- The state s: level ("Rave" or "Event"); beat (0..beatsPerPhrase, continuous) since the phrase began; beatsPerPhrase;
-- phrase (an integer, negative before the first drop); section ("main", "build", "drop" or "break"); buildProgress
-- (0..1, 1 on the drop's time); dropAge and breakAge (beats since the last drop and break, math.huge for none); peak
-- (the last drop was a peak); swell (the loop's glow in ClubRig's show today, GlowMin to 1).
-- The look, every level's own values (Levels.Rave, Levels.Event):
--   a chase: Lobes bright lobes round each ring, each Sharp-ened (a raised cosine to that power), stepping Rate lobe
--     spacings a beat, the next ring RingLag of a spacing behind; it turns the other way each phrase. A lobe's crest
--     lifts the swell Lift of the way to full; its trough falls to Floor of the swell.
--   a pattern over it (main and drop), one each phrase in Patterns' order: all; halves (the two halves of each ring
--     swap each beat, the rings opposite); alternate (every other segment, swapping each beat); quarters (one quarter
--     lit, stepping round a quarter a beat the chase's way); rings (one ring lit a beat, in RINGS' order); sparkle
--     (SparkleShare of the segments, a new spread each beat). An unlit segment glows at MaskFloor of its chase.
--   a drop: each beat a whole-loop pump, Pump of the way to full, falling over the beat by the power PumpCurve.
--   a build: the chase speeds up to BuildSpeed times its rate and its troughs fill as the build runs, its crests
--     climbing from the swell to full by the power BuildCurve, so the whole loop reaches full on the drop.
--   a flash on each drop: the whole loop Flash of the way to full (PeakFlash on a peak), falling with time constant
--     FlashDecay beats (PeakHold times that on a peak); not in a break.
--   a break: dark for BlackBeats, then one dim lobe (Ember of the swell at its crest) fades in over EmberBeats and
--     drifts once round the ring each phrase.
-- The pumps and the patterns' steps come once a beat, under FLASH_MAX_RATE (the user's flash cap) up to its tempo
-- times 60; ECLIPSE's tracks are slower.
-- ModuleScript at ReplicatedStorage.DalbitClub.HaloShow. Mirror of studio/club/client/HaloShow.luau in the project folder.
local HaloShow = {}

export type State = {
	level: string,
	beat: number,
	beatsPerPhrase: number,
	phrase: number,
	section: string,
	buildProgress: number,
	dropAge: number,
	breakAge: number,
	peak: boolean,
	swell: number,
}
export type Level = { [string]: number }
export type Params = { [string]: any, levels: { [string]: Level }, patterns: { number } }

local TURN = 2 * math.pi -- a full turn, in radians
-- the golden ratio's fraction: n times it, taken mod 1, spreads any run of n evenly over 0..1 (the sparkle's spread)
local GOLDEN = (math.sqrt(5) - 1) / 2

HaloShow.RINGS = { "Outer", "Inner", "Corona" }
HaloShow.PATTERNS = { "all", "halves", "alternate", "quarters", "rings", "sparkle" }
-- the published values: the shared ones (RaveHalo_<Name>) and each level's (RaveHalo_<Level>_<Name>)
HaloShow.SHARED = { "Patterns", "RingLag", "SparkleShare", "PumpCurve", "BuildSpeed", "BuildCurve", "PeakFlash",
	"PeakHold", "BlackBeats", "EmberBeats" }
HaloShow.LEVEL = { "Lobes", "Sharp", "Rate", "Lift", "Floor", "MaskFloor", "Pump", "Flash", "FlashDecay", "Ember" }
HaloShow.LEVELS = { "Rave", "Event" }

local ringAt = {}
for k, name in HaloShow.RINGS do
	ringAt[name] = k - 1
end
local patternAt = {}
for k, name in HaloShow.PATTERNS do
	patternAt[name] = k
end

function HaloShow.params(attrs: { [string]: any }): Params?
	local P: Params = { levels = {}, patterns = {} }
	for _, name in HaloShow.SHARED do
		local v = attrs["RaveHalo_" .. name]
		if v == nil then
			return nil
		end
		P[name] = v
	end
	for _, level in HaloShow.LEVELS do
		local L: Level = {}
		for _, name in HaloShow.LEVEL do
			local v = attrs["RaveHalo_" .. level .. "_" .. name]
			if v == nil then
				return nil
			end
			L[name] = v
		end
		P.levels[level] = L
	end
	for _, entry in string.split(P.Patterns, ",") do
		local id = patternAt[string.match(entry, "^%s*(.-)%s*$")]
		if not id then
			return nil
		end
		table.insert(P.patterns, id)
	end
	return P
end

-- the chase's raised-cosine lobe at u, phase in lobe spacings
local function lobe(L: Level, u: number, phase: number): number
	return ((1 + math.cos(TURN * (L.Lobes * u - phase))) / 2) ^ L.Sharp
end

-- whether the phrase's pattern lights segment (u, i) of ring r (0-based) on beat b (an integer), the chase turning dir
local function lit(P: Params, pattern: number, s: State, u: number, i: number, r: number, b: number,
	dir: number): boolean
	if pattern == 2 then -- halves
		return (math.floor(2 * u) + b + r) % 2 == 0
	elseif pattern == 3 then -- alternate
		return (i + b) % 2 == 0
	elseif pattern == 4 then -- quarters
		return math.floor(4 * u) == (dir * b) % 4
	elseif pattern == 5 then -- rings
		return r == b % #HaloShow.RINGS
	elseif pattern == 6 then -- sparkle
		return (i * GOLDEN + (b + r * s.beatsPerPhrase) * GOLDEN * GOLDEN) % 1 < P.SparkleShare
	end
	return true
end

function HaloShow.glow(s: State, P: Params, u: number, i: number, ring: string): number
	local L = P.levels[s.level]
	local swell = s.swell
	if not L then
		return swell
	end
	local r = ringAt[ring] or 0
	local dir = s.phrase % 2 == 0 and 1 or -1
	local beat, section = s.beat, s.section
	if section == "break" then
		local age = s.breakAge - P.BlackBeats
		if age <= 0 then
			return 0
		end
		local ember = L.Ember * swell * math.min(age / P.EmberBeats, 1)
		return ember * ((1 + math.cos(TURN * (u - dir * beat / s.beatsPerPhrase))) / 2)
	end
	local g: number
	if section == "build" then
		local p = math.clamp(s.buildProgress, 0, 1)
		local rate = L.Rate * (1 + (P.BuildSpeed - 1) * p)
		local c = lobe(L, u, dir * (rate * beat + P.RingLag * r))
		g = (swell + (1 - swell) * p ^ P.BuildCurve) * (p + (1 - p) * c)
	else
		local b = math.floor(beat)
		local c = lobe(L, u, dir * (L.Rate * beat + P.RingLag * r))
		local lo, hi = swell * L.Floor, swell + (1 - swell) * L.Lift
		g = lo + (hi - lo) * c
		if not lit(P, P.patterns[s.phrase % #P.patterns + 1], s, u, i, r, b, dir) then
			g *= L.MaskFloor
		end
		if section == "drop" then
			local pump = L.Pump * (1 - (beat - b)) ^ P.PumpCurve
			g += (1 - g) * pump
		end
	end
	local age = s.dropAge
	if age < math.huge then
		local f = s.peak and P.PeakFlash * math.exp(-age / (L.FlashDecay * P.PeakHold))
			or L.Flash * math.exp(-age / L.FlashDecay)
		g = f + (1 - f) * g
	end
	return math.clamp(g, 0, 1)
end

return HaloShow
