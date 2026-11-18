--!strict
-- What a tower design recipe builds with (the ContextDesigns* modules): Context.Finish and the shared constructors,
-- already bound to it. Context builds the record once and hands it to each recipe module (a sibling can't require
-- Context). Types only, no values.
--
-- Contract:
--   Deps       { F, floorLine, stack, junction, garden, towers }: Context.Finish; ContextShaft's floor line; ContextStack's
--              floor-plate stack; ContextJunction's junction floor; ContextGarden's garden floor;
--              the skyline's towers (ContextPlan.TOWERS), which a bridge recipe reads its partner from
--   Recipe     one design's recipe: builds the tower k from the design's values D (ContextPlan.DESIGNS[name]) into
--              k's chunk models, the fine-detail families in k.dm
-- ModuleScript at ServerStorage.DalbitContext.ContextRecipe. Mirror of studio/context/ContextRecipe.luau in the
-- project folder.
local Garden = require("./ContextGarden")
local Junction = require("./ContextJunction")
local Shaft = require("./ContextShaft")
local Stack = require("./ContextStack")
local Types = require("./ContextTypes")

export type Deps = {
	F: Types.Finishes,
	floorLine: typeof(({} :: Shaft.Shaft).floorLine),
	stack: typeof(({} :: Stack.Stack).stack),
	junction: typeof(({} :: Junction.Junction).junction),
	garden: typeof(({} :: Garden.Garden).garden),
	towers: { Types.TowerPlan },
}

export type Recipe = (k: Types.TowerBuild, D: Types.Design) -> ()

return {}
