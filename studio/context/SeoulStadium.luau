--!strict
-- The Seoul 2100 stadium's section constructor (brief 42, s2): SeoulBuild's module for the Stadium section
-- (SeoulNames.Modules.Stadium). Every part of the stadium is a row of SeoulPlan.Stadium (written by
-- studio/context/seoul_stadium.py and its floor, drum, entrances and stage modules), so the constructor hands the whole
-- table set to s1's shared row builder in one call and adds nothing of its own; the section's other keys (its
-- entrances, interfaces, omitted, built and the drum's and stage's records, SeoulNames.Stadium.Key) are data for the
-- checks and for peers, which the row builder leaves alone. The names its rows use are SeoulNames.Stadium.
--   SeoulStadium.build(parent, plan, kit): SeoulBuild's constructor (SeoulParts.Constructor):
--     SeoulRows.build(parent, plan.Stadium, plan, kit), which checks every row first and errors whole on a bad one.
-- Test: python3 studio/gates/luau_bundle.py studio/context/tests/seoul_stadium.luau kit
--     studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau
--     studio/context/SeoulStadium.luau
-- ModuleScript at ServerStorage.DalbitContext.SeoulStadium. Mirror of studio/context/SeoulStadium.luau in the project
-- folder.
local SeoulParts = require("./SeoulParts")
local SeoulRows = require("./SeoulRows")

type SeoulPlan = SeoulParts.SeoulPlan
type SeoulKit = SeoulParts.SeoulKit

local function build(parent: Model, plan: SeoulPlan, kit: SeoulKit)
	SeoulRows.build(parent, plan.Stadium, plan, kit)
end

local SeoulStadium: SeoulParts.SectionModule = table.freeze({ build = build })

return SeoulStadium
