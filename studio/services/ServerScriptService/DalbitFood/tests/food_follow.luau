-- Offline tests for a diner's orders following them from a tablet place and for the player's toast (bug triage
-- 2026-10-31, bug 1, the user: "Follow + no silent refusals"): FoodFollow (whether a meal at a tablet place follows
-- its player, how long it holds while they walk, and what they are told after) and FoodNotice (the words by reason,
-- the fallback, one reason quiet within its gap per player, a failed send warned once, forget). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food_follow.luau
-- The values are the tests' own (not Kit's). It prints one line per test and ends with the totals; it exits with an
-- error when a test fails.
local FoodFollow = require("../FoodFollow")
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
