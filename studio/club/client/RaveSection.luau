--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): where a track stands, a drop, a break, a build or main.
--   RaveSection.newSection()    -- a section record, as at the track's start with no map
--   RaveSection.section(sec, cues, pos, beatLen, rampBeats)
--                               -- where pos stands in a track's cue map (fills sec)
--   RaveSection.detected(sec, now, dropAt, bursting, beatLen)
--                               -- the same from ClubRig's loudness detector (a track with no map)
-- ClubRave re-exports all three. Pure: plain numbers and tables.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveSection. Mirror of studio/club/client/RaveSection.luau in the
-- project folder.
local N = require("./RaveNames")
local RaveClock = require("./RaveClock")

type Cue = RaveClock.Cue

local RaveSection = {}

-- a float guard, so a build running to the drop's own time never divides by zero
local MIN_SPAN = 1e-9

export type Section = {
	section: string,
	dropAt: number?,
	dropAge: number,
	breakAge: number,
	buildProgress: number,
	buildBeats: number,
	beatsToDrop: number,
	peak: boolean,
}

function RaveSection.newSection(): Section
	return {
		section = N.MAIN,
		dropAt = nil,
		dropAge = math.huge,
		breakAge = math.huge,
		buildProgress = 0,
		buildBeats = 1,
		beatsToDrop = math.huge,
		peak = false,
	}
end

-- the cues at pos: the drop in force (a drop, or a burst inside a drop), the last break and build at or before pos (a
-- build cue ahead of pos counts too), and the next drop after pos
local function cuesAt(cues: { Cue }, pos: number): (Cue?, Cue?, Cue?, Cue?)
	local drop: Cue?, brk: Cue?, nextDrop: Cue?, build: Cue? = nil, nil, nil, nil
	for _, c in cues do
		if c.t <= pos then
			if c.kind == N.CUE.DROP or (c.kind == N.CUE.BURST and drop ~= nil and (brk == nil or drop.t >= brk.t)) then
				drop = c
			elseif c.kind == N.CUE.BREAK then
				brk = c
			elseif c.kind == N.CUE.BUILD then
				build = c
			end
		elseif c.kind == N.CUE.DROP then
			nextDrop = c
			break
		elseif c.kind == N.CUE.BUILD then
			build = c
		end
	end
	return drop, brk, nextDrop, build
end

-- sec from the cue map's cues (ClubCues.parse's, in time order; a cue's peak is true for a drop flagged "peak") at
-- pos: a drop starts a drop section, a burst inside one starts it again (its fan and flashes; a burst in a break is
-- left out, so the build into the next drop still runs), a break starts a break; the build is the ramp into the next
-- drop, from the last build cue between the break and it, else rampBeats beats before it (never before the break),
-- buildProgress running 0 to 1 across it and reaching 1 on the drop's time, buildBeats its whole length in beats
-- (rampBeats outside one); beatsToDrop the beats to the next drop (math.huge with none ahead)
function RaveSection.section(sec: Section, cues: { Cue }, pos: number, beatLen: number, rampBeats: number)
	local drop, brk, nextDrop, build = cuesAt(cues, pos)
	sec.dropAt = if drop ~= nil then drop.t else nil
	sec.dropAge = if drop ~= nil then (pos - drop.t) / beatLen else math.huge
	sec.breakAge = if brk ~= nil then (pos - brk.t) / beatLen else math.huge
	sec.peak = drop ~= nil and drop.peak == true
	sec.buildProgress = 0
	sec.buildBeats = rampBeats
	sec.beatsToDrop = if nextDrop ~= nil then (nextDrop.t - pos) / beatLen else math.huge
	if drop ~= nil and (brk == nil or drop.t >= brk.t) then
		sec.section = N.DROP
		return
	end
	if nextDrop ~= nil then
		-- the build cue counts only after the last drop or break
		local after = math.max(if drop ~= nil then drop.t else -math.huge, if brk ~= nil then brk.t else -math.huge)
		local start = if build ~= nil
				and build.t > after
				and build.t < nextDrop.t
			then build.t
			else math.max(nextDrop.t - rampBeats * beatLen, after)
		if pos >= start then
			sec.section = N.BUILD
			sec.buildProgress = math.clamp((pos - start) / math.max(nextDrop.t - start, MIN_SPAN), 0, 1)
			sec.buildBeats = (nextDrop.t - start) / beatLen
			return
		end
	end
	sec.section = if brk ~= nil then N.BREAK else N.MAIN
end

function RaveSection.detected(sec: Section, now: number, dropAt: number?, bursting: boolean, beatLen: number)
	sec.dropAt = dropAt
	sec.dropAge = if dropAt ~= nil then (now - dropAt) / beatLen else math.huge
	sec.breakAge = math.huge
	sec.peak = false
	sec.buildProgress = 0
	sec.buildBeats = 1
	sec.beatsToDrop = math.huge
	sec.section = if bursting then N.DROP else N.MAIN
end

return table.freeze(RaveSection)
