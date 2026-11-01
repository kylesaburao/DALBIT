-- Offline tests for which Models the grill tables' setting match collects (ServerScriptService/DalbitFood/
-- FoodSittings.luau, isSettingChunk): a chunk named with the setting prefix, and a built name without it (the soban's,
-- BuildNames.GrillTables.SobanSetting); and the key a chunk marked Kit.Grills.SettingOf belongs to (ownerOf), which no
-- other table may claim. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food_sittings.luau
-- The soban's name comes from BuildNames; the prefix is a stand-in for Kit.Food.Table.SettingPrefix. The expectations are
-- worked out by hand. Exits with an error when a test fails.
local FoodSittings = require("../FoodSittings")
local BuildNames = require("../../../../build/BuildNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- Kit.Food.Table.SettingPrefix's role: any prefix the chunks share
local PREFIX = "Prefix_"
local SOBAN = BuildNames.GrillTables.SobanSetting
local UNPREFIXED = { SOBAN }

test("a chunk named with the prefix is collected", function()
	eq(FoodSittings.isSettingChunk(PREFIX .. "60_123", PREFIX, UNPREFIXED), true, "prefixed chunk")
	eq(FoodSittings.isSettingChunk(PREFIX, PREFIX, UNPREFIXED), true, "the bare prefix")
end)

test("the soban's setting chunk is collected without the prefix", function()
	eq(string.sub(SOBAN, 1, #PREFIX) == PREFIX, false, "the soban's name carries no prefix")
	eq(FoodSittings.isSettingChunk(SOBAN, PREFIX, UNPREFIXED), true, "soban chunk")
	eq(FoodSittings.isSettingChunk(SOBAN, PREFIX, {}), false, "soban chunk with no unprefixed names")
end)

test("other models are not collected", function()
	eq(FoodSittings.isSettingChunk("GrillTable_60_123", PREFIX, UNPREFIXED), false, "a grill table")
	eq(FoodSittings.isSettingChunk(SOBAN .. "_1", PREFIX, UNPREFIXED), false, "a longer name")
	eq(FoodSittings.isSettingChunk("x" .. PREFIX, PREFIX, UNPREFIXED), false, "the prefix inside a name")
end)

test("a chunk marked SettingOf belongs to the key its pieces name", function()
	eq(FoodSittings.ownerOf({ "Soban", "Soban" }), "Soban", "marked pieces")
	eq(FoodSittings.ownerOf({ 3, true, "Soban" }), "Soban", "the first string among other values")
	eq(FoodSittings.ownerOf({}), nil, "no marked piece")
	eq(FoodSittings.ownerOf({ 1, false }), nil, "no string")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("food_sittings: " .. table.concat(failed, ", "))
end
