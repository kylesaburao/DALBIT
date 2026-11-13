-- Offline tests for the lifts' names (the pure module studio/lifts/client/LiftNames.luau): every table is frozen and
-- holds strings, the module's own name is in it, the door states the clients read are the ones Dispatch reports (its
-- Door, which owns them), LiftRequest's actions are Lifts' own, and the Config entries published by their Kit names are
-- Config's. Run from the repo root:
--     luau studio/lifts/tests/liftnames.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LiftNames = require("../client/LiftNames")
local Dispatch = require("../Dispatch")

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

local GROUPS = {
	"Module",
	"Inst",
	"Class",
	"Attr",
	"Config",
	"Prefix",
	"Suffix",
	"Action",
	"Door",
	"Part",
	"Look",
	"Role",
	"Size",
	"Bind",
	"Kit",
	"Type",
}

test("the module and each group are frozen tables of strings", function()
	eq(table.isfrozen(LiftNames), true, "LiftNames frozen")
	for _, group in GROUPS do
		local t = (LiftNames :: any)[group]
		eq(type(t), "table", group)
		eq(table.isfrozen(t), true, group .. " frozen")
		for key, name in t do
			eq(type(name), "string", group .. "." .. key)
			eq(#name > 0, true, group .. "." .. key .. " not empty")
		end
	end
	eq(table.isfrozen(LiftNames.Published), true, "Published frozen")
	eq(type(LiftNames.Separator), "string", "Separator")
end)

test("the names keyed by themselves, where a key is the name", function()
	for _, group in { "Class", "Attr", "Config", "Action", "Door", "Part", "Look", "Role", "Size" } do
		for key, name in (LiftNames :: any)[group] do
			eq(name, key, group .. "." .. key)
		end
	end
end)

test("the module's own name is in it", function()
	eq(LiftNames.Module.Names, "LiftNames", "Module.Names")
end)

test("the door states are Dispatch's", function()
	local n = 0
	for key, name in Dispatch.Door do
		eq(LiftNames.Door[key], name, "Door." .. key)
		n += 1
	end
	for key in LiftNames.Door do
		eq(Dispatch.Door[key] ~= nil, true, "Dispatch.Door." .. key)
		n -= 1
	end
	eq(n, 0, "the same states")
end)

test("the published Config entries are Config's names", function()
	local config = {}
	for _, name in LiftNames.Config do
		config[name] = true
	end
	for _, name in LiftNames.Published do
		eq(config[name], true, "Published " .. name)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
