--!strict
-- The Seoul 2100 technical levels' section constructor (brief 42, s5): SeoulBuild's module for the Below section
-- (SeoulNames.Modules.Below). Every part below the stadium is a row of SeoulPlan.Below (written by
-- studio/context/seoul_below.py and its fit-out modules: corridors, stairs and the pits, lifts, crew rooms, stores,
-- the dock and the plant), so the constructor hands the whole table set to s1's shared row builder in one call and
-- adds nothing of its own; the section's layout records beside the rows (Levels, Rooms, Corridors, Stairs, Lifts,
-- LiftFields, StaffSpots, Heads and the rest) are data for the checks, b3's lifts and peers, which the row builder
-- leaves alone.
--   SeoulBelow.build(parent, plan, kit): SeoulBuild's constructor (SeoulParts.Constructor):
--     SeoulRows.build(parent, plan.Below, plan, kit), which checks every row first and errors whole on a bad one.
-- Test: python3 studio/gates/luau_bundle.py studio/context/tests/seoul_below.luau kit
--     studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau
--     studio/context/SeoulBelow.luau
-- ModuleScript at ServerStorage.DalbitContext.SeoulBelow. Mirror of studio/context/SeoulBelow.luau in the project
-- folder.
local SeoulParts = require("./SeoulParts")
local SeoulRows = require("./SeoulRows")

type SeoulPlan = SeoulParts.SeoulPlan
type SeoulKit = SeoulParts.SeoulKit

local function build(parent: Model, plan: SeoulPlan, kit: SeoulKit)
	SeoulRows.build(parent, plan.Below, plan, kit)
end

local SeoulBelow: SeoulParts.SectionModule = table.freeze({ build = build })

return SeoulBelow
