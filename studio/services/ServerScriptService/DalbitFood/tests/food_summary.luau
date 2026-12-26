--!strict
-- Offline tests for the meal summary's writer (ServerScriptService/DalbitFood/FoodSummary.luau) over stand-in deps: a
-- CHECK writes the table's totals (the dishes served, the PERFECT grants and new classic wraps, the toasts, the bond,
-- the spills) on the table's tablet as JSON that decodes back, with a time; the attribute never carries a player's own
-- MOON; a meal's tally starts again with a new meal; a grant of another kind, or with no meal, counts for nothing; a
-- table with no tablet is warned once. Values come from the real Kit. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/food_summary.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local EatDepthNames = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")
local ProfileKinds = require("../../../ReplicatedStorage/DalbitProfile/ProfileKinds")
local FoodState = require("../FoodState")
local FoodSummary = require("../FoodSummary")
local MealSummaryRules = require("../../../ReplicatedStorage/DalbitFood/MealSummaryRules")

local ATTR, GRANT = EatDepthNames.ATTR, EatDepthNames.GRANT
local KEY = "t1"
local A, B = { UserId = 1 }, { UserId = 2 }
local PLAY = ProfileKinds.Kind.Play
local PLAY_PREFIX = string.lower(PLAY) .. ":"
local WRAP = Kit.Food.Wraps.Classics[1]

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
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

-- the test's JSON: the encoded table kept under a numbered id, which decode reads back
local stored: { [string]: any } = {}
local storedCount = 0
local codec = {
	encode = function(value: any): string
		storedCount += 1
		local id = tostring(storedCount)
		stored[id] = value
		return id
	end,
	decode = function(text: string): any
		return stored[text]
	end,
}

type Harness = {
	st: FoodState.State,
	summary: FoodSummary.FoodSummary,
	tablet: { attrs: { [string]: any }, SetAttribute: (self: any, name: string, value: any) -> () },
	said: { string },
	bond: { value: number, toasts: number },
	hasTablet: { value: boolean },
	clock: { value: number },
	sent: { { player: any, at: number, moon: number } },
}

local LATE = 20 -- the harness's deps.lateSeconds

local function harness(): Harness
	local st = FoodState.new()
	local said: { string } = {}
	local bond = { value = 0, toasts = 0 }
	local hasTablet = { value = true }
	local clock = { value = 42 }
	local sent: { { player: any, at: number, moon: number } } = {}
	local tablet = {
		attrs = {} :: { [string]: any },
		SetAttribute = function(self: any, name: string, value: any)
			self.attrs[name] = value
		end,
	}
	local summary = FoodSummary.new({
		st = st,
		codec = codec,
		playKind = PLAY,
		earnKinds = { [PLAY] = true, Meal = true, Chef = true },
		lateSeconds = LATE,
		moonChanged = function(player: any, at: number, moon: number)
			table.insert(sent, { player = player, at = at, moon = moon })
		end,
		now = function(): number
			return clock.value
		end,
		tabletOf = function(): any
			return if hasTablet.value then tablet else nil
		end,
		bondOf = function(): number
			return bond.value
		end,
		toastsAt = function(): number
			return bond.toasts
		end,
		classicName = function(id: string): string?
			return if id == WRAP.id then WRAP.name else nil
		end,
		say = function(why: string)
			table.insert(said, why)
		end,
	})
	return {
		st = st,
		summary = summary,
		tablet = tablet,
		said = said,
		bond = bond,
		hasTablet = hasTablet,
		clock = clock,
		sent = sent,
	}
end

local function seat(h: Harness, player: any, startMs: number, items: { [string]: number })
	local meal = FoodState.newMeal(KEY, startMs / 1000, player.UserId)
	meal.items = items
	h.st.meals[player] = meal
end

local function written(h: Harness): MealSummaryRules.Summary
	local decoded = MealSummaryRules.decode(h.tablet.attrs[ATTR.Summary], codec)
	assert(decoded ~= nil, "the summary does not decode")
	return decoded
end

test("a CHECK writes the table's totals over every player's meal, with the server time", function()
	-- catches totals of one player only, a table total that omits the toasts and the bond, and no SummaryAt
	local h = harness()
	seat(h, A, 1000, { Pork = 2, Rice = 1 })
	seat(h, B, 2000, { Beer = 3 })
	h.bond.value, h.bond.toasts = 4, 2
	h.summary.granted(
		A,
		{ kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. h.st.meals[A].origin.id .. ":1", points = 1 }
	)
	h.summary.granted(
		B,
		{ kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. h.st.meals[B].origin.id .. ":1", points = 1 }
	)
	h.summary.granted(A, { kind = PLAY, id = PLAY_PREFIX .. GRANT.Wrap .. WRAP.id, points = 5 })
	h.summary.spilled(B, 2)
	eq(h.summary.write(KEY), true, "written")
	local s = written(h)
	eq(s.dishes, 6, "dishes")
	eq(s.perfect, 2, "perfect")
	eq(#s.wraps, 1, "wraps")
	eq(s.wraps[1].title, WRAP.name, "the classic's name")
	eq(s.wraps[1].new, true, "new")
	eq(s.toasts, 2, "toasts")
	eq(s.bond, 4, "bond")
	eq(s.spills, 2, "spills")
	eq(h.tablet.attrs[ATTR.SummaryAt], 42, "the time")
end)

test("the shared attribute holds no player's own MOON, under any name", function()
	-- catches a private figure on the tablet Model, which every client reads
	local h = harness()
	seat(h, A, 1000, { Pork = 1 })
	h.summary.granted(
		A,
		{ kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. h.st.meals[A].origin.id .. ":1", points = 7 }
	)
	h.summary.write(KEY)
	for name in h.tablet.attrs do
		assert(name == ATTR.Summary or name == ATTR.SummaryAt, "an extra attribute: " .. name)
	end
	eq(written(h).moon, 0, "the decoded summary has no MOON")
	eq(stored[h.tablet.attrs[ATTR.Summary]].moon, nil, "nor does the encoded one")
end)

test("a CHECK sends the player their own MOON alone, and a later grant of that meal sends it again", function()
	-- catches MOON sent to the other diner, a CHECK that sends before the meal's grants are in, and a MEAL or CHEF grant
	-- that lands after the meal ended (its record gone) and is lost
	local h = harness()
	seat(h, A, 1000, { Pork = 1 })
	seat(h, B, 2000, { Pork = 1 })
	h.summary.granted(
		A,
		{ kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. h.st.meals[A].origin.id .. ":1", points = 3 }
	)
	h.summary.granted(
		B,
		{ kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. h.st.meals[B].origin.id .. ":1", points = 9 }
	)
	eq(#h.sent, 0, "nothing sent before a CHECK")
	eq(h.summary.checked(A, KEY), true, "checked")
	eq(#h.sent, 1, "one send at the CHECK")
	eq(h.sent[1].player, A, "to the checking player")
	eq(h.sent[1].at, h.tablet.attrs[ATTR.SummaryAt], "for the summary just written")
	eq(h.sent[1].moon, 3, "their own MOON")
	local id = h.st.meals[A].origin.id
	h.st.meals[A] = nil -- the meal ends
	h.clock.value += LATE - 1
	h.summary.granted(A, { kind = "Meal", id = "meal:" .. id, points = 20 })
	eq(#h.sent, 2, "the late MEAL grant is sent")
	eq(h.sent[2].moon, 23, "added to the meal's MOON")
	eq(h.sent[2].at, h.sent[1].at, "for the same summary")
	eq(h.summary.moonOf(A), 23, "moonOf")
	eq(h.summary.moonOf(B), 9, "B's own")
end)

test("a grant after the card's life, or of a kind that earns nothing at a meal, is not counted or sent", function()
	-- catches a later job's pay shown as the meal's MOON, and a spill or fixed grant counted
	local h = harness()
	seat(h, A, 1000, { Pork = 1 })
	h.summary.checked(A, KEY)
	h.summary.granted(A, { kind = "Fixed", id = "goal:1", points = 50 })
	eq(#h.sent, 1, "a Fixed grant is not sent")
	local id = h.st.meals[A].origin.id
	h.st.meals[A] = nil
	h.clock.value += LATE + 1
	h.summary.granted(A, { kind = "Chef", id = "chef:" .. id, points = 8 })
	eq(#h.sent, 1, "a grant past the card's life is not sent")
	eq(h.summary.moonOf(A), 0, "nor counted")
end)

test("new party sees fresh dishes and late grants stay on the old card after a same-key reseat", function()
	local h = harness()
	seat(h, A, 1000, { Pork = 4 })
	local id = h.st.meals[A].origin.id
	h.summary.checked(A, KEY)
	h.st.meals[A] = nil
	h.clock.value += 1
	seat(h, B, 2000, { Tea = 1 })
	h.summary.checked(B, KEY)
	eq(written(h).dishes, 1, "new party")
	seat(h, A, 3000, {})
	h.summary.checked(A, KEY)
	h.summary.prune()
	h.summary.granted(A, { kind = ProfileKinds.Kind.Chef, id = "chef:" .. id, points = 8 })
	eq(h.sent[#h.sent].at, h.sent[1].at, "old card")
	eq(h.sent[#h.sent].moon, 8, "old grant")
	eq(h.summary.moonOf(A), 0, "new visit")
	h.clock.value += LATE
	h.summary.prune()
	local n = #h.sent
	h.summary.granted(A, { kind = ProfileKinds.Kind.Meal, id = "meal:" .. id, points = 20 })
	eq(#h.sent, n, "expired")
end)

test("profile Play bond ids go only to the checked tab or grill", function()
	local h = harness()
	seat(h, A, 1000, {})
	local grill = h.st.meals[A]
	local tab = FoodState.newMeal("bar", 2, A.UserId)
	h.st.tabs[A] = tab
	h.summary.granted(A, { kind = PLAY, id = PLAY_PREFIX .. GRANT.Bond .. tab.origin.id, points = 5 })
	h.summary.checked(A, tab.key)
	eq(h.sent[1].moon, 5, "bar bond")
	h.clock.value += 1
	h.summary.checked(A, KEY)
	eq(h.sent[2].moon, 0, "grill starts empty")
	h.summary.granted(A, { kind = PLAY, id = PLAY_PREFIX .. GRANT.Bond .. grill.origin.id, points = 2 })
	eq(h.sent[3].moon, 2, "grill bond")
	eq(h.sent[3].at, h.sent[2].at, "grill card")
end)

test("a second diner's CHECK re-sends the first diner's MOON for the table's new summary", function()
	-- catches the first diner's MOON EARNED row vanishing when the table's SummaryAt is rewritten by the second CHECK
	local h = harness()
	seat(h, A, 1000, { Pork = 1 })
	seat(h, B, 2000, { Pork = 1 })
	h.summary.granted(
		A,
		{ kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. h.st.meals[A].origin.id .. ":1", points = 3 }
	)
	h.summary.granted(
		B,
		{ kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. h.st.meals[B].origin.id .. ":1", points = 9 }
	)
	h.summary.checked(A, KEY)
	h.clock.value += 5
	h.summary.checked(B, KEY)
	local latest: { [any]: any } = {}
	for _, s in h.sent do
		latest[s.player] = s
	end
	eq(latest[A].at, h.tablet.attrs[ATTR.SummaryAt], "A is on the table's newest summary")
	eq(latest[A].moon, 3, "A's own MOON")
	eq(latest[B].at, h.tablet.attrs[ATTR.SummaryAt], "B too")
	eq(latest[B].moon, 9, "B's own MOON")
	assert(latest[A].moon ~= latest[B].moon, "each is sent their own")
end)

test("a player with no meal of their own is sent nothing at a CHECK", function()
	-- catches a send of 0 MOON to a tablet-place tab holder, whose tally the summary does not keep
	local h = harness()
	eq(h.summary.checked(A, KEY), true, "the summary is still written")
	eq(#h.sent, 0, "nothing sent")
end)

test("a new meal starts the player's tally again, and a grant with no meal or another kind counts nothing", function()
	-- catches last meal's PERFECT pieces in this meal's summary, and a MEAL or CHEF grant counted as PERFECT
	local h = harness()
	h.summary.granted(A, { kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. "x:1", points = 1 })
	seat(h, A, 1000, { Pork = 1 })
	h.summary.granted(
		A,
		{ kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. h.st.meals[A].origin.id .. ":1", points = 1 }
	)
	h.summary.granted(A, { kind = "Meal", id = GRANT.Perfect .. "m:2", points = 20 })
	h.summary.granted(A, { kind = PLAY, id = "other:1", points = 1 })
	h.summary.write(KEY)
	eq(written(h).perfect, 1, "only the meal's PERFECT grant")
	seat(h, A, 9000, { Pork = 1 })
	h.summary.write(KEY)
	eq(written(h).perfect, 0, "a new meal begins at none")
end)

test("a wrap grant for an unknown classic is said and not listed", function()
	local h = harness()
	seat(h, A, 1000, { Pork = 1 })
	h.summary.granted(A, { kind = PLAY, id = PLAY_PREFIX .. GRANT.Wrap .. "NoSuchWrap", points = 5 })
	h.summary.write(KEY)
	eq(#written(h).wraps, 0, "not listed")
	eq(#h.said, 1, "said")
end)

test("a table with no tablet is warned once and writes nothing", function()
	-- catches a summary lost silently, and a warning on every CHECK
	local h = harness()
	seat(h, A, 1000, { Pork = 1 })
	h.hasTablet.value = false
	eq(h.summary.write(KEY), false, "not written")
	eq(h.summary.write(KEY), false, "still not")
	eq(#h.said, 1, "warned once")
	eq(h.tablet.attrs[ATTR.Summary], nil, "nothing on the tablet")
end)

test("reset forgets the tallies and the warnings", function()
	local h = harness()
	seat(h, A, 1000, { Pork = 1 })
	h.summary.granted(
		A,
		{ kind = PLAY, id = PLAY_PREFIX .. GRANT.Perfect .. h.st.meals[A].origin.id .. ":1", points = 1 }
	)
	h.summary.reset()
	h.summary.write(KEY)
	eq(written(h).perfect, 0, "no tally after reset")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
