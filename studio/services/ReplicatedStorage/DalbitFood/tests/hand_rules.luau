--!strict
-- Offline tests for the hand's server rules (ReplicatedStorage/DalbitFood/HandRules.luau): access, the order of an act's
-- checks, what a pick lifts and the utensil it takes, a grill piece's held kind and a kind by its name (Hand.itemKind).
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hand_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Hand = require("../Hand")
local Spots = require("../Spots")
local HandRules = require("../HandRules")
local ToolIntent = require("../ToolIntent")
local ToolRules = require("../ToolRules")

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

local A, R, I, U, C, K = Hand.ACT, Hand.REASON, Hand.ITEM, Hand.UTENSIL, Spots.CLASS, Spots.KIND

-- the test's own names (not Kit's)
local CFG: HandRules.LiftCfg = {
	Piece = "Piece",
	Kind = {
		Glass = "Glass",
		Bottle = "Bottle",
		Meat = "Meat",
		Banchan = "Banchan",
		Stew = "Stew",
		Plate = "Plate",
		Side = "Side",
		Morsel = "Morsel",
		Rice = "Rice",
	},
	Recipe = { Basket = "Basket", LettuceLeaf = "Leaf", WaterBottle = "WaterBottle" },
}

local function facts(over: { [string]: any }?): HandRules.Facts
	local f: any = { alive = true, member = true, seatedHere = true, inReach = true }
	for k, v in over or {} do
		f[k] = v
	end
	return f
end

local function target(foodKind: string?, recipe: string?, item: string?): HandRules.Target
	return { foodKind = foodKind, recipe = recipe, item = item, frozenPiece = false, kimchi = false }
end

test("access: an Assigned table needs a member seated there; an Open one needs reach", function()
	eq(HandRules.access(C.Assigned, true, true, true), true)
	eq(select(2, HandRules.access(C.Assigned, false, true, true)), R.Member, "not a member")
	eq(select(2, HandRules.access(C.Assigned, true, false, false)), R.Reach, "a member standing")
	eq(HandRules.access(C.Open, false, false, true), true, "anyone in reach of an Open table")
	eq(select(2, HandRules.access(C.Open, true, true, false)), R.Reach, "out of reach")
end)

-- a shot mixed into a glass another diner holds out: the holder's own or a tablemate's (the same table key), never a
-- stranger's (answer 63, the user, 2026-11-16)
test("mayMixHeld: the holder and a tablemate may mix; a stranger is refused Member", function()
	eq(HandRules.mayMixHeld(true, "T1", "T1"), true, "the holder")
	eq(HandRules.mayMixHeld(true, nil, nil), true, "the holder, seated nowhere")
	eq(HandRules.mayMixHeld(false, "T1", "T1"), true, "a tablemate")
	local ok, why = HandRules.mayMixHeld(false, "T2", "T1")
	eq(ok, false, "a stranger at another table")
	eq(why, R.Member, "its reason")
	eq(select(2, HandRules.mayMixHeld(false, nil, "T1")), R.Member, "a stranger on foot")
	eq(select(2, HandRules.mayMixHeld(false, "T1", nil)), R.Member, "a holder seated nowhere")
	eq(select(2, HandRules.mayMixHeld(false, nil, nil)), R.Member, "both on foot")
end)

test("check: the table acts judge access when given a class; drinks go anywhere", function()
	eq(select(2, HandRules.check(A.Pick, facts({ class = C.Assigned, member = false }))), R.Member)
	eq(HandRules.check(A.Pick, facts({ class = nil, member = false })), true, "no class: judged before")
	eq(HandRules.check(A.Eat, facts({ class = C.Assigned, member = false, holding = I.Glass })), true)
	eq(HandRules.check(A.Toast, facts({ holding = I.Water, seatedHere = false, inReach = false })), true)
end)

test("check: one thing in hand: a pick with a hand full is Busy; place and eat need something held", function()
	eq(select(2, HandRules.check(A.Pick, facts({ holding = I.Piece }))), R.Busy)
	eq(select(2, HandRules.check(A.Place, facts({ spotKind = K.Plate, room = 1 }))), R.Gone)
	eq(select(2, HandRules.check(A.Eat, facts())), R.Gone)
	eq(HandRules.check(A.Toast, facts()), true, "a toast raises an empty hand")
	eq(select(2, HandRules.check(A.Return, facts())), R.Gone, "nothing to send back")
end)

test("check: a cut needs the seated SCISSORS out and an empty hand", function()
	eq(select(2, HandRules.check(A.Cut, facts())), R.Gone, "no scissors out")
	eq(select(2, HandRules.check(A.Cut, facts({ scissorsOut = false }))), R.Gone, "the scissors put away")
	eq(HandRules.check(A.Cut, facts({ scissorsOut = true })), true)
	eq(select(2, HandRules.check(A.Cut, facts({ scissorsOut = true, holding = I.Piece }))), R.Busy, "a full hand")
end)

test("check: a contested grab: the second diner's pick of a held piece is Missed; a gone one Gone", function()
	eq(select(2, HandRules.check(A.Pick, facts({ taken = true }))), R.Missed)
	eq(select(2, HandRules.check(A.Pick, facts({ gone = true }))), R.Gone)
end)

test("check: a pick off a shared dish with no portion left is Gone, plate or stew; one left still picks", function()
	eq(select(2, HandRules.check(A.Pick, facts({ portionsLeft = 0 }))), R.Gone, "an emptied plate or pot")
	eq(HandRules.check(A.Pick, facts({ portionsLeft = 1 })), true, "the last portion")
	eq(HandRules.check(A.Pick, facts({ portionsLeft = nil })), true, "no shared dish (a glass, a rice bowl)")
	local place = facts({ holding = I.Morsel, spotKind = K.Plate, room = 1, portionsLeft = 0 })
	eq(HandRules.check(A.Place, place), true, "only a Pick reads it")
end)

test(
	"check: a platter strip's pick with no grill room for a whole strip is Spot; with room, or no room fact, it picks",
	function()
		eq(select(2, HandRules.check(A.Pick, facts({ room = 0 }))), R.Spot, "the grill can't take a whole strip")
		eq(HandRules.check(A.Pick, facts({ room = 1 })), true, "room for it")
		eq(HandRules.check(A.Pick, facts({ room = nil })), true, "any other lift needs no grill room")
		eq(select(2, HandRules.check(A.Pick, facts({ room = 0, gone = true }))), R.Gone, "gone is judged first")
		eq(select(2, HandRules.check(A.Pick, facts({ room = 0, holding = I.Piece }))), R.Busy, "a full hand first")
	end
)

test("check: the wrong spot or a full one is the soft tick (Spot)", function()
	eq(select(2, HandRules.check(A.Place, facts({ holding = I.Glass, spotKind = K.Plate, room = 3 }))), R.Spot)
	eq(select(2, HandRules.check(A.Place, facts({ holding = I.Glass, spotKind = K.Drink, room = 0 }))), R.Spot)
	eq(select(2, HandRules.check(A.Place, facts({ holding = I.Glass }))), R.Spot, "no spot")
	eq(HandRules.check(A.Place, facts({ holding = I.Glass, spotKind = K.Drink, room = 1 })), true)
	eq(HandRules.check(A.Place, facts({ holding = I.Strip, spotKind = K.Grill, room = 1 })), true, "raw on the grill")
	eq(select(2, HandRules.check(A.Place, facts({ holding = I.Strip, spotKind = K.Plate, room = 6 }))), R.Spot)
end)

test("check: a dead diner does nothing", function()
	eq(select(2, HandRules.check(A.Pick, facts({ alive = false }))), R.Gone)
end)

test("lift: whole only for drinks, the rice bowl, a taken piece and a leaf on a plate", function()
	local function whole(t: HandRules.Target): boolean
		local l = HandRules.lift(t, CFG)
		return l ~= nil and l.whole
	end
	eq(whole(target("Glass", "SojuGlass")), true)
	eq(whole(target("Bottle", "SojuBottle")), true)
	eq(whole(target("Rice")), true)
	eq(whole(target(nil, "Leaf")), true)
	eq(whole({ foodKind = "Piece", frozenPiece = true, kimchi = false }), true)
	eq(whole(target("Banchan")), false, "a banchan dish stays")
	eq(whole(target("Stew")), false, "the stew pot stays")
	eq(whole(target("Meat")), false, "the platter stays")
	eq(whole(target("Morsel", "Morsel")), true, "a morsel laid on a plate")
end)

test("lift: a morsel laid on a plate is carried whole on chopsticks; nothing else is carried", function()
	local l = HandRules.lift(target("Morsel", "Morsel"), CFG) :: HandRules.Lift
	eq(l.kind, I.Morsel)
	eq(l.whole, true)
	eq(l.carried, true)
	eq(l.utensil, U.Chopsticks)
	eq((HandRules.lift(target("Banchan"), CFG) :: HandRules.Lift).carried, false, "a morsel off a dish")
	eq((HandRules.lift(target("Glass", "SojuGlass"), CFG) :: HandRules.Lift).carried, false, "a glass is held itself")
end)

test("lift: a wrap or a side the hand laid is carried as itself; a laid morsel as a morsel", function()
	for _, kind in { I.Wrap, I.Side, I.Morsel } do
		local t = target("Morsel", kind)
		t.laid = kind
		local l = HandRules.lift(t, CFG) :: HandRules.Lift
		eq(l.kind, kind, kind .. " keeps its kind")
		eq(l.whole and l.carried, true, kind .. " is carried whole")
		eq(l.utensil, U.Chopsticks)
	end
	local t = target("Morsel", "Morsel")
	t.laid = I.Glass
	eq((HandRules.lift(t, CFG) :: HandRules.Lift).kind, I.Morsel, "any other laid kind lifts as a morsel")
end)

test("lift: chopsticks do it all (brief 74 item 35): meat, banchan, stew, a plate dish; the glass itself", function()
	local function lift(t: HandRules.Target): (string?, string?)
		local l = HandRules.lift(t, CFG) :: HandRules.Lift
		return l.kind, l.utensil
	end
	local k, u = lift(target("Meat"))
	eq(k, I.Strip)
	eq(u, U.Chopsticks, "raw meat")
	k, u = lift(target("Banchan"))
	eq(k, I.Morsel)
	eq(u, U.Chopsticks, "banchan")
	k, u = lift(target("Stew"))
	eq(k, I.Spoonful)
	eq(u, U.Chopsticks, "stew")
	k, u = lift(target("Plate", "Plate", "Bingsu"))
	eq(k, I.Morsel, "a plate dish lifts a morsel")
	eq(u, U.Chopsticks, "bingsu")
	k, u = lift(target("Plate", "Plate", "Japchae"))
	eq(u, U.Chopsticks, "noodles")
	k, u = lift(target("Glass"))
	eq(u, U.None, "the glass itself")
	k, u = lift(target("Bottle", "WaterBottle"))
	eq(k, I.Water)
	eq(HandRules.lift(target(nil, "ToolRest"), CFG), nil, "the tool rest is decor")
	eq(HandRules.lift(target(nil, "Utensils"), CFG), nil, "not pickable")
end)

test("lift: a kimchi morsel and a garlic dish's slice are grill sides", function()
	local kimchi: HandRules.Target = { foodKind = "Banchan", frozenPiece = false, kimchi = true }
	eq((HandRules.lift(kimchi, CFG) :: HandRules.Lift).kind, I.Side)
	eq((HandRules.lift(target("Side", "GarlicDish"), CFG) :: HandRules.Lift).kind, I.Side)
end)

-- catches a piece not yet done leaving the grill as anything but a Strip, or a done one held as a Strip
test("grillLift: sides, pieces not yet done back to the grill, done pieces (cut or not) to eat", function()
	eq(HandRules.grillLift({ side = true, done = false }), I.Side)
	eq(HandRules.grillLift({ side = false, done = false }), I.Strip, "a raw or cooking piece or strip")
	eq(HandRules.grillLift({ side = false, done = true }), I.Piece, "a done piece or uncut strip")
	eq(Hand.utensilFor(I.Strip :: Hand.ItemKind), U.Chopsticks)
end)

-- the user's Play case (brief 74 items 33, 34): a done uncut strip was held as a Strip that only the grill took. It
-- catches cutting blocking eating: a done strip lifts as an eatable Piece, a hotbar Tool the plate takes and a click
-- off the spots bites, while one not yet done goes back only to the grill
test("a done strip, cut or not, is eaten: a hotbar Tool, the plate takes it, a click off the spots bites", function()
	local kind = HandRules.grillLift({ side = false, done = true })
	eq(kind, I.Piece)
	eq(ToolRules.isTool(kind), true, "a hotbar Tool")
	eq(Spots.ACCEPTS[K.Plate][kind], true, "the plate takes it")
	local off = ToolIntent.press(
		{ tool = { kind = kind, empty = false, fullShot = false }, bottle = false, busy = false },
		ToolIntent.emptyHit(),
		ToolIntent.INPUT.Click
	)
	eq(off.intent, ToolIntent.INTENT.Use, "a click off every spot bites")
	local raw = HandRules.grillLift({ side = false, done = false })
	for spotKind, accepted in Spots.ACCEPTS do
		eq(accepted[raw] == true, spotKind == K.Grill, "Spots.ACCEPTS[" .. spotKind .. "] takes a piece not yet done")
	end
	eq(ToolRules.isTool(raw), false, "one not yet done is no hotbar Tool")
end)

-- the user's Play case (brief 74 items 33, 34): a done uncut strip was held as a Strip that only the grill took. It
-- catches cutting blocking eating: a done strip lifts as an eatable Piece, a hotbar Tool the plate takes and a click
-- off the spots bites, while one not yet done goes back only to the grill
test("a done strip, cut or not, is eaten: a hotbar Tool, the plate takes it, a click off the spots bites", function()
	local kind = HandRules.grillLift({ side = false, done = true })
	eq(kind, I.Piece)
	eq(ToolRules.isTool(kind), true, "a hotbar Tool")
	eq(Spots.ACCEPTS[K.Plate][kind], true, "the plate takes it")
	local off = ToolIntent.press(
		{ tool = { kind = kind, empty = false, fullShot = false }, bottle = false, busy = false },
		ToolIntent.emptyHit(),
		ToolIntent.INPUT.Click
	)
	eq(off.intent, ToolIntent.INTENT.Use, "a click off every spot bites")
	local raw = HandRules.grillLift({ side = false, done = false })
	for spotKind, accepted in Spots.ACCEPTS do
		eq(accepted[raw] == true, spotKind == K.Grill, "Spots.ACCEPTS[" .. spotKind .. "] takes a piece not yet done")
	end
	eq(ToolRules.isTool(raw), false, "one not yet done is no hotbar Tool")
end)

test("itemKind: a Hand.ITEM kind by its name, nil for any other string", function()
	for name, kind in I do
		eq(Hand.itemKind(name), kind, name)
	end
	eq(Hand.itemKind(I.Glass .. Hand.SEP), nil, "not a kind")
end)

-- ---------------------------------------------------------------- the table the hand is on, per serving path
-- The hand is the one way to pick (Interact.click picks nothing), so every place food is served has to turn it on: the
-- table you sit at, whatever lies or is written there.
test("presence: a grill table you sit at is the hand's table", function()
	local on, key = HandRules.presence("GrillTable_3", 0, false)
	eq(on, true, "on")
	eq(key, "GrillTable_3", "key")
end)

test(
	"presence: a tablet place you sit at with no spots (a bar stool, an ECLIPSE or UMBRA seat, the cart, the jeongja)",
	function()
		-- a tablet place has no setting, so no spot is ever written there; its seat alone turns the hand on
		for _, key in { "GlassBar_1", "Eclipse_1", "Umbra_1", "Cart_1", "Jeongja_1" } do
			local on, at = HandRules.presence(key, 0, false)
			eq(on, true, key)
			eq(at, key, key)
		end
	end
)

test("presence: a seat group with no tablet (the bar lounge, the loungers, the hall lounge)", function()
	for _, key in { "GlassBar_Lounge", "Cart_Garden", "Cart_Lounge" } do
		local on, at = HandRules.presence(key, 0, false)
		eq(on, true, key)
		eq(at, key, key)
	end
end)

-- On foot (the user, 2026-11-01): the hand is on with an item you may pick in reach, or while you hold something; off
-- with nothing in reach and an empty hand. No key: the standing hand reads every table in reach.
test("standingOn: an item in reach turns it on; holding keeps it on; neither is off", function()
	eq(HandRules.standingOn(1, false), true, "one item in reach")
	eq(HandRules.standingOn(3, false), true, "several")
	eq(HandRules.standingOn(0, true), true, "nothing in reach, holding")
	eq(HandRules.standingOn(0, false), false, "nothing in reach, empty hand")
end)

test("standingReach: on at reach, staying on out to reach and the off margin (no flicker at the edge)", function()
	eq(HandRules.standingReach(false, 6, 1), 6, "off: turns on within reach")
	eq(HandRules.standingReach(true, 6, 1), 7, "on: stays on a margin past it")
	-- an item 6.5 away: an off hand stays off, an on hand stays on
	eq(HandRules.reaches(6.5, HandRules.standingReach(false, 6, 1)), false, "off stays off")
	eq(HandRules.reaches(6.5, HandRules.standingReach(true, 6, 1)), true, "on stays on")
end)

test("presence: on foot the hand has no key, on or off by standingOn; a seat beats it", function()
	local on, key = HandRules.presence(nil, 2, false)
	eq(on, true, "items in reach")
	eq(key, nil, "no key on foot")
	on, key = HandRules.presence(nil, 0, true)
	eq(on, true, "walking off with a held item")
	eq(key, nil, "still no key")
	on, key = HandRules.presence(nil, 0, false)
	eq(on, false, "nothing in reach, empty hand")
	eq(key, nil, "nowhere")
	on, key = HandRules.presence("Umbra_1", 0, false)
	eq(on, true, "seated with nothing in reach")
	eq(key, "Umbra_1", "the seat's table")
end)

test("presence then access: a seated diner at a spotless tablet place may pick there", function()
	local _, key = HandRules.presence("Eclipse_1", 0, false)
	eq(key, "Eclipse_1", "the hand's table")
	-- Tables.isMember is true for a diner seated on one of its seats, and seatedHere is the seat's key == key
	eq(HandRules.access(C.Assigned, true, true, false), true, "an Assigned place's seated diner")
	eq(HandRules.check(A.Pick, facts({ class = C.Assigned, member = true, seatedHere = true })), true, "the pick")
end)

test("mayUse: standing, you may place at an Open table or your group's; another group's is Member", function()
	eq(HandRules.mayUse(C.Open, false), true, "an Open table")
	eq(HandRules.mayUse(C.Assigned, true), true, "your group's table")
	local ok, why = HandRules.mayUse(C.Assigned, false)
	eq(ok, false, "another group's table")
	eq(why, R.Member, "its reason")
	eq((HandRules.mayUse(nil, false)), false, "an unmarked table counts as Assigned")
end)

test("extentNear: a table top near enough to hold a point in reach; one wholly beyond it is skipped", function()
	-- a 4 by 4 top: its half diagonal is about 2.83
	eq(HandRules.extentNear(0, 0, 4, 4, 6), true, "standing over it")
	eq(HandRules.extentNear(8, 0, 4, 4, 6), true, "its corner within reach")
	eq(HandRules.extentNear(9, 0, 4, 4, 6), false, "the whole top beyond reach")
	eq(HandRules.extentNear(5, 5, 0, 0, 6), false, "a point top beyond reach")
end)

test("reaches: a pick within reach of the diner; beyond it, or with no distance, out of reach", function()
	eq(HandRules.reaches(2, 10), true, "your own booth")
	eq(HandRules.reaches(10, 10), true, "at the edge")
	eq(HandRules.reaches(15, 10), false, "another booth under the same zone key")
	eq(HandRules.reaches(nil, 10), false, "no root or no place")
end)

-- ---------------------------------------------------------------- what a diner may pick (the user, 2026-11-01)
-- "you can pick up everything EXCEPT for items not part of your table group": an item's group is the table key it
-- lies at; a diner's are the tables Tables.isMember says (an Open table: everyone's; an Assigned one: the place you
-- hold or the seat you sit on). The server feeds mayPick Tables.isMember; the client its HandKey and its Dine key.
test("mayPick: your own grill table's items", function()
	eq(HandRules.mayPick("GrillTable_3", C.Assigned, true), true)
end)

test("mayPick: your own tablet place or seat group (a bar stool, ECLIPSE, the cart, a lounger, the jeongja)", function()
	for _, key in { "GlassBar_1", "Eclipse_1", "Umbra_1", "Cart_1", "Cart_Lounge", "GlassBar_Lounge", "Jeongja_1" } do
		eq(HandRules.mayPick(key, C.Assigned, true), true, key)
	end
end)

test("mayPick: an Open table's items, member or not", function()
	eq(HandRules.mayPick("Hall_2", C.Open, false), true, "anyone's")
	eq(HandRules.mayPick("Hall_2", C.Open, true), true)
end)

test("mayPick: another party's table is not yours: refused as Member", function()
	local ok, why = HandRules.mayPick("GrillTable_4", C.Assigned, false)
	eq(ok, false, "another party's grill table")
	eq(why, R.Member, "not your table group")
	eq((HandRules.mayPick("Umbra_1", C.Assigned, false)), false, "another group's tablet place")
	eq((HandRules.mayPick("Mystery_1", nil, false)), false, "a table of no known class counts as Assigned")
end)

test("mayPick: an item in no table group is anyone's", function()
	eq(HandRules.mayPick(nil, nil, false), true)
end)

test("mayPick then reaches: a zone key's other booth is yours by group but out of reach", function()
	eq(HandRules.mayPick("Eclipse_1", C.Assigned, true), true, "your group")
	eq(HandRules.reaches(15, 10), false, "the other booth")
end)

test("holdsFood: the hand's own kinds; not a photocard, a foreign kind or nothing", function()
	local own: { string } = {
		I.Strip,
		I.Piece,
		I.Side,
		I.Morsel,
		I.Spoonful,
		I.Wrap,
		I.Leaf,
		I.Stem,
		I.Rice,
		I.Glass,
		I.Cup,
		I.Bottle,
		I.Water,
		I.Dish,
	}
	for _, kind in own do
		eq(HandRules.holdsFood(kind), true, kind)
	end
	eq(HandRules.holdsFood(I.Card), false, "a photocard")
	eq(HandRules.holdsFood("Umbrella"), false, "a foreign kind")
	eq(HandRules.holdsFood(nil), false, "nothing")
end)

-- the hand client's pickable under a ray's hit (HandScene.pickableOf): the hit's ancestors, nearest first, each looked
-- up in the scene's read pickables, else through the near meat model's slab (TableDetail.live.slabOf)
test("pickableOf: a grill piece's near meat model finds the piece through its slab", function()
	local piece = { id = "Piece_7" }
	local at = { slab = piece }
	local slabOf = { meat = "slab" }
	local function viaSlab(node: string): string?
		return slabOf[node]
	end
	eq(HandRules.pickableOf({ "meatPart", "meat", "detailFolder" }, at, viaSlab), piece, "the meat's part")
	eq(HandRules.pickableOf({ "slab", "grill" }, at, viaSlab), piece, "the slab itself")
	eq(HandRules.pickableOf({ "tableTop", "booth" }, at, viaSlab), nil, "a part of no pickable")
	local entry = { id = "Glass_1" }
	at.glassModel = entry
	eq(HandRules.pickableOf({ "rim", "glassModel" }, at, viaSlab), entry, "an entry's model, by its nearest ancestor")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hand_rules: " .. table.concat(failed, ", "))
end
