--!strict
-- Offline tests for the Probe tool's rules (ServerStorage.DalbitPlayKit.PlayKitProbeRules; brief 70 item 2, tool 2). They
-- catch: a path split wrong (an empty segment accepted, the leading game segment kept), a resolve that throws or names
-- the wrong missing segment, a Kit table walked wrong (a list index by its number), a page that overruns, drops an item
-- or reports no next page, a click point off the object's centre or the inset, a sound not seen advancing across two
-- samples, and a lift car's name built from an id wrongly. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_probe_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitProbeNames = require("../PlayKitProbeNames")
local PlayKitProbeRules = require("../PlayKitProbeRules")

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
local function eq(got: any, want: any)
	if got ~= want then
		error("got " .. tostring(got) .. ", want " .. tostring(want), 2)
	end
end

local ROOT = PlayKitProbeNames.Default.GAME_ROOT

test("splitPath splits and drops the leading root", function()
	local s = PlayKitProbeRules.splitPath(ROOT .. ".Workspace.Dalbit", ROOT)
	eq(s ~= nil and #s, 2)
	eq(s ~= nil and s[1], "Workspace")
	local kept = PlayKitProbeRules.splitPath("Food.Eat.Reach", nil)
	eq(kept ~= nil and #kept, 3)
end)

test("splitPath refuses an empty path or segment", function()
	eq(PlayKitProbeRules.splitPath("", nil), nil)
	eq(PlayKitProbeRules.splitPath("A..B", nil), nil)
	eq(PlayKitProbeRules.splitPath("A.", nil), nil)
end)

type Node = { [string]: any }
local tree: Node = { A = { B = { C = 1 } }, List = { 10, 20 } }

test("resolve finds a node and names the first missing segment", function()
	local found = PlayKitProbeRules.resolve(tree, { "A", "B", "C" }, PlayKitProbeRules.tableChild)
	eq(found.node, 1)
	eq(found.missing, nil)
	local lost = PlayKitProbeRules.resolve(tree, { "A", "X", "C" }, PlayKitProbeRules.tableChild)
	eq(lost.node, nil)
	eq(lost.missing, "A.X")
	local none = PlayKitProbeRules.resolve(tree, {}, PlayKitProbeRules.tableChild)
	eq(none.node, tree)
end)

test("tableChild reads a list entry by its number and a non-table as missing", function()
	local list: any = tree.List
	eq(PlayKitProbeRules.tableChild(list, "2"), 20)
	eq(PlayKitProbeRules.tableChild(5, "x"), nil)
end)

test("page slices, reports the next offset and clamps", function()
	local items = { 1, 2, 3, 4, 5 }
	local first = PlayKitProbeRules.page(items, 0, 2)
	eq(#first.items, 2)
	eq(first.next, 2)
	eq(first.total, 5)
	local last = PlayKitProbeRules.page(items, 4, 2)
	eq(#last.items, 1)
	eq(last.items[1], 5)
	eq(last.next, nil)
	local beyond = PlayKitProbeRules.page(items, 9, 2)
	eq(#beyond.items, 0)
	local clamped = PlayKitProbeRules.page(items, -3, 0)
	eq(clamped.offset, 0)
	eq(clamped.limit, 1)
	local default = PlayKitProbeRules.page(items, nil, nil)
	eq(default.limit, PlayKitProbeNames.Default.PAGE_LIMIT)
	eq(#default.items, 5)
end)

test("keysOf sorts the keys as strings", function()
	local keys = PlayKitProbeRules.keysOf({ b = 1, a = 2, [3] = 3 })
	eq(table.concat(keys, ","), "3,a,b")
end)

test("clickPoint is the centre plus the inset, floored", function()
	local p = PlayKitProbeRules.clickPoint(10, 20, 101, 40, 0, 36)
	eq(p.x, 60)
	eq(p.y, 76)
end)

test("inside tests a viewport", function()
	eq(PlayKitProbeRules.inside({ x = 0, y = 0 }, 800, 600), true)
	eq(PlayKitProbeRules.inside({ x = 800, y = 10 }, 800, 600), false)
	eq(PlayKitProbeRules.inside({ x = -1, y = 10 }, 800, 600), false)
end)

test("advancing needs both samples playing and a changed position", function()
	eq(PlayKitProbeRules.advancing(1, 1.5, true, true), true)
	eq(PlayKitProbeRules.advancing(1, 1, true, true), false)
	eq(PlayKitProbeRules.advancing(1, 1.5, true, false), false)
	eq(PlayKitProbeRules.advancing(1, 1.5, false, true), false)
end)

test("carName prefixes a number and keeps a name", function()
	eq(PlayKitProbeRules.carName(3, "Lift"), "Lift3")
	eq(PlayKitProbeRules.carName("12", "Lift"), "Lift12")
	eq(PlayKitProbeRules.carName("ServiceLift", "Lift"), "ServiceLift")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
