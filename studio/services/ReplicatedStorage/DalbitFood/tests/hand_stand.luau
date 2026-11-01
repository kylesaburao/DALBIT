--!strict
-- Offline tests for the hand on foot (ReplicatedStorage/DalbitFood/HandStand.luau): the hover by the cursor's ray alone,
-- the spot under the ray's point when holding, the right click's put-back (the nearest free spot, else where it came
-- from; a bottle always where it came from), its Return after a refused place, the arm's reach on a click only, and
-- another diner's reach going spent. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hand_stand.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tuning below is
-- the tests' own (Kit.Food.Hand's shape, not its numbers).
local Hand = require("../Hand")
local Spots = require("../Spots")
local HandTarget = require("../HandTarget")
local HandStand = require("../HandStand")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local result = table.pack(pcall(fn))
	local ok, err = result[1], result[2]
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
local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local A, I, U, K = Hand.ACT, Hand.ITEM, Hand.UTENSIL, Spots.KIND
local T = { StandReachTime = 0.4, Delay = 0.15 }
local RADIUS = 1

local function pickable(id: string, kind: string?, x: number, z: number): HandTarget.Pickable
	return { key = "Hall_1", id = id, kind = kind, x = x, z = z, top = 0.5, radius = 1, ownPlate = false }
end

local function spot(id: string, kind: Spots.Kind, x: number, z: number, capacity: number?): Spots.Spot
	return { id = id, kind = kind, centre = { x = x, z = z }, size = { x = 1, z = 1 }, capacity = capacity or 1 }
end

-- ---------------------------------------------------------------- the spots listed: a usable table's, in reach
test("listed: only spots in reach at a table you may use (your group's, or Open) glow", function()
	local C = Spots.CLASS
	eq(HandStand.listed(C.Assigned, true, 3, 6), true, "your group's table, in reach")
	eq(HandStand.listed(C.Open, false, 3, 6), true, "an Open table, in reach")
	eq(HandStand.listed(C.Assigned, false, 3, 6), false, "another group's table")
	eq(HandStand.listed(nil, false, 3, 6), false, "an unmarked table counts as Assigned")
	eq(HandStand.listed(C.Assigned, true, 7, 6), false, "your table, beyond reach")
	eq(HandStand.listed(C.Open, false, nil, 6), false, "no distance")
end)

-- ---------------------------------------------------------------- the hover: the ray alone
test("target: empty-handed, exactly the pickable the ray hits", function()
	local cup = pickable("Cup_1", I.Glass, 0, 0)
	local pick, s, landing = HandStand.target(nil, cup, { x = 0, z = 0 }, {}, {}, RADIUS)
	eq(pick, cup, "the ray's pickable")
	eq(s, nil, "no spot")
	eq(landing, nil, "no landing")
end)

test("target: empty-handed with the ray on nothing pickable, nothing, whatever spot lies under its point", function()
	local spots = { spot("Drink_1", K.Drink, 0, 0) }
	local pick, s = HandStand.target(nil, nil, { x = 0, z = 0 }, spots, {}, RADIUS)
	eq(pick, nil, "no footprint or seat-table fallback")
	eq(s, nil, "no spot empty-handed")
end)

test("target: holding a bottle, a glass the ray hits pours; another item under the ray does not", function()
	local glass = pickable("Glass_1", I.Glass, 0, 0)
	eq((HandStand.target(I.Bottle, glass, nil, {}, {}, RADIUS)), glass, "the glass under the ray")
	local dish = pickable("Dish_1", I.Morsel, 0, 0)
	eq((HandStand.target(I.Bottle, dish, nil, {}, {}, RADIUS)), nil, "a dish is no pour")
	eq((HandStand.target(I.Piece, glass, nil, {}, {}, RADIUS)), nil, "food pours into nothing")
end)

test("target: holding, the listed spot that takes it nearest the ray's point, within the radius", function()
	local spots = { spot("Hall_1/Drink_1", K.Drink, 0, 0), spot("Hall_1/Plate_1", K.Plate, 3, 0) }
	local pick, s, landing = HandStand.target(I.Glass, nil, { x = 0.5, z = 0 }, spots, {}, RADIUS)
	eq(pick, nil, "no item")
	eq(s ~= nil and s.id, "Hall_1/Drink_1", "the drink spot")
	eq(landing ~= nil and landing.x, 0, "its centre")
	eq((select(2, HandStand.target(I.Glass, nil, { x = 2, z = 0 }, spots, {}, RADIUS))), nil, "beyond the radius")
	eq((select(2, HandStand.target(I.Glass, nil, nil, spots, {}, RADIUS))), nil, "the ray met nothing")
end)

test("target: a full spot does not glow under the ray", function()
	local spots = { spot("Hall_1/Drink_1", K.Drink, 0, 0, 1) }
	local standing = { { spot = "Hall_1/Drink_1" } }
	eq((select(2, HandStand.target(I.Glass, nil, { x = 0, z = 0 }, spots, standing, RADIUS))), nil)
end)

-- ---------------------------------------------------------------- the right click: nearest free spot, else origin
local KEY_OF = { ["Hall_1/Drink_1"] = "Hall_1", ["Grill_2/Drink_3"] = "Grill_2", ["Hall_1/Stand"] = "Hall_1" }
local ID_OF = { ["Hall_1/Drink_1"] = "Drink_1", ["Grill_2/Drink_3"] = "Drink_3", ["Hall_1/Stand"] = "Stand" }

test("putBack: the free spot nearest you that takes it, by its own key and id", function()
	local spots = { spot("Hall_1/Drink_1", K.Drink, 4, 0), spot("Grill_2/Drink_3", K.Drink, 1, 0) }
	local i = HandStand.putBack({ kind = I.Glass, utensil = U.None }, spots, {}, { x = 0, z = 0 }, KEY_OF, ID_OF)
	eq(i.act, A.Place, "a place")
	eq(i.key, "Grill_2", "the nearer table")
	eq(i.id, "Drink_3", "its own spot id")
	eq(i.at, nil, "a point spot has no landing")
end)

test("putBack: an area spot lands at your point clamped into it", function()
	local stand = spot("Hall_1/Stand", K.Stand, 0, 2)
	local i = HandStand.putBack({ kind = I.Glass, utensil = U.None }, { stand }, {}, { x = 0, z = 0 }, KEY_OF, ID_OF)
	eq(i.act, A.Place, "a place")
	local at = i.at
	eq(at ~= nil, true, "a landing")
	if at ~= nil then
		near(at.x, 0, "x")
		near(at.z, 1.5, "z: the area's near edge")
	end
end)

test("putBack: no free spot that takes it in reach goes back where it came from", function()
	local full = { spot("Hall_1/Drink_1", K.Drink, 1, 0) }
	local i = HandStand.putBack({ kind = I.Glass, utensil = U.None }, full, { { spot = "Hall_1/Drink_1" } }, {
		x = 0,
		z = 0,
	}, KEY_OF, ID_OF)
	eq(i.act, A.Return, "full: back to its spot")
	eq(
		HandStand.putBack({ kind = I.Piece, utensil = U.Chopsticks }, full, {}, { x = 0, z = 0 }, KEY_OF, ID_OF).act,
		A.Return,
		"no spot takes a piece"
	)
	eq(
		HandStand.putBack({ kind = I.Glass, utensil = U.None }, {}, {}, { x = 0, z = 0 }, KEY_OF, ID_OF).act,
		A.Return,
		"none in reach"
	)
	eq(
		HandStand.putBack({ kind = nil, utensil = U.Scissors }, full, {}, { x = 0, z = 0 }, KEY_OF, ID_OF).act,
		A.Return,
		"the scissors"
	)
	eq(
		HandStand.putBack({ kind = nil, utensil = U.Chopsticks }, full, {}, { x = 0, z = 0 }, KEY_OF, ID_OF).act,
		nil,
		"nothing held"
	)
end)

test("putBack: a bottle goes back where it came from, never onto a free drink spot", function()
	local free = { spot("Grill_2/Drink_3", K.Drink, 1, 0) }
	for _, kind in { I.Bottle, I.Water } do
		local i = HandStand.putBack({ kind = kind, utensil = U.None }, free, {}, { x = 0, z = 0 }, KEY_OF, ID_OF)
		eq(i.act, A.Return, kind .. ": back where it came from")
		eq(i.key, nil, kind .. ": no table key")
	end
	eq(
		HandStand.putBack({ kind = I.Glass, utensil = U.None }, free, {}, { x = 0, z = 0 }, KEY_OF, ID_OF).act,
		A.Place,
		"a glass still goes on the free drink spot"
	)
end)

-- ---------------------------------------------------------------- a refused put back goes back where it came from
test("retry: the server refusing the put back's place sends the held item back", function()
	local held = { kind = I.Glass, utensil = U.None }
	local i = HandStand.retry(7, 7, false, held)
	eq(i ~= nil and i.act, A.Return, "refused: Return")
	eq(HandStand.retry(7, 7, true, held), nil, "placed: nothing more")
	eq(HandStand.retry(7, 8, false, held), nil, "another act's answer")
	eq(HandStand.retry(nil, 7, false, held), nil, "no put back waiting")
	eq(HandStand.retry(7, "7", false, held), nil, "a seq that is no number")
	eq(HandStand.retry(7, 7, false, { kind = nil, utensil = U.Chopsticks }), nil, "nothing held any more")
end)

-- ---------------------------------------------------------------- the arm: reach on a click only
test("arm: walking empty-handed the arm is the walk's (weight 0) until a click", function()
	local w = HandStand.arm(false, HandStand.pulse(0, T))
	eq(w, 0, "no click: no IK")
end)

test("pulse: a click's reach goes out and comes back over StandReachTime", function()
	eq(HandStand.pulse(T.StandReachTime, T), 0, "the click's instant")
	near(HandStand.pulse(T.StandReachTime / 2, T), 1, "fully out halfway")
	eq(HandStand.pulse(0, T), 0, "back")
	eq(HandStand.pulse(-1, T), 0, "long done")
	local w, toward = HandStand.arm(false, HandStand.pulse(T.StandReachTime / 2, T))
	near(w, 1, "empty-handed the IK takes the arm for the reach")
	eq(toward, 1, "at the clicked point")
end)

test("arm: holding, the arm carries at the chest and the click reaches out from there", function()
	local w, toward = HandStand.arm(true, 0)
	eq(w, 1, "held: the IK has the arm")
	eq(toward, 0, "at the carry point")
	w, toward = HandStand.arm(true, HandStand.pulse(T.StandReachTime / 2, T))
	eq(w, 1, "still held")
	near(toward, 1, "out at the clicked point")
end)

test("otherPulse: another diner's reach follows its lean, and is spent once its last sample is stale", function()
	eq(HandStand.otherPulse(0.6, 0, T), 0.6, "fresh")
	eq(HandStand.otherPulse(0.6, T.StandReachTime + T.Delay + 0.01, T), 0, "the closing send was lost")
	eq(HandStand.otherPulse(2, 0, T), 1, "clamped")
end)

test("carrySide: the right of the chest, the left for LEFT-HANDED", function()
	eq(HandStand.carrySide(nil), 1)
	eq(HandStand.carrySide(false), 1)
	eq(HandStand.carrySide(true), -1)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hand_stand: " .. table.concat(failed, ", "))
end
