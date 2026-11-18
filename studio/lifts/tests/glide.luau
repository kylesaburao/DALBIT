-- Offline tests for a moving lift's glide (brief 82: the pure module studio/lifts/client/Glide.luau). Run from the repo
-- root:
--     luau studio/lifts/tests/glide.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The ride's values
-- are the tests' own (Kit.Lifts.Park's shape, not its numbers).
local Glide = require("../client/Glide")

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

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local RIDE, SOFT, STEP = 8, 2, 0.01

-- catches a car that starts or stops short of its stop
test("the ends: none of the travel at the start, all of it at the end", function()
	near(Glide.at(0, RIDE, SOFT), 0, "at the start")
	near(Glide.at(RIDE, RIDE, SOFT), 1, "at the end")
end)

-- catches a jolt: a car that leaves or lands moving
test("the soft ends: no speed at the start or the end", function()
	near(Glide.speed(0, RIDE, SOFT), 0, "at the start")
	near(Glide.speed(RIDE, RIDE, SOFT), 0, "at the end")
	assert(Glide.speed(STEP, RIDE, SOFT) < Glide.speed(SOFT, RIDE, SOFT) / 100, "a slow start")
end)

-- catches a car that backs up, stalls mid-ride, or whose speed does not match its travel
test("the glide goes one way, its speed its travel's rate", function()
	local last = 0
	for k = 1, RIDE / STEP do
		local t = k * STEP
		local f = Glide.at(t, RIDE, SOFT)
		assert(f >= last, "back at " .. t)
		local rate = (f - last) / STEP
		local mid = Glide.speed(t - STEP / 2, RIDE, SOFT)
		assert(math.abs(rate - mid) < 1e-3, "speed at " .. t)
		last = f
	end
	assert(Glide.speed(RIDE / 2, RIDE, SOFT) > 0, "a cruise")
end)

-- catches a car placed off its ride before it starts or after it ends
test("outside the ride: held at its ends, still", function()
	near(Glide.at(-1, RIDE, SOFT), 0, "before")
	near(Glide.at(RIDE + 1, RIDE, SOFT), 1, "after")
	near(Glide.speed(-1, RIDE, SOFT), 0, "still before")
	near(Glide.speed(RIDE + 1, RIDE, SOFT), 0, "still after")
end)

print(string.format("glide: %d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("glide: " .. table.concat(failed, "; "))
end
