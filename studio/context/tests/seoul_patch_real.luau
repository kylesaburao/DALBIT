--!strict
-- Builds real Seoul sections on seoul_mock for seoul_patch.luau, seoul_patch_delivery.luau and the fingerprint's tests: the
-- real Kit, the real constructors and the real Context.Finish values (read from Context.luau's source).
--   Real.builder(Mock, modules, sources) -> (sectionKey) -> Model: a function that builds that section (SeoulNames.Plan's
--     key) into a new unparented Model named as the section, the way SeoulBuild.buildWith does.
-- modules holds the tree's required values and sources its module text, so a caller can name any commit's tree.
-- Stadium, Towers and Roof are always available. A Scripts row finds its scripts in SeoulRows' script.Parent, which holds
-- a stand-in for each script SeoulNames.Scripts names (Mock.allowlistScripts). Below, Production and Site need their
-- optional sources and modules. With sources.walls and modules.BuildNames, gates are the real Walls over a stand-in
-- DoorSwing template (Mock.script); without them, a Walls that does nothing, since a gate's swing moves nothing a patch reads. Site's StreetKit runs over a stand-in Fitout (its
-- planter: one anchored box part and the soil's height, as seoul_site.luau's) and an empty Hall, which it doesn't call.
-- Not a suite: its callers are.
export type Modules = {
	SeoulNames: any,
	SeoulPlan: any,
	VenueNames: any,
	BuildNames: any?,
	DistrictPlan: any?,
}

export type Sources = {
	kit: string,
	parts: string,
	read: string,
	rows: string,
	show: string,
	facade: string,
	towers: string,
	stadium: string,
	roof: string,
	context: string,
	below: string?,
	production: string?,
	sound: string?,
	street: string?,
	site: string?,
	walls: string?,
}

local FINISH_BLOCK = "\nContext%.Finish = ({.-\n})"
local FINISH_LOCALS = "local M, rgb = Enum.Material, Color3.fromRGB\nreturn "
local FINISH_CHUNK = "Context.Finish"

local SCRIPT_CLASS = "Script"
local PART_CLASS = "Part"
local PLANTER_NAME = "PlanterBox"
local PLANTER_SOIL = 1
-- what the DoorSwing template's stand-in holds as its Source: any fixed text
local TEMPLATE_SOURCE = "-- DoorSwing"

local Real = {}

local function nothing() end

-- SeoulRows' modules: base, and a stand-in for each script the Scripts allowlist names (Mock.allowlistScripts), which
-- SeoulRows finds by name in script.Parent as it finds them in ServerStorage.DalbitContext
local function rowsModules(Mock: any, SeoulNames: any, base: { [string]: any }): { [string]: any }
	local modules = table.clone(base)
	-- a tree from before the allowlist has no Scripts rows
	for _, entry in SeoulNames.Scripts or {} do
		for _, template in Mock.allowlistScripts(entry) do
			modules[template.Name] = template
		end
	end
	return modules
end

local function wallsOf(Mock: any, modules: Modules, sources: Sources, realKit: any): any
	if sources.walls == nil or modules.BuildNames == nil then
		return { park = nothing, swing = nothing }
	end
	local name = modules.BuildNames.Templates.DoorSwing
	return Mock.load(sources.walls, "Walls", {
		Kit = realKit,
		BuildNames = modules.BuildNames,
		[name] = Mock.script(SCRIPT_CLASS, name, TEMPLATE_SOURCE),
	})
end

local function streetKit(Mock: any, modules: Modules, source: string, realKit: any, finish: any): any
	local Fitout = {
		planter = function(m: any, _rect: any, z: number): number
			local p = Mock.new(PART_CLASS)
			p.Name = PLANTER_NAME
			p.Anchored = true -- as Kit's boxes are, so Kit.structural takes it
			p.Parent = m
			return z + PLANTER_SOIL
		end,
	}
	return Mock.load(source, "StreetKit", {
		BuildRoot = { Kit = "Kit", Build = { Fitout = "Fitout", Hall = "Hall" } },
		Kit = realKit,
		Fitout = Fitout,
		Hall = {},
		Context = { Finish = finish },
		DistrictPlan = modules.DistrictPlan,
	})
end

function Real.builder(Mock: any, modules: Modules, sources: Sources): (string) -> any
	local SeoulNames, SeoulPlan = modules.SeoulNames, modules.SeoulPlan
	local base: { [string]: any } = { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan }
	base.SeoulParts = Mock.load(sources.parts, "SeoulParts", base)
	base.SeoulRowsRead = Mock.load(sources.read, "SeoulRowsRead", base)
	base.SeoulRows = Mock.load(sources.rows, "SeoulRows", rowsModules(Mock, SeoulNames, base))
	base.SeoulShow = Mock.load(sources.show, "SeoulShow", base)
	base.SeoulTowersFacade = Mock.load(sources.facade, "SeoulTowersFacade", base)
	local M, P = SeoulNames.Modules, SeoulNames.Plan
	local constructors = {
		[P.Stadium] = Mock.load(sources.stadium, M.Stadium, base),
		[P.Towers] = Mock.load(sources.towers, M.Towers, base),
		[P.Roof] = Mock.load(sources.roof, M.Roof, base),
	}
	local body = string.match(sources.context, FINISH_BLOCK)
	assert(body ~= nil, "seoul_patch_real: no Context.Finish in Context.luau's source")
	local realKit = Mock.kit(sources.kit)
	local finish = Mock.load(FINISH_LOCALS .. body, FINISH_CHUNK, {})
	local kit = {
		Kit = realKit,
		Finish = finish,
		Walls = wallsOf(Mock, modules, sources, realKit),
		VenueNames = modules.VenueNames,
	}
	if sources.below ~= nil then
		constructors[P.Below] = Mock.load(sources.below, M.Below, base)
	end
	if sources.production ~= nil and sources.sound ~= nil then
		base.SeoulProductionSound = Mock.load(sources.sound, "SeoulProductionSound", base)
		constructors[P.Production] = Mock.load(sources.production, M.Production, base)
	end
	if sources.site ~= nil and sources.street ~= nil then
		base.StreetKit = streetKit(Mock, modules, sources.street, realKit, finish)
		constructors[P.Site] = Mock.load(sources.site, M.Site, base)
	end
	return function(sectionKey: string): any
		local model = Mock.new("Model")
		model.Name = sectionKey
		constructors[sectionKey].build(model, SeoulPlan, kit)
		return model
	end
end

return table.freeze(Real)
