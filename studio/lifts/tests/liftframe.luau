--!strict
-- Offline tests for a lift bank's frame (LiftFrame, brief 64 item 30.3): the identity frame returns each point's own
-- numbers; a quarter turn takes plan x to plan y (counter-clockwise seen from above); a turned point is the pivot plus
-- the offset turned (GUST's and SKY GATE's tower turns, the expected numbers worked here from cos and sin); toLocal
-- undoes toWorld; the yaw adds the turn; and the turn and pivot a frame needs. The values are the tests' own.
-- Run from the repo root:
--     luau studio/lifts/tests/liftframe.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LiftFrame = require("../LiftFrame")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	-- a value back, so pcall gives the error in err when fn fails
	local ok, err = pcall(function(): unknown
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

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the tower turns the frames are made for (plan degrees) and a pivot off the plan's origin
local GUST, SKY_GATE, SKY_GATE_LEG = 29.072, -209.037, -29.037
local PIVOT = { x = 1460.116, y = 231.491 }
local POINTS = { { 1475.5, 220.25 }, { 1460.116, 231.491 }, { -12, 3000 } }

test("one conversion per plate per scan across cars and turns", function()
	local reads = 0
	local function read(plate: { x: number }, z: number): (number, number, number)
		reads += 1
		return plate.x, 0, z
	end
	local plate = { x = 1 }
	local turned = LiftFrame.new(90, { x = 0, y = 0 })
	local samples: LiftFrame.Samples<{ x: number }> = {}
	local first, z = LiftFrame.sample(samples, plate, turned, 3, read)
	near(first[2], -1, "turned")
	eq(z, 3, "level")
	eq(LiftFrame.sample(samples, plate, turned, 3, read), first, "shared turn")
	local site = LiftFrame.sample(samples, plate, LiftFrame.IDENTITY, 3, read)
	eq(site[1], 1, "site")
	eq(reads, 1, "shared plate")
	LiftFrame.sample(samples, { x = 2 }, turned, 3, read)
	eq(reads, 2, "rebuilt plate")
	LiftFrame.sample({}, plate, turned, 4, read)
	eq(reads, 3, "new scan")
end)

test("the identity frame returns each point's own numbers, in a new point", function()
	local p = { 1475.123456789, -220.987654321 }
	local w = LiftFrame.toWorld(LiftFrame.IDENTITY, p)
	eq(w[1], p[1], "x")
	eq(w[2], p[2], "y")
	eq(w ~= p, true, "a new point")
	local l = LiftFrame.toLocal(LiftFrame.IDENTITY, p)
	eq(l[1], p[1], "local x")
	eq(l[2], p[2], "local y")
	eq(LiftFrame.isIdentity(LiftFrame.IDENTITY), true, "identity")
	eq(LiftFrame.isIdentity(LiftFrame.new(0, PIVOT)), true, "a zero turn is the identity")
	eq(LiftFrame.isIdentity(LiftFrame.new(GUST, PIVOT)), false, "a turn is not")
end)

test("a quarter turn takes plan x to plan y about the pivot: counter-clockwise seen from above", function()
	local f = LiftFrame.new(90, { x = 10, y = 20 })
	local east = LiftFrame.toWorld(f, { 11, 20 }) -- one east of the pivot
	near(east[1], 10, "east turns north: x")
	near(east[2], 21, "east turns north: y")
	local north = LiftFrame.toWorld(f, { 10, 21 })
	near(north[1], 9, "north turns west: x")
	near(north[2], 20, "north turns west: y")
end)

test("a turned point is the pivot plus its offset turned (GUST, SKY GATE and its leg)", function()
	for _, turn in { GUST, SKY_GATE, SKY_GATE_LEG } do
		local f = LiftFrame.new(turn, PIVOT)
		local c, s = math.cos(turn * math.pi / 180), math.sin(turn * math.pi / 180)
		for _, p in POINTS do
			local dx, dy = p[1] - PIVOT.x, p[2] - PIVOT.y
			local w = LiftFrame.toWorld(f, p)
			near(w[1], PIVOT.x + dx * c - dy * s, turn .. ": x")
			near(w[2], PIVOT.y + dx * s + dy * c, turn .. ": y")
		end
	end
end)

test("toLocal undoes toWorld, and toWorld undoes toLocal", function()
	for _, turn in { GUST, SKY_GATE, SKY_GATE_LEG } do
		local f = LiftFrame.new(turn, PIVOT)
		for _, p in POINTS do
			local back = LiftFrame.toLocal(f, LiftFrame.toWorld(f, p))
			near(back[1], p[1], turn .. ": round trip x")
			near(back[2], p[2], turn .. ": round trip y")
			local again = LiftFrame.toWorld(f, LiftFrame.toLocal(f, p))
			near(again[1], p[1], turn .. ": reverse trip x")
			near(again[2], p[2], turn .. ": reverse trip y")
		end
	end
end)

test("a local yaw's world yaw adds the turn", function()
	local f = LiftFrame.new(GUST, PIVOT)
	eq(LiftFrame.yaw(f, 0), GUST, "the frame's own yaw")
	eq(LiftFrame.yaw(f, 90), 90 + GUST, "a quarter turn in the frame")
	eq(LiftFrame.yaw(LiftFrame.IDENTITY, 45), 45, "the identity's")
end)

test("new copies the pivot", function()
	local pivot = { x = 1, y = 2 }
	local f = LiftFrame.new(GUST, pivot)
	pivot.x = 99
	eq(f.pivot.x, 1, "the frame keeps its own pivot")
end)

test("a frame needs a number turn and a plan point pivot", function()
	local NO_TURN, NO_PIVOT = "turn is not a number", "pivot is not a plan point { x, y }"
	eq(LiftFrame.problem(GUST, PIVOT), nil, "a turn and a pivot")
	eq(LiftFrame.problem(SKY_GATE, { x = -3.5, y = 0.25 }), nil, "a negative turn, a fractional pivot")
	eq(LiftFrame.problem(nil, PIVOT), NO_TURN, "no turn")
	eq(LiftFrame.problem(0 / 0, PIVOT), NO_TURN, "a turn that is not a number")
	eq(LiftFrame.problem(GUST, nil), NO_PIVOT, "no pivot")
	eq(LiftFrame.problem(GUST, { 1, 2 }), NO_PIVOT, "a pivot without x and y")
	eq(LiftFrame.problem(GUST, { x = 1, y = "2" }), NO_PIVOT, "a pivot's y not a number")
end)

print(string.format("liftframe: %d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("liftframe: " .. table.concat(failed, "; "))
end
