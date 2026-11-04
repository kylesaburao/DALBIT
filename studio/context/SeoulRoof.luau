--!strict
-- The Seoul 2100 stadium roof's section constructor (brief 42, answers 119 to 131; b1's): SeoulBuild's module for the
-- Roof section (SeoulNames.Modules.Roof), built last. Every part of the roof is a row of SeoulPlan.Roof (written by
-- studio/context/seoul_roof.py and its spines, edges, ribs and skin modules), so the constructor hands the whole table
-- set to s1's shared row builder in one call and adds nothing of its own. The names its rows use are SeoulNames.Roof.
--   SeoulRoof.build(parent, plan, kit): SeoulBuild's constructor (SeoulParts.Constructor):
--     SeoulRows.build(parent, plan.Roof, plan, kit), which checks every row first and errors whole on a bad one.
-- ModuleScript at ServerStorage.DalbitContext.SeoulRoof. Mirror of studio/context/SeoulRoof.luau in the project folder.
local SeoulParts = require("./SeoulParts")
local SeoulRows = require("./SeoulRows")

type SeoulPlan = SeoulParts.SeoulPlan
type SeoulKit = SeoulParts.SeoulKit

local function build(parent: Model, plan: SeoulPlan, kit: SeoulKit)
	SeoulRows.build(parent, plan.Roof, plan, kit)
end

local SeoulRoof: SeoulParts.SectionModule = table.freeze({ build = build })

return SeoulRoof
