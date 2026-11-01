-- Offline tests for BenchMemo (the NPC efficiency review's B1): one sitting's bench lookup is found once at its seat
-- want and read again as the guest takes the seat and stands up, a "no bench" answer included; a new want or another
-- seat finds it afresh, and a forgotten memo finds it again. Run from the repo root:
--     luau studio/npc/tests/benchmemo.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The seats and
-- lookups are stand-ins; find counts its calls.
local BenchMemo = require("../BenchMemo")

-- ---------------------------------------------------------------- harness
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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- a lookup counting its calls: seat "booth" has a bench (a table), any other seat none (nil)
local function finder()
	local rec = { calls = 0 }
	local bench = { from = "end" }
	function rec.find(seat)
		rec.calls += 1
		return if seat == "booth" then bench else nil
	end
	rec.bench = bench
	return rec
end

test("one sitting finds a bench once: the want's lookup, then the take's and the stand-up's read it", function()
	local memo, f = BenchMemo.new(), finder()
	eq(BenchMemo.fresh(memo, "booth", f.find), f.bench, "the want")
	eq(BenchMemo.get(memo, "booth", f.find), f.bench, "the take")
	eq(BenchMemo.get(memo, "booth", f.find), f.bench, "the stand-up")
	eq(f.calls, 1, "found once")
end)

test("a seat with no bench is kept as no bench, not looked up again", function()
	local memo, f = BenchMemo.new(), finder()
	eq(BenchMemo.fresh(memo, "chair", f.find), nil, "the want")
	eq(BenchMemo.get(memo, "chair", f.find), nil, "the take")
	eq(f.calls, 1, "found once")
end)

test("a new want finds afresh; another seat is found for itself", function()
	local memo, f = BenchMemo.new(), finder()
	BenchMemo.fresh(memo, "booth", f.find)
	BenchMemo.fresh(memo, "booth", f.find)
	eq(f.calls, 2, "a second want for the same seat")
	eq(BenchMemo.get(memo, "chair", f.find), nil, "another seat")
	eq(f.calls, 3, "found for it")
	eq(BenchMemo.get(memo, "chair", f.find), nil, "and kept for it")
	eq(f.calls, 3)
end)

test("forget: the next read finds it again", function()
	local memo, f = BenchMemo.new(), finder()
	BenchMemo.fresh(memo, "booth", f.find)
	BenchMemo.forget(memo)
	eq(memo.seat, nil, "nothing kept")
	eq(BenchMemo.get(memo, "booth", f.find), f.bench)
	eq(f.calls, 2)
end)

test("take: a stand-up from the old seat leaves the next seat's lookup, found at its want, for its take", function()
	local memo, f = BenchMemo.new(), finder()
	BenchMemo.fresh(memo, "booth", f.find) -- the next seat's want, before the stand-up
	eq(BenchMemo.take(memo, "chair", f.find), nil, "the old seat, found now")
	eq(f.calls, 2, "the old seat looked up")
	eq(BenchMemo.get(memo, "booth", f.find), f.bench, "the next seat's take")
	eq(f.calls, 2, "its want's lookup read")
	eq(BenchMemo.take(memo, "booth", f.find), f.bench, "its stand-up")
	eq(f.calls, 2, "taken, not looked up")
	eq(memo.seat, nil, "and forgotten")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
