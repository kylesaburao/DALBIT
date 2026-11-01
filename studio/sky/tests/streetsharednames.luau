-- Offline tests for the street's client-readable names (the pure module studio/sky/client/StreetSharedNames.luau):
-- every table is frozen and holds non-empty strings, the busker's tag and attribute are the names b3's guitar sound
-- finds, and StreetNames re-exports the same tables. Run from the repo root:
--     luau studio/sky/tests/streetsharednames.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local StreetSharedNames = require("../client/StreetSharedNames")
local StreetNames = require("../../streets/StreetNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local GROUPS = { "Tag", "Attr" }

test("the module and each group are frozen tables of non-empty strings", function()
	eq(table.isfrozen(StreetSharedNames), true, "StreetSharedNames frozen")
	for _, g in GROUPS do
		local group = (StreetSharedNames :: any)[g]
		eq(type(group), "table", g .. " is a table")
		eq(table.isfrozen(group), true, g .. " frozen")
		for key, value in group do
			eq(type(value), "string", g .. "." .. key .. " is a string")
			eq(#value > 0, true, g .. "." .. key .. " is not empty")
		end
	end
end)

test("the busker's tag and attribute are the names b3's guitar sound finds", function()
	eq(StreetSharedNames.Tag.Busker, "DalbitBusker", "Tag.Busker")
	eq(StreetSharedNames.Attr.Playing, "Playing", "Attr.Playing")
end)

test("StreetNames re-exports these tables and names the module", function()
	eq(StreetNames.Tag, StreetSharedNames.Tag, "StreetNames.Tag")
	eq(StreetNames.Attr, StreetSharedNames.Attr, "StreetNames.Attr")
	eq(StreetNames.Module.SharedNames, "StreetSharedNames", "StreetNames.Module.SharedNames")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
