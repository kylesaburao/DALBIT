--!strict
-- Offline tests for TipGrip (ServerScriptService/DalbitFood/TipGrip.luau): an item that keeps its own size is held
-- lengthwise on the chopsticks. A whole strip's long side runs along the sticks (within ALONG_DEGREES), its thin side
-- across the gap between them, its near end pinched between the tips and the rest out past them, its centre on the
-- sticks' line; the turn is a proper rotation; the gap's axis is the pair's wider side. The boxes are the tests' own,
-- shaped as a whole thick strip's meshes (0.8 long, 0.2 thick, 0.4 wide) and the house pair (two sticks side by side).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/tip_grip.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local TipGrip = require("../TipGrip")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %g, got %g", what, expected, actual), 2)
	end
end

type Vec = TipGrip.Vec

local SHARE = 0.1 -- the tests' own TipGripShare
local ALONG_DEGREES = 20 -- the most the strip's long side may lean off the sticks
-- a whole strip's box in its pivot's axes: long on x, thin on y (resting on y 0), wide on z
local STRIP_LO, STRIP_HI = { -0.4, 0, -0.2 }, { 0.4, 0.2, 0.2 }
-- the pair's box in the tips' frame: two sticks side by side on x, thin on y, running back along +z from the tips
local PAIR_LO, PAIR_HI = { -0.05, 0, 0 }, { 0.05, 0.02, 1 }
local OUT = { 0, 0, -1 }

local function dot(a: Vec, b: Vec): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local placed = TipGrip.place
local function strip(): TipGrip.Lay
	return TipGrip.lay(STRIP_LO, STRIP_HI, SHARE, TipGrip.across(PAIR_LO, PAIR_HI))
end

test("the gap between the sticks is the pair's wider side across them", function()
	local x = TipGrip.across(PAIR_LO, PAIR_HI)
	near(x[1], 1, "side by side on x")
	local y = TipGrip.across({ 0, -0.05, 0 }, { 0.02, 0.05, 1 })
	near(y[2], 1, "one above the other on y")
end)

test("a whole strip lies along the sticks, its thin side across the gap", function()
	local lay = strip()
	local angle = math.deg(math.acos(math.clamp(dot(lay.right, OUT), -1, 1)))
	assert(angle <= ALONG_DEGREES, string.format("the strip's long side is %g degrees off the sticks", angle))
	near(dot(lay.up, { 1, 0, 0 }), 1, "its thickness across the gap")
end)

test("the turn is a proper rotation", function()
	local lay = strip()
	for _, pair in { { lay.right, lay.up }, { lay.up, lay.back }, { lay.back, lay.right } } do
		near(dot(pair[1], pair[2]), 0, "square")
	end
	for _, v in { lay.right, lay.up, lay.back } do
		near(dot(v, v), 1, "unit")
	end
	local r, u, b = lay.right, lay.up, lay.back
	local det = r[1] * (u[2] * b[3] - u[3] * b[2])
		- u[1] * (r[2] * b[3] - r[3] * b[2])
		+ b[1] * (r[2] * u[3] - r[3] * u[2])
	near(det, 1, "not a mirror")
end)

test("its near end is pinched between the tips, the rest out past them, its centre on the sticks' line", function()
	local lay = strip()
	local length = STRIP_HI[1] - STRIP_LO[1]
	local nearEnd = placed(lay, { STRIP_LO[1], 0.1, 0 })
	local farEnd = placed(lay, { STRIP_HI[1], 0.1, 0 })
	local centre = placed(lay, { 0, 0.1, 0 })
	near(nearEnd[3], SHARE * length, "the near end the grip share back from the tips")
	near(farEnd[3], -(1 - SHARE) * length, "the far end out past them")
	near(centre[1], 0, "the centre between the sticks")
	near(centre[2], 0, "the centre in the sticks' plane")
	near(centre[3], -(0.5 - SHARE) * length, "the centre out along the sticks")
end)

test("a cube still gets a thin side apart from its long one", function()
	local lay = TipGrip.lay({ 0, 0, 0 }, { 1, 1, 1 }, SHARE, { 1, 0, 0 })
	near(dot(lay.right, OUT), 1, "x along the sticks")
	near(dot(lay.up, { 1, 0, 0 }), 1, "y across the gap")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tip_grip: " .. table.concat(failed, "; "))
end
