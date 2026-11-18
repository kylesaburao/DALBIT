--!strict
-- Offline tests for the spot rules (ReplicatedStorage/DalbitFood/Spots.luau) and the hand's names (Hand.luau). Run from
-- the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/spots.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Hand = require("../Hand")
local Spots = require("../Spots")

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
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local K, I = Spots.KIND, Hand.ITEM

local function pt(x: number, z: number): Spots.Point
	return { x = x, z = z }
end

local function spot(
	id: string,
	kind: Spots.Kind,
	x: number,
	z: number,
	capacity: number,
	size: Spots.Point?
): Spots.Spot
	return { id = id, kind = kind, centre = pt(x, z), size = size or pt(1, 1), capacity = capacity }
end

local function same(a: Spots.Point, x: number, z: number, what: string)
	eq(a.x, x, what .. " x")
	eq(a.z, z, what .. " z")
end

test("accepts follows the kind's set", function()
	eq(Spots.accepts(K.Grill, I.Strip), true, "grill strip")
	eq(Spots.accepts(K.Plate, I.Strip), false, "plate raw strip")
	eq(Spots.accepts(K.Drink, I.Glass), true, "drink glass")
	eq(Spots.accepts(K.Ledge, I.Piece), false, "ledge piece")
	eq(Spots.accepts(K.Dip, I.Piece), false, "dip is not a landing")
	eq(Spots.accepts(K.Scrap, I.Stem), true, "scrap stem")
end)

test("room counts what stands on the spot", function()
	local s = spot("Drink_1", K.Drink, 0, 0, 1)
	eq(Spots.room(s, {}), 1, "empty")
	eq(Spots.room(s, { { spot = "Drink_1" } }), 0, "full")
	eq(Spots.room(s, { { spot = "Drink_2" }, { spot = nil } }), 1, "others don't count")
	eq(Spots.room(s, { { spot = "Drink_1" }, { spot = "Drink_1" } }), 0, "never below 0")
end)

test("a point spot lands at its centre, an area spot clamps", function()
	local p = spot("Plate_1", K.Plate, 2, 3, 6)
	same(Spots.landing(p, pt(9, 9)), 2, 3, "point")
	local g = spot("Grill", K.Grill, 0, 0, 8, pt(4, 2))
	same(Spots.landing(g, pt(1, 0.5)), 1, 0.5, "inside")
	same(Spots.landing(g, pt(9, -9)), 2, -1, "clamped")
	same(Spots.landing(g, nil), 0, 0, "no hand: centre")
end)

test("nearest picks an accepting spot with room, ties to the lower id", function()
	local spots = {
		spot("Drink_2", K.Drink, 1, 0, 1),
		spot("Drink_1", K.Drink, -1, 0, 1),
		spot("Plate_1", K.Plate, 0, 0, 6),
	}
	local at = pt(0, 0)
	local best = Spots.nearest(spots, at, I.Glass, {})
	eq(best and best.id, "Drink_1", "tie")
	best = Spots.nearest(spots, at, I.Glass, { { spot = "Drink_1" } })
	eq(best and best.id, "Drink_2", "full one skipped")
	eq(Spots.nearest(spots, at, I.Glass, { { spot = "Drink_1" }, { spot = "Drink_2" } }), nil, "all full")
	best = Spots.nearest(spots, at, I.Piece, {})
	eq(best and best.id, "Plate_1", "piece to the plate")
end)

test("hand names: utensils, drinks and refs", function()
	eq(Hand.utensilFor(I.Strip), Hand.UTENSIL.Chopsticks, "raw strip")
	eq(Hand.utensilFor(I.Piece), Hand.UTENSIL.Chopsticks, "cooked")
	eq(Hand.utensilFor(I.Spoonful), Hand.UTENSIL.Chopsticks, "stew")
	eq(Hand.utensilFor(I.Glass), Hand.UTENSIL.None, "glass")
	eq(Hand.utensilFor(I.Dish), Hand.UTENSIL.None, "a dish")
	eq(Hand.utensilFor(I.Card), Hand.UTENSIL.None, "a photocard")
	eq(Hand.isDrink(I.Bottle), true, "bottle stays in hand")
	eq(Hand.isDrink(I.Piece), false, "food goes back")
	local key, id = Hand.unref(Hand.ref("GrillTable_3_4", "17"))
	eq(key, "GrillTable_3_4", "key")
	eq(id, "17", "id")
	eq((Hand.unref("nokey")), nil, "not a ref")
	eq((Hand.unref("/x")), nil, "no key")
end)

test(
	"raise: a point landing stands on a plate's well and the scrap dish's floor, else on the Pivot (brief 37 T9)",
	function()
		local heights = { well = 0.07, scrap = 0.05 }
		eq(Spots.raise(Spots.KIND.Plate, heights), heights.well, "plate")
		eq(Spots.raise(Spots.KIND.Scrap, heights), heights.scrap, "scrap")
		eq(Spots.raise(Spots.KIND.Drink, heights), nil, "drink")
		eq(Spots.raise(Spots.KIND.Grill, heights), nil, "grill")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("spots: " .. table.concat(failed, ", "))
end
