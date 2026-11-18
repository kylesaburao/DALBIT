--!strict
-- A skyline tower from its ContextPlan entry: one Persistent model whose design recipe builds into chunk models
-- (<name>_Shaft, _Crown, ...), with the fine-detail families (mullions, spandrels, lit panels, people) in
-- <name>_Detail, which a client LOD switch can hide. The whole tower is structure, locked (Kit.structural). The
-- recipes are handed in by Context (a sibling can't require Context).
--
-- Contract:
--   ContextTower.new(designs: { [string]: Recipe }) -> Skyline
--   Skyline.tower(folder, t) -> Model      the tower t (a ContextPlan.TOWERS entry) built by designs[t.design], its
--                                          base within the players' reach (DistrictPlan.REACH) colliding, with the
--                                          city screens on its faces (CityScreens)
--   Skyline.skyline(folder)                every ContextPlan tower into folder (a design's sky bridges are inside
--                                          its tower's model)
-- ModuleScript at ServerStorage.DalbitContext.ContextTower. Mirror of studio/context/ContextTower.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local CP = require("./ContextPlan")
local DP = require("./DistrictPlan")
local CityScreens = require("./CityScreens")
local Geom = require("./ContextGeom")
local Recipes = require("./ContextRecipe")
local Types = require("./ContextTypes")

type Recipe = Recipes.Recipe
type TowerPlan = Types.TowerPlan
type TowerBuild = Types.TowerBuild

export type Skyline = {
	tower: (folder: Instance, t: TowerPlan) -> Model,
	skyline: (folder: Instance) -> (),
}

local OPT, persistent, reach = Geom.OPT, Geom.persistent, Geom.reach

local ContextTower = {}

function ContextTower.new(designs: { [string]: Recipe }): Skyline
	-- A skyline tower from its ContextPlan entry, into `folder` as one Persistent model: its design's
	-- recipe builds into chunk models (<name>_Shaft, _Crown, ...), with the fine-detail families
	-- (mullions, spandrels, lit panels, people) in <name>_Detail, which a client LOD switch can hide.
	-- The whole tower is structure, locked (Kit.structural).
	local function tower(folder: Instance, t: TowerPlan): Model
		local D = CP.DESIGNS[t.design]
		local T = CP.TIER
		local model = persistent(t.name)
		model.Parent = folder
		local m0, mflush0 = Kit.chunk(t.name .. "_Shaft")
		local dm0, dflush0 = Kit.chunk(t.name .. "_Detail")
		local k: TowerBuild
		k = {
			model = model,
			t = t,
			T = T,
			rng = Random.new(t.seed),
			c = t.c,
			hx = t.s[1] / 2,
			hy = t.s[2] / 2,
			m = m0,
			mflush = mflush0,
			dm = dm0,
			dflush = dflush0,
			open = function(kind: string)
				k.m, k.mflush = Kit.chunk(t.name .. "_" .. kind)
				k.dm, k.dflush = Kit.chunk(t.name .. "_Detail")
			end,
			flush = function()
				k.mflush(model)
				if #k.dm:GetChildren() > 0 then
					k.dflush(model)
				end
			end,
		}
		designs[t.design](k, D)
		k.flush()
		CityScreens.build(model, t.name, OPT)
		-- the base, from the ground to the players' reach from the district's deck (DistrictPlan.REACH), collides
		reach(model, CP.GROUND_Z + DP.REACH)
		return Kit.structural(model)
	end

	-- Every skyline tower (a design's sky bridges are inside its tower's model).
	local function skyline(folder: Instance)
		for _, t in CP.TOWERS do
			tower(folder, t)
		end
	end

	return { tower = tower, skyline = skyline }
end

return ContextTower
