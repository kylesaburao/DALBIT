--!strict
-- The driver of seoul_graft_replay.py, which hands it each commit's tree and this tree's modules; not a suite (see that
-- file). It builds the six sections at the first commit and grafts them forward. At each later commit that commit's full
-- build is the kit: its print, Snapshot.rows(section, false), Locked, part and light counts are read before the graft
-- consumes it and must equal the grafted section's, and the section's root must carry that commit's plan version. It prints:
--   PASS|FAIL <sha> <section>: <units> units, <out> parts out, <in> parts in, of <whole> whole-section parts, <equal or not>
--   FAIL <sha> <section> differs <path> (<reason>); FAIL <sha> <section> refused <line>; FAIL <sha> <section> <what> <want> <got>;
--   FAIL <sha> <section> not stamped
--   TOTAL <parts moved> parts moved, <whole> whole-section parts
-- A section with no changed unit counts no whole-section parts, since no swap would touch it.
local trees = ...
assert(trees ~= nil, "run through seoul_graft_replay.py (see its header)")

local PART_CLASS, LIGHT_CLASS, MODEL_CLASS = "BasePart", "Light", "Model"
local ROW_SEPARATOR = "\n"

local steps, mine = trees.steps, trees.mine
local Mock = steps[1].Mock
local Snapshot = Mock.load(mine.snapshot, "Snapshot", {})
local SeoulTree = Mock.load(mine.tree, "SeoulTree", {})
local SeoulFingerprint = Mock.load(mine.fingerprint, "SeoulFingerprint", { SeoulTree = SeoulTree })
local SeoulNames = Mock.load(mine.names, "SeoulNames", {})
local SeoulRewire =
	Mock.load(mine.rewire, "SeoulRewire", { SeoulFingerprint = SeoulFingerprint, SeoulTree = SeoulTree })
local SeoulGraft = Mock.load(
	mine.graft,
	"SeoulGraft",
	{ SeoulFingerprint = SeoulFingerprint, SeoulNames = SeoulNames, SeoulRewire = SeoulRewire }
)

local function builder(side: any): (string) -> any
	return side.Real.builder(side.Mock, {
		SeoulNames = side.SeoulNames,
		SeoulPlan = side.SeoulPlan,
		VenueNames = side.VenueNames,
		BuildNames = side.BuildNames,
		DistrictPlan = side.DistrictPlan,
	}, side.sources)
end

local function measured(section: any): any
	local parts, lights, locked = 0, 0, 0
	for _, d in section:GetDescendants() do
		if d:IsA(PART_CLASS) then
			parts += 1
			locked += if d.Locked then 1 else 0
		elseif d:IsA(LIGHT_CLASS) then
			lights += 1
		end
	end
	return { rows = Snapshot.rows(section, false), parts = parts, lights = lights, locked = locked }
end

-- the first row on which two Snapshot.rows differ
local function firstRow(want: string, got: string): string
	local a, b = string.split(want, ROW_SEPARATOR), string.split(got, ROW_SEPARATOR)
	for i = 1, math.max(#a, #b) do
		if a[i] ~= b[i] then
			return `want "{a[i]}", got "{b[i]}"`
		end
	end
	return "no row differs"
end

-- Prints each way the grafted section differs from the kit's measures; returns how many.
local function report(prefix: string, result: any, want: any, got: any): number
	local fails = 0
	local function fail(what: string)
		print(`FAIL {prefix} {what}`)
		fails += 1
	end
	for _, line in result.refused do
		fail(`refused {line}`)
	end
	if result.failed ~= nil then
		fail(`moves stopped at {result.failed}`)
	end
	for _, d in result.differs do
		fail(`differs {d.path} ({d.reason})`)
	end
	if #result.refused == 0 and not result.equal and #result.differs == 0 then
		fail("not equal")
	end
	for _, field in { "parts", "lights", "locked" } do
		if want[field] ~= got[field] then
			fail(`{field} {want[field]} {got[field]}`)
		end
	end
	if want.rows ~= got.rows then
		fail(`rows {firstRow(want.rows, got.rows)}`)
	end
	return fails
end

local P = steps[1].SeoulNames.Plan
local SECTIONS = { P.Site, P.Stadium, P.Production, P.Towers, P.Below, P.Roof }
local cap = steps[1].SeoulPlan.Root.chunk
local deps = { Snapshot = Snapshot, cap = cap }

local live: { [string]: any } = {}
local buildFirst = builder(steps[1])
for _, section in SECTIONS do
	live[section] = buildFirst(section)
	live[section].Parent = Mock.new(MODEL_CLASS)
end

local totalMoved, totalWhole = 0, 0
for i = 2, #steps do
	local sha = steps[i].sha
	assert(steps[i].SeoulPlan.Root.chunk == cap, `seoul_graft_replay: Root.chunk moved at {sha}`)
	local build = builder(steps[i])
	local version = steps[i].SeoulPlan.Root.version
	for _, section in SECTIONS do
		local kit = build(section)
		local want = measured(kit)
		local plan = SeoulGraft.plan(live[section], kit, deps)
		local result = SeoulGraft.apply(plan, {
			Snapshot = Snapshot,
			cap = cap,
			storage = Mock.ServerStorage,
			label = `{sha}_{section}`,
			stamp = SeoulGraft.sectionStamp(version),
		})
		local prefix = `{sha} {section}`
		local fails = report(prefix, result, want, measured(plan.section))
		if plan.section.Parent:GetAttribute(SeoulNames.Attr.SectionVersion[section]) ~= version then
			print(`FAIL {prefix} not stamped`)
			fails += 1
		end
		local c = plan.counts
		local moved = c.partsOut + c.partsIn
		local whole = if c.units > 0 then plan.livePrint.parts + plan.kitPrint.parts else 0
		totalMoved += moved
		totalWhole += whole
		local verdict = if fails == 0 then "PASS" else "FAIL"
		local equality = if result.equal then "equal" else "not equal"
		print(
			`{verdict} {prefix}: {c.units} units, {c.partsOut} parts out, {c.partsIn} parts in, of {whole} whole-section parts, {equality}`
		)
		if result.backup ~= nil then
			result.backup:Destroy()
		end
	end
end
print(`TOTAL {totalMoved} parts moved, {totalWhole} whole-section parts`)
