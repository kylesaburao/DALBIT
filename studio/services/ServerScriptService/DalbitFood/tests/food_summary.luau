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
local MealSummaryRules = require("../MealSummaryRules")

local ATTR, GRANT = EatDepthNames.ATTR, EatDepthNames.GRANT
local KEY = "t1"
local A, B = { UserId = 1 }, { UserId = 2 }
local PLAY = ProfileKinds.Kind.Play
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
}

local function harness(): Harness
	local st = FoodState.new()
	local said: { string } = {}
	local bond = { value = 0, toasts = 0 }
	local hasTablet = { value = true }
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
		now = function(): number
			return 42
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
	return { st = st, summary = summary, tablet = tablet, said = said, bond = bond, hasTablet = hasTablet }
end

local function seat(h: Harness, player: any, startMs: number, items: { [string]: number })
	local meal = FoodState.newMeal(KEY, startMs / 1000)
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
	h.summary.granted(A, { kind = PLAY, id = GRANT.Perfect .. "m:1", points = 1 })
	h.summary.granted(B, { kind = PLAY, id = GRANT.Perfect .. "m:1", points = 1 })
	h.summary.granted(A, { kind = PLAY, id = GRANT.Wrap .. WRAP.id, points = 5 })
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
	h.summary.granted(A, { kind = PLAY, id = GRANT.Perfect .. "m:1", points = 7 })
	h.summary.write(KEY)
	for name in h.tablet.attrs do
		assert(name == ATTR.Summary or name == ATTR.SummaryAt, "an extra attribute: " .. name)
	end
	eq(written(h).moon, 0, "the decoded summary has no MOON")
	eq(stored[h.tablet.attrs[ATTR.Summary]].moon, nil, "nor does the encoded one")
end)

test("a new meal starts the player's tally again, and a grant with no meal or another kind counts nothing", function()
	-- catches last meal's PERFECT pieces in this meal's summary, and a MEAL or CHEF grant counted as PERFECT
	local h = harness()
	h.summary.granted(A, { kind = PLAY, id = GRANT.Perfect .. "x:1", points = 1 })
	seat(h, A, 1000, { Pork = 1 })
	h.summary.granted(A, { kind = PLAY, id = GRANT.Perfect .. "m:1", points = 1 })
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
	h.summary.granted(A, { kind = PLAY, id = GRANT.Wrap .. "NoSuchWrap", points = 5 })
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
	h.summary.granted(A, { kind = PLAY, id = GRANT.Perfect .. "m:1", points = 1 })
	h.summary.reset()
	h.summary.write(KEY)
	eq(written(h).perfect, 0, "no tally after reset")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
