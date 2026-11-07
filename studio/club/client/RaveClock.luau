--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the rave's beat clock.
--   RaveClock.anchor(cues)      -- the beat grid's anchor: the first drop's time, or 0 (the track's start)
--   RaveClock.tempoBeat(bpm, maxRate)
--                               -- the grid's beat length, in seconds: a beat at bpm, counted half time (and again)
--                               -- while it would come more than maxRate times a second
--   RaveClock.newOnsets(beatLen), RaveClock.onset(c, now, slowest, fastest), RaveClock.onsetBeats(c, now),
--   RaveClock.reanchor(c, now)  -- the fallback clock on ClubRig's Beat onsets (a track with no published tempo)
-- Every beat the rave counts comes at most Kit.Detail.FLASH_CALM_RATE (the floor, not the flash cap) a second, so the loop's and the lasers'
-- once-a-beat flashes and pumps keep under it at any tempo: a faster track is counted half time.
-- ClubRave re-exports all of them. Pure: plain numbers and tables.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveClock. Mirror of studio/club/client/RaveClock.luau in the project
-- folder.
local N = require("./RaveNames")

local RaveClock = {}

local SECONDS_PER_MINUTE = 60

-- a cue in a track's cue map (ClubCues.parse's): its time in seconds, its kind, and for a drop whether it is a peak
export type Cue = { t: number, kind: string, peak: boolean? }

function RaveClock.tempoBeat(bpm: number, maxRate: number): number
	local len = SECONDS_PER_MINUTE / bpm
	while len < 1 / maxRate do
		len *= 2
	end
	return len
end

function RaveClock.anchor(cues: { Cue }): number
	for _, c in cues do
		if c.kind == N.CUE.DROP then
			return c.t
		end
	end
	return 0
end

-- the onset clock: count (onsets so far), last (the last onset's time), len (the beat's length: the last onset gap
-- under `slowest`, else as it was), base (the beats at the last re-anchor), phrases (the phrase count at it). An onset
-- under `fastest` (1 / FLASH_CALM_RATE) after the last one counted is not counted, so a fast track counts half time
export type Onsets = { count: number, last: number?, len: number, base: number, phrases: number }

function RaveClock.newOnsets(beatLen: number): Onsets
	return { count = 0, last = nil, len = beatLen, base = 0, phrases = 0 }
end

function RaveClock.onset(c: Onsets, now: number, slowest: number, fastest: number)
	local last = c.last
	if last ~= nil and now - last < fastest then
		return
	end
	if last ~= nil and now - last <= slowest then
		c.len = now - last
	end
	c.last = now
	c.count += 1
end

-- the beats so far: whole onsets, and the way through the next by the beat's length (held at the next whole beat
-- until its onset comes), so the count never runs backward
function RaveClock.onsetBeats(c: Onsets, now: number): number
	local last = c.last
	return c.count + (if last ~= nil then math.min((now - last) / c.len, 1) else 0)
end

-- a drop: a new phrase starts now
function RaveClock.reanchor(c: Onsets, now: number, phraseBeats: number)
	local b = RaveClock.onsetBeats(c, now)
	c.phrases += math.floor((b - c.base) / phraseBeats) + 1
	c.base = b
end

return table.freeze(RaveClock)
