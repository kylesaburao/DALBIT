-- Offline tests for the zone playlists' load-failure backoff (the pure module studio/sound/LoadRetry.luau): a failed
-- track sits out of the draw until its retry time, the delay doubles per failure in a row up to the cap, and a load
-- clears it. Run from the repo root:
--     luau studio/sound/tests/loadretry.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The keys, times and
-- config are the tests' own.
local LoadRetry = require("../LoadRetry")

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

local cfg = { base = 10, max = 35 }
local list = { "a", "b", "c" }

test("a failed track is out of the draw until its retry time, then back", function()
	local r = LoadRetry.new()
	LoadRetry.failed(r, cfg, "b", 100)
	assert(table.concat(LoadRetry.ready(r, list, 105), ",") == "a,c")
	assert(table.concat(LoadRetry.ready(r, list, 110), ",") == "a,b,c")
end)

test("the delay doubles per failure in a row and stops at the cap", function()
	local r = LoadRetry.new()
	LoadRetry.failed(r, cfg, "a", 0)
	assert(LoadRetry.wait(r, 0) == 10)
	LoadRetry.failed(r, cfg, "a", 0)
	assert(LoadRetry.wait(r, 0) == 20)
	LoadRetry.failed(r, cfg, "a", 0)
	assert(LoadRetry.wait(r, 0) == 35)
	LoadRetry.failed(r, cfg, "a", 0)
	assert(LoadRetry.wait(r, 0) == 35)
end)

test("a load clears the record, so the next failure starts from the base again", function()
	local r = LoadRetry.new()
	LoadRetry.failed(r, cfg, "a", 0)
	LoadRetry.failed(r, cfg, "a", 0)
	LoadRetry.loaded(r, "a")
	assert(LoadRetry.wait(r, 0) == nil)
	LoadRetry.failed(r, cfg, "a", 0)
	assert(LoadRetry.wait(r, 0) == 10)
end)

test("wait is the earliest retry, never negative, nil when none waits", function()
	local r = LoadRetry.new()
	assert(LoadRetry.wait(r, 0) == nil)
	LoadRetry.failed(r, cfg, "a", 0)
	LoadRetry.failed(r, cfg, "b", 5)
	assert(LoadRetry.wait(r, 4) == 6)
	assert(LoadRetry.wait(r, 50) == 0)
end)

test("every track failed leaves nothing ready, and the list is not changed", function()
	local r = LoadRetry.new()
	for _, k in list do
		LoadRetry.failed(r, cfg, k, 0)
	end
	assert(#LoadRetry.ready(r, list, 1) == 0)
	assert(#list == 3)
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
