--!strict
-- Offline test of the Seoul 2100 technical levels' section constructor (brief 42, s5): SeoulBelow on seoul_mock with
-- the real Kit and the generated SeoulPlan. It builds SeoulPlan.Below into a mock Below model through SeoulBelow.build
-- (and so SeoulRows.build) and checks, against the plan's own rows (the Python's, seoul_below.py's): no error; the
-- part count is the Parts rows'; every Models row's model exists under its parent and there are no others; the lights,
-- the signs and the interior zones are as many as the Lights, Signs and Interiors rows (each zone tagged and named
-- with its Kit.Atmosphere.Interiors entry); every Gates row parks and swings its leaf through Walls (a stand-in that
-- counts the calls, as tests/seoul_rows.luau's); and it prints the warnings the build gave.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_below.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulBelow.luau
-- Prints PASS or FAIL per check, then "ALL PASS" or the failures; errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc, belowSrc = ...
assert(
	kitSrc and partsSrc and readSrc and rowsSrc and belowSrc,
	"pass Kit, SeoulParts, SeoulRowsRead, SeoulRows and SeoulBelow (see the header)"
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
local SeoulBelow = Mock.load(belowSrc, "SeoulBelow", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRows = SeoulRows,
	SeoulPlan = SeoulPlan,
})
local kit = Mock.seoulKit(kitSrc)

-- Walls' stand-in: counts the parks and swings SeoulRows makes for the gates
local parks, swings = 0, 0
kit.Walls = {
	park = function()
		parks += 1
	end,
	swing = function()
		swings += 1
	end,
}

local R = SeoulNames.Rows
local K, C = R.Key, R.Columns
local section: any = SeoulPlan.Below
local strings: { string } = section[K.Strings]
local models: { { number } } = section[K.Models] or {}
local parts: { { number } } = section[K.Parts] or {}
local function rowsOf(key: string): { { number } }
	return section[key] or {}
end
-- the Roblox light classes SeoulRows makes (spot, surface, point; a Kit.light kind is one of them)
local LIGHT_CLASSES = table.freeze({ SpotLight = true, SurfaceLight = true, PointLight = true })
local SIGN_CLASS = "SurfaceGui"

check(#parts > 0, `SeoulPlan.Below has Parts rows ({#parts})`)

-- ---------------------------------------------------------------- the build
local below = Mock.new("Model")
below.Name = SeoulNames.Models.Below
Mock.clearWarnings()
local built, err = pcall(SeoulBelow.build, below, SeoulPlan, kit)
check(built, "SeoulBelow.build runs without error" .. (if built then "" else ": " .. tostring(err)))
for _, w in Mock.warnings do
	print("WARN " .. w)
end

local function count(root: any, keep: (any) -> boolean): number
	local n = 0
	for _, d in root:GetDescendants() do
		if keep(d) then
			n += 1
		end
	end
	return n
end
local built_parts = count(below, function(d)
	return d:IsA("BasePart")
end)
check(built_parts == #parts, `the parts are the Parts rows' {#parts}, the Python's count ({built_parts} built)`)

-- ---------------------------------------------------------------- the models
local found: { [number]: any } = {}
local missing: { string } = {}
for i, row in models do
	local name = strings[row[C.Models.name]]
	local parentIndex = row[C.Models.parent]
	local parent = if parentIndex == 0 then below else found[parentIndex]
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
check(count(below, function(d)
	return d:IsA("Model")
end) == #models, "no models beyond the plan's")

-- ---------------------------------------------------------------- lights, signs, interiors, gates
local lightRows, signRows = rowsOf(K.Lights), rowsOf(K.Signs)
local lights = count(below, function(d)
	return LIGHT_CLASSES[d.ClassName] == true
end)
check(lights == #lightRows, `the lights are the Lights rows' {#lightRows} ({lights} built)`)
local signs = count(below, function(d)
	return d:IsA(SIGN_CLASS)
end)
check(signs == #signRows, `the signs are the Signs rows' {#signRows} ({signs} built)`)

local I = kit.Kit.Atmosphere.Interiors
local interiorRows = rowsOf(K.Interiors)
local zones = count(below, function(d)
	return d:IsA("BasePart") and d:HasTag(I.Tag) and I.Entries[d:GetAttribute(I.Attribute)] ~= nil
end)
check(
	zones == #interiorRows,
	`the interior zones are the Interiors rows' {#interiorRows}, each tagged with its entry ({zones} built)`
)

local gateRows = rowsOf(K.Gates)
check(
	parks == #gateRows and swings == #gateRows,
	`every gate parked and swung through Walls ({#gateRows} rows; {parks} parks, {swings} swings)`
)

if failures > 0 then
	error(`{failures} checks failed`)
end
print("ALL PASS")
