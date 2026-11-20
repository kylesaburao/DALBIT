-- Offline test of the order row's fit (studio/services/ReplicatedStorage/DalbitFood/OrderRowFit.luau): a height the
-- engine has not reported (0, negative, NaN, infinite) yields no scale, so the row stays hidden instead of drawing at
-- design size for a frame; a real height yields height / side. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/order_row_fit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Fit = require("../OrderRowFit")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local SIDE = 80 -- the test's own design side in px

test("an unreported height gives no scale (row hidden)", function()
	assert(Fit.fit(0, SIDE) == nil, "zero")
	assert(Fit.fit(-5, SIDE) == nil, "negative")
	assert(Fit.fit(0 / 0, SIDE) == nil, "nan")
	assert(Fit.fit(math.huge, SIDE) == nil, "infinite")
end)

test("a bad side gives no scale", function()
	assert(Fit.fit(40, 0) == nil, "zero side")
	assert(Fit.fit(40, -1) == nil, "negative side")
end)

test("a reported height scales the design side to it", function()
	assert(Fit.fit(40, SIDE) == 0.5, "half")
	assert(Fit.fit(SIDE, SIDE) == 1, "same")
	assert(Fit.fit(SIDE / 10, SIDE) == 0.1, "a tenth")
end)

test("coming into view, going out and coming back is hidden, shown, hidden, shown", function()
	local seen = {}
	for _, abs in { 0, 32, 0, 16 } do
		table.insert(seen, Fit.fit(abs, SIDE) ~= nil)
	end
	assert(seen[1] == false and seen[2] == true and seen[3] == false and seen[4] == true, "visibility sequence")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
