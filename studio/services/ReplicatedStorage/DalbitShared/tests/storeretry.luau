--!strict
-- Offline tests for the shared DataStore retry StoreRetry (ReplicatedStorage.DalbitShared.StoreRetry). Run from the
-- repo root:
--     luau studio/services/ReplicatedStorage/DalbitShared/tests/storeretry.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The store calls and
-- the wait are fakes that record what happened; the tries and gaps are the tests' own.
local StoreRetry = require("../StoreRetry")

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

local RETRY: StoreRetry.Retry = { tries = 3, gap = 2 }

-- a store call that fails `failures` times, then returns `value`; and a wait that records each gap
local function fake(failures: number, value: any): (() -> any, () -> number)
	local calls = 0
	return function(): any
		calls += 1
		if calls <= failures then
			error("store busy " .. calls, 0)
		end
		return value
	end, function(): number
		return calls
	end
end
local function waits(): ({ number }, StoreRetry.Wait)
	local out: { number } = {}
	return out, function(seconds: number)
		table.insert(out, seconds)
	end
end

test("a first success returns at once, no wait", function()
	local get, calls = fake(0, "stored")
	local waited, wait = waits()
	local ok, value, err = StoreRetry.load(get, RETRY, wait)
	eq(ok, true, "ok")
	eq(value, "stored", "the value")
	eq(err, nil, "no error")
	eq(calls(), 1, "one call")
	eq(#waited, 0, "no wait")
end)

test("a failure is retried after the gap", function()
	local get, calls = fake(2, "stored")
	local waited, wait = waits()
	local ok, value = StoreRetry.load(get, RETRY, wait)
	eq(ok, true, "ok on the third try")
	eq(value, "stored", "the value")
	eq(calls(), 3, "three calls")
	eq(table.concat(waited, ","), "2,2", "a gap between tries")
end)

test("after the last try it gives up with the last error, no wait after", function()
	local get, calls = fake(5, "stored")
	local waited, wait = waits()
	local ok, value, err = StoreRetry.load(get, RETRY, wait)
	eq(ok, false, "failed")
	eq(value, nil, "no value")
	eq(err, "store busy 3", "the last error")
	eq(calls(), RETRY.tries, "tries calls, never more")
	eq(#waited, RETRY.tries - 1, "no wait after the last")
end)

test("a nil stored value is a success", function()
	local get = fake(0, nil)
	local _, wait = waits()
	local ok, value = StoreRetry.load(get, RETRY, wait)
	eq(ok, true, "ok: nothing stored yet")
	eq(value, nil, "nil")
end)

test("a save with one try calls once and hands back its error", function()
	local update, calls = fake(1, nil)
	local waited, wait = waits()
	local ok, err = StoreRetry.save(update, { tries = 1, gap = 2 }, wait)
	eq(ok, false, "failed")
	eq(err, "store busy 1", "its error")
	eq(calls(), 1, "one call")
	eq(#waited, 0, "no wait")
end)

test("a save succeeds on a retry", function()
	local update = fake(1, nil)
	local _, wait = waits()
	local ok, err = StoreRetry.save(update, RETRY, wait)
	eq(ok, true, "saved")
	eq(err, nil, "no error")
end)

test("fewer than one try is refused", function()
	local get = fake(0, nil)
	local _, wait = waits()
	local ok = pcall(StoreRetry.load, get, { tries = 0, gap = 2 }, wait)
	eq(ok, false, "asserts")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("storeretry tests failed: " .. table.concat(failed, ", "))
end
