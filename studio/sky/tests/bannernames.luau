-- Offline tests for the staff banner's names (the pure module studio/sky/client/BannerNames.luau): every table is
-- frozen, holds strings and keys each name by itself. Run from the repo root:
--     luau studio/sky/tests/bannernames.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BannerNames = require("../client/BannerNames")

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

test("the names table and its groups are frozen", function()
	assert(table.isfrozen(BannerNames), "BannerNames is not frozen")
	assert(table.isfrozen(BannerNames.Module), "BannerNames.Module is not frozen")
end)

test("each name is a string keyed by itself", function()
	for key, value in BannerNames.Module do
		assert(type(value) == "string", "Module." .. tostring(key) .. " is not a string")
		assert(key == value, "Module." .. tostring(key) .. " is not keyed by itself")
	end
end)

test("the banner's strip module is named", function()
	assert(BannerNames.Module.HudLines ~= nil, "Module.HudLines is missing")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("bannernames: " .. table.concat(failed, ", "))
end
