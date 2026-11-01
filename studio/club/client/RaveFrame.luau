--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): a frame's state, the clock, the section, the level's values and the room's
-- accent.
--   RaveFrame.frame(s, P, level, b, beatLen, sec, swell, base, phraseBase, lsec)
--                               -- this frame's state (fills s): the clock, the section, the level's values
-- The room's accent (s.accent, Violet or Red, and s.allRed) is decided here, the one source RaveRig, ClubRig's wash
-- (through RaveRig's rig attributes) and HaloShow's loop all follow. ClubRave re-exports frame.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveFrame. Mirror of studio/club/client/RaveFrame.luau in the project
-- folder.
local N = require("./RaveNames")
local RaveParams = require("./RaveParams")
local RaveSection = require("./RaveSection")

type Params = RaveParams.Params
type Section = RaveSection.Section

local RaveFrame = {}

-- a float guard, so a drop on a phrase change counts in the phrase it starts
local PHRASE_GUARD = 1e-6

-- a frame's state: filled by frame, then by the lasers (RaveLasers), the cones (RaveCones) and the moment
-- (RaveMoments), each its own fields; RaveRig and HaloShow read it
export type State = { [string]: any }

-- the room's accent in state s: at Club the ClubAccents a phrase each; at Rave and Event the level's Accent, its
-- DropAccent from a drop to the DropPhrases-th phrase change after it, counting only phrase changes at least
-- DropMinBeats after the drop; allRed through a peak drop's first PeakRedBeats beats
local function accent(s: State, P: Params, level: string, b: number, sec: Section, base: number, phraseBase: number)
	local pb = P.PhraseBeats
	local levelValues = P.levels[level]
	if level == N.CLUB or levelValues == nil then
		s.accent = P.clubAccents[s.phrase % #P.clubAccents + 1]
		s.allRed = false
		return
	end
	local since = math.huge
	if sec.dropAge < math.huge then
		local at = b - sec.dropAge - base -- the drop, in beats from the grid's base
		local dropPhrase = math.floor(at / pb + PHRASE_GUARD)
		if (dropPhrase + 1) * pb - at < P.DropMinBeats then
			dropPhrase += 1 -- a drop just before a phrase change counts from that change
		end
		since = s.phrase - (phraseBase + dropPhrase)
	end
	s.accent = if since < levelValues.DropPhrases then levelValues.DropAccent else levelValues.Accent
	s.allRed = sec.peak and sec.dropAge < P.PeakRedBeats
	if s.allRed then
		s.accent = N.RED
	end
end

-- the state for a frame. b is the beats since the clock's anchor (base and phraseBase: the onset clock's re-anchor and
-- its phrase count; 0 for the tempo grid), so phrase = phraseBase + floor((b - base) / PhraseBeats) and beat the beats
-- into it. The level's values L are the next level's through a peak drop's section. dir is +1 on even phrases and -1 on
-- odd ones (the chases and waves reverse each phrase); lsec is the section on the half-beat grid for the lasers
-- (sec where none is given); flashKey is the beat (counted from the drop) of a head and strobe flash, or nil. At Club
-- (no lasers, no beat flashes: P.levels has no Club) only the loop's state is filled
function RaveFrame.frame(
	s: State,
	P: Params,
	level: string,
	b: number,
	beatLen: number,
	sec: Section,
	swell: number,
	base: number,
	phraseBase: number,
	lsec: Section?
): State
	local pb = P.PhraseBeats
	local rel = b - base
	local L = P.levels[level]
	if L ~= nil and sec.peak and sec.section == N.DROP then
		L = P.levels[N.EVENT]
	end
	s.level, s.L, s.b, s.beatLen = level, L, b, beatLen
	s.beatsPerPhrase = pb
	s.phrase = phraseBase + math.floor(rel / pb)
	s.beat = rel % pb
	s.dir = if s.phrase % 2 == 0 then 1 else -1
	s.section, s.buildProgress, s.dropAge, s.breakAge, s.peak =
		sec.section, sec.buildProgress, sec.dropAge, sec.breakAge, sec.peak
	s.buildBeats, s.beatsToDrop = sec.buildBeats, sec.beatsToDrop
	s.levelCones = P.cones.levels[level]
	s.reduceMotion, s.swell = false, swell
	accent(s, P, level, b, sec, base, phraseBase)
	if L == nil then
		s.flashKey = nil
		return s
	end
	local ls = if lsec ~= nil then lsec else sec
	s.lsection, s.ldropAge, s.lbuildProgress, s.lpeak = ls.section, ls.dropAge, ls.buildProgress, ls.peak
	local age = math.floor(sec.dropAge)
	local flashing = sec.section == N.DROP and sec.dropAge < L.FlashBeats and age % L.FlashEvery == 0
	s.flashKey = if flashing then age else nil
	return s
end

return table.freeze(RaveFrame)
