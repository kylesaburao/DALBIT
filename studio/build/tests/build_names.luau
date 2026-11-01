--!strict
-- Offline test of the build's names (studio/build/BuildNames.luau): every table in it, nested ones too, is frozen,
-- every leaf is a non-empty string, and no table is empty. Run from the repo root:
--   luau studio/build/tests/build_names.luau
-- Prints "ALL PASS" or the failures; errors on a failure.
local BuildNames = require("../BuildNames")

local failures: { string } = {}
local leaves = 0

local function check(t: { [unknown]: unknown }, path: string)
	if not table.isfrozen(t) then
		table.insert(failures, path .. " is not frozen")
	end
	if next(t) == nil then
		table.insert(failures, path .. " is empty")
	end
	for key, value in t do
		local at = path .. "." .. tostring(key)
		if type(value) == "table" then
			check(value, at)
		elseif type(value) == "string" then
			if value == "" then
				table.insert(failures, at .. " is an empty string")
			end
			leaves += 1
		else
			table.insert(failures, at .. " is a " .. type(value) .. ", not a string")
		end
	end
end

check(BuildNames, "BuildNames")

if #failures > 0 then
	for _, f in failures do
		print("FAIL " .. f)
	end
	error(#failures .. " failures")
end
print(leaves .. " names, every table frozen")
print("ALL PASS")
