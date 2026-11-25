--!strict
-- CoordPatterns: the patterns the slot plays (brief 85 item 7), in pick order (PatternSlot.pick takes the first that plays
-- a run), each built for both venues and checked (PatternSlot.check) once. A pattern's data module adds one line to
-- BUILDERS; nothing else changes to play it. A pattern that fails its check is left out, warned with its name. The
-- spec's pick: intro RUNWAY; main CAROUSEL on the odd phrases and KICK WAVE on the even; build RISER; drop BURST; calm
-- and rest CANOPY; outro RUNWAY reversed (each pattern's own entries say which sections and phrases it plays). The test
-- pattern (CoordTestPattern) is not in the list.
--   CoordPatterns.build(values, warn) -> { Pattern }
--     every builder's pattern over values (PatternValues.fromKit's), frozen, the ones that pass PatternSlot.check with
--     values.reduceFadeBeats, in BUILDERS' order
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_venue_orders.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.CoordPatterns. Mirror of studio/club/client/Show/Coord/CoordPatterns.luau.
local Burst = require("./Patterns/Burst")
local Canopy = require("./Patterns/Canopy")
local Carousel = require("./Patterns/Carousel")
local CoordTypes = require("./CoordTypes")
local KickWave = require("./Patterns/KickWave")
local PatternSlot = require("./PatternSlot")
local PatternValues = require("./Patterns/PatternValues")
local Riser = require("./Patterns/Riser")
local Runway = require("./Patterns/Runway")

type Pattern = CoordTypes.Pattern
type Values = PatternValues.Values

local MODULE = "CoordPatterns"
local REFUSED = "a pattern fails PatternSlot.check; the slot leaves it out"

-- one pattern's builder: the values in, the pattern out
export type Builder = (values: Values) -> Pattern

local BUILDERS: { Builder } = table.freeze({
	Runway.build,
	Carousel.build,
	KickWave.build,
	Riser.build,
	Burst.build,
	Canopy.build,
})

local CoordPatterns = {}

function CoordPatterns.build(values: Values, warn: (message: string) -> ()): { Pattern }
	local out: { Pattern } = {}
	for _, builder in BUILDERS do
		local pattern = builder(values)
		if PatternSlot.check(pattern, values.reduceFadeBeats).ok then
			table.insert(out, pattern)
		else
			warn(MODULE .. ": " .. REFUSED .. " (" .. pattern.name .. ")")
		end
	end
	return table.freeze(out)
end

return table.freeze(CoordPatterns)
