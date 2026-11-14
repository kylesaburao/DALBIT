--!strict
-- Offline test of the crate preload list (DalbitMix/MixCrate.luau). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_crate.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. The keys, ids and prefix are the
-- test's own.
local MixCrate = require("../MixCrate")
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function near(a: number, b: number, tolerance: number, what: string)
	expect(math.abs(a - b) <= tolerance, what .. ": " .. tostring(a) .. " vs " .. tostring(b))
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local PREFIX = "asset:"
test("uris: each key's asset once, in key order, a key with no asset left out", function()
	local assets = { B = { id = 2 }, A = { id = 1 }, C = { id = 2 } }
	local out = MixCrate.uris({ "B", "Missing", "A", "B", "C" }, assets, PREFIX)
	expect(table.concat(out, ",") == "asset:1,asset:2", table.concat(out, ","))
	expect(#MixCrate.uris({}, assets, PREFIX) == 0, "an empty crate")
	-- failure caught: a track downloaded twice, or a missing asset breaking the whole preload
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
