-- Offline tests for a diner's orders following them from a tablet place and for the player's toast (bug triage
-- 2026-10-31, bug 1, the user: "Follow + no silent refusals"): FoodFollow (whether a meal at a tablet place follows
-- its player, how long it holds while they walk, what they are told after, and the table they are at with a grill
-- meal and a tab beside it, decision B: tableAt and plan) and FoodNotice (the words by reason,
-- the fallback, one reason quiet within its gap per player, a failed send warned once, forget). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food_follow.luau
-- The values are the tests' own (not Kit's). It prints one line per test and ends with the totals; it exits with an
-- error when a test fails.
local FoodFollow = require("../FoodFollow")
local FoodMoves = require("../FoodMoves")
local FoodRules = require("../FoodRules")
local FoodState = require("../FoodState")
local FoodNotice = require("../FoodNotice")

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

local R = FoodNotice.REASON

-- ---------------------------------------------------------------- FoodFollow
test("a selected tablet extends the visit only while standing", function()
	eq(FoodFollow.tableAt(nil, false, "G", "A"), "A", "selected beside a held grill")
	eq(FoodFollow.tableAt("B", true, "G", "A"), "B", "actual seat wins")
	eq(FoodFollow.tableAt("G", false, "G", "A"), "G", "return to grill")
end)

test("an explicit tablet switch splits the drink onto its own top without toggling MENU", function()
	local st = FoodState.new()
	local player = {}
	local from, to = "A", "B"
	st.meals[player] = FoodState.newMeal(from, 0, 1)
	local dest = { key = to, surface = to }
	local ticket = { key = from, owner = player, isPlayer = true, items = { drink = 1, side = 1 } }
	local function noop() end
	local request
	local m = {
		Kit = {
			Food = { Table = { PersonalClasses = { drink = true } }, Detail = { Attr = {} } },
			Bars = { Tower = {} },
		},
		Tables = {
			placeOf = function()
				return to
			end,
		},
		FoodRules = FoodRules,
		FoodBus = {
			kitchen = { tickets = { ticket } },
			move = function(source, classes, key, seat, place, destination)
				request = {
					source = source,
					classes = classes,
					key = key,
					seat = seat,
					place = place,
					destination = destination,
				}
				return source
			end,
		},
		MenuServer = {
			follow = function()
				error("explicit selection already opens MENU")
			end,
		},
		notice = { tell = noop },
	}
	local world = {
		menuItem = noop,
		destination = function()
			return dest
		end,
	}
	local moves = FoodMoves.new(m, world, st, {}, {}, m.Tables)
	moves.followFromTablet(player, from, to, nil, true)
	eq(request.source, ticket, "ticket")
	eq(request.classes.drink, 1, "drink follows")
	eq(request.classes.side, nil, "side stays")
	eq(request.key, to, "group")
	eq(request.seat, nil, "standing")
	eq(request.destination, dest, "physical destination")
end)

test("a checked visit ends on standing but a seated diner or accepted reorder keeps it", function()
	eq(FoodFollow.endsChecked(true, "A", "A"), false, "still seated")
	eq(FoodFollow.endsChecked(true, "A", nil), true, "stood")
	eq(FoodFollow.endsChecked(true, "A", "B"), true, "moved")
	eq(FoodFollow.endsChecked(false, "A", nil), false, "unchecked or reordered")
end)

test("follows: a tablet place's meal with open orders follows to another table", function()
	eq(FoodFollow.follows("Cart_1", "GrillTable_3", true, 2), true, "cart to a grill")
	eq(FoodFollow.follows("Cart_1", "GlassBar_1", true, 1), true, "cart to a bar")
end)

test("follows: nothing open, a grill's meal, or the same table ends or keeps the meal as before", function()
	eq(FoodFollow.follows("Cart_1", "GrillTable_3", true, 0), false, "nothing open: the meal ends")
	eq(FoodFollow.follows("GrillTable_1", "GrillTable_3", false, 2), false, "a grill's meal: Setting.onMoved's")
	eq(FoodFollow.follows("Cart_1", "Cart_1", true, 2), false, "the same table")
end)

test("holdFor: a tablet place's meal holds as a place while orders are open there, else the sitting grace", function()
	eq(FoodFollow.holdFor(true, 2, 5, 180), 180, "orders open: the walk to the next table keeps them")
	eq(FoodFollow.holdFor(true, 0, 5, 180), 5, "nothing open: the grace")
	eq(FoodFollow.holdFor(false, 0, 5, 180), 180, "a grill's meal: the place's hold")
end)

-- ---------------------------------------------------------------- the grill meal and a tablet place's tab
local SLOT = FoodFollow.SLOT

-- the plan for a player whose grill meal (if any) is at `mealKey`, their place at `placeKey`
local function planAt(at: string?, atIsPlace: boolean, mealKey: string?, hasTab: boolean, placeKey: string?)
	return FoodFollow.plan({
		at = at,
		atIsPlace = atIsPlace,
		placeKey = placeKey,
		mealKey = mealKey,
		mealIsPlace = false,
		hasTab = hasTab,
	})
end

test("tableAt: a grill seat is the player's place's table, a tablet place's seat its own", function()
	eq(FoodFollow.tableAt("GrillTable_3", false, "GrillTable_1"), "GrillTable_1", "another grill on an offer")
	eq(FoodFollow.tableAt("GrillTable_3", false, nil), "GrillTable_3", "a grill with no place yet")
	eq(FoodFollow.tableAt("Cart_1", true, "GrillTable_1"), "Cart_1", "a tablet place")
	eq(FoodFollow.tableAt(nil, false, "GrillTable_1"), nil, "standing")
end)

test("plan: grill place held, seated at a tablet place: the grill meal stays and the tab is the table", function()
	local p = planAt("Cart_1", true, "GrillTable_1", false, "GrillTable_1")
	eq(p.slot, SLOT.Tab, "the tab is the table they are at, so the grill meal is not ended")
	eq(p.promote, false, "the grill meal is kept, with its tickets")
	eq(p.tabReturns, false, "no tab to bring back")
	local again = planAt("GlassBar_1", true, "GrillTable_1", true, "GrillTable_1")
	eq(again.slot, SLOT.Tab, "another tablet place: still a tab")
	eq(again.promote, false, "the grill meal still kept")
end)

test("plan: the Orders push is the table the player is at", function()
	eq(planAt("Cart_1", true, "GrillTable_1", true, "GrillTable_1").slot, SLOT.Tab, "at the cart: the tab's")
	local back = planAt("GrillTable_1", false, "GrillTable_1", true, "GrillTable_1")
	eq(back.slot, SLOT.Meal, "back at the grill: the grill meal's")
	eq(back.tabReturns, true, "the tab comes back to the grill (its drinks follow when open)")
	eq(back.promote, false, "the grill meal stays")
end)

test("plan: standing, both wait; the grill place released or gone, the tab becomes the meal", function()
	local standing = planAt(nil, false, "GrillTable_1", true, "GrillTable_1")
	eq(standing.slot, SLOT.Meal, "standing")
	eq(standing.promote, false, "nothing ends")
	eq(standing.tabReturns, false, "nothing follows")
	local released = planAt("Cart_1", true, "GrillTable_1", true, nil)
	eq(released.slot, SLOT.Meal, "a released place has no tab beside it")
	eq(released.promote, true, "the grill meal ends as before, the tab is the meal")
	eq(planAt(nil, false, nil, true, nil).promote, true, "the grill meal ended on its hold: the tab is the meal")
	eq(planAt("Cart_1", true, nil, true, nil).promote, true, "the same, seated at the cart")
end)

test("plan: no grill meal, or one at a tablet place, keeps the one-meal rule", function()
	local fresh = planAt("Cart_1", true, nil, false, nil)
	eq(fresh.slot, SLOT.Meal, "a first sitting at the cart is the meal")
	eq(fresh.promote, false, "no tab")
	local cartMeal = FoodFollow.plan({
		at = "GrillTable_1",
		atIsPlace = false,
		placeKey = "GrillTable_1",
		mealKey = "Cart_1",
		mealIsPlace = true,
		hasTab = false,
	})
	eq(cartMeal.slot, SLOT.Meal, "a cart meal follows or ends as before")
	eq(cartMeal.promote, false, "no tab")
end)

test("notices: what moved, what stayed, what could not, in that order", function()
	local function list(moved: number, lost: number, stayed: number): string
		return table.concat(FoodFollow.notices(moved, lost, stayed, R), ",")
	end
	eq(list(1, 0, 0), R.Followed, "drinks followed")
	eq(list(1, 0, 1), R.FoodStays .. "," .. R.Followed, "a split: the food stays")
	eq(list(0, 0, 1), R.FoodStays, "only food was open")
	eq(list(0, 1, 0), R.NotFollowed, "a ticket the kitchen could not move")
	eq(list(2, 1, 1), R.NotFollowed .. "," .. R.FoodStays .. "," .. R.Followed, "all three")
	eq(list(0, 0, 0), "", "nothing to tell")
end)

-- ---------------------------------------------------------------- FoodNotice
-- a notice over a clock, a send and a say that record what they were given
local function rig(sendOk: boolean?)
	local r = { t = 0, sent = {}, said = {} }
	local said: { [string]: boolean } = {}
	r.notice = FoodNotice.new({
		words = { Refused = "ORDER NOT SENT", TooSoon = "WAIT A MOMENT", [R.Followed] = "YOUR DRINKS FOLLOW YOU" },
		gap = 3,
		now = function()
			return r.t
		end,
		send = function(player, words)
			table.insert(r.sent, player .. ":" .. words)
			return sendOk ~= false
		end,
		say = function(key, why)
			if not said[key] then
				said[key] = true
				table.insert(r.said, why)
			end
		end,
	})
	return r
end

test("tell: the reason's words go to that player", function()
	local r = rig()
	eq(r.notice.tell("A", "TooSoon"), true, "shown")
	eq(r.sent[1], "A:WAIT A MOMENT", "its words")
	eq(r.notice.tell("A", R.Followed), true, "another reason shows at once")
	eq(r.sent[2], "A:YOUR DRINKS FOLLOW YOU", "its words")
end)

test("tell: one reason stays quiet for one player within the gap; another player is not held", function()
	local r = rig()
	r.notice.tell("A", "TooSoon")
	r.t = 2.9
	eq(r.notice.tell("A", "TooSoon"), false, "a held tap: quiet")
	eq(r.notice.tell("B", "TooSoon"), true, "another player")
	r.t = 3
	eq(r.notice.tell("A", "TooSoon"), true, "at the gap")
	eq(#r.sent, 3, "three toasts")
end)

test("tell: a reason with no words shows the fallback, warned once", function()
	local r = rig()
	eq(r.notice.tell("A", "Mystery"), true, "shown")
	eq(r.sent[1], "A:ORDER NOT SENT", "the fallback")
	r.t = 10
	r.notice.tell("A", "Mystery")
	eq(#r.said, 1, "warned once")
end)

test("tell: a failed send is warned and does not hold the reason quiet", function()
	local r = rig(false)
	eq(r.notice.tell("A", "TooSoon"), false, "not sent")
	eq(#r.said, 1, "warned")
	eq(r.notice.tell("A", "TooSoon"), false, "tried again")
	eq(#r.sent, 2, "both tried")
	eq(#r.said, 1, "still once")
end)

test("forget: a player's record goes (leaving)", function()
	local r = rig()
	r.notice.tell("A", "TooSoon")
	r.notice.forget("A")
	eq(r.notice.tell("A", "TooSoon"), true, "shows again")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
