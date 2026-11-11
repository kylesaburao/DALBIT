--!strict
-- Offline test of the Seoul 2100 towers' constructor (brief 42, s4): SeoulTowers and SeoulTowersFacade on seoul_mock
-- with the real Kit, SeoulRowsRead and SeoulRows, against seoul_towers.py through its driver's data chunk.
-- - The export: Facade.detail's limits (minLeg, unitEps, bayTie) are above 0 as exported; every check after uses the
--   rule's own (the driver's, unrounded).
-- - Geometry: SeoulTowersFacade.Geometry's triangle and member give seoul_towers_rows.py's rows (centre, size,
--   angles); mix gives seoul_towers.py's values.
-- - The real section: SeoulTowers.tables on the whole Towers section (its encoded rows, Facade, and ShowLines and
--   ShowVenue or Show) built by SeoulRows.build. Per tower the facade parts (the chunk models' parts) equal
--   FacadeCount, and each family (by Meta component) the rule's count; each lit panel's width and bottom centre and
--   each person's width, height and bottom centre equal seoul_towers' panel_span and person_slots (the rule's "Panel
--   ends" and "People"); no part is left out; every chunk is within detail.chunkCap; every facade part's size is in (0, 2048]; the Lit and Person parts carry exactly the CITY names, a person's bottom
--   (Position.Y - Size.Y / 2, as CityLights reads it) is within keyStep of a panel's; no part takes a reserved name;
--   the section's show as it holds it: with ShowLines, every show line's part has the Fixture tag and its Run, Venue,
--   ShowDomain and ShowSample attributes; with Show.Runs alone, each run's model (the one its Model's Models row
--   names) is marked as in the design set below; with neither, a NOTE says the check is skipped; the section's own parts
--   build as well, and the plan's tables are unchanged.
-- - The fixture: a small tower with a clear band and windows, on the section's second model: its count and families,
--   and its clear glass (detail.clearFinish) as the rule counts it.
-- - The design set (the driver's fixture show runs, drawn as a kit tower's): built without a warning; each Show.Runs
--   model carries the Fixture tag, its Run and the Show's Venue, and its parts their run's ShowDomain with ShowSample
--   1..n each once; the tagged models are the runs, one for one.
-- - Reading and merging: a bad section errors naming SeoulTowers; with no kit.VenueNames the build warns once and
--   marks nothing, on the plan's show as it is: the ShowLines parts untagged with their show data set, else the
--   Show.Runs models untagged with their parts' ShowDomain and ShowSample set, else a NOTE skips the case; a detail
--   without its group errors; a Show run whose Model names no Models row
--   or whose Run isn't a string errors. SeoulTowers.build itself builds the fixture.
-- Run from the repo root:
--     python3 studio/context/tests/seoul_towers_build.py
-- (the driver bundles Kit, SeoulParts, SeoulRowsRead, SeoulRows, SeoulShow, SeoulTowersFacade, SeoulTowers and its data
-- chunk with this test). Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc, showSrc, facadeSrc, towersSrc, dataSrc = ...
assert(
	kitSrc and partsSrc and readSrc and rowsSrc and showSrc and facadeSrc and towersSrc and dataSrc,
	"run through studio/context/tests/seoul_towers_build.py (see the header)"
)
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")
local VenueNames = require("../../club/client/VenueNames")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local SeoulRowsRead =
	Mock.load(readSrc, "SeoulRowsRead", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulPlan = SeoulPlan })
local SeoulRows = Mock.load(rowsSrc, "SeoulRows", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
	SeoulPlan = SeoulPlan,
})
local SeoulShow = Mock.load(showSrc, "SeoulShow", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
})
local Facade = Mock.load(facadeSrc, "SeoulTowersFacade", { SeoulNames = SeoulNames })
local Towers = Mock.load(towersSrc, "SeoulTowers", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRows = SeoulRows,
	SeoulShow = SeoulShow,
	SeoulTowersFacade = Facade,
})
local data = (assert(loadstring(dataSrc)) :: () -> any)()
local kit = Mock.seoulKit(kitSrc)
kit.VenueNames = VenueNames -- as SeoulBuild.deps injects it
local section = data.section
local detail = section[Towers.Names.Facade].detail
-- the export's limits, then the rule's own (seoul_towers' facade_detail, unrounded) for every check below
local exported = { minLeg = detail.minLeg, unitEps = detail.unitEps, bayTie = detail.bayTie }
for k, v in data.limits do
	detail[k] = v
end
local A = SeoulNames.Attr
local EPS = 1e-6
local MAX_SIZE = 2048 -- Roblox's largest part size on any axis
local FULL_TURN = 360

-- the rule's families (seoul_towers.facade_count's keys) by this module's Meta components
local Comp = Facade.Names.Component
local FAMILY: { [string]: string } = {
	glass = Comp.Glass,
	edges = Comp.Edge,
	mullions = Comp.Mullion,
	slabs = Comp.SlabEdge,
	spandrels = Comp.Spandrel,
	lit = Comp.Lit,
	people = Comp.Person,
}

check(
	exported.minLeg > 0 and exported.unitEps > 0 and exported.bayTie > 0,
	`the exported Facade.detail keeps its limits above 0 (minLeg {exported.minLeg}, unitEps {exported.unitEps}, `
		.. `bayTie {exported.bayTie}; the rule's {data.limits.minLeg}, {data.limits.unitEps}, {data.limits.bayTie})`
)

-- ---------------------------------------------------------------------------------------------------- geometry
local function p3(t: { number })
	return { x = t[1], y = t[2], z = t[3] }
end

local function angleClose(a: number, b: number): boolean
	local d = (a - b) % FULL_TURN
	return math.min(d, FULL_TURN - d) < EPS
end

local function rowClose(g: any, r: any): boolean
	for _, k in { "cx", "cy", "cz", "sx", "sy", "sz" } do
		if math.abs(g[k] - r[k]) > EPS then
			return false
		end
	end
	return angleClose(g.yaw, r.yaw) and angleClose(g.pitch, r.pitch) and angleClose(g.roll, r.roll)
end

for i, t in data.geometry.triangles do
	local got = Facade.Geometry.triangle(p3(t.a), p3(t.b), p3(t.c), t.t, p3(t.inside), detail)
	local ok = got ~= nil and #got == #t.rows
	if ok then
		for j, r in t.rows do
			ok = ok and rowClose(got[j], r)
		end
	end
	check(ok, `triangle {i}: two wedges as seoul_towers_rows.triangle's`)
end
for i, m in data.geometry.members do
	local got = Facade.Geometry.member(p3(m.p0), p3(m.p1), m.w, m.d, p3(m.up), detail)
	check(got ~= nil and rowClose(got, m.row), `member {i}: as seoul_towers_rows.member's`)
end
for _, s in data.mixes do
	check(Facade.mix(s.seed, s.n, detail) == s.value, `mix({s.seed}, {s.n}) = {s.value}, as seoul_towers.mix`)
end

-- ---------------------------------------------------------------------------------------------------- the pure rows
-- parts per placement (tower key) and component, and per chunk model, of a FacadeRows
local function tally(rows: any): ({ [string]: { [string]: number } }, { [number]: number })
	local byTower: { [string]: { [string]: number } } = {}
	local byModel: { [number]: number } = {}
	for _, p in rows.parts do
		local m = rows.metas[p.meta]
		local t = byTower[m.placement] or {}
		byTower[m.placement] = t
		t[m.component] = (t[m.component] or 0) + 1
		byModel[p.model] = (byModel[p.model] or 0) + 1
	end
	return byTower, byModel
end

-- a tower with no facade part (a kit tower's empty facade, seoul_towers.facade_view) has no tally: every family 0
local function familiesMatch(got: { [string]: number }?, want: any): (boolean, string)
	local parts = {}
	local ok = true
	for family, comp in FAMILY do
		local n = if got ~= nil then got[comp] or 0 else 0
		ok = ok and n == want[family]
		table.insert(parts, `{family} {n}/{want[family]}`)
	end
	table.sort(parts)
	return ok, table.concat(parts, ", ")
end

local function sizesOk(rows: any): boolean
	for _, p in rows.parts do
		for _, v in { p.geo.sx, p.geo.sy, p.geo.sz, p.geo.cx, p.geo.cy, p.geo.cz } do
			if v ~= v or math.abs(v) == math.huge then
				return false
			end
		end
		for _, v in { p.geo.sx, p.geo.sy, p.geo.sz } do
			if v <= 0 or v > MAX_SIZE then
				return false
			end
		end
	end
	return true
end

local read = Towers.read(section)
local rows = Facade.facadeRows(read.facade)
local byTower, byModel = tally(rows)
check(rows.skipped == 0, `no facade part is degenerate ({rows.skipped} left out)`)
check(sizesOk(rows), "every facade part's size is in (0, 2048] and every value finite")
local fullest = 0
for _, n in byModel do
	fullest = math.max(fullest, n)
end
check(fullest <= detail.chunkCap, `every chunk within {detail.chunkCap} parts (fullest {fullest})`)
for key, want in data.counts do
	local n = 0
	local fams = byTower[key]
	if fams ~= nil then
		for _, c in fams do
			n += c
		end
	end
	check(n == want, `{key}: {n} facade parts, FacadeCount {want}`)
	local ok, text = familiesMatch(byTower[key], data.families[key])
	check(ok, `{key} families: {text}`)
end

-- the lit panels' and people's widths, heights and bottom centres against seoul_towers' panel_span and person_slots
local function bottomOf(g: any): (number, number)
	local _, y = Facade.Geometry.axes(g.yaw, g.pitch, g.roll)
	return g.cx - y.x * g.sz / 2, g.cy - y.y * g.sz / 2
end

local function litMatches(key: string, want: { number }): (number, number)
	local names: { [number]: string } = {}
	for _, n in rows.names do
		names[n.part] = n.name
	end
	local at, bad, seen = 1, 0, 0
	for i, p in rows.parts do
		local name = names[i]
		if name ~= nil and rows.metas[p.meta].placement == key then
			local g = p.geo
			local bx, by = bottomOf(g)
			local got: { number } = if name == detail.panelName then { g.sx, bx, by } else { g.sx, g.sz, bx, by }
			for _, v in got do
				if want[at] == nil or math.abs(v - want[at]) > EPS then
					bad += 1
				end
				at += 1
			end
			seen += 1
		end
	end
	if at - 1 ~= #want then
		bad += 1
	end
	return seen, bad
end

for key, want in data.lit do
	local seen, bad = litMatches(key, want)
	check(bad == 0, `{key}: {seen} lit panels and people placed as seoul_towers' rule ({bad} values differ)`)
end

-- ---------------------------------------------------------------------------------------------------- the real build
-- the section built as SeoulTowers.build builds it, with the set it hands SeoulRows
local function build(sec: any, k: any): (any, any, any)
	local plan = { Root = SeoulPlan.Root, Towers = sec }
	local model = Mock.new("Model")
	local got = Towers.tables(plan, k)
	return model, got, SeoulRows.build(model, got, plan, k)
end

local ownParts = #section.Parts
Mock.clearWarnings()
local model, tables, counts = build(section, kit)
local facadeTotal = 0
for _, n in data.counts do
	facadeTotal += n
end
check(
	counts.parts == ownParts + facadeTotal,
	`built {counts.parts} parts: the section's {ownParts} + facade {facadeTotal}`
)
check(#Mock.warnings == 0, `the build warns nothing ({#Mock.warnings}: {Mock.warnings[1] or ""})`)
check(#section.Parts == ownParts and #tables.Parts == ownParts + facadeTotal, "the plan's own tables are unchanged")

local reserved = {}
for _, n in detail.reservedNames do
	reserved[n] = true
end
local function chunkOf(tower: any, name: string): boolean
	local sep = SeoulNames.ChunkSeparator
	for _, family in { Facade.Names.Shaft, Facade.Names.Detail } do
		local prefix = tower.Name .. sep .. family .. sep
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

-- per tower: the chunk models' parts, the names and the bottoms of lit panels and people
for key, want in data.counts do
	local tower = model:FindFirstChild(key)
	local n, lit, people, misnamed, loose = 0, 0, 0, 0, 0
	local bottoms = {}
	if tower ~= nil then
		for _, c in tower:GetDescendants() do
			if c:IsA("Model") and chunkOf(tower, c.Name) then
				for _, part in c:GetChildren() do
					n += 1
					local bottom = part.CFrame.Position.Y - part.Size.Y / 2
					if part.Name == detail.panelName then
						lit += 1
						bottoms[math.floor(bottom / detail.keyStep + 0.5)] = true
					elseif part.Name == detail.personName then
						people += 1
					end
				end
			end
			if c:IsA("BasePart") and reserved[c.Name] then
				misnamed += 1
			end
		end
		for _, c in tower:GetDescendants() do
			if c:IsA("BasePart") and c.Name == detail.personName then
				local b = math.floor((c.CFrame.Position.Y - c.Size.Y / 2) / detail.keyStep + 0.5)
				if not (bottoms[b] or bottoms[b - 1] or bottoms[b + 1]) then
					loose += 1
				end
			end
		end
	end
	local fam = data.families[key]
	check(tower ~= nil and n == want, `{key}: {n} parts in its facade chunks, FacadeCount {want}`)
	check(lit == fam.lit and people == fam.people, `{key}: {lit} {detail.panelName}, {people} {detail.personName}`)
	check(loose == 0, `{key}: every person stands on a lit panel's bottom ({loose} not)`)
	check(misnamed == 0, `{key}: no part takes a reserved CITY name ({misnamed})`)
end

-- ---------------------------------------------------------------------------------------------------- the show
local N = Towers.Names
-- what a section's show holds: the archive frame's ShowLines (per part), else the show runs' Show.Runs (per run
-- model: the kit towers'), else nothing
local SHOW_LINES, SHOW_RUNS, SHOW_NONE = "lines", "runs", "none"
local function showOf(sec: any): string
	local secLines = sec[N.ShowLines]
	if secLines ~= nil and #secLines > 0 then
		return SHOW_LINES
	end
	local secShow = sec[N.Show]
	if secShow ~= nil and #secShow[N.Runs] > 0 then
		return SHOW_RUNS
	end
	return SHOW_NONE
end

-- a run's model: its parts carry the run's ShowDomain and ShowSample 1..n once each; marked, the model has the
-- Fixture tag, its Run and the venue, else no Fixture tag
local function runOk(m: any, run: string, runVenue: string, marked: boolean): boolean
	if m == nil then
		return false
	end
	local ok = if marked
		then m:HasTag(VenueNames.Tag.Fixture) and m:GetAttribute(VenueNames.Attr.Run) == run and m:GetAttribute(
			VenueNames.Attr.Venue
		) == runVenue
		else not m:HasTag(VenueNames.Tag.Fixture)
	local seen: { [number]: boolean } = {}
	local n = 0
	for _, part in m:GetChildren() do
		local sample = part:GetAttribute(A.ShowSample)
		n += 1
		ok = ok and part:GetAttribute(A.ShowDomain) == run and type(sample) == "number" and not seen[sample]
		if type(sample) == "number" then
			seen[sample] = true
		end
	end
	for i = 1, n do
		ok = ok and seen[i] == true
	end
	return ok and n > 0
end

-- a built set's Show.Runs: (the runs whose model, found by its Models row's name (the run's Model index into sec's
-- Models), is as runOk says; the Fixture-tagged models)
local ROWS_KEY, MODEL_NAME = SeoulNames.Rows.Key, SeoulNames.Rows.Columns.Models.name
local function runsChecked(built: any, sec: any, runShow: any, marked: boolean): (number, number)
	local byName: { [string]: any } = {}
	local fixtures = 0
	for _, c in built:GetDescendants() do
		if c:IsA("Model") then
			byName[c.Name] = c
			if c:HasTag(VenueNames.Tag.Fixture) then
				fixtures += 1
			end
		end
	end
	local good = 0
	for _, r in runShow[N.Runs] do
		local name = sec[ROWS_KEY.Strings][sec[ROWS_KEY.Models][r[N.RunModel]][MODEL_NAME]]
		if runOk(byName[name], r[N.RunId], runShow[N.Venue], marked) then
			good += 1
		end
	end
	return good, fixtures
end

-- the real section's show: a tag and four attributes on each frame line's part, or each run's model marked
local lines, venue, sectionShow = section[N.ShowLines], section[N.ShowVenue], section[N.Show]
local sectionMode = showOf(section)
if sectionMode == SHOW_LINES then
	local tagged = 0
	for _, c in model:GetDescendants() do
		if c:IsA("BasePart") and c:HasTag(VenueNames.Tag.Fixture) then
			local run = c:GetAttribute(VenueNames.Attr.Run)
			if
				type(run) == "string"
				and c:GetAttribute(A.ShowDomain) == run
				and c:GetAttribute(VenueNames.Attr.Venue) == venue
				and type(c:GetAttribute(A.ShowSample)) == "number"
			then
				tagged += 1
			end
		end
	end
	check(tagged == #lines, `{tagged} of {#lines} show lines tagged`)
elseif sectionMode == SHOW_RUNS then
	local good, fixtures = runsChecked(model, section, sectionShow, true)
	local runCount = #sectionShow[N.Runs]
	check(
		good == runCount and fixtures == runCount,
		`{good} of {runCount} Show.Runs models marked with ShowDomain and ShowSample 1..n; {fixtures} fixture models`
	)
else
	print("NOTE the plan's Towers section has neither ShowLines nor Show.Runs: no show to check on the real build")
end

-- ---------------------------------------------------------------------------------------------------- the fixture
local fixture = data.fixture
local fixed = table.clone(section)
fixed[Towers.Names.Facade] = { detail = detail, towers = { fixture.tower } }
local fixRead = Towers.read(fixed)
local fixRows = Facade.facadeRows(fixRead.facade)
local fixTally = tally(fixRows)
local clear = 0
for _, p in fixRows.parts do
	if p.finish == detail.clearFinish then
		clear += 1
	end
end
check(#fixRows.parts == fixture.count, `fixture: {#fixRows.parts} facade parts, the rule's {fixture.count}`)
local fixOk, fixText = familiesMatch(fixTally[fixture.tower.key], fixture.families)
check(fixOk, `fixture families: {fixText}`)
check(clear == fixture.clearGlass and clear > 0, `fixture: {clear} clear glass parts, the rule's {fixture.clearGlass}`)
local fixModel = Mock.new("Model")
Towers.build(fixModel, { Root = SeoulPlan.Root, Towers = fixed }, kit)
local built = 0
for _, c in fixModel:GetDescendants() do
	if c:IsA("BasePart") then
		built += 1
	end
end
check(built == ownParts + fixture.count, `fixture through SeoulTowers.build: {built} parts`)
local _, fixTables, fixCounts = build(fixed, kit)
check(fixCounts.parts == ownParts + fixture.count, `fixture build: {fixCounts.parts} parts`)
check(fixTables.Strings ~= section.Strings, "the merge copies Strings")

-- ---------------------------------------------------------------------------------------------------- the design set
local design = data.design
local show = design[N.Show]
Mock.clearWarnings()
local designModel = build(design, kit)
check(#Mock.warnings == 0, `design set: the build warns nothing ({#Mock.warnings}: {Mock.warnings[1] or ""})`)
local runsOk, fixtures = runsChecked(designModel, design, show, true)
check(
	runsOk == #show[N.Runs] and fixtures == #show[N.Runs] and #show[N.Runs] > 0,
	`design set: {runsOk} of {#show[N.Runs]} runs marked (Fixture, Run, Venue) with ShowDomain and ShowSample 1..n; `
		.. `{fixtures} fixture models`
)
local function badRun(field: string, value: any): boolean
	local broken = table.clone(design)
	local run = table.clone(show[N.Runs][1])
	run[field] = value
	broken[N.Show] = { [N.Venue] = show[N.Venue], [N.Runs] = { run } }
	local okRead, why = pcall(Towers.read, broken)
	return not okRead and string.find(tostring(why), "SeoulTowers", 1, true) ~= nil
end
check(badRun(N.RunModel, #design.Models + 1), "a Show run whose Model names no Models row errors naming SeoulTowers")
check(badRun(N.RunId, 5), "a Show run whose Run isn't a string errors naming SeoulTowers")

-- ---------------------------------------------------------------------------------------------------- reading
-- no kit.VenueNames, on the plan's show as it is: the frame's lines per part, else the show runs per run model
local bare = table.clone(kit)
bare.VenueNames = nil
if sectionMode == SHOW_NONE then
	print("NOTE the plan's Towers section has neither ShowLines nor Show.Runs: the no kit.VenueNames case is skipped")
else
	Mock.clearWarnings()
	local unmarkedModel, unmarked = build(fixed, bare)
	local untagged = #(unmarked.PartTags or {}) == #(section.PartTags or {})
	if sectionMode == SHOW_LINES then
		local withData = 0
		for _, c in unmarkedModel:GetDescendants() do
			if c:IsA("BasePart") and c:GetAttribute(A.ShowDomain) ~= nil and not c:HasTag(VenueNames.Tag.Fixture) then
				withData += 1
			end
		end
		check(
			#Mock.warnings == 1 and untagged and withData == #lines,
			`no kit.VenueNames: one warning, the lines unmarked, their show data set ({withData})`
		)
	else
		local good, tagged = runsChecked(unmarkedModel, section, sectionShow, false)
		local runCount = #sectionShow[N.Runs]
		check(
			#Mock.warnings == 1 and untagged and good == runCount and tagged == 0,
			`no kit.VenueNames: one warning, the run models unmarked ({tagged} fixture models), their parts' show `
				.. `data set ({good} of {runCount} runs)`
		)
	end
end
check(not pcall(Towers.read, 5), "a section that isn't a table errors")
local noGroup = table.clone(detail)
noGroup.group = nil
local bad = table.clone(section)
bad[Towers.Names.Facade] = { detail = noGroup, towers = { fixture.tower } }
local ok, err = pcall(Towers.read, bad)
check(not ok and string.find(tostring(err), "SeoulTowers", 1, true) ~= nil, "a detail without its group errors")

if failures > 0 then
	error(`{failures} check(s) failed`)
end
print("ALL PASS")
