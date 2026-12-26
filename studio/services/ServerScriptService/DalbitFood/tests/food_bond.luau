--!strict
-- Offline tests for the tables' bonds at runtime (ServerScriptService/DalbitFood/FoodBond.luau) over stand-in deps: a
-- glass's Fill signal is connected once while its table is live and drops with it; a change to empty starts the
-- refill window and a refill inside it pays, a glass laid empty or gone never breaches; a pour for another, a pour into
-- your own glass with others seated, the toast and a first drink feed the rules and their reactions reach the table;
-- the CHECK's payment is the bond clamped to 0..Cap, once per player's meal, never for no meal or an empty bond. Values
-- come from the real Kit, the clock is injected. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/food_bond.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local EatDepthNames = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")
local FoodState = require("../FoodState")
local FoodBond = require("../FoodBond")

local B = Kit.Profile.Bond
local window = Kit.Food.Eat.Etiquette.RefillSeconds
local KEY = "t1"
local OTHER = "t2"
local P1, P2 = { UserId = 1 }, { UserId = 2 }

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

-- a glass stand-in: its Fill and the callbacks its watch was given
type Listener = { onFill: (number) -> (), onGone: () -> () }
type Glass = { fill: number, key: string?, listeners: { Listener }, stops: number }
-- a diner stand-in: whom they are, where they sit
type Diner = { name: string, key: string? }

type Harness = {
	bond: FoodBond.FoodBond,
	step: (keys: { string }, now: number) -> (),
	reacts: { string },
	reactionKeys: { string },
	grants: { { any } },
	said: { string },
	glasses: { Glass },
	seated: { count: number },
	grantOk: { value: boolean },
	diner: (name: string) -> Diner,
	glass: (fill: number) -> Glass,
}

local function harness(): Harness
	local reacts: { string } = {}
	local reactionKeys: { string } = {}
	local grants: { { any } } = {}
	local said: { string } = {}
	local glasses: { Glass } = {}
	local seated = { count = 2 }
	local grantOk = { value = true }
	local clock = 0
	local bond = FoodBond.new({
		cfg = { RefillSeconds = window, Polite = B.Polite, Breach = B.Breach },
		cap = B.Cap,
		word = Kit.Profile.ToastWords.Bond,
		now = function()
			return clock
		end,
		keyOfChar = function(char: any): string?
			return char.key
		end,
		whoOf = function(char: any): string
			return char.name
		end,
		ownerOf = function(target: any): any
			return target.owner
		end,
		seated = function(): number
			return seated.count
		end,
		glasses = function(key: string): { any }
			local entries = {}
			for _, glass in glasses do
				if glass.key == key then
					table.insert(entries, glass)
				end
			end
			return entries
		end,
		belongs = function(key: string, glass: Glass): boolean
			return glass.key == nil or glass.key == key
		end,
		fillOf = function(glass: any): number
			return glass.fill
		end,
		watch = function(_key: string, glass: Glass, onFill: (number) -> (), onGone: () -> ()): () -> ()
			local listener = { onFill = onFill, onGone = onGone }
			table.insert(glass.listeners, listener)
			return function()
				glass.stops += 1
				table.remove(glass.listeners, assert(table.find(glass.listeners, listener)))
			end
		end,
		react = function(key: string, reaction: string)
			table.insert(reactionKeys, key)
			table.insert(reacts, reaction)
		end,
		grant = function(player: any, id: string, points: number, word: string): boolean
			table.insert(grants, { player, id, points, word })
			return grantOk.value
		end,
		say = function(why: string)
			table.insert(said, why)
		end,
	})
	local states: { [string]: FoodState.Meal } = {}
	local out: Harness = {
		step = function(keys, now)
			clock = now
			local st = FoodState.new()
			for _, key in keys do
				states[key] = states[key] or FoodState.newMeal(key, now, P1.UserId)
				st.meals[key] = states[key]
			end
			bond.step(st, now)
		end,
		bond = bond,
		reacts = reacts,
		reactionKeys = reactionKeys,
		grants = grants,
		said = said,
		glasses = glasses,
		seated = seated,
		grantOk = grantOk,
		diner = function(name: string): Diner
			return { name = name, key = KEY }
		end,
		glass = function(fill: number): Glass
			local glass: Glass = { fill = fill, key = KEY, listeners = {}, stops = 0 }
			table.insert(glasses, glass)
			return glass
		end,
	}
	return out
end

local function fill(glass: Glass, to: number)
	glass.fill = to
	assert(#glass.listeners == 1, "the glass is not watched")
	glass.listeners[1].onFill(to)
end

test("a Fill change is Emptied only from above 0 to 0 or below, Refilled only the other way", function()
	-- catches a glass laid empty being counted as emptied, which would breach every table after the window
	eq(FoodBond.fillEvent(1, 0), "Emptied", "full to empty")
	eq(FoodBond.fillEvent(0.3, 0), "Emptied", "last sip")
	eq(FoodBond.fillEvent(0, 0), nil, "empty stays empty")
	eq(FoodBond.fillEvent(0, 0.1), "Refilled", "empty to some")
	eq(FoodBond.fillEvent(0.5, 1), nil, "a top-up is neither")
	eq(FoodBond.fillEvent(1, 0.5), nil, "a sip is neither")
end)

test("a live table's glass is watched once; the table dropping or resetting stops it", function()
	-- catches a connection per pass, and a connection that outlives the sitting
	local h = harness()
	local glass = h.glass(1)
	h.step({ KEY }, 0)
	h.step({ KEY }, 1)
	assert(#glass.listeners == 1, "not watched")
	eq(glass.stops, 0, "kept while live")
	h.step({ OTHER }, 2)
	eq(glass.stops, 1, "stopped once the table is not live")
	local again = h.glass(1)
	h.step({ KEY }, 3)
	assert(#again.listeners == 1, "watched again when live again")
	h.bond.reset()
	eq(again.stops, 1, "reset stops it")
end)

test("a glass that empties and is not refilled inside the window breaches once", function()
	-- catches an empty glass that costs nothing, and one that keeps costing every pass
	local h = harness()
	local glass = h.glass(1)
	h.step({ KEY }, 0)
	fill(glass, 0)
	h.step({ KEY }, window)
	eq(h.bond.bondOf(KEY), 0, "still inside the window")
	h.step({ KEY }, window + 1)
	eq(h.bond.bondOf(KEY), -B.Breach, "breached")
	h.step({ KEY }, window + 2)
	eq(h.bond.bondOf(KEY), -B.Breach, "once")
	eq(h.reacts[1], EatDepthNames.NPC_REACT.Tilt, "the table's NPCs raise an eyebrow")
end)

test("a glass refilled inside the window is polite", function()
	-- catches a prompt refill that earns nothing
	local h = harness()
	local glass = h.glass(1)
	h.step({ KEY }, 0)
	fill(glass, 0)
	h.step({ KEY }, 1)
	fill(glass, 0.5)
	h.step({ KEY }, window + 5)
	eq(h.bond.bondOf(KEY), B.Polite, "polite, with no breach after")
	eq(h.reacts[1], EatDepthNames.NPC_REACT.Laugh, "a laugh")
end)

test("a glass laid empty is never a breach, and a glass that is gone is forgotten", function()
	-- catches an empty cup laid at seating breaching every table, and a glass cleared at CHECK breaching after
	local h = harness()
	local laid = h.glass(0)
	local cleared = h.glass(1)
	h.step({ KEY }, 0)
	fill(cleared, 0)
	cleared.key = nil
	cleared.listeners[1].onGone()
	eq(cleared.stops, 1, "its watch stops")
	h.step({ KEY }, window * 10)
	eq(h.bond.bondOf(KEY), 0, "no breach")
	eq(laid.stops, 0, "the laid glass is still watched")
end)

test("a moved glass scores only at its destination and carries no timer back", function()
	local h = harness()
	local glass = h.glass(1)
	local both = { KEY, OTHER }
	h.step(both, 0)
	local old = glass.listeners[1]
	glass.key = OTHER
	h.step(both, 1) -- ancestry notification still queued
	eq(#glass.listeners, 1, "one listener pair")
	eq(glass.stops, 1)
	fill(glass, 0)
	fill(glass, 1)
	eq(h.bond.bondOf(KEY), 0)
	eq(h.bond.bondOf(OTHER), B.Polite)
	eq(#h.reacts, 1)
	eq(h.reactionKeys[1], OTHER)
	eq(h.reacts[1], EatDepthNames.NPC_REACT.Laugh)
	fill(glass, 0)
	glass.key = KEY
	h.step(both, window + 2)
	old.onFill(0)
	old.onFill(1)
	old.onGone()
	h.step(both, window * 2 + 3)
	eq(glass.stops, 2, "stale removal leaves the new watch")
	eq(#glass.listeners, 1)
	eq(h.bond.bondOf(KEY), 0)
	eq(h.bond.bondOf(OTHER), B.Polite)
	eq(#h.reacts, 1)
	h.step({ KEY }, window * 2 + 4)
	eq(#glass.listeners, 1)
	h.bond.reset()
	eq(#glass.listeners, 0)
end)

test("a move to an inactive table retires before Fill or Tick", function()
	local h = harness()
	local first, second = h.glass(1), h.glass(1)
	h.step({ KEY }, 0)
	fill(first, 0)
	fill(second, 0)
	first.key, second.key = OTHER, OTHER
	fill(first, 1)
	eq(first.stops, 1)
	h.step({ KEY }, window + 1)
	eq(second.stops, 1)
	eq(#h.reacts, 0)
end)

test("pickup and return to the same table keep the refill window", function()
	local h = harness()
	local glass = h.glass(1)
	h.step({ KEY }, 0)
	glass.key = nil -- carried
	h.step({ KEY }, 1)
	fill(glass, 0)
	glass.key = KEY
	h.step({ KEY }, 1 + window / 2)
	fill(glass, 1)
	eq(glass.stops, 0)
	eq(h.bond.bondOf(KEY), B.Polite)
end)

test("a pour without a known recipient has no etiquette reaction", function()
	local h = harness()
	h.bond.poured(h.diner("me"), {})
	eq(#h.reacts, 0)
	eq(h.bond.bondOf(KEY), 0)
end)

test("a pour for another is polite, a pour into your own glass is a breach only with others seated", function()
	-- catches a pour that is never heard, and a solo diner breaching by pouring their own glass
	local h = harness()
	local me, you = h.diner("me"), h.diner("you")
	h.bond.poured(me, { owner = you })
	eq(h.bond.bondOf(KEY), B.Polite, "for another")
	h.bond.poured(me, { owner = me })
	eq(h.bond.bondOf(KEY), B.Polite - B.Breach, "own glass, others seated")
	h.seated.count = 1
	h.bond.poured(me, { owner = me })
	eq(h.bond.bondOf(KEY), B.Polite - B.Breach, "own glass alone")
	h.bond.poured({ name = "walker", key = nil }, { owner = me })
	eq(h.bond.bondOf(KEY), B.Polite - B.Breach, "a pour from away from every table is nobody's")
end)

test("a toast counts for its table; a drink before it breaches and a first drink after it is polite", function()
	-- catches toasts counted at the wrong table or when standing, and the drink rules not reaching the bond
	local h = harness()
	local me = h.diner("me")
	h.bond.drank(me)
	eq(h.bond.bondOf(KEY), -B.Breach, "a drink before the toast")
	h.bond.toasted(nil)
	h.bond.toasted(OTHER)
	eq(h.bond.toastsAt(KEY), 0, "other toasts are not this table's")
	h.bond.toasted(KEY)
	eq(h.bond.toastsAt(KEY), 1, "the toast")
	h.bond.drank(me)
	eq(h.bond.bondOf(KEY), -B.Breach + B.Polite, "a first drink after it")
	h.bond.drank(me)
	eq(h.bond.bondOf(KEY), -B.Breach + B.Polite, "once")
end)

test("a replacement party in one step inherits neither bond nor toasts", function()
	local h = harness()
	local st = FoodState.new()
	st.meals[P1] = FoodState.newMeal(KEY, 0, P1.UserId)
	h.bond.step(st, 0)
	h.bond.toasted(KEY)
	st.meals[P2] = FoodState.newMeal(KEY, 1, P2.UserId)
	h.bond.step(st, 1)
	st.meals[P1] = nil
	h.bond.step(st, 2)
	eq(h.bond.toastsAt(KEY), 1, "another diner remains")
	st.meals[P2] = nil
	st.meals[P1] = FoodState.newMeal(KEY, 3, P1.UserId)
	h.bond.step(st, 3)
	eq(h.bond.toastsAt(KEY), 0, "fresh toast count")
	eq(h.bond.bondOf(KEY), 0, "fresh bond")
end)

test("a table with no state has no bond, no toasts and no MOON", function()
	local h = harness()
	eq(h.bond.bondOf("none"), 0, "bond")
	eq(h.bond.toastsAt("none"), 0, "toasts")
	eq(h.bond.moonFor("none"), 0, "MOON")
end)

test("a CHECK pays the bond clamped to Cap once per player's meal", function()
	-- catches a payment per press, one past the Cap, and a meal of another id never paid
	local h = harness()
	local me, you = h.diner("me"), h.diner("you")
	for _ = 1, B.Cap + 3 do
		h.bond.poured(me, { owner = you })
	end
	local first = FoodState.newMeal(KEY, 1, P1.UserId).origin
	eq(h.bond.pay(P1, first, KEY), B.Cap, "clamped")
	eq(#h.grants, 1, "one grant")
	eq(h.grants[1][2], EatDepthNames.GRANT.Bond .. first.id, "its id")
	eq(h.grants[1][3], B.Cap, "its points")
	eq(h.grants[1][4], Kit.Profile.ToastWords.Bond, "its word")
	eq(h.bond.pay(P1, first, KEY), 0, "not twice")
	eq(h.bond.pay(P2, FoodState.newMeal(KEY, 1, P2.UserId).origin, KEY), B.Cap, "another player's own CHECK")
	eq(h.bond.pay(P1, FoodState.newMeal(KEY, 2, P1.UserId).origin, KEY), B.Cap, "another meal")
	eq(h.bond.pay(P1, first, KEY), 0, "still paid after another CHECK")
	eq(#h.grants, 3, "three grants")
end)

test("alternating grill and bar CHECK pays each score once in either order", function()
	for _, reverse in { true, false } do
		local h = harness()
		local me, you = h.diner("me"), h.diner("you")
		local grill = FoodState.newMeal(KEY, 1, P1.UserId)
		local tab = FoodState.newMeal(OTHER, 2, P1.UserId)
		h.bond.poured(me, { owner = you })
		me.key = OTHER
		h.bond.poured(me, { owner = you })
		h.bond.poured(me, { owner = you })
		local first, second = grill, tab
		if reverse then
			first, second = tab, grill
		end
		for _, rec in { first, second } do
			eq(h.bond.pay(P1, rec.origin, rec.key), h.bond.moonFor(rec.key), rec.key)
		end
		eq(h.grants[1][3] ~= h.grants[2][3], true, "different scores")
		eq(h.bond.pay(P1, first.origin, first.key), 0, "repeat")
		FoodState.fold(grill, tab)
		eq(h.bond.pay(P1, grill.origin, grill.key), 0, "after fold")
		eq(#h.grants, 2, "two accepted grants")
	end
end)

test("a CHECK pays nothing for no meal or an empty or negative bond, and a refused grant is tried again", function()
	-- catches a grant of 0 or less, a grant with no meal, and a refusal remembered as paid
	local h = harness()
	local me, you = h.diner("me"), h.diner("you")
	local origin = FoodState.newMeal(KEY, 1, P1.UserId).origin
	eq(h.bond.pay(P1, origin, KEY), 0, "bond 0")
	h.bond.drank(me)
	eq(h.bond.pay(P1, origin, KEY), 0, "bond below 0")
	h.bond.poured(me, { owner = you })
	h.bond.poured(me, { owner = you })
	eq(h.bond.pay(P1, nil, KEY), 0, "no meal id")
	h.grantOk.value = false
	eq(h.bond.pay(P1, origin, KEY), 0, "refused")
	eq(#h.said, 1, "the refusal is said")
	h.grantOk.value = true
	eq(h.bond.pay(P1, origin, KEY), h.bond.moonFor(KEY), "tried again at the next CHECK")
	eq(#h.grants, 2, "the refused try and the one that landed")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
