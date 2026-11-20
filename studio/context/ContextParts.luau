--!strict
-- The context kit's parts, made with Context.Finish: the sibling constructors that build with the finishes, the ten
-- design recipes and what builds from them (the skyline, Dalbit's own tower and the air taxis). Context hands its
-- finishes in (a sibling can't require Context) and makes the parts when one of its functions is called, so no part
-- holds a finish at load.
--
-- Contract:
--   ContextParts.new(F: Finishes) -> Parts
--   Parts.shaft, .junction, .crown, .stack, .garden   ContextShaft, ContextJunction, ContextCrown, ContextStack and
--                                                     ContextGarden's constructors, made with F
--   Parts.designs                                     the design recipes by ContextPlan.DESIGNS name
--   Parts.skyline, .ownTower, .taxi                   ContextTower's, ContextOwnTower's and ContextTaxi's
-- ModuleScript at ServerStorage.DalbitContext.ContextParts. Mirror of studio/context/ContextParts.luau in the project
-- folder.
local CP = require("./ContextPlan")
local Crowns = require("./ContextCrown")
local Gardens = require("./ContextGarden")
local Junctions = require("./ContextJunction")
local Natures = require("./ContextDesignsNature")
local OwnTowers = require("./ContextOwnTower")
local Recipes = require("./ContextRecipe")
local Shafts = require("./ContextShaft")
local Slabs = require("./ContextDesignsSlabs")
local Stacks = require("./ContextStack")
local Taxis = require("./ContextTaxi")
local Towers = require("./ContextTower")
local Traditions = require("./ContextDesignsTradition")
local Types = require("./ContextTypes")

export type Parts = {
	shaft: Shafts.Shaft,
	junction: Junctions.Junction,
	crown: Crowns.Crown,
	stack: Stacks.Stack,
	garden: Gardens.Garden,
	designs: { [string]: Recipes.Recipe },
	skyline: Towers.Skyline,
	ownTower: OwnTowers.OwnTower,
	taxi: Taxis.Taxi,
}

local ContextParts = {}

function ContextParts.new(F: Types.Finishes): Parts
	local shaft = Shafts.new(F)
	local junction = Junctions.new(F)
	local crown = Crowns.new(F)
	local stack = Stacks.new(F, shaft)
	local garden = Gardens.new(F)
	local deps: Recipes.Deps = {
		F = F,
		floorLine = shaft.floorLine,
		stack = stack.stack,
		junction = junction.junction,
		garden = garden.garden,
		towers = CP.TOWERS :: { Types.TowerPlan },
	}
	local tradition = Traditions.new(deps)
	local nature = Natures.new(deps)
	local slabs = Slabs.new(deps)
	local designs: { [string]: Recipes.Recipe } = {
		hanji_lantern = tradition.hanji_lantern,
		dancheong_frame = slabs.dancheong_frame,
		jade_pagoda = tradition.jade_pagoda,
		dragon_garden = nature.dragon_garden,
		lotus_star = nature.lotus_star,
		bamboo_prism = nature.bamboo_prism,
		ink_stone = tradition.ink_stone,
		garden_breaks = nature.garden_breaks,
		sky_park = slabs.sky_park,
		conservatory_ring = slabs.conservatory_ring,
	}
	return {
		shaft = shaft,
		junction = junction,
		crown = crown,
		stack = stack,
		garden = garden,
		designs = designs,
		skyline = Towers.new(designs),
		ownTower = OwnTowers.new(shaft.segment, junction.junction, crown.crown),
		taxi = Taxis.new(F),
	}
end

return ContextParts
