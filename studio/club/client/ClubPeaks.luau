--!strict
-- ECLIPSE's peak drops (README "ECLIPSE blasts"): which of a track's cue map's peak drops ("76.10 drop peak") the music
-- reached this frame, for the CO2 jets and the confetti. Pure Luau over ClubCues' reader (its parse, its re-indexing on
-- a new track or map, the first frame and a seek, and its due cues), so the peaks follow the same rule as ClubRig's
-- looks: a cue fires once as the track's TimePosition reaches it, and a cue the music jumped past never fires.
--   ClubPeaks.new(warn)                                  -- a reader (ClubCues.new: warn takes its skipped entries)
--   ClubPeaks.step(r, track, map, pos, prev, dt, seekJump) -> number
--       one frame: how many peak drops reached their time; track is the music player's Track attribute, map that
--       track's cue string (nil or "" for none), pos and prev its TimePosition this frame and last (prev nil on the
--       first), dt the playback this frame should have advanced it (0 while it is not playing), seekJump
--       Kit.ClubLife.Client.SeekJump
-- Tested by studio/club/tests/blasts.luau. ModuleScript at ReplicatedStorage.DalbitClub.ClubPeaks. Mirror of
-- studio/club/client/ClubPeaks.luau in the project folder.
local ClubCues = require("./ClubCues")

local ClubPeaks = {}

export type Reader = ClubCues.Reader

-- the peaks need no early cues and no burst hold: no lead, no window
local NO_LEAD, NO_WINDOW = 0, 0

function ClubPeaks.new(warn: (string) -> ()): Reader
	return ClubCues.new(warn)
end

function ClubPeaks.step(
	r: Reader,
	track: string?,
	map: string?,
	pos: number,
	prev: number?,
	dt: number,
	seekJump: number
): number
	local _, due = ClubCues.step(r, track, map, pos, prev, dt, NO_LEAD, seekJump, NO_WINDOW)
	-- the due cues are the reader's last #due, in order, just before its next due index
	local peaks = 0
	for i = r.due - #due, r.due - 1 do
		local cue = r.cues[i]
		if cue.kind == ClubCues.KIND.drop and cue.peak then
			peaks += 1
		end
	end
	return peaks
end

return table.freeze(ClubPeaks)
