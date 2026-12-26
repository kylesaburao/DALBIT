-- Offline tests for clocking in's bookkeeping (StaffBus, phase 6c's job hooks): which NPC a taker stands in for,
-- giving it back, nil when no NPC of the role is free; and a player's tray hand over TrayCarry (brief 61 item 88): the
-- carry fills and holds, a lower-floor set is held as the rack left it, a stowed hand is not stepped, the set-down
-- marks it carried, and a released job lets the set go. Run from the repo root:
--     luau studio/npc/tests/staffbus.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local StaffBus = require("../StaffBus")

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

local function record(name: string, role: string)
	return { name = name, entry = { role = role } }
end

test("take: the first free NPC of the role; another taker gets the next; nil when none is left", function()
	local book = StaffBus.new()
	local a, b, cook = record("CookA", "Cook"), record("CookB", "Cook"), record("PassCook", "Pass")
	local records = { cook, a, b }
	eq(StaffBus.take(book, "p1", records, "Cook"), a, "p1 retires CookA")
	eq(StaffBus.take(book, "p2", records, "Cook"), b, "p2 retires CookB")
	eq(StaffBus.take(book, "p3", records, "Cook"), nil, "no cook left")
	eq(StaffBus.take(book, "p3", records, "Server"), nil, "no NPC of the role at all")
	eq(StaffBus.holder(book, a), "p1")
	eq(StaffBus.holder(book, cook), nil, "the pass is not held")
end)

test("take: a taker who holds one keeps it, whatever role it asks again", function()
	local book = StaffBus.new()
	local a = record("CookA", "Cook")
	local records = { a, record("PassCook", "Pass") }
	eq(StaffBus.take(book, "p1", records, "Cook"), a)
	eq(StaffBus.take(book, "p1", records, "Pass"), a, "still CookA")
end)

test("give: returns the NPC, frees it for the next taker; nil for a taker holding none", function()
	local book = StaffBus.new()
	local a = record("CookA", "Cook")
	local records = { a }
	StaffBus.take(book, "p1", records, "Cook")
	eq(StaffBus.give(book, "p1"), a, "CookA back")
	eq(StaffBus.holder(book, a), nil, "held by nobody")
	eq(StaffBus.give(book, "p1"), nil, "nothing more to give")
	eq(StaffBus.take(book, "p2", records, "Cook"), a, "free again")
end)

test("take by names: a posted worker or any entry named; the first free of the set; role and names agree", function()
	local book = StaffBus.new()
	local a, b, dj = record("CookA", "Cook"), record("CookB", "Cook"), record("HallDj", "Dj")
	local records = { dj, a, b }
	eq(StaffBus.take(book, "p1", records, { HallDj = true }), dj, "a posted worker by name")
	eq(StaffBus.take(book, "p2", records, { CookB = true, CookA = true }), a, "the first free of the set")
	eq(StaffBus.take(book, "p3", records, { CookA = true }), nil, "its only name is held")
	eq(StaffBus.take(book, "p3", records, { CookB = true }), b, "another name of the set")
	eq(StaffBus.take(book, "p4", records, {}), nil, "an empty set names nobody")
	eq(StaffBus.holder(book, dj), "p1")
end)

-- ---------------------------------------------------------------- a player's tray hand
local TrayCarry = require("../TrayCarry")

-- fake TrayCarry ops: fills[id] trays per ticket (counted in w.fills), every act recorded; a tray is a table whose
-- parent the grip sets to the taker's body
local function trayWorld(fills: { [number]: number })
	local w = { fills = {}, gripped = 0, destroyed = {}, laid = {}, loosed = 0 }
	w.ops = {
		fill = function(ticket)
			w.fills[ticket.id] = (w.fills[ticket.id] or 0) + 1
			local out = {}
			for i = 1, fills[ticket.id] or 0 do
				table.insert(out, { name = "T" .. ticket.id .. "." .. i, pieces = { 1 } })
			end
			return out
		end,
		setDown = function(ticket, t)
			table.insert(w.laid, t.name)
			t.pieces = {}
			return true, ticket.owner
		end,
		measure = function(t)
			return { half = 0.125, tops = table.clone(t.pieces) }
		end,
		placeHeld = function() end,
		placeOn = function() end,
		weld = function()
			return {}
		end,
		gap = 0.25,
		riseMax = 2,
		unweld = function() end,
		bundle = function(trays)
			return { holder = trays }
		end,
		unbundle = function() end,
		grip = function(who, trays)
			w.gripped += 1
			for _, t in trays do
				t.parent = who
			end
			return { part0 = who }
		end,
		loose = function(trays)
			w.loosed += #trays
			for _, t in trays do
				t.parent = nil
			end
		end,
		destroy = function(t)
			w.destroyed[t.name] = true
		end,
		warn = function() end,
	}
	return w
end

-- the taker's hand, which the test expects to be registered
local function handOf(book, taker)
	local holder = StaffBus.handOf(book, taker)
	assert(holder ~= nil, "no hand registered for " .. tostring(taker))
	return holder.hand
end

local function stepFor(tickets: { any }, lift: boolean?)
	return { tickets = tickets, lift = lift == true, atPost = false }
end

test("carry: the ticket's set filled once and held in the player's hand, gripped at once", function()
	local book, sets, w = StaffBus.new(), {}, trayWorld({ [7] = 2 })
	local ticket = { id = 7 }
	eq(StaffBus.hold(book, "p1", ticket, stepFor({}), sets, w.ops), true, "in hand now")
	eq(#handOf(book, "p1").sets, 1, "one set")
	eq(sets[7].holder, "p1", "the book's set is the player's")
	eq(sets[7].trays[1].parent, "p1", "the trays gripped at the player")
	eq(w.fills[7], 1, "filled once")
	StaffBus.stepHand(book, "p1", stepFor({ ticket }), sets, w.ops)
	eq(w.fills[7], 1, "a step while carrying never fills it again")
	eq(w.gripped, 1, "nothing changed: no second grip")
end)

test("carry: a lower-floor set is the rack's, taken as it comes off and never filled again", function()
	local book, sets, w = StaffBus.new(), {}, trayWorld({ [9] = 1 })
	local ticket = { id = 9 }
	local set = TrayCarry.fill(sets, ticket, w.ops)
	TrayCarry.rackModel(set, w.ops)
	eq(StaffBus.hold(book, "p1", ticket, stepFor({ ticket }), sets, w.ops), false, "still on the rack: waits")
	TrayCarry.offRack(set, set.rack, w.ops)
	StaffBus.stepHand(book, "p1", stepFor({ ticket }), sets, w.ops)
	eq(handOf(book, "p1").sets[1], set, "the rack's own set in hand")
	eq(w.fills[9], 1, "trayFor ran once, for the rack")
end)

test("stow: a stowed hand is not stepped while its job holds; out again it re-grips", function()
	local book, sets, w = StaffBus.new(), {}, trayWorld({ [7] = 1, [8] = 1 })
	local a, b = { id = 7 }, { id = 8 }
	StaffBus.hold(book, "p1", a, stepFor({ a }), sets, w.ops)
	StaffBus.stowHand(book, "p1", "TrayTool")
	local grips = w.gripped
	StaffBus.stepHand(book, "p1", stepFor({ a, b }), sets, w.ops)
	eq(w.gripped, grips, "no grip while stowed")
	eq(#handOf(book, "p1").sets, 1, "no new set taken while stowed")
	eq(sets[8], nil, "nothing filled for the new ticket while stowed")
	StaffBus.unstowHand(book, "p1")
	StaffBus.stepHand(book, "p1", stepFor({ a }), sets, w.ops)
	eq(w.gripped, grips + 1, "out again: gripped on the next step")
end)

-- catches: a stowed set dying with its TRAY Tool at a respawn, or a hand left marked stowed in a Tool that is gone
test("bodyGone: a stowed set survives the character's removal and is gripped again at the new body", function()
	local book, sets, w = StaffBus.new(), {}, trayWorld({ [7] = 2 })
	local a = { id = 7 }
	StaffBus.hold(book, "p1", a, stepFor({ a }), sets, w.ops)
	StaffBus.stowHand(book, "p1", "TrayTool")
	for _, t in sets[7].trays do
		t.parent = "TrayTool"
	end
	local loosed, grips = w.loosed, w.gripped
	StaffBus.bodyGone(book, "p1", w.ops)
	eq(w.loosed, loosed + 2, "both boards taken out of the Tool")
	eq(sets[7].trays[1].parent, nil, "no board left in the Tool")
	local holder = StaffBus.handOf(book, "p1")
	eq(holder ~= nil and holder.stowed, nil, "no longer stowed")
	eq(#handOf(book, "p1").sets, 1, "the set kept")
	StaffBus.stepHand(book, "p1", stepFor({ a }), sets, w.ops)
	eq(w.gripped, grips + 1, "gripped again on the next step")
	eq(sets[7].trays[1].parent, "p1", "at the hand")
	eq(w.fills[7], 1, "never filled again")
	eq(w.destroyed["T7.1"], nil, "never destroyed")
	StaffBus.bodyGone(book, "nobody", w.ops)
end)

test("stow: a stowed set whose job ended is let go all the same", function()
	local book, sets, w = StaffBus.new(), {}, trayWorld({ [7] = 1 })
	local a = { id = 7 }
	StaffBus.hold(book, "p1", a, stepFor({ a }), sets, w.ops)
	StaffBus.stowHand(book, "p1", "TrayTool")
	StaffBus.stepHand(book, "p1", stepFor({}), sets, w.ops)
	eq(#handOf(book, "p1").sets, 0, "the hand is empty")
	eq(w.destroyed["T7.1"], true, "the given-back set destroyed")
	eq(sets[7], nil, "and out of the book, for the next taker")
end)

test("setDown: per board, marked carried; delivery says Carried after the job ends", function()
	local book, sets, w = StaffBus.new(), {}, trayWorld({ [7] = 2 })
	local a = { id = 7, owner = {} }
	StaffBus.hold(book, "p1", a, stepFor({ a }), sets, w.ops)
	local laid, receipt = StaffBus.lower(book, "p1", 7, w.ops)
	eq(laid, true, "laid")
	eq(receipt and receipt.ticket, a)
	eq(receipt and receipt.diner, a.owner)
	local carried, duplicate = StaffBus.lower(book, "p1", 7, w.ops)
	eq(carried, true)
	eq(duplicate, nil, "no second confirmation")
	eq(#w.laid, 2, "FoodBus.setDown once per board")
	eq(StaffBus.lower(book, "p1", 8, w.ops), nil, "no such set")
	eq(StaffBus.lower(book, "p2", 7, w.ops), nil, "no such hand")
	StaffBus.stepHand(book, "p1", stepFor({}), sets, w.ops)
	eq(sets[7] ~= nil, true, "a set-down set stays in the book for its delivery")
	eq(TrayCarry.finish(sets, 7, w.ops), TrayCarry.DELIVERY.Carried, "Delivered with carried")
end)

test("release: a job given back lets the set go; leaving forgets the hand", function()
	local book, sets, w = StaffBus.new(), {}, trayWorld({ [7] = 1, [5] = 1 })
	local a, lift = { id = 7 }, { id = 5 }
	StaffBus.hold(book, "p1", a, stepFor({ a }), sets, w.ops)
	StaffBus.stepHand(book, "p1", stepFor({}), sets, w.ops)
	eq(sets[7], nil, "a Carry given back leaves the book")
	StaffBus.hold(book, "p1", lift, stepFor({ lift }, true), sets, w.ops)
	local loosed = w.loosed
	eq(StaffBus.release(book, "p1", sets, w.ops) ~= nil, true, "the holder handed back")
	eq(w.loosed > loosed, true, "a Lift's set goes back for the rack")
	eq(sets[5] ~= nil and sets[5].holder == nil, true, "free in the book for the car's load")
	eq(StaffBus.handOf(book, "p1"), nil, "the hand forgotten")
	eq(StaffBus.release(book, "p1", sets, w.ops), nil, "nothing more to release")
end)

test("reset: a new Building empties a player's hand with the servers', so a reused ticket id is taken again", function()
	local book, sets, w = StaffBus.new(), {}, trayWorld({ [7] = 1 })
	local a = { id = 7 }
	StaffBus.hold(book, "p1", a, stepFor({ a }), sets, w.ops)
	local hands = {}
	for _, holder in book.hands do
		table.insert(hands, holder.hand)
	end
	local counts = TrayCarry.reset(sets, hands, function()
		return false
	end, w.ops)
	eq(counts.held, 1, "the player's set taken out of its hand")
	eq(#handOf(book, "p1").sets, 0, "the hand is empty")
	local again = { id = 7 }
	eq(StaffBus.hold(book, "p1", again, stepFor({ again }), sets, w.ops), true, "the new ticket 7 is held")
	eq(sets[7].ticket, again, "the new Building's set, not the old one")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("staffbus tests failed: " .. table.concat(failed, "; "))
end
