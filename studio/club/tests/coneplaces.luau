-- Offline tests for the cones' places round ECLIPSE's rig (studio/club/client/ConePlaces.luau): the mirror partners,
-- the sides, the pair and own places and their counts, on the tests' own points. Run from the repo root:
--     luau studio/club/tests/coneplaces.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ConePlaces = require("../client/ConePlaces")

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

local function eq(a: any, b: any, what: string)
	assert(a == b, what .. ": " .. tostring(a) .. " ~= " .. tostring(b))
end

local function p(x: number, z: number): ConePlaces.Point
	return { x = x, y = 10, z = z }
end

test("a mirrored pair and a cone on the line: sides, partners' pair places, own places round the rig", function()
	-- east of the middle: one cone each side of the line (z = -4 and 4) and one on it, further east
	local layout = ConePlaces.places({ p(2, -4), p(2, 4), p(6, 0) })
	local a, b, c = layout.places[1], layout.places[2], layout.places[3]
	eq(a.side, -1, "side -1 cone's side")
	eq(b.side, 1, "side 1 cone's side")
	eq(c.side, 0, "line cone's side")
	-- the half: the line cone (angle 0 from +X) first, then the side -1 cone; the side 1 cone takes its partner's
	eq(c.pair, 1, "line cone's pair")
	eq(a.pair, 2, "side -1 cone's pair")
	eq(b.pair, a.pair, "side 1 cone takes its partner's pair")
	eq(layout.half, 2, "half")
	eq(layout.count, 3, "count")
	-- own: by bearing counter-clockwise from +X in plan (plan +y is world -Z): the line cone, the side -1 one, the side 1
	eq(c.own, 1, "line cone's own")
	eq(a.own, 2, "side -1 cone's own")
	eq(b.own, 3, "side 1 cone's own")
end)

test("bearings run 0 .. 2 pi, counter-clockwise in plan from +X", function()
	local layout = ConePlaces.places({ p(4, 0), p(0, -4), p(-4, 0), p(0, 4) })
	local quarter = math.pi / 2
	for i, want in { 0, quarter, 2 * quarter, 3 * quarter } do
		assert(math.abs(layout.places[i].around - want) < 1e-9, "bearing " .. i .. ": " .. layout.places[i].around)
	end
end)

test("no cones: empty places", function()
	local layout = ConePlaces.places({})
	eq(#layout.places, 0, "places")
	eq(layout.half, 0, "half")
	eq(layout.count, 0, "count")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAIL " .. table.concat(failed, ", "))
end
