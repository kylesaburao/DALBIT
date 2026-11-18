--!strict
-- Offline tests for the food and drink tools' click intent (ReplicatedStorage/DalbitFood/ToolIntent.luau): a bite or
-- sip anywhere off your table, put back on your table, somaek, the wrap fold, the grill, the scrap dish, the drop, the
-- pour into a held-out glass, one thing in hand with the water bottle and the soju and beer bottle tools' swig, pour and
-- put back (brief 37 answers 2, 11, 13, 17, 18, 25, 27, 55, 61, 63, 70 to 73, 93, 99, 140, 143, 147 to 152), the dip and
-- the hot piece's hold (brief 74).
-- Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/tool_intent.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Hand = require("../Hand")
local Spots = require("../Spots")
local ToolIntent = require("../ToolIntent")
local ToolNames = require("../ToolNames")

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local err = ""
	local ok = xpcall(fn, function(e: any)
		err = tostring(e)
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. err)
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local N, W, IN = ToolIntent.INTENT, ToolIntent.WHY, ToolIntent.INPUT
local I, K = Hand.ITEM, Spots.KIND
local KEY = "T1"

local function spot(id: string, kind: Spots.Kind, x: number, z: number, capacity: number): Spots.Spot
	return { id = id, kind = kind, centre = { x = x, z = z }, size = { x = 1, z = 1 }, capacity = capacity }
end

-- one table: a plate at x 0, a drink spot at x 2, the grill at x 4 (an area spot), the scrap dish at x 6
local PLATE = spot("plate", K.Plate, 0, 0, 2)
local DRINK = spot("drink", K.Drink, 2, 0, 1)
local GRILL = spot("grill", K.Grill, 4, 0, 4)
local SCRAP = spot("scrap", K.Scrap, 6, 0, 12)
local SPOTS = { PLATE, DRINK, GRILL, SCRAP }

local function tool(kind: string): ToolIntent.Tool
	return { kind = kind, empty = false, fullShot = false }
end
local function held(t: ToolIntent.Tool?): ToolIntent.Held
	return { tool = t, bottle = false, busy = false }
end
-- the steel water bottle in the hand (the hand-held pourer)
local BOTTLE: ToolIntent.Held = { bottle = true, busy = false }

-- a hit on your own table at (x, z), over `over` when given
local function own(x: number, z: number, over: Spots.Spot?): ToolIntent.Hit
	local h = ToolIntent.emptyHit()
	h.ownTable, h.key, h.spots, h.at, h.spot = true, KEY, SPOTS, { x = x, z = z }, over
	return h
end

local PIECE, GLASS = tool(I.Piece), tool(I.Glass)
local SHOT: ToolIntent.Tool = { kind = I.Glass, empty = false, fullShot = true }
local EMPTY_CUP: ToolIntent.Tool = { kind = I.Cup, empty = true, fullShot = false }

test("a click anywhere off your table, on nothing included, takes a bite or sip (answers 2, 17)", function()
	eq(ToolIntent.press(held(PIECE), ToolIntent.emptyHit(), IN.Click).intent, N.Use, "nothing")
	local other = ToolIntent.emptyHit()
	other.key, other.spots, other.spot, other.at = "T2", SPOTS, PLATE, { x = 0, z = 0 }
	eq(ToolIntent.press(held(PIECE), other, IN.Click).intent, N.Use, "another table's plate")
	eq(ToolIntent.press(held(GLASS), other, IN.Click).intent, N.Use, "a glass on another table")
end)

test("a tap and the gamepad trigger are a click (answers 27, 58)", function()
	local function asClick(input: ToolIntent.Input, name: string)
		eq(ToolIntent.press(held(PIECE), ToolIntent.emptyHit(), input).intent, N.Use, name .. " off the table")
		local i = ToolIntent.press(held(PIECE), own(0, 0, PLATE), input)
		eq(i.intent, N.PutBack, name .. " on your table")
		eq(i.spot, PLATE, name .. "'s spot")
	end
	asClick(IN.Tap, "a tap")
	asClick(IN.Gamepad, "the trigger")
end)

test("a click during a bite or sip is ignored (answer 25)", function()
	local h = held(PIECE)
	h.busy = true
	local i = ToolIntent.press(h, ToolIntent.emptyHit(), IN.Click)
	eq(i.intent, N.None)
	eq(i.why, W.Busy)
end)

test("an empty glass or cup has nothing to sip, and still goes back on your table (answer 23)", function()
	local i = ToolIntent.press(held(EMPTY_CUP), ToolIntent.emptyHit(), IN.Click)
	eq(i.intent, N.None)
	eq(i.why, W.Empty)
	local back = ToolIntent.press(held(EMPTY_CUP), own(2, 0, DRINK), IN.Click)
	eq(back.intent, N.PutBack)
	eq(back.spot, DRINK)
	local top = ToolIntent.press(held(EMPTY_CUP), own(1, 0, nil), IN.Click)
	eq(top.intent, N.None, "an empty cup over the bare top")
	eq(top.why, W.Empty)
end)

test("Backspace drops the tool out anywhere, even mid-bite (answer 11)", function()
	eq(ToolIntent.press(held(PIECE), ToolIntent.emptyHit(), IN.Backspace).intent, N.Drop, "off the table")
	eq(ToolIntent.press(held(GLASS), own(2, 0, DRINK), IN.Backspace).intent, N.Drop, "on your table")
	local h = held(PIECE)
	h.busy = true
	eq(ToolIntent.press(h, ToolIntent.emptyHit(), IN.Backspace).intent, N.Drop, "mid-bite")
	local i = ToolIntent.press(held(nil), ToolIntent.emptyHit(), IN.Backspace)
	eq(i.intent, N.None, "nothing out")
	eq(i.why, W.Nothing)
end)

test("on your table: the spot under the cursor when it takes the tool and has room (answers 18, 73, 99)", function()
	local i = ToolIntent.press(held(PIECE), own(0.2, 0.1, PLATE), IN.Click)
	eq(i.intent, N.PutBack)
	eq(i.key, KEY)
	eq(i.spot, PLATE)
	eq(i.at, PLATE.centre, "a point spot lands at its centre")
	local g = ToolIntent.press(held(GLASS), own(2, 0, DRINK), IN.Click)
	eq(g.spot, DRINK, "a glass on the drink spot")
end)

test("on your table, off every spot: a bite or sip (answers 17, 140)", function()
	local top = ToolIntent.press(held(PIECE), own(1, 0, nil), IN.Click)
	eq(top.intent, N.Use, "a piece over the bare top")
	eq(ToolIntent.press(held(GLASS), own(1, 0, nil), IN.Click).intent, N.Use, "a glass over the bare top")
	local lounge = ToolIntent.emptyHit()
	lounge.ownTable, lounge.key, lounge.at = true, KEY, { x = 0, z = 0 }
	eq(ToolIntent.press(held(GLASS), lounge, IN.Click).intent, N.Use, "a tablet place's top with no spots")
end)

test("on your table: a full spot does nothing, with no tick and no nearest spot (answers 138, 140)", function()
	local h = own(2, 0, DRINK)
	h.standing = { { spot = DRINK.id } }
	local full = ToolIntent.press(held(GLASS), h, IN.Click)
	eq(full.intent, N.None)
	eq(full.why, W.Full)
	local plate = own(0, 0, PLATE)
	plate.standing = { { spot = PLATE.id }, { spot = PLATE.id } }
	local p = ToolIntent.press(held(PIECE), plate, IN.Click)
	eq(p.intent, N.None, "a piece over the full plate")
	eq(p.why, W.Full)
end)

test("on your table: a free spot that can't take the tool does nothing (answer 143)", function()
	local i = ToolIntent.press(held(GLASS), own(0, 0, PLATE), IN.Click)
	eq(i.intent, N.None, "a glass over the plate")
	eq(i.why, W.Full)
	local g = ToolIntent.press(held(GLASS), own(4, 0, GRILL), IN.Click)
	eq(g.intent, N.None, "a glass over the grill")
	eq(g.why, W.Full)
	local sc = ToolIntent.press(held(GLASS), own(6, 0, SCRAP), IN.Click)
	eq(sc.intent, N.None, "a glass over the scrap dish")
	eq(sc.why, W.Full)
	local side = ToolIntent.press(held(tool(I.Side)), own(4, 0, GRILL), IN.Click)
	eq(side.intent, N.None, "a side over the grill")
	eq(side.why, W.Full)
end)

test("the landing is only the spot under the cursor that takes the kind (answer 73)", function()
	local s, at = ToolIntent.landing(I.Piece, {}, PLATE, { x = 0.2, z = 0 })
	eq(s, PLATE)
	eq(at, PLATE.centre)
	eq((ToolIntent.landing(I.Glass, {}, PLATE, { x = 0, z = 0 })), nil, "a plate takes no glass")
	eq((ToolIntent.landing(I.Piece, {}, nil, { x = 1, z = 0 })), nil, "no spot under the cursor")
	eq((ToolIntent.landing(I.Piece, {}, GRILL, { x = 4, z = 0 })), nil, "a put back never lands on the grill")
	eq((ToolIntent.landing(I.Piece, {}, SCRAP, { x = 6, z = 0 })), nil, "nor on the scrap dish")
end)

test("the landing is the glow's ghost: an area spot clamps the cursor (answer 73)", function()
	local stand = spot("stand", K.Stand, 0, 0, 8)
	local s, at = ToolIntent.landing(I.Glass, {}, stand, { x = 3, z = 0.2 })
	eq(s, stand)
	assert(at ~= nil, "a landing point")
	eq(at.x, 0.5, "clamped into the stand")
	eq(at.z, 0.2)
end)

test("a full soju shot on a beer glass mixes somaek, on your table or held out (answer 63)", function()
	local h = own(2, 0, DRINK)
	h.item, h.itemKind, h.beer = "beer1", I.Glass, true
	local i = ToolIntent.press(held(SHOT), h, IN.Click)
	eq(i.intent, N.Mix, "on your table")
	eq(i.key, KEY)
	eq(i.id, "beer1")
	local out = ToolIntent.emptyHit()
	out.dinerName, out.beer = "Mina", true
	local o = ToolIntent.press(held(SHOT), out, IN.Click)
	eq(o.intent, N.Mix, "held out")
	eq(o.key, Hand.TARGET.Held)
	eq(o.id, "Mina")
end)

test("no somaek without a full shot or a beer glass", function()
	local h = own(2, 0, DRINK)
	h.item, h.itemKind, h.beer = "beer1", I.Glass, true
	eq(ToolIntent.press(held(GLASS), h, IN.Click).intent, N.PutBack, "not a full shot: a put back on your table")
	local out = ToolIntent.emptyHit()
	out.dinerName, out.beer = "Mina", true
	eq(ToolIntent.press(held(GLASS), out, IN.Click).intent, N.Use, "not a full shot on a held beer: a sip")
	local soju = ToolIntent.emptyHit()
	soju.dinerName = "Mina"
	eq(ToolIntent.press(held(SHOT), soju, IN.Click).intent, N.Use, "a held glass that isn't beer: the shot")
	local far = ToolIntent.emptyHit()
	far.item, far.itemKind, far.beer, far.key = "beer9", I.Glass, true, "T2"
	eq(ToolIntent.press(held(SHOT), far, IN.Click).intent, N.Use, "a beer on another table")
end)

test("a cooked piece on your leaf folds a wrap; only a piece, only your plate (answer 70)", function()
	local h = own(0, 0, PLATE)
	h.item, h.itemKind, h.ownPlate = "leaf1", I.Leaf, true
	local i = ToolIntent.press(held(PIECE), h, IN.Click)
	eq(i.intent, N.Fold)
	eq(i.key, KEY)
	eq(i.id, "leaf1")
	eq(ToolIntent.press(held(tool(I.Side)), h, IN.Click).intent, N.PutBack, "a side on the leaf: a put back")
	h.ownPlate = false
	eq(ToolIntent.press(held(PIECE), h, IN.Click).intent, N.PutBack, "a leaf off your plate: a put back")
end)

test("a cooked piece on the grill goes back on it (answer 71)", function()
	local i = ToolIntent.press(held(PIECE), own(4.2, 0.3, GRILL), IN.Click)
	eq(i.intent, N.Grill)
	eq(i.spot, GRILL)
	assert(i.at ~= nil, "a landing point")
	eq(i.at.x, 4.2, "the grill is an area spot: the cursor's point")
end)

test("the scrap dish takes any food tool, no drink (answer 72)", function()
	for _, kind in { I.Piece, I.Wrap, I.Side, I.Morsel, I.Rice, I.Spoonful } do
		local i = ToolIntent.press(held(tool(kind)), own(6, 0, SCRAP), IN.Click)
		eq(i.intent, N.Scrap, kind)
		eq(i.spot, SCRAP, kind)
	end
end)

test("the water bottle in hand pours into a held-out glass that matches it (answers 13, 55, 93)", function()
	local out = ToolIntent.emptyHit()
	out.dinerName, out.pours = "Mina", true
	local i = ToolIntent.press(BOTTLE, out, IN.Click)
	eq(i.intent, N.Pour)
	eq(i.key, Hand.TARGET.Held)
	eq(i.id, "Mina")
	out.pours = false
	local m = ToolIntent.press(BOTTLE, out, IN.Click)
	eq(m.intent, N.None, "a glass the bottle doesn't fill")
	eq(m.why, W.Mismatch)
	local table_ = ToolIntent.press(BOTTLE, own(2, 0, DRINK), IN.Click)
	eq(table_.intent, N.None, "the table is the hand's own click")
	eq(table_.why, W.Nothing)
end)

test("one thing at a time: the water bottle under the cursor is picked and the tool put away (answer 61)", function()
	local h = own(2, 0, DRINK)
	h.item, h.itemKind = "water1", I.Water
	local i = ToolIntent.press(held(PIECE), h, IN.Click)
	eq(i.intent, N.Pick)
	eq(i.stow, true)
	eq(i.key, KEY)
	eq(i.id, "water1")
	local soju = own(2, 0, DRINK)
	soju.item, soju.itemKind = "soju1", I.Bottle
	eq(ToolIntent.press(held(PIECE), soju, IN.Click).intent, N.None, "a soju bottle is like a glass (answer 150)")
	local both = held(PIECE)
	both.bottle = true
	eq(ToolIntent.press(both, ToolIntent.emptyHit(), IN.Click).why, W.Busy, "a tool and a bottle both in hand")
	local nothing = ToolIntent.press(held(nil), ToolIntent.emptyHit(), IN.Click)
	eq(nothing.intent, N.None, "nothing in hand")
	eq(nothing.why, W.Nothing)
end)

local SOJU = tool(I.Bottle)

test("a bottle tool's click on nothing takes a swig, its Use (answer 148)", function()
	eq(ToolIntent.press(held(SOJU), ToolIntent.emptyHit(), IN.Click).intent, N.Use, "nothing")
	eq(ToolIntent.press(held(SOJU), own(1, 0, nil), IN.Click).intent, N.Use, "the bare top of your table")
	local h = held(SOJU)
	h.busy = true
	eq(ToolIntent.press(h, ToolIntent.emptyHit(), IN.Click).why, W.Busy, "one swig per gesture")
end)

test("a bottle tool pours into a held-out glass it fills (answers 13, 148)", function()
	local out = ToolIntent.emptyHit()
	out.dinerName, out.pours = "Mina", true
	local i = ToolIntent.press(held(SOJU), out, IN.Click)
	eq(i.intent, N.Pour)
	eq(i.key, Hand.TARGET.Held)
	eq(i.id, "Mina")
	out.pours = false
	local m = ToolIntent.press(held(SOJU), out, IN.Click)
	eq(m.intent, N.None, "a glass the bottle doesn't fill")
	eq(m.why, W.Mismatch)
end)

test("a bottle tool pours into a glass on your own table, not one elsewhere (answer 151)", function()
	local h = own(2, 0, DRINK)
	h.item, h.itemKind, h.itemPours = "glass1", I.Glass, true
	local i = ToolIntent.press(held(SOJU), h, IN.Click)
	eq(i.intent, N.Pour, "before the full spot it stands on")
	eq(i.key, KEY)
	eq(i.id, "glass1")
	h.itemPours = false
	eq(ToolIntent.press(held(SOJU), h, IN.Click).intent, N.PutBack, "a glass it doesn't fill: the drink spot")
	local away = ToolIntent.emptyHit()
	away.item, away.itemKind, away.itemPours = "glass2", I.Glass, true
	eq(ToolIntent.press(held(SOJU), away, IN.Click).intent, N.Use, "off your table: a swig")
	local glass = own(2, 0, DRINK)
	glass.item, glass.itemKind, glass.itemPours = "glass1", I.Glass, true
	eq(ToolIntent.press(held(GLASS), glass, IN.Click).intent, N.PutBack, "a glass tool never pours")
end)

test("a bottle tool goes back on a free Drink spot of your table; a full one does nothing (answer 152)", function()
	local i = ToolIntent.press(held(SOJU), own(2, 0, DRINK), IN.Click)
	eq(i.intent, N.PutBack)
	eq(i.spot, DRINK)
	local h = own(2, 0, DRINK)
	h.standing = { { spot = DRINK.id } }
	local full = ToolIntent.press(held(SOJU), h, IN.Click)
	eq(full.intent, N.None, "a full spot")
	eq(full.why, W.Full)
	eq(ToolIntent.press(held(SOJU), own(0, 0, PLATE), IN.Click).why, W.Full, "a plate doesn't take it")
end)

-- the dipping dish at x 8, on the same table
local DIP = spot("dip", K.Dip, 8, 0, 1)
local function onDip(): ToolIntent.Hit
	local h = own(8, 0, DIP)
	h.spots = { PLATE, DRINK, GRILL, SCRAP, DIP }
	return h
end
local WRAP = tool(I.Wrap)
local HOT_PIECE: ToolIntent.Tool = { kind = I.Piece, empty = false, fullShot = false, hot = true }

test("a piece out pressed on your Dip spot dips: catches the Dip spot staying Full (brief 74)", function()
	local i = ToolIntent.press(held(PIECE), onDip(), IN.Click)
	eq(i.intent, N.Dip, "intent")
	eq(i.key, KEY, "key")
	eq(i.spot, DIP, "spot")
	eq(i.at ~= nil, true, "the landing point")
	eq(ToolIntent.press(held(PIECE), onDip(), IN.Tap).intent, N.Dip, "a tap is the same press")
end)

test("a wrap out pressed on your Dip spot dips: catches a wrap falling to Full (brief 74)", function()
	local i = ToolIntent.press(held(WRAP), onDip(), IN.Click)
	eq(i.intent, N.Dip, "intent")
	eq(i.spot, DIP, "spot")
end)

test("no dip with nothing out, off the Dip spot or with a drink: catches a dip with no tool (74)", function()
	eq(ToolIntent.press(held(nil), onDip(), IN.Click).intent, N.None, "nothing out")
	eq(ToolIntent.press(held(PIECE), own(0, 0, PLATE), IN.Click).intent, N.PutBack, "a piece on the plate")
	eq(ToolIntent.press(held(PIECE), own(9, 9), IN.Click).intent, N.Use, "a piece off every spot")
	local glass = ToolIntent.press(held(GLASS), onDip(), IN.Click)
	eq(glass.intent, N.None, "a glass on the Dip spot")
	eq(glass.why, W.Full, "a glass on the Dip spot")
	local other = onDip()
	other.ownTable = false
	eq(ToolIntent.press(held(PIECE), other, IN.Click).intent, N.Use, "another table's Dip spot is a bite")
end)

test("a hot piece pressed off every spot is held for a blow: catches a hot piece being bitten (brief 74)", function()
	eq(ToolIntent.press(held(HOT_PIECE), ToolIntent.emptyHit(), IN.Click).intent, N.Hold, "off the table")
	eq(ToolIntent.press(held(HOT_PIECE), own(9, 9), IN.Click).intent, N.Hold, "bare own table")
	eq(ToolIntent.press(held(HOT_PIECE), ToolIntent.emptyHit(), IN.Gamepad).intent, N.Hold, "the gamepad trigger")
end)

test("a cold piece stays a bite: catches Hold firing without the hot flag (brief 74)", function()
	eq(ToolIntent.press(held(PIECE), ToolIntent.emptyHit(), IN.Click).intent, N.Use, "flag absent")
	local cold: ToolIntent.Tool = { kind = I.Piece, empty = false, fullShot = false, hot = false }
	eq(ToolIntent.press(held(cold), ToolIntent.emptyHit(), IN.Click).intent, N.Use, "flag false")
end)

test("a hot piece keeps the table's other acts: catches Hold swallowing dip, grill, fold, scrap (74)", function()
	eq(ToolIntent.press(held(HOT_PIECE), onDip(), IN.Click).intent, N.Dip, "dip")
	eq(ToolIntent.press(held(HOT_PIECE), own(4, 0, GRILL), IN.Click).intent, N.Grill, "grill")
	eq(ToolIntent.press(held(HOT_PIECE), own(6, 0, SCRAP), IN.Click).intent, N.Scrap, "scrap")
	eq(ToolIntent.press(held(HOT_PIECE), own(0, 0, PLATE), IN.Click).intent, N.PutBack, "plate")
	local leaf = own(0, 0, PLATE)
	leaf.itemKind, leaf.ownPlate, leaf.item = I.Leaf, true, "leaf1"
	eq(ToolIntent.press(held(HOT_PIECE), leaf, IN.Click).intent, N.Fold, "fold")
end)

test("a hot press while busy is ignored, and Backspace still drops: catches Hold bypassing Busy and Drop", function()
	local busy: ToolIntent.Held = { tool = HOT_PIECE, bottle = false, busy = true }
	eq(ToolIntent.press(busy, ToolIntent.emptyHit(), IN.Click).why, W.Busy, "busy")
	eq(ToolIntent.press(held(HOT_PIECE), ToolIntent.emptyHit(), IN.Backspace).intent, N.Drop, "Backspace")
end)

test("intents are acts: the tool remote's, the hand's, and None", function()
	eq(N.Use, ToolNames.ACT.Use)
	eq(N.Grill, ToolNames.ACT.Grill)
	eq(N.Scrap, ToolNames.ACT.Scrap)
	eq(N.Dip, ToolNames.ACT.Dip)
	eq(N.Hold, "Hold")
	eq(N.Pour, Hand.ACT.PourBegin)
	eq(N.Pick, Hand.ACT.Pick)
	eq(table.isfrozen(ToolIntent.INTENT), true, "INTENT")
	eq(table.isfrozen(ToolIntent.WHY), true, "WHY")
	eq(table.isfrozen(ToolIntent.INPUT), true, "INPUT")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_intent: " .. table.concat(failed, ", "))
end
