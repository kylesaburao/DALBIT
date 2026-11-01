-- Offline tests for the street system's names (the pure module studio/streets/StreetNames.luau): every table is frozen
-- and holds strings, no two names in a group repeat, and the module's own name and its folder are in it. Run from the
-- repo root:
--     luau studio/streets/tests/streetnames.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local StreetNames = require("../StreetNames")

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

local GROUPS = { "Module", "Inst", "Class", "Group", "Why", "Prefix", "Tag", "Attr", "Body", "Prop", "Face", "Speech" }

test("the module and each group are frozen tables of non-empty strings", function()
	eq(table.isfrozen(StreetNames), true, "StreetNames frozen")
	for _, g in GROUPS do
		local group = (StreetNames :: any)[g]
		eq(type(group), "table", g .. " is a table")
		eq(table.isfrozen(group), true, g .. " frozen")
		for key, value in group do
			eq(type(value), "string", g .. "." .. key .. " is a string")
			eq(#value > 0, true, g .. "." .. key .. " is not empty")
		end
	end
end)

test("no two names in a group repeat", function()
	for _, g in GROUPS do
		local seen = {}
		for key, value in (StreetNames :: any)[g] do
			eq(seen[value], nil, g .. "." .. key .. " repeats " .. value)
			seen[value] = key
		end
	end
end)

test("the module names its own folder and itself, and every sibling module the tests load", function()
	eq(StreetNames.Module.Folder, "DalbitStreets", "Module.Folder")
	eq(StreetNames.Module.Names, "StreetNames", "Module.Names")
	for _, key in { "Signal", "Route", "Stream", "LookData", "Names" } do
		local ok = pcall(require, "../" .. StreetNames.Module[key])
		eq(ok, true, "Module." .. key .. " loads as ../" .. StreetNames.Module[key])
	end
end)

test("the busker's tag and attribute are the names agreed with b3's guitar sound", function()
	eq(StreetNames.Tag.Busker, "DalbitBusker", "Tag.Busker")
	eq(StreetNames.Attr.Playing, "Playing", "Attr.Playing")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("streetnames: " .. #failed .. " failed")
end
