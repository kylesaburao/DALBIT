--!strict
-- The Seoul 2100 stadium's section constructor (brief 42, s2): SeoulBuild's module for the Stadium section
-- (SeoulNames.Modules.Stadium). Every part of the stadium is a row of SeoulPlan.Stadium (written by
-- studio/context/seoul_stadium.py and its section modules), so the constructor hands the whole table set to s1's
-- shared row builder in one call, with the section's show runs marked (the wall's fork lines, brief 56 item 17,
-- seoul_stadium_wall_fork_runs' Show); the section's other keys (its entrances, interfaces, omitted, built, the drum's
-- and stage's records, SeoulNames.Stadium.Key, and the runs' ArchDomains) are data for the checks, for peers and for the
-- show plan, which the row builder leaves alone. The names its rows use are SeoulNames.Stadium.
--   SeoulStadium.build(parent, plan, kit): SeoulBuild's constructor (SeoulParts.Constructor):
--     SeoulRows.build(parent, SeoulShow.markRuns(plan.Stadium, kit, SeoulNames.Plan.Stadium), plan, kit): each run's
--     model tagged VenueNames.Tag.Fixture with Attr.Run and Attr.Venue (a Stadium table without a Show builds as it
--     is), then every row checked first, erroring whole on a bad one.
-- Test: python3 studio/gates/luau_bundle.py studio/context/tests/seoul_stadium.luau kit
--     studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau
--     studio/context/SeoulShow.luau studio/context/SeoulStadium.luau
-- ModuleScript at ServerStorage.DalbitContext.SeoulStadium. Mirror of studio/context/SeoulStadium.luau in the project
-- folder.
local SeoulNames = require("./SeoulNames")
local SeoulParts = require("./SeoulParts")
local SeoulRows = require("./SeoulRows")
local SeoulShow = require("./SeoulShow")

type SeoulPlan = SeoulParts.SeoulPlan
type SeoulKit = SeoulParts.SeoulKit

local function build(parent: Model, plan: SeoulPlan, kit: SeoulKit)
	SeoulRows.build(parent, SeoulShow.markRuns(plan.Stadium, kit, SeoulNames.Plan.Stadium), plan, kit)
end

local SeoulStadium: SeoulParts.SectionModule = table.freeze({ build = build })

return SeoulStadium
