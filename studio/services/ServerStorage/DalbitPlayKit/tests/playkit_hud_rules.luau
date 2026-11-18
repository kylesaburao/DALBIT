--!strict
-- Offline tests for the PlayKit's HUD overlap reply (ServerStorage.DalbitPlayKit.PlayKitHudRules; brief 70 item 2). They
-- catch: a verdict that is not the report's last line (so a trimmed reply loses it), a header line dropped or reordered,
-- and an empty report that is not an empty verdict. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_hud_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitHudRules = require("../PlayKitHudRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

test("split keeps the last line as the verdict and the rest as lines in order", function()
	local split = PlayKitHudRules.split("root A\nviewport 844x390\nleaves 3  panes 1\nPASS")
	check(split.verdict == "PASS", "verdict " .. split.verdict)
	check(#split.lines == 3, "lines " .. #split.lines)
	check(split.lines[1] == "root A" and split.lines[3] == "leaves 3  panes 1", "lines in order")
end)

test("split keeps a FAIL count verdict whole and the fault lines before it", function()
	local split = PlayKitHudRules.split("root A\n  Overlap A.B [0,0 4x4]  x  A.C [1,1 4x4]\nFAIL 1")
	check(split.verdict == "FAIL 1", "verdict " .. split.verdict)
	check(#split.lines == 2, "lines " .. #split.lines)
end)

test("split reads a one-line report as a verdict with no lines", function()
	local split = PlayKitHudRules.split("FAIL")
	check(split.verdict == "FAIL" and #split.lines == 0, "one line")
end)

test("split reads an empty report as an empty verdict", function()
	local split = PlayKitHudRules.split("")
	check(split.verdict == "" and #split.lines == 0, "empty")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
