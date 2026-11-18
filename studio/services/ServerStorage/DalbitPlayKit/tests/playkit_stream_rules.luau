--!strict
-- Offline tests for the PlayKit's streaming-count rules (ServerStorage.DalbitPlayKit.PlayKitStreamRules; brief 70 item 2).
-- They catch: a key that does not match context.sums's (Folders joined, a row Model ending it, "(root)" for none); a
-- tally that drops or double-counts a part, loses the first mode, or leaves the rows out of key order. Test data only.
-- Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_stream_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitStreamRules = require("../PlayKitStreamRules")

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

test("a key is the Folders then the row Model, as context.sums keys its rows", function()
	check(PlayKitStreamRules.key({ "Skyline" }, "E") == "Skyline/E", "folder and model")
	check(PlayKitStreamRules.key({}, "OwnTower") == "OwnTower", "model alone")
	check(PlayKitStreamRules.key({ "A", "B" }, nil) == "A/B", "folders alone")
	check(PlayKitStreamRules.key({}, nil) == PlayKitStreamRules.ROOT_KEY, "no folder or model")
end)

test("the key leaves its input list unchanged", function()
	local folders = { "Skyline" }
	PlayKitStreamRules.key(folders, "E")
	check(#folders == 1, "the folders list grew")
end)

test("the tally merges by key, keeps the first mode, sorts and totals", function()
	local t = PlayKitStreamRules.tally({
		{ key = "Taxis", parts = 3, mode = "Persistent" },
		{ key = "Skyline/E", parts = 5, mode = "Persistent" },
		{ key = "Taxis", parts = 4, mode = "Atomic" },
	})
	check(t.total == 12 and #t.rows == 2, "total or row count wrong")
	check(t.rows[1].key == "Skyline/E" and t.rows[2].key == "Taxis", "rows not in key order")
	check(t.rows[2].parts == 7 and t.rows[2].mode == "Persistent", "merge or first mode wrong")
end)

test("an empty tally is empty", function()
	local t = PlayKitStreamRules.tally({})
	check(t.total == 0 and #t.rows == 0, "not empty")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
