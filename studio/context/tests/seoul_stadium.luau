--!strict
-- Offline test of the Seoul 2100 stadium's section constructor (brief 42, s2): SeoulStadium on seoul_mock with the
-- real Kit and the generated SeoulPlan. It builds SeoulPlan.Stadium into a mock Stadium model through
-- SeoulStadium.build (and so SeoulRows.build) and checks, against the plan's own rows: no error and no warning; the
-- part count is the Parts rows'; each top-level model holds the parts its rows put under it (nested models'
-- included) and the section model none of its own beyond the rows with model 0; every Models row's model exists under
-- its parent; every ModelAttrs row is set on its model (Station, FacingYaw, RouteId); each of StageRecord's stations
-- has its Counter and Reveal model, named by SeoulNames.Stadium's prefix and NumberFormat, carrying its Station
-- attribute, and there are no other Counter or Reveal models; the lights and the signs are as many as the Lights and
-- Signs rows.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_stadium.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulStadium.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc, stadiumSrc = ...
assert(
	kitSrc and partsSrc and readSrc and rowsSrc and stadiumSrc,
	"pass Kit, SeoulParts, SeoulRowsRead, SeoulRows and SeoulStadium (see the header)"
)
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")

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
local SeoulStadium = Mock.load(stadiumSrc, "SeoulStadium", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRows = SeoulRows,
	SeoulPlan = SeoulPlan,
})
local kit = Mock.seoulKit(kitSrc)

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
-- each Models row's built model, found under its parent (the section's model for parent 0)
local found: { [number]: any } = {}
local missing: { string } = {}
for i, row in models do
	local name = strings[row[C.Models.name]]
	local parentIndex = row[C.Models.parent]
	local parent = if parentIndex == 0 then stadium else found[parentIndex]
	local m = if parent ~= nil then parent:FindFirstChild(name) else nil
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

-- every ModelAttrs row set on its model
local A, AK, B = C.ModelAttrs, R.AttrKind, R.Bool
local unset: { string } = {}
for _, row in modelAttrs do
	local name = strings[row[A.name]]
	local kind, raw = row[A.kind], row[A.value]
	local want: any = if kind == AK.String then strings[raw] elseif kind == AK.Boolean then raw == B.True else raw
	local m = found[row[A.model]]
	if m == nil or m:GetAttribute(name) ~= want then
		table.insert(unset, `{strings[models[row[A.model]][C.Models.name]]}.{name}`)
	end
end
check(#unset == 0, `every model attribute the plan gives is set ({#modelAttrs}; wrong: {table.concat(unset, ", ")})`)

-- ---------------------------------------------------------------- the stations
local record = section[N.Key.StageRecord]
local stations: { any } = if record ~= nil then record[N.StageRecord.Stations] else {}
check(#stations > 0, `StageRecord lists the stations ({#stations})`)
local function numbered(prefix: string, n: number): string
	return prefix .. string.format(N.NumberFormat, n)
end
local bad: { string } = {}
for _, s in stations do
	local n = s[N.StageRecord.Station]
	for _, pair in { { N.Model.Counter, s[N.StageRecord.Counter] }, { N.Model.Reveal, s[N.StageRecord.Reveal] } } do
		local name = numbered(pair[1], n)
		local m = stadium:FindFirstChild(name)
		if name ~= pair[2] or m == nil or m:GetAttribute(N.Attr.Station) ~= n then
			table.insert(bad, name)
		end
	end
end
check(
	#bad == 0,
	`each station's Counter and Reveal exist with their Station attribute (wrong: {table.concat(bad, ", ")})`
)
local function prefixed(prefix: string): number
	local n = 0
	for _, c in stadium:GetChildren() do
		if string.sub(c.Name, 1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end
local counters, reveals = prefixed(N.Model.Counter), prefixed(N.Model.Reveal)
check(
	counters == #stations and reveals == #stations,
	`one Counter and one Reveal per station ({counters} and {reveals} for {#stations})`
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

if failures > 0 then
	error(`{failures} checks failed`)
end
print("ALL PASS")
