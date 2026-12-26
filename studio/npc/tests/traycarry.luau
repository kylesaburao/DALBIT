-- Offline tests for the visible tray's carry, Life's side (item 42: studio/npc/TrayCarry.luau): trayFor's list, the
-- missing fill, a server's hand from the pickup to its post, the set-down and what Delivered does, the emptied trays let
-- go as the server stops acting on their ticket, the stack's rise measured now and held at its most, the service car's
-- holder of two trays, the book's pruning, and the order of the acts on a tray (each tray placed where its weld holds it
-- before that weld is made, the grip's weld and the parenting last). Run from the repo root:
--     luau studio/npc/tests/traycarry.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Trays, welds and
-- holders are plain tables here; the ops record what the runtime would do to them.
local TrayCarry = require("../TrayCarry")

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local D = TrayCarry.DELIVERY

-- the fake trays' measures (studs, sums exact in binary): a board's half thickness, a piece's top over its board's
-- centre, and the ops' gap and most rise
local HALF, FOOD, GAP, MAX = 0.125, 1, 0.25, 2

-- fake ops: fills[id] is what trayFor gives the ticket with that id (a count of trays, or a raw value with raw = true);
-- downs[name] what setDown answers for that tray (default true; true takes its pieces off). Each tray carries one piece
-- FOOD over its board; rises[name] is the last rise its board was welded at on the one below. log is every place, weld and
-- grip in order: "held T", "on T r", "weld T r", "grip T" (T the bottom tray's name for a grip)
local function world(fills: { [number]: any }, downs: { [string]: boolean }?)
	local w = {
		warned = {},
		destroyed = {},
		gripped = nil,
		stacked = 0,
		bundled = 0,
		unbundled = 0,
		laid = {},
		rises = {},
		log = {},
	}
	local function tray(id: number, i: number)
		return { name = "T" .. id .. "." .. i, parent = nil, pieces = { FOOD } }
	end
	w.ops = {
		fill = function(ticket)
			local f = fills[ticket.id]
			if type(f) == "number" then
				local out = {}
				for i = 1, f do
					table.insert(out, tray(ticket.id, i))
				end
				return out
			end
			return if type(f) == "table" then f.raw else nil
		end,
		setDown = function(order, t)
			table.insert(w.laid, t.name)
			local d = downs and downs[t.name]
			local laid = if d == nil then true else d
			if laid then
				t.pieces = {}
			end
			return laid, order.owner
		end,
		measure = function(t)
			if t.noBoard then
				return nil
			end
			return { half = HALF, tops = table.clone(t.pieces) }
		end,
		placeHeld = function(who, t)
			if not who.noHand then
				table.insert(w.log, "held " .. t.name)
			end
		end,
		placeOn = function(_, upper, rise)
			table.insert(w.log, "on " .. upper.name .. " " .. rise)
		end,
		weld = function(_, upper, rise)
			table.insert(w.log, "weld " .. upper.name .. " " .. rise)
			w.stacked += 1
			w.rises[upper.name] = rise
			return { weld = upper.name }
		end,
		gap = GAP,
		riseMax = MAX,
		unweld = function(_) end,
		bundle = function(trays)
			w.bundled += 1
			local holder = { holder = true }
			for _, t in trays do
				t.parent = holder
			end
			return holder
		end,
		unbundle = function(holder, trays)
			w.unbundled += 1
			for _, t in trays do
				t.parent = nil
			end
			holder.gone = true
		end,
		grip = function(who, trays)
			if who.noHand then
				return nil
			end
			w.gripped = trays
			table.insert(w.log, "grip " .. trays[1].name)
			for _, t in trays do
				t.parent = who
			end
			return { grip = true }
		end,
		loose = function(trays)
			for _, t in trays do
				t.parent = nil
			end
		end,
		destroy = function(t)
			table.insert(w.destroyed, t.name or "holder")
		end,
		warn = function(reason, _)
			table.insert(w.warned, reason)
		end,
	}
	return w
end

local function ticket(id: number)
	return { id = id, key = "G" .. id }
end

local function carryStep(tickets)
	return { tickets = tickets, lift = false, atPost = false }
end

-- how many sets of ticket id a hand holds
local function heldOf(hand, id: number): number
	local n = 0
	for _, set in hand.sets do
		if set.id == id then
			n += 1
		end
	end
	return n
end

local NONE = { tickets = {}, lift = false, atPost = false }
local POST = { tickets = {}, lift = false, atPost = true }

-- ---------------------------------------------------------------- trayFor's list
test("list: nil, a non-list and an empty list give no trays, each with its reason", function()
	local l, why = TrayCarry.list(nil)
	eq(l, nil, "nil")
	eq(why, TrayCarry.WHY.NoFood, "nil's reason")
	l, why = TrayCarry.list(5)
	eq(l, nil, "number")
	eq(why, TrayCarry.WHY.NotList, "number's reason")
	l, why = TrayCarry.list({})
	eq(l, nil, "empty")
	eq(why, TrayCarry.WHY.Empty, "empty's reason")
	l = TrayCarry.list({ "a", "b" })
	eq(#(l :: any), 2, "two trays")
end)

test("a missing fill is warned once, never taken, and delivered as before", function()
	local w = world({ [1] = { raw = {} } })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	eq(#w.warned, 1, "one warning")
	eq(w.warned[1], TrayCarry.WHY.Empty, "its reason")
	eq(TrayCarry.holds(hand), false, "nothing in hand")
	eq(TrayCarry.setDown(hand, 1, w.ops), nil, "no set to set down")
	eq(TrayCarry.finish(sets, 1, w.ops), D.Plain, "Delivered as before")
	eq(sets[1], nil, "out of the book")
end)

-- ---------------------------------------------------------------- a Carry, pickup to post
test("a Carry's trays are taken at the pickup, set down, and destroyed as its act ends", function()
	local w = world({ [1] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	local t = ticket(1)
	TrayCarry.handStep(hand, who, carryStep({ t }), sets, w.ops)
	eq(TrayCarry.holds(hand), true, "in hand")
	eq(#w.gripped, 1, "one tray gripped")
	eq(w.gripped[1].parent, who, "under the body")
	eq(TrayCarry.setDown(hand, 1, w.ops), true, "set down")
	eq(TrayCarry.setDown(hand, 1, w.ops), true, "a second set-down asks nothing more")
	eq(#w.laid, 1, "setDown once per tray")
	-- the act ended (Returning): its Carry is no longer carried, so the empty tray goes that step
	TrayCarry.handStep(hand, who, NONE, sets, w.ops)
	eq(TrayCarry.holds(hand), false, "let go on the way back")
	eq(#w.destroyed, 1, "destroyed")
	truthy(sets[1] ~= nil, "kept in the book for its delivery")
	eq(TrayCarry.finish(sets, 1, w.ops), D.Carried, "Delivered with carried, after it was let go")
	eq(sets[1], nil, "out of the book once delivered")
	TrayCarry.handStep(hand, who, POST, sets, w.ops)
	eq(#w.destroyed, 1, "nothing more at the post")
end)

test("two trays are stacked on the one grip, set down one by one; any true carries", function()
	local w = world({ [1] = 2 }, { ["T1.2"] = false })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	local order = ticket(1)
	order.owner = {}
	TrayCarry.handStep(hand, who, carryStep({ order }), sets, w.ops)
	eq(#w.gripped, 2, "both gripped")
	eq(w.stacked, 1, "the second on the first")
	local carried, receipt = TrayCarry.setDown(hand, 1, w.ops)
	eq(carried, true, "one true")
	eq(receipt, nil, "a partial lay never confirms a delivery")
	eq(#w.laid, 2, "setDown per tray")
	eq(TrayCarry.finish(sets, 1, w.ops), D.Carried, "carried after the last true")
end)

test("no setDown true: Delivered fires nothing and the full trays are let go as the act ends", function()
	local w = world({ [1] = 1 }, { ["T1.1"] = false })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	eq(TrayCarry.setDown(hand, 1, w.ops), false, "the table was gone")
	TrayCarry.handStep(hand, who, NONE, sets, w.ops)
	eq(TrayCarry.holds(hand), false, "let go")
	eq(#w.destroyed, 1, "destroyed")
	eq(TrayCarry.finish(sets, 1, w.ops), D.None, "nothing fired")
end)

test("two tickets in one hand: the first set down and let go, the second carried on and re-gripped", function()
	local w = world({ [1] = 1, [2] = 2 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	local a, b = ticket(1), ticket(2)
	TrayCarry.handStep(hand, who, carryStep({ a, b }), sets, w.ops)
	eq(#w.gripped, 3, "three trays on the grip")
	TrayCarry.setDown(hand, 1, w.ops)
	table.clear(w.log)
	TrayCarry.handStep(hand, who, carryStep({ b }), sets, w.ops)
	eq(#w.gripped, 2, "only the second's trays on the grip")
	eq(w.gripped[1].name, "T2.1", "the second's bottom tray at the hand")
	eq(TrayCarry.finish(sets, 1, w.ops), D.Carried, "the first carried")
	TrayCarry.setDown(hand, 2, w.ops)
	eq(TrayCarry.finish(sets, 2, w.ops), D.Carried, "the second carried")
end)

-- ---------------------------------------------------------------- emptied sets let go, and the stack's rise
test("after a lay, the boards above an emptied tray rise its board and the gap, not its old food", function()
	local w = world({ [1] = 1, [2] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	local a, b = ticket(1), ticket(2)
	TrayCarry.handStep(hand, who, carryStep({ a, b }), sets, w.ops)
	eq(w.rises["T2.1"], FOOD + GAP + HALF, "over the full tray")
	TrayCarry.setDown(hand, 1, w.ops)
	table.clear(w.log)
	TrayCarry.handStep(hand, who, carryStep({ a, b }), sets, w.ops) -- still acting on the first
	eq(TrayCarry.holds(hand), true, "both still held through the act")
	eq(w.rises["T2.1"], 2 * HALF + GAP, "re-stacked over the emptied board")
end)

test("a laid set is destroyed on a step whose tickets are a new job's, not at the post", function()
	local w = world({ [1] = 1, [3] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	TrayCarry.setDown(hand, 1, w.ops)
	table.clear(w.log)
	TrayCarry.handStep(hand, who, carryStep({ ticket(3) }), sets, w.ops) -- a new Carry started that same step
	eq(heldOf(hand, 1), 0, "the emptied set is out of the hand")
	eq(w.destroyed[1], "T1.1", "and destroyed")
	eq(heldOf(hand, 3), 1, "the new job's set taken")
	eq(#w.gripped, 1, "only the new set on the grip")
	TrayCarry.handStep(hand, who, { tickets = {}, lift = false, atPost = false }, sets, w.ops) -- pulled onto a table job
	eq(TrayCarry.holds(hand), false, "the new Carry given back too")
end)

test("a held set not yet laid survives the step that lets the laid one go", function()
	local w = world({ [1] = 1, [2] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	local a, b = ticket(1), ticket(2)
	TrayCarry.handStep(hand, who, carryStep({ a, b }), sets, w.ops)
	local kept = sets[2]
	TrayCarry.setDown(hand, 1, w.ops)
	table.clear(w.log)
	TrayCarry.handStep(hand, who, carryStep({ b }), sets, w.ops)
	eq(heldOf(hand, 2), 1, "the unlaid set still held")
	eq(hand.sets[1], kept, "the very set")
	eq(#kept.trays, 1, "its tray intact")
	eq(sets[2], kept, "still the book's")
	eq(#w.destroyed, 1, "only the laid tray destroyed")
end)

test("the rise is held at its most, warned", function()
	local r, held = TrayCarry.rise(10 * MAX, GAP, HALF, MAX)
	eq(r, MAX, "held")
	eq(held, true, "reported held")
	r, held = TrayCarry.rise(FOOD, GAP, HALF, MAX)
	eq(r, FOOD + GAP + HALF, "under the most: as measured")
	eq(held, false, "not held")
	local w = world({ [1] = 2 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	local set = TrayCarry.fill(sets, ticket(1), w.ops)
	set.trays[1].pieces = { 10 * MAX } -- a mis-measure far above any piece
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	eq(w.rises["T1.2"], MAX, "the stacked board held at the most")
	eq(w.warned[1], TrayCarry.WARN.TallStack, "warned")
end)

test("a tray with no board is warned and not welded", function()
	local w = world({ [1] = 2 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	local set = TrayCarry.fill(sets, ticket(1), w.ops)
	set.trays[2].noBoard = true
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	eq(w.stacked, 0, "no weld")
	eq(w.warned[1], TrayCarry.WARN.NoBoard, "warned")
end)

test("a Carry given back is destroyed at once; its next taker fills again", function()
	local w = world({ [1] = 1 })
	local sets, a, b = {}, TrayCarry.newHand(), TrayCarry.newHand()
	local whoA, whoB = { name = "A" }, { name = "B" }
	TrayCarry.handStep(a, whoA, carryStep({ ticket(1) }), sets, w.ops)
	TrayCarry.handStep(a, whoA, NONE, sets, w.ops) -- its walk failed: the job went back
	eq(TrayCarry.holds(a), false, "out of A's hand")
	eq(#w.destroyed, 1, "destroyed at once")
	eq(sets[1], nil, "out of the book")
	TrayCarry.handStep(b, whoB, carryStep({ ticket(1) }), sets, w.ops)
	eq(TrayCarry.holds(b), true, "B fills and takes it")
end)

test("a set another server still holds is filled again for the new taker", function()
	local w = world({ [1] = 1 })
	local sets, a, b = {}, TrayCarry.newHand(), TrayCarry.newHand()
	local whoA, whoB = { name = "A" }, { name = "B" }
	local t = ticket(1)
	TrayCarry.handStep(a, whoA, carryStep({ t }), sets, w.ops)
	local first = sets[1]
	TrayCarry.handStep(b, whoB, carryStep({ t }), sets, w.ops)
	truthy(sets[1] ~= first, "a new set")
	eq(sets[1].holder, whoB, "B holds the new one")
	TrayCarry.handStep(a, whoA, NONE, sets, w.ops)
	eq(sets[1].holder, whoB, "A dropping its own leaves B's in the book")
end)

test("two servers carrying one ticket hold one set each, step after step: no tray tower grows", function()
	local w = world({ [1] = 1 })
	local fills = 0
	local fill = w.ops.fill
	w.ops.fill = function(t)
		fills += 1
		return fill(t)
	end
	local sets, a, b = {}, TrayCarry.newHand(), TrayCarry.newHand()
	local whoA, whoB = { name = "A" }, { name = "B" }
	local t = ticket(1)
	for _ = 1, 5 do
		TrayCarry.handStep(a, whoA, carryStep({ t }), sets, w.ops)
		TrayCarry.handStep(b, whoB, carryStep({ t }), sets, w.ops)
	end
	eq(heldOf(a, 1), 1, "A's sets of the ticket")
	eq(heldOf(b, 1), 1, "B's sets of the ticket")
	eq(fills, 2, "trayFor calls (one per hand)")
	eq(#w.gripped, 1, "trays on B's grip")
end)

test("a hand never holds two sets of one ticket, whoever else fills it", function()
	local w = world({ [1] = 2 })
	local sets, a, b = {}, TrayCarry.newHand(), TrayCarry.newHand()
	local whoA, whoB = { name = "A" }, { name = "B" }
	local t = ticket(1)
	TrayCarry.handStep(a, whoA, carryStep({ t }), sets, w.ops)
	TrayCarry.handStep(b, whoB, carryStep({ t }), sets, w.ops) -- B fills again: A still holds the first
	TrayCarry.handStep(a, whoA, carryStep({ t }), sets, w.ops)
	eq(heldOf(a, 1), 1, "A keeps the one set it holds")
	eq(w.stacked, 2, "stack welds made (one per hand's two trays)")
	TrayCarry.handStep(a, whoA, NONE, sets, w.ops)
	eq(TrayCarry.holds(a), false, "A drops it once it no longer carries the ticket")
	eq(heldOf(b, 1), 1, "B carries on with its own")
end)

test("a failed grip leaves no tray in the body without a weld: the trays go loose", function()
	local w = world({ [1] = 1, [2] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	eq(sets[1].trays[1].parent, who, "gripped under the body")
	who.noHand = true -- the grip fails on the next re-grip
	TrayCarry.handStep(hand, who, carryStep({ ticket(1), ticket(2) }), sets, w.ops)
	eq(w.warned[1], TrayCarry.WARN.NoHand, "warned")
	eq(sets[1].trays[1].parent, nil, "the first tray is loose, not left in the body unwelded")
	eq(sets[2].trays[1].parent, nil, "the second tray is loose")
end)

test("a server with no grip hand is warned, and the set-down still runs", function()
	local w = world({ [1] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S", noHand = true }
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	eq(w.warned[1], TrayCarry.WARN.NoHand, "warned")
	eq(TrayCarry.setDown(hand, 1, w.ops), true, "set down")
end)

-- ---------------------------------------------------------------- the service car
test("a Lift's trays go from the runner's hand back for the rack; two in one holder", function()
	local w = world({ [1] = 2 })
	local sets, runner, server = {}, TrayCarry.newHand(), TrayCarry.newHand()
	local whoR, whoS = { name = "R" }, { name = "S" }
	local t = ticket(1)
	TrayCarry.handStep(runner, whoR, { tickets = { t }, lift = true, atPost = false }, sets, w.ops)
	eq(TrayCarry.holds(runner), true, "the runner carries them to the car")
	TrayCarry.handStep(runner, whoR, NONE, sets, w.ops) -- the load's act ended
	eq(TrayCarry.holds(runner), false, "out of its hand")
	eq(#w.destroyed, 0, "not destroyed")
	local set = sets[1]
	eq(set.trays[1].parent, nil, "loose for the load")
	local model = TrayCarry.rackModel(set, w.ops)
	eq(model.holder, true, "a holder for two")
	eq(w.bundled, 1, "bundled once")
	eq(TrayCarry.rackModel(set, w.ops), model, "the same holder on a retry")
	TrayCarry.handStep(server, whoS, carryStep({ t }), sets, w.ops)
	eq(TrayCarry.holds(server), false, "not taken while on the rack")
	TrayCarry.offRack(set, model, w.ops)
	eq(w.unbundled, 1, "out of the holder")
	TrayCarry.handStep(server, whoS, carryStep({ t }), sets, w.ops)
	eq(TrayCarry.holds(server), true, "the same trays carried from the landing")
	eq(server.sets[1], set, "the very set loaded")
end)

test("one tray rides the rack as itself", function()
	local w = world({ [1] = 1 })
	local sets = {}
	local set = TrayCarry.fill(sets, ticket(1), w.ops)
	local model = TrayCarry.rackModel(set, w.ops)
	eq(model, set.trays[1], "the tray itself")
	TrayCarry.offRack(set, model, w.ops)
	eq(w.unbundled, 0, "no holder to empty")
	eq(set.rack, nil, "off the rack")
end)

test("a missing set has nothing for the rack", function()
	local w = world({})
	local set = TrayCarry.fill({}, ticket(1), w.ops)
	eq(TrayCarry.rackModel(set, w.ops), nil, "nothing to load")
	eq(set.missing, true, "missing")
end)

-- ---------------------------------------------------------------- where each tray is before its weld
local function same(actual: { string }, expected: { string }, what: string)
	eq(table.concat(actual, ", "), table.concat(expected, ", "), what)
end

test("a grip places the bottom tray at the hand before its weld and the parenting", function()
	local w = world({ [1] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	same(w.log, { "held T1.1", "grip T1.1" }, "placed, then welded and parented")
end)

test("each stacked tray is placed at its rise before its weld, the bottom at the hand first", function()
	local w = world({ [1] = 2, [2] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	TrayCarry.handStep(hand, who, carryStep({ ticket(1), ticket(2) }), sets, w.ops)
	local r = FOOD + GAP + HALF
	same(w.log, {
		"held T1.1",
		"on T1.2 " .. r,
		"weld T1.2 " .. r,
		"on T2.1 " .. r,
		"weld T2.1 " .. r,
		"grip T1.1",
	}, "every tray placed before its weld, the grip last")
	-- a set-down re-stacks at the new rise, placing again before each weld
	TrayCarry.setDown(hand, 1, w.ops)
	table.clear(w.log)
	TrayCarry.handStep(hand, who, carryStep({ ticket(1), ticket(2) }), sets, w.ops)
	local empty = HALF + GAP + HALF
	same(w.log, {
		"held T1.1",
		"on T1.2 " .. empty,
		"weld T1.2 " .. empty,
		"on T2.1 " .. empty,
		"weld T2.1 " .. empty,
		"grip T1.1",
	}, "the re-stack placed again before each weld")
end)

test("the rack's holder of two: the upper tray placed at its rise before its weld", function()
	local w = world({ [1] = 2 })
	local set = TrayCarry.fill({}, ticket(1), w.ops)
	TrayCarry.rackModel(set, w.ops)
	local r = FOOD + GAP + HALF
	same(w.log, { "on T1.2 " .. r, "weld T1.2 " .. r }, "placed, then welded")
end)

test("a server with no grip hand places nothing and grips nothing", function()
	local w = world({ [1] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S", noHand = true }
	TrayCarry.handStep(hand, who, carryStep({ ticket(1) }), sets, w.ops)
	same(w.log, {}, "nothing placed or gripped")
	eq(sets[1].trays[1].parent, nil, "loose")
end)

-- ---------------------------------------------------------------- the book
test("finish of a set never set down warns and destroys it when loose", function()
	local w = world({ [1] = 1 })
	local sets = {}
	TrayCarry.fill(sets, ticket(1), w.ops)
	eq(TrayCarry.finish(sets, 1, w.ops), D.Plain, "laid as before")
	eq(w.warned[1], TrayCarry.WARN.NotLaid, "warned")
	eq(#w.destroyed, 1, "destroyed")
end)

test("prune destroys the loose sets of tickets gone, not those held or on the rack", function()
	local w = world({ [1] = 1, [2] = 1, [3] = 1, [4] = 1 })
	local sets, hand, who = {}, TrayCarry.newHand(), { name = "S" }
	TrayCarry.fill(sets, ticket(1), w.ops) -- loose, gone
	TrayCarry.handStep(hand, who, carryStep({ ticket(2) }), sets, w.ops) -- held, gone
	TrayCarry.rackModel(TrayCarry.fill(sets, ticket(3), w.ops), w.ops) -- on the rack, gone
	TrayCarry.fill(sets, ticket(4), w.ops) -- loose, alive
	TrayCarry.prune(sets, function(id)
		return id == 4
	end, w.ops)
	eq(sets[1], nil, "loose and gone: pruned")
	truthy(sets[2] ~= nil, "held: kept")
	truthy(sets[3] ~= nil, "on the rack: kept")
	truthy(sets[4] ~= nil, "alive: kept")
	eq(#w.destroyed, 1, "one destroyed")
	TrayCarry.clear(sets, w.ops)
	eq(next(sets), nil, "cleared")
end)

test("reset: hands emptied, a rack on the car released before it is destroyed, the book empty", function()
	local w = world({ [1] = 2, [2] = 1, [3] = 2, [4] = 1 })
	local sets, a, b, who, other = {}, TrayCarry.newHand(), TrayCarry.newHand(), { name = "A" }, { name = "B" }
	TrayCarry.handStep(a, who, carryStep({ ticket(1) }), sets, w.ops) -- held, in the book
	local rack = TrayCarry.rackModel(TrayCarry.fill(sets, ticket(3), w.ops), w.ops) -- on the car
	TrayCarry.fill(sets, ticket(4), w.ops) -- loose
	-- ticket 2: B holds a set the book has since filled again for A
	TrayCarry.handStep(b, other, carryStep({ ticket(2) }), sets, w.ops)
	TrayCarry.handStep(a, who, carryStep({ ticket(1), ticket(2) }), sets, w.ops)
	eq(#b.sets, 1, "B still holds its own set of 2")
	truthy(sets[2] ~= b.sets[1], "the book has A's set of 2")
	local released = {}
	local counts = TrayCarry.reset(sets, { a, b }, function(model)
		table.insert(released, model)
		eq(w.destroyed[1], "T2.1", "released before the book's sets are destroyed (only B's old set gone yet)")
		return model == rack
	end, w.ops)
	eq(#released, 1, "only the rack goes to release")
	eq(released[1], rack)
	eq(counts.released, 1)
	eq(counts.sets, 4, "the book's four sets")
	eq(counts.held, 3, "A's two and B's one")
	eq(next(sets), nil, "the book is empty")
	eq(#a.sets + #b.sets, 0, "both hands empty")
	eq(a.grip, nil, "no grip left")
	eq(TrayCarry.holds(a) or TrayCarry.holds(b), false)
	-- every tray destroyed once: 1 (2), 2 twice (B's and A's), 3 (2 and its holder), 4 (1)
	eq(#w.destroyed, 8, "every tray and the holder destroyed")
	-- the new kitchen's ticket 1 is filled fresh for the same hand: no old set of that id blocks it
	TrayCarry.handStep(a, who, carryStep({ ticket(1) }), sets, w.ops)
	eq(#a.sets, 1, "a new ticket of a reused id is taken")
	truthy(a.sets[1] == sets[1], "the new set is the book's")
end)

test("rise: the lower tray's top, the gap, the upper board's half", function()
	eq(TrayCarry.rise(0.5, 0.25, 0.125, MAX), 0.875, "rise (sums exact in binary)")
end)

test("top: an empty tray's is its board's, else its highest piece", function()
	eq(TrayCarry.top({ half = HALF, tops = {} }), HALF, "empty")
	eq(TrayCarry.top({ half = HALF, tops = { 0.5, FOOD } }), FOOD, "highest piece")
end)

-- ---------------------------------------------------------------- totals
print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("traycarry: " .. table.concat(failed, ", "))
end
