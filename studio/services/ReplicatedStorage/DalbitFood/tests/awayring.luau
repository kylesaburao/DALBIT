-- Offline test of the away timer's sweep maths (studio/services/ReplicatedStorage/DalbitFood/AwayRing.luau): the
-- fraction left and the clockwise angle at a given server time, done at the hold's end, and the two half rings'
-- gradient rotations. The hold is the test's own number, so the expectations don't move when Kit is tuned. Run from the
-- repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/awayring.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local AwayRing = require("../AwayRing")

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
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end
local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

local HOLD, SINCE = 80, 1000.5

test("at the away start the ring is full: nothing erased, not done", function()
	local s = AwayRing.sweep(SINCE, SINCE, HOLD)
	near(s.left, 1, "left")
	near(s.erased, 0, "erased")
	truthy(not s.done, "not done")
end)

test("it shrinks linearly: a quarter, half and three quarters through", function()
	for _, q in { 0.25, 0.5, 0.75 } do
		local s = AwayRing.sweep(SINCE, SINCE + q * HOLD, HOLD)
		near(s.left, 1 - q, "left at " .. q)
		near(s.erased, 360 * q, "erased at " .. q)
		truthy(not s.done, "not done at " .. q)
	end
end)

test("at the hold's end and after it the ring is shut and done", function()
	for _, extra in { 0, 1, 500 } do
		local s = AwayRing.sweep(SINCE, SINCE + HOLD + extra, HOLD)
		near(s.left, 0, "left +" .. extra)
		near(s.erased, 360, "erased +" .. extra)
		truthy(s.done, "done +" .. extra)
	end
end)

test("a clock behind the start counts as the start", function()
	local s = AwayRing.sweep(SINCE, SINCE - 3, HOLD)
	near(s.left, 1, "left")
	near(s.erased, 0, "erased")
	truthy(not s.done, "not done")
end)

test("the ring only ever shrinks as time runs", function()
	local last = 2
	for i = 0, 100 do
		local s = AwayRing.sweep(SINCE, SINCE + HOLD * i / 100, HOLD)
		truthy(s.left <= last, "left never grows at step " .. i)
		near(s.left + s.erased / 360, 1, "left and erased agree at step " .. i)
		last = s.left
	end
end)

test("a hold of nothing is done at once", function()
	local s = AwayRing.sweep(SINCE, SINCE, 0)
	truthy(s.done, "done")
	near(s.left, 0, "left")
end)

test("the half rings: the right half turns first, the left half once the right is spent", function()
	local h = AwayRing.halves(0)
	near(h.right, 0, "right at 0")
	near(h.left, 180, "left at 0")
	h = AwayRing.halves(90)
	near(h.right, 90, "right at 90")
	near(h.left, 180, "left at 90")
	h = AwayRing.halves(180)
	near(h.right, 180, "right at 180")
	near(h.left, 180, "left at 180")
	h = AwayRing.halves(270)
	near(h.right, 180, "right at 270")
	near(h.left, 270, "left at 270")
	h = AwayRing.halves(360)
	near(h.right, 180, "right at 360")
	near(h.left, 360, "left at 360")
end)

test("the half rings clamp an angle outside the circle", function()
	local under, over = AwayRing.halves(-20), AwayRing.halves(400)
	near(under.right, 0, "right under")
	near(under.left, 180, "left under")
	near(over.right, 180, "right over")
	near(over.left, 360, "left over")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
