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

test("click: a cooking piece flips; a done or burnt one is taken", function()
	local function on(state)
		return Interact.click(seated(), { kind = "piece", key = "T1", pieceId = 7, pieceState = state }, CFG)
	end
	for _, s in { "raw", "cooking" } do
		local i = on(s)
		eq(i.args[1], "flip", s)
		eq(i.args[3], 7)
		eq(i.anim, "flip")
	end
	for _, s in { "done", "burnt" } do
		local i = on(s)
		eq(i.args[1], "take", s)
		eq(i.anim, "take")
	end
end)

test("click: grilling goes on with a glass in hand", function()
	local i = Interact.click(seated({ held = "Glass" }), { kind = "piece", key = "T1", pieceId = 1, pieceState = "raw" }, CFG)
	eq(i.remote, "Grill")
end)

test("click: grilling needs a seat and the reach", function()
	eq(Interact.click(seated({ seated = false }), { kind = "meat", key = "T1" }, CFG), nil, "standing")
	eq(Interact.click(seated({ near = false }), { kind = "piece", key = "T1", pieceState = "raw" }, CFG), nil, "far")
end)

test("click: an empty hand picks up food, a glass, a bottle, by its table's key and its entry id", function()
	for _, kind in { "food", "glass", "bottle" } do
		local i = Interact.click(seated(), { kind = kind, key = "T1", id = "7" }, CFG)
		eq(i.remote, "Act", kind)
		eq(i.args[1], "pick", kind)
		eq(i.args[2], "T1", kind)
		eq(i.args[3], "7", kind)
		eq(i.anim, nil, kind)
	end
end)

test("click: a hand holding another system's item (a photocard) picks up as an empty one, and clicks nothing else", function()
	local i = Interact.click(seated({ held = "Card" }), { kind = "glass", key = "T1", id = "3" }, CFG)
	eq(i.args[1], "pick")
	eq(i.args[3], "3")
	eq(Interact.click(seated({ held = "Card" }), nil, CFG), nil, "no target: nothing")
end)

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
	-- the modifier with food does nothing special
	eq(Interact.click(seated({ held = "Food", modifier = true }), nil, CFG).args[1], "bite")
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

test("check: bite, sip, toast and drop need the matching held item; a sip needs something in the glass", function()
	eq(Interact.check("bite", facts({ held = "Food" }), CFG), true)
	eq(Interact.check("bite", facts({ held = "Glass" }), CFG), false)
	eq(Interact.check("sip", facts({ held = "Glass", fill = 0.5 }), CFG), true)
	eq(select(2, Interact.check("sip", facts({ held = "Glass", fill = 0 }), CFG)), "emptyGlass")
	eq(Interact.check("toast", facts({ held = "Glass" }), CFG), true)
	eq(Interact.check("toast", facts({ held = "Bottle" }), CFG), false)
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
	eq(select(2, Interact.check("pour", facts({ held = "Bottle", fill = 1, targetKind = "Glass", distance = 20 }), CFG)), "far")
end)

test("check: the grill acts need a seat at that grill's table, nothing more", function()
	eq(Interact.check("flip", facts({ targetKind = nil }), CFG), true)
	eq(select(2, Interact.check("take", facts({ targetKey = "T2" }), CFG)), "otherTable")
	eq(Interact.check("nonsense", facts(), CFG), false)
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

-- ---------------------------------------------------------------- toast members
test("toastMembers: glass holders join; NPCs with a free hand and a glass pick it up; the rest don't", function()
	local p1, p2, n1, n2, n3 = {}, {}, {}, {}, {}
	local members, toPick = Interact.toastMembers({
		{ model = p1, held = "Glass", npc = false },
		{ model = p2, held = nil, npc = false, glass = {} }, -- a player is never made to pick up
		{ model = n1, held = "Glass", npc = true },
		{ model = n2, held = nil, npc = true, glass = {} },
		{ model = n3, held = "Food", npc = true, glass = {} }, -- a full hand stays out
	})
	eq(#members, 3)
	eq(members[1], p1)
	eq(members[2], n1)
	eq(members[3], n2)
	eq(#toPick, 1)
	eq(toPick[1].model, n2)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("interact tests failed: " .. table.concat(failed, ", "))
end
