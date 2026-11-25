--!strict
-- CoordPatterns: the patterns the slot plays (brief 85 item 7), in pick order (PatternSlot.pick takes the first that plays
-- a run), each built for the venues and checked (PatternSlot.check) once. A pattern's data module adds one line to
-- BUILDERS; nothing else changes to play it. A pattern that fails its check is left out, warned with its name.
--   CoordPatterns.build(venues, tuning, warn) -> { Pattern }
--     every builder's pattern for venues (Kit.ShowVenues entries' Id) with tuning (Kit.ShowCoord), frozen, the ones that
--     pass PatternSlot.check, in BUILDERS' order
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_resolve.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.CoordPatterns. Mirror of studio/club/client/Show/Coord/CoordPatterns.luau.
local CoordTestPattern = require("./CoordTestPattern")
local CoordTypes = require("./CoordTypes")
local PatternSlot = require("./PatternSlot")

type Pattern = CoordTypes.Pattern

local MODULE = "CoordPatterns"
local REFUSED = "a pattern fails PatternSlot.check; the slot leaves it out"

-- one pattern's builder: its venues and Kit.ShowCoord in, the pattern out
export type Builder = (venues: { string }, tuning: CoordTypes.Tuning) -> Pattern

local BUILDERS: { Builder } = table.freeze({
	function(venues: { string }, tuning: CoordTypes.Tuning): Pattern
		return CoordTestPattern.build(venues, tuning.Landing.Brightness)
	end,
})

local CoordPatterns = {}

function CoordPatterns.build(
	venues: { string },
	tuning: CoordTypes.Tuning,
	warn: (message: string) -> ()
): { Pattern }
	local out: { Pattern } = {}
	for _, builder in BUILDERS do
		local pattern = builder(venues, tuning)
		if PatternSlot.check(pattern, tuning.Grid.ReduceFadeBeats).ok then
			table.insert(out, pattern)
		else
			warn(MODULE .. ": " .. REFUSED .. " (" .. pattern.name .. ")")
		end
	end
	return table.freeze(out)
end

return table.freeze(CoordPatterns)
