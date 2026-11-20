--!strict
-- The tracks the club's show and laser suites run on, a small sample so each suite fits the 5 s test budget
-- (docs/DECISIONS.md "Luau test budget": the suites that guard a user's rule are cut to small checks, each still
-- checking its rule). Not a suite: eclipse_spans, flash_cap, laser_fit and rave_show require it.
--   SampleTracks.PER_VENUE            how many of a venue's tracks a suite takes
--   SampleTracks.take(keys) -> { string }   the first PER_VENUE of a venue's tracks, in the order given
local SampleTracks = {}

SampleTracks.PER_VENUE = 1

function SampleTracks.take(keys: { string }): { string }
	return table.move(keys, 1, math.min(SampleTracks.PER_VENUE, #keys), 1, {})
end

return SampleTracks
