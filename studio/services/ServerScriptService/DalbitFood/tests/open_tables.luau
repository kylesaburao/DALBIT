-- Offline tests for the table classes and the Open tables (brief 31 B4; brief 22 items 44 and 46; interfaces.md "6b3"
-- C6 and C8): Tables' classes (classOf from the registry, memberOf, orderOf, edgeDistance, reachOf), TableHolds (what a table
-- holds, as the order limits count it) and TableWatch (the tablet's screen, the Open table's clearing timer). Run from
-- the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/open_tables.luau
-- The values are the tests' own (not Kit's), so the expectations don't move when Kit is tuned; they are worked out by
-- hand. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Tables = require("../Tables")
local FoodLay = require("../FoodLay")
local FoodRules = require("../FoodRules")
local TableHolds = require("../TableHolds")
local TableWatch = require("../TableWatch")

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
local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- stand-ins: the classes, a grill capacity, the grill names, the Open tables' values and the screens
local CLASS = { Assigned = "Assigned", Open = "Open" }
local T = { Class = CLASS }
local GRILL = { Capacity = { Small = 4 } }
local NAMES = {}
local OPEN = { Reach = 4, StillSpeed = 1 }
local SCREEN = { Menu = "Menu", OnItsWay = "OnItsWay", ThankYou = "ThankYou" }

-- ---------------------------------------------------------------- Tables: classes
test("classOf: a grill is Assigned; a place is Open where its anchor says so, else Assigned; no key is nil", function()
	Tables.configure(T, GRILL, NAMES)
	Tables.reset()
	Tables.add("GrillTable_1_1", { Name = "Part" }, {}, "Small")
	Tables.setPlaces({
		{ key = "Hall_1", place = "Umbra", anchor = { Name = "A1" }, seats = {}, class = CLASS.Open },
		{ key = "Lounge_1", place = "GlassBar", anchor = { Name = "A2" }, seats = {}, class = CLASS.Assigned },
		{ key = "Cart_1", place = "Cart", anchor = { Name = "A3" }, seats = {} },
	})
	eq(Tables.CLASS, CLASS, "CLASS is Kit's")
	eq(Tables.classOf("GrillTable_1_1"), CLASS.Assigned, "a grill")
	eq(Tables.classOf("Hall_1"), CLASS.Open, "a standing table")
	eq(Tables.classOf("Lounge_1"), CLASS.Assigned, "a booth that says Assigned")
	eq(Tables.classOf("Cart_1"), CLASS.Assigned, "a place that says nothing")
	eq(Tables.classOf("Nowhere"), nil, "no key")
end)

test("memberOf: anyone at an Open table; at an Assigned one a held place or a seat there", function()
	eq(Tables.memberOf(CLASS.Open, false, false), true, "open")
	eq(Tables.memberOf(CLASS.Assigned, true, false), true, "assigned: a held place")
	eq(Tables.memberOf(CLASS.Assigned, false, true), true, "assigned: seated there")
	eq(Tables.memberOf(CLASS.Assigned, false, false), false, "assigned: neither")
end)

test("orderOf: a seat at an Assigned grill table orders there unless the player's place is held at another", function()
	eq(Tables.orderOf(CLASS.Assigned, false, false, true, true), false, "seated here, place held elsewhere (KEEP)")
	eq(Tables.orderOf(CLASS.Assigned, false, false, true, false), true, "seated here, no place elsewhere")
	eq(Tables.orderOf(CLASS.Assigned, true, false, true, true), true, "a tablet place's seat, place elsewhere")
	eq(Tables.orderOf(CLASS.Assigned, false, true, true, true), true, "assigned here (the host desk's lead)")
	eq(Tables.orderOf(CLASS.Assigned, false, true, false, false), true, "assigned here, standing away")
	eq(Tables.orderOf(CLASS.Assigned, false, false, false, false), false, "neither assigned nor seated")
	eq(Tables.orderOf(CLASS.Open, false, false, false, true), true, "open")
end)

test("edgeDistance: 0 inside, the gap past an edge, the corner's diagonal, along a turned box", function()
	-- a 4 by 2 top at (10, 20), its X along world X
	local box = { cx = 10, cz = 20, ax = 1, az = 0, hx = 2, hz = 1 }
	eq(Tables.edgeDistance(box, 11, 20.5), 0, "inside")
	near(Tables.edgeDistance(box, 15, 20), 3, "3 past its long end")
	near(Tables.edgeDistance(box, 10, 23), 2, "2 past its side")
	near(Tables.edgeDistance(box, 15, 25), 5, "the corner (12, 21) to (15, 25): 3, 4, 5")
	-- the same top turned a quarter: its X along world Z, so its long half extent lies along Z
	local turned = { cx = 10, cz = 20, ax = 0, az = 1, hx = 2, hz = 1 }
	near(Tables.edgeDistance(turned, 10, 25), 3, "turned: 3 past its long end on Z")
	near(Tables.edgeDistance(turned, 13, 20), 2, "turned: 2 past its side on X")
	-- a point (a tablet place with no top part)
	near(Tables.edgeDistance({ cx = 0, cz = 0, ax = 1, az = 0, hx = 0, hz = 0 }, 3, 4), 5, "a point")
end)

test("staffReachOf: within Reach of the edge at any table, moving or not; nil is out of reach", function()
	eq(Tables.staffReachOf(OPEN.Reach, OPEN), true, "at the reach's edge")
	eq(Tables.staffReachOf(0, OPEN), true, "at the table")
	eq(Tables.staffReachOf(OPEN.Reach + 0.1, OPEN), false, "past it")
	eq(Tables.staffReachOf(nil, OPEN), false, "no footprint or root")
end)

test("reachOf: Assigned is seated there; Open is within Reach, and standing still when a speed is given", function()
	eq(Tables.reachOf(CLASS.Assigned, true, nil, nil, OPEN), true, "assigned seated")
	eq(Tables.reachOf(CLASS.Assigned, false, 0, 0, OPEN), false, "assigned standing beside it")
	eq(Tables.reachOf(CLASS.Open, false, 4, nil, OPEN), true, "open: at the reach's edge")
	eq(Tables.reachOf(CLASS.Open, false, 4.01, nil, OPEN), false, "open: just past it")
	eq(Tables.reachOf(CLASS.Open, false, nil, nil, OPEN), false, "open: no root")
	eq(Tables.reachOf(CLASS.Open, false, 1, 0.5, OPEN), true, "open: near and still")
	eq(Tables.reachOf(CLASS.Open, false, 1, 1, OPEN), false, "open: near and walking (at StillSpeed)")
end)

test("one TABLE, local seat destinations, standing tablet only and floor-aware vacancy and hands", function()
	local names = { Class = CLASS, SurfaceAttribute = "Local" }
	Tables.configure(names, GRILL, NAMES, nil, OPEN, nil, function(p)
		return tostring(p.Y)
	end)
	Tables.reset()
	local human = {}
	local root = { Position = { X = 10, Y = 1, Z = 23 }, AssemblyLinearVelocity = { X = 2, Z = 0 } }
	local player: any = {
		Character = {
			FindFirstChild = function()
				return root
			end,
			FindFirstChildOfClass = function()
				return human
			end,
		},
	}
	local function seat()
		return {
			Parent = {},
			Occupant = human,
			IsA = function()
				return true
			end,
		}
	end
	local a, b, foreign = seat(), seat(), seat()
	local function top(id, x, device, seats)
		return {
			key = "group",
			surface = id,
			place = "Cart",
			class = CLASS.Open,
			tablet = device,
			seats = seats,
			pivot = { Position = { X = x, Y = 1, Z = 20 }, XVector = { X = 0, Z = 1 } },
			size = { X = 4, Z = 2 },
			anchor = { Parent = {} },
		}
	end
	local primary, booth = top("group", 10, true, { a }), top("other", 40, false, { b })
	Tables.setPlaces({ booth, primary })
	eq(#Tables.places(), 1, "one group")
	eq(#Tables.seatsOf("group"), 2, "group membership")
	eq(#Tables.surfaceSeats("other"), 1, "single local seat")
	eq(Tables.ofSeat(b), "group", "group for seat prompt")
	local entry: any = {
		GetAttribute = function()
			return "other"
		end,
	}
	eq(Tables.entrySurface("group", entry), "other", "local loose item")
	local function glass(id, held)
		local attrs = { Local = id, Fill = 0, Held = held }
		return {
			GetAttribute = function(_, key)
				return attrs[key]
			end,
		}
	end
	local nearGlass, farGlass, heldGlass = glass("group", false), glass("other", false), glass("group", true)
	local removed = {}
	local lay = FoodLay.new({
		Tables = Tables,
		FoodRules = FoodRules,
		Kit = {
			Food = { Table = names, Detail = { Attr = { Fill = "Fill", Held = "Held" } }, Models = { Levels = {} } },
		},
		TableItems = {
			entries = function()
				return { nearGlass, farGlass, heldGlass }
			end,
			remove = function(item)
				table.insert(removed, item)
			end,
		},
	}, { tablesRoot = {
		FindFirstChild = function()
			return {}
		end,
	} })
	lay.clearFinished("group", "group")
	eq(#removed, 1, "CHECK leaves held and sibling glasses")
	eq(removed[1], nearGlass, "CHECK clears local glass")
	eq(assert(Tables.destination(player, "group")).surface, "group", "standing at tablet")
	eq(Tables.mayOrder(player, "other"), false, "no direct sibling orders")
	eq(Tables.inReach(player.Character, "group"), false, "moving")
	root.AssemblyLinearVelocity.X = 0
	eq(Tables.inReach(player.Character, "group"), true, "still")
	root.Position.Y = 2
	eq(Tables.near(player.Character, "group"), false, "different floor cannot suppress clear")
	eq(Tables.inReach(player.Character, "group"), false, "different floor hand")
	eq(Tables.mayOrder(player, "group"), false, "different floor order")
	root.Position.Y = 1
	human.SeatPart = foreign
	eq(Tables.mayOrder(player, "group"), false, "unrelated seat")
	human.SeatPart = b
	b.Occupant = nil
	eq(Tables.mayOrder(player, "group"), false, "stale seat reference")
	b.Occupant = human
	root.Position.X = 40 + OPEN.Reach + 2
	eq(Tables.mayOrder(player, "group"), true, "actual booth occupant beyond a standing visitor's reach")
	eq(Tables.inReach(player.Character, "other"), true, "own booth surface")
	eq(Tables.near(player.Character, "group"), false, "distant primary stays vacant")
	root.Position.Y = 2
	eq(Tables.mayOrder(player, "group"), false, "no seated bypass between floors")
	root.Position.Y = 1
	root.Position.X = 40
	local d = assert(Tables.destination(player, "group"))
	eq(d.surface, "other", "seated at sibling")
	eq(Tables.current(d), true, "live generation")
	eq(Tables.near(player.Character, "group"), false, "primary vacant")
	human.SeatPart = nil
	eq(Tables.mayOrder(player, "group"), false, "no tablet on sibling")
	primary.tablet = false
	root.Position.X = 10
	Tables.setPlaces({ primary, booth })
	eq(Tables.mayOrder(player, "group"), false, "no-tablet group")
	Tables.setPlaces({ primary, top("other", 40, false, { b }) })
	eq(Tables.current(d), false, "replaced")
	Tables.setSetDowns({ { key = "ledge", anchor = {}, pivot = primary.pivot, size = primary.size } })
	eq(Tables.mayOrder(player, "ledge"), false, "bare ledge")
end)

-- ---------------------------------------------------------------- TableHolds (item 46)
local HOLDS = { free = { Bottle = true }, per = { Banchan = 2 } }

test("holds: delivered food counts until finished; YOU is the player's own", function()
	local held = {
		{ item = "Galbi", kind = "Meat", owner = 7, finished = false },
		{ item = "Galbi", kind = "Meat", owner = 7, finished = false },
		{ item = "Bibim", kind = "Plate", owner = 9, finished = false },
		{ item = "Bibim", kind = "Plate", owner = 9, finished = true }, -- emptied: frees its slot before it is taken
	}
	local mine, all = TableHolds.count(held, 7, HOLDS)
	eq(mine, 2, "mine: two meat plates")
	eq(all, 3, "all: the plates not finished")
	mine = TableHolds.count(held, 9, HOLDS)
	eq(mine, 1, "the other diner's")
end)

test("holds: a drink's bottle is no item; its glasses are, one an item; banchan count a pair an item", function()
	local held = {
		{ item = "Soju", kind = "Bottle", owner = 7, finished = false },
		{ item = "Soju", kind = "Glass", owner = 7, finished = false },
		{ item = "Soju", kind = "Glass", owner = 7, finished = false },
		{ item = "Soju", kind = "Glass", owner = 7, finished = true }, -- drunk
		{ item = "Banchan", kind = "Banchan", owner = 7, finished = false },
		{ item = "Banchan", kind = "Banchan", owner = 7, finished = false },
		{ item = "Banchan", kind = "Banchan", owner = 7, finished = false }, -- a second round's one left: 2 items
	}
	local mine, all = TableHolds.count(held, 7, HOLDS)
	eq(mine, 4, "two glasses and two banchan rounds")
	eq(all, 4, "the same: all the player's")
end)

test("holds: entries with no item (a gift card, the setting) and no owner (a party's) count only at TABLE", function()
	local held = {
		{ item = nil, kind = nil, owner = nil, finished = false },
		{ item = "Hotteok", kind = "Plate", owner = nil, finished = false },
	}
	local mine, all = TableHolds.count(held, 7, HOLDS)
	eq(mine, 0, "nothing of the player's")
	eq(all, 1, "the gift's plate")
	eq((TableHolds.count(held, nil, HOLDS)), 0, "no player: nothing is theirs")
end)

test("holds: a gift's entries (no owner) count not at TABLE but as the table's gifts until finished", function()
	local held = {
		{ item = "Hotteok", kind = "Plate", owner = nil, gift = true, finished = false },
		{ item = "Soju", kind = "Bottle", owner = nil, gift = true, finished = false },
		{ item = "Soju", kind = "Glass", owner = nil, gift = true, finished = false },
		{ item = "Bingsu", kind = "Plate", owner = nil, gift = true, finished = true }, -- eaten
		{ item = "Galbi", kind = "Meat", owner = 7, finished = false },
	}
	local mine, all = TableHolds.count(held, 7, HOLDS)
	eq(mine, 1, "mine: the player's meat")
	eq(all, 1, "all: the gifts left out")
	eq(TableHolds.gifts(held, HOLDS), 2, "gifts: the plate and the glass not finished")
end)

test("holds: group by item, kind and owner before rounding and indexing", function()
	local held = {
		{ item = "Side", kind = "Banchan", owner = 7, finished = false },
		{ item = "Side", kind = "Banchan", owner = 7, finished = false },
		{ item = "Side", kind = "Banchan", owner = 7, finished = false },
		{ item = "Side", kind = "Banchan", owner = 9, finished = false },
		{ item = "Side", kind = "Banchan", owner = 9, finished = false },
		{ item = "Side", kind = "Banchan", owner = 9, finished = true },
		{ item = "Other", kind = "Banchan", owner = 7, finished = false },
		{ item = "Side", kind = "Glass", owner = 7, gift = true, finished = false },
		{ item = "Side", kind = "Bottle", owner = 7, finished = false },
		{ item = "Side", kind = "Banchan", finished = false },
		{ item = "Side", kind = "Banchan", gift = true, finished = false },
	}
	local totals = TableHolds.totals(held, HOLDS)
	eq(totals.byOwner[7], 4, "two rounds plus separate item and kind")
	eq(totals.byOwner[9], 1, "one complete pair")
	eq(totals.all, 6, "ownerless non-gift adds one")
	eq(TableHolds.gifts(held, HOLDS), 1, "only ownerless gift")
end)

test("gifts in flight: the gift owners' tickets at the table, one a gift however its tickets split", function()
	local PREFIX = "Gift:"
	local tickets = {
		{ owner = "Gift:1:1", key = "t1" },
		{ owner = "Gift:1:1", key = "t1" }, -- the same gift split across lanes
		{ owner = "Gift:2:5", key = "t1" },
		{ owner = "Gift:1:2", key = "t2" }, -- another table's
		{ owner = { Name = "Diner" }, key = "t1" }, -- a player's order
		{ owner = "Party:3", key = "t1" }, -- a party's
	}
	eq(TableHolds.giftsInFlight(tickets, "t1", PREFIX), 2, "two gifts on their way to t1")
	eq(TableHolds.giftsInFlight({}, "t1", PREFIX), 0, "none")
end)

-- ---------------------------------------------------------------- TableWatch: the tablet's screen
test("screen: MENU, ON ITS WAY once ordered, MENU again once delivered, THANK YOU after the check", function()
	eq(TableWatch.screenFor(false, false, SCREEN), SCREEN.Menu, "nothing ordered")
	eq(TableWatch.screenFor(true, false, SCREEN), SCREEN.OnItsWay, "ordered, in progress")
	eq(TableWatch.screenFor(false, false, SCREEN), SCREEN.Menu, "delivered")
	eq(TableWatch.screenFor(false, true, SCREEN), SCREEN.ThankYou, "checked")
	eq(TableWatch.screenFor(true, true, SCREEN), SCREEN.ThankYou, "checked wins over an order still coming")
end)

-- ---------------------------------------------------------------- TableWatch: the Open table's clearing
test("clear: terminal jobs must match anchor generation as well as entries and ID", function()
	local anchor, replacement, glass = {}, {}, {}
	local rec = TableWatch.newClear(anchor)
	TableWatch.clearStep(rec, true, false, 1, 2)
	eq(TableWatch.clearStep(rec, true, false, 3, 2), true, "first vacancy")
	TableWatch.track(rec, 5, { glass })
	eq(TableWatch.finish(rec, 5, { glass }, false, replacement), false, "stale generation")
	rec = TableWatch.newClear(replacement)
	TableWatch.clearStep(rec, true, false, 3, 2)
	eq(TableWatch.clearStep(rec, true, false, 5, 2), true, "new vacancy")
	TableWatch.track(rec, 6, { glass })
	eq(TableWatch.finish(rec, 5, { glass }, false, anchor), false, "late duplicate")
	eq(TableWatch.finish(rec, 6, { glass }, false, replacement), true, "fresh job")
	eq(TableWatch.finish(rec, 6, { glass }, false, replacement), false, "duplicate")
end)

test("clear: food with nobody near posts once after the wait; someone near or no food starts it again", function()
	local rec = TableWatch.newClear()
	eq(TableWatch.clearStep(rec, false, false, 0, 180), false, "no food")
	eq(TableWatch.clearStep(rec, true, false, 10, 180), false, "food, nobody near: the wait starts at 10")
	eq(TableWatch.clearStep(rec, true, false, 189, 180), false, "179 s in")
	eq(TableWatch.clearStep(rec, true, false, 190, 180), true, "180 s in: post")
	eq(TableWatch.clearStep(rec, true, false, 400, 180), false, "posted: not again")
	eq(TableWatch.clearStep(rec, false, false, 410, 180), false, "cleared: no food")
	eq(TableWatch.clearStep(rec, true, false, 420, 180), false, "new food: the wait starts at 420")
	eq(TableWatch.clearStep(rec, true, true, 500, 180), false, "someone comes near")
	eq(TableWatch.clearStep(rec, true, false, 510, 180), false, "they leave: the wait starts at 510")
	eq(TableWatch.clearStep(rec, true, false, 689, 180), false, "179 s after they left")
	eq(TableWatch.clearStep(rec, true, false, 690, 180), true, "180 s after: post")
end)

test("clear: a returning diner, replacement and delayed job cannot clear a new generation", function()
	local rec = TableWatch.newClear()
	local old, new = {}, {}
	local function post(id, entry)
		TableWatch.clearStep(rec, true, false, 0, 1)
		eq(TableWatch.clearStep(rec, true, false, 1, 1), true, "eligible")
		TableWatch.track(rec, id, { entry })
	end
	post(1, old)
	TableWatch.clearStep(rec, true, true, 2, 1)
	eq(TableWatch.finish(rec, 1, { new }, false), false, "return cancels")
	post(2, new)
	eq(TableWatch.finish(rec, 1, { new }, false), false, "late old completion")
	eq(TableWatch.finish(rec, 2, { new }, true), false, "return before next scan")
	post(3, old)
	eq(TableWatch.finish(rec, 3, { new }, false), false, "replacement")
	post(4, new)
	eq(TableWatch.finish(rec, 4, { new }, false), true, "still vacant")
	eq(TableWatch.finish(rec, 4, { new }, false), false, "consumed")
end)

test("clear: a post that went nowhere tries again a full wait later", function()
	local rec = TableWatch.newClear()
	TableWatch.clearStep(rec, true, false, 0, 180)
	eq(TableWatch.clearStep(rec, true, false, 180, 180), true, "post")
	TableWatch.retry(rec, 180)
	eq(TableWatch.clearStep(rec, true, false, 359, 180), false, "not yet")
	eq(TableWatch.clearStep(rec, true, false, 360, 180), true, "again")
end)

test("orderLines: the coming baskets summed, in the menu's order, unknown items left out", function()
	local items = { { key = "A", name = "ALPHA" }, { key = "B", name = "BETA" }, { key = "C", name = "GAMMA" } }
	local lines = TableWatch.orderLines({ { B = 1, Z = 4 }, { A = 2, B = 2 } }, items)
	eq(#lines, 2, "two known items")
	eq(lines[1].name, "ALPHA", "menu order first")
	eq(lines[1].count, 2, "alpha's count")
	eq(lines[2].name, "BETA", "then beta")
	eq(lines[2].count, 3, "beta summed over both baskets")
	eq(#TableWatch.orderLines({}, items), 0, "nothing coming")
end)

test("clearKeys: a set-down key is walked, so it gets a ClearOpenTable job (never missed as an Open place)", function()
	local places = table.freeze({ "open2", "open1" })
	local ledges = table.freeze({ "ledgeB", "open1", "ledgeA", "ledgeB" })
	local keys, present = TableWatch.clearKeys(places, ledges)
	eq(table.concat(keys, ","), "open2,open1,ledgeB,ledgeA", "stable union")
	for _, key in keys do
		eq(present[key], true, key)
	end
	local empty, none = TableWatch.clearKeys({}, {})
	eq(#empty, 0, "empty list")
	eq(next(none), nil, "no stale membership")
	eq(present.open1, true, "previous pass intact")
end)

test("clearKeys: every ledge is visited in order and retained by membership", function()
	local ledges = {}
	for i = 1, 73 do -- representative club load, including rings, pit and walls
		table.insert(ledges, string.format("Ledge_%02d", i))
	end
	local keys, present = TableWatch.clearKeys({}, table.freeze(ledges))
	eq(#keys, #ledges, "all ledges")
	for i, key in ledges do
		eq(keys[i], key, "dispatch order")
		eq(present[key], true, "keep stable clear")
	end
	eq(present.removed, nil, "prune absent clear")
end)

test("clear: same key with a new anchor rejects the pending job and its late completion", function()
	local old, replacement, entries = {}, {}, { {} }
	local function pending(anchor, id)
		local rec = TableWatch.newClear(anchor)
		eq(TableWatch.clearStep(rec, true, false, 0, 1), false, "fresh wait")
		eq(TableWatch.clearStep(rec, true, false, 1, 1), true, "post")
		TableWatch.track(rec, id, entries)
		return rec
	end
	local rec = pending(old, 1)
	eq(TableWatch.finish(rec, 1, entries, false, replacement), false, "changed anchor before scan")
	rec = pending(old, 2)
	TableWatch.cancel(rec)
	eq(rec.id, nil, "cancel pending job")
	rec = pending(replacement, 3)
	eq(TableWatch.finish(rec, 2, entries, false, replacement), false, "late completion")
	eq(TableWatch.finish(rec, 3, entries, false, replacement), true, "replacement still eligible")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("open_tables: " .. table.concat(failed, "; "))
end
