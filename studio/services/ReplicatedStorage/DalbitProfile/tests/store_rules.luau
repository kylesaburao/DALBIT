--!strict
-- Offline tests for StoreRules (ReplicatedStorage.DalbitProfile.StoreRules): the lookups, availability and where a bought
-- premium item goes. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitProfile/tests/store_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- tests' own.
local StoreRules = require("../StoreRules")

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

local function cfg(passId: number?, itemId: number?): any
	return {
		Kinds = { Pass = "Pass", Pack = "Pack", Moment = "Moment", Item = "Item" },
		PassOrder = { "Vip", "Dj" },
		MoonRate = "Moon500",
		Passes = { Vip = { Robux = 1, Description = "", Id = passId }, Dj = { Robux = 1, Description = "" } },
		Packs = { Moon500 = { Robux = 99, Moon = 500, Description = "", Id = 5 } },
		Moments = { Confetti = { Robux = 25, Description = "", Id = 6 } },
		Items = {
			jade_tongs = { Robux = 49, Description = "", Id = itemId },
			neon_fan = { Robux = 79, Description = "" },
		},
	}
end

test("an entry with no Id is unavailable and a product id finds what it sells (a nil id must never resolve)", function()
	local r = StoreRules.new(cfg(1, 7))
	eq(r.available("Pass", "Vip"), true, "a pass with an id")
	eq(r.available("Pass", "Dj"), false, "a pass with none")
	eq(r.available("Item", "neon_fan"), false, "an item with none")
	eq(r.available("Item", "nope"), false, "an unknown key")
	eq(r.available("Nothing", "Vip"), false, "an unknown kind")
	eq(r.passOf(1), "Vip", "pass by id")
	eq(r.passOf(2), nil, "unknown pass id")
	eq(r.productOf(7).key, "jade_tongs", "item by id")
	eq(r.productOf(5).kind, "Pack", "pack by id")
	eq(r.productOf(0), nil, "unknown product id")
	eq(r.giftable("Item"), true, "items are giftable")
	eq(r.giftable("Pack"), true, "packs too")
	eq(r.giftable("Pass"), false, "a pass is not")
end)

test("an id used twice is refused when the rules load (two products must never share a receipt path)", function()
	local ok = pcall(StoreRules.new, cfg(1, 5))
	eq(ok, false, "an item sharing the pack's product id")
	local fine = pcall(StoreRules.new, cfg(5, 7))
	eq(fine, true, "a pass id and a product id are separate namespaces")
end)

test("the pass list keeps Kit.Store.PassOrder and the MOON value rounds down at the pack rate", function()
	local r = StoreRules.new(cfg(1, 7))
	eq(table.concat(r.passKeys(), ","), "Vip,Dj", "order")
	eq(r.moonForItem("jade_tongs"), math.floor(500 / 99 * 49), "49 Robux of MOON")
end)

test("where a bought item goes: the recipient, else the buyer, else MOON to the buyer", function()
	local r = StoreRules.new(cfg(1, 7))
	local function go(buyerOwns: boolean, recipientOwns: boolean, gifted: boolean): string
		local res = r.resolveItem(buyerOwns, recipientOwns, gifted)
		return res.to .. ":" .. res.as
	end
	eq(go(false, false, true), "Recipient:Item", "a gift")
	eq(go(false, true, true), "Buyer:Item", "the recipient owns it")
	eq(go(true, true, true), "Buyer:Moon", "both own it")
	eq(go(false, false, false), "Buyer:Item", "for oneself")
	eq(go(true, false, false), "Buyer:Moon", "bought again")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
