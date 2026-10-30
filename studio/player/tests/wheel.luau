-- Offline tests for the emote wheel's slice geometry (phase 5q: the pure module studio/player/client/Wheel.luau). Run from the
-- repo root:
--     luau studio/player/tests/wheel.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Wheel = require("../client/Wheel")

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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local INNER, OUTER = 0.14, 0.5 -- the tests' own: a hub radius and a wheel radius in the same unit

test("angle is clockwise from straight up, in [0, 2 pi)", function()
	near(Wheel.angle(0, -1), 0, "up")
	near(Wheel.angle(1, 0), math.pi / 2, "right")
	near(Wheel.angle(0, 1), math.pi, "down")
	near(Wheel.angle(-1, 0), 3 * math.pi / 2, "left")
	near(Wheel.angle(-1e-9, -1), 2 * math.pi - 1e-9, "just left of up")
end)

test("direction puts slice 1 straight up and the rest clockwise", function()
	local x, y = Wheel.direction(1, 4)
	near(x, 0, "slice 1 x")
	near(y, -1, "slice 1 y")
	x, y = Wheel.direction(2, 4)
	near(x, 1, "slice 2 x")
	near(y, 0, "slice 2 y")
	x, y = Wheel.direction(3, 4)
	near(x, 0, "slice 3 x")
	near(y, 1, "slice 3 y")
end)

test("a slice's own direction picks that slice, for every n", function()
	for n = 1, 12 do
		for i = 1, n do
			local x, y = Wheel.direction(i, n)
			eq(Wheel.index(0.3 * x, 0.3 * y, n, INNER, OUTER), i, string.format("n %d slice %d", n, i))
		end
	end
end)

test("the wedge reaches half a step either side of its centre", function()
	local n = 6
	local step = 2 * math.pi / n
	local function at(a: number): number?
		return Wheel.index(0.3 * math.sin(a), -0.3 * math.cos(a), n, INNER, OUTER)
	end
	eq(at(step / 2 - 0.01), 1, "just inside slice 1, clockwise")
	eq(at(step / 2 + 0.01), 2, "just inside slice 2")
	eq(at(-step / 2 + 0.01), 1, "just inside slice 1, anticlockwise")
	eq(at(-step / 2 - 0.01), n, "just inside the last slice")
end)

test("the hub, outside the wheel and an empty wheel pick nothing", function()
	eq(Wheel.index(0, -0.1, 8, INNER, OUTER), nil, "in the hub")
	eq(Wheel.index(0, -0.6, 8, INNER, OUTER), nil, "outside")
	eq(Wheel.index(0, -0.3, 0, INNER, OUTER), nil, "no slices")
	eq(Wheel.index(0, -INNER, 8, INNER, OUTER), 1, "on the hub's edge")
	eq(Wheel.index(0, -OUTER, 8, INNER, OUTER), 1, "on the wheel's edge")
end)

test("one slice takes the whole ring", function()
	eq(Wheel.index(0.3, 0, 1, INNER, OUTER), 1, "right")
	eq(Wheel.index(0, 0.3, 1, INNER, OUTER), 1, "down")
	eq(Wheel.index(-0.3, 0, 1, INNER, OUTER), 1, "left")
end)

test("slot is the position among the discs the player has", function()
	local order = { "Staff", "Emote", "Settings" }
	eq(Wheel.slot(order, "Emote", { Staff = true }), 2, "with the staff disc")
	eq(Wheel.slot(order, "Emote", { Staff = false }), 1, "without it")
	eq(Wheel.slot(order, "Emote", {}), 2, "a disc with no entry counts")
	eq(Wheel.slot(order, "Settings", { Staff = false }), 2, "the last disc, staff absent")
	eq(Wheel.slot(order, "Staff", { Staff = false }), 1, "first")
	eq(Wheel.slot(order, "Dance", {}), nil, "not listed")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
