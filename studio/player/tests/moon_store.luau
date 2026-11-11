-- Offline tests for the MOON panel's STORE tab (brief 61 items 15, 26, 27, 29, 30): the pure modules
-- studio/player/client/MoonStoreRules.luau and the Robux parts of studio/player/client/MoonRules.luau (State's passes,
-- canGift and moments; SHOP's premium cards and OWNED's VIP set are studio/player/tests/moon_shop.luau's). They run on their own words and a fake store
-- (the shape of Kit.Store), so the expectations don't move when Kit's are tuned. Run from the repo root:
--     luau studio/player/tests/moon_store.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local MoonRules = require("../client/MoonRules")
local MoonStoreRules = require("../client/MoonStoreRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local T = {
	PriceFormat = "M %s",
	RobuxFormat = "R %s",
	RobuxActionFormat = "%s+%s",
	Thousands = ",",
	Owned = "OWNED",
	Buy = "BUY",
	Gift = "GIFT",
	StoreFull = "FULL",
	StoreFree = "FREE",
	StoreNone = "NONE",
	StoreMomentFormat = "%s / %s",
}
local S = {
	Kinds = { Pass = "Pass", Pack = "Pack", Moment = "Moment", Item = "Item" },
	PassOrder = { "Gold", "Gift" },
	VipPass = "Gold",
	GiftPass = "Gift",
	Passes = {
		Gold = { Name = "GOLD", Robux = 499, Line = "L", Id = 11 },
		Gift = { Name = "GIFT PASS", Robux = 99, Line = "L" },
	},
	Packs = {
		P1 = { Name = "ONE", Robux = 99, Line = "L", Id = 21 },
		P2 = { Name = "TWO", Robux = 6250, Line = "L" },
	},
	Moments = {
		Show = { Name = "SHOW", Robux = 99, Line = "L", Id = 31 },
		Burst = { Name = "BURST", Robux = 25, Line = "L", Id = 32 },
	},
	PackOrder = { "P1", "P2" },
	MomentOrder = { "Show", "Burst" },
	EclipseMoments = { "Burst" },
	Items = { jade = { Robux = 49, Id = 41 }, halo = { Robux = 199 } },
}
local order = MoonStoreRules.orderOf(S)

local function view(raw: any): MoonRules.View
	return assert(MoonRules.state(raw))
end

test("State decodes passes as a list or a table, canGift, multiplier and moments", function()
	local v = view({
		passes = { "Gold" },
		canGift = true,
		multiplier = 2,
		moments = {
			now = "A",
			next = { { kind = "Show", name = "B" }, { kind = 1 } },
			full = true,
			freeConfetti = true,
		},
	})
	eq(v.passes.Gold, true, "list")
	eq(view({ passes = { Gift = true, Other = false } }).passes.Gift, true, "table")
	eq(view({ passes = { Other = false } }).passes.Other, nil, "false is not held")
	eq(v.canGift, true, "canGift")
	eq(v.multiplier, 2, "multiplier")
	eq(v.moments.now, "A", "now")
	eq(#v.moments.next, 1, "a next without a name is dropped")
	eq(v.moments.full and v.moments.freeConfetti, true, "full and free")
	local d = view({})
	eq(d.canGift, false, "default canGift")
	eq(d.multiplier, 1, "default multiplier")
	eq(d.moments.now, nil, "default now")
	eq(#d.moments.next, 0, "default next")
end)

test("PASSES: OWNED when held, BUY with an id, nothing and dim without one", function()
	local s = MoonStoreRules.sections(view({ passes = { "Gold" } }), S, T, order, false)
	eq(assert(s.passes[1].main).text, "OWNED", "held")
	eq(assert(s.passes[1].main).look, MoonRules.Look.Status, "held is status")
	eq(s.passes[1].chip, "R 499", "chip")
	eq(s.passes[2].main, nil, "no id: no action")
	eq(s.passes[2].dim, true, "no id: dim")
	local free = MoonStoreRules.sections(view({}), S, T, order, false)
	eq(assert(free.passes[1].main).act, MoonRules.Act.Buy, "not held: BUY")
	eq(assert(free.passes[1].main).robux, true, "a Robux spend")
	eq(assert(free.passes[1].main).text, string.format(T.RobuxActionFormat, T.Buy, "R 499"), "BUY with its R$ price")
	eq(free.passes[1].dim, false, "available")
end)

test("MOON PACKS: BUY with an id, GIFT only when the player may gift", function()
	local off = MoonStoreRules.sections(view({}), S, T, order, false)
	eq(off.packs[1].key, "P1", "order")
	eq(assert(off.packs[1].main).act, MoonRules.Act.Buy, "BUY")
	eq(assert(off.packs[1].main).robux, true, "a pack's BUY is a Robux spend")
	eq(off.packs[1].gift, nil, "no gift without canGift")
	eq(off.packs[2].main, nil, "no id")
	local on = MoonStoreRules.sections(view({ canGift = true }), S, T, order, false)
	eq(assert(on.packs[1].gift).act, MoonRules.Act.Gift, "GIFT")
	eq(on.packs[2].gift, nil, "no id: no gift")
end)

test("MOMENTS: confetti BUY only in ECLIPSE, FULL replaces BUY, FREE with the daily one", function()
	local out = MoonStoreRules.sections(view({}), S, T, order, false)
	eq(assert(out.moments[1].main).look, MoonRules.Look.Rest, "the show anywhere")
	eq(assert(out.moments[2].main).look, MoonRules.Look.Unavailable, "the burst outside ECLIPSE")
	local inside = MoonStoreRules.sections(view({}), S, T, order, true)
	eq(assert(inside.moments[2].main).look, MoonRules.Look.Rest, "the burst in ECLIPSE")
	eq(inside.moments[2].free, nil, "no free one unused")
	local full = MoonStoreRules.sections(view({ moments = { full = true, freeConfetti = true } }), S, T, order, true)
	eq(assert(full.moments[1].main).text, "FULL", "FULL")
	eq(assert(full.moments[1].main).look, MoonRules.Look.Status, "FULL is status")
	eq(assert(full.moments[2].free).look, MoonRules.Look.Unavailable, "no free one while full")
	local free = MoonStoreRules.sections(view({ moments = { freeConfetti = true } }), S, T, order, true)
	eq(assert(free.moments[2].free).act, MoonRules.Act.Free, "FREE")
	eq(assert(free.moments[2].free).look, MoonRules.Look.Rest, "FREE in ECLIPSE")
	eq(free.moments[1].free, nil, "only the confetti")
	local outside = MoonStoreRules.sections(view({ moments = { freeConfetti = true } }), S, T, order, false)
	eq(assert(outside.moments[2].free).look, MoonRules.Look.Unavailable, "FREE outside")
end)

test("NOW and NEXT lines", function()
	local none = MoonStoreRules.sections(view({}), S, T, order, false)
	eq(none.now, "NONE", "nothing on show")
	eq(#none.next, 0, "nothing waiting")
	local v = view({
		moments = { now = "Burst", next = { { kind = "Show", name = "MINJI" }, { kind = "Gone", name = "HARU" } } },
	})
	local s = MoonStoreRules.sections(v, S, T, order, false)
	eq(s.now, "BURST", "now by the moment's name")
	eq(
		MoonStoreRules.sections(view({ moments = { now = "Gone" } }), S, T, order, false).now,
		"Gone",
		"an unknown kind by its key"
	)
	eq(s.next[1], "SHOW / MINJI", "next by the moment's name")
	eq(s.next[2], "Gone / HARU", "an unknown kind by its key")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
