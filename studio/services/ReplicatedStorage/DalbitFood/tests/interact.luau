-- Offline tests for the food loop's interaction rules (ReplicatedStorage/DalbitFood/Interact.luau): what a click means,
-- the server's checks, the rate limit, emptying in stages and the toast's members. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/interact.luau
-- The values are the tests' own (not Kit's), so the expectations don't move when Kit is tuned. Exits with an error
-- when a test fails.
local Interact = require("../Interact")

-- ---------------------------------------------------------------- harness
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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local CFG = {
	Reach = 10,
	Piece = "Piece",
	Sips = { SojuGlass = 2, BeerGlass = 5, Default = 3 },
}
local LEVELS = { "full", "half", "little", "empty" }

local function seated(extra)
	local s = { seated = true, near = true, held = nil, modifier = false }
	for k, v in extra or {} do
		s[k] = v
	end
	return s
end

-- ---------------------------------------------------------------- click
test("click: a raw meat plate at the table places a piece by the plate's entry id, with the Grill gesture", function()
	local i = Interact.click(seated(), { kind = "meat", key = "T1", id = "12" }, CFG)
	eq(i.remote, "Grill")
	eq(i.args[1], "place")
	eq(i.args[2], "T1")
	eq(i.args[3], "12")
	eq(i.anim, "place")
end)

-- catches a click flipping a piece still cooking (brief 74 item 34: no flipping)
test("click: a cooking piece is left to cook; a done or burnt one is taken", function()
	local function on(state)
		return Interact.click(seated(), { kind = "piece", key = "T1", pieceId = 7, pieceState = state }, CFG)
	end
	for _, s in { "raw", "cooking" } do
		eq(on(s), nil, s)
	end
	for _, s in { "done", "burnt" } do
		local i = on(s)
		eq(i.args[1], "take", s)
		eq(i.anim, "take")
	end
end)

test("click: grilling goes on with a glass in hand", function()
	local i = Interact.click(
		seated({ held = "Glass" }),
		{ kind = "piece", key = "T1", pieceId = 1, pieceState = "done" },
		CFG
	)
	eq(i.remote, "Grill")
end)

test("click: grilling needs a seat and the reach", function()
	eq(Interact.click(seated({ seated = false }), { kind = "meat", key = "T1" }, CFG), nil, "standing")
	eq(Interact.click(seated({ near = false }), { kind = "piece", key = "T1", pieceState = "raw" }, CFG), nil, "far")
end)

test(
	"click: an empty hand picks nothing by a click on the world (the hand picks), seated or holding a photocard",
	function()
		for _, kind in { "food", "glass", "bottle" } do
			eq(Interact.click(seated(), { kind = kind, key = "T1", id = "7" }, CFG), nil, kind)
			eq(
				Interact.click(seated({ held = "Card" }), { kind = kind, key = "T1", id = "3" }, CFG),
				nil,
				"card " .. kind
			)
		end
		eq(Interact.click(seated({ held = "Card" }), nil, CFG), nil, "no target: nothing")
	end
)

test("click: standing with an empty hand picks up nothing (no seat)", function()
	eq(Interact.click(seated({ seated = false }), { kind = "glass", key = "T1" }, CFG), nil)
end)

test("click: holding food or a glass, any click bites or sips; seated or standing", function()
	local i = Interact.click(seated({ held = "Food" }), nil, CFG)
	eq(i.args[1], "bite")
	eq(i.anim, "bite")
	i = Interact.click({ seated = false, near = false, held = "Glass", modifier = false }, nil, CFG)
	eq(i.args[1], "sip")
	eq(i.anim, "sip")
end)

test("click: holding a bottle, another diner's glass is poured into; anything else does nothing", function()
	local i = Interact.click(seated({ held = "Bottle" }), { kind = "glass", key = "T1", id = "5" }, CFG)
	eq(i.args[1], "pour")
	eq(i.args[2], "T1")
	eq(i.args[3], "5")
	eq(i.anim, "pour")
	eq(Interact.click(seated({ held = "Bottle" }), { kind = "food", key = "T1" }, CFG), nil, "food")
	eq(Interact.click(seated({ held = "Bottle", near = false }), { kind = "glass" }, CFG), nil, "far")
end)

test("click: the modifier with a glass in hand starts the toast (no local gesture: it waits for the cue)", function()
	local i = Interact.click(seated({ held = "Glass", modifier = true }), { kind = "glass", ownHeld = true }, CFG)
	eq(i.args[1], "toast")
	eq(i.anim, nil)
end)

test("click: the modifier starts the toast with any hand (brief 37 answer 32): food, a bottle, nothing", function()
	local food = Interact.click(seated({ held = "Food", modifier = true }), nil, CFG)
	eq(if food ~= nil then food.args[1] else nil, "toast", "food in hand")
	local bottle = Interact.click(seated({ held = "Bottle", modifier = true }), { kind = "glass" }, CFG)
	eq(if bottle ~= nil then bottle.args[1] else nil, "toast", "a bottle, even over a glass")
	local empty = Interact.click({ seated = false, near = false, held = nil, modifier = true }, nil, CFG)
	eq(if empty ~= nil then empty.args[1] else nil, "toast", "an empty hand, standing")
	eq(if empty ~= nil then empty.anim else nil, nil, "no local gesture: it waits for the cue")
end)

-- ---------------------------------------------------------------- check
local function facts(extra)
	local f = { alive = true, seatKey = "T1", targetKey = "T1", targetKind = "Plate", distance = 3 }
	for k, v in extra or {} do
		f[k] = v
	end
	return f
end

test("check: pick needs a free hand, the seat's table, a pickable free item in reach", function()
	eq(Interact.check("pick", facts(), CFG), true)
	eq(select(2, Interact.check("pick", facts({ held = "Glass" }), CFG)), "handFull")
	local standing = facts()
	standing.seatKey = nil
	eq(select(2, Interact.check("pick", standing, CFG)), "notSeated")
	eq(select(2, Interact.check("pick", facts({ targetKey = "T2" }), CFG)), "otherTable")
	eq(select(2, Interact.check("pick", facts({ targetHeld = true }), CFG)), "taken")
	eq(select(2, Interact.check("pick", facts({ targetKind = "Meat" }), CFG)), "notPickable")
	eq(select(2, Interact.check("pick", facts({ empty = true }), CFG)), "empty")
	eq(select(2, Interact.check("pick", facts({ distance = 11 }), CFG)), "far")
	eq(select(2, Interact.check("pick", facts({ alive = false }), CFG)), "dead")
	eq(Interact.check("pick", facts({ targetKind = "Piece" }), CFG), true, "a taken piece")
end)

test("check: bite, sip and drop need the matching held item; a sip needs something in the glass", function()
	eq(Interact.check("bite", facts({ held = "Food" }), CFG), true)
	eq(Interact.check("bite", facts({ held = "Glass" }), CFG), false)
	eq(Interact.check("sip", facts({ held = "Glass", fill = 0.5 }), CFG), true)
	eq(select(2, Interact.check("sip", facts({ held = "Glass", fill = 0 }), CFG)), "emptyGlass")
	eq(Interact.check("drop", facts({ held = "Bottle" }), CFG), true)
	eq(Interact.check("drop", facts({}), CFG), false)
end)

test("check: held items go on standing (decision 22): sip and bite need no seat", function()
	local f = facts({ held = "Glass", fill = 1 })
	f.seatKey = nil
	eq(Interact.check("sip", f, CFG), true)
	f.held = "Food"
	eq(Interact.check("bite", f, CFG), true)
end)

test("check: pour needs a bottle with something in it and a glass in reach", function()
	local f = facts({ held = "Bottle", fill = 1, targetKind = "Glass" })
	eq(Interact.check("pour", f, CFG), true)
	f.fill = 0
	eq(select(2, Interact.check("pour", f, CFG)), "emptyBottle")
	eq(select(2, Interact.check("pour", facts({ held = "Bottle", fill = 1, targetKind = "Plate" }), CFG)), "notAGlass")
	eq(
		select(
			2,
			Interact.check("pour", facts({ held = "Bottle", fill = 1, targetKind = "Glass", distance = 20 }), CFG)
		),
		"far"
	)
end)

test("check: the grill acts need a seat at that grill's table, nothing more", function()
	eq(Interact.check("place", facts({ targetKind = nil }), CFG), true)
	eq(Interact.check("flip", facts({ targetKind = nil }), CFG), false, "no flip act")
	eq(select(2, Interact.check("take", facts({ targetKey = "T2" }), CFG)), "otherTable")
	eq(Interact.check("nonsense", facts(), CFG), false)
end)

-- ---------------------------------------------------------------- the names and the client's intents
test("names: ACTS and GRILL list ACT's and GRILL_ACT's values, in order, and each name is its own value", function()
	local acts = { "pick", "bite", "sip", "pour", "toast", "drop" }
	eq(#Interact.ACTS, #acts)
	for i, act in acts do
		eq(Interact.ACTS[i], act, "ACTS " .. i)
		eq(Interact.ACT[act], act, "ACT." .. act)
	end
	local grill = { "place", "take" }
	eq(#Interact.GRILL, #grill)
	for i, act in grill do
		eq(Interact.GRILL[i], act, "GRILL " .. i)
		eq(Interact.GRILL_ACT[act], act, "GRILL_ACT." .. act)
	end
end)

test("toast, drop: the intents a key sends, as a click's would be", function()
	local toast = Interact.toast()
	eq(toast.remote, Interact.REMOTE.Act)
	eq(toast.args[1], "toast")
	eq(toast.anim, nil)
	local viaClick = Interact.click(seated({ modifier = true }), nil, CFG)
	eq(viaClick ~= nil and viaClick.args[1], "toast", "a click with the modifier is the same toast")
	local drop = Interact.drop("Glass")
	eq(drop ~= nil and drop.remote, Interact.REMOTE.Act)
	eq(drop ~= nil and drop.args[1], "drop")
	eq(drop ~= nil and drop.anim, nil, "no local gesture")
	eq(Interact.drop(nil), nil, "nothing held: nothing to put back")
	eq(Interact.check("drop", facts({ held = "Glass" }), CFG), Interact.drop("Glass") ~= nil, "check's rule")
	eq(Interact.check("drop", facts({}), CFG), Interact.drop(nil) ~= nil, "check's rule, nothing held")
end)

test("gapOf: the Grill remote's acts share one limiter key, an Act's act is its own", function()
	local place = Interact.click(seated(), { kind = "meat", key = "T1", id = "12" }, CFG)
	local take = Interact.click(seated(), { kind = "piece", key = "T1", pieceId = 1, pieceState = "done" }, CFG)
	local bite = Interact.click(seated({ held = "Food" }), nil, CFG)
	eq(place ~= nil and Interact.gapOf(place), Interact.GRILL_GAP)
	eq(take ~= nil and Interact.gapOf(take), Interact.GRILL_GAP)
	eq(bite ~= nil and Interact.gapOf(bite), "bite")
	eq(Interact.gapOf(Interact.toast()), "toast")
end)

test("targetOf: Meat, Glass and Bottle are their own, a piece or any other FoodKind is food, no kind none", function()
	eq(Interact.targetOf("Meat", false), "meat")
	eq(Interact.targetOf("Glass", false), "glass")
	eq(Interact.targetOf("Bottle", false), "bottle")
	eq(Interact.targetOf("Plate", false), "food")
	eq(Interact.targetOf("Stew", false), "food")
	eq(Interact.targetOf(nil, false), nil)
	eq(Interact.targetOf(nil, true), "food", "a taken piece, whatever its FoodKind")
	eq(Interact.targetOf("Meat", true), "food", "a piece wins over its FoodKind")
end)

-- ---------------------------------------------------------------- limiter
test("limiter: one act of a kind per gap, per diner; kinds apart; unknown acts refused", function()
	local l = Interact.limiter({ bite = 1, sip = 1 })
	local a, b = {}, {}
	eq(l.allow(a, "bite", 0), true)
	eq(l.allow(a, "bite", 0.5), false)
	eq(l.allow(a, "sip", 0.5), true, "another kind")
	eq(l.allow(b, "bite", 0.5), true, "another diner")
	eq(l.allow(a, "bite", 1), true)
	eq(l.allow(a, "pour", 5), false, "no gap: refused")
	l.forget(a)
	eq(l.allow(a, "bite", 1.1), true, "forgotten")
end)

-- ---------------------------------------------------------------- emptying
test("bite: a dish steps a level every perStep bites, then stays empty", function()
	eq(Interact.bite(LEVELS, 3, 0), "full")
	eq(Interact.bite(LEVELS, 3, 2), "full")
	eq(Interact.bite(LEVELS, 3, 3), "half")
	eq(Interact.bite(LEVELS, 3, 6), "little")
	eq(Interact.bite(LEVELS, 3, 9), "empty")
	eq(Interact.bite(LEVELS, 3, 30), "empty")
end)

test("sip: whole steps that land on 0 exactly", function()
	local f = 1
	for _ = 1, 5 do
		f = Interact.sip(f, 5)
	end
	eq(f, 0)
	eq(Interact.sip(0, 5), 0)
	eq(Interact.sip(1, 2), 0.5)
	eq(Interact.sipsFor("SojuGlass", CFG), 2)
	eq(Interact.sipsFor("Tumbler", CFG), 3, "default")
end)

test("pour: a bottle gives its shots, then nothing", function()
	local f, n = 1, 0
	while true do
		local after = Interact.pour(f, 7)
		if after == nil then
			break
		end
		f, n = after, n + 1
	end
	eq(n, 7)
	eq(f, 0)
end)

test("heldKindOf: dishes are food, glasses and bottles themselves, a raw meat plate nothing", function()
	eq(Interact.heldKindOf("Plate", "Piece"), "Food")
	eq(Interact.heldKindOf("Banchan", "Piece"), "Food")
	eq(Interact.heldKindOf("Stew", "Piece"), "Food")
	eq(Interact.heldKindOf("Piece", "Piece"), "Food")
	eq(Interact.heldKindOf("Glass", "Piece"), "Glass")
	eq(Interact.heldKindOf("Bottle", "Piece"), "Bottle")
	eq(Interact.heldKindOf("Meat", "Piece"), nil)
	eq(Interact.heldKindOf(nil, "Piece"), nil)
end)

-- ---------------------------------------------------------------- the toast
test("check: the toast stands with any hand (brief 37 answers 32, 88): a drink, a tool out, or nothing", function()
	eq(Interact.check("toast", facts({ held = "Glass" }), CFG), true)
	eq(Interact.check("toast", facts({ held = "Bottle" }), CFG), true, "a bottle or the water bottle")
	eq(Interact.check("toast", facts({ held = "Food", tool = true }), CFG), true, "a food tool out")
	eq(Interact.check("toast", facts({}), CFG), true, "an empty hand")
	eq(select(2, Interact.check("toast", facts({ alive = false }), CFG)), "dead")
end)

test(
	"canToast: a drink in hand or any tool out joins a toast; held food that is no tool and an empty hand don't",
	function()
		eq(Interact.canToast("Glass", nil), true)
		eq(Interact.canToast("Bottle", nil), true)
		eq(Interact.canToast("Food", true), true, "a food tool, even half eaten")
		eq(Interact.canToast("Glass", true), true, "an emptied glass tool")
		eq(Interact.canToast("Food", nil), false, "food on the chopsticks or the tongs")
		eq(Interact.canToast(nil, nil), false)
	end
)

test("toastMembers: the toaster, drink and tool holders join; NPCs with a free hand and a glass pick it up", function()
	local me, p1, p2, p3, p4, n1, n2, n3 = {}, {}, {}, {}, {}, {}, {}, {}
	local members, toPick = Interact.toastMembers({
		{ model = me, held = nil, npc = false, caller = true }, -- the toaster raises an empty hand
		{ model = p1, held = "Glass", npc = false },
		{ model = p2, held = nil, npc = false, glass = {} }, -- a player is never made to pick up
		{ model = p3, held = "Bottle", npc = false },
		{ model = p4, held = "Food", npc = false, tool = true },
		{ model = n1, held = "Glass", npc = true },
		{ model = n2, held = nil, npc = true, glass = {} },
		{ model = n3, held = "Food", npc = true, glass = {} }, -- a full hand stays out
	})
	eq(#members, 6)
	eq(members[1], me)
	eq(members[2], p1)
	eq(members[3], p3)
	eq(members[4], p4)
	eq(members[5], n1)
	eq(members[6], n2)
	eq(#toPick, 1)
	eq(toPick[1].model, n2)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("interact tests failed: " .. table.concat(failed, ", "))
end
