--!strict
-- A helper for the Seoul suites that need the plan's Root and no section rows: the generated plan's own module
-- (studio/context/SeoulPlan.luau, handed in as source) run under seoul_mock with every section page empty, so the suite
-- never loads the section pages (tens of megabytes of generated rows). Not a suite.
--   StubPlan.load(Mock, planSrc, models) -> the plan: the real Root (chunk, version, bounds, landmarks) and an empty
--     table per section; models is SeoulNames.Models, whose values name the section pages (SeoulPlan<Model>).
local PAGE_PREFIX = "SeoulPlan"

local StubPlan = {}

function StubPlan.load(Mock: any, planSrc: string, models: { [string]: string }): any
	local pages: { [string]: any } = {}
	for _, model in models do
		pages[PAGE_PREFIX .. model] = {}
	end
	return Mock.load(planSrc, "SeoulPlan", pages)
end

return StubPlan
