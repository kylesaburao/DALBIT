--!strict
-- Offline tests for the shared HUD layout's pure parts, HudLayout.scale and HudLayout.proxy
-- (ReplicatedStorage.DalbitShared.HudLayout; corner, pad and panel are Roblox glue, checked in Play). Run from the repo
-- root:
--     luau studio/services/ReplicatedStorage/DalbitShared/tests/hudlayout.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The display values
-- are the tests' own (Kit.Display's shape, not its numbers), so a Kit change never breaks a rule's test.
local HudLayout = require("../HudLayout")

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
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local D: HudLayout.Display = { ReferenceHeight = 100, MinScale = 0.5, MaxScale = 2, CornerRadius = 3, PanelPadding = 5 }

test("the scale is the viewport's height over the reference", function()
	eq(HudLayout.scale(100, D), 1, "at the reference")
	eq(HudLayout.scale(150, D), 1.5, "taller")
	eq(HudLayout.scale(75, D), 0.75, "shorter")
end)

test("the scale stays within MinScale..MaxScale", function()
	eq(HudLayout.scale(10, D), D.MinScale, "a tiny screen")
	eq(HudLayout.scale(1000, D), D.MaxScale, "a huge screen")
end)

test("no viewport yet counts as the reference height", function()
	eq(HudLayout.scale(nil, D), 1, "nil height")
end)

test("the proxy reads each value by name at each index", function()
	local store: { [string]: any } = { Gap = 4 }
	local reads = 0
	local V = HudLayout.proxy(function(name: string): any
		reads += 1
		return store[name]
	end)
	eq(V.Gap, 4, "read through")
	store.Gap = 8
	eq(V.Gap, 8, "a changed value is read fresh")
	eq(V.Missing, nil, "an unknown name is nil")
	eq(reads, 3, "every index reads")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hudlayout tests failed: " .. table.concat(failed, ", "))
end
