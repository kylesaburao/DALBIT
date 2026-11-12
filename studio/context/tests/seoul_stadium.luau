--!strict
-- Offline test of the Seoul 2100 stadium's section constructor (brief 42, s2): SeoulStadium on seoul_mock with the
-- real Kit and the generated SeoulPlan. It builds SeoulPlan.Stadium into a mock Stadium model through
-- SeoulStadium.build (and so SeoulRows.build) and checks, against the plan's own rows: no error and no warning; the
-- part count is the Parts rows'; each top-level model holds the parts its rows put under it (nested models'
-- included) and the section model none of its own beyond the rows with model 0; every Models row's model exists under
-- its parent (same-named siblings, an entrance's DoorLeaf models, in row order); every ModelAttrs row is set on its
-- model (Station, FacingYaw, RouteId, and a DoorLeaf's Entrance, Side, Track and pivots); each of StageRecord's DJ sets
-- has its Set and Reveal model, named by SeoulNames.Stadium's prefix and NumberFormat, carrying its Station
-- attribute, and there are no other Set or Reveal models; the lights and the signs are as many as the Lights and
-- Signs rows; the show runs (brief 56 item 17): each of the plan's Show.Runs models carries VenueNames.Tag.Fixture,
-- Attr.Run and Attr.Venue (the kit carrying the real VenueNames) and no other model the tag. On a small Stadium set
-- with a Show: its run model is marked, the set's own lists are left as generated, and a kit without VenueNames
-- warns once naming SeoulShow and builds the set unmarked.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_stadium.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulStadium.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc, showSrc, stadiumSrc = ...
assert(
	kitSrc and partsSrc and readSrc and rowsSrc and showSrc and stadiumSrc,
	"pass Kit, SeoulParts, SeoulRowsRead, SeoulRows, SeoulShow and SeoulStadium (see the header)"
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
local SeoulShow =
	Mock.load(showSrc, "SeoulShow", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulRowsRead = SeoulRowsRead })
local SeoulStadium = Mock.load(stadiumSrc, "SeoulStadium", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRows = SeoulRows,
	SeoulShow = SeoulShow,
	SeoulPlan = SeoulPlan,
})
local kit = Mock.seoulKit(kitSrc)
kit.VenueNames = VenueNames

local R = SeoulNames.Rows
local K, C = R.Key, R.Columns
local N = SeoulNames.Stadium
local section: any = SeoulPlan.Stadium
local strings: { string } = section[K.Strings]
local models: { { number } } = section[K.Models] or {}
local parts: { { number } } = section[K.Parts] or {}
local modelAttrs: { { number } } = section[K.ModelAttrs] or {}
-- the Roblox light classes SeoulRows makes (spot, surface, point; a Kit.light kind is one of them)
local LIGHT_CLASSES = table.freeze({ SpotLight = true, SurfaceLight = true, PointLight = true })
local SIGN_CLASS = "SurfaceGui"

check(#parts > 0, `SeoulPlan.Stadium has Parts rows ({#parts})`)

-- ---------------------------------------------------------------- the build
local stadium = Mock.new("Model")
stadium.Name = SeoulNames.Models.Stadium
Mock.clearWarnings()
local built, err = pcall(SeoulStadium.build, stadium, SeoulPlan, kit)
check(built, "SeoulStadium.build runs without error" .. (if built then "" else ": " .. tostring(err)))
check(#Mock.warnings == 0, `the build warns nothing ({#Mock.warnings} warnings)`)

local function count(root: any, keep: (any) -> boolean): number
	local n = 0
	for _, d in root:GetDescendants() do
		if keep(d) then
			n += 1
		end
	end
	return n
end
local function isPart(d: any): boolean
	return d:IsA("BasePart")
end

check(count(stadium, isPart) == #parts, `the parts are the Parts rows' {#parts} ({count(stadium, isPart)} built)`)

-- ---------------------------------------------------------------- the models
-- each Models row's built model, found under its parent (the section's model for parent 0): the first model of its
-- name there that no earlier row has taken, as SeoulRows parents a row's model in row order (an entrance's DoorLeaf
-- models share one name)
local found: { [number]: any } = {}
local taken: { [any]: boolean } = {}
local missing: { string } = {}
local function untaken(parent: any, name: string): any
	for _, c in parent:GetChildren() do
		if c.Name == name and c:IsA("Model") and not taken[c] then
			return c
		end
	end
	return nil
end
for i, row in models do
	local name = strings[row[C.Models.name]]
	local parentIndex = row[C.Models.parent]
	local parent = if parentIndex == 0 then stadium else found[parentIndex]
	local m = if parent ~= nil then untaken(parent, name) else nil
	if m ~= nil then
		taken[m] = true
	end
	found[i] = m
	if m == nil or not m:IsA("Model") then
		table.insert(missing, name)
	end
end
check(
	#missing == 0,
	`every model the plan names exists under its parent ({#models} models; missing: {table.concat(missing, ", ")})`
)
check(count(stadium, function(d)
	return d:IsA("Model")
end) == #models, "no models beyond the plan's")

-- the parts per top-level model: each Parts row counted under its model's top ancestor (0: the section's model)
local top: { [number]: number } = {}
local expected: { [number]: number } = { [0] = 0 }
for i, row in models do
	local p = row[C.Models.parent]
	top[i] = if p == 0 then i else top[p]
	expected[top[i]] = 0
end
for _, row in parts do
	local m = row[C.Parts.model]
	local t = if m == 0 then 0 else top[m]
	expected[t] += 1
end
local wrong: { string } = {}
for i, n in expected do
	local m = if i == 0 then nil else found[i]
	local got = 0
	if i == 0 then
		for _, c in stadium:GetChildren() do
			if c:IsA("BasePart") then
				got += 1
			end
		end
	elseif m ~= nil then
		got = count(m, isPart)
	end
	if got ~= n then
		local name = if i == 0 then stadium.Name else strings[models[i][C.Models.name]]
		table.insert(wrong, `{name} {got} of {n}`)
	end
end
check(#wrong == 0, `each top-level model holds its rows' parts ({table.concat(wrong, "; ")})`)

-- every ModelAttrs row set on its model: a number, string or boolean at its raw cell, a CFrame composed from its own
-- pivot cells (SeoulRowsRead.frame), a Color3 at SeoulRowsRead's decoded value (CFrames and Color3s compare by value)
local A, AK, B = C.ModelAttrs, R.AttrKind, R.Bool
local decoded = SeoulRowsRead.read(section, kit, SeoulPlan)
local unset: { string } = {}
for _, row in modelAttrs do
	local name = strings[row[A.name]]
	local kind, raw = row[A.kind], row[A.value]
	local want: any
	if kind == AK.String then
		want = strings[raw]
	elseif kind == AK.Boolean then
		want = raw == B.True
	elseif kind == AK.CFrame then
		want = SeoulRowsRead.frame(kit, SeoulPlan, table.move(row, A.value, A.value + R.PivotLength - 1, 1, {}))
	elseif kind == AK.Color3 then
		want = decoded.models[row[A.model]].attrs[name]
	else
		want = raw
	end
	local m = found[row[A.model]]
	if m == nil or m:GetAttribute(name) ~= want then
		table.insert(unset, `{strings[models[row[A.model]][C.Models.name]]}.{name}`)
	end
end
check(#unset == 0, `every model attribute the plan gives is set ({#modelAttrs}; wrong: {table.concat(unset, ", ")})`)

-- ---------------------------------------------------------------- the DJ sets
local record = section[N.Key.StageRecord]
local sets: { any } = if record ~= nil then record[N.StageRecord.Sets] else {}
check(#sets > 0, `StageRecord lists the DJ sets ({#sets})`)
local function numbered(prefix: string, n: number): string
	return prefix .. string.format(N.NumberFormat, n)
end
local bad: { string } = {}
for _, s in sets do
	local n = s[N.StageRecord.Set]
	for _, pair in { { N.Model.Set, s[N.StageRecord.Model] }, { N.Model.Reveal, s[N.StageRecord.Reveal] } } do
		local name = numbered(pair[1], n)
		local m = stadium:FindFirstChild(name)
		if name ~= pair[2] or m == nil or m:GetAttribute(N.Attr.Station) ~= n then
			table.insert(bad, name)
		end
	end
end
check(#bad == 0, `each DJ set's Set and Reveal exist with their Station attribute (wrong: {table.concat(bad, ", ")})`)
local function prefixed(prefix: string): number
	local n = 0
	for _, c in stadium:GetChildren() do
		if string.sub(c.Name, 1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end
local setModels, reveals = prefixed(N.Model.Set), prefixed(N.Model.Reveal)
check(
	setModels == #sets and reveals == #sets,
	`one Set and one Reveal per DJ set ({setModels} and {reveals} for {#sets})`
)

-- ---------------------------------------------------------------- lights and signs
local lightRows: { { number } } = section[K.Lights] or {}
local signRows: { { number } } = section[K.Signs] or {}
local lights = count(stadium, function(d)
	return LIGHT_CLASSES[d.ClassName] == true
end)
check(lights == #lightRows, `the lights are the Lights rows' {#lightRows} ({lights} built)`)
local signs = count(stadium, function(d)
	return d:IsA(SIGN_CLASS)
end)
check(signs == #signRows, `the signs are the Signs rows' {#signRows} ({signs} built)`)

-- ---------------------------------------------------------------- the show runs
local SHOW = SeoulNames.Production.Show
local VA, VT = VenueNames.Attr, VenueNames.Tag
local show = section[SHOW.Key]
local runRows: { any } = if show ~= nil then show[SHOW.Runs] else {}
local unmarked: { string } = {}
for _, r in runRows do
	local m = found[r[SHOW.RunModel]]
	if
		m == nil
		or not m:HasTag(VT.Fixture)
		or m:GetAttribute(VA.Run) ~= r[SHOW.RunId]
		or m:GetAttribute(VA.Venue) ~= show[SHOW.Venue]
	then
		table.insert(unmarked, tostring(r[SHOW.RunId]))
	end
end
local tagged = count(stadium, function(d)
	return d:HasTag(VT.Fixture)
end)
check(
	#unmarked == 0 and tagged == #runRows,
	`each Show run's model is a marked fixture run, and no other ({#runRows} runs, {tagged} tagged; unmarked: {table.concat(
		unmarked,
		", "
	)})`
)

-- a small Stadium set with a Show
local RUN_MODEL, RUN_ID, VENUE = "ProbeRunModel", "probe.run.001", "probe-venue"
local function row(key: string, fields: { [string]: number }): { number }
	local cols = C[key]
	local width = 0
	for _, pos in cols do
		width = math.max(width, pos)
	end
	local out = table.create(width, 0)
	for name, v in fields do
		out[cols[name]] = v
	end
	return out
end
local function smallPlan(): (any, { string })
	local small = table.freeze({ RUN_MODEL, R.Stream.Atomic, R.Shape.Box, R.Finish.Palette .. "Stone" })
	local runRow: { [string]: any } = {}
	runRow[SHOW.RunModel] = 1
	runRow[SHOW.RunId] = RUN_ID
	local showTable: { [string]: any } = {}
	showTable[SHOW.Venue] = VENUE
	showTable[SHOW.Runs] = { runRow }
	local stadiumSet: { [string]: any } = {}
	stadiumSet[K.Strings] = small
	stadiumSet[K.Models] = { row(K.Models, { name = 1, stream = 2 }) }
	stadiumSet[K.Parts] = { row(K.Parts, { shape = 3, sx = 1, sy = 1, sz = 1, finish = 4, model = 1 }) }
	stadiumSet[SHOW.Key] = showTable
	local plan: any = table.clone(SeoulPlan)
	plan[SeoulNames.Plan.Stadium] = stadiumSet
	return plan, small
end
local plan, small = smallPlan()
local probe = Mock.new("Model")
Mock.clearWarnings()
local probeBuilt, probeErr = pcall(SeoulStadium.build, probe, plan, kit)
local run = probe:FindFirstChild(RUN_MODEL)
check(
	probeBuilt
		and #Mock.warnings == 0
		and run ~= nil
		and run:HasTag(VT.Fixture)
		and run:GetAttribute(VA.Run) == RUN_ID
		and run:GetAttribute(VA.Venue) == VENUE,
	"a small set's Show run is marked a fixture run" .. (if probeBuilt then "" else ": " .. tostring(probeErr))
)
check(
	#small == 4 and plan[SeoulNames.Plan.Stadium][K.ModelTags] == nil,
	"the small set's own lists are left as generated"
)
local bareKit = Mock.seoulKit(kitSrc)
local bare = Mock.new("Model")
Mock.clearWarnings()
local bareBuilt = pcall(SeoulStadium.build, bare, smallPlan(), bareKit)
local bareRun = bare:FindFirstChild(RUN_MODEL)
check(
	bareBuilt
		and #Mock.warnings == 1
		and string.find(Mock.warnings[1], "SeoulShow", 1, true) ~= nil
		and bareRun ~= nil
		and not bareRun:HasTag(VT.Fixture),
	`a kit without VenueNames warns once naming SeoulShow and builds the set unmarked ({#Mock.warnings} warnings)`
)

if failures > 0 then
	error(`{failures} checks failed`)
end
print("ALL PASS")
