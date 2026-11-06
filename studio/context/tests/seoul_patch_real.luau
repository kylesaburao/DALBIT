--!strict
-- Builds real Seoul sections on seoul_mock for seoul_patch.luau and seoul_patch_delivery.luau: the real Kit, the real
-- constructors, the real Context.Finish values (read from Context.luau's source) and a Walls that does nothing, since
-- a gate's swing moves nothing a patch reads.
--   Real.builder(Mock, modules, sources) -> (sectionKey) -> Model: a function that builds that section (SeoulNames.Plan's
--     key) into a new unparented Model named as the section, the way SeoulBuild.buildWith does.
-- modules holds the tree's required values and sources its module text, so a caller can name any commit's tree. Not a
-- suite: its callers are.
export type Modules = {
	SeoulNames: any,
	SeoulPlan: any,
	VenueNames: any,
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
}

local FINISH_BLOCK = "\nContext%.Finish = ({.-\n})"
local FINISH_LOCALS = "local M, rgb = Enum.Material, Color3.fromRGB\nreturn "
local FINISH_CHUNK = "Context.Finish"

local Real = {}

function Real.builder(Mock: any, modules: Modules, sources: Sources): (string) -> any
	local SeoulNames, SeoulPlan = modules.SeoulNames, modules.SeoulPlan
	local base = { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan }
	base.SeoulParts = Mock.load(sources.parts, "SeoulParts", base)
	base.SeoulRowsRead = Mock.load(sources.read, "SeoulRowsRead", base)
	base.SeoulRows = Mock.load(sources.rows, "SeoulRows", base)
	base.SeoulShow = Mock.load(sources.show, "SeoulShow", base)
	base.SeoulTowersFacade = Mock.load(sources.facade, "SeoulTowersFacade", base)
	local M = SeoulNames.Modules
	local constructors = {
		[SeoulNames.Plan.Stadium] = Mock.load(sources.stadium, M.Stadium, base),
		[SeoulNames.Plan.Towers] = Mock.load(sources.towers, M.Towers, base),
		[SeoulNames.Plan.Roof] = Mock.load(sources.roof, M.Roof, base),
	}
	local body = string.match(sources.context, FINISH_BLOCK)
	assert(body ~= nil, "seoul_patch_real: no Context.Finish in Context.luau's source")
	local function nothing() end
	local kit = {
		Kit = Mock.kit(sources.kit),
		Finish = Mock.load(FINISH_LOCALS .. body, FINISH_CHUNK, {}),
		Walls = { park = nothing, swing = nothing },
		VenueNames = modules.VenueNames,
	}
	return function(sectionKey: string): any
		local model = Mock.new("Model")
		model.Name = sectionKey
		constructors[sectionKey].build(model, SeoulPlan, kit)
		return model
	end
end

return table.freeze(Real)
