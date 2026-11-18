--!strict
-- Offline tests for a table's bond (ServerScriptService/DalbitFood/BondRules.luau): a pour for another or a timely
-- refill or a first drink after the toast earns Polite; a pour into your own glass with others seated, a glass left
-- empty past the window, and a drink before the toast each cost Breach, once; the bond is never clamped in state but
-- moonFor clamps it to 0..Cap; a solo diner earns it. Values come from the real Kit, the clock is injected. Run from
-- the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/bond_rules.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local BondRules = require("../BondRules")
local EatDepthNames = require("../../../ReplicatedStorage/DalbitFood/EatDepthNames")

local cfg = {
	RefillSeconds = Kit.Food.Eat.Etiquette.RefillSeconds,
	Polite = Kit.Profile.Bond.Polite,
	Breach = Kit.Profile.Bond.Breach,
}
local cap = Kit.Profile.Bond.Cap
local window = cfg.RefillSeconds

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

local function pour(by: string, intoOwner: boolean, others: boolean): BondRules.Event
	return { kind = "Poured", by = by, intoOwner = intoOwner, othersSeated = others }
end

test("a new state is bond 0, untoasted, with nothing recorded", function()
	local s = BondRules.new()
	eq(s.bond, 0, "bond")
	eq(s.toasted, false, "toasted")
	eq(next(s.empty), nil, "empty")
	eq(next(s.drank), nil, "drank")
end)

test("a pour for another is polite, with a laugh", function()
	local s = BondRules.new()
	local out = BondRules.step(s, pour("a", false, true), 0, cfg)
	eq(out.delta, cfg.Polite, "delta")
	eq(out.react, EatDepthNames.NPC_REACT.Laugh, "react")
	eq(s.bond, cfg.Polite, "bond")
end)

test("a pour into your own glass breaches only with others seated", function()
	local s = BondRules.new()
	local alone = BondRules.step(s, pour("a", true, false), 0, cfg)
	eq(alone.delta, 0, "solo self-pour is free")
	eq(alone.react, nil, "no reaction")
	local out = BondRules.step(s, pour("a", true, true), 0, cfg)
	eq(out.delta, -cfg.Breach, "breach")
	eq(out.react, EatDepthNames.NPC_REACT.Tilt, "react")
end)

test("a refill inside the window is polite, at its edge too", function()
	local s = BondRules.new()
	BondRules.step(s, { kind = "Emptied", glass = "g" }, 100, cfg)
	eq(BondRules.step(s, { kind = "Refilled", glass = "g" }, 100 + window, cfg).delta, cfg.Polite, "at the edge")
	eq(s.empty.g, nil, "the emptying is closed")
end)

test("a late refill earns nothing and a refill of a glass never emptied earns nothing", function()
	local s = BondRules.new()
	BondRules.step(s, { kind = "Emptied", glass = "g" }, 0, cfg)
	eq(BondRules.step(s, { kind = "Refilled", glass = "g" }, window + 1, cfg).delta, 0, "late")
	eq(BondRules.step(s, { kind = "Refilled", glass = "h" }, 1, cfg).delta, 0, "unknown glass")
end)

test("a glass empty past the window breaches once per emptying, a tick inside it does not", function()
	local s = BondRules.new()
	BondRules.step(s, { kind = "Emptied", glass = "g" }, 0, cfg)
	eq(BondRules.step(s, { kind = "Tick" }, window, cfg).delta, 0, "inside the window")
	eq(BondRules.step(s, { kind = "Tick" }, window + 1, cfg).delta, -cfg.Breach, "past it")
	eq(BondRules.step(s, { kind = "Tick" }, window + 2, cfg).delta, 0, "once")
	BondRules.step(s, { kind = "Refilled", glass = "g" }, window + 3, cfg)
	BondRules.step(s, { kind = "Emptied", glass = "g" }, 50, cfg)
	eq(BondRules.step(s, { kind = "Tick" }, 50 + window + 1, cfg).delta, -cfg.Breach, "a new emptying breaches again")
end)

test("two glasses past the window in one tick cost two breaches", function()
	local s = BondRules.new()
	BondRules.step(s, { kind = "Emptied", glass = "g" }, 0, cfg)
	BondRules.step(s, { kind = "Emptied", glass = "h" }, 0, cfg)
	eq(BondRules.step(s, { kind = "Tick" }, window + 1, cfg).delta, -2 * cfg.Breach, "delta")
end)

test("a drink before the toast breaches once per diner; others still breach", function()
	local s = BondRules.new()
	eq(BondRules.step(s, { kind = "Drank", who = "a" }, 0, cfg).delta, -cfg.Breach, "first")
	eq(BondRules.step(s, { kind = "Drank", who = "a" }, 1, cfg).delta, 0, "again")
	eq(BondRules.step(s, { kind = "Drank", who = "b" }, 2, cfg).delta, -cfg.Breach, "another diner")
end)

test("a first drink after the toast is polite once per diner, a solo diner included", function()
	local s = BondRules.new()
	eq(BondRules.step(s, { kind = "Toasted" }, 0, cfg).delta, 0, "the toast itself is free")
	eq(s.toasted, true, "toasted")
	eq(BondRules.step(s, { kind = "Drank", who = "solo" }, 1, cfg).delta, cfg.Polite, "first")
	eq(BondRules.step(s, { kind = "Drank", who = "solo" }, 2, cfg).delta, 0, "second")
end)

test("a diner who drank early is still polite on their first drink after the toast", function()
	local s = BondRules.new()
	BondRules.step(s, { kind = "Drank", who = "a" }, 0, cfg)
	BondRules.step(s, { kind = "Toasted" }, 1, cfg)
	eq(BondRules.step(s, { kind = "Drank", who = "a" }, 2, cfg).delta, cfg.Polite, "after the toast")
end)

test("the state bond sums the deltas and goes negative while moonFor clamps to 0..Cap", function()
	local s = BondRules.new()
	BondRules.step(s, pour("a", true, true), 0, cfg)
	eq(s.bond, -cfg.Breach, "negative in state")
	eq(BondRules.moonFor(s.bond, cap), 0, "floor")
	eq(BondRules.moonFor(cap + 5, cap), cap, "ceiling")
	eq(BondRules.moonFor(cfg.Polite, cap), cfg.Polite, "inside the range")
end)

test("Emptied alone changes nothing in the bond", function()
	local s = BondRules.new()
	local out = BondRules.step(s, { kind = "Emptied", glass = "g" }, 0, cfg)
	eq(out.delta, 0, "delta")
	eq(out.react, nil, "react")
end)

test("a forgotten glass never breaches and a later empty glass still does", function()
	local s = BondRules.new()
	BondRules.step(s, { kind = "Emptied", glass = "gone" }, 0, cfg)
	BondRules.forget(s, "gone")
	eq(BondRules.step(s, { kind = "Tick" }, window + 1, cfg).delta, 0, "tick after forget")
	BondRules.step(s, { kind = "Emptied", glass = "kept" }, 0, cfg)
	eq(BondRules.step(s, { kind = "Tick" }, window + 1, cfg).delta, -cfg.Breach, "another glass breaches")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
